# PopPhone for Windows (Experimental Preview / 试用版本)

> **⚠️ 测试声明 / Disclaimer**: 本项目仅在当前版本 macOS 上完成了真机实测。Windows 版本基于 Win32 Raw Input HID (`UsagePage 0x0C, Usage 0x01`, `VID_2D1D&PID_000F`) + .NET 8 WPF 实现，目前为**实验性试用版本**，欢迎提交 Issue / PR 反馈实测结果。

## 🔒 Privacy / 隐私保证
纯按键映射设置工具：不申请麦克风权限、不链接任何音频库、绝不接触或存储任何语音与文本内容。

## 🚀 Build & Run (Windows 10 / 11)
Requires [.NET 8 SDK](https://dotnet.microsoft.com/download/dotnet/8.0):

```powershell
cd platforms/windows/PopPhoneWin
dotnet publish -c Release -r win-x64 -o publish
.\publish\PopPhone.exe
```
