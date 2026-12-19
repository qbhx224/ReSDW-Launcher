use encoding_rs::{GB18030, UTF_16BE, UTF_16LE};
use rayon::prelude::*;
use serde::Serialize;
use serde_json::{Map, Value};
use std::borrow::Cow;
use std::collections::{HashMap, HashSet};
use std::fs;
use std::path::{Path, PathBuf};
use walkdir::WalkDir;

fn get_ci<'a>(map: &'a Map<String, Value>, key: &str) -> Option<&'a Value> {
    if let Some(v) = map.get(key) {
        return Some(v);
    }
    map.iter()
        .find(|(k, _)| k.eq_ignore_ascii_case(key))
        .map(|(_, v)| v)
}

fn get_ci_str(map: &Map<String, Value>, key: &str) -> Option<String> {
    get_ci(map, key).and_then(|v| v.as_str()).map(str::to_owned)
}

fn get_ci_bool(map: &Map<String, Value>, key: &str) -> Option<bool> {
    get_ci(map, key).and_then(|v| v.as_bool())
}

#[derive(Debug, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct ScannedMod {
    pub unique_id: String,
    pub name: String,
    pub author: String,
    pub version: String,
    pub description: String,
    pub folder_path: String,
    pub enabled: bool,
    pub has_config: bool,
    pub is_content_pack: bool,
    pub content_pack_for: Option<String>,
    pub required_dependencies: Vec<String>,
    pub missing_dependencies: Vec<String>,
    pub disabled_dependencies: Vec<String>,
    pub is_duplicate: bool,
    pub broken: bool,
    pub broken_reason: Option<String>,
    pub update_keys: Vec<String>,
    pub url: String,
}

#[derive(Debug, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct ModScanReport {
    pub ok: bool,
    pub mods: Vec<ScannedMod>,
    pub duplicate_ids: Vec<String>,
    pub error: Option<String>,
}

fn decode_manifest_bytes(bytes: &[u8]) -> Cow<'_, str> {
    if let Ok(text) = std::str::from_utf8(bytes) {
        return Cow::Borrowed(text);
    }

    if bytes.starts_with(b"\xff\xfe") {
        UTF_16LE.decode(bytes).0
    } else if bytes.starts_with(b"\xfe\xff") {
        UTF_16BE.decode(bytes).0
    } else {
        // Some legacy manifests have a UTF-8 BOM followed by GBK data.
        let bytes = bytes.strip_prefix(b"\xef\xbb\xbf").unwrap_or(bytes);
        GB18030.decode(bytes).0
    }
}

/// Strip UTF-8 BOM and simple JSON5 comments (`//` and `/* */`) common in Stardew mod manifests.
fn strip_json_comments(input: &str) -> String {
    let s = input.strip_prefix('\u{feff}').unwrap_or(input);
    let bytes = s.as_bytes();
    let mut out = String::with_capacity(s.len());
    let mut i = 0;
    let mut in_str = false;
    let mut escape = false;

    while i < bytes.len() {
        let c = bytes[i];
        if in_str {
            let ch = s[i..].chars().next().unwrap();
            out.push(ch);
            if escape {
                escape = false;
            } else if ch == '\\' {
                escape = true;
            } else if ch == '"' {
                in_str = false;
            }
            i += ch.len_utf8();
            continue;
        }
        if c == b'"' {
            in_str = true;
            out.push('"');
            i += 1;
        } else if c == b'/' && i + 1 < bytes.len() && bytes[i + 1] == b'/' {
            i += 2;
            while i < bytes.len() && bytes[i] != b'\n' {
                i += 1;
            }
        } else if c == b'/' && i + 1 < bytes.len() && bytes[i + 1] == b'*' {
            i += 2;
            while i + 1 < bytes.len() && !(bytes[i] == b'*' && bytes[i + 1] == b'/') {
                i += 1;
            }
            i = (i + 2).min(bytes.len());
        } else {
            let ch = s[i..].chars().next().unwrap();
            out.push(ch);
            i += ch.len_utf8();
        }
    }

    // Also strip trailing commas before `}` or `]`
    let mut cleaned = String::with_capacity(out.len());
    let chars: Vec<char> = out.chars().collect();
    let mut idx = 0;
    let mut str_mode = false;
    let mut esc = false;
    while idx < chars.len() {
        let ch = chars[idx];
        if str_mode {
            cleaned.push(ch);
            if esc {
                esc = false;
            } else if ch == '\\' {
                esc = true;
            } else if ch == '"' {
                str_mode = false;
            }
            idx += 1;
            continue;
        }
        if ch == '"' {
            str_mode = true;
            cleaned.push(ch);
            idx += 1;
        } else if ch == ',' {
            let mut look = idx + 1;
            while look < chars.len() && chars[look].is_whitespace() {
                look += 1;
            }
            if look < chars.len() && (chars[look] == '}' || chars[look] == ']') {
                idx += 1; // skip trailing comma
            } else {
                cleaned.push(',');
                idx += 1;
            }
        } else {
            cleaned.push(ch);
            idx += 1;
        }
    }
    cleaned
}

