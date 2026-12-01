#!/usr/bin/env python3
"""ICMP reachability monitor using the operating system's `ping`.

* Calls ping through subprocess with a FIXED argument list (never shell=True);
  every target is validated as an IP address or hostname first, so a value such
  as "-f" or "10.0.0.1; rm -rf /" can never become an option or a command.
* Parses packet loss and min/avg/max RTT from Linux, macOS/BSD and Windows output.
* Appends one CSV row per target per round and logs ALERT lines when loss or
  average latency crosses a threshold.
* --simulate produces deterministic, realistic results without sending packets,
  so the tool can be demonstrated offline or in CI.

Exit codes: 0 = no alerts in the final round, 1 = at least one alert, 2 = usage error.
"""
from __future__ import annotations

import argparse
import csv
import ipaddress
import logging
import platform
import random
import re
import shutil
import subprocess
import sys
import time
from dataclasses import asdict, dataclass
from datetime import datetime, timezone
from pathlib import Path

LOG = logging.getLogger("ping_monitor")
EXIT_OK, EXIT_ALERT, EXIT_USAGE = 0, 1, 2
HOSTNAME_RE = re.compile(r"^(?=.{1,253}$)(?!-)[A-Za-z0-9-]{1,63}(?<!-)(\.(?!-)[A-Za-z0-9-]{1,63}(?<!-))*\.?$")
LOSS_RE = re.compile(r"(\d+(?:\.\d+)?)% (?:packet )?loss")
UNIX_RTT_RE = re.compile(r"= ([\d.]+)/([\d.]+)/([\d.]+)(?:/[\d.]+)? ms")
WIN_RTT_RE = re.compile(r"Minimum = (\d+)ms, Maximum = (\d+)ms, Average = (\d+)ms")
CSV_FIELDS = ["timestamp", "name", "address", "sent", "loss_pct", "rtt_min_ms", "rtt_avg_ms", "rtt_max_ms", "status"]


@dataclass
class Target:
    name: str
    address: str
    group: str = ""


@dataclass
class PingResult:
    timestamp: str
    name: str
    address: str
    sent: int
    loss_pct: float
    rtt_min_ms: float | None
    rtt_avg_ms: float | None
    rtt_max_ms: float | None
    status: str = "OK"


def valid_target(address: str) -> bool:
    try:
        ipaddress.ip_address(address)
        return True
    except ValueError:
        return bool(HOSTNAME_RE.match(address))


def load_targets(path: Path) -> list[Target]:
    targets = []
    with path.open(newline="", encoding="utf-8") as fh:
        for row in csv.DictReader(line for line in fh if not line.lstrip().startswith("#")):
            addr = (row.get("address") or "").strip()
            if not valid_target(addr):
                raise ValueError(f"invalid target address {addr!r} in {path}")
            targets.append(Target(row["name"].strip(), addr, (row.get("group") or "").strip()))
    return targets


def build_command(address: str, count: int, timeout: int, system: str | None = None) -> list[str]:
    """Return the ping argv for this OS. `address` must already be validated."""
    system = (system or platform.system()).lower()
    exe = shutil.which("ping") or "ping"
    v6 = ":" in address
    if system == "windows":
        cmd = [exe, "-n", str(count), "-w", str(timeout * 1000)]
        return cmd + (["-6"] if v6 else []) + [address]
    if system == "darwin":
        exe = (shutil.which("ping6") or exe) if v6 else exe
        return [exe, "-c", str(count), "-W", str(timeout * 1000), address]
    return [exe, "-c", str(count), "-W", str(timeout)] + (["-6"] if v6 else []) + [address]


def parse_output(text: str) -> tuple[float, float | None, float | None, float | None]:
    loss = LOSS_RE.search(text)
    loss_pct = float(loss.group(1)) if loss else 100.0
    m = UNIX_RTT_RE.search(text)
    if m:
        return loss_pct, float(m.group(1)), float(m.group(2)), float(m.group(3))
    w = WIN_RTT_RE.search(text)
    if w:
        return loss_pct, float(w.group(1)), float(w.group(3)), float(w.group(2))
    return loss_pct, None, None, None


def ping(target: Target, count: int, timeout: int) -> PingResult:
    cmd = build_command(target.address, count, timeout)
    LOG.debug("running %s", cmd)
    try:
        proc = subprocess.run(cmd, capture_output=True, text=True, timeout=count * (timeout + 1) + 5, check=False)
        text = proc.stdout + proc.stderr
    except (subprocess.TimeoutExpired, OSError) as exc:
        LOG.warning("%s: ping failed to run: %s", target.name, exc)
        text = ""
    loss, rmin, ravg, rmax = parse_output(text)
    return PingResult(now(), target.name, target.address, count, loss, rmin, ravg, rmax)


