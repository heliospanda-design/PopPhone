# PopPhone for Linux (Experimental Preview / 试用版本)

> **⚠️ 测试声明 / Disclaimer**: 本项目仅在当前版本 macOS 上完成了真机实测。Linux 版本基于 `evdev` 独占抓取 POP Phone HID 节点 (`VID 0x2D1D / PID 0x000F`) + Zune 风格深/浅双主题界面实现，目前为**实验性试用版本**，欢迎在 Ubuntu / Fedora / Arch 上测试并提交 PR。

## 🔒 Privacy / 隐私保证
纯按键映射设置工具：不申请麦克风权限、不引入任何音频库、绝不接触或存储任何语音与对话内容。

## 🚀 Quick Start

```bash
# 1. Install udev rule so non-root user can read the POP Phone HID button
sudo cp platforms/linux/99-pop-phone.rules /etc/udev/rules.d/
sudo udevadm control --reload-rules && sudo udevadm trigger
sudo usermod -aG input "$USER"   # re-login required once

# 2. Install optional helpers & Python dependency
sudo apt install -y python3-tk playerctl xdotool
pip install -r platforms/linux/requirements.txt

# 3. Run PopPhone Zune Deck
python3 platforms/linux/pop_phone_linux.py
```
