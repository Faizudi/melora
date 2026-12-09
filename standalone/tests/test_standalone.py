"""Unit tests for Melora Standalone core logic."""

import unittest

from melora_standalone import align, cover_hq, format_util, kana, lrc, provider_lrclib, sync, titleclean, translate


class TestLrcAndSync(unittest.TestCase):
    def test_parse_synced_lrc_with_offset(self) -> None:
        raw = "[ti:Song]\n[offset:500]\n[00:01.00]Line one\n[00:03.50]Line two\n"
        res = lrc.parse(raw)
        self.assertTrue(res.synced)
        self.assertEqual(res.meta.get("ti"), "Song")
        self.assertEqual(len(res.lines), 2)
        self.assertEqual(res.lines[0].t, 500)
        self.assertEqual(res.lines[0].text, "Line one")
        self.assertEqual(res.lines[1].t, 3000)

    def test_parse_plain_lrc(self) -> None:
        res = lrc.parse("Hello\nWorld\n")
        self.assertFalse(res.synced)
        self.assertEqual([x.text for x in res.lines], ["Hello", "World"])

    def test_sync_at(self) -> None:
        lines = [lrc.LyricLine(t=1000, text="A"), lrc.LyricLine(t=3000, text="B")]
        idx, prog = sync.at(lines, 2000, user_offset_ms=0, length_ms=5000)
        self.assertEqual(idx, 0)
        self.assertAlmostEqual(prog, 0.5, places=2)
        idx_before, _ = sync.at(lines, 500)
        self.assertEqual(idx_before, -1)


class TestTitleCleanAndKana(unittest.TestCase):
    def test_clean_title_and_artist(self) -> None:
        self.assertEqual(titleclean.clean_title("Song (Official Video) [HD]"), "Song")
        self.assertEqual(titleclean.clean_title("Track - 2011 Remaster"), "Track")
        self.assertEqual(titleclean.clean_artist("YOASOBI - Topic"), "YOASOBI")

    def test_kana_to_romaji(self) -> None:
        self.assertTrue(kana.has_kana("あいう"))
        self.assertEqual(kana.to_romaji("しゃしん"), "shashin")
        self.assertEqual(kana.to_romaji("ラーメン"), "raamen")
        self.assertEqual(kana.to_romaji("きって"), "kitte")


class TestProvidersAndHelpers(unittest.TestCase):
    def test_lrclib_pick_best(self) -> None:
        records = [
            {"duration": 180, "plainLyrics": "plain"},
            {"duration": 181, "syncedLyrics": "[00:01.00]synced"},
        ]
        best = provider_lrclib.pick_best(records, 180)
        self.assertIsNotNone(best)
        self.assertIn("syncedLyrics", best)

    def test_translate_chunk_and_parse(self) -> None:
        lines = [lrc.LyricLine(t=0, text="Hello"), lrc.LyricLine(t=1000, text=""), lrc.LyricLine(t=2000, text="World")]
        chunks = translate.build_chunks(lines)
        self.assertEqual(len(chunks), 1)
        self.assertEqual(chunks[0][0], [0, 2])
        parsed = translate.parse_response([[["Halo\nDunia"]]], 2)
        self.assertEqual(parsed, ["Halo", "Dunia"])

    def test_align(self) -> None:
        orig = [lrc.LyricLine(t=1000, text="a"), lrc.LyricLine(t=5000, text="b")]
        comp = [lrc.LyricLine(t=1200, text="A"), lrc.LyricLine(t=9000, text="Z")]
        self.assertEqual(align.align(orig, comp), ["A", ""])

    def test_format_and_cover_upgrade(self) -> None:
        self.assertEqual(format_util.format_ms(65000), "1:05")
        self.assertEqual(format_util.clean_player_name("org.mpris.MediaPlayer2.spotify"), "spotify")
        self.assertEqual(
            cover_hq.upgrade_url("https://lh3.googleusercontent.com/abc=w120-h120-l90-rj"),
            "https://lh3.googleusercontent.com/abc=w600-h600-l90-rj",
        )


if __name__ == "__main__":
    unittest.main()
