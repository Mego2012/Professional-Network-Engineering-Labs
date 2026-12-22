#!/usr/bin/env python3
"""Validate and build the Arabic study books (books/ar/<certification-id>/).

A book is one folder per certification:

    books/ar/<certification-id>/README.md      title page, introduction, table of contents
    books/ar/<certification-id>/NN-*.md        one chapter per official domain

Every official topic (a leaf of the blueprint in certifications/<id>.yaml) gets one section that
starts with an anchor line ``<a id="topic-<topic-id>"></a>`` followed by a ``###`` heading. A section
must contain these ``####`` sub-headings, in Arabic:

    الشرح · مثال عملي · الأخطاء الشائعة · استكشاف الأعطال · نقاط مهمة للامتحان · أسئلة مراجعة ·
    اللابات وبنك الأسئلة

plus at least one diagram or table, answered review questions and exam points, and must be substantive
Arabic prose (see the constants below). The validator checks the content of each section, not only
that the file exists.

A book is COMPLETE only when every official topic has a valid section, every topic (and every
section of the optional legacy part, L*.md) is marked "reviewed" in REVIEW.md by an independent
technical review, and the appendices A1 (glossary),
A2 (command reference) and A3 (exam guide) exist with real content. The prologue (00-*.md, if
any) and each appendix also need their own "reviewed" row (ids: prologue, A1, A2, A3).

Terms that Arab engineers say in English (books/terms-en.yaml: Router, Switch, Interface, Port, Packet,
Routing Table ...) are written in English in the prose («الـ Router»), not translated or transliterated.
tools/book_terms.py --apply converts them; the validator prints the number of Arabic forms left as a
WARNING only (not an error), because some contexts are legitimate exceptions. List them with
python3 tools/book_terms.py --check.

    python3 tools/books.py            validate, print per-book progress
    python3 tools/books.py --check    same, exit 1 on any error (CI)
    python3 tools/books.py --build    also render each book to build/books/<id>.html (right-to-left)
"""
from __future__ import annotations

import argparse
import html
import re
import sys
from pathlib import Path

from common import REPO_ROOT
from questions import load_registries

BOOKS_DIR = REPO_ROOT / "books" / "ar"
BUILD_DIR = REPO_ROOT / "build" / "books"
ANCHOR = re.compile(r'^<a id="topic-([0-9][0-9A-Za-z.]*)"></a>\s*$', re.MULTILINE)
# Sections on topics removed from earlier versions of the exam live in L*.md files ("legacy" part);
# they are held to the same section rules but are not official objectives of the current exam.
LEGACY_ANCHOR = re.compile(r'^<a id="legacy-([a-z0-9][a-z0-9-]*)"></a>\s*$', re.MULTILINE)
REQUIRED_SUBSECTIONS = ["الشرح", "مثال عملي", "الأخطاء الشائعة", "استكشاف الأعطال", "نقاط مهمة للامتحان",
                        "أسئلة مراجعة", "اللابات وبنك الأسئلة"]
MIN_WORDS = 600            # words of running text per topic section, code blocks excluded
MIN_ARABIC_SHARE = 0.5     # share of letters outside code that are Arabic
MIN_REVIEW_QUESTIONS = 5   # numbered items under "أسئلة مراجعة", each with a <details> answer
MIN_EXAM_POINTS = 4        # bullet points under "نقاط مهمة للامتحان"
# Appendices every finished book needs (file name -> minimum words).
APPENDICES = {"A1-glossary.md": 800, "A2-command-reference.md": 800, "A3-exam-guide.md": 600}
REVIEW_LOG = "REVIEW.md"   # independent technical review, one row per topic: | <topic-id> | ... | reviewed |
ARABIC = re.compile(r"[؀-ۿ]")
LATIN = re.compile(r"[A-Za-z]")
CODE = re.compile(r"```.*?```", re.DOTALL)
INLINE_CODE = re.compile(r"`[^`\n]*`")


def split_sections(text: str, anchor: re.Pattern = ANCHOR) -> list[tuple[str, str]]:
    """Return (topic_id, section_text) pairs; a section runs to the next anchor or chapter heading."""
    matches = list(anchor.finditer(text))
    sections = []
    for i, m in enumerate(matches):
        end = matches[i + 1].start() if i + 1 < len(matches) else len(text)
        body = text[m.end():end]
        chapter = re.search(r"^## ", body, re.MULTILINE)
        if chapter:
            body = body[:chapter.start()]
        sections.append((m.group(1), body))
    return sections


