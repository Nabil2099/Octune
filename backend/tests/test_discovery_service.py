import unittest

from models.schemas import DiscoveryFilters, DiscoveryItem, RecommendationFeedback, RecommendationSong
from services.recommendation_service import (
    _discovery_filters,
    _discovery_filters_cache_key,
    _discovery_sections,
    _diversify_discovery,
    _feedback_score,
    _filter_score,
)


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

    def test_diversify_respects_max_artist_repeats(self):
        items = [
            DiscoveryItem(song=song("a", "One"), score=0.90, reason="x", badges=[]),
            DiscoveryItem(song=song("b", "One"), score=0.89, reason="x", badges=[]),
            DiscoveryItem(song=song("c", "Two"), score=0.70, reason="x", badges=[]),
        ]

        diversified = _diversify_discovery(items, limit=3, max_artist_repeats=1)

        self.assertEqual([item.song.artist for item in diversified], ["One", "Two"])

    def test_filter_score_boosts_novel_second_hop(self):
        filters = _discovery_filters(DiscoveryFilters(novelty=0.9))

        first_hop = _filter_score(song("a", "One"), depth=1, filters=filters)
        second_hop = _filter_score(song("b", "Two"), depth=2, filters=filters)

        self.assertGreater(second_hop, first_hop)

    def test_skipped_track_feedback_suppresses_candidate(self):
        candidate = song("a", "One")
        feedback = {
            "a": RecommendationFeedback(
                youtube_id="a",
                title="Song a",
                artist="One",
                skipped_count=4,
            )
        }

        self.assertLess(_feedback_score(candidate, feedback), -0.4)

    def test_discovery_filter_cache_key_changes_with_filters(self):
        left = _discovery_filters_cache_key(DiscoveryFilters(novelty=0.2))
        right = _discovery_filters_cache_key(
            DiscoveryFilters(novelty=0.8, avoid_artists=["One"])
        )

        self.assertNotEqual(left, right)


if __name__ == "__main__":
    unittest.main()
