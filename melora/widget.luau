local format = require("./lib/format.luau")
local config = require("./lib/config.luau")
local sync = require("./lib/sync.luau")

noctalia.setUpdateInterval(1000)

local MAX_CHARS = 40

function update()
  local track = noctalia.state.get("melora.track")
  local status = noctalia.state.get("melora.status")

  -- No player
  if track == nil or track.active ~= true then
    barWidget.setGlyph("music-off")
    barWidget.setText("")
    return
  end

  if status == "Playing" then
    barWidget.setGlyph("player-play")
  else
    barWidget.setGlyph("player-pause")
  end

  local cfg = config.load(noctalia.getConfig)
  local text = track.title
  if track.artist ~= "" then
    text = track.artist .. " - " .. track.title
  end

  if cfg.barText == "lyric" then
    local lyrics = noctalia.state.get("melora.lyrics")
    local posMs = noctalia.state.get("melora.position")
    if lyrics ~= nil and lyrics.status == "found" and lyrics.synced and type(lyrics.lines) == "table" and posMs ~= nil then
      local idx = sync.at(lyrics.lines, posMs, cfg.lyricOffsetMs, track.lengthMs)
      if idx >= 1 and lyrics.lines[idx] ~= nil and lyrics.lines[idx].text ~= "" then
        text = lyrics.lines[idx].text
      end
    end
  end

  barWidget.setText(format.truncate(text, MAX_CHARS))
end

function onClick()
  noctalia.togglePanel("faizudi/melora:player")
end
