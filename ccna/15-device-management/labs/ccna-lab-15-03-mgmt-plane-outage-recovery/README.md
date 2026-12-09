# Lab 15-03 — Management-Plane Outage Recovery

| Item | Value |
|---|---|
| Lab ID | `ccna-lab-15-03-mgmt-plane-outage-recovery` |
| Track / Module | CCNA — [15 Device Management](../../README.md) |
| Level | 3 Advanced — multi-fault recovery of management access and services |
| Difficulty | Advanced |
| Estimated time | 150 minutes |
| Platforms | GNS3, EVE-NG, CML |
| Requirements | IOSv 15.9 ×2, IOSvL2 15.2, Ubuntu server (free); 4 nodes, fits CML-Free (IOL substitution) — see section 3 |
| Exam mapping | CCNA 200-301 v1.1 — 4.2, 4.4, 4.5, 4.8, 5.3 |
| Validation status | Static review — not executed on an emulator |

## 1. Objective

- Recover management access when the normal path (SSH from the NMS) is gone, working from the **console** —
  the out-of-band path every design must keep.
- Diagnose six management-plane faults with the right evidence per service: SSH/VTY, NTP, syslog, SNMPv3 and the
  configuration register.
- Recover a router that boots with an empty configuration without losing its saved configuration.
- Document and rehearse the **password-recovery** procedure and explain why it requires physical/console access.
- Verify the restored baseline end-to-end and write a short outage report.

## 2. Scenario

Saturday night a contractor ran a change window on the management plane built in Lab 15-01 (R1 NTP master, R2 and SW1
clients, all devices logging to and polled by SRV1). On Sunday morning the NOC reports:

| # | Report |
|---|---|
| N1 | "SSH to R1 and R2 is refused from the NMS; only the console works." |
| N2 | "The NMS shows R1 as *unreachable via SNMP* although it answers ping." |
| N3 | "No syslog messages from SW1 since the change." |
| N4 | "R2's log timestamps are hours off and do not line up with the others." |
| N5 | "During the change window R2 was reloaded and came back with **no configuration**. The contractor typed it in again by hand." |

The contractor's notes also mention: *"used the password-recovery trick on R2 because the enable secret did not work"*.

Start from `configs/initial`. Restore the intended baseline (`configs/final` = the Lab 15-01 design) and explain each root cause.

## 3. Required Devices

| Device | Role | GNS3 / EVE-NG / CML image | Qty |
|---|---|---|---|
| R1 | NTP master, managed router | Cisco IOSv 15.9 (CML-Free: IOL-XE) | 1 |
| R2 | NTP client, managed router | Cisco IOSv 15.9 (CML-Free: IOL-XE) | 1 |
| SW1 | Management switch, NTP client | Cisco IOSvL2 15.2 (CML-Free: IOL-L2) | 1 |
| SRV1 | NMS, syslog, TFTP, admin jump host | Ubuntu 22.04/24.04 with `rsyslog`, `snmp`, `tftpd-hpa`, `openssh-client` | 1 |

> **Requirements and licensing:** IOSv and IOSvL2 are Cisco CML reference platform images (CML Personal/Enterprise; GNS3
> and EVE-NG need a legally obtained copy). With 4 nodes the lab fits **CML-Free** (IOL-XE/IOL-L2 substitution). Ubuntu and
> its packages are free. You need **console access** to every node (all emulators provide it). The ROMMON-based password
> recovery in Task 7 is written for physical ISR routers; virtual routers implement the break sequence differently or not at
> all, so the lab reproduces its *effect* with `config-register 0x2142` instead. Packet Tracer cannot run SNMPv3 or the
> archive and is not suitable.

## 4. Topology

