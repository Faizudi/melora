-- Picks the lines to show around the active line. Pure Luau.
local M = {}

-- Returns an array of { index = i, offset = i - activeIndex, text = "..." }.
-- activeIndex 0 means "before the first line": the first lines are shown as upcoming.
function M.slice(lines, activeIndex, context)
  local result = {}
  local first = activeIndex - context
  local last = activeIndex + context
  if activeIndex == 0 then
    first = 1
    last = context + 1
  end
  for i = first, last do
    if lines[i] ~= nil then
      table.insert(result, { index = i, offset = i - activeIndex, text = lines[i].text })
    end
  end
  return result
end

return M
