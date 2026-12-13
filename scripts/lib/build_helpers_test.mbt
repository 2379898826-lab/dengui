///|
test "path helpers normalize, resolve, and compute relative subpaths" {
  inspect(@lib.normalize_path("./foo/bar/"), content="foo/bar")
  inspect(
    @lib.join_path("/Users/haolin/App/mobile", "./core/app"),
    content="/Users/haolin/App/mobile/core/app",
  )
  inspect(
    @lib.join_path("/Users/haolin/App/mobile", "/opt/dengui"),
    content="/opt/dengui",
  )
  inspect(
    @lib.resolve_path("/Users/haolin/dengui", "../Madolumo/App/mobile/core"),
    content="/Users/haolin/dengui/../Madolumo/App/mobile/core",
  )
  inspect(@lib.dir_name("/a/b/c"), content="/a/b")
  inspect(@lib.base_name("/a/b/c/"), content="c")
  debug_inspect(
    @lib.relative_subpath("/repo/core", "/repo/core/app"),
    content="Some(\"app\")",
  )
  debug_inspect(
    @lib.relative_subpath("/repo/core", "/repo/core"),
    content="Some(\".\")",
  )
  debug_inspect(
    @lib.relative_subpath("/repo/core", "/other/app"),
    content="None",
  )
}

///|
test "parse_moon_pkg_imports extracts runtime imports and skips test blocks" {
  let pkg =
    #|import {
    #|  "dengui/bridge", // runtime bridge
    #|  "madolumo/mobile" @mobile,
    #|}
    #|
    #|import {
    #|  "dengui/testing",
    #|} for "test"
    #|
    #|pkgtype(kind: "foreign_library")
  let imports = @lib.parse_moon_pkg_imports(pkg)
  inspect(imports.length(), content="2")
  inspect(imports[0], content="\"dengui/bridge\"")
  inspect(imports[1], content="\"madolumo/mobile\" @mobile")
}

///|
test "render_ios_xcf_moon_pkg emits foreign_library native cc-flags and targets" {
  let rendered = @lib.render_ios_xcf_moon_pkg(
    ["\"dengui/bridge\"", "\"madolumo/mobile\""],
    "arm64-apple-ios17.0-simulator",
    "/SDKs/iPhoneSimulator.sdk",
    "-mios-simulator-version-min=17.0",
    ["entry.mbt"],
  )
  assert_true(rendered.contains("\"dengui/bridge\","))
  assert_true(rendered.contains("\"madolumo/mobile\","))
  assert_true(rendered.contains("pkgtype(kind: \"foreign_library\")"))
  assert_true(
    rendered.contains(
      "-target arm64-apple-ios17.0-simulator -isysroot /SDKs/iPhoneSimulator.sdk -mios-simulator-version-min=17.0",
    ),
  )
  assert_true(rendered.contains("\"entry.mbt\": [ \"native\" ],"))
}

///|
test "parse_native_artifact_from_moon_log extracts native artifact path" {
  let log =
    #|not json
    #|{"$message_type":"diagnostic","level":"info"}
    #|{"$message_type":"artifact","target_backend":"js","path":"/tmp/out.js"}
    #|{"$message_type":"artifact","target_backend":"native","path":"/tmp/core/_build/native/release/build/app/libapp.a"}
  debug_inspect(
    @lib.parse_native_artifact_from_moon_log(log),
    content="Some(\"/tmp/core/_build/native/release/build/app/libapp.a\")",
  )
  debug_inspect(
    @lib.parse_native_artifact_from_moon_log("no artifacts"),
    content="None",
  )
}

///|
test "android_abi_triple and parse_abi_list handle supported ABIs" {
  debug_inspect(
    @lib.android_abi_triple("arm64-v8a"),
    content="Some(\"aarch64-linux-android\")",
  )
  debug_inspect(
    @lib.android_abi_triple("x86_64"),
    content="Some(\"x86_64-linux-android\")",
  )
  debug_inspect(@lib.android_abi_triple("mips"), content="None")
  debug_inspect(@lib.parse_abi_list(""), content="[\"arm64-v8a\"]")
  debug_inspect(
    @lib.parse_abi_list("arm64-v8a, x86_64"),
    content="[\"arm64-v8a\", \"x86_64\"]",
  )
}

///|
test "iOS packages keep conditional imports intact and exclude test dependencies" {
  let pkg =
    #|import { "base", "path/to/helper" @helper,
    #|  "other" }
    #|#cfg(target="js")
    #|// These two blocks intentionally share an alias.
    #|import { "browser" @platform }
    #|#cfg(
    #|  target="native"
    #|)
    #|import {
    #| "apple" @platform,
    #|}
    #|#cfg(target="js") import { "unused" } for "test"
    #|import { "test-only" }
    #|for "wbtest"
  let imports = @lib.parse_moon_pkg_imports(pkg)
  assert_eq(imports.length(), 5)
  assert_eq(imports[1], "\"path/to/helper\" @helper")
  let rendered = @lib.render_ios_xcf_moon_pkg(
    imports,
    "arm64-apple-ios17.0",
    "/sdk",
    "-mios-version-min=17.0",
    ["entry.mbt"],
  )
  assert_true(
    rendered.contains("#cfg(target=\"js\")\nimport { \"browser\" @platform }"),
  )
  assert_true(
    rendered.contains(
      "#cfg( target=\"native\" )\nimport {\n\"apple\" @platform,",
    ),
  )
  assert_false(rendered.contains("\"test-only\""))
  assert_false(rendered.contains("\"unused\""))
}
