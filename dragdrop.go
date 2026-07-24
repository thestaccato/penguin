package main

import (
	"path/filepath"

	"fyne.io/fyne/v2"
)

func (fm *FileManager) setupExternalDrop() {
	fm.window.SetOnDropped(func(pos fyne.Position, uris []fyne.URI) {
		if len(uris) == 0 {
			return
		}

		dstDir := fm.currentPath
		go func() {
			var lastErr error
			for _, uri := range uris {
				src := uri.Path()
				name := filepath.Base(src)
				dst := filepath.Join(dstDir, name)
				if src == dst || isPathInside(dst, src) {
					dst = uniquePath(dst)
				}
				err := copyPath(src, dst)
				if err != nil {
					lastErr = err
				}
			}
			fm.RefreshView()
			if lastErr != nil {
				fm.showError("Drop error: " + lastErr.Error())
			}
		}()
	})
}
