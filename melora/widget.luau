noctalia.setUpdateInterval(1000)

function update()
  barWidget.setGlyph("music")
  barWidget.setText("Melora")
end

function onClick()
  noctalia.togglePanel("faizudi/melora:player")
end
