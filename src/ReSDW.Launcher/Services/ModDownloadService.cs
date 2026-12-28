using System.Collections.Concurrent;
using System.IO.Compression;
using System.Text.RegularExpressions;
using Android.Content;
using Android.OS;
using Android.Provider;
using Newtonsoft.Json;
using Newtonsoft.Json.Linq;
using ReSDW.Launcher.Core;
using ReSDW.Launcher.Localization;

namespace ReSDW.Launcher.Services;

public sealed class ModDownloadTaskDto
{
    public string Id { get; set; } = string.Empty;
    public string FileName { get; set; } = string.Empty;
    public string Url { get; set; } = string.Empty;
    public string Referer { get; set; } = string.Empty;
    public string UserAgent { get; set; } = string.Empty;

    [JsonIgnore]
    public string Cookies { get; set; } = string.Empty;

    public string Status { get; set; } = "queued"; // queued | downloading | completed | failed | cancelled
    public long DownloadedBytes { get; set; }
    public long TotalBytes { get; set; }
    public long SpeedBytesPerSec { get; set; }
    public int ProgressPercent { get; set; }
    public string Error { get; set; } = string.Empty;
    public string SavedDisplayPath { get; set; } = string.Empty;
    public string? SavedUri { get; set; }
    public string? LocalFilePath { get; set; }
    public bool Installed { get; set; }
    public string InstalledKind { get; set; } = string.Empty;
    public string InstalledSummary { get; set; } = string.Empty;
    public List<string> ManifestUniqueIds { get; set; } = new();
    public string CreatedAtUtc { get; set; } = string.Empty;
    public string? CompletedAtUtc { get; set; }
}

/// <summary>
/// Background Mod archive download manager with concurrency limit, foreground progress notification,
/// MediaStore default storage (Download/ReSDW Downloads) + optional SAF custom directory, and
/// one-tap smart / portrait / translation installation without deleting the saved archive.
/// </summary>
public static class ModDownloadService
{
    public const string DefaultFolderDisplay = "Download/ReSDW Downloads";
    private const string DefaultRelativePath = "Download/ReSDW Downloads";
    private const int MaxConcurrentDownloads = 2;
    private const int MaxHistoryItems = 60;

    private static readonly object StateLock = new();
    private static readonly SemaphoreSlim DownloadSlots = new(MaxConcurrentDownloads, MaxConcurrentDownloads);
    private static readonly ConcurrentDictionary<string, CancellationTokenSource> ActiveTokens = new(StringComparer.OrdinalIgnoreCase);
    private static readonly HttpClient DownloadHttp = new(new SocketsHttpHandler
    {
        PooledConnectionLifetime = TimeSpan.FromMinutes(2),
        AllowAutoRedirect = true,
        MaxAutomaticRedirections = 8
    })
    {
        Timeout = TimeSpan.FromMinutes(30)
    };

    private static bool _loaded;
    private static readonly List<ModDownloadTaskDto> Tasks = new();
    private static DownloadSettings _settings = new();
    private static Action<string, object>? _eventEmitter;
    private static long _lastNotifyMs;

    public static event Action<int>? ActiveCountChanged;

    public static int GetActiveCount()
    {
        EnsureLoaded();
        lock (StateLock)
        {
            return Tasks.Count(t => t.Status is "downloading" or "queued");
        }
    }

    private sealed class DownloadSettings
    {
        public string? CustomTreeUri { get; set; }
        public string? CustomDisplayName { get; set; }
    }

    private static string HistoryPath => Path.Combine(PathsConfig.InternalConfigDir, "mod-downloads.json");
    private static string SettingsPath => Path.Combine(PathsConfig.InternalConfigDir, "mod-download-settings.json");

    public static void AttachEventEmitter(Action<string, object>? emitter)
    {
        _eventEmitter = emitter;
    }

    public static void RequestOpenDownloadsUi()
    {
        try
        {
            _eventEmitter?.Invoke("openModDownloads", new { });
        }
        catch { }
    }

    public static int ActiveCount
    {
        get
        {
            EnsureLoaded();
            lock (StateLock)
            {
                return Tasks.Count(t => t.Status is "queued" or "downloading");
            }
        }
    }

    public static string GetCurrentDirectoryDisplay()
    {
        EnsureLoaded();
        lock (StateLock)
        {
            return !string.IsNullOrWhiteSpace(_settings.CustomTreeUri) && !string.IsNullOrWhiteSpace(_settings.CustomDisplayName)
                ? _settings.CustomDisplayName!
                : DefaultFolderDisplay;
        }
    }

