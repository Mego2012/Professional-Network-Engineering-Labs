#!/usr/bin/env python3
"""Keep English the technical terms that Arab engineers say in English (books/terms-en.yaml).

The Arabic study books write terms such as Router, Switch, Interface, Port, Packet or Routing Table in
Latin letters: «الـ Router» and «الـ Interface المعطلة», not «الراوتر» or «الواجهة المعطلة». This tool
converts the Arabic forms listed in books/terms-en.yaml in the PROSE of the books only. It never touches
fenced code or mermaid blocks, inline code, link targets, HTML tags (anchors, <details>), heading lines,
or the table rows of A1-glossary.md (the glossary keeps the Arabic meaning beside each English term).
REVIEW.md files are skipped.

Rules: clitics are kept («والراوتر» → «والـ Router», «بالراوتر» → «بالـ Router», «للراوتر» → «للـ Router»,
«وراوتر» → «وRouter», «براوتر» → «بـ Router»); plurals become English plurals («الراوترات» → «الـ Routers»);
a pair «عربي (English)» becomes the English alone («الشبكة المحلية الافتراضية (VLAN)» → «الـ VLAN»);
an indefinite term followed by an acronym is turned round («خادم DHCP» → «DHCP Server»).

    python3 tools/book_terms.py --apply [paths...]   convert the files in place (default: books/ar)
    python3 tools/book_terms.py --check [paths...]   list the Arabic forms left, exit 1 if any
    python3 tools/book_terms.py --diff [paths...]    print the changed lines without writing
"""
from __future__ import annotations

import argparse
import re
import sys
from dataclasses import dataclass, field
from pathlib import Path

import yaml

REPO_ROOT = Path(__file__).resolve().parent.parent
TERMS_FILE = REPO_ROOT / "books" / "terms-en.yaml"
KEEP_FILE = REPO_ROOT / "books" / "terms-keep.yaml"
BOOKS_DIR = REPO_ROOT / "books" / "ar"

AR_LETTER = "\u0621-\u063a\u0641-\u064a\u0671-\u06d3"
DIACRITICS = "\u064b-\u0652\u0670"
TATWEEL = "\u0640"
TOKEN = re.compile(rf"[{AR_LETTER}{TATWEEL}][{AR_LETTER}{DIACRITICS}{TATWEEL}]*|[A-Za-z][A-Za-z0-9.+/-]*[A-Za-z0-9]|[A-Za-z]")
STRIP = re.compile(f"[{DIACRITICS}{TATWEEL}]")
ARABIC_ANY = re.compile(r"[\u0600-\u06ff]")
# Regions that are never converted (inline elements; fenced blocks, headings and glossary rows are whole lines).
PROTECTED = re.compile(r"``[^`\n]+``|`[^`\n]*`|\]\([^)\n]*\)|<[^<>\n]+>|https?://\S+")
FENCE = re.compile(r"^\s*(`{3,}|~{3,})")
ACRONYM = re.compile(r"(?:[A-Z]{2,}[A-Z0-9]*(?:v\d)?|IPv[46])")
NEXT_WORD = re.compile(r" ([A-Za-z][A-Za-z0-9-]*)(?=$|[\s.,:;،؛)!?*])")
PAIR = re.compile(r"(\*\*|\*)? ?\(([^()\n]{1,80})\)")
ADJ_PAIR = re.compile(rf" ([{AR_LETTER}][{AR_LETTER}{DIACRITICS}]*)(\*\*|\*)? ?\(([A-Za-z0-9][^()\n]{{0,60}})\)")

# clitic letters -> (definite output prefix, indefinite output prefix)
CLITICS = {"": ("الـ ", ""), "و": ("والـ ", "و"), "ف": ("فالـ ", "فـ "), "ب": ("بالـ ", "بـ "),
           "ل": ("للـ ", "لـ "), "ك": ("كالـ ", "كـ "), "وب": ("وبالـ ", "وبـ "), "ول": ("وللـ ", "ولـ "),
           "فب": ("فبالـ ", "فبـ "), "فل": ("فللـ ", "فلـ "), "وك": ("وكالـ ", "وكـ ")}
NO_TANWEEN_END = ("ة", "ى", "ا", "ء", "ي", "و")


