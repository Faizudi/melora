local t = require("./helper")
local sync = require("../melora/lib/sync")

local lines = {
  { t = 1000, text = "a" },
  { t = 2000, text = "b" },
  { t = 3000, text = "c" },
}

-- indexAt
t.eq(sync.indexAt(lines, 0), 0, "index: before first line")
t.eq(sync.indexAt(lines, 999), 0, "index: just before first line")
t.eq(sync.indexAt(lines, 1000), 1, "index: exactly at first line")
t.eq(sync.indexAt(lines, 1999), 1, "index: just before second line")
t.eq(sync.indexAt(lines, 2000), 2, "index: exactly at second line")
t.eq(sync.indexAt(lines, 99999), 3, "index: after last line")
t.eq(sync.indexAt({}, 500), 0, "index: no lines")

-- duplicate timestamps pick the last of the group
t.eq(sync.indexAt({ { t = 1000 }, { t = 1000 }, { t = 2000 } }, 1000), 2, "index: duplicate timestamps")

-- progress
t.near(sync.progress(lines, 1, 1500, 5000), 0.5, "progress: middle of first line")
t.near(sync.progress(lines, 3, 3500, 5000), 0.25, "progress: last line uses track length")
t.near(sync.progress(lines, 3, 3500, 0), 0.125, "progress: last line, unknown length")
t.near(sync.progress(lines, 0, 500, 5000), 0, "progress: before first line")
t.near(sync.progress(lines, 1, 5000, 5000), 1, "progress: clamped to 1")

-- at() with a user offset
do
  local index, progress = sync.at(lines, 900, 200, 5000)
  t.eq(index, 1, "at: offset moves lyrics earlier")
  t.near(progress, 0.1, "at: progress with offset")
end

t.finish()
