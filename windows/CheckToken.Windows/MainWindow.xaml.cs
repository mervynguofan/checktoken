using System.Collections.ObjectModel;
using System.ComponentModel;
using System.IO;
using System.Runtime.CompilerServices;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Threading;

namespace CheckToken.Windows;

public partial class MainWindow : Window
{
    private readonly AccountStore _store = new();
    private readonly ProviderClient _client = new();
    private readonly DispatcherTimer _timer = new();
    public ObservableCollection<AccountRecord> Accounts { get; } = [];
    private bool _loadingSettings;

    public MainWindow()
    {
        InitializeComponent();
        AccountsList.ItemsSource = Accounts;
        _loadingSettings = true;
        AutoRefreshToggle.IsChecked = _store.AutoRefresh;
        IntervalBox.SelectedIndex = _store.IntervalMinutes switch { 30 => 1, 60 => 2, 180 => 3, _ => 0 };
        _loadingSettings = false;
        foreach (var account in _store.LoadAccounts()) Accounts.Add(account);
        UpdateSummary();
        _timer.Tick += async (_, _) => await RefreshAllAsync();
        ConfigureTimer();
        Loaded += async (_, _) => { if (Accounts.Count > 0) await RefreshAllAsync(); };
        Closing += (_, _) => { _timer.Stop(); _store.SaveAccounts(Accounts); };
    }

    private void UpdateSummary()
    {
        AccountCount.Text = Accounts.Count.ToString();
        HealthText.Text = Accounts.Count == 0 ? "等待添加" : Accounts.Any(x => x.LastError is not null) ? "需要检查" : "监控中";
        EmptyState.Visibility = Accounts.Count == 0 ? Visibility.Visible : Visibility.Collapsed;
        AccountsList.Visibility = Accounts.Count == 0 ? Visibility.Collapsed : Visibility.Visible;
        foreach (var account in Accounts) account.RefreshDisplay();
    }

    private void ConfigureTimer()
    {
        _timer.Stop();
        if (AutoRefreshToggle.IsChecked == true)
        {
            _timer.Interval = TimeSpan.FromMinutes(_store.IntervalMinutes);
            _timer.Start();
        }
    }

    private async Task RefreshAllAsync()
    {
        if (Accounts.Count == 0) return;
        SyncStatus.Text = "正在刷新…";
        foreach (var account in Accounts) await RefreshAccountAsync(account);
        _store.SaveAccounts(Accounts);
        UpdateSummary();
        SyncStatus.Text = $"最近同步 {DateTime.Now:HH:mm}";
    }

    private async Task RefreshAccountAsync(AccountRecord account)
    {
        try
        {
            var secret = _store.Unprotect(account.ProtectedKey);
            var result = await _client.FetchAsync(account, secret);
            account.Metrics = result.Metrics;
            account.LastError = null;
            account.LastUpdated = DateTimeOffset.Now;
        }
        catch (Exception ex)
        {
            account.LastError = ex.Message;
        }
        account.RefreshDisplay();
    }

    private async void Refresh_Click(object sender, RoutedEventArgs e) => await RefreshAllAsync();

    private async void RefreshOne_Click(object sender, RoutedEventArgs e)
    {
        if ((sender as FrameworkElement)?.Tag is string id && Accounts.FirstOrDefault(x => x.Id == id) is { } account)
        {
            await RefreshAccountAsync(account);
            _store.SaveAccounts(Accounts);
            UpdateSummary();
        }
    }

    private async void Add_Click(object sender, RoutedEventArgs e)
    {
        var dialog = new AddAccountWindow { Owner = this };
        if (dialog.ShowDialog() != true || dialog.Account is null || string.IsNullOrWhiteSpace(dialog.ApiKey)) return;
        SyncStatus.Text = "正在验证凭证…";
        try
        {
            var result = await _client.FetchAsync(dialog.Account, dialog.ApiKey);
            dialog.Account.ProtectedKey = _store.Protect(dialog.ApiKey);
            dialog.Account.Metrics = result.Metrics;
            dialog.Account.LastUpdated = DateTimeOffset.Now;
            Accounts.Add(dialog.Account);
            _store.SaveAccounts(Accounts);
            UpdateSummary();
            SyncStatus.Text = "已验证并保存";
        }
        catch (Exception ex)
        {
            MessageBox.Show(this, ex.Message, "连接测试失败", MessageBoxButton.OK, MessageBoxImage.Warning);
            SyncStatus.Text = "连接失败";
        }
    }

    private void Remove_Click(object sender, RoutedEventArgs e)
    {
        if ((sender as FrameworkElement)?.Tag is not string id) return;
        var item = Accounts.FirstOrDefault(x => x.Id == id);
        if (item is null) return;
        if (MessageBox.Show(this, $"从本机移除“{item.Alias}”及其加密凭证？", "确认移除", MessageBoxButton.YesNo, MessageBoxImage.Question) != MessageBoxResult.Yes) return;
        Accounts.Remove(item);
        _store.SaveAccounts(Accounts);
        UpdateSummary();
    }

