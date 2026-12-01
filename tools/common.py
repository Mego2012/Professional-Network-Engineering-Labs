"""Shared helpers for the repository validators (standard library + PyYAML)."""
from __future__ import annotations

import os
import re
import sys
from pathlib import Path
from typing import Iterable, Iterator

REPO_ROOT = Path(__file__).resolve().parent.parent
SKIP_DIRS = {".git", "node_modules", ".venv", "venv", "__pycache__", ".ruff_cache", ".pytest_cache"}


def iter_files(roots: Iterable[Path], suffixes: tuple[str, ...] | None = None) -> Iterator[Path]:
    """Yield files under the given roots, skipping VCS and cache directories."""
    for root in roots:
        root = root.resolve()
        if root.is_file():
            if suffixes is None or root.suffix.lower() in suffixes:
                yield root
            continue
        for dirpath, dirnames, filenames in os.walk(root):
            dirnames[:] = sorted(d for d in dirnames if d not in SKIP_DIRS)
            for name in sorted(filenames):
                path = Path(dirpath) / name
                if suffixes is None or path.suffix.lower() in suffixes:
                    yield path


def roots_from_argv(argv: list[str]) -> list[Path]:
    """Return paths given on the command line, or the repository root."""
    paths = [Path(a) for a in argv if not a.startswith("-")]
    return paths or [REPO_ROOT]


def rel(path: Path) -> str:
    try:
        return str(path.resolve().relative_to(REPO_ROOT))
    except ValueError:
        return str(path)


def headings(markdown: str) -> list[tuple[int, str]]:
    """Return (level, text) for ATX headings outside fenced code blocks."""
    result: list[tuple[int, str]] = []
    in_fence = False
    fence_marker = ""
    for line in markdown.splitlines():
        stripped = line.lstrip()
        m = re.match(r"^(`{3,}|~{3,})", stripped)
        if m:
            marker = m.group(1)
            if not in_fence:
                in_fence, fence_marker = True, marker[0] * len(marker)
            elif stripped.startswith(fence_marker):
                in_fence = False
            continue
        if in_fence:
            continue
        h = re.match(r"^(#{1,6})\s+(.*?)\s*#*\s*$", line)
        if h:
            result.append((len(h.group(1)), h.group(2).strip()))
    return result


def github_slug(text: str) -> str:
    """Approximate GitHub's heading anchor algorithm."""
    text = re.sub(r"<[^>]+>", "", text)          # strip inline HTML
    text = re.sub(r"!?\[([^\]]*)\]\([^)]*\)", r"\1", text)  # links -> text
    text = text.replace("`", "").strip().lower()
    text = re.sub(r"[^\w\- ]", "", text, flags=re.UNICODE)
    return text.replace(" ", "-")


def anchors_for(markdown: str) -> set[str]:
    seen: dict[str, int] = {}
    anchors: set[str] = set()
    for _, text in headings(markdown):
        slug = github_slug(text)
        if slug in seen:
            seen[slug] += 1
            anchors.add(f"{slug}-{seen[slug]}")
        else:
            seen[slug] = 0
            anchors.add(slug)
    # explicit HTML anchors
    anchors.update(re.findall(r"<a\s+(?:name|id)=\"([^\"]+)\"", markdown))
    return anchors


class Reporter:
    def __init__(self, name: str) -> None:
        self.name = name
        self.errors: list[str] = []
        self.warnings: list[str] = []

    def error(self, msg: str) -> None:
        self.errors.append(msg)

    def warn(self, msg: str) -> None:
        self.warnings.append(msg)

    def finish(self, checked: int, unit: str) -> int:
        for w in self.warnings:
            print(f"WARN  {w}")
        for e in self.errors:
            print(f"ERROR {e}")
        status = "FAILED" if self.errors else "OK"
        print(f"[{self.name}] {status}: {checked} {unit} checked, "
              f"{len(self.errors)} error(s), {len(self.warnings)} warning(s)")
        return 1 if self.errors else 0


def main_guard(func) -> None:  # pragma: no cover - thin wrapper
    sys.exit(func(sys.argv[1:]))
