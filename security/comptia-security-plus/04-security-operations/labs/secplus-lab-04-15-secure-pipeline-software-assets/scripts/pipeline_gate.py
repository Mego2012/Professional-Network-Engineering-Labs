#!/usr/bin/env python3
"""Lab 04-15: secure pipeline gate for the orders-api demo project.

  pipeline_gate.py <project> --policy configs/final/security-policy.json --advisories data/advisories.json \
      --components data/components.json --out <build_dir> [--signing-key key.pem] [--today 2026-12-30]
Stages: pipeline config, secrets, SAST (Bandit), dependencies (pinning, advisories, licences, end of support),
container baseline, SBOM (CycloneDX 1.5 JSON), build (deterministic tar.gz), sign (OpenSSL Ed25519).
Prints one line per finding and exits 1 if anything blocks the release.
"""
import argparse
import hashlib
import io
import json
import os
import re
import subprocess
import sys
import tarfile
from datetime import date

TOKEN_RX = re.compile(r"(?i)(token|api[_-]?key|secret|password)\s*=\s*\"?([A-Za-z0-9_\-]{20,})")


def ver(v):
    return tuple(int(x) for x in v.split("."))


def stage_pipeline(proj, policy):
    text = open(os.path.join(proj, "pipeline.yml"), encoding="utf-8").read()
    out = []
    for step in policy["required_security_steps"]:
        line = next((ln for ln in text.splitlines() if f"name: {step}" in ln), None)
        if line is None:
            out.append(f"required step '{step}' missing")
        elif "continue-on-error: true" in line:
            out.append(f"step '{step}' is non-blocking (continue-on-error)")
        elif "enabled: false" in line:
            out.append(f"step '{step}' is disabled")
    return out


def stage_secrets(proj):
    out = []
    for root, _, files in os.walk(proj):
        for f in files:
            p = os.path.join(root, f)
            for n, line in enumerate(open(p, encoding="utf-8", errors="replace"), 1):
                if TOKEN_RX.search(line):
                    out.append(f"possible hard-coded secret {os.path.relpath(p, proj)}:{n}")
    return out


def stage_sast(proj):
    r = subprocess.run([sys.executable, "-m", "bandit", "-q", "-f", "json", "-r", os.path.join(proj, "app")],
                       capture_output=True, text=True)
    if "No module named bandit" in r.stderr:
        return ["bandit not installed - SAST could not run"]
    res = json.loads(r.stdout or "{}").get("results", [])
    return [f"{x['test_id']} {x['issue_severity']}: {x['issue_text']} ({os.path.basename(x['filename'])}:{x['line_number']})"
            for x in res if x["issue_severity"] in ("MEDIUM", "HIGH")]


def parse_reqs(proj):
    reqs = []
    for line in open(os.path.join(proj, "requirements.txt"), encoding="utf-8"):
        m = re.match(r"^([A-Za-z0-9_.\-]+)\s*(==|>=|~=|<=)?\s*([0-9.]+)?", line.strip())
        if m:
            reqs.append((m.group(1), m.group(2), m.group(3)))
    return reqs


def stage_deps(proj, policy, adv, comps, today):
    out = []
    for name, op, v in parse_reqs(proj):
        if op != "==":
            out.append(f"{name}: not pinned ('{op}{v}') - build not reproducible, SBOM version unknown")
            continue
        for a in adv["advisories"]:
            if a["package"] == name and ver(v) < ver(a["affected_below"]):
                if a["cvss"] >= policy["block_cvss_at_or_above"] or (a["kev"] and policy["block_kev"]):
                    out.append(f"{name}=={v}: {a['id']} CVSS {a['cvss']}{' KEV' if a['kev'] else ''} - upgrade to {a['fixed']}")
        meta = comps.get(name, {})
        if meta.get("license") not in policy["allowed_licenses"]:
            out.append(f"{name}: licence {meta.get('license', 'unknown')} not allowed")
        if meta.get("end_of_support") and date.fromisoformat(meta["end_of_support"]) < today:
            out.append(f"{name}: end of support {meta['end_of_support']}")
    return out


