local function render()
  panel.render(ui.column({ gap = 8, padding = 16 }, {
    ui.label({ text = "Melora", fontSize = 18, fontWeight = "bold", color = "primary" }),
    ui.label({ text = "Panel pemutar akan dibuat di Hari 5.", fontSize = 12 }),
  }))
end

function onOpen()
  render()
end