def simulate(target: Target, count: int, rng: random.Random) -> PingResult:
    """Deterministic fake results: targets in group 'flaky' lose packets, 'down' never answer."""
    if target.group == "down":
        return PingResult(now(), target.name, target.address, count, 100.0, None, None, None)
    base = 1.0 + (sum(map(ord, target.name)) % 40)
    rtts = [round(base + rng.uniform(0, base * 0.3), 2) for _ in range(count)]
    lost = sum(1 for _ in range(count) if rng.random() < 0.4) if target.group == "flaky" else 0
    received = rtts[: count - lost]
    loss = round(100.0 * lost / count, 1)
    if not received:
        return PingResult(now(), target.name, target.address, count, 100.0, None, None, None)
    return PingResult(now(), target.name, target.address, count, loss, min(received),
                      round(sum(received) / len(received), 2), max(received))


def classify(r: PingResult, loss_threshold: float, rtt_threshold: float) -> str:
    if r.loss_pct >= 100.0:
        return "DOWN"
    if r.loss_pct >= loss_threshold:
        return "LOSS"
    if r.rtt_avg_ms is not None and r.rtt_avg_ms >= rtt_threshold:
        return "SLOW"
    return "OK"


def now() -> str:
    return datetime.now(timezone.utc).isoformat(timespec="seconds")


def append_csv(path: Path, results: list[PingResult]) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    new = not path.exists() or path.stat().st_size == 0
    with path.open("a", newline="", encoding="utf-8") as fh:
        w = csv.DictWriter(fh, fieldnames=CSV_FIELDS)
        if new:
            w.writeheader()
        for r in results:
            w.writerow(asdict(r))


def main(argv: list[str] | None = None) -> int:
    here = Path(__file__).resolve().parent
    p = argparse.ArgumentParser(description="ICMP reachability and latency monitor.")
    p.add_argument("-T", "--targets", type=Path, default=here / "sample-input" / "targets.csv")
    p.add_argument("-c", "--count", type=int, default=4, help="echo requests per target (1-20)")
    p.add_argument("-W", "--timeout", type=int, default=2, help="per-reply timeout in seconds (1-10)")
    p.add_argument("-r", "--rounds", type=int, default=1, help="number of polling rounds (0 = forever)")
    p.add_argument("-n", "--interval", type=int, default=60, help="seconds between rounds")
    p.add_argument("--loss-threshold", type=float, default=20.0, help="alert at or above this loss %%")
    p.add_argument("--rtt-threshold", type=float, default=100.0, help="alert at or above this average RTT (ms)")
    p.add_argument("-l", "--log", type=Path, default=here / "reports" / "output" / "ping-log.csv")
    p.add_argument("--simulate", action="store_true", help="do not send packets; generate results")
    p.add_argument("--seed", type=int, default=42, help="random seed for --simulate")
    p.add_argument("-v", "--verbose", action="store_true")
    args = p.parse_args(argv)
    logging.basicConfig(level=logging.DEBUG if args.verbose else logging.INFO,
                        format="%(asctime)s %(levelname)-7s %(message)s")
    if not (1 <= args.count <= 20 and 1 <= args.timeout <= 10 and args.rounds >= 0 and args.interval >= 1):
        LOG.error("count must be 1-20, timeout 1-10, rounds >= 0, interval >= 1")
        return EXIT_USAGE
    try:
        targets = load_targets(args.targets)
    except (OSError, ValueError, KeyError) as exc:
        LOG.error("targets: %s", exc)
        return EXIT_USAGE
    if not args.simulate and not shutil.which("ping"):
        LOG.error("'ping' not found in PATH; use --simulate")
        return EXIT_USAGE
    rng = random.Random(args.seed)  # noqa: S311 - simulation data, not cryptography
    round_no, alerts = 0, []
    while True:
        round_no += 1
        results = [simulate(t, args.count, rng) if args.simulate else ping(t, args.count, args.timeout)
                   for t in targets]
        alerts = []
        for r in results:
            r.status = classify(r, args.loss_threshold, args.rtt_threshold)
            avg = f"{r.rtt_avg_ms:.1f} ms" if r.rtt_avg_ms is not None else "-"
            if r.status == "OK":
                LOG.info("%-14s %-15s loss %5.1f%%  avg %s", r.name, r.address, r.loss_pct, avg)
            else:
                alerts.append(r)
                LOG.warning("ALERT %-4s %-14s %-15s loss %5.1f%%  avg %s", r.status, r.name, r.address,
                            r.loss_pct, avg)
        append_csv(args.log, results)
        if args.rounds and round_no >= args.rounds:
            break
        time.sleep(args.interval)
    LOG.info("round %d: %d target(s), %d alert(s); log %s", round_no, len(targets), len(alerts), args.log)
    return EXIT_ALERT if alerts else EXIT_OK


if __name__ == "__main__":
    try:
        sys.exit(main())
    except KeyboardInterrupt:
        sys.exit(130)
