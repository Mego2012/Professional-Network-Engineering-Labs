#!/usr/bin/env python3
"""Risk prioritisation for lab ccnacbr-lab-01-11 (standard library + lab 01-03's cvss31.py).

For every finding: build a CVSS v3.1 vector with temporal (E, RL, RC) and environmental (CR/IR/AR from the asset,
MAV from its exposure) metrics, score it, then weight it:
    risk = CVSS_environmental x w_exposure x w_threat x w_criticality
and place it in a remediation band. Also prints a defense-in-depth coverage matrix per asset.

Usage: python3 prioritize.py [--data ../data] [--weights ../data/weights.json] [--csv out.csv]
"""
from __future__ import annotations

import argparse
import csv
import json
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent.parent / "ccnacbr-lab-01-03-cvss-scoring-basics" / "scripts"))
from cvss31 import score  # noqa: E402

LAYERS = ["perimeter", "network", "host", "application", "data"]


def read(path: Path) -> list[dict]:
    with open(path, encoding="utf-8") as fh:
        return list(csv.DictReader(fh))


def build_vector(f: dict, asset: dict, w: dict) -> str:
    v = f["base_vector"]
    v += f"/E:{w['exploit_maturity'][f['exploit_status']]}/RL:{w['remediation_level'][f['remediation']]}/RC:C"
    v += f"/CR:{asset['cr']}/IR:{asset['ir']}/AR:{asset['ar']}"
    mav = w["mav_for_exposure"][asset["exposure"]]
    if mav != "X":
        v += f"/MAV:{mav}"
    return v


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--data", type=Path, default=HERE.parent / "data")
    ap.add_argument("--weights", type=Path)
    ap.add_argument("--csv", type=Path, help="write the ranked register to this CSV file")
    a = ap.parse_args()
    w = json.loads((a.weights or a.data / "weights.json").read_text(encoding="utf-8"))
    assets = {r["asset_id"]: r for r in read(a.data / "assets.csv")}
    rows = []
    for f in read(a.data / "findings.csv"):
        asset = assets[f["asset_id"]]
        vec = build_vector(f, asset, w)
        s = score(vec)
        we, wt, wc = (w["exposure"][asset["exposure"]], w["threat"][f["exploit_status"]],
                      w["criticality"][asset["criticality"]])
        risk = round(s["environmental"] * we * wt * wc, 1)
        band = next(label for floor, label in w["bands"] if risk >= floor)
        for o in w.get("overrides", []):  # policy rules beat the score (e.g. known-exploited on the internet)
            if o["exploit_status"] == f["exploit_status"] and o["exposure"] == asset["exposure"]:
                band = o["band"]
        rows.append({"finding": f["finding_id"], "asset": asset["name"], "base": s["base"], "temporal": s["temporal"],
                     "env": s["environmental"], "w_exp": we, "w_thr": wt, "w_crit": wc, "risk": risk, "band": band,
                     "title": f["title"], "vector": vec})
    rows.sort(key=lambda r: (r["band"][:2], -r["risk"], -r["env"]))
    print(f"{'#':>2} {'finding':<12} {'asset':<10} {'base':>4} {'temp':>4} {'env':>4} {'wExp':>4} {'wThr':>4} "
          f"{'wCrit':>5} {'risk':>5}  band")
    for i, r in enumerate(rows, 1):
        print(f"{i:>2} {r['finding']:<12} {r['asset']:<10} {r['base']:>4} {r['temporal']:>4} {r['env']:>4} "
              f"{r['w_exp']:>4} {r['w_thr']:>4} {r['w_crit']:>5} {r['risk']:>5}  {r['band']}")
    if a.csv:
        with open(a.csv, "w", newline="", encoding="utf-8") as fh:
            wr = csv.DictWriter(fh, fieldnames=list(rows[0]), lineterminator="\n")
            wr.writeheader()
            wr.writerows(rows)

    controls = read(a.data / "controls.csv")
    print("\nDefense in depth - layers with at least one control (P=prevent D=detect R=respond)")
    print(f"{'asset':<10} " + " ".join(f"{x[:5]:<6}" for x in LAYERS) + " missing functions")
    for aid, asset in assets.items():
        mine = [c for c in controls if c["asset_id"] == aid]
        cells = []
        for layer in LAYERS:
            fn = "".join(sorted({c["function"][0].upper() for c in mine if c["layer"] == layer}))
            cells.append(f"{fn or '-':<6}")
        missing = [fn for fn in ("prevent", "detect", "respond") if not any(c["function"] == fn for c in mine)]
        print(f"{asset['name']:<10} " + " ".join(cells) + " " + (", ".join(missing) or "none"))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
