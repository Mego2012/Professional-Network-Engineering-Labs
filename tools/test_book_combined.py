"""Tests for the combined-book plan check and link namespacing."""
import book_combined as bc
import book_pdf as bp


def idx(order):
    return {"topics": {s: "" for k, s in order if k == "topic"}, "legacy": {s: "" for k, s in order if k == "legacy"},
            "first": {}, "order": order}


def plan(items):
    p = {"sources": {"new": "x-v2", "old": "x-v1"},
         "parts": [{"id": "P1", "groups": [{"title_ar": "g", "items": items}]}]}
    bc.set_roles(p)
    return p


def test_every_section_once():
    books = {"new": idx([("topic", "1.1"), ("legacy", "a")]), "old": idx([("topic", "1.1")])}
    ok = plan([{"src": "new", "topic": "1.1"}, {"src": "old", "topic": "1.1", "status": "kept"},
               {"src": "new", "legacy": "a"}])
    assert bc.check_plan(ok, books) == []
    missing = plan([{"src": "new", "topic": "1.1"}, {"src": "old", "topic": "1.1", "status": "kept"}])
    assert any("missing from plan: new legacy a" in e for e in bc.check_plan(missing, books))
    twice = plan(ok["parts"][0]["groups"][0]["items"] + [{"src": "new", "topic": "1.1"}])
    assert any("already placed" in e for e in bc.check_plan(twice, books))


def test_old_topics_need_status():
    books = {"new": idx([]), "old": idx([("topic", "2.1")])}
    errors = bc.check_plan(plan([{"src": "old", "topic": "2.1"}]), books)
    assert any("needs status" in e for e in errors)


def test_namespace_ids_and_cross_book_links():
    sources = {"new": "x-v2", "old": "x-v1"}
    firsts = {"new": {"01-a": "topic-1.1"}, "old": {}}
    frag = ('<section id="topic-1.1"><a href="#topic-1.2">x</a><a href="#file-01-a">y</a>'
            f'<a class="ext" href="{bp.BLOB_URL}books/ar/x-v1/03-b.md#topic-3.1">z</a></section>')
    out = bc.namespace(frag, "new", sources, firsts)
    assert 'id="new-topic-1.1"' in out
    assert 'href="#new-topic-1.2"' in out and 'href="#new-topic-1.1"' in out and 'href="#old-topic-3.1"' in out


def test_dangling_links_fall_back_to_other_book():
    body = '<div id="new-file-A1-glossary"></div><a href="#old-file-A1-glossary">g</a><a href="#old-nowhere">n</a>'
    out = bc.resolve_dangling(body, ["new", "old"])
    assert 'href="#new-file-A1-glossary"' in out and 'data-dangling="1"' in out
