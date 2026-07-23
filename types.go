package main

import (
	"fmt"
	"os"
	"path/filepath"
	"strings"
	"time"

	"fyne.io/fyne/v2"
	"fyne.io/fyne/v2/theme"
)

type ViewMode int

const (
	ViewList ViewMode = iota
	ViewIcons
)

type SortMode int

const (
	SortName SortMode = iota
	SortSize
	SortType
	SortDate
)

type ClipAction int

const (
	ClipCopy ClipAction = iota
	ClipCut
)

type FileInfo struct {
	Name      string
	Path      string
	IsDir     bool
	FileSize  int64
	ModTime   time.Time
	Mode      os.FileMode
}

func getFileIcon(info FileInfo) fyne.Resource {
	if info.IsDir {
		return theme.FolderIcon()
	}
	ext := strings.ToLower(filepath.Ext(info.Name))
	switch ext {
	case ".png", ".jpg", ".jpeg", ".gif", ".bmp", ".webp", ".svg", ".ico", ".tiff", ".tif":
		return theme.FileImageIcon()
	case ".pdf", ".doc", ".docx", ".odt", ".rtf":
		return theme.DocumentIcon()
	case ".mp3", ".wav", ".flac", ".ogg", ".m4a", ".aac", ".wma":
		return theme.MediaMusicIcon()
	case ".mp4", ".avi", ".mkv", ".mov", ".webm", ".wmv", ".flv":
		return theme.MediaVideoIcon()
	case ".zip", ".tar", ".gz", ".bz2", ".xz", ".7z", ".rar", ".deb", ".rpm":
		return theme.StorageIcon()
	case ".go", ".py", ".js", ".ts", ".c", ".cpp", ".java", ".rs", ".rb",
		".php", ".swift", ".kt", ".cs", ".h", ".hpp", ".sh", ".bash", ".zsh",
		".txt", ".md", ".log", ".xml", ".json", ".yaml", ".yml", ".toml", ".ini", ".cfg", ".conf":
		return theme.FileTextIcon()
	case ".xls", ".xlsx", ".ods", ".csv":
		return theme.StorageIcon()
	case ".exe", ".msi", ".app", ".dmg", ".appimage":
		return theme.ComputerIcon()
	default:
		return theme.FileIcon()
	}
}

func getFileTypeStr(info FileInfo) string {
	if info.IsDir {
		return "Folder"
	}
	ext := strings.ToLower(filepath.Ext(info.Name))
	if ext == "" {
		return "File"
	}
	return strings.TrimPrefix(ext, ".") + " File"
}

func formatSize(bytes int64) string {
	const (
		KB = 1024
		MB = KB * 1024
		GB = MB * 1024
		TB = GB * 1024
	)
	switch {
	case bytes >= TB:
		return fmt.Sprintf("%.1f TB", float64(bytes)/float64(TB))
	case bytes >= GB:
		return fmt.Sprintf("%.1f GB", float64(bytes)/float64(GB))
	case bytes >= MB:
		return fmt.Sprintf("%.1f MB", float64(bytes)/float64(MB))
	case bytes >= KB:
		return fmt.Sprintf("%.1f KB", float64(bytes)/float64(KB))
	default:
		return fmt.Sprintf("%d B", bytes)
	}
}

func formatModTime(t time.Time) string {
	return t.Format("2006-01-02 15:04")
}

func isImageFile(name string) bool {
	ext := strings.ToLower(filepath.Ext(name))
	switch ext {
	case ".png", ".jpg", ".jpeg", ".gif", ".bmp", ".webp", ".svg", ".ico", ".tiff", ".tif":
		return true
	}
	return false
}
