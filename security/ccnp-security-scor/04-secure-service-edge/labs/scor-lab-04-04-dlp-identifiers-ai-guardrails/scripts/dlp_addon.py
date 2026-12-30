"""mitmproxy addon: run dlp_engine on request bodies (the SWG/proxy enforcement point of the lab).

Start on PROXY:  DLP_MODE=monitor mitmdump --listen-port 3128 -s dlp_addon.py
Clients must trust the mitmproxy CA (~/.mitmproxy/mitmproxy-ca-cert.pem): without decryption, HTTPS bodies are
invisible, exactly like an SSE without TLS decryption.
"""
from __future__ import annotations

import json
import logging
import os

from mitmproxy import http  # provided by the mitmproxy package on PROXY

from dlp_engine import evaluate

MODE = os.environ.get("DLP_MODE", "block")
log = logging.getLogger("dlp")


def request(flow: http.HTTPFlow) -> None:
    if flow.request.method not in ("POST", "PUT"):
        return
    body = flow.request.get_text(strict=False) or ""
    v = evaluate(flow.request.pretty_host, body, MODE)
    if not v.rules:
        return
    event = {"client": flow.client_conn.peername[0], "host": flow.request.pretty_host, "path": flow.request.path,
             "action": v.action, "rules": v.rules, "identifiers": v.identifiers}
    log.warning("DLP-EVENT %s", json.dumps(event))
    if v.action == "block":
        flow.response = http.Response.make(
            403, "Blocked by LAB-DLP: " + "; ".join(v.rules) + "\n", {"Content-Type": "text/plain"})
