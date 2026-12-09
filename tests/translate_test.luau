local T = require("./helper")
local translate = require("../melora/lib/translate")

-- buildChunks skips empty lines and splits on maxChars
local lines = {
  { text = "First line!!" },
  { text = "" },
  { text = "Second line" },
  { text = "Third line" },
}
local chunks = translate.buildChunks(lines, 23)
T.eq(#chunks, 2, "chunks split by maxChars")
T.eq(#chunks[1].indices, 1, "chunk 1 has 1 line")
T.eq(chunks[1].indices[1], 1, "chunk 1 index 1")
T.eq(#chunks[2].indices, 2, "chunk 2 has 2 lines")
T.eq(chunks[2].indices[1], 3, "chunk 2 skips empty line 2")
T.eq(chunks[2].indices[2], 4, "chunk 2 second index is 4")

-- parseResponse joins segments and splits by newline
local parsed = translate.parseResponse({
  {
    { "Baris pertama\n", "First line" },
    { "Baris kedua", "Second line" },
  },
}, 2)
T.eq(#parsed, 2, "parsed 2 lines")
T.eq(parsed[1], "Baris pertama", "line 1 translated")
T.eq(parsed[2], "Baris kedua", "line 2 translated")

-- parseResponse handles invalid payload
T.eq(translate.parseResponse(nil, 2), nil, "nil response returns nil")
T.eq(translate.parseResponse({}, 2), nil, "empty table returns nil")

T.finish()
