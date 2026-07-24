package main

import (
	"fmt"
	"io"
	"os"
	"path/filepath"
	"sort"
	"strings"
)

func listDirectory(path string, showHidden bool) ([]FileInfo, error) {
	entries, err := os.ReadDir(path)
	if err != nil {
		return nil, err
	}

	files := make([]FileInfo, 0, len(entries))
	for _, entry := range entries {
		if !showHidden && strings.HasPrefix(entry.Name(), ".") {
			continue
		}

		info, err := entry.Info()
		if err != nil {
			continue
		}

		files = append(files, FileInfo{
			Name:     entry.Name(),
			Path:     filepath.Join(path, entry.Name()),
			IsDir:    entry.IsDir(),
			FileSize: info.Size(),
			ModTime:  info.ModTime(),
			Mode:     info.Mode(),
		})
	}

	return files, nil
}

func sortFiles(files []FileInfo, mode SortMode, ascending bool) {
	sort.Slice(files, func(i, j int) bool {
		if files[i].IsDir != files[j].IsDir {
			return files[i].IsDir
		}

		var result bool
		switch mode {
		case SortName:
			result = strings.ToLower(files[i].Name) < strings.ToLower(files[j].Name)
		case SortSize:
			result = files[i].FileSize < files[j].FileSize
		case SortType:
			extI := strings.ToLower(filepath.Ext(files[i].Name))
			extJ := strings.ToLower(filepath.Ext(files[j].Name))
			result = extI < extJ
			if extI == extJ {
				result = strings.ToLower(files[i].Name) < strings.ToLower(files[j].Name)
			}
		case SortDate:
			result = files[i].ModTime.Before(files[j].ModTime)
		}

		if ascending {
			return result
		}
		return !result
	})
}

func copyFile(src, dst string) error {
	srcFile, err := os.Open(src)
	if err != nil {
		return err
	}
	defer srcFile.Close()

	srcInfo, err := srcFile.Stat()
	if err != nil {
		return err
	}

	dstFile, err := os.OpenFile(dst, os.O_WRONLY|os.O_CREATE|os.O_TRUNC, srcInfo.Mode())
	if err != nil {
		return err
	}
	defer dstFile.Close()

	_, err = io.Copy(dstFile, srcFile)
	return err
}

func copyDir(src, dst string) error {
	if isPathInside(dst, src) {
		return fmt.Errorf("cannot copy directory into itself: %s -> %s", src, dst)
	}

	srcInfo, err := os.Stat(src)
	if err != nil {
		return err
	}

	if err := os.MkdirAll(dst, srcInfo.Mode()); err != nil {
		return err
	}

	entries, err := os.ReadDir(src)
	if err != nil {
		return err
	}

	for _, entry := range entries {
		srcPath := filepath.Join(src, entry.Name())
		dstPath := filepath.Join(dst, entry.Name())

		if entry.IsDir() {
			if err := copyDir(srcPath, dstPath); err != nil {
				return err
			}
		} else {
			if err := copyFile(srcPath, dstPath); err != nil {
				return err
			}
		}
	}

	return nil
}

func copyPath(src, dst string) error {
	info, err := os.Stat(src)
	if err != nil {
		return err
	}
	if info.IsDir() {
		return copyDir(src, dst)
	}
	return copyFile(src, dst)
}

func moveFileOrDir(src, dst string) error {
	if err := os.Rename(src, dst); err == nil {
		return nil
	}

	info, err := os.Stat(src)
	if err != nil {
		return err
	}

	if info.IsDir() {
		if err := copyDir(src, dst); err != nil {
			return err
		}
		return os.RemoveAll(src)
	}

	if err := copyFile(src, dst); err != nil {
		return err
	}
	return os.Remove(src)
}

func renameEntry(oldPath, newName string) error {
	dir := filepath.Dir(oldPath)
	newPath := filepath.Join(dir, newName)

	if _, err := os.Stat(newPath); err == nil {
		return fmt.Errorf("a file named '%s' already exists", newName)
	}

	return os.Rename(oldPath, newPath)
}

func createNewFolder(path string) error {
	if _, err := os.Stat(path); err == nil {
		return fmt.Errorf("a folder named '%s' already exists", filepath.Base(path))
	}
	return os.MkdirAll(path, 0755)
}

func createNewFile(path string) error {
	if _, err := os.Stat(path); err == nil {
		return fmt.Errorf("a file named '%s' already exists", filepath.Base(path))
	}
	f, err := os.Create(path)
	if err != nil {
		return err
	}
	return f.Close()
}

func getTotalSize(paths []string) int64 {
	var total int64
	for _, path := range paths {
		filepath.Walk(path, func(p string, info os.FileInfo, err error) error {
			if err == nil && !info.IsDir() {
				total += info.Size()
			}
			return nil
		})
	}
	return total
}

func uniquePath(path string) string {
	if _, err := os.Stat(path); os.IsNotExist(err) {
		return path
	}

	dir := filepath.Dir(path)
	ext := filepath.Ext(path)
	name := strings.TrimSuffix(filepath.Base(path), ext)

	counter := 1
	for {
		newPath := filepath.Join(dir, fmt.Sprintf("%s (%d)%s", name, counter, ext))
		if _, err := os.Stat(newPath); os.IsNotExist(err) {
			return newPath
		}
		counter++
	}
}

func getPermissionsStr(mode os.FileMode) string {
	perms := make([]byte, 10)
	perms[0] = '-'
	if mode&os.ModeDir != 0 {
		perms[0] = 'd'
	} else if mode&os.ModeSymlink != 0 {
		perms[0] = 'l'
	}

	if mode&0400 != 0 {
		perms[1] = 'r'
	} else {
		perms[1] = '-'
	}
	if mode&0200 != 0 {
		perms[2] = 'w'
	} else {
		perms[2] = '-'
	}
	if mode&0100 != 0 {
		perms[3] = 'x'
	} else {
		perms[3] = '-'
	}

	if mode&0040 != 0 {
		perms[4] = 'r'
	} else {
		perms[4] = '-'
	}
	if mode&0020 != 0 {
		perms[5] = 'w'
	} else {
		perms[5] = '-'
	}
	if mode&0010 != 0 {
		perms[6] = 'x'
	} else {
		perms[6] = '-'
	}

	if mode&0004 != 0 {
		perms[7] = 'r'
	} else {
		perms[7] = '-'
	}
	if mode&0002 != 0 {
		perms[8] = 'w'
	} else {
		perms[8] = '-'
	}
	if mode&0001 != 0 {
		perms[9] = 'x'
	} else {
		perms[9] = '-'
	}

	return string(perms)
}

func isPathInside(child, parent string) bool {
	rel, err := filepath.Rel(parent, child)
	if err != nil {
		return false
	}
	return rel != ".." && !strings.HasPrefix(rel, ".."+string(filepath.Separator))
}
