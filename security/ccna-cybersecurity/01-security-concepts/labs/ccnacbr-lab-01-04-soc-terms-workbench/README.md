# Lab 01-04 — SOC Terms Workbench

| Item | Value |
|---|---|
| Lab ID | `ccnacbr-lab-01-04-soc-terms-workbench` |
| Track / Module | Security — CCNA Cybersecurity — [01 Security Concepts](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Intermediate |
| Estimated time | 180 minutes (nine short stations; can be split over two sessions) |
| Platforms | Ubuntu analyst VM on VirtualBox, VMware Workstation or Hyper-V, or a physical Linux workstation |
| Requirements | Python 3.10+, gcc, binutils, `file`, `bandit` (PyPI); CyberChef offline (optional); all free |
| Exam mapping | CCNA Cybersecurity 200-201 v1.2 — 1.3.a–i |
| Validation status | Static review of the procedure. All scripts, `gcc`, `objdump`, `strings` and `bandit` 1.9 were executed while writing the lab; the output below is real |

> **Safety:** `sample/inv-2231.bin` is an **inert text file** that imitates the artefacts of a downloader
> (indicators, encoded configuration). It contains nothing that runs. `sample/hello_xor.c` is a benign program that
> prints a message. All names and addresses are fictional (`example.*`, RFC 1918, RFC 5737).

## 1. Objective

At one station per term, use real data to show what each term means in SOC work:

| Station | Term (1.3) | You will |
|---|---|---|
| 1 | **Threat intelligence** (a) | Read a STIX 2.1 feed, match its indicators against logs, rank them on the Pyramid of Pain |
| 2 | **Threat actor** (d) | Profile the actor in the feed: type, motivation, sophistication, observed TTPs |
| 3 | **Threat hunting** (b) | Run a hypothesis-driven stacking hunt on proxy user agents |
| 4 | **Malware analysis** (c) | Do basic static analysis of an inert sample and decode its configuration |
| 5 | **Reverse engineering** (f) | Recover a hidden string and its key from a compiled binary |
| 6 | **Sliding window anomaly detection** (g) | Compare sliding and tumbling windows and static vs dynamic thresholds |
| 7 | **Run book automation** (e) | Run an automated run book with enrichment and approval gates |
| 8 | **Threat modeling** (h) | Build a STRIDE table for a small service |
| 9 | **DevSecOps** (i) | Scan code with a SAST tool, fix a finding, and place the check in a pipeline |

## 2. Scenario

It is Monday 9 November 2026 in the SOC of a small company. Your mentor prepared a "workbench" day: yesterday's DNS,
proxy and SSH logs, a threat-intelligence feed from your sector sharing group, a suspicious attachment that finance
user *dana* opened, and code from the developers' new report service. Your task is to walk through every SOC term with
real evidence, and to finish with a one-page summary for the shift lead.

## 3. Required Devices

| Device | Role | Image | Free option | Qty |
|---|---|---|---|---|
| ANALYST01 | Analyst VM | Ubuntu Desktop 24.04 LTS, 2 vCPU / 4 GB | Yes | 1 |

Install once: `sudo apt install -y python3-venv gcc binutils file` and
`python3 -m venv ~/venv && ~/venv/bin/pip install bandit`.

## 4. Topology

The data comes from this simulated office; in the lab you only run ANALYST01.

```mermaid
flowchart LR
    U["User VLAN 10.0.10.0/24<br/>amal .101 · ben .102 · chen .103<br/>dana .104 · eli .105 · farah .106"] --> PX["Web proxy<br/>proxy.csv"]
    U --> DNS["DNS resolver<br/>dns.csv"]
    ATT["Lab test host 10.0.10.250"] -->|SSH| WEB["SRV-WEB01 10.0.100.10<br/>auth.csv"]
    PX --> NET["Simulated Internet<br/>203.0.113.0/24 · 192.0.2.0/24 · 198.51.100.66"]
    TI["Sector ISAC feed<br/>ti-bundle.json (STIX 2.1, TLP:GREEN)"] -.-> SOC["ANALYST01"]
    PX -.-> SOC
    DNS -.-> SOC
    WEB -.-> SOC
```

## 5. IP Addressing Table

| Host | IPv4 | User / role |
|---|---|---|
| FIN-PC01 … MKT-PC06 | 10.0.10.101 – 10.0.10.106 | amal, ben, chen, dana (FIN-PC04, VIP), eli, farah |
| Lab test host | 10.0.10.250 | Source of an SSH password-guessing burst |
| SRV-WEB01 | 10.0.100.10 | SSH server whose log is `auth.csv` |
| portal / cdn / news / mail | 203.0.113.80, .120, 192.0.2.40, 203.0.113.25 | Normal destinations |
| invoice-viewer.example.net | 198.51.100.66 | Destination named in the TI feed |

## 6. VLAN Table

Not applicable — offline analysis of logs from a simulated user VLAN (10.0.10.0/24) and server VLAN (10.0.100.0/24).

## 7. Configuration Files

| File | Purpose |
|---|---|
| [scripts/gen_soc_data.py](scripts/gen_soc_data.py) | Regenerates `data/*.csv` and `data/ti-bundle.json` (seed 11); the committed files are its output |
| [scripts/ioc_match.py](scripts/ioc_match.py) | Matches STIX indicators against DNS, proxy and file-hash data |
| [scripts/sliding_window.py](scripts/sliding_window.py) | Sliding vs tumbling windows, static vs dynamic thresholds |
| [scripts/runbook.py](scripts/runbook.py) | Automated run book with enrichment, scoring and approval gates (simulated actions) |
| [data/](data/) | `dns.csv`, `proxy.csv`, `auth.csv`, `assets.csv`, `alert-1042.json`, `ti-bundle.json` |
| [sample/inv-2231.bin](sample/inv-2231.bin) | Inert text sample for static analysis |
| [sample/hello_xor.c](sample/hello_xor.c) | Benign C program for the reverse-engineering station |
| [sample/report_service.py](sample/report_service.py) | Deliberately insecure code for the SAST station (never deploy) |

## 8. Implementation Steps

Copy the lab folder to `~/lab0104` and work from `~/lab0104/scripts`.

**Station 1 — Threat intelligence (1.3.a)**

1. Open `../data/ti-bundle.json`. Identify the object types (`threat-actor`, `malware`, `indicator`,
   `relationship`) and the TLP marking (the `marking-definition--34098fce…` id is the standard **TLP:GREEN** marking:
   share within the community, not publicly).
2. Hash the sample and match all indicators:

   ```bash
   (cd ../sample && sha256sum inv-2231.bin) > /tmp/hashes.txt
   python3 ioc_match.py ../data/ti-bundle.json ../data/dns.csv ../data/proxy.csv --hashes /tmp/hashes.txt
   ```

3. Classify each indicator as **technical** TI and place it on the Pyramid of Pain (hash → IP → domain → artefact
   such as the user agent). Which one would cost the attacker most to change? Which TI level (strategic, operational,
   tactical, technical) would the sentence "LAB-SPIDER sends invoice lures to finance staff" belong to?

**Station 2 — Threat actor (1.3.d)**

From the bundle and the matches, write a four-line actor profile: name (fictional), type (`crime-syndicate`),
motivation (`personal-gain`), sophistication, and the TTPs you observed (invoice-themed lure opened in Office →
download → periodic HTTP POST beacon with a non-browser user agent). State what you can and cannot conclude about
attribution from one feed.

**Station 3 — Threat hunting (1.3.b)**

Hypothesis: *"A compromised workstation talks to the Internet with a tool that is not a browser."*

```bash
tail -n +2 ../data/proxy.csv | cut -d, -f10 | sort | uniq -c | sort -n          # stack user agents
tail -n +2 ../data/proxy.csv | awk -F, '$10=="Go-http-client/1.1"{print $2,$3,$4,$5}' | sort | uniq -c
```

The rare values at the top of the stack are the leads. Pivot from the rare user agent to the host, the user and the
destination, and check timing (`grep 198.51.100.66 ../data/proxy.csv | head -3`). Record the result and the new
detection you would automate (for example "non-browser UA + POST + rare destination").

**Station 4 — Malware analysis, basic static (1.3.c)**

```bash
cd ../sample
sha256sum inv-2231.bin; file inv-2231.bin; strings -n 8 inv-2231.bin | head
grep '^set CFG=' inv-2231.bin | cut -d= -f2- | base64 -d; echo
python3 -c "import re;s=open('inv-2231.bin').read();h=re.search(r'^set S=(\w+)',s,re.M).group(1);print(bytes(b^0x5A for b in bytes.fromhex(h)).decode())"
```

In CyberChef the same decodes are the recipes *From Base64* and *From Hex → XOR (key 5A, hex)*. Write down every
indicator you recovered (C2, path, sleep/jitter, persistence location) and which ones were **not** in the TI feed —
that is new intelligence to share back. Note what static analysis cannot tell you (what the real binary would do at
run time → dynamic analysis in lab 01-08).

**Station 5 — Reverse engineering (1.3.f)**

```bash
gcc -O0 -o hello_xor hello_xor.c
strings -n 6 hello_xor | grep -i -E 'hello|analyst' || echo "message not visible to strings"
objdump -d --no-show-raw-insn hello_xor | awk '/<main>:/,/ret/'
./hello_xor
```

In the disassembly find: the address of `msg`, the instruction `xor $0x5a,%eax` (the key), and `cmpl $0x20` (loop
bound: 33 bytes). Decode `msg` yourself (CyberChef or Python) *before* running the program, then confirm by running
it. Optional: open the binary in Ghidra and compare the decompiled `main` with the source.

**Station 6 — Sliding window anomaly detection (1.3.g)**

```bash
python3 sliding_window.py ../data/auth.csv --window 60 --threshold 8
python3 sliding_window.py ../data/auth.csv --window 120 --threshold 8
```

Explain why the burst from 10.0.10.250 reaches only 6 per fixed 60-second bucket but 12 in a sliding window (it starts
at 14:59:31 and crosses the 15:00:00 bucket boundary). Compare the static threshold (8) with the dynamic one
(mean + 3 × standard deviation of all windows).

**Station 7 — Run book automation (1.3.e)**

```bash
cd ~/lab0104/work 2>/dev/null || mkdir -p ~/lab0104/work && cd ~/lab0104/work
python3 ../scripts/runbook.py ../data/alert-1042.json
python3 ../scripts/runbook.py ../data/alert-1042.json --approve isolate-host
cat actions.log; cat case-SIEM-1042.json
```

Identify which steps are enrichment, which are decisions and which are actions; why `isolate-host` and
`disable-user` (dana is a VIP) wait for approval; and what the second run did to `actions.log` (look for duplicates).

**Station 8 — Threat modeling (1.3.h)**

The developers' report service:

```mermaid
flowchart LR
    U["Finance user (browser)"] -->|"HTTPS: upload CSV, request report"| API["report_service (web app)"]
    API -->|"SQL"| DB[("Report DB")]
    API -->|"ping / health checks"| OS["OS shell"]
    API -->|"session blob"| CACHE[("Session cache")]
    ADM["Admin"] -->|"YAML settings upload"| API
    subgraph TB["Trust boundary: data centre"]
      API; DB; OS; CACHE
    end
```

For each element (user, admin, API, DB, cache, the shell call) write at least one threat per relevant STRIDE letter
and a mitigation. Mark the three threats you would fix first and why.

**Station 9 — DevSecOps (1.3.i)**

```bash
cd ~/lab0104/sample
~/venv/bin/bandit -q -f custom --msg-template "{line}: {test_id} [{severity}/{confidence}] {msg}" report_service.py
```

1. Map each finding to a STRIDE threat from Station 8.
2. Fix `load_settings` (`yaml.safe_load(text)`) and `password_fingerprint` (a password hash such as
   `hashlib.scrypt` or a library like argon2 — MD5 is never acceptable), re-run bandit and confirm the findings are
   gone.
3. Write where this check belongs in a pipeline (pre-commit hook and the CI build stage, failing on High severity),
   and which other checks complete it (secret scanning, SCA/dependency scan, container image scan, DAST).

## 9. Verification

| Station | Evidence that it worked |
|---|---|
| 1 | Six matches: file hash, lure domain (DNS + proxy), C2 address (DNS + 40 proxy), C2 user agent (40) |
| 2 | Profile names type, motivation, sophistication and at least three observed TTPs |
| 3 | `Go-http-client/1.1` (40) and `Microsoft Office/16.0` (1) at the top of the stack, both from dana / 10.0.10.104 |
| 4 | Decoded JSON config with `198.51.100.66`, `/api/v2/status`, `sleep 300`; persistence path `HKCU\...\Run\InvoiceViewer` |
| 5 | Key `0x5a` and loop bound `0x20` found in the disassembly; decoded text matches program output |
| 6 | 10.0.10.250: tumbling max 6, sliding max 12, "ALERT (sliding only)" |
| 7 | First run: 2 DONE, 2 PENDING; second run: `isolate-host` DONE; duplicate `block-ip` lines noticed |
| 8 | STRIDE table with ≥ 10 threats including command injection (E/T), unsafe YAML (E), pickle (E/T), weak hash (I) |
| 9 | 7 bandit findings before the fix; B506 and B324 gone after it |

## 10. Expected Output

Real output while writing the lab:

```text
$ python3 ioc_match.py ../data/ti-bundle.json ../data/dns.csv ../data/proxy.csv --hashes /tmp/hashes.txt
threat actor: LAB-SPIDER (fictional) | types=['crime-syndicate'] | motivation=personal-gain | sophistication=intermediate
loaded 4 indicators

source first seen           count  who                      indicator                        meaning
file   -                        1  inv-2231.bin             b44e1491c204612e...              Second-stage file hash
dns    2026-11-09T10:42:00Z     1  10.0.10.104              invoice-viewer.example.net       Lure download domain
dns    2026-11-09T10:42:00Z     1  10.0.10.104              198.51.100.66                    C2 address
proxy  2026-11-09T10:42:02Z     1  10.0.10.104 (dana)       invoice-viewer.example.net       Lure download domain
proxy  2026-11-09T10:44:03Z    40  10.0.10.104 (dana)       198.51.100.66                    C2 address
proxy  2026-11-09T10:44:03Z    40  10.0.10.104 (dana)       Go-http-client/1.1               C2 user agent

$ tail -n +2 ../data/proxy.csv | cut -d, -f10 | sort | uniq -c | sort -n
      1 Microsoft Office/16.0
     40 Go-http-client/1.1
    192 Mozilla/5.0 (Windows NT 10.0; Win64; x64) Edge/131.0
    221 Mozilla/5.0 (Windows NT 10.0; Win64; x64) Chrome/131.0

$ grep '^set CFG=' inv-2231.bin | cut -d= -f2- | base64 -d
{"sleep":300,"jitter":0.03,"id":"lab-dana","c2":"198.51.100.66","path":"/api/v2/status"}
$ python3 -c "...XOR 0x5A..."
persist=HKCU\Software\Microsoft\Windows\CurrentVersion\Run\InvoiceViewer

$ objdump -d --no-show-raw-insn hello_xor | awk '/<main>:/,/ret/'      (excerpt, gcc 13 x86-64)
    1190:	lea    0xe89(%rip),%rdx        # 2020 <msg>
    1197:	movzbl (%rax,%rdx,1),%eax
    119b:	xor    $0x5a,%eax
    ...
    11ab:	cmpl   $0x20,-0x34(%rbp)
    11af:	jbe    118d <main+0x24>
    11bc:	call   1060 <puts@plt>
$ ./hello_xor
Lab sample decoded: hello analyst

$ python3 sliding_window.py ../data/auth.csv --window 60 --threshold 8
window=60s static threshold=8
source       fails max tumbling max sliding  static result
10.0.10.101      3            1           1  ok
10.0.10.102      4            1           1  ok
10.0.10.103      6            1           1  ok
10.0.10.104      5            1           1  ok
10.0.10.105      4            1           1  ok
10.0.10.106      3            1           1  ok
10.0.10.250     12            6          12  ALERT (sliding only)

dynamic threshold from all non-empty tumbling windows: mean=1.37 sd=1.31 -> mean+3*sd = 5.30
dynamic ALERT 10.0.10.250: sliding max 12 > 5.30

$ python3 ../scripts/runbook.py ../data/alert-1042.json
[step 1] validate alert
         SIEM-1042: Proxy: periodic POST to rare external IP (10.0.10.104 -> 198.51.100.66)
[step 2] enrich destination with threat intelligence
         TI match: ['C2 address']
[step 3] enrich source with asset and owner
         FIN-PC04 owner=dana criticality=high vip=yes
[step 4] score and decide
         score=100 severity=critical proposed=['block-ip', 'collect-triage', 'isolate-host', 'disable-user']
[step 5] execute (simulated) with approval gate
         DONE     block-ip        target=198.51.100.66
         DONE     collect-triage  target=FIN-PC04
         PENDING  isolate-host    needs --approve isolate-host
         PENDING  disable-user    needs --approve disable-user
[step 6] write case record
         case-SIEM-1042.json written; run book finished in 0.000 s

$ bandit -q -f custom --msg-template "{line}: {test_id} [{severity}/{confidence}] {msg}" report_service.py
7: B403 [LOW/HIGH] Consider possible security implications associated with pickle module.
8: B404 [LOW/HIGH] Consider possible security implications associated with the subprocess module.
15: B602 [HIGH/HIGH] subprocess call with shell=True identified, security issue.
20: B506 [MEDIUM/HIGH] Use of unsafe yaml load. Allows instantiation of arbitrary objects. Consider yaml.safe_load().
25: B301 [MEDIUM/HIGH] Pickle and modules that wrap it can be unsafe when used to deserialize untrusted data, possible security issue.
30: B324 [HIGH/HIGH] Use of weak MD5 hash for security. Consider usedforsecurity=False
35: B104 [MEDIUM/MEDIUM] Possible binding to all interfaces.
```

Addresses in the `objdump` listing depend on the compiler version.

## 11. Troubleshooting Scenarios

| # | Fault | Symptom | Diagnosis | Fix / lesson |
|---|---|---|---|---|
| 1 | Edit one character of `sample/inv-2231.bin` (for example a comment) and re-run Station 1 | The `file` hash match disappears; domain/IP matches remain | `sha256sum` differs from the feed | Hashes sit at the bottom of the Pyramid of Pain: trivial for an attacker to change. Restore with `git checkout -- sample/` |
| 2 | Regenerate data with Windows line endings (remove `lineterminator="\n"` in `gen_soc_data.py`) | Station 3 `awk '$10=="Go-http-client/1.1"'` prints nothing | `cat -A ../data/proxy.csv | head -2` shows `^M$` | Normalise line endings before text tools; parsers (CSV module, SIEM ingest) must agree on format |
| 3 | Run the run book twice without approval changes | `actions.log` has duplicate `block-ip` lines | `sort actions.log | uniq -d` | Run book steps must be **idempotent** (check state before acting); real SOAR playbooks query the firewall object first |
| 4 | Remove `ti-bundle.json` and run the run book | TI step crashes | Traceback at step 2 | Automation needs error handling and a safe fallback (route to an analyst), not a crash mid-playbook |
| 5 | Set `--window 30` in Station 6 | Sliding max for 10.0.10.250 drops to 6, no static alert | Burst lasts 55 s | Window length must match the behaviour; attackers who slow down escape short windows |

## 12. Final Solution

- **TI:** four technical indicators, six matches, all pointing to dana's PC FIN-PC04; Pyramid order: hash (easiest
  to change) < IP < domain < user-agent artefact. The actor sentence is operational/strategic TI.
