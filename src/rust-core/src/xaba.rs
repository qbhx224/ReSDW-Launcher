use rayon::prelude::*;
use serde::Serialize;
use std::fs::{self, File};
use std::io::{Cursor, Read};
use std::path::{Path, PathBuf};
use zip::ZipArchive;

#[derive(Debug, Serialize)]
pub struct XabaExtractResult {
    pub ok: bool,
    pub extracted_count: usize,
    pub version: String,
    pub error: Option<String>,
}

fn read_u16_le(data: &[u8], off: usize) -> Result<u16, String> {
    data.get(off..off + 2)
        .map(|b| u16::from_le_bytes([b[0], b[1]]))
        .ok_or_else(|| format!("Unexpected EOF reading u16 at 0x{off:x}"))
}

fn read_u32_le(data: &[u8], off: usize) -> Result<u32, String> {
    data.get(off..off + 4)
        .map(|b| u32::from_le_bytes([b[0], b[1], b[2], b[3]]))
        .ok_or_else(|| format!("Unexpected EOF reading u32 at 0x{off:x}"))
}

fn read_u64_le(data: &[u8], off: usize) -> Result<u64, String> {
    data.get(off..off + 8)
        .map(|b| u64::from_le_bytes([b[0], b[1], b[2], b[3], b[4], b[5], b[6], b[7]]))
        .ok_or_else(|| format!("Unexpected EOF reading u64 at 0x{off:x}"))
}

/// Extract the ELF `payload` section if `blob` is a 64-bit ELF wrapper; otherwise return `blob` as-is.
fn unwrap_elf_payload(blob: &[u8]) -> Result<&[u8], String> {
    if blob.len() < 64 || &blob[0..4] != b"\x7fELF" {
        return Ok(blob);
    }
    if blob[4] != 2 {
        return Err("Only 64-bit ELF assembly stores are supported".to_string());
    }
    let e_shoff = read_u64_le(blob, 40)? as usize;
    let e_shentsize = read_u16_le(blob, 58)? as usize;
    let e_shnum = read_u16_le(blob, 60)? as usize;
    let e_shstrndx = read_u16_le(blob, 62)? as usize;

    let shstr_hdr = e_shoff + e_shstrndx * e_shentsize;
    let shstr_off = read_u64_le(blob, shstr_hdr + 24)? as usize;
    let shstr_size = read_u64_le(blob, shstr_hdr + 32)? as usize;
    let shstr = blob
        .get(shstr_off..shstr_off + shstr_size)
        .ok_or("Invalid ELF shstrtab bounds")?;

    for i in 0..e_shnum {
        let hdr = e_shoff + i * e_shentsize;
        let name_off = read_u32_le(blob, hdr)? as usize;
        if let Some(rest) = shstr.get(name_off..) {
            let end = rest.iter().position(|&b| b == 0).unwrap_or(rest.len());
            if &rest[..end] == b"payload" {
                let sec_off = read_u64_le(blob, hdr + 24)? as usize;
                let sec_size = read_u64_le(blob, hdr + 32)? as usize;
                return blob
                    .get(sec_off..sec_off + sec_size)
                    .ok_or_else(|| "Invalid ELF payload section bounds".to_string());
            }
        }
    }
    // Fallback: search for XABA magic directly
    if let Some(pos) = blob.windows(4).position(|w| w == b"XABA") {
        return Ok(&blob[pos..]);
    }
    Err("ELF payload section and XABA magic not found".to_string())
}

fn rva_to_offset(pe: &[u8], rva: u32) -> Option<usize> {
    let pe_off = read_u32_le(pe, 0x3C).ok()? as usize;
    let num_sec = read_u16_le(pe, pe_off + 6).ok()? as usize;
    let opt_size = read_u16_le(pe, pe_off + 20).ok()? as usize;
    let sec_off = pe_off + 24 + opt_size;
    for i in 0..num_sec {
        let s = sec_off + i * 40;
        let vsize = read_u32_le(pe, s + 8).ok()?;
        let vaddr = read_u32_le(pe, s + 12).ok()?;
        let raw_size = read_u32_le(pe, s + 16).ok()?;
        let raw_ptr = read_u32_le(pe, s + 20).ok()?;
        let span = vsize.max(raw_size);
        if rva >= vaddr && rva < vaddr.saturating_add(span) {
            return Some((raw_ptr + (rva - vaddr)) as usize);
        }
    }
    None
}

