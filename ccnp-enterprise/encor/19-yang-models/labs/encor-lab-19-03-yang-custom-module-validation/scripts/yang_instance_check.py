#!/usr/bin/env python3
# Extended copy of encor-lab-19-02 scripts/yang_json_check.py: adds a minimal `must` evaluator and NOTES.
"""Validate an RFC 7951 JSON instance document against YANG modules, using pyang's schema tree.

Checks: module-qualified top-level members, simple vs qualified member names (RFC 7951 section 4),
unknown members, containers / lists / leaf-lists, list keys present and unique, mandatory leaves,
JSON representation per built-in type (int64/uint64/decimal64 as strings, booleans as true/false,
empty as [null]) and the value rules of each type (range, length, pattern, enumeration, IP address
patterns from typedefs) through pyang's own type checker.

`must` is evaluated only for the simple form  ../<sibling> = 'literal'  or  ../<sibling> != 'literal';
every other must/when expression is listed as a NOTE ("not evaluated"). Not checked at all: leafref
targets, identityref bases, min/max-elements and unique. Use yanglint (libyang) or the device for those.

Usage:
  yang_json_check.py -m models/campus-vlans.yang [-m augment.yang] [--deviation dev.yang]
                     [--exclude-feature module:feature] instance.json [instance2.json ...]
Exit code 0 when every instance is valid, 1 when not, 2 when the modules themselves have errors.
"""
from __future__ import annotations

import argparse
import json
import re
import sys
from pathlib import Path

from pyang import context, repository

SIMPLE_MUST = re.compile(r"^\.\./([A-Za-z_][\w.-]*)\s*(!=|=)\s*'([^']*)'$")
NOTES: list[str] = []
DATA_NODES = {"container", "list", "leaf", "leaf-list", "anydata", "anyxml"}
JSON_NUMBER = {"int8", "int16", "int32", "uint8", "uint16", "uint32"}
JSON_STRING_NUMBER = {"int64", "uint64", "decimal64"}
NOT_LEXICALLY_CHECKED = {"union", "leafref", "identityref", "instance-identifier", "empty", "bits", "binary"}


class Schema:
    """Loaded and validated YANG modules."""

    def __init__(self, modules: list[Path], deviations: list[Path] = (), exclude_features: list[str] = (),
                 search_path: list[Path] = ()):
        paths = {str(p.resolve().parent) for p in [*modules, *deviations]} | {str(p) for p in search_path}
        self.ctx = context.Context(repository.FileRepository(":".join(sorted(paths))))
        for item in exclude_features:
            mod, _, feat = item.partition(":")
            self.ctx.exclude_features.setdefault(mod, []).append(feat)
        self.modules = [self._add(p) for p in modules]
        for dev in deviations:
            self.ctx.deviation_modules.append(self._add(dev))
        self.ctx.validate()
        for m in self.modules:
            m.prune()
        self.errors = [f"{pos}: {tag} {args}" for pos, tag, args in self.ctx.errors
                       if not tag.startswith("WARN") and tag not in ("UNUSED_IMPORT", "LINT_")]
        self.by_name = {m.arg: m for m in self.modules}

    def _add(self, path: Path):
        module = self.ctx.add_module(str(path), path.read_text(encoding="utf-8"))
        if module is None:
            raise ValueError(f"cannot parse {path}")
        return module


def data_children(stmt) -> list:
    """Children that appear in instance data: choice and case are transparent."""
    out = []
    for child in getattr(stmt, "i_children", []):
        if child.keyword in ("choice", "case"):
            out.extend(data_children(child))
        elif child.keyword in DATA_NODES:
            out.append(child)
    return out


def module_of(stmt) -> str:
    return stmt.i_module.i_modulename


def builtin_type(type_stmt):
    while getattr(type_stmt, "i_typedef", None) is not None:
        type_stmt = type_stmt.i_typedef.search_one("type")
    return type_stmt.arg


def check_value(leaf, value, path: str) -> list[str]:
    type_stmt = leaf.search_one("type")
    base = builtin_type(type_stmt)
    if isinstance(value, (dict, list)) and base != "empty":
        return [f"{path}: expected a scalar for {leaf.keyword} '{leaf.arg}', got {type(value).__name__}"]
    if base == "empty":
        return [] if value == [None] else [f"{path}: type empty must be encoded as [null]"]
    if base in JSON_NUMBER and (isinstance(value, bool) or not isinstance(value, int)):
        return [f"{path}: {base} must be a JSON number, got {json.dumps(value)}"]
    if base in JSON_STRING_NUMBER and not isinstance(value, str):
        return [f"{path}: {base} must be a JSON string (RFC 7951 section 6.1), got {json.dumps(value)}"]
    if base == "boolean" and not isinstance(value, bool):
        return [f"{path}: boolean must be JSON true/false, got {json.dumps(value)}"]
    if base not in JSON_NUMBER | JSON_STRING_NUMBER | {"boolean", "union"} and not isinstance(value, str):
        return [f"{path}: {base} must be a JSON string, got {json.dumps(value)}"]
    if base in NOT_LEXICALLY_CHECKED:
        return []
    text = ("true" if value else "false") if isinstance(value, bool) else str(value)
    errors: list = []
    spec = type_stmt.i_type_spec
    val = spec.str_to_val(errors, leaf.pos, text, leaf.i_module)
    if val is not None:
        spec.validate(errors, leaf.pos, val, "")
    return [f"{path}: value {json.dumps(value)}: {tidy(err[2][2] if len(err[2]) > 2 else err[1])}" for err in errors]