```mermaid
flowchart LR
    R1["R1<br/>Gi0/0 10.0.99.1<br/>NTP master"] -- "Gi0/0 — Gi0/0" --- SW1["SW1<br/>Vlan99 10.0.99.11"]
    R2["R2<br/>Gi0/0 10.0.99.2<br/>NTP client"] -- "Gi0/0 — Gi0/1" --- SW1
    SRV1["SRV1 NMS<br/>10.0.99.100<br/>syslog · SNMP · TFTP · SSH client"] -- "eth0 — Gi0/2" --- SW1
    CON["Console (out-of-band)"] -. "emulator console" .- R1
    CON -. "emulator console" .- R2
    CON -. "emulator console" .- SW1
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | Description |
|---|---|---|---|---|
| R1 | Gi0/0 | 10.0.99.1/24 | — | MGMT, NTP master |
| R2 | Gi0/0 | 10.0.99.2/24 | — | MGMT |
| SW1 | Vlan99 | 10.0.99.11/24 | 10.0.99.1 | MGMT SVI |
| SRV1 | eth0 | 10.0.99.100/24 | 10.0.99.1 | NMS, syslog (UDP 514), TFTP |

R1 Gi0/1 (203.0.113.2/30, edge) exists in the configuration but is not cabled in this lab.

## 6. VLAN Table

| VLAN | Name | Subnet | SW1 ports |
|---|---|---|---|
| 99 | MGMT | 10.0.99.0/24 | Gi0/0–Gi0/2, SVI |
| 666 | BLACKHOLE | — | Gi0/3, Gi1/0–Gi1/3 (shutdown) |

## 7. Configuration Files

| Device | Start here (faulty) | Final solution |
|---|---|---|
| R1 | [configs/initial/R1.cfg](configs/initial/R1.cfg) | [configs/final/R1.cfg](configs/final/R1.cfg) |
| R2 | [configs/initial/R2.cfg](configs/initial/R2.cfg) | [configs/final/R2.cfg](configs/final/R2.cfg) |
| SW1 | [configs/initial/SW1.cfg](configs/initial/SW1.cfg) | [configs/final/SW1.cfg](configs/final/SW1.cfg) |

SRV1 is prepared exactly as in [Lab 15-01](../ccna-lab-15-01-syslog-snmpv3-backup/README.md) (rsyslog to
`/var/log/network.log`, tftpd-hpa, SNMP tools). Machine-readable topology: [lab.yaml](lab.yaml).

## 8. Implementation Steps

**Task 1 — Build the incident state.** Build with `--configs initial`, generate RSA keys on R1, R2 and SW1
(`crypto key generate rsa modulus 2048`), then **save** on every device (`write memory`). Saving matters: fault N5 only
appears after a reload of a saved configuration.

**Task 2 — Establish the out-of-band path and freeze the evidence.** Open the console of each device. Before changing
anything, capture the state you will need later:

```text
show clock detail
show version | include register|uptime|reason
show running-config | section line vty
show ip ssh
show ntp associations
show logging | include Logging to|Trap logging
show snmp group
show access-lists
```

Note R2's `Configuration register is 0x2142 (will be 0x2142 at next reload)` — a ticking bomb that explains N5.

**Task 3 — Restore SSH (N1).** Test from SRV1 with `ssh -v netadmin@10.0.99.1` and `...@10.0.99.2`:

| Router | Evidence | Question to ask |
|---|---|---|
| R1 | `Connection refused`; `show line vty 0 4 \| include Allowed` lists only `telnet` | Which protocols may the VTY lines accept? |
| R2 | Refused or closed immediately; `show access-lists MGMT-ONLY` has no matches | Does the VTY ACL permit the NMS subnet? |

Fix from the console (see section 11 for the exact commands), then repeat the test and confirm with `show users`.

**Task 4 — Restore SNMP (N2).** From SRV1 (credentials in environment variables, as in Lab 15-01):

```bash
snmpget -v3 -l authPriv -u nmsuser -a SHA -A "$SNMP_AUTH" -x AES -X "$SNMP_PRIV" -t 3 -r 1 10.0.99.1 sysUpTime.0
```

A timeout while ping works points to an access restriction or a credential/security-level mismatch. On R1 compare
`show snmp group` (the `access-list` field) with `show access-lists SNMP-MGR`, and watch `show snmp | include packets`
before and after a poll: `Unknown security name`, `Wrong digest` and `Decryption errors` counters name credential problems;
no increase at all points to the ACL.

**Task 5 — Restore syslog (N3).** On SRV1 `tail -f /var/log/network.log`; on SW1 cause an event
(`interface Gi0/3`, `no shutdown`, `shutdown`). Nothing arrives. `show logging` on SW1 shows the trap level, the source
interface and the **host** that messages are sent to, with a message counter per host.

**Task 6 — Restore time (N4).** On R2 `show ntp associations` and `show ntp status`. An association that never
becomes `*` (synchronised) while R1 is reachable, with `ntp authenticate` configured, points to authentication.
Compare the key referenced by `ntp server ... key <n>` with the keys defined by `ntp authentication-key` and listed in
`ntp trusted-key`. After the fix allow a few minutes for synchronisation and recheck the timestamps on SRV1.

**Task 7 — The configuration register and password recovery (N5).**

1. Read `show version | include register` on all routers: `0x2102` is normal; `0x2142` makes the router **ignore
   NVRAM** at boot — the second step of the password-recovery procedure, which the contractor never reverted.
2. Reproduce N5: `reload` R2 (do not save). It boots into the setup dialog — but the saved configuration is still in NVRAM.
3. Recover without retyping anything:

   ```text
   Would you like to enter the initial configuration dialog? [yes/no]: no
   Router> enable
   Router# copy startup-config running-config
   R2# configure terminal
   R2(config)# config-register 0x2102
   R2(config)# end
   R2# write memory
   R2# show version | include register
   ```

   Use `copy startup-config running-config` (a merge into an empty running configuration), **not** `write memory` first —
   saving the empty configuration would destroy the only copy. Interfaces restored this way may stay `administratively
   down` if the saved config lacks `no shutdown`; check `show ip interface brief`.
4. **Document the password-recovery procedure** for a physical ISR in your runbook (do not perform the ROMMON part in the lab):
   console cable → power-cycle → send *Break* within 60 s → `rommon 1 > confreg 0x2142` → `rommon 2 > reset` → answer `no` to
   setup → `enable` → `copy startup-config running-config` → set a new `enable algorithm-type scrypt secret` and user
   secrets → `config-register 0x2102` → `write memory` → reload and verify. Security note: anyone with physical console
   access can do this; `no service password-recovery` disables it on supported platforms (and then recovery erases the
   configuration), which is why console ports must be physically protected.

**Task 8 — End-to-end verification and outage report.** Run section 9, then write a short report: timeline, impact per
service, root cause per fault, fix, and the preventive control (Lab 15-02 archive + `configure terminal revert timer`,
peer review of change scripts, a post-change checklist that includes `show version | include register`).

## 9. Verification

| # | Test | Expected |
|---|---|---|
| 1 | SRV1 `ssh netadmin@10.0.99.1`, `...@10.0.99.2`, `...@10.0.99.11` | All succeed (SSH v2) |
| 2 | R1/R2 `show line vty 0 4 \| include Allowed` | `Allowed input transports are ssh.` |
| 3 | SRV1 `snmpget ... 10.0.99.1 sysUpTime.0` (and .2, .11) | A value from every device |
| 4 | SW1 port flap → SRV1 `/var/log/network.log` | `%LINK-3-UPDOWN` from 10.0.99.11 |
| 5 | R2, SW1 `show ntp associations` | `*~10.0.99.1` with stratum 4 |
| 6 | R2 `show ntp status` | `Clock is synchronized, stratum 5, reference is 10.0.99.1` |
| 7 | R1, R2 `show version \| include register` | `0x2102` |
| 8 | R2 `reload` → boots with its configuration | Hostname R2, all services as above |

## 10. Expected Output

Representative output **before** the fixes:

```text
R1# show line vty 0 | include Allowed
Allowed input transports are telnet.