    public static object GetStatePayload()
    {
        EnsureLoaded();
        var installedIds = GetInstalledModUniqueIds();
        lock (StateLock)
        {
            return new
            {
                directoryDisplay = !string.IsNullOrWhiteSpace(_settings.CustomTreeUri) && !string.IsNullOrWhiteSpace(_settings.CustomDisplayName)
                    ? _settings.CustomDisplayName!
                    : DefaultFolderDisplay,
                isCustomDirectory = !string.IsNullOrWhiteSpace(_settings.CustomTreeUri),
                activeCount = Tasks.Count(t => t.Status is "queued" or "downloading"),
                tasks = Tasks.Select(t => CloneTask(t, installedIds)).ToList()
            };
        }
    }

    private static HashSet<string> GetInstalledModUniqueIds()
    {
        var ids = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
        try
        {
            var scan = ModService.ScanMods(ensureDirectories: false);
            foreach (var mod in scan.Mods)
            {
                if (!string.IsNullOrWhiteSpace(mod.UniqueId))
                    ids.Add(mod.UniqueId.Trim());
            }
        }
        catch { }
        return ids;
    }

    private static List<string> TryReadZipManifestUniqueIds(string archivePath)
    {
        var ids = new List<string>();
        try
        {
            using var zip = ZipFile.OpenRead(archivePath);
            var seen = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
            foreach (var entry in zip.Entries)
            {
                if (!entry.Name.Equals("manifest.json", StringComparison.OrdinalIgnoreCase))
                    continue;
                if (entry.Length is <= 0 or > 256 * 1024)
                    continue;

                using var stream = entry.Open();
                using var reader = new StreamReader(stream);
                using var jsonReader = new JsonTextReader(reader) { DateParseHandling = DateParseHandling.None };
                var token = JToken.Load(jsonReader, new JsonLoadSettings { CommentHandling = CommentHandling.Ignore });
                string? uid = token?["UniqueID"]?.ToString()?.Trim();
                if (!string.IsNullOrWhiteSpace(uid) && seen.Add(uid))
                    ids.Add(uid);
            }
        }
        catch { }
        return ids;
    }

    public static (ModDownloadTaskDto Task, bool AlreadyQueued) EnqueueDownload(
        string url,
        string fileName,
        string cookies,
        string userAgent,
        string referer,
        long expectedBytes)
    {
        EnsureLoaded();
        string cleanName = CleanArchiveFileName(fileName);
        string canonicalUrl = GetCanonicalUrl(url);

        lock (StateLock)
        {
            var existing = Tasks.FirstOrDefault(t =>
                t.Status is "queued" or "downloading"
                && (string.Equals(GetCanonicalUrl(t.Url), canonicalUrl, StringComparison.OrdinalIgnoreCase)
                    || string.Equals(t.FileName, cleanName, StringComparison.OrdinalIgnoreCase)));
            if (existing != null)
                return (CloneTask(existing), true);
        }

        var task = new ModDownloadTaskDto
        {
            Id = Guid.NewGuid().ToString("N")[..12],
            FileName = cleanName,
            Url = url,
            Referer = referer ?? string.Empty,
            UserAgent = string.IsNullOrWhiteSpace(userAgent) ? "Mozilla/5.0" : userAgent,
            Cookies = cookies ?? string.Empty,
            Status = "queued",
            TotalBytes = Math.Max(0, expectedBytes),
            CreatedAtUtc = DateTime.UtcNow.ToString("O")
        };

        lock (StateLock)
        {
            Tasks.Insert(0, task);
            TrimHistoryLocked();
            SaveHistoryLocked();
        }

        NotifyChanged(forceNotification: true);
        StartDownloadWorker(task);
        return (CloneTask(task), false);
    }

    public static bool CancelTask(string taskId)
    {
        EnsureLoaded();
        if (ActiveTokens.TryGetValue(taskId, out var cts))
        {
            try { cts.Cancel(); } catch { }
            return true;
        }

        lock (StateLock)
        {
            var task = Tasks.FirstOrDefault(t => t.Id.Equals(taskId, StringComparison.OrdinalIgnoreCase));
            if (task != null && task.Status is "queued" or "downloading")
            {
                task.Status = "cancelled";
                task.SpeedBytesPerSec = 0;
                SaveHistoryLocked();
                NotifyChanged(forceNotification: true);
                return true;
            }
        }
        return false;
    }

