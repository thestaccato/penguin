package main

import (
	"fyne.io/fyne/v2"
	"fyne.io/fyne/v2/dialog"
	"fyne.io/fyne/v2/widget"
)

type VIMode struct {
	enabled     bool
	pending     string
	visualMode  bool
	visualStart int
}

func (v *VIMode) Toggle() {
	v.enabled = !v.enabled
	v.pending = ""
}

func (v *VIMode) IsEnabled() bool {
	return v.enabled
}

func (v *VIMode) Label() string {
	if !v.enabled {
		return ""
	}
	if v.visualMode {
		return "-- VISUAL --"
	}
	if v.pending != "" {
		switch v.pending {
		case "gg":
			return "-- g --"
		case "dd":
			return "-- d --"
		case "yy":
			return "-- y --"
		case "s":
			return "-- sort (n/s/t/d/r) --"
		}
		return "-- " + v.pending + " --"
	}
	return "-- NORMAL --"
}

func (v *VIMode) ResetPending() {
	v.pending = ""
}

func (fm *FileManager) handleVIKey(e *fyne.KeyEvent) bool {
	if !fm.vi.IsEnabled() {
		return false
	}

	if e.Name == fyne.KeyEscape {
		if fm.currentDialog != nil {
			fm.dismissDialog()
			return true
		}
		if fm.cmdActive {
			fm.hideCommand()
			return true
		}
		if fm.searchActive {
			fm.hideSearch()
			return true
		}
		if fm.vi.visualMode {
			fm.exitVisualMode()
			return true
		}
		if fm.vi.pending != "" {
			fm.vi.ResetPending()
			fm.updateVIModeLabel()
			return true
		}
		fm.clearSelection()
		fm.updateVIModeLabel()
		return true
	}

	key := e.Name
	shift := fm.shiftHeld

	// Handle pending two-key sequences
	if fm.vi.pending != "" {
		first := fm.vi.pending
		fm.vi.ResetPending()

		switch first {
		case "dd":
			if !shift && key == "D" {
				fm.deleteSelected()
				fm.updateVIModeLabel()
				return true
			}
		case "yy":
			if !shift && key == "Y" {
				fm.copySelected()
				fm.updateVIModeLabel()
				return true
			}
		case "gg":
			if !shift && key == "G" {
				fm.moveToFirst()
				fm.updateVisualSelection()
				fm.updateVIModeLabel()
				return true
			}
		case "s":
			if shift {
				break
			}
			switch key {
			case "N":
				fm.setSortMode(SortName)
				fm.updateVIModeLabel()
				return true
			case "S":
				fm.setSortMode(SortSize)
				fm.updateVIModeLabel()
				return true
			case "T":
				fm.setSortMode(SortType)
				fm.updateVIModeLabel()
				return true
			case "D":
				fm.setSortMode(SortDate)
				fm.updateVIModeLabel()
				return true
			case "R":
				fm.sortAsc = !fm.sortAsc
				fm.RefreshView()
				fm.updateVIModeLabel()
				return true
			}
		}
		fm.updateVIModeLabel()
		return true
	}

	// No pending — handle single/double key bindings
	// Uppercase (Shift held) = direct actions
	if shift {
		switch key {
		case "G":
			fm.moveToLast()
			fm.updateVisualSelection()
			fm.updateVIModeLabel()
			return true
		case "V":
			fm.toggleVisualMode()
			fm.updateVIModeLabel()
			return true
		case "N":
			fm.showNewFileDialog()
			return true
		case "T":
			fm.openTerminalHere()
			return true
		case "D":
			fm.deleteSelected()
			fm.updateVIModeLabel()
			return true
		case "Y":
			fm.copySelected()
			fm.updateVIModeLabel()
			return true
		case "X":
			fm.cutSelected()
			fm.updateVIModeLabel()
			return true
		case "P":
			fm.pasteFiles()
			return true
		case "R":
			fm.renameSelected()
			return true
		case "I":
			fm.showPropertiesForSelected()
			return true
		case ";":
			fm.showCommand()
			return true
		}
		return false
	}

	// Lowercase (no Shift) = navigation, pending starts, and single-key actions
	switch key {
	// --- Navigation ---
	case "J":
		fm.moveSelectionDown()
		fm.updateVisualSelection()
		fm.updateVIModeLabel()
		return true
	case "K":
		fm.moveSelectionUp()
		fm.updateVisualSelection()
		fm.updateVIModeLabel()
		return true
	case "L":
		fm.openSelected()
		return true
	case "H":
		fm.goUp()
		return true
	case "B":
		fm.goBack()
		return true
	case "W":
		fm.goForward()
		return true
	case "0":
		fm.goHome()
		return true

	// --- Pending two-key starts ---
	case "G":
		fm.vi.pending = "gg"
		fm.updateVIModeLabel()
		return true
	case "D":
		fm.vi.pending = "dd"
		fm.updateVIModeLabel()
		return true
	case "Y":
		fm.vi.pending = "yy"
		fm.updateVIModeLabel()
		return true
	case "S":
		fm.vi.pending = "s"
		fm.updateVIModeLabel()
		return true

	// --- File operations ---
	case "X":
		fm.cutSelected()
		fm.updateVIModeLabel()
		return true
	case "P":
		fm.pasteFiles()
		return true
	case "V":
		fm.toggleCurrentSelection()
		fm.updateVIModeLabel()
		return true
	case "R":
		fm.renameSelected()
		return true
	case "N":
		fm.showNewFolderDialog()
		return true
	case "O":
		fm.openWithSelected()
		return true
	case "I":
		fm.showPropertiesForSelected()
		return true

	// --- View / Settings ---
	case "F":
		fm.showHidden = !fm.showHidden
		fm.RefreshView()
		return true
	case ".":
		fm.RefreshView()
		return true
	case "T":
		fm.openTerminalHere()
		return true

	// --- Search ---
	case "/":
		fm.showSearch()
		return true
	}

	return false
}

