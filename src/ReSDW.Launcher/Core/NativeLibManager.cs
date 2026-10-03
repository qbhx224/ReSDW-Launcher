using System.Runtime.InteropServices;

namespace ReSDW.Launcher.Core;

public static class NativeLibManager
{
    [DllImport("lwjgl_lz4", EntryPoint = "LZ4_compressBound")]
    private static extern int Lz4CompressBound(int inputSize);

    public static void VerifyNativeLibraries()
    {
        foreach (string lib in new[] { "openal32", "lwjgl_lz4" })
        {
            try
            {
                Java.Lang.JavaSystem.LoadLibrary(lib);
            }
            catch (Exception ex)
            {
                PathsConfig.AppendLauncherLog($"Warning: LoadLibrary({lib}) failed: {ex.Message}");
            }
        }

        try
        {
            int bound = Lz4CompressBound(10);
            PathsConfig.AppendLauncherLog($"Verified libopenal32.so & liblwjgl_lz4.so (LZ4_compressBound(10)={bound})");
        }
        catch (Exception ex)
        {
            PathsConfig.AppendLauncherLog($"Warning: liblwjgl_lz4 probe failed: {ex.Message}");
        }
    }
}
