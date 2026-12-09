local M = {}

-- Small string hash used to build stable cache file names.
local function hash(s)
  local h = 5381
  for i = 1, #s do
    h = (h * 33 + string.byte(s, i)) % 4294967296
  end
  return string.format("%08x", h)
end

local function coverDir()
  local dir = noctalia.pluginDataDir()
  if dir == nil then
    return nil
  end
  local sub = dir .. "/covers"
  noctalia.mkdirAll(sub)
  return sub
end

-- Calls cb(path) with a local image path, or cb(nil) when no cover is available.
function M.resolve(track, cb)
  local url = track.artUrl
  if url == nil or url == "" then
    cb(nil)
    return
  end

  local dir = coverDir()
  if dir == nil then
    cb(nil)
    return
  end

  local dest = dir .. "/" .. hash(url .. "|" .. track.trackId)
  if noctalia.fileExists(dest) then
    cb(dest)
    return
  end

  if string.sub(url, 1, 7) == "file://" then
    local src = noctalia.string.urlDecode(string.sub(url, 8))
    local data = noctalia.readFile(src)
    if data == nil then
      cb(nil)
      return
    end
    noctalia.writeFile(dest, data)
    cb(dest)
  elseif string.sub(url, 1, 4) == "http" then
    local accepted = noctalia.download(url, dest, function(ok)
      if ok then
        cb(dest)
      else
        cb(nil)
      end
    end)
    if not accepted then
      cb(nil)
    end
  else
    cb(nil)
  end
end

return M
