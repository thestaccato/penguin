package main

import (
	"fmt"
	"os"
	"path/filepath"
	"time"
)

func getTrashDir() string {
	xdgDataHome := os.Getenv("XDG_DATA_HOME")
	if xdgDataHome == "" {
		home, err := os.UserHomeDir()
		if err != nil {
			return filepath.Join(os.TempDir(), "penguin-trash")
		}
		xdgDataHome = filepath.Join(home, ".local", "share")
	}
	return filepath.Join(xdgDataHome, "Trash")
}

func ensureTrashDirs() error {
	trashDir := getTrashDir()
	if err := os.MkdirAll(filepath.Join(trashDir, "files"), 0700); err != nil {
		return err
	}
	return os.MkdirAll(filepath.Join(trashDir, "info"), 0700)
}

func moveToTrash(path string) error {
	if err := ensureTrashDirs(); err != nil {
		return fmt.Errorf("failed to create trash directories: %w", err)
	}

	info, err := os.Stat(path)
	if err != nil {
		return err
	}

	name := info.Name()
	trashDir := getTrashDir()
	trashFiles := filepath.Join(trashDir, "files")
	trashInfoDir := filepath.Join(trashDir, "info")

	dstName := name
	dstPath := filepath.Join(trashFiles, dstName)
	counter := 1
	for {
		if _, err := os.Stat(dstPath); os.IsNotExist(err) {
			break
		}
		dstName = fmt.Sprintf("%s.%d", name, counter)
		dstPath = filepath.Join(trashFiles, dstName)
		counter++
	}

	if err := os.Rename(path, dstPath); err != nil {
		return err
	}

	infoContent := generateTrashInfo(path, info)
	infoPath := filepath.Join(trashInfoDir, dstName+".trashinfo")
	return os.WriteFile(infoPath, []byte(infoContent), 0644)
}

func generateTrashInfo(originalPath string, info os.FileInfo) string {
	deletionDate := time.Now().Format("2006-01-02T15:04:05")
	return fmt.Sprintf("[Trash Info]\nPath=%s\nDeletionDate=%s\n", originalPath, deletionDate)
}

func emptyTrash() error {
	trashDir := getTrashDir()
	filesDir := filepath.Join(trashDir, "files")
	if err := os.RemoveAll(filesDir); err != nil {
		return err
	}
	infoDir := filepath.Join(trashDir, "info")
	if err := os.RemoveAll(infoDir); err != nil {
		return err
	}
	return ensureTrashDirs()
}
