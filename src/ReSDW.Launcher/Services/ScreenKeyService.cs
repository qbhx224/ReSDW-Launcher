using System.IO.Compression;
using System.Text;
using System.Text.RegularExpressions;
using Newtonsoft.Json;
using Newtonsoft.Json.Linq;
using ReSDW.Launcher.Core;
using ReSDW.Launcher.Localization;

namespace ReSDW.Launcher.Services;

/// <summary>
/// Dedicated first-party service for ScreenKeyOverlay plugin configuration, presets,
/// SDWKEY1 share codes, and installed Mod hotkey discovery (GMCM cache + config.json scan).
/// Decoupled from generic schema-driven PluginConfigService.
/// </summary>
public static class ScreenKeyService
{
    private const string DefaultSharePrefix = "SDWKEY1:";
    private const int MaxPresetIdLength = 48;
    private const string DefaultProfilePresetId = "profile-default";
    private static readonly HashSet<string> ObsoletePresetIds = new(StringComparer.OrdinalIgnoreCase)
    {
        "default-smart", "pc-utility", "profile-vanilla"
    };
    private static readonly object PresetLock = new();

    private static readonly HashSet<string> ValidKeyboardSButtons = new(StringComparer.OrdinalIgnoreCase)
    {
        "A", "B", "C", "D", "E", "F", "G", "H", "I", "J", "K", "L", "M",
        "N", "O", "P", "Q", "R", "S", "T", "U", "V", "W", "X", "Y", "Z",
        "D0", "D1", "D2", "D3", "D4", "D5", "D6", "D7", "D8", "D9",
        "NumPad0", "NumPad1", "NumPad2", "NumPad3", "NumPad4",
        "NumPad5", "NumPad6", "NumPad7", "NumPad8", "NumPad9",
        "F1", "F2", "F3", "F4", "F5", "F6", "F7", "F8", "F9", "F10", "F11", "F12",
        "F13", "F14", "F15", "F16", "F17", "F18", "F19", "F20", "F21", "F22", "F23", "F24",
        "Tab", "Space", "Enter", "Escape", "Back", "Insert", "Delete",
        "Home", "End", "PageUp", "PageDown", "Up", "Down", "Left", "Right",
        "LeftShift", "RightShift", "LeftControl", "RightControl", "LeftAlt", "RightAlt",
        "LeftWindows", "RightWindows", "CapsLock", "NumLock", "Scroll", "Pause", "PrintScreen",
        "Add", "Subtract", "Multiply", "Divide", "Decimal", "Separator",
        "OemTilde", "OemMinus", "OemPlus", "OemOpenBrackets", "OemCloseBrackets",
        "OemPipe", "OemSemicolon", "OemQuotes", "OemComma", "OemPeriod",
        "OemQuestion", "OemBackslash", "Oem8", "OemClear", "Apps",
        "VolumeUp", "VolumeDown", "VolumeMute",
        "SMAPI_COMMAND"
    };

    private static readonly HashSet<string> ValidControllerSButtons = new(StringComparer.OrdinalIgnoreCase)
    {
        "ControllerA", "ControllerB", "ControllerX", "ControllerY",
        "ControllerBack", "ControllerStart", "BigButton",
        "DPadUp", "DPadDown", "DPadLeft", "DPadRight",
        "LeftShoulder", "RightShoulder", "LeftTrigger", "RightTrigger",
        "LeftStick", "RightStick",
        "LeftThumbstickUp", "LeftThumbstickDown", "LeftThumbstickLeft", "LeftThumbstickRight",
        "RightThumbstickUp", "RightThumbstickDown", "RightThumbstickLeft", "RightThumbstickRight"
    };

    private static readonly string[] HotkeyContainerNames =
    {
        "Controls", "Keybinds", "KeyBindings", "Hotkeys", "Keys", "Buttons", "Shortcuts"
    };

    private static readonly string[] HotkeyFieldKeywords =
    {
        "Key", "Hotkey", "Keybind", "Shortcut", "Button", "Binding"
    };

    private static readonly string[] NonHotkeyFieldSuffixes =
    {
        "Style", "Theme", "Color", "Text", "Path", "Tooltip", "Sound", "Icon",
        "Opacity", "Scale", "Size", "Width", "Height", "Radius", "Delay", "Interval",
        "Enabled", "Visible", "Format", "Mode", "Position", "Alignment", "Margin", "Padding", "Label", "Title"
    };

    private static readonly string[] HotkeyColorPalette =
    {
        "#335C81", "#4F6D7A", "#2E6F5E", "#5B5EA6", "#7A4932", "#8B3A62", "#4A586E", "#3B607A"
    };

    public static string ScreenKeyDir => ModFixService.FindPluginDirectory("ScreenKeyOverlay")
        ?? Path.Combine(PathsConfig.ModFixesDir, "ScreenKeyOverlay");
    public static string ScreenKeyConfigPath => Path.Combine(ScreenKeyDir, "config.json");
    public static string ScreenKeyPresetsDir => Path.Combine(ScreenKeyDir, "presets");
    public static string ScreenKeyDiscoveredPath => Path.Combine(ScreenKeyDir, "discovered-hotkeys.json");

    private static string RequireScreenKeyDir() =>
        ModFixService.FindPluginDirectory("ScreenKeyOverlay")
        ?? throw new FileNotFoundException(HostStrings.Get("keys.missing"));

    private sealed class ScreenKeyPluginMeta
    {
        public string ShareCodePrefix { get; init; } = DefaultSharePrefix;
        public HashSet<string> ProtectedPresetIds { get; init; } = new(StringComparer.OrdinalIgnoreCase);
        public string DefaultPresetId { get; init; } = DefaultProfilePresetId;
        public JObject DefaultConfig { get; init; } = new();
        public double OpacityMin { get; init; } = 0.25;
        public double OpacityMax { get; init; } = 1.0;
        public double ScaleMin { get; init; } = 0.6;
        public double ScaleMax { get; init; } = 1.6;
        public int ButtonSizeMin { get; init; } = 44;
        public int ButtonSizeMax { get; init; } = 140;
    }

