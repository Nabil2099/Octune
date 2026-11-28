import unittest
from unittest.mock import patch

from fastapi.testclient import TestClient

from models.schemas import HealthComponent, HealthResponse
from main import app


class HealthSchemaTests(unittest.TestCase):
    def test_health_response_has_stable_fields(self):
        response = HealthResponse(
            status="ok",
            version="1.0.0",
            upstream=HealthComponent(status="ok", detail="search"),
            streaming=HealthComponent(status="ok", detail="streaming"),
            discovery=HealthComponent(status="ok", detail="model"),
            latency_ms=12,
        )

        data = response.model_dump()

        self.assertEqual(data["status"], "ok")
        self.assertIn("upstream", data)
        self.assertIn("streaming", data)
        self.assertIn("discovery", data)
        self.assertEqual(data["latency_ms"], 12)

    def test_health_endpoint_is_registered(self):
        client = TestClient(app)

        with patch("main.search_songs", side_effect=AssertionError):
            response = client.get("/health")

        self.assertEqual(response.status_code, 200)
        self.assertEqual(response.json(), {"status": "ok"})

    def test_detailed_health_endpoint_has_diagnostics(self):
        client = TestClient(app)
        with patch("main.search_songs", return_value=[]):
            response = client.get("/health/details")

        self.assertEqual(response.status_code, 200)
        body = response.json()
        self.assertEqual(body["status"], "ok")
        self.assertIn("upstream", body)
        self.assertIn("streaming", body)
        self.assertIn("discovery", body)


if __name__ == "__main__":
    unittest.main()
