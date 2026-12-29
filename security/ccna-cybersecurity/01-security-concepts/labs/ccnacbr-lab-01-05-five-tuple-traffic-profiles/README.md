# Lab 01-05 — Five-Tuple Flows, Traffic Profiles and Detection Types

| Item | Value |
|---|---|
| Lab ID | `ccnacbr-lab-01-05-five-tuple-traffic-profiles` |
| Track / Module | Security — CCNA Cybersecurity — [01 Security Concepts](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Intermediate |
| Estimated time | 120 minutes |
| Platforms | Ubuntu analyst VM on VirtualBox, VMware Workstation or Hyper-V, or a physical Linux workstation |
| Requirements | Python 3.10+ with `scapy` (PyPI), Wireshark/tshark 4.x; all free |
| Exam mapping | CCNA Cybersecurity 200-201 v1.2 — 1.3.g, 1.8, 1.9, 1.10, 1.11 |
| Validation status | Static review of the procedure. The generator and profiler were executed while writing the lab (Python 3.13, scapy, tshark 4.2.2); the output below is real output for `--seed 7` |

## 1. Objective

- Explain the **5-tuple** and build a flow (conversation) table from a capture with tshark and with a script (1.10).
- Build a **traffic profile** per inside host — bytes out/in, ratio, destinations, DNS-less connections — and spot
  **potential data loss** (1.9).
- Compare a **rule-based** detection (payload signature) with **statistical/behavioural** detections (periodicity,
  volume against peers) on the same data (1.11).
- Run a **sliding-window** detection and see how window length and threshold change the result (1.3.g).
- List what this sensor **could not see** and why (encryption, placement, missing host context) (1.8).

## 2. Scenario

A small accounting office mirrors its user VLAN (`10.0.10.0/24`) to a sensor every night for 30 minutes as a pilot.
The pilot capture from 2 November 2026, 01:50–02:20 UTC, is on your desk. Nobody should be working at that time,
but five PCs are on. Your lead wants three answers: *which host would you investigate first, what evidence supports
it, and which of our detection ideas would have fired?*

The capture is **synthetic**: a script you run creates it with documentation addresses, so you can regenerate it and
everybody gets the same packets.

## 3. Required Devices

| Device | Role | Suggested image | Free option | Qty |
|---|---|---|---|---|
| ANALYST01 | Analyst VM | Ubuntu Desktop 24.04 LTS, 2 vCPU / 4 GB | Yes | 1 |

Software: `sudo apt install -y tshark python3-venv` then `python3 -m venv ~/venv && ~/venv/bin/pip install scapy`.
Wireshark GUI is optional (Statistics → Conversations / Endpoints show the same tables).

## 4. Topology

The topology below is the office that the capture *simulates*; in the lab you only run ANALYST01.

```mermaid
flowchart LR
    subgraph USERS["User VLAN 10.0.10.0/24 (mirrored to the sensor)"]
      HR["HR-PC01 .11"]; F2["FIN-PC02 .12"]; ENG["ENG-PC03 .13"]; MKT["MKT-PC04 .14"]; F7["FIN-PC07 .23"]
    end
    USERS --- SW["Access switch<br/>SPAN of VLAN 10"] --> SENSOR["Sensor → office.pcap"]
    SW --- R["Gateway 10.0.10.1"]
    R --- SRV["Server VLAN 10.0.100.0/24<br/>DNS .53, FILES .20"]
    R --- NET["Simulated Internet<br/>203.0.113.0/24, 198.51.100.0/24"]
```

## 5. IP Addressing Table

| Host | IPv4 | MAC | Role in the capture |
|---|---|---|---|
| HR-PC01 | 10.0.10.11 | 52:54:00:0a:00:11 | User PC |
| FIN-PC02 | 10.0.10.12 | 52:54:00:0a:00:12 | User PC |
| ENG-PC03 | 10.0.10.13 | 52:54:00:0a:00:13 | User PC |
| MKT-PC04 | 10.0.10.14 | 52:54:00:0a:00:14 | User PC |
| FIN-PC07 | 10.0.10.23 | 52:54:00:1a:2b:3c | User PC |
| DNS | 10.0.100.53 | — | Internal resolver |
| FILES | 10.0.100.20 | — | SMB file server |
| portal.example.com / cdn.example.net | 203.0.113.80 / 203.0.113.120 | — | Approved SaaS and CDN |
| updates.example.net | 203.0.113.99 | — | Unknown "update" service |
| (no name) | 198.51.100.77 | — | Unknown external address |

## 6. VLAN Table

| VLAN | Subnet | Note |
|---|---|---|
| 10 (users, simulated) | 10.0.10.0/24 | Mirrored to the sensor; the only traffic in the capture |

## 7. Configuration Files

| File | Purpose |
|---|---|
| [scripts/gen_office_pcap.py](scripts/gen_office_pcap.py) | Builds `office.pcap` (about 14 300 packets, 20 MB) with scapy; `--seed` makes it reproducible |
| [scripts/profile_flows.py](scripts/profile_flows.py) | `flows` (5-tuple table), `hosts` (traffic profiles), `tuple` (one conversation), `detect` (rule + sliding window + periodicity + volume) |

## 8. Implementation Steps

**Task 1 — Generate the capture**

```bash
mkdir -p ~/lab0105 && cd ~/lab0105
cp -r <repo>/security/ccna-cybersecurity/01-security-concepts/labs/ccnacbr-lab-01-05-five-tuple-traffic-profiles/scripts .
~/venv/bin/python scripts/gen_office_pcap.py --out office.pcap --seed 7
capinfos office.pcap | grep -E 'packets|First packet|Last packet'
```

**Task 2 — Flows and the 5-tuple (1.10)**

1. Read the TCP conversation table: `tshark -r office.pcap -q -z conv,tcp | head -15`. Each line is one 5-tuple
   (`addressA:portA <-> addressB:portB`, protocol TCP). In tshark 4.x the `->` columns count A→B and the `<-`
   columns B→A.
2. Do the same with the script and note it orders by **bytes client→server** (upload):
   `~/venv/bin/python scripts/profile_flows.py office.pcap flows --top 12`.
3. Write down the 5-tuple of the largest upload. Isolate it in two ways:

   ```bash
   tshark -r office.pcap -Y 'ip.addr==10.0.10.23 && tcp.port==51544 && ip.addr==198.51.100.77 && tcp.port==443' | head -4
   ~/venv/bin/python scripts/profile_flows.py office.pcap tuple 10.0.10.23 51544 198.51.100.77 443 tcp
   ```

4. Answer: why is the *full* 5-tuple needed, and not only the two IP addresses? (Hint: FIN-PC07 also talks to the
   SaaS portal on 443 — list its other flows with `-Y 'ip.addr==10.0.10.23'`.)

**Task 3 — Traffic profiles and data loss (1.9)**

1. `~/venv/bin/python scripts/profile_flows.py office.pcap hosts`
2. For each host compare bytes out, bytes in and the out/in ratio. Client PCs normally download far more than they
   upload (ratio ≈ 0.01 here). Which host breaks the profile?
3. Check name resolution: `tshark -r office.pcap -Y 'dns.flags.response==1' -T fields -e ip.dst -e dns.qry.name -e dns.a | sort | uniq -c`.
   Which external address did a host connect to **without any DNS answer**? Why is that suspicious (hard-coded
   address, tooling that avoids DNS logging)?
4. Build the timeline for FIN-PC07: SMB read of 3.2 MB from the file server at 02:05:00, then 4.5 MB uploaded to
   198.51.100.77:443 at 02:14:07, in 3.9 seconds, with 38 kB returned — staging, then exfiltration, at 02:14 at night.

**Task 4 — Rule-based detection (1.11)**

1. The threat-intel team gave you one signature: the cleartext URI `/sync/check-in`. Search with tshark:
   `tshark -r office.pcap -Y 'http.request.uri contains "/sync/check-in"' -T fields -e frame.time -e ip.src -e http.host -e http.request.uri | head -3`
2. Run the script's detections: `~/venv/bin/python scripts/profile_flows.py office.pcap detect`.
   The `[rule]` line fires 28 times for ENG-PC03. Did the rule see the FIN-PC07 upload? Why not?

**Task 5 — Behavioural/statistical detections and the sliding window (1.3.g, 1.11)**

1. In the same `detect` output read the three statistical checks:
   - `[window]`: distinct destination ports per source in any 10-second sliding window, threshold 20.
   - `[stats] periodicity`: connections to the same destination with low jitter (coefficient of variation < 0.1).
   - `[stats] upload volume`: bytes out compared with the median of the peer hosts (alert at 10×).
2. Change the window and threshold and record what happens:

   ```bash
   ~/venv/bin/python scripts/profile_flows.py office.pcap detect --window 10 --ports 50 | sed -n 3,8p
   ~/venv/bin/python scripts/profile_flows.py office.pcap detect --window 2 --ports 20 | sed -n 3,8p
   ```

3. Fill this table in your notes: for each planted behaviour (upload, beacon, sweep) which detection type caught it,
   and which would have caught it if the beacon had used HTTPS.

**Task 6 — Visibility challenges (1.8)**

Answer in your notes, using the capture as evidence:

1. What is inside the 443 flows? (Open one in Wireshark: the payload is opaque — in the lab it is zero-filled to stand
   in for TLS records.) Which detections still worked without payload?
2. The sensor sees the user VLAN only. Would an Internet-edge sensor have seen the SMB staging flow? Would it have
   seen `10.0.10.23` as the source of the upload if the edge performs PAT?
3. Which host-level facts are missing to finish the case (logged-on user, process name that made the connection)?
   Which telemetry would provide them (Sysmon event 3, EDR, proxy authentication logs)?

## 9. Verification

| Check | Expected |
|---|---|
| `capinfos office.pcap` | ≈ 14 293 packets; first packet 2026-11-02 01:50:05 UTC |
| Largest upload 5-tuple | `10.0.10.23:51544 → 198.51.100.77:443 TCP`, 4 500 000 bytes client→server |
| `hosts` | 10.0.10.23 out/in ratio 0.76 (peers 0.01) and `198.51.100.77:443` in the no-DNS column |
| `detect` | rule HIT ENG-PC03 ×28; window ALERT 10.0.10.14 (40 ports); periodicity ALERT 10.0.10.13 → 203.0.113.99:80 (mean 60 s); volume ALERT 10.0.10.23 |
| Notes | A table mapping each planted behaviour to the detection type(s) that caught it and the visibility gap that limits each |

## 10. Expected Output

Real output (seed 7):

```text
$ tshark -r office.pcap -q -z conv,tcp | head -8
================================================================================
TCP Conversations
Filter:<No Filter>
                                                           |       <-      | |       ->      | |     Total     |    Relative    |   Duration   |
                                                           | Frames  Bytes | | Frames  Bytes | | Frames  Bytes |      Start     |              |
10.0.10.23:51544           <-> 198.51.100.77:443               31 39 kB        3220 4673 kB      3251 4713 kB    1442.000000000         3.9346
10.0.10.23:53314           <-> 10.0.100.20:445               2289 3323 kB        12 9648 bytes    2301 3333 kB     895.000000000         2.7946
10.0.10.14:54442           <-> 203.0.113.120:443              421 607 kB          9 5906 bytes     430 613 kB      240.009733000         0.5494

$ python3 scripts/profile_flows.py office.pcap flows --top 4
start    proto                client -> server                 pkts  bytes_c2s  bytes_s2c  dur_s
02:14:07 tcp        10.0.10.23:51544 -> 198.51.100.77:443      3251    4500000      38000    3.9
02:05:00 tcp        10.0.10.23:53314 -> 10.0.100.20:445        2301       9000    3200000    2.8
01:54:05 tcp        10.0.10.14:54442 -> 203.0.113.120:443       430       5420     584558    0.5
02:03:26 tcp        10.0.10.14:65006 -> 203.0.113.80:443        300       5317     401865    0.4

$ python3 scripts/profile_flows.py office.pcap hosts
host         flows  bytes_out   bytes_in  out/in dsts  no-DNS external
10.0.10.11      11      23072    2368311    0.01    4  -
10.0.10.12      11      19965    2671176    0.01    4  -
10.0.10.13      41      26504    1873715    0.01    4  -
10.0.10.14      50      19840    1614700    0.01    4  -
10.0.10.23      14    4531108    5942960    0.76    5  198.51.100.77:443

$ python3 scripts/profile_flows.py office.pcap tuple 10.0.10.23 51544 198.51.100.77 443 tcp
02:14:07 10.0.10.23:51544 -> 198.51.100.77:443 flags=S payload=0
02:14:07 198.51.100.77:443 -> 10.0.10.23:51544 flags=SA payload=0
02:14:07 10.0.10.23:51544 -> 198.51.100.77:443 flags=A payload=0
02:14:07 10.0.10.23:51544 -> 198.51.100.77:443 flags=A payload=1400
02:14:07 10.0.10.23:51544 -> 198.51.100.77:443 flags=A payload=1400
02:14:07 10.0.10.23:51544 -> 198.51.100.77:443 flags=A payload=1400
... 3251 packets, 4538000 payload bytes in this 5-tuple

$ python3 scripts/profile_flows.py office.pcap detect
[rule]  payload signature '/sync/check-in' (cleartext HTTP)
        HIT 10.0.10.13 -> 203.0.113.99:80 x28
[window] distinct destination ports per source in any 10 s sliding window (threshold 20)
        ok    10.0.10.11   max   1 ports in window starting 01:57:27
        ok    10.0.10.12   max   1 ports in window starting 01:54:18
        ok    10.0.10.13   max   2 ports in window starting 01:50:06
        ALERT 10.0.10.14   max  40 ports in window starting 02:10:00
        ok    10.0.10.23   max   1 ports in window starting 01:56:14
[stats] periodicity: >= 10 connections to one destination with low interval jitter
        ALERT 10.0.10.13 -> 203.0.113.99:80 n=28 mean=60.0s sd=0.89s cv=0.015
[stats] upload volume: host bytes_out vs peer median (alert at >= 10x)
        ok    10.0.10.11   bytes_out=    23072 (  1.0x median 23072)
        ok    10.0.10.12   bytes_out=    19965 (  0.9x median 23072)
        ok    10.0.10.13   bytes_out=    26504 (  1.1x median 23072)
        ok    10.0.10.14   bytes_out=    19840 (  0.9x median 23072)
        ALERT 10.0.10.23   bytes_out=  4531108 (196.4x median 23072)

$ python3 scripts/profile_flows.py office.pcap detect --window 10 --ports 50 | sed -n 6p
        ok    10.0.10.14   max  40 ports in window starting 02:10:00
$ python3 scripts/profile_flows.py office.pcap detect --window 2 --ports 20 | sed -n 6p
        ok    10.0.10.14   max  11 ports in window starting 02:10:00
```

## 11. Troubleshooting Scenarios

| # | Fault (introduce it yourself) | Symptom | Diagnosis | Fix / lesson |
|---|---|---|---|---|
| 1 | Filter on two IP addresses only: `-Y 'ip.addr==10.0.10.23 && ip.addr==203.0.113.80'` when asked for "the upload flow" | Several sessions appear; totals mix different conversations | `-z conv,tcp` shows several source ports for the same pair | Always isolate with all five elements; the source port separates sessions |
| 2 | Window too short or threshold too high (`--window 2` or `--ports 50`) | The sweep from MKT-PC04 no longer alerts | Compare `max N ports` with the threshold | Size windows from the behaviour you want to catch (40 ports in 8 s); document the choice; expect slower attackers to stay under any fixed window |
| 3 | Treat documentation addresses as private: replace `INTERNAL` checks with `ipaddress.ip_address(dst).is_private` in `profile_flows.py` | The no-DNS column is empty | Python's `ipaddress` treats RFC 5737 ranges as private, so the "external" test fails | Define *your* internal ranges explicitly; never rely on library defaults for "inside" |
| 4 | Generate with another seed (`--seed 8`) and reuse the answers | Ports and some byte counts differ | Re-run `flows` and `hosts` | Evidence comes from the data in front of you, not from a previous case |

## 12. Final Solution

- **Investigate first:** FIN-PC07 (`10.0.10.23`). Evidence: out/in ratio 0.76 vs 0.01 for peers; 196× the peer median
  upload; 4.5 MB to `198.51.100.77:443` with no DNS resolution, at 02:14 UTC, nine minutes after a 3.2 MB SMB read
  from the file server. 5-tuple: `10.0.10.23:51544 → 198.51.100.77:443/TCP`.
- **ENG-PC03** beacons every 60 s (± 1 s) to `updates.example.net` with a cleartext URI: caught by the rule *and* by
  periodicity.
- **MKT-PC04** swept 40 TCP ports on the file server in 8 s: caught only by the sliding window.
- **Detection coverage:** the rule caught only the beacon (the only cleartext payload); statistics and behaviour
  caught all three. If the beacon used HTTPS, only periodicity would remain.
- **Visibility gaps:** encrypted payloads; no process or user identity; an edge sensor behind PAT would have seen
  only the public address and missed the internal SMB staging.

## 13. Lessons Learned

- The 5-tuple is the join key for flows; two IPs are not enough when hosts open many sessions.
- Traffic profiles turn "a big transfer" into evidence: compare with the host's own history and its peers, and look
  at direction, destination reputation, DNS and time of day.
- Rules are precise but need visible, known content; statistics work on metadata but need baselines and tuning.
- Every sliding-window rule is a trade-off between speed, noise and what a patient attacker can hide under.
- Write down what you could *not* see — it is part of the finding and drives the next telemetry investment.

## 14. Cleanup and Reset

1. `rm -rf ~/lab0105` (the capture is 20 MB; it can be regenerated identically with `--seed 7`).
2. Optionally remove the virtual environment: `rm -rf ~/venv`.
3. Revert any edit you made to `profile_flows.py` for fault 3 (`git checkout -- scripts/profile_flows.py`).
