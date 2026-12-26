using System.IO.Compression;
using System.Reflection;
using Mono.Cecil;
using Newtonsoft.Json;
using ReSDW.Launcher.Services;
using ReSDW.Launcher.Localization;

namespace ReSDW.Launcher.Core;

/// <summary>
/// Manages SMAPI-Android core installation from online/local ZIP archives,
/// SemVer comparison, minimum-compatibility checks, and AppDomain.AssemblyResolve
/// for smapi-internal/, Stardew Assemblies/, and ModFixes/.
/// (No SMAPI or plugin binaries are bundled inside the APK.)
/// </summary>
public static class SmapiCoreManager
{
    public const string MinSupportedSmapiVersion = "4.5.2.1";

    private static readonly object VersionLock = new();
    private static (long Length, DateTime LastWriteTimeUtc, string Version)? _cachedVersion;
    private static bool _resolverInstalled;
    private static FileStream? _gameProcessLock;
    private static FileStream? _assembliesGameLock;
    private static readonly object GameProcessLockGate = new();
    private const string CoreDllName = "StardewModdingAPI.dll";
    private const string CandidatePrefix = ".smapi-candidate-";
    private const string BackupPrefix = ".smapi-backup-";
    private static readonly string[] RequiredDependencies = ["SMAPI.Toolkit.dll", "SMAPI.Toolkit.CoreInterfaces.dll"];
    private static readonly string[] DeprecatedCoreAssemblies = ["System.CodeDom.dll", "System.Management.dll"];

    private sealed record UpdateTransaction(
        [property: JsonProperty("state")] string State,
        [property: JsonProperty("currentPath")] string CurrentPath,
        [property: JsonProperty("candidatePath")] string CandidatePath,
        [property: JsonProperty("backupPath")] string BackupPath,
        [property: JsonProperty("targetVersion")] string TargetVersion);

    private sealed class AssembliesLock(FileStream? game, FileStream assemblies) : IDisposable
    {
        public void Dispose()
        {
            try { assemblies.Dispose(); }
            finally
            {
                if (game != null)
                    ReleaseAssembliesGameLock(game);
            }
        }
    }

    internal static void HoldGameProcessLock()
    {
        lock (GameProcessLockGate)
        {
            if (_gameProcessLock != null)
                return;

            FileStream gameLock = OpenExclusiveLock(PathsConfig.GameLockPath)
                ?? throw new InvalidOperationException(HostStrings.Get("smapi.busy"));
            try
            {
                SaveRestoreTransaction.RecoverInterrupted();
                _gameProcessLock = gameLock;
            }
            catch
            {
                gameLock.Dispose();
                throw;
            }
        }
    }

    internal static FileStream LockSaveRestore()
    {
        lock (GameProcessLockGate)
        {
            if (_gameProcessLock is null && OpenExclusiveLock(PathsConfig.GameLockPath) is { } gameLock)
                return gameLock;
            throw new InvalidOperationException(HostStrings.Get("smapi.exit"));
        }
    }

    private static FileStream? OpenExclusiveLock(string path)
    {
        Directory.CreateDirectory(PathsConfig.InternalConfigDir);
        try
        {
            return new FileStream(path, FileMode.OpenOrCreate, FileAccess.ReadWrite, FileShare.None);
        }
        catch (IOException)
        {
            return null;
        }
    }

    private static AssembliesLock? TryLockAssemblies()
    {
        FileStream? game = null;
        lock (GameProcessLockGate)
        {
            if (_gameProcessLock == null)
            {
                if (_assembliesGameLock != null)
                    return null;

                game = OpenExclusiveLock(PathsConfig.GameLockPath);
                if (game == null)
                    return null;

                _assembliesGameLock = game;
            }
        }

        try
        {
            var assemblies = OpenExclusiveLock(PathsConfig.AssembliesLockPath)
                ?? throw new InvalidOperationException(HostStrings.Get("smapi.inUse"));
            return new AssembliesLock(game, assemblies);
        }
        catch
        {
            if (game != null)
                ReleaseAssembliesGameLock(game);
            throw;
        }
    }

