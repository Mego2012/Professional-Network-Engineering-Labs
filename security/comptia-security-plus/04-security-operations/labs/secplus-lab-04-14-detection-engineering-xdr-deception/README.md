# Lab 04-14 — Detection Engineering, XDR Correlation and Deception as Code (8 Faults)

| Item | Value |
|---|---|
| Lab ID | `secplus-lab-04-14-detection-engineering-xdr-deception` |
| Track / Module | Security — CompTIA Security+ — [04 Security Operations](../../README.md) |
| Level | 3 Advanced |
| Difficulty | Advanced |
| Estimated time | 360 minutes |
| Platforms | GNS3, VirtualBox, Hyper-V (the detection CI runs on one Linux VM) |
| Requirements | Ubuntu 24.04 with Suricata 7, YARA 4.5, Python 3.10+ and scapy (free); optional Wazuh, OpenCanary, Velociraptor, Gitea + act_runner |
| Exam mapping | CompTIA Security+ SY0-801 — 4.1.e, 4.1.f, 4.1.i, 4.1.l, 4.4.a–h, 4.6.a, 4.6.c, 4.8.a, 4.8.b, 4.8.f |
| Validation status | The detection CI was **executed** while writing the lab (Suricata 7.0.3, YARA 4.5, scapy 2.8, Python 3.13) against the faulty, partially fixed and final content; the correlator was executed with both configurations; the playbook passed `yamllint`. That output is real. Wazuh, OpenCanary, Gitea CI and Velociraptor integration is static review |

> **Safety note.** All samples are harmless text files and synthetic packet captures written to disk; nothing is sent
> on a network and nothing executes. Honeypots belong only on lab networks you control.

## 1. Objective

- Write network (Suricata) and file (YARA) detections with **positive and negative tests**, and gate changes with CI (4.6.a, 4.4.b).
- Add **deception**: a honeypot and a DNS **canary token** whose use is a high-confidence signal (4.1.e).
- Correlate **identity, endpoint, network and deception** data per entity — the XDR idea (4.1.l, 4.4.c, 4.8.b).
- Automate response with **guardrails**, ticketing and escalation (4.6.c, 4.4.b).
- Parse and normalise logs from several sources (4.8.a, 4.8.f) and place sensors correctly (4.1.i, 4.4.f).
- Find **eight faults** spread over rules, sensor configuration and correlation settings, two of them masked.

## 2. Scenario

The SOC "has detections" — but nobody knows whether they fire. Last month a beacon from CL01 went unnoticed for a
week although a rule for it existed. The new detection-engineering lead wants every rule tested in CI before it reaches
the sensors, deception signals wired into the SIEM, and one incident per compromised host instead of four unrelated
alerts in four consoles.

## 3. Required Devices

| Device | Role | Image | vCPU / RAM | Free option |
|---|---|---|---|---|
| DETLAB01 | Detection CI runner (Suricata, YARA, Python) | Ubuntu Server 24.04 | 2 / 4 GB | Yes |
| GIT01 (optional) | Detection repository + CI | Ubuntu Server 24.04 + Gitea + act_runner | 2 / 2 GB | Yes |
| SIEM01 (optional) | Wazuh, correlation | Ubuntu Server 24.04 + Wazuh | 4 / 8 GB | Yes |
| IDS01 (optional) | Suricata on mirror port | Ubuntu Server 24.04 | 2 / 4 GB | Yes |
| HONEY01 (optional) | OpenCanary honeypot 10.0.110.66 | Ubuntu Server 24.04 | 1 / 1 GB | Yes |
| CL01 (optional) | Endpoint with Sysmon + agent | Windows 11 Enterprise evaluation | 2 / 4 GB | Evaluation |
| FW01, OVS1 (optional) | Routing, indicator blocking, mirror | Ubuntu Server 24.04 (nftables), Open vSwitch | 1 / 1 GB | Yes |

## 4. Topology

