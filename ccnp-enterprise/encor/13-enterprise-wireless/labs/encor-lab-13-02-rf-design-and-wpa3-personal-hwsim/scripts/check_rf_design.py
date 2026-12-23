#!/usr/bin/env python3
"""Check the RF worksheet answers and the AP channel/power plan of lab 13-02.

Usage:
  python3 check_rf_design.py answers ../design/rf-answers.yaml
  python3 check_rf_design.py plan ../design/channel-plan.yaml

The propagation model is deliberately simple (log-distance path loss, no walls):
  PL(d) = FSPL(1 m, f) + 10 * n * log10(d)
It is good enough to compare design options, not to replace a site survey.
Exit code 0 = every criterion passed, 1 = at least one failure.
"""
from __future__ import annotations

import argparse
import itertools
import math
import sys
from pathlib import Path

import yaml

CHANNELS_24 = {1, 6, 11}
CHANNELS_5 = {36, 40, 44, 48, 52, 56, 60, 64, 100, 104, 108, 112, 116, 120, 124, 128, 132, 136, 140, 144,
              149, 153, 157, 161, 165}
DFS_5 = {c for c in CHANNELS_5 if 52 <= c <= 144}
BONDING = {
    40: [(36, 40), (44, 48), (52, 56), (60, 64), (100, 104), (108, 112), (116, 120), (124, 128), (132, 136),
         (140, 144), (149, 153), (157, 161)],
    80: [(36, 40, 44, 48), (52, 56, 60, 64), (100, 104, 108, 112), (116, 120, 124, 128), (132, 136, 140, 144),
         (149, 153, 157, 161)],
}


def mw_to_dbm(mw: float) -> float:
    return 10 * math.log10(mw)


def dbm_to_mw(dbm: float) -> float:
    return 10 ** (dbm / 10)


def fspl_db(distance_m: float, freq_mhz: float) -> float:
    """Free-space path loss in dB (distance in metres, frequency in MHz)."""
    return 20 * math.log10(distance_m) + 20 * math.log10(freq_mhz) - 27.55


def path_loss_db(distance_m: float, freq_mhz: float, exponent: float) -> float:
    return fspl_db(1.0, freq_mhz) + 10 * exponent * math.log10(max(distance_m, 1.0))


def freq_of(band: str, channel: int) -> float:
    return 2407 + 5 * channel if band == "2.4" else 5000 + 5 * channel


def occupied(band: str, channel: int, width: int) -> set[int]:
    """20 MHz channels (5 GHz) or centre channel numbers (2.4 GHz) used by a radio."""
    if band == "2.4":
        return {channel}
    if width == 20:
        return {channel}
    for group in BONDING.get(width, []):
        if channel in group:
            return set(group)
    return set()


def overlaps(band: str, a: set[int], b: set[int]) -> bool:
    if band == "2.4":
        # 20/22 MHz wide channels 5 MHz apart: centres less than 5 channels apart overlap
        return any(abs(x - y) < 5 for x in a for y in b)
    return bool(a & b)


class Result:
    def __init__(self) -> None:
        self.failed = 0

    def check(self, ok: bool, text: str) -> None:
        print(f"[{'PASS' if ok else 'FAIL'}] {text}")
        if not ok:
            self.failed += 1


EXPECTED_ANSWERS = {
    # key: (description, expected value, tolerance)
    "q1_50mw_in_dbm": ("50 mW expressed in dBm", mw_to_dbm(50), 0.2),
    "q2_eirp_dbm": ("EIRP of 17 dBm Tx, 2 dB cable loss, 4 dBi antenna", 17 - 2 + 4, 0.1),
    "q3_eirp_mw": ("That EIRP in mW", dbm_to_mw(19), 1.0),
    "q4_fspl_5500mhz_20m_db": ("FSPL at 5500 MHz over 20 m", fspl_db(20, 5500), 0.3),
    "q5_rssi_dbm": ("RSSI at 20 m, 5500 MHz, EIRP 19 dBm, one 3 dB wall, 0 dBi client", 19 - fspl_db(20, 5500) - 3, 0.3),
    "q6_snr_db": ("SNR of that signal with a -92 dBm noise floor", 19 - fspl_db(20, 5500) - 3 + 92, 0.3),
    "q7_fspl_difference_db": ("FSPL difference 5500 MHz vs 2437 MHz at the same distance",
                              20 * math.log10(5500 / 2437), 0.2),
    "q8_max_distance_m": ("Free-space distance where EIRP 19 dBm at 5500 MHz falls to -67 dBm",
                          10 ** ((19 + 67 + 27.55 - 20 * math.log10(5500)) / 20), 2.0),
}


