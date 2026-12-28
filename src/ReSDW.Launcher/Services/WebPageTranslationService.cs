using System.Collections.Concurrent;
using System.Net;
using System.Text;
using System.Text.RegularExpressions;
using Newtonsoft.Json.Linq;
using ReSDW.Launcher.Core;
using ReSDW.Launcher.Localization;

namespace ReSDW.Launcher.Services;

/// <summary>
/// Lightweight on-demand web page text translator for Chinese (Simplified) users in the built-in Mod browser.
/// Uses an instant local Nexus Mods glossary first, then prioritizes mainland China directly-reachable
/// translation endpoints (Youdao Mobile -> MyMemory -> Google clients5 fallback) with per-engine cooldowns.
/// </summary>
public static class WebPageTranslationService
{
    private const int MaxCacheEntries = 2000;
    private const string MobileUa = "Mozilla/5.0 (Linux; Android 15) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Mobile Safari/537.36";

    private static readonly Regex YoudaoListRegex = new(@"<ul\s+id=""translateResult""[^>]*>(.*?)</ul>", RegexOptions.Singleline | RegexOptions.IgnoreCase | RegexOptions.Compiled);
    private static readonly Regex YoudaoItemRegex = new(@"<li[^>]*>(.*?)</li>", RegexOptions.Singleline | RegexOptions.IgnoreCase | RegexOptions.Compiled);

    private static readonly HttpClient Http = new(new SocketsHttpHandler
    {
        PooledConnectionLifetime = TimeSpan.FromMinutes(3),
        AutomaticDecompression = DecompressionMethods.All
    })
    {
        Timeout = TimeSpan.FromSeconds(15)
    };

    private static readonly ConcurrentDictionary<string, string> Cache = new(StringComparer.Ordinal);
    private static DateTime _youdaoCooldownUtc = DateTime.MinValue;
    private static DateTime _myMemoryCooldownUtc = DateTime.MinValue;
    private static DateTime _google5CooldownUtc = DateTime.MinValue;

    private static readonly Dictionary<string, (string Hans, string Hant)> NexusGlossary = new(StringComparer.OrdinalIgnoreCase)
    {
        ["Description"] = ("简介", "簡介"),
        ["Files"] = ("文件", "檔案"),
        ["Images"] = ("图片", "圖片"),
        ["Videos"] = ("视频", "影片"),
        ["Posts"] = ("评论", "評論"),
        ["Forum"] = ("论坛", "論壇"),
        ["Bugs"] = ("问题反馈", "問題回報"),
        ["Logs"] = ("日志", "日誌"),
        ["Stats"] = ("统计", "統計"),
        ["Requirements"] = ("前置需求", "前置需求"),
        ["Changelogs"] = ("更新日志", "更新日誌"),
        ["Changelog"] = ("更新日志", "更新日誌"),
        ["Main files"] = ("主要文件", "主要檔案"),
        ["Optional files"] = ("可选文件", "可選檔案"),
        ["Miscellaneous files"] = ("其他文件", "其他檔案"),
        ["Old files"] = ("旧版文件", "舊版檔案"),
        ["Update files"] = ("更新文件", "更新檔案"),
        ["Manual download"] = ("手动下载", "手動下載"),
        ["Mod manager download"] = ("管理器下载", "管理器下載"),
        ["Slow download"] = ("慢速下载", "慢速下載"),
        ["Fast download"] = ("高速下载", "高速下載"),
        ["Download"] = ("下载", "下載"),
        ["Preview file contents"] = ("预览文件内容", "預覽檔案內容"),
        ["Endorsements"] = ("点赞", "點讚"),
        ["Unique DLs"] = ("独立下载", "獨立下載"),
        ["Total DLs"] = ("总下载", "總下載"),
        ["Total views"] = ("总浏览", "總瀏覽"),
        ["Version"] = ("版本", "版本"),
        ["Last updated"] = ("最后更新", "最後更新"),
        ["Original upload"] = ("首次上传", "首次上傳"),
        ["Uploaded by"] = ("上传者", "上傳者"),
        ["Created by"] = ("作者", "作者"),
        ["Virus scan"] = ("病毒扫描", "病毒掃描"),
        ["Safe to use"] = ("安全可用", "安全可用"),
        ["Nexus requirements"] = ("Nexus 前置模组", "Nexus 前置模組"),
        ["Off-site requirements"] = ("站外前置需求", "站外前置需求"),
        ["Mods requiring this file"] = ("依赖此文件的模组", "依賴此檔案的模組"),
        ["Permissions and credits"] = ("权限与致谢", "權限與致謝"),
        ["Translations"] = ("翻译", "翻譯"),
        ["Mirrors"] = ("镜像", "鏡像"),
        ["Search"] = ("搜索", "搜尋"),
        ["Filter"] = ("筛选", "篩選"),
        ["Sort by"] = ("排序", "排序"),
        ["Trending"] = ("热门", "熱門"),
        ["Popular (30 days)"] = ("近30天热门", "近30天熱門"),
        ["Popular (all time)"] = ("历史热门", "歷史熱門"),
        ["New today"] = ("今日新增", "今日新增"),
        ["New this week"] = ("本周新增", "本週新增"),
        ["Recently updated"] = ("最近更新", "最近更新"),
        ["Log in"] = ("登录", "登入"),
        ["Sign in"] = ("登录", "登入"),
        ["Register"] = ("注册", "註冊"),
        ["Sign out"] = ("退出登录", "登出"),
        ["Mods"] = ("模组", "模組"),
        ["Collections"] = ("合集", "合集"),
        ["Media"] = ("媒体", "媒體"),
        ["Community"] = ("社区", "社群"),
        ["Support"] = ("支持", "支援"),
        ["About this mod"] = ("关于此模组", "關於此模組"),
        ["File size"] = ("文件大小", "檔案大小"),
        ["Date uploaded"] = ("上传日期", "上傳日期"),
        ["Unique downloads"] = ("独立下载", "獨立下載"),
        ["Total downloads"] = ("总下载", "總下載"),
        ["Choose download type"] = ("选择下载方式", "選擇下載方式"),
        ["Free"] = ("免费", "免費"),
        ["Premium"] = ("会员", "會員"),
        ["Back to files"] = ("返回文件列表", "返回檔案列表"),
        ["Show more"] = ("展开更多", "展開更多"),
        ["Show less"] = ("收起", "收起"),
        ["Read more"] = ("阅读更多", "閱讀更多"),
        ["View all"] = ("查看全部", "檢視全部")
    };