    private static void ReleaseAssembliesGameLock(FileStream game)
    {
        lock (GameProcessLockGate)
        {
            if (!ReferenceEquals(_assembliesGameLock, game))
                return;

            try { game.Dispose(); }
            finally { _assembliesGameLock = null; }
        }
    }

    internal static bool IsGameRunning()
    {
        if (!Monitor.TryEnter(GameProcessLockGate))
            return false;

        try
        {
            if (_gameProcessLock != null)
                return true;
            if (_assembliesGameLock != null)
                return false;

            using var game = OpenExclusiveLock(PathsConfig.GameLockPath);
            return game == null;
        }
        finally { Monitor.Exit(GameProcessLockGate); }
    }

    internal static IDisposable LockAssemblies(string? gameRunningMessage = null) =>
        TryLockAssemblies() ?? throw new InvalidOperationException(gameRunningMessage ?? HostStrings.Get("smapi.close"));

    public static bool IsInstalled => File.Exists(PathsConfig.SmapiDllPath);

    public static bool IsVersionSupported(string? version) =>
        !string.IsNullOrWhiteSpace(version) &&
        CompareSemVer(version, MinSupportedSmapiVersion) >= 0;

    public static string GetInstalledSmapiVersion()
    {
        lock (VersionLock)
        {
            try
            {
                var dll = new FileInfo(PathsConfig.SmapiDllPath);
                if (!dll.Exists)
                {
                    _cachedVersion = null;
                    return string.Empty;
                }

                long length = dll.Length;
                DateTime lastWrite = dll.LastWriteTimeUtc;
                if (_cachedVersion is { } cached && cached.Length == length && cached.LastWriteTimeUtc == lastWrite)
                    return cached.Version;

                string version = ReadSmapiVersion(dll.FullName);
                _cachedVersion = (length, lastWrite, version);
                return version;
            }
            catch
            {
                _cachedVersion = null;
                return string.Empty;
            }
        }
    }

    private static (long Length, DateTime LastWriteTimeUtc, int BuildCode)? _cachedBuildCode;

    public static int GetInstalledSmapiBuildCode()
    {
        lock (VersionLock)
        {
            try
            {
                var dll = new FileInfo(PathsConfig.SmapiDllPath);
                if (!dll.Exists)
                {
                    _cachedBuildCode = null;
                    return 0;
                }

                long length = dll.Length;
                DateTime lastWrite = dll.LastWriteTimeUtc;
                if (_cachedBuildCode is { } cached && cached.Length == length && cached.LastWriteTimeUtc == lastWrite)
                    return cached.BuildCode;

                int code = ReadSmapiBuildCode(dll.FullName);
                _cachedBuildCode = (length, lastWrite, code);
                return code;
            }
            catch
            {
                _cachedBuildCode = null;
                return 0;
            }
        }
    }

    private static int ReadSmapiBuildCode(string dllPath)
    {
        using var asm = AssemblyDefinition.ReadAssembly(dllPath);
        var early = asm.MainModule.Types.FirstOrDefault(t => t.FullName == "StardewModdingAPI.EarlyConstants");
        var field = early?.Fields.FirstOrDefault(f => f.Name == "AndroidBuildCode");
        if (field?.Constant is int intCode && intCode > 0)
            return intCode;
        return 0;
    }

    private static string ReadSmapiVersion(string dllPath)
    {
        using var asm = AssemblyDefinition.ReadAssembly(dllPath);
        var early = asm.MainModule.Types.FirstOrDefault(t => t.FullName == "StardewModdingAPI.EarlyConstants");

        // Check RawApiVersionForAndroid (const) first — RawApiVersion is declared earlier as a non-const static field.
        var androidVerField = early?.Fields.FirstOrDefault(f => f.Name == "RawApiVersionForAndroid");
        if (androidVerField?.Constant is string androidVer && !string.IsNullOrWhiteSpace(androidVer))
            return androidVer;

        var rawVerField = early?.Fields.FirstOrDefault(f => f.Name == "RawApiVersion");
        if (rawVerField?.Constant is string rawVer && !string.IsNullOrWhiteSpace(rawVer))
            return rawVer;

        var fileVerAttr = asm.CustomAttributes.FirstOrDefault(a =>
            a.AttributeType.FullName == "System.Reflection.AssemblyFileVersionAttribute");
        if (fileVerAttr?.ConstructorArguments.FirstOrDefault().Value is string fileVer && !string.IsNullOrWhiteSpace(fileVer))
            return fileVer;

        return asm.Name.Version?.ToString() ?? string.Empty;
    }

