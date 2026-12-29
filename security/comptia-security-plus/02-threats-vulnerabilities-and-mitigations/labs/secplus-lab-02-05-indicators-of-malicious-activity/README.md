# Lab 02-05 — Indicators of Malicious Activity

| Item | Value |
|---|---|
| Lab ID | `secplus-lab-02-05-indicators-of-malicious-activity` |
| Track / Module | Security — CompTIA Security+ — [02 Threats, Vulnerabilities, and Mitigations](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Intermediate |
| Estimated time | 120 minutes |
| Platforms | VirtualBox, Hyper-V, VMware Workstation |
| Requirements | Ubuntu 24.04, Python 3, YARA 4 (all free) |
| Exam mapping | CompTIA Security+ SY0-801 — 2.5.a to 2.5.g |
| Validation status | Static review — `ioc_hunt.py` and YARA 4.5.0 were **run here**; section 10 is real output |

> **Safety.** All logs are synthetic; the "samples" are text files with typical strings, not malware.

## 1. Objective

- Recognise the indicators of each **malware** family (ransomware, trojan, worm, spyware, adware, virus, rootkit,
  keylogger, logic bomb, fileless malware) from endpoint events.
- Recognise **physical** (tailgating, shoulder surfing, skimming, forced entry), **network** (DDoS, protocol
  downgrade, rogue, sniffing, spoofing, on-path, DNS attacks, cache poisoning), **social engineering** (smishing,
  vishing, phishing, whaling, spear phishing, quishing, impersonation, deepfake), **application** (injection, buffer
  overflow, replay, privilege escalation, forgery, directory traversal) and **credential** attacks (password spraying,
  brute force, user enumeration, replay, MFA bypass).
- Use the generic **indicators of compromise**: hash, IP address, domain, malicious processes, file-system artifacts,
  timestamps, log manipulation, excessive resource consumption, plaintext strings, account lockout, impossible travel,
  concurrent sessions.

**Success criteria:** before running the hunter you have labelled at least 40 of the 49 detections by hand; your YARA
run matches exactly two of three samples; you can explain how spraying, brute force and enumeration differ in the
auth log by *shape* (users × attempts) rather than by count.

## 2. Scenario

It is the morning after a busy night at `corp.example.com`. The SIEM is down for maintenance, so the SOC exported raw
logs from six sources. Triage everything by hand, then validate with the team's hunting script before you write the
shift report.

## 3. Required Devices

| Device | Role | Suggested image | Free option | Qty |
|---|---|---|---|---|
| ANALYST | Reads logs, runs `ioc_hunt.py` and YARA | Ubuntu 24.04, `sudo apt install yara` | Yes | 1 |
| SW1 | Lab segment | Hypervisor internal network | Yes | 1 |

## 4. Topology

```mermaid
flowchart LR
    subgraph SRC["Exported log sources (data/)"]
        A1["auth.csv<br/>IdP / VPN"]
        A2["web_access.log<br/>reverse proxy"]
        A3["endpoint.jsonl<br/>EDR"]
        A4["network.log<br/>NDR / switch / WIPS"]
        A5["physical.csv<br/>badge + facilities"]
        A6["user-reports.csv<br/>phish button / help desk"]
    end
    SRC --> AN["ANALYST 10.2.10.50<br/>ioc_hunt.py + YARA"]
    AN --- SW1(("SW1 10.2.10.0/24"))
```

## 5. IP Addressing Table

| Address | Role in the logs |
|---|---|
| 203.0.113.50 | Password spraying and user enumeration source |
| 198.51.100.66 | Brute-force source (locks out `sara`) |
| 203.0.113.60 / .61 | Web attacker (SQLi, traversal, command injection, overflow) |
| 198.51.100.70 | API replay client |
| 10.2.10.1 | Default gateway (target of ARP spoofing) |
| 10.2.10.199 | Rogue single-board computer sniffing on Gi1/0/14 |
| 10.2.100.53 | Internal DNS resolver (poisoned answer for `intranet`) |
| 203.0.113.10 | Public web service under DDoS |

## 6. VLAN Table

| VLAN | Subnet | Relevance |
|---|---|---|
| 10 USERS | 10.2.10.0/24 | ARP spoofing and sniffing happen here |
| 100 SERVERS | 10.2.100.0/24 | Spoofed server address seen on a user port |

## 7. Configuration Files

| File | Purpose |
|---|---|
| [scripts/ioc_hunt.py](scripts/ioc_hunt.py) | Rule-based hunter over all six sources |
| [rules/plaintext_strings.yar](rules/plaintext_strings.yar) | Two YARA rules (ransom-note and keylogger strings) |
| [samples/](samples/) | Three text samples: ransom note, keylogger string dump, clean memo |
| [data/](data/) | `auth.csv`, `web_access.log`, `endpoint.jsonl`, `network.log`, `physical.csv`, `user-reports.csv` |

## 8. Implementation Steps

1. **Credential attacks — read `data/auth.csv` by shape.** Group by source IP: 203.0.113.50 tries *many users once*
   (password spraying) and its "unknown user" replies show **user enumeration**; 198.51.100.66 tries *one user many
   times* (brute force) until the **account lockout**. For `li`, four denied MFA pushes followed by an approval is
   **MFA bypass by fatigue**. For `omar`, SA → BR in 40 minutes is **impossible travel**. For `anna`, the *same session
   id* used from two countries 30 s apart is a **concurrent session** — a stolen session token being **replayed**.
2. **Application attacks — read `data/web_access.log`.** URL-decode in your head (`%27` = `'`, `%20` = space). Find SQL
   and OS command **injection**, **directory traversal** (`../`), an oversized header (**buffer overflow** attempt), a
   POST from a foreign referer while `anna` was logged in (**forgery**, CSRF), a reused nonce (**replay**) and a user
   setting their own role to admin (**privilege escalation**).
3. **Malware — read `data/endpoint.jsonl`.** For each event, name the family and the indicator that proves it
   (mass rename + note → ransomware; SMB fan-out → worm; useful-looking program dropping a remote-access client →
   trojan; hidden processes from an unsigned driver → rootkit; keyboard hook → keylogger; ads → adware; history
   upload → spyware; condition-triggered deletion → logic bomb; code appended to other executables → virus; encoded
   PowerShell launched by Word with nothing on disk → fileless).
4. **IoCs on the same file.** Note the look-alike process name `svch0st.exe` (malicious process), its SHA-256 (hash),
   the impossible creation date vs MFT entry (timestamp / timestomping), the cleared log (event 1102 — log
   manipulation), 99 % CPU for three hours (excessive resource consumption, typical of cryptomining).
5. **Network — read `data/network.log`.** DDoS (pps 400× baseline from 41 200 sources), protocol downgrade (TLS 1.3
   offered, TLS 1.0 negotiated), ARP spoofing of the gateway (on-path), poisoned DNS answer with a 1-day TTL (DNS
   attack / cache poisoning), an unknown BSSID advertising CORP-WIFI (rogue / evil twin), a promiscuous NIC
   (sniffing), a server IP seen on a user port (spoofing).
6. **Physical and social engineering.** Read `physical.csv` and `user-reports.csv`; name each attack. Explain how
   whaling differs from spear phishing (target seniority) and why a call-back on a known number defeats the deepfake.
7. **Run the hunter.** `python3 scripts/ioc_hunt.py data` and compare with your labels.
8. **Plaintext strings with YARA.** `yara -s rules/plaintext_strings.yar samples/` — two samples match, the memo
   does not. Read the rule conditions (`2 of them`, `all of them`) and explain why one string alone is a weak
   indicator.
9. **Pivot.** For three IoCs (hash, IP 203.0.113.99, domain `intranet.corp.example.com` answer), write the next search
   you would run in the SIEM/EDR to find other affected hosts.

## 9. Verification

| Check | Command | Expected |
|---|---|---|
| Hunter covers all categories | last line of `ioc_hunt.py` | `49 indicators; categories: 7 of 7 (2.5.a-g)` |
| Spraying vs brute force | `grep 2.5.g` in hunter output | spraying from 203.0.113.50, brute force from 198.51.100.66 |
| YARA | `yara rules/plaintext_strings.yar samples/` | exactly 2 matches; `quarterly-memo.txt` not listed |
| Log manipulation found | `grep 1102 data/endpoint.jsonl` | DC1, user omar |

## 10. Expected Output

Real output from this repository's run:

```text
$ python3 ioc_hunt.py ../data
2.5.a adware                             CL6: extension 'Coupon Finder' injects ads
2.5.a fileless malware                   CL4: winword.exe -> encoded PowerShell, nothing written to disk
2.5.a keylogger                          CL6: helper.exe SetWindowsHookExA WH_KEYBOARD_LL -> C:\ProgramData\k.dat
2.5.a logic bomb                         SRV3: task 'payroll-cleanup' runs 'del /s /q D:\Payroll' if user ex-admin not in HR feed
2.5.a ransomware                         CL4: 1840 files renamed to .locked in 60 s
2.5.a rootkit                            CL5: unsigned driver hidedrv.sys hides processes
2.5.a spyware                            CL6: extension 'Coupon Finder' sends browsing history to stats.example.org
2.5.a trojan                             CL5: 'FreeGame.exe' (unsigned 'free game') dropped rat-client.exe
2.5.a virus                              CL7: C:\Users\li\Downloads\report.exe appends code to other .exe files on USB
2.5.a worm                               SRV2: svch0st.exe contacted 212 hosts on 445 in 120 s
2.5.b forced entry                       WAREHOUSE-REAR 2026-12-22T02:14:00Z: alarm; latch damaged (forced entry)
2.5.b shoulder surfing                   OFFICE-12 2026-12-22T09:15:00Z: visitor watched PIN entry (shoulder surfing)
2.5.b skimming                           LOBBY-ATM 2026-12-22T08:30:00Z: foreign card reader overlay found (skimming)
2.5.b tailgating                         HQ-MAIN 2026-12-22T07:58:00Z: 1 badge 2 people (tailgating)
2.5.c DDoS                               203.0.113.10:443: 850000 pps from 41200 sources (baseline 2000)
2.5.c DNS attack / cache poisoning       intranet.corp.example.com -> 203.0.113.99 (expected 10.2.100.15, ttl 86400)
2.5.c on-path (ARP spoofing)             gateway 10.2.10.1 moved 00:aa:bb:00:00:01 -> 02:de:ad:00:00:66
2.5.c protocol downgrade                 10.2.10.40->10.2.100.20 offered TLSv1.3,TLSv1.2 got TLSv1.0
2.5.c rogue (access point / evil twin)   SSID CORP-WIFI from unknown BSSID 02:00:00:11:22:33
2.5.c sniffing                           10.2.10.199 on Gi1/0/14 in promiscuous mode
2.5.c spoofing                           10.2.100.20 seen on Gi1/0/14 (expected Gi1/0/2)
2.5.d deepfake                           finance via video call: 'CEO' on video asked for transfer; lips out of sync, refused call-back
2.5.d phishing                           anna via email: Generic 'mailbox full' email with login link
2.5.d quishing                           ben via qr: QR sticker on parking meter to a payment page
2.5.d smishing                           li via sms: Text claiming parcel fee with short link
2.5.d spear phishing                     omar via email: Email naming his project and manager with a 'design review' link
2.5.d vishing, impersonation             sara via phone: Caller claiming to be IT asking for MFA code
2.5.d whaling                            cfo via email: Email to the CFO only, naming the board meeting and asking for an urgent wire
2.5.e IP address / domain                block and hunt for 203.0.113.99 and look-alikes of intranet.corp.example.com
2.5.e account lockout                    sara locked at 2026-12-22T02:10:05Z from 198.51.100.66
2.5.e concurrent sessions                anna: session s-881 used from SA and VN 0.5 min apart -> 2.5.g replay of a stolen session token
2.5.e excessive resource consumption     SRV1: xmrig-like.exe at 99% CPU for 180 min
2.5.e file system artifacts              CL4: ransom note C:\Users\Public\README-RESTORE.txt
2.5.e hash                               SRV1: sha256 6a1f00000000... -> search EDR/TI for other hosts
2.5.e impossible travel                  omar: SA -> BR in 40 min
2.5.e log manipulation                   DC1: security log cleared by omar at 2026-12-22T11:13:00Z
2.5.e malicious processes                SRV2: svch0st.exe (look-alike of svchost.exe)
2.5.e timestamp                          SRV1: C:\Windows\System32\svch0st.exe claims creation 2019-03-19 but MFT entry is 2026-12-22T11:04:58Z (timestomping)
2.5.f buffer overflow (oversized input)  203.0.113.61 POST /login -> 500
2.5.f directory traversal                203.0.113.60 GET /download?file=../../../../etc/passwd -> 200
2.5.f forgery (CSRF)                     anna@10.2.10.30 state-changing POST /account/email with foreign referer https://cats.example.net/funny
2.5.f injection (OS command)             203.0.113.60 GET /ping?host=10.2.100.1;cat /etc/shadow -> 500
2.5.f injection (SQL)                    203.0.113.60 GET /products?id=7' OR '1'='1 -> 200
2.5.f privilege escalation               10.2.10.31 POST /admin/users/omar/role?set=admin -> 200
2.5.f replay                             198.51.100.70 reused nonce 8812 on /api/transfer
2.5.g MFA bypass                         li: 4 push denials then approval (MFA fatigue)
2.5.g brute force                        198.51.100.66: 6 rapid failures against sara
2.5.g password spraying                  203.0.113.50: 8 failures across 8 accounts, ~1 try each
2.5.g user enumeration                   203.0.113.50: probing names ['admin2', 'test', 'backup'] ('unknown user' vs 'bad password' leaks validity)

49 indicators; categories: 7 of 7 (2.5.a-g)

$ yara -s rules/plaintext_strings.yar samples/
Lab_Keylogger_Strings samples//helper-strings.txt
0x37:$hook: SetWindowsHookExA
0x49:$ll: WH_KEYBOARD_LL
0x5a:$out: \ProgramData\k.dat
Lab_Ransom_Note_Strings samples//README-RESTORE.txt
0x1f:$a: Your files have been encrypted
0x57:$b: bitcoin
0x60:$c: Contact recover-desk@mail.example.net
```

## 11. Troubleshooting Scenarios

**Fault 1 — the web rules miss encoded attacks.** *Inject:* in `ioc_hunt.py` replace `dec = unquote(url) + ...` with
`dec = url + ...`. *Symptom:* the SQL injection and command injection lines disappear. *Root cause:* the attack is
percent-encoded; matching the raw URL misses it. *Fix:* normalise (decode) before matching, as WAFs and IDS engines
do — and beware double encoding.

**Fault 2 — spraying is reported as brute force (or not at all).** *Inject:* lower the spraying threshold logic to
`len(fails) >= 5` per source without looking at distinct users. *Symptom:* both sources look identical.
*Root cause:* the distinguishing feature is the **ratio of attempts per account**, not the count; lockout policies stop
brute force but not spraying (one try per account stays under the threshold). *Fix:* detect on distinct accounts per
source and per time window; use a breached-password list and MFA.

**Fault 3 — the timestamp looks legitimate.** *Symptom:* Explorer shows `svch0st.exe` created in 2019. *Root cause:*
attackers can set the `$STANDARD_INFORMATION` timestamps (timestomping); the MFT entry / `$FILE_NAME` times and the
EDR's first-seen time are much harder to fake. *Fix:* compare several time sources; never trust a single timestamp.

## 12. Final Solution

The complete label set is the hunter output in section 10. The shift report groups it into four incidents: (1) the
CL4 ransomware chain (fileless PowerShell → mass rename → note), (2) the SRV1/SRV2 worm with timestomped binary,
cryptomining and log clearing on DC1 by a compromised `omar` account (impossible travel at 08:40), (3) external
credential attacks (spraying, brute force, MFA fatigue against `li`, session-token replay for `anna`), (4) the web
application attack campaign from 203.0.113.60/61 and 198.51.100.70. Physical, network and social-engineering items
are logged as separate tickets.

## 13. Lessons Learned

- Indicators are strongest **in combination**: one failed logon is noise, eight users in eight seconds is spraying.
- **Shape beats volume**: users × attempts, hosts × ports, offered vs negotiated versions.
- Attackers attack the evidence too — log clearing and timestomping are themselves indicators.
- > **ملاحظة:** رشّ كلمات المرور (Password spraying) يجرب كلمة واحدة على حسابات كثيرة فلا يقفل الحسابات، بينما القوة الغاشمة تجرب كلمات كثيرة على حساب واحد.

## 14. Cleanup and Reset

- Nothing is installed except YARA; remove it with `sudo apt remove yara` if it is not needed later.
- Restore any edited script or data with `git checkout -- scripts/ data/` and delete exported reports.
