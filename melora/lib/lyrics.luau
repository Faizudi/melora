-- Lyrics pipeline: tries each provider in order until one finds lyrics.
local providerLocal = require("./provider_local.luau")
local providerLrclib = require("./provider_lrclib.luau")

local M = {}

local PROVIDERS = { providerLocal, providerLrclib }

-- isStale() -> true when the track changed meanwhile (the result must then be ignored).
-- done(result) is called once with { status = "found" | "notfound" | "error", lyrics = ... }.
function M.load(track, isStale, done)
  local index = 0
  local sawError = false

  local function nextProvider()
    index += 1
    if isStale() then
      return
    end

    local provider = PROVIDERS[index]
    if provider == nil then
      if sawError then
        done({ status = "error" })
      else
        done({ status = "notfound" })
      end
      return
    end

    provider.fetch(track, function(result)
      if isStale() then
        return
      end
      if result.status == "found" then
        done(result)
        return
      end
      if result.status == "error" then
        sawError = true
        noctalia.log("melora: " .. provider.name .. " error: " .. tostring(result.message))
      end
      nextProvider()
    end)
  end

  nextProvider()
end

return M