@dataclass
class Term:
    en: str
    plural: str
    aliases: list[str]
    exclude: list[re.Pattern]
    books: list[str]
    skip_books: list[str]
    reorder: bool
    context: re.Pattern | None = None

    def applies(self, book: str | None) -> bool:
        if self.books and book not in self.books:
            return False
        return not (book and book in self.skip_books)

    def names(self) -> set[str]:
        return {n.lower() for n in [self.en, self.plural, *self.aliases]}


@dataclass
class Form:
    term: Term
    number: str        # "sg", "pl" or "dual"
    definite: bool
    clitic: str
    source: str        # the Arabic form as written in terms-en.yaml
    nominative: bool = False


@dataclass
class Lexicon:
    terms: list[Term]
    forms: dict[str, list[Form]] = field(default_factory=dict)
    max_words: int = 1
    reorder_words: set[str] = field(default_factory=set)

    def candidates(self, key: str, book: str | None) -> list[Form]:
        return [f for f in self.forms.get(key, ()) if f.term.applies(book)]


def strip(word: str) -> str:
    return STRIP.sub("", word)


def _is_definite(form: str) -> bool:
    return any(w.startswith("ال") for w in form.split())


def _surfaces(form: str, tanween: bool) -> list[tuple[str, bool, str]]:
    """Return (surface, definite, clitic) for a form and its clitic variants."""
    form = strip(form)
    out = []
    words = form.split()
    if words[0].startswith("ال"):
        for c in CLITICS:
            if c.endswith("ل"):
                out.append((c + "ل" + form[2:], True, c))
            else:
                out.append((c + form, True, c))
        return out
    definite = _is_definite(form)
    for c in CLITICS:
        out.append((c + form, definite, c))
    if len(words) == 1 and ARABIC_ANY.search(form):
        out.extend(_surfaces("ال" + form, False))
        if tanween and not form.endswith(NO_TANWEEN_END):
            out.extend((c + form + "ا", False, c) for c in CLITICS)
    return out


def load_lexicon(path: Path = TERMS_FILE) -> Lexicon:
    data = yaml.safe_load(path.read_text(encoding="utf-8"))
    lex = Lexicon(terms=[], reorder_words=set(data.get("reorder_words", [])))
    for entry in data["terms"]:
        term = Term(en=entry["en"], plural=entry.get("plural", entry["en"]), aliases=entry.get("aliases", []),
                    exclude=[re.compile(x) for x in entry.get("exclude", [])], books=entry.get("books", []),
                    skip_books=entry.get("skip_books", []), reorder=not entry.get("no_reorder", False),
                    context=re.compile(entry["context"]) if entry.get("context") else None)
        lex.terms.append(term)
        tanween = not entry.get("no_tanween", False)
        for number, key in (("sg", "ar"), ("pl", "ar_plural"), ("dual", "ar_dual")):
            for form in entry.get(key, []):
                for surface, definite, clitic in _surfaces(form, tanween and number == "sg"):
                    nominative = number == "dual" and strip(form).split()[0].endswith("ان")
                    f = Form(term, number, definite, clitic, form, nominative)
                    bucket = lex.forms.setdefault(surface, [])
                    # a definite reading wins over an identical indefinite surface («للقطة»)
                    if not any(b.term is term for b in bucket):
                        bucket.append(f)
                    elif definite:
                        bucket[:] = [f if b.term is term else b for b in bucket]
                    lex.max_words = max(lex.max_words, len(surface.split()))
    return lex


def book_of(path: Path) -> str | None:
    parts = path.resolve().parts
    if "ar" in parts:
        i = len(parts) - 1 - parts[::-1].index("ar")
        if i + 1 < len(parts) - 1:
            return parts[i + 1]
    return None


def _render(form: Form, english: str | None = None) -> str:
    term = form.term
    word = english or (term.en if form.number == "sg" else term.plural)
    def_prefix, indef_prefix = CLITICS[form.clitic]
    if form.number == "dual" and english is None:
        two = "الاثنان" if form.nominative else "الاثنين"
        if form.definite:
            return f"{def_prefix}{term.plural} {two}"
        return f"{form.clitic}{two[2:]} من الـ {term.plural}"
    return (def_prefix if form.definite else indef_prefix) + word