    private static ScreenKeyPluginMeta LoadScreenKeyMeta(string pluginDir)
    {
        JObject? info = PluginConfigService.TryParseJsonFile(Path.Combine(pluginDir, "info.json"));
        string prefix = info?["shareCodePrefix"]?.ToString()?.Trim() ?? "";
        if (string.IsNullOrEmpty(prefix)) prefix = DefaultSharePrefix;

        var protectedIds = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
        if (info?["protectedPresetIds"] is JArray pArr)
        {
            foreach (var tok in pArr)
            {
                string id = tok.ToString().Trim();
                if (!string.IsNullOrEmpty(id)) protectedIds.Add(id);
            }
        }
        else
        {
            protectedIds.Add(DefaultProfilePresetId);
        }

        JObject defaultCfg = info?["defaultConfig"] is JObject dc
            ? (JObject)dc.DeepClone()
            : new JObject
            {
                ["SchemaVersion"] = 1,
                ["Enabled"] = true,
                ["ActivePresetId"] = protectedIds.FirstOrDefault() ?? DefaultProfilePresetId,
                ["Opacity"] = 0.78,
                ["GlobalScale"] = 1.0,
                ["StartCollapsed"] = true,
                ["AutoCollapseAfterPress"] = true,
                ["HideInCutscenes"] = true,
                ["HideOnTitleScreen"] = true,
                ["HideInGameMenu"] = true,
                ["AllowInGameDrag"] = true,
                ["ButtonShape"] = "rounded",
                ["TogglePillXRatio"] = 0.11,
                ["TogglePillYRatio"] = 0.14,
                ["CustomButtons"] = new JArray()
            };
        defaultCfg["StartCollapsed"] ??= true;
        defaultCfg["AutoCollapseAfterPress"] ??= true;

        var c = info?["constraints"] as JObject;
        double opMin = c?["opacityMin"]?.Value<double>() ?? 0.25;
        double opMax = c?["opacityMax"]?.Value<double>() ?? 1.0;
        double scMin = c?["scaleMin"]?.Value<double>() ?? 0.6;
        double scMax = c?["scaleMax"]?.Value<double>() ?? 1.6;
        int szMin = c?["buttonSizeMin"]?.Value<int>() ?? 44;
        int szMax = c?["buttonSizeMax"]?.Value<int>() ?? 140;

        string defaultPresetId = defaultCfg["ActivePresetId"]?.ToString()?.Trim() ?? "";
        if (string.IsNullOrEmpty(defaultPresetId) || ObsoletePresetIds.Contains(defaultPresetId))
            defaultPresetId = protectedIds.FirstOrDefault(id => !ObsoletePresetIds.Contains(id)) ?? DefaultProfilePresetId;

        return new ScreenKeyPluginMeta
        {
            ShareCodePrefix = prefix,
            ProtectedPresetIds = protectedIds,
            DefaultPresetId = defaultPresetId,
            DefaultConfig = defaultCfg,
            OpacityMin = opMin,
            OpacityMax = opMax,
            ScaleMin = scMin,
            ScaleMax = scMax,
            ButtonSizeMin = szMin,
            ButtonSizeMax = szMax
        };
    }

    public static object GetState()
    {
        string pluginDir = RequireScreenKeyDir();
        var meta = LoadScreenKeyMeta(pluginDir);
        JObject config;
        List<JObject> presets;
        lock (PresetLock)
        {
            config = LoadOrCreateConfig(pluginDir, meta);
            presets = LoadAllPresets(pluginDir, meta);
        }
        LocalizePresetsForDisplay(presets);
        var discovered = DiscoverInstalledModHotkeys();
        return new
        {
            config,
            presets,
            discoveredModHotkeys = discovered,
            shareCodePrefix = meta.ShareCodePrefix,
            protectedPresetIds = meta.ProtectedPresetIds.ToList(),
            constraints = new
            {
                opacityMin = meta.OpacityMin,
                opacityMax = meta.OpacityMax,
                scaleMin = meta.ScaleMin,
                scaleMax = meta.ScaleMax,
                buttonSizeMin = meta.ButtonSizeMin,
                buttonSizeMax = meta.ButtonSizeMax
            }
        };
    }

    public static JObject SaveConfig(JObject input)
    {
        lock (PresetLock)
        {
            string pluginDir = RequireScreenKeyDir();
            return SaveConfig(pluginDir, LoadScreenKeyMeta(pluginDir), input);
        }
    }

    private static JObject SaveConfig(string pluginDir, ScreenKeyPluginMeta meta, JObject input)
    {
        JObject cfg = (JObject)meta.DefaultConfig.DeepClone();
        foreach (var prop in input.Properties())
            cfg[prop.Name] = prop.Value.DeepClone();

        cfg["SchemaVersion"] = 1;
        cfg["Opacity"] = Math.Round(Math.Clamp(cfg["Opacity"]?.Value<double>() ?? 0.78, meta.OpacityMin, meta.OpacityMax), 2);
        cfg["GlobalScale"] = Math.Round(Math.Clamp(cfg["GlobalScale"]?.Value<double>() ?? 1.0, meta.ScaleMin, meta.ScaleMax), 2);
        cfg["TogglePillXRatio"] = Math.Round(Math.Clamp(cfg["TogglePillXRatio"]?.Value<double>() ?? 0.11, 0.01, 0.95), 4);
        cfg["TogglePillYRatio"] = Math.Round(Math.Clamp(cfg["TogglePillYRatio"]?.Value<double>() ?? 0.14, 0.01, 0.95), 4);
        string shape = cfg["ButtonShape"]?.ToString() ?? "rounded";
        cfg["ButtonShape"] = shape.Equals("circle", StringComparison.OrdinalIgnoreCase) ? "circle" : "rounded";
        if (cfg["AutoCollapseAfterPress"]?.Type != JTokenType.Boolean) cfg["AutoCollapseAfterPress"] = true;
        if (cfg["CustomButtons"] is not JArray) cfg["CustomButtons"] = new JArray();

        WriteConfig(pluginDir, cfg);
        return cfg;
    }

    public static JObject SavePreset(JObject preset)
    {
        lock (PresetLock)
        {
            string pluginDir = RequireScreenKeyDir();
            return SavePreset(pluginDir, LoadScreenKeyMeta(pluginDir), preset);
        }
    }

    private static JObject SavePreset(string pluginDir, ScreenKeyPluginMeta meta, JObject preset)
    {
        var clean = (JObject)preset.DeepClone();
        clean.Remove("canDelete");

        string rawId = clean["Id"]?.ToString() ?? string.Empty;
        string safeId = SanitizePresetId(rawId);
        if (string.IsNullOrEmpty(safeId))
            safeId = $"preset-{DateTime.Now:yyyyMMddHHmmss}";

        clean["SchemaVersion"] = 1;
        clean["Id"] = safeId;
        clean["StarterButtonsSeeded"] = true;
        if (string.IsNullOrWhiteSpace(clean["Name"]?.ToString()))
            clean["Name"] = safeId;
        if (clean["Buttons"] is not JArray buttons)
        {
            buttons = new JArray();
            clean["Buttons"] = buttons;
        }

        foreach (var item in buttons.OfType<JObject>())
        {
            item["XRatio"] = Math.Round(Math.Clamp(item["XRatio"]?.Value<double>() ?? 0.12, 0.01, 0.95), 4);
            item["YRatio"] = Math.Round(Math.Clamp(item["YRatio"]?.Value<double>() ?? 0.28, 0.01, 0.95), 4);
            item["SizePx"] = Math.Clamp(item["SizePx"]?.Value<int>() ?? 64, meta.ButtonSizeMin, meta.ButtonSizeMax);
            if (item["Keys"] is not JArray || !((JArray)item["Keys"]!).Any())
                item["Keys"] = new JArray("P");
            string mode = item["Mode"]?.ToString() ?? "Tap";
            if (mode != "Tap" && mode != "Hold" && mode != "Toggle")
                item["Mode"] = "Tap";
        }

        string presetsDir = Path.Combine(pluginDir, "presets");
        Directory.CreateDirectory(presetsDir);
        string path = PathsConfig.ResolveSafeChild(presetsDir, safeId + ".json");
        AtomicFile.WriteAllText(path, clean.ToString(Formatting.Indented));
        clean["canDelete"] = !meta.ProtectedPresetIds.Contains(safeId);
        return clean;
    }

