#!/usr/bin/env python3
"""Typeset each Arabic study book (books/ar/<cert-id>/) as a professional, print-ready PDF.

    python3 tools/book_pdf.py                      # every book -> build/books/<id>.pdf
    python3 tools/book_pdf.py ccna-200-301-v1.1    # one book
    python3 tools/book_pdf.py --html-only          # only write the print HTML (no Chromium)

One-time setup (fonts, diagram renderer and page layout engine, all open source):

    npm --prefix tools/book-pdf install

What the PDF contains
- a designed cover, an information page that states the honest review status, a guide to the
  coloured study boxes, and a table of contents with real page numbers;
- for every chapter (one per official exam domain) an opener page with the domain weight and the
  list of objectives, then one unit per official objective. Each sub-heading of a unit becomes a
  coloured box (example, common mistakes, troubleshooting, exam points, review questions, labs);
- review-question answers are moved to an answer key at the end of each chapter so the reader can
  test themselves first;
- Mermaid diagrams are rendered, links to labs and question banks point at the GitHub repository,
  cross-references inside the book become page references;
- the appendices (glossary, command reference, exam guide), then the mock exams of
  questions/<cert-id>/_exam.yaml (original practice questions, answer key with explanations after each form).

Layout is done by Paged.js inside Playwright's Chromium (preinstalled or `npx playwright install
chromium`), fonts are IBM Plex Sans Arabic and JetBrains Mono (SIL Open Font License).
"""
from __future__ import annotations

import argparse
import datetime
import html
import re
import subprocess
import sys
from pathlib import Path

from common import REPO_ROOT
from questions import load_registries

import books as bk

PDF_TOOL = REPO_ROOT / "tools" / "book-pdf"
NODE_MODULES = PDF_TOOL / "node_modules"
REPO_URL = "https://github.com/Mego2012/Professional-Network-Engineering-Labs"
BLOB_URL = REPO_URL + "/blob/main/"

BOXES = {
    "الشرح": ("explain", "book"),
    "مثال عملي": ("example", "terminal"),
    "الأخطاء الشائعة": ("pitfalls", "alert"),
    "استكشاف الأعطال": ("troubleshoot", "wrench"),
    "نقاط مهمة للامتحان": ("exam", "star"),
    "أسئلة مراجعة": ("quiz", "question"),
    "اللابات وبنك الأسئلة": ("labs", "flask"),
}
BOX_HELP = {
    "explain": "الشرح النظري للموضوع: المفاهيم وطريقة العمل والقيم الافتراضية.",
    "example": "مثال تطبيقي: أوامر ومخرجات أو حسابات أو جدول تصميم تتابعه خطوة بخطوة.",
    "pitfalls": "الأخطاء التي يقع فيها الدارسون والمهندسون، وكيف تتجنبها.",
    "troubleshoot": "خطوات منهجية لتشخيص الأعطال المرتبطة بالموضوع وأوامر التحقق.",
    "exam": "خلاصة ما يُرجّح أن يُختبر: قيم وأرقام وفروق يجب حفظها.",
    "quiz": "أسئلة لاختبار فهمك، وإجاباتها في مفتاح الإجابات بنهاية الفصل.",
    "labs": "اللابات العملية المرتبطة بالموضوع وبنك الأسئلة ووحدة الشرح في المستودع.",
}
ICONS = {
    "book": '<path d="M4 5.5A2.5 2.5 0 0 1 6.5 3H20v15H6.5A2.5 2.5 0 0 0 4 20.5z"/><path d="M4 20.5A2.5 2.5 0 0 0 6.5 23H20v-5"/>',
    "terminal": '<rect x="2" y="4" width="20" height="16" rx="2"/><path d="m6 9 3 3-3 3"/><path d="M12 15h6"/>',
    "alert": '<path d="M12 3 2 21h20z"/><path d="M12 10v5"/><path d="M12 18h.01"/>',
    "wrench": '<path d="M14.7 6.3a4 4 0 0 0 5 5L22 14l-8 8-2.3-2.3a4 4 0 0 0-5-5L4 12l2.3-2.3a4 4 0 0 0 5-5L14 2z"/>',
    "star": '<path d="m12 2 3.1 6.3 6.9 1-5 4.9 1.2 6.8L12 17.8 5.8 21l1.2-6.8-5-4.9 6.9-1z"/>',
    "question": '<circle cx="12" cy="12" r="10"/><path d="M9.1 9a3 3 0 0 1 5.8 1c0 2-3 3-3 3"/><path d="M12 17h.01"/>',
    "flask": '<path d="M9 2h6"/><path d="M10 2v6L4 19a2 2 0 0 0 1.8 3h12.4a2 2 0 0 0 1.8-3L14 8V2"/><path d="M7 15h10"/>',
}


