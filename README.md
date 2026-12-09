# Melora

Music player and synced lyrics for [Noctalia Shell](https://noctalia.dev) v5, written in Luau.

Melora is a native Noctalia plugin for Linux desktops (developed on CachyOS + Hyprland). It reads the active MPRIS player through Noctalia's own plugin API, shows a player panel that follows your theme, and displays time-synced lyrics with optional romaji and translation views.

> **Status: work in progress** (day 10 of a 14-day build). Items marked `[x]` work today; the rest are planned. See [docs/PLAN.md](docs/PLAN.md).

## Features

- [x] Track info from any MPRIS player (title, artist, album, cover art, length, position, status)
- [x] Bar widget with play/pause state and "Artist - Title"
- [x] Player panel: cover art, progress bar, status (follows the Noctalia theme)
- [x] Playback controls: previous, play/pause, next
- [ ] Synced lyrics (`.lrc`) with the current line highlighted, previous and next lines visible
- [ ] Lyric sources: local `.lrc` files and [LRCLIB](https://lrclib.net)
- [ ] Romaji and translation (English / Indonesian) views for Japanese songs
- [ ] View modes: original, romaji, translation, or a combination
- [ ] User settings and local caching

## Requirements

- [Noctalia](https://noctalia.dev) **v5.5.0 or newer** (Melora uses plugin API level 51)
- A Wayland compositor supported by Noctalia (developed on Hyprland)
- An MPRIS-compatible media player (Spotify, mpv, Firefox, YouTube Music, ...)

## Installation

### From GitHub

```bash
noctalia msg plugins source add melora git https://github.com/faizudi/melora.git
noctalia msg plugins enable faizudi/melora
```

Enabling a plugin does not place its widget on the bar. Open **Settings -> Bar -> Add widget** and add **Melora**.

### From a local checkout (development)

```bash
git clone https://github.com/faizudi/melora.git ~/dev/melora
noctalia msg plugins source add melora-dev path ~/dev/melora
noctalia msg plugins enable faizudi/melora
```

Edits to `.luau` files hot-reload. Changes to `plugin.toml` need `noctalia msg plugins disable faizudi/melora` followed by `enable`.

## Usage

- Click the Melora bar widget to open or close the player panel.
- From a terminal or a compositor keybind:

  ```bash
  noctalia msg panel-toggle faizudi/melora:player
  ```

- Playback control uses Noctalia's media IPC (`noctalia msg media toggle|next|previous`).

## Repository layout

```
melora/                  repository root
├── catalog.toml         plugin index for source repositories
├── docs/                plan, API notes, install and usage guides
├── tests/               pure-Luau unit tests
└── melora/              the plugin (id: faizudi/melora)
    ├── plugin.toml
    ├── service.luau     track detection, lyrics pipeline, caching
    ├── widget.luau      bar widget
    ├── panel.luau       player and lyrics panel
    ├── lib/             modules (format, player, ...)
    └── translations/
```

## Development

```bash
# lint the plugin manifest and scripts
noctalia plugins lint .

# follow Noctalia's log (noctalia.log() output from plugins appears here)
tail -f ~/.cache/noctalia/noctalia.log

# optional: type stubs for luau-lsp
curl -O https://raw.githubusercontent.com/noctalia-dev/official-plugins/main/noctalia.d.luau
```

Plugin entries run in isolated Luau VMs. The service entry detects track changes and publishes data through `noctalia.state`; the widget and panel read it, and read the playback position directly from `noctalia.mediaPlayer()`.

## Known limitations

- `noctalia.mediaPlayer()` is read-only. Previous / play / pause / next go through `noctalia msg media`. There is no seek command in Noctalia's media IPC, so the progress bar is display-only for now.
- Web-based players (for example YouTube Music) do not expose a file path, so local `.lrc` lookup only works for local players. Online lyric lookup covers the rest.
- Noctalia plugins run as trusted, unsandboxed scripts. Read the code before enabling any plugin.

## Roadmap

| Days | Focus |
|---|---|
| 1-3 | Environment, API verification, plugin skeleton (done) |
| 4-6 | Player data layer, player panel, playback controls |
| 7-10 | LRC parser and sync, lyric providers, lyrics view, romaji and translation |
| 11-12 | Settings and caching |
| 13-14 | Testing, bug fixes, documentation, release |

## License

[MIT](LICENSE)

## Acknowledgements

Built on the [Noctalia plugin API](https://docs.noctalia.dev/noctalia/plugins/development/). Lyric data is planned to come from local files and [LRCLIB](https://lrclib.net).
