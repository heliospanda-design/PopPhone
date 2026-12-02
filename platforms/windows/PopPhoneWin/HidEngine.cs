using System.Diagnostics;
using System.IO;
using System.Runtime.InteropServices;
using System.Text.Json;
using System.Windows.Interop;
using System.Windows.Threading;

namespace PopPhoneWin;

/// <summary>
/// Pure USB HID button mapper for Windows (Experimental Preview).
/// PRIVACY: Links zero audio/microphone/network APIs and never accesses or stores voice content.
/// </summary>
public sealed class HidEngine
{
    private const int WM_INPUT = 0x00FF;
    private const uint RID_INPUT = 0x10000003;
    private const uint RIDI_DEVICENAME = 0x20000007;
    private const uint RIDEV_INPUTSINK = 0x00000100;

    private readonly string _configPath;
    private HwndSource? _hwndSource;
    private readonly Dispatcher _dispatcher;

    private int _clickCount;
    private DispatcherTimer? _singleTimer;
    private DispatcherTimer? _longTimer;
    private bool _isButtonDown;
    private bool _longConsumed;
    private DateTime _lastLongFired = DateTime.MinValue;

    public PersistedState State { get; private set; }
    public MappingSettings Draft { get; set; }

    public event Action<string>? GestureTriggered;