def icon(name: str) -> str:
    return (f'<svg class="icon" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" '
            f'stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">{ICONS[name]}</svg>')


def split_title(text: str) -> tuple[str, str, str]:
    """'1.6 — عربي (English (x))' -> ('1.6', 'عربي', 'English (x)'); tolerant of missing parts."""
    text = text.strip()
    num, _, rest = text.partition("—")
    if not rest:
        num, rest = "", text
    rest = rest.strip()
    english = ""
    if rest.endswith(")"):
        depth = 0
        for i in range(len(rest) - 1, -1, -1):
            depth += {")": 1, "(": -1}.get(rest[i], 0)
            if depth == 0:
                english, rest = rest[i + 1:-1].strip(), rest[:i].strip()
                break
    return num.strip(), rest, english


def md_to_soup(text: str):
    import markdown
    from bs4 import BeautifulSoup

    body = markdown.markdown(text, extensions=["tables", "fenced_code", "md_in_html", "sane_lists"])
    soup = BeautifulSoup(body, "html.parser")
    # GitHub tables need "\|" for a literal pipe inside inline code; python-markdown keeps the backslash.
    for code in soup.select("td code, th code"):
        if "\\|" in code.get_text():
            code.string = code.get_text().replace("\\|", "|")
    return soup


def fix_links(soup, book_folder: Path, chapter_files: set[str]) -> None:
    for a in soup.find_all("a", href=True):
        href = a["href"]
        if href.startswith(("http://", "https://", "mailto:")):
            a["class"] = a.get("class", []) + ["ext"]
            continue
        if href.startswith("#"):
            a["class"] = a.get("class", []) + ["xref"]
            continue
        path, _, frag = href.partition("#")
        if path in chapter_files or (path and (book_folder / path).resolve().parent == book_folder.resolve()
                                     and Path(path).name in chapter_files):
            a["href"] = f"#{frag}" if frag else f"#file-{Path(path).stem}"
            a["class"] = a.get("class", []) + ["xref"]
            continue
        target = (book_folder / path).resolve()
        try:
            rel = target.relative_to(REPO_ROOT).as_posix()
        except ValueError:
            continue
        a["href"] = BLOB_URL + rel + (f"#{frag}" if frag else "")
        a["class"] = a.get("class", []) + ["ext"]


def polish(soup) -> None:
    """Typographic touches shared by every part of the book."""
    for code in soup.select("pre > code"):
        lang = next((c[len("language-"):] for c in code.get("class", []) if c.startswith("language-")), "")
        pre = code.parent
        if lang == "mermaid":
            div = soup.new_tag("div", attrs={"class": "mermaid", "dir": "ltr"})
            div.string = code.get_text()
            pre.replace_with(div)
            continue
        pre["dir"] = "ltr"
        if lang:
            pre["data-lang"] = lang
    for code in soup.find_all("code"):
        if code.parent.name != "pre":
            code["dir"] = "ltr"
    for table in soup.find_all("table"):
        wrap = soup.new_tag("div", attrs={"class": "table-wrap"})
        table.wrap(wrap)
    for det in soup.find_all("details"):
        det["open"] = ""
    isolate_numbers(soup)
    anchor_punctuation(soup)


# Punctuation right after an English word, before more English (".. IPv4. **AAAA:** ..") is a
# neutral between two left-to-right runs, so the browser shows it on the wrong side and swaps the
# runs. A Right-to-Left Mark after it ties the punctuation back to the Arabic sentence.
RLM = "\u200f"
PUNCT_END = re.compile(r"(?<=[A-Za-z0-9)\]])([.,:;!?\u060c\u061b])(?=\s|$)|^([.,:;!?\u060c\u061b])(?=\s|$)")


def anchor_punctuation(soup) -> None:
    from bs4 import NavigableString

    for text in list(soup.find_all(string=PUNCT_END)):
        if not isinstance(text, NavigableString):
            continue
        if text.find_parent(["code", "pre", "script", "style", "svg"]) or text.find_parent(class_="mermaid"):
            continue
        if any(p.get("dir") == "ltr" for p in text.parents if hasattr(p, "get")):
            continue
        text.replace_with(NavigableString(PUNCT_END.sub(lambda m: (m.group(1) or m.group(2)) + RLM, str(text))))


# objective ids and dotted numbers (1.13.a, 2.5.d, 10.0.40.1) inside Arabic text: keep their order left to right
DOTTED = re.compile(r"(?<![A-Za-z0-9_.])\d+(?:\.\d+)+(?:\.[a-z])?(?:/\d+)?(?![A-Za-z0-9_]|\.[A-Za-z0-9])")


