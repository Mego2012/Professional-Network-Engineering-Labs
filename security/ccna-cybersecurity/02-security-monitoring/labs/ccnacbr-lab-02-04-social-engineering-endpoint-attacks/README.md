# Lab 02-04 — Social Engineering (Manual and AI-Assisted) and Endpoint Attacks

| Item | Value |
|---|---|
| Lab ID | `ccnacbr-lab-02-04-social-engineering-endpoint-attacks` |
| Track / Module | Security — CCNA Cybersecurity — [02 Security Monitoring](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Intermediate |
| Estimated time | 200 minutes |
| Platforms | VirtualBox, VMware Workstation, Hyper-V (GNS3 optional) |
| Requirements | Ubuntu 24.04, Windows 11 Enterprise evaluation, EICAR test file — all free; see lab.yaml |
| Exam mapping | CCNA Cybersecurity 200-201 v1.2 — 2.7, 2.8 |
| Validation status | Static review — `mail_triage.py`, `beacon_lab.py`, `ransim.py` and the `greet.c` build were run here (section 10); Windows steps not executed |

> **Safety and ethics.** No real phishing is sent, no real malware is used and no file outside the
> simulator's own folder is touched. The emails are synthetic `.eml` files with reserved `.example` domains.
> The "C2 server" is nginx returning a static page. The antivirus test uses the industry-standard EICAR string.
> Do not run phishing exercises against real people without written approval from management and HR.

## 1. Objective

- Recognise social-engineering techniques — phishing, spear phishing, business email compromise (BEC), pretexting, vishing, smishing — and the extra risk of **generative-AI** content (fluent text, cloned voices, deepfake video).
- Read email headers and body for evidence: SPF/DKIM/DMARC, From vs Reply-To vs Return-Path, lookalike domains, link text vs real target, pressure language.
- Show a **stack buffer overflow**, what stack protection, NX and ASLR each do, and how the crash appears in logs.
- Detect **C2 beaconing** from regular timing and small, repeated requests.
- Trigger **antimalware** with EICAR and detect **ransomware behaviour** (mass rename, entropy jump, note file) with file-integrity monitoring and a simple entropy check.

## 2. Scenario

Finance at corp.example.com received a phone call from "the CFO" followed by an email changing a supplier's
bank details. The same week, a workstation began contacting an unknown host every minute. The SOC lead asks you
to build an awareness pack: real evidence of each attack type, and what an analyst should look for.

## 3. Required Devices

| Device | Role | Suggested image | Free option | Qty |
|---|---|---|---|---|
| LNX1 | Linux endpoint: gcc, ClamAV (`clamscan`), auditd, Python 3 | Ubuntu 24.04 Desktop | Yes | 1 |
| CL1 | Windows endpoint: Microsoft Defender Antivirus | Windows 11 Enterprise evaluation | 90-day evaluation | 1 |
| C2LAB | nginx at 10.20.10.66 standing in for a C2 server | Ubuntu Server 24.04 | Yes | 1 |
| SW1 | Isolated segment (no Internet) | Hypervisor internal network | Yes | 1 |

## 4. Topology

```mermaid
flowchart LR
    LNX1["LNX1 10.20.10.31<br/>gcc, ClamAV, auditd"] --- SW1(("SW1<br/>10.20.10.0/24<br/>isolated"))
    CL1["CL1 10.20.10.21<br/>Windows 11, Defender"] --- SW1
    C2["C2LAB 10.20.10.66<br/>nginx /api/v2/check"] --- SW1
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| LNX1 | eth0 | 10.20.10.31/24 | Linux endpoint |
| CL1 | Ethernet | 10.20.10.21/24 | Windows endpoint |
| C2LAB | eth0 | 10.20.10.66/24 | Beacon target |

## 6. VLAN Table

Not applicable — one isolated segment with no gateway.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [data/01-credential-phish.eml](data/01-credential-phish.eml) … [data/04-newsletter.eml](data/04-newsletter.eml) | Synthetic emails for triage |
| [scripts/mail_triage.py](scripts/mail_triage.py) | Header/body indicator scoring |
| [src/greet.c](src/greet.c) | Deliberately unsafe C program (stack overflow demo) |
| [scripts/beacon_lab.py](scripts/beacon_lab.py) | Synthetic proxy log, benign beacon, beacon detector |
| [scripts/ransim.py](scripts/ransim.py) | Ransomware-behaviour simulator and detector (own dummy files only) |

## 8. Implementation Steps

**Task 1 — Email social engineering (2.7).** On LNX1 run `python3 scripts/mail_triage.py data/*.eml`, then open each
`.eml` in a text editor and confirm every finding by hand:

1. `01-credential-phish.eml` — classic credential **phishing**: lookalike domain `corp-example.example`, DMARC fail, link text that shows the real portal but points elsewhere, urgency.
2. `02-bec-ceo.eml` — **BEC / CEO fraud**: SPF, DKIM and DMARC all *pass* (it is a real free-mail account), yet the display name claims the CEO, Reply-To goes to a third domain, and the text uses authority, secrecy and time pressure. The polished, error-free text is typical of AI-assisted writing: spelling mistakes are no longer a useful signal.
3. `03-deepfake-voice-followup.eml` — **vishing with a cloned voice** followed by an email: the request (change bank details) arrives over two channels that each "confirm" the other. Only an out-of-band call-back to a number from the supplier master file breaks the loop.
4. `04-newsletter.eml` — a clean message; note why it scores low.

Write a five-row table: technique, channel, psychological lever (authority, urgency, scarcity, trust, fear), indicator, control
(DMARC enforcement, external-sender banner, call-back procedure, payment-change dual approval, awareness training, MFA).
Add **smishing** (SMS with a short link) and **pretexting** (a caller posing as IT asking for an MFA code) as two more rows.

**Task 2 — Stack buffer overflow (2.8).** On LNX1:

```bash
gcc -O0 -fstack-protector-strong -o greet-protected src/greet.c
gcc -O0 -fno-stack-protector -no-pie -o greet-unprotected src/greet.c
./greet-protected Alex
./greet-protected "$(python3 -c 'print("A"*64)')"; echo "exit=$?"
./greet-unprotected "$(python3 -c 'print("A"*64)')"; echo "exit=$?"
sudo dmesg | tail -3; cat /proc/sys/kernel/randomize_va_space
```

`strcpy` copies 64 bytes into a 16-byte buffer and overwrites the saved return address. With the stack
canary the program aborts before returning (`stack smashing detected`, exit 134); without it the process
jumps to `0x4141414141414141` and dies with SIGSEGV (exit 139) — an attacker would place a chosen address there.
NX (non-executable stack) stops injected code from running and ASLR (`randomize_va_space = 2`) makes
addresses unpredictable; both push attackers towards return-oriented programming. Note the `segfault at`
line in `dmesg`: on a real endpoint, repeated crashes of the same service are a detection signal.

**Task 3 — C2 beaconing (2.8).**

1. On C2LAB: `sudo apt install -y nginx && sudo mkdir -p /var/www/html/api/v2 && echo ok | sudo tee /var/www/html/api/v2/check`.
2. On LNX1: `python3 scripts/beacon_lab.py simulate http://10.20.10.66/api/v2/check 10 30` — ten requests ~30 s apart.
3. On C2LAB: `sudo tail -f /var/log/nginx/access.log` — same source, same URL, same size, regular gaps.
4. Offline at scale: `python3 scripts/beacon_lab.py gen-log proxy.csv && python3 scripts/beacon_lab.py detect proxy.csv`.
5. Explain why real C2 is harder: jitter, long sleeps, HTTPS to cloud services, DNS-based channels (lab 02-09).

**Task 4 — Malware and antivirus (2.8).** Create the EICAR test file (copy the 68-byte string from eicar.org into
`eicar.com.txt`). On LNX1 `clamscan eicar.com.txt` → `Eicar-Signature FOUND` (exact name depends on the ClamAV database).
On CL1 save the same file: Defender quarantines it; read **Windows Security → Protection history** and
`Get-MpThreatDetection` in PowerShell and Event Viewer *Microsoft-Windows-Windows Defender/Operational* event **1116** (detected) / **1117** (action taken).
Discuss malware classes: virus, worm, trojan, rootkit, spyware/keylogger, bot, fileless (living-off-the-land), and what a signature can and cannot catch.

**Task 5 — Ransomware behaviour (2.8).** On LNX1:

```bash
sudo apt install -y auditd
python3 scripts/ransim.py setup ~/ransim-lab
sudo auditctl -w $HOME/ransim-lab/docs -p wa -k ransim
python3 scripts/ransim.py run ~/ransim-lab
python3 scripts/ransim.py detect ~/ransim-lab
sudo ausearch -k ransim --format text | tail -5
python3 scripts/ransim.py restore ~/ransim-lab
```

Detection signals: dozens of writes and renames by **one process** in seconds, a new extension, file content
entropy close to 8 bits/byte, and a note file. Explain the real ransomware chain (initial access → privilege
escalation → disable backups/shadow copies → exfiltrate (double extortion) → encrypt) and why offline,
immutable backups are the decisive control.

## 9. Verification

| Check | Evidence | Proves |
|---|---|---|
| Four emails classified with reasons, plus smishing and pretexting rows | Table and `mail_triage.py` output | 2.7 (manual and AI) |
| Overflow stopped by canary, crash without it | Exit codes 134 and 139, `dmesg` segfault line | 2.8 buffer overflow |
| Beacon identified | `detect` marks one pair BEACON-LIKE; nginx log shows regular gaps | 2.8 C2 |
| AV detection | ClamAV `FOUND`; Defender events 1116/1117 | 2.8 malware |
| Ransomware behaviour detected and reversed | `detect` summary, `ausearch` records, `restore` | 2.8 ransomware |

## 10. Expected Output

Run here:

```text
$ python3 mail_triage.py data/*.eml
== data/01-credential-phish.eml  subject='Action required: your mailbox will be suspended today'  score=23 HIGH
   +4 lookalike sender domain corp-example.example
   +4 link text 'https://portal.corp.example.com' points to portal.corp-example.example
   +3 display name 'IT Helpdesk' impersonates an internal role from an external domain
   +3 credential request: 'verify your account'
   +3 DMARC=fail
   ...
== data/02-bec-ceo.eml  subject='Quick favour - confidential'  score=11 HIGH
   +3 display name 'Dana Ruiz (CEO)' impersonates an internal role from an external domain
   +3 Reply-To domain reply.example.org differs from From domain mail.example.net
   +2 secrecy/authority pressure: 'in a meeting'
   +2 payment/finance request: 'wire'
   +1 urgency: 'today'
== data/03-deepfake-voice-followup.eml  subject='Updated bank details as discussed with your CFO'  score=11 HIGH
   +3 risky attachment type: vendor-bank-update.html
   +3 DMARC=none
   +2 payment/finance request: 'bank details'
   +2 channel hand-off: preceded by a phone call from a voice that sounded exactly like the CFO (cloned voice suspected) (verify out of band)
   +1 urgency: 'immediately'
== data/04-newsletter.eml  subject='December product newsletter'  score=0 LOW

$ ./greet-protected Alex
Hello, Alex
returned normally
$ ./greet-protected "$(python3 -c 'print("A"*64)')"; echo "exit=$?"
*** stack smashing detected ***: terminated
Aborted
exit=134
$ ./greet-unprotected "$(python3 -c 'print("A"*64)')"; echo "exit=$?"
Segmentation fault
exit=139

$ python3 beacon_lab.py detect proxy.csv
source        host                         reqs mean_gap    cv avg_bytes verdict
10.20.10.24   cdn-update.example.net         60     60.5  0.06       200 BEACON-LIKE
10.20.10.15   intranet.corp.example.com      19    182.3  1.31     51307 human-like
10.20.10.15   news.example.org               18    193.2  2.13     47031 human-like
...

$ python3 ransim.py detect ~/ransim-lab
NOTE        README-RESTORE-FILES.txt
ENTROPY     file00.docx.locked     4.06 -> 7.90 bits/byte
ENTROPY     file01.xlsx.locked     4.06 -> 7.92 bits/byte
...
summary: 20 renamed to .locked, 20 with entropy jump > 2 bits/byte
```

(Entropy values after `run` vary slightly between runs because the content is random.)

## 11. Troubleshooting Scenarios

| # | Symptom | Cause | Fix |
|---|---|---|---|
| A | `greet-protected` also segfaults instead of aborting | Compiler without stack-protector default, or `-fno-stack-protector` in `CFLAGS` | Add `-fstack-protector-strong` explicitly; check with `checksec --file=greet-protected` if installed |
| B | Defender does not react to EICAR | Real-time protection off, or file saved inside an exclusion path | `Get-MpPreference | Select DisableRealtimeMonitoring, ExclusionPath`; remove the exclusion — and note that exclusions are a common attacker target |
| C | `beacon_lab.py simulate` refuses the URL | The safety check accepts only lab addresses | Use C2LAB's 10.20.10.66 address |
| D | `ausearch -k ransim` returns nothing | Watch added after the run, or auditd not running | `sudo systemctl status auditd`; add the watch before `run` |

## 12. Final Solution

| Attack | Key indicator | Control |
|---|---|---|
| Phishing / spear phishing | Lookalike domain, auth failures, link mismatch, credential request | DMARC `p=reject`, URL rewriting/sandboxing, MFA (phishing-resistant), training |
| BEC / CEO fraud | External sender using an internal title, Reply-To change, secrecy + payment | Call-back verification, dual approval for payment changes |
| AI-assisted pretexting, cloned voice, deepfake video | Flawless language; a familiar voice asking for an unusual action | Process-based verification (code words, call-back to known numbers); never trust the channel itself |
| Buffer overflow | Repeated crashes, canary aborts, unusual child processes | Safe functions, compiler protections, NX, ASLR, patching |
| C2 beacon | Regular timing, small uniform requests, rare destination | Egress filtering, proxy with categorisation, DNS security, EDR |
| Malware | AV/EDR detections, persistence, unusual processes | Layered AV/EDR, application control, least privilege |
| Ransomware | Mass rename/write by one process, high entropy, note file, shadow-copy deletion | Offline/immutable backups, EDR rollback, segmentation, fast isolation |

## 13. Lessons Learned

- Authentication results tell you **who sent** a message, not whether it is honest: BEC from a genuine free-mail account passes SPF/DKIM/DMARC.
- Generative AI removes the old "bad grammar" clue and can clone voices; defend with procedures, not instincts.
- Memory-safety bugs become exploits only when protections are missing or bypassed — keep them on.
- Beacons are found by rhythm; ransomware by behaviour; neither needs a known signature.

## 14. Cleanup and Reset

1. LNX1: `python3 scripts/ransim.py restore ~/ransim-lab` then `rm -rf ~/ransim-lab`; `sudo auditctl -W $HOME/ransim-lab/docs -p wa -k ransim`; delete `greet-*`, `eicar.com.txt`, `proxy.csv`.
2. CL1: remove the EICAR item from Protection history (*Remove*), or revert the VM checkpoint.
3. C2LAB: `sudo rm -rf /var/www/html/api`. Or revert all VMs to their pre-lab snapshots.