def tidy(message: str) -> str:
    """'pattern mismatch  for pattern defined at /long/path/x.yang:36' -> '... defined at x.yang:36'."""
    message = re.sub(r"defined at \S*/([^/\s]+\.yang)", r"defined at \1", str(message))
    return " ".join(message.split())


def check_members(schema_children: list, obj, parent_module: str, path: str) -> list[str]:
    if not isinstance(obj, dict):
        return [f"{path}: expected a JSON object, got {type(obj).__name__}"]
    errors = []
    allowed = {}
    for child in schema_children:
        mod = module_of(child)
        allowed[child.arg if mod == parent_module else f"{mod}:{child.arg}"] = child
    for member in obj:
        if member not in allowed:
            hint = ""
            plain = member.split(":", 1)[-1]
            for name in allowed:
                if name.split(":", 1)[-1] == plain:
                    hint = f" (did you mean '{name}'?)"
            errors.append(f"{path}/{member}: unknown member{hint}")
    for name, child in allowed.items():
        mandatory = child.search_one("mandatory")
        if child.keyword == "leaf" and mandatory is not None and mandatory.arg == "true" and name not in obj:
            errors.append(f"{path}/{name}: mandatory leaf missing")
        if name in obj:
            errors.extend(check_node(child, obj[name], f"{path}/{name}"))
            errors.extend(check_must(child, obj, allowed, f"{path}/{name}"))
        if name in obj:
            for when in child.search("when"):
                NOTES.append(f"{path}/{name}: when \"{when.arg}\" not evaluated")
    return errors


def check_must(child, obj: dict, allowed: dict, path: str) -> list[str]:
    """Evaluate '../sibling (=|!=) 'literal'' must expressions; list the rest as NOTES."""
    errors = []
    for must in child.search("must"):
        match = SIMPLE_MUST.match(must.arg.strip())
        if not match:
            NOTES.append(f"{path}: must \"{must.arg}\" not evaluated")
            continue
        sibling, op, literal = match.groups()
        node = next((c for n, c in allowed.items() if c.arg == sibling), None)
        default = node.search_one("default") if node is not None else None
        value = obj.get(sibling, default.arg if default is not None else None)
        if (value == literal) != (op == "="):
            msg = must.search_one("error-message")
            errors.append(f"{path}: must \"{must.arg}\" is false"
                          + (f" - {msg.arg}" if msg is not None else ""))
    return errors


def check_node(node, value, path: str) -> list[str]:
    mod = module_of(node)
    if node.keyword == "container":
        return check_members(data_children(node), value, mod, path)
    if node.keyword == "leaf":
        return check_value(node, value, path)
    if node.keyword == "leaf-list":
        if not isinstance(value, list):
            return [f"{path}: leaf-list must be a JSON array"]
        errors = [e for i, v in enumerate(value) for e in check_value(node, v, f"{path}[{i}]")]
        if len({json.dumps(v) for v in value}) != len(value):
            errors.append(f"{path}: duplicate values in a configuration leaf-list")
        return errors
    if node.keyword == "list":
        if not isinstance(value, list):
            return [f"{path}: list must be a JSON array of objects"]
        errors, seen = [], set()
        keys = [k.arg for k in (getattr(node, "i_key", None) or [])]
        for i, entry in enumerate(value):
            if isinstance(entry, dict):
                missing = [k for k in keys if k not in entry]
                if missing:
                    errors.append(f"{path}[{i}]: list key(s) {missing} missing")
                key = tuple(json.dumps(entry.get(k)) for k in keys)
                label = ",".join(f"{k}={entry.get(k)}" for k in keys) or str(i)
                if keys and not missing and key in seen:
                    errors.append(f"{path}[{label}]: duplicate list key")
                seen.add(key)
            else:
                label = str(i)
            errors.extend(check_members(data_children(node), entry, mod, f"{path}[{label}]"))
        return errors
    return []  # anydata / anyxml: any JSON is accepted


def validate(schema: Schema, document) -> list[str]:
    NOTES.clear()
    if not isinstance(document, dict):
        return ["/: an instance document must be a JSON object"]
    errors = []
    for member, value in document.items():
        mod, sep, name = member.partition(":")
        if not sep:
            errors.append(f"/{member}: top-level members must be module-qualified (module:name)")
            continue
        module = schema.by_name.get(mod)
        node = next((c for c in data_children(module) if c.arg == name), None) if module else None
        if node is None:
            errors.append(f"/{member}: no top-level data node '{name}' in loaded module '{mod}'")
            continue
        errors.extend(check_node(node, value, f"/{member}"))
    return errors


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("-m", "--module", action="append", type=Path, required=True)
    parser.add_argument("--deviation", action="append", type=Path, default=[])
    parser.add_argument("--exclude-feature", action="append", default=[], metavar="MODULE:FEATURE")
    parser.add_argument("instances", nargs="+", type=Path)
    args = parser.parse_args(argv)
    schema = Schema(args.module, args.deviation, args.exclude_feature)
    if schema.errors:
        print("module errors:\n  " + "\n  ".join(schema.errors))
        return 2
    status = 0
    for inst in args.instances:
        try:
            document = json.loads(inst.read_text(encoding="utf-8"))
        except json.JSONDecodeError as exc:
            print(f"{inst}: INVALID JSON: {exc.msg} (line {exc.lineno}, column {exc.colno})")
            status = 1
            continue
        errors = validate(schema, document)
        print(f"{inst}: {'VALID' if not errors else 'INVALID'}")
        for err in errors:
            print(f"  {err}")
        for note in NOTES:
            print(f"  NOTE {note}")
        status |= bool(errors)
    return status


if __name__ == "__main__":
    sys.exit(main())
