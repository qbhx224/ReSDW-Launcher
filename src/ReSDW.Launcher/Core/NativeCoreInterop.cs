using System.Runtime.CompilerServices;
using System.Runtime.InteropServices;
using Newtonsoft.Json.Linq;

namespace ReSDW.Launcher.Core;

/// <summary>
/// High-speed P/Invoke bridge to the optional Rust native core (libresdw_core.so).
/// Automatically falls back to managed C# implementations if the native .so is not packaged.
/// </summary>
public static partial class NativeCoreInterop
{
    private const string LibName = "resdw_core";
    private static bool? _available;
    private static string _version = "Managed C# Fallback";
    private static readonly ThreadLocal<Action<int, int>?> CurrentExtractProgress = new();

    [LibraryImport(LibName)]
    private static partial IntPtr resdw_core_version();

    [LibraryImport(LibName)]
    private static partial void resdw_free_string(IntPtr ptr);

    [LibraryImport(LibName, StringMarshalling = StringMarshalling.Utf8)]
    private static partial IntPtr resdw_extract_xaba_from_apk(string apkPath, string outDir);

    [LibraryImport(LibName, StringMarshalling = StringMarshalling.Utf8)]
    private static partial IntPtr resdw_extract_stardew_content(string apkPath, string outDir);

    [LibraryImport(LibName, StringMarshalling = StringMarshalling.Utf8)]
    private static partial IntPtr resdw_extract_archive_safe(string archivePath, string outDir);

    [LibraryImport(LibName, StringMarshalling = StringMarshalling.Utf8)]
    private static unsafe partial IntPtr resdw_extract_archive_safe_progress(
        string archivePath,
        string outDir,
        delegate* unmanaged[Cdecl]<nuint, nuint, void> onProgress);

    [LibraryImport(LibName, StringMarshalling = StringMarshalling.Utf8)]
    private static partial IntPtr resdw_scan_mods_json(string modsDir, string disabledDir);

    [UnmanagedCallersOnly(CallConvs = [typeof(CallConvCdecl)])]
    private static void NativeExtractProgressTrampoline(nuint done, nuint total)
    {
        try
        {
            CurrentExtractProgress.Value?.Invoke(
                done > int.MaxValue ? int.MaxValue : (int)done,
                total > int.MaxValue ? int.MaxValue : (int)total);
        }
        catch
        {
            // Never let managed exceptions cross the FFI boundary
        }
    }

    private static string TakeString(IntPtr ptr)
    {
        if (ptr == IntPtr.Zero) return string.Empty;
        try
        {
            return Marshal.PtrToStringUTF8(ptr) ?? string.Empty;
        }
        finally
        {
            resdw_free_string(ptr);
        }
    }

    public static bool IsAvailable
    {
        get
        {
            if (_available.HasValue) return _available.Value;
            try
            {
                string ver = TakeString(resdw_core_version());
                if (!string.IsNullOrWhiteSpace(ver))
                {
                    _version = ver;
                    _available = true;
                    return true;
                }
            }
            catch
            {
                // Native Rust .so not bundled — gracefully use managed C# fallback
            }
            _available = false;
            return false;
        }
    }

    public static string Version => IsAvailable ? _version : "Managed C# Fallback";

    public static bool TryExtractXaba(string apkPath, string outDir, out int extractedCount, out string? error)
    {
        extractedCount = 0;
        error = null;
        if (!IsAvailable) return false;
        try
        {
            string json = TakeString(resdw_extract_xaba_from_apk(apkPath, outDir));
            var obj = JObject.Parse(json);
            if (obj["ok"]?.Value<bool>() == true)
            {
                extractedCount = obj["extracted_count"]?.Value<int>() ?? 0;
                return true;
            }
            error = obj["error"]?.Value<string>() ?? "Unknown Rust XABA error";
            return false;
        }
        catch (Exception ex)
        {
            error = ex.Message;
            return false;
        }
    }

    public static bool TryExtractStardewContent(string apkPath, string outDir, out int extractedFiles, out string? error)
    {
        extractedFiles = 0;
        error = null;
        if (!IsAvailable) return false;
        try
        {
            string json = TakeString(resdw_extract_stardew_content(apkPath, outDir));
            var obj = JObject.Parse(json);
            if (obj["ok"]?.Value<bool>() == true)
            {
                extractedFiles = obj["extracted_files"]?.Value<int>() ?? 0;
                return true;
            }
            error = obj["error"]?.Value<string>() ?? "Unknown Rust Content error";
            return false;
        }
        catch (Exception ex)
        {
            error = ex.Message;
            return false;
        }
    }

    public static bool TryExtractArchive(
        string archivePath,
        string outDir,
        out int extractedFiles,
        out string? error,
        Action<int, int>? onProgress = null)
    {
        extractedFiles = 0;
        error = null;
        if (!IsAvailable) return false;
        try
        {
            string json;
            if (onProgress == null)
            {
                json = TakeString(resdw_extract_archive_safe(archivePath, outDir));
            }
            else
            {
                var prev = CurrentExtractProgress.Value;
                CurrentExtractProgress.Value = onProgress;
                try
                {
                    unsafe
                    {
                        json = TakeString(resdw_extract_archive_safe_progress(
                            archivePath,
                            outDir,
                            &NativeExtractProgressTrampoline));
                    }
                }
                catch (EntryPointNotFoundException)
                {
                    json = TakeString(resdw_extract_archive_safe(archivePath, outDir));
                }
                finally
                {
                    CurrentExtractProgress.Value = prev;
                }
            }

            var obj = JObject.Parse(json);
            if (obj["ok"]?.Value<bool>() == true)
            {
                extractedFiles = obj["extracted_files"]?.Value<int>() ?? 0;
                return true;
            }
            error = obj["error"]?.Value<string>() ?? "Unknown Rust archive error";
            return false;
        }
        catch (Exception ex)
        {
            error = ex.Message;
            return false;
        }
    }

    public static string? TryScanModsJson(string modsDir, string disabledDir)
    {
        if (!IsAvailable) return null;
        try
        {
            return TakeString(resdw_scan_mods_json(modsDir, disabledDir));
        }
        catch
        {
            return null;
        }
    }
}
