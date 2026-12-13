# iOS indexed orders

This is the iPhone counterpart of [Android orders](../android-orders/README.md).
The two applications use the same respective sources on Android and iOS.
Dengui uses its standard SwiftUI host. NSH uses the prebuilt iOS runtime.
The benchmark uses XCTest on one dedicated simulator, without changes to
either app for instrumentation.

## Reproduce

Use an Apple Silicon Mac, Xcode with `xcresulttool get test-results`,
XcodeGen, MoonBit and [NSH 0.9.0](https://github.com/longbridge/nsh/releases/tag/v0.9.0)
with the iOS component. The recorded NSH build used the prebuilt runner,
with all native features enabled. Check its packaging log. Choose a booted
iPhone simulator with default text size, portrait orientation, normal
motion and no system prompts. Set `DENGUI_SIMULATOR_UDID` to its UDID.
Run from the root of the SDK. Keep the apps installed until collection.

```sh
moon build --target native --release scripts/cmd/dengui
DENGUI="$PWD/_build/native/release/build/scripts/cmd/dengui/dengui.exe"
"$DENGUI" build ios --source demos/gui_bench/catalog/catalog.mbt
WORK=$(mktemp -d)
nsh init "$WORK/orders" --template ts
cp benchmarks/android-orders/nsh/{App.tsx,nsh.json} "$WORK/orders/"
nsh check "$WORK/orders"
nsh package --target ios-simulator -o "$WORK/out" "$WORK/orders"

xcrun simctl install "$DENGUI_SIMULATOR_UDID" \
  dist/org.dengui.preview.pcatalog/ios/org.dengui.preview.pcatalog.app
xcrun simctl install "$DENGUI_SIMULATOR_UDID" "$WORK/out/Orders.app"
BUILD=_build/catalog-ios-ui
mkdir -p "$BUILD"
xcodegen generate -s hosts/ios/catalog-tests.yml -r "$BUILD" -p "$BUILD"
xcodebuild -project "$BUILD/CatalogTests.xcodeproj" -scheme Launch \
  -destination "platform=iOS Simulator,id=$DENGUI_SIMULATOR_UDID" \
  -derivedDataPath "$BUILD/DerivedData" -parallel-testing-enabled NO \
  -resultBundlePath "$WORK/Launch.xcresult" test
moon run benchmarks/ios-orders/launch.mbtx collect "$WORK/Launch.xcresult"
moon run benchmarks/ios-orders/launch.mbtx verify dist/ios-orders.json
```

## Protocol

The [UI test](OrdersLaunchTests.swift) checks the first two amounts,
selection across a reversal, a second selection, resetting to 10,000 orders
and scrolling. At the original iPhone 17 size both cards are 52 points tall
on a 72-point pitch. Their first rows start at different heights, around
453 points for Dengui and 429 for NSH. The title, controls and fonts
are native to each host.

The test alternates Dengui and NSH in eight blocks, A B B A then B A A B.
Each has [one excluded warmup and five recorded launches](https://developer.apple.com/documentation/xctest/xctmeasureoptions/iterationcount).
XCTest terminates and relaunches each app in a new process. It checks
the first order is hittable, displays $10.00 and belongs to a list of
one million each time. The Apple launch metrics measure the first frame
and [first frame plus main-thread responsiveness](https://developer.apple.com/documentation/xctest/xctapplicationlaunchmetric/init%28waituntilresponsive%3A%29).
They exclude the later correctness assertions. The assertions establish
eventual content, not which pixels appeared in the first frame.

`collect` checks the successful suite and reads the original measurement
arrays from the result bundle. It validates each Open and Launch activity,
device, order and sample count. It records hashes from the installed apps,
omitting the device ID, local paths and test log. The byte counts describe
simulator executables only. `verify` runs offline and reports nearest-rank
p50 and p95 across 20 observations per framework. Keep the unclipped raw
seconds in the report.

Simulator instrumentation, system caches and OS version affect the results.
Compare only within this protocol. Android's activity launch duration and
the upstream [GUI Bench compositor](https://huacnlee.github.io/gui-bench/)
use different timing boundaries.
