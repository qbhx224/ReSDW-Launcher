using System.IO.Compression;
using SharpCompress.Archives;
using SharpCompress.Archives.Rar;
using SharpCompress.Common;
using ReSDW.Launcher.Localization;

namespace ReSDW.Launcher.Core;

/// <summary>
/// Safe multi-format archive extractor supporting .zip, .7z, and .rar (RAR4 &amp; RAR5)
/// with path traversal protection and clear diagnostics for encrypted or multi-volume RAR files.
/// </summary>
public static class ArchiveExtractor
{
    private static readonly byte[] Rar4Magic = [0x52, 0x61, 0x72, 0x21, 0x1A, 0x07, 0x00];
    private static readonly byte[] Rar5Magic = [0x52, 0x61, 0x72, 0x21, 0x1A, 0x07, 0x01, 0x00];

    public static bool IsRarFile(string archivePath)
    {
        try
        {
            if (string.IsNullOrWhiteSpace(archivePath) || !File.Exists(archivePath))
                return false;

            Span<byte> header = stackalloc byte[8];
            using var fs = new FileStream(archivePath, FileMode.Open, FileAccess.Read, FileShare.Read);
            int read = fs.Read(header);
            if (read >= Rar5Magic.Length && header[..Rar5Magic.Length].SequenceEqual(Rar5Magic))
                return true;
            if (read >= Rar4Magic.Length && header[..Rar4Magic.Length].SequenceEqual(Rar4Magic))
                return true;
            return false;
        }
        catch
        {
            return false;
        }
    }

    public static int ExtractSafe(
        string archivePath,
        string outDir,
        Func<string, bool>? skipEntry = null,
        Action<int, int>? onProgress = null)
    {
        Directory.CreateDirectory(outDir);

        // Fast native Rust extractor for .zip / .7z / .rar (RAR4 & RAR5) when available on Android
        if (NativeCoreInterop.TryExtractArchive(archivePath, outDir, out int rustCount, out string? rustError, onProgress))
        {
            if (skipEntry != null)
            {
                foreach (string file in Directory.EnumerateFiles(outDir, "*", SearchOption.AllDirectories).ToList())
                {
                    string rel = Path.GetRelativePath(outDir, file).Replace('\\', '/');
                    if (skipEntry(rel))
                        AtomicFile.TryDeleteFile(file);
                }
            }
            return rustCount;
        }

        // Surface explicit user-facing errors from Rust (encrypted/multipart RAR or ZipSlip) immediately
        if (NativeErrorMessage(rustError) is { } message)
            throw new InvalidOperationException(message);

        if (IsRarFile(archivePath))
            return ExtractRarSafe(archivePath, outDir, skipEntry, onProgress);

        // Managed ZIP fallback
        try
        {
            return ExtractZipSafe(archivePath, outDir, skipEntry, onProgress);
        }
        catch (InvalidDataException)
        {
            // Fall through to SharpCompress for .7z / non-standard archives (e.g., on desktop tests or rare containers)
        }

        return ExtractSharpCompressSafe(archivePath, outDir, skipEntry, onProgress);
    }

    internal static string? NativeErrorMessage(string? error)
    {
        // These markers are part of the existing native archive error protocol.
        if (error == null) return null;
        if (error.Contains("已加密", StringComparison.Ordinal)) return HostStrings.Get("archive.encryptedRar");
        if (error.Contains("分卷", StringComparison.Ordinal)) return HostStrings.Get("archive.multipart");
        return error.Contains("Blocked unsafe archive path", StringComparison.OrdinalIgnoreCase)
            ? HostStrings.Get("archive.unsafe") : null;
    }

    public static bool TryInspectRarEntries(
        string archivePath,
        out List<string> relativePaths,
        out string? backupTypeHint,
        out string? profileJsonContent,
        Func<string, bool> isProfileJson)
    {
        relativePaths = new List<string>();
        backupTypeHint = null;
        profileJsonContent = null;

        if (!IsRarFile(archivePath))
            return false;

        try
        {
            using var archive = RarArchive.OpenArchive(archivePath);
            if (archive.IsMultipartVolume())
                throw new InvalidOperationException(HostStrings.Get("archive.multipart"));

            foreach (var entry in archive.Entries)
            {
                if (entry.IsDirectory || string.IsNullOrWhiteSpace(entry.Key))
                    continue;
                if (entry.IsEncrypted)
                    throw new InvalidOperationException(HostStrings.Get("archive.encryptedRar"));

                string rel = entry.Key.Replace('\\', '/').TrimStart('/');
                if (string.IsNullOrWhiteSpace(rel))
                    continue;
                relativePaths.Add(rel);

                string fileName = Path.GetFileName(rel);
                if (backupTypeHint == null && fileName.Equals("resdw-backup.json", StringComparison.OrdinalIgnoreCase) && entry.Size <= 256 * 1024)
                {
                    try
                    {
                        using var s = entry.OpenEntryStream();
                        using var sr = new StreamReader(s);
                        var obj = Newtonsoft.Json.Linq.JObject.Parse(sr.ReadToEnd());
                        string? type = obj["type"]?.ToString()?.Trim().ToLowerInvariant();
                        if (type is "save" or "mod")
                            backupTypeHint = type;
                    }
                    catch { }
                }
                else if (profileJsonContent == null && fileName.EndsWith(".json", StringComparison.OrdinalIgnoreCase) && entry.Size <= 512 * 1024)
                {
                    try
                    {
                        using var s = entry.OpenEntryStream();
                        using var sr = new StreamReader(s);
                        string content = sr.ReadToEnd();
                        if (isProfileJson(content))
                            profileJsonContent = content;
                    }
                    catch { }
                }
            }

            return true;
        }
        catch (CryptographicException ex)
        {
            throw new InvalidOperationException(HostStrings.Get("archive.encryptedRar"), ex);
        }
        catch (InvalidOperationException)
        {
            throw;
        }
        catch
        {
            return false;
        }
    }

