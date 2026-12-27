using System.Windows;
using System.Windows.Controls;

namespace CheckToken.Windows;

public partial class AddAccountWindow : Window
{
    public AccountRecord? Account { get; private set; }
    public string? ApiKey { get; private set; }

    public AddAccountWindow()
    {
        InitializeComponent();
        ProviderBox.SelectedIndex = 0;
        AliasBox.Text = "主账号";
    }

    private void ProviderBox_SelectionChanged(object sender, SelectionChangedEventArgs e)
    {
        if (KindBox is null || ProviderBox.SelectedIndex < 0) return;
        KindBox.Items.Clear();
        if (ProviderBox.SelectedIndex == 0)
        {
            KindBox.Items.Add(new ComboBoxItem { Content = "Token Plan Key" });
            KindBox.SelectedIndex = 0;
        }
        else if (ProviderBox.SelectedIndex == 1)
        {
            KindBox.Items.Add(new ComboBoxItem { Content = "普通 API Key" });
            KindBox.Items.Add(new ComboBoxItem { Content = "Token Plan Key" });
            KindBox.SelectedIndex = 0;
        }
        else
        {
            KindBox.Items.Add(new ComboBoxItem { Content = "API Key / 网关 Key" });
            KindBox.SelectedIndex = 0;
        }
        var miniMax = ProviderBox.SelectedIndex == 0;
        RegionLabel.Visibility = miniMax ? Visibility.Visible : Visibility.Collapsed;
        RegionBox.Visibility = miniMax ? Visibility.Visible : Visibility.Collapsed;
        HelpText.Text = ProviderBox.SelectedIndex switch
        {
            0 => "请输入 M Plan 专用 Key，并选择 Key 所属区域。普通模型 API Key 不等于套餐 Key；套餐窗口状态、用量比例和重置倒计时以官方返回为准。",
            1 => KindBox.SelectedIndex == 1
                ? "MiMo Token Plan 使用 tp- Key，查询套餐积分和周期。普通 sk- Key 查询账户余额与按日用量。"
                : "MiMo 普通 sk- Key 查询账户余额与按日用量；余额范围可能是账户级，不一定只属于该 Key。",
            2 => "DeepSeek 当前官方余额接口返回账户余额；不提供套餐重置倒计时或账户日用量历史。",
            _ => "平台入口已加入目录。当前无已验证官方余量 API：保存 Key 后仍会标记查询不支持；请通过平台官网管理凭证，或配置自建网关。"
        };
    }


    private void KindBox_SelectionChanged(object sender, SelectionChangedEventArgs e)
    {
        if (ProviderBox is null || HelpText is null || ProviderBox.SelectedIndex != 1 || KindBox.SelectedIndex < 0) return;
        HelpText.Text = KindBox.SelectedIndex == 1
            ? "MiMo Token Plan 使用 tp- Key，查询套餐积分和周期。普通 sk- Key 查询账户余额与按日用量。"
            : "MiMo 普通 sk- Key 查询账户余额与按日用量；余额范围可能是账户级，不一定只属于该 Key。";
    }

    private void Save_Click(object sender, RoutedEventArgs e)
    {
        var provider = (ProviderBox.SelectedItem as ComboBoxItem)?.Content?.ToString() ?? "MiniMax";
        var kind = ((KindBox.SelectedItem as ComboBoxItem)?.Content?.ToString() ?? "普通 API Key") == "Token Plan Key" ? "TokenPlan" : "Standard";
        var key = KeyBox.Password.Trim();
        if (key.Length == 0) { MessageBox.Show(this, "请输入 API Key。", "缺少凭证", MessageBoxButton.OK, MessageBoxImage.Information); return; }
        Account = new AccountRecord
        {
            Provider = provider,
            Kind = kind,
            Region = RegionBox.SelectedIndex == 1 ? "China" : "Global",
            Alias = string.IsNullOrWhiteSpace(AliasBox.Text) ? provider : AliasBox.Text.Trim()
        };
        ApiKey = key;
        KeyBox.Clear();
        DialogResult = true;
    }

    private void Cancel_Click(object sender, RoutedEventArgs e) { KeyBox.Clear(); DialogResult = false; }
}
