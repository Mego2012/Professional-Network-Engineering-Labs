#!/usr/bin/env python3
"""Lab 04-11: inspect a decoded SAML response the way an SP must check it (troubleshooting aid, NOT a validator).

  saml_inspect.py response.xml --sp-entity https://wiki.corp.example.com/saml/metadata \
      --acs https://wiki.corp.example.com/saml/acs --idp https://idp01.corp.example.com/realms/corp [--now ISO]
Checks issuer, audience, recipient/destination, time window (with 60 s skew), status, signature presence and
attributes. Signature *verification* needs xmlsec / the SP library; this script only reports whether one exists.
Uses the standard-library parser on files you exported yourself (do not feed it untrusted XML from the Internet).
"""
import argparse
import xml.etree.ElementTree as ET  # noqa: S405 - lab files only, see docstring
from datetime import datetime, timedelta, timezone

NS = {"samlp": "urn:oasis:names:tc:SAML:2.0:protocol", "saml": "urn:oasis:names:tc:SAML:2.0:assertion",
      "ds": "http://www.w3.org/2000/09/xmldsig#"}
SKEW = timedelta(seconds=60)


def ts(s):
    return datetime.fromisoformat(s.replace("Z", "+00:00"))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("xml")
    ap.add_argument("--sp-entity", required=True)
    ap.add_argument("--acs", required=True)
    ap.add_argument("--idp", required=True)
    ap.add_argument("--now")
    a = ap.parse_args()
    now = ts(a.now) if a.now else datetime.now(timezone.utc)
    root = ET.parse(a.xml).getroot()  # noqa: S314 - lab files only
    asr = root.find("saml:Assertion", NS)
    results = []

    def check(name, ok, detail):
        results.append(ok)
        print(f"{'PASS' if ok else 'FAIL'}  {name:12} {detail}")

    status = root.find("samlp:Status/samlp:StatusCode", NS).get("Value").rsplit(":", 1)[-1]
    check("status", status == "Success", status)
    issuer = asr.findtext("saml:Issuer", namespaces=NS)
    check("issuer", issuer == a.idp, issuer)
    aud = [x.text for x in asr.findall(".//saml:Audience", NS)]
    check("audience", a.sp_entity in aud, ",".join(aud))
    scd = asr.find(".//saml:SubjectConfirmationData", NS)
    check("recipient", scd.get("Recipient") == a.acs and root.get("Destination") == a.acs, scd.get("Recipient"))
    cond = asr.find("saml:Conditions", NS)
    nb, noa = ts(cond.get("NotBefore")), ts(cond.get("NotOnOrAfter"))
    check("time window", nb - SKEW <= now < noa + SKEW, f"{nb:%H:%M:%S}-{noa:%H:%M:%S} now {now:%H:%M:%S}")
    signed = root.find("ds:Signature", NS) is not None or asr.find("ds:Signature", NS) is not None
    check("signature", signed, "present (verify with IdP cert)" if signed else "MISSING - SP must reject unsigned assertions")
    print("      subject     ", asr.findtext(".//saml:NameID", namespaces=NS))
    for at in asr.findall(".//saml:Attribute", NS):
        print(f"      attribute    {at.get('Name')} = {[v.text for v in at.findall('saml:AttributeValue', NS)]}")
    print("result:", "accept" if all(results) else "REJECT")


if __name__ == "__main__":
    main()
