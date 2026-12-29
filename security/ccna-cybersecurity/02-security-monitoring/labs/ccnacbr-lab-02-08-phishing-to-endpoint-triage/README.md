# Lab 02-08 — Phishing to Endpoint Compromise: Email, Web Filter, Sysmon, C2 and Ransomware Triage

| Item | Value |
|---|---|
| Lab ID | `ccnacbr-lab-02-08-phishing-to-endpoint-triage` |
| Track / Module | Security — CCNA Cybersecurity — [02 Security Monitoring](../../README.md) |
| Level | 2 Intermediate |
| Difficulty | Advanced |
| Estimated time | 240 minutes |
| Platforms | VirtualBox, VMware Workstation, Hyper-V |
| Requirements | Ubuntu 24.04, Windows 11 Enterprise evaluation + Sysmon, nginx — all free; see lab.yaml |
| Exam mapping | CCNA Cybersecurity 200-201 v1.2 — 2.2.f, 2.2.g, 2.7, 2.8 |
| Validation status | Static review — `gen_case08.py` and `triage08.py` were run here (section 10); `Invoke-LabChain.ps1` and the Sysmon configuration were not executed (no Windows host available) |

> **Safety.** The case is synthetic. The live reproduction script only writes text, calls a lab web server,
> registers a **disabled** scheduled task that runs `cmd /c echo lab`, and rewrites dummy files under `C:\LabChain`.
> It refuses non-lab URLs and has a `-Cleanup` switch. Run it only on an isolated lab VM.

## 1. Objective

- Follow a social-engineering-led intrusion from the helpdesk ticket and email gateway to the endpoint, and name each stage.
- Read **email content filtering** and **web content filtering** records and find the policy decisions that let the attack through.
- Build a process tree from Sysmon EventID 1, decode a PowerShell `-EncodedCommand`, and recognise living-off-the-land binaries.
- Prove **C2 beaconing** from interval statistics and **ransomware behaviour** from file-event bursts.
- Recognise a **buffer overflow** crash pattern (Application Error 1000, exception 0xc0000409) as a separate lead.
- Reproduce the behaviour on a lab VM and find a Sysmon configuration gap that hides part of it.

**Success criteria (measurable):** process tree with five generations; decoded payload quoted; beacon period 300 s ± 2 %;
40 affected files on `\\FS01\finance` counted; six control gaps listed with fixes (answer key F1–F6); in the live part,
Sysmon shows the PowerShell network connection **after** you fix the configuration (EventID 3 count ≥ 1 for `powershell.exe`).

## 2. Scenario

Monday 14 December 2026: the finance file share fills with `.locked` files. The SOC gets: the email gateway and web filter
logs, Sysmon and antivirus logs from PC-ACC07 (user noor), an application log from an unrelated server that "keeps crashing",
and a helpdesk ticket about a strange call. Reconstruct the chain, decide what each control did wrong, and confirm on a lab
VM that your detections work.

## 3. Required Devices

| Device | Role | Suggested image | Free option | Qty |
|---|---|---|---|---|
| ANALYST | Runs generator and triage script, `jq` | Ubuntu 24.04 Desktop | Yes | 1 |
| WIN11 | Live reproduction with Sysmon | Windows 11 Enterprise evaluation + Sysmon | 90-day eval; Sysmon free | 1 |
| C2LAB | nginx at 10.20.10.66 answering `/api/v1/register` | Ubuntu Server 24.04 | Yes | 1 |

## 4. Topology

```mermaid
flowchart LR
    subgraph Case["Synthetic case data"]
      EG["Email gateway"] --> PC["PC-ACC07 noor<br/>Sysmon + AV"]
      PC -->|"web filter: uncategorized ALLOW"| C2["updates-cdn.example<br/>203.0.113.120"]
      PC -->|"SMB"| FS["FS01 finance share"]
      APP["SRV-APP02 crashes"]
    end
    subgraph Lab["Live lab 10.20.0.0/16 (isolated)"]
      A["ANALYST 10.20.99.60"] --- S(("SW1"))
      W["WIN11 10.20.10.47<br/>Sysmon"] --- S
      L["C2LAB 10.20.10.66<br/>nginx"] --- S
    end
```

## 5. IP Addressing Table

| Host | Address | Notes |
|---|---|---|
| PC-ACC07 (case) | 10.20.10.47 | User noor |
| updates-cdn.example (case) | 203.0.113.120 | C2 |
| ANALYST | 10.20.99.60/16 | Lab |
| WIN11 | 10.20.10.47/16 | Lab endpoint |
| C2LAB | 10.20.10.66/16 | Lab beacon target |

## 6. VLAN Table

