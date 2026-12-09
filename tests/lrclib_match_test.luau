local t = require("./helper")
local match = require("../melora/lib/lrclib_match")

local function rec(duration, synced, plain, instrumental)
  return { duration = duration, syncedLyrics = synced, plainLyrics = plain, instrumental = instrumental or false }
end

-- empty
t.eq(match.pickBest({}, 200), nil, "empty list")

-- closest duration wins among synced records
do
  local a = rec(210, "[00:01.00]a", nil)
  local b = rec(201, "[00:01.00]b", nil)
  t.eq(match.pickBest({ a, b }, 200), b, "closest duration wins")
end

-- synced beats plain when both are within tolerance
do
  local plain = rec(200, nil, "text")
  local synced = rec(202, "[00:01.00]x", nil)
  t.eq(match.pickBest({ plain, synced }, 200), synced, "synced beats plain")
end

-- a synced record far off in duration is rejected
do
  local far = rec(260, "[00:01.00]x", nil)
  local near = rec(200, nil, "text")
  t.eq(match.pickBest({ far, near }, 200), near, "far duration rejected")
end

-- unknown duration (0) accepts the first synced record
do
  local a = rec(999, "[00:01.00]x", nil)
  t.eq(match.pickBest({ a }, 0), a, "unknown duration accepts anything")
end

-- instrumental only
do
  local inst = rec(200, nil, nil, true)
  t.eq(match.pickBest({ inst }, 200), inst, "instrumental accepted")
end

-- records without any lyrics are unusable
t.eq(match.pickBest({ { duration = 200 } }, 200), nil, "unusable record")

t.finish()
