#!/usr/bin/env python3
"""
PopPhone MCP Server (Model Context Protocol — JSON-RPC 2.0 over stdio)
Zero external dependencies (Python 3 standard library only).

Allows any MCP-compatible AI Agent (Claude Desktop, Cursor, Antigravity, Codex/ChatGPT,
Windsurf, Cline, etc.) to inspect and configure Native Union POP Phone button mappings
in a single natural-language sentence or structured tool call, with live hot-reload
in PopPhone.app.

PRIVACY GUARANTEE:
Only reads/writes button mapping settings (~/.config/pop-phone/config.json) and sends
local macOS DistributedNotificationCenter reload signals. Zero audio/microphone access,
zero network calls, zero voice or conversation content storage.
"""

import ctypes
import json
import platform
import re
import sys
from pathlib import Path
from typing import Any, Dict, List, Optional, Tuple

CONFIG_PATH = Path.home() / ".config" / "pop-phone" / "config.json"

TARGETS_AND_ACTIONS: Dict[str, List[str]] = {
    "media": ["media_play_pause", "media_next", "media_prev", "media_mute"],
    "chatgpt": [
        "chatgpt_dictation_current",
        "chatgpt_voice_new",
        "chatgpt_voice_notch",
        "launch_focus",
        "launch_and_shortcut",
    ],
    "typeless": ["typeless_dictation", "typeless_ask", "launch_focus"],
    "chatterfly": [
        "chatterfly_voice",
        "chatterfly_voice_command",
        "chatterfly_translate",
        "chatterfly_preferences",
    ],
    "claude": ["launch_focus", "new_chat", "quick_bar_option_space", "launch_and_shortcut"],
    "doubao": ["quick_bar_option_space", "launch_focus", "new_chat", "launch_and_shortcut"],
    "gemini": ["launch_focus", "new_chat", "launch_and_shortcut"],
    "kimi": ["launch_focus", "new_chat", "launch_and_shortcut"],
    "antigravity": ["launch_focus", "new_chat", "launch_and_shortcut"],
    "cursor": ["launch_focus", "cursor_agent_composer", "cursor_chat", "launch_and_shortcut"],
    "siri": ["invoke_siri"],
    "custom_app": ["launch_focus", "launch_toggle_hide", "launch_and_shortcut"],
    "system": ["global_shortcut", "open_url"],
    "disabled": ["none"],
}

PRESETS: Dict[str, Dict[str, Dict[str, str]]] = {
    "classic_audio": {
        "singlePress": {"target": "media", "action": "media_play_pause"},
        "doublePress": {"target": "media", "action": "media_next"},
        "longPress": {"target": "siri", "action": "invoke_siri"},
    },
    "chatgpt_typeless": {
        "singlePress": {"target": "chatgpt", "action": "chatgpt_dictation_current"},
        "doublePress": {"target": "typeless", "action": "typeless_dictation"},
        "longPress": {"target": "chatgpt", "action": "chatgpt_voice_new"},
    },
    "chatgpt_all_three": {
        "singlePress": {"target": "chatgpt", "action": "chatgpt_dictation_current"},
        "doublePress": {"target": "chatgpt", "action": "chatgpt_voice_new"},
        "longPress": {"target": "chatgpt", "action": "chatgpt_voice_notch"},
    },
    "multi_agent": {
        "singlePress": {"target": "chatgpt", "action": "chatgpt_dictation_current"},
        "doublePress": {"target": "claude", "action": "new_chat"},
        "longPress": {"target": "cursor", "action": "cursor_agent_composer"},
    },
    "chatterfly_voice": {
        "singlePress": {"target": "chatterfly", "action": "chatterfly_voice"},
        "doublePress": {"target": "chatterfly", "action": "chatterfly_voice_command"},
        "longPress": {"target": "media", "action": "media_play_pause"},
    },
}


def default_binding(target: str = "media", action: str = "media_play_pause") -> Dict[str, Any]:
    return {
        "target": target,
        "action": action,
        "customAppPath": "/System/Applications/Music.app",
        "customAppName": "Music",
        "shortcut": {"keyCode": 49, "modifierFlagsRaw": 524288, "displayString": "⌥Space"},
        "urlString": "shortcuts://run-shortcut?name=",
    }


def default_state() -> Dict[str, Any]:
    return {
        "schemaVersion": 2,
        "language": "zh",
        "theme": "dark",
        "settings": {
            "vendorID": 11549,
            "productID": 15,
            "doubleClickMs": 300,
            "longPressMs": 480,
            "launchAtLogin": True,
            "startMinimized": False,
            "singlePress": default_binding("media", "media_play_pause"),
            "doublePress": default_binding("media", "media_next"),
            "longPress": default_binding("siri", "invoke_siri"),
        },
    }


