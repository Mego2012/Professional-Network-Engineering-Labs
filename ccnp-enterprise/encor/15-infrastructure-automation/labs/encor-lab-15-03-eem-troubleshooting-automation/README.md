# Lab 15-03 — EEM for Troubleshooting Automation: Track, Counters, Correlation and a Fault Ticket

| Item | Value |
|---|---|
| Lab ID | `encor-lab-15-03-eem-troubleshooting-automation` |
| Track / Module | CCNP ENCOR — [15 Infrastructure Automation](../../README.md) |
| Level | 3 Advanced |
| Difficulty | Advanced |
| Estimated time | 150 minutes |
| Platforms | CML, EVE-NG, GNS3 |
| Requirements | Catalyst 8000V 17.9+ (R1) and 2× IOSv 15.9 (ISPs) — CML reference images or own licences, IOL/IOL-XE on CML-Free; optional Ubuntu syslog server — see section 3 |
| Exam mapping | ENCOR 350-401 v1.2 — 6.6 Construct an EEM applet (troubleshooting and data collection); 4.4 IP SLA as trigger source |
| Validation status | Static review — configurations checked by `tools/lint_configs.py`; applets not executed on an emulator |

## 1. Objective

- Configure IP SLA ICMP probes and tracked objects for dual-WAN failover, and use them as EEM event sources.
- Build troubleshooting applets with `event track`, `event interface` (counter deltas), `event syslog` and a
  correlated `trigger` over two tagged events.
- Use advanced applet features: `event manager environment` variables, built-in variables (`$_event_pub_sec`,
  `$_interface_delta_value`, `$_syslog_msg`, `$_cli_result`), `set`, `foreach`, `regexp`, `if`/`else`,
  `ratelimit`, `maxrun`, and timestamped evidence files.
- Troubleshoot broken applets methodically with `show event manager policy registered`,
  `show event manager history events`, `show event manager statistics policy` and `debug event manager action cli`.

## 2. Scenario

A branch router has two Internet links. When WAN1 fails, the NOC wants evidence captured at the moment of failure,
an automatic statement of whether the provider's next hop is really unreachable, an alarm if both links die, and a
warning when the WAN1 interface starts taking errors. The router you inherit already has applets "for that" — but
none of them work. You will build the reference design, then fix the inherited router.

## 3. Required Devices

| Device | Role | Image | Qty | Free option |
|---|---|---|---|---|
| R1 | Branch router, IP SLA, tracking, EEM | Catalyst 8000V 17.9+ | 1 | CML reference image or own licence; IOL-XE on CML-Free (Ethernet0/x names, `unix:` instead of `bootflash:`) |
| ISP1, ISP2 | Providers | IOSv 15.9 | 2 | CML reference image or own licence; IOL on CML-Free |
| SW-MGMT | Management segment | Unmanaged switch / bridge | 1 | Built in |
| SYSLOG | Optional syslog/NTP 10.0.99.50 | Ubuntu + rsyslog | 1 | Yes |

## 4. Topology

```mermaid
flowchart LR
    SY["SYSLOG 10.0.99.50"] --- SW["SW-MGMT 10.0.99.0/24"]
    SW -- "Gi1 10.0.99.11" --- R1["R1 Cat8000V<br/>Lo0 10.0.0.1<br/>SLA 10/20, track 10/20, EEM"]
    R1 -- "Gi2 203.0.113.2/30 — Gi0/0 203.0.113.1" --- I1["ISP1<br/>Lo0 192.0.2.1"]
    R1 -- "Gi3 198.51.100.2/30 — Gi0/0 198.51.100.1" --- I2["ISP2<br/>Lo0 192.0.2.2"]
```

