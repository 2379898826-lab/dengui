///|
/// Pure helpers for building MoonBit foreign_library packages into iOS XCFrameworks
/// and Android NDK shared libraries (`dengui build ios-sim | xcframework | android-ndk`).

///|
/// Strip trailing slashes (except root `"/"`) and leading `"./"` segments.
pub fn normalize_path(path : String) -> String {
  let mut p = path.trim().to_owned()
  while p.has_prefix("./") && p.length() > 2 {
    p = p[2:].to_owned()
  }
  while p.has_suffix("/") && p.length() > 1 {
    p = p[:p.length() - 1].to_owned()
  }
  if p == "" {
    "."
  } else {
    p
  }
}

///|
/// Join `base` and `child`, returning `child` unchanged when it is absolute.
pub fn join_path(base : String, child : String) -> String {
  let c = normalize_path(child)
  if c.has_prefix("/") {
    return c
  }
  let b = normalize_path(base)
  if c == "." {
    return b
  }
  if b == "." {
    return c
  }
  if b == "/" {
    "/" + c
  } else {
    b + "/" + c
  }
}

///|
/// Resolve `path` against `cwd` when `path` is relative.
pub fn resolve_path(cwd : String, path : String) -> String {
  let trimmed = path.trim().to_owned()
  if trimmed == "" {
    return normalize_path(cwd)
  }
  if trimmed.has_prefix("/") {
    normalize_path(trimmed)
  } else {
    join_path(cwd, trimmed)
  }
}

///|
/// Return the parent directory of `path`, or `"."` if none.
pub fn dir_name(path : String) -> String {
  let p = normalize_path(path)
  if p == "/" {
    return "/"
  }
  match p.rev_find("/") {
    Some(0) => "/"
    Some(idx) if idx > 0 => p[:idx].to_owned()
    _ => "."
  }
}

///|
/// Return the final path component of `path`.
pub fn base_name(path : String) -> String {
  let p = normalize_path(path)
  if p == "/" {
    return "/"
  }
  match p.rev_find("/") {
    Some(idx) => p[idx + 1:].to_owned()
    None => p
  }
}

///|
/// Compute `child` relative to `root` when `child` is strictly inside `root`,
/// or `Some(".")` when they are equal.
pub fn relative_subpath(root : String, child : String) -> String? {
  let r = normalize_path(root)
  let c = normalize_path(child)
  if r == c {
    return Some(".")
  }
  let prefix = if r == "/" { "/" } else { r + "/" }
  if c.has_prefix(prefix) {
    Some(c[prefix.length():].to_owned())
  } else {
    None
  }
}

///|
fn strip_line_comment(line : String) -> String {
  match line.find("//") {
    Some(idx) => line[:idx].to_owned()
    None => line
  }
}

///|
/// Extract package import specs from the non-test `import { ... }` block of a `moon.pkg` file.
/// Preserves aliases such as `"pkg/path" @alias` when present.
pub fn parse_moon_pkg_imports(pkg_text : String) -> Array[String] {
  let imports : Array[String] = []
  let lines = pkg_text.split("\n").map(fn(v) { v.to_owned() }).collect()
  let mut in_import = false
  for raw_line in lines {
    let line = strip_line_comment(raw_line).trim().to_owned()
    if line == "" {
      continue
    }
    if !in_import {
      if line.has_prefix("import") && line.contains("{") {
        // Ignore single-line empty `import {}` or capture inline entries if any,
        // and ignore `import { ... } for "test"` blocks.
        if line.contains("}") && line.contains("for ") {
          continue
        }
        in_import = true
        if line.contains("}") {
          in_import = false
        }
      }
      continue
    }
    if line.has_prefix("}") {
      // Skip `for "test"` / `for "wbtest"` blocks: if the closing brace is followed
      // by `for `, discard entries collected for this block.
      if line.contains("for ") {
        // A non-test import block never ends with `} for "..."`; however if someone
        // wrote `import {\n  ...\n} for "test"` we don't want those in the wrapper.
        // We only support removing the current block when it was marked `for "..."`.
        // Since non-test blocks always precede test blocks, clear only if needed:
        // actually track block entries separately!
        ()
      }
      in_import = false
      continue
    }
  }
  // Second pass tracking per-block entries cleanly so `for "test"` blocks are never included.
  let out : Array[String] = []
  let mut block : Array[String] = []
  let mut inside = false
  for raw_line in lines {
    let line = strip_line_comment(raw_line).trim().to_owned()
    if line == "" {
      continue
    }
    if !inside {
      if line.has_prefix("import") && line.contains("{") {
        inside = true
        block = []
        match line.find("{") {
          Some(open_idx) => {
            let rest = line[open_idx + 1:].to_owned()
            match rest.find("}") {
              Some(close_idx) => {
                let inner = rest[:close_idx].trim().to_owned()
                let tail = rest[close_idx + 1:].trim().to_owned()
                if inner != "" && !tail.has_prefix("for") {
                  for item in inner.split(",") {
                    let clean = item.trim().to_owned()
                    if clean != "" {
                      out.push(clean)
                    }
                  }
                }
                inside = false
              }
              None => ()
            }
          }
          None => ()
        }
      }
      continue
    }
    match line.find("}") {
      Some(close_idx) => {
        let before = line[:close_idx].trim().to_owned()
        if before != "" {
          for item in before.split(",") {
            let clean = item.trim().to_owned()
            if clean != "" {
              block.push(clean)
            }
          }
        }
        let after = line[close_idx + 1:].trim().to_owned()
        if !after.has_prefix("for") {
          for entry in block {
            out.push(entry)
          }
        }
        block = []
        inside = false
      }
      None => {
        let clean = if line.has_suffix(",") {
          line[:line.length() - 1].trim().to_owned()
        } else {
          line
        }
        if clean != "" && clean.has_prefix("\"") {
          block.push(clean)
        }
      }
    }
  }
  ignore(imports)
  out
}

