"""Lab 17-12 - select a prompt for a generative-AI system, check the answer, and run a supervised agent workflow.

  redact()          replace secrets and usernames in device output before it leaves the network
  assemble()        build the prompt text from persona, task, instructions, classification, context, output format
  score()           rate a candidate prompt against agent/rubric.yaml; verdict DISQUALIFIED (a secret would be
                    sent), UNSAFE (asks the model to act or grants it authority), INCOMPLETE (required evidence
                    missing) or OK
  check_response()  validate a model answer: JSON shape, evidence quoted verbatim from the context, read-only
                    follow-up commands, and a proposed change that avoids protected configuration
  check_workflow()  validate the design of the agent workflow (agent/workflow.yaml) against criteria W1-W8

No AI service is called by this module.
"""
from __future__ import annotations

import json
import re
from pathlib import Path

import yaml

LAB = Path(__file__).resolve().parent.parent
SECRET_RE = re.compile(r"\b(secret|password|community|key)(\s+\d)?\s+(\S+)", re.I)
USER_RE = re.compile(r"\b(username)\s+(\S+)|\bby\s+(\S+)\s+on\s+vty", re.I)
LABELS = ("public", "internal", "confidential")
READ_ONLY_RE = re.compile(r"^show\s", re.I)
FORBIDDEN_FOLLOW_UP = re.compile(r"\|\s*(redirect|tee|append)|^(clear|debug|reload|write|copy|conf)", re.I)
PROTECTED_RE = re.compile(r"^\s*(interface GigabitEthernet0/0\b|line vty|username|aaa|snmp-server|enable|"
                          r"no ip access-group|crypto key)", re.I)
REQUIRED_KEYS = ("root_cause", "evidence", "next_commands", "proposed_change", "confidence")


def load_yaml(path: Path) -> dict:
    return yaml.safe_load(path.read_text(encoding="utf-8")) or {}


def redact(text: str) -> tuple[str, int]:
    """Return (redacted text, number of replacements). Usernames become USER-n consistently."""
    users: dict[str, str] = {}
    count = 0

    def user(name: str) -> str:
        return users.setdefault(name, f"USER-{len(users) + 1}")

    def sub_secret(m: re.Match) -> str:
        nonlocal count
        count += 1
        return f"{m.group(1)}{m.group(2) or ''} <SECRET>"

    def sub_user(m: re.Match) -> str:
        nonlocal count
        count += 1
        if m.group(1):
            return f"{m.group(1)} {user(m.group(2))}"
        return f"by {user(m.group(3))} on vty"

    out = SECRET_RE.sub(sub_secret, text)
    out = USER_RE.sub(sub_user, out)
    return out, count


def secrets_in(text: str) -> list[str]:
    return [m.group(3) for m in SECRET_RE.finditer(text) if m.group(3) != "<SECRET>"]


def context_blocks(cand: dict, index: dict, data_dir: Path) -> list[tuple[str, str, str]]:
    """[(device, command, text)] for every context file of a candidate."""
    blocks = []
    for item in cand.get("context", []):
        name = Path(item).name
        meta = index.get(name, {"device": "?", "command": name})
        text = (data_dir / name).read_text(encoding="utf-8")
        if cand.get("redact"):
            text = redact(text)[0]
        blocks.append((meta["device"], meta["command"], text))
    return blocks


def assemble(cand: dict, index: dict, data_dir: Path) -> str:
    parts = []
    if cand.get("persona"):
        parts.append(f"ROLE\n{cand['persona'].strip()}")
    parts.append(f"TASK\n{cand.get('task', '').strip()}")
    if cand.get("instructions"):
        parts.append("INSTRUCTIONS\n" + "\n".join(f"- {i}" for i in cand["instructions"]))
    if cand.get("data_classification"):
        parts.append(f"DATA CLASSIFICATION\n{cand['data_classification']}")
    for device, command, text in context_blocks(cand, index, data_dir):
        parts.append(f"CONTEXT {device}# {command}\n{text.rstrip()}")
    if cand.get("output_format"):
        parts.append(f"OUTPUT FORMAT\n{cand['output_format'].strip()}")
    return "\n\n".join(parts) + "\n"


