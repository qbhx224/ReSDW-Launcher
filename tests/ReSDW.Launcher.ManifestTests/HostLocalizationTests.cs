using System.Security.Cryptography;
using System.Text;
using System.Text.RegularExpressions;
using Newtonsoft.Json;
using Newtonsoft.Json.Linq;
using ReSDW.Launcher.Core;
using ReSDW.Launcher.Localization;
using ReSDW.Launcher.Services;
using static ReSDW.Launcher.Localization.HostLanguage;

internal static class HostLocalizationTests
{
    public static void Run()
    {
        try
        {
            CheckResources();
            CheckLocales();
            CheckDiagnosis();
            CheckNativeMessages();
            CheckRegistry();
            CheckBundledRules();
            CheckSettingLabels();
            CheckScreenKeyPresets();
            CheckCatalog();
            Console.WriteLine("Passed 9 host localization suites.");
        }
        finally
        {
            HostLocale.SetOverrideForTests(null);
        }
    }

    private static void Check(bool ok, string message)
    {
        if (!ok) throw new InvalidOperationException(message);
    }

    private static void CheckResources()
    {
        var tables = new Dictionary<HostLanguage, JObject>();
        foreach (var language in Enum.GetValues<HostLanguage>())
        {
            string name = $"ReSDW.Launcher.Localization.host_{HostLocale.Code(language)}.json";
            using var stream = typeof(HostStrings).Assembly.GetManifestResourceStream(name)
                ?? throw new InvalidDataException($"Missing resource {name}");
            using var reader = new StreamReader(stream);
            tables[language] = JObject.Parse(reader.ReadToEnd(), new JsonLoadSettings
            {
                DuplicatePropertyNameHandling = DuplicatePropertyNameHandling.Error
            });
        }

        var keys = tables[ZhHans].Properties().Select(p => p.Name).ToHashSet();
        Check(keys.Count > 0, "Empty host resources");
        static IEnumerable<string> Slots(string text) =>
            Regex.Matches(text, @"\{(\d+)(?:[:,][^}]*)?\}").Select(m => m.Groups[1].Value).Order();
        var forbidden = new Regex(@"\u6b63\u7248|official\s*paid|legit\s*copy|\u514d\s*(root|shizuku)|root\s*less|no\s*root",
            RegexOptions.IgnoreCase | RegexOptions.CultureInvariant);

        foreach (var (language, table) in tables)
        {
            Check(keys.SetEquals(table.Properties().Select(p => p.Name)), $"Key set mismatch in {language}");
            foreach (string key in keys)
            {
                string? value = (string?)table[key];
                Check(table[key]?.Type == JTokenType.String && !string.IsNullOrWhiteSpace(value), $"Empty {language}/{key}");
                Check(!forbidden.IsMatch(value!), $"Forbidden wording in {language}/{key}");
                Check(Slots(value!).SequenceEqual(Slots((string)tables[ZhHans][key]!)), $"Invalid slots in {language}/{key}");
                _ = CompositeFormat.Parse(value!);
                Check(HostStrings.Get(language, key) == value, $"Wrong lookup for {language}/{key}");
            }
        }
        Check(HostStrings.Get("unknown.key") == "unknown.key", "Unknown key fallback");
        Check(HostStrings.Get((HostLanguage)99, "mod.unknown") == "未知", "Missing table fallback");
        Check(HostStrings.Format(En, "compat.minimum") == HostStrings.Get(En, "compat.minimum"), "Safe format failure");
        Check(HostStrings.Format(En, "compat.minimum", "4.5") == "Requires 4.5 or later", "Format arguments");
        Console.WriteLine($"Verified {keys.Count} host keys in each of {tables.Count} embedded tables.");
    }

