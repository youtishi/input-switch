# Input Switch

Switch input sources with the same key on Macs sharing one keyboard.

[简体中文](README.md) · [Build and development](docs/development.md)

Input Switch is a macOS menu bar utility. It maps Caps Lock on **one keyboard you explicitly select** to F18. macOS then handles input-source switching. macOS chooses which input source to switch to. You can also use it on a single Mac. The app menus are currently in Simplified Chinese.

**Requires macOS 13 or later. Supports Apple Silicon and Intel.**

## Setup

1. Open Input Switch on the Mac the keyboard is connected to. Quit other remapping tools, turn Caps Lock off, then choose the physical keyboard (**键盘…**) and enable Input Switch (**开启**).
2. Go to **System Settings → Keyboard → Keyboard Shortcuts → Input Sources**. Edit the shortcut for **Select the previous input source** and press the remapped Caps Lock key to enter F18.
3. With Universal Control, move the pointer to the other Mac and repeat step 2 there. You do not need to install Input Switch on the other Mac.

The arrows on their own mean the mapping is not active. A filled background behind the arrows means the mapping is active. The app starts disabled on first launch and does not register itself at login unless you choose to.

## Disable, quit, or recover

- **Disable / 关闭:** remove the remap and stay disabled the next time the app opens.
- **Quit / 退出:** remove the remap for this run. If you quit while enabled, the app attempts to restore it the next time it opens.
- **Launch at login / 登录时启动:** open the app at login, independently of whether remapping is enabled.
- **Recovery / 恢复:** if you changed how the keyboard connects and the recovery action appears, run it before selecting the current connection. It only addresses this app's mapping or an obsolete record. It never clears all system remaps.

Disabling does not turn off built-in macOS shortcuts or input-source settings. The app does not record your typing or use the network. It does not support every keyboard or third-party remapping setup.

Local builds use an ad hoc signature and are not notarized. See [build and development](docs/development.md), [MIT license](LICENSE), and [upstream credits](NOTICE).