def check_answers(path: Path) -> int:
    data = yaml.safe_load(path.read_text(encoding="utf-8")) or {}
    res = Result()
    for key, (text, expected, tol) in EXPECTED_ANSWERS.items():
        got = data.get(key)
        if not isinstance(got, (int, float)):
            res.check(False, f"{key}: {text} - no numeric answer")
            continue
        res.check(abs(got - expected) <= tol, f"{key}: {text} = {got} (tolerance +/-{tol})")
    print(f"\n{len(EXPECTED_ANSWERS) - res.failed}/{len(EXPECTED_ANSWERS)} answers correct")
    return 1 if res.failed else 0


def radio_eirp(radio: dict) -> float:
    return radio["tx_power_dbm"] - radio.get("cable_loss_db", 0) + radio.get("antenna_gain_dbi", 0)


def check_plan(path: Path) -> int:
    plan = yaml.safe_load(path.read_text(encoding="utf-8"))
    site = plan["site"]
    aps = plan["access_points"]
    n = site["path_loss_exponent"]
    res = Result()
    radios = []  # (ap, band, radio, position)
    for ap in aps:
        for band, key in (("2.4", "radio_24"), ("5", "radio_5")):
            radio = ap.get(key) or {}
            if radio.get("enabled", True):
                radios.append((ap["name"], band, radio, (ap["x_m"], ap["y_m"])))

    print(f"Site {site['name']}: {len(aps)} APs, path-loss exponent {n}")
    on_24 = [r for r in radios if r[1] == "2.4"]
    res.check(len(on_24) >= site["min_24_radios"],
              f"at least {site['min_24_radios']} 2.4 GHz radios enabled for legacy clients (found {len(on_24)})")

    for name, band, radio, _pos in radios:
        ch, width = radio["channel"], radio.get("width_mhz", 20)
        eirp = radio_eirp(radio)
        limit = site["max_eirp_dbm"][band]
        res.check(eirp <= limit, f"{name} {band} GHz EIRP {eirp:.1f} dBm (regulatory limit {limit} dBm)")
        if band == "2.4":
            res.check(ch in CHANNELS_24 and width == 20,
                      f"{name} 2.4 GHz uses a non-overlapping 20 MHz channel (channel {ch}, {width} MHz)")
        else:
            valid = ch in CHANNELS_5 and bool(occupied(band, ch, width)) and width in (20, 40, 80)
            res.check(valid, f"{name} 5 GHz channel {ch} is valid for {width} MHz")
            if site.get("avoid_dfs"):
                dfs = occupied(band, ch, width) & DFS_5
                res.check(not dfs, f"{name} 5 GHz avoids DFS channels (uses {sorted(dfs) or 'none'})")
            # coverage: the cell edge must still be above the design RSSI
            edge = eirp - path_loss_db(site["cell_radius_m"], freq_of(band, ch), n)
            res.check(edge >= site["min_rssi_dbm"],
                      f"{name} 5 GHz RSSI at {site['cell_radius_m']} m = {edge:.1f} dBm (design minimum {site['min_rssi_dbm']} dBm)")

    # co-channel interference: what each AP hears from every other AP on an overlapping channel
    for (na, ba, ra, pa), (nb, bb, rb, pb) in itertools.combinations(radios, 2):
        if ba != bb:
            continue
        occ_a = occupied(ba, ra["channel"], ra.get("width_mhz", 20))
        occ_b = occupied(bb, rb["channel"], rb.get("width_mhz", 20))
        if not overlaps(ba, occ_a, occ_b):
            continue
        dist = math.dist(pa, pb)
        heard = max(radio_eirp(ra), radio_eirp(rb)) - path_loss_db(dist, freq_of(ba, ra["channel"]), n)
        res.check(heard < site["cci_threshold_dbm"],
                  f"{na}/{nb} {ba} GHz overlap (ch {ra['channel']}/{rb['channel']}, {dist:.1f} m): "
                  f"heard at {heard:.1f} dBm (must be below the CCI threshold {site['cci_threshold_dbm']} dBm)")

    print(f"\nResult: {'PASS' if not res.failed else 'FAIL'} ({res.failed} failed check(s))")
    return 1 if res.failed else 0


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("mode", choices=["answers", "plan"])
    parser.add_argument("file", type=Path)
    args = parser.parse_args()
    return check_answers(args.file) if args.mode == "answers" else check_plan(args.file)


if __name__ == "__main__":
    sys.exit(main())
