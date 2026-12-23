# Lab 09-03 — Management-Plane Troubleshooting Tickets

| Item | Value |
|---|---|
| Lab ID | `enarsi-lab-09-03-management-plane-troubleshooting` |
| Track / Module | CCNP ENARSI — [09 Infrastructure Services and Security](../../README.md) |
| Level | Intermediate (lab.yaml `level`) |
| Difficulty | Advanced |
| Estimated time | 150 minutes |
| Platforms | CML, GNS3, EVE-NG (IOSv 15.9(3)M, Ubuntu Server) |
| Requirements | 2 × IOSv, Ubuntu Server with net-snmp, rsyslog, nfdump, tftpd-hpa, chrony (all free); 3 nodes, fits CML-Free |
| Exam mapping | ENARSI 300-410 v1.1 — 4.1.a, 4.1.b, 4.1.c, 4.2, 4.3, 4.6; ENCOR 350-401 v1.2 — 4.1, 4.2 |
| Validation status | Static review — configurations checked by `tools/lint_configs.py`, not executed on an emulator |

**Scope:** Exam — ENARSI 300-410 v1.1 (4.1–4.3, 4.6)

## 1. Objective

- Close seven management-plane tickets on a faulty network, each with router-side and server-side evidence.
- Troubleshoot console and VTY access (timeouts, logging behaviour, access classes).
- Troubleshoot SSH/SCP authorization and TFTP-based configuration archiving, on both client and server.
- Troubleshoot SNMPv2c (community ACL) and SNMPv3 (group/user security levels).
- Use syslog severities, timestamps, buffered logging and conditional/ACL-limited debugging to find evidence fast.
- Troubleshoot NetFlow export: traditional v5 on R2 and Flexible NetFlow v9 on R1.

## 2. Scenario

The NOC moved its monitoring server to the new management subnet 10.0.99.0/24 last weekend. Since then:

| Ticket | Reported by | Text |
|---|---|---|
| 1 | NOC | "We cannot SSH to R1 from the NMS any more." |
| 2 | Audit | "The R1 console never times out, and nobody can type on it when someone runs a debug." |
| 3 | Backup team | "SCP backups of R1 fail with *Privilege denied*; also the automatic archive stopped." |
| 4 | Monitoring | "No SNMP data from R1 (v2c and v3). R2 polls fine." |
| 5 | Security | "The SIEM receives almost nothing from R1, and the timestamps cannot be correlated." |
| 6 | Capacity team | "No NetFlow from R1 at all; R2's exporter sends packets but they contain no flows." |
| 7 | Backup team | "After we fixed the archive address, TFTP still fails with *Permission denied*." (opens after ticket 3) |

## 3. Required Devices

| Device | Role | Image / software | Qty |
|---|---|---|---|
| R1 | HQ router (FNF v9, SNMPv3, TFTP archive) | IOSv 15.9(3)M (CML-Free: IOL) | 1 |
| R2 | Branch router (NetFlow v5, SNMPv2c) | IOSv 15.9(3)M | 1 |
| NMS | Linux management server | Ubuntu Server 22.04/24.04 (free) | 1 |

NMS packages: `sudo apt install snmp rsyslog nfdump tftpd-hpa chrony openssh-client tcpdump`.

## 4. Topology