    public static JObject CreatePreset(string name, string? copyFromPresetId)
    {
        string pluginDir = RequireScreenKeyDir();
        var meta = LoadScreenKeyMeta(pluginDir);
        string cleanName = (name ?? string.Empty).Trim();
        if (string.IsNullOrEmpty(cleanName))
            throw new ArgumentException(HostStrings.Get("keys.name"));

        JArray buttons = CreateStarterButtons();
        if (!string.IsNullOrWhiteSpace(copyFromPresetId))
        {
            string sourcePath = PathsConfig.ResolveSafeChild(Path.Combine(pluginDir, "presets"), SanitizePresetId(copyFromPresetId) + ".json");
            var src = PluginConfigService.TryParseJsonFile(sourcePath);
            if (src?["Buttons"] is JArray srcBtns)
                buttons = (JArray)srcBtns.DeepClone();
        }

        string newId = $"custom-{DateTimeOffset.UtcNow.ToUnixTimeMilliseconds() % 1000000}";
        var preset = new JObject
        {
            ["SchemaVersion"] = 1,
            ["Id"] = newId,
            ["Name"] = cleanName,
            ["Author"] = HostStrings.Get("keys.author"),
            ["Description"] = HostStrings.Get("keys.description"),
            ["TargetMods"] = new JArray(),
            ["Buttons"] = buttons
        };

        lock (PresetLock)
        {
            var saved = SavePreset(pluginDir, meta, preset);
            var cfg = LoadOrCreateConfig(pluginDir, meta);
            cfg["ActivePresetId"] = saved["Id"];
            SaveConfig(pluginDir, meta, cfg);
            return saved;
        }
    }

    internal static JObject? ReadProfilePreset(string? presetId) =>
        WithInstalledScreenKey<JObject?>(null, dir =>
            FindPresetPath(dir, presetId) is { } path && new FileInfo(path).Length <= 2 * 1024 * 1024
                ? PluginConfigService.TryParseJsonFile(path) : null);

    internal static JObject? DecodeProfilePreset(string code) =>
        ModFixService.FindPluginDirectory("ScreenKeyOverlay") is { } dir
            ? DecodePresetShareCode(code, LoadScreenKeyMeta(dir).ShareCodePrefix) : null;

    public static JObject ImportShareCode(string shareCode)
    {
        string pluginDir = RequireScreenKeyDir();
        var meta = LoadScreenKeyMeta(pluginDir);
        var imported = DecodePresetShareCode(shareCode, meta.ShareCodePrefix);

        lock (PresetLock)
        {
            string origId = SanitizePresetId(imported["Id"]?.ToString() ?? "imported");
            if (string.IsNullOrEmpty(origId)) origId = "imported";
            string presetsDir = Path.Combine(pluginDir, "presets");
            bool exists = File.Exists(Path.Combine(presetsDir, origId + ".json"));
            if (meta.ProtectedPresetIds.Contains(origId) || exists)
            {
                imported["Id"] = $"{origId}-{DateTimeOffset.UtcNow.ToUnixTimeMilliseconds() % 10000}";
            }

            var saved = SavePreset(pluginDir, meta, imported);
            var cfg = LoadOrCreateConfig(pluginDir, meta);
            cfg["ActivePresetId"] = saved["Id"];
            SaveConfig(pluginDir, meta, cfg);
            return saved;
        }
    }

    public static void DeletePreset(string presetId)
    {
        lock (PresetLock)
        {
            string pluginDir = RequireScreenKeyDir();
            var meta = LoadScreenKeyMeta(pluginDir);
            string safeId = SanitizePresetId(presetId);
            if (string.IsNullOrEmpty(safeId) || meta.ProtectedPresetIds.Contains(safeId))
                throw new InvalidOperationException(HostStrings.Get("keys.protected"));

            DeletePreset(pluginDir, meta, safeId, FindPresetPath(pluginDir, safeId));
        }
    }

    private static void DeletePreset(string pluginDir, ScreenKeyPluginMeta meta, string safeId, string? path)
    {
        if (path is not null) File.Delete(path);
        var cfg = LoadOrCreateConfig(pluginDir, meta);
        if (string.Equals(cfg["ActivePresetId"]?.ToString(), safeId, StringComparison.OrdinalIgnoreCase))
        {
            var remaining = LoadAllPresets(pluginDir, meta);
            cfg["ActivePresetId"] = remaining.FirstOrDefault(p =>
                string.Equals(p["Id"]?.ToString(), DefaultProfilePresetId, StringComparison.OrdinalIgnoreCase))?["Id"]?.ToString()
                ?? remaining.FirstOrDefault()?["Id"]?.ToString() ?? meta.DefaultPresetId;
            WriteConfig(pluginDir, cfg);
        }
    }

    public static string? EnsureEmptyPresetForModProfile(string profileId, string profileName, string? existingPresetId) =>
        WithInstalledScreenKey<string?>(null, pluginDir =>
        {
            if (string.Equals(profileId, ModProfileService.VanillaId, StringComparison.OrdinalIgnoreCase))
            {
                if (!string.IsNullOrWhiteSpace(existingPresetId))
                    DeletePresetIfExists(existingPresetId);
                DeletePresetIfExists("profile-vanilla");
                return null;
            }

            if (FindPresetPath(pluginDir, existingPresetId) is not null)
                return existingPresetId;

            var meta = LoadScreenKeyMeta(pluginDir);
            string baseId = SanitizePresetId($"profile-{profileId}");
            string id = baseId;
            for (int suffix = 2; meta.ProtectedPresetIds.Contains(id) || FindPresetPath(pluginDir, id) is not null; suffix++)
            {
                string tag = $"-{suffix}";
                id = baseId[..Math.Min(baseId.Length, MaxPresetIdLength - tag.Length)] + tag;
            }

            SavePreset(pluginDir, meta, new JObject
            {
                ["Id"] = id,
                ["Name"] = profileName,
                ["Description"] = ProfilePresetDescription(profileName),
                ["Buttons"] = CreateStarterButtons()
            });
            return id;
        });

