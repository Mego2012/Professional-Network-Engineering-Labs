# Lab 04-09 — Detection Tuning and Verdict Metrics: Measure Every Source Against Ground Truth

| Item | Value |
|---|---|
| Lab ID | `ccnacbr-lab-04-09-detection-tuning-and-verdict-metrics` |
| Track / Module | Security — CCNA Cybersecurity — [04 Network Intrusion Analysis](../../README.md) |
| Level | 3 Advanced — tune detections with numbers, not opinions |
| Difficulty | Expert |
| Estimated time | 300 minutes |
| Platforms | VirtualBox, Hyper-V, VMware Workstation (offline) |
| Requirements | Ubuntu 24.04 with suricata 7, softflowd, nfdump 1.7, jq; Python 3 + scapy |
| Exam mapping | CCNA Cybersecurity 200-201 v1.2 — 4.1 (a–f), 4.2 (a–e), 4.3, 4.4, 4.5, 4.10 |
| Validation status | Static review, partly executed. **Executed while writing:** `gen_dataset.py` (two runs byte-identical), Suricata 7.0.3 (`--runmode single`) with `rules-v1.rules` and `solution/rules-v2.rules`, softflowd + nfdump 1.7.3, `flow_beacon.py`, `score.py` for every source combination, and `control_eval.py`. Every number in sections 9, 10 and 12 comes from those runs. Proxy and AV logs are synthetic. |

> **Ethics:** the SQL injection strings, scans, tunnels and brute-force sessions are generated packets in a file.
> Never point the same techniques at systems you do not own; the "authorised scanner" sessions model a change-approved
> test, which is the only way such traffic is legitimate on a real network.

## 1. Objective

- Score every detection source — IDS (4.1.a), firewall models (4.1.b), application control (4.1.c), proxy log (4.1.d),
  antivirus (4.1.e) and NetFlow (4.1.f) — against labelled sessions.
- Compute and interpret **TP, FP, FN, TN and benign** (4.2.a–e), precision and recall, per rule and per category.
- Repair noisy and broken regular expressions and thresholds in a rule set (4.10).
- Decide which rules may **drop inline** and which must stay **alert-only on a tap** (4.4).
- Compare packet filtering, stateful inspection and application-aware DPI on the same sessions (4.3), and show what
  flow data alone can and cannot detect (4.5).

## 2. Scenario

*Corp Example*'s SOC inherited a Suricata rule set that produces a queue nobody trusts, and management wants to
switch the sensor to inline blocking "to stop the noise from becoming incidents". A purple-team exercise on
17 February 2027 (14:00–14:30 UTC) produced a capture with ground-truth labels. Your job: measure the current state,
tune it, decide what can block, and show which attacks each technology can and cannot see.

## 3. Required Devices

| Device | Role | Image / software | Qty |
|---|---|---|---|
| ANALYST1 | Generate, detect, score | Ubuntu 24.04 LTS, 2 vCPU / 4 GB; `sudo apt install suricata softflowd nfdump jq python3-venv`; scapy via pip | 1 |
| LAB-NET | Hypervisor internal network (offline) | Internal network | 1 |

## 4. Topology

```mermaid
flowchart LR
    subgraph OUT["Outside (lab)"]
        A1["198.51.100.200 SQLi"]
        A2["198.51.100.201 SSH brute force"]
        A3["198.51.100.202 ACK scan"]
        C2["203.0.113.10 beacon / .30 exfil / .44 SSH-on-443"]
        OK["news/shop/forum, update 198.51.100.50, CDN"]
    end
    OUT --- FW["Edge firewall<br/>(modelled 3 ways)"]
    FW --- SEG["10.0.50.0/24 — sensor (tap) + transparent proxy (monitor mode)"]
    SEG --- WEB["WEB 10.0.50.80"]
    SEG --- PCS["PCs .21–.25, .30–.35"]
    SEG --- SCN["Scanner 10.0.50.5 (CHG-4410)"]
    SEG --- ADM["Admin 10.0.50.10"]
    SEG --- DNS["Resolver 10.0.50.53"]
```