def isolate_numbers(soup) -> None:
    from bs4 import NavigableString

    for text in list(soup.find_all(string=DOTTED)):
        if not isinstance(text, NavigableString) or text.find_parent(["code", "pre", "script", "style", "svg"]):
            continue
        if text.parent.get("dir") == "ltr" or text.find_parent(class_="mermaid"):
            continue
        parts, last = [], 0
        for m in DOTTED.finditer(text):
            parts.append(html.escape(text[last:m.start()]))
            parts.append(f'<span dir="ltr">{html.escape(m.group(0))}</span>')
            last = m.end()
        parts.append(html.escape(text[last:]))
        from bs4 import BeautifulSoup
        text.replace_with(BeautifulSoup("".join(parts), "html.parser"))


def group_boxes(soup):
    """Wrap each #### sub-heading and the content after it in a styled box."""
    from bs4 import BeautifulSoup

    out = BeautifulSoup("", "html.parser")
    current = None
    for node in list(soup.contents):
        if getattr(node, "name", None) == "h4":
            title = node.get_text().strip()
            kind, ico = next(((k, i) for t, (k, i) in BOXES.items() if title.startswith(t)), ("explain", "book"))
            current = out.new_tag("div", attrs={"class": f"box box-{kind}"})
            head = BeautifulSoup(f'<div class="box-title">{icon(ico)}<span>{html.escape(title)}</span></div>',
                                 "html.parser")
            current.append(head)
            out.append(current)
            continue
        (current if current is not None else out).append(node.extract() if hasattr(node, "extract") else node)
    return out


def build_topic(topic_id: str, body: str, ctx: dict, answers: list, prefix: str = "topic") -> str:
    soup = md_to_soup(body)
    h3 = soup.find("h3")
    num, ar_title, en_title = split_title(h3.get_text()) if h3 else (topic_id, topic_id, "")
    if h3:
        h3.decompose()
    fix_links(soup, ctx["folder"], ctx["chapter_files"])
    polish(soup)
    boxed = group_boxes(soup)
    # move review answers to the chapter answer key so the reader tests themselves first
    topic_answers = []
    for ol in boxed.select("div.box-quiz ol"):
        ol["class"] = ol.get("class", []) + ["quiz-list"]
    for li in boxed.select("div.box-quiz ol > li"):
        det = li.find("details")
        if not det:
            continue
        summary = det.find("summary")
        if summary:
            summary.decompose()
        topic_answers.append(det.decode_contents().strip())
        det.decompose()
    if topic_answers:
        answers.append((f"{prefix}-{topic_id}", num or topic_id, ar_title, topic_answers))
        note = (f'<p class="quiz-note">الإجابات في <a class="xref" href="#key-{prefix}-{topic_id}">مفتاح إجابات الفصل</a> '
                f'— حاول أولاً دون النظر إليها.</p>')
        quiz = boxed.select_one("div.box-quiz")
        if quiz:
            quiz.append(boxed.__class__(note, "html.parser"))
    return (f'<section class="topic" id="{prefix}-{topic_id}">\n'
            f'<header class="topic-head"><div class="topic-id">{html.escape(num or topic_id)}</div>'
            f'<div class="topic-titles"><h3 class="topic-title">{html.escape(ar_title)}</h3>'
            f'<div class="topic-en" dir="ltr">{html.escape(en_title)}</div></div>'
            f'<div class="topic-check">☐ أتقنته</div></header>\n'
            f'{boxed.decode()}\n</section>\n')