    public static async Task<Dictionary<string, string>> TranslateModConfigKeysAsync(
        IReadOnlyList<string> keys,
        CancellationToken ct = default)
    {
        var result = new Dictionary<string, string>(StringComparer.Ordinal);
        if (keys.Count == 0) return result;

        var uniqueKeys = keys.Where(k => !string.IsNullOrWhiteSpace(k)).Distinct(StringComparer.Ordinal).ToList();
        if (uniqueKeys.Count == 0) return result;

        var readable = uniqueKeys.Select(HumanizeConfigKey).ToList();
        string[] translated = await TranslateBatchAsync(readable, ct);

        for (int i = 0; i < uniqueKeys.Count && i < translated.Length; i++)
        {
            string t = (translated[i] ?? string.Empty).Trim();
            if (!string.IsNullOrEmpty(t)
                && !t.Equals(uniqueKeys[i], StringComparison.OrdinalIgnoreCase)
                && !t.Equals(readable[i], StringComparison.OrdinalIgnoreCase))
            {
                result[uniqueKeys[i]] = t;
            }
        }
        return result;
    }

    private static string HumanizeConfigKey(string key)
    {
        string spaced = Regex.Replace(key, @"[_\-\.]+", " ");
        spaced = Regex.Replace(spaced, @"([a-z0-9])([A-Z])", "$1 $2");
        spaced = Regex.Replace(spaced, @"([A-Z]+)([A-Z][a-z])", "$1 $2");
        return Regex.Replace(spaced, @"\s+", " ").Trim();
    }

