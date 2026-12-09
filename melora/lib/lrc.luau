-- LRC parser. Pure Luau: no dependency on the noctalia.* API,
-- so it can be unit-tested with the Luau CLI.
--
-- parse(text) returns:
--   {
--     synced = true/false,
--     meta   = { ar = "...", ti = "...", ... },   -- lowercase keys
--     lines  = { { t = <ms>, text = "..." }, ... } -- sorted by t; unsynced lines have no t
--   }
local M = {}

local function trim(s)
  return (string.gsub(s, "^%s*(.-)%s*$", "%1"))
end

local function splitLines(text)
  text = string.gsub(text, "\r\n", "\n")
  text = string.gsub(text, "\r", "\n")
  local lines = {}
  local pos = 1
  while true do
    local nl = string.find(text, "\n", pos, true)
    if nl == nil then
      table.insert(lines, string.sub(text, pos))
      break
    end
    table.insert(lines, string.sub(text, pos, nl - 1))
    pos = nl + 1
  end
  return lines
end

-- "mm:ss", "mm:ss.x", "mm:ss.xx", "mm:ss.xxx" -> milliseconds, or nil if not a timestamp.
local function parseTimestamp(tag)
  local m, s, frac = string.match(tag, "^(%d+):(%d+)[%.:](%d+)$")
  if m == nil then
    m, s = string.match(tag, "^(%d+):(%d+)$")
  end
  if m == nil then
    return nil
  end

  local fracMs = 0
  if frac ~= nil then
    -- "5" -> 500, "05" -> 50, "50" -> 500, "345" -> 345
    fracMs = tonumber(string.sub(frac .. "00", 1, 3))
  end
  return (tonumber(m) * 60 + tonumber(s)) * 1000 + fracMs
end

-- Removes enhanced-LRC word timing tags such as <00:01.50>.
local function stripWordTags(text)
  return (string.gsub(text, "<%d+:%d+[%.:]?%d*>", ""))
end

function M.parse(text)
  local result = { synced = false, meta = {}, lines = {} }
  if type(text) ~= "string" or text == "" then
    return result
  end

  -- Strip a UTF-8 byte order mark.
  if string.sub(text, 1, 3) == "\239\187\191" then
    text = string.sub(text, 4)
  end

  local offsetMs = 0
  local timed = {}
  local plain = {}

  for _, raw in ipairs(splitLines(text)) do
    local rest = raw
    local stamps = {}
    local metaKey = nil
    local metaValue = nil

    -- Read all leading [..] tags of the line.
    while true do
      local tag, after = string.match(rest, "^%s*%[([^%]]*)%]()")
      if tag == nil then
        break
      end

      local ms = parseTimestamp(tag)
      if ms ~= nil then
        table.insert(stamps, ms)
      elseif #stamps == 0 then
        local key, value = string.match(tag, "^(%a+)%s*:%s*(.*)$")
        if key ~= nil then
          metaKey = string.lower(key)
          metaValue = trim(value)
        end
      end

      rest = string.sub(rest, after)
      if metaKey ~= nil then
        break
      end
    end

    if metaKey ~= nil then
      result.meta[metaKey] = metaValue
      if metaKey == "offset" then
        offsetMs = tonumber(metaValue) or 0
      end
    elseif #stamps > 0 then
      local content = trim(stripWordTags(rest))
      for _, ms in ipairs(stamps) do
        table.insert(timed, { t = ms, text = content, order = #timed + 1 })
      end
    else
      local content = trim(stripWordTags(raw))
      if content ~= "" then
        table.insert(plain, { text = content })
      end
    end
  end

  if #timed > 0 then
    table.sort(timed, function(a, b)
      if a.t ~= b.t then
        return a.t < b.t
      end
      return a.order < b.order
    end)

    -- LRC spec: a positive [offset:] makes lyrics appear EARLIER.
    for _, line in ipairs(timed) do
      local t = line.t - offsetMs
      if t < 0 then
        t = 0
      end
      table.insert(result.lines, { t = t, text = line.text })
    end
    result.synced = true
  else
    for _, line in ipairs(plain) do
      table.insert(result.lines, { text = line.text })
    end
  end

  return result
end

return M
