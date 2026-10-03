using Android.Content;
using Android.Content.Res;
using Android.OS;
using AndroidX.Core.Content;

namespace ReSDW.Launcher.UI;

/// <summary>
/// Extracts Android 12+ (API 31+) Material You (Monet) system tonal palette into
/// complete Material Design 3 Light and Dark color role dictionaries for CSS variable injection.
/// Matches androidx.compose.material3.dynamicLightColorScheme / dynamicDarkColorScheme mappings.
/// </summary>
public static class DynamicColorExtractor
{
    public static bool IsDynamicColorSupported => Build.VERSION.SdkInt >= BuildVersionCodes.S;

    public static bool IsSystemDarkMode(Context context)
    {
        var uiMode = context.Resources?.Configuration?.UiMode ?? UiMode.NightUndefined;
        return (uiMode & UiMode.NightMask) == UiMode.NightYes;
    }

    public static object GetSystemThemePayload(Context context)
    {
        bool systemDark = IsSystemDarkMode(context);
        if (!IsDynamicColorSupported)
        {
            return new
            {
                supported = false,
                systemDark,
                light = (Dictionary<string, string>?)null,
                dark = (Dictionary<string, string>?)null
            };
        }

        try
        {
            var light = BuildDynamicLight(context);
            var dark = BuildDynamicDark(context);
            return new
            {
                supported = true,
                systemDark,
                light,
                dark
            };
        }
        catch
        {
            return new
            {
                supported = false,
                systemDark,
                light = (Dictionary<string, string>?)null,
                dark = (Dictionary<string, string>?)null
            };
        }
    }

    private static string Hex(Context ctx, int resId)
    {
        int argb = ContextCompat.GetColor(ctx, resId);
        return $"#{(argb & 0x00FFFFFF):X6}";
    }

    private static string MixHex(Context ctx, int resIdA, int resIdB, float weightB)
    {
        int a = ContextCompat.GetColor(ctx, resIdA);
        int b = ContextCompat.GetColor(ctx, resIdB);
        float wa = 1f - weightB;
        int r = Math.Clamp((int)Math.Round(((a >> 16) & 0xFF) * wa + ((b >> 16) & 0xFF) * weightB), 0, 255);
        int g = Math.Clamp((int)Math.Round(((a >> 8) & 0xFF) * wa + ((b >> 8) & 0xFF) * weightB), 0, 255);
        int bl = Math.Clamp((int)Math.Round((a & 0xFF) * wa + (b & 0xFF) * weightB), 0, 255);
        return $"#{r:X2}{g:X2}{bl:X2}";
    }

    private static Dictionary<string, string> BuildDynamicLight(Context c)
    {
        // Standard MD3 Light mapping from Android 12+ system_accent1..3 & system_neutral1..2
        return new Dictionary<string, string>
        {
            ["primary"] = Hex(c, Android.Resource.Color.SystemAccent1600),
            ["onPrimary"] = Hex(c, Android.Resource.Color.SystemAccent10),
            ["primaryContainer"] = Hex(c, Android.Resource.Color.SystemAccent1100),
            ["onPrimaryContainer"] = Hex(c, Android.Resource.Color.SystemAccent1900),

            ["secondary"] = Hex(c, Android.Resource.Color.SystemAccent2600),
            ["onSecondary"] = Hex(c, Android.Resource.Color.SystemAccent20),
            ["secondaryContainer"] = Hex(c, Android.Resource.Color.SystemAccent2100),
            ["onSecondaryContainer"] = Hex(c, Android.Resource.Color.SystemAccent2900),

            ["tertiary"] = Hex(c, Android.Resource.Color.SystemAccent3600),
            ["onTertiary"] = Hex(c, Android.Resource.Color.SystemAccent30),
            ["tertiaryContainer"] = Hex(c, Android.Resource.Color.SystemAccent3100),
            ["onTertiaryContainer"] = Hex(c, Android.Resource.Color.SystemAccent3900),

            ["error"] = "#BA1A1A",
            ["onError"] = "#FFFFFF",
            ["errorContainer"] = "#FFDAD6",
            ["onErrorContainer"] = "#410002",

            ["background"] = Hex(c, Android.Resource.Color.SystemNeutral110),
            ["onBackground"] = Hex(c, Android.Resource.Color.SystemNeutral1900),
            ["surface"] = Hex(c, Android.Resource.Color.SystemNeutral110),
            ["onSurface"] = Hex(c, Android.Resource.Color.SystemNeutral1900),
            ["surfaceVariant"] = Hex(c, Android.Resource.Color.SystemNeutral2100),
            ["onSurfaceVariant"] = Hex(c, Android.Resource.Color.SystemNeutral2700),
            ["outline"] = Hex(c, Android.Resource.Color.SystemNeutral2500),
            ["outlineVariant"] = Hex(c, Android.Resource.Color.SystemNeutral2200),

            ["surfaceContainerLowest"] = Hex(c, Android.Resource.Color.SystemNeutral10),
            ["surfaceContainerLow"] = MixHex(c, Android.Resource.Color.SystemNeutral110, Android.Resource.Color.SystemNeutral150, 0.45f),
            ["surfaceContainer"] = Hex(c, Android.Resource.Color.SystemNeutral150),
            ["surfaceContainerHigh"] = MixHex(c, Android.Resource.Color.SystemNeutral150, Android.Resource.Color.SystemNeutral1100, 0.55f),
            ["surfaceContainerHighest"] = Hex(c, Android.Resource.Color.SystemNeutral1100),
        };
    }