def stage_container(proj, policy, today):
    text = open(os.path.join(proj, "Dockerfile"), encoding="utf-8").read()
    base = re.search(r"^FROM\s+(\S+)", text, re.M).group(1)
    out = []
    if base not in policy["allowed_base_images"]:
        out.append(f"base image {base} not on the approved list")
    for rt, eol in policy["eol_runtimes"].items():
        if base.startswith(rt) and date.fromisoformat(eol) < today:
            out.append(f"base image {base}: runtime end of life {eol}")
    if not re.search(r"^USER\s+(?!root)\S+", text, re.M):
        out.append("container runs as root (no USER)")
    return out


def sbom(proj, comps, out_dir):
    components = [{"type": "library", "name": n, "version": v if op == "==" else f"UNPINNED ({op}{v})",
                   "purl": f"pkg:pypi/{n}@{v}" if op == "==" else f"pkg:pypi/{n}",
                   "licenses": [{"license": {"id": comps.get(n, {}).get("license", "NOASSERTION")}}],
                   "supplier": {"name": comps.get(n, {}).get("supplier", "unknown")}} for n, op, v in parse_reqs(proj)]
    doc = {"bomFormat": "CycloneDX", "specVersion": "1.5", "version": 1,
           "metadata": {"component": {"type": "application", "name": "orders-api", "version": "1.4.0"}},
           "components": components}
    path = os.path.join(out_dir, "orders-api-1.4.0.cdx.json")
    with open(path, "w", encoding="utf-8") as fh:
        json.dump(doc, fh, indent=1)
    return path


def build(proj, out_dir):
    buf = io.BytesIO()
    with tarfile.open(fileobj=buf, mode="w:gz", compresslevel=9) as tar:
        for root, _, files in sorted(os.walk(proj)):
            for f in sorted(files):
                p = os.path.join(root, f)
                data = open(p, "rb").read()
                info = tarfile.TarInfo(os.path.relpath(p, proj))
                info.size, info.mtime, info.mode = len(data), 0, 0o644
                tar.addfile(info, io.BytesIO(data))
    raw = buf.getvalue()
    raw = raw[:4] + b"\x00\x00\x00\x00" + raw[8:]  # zero the gzip timestamp for reproducible builds
    path = os.path.join(out_dir, "orders-api-1.4.0.tar.gz")
    with open(path, "wb") as fh:
        fh.write(raw)
    return path, hashlib.sha256(raw).hexdigest()


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("project")
    ap.add_argument("--policy", required=True)
    ap.add_argument("--advisories", required=True)
    ap.add_argument("--components", required=True)
    ap.add_argument("--out", required=True)
    ap.add_argument("--signing-key")
    ap.add_argument("--today", default=date.today().isoformat())
    a = ap.parse_args()
    today = date.fromisoformat(a.today)
    policy = json.load(open(a.policy, encoding="utf-8"))
    adv = json.load(open(a.advisories, encoding="utf-8"))
    comps = json.load(open(a.components, encoding="utf-8"))
    os.makedirs(a.out, exist_ok=True)
    blocking = 0
    for name, findings in [("pipeline", stage_pipeline(a.project, policy)), ("secrets", stage_secrets(a.project)),
                           ("sast", stage_sast(a.project)),
                           ("dependencies", stage_deps(a.project, policy, adv, comps, today)),
                           ("container", stage_container(a.project, policy, today))]:
        print(f"[{name}] {'PASS' if not findings else 'BLOCK'}")
        for f in findings:
            print(f"    - {f}")
        blocking += len(findings)
    print(f"[sbom] written {os.path.basename(sbom(a.project, comps, a.out))}")
    if blocking:
        print(f"RELEASE BLOCKED: {blocking} finding(s); artifact not built or signed")
        sys.exit(1)
    art, digest = build(a.project, a.out)
    print(f"[build] {os.path.basename(art)} sha256 {digest}")
    if not a.signing_key:
        print("RELEASE BLOCKED: no signing key - unsigned artifacts are never deployed")
        sys.exit(1)
    subprocess.run(["openssl", "pkeyutl", "-sign", "-rawin", "-inkey", a.signing_key, "-in", art, "-out", art + ".sig"],
                   check=True)
    print(f"[sign] {os.path.basename(art)}.sig (Ed25519)")
    with open(os.path.join(a.out, "allowlist.sha256"), "a", encoding="utf-8") as fh:
        fh.write(f"{digest}  {os.path.basename(art)}\n")
    print("RELEASE APPROVED: artifact, signature, SBOM and allow-list entry are in", a.out)


if __name__ == "__main__":
    main()
