local format = require("./lib/format.luau")
local controls = require("./lib/controls.luau")
local controlsView = require("./ui/controls_view.luau")

noctalia.setUpdateInterval(250)

local COVER_SIZE = 260
local lastRenderKey = nil

local function coverView(cover)
  if cover ~= nil and cover.path ~= nil and cover.path ~= "" then
    return ui.image({
      key = "cover",
      path = cover.path,
      width = COVER_SIZE,
      height = COVER_SIZE,
      radius = 16,
      fit = "cover",
    })
  end
  return ui.column({
    key = "cover-empty",
    width = COVER_SIZE,
    height = COVER_SIZE,
    radius = 16,
    fill = "on_surface/0.08",
    align = "center",
    justify = "center",
  }, {
    ui.glyph({ name = "music", size = 64, color = "on_surface/0.4" }),
  })
end

local function emptyView()
  return ui.column({ gap = 12, padding = 24, align = "center", justify = "center", flexGrow = 1 }, {
    ui.glyph({ name = "music-off", size = 56, color = "on_surface/0.4" }),
    ui.label({ text = "Nothing is playing", fontSize = 16, fontWeight = "bold" }),
    ui.label({ text = "Start a track in any MPRIS player.", fontSize = 12, color = "on_surface/0.6" }),
  })
end

local function render()
  local track = noctalia.state.get("melora.track")
  local status = noctalia.state.get("melora.status") or "Stopped"
  local cover = noctalia.state.get("melora.cover")
  local player = noctalia.mediaPlayer()

  -- Empty state
  if track == nil or track.active ~= true or player == nil then
    if lastRenderKey ~= "empty" then
      lastRenderKey = "empty"
      panel.render(emptyView())
    end
    return
  end

  local posMs = math.floor(player.positionMs or 0)
  local lenMs = track.lengthMs or 0
  local seconds = math.floor(posMs / 1000)
  local coverPath = (cover and cover.path) or ""

  -- Re-render only when something visible changed (at most once per second).
  local key = table.concat({ track.title, track.artist, track.album, status, coverPath, tostring(seconds), tostring(lenMs) }, "|")
  if key == lastRenderKey then
    return
  end
  lastRenderKey = key

  local progress = 0
  if lenMs > 0 then
    progress = math.min(1, math.max(0, posMs / lenMs))
  end

  local info = {
    ui.label({ text = track.title, fontSize = 20, fontWeight = "bold", maxLines = 2, maxWidth = 360, textAlign = "center" }),
  }
  if track.artist ~= "" then
    table.insert(info, ui.label({ text = track.artist, fontSize = 14, color = "on_surface/0.75", maxLines = 1, maxWidth = 360, textAlign = "center" }))
  end
  if track.album ~= "" then
    table.insert(info, ui.label({ text = track.album, fontSize = 12, color = "on_surface/0.5", maxLines = 1, maxWidth = 360, textAlign = "center" }))
  end

  local statusGlyph = "player-pause"
  if status == "Playing" then
    statusGlyph = "player-play"
  end

  panel.render(ui.column({ gap = 16, padding = 20, align = "center" }, {
    coverView(cover),
    ui.column({ gap = 4, align = "center" }, info),
    ui.column({ gap = 6 }, {
      ui.progress({ progress = progress, fill = "primary", track = "on_surface/0.15", height = 6, radius = 3 }),
          ui.column({ gap = 6 }, {
      ui.progress({ ... }),
      ui.row({ justify = "space_between" }, { ... }),
    }),
    controlsView.build(status),
    ui.row({ gap = 6, align = "center", justify = "center" }, {
      ...
      ui.row({ justify = "space_between" }, {
        ui.label({ text = format.formatTime(posMs), fontSize = 11, color = "on_surface/0.6" }),
        ui.label({ text = format.formatTime(lenMs), fontSize = 11, color = "on_surface/0.6" }),
      }),
    }),
    ui.row({ gap = 6, align = "center", justify = "center" }, {
      ui.glyph({ name = statusGlyph, size = 14, color = "primary" }),
      ui.label({ text = status .. " - " .. format.truncate(track.player, 30), fontSize = 11, color = "on_surface/0.6" }),
    }),
  }))
end

function onPrevious()
  controls.previous()
end

function onToggle()
  controls.toggle()
end

function onNext()
  controls.next()
end

function onOpen()
  lastRenderKey = nil
  render()
end

function update()
  render()
end
