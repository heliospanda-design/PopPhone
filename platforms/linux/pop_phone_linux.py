#!/usr/bin/env python3
"""
PopPhone for Linux (Experimental Preview) — Microsoft Zune-styled button remapper
for Native Union POP Phone (USB-C, VID 0x2D1D, PID 0x000F).

PRIVACY GUARANTEE:
Pure hardware HID button-to-action mapper. Zero microphone/audio APIs, zero network calls,
and never captures or stores any voice or conversation content.
"""

import json
import os
import shutil
import subprocess
import threading
import time
import tkinter as tk
from pathlib import Path
from tkinter import ttk

try:
    import evdev
    from evdev import ecodes
except ImportError:
    evdev = None
    ecodes = None

CONFIG_PATH = Path.home() / ".config" / "pop-phone" / "linux-config.json"

ACTIONS = [
    ("media_play_pause", "播放 / 暂停 (Play/Pause)", "Media: Play / Pause"),
    ("media_next", "下一首 (Next Track)", "Media: Next Track"),
    ("media_prev", "上一首 (Previous Track)", "Media: Previous Track"),
    ("media_mute", "系统静音 (Mute)", "Media: System Mute"),
    ("chatgpt_dictation_current", "ChatGPT：当前对话语音输入 (Ctrl+Shift+D)", "ChatGPT: Dictate in Current Chat"),
    ("chatgpt_voice_current", "ChatGPT：在当前对话唤起语音聊天 (Ctrl+Shift+V)", "ChatGPT: Voice Chat in Current Chat"),
    ("chatgpt_voice_new", "ChatGPT：唤起新的语音聊天 (Ctrl+N + Ctrl+Shift+V)", "ChatGPT: Start New Voice Chat"),
    ("launch_app", "唤起指定程序 / 命令", "Launch App / Command"),
    ("open_url", "打开链接 (xdg-open)", "Open URL"),
    ("disabled", "不执行操作", "Disabled"),
]

DEFAULT_STATE = {
    "theme": "dark",
    "language": "zh",
    "settings": {
        "vendor_id": 0x2D1D,
        "product_id": 0x000F,
        "double_click_ms": 300,
        "long_press_ms": 480,
        "single": {"action": "media_play_pause", "target": ""},
        "double": {"action": "media_next", "target": ""},
        "long": {"action": "chatgpt_voice_current", "target": ""},
    },
}


def load_state() -> dict:
    if CONFIG_PATH.exists():
        try:
            return json.loads(CONFIG_PATH.read_text(encoding="utf-8"))
        except Exception:
            pass
    return json.loads(json.dumps(DEFAULT_STATE))


def save_state(state: dict) -> None:
    CONFIG_PATH.parent.mkdir(parents=True, exist_ok=True)
    CONFIG_PATH.write_text(json.dumps(state, indent=2, ensure_ascii=False), encoding="utf-8")


def send_shortcut(keys: str) -> None:
    if shutil.which("xdotool"):
        subprocess.Popen(["xdotool", "key", keys])
    elif shutil.which("ydotool"):
        # Basic fallback notice for Wayland users
        pass


def execute_binding(binding: dict) -> None:
    act = binding.get("action", "disabled")
    target = binding.get("target", "").strip()
    if act == "disabled":
        return
    if act == "media_play_pause" and shutil.which("playerctl"):
        subprocess.Popen(["playerctl", "play-pause"])
    elif act == "media_next" and shutil.which("playerctl"):
        subprocess.Popen(["playerctl", "next"])
    elif act == "media_prev" and shutil.which("playerctl"):
        subprocess.Popen(["playerctl", "previous"])
    elif act == "media_mute" and shutil.which("pactl"):
        subprocess.Popen(["pactl", "set-sink-mute", "@DEFAULT_SINK@", "toggle"])
    elif act == "chatgpt_dictation_current":
        send_shortcut("ctrl+shift+d")
    elif act == "chatgpt_voice_current":
        send_shortcut("ctrl+shift+v")
    elif act == "chatgpt_voice_new":
        send_shortcut("ctrl+n")
        time.sleep(0.22)
        send_shortcut("ctrl+shift+v")
    elif act == "launch_app" and target:
        subprocess.Popen(target, shell=True)
    elif act == "open_url" and target and shutil.which("xdg-open"):
        subprocess.Popen(["xdg-open", target])


