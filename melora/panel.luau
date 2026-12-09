local function render()
  panel.render(ui.column({ gap = 8, padding = 16 }, {
    ui.label({ text = "Melora", fontSize = 18, fontWeight = "bold", color = "primary" }),
    ui.label({ text = "The player panel will be built on day 5.", fontSize = 12 }),
  }))
end

function onOpen()
  render()
end
