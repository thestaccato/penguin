package main

import (
	"fmt"
	"os"
	"os/exec"
	"path/filepath"
	"strings"
	"sync"

	"fyne.io/fyne/v2"
	"fyne.io/fyne/v2/canvas"
	"fyne.io/fyne/v2/container"
	"fyne.io/fyne/v2/dialog"
	"fyne.io/fyne/v2/driver/desktop"
	"fyne.io/fyne/v2/theme"
	"fyne.io/fyne/v2/widget"
)

type FileManager struct {
	window fyne.Window
	app    fyne.App

	currentPath string
	files       []FileInfo
	allFiles    []FileInfo

	history      []string
	historyIndex int

	sortMode  SortMode
	sortAsc   bool
	showHidden bool

	selected    map[int]bool
	lastSelIdx  int
	ctrlHeld    bool
	shiftHeld   bool
	clipboard   []string
	clipMode    ClipAction
	renamingIdx    int
	lastHighlight  *canvas.Rectangle

	fileViewWrap *fyne.Container
	fileList     *widget.List

	breadcrumbBox  *fyne.Container
	locationEntry  *widget.Entry
	locationWrap   *fyne.Container
	breadcrumbWrap *fyne.Container

	statusLabel *widget.Label
	sortLabel   *widget.Label
	viModeLabel *widget.Label

	searchEntry  *searchEntry
	searchWrap   *fyne.Container
	searchActive bool

	cmdEntry  *searchEntry
	cmdWrap   *fyne.Container
	cmdActive bool

	vi VIMode

	currentDialog dialog.Dialog

	mu sync.RWMutex
}

func NewFileManager(a fyne.App, w fyne.Window) *FileManager {
	return &FileManager{
		window:       w,
		app:          a,
		currentPath:  getHomeDir(),
		history:      []string{getHomeDir()},
		historyIndex: 0,
		sortMode:     SortName,
		sortAsc:      true,
		showHidden:   false,
		selected:     make(map[int]bool),
		lastSelIdx:   -1,
		renamingIdx:  -1,
	}
}

func getHomeDir() string {
	h, err := os.UserHomeDir()
	if err != nil {
		return "/"
	}
	return h
}

func (fm *FileManager) Init() {
	fm.loadFiles()
	fm.setupKeyboard()
	fm.setupShortcuts()
	fm.setupModifierTracking()
	fm.setupExternalDrop()
}

func (fm *FileManager) setupModifierTracking() {
	dc, ok := fm.window.Canvas().(desktop.Canvas)
	if !ok {
		return
	}
	dc.SetOnKeyDown(func(e *fyne.KeyEvent) {
		switch e.Name {
		case desktop.KeyControlLeft, desktop.KeyControlRight:
			fm.ctrlHeld = true
		case desktop.KeyShiftLeft, desktop.KeyShiftRight:
			fm.shiftHeld = true
		}
	})
	dc.SetOnKeyUp(func(e *fyne.KeyEvent) {
		switch e.Name {
		case desktop.KeyControlLeft, desktop.KeyControlRight:
			fm.ctrlHeld = false
		case desktop.KeyShiftLeft, desktop.KeyShiftRight:
			fm.shiftHeld = false
		}
	})
}

func (fm *FileManager) loadFiles() {
	fm.mu.Lock()
	defer fm.mu.Unlock()
	var err error
	fm.allFiles, err = listDirectory(fm.currentPath, fm.showHidden)
	if err != nil {
		fm.allFiles = nil
	}
	sortFiles(fm.allFiles, fm.sortMode, fm.sortAsc)
	fm.files = fm.allFiles
}

