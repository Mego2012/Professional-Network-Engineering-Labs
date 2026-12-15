"""Offline tests for Lab 17-09 - run from the lab directory: python3 -m pytest -q tests"""
from __future__ import annotations

from fleet_ml import (
    evaluate_model,
    forecast,
    generate,
    linear_fit,
    predict_proba,
    rule_baseline,
    time_split,
    train_logreg,
)

ROWS = generate()
TRAIN, TEST = time_split(ROWS)
MODEL = train_logreg(TRAIN)


def test_dataset_shape():
    assert generate() == ROWS
    assert sum(r["label"] for r in TRAIN) == 9 and sum(r["label"] for r in TEST) == 6
    assert max(r["day"] for r in TRAIN) == 20 and min(r["day"] for r in TEST) == 21


def test_model_beats_rule_on_unseen_days():
    model = evaluate_model(MODEL, TEST, 0.5)
    rule = rule_baseline(TEST)
    assert model["recall"] == 1.0
    assert model["precision"] > rule["precision"]


def test_crc_features_dominate_and_wrong_features_fail():
    top = max(MODEL["weights"], key=lambda f: abs(MODEL["weights"][f]))
    assert top.startswith("crc")
    weak = train_logreg(TRAIN, ["p95_util", "temp_c"])
    assert evaluate_model(weak, TEST)["precision"] < 0.2


def test_noisy_link_is_not_flagged():
    assert all(predict_proba(MODEL, r) < 0.5 for r in TEST if r["link"] == "LINK-09")


def test_linear_fit_and_forecast():
    slope, intercept = linear_fit([1, 2, 3, 4], [12, 14, 16, 18])
    assert (round(slope, 6), round(intercept, 6)) == (2.0, 10.0)
    f = forecast(ROWS, "LINK-01")
    assert 0.5 < f["slope_per_day"] < 1.5 and f["day_reaches_limit"] > 30
