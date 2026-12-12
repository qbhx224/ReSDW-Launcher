pub mod archive;
pub mod mods;
pub mod xaba;

use std::ffi::{CStr, CString};
use std::os::raw::c_char;
use std::panic::{catch_unwind, AssertUnwindSafe};
use std::path::Path;

fn cstr_to_str<'a>(ptr: *const c_char) -> Option<&'a str> {
    if ptr.is_null() {
        return None;
    }
    unsafe { CStr::from_ptr(ptr).to_str().ok() }
}

fn to_c_json<T: serde::Serialize>(value: &T) -> *mut c_char {
    let json = serde_json::to_string(value)
        .unwrap_or_else(|e| format!("{{\"ok\":false,\"error\":\"Serialization error: {e}\"}}"));
    CString::new(json)
        .unwrap_or_else(|_| CString::new("{\"ok\":false,\"error\":\"NUL byte in output\"}").unwrap())
        .into_raw()
}

fn ffi_guard<F: FnOnce() -> *mut c_char>(f: F) -> *mut c_char {
    match catch_unwind(AssertUnwindSafe(f)) {
        Ok(ptr) => ptr,
        Err(payload) => {
            let msg = if let Some(s) = payload.downcast_ref::<&str>() {
                (*s).to_string()
            } else if let Some(s) = payload.downcast_ref::<String>() {
                s.clone()
            } else {
                "unknown panic".to_string()
            };
            let escaped = serde_json::to_string(&format!("Rust FFI panic: {msg}"))
                .unwrap_or_else(|_| "\"Rust FFI panic\"".to_string());
            let json = format!("{{\"ok\":false,\"error\":{escaped}}}");
            CString::new(json)
                .unwrap_or_else(|_| {
                    CString::new("{\"ok\":false,\"error\":\"Rust FFI panic\"}").unwrap()
                })
                .into_raw()
        }
    }
}

#[no_mangle]
pub extern "C" fn resdw_core_version() -> *mut c_char {
    ffi_guard(|| CString::new("resdw_core/0.3.0").unwrap().into_raw())
}

/// Frees a NUL-terminated C string previously allocated by `resdw_core`.
///
/// # Safety
/// `ptr` must either be null or a valid pointer previously returned by an FFI
/// function in this crate, and must be freed at most once.
#[no_mangle]
pub unsafe extern "C" fn resdw_free_string(ptr: *mut c_char) {
    let _ = catch_unwind(AssertUnwindSafe(|| {
        if !ptr.is_null() {
            let _ = CString::from_raw(ptr);
        }
    }));
}

#[no_mangle]
pub extern "C" fn resdw_extract_xaba_from_apk(
    apk_path: *const c_char,
    out_dir: *const c_char,
) -> *mut c_char {
    ffi_guard(|| {
        let Some(apk) = cstr_to_str(apk_path) else {
            return to_c_json(&xaba::XabaExtractResult {
                ok: false,
                extracted_count: 0,
                version: String::new(),
                error: Some("Invalid apk_path pointer".to_string()),
            });
        };
        let Some(out) = cstr_to_str(out_dir) else {
            return to_c_json(&xaba::XabaExtractResult {
                ok: false,
                extracted_count: 0,
                version: String::new(),
                error: Some("Invalid out_dir pointer".to_string()),
            });
        };
        let res = xaba::extract_xaba_from_apk(Path::new(apk), Path::new(out));
        to_c_json(&res)
    })
}

#[no_mangle]
pub extern "C" fn resdw_extract_stardew_content(
    apk_path: *const c_char,
    out_dir: *const c_char,
) -> *mut c_char {
    ffi_guard(|| {
        let (Some(apk), Some(out)) = (cstr_to_str(apk_path), cstr_to_str(out_dir)) else {
            return to_c_json(&archive::ArchiveExtractResult {
                ok: false,
                extracted_files: 0,
                error: Some("Invalid path pointer".to_string()),
            });
        };
        let res = archive::extract_stardew_content(Path::new(apk), Path::new(out));
        to_c_json(&res)
    })
}

#[no_mangle]
pub extern "C" fn resdw_extract_archive_safe(
    archive_path: *const c_char,
    out_dir: *const c_char,
) -> *mut c_char {
    resdw_extract_archive_safe_progress(archive_path, out_dir, None)
}

#[no_mangle]
pub extern "C" fn resdw_extract_archive_safe_progress(
    archive_path: *const c_char,
    out_dir: *const c_char,
    on_progress: Option<archive::ExtractProgressCallback>,
) -> *mut c_char {
    ffi_guard(|| {
        let (Some(arc), Some(out)) = (cstr_to_str(archive_path), cstr_to_str(out_dir)) else {
            return to_c_json(&archive::ArchiveExtractResult {
                ok: false,
                extracted_files: 0,
                error: Some("Invalid path pointer".to_string()),
            });
        };
        let res = archive::extract_archive_safe_with_progress(
            Path::new(arc),
            Path::new(out),
            on_progress,
        );
        to_c_json(&res)
    })
}

