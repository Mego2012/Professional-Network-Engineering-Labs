# Lab 03-05 — Reading a Sandbox Report: Hashes, URLs, Systems, Events and Networking

| Item | Value |
|---|---|
| Lab ID | `ccnacbr-lab-03-05-sandbox-report-hashes-urls` |
| Track / Module | Security — CCNA Cybersecurity — [03 Host-Based Analysis](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Intermediate |
| Estimated time | 150 minutes |
| Platforms | VirtualBox, VMware Workstation, Hyper-V |
| Requirements | Ubuntu 24.04 with Python 3, coreutils, jq, iconv (free); optional CyberChef |
| Exam mapping | CCNA Cybersecurity 200-201 v1.2 — 3.6 (published sub-items 3.7.a, 3.7.b, 3.7.c) |
| Validation status | Static review — hashing, `read_report.py`, jq and the decode were run here; section 10 is real output. The report itself is synthetic (no sample was detonated) |

> The sample is an inert script saved as `.txt`; the behaviour in the report is invented for reading practice. Never upload
> customer files to a public sandbox — the upload may be shared with other users.

## 1. Objective

- Verify a file's identity with **hashes** (MD5, SHA-1, SHA-256) and explain why SHA-256 is the one to share.
- Read the sections of a sandbox / detonation-chamber report: target, verdict, **systems** (analysis environment), **events**
  (processes, files, registry, mutexes, signatures) and **networking** (DNS, HTTP, TCP), and the **URLs** contacted.
- Extract and defang IOCs, decode an encoded command, and spot sandbox evasion.

**Success criteria (measurable):** all three hashes verified as MATCH; a 5-row IOC table (type, value defanged, action);
the process tree drawn; the encoded command decoded; two limitations of the report named (evasion, environment).

## 2. Scenario

The email gateway quarantined `invoice_7731.js`. The malware team detonated it in the internal sandbox and sent you report
`LSB-2026-1207-0193`. As the on-shift analyst, decide what the file does, which indicators to block and hunt, and what the report
cannot tell you.

## 3. Required Devices

| Device | Role | Suggested image | Free option | Qty |
|---|---|---|---|---|
| ANALYST | Hashing, report reading, decoding | Ubuntu 24.04 | Yes | 1 |

## 4. Topology

```mermaid
flowchart LR
    GW["Email gateway<br/>quarantine"] --> SBX["Sandbox SBX-W10-03<br/>(simulated Internet)"]
    SBX --> REP["Report JSON"] --> AN["ANALYST<br/>read_report.py, jq"]
    GW --> SMP["sample (inert, .txt)"] --> AN
```

## 5. IP Addressing Table

| Indicator in the report | Value |
|---|---|
| Download host | cdn-invoices.example → 203.0.113.88 |
| C2 | 203.0.113.88:8443 `/gate.php` |
| IP-echo service | ip-echo.example.net → 198.51.100.9 |
| Sinkholed name | telemetry.microsoft-update.example (NXDOMAIN) |

## 6. VLAN Table

Not applicable.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [data/sample-invoice_7731.js.txt](data/sample-invoice_7731.js.txt) | The inert sample |
| [data/sandbox-report-LSB-2026-1207-0193.json](data/sandbox-report-LSB-2026-1207-0193.json) | Synthetic sandbox report |
| [scripts/read_report.py](scripts/read_report.py) | Section-by-section summary with hash check and defanging |
| [scripts/make_report.py](scripts/make_report.py) | How the report was generated (instructor) |

## 8. Implementation Steps

**Task 1 — Hashes (3.7.a).** `md5sum`, `sha1sum` and `sha256sum` on the sample; compare with `jq .target data/sandbox-report-*.json`.
Then add one space to a copy and hash again. Why does a single byte change every hash? Why do analysts prefer SHA-256 over MD5/SHA-1
(collision attacks) yet still record all three (older tools and feeds)? What can a hash **not** tell you (variants, repacked samples)?

**Task 2 — Systems (3.7.c).** `jq .analysis data/sandbox-report-*.json`. What OS, Office version, user, host name and network mode did the
sandbox use? Why does "simulated Internet + DNS sinkhole" explain the NXDOMAIN? Would the same sample behave identically on a Windows 11
host with no Office, or on a host with a corporate proxy?

**Task 3 — Events (3.7.c).** `python3 scripts/read_report.py data/sandbox-report-LSB-2026-1207-0193.json --sample data/sample-invoice_7731.js.txt`.
Draw the process tree (wscript → powershell → fwupd.exe). Decode the command:
`echo SQBFAFgAIAAoACcATABBAEIAJwApAA== | base64 -d | iconv -f utf-16le`. Which event creates persistence? What is the mutex for?
Rank the signatures by severity and say which one questions the reliability of the whole run.

**Task 4 — Networking and URLs (3.7.b, 3.7.c).** `jq -r '.network.http[] | [.time_offset_s,.method,.url,.status] | @tsv' data/sandbox-report-*.json`.
Which URL delivered the payload, which is C2, which is reconnaissance? What does the 121-second offset tell you (compare with the
`long_sleep` signature)? Why is the POST every 60 s more important for detection than the download URL?

**Task 5 — IOC table.** Build a table: type (hash, URL, domain, IP:port, file path, registry value, mutex), defanged value, action
(block / hunt / watch). Defang everything you paste into tickets or chat (`hxxp`, `[.]`).

**Task 6 — Limitations.** List what the report cannot show (behaviour after the 300 s run, branches gated on locale or domain membership,
anything the sandbox failed to emulate), and the next step (retrieve `fwupd.exe` from an endpoint, longer run, different environment).

## 9. Verification

| Check | Pass condition |
|---|---|
| Hashes | Three MATCH lines; modified copy gives a different SHA-256 |
| Systems | OS, user, host and network mode recorded; NXDOMAIN explained by the sinkhole |
| Events | Tree wscript → powershell (encoded `IEX ('LAB')`) → fwupd.exe; Run key `FwUpdate`; mutex noted |
| Networking | Download URL, IP-echo recon and C2 POST identified; 121 s delay linked to evasion |
| IOC table | ≥ 5 defanged indicators with actions |

## 10. Expected Output

As run here (abridged):

```text
$ python3 scripts/read_report.py data/sandbox-report-LSB-2026-1207-0193.json --sample data/sample-invoice_7731.js.txt
== target invoice_7731.js (JScript (Windows Script Host), 275 bytes)
   md5    c2a47c09f8723d2b87d43475c1c79f34  MATCH
   sha1   6a30e4359451cc0ce05759c16cc393d7ff762376  MATCH
   sha256 0d43bb98667a570c93d98d7c553b50789413ef6825a2983e079cb16a5531d87d  MATCH
== verdict malicious 8.4/10 (generic JS downloader)
== system  Windows 10 22H2 x64 host=SBX-W10-03 user=lab-user network=simulated Internet + DNS sinkhole
== events
   process 2112 <- 1980: wscript.exe C:\Users\lab-user\Downloads\invoice_7731.js
   process 3348 <- 2112: powershell -nop -w hidden -enc SQBFAFgAIAAoACcATABBAEIAJwApAA==
   process 4016 <- 3348: fwupd.exe /silent
   ...
   registry set: HKCU\Software\Microsoft\Windows\CurrentVersion\Run\FwUpdate = C:\Users\lab-user\AppData\Roaming\Fwupd\fwupd.exe /silent
   sig[3] script_spawns_powershell: wscript.exe started powershell.exe with an encoded command
   ...
   sig[2] long_sleep: Sample slept 120 s before network activity (sandbox evasion)
== networking (defanged)
   dns  cdn-invoices[.]example -> 203.0.113[.]88
   dns  ip-echo[.]example.net -> 198.51.100[.]9
   dns  telemetry.microsoft-update[.]example -> NXDOMAIN
   http + 121.4s GET  hxxp://cdn-invoices[.]example/dl/fw.bin 200
   http + 122.0s GET  hxxp://ip-echo[.]example.net/ 200
   http + 180.6s POST hxxps://203.0.113[.]88:8443/gate.php 200 repeats every 60 s
== ATT&CK T1059.007, T1059.001, T1105, T1547.001, T1497.003, T1071.001, T1016

$ echo SQBFAFgAIAAoACcATABBAEIAJwApAA== | base64 -d | iconv -f utf-16le
IEX ('LAB')
```

The SHA-256 of `fwupd.exe` in the report is a synthetic placeholder and matches no file.

## 11. Troubleshooting Scenarios

| Symptom | Cause | Fix |
|---|---|---|
| Hashes do not match the report | File changed (line endings converted by an editor or Git on Windows) | Re-download; check with `file` and `od -c` for `\r\n` |
| `iconv` output looks like spaced letters | Decoded as UTF-8 instead of UTF-16LE | `iconv -f utf-16le` — PowerShell `-enc` is always UTF-16LE base64 |
| `jq: error: Cannot iterate over null` | Section absent in this report version | `jq 'keys'` to see what exists |

## 12. Final Solution

The JScript downloader starts PowerShell with an encoded command, waits 120 s (sandbox evasion), downloads `fw.bin` from
cdn-invoices.example, saves it as `%APPDATA%\Fwupd\fwupd.exe`, persists through HKCU Run `FwUpdate`, checks its public IP and
beacons with HTTPS POST to 203.0.113.88:8443 every 60 s. Block: the SHA-256, cdn-invoices.example, 203.0.113.88. Hunt: the Run value,
the file path, the mutex, wscript → powershell chains, 60-second POST rhythm to new hosts. Limitations: one environment, 300 s,
simulated Internet — a negative result elsewhere would not prove the file benign.

## 13. Lessons Learned

- A hash identifies one exact file; behaviour identifies the family.
- Read the environment section first: it explains missing behaviour and NXDOMAINs.
- Sandbox evasion (sleep, environment checks) makes "clean" verdicts weak evidence.
- Defang before you share; the network section is usually the richest source of blockable indicators.

## 14. Cleanup and Reset

Nothing is installed. Delete any modified copies of the sample and your IOC table drafts if they contain live (undefanged) values.
