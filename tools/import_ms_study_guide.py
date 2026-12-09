#!/usr/bin/env python3
"""Convert an official Microsoft Learn exam study guide (HTML) into a certification registry YAML.

  curl -L -o az-802.html https://learn.microsoft.com/en-us/credentials/certifications/resources/study-guides/az-802
  python3 tools/import_ms_study_guide.py az-802.html --id az-802 --certification "Windows Server Administrator Associate" \\
      --exam "AZ-802" --version current --status current --url <study guide url> --track windows-server

Structure of "Skills measured": a heading with a percentage range is a domain (functional group),
the headings under it are objectives (subdomains), and each bullet is a topic.
Existing `modules:` mappings are preserved with --merge.
"""
from __future__ import annotations

import argparse
import datetime as dt
import html
import re
import sys
from pathlib import Path

import yaml

from import_cisco_blueprint import merge_modules

WEIGHT = re.compile(r"^(.*?)\s*\((\d+)\s*[–-]\s*(\d+)\s*%\)$")


def parse(page: str) -> tuple[list[dict], str]:
    m = re.search(r"Skills measured(.*?)(Study resources|Change log|</main>)", page, re.S)
    body = m.group(1) if m else page
    asof = re.search(r"as of ([A-Z][a-z]+ \d{1,2}, \d{4})", page)
    body = re.sub(r"<(h2|h3|h4)[^>]*>", "\n## ", body)
    body = re.sub(r"<li[^>]*>", "\n- ", body)
    body = html.unescape(re.sub(r"<[^>]+>", " ", body))
    lines: list[str] = []
    for raw in body.splitlines():
        line = re.sub(r"\s+", " ", raw).strip()
        if not line:
            continue
        if line.startswith(("## ", "- ")) or not lines:
            lines.append(line)
        else:
            lines[-1] += " " + line            # wrapped text
    lines = [re.sub(r"\s*#+\s*$", "", ln) if ln.startswith("- ") else ln for ln in lines]
    domains: list[dict] = []
    in_glance = False
    for line in lines:
        if line.startswith("## "):
            title = line[3:].strip()
            if title.lower().startswith(("skills at a glance", "audience profile")):
                in_glance = title.lower().startswith("skills at a glance")
                continue
            w = WEIGHT.match(title)
            if w:
                in_glance = False
                n = len(domains) + 1
                domains.append({"id": f"{n}.0", "title": w.group(1).strip(),
                                "weight": (int(w.group(2)) + int(w.group(3))) / 2,
                                "weight_range": f"{w.group(2)}-{w.group(3)}%", "objectives": []})
            elif domains and not in_glance:
                d = domains[-1]
                d["objectives"].append({"id": f"{d['id'][:-2]}.{len(d['objectives']) + 1}", "text": title})
        elif line.startswith("- ") and domains and not in_glance and domains[-1]["objectives"]:
            obj = domains[-1]["objectives"][-1]
            obj.setdefault("topics", []).append({"id": f"{obj['id']}.{chr(ord('a') + len(obj.get('topics', [])))}",
                                                 "text": line[2:].strip()})
    for d in domains:
        d.pop("weight_range", None)
    return domains, asof.group(1) if asof else ""


def main(argv: list[str] | None = None) -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("html", type=Path)
    for opt in ("id", "certification", "exam", "version", "url", "track"):
        ap.add_argument(f"--{opt}", required=True)
    ap.add_argument("--status", default="current", choices=["current", "upcoming", "retired"])
    ap.add_argument("--valid-until")
    ap.add_argument("--merge", type=Path)
    args = ap.parse_args(argv)
    domains, asof = parse(args.html.read_text(encoding="utf-8", errors="replace"))
    if not domains:
        print("no skills found", file=sys.stderr)
        return 1
    if args.merge and args.merge.is_file():
        merge_modules(domains, yaml.safe_load(args.merge.read_text(encoding="utf-8")))
    doc = {"id": args.id, "vendor": "Microsoft", "certification": args.certification, "exam": args.exam,
           "version": args.version + (f" (skills as of {asof})" if asof else ""), "status": args.status}
    if args.valid_until:
        doc["valid_until"] = args.valid_until
    doc.update({"source": {"url": args.url, "retrieved": dt.date.today().isoformat(),
                           "note": "Skills copied from the official Microsoft Learn study guide. Weights are the midpoint of the published range."},
                "tracks": [args.track], "coverage_claim": "in-progress", "domains": domains})
    sys.stdout.write(yaml.safe_dump(doc, sort_keys=False, allow_unicode=True, width=200))
    return 0


if __name__ == "__main__":
    sys.exit(main())
