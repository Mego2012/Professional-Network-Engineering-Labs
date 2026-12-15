"""Unit tests for the question-bank validator (run: python3 -m pytest tools)."""
from __future__ import annotations

import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

import questions  # noqa: E402


def _q(answer: str, lengths: dict[str, int], qtype: str = "single") -> dict:
    return {"type": qtype, "answer": [answer],
            "choices": [{"id": k, "text": "x" * n} for k, n in lengths.items()]}


def test_length_cue_counts_unique_longest_correct_choice():
    qs = [_q("A", {"A": 40, "B": 10, "C": 10, "D": 10}),   # cued
          _q("B", {"A": 40, "B": 10, "C": 10, "D": 10}),   # not cued
          _q("A", {"A": 40, "B": 40, "C": 10, "D": 10})]   # tie: not cued
    assert questions.length_cue(qs) == (1, 3)


def test_length_cue_ignores_true_false_and_multiple():
    qs = [_q("A", {"A": 40, "B": 1}, "true-false"),
          {"type": "multiple", "answer": ["A", "B"], "choices": [{"id": "A", "text": "xx"}, {"id": "B", "text": "x"},
                                                                {"id": "C", "text": "x"}]},
          {"type": "config-task", "model_answer": "x"}]
    assert questions.length_cue(qs) == (0, 0)