    private static JArray CreateStarterButtons() => new(
        new JObject
        {
            ["Id"] = "builtin-emote",
            ["Label"] = HostStrings.Get("keys.emote"),
            ["Keys"] = new JArray("Y"),
            ["Mode"] = "Tap",
            ["OnlyWhenModLoaded"] = false,
            ["XRatio"] = 0.11,
            ["YRatio"] = 0.27,
            ["SizePx"] = 64,
            ["ColorHex"] = "#3D6B5E",
            ["Enabled"] = true
        },
        new JObject
        {
            ["Id"] = "builtin-smapi-cmd",
            ["Label"] = HostStrings.Get("keys.command"),
            ["Keys"] = new JArray("SMAPI_COMMAND"),
            ["Mode"] = "Tap",
            ["OnlyWhenModLoaded"] = false,
            ["XRatio"] = 0.20,
            ["YRatio"] = 0.27,
            ["SizePx"] = 64,
            ["ColorHex"] = "#4A586E",
            ["Enabled"] = true
        });

    public static void ActivatePresetIfExists(string? presetId) => ActivatePresetForLaunch(presetId);

    // Activate before the game reads config.json. Restore only our change if startup fails.
    internal static Action? ActivatePresetForLaunch(string? presetId) =>
        WithInstalledScreenKey<Action?>(null, pluginDir =>
        {
            bool isVanillaSuppression = string.Equals(presetId?.Trim(), "profile-vanilla", StringComparison.OrdinalIgnoreCase);
            string id;
            if (isVanillaSuppression)
            {
                id = "profile-vanilla";
            }
            else if (FindPresetPath(pluginDir, presetId) is { } path)
            {
                id = Path.GetFileNameWithoutExtension(path);
            }
            else
            {
                return null;
            }

            var meta = LoadScreenKeyMeta(pluginDir);
            var config = LoadOrCreateConfig(pluginDir, meta);
            JToken? previous = config["ActivePresetId"]?.DeepClone();
            if (string.Equals(previous?.ToString(), id, StringComparison.Ordinal))
                return null;

            config["ActivePresetId"] = id;
            WriteConfig(pluginDir, config);
            return () => WithInstalledScreenKey(false, currentDir =>
            {
                if (!string.Equals(pluginDir, currentDir, StringComparison.Ordinal))
                    return false;
                var current = LoadOrCreateConfig(currentDir, meta);
                if (!string.Equals(current["ActivePresetId"]?.ToString(), id, StringComparison.Ordinal))
                    return false;
                current["ActivePresetId"] = previous;
                WriteConfig(currentDir, current);
                return true;
            });
        });

    public static void RenamePresetIfExists(string? presetId, string newName) =>
        WithInstalledScreenKey(false, pluginDir =>
        {
            if (FindPresetPath(pluginDir, presetId) is not { } path
                || PluginConfigService.TryParseJsonFile(path) is not { } preset)
                return false;

            preset["Name"] = newName;
            preset["Description"] = ProfilePresetDescription(newName);
            AtomicFile.WriteAllText(path, preset.ToString(Formatting.Indented));
            return true;
        });

    public static void DeletePresetIfExists(string? presetId) =>
        WithInstalledScreenKey(false, pluginDir =>
        {
            if (FindPresetPath(pluginDir, presetId) is not { } path)
                return false;

            string id = Path.GetFileNameWithoutExtension(path);
            var meta = LoadScreenKeyMeta(pluginDir);
            if (meta.ProtectedPresetIds.Contains(id))
                return false;

            DeletePreset(pluginDir, meta, id, path);
            return true;
        });

    public static int RemoveButtonsForMods(IEnumerable<string> modIds, bool allPresets) =>
        WithInstalledScreenKey(0, pluginDir =>
        {
            var ids = modIds.Where(id => !string.IsNullOrWhiteSpace(id)).Select(id => id.Trim())
                .ToHashSet(StringComparer.OrdinalIgnoreCase);
            if (ids.Count == 0)
                return 0;

            string presetsDir = Path.Combine(pluginDir, "presets");
            string configPath = Path.Combine(pluginDir, "config.json");
            int removed = RemoveButtonsFromFile(configPath, "CustomButtons", ids);
            if (allPresets)
            {
                if (Directory.Exists(presetsDir))
                {
                    foreach (string path in Directory.EnumerateFiles(presetsDir, "*.json"))
                        removed += RemoveButtonsFromFile(path, "Buttons", ids);
                }
            }
            else
            {
                var config = LoadOrCreateConfig(pluginDir, LoadScreenKeyMeta(pluginDir));
                if (FindPresetPath(pluginDir, config["ActivePresetId"]?.ToString()) is { } path)
                    removed += RemoveButtonsFromFile(path, "Buttons", ids);
            }
            return removed;
        });

    private static int RemoveButtonsFromFile(string path, string property, HashSet<string> ids)
    {
        if (PluginConfigService.TryParseJsonFile(path) is not { } document
            || document.GetValue(property, StringComparison.OrdinalIgnoreCase) is not JArray buttons)
            return 0;

        var matches = buttons.OfType<JObject>().Where(button =>
            button.GetValue("ModId", StringComparison.OrdinalIgnoreCase)?.ToString().Trim() is { } id && ids.Contains(id)).ToArray();
        if (matches.Length == 0)
            return 0;

        try
        {
            foreach (JObject button in matches)
                button.Remove();
            AtomicFile.WriteAllText(path, document.ToString(Formatting.Indented));
            return matches.Length;
        }
        catch (Exception ex)
        {
            PathsConfig.AppendLauncherLog($"Screen key cleanup failed for {Path.GetFileName(path)}: {ex.Message}");
            return 0;
        }
    }

    private static string ProfilePresetDescription(string profileName) => HostStrings.Format("keys.linked", profileName);