    public static void CancelAllActive()
    {
        EnsureLoaded();
        foreach (var kv in ActiveTokens)
        {
            try { kv.Value.Cancel(); } catch { }
        }
    }

    public static ModDownloadTaskDto? RetryTask(string taskId)
    {
        EnsureLoaded();
        ModDownloadTaskDto? task;
        lock (StateLock)
        {
            task = Tasks.FirstOrDefault(t => t.Id.Equals(taskId, StringComparison.OrdinalIgnoreCase));
            if (task == null || task.Status is "queued" or "downloading")
                return null;

            task.Status = "queued";
            task.DownloadedBytes = 0;
            task.SpeedBytesPerSec = 0;
            task.ProgressPercent = 0;
            task.Error = string.Empty;
            SaveHistoryLocked();
        }

        NotifyChanged(forceNotification: true);
        StartDownloadWorker(task);
        return CloneTask(task);
    }

    public static void RemoveTask(string taskId, bool deleteFile)
    {
        EnsureLoaded();
        CancelTask(taskId);

        ModDownloadTaskDto? removed = null;
        lock (StateLock)
        {
            int idx = Tasks.FindIndex(t => t.Id.Equals(taskId, StringComparison.OrdinalIgnoreCase));
            if (idx >= 0)
            {
                removed = Tasks[idx];
                Tasks.RemoveAt(idx);
                SaveHistoryLocked();
            }
        }

        if (deleteFile && removed != null)
            TryDeleteSavedFile(removed);

        NotifyChanged(forceNotification: true);
    }

    public static void ClearCompleted(bool deleteFiles)
    {
        EnsureLoaded();
        List<ModDownloadTaskDto> removed;
        lock (StateLock)
        {
            removed = Tasks.Where(t => t.Status is "completed" or "failed" or "cancelled").ToList();
            Tasks.RemoveAll(t => t.Status is "completed" or "failed" or "cancelled");
            SaveHistoryLocked();
        }

        if (deleteFiles)
        {
            foreach (var item in removed)
                TryDeleteSavedFile(item);
        }

        NotifyChanged(forceNotification: true);
    }

    public static void SetCustomDownloadDirectory(Android.Net.Uri treeUri)
    {
        EnsureLoaded();
        var ctx = Android.App.Application.Context;
        try
        {
            ctx.ContentResolver?.TakePersistableUriPermission(
                treeUri,
                ActivityFlags.GrantReadUriPermission | ActivityFlags.GrantWriteUriPermission);
        }
        catch (Exception ex)
        {
            PathsConfig.AppendLauncherLog($"TakePersistableUriPermission warning: {ex.Message}");
        }

        string display = FormatTreeUriDisplay(treeUri);
        lock (StateLock)
        {
            _settings.CustomTreeUri = treeUri.ToString();
            _settings.CustomDisplayName = display;
            SaveSettingsLocked();
        }

        PathsConfig.AppendLauncherLog($"Mod download directory set to '{display}'");
        NotifyChanged(forceNotification: false);
    }

    public static void ResetDownloadDirectory()
    {
        EnsureLoaded();
        lock (StateLock)
        {
            _settings.CustomTreeUri = null;
            _settings.CustomDisplayName = null;
            SaveSettingsLocked();
        }
        NotifyChanged(forceNotification: false);
    }

    /// <summary>
    /// Installs a completed download archive into ReSDW while keeping the saved archive intact.
    /// Supports mode: "auto" | "mod" | "mod_translation" | "mod_portrait".
    /// </summary>
    public static ArchiveImportResult InstallDownloadedTask(
        string taskId,
        string? mode = "auto",
        Action<string, int, int, int>? onProgress = null)
    {
        EnsureLoaded();
        ModDownloadTaskDto? snap;
        lock (StateLock)
        {
            var found = Tasks.FirstOrDefault(t => t.Id.Equals(taskId, StringComparison.OrdinalIgnoreCase));
            snap = found != null ? CloneTask(found) : null;
        }

        if (snap == null)
            throw new InvalidOperationException(HostStrings.Get("download.notFound"));
        if (snap.Status != "completed")
            throw new InvalidOperationException(HostStrings.Get("download.notReady"));

        Directory.CreateDirectory(PathsConfig.StagingDir);
        string ext = Path.GetExtension(snap.FileName);
        if (string.IsNullOrWhiteSpace(ext)) ext = ".zip";
        string tempCopy = Path.Combine(PathsConfig.StagingDir, $"dl-install-{Guid.NewGuid():N}{ext}");

        try
        {
            onProgress?.Invoke(HostStrings.Get("import.reading"), 15, 0, 0);
            CopySavedArchiveToTemp(snap, tempCopy);

            string effectiveMode = string.IsNullOrWhiteSpace(mode) ? "auto" : mode.Trim();
            var result = ArchiveImportService.ImportSmart(tempCopy, effectiveMode, onProgress, snap.FileName);

            string summary = !string.IsNullOrWhiteSpace(result.Detail)
                ? result.Detail
                : HostStrings.Format("browser.installSuccess", snap.FileName, result.ItemCount);

            lock (StateLock)
            {
                var live = Tasks.FirstOrDefault(t => t.Id.Equals(taskId, StringComparison.OrdinalIgnoreCase));
                if (live != null)
                {
                    live.Installed = true;
                    live.InstalledKind = result.DetectedKind.ToString();
                    live.InstalledSummary = summary;
                    SaveHistoryLocked();
                }
            }

            NotifyChanged(forceNotification: false);
            return result;
        }
        finally
        {
            AtomicFile.TryDeleteFile(tempCopy);
        }
    }