fn format_version(v: Option<&Value>) -> String {
    match v {
        Some(Value::String(s)) => s.clone(),
        Some(Value::Object(map)) => {
            let maj = get_ci(map, "MajorVersion").and_then(|x| x.as_i64()).unwrap_or(0);
            let min = get_ci(map, "MinorVersion").and_then(|x| x.as_i64()).unwrap_or(0);
            let pat = get_ci(map, "PatchVersion").and_then(|x| x.as_i64()).unwrap_or(0);
            format!("{maj}.{min}.{pat}")
        }
        _ => "0.0.0".to_string(),
    }
}

fn resolve_mod_url(update_keys: &[String]) -> String {
    for raw in update_keys {
        let Some((site, rest)) = raw.split_once(':') else {
            continue;
        };
        let site = site.trim().to_ascii_lowercase();
        let id = rest.split('@').next().unwrap_or("").trim();
        if id.is_empty() {
            continue;
        }
        if site == "nexus" && id.chars().all(|c| c.is_ascii_digit()) {
            return format!("https://www.nexusmods.com/stardewvalley/mods/{id}");
        }
        if site == "github" && id.contains('/') {
            return format!("https://github.com/{id}");
        }
        if site == "moddrop" && id.chars().all(|c| c.is_ascii_digit()) {
            return format!("https://www.moddrop.com/stardew-valley/mods/{id}");
        }
        if site == "curseforge" && id.chars().all(|c| c.is_ascii_digit()) {
            return format!("https://www.curseforge.com/projects/{id}");
        }
    }
    String::new()
}

fn collect_manifest_folders(root: &Path, enabled: bool) -> Vec<(PathBuf, bool)> {
    if !root.exists() {
        return Vec::new();
    }
    let mut found = Vec::new();
    let mut it = WalkDir::new(root).follow_links(false).into_iter();
    while let Some(Ok(entry)) = it.next() {
        if !entry.file_type().is_dir() {
            continue;
        }
        let dir = entry.path();
        if dir == root {
            continue;
        }
        if let Some(name) = dir.file_name().and_then(|n| n.to_str()) {
            if name.starts_with('.') {
                it.skip_current_dir();
                continue;
            }
        }
        if dir.join("manifest.json").is_file() {
            found.push((dir.to_path_buf(), enabled));
            it.skip_current_dir();
        }
    }
    found
}

fn make_broken_mod(dir: &Path, folder_name: &str, enabled: bool, reason: String) -> ScannedMod {
    ScannedMod {
        unique_id: format!("broken:{folder_name}"),
        name: folder_name.to_string(),
        author: "未知".to_string(),
        version: "损坏".to_string(),
        description: format!("manifest.json 解析失败：{reason}"),
        folder_path: dir.to_string_lossy().into_owned(),
        enabled,
        has_config: dir.join("config.json").is_file(),
        is_content_pack: false,
        content_pack_for: None,
        required_dependencies: Vec::new(),
        missing_dependencies: Vec::new(),
        disabled_dependencies: Vec::new(),
        is_duplicate: false,
        broken: true,
        broken_reason: Some(reason),
        update_keys: Vec::new(),
        url: String::new(),
    }
}

