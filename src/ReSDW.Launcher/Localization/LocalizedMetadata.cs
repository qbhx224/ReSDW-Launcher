using Newtonsoft.Json.Linq;

namespace ReSDW.Launcher.Localization;

internal static class LocalizedMetadata
{
    // Resolve individual fields on read. Cached catalogs keep the original language variants.
    public static string Text(JObject item, string field, string fallback = "", string? defaultKey = null)
    {
        var language = HostLocale.Current;
        var translations = item["i18n"] as JObject;
        var localized = translations?[HostLocale.Code(language)] as JObject;
        if (NonEmpty(localized?[field]) is { } nested) return nested;

        string suffix = language switch
        {
            HostLanguage.ZhHant => "Hant",
            HostLanguage.En => "En",
            _ => "Hans"
        };
        if (NonEmpty(item[field + suffix]) is { } flat) return flat;

        string original = item[field]?.ToString() ?? fallback;
        if (defaultKey != null && original == HostStrings.Get(HostLanguage.ZhHans, defaultKey))
            return HostStrings.Get(language, defaultKey);
        return original;
    }

    internal static string PluginText(JObject item, string id, string field, string fallback = "")
    {
        var key = field == "name" && item[field]?.ToString() == HostStrings.Get(HostLanguage.ZhHans, $"plugin.{id}")
            ? $"plugin.{id}"
            : $"info.{id}.{field}";
        return Text(item, field, fallback, key);
    }

    // Only edit the copy sent to the UI. Keys, option values and defaults are persisted as-is.
    internal static void LocalizeSetting(JObject setting, string id)
    {
        string prefix = $"info.{id}.{setting["key"]}";
        foreach (string field in new[] { "title", "subtitle", "unit" })
        {
            if (setting[field]?.Type != JTokenType.String) continue;
            string key = field == "unit" ? $"info.unit.{setting[field]}" : $"{prefix}.{field}";
            setting[field] = Text(setting, field, defaultKey: key);
        }
        if (setting["options"] is JArray options)
            foreach (var option in options.OfType<JObject>())
                if (option["label"]?.Type == JTokenType.String)
                    option["label"] = Text(option, "label", defaultKey: $"{prefix}.{option["value"]}");
    }

    private static string? NonEmpty(JToken? token) =>
        token is JValue { Value: string text } && !string.IsNullOrWhiteSpace(text) ? text : null;
}
