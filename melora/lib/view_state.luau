-- Normalizes and validates persisted panel view choices. Pure Luau.
local M = {}

M.DEFAULTS = {
  showOriginal = true,
  showRomaji = false,
  showTranslation = false,
  translationLang = nil,
}

local VALID_LANGS = { id = true, en = true }

local function asBool(value, fallback)
  if type(value) == "boolean" then
    return value
  end
  return fallback
end

function M.normalize(raw)
  if type(raw) ~= "table" then
    raw = {}
  end

  local lang = nil
  if type(raw.translationLang) == "string" and VALID_LANGS[raw.translationLang] then
    lang = raw.translationLang
  end

  return {
    showOriginal = asBool(raw.showOriginal, M.DEFAULTS.showOriginal),
    showRomaji = asBool(raw.showRomaji, M.DEFAULTS.showRomaji),
    showTranslation = asBool(raw.showTranslation, M.DEFAULTS.showTranslation),
    translationLang = lang,
  }
end

return M