def build_chapter(path: Path, index: int | str, ctx: dict, legacy: bool = False) -> tuple[str, dict]:
    text = path.read_text(encoding="utf-8")
    anchor = bk.LEGACY_ANCHOR if legacy else bk.ANCHOR
    prefix = "legacy" if legacy else "topic"
    sections = bk.split_sections(text, anchor)
    first = anchor.search(text)
    intro = text[:first.start()] if first else text
    h2 = re.search(r"^## (.+)$", intro, re.MULTILINE)
    heading = h2.group(1).strip() if h2 else path.stem
    intro_body = intro[h2.end():] if h2 else intro
    label, ar_title, en_title = split_title(heading)
    if legacy:
        label = label or "من المناهج السابقة"
    # the weight shown is the official domain weight when every section of the chapter is from one domain
    domain_ids = {ctx["topics"].get(t, {}).get("domain") for t, _ in sections} if not legacy else set()
    domain = next((d for d in ctx["domains"] if len(domain_ids) == 1 and d["id"] in domain_ids), {})
    weight = domain.get("weight")
    titles = {}
    for tid, body in sections:
        m = re.search(r"^### (.+)$", body, re.MULTILINE)
        titles[tid] = split_title(m.group(1))[1] if m else tid
    intro_soup = md_to_soup(intro_body)
    fix_links(intro_soup, ctx["folder"], ctx["chapter_files"])
    polish(intro_soup)
    answers: list = []
    codes = {}
    for tid, body in sections:
        m = re.search(r"^### (.+)$", body, re.MULTILINE)
        codes[tid] = (split_title(m.group(1))[0] if m else "") or tid
    topics_html = "".join(build_topic(tid, body, ctx, answers, prefix) for tid, body in sections)
    toc_items = "".join(f'<li><a class="toc-link" href="#{prefix}-{t}"><span class="toc-id">{codes[t]}</span>'
                        f'<span class="toc-text">{html.escape(titles[t])}</span></a></li>' for t, _ in sections)
    weight_html = (f'<div class="weight"><div class="weight-label">وزن المجال في الامتحان</div>'
                   f'<div class="weight-bar"><span style="width:{min(100, weight / ctx["max_weight"] * 100) if weight else 0:.0f}%"></span></div>'
                   f'<div class="weight-value">{weight:g}%</div></div>') if weight else ""
    objectives_title = (f"موضوعات هذا الجزء (خارج أهداف الامتحان الحالي) — عددها: {len(sections)}" if legacy
                        else f"الأهداف الرسمية في هذا الفصل — عددها: {len(sections)}")
    opener = (f'<section class="chapter-opener{" legacy-opener" if legacy else ""}" id="file-{path.stem}">'
              f'<div class="ch-band"><div class="ch-num">{index}</div><div class="ch-label">{html.escape(label)}</div></div>'
              f'<h2 class="ch-title">{html.escape(ar_title)}</h2><div class="ch-en" dir="ltr">{html.escape(en_title)}</div>'
              f'{weight_html}<div class="ch-intro">{intro_soup.decode()}</div>'
              f'<div class="ch-objectives"><div class="ch-objectives-title">{objectives_title}</div>'
              f'<ol class="ch-toc">{toc_items}</ol></div></section>\n')
    key = ""
    if answers:
        blocks = []
        for key_id, code, title, items in answers:
            lis = "".join(f"<li>{a}</li>" for a in items)
            blocks.append(f'<div class="key-topic" id="key-{key_id}"><div class="key-head"><span class="toc-id">{code}</span> '
                          f'{html.escape(title)}</div><ol>{lis}</ol></div>')
        key = (f'<section class="answer-key"><h2 class="key-title">مفتاح إجابات {html.escape(label)}</h2>'
               f'<div class="key-cols">{"".join(blocks)}</div></section>\n')
    meta = {"id": path.stem, "index": index, "label": label, "title": ar_title, "en": en_title, "weight": weight,
            "topics": [(t, titles[t]) for t, _ in sections], "prefix": prefix,
            "codes": codes}
    return f'<div class="chapter" data-title="{html.escape(label + " — " + ar_title)}">{opener}{topics_html}{key}</div>', meta


def build_plain(path: Path, ctx: dict, css_class: str) -> tuple[str, str]:
    soup = md_to_soup(path.read_text(encoding="utf-8"))
    fix_links(soup, ctx["folder"], ctx["chapter_files"])
    polish(soup)
    h2 = soup.find("h2")
    title = h2.get_text().strip() if h2 else path.stem
    if h2:
        h2["class"] = h2.get("class", []) + ["part-title"]
    return f'<section class="{css_class}" id="file-{path.stem}" data-title="{html.escape(title)}">{soup.decode()}</section>\n', title


def build_prologue(path: Path, ctx: dict) -> tuple[str, tuple[str, str]]:
    """Render 00-*.md (not an exam domain) with an opener band and plain sub-headings."""
    soup = md_to_soup(path.read_text(encoding="utf-8"))
    fix_links(soup, ctx["folder"], ctx["chapter_files"])
    polish(soup)
    h2 = soup.find("h2")
    label, ar_title, en_title = split_title(h2.get_text()) if h2 else ("تمهيد", path.stem, "")
    if h2:
        h2.decompose()
    for det in soup.find_all("details"):
        summary = det.find("summary")
        if summary:
            summary.string = "الإجابة"
    opener = (f'<section class="chapter-opener prologue-opener" id="file-{path.stem}">'
              f'<div class="ch-band"><div class="ch-num">0</div><div class="ch-label">{html.escape(label)}</div></div>'
              f'<h2 class="ch-title">{html.escape(ar_title)}</h2><div class="ch-en" dir="ltr">{html.escape(en_title)}</div>'
              f'</section>')
    body = f'<section class="prologue">{soup.decode()}</section>'
    title = f"{label} — {ar_title}"
    return f'<div class="chapter" data-title="{html.escape(title)}">{opener}{body}</div>\n', (path.stem, title)


