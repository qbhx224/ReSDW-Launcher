using System.IO.Compression;
using System.Text;
using System.Text.RegularExpressions;
using Newtonsoft.Json;
using Newtonsoft.Json.Linq;
using ReSDW.Launcher.Core;

namespace ReSDW.Launcher.Services;

/// <summary>
/// Implements the v2 file-bus integration contract between ReSDW.Launcher and SDWModFixes plugins:
/// - ScreenKeyOverlay (config.json, presets/*.json, SDWKEY1: share codes, Mod hotkey auto-discovery)
/// - DisableSaveBackup / SmartSaveBackup (config.json, quicksaves/*/snapshot.json, rolling/*)
/// - MenuAutoFit (config.json)
/// - HeavyModPerfFix (config.json)
/// All writes use AtomicFile (.tmp -> rename) for safe AppResume hot reload.
/// </summary>
public static class PluginConfigService
{
    private const string DefaultSharePrefix = "SDWKEY1:";

    private static readonly string[] CommonHotkeyFieldNames =
    {
        "OpenMenuKey", "ShowMenuKey", "ToggleKey", "MenuKey",
        "ToggleOverlayKey", "OpenOverlayKey", "ActivateKey", "Hotkey"
    };

    private static string RequireScreenKeyDir()
    {
        return ModFixService.FindPluginDirectory("ScreenKeyOverlay")
            ?? throw new FileNotFoundException("未安装屏幕快捷键插件（ScreenKeyOverlay）");
    }

    public static string ScreenKeyDir => ModFixService.FindPluginDirectory("ScreenKeyOverlay")
        ?? Path.Combine(PathsConfig.ModFixesDir, "ScreenKeyOverlay");
    public static string ScreenKeyConfigPath => Path.Combine(ScreenKeyDir, "config.json");
    public static string ScreenKeyPresetsDir => Path.Combine(ScreenKeyDir, "presets");

    public static bool IsSaveBackupPluginInstalled() =>
        ModFixService.IsPluginInstalled("SmartSaveBackup") ||
        ModFixService.IsPluginInstalled("DisableSaveBackup");

    public static string SmartSaveDir =>
        ModFixService.FindPluginDirectory("SmartSaveBackup") ??
        ModFixService.FindPluginDirectory("DisableSaveBackup") ??
        Path.Combine(PathsConfig.ModFixesDir, "SmartSaveBackup");
    public static string QuickSavesDir => Path.Combine(SmartSaveDir, "quicksaves");
    public static string RollingBackupsDir => Path.Combine(SmartSaveDir, "rolling");

    // =========================================================================
    // 1. Schema-Driven Plugin config.json (zero hardcoded plugin schemas)
    // =========================================================================

    public static object ReadPluginConfig(string pluginId)
    {
        string pluginDir = ModFixService.FindPluginDirectory(pluginId)
            ?? throw new FileNotFoundException($"插件「{pluginId}」未安装");

        JObject? info = TryParseJsonFile(Path.Combine(pluginDir, "info.json"));
        JObject? existing = TryParseJsonFile(Path.Combine(pluginDir, "config.json"));

        string name = info?["name"]?.ToString() ?? pluginId;
        bool hotReload = info?["hotReload"]?.Value<bool>() ?? false;
        string configEditor = info?["configEditor"]?.ToString()?.Trim() ?? "";

        JArray schema = info?["settings"] is JArray declared && declared.Count > 0
            ? (JArray)declared.DeepClone()
            : InferSchemaFromConfig(existing);

        if (string.IsNullOrEmpty(configEditor))
            configEditor = schema.Count > 0 ? "schema" : "none";

        JObject merged = new();
        foreach (var field in schema.OfType<JObject>())
        {
            string? key = field["key"]?.ToString();
            if (!string.IsNullOrWhiteSpace(key) && field["default"] != null)
                merged[key] = field["default"]!.DeepClone();
        }
        if (existing != null)
        {
            foreach (var prop in existing.Properties())
                merged[prop.Name] = prop.Value.DeepClone();
        }

