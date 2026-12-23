# Lab 15-02 — EEM Applets: Syslog, CLI, Timer and Manual Events on IOS XE

| Item | Value |
|---|---|
| Lab ID | `encor-lab-15-02-eem-applets-syslog-cli-timer` |
| Track / Module | CCNP ENCOR — [15 Infrastructure Automation](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Intermediate |
| Estimated time | 90 minutes |
| Platforms | CML, EVE-NG, GNS3 |
| Requirements | 2× Catalyst 8000V 17.9+ (CML reference image or own licence; IOSv 15.9 or IOL-XE on CML-Free also work); optional Ubuntu syslog server — see section 3 |
| Exam mapping | ENCOR 350-401 v1.2 — 6.6 Construct an EEM applet to automate configuration, troubleshooting, or data collection |
| Validation status | Static review — configurations checked by `tools/lint_configs.py`; applets not executed on an emulator |

## 1. Objective

- Explain the parts of an EEM applet: event detector, actions with labels, built-in variables, and the EEM server
  that runs it on the device.
- Construct and trigger one applet per event type: `event syslog`, `event cli` (synchronous), `event timer watchdog`,
  `event timer cron` and `event none`.
- Use applet actions `cli command`, `syslog`, `puts`, `regexp`, `set` (`_exit_status`) and the built-in variables
  `$_cli_result` and `$_cli_msg`.
- Verify applets with `show event manager policy registered`, `show event manager history events`,
  `debug event manager action cli`, bootflash files and syslog.

## 2. Scenario

The branch router R1 has no monitoring server close by. When its link to R2 fails, the evidence is usually gone by
the time an engineer logs in, someone recently reloaded it by mistake, and nobody saves its configuration. You will
solve all three with EEM, which runs on the router itself and needs no external automation platform.

## 3. Required Devices

| Device | Role | Image | Qty | Free option |
|---|---|---|---|---|
| R1 | Router with the EEM applets | Catalyst 8000V 17.9+ | 1 | CML reference image or own licence; IOSv 15.9 / IOL-XE also support every applet here (rename interfaces) |
| R2 | OSPF peer, its interface is shut to trigger events | Catalyst 8000V 17.9+ | 1 | As R1 |
| SW-MGMT | Management segment | Unmanaged switch / bridge | 1 | Built into every emulator |
| SYSLOG | Optional syslog/NTP server 10.0.99.50 | Ubuntu with rsyslog | 1 | Yes |

## 4. Topology

```mermaid
flowchart LR
    SY["SYSLOG<br/>10.0.99.50"] --- SW["SW-MGMT<br/>10.0.99.0/24"]
    SW -- "Gi1 10.0.99.11" --- R1["R1<br/>Lo0 10.0.0.1<br/>EEM applets"]
    SW -- "Gi1 10.0.99.12" --- R2["R2<br/>Lo0 10.0.0.2"]
    R1 -- "Gi2 10.255.12.1/30 — Gi2 10.255.12.2/30<br/>OSPF area 0" --- R2
```

```mermaid
flowchart LR
    E1["syslog pattern<br/>LINEPROTO down"] --> S["EEM server on R1"]
    E2["cli pattern ^reload<br/>sync yes"] --> S
    E3["timer watchdog 300 s"] --> S
    E4["timer cron 30 2 * * *"] --> S
    E5["none<br/>event manager run"] --> S
    S --> A["actions: cli, syslog, puts,<br/>regexp, set _exit_status"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| R1 | GigabitEthernet1 | 10.0.99.11/24 | Management |
| R1 | GigabitEthernet2 | 10.255.12.1/30 | P2P to R2 |
| R1 | Loopback0 | 10.0.0.1/32 | Router ID |
| R1 | Loopback99 | 10.0.0.99/32 | Created by the `event none` applet (Task 6) |
| R2 | GigabitEthernet1 | 10.0.99.12/24 | Management |
| R2 | GigabitEthernet2 | 10.255.12.2/30 | P2P to R1 |
| R2 | Loopback0 | 10.0.0.2/32 | Router ID |
| SYSLOG | eth0 | 10.0.99.50/24 | Syslog and NTP |

## 6. VLAN Table

Not applicable — routed point-to-point and a flat management segment; no VLANs are configured.

## 7. Configuration Files

| Device | Initial | Final |
|---|---|---|
| R1 | [configs/initial/R1.cfg](configs/initial/R1.cfg) | [configs/final/R1.cfg](configs/final/R1.cfg) |
| R2 | [configs/initial/R2.cfg](configs/initial/R2.cfg) | [configs/final/R2.cfg](configs/final/R2.cfg) |

## 8. Implementation Steps

**Task 1 — Build the base.** Load the initial configurations (replace `CHANGE_ME_LAB_ONLY`). Confirm
`show ip ospf neighbor` on R1 shows R2 `FULL`. Because AAA command authorization may later be enabled, tell EEM which
user its CLI actions run as, and stop `copy` from prompting. File paths use `bootflash:` (Catalyst 8000V);
on IOSv or IOL replace it with `flash:` / `unix:` as `dir ?` shows.

```text
R1(config)# event manager session cli username "netadmin"
R1(config)# file prompt quiet
```

**Task 2 — Syslog-triggered data collection.** Create the evidence collector:

```text
R1(config)# event manager applet GI2-DOWN-EVIDENCE
R1(config-applet)# description Save evidence when the P2P link to R2 goes down
R1(config-applet)# event syslog pattern "%LINEPROTO-5-UPDOWN: Line protocol on Interface GigabitEthernet2, changed state to down"
R1(config-applet)# action 1.0 cli command "enable"
R1(config-applet)# action 2.0 cli command "show clock | append bootflash:gi2-down.txt"
R1(config-applet)# action 3.0 cli command "show interfaces GigabitEthernet2 | append bootflash:gi2-down.txt"
R1(config-applet)# action 4.0 cli command "show ip ospf neighbor | append bootflash:gi2-down.txt"
R1(config-applet)# action 5.0 syslog priority warnings msg "EEM GI2-DOWN-EVIDENCE: evidence appended to bootflash:gi2-down.txt"
R1(config-applet)# end
```

Labels are sorted as **strings**, not numbers: `10.0` would run before `2.0`. Keep a fixed format.
Trigger it: on **R2** `interface GigabitEthernet2` → `shutdown`. On R1 the protocol goes down, the syslog message
matches, and the applet runs. Then on R2 `no shutdown`.

**Task 3 — Synchronous CLI applet that blocks a command.**

```text
R1(config)# event manager applet BLOCK-RELOAD
R1(config-applet)# description Refuse reload outside a change window
R1(config-applet)# event cli pattern "^reload" sync yes
R1(config-applet)# action 1.0 puts "reload is blocked by EEM applet BLOCK-RELOAD - follow the change procedure"
R1(config-applet)# action 2.0 syslog priority notifications msg "EEM BLOCK-RELOAD: blocked command '$_cli_msg'"
R1(config-applet)# action 3.0 set _exit_status "0"
R1(config-applet)# end
R1# reload in 60
```

With `sync yes` the command waits for the applet; `_exit_status 0` tells the parser **not** to run it. The pattern is
matched against the fully expanded command, so `rel` is caught as well. Test it with `rel in 60` too.

**Task 4 — Timer watchdog with a regular expression.**

```text
R1(config)# event manager applet OSPF-WATCHDOG
R1(config-applet)# description Every 5 minutes record the OSPF neighbour count
R1(config-applet)# event timer watchdog time 300
R1(config-applet)# action 1.0 cli command "enable"
R1(config-applet)# action 2.0 cli command "show ip ospf neighbor | count FULL"
R1(config-applet)# action 3.0 regexp "Number of lines which match regexp = ([0-9]+)" "$_cli_result" match count
R1(config-applet)# action 4.0 syslog priority informational msg "EEM OSPF-WATCHDOG: FULL neighbours = $count"
R1(config-applet)# end
```

`$_cli_result` holds the output of the previous `cli` action; `regexp` stores the whole match in `match` and the
first group in `count`. To test without waiting five minutes, temporarily set `event timer watchdog time 30`.

**Task 5 — Cron backup.**

```text
R1(config)# event manager applet NIGHTLY-BACKUP
R1(config-applet)# description Copy the running configuration to flash every night at 02:30
R1(config-applet)# event timer cron cron-entry "30 2 * * *"
R1(config-applet)# action 1.0 cli command "enable"
R1(config-applet)# action 2.0 cli command "copy running-config bootflash:nightly-backup.cfg"
R1(config-applet)# action 3.0 syslog priority informational msg "EEM NIGHTLY-BACKUP: running-config saved to bootflash:nightly-backup.cfg"
R1(config-applet)# end
```

To test, change the cron entry to the next minute (check `show clock`; cron uses the router's local time), wait,
then restore `30 2 * * *`.

**Task 6 — Manual applet that changes configuration.**

```text
R1(config)# event manager applet ADD-SERVICE-LOOPBACK
R1(config-applet)# description Run manually: create Loopback99 for a monitoring service
R1(config-applet)# event none
R1(config-applet)# action 1.0 cli command "enable"
R1(config-applet)# action 2.0 cli command "configure terminal"
R1(config-applet)# action 3.0 cli command "interface Loopback99"
R1(config-applet)# action 4.0 cli command "description Monitoring service address (created by EEM)"
R1(config-applet)# action 5.0 cli command "ip address 10.0.0.99 255.255.255.255"
R1(config-applet)# action 6.0 cli command "end"
R1(config-applet)# action 7.0 puts "Loopback99 created"
R1(config-applet)# action 8.0 syslog priority notifications msg "EEM ADD-SERVICE-LOOPBACK: Loopback99 configured"
R1(config-applet)# end
R1# event manager run ADD-SERVICE-LOOPBACK
```

**Task 7 — Watch an applet run.** Enable `debug event manager action cli`, repeat Task 2 (shut/no shut R2 Gi2) and
read how each `cli` action opens a session, sends the command and returns `$_cli_result`. Then
`undebug all`.

## 9. Verification

| Command (on R1) | Proves |
|---|---|
| `show event manager policy registered` | All five applets registered with their event types (syslog, cli, timer watchdog, timer cron, none) |
| `show event manager history events` | Each applet ran after its trigger (time, event type, policy name) |
| `more bootflash:gi2-down.txt` | Task 2 collected `show clock`, `show interfaces`, `show ip ospf neighbor` at failure time |
| `show logging \| include EEM` | Syslog messages from Tasks 2–6 (also on 10.0.99.50 if built) |
| `reload in 60` / `rel in 60` | Message from `puts`; `show reload` reports no reload scheduled |
| `show running-config interface Loopback99` | Task 6 configured the interface |
| `dir bootflash: \| include nightly-backup` | Task 5 wrote the backup |
| `show event manager statistics policy` | Run and abort counters per applet |

## 10. Expected Output

Representative output; times and indexes differ.

```text
R1# show event manager policy registered
No.  Class     Type    Event Type          Trap  Time Registered           Name
1    applet    user    syslog              Off   Wed Dec 23 10:02:11 2026  GI2-DOWN-EVIDENCE
 pattern {%LINEPROTO-5-UPDOWN: Line protocol on Interface GigabitEthernet2, changed state to down}
 maxrun 20.000
 action 1.0 cli command "enable"
 ...
2    applet    user    cli                 Off   Wed Dec 23 10:04:40 2026  BLOCK-RELOAD
 pattern {^reload} sync yes
 ...
3    applet    user    timer watchdog      Off   Wed Dec 23 10:06:02 2026  OSPF-WATCHDOG
 time 300.000
 ...

R1# reload in 60
reload is blocked by EEM applet BLOCK-RELOAD - follow the change procedure
R1#
*Dec 23 10:05:13.402: %HA_EM-5-LOG: BLOCK-RELOAD: EEM BLOCK-RELOAD: blocked command 'reload in 60'

*Dec 23 10:07:55.118: %LINEPROTO-5-UPDOWN: Line protocol on Interface GigabitEthernet2, changed state to down
*Dec 23 10:07:55.902: %HA_EM-4-LOG: GI2-DOWN-EVIDENCE: EEM GI2-DOWN-EVIDENCE: evidence appended to bootflash:gi2-down.txt
*Dec 23 10:11:02.010: %HA_EM-6-LOG: OSPF-WATCHDOG: EEM OSPF-WATCHDOG: FULL neighbours = 1
```

## 11. Troubleshooting Scenarios

**Fault A — The applet never fires.**
*Break it:* change the Task 2 pattern to `"Interface Gi2, changed state to down"`.
*Symptom:* R2 shuts its link, the LINEPROTO message appears, but `show event manager history events` shows nothing.
*Diagnose:* compare the pattern with the exact syslog text (`show logging | include LINEPROTO`); syslog uses the full
interface name.
*Fix:* match the real text (regular expressions are allowed, e.g. `"GigabitEthernet2, changed state to down"`).

**Fault B — The applet runs but the file is empty / commands fail.**
*Break it:* remove `action 1.0 cli command "enable"` from GI2-DOWN-EVIDENCE.
*Symptom:* history shows the run, the syslog action fires, but `bootflash:gi2-down.txt` is missing.
*Diagnose:* `debug event manager action cli` shows the session at the `>` prompt and `% Invalid input` for
`| append`-style redirection that needs privileged EXEC.
*Fix:* start every CLI sequence with `enable`; with AAA command authorization also keep
`event manager session cli username`.

**Fault C — The watchdog logs an empty count.**
*Break it:* change action 3.0 to `regexp "neighbors = ([0-9]+)" "$_cli_result" match count`.
*Symptom:* syslog shows `FULL neighbours = ` with no number (or `$count` literally).
*Diagnose:* run `show ip ospf neighbor | count FULL` by hand and compare the output line with the regex; add
`action 3.5 puts "$_regexp_result"` while testing (`0` = no match).
*Fix:* match the real text `Number of lines which match regexp = N`.

**Fault D — `copy` hangs in the backup applet.**
*Break it:* `no file prompt quiet`, then trigger NIGHTLY-BACKUP.
*Symptom:* the applet is aborted after 20 seconds (`show event manager statistics policy` → abort count), no file.
*Diagnose:* the `copy` command waits for `Destination filename [nightly-backup.cfg]?`; applets cannot answer unless
the action uses `pattern` to handle the prompt.
*Fix:* `file prompt quiet`, or `action 2.0 cli command "copy running-config bootflash:nightly-backup.cfg" pattern "filename"`
followed by `action 2.1 cli command ""` to answer.

## 12. Final Solution

[configs/final/R1.cfg](configs/final/R1.cfg) contains all five applets, `event manager session cli username`,
`file prompt quiet` and Loopback99 (created by Task 6). R2's configuration does not change
([configs/final/R2.cfg](configs/final/R2.cfg)).

## 13. Lessons Learned

- An applet is "event + ordered actions" that runs on the device, even when the network to your tools is down.
- The detector decides what you can react to: syslog text, a CLI command (and whether you can block it), time, or a
  manual run.
- Applet CLI sessions start in user EXEC: `enable` first; AAA may need `event manager session cli username`.
- Default `maxrun` is 20 seconds; interactive prompts and long outputs need `file prompt quiet`, `pattern`, or a
  higher `maxrun`.
- Verify with `show event manager` and debugs, not by assuming the applet ran.

## 14. Cleanup and Reset

```text
R1(config)# no event manager applet GI2-DOWN-EVIDENCE
R1(config)# no event manager applet BLOCK-RELOAD
R1(config)# no event manager applet OSPF-WATCHDOG
R1(config)# no event manager applet NIGHTLY-BACKUP
R1(config)# no event manager applet ADD-SERVICE-LOOPBACK
R1(config)# no interface Loopback99
R1(config)# no event manager session cli username
R1(config)# no file prompt quiet
R1(config)# end
R1# delete /force bootflash:gi2-down.txt
R1# delete /force bootflash:nightly-backup.cfg
R2(config)# interface GigabitEthernet2
R2(config-if)# no shutdown
```

Or delete the emulator project and rebuild from `configs/initial/`.