## 5. IP Addressing Table

| Host | Address | Ground-truth role |
|---|---|---|
| WEB | 10.0.50.80 | Intranet web server (target of SQLi, SSH brute force) |
| PC-21 | 10.0.50.21 | Beaconing (C2) and TLS exfiltration |
| PC-22 / PC-23 / PC-25 | 10.0.50.22 / .23 / .25 | EICAR download / DNS tunnel / SSH over 443 |
| PC-24 | 10.0.50.24 | Normal software-update agent (polls every 60 s) |
| PC-30 … PC-35 | 10.0.50.30–35 | Normal users |
| Scanner | 10.0.50.5 | Authorised vulnerability scan, change CHG-4410 |
| Admin | 10.0.50.10 | Normal admin SSH |
| Resolver | 10.0.50.53 | Internal DNS |

## 6. VLAN Table

Not applicable — single segment, offline lab.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [scripts/gen_dataset.py](scripts/gen_dataset.py) | Writes `traffic.pcap` (1802 frames), `labels.csv` (157 sessions), `proxy.log` (63), `av.log` (1) |
| [scripts/labpcap.py](scripts/labpcap.py) | Helper library for the generator |
| [scripts/score.py](scripts/score.py) | Matches detections to sessions; per-rule and total TP/benign/FP, FN, TN, precision, recall per category |
| [scripts/flow_beacon.py](scripts/flow_beacon.py) | NetFlow heuristics: beacon (interval CV), volume, fan-out; writes a detections CSV |
| [scripts/control_eval.py](scripts/control_eval.py) | Stateless vs stateful vs application-aware firewall on the labelled sessions |
| [configs/rules-v1.rules](configs/rules-v1.rules) | Inherited rule set (sid 9009001–9009005) |
| [configs/solution/rules-v2.rules](configs/solution/rules-v2.rules) | Tuned rule set — the answer key; do not open before Task 5 |

## 8. Implementation Steps

**Task 1 — Generate the dataset and read the labels.**

```bash
mkdir -p ~/lab0409 && cd ~/lab0409
~/cbr-venv/bin/python <lab>/scripts/gen_dataset.py -d data
cut -d, -f8,9 data/labels.csv | sort | uniq -c
```

**Task 2 — Baseline: score the inherited rules (4.1.a, 4.2).**

```bash
mkdir ids-v1 && suricata --runmode single -r data/traffic.pcap -S <lab>/configs/rules-v1.rules -l ids-v1 -k none \
  --set vars.address-groups.HOME_NET="[10.0.50.0/24]"
python3 <lab>/scripts/score.py -l data/labels.csv --eve ids-v1/eve.json --per-rule
```

Definitions used by `score.py`: an alerted session is **TP** if labelled malicious, **benign** if labelled
authorized (a real attack pattern, but approved), **FP** if normal. A malicious session without any detection is
**FN**; any other session without detection is **TN**. Precision = (TP + benign) / alerted; recall is shown per
session and, more usefully, per **attack category** (was the incident detected at all?).

**Task 3 — Other sources (4.1.d, 4.1.e, 4.1.f, 4.5).**

```bash
python3 <lab>/scripts/score.py -l data/labels.csv --proxy data/proxy.log --proxy-category uncategorized --av data/av.log --per-rule
mkdir -p flows && nfcapd -p 2055 -w ./flows -D -P $PWD/nfcapd.pid
softflowd -r data/traffic.pcap -n 127.0.0.1:2055 -v 9 && sleep 2 && kill "$(cat nfcapd.pid)"
nfdump -R flows -q -o "fmt:%ts|%pr|%sa|%sp|%da|%dp|%pkt|%byt" > data/flows.txt
python3 <lab>/scripts/flow_beacon.py data/flows.txt --out flowdet.csv
python3 <lab>/scripts/score.py -l data/labels.csv --detections flowdet.csv --per-rule
```

Read the beacon heuristic: coefficient of variation (CV) = standard deviation of the intervals ÷ their mean.
CV 0.000 is a perfectly regular timer; the C2 implant's ±10 % jitter gives about 0.06.

