local format = require("./lib/format.luau")

noctalia.setUpdateInterval(1000)

local MAX_CHARS = 40

function update()
  local track = noctalia.state.get("melora.track")
  local status = noctalia.state.get("melora.status")

  -- Tidak ada pemutar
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

  local text = track.title
  if track.artist ~= "" then
    text = track.artist .. " - " .. track.title
  end
  barWidget.setText(format.truncate(text, MAX_CHARS))
end

function onClick()
  noctalia.togglePanel("faizudi/melora:player")
end
