local lyricsView = require("./ui/lyrics_view.luau")
local controls = require("./lib/controls.luau")
local config = require("./lib/config.luau")
local store = require("./lib/store.luau")

local lastKey = nil

-- View choices persisted in pluginDataDir()/state.json.
local choices = store.load()

local function saveChoices()
  store.save(choices)
end

local function render()
  local track = noctalia.state.get("melora.track")
  local lyrics = noctalia.state.get("melora.lyrics")
  local player = noctalia.mediaPlayer()

  if track == nil or track.active ~= true or player == nil or lyrics == nil then
    if lastKey ~= "none" then
      lastKey = "none"
      panel.render(lyricsView.message("music-off", "Nothing is playing", "Start a track to see its lyrics."))
    end
    return
  end

  local cfg = config.load(noctalia.getConfig)
  local posMs = math.floor(player.positionMs or 0)
  local key, body = lyricsView.buildFull(track, lyrics, posMs, cfg, choices)

  if key ~= lastKey then
    lastKey = key
    panel.render(ui.column({ flexGrow = 1, padding = 16, align = "center" }, { body }))
  end
end

local function refresh()
  lastKey = nil
  render()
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

function onOpen()
  refresh()
end

function onKey(chord, pressed, repeated)
  if chord == "space" and pressed and not repeated then
    controls.toggle()
  end
end