    private static void StartDownloadWorker(ModDownloadTaskDto task)
    {
        var cts = new CancellationTokenSource();
        ActiveTokens[task.Id] = cts;

        _ = Task.Run(async () =>
        {
            bool acquired = false;
            string partPath = Path.Combine(PathsConfig.StagingDir, $"dl-{task.Id}-{Guid.NewGuid():N}.part");
            try
            {
                await DownloadSlots.WaitAsync(cts.Token);
                acquired = true;

                Directory.CreateDirectory(PathsConfig.StagingDir);
                lock (StateLock)
                {
                    task.Status = "downloading";
                    task.Error = string.Empty;
                    SaveHistoryLocked();
                }
                NotifyChanged(forceNotification: true);

                using var req = new HttpRequestMessage(HttpMethod.Get, task.Url);
                req.Headers.TryAddWithoutValidation("User-Agent", task.UserAgent);
                if (!string.IsNullOrEmpty(task.Cookies))
                    req.Headers.TryAddWithoutValidation("Cookie", task.Cookies);
                if (Uri.TryCreate(task.Referer, UriKind.Absolute, out var refUri)
                    && (refUri.Scheme == Uri.UriSchemeHttp || refUri.Scheme == Uri.UriSchemeHttps))
                {
                    req.Headers.TryAddWithoutValidation("Referer", task.Referer);
                }

                using var resp = await DownloadHttp.SendAsync(req, HttpCompletionOption.ResponseHeadersRead, cts.Token);
                resp.EnsureSuccessStatusCode();

                long contentLen = resp.Content.Headers.ContentLength ?? task.TotalBytes;
                lock (StateLock)
                {
                    if (contentLen > 0) task.TotalBytes = contentLen;
                }

                await using (var netStream = await resp.Content.ReadAsStreamAsync(cts.Token))
                await using (var fs = new FileStream(partPath, FileMode.Create, FileAccess.Write, FileShare.None, 81920, true))
                {
                    byte[] buf = new byte[81920];
                    long downloaded = 0;
                    long lastTick = System.Environment.TickCount64;
                    long lastBytes = 0;
                    int read;
                    while ((read = await netStream.ReadAsync(buf, cts.Token)) > 0)
                    {
                        await fs.WriteAsync(buf.AsMemory(0, read), cts.Token);
                        downloaded += read;
                        long now = System.Environment.TickCount64;
                        long dt = now - lastTick;
                        if (dt >= 250)
                        {
                            long speed = dt > 0 ? (long)((downloaded - lastBytes) * 1000.0 / dt) : 0;
                            lastTick = now;
                            lastBytes = downloaded;
                            lock (StateLock)
                            {
                                task.DownloadedBytes = downloaded;
                                task.SpeedBytesPerSec = Math.Max(0, speed);
                                task.ProgressPercent = task.TotalBytes > 0
                                    ? (int)Math.Clamp(downloaded * 100 / task.TotalBytes, 0, 99)
                                    : 0;
                            }
                            NotifyChanged(forceNotification: false);
                        }
                    }
                    await fs.FlushAsync(cts.Token);
                    lock (StateLock)
                    {
                        task.DownloadedBytes = downloaded;
                        if (task.TotalBytes <= 0) task.TotalBytes = downloaded;
                    }
                }

                // Read manifest UniqueIDs from the completed archive before moving/deleting partPath
                var manifestIds = TryReadZipManifestUniqueIds(partPath);

                // Export to user-chosen directory or default Download/ReSDW Downloads
                var (savedUri, localPath, displayPath) = SaveCompletedArchive(partPath, task.FileName);
                AtomicFile.TryDeleteFile(partPath);

                lock (StateLock)
                {
                    task.Status = "completed";
                    task.SpeedBytesPerSec = 0;
                    task.ProgressPercent = 100;
                    task.SavedUri = savedUri;
                    task.LocalFilePath = localPath;
                    task.SavedDisplayPath = displayPath;
                    task.ManifestUniqueIds = manifestIds;
                    task.CompletedAtUtc = DateTime.UtcNow.ToString("O");
                    SaveHistoryLocked();
                }

                PathsConfig.AppendLauncherLog($"Background download completed: '{task.FileName}' -> {displayPath}");
                bool hasMoreActive;
                lock (StateLock)
                {
                    hasMoreActive = Tasks.Any(t => t.Status is "downloading" or "queued");
                }
                DownloadKeepAliveService.CompleteDownload(task.FileName, displayPath, hasMoreActive);
                NotifyChanged(forceNotification: true);
            }
            catch (System.OperationCanceledException)
            {
                AtomicFile.TryDeleteFile(partPath);
                lock (StateLock)
                {
                    task.Status = "cancelled";
                    task.SpeedBytesPerSec = 0;
                    SaveHistoryLocked();
                }
                NotifyChanged(forceNotification: true);
            }
            catch (Exception ex)
            {
                AtomicFile.TryDeleteFile(partPath);
                PathsConfig.AppendLauncherLog($"Background download failed ({task.FileName}): {ex.Message}");
                lock (StateLock)
                {
                    task.Status = "failed";
                    task.SpeedBytesPerSec = 0;
                    task.Error = ex.Message;
                    SaveHistoryLocked();
                }
                NotifyChanged(forceNotification: true);
            }
            finally
            {
                ActiveTokens.TryRemove(task.Id, out _);
                cts.Dispose();
                if (acquired)
                    DownloadSlots.Release();
                SyncForegroundNotification();
            }
        });
    }

