# Melora - 14-Day Project Plan

A music and lyrics plugin for Noctalia Shell v5 (Luau), developed locally on CachyOS + Hyprland.

Based on the official Noctalia documentation (v5.5.0 and v5.6.0). Facts are marked **[tested]** when verified on the development machine, **[docs]** when taken from the documentation, and **[?]** when still unknown.

**Progress:** days 1-4 done.

---

## 1. Key decisions

| Topic | Decision | Reason |
|---|---|---|
| Language and runtime | Luau, native Noctalia v5 plugin | Noctalia v5 only accepts Luau plugins; QML/Quickshell is the legacy v4 system [docs] |
| API level | `plugin_api = 51` | `noctalia.mediaPlayer()` and `ui.fillLabel` (progressive text fill, ideal for lyrics) arrive at level 51 (Noctalia v5.5.0+) [docs] |
| Reading track info | `noctalia.mediaPlayer()` | Official, read-only, projected position, cheap to call [tested] |
| Playback control | `noctalia msg media ...` through `noctalia.runAsync({...})` | `mediaPlayer()` has no control functions; v5.6.0 adds none [docs] |
| Seeking | Deferred (stretch goal) | No seek command in the media IPC; fallback `playerctl position` [?] |
| Primary lyric sources | Local `.lrc`, then LRCLIB | Open, no API key [?] (endpoint verified on day 8) |
| Romaji and translation | Sidecar files first (`*.romaji.lrc`, `*.en.lrc`, `*.id.lrc`), provider data later | Most reliable, works offline |
| Persisting UI choices | `state.json` in `noctalia.pluginDataDir()` | Plugins can read settings but cannot write them [docs] |

---

## 2. Verified facts

| Fact | Status | Design impact |
|---|---|---|
| A plugin is a folder with `plugin.toml` plus `.luau` scripts; each entry runs in its own isolated VM | [tested] | A slow or broken script cannot freeze the shell |
| Entry kinds: `[[widget]]`, `[[panel]]`, `[[service]]`, `[[shortcut]]`, `[[desktop_widget]]`, `[[launcher_provider]]`, `[[layer]]` | [docs] | Melora uses service + widget + panel |
| Entries do not share memory; they exchange plain values through `noctalia.state` | [tested] | The service gathers data, the UI reads it |
| `require("./lib/x.luau")` | [tested] | Code can be split into modules |
| `noctalia.mediaPlayer()` fields: `busName, identity, desktopEntry, status, trackId, title, artists, album, url, artUrl, positionMs, lengthMs, rate` | [tested] | Everything needed is available |
| `url` is empty on web players; `artUrl` is a temporary `file://` path; `rate` is 0 while paused | [tested] | Online lyric lookup is required; copy covers into a cache; never divide by `rate` |
| `ui.image` loads local files only | [docs] | Cover cache needed |
| `ui.fillLabel` gives a karaoke-style fill | [docs] | Active lyric line highlight |
| `ui.scroll` has `revealKey` and `stickToBottom` | [docs] | Auto-scroll to the active line |
| Panels get `onFrameTick` only while open | [docs] | Smooth updates without idle cost |
| Colors use palette role tokens (`primary`, `on_surface/0.5`) and follow the theme | [docs] | Theme-consistent without hardcoded colors |
| Media IPC: play, pause, toggle, next, previous, stop, volume | [tested: toggle/next/previous] | Playback buttons |
| Argument-array `runAsync` (API 24) | [docs] | No shell injection |
| `noctalia.http`, `noctalia.json`, `readFile`, `writeFile`, `pluginDataDir` | [tested: files/json] | Enough for providers and cache |
| Local development: path source, hot reload, `noctalia plugins lint .` | [tested] | Fast edit-test loop |

Similar plugins (study ideas, do not copy code, check licenses): `noxke/noctalia-media-lyrics` and `0x1ce/mpris-lyrics`. Both recommend running only one lyrics plugin at a time.

**What makes Melora different:** a complete player panel, romaji and translation view modes, and a modular, documented code base.

---

## 3. Architecture

```
        MPRIS player (Spotify / mpv / Firefox / ...)
                    |
          noctalia.mediaPlayer()  (read-only)
                    |
     +--------------v---------------+
     |  service.luau  (1 instance)  |   fetches lyrics, caches, resolves covers
     |  - track change detection    |
     |  - lyrics pipeline           |
     |  - writes state              |
     +--------------+---------------+
        noctalia.state: melora.track, melora.status, melora.cover, melora.lyrics
          +---------+----------+
 +--------v-------+   +--------v--------+
 | widget.luau    |   | panel.luau      |  reads the position straight from
 | (bar)          |   | (player+lyrics) |  mediaPlayer() and finds the active
 +----------------+   +-----------------+  lyric line itself
```

