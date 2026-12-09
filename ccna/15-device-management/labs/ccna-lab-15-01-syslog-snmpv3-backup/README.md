# Lab 15-01 — Syslog, SNMPv3, NTP, CDP/LLDP and Configuration Backup

| Item | Value |
|---|---|
| Lab ID | `ccna-lab-15-01-syslog-snmpv3-backup` |
| Track / Module | CCNA — [15 Device Management](../../README.md) |
| Level | 1 Fundamentals — management-plane baseline (time, logging, SNMP, discovery, backup) |
| Difficulty | Intermediate |
| Estimated time | 100 minutes |
| Platforms | Packet Tracer, GNS3, EVE-NG, CML |
| Requirements | IOSv 15.9, IOSvL2 15.2, Ubuntu server (free); 4 nodes, fits CML-Free (IOL substitution) or Packet Tracer 8.x with limits — see section 3 |
| Exam mapping | CCNA 200-301 v1.1 — 2.3, 4.2, 4.4, 4.5, 4.9 |
| Validation status | Static review — configurations checked by `tools/lint_configs.py`, not executed on an emulator |

## 1. Objective

- Build an authenticated NTP hierarchy (R1 master, R2 and SW1 clients) and timestamp logs correctly.
- Send syslog to a central server at the right severity, with a stable source interface.
- Configure SNMPv3 authPriv (SHA + AES-128) restricted to the NMS by ACL, plus traps.
- Verify the topology with CDP and LLDP and disable both on an untrusted edge port.
- Back up configurations with TFTP and SCP, automate it with `archive`, and restore safely.
- Inspect the IOS file system and boot parameters.

## 2. Scenario

The operations team is deploying a central monitoring server (SRV1) and wants every
network device onboarded to a common management baseline before go-live: synchronized
clocks, logs centralized, encrypted SNMP polling, an automatic configuration backup after
every change, and topology discovery on internal links only.

## 3. Required Devices

| Device | Role | GNS3 / EVE-NG / CML image | Packet Tracer model | Qty |
|---|---|---|---|---|
| R1, R2 | Routers | Cisco IOSv 15.9 | ISR4331 / 2911 | 2 |
| SW1 | Management switch | Cisco IOSvL2 15.2 | 2960-24TT | 1 |
| SRV1 | Syslog / SNMP manager / TFTP / SCP | Ubuntu 22.04 with rsyslog, net-snmp, snmptrapd, tftpd-hpa, OpenSSH | Server-PT (SYSLOG, TFTP, NTP services) | 1 |

> **Packet Tracer limits:** PT supports syslog, TFTP backup, CDP/LLDP and NTP, but SNMP in PT is
> v2c only and `archive` is not available. Do the SNMPv3 and archive tasks on IOSv.

> **Requirements and licensing:** IOSv and IOSvL2 are Cisco CML reference platform images (CML Personal/Enterprise; GNS3 and EVE-NG need a legally obtained copy). With 4 nodes the lab fits CML-Free, where IOL-XE/IOL-L2 replace them. Ubuntu with rsyslog, net-snmp, tftpd-hpa and OpenSSH is free. Packet Tracer 8.x is free with a Networking Academy account but limited as noted above.

## 4. Topology

