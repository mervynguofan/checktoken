using System.IO;
using System.Security.Cryptography;
using System.Text.Json;

namespace CheckToken.Windows;

public sealed class AccountStore
{
    private static readonly JsonSerializerOptions JsonOptions = new() { WriteIndented = true };
    private readonly string _directory = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "CheckToken");
    private string AccountsPath => Path.Combine(_directory, "accounts.json");
    private string SettingsPath => Path.Combine(_directory, "settings.json");
    private AppSettings _settings = new();

    public bool AutoRefresh { get => _settings.AutoRefresh; set => _settings.AutoRefresh = value; }
    public int IntervalMinutes { get => _settings.IntervalMinutes; set => _settings.IntervalMinutes = value; }

    public AccountStore()
    {
        Directory.CreateDirectory(_directory);
        try { _settings = JsonSerializer.Deserialize<AppSettings>(File.ReadAllText(SettingsPath)) ?? new(); }
        catch (IOException) { }
        catch (JsonException) { }
    }

    public List<AccountRecord> LoadAccounts()
    {
        try { return JsonSerializer.Deserialize<List<AccountRecord>>(File.ReadAllText(AccountsPath)) ?? []; }
        catch (IOException) { return []; }
        catch (JsonException) { return []; }
    }

    public void SaveAccounts(IEnumerable<AccountRecord> accounts)
    {
        Directory.CreateDirectory(_directory);
        File.WriteAllText(AccountsPath, JsonSerializer.Serialize(accounts, JsonOptions));
        File.WriteAllText(SettingsPath, JsonSerializer.Serialize(_settings, JsonOptions));
    }

    public string Protect(string value)
    {
        var bytes = System.Text.Encoding.UTF8.GetBytes(value);
        return Convert.ToBase64String(ProtectedData.Protect(bytes, null, DataProtectionScope.CurrentUser));
    }

    public string Unprotect(string value)
    {
        var bytes = ProtectedData.Unprotect(Convert.FromBase64String(value), null, DataProtectionScope.CurrentUser);
        return System.Text.Encoding.UTF8.GetString(bytes);
    }

    private sealed class AppSettings
    {
        public bool AutoRefresh { get; set; } = true;
        public int IntervalMinutes { get; set; } = 15;
    }
}