**Task 4 — Firewall models and application control (4.3, 4.1.b, 4.1.c).**

```bash
python3 <lab>/scripts/control_eval.py -l data/labels.csv --eve ids-v1/eve.json --proxy data/proxy.log
```

Explain each column difference: why does only the stateful model stop the ACK scan, and why does only the
application-aware model stop SSH on TCP 443 and the uncategorised beacon?

**Task 5 — Tune the rules (4.10).** Copy `rules-v1.rules` to `rules-v2.rules` and fix, one at a time, re-scoring
after each change:

1. 9009001 `pcre:"/(union|select|or)/i"` — which normal URIs match and why? Write a pattern for SQL *syntax*, not
   SQL *words*.
2. 9009002 `pcre:"/^[a-z0-9]{25,}\./i"` — what do the six FP names have in common? Use the base32 alphabet.
3. 9009003 `track by_dst, count 50` — why is the brute force never reported?
4. 9009005 — raw-IP requests: the update agent is a known, approved service.
5. Add an application-control rule for SSH on TCP 443 (`app-layer-protocol:ssh`).

Then compare with [solution/rules-v2.rules](configs/solution/rules-v2.rules).

**Task 6 — Inline or tap (4.4).** For each v1 and v2 rule, the FP column is the number of normal sessions an
inline IPS would have **dropped** if the rule used `drop`. Write the decision table: drop / alert-only / disable.
Remember the other inline costs: added latency, a failure point (fail-open vs fail-closed), and that a tap cannot
block anything.

**Task 7 — Combine sources.**

```bash
printf '# approved periodic services\n198.51.100.50:80\n' > allow.txt
python3 <lab>/scripts/flow_beacon.py data/flows.txt --allow allow.txt --out flowdet2.csv
python3 <lab>/scripts/score.py -l data/labels.csv --eve ids-v2/eve.json --proxy data/proxy.log --av data/av.log \
  --detections flowdet2.csv --per-rule
```

## 9. Verification

| Check | Expected |
|---|---|
| Dataset | 1802 frames; 157 sessions: 86 malicious, 3 authorized, 68 normal |
| v1 total | 87 alerted sessions: TP 42, benign 2, FP 43; FN 44, TN 26; precision 0.51 |
| v1 misses | ack-scan, exfil-tls, ssh-bruteforce, ssh-over-443 (0 detected); sqli 3/5 |
| v2 total | 39 alerted sessions: TP 36, benign 3, FP 0; precision 1.00; only ack-scan and exfil-tls missed |
| Flow heuristics | VOLUME 257 465 B to 203.0.113.30:443; BEACON n=25 cv 0.059 (C2) and cv 0.000 (update agent); FANOUT 10 hosts |
| All sources (v2 + proxy + AV + flows with allow-list) | 50 alerted: TP 47, benign 3, FP 0; all 8 attack categories detected |
| Firewall models | Matches the table in section 10 |

## 10. Expected Output

Produced while writing the lab:

