using Newtonsoft.Json;
using ReSDW.Launcher.Core;

namespace ReSDW.Launcher.Services;

public sealed class LauncherSettings
{
    private string _language = "system";

    [JsonProperty("language")]
    public string Language
    {
        get => _language;
        set => _language = value is "zh_Hans" or "zh_Hant" or "en" ? value : "system";
    }

    [JsonProperty("theme")]
    public string Theme { get; set; } = "bay"; // bay | lava | md3

    [JsonProperty("darkMode")]
    public string DarkMode { get; set; } = "system"; // system | light | dark

    [JsonProperty("navStyle")]
    public string NavStyle { get; set; } = "classic";

    [JsonProperty("enable8msBudgetPatch")]
    public bool Enable8msBudgetPatch { get; set; } = true;

    [JsonProperty("enableAdbLogThrottle")]
    public bool EnableAdbLogThrottle { get; set; } = true;

    [JsonProperty("enableMemoryOverlay")]
    public bool EnableMemoryOverlay { get; set; } = false;

    [JsonProperty("enableGameThreadOrientation")]
    public bool EnableGameThreadOrientation { get; set; } = true;

    [JsonProperty("enableLaunchPreflight")]
    public bool EnableLaunchPreflight { get; set; } = true;

    [JsonProperty("downloadMirror")]
    public string DownloadMirror { get; set; } = "auto"; // auto | cnb | r2 | github

    [JsonProperty("onboardingCompleted")]
    public bool OnboardingCompleted { get; set; } = false;

    [JsonProperty("ignoredLauncherVersionCode")]
    public int IgnoredLauncherVersionCode { get; set; } = 0;

    [JsonProperty("enableRemoteCoop")]
    public bool EnableRemoteCoop { get; set; } = false;

    public static LauncherSettings Load()
    {
        try
        {
            if (File.Exists(PathsConfig.SettingsPath))
            {
                var loaded = JsonConvert.DeserializeObject<LauncherSettings>(File.ReadAllText(PathsConfig.SettingsPath));
                if (loaded != null) return loaded;
            }
        }
        catch
        {
            // Return defaults if corrupt
        }
        return new LauncherSettings();
    }

    public void Save()
    {
        AtomicFile.WriteAllText(PathsConfig.SettingsPath, JsonConvert.SerializeObject(this, Formatting.Indented));
    }
}