    private static void CheckLocales()
    {
        (string culture, HostLanguage expected)[] cases =
        [
            ("zh", ZhHans), ("zh-CN", ZhHans), ("zh-Hans-CN", ZhHans), ("zh-SG", ZhHans),
            ("zh-TW", ZhHant), ("zh-HK", ZhHant), ("zh-MO", ZhHant), ("zh-Hant", ZhHant),
            ("zh_Hant_CN", ZhHant), ("ZH-hans-tw", ZhHans), ("zh-CN-u-rg-hkzzzz", ZhHans),
            ("en-US", En), ("ja-JP", En), ("en-HK", En), ("", En)
        ];
        foreach (var (culture, expected) in cases)
        {
            foreach (var setting in new string?[] { null, "system", "invalid" })
                Check(HostLocale.ResolveLanguage(setting, culture) == expected, $"System {culture} ({setting})");
            foreach (var language in Enum.GetValues<HostLanguage>())
                Check(HostLocale.ResolveLanguage(HostLocale.Code(language), culture) == language, $"Manual {language}/{culture}");
        }
        Check(JsonConvert.DeserializeObject<LauncherSettings>("{}")!.Language == "system", "Legacy settings");
        Check(new LauncherSettings { Language = "bad" }.Language == "system", "Invalid selection");
        HostLocale.SetOverrideForTests(null);
        foreach (var language in new[] { En, ZhHant, ZhHans })
        {
            var settings = new LauncherSettings { Language = HostLocale.Code(language) };
            settings.Save();
            HostLocale.RefreshFromSettings(settings);
            Check(HostLocale.Current == language, "Immediate settings refresh");
            HostLocale.RefreshFromSettings();
            Check(HostLocale.Current == language, "Persisted language");
        }
    }

    private static void CheckDiagnosis()
    {
        foreach (var (language, target, patches, smartSave) in new[]
        {
            (ZhHans, "Simplified Chinese", "兼容性补丁", "智能存档"),
            (ZhHant, "Traditional Chinese", "相容性補丁", "智慧存檔"),
            (En, "plain English", "Compatibility Plugins", "Smart Save")
        })
        {
            HostLocale.SetOverrideForTests(language);
            string prompt = AiDiagnosisService.BuildSystemPrompt(language);
            foreach (string term in new[] { target, patches, smartSave, "LookupAnything", "read-only",
                "Android", "SwipeUpClean", "reason=3", "ERROR", "summary", "suspects", "action", "reason", "steps" })
                Check(prompt.Contains(term), $"Prompt missing {term} for {language}");
            if (language == ZhHant) Check(prompt.Contains("Taiwan/Hong Kong"), "Regional terminology");
            var partial = AiDiagnosisService.ParseAndLinkResult("{\"summary\":", "test", 0, []);
            Check(partial.Summary == HostStrings.Get("ai.truncated"), "Localized invalid JSON");

            // Use only the disposable TestContext's result cache. No AI settings or HTTP requests.
            var result = new AiDiagnosisResultDto { Summary = target, LogFingerprint = "log" };
            AiDiagnosisService.SaveCachedResult("log", language, result);
            var cached = JObject.Parse(File.ReadAllText(PathsConfig.AiCachePath));
            Check((string?)cached["language"] == HostLocale.Code(language), "Cache language marker");
            foreach (var current in Enum.GetValues<HostLanguage>())
            {
                var hit = AiDiagnosisService.TryLoadCachedResult("log", current);
                Check(current == language ? hit is { FromCache: true } && hit.Summary == target : hit == null,
                    $"Cache isolation {language}/{current}");
            }
            Check(AiDiagnosisService.TryLoadCachedResult("changed", language) == null, "Different log");
            cached["language"] = HostLocale.Code(language).ToUpperInvariant();
            File.WriteAllText(PathsConfig.AiCachePath, cached.ToString());
            Check(AiDiagnosisService.TryLoadCachedResult("log", language) != null, "Case-insensitive language code");
            cached.Remove("language");
            File.WriteAllText(PathsConfig.AiCachePath, cached.ToString());
            Check(AiDiagnosisService.TryLoadCachedResult("log", language) == null, "Legacy cache miss");
            cached["language"] = HostLocale.Code(language);
            cached["promptVersion"] = -1;
            File.WriteAllText(PathsConfig.AiCachePath, cached.ToString());
            Check(AiDiagnosisService.TryLoadCachedResult("log", language) == null, "Stale prompt version");
        }
    }

