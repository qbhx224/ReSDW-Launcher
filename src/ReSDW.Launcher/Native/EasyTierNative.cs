using System.Runtime.InteropServices;

namespace ReSDW.Launcher.Native;

// The launcher owns a single instance. All calls are serialized by RemoteCoopService.
internal static class EasyTierNative
{
    private const string Library = "libeasytier_ffi.so";

    [StructLayout(LayoutKind.Sequential)]
    private struct KeyValuePair
    {
        public IntPtr Key;
        public IntPtr Value;
    }

    [DllImport(Library, CallingConvention = CallingConvention.Cdecl)]
    private static extern int parse_config([MarshalAs(UnmanagedType.LPUTF8Str)] string config);

    [DllImport(Library, CallingConvention = CallingConvention.Cdecl)]
    private static extern int run_network_instance([MarshalAs(UnmanagedType.LPUTF8Str)] string config);

    [DllImport(Library, CallingConvention = CallingConvention.Cdecl)]
    private static extern int retain_network_instance(IntPtr names, nuint count);

    [DllImport(Library, CallingConvention = CallingConvention.Cdecl)]
    private static extern int collect_network_infos(out KeyValuePair info, nuint capacity);

    [DllImport(Library, CallingConvention = CallingConvention.Cdecl)]
    internal static extern int set_tun_fd([MarshalAs(UnmanagedType.LPUTF8Str)] string name, int fd);

    [DllImport(Library, CallingConvention = CallingConvention.Cdecl)]
    private static extern void get_error_msg(out IntPtr message);

    [DllImport(Library, CallingConvention = CallingConvention.Cdecl)]
    private static extern void free_string(IntPtr value);

    private static void Check(int result)
    {
        if (result >= 0) return;
        // Native diagnostics can contain the complete TOML. Never propagate them.
        get_error_msg(out var message);
        free_string(message);
        throw new InvalidOperationException("EasyTier");
    }

    internal static void Start(string config)
    {
        Check(parse_config(config));
        Check(run_network_instance(config));
    }

    internal static void Stop() => Check(retain_network_instance(IntPtr.Zero, 0));

    internal static string? Collect()
    {
        KeyValuePair pair = default;
        try
        {
            int count = collect_network_infos(out pair, 1);
            Check(count);
            return count == 0 ? null : Marshal.PtrToStringUTF8(pair.Value);
        }
        finally
        {
            free_string(pair.Key);
            free_string(pair.Value);
        }
    }
}
