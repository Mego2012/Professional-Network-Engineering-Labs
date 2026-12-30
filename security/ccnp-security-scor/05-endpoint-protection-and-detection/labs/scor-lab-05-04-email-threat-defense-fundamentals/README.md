# Lab 05-04 — Email Threat Defense Fundamentals

| Item | Value |
|---|---|
| Lab ID | `scor-lab-05-04-email-threat-defense-fundamentals` |
| Track / Module | Security — CCNP Security SCOR — [05 Endpoint Protection and Detection](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Intermediate |
| Estimated time | 180 minutes |
| Platforms | GNS3, CML, VMware Workstation or VirtualBox (4 Linux VMs + IOSv) |
| Requirements | Ubuntu 24.04 with Postfix, rspamd, ClamAV, Dovecot, bind9, swaks; Python 3 + pytest (free); optional Secure Email Threat Defense trial + Microsoft 365 trial tenant |
| Exam mapping | CCNP Security SCOR 350-701 v2.0 — 5.7 |
| Validation status | Static review — `verdict_from_headers.py` and its tests were run here on the lab .eml files (section 10 is real output); MTA configs were not run |

## 1. Objective

- Explain how sender authentication works and what it does **not** stop: SPF (authorised IPs for the envelope
  domain), DKIM (signature over headers/body), DMARC (alignment with the visible From + policy).
- Build an inbound MX that authenticates, scans attachments and flags executive impersonation.
- Map detections to the verdict classes used by **Cisco Secure Email Threat Defense (ETD)**: BEC, Scam, Phishing,
  Malicious, Spam, Graymail, Neutral.
- Configure ETD for Microsoft 365: API integration, message source, policy and automated remediation.

> **Legal/ethics:** all senders, domains and messages are lab-owned; the attachment test uses EICAR only. Do not send
> spoofed mail outside the lab.

**Success criteria (measurable):** `pytest -q` prints `3 passed`; the spoofed partner mail is delivered to Junk (or
rejected) with `dmarc=fail`; the EICAR mail is rejected with `CLAM_VIRUS`; the CEO-display-name mail carries
`VIP_DISPLAY_NAME_EXTERNAL` even though SPF, DKIM and DMARC **pass**; your ETD mapping table matches section 12.

## 2. Scenario

Corp's accounts-payable team received a "portal login" message that looked like it came from a supplier and a
"CEO" asking for an urgent payment. Before Corp licenses ETD for Microsoft 365, the security architect wants the team
to understand which control catches which attack, using an open-source lab with the same signals.

## 3. Required Devices

| Device | Role | Suggested image | Free option | Qty |
|---|---|---|---|---|
| MX | Postfix + rspamd (SPF/DKIM/DMARC, multimap) + ClamAV + Dovecot | Ubuntu Server 24.04 | Yes | 1 |
| DNS-SRV | bind9 with the lab zone | Ubuntu Server 24.04 | Yes | 1 |
| PARTNER-MTA | Legitimate sender with DKIM signing | Ubuntu Server 24.04 | Yes | 1 |
| ROGUE-MTA | Sends spoofed and impersonation tests (lab only) | Ubuntu Server 24.04 + swaks | Yes | 1 |
| R1 | Gateway, SMTP only to MX | IOSv 15.9 | CML Free reference image | 1 |
| ETD + M365 | Optional real configuration | ETD trial, Microsoft 365 trial, if offered to you | Evaluation only | 0–1 |

## 4. Topology

```mermaid
flowchart LR
    P["PARTNER-MTA 192.0.2.25<br/>partner.example.com, DKIM lab2026"] ---|"Gi0/0"| R1["R1<br/>INET-IN: SMTP→MX, DNS→DNS-SRV"]
    X["ROGUE-MTA 198.51.100.66<br/>spoof tests"] ---|"Gi0/1"| R1
    R1 ---|"Gi0/2 10.0.100.0/24"| MX["MX 10.0.100.25<br/>Postfix + rspamd + ClamAV"]
    R1 ---|"Gi0/3 10.0.101.0/24"| DNS["DNS-SRV 10.0.101.53"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| R1 | Gi0/0 / Gi0/1 / Gi0/2 / Gi0/3 | 192.0.2.1, 198.51.100.1, 10.0.100.1, 10.0.101.1 (/24) | gateway |
| MX | eth0 | 10.0.100.25/24 | mx1.corp.example.com |
| DNS-SRV | eth0 | 10.0.101.53/24 | authoritative for the lab names; every host uses it |
| PARTNER-MTA | eth0 | 192.0.2.25/24 | mail.partner.example.com |
| ROGUE-MTA | eth0 | 198.51.100.66/24 | not authorised by any SPF record |

## 6. VLAN Table

Not applicable — routed segments without 802.1Q.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [configs/corp.example.com.zone](configs/corp.example.com.zone) | MX, SPF, DKIM, DMARC records |
| [configs/postfix-main.cf-excerpt.conf](configs/postfix-main.cf-excerpt.conf) | rspamd milter |
| [configs/rspamd-local.d-actions.conf](configs/rspamd-local.d-actions.conf), [antivirus](configs/rspamd-local.d-antivirus.conf), [multimap](configs/rspamd-local.d-multimap.conf), [VIP names](configs/rspamd-vip-names.map), [own domains](configs/rspamd-corp-domains.map) | Filtering policy |
| [configs/R1.cfg](configs/R1.cfg) | Gateway |
| [data/*.eml](data/01-partner-invoice.eml) | Five delivered messages with real-format headers |
| [scripts/verdict_from_headers.py](scripts/verdict_from_headers.py), [scripts/test_verdict_from_headers.py](scripts/test_verdict_from_headers.py) | Verdict mapping and tests |

## 8. Implementation Steps

**Task 1 — DNS.** Load the zone on DNS-SRV. On PARTNER-MTA generate the DKIM key with `rspamadm dkimkeygen -s lab2026 -d
partner.example.com -k /var/lib/rspamd/dkim/partner.lab2026.key` and paste the printed public key into the zone (the
private key stays on the host). Check: `dig +short TXT _dmarc.partner.example.com @10.0.101.53`.

**Task 2 — MX.** Install Postfix, rspamd, clamav-daemon, Dovecot; apply the excerpts and maps; restart. rspamd's SPF,
DKIM and DMARC modules are enabled by default; the multimap adds the BEC signal; the antivirus module calls clamd.

**Task 3 — Send the tests** (from the named host, to `@corp.example.com` only):

```bash
# PARTNER-MTA - legitimate, DKIM-signed by rspamd on the partner
swaks --to ap@corp.example.com --from billing@partner.example.com --server 10.0.100.25 --header "Subject: Invoice 2026-118"
# ROGUE-MTA - spoof of the partner domain (fails SPF, no DKIM -> DMARC fail, p=reject)
swaks --to ap@corp.example.com --from billing@partner.example.com --server 10.0.100.25 \
      --header "Subject: Action required: confirm your portal login"
# ROGUE-MTA - executive display name from an outside domain that authenticates correctly
swaks --to finance@corp.example.com --from grace.ceo.office@freemail.example.net --h-From '"Grace CEO" <grace.ceo.office@freemail.example.net>' \
      --server 10.0.100.25 --header "Subject: Quick favour before my flight"
# PARTNER-MTA - EICAR attachment
swaks --to ap@corp.example.com --from scanner@partner.example.com --server 10.0.100.25 --attach /tmp/eicar.com
```

(`freemail.example.net` needs its own SPF/DKIM records if you want it to pass like the saved copy; otherwise read the
result from the provided .eml.)

**Task 4 — Read the evidence.** `journalctl -u rspamd | grep -E 'DMARC|CLAM|VIP'`, `rspamc history`, and the headers of
delivered mail in `~/Maildir`. Then classify with the script:

```bash
cd scripts && python3 -m pytest -q && python3 verdict_from_headers.py ../data/*.eml
```

**Task 5 — Cisco Secure Email Threat Defense configuration (optional tenant; labels may change, check the ETD user
guide).**

1. **Setup**: connect ETD to the Microsoft 365 tenant by granting the requested Microsoft Graph application
   permissions — read-only for visibility, read/write if ETD must remediate.
2. **Message source**: in the Exchange admin centre create a **journal rule** that sends a copy of messages (scope:
   all, or external) to the journal address ETD displays; ETD then analyses inbound, outbound and internal mail.
3. **Policy**: choose visibility-only or visibility and remediation; for each verdict (BEC, Scam, Phishing,
   Malicious) set the automated action — move to Quarantine, Junk or Trash, or no action; decide how messages from
   Microsoft "safe senders" are handled; add your domains.
4. **Messages page**: search, filter by verdict, open a message to see the verdict, the **techniques** detected
   (e.g. impersonation, urgency, credential harvesting) and the indicators; remediate manually (move/trash) one
   message or a whole campaign.
5. Compare with Cisco Secure Email Gateway (on-premises/cloud MTA in the mail path) — ETD is API-based and sits
   **beside** Microsoft 365, so it can also remediate mail already delivered and see internal messages.

## 9. Verification

| Command (where) | Expected |
|---|---|
| `dig +short TXT partner.example.com @10.0.101.53` | `v=spf1 ip4:192.0.2.25 -all` |
| `rspamc history \| head` (MX) | per-message action and score |
| Headers of message 2 | `dmarc=fail`, action add header/reject |
| Postfix log for message 4 | `milter-reject ... CLAM_VIRUS` |
| Headers of message 3 | auth all pass, `VIP_DISPLAY_NAME_EXTERNAL` |
| `pytest -q` | 3 passed |

## 10. Expected Output

Real output captured here:

```text
$ python3 verdict_from_headers.py ../data/*.eml
01-partner-invoice.eml       Neutral   Partner Billing <billing@partner.example.com> | spf=pass dkim=pass dmarc=pass
02-spoofed-partner-login.eml Phishing  Partner Billing <billing@partner.example.com> | spf=fail dkim=none dmarc=fail; sender domain failed DMARC; credential lure
03-ceo-display-name.eml      BEC       Grace CEO <grace.ceo.office@freemail.example.net> | spf=pass dkim=pass dmarc=pass; external sender impersonates an executive display name
04-eicar-attachment.eml      Malicious Scanner <scanner@partner.example.com>        | spf=pass dkim=pass dmarc=pass; attachment matched antivirus signature
05-newsletter.eml            Graymail  Shop News <news@shop.example.org>            | spf=pass dkim=pass dmarc=pass; bulk/marketing mail with List-Unsubscribe

$ python3 -m pytest -q -p no:cacheprovider
3 passed in 0.04s
```

## 11. Troubleshooting Scenarios

**Fault 1 — Legitimate partner mail fails DKIM.** Break: publish the DKIM record with a line break inside the key or
the wrong selector. Symptom: `dkim=fail` / `R_DKIM_PERMFAIL`; DMARC still passes only if SPF aligns. Diagnose:
`rspamadm dkim_sign`/`dig TXT lab2026._domainkey.partner.example.com`. Fix: one TXT string per 255-byte chunk, correct
selector.

**Fault 2 — Spoof delivered to the inbox.** Break: set the partner DMARC to `p=none`. Symptom: `dmarc=fail` but no action.
Lesson: DMARC enforcement belongs to the **sender's** policy; receivers can still add local scoring.

**Fault 3 — BEC not flagged.** Break: change the VIP map regex to an exact `Grace CEO` with one space and send `Grace  CEO`.
Symptom: no `VIP_DISPLAY_NAME_EXTERNAL`. Lesson: impersonation detection needs normalisation and ML in real products;
SPF/DKIM/DMARC pass for look-alike and freemail senders.

## 12. Final Solution

| Message | Signals | ETD verdict class | Typical automated action |
|---|---|---|---|
| Partner invoice | all authentication pass | Neutral | none |
| Spoofed partner login | SPF fail, DMARC fail, credential-lure URL | Phishing | move to Quarantine |
| CEO display name from freemail | auth pass, executive name, urgency, payment request | BEC | move to Quarantine |
| EICAR attachment | antivirus match | Malicious | move to Quarantine (or Trash) |
| Newsletter | List-Unsubscribe, bulk | Graymail | none / Junk per user preference |

## 13. Lessons Learned

- SPF/DKIM/DMARC prove **who sent** a message for a domain; they do not prove the sender is honest — BEC often passes.
- Attachment scanning catches known files; sandboxing (Secure Malware Analytics) and URL analysis cover the unknown.
- API-based protection (ETD) adds post-delivery remediation and internal-mail visibility that a gateway cannot.
- Verdict classes drive different responses: quarantine phishing, educate on graymail, escalate BEC to finance.

## 14. Cleanup and Reset

1. Delete lab mail from the Maildirs; `postsuper -d ALL` on every MTA.
2. Remove the DKIM private key from PARTNER-MTA; remove the lab zone from bind9.
3. In a real tenant: delete the journal rule, revoke the ETD application consent, remove test messages.
4. Revert VM snapshots or delete the GNS3/CML project.
