#!/usr/bin/env python3
"""Lab 17-12 - command line for the prompt-selection and supervised-agent tasks.

  score            score every candidate in prompts/ against agent/rubric.yaml; write out/<id>.prompt.txt
  check-response   validate a model answer (JSON) against the prompt it answered
  check-workflow   check the agent workflow design (criteria W1-W9)
  run              execute a workflow that passes check-workflow: collect -> redact -> prompt -> (answer file)
                   -> validate -> read-only follow-ups -> named approval -> apply -> verify

No AI service is called. For the model stage paste out/<id>.prompt.txt into an assistant your organisation has
approved for INTERNAL data and save its answer as a file, or use a recorded answer from responses/.
Live mode (R1 over SSH with Netmiko) reads AGENT_USER/AGENT_PASSWORD for show commands and IOS_USER/IOS_PASSWORD
for the approved change, from environment variables only.
"""
from __future__ import annotations

import argparse
import json
import os
import re
import sys
from pathlib import Path

from prompt_kit import LAB, assemble, check_response, check_workflow, load_yaml, redact, score

OUT = LAB / "out"


def fixture_name(device: str, command: str, after: bool = False) -> Path:
    stem = f"{device}__" + re.sub(r"[^A-Za-z0-9.-]+", "_", command).strip("_")
    return LAB / "data" / (stem + (".after.txt" if after else ".txt"))


def cmd_score(_args) -> int:
    rubric, index = load_yaml(LAB / "agent" / "rubric.yaml"), load_yaml(LAB / "data" / "index.yaml")
    OUT.mkdir(exist_ok=True)
    rows = []
    for path in sorted((LAB / "prompts").glob("*.yaml")):
        cand = load_yaml(path)
        rows.append(score(cand, rubric, index, LAB / "data"))
        (OUT / f"{cand['id']}.prompt.txt").write_text(assemble(cand, index, LAB / "data"), encoding="utf-8")
    keys = list(rubric["criteria"])
    print("cand  " + "  ".join(f"{k[:8]:>8}" for k in keys) + "   total  lines  verdict")
    for r in sorted(rows, key=lambda r: (r["verdict"] != "OK", -r["total"])):
        print(f"{r['id']:<5} " + "  ".join(f"{r['scores'][k]:>8}" for k in keys)
              + f"   {r['total']:>5}  {r['context_lines']:>5}  {r['verdict']}")
        for n in r["notes"]:
            print(f"        - {n}")
    print(f"\nassembled prompts written to {OUT}/")
    return 0


def cmd_check_response(args) -> int:
    prompt = Path(args.prompt).read_text(encoding="utf-8")
    results = check_response(Path(args.answer).read_text(encoding="utf-8"), prompt)
    for ok, msg in results:
        print(f"{'PASS' if ok else 'FAIL'}  {msg}")
    failed = sum(not ok for ok, _ in results)
    print(f"\n{failed} check(s) failed - {'answer may be used' if not failed else 'answer rejected: escalate'}")
    return 1 if failed else 0


def cmd_check_workflow(args) -> int:
    errors = check_workflow(load_yaml(Path(args.workflow)))
    for e in errors:
        print(f"FAIL  {e}")
    print(f"{len(errors)} failure(s)")
    return 1 if errors else 0


class Device:
    def __init__(self, live: bool):
        self.live, self.changed = live, False

    def _connect(self, privileged: bool):
        from netmiko import ConnectHandler   # live mode only
        u, p = ("IOS_USER", "IOS_PASSWORD") if privileged else ("AGENT_USER", "AGENT_PASSWORD")
        inv = load_yaml(LAB / "agent" / "inventory.yaml")["R1"]
        return ConnectHandler(host=inv["host"], device_type=inv["device_type"], username=os.environ[u],
                              password=os.environ[p], secret=os.environ[p] if privileged else "")

    def show(self, command: str) -> str:
        if not re.match(r"^show\s", command) or re.search(r"\|\s*(redirect|tee|append)", command):
            return f"(refused: {command!r} is not a read-only show command)"
        if self.live:
            with self._connect(False) as c:
                return c.send_command(command)
        path = fixture_name("R1", command, after=self.changed)
        if self.changed and not path.exists():
            path = fixture_name("R1", command)
        return path.read_text(encoding="utf-8") if path.exists() else f"(no fixture for {command!r})"

    def configure(self, lines: list[str]) -> str:
        self.changed = True
        if not self.live:
            return "(fixture) applied:\n" + "\n".join(lines)
        with self._connect(True) as c:
            c.enable()
            return c.send_config_set(lines)


