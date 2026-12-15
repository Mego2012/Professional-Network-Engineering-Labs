#!/usr/bin/env python3
"""Lab 17-09 - train, evaluate and use a failure-prediction model and a capacity forecast.

  predict.py generate                         data/fleet.csv (20 links x 30 days, seeded)
  predict.py train [--features a,b] [--no-weighting]   -> data/model.json, prints learned weights
  predict.py evaluate [--threshold 0.5]       test days 21-30: model vs CRC rule
  predict.py sweep                            precision/recall for several thresholds
  predict.py alerts [--threshold 0.8]         early warnings: link, day, probability, lab interface
  predict.py forecast [--limit 80]            days until each link's p95 utilisation reaches the limit
  predict.py sklearn                          optional: the same split with scikit-learn, if installed
"""
from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

import yaml

from fleet_ml import (
    FEATURES,
    evaluate_model,
    forecast,
    generate,
    predict_proba,
    read_csv,
    rule_baseline,
    time_split,
    train_logreg,
    write_csv,
)

DATA = Path(__file__).resolve().parent.parent / "data"


def load_model() -> dict:
    return json.loads((DATA / "model.json").read_text(encoding="utf-8"))


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("command", choices=["generate", "train", "evaluate", "sweep", "alerts", "forecast", "sklearn"])
    ap.add_argument("--threshold", type=float, default=0.5)
    ap.add_argument("--features", help="comma-separated subset of " + ",".join(FEATURES))
    ap.add_argument("--no-weighting", action="store_true", help="do not compensate for rare failures")
    ap.add_argument("--limit", type=float, default=80.0)
    args = ap.parse_args()

    if args.command == "generate":
        write_csv(generate(), DATA / "fleet.csv")
        print(f"wrote {DATA / 'fleet.csv'}")
        return 0
    rows = read_csv(DATA / "fleet.csv")
    train, test = time_split(rows)

    if args.command == "train":
        feats = args.features.split(",") if args.features else None
        model = train_logreg(train, feats, positive_weight=1.0 if args.no_weighting else None)
        (DATA / "model.json").write_text(json.dumps(model, indent=1), encoding="utf-8")
        print(f"trained on {len(train)} link-days ({sum(r['label'] for r in train)} positive), days 1-20")
        for f, w in sorted(model["weights"].items(), key=lambda kv: -abs(kv[1])):
            print(f"  {f:<14}{w:+.2f}")
        return 0
    if args.command == "forecast":
        last_day = max(r["day"] for r in rows)
        active = sorted({r["link"] for r in rows if r["day"] == last_day})   # failed/replaced links have no recent data
        results = [forecast(rows, link, args.limit) for link in active]
        results.sort(key=lambda r: r["day_reaches_limit"] or 1e9)
        print(f"{'link':<9}{'pp/day':>8}{'test MAE':>10}{f'reaches {args.limit:.0f} % on day':>22}")
        for r in results[:8]:
            print(f"{r['link']:<9}{r['slope_per_day']:>8}{r['mae_test'] or '-':>10}{r['day_reaches_limit'] or '-':>22}")
        return 0
    if args.command == "sklearn":
        try:
            from sklearn.linear_model import LogisticRegression
            from sklearn.metrics import confusion_matrix
            from sklearn.preprocessing import StandardScaler
        except ImportError:
            print("scikit-learn is not installed (pip install scikit-learn) - this comparison is optional")
            return 0
        scaler = StandardScaler().fit([[r[f] for f in FEATURES] for r in train])
        clf = LogisticRegression(class_weight="balanced", max_iter=1000)
        clf.fit(scaler.transform([[r[f] for f in FEATURES] for r in train]), [r["label"] for r in train])
        pred = clf.predict(scaler.transform([[r[f] for f in FEATURES] for r in test]))
        print("scikit-learn LogisticRegression confusion matrix [[tn fp] [fn tp]]:")
        print(confusion_matrix([r["label"] for r in test], pred))
        return 0

    model = load_model()
    if args.command == "evaluate":
        m, rule = evaluate_model(model, test, args.threshold), rule_baseline(test)
        print(f"{'detector':<30}{'TP':>4}{'FP':>5}{'FN':>5}{'precision':>11}{'recall':>8}")
        for name, c in ((f"model p >= {args.threshold}", m), ("rule CRC/hour > 30", rule)):
            print(f"{name:<30}{c['tp']:>4}{c['fp']:>5}{c['fn']:>5}{c['precision']:>11}{c['recall']:>8}")
        return 0
    if args.command == "sweep":
        print(f"{'threshold':>10}{'TP':>4}{'FP':>5}{'FN':>5}{'precision':>11}{'recall':>8}")
        for t in (0.1, 0.3, 0.5, 0.7, 0.8, 0.9, 0.95, 0.99):
            c = evaluate_model(model, test, t)
            print(f"{t:>10}{c['tp']:>4}{c['fp']:>5}{c['fn']:>5}{c['precision']:>11}{c['recall']:>8}")
        return 0
    mapping = yaml.safe_load((DATA / "links.yaml").read_text(encoding="utf-8"))
    for r in sorted(test, key=lambda r: (r["day"], r["link"])):
        p = predict_proba(model, r)
        if p >= args.threshold:
            where = mapping.get(r["link"])
            lab = f"  <- {where['device']} {where['interface']} ({where['role']})" if where else ""
            print(f"day {r['day']}  {r['link']}  p={p:.2f}  crc/h={r['crc_per_hour']:.0f}  rx={r['rx_dbm']} dBm{lab}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