```mermaid
flowchart LR
    NMS["NMS<br/>10.0.99.10<br/>snmpwalk, rsyslog UDP 514,<br/>nfcapd UDP 2055, tftpd, chrony"] -- "eth0 — Gi0/1<br/>10.0.99.0/24" --- R1["R1<br/>Lo0 10.0.0.1<br/>FNF v9, SNMPv3"]
    R1 -- "Gi0/0 10.255.12.0/30 Gi0/0<br/>OSPF area 0" --- R2["R2<br/>Lo0 10.1.0.1<br/>Lo10 10.1.10.1/24<br/>NetFlow v5, SNMPv2c"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| R1 | Lo0 | 10.0.0.1/32 | Router ID |
| R1 | Gi0/0 | 10.255.12.1/30 | To R2 (FNF input/output) |
| R1 | Gi0/1 | 10.0.99.1/24 | Management segment; source of syslog, traps, FNF, TFTP, NTP |
| R2 | Lo0 / Lo10 | 10.1.0.1/32 / 10.1.10.1/24 | Export source / simulated LAN |
| R2 | Gi0/0 | 10.255.12.2/30 | `ip flow ingress` |
| NMS | eth0 | 10.0.99.10/24, gateway 10.0.99.1 | All collectors |

| Service | Port on NMS | Software |
|---|---|---|
| SNMP polling (to routers) | UDP 161 | `snmpwalk` / `snmpget` |
| SNMP traps | UDP 162 | `snmptrapd` (optional) |
| Syslog | UDP 514 | rsyslog (`module(load="imudp")`, `input(type="imudp" port="514")`) |
| NetFlow v5/v9 | UDP 2055 | `nfcapd -w /var/cache/nfdump -p 2055` |
| TFTP | UDP 69 | tftpd-hpa, `/srv/tftp` |
| NTP | UDP 123 | chrony (`allow 10.0.0.0/8`, `local stratum 8`) |

## 6. VLAN Table

Not applicable — two routed links, no switches.

## 7. Configuration Files

| Device | Initial (faulty) | Final |
|---|---|---|
| R1 | [configs/initial/R1.cfg](configs/initial/R1.cfg) | [configs/final/R1.cfg](configs/final/R1.cfg) |
| R2 | [configs/initial/R2.cfg](configs/initial/R2.cfg) | [configs/final/R2.cfg](configs/final/R2.cfg) |

The NMS is built with the commands in Task 1. Metadata: [lab.yaml](lab.yaml). Section 11 is the answer key.

## 8. Implementation Steps

**Task 1 — Build the NMS (default package settings on purpose).** Address eth0 (10.0.99.10/24, default via
10.0.99.1). Install the packages listed in section 3, enable UDP reception in rsyslog
(`/etc/rsyslog.d/10-remote.conf` with the two lines in section 5, then `sudo systemctl restart rsyslog`), start the
collector (`sudo mkdir -p /var/cache/nfdump && sudo nfcapd -D -w /var/cache/nfdump -p 2055`), allow NTP clients in
`/etc/chrony/chrony.conf` and `sudo chown tftp:tftp /srv/tftp`. Leave `/etc/default/tftpd-hpa` unchanged for now.
Paste `configs/initial/` on R1 and R2 and confirm OSPF and `ping 10.0.99.10` from both routers.

**Task 2 — Ticket 1 (VTY).**

```text
nms$ ssh netadmin@10.0.99.1              ! refused
R1# show running-config | section line vty
R1# show access-lists MGMT-V4
R1# show logging | include IPACCESS|SSH
```

The deny counter of MGMT-V4 increases with each attempt from 10.0.99.10 — the access class still permits the old
subnet. Correct the ACL and retry.

**Task 3 — Ticket 2 (console).** On the console run `debug ip icmp`, ping R1 from NMS 20 times and try to type.
Then:

```text
R1# show line console 0 | include Timeout|Capabilities
R1# show logging | include Console logging
```

Set an exec timeout, `logging synchronous` on the line, and lower console logging to `critical` so debugs go to the
buffer (`show logging`) or to a VTY with `terminal monitor`. `undebug all`.

**Task 4 — Ticket 3 (SCP and archive).**

```text
nms$ scp -O netadmin@10.0.99.1:system:running-config ./r1.cfg      ! Privilege denied
R1# show privilege                                               ! from an SSH session: level 1
R1# debug ip scp
R1# show running-config | include aaa authorization
R1# write memory
R1# show archive
```

SCP requires that the AAA exec authorization returns privilege 15. Add `aaa authorization exec default local`; log
in again and repeat. Then check `show archive`: the next file points at 10.0.99.100, which does not exist — fix the
`path`.

**Task 5 — Ticket 7 (TFTP server).** `write memory` now produces `%Error opening tftp://10.0.99.10/R1-... (Permission
denied)` or `(File not found)`. On NMS:

```bash
sudo tcpdump -ni eth0 udp port 69
sudo journalctl -u tftpd-hpa --since "10 min ago"
cat /etc/default/tftpd-hpa
```

The default options (`--secure`) do not allow creating new files. Set `TFTP_OPTIONS="--secure --create"`, restart
tftpd-hpa and repeat `write memory` and `copy running-config tftp://10.0.99.10/R1-manual.cfg`.

**Task 6 — Ticket 4 (SNMP v2c and v3).** From NMS (replace the placeholders with your own lab values):

```bash
snmpget -v2c -c CHANGE_ME_LAB_ONLY 10.0.99.1 SNMPv2-MIB::sysName.0
snmpget -v2c -c CHANGE_ME_LAB_ONLY 10.1.0.1 SNMPv2-MIB::sysName.0
snmpwalk -v3 -l authPriv -u nmsuser -a SHA -A CHANGE_ME_LAB_ONLY -x AES -X CHANGE_ME_LAB_ONLY 10.0.99.1 system
```

R2 answers, R1 times out. Limit a debug to the NMS only so the console is not flooded:

```text
R1(config)# access-list 199 permit udp host 10.0.99.10 any eq snmp
R1# debug ip packet 199 detail
R1# show snmp | include Unknown|Illegal|security
R1# show access-lists SNMP-RO
```

