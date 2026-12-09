-- Cleans track titles and artist names before a lyrics lookup. Pure Luau.
local M = {}

-- A "(...)" or "[...]" group is removed when it contains one of these (case-insensitive).
local NOISE = {
  "remaster", "official", "video", "lyric", "audio", "visualizer",
  "explicit", "feat.", "ft.", "featuring", "mv", "hd", "hq",
}

local function trim(s)
  return (string.gsub(s, "^%s*(.-)%s*$", "%1"))
end

local function containsNoise(inner)
  local lowered = string.lower(inner)
  for _, word in ipairs(NOISE) do
    if string.find(lowered, word, 1, true) then
      return true
    end
  end
  return false
end

-- Removes "(...)" and "[...]" groups that only carry release noise.
local function stripNoiseGroups(s)
  local patterns = { "%(([^%(%)%[%]]*)%)", "%[([^%(%)%[%]]*)%]" }
  for _, pattern in ipairs(patterns) do
    s = string.gsub(s, pattern, function(inner)
      if containsNoise(inner) then
        return ""
      end
      return nil -- keep the original text
    end)
  end
  return s
end

local function cleanCommon(s)
  if type(s) ~= "string" then
    return ""
  end
  s = stripNoiseGroups(s)
  s = string.gsub(s, "%s+%-%s+.*[Rr]emaster.*$", "") -- " - 2011 Remaster"
  s = string.gsub(s, "%s+[Ff]eat%.?%s+.*$", "")      -- " feat. Someone"
  s = string.gsub(s, "%s+[Ff]t%.%s+.*$", "")         -- " ft. Someone"
  s = string.gsub(s, "%s+", " ")
  return trim(s)
end

function M.title(s)
  return cleanCommon(s)
end

function M.artist(s)
  s = cleanCommon(s)
  s = string.gsub(s, "%s*%-%s*[Tt]opic$", "") -- YouTube auto-generated "Artist - Topic"
  s = string.gsub(s, "[Vv][Ee][Vv][Oo]$", "")
  return trim(s)
end

return M