    private void RefreshSettings_Changed(object sender, RoutedEventArgs e)
    {
        if (_loadingSettings) return;
        _store.AutoRefresh = AutoRefreshToggle.IsChecked == true;
        ConfigureTimer();
        _store.SaveAccounts(Accounts);
    }

    private void IntervalBox_SelectionChanged(object sender, SelectionChangedEventArgs e)
    {
        if (_loadingSettings || IntervalBox.SelectedIndex < 0) return;
        _store.IntervalMinutes = IntervalBox.SelectedIndex switch { 1 => 30, 2 => 60, 3 => 180, _ => 15 };
        ConfigureTimer();
        _store.SaveAccounts(Accounts);
    }

    private void Trends_Click(object sender, RoutedEventArgs e)
    {
        AccountsList.Visibility = Visibility.Collapsed;
        EmptyState.Visibility = Visibility.Collapsed;
        SettingsPanel.Visibility = Visibility.Collapsed;
        TrendsPanel.Visibility = Visibility.Visible;
        TrendMessage.Text = Accounts.Count == 0
            ? "先添加 MiniMax、MiMo 或 DeepSeek 账号。"
            : "MiniMax 展示窗口剩余比例；MiMo 与 DeepSeek 展示平台返回的余额/积分结构。只有平台提供历史数据时才绘制时间趋势。";
        TrendAccounts.ItemsSource = Accounts;
    }

    private void Settings_Click(object sender, RoutedEventArgs e)
    {
        AccountsList.Visibility = Visibility.Collapsed;
        EmptyState.Visibility = Visibility.Collapsed;
        TrendsPanel.Visibility = Visibility.Collapsed;
        SettingsPanel.Visibility = Visibility.Visible;
    }
}

public sealed class AccountRecord : INotifyPropertyChanged
{
    public string Id { get; set; } = Guid.NewGuid().ToString("N");
    public string Provider { get; set; } = "";
    public string Alias { get; set; } = "";
    public string Kind { get; set; } = "Standard";
    public string Region { get; set; } = "Global";
    public string ProtectedKey { get; set; } = "";
    public List<MetricRecord> Metrics { get; set; } = [];
    public DateTimeOffset? LastUpdated { get; set; }
    public string? LastError { get; set; }
    public string CredentialLabel => Kind == "TokenPlan" ? "Token Plan" : "普通 API Key";
    public string StatusText => LastError is null && LastUpdated is not null ? "✓ 在线" : LastError is null ? "等待同步" : "查询异常";
    public string UpdatedText => LastUpdated is null ? "尚未同步" : $"更新于 {LastUpdated.Value.LocalDateTime:yyyy-MM-dd HH:mm}";
    public string ChartTitle => Provider switch { "MiniMax" => "窗口剩余比例", "小米 MiMo" => Kind == "TokenPlan" ? "套餐积分" : "账户余额", _ => "账户余额" };
    public string ErrorText => LastError ?? "";
    public string MetricsText => Metrics.Count == 0 ? "暂无平台余量" : string.Join("     ·     ", Metrics.Select(x => $"{x.Title}  {x.DisplayValue ?? $"{x.Value:N2} {x.Unit}"}"));
    public string ResetText => Metrics.Where(x => x.ResetAt is not null).Select(x => $"{x.Title}重置倒计时 {FormatCountdown(x.ResetAt!.Value)}").DefaultIfEmpty("平台未返回重置周期").First();
    public event PropertyChangedEventHandler? PropertyChanged;
    public void RefreshDisplay()
    {
        foreach (var name in new[] { nameof(CredentialLabel), nameof(StatusText), nameof(UpdatedText), nameof(ErrorText), nameof(MetricsText), nameof(ResetText), nameof(ChartTitle) })
            PropertyChanged?.Invoke(this, new PropertyChangedEventArgs(name));
    }
    private static string FormatCountdown(DateTimeOffset at)
    {
        var left = at - DateTimeOffset.Now;
        return left <= TimeSpan.Zero ? "可刷新" : $"{(int)left.TotalHours}小时 {left.Minutes}分";
    }
}

public sealed class MetricRecord
{
    public string Title { get; set; } = "";
    public double Value { get; set; }
    public string? DisplayValue { get; set; }
    public string Unit { get; set; } = "";
    public DateTimeOffset? ResetAt { get; set; }
    public string DisplayText => DisplayValue ?? $"{Value:N2} {Unit}";
    public double RemainingPercent => Unit == "%" ? Math.Clamp(Value, 0, 100) : 0;
    public bool HasPercent => Unit == "%";
}

public sealed record ProviderResponse(List<MetricRecord> Metrics);