Fix the SNMP-RO ACL so 10.0.99.10 is permitted. v2c now works but v3 still fails with
`Unsupported security level` (or `authorizationError`): `show snmp user` lists nmsuser with `Auth Protocol: SHA`
but `Priv Protocol: None`, while `show snmp group` requires `priv`. Recreate the user with a privacy password and
repeat the walk. Remove ACL 199 and `undebug all`.

**Task 7 — Ticket 5 (syslog and timestamps).**

```text
R1# show logging | include Trap|Logging to
R1# show running-config | include service timestamps
nms$ sudo tail -f /var/log/syslog | grep 10.0.99.1
R1(config)# interface Loopback99
R1(config-if)# shutdown
```

A link/line-protocol change is severity 3/5 (`%LINK-5-CHANGED`, `%LINEPROTO-5-UPDOWN`); with `logging trap warnings`
only severities 0–4 reach the server. Set the trap level to `informational` and change the log timestamps from
`uptime` to `datetime msec localtime show-timezone`; confirm R1 is synchronised (`show ntp associations` → `*`).
Generate the event again and compare the line on the server with `show logging` on R1. Delete Loopback99.

**Task 8 — Conditional debugging (method practice).** Restrict debugs to the management interface so they are
safe on a busy router:

```text
R1# debug condition interface GigabitEthernet0/1
R1# debug ip icmp
nms$ ping -c 3 10.0.99.1
R1# show debugging
R1# undebug all
R1# undebug condition all
```

Note which debugs honour the interface condition on your image (packet-level debugs do; some process debugs ignore
it) and why combining a condition or an ACL with a debug is the safe default in production.

**Task 9 — Ticket 6 (NetFlow).** On R1 and R2:

```text
R1# show flow exporter FNF-EXP statistics
R1# show flow monitor FNF-MON cache format table
R1# show running-config flow exporter
R2# show ip flow export
R2# show ip cache flow
R2# show ip flow interface
nms$ sudo tcpdump -ni eth0 udp and not port 514
nms$ nfdump -R /var/cache/nfdump -o long -c 20
```

R1 exports to UDP 9995 while nfcapd listens on 2055 (tcpdump shows the packets, nfdump shows nothing from
10.0.99.1). R2's exporter is configured but `show ip flow interface` lists no interface: v5 needs
`ip flow ingress` (or `egress`) on an interface. Fix both, generate traffic
(`ping 10.1.10.1 source Loopback0 repeat 200` on R1) and wait 60 s for the active timeout.

## 9. Verification

| Command | Device | Expected result / what it proves |
|---|---|---|
| `ssh netadmin@10.0.99.1` then `show privilege` | NMS → R1 | Login succeeds, privilege 15 |
| `show line console 0 \| include Timeout` | R1 | Idle EXEC 00:10:00 |
| `scp -O netadmin@10.0.99.1:system:running-config .` | NMS | File copied |
| `show archive` | R1 | Archive entries on tftp://10.0.99.10/ |
| `snmpget -v2c ... sysName.0` | NMS | `STRING: R1.lab.example.com` (or `R1`) |
| `snmpwalk -v3 -l authPriv ...` | NMS | System group returned |
| `show snmp user` | R1 | nmsuser, Auth SHA, Priv AES128, group NMS-GRP |
| `show logging \| include Trap logging` | R1 | `level informational, ... messages lines logged` increasing |
| `tail /var/log/syslog` | NMS | R1 lines with `UTC` date timestamps |
| `show flow exporter FNF-EXP statistics` | R1 | Packets sent increasing, destination port 2055 |
| `show ip cache flow` | R2 | Flows present for Gi0/0 |
| `nfdump -R /var/cache/nfdump -o long` | NMS | Flows from exporters 10.0.99.1 (v9) and 10.1.0.1 (v5) |

## 10. Expected Output

Representative output after the repair.

```text
R1# show snmp user
User name: nmsuser
Engine ID: 800000090300525400A1B2C3
storage-type: nonvolatile        active
Authentication Protocol: SHA
Privacy Protocol: AES128
Group-name: NMS-GRP
```

```text
R1# show logging | include Console|Buffer|Trap
    Console logging: level critical, 0 messages logged, xml disabled,
    Buffer logging:  level informational, 87 messages logged, xml disabled,
    Trap logging: level informational, 91 message lines logged
        Logging to 10.0.99.10  (udp port 514, audit disabled,
```

```text
R1# show flow exporter FNF-EXP statistics
Flow Exporter FNF-EXP:
  Packet send statistics (last cleared 00:12:40 ago):
    Successfully sent:         48                    (52416 bytes)
```

```text
R2# show ip flow export
Flow export v5 is enabled for main cache
  Export source and destination details :
  VRF ID : Default
    Source(1)       10.1.0.1 (Loopback0)
    Destination(1)  10.0.99.10 (2055)
  Version 5 flow records
  212 flows exported in 31 udp datagrams
```

