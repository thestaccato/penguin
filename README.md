# penguin
A cross platform GUI file manager written in go using [Fyne](https://fyne.io/).

penguin is still in active development and is suitable to use only by developers.

if you find any bugs, please open an issue.

## build instructions
```
go build -o penguin
./penguin
```


> **Note:** Below is the basic documentation for you to begin with the project. I will add a detailed wiki in future.

## VI Mode

Press **z** or click the toolbar button to toggle VI mode. When active, the status bar shows `-- NORMAL --`.

In VI mode, **lowercase keys** (no Shift) are for navigation and pending sequences. **Uppercase keys** (Shift held) are for direct actions.

## Keybinds

### Navigation

- **j** - Move selection down
- **k** - Move selection up
- **l** / **Enter** - Open selected file or directory
- **h** - Go to parent directory
- **b** - Go back in history
- **w** - Go forward in history
- **0** - Go to home directory
- **gg** - Jump to first item
- **G** (Shift+g) - Jump to last item

### File Operations

- **dd** - Delete selected to trash
- **D** (Shift+d) - Delete selected (single key)
- **yy** - Copy selected
- **Y** (Shift+y) - Copy selected (single key)
- **x** / **X** (Shift+x) - Cut selected
- **p** / **P** (Shift+p) - Paste
- **v** - Toggle select current item
- **V** (Shift+v) - Enter/exit visual (range) selection mode
- **r** / **R** (Shift+r) - Rename selected
- **n** - New folder
- **N** (Shift+n) - New file
- **o** - Open with default application
- **i** / **I** (Shift+i) - Show properties

### View and Settings

- **f** - Toggle hidden files
- **.** - Refresh
- **T** (Shift+t) - Open terminal here

### Sorting

Press **s** then a second key:

- **s n** - Sort by name
- **s s** - Sort by size
- **s t** - Sort by type
- **s d** - Sort by date
- **s r** - Toggle sort direction

### Search and Path

- **/** - Open file search
- **:** (Shift+;) - Open command line
- **Escape** - Cancel / clear selection / close search, command, or dialog

### Command Line

Press **:** to open the vim-style command line. Supports:

- **:e \<path\>** - Navigate to path
- **:edit \<path\>** - Navigate to path
- **:cd \<path\>** - Navigate to path
- **:q** - Quit
- **:quit** - Quit
- **~/.config** - Navigate (raw path, no prefix needed)

Tilde expansion (~) and relative paths are supported. Press Enter to execute, Escape to cancel.

## Default (Non-VI) Keybindings

- **Ctrl+L** - Focus location bar
- **Ctrl+H** - Toggle hidden files
- **Ctrl+A** - Select all
- **Ctrl+C** - Copy selected
- **Ctrl+X** - Cut selected
- **Ctrl+V** - Paste
- **Delete** - Delete selected
- **Enter** - Open selected
- **Backspace** - Go to parent directory
- **z** - Toggle VI mode
- **Z** - Refresh
- **Escape** - Clear selection / close search or dialog

## Features

- List view with name, type, date, and size columns
- Breadcrumb navigation with clickable path segments
- Location bar for direct path entry (Ctrl+L in VI mode)
- File search with real-time filtering (/ in VI mode or toolbar button)
- Sort by name, size, type, or date
- Show/hide hidden files
- Copy, cut, paste, rename, delete (trash)
- Bulk rename for multiple selected files
- Visual range selection mode in VI mode
- Open files with default application
- Open terminal in current directory
- Properties dialog for files and folders (Escape to close)
- Drag and drop support (working on this not yet fully functional)
- VI mode with full keyboard navigation