Performance principles:

1. The playback position is NOT pushed through state every tick. UIs read `mediaPlayer().positionMs` themselves (cheap) and find the active line with binary search.
2. State is published only when the track changes or lyrics finish loading.
3. Frame ticks only run while the panel is open; the bar widget updates once per second; the service does nothing without a player.
4. Re-render only when a value changed.

Module contracts (pure logic is separated from the Noctalia API so it can be tested outside the shell):

| Module | Responsibility | Uses `noctalia.*`? |
|---|---|---|
| `lib/format.luau` | time formatting, title from URL, UTF-8 safe truncation | No |
| `lib/lrc.luau` | parse LRC text into `{t, text}` lines | No |
| `lib/sync.luau` | position to active line index and line progress | No |
| `lib/titleclean.luau` | clean titles and artists for lookups | No |
| `lib/translate.luau` | merge original + romaji + translation, choose view mode | No |
| `lib/player.luau` | normalize `mediaPlayer()`, change detection | Yes |
| `lib/cover.luau` | resolve cover art into a local cache file | Yes |
| `lib/controls.luau` | wrapper around `noctalia msg media ...` | Yes |
| `lib/providers/*.luau` | `fetch(track, cb)` per lyric source | Yes |
| `lib/lyrics.luau` | pipeline: cache, local, online, state | Yes |
| `lib/cache.luau` | lyrics and cover cache in `pluginDataDir()` | Yes |
| `lib/config.luau` | read settings and `state.json` | Yes |
| `ui/*.luau` | UI components (player, lyrics, controls) | Yes (`ui.*`) |

---

## 4. Repository layout

```
melora/                          repository root
├── README.md
├── LICENSE                      (MIT)
├── CHANGELOG.md
├── catalog.toml
├── .gitignore                   (includes noctalia.d.luau)
├── docs/
│   ├── PLAN.md
│   ├── api-notes.md
│   ├── INSTALL.md
│   ├── USAGE.md
│   ├── ARCHITECTURE.md
│   └── screenshots/
├── tests/
│   ├── lrc_test.luau
│   ├── sync_test.luau
│   ├── translate_test.luau
│   └── fixtures/
└── melora/                      plugin folder (id = faizudi/melora)
    ├── plugin.toml
    ├── service.luau
    ├── widget.luau
    ├── panel.luau
    ├── thumbnail.webp           (960x540)
    ├── translations/
    │   ├── en.json
    │   └── id.json
    ├── lib/
    │   ├── format.luau
    │   ├── player.luau
    │   ├── cover.luau
    │   ├── controls.luau
    │   ├── lrc.luau
    │   ├── sync.luau
    │   ├── titleclean.luau
    │   ├── translate.luau
    │   ├── lyrics.luau
    │   ├── cache.luau
    │   ├── config.luau
    │   └── providers/
    │       ├── local.luau
    │       └── lrclib.luau
    └── ui/
        ├── player_view.luau
        ├── lyrics_view.luau
        └── controls_view.luau
```

Entry addresses: `faizudi/melora:core`, `faizudi/melora:bar`, `faizudi/melora:player`.

---

## 5. Lyrics data model

```
Lyrics = {
  source   = "local" | "lrclib" | ...,
  synced   = true/false,
  offsetMs = 0,
  lines    = {
    { t = 12340,            -- ms
      text = "...",         -- original lyric
      roma = "..." | nil,   -- romaji
      tr   = "..." | nil,   -- translation
    }, ...
  },
  trLang = "en" | "id" | nil,
}
```

View modes: `original`, `romaji`, `translation`, `original+romaji`, `original+translation`, `all`.
If data for the chosen mode is missing, show the original lyric plus a small hint (never an empty screen).

---

## 6. Feature priorities

- **P0 (required, days 1-9):** track info, player panel, controls, LRC parser, sync and highlight, local + LRCLIB lyrics.
- **P1 (days 10-12):** romaji and translation with view modes, settings, caching.
- **P2 (only if time allows):** seeking through `playerctl`, click a line to jump, extra lyric sources, automatic romaji through a helper script, desktop lyrics widget, line-change animation (needs API 52).

Cut order when behind schedule: drop P2, then simplify P1 (no extra sources, no automatic romaji). P0 is never cut.

---

## 7. Daily plan

Format per day: **Target, Tasks, Result, How to test.** Do not move on until the tests pass.