def load_config() -> Dict[str, Any]:
    if CONFIG_PATH.exists():
        try:
            data = json.loads(CONFIG_PATH.read_text(encoding="utf-8"))
            if isinstance(data, dict) and data.get("schemaVersion", 0) >= 2:
                return data
        except Exception:
            pass
    return default_state()


def save_config(state: Dict[str, Any]) -> None:
    CONFIG_PATH.parent.mkdir(parents=True, exist_ok=True)
    CONFIG_PATH.write_text(json.dumps(state, indent=2, ensure_ascii=False, sort_keys=True), encoding="utf-8")
    post_macos_distributed_notification("com.heliospanda.PopPhone.configChanged", None)


def post_macos_distributed_notification(name: str, obj: Optional[str]) -> None:
    """Post a CoreFoundation distributed notification so PopPhone.app hot-reloads instantly."""
    if platform.system() != "Darwin":
        return
    try:
        cf = ctypes.cdll.LoadLibrary("/System/Library/Frameworks/CoreFoundation.framework/CoreFoundation")
        cf.CFNotificationCenterGetDistributedCenter.restype = ctypes.c_void_p
        cf.CFStringCreateWithCString.argtypes = [ctypes.c_void_p, ctypes.c_char_p, ctypes.c_uint32]
        cf.CFStringCreateWithCString.restype = ctypes.c_void_p
        cf.CFNotificationCenterPostNotification.argtypes = [
            ctypes.c_void_p,
            ctypes.c_void_p,
            ctypes.c_void_p,
            ctypes.c_void_p,
            ctypes.c_bool,
        ]
        cf.CFRelease.argtypes = [ctypes.c_void_p]

        kCFStringEncodingUTF8 = 0x08000100
        center = cf.CFNotificationCenterGetDistributedCenter()
        cf_name = cf.CFStringCreateWithCString(None, name.encode("utf-8"), kCFStringEncodingUTF8)
        cf_obj = cf.CFStringCreateWithCString(None, obj.encode("utf-8"), kCFStringEncodingUTF8) if obj else None
        cf.CFNotificationCenterPostNotification(center, cf_name, cf_obj, None, True)
        cf.CFRelease(cf_name)
        if cf_obj:
            cf.CFRelease(cf_obj)
    except Exception:
        pass


# MARK: - Natural-Language One-Sentence Parser

def _infer_target_and_action(clause: str) -> Optional[Tuple[str, str]]:
    c = clause.lower()
    if any(k in c for k in ["关闭", "禁用", "取消", "不执行", "disable", "none", "off"]):
        return ("disabled", "none")
    if any(k in c for k in ["typeless"]):
        if any(k in c for k in ["随便问", "ask"]):
            return ("typeless", "typeless_ask")
        return ("typeless", "typeless_dictation")
    if any(k in c for k in ["chatterfly", "蝴蝶", "腾讯语音输入"]):
        if any(k in c for k in ["指令", "command", "ai"]):
            return ("chatterfly", "chatterfly_voice_command")
        if any(k in c for k in ["翻译", "translate"]):
            return ("chatterfly", "chatterfly_translate")
        if any(k in c for k in ["设置", "偏好", "pref", "setting"]):
            return ("chatterfly", "chatterfly_preferences")
        return ("chatterfly", "chatterfly_voice")
    if any(k in c for k in ["chatgpt", "gpt"]):
        if any(k in c for k in ["刘海", "notch"]):
            return ("chatgpt", "chatgpt_voice_notch")
        if any(k in c for k in ["新", "new", "通话", "语音聊天", "voice chat"]):
            return ("chatgpt", "chatgpt_voice_new")
        if any(k in c for k in ["打开", "窗口", "focus", "launch"]):
            return ("chatgpt", "launch_focus")
        return ("chatgpt", "chatgpt_dictation_current")
    if "claude" in c:
        if any(k in c for k in ["新建", "new"]):
            return ("claude", "new_chat")
        if any(k in c for k in ["快捷", "浮窗", "quick"]):
            return ("claude", "quick_bar_option_space")
        return ("claude", "launch_focus")
    if any(k in c for k in ["豆包", "doubao"]):
        if any(k in c for k in ["新建", "new"]):
            return ("doubao", "new_chat")
        return ("doubao", "quick_bar_option_space")
    if "cursor" in c:
        if any(k in c for k in ["agent", "composer", "面板"]):
            return ("cursor", "cursor_agent_composer")
        if any(k in c for k in ["对话", "chat"]):
            return ("cursor", "cursor_chat")
        return ("cursor", "launch_focus")
    if "gemini" in c:
        return ("gemini", "new_chat" if any(k in c for k in ["新建", "new"]) else "launch_focus")
    if "kimi" in c:
        return ("kimi", "new_chat" if any(k in c for k in ["新建", "new"]) else "launch_focus")
    if "antigravity" in c:
        return ("antigravity", "new_chat" if any(k in c for k in ["新建", "new"]) else "launch_focus")
    if "siri" in c:
        return ("siri", "invoke_siri")
    if any(k in c for k in ["下一首", "下一曲", "next"]):
        return ("media", "media_next")
    if any(k in c for k in ["上一首", "上一曲", "prev", "previous"]):
        return ("media", "media_prev")
    if any(k in c for k in ["静音", "mute"]):
        return ("media", "media_mute")
    if any(k in c for k in ["播放", "暂停", "音乐", "play", "pause", "music", "media"]):
        return ("media", "media_play_pause")
    return None


