package main

import (
	"fyne.io/fyne/v2"
	"fyne.io/fyne/v2/canvas"
	"fyne.io/fyne/v2/container"
	"fyne.io/fyne/v2/theme"
	"fyne.io/fyne/v2/widget"
)

type tappable struct {
	widget.BaseWidget
	content     fyne.CanvasObject
	bg          *canvas.Rectangle
	index       int
	selected    bool
	tapFunc     func(*tappable)
	doubleFunc  func(int)
	rightFunc   func(int, *fyne.PointEvent)
}

func (t *tappable) Tapped(e *fyne.PointEvent) {
	if t.tapFunc != nil {
		t.tapFunc(t)
	}
}

func (t *tappable) DoubleTapped(e *fyne.PointEvent) {
	if t.doubleFunc != nil {
		t.doubleFunc(t.index)
	}
}

func (t *tappable) TappedSecondary(e *fyne.PointEvent) {
	if t.rightFunc != nil {
		t.rightFunc(t.index, e)
	}
}

func (t *tappable) SetSelected(sel bool) {
	t.selected = sel
	if sel {
		t.bg.FillColor = theme.Color(theme.ColorNamePrimary)
	} else {
		t.bg.FillColor = theme.Color(theme.ColorNameBackground)
	}
}

type searchEntry struct {
	widget.Entry
	onEscape func()
}

func newSearchEntry(onEscape func()) *searchEntry {
	e := &searchEntry{onEscape: onEscape}
	e.ExtendBaseWidget(e)
	return e
}

func (e *searchEntry) TypedKey(key *fyne.KeyEvent) {
	if key.Name == fyne.KeyEscape && e.onEscape != nil {
		e.onEscape()
		return
	}
	e.Entry.TypedKey(key)
}

func (t *tappable) CreateRenderer() fyne.WidgetRenderer {
	return widget.NewSimpleRenderer(container.NewStack(t.bg, t.content))
}

type dialogKeyHandler struct {
	widget.BaseWidget
	content  fyne.CanvasObject
	onEscape func()
}

func (d *dialogKeyHandler) TypedKey(e *fyne.KeyEvent) {
	if e.Name == fyne.KeyEscape && d.onEscape != nil {
		d.onEscape()
		return
	}
}

func (d *dialogKeyHandler) FocusGained() {}
func (d *dialogKeyHandler) FocusLost()   {}

func (d *dialogKeyHandler) CreateRenderer() fyne.WidgetRenderer {
	return widget.NewSimpleRenderer(d.content)
}

func newDialogKeyHandler(content fyne.CanvasObject, onEscape func()) *dialogKeyHandler {
	d := &dialogKeyHandler{content: content, onEscape: onEscape}
	d.ExtendBaseWidget(d)
	return d
}