/// Scan both `mods_dir` (enabled) and `disabled_dir` (disabled) in parallel, preserving broken manifests
/// and detecting duplicates, missing dependencies, and disabled dependencies.
pub fn scan_mods(mods_dir: &Path, disabled_dir: &Path) -> ModScanReport {
    let mut folders = collect_manifest_folders(mods_dir, true);
    folders.extend(collect_manifest_folders(disabled_dir, false));

    let mut mods: Vec<ScannedMod> = folders
        .par_iter()
        .map(|(dir, enabled)| {
            let folder_name = dir
                .file_name()
                .map(|s| s.to_string_lossy().into_owned())
                .unwrap_or_else(|| "UnknownMod".to_string());

            let bytes = match fs::read(dir.join("manifest.json")) {
                Ok(bytes) => bytes,
                Err(e) => return make_broken_mod(dir, &folder_name, *enabled, e.to_string()),
            };
            let text = decode_manifest_bytes(&bytes);
            let cleaned = strip_json_comments(&text);
            let root_val: Value = match serde_json::from_str(&cleaned) {
                Ok(v) => v,
                Err(e) => return make_broken_mod(dir, &folder_name, *enabled, e.to_string()),
            };
            let Some(root_map) = root_val.as_object() else {
                return make_broken_mod(
                    dir,
                    &folder_name,
                    *enabled,
                    "manifest.json 根节点不是 JSON 对象".to_string(),
                );
            };

            let Some(unique_id) = get_ci_str(root_map, "UniqueID").filter(|s| !s.trim().is_empty())
            else {
                return make_broken_mod(
                    dir,
                    &folder_name,
                    *enabled,
                    "manifest.json 缺少 UniqueID 字段".to_string(),
                );
            };

            let mut req_deps = Vec::new();
            let content_pack_obj = get_ci(root_map, "ContentPackFor").and_then(|v| v.as_object());
            let is_content_pack = content_pack_obj.is_some();
            let mut content_pack_for = None;
            if let Some(id) = content_pack_obj.and_then(|pack| get_ci_str(pack, "UniqueID")) {
                let trimmed = id.trim();
                if !trimmed.is_empty() {
                    content_pack_for = Some(trimmed.to_owned());
                    req_deps.push(id);
                }
            }
            if let Some(deps) = get_ci(root_map, "Dependencies").and_then(|v| v.as_array()) {
                for dep in deps {
                    let Some(dep_map) = dep.as_object() else {
                        continue;
                    };
                    if get_ci_bool(dep_map, "IsRequired").unwrap_or(true) {
                        if let Some(id) = get_ci_str(dep_map, "UniqueID") {
                            if !id.trim().is_empty() {
                                req_deps.push(id);
                            }
                        }
                    }
                }
            }

            let update_keys: Vec<String> = get_ci(root_map, "UpdateKeys")
                .and_then(|v| v.as_array())
                .map(|arr| {
                    arr.iter()
                        .filter_map(|v| v.as_str())
                        .map(|s| s.trim().to_string())
                        .filter(|s| !s.is_empty())
                        .collect()
                })
                .unwrap_or_default();
            let url = resolve_mod_url(&update_keys);

            ScannedMod {
                unique_id,
                name: get_ci_str(root_map, "Name").unwrap_or(folder_name),
                author: get_ci_str(root_map, "Author").unwrap_or_else(|| "Unknown".to_string()),
                version: format_version(get_ci(root_map, "Version")),
                description: get_ci_str(root_map, "Description").unwrap_or_default(),
                folder_path: dir.to_string_lossy().into_owned(),
                enabled: *enabled,
                has_config: dir.join("config.json").is_file(),
                is_content_pack,
                content_pack_for,
                required_dependencies: req_deps,
                missing_dependencies: Vec::new(),
                disabled_dependencies: Vec::new(),
                is_duplicate: false,
                broken: false,
                broken_reason: None,
                update_keys,
                url,
            }
        })
        .collect();

    let mut enabled_counts: HashMap<String, usize> = HashMap::new();
    let mut enabled_ids: HashSet<String> = HashSet::new();
    let mut disabled_ids: HashSet<String> = HashSet::new();
    for m in &mods {
        if m.broken {
            continue;
        }
        let key = m.unique_id.to_ascii_lowercase();
        if m.enabled {
            *enabled_counts.entry(key.clone()).or_insert(0) += 1;
            enabled_ids.insert(key);
        } else {
            disabled_ids.insert(key);
        }
    }

    let mut duplicate_ids = Vec::new();
    for (id, cnt) in &enabled_counts {
        if *cnt > 1 {
            duplicate_ids.push(id.clone());
        }
    }
    duplicate_ids.sort();

    for m in &mut mods {
        if m.enabled && !m.broken {
            let key = m.unique_id.to_ascii_lowercase();
            m.is_duplicate = enabled_counts.get(&key).copied().unwrap_or(0) > 1;
            let mut seen_missing = HashSet::new();
            m.missing_dependencies = m
                .required_dependencies
                .iter()
                .filter(|dep| {
                    let lc = dep.to_ascii_lowercase();
                    !enabled_ids.contains(&lc) && seen_missing.insert(lc)
                })
                .cloned()
                .collect();
            m.disabled_dependencies = m
                .missing_dependencies
                .iter()
                .filter(|dep| disabled_ids.contains(&dep.to_ascii_lowercase()))
                .cloned()
                .collect();
        }
    }

    mods.sort_by(|a, b| {
        b.broken
            .cmp(&a.broken)
            .then_with(|| b.enabled.cmp(&a.enabled))
            .then_with(|| a.name.to_ascii_lowercase().cmp(&b.name.to_ascii_lowercase()))
    });

    ModScanReport {
        ok: true,
        mods,
        duplicate_ids,
        error: None,
    }
}