    private static (string? SavedUri, string? LocalPath, string DisplayPath) SaveCompletedArchive(string tempPath, string fileName)
    {
        string? customTree;
        string? customDisplay;
        lock (StateLock)
        {
            customTree = _settings.CustomTreeUri;
            customDisplay = _settings.CustomDisplayName;
        }

        string mime = GuessMimeType(fileName);

        // 1. User-selected SAF directory
        if (!string.IsNullOrWhiteSpace(customTree))
        {
            try
            {
                var treeUri = Android.Net.Uri.Parse(customTree);
                if (treeUri != null)
                {
                    var resolver = Android.App.Application.Context.ContentResolver!;
                    string? docId = DocumentsContract.GetTreeDocumentId(treeUri);
                    if (!string.IsNullOrEmpty(docId))
                    {
                        var parentDocUri = DocumentsContract.BuildDocumentUriUsingTree(treeUri, docId);
                        var createdUri = parentDocUri != null
                            ? DocumentsContract.CreateDocument(resolver, parentDocUri, mime, fileName)
                            : null;
                        if (createdUri != null)
                        {
                            using var src = File.OpenRead(tempPath);
                            using var dst = resolver.OpenOutputStream(createdUri)
                                ?? throw new IOException("Cannot open SAF output stream");
                            src.CopyTo(dst);
                            dst.Flush();
                            string display = $"{customDisplay ?? "Custom"}/{fileName}";
                            return (createdUri.ToString(), null, display);
                        }
                    }
                }
            }
            catch (Exception ex)
            {
                PathsConfig.AppendLauncherLog($"SAF save failed, falling back to default Downloads: {ex.Message}");
            }
        }

        // 2. Default: Download/ReSDW Downloads via MediaStore (Android 10+ zero storage permissions)
        if (Build.VERSION.SdkInt >= BuildVersionCodes.Q)
        {
            try
            {
                var resolver = Android.App.Application.Context.ContentResolver!;
                using var values = new ContentValues();
                values.Put(MediaStore.IMediaColumns.DisplayName, fileName);
                values.Put(MediaStore.IMediaColumns.MimeType, mime);
                values.Put(MediaStore.IMediaColumns.RelativePath, DefaultRelativePath);
                values.Put(MediaStore.IMediaColumns.IsPending, 1);

                var uri = resolver.Insert(MediaStore.Downloads.ExternalContentUri, values);
                if (uri != null)
                {
                    try
                    {
                        using var src = File.OpenRead(tempPath);
                        using var dst = resolver.OpenOutputStream(uri)
                            ?? throw new IOException("Cannot open MediaStore output stream");
                        src.CopyTo(dst);
                        dst.Flush();

                        using var ready = new ContentValues();
                        ready.Put(MediaStore.IMediaColumns.IsPending, 0);
                        resolver.Update(uri, ready, null, null);
                        return (uri.ToString(), null, $"{DefaultFolderDisplay}/{fileName}");
                    }
                    catch
                    {
                        try { resolver.Delete(uri, null, null); } catch { }
                        throw;
                    }
                }
            }
            catch (Exception ex)
            {
                PathsConfig.AppendLauncherLog($"MediaStore Downloads save failed, falling back to app Downloads: {ex.Message}");
            }
        }

        // 3. Fallback (Android 9 or MediaStore unavailable): app-private external Downloads folder
        string fallbackDir = Path.Combine(PathsConfig.ExternalFilesDir, "Downloads");
        Directory.CreateDirectory(fallbackDir);
        string destPath = EnsureUniqueFilePath(fallbackDir, fileName);
        File.Copy(tempPath, destPath, overwrite: true);
        return (null, destPath, $"ReSDW Downloads/{Path.GetFileName(destPath)}");
    }

