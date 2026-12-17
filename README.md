# AHK Script Desk

A Windows GUI for editing and running AutoHotkey v2 scripts. Search by filename or code, keep unsaved drafts when switching scripts, and run, stop, or reload the saved version of a script.

## Download

- **[AHK Script Desk](https://github.com/XeiDaMoKa/ahk-script-desk/releases/latest/download/AHK-Script-Desk.ahk)** · [View source](AHK-Script-Desk.ahk)
- **[RustyFiles Gestures](https://github.com/XeiDaMoKa/ahk-script-desk/releases/latest/download/RustyFiles-Gestures.ahk)** (optional) · [View source](RustyFiles-Gestures.ahk)

## Getting started

1. Install [AutoHotkey v2](https://www.autohotkey.com/).
2. Save `AHK-Script-Desk.ahk` in your scripts folder and double-click it. On first launch the Desk opens its own folder. **Choose folder** switches folders and remembers your choice.
3. Select a script to edit it. **Ctrl+F** searches the script list by name, saved code, or draft text. **Ctrl+S** saves. **Run** and **Reload** use the saved code, not the draft.

Drag rows to reorder them. **Delete** sends a script to the Recycle Bin. To edit the Desk itself, select **This app**. **Save & restart** checks the new code and keeps a `.previous` backup. Only run or paste scripts you trust.

## RustyFiles Gestures

An optional AutoHotkey script for [RustyFiles](https://rustyfiles.com/), not an official add-on. Run it from the Desk or double-click it on its own. In the active RustyFiles window, hold the right mouse button, drag, and release:

| Gesture | Action |
| --- | --- |
| ← | Back |
| → | Forward |
| ↑ | New tab |
| ↓ | Close tab |

A normal right-click still opens the context menu. While the helper runs, right-drag is reserved for gestures and can replace RustyFiles' native right-drag Copy/Move menu. Stop it in the Desk or exit it from the AutoHotkey tray icon to restore native right-drag.

## License

[MIT](LICENSE)