```mermaid
flowchart LR
    DEV["Analyst commit<br/>lab.rules · lab.yar"] --> GIT01["GIT01 Gitea<br/>CI: detection_ci.py"]
    GIT01 -->|"tests pass → deploy"| IDS01["IDS01 Suricata<br/>mirror port"]
    GIT01 -->|"deploy"| SIEM01["SIEM01 Wazuh<br/>xdr_correlate"]
    CL01["CL01 10.0.10.50<br/>Sysmon · EDR"] --> SIEM01
    HONEY01["HONEY01 10.0.110.66<br/>OpenCanary"] --> SIEM01
    DNS["DC01 DNS<br/>canary-7f3a zone"] --> SIEM01
    IDS01 --> SIEM01
    SIEM01 -->|"playbook"| SOAR["Response: ticket · isolate · revoke · block"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway |
|---|---|---|---|
| FW01 | ens4.10 / .110 / .160 | 10.0.10.1 / 10.0.110.1 / 10.0.160.1 | — |
| DETLAB01 | ens3 | 10.0.160.70/24 | 10.0.160.1 |
| GIT01 | ens3 | 10.0.160.80/24 | 10.0.160.1 |
| SIEM01 / IDS01 | ens3 | 10.0.160.10 / 10.0.160.20 (/24) | 10.0.160.1 |
| HONEY01 | ens3 | 10.0.110.66/24 | 10.0.110.1 |
| CL01 | Ethernet0 | 10.0.10.50/24 | 10.0.10.1 |

## 6. VLAN Table

| VLAN | Name | Subnet | Monitoring |
|---|---|---|---|
| 10 | USERS | 10.0.10.0/24 | Mirrored to IDS01; Sysmon/EDR on endpoints |
| 110 | SERVERS | 10.0.110.0/24 | Mirrored; honeypot address 10.0.110.66 is never used by a real service |
| 160 | SECOPS | 10.0.160.0/24 | CI runner, SIEM, sensors |

## 7. Configuration Files

| File | Purpose |
|---|---|
| [configs/final/lab.rules](configs/final/lab.rules), [configs/faulty/lab.rules](configs/faulty/lab.rules) | Suricata rules: beacon, canary DNS token, honeypot, PsExec over SMB |
| [configs/final/lab.yar](configs/final/lab.yar), [configs/faulty/lab.yar](configs/faulty/lab.yar) | YARA: simulated dropper and ransom note |
| [configs/final/suricata-ci.yaml](configs/final/suricata-ci.yaml), [configs/faulty/suricata-ci.yaml](configs/faulty/suricata-ci.yaml) | Minimal Suricata config for offline tests (HOME_NET!) |
| [configs/final/xdr.json](configs/final/xdr.json), [configs/faulty/xdr.json](configs/faulty/xdr.json) | Correlation window, entity, weights, threshold |
| [configs/final/soar-playbook.yaml](configs/final/soar-playbook.yaml) | Guarded response playbook, retention settings |
| [data/tests.csv](data/tests.csv) | Test cases: rule → positive sample, negatives |
| [data/xdr-events.jsonl](data/xdr-events.jsonl) | Normalised identity/endpoint/network/deception events |
| [scripts/make_samples.py](scripts/make_samples.py), [scripts/detection_ci.py](scripts/detection_ci.py), [scripts/xdr_correlate.py](scripts/xdr_correlate.py) | Corpus generator, CI runner, correlator |

## 8. Implementation Steps

**Task 1 — Build the corpus and run CI on the inherited content (4.6.a)**

1. `python3 scripts/make_samples.py ./samples`
2. `python3 scripts/detection_ci.py --content configs/faulty --samples ./samples` — note the exit code (`echo $?`).
3. For each failure decide: **false negative** (rule misses its positive) or **false positive** (fires on a negative).

**Task 2 — Fix the detections one at a time**

1. Copy `configs/faulty` to `work/` and fix one fault per commit; re-run CI after each.
2. Read every rule with the corpus open in Wireshark/tshark (`tshark -r samples/psexec.pcap -x`) and the samples in a
   text editor. When the psexec test still fails after fixing the rule content, look at the sensor configuration.
3. Done when CI shows `0 failing test(s)` and your `work/` matches `configs/final` in meaning.

**Task 3 — Deception (4.1.e)**

1. Install OpenCanary on HONEY01 (SMB, SSH, HTTP modules), forward its JSON log to Wazuh. Nothing legitimate ever talks
   to 10.0.110.66, so every connection is a lead (sid 9004403).
2. Create the DNS canary: an A record `canary-7f3a.corp.example.com` on DC01 pointing to HONEY01, and plant the name
   in a fake `backup-credentials.txt` on a file share (a honeytoken). Any resolution of the name (sid 9004402, DNS logs)
   means somebody read the file.
3. Disruption ideas to discuss: DNS sinkhole for the C2 domain, tarpit on the honeypot, fake credentials in LSASS-like
   lures — and their legal/operational limits.

**Task 4 — Deploy through CI (4.6.a, 4.6.c)**

1. Put `lab.rules`, `lab.yar`, `suricata-ci.yaml`, `tests.csv` and the scripts into a Gitea repository with a workflow
   that runs `make_samples.py` and `detection_ci.py` on every pull request; protect the main branch.
2. Deployment job (after merge): copy rules to IDS01 `/var/lib/suricata/rules/`, `suricatasc -c reload-rules`, and
   YARA rules to the EDR/Velociraptor YARA hunt.

**Task 5 — XDR correlation (4.1.l, 4.4.c, 4.8.b)**

1. `python3 scripts/xdr_correlate.py data/xdr-events.jsonl --config configs/faulty/xdr.json` then with `configs/final/xdr.json`.
2. Explain why four weak signals from four sources on one host within 15 minutes are a stronger case than any single
   alert, and why the 1-minute window hides it.
3. Map each event to its data source and log type (identity provider log, Sysmon/EDR telemetry, IDS alert, DNS log /
   honeytoken) and the parsing needed to bring them to the common fields `ts`, `source`, `ip`, `host`, `user`.

**Task 6 — Response automation with guardrails (4.6.c, 4.4.b)**

1. Read `soar-playbook.yaml`: ticket → enrich → isolate (workstations only) → revoke sessions → block indicators with
   TTL → collect → notify/escalate → validate.
2. Explain each guardrail (approval for servers and privileged accounts, isolation rate limit, never-isolate list).
3. Monitoring activities checklist (4.4.b): aggregation, alerting, scanning, reporting, archiving (see `retention`),
   alert response and remediation, validation, quarantine, alert tuning.

## 9. Verification

| # | Success criterion | Evidence |
|---|---|---|
| 1 | Faulty content: 6 failing tests on the first run; after fixing the rule content the psexec test still fails until the sensor config is fixed | CI output |
| 2 | Final content: `0 failing test(s)`, exit code 0 | CI output |
| 3 | All eight faults named with root cause | Answer key |
| 4 | Correlator: one INCIDENT for 10.0.10.50 (score 160, four sources) with the final config; none with the faulty config | Script output |
| 5 | Honeypot and canary alerts visible in the SIEM (full topology) | Wazuh alert |
| 6 | CI blocks a pull request that breaks a test (full topology) | Gitea PR status |

## 10. Expected Output

Real output while writing the lab:

```text
$ python3 scripts/make_samples.py ./samples
samples written to ./samples: 5 pcaps, 3 text files

