using System.Text.Json.Serialization;

namespace PopPhoneWin;

public enum ActionKind
{
    MediaPlayPause,
    MediaNext,
    MediaPrev,
    MediaMute,
    ChatGptDictationCurrent,
    ChatGptVoiceCurrent,
    ChatGptVoiceNew,
    TypelessDictation,
    LaunchApp,
    OpenUrl,
    Disabled
}

public sealed record GestureBinding
{
    public ActionKind Kind { get; set; } = ActionKind.MediaPlayPause;
    public string TargetPathOrUrl { get; set; } = "";
}

public sealed record MappingSettings
{
    public int VendorId { get; set; } = 0x2D1D;
    public int ProductId { get; set; } = 0x000F;
    public int DoubleClickMs { get; set; } = 300;
    public int LongPressMs { get; set; } = 480;

    public GestureBinding SinglePress { get; set; } = new() { Kind = ActionKind.MediaPlayPause };
    public GestureBinding DoublePress { get; set; } = new() { Kind = ActionKind.MediaNext };
    public GestureBinding LongPress   { get; set; } = new() { Kind = ActionKind.ChatGptVoiceCurrent };

    public MappingSettings DeepClone() => new()
    {
        VendorId = VendorId,
        ProductId = ProductId,
        DoubleClickMs = DoubleClickMs,
        LongPressMs = LongPressMs,
        SinglePress = SinglePress with { },
        DoublePress = DoublePress with { },
        LongPress = LongPress with { }
    };
}

public sealed class PersistedState
{
    public string Theme { get; set; } = "dark";   // "dark" | "light"
    public string Language { get; set; } = "zh";  // "zh" | "en"
    public MappingSettings Settings { get; set; } = new();
}