- **Actor:** LAB-SPIDER (fictional), crime syndicate, financially motivated, intermediate sophistication; TTPs:
  invoice-themed lure → Office downloads payload → HTTP POST beacon every ~5 min with `Go-http-client/1.1`.
- **Hunt:** rare user agents `Microsoft Office/16.0` (1) and `Go-http-client/1.1` (40) from 10.0.10.104 to
  198.51.100.66 starting 10:44; new detection: non-browser UA + periodic POST + rare destination.
- **Static analysis:** config `{"sleep":300,…,"c2":"198.51.100.66","path":"/api/v2/status"}`, persistence via a Run
  key named `InvoiceViewer` — the Run key and the path were not in the feed (share back at TLP:GREEN).
- **Reverse engineering:** XOR key 0x5A, 33-byte message "Lab sample decoded: hello analyst".
- **Sliding window:** only the sliding window (12 in 55 s) catches the boundary-straddling burst at a threshold of 8.
- **RBA:** enrichment and low-risk containment run automatically; isolation and disabling a VIP account wait for a
  human; idempotence is missing in the demo.
- **Threat model (top three):** command injection in `ping_host` (Elevation of privilege/Tampering), unsafe YAML and
  pickle deserialisation (Elevation of privilege), MD5 password hashing (Information disclosure).
- **DevSecOps:** bandit in pre-commit and CI, failing on High; add secret scanning, SCA, image scanning and DAST.

## 13. Lessons Learned

- TI is only useful when it is matched against your data and turned into decisions; share new indicators back.
- Hunting starts from a hypothesis and stacking; rare values are leads, not verdicts.
- Static analysis is fast and safe but cannot show run-time behaviour; reverse engineering explains *how*.
- Sliding windows catch bursts that fixed buckets split; every window and threshold is a tuning decision.
- Automate the boring and reversible steps, gate the disruptive ones, and make every step idempotent.
- Threat modeling and SAST find the same classes of flaws at different times — design time and code time.

## 14. Cleanup and Reset

1. `rm -rf ~/lab0104/work /tmp/hashes.txt` and the compiled `~/lab0104/sample/hello_xor`.
2. Restore edited files: `git checkout -- sample/ data/ scripts/` (or recopy the lab folder).
3. Optionally remove the virtual environment: `rm -rf ~/venv`.