```mermaid
flowchart TD
    S10["ip sla 10 → 203.0.113.1"] --> T10["track 10"]
    S20["ip sla 20 → 198.51.100.1"] --> T20["track 20"]
    T10 -- "down" --> A1["WAN1-DOWN<br/>evidence + ping verdict"]
    T10 -- "up" --> A2["WAN1-UP"]
    T10 -- "tag T10" --> C{"correlate T10 and T20<br/>within 300 s"}
    T20 -- "tag T20" --> C --> A3["WAN-TOTAL-OUTAGE"]
    IF["Gi2 input_errors +50 / 60 s"] --> A4["GI2-INPUT-ERRORS"]
    SL["%SYS-5-CONFIG_I"] --> A5["CONFIG-CHANGE-AUDIT"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| R1 | GigabitEthernet1 | 10.0.99.11/24 | Management |
| R1 | GigabitEthernet2 | 203.0.113.2/30 | WAN1 to ISP1 |
| R1 | GigabitEthernet3 | 198.51.100.2/30 | WAN2 to ISP2 |
| R1 | Loopback0 | 10.0.0.1/32 | Router ID / LAN stand-in |
| ISP1 | GigabitEthernet0/0 | 203.0.113.1/30 | To R1 |
| ISP1 | Loopback0 | 192.0.2.1/32 | Simulated Internet |
| ISP2 | GigabitEthernet0/0 | 198.51.100.1/30 | To R1 |
| ISP2 | Loopback0 | 192.0.2.2/32 | Simulated Internet |
| SYSLOG | eth0 | 10.0.99.50/24 | Syslog, NTP |

## 6. VLAN Table

Not applicable — routed WAN links and a flat management segment; no VLANs.

## 7. Configuration Files

| Device | Initial | Final |
|---|---|---|
| R1 | [configs/initial/R1.cfg](configs/initial/R1.cfg) (inherited, faulty — used in Task 7) | [configs/final/R1.cfg](configs/final/R1.cfg) |
| ISP1 | [configs/initial/ISP1.cfg](configs/initial/ISP1.cfg) | [configs/final/ISP1.cfg](configs/final/ISP1.cfg) |
| ISP2 | [configs/initial/ISP2.cfg](configs/initial/ISP2.cfg) | [configs/final/ISP2.cfg](configs/final/ISP2.cfg) |

Build Tasks 1–6 on R1 starting from the final file **without** its `ip sla`, `track`, `ip route`, `archive` and
`event manager` sections (interfaces and management only).

## 8. Implementation Steps

**Task 1 — IP SLA, tracking and failover.**

```text
R1(config)# ip sla 10
R1(config-ip-sla)# icmp-echo 203.0.113.1 source-interface GigabitEthernet2
R1(config-ip-sla-echo)# frequency 10
R1(config)# ip sla schedule 10 life forever start-time now
R1(config)# ip sla 20
R1(config-ip-sla)# icmp-echo 198.51.100.1 source-interface GigabitEthernet3
R1(config-ip-sla-echo)# frequency 10
R1(config)# ip sla schedule 20 life forever start-time now
R1(config)# track 10 ip sla 10 reachability
R1(config-track)# delay down 5 up 10
R1(config)# track 20 ip sla 20 reachability
R1(config-track)# delay down 5 up 10
R1(config)# ip route 0.0.0.0 0.0.0.0 203.0.113.1 track 10
R1(config)# ip route 0.0.0.0 0.0.0.0 198.51.100.1 10 track 20
R1(config)# archive
R1(config-archive)# log config
R1(config-archive-log-cfg)# logging enable
R1(config-archive-log-cfg)# notify syslog contenttype plaintext
R1(config-archive-log-cfg)# hidekeys
R1(config)# file prompt quiet
R1# mkdir bootflash:eem
```

Verify `show ip sla statistics 10` (`Latest operation return code: OK`), `show track brief` (both Up) and
`show ip route 0.0.0.0` (via 203.0.113.1).

**Task 2 — Environment variables and the WAN1 evidence applet.**

```text
R1(config)# event manager environment _wan1_peer 203.0.113.1
R1(config)# event manager environment _evidence_dir bootflash:eem
R1(config)# event manager session cli username "netadmin"
R1(config)# event manager applet WAN1-DOWN
R1(config-applet)# description Collect WAN1 evidence and classify the failure
R1(config-applet)# event track 10 state down
R1(config-applet)# ratelimit 60
R1(config-applet)# maxrun 90
R1(config-applet)# action 010 set file "$_evidence_dir/wan1-$_event_pub_sec.txt"
R1(config-applet)# action 020 cli command "enable"
R1(config-applet)# action 030 foreach cmd "show track 10|show ip sla statistics 10|show ip route 0.0.0.0|show interfaces GigabitEthernet2" "|"
R1(config-applet)# action 040  cli command "$cmd | append $file"
R1(config-applet)# action 050 end
R1(config-applet)# action 060 cli command "ping $_wan1_peer source GigabitEthernet2 repeat 5 timeout 1"
R1(config-applet)# action 070 regexp "Success rate is ([0-9]+) percent" "$_cli_result" match rate
R1(config-applet)# action 080 if $rate eq "0"
R1(config-applet)# action 090  syslog priority errors msg "WAN1 DOWN: $_wan1_peer unreachable (0 percent), evidence $file"
R1(config-applet)# action 100 else
R1(config-applet)# action 110  syslog priority warnings msg "WAN1 track down but ping $rate percent - check the SLA, evidence $file"
R1(config-applet)# action 120 end
```

Explain: why the labels are zero-padded (`010`…`120`), why `maxrun 90` (default 20 s), what `ratelimit 60`
prevents during a flapping link, and why the file name uses `$_event_pub_sec`.
Add `WAN1-UP` from the final configuration as well.

**Task 3 — Correlated double failure.**

```text
R1(config)# event manager applet WAN-TOTAL-OUTAGE
R1(config-applet)# description Both WAN links down within 5 minutes
R1(config-applet)# event tag T10 track 10 state down
R1(config-applet)# event tag T20 track 20 state down
R1(config-applet)# trigger occurs 1 period 300
R1(config-applet-trigger)# correlate event T10 and event T20
R1(config-applet-trigger)# exit
R1(config-applet)# action 010 syslog priority critical msg "BOTH WAN LINKS DOWN - branch isolated"
R1(config-applet)# action 020 cli command "enable"
R1(config-applet)# action 030 cli command "show ip route | append $_evidence_dir/total-outage-$_event_pub_sec.txt"
R1(config-applet)# action 040 cli command "show track brief | append $_evidence_dir/total-outage-$_event_pub_sec.txt"
```

**Task 4 — Interface counter and configuration-audit applets.** Add `GI2-INPUT-ERRORS` (event interface,
`entry-type increment`, `$_interface_delta_value`) and `CONFIG-CHANGE-AUDIT` (syslog `%SYS-5-CONFIG_I`,
`show archive log config all`, `$_syslog_msg`) exactly as in [configs/final/R1.cfg](configs/final/R1.cfg).
Explain why `ratelimit 600` matters for the counter applet.

**Task 5 — Exercise every applet.**

1. WAN1 failure with an unreachable peer: on ISP1 `interface GigabitEthernet0/0` → `shutdown`. Wait ~15 s
   (SLA frequency 10 s + `delay down 5`). Expect `WAN1 DOWN ... (0 percent)`, a new `bootflash:eem/wan1-<sec>.txt`,
   and the default route via 198.51.100.1. Restore with `no shutdown`; expect `WAN1 restored`.
2. "Gray" failure: on ISP1 keep the interface up but add `ip access-list extended BLOCK-ICMP` /
   `deny icmp host 203.0.113.2 host 203.0.113.1 echo` / `permit ip any any` applied inbound on Gi0/0. The SLA and the
   applet's ping both fail → 0 percent. Then remove the ACL and instead change R1's SLA target to a wrong address
   (`icmp-echo 203.0.113.3`) — track goes down, but the applet's ping to `$_wan1_peer` succeeds and it reports
   `check the SLA`. Restore the SLA.
3. Double failure: shut ISP1 Gi0/0, then within 5 minutes ISP2 Gi0/0; expect the critical message once.
4. Configuration audit: make any configuration change and exit; expect the audit message and
   `bootflash:eem/config-audit.txt`.
5. Interface errors cannot be generated reliably in an emulator; instead lower the threshold to `entry-val 0
   entry-op gt` temporarily, confirm with `show event manager history events` that the applet is polled and fires,
   then restore 50.

**Task 6 — Read the evidence.** `dir bootflash:eem`, `more bootflash:eem/wan1-<sec>.txt`. Show that the file was
written at failure time (track state Down, SLA return code `Timeout`, default route via ISP2).

**Task 7 — Ticket: fix the inherited router.** Load [configs/initial/R1.cfg](configs/initial/R1.cfg) on a fresh R1
(and do **not** create `bootflash:eem`). Ticket text: *"WAN1 evidence files are never created, the WAN1 alarm shows
an empty address, the total-outage alarm never fires."* Without looking at the final configuration, find and fix all
five causes using:

```text
R1# show event manager policy registered
R1# show event manager history events
R1# show event manager statistics policy
R1# show event manager environment
R1# debug event manager action cli
R1# dir bootflash:eem
```

## 9. Verification

| Command (R1) | Expected after Tasks 1–6 or the fixed ticket |
|---|---|
| `show ip sla statistics 10` / `20` | Return code OK while links are up; `Timeout` during the failure |
| `show track brief` | Track 10 and 20 Up; 10 Down during the WAN1 test |
| `show ip route 0.0.0.0` | Via 203.0.113.1; via 198.51.100.1 (AD 10) while track 10 is down |
| `show event manager environment` | `_wan1_peer 203.0.113.1`, `_evidence_dir bootflash:eem` |
| `show event manager policy registered` | Five applets; WAN1-DOWN with `maxrun 90.000`, actions listed 010 … 120 in order |
| `show event manager history events` | Runs of WAN1-DOWN, WAN1-UP, WAN-TOTAL-OUTAGE, CONFIG-CHANGE-AUDIT |
| `show event manager statistics policy` | No aborts for WAN1-DOWN |
| `dir bootflash:eem` | `wan1-<sec>.txt`, `wan1-recovery.txt`, `total-outage-<sec>.txt`, `config-audit.txt` |
| `show logging \| include HA_EM` | Classification messages (0 percent vs check the SLA) |

## 10. Expected Output

Representative output; times and seconds values differ.

```text
*Dec 23 11:20:04.551: %TRACK-6-STATE: 10 ip sla 10 reachability Up -> Down
*Dec 23 11:20:10.902: %HA_EM-3-LOG: WAN1-DOWN: WAN1 DOWN: 203.0.113.1 unreachable (0 percent), evidence bootflash:eem/wan1-1798024804.txt

