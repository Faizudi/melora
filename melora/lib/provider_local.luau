-- Looks for a .lrc file next to the audio file (local players only).
local lrc = require("./lrc.luau")

local M = { name = "local" }

function M.fetch(track, cb)
  local url = track.url
  if type(url) ~= "string" or string.sub(url, 1, 7) ~= "file://" then
    cb({ status = "notfound" })
    return
  end

  local path = noctalia.string.urlDecode(string.sub(url, 8))
  local lrcPath = string.gsub(path, "%.[^./]+$", ".lrc")
  if lrcPath == path then
    -- No extension to replace: never read the audio file itself.
    lrcPath = path .. ".lrc"
  end

  if not noctalia.fileExists(lrcPath) then
    cb({ status = "notfound" })
    return
  end

  local text = noctalia.readFile(lrcPath)
  if text == nil then
    cb({ status = "notfound" })
    return
  end

  local parsed = lrc.parse(text)
  if #parsed.lines == 0 then
    cb({ status = "notfound" })
    return
  end

  cb({
    status = "found",
    lyrics = {
      source = M.name,
      instrumental = false,
      synced = parsed.synced,
      lines = parsed.lines,
      meta = parsed.meta,
    },
  })
end

return M
