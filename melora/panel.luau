local format = require("./lib/format.luau")
local controls = require("./lib/controls.luau")
local controlsView = require("./ui/controls_view.luau")
local lyricsView = require("./ui/lyrics_view.luau")
local config = require("./lib/config.luau")
local store = require("./lib/store.luau")

noctalia.setUpdateInterval(250)

local COVER_SIZE = 192
local PANEL_CONTENT_WIDTH = 452
local lastRenderKey = nil

local choices = store.load()

local function saveChoices()
  store.save(choices)
end

local function cleanPlayerName(name)
  if type(name) ~= "string" or name == "" then
    return "Player"
  end
  local cleaned = string.gsub(name, "^org%.mpris%.MediaPlayer2%.", "")
  -- Strip reverse-DNS prefix like "com.github.th-ch." when present
  local short = string.match(cleaned, "[^%.]+$")
  if short ~= nil and short ~= "" and string.find(cleaned, "%.") ~= nil then
    cleaned = short
  end
  return format.truncate(cleaned, 24)
end

local function coverView(cover, size, radius)
  if cover ~= nil and cover.path ~= nil and cover.path ~= "" then
    local img = ui.image({
      key = "cover-" .. tostring(size),
      path = cover.path,
      width = size,
      height = size,
      radius = radius,
      fit = "cover",
    })
    if size >= 120 then
      return ui.column({
        key = "cover-frame-" .. tostring(size),
        padding = 4,
        radius = radius + 4,
        fill = "on_surface/0.06",
      }, { img })
    end
    return img
  end
  return ui.column({
    key = "cover-empty-" .. tostring(size),
    width = size,
    height = size,
    radius = radius,
    fill = "on_surface/0.08",
    align = "center",
    justify = "center",
  }, {
    ui.glyph({ name = "music", size = math.floor(size * 0.35), color = "on_surface/0.4" }),
  })
end

local function emptyView()
  return ui.column({ gap = 12, padding = 24, align = "center", justify = "center", flexGrow = 1 }, {
    ui.glyph({ name = "music-off", size = 56, color = "on_surface/0.4" }),
    ui.label({ text = "Nothing is playing", fontSize = 16, fontWeight = "bold" }),
    ui.label({ text = "Start a track in any MPRIS player.", fontSize = 12, color = "on_surface/0.6" }),
  })
end

local function tabBar(activeTab)
  local function variantFor(tab)
    if activeTab == tab then
      return "primary"
    end
    return "ghost"
  end

  return ui.row({
    key = "tab-bar",
    gap = 6,
    padding = 4,
    radius = 12,
    fill = "on_surface/0.06",
    align = "center",
    justify = "center",
  }, {
    ui.button({
      key = "tab-player",
      text = "Player",
      variant = variantFor("player"),
      controlSize = "sm",
      onClick = "onTabPlayer",
    }),
    ui.button({
      key = "tab-lyrics",
      text = "Lyrics",
      variant = variantFor("lyrics"),
      controlSize = "sm",
      onClick = "onTabLyrics",
    }),
  })
end

local function lyricPreviewCard(lyrics, posMs, lenMs, cfg)
  local mainText, subText, isActive = lyricsView.previewLines(lyrics, posMs, lenMs, cfg, choices)

  local mainColor = "on_surface/0.55"
  local mainWeight = "normal"
  if isActive then
    mainColor = "primary"
    mainWeight = "bold"
  end

  local lines = {
    ui.label({
      key = "preview-main",
      text = mainText,
      fontSize = 13,
      fontWeight = mainWeight,
      color = mainColor,
      maxLines = 2,
      maxWidth = PANEL_CONTENT_WIDTH - 24,
      textAlign = "center",
    }),
  }

  if subText ~= nil and subText ~= "" then
    table.insert(lines, ui.label({
      key = "preview-sub",
      text = subText,
      fontSize = 11,
      color = "on_surface/0.65",
      maxLines = 1,
      maxWidth = PANEL_CONTENT_WIDTH - 24,
      textAlign = "center",
    }))
  end

  return ui.column({
    key = "lyric-preview-card",
    width = PANEL_CONTENT_WIDTH,
    gap = 3,
    padding = 10,
    radius = 12,
    fill = "on_surface/0.05",
    align = "center",
    justify = "center",
  }, lines)