Not applicable — one isolated lab segment.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [scripts/gen_case08.py](scripts/gen_case08.py) | Generates the six case files |
| [scripts/triage08.py](scripts/triage08.py) | `tree`, `net`, `files`, `crashes` views |
| [scripts/Invoke-LabChain.ps1](scripts/Invoke-LabChain.ps1) | Harmless behavioural reproduction on WIN11 (`-Cleanup` removes it) |
| [configs/sysmon-lab.xml](configs/sysmon-lab.xml) | Small Sysmon configuration with one planted fault |
| [answer-key/ANSWER-KEY.md](answer-key/ANSWER-KEY.md) | Instructor answer key |

## 8. Implementation Steps

**Task 1 — Social engineering first (2.7).** Read `helpdesk-ticket.txt`. Name the techniques (vishing, pretexting, impersonation
with a cloned voice — generative AI, MFA fatigue/push bombing, request to read a code). Which single control would have
stopped the code theft? (Number matching or phishing-resistant MFA; never read codes to anyone.)

**Task 2 — Email and web filtering (2.2.f, 2.2.g).** `python3 scripts/gen_case08.py case`; read `email-gateway.log` and
`web-filter.log`. For each record say which field explains the decision (`reason=`, `category=`, `policy=`). Why did a
message with spam score 6.2 and a `.docm` attachment get delivered without sandboxing?

**Task 3 — Process tree and payload (2.8).** `python3 scripts/triage08.py tree case/sysmon.jsonl`. Draw the tree. Explain why
WINWORD spawning PowerShell is a high-fidelity alert, what `-NoP -W Hidden -EncodedCommand` hides, and decode it by hand too:
`echo '<base64>' | base64 -d | iconv -f UTF-16LE -t UTF-8`.

**Task 4 — C2 (2.8).** `python3 scripts/triage08.py net case/sysmon.jsonl`; compare with the web-filter CONNECT lines. Explain
the coefficient of variation, why 300 s matches the scheduled task (`/SC MINUTE /MO 5`), and what an attacker changes to evade it.

**Task 5 — Malware and ransomware (2.8).** `python3 scripts/triage08.py files case/sysmon.jsonl` and read `av.log`. Why did AV not
scan `svc_update.exe`? Why was `vssadmin delete shadows` not blocked? List the ransomware indicators in order.

