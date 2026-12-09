-- Online lyric translation (Google Translate gtx endpoint) with local disk cache.
local M = {}

local MAX_CHUNK_CHARS = 1400

local function hash(s)
  local h = 5381
  for i = 1, #s do
    h = (h * 33 + string.byte(s, i)) % 4294967296
  end
  return string.format("%08x", h)
end

local function cacheDir()
  local dir = noctalia.pluginDataDir()
  if dir == nil or dir == "" then
    return nil
  end
  local sub = dir .. "/translations"
  noctalia.mkdirAll(sub)
  return sub
end

local function cachePath(sig, lang)
  local dir = cacheDir()
  if dir == nil then
    return nil
  end
  return dir .. "/" .. hash(tostring(sig)) .. "_" .. lang .. ".json"
end

-- Pure helper: extracts non-empty line indices and splits them into URL-safe chunks.
function M.buildChunks(lines, maxChars)
  local limit = maxChars or MAX_CHUNK_CHARS
  local chunks = {}
  local currentIndices = {}
  local currentTexts = {}
  local currentLen = 0

  for i, line in ipairs(lines) do
    local text = line.text or ""
    if text ~= "" then
      local addLen = #text + 1
      if #currentTexts > 0 and currentLen + addLen > limit then
        table.insert(chunks, { indices = currentIndices, texts = currentTexts })
        currentIndices = {}
        currentTexts = {}
        currentLen = 0
      end
      table.insert(currentIndices, i)
      table.insert(currentTexts, text)
      currentLen += addLen
    end
  end

  if #currentTexts > 0 then
    table.insert(chunks, { indices = currentIndices, texts = currentTexts })
  end

  return chunks
end

-- Pure helper: parses Google Translate gtx JSON array into an array of translated lines.
function M.parseResponse(decoded, expectedCount)
  if type(decoded) ~= "table" or type(decoded[1]) ~= "table" then
    return nil
  end

  local joined = {}
  for _, seg in ipairs(decoded[1]) do
    if type(seg) == "table" and type(seg[1]) == "string" then
      table.insert(joined, seg[1])
    end
  end

  local full = table.concat(joined, "")
  if full == "" then
    return nil
  end

  local result = {}
  local start = 1
  while true do
    local nl = string.find(full, "\n", start, true)
    if nl == nil then
      table.insert(result, string.sub(full, start))
      break
    end
    table.insert(result, string.sub(full, start, nl - 1))
    start = nl + 1
  end

  -- Trim trailing empty line if newline-terminated
  while #result > expectedCount and result[#result] == "" do
    table.remove(result)
  end

  return result
end

local function readCache(sig, lang, lineCount)
  local path = cachePath(sig, lang)
  if path == nil or not noctalia.fileExists(path) then
    return nil
  end
  local raw = noctalia.readFile(path)
  if raw == nil or raw == "" then
    return nil
  end
  local decoded = noctalia.json.decode(raw)
  if type(decoded) ~= "table" or #decoded ~= lineCount then
    return nil
  end
  return decoded
end

local function writeCache(sig, lang, mapped)
  local path = cachePath(sig, lang)
  if path == nil then
    return
  end
  noctalia.writeFile(path, noctalia.json.encode(mapped))
end

-- Translates `lines` into `lang` ("id" or "en") and calls `cb(mappedOrNil)`.
-- `isStale()` is checked before each network step.
function M.fetch(sig, lines, lang, isStale, cb)
  if type(lines) ~= "table" or #lines == 0 or (lang ~= "id" and lang ~= "en") then
    cb(nil)
    return
  end

  local cached = readCache(sig, lang, #lines)
  if cached ~= nil then
    cb(cached)
    return
  end

  local chunks = M.buildChunks(lines, MAX_CHUNK_CHARS)
  if #chunks == 0 then
    cb(nil)
    return
  end

  local mapped = {}
  for i = 1, #lines do
    mapped[i] = ""
  end

  local function runChunk(idx)
    if isStale ~= nil and isStale() then
      return
    end
    if idx > #chunks then
      writeCache(sig, lang, mapped)
      cb(mapped)
      return
    end

    local chunk = chunks[idx]
    local payload = table.concat(chunk.texts, "\n")
    local url = "https://translate.googleapis.com/translate_a/single?client=gtx&sl=auto&tl="
      .. lang
      .. "&dt=t&q="
      .. noctalia.string.urlEncode(payload)

    local accepted = noctalia.http({
      url = url,
      method = "GET",
      headers = { "Accept: application/json", "User-Agent: Melora/0.1.0" },
      follow_redirects = true,
    }, function(resp)
      if isStale ~= nil and isStale() then
        return
      end
      if not resp or resp.status ~= 200 or type(resp.body) ~= "string" then
        cb(nil)
        return
      end

      local decoded = noctalia.json.decode(resp.body)
      local translated = M.parseResponse(decoded, #chunk.indices)
      if translated == nil then
        cb(nil)
        return
      end

      for j, lineIdx in ipairs(chunk.indices) do
        local t = translated[j]
        if type(t) == "string" then
          mapped[lineIdx] = t
        end
      end

      runChunk(idx + 1)
    end)

    if not accepted then
      cb(nil)
    end
  end

  runChunk(1)
end

return M
