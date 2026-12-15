"""Unit tests for the Arabic book validator (run: python3 -m pytest tools)."""
from __future__ import annotations

import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

import books  # noqa: E402

SUBS = "\n\n".join(f"#### {s}\n\n" + ("نص عربي للشرح " * 50) for s in books.REQUIRED_SUBSECTIONS[:4])
QUESTIONS = "".join(f"{i}. سؤال؟\n<details><summary>الإجابة</summary>جواب</details>\n" for i in range(1, 6))
GOOD = ("\n### 1.6 — عنوان\n\n" + SUBS + "\n\n| عمود | قيمة |\n|---|---|\n| أ | ب |\n\n"
        "#### نقاط مهمة للامتحان\n\n- نقطة\n- نقطة\n- نقطة\n- نقطة\n\n"
        "#### أسئلة مراجعة\n\n" + QUESTIONS + "\n#### اللابات وبنك الأسئلة\n\n- [لاب](../../../ccna/x/README.md)\n")


def test_split_sections_stops_at_next_anchor_and_chapter():
    text = '<a id="topic-1.1.a"></a>\nA\n<a id="topic-1.2"></a>\nB\n## Next chapter\nC'
    assert [t for t, _ in books.split_sections(text)] == ["1.1.a", "1.2"]
    assert "Next chapter" not in books.split_sections(text)[1][1]


def test_good_section_passes():
    assert books.check_section(GOOD) == []


def test_missing_subsection_and_short_text_fail():
    problems = books.check_section("\n### 1.6 — عنوان\n\n#### الشرح\n\nقصير\n")
    assert any("missing sub-headings" in p for p in problems)
    assert any("words of text" in p for p in problems)


def test_english_only_section_fails_arabic_share():
    english = GOOD.replace("نص عربي للشرح ", "plain english text ")
    assert any("Arabic" in p for p in books.check_section(english))


def test_review_questions_and_repo_link_required():
    weak = GOOD.replace("5. سؤال؟", "سؤال؟").replace("(../../../ccna/x/README.md)", "(https://example.com)")
    problems = books.check_section(weak)
    assert any("numbered questions" in p for p in problems)
    assert any("must link" in p for p in problems)


def test_unanswered_questions_exam_points_and_diagram_required():
    weak = (GOOD.replace("<details><summary>الإجابة</summary>جواب</details>", "", 1)
            .replace("- نقطة\n- نقطة\n", "").replace("|---|---|", "---"))
    problems = books.check_section(weak)
    assert any("<details>" in p for p in problems)
    assert any("bullet points" in p for p in problems)
    assert any("diagram" in p for p in problems)
