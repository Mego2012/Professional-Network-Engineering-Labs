#!/usr/bin/env python3
"""Lab 04-16: BEC header review — authentication results are necessary but not sufficient.

  eml_check.py data/suspicious.eml --org-domain corp.example.com --known-names "Alex Smith,Carmen Diaz"
"""
import argparse
import email
import email.utils
import re
from email import policy


def lookalike(a, b):
    trans = str.maketrans("01l5", "olis")
    na, nb = a.lower().translate(trans).replace("-", "."), b.lower().translate(trans).replace("-", ".")
    return a != b and (na == nb or na.startswith(nb.split(".")[0]))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("eml")
    ap.add_argument("--org-domain", required=True)
    ap.add_argument("--known-names", default="")
    a = ap.parse_args()
    msg = email.message_from_bytes(open(a.eml, "rb").read(), policy=policy.default)
    name, addr = email.utils.parseaddr(str(msg["From"]))
    dom = addr.split("@")[-1]
    reply = email.utils.parseaddr(str(msg.get("Reply-To", "")))[1]
    ar = " ".join(str(h) for h in msg.get_all("Authentication-Results", []))
    results = [f"{k}={v}" for k, v in re.findall(r"(spf|dkim|dmarc)=(\w+)", ar)]
    print("auth results :", ", ".join(results) or "none")
    flags = []
    if lookalike(dom, a.org_domain):
        flags.append(f"lookalike sender domain {dom} (org is {a.org_domain}) - DMARC passes for the attacker's own domain")
    if any(n.strip().lower() in name.lower() for n in a.known_names.split(",") if n.strip()) and dom != a.org_domain:
        flags.append(f"display name '{name}' impersonates an internal person from an external domain")
    if reply and reply.split("@")[-1] != dom:
        flags.append(f"Reply-To {reply} differs from From domain")
    if re.search(r"(?i)urgent|today|before \d", str(msg["Subject"])) and re.search(r"(?i)bank|account|payment", str(msg["Subject"])):
        flags.append("urgency + payment change in subject (BEC pattern)")
    for f in flags:
        print("FLAG         :", f)
    print("verdict      :", "BEC - report, do not act; verify by call-back" if len(flags) >= 2 else "review")


if __name__ == "__main__":
    main()
