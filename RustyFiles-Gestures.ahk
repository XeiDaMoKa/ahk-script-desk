#Requires AutoHotkey v2.0
#SingleInstance Ignore

; RustyFiles Gestures. Launch manually; exit from the AutoHotkey tray icon.
; Change bindings here to match Keyboard and mouse > Shortcuts in RustyFiles.
; L/R/U/D = left/right/up/down; combine letters for turns, e.g. DR.
; AutoHotkey shortcut notation: ! = Alt, ^ = Ctrl, + = Shift.
Bindings := Map(
    "L",  "!{Left}",    ; Back
    "R",  "!{Right}",   ; Forward
    "U",  "^t",        ; New tab
    "D",  "^w"         ; Close tab
)
Step := 24             ; Screen pixels before a direction counts.
CoordMode("Mouse", "Screen")
A_IconTip := "RustyFiles Gestures"

; Only claim a right click if the pointer is over the active RustyFiles window.
#HotIf RustyTarget()
*RButton::ReadGesture()
#HotIf

RustyTarget() {
    hwnd := WinActive("ahk_exe rustyfiles.exe")
    if !hwnd
        return 0
    MouseGetPos(, , &hover)
    return hover = hwnd ? hwnd : 0
}

ReadGesture() {
    global Bindings, Step
    target := RustyTarget()
    if !target
        return
    MouseGetPos(&lastX, &lastY)
    path := ""
    previous := ""
    canceled := false

    loop {
        pressed := GetKeyState("RButton", "P")
        if RustyTarget() != target
            canceled := true
        MouseGetPos(&x, &y)
        dx := x - lastX
        dy := y - lastY
        if Max(Abs(dx), Abs(dy)) >= Step {
            dir := Abs(dx) >= Abs(dy) ? (dx < 0 ? "L" : "R") : (dy < 0 ? "U" : "D")
            if dir != previous {
                path .= dir
                previous := dir
                if StrLen(path) > 8
                    canceled := true
            }
            lastX := x
            lastY := y
        }
        if !pressed
            break
        Sleep(12)
    }

    if canceled || RustyTarget() != target
        return
    if path = "" {
        ; Our level-0 synthesized click does not re-trigger the mouse hotkey.
        SendLevel(0)
        SendEvent("{Blind}{RButton}")
    } else if Bindings.Has(path) {
        SendInput(Bindings[path])
    }
}
