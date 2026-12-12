use serde::Serialize;
use std::collections::HashSet;
use std::fs::{self, File};
use std::io::{BufWriter, Read, Write};
use std::path::{Component, Path, PathBuf};
use std::time::{Duration, Instant};
use unrar_rs::{RarArchive, RarError};
use zip::ZipArchive;

pub type ExtractProgressCallback = extern "C" fn(done: usize, total: usize);

const RAR4_MAGIC: [u8; 7] = [0x52, 0x61, 0x72, 0x21, 0x1A, 0x07, 0x00];
const RAR5_MAGIC: [u8; 8] = [0x52, 0x61, 0x72, 0x21, 0x1A, 0x07, 0x01, 0x00];
const SEVENZ_MAGIC: [u8; 6] = [0x37, 0x7A, 0xBC, 0xAF, 0x27, 0x1C];

struct ProgressReporter {
    cb: Option<ExtractProgressCallback>,
    last_emit: Instant,
    last_done: usize,
}

impl ProgressReporter {
    fn new(cb: Option<ExtractProgressCallback>) -> Self {
        Self {
            cb,
            last_emit: Instant::now() - Duration::from_secs(1),
            last_done: 0,
        }
    }

    fn report(&mut self, done: usize, total: usize, force: bool) {
        let Some(cb) = self.cb else {
            return;
        };
        let now = Instant::now();
        if force
            || done == 1
            || (total > 0 && done >= total)
            || (done != self.last_done && now.duration_since(self.last_emit) >= Duration::from_millis(60))
        {
            self.last_emit = now;
            self.last_done = done;
            cb(done, total);
        }
    }
}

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

