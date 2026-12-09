local sync = require("../lib/sync.luau")

local M = {}

local WIDTH = 380
local CARD_WIDTH = 416
local SCROLL_WIDTH = 452
local MAIN_ALPHA = { 0.65, 0.42, 0.25 }
local SUB_ALPHA = { 0.5, 0.32, 0.2 }
local LANG_ORDER = { "id", "en" }

local function alphaFor(list, distance)
  if distance >= 3 then
    return list[3]
  end
  return list[distance]
end

function M.availableLangs(lyrics)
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

function M.activeLang(langs, preferredLang, translationLang)
  local target = translationLang or preferredLang
  for _, lang in ipairs(langs) do
    if lang == target then
      return lang
    end
  end
  return langs[1]
end

-- What is really shown: a choice only counts when its data exists,
-- and the original is the fallback so the view is never blank.
function M.effective(lyrics, langs, choices)
  local original = choices.showOriginal
  local romaji = choices.showRomaji and lyrics.romaji ~= nil
  local translation = choices.showTranslation and #langs > 0
  if not original and not romaji and not translation then
    original = true
  end
  return original, romaji, translation
end

function M.toolbar(lyrics, langs, original, choices, lang)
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
      variant = variantFor(choices.showRomaji),
      controlSize = "sm",
      onClick = "onToggleRomaji",
    }),
    ui.button({
      key = "btn-translation",
      text = "Translation",
      variant = variantFor(choices.showTranslation),
      controlSize = "sm",
      onClick = "onToggleTranslation",
    }),
  }

  if choices.showTranslation and #langs > 1 then
    table.insert(buttons, ui.button({
      key = "btn-lang",
      text = string.upper(lang),
      variant = "outline",
      controlSize = "sm",
      tooltip = "Switch translation language",
      onClick = "onCycleLang",
    }))
  end

  return ui.row({
    gap = 6,
    padding = 4,
    radius = 12,
    fill = "on_surface/0.06",
    align = "center",
    justify = "center",
  }, buttons)
end

function M.footer(lyrics, romaji, langs, choices)
  local parts = { "Source: " .. tostring(lyrics.source) }
  if romaji and lyrics.romajiSource == "auto" then
    table.insert(parts, "Romaji: auto")
  elseif choices.showRomaji and lyrics.romaji == nil then
    table.insert(parts, "No romaji")
  end
  if choices.showTranslation and #langs == 0 then
    table.insert(parts, "No translation")
  end
  return ui.label({
    text = table.concat(parts, "  •  "),
    fontSize = 10,
    color = "on_surface/0.45",
    textAlign = "center",
    padding = 4,
  })
end

function M.message(glyph, title, subtitle)
  return ui.column({ gap = 10, padding = 24, align = "center", justify = "center", flexGrow = 1 }, {
    ui.glyph({ name = glyph, size = 44, color = "on_surface/0.4" }),
    ui.label({ text = title, fontSize = 15, fontWeight = "bold", textAlign = "center" }),
    ui.label({ text = subtitle, fontSize = 12, color = "on_surface/0.6", maxLines = 2, maxWidth = WIDTH, textAlign = "center" }),
  })
end

-- opts = { original = bool, romaji = array or nil, translation = array or nil, fontSize = number or nil }
-- romaji and translation are arrays with one string per lyric line.
local function entryView(entry, opts)
  local active = entry.offset == 0
  local distance = math.abs(entry.offset)
  local activeSize = opts.fontSize or 22
  local dimSize = math.max(12, math.floor(activeSize * 0.68))
  local subActiveSize = math.max(11, math.floor(activeSize * 0.64))
  local subDimSize = math.max(10, math.floor(activeSize * 0.55))

  local text = entry.text
  if text == "" then
    text = "♪"
  end

  local parts = {}
  if opts.original then
    table.insert(parts, text)
  end
  if opts.romaji ~= nil then
    local r = opts.romaji[entry.index]
    if r ~= nil and r ~= "" then
      table.insert(parts, r)
    end
  end
  if opts.translation ~= nil then
    local tr = opts.translation[entry.index]
    if tr ~= nil and tr ~= "" then
      table.insert(parts, tr)
    end
  end
  -- Nothing to show for this line in the chosen mode: fall back to the original.
  if #parts == 0 then
    table.insert(parts, text)
  end

  local labels = {}
  for i, content in ipairs(parts) do
    local props = {
      key = "line-" .. entry.index .. "-part-" .. i,
      text = content,
      maxWidth = WIDTH,
      textAlign = "center",
      maxLines = 3,
    }

    if i == 1 then
      if active then
        props.fontSize = activeSize
        props.fontWeight = "bold"
        props.color = "primary"
        props.maxLines = 4
      else
        props.fontSize = dimSize
        props.color = "on_surface/" .. tostring(alphaFor(MAIN_ALPHA, distance))
      end
    else
      if active then
        props.fontSize = subActiveSize
        props.color = "on_surface/0.9"
      else
        props.fontSize = subDimSize
        props.color = "on_surface/" .. tostring(alphaFor(SUB_ALPHA, distance))
      end
    end

    table.insert(labels, ui.label(props))
  end

  if active then
    return ui.column({
      key = "line-" .. entry.index,
      width = CARD_WIDTH,
      gap = 4,
      padding = 14,
      radius = 14,
      fill = "primary/0.14",
      align = "center",
    }, labels)
  end
  return ui.column({ key = "line-" .. entry.index, width = CARD_WIDTH, gap = 3, padding = 6, align = "center" }, labels)
