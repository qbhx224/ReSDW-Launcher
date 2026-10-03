using System.Reflection;
using System.Reflection.Emit;
using Android.App;
using Android.Provider;
using HarmonyLib;
using ReSDW.Launcher.Core;

namespace ReSDW.Launcher.Game;

/// <summary>
/// Runtime Harmony performance patches applied immediately after loading StardewModdingAPI.dll:
/// 1. IL Transpiler reducing AndroidSModHooks main-thread task budget from 32.0ms -> 8.0ms.
/// 2. Suppresses repetitive "Done taskOnMainThread:" debug log spam.
/// 3. Throttles non-critical ADB logcat output to 24 messages/sec while passing all errors/warnings.
/// </summary>
public static class SmapiPerformancePatcher
{
    private const double TargetBudgetMs = 8.0;
    private static long _windowStartMs;
    private static int _windowCount;
    private static bool _adbEnabledCached;
    private static long _adbCheckMs;

    public static void Apply(Assembly smapiAssembly, bool enable8msBudget, bool enableAdbThrottle)
    {
        var harmony = new Harmony("ReSDW.SmapiPerformance");

        if (enable8msBudget)
        {
            try
            {
                var hooksType = smapiAssembly.GetType("StardewModdingAPI.Mobile.AndroidSModHooks");
                var target = hooksType?.GetMethod("OnGameUpdating_TaskUpdate", BindingFlags.Instance | BindingFlags.Static | BindingFlags.Public | BindingFlags.NonPublic);
                if (target != null)
                {
                    harmony.Patch(target, transpiler: new HarmonyMethod(typeof(SmapiPerformancePatcher), nameof(TranspileTaskBudget)));
                    PathsConfig.AppendLauncherLog("Applied 8ms main-thread task budget transpiler");
                }
            }
            catch (Exception ex)
            {
                PathsConfig.AppendLauncherLog($"8ms budget patch skipped: {ex.Message}");
            }

            try
            {
                var monType = smapiAssembly.GetType("StardewModdingAPI.Framework.Monitor");
                var logMethod = monType?.GetMethods(BindingFlags.Instance | BindingFlags.Public)
                    .FirstOrDefault(m => m.Name == "Log" && m.GetParameters().Length == 2 && m.GetParameters()[0].ParameterType == typeof(string));
                if (logMethod != null)
                {
                    harmony.Patch(logMethod, prefix: new HarmonyMethod(typeof(SmapiPerformancePatcher), nameof(PrefixSuppressTaskDoneLog)));
                }
            }
            catch { }
        }

        if (enableAdbThrottle)
        {
            try
            {
                var loggerType = smapiAssembly.GetType("StardewModdingAPI.Mobile.AndroidLogger");
                var logObj = loggerType?.GetMethod("Log", BindingFlags.Static | BindingFlags.Public | BindingFlags.NonPublic, null, new[] { typeof(object) }, null);
                if (logObj != null)
                {
                    harmony.Patch(logObj, prefix: new HarmonyMethod(typeof(SmapiPerformancePatcher), nameof(PrefixThrottleAdbLog)));
                    PathsConfig.AppendLauncherLog("Applied 24/s ADB logcat throttle");
                }
            }
            catch (Exception ex)
            {
                PathsConfig.AppendLauncherLog($"ADB throttle patch skipped: {ex.Message}");
            }
        }
    }

    private static IEnumerable<CodeInstruction> TranspileTaskBudget(IEnumerable<CodeInstruction> instructions)
    {
        foreach (var ins in instructions)
        {
            if (ins.opcode == OpCodes.Ldc_R8 && ins.operand is double val && Math.Abs(val - 32.0) < 0.001)
            {
                yield return new CodeInstruction(OpCodes.Ldc_R8, TargetBudgetMs);
            }
            else
            {
                yield return ins;
            }
        }
    }

    private static bool PrefixSuppressTaskDoneLog(string message)
    {
        if (!string.IsNullOrEmpty(message) && message.StartsWith("Done taskOnMainThread:", StringComparison.Ordinal))
            return false;
        return true;
    }

    private static bool PrefixThrottleAdbLog(object? msg)
    {
        long now = Environment.TickCount64;
        if (now - _adbCheckMs > 10000)
        {
            _adbCheckMs = now;
            try
            {
                _adbEnabledCached = Settings.Global.GetInt(Application.Context.ContentResolver, Settings.Global.AdbEnabled, 0) == 1;
            }
            catch
            {
                _adbEnabledCached = false;
            }
        }

        if (!_adbEnabledCached) return true;

        string text = msg?.ToString() ?? string.Empty;
        if (text.Contains("ERROR", StringComparison.OrdinalIgnoreCase) ||
            text.Contains("WARN", StringComparison.OrdinalIgnoreCase) ||
            text.Contains("CRITICAL", StringComparison.OrdinalIgnoreCase) ||
            text.Contains("EXCEPTION", StringComparison.OrdinalIgnoreCase) ||
            text.Contains("FAILED", StringComparison.OrdinalIgnoreCase))
        {
            return true;
        }

        if (now - _windowStartMs >= 1000)
        {
            _windowStartMs = now;
            _windowCount = 0;
        }
        return Interlocked.Increment(ref _windowCount) <= 24;
    }
}