```text
nms$ snmpget -v2c -c <community> 10.0.99.1 SNMPv2-MIB::sysName.0
SNMPv2-MIB::sysName.0 = STRING: R1.lab.example.com
```

## 11. Troubleshooting Scenarios

Answer key for `configs/initial`.

| Ticket | Device | Fault | Evidence | Fix |
|---|---|---|---|---|
| 1 | R1 | MGMT-V4 permits 10.0.100.0/24 | Deny counter + `%SEC-6-IPACCESSLOGNP`/`IPACCESSLOGS` for 10.0.99.10 | Permit 10.0.99.0/24 |
| 2 | R1 | `exec-timeout 0 0`, no `logging synchronous` on con 0, `logging console debugging` | `show line console 0`; output interleaves with typing | `exec-timeout 10 0`, `logging synchronous`, `logging console critical` |
| 3a | R1 | `aaa authorization exec default local` missing | SSH users at level 1; `debug ip scp` → privilege denied | Add exec authorization |
| 3b | R1 | Archive path 10.0.99.100 | `show archive` next file name; write memory → timed out | Correct path to 10.0.99.10 |
| 7 | NMS | tftpd-hpa without `--create` | Router: `Permission denied`/`File not found`; journal shows refused write | `TFTP_OPTIONS="--secure --create"` |
| 4a | R1 | SNMP-RO permits 10.0.99.100 | Timeouts; SNMP-RO deny counter; `show snmp` illegal community/ACL drops | Permit 10.0.99.10 |
| 4b | R1 | nmsuser created without `priv` | `show snmp user` Priv None; NMS `Unsupported security level` | Recreate user with `priv aes 128` |
| 5a | R1 | `logging trap warnings` | Only severity ≤ 4 on NMS | `logging trap informational` |
| 5b | R1 | `service timestamps log uptime` | Messages show `00:12:31:` instead of dates | `datetime msec localtime show-timezone` (+ NTP) |
| 6a | R1 | Exporter `transport udp 9995` | tcpdump sees UDP 9995 from 10.0.99.1 | `transport udp 2055` |
| 6b | R2 | `ip flow ingress` missing on Gi0/0 | `show ip flow interface` empty, `show ip cache flow` 0 flows | Add `ip flow ingress` |

**Method.** Every ticket was closed by checking both ends: router counters/state *and* the server's packet capture
or log. When the router says "sent" and the server says "nothing", capture on the server before changing anything.

## 12. Final Solution

R1 accepts SSH only from 10.0.99.0/24 with local AAA and exec authorization (so SCP works), times out console and VTY
sessions after 10 minutes, keeps the console quiet and logs informational messages with real timestamps to the buffer
and to NMS; it archives its configuration to tftp://10.0.99.10, answers SNMPv2c and SNMPv3 authPriv only to the NMS,
and exports Flexible NetFlow v9 to UDP 2055. R2 exports NetFlow v5 from Gi0/0 ingress. NMS runs tftpd-hpa with
`--create`. Final configs: [R1](configs/final/R1.cfg) · [R2](configs/final/R2.cfg).

## 13. Lessons Learned

- When a management subnet moves, every ACL that references it (VTY, SNMP, NTP, HTTP) must move too.
- SNMPv3 failures are mostly security-level mismatches between group and user; users are invisible in running-config.
- `logging trap` sets the *maximum* severity number sent; link up/down events are severity 3 and 5.
- Without datetime timestamps and NTP, logs from different devices cannot be correlated.
- Limit debugs with conditions or ACLs, send them to the buffer, and never to a slow console.
- Traditional NetFlow needs `ip flow ingress/egress` on interfaces; FNF needs a monitor on the interface and a
  matching collector port.
- TFTP problems are often on the server (`--create`, permissions, firewall).

> **ملاحظة:** لا تقل إن المشكلة في الخادم أو في الموجّه قبل أن تلتقط الحزم على الطرفين؛ عدّاد "sent" على الموجّه لا يعني أن المجمّع استقبل شيئاً.

## 14. Cleanup and Reset

On NMS stop the collector (`sudo pkill nfcapd`), delete `/var/cache/nfdump/*` and the files in `/srv/tftp`, remove
`/etc/rsyslog.d/10-remote.conf` if the VM is reused, and restore `/etc/default/tftpd-hpa` if you want to repeat
Ticket 7. On R1 remove ACL 199 and any debug (`undebug all`, `undebug condition all`), delete Loopback99, then
`write erase` + `reload` both routers and paste `configs/initial/` to repeat, or stop, wipe and delete the CML lab
(GNS3/EVE-NG: delete the project).
