-- Loads romaji and translation companions for a track.
-- Files are named <name>.romaji.lrc, <name>.id.lrc and <name>.en.lrc.
local lrc = require("./lrc.luau")
local titleclean = require("./titleclean.luau")
local align = require("./align.luau")
local kana = require("./kana.luau")

local M = {}

local TOLERANCE_MS = 1500
local TRANSLATION_LANGS = { "id", "en" }

local function sanitize(s)
  s = string.lower(s)
  s = string.gsub(s, '[/\\:*?"<>|]', "_")
  return s
end

-- "artist - title", cleaned and lowercase, safe as a file name.
function M.baseName(track)
  local firstArtist = (track.artists and track.artists[1]) or track.artist
  local artist = titleclean.artist(firstArtist)
  local title = titleclean.title(track.title)
  return sanitize(artist .. " - " .. title)
end

function M.directory()
  local dir = noctalia.pluginDataDir()
  if dir == nil then
    return nil
  end
  local sub = dir .. "/lyrics"
  noctalia.mkdirAll(sub)
  return sub
end

local function candidatePaths(track, kind)
  local paths = {}

  local url = track.url
  if type(url) == "string" and string.sub(url, 1, 7) == "file://" then
    local path = noctalia.string.urlDecode(string.sub(url, 8))
    local stem = string.gsub(path, "%.[^./]+$", "")
    table.insert(paths, stem .. "." .. kind .. ".lrc")
  end

  local dir = M.directory()
  if dir ~= nil then
    table.insert(paths, dir .. "/" .. M.baseName(track) .. "." .. kind .. ".lrc")
  end

  return paths
end

-- Returns the parsed timed lines of the first matching file, or nil.
local function readLines(track, kind)
  for _, path in ipairs(candidatePaths(track, kind)) do
    if noctalia.fileExists(path) then
      local text = noctalia.readFile(path)
      if text ~= nil then
        local parsed = lrc.parse(text)
        if parsed.synced and #parsed.lines > 0 then
          return parsed.lines
        end
      end
    end
  end
  return nil
end

-- Returns { romaji, romajiSource, romajiCount, translations }.
-- romaji and each translation are arrays with one string per original line.
function M.load(track, originalLines)
  local result = { romaji = nil, romajiSource = nil, romajiCount = 0, translations = {} }

  local romajiLines = readLines(track, "romaji")
  if romajiLines ~= nil then
    local mapped = align.map(originalLines, romajiLines, TOLERANCE_MS)
    local count = 0
    for _, text in ipairs(mapped) do
      if text ~= "" then
        count += 1
      end
    end
    result.romaji = mapped
    result.romajiSource = "file"
    result.romajiCount = count
  else
    -- Automatic: only lines that are pure kana (no kanji) are converted.
    local auto = {}
    local count = 0
    for i, line in ipairs(originalLines) do
      if kana.hasKana(line.text) and not kana.hasKanji(line.text) then
        auto[i] = kana.toRomaji(line.text)
        count += 1
      else
        auto[i] = ""
      end
    end
    if count > 0 then
      result.romaji = auto
      result.romajiSource = "auto"
      result.romajiCount = count
    end
  end

  for _, lang in ipairs(TRANSLATION_LANGS) do
    local lines = readLines(track, lang)
    if lines ~= nil then
      result.translations[lang] = align.map(originalLines, lines, TOLERANCE_MS)
    end
  end

  return result
end

-- One log line telling where companion files go and what was found.
function M.describe(track, extras)
  local langs = {}
  for lang, _ in pairs(extras.translations) do
    table.insert(langs, lang)
  end
  table.sort(langs)

  return "melora: extras romaji=" .. tostring(extras.romajiSource)
    .. " (" .. tostring(extras.romajiCount) .. " lines), translations=[" .. table.concat(langs, ",") .. "]"
end

function M.pathHint(track)
  return "melora: companion files go in " .. tostring(M.directory()) .. "/" .. M.baseName(track) .. ".{romaji,id,en}.lrc"
end

return M
