namespace ReSDW.Launcher.UI.Rpc;

/// <summary>
/// Domain RPC exception carrying a stable machine-readable error code alongside a user-facing message.
/// </summary>
public sealed class RpcException : Exception
{
    public string Code { get; }

    public RpcException(string code, string message, Exception? inner = null)
        : base(message, inner)
    {
        Code = code;
    }

    public static string MapErrorCode(Exception ex) => ex switch
    {
        RpcException re => re.Code,
        FileNotFoundException or DirectoryNotFoundException => "NOT_FOUND",
        ArgumentException => "INVALID_ARGUMENT",
        FormatException => "INVALID_FORMAT",
        UnauthorizedAccessException => "PERMISSION_DENIED",
        NotSupportedException => "NOT_SUPPORTED",
        InvalidOperationException => "INVALID_STATE",
        IOException => "IO_ERROR",
        _ => "RPC_ERROR"
    };
}
