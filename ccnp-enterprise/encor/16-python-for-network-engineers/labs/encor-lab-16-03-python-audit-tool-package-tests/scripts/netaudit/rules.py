"""Audit rules: built-in Python rules registered with a decorator, plus data-driven policy rules."""
from __future__ import annotations

import re
from collections.abc import Callable, Iterable, Iterator

from netaudit.model import DeviceConfig, Finding, Severity

RuleFunc = Callable[[DeviceConfig], Iterable[str]]
REGISTRY: dict[str, tuple[Severity, str, RuleFunc]] = {}


def rule(rule_id: str, severity: Severity, title: str) -> Callable[[RuleFunc], RuleFunc]:
    """Decorator that registers a rule function under *rule_id*."""
    def register(func: RuleFunc) -> RuleFunc:
        if rule_id in REGISTRY:
            raise ValueError(f"duplicate rule id {rule_id}")
        REGISTRY[rule_id] = (severity, title, func)
        return func
    return register


@rule("AUD-001", Severity.HIGH, "VTY lines accept SSH only")
def vty_ssh_only(cfg: DeviceConfig) -> Iterator[str]:
    for block in cfg.blocks_starting("line vty"):
        transports = [c for c in block.children if c.startswith("transport input")]
        if transports != ["transport input ssh"]:
            yield f"{block.header}: {transports or 'no transport input (platform default)'}"


@rule("AUD-002", Severity.HIGH, "Plain-text HTTP server disabled")
def no_http_server(cfg: DeviceConfig) -> Iterator[str]:
    if not cfg.has_line("no ip http server"):
        yield "'no ip http server' missing"


@rule("AUD-003", Severity.MEDIUM, "At least two NTP servers")
def ntp_servers(cfg: DeviceConfig) -> Iterator[str]:
    servers = [line for line in cfg.global_lines if line.startswith("ntp server ")]
    if len(servers) < 2:
        yield f"{len(servers)} NTP server(s) configured, 2 required"


@rule("AUD-004", Severity.MEDIUM, "Local users use 'secret', not 'password'")
def user_secret(cfg: DeviceConfig) -> Iterator[str]:
    for line in cfg.global_lines:
        if line.startswith("username ") and " password " in line:
            yield f"user '{line.split()[1]}' is stored with 'password'"


@rule("AUD-005", Severity.LOW, "Every routed interface has a description")
def interface_description(cfg: DeviceConfig) -> Iterator[str]:
    for block in cfg.blocks_starting("interface "):
        routed = any(c.startswith("ip address ") for c in block.children)
        if routed and not any(c.startswith("description ") for c in block.children):
            yield f"{block.header.split()[1]} has an IP address but no description"


def policy_rules(policy: dict) -> Iterator[tuple[str, Severity, str, RuleFunc]]:
    """Turn the JSON policy file into rule functions (required / forbidden regular expressions)."""
    for item in policy["rules"]:
        pattern = re.compile(item["pattern"])
        severity = Severity[item["severity"]]

        def check(cfg: DeviceConfig, pattern: re.Pattern = pattern, mode: str = item["mode"]) -> Iterator[str]:
            hit = any(pattern.search(line) for line in cfg.global_lines)
            if mode == "required" and not hit:
                yield f"required line matching /{pattern.pattern}/ not found"
            elif mode == "forbidden" and hit:
                yield f"forbidden line matching /{pattern.pattern}/ present"

        yield item["id"], severity, item["title"], check


def run_rules(cfg: DeviceConfig, policy: dict | None = None) -> list[Finding]:
    checks = [(rid, sev, title, func) for rid, (sev, title, func) in REGISTRY.items()]
    if policy:
        checks.extend(policy_rules(policy))
    findings = []
    for rule_id, severity, _title, func in sorted(checks, key=lambda c: c[0]):
        for message in func(cfg):
            findings.append(Finding(cfg.hostname, rule_id, severity, message))
    return findings
