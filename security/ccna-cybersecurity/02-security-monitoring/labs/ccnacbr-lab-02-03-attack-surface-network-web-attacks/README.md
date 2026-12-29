# Lab 02-03 — Attack Surface vs Vulnerability; Network and Web Application Attacks

| Item | Value |
|---|---|
| Lab ID | `ccnacbr-lab-02-03-attack-surface-network-web-attacks` |
| Track / Module | Security — CCNA Cybersecurity — [02 Security Monitoring](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Intermediate |
| Estimated time | 210 minutes |
| Platforms | GNS3, CML, EVE-NG + VirtualBox VMs |
| Requirements | IOSv, IOSvL2, Kali Linux, Ubuntu 24.04 + Docker (DVWA), Suricata (all free/evaluation) — see lab.yaml |
| Exam mapping | CCNA Cybersecurity 200-201 v1.2 — 2.1, 2.5, 2.6 |
| Validation status | Static review — `gen_attack_data.py` and `attack_triage.py` were run here on synthetic data (section 10); the attacks themselves were not executed |

> **Legal and ethics note.** Every attack in this lab targets systems you built, on an isolated segment with no
> route to any other network. DVWA is deliberately vulnerable: never expose it to a real network. Running these
> tools against systems you do not own or are not authorised in writing to test is illegal in most countries.
> Flood tests are rate-limited (`-i u100`, `-c`) so they do not starve the host running the emulator.

## 1. Objective

- Enumerate the **attack surface** of a server (reachable services, entry points, users) and distinguish it from its **vulnerabilities** (specific weaknesses) — then reduce both.
- Run and recognise a **SYN flood (DoS)**, a **spoofed many-source flood (DDoS model)** and an **ARP-spoofing man-in-the-middle**, and name the protocol weakness each abuses.
- Run and recognise **SQL injection**, **command injection** and **reflected cross-site scripting** against DVWA, in web logs and IDS alerts.
- Apply one mitigation for each and verify it.

## 2. Scenario

A web developer at corp.example.com asks the SOC "how exposed is our new web server and what would an
attack look like in our logs?". You get an isolated copy of the server (WEB1 running DVWA), a lab attacker
(KALI) and a sensor. You map exposure, attack the copy, and hand the developer a table of evidence and fixes.

## 3. Required Devices

| Device | Role | Suggested image | Free option | Qty |
|---|---|---|---|---|
| R1 | Router-on-a-stick | IOSv 15.9 | CML-Free includes IOSv | 1 |
| SW1 | Access switch, SPAN, Dynamic ARP Inspection | IOSvL2 15.2 | CML-Free includes IOSvL2 | 1 |
| KALI | Lab attacker: nmap, hping3, dsniff, curl | Kali Linux | Yes | 1 |
| CL1 | Victim user | Ubuntu 24.04 Desktop | Yes | 1 |
| WEB1 | Target: Docker + DVWA (`docker run -d -p 80:80 vulnerables/web-dvwa`) — also leave MySQL 3306 and SSH exposed for Task 1 | Ubuntu Server 24.04 | Yes | 1 |
| SENSOR | tcpdump, Suricata + ET Open rules, Python 3 + scapy | Ubuntu Server 24.04 | Yes | 1 |

Set fixed MAC addresses in GNS3/CML: R1 Gi0/0 `0200.0000.0001`, CL1 `02:00:00:00:00:21`, KALI `02:00:00:00:00:66` (needed for the DAI ACL).

## 4. Topology

```mermaid
flowchart TB
    R1["R1<br/>Gi0/0.10 10.20.10.1<br/>Gi0/0.99 10.20.99.1<br/>Gi0/0.100 10.20.100.1"] -- "Gi0/0 trunk 10,99,100" --- SW1["SW1<br/>SPAN VLAN 10,100 → Gi1/1<br/>DAI VLAN 10"]
    SW1 -- "Gi0/1 VLAN 10" --- CL1["CL1 10.20.10.21"]
    SW1 -- "Gi0/2 VLAN 10" --- KALI["KALI 10.20.10.66 (lab attacker)"]
    SW1 -- "Gi0/3 VLAN 100" --- WEB1["WEB1 10.20.100.20<br/>DVWA :80, MySQL :3306, SSH :22"]
    SW1 -- "Gi1/0 VLAN 99" --- SENSOR["SENSOR 10.20.99.50"]
    SW1 -. "Gi1/1 SPAN" .-> SENSOR
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway |
|---|---|---|---|
| R1 | Gi0/0.10 / .99 / .100 | 10.20.10.1 / 10.20.99.1 / 10.20.100.1 (/24) | — |
| CL1 | eth0 | 10.20.10.21/24 | 10.20.10.1 |
| KALI | eth0 | 10.20.10.66/24 | 10.20.10.1 |
| WEB1 | eth0 | 10.20.100.20/24 | 10.20.100.1 |
| SENSOR | eth0 / eth1 | 10.20.99.50/24 / none | 10.20.99.1 |

## 6. VLAN Table

| VLAN | Name | Subnet | Gateway | Ports |
|---|---|---|---|---|
| 10 | USERS | 10.20.10.0/24 | 10.20.10.1 | Gi0/1, Gi0/2 |
| 99 | MGMT | 10.20.99.0/24 | 10.20.99.1 | Gi1/0 |
| 100 | SERVERS | 10.20.100.0/24 | 10.20.100.1 | Gi0/3 |

## 7. Configuration Files

| File | Purpose |
|---|---|
| [configs/initial/R1.cfg](configs/initial/R1.cfg), [configs/final/R1.cfg](configs/final/R1.cfg) | Router-on-a-stick (unchanged) |
| [configs/initial/SW1.cfg](configs/initial/SW1.cfg) | VLANs, SPAN — no ARP protection |
| [configs/final/SW1.cfg](configs/final/SW1.cfg) | Adds Dynamic ARP Inspection with a static ARP ACL |
| [scripts/gen_attack_data.py](scripts/gen_attack_data.py) | Synthetic reference evidence (web log, flows, ARP capture) |
| [scripts/attack_triage.py](scripts/attack_triage.py) | Classifies web requests, flood patterns and ARP changes |

## 8. Implementation Steps

**Task 1 — Attack surface vs vulnerability (2.1).**

1. From KALI: `nmap -sS -sV -p- 10.20.100.20 -oN web1-surface.txt`. On WEB1: `sudo ss -tulpn` and `docker ps`.
2. Browse DVWA from CL1 (`http://10.20.100.20/`, log in with the DVWA default lab account shown on its login page, *Create/Reset Database*, set *DVWA Security* to **low**). List every entry point: URL + parameter (`/vulnerabilities/sqli/?id=`, `/vulnerabilities/exec/` field `ip`, `/vulnerabilities/xss_r/?name=`, file upload, login form).
3. Fill a table with four columns: **attack surface item** (port, service, parameter, account), **vulnerability** (the specific weakness, if any), **how you know** (scan, test, version), **reduction** (remove, restrict, patch, validate input).
   Example: TCP 3306 reachable from the user VLAN = attack surface; MySQL accepting remote root log-in = vulnerability. Closing 3306 shrinks the surface even if no vulnerability is known.
4. Reduce: bind MySQL to 127.0.0.1 (or stop publishing the port), restrict SSH to VLAN 99 with `ufw`, re-run the scan and compare.

**Task 2 — Baseline capture.** On SENSOR: `sudo suricata-update && sudo suricata -i eth1 -D`
and `sudo tcpdump -i eth1 -nn -w /var/tmp/lab0203.pcap &`. Tail `/var/log/suricata/fast.log`.

**Task 3 — DoS and DDoS (2.5).**

1. On WEB1: `sudo sysctl -w net.ipv4.tcp_syncookies=0` (only for this demonstration) and watch `watch -n1 'ss -s; ss -tn state syn-recv | wc -l'`.
2. From KALI, rate-limited SYN flood: `sudo hping3 -S -p 80 -i u100 -c 20000 10.20.100.20`. SYN-RECV entries climb; CL1 page loads slow down.
3. Spoofed-source version (models a DDoS seen from the victim): `sudo hping3 -S -p 80 -i u100 -c 20000 --rand-source 10.20.100.20`. Note that the victim now cannot block one address.
4. Turn SYN cookies back on (`net.ipv4.tcp_syncookies=1`) and repeat step 2: the backlog no longer fills.
5. Explain the difference between DoS (one source), DDoS (many — usually a botnet), and the reflection/amplification variant (spoofed requests to open DNS/NTP/memcached servers whose larger replies hit the victim) — not reproduced here.

**Task 4 — Protocol-based MITM: ARP spoofing (2.5).**

1. On CL1: `ip neigh show 10.20.10.1` — note R1's MAC.
2. On KALI: `sudo sysctl -w net.ipv4.ip_forward=1`, then in two terminals
   `sudo arpspoof -i eth0 -t 10.20.10.21 10.20.10.1` and `sudo arpspoof -i eth0 -t 10.20.10.1 10.20.10.21`.
3. On CL1, `ip neigh` now shows the gateway at `02:00:00:00:00:66`; `curl http://10.20.100.20/login.php` still works — but KALI's `tcpdump -i eth0 -A port 80` sees it. That is a man-in-the-middle: ARP has no authentication, so any host can claim any IP.
4. Mitigate: apply the DAI lines of `configs/final/SW1.cfg`. `show ip arp inspection statistics vlan 10` shows drops and `%SW_DAI-4-ACL_DENY` messages appear; CL1's ARP entry recovers.

**Task 5 — Web application attacks (2.6).** From KALI, against DVWA at security level *low*:

```bash
# Cookie values come from your browser session (PHPSESSID) and security=low
C='PHPSESSID=<your-lab-session>; security=low'
curl -s -b "$C" "http://10.20.100.20/vulnerabilities/sqli/?id=1'+OR+'1'='1&Submit=Submit" | grep -c 'First name'
curl -s -b "$C" --data-urlencode "ip=127.0.0.1; id" -d "Submit=Submit" http://10.20.100.20/vulnerabilities/exec/ | grep uid=
curl -s -b "$C" "http://10.20.100.20/vulnerabilities/xss_r/?name=%3Cscript%3Ealert(1)%3C/script%3E" | grep -o '<script>alert(1)</script>'
```

- **SQL injection:** the quote closes the string in the SQL statement and `OR '1'='1'` makes the WHERE clause always true — every row is returned.
- **Command injection:** `;` ends the `ping` command the page builds and runs `id` as the web-server user.
- **Reflected XSS:** the page echoes `name` without encoding, so the browser of whoever opens the link runs the script (stealing cookies, redirecting, defacing).

Export the web server log (`docker logs <container>` or `/var/log/apache2/access.log` inside it) to SENSOR and run
`python3 attack_triage.py web access.log`. Check Suricata `fast.log` for ET web-attack signatures.
Set DVWA Security to **impossible**, repeat, and compare (parameterised query, input allow-list, output encoding).

**Task 6 — Offline triage.** Without the live lab, generate the reference evidence and triage it:

```bash
python3 gen_attack_data.py ev && python3 attack_triage.py web ev/access.log
python3 attack_triage.py dos ev/flows.csv && python3 attack_triage.py arp ev/arp.pcap
```

## 9. Verification

| Check | Evidence | Proves |
|---|---|---|
| Surface vs vulnerability table complete; before/after nmap differ | `web1-surface.txt` ×2, table | 2.1 |
| SYN flood visible and mitigated | `ss -s` SYN-RECV count; flows with SYN only; cookies on → backlog stays low | 2.5 DoS/DDoS |
| ARP MITM visible and blocked | `ip neigh` change on CL1; DAI drop counters | 2.5 protocol-based, MITM |
| Web attacks in logs and IDS | `attack_triage.py web` classifications; Suricata alerts; no effect at *impossible* | 2.6 |

## 10. Expected Output

Output of the scripts as run here on the synthetic evidence:

```text
$ python3 attack_triage.py web ev/access.log
02/Dec/2026:14:00:21 +0000 10.20.10.66   SQL injection        GET /dvwa/vulnerabilities/sqli/?id=1' OR '1'='1&Submit=Submit  ua=sqlmap/1.8 (lab)
02/Dec/2026:14:00:28 +0000 10.20.10.66   SQL injection        GET /dvwa/vulnerabilities/sqli/?id=1' UNION SELECT user,password FROM user  ua=sqlmap/1.8 (lab)
02/Dec/2026:14:00:35 +0000 10.20.10.66   SQL injection        GET /dvwa/vulnerabilities/sqli/?id=1' AND SLEEP(5)-- -&Submit=Submit  ua=sqlmap/1.8 (lab)
02/Dec/2026:14:00:42 +0000 10.20.10.66   Command injection    POST /dvwa/vulnerabilities/exec/?ip=127.0.0.1; cat /etc/passwd  ua=curl/8.5.0
02/Dec/2026:14:00:49 +0000 10.20.10.66   Command injection    POST /dvwa/vulnerabilities/exec/?ip=127.0.0.1 && id  ua=curl/8.5.0
02/Dec/2026:14:00:56 +0000 10.20.10.66   Cross-site scripting GET /dvwa/vulnerabilities/xss_r/?name=<script>alert(document.cookie)</scri  ua=curl/8.5.0
02/Dec/2026:14:01:03 +0000 10.20.10.66   Cross-site scripting GET /dvwa/vulnerabilities/xss_r/?name=<img src=x onerror=alert(1)>  ua=curl/8.5.0
02/Dec/2026:14:01:10 +0000 10.20.10.66   Path traversal       GET /dvwa/vulnerabilities/fi/?page=../../../../etc/passwd  ua=curl/8.5.0

summary per source:
  10.20.10.21   normal=4
  10.20.10.66   Command injection=2, Cross-site scripting=2, Path traversal=1, SQL injection=3

$ python3 attack_triage.py dos ev/flows.csv
10.20.100.20:443 14:00   flows=   30 syn_only= 0.0% sources=  10 rate=    1.0/s top_source_share= 0.0% -> normal (handshakes complete)
10.20.100.20:80 14:01    flows=  400 syn_only=100.0% sources=   1 rate=  200.5/s top_source_share=100.0% -> DoS: SYN flood dominated by one source
    top SYN source 10.20.10.66     400
10.20.100.20:80 14:02    flows=  600 syn_only=100.0% sources= 227 rate=  333.9/s top_source_share= 1.3% -> DDoS-like: SYN flood from many sources

$ python3 attack_triage.py arp ev/arp.pcap
ALERT 10.20.10.1 moved from 02:00:00:00:00:01 to 02:00:00:00:00:66 (op=reply to 10.20.10.21) - possible ARP spoofing / MITM
ALERT 10.20.10.21 moved from 02:00:00:00:00:21 to 02:00:00:00:00:66 (op=reply to 10.20.10.1) - possible ARP spoofing / MITM
```

(The script prints one ALERT per changed binding; repeated spoofed replies do not repeat the alert.)

Representative device output (not captured from a device):

```text
SW1# show ip arp inspection statistics vlan 10
 Vlan      Forwarded        Dropped     DHCP Drops      ACL Drops
 ----      ---------        -------     ----------      ---------
   10             14             38              0             38
```

## 11. Troubleshooting Scenarios

| # | Symptom | Cause | Fix |
|---|---|---|---|
| A | After enabling DAI, CL1 loses its gateway entirely | R1's MAC differs from the ARP ACL, or the trunk is not trusted | Check `show interfaces Gi0/0` on R1; add `ip arp inspection trust` on the trunk |
| B | hping3 flood has no visible effect | SYN cookies are on (default on Ubuntu) or the rate is too low | Check `sysctl net.ipv4.tcp_syncookies`; this is the mitigation working |
| C | arpspoof works but CL1 loses all connectivity | IP forwarding off on KALI — traffic is black-holed (a DoS, not a MITM) | `sysctl -w net.ipv4.ip_forward=1` |
| D | SQLi payload returns nothing | DVWA security not *low*, database not created, or session cookie missing | Reset DB, set level, pass both cookies |
| E | Suricata shows no web alerts | Rules not loaded, or sensor not on the SPAN interface | `suricata-update`; check `-i eth1`; `tcpdump -i eth1 port 80` |

## 12. Final Solution

| Attack | Weakness abused | Best evidence | Mitigation applied |
|---|---|---|---|
| SYN flood (DoS) | TCP half-open state kept per SYN | SYN-only flows from one source, SYN-RECV backlog | SYN cookies, rate limits, upstream filtering |
| Spoofed flood (DDoS model) | Same, plus no single source to block | Thousands of sources, SYN-only | Upstream scrubbing / provider DDoS service, anycast, SYN proxy |
| ARP spoofing (protocol-based MITM) | ARP has no authentication | Changed IP-to-MAC binding, duplicate MACs | DAI (with DHCP snooping or static ACL), port security, encrypted protocols |
| SQL injection | Query built from user input | Quotes, `UNION SELECT`, `SLEEP()` in URLs; DB errors | Parameterised queries, least-privilege DB account, WAF |
| Command injection | Shell command built from user input | Shell metacharacters + commands in parameters | No shell calls, strict allow-lists |
| Reflected XSS | Output not encoded | `<script>`, event handlers in parameters | Context-aware output encoding, Content-Security-Policy, HttpOnly cookies |

## 13. Lessons Learned

- Attack surface is everything an attacker can reach; a vulnerability is a specific flaw in part of it. Reducing surface helps even against unknown flaws.
- Network attacks often abuse a protocol working as designed (ARP trusts everyone; TCP keeps state for every SYN).
- Web attacks all come from one root cause: data from the user is treated as code (SQL, shell, HTML/JS).
- Logs show the request; only the response or the database/OS shows whether it succeeded.

## 14. Cleanup and Reset

1. KALI: stop arpspoof/hping3 (`Ctrl+C`), `sudo sysctl -w net.ipv4.ip_forward=0`.
2. WEB1: `sudo sysctl -w net.ipv4.tcp_syncookies=1`; `docker rm -f $(docker ps -q)`; revert MySQL/SSH changes or delete the VM.
3. SW1: reload `configs/initial/SW1.cfg` (or `no ip arp inspection vlan 10`). SENSOR: stop Suricata and tcpdump, delete `/var/tmp/lab0203.pcap`.
4. Delete the synthetic `ev/` folder, or delete the whole GNS3/CML project.
