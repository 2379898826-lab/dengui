# GUI Bench dashboard, list and live updates

For the paired NSH workloads, jump to [Web orders](#web-orders),
[Android orders](#android-orders) or [iOS orders](#ios-orders).
The other sections measure Dengui workloads and changes between builds.
Read the [comparison limits](#comparison-limits) before interpreting a result.

These are local adaptations of the [GUI Bench scenarios](https://github.com/huacnlee/gui-bench#scenarios) for Web, [Android orders](#android-orders), [iOS orders](#ios-orders), [mobile Reader](#mobile-reader) and [macOS Reader](#shared-apple-reader).
The browser dashboard follows the [dashboard specification](https://github.com/huacnlee/gui-bench/blob/main/apps/shared/dashboard.rs)
for row counts, header and row heights, amounts, progress, status sequence and sort order.
The browser uses its own customer labels, colors and responsive columns.

## Reproduce

```sh
moon test ui demos/gui_bench --target native --deny-warn
moon bench --target native --release demos/gui_bench
moon bench --target native --release demos/gui_bench/dashboard
moon bench --target native --release ui/rows
moon bench --target native --release demos/reading
moon bench --target native --release ui/measured_bench_test.mbt
moon run hosts/web/gui-bench.mbtx app build
moon run hosts/web/gui-bench.mbtx app
moon run hosts/web/gui-bench.mbtx app defer-rows
moon run hosts/web/gui-bench.mbtx feed
moon run hosts/web/gui-bench.mbtx large
moon run hosts/web/gui-bench.mbtx heights
moon run hosts/web/gui-bench.mbtx
moon run hosts/web/gui-bench.mbtx live
```

Set `CHROME_BIN` to the Chrome executable if `google-chrome` is outside your PATH.
On macOS the default installation uses `/Applications/Google Chrome.app/Contents/MacOS/Google Chrome`.
The [runner](../hosts/web/gui-bench.mbtx) compiles the MoonBit JS release module, serves an isolated page over loopback, records the report in `dist/web/gui-bench.json`, and shuts down the browser and server.
Open `dist/web/gui-bench.html` offline to try the million-row table. Click the row count to change size, Amount to sort and Run benchmark to measure again.

## Dashboard

![Web dashboard with four metrics, revenue chart, filters and orders](./assets/gui-bench-dashboard.png)

Open `dist/web/dashboard.html` after `app build`. The page includes the release bundle and works offline. Append `#3000` to select 3,000 orders or `?rows=3000&layout=auto` to try deferred layout. Search for a customer, change the chart period, toggle comparison, filter orders, click Amount or open Messages. The switch beside the search field starts four live counters and a rotating indicator. Following the fixture, Apply and export menu items perform no external action.

The [MoonBit model](../demos/gui_bench/dashboard/dashboard.mbt) runs through the standard bridge and Web runtime. An immutable catalog crosses once. Filters and sorts send IDs through a separate slice. A 100 ms subscription updates just the metrics slice. Navigating to Messages builds one wrapping card per message. Leaving that page destroys its DOM and clears its feed slice. The [Web renderer](../hosts/web/dashboard.js) uses the same keyed DOM reconciler as Reading Journal.

The [probe](../hosts/web/dashboard.test.mjs) launches a fresh browser at each size and checks the 1280 × 800 layout with device scale 1 and hidden scrollbars. It checks row identity, ordering, menu geometry, chart data, live values and timer shutdown. It hit-tests the actual rows during scroll, after jumps and after sorting. The phone check uses a 360 px wide container. The dashboard stacks cards on narrow screens and moves navigation into a horizontal strip.

Both modes create every order and its ten descendants, including offscreen orders. They differ in layout work.

- `app` writes `dist/web/gui-app.json`. The browser lays out every row.
- `app defer-rows` writes `dist/web/gui-app-auto.json`. The [fixed-row binding](../hosts/web/deng-keyed.js) groups 32 real rows per block. Distant blocks permit CSS `content-visibility: auto`. The binding forces intersecting blocks visible when scrolling, including a jump to the last row. All order IDs remain in DOM order. The wrapping message cards always use full layout. Compare the two modes separately, as discussed in the [upstream culling notes](https://github.com/huacnlee/gui-bench/blob/main/NSH-CULLING.md).

Measurements include programmatic input, synchronous dispatch and a forced layout read. Sort also reads the first row height. Each run takes the median of three samples for sort, filter, compare, menu, customer search and typing on Messages. Mount starts inside a loaded document. Page changes are measured once per run. Resize p95 covers 61 container sizes from 640 × 480 to 1200 × 800. Frame intervals come from 60 scrolling steps and at least 20 live ticks, separately. The raw data includes both elapsed time through sort dispatch and elapsed time through layout.

### Dashboard results

Darwin 27 arm64, Chrome 158 headless, MoonBit release JS, 2026-12-12. Each timing in milliseconds is the median of three independent runs per size and mode. The [24 raw samples](./benchmarks/2026-12-12-chrome-dashboard.json) alternate deferred and full runs. Node counts are descendants of the application element, including block wrappers.

| Rows | Layout | Nodes | Mount | Sort | Filter | Search | Resize p95 | Open messages | Live frame interval p95 |
| ---: | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 30 | Full | 526 | 6.6 | 1.1 | 0.4 | 0.5 | 1.1 | 6.3 | 16.7 |
| 30 | Deferred | 527 | 5.7 | 1.3 | 0.3 | 0.5 | 0.9 | 5.5 | 16.8 |
| 300 | Full | 3,496 | 14.5 | 6.2 | 0.6 | 0.9 | 3.4 | 17.1 | 16.7 |
| 300 | Deferred | 3,506 | 8.7 | 1.7 | 0.8 | 0.8 | 1.4 | 25.5 | 16.7 |
| 1,000 | Full | 11,196 | 33.2 | 23.3 | 1.8 | 2.7 | 8.8 | 60.7 | 16.7 |
| 1,000 | Deferred | 11,228 | 12.9 | 2.6 | 1.5 | 1.0 | 1.1 | 57.4 | 16.7 |
| 3,000 | Full | 33,196 | 82.7 | 64.8 | 4.0 | 7.4 | 26.9 | 101.9 | 16.8 |
| 3,000 | Deferred | 33,290 | 25.0 | 5.5 | 3.6 | 2.0 | 1.1 | 94.7 | 16.7 |

At 30 rows the extra block adds 0.2 ms to sort. At 3,000 rows deferred layout improves sort and resize substantially, while opening Messages still takes about 100 ms. Both modes create all wrapping cards. For large datasets that do not require a full DOM, the virtual list below bounds the number of mounted rows.

In the dashboard console, `window.__denguiDebug({cmd:'slice_page',key:'rows',limit:5})` returns the first five visible IDs. Use `key:'catalog'` with an ID as the offset and a limit of one to inspect a record. See the [agent protocol](./agent-native-v2.md#commands) for revision checks.

### Wrapping messages

![Offline message feed at 320, 360 and 720 CSS pixels](./assets/gui-bench-messages.png)

Open `dist/web/messages.html` after `app build` for a standalone paged feed with 3,000 cards. Enter a one-based message number and press Go. The target receives focus and a brief highlight when motion is enabled. Resize the window with a card partly visible or while pinned to the bottom. The [list guide](./semantic-ui.md#wrapping-content) explains how to reuse this implementation.

The separate `feed` experiment writes `dist/web/gui-feed.json`. Each size and mode gets a fresh Chrome process with a 1280 × 800 app. The [probe](../hosts/web/feed.test.mjs) opens Messages five times from Overview, returning to Overview between samples. Timing includes removing the existing orders, dispatch, bridge responses, mounting and a synchronous layout read. It excludes browser startup, paint and GPU work. The following table reports the median of three run medians on the machine above. These repeated transitions differ from the single page change in the dashboard test.

| Messages | Full (ms) | Measured (ms) | Paged (ms) | Full response units | Paged response units |
| ---: | ---: | ---: | ---: | ---: | ---: |
| 30 | 1.3 | 1.2 | 1.2 | 5,324 | 2,319 |
| 300 | 6.7 | 1.9 | 1.5 | 47,861 | 2,322 |
| 1,000 | 20.4 | 3.9 | 2.4 | 158,904 | 2,325 |
| 3,000 | 58.6 | 8.5 | 6.3 | 475,838 | 2,325 |

The [raw results](./benchmarks/2026-12-12-chrome-feed.json) contain 180 opens. Full creates every card. Measured transfers the same full response and mounts a small window. Paged uses the same window with a lazy MoonBit source. Both windowed modes replace customer search with a jump control on Messages. The ordinary `app` and `app defer-rows` scenarios continue to create all message cards. Keep the windowed runs separate from GUI Bench comparisons.

Response units count JavaScript UTF-16 code units for the navigation step plus all initial page replies. In the raw timings, `wire` covers dispatch and serialization, `transfer` runs until the host subscriber starts, and `render` includes synchronous height measurements and any page reads. The `pages` field is part of `render`. The final `layout` field covers the remaining work through the scroll height read.

Both windowed variants initially mounted 12 cards and peaked at 17 sampled cards. The probe checks hit testing, 60 scroll steps, direct jumps, unmount and stale generations. It waits for pending measurements to settle before increasing padding above the viewport. At the bottom it changes the last card by fractional CSS pixels and checks the trailing edge stays pinned. Starting at a row boundary, the leading row stayed aligned with zero measured shift at widths 640, 360, 900 and 1280. The [MoonBit tests](../demos/gui_bench/dashboard/dashboard_test.mbt) also compare every paged card to the full 3,000-card fixture.

To inspect the last item and focus it from the offline Messages console, use the same generation for both operations. The API uses zero-based indices.

```js
const last = window.__denguiDebug({cmd:'slice_page',key:'feed',offset:2999,limit:1})
window.__denguiFeed.scrollToRow(last.offset, last.generation)
```

### One million wrapping messages

Open `dist/web/messages.html#1000000` after `app build`. Use Go to focus the last message or enter a one-based position. The MoonBit source generates cards by index. Only the paged feed accepts this size. The order catalog and eager messages remain capped at 3,000. This is a separate scrolling workload from the full dashboard.

On 2026-12-13, the `large` probe ran three independent headless Chrome 158 sessions on Darwin arm64. Each session opened Messages from the 3,000-order Overview five times at 1280 × 800, then performed 60 deterministic long jumps and 60 scroll steps. The [raw samples](./benchmarks/2026-12-13-chrome-large.json) give these medians across sessions.

| First cards requested | Peak sampled cards | Open median | Jump p95 | Scroll frame interval p95 | Maximum observed drift |
| ---: | ---: | ---: | ---: | ---: | ---: |
| 12 | 17 | 5.6 ms | 3.4 ms | 16.7 ms | 0 CSS px |

Open includes removal of the Overview DOM. A jump includes row reads, mounting, synchronous measurement and a forced layout read. Neither timing includes paint or GPU completion. The [probe](../hosts/web/feed.test.mjs) checks the target, its position and hit testing on the next animation callback. It also checks a change to padding above the viewport, eight widths from 320 to 1280 px, fractional changes at the trailing edge and stale generation rejection. The drift tolerance is one CSS pixel. The standalone file opens directly to the feed and has a different startup path.

#### Height index memory

The [Node probe](../hosts/web/measured.test.mjs) calls the same release MoonBit JS index as the DOM binding. It records the change in `heapUsed + arrayBuffers` across two forced garbage collections before and after populating the index. This estimates retained index memory. It excludes DOM, message text, renderer process overhead and transient allocations. The dense case deliberately measures all million rows, which the browser probe does not visit. Sparse measures one row every 67 positions. Seek time covers 10,000 restores and window calculations including JSON serialization and parsing.

Medians of [three paired runs](./benchmarks/2026-12-13-height-index.json) in separate Node 24.21.0 processes on the same machine, using the original two per-row maps and the new 32-row blocks respectively.

| Measurements | Index | Retained MiB | Fill ms | 10k seeks ms | Incorrect first index |
| --- | --- | ---: | ---: | ---: | ---: |
| 14,926 sparse | Original | 7.65 | 9.37 | 20.76 | 745 |
| 14,926 sparse | Blocked | 4.39 | 9.54 | 21.28 | 0 |
| 1,000,000 dense | Original | 199.89 | 725.37 | 35.62 | 761 |
| 1,000,000 dense | Blocked | 15.85 | 85.96 | 19.53 | 0 |

Sparse fill and seek were slightly slower in this sample. The original compressed position could round just below an exact row boundary and report its predecessor. The new index uses consistent summation order and corrects undershoot on restore. The `heights` command checks both sets of 10,000 target indices on every run. CI saves measurements without imposing machine-specific timing or heap thresholds.

The [native release microbenchmark](../ui/measured_bench_test.mbt) averaged 1.20 ms to record 10,000 consecutive heights and 555 ns to restore a position and compute its window in a fully measured million-row list. The previous implementation averaged 1.89 ms and 1.28 µs respectively. These native operations exclude serialization and rendering.

### Agent access to paged controls

The [headless benchmark](../ui/rows/rows_test.mbt) uses a synthetic source with constant-cost access by index. Lookup reads the last record through the active sheet. The page command reads the last 20 records in one call. Both include validation and serialization of agent metadata. Activation alternates between the last two records. It constructs the command, checks the session, serializes and dispatches the reference, resolves the current row, runs a small integer reducer and serializes the step. Each dispatch changes the generation.

The confirmed path also serializes the staged dialog and checks the current row again on acceptance. The [initial implementation](./benchmarks/2026-12-13-rows-dialog.txt) encoded a second action object when replacing the business event with the row reference. The [current implementation](./benchmarks/2026-12-13-rows-projected.txt) updates only the event slot of the freshly encoded action. Times below are means ± standard deviation in microseconds.

| Encoding | Logical rows | Lookup | 20-row page | Activation | Activation with confirmation |
| --- | ---: | ---: | ---: | ---: | ---: |
| Rebuild action | 30 | 2.68 ± 0.023 | 43.68 ± 0.089 | 5.79 ± 0.012 | 10.94 ± 0.033 |
| Rebuild action | 1,000,000 | 2.74 ± 0.011 | 44.93 ± 0.075 | 5.92 ± 0.044 | 11.06 ± 0.102 |
| Replace event | 30 | 2.56 ± 0.019 | 42.05 ± 0.079 | 5.46 ± 0.024 | 9.70 ± 0.020 |
| Replace event | 1,000,000 | 2.58 ± 0.008 | 42.67 ± 0.112 | 5.72 ± 0.425 | 9.77 ± 0.041 |

MoonBit native release, Darwin arm64, 2026-12-13. Each encoding used one benchmark invocation with ten batches per result. The change in direct activation on the larger source was smaller than its observed standard deviation. Rendering, platform transport, agent inference, human response time and scrolling are outside the measurement. For the [interactive Reader tests](./semantic-ui.md#paged-sheets) the fixture has 3,000 actual entries.

### Native MoonBit costs

The [native benchmark](../demos/gui_bench/dashboard/dashboard_test.mbt) measures synchronous release runtime work including response serialization. These means exclude host rendering and transport. A live update resolves the active subscription once. Sort and restore dispatch two events. The final page releases the parsed array, so repeated reads of the final five records include parsing. The first five records are read after warming the cache.

With 3,000 messages, opening and closing Messages via JSON events averaged 731.10 µs with all cards and 8.09 µs with a descriptor and one 12-card read. Both measurements include serializing the two steps. The paged measurement also serializes the page reply. SwiftUI and Compose rendering are outside this measurement.

| Orders | Live update | Sort and restore | Last five, cold | First five, warm |
| ---: | ---: | ---: | ---: | ---: |
| 30 | 2.62 µs | 6.88 µs | 3.23 µs | 0.85 µs |
| 3,000 | 2.66 µs | 243.34 µs | 250.51 µs | 0.84 µs |

## Core and bridge costs

These native microbenchmarks isolate reusable framework work. They run
without a demo, a renderer, a foreign call or a GPU. A smaller time here
does not establish a higher frame rate.

On Darwin 27.0.0 arm64 with MoonBit 0.1.20261207 (454d7df), each value below
is the median of four process medians, in microseconds per operation.
Each process runs ten calibrated batches per case in a release build.
The [process data](./benchmarks/2026-12-13-core.json) retains batch sizes,
minima, medians, maxima and binary digests.

| Fixed projections | Unchanged, previous | Unchanged, current | One changed, previous | One changed, current |
| ---: | ---: | ---: | ---: | ---: |
| 1 | 0.293 | 0.218 | 0.397 | 0.341 |
| 32 | 1.854 | 0.425 | 2.017 | 0.580 |
| 256 | 14.526 | 1.860 | 15.013 | 2.056 |

The [counter test](../core/bench_select_test.mbt) changes one projection
in rotation or leaves every key unchanged. The previous and current
executables ran in ABBA BAAB order. The core still compares every selected
input. Fixed projections reuse the internal encoded map. A dynamic key or
its removal requires a rebuild so that absent slices are reported.

| Operation on a page | 1 row, first path | 1 row, second path | 32 rows, first path | 32 rows, second path |
| --- | ---: | ---: | ---: | ---: |
| Background tick, whole model / selected input | 3.996 | 0.243 | 26.251 | 0.243 |
| Visible count, whole model / selected input | 4.118 | 4.096 | 26.339 | 26.387 |
| Background JSON dispatch, detached / cached | 0.978 | 0.430 | 0.986 | 0.426 |
| Visible JSON dispatch, detached / cached | 6.490 | 4.474 | 38.097 | 27.550 |

The first pair measures typed dispatch through `@ui.app` and
[`@ui.app_with_selector`](../ui/app.mbt). Each row shows the same
foreground count. Updating an unobserved field can skip the entire page.
Both paths rebuild on a foreground change. The second pair uses the selected
input on both sides. It includes event parsing and a complete v2 response.
The detached path calls `dispatch_json` and `StepResult::to_json_string`.
The [host path](../core/wire.mbt) uses the encoded values retained for
change detection. Both cases run in the same process in the order shown,
so very small differences may reflect run order. The [page benchmark](../ui/bench_app_test.mbt)
and [randomized tests](../core/wire_test.mbt) check byte equality.

```sh
moon test --target native --deny-warn core ui bridge
moon bench --target native --release --no-parallelize core/bench_select_test.mbt
moon bench --target native --release --no-parallelize ui/bench_app_test.mbt
moon run benchmarks/core/report.mbtx docs/benchmarks/2026-12-13-core.json
```

To reproduce the previous slice algorithm, apply
[`benchmarks/core/baseline.patch`](../benchmarks/core/baseline.patch) in
a separate copy of this revision with `git apply benchmarks/core/baseline.patch`.
Build both copies before timing. Alternate them in the order above on one
quiet machine. The report tool validates the stored workload names, balance,
sample ranges and batch counts and recomputes the medians. CI has no
machine-specific timing threshold.

## Virtual list results

Measured on 2026-12-12 with MoonBit 0.1.20261126, Darwin 27 arm64 and headless Chrome 158 at device scale 1.
Each cell below is the median of three independently launched browser runs in the [raw reports](./benchmarks/2026-12-12-chrome-list.json).
The 10,000-row case runs first in each browser. The app starts at 1280 × 800 with a 44px header and 52px rows.

| Orders | Peak mounted rows | Sort median | Scroll update p95 | Frame interval p95 | Resize p95 |
| ---: | ---: | ---: | ---: | ---: | ---: |
| 10,000 | 24 | 1.3 ms | 0.6 ms | 16.7 ms | 1.1 ms |
| 1,000,000 | 24 | 5.9 ms | 0.7 ms | 16.7 ms | 1.2 ms |

- **Sort** includes stable descending sort, window serialization and DOM updates. Each run measures five sorts, restoring the initial order between samples. The [MoonBit model](../demos/gui_bench/orders.mbt) exploits the fixture's bounded range of 500,000 distinct amounts with a counting sort. It stores an index per order. Memory grows with row count even though mounted rows stay bounded.
- **Scroll update** measures synchronous script work through DOM mutation over 120 animation callbacks, targeting 117 logical pixels per step. The [window](../ui/window.mbt) caps physical height at 8,000,000px. Rounding of physical scroll positions can shift the leading row by one. A separate jump checks the final order and gaps at the bottom.
- **Frame interval** measures spacing between `requestAnimationFrame` timestamps in that loop. The browser schedules the example at about 60 Hz. This metric includes refresh pacing and cannot establish input latency or GPU completion time.
- **Resize** measures 61 container sizes from 640 × 480 to 1200 × 800, including a forced layout read. The report's `mountMs` measures model construction and the first DOM update within an already loaded page.

The native release benchmark measures the model alone. Serializing a scrolling window averaged 2.37 µs at 10,000 rows and 2.44 µs at 1,000,000. A sort plus restore averaged 151.47 µs and 2.23 ms respectively. These timings exclude the renderer.

## Live journal updates

The `live` command builds the release Reading Journal and runs [the probe](../hosts/web/reading.live.mjs) in separate default and reduced-motion Chrome sessions. Open `dist/web/gui-live.json` for the last run. Each browser performs 40 revision-checked log actions at a target of 10 Hz. The target cadence follows the [GUI Bench scenarios](https://github.com/huacnlee/gui-bench#scenarios). The workload here exercises an actual application, including an expanding history and up to three recent rows.

Results below are the median of three browser runs per mode on the same machine as the list measurements. The [raw data](./benchmarks/2026-12-12-chrome-live.json) includes start times, frame intervals, action durations and opacity samples.

| Mode | Update p95 | Frame interval p95 | Peak concurrent animations | Median title opacity |
| --- | ---: | ---: | ---: | ---: |
| Default | 4.5 ms | 16.8 ms | 6 | 100% |
| Reduced motion | 3.8 ms | 16.7 ms | 0 | 100% |

Update duration starts before the revision lookup and includes dispatch, the MoonBit reducer, slice generation, semantic validation, DOM reconciliation and a forced layout read. Frame intervals use animation callback timestamps. Title opacity is sampled immediately before the next action. The probe checks exact page counts, recent row counts, keyboard focus, node reuse, motion preference and animation settlement. CI saves timing samples without a speed threshold.

The [2026-12-13 value update run](./benchmarks/2026-12-13-chrome-values.json) adds checks for retained title and metric nodes, exact progress percentages and opacity of the progress value. In one 40-action Chrome 158 session per mode, update p95 was 5.1 ms with motion and 5.5 ms with reduced motion. Both frame interval p95 values were 16.8 ms. Median title and progress opacity were 1 in both sessions. Peak simultaneous animations were six and zero respectively. These single sessions check the updated behavior. Use repeated trials before drawing performance conclusions.

### Row visibility during bursts

The browser probe also samples the newest row's own opacity immediately before the next update and counts updates with any active row reveal. Group and text effects are counted separately from these row effects. With default motion, the [per-row policy](./benchmarks/2026-12-13-chrome-row-before.json) had 39 of 40 updates with an active row reveal. The [section policy](./benchmarks/2026-12-13-chrome-row-after.json) had one. Median sampled opacity rose from 0.595 to 1. The callback interval p95 was 16.7 ms in both captures. Update p95 went from 3.3 to 3.6 ms. Reduced motion showed zero row reveals and full opacity in both builds. These were single Chrome 158 sessions per build and mode under the same headless display-link limitation. The opacity samples exclude ancestor transforms and compositor timing.

### Closed history

The [native Reader benchmark](../demos/reading/bench_test.mbt) creates the runtime, takes a snapshot and serializes 40 individual log steps. The wire counts cover just the 40 step strings, measured in UTF-16 code units. The first version included interactive history rows until entry 20. The new version uses a row source for all nonempty histories and reuses a MoonBit slice when the model is unchanged. Both versions display up to three recent entries on the root screen.

| Release core on Darwin arm64 | Total units | Largest step | Mean time for 40 logs ± σ |
| --- | ---: | ---: | ---: |
| Inline through 20 entries | 310,026 | 12,847 | 1.81 ms ± 31 µs |
| Read history on demand | 238,116 | 5,971 | 1.44 ms ± 51 µs |

The peak fell by 53.5% and the total by 23.2%. These runs include constructing the steps and serializing them. Opening the sheet now requires a separate read even for one entry. The mobile and browser interaction suites cover this path. The [portable preview](../demos/reading/reading.mbt) still includes up to 20 read-only rows when the host has no row provider.

In [one Chrome 158 session per motion mode](./benchmarks/2026-12-13-chrome-demand.json), both modes recorded a 3.9 ms update p95 and a 16.7 ms callback interval p95. The default profile reached six simultaneous animations. The reduced-motion profile reached zero. Headless Chrome logged a macOS display-link warning, so interpret the interval as a browser callback measurement only.

## Web orders

The [browser protocol](../benchmarks/web-orders/README.md) serves the
ordinary Web releases of the two mobile order clients in headless Chrome
158.0.8127.108 on Darwin 27 arm64. It uses 16 fresh browser processes,
alternating the clients in balanced blocks at 390 × 820 with reduced
motion. [Recorded data](./benchmarks/2026-12-13-web-orders-focus.json)
includes the checkmark update described below. Results for the [original
build](./benchmarks/2026-12-13-web-orders.json) and the [preceding window
update](./benchmarks/2026-12-13-web-orders-window.json) are also available.
Timings are nearest-rank p50 / p95 in ms.

| Build | Requested bytes | First actionable page | Reverse 1M | Select 1M | Reverse 10K | Select 10K |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Dengui | 1,182,771 | 56.6 / 82.4 | 1.5 / 2.7 | 1.2 / 2.1 | 1.9 / 3.6 | 1.5 / 2.9 |
| NSH 0.9.0 | 4,528,893 | 185.1 / 277.8 | 4.9 / 6.9 | 1.3 / 2.1 | 6.1 / 9.4 | 1.9 / 3.2 |

Each client had eight navigations. At this sample size the navigation p95
is the maximum. Requests used uncompressed in-memory loopback responses.
Readiness includes frame navigation, a visible first order and checks for
hittable controls. The 64 samples per action start at a synthetic click and
end at a verified DOM state. Dengui reached the first page and reversed
sooner. At one million, the 0.1 ms median selection difference is small
relative to launch variation and the tails match. At 10K, scroll animation
callback p50 / p95 was 16.7 / 16.8 ms and 16.7 / 16.7 ms respectively.
Browser launch, network delivery, human input and GPU time are excluded.

Both clients reached order 10,000 at the bottom on all runs. At one million,
Dengui exposed the last record on 8/8 runs. The NSH sample stopped at
order 466,028 on 8/8 runs, with a physical scroll height of 33,554,432
CSS pixels. Three attempts per launch gave the same result. Reversing the
order exposed the last record in both builds. This is specific to the
tested browser, list implementation and release.

Two additional 16-process comparisons used only Dengui, keeping the order
client unchanged. [Linking the Web host](./benchmarks/2026-12-13-web-link.json)
and preloading modules cut uncompressed requests from 1,521,354 to 1,123,233
bytes. Readiness p50 moved from 55.4 to 54.3 ms and p95 from 77.9 to 84.9 ms.
[Publishing the first measured environment and retaining the list container](./benchmarks/2026-12-13-web-retain.json)
changed 10K reverse p50 from 2.9 to 2.4 ms and select p50 from 2.9 to
2.6 ms. Readiness p50 went from 56.8 to 59.5 ms. Neither comparison
establishes a consistent readiness improvement.

### Updating a visible window

The [window comparison](./benchmarks/2026-12-13-web-window.json) holds the
MoonBit Orders client fixed across 16 more launches. Both builds include
the chart renderer. The second retains DOM nodes for unchanged rows and
passes detached pages from MoonBit to JavaScript without a JSON text
round trip. Hosts that only implement the text path still work.

| Rows | Reverse before → after, p50 / p95 (ms) | Select before → after, p50 / p95 (ms) |
| ---: | ---: | ---: |
| 1M | 1.8 / 3.6 → 1.8 / 2.8 | 1.9 / 3.8 → 1.5 / 2.7 |
| 10K | 2.6 / 3.8 → 2.6 / 3.7 | 2.4 / 3.7 → 2.1 / 2.9 |

Both builds reached the end of both lists in all eight launches. First
actionable page p50 was 56.6 and 56.1 ms respectively. Requested bytes
grew by 6,571 from 1,174,336 to 1,180,907. The small sample and combined
changes limit conclusions about any single optimization.

The [isolated transfer probe](./benchmarks/2026-12-13-web-transfer.json)
reads the same pages through both interfaces in one browser process. Each
cell below is a median over 16 batches, normalized per call. A batch reads
3,200 rows. These costs exclude DOM work, event dispatch and paint.

| Rows per call | JSON text and parse (µs) | Direct values (µs) |
| ---: | ---: | ---: |
| 1 | 3.062 | 1.500 |
| 16 | 37.0 | 18.5 |
| 64 | 148.0 | 74.0 |

The [focus comparison](./benchmarks/2026-12-13-web-focus.json) changed
only framework code. Toggling a trailing checkmark now leaves the button
and its focus intact. The mark fits the regular text line. A new ID, label,
disabled state or confirmation still invalidates the binding. The [DOM
test](../hosts/web/reading.test.html) checks focus, row height, current
actions and rejection of disconnected controls. For the same 16-launch
protocol, selection p50 / p95 moved from 1.4 / 2.2 to 1.1 / 2.0 ms at 1M
and from 2.2 / 3.3 to 1.4 / 2.1 ms at 10K. This includes small changes to
row sizing, so the visible window can differ between builds.

## Android orders

The [two apps and protocol](../benchmarks/android-orders/README.md) use
the same 10,000 and 1,000,000 indexed orders. Both compute amounts on demand.
The [Dengui source](../demos/gui_bench/catalog/catalog.mbt) uses the stock
Compose host. The [NSH source](../benchmarks/android-orders/nsh/App.tsx)
uses its recycled list. Each app passed selection, reversal, a second
selection and count reset checks before timing. Both scrolled 14 rows
in every trial. [Raw data](./benchmarks/2026-12-13-android-orders.json)
includes the two APK hashes, control positions, memory and frame records.

Recorded 2026-12-13 on a dedicated Android 16 arm64 emulator with 4 KiB
pages, 1080 × 2400 at 420 dpi, 60 Hz, SwiftShader and normal motion.
Two balanced cycles started 16 fresh processes per app, eight per count.
All launches opened the million-order view. Cold times use `am start -S -W`
TotalTime. The operating system and disk caches stayed warm.

| Non-debuggable build | APK bytes | Target API | Cold p50 / p95 (ms) |
| --- | ---: | ---: | ---: |
| Dengui MoonBit + Compose, R8 | 3,088,567 | 36 | 114 / 147 |
| NSH 0.9.0 prebuilt release | 22,262,365 | 35 | 94 / 119 |

The prebuilt NSH runtime includes all native features. The APK comparison
applies only to these packaging choices. Both apps were locally signed.
Below, process memory is the median snapshot in KiB before selection and
after the fling. These are sampled values and exclude peak allocation.

| Orders | Framework | PSS before / after | RSS before / after |
| ---: | --- | ---: | ---: |
| 10,000 | Dengui | 21,731 / 31,468 | 129,004 / 142,352 |
| 10,000 | NSH | 41,674 / 50,301 | 148,308 / 159,876 |
| 1,000,000 | Dengui | 21,077 / 31,342 | 128,184 / 142,164 |
| 1,000,000 | NSH | 41,088 / 50,070 | 147,584 / 159,692 |

Ordinary Android frames only, pooled p95 in ms from intended vsync to
frame completion. The fractions count completions past their own deadline.
RenderThread animation and skipped draws have separate counts in the trace.

| Orders | Framework | Select | Reverse | Drag | Fling |
| ---: | --- | ---: | ---: | ---: | ---: |
| 10,000 | Dengui | 21.48 (9/121) | 21.00 (9/98) | 21.25 (16/502) | 21.01 (3/501) |
| 10,000 | NSH | 21.84 (8/17) | 22.82 (8/17) | 21.51 (21/629) | 23.38 (24/643) |
| 1,000,000 | Dengui | 27.82 (12/132) | 27.19 (8/101) | 21.16 (18/500) | 20.82 (3/500) |
| 1,000,000 | NSH | 20.89 (8/16) | 20.35 (8/16) | 27.88 (27/626) | 25.24 (24/643) |

Dengui used less memory and had lower drag and fling p95 here. NSH started
faster and had lower selection and reversal p95 at one million. The frames
have different workloads. For example, those eight selections produced
132 ordinary and 292 RenderThread animation frames in Compose and 16 ordinary
frames in NSH. First ordinary frame p50 was 18.11 and 18.68 ms respectively.
The UI phase from HandleInputStart to SyncQueued during the million-order
drag had p95 3.53 ms in Dengui and 0.67 ms in NSH. These timings exclude
input delivery and final presentation. Run the same tests on hardware
before drawing conclusions about user-visible smoothness.

```sh
moon run benchmarks/android-orders/compare.mbtx verify \
  docs/benchmarks/2026-12-13-android-orders.json
```

### Android row updates

In the Compose host the stable row label is independent of its source
generation. Changing one checkmark in a 16-row composition evaluates
one row's content. A retained control dispatches the newest committed
event. A change of source, slot, label, enabled state or confirmation
invalidates the old callback. An unmounted row cannot dispatch.

Two [16-launch runs](./benchmarks/2026-12-13-android-rows.json) used
the same client and two builds of the host. The [second run](./benchmarks/2026-12-13-android-rows-reversed.json)
swapped APK order. Both used the Android 16 emulator above and the
[interaction protocol](../benchmarks/android-orders/README.md#compare-two-builds-of-dengui).
Three earlier collection attempts stopped on invalid frame captures.
The second completed run retains two rejected trials with their raw
records, one inconsistent counter and one invalid frame deadline.
Each cell gives ordinary frame p95 in ms before / after at one million
orders, four launches per build in each run.

| Run | Select | Reverse | Drag | Fling |
| --- | ---: | ---: | ---: | ---: |
| Original order | 34.40 / 27.23 | 20.25 / 19.27 | 19.29 / 39.70 | 19.47 / 19.25 |
| Reversed order | 24.70 / 25.80 | 19.50 / 19.28 | 19.93 / 20.34 | 19.18 / 19.53 |

The narrower recomposition is reproducible in the framework test. The
frame results vary too much to claim a consistent latency improvement.

### Android runtime initialization

In a separate [40-launch comparison](./benchmarks/2026-12-13-android-startup.json),
the UI, data, process, release flags, application ID and size of both APKs
(3,298,615 bytes each) matched. The `.text` section of each arm64
`libdeng_core.so` had SHA-256
`50de88d3bd1c391e10c46fe6774a97e20bee7f9e0f756336066a16eb9e9cd2f5`.
These earlier packages precede the 16 KiB linker and symbol packaging
change. Use the [startup protocol](../benchmarks/android-orders/README.md#compare-two-builds-of-dengui)
on a 4 KiB emulator. Each block has one excluded warmup and five samples.

| Runtime | Cold p50 / p95 (ms) | PSS p50 / p95 (KiB) | RSS p50 / p95 (KiB) |
| --- | ---: | ---: | ---: |
| A · create both HTTP clients, read cookies, open preferences and locate the database during construction | 122 / 131 | 21,403 / 21,457 | 131,200 / 131,364 |
| B · initialize each on first use | 118 / 137 | 21,118 / 21,155 | 129,436 / 129,504 |

The [effect runtime](../hosts/android/dengui-android/src/main/java/ai/dengui/android/EffectRuntime.kt)
and [subscription runtime](../hosts/android/dengui-android/src/main/java/ai/dengui/android/SubscriptionRuntime.kt)
now defer this work. Idle PSS dropped by 285 KiB at the median. Startup p50
fell by 4 ms while p95 increased by 6 ms. This workload never requests these
services. Measure first use separately for apps that do.

## iOS orders

The [same two clients](../benchmarks/ios-orders/README.md) start on the
million-order list. Each uses its standard iOS host. The prebuilt NSH
0.9.0 runner includes all native features. The iPhone 17 simulator ran
iOS 27.0 (24A434) on arm64. Each run used eight blocks in ABBA BAAB
order, one excluded warmup and five recorded launches per block. That
gives 20 new processes per framework per run. The simulator and OS caches
remain warm.

The [XCTest suite](../benchmarks/ios-orders/OrdersLaunchTests.swift)
checks selection, reversal, switching list length and scrolling before
timing. On each launch it checks the count, the first amount and a
hittable row after measurement. Apple's [launch metrics](https://developer.apple.com/documentation/xctest/xctapplicationlaunchmetric)
report time to first frame and time to a responsive app. Neither
identifies the first frame containing data.

| Run | App | First frame p50 / p95 (ms) | Responsive p50 / p95 (ms) |
| --- | --- | ---: | ---: |
| [A](./benchmarks/2026-12-13-ios-orders.json) | Dengui | 1,448.65 / 1,461.15 | 1,623.57 / 1,641.00 |
| A | NSH | 1,362.52 / 1,390.27 | 1,484.14 / 1,510.72 |
| [B](./benchmarks/2026-12-13-ios-orders-preload.json) | Dengui | 1,414.11 / 1,440.49 | 1,542.42 / 1,585.79 |
| B | NSH | 1,377.58 / 1,406.68 | 1,501.37 / 1,530.93 |

In B the [standalone Apple host](../hosts/apple/App/DenguiApp.swift)
populates the initial slice before window creation. Styled pages skip
the extra navigation container and avoid mounting placeholder controls.
The default HTTP and SQLite resources start on demand. No changes were
made to either client's UI for this experiment. NSH started sooner in
both runs. Its identical binary also varied between runs. The observed
gaps include run-to-run variation and several host changes together.
Re-run on a device before estimating end-user launch times. Compare
within each run, since the timing boundary differs from Android.

Recompute the nearest-rank percentiles offline with

```sh
moon run benchmarks/ios-orders/launch.mbtx verify docs/benchmarks/2026-12-13-ios-orders.json
moon run benchmarks/ios-orders/launch.mbtx verify docs/benchmarks/2026-12-13-ios-orders-preload.json
```

## Mobile Reader

The [MoonBit runner](../hosts/reading-frames.mbtx) launches three fresh processes per capture. The [Apple](../hosts/apple/Examples/ReadingFrames.swift) and [Android](../hosts/android/app/src/frames/java/ai/dengui/compose/ReadingFrames.kt) probes use the regular journal screen with motion enabled. After warmup they dispatch 40 log actions at 100 ms target intervals and allow another 400 ms for the last transition. Each action must add ten pages. The final title and entry count must agree at 400 pages and 40 entries. The probes record any intermediate states the host coalesces. Current Apple builds include an [idle sampling window](#idle-and-live-apple-windows) before dispatch.

Each cell is the median of three per-launch nearest-rank percentiles in milliseconds. All 21 launches produced 40 matching view observations each. Data collected on Darwin arm64 on 2026-12-13, MoonBit 0.1.20261126 with release cores. The iPhone 17 simulator ran iOS 27.0 with optimized Swift. The Android 16 arm64 emulator used SwiftShader and a debuggable Compose build for access to the trace file.

| Capture | Dispatch p50 | Dispatch p95 | View p50 | View p95 | Tick interval p95 |
| --- | ---: | ---: | ---: | ---: | ---: |
| [iOS before changes](./benchmarks/2026-12-13-ios-baseline.json) | 4.40 | 7.27 | 23.20 | 28.54 | 34.46 |
| [iOS direct decoding and reordered JSON probes](./benchmarks/2026-12-13-ios-trial.json) | 3.10 | 6.03 | 21.28 | 27.34 | 35.70 |
| [iOS with mid-publication subscriptions handled](./benchmarks/2026-12-13-ios-reader.json) | 2.48 | 6.17 | 22.76 | 29.91 | 34.50 |
| [iOS with on-demand history](./benchmarks/2026-12-13-ios-demand.json) | 2.09 | 3.60 | 20.16 | 26.28 | 34.33 |
| [Android before changes](./benchmarks/2026-12-13-android-reader.json) | 0.86 | 1.40 | 13.35 | 24.72 | 16.67 |
| [Android with on-demand history](./benchmarks/2026-12-13-android-demand.json) | 0.69 | 1.21 | 19.51 | 25.57 | 16.67 |
| [Android with on-demand history and keyed items](./benchmarks/2026-12-13-android-keyed.json) | 0.70 | 1.32 | 13.45 | 23.51 | 16.67 |

**Dispatch** covers the synchronous call on the main thread, including MoonBit, transport and host state updates. **View** runs from the same start to SwiftUI `onChange` or Compose `SideEffect` observing matching title and entry values. **Tick** measures the spacing of CADisplayLink or Choreographer timestamps. One pair of Android callbacks shared a timestamp. The trace retains both. These measurements exclude touch input and cannot establish when pixels reached the display. All three iOS changes reduced median dispatch time in these captures. The view and refresh tails varied in both directions.

The Android probes also captured Window FrameMetrics with zero reported losses. A display callback can occur without a window draw. The table shows median p95 durations in milliseconds and counts across all three launches.

| Android capture | Total | Layout and measurement | Drawing | Over deadline |
| --- | ---: | ---: | ---: | ---: |
| Before changes | 35.35 | 6.06 | 3.35 | 18 / 725 |
| On-demand history | 42.48 | 7.99 | 2.97 | 23 / 720 |
| On-demand history and keyed items | 33.77 | 4.68 | 3.16 | 9 / 735 |

The [Compose test](../hosts/android/dengui-android/src/test/java/ai/dengui/android/DengSemanticUITest.kt) verifies that prepending one record to a three-row window initializes a single new composition state. The two retained rows keep their original state. The timing captures are sequential emulator sessions. Scheduling varies between launches and the measurements cannot isolate the effect of state reuse on frame deadlines.

### Android row transitions

On 2026-12-13 the same Android 16 arm64 emulator ran two debuggable Compose builds with the same release MoonBit library. A used individual row entry animations and animated section size. B used the [section clock](./semantic-ui.md#adaptive-groups-and-transitions) and updated section size immediately. Both APKs used the same frame observer. A first attempt lost its adb connection during launch three. The four complete captures below ran in the order shown. Each contains three fresh processes, 120 observed updates and zero lost window reports.

View and window p95 are medians of the three launch percentiles. Layout and draw columns sum the reported durations across all frames in a capture, in milliseconds. The last column counts frames whose total duration exceeded their recorded deadline.

| Capture | View p95 ms | Window p95 ms | Layout ms | Draw ms | Over deadline / frames |
| --- | ---: | ---: | ---: | ---: | ---: |
| [A1](./benchmarks/2026-12-13-android-motion-a1.json) | 22.76 | 34.36 | 636.10 | 495.84 | 8 / 736 |
| [B1](./benchmarks/2026-12-13-android-motion-b1.json) | 16.91 | 48.81 | 578.25 | 215.42 | 117 / 161 |
| [B2](./benchmarks/2026-12-13-android-motion-b2.json) | 19.58 | 41.17 | 558.94 | 211.85 | 116 / 161 |
| [A2](./benchmarks/2026-12-13-android-motion-a2.json) | 19.99 | 34.33 | 623.95 | 506.20 | 9 / 734 |

Draw time across the two B captures fell by about 57%. Window p95 and missed deadlines worsened in both runs. A had six frames with a 16.67 ms deadline and 1,421 with a 50 ms deadline. B had 222 and 49 respectively. Every 16.67 ms frame in both builds exceeded that deadline. The frame populations differ because B stops drawing between rapid updates. These results leave hardware smoothness unresolved. They do not measure CPU or energy savings. The [runner](../hosts/reading-frames.mbtx) reports `windowTotals.byDeadlineUs` for each Android capture. It compares unrounded times before grouping deadlines by microsecond.

### Android window phases

On 2026-12-13 an Android 16 arm64 emulator using SwiftShader ran the following four captures in order. A used the section clock above. B also compared decoded actions by value, reused a callback that targets the current handler, and started text animation effects only for eligible changes. Both used debuggable Compose builds, the same release MoonBit library and the bounded [window trace](./semantic-ui.md#measuring-an-android-window). The observer in B also publishes closed traces to worker threads through a volatile field. Both builds exported on the main thread. Each capture contains three new processes with 40 updates each, with no lost reports or buffer overflow.

CPU is median process CPU time divided by elapsed time per launch, in cores. View p95 and window p95 are medians of launch percentiles in milliseconds. The next three columns are pooled median durations in milliseconds for the 111 frames per capture with 16.67 ms deadlines. The final column covers all deadlines.

| Capture | CPU | View p95 | Window p95 | Animation callbacks | Layout | GPU | Over deadline / frames |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| [A1](./benchmarks/2026-12-13-android-phases-a1.json) | 0.216 | 14.03 | 41.44 | 9.30 | 4.72 | 16.91 | 115 / 159 |
| [B1](./benchmarks/2026-12-13-android-phases-b1.json) | 0.194 | 25.74 | 40.28 | 8.39 | 4.15 | 16.18 | 117 / 157 |
| [B2](./benchmarks/2026-12-13-android-phases-b2.json) | 0.186 | 18.04 | 40.52 | 7.97 | 3.97 | 7.05 | 117 / 158 |
| [A2](./benchmarks/2026-12-13-android-phases-a2.json) | 0.205 | 12.88 | 40.51 | 9.00 | 4.64 | 16.46 | 116 / 160 |

Across six launches per variant the process used 5,534 ms (A) and 5,004 ms (B) of CPU over about 26.43 seconds each, a 9.6% reduction in this sample. Both B captures had worse view p95. Every frame with a 16.67 ms deadline exceeded it in both variants. GPU timings varied substantially. These runs do not establish a smoothness gain, performance on a physical device or a comparison with other frameworks.

The runner reports `windowPhases.byDeadlineUs` for newer captures. [Android FrameMetrics](https://developer.android.com/reference/android/view/FrameMetrics#TOTAL_DURATION) phases can overlap. Read each timing separately. Animation callback time includes work performed by callbacks and cannot isolate the cost of visual effects. Older traces omit these phases. The runner rejects mixed formats, incomplete columns and capacity overflow.

### Android build variants

The `benchmark` APK uses release settings, a separate application ID and a
local debug signing key. It has no debugger flag. The `frames` APK is
debuggable. Both ran the same Compose code and release MoonBit library on an
Android 16 arm64 emulator with SwiftShader, 411 × 914 dp, 1× font scale and
motion enabled. Captures ran in [A1](./benchmarks/2026-12-13-android-variant-a1.json),
[B1](./benchmarks/2026-12-13-android-variant-b1.json),
[B2](./benchmarks/2026-12-13-android-variant-b2.json),
[A2](./benchmarks/2026-12-13-android-variant-a2.json) order.

These are **pooled** nearest-rank percentiles in milliseconds across six
cold process launches per variant. Each run reported its own build flags
and environment. Launch uses Activity Manager's `TotalTime`. View time ends
at the Compose observation. Window duration comes from FrameMetrics and has
no one-to-one mapping to actions.

| APK | Launch p50 | Dispatch p50 / p95 / p99 | View p50 / p95 / p99 | Window p50 / p95 / p99 | CPU cores | Late / frames |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| A · benchmark | 141 | 0.59 / 1.10 / 1.53 | 7.33 / 20.51 / 24.15 | 19.20 / 34.87 / 51.29 | 0.148 | 230 / 315 |
| B · frames | 597 | 0.80 / 1.54 / 1.91 | 11.58 / 22.78 / 26.24 | 21.65 / 38.27 / 46.01 | 0.194 | 234 / 314 |

Both runs observed all 240 actions and lost no window records. CPU use
totaled 3,914 vs 5,115 ms over about 26.43 seconds each. Build settings alone
made a substantial difference. Both variants missed every 16.67 ms deadline
(223 each), and window p99 was higher on A. Use the same variant for both
sides of a renderer comparison. These figures cannot predict hardware GPU
performance or a ranking in GUI Bench.

### Reproduce mobile measurements

Boot a test simulator or emulator, keep it unlocked and leave motion enabled. The measurement builds use separate application IDs. Select a specific iOS simulator by setting `DENGUI_SIMULATOR_UDID` or use one booted simulator.

```sh
moon run hosts/ios/build-reading.mbtx frames
xcrun simctl install "${DENGUI_SIMULATOR_UDID:-booted}" dist/ios-frames/reading.app
moon run hosts/reading-frames.mbtx ios
```

For Android, set `ANDROID_HOME` and `ANDROID_SERIAL` to the SDK path and the test emulator serial. Set `ABI=x86_64` for an x86 emulator.

```sh
export ABI="${ABI:-arm64-v8a}"
./hosts/android/build.sh --entry demos/reading/app --abi "$ABI" release
DENGUI_ANDROID_EXAMPLE=reading _build/gradle-dist/gradle-8.13/bin/gradle \
  -p hosts/android --no-daemon :app:assembleFrames :app:assembleBenchmark
"$ANDROID_HOME/platform-tools/adb" -s "$ANDROID_SERIAL" install -r \
  hosts/android/app/build/outputs/apk/frames/app-frames.apk
moon run hosts/reading-frames.mbtx android
"$ANDROID_HOME/platform-tools/adb" -s "$ANDROID_SERIAL" install -r \
  hosts/android/app/build/outputs/apk/benchmark/app-benchmark.apk
moon run hosts/reading-frames.mbtx android release
moon run hosts/reading-frames.mbtx pool dist/frames/android-release.json
moon run hosts/reading-frames.mbtx pool docs/benchmarks/2026-12-13-android-variant-a?.json
moon run hosts/reading-frames.mbtx pool docs/benchmarks/2026-12-13-android-variant-b?.json
```

Find the latest three-launch capture under `dist/frames/ios.json` or `dist/frames/android.json`. Each raw event contains start time, duration, entry count and page count. Each view observation contains entry count and time. Window records contain intended vsync time, total duration, layout, drawing and deadline. All times are monotonic milliseconds relative to the sampling window. The runner rejects stale launch tokens and inconsistent event or view sequences. CI compiles the probes and recomputes the recorded summaries offline. No simulator or speed threshold is required for verification.

```sh
moon run hosts/reading-frames.mbtx verify docs/benchmarks/2026-12-13-ios-*.json \
  docs/benchmarks/2026-12-13-macos-*.json \
  docs/benchmarks/2026-12-13-android-*.json
```

### Shared Apple Reader

The [app](../hosts/apple/Examples/ReadingApp.swift) and [probe](../hosts/apple/Examples/ReadingFrames.swift) now compile for both Apple targets. On a Mac with Xcode, run these commands in a graphical session with motion enabled. Leave the window visible at its default size throughout the three launches.

```sh
moon run hosts/macos/build-reading.mbtx frames
moon run hosts/reading-frames.mbtx macos
moon run hosts/reading-frames.mbtx verify dist/frames/macos.json
```

These captures use the same 40-action sequence and percentile calculation as the mobile runs. Both were recorded on 2026-12-13 with optimized Swift and release MoonBit. Each row reports the median of three per-launch percentiles in milliseconds. All 240 title and entry updates were observed. The viewport is the SwiftUI content area in points.

| Target | Viewport | Dispatch p50 | Dispatch p95 | View p50 | View p95 | Tick interval p95 |
| --- | --- | ---: | ---: | ---: | ---: | ---: |
| [macOS 27.0.1 arm64](./benchmarks/2026-12-13-macos-shared.json) | 940 × 708 @2x | 2.45 | 4.15 | 19.42 | 22.63 | 47.19 |
| [iPhone 17 simulator, iOS 27](./benchmarks/2026-12-13-ios-shared.json) | 402 × 778 @3x | 1.08 | 2.13 | 17.84 | 22.96 | 28.49 |

The per-launch p95 display callback intervals ranged from 43.46 to 47.38 ms on macOS and 16.67 to 56.33 ms in the simulator. These intervals leave visible smoothness unresolved. The timings exclude compositor presentation and the two targets use different layouts. New Apple traces include the final environment. Verification checks for an active host with motion enabled, consistent viewport size, display scale and font scale across the three launches. The runner still accepts earlier iOS captures without environment data as a separate set.

### Idle and live Apple windows

Use the same launch commands above. The current Apple probe waits one second, records about 4.4 seconds of idle time, then starts the 40-action sequence. The same display link runs throughout. Each phase records the display timestamps, the actual arrival times of the callbacks on the main thread, elapsed wall time and CPU time across the app process. CPU percentage is process time divided by elapsed time, with 100% representing one fully occupied core. The idle measurement includes the probe itself.

The Mac runs use a 940 × 708 pt content area. The iPhone 17 simulator uses 402 × 778 pt. All 21 launches observed all 40 updates. Times below are medians of three per-launch p95 values in milliseconds. CPU columns show median utilization. All captures used motion enabled on 2026-12-13.

| Capture | CPU idle | CPU live | Callback idle | Callback live | Tick live | Dispatch | View |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| [Mac, faster snapshot decoding](./benchmarks/2026-12-13-macos-decode.json) | 0.67% | 35.23% | 16.74 | 36.87 | 44.24 | 3.07 | 21.82 |
| [Mac, also settling rapid row changes](./benchmarks/2026-12-13-macos-motion.json) | 0.61% | 24.10% | 16.73 | 33.38 | 36.91 | 3.05 | 21.37 |
| [Mac, reusing literal card rows](./benchmarks/2026-12-13-macos-reuse.json) | 0.64% | 21.72% | 16.73 | 33.34 | 33.33 | 3.27 | 17.76 |
| [Mac, reuse extended to localized rows and native lists](./benchmarks/2026-12-13-macos-resolved.json) | 0.68% | 20.68% | 16.75 | 33.35 | 35.59 | 3.10 | 17.66 |
| [iOS simulator, decoding and transition changes](./benchmarks/2026-12-13-ios-motion.json) | 0.60% | 17.07% | 17.23 | 33.34 | 37.33 | 3.02 | 23.52 |
| [iOS simulator, reusing literal card rows](./benchmarks/2026-12-13-ios-reuse.json) | 0.36% | 15.04% | 17.25 | 33.33 | 34.66 | 3.76 | 21.58 |
| [iOS simulator, reuse extended to localized rows and native lists](./benchmarks/2026-12-13-ios-resolved.json) | 0.58% | 12.27% | 17.25 | 18.20 | 16.67 | 4.17 | 29.83 |

At 10 Hz the recent list changes every 100 ms while its transition lasts 180 ms. The [section policy](./semantic-ui.md#adaptive-groups-and-transitions) stops starting overlapping transitions. In these sequential Mac runs the median live CPU cost dropped by about 32%. Both targets still showed callback gaps of roughly twice the idle interval. The iOS tick p95 was higher than the earlier 28.49 ms capture, which lacked the idle phase. These captures cannot isolate scheduling differences or establish a device frame rate.

The [SwiftUI renderer](../hosts/apple/DengSemanticUI.swift) compares row content, resolved labels and actions before reusing a row. Relative to the transition changes alone, both final builds used less live CPU and had higher dispatch p95. View p95 fell on Mac and rose on the simulator, where individual launches ranged from 14.37 to 30.00 ms. The runs use the same Reader workload throughout. They do not isolate the cost of localization or native lists. History stays closed during timing, so dismissal is tested separately.

In a separate [macOS window test](../hosts/macos/ReadingWindowTests.swift), opening, bookmarking, undoing and dismissing History preceded ten more inserts. Before the changes this caused ten extra page reads after dismissal and 110 SwiftUI row body evaluations. Afterward it caused zero additional reads and 40 row body evaluations. The test also checks that the descriptor was released, the reused controls still work and a reopened sheet shows the latest rows. Body counts measure SwiftUI work in the instrumented window, distinct from display frames. The timing builds omit these counters.

### Apple host decoding

The [Swift test](../hosts/apple/Tests/DenguiAppleTests/DengSemanticUITests.swift) prebuilds 100 revisions of the same [MoonBit screen](../demos/reading/__snapshot__/journal.json) with distinct titles. The subscription path updates one live typed box. The snapshot path calls `decodeSlice` after each step. Both maintain the raw snapshot. This measures applying JSON steps on macOS without the foreign function call, layout or display. The initial experiment alternated which path ran first over ten pairs.

| [Median batch mean](./benchmarks/2026-12-13-apple-reader-decode.json) | Subscription ms/update | Snapshot ms/update |
| --- | ---: | ---: |
| Original Swift host | 1.813 | 1.795 |
| Decode subscriptions from the incoming step | 1.701 | 1.828 |
| Also try strings and objects earlier in JSONValue | 0.917 | 1.071 |

The last change avoids many failed scalar decodes on the journal's nested objects and labels. Boolean-heavy payloads can incur more failed probes. Each version ran in a separate process.

For MoonBit bridge steps of at least 1,024 bytes containing slices, [DengCore](../hosts/apple/DengCore.swift) now uses Foundation's JSON type information to build the raw snapshot. Typed observers still decode from the incoming bytes. If the conversion encounters a decimal representation with different rounding behavior or cannot convert the snapshot, it falls back to the ordinary decoder. Small updates, debug responses and external steps use the ordinary decoder directly.

The [paired run](./benchmarks/2026-12-13-apple-paired.json) rotates four paths in the same process over twelve batches. Values are medians of batch means in milliseconds per update. Both runs checked the resulting raw slices and typed screens for equality.

| Mac workload | Ordinary subscription | Ordinary snapshot | Bridge subscription | Bridge snapshot |
| --- | ---: | ---: | ---: | ---: |
| During simulator tests | 0.960 | 1.087 | 0.318 | 0.460 |
| After simulator shutdown | 0.928 | 1.065 | 0.317 | 0.461 |

To reproduce the paired run, read each output array in the column order above.

```sh
DENGUI_MEASURE_READER=1 swift test -c release --package-path hosts/apple \
  --filter testReaderSubscriptionMatchesSnapshot
```

## Comparison limits

[GUI Bench](https://huacnlee.github.io/gui-bench/) uses a Wayland compositor, injected input and GPU timing. These browser workloads use programmatic scrolling, container resizing and synthetic actions. The browser implementation has local customer names, message text and responsive breakpoints. Real pointer and keyboard latency, wheel and fling behavior, cold start, idle memory and compositor timing remain unmeasured here. Run those under the same upstream runner and hardware before ranking frameworks.
