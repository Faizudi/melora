local t = require("./helper")
local window = require("../melora/lib/window")

local lines = {}
for i = 1, 10 do
  table.insert(lines, { t = i * 1000, text = "L" .. i })
end

do
  local w = window.slice(lines, 5, 2)
  t.eq(#w, 5, "middle: size")
  t.eq(w[1].index, 3, "middle: first index")
  t.eq(w[3].offset, 0, "middle: active has offset 0")
  t.eq(w[5].text, "L7", "middle: last text")
end

do
  local w = window.slice(lines, 1, 2)
  t.eq(#w, 4, "start: clipped")
  t.eq(w[1].index, 1, "start: first index")
end

do
  local w = window.slice(lines, 10, 2)
  t.eq(#w, 3, "end: clipped")
  t.eq(w[3].index, 10, "end: last index")
end

do
  local w = window.slice(lines, 0, 2)
  t.eq(#w, 3, "before first: upcoming lines")
  t.eq(w[1].offset, 1, "before first: nothing is active")
end

t.eq(#window.slice({}, 0, 2), 0, "no lines")

t.finish()
