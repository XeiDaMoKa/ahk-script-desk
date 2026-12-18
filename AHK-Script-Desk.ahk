#Requires AutoHotkey v2.0
#SingleInstance Ignore

; Portable GUI for ordinary AutoHotkey v2 scripts. No background service.
class ScriptDesk {
    __New() {
        this.prefDir := EnvGet("LOCALAPPDATA") "\AHK Script Desk"
        this.prefPath := this.prefDir "\settings.ini"
        previous := IniRead(this.prefPath, "General", "Folder", "")
        this.folder := DirExist(previous) ? previous : A_ScriptDir
        this.noTrayInclude := this.prefDir "\no-tray.inc"
        this.signature := ""
        this.rows := []
        this.searchHits := []
        this.searchIndex := 0
        this.searchQuery := ""
        this.searchTimer := ObjBindMethod(this, "SearchNow")
        this.collapsed := Map()
        this.collapsed.CaseSense := "Off"
        this.searchCollapsed := Map()
        this.searchCollapsed.CaseSense := "Off"
        this.treeQuery := ""
        this.matchedFiles := []
        this.editPath := ""
        this.original := ""
        this.clean := ""
        this.draftPath := this.prefDir "\drafts-v14.txt"
        this.drafts := Map()
        this.drafts.CaseSense := "Off"
        this.loadingDraft := false
        this.draftsDirty := false
        this.draftTimer := ObjBindMethod(this, "PersistDrafts")
        this.LoadDrafts()
        this.orderPath := this.prefDir "\sort-order.txt"
        this.order := []
        this.drag := 0
        try {
            savedOrder := RTrim(FileRead(this.orderPath, "UTF-8"), Chr(13) Chr(10))
            if savedOrder != ""
                this.order := StrSplit(savedOrder, Chr(10), Chr(13))
        }

        this.actionColors := Map()
        this.shaped := Map()
        this.zoomed := false
        this.layoutKey := ""
        this.startOuter := 0
        this.cardPaint := Map()
        this.listBusy := false
        this.selfPath := A_ScriptFullPath
        g := this.gui := Gui("-Caption -Border +MinSize960x575", "AHK Script Desk v0.1.2")
        g.BackColor := "1C0028"
        g.MarginX := 22
        g.MarginY := 16
        this.frameHandler := ObjBindMethod(this, "OwnClientFrame")
        OnMessage(0x83, this.frameHandler)
        this.accentBar := this.AddCard("x22 y30 w976 h3", 2, 0xFF5500)
        try {
            dark := 1
            if DllCall("dwmapi\DwmSetWindowAttribute", "Ptr", g.Hwnd, "UInt", 20, "Int*", &dark, "UInt", 4, "Int")
                DllCall("dwmapi\DwmSetWindowAttribute", "Ptr", g.Hwnd, "UInt", 19, "Int*", &dark, "UInt", 4)
            corners := 1, border := 0xFFFFFFFE, caption := 0x28001C, captionText := 0xE9CAE2
            DllCall("dwmapi\DwmSetWindowAttribute", "Ptr", g.Hwnd, "UInt", 33, "UInt*", &corners, "UInt", 4)
            DllCall("dwmapi\DwmSetWindowAttribute", "Ptr", g.Hwnd, "UInt", 34, "UInt*", &border, "UInt", 4)
            DllCall("dwmapi\DwmSetWindowAttribute", "Ptr", g.Hwnd, "UInt", 35, "UInt*", &caption, "UInt", 4)
            DllCall("dwmapi\DwmSetWindowAttribute", "Ptr", g.Hwnd, "UInt", 36, "UInt*", &captionText, "UInt", 4)
        }

        g.SetFont("s9 Bold cFF5500", "Comfortaa")
        g.Add("Text", "x22 y6 w360 h18", "AUTOHOTKEY V2 WORKSPACE   /   V0.1.2")
        g.SetFont("s23 Bold cFF5500", "Comfortaa")
        g.Add("Text", "x20 y44 w448 h35 +0x200", "Script Desk")
        g.SetFont("s10 Norm cD9BFE5", "Comfortaa")
        this.minimizeBtn := this.AddButton("x890 y4 w30 h22", "−", "soft", (*) => this.MinimizeDesk())
        this.maximizeBtn := this.AddButton("x929 y4 w30 h22", "+", "soft", (*) => this.ToggleMaximize())
        this.closeBtn := this.AddButton("x968 y4 w30 h22", "×", "soft", (*) => this.Close())
        this.newBtn := this.AddButton("x890 y44 w108 h35", "+ New script", "accent", (*) => this.NewScript())

        this.leftCard := this.AddCard("x12 y88 w343 h490", 32)
        this.rightCard := this.AddCard("x359 y88 w649 h490", 34)
        g.SetFont("s9 Bold cFF5500", "Comfortaa")
        g.Add("Text", "x22 y101 w72 h21 Background260D32", "SCRIPTS")
        this.countLabel := g.Add("Text", "x100 y101 w245 h21 cCDA9D5 Right Background260D32", "")
        g.SetFont("s10 Norm cD9BFE5", "Comfortaa")
        this.filter := g.Add("Edit", "x22 y126 w323 h31 -E0x200 -E0x10000 -0x800000 Background291035")
        DllCall("SendMessageW", "Ptr", this.filter.Hwnd, "UInt", 0x1501, "Ptr", 1, "Str", "Search names or code...", "Ptr")
        this.filter.OnEvent("Change", (*) => SetTimer(this.searchTimer, -150))
        this.scriptHeader := g.Add("Text", "x22 y167 w211 h24 +0x200 Background351744 cFF5500", "    Script")
        this.statusHeader := g.Add("Text", "x237 y167 w108 h24 +0x200 Background351744 cFF5500", "   Status")
        this.list := g.Add("ListView", "x22 y195 w323 h287 -Hdr -Multi -E0x200 -E0x10000 -0x800000 +LV0x10020 Background30133D cD9BFE5", ["Script", "Status"])
        this.list.ModifyCol(1, 216)
        this.list.ModifyCol(2, 88)
        this.list.OnEvent("ItemSelect", (ctrl, row, isSelected) => isSelected ? this.SelectScript(row) : 0)
        this.renameBtn := this.AddButton("x22 y492 w155 h33", "Rename", "soft", (*) => this.RenameScript())
        this.deleteBtn := this.AddButton("x189 y492 w156 h33", "Delete", "soft", (*) => this.RecycleScript())
        this.chooseBtn := this.AddButton("x22 y535 w112 h36", "Choose folder", "soft", (*) => this.ChooseFolder())
        this.folderBtn := this.AddButton("x142 y535 w102 h36", "Open folder", "soft", (*) => this.OpenFolder())
        this.refreshBtn := this.AddButton("x252 y535 w93 h36", "Refresh", "soft", (*) => this.Refresh())

        g.SetFont("s9 Bold cFF5500", "Comfortaa")
        this.contextLabel := g.Add("Text", "x370 y101 w320 h21 Background260D32", "EDITOR")
        g.SetFont("s15 Bold cFF5500", "Comfortaa")
        this.editorLabel := g.Add("Text", "x368 y123 w474 h30 Background260D32", "Choose a script")
        g.SetFont("s10 Norm cD9BFE5", "Comfortaa")
        this.runBtn := this.AddButton("x370 y165 w67 h36", "Run", "teal", (*) => this.ControlScript("Run"))
        this.stopBtn := this.AddButton("x445 y165 w65 h36", "Stop", "soft", (*) => this.ControlScript("Stop"))
        this.reloadBtn := this.AddButton("x518 y165 w83 h36", "Reload", "soft", (*) => this.ControlScript("Reload"))
        this.resetBtn := this.AddButton("x609 y165 w117 h36", "Reset draft", "soft", (*) => this.ResetDraft())
        this.trayCheck := g.Add("CheckBox", "x855 y123 w143 h30 -Wrap", "Hide tray icon")
        this.trayCheck.OnEvent("Click", (*) => this.SetScriptTrayHidden(this.trayCheck.Value = 1))
        this.saveBtn := this.AddButton("x855 y165 w143 h36", "Save", "accent", (*) => this.Save())

        g.SetFont("s11 Norm cD9BFE5", "Consolas")
        this.editor := g.Add("Edit", "x370 y211 w628 h311 -E0x200 -E0x10000 -0x800000 Multi HScroll WantTab -Wrap Limit1000000 +0x100 ReadOnly Background30133D", "Select a script on the left, or create one with + New script.")
        g.SetFont("s9 Norm cCDA9D5", "Comfortaa")
        this.editorHelp := g.Add("Text", "x370 y535 w476 h35 Background260D32", "* Unsaved draft  |  Ctrl+S to save  |  Ctrl+F to search scripts")
        this.nextHitBtn := this.AddButton("x855 y535 w143 h34 Hidden", "Next match", "accent", (*) => this.NextSearchHit())
        this.folderLine := g.Add("Text", "x22 y581 w976 h18 +0x8000", "")
        this.status := g.Add("Text", "x22 y604 w976 h32 cFF5500", "Select to edit. Drag rows to reorder.")
        this.editor.OnEvent("Change", (*) => this.EditorChanged())
        g.OnEvent("Size", (gui, minMax, width, height) => this.Resize(minMax, width, height))
        g.OnEvent("Close", (*) => this.Close())
        g.OnEvent("Escape", (*) => 1)
        this.Darken(this.list.Hwnd)
        this.Darken(this.editor.Hwnd)
        this.Darken(this.filter.Hwnd)
        this.Refresh()
        g.Show("w1020 h640 Hide")
        DllCall("user32\SetWindowPos", "Ptr", g.Hwnd, "Ptr", 0, "Int", 0, "Int", 0
            , "Int", 0, "Int", 0, "UInt", 0x37, "Int")
        this.startOuter := this.OuterSize()
        if this.startOuter
            this.layoutKey := "0:" this.startOuter.w ":" this.startOuter.h
        this.ShapeControls()
        this.traceSince := A_TickCount
        this.traceRows := []
        this.traceLast := ""
        this.traceTimer := ObjBindMethod(this, "TraceBounds")
        DllCall("user32\ShowWindow", "Ptr", g.Hwnd, "Int", 5)
        this.TraceBounds()
        SetTimer(this.traceTimer, 125)
    }