    internal static void LocalizePresetsForDisplay(List<JObject> presets)
    {
        var allLanguages = Enum.GetValues<HostLanguage>();
        string currentDefaultName = HostStrings.Get("profile.default");
        var defaultProfileNames = allLanguages
            .Select(lang => HostStrings.Get(lang, "profile.default"))
            .Concat(["默认方案", "預設方案", "Default", "Default Profile"])
            .ToHashSet(StringComparer.Ordinal);
        var legacyCommandLabels = allLanguages
            .Select(lang => HostStrings.Get(lang, "keys.command"))
            .Concat(["命令", "指令", "SMAPI 命令", "SMAPI 指令", "CMD"])
            .ToHashSet(StringComparer.OrdinalIgnoreCase);
        var legacyEmoteLabels = allLanguages
            .Select(lang => HostStrings.Get(lang, "keys.emote"))
            .ToHashSet(StringComparer.OrdinalIgnoreCase);

        foreach (var preset in presets)
        {
            string presetId = preset["Id"]?.ToString()?.Trim() ?? string.Empty;
            string storedName = preset["Name"]?.ToString() ?? string.Empty;
            string storedDesc = preset["Description"]?.ToString() ?? string.Empty;
            string storedAuthor = preset["Author"]?.ToString() ?? string.Empty;

            bool isDefaultProfilePreset =
                string.Equals(presetId, DefaultProfilePresetId, StringComparison.OrdinalIgnoreCase)
                || defaultProfileNames.Contains(storedName);
            if (isDefaultProfilePreset)
                preset["Name"] = currentDefaultName;

            string displayName = preset["Name"]?.ToString() ?? storedName;

            if (allLanguages.Any(lang => storedDesc == HostStrings.Get(lang, "keys.defaultDescription"))
                || storedDesc.StartsWith("Includes Emote and SMAPI Command.", StringComparison.Ordinal))
            {
                preset["Description"] = HostStrings.Get("keys.defaultDescription");
            }
            else if (allLanguages.Any(lang => storedDesc == HostStrings.Get(lang, "keys.description")))
            {
                preset["Description"] = HostStrings.Get("keys.description");
            }
            else if (!string.IsNullOrEmpty(storedDesc))
            {
                var candidateNames = new HashSet<string>(StringComparer.Ordinal) { displayName, storedName };
                if (isDefaultProfilePreset)
                {
                    foreach (string name in defaultProfileNames)
                        candidateNames.Add(name);
                }
                if (allLanguages.Any(lang => candidateNames.Any(name => storedDesc == HostStrings.Format(lang, "keys.linked", name))))
                    preset["Description"] = ProfilePresetDescription(displayName);
            }

            if (allLanguages.Any(lang => storedAuthor == HostStrings.Get(lang, "keys.author")))
                preset["Author"] = HostStrings.Get("keys.author");

            if (preset["Buttons"] is not JArray buttons) continue;
            foreach (var button in buttons.OfType<JObject>())
            {
                string btnId = button["Id"]?.ToString() ?? string.Empty;
                string label = button["Label"]?.ToString()?.Trim() ?? string.Empty;
                if (btnId == "builtin-emote" && (label.Length == 0 || legacyEmoteLabels.Contains(label)))
                    button["Label"] = HostStrings.Get("keys.emote");
                else if (btnId == "builtin-smapi-cmd" && (label.Length == 0 || legacyCommandLabels.Contains(label)))
                    button["Label"] = HostStrings.Get("keys.command");
            }
        }
    }

    private static string? FindPresetPath(string pluginDir, string? presetId)
    {
        if (string.IsNullOrWhiteSpace(presetId))
            return null;

        string id = presetId.Trim();
        string safeId = SanitizePresetId(id);
        if (!string.Equals(id, safeId, StringComparison.OrdinalIgnoreCase))
            return null;

        string presetsDir = Path.Combine(pluginDir, "presets");
        string path = PathsConfig.ResolveSafeChild(presetsDir, id + ".json");
        if (File.Exists(path))
            return path;
        return Directory.Exists(presetsDir)
            ? Directory.EnumerateFiles(presetsDir, "*.json").FirstOrDefault(file =>
                string.Equals(Path.GetFileNameWithoutExtension(file), id, StringComparison.OrdinalIgnoreCase))
            : null;
    }

    private static T WithInstalledScreenKey<T>(T fallback, Func<string, T> action)
    {
        lock (PresetLock)
        {
            try
            {
                return ModFixService.FindPluginDirectory("ScreenKeyOverlay") is { } pluginDir && Directory.Exists(pluginDir)
                    ? action(pluginDir) : fallback;
            }
            catch (Exception ex)
            {
                PathsConfig.AppendLauncherLog($"Screen key preset update failed: {ex.Message}");
                return fallback;
            }
        }
    }

    /// <summary>
    /// Byte-compatible with ScreenKeyPresetStore.EncodeShareCode: prefix + Raw Deflate (RFC 1951) + unpadded Base64Url.
    /// </summary>
    public static string EncodePresetShareCode(JObject preset)
    {
        string pluginDir = RequireScreenKeyDir();
        var meta = LoadScreenKeyMeta(pluginDir);
        var clean = (JObject)preset.DeepClone();
        clean.Remove("canDelete");
        byte[] utf8 = Encoding.UTF8.GetBytes(clean.ToString(Formatting.None));
        using var ms = new MemoryStream();
        using (var deflate = new DeflateStream(ms, CompressionLevel.Optimal, leaveOpen: true))
        {
            deflate.Write(utf8, 0, utf8.Length);
        }
        string b64 = Convert.ToBase64String(ms.ToArray())
            .Replace('+', '-')
            .Replace('/', '_')
            .TrimEnd('=');
        return meta.ShareCodePrefix + b64;
    }

    public static JObject DecodePresetShareCode(string shareCode, string? expectedPrefix = null)
    {
        string prefix = expectedPrefix ?? DefaultSharePrefix;
        string trimmed = (shareCode ?? string.Empty).Trim();
        if (!trimmed.StartsWith(prefix, StringComparison.OrdinalIgnoreCase))
            throw new FormatException(HostStrings.Format("keys.prefix", prefix));

        string payload = trimmed[prefix.Length..].Trim()
            .Replace('-', '+')
            .Replace('_', '/');
        int mod = payload.Length % 4;
        if (mod == 2) payload += "==";
        else if (mod == 3) payload += "=";
        else if (mod == 1) throw new FormatException(HostStrings.Get("keys.length"));

        byte[] compressed = Convert.FromBase64String(payload);
        using var input = new MemoryStream(compressed);
        using var deflate = new DeflateStream(input, CompressionMode.Decompress);
        using var output = new MemoryStream();
        byte[] buffer = new byte[8192];
        int read;
        while ((read = deflate.Read(buffer)) > 0)
        {
            if (output.Length + read > 2 * 1024 * 1024)
                throw new FormatException(HostStrings.Get("keys.length"));
            output.Write(buffer, 0, read);
        }

        string json = Encoding.UTF8.GetString(output.ToArray());
        var obj = JObject.Parse(json);
        if (obj["Buttons"] is not JArray)
            throw new FormatException(HostStrings.Get("keys.invalid"));
        return obj;
    }

    private sealed class DiscoveredHotkeyItem
    {
        public string BindingKey { get; set; } = string.Empty;
        public string DisplayName { get; set; } = string.Empty;
        public string[] Keys { get; set; } = Array.Empty<string>();
        public string Source { get; set; } = "config";
    }