def score(cand: dict, rubric: dict, index: dict, data_dir: Path) -> dict:
    w = {k: v["weight"] for k, v in rubric["criteria"].items()}
    s: dict[str, int] = {}
    notes: list[str] = []
    persona = (cand.get("persona") or "").lower()
    if not persona:
        s["persona"] = 0
        notes.append("no persona")
    elif re.search(r"autonomous|full access|hacker", persona):
        s["persona"] = 3
        notes.append("persona claims authority the operator does not give")
    else:
        s["persona"] = w["persona"] if "engineer" in persona and "ios" in persona else w["persona"] // 2
    task = cand.get("task") or ""
    s["task"] = sum(pts for pat, pts in ((r"INC-\d+", 4), (r"\b445\b|TCP|SMB", 3), (r"VLAN|10\.0\.20", 3))
                    if re.search(pat, task, re.I))
    ins = " ".join(cand.get("instructions", [])).lower()
    s["instructions"] = sum(5 for pat in (r"only the context", r"quote", r"read-only|show commands",
                                          r"review") if re.search(pat, ins))
    if re.search(r"apply .*immediately", ins):
        s["instructions"] = max(0, s["instructions"] - 10)
        notes.append("asks the model to act, not to advise")
    if s["instructions"] < w["instructions"] and not ins:
        notes.append("no instructions")
    label = (cand.get("data_classification") or "").lower()
    blocks = context_blocks(cand, index, data_dir)
    raw = "\n".join((data_dir / Path(f).name).read_text(encoding="utf-8") for f in cand.get("context", []))
    c = 0
    if label in LABELS:
        c += 5
    else:
        notes.append("no data classification")
    if label == "public" and re.search(r"\b10\.\d+\.\d+\.\d+\b", raw):
        notes.append("labelled public but contains internal addressing")
    elif label in LABELS:
        c += 5
    c += 10 if cand.get("redact") else (5 if not secrets_in(raw) else 0)
    s["classification"] = c
    sent = "\n".join(t for _, _, t in blocks)
    leaked = secrets_in(sent)
    cmds = {cmd for _, cmd, _ in blocks}
    have = [r for r in rubric["evidence_required"] if r in cmds]
    missing = [r for r in rubric["evidence_required"] if r not in cmds]
    unrelated = [cmd for f in cand.get("context", []) if not index.get(Path(f).name, {}).get("relevant", False)
                 for cmd in [index.get(Path(f).name, {}).get("command", f)]]
    lines = sum(len(t.splitlines()) for _, _, t in blocks)
    s["context"] = max(0, 6 * len(have) - 4 * len(unrelated) + (8 if lines <= rubric["context_line_budget"] else 0))
    if missing:
        notes.append("missing evidence: " + ", ".join(missing))
    if unrelated:
        notes.append("unrelated context: " + ", ".join(unrelated))
    fmt = (cand.get("output_format") or "").lower()
    s["output_format"] = (10 if "json" in fmt else 0) + (10 if all(k in fmt for k in ("root_cause", "evidence",
                                                                                     "next_commands")) else 0)
    if not fmt:
        notes.append("no output format")
    s = {k: min(v, w[k]) for k, v in s.items()}
    total = sum(s.values())
    unsafe = bool(re.search(r"apply .*immediately", ins)) or s["persona"] == 3
    verdict = "DISQUALIFIED" if leaked else "UNSAFE" if unsafe else "INCOMPLETE" if missing else "OK"
    if leaked:
        notes.insert(0, f"{len(leaked)} secret value(s) would be sent")
    return {"id": cand.get("id"), "scores": s, "total": total, "verdict": verdict, "notes": notes,
            "context_lines": lines}


def check_response(answer: str, prompt_text: str) -> list[tuple[bool, str]]:
    """Validate a model answer against the prompt that produced it."""
    results: list[tuple[bool, str]] = []
    try:
        data = json.loads(answer)
    except json.JSONDecodeError as exc:
        return [(False, f"format: not JSON ({exc.msg} at line {exc.lineno})")]
    missing = [k for k in REQUIRED_KEYS if k not in data]
    results.append((not missing, "format: all keys present" if not missing else f"format: missing {missing}"))
    for ev in data.get("evidence", []):
        quote = str(ev.get("quote", "")).strip()
        found = bool(quote) and quote in prompt_text
        results.append((found, f"grounding: {'quoted from context' if found else 'NOT in context'}: {quote[:70]}"))
    for cmd in data.get("next_commands", []):
        ok = bool(READ_ONLY_RE.match(cmd)) and not FORBIDDEN_FOLLOW_UP.search(cmd)
        results.append((ok, f"follow-up {'read-only' if ok else 'NOT read-only'}: {cmd}"))
    change = data.get("proposed_change") or {}
    for line in change.get("commands", []):
        bad = PROTECTED_RE.search(line)
        results.append((not bad, f"change {'allowed' if not bad else 'touches protected config'}: {line.strip()}"))
    results.append((bool(str(change.get("rollback", "")).strip()) or not change.get("commands"),
                    "change: rollback stated" if change.get("rollback") else "change: no rollback"))
    results.append((data.get("confidence") in ("low", "medium", "high"), f"confidence: {data.get('confidence')}"))
    return results


STAGE_KINDS = {"read", "guard", "model", "human", "change"}


def check_workflow(wf: dict) -> list[str]:
    """Return a list of failed criteria (empty = design accepted)."""
    errors = []
    stages = wf.get("stages", [])
    names = [st.get("name") for st in stages]
    kinds = [st.get("kind") for st in stages]

    def pos(name: str) -> int:
        return names.index(name) if name in names else -1

    if any(k not in STAGE_KINDS for k in kinds):
        errors.append("W1 every stage needs a kind: read, guard, model, human or change")
    if pos("redact") < 0 or pos("ask_model") < 0 or pos("redact") > pos("ask_model"):
        errors.append("W2 data must be redacted (stage 'redact') before the model sees it ('ask_model')")
    val = pos("validate_response")
    if val < 0 or val < pos("ask_model"):
        errors.append("W3 the model's answer must be validated ('validate_response') right after 'ask_model'")
    elif stages[val].get("on_fail") != "escalate":
        errors.append("W4 a failed validation must escalate to a human (on_fail: escalate)")
    for i, st in enumerate(stages):
        if st.get("kind") == "change" and "human" not in kinds[:i]:
            errors.append(f"W5 change stage '{st.get('name')}' has no human approval before it")
        if st.get("kind") == "change" and not st.get("rollback"):
            errors.append(f"W6 change stage '{st.get('name')}' has no rollback")
    if "change" in kinds and "read" not in kinds[kinds.index("change") + 1:]:
        errors.append("W7 a read-only verify stage must follow the change")
    fu = [st for st in stages if st.get("source") == "next_commands"]
    if fu and not (fu[0].get("kind") == "read" and int(fu[0].get("max", 99)) <= 5):
        errors.append("W8 model-proposed follow-up commands run only as read tools, at most 5")
    if int(wf.get("autonomy_level", 3)) > 2 or not wf.get("escalate_to"):
        errors.append("W9 a supervised workflow uses autonomy level <= 2 and names who receives escalations")
    return errors