/// Read the ECMA-335 Module Name from a .NET PE DLL so every extracted DLL has its exact canonical filename.
fn read_dotnet_module_name(pe: &[u8]) -> Option<String> {
    if pe.len() < 128 || &pe[0..2] != b"MZ" {
        return None;
    }
    let pe_off = read_u32_le(pe, 0x3C).ok()? as usize;
    if pe.get(pe_off..pe_off + 4)? != b"PE\0\0" {
        return None;
    }
    let opt_off = pe_off + 24;
    let magic = read_u16_le(pe, opt_off).ok()?;
    let dd_off = opt_off + if magic == 0x10B { 96 } else { 112 };
    let clr_rva = read_u32_le(pe, dd_off + 14 * 8).ok()?;
    if clr_rva == 0 {
        return None;
    }
    let clr_off = rva_to_offset(pe, clr_rva)?;
    let meta_rva = read_u32_le(pe, clr_off + 8).ok()?;
    let meta_off = rva_to_offset(pe, meta_rva)?;
    if pe.get(meta_off..meta_off + 4)? != b"BSJB" {
        return None;
    }
    let ver_len = read_u32_le(pe, meta_off + 12).ok()? as usize;
    let mut pos = (meta_off + 16 + ver_len + 3) & !3;
    let num_streams = read_u16_le(pe, pos + 2).ok()? as usize;
    pos += 4;

    let mut strings_stream = None;
    let mut tables_stream = None;
    for _ in 0..num_streams {
        let s_off = read_u32_le(pe, pos).ok()? as usize;
        let s_size = read_u32_le(pe, pos + 4).ok()? as usize;
        pos += 8;
        let name_end = pe[pos..].iter().position(|&b| b == 0)?;
        let s_name = std::str::from_utf8(&pe[pos..pos + name_end]).ok()?;
        pos = (pos + name_end + 1 + 3) & !3;
        if s_name == "#Strings" {
            strings_stream = Some((meta_off + s_off, s_size));
        } else if s_name == "#~" || s_name == "#-" {
            tables_stream = Some(meta_off + s_off);
        }
    }

    let (str_off, str_size) = strings_stream?;
    let t_off = tables_stream?;
    let strings_blob = pe.get(str_off..str_off + str_size)?;
    let heap_sizes = *pe.get(t_off + 6)?;
    let str_idx_size = if (heap_sizes & 0x01) != 0 { 4 } else { 2 };
    let valid_mask = read_u64_le(pe, t_off + 8).ok()?;
    if (valid_mask & 1) == 0 {
        return None;
    }
    let mut p = t_off + 24;
    let mut mod_rows = 0u32;
    for tid in 0..64u32 {
        if (valid_mask & (1u64 << tid)) != 0 {
            let rows = read_u32_le(pe, p).ok()?;
            if tid == 0 {
                mod_rows = rows;
            }
            p += 4;
        }
    }
    if mod_rows == 0 {
        return None;
    }
    let name_idx = if str_idx_size == 4 {
        read_u32_le(pe, p + 2).ok()? as usize
    } else {
        read_u16_le(pe, p + 2).ok()? as usize
    };
    let rest = strings_blob.get(name_idx..)?;
    let end = rest.iter().position(|&b| b == 0)?;
    let raw_name = std::str::from_utf8(&rest[..end]).ok()?.trim();
    if raw_name.is_empty() {
        None
    } else {
        Some(raw_name.to_string())
    }
}

fn sanitize_dll_name(raw: Option<String>, idx: usize) -> String {
    let base = raw
        .and_then(|s| Path::new(&s).file_name().map(|f| f.to_string_lossy().into_owned()))
        .unwrap_or_else(|| format!("assembly_{idx:03}.dll"));
    if base.to_ascii_lowercase().ends_with(".dll") || base.to_ascii_lowercase().ends_with(".exe") {
        base
    } else {
        format!("{base}.dll")
    }
}