def legend_html() -> str:
    legend_rows = "".join(
        f'<div class="box box-{k} legend-box"><div class="box-title">{icon(BOXES[t][1])}<span>{html.escape(t)}</span></div>'
        f'<p>{html.escape(BOX_HELP[k])}</p></div>' for t, (k, _) in BOXES.items())
    return f'''
<section class="legend-page">
  <h2 class="part-title">كيف تقرأ هذا الكتاب</h2>
  <p>كل هدف رسمي من أهداف الامتحان وحدة مستقلة تبدأ في صفحة جديدة برقم الهدف كما في المخطط الرسمي. داخل كل وحدة صناديق ملونة ثابتة الترتيب، فتعرف أين تجد ما تبحث عنه:</p>
  <div class="legend-grid">{legend_rows}</div>
  <p class="tip">ضع علامة في مربع «☐ أتقنته» أعلى كل وحدة بعد أن تحل أسئلتها دون النظر إلى الإجابات وتنفذ لاباً واحداً على الأقل من لاباتها.</p>
</section>'''


def front_matter(book: dict, ctx: dict, chapters: list[dict], appendices: list[tuple[str, str]], reg: dict,
                 prologue: tuple[str, str] | None = None) -> str:
    readme = (ctx["folder"] / "README.md").read_text(encoding="utf-8")
    title_m = re.search(r"^# (.+)$", readme, re.MULTILINE)
    full_title = title_m.group(1).strip() if title_m else book["folder"].name
    main_title, _, subtitle = full_title.partition("—")
    # keep the README's own sections except its table of contents and build notes
    parts = re.split(r"^## ", readme, flags=re.MULTILINE)[1:]
    kept = "\n".join("## " + p for p in parts if not p.startswith(("الفهرس",)))
    kept = re.sub(r"^> .*(books\.py|build/books).*$", "", kept, flags=re.MULTILINE)
    about = md_to_soup(kept)
    fix_links(about, ctx["folder"], ctx["chapter_files"])
    polish(about)
    total = len(book["topics"])
    reviewed = len(book["reviewed"])
    today = datetime.date.today().isoformat()
    try:
        sha = subprocess.run(["git", "-C", str(REPO_ROOT), "rev-parse", "--short", "HEAD"], capture_output=True,
                             text=True, check=True).stdout.strip()
    except (OSError, subprocess.CalledProcessError):
        sha = "—"
    doc = reg["doc"]
    n_chapters = len(chapters)
    n_questions = sum(1 for _ in re.finditer(r"<details>", "".join(
        p.read_text(encoding="utf-8") for p in book["chapters"])))
    cover = f'''
<section class="cover">
  <svg class="cover-net" viewBox="0 0 600 400" preserveAspectRatio="xMidYMid slice" aria-hidden="true">
    <g stroke="rgba(255,255,255,.18)" stroke-width="1.4" fill="none">
      <path d="M60 80 L200 140 L340 70 L480 150 L560 60"/><path d="M200 140 L230 270 L380 300 L480 150"/>
      <path d="M340 70 L380 300"/><path d="M60 80 L90 250 L230 270"/><path d="M90 250 L140 360 L300 380 L380 300 L520 330 L560 220 L480 150"/>
      <path d="M230 270 L300 380"/><path d="M560 60 L560 220"/>
    </g>
    <g fill="rgba(255,255,255,.55)">
      <circle cx="60" cy="80" r="5"/><circle cx="200" cy="140" r="7"/><circle cx="340" cy="70" r="5"/>
      <circle cx="480" cy="150" r="8"/><circle cx="560" cy="60" r="4"/><circle cx="230" cy="270" r="6"/>
      <circle cx="380" cy="300" r="7"/><circle cx="90" cy="250" r="4"/><circle cx="140" cy="360" r="4"/>
      <circle cx="300" cy="380" r="5"/><circle cx="520" cy="330" r="4"/><circle cx="560" cy="220" r="5"/>
    </g>
  </svg>
  <div class="cover-inner">
    <div class="cover-kicker">أكاديمية هندسة الشبكات الاحترافية</div>
    <h1 class="cover-title">{html.escape(main_title.strip())}</h1>
    <div class="cover-sub">{html.escape(subtitle.strip())}</div>
    <div class="cover-exam" dir="ltr">{html.escape(doc.get("vendor", ""))} {html.escape(doc.get("certification", ""))} · {html.escape(str(doc.get("exam", "")))} · v{html.escape(str(doc.get("version", "")))}</div>
    <ul class="cover-stats">
      <li><b>{total}</b><span>{"موضوعاً مشروحاً" if doc.get("status") == "no-public-exam" else "هدفاً رسمياً مشروحاً"}</span></li>
      <li><b>{n_chapters}</b><span>فصول بعدد مجالات الامتحان</span></li>
      <li><b>{n_questions}</b><span>سؤال مراجعة بإجاباتها</span></li>
      {f'<li><b>{len(appendices)}</b><span>ملاحق مرجعية</span></li>' if appendices else ''}
    </ul>
    <div class="cover-foot">شرح عربي أصلي · أمثلة وأوامر · أخطاء شائعة · استكشاف أعطال · لابات عملية</div>
  </div>
</section>'''
    status = ("مكتمل: كل الأقسام راجعها مراجع تقني مستقل" if reviewed == total
              else f"قيد المراجعة: راجع المراجع التقني المستقل {reviewed} قسماً من {total}")
    info = f'''
<section class="info-page">
  <h2 class="part-title">معلومات الطبعة</h2>
  <table class="info-table"><tbody>
    <tr><th>الكتاب</th><td>{html.escape(full_title)}</td></tr>
    <tr><th>الامتحان</th><td dir="ltr">{html.escape(str(doc.get("exam", "")))} — {html.escape(doc.get("certification", ""))} v{html.escape(str(doc.get("version", "")))}</td></tr>
    <tr><th>تاريخ الطبعة</th><td>{today} — النسخة <code dir="ltr">{sha}</code></td></tr>
    <tr><th>حالة المراجعة</th><td>{status}</td></tr>
    <tr><th>المصدر</th><td><a class="ext" href="{REPO_URL}">{REPO_URL}</a></td></tr>
    <tr><th>الترخيص</th><td>MIT — انظر ملف LICENSE في المستودع</td></tr>
  </tbody></table>
  <div class="notice">
    <p><b>تنبيه أمانة:</b> كُتب هذا الكتاب بالعربية من الصفر، وهو مرتبط بالأهداف الرسمية المنشورة للامتحان، ولا يحتوي أي أسئلة امتحان حقيقية أو مواد منقولة من كتب أو دورات محمية بحقوق النشر.</p>
    <p>المراجعة نظرية (Static review): الأوامر والإعدادات والمخرجات مكتوبة بصيغة المنتج الحقيقية، والمخرجات الموسومة بأنها «تمثيلية» قد تختلف في التفاصيل بين الإصدارات. نفّذ اللابات المرتبطة بكل موضوع لتتحقق بنفسك.</p>
    <p>{html.escape(doc.get("vendor", ""))} وأسماء منتجاتها وشهاداتها علامات تجارية لأصحابها، وهذا الكتاب مشروع تعليمي مستقل لا ترعاه {html.escape(doc.get("vendor", ""))} ولا تعتمده.</p>
    <p>العناوين المستخدمة في الأمثلة من النطاقات المخصصة للتوثيق والشبكات الخاصة (RFC 5737 وRFC 1918 و2001:db8::/32)، وكلمة المرور الوحيدة في الأمثلة هي <code dir="ltr">CHANGE_ME_LAB_ONLY</code>.</p>
  </div>
</section>'''
    legend = legend_html()
    toc = ['<section class="toc-page"><h2 class="part-title">المحتويات</h2><ol class="toc">']
    if prologue:
        toc.append(f'<li class="toc-ch"><a class="toc-link" href="#file-{prologue[0]}"><span class="toc-text">'
                   f'{html.escape(prologue[1])}</span></a></li>')
    legacy_heading = False
    for ch in chapters:
        if ch["prefix"] == "legacy" and not legacy_heading:
            legacy_heading = True
            toc.append('<li class="toc-part">موضوعات من المناهج السابقة — إثراء خارج أهداف الامتحان الحالي</li>')
        w = f'<span class="toc-weight">{ch["weight"]:g}%</span>' if ch["weight"] else ""
        toc.append(f'<li class="toc-ch"><a class="toc-link" href="#file-{ch["id"]}"><span class="toc-id">{ch["index"]}</span>'
                   f'<span class="toc-text">{html.escape(ch["title"])} {w}</span></a><ol>')
        toc.extend(f'<li><a class="toc-link" href="#{ch["prefix"]}-{t}"><span class="toc-id">{ch["codes"][t]}</span>'
                   f'<span class="toc-text">{html.escape(title)}</span></a></li>' for t, title in ch["topics"])
        toc.append("</ol></li>")
    for stem, title in appendices:
        toc.append(f'<li class="toc-ch"><a class="toc-link" href="#file-{stem}"><span class="toc-text">{html.escape(title)}</span></a></li>')
    toc.append("</ol></section>")
    intro = f'<section class="about-page">{about.decode()}</section>'
    return cover + info + "".join(toc) + intro + legend