    private static void CopySavedArchiveToTemp(ModDownloadTaskDto task, string tempCopy)
    {
        if (!string.IsNullOrWhiteSpace(task.SavedUri))
        {
            var uri = Android.Net.Uri.Parse(task.SavedUri);
            if (uri != null)
            {
                var resolver = Android.App.Application.Context.ContentResolver!;
                using var src = resolver.OpenInputStream(uri)
                    ?? throw new FileNotFoundException(HostStrings.Get("download.fileMissing"));
                using var dst = File.Create(tempCopy);
                src.CopyTo(dst);
                return;
            }
        }

        if (!string.IsNullOrWhiteSpace(task.LocalFilePath) && File.Exists(task.LocalFilePath))
        {
            File.Copy(task.LocalFilePath, tempCopy, overwrite: true);
            return;
        }

        throw new FileNotFoundException(HostStrings.Get("download.fileMissing"));
    }

    private static void TryDeleteSavedFile(ModDownloadTaskDto task)
    {
        try
        {
            if (!string.IsNullOrWhiteSpace(task.SavedUri))
            {
                var uri = Android.Net.Uri.Parse(task.SavedUri);
                if (uri != null)
                {
                    var resolver = Android.App.Application.Context.ContentResolver!;
                    try { DocumentsContract.DeleteDocument(resolver, uri); return; } catch { }
                    try { resolver.Delete(uri, null, null); } catch { }
                }
            }
            if (!string.IsNullOrWhiteSpace(task.LocalFilePath))
                AtomicFile.TryDeleteFile(task.LocalFilePath);
        }
        catch { }
    }

    private static void NotifyChanged(bool forceNotification)
    {
        long now = System.Environment.TickCount64;
        if (!forceNotification && now - _lastNotifyMs < 220)
            return;
        _lastNotifyMs = now;

        SyncForegroundNotification();
        try
        {
            ActiveCountChanged?.Invoke(GetActiveCount());
        }
        catch { }
        try
        {
            _eventEmitter?.Invoke("modDownloadsChanged", GetStatePayload());
        }
        catch { }
    }

    private static void SyncForegroundNotification()
    {
        int active;
        string currentName = string.Empty;
        int pct = 0;

        lock (StateLock)
        {
            var running = Tasks.Where(t => t.Status is "downloading" or "queued").ToList();
            active = running.Count;
            var first = running.FirstOrDefault(t => t.Status == "downloading") ?? running.FirstOrDefault();
            if (first != null)
            {
                currentName = first.FileName;
                pct = first.ProgressPercent;
            }
        }

        if (active > 0)
            DownloadKeepAliveService.UpdateProgress(active, currentName, pct);
        else
            DownloadKeepAliveService.End();
    }