### Phase A - Setup (days 1-3) - DONE

- **Day 1:** environment and a hello-world plugin. Hot reload, lint, log location and media IPC verified.
- **Day 2:** probe plugin. `mediaPlayer()` data, `require`, `pluginDataDir()` verified. Results in `docs/api-notes.md`.
- **Day 3:** repository and plugin skeleton. Widget opens the panel; lint passes; first commit.

### Phase B - Track info and player UI (days 4-6)

#### Day 4 - Player data layer - DONE
- Modules `lib/format.luau` and `lib/player.luau`; service detects track and status changes and publishes `melora.track` and `melora.status`; bar widget shows "Artist - Title" and a status glyph.

#### Day 5 - Player panel (view)
- **Target:** a polished panel that follows the theme.
- **Tasks:** cover art (copied or downloaded into a cache by the service, placeholder when missing); title, artist, album; progress bar and `mm:ss / mm:ss`; status badge; palette tokens only; truncation of long text; empty state when nothing plays.
- **Result:** a complete static player panel.
- **How to test:** dark/light toggle and color scheme change; very long and Japanese titles; no cover; no player; CPU usage with the panel open versus closed.

#### Day 6 - Playback controls
- **Target:** previous, play/pause and next work.
- **Tasks:** `lib/controls.luau` calls `noctalia.runAsync({"noctalia","msg","media","toggle"}, cb)` and friends; check `result.exitCode` and show a light error notification; `ui/controls_view.luau`; play/pause glyph follows the status; the progress bar stays read-only (seek is P2).
- **Result:** the player is controllable from the panel (and by clicking the bar widget).
- **How to test:** three different players; rapid repeated presses; a compositor keybind bound to `noctalia msg panel-toggle faizudi/melora:player`. Note which players lack next/previous support.

### Phase C - Lyrics (days 7-10)

#### Day 7 - LRC parser and sync (pure logic)
- **Target:** parser and sync tested outside the shell.
- **Tasks:** `lib/lrc.luau` supporting `[mm:ss.xx]` and `[mm:ss.xxx]`, multiple timestamps per line, `[offset:]`, `[ar:] [ti:] [al:] [length:]`, blank lines, CRLF, sorting by time; `lib/sync.luau`: position to line index (binary search), progress 0-1 within a line, offset handling; unit tests in `tests/` with the Luau CLI.
- **How to test:** `luau tests/lrc_test.luau` and `luau tests/sync_test.luau` pass for multiple timestamps, positive and negative offsets, a position before the first line, after the last line, and a file without timestamps.

#### Day 8 - Lyric providers and matching
- **Target:** obtain synced lyrics for the playing track.
- **Tasks:** test the LRCLIB endpoint with `curl` first, then write `providers/lrclib.luau`; `providers/local.luau` (look for `.lrc` next to the music file using the `file://` URL, local players only); a provider interface `fetch(track, cb)`; `lib/titleclean.luau` (strip "(Remastered)", "feat.", "- Topic", ...); duration tolerance; `lib/lyrics.luau` (source order, states `loading/found/notfound/error`, no duplicate requests); publish `melora.lyrics`.
- **How to test:** five songs (two English, two Japanese, one instrumental); a local song with an `.lrc`; offline mode gives an error state without crashing; rapid track changes never let a stale result overwrite the new track.

#### Day 9 - Synced lyrics view
- **Target:** the core feature works.
- **Tasks:** `ui/lyrics_view.luau`: `ui.scroll` + `revealKey` on the active line; active line uses `ui.fillLabel` driven by `sync.luau`; previous and next lines dimmed; states for loading, no lyrics, and unsynced lyrics (shown statically); temporary offset adjustment; optional current line in the bar widget.
- **How to test:** compare by ear with three songs (drift under about 300 ms); pause stops the highlight; seeking in the player jumps immediately; track change resets; closing and reopening the panel keeps the right position.

#### Day 10 - Romaji, translation and view modes
- **Target:** the user can choose original, romaji, translation or a combination.
- **Tasks:** `lib/translate.luau` reads sidecar files (`<song>.romaji.lrc`, `<song>.en.lrc`, `<song>.id.lrc`) and merges them into `lines` by timestamp (tolerance around 300 ms); map provider-supplied romaji or translation to the same model if available [?]; six view modes; a mode selector in the panel; persist the choice in `state.json`.
- **How to test:** one Japanese song with hand-made sidecar files; switch all six modes without lag; missing data falls back to the original plus a hint; unit test `translate_test.luau` (timestamps not exactly equal, different line counts).

### Phase D - Settings and caching (days 11-12)

