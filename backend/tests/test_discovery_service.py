import unittest

from models.schemas import DiscoveryItem, RecommendationSong
from services.recommendation_service import _discovery_sections, _diversify_discovery


def song(song_id: str, artist: str) -> RecommendationSong:
    return RecommendationSong(
        id=song_id,
        title=f"Song {song_id}",
        artist=artist,
        album="YouTube",
        source="youtube",
        youtube_id=song_id,
    )


class DiscoveryServiceTests(unittest.TestCase):
    def test_diversify_penalizes_repeated_artists(self):
        items = [
            DiscoveryItem(song=song("a", "One"), score=0.90, reason="x", badges=[]),
            DiscoveryItem(song=song("b", "One"), score=0.89, reason="x", badges=[]),
            DiscoveryItem(song=song("c", "Two"), score=0.86, reason="x", badges=[]),
        ]

        diversified = _diversify_discovery(items, limit=3)

        self.assertEqual(diversified[0].song.id, "a")
        self.assertEqual(diversified[1].song.id, "c")

    def test_discovery_sections_include_mode_and_badge_sections(self):
        items = [
            DiscoveryItem(
                song=song("a", "One"),
                score=0.9,
                reason="x",
                badges=["fresh", "same vibe"],
            )
        ]

        sections = _discovery_sections(items, "mixtape", limit=12)

        self.assertEqual(sections[0].id, "mixtape")
        self.assertTrue(any(section.id == "fresh_finds" for section in sections))
        self.assertTrue(any(section.id == "same_vibe" for section in sections))


if __name__ == "__main__":
    unittest.main()
