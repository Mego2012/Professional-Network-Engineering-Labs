# Answer Key — Lab 02-06 Case CORP-2026-1207

Instructors: keep this file away from learners until they submit their timeline.

## Injected collection faults

| # | Fault | How it shows | Correct handling |
|---|---|---|---|
| F1 | `fw-nat.log` written in local time (UTC+3) without a zone | FW events appear three hours after everything else; NAT records do not line up with flows | Confirm the offset from a shared event (the NAT create at 11:09:30 local = the flow at 08:09:30Z), then subtract 3 h (`--fw-utc-offset 3`) |
| F2 | NetFlow sampled 1:10 | Upload flow shows 6,144,000 bytes but NGFW shows 61,440,000 | Scale by the sampling rate as an **estimate** and say so; prefer the unsampled NGFW count |
| F3 | Syslog relay gap 11:39–11:46 local (08:39–08:46Z) | The 08:41Z upload flow has no NAT record: `inside=UNKNOWN` | Attribute with another source: NGFW record (same minute, same destination 203.0.113.150:443, user CORP\kim) — state that attribution is corroborated, not proven by NAT |
| F4 | Proxy bypass | No proxy line for the upload although kim's browsing used the proxy | The upload tool connected DIRECT; flag the egress policy gap (allow 443 only via proxy) |
| F5 | Email delivered just below the quarantine threshold | `action=deliver` with dmarc=fail, score 4.9 | Tuning finding: DMARC fail + newly-registered URL should quarantine |
| F6 | Back-end web log lacks X-Forwarded-For | `web-access.log` shows only 10.20.10.100 | Use `lb-access.log` (`xff=198.51.100.44`); add XFF to the web log format |

## Expected timeline (UTC)

| Time | Source(s) | Event |
|---|---|---|
| 08:02:00 | EMAIL | Phish "Invoice 88231 overdue" to kim, DMARC fail, delivered |
| 08:09:30–36 | PROXY, FW (NAT), FLOW, NGFW, IDS, PCAP | kim opens the link and downloads `Invoice_88231.zip` (48,213 bytes) from 203.0.113.95 — five sources agree |
| 08:25:00 | NGFW, FW (NAT), FLOW | First small TLS session from 10.20.10.24 to 203.0.113.150:443 (likely check-in) |
| 08:30:00–06 | FW (ACL deny) | 198.51.100.44 probes 3389 and 445 on the edge — denied |
| 08:33:00–12 | LB, IDS | Same 198.51.100.44 runs SQL injection against the shop through the load balancer (200, then 500) |
| 08:41:00–44:00 | NGFW, FLOW | ~61 MB upload from kim's PC to 203.0.113.150:443, no proxy record, NAT log gap |

## Model answers

1. **Patient zero:** 10.20.10.24 (user kim). Best evidence for the download: the packet capture (2.4.a) and proxy transaction (2.4.c).
2. **Possible exfiltration:** 08:41–08:44Z, ~61.4 MB to 203.0.113.150. Session data (2.4.b) gives timing; statistical comparison (2.4.d) shows it is ~700× kim's normal upload; metadata (2.4.e) — no SNI/category, `app=ssl`, risk high.
3. **Second, unrelated(?) actor:** 198.51.100.44 — denied scans (2.3.a ACL evidence exists only in the deny log) then SQLi via the LB (2.3.h). Whether it is linked to the phishing is **not** supported by the evidence — say so.
4. **Which data type would have alerted first?** Alert data (2.4.f): the IDS policy alert at 08:09:36Z.
