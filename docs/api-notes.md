# Noctalia API Notes for Melora

Results verified on the development machine (CachyOS, Hyprland, Noctalia v5.6.0).

Legend: **[tested]** = verified hands-on, **[docs]** = from the official documentation but not tested here, **[?]** = unknown.

## Environment

| Item | Value |
|---|---|
| Noctalia | v5.6.0 (`noctalia --version`) [tested] |
| Compositor | Hyprland |
| Plugin API used | 51 (highest supported by v5.6.0: 56) [docs] |
| Main log | `~/.cache/noctalia/noctalia.log`; `noctalia.log()` from plugins is used for debugging [docs] |
| Plugin data directory | `~/.local/state/noctalia/plugins/data/<author>/<plugin>` [tested] |
| Local plugin directory | `~/.local/share/noctalia/plugins/<plugin>/` [tested] |

## Development workflow [tested]

- Register the repo: `noctalia msg plugins source add melora-dev path ~/dev/melora`
- Enable: `noctalia msg plugins enable faizudi/melora`
- The `id` in `plugin.toml` defines the plugin name. Enabling an id that does not exist still replies "ok".
- `.luau` edits hot-reload, including from a path source. `plugin.toml` changes need disable then enable.
- `enable` only makes the widget available. Add it to the bar via Settings -> Bar -> Add widget.
- A widget stays on the bar after the plugin is disabled. Remove it manually.
- Lint: `noctalia plugins lint .`
- Toggle a panel from a terminal: `noctalia msg panel-toggle faizudi/melora:player`
- Media control from a terminal: `noctalia msg media toggle|next|previous`

## Language and runtime features

| Feature | Syntax / notes | Status |
|---|---|---|
| Modules | `require("./lib/name.luau")` (relative path with extension) | [tested] |
| Data files | `noctalia.pluginDataDir()`, `writeFile`, `readFile`, `json.encode` | [tested] |
| Logging | `noctalia.log("...")` writes to `noctalia.log` | [tested] |
| Open a panel from a widget | `noctalia.togglePanel("faizudi/melora:player")` in `onClick()` | [tested] |
| Share data between entries | `noctalia.state.set/get` (plain values only) | [tested] |
| UTF-8 helpers | `utf8.len`, `utf8.offset` used for truncating Japanese text | [tested] |
| Bar glyphs | `music`, `music-off`, `player-play`, `player-pause` | [tested] |
| Writing settings from a plugin | Not possible, read-only. Runtime choices go into `state.json` | [docs] |

## `noctalia.mediaPlayer()` real data

Sample: YouTube Music desktop app (Chromium based), Japanese song.

| Field | Example | Design note |
|---|---|---|
| `busName` | `org.mpris.MediaPlayer2.chromium.instance10647` | The bus name can change between sessions |
| `identity` | `com.github.th-ch.youtube-music` | Use as the player name |
| `desktopEntry` | (empty) | Never require it |
| `status` | `Paused` / `Playing` | |
| `trackId` | `/org/chromium/MediaPlayer2/TrackList/Track...` | Unique per track; good for change detection |
| `title` | `That band` | |
| `artists` | `{kessoku band}` | Table of names |
| `album` | `That band` | May equal the title |
| `url` | (empty) | Web players give no file path; local `.lrc` lookup only works for local players |
| `artUrl` | `file:///tmp/.org.chromium.Chromium.lxv0Hd` | Temporary file in /tmp without an extension; copy it to the plugin cache. File type: [?] |
| `positionMs` | `182677.333` | Fractional; use `math.floor` |
| `lengthMs` | `213801` | |
| `rate` | `0` while paused | Never divide by `rate` |

Behavior [tested]: `positionMs` advances while Playing and stops while Paused; seeking in the player is reflected immediately.

## Media IPC [docs; toggle, next, previous tested]

`noctalia msg media play | pause | toggle | next | previous | stop | next-player | previous-player | volume-set N | volume-up | volume-down`

There is no seek command in the IPC. `mediaPlayer()` has no control functions. v5.6.0 adds no new media API [docs].

## UI [docs]

- `ui.fillLabel` (API 51): progressive color fill, intended for the active lyric line.
- `ui.scroll` with `revealKey` (API 33) and `stickToBottom`.
- `onFrameTick(deltaMs)` on panels (API 18): only runs while the panel is open.
- Colors: palette role tokens (`primary`, `on_surface`, `on_surface/0.5`), following the theme automatically.
- `ui.image` loads local files only; remote images are fetched with `noctalia.download`.
- Transforms and animation (`translateY`, `scale`, `clip`): API 52.
- `ui.ring` (API 55): circular progress, optional.

## Open questions [?]

- Image type of `artUrl` (PNG or JPEG?) and whether the path changes per track.
- How to follow the shell's corner radius in custom components (check `noctalia.getSetting`, API 26).
- Supported `[[setting]]` types (Manifest & Settings page).
- LRCLIB response format (test with `curl` on day 8).
- Value of `url` on local players (mpv, Strawberry).
