"""Lab 17-08 - predictive ML in its simplest useful form: a learned per-hour baseline.

Synthetic telemetry: 5-minute samples of one WAN interface (utilisation %, input errors)
with a daily traffic pattern. Days 1-5 are normal (training); days 6-7 contain labelled
incidents (test). The model learns mean and standard deviation of utilisation for each
hour of the day, then flags samples whose z-score is above k, or whose error count
exceeds what was ever seen in training. Plain Python - no ML library required.
"""
from __future__ import annotations

import csv
import math
import random
import statistics
from pathlib import Path

SAMPLES_PER_DAY = 288          # one sample every 5 minutes
FIELDS = ["day", "minute", "hour", "util_pct", "in_errors", "label"]


def _normal_util(hour: float, rng: random.Random) -> float:
    # office traffic: low at night, peak around 14:00
    base = 12 + 48 * max(0.0, math.sin(math.pi * (hour - 6) / 16)) if 6 <= hour <= 22 else 12
    return max(0.0, min(100.0, base + rng.gauss(0, 3)))


def generate(days: int = 7, seed: int = 1708) -> list[dict]:
    """Days 1-5 normal; day 6 and 7 carry four labelled incidents."""
    rng = random.Random(seed)  # noqa: S311 - reproducible synthetic data, not cryptography
    incidents = {
        (6, 10 * 60): ("util", 98.0, 40),     # backup job started in business hours (40 min)
        (6, 2 * 60): ("util", 75.0, 30),      # traffic at 02:00 that is normally idle
        (7, 15 * 60): ("drop", 0.5, 25),      # link down / traffic black-holed at peak time
        (7, 9 * 60): ("errors", 400, 20),     # CRC errors from a bad optic
    }
    rows = []
    for day in range(1, days + 1):
        for i in range(SAMPLES_PER_DAY):
            minute = i * 5
            hour = minute / 60
            util, errors, label = _normal_util(hour, rng), rng.choice([0, 0, 0, 0, 1, 2]), 0
            for (iday, start), (kind, value, length) in incidents.items():
                if day == iday and start <= minute < start + length:
                    label = 1
                    if kind == "util":
                        util = value + rng.gauss(0, 1.5)
                    elif kind == "drop":
                        util = value
                    else:
                        errors = int(value + rng.gauss(0, 30))
            rows.append({"day": day, "minute": minute, "hour": int(hour), "util_pct": round(util, 2),
                         "in_errors": errors, "label": label})
    return rows


def write_csv(rows: list[dict], path: str | Path) -> None:
    with open(path, "w", encoding="utf-8", newline="") as fh:
        writer = csv.DictWriter(fh, fieldnames=FIELDS)
        writer.writeheader()
        writer.writerows(rows)


def read_csv(path: str | Path) -> list[dict]:
    with open(path, encoding="utf-8", newline="") as fh:
        return [{"day": int(r["day"]), "minute": int(r["minute"]), "hour": int(r["hour"]),
                 "util_pct": float(r["util_pct"]), "in_errors": int(r["in_errors"]),
                 "label": int(r.get("label") or 0)} for r in csv.DictReader(fh)]


def train(rows: list[dict]) -> dict:
    """Learn the baseline: per-hour mean/stdev of utilisation and the maximum error count."""
    by_hour: dict[int, list[float]] = {}
    for r in rows:
        by_hour.setdefault(r["hour"], []).append(r["util_pct"])
    return {
        "hours": {h: {"mean": statistics.fmean(v), "std": max(statistics.pstdev(v), 1.0)} for h, v in by_hour.items()},
        "max_errors": max(r["in_errors"] for r in rows),
    }


def score(row: dict, model: dict) -> float:
    h = model["hours"][row["hour"]]
    return (row["util_pct"] - h["mean"]) / h["std"]


def detect(rows: list[dict], model: dict, k: float = 3.0, error_margin: int = 10) -> list[dict]:
    out = []
    for r in rows:
        z = score(r, model)
        reasons = []
        if abs(z) > k:
            reasons.append(f"utilisation z={z:+.1f}")
        if r["in_errors"] > model["max_errors"] + error_margin:
            reasons.append(f"errors {r['in_errors']} > learned max {model['max_errors']}")
        out.append({**r, "z": round(z, 2), "predicted": int(bool(reasons)), "reasons": reasons})
    return out


def evaluate(results: list[dict]) -> dict:
    tp = sum(1 for r in results if r["predicted"] and r["label"])
    fp = sum(1 for r in results if r["predicted"] and not r["label"])
    fn = sum(1 for r in results if not r["predicted"] and r["label"])
    tn = len(results) - tp - fp - fn
    precision = tp / (tp + fp) if tp + fp else 0.0
    recall = tp / (tp + fn) if tp + fn else 0.0
    f1 = 2 * precision * recall / (precision + recall) if precision + recall else 0.0
    return {"tp": tp, "fp": fp, "fn": fn, "tn": tn,
            "precision": round(precision, 3), "recall": round(recall, 3), "f1": round(f1, 3)}


def static_threshold(rows: list[dict], limit: float = 80.0) -> list[dict]:
    """The traditional NMS rule for comparison: alarm when utilisation > limit %."""
    return [{**r, "predicted": int(r["util_pct"] > limit)} for r in rows]