def check_section(body: str) -> list[str]:
    problems = []
    if not re.match(r"\s*### ", body):
        problems.append("anchor must be followed by a '###' heading")
    subs = re.findall(r"^#### (.+?)\s*$", body, re.MULTILINE)
    missing = [s for s in REQUIRED_SUBSECTIONS if not any(h.startswith(s) for h in subs)]
    if missing:
        problems.append("missing sub-headings: " + ", ".join(missing))
    prose = INLINE_CODE.sub(" ", CODE.sub(" ", body))
    words = len(re.findall(r"\S+", re.sub(r"[#>*|\-]", " ", prose)))
    if words < MIN_WORDS:
        problems.append(f"only {words} words of text (minimum {MIN_WORDS})")
    arabic, latin = len(ARABIC.findall(prose)), len(LATIN.findall(prose))
    if arabic + latin and arabic / (arabic + latin) < MIN_ARABIC_SHARE:
        problems.append(f"text is {arabic / (arabic + latin):.0%} Arabic (minimum {MIN_ARABIC_SHARE:.0%})")
    review = re.search(r"^#### أسئلة مراجعة.*?$(.*?)(?=^#### |\Z)", body, re.MULTILINE | re.DOTALL)
    if review:
        asked = len(re.findall(r"^\s*\d+[.)] ", review.group(1), re.MULTILINE))
        answered = review.group(1).count("<details>")
        if asked < MIN_REVIEW_QUESTIONS or answered < asked:
            problems.append(f"'أسئلة مراجعة' needs at least {MIN_REVIEW_QUESTIONS} numbered questions, each with a "
                            f"<details> answer (found {asked} questions, {answered} answers)")
    points = re.search(r"^#### نقاط مهمة للامتحان.*?$(.*?)(?=^#### |\Z)", body, re.MULTILINE | re.DOTALL)
    if points and len(re.findall(r"^\s*[-*] ", points.group(1), re.MULTILINE)) < MIN_EXAM_POINTS:
        problems.append(f"'نقاط مهمة للامتحان' needs at least {MIN_EXAM_POINTS} bullet points")
    if "```mermaid" not in body and not re.search(r"^\|.*\|\s*$\n^\|[-:| ]+\|\s*$", body, re.MULTILINE):
        problems.append("needs at least one diagram (```mermaid) or table")
    links = re.search(r"^#### اللابات وبنك الأسئلة.*?$(.*?)(?=^#### |\Z)", body, re.MULTILINE | re.DOTALL)
    if links and not re.search(r"\]\((?!https?:)[^)]+\)", links.group(1)):
        problems.append("'اللابات وبنك الأسئلة' must link to at least one lab or question bank in the repository")
    return problems


def load_books(regs: dict, errors: list[str]) -> dict[str, dict]:
    books = {}
    if not BOOKS_DIR.is_dir():
        return books
    for folder in sorted(p for p in BOOKS_DIR.iterdir() if p.is_dir()):
        cert = folder.name
        rel = folder.relative_to(REPO_ROOT)
        if cert not in regs:
            errors.append(f"{rel}: unknown certification '{cert}'")
            continue
        if not (folder / "README.md").is_file():
            errors.append(f"{rel}: README.md (title page and table of contents) is missing")
        topics = regs[cert]["topics"]
        done: dict[str, str] = {}
        chapters = sorted(p for p in folder.glob("*.md") if p.name != "README.md")
        for chapter in chapters:
            crel = chapter.relative_to(REPO_ROOT)
            for topic, body in split_sections(chapter.read_text(encoding="utf-8")):
                where = f"{crel}: topic {topic}"
                if topic not in topics:
                    errors.append(f"{where}: not a leaf topic of {cert}")
                    continue
                if topic in done:
                    errors.append(f"{where}: duplicate section (also in {done[topic]})")
                    continue
                errors.extend(f"{where}: {p}" for p in check_section(body))
                done[topic] = str(crel)
        legacy: list[str] = []
        for part in (c for c in chapters if c.name.startswith("L")):
            prel = part.relative_to(REPO_ROOT)
            for slug, body in split_sections(part.read_text(encoding="utf-8"), LEGACY_ANCHOR):
                if slug in legacy:
                    errors.append(f"{prel}: legacy section {slug}: duplicate")
                    continue
                errors.extend(f"{prel}: legacy section {slug}: {p}" for p in check_section(body))
                legacy.append(slug)
        chapters = [c for c in chapters if not c.name.startswith("A") and c.name != REVIEW_LOG]
        reviewed = set()
        extras = {"A1": "A1-glossary.md", "A2": "A2-command-reference.md", "A3": "A3-exam-guide.md"}
        extras = {k for k, v in extras.items() if (folder / v).is_file()}
        if any(c.name.startswith("00-") for c in chapters):
            extras.add("prologue")
        extras_reviewed = set()
        log = folder / REVIEW_LOG
        if log.is_file():
            for line in log.read_text(encoding="utf-8").splitlines():
                cells = [c.strip() for c in line.strip().strip("|").split("|")]
                if len(cells) >= 3 and (cells[0] in topics or cells[0] in legacy) and cells[-1].lower() == "reviewed":
                    reviewed.add(cells[0])
                if len(cells) >= 3 and cells[0] in extras and cells[-1].lower() == "reviewed":
                    extras_reviewed.add(cells[0])
        appendix_ok = {}
        for name, minimum in APPENDICES.items():
            path = folder / name
            words = len(re.findall(r"\S+", CODE.sub(" ", path.read_text(encoding="utf-8")))) if path.is_file() else 0
            appendix_ok[name] = words >= minimum
        books[cert] = {"folder": folder, "chapters": chapters, "done": done, "topics": topics,
                       "status": regs[cert]["doc"]["status"], "reviewed": reviewed & set(done), "legacy": legacy,
                       "legacy_reviewed": reviewed & set(legacy),
                       "appendices": appendix_ok, "extras": extras, "extras_reviewed": extras_reviewed}
    return books