func (fm *FileManager) BuildUI() fyne.CanvasObject {
	toolbar := fm.buildToolbar()

	fm.searchEntry = newSearchEntry(fm.hideSearch)
	fm.searchEntry.SetPlaceHolder("Search files and folders...")
	fm.searchEntry.OnChanged = fm.onSearchChanged
	fm.searchEntry.OnSubmitted = func(_ string) {
		fm.hideSearch()
	}
	searchCloseBtn := widget.NewButtonWithIcon("", theme.CancelIcon(), fm.hideSearch)
	searchCloseBtn.Importance = widget.LowImportance
	fm.searchWrap = container.NewBorder(nil, nil, nil, searchCloseBtn, container.NewPadded(fm.searchEntry))
	fm.searchWrap.Hide()

	fm.cmdEntry = newSearchEntry(fm.hideCommand)
	fm.cmdEntry.SetPlaceHolder(":")
	fm.cmdEntry.OnChanged = func(text string) {}
	fm.cmdEntry.OnSubmitted = func(text string) {
		fm.execCommand(text)
	}
	cmdCloseBtn := widget.NewButtonWithIcon("", theme.CancelIcon(), fm.hideCommand)
	cmdCloseBtn.Importance = widget.LowImportance
	fm.cmdWrap = container.NewBorder(nil, nil, nil, cmdCloseBtn, container.NewPadded(fm.cmdEntry))
	fm.cmdWrap.Hide()

	fm.fileViewWrap = container.NewMax()
	fm.refreshFileView()

	fm.statusLabel = widget.NewLabel("")
	fm.statusLabel.Importance = widget.LowImportance
	fm.sortLabel = widget.NewLabel("")
	fm.sortLabel.Importance = widget.LowImportance
	fm.viModeLabel = widget.NewLabel("")
	fm.viModeLabel.Importance = widget.LowImportance

	sortControls := fm.buildSortControls()
	statusBar := container.NewBorder(nil, nil, sortControls, fm.statusLabel, fm.viModeLabel)

	top := container.NewVBox(toolbar, fm.searchWrap, fm.cmdWrap)
	return container.NewBorder(top, statusBar, nil, nil, fm.fileViewWrap)
}

func (fm *FileManager) buildToolbar() fyne.CanvasObject {
	backBtn := widget.NewButtonWithIcon("", theme.NavigateBackIcon(), fm.goBack)
	backBtn.Importance = widget.LowImportance
	forwardBtn := widget.NewButtonWithIcon("", theme.NavigateNextIcon(), fm.goForward)
	forwardBtn.Importance = widget.LowImportance
	upBtn := widget.NewButtonWithIcon("", theme.MoveUpIcon(), fm.goUp)
	upBtn.Importance = widget.LowImportance
	homeBtn := widget.NewButtonWithIcon("", theme.HomeIcon(), fm.goHome)
	homeBtn.Importance = widget.LowImportance

	fm.breadcrumbBox = container.NewHBox()
	fm.breadcrumbWrap = container.NewMax(fm.breadcrumbBox)
	fm.updateBreadcrumb()

	fm.locationEntry = widget.NewEntry()
	fm.locationEntry.SetText(fm.currentPath)
	fm.locationEntry.OnSubmitted = func(text string) {
		expanded := expandPath(text)
		if info, err := os.Stat(expanded); err == nil && info.IsDir() {
			fm.navigateTo(expanded)
		} else {
			fm.showError(fmt.Sprintf("Cannot navigate to '%s': not a directory", text))
		}
		fm.showBreadcrumb()
	}
	fm.locationWrap = container.NewMax(fm.locationEntry)
	fm.locationWrap.Hide()

	pathBar := container.NewMax(fm.breadcrumbWrap, fm.locationWrap)

	hiddenBtn := widget.NewButtonWithIcon("", theme.VisibilityIcon(), func() {
		fm.showHidden = !fm.showHidden
		fm.RefreshView()
	})
	hiddenBtn.Importance = widget.LowImportance

	newFolderBtn := widget.NewButtonWithIcon("", theme.FolderNewIcon(), fm.showNewFolderDialog)
	newFolderBtn.Importance = widget.LowImportance
	newFileBtn := widget.NewButtonWithIcon("", theme.DocumentCreateIcon(), fm.showNewFileDialog)
	newFileBtn.Importance = widget.LowImportance

	refreshBtn := widget.NewButtonWithIcon("", theme.ViewRefreshIcon(), fm.RefreshView)
	refreshBtn.Importance = widget.LowImportance

	searchBtn := widget.NewButtonWithIcon("", theme.SearchIcon(), fm.showSearch)
	searchBtn.Importance = widget.LowImportance

	viBtn := widget.NewButtonWithIcon("", theme.ComputerIcon(), func() {
		fm.vi.Toggle()
		fm.updateVIModeLabel()
		fm.window.Canvas().Refresh(fm.window.Content())
	})
	viBtn.Importance = widget.LowImportance

	menuBtn := widget.NewButtonWithIcon("", theme.MenuIcon(), nil)
	menuBtn.OnTapped = func() {
		fm.showBackgroundMenu(menuBtn)
	}
	menuBtn.Importance = widget.LowImportance

	leftGroup := container.NewHBox(backBtn, forwardBtn, upBtn, homeBtn)
	rightGroup := container.NewHBox(hiddenBtn, newFolderBtn, newFileBtn, refreshBtn, searchBtn, viBtn, menuBtn)

	return container.NewBorder(nil, nil, leftGroup, rightGroup, pathBar)
}