#[cfg(test)]
mod tests {
    use super::{decode_manifest_bytes, scan_mods};
    use std::fs;

    #[test]
    fn decodes_both_utf16_byte_orders() {
        assert_eq!(decode_manifest_bytes(b"\xff\xfe\x2d\x4e\x87\x65"), "中文");
        assert_eq!(decode_manifest_bytes(b"\xfe\xff\x4e\x2d\x65\x87"), "中文");
    }

    #[test]
    fn scans_case_insensitive_manifest_fields() {
        let base = std::env::temp_dir().join(format!("resdw-mods-test-{}", std::process::id()));
        let mods_dir = base.join("Mods");
        let disabled_dir = base.join("Disabled");
        let mod_dir = mods_dir.join("ExamplePack");
        let _ = fs::remove_dir_all(&base);
        fs::create_dir_all(&mod_dir).unwrap();
        fs::write(
            mod_dir.join("manifest.json"),
            r#"{
                "uniqueId": "Example.Pack",
                "name": "Example Pack",
                "aUtHoR": "Tester",
                "vErSiOn": { "majorversion": 1, "MinorVERSION": 2, "Patchversion": 3 },
                "contentpackfor": { "uniqueid": " Pathoschild.ContentPatcher " },
                "dEpendencies": [
                    { "uniqueId": "Example.Required", "ISREQUIRED": true },
                    { "UNIQUEID": "Example.Optional", "isrequired": false }
                ],
                "updatekeys": [" Nexus:42 "]
            }"#,
        )
        .unwrap();

        let report = scan_mods(&mods_dir, &disabled_dir);
        let _ = fs::remove_dir_all(&base);

        assert!(report.ok);
        assert_eq!(report.mods.len(), 1);
        let m = &report.mods[0];
        assert!(!m.broken, "unexpected broken: {:?}", m.broken_reason);
        assert_eq!(m.unique_id, "Example.Pack");
        assert_eq!(m.name, "Example Pack");
        assert_eq!(m.author, "Tester");
        assert_eq!(m.version, "1.2.3");
        assert!(m.is_content_pack);
        assert_eq!(m.content_pack_for.as_deref(), Some("Pathoschild.ContentPatcher"));
        assert_eq!(
            m.required_dependencies,
            vec![" Pathoschild.ContentPatcher ", "Example.Required"]
        );
        assert_eq!(m.url, "https://www.nexusmods.com/stardewvalley/mods/42");
    }
}
