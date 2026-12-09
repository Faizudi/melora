local M = {}

-- Builds the row of transport buttons. Handlers are global functions in panel.luau.
function M.build(status)
  local playGlyph = "player-play"
  local playTooltip = "Play"
  if status == "Playing" then
    playGlyph = "player-pause"
    playTooltip = "Pause"
  end

  return ui.row({ gap = 12, align = "center", justify = "center" }, {
    ui.button({
      key = "prev",
      glyph = "player-skip-back",
      glyphSize = 20,
      variant = "ghost",
      controlSize = "lg",
      tooltip = "Previous",
      onClick = "onPrevious",
    }),
    ui.button({
      key = "toggle",
      glyph = playGlyph,
      glyphSize = 24,
      variant = "primary",
      controlSize = "lg",
      tooltip = playTooltip,
      onClick = "onToggle",
    }),
    ui.button({
      key = "next",
      glyph = "player-skip-forward",
      glyphSize = 20,
      variant = "ghost",
      controlSize = "lg",
      tooltip = "Next",
      onClick = "onNext",
    }),
  })
end

return M
