local M = {}

-- ms -> "3:02" atau "1:02:05"
function M.formatTime(ms)
  if type(ms) ~= "number" or ms < 0 then
    return "0:00"
  end
  local total = math.floor(ms / 1000)
  local h = math.floor(total / 3600)
  local m = math.floor((total % 3600) / 60)
  local s = total % 60
  if h > 0 then
    return string.format("%d:%02d:%02d", h, m, s)
  end
  return string.format("%d:%02d", m, s)
end

-- "file:///music/Lagu%20Ku.flac" -> "Lagu Ku"
function M.titleFromUrl(url, decode)
  if type(url) ~= "string" or url == "" then
    return nil
  end
  local name = string.match(url, "([^/]+)$")
  if name == nil then
    return nil
  end
  name = string.gsub(name, "%.%w+$", "")
  if decode ~= nil then
    name = decode(name)
  end
  if name == "" then
    return nil
  end
  return name
end

-- Potong teks berdasarkan jumlah KARAKTER (aman untuk huruf Jepang)
function M.truncate(s, maxChars)
  local n = utf8.len(s)
  if n == nil or n <= maxChars then
    return s
  end
  local cut = utf8.offset(s, maxChars)
  return string.sub(s, 1, cut - 1) .. "…"
end

return M
