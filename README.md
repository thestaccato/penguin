# Penguin

A native, minimal file manager for Linux and BSD. C++20 backend with a Qt 6 /
Qt Quick (QML) frontend — fast startup, GPU-accelerated UI, clean and polished.

```
fast startup · clean modern UI · highly customizable · smooth animations
```

## Features

- **Tabbed browsing** — open/close tabs (`Ctrl+T`, `Ctrl+W`), each tab keeps
  its own path, history and search.
- **Two views** — icon grid and details list, with a crossfade between them
  (`Ctrl+1` / `Ctrl+2`).
- **Zoomable grid** — the icon cell size is adjustable (`Ctrl++`, `Ctrl+-`,
  `Ctrl+0`), clamped to a sane range so columns never clip.
- **Instant search** — filter the current directory as you type in the search
  pill (below the tabs). Case-insensitive substring match, no disk I/O on
  re-filter.
- **Navigation** — back / forward / up / home, history per tab, path dialog
  (`Ctrl+L`), `Backspace` to go up.
- **Dark / light mode** — toggle with `F1`; colors are fully themable (see
  [Configuration](#configuration)).
- **Icon theming** — freedesktop icon themes (Papirus by default), bundled
  SVG pack, per-file user overrides, HiDPI-correct rendering.
- **Async loading** — directory listings run on a worker thread with a
  generation counter so stale results never render.
- **Status bar** — selection info, size formatting, back/forward controls.

## Requirements

- Linux or BSD
- A C++20 compiler (GCC 13+/Clang 15+, GCC 14 recommended)
- CMake 3.21+ and a build tool (Ninja recommended)
- Qt 6.4+ (`Core`, `Gui`, `Qml`, `Quick`, `QuickControls2`, `Svg`,
  `Concurrent`)
- A freedesktop icon theme is recommended (e.g. **Papirus**) — Penguin falls
  back to its bundled icons when none is installed.

## Building

### Nix (recommended)

The repo ships a Nix devshell with the full toolchain and Qt setup:

```sh
nix develop
cmake --preset default
cmake --build build -j"$(nproc)"
```

### Manual (CMake)

```sh
cmake -S . -B build -DCMAKE_BUILD_TYPE=Release
cmake --build build -j"$(nproc)"
```

### Running

```sh
./build/penguin
```

The binary reads its configuration from `~/.config/penguin/config.json` and
writes a minimal default file on first launch. See
[`CONFIG.md`](CONFIG.md) for the full reference.

## Keyboard shortcuts

Most actions are on the keyboard. `Ctrl+T` opens a new tab, `Ctrl+W` closes
the current one, `Ctrl+L` jumps to a folder and `Ctrl+Q` quits. `F1` toggles
dark mode and `F5` reloads the current directory. `Ctrl+1` switches to the
icons view and `Ctrl+2` to the details view. The icon grid zooms with `Ctrl++`
(or `Ctrl+=`) and `Ctrl+-`, and `Ctrl+0` resets it to the default size.
`Return` opens the selected item, and `Backspace` (or `Ctrl+Up`) goes up one
level.

Right-click in the view for the context menu (new/close tab, view switching,
navigation, dark mode, about, quit).

## Search

The search pill below the tab bar filters the current directory
case-insensitively as you type (file and folder names). Each tab has its own
search state. `Escape` clears the search (or unfocuses it when already
empty).

## Configuration

Configuration lives in a single user-editable JSON file:

```
~/.config/penguin/config.json
```

It covers the icon theme, the default dark mode, and per-key color overrides.
See [`CONFIG.md`](CONFIG.md) for the full reference and examples.

## Testing

```sh
ctest --test-dir build --output-on-failure
```

Tests run headless (`QT_QPA_PLATFORM=offscreen`):

- **`smoke`** — the app boots and quits cleanly.
- **`nav`** (debug builds only) — exercises navigation, history, tab
  open/close staleness, zoom clamping and search filtering.

A few debug-only environment variables support headless pixel verification.
`PENGUIN_GRAB` saves an offscreen screenshot to the given path before the app
quits, and `PENGUIN_MODE` set to `list` starts the app in details view. The
navigation probe `PENGUIN_NAV_REPRO` opens `/etc` and resizes the view, and
`PENGUIN_ZOOM` plus `PENGUIN_FILTER` pick the zoom level and search filter it
uses. The `PENGUIN_NAV_REPRO` variables only exist in debug builds.

## Project layout

```
assets/
  icons/default/     Bundled monochrome SVG icon pack
  qml/               QML UI (Main.qml + components/)
src/
  app/               main.cpp — wiring, singletons, test hooks
  core/              C++ backend (model, theme, icons, app facade)
```

## Architecture

- **Core C++ layer** — all filesystem and domain logic. `FileSystemModel`
  owns directory listing, filtering and navigation; `IconTheme` resolves and
  renders icons; `ThemeManager` owns the palette; `AppCore` is the
  application facade. No business logic lives in QML.
- **UI layer** — Qt Quick / QML, GPU-accelerated. `Main.qml` composes the
  chrome; `BrowserPage` owns one tab's model + view; `FileView` renders grid
  and list modes; `Icon.qml` is the single entry point for icons; the custom
  `IconImageProvider` handles rendering, tinting and HiDPI.
- **Async model** — directory reads run on a worker thread (QtConcurrent)
  guarded by a generation counter; re-filtering is purely in-memory and never
  touches the disk.

## Roadmap

Current state is a focused "minimal mode" (tabs + view + status bar). Planned
increments from the original design brief:

- Toolbar and sidebar with quick access to standard directories and drives
  (`AppCore.standardDirectories()` / `drives()` already exist)
- File operations (copy / move / delete), preview pane, split view
- Embedded Lua scripting for keybindings, commands, hooks and plugins
  (core must keep working without Lua)
- Alternative bundled icon packs and a plugin system