def apply_natural_language(state: Dict[str, Any], instruction: str) -> List[str]:
    changes: List[str] = []
    text = instruction.strip()
    low = text.lower()

    # Theme & language
    if any(k in low for k in ["浅色", "亮色", "白色主题", "light mode", "light theme"]):
        state["theme"] = "light"
        changes.append("theme=light")
    elif any(k in low for k in ["深色", "暗黑", "黑色主题", "dark mode", "dark theme"]):
        state["theme"] = "dark"
        changes.append("theme=dark")

    if any(k in low for k in ["英文", "english"]):
        state["language"] = "en"
        changes.append("language=en")
    elif any(k in low for k in ["中文", "chinese"]):
        state["language"] = "zh"
        changes.append("language=zh")

    # Split clauses by common CN/EN punctuation
    clauses = re.split(r"[，,。；;、\n]+", text)
    gesture_patterns = [
        ("singlePress", "single", ["单击", "点一下", "按一下", "短按", "single"]),
        ("doublePress", "double", ["双击", "连按两下", "按两下", "double"]),
        ("longPress",   "long",   ["长按", "按住", "long press", "hold", "long"]),
    ]

    for clause in clauses:
        cl = clause.strip()
        if not cl:
            continue
        cl_low = cl.lower()
        for slot_key, short_name, keywords in gesture_patterns:
            if any(kw in cl_low for kw in keywords):
                inferred = _infer_target_and_action(cl)
                if inferred:
                    t, a = inferred
                    state["settings"][slot_key]["target"] = t
                    state["settings"][slot_key]["action"] = a
                    changes.append(f"{short_name}={t}:{a}")
                break

    # Optional timing numbers like "双击 280ms" / "长按 500ms"
    m_dbl = re.search(r"(?:双击|double)[^\d]{0,10}(\d{3})\s*ms", low)
    if m_dbl:
        val = max(180, min(500, int(m_dbl.group(1))))
        state["settings"]["doubleClickMs"] = val
        changes.append(f"doubleClickMs={val}")
    m_lng = re.search(r"(?:长按|long)[^\d]{0,10}(\d{3,4})\s*ms", low)
    if m_lng:
        val = max(300, min(1000, int(m_lng.group(1))))
        state["settings"]["longPressMs"] = val
        changes.append(f"longPressMs={val}")

    return changes


# MARK: - MCP Tool Schemas