$ python3 scripts/detection_ci.py --content configs/faulty --samples ./samples
FAIL  beacon       suricata positive hits=- (missed 9004401)
FAIL  canary       suricata positive hits=- (missed 9004402)
PASS  honeypot     suricata positive hits=9004403
FAIL  psexec       suricata positive hits=9004403 (missed 9004404)
FAIL  benign-net   suricata negative hits=9004403 (false positive)
PASS  dropper      yara     positive hits=Lab_Dropper_Marker
FAIL  note         yara     positive hits=- (missed Lab_Ransom_Note)
FAIL  benign-file  yara     negative hits=Lab_Dropper_Marker (false positive)
6 failing test(s)

# final rules and YARA, but the faulty suricata-ci.yaml:
FAIL  psexec       suricata positive hits=- (missed 9004404)
1 failing test(s)

$ python3 scripts/detection_ci.py --content configs/final --samples ./samples
PASS  beacon       suricata positive hits=9004401
PASS  canary       suricata positive hits=9004402
PASS  honeypot     suricata positive hits=9004403
PASS  psexec       suricata positive hits=9004404
PASS  benign-net   suricata negative quiet
PASS  dropper      yara     positive hits=Lab_Dropper_Marker
PASS  note         yara     positive hits=Lab_Ransom_Note
PASS  benign-file  yara     negative quiet
0 failing test(s)