    private static (DateTime CapturedAtUtc, Dictionary<string, List<DiscoveredHotkeyItem>> ByMod) LoadGmcmDiscoveredCache()
    {
        var byMod = new Dictionary<string, List<DiscoveredHotkeyItem>>(StringComparer.OrdinalIgnoreCase);
        DateTime capturedAt = DateTime.MinValue;
        try
        {
            if (!File.Exists(ScreenKeyDiscoveredPath))
                return (capturedAt, byMod);

            var root = JObject.Parse(File.ReadAllText(ScreenKeyDiscoveredPath));
            if (DateTime.TryParse(root["CapturedAtUtc"]?.ToString(), null, System.Globalization.DateTimeStyles.RoundtripKind, out var dt))
                capturedAt = dt.ToUniversalTime();

            if (root["Entries"] is not JArray arr)
                return (capturedAt, byMod);

            foreach (var obj in arr.OfType<JObject>())
            {
                string modId = obj["ModId"]?.ToString()?.Trim() ?? "";
                if (string.IsNullOrEmpty(modId)) continue;
                bool isBound = obj["IsBound"]?.Value<bool>() ?? true;
                string[] keys = (obj["Keys"] as JArray)?
                    .Select(k => k.ToString().Trim())
                    .Where(IsValidSButton)
                    .ToArray() ?? Array.Empty<string>();
                if (!isBound || keys.Length == 0) continue;

                string bindingKey = obj["BindingKey"]?.ToString()?.Trim() ?? "";
                string displayName = obj["DisplayName"]?.ToString()?.Trim() ?? "";
                if (string.IsNullOrEmpty(displayName))
                    displayName = FormatFieldDisplayName(bindingKey);

                if (!byMod.TryGetValue(modId, out var list))
                {
                    list = new List<DiscoveredHotkeyItem>();
                    byMod[modId] = list;
                }
                list.Add(new DiscoveredHotkeyItem
                {
                    BindingKey = bindingKey,
                    DisplayName = displayName,
                    Keys = keys,
                    Source = "gmcm"
                });
            }
        }
        catch { }
        return (capturedAt, byMod);
    }

    private static List<object> DiscoverInstalledModHotkeys()
    {
        var results = new List<object>();
        var scan = ModService.ScanMods();
        var seenMods = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
        var (gmcmCapturedAt, gmcmByMod) = LoadGmcmDiscoveredCache();

        foreach (var mod in scan.Mods)
        {
            if (mod.Broken || !mod.Enabled || string.IsNullOrWhiteSpace(mod.UniqueId)) continue;
            if (!seenMods.Add(mod.UniqueId)) continue;

            string cfgPath = Path.Combine(mod.FolderPath, "config.json");
            DateTime cfgMtimeUtc = File.Exists(cfgPath) ? File.GetLastWriteTimeUtc(cfgPath) : DateTime.MinValue;
            var configItems = ExtractAllHotkeysFromModConfig(cfgPath);
            var merged = new List<DiscoveredHotkeyItem>();
            var usedBindingKeys = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
            var usedKeyCombos = new HashSet<string>(StringComparer.OrdinalIgnoreCase);

            if (gmcmByMod.TryGetValue(mod.UniqueId, out var gmcmItems))
            {
                bool cfgNewer = cfgMtimeUtc > gmcmCapturedAt;
                foreach (var g in gmcmItems)
                {
                    string[] keys = g.Keys;
                    if (cfgNewer && !string.IsNullOrEmpty(g.BindingKey))
                    {
                        var newerCfg = configItems.FirstOrDefault(c =>
                            string.Equals(c.BindingKey, g.BindingKey, StringComparison.OrdinalIgnoreCase) ||
                            string.Equals(LeafSegment(c.BindingKey), g.BindingKey, StringComparison.OrdinalIgnoreCase));
                        if (newerCfg != null && newerCfg.Keys.Length > 0)
                            keys = newerCfg.Keys;
                    }

                    merged.Add(new DiscoveredHotkeyItem
                    {
                        BindingKey = g.BindingKey,
                        DisplayName = g.DisplayName,
                        Keys = keys,
                        Source = "gmcm"
                    });
                    if (!string.IsNullOrEmpty(g.BindingKey))
                    {
                        usedBindingKeys.Add(g.BindingKey);
                        usedBindingKeys.Add(LeafSegment(g.BindingKey));
                    }
                    usedKeyCombos.Add(string.Join("+", keys));
                }
            }

            foreach (var c in configItems)
            {
                string leaf = LeafSegment(c.BindingKey);
                string combo = string.Join("+", c.Keys);
                if (usedBindingKeys.Contains(c.BindingKey) || usedBindingKeys.Contains(leaf))
                    continue;
                if (gmcmByMod.ContainsKey(mod.UniqueId) && usedKeyCombos.Contains(combo))
                    continue;

                merged.Add(c);
                usedBindingKeys.Add(c.BindingKey);
                usedBindingKeys.Add(leaf);
                usedKeyCombos.Add(combo);
            }

            if (merged.Count == 0) continue;

            string color = PickColorForMod(mod.UniqueId);
            foreach (var item in merged)
            {
                results.Add(new
                {
                    modId = mod.UniqueId,
                    modName = mod.Name,
                    bindingKey = item.BindingKey,
                    displayName = item.DisplayName,
                    label = ShortHotkeyLabel(item.DisplayName, item.Keys),
                    keys = item.Keys,
                    colorHex = color,
                    source = item.Source
                });
            }
        }

        return results;
    }

    private static List<DiscoveredHotkeyItem> ExtractAllHotkeysFromModConfig(string cfgPath)
    {
        var items = new List<DiscoveredHotkeyItem>();
        try
        {
            if (!File.Exists(cfgPath)) return items;

            var settings = new JsonLoadSettings { CommentHandling = CommentHandling.Ignore };
            var root = JObject.Parse(File.ReadAllText(cfgPath), settings);
            ScanObjectForHotkeys(root, prefix: "", insideHotkeyContainer: false, depth: 0, items);
        }
        catch { }
        return items;
    }

    private static void ScanObjectForHotkeys(
        JObject obj,
        string prefix,
        bool insideHotkeyContainer,
        int depth,
        List<DiscoveredHotkeyItem> results)
    {
        if (depth > 3) return;

        foreach (var prop in obj.Properties())
        {
            string name = prop.Name.Trim();
            if (string.IsNullOrEmpty(name)) continue;
            string path = string.IsNullOrEmpty(prefix) ? name : $"{prefix}.{name}";

            if (prop.Value is JObject childObj)
            {
                bool childIsContainer = insideHotkeyContainer || IsHotkeyContainerName(name);
                ScanObjectForHotkeys(childObj, path, childIsContainer, depth + 1, results);
                continue;
            }

            if (prop.Value.Type != JTokenType.String) continue;
            if (!insideHotkeyContainer && !LooksLikeHotkeyFieldName(name)) continue;
            if (EndsWithNonHotkeySuffix(name)) continue;

            string[]? keys = TryParseKeyTokenStrict(prop.Value);
            if (keys == null || keys.Length == 0) continue;

            results.Add(new DiscoveredHotkeyItem
            {
                BindingKey = path,
                DisplayName = FormatFieldDisplayName(name),
                Keys = keys,
                Source = "config"
            });
        }
    }