func (fm *FileManager) buildSortControls() fyne.CanvasObject {
	sortNameBtn := widget.NewButton("Name", func() { fm.setSortMode(SortName) })
	sortNameBtn.Importance = widget.LowImportance
	sortSizeBtn := widget.NewButton("Size", func() { fm.setSortMode(SortSize) })
	sortSizeBtn.Importance = widget.LowImportance
	sortTypeBtn := widget.NewButton("Type", func() { fm.setSortMode(SortType) })
	sortTypeBtn.Importance = widget.LowImportance
	sortDateBtn := widget.NewButton("Date", func() { fm.setSortMode(SortDate) })
	sortDateBtn.Importance = widget.LowImportance

	sortDirBtn := widget.NewButtonWithIcon("", theme.MenuExpandIcon(), func() {
		fm.sortAsc = !fm.sortAsc
		fm.RefreshView()
	})
	sortDirBtn.Importance = widget.LowImportance

	return container.NewHBox(
		widget.NewLabel("Sort:"),
		sortNameBtn, sortSizeBtn, sortTypeBtn, sortDateBtn,
		sortDirBtn, fm.sortLabel,
	)
}

func (fm *FileManager) refreshFileView() {
	fm.mu.RLock()
	files := make([]FileInfo, len(fm.files))
	copy(files, fm.files)
	fm.mu.RUnlock()

	list := fm.buildListContent(files)
	fm.fileList = list.(*widget.List)
	fm.fileViewWrap.Objects = []fyne.CanvasObject{list}
	fm.fileViewWrap.Refresh()
}

func (fm *FileManager) buildListContent(files []FileInfo) fyne.CanvasObject {
	list := widget.NewList(
		func() int { return len(files) },
		func() fyne.CanvasObject {
			icon := widget.NewIcon(theme.FileIcon())
			nameLbl := canvas.NewText("name", theme.Color(theme.ColorNameForeground))
			typeLbl := canvas.NewText("type", theme.Color(theme.ColorNameForeground))
			typeLbl.Alignment = fyne.TextAlignTrailing
			dateLbl := canvas.NewText("date", theme.Color(theme.ColorNameForeground))
			dateLbl.Alignment = fyne.TextAlignTrailing
			sizeLbl := canvas.NewText("size", theme.Color(theme.ColorNameForeground))
			sizeLbl.Alignment = fyne.TextAlignTrailing

			left := container.NewHBox(widget.NewLabel("  "), icon, nameLbl)
			right := container.NewHBox(
				widget.NewLabel("  "),
				typeLbl,
				widget.NewLabel("       "),
				dateLbl,
				widget.NewLabel("       "),
				sizeLbl,
				widget.NewLabel("  "),
			)
			row := container.NewGridWithColumns(2, left, right)

			t := &tappable{
				bg:         canvas.NewRectangle(theme.Color(theme.ColorNameBackground)),
				content:    row,
				tapFunc:    fm.onItemTap,
				doubleFunc: fm.onItemDoubleTap,
				rightFunc:  fm.onItemRightClick,
			}
			t.ExtendBaseWidget(t)
			return t
		},
		func(id widget.ListItemID, obj fyne.CanvasObject) {
			if int(id) >= len(files) {
				return
			}
			fi := files[id]
			t := obj.(*tappable)
			t.index = int(id)

			fm.mu.RLock()
			t.SetSelected(fm.selected[int(id)])
			fm.mu.RUnlock()

			left := t.content.(*fyne.Container).Objects[0].(*fyne.Container)
			right := t.content.(*fyne.Container).Objects[1].(*fyne.Container)

			left.Objects[1].(*widget.Icon).SetResource(getFileIcon(fi))
			left.Objects[2].(*canvas.Text).Text = fi.Name

			right.Objects[1].(*canvas.Text).Text = getFileTypeStr(fi)

			right.Objects[3].(*canvas.Text).Text = formatModTime(fi.ModTime)

			right.Objects[5].(*canvas.Text).Text = formatSize(fi.FileSize)
		},
	)
	return list
}