```text
$ score.py ... --eve ids-v1/eve.json --per-rule
ids:9009001            sessions= 17  TP=  3 benign= 2 FP= 12  precision= 0.29  session-recall= 0.03
ids:9009002            sessions= 19  TP= 13 benign= 0 FP=  6  precision= 0.68  session-recall= 0.15
ids:9009004            sessions=  1  TP=  1 benign= 0 FP=  0  precision= 1.00  session-recall= 0.01
ids:9009005            sessions= 50  TP= 25 benign= 0 FP= 25  precision= 0.50  session-recall= 0.29
----------------------------------------------------------------------------------------------------
ALL SOURCES            sessions= 87  TP= 42 benign= 2 FP= 43  precision= 0.51  session-recall= 0.49
confusion: TP=42 benign=2 FP=43 FN=44 TN=26
attack categories: ack-scan 0/10 MISSED, c2-beacon 25/25, dns-tunnel 13/13, exfil-tls 0/1 MISSED, malware-download 1/1, sqli 3/5, ssh-bruteforce 0/30 MISSED, ssh-over-443 0/1 MISSED

$ score.py ... --proxy data/proxy.log --av data/av.log
ALL SOURCES            sessions= 26  TP= 26 benign= 0 FP=  0  precision= 1.00  session-recall= 0.30
attack categories: ... c2-beacon 25/25, ... malware-download 1/1, ... (all others MISSED)

$ flow_beacon.py data/flows.txt --out flowdet.csv
VOLUME  10.0.50.21 -> 203.0.113.30:443  257465 bytes in one flow
BEACON       10.0.50.21 -> 203.0.113.10:80  n=25 mean=61.3s cv=0.059
BEACON       10.0.50.24 -> 198.51.100.50:80  n=25 mean=60.0s cv=0.000
FANOUT  198.51.100.202 -> 10 inside hosts with single-packet TCP flows
$ score.py ... --detections flowdet.csv --per-rule
netflow:beacon         sessions= 50  TP= 25 benign= 0 FP= 25  precision= 0.50  session-recall= 0.29
netflow:fanout         sessions= 10  TP= 10 benign= 0 FP=  0  precision= 1.00  session-recall= 0.12
netflow:volume         sessions=  1  TP=  1 benign= 0 FP=  0  precision= 1.00  session-recall= 0.01

$ control_eval.py ...
category (sessions)                  stateless    stateful   app-aware   blocked/total
ack-scan                                 0/10       10/10       10/10
c2-beacon                                0/25        0/25       25/25
dns-tunnel                               0/13        0/13        0/13
exfil-tls                                0/1         0/1         0/1
malware-download                         0/1         0/1         0/1
sqli                                     0/5         0/5         0/5
ssh-bruteforce                          30/30       30/30       30/30
ssh-over-443                             0/1         0/1         1/1
(authorized) vuln-scan-CHG-4410          0/3         0/3         0/3
(normal) admin-ssh                       0/1         0/1         0/1
(normal) dns                             0/12        0/12        0/12
(normal) update-poll                     0/25        0/25        0/25
(normal) web                             0/24        0/24        0/24
(normal) web-tls                         0/6         0/6         0/6

$ score.py ... v2 + proxy + AV + flows (allow-listed)
ALL SOURCES            sessions= 50  TP= 47 benign= 3 FP=  0  precision= 1.00  session-recall= 0.55
confusion: TP=47 benign=3 FP=0 FN=39 TN=68
attack categories: ack-scan 10/10, c2-beacon 25/25, dns-tunnel 1/13, exfil-tls 1/1, malware-download 1/1, sqli 5/5, ssh-bruteforce 3/30, ssh-over-443 1/1
```

Session recall stays low with v2 because thresholded rules (`limit`, `threshold`) deliberately raise one alert per
incident, not one per session — category recall is the metric that matters for triage. Note also that softflowd in
read mode printed flow start times on the analysis host's clock in this run (2026-12-29 …), not the capture's 2027
times; intervals and byte counts were correct. Use the capture or eve.json for absolute times.

## 11. Troubleshooting Scenarios

