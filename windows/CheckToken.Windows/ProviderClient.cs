using System.Globalization;
using System.Net;
using System.Net.Http;
using System.Net.Http.Headers;
using System.Text.Json;

namespace CheckToken.Windows;

public sealed class ProviderClient
{
    private static readonly HttpClient Http = new() { Timeout = TimeSpan.FromSeconds(25) };

    public async Task<ProviderResponse> FetchAsync(AccountRecord account, string secret, CancellationToken cancellationToken = default)
    {
        return account.Provider switch
        {
            "MiniMax" => await FetchMiniMaxAsync(account, secret, cancellationToken),
            "小米 MiMo" when account.Kind == "TokenPlan" => await FetchMiMoPlanAsync(secret, cancellationToken),
            "小米 MiMo" => await FetchMiMoAsync(secret, cancellationToken),
            "DeepSeek" => await FetchDeepSeekAsync(secret, cancellationToken),
            _ => throw new InvalidOperationException("不支持的平台")
        };
    }

    private static async Task<ProviderResponse> FetchMiniMaxAsync(AccountRecord account, string secret, CancellationToken ct)
    {
        if (account.Kind != "TokenPlan") throw new InvalidOperationException("MiniMax 当前只支持 M Plan Key 查询");
        var host = account.Region == "China" ? "api.minimaxi.com" : "api.minimax.io";
        using var root = await GetAsync($"https://{host}/backend/account/token_plan/remains_percent", secret, ct);
        if (root.RootElement.TryGetProperty("base_resp", out var response) && GetNumber(response, "status_code") is double code && code != 0)
            throw new InvalidOperationException(code is 1004 or 1016 ? "API Key 无效或已失效" : $"MiniMax 返回状态 {code}");
        if (!root.RootElement.TryGetProperty("model_remains", out var models) || models.ValueKind != JsonValueKind.Array)
            throw new InvalidOperationException("MiniMax 响应中没有套餐窗口字段");
        var metrics = new List<MetricRecord>();
        foreach (var model in models.EnumerateArray())
        {
            var name = GetString(model, "model_name") ?? "套餐";
            AddWindow(model, metrics, name, "current_interval", "5 小时窗口", "current_interval_status", "current_interval_end_time", "current_interval_remains_time");
            AddWindow(model, metrics, name, "current_weekly", "周窗口", "current_weekly_status", "current_weekly_end_time", "current_weekly_remains_time");
        }
        if (metrics.Count == 0) throw new InvalidOperationException("MiniMax 响应结构中没有可识别的套餐窗口");
        return new(metrics);
    }

    private static void AddWindow(JsonElement model, List<MetricRecord> metrics, string name, string prefix, string label, string statusField, string resetField, string durationField)
    {
        var status = GetNumber(model, statusField);
        var duration = GetNumber(model, durationField);
        var reset = GetDate(model, resetField) ?? (duration is double milliseconds ? DateTimeOffset.Now.AddMilliseconds(milliseconds) : null);
        if (status == 3)
        {
            metrics.Add(new() { Title = $"{name} · {label}", DisplayValue = "无限制", Unit = "", ResetAt = reset });
            return;
        }
        var total = ParsePercent(model, $"{prefix}_total_percent");
        var used = ParsePercent(model, $"{prefix}_used_percent");
        if (total is > 0 && used is not null)
            metrics.Add(new() { Title = $"{name} · {label}", Value = Math.Max(0, total.Value - used.Value), Unit = "%", ResetAt = reset });
    }

    private static double? ParsePercent(JsonElement root, string field)
    {
        if (!root.TryGetProperty(field, out var value)) return null;
        var raw = value.ValueKind == JsonValueKind.String ? value.GetString() : value.ToString();
        return double.TryParse(raw?.Trim().TrimEnd('%'), NumberStyles.Float, CultureInfo.InvariantCulture, out var number) ? number : null;
    }

    private static async Task<ProviderResponse> FetchMiMoAsync(string secret, CancellationToken ct)
    {
        if (!secret.StartsWith("sk-", StringComparison.Ordinal)) throw new InvalidOperationException("MiMo 普通账号需要 sk- Key");
        using var root = await GetAsync("https://api.xiaomimimo.com/v1/platform/balance", secret, ct);
        if (!root.RootElement.TryGetProperty("balance_infos", out var balances) || balances.ValueKind != JsonValueKind.Array)
            throw new InvalidOperationException("MiMo 余额响应格式暂不支持");
        var metrics = balances.EnumerateArray().Select(item => new MetricRecord
        {
            Title = "账户可用余额",
            Value = Math.Max(0, (GetNumber(item, "total_available") ?? 0) - (GetNumber(item, "frozen_balance") ?? 0)),
            Unit = GetString(item, "currency") ?? ""
        }).ToList();
        if (metrics.Count == 0) throw new InvalidOperationException("MiMo 没有返回可用余额");
        return new(metrics);
    }