func (fm *FileManager) updateBreadcrumb() {
	fm.breadcrumbBox.Objects = nil
	path := fm.currentPath

	homeBtn := widget.NewButton("/", func() { fm.navigateTo("/") })
	homeBtn.Importance = widget.LowImportance
	fm.breadcrumbBox.Objects = append(fm.breadcrumbBox.Objects, homeBtn)

	if path == "/" {
		fm.breadcrumbBox.Refresh()
		return
	}

	parts := strings.Split(strings.TrimPrefix(path, "/"), "/")
	cumulative := ""

	for _, part := range parts {
		cumulative += "/" + part
		captured := cumulative

		sep := canvas.NewText(" \u203A ", theme.Color(theme.ColorNameDisabled))
		sep.TextSize = 14
		fm.breadcrumbBox.Objects = append(fm.breadcrumbBox.Objects, sep)

		btn := widget.NewButton(part, func() {
			fm.navigateTo(captured)
		})
		btn.Importance = widget.LowImportance
		fm.breadcrumbBox.Objects = append(fm.breadcrumbBox.Objects, btn)
	}
	fm.breadcrumbBox.Refresh()
}

func (fm *FileManager) showLocationBar() {
	fm.locationEntry.SetText(fm.currentPath)
	fm.breadcrumbWrap.Hide()
	fm.locationWrap.Show()
	c := fm.window.Canvas()
	c.Focus(fm.locationEntry)
}

func (fm *FileManager) showBreadcrumb() {
	fm.locationWrap.Hide()
	fm.breadcrumbWrap.Show()
	fm.breadcrumbWrap.Refresh()
}

func (fm *FileManager) showSearch() {
	fm.searchActive = true
	fm.searchEntry.SetText("")
	fm.searchWrap.Show()
	fm.window.Canvas().Refresh(fm.window.Content())
	fm.window.Canvas().Focus(fm.searchEntry)
}

func (fm *FileManager) hideSearch() {
	fm.searchActive = false
	fm.searchWrap.Hide()
	fm.searchEntry.SetText("")
	fm.window.Canvas().Focus(nil)
	fm.showBreadcrumb()
	fm.RefreshView()
	fm.window.Canvas().Refresh(fm.window.Content())
}

func (fm *FileManager) showCommand() {
	if fm.searchActive {
		fm.hideSearch()
	}
	fm.cmdActive = true
	fm.cmdEntry.SetText(":")
	fm.cmdWrap.Show()
	fm.window.Canvas().Refresh(fm.window.Content())
	fm.window.Canvas().Focus(fm.cmdEntry)
	// Select after the colon so user types directly
	fm.cmdEntry.CursorRow = 0
	fm.cmdEntry.CursorColumn = 1
}

func (fm *FileManager) hideCommand() {
	fm.cmdActive = false
	fm.cmdWrap.Hide()
	fm.cmdEntry.SetText("")
	fm.window.Canvas().Focus(nil)
	fm.window.Canvas().Refresh(fm.window.Content())
}

func (fm *FileManager) execCommand(text string) {
	fm.hideCommand()

	text = strings.TrimSpace(text)
	if !strings.HasPrefix(text, ":") {
		return
	}
	text = strings.TrimSpace(text[1:])
	if text == "" {
		return
	}

	parts := strings.Fields(text)
	cmd := parts[0]

	switch cmd {
	case "q", "quit":
		fm.window.Close()
	case "e", "edit", "cd":
		if len(parts) < 2 {
			fm.showBreadcrumb()
			return
		}
		path := expandPath(parts[1])
		info, err := os.Stat(path)
		if err != nil || !info.IsDir() {
			fm.showError(fmt.Sprintf("Cannot open '%s'", parts[1]))
			return
		}
		fm.navigateTo(path)
	default:
		// Treat as a raw path
		path := expandPath(text)
		info, err := os.Stat(path)
		if err != nil || !info.IsDir() {
			fm.showError(fmt.Sprintf("Cannot open '%s'", text))
			return
		}
		fm.navigateTo(path)
	}
}