end

local function miniTransport(status)
  local playGlyph = "player-play"
  local playTooltip = "Play"
  if status == "Playing" then
    playGlyph = "player-pause"
    playTooltip = "Pause"
  end

  return ui.row({ gap = 4, align = "center" }, {
    ui.button({
      key = "mini-prev",
      glyph = "player-skip-back",
      glyphSize = 15,
      variant = "ghost",
      controlSize = "sm",
      tooltip = "Previous",
      onClick = "onPrevious",
    }),
    ui.button({
      key = "mini-toggle",
      glyph = playGlyph,
      glyphSize = 16,
      variant = "primary",
      controlSize = "sm",
      tooltip = playTooltip,
      onClick = "onToggle",
    }),
    ui.button({
      key = "mini-next",
      glyph = "player-skip-forward",
      glyphSize = 15,
      variant = "ghost",
      controlSize = "sm",
      tooltip = "Next",
      onClick = "onNext",
    }),
  })
end

local function miniPlayerBar(track, cover, status, progress)
  local subtitle = cleanPlayerName(track.player)
  if track.artist ~= "" then
    subtitle = track.artist
  end

  return ui.column({
    key = "mini-player",
    width = PANEL_CONTENT_WIDTH,
    gap = 8,
    padding = 10,
    radius = 14,
    fill = "on_surface/0.06",
  }, {
    ui.row({ gap = 10, align = "center", justify = "space_between" }, {
      ui.row({ gap = 10, align = "center", flexGrow = 1 }, {
        coverView(cover, 40, 8),
        ui.column({ gap = 2, flexGrow = 1 }, {
          ui.label({
            text = format.truncate(track.title, 26),
            fontSize = 13,
            fontWeight = "bold",
            maxLines = 1,
          }),
          ui.label({
            text = format.truncate(subtitle, 28),
            fontSize = 11,
            color = "on_surface/0.65",
            maxLines = 1,
          }),
        }),
      }),
      miniTransport(status),
    }),
    ui.progress({ progress = progress, fill = "primary", track = "on_surface/0.15", height = 3, radius = 2 }),
  })
end

local function buildPlayerTab(track, status, cover, lyrics, posMs, lenMs, progress, cfg)
  local info = {
    ui.label({ text = track.title, fontSize = 18, fontWeight = "bold", maxLines = 2, maxWidth = PANEL_CONTENT_WIDTH, textAlign = "center" }),
  }
  if track.artist ~= "" then
    table.insert(info, ui.label({ text = track.artist, fontSize = 13, color = "on_surface/0.75", maxLines = 1, maxWidth = PANEL_CONTENT_WIDTH, textAlign = "center" }))
  end
  if track.album ~= "" then
    table.insert(info, ui.label({ text = track.album, fontSize = 11, color = "on_surface/0.5", maxLines = 1, maxWidth = PANEL_CONTENT_WIDTH, textAlign = "center" }))
  end

  local statusGlyph = "player-pause"
  if status == "Playing" then
    statusGlyph = "player-play"
  end

  local children = {}
  if cfg.showCover then
    table.insert(children, coverView(cover, COVER_SIZE, 18))
  end
  table.insert(children, ui.column({ gap = 3, align = "center" }, info))
  table.insert(children, lyricPreviewCard(lyrics, posMs, lenMs, cfg))
  table.insert(children, ui.column({ gap = 6, width = PANEL_CONTENT_WIDTH }, {
    ui.progress({ progress = progress, fill = "primary", track = "on_surface/0.15", height = 6, radius = 3 }),
    ui.row({ justify = "space_between" }, {
      ui.label({ text = format.formatTime(posMs), fontSize = 11, color = "on_surface/0.6" }),
      ui.label({ text = format.formatTime(lenMs), fontSize = 11, color = "on_surface/0.6" }),
    }),
  }))
  table.insert(children, controlsView.build(status))
  table.insert(children, ui.row({
    gap = 6,
    padding = 6,
    radius = 10,
    fill = "on_surface/0.04",
    align = "center",
    justify = "center",
  }, {
    ui.glyph({ name = statusGlyph, size = 13, color = "primary" }),
    ui.label({ text = status .. " • " .. cleanPlayerName(track.player), fontSize = 11, color = "on_surface/0.6" }),
  }))

  return ui.column({ gap = 12, align = "center", flexGrow = 1, justify = "center" }, children)
