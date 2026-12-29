# Lab 02-06 — Multi-Source Correlation with Collection Faults

| Item | Value |
|---|---|
| Lab ID | `ccnacbr-lab-02-06-multi-source-correlation` |
| Track / Module | Security — CCNA Cybersecurity — [02 Security Monitoring](../../README.md) |
| Level | 2 Intermediate |
| Difficulty | Advanced |
| Estimated time | 240 minutes |
| Platforms | VirtualBox, VMware Workstation, Hyper-V |
| Requirements | Ubuntu 24.04 + Python 3/scapy/tshark/jq (free); optional Elastic Basic or Wazuh — see lab.yaml |
| Exam mapping | CCNA Cybersecurity 200-201 v1.2 — 2.2.a–g, 2.3.a, 2.3.b, 2.3.h, 2.4.a–f |
| Validation status | Static review — `gen_case.py` and `correlate.py` were run here; output in section 10 is real script output on the synthetic case |

## 1. Objective

- Read eight different security data sources and state what each one is authoritative for.
- Normalise time across sources, detect a time-zone error and fix it using a shared event.
- Re-attribute post-NAT flows to inside hosts with NAT translation logs, and use a second source when the NAT log has a gap.
- Recognise sampling in flow data and estimate true volumes; recognise proxy bypass and a load balancer hiding the client.
- Produce a UTC timeline and findings that state which evidence supports each conclusion (and what is **not** supported).

**Success criteria (measurable):** timeline with ≥ 14 correctly ordered UTC events; all six planted faults identified with a
compensating source; upload volume reported as ≈ 61 MB with the source named; attacker 198.51.100.44 linked to both the ACL
denies and the SQL injection; no claim that the two activities are related without evidence.

## 2. Scenario

At 09:30 UTC on 7 December 2026 the NGFW raised a "high-risk SSL upload" report for 10.20.10.24. The SOC lead gives you
the morning's exports from every tool (`case CORP-2026-1207`) and asks: what happened, to whom, from where, how much left
the network — and which of our tools let us down?

## 3. Required Devices

| Device | Role | Suggested image | Free option | Qty |
|---|---|---|---|---|
| ANALYST | Runs the generator and the correlation script; tshark and jq for spot checks | Ubuntu 24.04 Desktop | Yes | 1 |
| SIEM | Optional: ingest the files with Filebeat/Wazuh agent and repeat the questions as SIEM queries | Elastic 8.x Basic or Wazuh 4.x | Yes | 1 |

## 4. Topology

The evidence comes from this (simulated) production network; you only need the SOC segment to do the lab.

```mermaid
flowchart LR
    MAIL["Email gateway"] --> SIEMN
    U["kim 10.20.10.24<br/>lee 10.20.10.31"] -- "proxy (explicit)" --> PX["Proxy"]
    U -- "direct 443 (bypass!)" --> FW1
    PX --> FW1["FW1 stateful + PAT<br/>outside 203.0.113.1<br/>syslog in local time"]
    FW1 -- "NetFlow 1:10" --> SIEMN
    FW1 --- NET(("Internet<br/>203.0.113.95 / .150<br/>198.51.100.44"))
    FW1 -- "static PAT :443" --> LB["LB1 10.20.10.100"] --> WEB["web1/web2 :8080"]
    NGFW["NGFW / AVC"] -.-> SIEMN
    IDS["IDS sensor + pcap"] -.-> SIEMN
    SIEMN[("SOC: ANALYST 10.20.99.60<br/>SIEM 10.20.99.70")]
```

## 5. IP Addressing Table

| Host | Address | Role in the case |
|---|---|---|
| kim's PC | 10.20.10.24 | Phished user |
| lee's PC | 10.20.10.31 | Normal user (control) |
| FW1 outside | 203.0.113.1 | PAT address for all users; static PAT to LB1 |
| LB1 | 10.20.10.100 | Load balancer VIP |
| northwind-invoices.example | 203.0.113.95 | Malicious download site |
| Unknown TLS host | 203.0.113.150 | Upload destination |
| Scanner/attacker | 198.51.100.44 | ACL denies and SQL injection |
| ANALYST / SIEM | 10.20.99.60 / 10.20.99.70 | SOC |

## 6. VLAN Table