**Task 6 — Buffer overflow lead (2.8).** `python3 scripts/triage08.py crashes case/app-events.jsonl`. Five crashes with
0xc0000409 in five minutes followed by service failure: an exploit attempt against a stack buffer is likely (the /GS
cookie caught it). Write what you would collect next (crash dumps, network connections to SRV-APP02 at those minutes, the
input that triggered it, the vendor's patch status).

**Task 7 — Live reproduction (2.8).** On C2LAB: `sudo apt install -y nginx; sudo mkdir -p /var/www/html/api/v1; echo ok | sudo tee /var/www/html/api/v1/register`.
On WIN11 (elevated): install Sysmon with `configs/sysmon-lab.xml`, then
`.\Invoke-LabChain.ps1 -C2Url http://10.20.10.66/api/v1/register -Beacons 6 -IntervalSeconds 20`.
Query: `Get-WinEvent -LogName Microsoft-Windows-Sysmon/Operational | Where-Object Id -eq 3 | Select-Object -First 10 TimeCreated, Message`.
PowerShell's connections are missing — find the planted fault in the XML, fix it, `Sysmon64.exe -c sysmon-lab.xml`, run
`.\Invoke-LabChain.ps1 -Cleanup`, then rerun the chain and confirm EventID 3 for `powershell.exe`.

**Task 8 — Report.** Timeline, chain stages, the six control gaps with fixes, and the open lead on SRV-APP02.

## 9. Verification

| Check | Pass condition |
|---|---|
| Social engineering | Ticket techniques named; MFA control identified |
| Filtering decisions | Email `reason=` allow-list and web `category=uncategorized` identified as root causes |
| Endpoint chain | Tree OUTLOOK→WINWORD→powershell→svc_update→schtasks/vssadmin; payload decoded |
| C2 | BEACON-LIKE, mean gap ≈ 301 s |
| Ransomware | 40 `.locked` creates + 40 deletes + note; shadow-copy deletion found |
| Live | Sysmon EID 3 for `powershell.exe` present after the fix; `-Cleanup` leaves no task and no `C:\LabChain` |

## 10. Expected Output

`triage08.py` as run here on the generated case:

```text
$ python3 triage08.py tree case/sysmon.jsonl
(parent 2210 OUTLOOK.EXE - started before the log window)
   2026-12-14T09:05:00.000Z [4120] WINWORD.EXE
       cmd: "C:\Program Files\Microsoft Office\root\Office16\WINWORD.EXE" /n "C:\Users\noor\Downloads\Remittance_1214.docm
      2026-12-14T09:05:18.000Z [5332] powershell.exe  <-- LOLBin
          cmd: powershell.exe -NoP -W Hidden -EncodedCommand VwByAGkAdABlAC0ATwB1AHQAcAB1AHQAIAAnAEwAQQBCACAAUwBJAE0AVQBMAEEA
          decoded: Write-Output 'LAB SIMULATION ONLY'; Invoke-WebRequest -Uri http://updates-cdn.example/api/v1/register -UseBasicParsing
         2026-12-14T09:05:30.000Z [6010] svc_update.exe
             cmd: "C:\Users\noor\AppData\Local\Temp\lab-excluded\svc_update.exe" --install
            2026-12-14T09:05:31.000Z [6044] schtasks.exe  <-- LOLBin
                cmd: schtasks.exe /Create /SC MINUTE /MO 5 /TN "OneDrive Sync Helper" /TR "C:\Users\noor\AppData\Local\Temp\lab-exc
            2026-12-14T10:05:00.000Z [6510] vssadmin.exe  <-- LOLBin
                cmd: vssadmin.exe delete shadows /all /quiet

$ python3 triage08.py net case/sysmon.jsonl
powershell.exe   -> updates-cdn.example:80 connections=1
svc_update.exe   -> updates-cdn.example:443 connections=12 mean_gap=301s cv=0.018 BEACON-LIKE

$ python3 triage08.py files case/sysmon.jsonl
powershell.exe   creates=1 deletes=0 rate=1.0/s top_ext=.exe(1) notes=[]
svc_update.exe   creates=41 deletes=40 rate=3.2/s top_ext=.locked(40) notes=['\\\\FS01\\finance\\2026\\Q4\\HOW_TO_RECOVER.txt']
    -> mass write+delete with a new extension and a note file: RANSOMWARE BEHAVIOUR

$ python3 triage08.py crashes case/app-events.jsonl
2026-12-14T11:00:00.000Z SRV-APP02 1000 Faulting application name: labinventory.exe, ... -> stack buffer overrun detected (/GS cookie or fail-fast)
...
2026-12-14T11:05:00.000Z SRV-APP02 7031 The Lab Inventory service terminated unexpectedly. It has done this 5 time(s).
```

Representative Sysmon EventID 3 after the fix (not captured from a device):

```text
Network connection detected:
UtcTime: 2026-12-14 15:02:11.402
Image: C:\Windows\System32\WindowsPowerShell\v1.0\powershell.exe
User: LAB\analyst
Protocol: tcp
SourceIp: 10.20.10.47
DestinationIp: 10.20.10.66
DestinationPort: 80
```

## 11. Troubleshooting Scenarios

| # | Planted fault | Symptom | Diagnose | Fix |
|---|---|---|---|---|
| F1 | Allow-list `*.example`, sandbox skipped | Macro document delivered | `reason=` in email log | Exact-domain allow-lists, always sandbox |
| F2 | Web filter allows uncategorized | C2 traffic allowed | `category=uncategorized action=allow` | Block/isolate uncategorized |
| F3 | Sysmon excludes `powershell.exe` network events | No EID 3 for PowerShell in the live run | Read `NetworkConnect onmatch="exclude"` in the XML | Remove the Image exclusion, reload config |
| F4 | AV path exclusion in `%TEMP%` | `result=skipped` | av.log `reason=` | Remove exclusion |
| F5 | Behaviour rule in audit mode | `action=none mode=audit` | av.log | Enforce/block |
| F6 | MFA push approved | Ticket | Identity provider sign-in log | Number matching, FIDO2, user reporting |

Live-run issues: `Invoke-WebRequest` fails → C2LAB nginx not running or path missing; script refuses URL → use the 10.20.10.66 address;
`Register-ScheduledTask` access denied → run PowerShell as administrator.

## 12. Final Solution

See [answer-key/ANSWER-KEY.md](answer-key/ANSWER-KEY.md) for the full timeline and the six gaps. The corrected Sysmon `NetworkConnect`
block keeps only `<DestinationPort condition="is">53</DestinationPort>` as an exclusion.

## 13. Lessons Learned

- Social engineering usually starts the chain and identity controls end it — treat helpdesk tickets as security telemetry.
- Allow-lists and exclusions are where attacks hide; review them like firewall rules.
- Parent–child process relationships (Office → script host) are among the strongest endpoint signals.
- Beacons are measured, ransomware is counted, crashes are correlated — all without knowing the malware's name.

## 14. Cleanup and Reset

1. WIN11: `.\Invoke-LabChain.ps1 -Cleanup`; optionally `Sysmon64.exe -u` to uninstall Sysmon; or revert the VM checkpoint.
2. C2LAB: `sudo rm -rf /var/www/html/api`.
3. ANALYST: `rm -rf case/`.