    ; This window draws its own chrome. Keep standard frame handling when maximized.
    OwnClientFrame(wParam, lParam, msg, hwnd) {
        if hwnd = this.gui.Hwnd && wParam && !DllCall("user32\IsZoomed", "Ptr", hwnd, "Int")
            return 0
    }

    ; Observe startup without moving or redrawing the window.
    TraceBounds() {
        elapsed := A_TickCount - this.traceSince
        if elapsed > 12000
            SetTimer(this.traceTimer, 0)
        rect := Buffer(16, 0)
        hwnd := this.gui.Hwnd
        if !DllCall("user32\GetWindowRect", "Ptr", hwnd, "Ptr", rect, "Int")
            return
        x := NumGet(rect, 0, "Int"), y := NumGet(rect, 4, "Int")
        w := NumGet(rect, 8, "Int") - x, h := NumGet(rect, 12, "Int") - y
        dpi := DllCall("user32\GetDpiForWindow", "Ptr", hwnd, "UInt")
        origin := Buffer(8, 0), client := Buffer(16, 0), visible := Buffer(16, 0)
        DllCall("user32\ClientToScreen", "Ptr", hwnd, "Ptr", origin, "Int")
        DllCall("user32\GetClientRect", "Ptr", hwnd, "Ptr", client, "Int")
        clientInfo := (NumGet(origin, 0, "Int") - x) "," (NumGet(origin, 4, "Int") - y)
            . " " NumGet(client, 8, "Int") "x" NumGet(client, 12, "Int")
        visibleInfo := "-"
        if !DllCall("dwmapi\DwmGetWindowAttribute", "Ptr", hwnd, "UInt", 9, "Ptr", visible, "UInt", 16, "Int") {
            vx := NumGet(visible, 0, "Int"), vy := NumGet(visible, 4, "Int")
            visibleInfo := (vx-x) "," (vy-y) " " (NumGet(visible, 8, "Int")-vx) "x" (NumGet(visible, 12, "Int")-vy)
        }
        this.editor.GetPos(&ex, &ey, &ew, &eh)
        this.list.GetPos(&lx, &ly, &lw, &lh)
        sample := "window " x "," y " " w "x" h " | DPI " dpi
            . " | client " clientInfo " | visible frame " visibleInfo
            . " | editor " ex "," ey " " ew "x" eh " | list " lx "," ly " " lw "x" lh
        if sample != this.traceLast {
            this.traceLast := sample
            this.traceRows.Push(elapsed "ms: " sample)
        }
    }

    CopyStartupTrace() {
        report := "Script Desk v0.1.2 startup sizing"
        for line in this.traceRows
            report .= Chr(13) Chr(10) line
        A_Clipboard := report
        this.Say("Startup sizes copied.")
    }

    AddCard(options, radius, fill := 0x260D32) {
        ctrl := this.gui.Add("Picture", options)
        this.cardPaint[ctrl.Hwnd] := {title: "", fill: fill, bg: 0x1C0028, radius: radius, key: ""}
        return ctrl
    }

    AddButton(options, label, style, handler) {
        ctrl := this.gui.Add("Picture", options)
        header := RegExMatch(options, "\by(4|44)\b")
        this.actionColors[ctrl.Hwnd] := {title: label, active: true, fill: 0x772218, bg: header ? 0x1C0028 : 0x260D32, radius: 17, key: ""}
        ctrl.OnEvent("Click", (*) => this.actionColors[ctrl.Hwnd].active ? handler() : 0)
        return ctrl
    }

    EnableAction(ctrl, active) {
        state := this.actionColors[ctrl.Hwnd]
        if state.active != active {
            state.active := active
            this.PaintButton(ctrl)
        }
    }

    SetButtonCaption(ctrl, label) {
        state := this.actionColors[ctrl.Hwnd]
        if state.title != label {
            state.title := label
            this.PaintButton(ctrl)
        }
    }

    PaintButton(ctrl) {
        state := this.actionColors[ctrl.Hwnd]
        this.PaintSurface(ctrl, state, state.active ? 0xF2DDF7 : 0xC4A5C9)
    }

    Bgr(rgb) {
        return ((rgb & 0xFF) << 16) | (rgb & 0xFF00) | ((rgb >> 16) & 0xFF)
    }

