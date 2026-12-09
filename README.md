# Melora

Music player and time-synced lyrics widget for **Hyprland** (Standalone GTK4 Floating Widget) and **[Noctalia Shell](https://noctalia.dev) v5**.

Melora integrates with any MPRIS-compatible media player (Spotify, YouTube Music, mpv, Firefox, Strawberry, etc.), offering a unified Player & Lyrics interface with synced lyrics, automatic kana-to-romaji conversion, online translation, and high-quality album cover art.

> **v0.2.0 Upgrade:** Melora now includes a **Standalone Floating Widget** (`standalone/`) built with Python + GTK4/Libadwaita + `playerctl`, so any Arch Linux + Hyprland user can run Melora without Noctalia Shell.

## Features

- **MPRIS Integration:** Detects track title, artist, album, cover art, duration, playback position, and status from any MPRIS player.
- **Unified Player, Lyrics & Settings UI:**
  - **Player view:** High-resolution framed album art, live synced lyric preview card, progress bar (with seek support in Standalone mode), playback controls (`Previous`, `Play/Pause`, `Next`), and player status badge.
  - **Lyrics view:** Smooth auto-scrolling synced lyrics, active line highlight, click-to-seek (Standalone), compact mini-player bar, and plain scrollable fallback for unsynced lyrics.
- **Lyric Sources:** Local `.lrc` sidecar files and online lookup via [LRCLIB](https://lrclib.net), with configurable source priority.
- **Romaji & Translation:**
  - Supports `.romaji.lrc`, `.id.lrc`, and `.en.lrc` sidecar files, plus automatic kana-to-romaji conversion.
  - Automatic online translation (Indonesian / English) with local disk caching.
  - Toggleable **Original**, **Romaji**, and **Translation** layers with persisted view preferences (`state.json`).
- **High-Quality Cover Art:** Automatically upgrades low-resolution thumbnail URLs and fetches 600×600 square album artwork when browser players expose temporary or missing art.
- **Noctalia Bar Widget (Noctalia Shell edition):** Spinning vinyl / square / icon cover styles and customizable bar text modes (artist & title, song title, artist, live lyric line, or cover only).

---

## Option 1: Standalone Floating Widget (Arch Linux + Hyprland)

Use this if you run **Hyprland** (without Noctalia Shell) and want Melora as a toggleable floating widget.

### Requirements

```bash
sudo pacman -S python python-gobject gtk4 libadwaita playerctl
```

### Installation

```bash
git clone https://github.com/faizudi/melora.git ~/dev/melora
cd ~/dev/melora/standalone
./install.sh
```

This links `melora-standalone` into `~/.local/bin/melora-standalone` and installs the desktop entry (`~/.local/share/applications/dev.faizudi.melora.desktop`).

### Hyprland Configuration

Add the snippet from [`standalone/hyprland.conf.example`](standalone/hyprland.conf.example) to your `~/.config/hypr/hyprland.conf`:

```ini
# Float and center the Melora widget
windowrule = match:class ^(dev\.faizudi\.melora)$, float on
windowrule = match:class ^(dev\.faizudi\.melora)$, size 460 620
windowrule = match:class ^(dev\.faizudi\.melora)$, center on

# Toggle Melora with Super + M
bind = SUPER, M, exec, $HOME/.local/bin/melora-standalone --toggle
```

If you use a **Lua-based Hyprland config** (such as `dots-hyprland` / `end4`), see [`standalone/hyprland.lua.example`](standalone/hyprland.lua.example) instead.

### Bar Integration (Optional)

- **Waybar:**
  1. Add `"custom/melora"` to `modules-left`, `modules-center`, or `modules-right` in `~/.config/waybar/config.jsonc`.
  2. Copy the `"custom/melora"` block from [`standalone/waybar.jsonc.example`](standalone/waybar.jsonc.example) into `~/.config/waybar/config.jsonc` (left-click toggles Melora, right-click toggles play/pause, scroll switches tracks).
  3. *(Optional)* Copy the styles from [`standalone/waybar.css.example`](standalone/waybar.css.example) into `~/.config/waybar/style.css`.
  4. Reload Waybar (`killall waybar && waybar &` or your compositor reload keybind).
- **Quickshell (e.g., `dots-hyprland` / `end4`):**
  - See [`standalone/quickshell.qml.example`](standalone/quickshell.qml.example) for a drop-in QML bar widget (`playerctl -F` track display, left-click to toggle Melora, right-click play/pause, scroll prev/next).

### Usage (Standalone)

- `melora-standalone --toggle` — Show/hide the floating widget (single-instance).
- `melora-standalone --show` — Show the floating widget.
- `melora-standalone --player spotify` — Target a specific MPRIS player.
- `melora-standalone --quit` — Quit the running Melora instance.
- `melora-standalone --help` — Print CLI usage and options.
- `./install.sh --uninstall` (inside `standalone/`) — Remove the installed symlink and desktop entry.
- `Space` — Toggle Play/Pause (when on Player/Lyrics tabs).
- `Esc` — Hide the widget.
- Config & state are stored in `~/.config/melora/` and cached covers/translations in `~/.cache/melora/`.

---

## Option 2: Noctalia Shell Plugin

### Requirements

- [Noctalia](https://noctalia.dev) **v5.5.0 or newer** (uses plugin API level 52)
- A Wayland compositor supported by Noctalia (developed on Hyprland)
- An MPRIS-compatible media player

### Installation

#### From GitHub

```bash
noctalia msg plugins source add melora git https://github.com/faizudi/melora.git
noctalia msg plugins enable faizudi/melora
```

Enabling a plugin does not place its widget on the bar automatically. Open **Settings → Bar → Add widget** and add **Melora**.

#### From a Local Checkout (Development)

```bash
git clone https://github.com/faizudi/melora.git ~/dev/melora
noctalia msg plugins source add melora-dev path ~/dev/melora
noctalia msg plugins enable faizudi/melora
```

Edits to `.luau` files hot-reload automatically. Changes to `plugin.toml` require reloading the plugin:

```bash
noctalia msg plugins disable faizudi/melora && noctalia msg plugins enable faizudi/melora
```

### Usage (Noctalia)

- **Open Player & Lyrics:** Click the Melora bar widget to open the unified panel, then switch between **Player** and **Lyrics** using the top tab bar.
- **Optional Keybind / CLI:**

  ```bash
  noctalia msg panel-toggle faizudi/melora:player
  ```

- **Playback Controls:** Uses Noctalia's media IPC (`noctalia msg media toggle|next|previous`).

---

## Repository Layout

```text
melora/
├── catalog.toml                  Plugin index for Noctalia source repositories
├── docs/                         Architecture plan and Noctalia API notes
├── tests/                        Pure-Luau unit test suite (luau)
├── standalone/                   Standalone GTK4/Libadwaita floating widget (Hyprland)
│   ├── melora_standalone/        Python package (MPRIS, LRCLIB, kana, translate, GTK4 UI)
│   ├── tests/                    Python unit tests (unittest)
│   ├── melora-standalone         Executable launcher
│   ├── install.sh                Arch Linux / Hyprland installer
│   ├── hyprland.conf.example     Sample Hyprland windowrule & keybind
│   ├── hyprland.lua.example      Sample Lua Hyprland config (dots-hyprland / end4)
│   ├── waybar.jsonc.example      Optional Waybar custom module config
│   ├── waybar.css.example        Optional Waybar module styling
│   ├── quickshell.qml.example    Optional Quickshell bar widget example
│   └── melora.desktop            XDG desktop entry
└── melora/                       Noctalia Shell plugin package (id: faizudi/melora)
    ├── plugin.toml               Manifest, entries, and user settings
    ├── service.luau              MPRIS tracking, lyrics, translation, and cover pipeline
    ├── widget.luau               Configurable bar widget (vinyl/square/icon + text modes)
    ├── panel.luau                Unified Player & Lyrics panel
    ├── lyrics_panel.luau         Standalone lyrics panel entry
    ├── lib/                      Pure-Luau logic, providers, cache, and config modules
    ├── ui/                       Reusable UI components (controls, synced/plain lyrics)
    └── translations/             English (en.json) and Indonesian (id.json) locales
```

## Development & Testing

```bash
# Run pure-Luau unit tests (Noctalia plugin)
bash tests/run.sh

# Run Python unit tests (Standalone)
cd standalone && PYTHONPATH=. python3 -m unittest discover -s tests -v

# Lint the Noctalia plugin manifest and scripts
noctalia plugins lint .

# Follow Noctalia plugin logs
tail -f ~/.cache/noctalia/noctalia.log
```

## Known Limitations

- **Noctalia plugin:** `noctalia.mediaPlayer()` is read-only; playback controls go through `noctalia msg media`, so the progress bar in the Noctalia plugin is display-only. (The Standalone widget supports seeking via `playerctl position`.)
- Web-based players (such as YouTube Music) do not expose a local file path, so local `.lrc` lookup applies only to local players; online LRCLIB lookup and automatic translation cover web players.

## License

[MIT](LICENSE)

## Acknowledgements

Built on the [Noctalia Plugin API](https://docs.noctalia.dev/noctalia/plugins/development/) and GTK4 / Libadwaita (`playerctl` for MPRIS). Lyrics are fetched from local `.lrc` files and [LRCLIB](https://lrclib.net).
