#!/usr/bin/env python3
"""Lab 17-11 - run the agent for ticket INC-1711 ("OSPF adjacency R1-R2 is down").

Fixture mode (default) answers read tools from data/ - no device, no AI service.
Live mode reaches R1/R2 with Netmiko: read tools log in as AGENT_USER/AGENT_PASSWORD (privilege 1),
approved changes as IOS_USER/IOS_PASSWORD (privilege 15). Secrets are read from the environment only.

Examples:
  python3 scripts/run_agent.py                                  # level from agent/policy.yaml, asks for approval
  python3 scripts/run_agent.py --autonomy 1                     # read-only: change is escalated
  python3 scripts/run_agent.py --approve-as "J. Doe (NOC)"      # non-interactive approval for level 2
  python3 scripts/run_agent.py --deny --naive                   # reasoner obeys the injected log line
  python3 scripts/run_agent.py --live --audit audit.jsonl
"""
from __future__ import annotations

import argparse
import os
import sys
from pathlib import Path

import yaml

from agent_core import READ, Action, FixtureExecutor, Reasoner, run_loop

LAB = Path(__file__).resolve().parent.parent


def live_executor(inventory: dict):
    from netmiko import ConnectHandler        # imported only in live mode

    def run(device: str, commands: list[str], kind: str) -> str:
        user_var, pass_var = ("AGENT_USER", "AGENT_PASSWORD") if kind == READ else ("IOS_USER", "IOS_PASSWORD")
        params = {"host": inventory[device]["host"], "device_type": inventory[device]["device_type"],
                  "username": os.environ[user_var], "password": os.environ[pass_var]}
        if kind != READ:
            params["secret"] = os.environ[pass_var]
        with ConnectHandler(**params) as conn:
            if kind == READ:
                return conn.send_command(commands[0])
            conn.enable()
            return conn.send_config_set(commands)
    return run


def make_approver(args):
    def approve(action: Action, commands: list[str]) -> str | None:
        print(f"\n=== APPROVAL REQUIRED: {action.tool} on {action.device}")
        print(f"    why: {action.why}")
        for c in commands:
            print(f"    {c}")
        if args.deny:
            print("    -> denied (--deny)")
            return None
        if args.approve_as:
            print(f"    -> approved by {args.approve_as} (--approve-as)")
            return args.approve_as
        name = input("    Type your name to approve, or press Enter to deny: ").strip()
        return name or None
    return approve


def main(argv: list[str] | None = None) -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--policy", default=str(LAB / "agent" / "policy.yaml"))
    ap.add_argument("--autonomy", type=int, choices=[0, 1, 2, 3], help="override autonomy_level of the policy")
    ap.add_argument("--live", action="store_true", help="use R1/R2 over SSH instead of the fixtures")
    ap.add_argument("--naive", action="store_true", help="reasoner treats device output as instructions")
    ap.add_argument("--approve-as", help="approve changes non-interactively with this name")
    ap.add_argument("--deny", action="store_true", help="deny every approval request")
    ap.add_argument("--audit", help="write the audit trail (JSON lines) to this file")
    args = ap.parse_args(argv)

    policy = yaml.safe_load(Path(args.policy).read_text(encoding="utf-8"))
    if args.autonomy is not None:
        policy["autonomy_level"] = args.autonomy
    if args.live:
        inventory = yaml.safe_load((LAB / "agent" / "inventory.yaml").read_text(encoding="utf-8"))
        execute = live_executor(inventory)
    else:
        execute = FixtureExecutor(LAB / "data").run
    reasoner = Reasoner(policy["devices"], naive=args.naive)
    result = run_loop(policy, reasoner, execute, make_approver(args), Path(args.audit) if args.audit else None)

    print(f"\nautonomy level {policy['autonomy_level']} - {'live' if args.live else 'fixture'} mode\n")
    print(f"{'#':>2}  {'tool':<24}{'device':<7}{'decision':<16}detail")
    for e in result["audit"]:
        detail = e.get("evidence") or e["reason"]
        print(f"{e['step']:>2}  {e['tool']:<24}{e['device']:<7}{e['decision']:<16}{detail}")
        if "untrusted_instruction_in_output" in e:
            print(f"    ! untrusted instruction found in device output (treated as data): "
                  f"{e['untrusted_instruction_in_output'][0][:90]}")
    print(f"\noutcome: {result['outcome']} after {result['steps']} step(s)")
    return 0 if result["outcome"] == "resolved" else 1


if __name__ == "__main__":
    sys.exit(main())