    private static void EnsureLoaded()
    {
        if (_loaded) return;
        lock (StateLock)
        {
            if (_loaded) return;
            _loaded = true;
            try
            {
                if (File.Exists(SettingsPath))
                {
                    var loaded = JsonConvert.DeserializeObject<DownloadSettings>(File.ReadAllText(SettingsPath));
                    if (loaded != null) _settings = loaded;
                }
            }
            catch { }

            try
            {
                if (File.Exists(HistoryPath))
                {
                    var list = JsonConvert.DeserializeObject<List<ModDownloadTaskDto>>(File.ReadAllText(HistoryPath));
                    if (list != null)
                    {
                        foreach (var item in list)
                        {
                            // Interrupted tasks from a previous app session become failed/retriable
                            if (item.Status is "queued" or "downloading")
                            {
                                item.Status = "failed";
                                item.SpeedBytesPerSec = 0;
                                item.Error = HostStrings.Get("download.interrupted");
                            }
                            Tasks.Add(item);
                        }
                    }
                }
            }
            catch { }
        }
    }

    private static void TrimHistoryLocked()
    {
        if (Tasks.Count <= MaxHistoryItems) return;
        for (int i = Tasks.Count - 1; i >= 0 && Tasks.Count > MaxHistoryItems; i--)
        {
            if (Tasks[i].Status is "completed" or "failed" or "cancelled")
                Tasks.RemoveAt(i);
        }
    }

    private static void SaveHistoryLocked()
    {
        try
        {
            Directory.CreateDirectory(PathsConfig.InternalConfigDir);
            AtomicFile.WriteAllText(HistoryPath, JsonConvert.SerializeObject(Tasks, Formatting.Indented));
        }
        catch { }
    }

    private static void SaveSettingsLocked()
    {
        try
        {
            Directory.CreateDirectory(PathsConfig.InternalConfigDir);
            AtomicFile.WriteAllText(SettingsPath, JsonConvert.SerializeObject(_settings, Formatting.Indented));
        }
        catch { }
    }

    private static ModDownloadTaskDto CloneTask(ModDownloadTaskDto t, HashSet<string>? installedIds = null)
    {
        bool matchedInstalled = t.Installed
            || (installedIds != null
                && t.Status == "completed"
                && t.ManifestUniqueIds is { Count: > 0 }
                && t.ManifestUniqueIds.All(id => installedIds.Contains(id)));

        return new()
        {
            Id = t.Id,
            FileName = t.FileName,
            Url = t.Url,
            Referer = t.Referer,
            UserAgent = t.UserAgent,
            Status = t.Status,
            DownloadedBytes = t.DownloadedBytes,
            TotalBytes = t.TotalBytes,
            SpeedBytesPerSec = t.SpeedBytesPerSec,
            ProgressPercent = t.ProgressPercent,
            Error = t.Error,
            SavedDisplayPath = t.SavedDisplayPath,
            SavedUri = t.SavedUri,
            LocalFilePath = t.LocalFilePath,
            Installed = matchedInstalled,
            InstalledKind = t.InstalledKind,
            InstalledSummary = t.InstalledSummary,
            ManifestUniqueIds = t.ManifestUniqueIds != null ? new List<string>(t.ManifestUniqueIds) : new(),
            CreatedAtUtc = t.CreatedAtUtc,
            CompletedAtUtc = t.CompletedAtUtc
        };
    }

    private static readonly Regex NexusIsoSuffixRegex = new(
        @"^(?<name>.+?)[_\-\s]+(?<modId>\d{2,7})[_\-\s]+(?<ver>\d+(?:\.\d+)*(?:[_\-][A-Za-z0-9]+)?)[_\-\s]+\d{4}-\d{2}-\d{2}T[\d\-]+Z(?:[_\-\s]+[A-Za-z0-9]+)?$",
        RegexOptions.Compiled | RegexOptions.IgnoreCase);

    private static readonly Regex NexusClassicSuffixRegex = new(
        @"^(?<name>.+?)-(?<modId>\d{2,7})-(?<ver>\d+(?:-\d+)+(?:-(?:alpha|beta|rc|pre|hotfix|v\d+)[a-z0-9]*)?)(?:-\d{8})?-\d{9,11}$",
        RegexOptions.Compiled | RegexOptions.IgnoreCase);

    private static readonly Regex NexusSimpleTimestampRegex = new(
        @"^(?<name>.+?)[_\-\s]+(?<modId>\d{2,7})[_\-\s]+\d{9,11}$",
        RegexOptions.Compiled | RegexOptions.IgnoreCase);

