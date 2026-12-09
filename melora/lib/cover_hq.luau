-- High-quality cover art resolver: upgrades known low-res thumbnail URLs,
-- fetches 600x600 square artwork from iTunes when artUrl is missing or a /tmp/ browser dump,
-- and falls back to cover.resolve().
local cover = require("./cover.luau")
local titleclean = require("./titleclean.luau")

local M = {}

local function hash(s)
  local h = 5381
  for i = 1, #s do
    h = (h * 33 + string.byte(s, i)) % 4294967296
  end
  return string.format("%08x", h)
end

local function coverDir()
  local dir = noctalia.pluginDataDir()
  if dir == nil or dir == "" then
    return nil
  end
  local sub = dir .. "/covers"
  noctalia.mkdirAll(sub)
  return sub
end

-- Pure helper: upgrades known low-res HTTP art URLs (YouTube Music / Google / ytimg).
function M.upgradeUrl(url)
  if type(url) ~= "string" or url == "" then
    return url
  end
  if string.find(url, "googleusercontent%.com") ~= nil or string.find(url, "ggpht%.com") ~= nil then
    local upgraded = string.gsub(url, "=w%d+%-h%d+[^&]*", "=w600-h600-l90-rj")
    if upgraded ~= url then
      return upgraded
    end
    upgraded = string.gsub(url, "=s%d+[^&]*", "=s600")
    return upgraded
  end
  if string.find(url, "i%.ytimg%.com") ~= nil then
    local upgraded = string.gsub(url, "/default%.jpg", "/hqdefault.jpg")
    upgraded = string.gsub(upgraded, "/mqdefault%.jpg", "/hqdefault.jpg")
    return upgraded
  end
  return url
end

local function isBrowserTempArt(url)
  if type(url) ~= "string" or url == "" then
    return true
  end
  return string.sub(url, 1, 12) == "file:///tmp/" or string.find(url, "%.org%.chromium%.") ~= nil
end

local function fetchItunesCover(track, cb)
  local firstArtist = (track.artists and track.artists[1]) or track.artist or ""
  local artist = titleclean.artist(firstArtist)
  local title = titleclean.title(track.title or "")
  if title == "" then
    cb(nil)
    return
  end

  local dir = coverDir()
  if dir == nil then
    cb(nil)
    return
  end

  local query = title
  if artist ~= "" then
    query = artist .. " " .. title
  end

  local cacheFile = dir .. "/hq_" .. hash(string.lower(query)) .. ".jpg"
  if noctalia.fileExists(cacheFile) then
    cb(cacheFile)
    return
  end

  local url = "https://itunes.apple.com/search?term="
    .. noctalia.string.urlEncode(query)
    .. "&entity=song&limit=1"

  local accepted = noctalia.http({
    url = url,
    method = "GET",
    headers = { "Accept: application/json", "User-Agent: Melora/0.1.0" },
    follow_redirects = true,
  }, function(resp)
    if not resp or resp.status ~= 200 or type(resp.body) ~= "string" then
      cb(nil)
      return
    end
    local data = noctalia.json.decode(resp.body)
    if type(data) ~= "table" or type(data.results) ~= "table" or #data.results == 0 then
      cb(nil)
      return
    end
    local art = data.results[1].artworkUrl100
    if type(art) ~= "string" or art == "" then
      cb(nil)
      return
    end
    local hqUrl = string.gsub(art, "100x100bb", "600x600bb")
    local dlOk = noctalia.download(hqUrl, cacheFile, function(ok)
      if ok then
        cb(cacheFile)
      else
        cb(nil)
      end
    end)
    if not dlOk then
      cb(nil)
    end
  end)

  if not accepted then
    cb(nil)
  end
end

function M.resolve(track, cb)
  if track == nil then
    cb(nil)
    return
  end

  -- Upgrade HTTP URLs directly when available.
  if type(track.artUrl) == "string" and string.sub(track.artUrl, 1, 4) == "http" then
    local upgradedTrack = {}
    for k, v in pairs(track) do
      upgradedTrack[k] = v
    end
    upgradedTrack.artUrl = M.upgradeUrl(track.artUrl)
    cover.resolve(upgradedTrack, cb)
    return
  end

  -- For browser /tmp/ thumbnails or missing artUrl, try HQ 600x600 square cover first,
  -- then fall back to the local /tmp/ file if iTunes has no match.
  if isBrowserTempArt(track.artUrl) then
    fetchItunesCover(track, function(hqPath)
      if hqPath ~= nil then
        cb(hqPath)
        return
      end
      cover.resolve(track, cb)
    end)
    return
  end

  cover.resolve(track, cb)
end

return M