func (fm *FileManager) openWithSelected() {
	paths := fm.getSelectedPaths()
	if len(paths) == 0 {
		return
	}
	fm.openWithDefaultApp(paths[0])
}

func (fm *FileManager) showPropertiesForSelected() {
	paths := fm.getSelectedPaths()
	if len(paths) != 1 {
		return
	}
	fm.showProperties(paths[0])
}

func (fm *FileManager) renameSelected() {
	paths := fm.getSelectedPaths()
	if len(paths) != 1 {
		return
	}
	fm.startRename(paths[0])
}

func (fm *FileManager) startRename(path string) {
	fm.mu.RLock()
	idx := -1
	for i, fi := range fm.files {
		if fi.Path == path {
			idx = i
			break
		}
	}
	fm.mu.RUnlock()

	if idx < 0 {
		return
	}

	fm.mu.Lock()
	fm.renamingIdx = idx
	fm.mu.Unlock()

	oldName := fm.files[idx].Name

	entry := widget.NewEntry()
	entry.SetText(oldName)

	dialog.ShowForm("Rename", "Rename", "Cancel",
		[]*widget.FormItem{
			widget.NewFormItem("New name", entry),
		},
		func(ok bool) {
			fm.mu.Lock()
			fm.renamingIdx = -1
			fm.mu.Unlock()

			if !ok || entry.Text == "" || entry.Text == oldName {
				return
			}
			if err := renameEntry(path, entry.Text); err != nil {
				fm.showError(err.Error())
				return
			}
			fm.RefreshView()
		},
		fm.window,
	)
}