    public static void EnsureInstalled(Action<string>? onProgress = null)
    {
        if (!IsInstalled)
            throw new FileNotFoundException(HostStrings.Get("smapi.missing"));
    }

    // The caller holds the assemblies lock.
    internal static void QuarantineStrayFileAtDirectory(string targetDirPath)
    {
        if (!File.Exists(targetDirPath) || Directory.Exists(targetDirPath))
            return;

        string quarantinePath = Path.Combine(PathsConfig.StagingDir,
            $"stray-assemblies-{DateTime.UtcNow:yyyyMMddHHmmssfff}-{Guid.NewGuid():N}");
        try
        {
            long bytes = new FileInfo(targetDirPath).Length;
            Directory.CreateDirectory(PathsConfig.StagingDir);
            File.Move(targetDirPath, quarantinePath);
            PathsConfig.AppendLauncherLog($"Quarantined stray file '{targetDirPath}' -> '{quarantinePath}' ({bytes} bytes)");
        }
        catch (Exception ex) when (ex is IOException or UnauthorizedAccessException)
        {
            PathsConfig.AppendLauncherLog($"Could not quarantine stray file '{targetDirPath}' -> '{quarantinePath}': {ex.Message}");
            throw new IOException(HostStrings.Format("smapi.quarantine", targetDirPath), ex);
        }
    }

    public static string InstallSmapiCoreArchive(string archiveFilePath, Action<string>? onProgress = null)
    {
        using var zip = ZipFile.OpenRead(archiveFilePath);
        string wrapperPrefix = FindCoreArchivePrefix(zip);
        using var assembliesLock = LockAssemblies();
        RecoverPendingUpdate();
        if (File.Exists(PathsConfig.SmapiUpdateTxPath))
            throw new IOException(HostStrings.Get("smapi.cleanup"));

        string current = Path.GetFullPath(PathsConfig.AssembliesDir);
        string root = Path.GetFullPath(PathsConfig.ExternalFilesDir);
        using var stat = new Android.OS.StatFs(root);
        long required = AtomicFile.ComputeDirectorySize(current) + 32L * 1024 * 1024;
        if (stat.AvailableBytes < required)
            throw new IOException(HostStrings.Format("smapi.storage", (required + 1048575) / 1048576));

        string id = Guid.NewGuid().ToString("N");
        var tx = new UpdateTransaction("preparing", current, Path.Combine(root, CandidatePrefix + id),
            Path.Combine(root, BackupPrefix + id), "");
        WriteUpdateTransaction(tx);
        try
        {
            onProgress?.Invoke(HostStrings.Get("smapi.staging"));
            PrepareCandidate(zip, wrapperPrefix, tx);
            string version = ValidateCandidate(tx.CandidatePath);
            tx = tx with { State = "committing", TargetVersion = version };
            WriteUpdateTransaction(tx);
        }
        catch
        {
            TryCleanUpdateTransaction(tx);
            throw;
        }

        lock (VersionLock)
        {
            bool backedUp = false;
            try
            {
                if (Directory.Exists(current))
                {
                    Directory.Move(current, tx.BackupPath);
                    backedUp = true;
                }
                QuarantineStrayFileAtDirectory(current);
                Directory.Move(tx.CandidatePath, current);
                _cachedVersion = null;
            }
            catch (Exception installError)
            {
                if (backedUp)
                {
                    try
                    {
                        Directory.Move(tx.BackupPath, current);
                    }
                    catch (Exception rollbackError)
                    {
                        throw new IOException(HostStrings.Get("smapi.switchFailed"),
                            new AggregateException(installError, rollbackError));
                    }
                }
                TryCleanUpdateTransaction(tx);
                throw;
            }
        }

        StorageMaintenance.ClearSmapiRewriteCache();
        TryCleanUpdateTransaction(tx);
        PathsConfig.AppendLauncherLog($"Installed SMAPI-Android core {tx.TargetVersion}");
        return tx.TargetVersion;
    }

