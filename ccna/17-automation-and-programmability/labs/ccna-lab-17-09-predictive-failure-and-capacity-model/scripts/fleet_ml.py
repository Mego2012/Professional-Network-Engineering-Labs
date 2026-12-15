"""Lab 17-09 - a supervised predictive model in plain Python.

Data: 20 WAN links x 30 days of daily features (synthetic, seeded). Five links degrade
(optical receive power falls, CRC errors grow) and fail; the label says "this link fails
within the next 2 days". Distractors: busy-but-healthy links and one link with constant
background CRC errors that never fails.

Model: logistic regression trained with gradient descent on standardised features.
Evaluation: time-based split (train days 1-20, test days 21-30), confusion matrix,
precision/recall per threshold, and a rule-based baseline for comparison.
Capacity: least-squares trend of daily 95th-percentile utilisation -> days until 80 %.
"""
from __future__ import annotations

import csv
import math
import random
from pathlib import Path

FEATURES = ["p95_util", "crc_per_hour", "crc_trend_3d", "rx_dbm", "rx_drop_3d", "temp_c"]
DEGRADING = {"LINK-03": 18, "LINK-12": 14, "LINK-16": 20, "LINK-07": 26, "LINK-18": 29}   # link -> failure day
NOISY = "LINK-09"
LABEL_HORIZON = 2


def generate(links: int = 20, days: int = 30, seed: int = 1709) -> list[dict]:
    rng = random.Random(seed)  # noqa: S311 - reproducible synthetic data, not cryptography
    rows = []
    for i in range(1, links + 1):
        link = f"LINK-{i:02d}"
        base_util = rng.uniform(20, 55)
        growth = rng.uniform(0.2, 1.1)                 # percentage points per day
        rx0 = rng.uniform(-6.0, -3.0)
        fail_day = DEGRADING.get(link)
        onset = fail_day - 8 if fail_day else None
        history: list[dict] = []
        for day in range(1, days + 1):
            if fail_day and day > fail_day:
                break                                   # link replaced after failure; no more rows
            deg = max(0, day - onset) if onset else 0
            rx = rx0 - 0.35 * deg + rng.gauss(0, 0.15)
            crc = (40 if link == NOISY else 2) + 6 * deg ** 2 + abs(rng.gauss(0, 3))
            util = min(99.0, base_util + growth * day + rng.gauss(0, 2.5))
            temp = rng.gauss(42, 2) + 0.4 * deg
            row = {"link": link, "day": day, "p95_util": round(util, 2), "crc_per_hour": round(crc, 1),
                   "rx_dbm": round(rx, 2), "temp_c": round(temp, 1)}
            past = history[-3] if len(history) >= 3 else (history[0] if history else row)
            row["crc_trend_3d"] = round(row["crc_per_hour"] - past["crc_per_hour"], 1)
            row["rx_drop_3d"] = round(past["rx_dbm"] - row["rx_dbm"], 2)
            row["label"] = int(bool(fail_day) and 0 <= fail_day - day <= LABEL_HORIZON)
            history.append(row)
            rows.append(row)
    return rows


def write_csv(rows: list[dict], path: str | Path) -> None:
    with open(path, "w", encoding="utf-8", newline="") as fh:
        w = csv.DictWriter(fh, fieldnames=["link", "day", *FEATURES, "label"])
        w.writeheader()
        w.writerows(rows)


def read_csv(path: str | Path) -> list[dict]:
    with open(path, encoding="utf-8", newline="") as fh:
        return [{"link": r["link"], "day": int(r["day"]), "label": int(r["label"]),
                 **{f: float(r[f]) for f in FEATURES}} for r in csv.DictReader(fh)]


def time_split(rows: list[dict], last_train_day: int = 20) -> tuple[list[dict], list[dict]]:
    return [r for r in rows if r["day"] <= last_train_day], [r for r in rows if r["day"] > last_train_day]


def fit_scaler(rows: list[dict], features: list[str]) -> dict:
    scaler = {}
    for f in features:
        vals = [r[f] for r in rows]
        mean = sum(vals) / len(vals)
        std = math.sqrt(sum((v - mean) ** 2 for v in vals) / len(vals)) or 1.0
        scaler[f] = (mean, std)
    return scaler


