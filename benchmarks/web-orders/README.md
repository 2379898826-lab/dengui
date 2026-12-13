# Orders in a browser

Both applications use their normal build command. The inputs are the same
[MoonBit client](../../demos/gui_bench/catalog/catalog.mbt) and
[NSH client](../android-orders/nsh/App.tsx) used for Android and iOS.
The [measurement page](./probe.html) runs outside both applications.
It checks real DOM labels, amounts, geometry and hit tests through a
same-origin frame. It never calls either framework's state API.

## Reproduce

The measured run used Darwin 27 arm64, MoonBit 0.1.20261207,
Chrome 158.0.8127.108 and the prebuilt [NSH 0.9.0](https://github.com/longbridge/nsh/releases/tag/v0.9.0)
CLI with its web component. Run from the SDK root. Set `CHROME_BIN` if
Chrome is not available as `google-chrome`.

```sh
moon build --target native --release scripts/cmd/dengui
DENGUI="$PWD/_build/native/release/build/scripts/cmd/dengui/dengui.exe"
"$DENGUI" build web --source demos/gui_bench/catalog/catalog.mbt
WORK=$(mktemp -d)
nsh init "$WORK/orders" --template ts
cp benchmarks/android-orders/nsh/{App.tsx,nsh.json} "$WORK/orders/"
nsh check "$WORK/orders"
nsh package --target web -o "$WORK/out" "$WORK/orders"
moon run benchmarks/web-orders/compare.mbtx collect \
  dengui dist/org.dengui.preview.pcatalog/web \
  nsh-0.9.0 "$WORK/out/Orders" dist/web-orders.json
moon run benchmarks/web-orders/compare.mbtx verify dist/web-orders.json
```

`collect` requires an unused output path and two directories of compiled
public files. `probe <directory>` runs one launch for diagnostics. For a
browser-free check, run `verify` on the [recorded data](../../docs/benchmarks/2026-12-13-web-orders-focus.json).
It checks the browser version, viewport, run order, action counts, scroll
progress and final physical position, then recomputes nearest ranks.
A missed logical end is a reported outcome. It does not invalidate a run.

## Isolating the Web row bridge

Use the same Dengui output for both transfer paths. The [probe](bridge.html)
compares ordinary, short, invalid and stale pages, then checks that mutating
a returned object leaves later reads intact. It alternates direct reads
with parsed JSON from the same linked bundle. After two warm-up batches per
path it records 16 batches per path at each page size. Each batch covers
3,200 rows. The integer nanoseconds per call are batch averages rounded
from the browser timer. The measured interval excludes DOM updates.

```sh
moon run benchmarks/web-orders/compare.mbtx bridge dist/org.dengui.preview.pcatalog/web
moon run benchmarks/web-orders/compare.mbtx verify docs/benchmarks/2026-12-13-web-transfer.json
moon run benchmarks/web-orders/compare.mbtx verify docs/benchmarks/2026-12-13-web-window.json
```

## What the numbers mean

1. Load public assets into memory and serve only these files on an ephemeral
   loopback port. Count the bytes of each requested body, including repeated
   requests. Both sites use uncompressed content. No offline preview or test
   harness bytes count towards the site. The two builds make different
   tradeoffs around loading, virtual windows and code splitting.
2. Start a fresh headless Chrome process for every sample in the order
   ABBA BAAB BAAB ABBA. Use a 390 × 820 CSS pixel frame, scale 1, reduced
   motion and hidden scrollbars. Chromium and OS file caches can be warm.
3. Measure from frame navigation to the first animation callback where the
   million count and first order amount are present, and the first row and
   two buttons pass a center hit test. This excludes Chrome process launch.
   A browser animation callback precedes a possible paint. It does not
   certify a displayed frame.
4. Reverse eight times and select the new first row each time. Require a
   visible sort direction, amount, selected ID and hittable current row.
   Time from DOM `click()` to a matching DOM after a microtask or a later
   animation callback, including the observer's work. Allow two additional
   frame callbacks before the next action. These are synthetic input and
   DOM timings.
5. Set the scroll position to the full current scroll height on three
   occasions, waiting 12 animation callbacks after each. Check the last
   order and amount by stable ID and confirm that the center is hittable.
   The log includes zero-based ranges and the physical limit. A reversed
   dataset can expose the last record even if scrolling cannot reach it.
6. Return to the first row. Switch to 10,000 orders and repeat. At this size
   both lists fit the browser's scroll range. Scroll from 680 CSS pixels in
   48 increments of 48 pixels, recording successive animation timestamps.
   In the published run both samples ended with fully hittable positions
   37 through 47. The intervals describe the browser callback cadence.
   A compositor trace is needed for GPU and presentation timing.

The report retains 8 navigations, 64 samples of each action per list size
and 384 animation intervals per variant. The two apps use native host
defaults. Initial row tops were 392.1 and 367 CSS pixels. The DOM contained
16 and 35 row controls at the readiness check, respectively.