    public static async Task<string[]> TranslateBatchAsync(IReadOnlyList<string> texts, CancellationToken ct = default)
    {
        int n = texts.Count;
        if (n == 0) return [];

        bool traditional = HostLocale.Current == HostLanguage.ZhHant;
        string edgeTarget = traditional ? "zh-Hant" : "zh-Hans";
        string googleTarget = traditional ? "zh-TW" : "zh-CN";

        var results = new string[n];
        var pendingIndices = new List<int>();
        var pendingTexts = new List<string>();

        for (int i = 0; i < n; i++)
        {
            string raw = texts[i] ?? string.Empty;
            string trimmed = raw.Trim();
            if (string.IsNullOrEmpty(trimmed))
            {
                results[i] = raw;
                continue;
            }

            if (NexusGlossary.TryGetValue(trimmed, out var gloss))
            {
                results[i] = PreserveOuterWhitespace(raw, traditional ? gloss.Hant : gloss.Hans);
                continue;
            }

            string cacheKey = $"{edgeTarget}:{trimmed}";
            if (Cache.TryGetValue(cacheKey, out var cached))
            {
                results[i] = PreserveOuterWhitespace(raw, cached);
                continue;
            }

            pendingIndices.Add(i);
            pendingTexts.Add(trimmed);
        }

        if (pendingTexts.Count == 0)
            return results;

        string[]? translated = null;
        DateTime now = DateTime.UtcNow;

        // 1. Primary: Youdao Mobile (directly reachable in mainland China, ~350ms batch multi-line)
        if (now >= _youdaoCooldownUtc)
        {
            try
            {
                using var tCts = CancellationTokenSource.CreateLinkedTokenSource(ct);
                tCts.CancelAfter(TimeSpan.FromSeconds(7));
                translated = await TranslateWithYoudaoAsync(pendingTexts, tCts.Token);
            }
            catch (Exception ex) when (!ct.IsCancellationRequested)
            {
                _youdaoCooldownUtc = DateTime.UtcNow.AddMinutes(2);
                PathsConfig.AppendLauncherLog($"WebTranslate Youdao failed: {ex.Message}");
            }
        }

        // 2. Fallback: MyMemory (directly reachable in mainland China without proxy)
        if ((translated == null || translated.Length != pendingTexts.Count) && DateTime.UtcNow >= _myMemoryCooldownUtc)
        {
            try
            {
                using var tCts = CancellationTokenSource.CreateLinkedTokenSource(ct);
                tCts.CancelAfter(TimeSpan.FromSeconds(10));
                translated = await TranslateWithMyMemoryAsync(pendingTexts, googleTarget, tCts.Token);
            }
            catch (Exception ex) when (!ct.IsCancellationRequested)
            {
                _myMemoryCooldownUtc = DateTime.UtcNow.AddMinutes(3);
                PathsConfig.AppendLauncherLog($"WebTranslate MyMemory failed: {ex.Message}");
            }
        }

        // 3. Fallback: Google clients5 batch endpoint (for proxied / overseas networks)
        if ((translated == null || translated.Length != pendingTexts.Count) && DateTime.UtcNow >= _google5CooldownUtc)
        {
            try
            {
                using var tCts = CancellationTokenSource.CreateLinkedTokenSource(ct);
                tCts.CancelAfter(TimeSpan.FromSeconds(6));
                translated = await TranslateWithGoogleClients5Async(pendingTexts, googleTarget, tCts.Token);
            }
            catch (Exception ex) when (!ct.IsCancellationRequested)
            {
                _google5CooldownUtc = DateTime.UtcNow.AddMinutes(2);
                PathsConfig.AppendLauncherLog($"WebTranslate Google5 failed: {ex.Message}");
            }
        }

        if (translated == null || translated.Length != pendingTexts.Count)
            throw new InvalidOperationException("Translation service unavailable.");

        if (Cache.Count > MaxCacheEntries)
            Cache.Clear();

        for (int k = 0; k < pendingIndices.Count; k++)
        {
            int idx = pendingIndices[k];
            string src = pendingTexts[k];
            string dst = string.IsNullOrWhiteSpace(translated[k]) ? src : translated[k].Trim();
            Cache[$"{edgeTarget}:{src}"] = dst;
            results[idx] = PreserveOuterWhitespace(texts[idx] ?? string.Empty, dst);
        }

        return results;
    }

    private static async Task<string[]?> TranslateWithYoudaoAsync(IReadOnlyList<string> texts, CancellationToken ct)
    {
        // Collapse internal newlines so each item maps 1-to-1 to a single output line.
        var singleLines = new string[texts.Count];
        for (int i = 0; i < texts.Count; i++)
            singleLines[i] = texts[i].Replace('\r', ' ').Replace('\n', ' ').Trim();

        string joined = string.Join('\n', singleLines);
        string body = $"inputtext={Uri.EscapeDataString(joined)}&type=EN2ZH_CN";

        using var req = new HttpRequestMessage(HttpMethod.Post, "https://m.youdao.com/translate")
        {
            Content = new StringContent(body, Encoding.UTF8, "application/x-www-form-urlencoded")
        };
        req.Headers.TryAddWithoutValidation("User-Agent", MobileUa);
        req.Headers.TryAddWithoutValidation("Referer", "https://m.youdao.com/translate");

        using var resp = await Http.SendAsync(req, ct);
        resp.EnsureSuccessStatusCode();

        byte[] rawBytes = await resp.Content.ReadAsByteArrayAsync(ct);
        string html = Encoding.UTF8.GetString(rawBytes);
        var ulMatch = YoudaoListRegex.Match(html);
        if (!ulMatch.Success) return null;

        var lines = new List<string>(texts.Count);
        foreach (Match m in YoudaoItemRegex.Matches(ulMatch.Groups[1].Value))
        {
            string decoded = WebUtility.HtmlDecode(m.Groups[1].Value).Replace("\r\n", "\n").Replace('\r', '\n');
            foreach (string part in decoded.Split('\n'))
            {
                string trimmed = part.Trim();
                if (trimmed.Length > 0)
                    lines.Add(trimmed);
            }
        }

        if (lines.Count == texts.Count)
            return lines.ToArray();

        // If Youdao merged/split a line in a multi-line batch, split into smaller chunks so nothing is dropped.
        if (texts.Count > 1)
        {
            int mid = texts.Count / 2;
            var leftTask = TranslateWithYoudaoAsync(texts.Take(mid).ToList(), ct);
            var rightTask = TranslateWithYoudaoAsync(texts.Skip(mid).ToList(), ct);
            await Task.WhenAll(leftTask, rightTask);
            var left = leftTask.Result;
            var right = rightTask.Result;
            if (left != null && right != null)
                return [.. left, .. right];
        }
        else if (lines.Count > 0)
        {
            return [string.Join(" ", lines)];
        }

        return null;
    }