    private static async Task<ProviderResponse> FetchMiMoPlanAsync(string secret, CancellationToken ct)
    {
        if (!secret.StartsWith("tp-", StringComparison.Ordinal)) throw new InvalidOperationException("MiMo Token Plan Key 应以 tp- 开头");
        using var root = await GetAsync("https://token-plan-cn.xiaomimimo.com/v1/platform/token_plan", secret, ct);
        if (!root.RootElement.TryGetProperty("quota", out var quota)) throw new InvalidOperationException("MiMo Token Plan 响应格式暂不支持");
        var remaining = GetNumber(quota, "remaining_credits") ?? throw new InvalidOperationException("缺少套餐剩余积分");
        var used = GetNumber(quota, "used_credits") ?? 0;
        var total = GetNumber(quota, "total_credits") ?? remaining + used;
        var reset = root.RootElement.TryGetProperty("period", out var period) ? GetDate(period, "end_at") : null;
        return new([new() { Title = "Token Plan 积分余量", Value = remaining, Unit = $"积分（已用 {used:N0}/{total:N0}）", ResetAt = reset }]);
    }

    private static async Task<ProviderResponse> FetchDeepSeekAsync(string secret, CancellationToken ct)
    {
        using var root = await GetAsync("https://api.deepseek.com/user/balance", secret, ct);
        if (!root.RootElement.TryGetProperty("balance_infos", out var balances) || balances.ValueKind != JsonValueKind.Array)
            throw new InvalidOperationException("DeepSeek 余额响应格式暂不支持");
        var metrics = balances.EnumerateArray().Where(item => GetNumber(item, "total_balance") is not null).Select(item => new MetricRecord
        {
            Title = "账户余额",
            Value = GetNumber(item, "total_balance")!.Value,
            Unit = GetString(item, "currency") ?? ""
        }).ToList();
        if (metrics.Count == 0) throw new InvalidOperationException("DeepSeek 没有返回账户余额");
        return new(metrics);
    }

    private static async Task<JsonDocument> GetAsync(string url, string secret, CancellationToken ct)
    {
        using var request = new HttpRequestMessage(HttpMethod.Get, url);
        request.Headers.Authorization = new AuthenticationHeaderValue("Bearer", secret);
        request.Headers.Accept.Add(new MediaTypeWithQualityHeaderValue("application/json"));
        using var response = await Http.SendAsync(request, HttpCompletionOption.ResponseHeadersRead, ct);
        if (response.StatusCode == HttpStatusCode.Unauthorized) throw new InvalidOperationException("API Key 无效或已失效");
        if (response.StatusCode == HttpStatusCode.Forbidden) throw new InvalidOperationException("API Key 没有查询权限");
        if ((int)response.StatusCode == 429) throw new InvalidOperationException("平台限流，请稍后重试");
        if (!response.IsSuccessStatusCode) throw new InvalidOperationException($"平台暂时不可用（HTTP {(int)response.StatusCode}）");
        await using var stream = await response.Content.ReadAsStreamAsync(ct);
        return await JsonDocument.ParseAsync(stream, cancellationToken: ct);
    }

    private static string? GetString(JsonElement root, string key) => root.TryGetProperty(key, out var value) && value.ValueKind == JsonValueKind.String ? value.GetString() : null;

    private static double? GetNumber(JsonElement root, string key)
    {
        if (!root.TryGetProperty(key, out var value)) return null;
        if (value.ValueKind == JsonValueKind.Number && value.TryGetDouble(out var number)) return number;
        return value.ValueKind == JsonValueKind.String && double.TryParse(value.GetString(), NumberStyles.Float, CultureInfo.InvariantCulture, out var parsed) ? parsed : null;
    }

    private static DateTimeOffset? GetDate(JsonElement root, string key)
    {
        if (!root.TryGetProperty(key, out var value)) return null;
        if (value.ValueKind == JsonValueKind.Number && value.TryGetInt64(out var epoch))
        {
            if (epoch <= 0) return null;
            return epoch > 10_000_000_000 ? DateTimeOffset.FromUnixTimeMilliseconds(epoch) : DateTimeOffset.FromUnixTimeSeconds(epoch);
        }
        return value.ValueKind == JsonValueKind.String && DateTimeOffset.TryParse(value.GetString(), CultureInfo.InvariantCulture, DateTimeStyles.AssumeUniversal, out var date) ? date : null;
    }
}