    ; Keep native controls rectangular; draw smooth squircle surfaces into bitmaps.
    PaintSurface(ctrl, state, ink := 0) {
        rect := Buffer(16, 0)
        if !DllCall("user32\GetClientRect", "Ptr", ctrl.Hwnd, "Ptr", rect, "Int")
            return
        w := NumGet(rect, 8, "Int"), h := NumGet(rect, 12, "Int")
        if w < 1 || h < 1
            return
        key := w ":" h ":" ink ":" state.title
        if key == state.key
            return
        screen := DllCall("user32\GetDC", "Ptr", ctrl.Hwnd, "Ptr")
        if !screen
            return
        srcDC := 0, destDC := 0, hi := 0, bmp := 0, oldHi := 0, oldBmp := 0
        bgBrush := 0, shapeBrush := 0, oldBrush := 0, oldPen := 0, font := 0, oldFont := 0
        try {
            srcDC := DllCall("gdi32\CreateCompatibleDC", "Ptr", screen, "Ptr")
            destDC := DllCall("gdi32\CreateCompatibleDC", "Ptr", screen, "Ptr")
            hi := DllCall("gdi32\CreateCompatibleBitmap", "Ptr", screen, "Int", w*2, "Int", h*2, "Ptr")
            bmp := DllCall("gdi32\CreateCompatibleBitmap", "Ptr", screen, "Int", w, "Int", h, "Ptr")
            if !srcDC || !destDC || !hi || !bmp
                return
            oldHi := DllCall("gdi32\SelectObject", "Ptr", srcDC, "Ptr", hi, "Ptr")
            oldBmp := DllCall("gdi32\SelectObject", "Ptr", destDC, "Ptr", bmp, "Ptr")
            large := Buffer(16, 0)
            NumPut("Int", w*2, "Int", h*2, large, 8)
            bgBrush := DllCall("gdi32\CreateSolidBrush", "UInt", this.Bgr(state.bg), "Ptr")
            shapeBrush := DllCall("gdi32\CreateSolidBrush", "UInt", this.Bgr(state.fill), "Ptr")
            if !bgBrush || !shapeBrush
                return
            DllCall("user32\FillRect", "Ptr", srcDC, "Ptr", large, "Ptr", bgBrush)
            oldBrush := DllCall("gdi32\SelectObject", "Ptr", srcDC, "Ptr", shapeBrush, "Ptr")
            nullPen := DllCall("gdi32\GetStockObject", "Int", 8, "Ptr")
            oldPen := DllCall("gdi32\SelectObject", "Ptr", srcDC, "Ptr", nullPen, "Ptr")
            radius := Min(Round(state.radius * A_ScreenDPI / 48), Min(w, h))
            p := this.ShapePoints(w*2, h*2, radius)
            DllCall("gdi32\Polygon", "Ptr", srcDC, "Ptr", p, "Int", 52, "Int")
            if state.title != "" {
                font := DllCall("gdi32\CreateFontW", "Int", -Round(20*A_ScreenDPI/72), "Int", 0
                    , "Int", 0, "Int", 0, "Int", 500, "UInt", 0, "UInt", 0, "UInt", 0, "UInt", 1
                    , "UInt", 0, "UInt", 0, "UInt", 4, "UInt", 0, "Str", "Comfortaa", "Ptr")
                if font
                    oldFont := DllCall("gdi32\SelectObject", "Ptr", srcDC, "Ptr", font, "Ptr")
                DllCall("gdi32\SetTextColor", "Ptr", srcDC, "UInt", this.Bgr(ink), "UInt")
                DllCall("gdi32\SetBkMode", "Ptr", srcDC, "Int", 1, "Int")
                DllCall("user32\DrawTextW", "Ptr", srcDC, "Str", state.title, "Int", -1, "Ptr", large, "UInt", 0x825, "Int")
            }
            DllCall("gdi32\SetStretchBltMode", "Ptr", destDC, "Int", 4, "Int")
            DllCall("gdi32\SetBrushOrgEx", "Ptr", destDC, "Int", 0, "Int", 0, "Ptr", 0)
            if !DllCall("gdi32\StretchBlt", "Ptr", destDC, "Int", 0, "Int", 0, "Int", w, "Int", h
                , "Ptr", srcDC, "Int", 0, "Int", 0, "Int", w*2, "Int", h*2, "UInt", 0xCC0020, "Int")
                return
            DllCall("gdi32\SelectObject", "Ptr", destDC, "Ptr", oldBmp, "Ptr")
            oldBmp := 0
            ctrl.Value := "HBITMAP:*" bmp
            state.key := key
        } finally {
            if oldFont
                DllCall("gdi32\SelectObject", "Ptr", srcDC, "Ptr", oldFont, "Ptr")
            if oldPen
                DllCall("gdi32\SelectObject", "Ptr", srcDC, "Ptr", oldPen, "Ptr")
            if oldBrush
                DllCall("gdi32\SelectObject", "Ptr", srcDC, "Ptr", oldBrush, "Ptr")
            if oldHi
                DllCall("gdi32\SelectObject", "Ptr", srcDC, "Ptr", oldHi, "Ptr")
            if oldBmp
                DllCall("gdi32\SelectObject", "Ptr", destDC, "Ptr", oldBmp, "Ptr")
            for hObj in [font, bgBrush, shapeBrush, hi, bmp]
                if hObj
                    DllCall("gdi32\DeleteObject", "Ptr", hObj, "Int")
            for dc in [srcDC, destDC]
                if dc
                    DllCall("gdi32\DeleteDC", "Ptr", dc, "Int")
            DllCall("user32\ReleaseDC", "Ptr", ctrl.Hwnd, "Ptr", screen, "Int")
        }
    }

    Darken(hwnd) {
        if hwnd
            try DllCall("uxtheme\SetWindowTheme", "Ptr", hwnd, "Str", "DarkMode_Explorer", "Ptr", 0, "Int")
    }

    Squircle(ctrl, radiusDip) {
        dims := Buffer(16, 0)
        if !DllCall("user32\GetWindowRect", "Ptr", ctrl.Hwnd, "Ptr", dims, "Int")
            return
        w := NumGet(dims, 8, "Int") - NumGet(dims, 0, "Int")
        h := NumGet(dims, 12, "Int") - NumGet(dims, 4, "Int")
        r := Min(Round(radiusDip * A_ScreenDPI / 96), Floor(Min(w, h) / 2))
        if r < 2
            return
        key := w ":" h ":" r
        if this.shaped.Has(ctrl.Hwnd) && this.shaped[ctrl.Hwnd] = key
            return
        points := this.ShapePoints(w, h, r), n := 52
        region := DllCall("gdi32\CreatePolygonRgn", "Ptr", points, "Int", n, "Int", 2, "Ptr")
        if !region
            return
        this.shaped[ctrl.Hwnd] := key
        if !DllCall("user32\SetWindowRgn", "Ptr", ctrl.Hwnd, "Ptr", region, "Int", 1, "Int") {
            this.shaped.Delete(ctrl.Hwnd)
            DllCall("gdi32\DeleteObject", "Ptr", region)
        }
    }

    ShapePoints(w, h, r) {
        centers := [[w-r, r], [w-r, h-r], [r, h-r], [r, r]]
        points := Buffer(4 * 13 * 8, 0), n := 0
        for corner, center in centers {
            Loop 13 {
                a := ((corner - 2) * 90 + (A_Index - 1) * 7.5) * 0.0174532925199433
                c := Cos(a), t := Sin(a)
                x := center[1] + r * (c < 0 ? -1 : 1) * (Abs(c) ** (2/3))
                y := center[2] + r * (t < 0 ? -1 : 1) * (Abs(t) ** (2/3))
                NumPut("Int", Round(x), "Int", Round(y), points, n * 8)
                n += 1
            }
        }
        return points
    }

    ShapeControls() {
        hwnd := this.gui.Hwnd
        if DllCall("user32\IsZoomed", "Ptr", hwnd, "Int") {
            if !this.zoomed {
                this.zoomed := true
                if this.shaped.Has(hwnd)
                    this.shaped.Delete(hwnd)
                DllCall("user32\SetWindowRgn", "Ptr", hwnd, "Ptr", 0, "Int", 1, "Int")
            }
        } else {
            this.zoomed := false
            this.Squircle(this.gui, 31)
        }
        for ctrl in [this.accentBar, this.leftCard, this.rightCard]
            this.PaintSurface(ctrl, this.cardPaint[ctrl.Hwnd])
        this.Squircle(this.scriptHeader, 8)
        this.Squircle(this.statusHeader, 8)
        this.Squircle(this.list, 18)
        for ctrl in [this.newBtn, this.minimizeBtn, this.maximizeBtn, this.closeBtn, this.renameBtn, this.deleteBtn, this.chooseBtn, this.folderBtn, this.refreshBtn, this.runBtn, this.stopBtn, this.reloadBtn, this.resetBtn, this.saveBtn, this.nextHitBtn]
            this.PaintButton(ctrl)
        this.Squircle(this.filter, 9)
        this.Squircle(this.editor, 13)
    }

    OuterSize() {
        rect := Buffer(16, 0)
        if !DllCall("user32\GetWindowRect", "Ptr", this.gui.Hwnd, "Ptr", rect, "Int")
            return 0
        return {w: NumGet(rect, 8, "Int") - NumGet(rect, 0, "Int")
            , h: NumGet(rect, 12, "Int") - NumGet(rect, 4, "Int")}
    }