def _pair_matches(term: Term, content: str) -> bool:
    content = content.strip()
    if not content or ARABIC_ANY.search(content) or not re.match(r"[A-Za-z]", content):
        return False
    low = content.lower().rstrip(".")
    names = term.names()
    # only the same term: «معرف المنفذ (Port ID)» must not lose «معرف»
    return low in names or low.rstrip("s") in names or (low.endswith("es") and low[:-2] in names)


def _adjective_pair(form: Form, adjective: str, content: str) -> bool:
    """True when «term adjective (English)» names the term with its adjective, e.g. «4-Way Handshake»."""
    if ARABIC_ANY.search(content) or len(content.split()) > 4 or strip(adjective).startswith("ال") != form.definite:
        return False
    low = content.strip().lower()
    return any(low.endswith(" " + n) or low.endswith("-" + n) for n in form.term.names())


def convert_segment(text: str, lex: Lexicon, book: str | None, found: list | None = None, line: str = "") -> str:
    """Convert one prose segment (no code, links or tags inside); `line` is the whole line, for term contexts."""
    tokens = list(TOKEN.finditer(text))
    out, pos, i = [], 0, 0
    excl_cache: dict[int, list[tuple[int, int]]] = {}

    def excluded(term: Term, start: int, end: int) -> bool:
        spans = excl_cache.get(id(term))
        if spans is None:
            spans = [m.span() for rx in term.exclude for m in rx.finditer(text)]
            excl_cache[id(term)] = spans
        return any(s < end and start < e for s, e in spans)

    while i < len(tokens):
        hit = None
        for n in range(min(lex.max_words, len(tokens) - i), 0, -1):
            group = tokens[i:i + n]
            if any(text[a.end():b.start()] != " " for a, b in zip(group, group[1:], strict=False)):
                continue
            key = " ".join(strip(t.group()) for t in group)
            for form in lex.candidates(key, book):
                if form.term.context and not form.term.context.search(line or text):
                    continue
                if not excluded(form.term, group[0].start(), group[-1].end()):
                    hit = (n, form)
                break
            if hit:
                break
        if not hit:
            i += 1
            continue
        n, form = hit
        start, end = tokens[i].start(), tokens[i + n - 1].end()
        rest = text[end:]
        replacement, consumed = None, 0
        pair = PAIR.match(rest)
        adj = ADJ_PAIR.match(rest)
        if pair and _pair_matches(form.term, pair.group(2)):
            replacement = _render(form, pair.group(2).strip()) + (pair.group(1) or "")
            consumed = pair.end()
        elif adj and form.number != "dual" and _adjective_pair(form, adj.group(1), adj.group(3)):
            # «المصافحة الرباعية (4-Way Handshake)» -> «الـ 4-Way Handshake»
            replacement = _render(form, adj.group(3).strip()) + (adj.group(2) or "")
            consumed = adj.end()
        elif not form.definite and form.number != "dual" and form.term.reorder:
            acr = NEXT_WORD.match(rest)
            if (acr and acr.group(1) != "VLAN" and (ACRONYM.fullmatch(acr.group(1)) or acr.group(1) in lex.reorder_words)
                    and not re.match(r" [\dA-Za-z(]", rest[acr.end():])):
                word = form.term.en if form.number == "sg" else form.term.plural
                replacement = CLITICS[form.clitic][1] + f"{acr.group(1)} {word}"
                consumed = acr.end()
        if replacement is None:
            replacement = _render(form)
        if found is not None:
            found.append((start, text[start:end], replacement))
        out.append(text[pos:start])
        out.append(replacement)
        pos = end + consumed
        while i < len(tokens) and tokens[i].start() < pos:
            i += 1
    out.append(text[pos:])
    result = "".join(out)
    # «Router (الـ Router)» or «Router (Router)» left by the conversion -> «Router»
    return re.sub(r"(?<![A-Za-z])([A-Za-z][A-Za-z0-9 ./+-]{0,40}?) \((?:الـ )?\1\)", r"\1", result, flags=re.I)


def convert_line(line: str, lex: Lexicon, book: str | None, found: list | None = None) -> str:
    out, pos = [], 0
    for m in PROTECTED.finditer(line):
        out.append(convert_segment(line[pos:m.start()], lex, book, found, line))
        out.append(m.group())
        pos = m.end()
    out.append(convert_segment(line[pos:], lex, book, found, line))
    return "".join(out)