CSS = """
:root { --fg:#1d232a; --bg:#fff; --muted:#5b6672; --line:#d9dee3; --code:#f4f6f8; --accent:#0b6bcb; }
@media (prefers-color-scheme: dark) { :root { --fg:#e6e9ec; --bg:#15191d; --muted:#9aa5b1; --line:#2c333a;
  --code:#1f252b; --accent:#5aa9ff; } }
html { direction: rtl; } body { font-family: "Noto Naskh Arabic", "Segoe UI", Tahoma, sans-serif; line-height: 1.9;
  color: var(--fg); background: var(--bg); max-width: 52rem; margin: 0 auto; padding: 1.5rem 1rem 4rem; }
h1, h2, h3, h4 { line-height: 1.4; } h2 { border-bottom: 2px solid var(--line); padding-bottom: .3rem; margin-top: 3rem; }
a { color: var(--accent); } table { border-collapse: collapse; width: 100%; display: block; overflow-x: auto; }
th, td { border: 1px solid var(--line); padding: .4rem .6rem; }
pre, code { direction: ltr; text-align: left; unicode-bidi: isolate; font-family: Consolas, "Courier New", monospace; }
pre { background: var(--code); padding: .8rem; overflow-x: auto; border-radius: 6px; } code { background: var(--code); }
details { border: 1px solid var(--line); border-radius: 6px; padding: .4rem .8rem; margin: .4rem 0; }
.cover { text-align: center; padding: 3rem 0; border-bottom: 2px solid var(--line); }
@media print { body { max-width: none; } h2 { page-break-before: always; } a { color: inherit; } }
"""


def build(book: dict) -> Path:
    import markdown  # imported here so validation works without the package

    appendices = [book["folder"] / name for name in APPENDICES if (book["folder"] / name).is_file()]
    parts = [book["folder"] / "README.md"] + book["chapters"] + appendices
    text = "\n\n".join(p.read_text(encoding="utf-8") for p in parts if p.is_file())
    body = markdown.markdown(text, extensions=["tables", "fenced_code", "toc", "md_in_html"])
    title = re.search(r"^# (.+)$", text, re.MULTILINE)
    BUILD_DIR.mkdir(parents=True, exist_ok=True)
    out = BUILD_DIR / f"{book['folder'].name}.html"
    out.write_text(f"<!doctype html>\n<html lang=\"ar\" dir=\"rtl\"><head><meta charset=\"utf-8\">\n"
                   f"<meta name=\"viewport\" content=\"width=device-width, initial-scale=1\">\n"
                   f"<title>{html.escape(title.group(1) if title else book['folder'].name)}</title>\n"
                   f"<style>{CSS}</style></head><body>\n{body}\n</body></html>\n", encoding="utf-8")
    return out


def main(argv: list[str] | None = None) -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--check", action="store_true", help="exit 1 on any error")
    ap.add_argument("--build", action="store_true", help="render each book to build/books/<id>.html")
    args = ap.parse_args(argv)
    errors: list[str] = []
    regs = load_registries()
    books = load_books(regs, errors)
    for cert, reg in sorted(regs.items()):
        if reg["doc"]["status"] == "retired":
            continue
        if cert in books:
            b = books[cert]
            complete = (len(b["done"]) == len(b["topics"]) and b["reviewed"] == set(b["topics"])
                        and all(b["appendices"].values()) and b["legacy_reviewed"] == set(b["legacy"])
                        and b["extras_reviewed"] == b["extras"])
            print(f"{cert:34} sections={len(b['done']):4}/{len(b['topics']):<4} reviewed={len(b['reviewed']):4} "
                  f"appendices={sum(b['appendices'].values())}/{len(APPENDICES)} legacy={len(b['legacy_reviewed'])}/{len(b['legacy'])} "
                  f"extras={len(b['extras_reviewed'])}/{len(b['extras'])} reviewed "
                  f"{'COMPLETE' if complete else 'in progress'}")
        else:
            print(f"{cert:34} book not started (0/{len(reg['topics'])} topics)")
    for e in errors:
        print(f"ERROR {e}")
    if args.build and not errors:
        for b in books.values():
            print(f"built {build(b).relative_to(REPO_ROOT)}")
    try:
        import book_terms  # optional: the books validate without the term list
        left = book_terms.scan([BOOKS_DIR]) if book_terms.TERMS_FILE.is_file() else []
    except ImportError:
        left = []
    if left:
        print(f"WARNING {len(left)} Arabic form(s) of terms that stay in English (books/terms-en.yaml) "
              f"in {len({f for f, *_ in left})} file(s); list them with: python3 tools/book_terms.py --check")
    status = "FAILED" if errors else "OK"
    print(f"[books] {status}: {len(books)} book(s), {sum(len(b['done']) for b in books.values())} topic section(s), "
          f"{len(errors)} error(s)")
    return 1 if errors and (args.check or args.build) else 0


if __name__ == "__main__":
    sys.exit(main())
