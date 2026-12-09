local t = require("./helper")
local lrc = require("../melora/lib/lrc")

-- basic parsing
do
  local r = lrc.parse("[00:12.34]Hello\n[00:15.00]World")
  t.eq(r.synced, true, "basic: synced")
  t.eq(#r.lines, 2, "basic: line count")
  t.eq(r.lines[1].t, 12340, "basic: first timestamp")
  t.eq(r.lines[1].text, "Hello", "basic: first text")
  t.eq(r.lines[2].t, 15000, "basic: second timestamp")
end

-- fraction lengths
t.eq(lrc.parse("[01:02.345]x").lines[1].t, 62345, "fraction: 3 digits")
t.eq(lrc.parse("[00:01.5]x").lines[1].t, 1500, "fraction: 1 digit")
t.eq(lrc.parse("[00:01.05]x").lines[1].t, 1050, "fraction: 2 digits with leading zero")
t.eq(lrc.parse("[01:30]x").lines[1].t, 90000, "fraction: none")

-- several timestamps on one line, sorted output
do
  local r = lrc.parse("[00:10.00][00:20.00]Chorus\n[00:15.00]Verse")
  t.eq(#r.lines, 3, "multi: line count")
  t.eq(r.lines[1].t, 10000, "multi: first")
  t.eq(r.lines[2].text, "Verse", "multi: sorted middle")
  t.eq(r.lines[3].t, 20000, "multi: last")
  t.eq(r.lines[3].text, "Chorus", "multi: repeated text")
end

-- unsorted input
do
  local r = lrc.parse("[00:20.00]B\n[00:10.00]A")
  t.eq(r.lines[1].text, "A", "unsorted: sorted by time")
end

-- offset tag (positive = earlier)
t.eq(lrc.parse("[offset:500]\n[00:10.00]A").lines[1].t, 9500, "offset: positive")
t.eq(lrc.parse("[offset:-500]\n[00:10.00]A").lines[1].t, 10500, "offset: negative")
t.eq(lrc.parse("[offset:5000]\n[00:01.00]A").lines[1].t, 0, "offset: clamped to zero")

-- metadata tags
do
  local r = lrc.parse("[ar:Artist]\n[ti:Title]\n[length:03:30]")
  t.eq(r.meta.ar, "Artist", "meta: artist")
  t.eq(r.meta.ti, "Title", "meta: title")
  t.eq(r.meta.length, "03:30", "meta: length")
  t.eq(r.synced, false, "meta only: not synced")
  t.eq(#r.lines, 0, "meta only: no lines")
end

-- CRLF line endings
do
  local r = lrc.parse("[00:01.00]A\r\n[00:02.00]B\r\n")
  t.eq(#r.lines, 2, "crlf: line count")
  t.eq(r.lines[1].text, "A", "crlf: no carriage return left")
end

-- unsynced lyrics
do
  local r = lrc.parse("Line one\nLine two")
  t.eq(r.synced, false, "unsynced: flag")
  t.eq(#r.lines, 2, "unsynced: line count")
  t.eq(r.lines[1].t, nil, "unsynced: no timestamp")
  t.eq(r.lines[1].text, "Line one", "unsynced: text")
end

-- blank lyric line is kept (instrumental gap)
do
  local r = lrc.parse("[00:05.00]\n[00:06.00]x")
  t.eq(#r.lines, 2, "blank: line count")
  t.eq(r.lines[1].text, "", "blank: empty text kept")
end

-- enhanced LRC word tags are removed
t.eq(lrc.parse("[00:01.00]<00:01.00>Hel<00:01.50>lo").lines[1].text, "Hello", "word tags stripped")

-- byte order mark
t.eq(#lrc.parse("\239\187\191[00:01.00]A").lines, 1, "bom: handled")

-- empty and invalid input
t.eq(lrc.parse("").synced, false, "empty: not synced")
t.eq(#lrc.parse("").lines, 0, "empty: no lines")
t.eq(#lrc.parse(nil).lines, 0, "nil: no lines")

-- Japanese text
t.eq(lrc.parse("[00:01.00]こんにちは").lines[1].text, "こんにちは", "unicode: preserved")

-- stray plain line in a synced file is ignored
do
  local r = lrc.parse("[ar:A]\n[00:01.00]x\nplain header")
  t.eq(r.synced, true, "mixed: synced")
  t.eq(#r.lines, 1, "mixed: only timed lines")
end

t.finish()