        return new
        {
            pluginId,
            name,
            hotReload,
            configEditor,
            schema,
            config = merged
        };
    }

    public static JObject WritePluginConfig(string pluginId, JObject config)
    {
        string pluginDir = ModFixService.FindPluginDirectory(pluginId)
            ?? throw new FileNotFoundException($"插件「{pluginId}」未安装");

        JObject? info = TryParseJsonFile(Path.Combine(pluginDir, "info.json"));
        JObject? existing = TryParseJsonFile(Path.Combine(pluginDir, "config.json"));
        JArray? schema = info?["settings"] as JArray;

        // Start from existing config.json so unmanaged fields (e.g. ExcludedAssemblies) are preserved
        JObject normalized = existing != null ? (JObject)existing.DeepClone() : new JObject();

        // Fill schema defaults for missing keys
        if (schema != null)
        {
            foreach (var field in schema.OfType<JObject>())
            {
                string? key = field["key"]?.ToString();
                if (!string.IsNullOrWhiteSpace(key) && normalized[key] == null && field["default"] != null)
                    normalized[key] = field["default"]!.DeepClone();
            }
        }

        // Apply incoming values
        foreach (var prop in config.Properties())
            normalized[prop.Name] = prop.Value.DeepClone();

        // Clamp/normalize values strictly according to info.json schema constraints
        if (schema != null)
        {
            foreach (var field in schema.OfType<JObject>())
            {
                string? key = field["key"]?.ToString();
                if (string.IsNullOrWhiteSpace(key) || normalized[key] == null) continue;
                string type = (field["type"]?.ToString() ?? "").ToLowerInvariant();
                if (type == "int")
                {
                    int val = normalized[key]!.Value<int>();
                    if (field["min"] != null) val = Math.Max(val, field["min"]!.Value<int>());
                    if (field["max"] != null) val = Math.Min(val, field["max"]!.Value<int>());
                    normalized[key] = val;
                }
                else if (type == "double" || type == "float" || type == "number")
                {
                    double val = normalized[key]!.Value<double>();
                    if (field["min"] != null) val = Math.Max(val, field["min"]!.Value<double>());
                    if (field["max"] != null) val = Math.Min(val, field["max"]!.Value<double>());
                    normalized[key] = Math.Round(val, 4);
                }
                else if (type == "bool")
                {
                    normalized[key] = normalized[key]!.Value<bool>();
                }
            }
        }

        AtomicFile.WriteAllText(Path.Combine(pluginDir, "config.json"), normalized.ToString(Formatting.Indented));
        return normalized;
    }

    private static JObject? TryParseJsonFile(string path)
    {
        if (!File.Exists(path)) return null;
        try { return JObject.Parse(File.ReadAllText(path)); }
        catch { return null; }
    }

    private static JArray InferSchemaFromConfig(JObject? existing)
    {
        var schema = new JArray();
        if (existing == null) return schema;
        foreach (var prop in existing.Properties())
        {
            switch (prop.Value.Type)
            {
                case JTokenType.Boolean:
                    schema.Add(new JObject
                    {
                        ["key"] = prop.Name,
                        ["type"] = "bool",
                        ["title"] = prop.Name,
                        ["default"] = prop.Value.Value<bool>()
                    });
                    break;
                case JTokenType.Integer:
                    schema.Add(new JObject
                    {
                        ["key"] = prop.Name,
                        ["type"] = "int",
                        ["title"] = prop.Name,
                        ["default"] = prop.Value.Value<int>()
                    });
                    break;
                case JTokenType.Float:
                    schema.Add(new JObject
                    {
                        ["key"] = prop.Name,
                        ["type"] = "double",
                        ["title"] = prop.Name,
                        ["default"] = prop.Value.Value<double>()
                    });
                    break;
                case JTokenType.String:
                    schema.Add(new JObject
                    {
                        ["key"] = prop.Name,
                        ["type"] = "string",
                        ["title"] = prop.Name,
                        ["default"] = prop.Value.ToString()
                    });
                    break;
            }
        }
        return schema;
    }