#### Day 11 - User settings and appearance
- **Tasks:** `[[setting]]` entries (default view mode, lyric source order, offset ms, lyric font size, show cover, bar text, translation language en/id); `lib/config.luau` and `onConfigChanged()`; UI translations `en.json` and `id.json`; panel size and placement; follow the shell corner radius; polish spacing and typography.
- **How to test:** change each setting while the plugin runs; correct defaults on a fresh install; invalid values do not crash; switch the shell language.

#### Day 12 - Caching
- **Tasks:** `lib/cache.luau`: lyrics in `pluginDataDir()/lyrics/<hash>.json` (key from artist|title|album|duration), negative cache for "not found" with a TTL (for example 24 h), cover cache size cap, an `onIpc` command to clear caches, rate limiting and backoff for online requests.
- **How to test:** replay a song with the network off; clear the cache over IPC; exceed the size cap and confirm old entries are evicted; the log shows no second request.

### Phase E - Testing and release (days 13-14)

#### Day 13 - Testing and bug fixing
- Run the test matrix (section 8), fix bugs, profile performance, clean up code and comments, lint clean, quiet logs.
- **How to test:** every matrix box ticked; a one-hour session without errors.

#### Day 14 - Documentation and GitHub release
- `README.md` (purpose, features, screenshots, requirements, installation, usage, configuration, IPC commands, architecture, limitations, roadmap, credits and license); `docs/INSTALL.md`, `USAGE.md`, `ARCHITECTURE.md`; keybind examples; a 960x540 `thumbnail.webp`; tag `v0.1.0` and a GitHub Release; repository description and topics.
- **How to test:** install from scratch on a clean account or VM following the README exactly; the plugin enables and lyrics appear.

---

## 8. Test matrix (day 13)

| Area | Scenarios |
|---|---|
| Players | Spotify, mpv, Firefox/YouTube, YouTube Music, one local player (for example Strawberry) |
| States | no player; player closed mid-song; pause/resume; seek; rapid skipping |
| Lyrics | synced, unsynced, not found, instrumental, very long and very short, CRLF, Japanese text |
| Modes | all six view modes; romaji and translation complete, partial, empty |
| System | plugin reload, disable/enable, dark/light and color scheme changes, multi-monitor, network off |
| Performance | idle CPU with no music, music without the panel, music with the panel open |
| Conflicts | another lyrics plugin active at the same time (document: enable only one) |

---

## 9. Risks and mitigations

| Risk | Mitigation |
|---|---|
| The Noctalia plugin API is still evolving | Pin `plugin_api`, record the tested version in the README, read release notes on every update |
| Users on Noctalia older than 5.5.0 | Document the version requirement; the API level is not lowered |
| No official control or seek API in `mediaPlayer()` | Use the media IPC; seek is P2 with `playerctl` as an optional dependency |
| Unofficial lyric sources can change or violate terms | Prioritize local files and LRCLIB; other sources as optional providers |
| Automatic romaji or translation may be inaccurate or unavailable | Start with sidecar files; automatic features are P2 |
| Plugins cannot write settings | Store runtime choices in `state.json` |
| Copying another plugin's code | Use them only for ideas; write original code; check licenses before quoting |
| Plugins are unsandboxed | Never run commands built from lyric data or responses; always use the argument-array form of `runAsync` |
| Tight 14-day schedule | Apply the cut order in section 6 |

---

## 10. Sources

- Plugin Development: https://docs.noctalia.dev/noctalia/plugins/development/
- Manifest and Settings: https://docs.noctalia.dev/noctalia/plugins/development/manifest/
- Declarative UI (v5.5.0): https://docs.noctalia.dev/noctalia/v5.5.0/plugins/development/declarative-ui/
- Runtime API (v5.5.0): https://docs.noctalia.dev/noctalia/v5.5.0/plugins/development/runtime-api/
- Plugin API Versions (v5.6.0): https://docs.noctalia.dev/noctalia/v5.6.0/plugins/development/plugin-api/
- Workflow and Publishing (v5.5.0): https://docs.noctalia.dev/noctalia/v5.5.0/plugins/development/workflow/
- IPC Media and UI (v5.5.0): https://docs.noctalia.dev/noctalia/v5.5.0/ipc/media-and-ui/
- Using Plugins: https://docs.noctalia.dev/noctalia/plugins/
- Lyrics plugin examples: https://github.com/noxke/noctalia-media-lyrics and https://github.com/OHMCFXG/noctalia-plugins
- Type stubs: https://raw.githubusercontent.com/noctalia-dev/official-plugins/main/noctalia.d.luau