    private static string FindCoreArchivePrefix(ZipArchive zip)
    {
        string? anchor = null;
        foreach (var entry in zip.Entries)
        {
            string path = PathsConfig.SafePath(entry.FullName);
            if (!Path.GetFileName(path).Equals(CoreDllName, StringComparison.OrdinalIgnoreCase))
                continue;
            if (path.Equals(CoreDllName, StringComparison.OrdinalIgnoreCase))
                return "";
            anchor ??= path;
        }

        if (anchor == null)
            throw new InvalidDataException(HostStrings.Format("smapi.missingDll", CoreDllName));
        return anchor[..(anchor.LastIndexOf('/') + 1)];
    }

    private static void PrepareCandidate(ZipArchive zip, string wrapperPrefix, UpdateTransaction tx)
    {
        Directory.CreateDirectory(tx.CandidatePath);
        var replacements = new Dictionary<string, ZipArchiveEntry>(StringComparer.OrdinalIgnoreCase);
        foreach (var entry in zip.Entries)
        {
            string relative = PathsConfig.SafePath(entry.FullName);
            if (relative.EndsWith('/') || !relative.StartsWith(wrapperPrefix, StringComparison.OrdinalIgnoreCase))
                continue;

            string destination = PathsConfig.ResolveSafeChild(tx.CandidatePath, relative[wrapperPrefix.Length..]);
            string name = Path.GetFileName(destination);
            if (name.Equals("SkiaSharp.dll", StringComparison.OrdinalIgnoreCase) ||
                IsGameAssembly(name))
                continue;
            if (!replacements.TryAdd(destination, entry))
                throw new InvalidDataException(HostStrings.Format("smapi.duplicate", entry.FullName));
        }

        if (Directory.Exists(tx.CurrentPath))
        {
            var options = new EnumerationOptions
            {
                RecurseSubdirectories = true,
                IgnoreInaccessible = false,
                AttributesToSkip = FileAttributes.ReparsePoint
            };
            foreach (string file in Directory.EnumerateFiles(tx.CurrentPath, "*", options))
            {
                string relative = Path.GetRelativePath(tx.CurrentPath, file);
                string destination = PathsConfig.ResolveSafeChild(tx.CandidatePath, relative);
                string name = Path.GetFileName(relative);
                if (name.Equals(CoreDllName, StringComparison.OrdinalIgnoreCase) ||
                    RequiredDependencies.Contains(name, StringComparer.OrdinalIgnoreCase) ||
                    DeprecatedCoreAssemblies.Contains(name, StringComparer.OrdinalIgnoreCase) ||
                    (replacements.ContainsKey(destination) && !IsUserConfig(name)))
                    continue;
                Directory.CreateDirectory(Path.GetDirectoryName(destination)!);
                File.Copy(file, destination);
            }
        }

        foreach (var (destination, entry) in replacements)
        {
            if (IsUserConfig(Path.GetFileName(destination)) && File.Exists(destination))
                continue;
            Directory.CreateDirectory(Path.GetDirectoryName(destination)!);
            entry.ExtractToFile(destination);
            if (new FileInfo(destination).Length != entry.Length)
                throw new InvalidDataException(HostStrings.Format("smapi.incomplete", entry.FullName));
        }
    }

    private static bool IsGameAssembly(string name) =>
        name.Equals("StardewValley.dll", StringComparison.OrdinalIgnoreCase) ||
        name.Equals("StardewValley.GameData.dll", StringComparison.OrdinalIgnoreCase) ||
        name.Equals("MonoGame.Framework.dll", StringComparison.OrdinalIgnoreCase) ||
        name.Equals("ReSDW.Launcher.dll", StringComparison.OrdinalIgnoreCase);

    private static bool IsUserConfig(string name) =>
        name.EndsWith(".user.json", StringComparison.OrdinalIgnoreCase);

