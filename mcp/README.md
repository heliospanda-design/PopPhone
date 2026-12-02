# PopPhone MCP Server (`popphone-mcp`)

零第三方依赖的标准 **Model Context Protocol (MCP)** 服务（纯 Python 3 标准库，JSON-RPC 2.0 over `stdio`）。  
接入后，你可以在 **Claude Desktop、Cursor、Antigravity、ChatGPT / Codex、Windsurf、Cline** 等任何支持 MCP 的 AI Agent 中直接用自然语言查询、修改、测试你的 Native Union POP Phone 复古话筒按键配置，修改后运行中的 `PopPhone.app` 会通过 macOS 分布式通知**实时热加载并刷新 UI**。

## 🚀 接入方式（复制即可用）

在你的 Agent 客户端的 MCP 配置文件（如 `claude_desktop_config.json`、`~/.cursor/mcp.json`、`~/.gemini/antigravity/mcp_config.json`）中加入：

```json
{
  "mcpServers": {
    "popphone": {
      "command": "python3",
      "args": ["/你的本地路径/PopPhone/mcp/popphone_mcp.py"]
    }
  }
}
```

## 🧰 提供的 MCP 工具

| Tool Name | 说明 |
| :--- | :--- |
| **`popphone_quick_configure`** | **一句话批量配置**：直接传入中/英文自然语言（如「单击改成 ChatGPT 语音输入，双击改成 Typeless，长按静音，切浅色主题」）或批量参数，一次调用全部生效并热加载到 `PopPhone.app` |
| `popphone_get_config` | 读取当前已保存的单击 / 双击 / 长按配置、主题、语言与时间阈值 |
| `popphone_list_targets_and_actions` | 列出所有支持的 Agent / 应用（ChatGPT、Claude、Typeless、豆包、Gemini、Kimi、Antigravity、Cursor、Siri、媒体控制等）及可用功能 |
| `popphone_set_gesture` | 单独设置 `single` / `double` / `long` 对应的目标 Agent 与功能，并实时热加载到 `PopPhone.app` |
| `popphone_apply_preset` | 一键切换预设（`classic_audio` / `chatgpt_typeless` / `chatgpt_all_three` / `multi_agent`） |
| `popphone_set_preferences` | 切换深色/浅色主题、中英文、双击/长按灵敏度与开机自启 |
| `popphone_trigger_test` | 通知运行中的 `PopPhone.app` 立即试运行指定手势 |

## 💬 自然语言调用示例
- *"帮我查看一下 PopPhone 现在的按键配置"*
- *"把复古话筒的单击改成 ChatGPT 当前对话语音聊天，双击改成 Claude 新建对话，长按改成 Cursor 打开 Agent 面板"*
- *"把 PopPhone 界面切成浅色主题"*

## 🔒 隐私与不可商用说明
- 仅读写 `~/.config/pop-phone/config.json` 按键配置，**无麦克风权限、无网络请求、绝不接触或存储任何语音或对话内容**。
- 遵循仓库根目录下《PopPhone 不可商用许可协议》，仅限个人学习与非商业使用。