func (fm *FileManager) onSearchChanged(query string) {
	if query == "" {
		fm.RefreshView()
		return
	}
	fm.mu.RLock()
	allFiles := make([]FileInfo, len(fm.allFiles))
	copy(allFiles, fm.allFiles)
	fm.mu.RUnlock()

	q := strings.ToLower(query)
	var matched []FileInfo
	for _, fi := range allFiles {
		if strings.Contains(strings.ToLower(fi.Name), q) {
			matched = append(matched, fi)
		}
	}

	fm.mu.Lock()
	fm.files = matched
	fm.mu.Unlock()

	fm.refreshFileView()
	fm.statusLabel.SetText(fmt.Sprintf("Search: %d results for \"%s\"", len(matched), query))
}

func expandPath(path string) string {
	if strings.HasPrefix(path, "~") {
		home, err := os.UserHomeDir()
		if err == nil {
			path = filepath.Join(home, strings.TrimPrefix(path, "~"))
		}
	}
	return filepath.Clean(path)
}

func (fm *FileManager) navigateTo(path string) {
	path = expandPath(path)
	info, err := os.Stat(path)
	if err != nil || !info.IsDir() {
		fm.showError(fmt.Sprintf("Cannot navigate to '%s'", path))
		return
	}
	fm.currentPath = path
	fm.history = fm.history[:fm.historyIndex+1]
	fm.history = append(fm.history, path)
	fm.historyIndex = len(fm.history) - 1
	fm.clearSelection()
	fm.lastSelIdx = -1
	fm.renamingIdx = -1
	fm.updateBreadcrumb()
	fm.RefreshView()
}

func (fm *FileManager) goBack() {
	if fm.historyIndex > 0 {
		fm.historyIndex--
		fm.currentPath = fm.history[fm.historyIndex]
		fm.clearSelection()
		fm.lastSelIdx = -1
		fm.updateBreadcrumb()
		fm.RefreshView()
	}
}

func (fm *FileManager) goForward() {
	if fm.historyIndex < len(fm.history)-1 {
		fm.historyIndex++
		fm.currentPath = fm.history[fm.historyIndex]
		fm.clearSelection()
		fm.lastSelIdx = -1
		fm.updateBreadcrumb()
		fm.RefreshView()
	}
}

func (fm *FileManager) goUp() {
	parent := filepath.Dir(fm.currentPath)
	if parent != fm.currentPath {
		fm.navigateTo(parent)
	}
}

func (fm *FileManager) goHome() {
	fm.navigateTo(getHomeDir())
}

func (fm *FileManager) RefreshView() {
	fm.loadFiles()
	fm.refreshFileView()
	fm.updateStatusBar()
	fm.window.SetTitle(filepath.Base(fm.currentPath) + " - Penguin FM")
}

func (fm *FileManager) onItemTap(t *tappable) {
	index := t.index
	fm.mu.Lock()
	wasSelected := fm.selected[index]
	needFullRefresh := false

	if fm.ctrlHeld {
		if wasSelected {
			delete(fm.selected, index)
		} else {
			fm.selected[index] = true
		}
		fm.lastSelIdx = index
	} else if fm.shiftHeld && fm.lastSelIdx >= 0 {
		start := fm.lastSelIdx
		end := index
		if start > end {
			start, end = end, start
		}
		fm.selected = make(map[int]bool)
		for i := start; i <= end; i++ {
			fm.selected[i] = true
		}
		fm.lastSelIdx = index
		needFullRefresh = true
	} else {
		if wasSelected && len(fm.selected) == 1 {
			fm.selected = make(map[int]bool)
			fm.lastSelIdx = -1
		} else if wasSelected && len(fm.selected) > 1 {
			delete(fm.selected, index)
			fm.lastSelIdx = index
		} else {
			fm.selected = map[int]bool{index: true}
			fm.lastSelIdx = index
		}
	}
	fm.mu.Unlock()

	if needFullRefresh {
		fm.fileList.Refresh()
	} else if fm.ctrlHeld {
		t.SetSelected(!wasSelected)
		canvas.Refresh(t.bg)
	} else if wasSelected && len(fm.selected) > 0 {
		t.SetSelected(false)
		canvas.Refresh(t.bg)
	} else if len(fm.selected) == 0 {
		if fm.lastHighlight != nil {
			fm.lastHighlight.FillColor = theme.Color(theme.ColorNameBackground)
			canvas.Refresh(fm.lastHighlight)
			fm.lastHighlight = nil
		}
	} else {
		if fm.lastHighlight != nil && fm.lastHighlight != t.bg {
			fm.lastHighlight.FillColor = theme.Color(theme.ColorNameBackground)
			canvas.Refresh(fm.lastHighlight)
		}
		t.bg.FillColor = theme.Color(theme.ColorNamePrimary)
		canvas.Refresh(t.bg)
		fm.lastHighlight = t.bg
	}

	fm.updateStatusBar()
}