    // =========================================================================
    // 2. ScreenKeyOverlay (Plugin-Driven Metadata, Presets, Share Codes, Hotkeys)
    // =========================================================================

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
        public Dictionary<string, (string Label, string[] Keys, string ColorHex)> KnownModHotkeys { get; init; } =
            new(StringComparer.OrdinalIgnoreCase);
    }

    private static ScreenKeyPluginMeta LoadScreenKeyMeta(string pluginDir)
    {
        JObject? info = TryParseJsonFile(Path.Combine(pluginDir, "info.json"));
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

        var known = new Dictionary<string, (string Label, string[] Keys, string ColorHex)>(StringComparer.OrdinalIgnoreCase);
        if (info?["knownModHotkeys"] is JArray khArr)
        {
            foreach (var item in khArr.OfType<JObject>())
            {
                string modId = item["modId"]?.ToString()?.Trim() ?? "";
                if (string.IsNullOrEmpty(modId)) continue;
                string label = item["label"]?.ToString()?.Trim() ?? ShortLabel(modId);
                string color = item["colorHex"]?.ToString()?.Trim() ?? "#335C81";
                string[] keys = (item["keys"] as JArray)?.Select(k => k.ToString().Trim()).Where(k => !string.IsNullOrEmpty(k)).ToArray()
                    ?? new[] { "P" };
                if (keys.Length == 0) keys = new[] { "P" };
                known[modId] = (label, keys, color);
            }
        }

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
            ButtonSizeMax = szMax,
            KnownModHotkeys = known
        };
    }

    public static object GetScreenKeyState()
    {
        string pluginDir = RequireScreenKeyDir();
        var meta = LoadScreenKeyMeta(pluginDir);
        var config = LoadOrCreateScreenKeyConfig(meta);
        var presets = LoadAllPresets(meta);
        var discovered = DiscoverInstalledModHotkeys(meta);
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

    public static JObject SaveScreenKeyConfig(JObject input)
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

    public static JObject SaveScreenKeyPreset(JObject preset)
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

    public static JObject CreateScreenKeyPreset(string name, string? copyFromPresetId)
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
            var src = TryParseJsonFile(sourcePath);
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

        var saved = SaveScreenKeyPreset(preset);
        var cfg = LoadOrCreateScreenKeyConfig(meta);
        cfg["ActivePresetId"] = saved["Id"];
        SaveScreenKeyConfig(cfg);
        return saved;
    }

    public static JObject ImportScreenKeyShareCode(string shareCode)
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

        var saved = SaveScreenKeyPreset(imported);
        var cfg = LoadOrCreateScreenKeyConfig(meta);
        cfg["ActivePresetId"] = saved["Id"];
        SaveScreenKeyConfig(cfg);
        return saved;
    }

    public static void DeleteScreenKeyPreset(string presetId)
    {
        string pluginDir = RequireScreenKeyDir();
        var meta = LoadScreenKeyMeta(pluginDir);
        string safeId = SanitizePresetId(presetId);
        if (string.IsNullOrEmpty(safeId) || meta.ProtectedPresetIds.Contains(safeId))
            throw new InvalidOperationException("不能删除受保护的默认预设");

        string presetsDir = Path.Combine(pluginDir, "presets");
        string path = PathsConfig.ResolveSafeChild(presetsDir, safeId + ".json");
        if (File.Exists(path)) File.Delete(path);

        var cfg = LoadOrCreateScreenKeyConfig(meta);
        if (string.Equals(cfg["ActivePresetId"]?.ToString(), safeId, StringComparison.OrdinalIgnoreCase))
        {
            var remaining = LoadAllPresets(meta);
            cfg["ActivePresetId"] = remaining.FirstOrDefault()?["Id"]?.ToString() ?? meta.DefaultPresetId;
            SaveScreenKeyConfig(cfg);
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

    private static List<object> DiscoverInstalledModHotkeys(ScreenKeyPluginMeta meta)
    {
        var results = new List<object>();
        var scan = ModService.ScanMods();
        var seen = new HashSet<string>(StringComparer.OrdinalIgnoreCase);

        foreach (var mod in scan.Mods)
        {
            if (mod.Broken || !mod.Enabled || string.IsNullOrWhiteSpace(mod.UniqueId)) continue;
            if (!seen.Add(mod.UniqueId)) continue;

            string[]? discoveredKeys = TryExtractHotkeyFromModConfig(mod.FolderPath);
            bool hasKnown = meta.KnownModHotkeys.TryGetValue(mod.UniqueId, out var known);

            if (discoveredKeys == null && !hasKnown) continue;

            string[] keys = discoveredKeys ?? known.Keys;
            string label = hasKnown ? known.Label : ShortLabel(mod.Name);
            string color = hasKnown ? known.ColorHex : "#3B607A";

            results.Add(new
            {
                modId = mod.UniqueId,
                modName = mod.Name,
                label,
                keys,
                colorHex = color,
                source = discoveredKeys != null ? "config" : "default"
            });
        }

        return results;
    }

    private static string[]? TryExtractHotkeyFromModConfig(string modFolderPath)
    {
        try
        {
            string cfgPath = Path.Combine(modFolderPath, "config.json");
            if (!File.Exists(cfgPath)) return null;

            var settings = new JsonLoadSettings { CommentHandling = CommentHandling.Ignore };
            var obj = JObject.Parse(File.ReadAllText(cfgPath), settings);

            // Check top-level known hotkey fields
            foreach (string keyName in CommonHotkeyFieldNames)
            {
                var found = TryParseKeyToken(obj[keyName]);
                if (found != null) return found;
            }

            // Check nested Controls object (e.g. Pathoschild mods), skipping debug-only keys
            if (obj["Controls"] is JObject controls)
            {
                foreach (var prop in controls.Properties())
                {
                    if (prop.Name.Contains("Debug", StringComparison.OrdinalIgnoreCase))
                        continue;
                    if (prop.Name.Contains("Menu", StringComparison.OrdinalIgnoreCase) ||
                        prop.Name.Contains("Toggle", StringComparison.OrdinalIgnoreCase) ||
                        prop.Name.Contains("Open", StringComparison.OrdinalIgnoreCase) ||
                        prop.Name.Contains("Show", StringComparison.OrdinalIgnoreCase) ||
                        prop.Name.Contains("Overlay", StringComparison.OrdinalIgnoreCase))
                    {
                        var found = TryParseKeyToken(prop.Value);
                        if (found != null) return found;
                    }
                }
            }
        }
        catch { }
        return null;
    }

    private static string[]? TryParseKeyToken(JToken? token)
    {
        if (token == null || token.Type != JTokenType.String) return null;
        string raw = token.ToString().Trim();
        if (string.IsNullOrEmpty(raw) || raw.Equals("None", StringComparison.OrdinalIgnoreCase)) return null;

        // KeybindList may contain comma-separated alternatives like "P, LeftShoulder"; take first binding
        string firstCombo = raw.Split(',', StringSplitOptions.RemoveEmptyEntries | StringSplitOptions.TrimEntries).FirstOrDefault() ?? "";
        if (string.IsNullOrEmpty(firstCombo) || firstCombo.Equals("None", StringComparison.OrdinalIgnoreCase)) return null;

        string[] parts = firstCombo.Split('+', StringSplitOptions.RemoveEmptyEntries | StringSplitOptions.TrimEntries)
            .Where(p => !p.Equals("None", StringComparison.OrdinalIgnoreCase))
            .ToArray();
        return parts.Length > 0 ? parts : null;
    }

    private static string ShortLabel(string modName)
    {
        string clean = (modName ?? "").Trim();
        if (clean.Length <= 3) return clean;
        return clean[..2];
    }

    private static JObject LoadOrCreateScreenKeyConfig(ScreenKeyPluginMeta meta)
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

    // =========================================================================
    // 3. SmartSaveBackup (Isolated QuickSave Slots + Rolling Morning Backup)
    // =========================================================================

    public static QuickSaveSnapshotDto? ReadQuickSaveSnapshot(string saveFolderName)
    {
        try
        {
            if (string.IsNullOrWhiteSpace(saveFolderName)) return null;
            string slotDir = PathsConfig.ResolveSafeChild(QuickSavesDir, saveFolderName);
            string snapPath = Path.Combine(slotDir, "snapshot.json");
            if (!File.Exists(snapPath)) return null;
            return JsonConvert.DeserializeObject<QuickSaveSnapshotDto>(File.ReadAllText(snapPath));
        }
        catch
        {
            return null;
        }
    }

    public static (bool Exists, string ModifiedText) CheckMorningRollingBackup(string saveFolderName)
    {
        try
        {
            if (string.IsNullOrWhiteSpace(saveFolderName)) return (false, string.Empty);
            string dir = PathsConfig.ResolveSafeChild(RollingBackupsDir, saveFolderName);
            string info = Path.Combine(dir, "SaveGameInfo");
            string main = Path.Combine(dir, saveFolderName);
            if (!File.Exists(info) || !File.Exists(main)) return (false, string.Empty);
            return (true, File.GetLastWriteTime(info).ToString("yyyy-MM-dd HH:mm"));
        }
        catch
        {
            return (false, string.Empty);
        }
    }

    public static void DeleteQuickSaveSlot(string saveFolderName)
    {
        if (string.IsNullOrWhiteSpace(saveFolderName))
            throw new ArgumentException("无效的存档名称");
        string slotDir = PathsConfig.ResolveSafeChild(QuickSavesDir, saveFolderName);
        if (Directory.Exists(slotDir))
            Directory.Delete(slotDir, recursive: true);
    }

    public static void RestoreMorningRollingBackup(string saveFolderName)
    {
        if (string.IsNullOrWhiteSpace(saveFolderName))
            throw new ArgumentException("无效的存档名称");

        string rollingDir = PathsConfig.ResolveSafeChild(RollingBackupsDir, saveFolderName);
        string srcMain = Path.Combine(rollingDir, saveFolderName);
        string srcInfo = Path.Combine(rollingDir, "SaveGameInfo");
        if (!File.Exists(srcMain) || !File.Exists(srcInfo))
            throw new FileNotFoundException("未找到该存档的清晨防损备份");

        string targetDir = PathsConfig.ResolveSafeChild(PathsConfig.SavesDir, saveFolderName);
        Directory.CreateDirectory(targetDir);

        AtomicFile.WriteAllBytes(Path.Combine(targetDir, saveFolderName), File.ReadAllBytes(srcMain));
        AtomicFile.WriteAllBytes(Path.Combine(targetDir, "SaveGameInfo"), File.ReadAllBytes(srcInfo));
        AtomicFile.TryDeleteFile(Path.Combine(PathsConfig.SavesDir, "EMERGENCY_SAVE"));
        AtomicFile.TryDeleteFile(Path.Combine(PathsConfig.HiddenSavesDir, "EMERGENCY_SAVE"));
    }
}

public sealed class QuickSaveSnapshotDto
{
    [JsonProperty("SchemaVersion")] public int SchemaVersion { get; set; }
    [JsonProperty("SaveFolderName")] public string SaveFolderName { get; set; } = string.Empty;
    [JsonProperty("LocationName")] public string LocationName { get; set; } = string.Empty;
    [JsonProperty("LocationDisplayName")] public string LocationDisplayName { get; set; } = string.Empty;
    [JsonProperty("TileX")] public int TileX { get; set; }
    [JsonProperty("TileY")] public int TileY { get; set; }
    [JsonProperty("FacingDirection")] public int FacingDirection { get; set; }
    [JsonProperty("TimeOfDay")] public int TimeOfDay { get; set; }
    [JsonProperty("Stamina")] public double Stamina { get; set; }
    [JsonProperty("Health")] public int Health { get; set; }
    [JsonProperty("DayOfMonth")] public int DayOfMonth { get; set; }
    [JsonProperty("Season")] public string Season { get; set; } = "spring";
    [JsonProperty("Year")] public int Year { get; set; }
    [JsonProperty("SavedAtUtc")] public string SavedAtUtc { get; set; } = string.Empty;
}