///|
/// Generate the temporary `moon.pkg` used when cross-compiling a `foreign_library`
/// entry package for an iOS Simulator or Device slice.
pub fn render_ios_xcf_moon_pkg(
  imports : Array[String],
  target : String,
  sdk_path : String,
  min_flag : String,
  mbt_files : Array[String],
) -> String {
  let mut out = "import {\n"
  for imp in imports {
    let clean = imp.trim().to_owned()
    if clean != "" {
      if clean.has_prefix("\"") {
        out = out + "  \{clean},\n"
      } else {
        out = out + "  \"\{clean}\",\n"
      }
    }
  }
  out = out + "}\n\n"
  out = out + "pkgtype(kind: \"foreign_library\")\n\n"
  out = out + "options(\n"
  out = out + "  link: {\n"
  out = out + "    \"native\": {\n"
  out = out +
    "      \"cc-flags\": \"-target \{target} -isysroot \{sdk_path} \{min_flag}\",\n"
  out = out + "    },\n"
  out = out + "  },\n"
  out = out + "  targets: {\n"
  for tf in mbt_files {
    out = out + "    \"\{tf}\": [ \"native\" ],\n"
  }
  out = out + "  },\n"
  out = out + ")\n\n"
  out = out + "warnings = \"-unused_package\"\n"
  out
}

///|
/// Parse newline-delimited JSON output from `moon build --output-json` and return
/// the last native artifact archive path.
pub fn parse_native_artifact_from_moon_log(log_text : String) -> String? {
  let mut path : String? = None
  for raw_line in log_text.split("\n") {
    let line = raw_line.trim().to_owned()
    if line == "" {
      continue
    }
    let parsed = @json.parse(line) catch { _ => continue }
    if string_field(parsed, "$message_type") == "artifact" &&
      string_field(parsed, "target_backend") == "native" {
      let candidate = string_field(parsed, "path")
      if candidate != "" {
        path = Some(candidate)
      }
    }
  }
  path
}

///|
/// Map an Android ABI name to its NDK Clang target triple.
pub fn android_abi_triple(abi : String) -> String? {
  match abi.trim().to_owned() {
    "arm64-v8a" => Some("aarch64-linux-android")
    "x86_64" => Some("x86_64-linux-android")
    "armeabi-v7a" => Some("armv7a-linux-androideabi")
    _ => None
  }
}

///|
/// Parse a comma-separated list of Android ABIs (defaulting to `["arm64-v8a"]`).
pub fn parse_abi_list(raw : String) -> Array[String] {
  let out : Array[String] = []
  for part in raw.split(",") {
    let trimmed = part.trim().to_owned()
    if trimmed != "" {
      out.push(trimmed)
    }
  }
  if out.length() == 0 {
    out.push("arm64-v8a")
  }
  out
}
