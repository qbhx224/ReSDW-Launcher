using System.IO.Compression;
using System.Text;
using System.Text.RegularExpressions;
using Newtonsoft.Json;
using Newtonsoft.Json.Linq;
using ReSDW.Launcher.Core;

namespace ReSDW.Launcher.Services;

/// <summary>
/// Dedicated first-party service for ScreenKeyOverlay plugin configuration, presets,
/// SDWKEY1 share codes, and installed Mod hotkey discovery (GMCM cache + config.json scan).
/// Decoupled from generic schema-driven PluginConfigService.
/// </summary>
public static class ScreenKeyService
{
    private const string DefaultSharePrefix = "SDWKEY1:";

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
        "OemQuestion", "OemBackslash", "Oem8", "OemClear", "Apps"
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
        ?? throw new FileNotFoundException("未安装屏幕快捷键插件（ScreenKeyOverlay）");

    private sealed class ScreenKeyPluginMeta
    {
        public string ShareCodePrefix { get; init; } = DefaultSharePrefix;
        public HashSet<string> ProtectedPresetIds { get; init; } = new(StringComparer.OrdinalIgnoreCase);
        public string DefaultPresetId { get; init; } = "default-smart";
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
            protectedIds.Add("default-smart");
        }

        JObject defaultCfg = info?["defaultConfig"] is JObject dc
            ? (JObject)dc.DeepClone()
            : new JObject
            {
                ["SchemaVersion"] = 1,
                ["Enabled"] = true,
                ["ActivePresetId"] = protectedIds.FirstOrDefault() ?? "default-smart",
                ["Opacity"] = 0.78,
                ["GlobalScale"] = 1.0,
                ["StartCollapsed"] = false,
                ["HideInCutscenes"] = true,
                ["HideOnTitleScreen"] = true,
                ["HideInGameMenu"] = true,
                ["AllowInGameDrag"] = true,
                ["ButtonShape"] = "rounded",
                ["TogglePillXRatio"] = 0.11,
                ["TogglePillYRatio"] = 0.14,
                ["CustomButtons"] = new JArray()
            };

        var c = info?["constraints"] as JObject;
        double opMin = c?["opacityMin"]?.Value<double>() ?? 0.25;
        double opMax = c?["opacityMax"]?.Value<double>() ?? 1.0;
        double scMin = c?["scaleMin"]?.Value<double>() ?? 0.6;
        double scMax = c?["scaleMax"]?.Value<double>() ?? 1.6;
        int szMin = c?["buttonSizeMin"]?.Value<int>() ?? 44;
        int szMax = c?["buttonSizeMax"]?.Value<int>() ?? 140;

        string defaultPresetId = defaultCfg["ActivePresetId"]?.ToString()?.Trim() ?? "";
        if (string.IsNullOrEmpty(defaultPresetId))
            defaultPresetId = protectedIds.FirstOrDefault() ?? "default-smart";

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
        var config = LoadOrCreateConfig(meta);
        var presets = LoadAllPresets(meta);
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
        string pluginDir = RequireScreenKeyDir();
        var meta = LoadScreenKeyMeta(pluginDir);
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
        if (cfg["CustomButtons"] is not JArray) cfg["CustomButtons"] = new JArray();

