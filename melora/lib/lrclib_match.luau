-- Picks the best LRCLIB record for a track. Pure Luau.
local M = {}

local function isText(v)
  return type(v) == "string" and v ~= ""
end

-- records: array of LRCLIB records. durationSec: track length in seconds (0 = unknown).
-- Prefers synced lyrics, then plain lyrics, then instrumental; ties go to the closest duration.
function M.pickBest(records, durationSec, toleranceSec)
  local tolerance = toleranceSec or 3
  local best = nil
  local bestScore = nil

  for _, rec in ipairs(records) do
    if type(rec) == "table" then
      local hasSynced = isText(rec.syncedLyrics)
      local hasPlain = isText(rec.plainLyrics)
      local isInstrumental = rec.instrumental == true

      if hasSynced or hasPlain or isInstrumental then
        local diff = 0
        if durationSec > 0 then
          if type(rec.duration) == "number" then
            diff = math.abs(rec.duration - durationSec)
          else
            diff = tolerance
          end
        end

        if diff <= tolerance then
          local rank = 2
          if hasSynced then
            rank = 0
          elseif hasPlain then
            rank = 1
          end
          local score = rank * 1000 + diff
          if bestScore == nil or score < bestScore then
            best = rec
            bestScore = score
          end
        end
      end
    end
  end

  return best
end

return M
