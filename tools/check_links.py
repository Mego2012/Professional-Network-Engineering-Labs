#!/usr/bin/env python3
"""Verify every relative Markdown link and anchor in the repository.

External (http/https/mailto) links are not fetched here; they are listed with
--list-external so they can be reviewed or checked by a separate job.

Usage: python3 tools/check_links.py [paths...] [--list-external]
"""
from __future__ import annotations

import re
from pathlib import Path
from urllib.parse import unquote

from common import Reporter, anchors_for, iter_files, main_guard, rel, roots_from_argv

LINK_RE = re.compile(r"(?<!\!)\[(?:[^\]\[]|\[[^\]]*\])*\]\(\s*<?([^)\s>]+)>?(?:\s+\"[^\"]*\")?\s*\)")
IMG_RE = re.compile(r"!\[[^\]]*\]\(\s*<?([^)\s>]+)>?")
HTML_HREF_RE = re.compile(r"<a\s[^>]*href=\"([^\"]+)\"")
FENCE_RE = re.compile(r"^(\s*)(`{3,}|~{3,})")


def strip_code(markdown: str) -> str:
    """Remove fenced code blocks and inline code so example links are ignored."""
    out, in_fence, marker = [], False, ""
    for line in markdown.splitlines():
        m = FENCE_RE.match(line)
        if m:
            if not in_fence:
                in_fence, marker = True, m.group(2)[0] * len(m.group(2))
            elif line.strip().startswith(marker):
                in_fence = False
            out.append("")
            continue
        out.append("" if in_fence else re.sub(r"`[^`]*`", "", line))
    return "\n".join(out)


def run(argv: list[str]) -> int:
    rep = Reporter("links")
    list_external = "--list-external" in argv
    external: set[str] = set()
    anchor_cache: dict[Path, set[str]] = {}
    count = 0
    for md in iter_files(roots_from_argv(argv), (".md",)):
        count += 1
        text = strip_code(md.read_text(encoding="utf-8"))
        targets = LINK_RE.findall(text) + IMG_RE.findall(text) + HTML_HREF_RE.findall(text)
        for target in targets:
            if re.match(r"^[a-z][a-z0-9+.-]*:", target, re.I):
                if target.startswith(("http://", "https://")):
                    external.add(target)
                continue
            path_part, _, anchor = target.partition("#")
            path_part = unquote(path_part)
            dest = md if not path_part else (md.parent / path_part).resolve()
            if not dest.exists():
                rep.error(f"{rel(md)}: broken link -> {target}")
                continue
            if anchor and dest.is_file() and dest.suffix == ".md":
                if dest not in anchor_cache:
                    anchor_cache[dest] = anchors_for(dest.read_text(encoding="utf-8"))
                if unquote(anchor).lower() not in anchor_cache[dest]:
                    rep.error(f"{rel(md)}: missing anchor #{anchor} in {rel(dest)}")
    if list_external:
        for url in sorted(external):
            print(f"EXT   {url}")
    return rep.finish(count, "Markdown files")


if __name__ == "__main__":
    main_guard(run)