$ python3 scripts/xdr_correlate.py data/xdr-events.jsonl --config configs/final/xdr.json
INCIDENT 10.0.10.50      score 160 sources=deception+endpoint+identity+network
           08:02:00 identity  MFA push approved after 6 denied pushes (fatigue pattern)
           08:07:30 endpoint  powershell.exe -enc ... parent winword.exe (Sysmon 1)
           08:09:10 network   sid 9004401 LAB04-14 C2 beacon check-in to 203.0.113.200
           08:14:40 deception sid 9004402 canary DNS token resolved
alert    10.0.10.77      score  30 sources=network
alert    10.0.10.81      score  40 sources=endpoint
alert    198.51.100.66   score  30 sources=identity

$ python3 scripts/xdr_correlate.py data/xdr-events.jsonl --config configs/faulty/xdr.json
alert    10.0.10.50      score  30 sources=identity
alert    10.0.10.77      score  30 sources=network
alert    10.0.10.81      score  40 sources=endpoint
alert    198.51.100.66   score  30 sources=identity
```

## 11. Troubleshooting Scenarios

| # | Symptom | Where to look |
|---|---|---|
| D1 | Beacon test misses | `flow:` keyword of sid 9004401 |
| D2 | Canary test misses although the name is in the pcap | How the query name is written in `canary.pcap` (`tshark -r samples/canary.pcap -T fields -e dns.qry.name`) |
| D3 | Honeypot rule fires on normal traffic | Destination of sid 9004403 |
| D4 | PsExec test misses | `tshark -x` on `psexec.pcap`: how are the characters encoded? |
| D5 | Ransom note missed | Letter case in `note.txt` |
| D6 | Dropper rule fires on the runbook | Condition of `Lab_Dropper_Marker` |
| D7 | PsExec still missed after D4 | `HOME_NET` in `suricata-ci.yaml` vs the hosts in the pcap |
| D8 | No incident although all four signals exist | `xdr.json` |

<details><summary>Answer key</summary>

| # | Root cause | Fix | Lesson |
|---|---|---|---|
| D1 | `flow:established,to_client` on a client request | `to_server` | Direction errors produce silent false negatives |
| D2 | DNS names are case-insensitive; clients and resolvers may randomise case (0x20 encoding) | `nocase` | Normalise or use case-insensitive matching for DNS |
| D3 | Destination `10.0.110.0/24` instead of the honeypot address | `10.0.110.66` | Deception only works if its signal stays pure |
| D4 | SMB carries Windows names in UTF-16LE; ASCII `PSEXESVC` never appears | `content:"P\|00\|S\|00\|..."` | Know the protocol encoding |
| D5 | Strings without `nocase`, note written in capitals | `nocase` on both strings | Test with realistic variants |
| D6 | `any of them` — one generic function name is enough | `$marker and ($func or $dl)` plus size limit | Negative tests catch over-broad rules |
| D7 | `HOME_NET` = `10.0.10.0/24`; PsExec runs between servers in 10.0.110.0/24 | `10.0.0.0/8` (all internal) | Sensor variables are part of the detection; masked by D4 |
| D8 | `window_minutes: 1` — the signals are 12 minutes apart | 15 minutes | Correlation windows must match real attack tempo |

</details>

## 12. Final Solution

`configs/final` holds rules that pass all positive and negative tests; CI blocks any change that breaks a test and
deploys rules to the sensor and EDR after merge. The honeypot and DNS canary feed high-confidence deception signals.
The correlator (or the equivalent SIEM rule) raises one incident for CL01 combining MFA fatigue, a malicious PowerShell
child of Word, the C2 beacon and the canary resolution; the playbook opens a P1 ticket, isolates the workstation,
revokes the user's sessions, blocks the C2 address for 24 hours, collects triage data and escalates if nobody acknowledges.

## 13. Lessons Learned

- An untested rule is a hope, not a detection.
- Negative tests are as important as positive ones; false positives destroy trust in alerts.
- Encoding, case and direction are the classic silent failures.
- Deception gives few, high-quality alerts — protect that purity.
- Correlation across identity, endpoint, network and deception turns noise into incidents; automation needs guardrails.

## 14. Cleanup and Reset

1. Delete `./samples`, `work/` and any CI artifacts.
2. IDS01/EDR: remove the lab rules (`sid 9004401-9004404`, `Lab_*` YARA rules) and reload.
3. HONEY01: stop OpenCanary or revert; remove the canary DNS record and the planted `backup-credentials.txt`.
4. GIT01: archive or delete the lab repository. Or revert all VMs to their clean checkpoints.
