# PopPhone for Android (Experimental Preview / 试用版本)

> **⚠️ 测试声明 / Disclaimer**: 本项目仅在当前版本 macOS 上完成了真机实测。Android 版本为**实验性试用版本**（Kotlin 源码），拦截 USB-C 线控 `KEYCODE_HEADSETHOOK` / `KEYCODE_MEDIA_PLAY_PAUSE` 并保持 Zune 深/浅双主题与显式「保存设置」机制，欢迎 Android 开发者补充 Gradle 工程与后台 `MediaSession` 服务。

## 🔒 Privacy / 隐私保证
`AndroidManifest.xml` 中**不包含** `RECORD_AUDIO` 或 `INTERNET` 权限，仅负责按键映射，绝不接触或存储任何语音内容。
