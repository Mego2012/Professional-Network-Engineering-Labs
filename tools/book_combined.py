#!/usr/bin/env python3
"""Typeset one combined Arabic study book from two reviewed books, following a plan in books/combined/.

    python3 tools/book_combined.py books/combined/ccna-200-301.yaml          # -> build/books/<id>.pdf
    python3 tools/book_combined.py books/combined/ccna-200-301.yaml --html-only
    python3 tools/book_combined.py books/combined/ccna-200-301.yaml --check  # plan coverage only

The plan names two sources (the first is the new exam version, the second the old one) and orders
every section of both books by subject into parts and groups, so old and new topics on the same
subject sit together. Nothing is copied: sections are read from books/ar/<cert-id>/ at build time.

Every section carries a version badge:
- new version topic;
- old version topic, with its status in the new version (kept, reduced or removed);
- the new book's legacy part = old-version topics that the new version removed;
- the old book's legacy part = topics from curricula older than the old version.

The check fails unless every topic section and every legacy section of both books appears in the
plan exactly once, so no old or removed topic can be lost.
"""
from __future__ import annotations

import argparse
import datetime
import html
import re
import subprocess
import sys
from pathlib import Path

import yaml
from bs4 import BeautifulSoup

import book_pdf as bp
import books as bk
from common import REPO_ROOT
from questions import load_registries

STATUS = {
    "kept": "ما زال في {new}",
    "reduced": "مختصر في {new}",
    "removed": "محذوف من {new}",
}


def set_roles(plan: dict) -> None:
    """`new` and `old` name the source keys; without them the first source is the new version."""
    keys = list(plan["sources"])
    plan["_new"] = plan.get("new", keys[0])
    plan["_old"] = plan.get("old", next(k for k in keys if k != plan["_new"]))


def short(reg: dict) -> str:
    return f"v{reg['doc'].get('version')}"


def index_book(folder: Path) -> dict:
    """Sections of one book by anchor: topics, legacy slugs, the files that hold them."""
    topics, legacy, first, order = {}, {}, {}, []
    for path in sorted(folder.glob("*.md")):
        if path.name == "README.md" or path.name.startswith(("A", "00-")):
            continue
        text = path.read_text(encoding="utf-8")
        is_legacy = path.name.startswith("L")
        anchor = bk.LEGACY_ANCHOR if is_legacy else bk.ANCHOR
        for sid, body in bk.split_sections(text, anchor):
            (legacy if is_legacy else topics)[sid] = body
            first.setdefault(path.stem, ("legacy-" if is_legacy else "topic-") + sid)
            order.append(("legacy" if is_legacy else "topic", sid))
    return {"topics": topics, "legacy": legacy, "first": first, "order": order}


def check_plan(plan: dict, idx: dict) -> list[str]:
    errors, seen = [], {}
    for part in plan.get("parts", []):
        for group in part.get("groups", []):
            for item in group.get("items", []):
                src = item.get("src")
                kind = "legacy" if "legacy" in item else "topic"
                sid = str(item.get(kind))
                key = (src, kind, sid)
                where = f"{part.get('id')} / {group.get('title_ar')}"
                if src not in idx:
                    errors.append(f"{where}: unknown source {src!r}")
                    continue
                pool = idx[src]["legacy" if kind == "legacy" else "topics"]
                if sid not in pool:
                    errors.append(f"{where}: {src} has no {kind} section {sid}")
                if key in seen:
                    errors.append(f"{where}: {src} {kind} {sid} already placed in {seen[key]}")
                seen[key] = where
                if src == plan["_old"] and kind == "topic" and item.get("status") not in STATUS:
                    errors.append(f"{where}: {src} topic {sid} needs status kept|reduced|removed")
    for src, data in idx.items():
        for kind, sid in data["order"]:
            if (src, kind, sid) not in seen:
                errors.append(f"missing from plan: {src} {kind} {sid}")
    return errors


