using System.Windows;
using System.Windows.Controls;
using System.Windows.Interop;
using System.Windows.Media;

namespace PopPhoneWin;

public partial class MainWindow : Window
{
    private readonly HidEngine _engine;
    private bool _loadingUi = true;

    public MainWindow()
    {
        InitializeComponent();
        _engine = new HidEngine(Dispatcher);
        _engine.GestureTriggered += label => Dispatcher.Invoke(() => StatusText.Text = $"⚡ {label}");

        PopulateCombos();
        SyncUiFromDraft();
        ApplyTheme();

        SourceInitialized += (_, _) =>
        {
            var hwnd = new WindowInteropHelper(this).Handle;
            _engine.AttachWindow(hwnd);
        };
    }

    private void PopulateCombos()
    {
        var items = Enum.GetValues<ActionKind>();
        CmbSingle.ItemsSource = items;
        CmbDouble.ItemsSource = items;
        CmbLong.ItemsSource = items;
    }

    private void SyncUiFromDraft()
    {
        _loadingUi = true;
        CmbSingle.SelectedItem = _engine.Draft.SinglePress.Kind;
        TxtSingle.Text = _engine.Draft.SinglePress.TargetPathOrUrl;
        CmbDouble.SelectedItem = _engine.Draft.DoublePress.Kind;
        TxtDouble.Text = _engine.Draft.DoublePress.TargetPathOrUrl;
        CmbLong.SelectedItem = _engine.Draft.LongPress.Kind;
        TxtLong.Text = _engine.Draft.LongPress.TargetPathOrUrl;
        _loadingUi = false;
        RefreshSaveBadge();
    }

    private void UpdateDraftFromUi()
    {
        if (_loadingUi) return;
        if (CmbSingle.SelectedItem is ActionKind k1) _engine.Draft.SinglePress.Kind = k1;
        _engine.Draft.SinglePress.TargetPathOrUrl = TxtSingle.Text;
        if (CmbDouble.SelectedItem is ActionKind k2) _engine.Draft.DoublePress.Kind = k2;
        _engine.Draft.DoublePress.TargetPathOrUrl = TxtDouble.Text;
        if (CmbLong.SelectedItem is ActionKind k3) _engine.Draft.LongPress.Kind = k3;
        _engine.Draft.LongPress.TargetPathOrUrl = TxtLong.Text;
        RefreshSaveBadge();
    }

    private void RefreshSaveBadge()
    {
        bool zh = _engine.State.Language == "zh";
        if (_engine.HasUnsavedChanges)
        {
            UnsavedBadge.Text = zh ? "● 有未保存的修改" : "● UNSAVED CHANGES";
            BtnRevert.Visibility = Visibility.Visible;
        }
        else
        {
            UnsavedBadge.Text = "";
            BtnRevert.Visibility = Visibility.Collapsed;
        }
    }

    private void ApplyTheme()
    {
        bool dark = _engine.State.Theme == "dark";
        bool zh = _engine.State.Language == "zh";

        var bg = new SolidColorBrush(dark ? Color.FromRgb(17, 17, 19) : Color.FromRgb(244, 243, 246));
        var card = new SolidColorBrush(dark ? Color.FromRgb(27, 27, 31) : Colors.White);
        var border = new SolidColorBrush(dark ? Color.FromArgb(26, 255, 255, 255) : Color.FromArgb(28, 0, 0, 0));
        var fg = new SolidColorBrush(dark ? Colors.White : Color.FromRgb(20, 20, 24));
        var muted = new SolidColorBrush(dark ? Color.FromArgb(145, 255, 255, 255) : Color.FromRgb(95, 95, 108));
        var footer = new SolidColorBrush(dark ? Color.FromRgb(23, 23, 27) : Color.FromRgb(234, 233, 238));

        Background = bg;
        RootGrid.Background = bg;
        TitleText.Foreground = fg;
        LblSingle.Foreground = fg;
        LblDouble.Foreground = fg;
        LblLong.Foreground = fg;
        NoticeText.Foreground = muted;
        StatusText.Foreground = muted;
        FooterBar.Background = footer;
        FooterBar.BorderBrush = border;

        foreach (var c in new[] { CardSingle, CardDouble, CardLong })
        {
            c.Background = card;
            c.BorderBrush = border;
        }

        LblSingle.Text = zh ? "单击按键" : "Single Press";
        LblDouble.Text = zh ? "双击按键" : "Double Press";
        LblLong.Text = zh ? "长按按键" : "Long Press";
        BtnSave.Content = zh ? "保存设置" : "SAVE SETTINGS";
        BtnRevert.Content = zh ? "还原" : "REVERT";
        NoticeText.Text = zh
            ? "⚠ 试用版说明：本程序仅在 macOS 真机实测，Windows 版为实验性试用版本。🔒 纯按键映射工具，无麦克风权限，绝不接触或存储任何语音内容。"
            : "⚠ Experimental Preview: Only verified on macOS; Windows edition is untested preview. 🔒 Pure HID mapper: zero microphone access, never stores voice content.";
        RefreshSaveBadge();
    }

    private void OnDraftChanged(object sender, SelectionChangedEventArgs e) => UpdateDraftFromUi();
    private void OnDraftTextChanged(object sender, TextChangedEventArgs e) => UpdateDraftFromUi();

    private void BtnSave_Click(object sender, RoutedEventArgs e)
    {
        _engine.SaveDraft();
        RefreshSaveBadge();
        StatusText.Text = _engine.State.Language == "zh" ? "✓ 设置已保存生效" : "✓ SETTINGS SAVED";
    }

    private void BtnRevert_Click(object sender, RoutedEventArgs e)
    {
        _engine.RevertDraft();
        SyncUiFromDraft();
    }

    private void BtnLight_Click(object sender, RoutedEventArgs e) { _engine.SaveUiPrefs("light", _engine.State.Language); ApplyTheme(); }
    private void BtnDark_Click(object sender, RoutedEventArgs e)  { _engine.SaveUiPrefs("dark", _engine.State.Language); ApplyTheme(); }
    private void BtnZh_Click(object sender, RoutedEventArgs e)    { _engine.SaveUiPrefs(_engine.State.Theme, "zh"); ApplyTheme(); }
    private void BtnEn_Click(object sender, RoutedEventArgs e)    { _engine.SaveUiPrefs(_engine.State.Theme, "en"); ApplyTheme(); }

    private void BtnTestSingle_Click(object sender, RoutedEventArgs e) => _engine.ExecuteBinding(_engine.Draft.SinglePress, "TEST SINGLE");
    private void BtnTestDouble_Click(object sender, RoutedEventArgs e) => _engine.ExecuteBinding(_engine.Draft.DoublePress, "TEST DOUBLE");
    private void BtnTestLong_Click(object sender, RoutedEventArgs e)   => _engine.ExecuteBinding(_engine.Draft.LongPress, "TEST LONG");
}
