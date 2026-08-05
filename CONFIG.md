# Penguin configuration

Penguin reads a single, user-editable JSON file on startup:

```
~/.config/penguin/config.json
```

(`$XDG_CONFIG_HOME` is honored, so the path is `$XDG_CONFIG_HOME/penguin/config.json`
when that variable is set.)

If the file does not exist, Penguin creates the directory and writes a minimal
default config on first launch so you can find and edit it easily. It never
overwrites an existing file, so your edits are preserved.

```json
{
    "iconTheme": "Papirus",
    "dark": false
}
```

---

## Full reference

- `iconTheme` (string, default `"Papirus"`) — installed freedesktop icon
  theme to use, e.g. `"Papirus"`, `"Adwaita"`, `"breeze"`, `"hicolor"`, or
  `""` to skip the system theme.
- `dark` (bool, default `false`) — start in dark mode. `F1` still toggles
  dark mode at runtime.
- `colors` (object, see below) — per-key color overrides that apply on top of
  the active (light/dark) palette.

### `colors`

Every key is optional and accepts a hex color string (`"#rrggbb"` or
`"#aarrggbb"`). Unspecified keys keep their palette default.

- `background` — `#ffffff` (light) / `#1e1e1e` (dark): window and file-view
  background.
- `surface` — `#f2f2f7` (light) / `#2c2c2e` (dark): tab bar, panels, busy
  overlays.
- `surfaceAlt` — `#e5e5ea` (light) / `#3a3a3c` (dark): list headers, hover
  circles, pills.
- `text` — `#1d1d1f` (light) / `#f5f5f7` (dark): primary text (file names,
  titles).
- `secondaryText` — `#6e6e73` (light) / `#98989d` (dark): secondary text,
  status bar, hints.
- `border` — `#d9d9de` (light) / `#38383a` (dark): hairline separators and
  outlines.
- `accent` — `#0a84ff` (light) / `#0a84ff` (dark): selection, folder icons,
  accent UI (SF blue).
- `accentText` — `#ffffff` (light) / `#ffffff` (dark): text on top of the
  accent color.
- `hover` — `#e4e7ed` (light) / `#3a3a3c` (dark): hover highlight on tabs and
  buttons.
- `selection` — `#0a84ff` (light) / `#0a84ff` (dark): selection highlight /
  focus.
- `iconColor` — `#5b5d68` (light) / `#c7c7cc` (dark): tint for bundled
  monochrome icons.
- `previewBackground` — `#f2f2f7` (light) / `#2c2c2e` (dark): preview / thumb
  background.

> Note: `colors` overrides are applied to whichever palette (light or dark) is
> active. Set `"dark": true` together with light-oriented color overrides if
> you want a custom look in dark mode.
>
> Note: icons that come from an installed system theme keep their own colors;
> `colors` (and `Theme.iconColor`/`Theme.accent`) only tint bundled
> monochrome icons.

---

## Examples

### A Catppuccin Mocha accent on dark mode

```json
{
    "iconTheme": "Papirus",
    "dark": true,
    "colors": {
        "accent": "#cba6f7",
        "selection": "#cba6f7",
        "accentText": "#1e1e1e"
    }
}
```

### Use the Adwaita icon theme instead of Papirus

```json
{
    "iconTheme": "Adwaita"
}
```

### A lighter, warmer light theme

```json
{
    "dark": false,
    "colors": {
        "background": "#fdf6e3",
        "surface": "#f5efe0",
        "text": "#3f3f3f",
        "accent": "#d65d0e"
    }
}
```

---

## Icons

Icon names are resolved in this order (first hit wins):

1. **User override pack** — `~/.config/penguin/icons/<pack>/<name>.svg`
2. **Installed freedesktop icon theme** — `iconTheme` (e.g. `Papirus`), following
   the theme's `index.theme` `Inherits` chain, then `hicolor`
3. **Bundled pack** (`:/icons/<pack>/`)
4. **Bundled default pack** (`:/icons/default/`)

To override a single icon, drop an SVG (or PNG) at:

```
~/.config/penguin/icons/default/folder.svg
~/.config/penguin/icons/default/file.svg
```

`<pack>` matches the QML `IconTheme.activePack` property; the default is
`default`. The theme directory is created automatically when the config
directory is created.

Generic names used internally are mapped to freedesktop equivalents when
searching system themes (e.g. `image` → `image-x-generic`, `archive` →
`application-x-archive`, `close` → `window-close`, `add` → `list-add`).

---

## Environment variables

- `PENGUIN_ICON_THEME` — icon theme override. Only used when `config.json` has
  no `iconTheme` key.
- `PENGUIN_MODE` — `list` starts in details view (used by headless pixel
  tests).
- `PENGUIN_GRAB` — path to save an offscreen window screenshot (used by
  headless pixel tests).
- `PENGUIN_NAV_REPRO` — debug builds only: navigate to `/etc` and resize the
  view for pixel tests.
- `PENGUIN_ZOOM` — debug builds only: zoom value used by `PENGUIN_NAV_REPRO`.
- `PENGUIN_FILTER` — debug builds only: search filter applied by
  `PENGUIN_NAV_REPRO`.

Precedence for the icon theme:

```
config.json "iconTheme"  >  PENGUIN_ICON_THEME  >  "Papirus"
```

---

## Notes

- The file is plain JSON — comments are not allowed. If you want documentation
  like this embedded next to the file, keep a copy of `CONFIG.md` in the same
  directory or reference it from here.
- Deleting `config.json` restores defaults on next launch (the file is
  recreated with the default contents).
- Color overrides persist across light/dark toggles; they are applied as
  overrides on top of whichever palette is active.
