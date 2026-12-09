local window = require("../lib/window.luau")

local M = {}

local CONTEXT = 3
local WIDTH = 360
local MAIN_ALPHA = { 0.6, 0.4, 0.25 }
local SUB_ALPHA = { 0.45, 0.3, 0.2 }

local function alphaFor(list, distance)
  if distance >= 3 then
    return list[3]
  end
  return list[distance]
end

function M.message(glyph, title, subtitle)
  return ui.column({ gap = 12, padding = 24, align = "center", justify = "center", flexGrow = 1 }, {
    ui.glyph({ name = glyph, size = 48, color = "on_surface/0.4" }),
    ui.label({ text = title, fontSize = 16, fontWeight = "bold" }),
    ui.label({ text = subtitle, fontSize = 12, color = "on_surface/0.6" }),
  })
end

-- opts = { original = bool, romaji = array or nil, translation = array or nil, fontSize = number or nil }
-- romaji and translation are arrays with one string per lyric line.
local function entryView(entry, opts)
  local active = entry.offset == 0
  local distance = math.abs(entry.offset)
  local activeSize = opts.fontSize or 22
  local dimSize = math.max(12, math.floor(activeSize * 0.68))
  local subActiveSize = math.max(11, math.floor(activeSize * 0.64))
  local subDimSize = math.max(10, math.floor(activeSize * 0.55))

  local text = entry.text
  if text == "" then
    text = "♪"
  end

  local parts = {}
  if opts.original then
    table.insert(parts, text)
  end
  if opts.romaji ~= nil then
    local r = opts.romaji[entry.index]
    if r ~= nil and r ~= "" then
      table.insert(parts, r)
    end
  end
  if opts.translation ~= nil then
    local tr = opts.translation[entry.index]
    if tr ~= nil and tr ~= "" then
      table.insert(parts, tr)
    end
  end
  -- Nothing to show for this line in the chosen mode: fall back to the original.
  if #parts == 0 then
    table.insert(parts, text)
  end

  local labels = {}
  for i, content in ipairs(parts) do
    local props = {
      key = "line-" .. entry.index .. "-part-" .. i,
      text = content,
      maxWidth = WIDTH,
      textAlign = "center",
      maxLines = 2,
    }

    if i == 1 then
      if active then
        props.fontSize = activeSize
        props.fontWeight = "bold"
        props.color = "primary"
        props.maxLines = 3
      else
        props.fontSize = dimSize
        props.color = "on_surface/" .. tostring(alphaFor(MAIN_ALPHA, distance))
      end
    else
      if active then
        props.fontSize = subActiveSize
        props.color = "on_surface/0.85"
      else
        props.fontSize = subDimSize
        props.color = "on_surface/" .. tostring(alphaFor(SUB_ALPHA, distance))
      end
    end

    table.insert(labels, ui.label(props))
  end

  local state = "dim"
  if active then
    state = "active"
  end
  return ui.column({ key = "line-" .. entry.index .. "-" .. state, gap = 2, align = "center" }, labels)
end

-- Synced lyrics: a window of lines around the active one.
function M.synced(lines, activeIndex, opts)
  local context = CONTEXT
  if opts.romaji ~= nil or opts.translation ~= nil then
    context = 2 -- extra text per line: show fewer lines so everything fits
  end

  local rows = {}
  for _, entry in ipairs(window.slice(lines, activeIndex, context)) do
    table.insert(rows, entryView(entry, opts))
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
