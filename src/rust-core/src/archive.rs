use rayon::prelude::*;
use serde::Serialize;
use std::fs::{self, File};
use std::io::Read;
use std::path::{Component, Path, PathBuf};
use zip::ZipArchive;

#[derive(Debug, Serialize)]
pub struct ArchiveExtractResult {
    pub ok: bool,
    pub extracted_files: usize,
    pub error: Option<String>,
}

/// Strictly validate relative archive paths to block Zip-Slip traversal and absolute paths.
pub fn safe_join(root: &Path, entry_name: &str) -> Result<PathBuf, String> {
    let normalized = entry_name.replace('\\', "/");
    let rel = Path::new(&normalized);
    let mut out = root.to_path_buf();
    for comp in rel.components() {
        match comp {
            Component::Normal(seg) => out.push(seg),
            Component::CurDir => {}
            Component::ParentDir | Component::RootDir | Component::Prefix(_) => {
                return Err(format!("Blocked unsafe archive path: {entry_name}"));
            }
        }
    }
    Ok(out)
}

/// Extract all `assets/Content/*` files from Stardew Valley's split_content.apk in parallel.
pub fn extract_stardew_content(apk_path: &Path, assets_out_dir: &Path) -> ArchiveExtractResult {
    let run = || -> Result<usize, String> {
        let file = File::open(apk_path)
            .map_err(|e| format!("Cannot open content APK {}: {e}", apk_path.display()))?;
        let mut archive = ZipArchive::new(file).map_err(|e| format!("Invalid zip: {e}"))?;

        let mut items: Vec<(PathBuf, Vec<u8>)> = Vec::with_capacity(archive.len());
        for i in 0..archive.len() {
            let mut entry = archive.by_index(i).map_err(|e| e.to_string())?;
            if entry.is_dir() {
                continue;
            }
            let name = entry.name().to_string();
            if !name.starts_with("assets/Content") {
                continue;
            }
            let stripped = name.strip_prefix("assets/").unwrap_or(&name);
            let dest = safe_join(assets_out_dir, stripped)?;
            let mut buf = Vec::with_capacity(entry.size() as usize);
            entry.read_to_end(&mut buf).map_err(|e| e.to_string())?;
            items.push((dest, buf));
        }

        // Pre-create unique parent directories sequentially to avoid race conditions
        let mut parents: Vec<&Path> = items
            .iter()
            .filter_map(|(p, _)| p.parent())
            .collect();
        parents.sort();
        parents.dedup();
        for dir in parents {
            fs::create_dir_all(dir).map_err(|e| format!("mkdir failed {}: {e}", dir.display()))?;
        }

        // Write files concurrently across CPU cores
        items.par_iter().try_for_each(|(dest, data)| {
            fs::write(dest, data).map_err(|e| format!("Write failed {}: {e}", dest.display()))
        })?;

        Ok(items.len())
    };

    match run() {
        Ok(n) => ArchiveExtractResult {
            ok: true,
            extracted_files: n,
            error: None,
        },
        Err(e) => ArchiveExtractResult {
            ok: false,
            extracted_files: 0,
            error: Some(e),
        },
    }
}

/// Extract a `.zip` or `.7z` mod/save archive with strict Zip-Slip protection.
pub fn extract_archive_safe(archive_path: &Path, out_dir: &Path) -> ArchiveExtractResult {
    let run = || -> Result<usize, String> {
        let mut header = [0u8; 6];
        {
            let mut f = File::open(archive_path)
                .map_err(|e| format!("Cannot open archive {}: {e}", archive_path.display()))?;
            let n = f.read(&mut header).map_err(|e| e.to_string())?;
            if n < 4 {
                return Err("Archive file is too small".to_string());
            }
        }

        fs::create_dir_all(out_dir).map_err(|e| e.to_string())?;

        // 7z magic: 37 7A BC AF 27 1C
        if header == [0x37, 0x7A, 0xBC, 0xAF, 0x27, 0x1C] {
            let mut count = 0usize;
            sevenz_rust::decompress_file_with_extract_fn(archive_path, out_dir, |entry, reader, _| {
                if entry.is_directory() {
                    return Ok(true);
                }
                let dest = safe_join(out_dir, entry.name())
                    .map_err(|msg| sevenz_rust::Error::other(msg))?;
                if let Some(parent) = dest.parent() {
                    fs::create_dir_all(parent)?;
                }
                let mut out_file = File::create(&dest)?;
                std::io::copy(reader, &mut out_file)?;
                count += 1;
                Ok(true)
            })
            .map_err(|e| format!("7z extraction failed: {e}"))?;
            return Ok(count);
        }

        // ZIP magic: PK
        if &header[0..2] == b"PK" {
            let file = File::open(archive_path).map_err(|e| e.to_string())?;
            let mut archive = ZipArchive::new(file).map_err(|e| format!("Invalid ZIP: {e}"))?;
            let mut count = 0usize;
            for i in 0..archive.len() {
                let mut entry = archive.by_index(i).map_err(|e| e.to_string())?;
                if entry.is_dir() {
                    continue;
                }
                let dest = safe_join(out_dir, entry.name())?;
                if let Some(parent) = dest.parent() {
                    fs::create_dir_all(parent).map_err(|e| e.to_string())?;
                }
                let mut out_file = File::create(&dest).map_err(|e| e.to_string())?;
                std::io::copy(&mut entry, &mut out_file).map_err(|e| e.to_string())?;
                count += 1;
            }
            return Ok(count);
        }

        Err("Unsupported archive format (supported: .zip, .7z)".to_string())
    };

    match run() {
        Ok(n) => ArchiveExtractResult {
            ok: true,
            extracted_files: n,
            error: None,
        },
        Err(e) => ArchiveExtractResult {
            ok: false,
            extracted_files: 0,
            error: Some(e),
        },
    }
}