*Dec 23 11:31:44.017: %TRACK-6-STATE: 10 ip sla 10 reachability Up -> Down
*Dec 23 11:31:49.660: %HA_EM-4-LOG: WAN1-DOWN: WAN1 track down but ping 100 percent - check the SLA, evidence bootflash:eem/wan1-1798025504.txt

*Dec 23 11:40:12.330: %HA_EM-2-LOG: WAN-TOTAL-OUTAGE: BOTH WAN LINKS DOWN - branch isolated

R1# show event manager statistics policy
                                         Average   Maximum
No.  Class     Triggered   Suppressed  Run Time  Run Time  Name
-------------------------------------------------------------------------------
1    applet    3           0           4.210     6.002     WAN1-DOWN
...
```

<details><summary>Task 7 answer (the five faults)</summary>

1. **Labels sorted as strings** — `1.0, 10.0, 11.0, 12.0, 2.0, …`: `else`/`end` of the `if` block are evaluated
   before `enable` and before the `if`, so the applet breaks. `show event manager policy registered` lists the actions
   in that order. Fix: zero-padded labels (010 … 120).
2. **maxrun** — default 20 s, but `ping ... repeat 20` to a dead peer takes ~40 s (2 s timeout each): the run is
   aborted (`show event manager statistics policy`, debug shows the abort). Fix: `repeat 5 timeout 1` and `maxrun 90`.
3. **Missing environment variable** — `_wan1_peer` is not defined, so the message shows an empty address and the
   ping fails. Fix: `event manager environment _wan1_peer 203.0.113.1` (`show event manager environment`).
4. **Wrong tracked object** — WAN-TOTAL-OUTAGE tags `track 30`, which does not exist. Fix: `track 20`.
5. **Missing directory** — `bootflash:eem` does not exist, so every `| append` fails (debug shows the error,
   `dir bootflash:eem` shows `No such file or directory`). Fix: `mkdir bootflash:eem`.

</details>

## 11. Troubleshooting Scenarios

**Fault A — The applet fires on every SLA flap and fills bootflash.**
*Break it:* remove `ratelimit 60` and set the track `delay down 0 up 0`; flap ISP1 Gi0/0 several times quickly.
*Symptom:* one evidence file per flap; `dir bootflash:eem` grows fast.
*Diagnose:* `show event manager history events` shows bursts; `show track 10` shows many changes.
*Fix:* restore `delay down 5 up 10` and `ratelimit 60`; add a housekeeping applet or size limit for production.

**Fault B — `$rate` is empty and the `if` takes the wrong branch.**
*Break it:* change the regexp to `"Success rate is ([0-9]+)%"`.
*Symptom:* message `... ping  percent - check the SLA` even when the peer is down.
*Diagnose:* `debug event manager action cli` shows the ping output `Success rate is 0 percent (0/5)`; there is no `%`
sign after the number. Add `action 075 puts "regexp=$_regexp_result"` while testing (0 = no match).
*Fix:* match the real text; consider initialising `set rate "unknown"` before the regexp.

**Fault C — Correlation never fires although both links went down.**
*Break it:* `trigger occurs 1 period 30` and wait 60 s between shutting ISP1 and ISP2.
*Symptom:* WAN1-DOWN runs, nothing critical is logged.
*Diagnose:* the two tagged events must occur within the trigger period; compare timestamps in `show logging`.
*Fix:* choose a period that matches the operational definition of "simultaneous" (here 300 s).

**Fault D — Applet CLI commands rejected after AAA hardening.**
*Break it:* `aaa authorization commands 15 default local` and `no event manager session cli username`.
*Symptom:* history shows runs; debug shows `Command authorization failed` for `show` actions.
*Diagnose:* applet CLI sessions have no user unless one is configured.
*Fix:* `event manager session cli username "netadmin"` (a user authorised for the commands).

## 12. Final Solution

[configs/final/R1.cfg](configs/final/R1.cfg) is the complete solution (IP SLA, tracking, failover routes, archive
logging, environment variables and five applets); ISPs are unchanged
([ISP1](configs/final/ISP1.cfg), [ISP2](configs/final/ISP2.cfg)). Create `bootflash:eem` once per device —
directories are not part of the configuration.

## 13. Lessons Learned

- Let a precise detector (track, interface counter, correlated tags) decide **when**, and let the applet decide
  **what kind** of failure it is (here: ping verdict vs SLA).
- Evidence is only useful if captured at the time of failure, in uniquely named files, without flooding storage.
- Labels are strings; `maxrun` defaults to 20 s; environment variables and directories live outside the applet — all
  four are classic reasons why "the applet does nothing".
- Debug applets like code: registered policy, history, statistics, then `debug event manager action cli`.

## 14. Cleanup and Reset

```text
R1(config)# no event manager applet WAN1-DOWN
R1(config)# no event manager applet WAN1-UP
R1(config)# no event manager applet WAN-TOTAL-OUTAGE
R1(config)# no event manager applet GI2-INPUT-ERRORS
R1(config)# no event manager applet CONFIG-CHANGE-AUDIT
R1(config)# no event manager environment _wan1_peer
R1(config)# no event manager environment _evidence_dir
R1(config)# end
R1# undebug all
R1# delete /force /recursive bootflash:eem
ISP1(config)# interface GigabitEthernet0/0
ISP1(config-if)# no ip access-group BLOCK-ICMP in
ISP1(config-if)# no shutdown
ISP1(config)# no ip access-list extended BLOCK-ICMP
ISP2(config)# interface GigabitEthernet0/0
ISP2(config-if)# no shutdown
```

Or delete the emulator project and rebuild from `configs/initial/` (R1 initial is the faulty ticket state).