    public HidEngine(Dispatcher dispatcher)
    {
        _dispatcher = dispatcher;
        var dir = Path.Combine(
            Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData),
            "PopPhone"
        );
        Directory.CreateDirectory(dir);
        _configPath = Path.Combine(dir, "config.json");
        State = LoadState();
        Draft = State.Settings.DeepClone();
    }

    public bool HasUnsavedChanges =>
        JsonSerializer.Serialize(Draft) != JsonSerializer.Serialize(State.Settings);

    public void SaveDraft()
    {
        State.Settings = Draft.DeepClone();
        Persist();
    }

    public void RevertDraft()
    {
        Draft = State.Settings.DeepClone();
    }

    public void SaveUiPrefs(string theme, string lang)
    {
        State.Theme = theme;
        State.Language = lang;
        Persist();
    }

    private PersistedState LoadState()
    {
        try
        {
            if (File.Exists(_configPath))
            {
                var json = File.ReadAllText(_configPath);
                var parsed = JsonSerializer.Deserialize<PersistedState>(json);
                if (parsed != null) return parsed;
            }
        }
        catch { }
        return new PersistedState();
    }

    private void Persist()
    {
        var json = JsonSerializer.Serialize(State, new JsonSerializerOptions { WriteIndented = true });
        File.WriteAllText(_configPath, json);
    }

    public void AttachWindow(IntPtr hwnd)
    {
        _hwndSource = HwndSource.FromHwnd(hwnd);
        _hwndSource?.AddHook(WndProc);

        var rid = new RAWINPUTDEVICE[]
        {
            new()
            {
                usUsagePage = 0x0C, // Consumer Control
                usUsage = 0x01,
                dwFlags = RIDEV_INPUTSINK,
                hwndTarget = hwnd
            }
        };
        RegisterRawInputDevices(rid, (uint)rid.Length, (uint)Marshal.SizeOf<RAWINPUTDEVICE>());
    }

    private IntPtr WndProc(IntPtr hwnd, int msg, IntPtr wParam, IntPtr lParam, ref bool handled)
    {
        if (msg == WM_INPUT)
        {
            ProcessRawInput(lParam);
        }
        return IntPtr.Zero;
    }

    private void ProcessRawInput(IntPtr hRawInput)
    {
        uint size = 0;
        GetRawInputData(hRawInput, RID_INPUT, IntPtr.Zero, ref size, (uint)Marshal.SizeOf<RAWINPUTHEADER>());
        if (size == 0) return;

        IntPtr buf = Marshal.AllocHGlobal((int)size);
        try
        {
            if (GetRawInputData(hRawInput, RID_INPUT, buf, ref size, (uint)Marshal.SizeOf<RAWINPUTHEADER>()) != size)
                return;

            var header = Marshal.PtrToStructure<RAWINPUTHEADER>(buf);
            if (header.dwType != 2) return; // RIM_TYPEHID = 2

            // Match strictly VID_2D1D & PID_000F
            var devName = GetDeviceName(header.hDevice);
            var expectedVid = $"VID_{State.Settings.VendorId:X4}";
            var expectedPid = $"PID_{State.Settings.ProductId:X4}";
            if (!devName.Contains(expectedVid, StringComparison.OrdinalIgnoreCase) ||
                !devName.Contains(expectedPid, StringComparison.OrdinalIgnoreCase))
            {
                return;
            }

            int headerSize = Marshal.SizeOf<RAWINPUTHEADER>();
            int hidSize = Marshal.ReadInt32(buf, headerSize);
            int hidCount = Marshal.ReadInt32(buf, headerSize + 4);
            if (hidSize <= 0 || hidCount <= 0) return;

            byte[] report = new byte[hidSize];
            Marshal.Copy(buf + headerSize + 8, report, 0, hidSize);

            // Native Union POP Phone ReportID=1:
            // byte[0] = 0x01 (Report ID), byte[1] bit2 (0x04) = Play/Pause (0xCD), bit3 (0x08) = Voice Command (0xCF)
            if (report.Length >= 2 && report[0] == 0x01)
            {
                bool playPauseDown = (report[1] & 0x04) != 0;
                bool voiceCmdDown = (report[1] & 0x08) != 0;

                if (voiceCmdDown)
                {
                    TriggerLongPress();
                    return;
                }

                if (playPauseDown && !_isButtonDown)
                {
                    OnButtonDown();
                }
                else if (!playPauseDown && _isButtonDown)
                {
                    OnButtonUp();
                }
            }
        }
        finally
        {
            Marshal.FreeHGlobal(buf);
        }
    }

    private void OnButtonDown()
    {
        _isButtonDown = true;
        _longConsumed = false;
        _singleTimer?.Stop();

        if (State.Settings.LongPress.Kind != ActionKind.Disabled)
        {
            _longTimer?.Stop();
            _longTimer = new DispatcherTimer(DispatcherPriority.Normal, _dispatcher)
            {
                Interval = TimeSpan.FromMilliseconds(Math.Clamp(State.Settings.LongPressMs, 280, 1500))
            };
            _longTimer.Tick += (_, _) =>
            {
                _longTimer.Stop();
                if (!_isButtonDown) return;
                _longConsumed = true;
                _clickCount = 0;
                TriggerLongPress();
            };
            _longTimer.Start();
        }
    }

    private void OnButtonUp()
    {
        _isButtonDown = false;
        _longTimer?.Stop();

        if (_longConsumed)
        {
            _longConsumed = false;
            return;
        }
        if ((DateTime.UtcNow - _lastLongFired).TotalMilliseconds < 450)
            return;

        _clickCount++;
        if (State.Settings.DoublePress.Kind == ActionKind.Disabled)
        {
            _clickCount = 0;
            ExecuteBinding(State.Settings.SinglePress, "SINGLE PRESS");
            return;
        }

        if (_clickCount >= 2)
        {
            _clickCount = 0;
            _singleTimer?.Stop();
            ExecuteBinding(State.Settings.DoublePress, "DOUBLE PRESS");
            return;
        }

        _singleTimer?.Stop();
        _singleTimer = new DispatcherTimer(DispatcherPriority.Normal, _dispatcher)
        {
            Interval = TimeSpan.FromMilliseconds(Math.Clamp(State.Settings.DoubleClickMs, 160, 600))
        };
        _singleTimer.Tick += (_, _) =>
        {
            _singleTimer.Stop();
            _clickCount = 0;
            ExecuteBinding(State.Settings.SinglePress, "SINGLE PRESS");
        };
        _singleTimer.Start();
    }

    private void TriggerLongPress()
    {
        if ((DateTime.UtcNow - _lastLongFired).TotalMilliseconds < 550) return;
        _lastLongFired = DateTime.UtcNow;
        ExecuteBinding(State.Settings.LongPress, "LONG PRESS");
    }

    public void ExecuteBinding(GestureBinding binding, string label)
    {
        GestureTriggered?.Invoke(label);
        switch (binding.Kind)
        {
            case ActionKind.Disabled:
                break;
            case ActionKind.MediaPlayPause:
                SendVk(0xB3); // VK_MEDIA_PLAY_PAUSE
                break;
            case ActionKind.MediaNext:
                SendVk(0xB0); // VK_MEDIA_NEXT_TRACK
                break;
            case ActionKind.MediaPrev:
                SendVk(0xB1); // VK_MEDIA_PREV_TRACK
                break;
            case ActionKind.MediaMute:
                SendVk(0xAD); // VK_VOLUME_MUTE
                break;
            case ActionKind.ChatGptDictationCurrent:
                SendCombo(new ushort[] { 0x11, 0x10 }, 0x44); // Ctrl+Shift+D
                break;
            case ActionKind.ChatGptVoiceCurrent:
                SendCombo(new ushort[] { 0x11, 0x10 }, 0x56); // Ctrl+Shift+V
                break;
            case ActionKind.ChatGptVoiceNew:
                SendCombo(new ushort[] { 0x11 }, 0x4E); // Ctrl+N
                Task.Delay(220).ContinueWith(_ => SendCombo(new ushort[] { 0x11, 0x10 }, 0x56));
                break;
            case ActionKind.TypelessDictation:
                SendVk(0xA5); // RightAlt (Typeless default on Windows)
                Task.Delay(85).ContinueWith(_ => SendVk(0xA5));
                break;
            case ActionKind.LaunchApp:
            case ActionKind.OpenUrl:
                if (!string.IsNullOrWhiteSpace(binding.TargetPathOrUrl))
                {
                    try { Process.Start(new ProcessStartInfo(binding.TargetPathOrUrl) { UseShellExecute = true }); }
                    catch { }
                }
                break;
        }
    }

    private static void SendVk(ushort vk) => SendCombo(Array.Empty<ushort>(), vk);

    private static void SendCombo(ushort[] modifiers, ushort vk)
    {
        var inputs = new List<INPUT>();
        foreach (var m in modifiers) inputs.Add(KeyInput(m, false));
        inputs.Add(KeyInput(vk, false));
        inputs.Add(KeyInput(vk, true));
        for (int i = modifiers.Length - 1; i >= 0; i--) inputs.Add(KeyInput(modifiers[i], true));
        SendInput((uint)inputs.Count, inputs.ToArray(), Marshal.SizeOf<INPUT>());
    }

    private static INPUT KeyInput(ushort vk, bool keyUp) => new()
    {
        type = 1, // INPUT_KEYBOARD
        u = new InputUnion { ki = new KEYBDINPUT { wVk = vk, dwFlags = keyUp ? 2u : 0u } }
    };

    private static string GetDeviceName(IntPtr hDevice)
    {
        uint size = 0;
        GetRawInputDeviceInfo(hDevice, RIDI_DEVICENAME, IntPtr.Zero, ref size);
        if (size == 0) return "";
        IntPtr p = Marshal.AllocHGlobal((int)(size * 2));
        try
        {
            if (GetRawInputDeviceInfo(hDevice, RIDI_DEVICENAME, p, ref size) > 0)
                return Marshal.PtrToStringUni(p) ?? "";
            return "";
        }
        finally { Marshal.FreeHGlobal(p); }
    }

    [StructLayout(LayoutKind.Sequential)]
    private struct RAWINPUTDEVICE { public ushort usUsagePage; public ushort usUsage; public uint dwFlags; public IntPtr hwndTarget; }

    [StructLayout(LayoutKind.Sequential)]
    private struct RAWINPUTHEADER { public uint dwType; public uint dwSize; public IntPtr hDevice; public IntPtr wParam; }

    [StructLayout(LayoutKind.Sequential)]
    private struct INPUT { public uint type; public InputUnion u; }

    [StructLayout(LayoutKind.Explicit)]
    private struct InputUnion { [FieldOffset(0)] public KEYBDINPUT ki; }

    [StructLayout(LayoutKind.Sequential)]
    private struct KEYBDINPUT { public ushort wVk; public ushort wScan; public uint dwFlags; public uint time; public IntPtr dwExtraInfo; }

    [DllImport("user32.dll", SetLastError = true)]
    private static extern bool RegisterRawInputDevices(RAWINPUTDEVICE[] pRawInputDevices, uint uiNumDevices, uint cbSize);

    [DllImport("user32.dll")]
    private static extern uint GetRawInputData(IntPtr hRawInput, uint uiCommand, IntPtr pData, ref uint pcbSize, uint cbSizeHeader);

    [DllImport("user32.dll", CharSet = CharSet.Unicode)]
    private static extern uint GetRawInputDeviceInfo(IntPtr hDevice, uint uiCommand, IntPtr pData, ref uint pcbSize);

    [DllImport("user32.dll")]
    private static extern uint SendInput(uint nInputs, INPUT[] pInputs, int cbSize);
}
