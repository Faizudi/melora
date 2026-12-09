local sync = require("./lib/sync.luau")
local format = require("./lib/format.luau")
local lyricsView = require("./ui/lyrics_view.luau")

local lastKey = nil
local lastLogMs = 0

local function show(key, view, debugText)
  if key ~= lastKey then
    lastKey = key
    panel.render(ui.column({ flexGrow = 1 }, {
      view,
      ui.label({ text = debugText, fontSize = 10, color = "on_surface/0.4", textAlign = "center" }),
    }))
  end
end

local function render()
  local track = noctalia.state.get("melora.track")
  local lyrics = noctalia.state.get("melora.lyrics")
  local player = noctalia.mediaPlayer()

  if track == nil or track.active ~= true or player == nil or lyrics == nil then
    show("none", lyricsView.message("music-off", "Nothing is playing", "Start a track to see its lyrics."), "no data")
    return
  end

  local base = track.title .. "|" .. tostring(lyrics.sig) .. "|"
  local status = tostring(lyrics.status)
  local lineCount = 0
  if type(lyrics.lines) == "table" then
    lineCount = #lyrics.lines
  end

  if lyrics.status ~= "found" then
    show(base .. status, lyricsView.message("music-off", "Lyrics: " .. status, track.title), "status=" .. status)
    return
  end

  if lyrics.instrumental == true then
    show(base .. "instrumental", lyricsView.message("music", "Instrumental", track.title), "instrumental")
    return
  end

  if lyrics.synced ~= true then
    show(base .. "plain", lyricsView.plain(lyrics.lines), "plain, lines=" .. lineCount)
    return
  end

  local posMs = math.floor(player.positionMs or 0)
  local index = sync.at(lyrics.lines, posMs, 0, track.lengthMs)
  local first = lyrics.lines[1]
  local firstT = "nil"
  if first ~= nil then
    firstT = tostring(first.t) .. " (" .. type(first.t) .. ")"
  end

  local debugText = "pos=" .. format.formatTime(posMs) .. " index=" .. index .. "/" .. lineCount .. " first.t=" .. firstT

  local now = noctalia.nowMs()
  if now - lastLogMs > 2000 then
    lastLogMs = now
    noctalia.log("melora-debug: " .. debugText)
  end

  show(base .. "synced|" .. index .. "|" .. math.floor(posMs / 1000), lyricsView.synced(lyrics.lines, index), debugText)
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

function onOpen()
  lastKey = nil
  render()
end
