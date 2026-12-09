-- Matches companion lines (romaji, translation) to the original lines by timestamp. Pure Luau.
local M = {}

-- Returns an array with one string per original line ("" when there is no match).
-- Both inputs must be sorted by t. A companion line is used at most once.
function M.map(original, other, toleranceMs)
  local tolerance = toleranceMs or 1500
  local result = {}
  local j = 1
  local lastUsed = 0

  for i, line in ipairs(original) do
    while other[j + 1] ~= nil and math.abs(other[j + 1].t - line.t) <= math.abs(other[j].t - line.t) do
      j += 1
    end

    local candidate = other[j]
    if candidate ~= nil and j > lastUsed and math.abs(candidate.t - line.t) <= tolerance then
      result[i] = candidate.text
      lastUsed = j
    else
      result[i] = ""
    end
  end

  return result
end

return M