#[no_mangle]
pub extern "C" fn resdw_scan_mods_json(
    mods_dir: *const c_char,
    disabled_dir: *const c_char,
) -> *mut c_char {
    ffi_guard(|| {
        let (Some(m), Some(d)) = (cstr_to_str(mods_dir), cstr_to_str(disabled_dir)) else {
            return to_c_json(&mods::ModScanReport {
                ok: false,
                mods: Vec::new(),
                duplicate_ids: Vec::new(),
                error: Some("Invalid path pointer".to_string()),
            });
        };
        let report = mods::scan_mods(Path::new(m), Path::new(d));
        to_c_json(&report)
    })
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::fs;

    #[test]
    fn test_safe_join_blocks_zip_slip() {
        let root = Path::new("/tmp/mods");
        assert!(archive::safe_join(root, "CoolMod/manifest.json").is_ok());
        assert!(archive::safe_join(root, "../../evil.txt").is_err());
        assert!(archive::safe_join(root, "/etc/passwd").is_err());
    }

    #[test]
    fn test_scan_mods_comments_duplicates_and_missing_deps() {
        let tmp = std::env::temp_dir().join("resdw_core_test_mods");
        let _ = fs::remove_dir_all(&tmp);
        let mods_dir = tmp.join("Mods");
        let dis_dir = tmp.join("DisabledMods");
        fs::create_dir_all(mods_dir.join("ModA")).unwrap();
        fs::create_dir_all(mods_dir.join("ModB")).unwrap();
        fs::create_dir_all(dis_dir.join("ModC")).unwrap();

        fs::write(
            mods_dir.join("ModA/manifest.json"),
            r#"// comment
            {
              "Name": "Content Pack A",
              "Author": "Tester",
              "Version": "1.2.3",
              "UniqueID": "Test.ModA",
              "ContentPackFor": { "UniqueID": "Pathoschild.ContentPatcher" },
            }"#,
        )
        .unwrap();
        fs::write(
            mods_dir.join("ModB/manifest.json"),
            r#"{ "Name": "Dup A", "Version": "1.0.0", "UniqueID": "Test.ModA" }"#,
        )
        .unwrap();
        fs::write(
            dis_dir.join("ModC/manifest.json"),
            r#"{ "Name": "Disabled Mod", "Version": "2.0.0", "UniqueID": "Test.ModC" }"#,
        )
        .unwrap();

        let report = mods::scan_mods(&mods_dir, &dis_dir);
        assert!(report.ok);
        assert_eq!(report.mods.len(), 3);
        assert_eq!(report.duplicate_ids, vec!["test.moda"]);
        let mod_a = report.mods.iter().find(|m| m.name == "Content Pack A").unwrap();
        assert!(mod_a.is_duplicate);
        assert_eq!(mod_a.missing_dependencies, vec!["Pathoschild.ContentPatcher"]);
        assert_eq!(
            serde_json::to_value(mod_a).unwrap()["contentPackFor"],
            "Pathoschild.ContentPatcher"
        );
        let _ = fs::remove_dir_all(&tmp);
    }

    #[test]
    fn test_scan_mods_with_gbk_description() {
        let tmp = std::env::temp_dir().join(format!("resdw_core_test_gbk_{}", std::process::id()));
        fs::create_dir(&tmp).unwrap();
        let mods_dir = tmp.join("Mods");
        let mod_dir = mods_dir.join("GbkMod");
        fs::create_dir_all(&mod_dir).unwrap();
        fs::write(
            mod_dir.join("manifest.json"),
            b"\xef\xbb\xbf{\
                \"UniqueID\":\"Test.Gbk\",\
                \"Name\":\"GBK Mod\",\
                \"Version\":\"1.2.3\",\
                \"Description\":\"\xd6\xd0\xce\xc4\",\
            }",
        )
        .unwrap();

        let report = mods::scan_mods(&mods_dir, &tmp.join("DisabledMods"));
        fs::remove_dir_all(&tmp).unwrap();

        assert!(report.ok);
        assert_eq!(report.mods.len(), 1);
        let scanned = &report.mods[0];
        assert!(!scanned.broken, "{:?}", scanned.broken_reason);
        assert_eq!(scanned.unique_id, "Test.Gbk");
        assert_eq!(scanned.name, "GBK Mod");
        assert_eq!(scanned.version, "1.2.3");
        assert_eq!(scanned.description, "中文");
    }

    #[test]
    fn test_real_xaba_extract_against_workspace_apk() {
        let apk = Path::new(r"f:\Users\Qbhx\Desktop\ReSDW pj\SMAPI Launcher_1.1.7.apk");
        if !apk.exists() {
            return;
        }
        let tmp = std::env::temp_dir().join("resdw_core_test_xaba");
        let _ = fs::remove_dir_all(&tmp);
        let res = xaba::extract_xaba_from_apk(apk, &tmp);
        assert!(res.ok, "XABA extract error: {:?}", res.error);
        assert_eq!(res.extracted_count, 240);
        assert!(tmp.join("SMAPIGameLoader.dll").is_file());
        assert!(tmp.join("MonoGame.Framework.dll").is_file());
        let _ = fs::remove_dir_all(&tmp);
    }
}