```mermaid
flowchart TB
    SW1["SW1<br/>Vlan99 10.0.99.11"]
    R1["R1<br/>Gi0/0 10.0.99.1<br/>NTP master stratum 4"] -- "Gi0/0 — Gi0/0" --- SW1
    R2["R2<br/>Gi0/0 10.0.99.2"] -- "Gi0/0 — Gi0/1" --- SW1
    SRV1["SRV1 10.0.99.100<br/>syslog UDP 514, SNMP mgr, traps UDP 162<br/>TFTP UDP 69, SCP TCP 22"] -- "eth0 — Gi0/2" --- SW1
    R1 -- "Gi0/1 203.0.113.2/30<br/>no CDP / no LLDP" --- EDGE["Provider (not modelled)"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | Description |
|---|---|---|---|---|
| R1 | Gi0/0 | 10.0.99.1/24 | — | MGMT, NTP server, log source |
| R1 | Gi0/1 | 203.0.113.2/30 | — | Untrusted edge, discovery disabled |
| R2 | Gi0/0 | 10.0.99.2/24 | — | MGMT |
| SW1 | Vlan99 | 10.0.99.11/24 | 10.0.99.1 | MGMT |
| SRV1 | eth0 | 10.0.99.100/24 | 10.0.99.1 | NMS / syslog / backups |

## 6. VLAN Table

| VLAN | Name | Subnet | SW1 ports |
|---|---|---|---|
| 99 | MGMT | 10.0.99.0/24 | Gi0/0–Gi0/2, SVI |
| 666 | BLACKHOLE | — | Gi0/3, Gi1/0–Gi1/3 (shutdown) |

## 7. Configuration Files

| Device | Final solution |
|---|---|
| R1 | [configs/final/R1.cfg](configs/final/R1.cfg) |
| R2 | [configs/final/R2.cfg](configs/final/R2.cfg) |
| SW1 | [configs/final/SW1.cfg](configs/final/SW1.cfg) |

Machine-readable topology: [lab.yaml](lab.yaml).

## 8. Implementation Steps

**Task 1 — Prepare SRV1 (Ubuntu).**

```bash
sudo apt install rsyslog tftpd-hpa snmp snmptrapd openssh-server
# rsyslog: enable UDP reception in /etc/rsyslog.conf
#   module(load="imudp")  input(type="imudp" port="514")
# and write network devices to their own file:
#   local6.*  /var/log/network.log
sudo systemctl restart rsyslog
# tftpd-hpa: allow uploads of new files in /etc/default/tftpd-hpa
#   TFTP_OPTIONS="--secure --create"
sudo chown tftp:tftp /srv/tftp && sudo systemctl restart tftpd-hpa
```

**Task 2 — NTP.** On R1: key 1, `ntp trusted-key 1`, `ntp authenticate`, `ntp master 4`.
On R2 and SW1: the same key plus `ntp server 10.0.99.1 key 1`. Set `clock timezone UTC 0` and
`service timestamps log datetime msec localtime show-timezone` everywhere.

**Task 3 — Syslog.**

```text
logging buffered 64000 informational
logging console warnings
logging trap informational
logging facility local6
logging source-interface GigabitEthernet0/0
logging host 10.0.99.100
```

Generate an event: `interface Gi0/2` → `no shutdown` → `shutdown` and watch `/var/log/network.log`.

**Task 4 — SNMPv3 authPriv.**

```text
ip access-list standard SNMP-MGR
 permit host 10.0.99.100
snmp-server view NMS-VIEW iso included
snmp-server group NMS-GROUP v3 priv read NMS-VIEW access SNMP-MGR
snmp-server user nmsuser NMS-GROUP v3 auth sha <auth-pass> priv aes 128 <priv-pass>
snmp-server host 10.0.99.100 version 3 priv nmsuser
snmp-server enable traps snmp linkdown linkup coldstart
```

Test from SRV1 (passwords read from environment variables so they are not stored in shell history files):

```bash
read -rs SNMP_AUTH; read -rs SNMP_PRIV
snmpget -v3 -l authPriv -u nmsuser -a SHA -A "$SNMP_AUTH" -x AES -X "$SNMP_PRIV" 10.0.99.1 1.3.6.1.2.1.1.5.0
snmpwalk -v3 -l authPriv -u nmsuser -a SHA -A "$SNMP_AUTH" -x AES -X "$SNMP_PRIV" 10.0.99.1 ifDescr
```

**Task 5 — CDP and LLDP.** `lldp run` globally (CDP is already on). On R1 Gi0/1: `no cdp enable`,
`no lldp transmit`, `no lldp receive`.

**Task 6 — Backups.**

```text
ip tftp source-interface GigabitEthernet0/0
ip scp server enable
archive
 path tftp://10.0.99.100/$h-config
 write-memory
 time-period 1440
```

Exec mode: `copy running-config tftp://10.0.99.100/R1-manual.cfg`, then `write memory` and check that
`R1-config-1` appears on SRV1. From SRV1 pull a copy over SSH:
`scp netadmin@10.0.99.1:running-config ./R1-running.cfg` (requires `aaa authorization exec`).