        Directory.CreateDirectory(pluginDir);
        AtomicFile.WriteAllText(Path.Combine(pluginDir, "config.json"), cfg.ToString(Formatting.Indented));
        return cfg;
    }

    public static JObject SavePreset(JObject preset)
    {
        string pluginDir = RequireScreenKeyDir();
        var meta = LoadScreenKeyMeta(pluginDir);
        var clean = (JObject)preset.DeepClone();
        clean.Remove("canDelete");

        string rawId = clean["Id"]?.ToString() ?? string.Empty;
        string safeId = SanitizePresetId(rawId);
        if (string.IsNullOrEmpty(safeId))
            safeId = $"preset-{DateTime.Now:yyyyMMddHHmmss}";

        clean["SchemaVersion"] = 1;
        clean["Id"] = safeId;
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
            throw new ArgumentException("请输入方案名称");

        JArray buttons = new();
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
            ["Author"] = "玩家自定义",
            ["Description"] = "自定义游戏内屏幕快捷键方案",
            ["TargetMods"] = new JArray(),
            ["Buttons"] = buttons
        };

        var saved = SavePreset(preset);
        var cfg = LoadOrCreateConfig(meta);
        cfg["ActivePresetId"] = saved["Id"];
        SaveConfig(cfg);
        return saved;
    }

    public static JObject ImportShareCode(string shareCode)
    {
        string pluginDir = RequireScreenKeyDir();
        var meta = LoadScreenKeyMeta(pluginDir);
        var imported = DecodePresetShareCode(shareCode, meta.ShareCodePrefix);

        string origId = SanitizePresetId(imported["Id"]?.ToString() ?? "imported");
        if (string.IsNullOrEmpty(origId)) origId = "imported";
        string presetsDir = Path.Combine(pluginDir, "presets");
        bool exists = File.Exists(Path.Combine(presetsDir, origId + ".json"));
        if (meta.ProtectedPresetIds.Contains(origId) || exists)
        {
            imported["Id"] = $"{origId}-{DateTimeOffset.UtcNow.ToUnixTimeMilliseconds() % 10000}";
        }

        var saved = SavePreset(imported);
        var cfg = LoadOrCreateConfig(meta);
        cfg["ActivePresetId"] = saved["Id"];
        SaveConfig(cfg);
        return saved;
    }

    public static void DeletePreset(string presetId)
    {
        string pluginDir = RequireScreenKeyDir();
        var meta = LoadScreenKeyMeta(pluginDir);
        string safeId = SanitizePresetId(presetId);
        if (string.IsNullOrEmpty(safeId) || meta.ProtectedPresetIds.Contains(safeId))
            throw new InvalidOperationException("不能删除受保护的默认预设");

        string presetsDir = Path.Combine(pluginDir, "presets");
        string path = PathsConfig.ResolveSafeChild(presetsDir, safeId + ".json");
        if (File.Exists(path)) File.Delete(path);

        var cfg = LoadOrCreateConfig(meta);
        if (string.Equals(cfg["ActivePresetId"]?.ToString(), safeId, StringComparison.OrdinalIgnoreCase))
        {
            var remaining = LoadAllPresets(meta);
            cfg["ActivePresetId"] = remaining.FirstOrDefault()?["Id"]?.ToString() ?? meta.DefaultPresetId;
            SaveConfig(cfg);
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
            throw new FormatException($"分享码格式不正确，应以 {prefix} 开头");

        string payload = trimmed[prefix.Length..].Trim()
            .Replace('-', '+')
            .Replace('_', '/');
        int mod = payload.Length % 4;
        if (mod == 2) payload += "==";
        else if (mod == 3) payload += "=";
        else if (mod == 1) throw new FormatException("分享码长度无效");

        byte[] compressed = Convert.FromBase64String(payload);
        using var input = new MemoryStream(compressed);
        using var deflate = new DeflateStream(input, CompressionMode.Decompress);
        using var output = new MemoryStream();
        deflate.CopyTo(output);

        string json = Encoding.UTF8.GetString(output.ToArray());
        var obj = JObject.Parse(json);
        if (obj["Buttons"] is not JArray)
            throw new FormatException("分享码中缺少有效的按键列表");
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
        if (string.IsNullOrEmpty(leaf)) return "快捷键";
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
            return keys.Length > 0 ? keys[0] : "键";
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

    private static JObject LoadOrCreateConfig(ScreenKeyPluginMeta meta)
    {
        JObject cfg = (JObject)meta.DefaultConfig.DeepClone();
        if (!File.Exists(ScreenKeyConfigPath))
            return cfg;

        try
        {
            var existing = JObject.Parse(File.ReadAllText(ScreenKeyConfigPath));
            foreach (var prop in existing.Properties())
                cfg[prop.Name] = prop.Value.DeepClone();
        }
        catch { }
        return cfg;
    }

    private static List<JObject> LoadAllPresets(ScreenKeyPluginMeta meta)
    {
        var list = new List<JObject>();
        if (!Directory.Exists(ScreenKeyPresetsDir)) return list;

        foreach (string file in Directory.EnumerateFiles(ScreenKeyPresetsDir, "*.json").OrderBy(f => f, StringComparer.OrdinalIgnoreCase))
        {
            try
            {
                string fileId = Path.GetFileNameWithoutExtension(file);
                var obj = JObject.Parse(File.ReadAllText(file));
                string id = obj["Id"]?.ToString()?.Trim() ?? "";
                if (string.IsNullOrWhiteSpace(id))
                {
                    id = fileId;
                    obj["Id"] = id;
                }
                if (obj["Buttons"] is not JArray) obj["Buttons"] = new JArray();
                obj["canDelete"] = !meta.ProtectedPresetIds.Contains(id);
                list.Add(obj);
            }
            catch { }
        }
        return list;
    }

    private static string SanitizePresetId(string raw)
    {
        string cleaned = Regex.Replace((raw ?? "").Trim().ToLowerInvariant(), @"[^a-z0-9\-_]+", "-").Trim('-');
        return cleaned.Length > 48 ? cleaned[..48] : cleaned;
    }
}