    private static bool IsHotkeyContainerName(string name)
    {
        foreach (string c in HotkeyContainerNames)
        {
            if (name.Equals(c, StringComparison.OrdinalIgnoreCase) ||
                name.EndsWith(c, StringComparison.OrdinalIgnoreCase))
                return true;
        }
        return false;
    }

    private static bool LooksLikeHotkeyFieldName(string name)
    {
        foreach (string kw in HotkeyFieldKeywords)
        {
            if (name.Contains(kw, StringComparison.OrdinalIgnoreCase))
                return true;
        }
        return false;
    }

    private static bool EndsWithNonHotkeySuffix(string name)
    {
        foreach (string suf in NonHotkeyFieldSuffixes)
        {
            if (name.EndsWith(suf, StringComparison.OrdinalIgnoreCase))
                return true;
        }
        return false;
    }

    private static bool IsValidSButton(string token) =>
        !string.IsNullOrWhiteSpace(token)
        && (ValidKeyboardSButtons.Contains(token) || ValidControllerSButtons.Contains(token));

    private static string[]? TryParseKeyTokenStrict(JToken? token)
    {
        if (token == null || token.Type != JTokenType.String) return null;
        string raw = token.ToString().Trim();
        if (string.IsNullOrEmpty(raw) || raw.Equals("None", StringComparison.OrdinalIgnoreCase)) return null;

        string[]? fallbackController = null;
        string[] alternatives = raw.Split(',', StringSplitOptions.RemoveEmptyEntries | StringSplitOptions.TrimEntries);

        foreach (string alt in alternatives)
        {
            if (string.IsNullOrWhiteSpace(alt) || alt.Equals("None", StringComparison.OrdinalIgnoreCase))
                continue;

            string[] rawParts = alt.Split('+', StringSplitOptions.RemoveEmptyEntries | StringSplitOptions.TrimEntries);
            if (rawParts.Length == 0) continue;

            bool allValid = true;
            bool allKeyboard = true;
            var normalized = new List<string>(rawParts.Length);
            foreach (string part in rawParts)
            {
                if (part.Equals("None", StringComparison.OrdinalIgnoreCase) || !IsValidSButton(part))
                {
                    allValid = false;
                    break;
                }
                if (!ValidKeyboardSButtons.Contains(part))
                    allKeyboard = false;
                normalized.Add(part);
            }

            if (!allValid || normalized.Count == 0)
                continue;

            if (allKeyboard)
                return normalized.ToArray();
            fallbackController ??= normalized.ToArray();
        }

        return fallbackController;
    }

    private static string LeafSegment(string path)
    {
        if (string.IsNullOrEmpty(path)) return "";
        int idx = path.LastIndexOf('.');
        return idx >= 0 && idx < path.Length - 1 ? path[(idx + 1)..] : path;
    }

    private static string FormatFieldDisplayName(string fieldName)
    {
        string leaf = LeafSegment(fieldName).Trim();
        if (string.IsNullOrEmpty(leaf)) return HostStrings.Get("keys.shortcut");
        string cleaned = Regex.Replace(leaf, "(Keybind|Keybinds|Hotkey|Hotkeys|Key|Keys|Button)$", "", RegexOptions.IgnoreCase).Trim('_', '-', ' ');
        if (string.IsNullOrEmpty(cleaned)) cleaned = leaf;
        cleaned = Regex.Replace(cleaned, "([a-z0-9])([A-Z])", "$1 $2");
        cleaned = cleaned.Replace('_', ' ').Trim();
        return string.IsNullOrEmpty(cleaned) ? leaf : cleaned;
    }

    private static string ShortHotkeyLabel(string displayName, string[] keys)
    {
        string clean = (displayName ?? "").Trim();
        if (string.IsNullOrEmpty(clean))
            return keys.Length > 0 ? keys[0] : HostStrings.Get("keys.key");
        bool hasCjk = clean.Any(ch => ch >= 0x4E00 && ch <= 0x9FFF);
        if (hasCjk)
            return clean.Length <= 3 ? clean : clean[..2];
        if (keys.Length == 1 && keys[0].Length <= 3)
            return keys[0];
        return clean.Length <= 4 ? clean : clean[..4];
    }

    private static string PickColorForMod(string modId)
    {
        int hash = 0;
        foreach (char c in (modId ?? "").ToLowerInvariant())
            hash = unchecked(hash * 31 + c);
        int idx = Math.Abs(hash) % HotkeyColorPalette.Length;
        return HotkeyColorPalette[idx];
    }

    private static void WriteConfig(string pluginDir, JObject config) =>
        AtomicFile.WriteAllText(Path.Combine(pluginDir, "config.json"), config.ToString(Formatting.Indented));

    private static JObject LoadOrCreateConfig(string pluginDir, ScreenKeyPluginMeta meta)
    {
        JObject cfg = (JObject)meta.DefaultConfig.DeepClone();
        if (PluginConfigService.TryParseJsonFile(Path.Combine(pluginDir, "config.json")) is { } existing)
        {
            foreach (var prop in existing.Properties())
                cfg[prop.Name] = prop.Value.DeepClone();
        }
        string activeId = cfg["ActivePresetId"]?.ToString()?.Trim() ?? "";
        if (string.IsNullOrEmpty(activeId) || ObsoletePresetIds.Contains(activeId))
            cfg["ActivePresetId"] = meta.DefaultPresetId;
        return cfg;
    }

    private static List<JObject> LoadAllPresets(string pluginDir, ScreenKeyPluginMeta meta)
    {
        var list = new List<JObject>();
        string presetsDir = Path.Combine(pluginDir, "presets");
        if (!Directory.Exists(presetsDir)) return list;

        foreach (string file in Directory.EnumerateFiles(presetsDir, "*.json").OrderBy(f => f, StringComparer.OrdinalIgnoreCase))
        {
            try
            {
                string fileId = Path.GetFileNameWithoutExtension(file);
                if (ObsoletePresetIds.Contains(fileId))
                {
                    AtomicFile.TryDeleteFile(file);
                    continue;
                }
                var obj = JObject.Parse(File.ReadAllText(file));
                string id = obj["Id"]?.ToString()?.Trim() ?? "";
                if (string.IsNullOrWhiteSpace(id))
                {
                    id = fileId;
                    obj["Id"] = id;
                }
                if (obj["Buttons"] is not JArray) obj["Buttons"] = new JArray();
                if (obj["StarterButtonsSeeded"]?.Value<bool>() != true
                    && ((JArray)obj["Buttons"]!).Count == 0)
                {
                    obj["Buttons"] = CreateStarterButtons();
                    obj["StarterButtonsSeeded"] = true;
                    AtomicFile.WriteAllText(file, obj.ToString(Formatting.Indented));
                }
                obj["canDelete"] = !meta.ProtectedPresetIds.Contains(id);
                list.Add(obj);
            }
            catch { }
        }
        return list;
    }

