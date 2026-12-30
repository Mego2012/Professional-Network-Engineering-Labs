#!/usr/bin/env python3
"""Lab 04-08: send a small attack/benign corpus to YOUR lab web front end and summarise the answers.

  waf_test.py https://shop.corp.example.com [--insecure] [--file data/payloads.txt]
Expect 403 for attacks once the WAF blocks, 200/404 for legitimate requests, 405 for disallowed methods.
--insecure skips certificate checks for a lab CA; never use it against anything but your lab.
"""
import argparse
import os
import ssl
import urllib.error
import urllib.request

HERE = os.path.dirname(os.path.abspath(__file__))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("base")
    ap.add_argument("--insecure", action="store_true")
    ap.add_argument("--file", default=os.path.join(HERE, "..", "data", "payloads.txt"))
    a = ap.parse_args()
    if not a.base.startswith(("http://", "https://")):
        raise SystemExit("base must be an http(s) URL")
    ctx = ssl.create_default_context()
    if a.insecure:
        ctx.check_hostname = False
        ctx.verify_mode = ssl.CERT_NONE
    for line in open(a.file, encoding="utf-8"):
        if not line.strip() or line.startswith("#"):
            continue
        label, method, path, body = line.rstrip("\n").split("|", 3)
        req = urllib.request.Request(a.base + path, method=method, data=body.encode() or None)  # noqa: S310
        try:
            with urllib.request.urlopen(req, context=ctx, timeout=5) as r:  # noqa: S310 - scheme checked above
                code, text = r.status, r.read(60).decode(errors="replace")
        except urllib.error.HTTPError as e:
            code, text = e.code, e.read(60).decode(errors="replace")
        except OSError as e:
            code, text = "ERR", str(e)
        print(f"{label:20} {method:4} {code}  {text.strip().splitlines()[0] if text.strip() else ''}")


if __name__ == "__main__":
    main()
