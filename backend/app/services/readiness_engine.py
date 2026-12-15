"""Multi-Modal Readiness Engine (specification chapter 9)."""
from collections import Counter

from sqlalchemy import func, select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.clock import local_now
from app.models.domain_models import (
    AiReadinessReport, GpsTelemetryLog, SimScenario, SimulatorSession,
    SkillEvaluation, Trainee, TrainingSession,
)

RECENCY_WEIGHTS = [1.4, 1.2, 1.0, 0.8, 0.6]
REQUIRED_SESSIONS = 20

# Section 7.1. Collisions are counted separately from rule violations.
PENALTIES = {
    "OFF_ROAD": 10, "NPC_COLLISION": 10, "OVERSPEED": 10, "YIELD_SPEED_EXCEEDED": 10,
    "YIELD_CUTOFF": 10, "ROUNDABOUT_DIRECTION": 15, "WRONG_WAY": 15, "MISSING_INDICATOR": 5,
}
COLLISION_CODES = {"OFF_ROAD", "NPC_COLLISION"}


def score_run(codes: list[str]) -> int:
    return max(0, 100 - sum(PENALTIES[code] for code in codes))


def compute_readiness_report(
    sim_runs: list[dict],
    evaluations: list[dict],
    gps_logs: list[dict],
    completed_sessions_count: int,
    required_sessions: int = REQUIRED_SESSIONS,
) -> dict:
    """sim_runs must be ordered newest first."""
    recent = sim_runs[:5]
    if recent:
        weights = RECENCY_WEIGHTS[: len(recent)]
        s_sim = sum(r["score"] * w for r, w in zip(recent, weights)) / sum(weights)
    else:
        s_sim = 0.0

    if evaluations:
        s_eval = sum(
            (e["parking_score"] + e["priority_score"] + e["steering_control"] + e["traffic_compliance"]) / 4.0
            for e in evaluations
        ) / len(evaluations)
    else:
        s_eval = 0.0

    if gps_logs:
        s_gps = sum(
            max(0.0, 100.0 - 5.0 * g["overspeed_alerts_count"] - 5.0 * g["sudden_brakes_count"])
            for g in gps_logs
        ) / len(gps_logs)
    else:
        s_gps = 100.0 if not evaluations else 80.0

    s_progress = min(100.0, completed_sessions_count / max(1, required_sessions) * 100.0)

    if not evaluations:
        readiness = 0.75 * s_sim + 0.25 * s_progress
    else:
        readiness = 0.35 * s_sim + 0.35 * s_eval + 0.15 * s_gps + 0.15 * s_progress

    counter = Counter(v["code"] for run in recent for v in run.get("violations_detail", []))
    if counter:
        top_issue, count = counter.most_common(1)[0]
        prescriptions = {
            "YIELD_SPEED_EXCEEDED": (
                f"Repeated yield speed violations at Ayla Roundabout ({count}x). Practice the Tunisian "
                "Hammamat & Ayla scenario focusing on braking below 20 km/h before the yield line.",
                "aqaba_hammamat_ayla",
            ),
            "OVERSPEED": (
                f"Frequent speed limit exceedances ({count}x). Practice King Hussein Street in peak "
                "traffic to master urban throttle modulation.",
                "aqaba_king_hussein_rush",
            ),
            "MISSING_INDICATOR": (
                f"Turn signals omitted during lane or roundabout transitions ({count}x). Practice the "
                "Aqaba Corniche corridor focusing on early signaling.",
                "aqaba_corniche_coastal",
            ),
        }
        text, code = prescriptions.get(top_issue, (
            "Solid overall control; continue practicing multi-roundabout navigation for exam consistency.",
            "aqaba_hammamat_ayla",
        ))
    elif recent:
        text = ("Excellent rule compliance in 3D simulations. Continue practical road lessons "
                "to reach 100% readiness.")
        code = "aqaba_corniche_coastal"
    else:
        text = "Complete your first 3D simulator run to receive a targeted recommendation."
        code = "aqaba_hammamat_ayla"

    return {
        "predicted_pass_probability": round(readiness, 2),
        "sim_component": round(s_sim, 2),
        "eval_component": round(s_eval, 2),
        "gps_component": round(s_gps, 2),
        "progress_component": round(s_progress, 2),
        "weakness_recommendation": text,
        "recommended_scenario_code": code,
    }


async def compute(db: AsyncSession, trainee_id: int) -> dict:
    """Read the trainee's data and return the report without storing it."""
    runs = (await db.execute(
        select(SimulatorSession.score, SimulatorSession.violations_detail)
        .where(SimulatorSession.trainee_id == trainee_id)
        .order_by(SimulatorSession.played_at.desc(), SimulatorSession.sim_id.desc())
        .limit(5)
    )).mappings().all()
    evaluations = (await db.execute(
        select(
            SkillEvaluation.parking_score, SkillEvaluation.priority_score,
            SkillEvaluation.steering_control, SkillEvaluation.traffic_compliance,
        )
        .join(TrainingSession, TrainingSession.session_id == SkillEvaluation.session_id)
        .where(TrainingSession.trainee_id == trainee_id)
    )).mappings().all()
    gps_logs = (await db.execute(
        select(GpsTelemetryLog.overspeed_alerts_count, GpsTelemetryLog.sudden_brakes_count)
        .join(TrainingSession, TrainingSession.session_id == GpsTelemetryLog.session_id)
        .where(TrainingSession.trainee_id == trainee_id)
    )).mappings().all()
    completed = await db.scalar(
        select(func.count(TrainingSession.session_id)).where(
            TrainingSession.trainee_id == trainee_id, TrainingSession.status == "Completed"
        )
    )
    report = compute_readiness_report(list(runs), list(evaluations), list(gps_logs), completed or 0)
    # The column is a foreign key, so drop a code that is not in the catalog.
    known = await db.scalar(
        select(SimScenario.code).where(SimScenario.code == report["recommended_scenario_code"])
    )
    report["recommended_scenario_code"] = known
    report["generated_at"] = local_now().astimezone()
    return report


async def save_report(db: AsyncSession, trainee_id: int) -> dict:
    """Recompute, append a history row and refresh the cached value. Caller commits."""
    await db.flush()
    report = await compute(db, trainee_id)
    db.add(AiReadinessReport(**{k: v for k, v in report.items() if k != "generated_at"},
                             trainee_id=trainee_id))
    trainee = await db.get(Trainee, trainee_id)
    trainee.current_readiness = report["predicted_pass_probability"]
    return report
