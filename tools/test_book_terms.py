"""Unit tests for tools/book_terms.py (run: python3 -m pytest tools)."""
from __future__ import annotations

import sys
from pathlib import Path

import pytest

sys.path.insert(0, str(Path(__file__).resolve().parent))

import book_terms as bt  # noqa: E402


@pytest.fixture(scope="module")
def lex():
    return bt.load_lexicon()


def conv(lex, text, book="ccna-200-301-v1.1", glossary=False):
    return bt.convert_text(text, lex, book, glossary)


def test_term_list_loads_and_has_core_terms(lex):
    names = {t.en for t in lex.terms}
    for term in ["Router", "Switch", "Interface", "Port", "Packet", "Frame", "Neighbor", "Routing Table", "Subnet",
                 "Default Gateway", "Access Point", "Control Plane", "Firewall", "Tunnel", "Prefix"]:
        assert term in names


def test_definite_indefinite_and_plural(lex):
    assert conv(lex, "الراوتر يرسل إلى راوتر آخر") == "الـ Router يرسل إلى Router آخر"
    assert conv(lex, "كل الراوترات والسويتشات") == "كل الـ Routers والـ Switches"
    assert conv(lex, "الواجهة المعطلة") == "الـ Interface المعطلة"


def test_clitics(lex):
    assert conv(lex, "والراوتر") == "والـ Router"
    assert conv(lex, "بالراوتر") == "بالـ Router"
    assert conv(lex, "للراوتر") == "للـ Router"
    assert conv(lex, "فالسويتش") == "فالـ Switch"
    assert conv(lex, "وراوتر") == "وRouter"
    assert conv(lex, "براوتر") == "بـ Router"
    assert conv(lex, "على الراوتر") == "على الـ Router"


def test_accusative_and_dual(lex):
    assert conv(lex, "أضف منفذاً جديداً") == "أضف Port جديداً"
    assert conv(lex, "بين راوترين") == "بين اثنين من الـ Routers"


def test_multiword_and_construct(lex):
    assert conv(lex, "جدول التوجيه في الراوتر") == "الـ Routing Table في الـ Router"
    assert conv(lex, "البوابة الافتراضية للشبكة الفرعية") == "الـ Default Gateway للـ Subnet"
    assert conv(lex, "مستوى التحكم") == "الـ Control Plane"


def test_pairs_keep_the_english_only(lex):
    assert conv(lex, "**الشبكة المحلية الافتراضية (VLAN)** تقسيم") == "**الـ VLAN** تقسيم"
    assert conv(lex, "**منفذ الوصول (Access port)** هو") == "**الـ Access port** هو"
    # a parenthesis that names something larger than the term is kept
    assert conv(lex, "معرف المنفذ (Port ID)") == "معرف الـ Port (Port ID)"


def test_acronym_reorder(lex):
    assert conv(lex, "خادم DHCP يوزع") == "DHCP Server يوزع"
    assert conv(lex, "وصلة Trunk") == "Trunk Link"
    # not before a number, not for VLAN, not inside a longer English name
    assert conv(lex, "واجهة VLAN 10") == "Interface VLAN 10"
    assert conv(lex, "منفذ TCP 443") == "Port TCP 443"


def test_context_exclusions(lex):
    assert conv(lex, "تحدث في إطار هذا الموضوع") == "تحدث في إطار هذا الموضوع"
    assert conv(lex, "عبر واجهة سطر الأوامر") == "عبر الـ CLI"
    assert conv(lex, "حل مؤقت") == "حل مؤقت"
    assert conv(lex, "التخزين المؤقت") == "الـ Cache"
    assert conv(lex, "تثبيت الحزمة `securityk9`") == "تثبيت الـ Package `securityk9`"
    assert conv(lex, "أرسل الحزمة") == "أرسل الـ Packet"


def test_book_scoped_terms(lex):
    assert conv(lex, "في المنطقة 0", "encor-350-401-v1.2") == "في الـ Area 0"
    assert conv(lex, "في المنطقة 0", "az-802") == "في المنطقة 0"
    assert conv(lex, "انضم إلى المجال", "az-802") == "انضم إلى الـ Domain"
    assert conv(lex, "انضم إلى المجال", "ccna-200-301-v1.1") == "انضم إلى المجال"


def test_protected_regions_untouched(lex):
    text = "\n".join([
        "### 1.1 — الراوتر (Router)",
        "#### الشرح",
        "<a id=\"topic-1.1\"></a>",
        "```text",
        "الراوتر في كتلة كود",
        "```",
        "```mermaid",
        "flowchart LR",
        "  A[\"الراوتر\"] --> B",
        "```",
        "النص `الراوتر` و[الراوتر](01-x.md#الراوتر) و<summary>الراوتر</summary>",
        "- ☐ **1.1** — الراوتر",
    ])
    out = conv(lex, text).split("\n")
    assert out[:10] == text.split("\n")[:10]
    assert out[10] == "النص `الراوتر` و[الـ Router](01-x.md#الراوتر) و<summary>الـ Router</summary>"
    assert out[11] == "- ☐ **1.1** — الراوتر"


def test_glossary_rows_keep_arabic_meaning(lex):
    row = "| Router | — | جهاز يربط الشبكات؛ الراوتر يختار المسار | [3.1](03-x.md) |"
    prose = "يجمع هذا القاموس مصطلحات الراوتر."
    out = conv(lex, row + "\n" + prose, glossary=True).split("\n")
    assert out[0] == row
    assert out[1] == "يجمع هذا القاموس مصطلحات الـ Router."


def test_idempotent_and_check(lex, tmp_path):
    book = tmp_path / "ar" / "ccna-200-301-v1.1"
    book.mkdir(parents=True)
    f = book / "01-x.md"
    f.write_text("الراوتر والسويتش وجدول التوجيه.\n", encoding="utf-8")
    (book / "REVIEW.md").write_text("الراوتر\n", encoding="utf-8")
    assert len(bt.scan([book], lex)) == 3
    assert bt.main(["--apply", str(book)]) == 0
    once = f.read_text(encoding="utf-8")
    assert once == "الـ Router والـ Switch والـ Routing Table.\n"
    assert bt.scan([book], lex) == []
    assert bt.main(["--check", str(book)]) == 0
    assert conv(lex, once) == once
    assert (book / "REVIEW.md").read_text(encoding="utf-8") == "الراوتر\n"


def test_keep_snippet_leaves_line_unchanged():
    lex = bt.load_lexicon()
    text = "اقرأ سياسة إعادة الاختبار قبل الحجز.\nالراوتر يعمل."
    out = bt.convert_text(text, lex, keep=["سياسة إعادة الاختبار"])
    first, second = out.split("\n")
    assert first == "اقرأ سياسة إعادة الاختبار قبل الحجز."
    assert "Router" in second