def namespace(fragment: str, src: str, sources: dict, firsts: dict) -> str:
    """Prefix every id and in-book link with the source key; turn links between the two books into page refs."""
    soup = BeautifulSoup(fragment, "html.parser")
    for tag in soup.find_all(id=True):
        tag["id"] = f"{src}-{tag['id']}"
    for a in soup.find_all("a", href=True):
        href = a["href"]
        target_src, frag = None, None
        if href.startswith("#"):
            target_src, frag = src, href[1:]
        else:
            for key, cert in sources.items():
                base = bp.BLOB_URL + f"books/ar/{cert}/"
                if href.startswith(base):
                    rest = href[len(base):]
                    path, _, frag = rest.partition("#")
                    if path in ("README.md", ""):
                        a["href"] = "#combined-intro"
                        a["class"] = [c for c in a.get("class", []) if c != "ext"] + ["xref"]
                        target_src = None
                        break
                    target_src = key
                    frag = frag or f"file-{Path(path).stem}"
                    break
        if target_src is None:
            continue
        if frag.startswith("file-") and frag[5:] in firsts[target_src]:
            frag = firsts[target_src][frag[5:]]
        if frag == "file-README":
            a["href"] = "#combined-intro"
        else:
            a["href"] = f"#{target_src}-{frag}"
        a["class"] = [c for c in a.get("class", []) if c != "ext"] + ["xref"]
    return soup.decode()


def resolve_dangling(body: str, keys: list[str]) -> str:
    """A link into a part of one book that the plan leaves out (e.g. the old glossary) goes to the other book's
    copy of that part, else to the start of that appendix, else it becomes plain text."""
    ids = set(re.findall(r'id="([^"]+)"', body))

    def fix(m: re.Match) -> str:
        target = m.group(1)
        if target in ids:
            return m.group(0)
        src = target.split("-", 1)[0]
        rest = target[len(src) + 1:]
        for other in keys:
            if f"{other}-{rest}" in ids:
                return f'href="#{other}-{rest}"'
        for app in bk.APPENDICES:
            stem = Path(app).stem
            if rest.startswith(f"file-{stem}") or (rest.startswith("a") and stem.startswith("A2")):
                for other in keys:
                    if f"{other}-file-{stem}" in ids:
                        return f'href="#{other}-file-{stem}"'
        return 'data-dangling="1"'
    return re.sub(r'href="#([^"]+)"', fix, body)


def md_block(text: str) -> str:
    soup = bp.md_to_soup(text or "")
    bp.polish(soup)
    return soup.decode()


def badge(plan: dict, regs: dict, item: dict) -> tuple[str, str, bool]:
    new, old = plan["_new"], plan["_old"]
    vnew, vold = short(regs[plan["sources"][new]]), short(regs[plan["sources"][old]])
    if item["src"] == new and "topic" in item:
        return "ver-new", f"{vnew} — المنهج الجديد", False
    if item["src"] == new:
        return "ver-removed", f"من {vold} — {STATUS['removed'].format(new=vnew)}", True
    if "topic" in item:
        css = "ver-removed" if item["status"] == "removed" else "ver-old"
        return css, f"{vold} — المنهج القديم · {STATUS[item['status']].format(new=vnew)}", True
    return "ver-older", f"منهج أقدم من {vold}", True


