local sync = require("./lib/sync.luau")
local lyricsView = require("./ui/lyrics_view.luau")

local lastKey = nil

-- View choices (kept until the panel script reloads; saved to disk on day 11).
local showOriginal = true
local showRomaji = false
local showTranslation = false
local translationLang = nil

local LANG_ORDER = { "id", "en" }

local function availableLangs(lyrics)
  local langs = {}
  if lyrics ~= nil and lyrics.translations ~= nil then
    for _, lang in ipairs(LANG_ORDER) do
      if lyrics.translations[lang] ~= nil then
        table.insert(langs, lang)
      end
    end
  end
  return langs
end

local function activeLang(langs)
  for _, lang in ipairs(langs) do
    if lang == translationLang then
      return lang
    end
  end
  return langs[1]
end

-- What is really shown: a choice only counts when its data exists,
-- and the original is the fallback so the panel is never blank.
local function effective(lyrics, langs)
  local original = showOriginal
  local romaji = showRomaji and lyrics.romaji ~= nil
  local translation = showTranslation and #langs > 0
  if not original and not romaji and not translation then
    original = true
  end
  return original, romaji, translation
end

local function toolbar(lyrics, langs, original, romaji, translation)
  local function variantFor(active)
    if active then
      return "primary"
    end
    return "ghost"
  end

  local buttons = {
    ui.button({
      key = "btn-original",
      text = "Original",
      variant = variantFor(original),
      controlSize = "sm",
      onClick = "onToggleOriginal",
    }),
    ui.button({
      key = "btn-romaji",
      text = "Romaji",
      variant = variantFor(showRomaji),
      controlSize = "sm",
      onClick = "onToggleRomaji",
    }),
    ui.button({
      key = "btn-translation",
      text = "Translation",
      variant = variantFor(showTranslation),
      controlSize = "sm",
      onClick = "onToggleTranslation",
    }),
  }

  if translation and #langs > 1 then
    table.insert(buttons, ui.button({
      key = "btn-lang",
      text = string.upper(activeLang(langs)),
      variant = "outline",
      controlSize = "sm",
      tooltip = "Switch translation language",
      onClick = "onCycleLang",
    }))
  end

  return ui.row({ gap = 8, padding = 12, justify = "center" }, buttons)
end

local function footer(lyrics, romaji, langs)
  local text = "Source: " .. tostring(lyrics.source)
  if romaji and lyrics.romajiSource == "auto" then
    text = text .. "  |  Romaji: automatic (kana lines only)"
  elseif showRomaji and lyrics.romaji == nil then
    text = text .. "  |  Romaji: none (.romaji.lrc)"
  end
  if showTranslation and #langs == 0 then
    text = text .. "  |  Translation: none (.id/.en.lrc)"
  end
  return ui.label({ text = text, fontSize = 10, color = "on_surface/0.4", textAlign = "center", padding = 8 })
end

local function show(key, build)
  if key ~= lastKey then
    lastKey = key
    panel.render(build())
  end
end

local function render()
  local track = noctalia.state.get("melora.track")
  local lyrics = noctalia.state.get("melora.lyrics")
  local player = noctalia.mediaPlayer()

  if track == nil or track.active ~= true or player == nil or lyrics == nil then
    show("none", function()
      return lyricsView.message("music-off", "Nothing is playing", "Start a track to see its lyrics.")
    end)
    return
  end

  local base = track.title .. "|" .. tostring(lyrics.sig) .. "|"

  if lyrics.status == "loading" then
    show(base .. "loading", function()
      return lyricsView.message("loader", "Looking for lyrics", track.title)
    end)
  elseif lyrics.status == "notfound" then
    show(base .. "notfound", function()
      return lyricsView.message("mood-empty", "No lyrics found", track.title)
    end)
  elseif lyrics.status == "error" then
    show(base .. "error", function()
      return lyricsView.message("wifi-off", "Could not load lyrics", "Check your connection.")
    end)
  elseif lyrics.status ~= "found" then
    show(base .. "other", function()
      return lyricsView.message("music-off", "Nothing is playing", "")
    end)
  elseif lyrics.instrumental == true then
    show(base .. "instrumental", function()
      return lyricsView.message("music", "Instrumental", track.title)
    end)
  elseif lyrics.synced ~= true then
    show(base .. "plain", function()
      return lyricsView.plain(lyrics.lines)
    end)
  else
    local langs = availableLangs(lyrics)
    local lang = activeLang(langs)
    local original, romaji, translation = effective(lyrics, langs)

    local posMs = math.floor(player.positionMs or 0)
    local index = sync.at(lyrics.lines, posMs, 0, track.lengthMs)

    local key = table.concat({
      base, "synced", tostring(index), tostring(original), tostring(romaji), tostring(translation), tostring(lang),
    }, "|")

    show(key, function()
      local opts = { original = original }
      if romaji then
        opts.romaji = lyrics.romaji
      end
      if translation then
        opts.translation = lyrics.translations[lang]
      end

      return ui.column({ flexGrow = 1 }, {
        toolbar(lyrics, langs, original, romaji, translation),
        lyricsView.synced(lyrics.lines, index, opts),
        footer(lyrics, romaji, langs),
      })
    end)
  end
end

local function refresh()
  lastKey = nil
  render()
end

function onToggleOriginal()
  showOriginal = not showOriginal
  refresh()
end

function onToggleRomaji()
  showRomaji = not showRomaji
  refresh()
end

function onToggleTranslation()
  showTranslation = not showTranslation
  refresh()
end

function onCycleLang()
  local langs = availableLangs(noctalia.state.get("melora.lyrics"))
  if #langs < 2 then
    return
  end
  local current = activeLang(langs)
  for i, lang in ipairs(langs) do
    if lang == current then
      translationLang = langs[(i % #langs) + 1]
      break
    end
  end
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