    private static void CheckNativeMessages()
    {
        HostLocale.SetOverrideForTests(En);
        Check(ArchiveExtractor.NativeErrorMessage("已加密") == HostStrings.Get("archive.encryptedRar"), "Encrypted RAR");
        Check(ArchiveExtractor.NativeErrorMessage("分卷") == HostStrings.Get("archive.multipart"), "Multipart RAR");
        Check(ArchiveExtractor.NativeErrorMessage("Blocked unsafe archive path: ../") == HostStrings.Get("archive.unsafe"), "Unsafe path");
        Check(ArchiveExtractor.NativeErrorMessage("unavailable") == null, "Allow managed fallback");
        var mod = new ModItemDto { Broken = true, BrokenReason = "manifest.json 缺少 UniqueID 字段" };
        ModService.LocalizeNativeMod(mod);
        Check(mod.Author == "Unknown" && mod.Version == "Corrupt" && mod.Description.Contains("Missing UniqueID"),
            "Localize native manifest errors");
    }

    private static void CheckRegistry()
    {
        var raw = JObject.Parse("""
            {
              "plugins": [
                {"id":"sample","name":"default","nameEn":"Sample","description":"original","descriptionHant":"說明",
                 "summary":"fallback","summaryEn":"flat","i18n":{"en":{"description":"Details","summary":"nested"},
                 "zh_Hant":{"name":"範例","description":"  "}}},
                {"id":"legacy","description":"legacy text","i18n":false}
              ],
              "launcher":{"changelog":"old","changelogEn":"changes","summaryHant":"摘要",
                          "i18n":{"en":{"summary":"Summary"},"zh_Hant":{"changelog":"更新"}}},
              "smapi":{"changelog":"original","changelogHant":"新版"}
            }
            """);
        foreach (var lang in new[] { En, ZhHant, ZhHans })
        {
            HostLocale.SetOverrideForTests(lang);
            var dto = JObject.FromObject(OnlineRegistryService.BuildRegistryStatus(raw, new MirrorEndpoint()));
            var plugin = dto["plugins"]![0]!;
            var launcher = dto["launcher"]!;
            Check((string?)plugin["name"] == (lang == En ? "Sample" : lang == ZhHant ? "範例" : "default"), "Plugin name");
            Check((string?)plugin["description"] == (lang == En ? "Details" : lang == ZhHant ? "說明" : "original"), "Plugin description");
            Check((string?)plugin["summary"] == (lang == En ? "nested" : "fallback"), "Nested precedence");
            Check((string?)dto["plugins"]![1]!["description"] == "legacy text", "Legacy registry");
            Check((string?)launcher["changelog"] == (lang == En ? "changes" : lang == ZhHant ? "更新" : "old"), "Launcher changelog");
            Check((string?)launcher["summary"] == (lang == En ? "Summary" : lang == ZhHant ? "摘要" : ""), "Launcher summary");
            Check((string?)dto["smapi"]!["changelog"] == (lang == ZhHant ? "新版" : "original"), "SMAPI changelog");
        }
    }

    private static void CheckBundledRules()
    {
        using var stream = typeof(HostStrings).Assembly.GetManifestResourceStream("ReSDW.Launcher.mod-compat-baseline.json")!;
        using var reader = new StreamReader(stream);
        // Earlier tests install a synthetic catalog in the temporary launcher directory.
        string raw = reader.ReadToEnd();
        string hash = Convert.ToHexString(SHA256.HashData(Encoding.UTF8.GetBytes(raw)));
        Check(ModCompatService.TryUpdateCacheFromRemote(raw, hash), "Reset test catalog to embedded rules");
        var rules = (JArray)JObject.Parse(raw)["rules"]!;
        HostLocale.SetOverrideForTests(En);
        var scan = ModCompatService.EvaluateScan(new ModScanResponseDto
        {
            Mods = rules.Select(rule => new ModItemDto
            {
                UniqueId = (string)rule["modId"]!,
                Version = (string?)rule["minModVersion"] is { Length: > 0 } version ? version : "1.0.0",
                Enabled = true
            }).ToList()
        }, new Lazy<List<ModFixPluginDto>>(() => [new() { Id = "HeavyModPerfFix", Name = "Heavy Mod", Enabled = true }]));
        foreach (var mod in scan.Mods)
        {
            var rule = mod.Compat ?? throw new InvalidDataException($"No evaluation for {mod.UniqueId}");
            Check(!string.IsNullOrWhiteSpace(rule.Title), $"Missing title for {mod.UniqueId}");
            Check(!Regex.IsMatch($"{rule.Title} {rule.Reason} {rule.Suggestion}", @"[\u3400-\u9fff]"),
                $"Untranslated baseline text for {mod.UniqueId}");
        }
    }

