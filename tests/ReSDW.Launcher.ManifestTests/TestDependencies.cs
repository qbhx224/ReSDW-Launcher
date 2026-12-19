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
        internal static string CurrentVersionString => "1.6.15.3";
        internal static long GetLauncherVersionCode() => 1;
        internal static string GetLauncherVersionName() => "test";
    }
}

namespace ReSDW.Launcher.Services
{
    // Android log collection is outside the desktop test harness.
    internal static class DiagnosticsService
    {
        internal static string BuildAiLogFingerprintSource() => "";
        internal static string BuildAiApiLogPayload(int maxChars) => "";
    }
}
