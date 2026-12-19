using System.Globalization;
using ReSDW.Launcher.Services;

namespace ReSDW.Launcher.Localization;

public enum HostLanguage { ZhHans, ZhHant, En }

public static class HostLocale
{
    private static readonly object Gate = new();
    private static string? _cachedSetting;
    private static HostLanguage? _testOverride;

    public static HostLanguage Current
    {
        get
        {
            lock (Gate)
            {
                if (_testOverride.HasValue) return _testOverride.Value;
                _cachedSetting ??= LauncherSettings.Load().Language;
                return ResolveLanguage(_cachedSetting);
            }
        }
    }

    public static void RefreshFromSettings(LauncherSettings? settings = null)
    {
        lock (Gate)
            _cachedSetting = (settings ?? LauncherSettings.Load()).Language;
    }

    internal static void SetOverrideForTests(HostLanguage? language)
    {
        lock (Gate)
            _testOverride = language;
    }

    public static string Code(HostLanguage language) => language switch
    {
        HostLanguage.ZhHans => "zh_Hans",
        HostLanguage.ZhHant => "zh_Hant",
        _ => "en"
    };

    public static HostLanguage ResolveLanguage(string? setting, string? cultureName = null)
    {
        switch (setting)
        {
            case "zh_Hans": return HostLanguage.ZhHans;
            case "zh_Hant": return HostLanguage.ZhHant;
            case "en": return HostLanguage.En;
        }

#if ANDROID
        cultureName ??= Java.Util.Locale.Default?.ToLanguageTag();
#endif
        cultureName ??= CultureInfo.CurrentUICulture.Name;
        var parts = cultureName.ToLowerInvariant().Split('-', '_');
        if (parts[0] != "zh") return HostLanguage.En;
        // Stop at extensions so a region in e.g. a Unicode preference isn't the system region.
        foreach (string part in parts.Skip(1))
        {
            if (part.Length == 1) break;
            if (part == "hans") return HostLanguage.ZhHans;
            if (part is "hant" or "tw" or "hk" or "mo") return HostLanguage.ZhHant;
        }
        return HostLanguage.ZhHans;
    }
}