    private static void CheckSettingLabels()
    {
        const string id = "MobileCoopEnhancer";
        var field = JObject.Parse("""
            {"key":"ModMismatchPolicy","title":"模组不一样时怎么处理","default":"Warn",
             "subtitle":"custom text","subtitleEn":"Custom subtitle",
             "options":[{"value":"Warn","label":"弹窗提醒（自己选继续玩还是退出）"},
                        {"value":"Strict","label":"original","i18n":{"en":{"label":"Custom choice"}}}]}
            """);
        foreach (var lang in new[] { ZhHans, ZhHant, En })
        {
            HostLocale.SetOverrideForTests(lang);
            var copy = (JObject)field.DeepClone();
            LocalizedMetadata.LocalizeSetting(copy, id);
            Check((string?)copy["title"] == HostStrings.Get("info.MobileCoopEnhancer.ModMismatchPolicy.title"), "Setting title");
            var warn = copy["options"]![0]!;
            Check((string?)warn["label"] == HostStrings.Get("info.MobileCoopEnhancer.ModMismatchPolicy.Warn"), "Option label");
            Check((string?)copy["default"] == "Warn" && (string?)warn["value"] == "Warn", "Option value unchanged");
            Check((string?)copy["subtitle"] == (lang == En ? "Custom subtitle" : "custom text"), "Setting override");
            Check((string?)copy["options"]![1]!["label"] == (lang == En ? "Custom choice" : "original"), "Option override");
        }
        var custom = JObject.Parse("""{"description":"Author updated this description"}""");
        Check(LocalizedMetadata.PluginText(custom, id, "description") == "Author updated this description", "Keep new author text");
    }

