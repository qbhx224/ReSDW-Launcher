using System.Globalization;
using Newtonsoft.Json;

namespace ReSDW.Launcher.Localization;

public static class HostStrings
{
    private static readonly Dictionary<HostLanguage, Dictionary<string, string>> Tables =
        Enum.GetValues<HostLanguage>().ToDictionary(language => language, Load);

    // Baseline rules share many phrases. Match the field and its exact source
    // text, so an updated remote rule never inherits an obsolete warning.
    private static readonly Dictionary<(string Field, string Source), string> RuleKeys =
        Tables[HostLanguage.ZhHans]
            .Where(pair => pair.Key.StartsWith("rule.", StringComparison.Ordinal))
            .GroupBy(pair => (pair.Key.Split('.')[1], pair.Value))
            .ToDictionary(group => group.Key, group => group.First().Key);

    internal static string? RuleKey(string field, string source) =>
        RuleKeys.GetValueOrDefault((field, source));

    private static Dictionary<string, string> Load(HostLanguage language)
    {
        string resource = $"ReSDW.Launcher.Localization.host_{HostLocale.Code(language)}.json";
        using var stream = typeof(HostStrings).Assembly.GetManifestResourceStream(resource);
        if (stream == null) return new();
        using var reader = new StreamReader(stream);
        try
        {
            return JsonConvert.DeserializeObject<Dictionary<string, string>>(reader.ReadToEnd()) ?? new();
        }
        catch (JsonException)
        {
            return new();
        }
    }

    public static string Get(string key) => Get(HostLocale.Current, key);

    public static string Get(HostLanguage language, string key)
    {
        if (Tables.TryGetValue(language, out var table) && table.TryGetValue(key, out var value)
            && !string.IsNullOrWhiteSpace(value)) return value;
        return Tables[HostLanguage.ZhHans].GetValueOrDefault(key) ?? key;
    }

    public static string Format(string key, params object?[] args) => Format(HostLocale.Current, key, args);

    public static string Format(HostLanguage language, string key, params object?[] args)
    {
        string template = Get(language, key);
        try
        {
            var culture = CultureInfo.GetCultureInfo(language switch
            {
                HostLanguage.ZhHans => "zh-CN",
                HostLanguage.ZhHant => "zh-TW",
                _ => "en-US"
            });
            return string.Format(culture, template, args ?? []);
        }
        catch (FormatException)
        {
            return template;
        }
    }
}