Not applicable — the lab is an offline analysis on one SOC segment.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [scripts/gen_case.py](scripts/gen_case.py) | Generates the nine evidence files (see its docstring for formats) |
| [scripts/correlate.py](scripts/correlate.py) | Builds the UTC timeline; `--fw-utc-offset` and `--scale-sampled` fix two faults once you have proven them |
| [answer-key/ANSWER-KEY.md](answer-key/ANSWER-KEY.md) | Instructor answer key (faults, timeline, model answers) |

## 8. Implementation Steps

**Task 1 — Generate and inventory.** `python3 scripts/gen_case.py case && ls -l case/`. For each file write one line:
technology, data type (full packet, session, transaction, statistical, metadata, alert), time zone, identity fields
(IP? user? both?), and blind spot. Use `head`, `jq . case/eve-alerts.json`, `tcpdump -nn -A -r case/inside.pcap`.

**Task 2 — First pass.** `python3 scripts/correlate.py case`. Something is wrong: FW1 events sit three hours after the
rest. Prove the offset with one event seen by two sources (the NAT create for 10.20.10.24:51022 and the edge flow from
port 20511). Rerun with `--fw-utc-offset 3`. **Never adjust a time without writing down the evidence for the offset.**

**Task 3 — Who is behind 203.0.113.1? (2.3.b).** For every edge flow the script looks up the PAT port in the NAT log.
One flow comes back `inside=UNKNOWN`. Find why (`grep '#' case/fw-nat.log`) and which other source attributes it
(NGFW: same minute, destination and port, plus a user name). Write how confident you are and why.

**Task 4 — How much left? (2.2.b, 2.4.b, 2.4.d).** Compare the upload's bytes in `edge-flows.csv` and `ngfw-events.csv`.
Read the `sampling` column, rerun with `--scale-sampled`, and explain why the scaled figure is an estimate. Compute how
many times larger it is than kim's earlier sessions (statistical data).

**Task 5 — What did the user do? (2.2.a, 2.2.c, 2.2.f, 2.2.g, 2.4.a, 2.4.c, 2.4.e).** Follow the email → proxy →
NGFW → IDS → pcap chain for the ZIP download. In the pcap confirm the `PK\x03\x04` ZIP magic bytes in the response
(full packet capture is the only source that shows content). Note why the upload has **no** proxy record.

**Task 6 — The outside actor (2.2.d, 2.3.a, 2.3.h).** Find 198.51.100.44 in the firewall denies and in the LB log.
Why does `web-access.log` not show it? Which field restores it? What would you have **without** the deny log, given the
ACL dropped the packets before any inside sensor?

**Task 7 — Alerts vs evidence (2.4.f).** Which events were alerts and which were records? Which alert should have fired
for the upload and did not? Propose one detection (e.g. NGFW/flow rule: > 20 MB to an uncategorised destination in < 5 min).

**Task 8 — Report.** One page: summary, UTC timeline table, attribution with confidence, data-source gaps and fixes.
Check it against the success criteria in section 1. Optional: load the files into the SIEM and reproduce Tasks 3–4 as queries.

## 9. Verification

| Check | Pass condition |
|---|---|
| Time normalisation | Offset proven with a shared event; all events in UTC |
| NAT attribution | All four edge flows mapped; the gap flow attributed via NGFW and labelled "corroborated" |
| Volume | ≈ 61.4 MB reported, sampled vs unsampled source named |
| Faults | F1–F6 of the answer key found, each with a compensating data source and a fix |
| Outside actor | 198.51.100.44 linked to denies (FW) and SQLi (LB XFF + IDS) |

## 10. Expected Output

`correlate.py case --fw-utc-offset 3 --scale-sampled` as run here (long lines shortened):