end

local function render()
  local track = noctalia.state.get("melora.track")
  local status = noctalia.state.get("melora.status") or "Stopped"
  local cover = noctalia.state.get("melora.cover")
  local lyrics = noctalia.state.get("melora.lyrics")
  local player = noctalia.mediaPlayer()

  -- Empty state
  if track == nil or track.active ~= true or player == nil then
    if lastRenderKey ~= "empty" then
      lastRenderKey = "empty"
      panel.render(emptyView())
    end
    return
  end

  local cfg = config.load(noctalia.getConfig)
  local posMs = math.floor(player.positionMs or 0)
  local lenMs = track.lengthMs or 0
  local seconds = math.floor(posMs / 1000)
  local coverPath = (cover and cover.path) or ""

  local progress = 0
  if lenMs > 0 then
    progress = math.min(1, math.max(0, posMs / lenMs))
  end

  local activeTab = choices.activeTab or "player"

  if activeTab == "lyrics" then
    local lyricsKey, lyricsBody = lyricsView.buildFull(track, lyrics, posMs, cfg, choices)
    local key = table.concat({
      "lyrics", lyricsKey, status, coverPath, tostring(seconds), tostring(lenMs),
    }, "|")
    if key == lastRenderKey then
      return
    end
    lastRenderKey = key

    panel.render(ui.column({ gap = 10, padding = 16, align = "center", flexGrow = 1 }, {
      tabBar(activeTab),
      lyricsBody,
      miniPlayerBar(track, cover, status, progress),
    }))
    return
  end

  local mainPreview, subPreview = lyricsView.previewLines(lyrics, posMs, lenMs, cfg, choices)
  local key = table.concat({
    "player", track.title, track.artist, track.album, status, coverPath,
    tostring(seconds), tostring(lenMs), tostring(cfg.showCover),
    tostring(mainPreview), tostring(subPreview),
  }, "|")
  if key == lastRenderKey then
    return
  end
  lastRenderKey = key

  panel.render(ui.column({ gap = 12, padding = 16, align = "center", flexGrow = 1 }, {
    tabBar(activeTab),
    buildPlayerTab(track, status, cover, lyrics, posMs, lenMs, progress, cfg),
  }))
end

local function refresh()
  lastRenderKey = nil
  render()
end

function onPrevious()
  controls.previous()
end

function onToggle()
  controls.toggle()
end

function onKey(chord, pressed, repeated)
  if chord == "space" and pressed and not repeated then
    controls.toggle()
  end
end

function onNext()
  controls.next()
end

function onTabPlayer()
  choices.activeTab = "player"
  saveChoices()
  refresh()
end

function onTabLyrics()
  choices.activeTab = "lyrics"
  saveChoices()
  refresh()
end

function onToggleOriginal()
  choices.showOriginal = not choices.showOriginal
  saveChoices()
  refresh()
end

function onToggleRomaji()
  choices.showRomaji = not choices.showRomaji
  saveChoices()
  refresh()
end

function onToggleTranslation()
  choices.showTranslation = not choices.showTranslation
  saveChoices()
  refresh()
end

function onCycleLang()
  local langs = lyricsView.availableLangs(noctalia.state.get("melora.lyrics"))
  if #langs < 2 then
    return
  end
  local cfg = config.load(noctalia.getConfig)
  local current = lyricsView.activeLang(langs, cfg.preferredLang, choices.translationLang)
  for i, lang in ipairs(langs) do
    if lang == current then
      choices.translationLang = langs[(i % #langs) + 1]
      break
    end
  end
  saveChoices()
  refresh()
end

noctalia.state.watch("melora.position", function()
  render()
end)

noctalia.state.watch("melora.lyrics", function()
  render()
end)

noctalia.state.watch("melora.track", function()
  render()
end)

noctalia.state.watch("melora.cover", function()
  render()
end)

noctalia.state.watch("melora.status", function()
  render()
end)

function onOpen()
  refresh()
end

function update()
  render()
end
