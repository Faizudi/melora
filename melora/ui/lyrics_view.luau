local window = require("../lib/window.luau")

local M = {}

local CONTEXT = 3
local WIDTH = 360

function M.message(glyph, title, subtitle)
  return ui.column({ gap = 12, padding = 24, align = "center", justify = "center", flexGrow = 1 }, {
    ui.glyph({ name = glyph, size = 48, color = "on_surface/0.4" }),
    ui.label({ text = title, fontSize = 16, fontWeight = "bold" }),
    ui.label({ text = subtitle, fontSize = 12, color = "on_surface/0.6" }),
  })
end

local function lineLabel(entry)
  local text = entry.text
  if text == "" then
    text = "♪"
  end

  if entry.offset == 0 then
    return ui.label({
      key = "line-" .. entry.index,
      text = text,
      fontSize = 22,
      fontWeight = "bold",
      color = "primary",
      maxLines = 3,
      maxWidth = WIDTH,
      textAlign = "center",
    })
  end

  local distance = math.abs(entry.offset)
  local alpha = 0.6
  if distance == 2 then
    alpha = 0.4
  elseif distance >= 3 then
    alpha = 0.25
  end

  return ui.label({
    key = "line-" .. entry.index,
    text = text,
    fontSize = 15,
    color = "on_surface/" .. tostring(alpha),
    maxLines = 2,
    maxWidth = WIDTH,
    textAlign = "center",
  })
end

-- Synced lyrics: a window of lines around the active one.
function M.synced(lines, activeIndex)
  local rows = {}
  for _, entry in ipairs(window.slice(lines, activeIndex, CONTEXT)) do
    table.insert(rows, lineLabel(entry))
  end
  return ui.column({ gap = 14, padding = 20, align = "center", justify = "center", flexGrow = 1 }, rows)
end

-- Unsynced lyrics: a plain scrollable list.
function M.plain(lines)
  local rows = {}
  for i, line in ipairs(lines) do
    table.insert(rows, ui.label({
      key = "plain-" .. i,
      text = line.text,
      fontSize = 14,
      maxWidth = WIDTH,
      textAlign = "center",
    }))
  end
  return ui.scroll({ flexGrow = 1, gap = 8, padding = 20 }, rows)
end

return M