**Task 7 — Restore and file system.** `dir flash:`, `show version | include register|image`,
`show file systems`. Restore test: change the R2 hostname, then
`configure replace tftp://10.0.99.100/R2-config-1 list` and confirm the hostname returns.

## 9. Verification

| Command | Device | What it proves |
|---|---|---|
| `show ntp status` | R2, SW1 | Synchronized, stratum 5, reference 10.0.99.1 |
| `show ntp associations detail` | R2 | "authenticated", "sane", "valid" |
| `show logging` | all | Trap level informational, host 10.0.99.100 with message count |
| `tail -f /var/log/network.log` | SRV1 | `%LINK-3-UPDOWN` / `%LINEPROTO-5-UPDOWN` with real timestamps |
| `show snmp user` / `show snmp group` | all | SHA + AES128, group NMS-GROUP v3 priv, ACL SNMP-MGR |
| `snmpget -v3 ...` | SRV1 | Returns `SNMPv2-MIB::sysName.0 = STRING: R1.lab.example.com` |
| `snmpget -v2c -c public ...` | SRV1 | Times out (no v1/v2c communities) |
| `show cdp neighbors`, `show lldp neighbors` | SW1 | R1 and R2 on Gi0/0 and Gi0/1 |
| `show cdp interface Gi0/1` | R1 | Not listed (CDP disabled) |
| `show archive` | R1 | Archived files R1-config-1… and next file name |
| `dir flash:`, `show version` | R1 | Image name, free space, config register 0x2102 |

## 10. Expected Output

Representative output:

```text
R2# show ntp associations

  address         ref clock       st   when   poll reach  delay  offset   disp
*~10.0.99.1       127.127.1.1      4     21     64   377  0.981   0.204  1.902
 * sys.peer, # selected, + candidate, - outlyer, x falseticker, ~ configured
```

```text
SW1# show lldp neighbors
Capability codes:
    (R) Router, (B) Bridge, (T) Telephone, (C) DOCSIS Cable Device
    (W) WLAN Access Point, (P) Repeater, (S) Station, (O) Other

Device ID           Local Intf     Hold-time  Capability      Port ID
R1.lab.example.com  Gi0/0          120        R               Gi0/0
R2.lab.example.com  Gi0/1          120        R               Gi0/0

Total entries displayed: 2
```

```text
R1# show snmp user

User name: nmsuser
Engine ID: 800000090300500000000000
storage-type: nonvolatile        active
Authentication Protocol: SHA
Privacy Protocol: AES128
Group-name: NMS-GROUP
```

```text
R1# show logging | include Trap|Logging to
    Trap logging: level informational, 57 message lines logged
        Logging to 10.0.99.100  (udp port 514, audit disabled,
```

```text
SRV1$ tail -2 /var/log/network.log
Nov 28 10:41:07 10.0.99.1 52: Nov 28 10:41:06.512 UTC: %LINK-3-UPDOWN: Interface GigabitEthernet0/2, changed state to up
Nov 28 10:41:09 10.0.99.1 54: Nov 28 10:41:08.910 UTC: %SYS-5-CONFIG_I: Configured from console by netadmin on vty0 (10.0.99.100)
```

```text
R1# show archive
The maximum archive configurations allowed is 10.
The next archive file will be named tftp://10.0.99.100/R1-config-2
 Archive #  Name
   1        tftp://10.0.99.100/R1-config-1 <- Most Recent
```

## 11. Troubleshooting Scenarios

**Fault A — Syslog server receives nothing**

- *Break it:* on R2 `logging trap errors` and on SRV1 comment out the `imudp` input.
- *Symptoms:* interface up/down events (levels 3 and 5) do not appear on SRV1 even after re-enabling UDP;
  `show logging` on R2 shows the host with a growing message count only for level ≤ 3.
- *Diagnose:* `show logging` (trap level), `sudo ss -ulpn | grep 514` on SRV1, `debug ip packet` filtered
  with an ACL to UDP 514 if needed.
- *Root cause:* server not listening on UDP 514, then a trap level that excludes notifications.
- *Fix:* re-enable `imudp`; `logging trap informational`.