    private static int ExtractZipSafe(
        string archivePath,
        string outDir,
        Func<string, bool>? skipEntry,
        Action<int, int>? onProgress)
    {
        int count = 0;
        using var zip = ZipFile.OpenRead(archivePath);
        int total = zip.Entries.Count(e => !string.IsNullOrEmpty(e.Name));
        long lastEmitMs = 0;
        onProgress?.Invoke(0, total);
        foreach (var entry in zip.Entries)
        {
            if (string.IsNullOrEmpty(entry.Name))
                continue;

            string rel = entry.FullName.Replace('\\', '/').TrimStart('/');
            if (string.IsNullOrWhiteSpace(rel) || skipEntry?.Invoke(rel) == true)
                continue;

            string dest = PathsConfig.ResolveSafeChild(outDir, rel);
            string? parent = Path.GetDirectoryName(dest);
            if (!string.IsNullOrEmpty(parent))
                Directory.CreateDirectory(parent);
            entry.ExtractToFile(dest, overwrite: true);
            count++;
            ReportThrottledProgress(onProgress, count, total, ref lastEmitMs);
        }
        onProgress?.Invoke(count, total);
        return count;
    }

    private static int ExtractRarSafe(
        string archivePath,
        string outDir,
        Func<string, bool>? skipEntry,
        Action<int, int>? onProgress)
    {
        try
        {
            using var archive = RarArchive.OpenArchive(archivePath);
            if (archive.IsMultipartVolume())
                throw new InvalidOperationException(HostStrings.Get("archive.multipart"));

            return ExtractSharpCompressArchive(archive, outDir, skipEntry, onProgress);
        }
        catch (CryptographicException ex)
        {
            throw new InvalidOperationException(HostStrings.Get("archive.encryptedRar"), ex);
        }
    }

    private static int ExtractSharpCompressSafe(
        string archivePath,
        string outDir,
        Func<string, bool>? skipEntry,
        Action<int, int>? onProgress)
    {
        try
        {
            using var archive = ArchiveFactory.OpenArchive(archivePath);
            return ExtractSharpCompressArchive(archive, outDir, skipEntry, onProgress);
        }
        catch (CryptographicException ex)
        {
            throw new InvalidOperationException(HostStrings.Get("archive.encrypted"), ex);
        }
    }

    private static int ExtractSharpCompressArchive(
        IArchive archive,
        string outDir,
        Func<string, bool>? skipEntry,
        Action<int, int>? onProgress)
    {
        var entries = archive.Entries
            .Where(e => !e.IsDirectory && !string.IsNullOrWhiteSpace(e.Key))
            .ToList();
        int total = entries.Count;
        long lastEmitMs = 0;
        onProgress?.Invoke(0, total);

        int count = 0;
        foreach (var entry in entries)
        {
            if (entry.IsEncrypted)
                throw new InvalidOperationException(HostStrings.Get("archive.encrypted"));

            string rel = entry.Key!.Replace('\\', '/').TrimStart('/');
            if (string.IsNullOrWhiteSpace(rel) || skipEntry?.Invoke(rel) == true)
                continue;

            string dest = PathsConfig.ResolveSafeChild(outDir, rel);
            string? parent = Path.GetDirectoryName(dest);
            if (!string.IsNullOrEmpty(parent))
                Directory.CreateDirectory(parent);

            using var entryStream = entry.OpenEntryStream();
            using var output = new FileStream(dest, FileMode.Create, FileAccess.Write, FileShare.None, 65536);
            entryStream.CopyTo(output);
            count++;
            ReportThrottledProgress(onProgress, count, total, ref lastEmitMs);
        }
        onProgress?.Invoke(count, total);
        return count;
    }

    private static void ReportThrottledProgress(Action<int, int>? onProgress, int done, int total, ref long lastEmitMs)
    {
        if (onProgress == null) return;
        long now = Environment.TickCount64;
        if (done == 1 || (total > 0 && done >= total) || now - lastEmitMs >= 60)
        {
            lastEmitMs = now;
            onProgress(done, total);
        }
    }
}