    private static async Task<string[]?> TranslateWithGoogleClients5Async(IReadOnlyList<string> texts, string targetLang, CancellationToken ct)
    {
        string url = $"https://clients5.google.com/translate_a/t?client=dict-chrome-ex&sl=auto&tl={Uri.EscapeDataString(targetLang)}";
        var formSb = new StringBuilder();
        for (int i = 0; i < texts.Count; i++)
        {
            if (i > 0) formSb.Append('&');
            formSb.Append("q=").Append(Uri.EscapeDataString(texts[i]));
        }

        using var req = new HttpRequestMessage(HttpMethod.Post, url)
        {
            Content = new StringContent(formSb.ToString(), Encoding.UTF8, "application/x-www-form-urlencoded")
        };
        req.Headers.TryAddWithoutValidation("User-Agent", MobileUa);

        using var resp = await Http.SendAsync(req, ct);
        resp.EnsureSuccessStatusCode();

        string json = await resp.Content.ReadAsStringAsync(ct);
        var arr = JArray.Parse(json);
        if (arr.Count != texts.Count) return null;

        var output = new string[texts.Count];
        for (int i = 0; i < arr.Count; i++)
        {
            var token = arr[i];
            if (token is JArray pair && pair.Count > 0)
                output[i] = pair[0]?.ToString() ?? texts[i];
            else
                output[i] = token?.ToString() ?? texts[i];
        }
        return output;
    }

    private static async Task<string[]?> TranslateWithMyMemoryAsync(IReadOnlyList<string> texts, string targetLang, CancellationToken ct)
    {
        // MyMemory is directly reachable in mainland China without proxy; translate in small concurrent fan-out.
        var output = new string[texts.Count];
        using var gate = new SemaphoreSlim(4, 4);
        int succeeded = 0;

        var tasks = new Task[texts.Count];
        for (int i = 0; i < texts.Count; i++)
        {
            int idx = i;
            tasks[idx] = Task.Run(async () =>
            {
                await gate.WaitAsync(ct);
                try
                {
                    string q = texts[idx];
                    if (q.Length > 480) q = q[..480];
                    string url = $"https://api.mymemory.translated.net/get?q={Uri.EscapeDataString(q)}&langpair=en|{Uri.EscapeDataString(targetLang)}";
                    using var req = new HttpRequestMessage(HttpMethod.Get, url);
                    req.Headers.TryAddWithoutValidation("User-Agent", MobileUa);
                    using var resp = await Http.SendAsync(req, ct);
                    resp.EnsureSuccessStatusCode();

                    string json = await resp.Content.ReadAsStringAsync(ct);
                    var obj = JObject.Parse(json);
                    int status = obj["responseStatus"]?.Value<int>() ?? 0;
                    string? dst = obj["responseData"]?["translatedText"]?.ToString();
                    if (status == 200 && !string.IsNullOrWhiteSpace(dst) && !dst.Contains("MYMEMORY WARNING", StringComparison.OrdinalIgnoreCase))
                    {
                        output[idx] = dst.Trim();
                        Interlocked.Increment(ref succeeded);
                    }
                    else
                    {
                        output[idx] = texts[idx];
                    }
                }
                catch
                {
                    output[idx] = texts[idx];
                }
                finally
                {
                    gate.Release();
                }
            }, ct);
        }

        await Task.WhenAll(tasks);
        return succeeded > 0 ? output : null;
    }

    private static string PreserveOuterWhitespace(string original, string translated)
    {
        int lead = 0;
        while (lead < original.Length && char.IsWhiteSpace(original[lead])) lead++;
        int trail = 0;
        while (trail < original.Length - lead && char.IsWhiteSpace(original[original.Length - 1 - trail])) trail++;
        if (lead == 0 && trail == 0) return translated;
        return original[..lead] + translated + original[(original.Length - trail)..];
    }
}
