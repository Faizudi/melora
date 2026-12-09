local format = require("./format.luau")

local M = {}

function M.normalize(p)
  if p == nil then
    return nil
  end

  local artists = {}
  if type(p.artists) == "table" then
    for _, a in ipairs(p.artists) do
      if a ~= "" then
        table.insert(artists, a)
      end
    end
  end

  local title = p.title
  if title == nil or title == "" then
    title = format.titleFromUrl(p.url, noctalia.string.urlDecode) or "Unknown title"
  end

  local playerName = p.identity
  if playerName == nil or playerName == "" then
    playerName = p.busName or ""
  end

  return {
    active = true,
    player = playerName,
    trackId = p.trackId or "",
    title = title,
    artists = artists,
    artist = table.concat(artists, ", "),
    album = p.album or "",
    url = p.url or "",
    artUrl = p.artUrl or "",
    lengthMs = math.floor(p.lengthMs or 0),
  }
end

-- Tanda pengenal lagu, dipakai untuk mendeteksi pergantian lagu
function M.signature(track)
  return track.player .. "|" .. track.trackId .. "|" .. track.title .. "|" .. track.artist .. "|" .. tostring(track.lengthMs)
end

return M
