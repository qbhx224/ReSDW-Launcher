using System.Text;

namespace ReSDW.Launcher.Core;

/// <summary>
/// Crash-safe atomic file writer using 32-bucket path-hashed striped locks,
/// exclusive temp files, and atomic File.Move replacement.
/// </summary>
public static class AtomicFile
{
    private static readonly object[] CommitLocks = Enumerable.Range(0, 32).Select(_ => new object()).ToArray();
    private static readonly UTF8Encoding Utf8NoBom = new(encoderShouldEmitUTF8Identifier: false);

    private static object GetLock(string fullPath)
    {
        int hash = StringComparer.Ordinal.GetHashCode(fullPath) & int.MaxValue;
        return CommitLocks[hash % CommitLocks.Length];
    }

    public static void WriteAllText(string path, string content)
    {
        string fullPath = Path.GetFullPath(path);
        string dir = Path.GetDirectoryName(fullPath)!;
        Directory.CreateDirectory(dir);

        lock (GetLock(fullPath))
        {
            string tmp = Path.Combine(dir, $".{Path.GetFileName(fullPath)}.{Guid.NewGuid():N}.tmp");
            try
            {
                using (var fs = new FileStream(tmp, FileMode.CreateNew, FileAccess.Write, FileShare.None, 16384))
                using (var writer = new StreamWriter(fs, Utf8NoBom))
                {
                    writer.Write(content);
                    writer.Flush();
                    fs.Flush(flushToDisk: true);
                }
                File.Move(tmp, fullPath, overwrite: true);
            }
            finally
            {
                TryDeleteFile(tmp);
            }
        }
    }

    public static void WriteAllBytes(string path, byte[] data)
    {
        string fullPath = Path.GetFullPath(path);
        string dir = Path.GetDirectoryName(fullPath)!;
        Directory.CreateDirectory(dir);

        lock (GetLock(fullPath))
        {
            string tmp = Path.Combine(dir, $".{Path.GetFileName(fullPath)}.{Guid.NewGuid():N}.tmp");
            try
            {
                using (var fs = new FileStream(tmp, FileMode.CreateNew, FileAccess.Write, FileShare.None, 65536))
                {
                    fs.Write(data, 0, data.Length);
                    fs.Flush(flushToDisk: true);
                }
                File.Move(tmp, fullPath, overwrite: true);
            }
            finally
            {
                TryDeleteFile(tmp);
            }
        }
    }

    public static void TryDeleteFile(string path)
    {
        try
        {
            if (File.Exists(path)) File.Delete(path);
        }
        catch
        {
            // Best-effort cleanup
        }
    }

    public static void ClearDirectoryRecursive(string dirPath)
    {
        if (!Directory.Exists(dirPath)) return;
        foreach (string file in Directory.EnumerateFiles(dirPath))
        {
            TryDeleteFile(file);
        }
        foreach (string sub in Directory.EnumerateDirectories(dirPath))
        {
            try
            {
                Directory.Delete(sub, recursive: true);
            }
            catch
            {
                // Best-effort cleanup
            }
        }
    }

    public static long ComputeDirectorySize(string dirPath)
    {
        if (!Directory.Exists(dirPath)) return 0;
        long total = 0;
        try
        {
            foreach (string file in Directory.EnumerateFiles(dirPath, "*", SearchOption.AllDirectories))
            {
                try { total += new FileInfo(file).Length; } catch { }
            }
        }
        catch { }
        return total;
    }
}
