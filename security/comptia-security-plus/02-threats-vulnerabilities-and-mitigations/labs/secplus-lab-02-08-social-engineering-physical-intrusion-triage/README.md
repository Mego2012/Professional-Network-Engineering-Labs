# Lab 02-08 — Social Engineering and Physical Intrusion Triage

| Item | Value |
|---|---|
| Lab ID | `secplus-lab-02-08-social-engineering-physical-intrusion-triage` |
| Track / Module | Security — CompTIA Security+ — [02 Threats, Vulnerabilities, and Mitigations](../../README.md) |
| Level | 2 Intermediate |
| Difficulty | Intermediate |
| Estimated time | 180 minutes |
| Platforms | VirtualBox, Hyper-V, VMware Workstation |
| Requirements | Ubuntu 24.04 + Python 3 (free); Thunderbird optional (free) |
| Exam mapping | CompTIA Security+ SY0-801 — 2.2.a–c, 2.3.a–e, 2.3.k, 2.3.n, 2.5.b, 2.5.d |
| Validation status | Static review — both scripts were **run here** with both configurations; section 10 is real output |

> **Ethics.** All messages are synthetic and use reserved domains. Never send them to anyone; never run phishing
> simulations without written authorisation and an approved awareness programme.

## 1. Objective

- Triage reported messages using **evidence that cannot be faked by the sender**: DMARC alignment of the **From**
  domain, the real `href`, gateway-decoded QR destinations, true attachment type.
- Recognise whaling/BEC, spear phishing, quishing, macro attachments, vendor email compromise and exact-domain spoofing,
  and explain why "SPF/DKIM/DMARC pass" can still be malicious.
- Correlate physical-access and CCTV records across **time zones** to reconstruct tailgating and shoulder surfing.
- Attribute a multi-channel campaign to a threat actor type, motivation and attributes, and decide whether it is an APT.
- Repair a triage configuration with six planted faults.

**Success criteria (measurable):** with your repaired `config/broken.json` the script prints **5 MALICIOUS, 1
suspicious, 1 clean** and **3 correlated physical events**, identical to section 10; your verdict table upgrades
message 06 to malicious with the correlating evidence; your attribution names a primary and an alternative
hypothesis with two supporting facts each.

## 2. Scenario

On Monday the phish-report button at `corp.example.com` collected seven messages. On Tuesday morning facilities found a
visitor badge denied at the server room, and CCTV shows a person in a hi-vis vest. The SOC lead suspects the two
events are linked. The triage script the team uses was "tuned" by a contractor and now flags almost nothing.

## 3. Required Devices

| Device | Role | Suggested image | Free option | Qty |
|---|---|---|---|---|
| ANALYST | Builds the mailbox, runs triage, reads logs | Ubuntu 24.04, Python 3.10+ (optional Thunderbird) | Yes | 1 |
| SW1 | Lab segment | Hypervisor internal network | Yes | 1 |

## 4. Topology

```mermaid
flowchart LR
    REP["Phish-report button<br/>7 .eml files"] --> AN["ANALYST 10.2.10.50<br/>phish_triage.py"]
    GW["Mail gateway<br/>X-Gateway-QR-Decoded"] --> REP
    BADGE[("badge-local.csv<br/>UTC+3")] --> AN
    CCTV[("cctv-notes-utc.csv<br/>UTC")] --> AN
    AN --> OUT["Verdicts + physical timeline<br/>+ attribution"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| ANALYST | eth0 | 10.2.10.50/24 | Analysis VM (no mail is sent or received) |

## 6. VLAN Table

Not applicable — offline analysis.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [scripts/build_mailbox.py](scripts/build_mailbox.py) | Writes the seven `.eml` files with inert attachments |
| [scripts/phish_triage.py](scripts/phish_triage.py) | Configurable triage + badge/CCTV correlation |
| [config/broken.json](config/broken.json) | Contractor's configuration with six faults — start here |
| [config/good.json](config/good.json) | Reference configuration (check only at the end) |
| [data/badge-local.csv](data/badge-local.csv), [data/cctv-notes-utc.csv](data/cctv-notes-utc.csv) | Physical evidence |
| [answer-key/ANSWER-KEY.md](answer-key/ANSWER-KEY.md) | Instructor answer key, verdicts and attribution |

## 8. Implementation Steps

1. **Build the mailbox.** `python3 scripts/build_mailbox.py mailbox`.
2. **Manual triage first.** For each message run `sed -n '1,12p' mailbox/0X-*.eml` and `grep -o 'href="[^"]*"' mailbox/0X-*.eml`.
   Record From domain, Return-Path domain, `dmarc=` result and **which domain it is for**, Reply-To, real link hosts,
   attachments (`python3 -c "import email,sys; m=email.message_from_bytes(open(sys.argv[1],'rb').read()); [print(p.get_filename(), p.get_content_type()) for p in m.walk() if p.get_filename()]" mailbox/04-purchase-order.eml`).
3. **Run the inherited configuration.** `python3 scripts/phish_triage.py --config config/broken.json --mailbox mailbox --data data`.
   Compare with your manual notes; each disagreement is a fault.
4. **Fix the faults one by one** in `config/broken.json`, re-running after each. Hints: which header does DMARC align
   with? What does a suffix match on `example.net` allow? What is the difference between link text and `href`? Where
   does a QR destination appear? Is `.doc` proof of the file type? Which time zone is each log in?
5. **Physical timeline.** After fixing the offset, build the UTC timeline: entry by tailgating at HQ-MAIN, denied
   visitor badge and tailgating at the server room, shoulder surfing on floor 2. List the physical controls that failed
   (access vestibule, visitor escort, challenge culture, clean desk/screen privacy).
6. **Link the channels.** Find the message that announced the "printer technician" visit. Explain why it passed
   SPF/DKIM/DMARC (a real supplier account was compromised — supply chain + impersonation) and why your verdict is
   malicious although the tool says "suspicious".
7. **Attribute.** Fill the table: actor type (organized crime, state-sponsored, competitor, hacktivist, insider,
   unskilled, terrorist), motivation, internal/external, resources/funding, sophistication; then decide whether this is
   an **APT** (what evidence of persistence is missing?).
8. **Recommend controls** per vector: DMARC `p=reject`, link rewriting/time-of-click checks, QR decoding at the gateway,
   macro blocking, supplier security requirements, access vestibule, visitor escort, awareness training on pretexting.

## 9. Verification

| Check | Command | Expected |
|---|---|---|
| Mailbox | `ls mailbox \| wc -l` | 7 |
| Verdict counts | `grep -c MALICIOUS` on triage output | 5 |
| Clean control | line for `05-crm-renewal.eml` | `score=0 clean` |
| Physical correlation | section "Physical correlation" | 3 lines (HQ-MAIN 04:58:20Z, SERVER-ROOM 05:41:35Z ×2) |

## 10. Expected Output

Real output from this repository's run with the **reference** configuration:

```text
$ python3 phish_triage.py --config ../config/good.json --mailbox mailbox --data ../data
== Reported messages ==
01-wire-request.eml      score=6   MALICIOUS
    - look-alike of corp.example.com: corp-example.example.net
    - Reply-To diverts to freemail.example.org
    - pressure / secrecy language
