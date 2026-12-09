local player = require("./lib/player.luau")
local cover = require("./lib/cover_hq.luau")
local lyrics = require("./lib/lyrics.luau")
local companion = require("./lib/companion.luau")
local translate = require("./lib/translate.luau")
local config = require("./lib/config.luau")

noctalia.setUpdateInterval(250)

-- Wait until the track has been stable for a moment before querying lyrics,
-- so skipping through many tracks does not fire a request for each one.
local LYRICS_DEBOUNCE_MS = 400

local cfg = config.load(noctalia.getConfig)
local lastSig = nil
local lastStatus = nil
local lastPosMs = nil
local pending = nil -- { track, sig, since } waiting for the debounce

function onConfigChanged()
  local prevSource = cfg.lyricSource
  cfg = config.load(noctalia.getConfig)
  noctalia.state.set("melora.config", cfg)
  if cfg.lyricSource ~= prevSource then
    -- Force a fresh lyrics lookup on the next tick when the source order changes.
    lastSig = nil
  end
end

local function startLyrics(track, sig)
  lyrics.load(track, function()
    return sig ~= lastSig
  end, function(res)
    if res.status == "found" then
      local l = res.lyrics

      local extras = { translations = {}, romajiCount = 0 }
      if l.synced and not l.instrumental then
        extras = companion.load(track, l.lines)
        noctalia.log(companion.describe(track, extras))
        noctalia.log(companion.pathHint(track))
      end

      local statePayload = {
        sig = sig,
        status = "found",
        source = l.source,
        synced = l.synced,
        instrumental = l.instrumental,
        lines = l.lines,
        romaji = extras.romaji,
        romajiSource = extras.romajiSource,
        translations = extras.translations,
      }
      noctalia.state.set("melora.lyrics", statePayload)

      local kind = "plain"
      if l.synced then
        kind = "synced"
      end
      noctalia.log("melora: lyrics <- " .. l.source .. " (" .. kind .. ", " .. #l.lines .. " lines)")

      if not l.instrumental and #l.lines > 0 then
        local primaryLang = cfg.preferredLang or "id"
        local secondaryLang = "en"
        if primaryLang == "en" then
          secondaryLang = "id"
        end

        local function fetchLang(lang, nextFn)
          if statePayload.translations[lang] ~= nil then
            if nextFn ~= nil then
              nextFn()
            end
            return
          end
          translate.fetch(sig, l.lines, lang, function()
            return sig ~= lastSig
          end, function(mapped)
            if sig ~= lastSig then
              return
            end
            if mapped ~= nil then
              statePayload.translations[lang] = mapped
              noctalia.state.set("melora.lyrics", statePayload)
              noctalia.log("melora: translated lyrics (" .. lang .. ")")
            end
            if nextFn ~= nil then
              nextFn()
            end
          end)
        end

        fetchLang(primaryLang, function()
          fetchLang(secondaryLang, nil)
        end)
      end
    else
      noctalia.state.set("melora.lyrics", { sig = sig, status = res.status })
      noctalia.log("melora: lyrics " .. res.status .. " for " .. track.title)
    end
  end, cfg.lyricSource)
end

function update()
  local raw = noctalia.mediaPlayer()
  local track = player.normalize(raw)

  -- No active player
  if track == nil then
    if lastSig ~= "none" then
      lastSig = "none"
      lastStatus = nil
      lastPosMs = nil
      pending = nil
      noctalia.state.set("melora.track", { active = false })
      noctalia.state.set("melora.status", "Stopped")
      noctalia.state.set("melora.cover", { sig = "none", path = "" })
      noctalia.state.set("melora.lyrics", { sig = "none", status = "none" })
      noctalia.state.set("melora.position", 0)
      noctalia.log("melora: no active player")
    end
    return
  end

  -- Track or player changed
  local sig = player.signature(track)
  if sig ~= lastSig then
    lastSig = sig
    noctalia.state.set("melora.track", track)
    noctalia.state.set("melora.cover", { sig = sig, path = "" })
    noctalia.state.set("melora.lyrics", { sig = sig, status = "loading" })
    pending = { track = track, sig = sig, since = noctalia.nowMs() }
    noctalia.log("melora: track -> " .. track.artist .. " - " .. track.title)

    cover.resolve(track, function(path)
      -- Ignore the result if the track changed again in the meantime.
      if sig ~= lastSig then
        return
      end
      noctalia.state.set("melora.cover", { sig = sig, path = path or "" })
      noctalia.log("melora: cover -> " .. tostring(path))
    end)
  end

  -- Start the lyrics lookup once the track has been stable long enough.
  if pending ~= nil and pending.sig == lastSig and noctalia.nowMs() - pending.since >= LYRICS_DEBOUNCE_MS then
    local p = pending
    pending = nil
    startLyrics(p.track, p.sig)
  end

  -- Status changed
  if raw.status ~= lastStatus then
    lastStatus = raw.status
    noctalia.state.set("melora.status", raw.status)
    noctalia.log("melora: status -> " .. tostring(raw.status))
  end

  -- Position changed (drives live panel updates via state.watch)
  local posMs = math.floor(raw.positionMs or 0)
  if posMs ~= lastPosMs then
    lastPosMs = posMs
    noctalia.state.set("melora.position", posMs)
  end
end