    Resize(minMax, width, height) {
        if minMax = -1 || !this.startOuter
            return
        outer := this.OuterSize()
        if !outer
            return
        ; Windows can report a smaller client box after the frame is recalculated,
        ; even when the outside did not resize. Ignore those events.
        layoutKey := minMax ":" outer.w ":" outer.h
        if layoutKey == this.layoutKey
            return
        this.layoutKey := layoutKey
        if minMax = 0 {
            width := 1020 + Round((outer.w - this.startOuter.w) * 96 / A_ScreenDPI)
            height := 640 + Round((outer.h - this.startOuter.h) * 96 / A_ScreenDPI)
        }
        this.accentBar.Move(,,width-44)
        this.leftCard.Move(,,,height-150)
        this.rightCard.Move(,,width-371,height-150)
        this.newBtn.Move(width-130)
        this.minimizeBtn.Move(width-130)
        this.maximizeBtn.Move(width-91)
        this.closeBtn.Move(width-52)
        this.trayCheck.Move(width-165)
        this.saveBtn.Move(width-165)
        this.list.Move(,,,height-353)
        this.editor.Move(,,width-392,height-329)
        this.editorLabel.Move(,,width-546)
        this.editorHelp.Move(,height-105,width-544)
        this.nextHitBtn.Move(width-165,height-105)
        this.renameBtn.Move(,height-148)
        this.deleteBtn.Move(,height-148)
        for ctrl in [this.chooseBtn, this.folderBtn, this.refreshBtn]
            ctrl.Move(,height-105)
        this.folderLine.Move(,height-59,width-44)
        this.status.Move(,height-36,width-44)
        this.ShapeControls()
    }

    ChooseFolder() {
        folder := DirSelect("*" this.folder, 0, "Choose the folder containing your AutoHotkey scripts")
        if folder = "" || folder = this.folder
            return
        this.RememberDraft()
        this.ClearEditor()
        this.folder := folder
        this.filter.Value := ""
        SetTimer(this.searchTimer, 0)
        this.searchQuery := ""
        this.searchHits := []
        this.searchIndex := 0
        this.SyncNextMatch()
        try {
            DirCreate(this.prefDir)
            IniWrite(folder, this.prefPath, "General", "Folder")
        }
        this.Refresh()
        this.Say("Showing scripts in " folder)
    }

    OpenFolder() {
        try Run('"' this.folder '"')
        catch as err
            this.Say(err.Message)
    }

    Selected() {
        return this.RowPath(this.list.GetNext())
    }

    OrderedFiles(files) {
        if files = "" || this.order.Length = 0
            return files
        remaining := Map()
        remaining.CaseSense := "Off"
        sorted := StrSplit(files, Chr(10)), result := ""
        for path in sorted
            remaining[path] := path
        for path in this.order {
            if remaining.Has(path) {
                result .= remaining[path] Chr(10)
                remaining.Delete(path)
            }
        }
        for path in sorted {
            if remaining.Has(path)
                result .= path Chr(10)
        }
        return RTrim(result, Chr(10))
    }

