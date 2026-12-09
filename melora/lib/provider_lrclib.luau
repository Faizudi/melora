-- Fetches lyrics from LRCLIB (https://lrclib.net).
local lrc = require("./lrc.luau")
local titleclean = require("./titleclean.luau")
local match = require("./lrclib_match.luau")

local M = { name = "lrclib" }

local BASE = "https://lrclib.net/api"
local USER_AGENT = "User-Agent: Melora/0.1.0 (https://github.com/faizudi/melora)"
local TOLERANCE_SEC = 3

local function enc(s)
  return noctalia.string.urlEncode(s)
end

local function request(path, cb)
  local accepted = noctalia.http({
    url = BASE .. path,
    method = "GET",
    headers = { "Accept: application/json", USER_AGENT },
    follow_redirects = true,
  }, cb)

  if not accepted then
    cb({ ok = false, status = 0, body = "" })
  end
end

local function isText(v)
  return type(v) == "string" and v ~= ""
end

-- Converts an LRCLIB record into Melora's lyrics table, or nil when it has no usable text.
local function toLyrics(rec)
  if rec.instrumental == true then
    return { source = M.name, instrumental = true, synced = false, lines = {}, meta = {} }
  end

  if isText(rec.syncedLyrics) then
    local parsed = lrc.parse(rec.syncedLyrics)
    if parsed.synced and #parsed.lines > 0 then
      return { source = M.name, instrumental = false, synced = true, lines = parsed.lines, meta = parsed.meta }
    end
  end

  if isText(rec.plainLyrics) then
    local parsed = lrc.parse(rec.plainLyrics)
    if #parsed.lines > 0 then
      return { source = M.name, instrumental = false, synced = false, lines = parsed.lines, meta = parsed.meta }
    end
  end

  return nil
end

function M.fetch(track, cb)
  local firstArtist = (track.artists and track.artists[1]) or track.artist
  local artist = titleclean.artist(firstArtist)
  local title = titleclean.title(track.title)
  local album = titleclean.title(track.album)
  local durationSec = math.floor((track.lengthMs or 0) / 1000 + 0.5)

  if artist == "" or title == "" then
    cb({ status = "notfound" })
    return
  end

  local function trySearch()
    request("/search?q=" .. enc(artist .. " " .. title), function(resp)
      if resp.status ~= 200 then
        cb({ status = "error", message = "search HTTP " .. tostring(resp.status) })
        return
      end

      local data = noctalia.json.decode(resp.body)
      if type(data) ~= "table" then
        cb({ status = "error", message = "bad search response" })
        return
      end

      local best = match.pickBest(data, durationSec, TOLERANCE_SEC)
      local lyrics = nil
      if best ~= nil then
        lyrics = toLyrics(best)
      end

      if lyrics == nil then
        cb({ status = "notfound" })
      else
        cb({ status = "found", lyrics = lyrics })
      end
    end)
  end

  -- Exact lookup first.
  local path = "/get?artist_name=" .. enc(artist) .. "&track_name=" .. enc(title)
  if album ~= "" then
    path = path .. "&album_name=" .. enc(album)
  end
  if durationSec > 0 then
    path = path .. "&duration=" .. tostring(durationSec)
  end

  request(path, function(resp)
    if resp.status == 200 then
      local rec = noctalia.json.decode(resp.body)
      if type(rec) == "table" then
        local lyrics = toLyrics(rec)
        if lyrics ~= nil then
          cb({ status = "found", lyrics = lyrics })
          return
        end
      end
      trySearch()
    elseif resp.status == 404 then
      trySearch()
    else
      cb({ status = "error", message = "HTTP " .. tostring(resp.status) })
    end
  end)
end

return M
