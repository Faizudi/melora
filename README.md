# Melora

Music player and time-synced lyrics plugin for [Noctalia Shell](https://noctalia.dev) v5, written in Luau.

Melora integrates with any MPRIS-compatible media player through Noctalia's native plugin API, offering a customizable bar widget, a unified Player & Lyrics panel that follows your Noctalia theme, and synced lyrics with automatic romaji and translation support.

## Features

- **MPRIS Integration:** Detects track title, artist, album, cover art, duration, playback position, and status from any MPRIS player (Spotify, YouTube Music, mpv, Firefox, Strawberry, etc.).
- **Customizable Bar Widget:**
  - **Cover styles:** Spinning vinyl album art, square album art, or play/pause status icon.
  - **Text modes:** Artist & title, song title only, artist/band name only, live active lyric line, or cover/icon only.
- **Unified Player & Lyrics Panel:**
  - **Player view:** High-resolution framed album art, live synced lyric preview card, progress bar, playback controls (`Previous`, `Play/Pause`, `Next`), and player status badge.
  - **Lyrics view:** Smooth auto-scrolling synced lyrics (`ui.scroll` + `revealKey`), active line highlight, compact mini-player bar with transport controls, and plain scrollable fallback for unsynced lyrics.
- **Lyric Sources:** Local `.lrc` sidecar files and online lookup via [LRCLIB](https://lrclib.net), with configurable source priority.
- **Romaji & Translation:**
  - Supports `.romaji.lrc`, `.id.lrc`, and `.en.lrc` sidecar files, plus automatic kana-to-romaji conversion.
  - Automatic online translation (Indonesian / English) with local disk caching.
  - Toggleable **Original**, **Romaji**, and **Translation** layers with persisted view preferences (`state.json`).
- **High-Quality Cover Art:** Automatically upgrades low-resolution thumbnail URLs and fetches 600×600 square album artwork when browser players expose temporary or missing art.
- **Localized Settings:** Configurable timing offset, active lyric font size, preferred translation language, bar widget appearance, and lyric source order (English and Indonesian UI translations included).

## Requirements

- [Noctalia](https://noctalia.dev) **v5.5.0 or newer** (uses plugin API level 52)
- A Wayland compositor supported by Noctalia (developed on Hyprland)
- An MPRIS-compatible media player

## Installation

### From GitHub

```bash
noctalia msg plugins source add melora git https://github.com/faizudi/melora.git
noctalia msg plugins enable faizudi/melora
```

Enabling a plugin does not place its widget on the bar automatically. Open **Settings → Bar → Add widget** and add **Melora**.

### From a Local Checkout (Development)

```bash
git clone https://github.com/faizudi/melora.git ~/dev/melora
noctalia msg plugins source add melora-dev path ~/dev/melora
noctalia msg plugins enable faizudi/melora
```

Edits to `.luau` files hot-reload automatically. Changes to `plugin.toml` require reloading the plugin:

```bash
noctalia msg plugins disable faizudi/melora && noctalia msg plugins enable faizudi/melora
```

## Usage

- **Open Player & Lyrics:** Click the Melora bar widget to open the unified panel, then switch between **Player** and **Lyrics** using the top tab bar.
- **Optional Keybind / CLI:** You can still toggle the panel directly from a terminal or compositor keybind:

  ```bash
  noctalia msg panel-toggle faizudi/melora:player
  ```

- **Playback Controls:** Uses Noctalia's media IPC (`noctalia msg media toggle|next|previous`).

## Repository Layout

```text
melora/
├── catalog.toml              Plugin index for source repositories
├── docs/                     Architecture plan and Noctalia API notes
├── tests/                    Pure-Luau unit test suite (luau)
└── melora/                   Plugin package (id: faizudi/melora)
    ├── plugin.toml           Manifest, entries, and user settings
    ├── service.luau          MPRIS tracking, lyrics, translation, and cover pipeline
    ├── widget.luau           Configurable bar widget (vinyl/square/icon + text modes)
    ├── panel.luau            Unified Player & Lyrics panel
    ├── lyrics_panel.luau     Standalone lyrics panel entry
    ├── lib/                  Pure-Luau logic, providers, cache, and config modules
    ├── ui/                   Reusable UI components (controls, synced/plain lyrics)
    └── translations/         English (en.json) and Indonesian (id.json) locales
```

## Development & Testing

```bash
# Run pure-Luau unit tests
bash tests/run.sh

# Lint the plugin manifest and scripts
noctalia plugins lint .

# Follow Noctalia plugin logs
tail -f ~/.cache/noctalia/noctalia.log
```

## Known Limitations

- `noctalia.mediaPlayer()` is read-only; playback controls go through `noctalia msg media`. Because Noctalia's media IPC does not expose a seek command, the progress bar is display-only.
- Web-based players (such as YouTube Music) do not expose a local file path, so local `.lrc` lookup applies only to local players; online LRCLIB lookup and automatic translation cover web players.

## Roadmap

| Days | Focus | Status |
|---|---|---|
| 1–3 | Environment, API verification, plugin skeleton | Done |
| 4–6 | Player data layer, player panel, playback controls | Done |
| 7–10 | LRC parser & sync, lyric providers, lyrics view, romaji & translation | Done |
| 11–12 | Settings, translations, and local caching | Done |
| 13–14 | Unified UI polish, HQ covers, bar widget modes, testing & docs | Done |

## License

[MIT](LICENSE)

## Acknowledgements

Built on the [Noctalia Plugin API](https://docs.noctalia.dev/noctalia/plugins/development/). Lyrics are fetched from local `.lrc` files and [LRCLIB](https://lrclib.net).
