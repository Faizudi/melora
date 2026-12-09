local cover = require("./lib/cover.luau")
local player = require("./lib/player.luau")

noctalia.setUpdateInterval(500)

local lastSig = nil
local lastStatus = nil

function update()
  local track = player.normalize(noctalia.mediaPlayer())

  -- No active player
  if track == nil then
    if lastSig ~= "none" then
      lastSig = "none"
      lastStatus = nil
      noctalia.state.set("melora.track", { active = false })
      noctalia.state.set("melora.status", "Stopped")
      noctalia.log("melora: no active player")
    end
    return
  end

  -- Track or player changed
  local sig = player.signature(track)
  if sig ~= lastSig then
    lastSig = sig
    noctalia.state.set("melora.track", track)
    noctalia.state.set("melora.cover", { sig = sig, path = "" })
    noctalia.log("melora: track -> " .. track.artist .. " - " .. track.title)

    cover.resolve(track, function(path)
      -- Ignore the result if the track changed again in the meantime.
      if sig ~= lastSig then
        return
      end
      noctalia.state.set("melora.cover", { sig = sig, path = path or "" })
      noctalia.log("melora: cover -> " .. tostring(path))
    end)
  end

  -- Status changed
  local status = noctalia.mediaPlayer().status
  if status ~= lastStatus then
    lastStatus = status
    noctalia.state.set("melora.status", status)
    noctalia.log("melora: status -> " .. tostring(status))
  end
end