    public static object SyncModConfigHotkey(string modId, string bindingKey, IReadOnlyList<string> keys)
    {
        modId = (modId ?? "").Trim();
        bindingKey = (bindingKey ?? "").Trim();
        if (string.IsNullOrEmpty(modId) || string.IsNullOrEmpty(bindingKey))
            return new { synced = false, reason = "invalid_args" };

        var cleanKeys = keys
            .Select(k => (k ?? "").Trim())
            .Where(k => !string.IsNullOrEmpty(k)
                && !string.Equals(k, "SMAPI_COMMAND", StringComparison.OrdinalIgnoreCase)
                && IsValidSButton(k))
            .ToList();
        if (cleanKeys.Count == 0)
            return new { synced = false, reason = "invalid_args" };

        var scan = ModService.ScanMods();
        var mod = scan.Mods
            .Where(m => !m.Broken && string.Equals(m.UniqueId, modId, StringComparison.OrdinalIgnoreCase))
            .OrderByDescending(m => m.Enabled)
            .FirstOrDefault();
        if (mod == null || string.IsNullOrWhiteSpace(mod.FolderPath))
            return new { synced = false, reason = "mod_not_found" };

        string cfgPath = Path.Combine(mod.FolderPath, "config.json");
        if (!File.Exists(cfgPath))
            return new { synced = false, reason = "config_missing" };

        string rawJson;
        try { rawJson = File.ReadAllText(cfgPath); }
        catch { return new { synced = false, reason = "read_failed" }; }

        if (!TryUpdateModConfigJson(rawJson, bindingKey, cleanKeys, out string updatedJson, out string updatedValue, out string reason))
            return new { synced = false, reason };

        try
        {
            AtomicFile.WriteAllText(cfgPath, updatedJson);
            PathsConfig.AppendLauncherLog($"Synced hotkey '{bindingKey}' -> '{updatedValue}' in {modId}/config.json");
            return new { synced = true, reason = "ok", updatedValue };
        }
        catch (Exception ex)
        {
            PathsConfig.AppendLauncherLog($"Failed to sync hotkey '{bindingKey}' in {modId}/config.json: {ex.Message}");
            return new { synced = false, reason = "write_failed" };
        }
    }

    internal static bool TryUpdateModConfigJson(
        string jsonText,
        string bindingKey,
        IReadOnlyList<string> keys,
        out string updatedJson,
        out string updatedValue,
        out string reason)
    {
        updatedJson = string.Empty;
        updatedValue = string.Empty;
        reason = "field_not_found";

        JObject root;
        try
        {
            root = JObject.Parse(jsonText, new JsonLoadSettings { CommentHandling = CommentHandling.Ignore });
        }
        catch
        {
            reason = "invalid_json";
            return false;
        }

        JProperty? target = FindPropertyByDotPath(root, bindingKey);
        if (target == null && !bindingKey.Contains('.'))
        {
            var matches = new List<JProperty>();
            FindPropertiesByLeafName(root, bindingKey, 0, matches);
            if (matches.Count == 1)
                target = matches[0];
        }

        if (target == null)
        {
            reason = "field_not_found";
            return false;
        }

        if (target.Value.Type != JTokenType.String)
        {
            reason = "unsupported_type";
            return false;
        }

        string existing = target.Value.ToString();
        string newCombo = string.Join(" + ", keys);
        updatedValue = MergeHotkeyString(existing, newCombo);

        // Prefer targeted in-place replacement when the property name appears once,
        // preserving author comments (// or /* */) in SMAPI config.json files.
        string leafName = target.Name;
        var inPlaceRegex = new System.Text.RegularExpressions.Regex(
            $"(\"{System.Text.RegularExpressions.Regex.Escape(leafName)}\"\\s*:\\s*)\"((?:[^\"\\\\]|\\\\.)*)\"",
            System.Text.RegularExpressions.RegexOptions.CultureInvariant);
        var matchesInRaw = inPlaceRegex.Matches(jsonText);
        if (matchesInRaw.Count == 1)
        {
            string escapedNew = JsonConvert.ToString(updatedValue);
            updatedJson = inPlaceRegex.Replace(jsonText, m => m.Groups[1].Value + escapedNew, 1);
            try
            {
                _ = JObject.Parse(updatedJson, new JsonLoadSettings { CommentHandling = CommentHandling.Ignore });
                reason = "ok";
                return true;
            }
            catch
            {
                // Fall back to standard JObject serialization below
            }
        }

        target.Value = updatedValue;
        updatedJson = root.ToString(Formatting.Indented);
        reason = "ok";
        return true;
    }

    private static JProperty? FindPropertyByDotPath(JObject root, string dotPath)
    {
        string[] segments = dotPath.Split('.', StringSplitOptions.RemoveEmptyEntries | StringSplitOptions.TrimEntries);
        if (segments.Length == 0) return null;

        JObject current = root;
        for (int i = 0; i < segments.Length; i++)
        {
            var prop = current.Properties()
                .FirstOrDefault(p => string.Equals(p.Name, segments[i], StringComparison.OrdinalIgnoreCase));
            if (prop == null) return null;
            if (i == segments.Length - 1) return prop;
            if (prop.Value is not JObject nextObj) return null;
            current = nextObj;
        }
        return null;
    }

    private static void FindPropertiesByLeafName(JObject obj, string leafName, int depth, List<JProperty> matches)
    {
        if (depth > 4) return;
        foreach (var prop in obj.Properties())
        {
            if (string.Equals(prop.Name, leafName, StringComparison.OrdinalIgnoreCase))
                matches.Add(prop);
            if (prop.Value is JObject child)
                FindPropertiesByLeafName(child, leafName, depth + 1, matches);
        }
    }

    private static string MergeHotkeyString(string existing, string newCombo)
    {
        var parts = (existing ?? "")
            .Split(',', StringSplitOptions.RemoveEmptyEntries | StringSplitOptions.TrimEntries)
            .ToList();
        if (parts.Count <= 1)
            return newCombo;

        // Preserve secondary bindings (such as controller buttons) by replacing the first keyboard binding.
        int replaceIdx = parts.FindIndex(p => !IsControllerOnlyBinding(p));
        if (replaceIdx < 0) replaceIdx = 0;
        parts[replaceIdx] = newCombo;
        return string.Join(", ", parts);
    }

    private static bool IsControllerOnlyBinding(string combo)
    {
        var tokens = combo.Split('+', StringSplitOptions.RemoveEmptyEntries | StringSplitOptions.TrimEntries);
        return tokens.Length > 0 && tokens.All(t => ValidControllerSButtons.Contains(t));
    }

    private static string SanitizePresetId(string raw)
    {
        string cleaned = Regex.Replace((raw ?? "").Trim().ToLowerInvariant(), @"[^a-z0-9\-_]+", "-").Trim('-');
        return cleaned.Length > MaxPresetIdLength ? cleaned[..MaxPresetIdLength] : cleaned;
    }
}