def load_keep(path: Path = KEEP_FILE) -> dict[str, list[str]]:
    """Lines reviewed by an editor where the Arabic word is meant in another sense (books/terms-keep.yaml)."""
    if not path.exists():
        return {}
    data = yaml.safe_load(path.read_text(encoding="utf-8")) or {}
    return {k: [str(x) for x in v or []] for k, v in data.items()}


def convert_text(text: str, lex: Lexicon, book: str | None = None, glossary: bool = False,
                 report: list | None = None, keep: list[str] | None = None) -> str:
    """Convert a whole Markdown file. `report` collects (line number, Arabic form, replacement).
    A line that contains one of the `keep` snippets is left as it is."""
    keep = keep or []
    lines = text.split("\n")
    fence = None
    for n, line in enumerate(lines):
        m = FENCE.match(line)
        if fence:
            if m and m.group(1)[0] == fence[0] and len(m.group(1)) >= len(fence):
                fence = None
            continue
        if m:
            fence = m.group(1)
            continue
        stripped = line.lstrip()
        # headings, topic checklists that repeat the section titles, and glossary rows stay as written
        if stripped.startswith(("#", "- ☐", "- [ ]", "- [x]")) or (glossary and stripped.startswith("|")):
            continue
        if any(k in line for k in keep):
            continue
        found: list = []
        lines[n] = convert_line(line, lex, book, found)
        if report is not None:
            report.extend((n + 1, arabic, english) for _, arabic, english in found)
    return "\n".join(lines)


def iter_markdown(paths: list[Path]) -> list[Path]:
    files: list[Path] = []
    for p in paths:
        if p.is_file() and p.suffix == ".md":
            files.append(p)
        elif p.is_dir():
            files.extend(sorted(p.rglob("*.md")))
    return [f for f in files if f.name != "REVIEW.md"]


def scan(paths: list[Path], lex: Lexicon | None = None) -> list[tuple[Path, int, str, str]]:
    """Return (file, line, Arabic form, English replacement) for every listed form left in the prose."""
    lex = lex or load_lexicon()
    keep = load_keep()
    hits = []
    for f in iter_markdown(paths):
        report: list = []
        convert_text(f.read_text(encoding="utf-8"), lex, book_of(f), f.name.startswith("A1-"), report,
                     keep.get(_rel(f), []))
        hits.extend((f, line, ar, en) for line, ar, en in report)
    return hits


def _rel(path: Path) -> str:
    try:
        return str(path.resolve().relative_to(REPO_ROOT))
    except ValueError:
        return str(path)


def main(argv: list[str] | None = None) -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    mode = ap.add_mutually_exclusive_group(required=True)
    mode.add_argument("--apply", action="store_true", help="convert the files in place")
    mode.add_argument("--check", action="store_true", help="list Arabic forms left in the prose, exit 1 if any")
    mode.add_argument("--diff", action="store_true", help="print changed lines without writing")
    ap.add_argument("paths", nargs="*", type=Path, help="files or folders (default: books/ar)")
    args = ap.parse_args(argv)
    lex = load_lexicon()
    keep = load_keep()
    paths = args.paths or [BOOKS_DIR]
    if args.check:
        hits = scan(paths, lex)
        for f, line, ar, en in hits:
            print(f"{_rel(f)}:{line}: «{ar}» → «{en}»")
        print(f"[book-terms] {'FAILED' if hits else 'OK'}: {len(hits)} Arabic form(s) of English terms left")
        return 1 if hits else 0
    total = 0
    for f in iter_markdown(paths):
        old = f.read_text(encoding="utf-8")
        report: list = []
        new = convert_text(old, lex, book_of(f), f.name.startswith("A1-"), report, keep.get(_rel(f), []))
        total += len(report)
        if new == old:
            continue
        if args.diff:
            for a, b in zip(old.split("\n"), new.split("\n"), strict=True):
                if a != b:
                    print(f"- {a}\n+ {b}")
        else:
            f.write_text(new, encoding="utf-8")
        print(f"{_rel(f)}: {len(report)} replacement(s)")
    print(f"[book-terms] {total} replacement(s)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
