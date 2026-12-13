# Android orders comparison

Two installable apps render the same narrow order list. The list sizes and
amount sequence follow [GUI Bench](https://github.com/huacnlee/gui-bench#scenarios).
This test exercises Android framework hosts. The upstream Wayland compositor
and its 144 Hz input-to-GPU measurements are a separate workload.

- [Dengui](../../demos/gui_bench/catalog/catalog.mbt) compiles MoonBit to a
  native shared library and renders through the standard Compose host.
  The same file builds on iOS, macOS and Web.
- [NSH](nsh/App.tsx) uses a TSX entry, signals, its indexed
  `ReadonlyListSource` and built-in recycled `List`. This test uses the
  prebuilt release runtime with all native features. A Cargo build with
  a reduced feature set can have a different package size.

Both compute values by index without allocating a million objects. The
selection follows the order ID across a reversal and clears on a count
change. Each layout has a title, two summary metrics, a count toggle, a
sort indicator, a reverse button and full-width actionable rows. System
fonts, icons, native interaction feedback and scroll physics can differ.
The NSH fixture models the narrow Android viewport only.

## Reproduce

Run at the SDK root on macOS with JDK 17, Android platforms 35 and 36,
build tools 36, an NDK supported by [Dengui](../../docs/projects.md#build-outputs),
MoonBit and [NSH 0.9.0](https://github.com/longbridge/nsh/releases/tag/v0.9.0)
with the Android component. For the same NSH packaging path, use the
prebuilt CLI in an environment without Cargo. Check the log for the
prebuilt runner message. The init step creates a disposable workspace
for the compiler's generated TypeScript declarations.

```sh
moon build --target native --release scripts/cmd/dengui
DENGUI="$PWD/_build/native/release/build/scripts/cmd/dengui/dengui.exe"
"$DENGUI" build android --source demos/gui_bench/catalog/catalog.mbt \
  --abi arm64-v8a --benchmark
WORK=$(mktemp -d)
nsh init "$WORK/orders" --template ts
cp benchmarks/android-orders/nsh/{App.tsx,nsh.json} "$WORK/orders/"
nsh check "$WORK/orders"
nsh package --target android --abi arm64-v8a -o "$WORK/out" "$WORK/orders"
```

Use a dedicated arm64 emulator. The recorded configuration uses API 36,
1080 × 2400 pixels at 420 dpi, portrait, default font size, light mode,
60 Hz, SwiftShader and system animation scales of 1. Unlock it and keep
other workloads idle. Set `ANDROID_SERIAL` to that emulator and
`ANDROID_HOME` to the SDK path. Both packages use local test signing
with debugging disabled. The target SDK is 36 for Dengui and 35 for NSH.

```sh
ADB="$ANDROID_HOME/platform-tools/adb"
"$ADB" -s "$ANDROID_SERIAL" install -r \
  dist/org.dengui.preview.pcatalog/android/org.dengui.preview.pcatalog-benchmark.apk
"$ADB" -s "$ANDROID_SERIAL" install -r "$WORK/out/Orders.apk"
moon run benchmarks/android-orders/compare.mbtx run
moon run benchmarks/android-orders/compare.mbtx verify dist/android-orders.json
```

The runner force-stops and restarts only the two listed application IDs.
It does not clear preferences, change screen settings or reset ART profiles.
`pilot` runs one 16-launch cycle. `run` runs two. A validated checkpoint is
written after each complete cycle. The final report records the installed
APK hashes, ABI, target SDK, screen, control geometry and per-launch samples.
`verify` works offline. It checks the capture and recomputes all summaries.

## Protocol

1. Warm up each app once, outside the reported launches. Use the Android
   accessibility hierarchy to check the first two amounts, both counts,
   reversal, preserved selection, a new selection after reversal and reset
   on switching to 10,000. Check the two layouts agree on vertical
   placement and row pitch. Use the midpoint of the two measured control
   centers for both apps.
2. In each cycle, run Dengui, NSH, NSH, Dengui at a million orders and
   again at 10,000. Then run NSH, Dengui, Dengui, NSH at 10,000 and again at
   a million. Force-stop the other app and launch the chosen component
   with `am start -S -W`. Require `LaunchState: COLD` and the expected
   activity. All launches start at one million. Report `TotalTime` in ms.
   OS caches can remain warm. This measures a cold process launch, not
   time to the first successful interaction.
3. Wait 2 s. For the 10,000 condition, switch sizes and wait another
   900 ms. Read total process PSS and RSS from `dumpsys meminfo` in KiB.
   These are snapshots, not peak memory or GPU memory.
4. Reset the app's graphics counters separately before each action. Select
   order 1, reverse, drag upward 45% of screen height over 650 ms, then
   fling upward 31% over 145 ms. Allow 1.25 s after each of the first three
   inputs and 2.4 s after the fling. Verify selection, order direction
   and amount after reversal outside the frame windows. Wait 750 ms for
   accessibility to detach before dragging. Read memory again after the
   fling and check the top accessible row changed. Different fling
   distances are reported as rows traversed.
5. Check both package hashes and the display configuration after each
   cycle. Reject reused frame windows, duplicate frame IDs within a vsync,
   an unbalanced order, missing controls, invalid samples and changes
   in display refresh rate. A missing or incomplete accessibility read
   can be repeated without sending the input again.

An Android frame ring can have a stale completion timestamp, a nonpositive
deadline, or a frame count outside the range explained by skipped draws.
For those three defects only, keep the entire invalid trial in `rejected`
with its slot and reason, then restart that slot from a fresh process.
At most two retries are allowed. Slow frames and missed deadlines stay
in the results. Unknown flags, failed actions and malformed data abort
collection. Offline verification checks the rejection reasons, order and
retry limits before computing percentiles from the complete trials.

## Compare two builds of Dengui

Use two non-debuggable arm64 catalog benchmark APKs built with the same
source, target SDK, ABI and signing key. Only the framework change under
test should differ. Both commands install the two APKs over the same test
package on a dedicated emulator. Both inputs are checked with
`aapt2 dump badging` before the first install. The last build stays installed.

```sh
export AAPT2="$ANDROID_HOME/build-tools/36.0.0/aapt2"
moon run benchmarks/android-orders/compare.mbtx interact baseline.apk candidate.apk interaction.json
moon run benchmarks/android-orders/compare.mbtx verify interaction.json
moon run benchmarks/android-orders/compare.mbtx startup baseline.apk candidate.apk
moon run benchmarks/android-orders/compare.mbtx verify dist/android-startup.json
```

`interact` uses one 16-launch cycle of the protocol above, including the
untimed selection and reversal checks on both APKs. It reinstalls the
requested build before every launch, including adjacent repeats. It verifies
the installed digest before and after each trial. Give it a new output file.
For this schema (2), `app` indexes the two releases in argument order. Both
use the same component. Installation effects, JIT state and emulator timing
can differ from a comparison of two already installed apps (schema 1).
The collector writes a `.json.partial` checkpoint after each slot. An
interrupted cycle is for diagnostics only. Start a new cycle at a new
path. The collector removes the checkpoint after publishing the result.

`startup` uses eight blocks in A B B A, then B A A B order. Each block installs its APK,
does one excluded cold launch with an accessibility check of the orders
page, then measures five fresh process launches. Each sample records
`TotalTime` and process PSS and RSS after two seconds. These 20 samples
per build are correlated within blocks. The initial warmup, disk caches
and ART can affect the results. The verifier checks the order, display,
package identity, sample counts and monotonically increasing host timestamps.

## Reading the trace

Each window retains Android's `Total frames rendered` and `Janky frames`
along with unrounded `gfxinfo framestats` data. Rows store seven integers.

| Index | Value |
| --- | --- |
| 0 | [HWUI flags](https://android.googlesource.com/platform/frameworks/base/+/refs/heads/main/libs/hwui/FrameInfo.h) |
| 1 | IntendedVsync minus the first IntendedVsync, ns |
| 2 | FrameInterval, ns |
| 3 | FrameDeadline minus IntendedVsync, ns |
| 4 | FrameCompleted minus IntendedVsync, ns, zero for skipped draws |
| 5 | SyncQueued minus HandleInputStart, ns |
| 6 | FrameTimelineVsyncId, distinguishing two frames with the same IntendedVsync |

The summary uses nearest ranks. `first_ms` uses the first ordinary
frame per action. `frame_ms` pools all ordinary frames (flags 0) in that
phase. `ui_ms` measures elapsed time between input handling and queueing
for synchronization. It excludes time waiting to start handling input
and includes any preemption. `late` compares each ordinary completion
with its actual frame deadline. These measurements exclude touch delivery
and final display presentation. They do not measure CPU time.

RenderThread animation (flag 2) and skipped draws (flag 8) have separate
counts. A skipped draw may have a zero or stale completion field. An
observed difference between the OS counter and submitted rows is kept as
`counter_delta` and must fit within the skipped slots. The runner rejects
unknown flags and truncated windows. Never divide the system's janky count
by the ordinary-frame count. A native ripple can generate many additional
frames. Per-frame percentiles alone cannot rank responsiveness.

Keep the raw report with any comparison. Compare exact fixture versions
on the same device and graphics backend. Hardware, ART compilation state,
runtime packaging, animations, native scrolling and target SDK all affect
the results. This is one application and one rendering path per framework.
