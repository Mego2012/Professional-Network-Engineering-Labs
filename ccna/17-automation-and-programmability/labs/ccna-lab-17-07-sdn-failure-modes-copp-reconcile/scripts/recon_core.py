"""Offline core of the Lab 17-07 reconciler: parse, plan and the per-device state machine.

A reconciler is a closed loop: observe the device (southbound read), compare with the
desired state, act (southbound write), verify - forever. The hard part is not the push,
it is deciding what to do when a device is unreachable, rejects credentials or keeps
drifting back because something else is fighting the controller.
"""
from __future__ import annotations

from dataclasses import dataclass, field

IN_SYNC, DRIFTED, UNREACHABLE, AUTH_FAILED, QUARANTINED, MAINTENANCE = (
    "IN_SYNC", "DRIFTED", "UNREACHABLE", "AUTH_FAILED", "QUARANTINED", "MAINTENANCE")
BACKOFF_BASE, BACKOFF_MAX = 30, 600          # seconds
FIGHT_WINDOW, FIGHT_LIMIT = 600, 3           # 3 remediations within 10 minutes -> quarantine


def norm(line: str) -> str:
    """Collapse repeated spaces but keep the indentation depth (IOS prints some lines with double spaces)."""
    indent = len(line) - len(line.lstrip(" "))
    return " " * indent + " ".join(line.split())


def parse_running(text: str) -> tuple[list[str], dict[str, list[str]]]:
    """Return (global lines, {parent: children}); children keep relative indentation (one space less)."""
    tops: list[tuple[str, list[str]]] = []
    for raw in text.splitlines():
        line = raw.rstrip()
        if not line.strip() or line.lstrip().startswith("!") or line == "end":
            continue
        if line.startswith(" "):
            if tops:
                tops[-1][1].append(norm(line[1:]))
        else:
            tops.append((norm(line), []))
    globals_ = [p for p, ch in tops if not ch]
    blocks = {p: ch for p, ch in tops if ch}
    return globals_, blocks


def plan(desired: dict, running_text: str) -> list[str]:
    """Configuration commands that bring the running-config to the desired state."""
    have_globals, have_blocks = parse_running(running_text)
    want_globals = [norm(g) for g in desired["globals"]]
    commands = [g for g in want_globals if g not in have_globals]
    prefixes = tuple(desired.get("managed_prefixes", []))
    commands += [f"no {g}" for g in have_globals if prefixes and g.startswith(prefixes) and g not in want_globals]
    for block in desired["blocks"]:
        parent = norm(block["parent"])
        children = [norm(c) for c in block["children"]]
        if have_blocks.get(parent) == children:
            continue
        if parent.startswith("ip access-list "):
            # ACL order matters and IOS appends new entries: rebuild the whole list
            commands.append(f"no {parent}")
        commands.append(parent)
        commands += [f" {c}" for c in children]
    return commands


def classify_error(message: str) -> str:
    text = message.lower()
    if "authentication" in text or ("auth" in text and "fail" in text):
        return AUTH_FAILED
    return UNREACHABLE


@dataclass
class DeviceState:
    state: str = DRIFTED
    failures: int = 0
    next_attempt: float = 0.0
    remediations: list[float] = field(default_factory=list)
    maintenance: bool = False
    last_plan: list[str] = field(default_factory=list)

    def due(self, now: float) -> bool:
        return not self.maintenance and self.state != AUTH_FAILED and now >= self.next_attempt

    def may_push(self) -> bool:
        return self.state != QUARANTINED


def transition(dev: DeviceState, outcome: str, now: float) -> str:
    """Apply one reconcile outcome; return the new state. Outcomes: in_sync, remediated, drift, unreachable, auth_failed."""
    if outcome == "unreachable":
        dev.failures += 1
        dev.state = UNREACHABLE
        dev.next_attempt = now + min(BACKOFF_BASE * 2 ** (dev.failures - 1), BACKOFF_MAX)
    elif outcome == "auth_failed":
        dev.state = AUTH_FAILED          # retrying would only lock the account; wait for an operator
    elif outcome == "remediated":
        dev.failures = 0
        dev.remediations = [t for t in dev.remediations if now - t < FIGHT_WINDOW] + [now]
        dev.state = QUARANTINED if len(dev.remediations) >= FIGHT_LIMIT else IN_SYNC
    elif outcome == "drift":
        dev.failures = 0
        dev.state = QUARANTINED if dev.state == QUARANTINED else DRIFTED
    elif outcome == "in_sync":
        dev.failures = 0
        if dev.state != QUARANTINED:
            dev.state = IN_SYNC
    else:
        raise ValueError(f"unknown outcome {outcome}")
    return dev.state


def release(dev: DeviceState) -> None:
    """Operator action: clear AUTH_FAILED / QUARANTINED and retry at the next cycle."""
    dev.state, dev.failures, dev.next_attempt, dev.remediations = DRIFTED, 0, 0.0, []
