-- Reads and writes persisted view choices to state.json in pluginDataDir().
local viewState = require("./view_state.luau")

local M = {}

local function statePath()
  local dir = noctalia.pluginDataDir()
  if dir == nil or dir == "" then
    return nil
  end
  noctalia.mkdirAll(dir)
  return dir .. "/state.json"
end

function M.load()
  local path = statePath()
  if path == nil or not noctalia.fileExists(path) then
    return viewState.normalize({})
  end

  local content = noctalia.readFile(path)
  if content == nil or content == "" then
    return viewState.normalize({})
  end

  local decoded = noctalia.json.decode(content)
  return viewState.normalize(decoded)
end

function M.save(choices)
  local path = statePath()
  if path == nil then
    return false
  end

  local normalized = viewState.normalize(choices)
  local encoded = noctalia.json.encode({
    showOriginal = normalized.showOriginal,
    showRomaji = normalized.showRomaji,
    showTranslation = normalized.showTranslation,
    translationLang = normalized.translationLang,
    activeTab = normalized.activeTab,
  })
  return noctalia.writeFile(path, encoded)
end

return M
