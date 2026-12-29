#!/usr/bin/env python3
"""SOC architecture and automation review for lab ccnacbr-lab-01-13 (Python 3 + PyYAML).

  soc_review.py [--arch ../data/architecture.yaml] [--use-cases ../data/use-cases.yaml] [--playbooks ../playbooks]

Prints: (1) endpoint/agent coverage per asset class, (2) detection use-case coverage, (3) design checks for
SIEM retention, cloud, containers, malware analysis and detection engineering, (4) SOAR run-book lint.
Exit code 0 only when use-case coverage >= 90 % and there are no HIGH findings.
"""
from __future__ import annotations

import argparse
from pathlib import Path

import yaml

HERE = Path(__file__).resolve().parent
DESTRUCTIVE = {"isolate_host", "disable_account", "block_ip", "delete_email", "kill_process"}
CRITICAL = {"crown-jewel"}
HUMAN_ONLY = {"disable_account", "delete_email"}  # never fully automatic in this SOC's policy


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--arch", type=Path, default=HERE.parent / "data" / "architecture.yaml")
    ap.add_argument("--use-cases", type=Path, default=HERE.parent / "data" / "use-cases.yaml")
    ap.add_argument("--playbooks", type=Path, default=HERE.parent / "playbooks")
    a = ap.parse_args()
    arch = yaml.safe_load(a.arch.read_text(encoding="utf-8"))
    ucs = yaml.safe_load(a.use_cases.read_text(encoding="utf-8"))
    classes = {c["name"]: c for c in arch["asset_classes"]}
    sources = set(arch["data_sources"])
    findings: list[tuple[str, str, str]] = []

    print("1. Endpoint protection and log coverage")
    total = sum(c["count"] for c in classes.values())
    for c in classes.values():
        print(f"   {c['name']:<22} {c['count']:>4}  {c['endpoint']:<31} siem={'yes' if c['logs_to_siem'] else 'NO':<3} {c['criticality']}")
        if c["endpoint"] == "none" and c["criticality"] in CRITICAL | {"high"}:
            findings.append(("HIGH", "1.2.b", f"{c['name']}: {c['criticality']} assets with no agent and no agentless control"))
        if c["endpoint"] == "legacy-av":
            findings.append(("MEDIUM", "1.2.c", f"{c['name']}: signature-only legacy AV, no behavioural EDR"))
        if not c["logs_to_siem"]:
            findings.append(("HIGH" if c["criticality"] in CRITICAL else "MEDIUM", "1.2.d", f"{c['name']}: logs not in the SIEM"))
    edr = sum(c["count"] for c in classes.values() if c["endpoint"] == "edr-agent")
    print(f"   EDR agent coverage: {edr}/{total} assets = {edr / total:.0%}")

    print("\n2. Detection use-case coverage (asset classes covered / required)")
    covered_total = needed_total = 0
    for uc in ucs:
        ok_assets = []
        for asset in uc["assets"]:
            def has(src: str, asset: str = asset) -> bool:
                return src in sources and (src != "edr" or classes[asset]["endpoint"] == "edr-agent")
            if any(has(s) for s in uc["any_of"]) and all(has(s) for s in uc.get("also_needs", [])):
                ok_assets.append(asset)
        n, k = len(uc["assets"]), len(ok_assets)
        covered_total += k
        needed_total += n
        state = "FULL" if k == n else "PARTIAL" if k else "NONE"
        missing = sorted(set(uc["assets"]) - set(ok_assets))
        print(f"   {uc['id']} {state:<7} {k}/{n}  {uc['name']}" + (f"  (gap: {', '.join(missing)})" if missing else ""))
        if state != "FULL":
            findings.append(("HIGH" if state == "NONE" else "MEDIUM", "1.2.a", f"{uc['id']} {uc['name']}: {state.lower()} coverage"))
    pct = covered_total / needed_total
    print(f"   Use-case coverage: {covered_total}/{needed_total} = {pct:.0%}")

    print("\n3. Design checks")
    s = arch["siem"]
    keep = s["retention_days_hot"] + s["retention_days_archive"]
    de = arch["detection_engineering"]
    checks = [  # (passed, severity, topic, check, problem when failed)
        (keep >= s["required_retention_days"], "HIGH", "1.2.d", "log retention",
         f"{keep} d kept < required {s['required_retention_days']} d"),
        (arch["network_sensors"]["east_west"] != "none", "MEDIUM", "1.2.a", "east-west sensor", "none"),
        (arch["cloud"]["control_plane_logs_to_siem"], "HIGH", "1.2.f", "cloud control-plane logs", "not in the SIEM"),
        (arch["cloud"]["workload_protection"] != "none", "MEDIUM", "1.2.f", "cloud workload protection", "none (CWPP)"),
        (arch["containers"]["runtime_sensor"] != "none", "MEDIUM", "1.2.e", "container runtime sensor", "none"),
        (arch["containers"]["admission_policy"] != "none", "MEDIUM", "1.2.e", "container admission policy",
         "none (unscanned or privileged pods allowed)"),
        (not arch["malware_analysis"]["sandbox"].startswith("public"), "HIGH", "1.3.c", "malware sandbox",
         "samples go to a PUBLIC sandbox"),
        (arch["malware_analysis"]["reverse_engineering"] != "ad-hoc", "LOW", "1.3.f", "reverse engineering", "ad hoc only"),
        (de["rules_in_git"] and de["ci_tests_for_rules"], "MEDIUM", "1.3.i", "detection-as-code", "rules not in Git with CI tests"),
        (de["threat_model_for_new_log_sources"], "LOW", "1.3.h", "threat model for new sources", "not done"),
    ]
    for ok, sev, topic, check, problem in checks:
        print(f"   {'PASS' if ok else sev:<6} {topic:<6} {check}" + ("" if ok else f": {problem}"))
        if not ok:
            findings.append((sev, topic, f"{check}: {problem}"))

    print("\n4. SOAR run-book lint (1.3.e)")
    for pb_file in sorted(a.playbooks.glob("*.yaml")):
        pb = yaml.safe_load(pb_file.read_text(encoding="utf-8"))
        steps = pb["steps"]
        approvals = {st["id"] for st in steps if st["action"] == "approval"}
        issues = []
        for st in steps:
            scope = st.get("scope", [])
            scope = scope if isinstance(scope, list) else [scope]
            if st["action"] in DESTRUCTIVE:
                touches_critical = any(classes.get(x, {}).get("criticality") in CRITICAL for x in scope)
                if st.get("requires") not in approvals and (touches_critical or st["action"] in HUMAN_ONLY):
                    issues.append(("HIGH", f"{st['id']}: {st['action']} without a human approval step"
                                   + (" on crown-jewel assets" if touches_critical else "")))
                if "rollback" not in st:
                    issues.append(("MEDIUM", f"{st['id']}: {st['action']} has no rollback"))
                if st["action"] == "block_ip" and not st.get("expires_h"):
                    issues.append(("MEDIUM", f"{st['id']}: block never expires"))
            if st["action"] in {"lookup_reputation", "memory_capture", "wait_for_report", "submit_file"} and "timeout_s" not in st:
                issues.append(("LOW", f"{st['id']}: external step without timeout"))
            if st["action"] == "submit_file" and (st.get("visibility") == "public" or "public" in st.get("service", "")):
                issues.append(("HIGH", f"{st['id']}: file submitted to a public service (confidentiality, TLP)"))
            if st.get("min_confidence") is not None and st["min_confidence"] < 50:
                issues.append(("HIGH", f"{st['id']}: blocks indicators with confidence {st['min_confidence']} (no allowlist check)"))
        for name, value in (pb.get("credentials") or {}).items():
            if not str(value).startswith(("vault:", "env:")):
                issues.append(("HIGH", f"credential '{name}' stored inline in the run book"))
        print(f"   {pb['name']:<20} {'OK' if not issues else ''}")
        for sev, text in issues:
            print(f"      {sev:<6} {text}")
            findings.append((sev, "1.3.e", f"{pb['name']}: {text}"))

    highs = sum(f[0] == "HIGH" for f in findings)
    print(f"\nSummary: use-case coverage {pct:.0%}, findings HIGH={highs} "
          f"MEDIUM={sum(f[0] == 'MEDIUM' for f in findings)} LOW={sum(f[0] == 'LOW' for f in findings)}")
    return 0 if pct >= 0.9 and highs == 0 else 1


if __name__ == "__main__":
    raise SystemExit(main())