```text
08:02:00Z EMAIL ap@northwind-invoices.example -> kim@corp.example.com 'Invoice 88231 overdue' dmarc=fail action=deliver
08:09:30Z PROXY 10.20.10.24 user=kim TCP_MISS/200 GET http://northwind-invoices.example/inv/88231 bytes=5120 cat=newly-registered
08:09:30Z FW    %NAT-6-XLATE_CREATE: tcp 10.20.10.24:51022 -> 203.0.113.1:20511 dst 203.0.113.95:80
08:09:30Z FLOW  203.0.113.1:20511 -> 203.0.113.95:80 pkts=40 bytes=53330 (scaled x10) inside=10.20.10.24:51022
08:09:36Z PROXY 10.20.10.24 user=kim TCP_MISS/200 GET http://northwind-invoices.example/inv/88231/Invoice_88231.zip bytes=48213 ...
08:09:36Z NGFW  10.20.10.24 CORP\kim -> 203.0.113.95:80 app=web-browsing file=Invoice_88231.zip verdict=unknown out=610 in=48213
08:09:36Z IDS   203.0.113.95 -> 10.20.10.24:51022 sid=9000101 'LAB POLICY ZIP download from newly registered domain'
08:25:00Z NGFW  10.20.10.24 CORP\kim -> 203.0.113.150:443 app=ssl file=- verdict=- out=2100 in=5400
08:30:00Z FW    %FW-4-DENY: tcp 198.51.100.44:40112 -> 203.0.113.1:3389 acl=ACL-OUTSIDE-IN
08:33:00Z LB    peer=203.0.113.1:39001 xff=198.51.100.44 -> be_shop/web2 200 GET /search?q=%27%20UNION%20SELECT...
08:33:00Z IDS   10.20.10.100 -> 10.20.10.112:8080 sid=9000202 'LAB WEB SQL injection UNION SELECT in URI'
08:41:00Z NGFW  10.20.10.24 CORP\kim -> 203.0.113.150:443 app=ssl file=- verdict=- out=61440000 in=90200
08:41:00Z FLOW  203.0.113.1:20877 -> 203.0.113.150:443 pkts=42500 bytes=61440000 (scaled x10) inside=UNKNOWN (no NAT record)
08:47:00Z FLOW  203.0.113.1:21001 -> 192.0.2.10:443 pkts=600 bytes=820000 (scaled x10) inside=10.20.10.31:52200
   NOTE FW: # --- syslog relay restarted: no messages received between 11:39 and 11:46 local ---
```

Without `--fw-utc-offset 3` the FW lines appear at 11:09:30Z–11:47:00Z, after every other event.

## 11. Troubleshooting Scenarios

The faults are planted in the data (the "injected faults" of this lab). Diagnose each before reading the answer key.

| # | Symptom you will meet | Diagnostic step | Root cause (confirm in the answer key) |
|---|---|---|---|
| F1 | FW events 3 h out of line | Match one NAT create to one flow | Device logs local time without zone |
| F2 | Flow bytes 10× smaller than NGFW | Read `sampling` column | 1:10 sampled NetFlow |
| F3 | `inside=UNKNOWN` | `grep '#' fw-nat.log` | Syslog relay gap during the upload |
| F4 | Upload absent from proxy | Compare NGFW and proxy for 08:41Z | Direct egress allowed (proxy bypass) |
| F5 | Phish delivered despite DMARC fail | Read `reason=` | Threshold 5.0, score 4.9 |
| F6 | Web log shows only 10.20.10.100 | Compare with LB log | XFF not logged on the back end |

## 12. Final Solution

See [answer-key/ANSWER-KEY.md](answer-key/ANSWER-KEY.md). In short: kim (10.20.10.24) was phished at 08:02Z, downloaded
`Invoice_88231.zip` at 08:09Z, the host checked in to 203.0.113.150 at 08:25Z and uploaded ≈ 61 MB directly (bypassing the
proxy) at 08:41–08:44Z. Separately, 198.51.100.44 was denied on 3389/445 and then ran SQL injection through the load balancer
at 08:33Z. Fixes: UTC on all devices, unsampled flows (or flow + NGFW) at the edge, buffered syslog relay, force egress
through the proxy, lower the email quarantine threshold for DMARC fail, log X-Forwarded-For.

## 13. Lessons Learned

- Correlation is only as good as time and identity: fix clocks (UTC + NTP) and keep NAT and DHCP logs.
- Two independent sources that agree are worth more than one detailed source.
- Sampled flows are good for *who/when*, poor for *how much*.
- Every collection gap you find in an exercise is a finding for the real environment.

## 14. Cleanup and Reset

1. `rm -rf case/` on ANALYST.
2. If you used the SIEM, delete the index/agent group created for the case (`DELETE case-corp-2026-1207*` in Kibana Dev Tools, or remove the Wazuh agent group), or revert the VM snapshot.
