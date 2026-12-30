# Answer Key — Lab 02-12

`config/handover.json` shows **9 detections, 5 suppressed**. The reference `config/reference.json` shows **20
detections, 1 suppressed (CHG-2026-1188 approved pentest)**.

## Faults in `config/handover.json`

| # | Setting | Fault | Evidence | Fix |
|---|---|---|---|---|
| 1 | `suppressions` | Permanent CIDR suppression of the whole server VLAN 10.2.100.0/24 ("temporary, 2026-06", no `until`) | `5 suppressed` — the USB, scheduled task, certutil, log-clear and pentest events on servers are hidden; SRV1's proxy events would be too | Remove it. Suppressions must be narrow (one host + one rule), have an owner, a reason and an **expiry** |
| 2 | (missing) | No suppression for the approved pentest | After fixing 1, a "recon scan" from 198.51.100.200 appears on 2026-12-20 (`14 detections, 0 suppressed`) | Add `{"contains": "198.51.100.200", "until": "2026-12-20T17:00:00Z", "reason": "CHG-2026-1188"}` — scoped to the change window |
| 3 | `source_utc_offsets.vpn` | `0` — the VPN exports local time (UTC+3) | The VPN login appears at 09:10Z instead of 06:10Z: impossible travel and MFA fatigue lose their anchor | `3` |
| 4 | `mfa_fatigue.min_denials` | `10` — five denials never trigger | No MFA-fatigue detection even with the right offset | `3` within 300 s |
| 5 | `as_of` | `2026-01-01` — no current indicator is "valid" | No threat-intel IoC hits at all | Current date (2026-12-30) |
| 6 | `beacon.min_count` | `50` — six daily beacons are ignored | No beacon detection | `5` (with jitter ≤ 60 s) |
| 7 | `volume.bytes_threshold` | `40000000000` (40 GB) — a typo for 1 GB | The 4.2 GB upload is not flagged | `1000000000` |

(Faults 1 and 2 are one problem — suppression hygiene — so there are six distinct faults.)

**Success criterion:** the learner's repaired file reproduces the reference output exactly (20 shown, 1 suppressed).

## Kill chain (UTC)

| Date | Stage | Evidence | Topics |
|---|---|---|---|
| 12-14 | Delivery / credential theft | QR spear phish to omar; credentials posted to `sso-corp.example.net` (IoC) | 2.3.b, 2.3.c, 2.5.d, 2.1.a |
| 12-15 | Initial access | 5 MFA pushes denied, then VPN login from 203.0.113.77 (NL) 10 min after omar's office login (SA) | 2.5.g, 2.5.e, 2.3.g |
| 12-16 | Second foothold | Macro PO → fileless PowerShell on CL4 → cookie DB read → SaaS session t-5521 reused from 203.0.113.78 | 2.3.d, 2.5.a, 2.3.e |
| 12-23 | Physical intrusion | "Printer technician" tailgates into the server room; HID USB on SRV1 types commands; rogue device ARP-spoofs the server gateway | 2.3.k, 2.3.n, 2.5.b, 2.3.j, 2.5.c |
| 12-23 | Persistence | `schtasks` daily 02:00 + `certutil` download of u.dll from the C2 domain (living off the land) | 2.3.a, 2.3.h |
| 12-24→29 | Command and control | Daily beacon at 02:00 from SRV1 to `update-check.example.net` | 2.3.a, 2.5.e |
| 12-29 | Exfiltration / anti-forensics | 4.2 GB upload to storage.files.example.net, security log cleared | 2.5.e |

## Attribution and APT decision

APT criteria now met: **advanced** (multi-channel, physical + cyber, MFA fatigue, keystroke-injection device),
**persistent** (scheduled task, daily beacon for six days, rogue device), **targeted** (Falcon project, server room),
**stealthy** (LOLBins, task named like a browser updater, log clearing). Three indicators and four TTPs match the ISAC
profile of GREY HERON — a **state-sponsored**, **external**, **government-funded**, **expert** actor whose motivation is
**espionage / intellectual property**. Confidence: moderate (shared infrastructure and TTPs, no unique malware).
Alternatives: a **competitor** hiring the same tools (motivation IP), or an **insider** helping the visitor (li's badge
let them in — interview needed). Organized crime is unlikely (no ransom, no fraud). Feed hygiene: the expired
198.51.100.23 indicator correctly never matched.