/// Stream-extract all `assets/Content/*` files from Stardew Valley's split_content.apk
/// using a fixed-size buffer so large entries never spike process memory.
pub fn extract_stardew_content(apk_path: &Path, assets_out_dir: &Path) -> ArchiveExtractResult {
    let run = || -> Result<usize, String> {
        let file = File::open(apk_path)
            .map_err(|e| format!("Cannot open content APK {}: {e}", apk_path.display()))?;
        let mut archive = ZipArchive::new(file).map_err(|e| format!("Invalid zip: {e}"))?;

        let mut created_dirs: HashSet<PathBuf> = HashSet::new();
        let mut copy_buf = vec![0u8; 64 * 1024];
        let mut extracted = 0usize;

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
            if let Some(parent) = dest.parent() {
                if created_dirs.insert(parent.to_path_buf()) {
                    fs::create_dir_all(parent)
                        .map_err(|e| format!("mkdir failed {}: {e}", parent.display()))?;
                }
            }

            let out_file = File::create(&dest)
                .map_err(|e| format!("Write failed {}: {e}", dest.display()))?;
            let mut writer = BufWriter::with_capacity(64 * 1024, out_file);
            loop {
                let n = entry
                    .read(&mut copy_buf)
                    .map_err(|e| format!("Read failed {}: {e}", name))?;
                if n == 0 {
                    break;
                }
                writer
                    .write_all(&copy_buf[..n])
                    .map_err(|e| format!("Write failed {}: {e}", dest.display()))?;
            }
            writer
                .flush()
                .map_err(|e| format!("Write failed {}: {e}", dest.display()))?;
            extracted += 1;
        }

        Ok(extracted)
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

fn map_rar_error(err: RarError) -> String {
    match err {
        RarError::EncryptedArchive
        | RarError::EncryptedMember { .. }
        | RarError::InvalidPassword
        | RarError::WrongPassword { .. } => {
            "此 RAR 压缩包已加密，请先取消密码后再导入。".to_string()
        }
        RarError::MissingVolume { .. } => {
            "暂不支持分卷 RAR 压缩包（如 .part1.rar），请先合并或重新打包为单个压缩包后再导入。"
                .to_string()
        }
        other => format!("RAR extraction failed: {other}"),
    }
}

fn extract_rar_safe(
    archive_path: &Path,
    out_dir: &Path,
    reporter: &mut ProgressReporter,
) -> Result<usize, String> {
    {
        let mut probe_file = File::open(archive_path)
            .map_err(|e| format!("Cannot open RAR archive {}: {e}", archive_path.display()))?;
        let probe = unrar_rs::probe_volume(&mut probe_file).map_err(map_rar_error)?;
        if probe.is_multi_volume || probe.has_next_volume {
            return Err(
                "暂不支持分卷 RAR 压缩包（如 .part1.rar），请先合并或重新打包为单个压缩包后再导入。"
                    .to_string(),
            );
        }
        if probe.is_header_encrypted || probe.has_encrypted_files {
            return Err("此 RAR 压缩包已加密，请先取消密码后再导入。".to_string());
        }
    }

    let file = File::open(archive_path)
        .map_err(|e| format!("Cannot open RAR archive {}: {e}", archive_path.display()))?;
    let mut archive = RarArchive::open(file).map_err(map_rar_error)?;
    if archive.more_volumes() {
        return Err(
            "暂不支持分卷 RAR 压缩包（如 .part1.rar），请先合并或重新打包为单个压缩包后再导入。"
                .to_string(),
        );
    }

    let mut files: Vec<(usize, String)> = Vec::with_capacity(archive.len());
    for (idx, info) in archive.entries().enumerate() {
        if info.is_directory {
            continue;
        }
        if info.is_encrypted {
            return Err("此 RAR 压缩包已加密，请先取消密码后再导入。".to_string());
        }
        let name = info.name.trim_start_matches(['/', '\\']).to_string();
        if name.is_empty() {
            continue;
        }
        files.push((idx, name));
    }

    let total = files.len();
    reporter.report(0, total, true);

    let mut count = 0usize;
    for (idx, name) in files {
        let dest = safe_join(out_dir, &name)?;
        if let Some(parent) = dest.parent() {
            fs::create_dir_all(parent).map_err(|e| e.to_string())?;
        }
        let out_file = File::create(&dest).map_err(|e| e.to_string())?;
        let mut writer = BufWriter::with_capacity(64 * 1024, out_file);
        archive
            .by_index(idx)
            .map_err(map_rar_error)?
            .copy_to(&mut writer)
            .map_err(map_rar_error)?;
        writer.flush().map_err(|e| e.to_string())?;
        count += 1;
        reporter.report(count, total, false);
    }

    reporter.report(count, total, true);
    Ok(count)
}

/// Extract a `.zip`, `.7z`, or `.rar` (RAR4/RAR5) archive with strict Zip-Slip protection.
pub fn extract_archive_safe(archive_path: &Path, out_dir: &Path) -> ArchiveExtractResult {
    extract_archive_safe_with_progress(archive_path, out_dir, None)
}

/// Extract a `.zip`, `.7z`, or `.rar` (RAR4/RAR5) archive with strict Zip-Slip protection
/// and optional throttled file-count progress callback.
pub fn extract_archive_safe_with_progress(
    archive_path: &Path,
    out_dir: &Path,
    progress: Option<ExtractProgressCallback>,
) -> ArchiveExtractResult {
    let run = || -> Result<usize, String> {
        let mut header = [0u8; 8];
        let read_len;
        {
            let mut f = File::open(archive_path)
                .map_err(|e| format!("Cannot open archive {}: {e}", archive_path.display()))?;
            read_len = f.read(&mut header).map_err(|e| e.to_string())?;
            if read_len < 4 {
                return Err("Archive file is too small".to_string());
            }
        }

        fs::create_dir_all(out_dir).map_err(|e| e.to_string())?;
        let mut reporter = ProgressReporter::new(progress);

        // RAR4 (7 bytes) / RAR5 (8 bytes)
        if (read_len >= RAR5_MAGIC.len() && header == RAR5_MAGIC)
            || (read_len >= RAR4_MAGIC.len() && header[..RAR4_MAGIC.len()] == RAR4_MAGIC)
        {
            return extract_rar_safe(archive_path, out_dir, &mut reporter);
        }

        // 7z magic: 37 7A BC AF 27 1C
        if read_len >= SEVENZ_MAGIC.len() && header[..SEVENZ_MAGIC.len()] == SEVENZ_MAGIC {
            let mut reader = sevenz_rust::SevenZReader::open(
                archive_path,
                sevenz_rust::Password::empty(),
            )
            .map_err(|e| format!("7z open failed: {e}"))?;
            let total = reader
                .archive()
                .files
                .iter()
                .filter(|f| !f.is_directory())
                .count();
            reporter.report(0, total, true);

            let mut count = 0usize;
            reader
                .for_each_entries(|entry, data_reader| {
                    if entry.is_directory() {
                        return Ok(true);
                    }
                    let dest = safe_join(out_dir, entry.name())
                        .map_err(sevenz_rust::Error::other)?;
                    if let Some(parent) = dest.parent() {
                        fs::create_dir_all(parent)?;
                    }
                    let out_file = File::create(&dest)?;
                    let mut writer = BufWriter::with_capacity(64 * 1024, out_file);
                    std::io::copy(data_reader, &mut writer)?;
                    writer.flush()?;
                    count += 1;
                    reporter.report(count, total, false);
                    Ok(true)
                })
                .map_err(|e| format!("7z extraction failed: {e}"))?;
            reporter.report(count, total, true);
            return Ok(count);
        }

        // ZIP magic: PK
        if &header[0..2] == b"PK" {
            let file = File::open(archive_path).map_err(|e| e.to_string())?;
            let mut archive = ZipArchive::new(file).map_err(|e| format!("Invalid ZIP: {e}"))?;
            let mut total = 0usize;
            for i in 0..archive.len() {
                if let Ok(entry) = archive.by_index_raw(i) {
                    if !entry.is_dir() {
                        total += 1;
                    }
                }
            }
            reporter.report(0, total, true);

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
                let out_file = File::create(&dest).map_err(|e| e.to_string())?;
                let mut writer = BufWriter::with_capacity(64 * 1024, out_file);
                std::io::copy(&mut entry, &mut writer).map_err(|e| e.to_string())?;
                writer.flush().map_err(|e| e.to_string())?;
                count += 1;
                reporter.report(count, total, false);
            }
            reporter.report(count, total, true);
            return Ok(count);
        }

        Err("Unsupported archive format (supported: .zip, .7z, .rar)".to_string())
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
