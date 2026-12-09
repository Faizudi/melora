"""Kana -> romaji (modified Hepburn). Kanji and other characters pass through."""

BASE = {
    "あ": "a", "い": "i", "う": "u", "え": "e", "お": "o",
    "か": "ka", "き": "ki", "く": "ku", "け": "ke", "こ": "ko",
    "さ": "sa", "し": "shi", "す": "su", "せ": "se", "そ": "so",
    "た": "ta", "ち": "chi", "つ": "tsu", "て": "te", "と": "to",
    "な": "na", "に": "ni", "ぬ": "nu", "ね": "ne", "の": "no",
    "は": "ha", "ひ": "hi", "ふ": "fu", "へ": "he", "ほ": "ho",
    "ま": "ma", "み": "mi", "む": "mu", "め": "me", "も": "mo",
    "や": "ya", "ゆ": "yu", "よ": "yo",
    "ら": "ra", "り": "ri", "る": "ru", "れ": "re", "ろ": "ro",
    "わ": "wa", "を": "o", "ん": "n",
    "が": "ga", "ぎ": "gi", "ぐ": "gu", "げ": "ge", "ご": "go",
    "ざ": "za", "じ": "ji", "ず": "zu", "ぜ": "ze", "ぞ": "zo",
    "だ": "da", "ぢ": "ji", "づ": "zu", "で": "de", "ど": "do",
    "ば": "ba", "び": "bi", "ぶ": "bu", "べ": "be", "ぼ": "bo",
    "ぱ": "pa", "ぴ": "pi", "ぷ": "pu", "ぺ": "pe", "ぽ": "po",
    "ゔ": "vu",
    "ぁ": "a", "ぃ": "i", "ぅ": "u", "ぇ": "e", "ぉ": "o",
}

SMALL_Y = {"ゃ": "a", "ゅ": "u", "ょ": "o"}
SMALL_V = {"ぁ": "a", "ぃ": "i", "ぅ": "u", "ぇ": "e", "ぉ": "o"}
VOWELS = {"a", "i", "u", "e", "o"}


def _to_hiragana(ch: str) -> str:
    cp = ord(ch)
    if 0x30A1 <= cp <= 0x30F6:
        return chr(cp - 0x60)
    return ch


def has_kana(text: str | None) -> bool:
    if not isinstance(text, str):
        return False
    return any(0x3040 <= ord(ch) <= 0x30FF for ch in text)


def has_kanji(text: str | None) -> bool:
    if not isinstance(text, str):
        return False
    return any(0x4E00 <= ord(ch) <= 0x9FFF for ch in text)


def to_romaji(text: str | None) -> str:
    if not isinstance(text, str) or not text:
        return ""

    out: list[str] = []
    double_next = False
    last_vowel: str | None = None
    last_is_kana = False

    for raw_ch in text:
        ch = _to_hiragana(raw_ch)
        roman = BASE.get(ch)

        if ch == "っ":
            double_next = True
        elif ch == "ー":
            if last_vowel is not None:
                out.append(last_vowel)
            last_is_kana = False
        elif last_is_kana and (ch in SMALL_Y or ch in SMALL_V):
            prev = out[-1]
            stem = prev[:-1]
            if ch in SMALL_Y:
                vowel = SMALL_Y[ch]
                if prev.endswith(("shi", "chi", "ji")):
                    combined = stem + vowel
                else:
                    combined = stem + "y" + vowel
                last_vowel = vowel
            else:
                vowel = SMALL_V[ch]
                if not stem:
                    combined = ("w" + vowel) if prev == "u" else (prev + vowel)
                else:
                    combined = stem + vowel
                last_vowel = vowel
            out[-1] = combined
        elif roman is not None:
            if double_next:
                if roman.startswith("ch"):
                    roman = "t" + roman
                elif roman[0] not in VOWELS and roman != "n":
                    roman = roman[0] + roman
            double_next = False
            out.append(roman)
            last_is_kana = ch != "ん"
            last_vowel = roman[-1] if roman[-1] in VOWELS else None
        else:
            out.append(raw_ch)
            double_next = False
            last_vowel = None
            last_is_kana = False

    return "".join(out)