**Fault 1 — "Half the SQL injection alerts are on our own HR forms."** v1 9009001 matches the **words**
`union`, `select` and `or` anywhere in the URI: `/news/union-strike-2027`, `/shop/select?item=3…`,
`/store/order-history`, `/hr/forms/holiday-request` (`f`**`or`**`ms`). Precision 0.29, and it still missed
`;DROP TABLE` and `AND SLEEP(5)`. Fix: match syntax — a quote followed by `OR`/`AND`, `UNION` + whitespace +
`SELECT`, `;` + `DROP TABLE`, `SLEEP(n)`. In a Suricata rule `;` ends an option, so write it as `\x3b` inside
`pcre`. Suricata's `http.uri` buffer is normalised (percent-decoded), so match `'` and spaces, not `%27`/`%20`.

**Fault 2 — "The DNS tunnel rule fires on the CDN."** v1 9009002 `^[a-z0-9]{25,}\.` matches 32-character **hex**
labels such as `28495a9b696a60e1ff2dcdee404680db.cdn.example.com`. Base32 uses `a–z` and `2–7` only and the tunnel
labels are 50 characters: `^[a-z2-7]{40,}\.` removes all six FPs while still matching the tunnel (no `0`, `1`, `8`,
`9` in base32; hex labels almost always contain them). Add `threshold: type limit` to get one alert per source.

**Fault 3 — "Thirty SSH logins in 45 s and no alert."** v1 9009003 counts by **destination** with `count 50`; the
attack opened 30 sessions. Track by **source** with a count that fits the attack rate (`track by_src, count 10,
seconds 60` → 3 alerts in v2), and remember that an inbound SSH policy (section 10 firewall table) blocks it anyway.

**Fault 4 — "Switch everything to drop."** With v1 inline, the FP column says 43 normal sessions would have been
dropped in 30 minutes — including every update poll (9009005) and intranet pages (9009001). Inline blocking is only
safe for rules with measured FP = 0 over a representative period.

**Fault 5 — "The beacon heuristic flags the update agent."** CV 0.000 at exactly 60 s is the most regular traffic
in the dataset — and it is approved. Periodicity alone is not malice: allow-list known services (`--allow`) and
combine with other evidence (uncategorised destination, raw IP host header, new domain).

## 12. Final Solution

Tuned rules: [solution/rules-v2.rules](configs/solution/rules-v2.rules).

| Rule | v1 problem | v2 change | v1 → v2 (TP / benign / FP) | Inline decision |
|---|---|---|---|---|
| 9009001 SQLi | SQL words, unanchored | SQL syntax patterns, `\x3b` for `;` | 3/2/12 → 5/3/0 | Drop after a longer FP-free period; keep the CHG scanner allow-listed by change window |
| 9009002 DNS tunnel | hex labels match | base32 class, ≥ 40 chars, `limit` | 13/0/6 → 1/0/0 (one alert per source) | Alert-only (blocking DNS breaks hosts) |
| 9009003 SSH brute force | `by_dst`, count 50 | `by_src`, count 10 / 60 s | 0/0/0 → 3/0/0 | Drop (or block at the firewall) |
| 9009004 EICAR | — | unchanged | 1/0/0 | Drop |
| 9009005 raw-IP host | flags the update agent | exclude 198.51.100.50 | 25/0/25 → 25/0/0 | Alert-only (policy signal) |
| 9009006 SSH on 443 | missing | `app-layer-protocol:ssh` to port 443 | — → 1/0/0 | Drop |

Verdicts (4.2): SQLi from 198.51.100.200 — TP; scanner 10.0.50.5 — **benign** (CHG-4410); intranet pages flagged by
v1 — FP; SSH brute force under v1 — **FN**; exfil-tls under IDS — FN, found only by NetFlow volume; update polls not
alerted by v2 — TN.

Coverage by technology (4.1): IDS — sqli, dns-tunnel, malware, ssh-bruteforce, ssh-over-443, c2 (raw IP); firewall
(stateful) — prevents ack-scan and inbound SSH; application control — ssh-over-443, uncategorised beacon; proxy
categories — c2-beacon; AV — malware-download; NetFlow — c2-beacon (timing), exfil-tls (volume), ack-scan
(fan-out). No single source detects all eight categories; together they do.

## 13. Lessons Learned

- Measure before tuning: precision per rule and recall per category turn "noisy" into a fixable number.
- Regular expressions match characters, not intent — anchor them and use the narrowest character class.
- Thresholds must match attack rate and tracking direction, or they silently produce false negatives.
- Only rules with measured FP = 0 belong in inline drop mode; everything else stays on the tap.
- Flow data finds what payload rules cannot (encrypted volume, timing, fan-out) but needs allow-lists for approved
  periodic services.

## 14. Cleanup and Reset

```bash
pkill -F ~/lab0409/nfcapd.pid 2>/dev/null || true
rm -rf ~/lab0409
```

Revert ANALYST1 to its snapshot if you installed extra packages. No device configuration was changed.