def mock_exams_html(cert: str, id_prefix: str = "") -> tuple[str, list[tuple[str, str]]]:
    """Render the fixed mock exam forms of questions/<cert>/_exam.yaml: questions first, answer key after."""
    import yaml

    qdir = REPO_ROOT / "questions" / cert
    exam_path = qdir / "_exam.yaml"
    if not exam_path.is_file():
        return "", []
    exam = yaml.safe_load(exam_path.read_text(encoding="utf-8")) or {}
    forms = exam.get("forms") or []
    if not forms:
        return "", []
    bank = {}
    for path in sorted(qdir.glob("*.yaml")):
        if path.name.startswith("_"):
            continue
        for q in (yaml.safe_load(path.read_text(encoding="utf-8")) or {}).get("questions", []):
            bank[q["id"]] = q
    minutes = exam.get("duration_minutes")
    bench = exam.get("practice_benchmark")
    out, toc = [], []
    for form in forms:
        fid = f"{id_prefix}mock-{cert}-{form['id']}"
        letter = form["id"].split("-")[-1].upper()
        title = f"اختبار تجريبي {letter} — {cert}"
        qs = [bank[i] for i in form.get("questions", []) if i in bank]
        items, keys = [], []
        for n, q in enumerate(qs, start=1):
            choices = "".join(f'<li><b>{html.escape(c["id"])}.</b> {html.escape(c["text"])}</li>' for c in q.get("choices", []))
            qsoup = md_to_soup(q["question"])
            polish(qsoup)
            exhibit = (f'<pre class="mq-exhibit" dir="ltr">{html.escape(q["exhibit"].rstrip())}</pre>'
                       if q.get("exhibit") else "")
            items.append(f'<li class="mq" id="{fid}-q{n}"><div class="mq-num">{n}</div>'
                         f'<div class="mq-text" dir="ltr">{qsoup.decode()}</div>{exhibit}'
                         f'<ol class="mq-choices" dir="ltr">{choices}</ol>'
                         f'<div class="mq-meta">{html.escape(q.get("topic") or q["id"].rsplit("-q", 1)[0].split("-")[-1])}</div></li>')
            keys.append(f'<li><b dir="ltr">{", ".join(q.get("answer", []))}</b> '
                        f'<span dir="ltr">{html.escape(q.get("explanation", ""))}</span></li>')
        rules = (f'<p class="mock-rules">عدد الأسئلة: {len(qs)}'
                 + (f' · الزمن المقترح: {minutes} دقيقة' if minutes else '')
                 + (f' · معيار التدريب في هذا المشروع: {bench}% (ليس درجة النجاح الرسمية)' if bench else '')
                 + '. الأسئلة أصلية من بنك أسئلة المشروع، وليست أسئلة امتحان حقيقية مسرّبة. '
                 'حل الاختبار كاملاً في جلسة واحدة دون النظر إلى المفتاح، ثم صحّح وراجع موضوعات الأخطاء.</p>')
        out.append(f'<section class="appendix mock-exam" id="{fid}" data-title="{html.escape(title)}">'
                   f'<h2 class="part-title">{html.escape(title)}</h2>{rules}<ol class="mq-list">{"".join(items)}</ol></section>'
                   f'<section class="appendix mock-key" id="{fid}-key" data-title="{html.escape(title)} — مفتاح الإجابات">'
                   f'<h2 class="part-title">مفتاح إجابات {html.escape(title)}</h2><ol class="mk-list">{"".join(keys)}</ol></section>\n')
        toc.append((fid, title))
    return "".join(out), toc


