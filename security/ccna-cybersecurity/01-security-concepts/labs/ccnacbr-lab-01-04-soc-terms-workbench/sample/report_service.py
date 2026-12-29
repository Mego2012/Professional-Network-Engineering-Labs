"""Deliberately insecure sample for the DevSecOps step of lab ccnacbr-lab-01-04.

Do not deploy. Each function contains one classic mistake for a SAST tool (bandit) to find.
The `# noqa` comments only silence this repository's own linter; bandit ignores them.
"""
import hashlib
import pickle
import subprocess

import yaml


def ping_host(host: str) -> str:
    # Command injection: user input reaches a shell.
    return subprocess.run(f"ping -c1 {host}", shell=True, capture_output=True, text=True).stdout  # noqa: S602


def load_settings(text: str) -> dict:
    # Unsafe YAML loader can build arbitrary Python objects.
    return yaml.load(text, Loader=yaml.Loader)  # noqa: S506


def restore_session(blob: bytes) -> object:
    # Untrusted deserialisation.
    return pickle.loads(blob)  # noqa: S301


def password_fingerprint(password: str) -> str:
    # Weak hash for passwords.
    return hashlib.md5(password.encode()).hexdigest()  # noqa: S324


def bind_all() -> tuple[str, int]:
    # Listens on every interface.
    return ("0.0.0.0", 8080)  # noqa: S104