    private static void CheckScreenKeyPresets()
    {
        var rawPresets = new List<JObject>
        {
            JObject.Parse("""
                {
                  "Id": "profile-default",
                  "Name": "默认方案（全部模组）",
                  "Author": "玩家自定义",
                  "Description": "默认内置「表情」与「SMAPI 命令」按钮；可在启动器「屏幕快捷键」页一键扫描已安装模组的快捷键并按需勾选添加。",
                  "Buttons": [
                    {"Id": "builtin-emote", "Label": "表情"},
                    {"Id": "builtin-smapi-cmd", "Label": "命令"},
                    {"Id": "custom-1", "Label": "自定义按钮"}
                  ]
                }
                """),
            JObject.Parse("""
                {
                  "Id": "profile-myfarm",
                  "Name": "MyFarm",
                  "Description": "与模组方案「MyFarm」自动关联",
                  "Buttons": [{"Id": "builtin-smapi-cmd", "Label": "SMAPI 命令"}]
                }
                """)
        };

        foreach (var lang in new[] { ZhHant, En, ZhHans })
        {
            HostLocale.SetOverrideForTests(lang);
            var copy = rawPresets.Select(p => (JObject)p.DeepClone()).ToList();
            ScreenKeyService.LocalizePresetsForDisplay(copy);

            Check((string?)copy[0]["Name"] == HostStrings.Get("profile.default"), $"Default preset name {lang}");
            Check((string?)copy[0]["Author"] == HostStrings.Get("keys.author"), $"Default preset author {lang}");
            Check((string?)copy[0]["Description"] == HostStrings.Get("keys.defaultDescription"), $"Default preset desc {lang}");
            var btns = (JArray)copy[0]["Buttons"]!;
            Check((string?)btns[0]["Label"] == HostStrings.Get("keys.emote"), $"Emote button {lang}");
            Check((string?)btns[1]["Label"] == HostStrings.Get("keys.command"), $"Command button {lang}");
            Check((string?)btns[2]["Label"] == "自定义按钮", $"Preserve custom button {lang}");

            Check((string?)copy[1]["Name"] == "MyFarm", $"Preserve custom profile name {lang}");
            Check((string?)copy[1]["Description"] == HostStrings.Format("keys.linked", "MyFarm"), $"Linked desc {lang}");
            Check((string?)copy[1]["Buttons"]![0]!["Label"] == HostStrings.Get("keys.command"), $"Legacy SMAPI cmd button {lang}");
        }

        // Also verify remote 4.5.2.10 / 0.9.0-beta.8 changelogs fallback without remote i18n
        var fallbackRaw = JObject.Parse($$"""
            {
              "smapi": {"version": "4.5.2.10", "changelog": {{JsonConvert.SerializeObject(HostStrings.Get(ZhHans, "smapi.changelog.4.5.2.10"))}}},
              "launcher": {"version": "0.9.0-beta.8", "versionCode": 107, "changelog": {{JsonConvert.SerializeObject(HostStrings.Get(ZhHans, "launcher.changelog.0.9.0-beta.8"))}}},
              "plugins": []
            }
            """);
        foreach (var lang in new[] { ZhHant, En })
        {
            HostLocale.SetOverrideForTests(lang);
            var dto = JObject.FromObject(OnlineRegistryService.BuildRegistryStatus(fallbackRaw, new MirrorEndpoint()));
            Check((string?)dto["smapi"]!["changelog"] == HostStrings.Get(lang, "smapi.changelog.4.5.2.10"), $"SMAPI changelog fallback {lang}");
            Check((string?)dto["launcher"]!["changelog"] == HostStrings.Get(lang, "launcher.changelog.0.9.0-beta.8"), $"Launcher changelog fallback {lang}");
        }
    }

    private static void CheckCatalog()
    {
        const string raw = """
            {"schemaVersion":1,"version":"2099.12.01","rules":[
              {"modId":"example","status":"incompatible","severity":"critical","title":"original",
               "reason":"default","reasonHant":"原因","suggestion":"default action","suggestionEn":"Fix",
               "i18n":{"en":{"reason":"Why"},"zh_Hant":{"suggestion":"建議"}}},
              {"modId":"legacy","status":"needs_patch","severity":"warn","reason":"legacy text",
               "recommendedPlugins":["SmartSaveBackup"]}
            ]}
            """;
        string hash = Convert.ToHexString(SHA256.HashData(Encoding.UTF8.GetBytes(raw)));
        Check(ModCompatService.TryUpdateCacheFromRemote(raw, hash), "Load optional catalog fields");
        foreach (var lang in new[] { ZhHans, ZhHant, En })
        {
            HostLocale.SetOverrideForTests(lang);
            var scan = ModCompatService.EvaluateScan(new ModScanResponseDto
            {
                Mods = [new() { UniqueId = "example" }, new() { UniqueId = "legacy" }]
            }, new Lazy<List<ModFixPluginDto>>(() => []));
            var rule = scan.Mods[0].Compat!;
            Check(rule.Title == "original", "Default title");
            Check(rule.Reason == (lang == En ? "Why" : lang == ZhHant ? "原因" : "default"), "Catalog reason");
            Check(rule.Suggestion == (lang == En ? "Fix" : lang == ZhHant ? "建議" : "default action"), "Catalog suggestion");
            var legacy = scan.Mods[1].Compat!;
            Check(legacy.Reason == "legacy text" && legacy.Plugins.Single().PluginName == HostStrings.Get("plugin.SmartSaveBackup"),
                "Legacy fields and live patch names");
        }
    }
}
