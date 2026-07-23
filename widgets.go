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

func (t *tappable) CreateRenderer() fyne.WidgetRenderer {
	return widget.NewSimpleRenderer(container.NewStack(t.bg, t.content))
}