    private static Dictionary<string, string> BuildDynamicDark(Context c)
    {
        // Standard MD3 Dark mapping from Android 12+ system_accent1..3 & system_neutral1..2
        return new Dictionary<string, string>
        {
            ["primary"] = Hex(c, Android.Resource.Color.SystemAccent1200),
            ["onPrimary"] = Hex(c, Android.Resource.Color.SystemAccent1800),
            ["primaryContainer"] = Hex(c, Android.Resource.Color.SystemAccent1700),
            ["onPrimaryContainer"] = Hex(c, Android.Resource.Color.SystemAccent1100),

            ["secondary"] = Hex(c, Android.Resource.Color.SystemAccent2200),
            ["onSecondary"] = Hex(c, Android.Resource.Color.SystemAccent2800),
            ["secondaryContainer"] = Hex(c, Android.Resource.Color.SystemAccent2700),
            ["onSecondaryContainer"] = Hex(c, Android.Resource.Color.SystemAccent2100),

            ["tertiary"] = Hex(c, Android.Resource.Color.SystemAccent3200),
            ["onTertiary"] = Hex(c, Android.Resource.Color.SystemAccent3800),
            ["tertiaryContainer"] = Hex(c, Android.Resource.Color.SystemAccent3700),
            ["onTertiaryContainer"] = Hex(c, Android.Resource.Color.SystemAccent3100),

            ["error"] = "#FFB4AB",
            ["onError"] = "#690005",
            ["errorContainer"] = "#93000A",
            ["onErrorContainer"] = "#FFDAD6",

            ["background"] = MixHex(c, Android.Resource.Color.SystemNeutral1900, Android.Resource.Color.SystemNeutral11000, 0.55f),
            ["onBackground"] = Hex(c, Android.Resource.Color.SystemNeutral1100),
            ["surface"] = MixHex(c, Android.Resource.Color.SystemNeutral1900, Android.Resource.Color.SystemNeutral11000, 0.55f),
            ["onSurface"] = Hex(c, Android.Resource.Color.SystemNeutral1100),
            ["surfaceVariant"] = Hex(c, Android.Resource.Color.SystemNeutral2700),
            ["onSurfaceVariant"] = Hex(c, Android.Resource.Color.SystemNeutral2200),
            ["outline"] = Hex(c, Android.Resource.Color.SystemNeutral2400),
            ["outlineVariant"] = Hex(c, Android.Resource.Color.SystemNeutral2700),

            ["surfaceContainerLowest"] = Hex(c, Android.Resource.Color.SystemNeutral11000),
            ["surfaceContainerLow"] = Hex(c, Android.Resource.Color.SystemNeutral1900),
            ["surfaceContainer"] = MixHex(c, Android.Resource.Color.SystemNeutral1900, Android.Resource.Color.SystemNeutral1800, 0.28f),
            ["surfaceContainerHigh"] = MixHex(c, Android.Resource.Color.SystemNeutral1900, Android.Resource.Color.SystemNeutral1800, 0.65f),
            ["surfaceContainerHighest"] = Hex(c, Android.Resource.Color.SystemNeutral1800),
        };
    }
}