    private static string ValidateCandidate(string directory, bool requireSupported = true)
    {
        string core = Path.Combine(directory, CoreDllName);
        if (!File.Exists(core))
            throw new InvalidDataException(HostStrings.Format("smapi.stagedMissing", CoreDllName));
        string version = ReadSmapiVersion(core);
        if (!Version.TryParse(version.Split('-', '+')[0], out _) || (requireSupported && !IsVersionSupported(version)))
            throw new InvalidDataException(HostStrings.Format("smapi.invalidVersion", version, MinSupportedSmapiVersion));

        foreach (string name in RequiredDependencies)
        {
            string dependency = Path.Combine(directory, "smapi-internal", name);
            if (!File.Exists(dependency))
                dependency = Path.Combine(directory, name);
            if (!File.Exists(dependency))
                throw new InvalidDataException(HostStrings.Format("smapi.missingDependency", name));
            using var assembly = AssemblyDefinition.ReadAssembly(dependency);
            if (!assembly.Name.Name.Equals(Path.GetFileNameWithoutExtension(name), StringComparison.OrdinalIgnoreCase))
                throw new InvalidDataException(HostStrings.Format("smapi.invalidDependency", name));
        }

        return version;
    }

    private static bool IsCompleteCore(string path, string? targetVersion = null)
    {
        try
        {
            string version = ValidateCandidate(path, requireSupported: targetVersion != null);
            return targetVersion == null || version.Equals(targetVersion, StringComparison.Ordinal);
        }
        catch (Exception ex) when (ex is IOException or InvalidDataException or BadImageFormatException
            or UnauthorizedAccessException or ArgumentException or IndexOutOfRangeException)
        {
            return false;
        }
    }

    private static bool HasPreviousAssemblies(string path) =>
        (File.Exists(Path.Combine(path, "StardewValley.dll")) &&
         File.Exists(Path.Combine(path, "MonoGame.Framework.dll"))) || IsCompleteCore(path);

    private static bool IsUpdateDirectory(string path, string prefix)
    {
        if (string.IsNullOrWhiteSpace(path)) return false;
        string full = Path.GetFullPath(path);
        string name = Path.GetFileName(full);
        return string.Equals(path, full, StringComparison.Ordinal)
            && string.Equals(Path.GetDirectoryName(full), Path.TrimEndingDirectorySeparator(Path.GetFullPath(PathsConfig.ExternalFilesDir)), StringComparison.Ordinal)
            && name.StartsWith(prefix, StringComparison.Ordinal)
            && Guid.TryParseExact(name[prefix.Length..], "N", out _);
    }

    private static void WriteUpdateTransaction(UpdateTransaction tx) =>
        AtomicFile.WriteAllText(PathsConfig.SmapiUpdateTxPath, JsonConvert.SerializeObject(tx, Formatting.Indented));

    public static void RecoverPendingUpdateIfNeeded()
    {
        if (!File.Exists(PathsConfig.SmapiUpdateTxPath)) return;
        using var assembliesLock = TryLockAssemblies();
        if (assembliesLock != null)
            RecoverPendingUpdate();
    }

    // Callers hold the assemblies lock during recovery.
    internal static void RecoverPendingUpdate()
    {
        if (!File.Exists(PathsConfig.SmapiUpdateTxPath)) return;
        var tx = JsonConvert.DeserializeObject<UpdateTransaction>(File.ReadAllText(PathsConfig.SmapiUpdateTxPath));
        if (tx == null ||
            !string.Equals(tx.CurrentPath, Path.GetFullPath(PathsConfig.AssembliesDir), StringComparison.Ordinal) ||
            !IsUpdateDirectory(tx.CandidatePath, CandidatePrefix) || !IsUpdateDirectory(tx.BackupPath, BackupPrefix))
            throw new InvalidDataException(HostStrings.Get("smapi.invalidPath"));

        if (tx.State == "preparing")
        {
            if (Directory.Exists(tx.BackupPath))
                throw new InvalidDataException(HostStrings.Get("smapi.inconsistent"));
            TryCleanUpdateTransaction(tx);
            return;
        }
        if (tx.State != "committing" || string.IsNullOrWhiteSpace(tx.TargetVersion))
            throw new InvalidDataException(HostStrings.Get("smapi.invalidState"));

        lock (VersionLock)
        {
            bool intactOriginal = !Directory.Exists(tx.BackupPath) && HasPreviousAssemblies(tx.CurrentPath);
            if (!intactOriginal && !IsCompleteCore(tx.CurrentPath, tx.TargetVersion))
            {
                string restorePath = IsCompleteCore(tx.CandidatePath, tx.TargetVersion) ? tx.CandidatePath
                    : HasPreviousAssemblies(tx.BackupPath) ? tx.BackupPath
                    : throw new InvalidDataException(HostStrings.Get("smapi.noRecovery"));
                if (Directory.Exists(tx.CurrentPath))
                    Directory.Delete(tx.CurrentPath, recursive: true);
                QuarantineStrayFileAtDirectory(tx.CurrentPath);
                Directory.Move(restorePath, tx.CurrentPath);
            }
            _cachedVersion = null;
        }

        StorageMaintenance.ClearSmapiRewriteCache();
        TryCleanUpdateTransaction(tx);
        PathsConfig.AppendLauncherLog("Recovered pending SMAPI core update");
    }