02-design-review.eml     score=4   MALICIOUS
    - DMARC not pass
    - link to sso-corp.example.net
03-benefits.eml          score=4   MALICIOUS
    - QR code in attachment (quishing)
    - link to benefits-portal.example.net
    - pressure / secrecy language
04-purchase-order.eml    score=5   MALICIOUS
    - DMARC not pass
    - PO-7781.doc: macro-enabled OOXML disguised as .doc
05-crm-renewal.eml       score=0   clean
06-shared-file.eml       score=2   suspicious
    - link to northwind-share.example.org
07-password-expiry.eml   score=8   MALICIOUS
    - DMARC not pass
    - exact-domain spoof: claims corp.example.com but DMARC fails
    - link to corp.example.com.keep-pass.example.net
    - pressure / secrecy language

== Physical correlation (badge vs CCTV, UTC) ==
2026-12-23T04:58:20Z HQ-MAIN: badge B-1044 (omar) + CCTV 'two people enter on one badge; second wears hi-vis vest and carries a printer case'
2026-12-23T05:41:35Z SERVER-ROOM: badge V-0099 (visitor 'printer technician') + CCTV 'hi-vis person follows li through the door (tailgating)'
2026-12-23T05:41:35Z SERVER-ROOM: badge B-1101 (li) + CCTV 'hi-vis person follows li through the door (tailgating)'
```

The inherited configuration prints only one MALICIOUS verdict and `no correlated events`:

```text
== Reported messages ==
01-wire-request.eml      score=6   MALICIOUS
    - look-alike of corp.example.com: corp-example.example.net
    - Reply-To diverts to freemail.example.org
    - pressure / secrecy language
02-design-review.eml     score=2   suspicious
    - DMARC not pass
03-benefits.eml          score=1   suspicious
    - pressure / secrecy language
04-purchase-order.eml    score=2   suspicious
    - DMARC not pass
05-crm-renewal.eml       score=0   clean
06-shared-file.eml       score=0   clean
07-password-expiry.eml   score=3   suspicious
    - DMARC not pass
    - pressure / secrecy language

== Physical correlation (badge vs CCTV, UTC) ==
no correlated events
```

## 11. Troubleshooting Scenarios

The six faults in `config/broken.json` are the core exercise (see the [answer key](answer-key/ANSWER-KEY.md)). Two more:

**Fault A — legitimate mail is flagged.** Remove `crm-saas.example.com` from `allowed_link_domains`. *Symptom:* message 05
becomes "suspicious". *Root cause:* allow lists must include sanctioned SaaS; otherwise users learn to ignore warnings.
*Fix:* maintain the SaaS catalogue (it is also your shadow-IT baseline).

**Fault B — daylight-saving shift.** Set `badge_utc_offset_hours` to 2. *Symptom:* only some events correlate, or
none. *Root cause:* static offsets break when a site changes time; logs should be stored in UTC with the offset
recorded. *Fix:* normalise all sources to UTC at ingestion and keep NTP healthy on badge controllers and NVRs.

## 12. Final Solution

`config/good.json` and section 10 are the reference. The analyst's final verdicts, the physical timeline and the
attribution are in the [answer key](answer-key/ANSWER-KEY.md).

## 13. Lessons Learned

- **Authentication results prove the sending domain, not intent.** Look-alike domains and compromised suppliers
  pass SPF/DKIM/DMARC.
- **Analyse what the machine will do, not what the user sees**: `href` not link text, decoded QR not the image, file
  magic not the extension, From alignment not the envelope.
- **Social engineering crosses channels**: an email pretext enabled a physical intrusion; correlate across mail,
  badge and CCTV, all in UTC.
- Attribution is a hypothesis with evidence, not a label.
- > **ملاحظة:** نجاح SPF وDKIM وDMARC يعني أن الرسالة جاءت فعلاً من النطاق المذكور، وليس أنها آمنة؛ النطاق قد يكون مشابهاً أو حساب المورّد مخترقاً.

## 14. Cleanup and Reset

- `rm -rf mailbox/` and any exported notes containing badge or CCTV details.
- Restore the inherited configuration with `git checkout -- config/broken.json`.
- If you imported the .eml files into Thunderbird, delete the local folder and empty the trash.