def _vector(row: dict, scaler: dict) -> list[float]:
    return [(row[f] - m) / s for f, (m, s) in scaler.items()]


def _sigmoid(z: float) -> float:
    return 1 / (1 + math.exp(-max(-30.0, min(30.0, z))))


def train_logreg(rows: list[dict], features: list[str] | None = None, epochs: int = 400, lr: float = 0.3,
                 l2: float = 0.01, positive_weight: float | None = None) -> dict:
    """Batch gradient descent; positive_weight compensates for rare failures (class imbalance)."""
    features = features or FEATURES
    scaler = fit_scaler(rows, features)
    xs = [_vector(r, scaler) for r in rows]
    ys = [r["label"] for r in rows]
    pos = sum(ys)
    pw = positive_weight if positive_weight is not None else (len(ys) - pos) / max(pos, 1)
    w, b = [0.0] * len(features), 0.0
    for _ in range(epochs):
        gw, gb = [0.0] * len(features), 0.0
        for x, y in zip(xs, ys, strict=True):
            err = (_sigmoid(sum(wi * xi for wi, xi in zip(w, x, strict=True)) + b) - y) * (pw if y else 1.0)
            gw = [g + err * xi for g, xi in zip(gw, x, strict=True)]
            gb += err
        n = len(xs)
        w = [wi - lr * (g / n + l2 * wi) for wi, g in zip(w, gw, strict=True)]
        b -= lr * gb / n
    return {"features": features, "scaler": scaler, "weights": dict(zip(features, w, strict=True)), "bias": b}


def predict_proba(model: dict, row: dict) -> float:
    x = _vector(row, model["scaler"])
    return _sigmoid(sum(model["weights"][f] * xi for f, xi in zip(model["features"], x, strict=True)) + model["bias"])


def confusion(labels: list[int], predicted: list[int]) -> dict:
    tp = sum(1 for y, p in zip(labels, predicted, strict=True) if y and p)
    fp = sum(1 for y, p in zip(labels, predicted, strict=True) if not y and p)
    fn = sum(1 for y, p in zip(labels, predicted, strict=True) if y and not p)
    tn = len(labels) - tp - fp - fn
    precision = tp / (tp + fp) if tp + fp else 0.0
    recall = tp / (tp + fn) if tp + fn else 0.0
    return {"tp": tp, "fp": fp, "fn": fn, "tn": tn, "precision": round(precision, 3), "recall": round(recall, 3)}


def evaluate_model(model: dict, rows: list[dict], threshold: float = 0.5) -> dict:
    return confusion([r["label"] for r in rows], [int(predict_proba(model, r) >= threshold) for r in rows])


def rule_baseline(rows: list[dict], crc_limit: float = 30.0) -> dict:
    """What a typical NMS alarm does: CRC errors per hour above a fixed limit."""
    return confusion([r["label"] for r in rows], [int(r["crc_per_hour"] > crc_limit) for r in rows])


def linear_fit(xs: list[float], ys: list[float]) -> tuple[float, float]:
    """Least squares y = slope * x + intercept."""
    n = len(xs)
    mx, my = sum(xs) / n, sum(ys) / n
    sxx = sum((x - mx) ** 2 for x in xs)
    slope = sum((x - mx) * (y - my) for x, y in zip(xs, ys, strict=True)) / sxx
    return slope, my - slope * mx


def forecast(rows: list[dict], link: str, limit: float = 80.0, fit_days: int = 23) -> dict:
    """Fit the utilisation trend on the first fit_days, test on the rest, predict the day the limit is reached."""
    data = sorted((r["day"], r["p95_util"]) for r in rows if r["link"] == link)
    train = [d for d in data if d[0] <= fit_days]
    test = [d for d in data if d[0] > fit_days]
    slope, intercept = linear_fit([d for d, _ in train], [u for _, u in train])
    mae = sum(abs(slope * d + intercept - u) for d, u in test) / len(test) if test else None
    reach = (limit - intercept) / slope if slope > 0 else None
    return {"link": link, "slope_per_day": round(slope, 3), "mae_test": None if mae is None else round(mae, 2),
            "day_reaches_limit": None if reach is None else round(reach, 1)}
