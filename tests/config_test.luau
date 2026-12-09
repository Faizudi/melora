local T = require("./helper")
local config = require("../melora/lib/config")

-- Defaults on empty or non-table input
local d = config.normalize(nil)
T.eq(d.lyricOffsetMs, 0, "default offset")
T.eq(d.lyricFontSize, 22, "default font size")
T.eq(d.preferredLang, "id", "default language")
T.eq(d.showCover, true, "default showCover")
T.eq(d.barCoverStyle, "vinyl", "default barCoverStyle")
T.eq(d.barText, "title", "default barText")
T.eq(d.lyricSource, "local_then_lrclib", "default lyricSource")

-- Valid overrides
local c = config.normalize({
  lyric_offset_ms = -250,
  lyric_font_size = 28,
  preferred_language = "en",
  show_cover = false,
  bar_cover_style = "square",
  bar_text = "lyric",
  lyric_source = "lrclib_only",
})
T.eq(c.lyricOffsetMs, -250, "custom offset")
T.eq(c.lyricFontSize, 28, "custom font size")
T.eq(c.preferredLang, "en", "custom language")
T.eq(c.showCover, false, "custom showCover")
T.eq(c.barCoverStyle, "square", "custom barCoverStyle")
T.eq(c.barText, "lyric", "custom barText")

-- New barText variants
T.eq(config.normalize({ bar_text = "artist" }).barText, "artist", "barText artist")
T.eq(config.normalize({ bar_text = "song_title" }).barText, "song_title", "barText song_title")
T.eq(config.normalize({ bar_text = "none" }).barText, "none", "barText none")
T.eq(config.normalize({ bar_cover_style = "invalid" }).barCoverStyle, "vinyl", "invalid barCoverStyle falls back")
T.eq(c.lyricSource, "lrclib_only", "custom lyricSource")

-- Clamping and invalid values
local clamped = config.normalize({
  lyric_offset_ms = 99999,
  lyric_font_size = 5,
  preferred_language = "jp",
  show_cover = "yes",
  bar_text = "unknown",
  lyric_source = 123,
})
T.eq(clamped.lyricOffsetMs, 5000, "offset clamped high")
T.eq(clamped.lyricFontSize, 14, "font size clamped low")
T.eq(clamped.preferredLang, "id", "invalid lang falls back")
T.eq(clamped.showCover, true, "invalid bool falls back")
T.eq(clamped.barText, "title", "invalid barText falls back")
T.eq(clamped.lyricSource, "local_then_lrclib", "invalid lyricSource falls back")

local lowOffset = config.normalize({ lyric_offset_ms = -99999, lyric_font_size = 100 })
T.eq(lowOffset.lyricOffsetMs, -5000, "offset clamped low")
T.eq(lowOffset.lyricFontSize, 36, "font size clamped high")

-- load() with getter function
local loaded = config.load(function(key)
  if key == "lyric_offset_ms" then
    return 150
  elseif key == "show_cover" then
    return false
  end
  return nil
end)
T.eq(loaded.lyricOffsetMs, 150, "load reads offset")
T.eq(loaded.showCover, false, "load reads show_cover")
T.eq(loaded.lyricFontSize, 22, "load falls back on nil")

T.finish()