    private static void TryCleanUpdateTransaction(UpdateTransaction tx)
    {
        try
        {
            if (Directory.Exists(tx.CandidatePath))
                Directory.Delete(tx.CandidatePath, recursive: true);
            if (Directory.Exists(tx.BackupPath))
                Directory.Delete(tx.BackupPath, recursive: true);
            File.Delete(PathsConfig.SmapiUpdateTxPath);
        }
        catch (Exception ex) when (ex is IOException or UnauthorizedAccessException)
        {
            PathsConfig.AppendLauncherLog($"SMAPI update cleanup will retry: {ex.Message}");
        }
    }

    public static int CompareSemVer(string a, string b)
    {
        static int[] ParseParts(string s)
        {
            if (string.IsNullOrWhiteSpace(s)) return Array.Empty<int>();
            string core = s.Split('-', '+')[0];
            return core.Split('.')
                .Select(p => int.TryParse(p, out int n) ? n : 0)
                .ToArray();
        }
        var pa = ParseParts(a);
        var pb = ParseParts(b);
        int len = Math.Max(pa.Length, pb.Length);
        for (int i = 0; i < len; i++)
        {
            int va = i < pa.Length ? pa[i] : 0;
            int vb = i < pb.Length ? pb[i] : 0;
            if (va != vb) return va.CompareTo(vb);
        }
        return 0;
    }

    public static void InstallAssemblyResolver()
    {
        if (_resolverInstalled) return;
        _resolverInstalled = true;

        string assembliesDir = PathsConfig.AssembliesDir;
        string internalDir = Path.Combine(assembliesDir, "smapi-internal");
        string modFixesDir = PathsConfig.ModFixesDir;

        AppDomain.CurrentDomain.AssemblyResolve += (_, args) =>
        {
            try
            {
                var req = new AssemblyName(args.Name);
                string? simpleName = req.Name;
                if (string.IsNullOrWhiteSpace(simpleName)) return null;
                if (Path.GetFileName(simpleName) != simpleName) return null;

                if (simpleName.Equals("Stardew Valley", StringComparison.OrdinalIgnoreCase))
                    simpleName = "StardewValley";

                var loaded = AppDomain.CurrentDomain.GetAssemblies()
                    .FirstOrDefault(a => string.Equals(a.GetName().Name, simpleName, StringComparison.OrdinalIgnoreCase));
                if (loaded != null) return loaded;

                string p1 = Path.Combine(internalDir, simpleName + ".dll");
                if (File.Exists(p1)) return Assembly.LoadFrom(p1);

                string p2 = Path.Combine(assembliesDir, simpleName + ".dll");
                if (File.Exists(p2)) return Assembly.LoadFrom(p2);

                string p3 = Path.Combine(modFixesDir, simpleName + ".dll");
                if (File.Exists(p3)) return Assembly.LoadFrom(p3);
            }
            catch (Exception ex)
            {
                PathsConfig.AppendLauncherLog($"AssemblyResolve error for {args.Name}: {ex.Message}");
            }
            return null;
        };
    }
}