TOOLS = [
    {
        "name": "popphone_quick_configure",
        "description": "One-sentence / one-call configuration for PopPhone! Pass a natural-language instruction (Chinese or English, e.g. '单击改成ChatGPT语音输入，双击改成Typeless，长按静音，切浅色主题') and/or structured fields (single, double, long, theme, language, timing) to update all settings atomically and hot-reload PopPhone.app.",
        "inputSchema": {
            "type": "object",
            "properties": {
                "instruction": {
                    "type": "string",
                    "description": "Natural-language one-sentence configuration instruction in Chinese or English.",
                },
                "single": {
                    "type": "object",
                    "properties": {"target": {"type": "string"}, "action": {"type": "string"}},
                },
                "double": {
                    "type": "object",
                    "properties": {"target": {"type": "string"}, "action": {"type": "string"}},
                },
                "long": {
                    "type": "object",
                    "properties": {"target": {"type": "string"}, "action": {"type": "string"}},
                },
                "theme": {"type": "string", "enum": ["dark", "light"]},
                "language": {"type": "string", "enum": ["zh", "en"]},
                "double_click_ms": {"type": "integer", "minimum": 180, "maximum": 500},
                "long_press_ms": {"type": "integer", "minimum": 300, "maximum": 1000},
            },
            "additionalProperties": False,
        },
    },
    {
        "name": "popphone_get_config",
        "description": "Read the current saved PopPhone handset button mappings (single, double, long press), theme, language, and timing settings.",
        "inputSchema": {"type": "object", "properties": {}, "additionalProperties": False},
    },
    {
        "name": "popphone_list_targets_and_actions",
        "description": "List all supported Agent/App targets and their valid actions.",
        "inputSchema": {"type": "object", "properties": {}, "additionalProperties": False},
    },
    {
        "name": "popphone_set_gesture",
        "description": "Configure the Native Union POP Phone single, double, or long press to a specific Agent/App target and feature action, then hot-reload PopPhone.app.",
        "inputSchema": {
            "type": "object",
            "properties": {
                "gesture": {"type": "string", "enum": ["single", "double", "long"]},
                "target": {"type": "string", "enum": list(TARGETS_AND_ACTIONS.keys())},
                "action": {"type": "string"},
                "custom_app_path": {"type": "string"},
                "url_string": {"type": "string"},
            },
            "required": ["gesture", "target", "action"],
            "additionalProperties": False,
        },
    },
    {
        "name": "popphone_apply_preset",
        "description": "Apply a built-in PopPhone quick preset and hot-reload PopPhone.app.",
        "inputSchema": {
            "type": "object",
            "properties": {"preset": {"type": "string", "enum": list(PRESETS.keys())}},
            "required": ["preset"],
            "additionalProperties": False,
        },
    },
    {
        "name": "popphone_set_preferences",
        "description": "Update PopPhone UI theme (dark/light), language (zh/en), double-click/long-press timing thresholds, or startup behavior.",
        "inputSchema": {
            "type": "object",
            "properties": {
                "theme": {"type": "string", "enum": ["dark", "light"]},
                "language": {"type": "string", "enum": ["zh", "en"]},
                "double_click_ms": {"type": "integer", "minimum": 180, "maximum": 500},
                "long_press_ms": {"type": "integer", "minimum": 300, "maximum": 1000},
                "launch_at_login": {"type": "boolean"},
                "start_minimized": {"type": "boolean"},
            },
            "additionalProperties": False,
        },
    },
    {
        "name": "popphone_trigger_test",
        "description": "Ask the running PopPhone.app to test-fire the saved single, double, or long press action immediately.",
        "inputSchema": {
            "type": "object",
            "properties": {"gesture": {"type": "string", "enum": ["single", "double", "long"]}},
            "required": ["gesture"],
            "additionalProperties": False,
        },
    },
]


