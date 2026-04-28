import unittest

from services.lyrics_service import normalize_text, parse_lrc


class LyricsServiceTests(unittest.TestCase):
    def test_parse_lrc_multiple_timestamps(self):
        lines = parse_lrc("[00:01.00][00:02.50]Hello\n[00:05.000]World")

        self.assertEqual([line.start_ms for line in lines], [1000, 2500, 5000])
        self.assertEqual(lines[0].text, "Hello")
        self.assertEqual(lines[0].end_ms, 2500)
        self.assertEqual(lines[1].end_ms, 5000)

    def test_parse_lrc_ignores_empty_and_malformed_lines(self):
        lines = parse_lrc("[00:01.00]\n[00:99.00]Bad\nnot timed\n[01:02.3]Good")

        self.assertEqual(len(lines), 1)
        self.assertEqual(lines[0].start_ms, 62300)
        self.assertEqual(lines[0].text, "Good")

    def test_normalize_text_removes_featuring_and_noise(self):
        text = normalize_text("Song Title (feat. Other Artist) [Official Video]!")

        self.assertEqual(text, "song title")


if __name__ == "__main__":
    unittest.main()
