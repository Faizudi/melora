-- Kana -> romaji (modified Hepburn). Pure Luau.
-- Kanji and any other characters are passed through unchanged.
-- Long vowels from "ー" repeat the previous vowel (ラーメン -> raamen).
-- "は" is always "ha" and "へ" is always "he" (particles are not detected).
local M = {}

local BASE = {
  ["あ"] = "a", ["い"] = "i", ["う"] = "u", ["え"] = "e", ["お"] = "o",
  ["か"] = "ka", ["き"] = "ki", ["く"] = "ku", ["け"] = "ke", ["こ"] = "ko",
  ["さ"] = "sa", ["し"] = "shi", ["す"] = "su", ["せ"] = "se", ["そ"] = "so",
  ["た"] = "ta", ["ち"] = "chi", ["つ"] = "tsu", ["て"] = "te", ["と"] = "to",
  ["な"] = "na", ["に"] = "ni", ["ぬ"] = "nu", ["ね"] = "ne", ["の"] = "no",
  ["は"] = "ha", ["ひ"] = "hi", ["ふ"] = "fu", ["へ"] = "he", ["ほ"] = "ho",
  ["ま"] = "ma", ["み"] = "mi", ["む"] = "mu", ["め"] = "me", ["も"] = "mo",
  ["や"] = "ya", ["ゆ"] = "yu", ["よ"] = "yo",
  ["ら"] = "ra", ["り"] = "ri", ["る"] = "ru", ["れ"] = "re", ["ろ"] = "ro",
  ["わ"] = "wa", ["を"] = "o", ["ん"] = "n",
  ["が"] = "ga", ["ぎ"] = "gi", ["ぐ"] = "gu", ["げ"] = "ge", ["ご"] = "go",
  ["ざ"] = "za", ["じ"] = "ji", ["ず"] = "zu", ["ぜ"] = "ze", ["ぞ"] = "zo",
  ["だ"] = "da", ["ぢ"] = "ji", ["づ"] = "zu", ["で"] = "de", ["ど"] = "do",
  ["ば"] = "ba", ["び"] = "bi", ["ぶ"] = "bu", ["べ"] = "be", ["ぼ"] = "bo",
  ["ぱ"] = "pa", ["ぴ"] = "pi", ["ぷ"] = "pu", ["ぺ"] = "pe", ["ぽ"] = "po",
  ["ゔ"] = "vu",
  ["ぁ"] = "a", ["ぃ"] = "i", ["ぅ"] = "u", ["ぇ"] = "e", ["ぉ"] = "o",
}

local SMALL_Y = { ["ゃ"] = "a", ["ゅ"] = "u", ["ょ"] = "o" }
local SMALL_V = { ["ぁ"] = "a", ["ぃ"] = "i", ["ぅ"] = "u", ["ぇ"] = "e", ["ぉ"] = "o" }
local VOWELS = { a = true, i = true, u = true, e = true, o = true }

-- Katakana (U+30A1..U+30F6) -> the matching hiragana character.
local function toHiragana(cp)
  if cp >= 0x30A1 and cp <= 0x30F6 then
    return utf8.char(cp - 0x60)
  end
  return utf8.char(cp)
end

local function endsWith(s, suffix)
  return string.sub(s, -#suffix) == suffix
end

function M.hasKana(text)
  if type(text) ~= "string" or utf8.len(text) == nil then
    return false
  end
  for _, cp in utf8.codes(text) do
    if cp >= 0x3040 and cp <= 0x30FF then
      return true
    end
  end
  return false
end

function M.hasKanji(text)
  if type(text) ~= "string" or utf8.len(text) == nil then
    return false
  end
  for _, cp in utf8.codes(text) do
    if cp >= 0x4E00 and cp <= 0x9FFF then
      return true
    end
  end
  return false
end

function M.toRomaji(text)
  if type(text) ~= "string" or text == "" then
    return ""
  end
  if utf8.len(text) == nil then
    return text
  end

  local out = {}
  local doubleNext = false
  local lastVowel = nil
  local lastIsKana = false

  for _, cp in utf8.codes(text) do
    local ch = toHiragana(cp)
    local roman = BASE[ch]

    if ch == "っ" then
      doubleNext = true
    elseif ch == "ー" then
      if lastVowel ~= nil then
        table.insert(out, lastVowel)
      end
      lastIsKana = false
    elseif lastIsKana and (SMALL_Y[ch] ~= nil or SMALL_V[ch] ~= nil) then
      -- Combine with the previous kana: き + ゃ -> kya, し + ゃ -> sha, ふ + ぁ -> fa
      local prev = out[#out]
      local stem = string.sub(prev, 1, #prev - 1)
      local combined
      if SMALL_Y[ch] ~= nil then
        local vowel = SMALL_Y[ch]
        if endsWith(prev, "shi") or endsWith(prev, "chi") or endsWith(prev, "ji") then
          combined = stem .. vowel
        else
          combined = stem .. "y" .. vowel
        end
        lastVowel = vowel
      else
        local vowel = SMALL_V[ch]
        if stem == "" then
          if prev == "u" then
            combined = "w" .. vowel
          else
            combined = prev .. vowel
          end
        else
          combined = stem .. vowel
        end
        lastVowel = vowel
      end
      out[#out] = combined
    elseif roman ~= nil then
      if doubleNext then
        if string.sub(roman, 1, 2) == "ch" then
          roman = "t" .. roman
        elseif VOWELS[string.sub(roman, 1, 1)] == nil and roman ~= "n" then
          roman = string.sub(roman, 1, 1) .. roman
        end
      end
      doubleNext = false
      table.insert(out, roman)
      lastIsKana = (ch ~= "ん")
      local last = string.sub(roman, -1)
      if VOWELS[last] then
        lastVowel = last
      else
        lastVowel = nil
      end
    else
      table.insert(out, utf8.char(cp))
      doubleNext = false
      lastVowel = nil
      lastIsKana = false
    end
  end

  return table.concat(out)
end

return M