func (fm *FileManager) moveSelectionDown() {
	fm.mu.Lock()
	count := len(fm.files)
	if count == 0 {
		fm.mu.Unlock()
		return
	}

	if len(fm.selected) == 0 || fm.vi.visualMode {
		if len(fm.selected) == 0 {
			fm.selected[0] = true
		}
		fm.lastSelIdx++
		if fm.lastSelIdx >= count {
			fm.lastSelIdx = count - 1
		}
	} else {
		next := fm.lastSelIdx + 1
		if next >= count {
			next = count - 1
		}
		fm.selected = map[int]bool{next: true}
		fm.lastSelIdx = next
	}
	idx := fm.lastSelIdx
	fm.mu.Unlock()

	fm.fileList.Refresh()
	fm.scrollToIndex(idx)
}

func (fm *FileManager) moveSelectionUp() {
	fm.mu.Lock()
	count := len(fm.files)
	if count == 0 {
		fm.mu.Unlock()
		return
	}

	if len(fm.selected) == 0 || fm.vi.visualMode {
		if len(fm.selected) == 0 {
			last := count - 1
			fm.selected[last] = true
			fm.lastSelIdx = last
		}
		fm.lastSelIdx--
		if fm.lastSelIdx < 0 {
			fm.lastSelIdx = 0
		}
	} else {
		prev := fm.lastSelIdx - 1
		if prev < 0 {
			prev = 0
		}
		fm.selected = map[int]bool{prev: true}
		fm.lastSelIdx = prev
	}
	idx := fm.lastSelIdx
	fm.mu.Unlock()

	fm.fileList.Refresh()
	fm.scrollToIndex(idx)
}

func (fm *FileManager) moveToFirst() {
	fm.mu.Lock()
	if len(fm.files) == 0 {
		fm.mu.Unlock()
		return
	}
	fm.selected = map[int]bool{0: true}
	fm.lastSelIdx = 0
	fm.mu.Unlock()

	fm.fileList.Refresh()
	fm.scrollToIndex(0)
}

func (fm *FileManager) moveToLast() {
	fm.mu.Lock()
	if len(fm.files) == 0 {
		fm.mu.Unlock()
		return
	}
	last := len(fm.files) - 1
	fm.selected = map[int]bool{last: true}
	fm.lastSelIdx = last
	fm.mu.Unlock()

	fm.fileList.Refresh()
	fm.scrollToIndex(last)
}

func (fm *FileManager) scrollToIndex(idx int) {
	if fm.fileList == nil {
		return
	}
	fm.fileList.ScrollTo(idx)
}

func (fm *FileManager) toggleCurrentSelection() {
	fm.mu.Lock()
	defer fm.mu.Unlock()

	if fm.lastSelIdx < 0 || fm.lastSelIdx >= len(fm.files) {
		return
	}

	if fm.selected[fm.lastSelIdx] {
		delete(fm.selected, fm.lastSelIdx)
	} else {
		fm.selected[fm.lastSelIdx] = true
	}
	fm.fileList.Refresh()
}

func (fm *FileManager) toggleVisualMode() {
	fm.mu.Lock()
	if fm.vi.visualMode {
		fm.vi.visualMode = false
		fm.mu.Unlock()
		fm.fileList.Refresh()
		return
	}

	fm.vi.visualMode = true
	fm.vi.visualStart = fm.lastSelIdx
	fm.updateVisualSelectionData()
	fm.mu.Unlock()

	fm.fileList.Refresh()
}

func (fm *FileManager) exitVisualMode() {
	fm.mu.Lock()
	fm.vi.visualMode = false
	fm.mu.Unlock()

	fm.fileList.Refresh()
}

func (fm *FileManager) updateVisualSelection() {
	fm.mu.Lock()
	fm.updateVisualSelectionData()
	fm.mu.Unlock()

	fm.fileList.Refresh()
}

func (fm *FileManager) updateVisualSelectionData() {
	if !fm.vi.visualMode {
		return
	}

	start := fm.vi.visualStart
	end := fm.lastSelIdx

	if start > end {
		start, end = end, start
	}

	for i := range fm.selected {
		delete(fm.selected, i)
	}

	for i := start; i <= end && i < len(fm.files); i++ {
		fm.selected[i] = true
	}
}