def font_css() -> str:
    css = []
    for pkg, weights in (("ibm-plex-sans-arabic", (300, 400, 500, 600, 700)), ("jetbrains-mono", (400, 700))):
        for w in weights:
            f = NODE_MODULES / "@fontsource" / pkg / f"{w}.css"
            if f.is_file():
                css.append(f.read_text(encoding="utf-8").replace("url(./files/", f"url({f.parent.as_uri()}/files/"))
    return "\n".join(css)


def html_document(full_title: str, body: str) -> str:
    """The print HTML shell: fonts, CSS, Mermaid and Paged.js."""
    css = (PDF_TOOL / "book.css").read_text(encoding="utf-8")
    nm = NODE_MODULES.as_uri()
    short_title = full_title.split("—")[0].strip().replace('"', "")
    return f'''<!doctype html>
<html lang="ar"><head><meta charset="utf-8">
<title>{html.escape(full_title)}</title>
<style>{font_css()}</style>
<style>.cover {{ string-set: booktitle "{html.escape(short_title)}", chapter " "; }}</style>
<style>{css}</style>
<script>window.PagedConfig = {{ auto: false }};</script>
<script src="{nm}/pagedjs/dist/paged.polyfill.js"></script>
<script src="{nm}/mermaid/dist/mermaid.min.js"></script>
<script>
mermaid.initialize({{ startOnLoad: false }});
window.__bookErrors = [];
window.addEventListener("load", async () => {{
  try {{
    mermaid.initialize({{ startOnLoad: false, theme: "base", securityLevel: "strict",
      fontFamily: "IBM Plex Sans Arabic, sans-serif",
      themeVariables: {{ primaryColor: "#e8f1fb", primaryBorderColor: "#0b3d6e", primaryTextColor: "#10233d",
        lineColor: "#4a6a8a", fontSize: "14px", clusterBkg: "#f4f8fc" }} }});
    const nodes = Array.from(document.querySelectorAll(".mermaid"));
    for (const [i, el] of nodes.entries()) {{
      try {{ const {{ svg }} = await mermaid.render("mmd" + i, el.textContent); el.innerHTML = svg; }}
      catch (e) {{ window.__bookErrors.push("mermaid #" + i + ": " + e.message); el.classList.add("mermaid-error"); }}
    }}
    await document.fonts.ready;
    await window.PagedPolyfill.preview();
  }} catch (e) {{ window.__bookErrors.push(String(e)); }}
  window.__bookReady = true;
}});
</script>
</head><body>
<div class="book" dir="rtl">
{body}
</div>
</body></html>
'''


