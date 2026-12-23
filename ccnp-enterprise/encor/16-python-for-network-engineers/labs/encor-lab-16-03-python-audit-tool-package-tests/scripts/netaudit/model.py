"""Data model: dataclasses and an Enum shared by the parser, the rules and the report."""
from __future__ import annotations

from dataclasses import asdict, dataclass, field
from enum import IntEnum


class Severity(IntEnum):
    """Ordered severities: IntEnum lets the CLI compare them (finding.severity >= threshold)."""
    LOW = 1
    MEDIUM = 2
    HIGH = 3


@dataclass
class Block:
    """A top-level configuration line and its indented children ("interface Gi1" + its lines)."""
    header: str
    children: list[str] = field(default_factory=list)


@dataclass
class DeviceConfig:
    hostname: str
    global_lines: list[str] = field(default_factory=list)
    blocks: list[Block] = field(default_factory=list)

    def blocks_starting(self, prefix: str) -> list[Block]:
        return [b for b in self.blocks if b.header.startswith(prefix)]

    def has_line(self, line: str) -> bool:
        return line in self.global_lines


@dataclass(frozen=True)
class Finding:
    device: str
    rule_id: str
    severity: Severity
    message: str

    def to_dict(self) -> dict:
        data = asdict(self)
        data["severity"] = self.severity.name
        return data
