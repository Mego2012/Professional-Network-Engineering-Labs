"""Parse IOS / IOS XE running-config text into a DeviceConfig."""
from __future__ import annotations

import re
from collections.abc import Iterator

from netaudit.model import Block, DeviceConfig

HOSTNAME_RE = re.compile(r"^hostname (\S+)$", re.MULTILINE)


class ParseError(ValueError):
    """Raised when the text is not a running configuration."""


def iter_blocks(text: str) -> Iterator[Block]:
    """Yield one Block per top-level line; indented lines become the previous block's children.

    A generator keeps memory flat for very large configurations and lets callers stop early.
    """
    current: Block | None = None
    for raw in text.splitlines():
        line = raw.rstrip()
        if not line or line.startswith("!"):
            continue
        if line.startswith(" "):
            if current is not None:
                current.children.append(line.strip())
            continue
        if current is not None:
            yield current
        current = Block(header=line)
    if current is not None:
        yield current


def parse_config(text: str) -> DeviceConfig:
    match = HOSTNAME_RE.search(text)
    if not match:
        raise ParseError("no 'hostname' line - is this a running-config?")
    cfg = DeviceConfig(hostname=match.group(1))
    for block in iter_blocks(text):
        if block.children:
            cfg.blocks.append(block)
        else:
            cfg.global_lines.append(block.header)
    return cfg
