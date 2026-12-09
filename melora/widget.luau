local format = require("./lib/format.luau")
local config = require("./lib/config.luau")
local sync = require("./lib/sync.luau")

local MAX_CHARS = 40
local COVER_SIZE = 20
local spinAngle = 0
local currentInterval = 1000

noctalia.setUpdateInterval(currentInterval)

local function setIntervalIfNeeded(ms)
  if currentInterval ~= ms then
    currentInterval = ms
    noctalia.setUpdateInterval(ms)
  end
end

local function resolveText(track, cfg)
  if cfg.barText == "none" then
    return ""
  elseif cfg.barText == "song_title" then
    return track.title
  elseif cfg.barText == "artist" then
    if track.artist ~= "" then
      return track.artist
    end
    return track.title
  end

  local fallback = track.title
  if track.artist ~= "" then
    fallback = track.artist .. " - " .. track.title
  end

  if cfg.barText == "lyric" then
    local lyrics = noctalia.state.get("melora.lyrics")
    local posMs = noctalia.state.get("melora.position")
    if lyrics ~= nil and lyrics.status == "found" and lyrics.synced and type(lyrics.lines) == "table" and posMs ~= nil then
      local idx = sync.at(lyrics.lines, posMs, cfg.lyricOffsetMs, track.lengthMs)
      if idx >= 1 and lyrics.lines[idx] ~= nil and lyrics.lines[idx].text ~= "" then
        return lyrics.lines[idx].text
      end
    end
  end

  return fallback
end

function update()
  local track = noctalia.state.get("melora.track")
  local status = noctalia.state.get("melora.status")
  local cover = noctalia.state.get("melora.cover")

  -- No active player
  if track == nil or track.active ~= true then
    setIntervalIfNeeded(1000)
    barWidget.render(ui.row({ gap = 6, align = "center" }, {
      ui.glyph({ name = "music-off", size = 16, color = "on_surface/0.5" }),
    }))
    return
  end

  local cfg = config.load(noctalia.getConfig)
  local hasCover = cover ~= nil and cover.path ~= nil and cover.path ~= ""

  if cfg.barCoverStyle == "vinyl" and hasCover and status == "Playing" then
    setIntervalIfNeeded(80)
    spinAngle = (spinAngle + 6) % 360
  else
    setIntervalIfNeeded(1000)
  end

  local items = {}

  if cfg.barCoverStyle == "vinyl" and hasCover then
    table.insert(items, ui.column({
      key = "bar-cover-vinyl",
      width = COVER_SIZE,
      height = COVER_SIZE,
      radius = math.floor(COVER_SIZE / 2),
      clip = true,
    }, {
      ui.image({
        key = "bar-cover-img-vinyl",
        path = cover.path,
        width = COVER_SIZE,
        height = COVER_SIZE,
        radius = math.floor(COVER_SIZE / 2),
        fit = "cover",
        rotation = spinAngle,
      }),
    }))
  elseif cfg.barCoverStyle == "square" and hasCover then
    table.insert(items, ui.image({
      key = "bar-cover-img-square",
      path = cover.path,
      width = COVER_SIZE,
      height = COVER_SIZE,
      radius = 4,
      fit = "cover",
    }))
  else
    local glyph = "player-pause"
    if status == "Playing" then
      glyph = "player-play"
    end
    table.insert(items, ui.glyph({ name = glyph, size = 16, color = "primary" }))
  end

  local text = resolveText(track, cfg)
  if text ~= "" then
    table.insert(items, ui.label({
      key = "bar-label",
      text = format.truncate(text, MAX_CHARS),
      fontSize = 13,
      maxLines = 1,
    }))
  end

  barWidget.render(ui.row({ gap = 8, align = "center" }, items))
end

function onClick()
  noctalia.togglePanel("faizudi/melora:player")
end