R2# show version | include register
Configuration register is 0x2142

R2# show ntp associations
  address         ref clock       st   when   poll reach  delay  offset   disp
 ~10.0.99.1       .INIT.          16      -     64     0  0.000   0.000 15937.
 * sys.peer, # selected, + candidate, - outlyer, x falseticker, ~ configured

SW1# show logging | include Logging to|Trap
    Trap logging: level informational, 42 message lines logged
        Logging to 10.0.99.10  (udp port 514, audit disabled,
```

Representative output **after** the fixes:

```text
R2# show ntp associations
  address         ref clock       st   when   poll reach  delay  offset   disp
*~10.0.99.1       127.127.1.1      4     21     64   377  1.012  -0.218  1.937

R2# show ntp status
Clock is synchronized, stratum 5, reference is 10.0.99.1

R1# show snmp | include packets
    37 SNMP packets input
    37 SNMP packets output
```

## 11. Troubleshooting Scenarios

The six faults in `configs/initial` (try first, then read):

**Fault 1 — R1 VTY accepts only Telnet**

- *Symptoms:* N1 on R1 — `ssh: connect to host 10.0.99.1 port 22: Connection refused`.
- *Diagnose:* `show line vty 0 4 | include Allowed` → `telnet`; `show running-config | section line vty` → `transport input telnet`.
- *Root cause:* the contractor's template enabled Telnet "temporarily". SSH is refused because no VTY line accepts it.
- *Fix:* `line vty 0 4`, `transport input ssh`. Never re-enable Telnet; it sends credentials in clear text.

**Fault 2 — R2 VTY ACL permits the wrong subnet**

- *Symptoms:* N1 on R2 — the connection is refused or closed immediately (the wording depends on the SSH client).
- *Diagnose:* `show access-lists MGMT-ONLY` → `permit 10.0.9.0, wildcard bits 0.0.0.255` with no matches.
- *Root cause:* typo in the ACL used by `access-class MGMT-ONLY in`; the implicit deny drops the NMS.
- *Fix:* `ip access-list standard MGMT-ONLY`, `no permit 10.0.9.0 0.0.0.255`, `permit 10.0.99.0 0.0.0.255`
  (or edit by sequence number).

**Fault 3 — R2 NTP references an undefined key**

- *Symptoms:* N4 — R2 is unsynchronised; its log timestamps use the free-running local clock.
- *Diagnose:* `show running-config | include ntp` → `ntp server 10.0.99.1 key 2` while only key 1 is defined and trusted;
  `show ntp associations detail` shows the peer as unauthenticated / `insane, invalid`.
- *Root cause:* with `ntp authenticate`, a server is only used when its responses are authenticated with a **trusted** key.
- *Fix:* `ntp server 10.0.99.1 key 1` (remove the old line first with `no ntp server 10.0.99.1`).

**Fault 4 — SW1 logs to the wrong host**

- *Symptoms:* N3 — nothing from SW1 in `/var/log/network.log`; R1 and R2 still arrive.
- *Diagnose:* `show logging` → `Logging to 10.0.99.10`; the message counter increases, so the switch *is* sending.
- *Fix:* `no logging host 10.0.99.10`, `logging host 10.0.99.100`. Generate an event and confirm on SRV1.

**Fault 5 — R1 SNMP access list names the wrong manager**

- *Symptoms:* N2 — SNMP timeouts to R1 only; ping works; `snmpget` to R2 and SW1 works.
- *Diagnose:* `show snmp group` → `NMS-GROUP ... access-list: SNMP-MGR`; `show access-lists SNMP-MGR` → `permit 10.0.99.101`;
  `show snmp` input counters do not increase for the poll (the request is discarded before processing).
- *Fix:* `ip access-list standard SNMP-MGR`, `no permit host 10.0.99.101`, `permit host 10.0.99.100`.

**Fault 6 — R2 config register left at 0x2142**

- *Symptoms:* N5 — after a reload R2 starts the setup dialog with an empty configuration; `show startup-config` still shows the full config.
- *Diagnose:* `show version | include register` → `0x2142`.
- *Root cause:* step 2 of password recovery was never reverted.
- *Fix:* Task 7 step 3 — `copy startup-config running-config`, `config-register 0x2102`, `write memory`.

## 12. Final Solution

| Device | Fixes |
|---|---|
| R1 | `transport input ssh` on VTY; SNMP-MGR permits 10.0.99.100 |
| R2 | MGMT-ONLY permits 10.0.99.0/24; `ntp server 10.0.99.1 key 1`; `config-register 0x2102` |
| SW1 | `logging host 10.0.99.100` |

Final configs (identical to the Lab 15-01 design, plus an explicit config register on R2):
[R1](configs/final/R1.cfg) · [R2](configs/final/R2.cfg) · [SW1](configs/final/SW1.cfg).

## 13. Lessons Learned

- The console is the management path of last resort — design, document and test it like any other service.
- Freeze evidence before fixing; after a reload, the cause of an outage (config register, uptime, reload reason) is often
  visible only in `show version`.
- Every management service has its own "is it sending / is it accepted" pair of counters: syslog message counts, SNMP
  packet counters, NTP `reach`, ACL matches. Use them to decide which side is wrong.
- Never `write memory` on a router that booted empty until you have restored the saved configuration.
- Password recovery is a physical-security problem as much as a procedure; finish it by restoring `0x2102`.
- Post-change checklists (SSH test, SNMP poll, syslog event, NTP sync, config register) catch exactly these faults.

### References

- Cisco — Password Recovery Procedure for Cisco Routers: <https://www.cisco.com/c/en/us/support/docs/ios-nx-os-software/ios-software-releases-121-mainline/6130-index.html>
- Cisco — Configure NTP (authentication): <https://www.cisco.com/c/en/us/td/docs/ios-xml/ios/bsm/configuration/xe-16/bsm-xe-16-book/bsm-time-calendar-set.html>
- Cisco — SNMP Configuration Guide: <https://www.cisco.com/c/en/us/td/docs/ios-xml/ios/snmp/configuration/xe-16/snmp-xe-16-book.html>

## 14. Cleanup and Reset

1. **Make sure no router keeps 0x2142:** `show version | include register` on R1 and R2; set `config-register 0x2102` if needed.
2. **Repeat the exercise:** `write erase`, `reload`, then push the faulty state again with
   `python3 tools/gns3_lab.py push <lab-dir> --server <url> --configs initial` and save it (Task 1).
3. **SRV1:** truncate or delete `/var/log/network.log` and remove archived configs from `/srv/tftp/` (they contain device
   configurations); unset the SNMP environment variables (`unset SNMP_AUTH SNMP_PRIV`).
4. **Full reset:** `write erase` (plus `delete flash:vlan.dat` on SW1 if present) and `reload` on all three devices.
5. **Emulator project:** delete the GNS3 project (GUI or the **Delete** button of `python3 tools/gns3_launcher.py`) or stop,
   wipe and delete the CML lab.
