"""Run from backend/: pytest

None of these tests touch your database: they cover the rules and the request
guards that reject a call before any query is made.
"""
import asyncio
from datetime import time

import httpx

from app.core.security import create_access_token, hash_password, verify_password
from app.main import app
from app.services.booking_service import intervals_overlap
from app.services.readiness_engine import compute_readiness_report, score_run

RUBRIC = {"parking_score": 60, "priority_score": 60, "steering_control": 60, "traffic_compliance": 60}


def request(method: str, url: str, **kwargs) -> httpx.Response:
    async def call():
        transport = httpx.ASGITransport(app=app)
        async with httpx.AsyncClient(transport=transport, base_url="http://test") as client:
            return await client.request(method, url, **kwargs)

    return asyncio.run(call())


def test_overlap_allows_back_to_back():
    assert intervals_overlap(time(9), time(10), time(9, 30), time(11))
    assert not intervals_overlap(time(9), time(10), time(10), time(11))


def test_full_formula():
    report = compute_readiness_report(
        [{"score": 80, "violations_detail": []}], [RUBRIC],
        [{"overspeed_alerts_count": 0, "sudden_brakes_count": 0}], 8,
    )
    assert report["predicted_pass_probability"] == 70.0


def test_recency_weights():
    runs = [{"score": 100, "violations_detail": []}, {"score": 0, "violations_detail": []}]
    assert compute_readiness_report(runs, [], [], 0)["sim_component"] == round(140 / 2.6, 2)


def test_cold_start_and_recommender():
    runs = [{"score": 80, "violations_detail": [{"code": "OVERSPEED"}]}]
    report = compute_readiness_report(runs, [], [], 4)
    assert report["predicted_pass_probability"] == 65.0
    assert report["recommended_scenario_code"] == "aqaba_king_hussein_rush"


def test_gps_default_with_evaluations_but_no_logs():
    assert compute_readiness_report([], [RUBRIC], [], 0)["gps_component"] == 80.0


def test_server_scoring():
    assert score_run(["OVERSPEED", "MISSING_INDICATOR"]) == 85
    assert score_run(["WRONG_WAY"] * 10) == 0


def test_password_hashing():
    hashed = hash_password("Secret123")
    assert hashed != "Secret123" and hashed.startswith("$2b$12$")
    assert verify_password("Secret123", hashed)
    assert not verify_password("Secret124", hashed)
    assert not verify_password("Secret123", None)


def test_protected_routes_need_a_token():
    for path in ("/api/v1/sessions/my", "/api/v1/readiness/latest", "/api/v1/simulator/scenarios"):
        assert request("GET", path).status_code == 401


def test_forged_token_is_rejected():
    forged = create_access_token(1)[:-4] + "AAAA"
    response = request("GET", "/api/v1/sessions/my", headers={"Authorization": f"Bearer {forged}"})
    assert response.status_code == 401


def test_registration_validation():
    weak = {"full_name": "Test User", "email": "a@example.com", "password": "short",
            "role": "Trainee", "license_type": "Private"}
    assert request("POST", "/api/v1/auth/register", json=weak).status_code == 422
    admin = {**weak, "password": "Longenough1", "role": "Admin"}
    assert request("POST", "/api/v1/auth/register", json=admin).status_code == 422