/// Parse XABA v2/v1 payload and write all decompressed DLLs in parallel into `out_dir`.
pub fn extract_xaba_bytes(blob: &[u8], out_dir: &Path) -> Result<(usize, String), String> {
    let xaba = unwrap_elf_payload(blob)?;
    if xaba.len() < 20 || &xaba[0..4] != b"XABA" {
        return Err("XABA magic header not found".to_string());
    }
    let version = read_u32_le(xaba, 4)?;
    let entry_count = read_u32_le(xaba, 8)? as usize;
    let _index_entry_count = read_u32_le(xaba, 12)? as usize;
    let index_size = read_u32_le(xaba, 16)? as usize;

    let fmt_ver = version & 0xFF;
    let descriptors: Vec<(usize, usize)> = if fmt_ver >= 2 {
        // .NET 9 XABA v2: header(20) + index_size + entry_count * 28 bytes
        let desc_off = 20 + index_size;
        (0..entry_count)
            .map(|i| {
                let d = desc_off + i * 28;
                let data_off = read_u32_le(xaba, d + 4)? as usize;
                let data_size = read_u32_le(xaba, d + 8)? as usize;
                Ok((data_off, data_size))
            })
            .collect::<Result<Vec<_>, String>>()?
    } else {
        // Legacy XABA v1: header(20) + entry_count * 24 bytes
        let desc_off = 20;
        (0..entry_count)
            .map(|i| {
                let d = desc_off + i * 24;
                let data_off = read_u32_le(xaba, d)? as usize;
                let data_size = read_u32_le(xaba, d + 4)? as usize;
                Ok((data_off, data_size))
            })
            .collect::<Result<Vec<_>, String>>()?
    };

    fs::create_dir_all(out_dir).map_err(|e| format!("Failed creating output dir: {e}"))?;

    descriptors
        .par_iter()
        .enumerate()
        .try_for_each(|(i, &(data_off, data_size))| -> Result<(), String> {
            let raw = xaba
                .get(data_off..data_off + data_size)
                .ok_or_else(|| format!("Entry {i} out of bounds"))?;
            let dll_bytes: Vec<u8> = if raw.len() >= 12 && &raw[0..4] == b"XALZ" {
                let uncomp_len = read_u32_le(raw, 8)? as usize;
                lz4_flex::block::decompress(&raw[12..], uncomp_len)
                    .map_err(|e| format!("LZ4 decode failed for entry {i}: {e}"))?
            } else {
                raw.to_vec()
            };
            let name = sanitize_dll_name(read_dotnet_module_name(&dll_bytes), i);
            let out_path: PathBuf = out_dir.join(&name);
            fs::write(&out_path, &dll_bytes)
                .map_err(|e| format!("Failed writing {}: {e}", out_path.display()))?;
            Ok(())
        })?;

    Ok((entry_count, format!("0x{version:08x}")))
}

/// Open an Android APK (zip), locate `lib/arm64-v8a/libassemblies.arm64-v8a.blob.so` (or any XABA blob), and extract all DLLs.
pub fn extract_xaba_from_apk(apk_path: &Path, out_dir: &Path) -> XabaExtractResult {
    let run = || -> Result<(usize, String), String> {
        let file = File::open(apk_path)
            .map_err(|e| format!("Cannot open APK {}: {e}", apk_path.display()))?;
        let mut archive =
            ZipArchive::new(file).map_err(|e| format!("Invalid APK zip: {e}"))?;

        let candidates = [
            "lib/arm64-v8a/libassemblies.arm64-v8a.blob.so",
            "assemblies/assemblies.arm64_v8a.blob",
            "assemblies/assemblies.blob",
        ];
        let mut chosen_name: Option<String> = None;
        for c in &candidates {
            if archive.by_name(c).is_ok() {
                chosen_name = Some((*c).to_string());
                break;
            }
        }
        if chosen_name.is_none() {
            for i in 0..archive.len() {
                let f = archive.by_index(i).map_err(|e| e.to_string())?;
                let n = f.name().to_string();
                if n.contains("libassemblies.") && n.ends_with(".blob.so") {
                    chosen_name = Some(n);
                    break;
                }
            }
        }

        let blob_name = chosen_name.ok_or_else(|| "No XABA assembly store found in APK".to_string())?;
        let mut blob_entry = archive.by_name(&blob_name).map_err(|e| e.to_string())?;
        let mut blob_bytes = Vec::with_capacity(blob_entry.size() as usize);
        blob_entry.read_to_end(&mut blob_bytes).map_err(|e| e.to_string())?;
        extract_xaba_bytes(&blob_bytes, out_dir)
    };

    match run() {
        Ok((count, version)) => XabaExtractResult {
            ok: true,
            extracted_count: count,
            version,
            error: None,
        },
        Err(e) => XabaExtractResult {
            ok: false,
            extracted_count: 0,
            version: String::new(),
            error: Some(e),
        },
    }
}

/// Helper used in tests to extract from an in-memory APK buffer.
#[allow(dead_code)]
pub fn extract_xaba_from_apk_bytes(apk_bytes: &[u8], out_dir: &Path) -> Result<usize, String> {
    let mut archive = ZipArchive::new(Cursor::new(apk_bytes)).map_err(|e| e.to_string())?;
    let mut entry = archive
        .by_name("lib/arm64-v8a/libassemblies.arm64-v8a.blob.so")
        .map_err(|e| e.to_string())?;
    let mut buf = Vec::new();
    entry.read_to_end(&mut buf).map_err(|e| e.to_string())?;
    let (count, _) = extract_xaba_bytes(&buf, out_dir)?;
    Ok(count)
}
