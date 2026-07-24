package main

import (
	"fmt"
	"os"
	"path/filepath"
	"strings"

	"fyne.io/fyne/v2"
	"fyne.io/fyne/v2/container"
	"fyne.io/fyne/v2/dialog"
	"fyne.io/fyne/v2/widget"
)

func (fm *FileManager) showProperties(path string) {
	info, err := os.Stat(path)
	if err != nil {
		fm.showError(err.Error())
		return
	}

	typeStr := "File"
	if info.IsDir() {
		typeStr = "Folder"
	} else {
		ext := strings.ToLower(filepath.Ext(path))
		if ext != "" {
			typeStr = strings.TrimPrefix(ext, ".") + " File"
		}
	}

	sizeStr := "N/A"
	if !info.IsDir() {
		sizeStr = formatSize(info.Size())
	} else {
		totalFiles := 0
		totalSize := int64(0)
		filepath.Walk(path, func(p string, i os.FileInfo, err error) error {
			if err == nil {
				totalFiles++
				if !i.IsDir() {
					totalSize += i.Size()
				}
			}
			return nil
		})
		sizeStr = fmt.Sprintf("%s (%d items)", formatSize(totalSize), totalFiles)
	}

	header := widget.NewLabel(filepath.Base(path))
	header.TextStyle = fyne.TextStyle{Bold: true}

	form := widget.NewForm(
		widget.NewFormItem("Type", widget.NewLabel(typeStr)),
		widget.NewFormItem("Size", widget.NewLabel(sizeStr)),
		widget.NewFormItem("Modified", widget.NewLabel(formatModTime(info.ModTime()))),
		widget.NewFormItem("Permissions", widget.NewLabel(getPermissionsStr(info.Mode()))),
		widget.NewFormItem("Mode", widget.NewLabel(info.Mode().String())),
		widget.NewFormItem("Location", widget.NewLabel(filepath.Dir(path))),
	)

	content := container.NewVBox(
		header,
		widget.NewSeparator(),
		form,
	)

	scroll := container.NewVScroll(content)
	wrapper := container.NewGridWrap(fyne.NewSize(650, 450), scroll)
	keyed := newDialogKeyHandler(wrapper, func() { fm.dismissDialog() })
	d := dialog.NewCustom("Properties", "Close", keyed, fm.window)
	fm.currentDialog = d
	d.SetOnClosed(func() { fm.currentDialog = nil })
	d.Show()
}

func (fm *FileManager) showNewFolderDialog() {
	entry := newSearchEntry(func() { fm.dismissDialog() })
	entry.SetPlaceHolder("New Folder")

	d := dialog.NewForm("New Folder", "Create", "Cancel",
		[]*widget.FormItem{
			widget.NewFormItem("Name", entry),
		},
		func(ok bool) {
			fm.currentDialog = nil
			if !ok || entry.Text == "" {
				return
			}
			path := filepath.Join(fm.currentPath, entry.Text)
			if err := createNewFolder(path); err != nil {
				fm.showError(err.Error())
				return
			}
			fm.RefreshView()
		},
		fm.window,
	)
	fm.currentDialog = d
	d.SetOnClosed(func() { fm.currentDialog = nil })
	d.Show()
	fm.window.Canvas().Focus(entry)
}

func (fm *FileManager) showNewFileDialog() {
	entry := newSearchEntry(func() { fm.dismissDialog() })
	entry.SetPlaceHolder("New File.txt")

	d := dialog.NewForm("New File", "Create", "Cancel",
		[]*widget.FormItem{
			widget.NewFormItem("Name", entry),
		},
		func(ok bool) {
			fm.currentDialog = nil
			if !ok || entry.Text == "" {
				return
			}
			path := filepath.Join(fm.currentPath, entry.Text)
			if err := createNewFile(path); err != nil {
				fm.showError(err.Error())
				return
			}
			fm.RefreshView()
		},
		fm.window,
	)
	fm.currentDialog = d
	d.SetOnClosed(func() { fm.currentDialog = nil })
	d.Show()
	fm.window.Canvas().Focus(entry)
}

