package main

import (
	"image/color"

	"fyne.io/fyne/v2"
	"fyne.io/fyne/v2/app"
	"fyne.io/fyne/v2/theme"
)

type highContrastTheme struct {
	fyne.Theme
}

func (t *highContrastTheme) Color(name fyne.ThemeColorName, variant fyne.ThemeVariant) color.Color {
	switch name {
	case theme.ColorNameForeground:
		return color.NRGBA{R: 20, G: 20, B: 20, A: 255}
	case theme.ColorNamePlaceHolder:
		return color.NRGBA{R: 120, G: 120, B: 120, A: 255}
	case theme.ColorNameButton:
		return color.NRGBA{R: 240, G: 240, B: 240, A: 255}
	case theme.ColorNameDisabledButton:
		return color.NRGBA{R: 220, G: 220, B: 220, A: 255}
	case theme.ColorNameBackground:
		return color.NRGBA{R: 255, G: 255, B: 255, A: 255}
	case theme.ColorNameInputBackground:
		return color.NRGBA{R: 255, G: 255, B: 255, A: 255}
	case theme.ColorNameDisabled:
		return color.NRGBA{R: 160, G: 160, B: 160, A: 255}
	case theme.ColorNameSeparator:
		return color.NRGBA{R: 200, G: 200, B: 200, A: 255}
	case theme.ColorNameSelection:
		return color.NRGBA{R: 0, G: 120, B: 215, A: 255}
	}
	return t.Theme.Color(name, variant)
}

func main() {
	a := app.NewWithID("com.penguin.filemanager")

	w := a.NewWindow("Penguin FM")
	w.Resize(fyne.NewSize(1100, 700))
	w.SetMaster()
	a.Settings().SetTheme(&highContrastTheme{theme.DefaultTheme()})

	fm := NewFileManager(a, w)
	fm.Init()

	w.SetContent(fm.BuildUI())
	w.ShowAndRun()
}
