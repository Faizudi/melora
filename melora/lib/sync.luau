-- Maps a playback position to the active lyric line. Pure Luau.
local M = {}

local LAST_LINE_MS = 4000 -- assumed duration of the last line when the track length is unknown

-- Index (1-based) of the active line at positionMs, or 0 before the first line.
-- Binary search; `lines` must be sorted by t.
function M.indexAt(lines, positionMs)
  local lo = 1
  local hi = #lines
  local result = 0
  while lo <= hi do
    local mid = math.floor((lo + hi) / 2)
    if lines[mid].t <= positionMs then
      result = mid
      lo = mid + 1
    else
      hi = mid - 1
    end
  end
  return result
end

-- How far (0..1) the playback is through the line at `index`.
function M.progress(lines, index, positionMs, lengthMs)
  if index < 1 or index > #lines then
    return 0
  end

  local start = lines[index].t
  local finish
  if index < #lines then
    finish = lines[index + 1].t
  elseif lengthMs ~= nil and lengthMs > start then
    finish = lengthMs
  else
    finish = start + LAST_LINE_MS
  end

  if finish <= start then
    return 1
  end
  local p = (positionMs - start) / (finish - start)
  return math.min(1, math.max(0, p))
end

-- Convenience: returns index and progress, applying a user offset (ms).
-- A positive userOffsetMs makes lyrics appear earlier.
function M.at(lines, positionMs, userOffsetMs, lengthMs)
  local pos = positionMs + (userOffsetMs or 0)
  local index = M.indexAt(lines, pos)
  return index, M.progress(lines, index, pos, lengthMs)
end

return M
