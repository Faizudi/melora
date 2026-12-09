local M = {}

local lastCallMs = 0
local MIN_INTERVAL_MS = 150

-- Runs `noctalia msg media <action>` without a shell (argument-array form).
local function run(action)
  -- Ignore button mashing: at most one command per MIN_INTERVAL_MS.
  local now = noctalia.nowMs()
  if now - lastCallMs < MIN_INTERVAL_MS then
    return
  end
  lastCallMs = now

  local accepted = noctalia.runAsync({ "noctalia", "msg", "media", action }, function(result)
    if result.exitCode ~= 0 then
      noctalia.log("melora: media " .. action .. " failed (exit " .. tostring(result.exitCode) .. "): " .. tostring(result.stderr))
      noctalia.notifyError("Melora", "Media command failed: " .. action)
    end
  end)

  if not accepted then
    noctalia.log("melora: could not start 'noctalia msg media " .. action .. "'")
    noctalia.notifyError("Melora", "Could not run: noctalia msg media " .. action)
  end
end

function M.toggle()
  run("toggle")
end

function M.next()
  run("next")
end

function M.previous()
  run("previous")
end

return M