class EvdevListener(threading.Thread):
    def __init__(self, get_settings, on_status, on_trigger):
        super().__init__(daemon=True)
        self.get_settings = get_settings
        self.on_status = on_status
        self.on_trigger = on_trigger
        self.stop_flag = False
        self._click_count = 0
        self._single_timer = None
        self._long_timer = None
        self._long_consumed = False
        self._is_down = False

    def _find_device(self, vid: int, pid: int):
        if evdev is None:
            return None
        for path in evdev.list_devices():
            try:
                dev = evdev.InputDevice(path)
                if dev.info.vendor == vid and dev.info.product == pid:
                    return dev
            except Exception:
                continue
        return None

    def run(self):
        if evdev is None:
            self.on_status(False, "evdev not installed (pip install evdev)")
            return
        while not self.stop_flag:
            cfg = self.get_settings()
            dev = self._find_device(cfg["vendor_id"], cfg["product_id"])
            if dev is None:
                self.on_status(False, "Awaiting Native Union POP Phone [2D1D:000F]")
                time.sleep(2.0)
                continue
            try:
                dev.grab()
                self.on_status(True, f"{dev.name} [{cfg['vendor_id']:04X}:{cfg['product_id']:04X}]")
                for event in dev.read_loop():
                    if self.stop_flag:
                        break
                    if event.type != ecodes.EV_KEY:
                        continue
                    if event.code in (ecodes.KEY_PLAYPAUSE, ecodes.KEY_PLAYCD, ecodes.KEY_PAUSECD):
                        if event.value == 1:
                            self._on_down()
                        elif event.value == 0:
                            self._on_up()
                    elif event.code == ecodes.KEY_VOICECOMMAND and event.value == 1:
                        self._fire("long")
            except Exception:
                self.on_status(False, "Handset disconnected / permission needed (see udev rule)")
                time.sleep(2.0)
            finally:
                try:
                    dev.ungrab()
                except Exception:
                    pass

    def _on_down(self):
        if self._is_down:
            return
        self._is_down = True
        self._long_consumed = False
        if self._single_timer:
            self._single_timer.cancel()
        cfg = self.get_settings()
        if cfg["long"]["action"] != "disabled":
            self._long_timer = threading.Timer(cfg["long_press_ms"] / 1000.0, self._on_hold_timeout)
            self._long_timer.start()

    def _on_hold_timeout(self):
        if not self._is_down:
            return
        self._long_consumed = True
        self._click_count = 0
        self._fire("long")

    def _on_up(self):
        self._is_down = False
        if self._long_timer:
            self._long_timer.cancel()
        if self._long_consumed:
            self._long_consumed = False
            return
        cfg = self.get_settings()
        self._click_count += 1
        if cfg["double"]["action"] == "disabled":
            self._click_count = 0
            self._fire("single")
            return
        if self._click_count >= 2:
            self._click_count = 0
            if self._single_timer:
                self._single_timer.cancel()
            self._fire("double")
            return
        self._single_timer = threading.Timer(cfg["double_click_ms"] / 1000.0, self._fire_single)
        self._single_timer.start()

    def _fire_single(self):
        self._click_count = 0
        self._fire("single")

    def _fire(self, gesture_key: str):
        cfg = self.get_settings()
        self.on_trigger(gesture_key.upper())
        execute_binding(cfg[gesture_key])