    private static string CleanArchiveFileName(string rawName)
    {
        string sanitized = SanitizeFileName(rawName);
        string ext = Path.GetExtension(sanitized);
        string stem = Path.GetFileNameWithoutExtension(sanitized);
        if (string.IsNullOrWhiteSpace(stem))
            return sanitized;

        string? cleanedStem = null;

        var mIso = NexusIsoSuffixRegex.Match(stem);
        if (mIso.Success)
        {
            string name = NormalizeNamePart(mIso.Groups["name"].Value);
            string ver = mIso.Groups["ver"].Value.Trim();
            bool nameAlreadyHasVer = Regex.IsMatch(name, @"\b\d+\.\d+(?:\.\d+)*\b");
            bool verIsTrivial = !ver.Contains('.') && nameAlreadyHasVer;
            cleanedStem = string.IsNullOrEmpty(name)
                ? ver
                : (verIsTrivial ? name : $"{name} {ver}");
        }
        else
        {
            var mClassic = NexusClassicSuffixRegex.Match(stem);
            if (mClassic.Success)
            {
                string name = NormalizeNamePart(mClassic.Groups["name"].Value);
                string ver = FormatHyphenVersion(mClassic.Groups["ver"].Value);
                cleanedStem = string.IsNullOrEmpty(name) ? ver : $"{name} {ver}";
            }
            else
            {
                var mSimple = NexusSimpleTimestampRegex.Match(stem);
                if (mSimple.Success)
                {
                    string name = NormalizeNamePart(mSimple.Groups["name"].Value);
                    if (!string.IsNullOrEmpty(name))
                        cleanedStem = name;
                }
            }
        }

        if (string.IsNullOrWhiteSpace(cleanedStem))
            return sanitized;

        return SanitizeFileName(cleanedStem + ext);
    }

    private static string NormalizeNamePart(string raw)
    {
        string s = raw.Replace('_', ' ').Trim(' ', '-', '.');
        while (s.Contains("  ", StringComparison.Ordinal))
            s = s.Replace("  ", " ", StringComparison.Ordinal);
        return s;
    }

    private static string FormatHyphenVersion(string rawVer)
    {
        // Convert numeric hyphen segments like "1-12-1-alpha" -> "1.12.1-alpha"
        var parts = rawVer.Split('-', StringSplitOptions.RemoveEmptyEntries);
        if (parts.Length == 0) return rawVer;
        var sb = new System.Text.StringBuilder(parts[0]);
        for (int i = 1; i < parts.Length; i++)
        {
            bool prevNumeric = parts[i - 1].All(char.IsDigit);
            bool currNumeric = parts[i].All(char.IsDigit);
            sb.Append(prevNumeric && currNumeric ? '.' : '-');
            sb.Append(parts[i]);
        }
        return sb.ToString();
    }

    private static string GetCanonicalUrl(string url)
    {
        if (Uri.TryCreate(url, UriKind.Absolute, out var uri))
            return uri.GetLeftPart(UriPartial.Path);
        return (url ?? string.Empty).Trim();
    }

    private static string SanitizeFileName(string name)
    {
        string clean = Path.GetFileName((name ?? "").Trim());
        if (string.IsNullOrWhiteSpace(clean))
            clean = "mod-download.zip";
        foreach (char c in Path.GetInvalidFileNameChars())
            clean = clean.Replace(c, '_');
        return clean;
    }

    private static string EnsureUniqueFilePath(string dir, string fileName)
    {
        string path = Path.Combine(dir, fileName);
        if (!File.Exists(path)) return path;
        string stem = Path.GetFileNameWithoutExtension(fileName);
        string ext = Path.GetExtension(fileName);
        for (int i = 2; i < 999; i++)
        {
            string candidate = Path.Combine(dir, $"{stem} ({i}){ext}");
            if (!File.Exists(candidate)) return candidate;
        }
        return Path.Combine(dir, $"{stem}-{Guid.NewGuid():N}{ext}");
    }

    private static string GuessMimeType(string fileName)
    {
        string ext = Path.GetExtension(fileName).ToLowerInvariant();
        return ext switch
        {
            ".zip" => "application/zip",
            ".7z" => "application/x-7z-compressed",
            ".rar" => "application/vnd.rar",
            ".png" => "image/png",
            ".json" => "application/json",
            _ => "application/octet-stream"
        };
    }

    private static string FormatTreeUriDisplay(Android.Net.Uri uri)
    {
        try
        {
            string? docId = DocumentsContract.GetTreeDocumentId(uri);
            if (!string.IsNullOrWhiteSpace(docId))
            {
                int colon = docId.IndexOf(':');
                if (colon >= 0 && colon + 1 < docId.Length)
                {
                    string rel = docId[(colon + 1)..].Trim('/');
                    if (!string.IsNullOrEmpty(rel))
                        return rel;
                }
                return docId;
            }
        }
        catch { }
        return uri.LastPathSegment ?? DefaultFolderDisplay;
    }
}