def render_html(book: dict, reg: dict) -> Path:
    folder = book["folder"]
    chapter_files = {p.name for p in book["chapters"]} | set(bk.APPENDICES) | {"README.md"}
    domains = reg["doc"].get("domains", [])
    ctx = {"folder": folder, "chapter_files": chapter_files, "domains": domains, "topics": reg["topics"],
           "max_weight": max([d.get("weight") or 0 for d in domains] + [1])}
    chapters_html, metas = [], []
    prologue_html, prologue = "", None
    for i, path in enumerate(book["chapters"], start=1):
        if path.name.startswith("L"):  # topics removed from earlier curricula
            h, meta = build_chapter(path, path.name.split("-")[0], ctx, legacy=True)
            chapters_html.append(h)
            metas.append(meta)
            continue
        number = int(path.name[:2]) if path.name[:2].isdigit() else i
        if number == 0:  # 00-*.md: an introduction that is not an exam domain
            prologue_html, prologue = build_prologue(path, ctx)
            continue
        h, meta = build_chapter(path, number, ctx)
        chapters_html.append(h)
        metas.append(meta)
    apps_html, apps = [], []
    for name in bk.APPENDICES:
        path = folder / name
        if path.is_file():
            h, title = build_plain(path, ctx, "appendix")
            apps_html.append(h)
            apps.append((path.stem, title))
    mock_html, mock_toc = mock_exams_html(folder.name, id_prefix="file-")
    if mock_html:
        apps_html.append(mock_html)
        apps.extend((fid[len("file-"):], title) for fid, title in mock_toc)
    front = front_matter(book, ctx, metas, apps, reg, prologue)
    title = re.search(r"^# (.+)$", (folder / "README.md").read_text(encoding="utf-8"), re.MULTILINE)
    full = title.group(1) if title else folder.name
    body = f'''{front}
{prologue_html}
{"".join(chapters_html)}
{"".join(apps_html)}'''
    doc = html_document(full, body)
    bk.BUILD_DIR.mkdir(parents=True, exist_ok=True)
    out = bk.BUILD_DIR / f"{folder.name}.print.html"
    out.write_text(doc, encoding="utf-8")
    return out


def render_pdf(html_path: Path) -> Path:
    pdf = html_path.with_name(html_path.name.replace(".print.html", ".pdf"))
    subprocess.run(["node", str(PDF_TOOL / "render.cjs"), str(html_path), str(pdf)], check=True)
    return pdf


def main(argv: list[str] | None = None) -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("books", nargs="*", help="certification ids (default: every book)")
    ap.add_argument("--html-only", action="store_true", help="write the print HTML without running Chromium")
    args = ap.parse_args(argv)
    if not NODE_MODULES.is_dir():
        print("missing tools/book-pdf/node_modules — run: npm --prefix tools/book-pdf install", file=sys.stderr)
        return 2
    errors: list[str] = []
    regs = load_registries()
    books = bk.load_books(regs, errors)
    if errors:
        for e in errors:
            print(f"ERROR {e}")
        return 1
    for cert in args.books or sorted(books):
        if cert not in books:
            print(f"ERROR no book for {cert}")
            return 1
        out = render_html(books[cert], regs[cert])
        print(f"wrote {out.relative_to(REPO_ROOT)}")
        if not args.html_only:
            print(f"wrote {render_pdf(out).relative_to(REPO_ROOT)}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