class ZuneLinuxApp(tk.Tk):
    def __init__(self):
        super().__init__()
        self.state_data = load_state()
        self.draft = json.loads(json.dumps(self.state_data["settings"]))
        self.title("PopPhone — Zune Edition (Linux Experimental)")
        self.geometry("720x510")
        self.resizable(False, False)

        self._build_ui()
        self._apply_theme()

        self.listener = EvdevListener(
            get_settings=lambda: self.state_data["settings"],
            on_status=lambda ok, msg: self.after(0, lambda: self.status_lbl.config(text=f"{'ONLINE' if ok else 'STANDBY'} // {msg}")),
            on_trigger=lambda g: self.after(0, lambda: self.footer_status.config(text=f"⚡ {g} PRESS")),
        )
        self.listener.start()

    def _build_ui(self):
        self.spine = tk.Frame(self, width=4, bg="#EC008C")
        self.spine.pack(side="left", fill="y")

        self.main = tk.Frame(self)
        self.main.pack(side="left", fill="both", expand=True)

        # Header
        self.header = tk.Frame(self.main)
        self.header.pack(fill="x", padx=26, pady=(20, 10))

        left_hdr = tk.Frame(self.header)
        left_hdr.pack(side="left")
        self.title_lbl = tk.Label(left_hdr, text="pop phone", font=("Sans", 28))
        self.title_lbl.pack(anchor="w")
        self.status_lbl = tk.Label(left_hdr, text="LINUX EXPERIMENTAL PREVIEW // USB HID [2D1D:000F]", font=("Monospace", 9, "bold"), fg="#EC008C")
        self.status_lbl.pack(anchor="w")

        right_hdr = tk.Frame(self.header)
        right_hdr.pack(side="right", anchor="n")
        tk.Button(right_hdr, text="☀ 浅色", command=lambda: self._set_theme("light"), relief="flat", padx=8).pack(side="left", padx=2)
        tk.Button(right_hdr, text="☾ 深色", command=lambda: self._set_theme("dark"), relief="flat", padx=8).pack(side="left", padx=(2, 8))
        tk.Button(right_hdr, text="中文", command=lambda: self._set_lang("zh"), relief="flat", padx=6).pack(side="left", padx=2)
        tk.Button(right_hdr, text="EN", command=lambda: self._set_lang("en"), relief="flat", padx=6).pack(side="left", padx=2)

        # Cards
        self.cards_frame = tk.Frame(self.main)
        self.cards_frame.pack(fill="both", expand=True, padx=26, pady=6)

        self.rows = {}
        for idx, (key, code, zh_lbl) in enumerate([
            ("single", "01 // SINGLE PRESS", "单击按键"),
            ("double", "02 // DOUBLE PRESS", "双击按键"),
            ("long", "03 // LONG PRESS", "长按按键"),
        ]):
            card = tk.Frame(self.cards_frame, bd=1, relief="solid", padx=12, pady=12)
            card.pack(fill="x", pady=6)
            lbl_box = tk.Frame(card)
            lbl_box.pack(side="left", padx=(0, 10))
            tk.Label(lbl_box, text=code, font=("Monospace", 8, "bold"), fg="#EC008C").pack(anchor="w")
            title_w = tk.Label(lbl_box, text=zh_lbl, font=("Sans", 12, "bold"), width=11, anchor="w")
            title_w.pack(anchor="w")

            var_act = tk.StringVar(value=self.draft[key]["action"])
            cb = ttk.Combobox(card, textvariable=var_act, values=[a[0] for a in ACTIONS], state="readonly", width=24)
            cb.pack(side="left", padx=6)
            cb.bind("<<ComboboxSelected>>", lambda _e, k=key: self._on_draft_change(k))

            var_tgt = tk.StringVar(value=self.draft[key]["target"])
            ent = tk.Entry(card, textvariable=var_tgt, width=22, relief="flat")
            ent.pack(side="left", padx=6, fill="x", expand=True)
            var_tgt.trace_add("write", lambda *_a, k=key: self._on_draft_change(k))

            tk.Button(card, text="测试 ▶", relief="flat", padx=8, command=lambda k=key: execute_binding(self.draft[k])).pack(side="right", padx=(6, 0))
            self.rows[key] = (card, lbl_box, title_w, var_act, var_tgt, ent)

        self.notice_lbl = tk.Label(
            self.cards_frame,
            text="⚠ 试用版说明：仅在 macOS 真机实测，Linux 版为社区试用版本。🔒 纯按键映射工具，无麦克风权限，绝不存储任何语音内容。",
            font=("Sans", 9),
            justify="left",
            wraplength=650,
        )
        self.notice_lbl.pack(anchor="w", pady=(8, 0))

        # Explicit Save / Revert Footer
        self.footer = tk.Frame(self.main, padx=26, pady=10)
        self.footer.pack(fill="x", side="bottom")
        self.footer_status = tk.Label(self.footer, text="READY", font=("Monospace", 9))
        self.footer_status.pack(side="left")

        self.btn_save = tk.Button(self.footer, text="保存设置", bg="#EC008C", fg="white", relief="flat", padx=14, pady=4, command=self._save)
        self.btn_save.pack(side="right")
        self.btn_revert = tk.Button(self.footer, text="还原", relief="flat", padx=10, pady=4, command=self._revert)
        self.btn_revert.pack(side="right", padx=8)
        self.unsaved_lbl = tk.Label(self.footer, text="", fg="#F26522", font=("Sans", 9, "bold"))
        self.unsaved_lbl.pack(side="right", padx=8)

    def _on_draft_change(self, key: str):
        _, _, _, var_act, var_tgt, _ = self.rows[key]
        self.draft[key]["action"] = var_act.get()
        self.draft[key]["target"] = var_tgt.get()
        self._refresh_unsaved()

    def _refresh_unsaved(self):
        dirty = json.dumps(self.draft, sort_keys=True) != json.dumps(self.state_data["settings"], sort_keys=True)
        zh = self.state_data["language"] == "zh"
        self.unsaved_lbl.config(text=("● 有未保存的修改" if zh else "● UNSAVED") if dirty else "")

    def _save(self):
        self.state_data["settings"] = json.loads(json.dumps(self.draft))
        save_state(self.state_data)
        self._refresh_unsaved()
        self.footer_status.config(text="✓ 设置已保存生效" if self.state_data["language"] == "zh" else "✓ SETTINGS SAVED")

    def _revert(self):
        self.draft = json.loads(json.dumps(self.state_data["settings"]))
        for k, (_, _, _, var_act, var_tgt, _) in self.rows.items():
            var_act.set(self.draft[k]["action"])
            var_tgt.set(self.draft[k]["target"])
        self._refresh_unsaved()

    def _set_theme(self, theme: str):
        self.state_data["theme"] = theme
        save_state(self.state_data)
        self._apply_theme()

    def _set_lang(self, lang: str):
        self.state_data["language"] = lang
        save_state(self.state_data)
        self._apply_theme()

    def _apply_theme(self):
        dark = self.state_data["theme"] == "dark"
        bg = "#111113" if dark else "#F4F3F6"
        card_bg = "#1B1B1F" if dark else "#FFFFFF"
        input_bg = "#25252B" if dark else "#EEEEF2"
        fg = "#FFFFFF" if dark else "#141418"
        muted = "#9999A6" if dark else "#5A5A66"
        footer_bg = "#17171B" if dark else "#EAE9EE"

        for w in (self, self.main, self.header, self.cards_frame):
            w.config(bg=bg)
        self.title_lbl.config(bg=bg, fg=fg)
        self.status_lbl.config(bg=bg)
        self.notice_lbl.config(bg=bg, fg=muted)
        self.footer.config(bg=footer_bg)
        self.footer_status.config(bg=footer_bg, fg=muted)
        self.unsaved_lbl.config(bg=footer_bg)

        for card, lbl_box, title_w, _, _, ent in self.rows.values():
            card.config(bg=card_bg)
            lbl_box.config(bg=card_bg)
            title_w.config(bg=card_bg, fg=fg)
            ent.config(bg=input_bg, fg=fg, insertbackground=fg)


if __name__ == "__main__":
    app = ZuneLinuxApp()
    app.mainloop()
