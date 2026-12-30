#!/usr/bin/env python3
"""Assess a security architecture description against zero trust and Cisco SAFE defense-in-depth rules.

Usage: python3 zt_assess.py data/control-catalog.yaml data/architecture-asfound.yaml
Exit code = number of failed rules (0 = compliant), so the check can gate a design review pipeline.
"""
from __future__ import annotations

import sys

import yaml

DOMAINS_PER_PLACE = {"threat-defense", "security-intelligence", "segmentation"}
AI_CONTROLS = {"input_filter", "output_filter", "tenant_filter", "tool_approval", "artifact_pinning"}


def rules(cat: dict, a: dict):
    for place, controls in a["places"].items():
        have = {d for c in controls for d in cat.get(c, [])}
        missing = sorted(DOMAINS_PER_PLACE - have)
        yield "1.9", f"SAFE place {place}", not missing, f"missing domains: {', '.join(missing)}" if missing else "ok"
    for f in a["flows"]:
        bad = [k for k, ok in (("no PEP", f["pep"]), ("no identity", f["identity"]), ("no posture", f["posture"]),
                               ("trusts network location", not f["trust_by_location"])) if not ok]
        yield "1.8", f"flow {f['name']}", not bad, "; ".join(bad) or "ok"
    adm = a["admin_access"]
    bad = [k for k, v in adm.items() if not v]
    yield "1.8", "privileged access", not bad, ("missing: " + ", ".join(bad)) if bad else "ok"
    em = a["email"]
    ok = em["dmarc_policy"] == "reject" and em["url_rewriting"] and em["impersonation_filter"]
    yield "1.4", "phishing controls", ok, f"dmarc={em['dmarc_policy']} url_rewriting={em['url_rewriting']}"
    miss = sorted(AI_CONTROLS - set(a["ai_assistant"]))
    yield "1.3", "AI assistant guardrails", not miss, ("missing: " + ", ".join(miss)) if miss else "ok"
    intel = a["intel"]
    ok = len(set(intel["enforcement_points"]) & {"ngfw", "dns", "endpoint"}) == 3 and intel["expiry"]
    yield "1.7", "intel consumption", ok, f"points={intel['enforcement_points']} expiry={intel['expiry']}"
    pr = set(a["vulnerability_mgmt"]["prioritise_by"])
    ok = {"cvss", "kev", "exposure"} <= pr
    yield "1.2", "vulnerability prioritisation", ok, f"uses {sorted(pr)}"
    yield "1.1", "crypto inventory / PQC plan", bool(a["crypto_inventory"]), "required for HNDL risk"
    au = a["automation"]
    yield "1.10", "API automation hygiene", au["tests"] and au["tls_verify"], f"tests={au['tests']} tls_verify={au['tls_verify']}"


def main(catalog: str, arch: str) -> int:
    with open(catalog, encoding="utf-8") as fh:
        cat = yaml.safe_load(fh)
    with open(arch, encoding="utf-8") as fh:
        a = yaml.safe_load(fh)
    failed = total = 0
    for obj, name, ok, detail in rules(cat, a):
        total += 1
        failed += not ok
        print(f"{'PASS' if ok else 'FAIL'}  {obj:4} {name:38} {detail}")
    print(f"{total - failed}/{total} rules pass")
    return failed


if __name__ == "__main__":
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    sys.exit(main(sys.argv[1], sys.argv[2]))