def handle_tool_call(name: str, args: Dict[str, Any]) -> Dict[str, Any]:
    if name == "popphone_quick_configure":
        state = load_config()
        applied: List[str] = []

        if args.get("instruction"):
            applied.extend(apply_natural_language(state, str(args["instruction"])))

        slot_map = {"single": "singlePress", "double": "doublePress", "long": "longPress"}
        for short_key, slot_key in slot_map.items():
            if short_key in args and isinstance(args[short_key], dict):
                t = args[short_key].get("target")
                a = args[short_key].get("action")
                if t in TARGETS_AND_ACTIONS:
                    if not a or a not in TARGETS_AND_ACTIONS[t]:
                        a = TARGETS_AND_ACTIONS[t][0]
                    state["settings"][slot_key]["target"] = t
                    state["settings"][slot_key]["action"] = a
                    applied.append(f"{short_key}={t}:{a}")

        if "theme" in args:
            state["theme"] = args["theme"]
            applied.append(f"theme={args['theme']}")
        if "language" in args:
            state["language"] = args["language"]
            applied.append(f"language={args['language']}")
        if "double_click_ms" in args:
            state["settings"]["doubleClickMs"] = int(args["double_click_ms"])
            applied.append(f"doubleClickMs={args['double_click_ms']}")
        if "long_press_ms" in args:
            state["settings"]["longPressMs"] = int(args["long_press_ms"])
            applied.append(f"longPressMs={args['long_press_ms']}")

        if applied:
            save_config(state)
        return {
            "ok": True,
            "applied_changes": applied,
            "hot_reloaded": bool(applied) and platform.system() == "Darwin",
            "config": state,
        }

    if name == "popphone_get_config":
        return {"ok": True, "config_path": str(CONFIG_PATH), "config": load_config()}

    if name == "popphone_list_targets_and_actions":
        return {"ok": True, "targets": TARGETS_AND_ACTIONS, "presets": list(PRESETS.keys())}

    if name == "popphone_set_gesture":
        gesture = args.get("gesture")
        target = args.get("target")
        action = args.get("action")
        slot_map = {"single": "singlePress", "double": "doublePress", "long": "longPress"}
        if gesture not in slot_map:
            return {"ok": False, "error": f"Invalid gesture: {gesture}"}
        if target not in TARGETS_AND_ACTIONS:
            return {"ok": False, "error": f"Invalid target: {target}"}
        if action not in TARGETS_AND_ACTIONS[target]:
            return {"ok": False, "error": f"Invalid action '{action}' for '{target}'. Valid: {TARGETS_AND_ACTIONS[target]}"}
        state = load_config()
        slot = state["settings"][slot_map[gesture]]
        slot["target"] = target
        slot["action"] = action
        if args.get("custom_app_path"):
            p = Path(args["custom_app_path"])
            slot["customAppPath"] = str(p)
            slot["customAppName"] = p.stem
        if args.get("url_string"):
            slot["urlString"] = args["url_string"]
        save_config(state)
        return {"ok": True, "updated": {gesture: slot}, "hot_reloaded": platform.system() == "Darwin"}

    if name == "popphone_apply_preset":
        preset_name = args.get("preset")
        if preset_name not in PRESETS:
            return {"ok": False, "error": f"Unknown preset: {preset_name}"}
        state = load_config()
        for slot_key, spec in PRESETS[preset_name].items():
            state["settings"][slot_key]["target"] = spec["target"]
            state["settings"][slot_key]["action"] = spec["action"]
        save_config(state)
        return {"ok": True, "applied_preset": preset_name, "settings": state["settings"]}

    if name == "popphone_set_preferences":
        state = load_config()
        if "theme" in args:
            state["theme"] = args["theme"]
        if "language" in args:
            state["language"] = args["language"]
        if "double_click_ms" in args:
            state["settings"]["doubleClickMs"] = int(args["double_click_ms"])
        if "long_press_ms" in args:
            state["settings"]["longPressMs"] = int(args["long_press_ms"])
        if "launch_at_login" in args:
            state["settings"]["launchAtLogin"] = bool(args["launch_at_login"])
        if "start_minimized" in args:
            state["settings"]["startMinimized"] = bool(args["start_minimized"])
        save_config(state)
        return {"ok": True, "theme": state["theme"], "language": state["language"], "settings": state["settings"]}

    if name == "popphone_trigger_test":
        gesture = args.get("gesture", "single")
        post_macos_distributed_notification("com.heliospanda.PopPhone.triggerGesture", gesture)
        return {"ok": True, "triggered_gesture": gesture}

    return {"ok": False, "error": f"Unknown tool: {name}"}


def send_json(obj: Dict[str, Any]) -> None:
    sys.stdout.write(json.dumps(obj, ensure_ascii=False) + "\n")
    sys.stdout.flush()


def main() -> None:
    for line in sys.stdin:
        line = line.strip()
        if not line:
            continue
        try:
            req = json.loads(line)
        except json.JSONDecodeError:
            continue

        req_id = req.get("id")
        method = req.get("method")
        params = req.get("params") or {}

        if method == "initialize":
            send_json(
                {
                    "jsonrpc": "2.0",
                    "id": req_id,
                    "result": {
                        "protocolVersion": "2024-11-05",
                        "capabilities": {"tools": {}},
                        "serverInfo": {"name": "popphone-mcp", "version": "1.3.4"},
                    },
                }
            )
        elif method == "notifications/initialized":
            continue
        elif method == "tools/list":
            send_json({"jsonrpc": "2.0", "id": req_id, "result": {"tools": TOOLS}})
        elif method == "tools/call":
            tool_name = params.get("name", "")
            tool_args = params.get("arguments") or {}
            res = handle_tool_call(tool_name, tool_args)
            send_json(
                {
                    "jsonrpc": "2.0",
                    "id": req_id,
                    "result": {
                        "content": [{"type": "text", "text": json.dumps(res, indent=2, ensure_ascii=False)}],
                        "isError": not res.get("ok", False),
                    },
                }
            )
        elif req_id is not None:
            send_json(
                {
                    "jsonrpc": "2.0",
                    "id": req_id,
                    "error": {"code": -32601, "message": f"Method not found: {method}"},
                }
            )


if __name__ == "__main__":
    main()
