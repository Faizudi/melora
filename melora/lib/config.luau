-- Normalizes and validates Melora plugin settings. Pure Luau.
local M = {}

M.DEFAULTS = {
  lyricOffsetMs = 0,
  lyricFontSize = 22,
  preferredLang = "id",
  showCover = true,
  barCoverStyle = "vinyl",
  barText = "title",
  lyricSource = "local_then_lrclib",
}

local VALID_LANGS = { id = true, en = true }
local VALID_BAR_COVER = { icon = true, square = true, vinyl = true }
local VALID_BAR_TEXT = { title = true, song_title = true, artist = true, lyric = true, none = true }
local VALID_SOURCES = {
  local_then_lrclib = true,
  lrclib_only = true,
  local_only = true,
}

local function clampInt(value, fallback, minVal, maxVal)
  local n = tonumber(value)
  if n == nil then
    return fallback
  end
  n = math.floor(n + 0.5)
  if n < minVal then
    return minVal
  end
  if n > maxVal then
    return maxVal
  end
  return n
end

local function asBool(value, fallback)
  if type(value) == "boolean" then
    return value
  end
  return fallback
end

local function asChoice(value, validMap, fallback)
  if type(value) == "string" and validMap[value] then
    return value
  end
  return fallback
end

function M.normalize(raw)
  if type(raw) ~= "table" then
    raw = {}
  end

  return {
    lyricOffsetMs = clampInt(raw.lyric_offset_ms, M.DEFAULTS.lyricOffsetMs, -5000, 5000),
    lyricFontSize = clampInt(raw.lyric_font_size, M.DEFAULTS.lyricFontSize, 14, 36),
    preferredLang = asChoice(raw.preferred_language, VALID_LANGS, M.DEFAULTS.preferredLang),
    showCover = asBool(raw.show_cover, M.DEFAULTS.showCover),
    barCoverStyle = asChoice(raw.bar_cover_style, VALID_BAR_COVER, M.DEFAULTS.barCoverStyle),
    barText = asChoice(raw.bar_text, VALID_BAR_TEXT, M.DEFAULTS.barText),
    lyricSource = asChoice(raw.lyric_source, VALID_SOURCES, M.DEFAULTS.lyricSource),
  }
end

-- Reads all declared settings via noctalia.getConfig (or any getter function).
function M.load(getConfig)
  if type(getConfig) ~= "function" then
    return M.normalize({})
  end

  return M.normalize({
    lyric_offset_ms = getConfig("lyric_offset_ms"),
    lyric_font_size = getConfig("lyric_font_size"),
    preferred_language = getConfig("preferred_language"),
    show_cover = getConfig("show_cover"),
    bar_cover_style = getConfig("bar_cover_style"),
    bar_text = getConfig("bar_text"),
    lyric_source = getConfig("lyric_source"),
  })
end

return M