end

-- Synced lyrics: full scrollable list that smoothly reveals the active line.
function M.synced(lines, activeIndex, opts)
  local rows = {}
  for i, line in ipairs(lines) do
    table.insert(rows, entryView({
      index = i,
      offset = i - activeIndex,
      text = line.text,
    }, opts))
  end

  local reveal = "line-1"
  if activeIndex >= 1 and lines[activeIndex] ~= nil then
    reveal = "line-" .. tostring(activeIndex)
  end

  return ui.scroll({ width = SCROLL_WIDTH, flexGrow = 1, padding = 8, revealKey = reveal }, {
    ui.column({ gap = 14, align = "center" }, rows),
  })
end

-- Unsynced lyrics: a plain scrollable list.
function M.plain(lines)
  local rows = {}
  for i, line in ipairs(lines) do
    table.insert(rows, ui.label({
      key = "plain-" .. i,
      text = line.text,
      fontSize = 14,
      color = "on_surface/0.85",
      maxWidth = WIDTH,
      textAlign = "center",
    }))
  end
  return ui.scroll({ width = SCROLL_WIDTH, flexGrow = 1, gap = 8, padding = 16 }, rows)
end

-- Compact 1-2 line live lyric preview for the Player view.
-- Returns (mainText, subText, isActive)
function M.previewLines(lyrics, posMs, trackLengthMs, cfg, choices)
  if lyrics == nil or lyrics.status == "loading" then
    return "Looking for lyrics…", nil, false
  elseif lyrics.status == "notfound" then
    return "No lyrics found", nil, false
  elseif lyrics.status == "error" then
    return "Could not load lyrics", nil, false
  elseif lyrics.status ~= "found" then
    return "No lyrics available", nil, false
  elseif lyrics.instrumental == true then
    return "♪ Instrumental", nil, false
  elseif lyrics.synced ~= true then
    return "Unsynced lyrics available", "Tap Lyrics to read", false
  end

  local index = sync.at(lyrics.lines, posMs, cfg.lyricOffsetMs, trackLengthMs)
  if index == 0 then
    return "♪", "Intro…", false
  end

  local line = lyrics.lines[index]
  local main = (line and line.text ~= "" and line.text) or "♪"
  local sub = nil

  local langs = M.availableLangs(lyrics)
  local lang = M.activeLang(langs, cfg.preferredLang, choices.translationLang)
  local original, romaji, translation = M.effective(lyrics, langs, choices)

  if not original and romaji and lyrics.romaji[index] and lyrics.romaji[index] ~= "" then
    main = lyrics.romaji[index]
  elseif not original and translation and lyrics.translations[lang] and lyrics.translations[lang][index] and lyrics.translations[lang][index] ~= "" then
    main = lyrics.translations[lang][index]
  elseif translation and lang and lyrics.translations[lang] and lyrics.translations[lang][index] and lyrics.translations[lang][index] ~= "" then
    sub = lyrics.translations[lang][index]
  elseif romaji and lyrics.romaji[index] and lyrics.romaji[index] ~= "" then
    sub = lyrics.romaji[index]
  end

  return main, sub, true
end

-- Builds the full lyrics view (toolbar + synced/plain/message + footer) and a cache key.
function M.buildFull(track, lyrics, posMs, cfg, choices)
  local base = track.title .. "|" .. tostring(lyrics and lyrics.sig) .. "|"

  if lyrics == nil or lyrics.status == "loading" then
    return base .. "loading", M.message("loader", "Looking for lyrics", track.title)
  elseif lyrics.status == "notfound" then
    return base .. "notfound", M.message("mood-empty", "No lyrics found", track.title)
  elseif lyrics.status == "error" then
    return base .. "error", M.message("wifi-off", "Could not load lyrics", "Check your connection.")
  elseif lyrics.status ~= "found" then
    return base .. "other", M.message("music-off", "No lyrics available", "")
  elseif lyrics.instrumental == true then
    return base .. "instrumental", M.message("music", "Instrumental", track.title)
  elseif lyrics.synced ~= true then
    return base .. "plain", M.plain(lyrics.lines)
  end

  local langs = M.availableLangs(lyrics)
  local lang = M.activeLang(langs, cfg.preferredLang, choices.translationLang)
  local original, romaji, translation = M.effective(lyrics, langs, choices)
  local index = sync.at(lyrics.lines, posMs, cfg.lyricOffsetMs, track.lengthMs)

  local key = table.concat({
    base, "synced", tostring(index), tostring(original), tostring(romaji), tostring(translation),
    tostring(choices.showRomaji), tostring(choices.showTranslation), tostring(lang), tostring(cfg.lyricFontSize),
  }, "|")

  local opts = { original = original, fontSize = cfg.lyricFontSize }
  if romaji then
    opts.romaji = lyrics.romaji
  end
  if translation then
    opts.translation = lyrics.translations[lang]
  end

  local view = ui.column({ flexGrow = 1, align = "center" }, {
    M.toolbar(lyrics, langs, original, choices, lang),
    M.synced(lyrics.lines, index, opts),
    M.footer(lyrics, romaji, langs, choices),
  })
  return key, view
end

return M
