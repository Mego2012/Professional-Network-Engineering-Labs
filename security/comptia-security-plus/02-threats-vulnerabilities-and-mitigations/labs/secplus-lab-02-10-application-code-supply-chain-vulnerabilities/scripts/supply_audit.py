#!/usr/bin/env python3
"""Audit supply-chain, repository, object-storage and identity-provider configuration for lab 02-10 (stdlib + git).

Usage: python3 supply_audit.py ../data
"""
from __future__ import annotations

import json
import re
import subprocess
import sys
import tempfile
from pathlib import Path

SECRET_RE = re.compile(r"(?i)(api[_-]?key|secret|password|token)\s*=\s*['\"][^'\"]{8,}['\"]")


def deps(d: Path) -> None:
    idx = json.loads((d / "package-index.json").read_text())
    for line in (d / "requirements.txt").read_text().splitlines():
        if not line.strip() or line.startswith("#"):
            continue
        name = re.split(r"[=<>]", line)[0].strip()
        meta = idx["packages"].get(name, {})
        if "==" not in line:
            print(f"[2.3.i supply chain] {name}: not pinned ('{line.strip()}') - builds are not reproducible")
        if "--hash" not in line:
            print(f"[2.3.i supply chain] {name}: no hash pinning - a tampered package would be installed")
        close = [p for p in idx["packages"] if p != name and len(p) == len(name) and sorted(p) == sorted(name)]
        if close and meta.get("first_published", "") > "2026":
            print(f"[2.3.i supply chain] {name}: probable TYPOSQUAT of '{close[0]}' (published {meta['first_published']}, install script)")
        if name in idx["internal_packages"]:
            print(f"[2.3.i supply chain] {name}: internal name also on the PUBLIC index at {meta['latest']} "
                  "(dependency confusion - pin to the private index)")


def update(d: Path) -> None:
    m = json.loads((d / "update-manifest.json").read_text())
    if m["sha256"] != m["downloaded_sha256"]:
        print(f"[2.4.f malicious update] {m['product']} {m['version']}: downloaded hash differs from manifest - do NOT install")
    if m["signature_key_id"] not in m["trusted_key_ids"]:
        print(f"[2.4.f malicious update] signed with '{m['signature_key_id']}', trusted keys are {m['trusted_key_ids']} "
              "(a 'valid' signature from an untrusted or retired key is not enough)")


def repo_history() -> None:
    with tempfile.TemporaryDirectory() as t:
        def git(*a: str) -> str:
            return subprocess.run(["git", "-C", t, *a], check=True, capture_output=True, text=True).stdout  # noqa: S603,S607
        git("init", "-q")
        git("config", "user.email", "dev@corp.example.com")
        git("config", "user.name", "dev")
        p = Path(t, "settings.py")
        p.write_text('API_KEY = "sk-example-hardcoded-lab-key-0001"\n')
        git("add", ".")
        git("commit", "-qm", "initial settings")
        p.write_text('import os\nAPI_KEY = os.environ["LAB_API_KEY"]\n')
        git("commit", "-qam", "remove secret")
        print(f"[2.4.t public repositories] current tree clean: {not SECRET_RE.search(p.read_text())}")
        for line in git("log", "-p", "--all").splitlines():
            if line.startswith("+") and SECRET_RE.search(line):
                print(f"[2.4.t public repositories] secret still in history: {line[:60]} -> rotate the key, then purge history")


def buckets(d: Path) -> None:
    for name, b in json.loads((d / "bucket-policies.json").read_text())["buckets"].items():
        public = any(s.get("Principal") == "*" and s["Effect"] == "Allow" for s in b["policy"]["Statement"])
        if public and not b["intended_public"]:
            acts = sorted({a for s in b["policy"]["Statement"] for a in s["Action"]})
            print(f"[2.4.u public object storage] {name}: anonymous {acts} on a private bucket; block public access is off")
        if not b.get("versioning", True) and not b.get("object_lock", True):
            print(f"[2.4.u public object storage] {name}: no versioning/object lock - deletion or ransomware is unrecoverable")


def idp(d: Path) -> None:
    c = json.loads((d / "oidc-client.json").read_text())
    checks = [("implicit" in c["grant_types"], "implicit grant enabled (tokens in browser URL)"),
              (not c["pkce_required"], "PKCE not required for the authorization-code flow"),
              (any("*" in u for u in c["redirect_uris"]), "wildcard redirect URI (token theft via attacker domain)"),
              ("none" in c["accepted_algorithms"], "alg 'none' accepted"),
              (not c["validate_audience"], "audience not validated (tokens for other apps accepted)"),
              (c["token_lifetime_minutes"] > 60, f"token lifetime {c['token_lifetime_minutes']} min"),
              (not c["admin_mfa_required"], "MFA not required for IdP administrators")]
    for bad, msg in checks:
        if bad:
            print(f"[2.4.q identity providers] {c['client_id']}: {msg}")


if __name__ == "__main__":
    data = Path(sys.argv[1] if len(sys.argv) > 1 else "../data")
    deps(data)
    update(data)
    repo_history()
    buckets(data)
    idp(data)
