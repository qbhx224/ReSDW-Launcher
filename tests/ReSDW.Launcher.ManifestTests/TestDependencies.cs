namespace Android.App
{
    internal static class Application
    {
        internal static TestContext Context { get; set; } = null!;
    }

    internal sealed class TestContext(string root)
    {
        internal TestDirectory FilesDir => new(Path.Combine(root, "files"));
        internal TestDirectory CacheDir => new(Path.Combine(root, "cache"));
        internal TestDirectory NoBackupFilesDir => new(Path.Combine(root, "no_backup"));
        internal TestDirectory GetExternalFilesDir(string? type) => new(Path.Combine(root, "external"));
        internal TestDirectory GetDir(string name, Content.FileCreationMode mode) => new(Path.Combine(root, name));
    }

    internal sealed record TestDirectory(string AbsolutePath);
}

namespace Android.Content
{
    internal enum FileCreationMode { Private }
}

namespace Android.OS
{
    internal sealed class StatFs : IDisposable
    {
        internal StatFs(string path) { }
        internal long AvailableBytes => long.MaxValue;
        public void Dispose() { }
    }

    internal static class Process
    {
        internal static int MyPid() => Environment.ProcessId;
    }
}

namespace ReSDW.Launcher.Core
{
    internal static class StardewApkTool
    {
        internal static string CurrentVersionString => throw new NotSupportedException();
    }
}

namespace ReSDW.Launcher.Services
{
    internal static class ModFixService
    {
        internal static string? FindPluginDirectory(string pluginId)
        {
            string directory = Path.Combine(Core.PathsConfig.ModFixesDir, pluginId);
            string dll = Path.Combine(directory, pluginId + ".dll");
            return File.Exists(dll) || File.Exists(dll + ".disabled") ? directory : null;
        }
    }

    internal sealed class BackupMetadataDto
    {
        public string? Type { get; init; }
        public string? Name { get; init; }
        public string? UniqueId { get; init; }
        public string? FolderName { get; init; }
        public string? GameVersion { get; init; }
        public string? CreatedAt { get; init; }
    }

    internal static class SaveService
    {
        // The test ZIP represents a legacy backup without a metadata entry.
        internal static BackupMetadataDto? ReadBackupMetadata(string zipPath) => null;

        internal static string ResolveExistingSaveDir(string folderName)
        {
            string active = Path.Combine(Core.PathsConfig.SavesDir, folderName);
            return Directory.Exists(active) ? active : Path.Combine(Core.PathsConfig.HiddenSavesDir, folderName);
        }
    }
}