    SaveOrder(items, folder) {
        newOrder := []
        for path in this.order {
            SplitPath(path,, &dir)
            if RTrim(dir, "\") != RTrim(folder, "\")
                newOrder.Push(path)
        }
        for path in items
            newOrder.Push(path)
        this.order := newOrder
        value := ""
        for path in newOrder
            value .= path Chr(10)
        try {
            DirCreate(this.prefDir)
            this.WriteFile(this.orderPath, value, FileExist(this.orderPath) != "")
            return true
        } catch as err {
            this.Say("Order changed for this session, but could not save it: " err.Message)
            return false
        }
    }

    ListHit() {
        point := Buffer(8, 0), client := Buffer(16, 0), hit := Buffer(24, 0)
        if !DllCall("user32\GetCursorPos", "Ptr", point, "Int")
            return 0
        DllCall("user32\ScreenToClient", "Ptr", this.list.Hwnd, "Ptr", point)
        DllCall("user32\GetClientRect", "Ptr", this.list.Hwnd, "Ptr", client)
        x := NumGet(point, 0, "Int"), y := NumGet(point, 4, "Int")
        if x < 0 || y < 0 || x >= NumGet(client, 8, "Int") || y >= NumGet(client, 12, "Int")
            return 0
        NumPut("Int", x, "Int", y, hit)
        row := DllCall("user32\SendMessageW", "Ptr", this.list.Hwnd, "UInt", 0x1012, "Ptr", 0, "Ptr", hit, "Ptr") + 1
        if row = 0 && this.rows.Length {
            ; The native hit test can miss empty space on a valid report row.
            top := DllCall("user32\SendMessageW", "Ptr", this.list.Hwnd, "UInt", 0x1027, "Ptr", 0, "Ptr", 0, "Ptr")
            rect := Buffer(16, 0)
            if DllCall("user32\SendMessageW", "Ptr", this.list.Hwnd, "UInt", 0x100E, "Ptr", top, "Ptr", rect, "Ptr") {
                rowTop := NumGet(rect, 4, "Int")
                rowHeight := NumGet(rect, 12, "Int") - rowTop
                if rowHeight > 0 && y >= rowTop {
                    candidate := top + 1 + Floor((y - rowTop) / rowHeight)
                    if candidate <= this.rows.Length
                        row := candidate
                }
            }
        }
        return {row: row, x: x, y: y}
    }

    MinimizeDesk() {
        DllCall("user32\ShowWindow", "Ptr", this.gui.Hwnd, "Int", 6)
    }

    ; Borderless chrome avoids the legacy frame caused by clipping a caption.
    ToggleMaximize() {
        hwnd := this.gui.Hwnd
        maximized := DllCall("user32\IsZoomed", "Ptr", hwnd, "Int")
        DllCall("user32\ShowWindow", "Ptr", hwnd, "Int", maximized ? 9 : 3)
        this.SetButtonCaption(this.maximizeBtn, maximized ? "+" : "□")
        this.ShapeControls()
    }

    PressWindow() {
        hwnd := this.gui.Hwnd
        screen := Buffer(8, 0), client := Buffer(8, 0), bounds := Buffer(16, 0)
        if DllCall("user32\GetCursorPos", "Ptr", screen, "Int") {
            sx := NumGet(screen, 0, "Int"), sy := NumGet(screen, 4, "Int")
            NumPut("Int", sx, "Int", sy, client)
            DllCall("user32\ScreenToClient", "Ptr", hwnd, "Ptr", client)
            DllCall("user32\GetClientRect", "Ptr", hwnd, "Ptr", bounds)
            x := NumGet(client, 0, "Int"), y := NumGet(client, 4, "Int")
            scale := A_ScreenDPI / 96, w := NumGet(bounds, 8, "Int")
            if x >= 18*scale && x < w - 148*scale && y >= 4*scale && y < 29*scale {
                this.drag := 0
                DllCall("user32\ReleaseCapture")
                mouseParam := (sx & 0xFFFF) | ((sy & 0xFFFF) << 16)
                DllCall("user32\PostMessageW", "Ptr", hwnd, "UInt", 0xA1, "Ptr", 2, "Ptr", mouseParam, "Int")
                return
            }
        }
        this.DragStart()
    }

    DragStart() {
        this.drag := 0
        where := this.ListHit()
        if IsObject(where) && where.row > 0 && where.row <= this.rows.Length && !this.listBusy {
            item := this.rows[where.row]
            this.drag := {path: item.path, group: item.group, folder: this.folder, x: where.x, y: where.y}
        }
    }

    DragFinish() {
        source := this.drag
        this.drag := 0
        if !IsObject(source) || source.folder != this.folder
            return
        target := this.ListHit()
        if !IsObject(target) || target.row < 1 || target.row > this.rows.Length
            return
        moved := Max(Abs(target.x - source.x), Abs(target.y - source.y))
        if source.group {
            item := this.rows[target.row]
            if moved < 6 && item.group && item.path = source.path
                this.ToggleGroup(target.row)
            return
        }
        if moved < 6
            return
        if Trim(this.filter.Value) != "" {
            this.Say("Clear the search before rearranging the list.")
            return
        }
        targetPath := this.RowPath(target.row)
        if targetPath = "" || targetPath = source.path
            return
        SplitPath(source.path,, &fromDir)
        SplitPath(targetPath,, &toDir)
        if fromDir != toDir {
            this.Say("Drag scripts within the same folder to reorder them.")
            return
        }
        paths := [], from := 0, to := 0
        for row in this.rows {
            if row.group
                continue
            SplitPath(row.path,, &dir)
            if dir != fromDir
                continue
            paths.Push(row.path)
            if row.path = source.path
                from := paths.Length
            if row.path = targetPath
                to := paths.Length
        }
        if !from || !to || from = to
            return
        paths.InsertAt(to, paths.RemoveAt(from))
        saved := this.SaveOrder(paths, fromDir)
        this.Refresh(true, this.editPath)
        if saved
            this.Say("Script order saved.")
    }

    RenameScript() {
        path := this.editPath
        if !this.CanManageFile(path)
            return
        SplitPath(path, &oldName, &dir)
        result := InputBox("New script name:", "Rename script", "w410 h126", oldName)
        if result.Result != "OK"
            return
        name := this.ScriptName(result.Value)
        if name = "" {
            this.Say("Enter a valid Windows file name.")
            return
        }
        dest := RTrim(dir, "\") "\" name
        if path == dest
            return
        if FileExist(dest) && path != dest {
            this.Say("That name is already in use.")
            return
        }
        if !this.CanManageFile(path)
            return
        this.RememberDraft()
        try {
            if path = dest {
                if !DllCall("kernel32\MoveFileExW", "Str", path, "Str", dest, "UInt", 8, "Int")
                    throw OSError(A_LastError)
            } else {
                FileMove(path, dest, false)
            }
            if this.drafts.Has(path) {
                entry := this.drafts[path]
                this.drafts.Delete(path)
                this.drafts[dest] := entry
                this.draftsDirty := true
                this.PersistDrafts()
            }
            if this.ScriptTrayHidden(path) && path != dest {
                try {
                    IniWrite("1", this.prefPath, "ScriptTray", this.ScriptTrayKey(dest))
                    IniDelete(this.prefPath, "ScriptTray", this.ScriptTrayKey(path))
                } catch {
                    ; A preference write must not interrupt an already successful rename.
                }
            }
            for index, item in this.order {
                if item = path
                    this.order[index] := dest
            }
            this.PersistOrder()
            this.editPath := dest
            this.Refresh(true, dest)
            this.EditorChanged()
            this.Say("Renamed to " name ".")
        } catch as err {
            this.Say("Rename failed: " err.Message)
        }
    }

    PersistOrder() {
        data := ""
        for path in this.order
            data .= path Chr(10)
        try {
            DirCreate(this.prefDir)
            this.WriteFile(this.orderPath, data, FileExist(this.orderPath) != "")
        } catch as err {
            this.Say("Could not save the order: " err.Message)
        }
    }

    ScriptName(input) {
        name := Trim(input)
        if StrLower(SubStr(name, -4)) = ".ahk"
            name := SubStr(name, 1, -4)
        if name = "" || RegExMatch(name, 'i)[<>:"/\\|?*\x00-\x1F]|[. ]$|^(CON|PRN|AUX|NUL|COM[1-9]|LPT[1-9])(\.|$)')
            return ""
        return name ".ahk"
    }

    CanManageFile(path) {
        return path != "" && path != this.selfPath && FileExist(path) != "" && !this.RunningWindows().Has(path)
    }

    RecycleScript() {
        path := this.editPath
        if !this.CanManageFile(path)
            return
        SplitPath(path, &name)
        if MsgBox("Move " name " to the Windows Recycle Bin?", "Delete script", "YesNo Icon? Default2") != "Yes"
            return
        if !this.CanManageFile(path)
            return
        try {
            this.RememberDraft()
            if this.drafts.Has(path)
                this.KeepConflictedDraft(path, this.drafts[path].value)
            FileRecycle(path)
            if FileExist(path)
                throw Error("The file is still in the folder.")
            if this.drafts.Has(path) {
                this.drafts.Delete(path)
                this.draftsDirty := true
                this.PersistDrafts()
            }
            this.ClearEditor()
            this.Refresh(true)
            this.Say("Moved " name " to the Recycle Bin.")
        } catch as err {
            this.Say("Delete failed: " err.Message)
        }
    }

    RunningWindows() {
        out := Map()
        out.CaseSense := "Off"
        DetectHiddenWindows(true)
        for hwnd in WinGetList("ahk_class AutoHotkey") {
            try {
                title := WinGetTitle("ahk_id " hwnd)
                if RegExMatch(title, "i)^(.+\.ahk) - AutoHotkey v\S+$", &m) && m[1] != A_ScriptFullPath {
                    if !out.Has(m[1])
                        out[m[1]] := []
                    out[m[1]].Push(hwnd)
                }
            }
        }
        return out
    }

    Refresh(quiet := false, selectPath := "", focusGroup := "") {
        if selectPath = ""
            selectPath := this.editPath
        running := this.running := this.RunningWindows()
        filter := Trim(this.filter.Value)
        files := this.OrderedFiles(Sort(RTrim(this.CollectScripts(this.folder, filter), Chr(10))))
        if !(filter == this.treeQuery) {
            this.treeQuery := filter
            this.searchCollapsed.Clear()
            this.signature := ""
        }
        this.matchedFiles := files = "" ? [] : StrSplit(files, Chr(10))
        sig := (filter != "") ":" files Chr(10) "::"
        if files != "" {
            for path in StrSplit(files, Chr(10))
                sig .= (running.Has(path) ? "1" : "0") (this.drafts.Has(path) ? "*" : "-")
        }
        if sig != this.signature {
            tree := this.BuildScriptTree(files)
            this.listBusy := true
            this.list.Opt("-Redraw")
            try {
                this.rows := []
                this.list.Delete()
                chosen := 0, groupRow := 0, activeCount := 0
                this.DrawScriptTree(tree, 0, filter != "", selectPath, focusGroup, running, &chosen, &groupRow)
                if chosen
                    this.list.Modify(chosen, "Select Focus Vis")
                if groupRow
                    this.list.Modify(groupRow, "Focus Vis")
                count := 0
                if files != "" {
                    for path in StrSplit(files, Chr(10)) {
                        count += 1
                        activeCount += running.Has(path) ? 1 : 0
                    }
                }
                this.countLabel.Value := filter != "" && count = 0 ? "No matches" : count " listed  /  " activeCount " running"
                this.signature := sig
            } finally {
                this.listBusy := false
                this.list.Opt("+Redraw")
            }
        }
        this.folderLine.Value := "FOLDER  /  " this.folder
        this.Buttons()
        if !quiet && !DirExist(this.folder)
            this.Say("Folder not found. Click Choose folder to open another.")
    }

    CollectScripts(folder, filter) {
        if !DirExist(folder)
            return ""
        prefix := RTrim(folder, "\") "\"
        files := ""
        Loop Files prefix "*.ahk", "F" {
            if A_LoopFileExt = "ahk" && this.MatchesScript(A_LoopFileFullPath, A_LoopFileName, filter)
                files .= A_LoopFileFullPath Chr(10)
        }
        Loop Files prefix "*", "D" {
            ; Skip junctions and directory symlinks, including links out of the selected root.
            flags := DllCall("kernel32\GetFileAttributesW", "Str", A_LoopFileFullPath, "UInt")
            if flags != 0xFFFFFFFF && !(flags & 0x400)
                files .= this.CollectScripts(A_LoopFileFullPath, filter)
        }
        return files
    }

    BuildScriptTree(files) {
        root := RTrim(this.folder, "\")
        tree := {path: root, files: [], children: Map()}
        if files = ""
            return tree
        for path in StrSplit(files, Chr(10)) {
            parts := StrSplit(SubStr(path, StrLen(root) + 2), "\")
            node := tree
            Loop parts.Length - 1 {
                part := parts[A_Index]
                if !node.children.Has(part)
                    node.children[part] := {path: node.path "\" part, files: [], children: Map()}
                node := node.children[part]
            }
            node.files.Push({path: path, name: parts[parts.Length]})
        }
        return tree
    }

    DrawScriptTree(node, depth, searching, selected, focusedGroup, running, &chosen, &groupRow) {
        indent := ""
        Loop depth
            indent .= "    "
        for entry in node.files {
            path := entry.path
            state := path = this.selfPath ? "This app" : (running.Has(path) ? "Running" : "Stopped")
            row := this.list.Add(, indent entry.name, state (this.drafts.Has(path) ? "  *" : ""))
            this.rows.Push({path: path, group: false})
            if path = selected
                chosen := row
        }
        collapsed := searching ? this.searchCollapsed : this.collapsed
        for title, child in node.children {
            expanded := !collapsed.Has(child.path)
            row := this.list.Add(, indent (expanded ? "▼ " : "▶ ") title, "Folder")
            this.rows.Push({path: child.path, group: true})
            if child.path = focusedGroup
                groupRow := row
            if expanded
                this.DrawScriptTree(child, depth + 1, searching, selected, focusedGroup, running, &chosen, &groupRow)
        }
    }

    ToggleGroup(row) {
        if this.listBusy || row < 1 || row > this.rows.Length || !this.rows[row].group
            return
        path := this.rows[row].path
        collapsed := this.treeQuery != "" ? this.searchCollapsed : this.collapsed
        if collapsed.Has(path)
            collapsed.Delete(path)
        else
            collapsed[path] := true
        this.signature := ""
        this.Refresh(true, this.editPath, path)
    }

    ; Use the editor's raw UTF-16 text so CRLF offsets match EM_SETSEL.
    NativeEditorText() {
        hwnd := this.editor.Hwnd
        length := DllCall("user32\GetWindowTextLengthW", "Ptr", hwnd, "Int")
        if length < 1
            return ""
        chars := Buffer((length + 1) * 2, 0)
        read := DllCall("user32\GetWindowTextW", "Ptr", hwnd, "Ptr", chars, "Int", length + 1, "Int")
        return read > 0 ? StrGet(chars, read, "UTF-16") : ""
    }

    BuildSearchHits(query) {
        hits := []
        for path in this.matchedFiles {
            if path = this.editPath {
                value := this.NativeEditorText()
            } else {
                try {
                    if FileGetSize(path) > 400000
                        continue
                    value := this.ReadScript(path)
                    if this.drafts.Has(path) && this.NormalizeLines(this.drafts[path].baseline) == value
                        value := this.NormalizeLines(this.drafts[path].value)
                } catch {
                    continue
                }
            }
            pos := 1, occurrence := 0
            while (pos := InStr(value, query, false, pos)) {
                occurrence += 1
                hits.Push({path: path, occurrence: occurrence})
                pos += StrLen(query)
            }
        }
        return hits
    }

    SearchNow() {
        query := Trim(this.filter.Value)
        hadSearch := this.searchQuery != ""
        this.searchQuery := query
        this.searchIndex := 0
        this.Refresh(true)
        this.searchHits := query = "" ? [] : this.BuildSearchHits(query)
        if this.searchHits.Length {
            this.ShowSearchHit(1)
        } else {
            if hadSearch
                DllCall("user32\SendMessageW", "Ptr", this.editor.Hwnd, "UInt", 0xB1, "Ptr", -1, "Ptr", 0, "Ptr")
            if query != "" {
                for row in this.rows {
                    if row.group
                        continue
                    if row.path = this.editPath || this.EditFile(row.path)
                        this.SelectRow(row.path)
                    break
                }
            }
        }
        this.SyncNextMatch()
    }

    SelectCodeMatch(query, occurrence) {
        value := this.NativeEditorText()
        pos := 1
        Loop occurrence {
            pos := InStr(value, query, false, pos)
            if !pos
                return false
            if A_Index < occurrence
                pos += StrLen(query)
        }
        hwnd := this.editor.Hwnd
        DllCall("user32\SendMessageW", "Ptr", hwnd, "UInt", 0xB1, "Ptr", pos - 1, "Ptr", pos - 1 + StrLen(query), "Ptr")
        DllCall("user32\SendMessageW", "Ptr", hwnd, "UInt", 0xB7, "Ptr", 0, "Ptr", 0, "Ptr")
        return true
    }

    ShowSearchHit(index) {
        if index < 1 || index > this.searchHits.Length
            return false
        hit := this.searchHits[index]
        if hit.path != this.editPath && !this.EditFile(hit.path)
            return false
        if !this.SelectCodeMatch(this.searchQuery, hit.occurrence)
            return false
        this.RevealSearchHit(hit.path)
        this.SelectRow(hit.path)
        this.searchIndex := index
        return true
    }

    RevealSearchHit(path) {
        if !this.searchCollapsed.Count
            return
        SplitPath(path,, &dir)
        changed := false
        while dir != "" {
            if this.searchCollapsed.Has(dir) {
                this.searchCollapsed.Delete(dir)
                changed := true
            }
            SplitPath(dir,, &parent)
            if parent = dir
                break
            dir := parent
        }
        if changed {
            this.signature := ""
            this.Refresh(true, path)
        }
    }

    SyncNextMatch() {
        total := this.searchHits.Length
        this.nextHitBtn.Visible := total > 1
        if total > 1
            this.SetButtonCaption(this.nextHitBtn, this.searchIndex " of " total "  →")
    }

    NextSearchHit() {
        if this.searchQuery != Trim(this.filter.Value) {
            SetTimer(this.searchTimer, 0)
            this.SearchNow()
            return
        }
        if this.searchQuery = ""
            return
        previous := this.searchIndex > 0 && this.searchIndex <= this.searchHits.Length ? this.searchHits[this.searchIndex] : 0
        this.Refresh(true)
        this.searchHits := this.BuildSearchHits(this.searchQuery)
        total := this.searchHits.Length
        cursor := 0
        if IsObject(previous) {
            for index, hit in this.searchHits {
                if hit.path = previous.path && hit.occurrence = previous.occurrence {
                    cursor := index
                    break
                }
            }
        }
        this.searchIndex := 0
        Loop total {
            index := Mod(cursor + A_Index - 1, total) + 1
            if this.ShowSearchHit(index)
                break
        }
        this.SyncNextMatch()
    }

    MatchesScript(path, name, query) {
        if query = "" || InStr(name, query)
            return true
        if this.drafts.Has(path) && InStr(this.drafts[path].value, query)
            return true
        try {
            return InStr(FileRead(path, "UTF-8"), query) != 0
        } catch {
            return false
        }
    }

    Buttons() {
        path := this.editPath
        external := path != "" && path != this.selfPath
        active := external && this.running.Has(path)
        this.EnableAction(this.runBtn, external && !active)
        this.EnableAction(this.renameBtn, external && !active)
        this.EnableAction(this.deleteBtn, external && !active)
        this.EnableAction(this.stopBtn, active)
        this.EnableAction(this.reloadBtn, active)
        this.trayCheck.Enabled := external
        this.trayCheck.Value := external && this.ScriptTrayHidden(path) ? 1 : 0
        this.EnableAction(this.resetBtn, path != "" && this.drafts.Has(path))
        this.EnableAction(this.saveBtn, this.editPath != "" && !(this.editor.Value == this.clean))
    }

    ScriptTrayKey(path) {
        ; Encode the path so even an equals sign in a filename is a valid INI key.
        key := ""
        Loop Parse StrLower(path)
            key .= Format("{:04X}", Ord(A_LoopField))
        return key
    }

    ScriptTrayHidden(path) {
        return IniRead(this.prefPath, "ScriptTray", this.ScriptTrayKey(path), "0") = "1"
    }

    SetScriptTrayHidden(hidden) {
        path := this.editPath
        if path = "" || path = this.selfPath
            return
        try {
            DirCreate(this.prefDir)
            IniWrite(hidden ? "1" : "0", this.prefPath, "ScriptTray", this.ScriptTrayKey(path))
            this.Say(hidden ? "Tray icon hidden on next Run or Reload." : "Default tray behavior restored on next Run or Reload.")
        } catch as err {
            this.trayCheck.Value := this.ScriptTrayHidden(path) ? 1 : 0
            this.Say("Could not save the tray setting: " err.Message)
        }
    }

    LaunchScript(path, dir, restart := false) {
        args := restart ? " /restart" : ""
        if this.ScriptTrayHidden(path) {
            DirCreate(this.prefDir)
            ; AutoHotkey loads this fixed directive before the original .ahk.
            ; The original path, includes, and contents are left alone.
            header := "#NoTrayIcon`r`n"
            if !FileExist(this.noTrayInclude) || !(FileRead(this.noTrayInclude, "UTF-8") == header)
                this.WriteFile(this.noTrayInclude, header, true)
            args .= ' /include "' this.noTrayInclude '"'
        }
        Run('"' A_AhkPath '"' args ' "' path '"', dir)
    }

    ControlScript(action) {
        path := this.editPath
        if path = "" || path = this.selfPath
            return
        SplitPath(path, &name, &dir)
        windows := this.RunningWindows()
        try {
            if action = "Run" {
                if windows.Has(path) {
                    this.Say(name " is already running.")
                    return
                }
                if !FileExist(path)
                    throw Error("The script is no longer in this folder.")
                this.LaunchScript(path, dir)
                this.Say(this.editor.Value == this.clean ? "Launch requested for " name "." : "Running the saved " name ". Your draft is unchanged.")
            } else {
                if !windows.Has(path) {
                    this.Say(name " is no longer running.")
                    return
                }
                if action = "Reload" {
                    if windows[path].Length > 1 {
                        this.Say("More than one copy is running. Stop them, then use Run.")
                        return
                    }
                    if !FileExist(path)
                        throw Error("The script is no longer in this folder.")
                    this.LaunchScript(path, dir, true)
                } else {
                    ; AutoHotkey's Exit command still works without a tray icon.
                    for hwnd in windows[path]
                        PostMessage(0x111, 65405, 0,, "ahk_id " hwnd)
                }
                this.Say(action = "Reload" && !(this.editor.Value == this.clean) ? "Reloading the saved " name ". Your draft is unchanged." : action " requested for " name ".")
            }
        } catch as err {
            this.Say(action " failed: " err.Message)
        }
        SetTimer(() => this.Refresh(true), -350)
    }

    EditorChanged() {
        if this.loadingDraft
            return
        this.RememberDraft()
        if this.editPath != "" {
            SplitPath(this.editPath, &name)
            isDesk := this.editPath = this.selfPath
            this.SetButtonCaption(this.saveBtn, isDesk ? "Save & restart" : "Save")
            this.contextLabel.Value := isDesk ? "DESK SOURCE  /  LOCAL UPDATE" : "SCRIPT EDITOR"
            this.editorLabel.Value := (isDesk ? "Script Desk source" : name) (!(this.editor.Value == this.clean) ? "  *" : "")
            this.editorHelp.Value := isDesk ? "Ctrl+A to replace all  |  Save & restart keeps a .previous backup" : "* Unsaved draft  |  Ctrl+S to save  |  Ctrl+F to search scripts"
            this.Buttons()
        }
    }

    ; Draft text is kept outside the scripts folder. Saving a draft never runs it.
    LoadDrafts() {
        if !FileExist(this.draftPath)
            return
        try {
            blob := FileRead(this.draftPath, "UTF-8")
            lf := Chr(10), pos := 1, total := StrLen(blob)
            while pos <= total {
                eol := InStr(blob, lf, true, pos)
                if !eol || !RegExMatch(SubStr(blob, pos, eol-pos), "^(\d+) (\d+) (\d+)$", &lengths)
                    throw Error("Invalid draft record")
                pl := Integer(lengths[1]), ol := Integer(lengths[2]), vl := Integer(lengths[3])
                if pl < 1 || pl + ol + vl > total - eol
                    throw Error("Incomplete draft record")
                start := eol + 1
                path := SubStr(blob, start, pl)
                diskText := ol ? SubStr(blob, start + pl, ol) : ""
                value := vl ? SubStr(blob, start + pl + ol, vl) : ""
                this.drafts[path] := {baseline: diskText, value: value}
                pos := start + pl + ol + vl
            }
        } catch {
            ; Keep a damaged recovery file intact instead of replacing it.
            this.draftPath .= ".recovered"
        }
    }

    RememberDraft() {
        path := this.editPath
        if path = "" || this.loadingDraft
            return
        value := this.editor.Value
        if value == this.clean {
            if !this.drafts.Has(path)
                return
            this.drafts.Delete(path)
        } else {
            if this.drafts.Has(path) && this.drafts[path].value == value
                return
            this.drafts[path] := {baseline: this.original, value: value}
        }
        this.draftsDirty := true
        SetTimer(this.draftTimer, -500)
    }

    PersistDrafts(*) {
        if !this.draftsDirty
            return true
        try {
            if this.drafts.Count = 0 {
                if FileExist(this.draftPath)
                    FileDelete(this.draftPath)
            } else {
                DirCreate(this.prefDir)
                data := ""
                for path, entry in this.drafts {
                    diskText := entry.baseline, value := entry.value
                    data .= StrLen(path) " " StrLen(diskText) " " StrLen(value) Chr(10) path diskText value
                }
                this.WriteFile(this.draftPath, data, FileExist(this.draftPath) != "")
            }
            this.draftsDirty := false
            return true
        } catch as err {
            this.Say("Drafts are still in this window. Could not store recovery copy: " err.Message)
            return false
        }
    }

    ; The open editor is the one target for all actions on the right.
    RowPath(row) {
        return row > 0 && row <= this.rows.Length && !this.rows[row].group ? this.rows[row].path : ""
    }

    SelectRow(path) {
        this.listBusy := true
        try {
            this.list.Modify(0, "-Select")
            if path != "" {
                Loop this.list.GetCount() {
                    if this.RowPath(A_Index) = path {
                        this.list.Modify(A_Index, "Select Focus Vis")
                        break
                    }
                }
            }
        } finally {
            this.listBusy := false
        }
    }

    SelectScript(row) {
        if this.listBusy || row < 1 || row > this.list.GetCount()
            return
        path := this.RowPath(row)
        if path = "" || path = this.editPath || this.Selected() != path
            return
        if !this.EditFile(path) {
            this.SelectRow(this.editPath)
            return
        }
        this.SelectRow(path)
        if this.searchQuery != "" && this.searchQuery = Trim(this.filter.Value) {
            this.searchIndex := 0
            for index, hit in this.searchHits {
                if hit.path = path && this.SelectCodeMatch(this.searchQuery, hit.occurrence) {
                    this.searchIndex := index
                    break
                }
            }
            this.SyncNextMatch()
        }
        if path = this.selfPath
            this.Say("Edit the Desk here, then click Save & restart. Only paste code you trust.")
        else
            this.Say("Run, Stop, Reload and Save all apply to the script open on the right.")
    }

    ClearEditor() {
        this.editPath := ""
        this.original := ""
        this.clean := ""
        this.SetEditorReadOnly(true)
        this.editor.Value := "Select a script on the left, or create one with + New script."
        this.editorLabel.Value := "Choose a script"
        this.contextLabel.Value := "EDITOR"
        this.SetButtonCaption(this.saveBtn, "Save")
        this.editorHelp.Value := "* Unsaved draft  |  Ctrl+S to save  |  Ctrl+F to search scripts"
    }

    ReadScript(path) {
        return this.NormalizeLines(FileRead(path, "UTF-8"))
    }

    SetEditorReadOnly(readOnly) {
        DllCall("user32\SendMessageW", "Ptr", this.editor.Hwnd, "UInt", 0xCF, "Ptr", readOnly ? 1 : 0, "Ptr", 0, "Ptr")
    }

    KeepConflictedDraft(path, draft) {
        SplitPath(path, &name)
        backupDir := this.prefDir "\Recovered drafts"
        DirCreate(backupDir)
        backup := backupDir "\" name "." FormatTime(A_NowUTC, "yyyyMMdd-HHmmss") "-" A_TickCount ".txt"
        this.WriteFile(backup, draft)
        return backup
    }

    EditFile(path, focus := false) {
        this.RememberDraft()
        try {
            if FileGetSize(path) > 400000
                throw Error("This file is too large for the built-in editor.")
            value := this.ReadScript(path)
            hasDraft := this.drafts.Has(path)
            savedDraft := hasDraft ? this.drafts[path] : 0
            recovered := ""
            if hasDraft && !(this.NormalizeLines(savedDraft.baseline) == value) {
                recovered := this.KeepConflictedDraft(path, savedDraft.value)
                this.drafts.Delete(path)
                this.draftsDirty := true
                SetTimer(this.draftTimer, -500)
                hasDraft := false
            }
            this.loadingDraft := true
            try {
                this.editPath := path
                this.original := value
                this.SetEditorReadOnly(false)
                this.editor.Value := value
                this.clean := this.editor.Value
                if hasDraft
                    this.editor.Value := this.NormalizeLines(savedDraft.value)
            } finally {
                this.loadingDraft := false
            }
            this.EditorChanged()
            if recovered != ""
                this.Say("Opened the current file. Older draft copied to " recovered)
            if focus
                this.editor.Focus()
            return true
        } catch as err {
            this.Say("Could not open the editor: " err.Message)
            return false
        }
    }

    NewScript() {
        this.RememberDraft()
        result := InputBox("Name for the new AutoHotkey v2 script:", "New AutoHotkey script", "w430 h130", "New script.ahk")
        if result.Result != "OK"
            return
        name := Trim(result.Value)
        if StrLower(SubStr(name, -4)) = ".ahk"
            name := SubStr(name, 1, -4)
        if name = "" || RegExMatch(name, 'i)[<>:"/\\|?*\x00-\x1F]|[. ]$|^(CON|PRN|AUX|NUL|COM[1-9]|LPT[1-9])(\.|$)') {
            this.Say("Choose a valid Windows file name, without a path.")
            return
        }
        path := RTrim(this.folder, "\") "\" name ".ahk"
        try {
            this.WriteFile(path, "#Requires AutoHotkey v2.0" Chr(13) Chr(10) Chr(13) Chr(10))
            this.filter.Value := ""
            this.Refresh(false, path)
            this.EditFile(path, true)
            SendMessage(0xB1, StrLen(this.editor.Value), StrLen(this.editor.Value), this.editor.Hwnd)
            this.Say("Created " name ".ahk. Paste your code in the editor and click Save.")
        } catch as err {
            this.Say("Could not create " name ".ahk: " err.Message)
        }
    }

    WriteFile(path, value, replace := false) {
        if !replace && FileExist(path)
            throw Error("That name is already in use.")
        tmp := path ".ahkdesk-" DllCall("GetCurrentProcessId", "UInt") "-" A_TickCount ".tmp"
        f := ""
        try {
            f := FileOpen(tmp, "w", "UTF-8")
            f.Write(value)
            f.Close()
            if !DllCall("MoveFileExW", "Str", tmp, "Str", path, "UInt", replace ? 9 : 8, "Int")
                throw OSError(A_LastError)
        } finally {
            if IsObject(f)
                try f.Close()
            if FileExist(tmp)
                try FileDelete(tmp)
        }
    }

    UpdateDesk(value) {
        if !RegExMatch(value, "im)^\h*class\h+ScriptDesk\b")
            throw Error("Paste the full Script Desk source, not a gesture or patch snippet.")
        candidate := A_ScriptDir "\.ahk-desk-check-" DllCall("GetCurrentProcessId", "UInt") "-" A_TickCount ".ahk"
        try {
            this.WriteFile(candidate, value)
            check := RunWait('"' A_AhkPath '" /ErrorStdOut /Validate "' candidate '"', A_ScriptDir, "Hide")
            if check != 0
                throw Error("AutoHotkey rejected the update. The original Desk was not changed.")
            if !(this.ReadScript(this.selfPath) == this.original)
                throw Error("The Desk file changed while the update was being checked. No update was applied.")
            backup := this.selfPath ".previous"
            FileCopy(this.selfPath, backup, true)
            this.WriteFile(this.selfPath, value, true)
            this.original := value
            this.clean := this.editor.Value
        } finally {
            if FileExist(candidate)
                try FileDelete(candidate)
        }
        this.EditorChanged()
        if !this.PersistDrafts()
            return false
        this.Say("Update saved; restarting. Backup: " backup)
        Reload()
        return true
    }

    ResetDraft() {
        path := this.editPath
        if path = "" || !this.drafts.Has(path)
            return
        previous := this.drafts[path]
        this.drafts.Delete(path)
        this.loadingDraft := true
        try {
            if !this.EditFile(path) {
                this.drafts[path] := previous
                return
            }
        } finally {
            this.loadingDraft := false
        }
        this.draftsDirty := true
        if this.PersistDrafts()
            this.Say("Draft cleared. Showing the saved file on disk.")
        this.Refresh(true)
    }

    NormalizeLines(value) {
        lf := Chr(10), cr := Chr(13)
        return StrReplace(StrReplace(StrReplace(value, cr lf, lf), cr, lf), lf, cr lf)
    }

    EditorFocused() {
        return this.editPath != "" && DllCall("user32\GetFocus", "Ptr") = this.editor.Hwnd
    }

    PasteEditor() {
        text := A_Clipboard
        if text = ""
            return
        text := this.NormalizeLines(text)
        if StrLen(text) > 160 && !InStr(text, Chr(10)) && RegExMatch(text, "i)#Requires\s+AutoHotkey") {
            this.Say("The clipboard contains a flattened script. Nothing was pasted; open the original .ahk file and copy its text.")
            return
        }
        ; EM_REPLACESEL with undo enabled. The native editor expects CRLF.
        DllCall("user32\SendMessageW", "Ptr", this.editor.Hwnd, "UInt", 0xC2, "Ptr", 1, "Str", text, "Ptr")
        this.EditorChanged()
        this.Say("Pasted " StrSplit(text, Chr(10)).Length " line(s) into the open editor.")
    }

    Save() {
        path := this.editPath
        if path = "" || this.editor.Value == this.clean
            return true
        try {
            if !(this.ReadScript(path) == this.original) {
                recovered := this.KeepConflictedDraft(path, this.editor.Value)
                this.Say("The disk file changed after opening. Edit backed up at " recovered ". Use Reset draft to read the new disk version.")
                return false
            }
            value := this.NormalizeLines(this.editor.Value)
            if path = this.selfPath
                return this.UpdateDesk(value)
            this.WriteFile(path, value, true)
            this.original := value
            this.clean := this.editor.Value
            this.EditorChanged()
            SplitPath(path, &name)
            this.Say("Saved " name ". Click Reload if it is already running.")
            return true
        } catch as err {
            this.Say("Could not save: " err.Message)
            return false
        }
    }

    Say(message) {
        this.status.Value := message
    }

    Close() {
        this.RememberDraft()
        if !this.PersistDrafts()
            return true
        ExitApp()
    }
}

desk := ScriptDesk()

#HotIf WinActive("ahk_id " desk.gui.Hwnd)
^s::desk.Save()
^f::desk.filter.Focus()
^+F12::desk.CopyStartupTrace()
~LButton::desk.PressWindow()
~LButton Up::desk.DragFinish()
#HotIf WinActive("ahk_id " desk.gui.Hwnd) && DllCall("user32\GetFocus", "Ptr") = desk.list.Hwnd
Space::desk.ToggleGroup(desk.list.GetNext(0, "F"))
#HotIf WinActive("ahk_id " desk.gui.Hwnd) && desk.EditorFocused()
^v::desk.PasteEditor()
+Insert::desk.PasteEditor()
#HotIf
