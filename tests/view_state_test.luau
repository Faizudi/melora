local T = require("./helper")
local viewState = require("../melora/lib/view_state")

-- Defaults
local d = viewState.normalize(nil)
T.eq(d.showOriginal, true, "default showOriginal")
T.eq(d.showRomaji, false, "default showRomaji")
T.eq(d.showTranslation, false, "default showTranslation")
T.eq(d.translationLang, nil, "default translationLang")
T.eq(d.activeTab, "player", "default activeTab")

-- Valid choices
local v = viewState.normalize({
  showOriginal = false,
  showRomaji = true,
  showTranslation = true,
  translationLang = "en",
  activeTab = "lyrics",
})
T.eq(v.showOriginal, false, "custom showOriginal")
T.eq(v.showRomaji, true, "custom showRomaji")
T.eq(v.showTranslation, true, "custom showTranslation")
T.eq(v.translationLang, "en", "custom translationLang")
T.eq(v.activeTab, "lyrics", "custom activeTab")

-- Invalid types fall back safely
local bad = viewState.normalize({
  showOriginal = "nope",
  showRomaji = 1,
  showTranslation = {},
  translationLang = "fr",
  activeTab = "settings",
})
T.eq(bad.showOriginal, true, "invalid showOriginal falls back")
T.eq(bad.showRomaji, false, "invalid showRomaji falls back")
T.eq(bad.showTranslation, false, "invalid showTranslation falls back")
T.eq(bad.translationLang, nil, "invalid translationLang falls back to nil")
T.eq(bad.activeTab, "player", "invalid activeTab falls back to player")

T.finish()
