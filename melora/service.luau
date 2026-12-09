local player = require("./lib/player.luau")

noctalia.setUpdateInterval(500)

local lastSig = nil
local lastStatus = nil

function update()
  local track = player.normalize(noctalia.mediaPlayer())

  -- Tidak ada pemutar aktif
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

  -- Ganti lagu atau ganti pemutar
  local sig = player.signature(track)
  if sig ~= lastSig then
    lastSig = sig
    noctalia.state.set("melora.track", track)
    noctalia.log("melora: track -> " .. track.artist .. " - " .. track.title)
  end

  -- Ganti status
  local status = noctalia.mediaPlayer().status
  if status ~= lastStatus then
    lastStatus = status
    noctalia.state.set("melora.status", status)
    noctalia.log("melora: status -> " .. tostring(status))
  end
end