func (fm *FileManager) onItemDoubleTap(index int) {
	fm.mu.RLock()
	if index < 0 || index >= len(fm.files) {
		fm.mu.RUnlock()
		return
	}
	info := fm.files[index]
	fm.mu.RUnlock()

	if info.IsDir {
		fm.navigateTo(info.Path)
	} else {
		fm.openWithDefaultApp(info.Path)
	}
}

func (fm *FileManager) onItemRightClick(index int, e *fyne.PointEvent) {
	fm.mu.Lock()
	if !fm.selected[index] {
		fm.selected = make(map[int]bool)
		fm.selected[index] = true
		fm.lastSelIdx = index
	}
	fm.mu.Unlock()
	fm.fileList.Refresh()
	fm.updateStatusBar()
	fm.showItemContextMenu(e)
}

func (fm *FileManager) clearSelection() {
	fm.mu.Lock()
	fm.selected = make(map[int]bool)
	fm.mu.Unlock()
	fm.fileList.Refresh()
	fm.updateStatusBar()
}

func (fm *FileManager) selectAll() {
	fm.mu.Lock()
	fm.selected = make(map[int]bool)
	for i := range fm.files {
		fm.selected[i] = true
	}
	fm.mu.Unlock()
	fm.fileList.Refresh()
	fm.updateStatusBar()
}

func (fm *FileManager) updateStatusBar() {
	fm.mu.RLock()
	total := len(fm.files)
	selCount := 0
	var selSize int64
	for i, sel := range fm.selected {
		if sel && i < len(fm.files) {
			selCount++
			if !fm.files[i].IsDir {
				selSize += fm.files[i].FileSize
			}
		}
	}
	fm.mu.RUnlock()

	text := fmt.Sprintf("%d items", total)
	if selCount > 0 {
		text += fmt.Sprintf("  |  %d selected (%s)", selCount, formatSize(selSize))
	}
	fm.statusLabel.SetText(text)
}

func (fm *FileManager) updateVIModeLabel() {
	fm.viModeLabel.SetText(fm.vi.Label())
}

func (fm *FileManager) getSelectedPaths() []string {
	fm.mu.RLock()
	defer fm.mu.RUnlock()
	var paths []string
	for i, sel := range fm.selected {
		if sel && i < len(fm.files) {
			paths = append(paths, fm.files[i].Path)
		}
	}
	return paths
}

func (fm *FileManager) copySelected() {
	paths := fm.getSelectedPaths()
	if len(paths) == 0 {
		return
	}
	fm.mu.Lock()
	fm.clipboard = paths
	fm.clipMode = ClipCopy
	fm.mu.Unlock()
}

func (fm *FileManager) cutSelected() {
	paths := fm.getSelectedPaths()
	if len(paths) == 0 {
		return
	}
	fm.mu.Lock()
	fm.clipboard = paths
	fm.clipMode = ClipCut
	fm.mu.Unlock()
}

func (fm *FileManager) pasteFiles() {
	fm.mu.RLock()
	sources := make([]string, len(fm.clipboard))
	copy(sources, fm.clipboard)
	mode := fm.clipMode
	fm.mu.RUnlock()

	if len(sources) == 0 {
		return
	}

	dstDir := fm.currentPath
	go func() {
		var lastErr error
		for _, src := range sources {
			name := filepath.Base(src)
			dst := filepath.Join(dstDir, name)
			if src == dst || isPathInside(dst, src) {
				dst = uniquePath(dst)
			}
			var err error
			if mode == ClipCut {
				err = moveFileOrDir(src, dst)
			} else {
				err = copyPath(src, dst)
			}
			if err != nil {
				lastErr = err
			}
		}
		if mode == ClipCut {
			fm.mu.Lock()
			fm.clipboard = nil
			fm.mu.Unlock()
		}
		fm.RefreshView()
		if lastErr != nil {
			fm.showError(fmt.Sprintf("Paste error: %v", lastErr))
		}
	}()
}