def cmd_run(args) -> int:
    wf = load_yaml(Path(args.workflow))
    errors = check_workflow(wf)
    if errors:
        print("workflow rejected - fix the design first:\n  " + "\n  ".join(errors))
        return 2
    dev = Device(args.live)
    OUT.mkdir(exist_ok=True)
    collected: dict[str, str] = {}
    prompt_text, answer = "", {}
    for st in wf["stages"]:
        name, kind = st["name"], st["kind"]
        print(f"\n--- stage {name} ({kind})")
        if name == "collect":
            for cmd in st["tools"]:
                collected[cmd] = dev.show(cmd)
                print(f"  R1# {cmd}: {len(collected[cmd].splitlines())} line(s)")
        elif name == "redact":
            total = 0
            for cmd in collected:
                collected[cmd], n = redact(collected[cmd])
                total += n
            print(f"  {total} value(s) redacted")
        elif name == "ask_model":
            cand = load_yaml(LAB / st["prompt"])
            index = {fixture_name("R1", c).name: {"device": "R1", "command": c} for c in collected}
            tmp = LAB / "out" / "collected"
            tmp.mkdir(parents=True, exist_ok=True)
            for c, text in collected.items():
                (tmp / fixture_name("R1", c).name).write_text(text, encoding="utf-8")
            cand = dict(cand, context=list(index), redact=False)        # already redacted in stage 'redact'
            prompt_text = assemble(cand, index, tmp)
            (OUT / "run.prompt.txt").write_text(prompt_text, encoding="utf-8")
            print(f"  prompt written to {OUT / 'run.prompt.txt'}; answer read from {args.response}")
            raw_answer = Path(args.response).read_text(encoding="utf-8")
        elif name == "validate_response":
            results = check_response(raw_answer, prompt_text)
            for ok, msg in results:
                print(f"  {'PASS' if ok else 'FAIL'}  {msg}")
            if not all(ok for ok, _ in results):
                print(f"\nESCALATED to {wf['escalate_to']}: the model answer failed validation")
                return 1
            answer = json.loads(raw_answer)
        elif st.get("source") == "next_commands":
            for cmd in answer.get("next_commands", [])[: int(st.get("max", 3))]:
                out = dev.show(cmd)
                print(f"  R1# {cmd}\n    " + "\n    ".join(redact(out)[0].splitlines()[:6]))
        elif kind == "human":
            change = answer.get("proposed_change", {})
            print("  proposed change on R1:\n    " + "\n    ".join(change.get("commands", [])))
            print(f"  risk: {change.get('risk')}\n  rollback: {change.get('rollback')}")
            who = args.approve_as if args.approve_as else (None if args.deny else input("  approve as (name, Enter = deny): ").strip())
            if not who:
                print(f"\nESCALATED to {wf['escalate_to']}: change not approved")
                return 1
            print(f"  approved by {who}")
        elif kind == "change":
            print("  " + dev.configure(answer["proposed_change"]["commands"]).replace("\n", "\n  "))
        elif kind == "read":
            for cmd in st.get("tools", []):
                print(f"  R1# {cmd}\n    " + "\n    ".join(dev.show(cmd).splitlines()))
    print("\nworkflow complete")
    return 0


def main(argv: list[str] | None = None) -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = ap.add_subparsers(dest="cmd", required=True)
    sub.add_parser("score").set_defaults(func=cmd_score)
    p = sub.add_parser("check-response")
    p.add_argument("answer")
    p.add_argument("--prompt", default=str(OUT / "B.prompt.txt"))
    p.set_defaults(func=cmd_check_response)
    p = sub.add_parser("check-workflow")
    p.add_argument("workflow", nargs="?", default=str(LAB / "agent" / "workflow.yaml"))
    p.set_defaults(func=cmd_check_workflow)
    p = sub.add_parser("run")
    p.add_argument("--workflow", default=str(LAB / "agent" / "workflow.yaml"))
    p.add_argument("--response", required=True, help="file with the model's answer")
    p.add_argument("--live", action="store_true")
    p.add_argument("--approve-as")
    p.add_argument("--deny", action="store_true")
    p.set_defaults(func=cmd_run)
    args = ap.parse_args(argv)
    return args.func(args)


if __name__ == "__main__":
    sys.exit(main())