**Fault B — SNMPv3 polling times out**

- *Break it:* on SW1 change the SNMP-MGR ACL to `permit host 10.0.99.200`.
- *Symptoms:* `snmpget` from SRV1 to 10.0.99.11 times out; R1 and R2 still answer.
- *Diagnose:* `show snmp group` (access-list SNMP-MGR), `show access-lists SNMP-MGR` (no matches),
  `show snmp` (packet counters: "Unknown security models" vs. none).
- *Root cause:* the group ACL does not permit the NMS.
- *Fix:* `permit host 10.0.99.100`.

**Fault C — NTP unsynchronized on SW1**

- *Break it:* on SW1 `no ntp trusted-key 1`.
- *Symptoms:* `show ntp status` → "Clock is unsynchronized, stratum 16"; log timestamps on SRV1 drift.
- *Diagnose:* `show ntp associations detail` → "authenticated" missing / "insane, invalid".
- *Fix:* `ntp trusted-key 1`.

**Fault D — Archive writes fail**

- *Break it:* on SRV1 remove `--create` from `TFTP_OPTIONS` and restart tftpd-hpa.
- *Symptoms:* `write memory` on R1 logs `%ARCHIVE_DIFF-...`/`%Error opening tftp://10.0.99.100/R1-config-2 (Permission denied)`.
- *Fix:* restore `--create` (or pre-create the file with write permission) and ensure the directory is owned by `tftp`.

## 12. Final Solution

R1 is the authenticated stratum-4 NTP source; R2 and SW1 synchronize from it. All devices log
informational and above to SRV1 (facility local6), allow SNMPv3 authPriv polling only from SRV1
and send link/config traps, run CDP and LLDP on internal ports only, and archive their
configuration to TFTP on every save. Configs: [R1](configs/final/R1.cfg) ·
[R2](configs/final/R2.cfg) · [SW1](configs/final/SW1.cfg).

## 13. Lessons Learned

- Fix time first: logs without synchronized timestamps are nearly useless during an incident.
- `logging trap` defines what reaches the server; it includes all more severe levels.
- SNMPv3 users are not visible in the running-config — document them (without secrets) and keep the
  credentials in a vault.
- Restrict SNMP with an ACL even when using v3.
- TFTP is convenient but unauthenticated and clear text; prefer SCP for production backups.
- `copy` into the running-config merges; use `configure replace` for a clean rollback.

> **ملاحظة:** مستخدمو SNMPv3 لا يظهرون في `show running-config`، لذلك وثّقهم واحتفظ بكلمات المرور في مخزن آمن.

## 14. Cleanup and Reset

1. **Stop sending data to SRV1** if the devices are reused (on R1, R2 and SW1):

   ```text
   no logging host 10.0.99.100
   no snmp-server host 10.0.99.100 version 3 priv nmsuser
   no snmp-server user nmsuser NMS-GROUP v3
   no snmp-server group NMS-GROUP v3 priv
   no snmp-server view NMS-VIEW iso included
   no archive
   ```

   On R2 and SW1 also remove `ntp server 10.0.99.1 key 1`; on R1 remove `ntp master 4`. Then
   `no ntp authenticate`, `no ntp trusted-key 1`, `no ntp authentication-key 1`.
2. **Full reset:** `write erase` (and `delete flash:vlan.dat` on SW1), then `reload` without saving.
3. **SRV1:** delete the archived configurations in the TFTP root (`sudo rm /srv/tftp/R1-config-* /srv/tftp/R2-config-* /srv/tftp/SW1-config-*`
   — adjust to your tftpd root), remove the SCP backup directory and the lab entries from `/etc/rsyslog.d/` and
   `/etc/snmp/snmptrapd.conf`, then restart `rsyslog` and `snmptrapd`. These files contain device configurations
   and must not be kept outside the lab.
4. **Emulator project:** delete the GNS3 project (GUI or the **Delete** button of `python3 tools/gns3_launcher.py`) or stop,
   wipe and delete the CML lab. Rebuild with `python3 tools/gns3_lab.py build <lab-dir> --server <url> --start` to repeat.
5. **Packet Tracer:** close without saving or reopen your pre-lab copy.