func (fm *FileManager) deleteSelected() {
	paths := fm.getSelectedPaths()
	if len(paths) == 0 {
		return
	}
	msg := fmt.Sprintf("Move %d item(s) to Trash?", len(paths))
	dialog.ShowConfirm("Delete", msg, func(ok bool) {
		if !ok {
			return
		}
		go func() {
			var lastErr error
			for _, p := range paths {
				if err := moveToTrash(p); err != nil {
					lastErr = err
				}
			}
			fm.RefreshView()
			if lastErr != nil {
				fm.showError(fmt.Sprintf("Delete error: %v", lastErr))
			}
		}()
	}, fm.window)
}

func (fm *FileManager) openWithDefaultApp(path string) {
	go func() {
		cmd := exec.Command("xdg-open", path)
		if err := cmd.Start(); err != nil {
			fm.showError(fmt.Sprintf("Cannot open %s: %v", filepath.Base(path), err))
		}
	}()
}

func (fm *FileManager) openTerminalHere() {
	go func() {
		terms := []string{"x-terminal-emulator", "gnome-terminal", "konsole",
			"xfce4-terminal", "alacritty", "kitty", "wezterm", "foot"}
		for _, term := range terms {
			cmd := exec.Command(term)
			cmd.Dir = fm.currentPath
			if err := cmd.Start(); err == nil {
				return
			}
		}
		fm.showError("No terminal emulator found")
	}()
}

func (fm *FileManager) setSortMode(mode SortMode) {
	fm.sortMode = mode
	names := map[SortMode]string{SortName: "Name", SortSize: "Size", SortType: "Type", SortDate: "Date"}
	fm.sortLabel.SetText(names[mode])
	fm.RefreshView()
}

func (fm *FileManager) setupShortcuts() {
	type shortcutDef struct {
		key fyne.KeyName
		mod fyne.KeyModifier
		fn  func()
	}
	shortcuts := []shortcutDef{
		{fyne.KeyL, fyne.KeyModifierControl, fm.showLocationBar},
		{fyne.KeyH, fyne.KeyModifierControl, func() {
			fm.showHidden = !fm.showHidden
			fm.RefreshView()
		}},
		{fyne.KeyA, fyne.KeyModifierControl, fm.selectAll},
		{fyne.KeyC, fyne.KeyModifierControl, fm.copySelected},
		{fyne.KeyX, fyne.KeyModifierControl, fm.cutSelected},
		{fyne.KeyV, fyne.KeyModifierControl, fm.pasteFiles},
	}

	for _, s := range shortcuts {
		sc := &desktop.CustomShortcut{
			KeyName:  s.key,
			Modifier: s.mod,
		}
		handler := s.fn
		fm.window.Canvas().AddShortcut(sc, func(_ fyne.Shortcut) {
			handler()
		})
	}
}

func (fm *FileManager) setupKeyboard() {
	fm.window.Canvas().SetOnTypedKey(func(e *fyne.KeyEvent) {
		if e.Name == "Z" && !fm.shiftHeld {
			fm.vi.Toggle()
			fm.updateVIModeLabel()
			fm.window.Canvas().Refresh(fm.window.Content())
			return
		}

		if fm.handleVIKey(e) {
			return
		}

		if e.Name == fyne.KeyEscape {
			if fm.currentDialog != nil {
				fm.dismissDialog()
				return
			}
			if fm.cmdActive {
				fm.hideCommand()
				return
			}
			if fm.searchActive {
				fm.hideSearch()
				return
			}
			if fm.renamingIdx >= 0 {
				fm.renamingIdx = -1
				return
			}
			fm.showBreadcrumb()
			fm.clearSelection()
			return
		}
		switch e.Name {
		case fyne.KeyDelete:
			fm.deleteSelected()
		case fyne.KeyReturn:
			fm.openSelected()
		case fyne.KeyBackspace:
			fm.goUp()
		case "Z":
			if fm.shiftHeld {
				fm.RefreshView()
			}
		}
	})
}

func (fm *FileManager) openSelected() {
	paths := fm.getSelectedPaths()
	if len(paths) == 0 {
		return
	}
	p := paths[0]
	info, err := os.Stat(p)
	if err != nil {
		return
	}
	if info.IsDir() {
		fm.navigateTo(p)
	} else {
		fm.openWithDefaultApp(p)
	}
}