def render(plan_path: Path) -> Path:
    plan = yaml.safe_load(plan_path.read_text(encoding="utf-8"))
    sources = plan["sources"]
    set_roles(plan)
    regs = load_registries()
    errs: list[str] = []
    books = bk.load_books(regs, errs)
    idx = {k: index_book(bk.BOOKS_DIR / cert) for k, cert in sources.items()}
    problems = check_plan(plan, idx)
    if problems:
        raise SystemExit("plan errors:\n  " + "\n  ".join(problems))
    firsts = {k: v["first"] for k, v in idx.items()}
    ctxs = {}
    for k, cert in sources.items():
        folder = bk.BOOKS_DIR / cert
        domains = regs[cert]["doc"].get("domains", [])
        ctxs[k] = {"folder": folder, "chapter_files": {p.name for p in books[cert]["chapters"]} | set(bk.APPENDICES)
                   | {"README.md"}, "domains": domains, "topics": regs[cert]["topics"], "max_weight": 1}

    def ns(fragment: str, src: str) -> str:
        return namespace(fragment, src, sources, firsts)

    # prologues
    pro_html, toc = [], []
    for p in plan.get("prologues", []):
        h, (stem, title) = bp.build_prologue(bk.BOOKS_DIR / sources[p["src"]] / p["file"], ctxs[p["src"]])
        pro_html.append(ns(h, p["src"]))
        toc.append(f'<li class="toc-ch"><a class="toc-link" href="#{p["src"]}-file-{stem}"><span class="toc-text">'
                   f'{html.escape(title)}</span></a></li>')
    # parts
    parts_html, n_sections = [], 0
    for pi, part in enumerate(plan["parts"], start=1):
        answers_html, groups_html, opener_list = [], [], []
        toc.append(f'<li class="toc-ch"><a class="toc-link" href="#part-{pi}"><span class="toc-id">{pi}</span>'
                   f'<span class="toc-text">{html.escape(part["title_ar"])}</span></a><ol>')
        for gi, group in enumerate(part["groups"], start=1):
            gid = f"group-{pi}-{gi}"
            items_html, list_html = [], []
            toc.append(f'<li class="toc-group"><a class="toc-link" href="#{gid}"><span class="toc-text">'
                       f'{html.escape(group["title_ar"])}</span></a></li>')
            for item in group["items"]:
                src = item["src"]
                kind = "legacy" if "legacy" in item else "topic"
                sid = str(item[kind])
                body = idx[src]["legacy" if kind == "legacy" else "topics"][sid]
                answers: list = []
                h = bp.build_topic(sid, body, ctxs[src], answers, kind)
                css, label, old = badge(plan, regs, item)
                h = h.replace('<div class="topic-check">', f'<div class="ver-badge {css}">{html.escape(label)}</div>'
                              '<div class="topic-check">', 1)
                if old:
                    h = h.replace('<section class="topic"', '<section class="topic is-old"', 1)
                items_html.append(ns(h, src))
                n_sections += 1
                title = BeautifulSoup(h, "html.parser").select_one(".topic-title")
                title = title.get_text() if title else sid
                code = BeautifulSoup(h, "html.parser").select_one(".topic-id").get_text()
                anchor = f"{src}-{kind}-{sid}"
                list_html.append(f'<li><a class="toc-link" href="#{anchor}"><span class="toc-id">{html.escape(code)}</span>'
                                 f'<span class="toc-text">{html.escape(title)} <span class="toc-badge {css}">'
                                 f'{html.escape(label.split(" — ")[0])}</span></span></a></li>')
                for key_id, kcode, ktitle, kitems in answers:
                    lis = "".join(f"<li>{a}</li>" for a in kitems)
                    answers_html.append(ns(f'<div class="key-topic" id="key-{key_id}"><div class="key-head">'
                                           f'<span class="toc-id">{kcode}</span> {html.escape(ktitle)} '
                                           f'<span class="toc-badge {css}">{html.escape(label.split(" — ")[0])}</span>'
                                           f'</div><ol>{lis}</ol></div>', src))
            toc.extend(list_html)
            change = (f'<div class="change-box"><div class="change-box-title">ما الذي تغيّر بين الإصدارات</div>'
                      f'{md_block(group.get("change_md", ""))}</div>') if group.get("change_md") else ""
            groups_html.append(f'<section class="group-head" id="{gid}"><h2>{html.escape(group["title_ar"])}</h2>'
                               f'<div class="group-en" dir="ltr">{html.escape(group.get("title_en", ""))}</div>'
                               f'{change}<ol class="group-items ch-toc">{"".join(list_html)}</ol></section>'
                               + "".join(items_html))
            opener_list.append(f'<li><a class="toc-link" href="#{gid}"><span class="toc-text">'
                               f'{html.escape(group["title_ar"])}</span></a></li>')
        toc.append("</ol></li>")
        label = f"الجزء {pi}"
        opener = (f'<section class="chapter-opener" id="part-{pi}"><div class="ch-band"><div class="ch-num">{pi}</div>'
                  f'<div class="ch-label">{label}</div></div><h2 class="ch-title">{html.escape(part["title_ar"])}</h2>'
                  f'<div class="ch-en" dir="ltr">{html.escape(part.get("title_en", ""))}</div>'
                  f'<div class="ch-intro">{md_block(part.get("intro_md", ""))}</div>'
                  f'<div class="ch-objectives"><div class="ch-objectives-title">موضوعات هذا الجزء</div>'
                  f'<ol class="ch-toc">{"".join(opener_list)}</ol></div></section>')
        key = (f'<section class="answer-key"><h2 class="key-title">مفتاح إجابات {label}</h2>'
               f'<div class="key-cols">{"".join(answers_html)}</div></section>') if answers_html else ""
        parts_html.append(f'<div class="chapter" data-title="{html.escape(label + " — " + part["title_ar"])}">'
                          f'{opener}{"".join(groups_html)}{key}</div>\n')
    # appendices and mock exams
    apps_html = []
    for a in plan.get("appendices", []):
        h, title = bp.build_plain(bk.BOOKS_DIR / sources[a["src"]] / a["file"], ctxs[a["src"]], "appendix")
        stem = Path(a["file"]).stem
        apps_html.append(ns(h, a["src"]))
        toc.append(f'<li class="toc-ch"><a class="toc-link" href="#{a["src"]}-file-{stem}"><span class="toc-text">'
                   f'{html.escape(title)}</span></a></li>')
    n_mock = 0
    for cert in sources.values():
        mock, mock_toc = bp.mock_exams_html(cert)
        apps_html.append(mock)
        n_mock += mock.count('class="mq"')
        toc.extend(f'<li class="toc-ch"><a class="toc-link" href="#{fid}"><span class="toc-text">{html.escape(t)}'
                   f'</span></a></li>' for fid, t in mock_toc)
    # front matter
    n_review = sum(body.count("<details>") for d in idx.values() for pool in ("topics", "legacy")
                   for body in d[pool].values())
    try:
        sha = subprocess.run(["git", "-C", str(REPO_ROOT), "rev-parse", "--short", "HEAD"], capture_output=True,
                             text=True, check=True).stdout.strip()
    except (OSError, subprocess.CalledProcessError):
        sha = "—"
    title, subtitle = plan["title_ar"], plan.get("subtitle_ar", "")
    cover = (f'<section class="cover"><div class="cover-inner"><div class="cover-kicker">أكاديمية هندسة الشبكات الاحترافية</div>'
             f'<h1 class="cover-title">{html.escape(title)}</h1><div class="cover-sub">{html.escape(subtitle)}</div>'
             f'<ul class="cover-stats"><li><b>{n_sections}</b><span>قسماً مشروحاً من الإصدارين والمناهج الأقدم</span></li>'
             f'<li><b>{len(plan["parts"])}</b><span>أجزاء مرتبة بالموضوع</span></li>'
             f'<li><b>{n_review}</b><span>سؤال مراجعة بإجاباتها</span></li>'
             f'<li><b>{n_mock}</b><span>سؤالاً في الاختبارات التجريبية</span></li></ul>'
             f'<div class="cover-foot">الروتنج قبل السويتشنج · القديم والجديد معاً · كل قسم موسوم بإصداره</div></div></section>')
    status = []
    for cert in sources.values():
        b = books[cert]
        status.append(f"{cert}: راجع المراجع التقني المستقل {len(b['reviewed'])} قسماً من {len(b['topics'])}")
    info = (f'<section class="info-page"><h2 class="part-title">معلومات الطبعة</h2><table class="info-table"><tbody>'
            f'<tr><th>الكتاب</th><td>{html.escape(title)}</td></tr>'
            f'<tr><th>المصادر</th><td dir="ltr">{" + ".join(sources.values())}</td></tr>'
            f'<tr><th>تاريخ الطبعة</th><td>{datetime.date.today().isoformat()} — النسخة <code dir="ltr">{sha}</code></td></tr>'
            f'<tr><th>حالة المراجعة</th><td>{"<br>".join(status)}</td></tr>'
            f'<tr><th>المصدر</th><td><a class="ext" href="{bp.REPO_URL}">{bp.REPO_URL}</a></td></tr></tbody></table>'
            f'<div class="notice"><p><b>تنبيه أمانة:</b> كُتب هذا الكتاب بالعربية من الصفر، ولا يحتوي أي أسئلة امتحان حقيقية '
            f'أو مسرّبة (Dumps) ولا مواد منقولة من كتب أو دورات محمية. الأسئلة في آخره أصلية من بنك أسئلة المشروع.</p>'
            f'<p>المراجعة نظرية (Static review): الأوامر والمخرجات بصيغة المنتج الحقيقية، والمخرجات الموسومة «تمثيلية» قد تختلف '
            f'بين الإصدارات. Cisco وأسماء منتجاتها وشهاداتها علامات تجارية لأصحابها، والكتاب مشروع تعليمي مستقل.</p></div></section>')
    badges = "".join(f'<li><span class="ver-badge {c}">{t}</span></li>' for c, t in (
        ("ver-new", "المنهج الجديد"), ("ver-old", "المنهج القديم وما زال موجوداً أو مختصراً في الجديد"),
        ("ver-removed", "موضوع حُذف من المنهج الجديد"), ("ver-older", "موضوع من منهج أقدم")))
    intro = (f'<section class="about-page" id="combined-intro"><h2 class="part-title">عن هذا الكتاب</h2>'
             f'{md_block(plan.get("intro_md", ""))}<h3>علامات الإصدار</h3><ul class="badge-legend">{badges}</ul></section>')
    toc_html = '<section class="toc-page"><h2 class="part-title">المحتويات</h2><ol class="toc">' + "".join(toc) + "</ol></section>"
    body = cover + info + toc_html + intro + bp.legend_html() + "".join(pro_html) + "".join(parts_html) + "".join(apps_html)
    body = resolve_dangling(body, list(sources))
    bk.BUILD_DIR.mkdir(parents=True, exist_ok=True)
    out = bk.BUILD_DIR / f"{plan['id']}.print.html"
    out.write_text(bp.html_document(f"{title} — {subtitle}", body), encoding="utf-8")
    return out


def main(argv: list[str] | None = None) -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("plan", type=Path)
    ap.add_argument("--html-only", action="store_true")
    ap.add_argument("--check", action="store_true", help="only check that the plan places every section once")
    args = ap.parse_args(argv)
    plan = yaml.safe_load(args.plan.read_text(encoding="utf-8"))
    sources = plan["sources"]
    set_roles(plan)
    idx = {k: index_book(bk.BOOKS_DIR / cert) for k, cert in sources.items()}
    problems = check_plan(plan, idx)
    for p in problems:
        print(f"ERROR {p}")
    total = sum(len(d["order"]) for d in idx.values())
    print(f"[combined] {plan['id']}: {total} sections in sources, {len(problems)} error(s)")
    if problems or args.check:
        return 1 if problems else 0
    if not bp.NODE_MODULES.is_dir():
        print("missing tools/book-pdf/node_modules — run: npm --prefix tools/book-pdf install", file=sys.stderr)
        return 2
    out = render(args.plan)
    print(f"wrote {out.relative_to(REPO_ROOT)}")
    if not args.html_only:
        print(f"wrote {bp.render_pdf(out).relative_to(REPO_ROOT)}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