func (fm *FileManager) showBulkRename() {
	fm.mu.RLock()
	var selectedPaths []string
	for i, sel := range fm.selected {
		if sel && i < len(fm.files) {
			selectedPaths = append(selectedPaths, fm.files[i].Path)
		}
	}
	fm.mu.RUnlock()

	if len(selectedPaths) == 0 {
		fm.showInfo("No files selected for bulk rename")
		return
	}

	findEntry := widget.NewEntry()
	findEntry.SetPlaceHolder("Find text...")
	replaceEntry := widget.NewEntry()
	replaceEntry.SetPlaceHolder("Replace with...")
	prefixEntry := widget.NewEntry()
	prefixEntry.SetPlaceHolder("Add prefix...")
	suffixEntry := widget.NewEntry()
	suffixEntry.SetPlaceHolder("Add suffix...")

	previewList := widget.NewList(
		func() int { return len(selectedPaths) },
		func() fyne.CanvasObject {
			return container.NewHBox(
				widget.NewLabel("old"),
				widget.NewLabel(" → "),
				widget.NewLabel("new"),
			)
		},
		func(id widget.ListItemID, obj fyne.CanvasObject) {
			box := obj.(*fyne.Container)
			oldName := filepath.Base(selectedPaths[id])
			newName := computeBulkRename(oldName, findEntry.Text, replaceEntry.Text, prefixEntry.Text, suffixEntry.Text)
			box.Objects[0].(*widget.Label).SetText(oldName)
			box.Objects[2].(*widget.Label).SetText(newName)
		},
	)

	refreshPreview := func() {
		previewList.Refresh()
	}

	findEntry.OnChanged = func(string) { refreshPreview() }
	replaceEntry.OnChanged = func(string) { refreshPreview() }
	prefixEntry.OnChanged = func(string) { refreshPreview() }
	suffixEntry.OnChanged = func(string) { refreshPreview() }

	form := widget.NewForm(
		widget.NewFormItem("Find", findEntry),
		widget.NewFormItem("Replace", replaceEntry),
		widget.NewFormItem("Prefix", prefixEntry),
		widget.NewFormItem("Suffix", suffixEntry),
	)

	header := widget.NewLabel("Bulk Rename")
	header.TextStyle = fyne.TextStyle{Bold: true}
	previewHeader := widget.NewLabel("Preview")
	previewHeader.TextStyle = fyne.TextStyle{Bold: true}

	content := container.NewVBox(
		header,
		form,
		widget.NewSeparator(),
		previewHeader,
		previewList,
	)

	scroll := container.NewVScroll(content)
	wrapper := container.NewGridWrap(fyne.NewSize(650, 500), scroll)
	keyed := newDialogKeyHandler(wrapper, func() { fm.dismissDialog() })
	d := dialog.NewCustomConfirm("Bulk Rename", "Rename", "Cancel", keyed,
		func(ok bool) {
			fm.currentDialog = nil
			if !ok {
				return
			}
			go func() {
				errors := []string{}
				for _, p := range selectedPaths {
					oldName := filepath.Base(p)
					newName := computeBulkRename(oldName, findEntry.Text, replaceEntry.Text, prefixEntry.Text, suffixEntry.Text)
					if newName == oldName {
						continue
					}
					if err := renameEntry(p, newName); err != nil {
						errors = append(errors, fmt.Sprintf("%s: %v", oldName, err))
					}
				}
				fm.RefreshView()
				if len(errors) > 0 {
					fm.showError("Some renames failed:\n" + strings.Join(errors, "\n"))
				}
			}()
		},
		fm.window,
	)
	fm.currentDialog = d
	d.SetOnClosed(func() { fm.currentDialog = nil })
	d.Show()
}

func computeBulkRename(name, find, replace, prefix, suffix string) string {
	ext := filepath.Ext(name)
	base := strings.TrimSuffix(name, ext)

	if find != "" {
		base = strings.ReplaceAll(base, find, replace)
	}

	return prefix + base + suffix + ext
}
