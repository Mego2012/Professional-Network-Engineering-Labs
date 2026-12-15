#!/usr/bin/env python3
"""Lab 17-08 - train and run the baseline anomaly detector.

  anomaly.py generate                      write data/telemetry.csv (7 days, seeded)
  anomaly.py train   [--train-days 5]      learn the baseline from days 1-5 -> data/model.json
  anomaly.py detect  [--k 3] [--data F]    flag samples of days 6-7 (or of F) and print them
  anomaly.py evaluate [--k 3]              precision/recall of the model vs a static 80 % threshold
"""
from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

from telemetry_ml import detect, evaluate, generate, read_csv, static_threshold, train, write_csv

DATA = Path(__file__).resolve().parent.parent / "data"


def load_model() -> dict:
    raw = json.loads((DATA / "model.json").read_text(encoding="utf-8"))
    raw["hours"] = {int(h): v for h, v in raw["hours"].items()}
    return raw


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("command", choices=["generate", "train", "detect", "evaluate"])
    ap.add_argument("--k", type=float, default=3.0, help="z-score threshold")
    ap.add_argument("--train-days", type=int, default=5)
    ap.add_argument("--data", default=str(DATA / "telemetry.csv"))
    args = ap.parse_args()

    if args.command == "generate":
        write_csv(generate(), args.data)
        print(f"wrote {args.data}")
        return 0
    rows = read_csv(args.data)
    if args.command == "train":
        model = train([r for r in rows if r["day"] <= args.train_days])
        (DATA / "model.json").write_text(json.dumps(model, indent=1), encoding="utf-8")
        print(f"trained on {sum(1 for r in rows if r['day'] <= args.train_days)} samples; "
              f"14:00 baseline {model['hours'][14]['mean']:.1f} % +/- {model['hours'][14]['std']:.1f}; "
              f"02:00 baseline {model['hours'][2]['mean']:.1f} %; max errors {model['max_errors']}")
        return 0
    model = load_model()
    test = [r for r in rows if r["day"] > args.train_days] if args.data.endswith("telemetry.csv") else rows
    results = detect(test, model, k=args.k)
    if args.command == "detect":
        for r in results:
            if r["predicted"]:
                print(f"day {r['day']} {r['minute'] // 60:02d}:{r['minute'] % 60:02d}  util {r['util_pct']:6.2f} %  "
                      f"errors {r['in_errors']:>4}  -> {', '.join(r['reasons'])}")
        print(f"{sum(r['predicted'] for r in results)} of {len(results)} samples flagged (k={args.k})")
        return 0
    print(f"{'detector':<26}{'TP':>4}{'FP':>5}{'FN':>5}{'precision':>11}{'recall':>8}{'F1':>7}")
    for name, res in ((f"learned baseline k={args.k}", results), ("static util > 80 %", static_threshold(test))):
        m = evaluate(res)
        print(f"{name:<26}{m['tp']:>4}{m['fp']:>5}{m['fn']:>5}{m['precision']:>11}{m['recall']:>8}{m['f1']:>7}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