func (fm *FileManager) showBackgroundMenu(btn *widget.Button) {
	fm.mu.RLock()
	hasClip := len(fm.clipboard) > 0
	fm.mu.RUnlock()

	menuItems := []*fyne.MenuItem{}

	if hasClip {
		menuItems = append(menuItems,
			fyne.NewMenuItem("Paste", func() { fm.pasteFiles() }),
			fyne.NewMenuItemSeparator(),
		)
	}

	menuItems = append(menuItems,
		fyne.NewMenuItem("Select All", func() { fm.selectAll() }),
		fyne.NewMenuItemSeparator(),
		fyne.NewMenuItem("New Folder", func() { fm.showNewFolderDialog() }),
		fyne.NewMenuItem("New File", func() { fm.showNewFileDialog() }),
		fyne.NewMenuItemSeparator(),
		fyne.NewMenuItem("Open Terminal Here", func() { fm.openTerminalHere() }),
		fyne.NewMenuItem("Refresh", func() { fm.RefreshView() }),
	)

	menu := fyne.NewMenu("Actions", menuItems...)
	pop := widget.NewPopUpMenu(menu, fm.window.Canvas())
	pos := fyne.CurrentApp().Driver().AbsolutePositionForObject(btn)
	size := btn.Size()
	pop.ShowAtPosition(fyne.NewPos(pos.X, pos.Y+size.Height))
}

func (fm *FileManager) showItemContextMenu(e *fyne.PointEvent) {
	selCount := len(fm.getSelectedPaths())

	menuItems := []*fyne.MenuItem{}

	if selCount == 1 {
		menuItems = append(menuItems,
			fyne.NewMenuItem("Open", func() { fm.openSelected() }),
			fyne.NewMenuItem("Open With Default App", func() {
				paths := fm.getSelectedPaths()
				if len(paths) > 0 {
					fm.openWithDefaultApp(paths[0])
				}
			}),
			fyne.NewMenuItemSeparator(),
		)
	}

	menuItems = append(menuItems,
		fyne.NewMenuItem("Cut", func() { fm.cutSelected() }),
		fyne.NewMenuItem("Copy", func() { fm.copySelected() }),
	)

	if len(fm.clipboard) > 0 {
		menuItems = append(menuItems,
			fyne.NewMenuItem("Paste", func() { fm.pasteFiles() }),
		)
	}

	menuItems = append(menuItems,
		fyne.NewMenuItemSeparator(),
		fyne.NewMenuItem("Select All", func() { fm.selectAll() }),
		fyne.NewMenuItem("Move to Trash", func() { fm.deleteSelected() }),
		fyne.NewMenuItemSeparator(),
		fyne.NewMenuItem("New Folder", func() { fm.showNewFolderDialog() }),
		fyne.NewMenuItem("New File", func() { fm.showNewFileDialog() }),
		fyne.NewMenuItemSeparator(),
		fyne.NewMenuItem("Open Terminal Here", func() { fm.openTerminalHere() }),
		fyne.NewMenuItem("Refresh", func() { fm.RefreshView() }),
	)

	if selCount == 1 {
		menuItems = append(menuItems,
			fyne.NewMenuItemSeparator(),
			fyne.NewMenuItem("Properties", func() {
				paths := fm.getSelectedPaths()
				if len(paths) > 0 {
					fm.showProperties(paths[0])
				}
			}),
		)
	}

	if selCount > 1 {
		menuItems = append(menuItems,
			fyne.NewMenuItemSeparator(),
			fyne.NewMenuItem("Bulk Rename", func() { fm.showBulkRename() }),
		)
	}

	menu := fyne.NewMenu("Context", menuItems...)
	pop := widget.NewPopUpMenu(menu, fm.window.Canvas())
	pop.ShowAtPosition(e.AbsolutePosition)
}

func (fm *FileManager) showError(msg string) {
	fm.dismissDialog()
	d := dialog.NewError(fmt.Errorf("%s", msg), fm.window)
	fm.currentDialog = d
	d.SetOnClosed(func() { fm.currentDialog = nil })
	d.Show()
}

func (fm *FileManager) showInfo(msg string) {
	fm.dismissDialog()
	d := dialog.NewInformation("Info", msg, fm.window)
	fm.currentDialog = d
	d.SetOnClosed(func() { fm.currentDialog = nil })
	d.Show()
}

func (fm *FileManager) dismissDialog() {
	if fm.currentDialog != nil {
		fm.currentDialog.Hide()
		fm.currentDialog = nil
	}
}
