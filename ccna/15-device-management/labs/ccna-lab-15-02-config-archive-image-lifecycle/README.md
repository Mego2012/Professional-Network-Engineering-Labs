# Lab 15-02 — Configuration Archive, Safe Rollback and IOS Image Lifecycle

| Item | Value |
|---|---|
| Lab ID | `ccna-lab-15-02-config-archive-image-lifecycle` |
| Track / Module | CCNA — [15 Device Management](../../README.md) |
| Level | 2 Intermediate — day-2 operations: change control, rollback, software and licence checks |
| Difficulty | Intermediate |
| Estimated time | 120 minutes |
| Platforms | GNS3, EVE-NG, CML |
| Requirements | IOSv 15.9, Catalyst 8000V 17.x, IOSvL2 15.2, Ubuntu server (free); 4 nodes, fits CML-Free with reduced scope — see section 3 |
| Exam mapping | CCNA 200-301 v1.1 — 4.9, 4.5, 4.8, 6.6 |
| Validation status | Static review — not executed on an emulator |

## 1. Objective

- Keep a local, rotating **configuration archive** and record **who changed what** with `archive log config`.
- Make risky changes with an automatic safety net: `configure terminal revert timer` + `configure confirm`.
- Compare configurations (`show archive config differences`) and roll back cleanly with `configure replace`.
- Read `show version` like an operator: image, uptime, reload reason, config register, memory.
- Verify image integrity (`verify /md5`, `verify`), control the boot order (`boot system`, `config-register`) and
  understand **bundle mode** (IOS, `.bin`) versus **install mode** (IOS XE, `packages.conf`).
- Inspect **licensing**: IOS 15 `show license` and IOS XE Smart Licensing Using Policy (`show license summary/status/usage`).
- Move images and configuration files securely with **SCP** instead of TFTP.

## 2. Scenario

Lab 15-01 gave the operations team a working management plane: time, syslog, SNMP and off-box backups on every save.
Last month an engineer pasted a wrong ACL on a remote router, lost SSH and had to drive two hours to the site. Management
now asks for a change process that (1) keeps the last ten versions of every configuration on the device, (2) logs every
configuration command with the user name, (3) rolls back automatically if the engineer loses access, and (4) checks the
software image and licence state before and after each maintenance window.

You prove the process on R1 (IOS 15, bundle mode), R2 (IOS XE 17, install mode) and SW1.

## 3. Required Devices

| Device | Role | GNS3 / EVE-NG / CML image | Qty |
|---|---|---|---|
| R1 | IOS 15 router, bundle mode | Cisco IOSv 15.9 | 1 |
| R2 | IOS XE router, install mode, Smart Licensing | Cisco Catalyst 8000V 17.9+ (4 GB RAM, 2 vCPU) | 1 |
| SW1 | Management switch | Cisco IOSvL2 15.2 | 1 |
| SRV1 | SCP target, syslog, NTP | Ubuntu 22.04/24.04 with `openssh-server`, `rsyslog`, `chrony` | 1 |

> **Requirements and licensing:** IOSv, IOSvL2 and Catalyst 8000V are Cisco CML reference platform images (CML
> Personal/Enterprise); for GNS3/EVE-NG obtain them legally (Catalyst 8000V is downloadable with a Cisco account).
> The 4 nodes fit **CML-Free**, but there IOL-XE replaces both routers: archive, revert timer and `configure replace` still
> work, while the install-mode and Smart Licensing tasks (Tasks 6–7 on R2) become a read-only walkthrough using the
> representative output in section 10. No licence purchase or Smart Account is needed — licensing is only inspected.
> Packet Tracer does not support `archive log config`, `configure replace` or Smart Licensing and is not suitable.

## 4. Topology

```mermaid
flowchart LR
    R1["R1 IOSv<br/>Gi0/0 10.0.99.1<br/>flash0:archive/"] -- "Gi0/0 — Gi0/0" --- SW1["SW1 IOSvL2<br/>Vlan99 10.0.99.11"]
    R2["R2 Cat8000V<br/>Gi1 10.0.99.2<br/>bootflash:archive/"] -- "GigabitEthernet1 — Gi0/1" --- SW1
    SRV1["SRV1 Ubuntu<br/>10.0.99.100<br/>SCP · syslog · NTP"] -- "eth0 — Gi0/2" --- SW1
```

All devices share the management subnet 10.0.99.0/24 (VLAN 99).

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | Description |
|---|---|---|---|---|
| R1 | Gi0/0 | 10.0.99.1/24 | — | MGMT |
| R1 | Loopback0 | 10.0.0.1/32 | — | Test object for changes |
| R2 | GigabitEthernet1 | 10.0.99.2/24 | — | MGMT |
| R2 | Loopback0 | 10.0.0.2/32 | — | Test object for changes |
| SW1 | Vlan99 | 10.0.99.11/24 | 10.0.99.1 | MGMT SVI |
| SRV1 | eth0 | 10.0.99.100/24 | 10.0.99.1 | SCP, syslog, NTP |

## 6. VLAN Table

| VLAN | Name | Subnet | SW1 ports |
|---|---|---|---|
| 99 | MGMT | 10.0.99.0/24 | Gi0/0–Gi0/2, SVI |
| 666 | BLACKHOLE | — | Gi0/3 (shutdown) |

## 7. Configuration Files

| Device | Final solution |
|---|---|
| R1 | [configs/final/R1.cfg](configs/final/R1.cfg) |
| R2 | [configs/final/R2.cfg](configs/final/R2.cfg) |
| SW1 | [configs/final/SW1.cfg](configs/final/SW1.cfg) |

SRV1 preparation: `sudo apt-get install -y openssh-server rsyslog chrony`, create `/srv/backups` owned by a `netbackup`
user, enable UDP 514 in `/etc/rsyslog.conf` and `allow 10.0.99.0/24` in `/etc/chrony/chrony.conf`.
Machine-readable topology: [lab.yaml](lab.yaml).

## 8. Implementation Steps

**Task 1 — Operator inventory (read-only).** On each device record:

| Command | Record |
|---|---|
| `show version` | Software version, `System image file`, uptime, `Last reload reason`, `Configuration register`, memory |
| `show inventory` | PID, serial number (virtual platforms show a virtual serial) |
| `show file systems` | Writable file systems (`flash0:` on IOSv/IOSvL2, `bootflash:` on Catalyst 8000V) and free space |
| `dir flash0:` / `dir bootflash:` | Image file(s), `packages.conf`, existing archives |

**Task 2 — Image integrity and boot settings.**

```text
R1# verify /md5 flash0:vios-adventerprisek9-m          ! use the file name from show version
R1# show running-config | include ^boot
R1(config)# boot system flash0:vios-adventerprisek9-m
R1(config)# config-register 0x2102
R2# verify /md5 bootflash:<image>.SPA.bin               ! the .bin the packages were expanded from, if still present
R2# show version | include Installation mode|System image
R2# show boot
R2# show install summary
```

Compare the MD5 (or the SHA-512 shown on software.cisco.com) with the published value before you ever boot a new image.
`boot system` lines are tried in order; if none works, the router boots the first valid image it finds. Config register
`0x2102` = normal boot (load startup-config, boot from flash); `0x2142` = ignore startup-config (password recovery — Lab 15-03).

| | Bundle mode (R1, IOS 15) | Install mode (R2, IOS XE) |
|---|---|---|
| Boot target | One `.bin` image | `packages.conf` pointing to expanded `.pkg` files |
| Upgrade | Copy `.bin`, change `boot system`, reload | `install add file bootflash:<image>.bin activate commit` |
| Rollback | Change `boot system` back | `install rollback to committed` / `install remove inactive` |

Do not run an upgrade in this lab; describe the steps in your change record. See the IOS XE install-mode reference below.

**Task 3 — Local archive with change logging.** Create the directory, then configure the archive (R1 shown):

```text
R1# mkdir flash0:archive
R1(config)# archive
R1(config-archive)#  log config
R1(config-archive-log-cfg)#   logging enable
R1(config-archive-log-cfg)#   notify syslog contenttype plaintext
R1(config-archive-log-cfg)#   hidekeys
R1(config-archive)#  path flash0:archive/$h
R1(config-archive)#  maximum 10
R1(config-archive)#  write-memory
R1(config-archive)#  time-period 1440
R1# archive config
R1# show archive
```

`$h` expands to the hostname; IOS appends a sequence number. `write-memory` archives on every save, `time-period` every
24 h, `maximum` rotates the oldest file out. `hidekeys` masks secrets in the change log. Lab 15-01 archived to TFTP; this lab
keeps the archive **on the device** so it is available even when the network to the server is down — and copies it off with SCP.

**Task 4 — Safe change with an automatic rollback.**

```text
R1# configure terminal revert timer 5
R1(config)# ip access-list standard MGMT-ONLY
R1(config-std-nacl)# no 10
R1(config-std-nacl)# 10 permit 10.0.98.0 0.0.0.255       ! the "wrong ACL" from the scenario
R1(config-std-nacl)# end
```

Your SSH session continues, but new SSH sessions from SRV1 fail. Do **not** type `configure confirm`. After 5 minutes IOS
replaces the running configuration with the archived copy taken when you entered config mode; SSH works again.
Repeat with a correct change and finish with `configure confirm` to keep it.

**Task 5 — Compare and roll back.** Make two harmless changes (a description on Loopback0, then `no interface Loopback0`)
and save after each, so the archive holds several versions. Then:

```text
R1# show archive
R1# show archive config differences flash0:archive/R1-1 system:running-config
R1# show archive log config all
R1# configure replace flash0:archive/R1-1 list
```

`configure replace` computes the difference and applies only the needed commands (`list` prints them); unlike
`copy file running-config` it also **removes** commands that are not in the target file. Confirm with `y`.

**Task 6 — Licensing.** On R1 run `show license` and `show license udi` (IOS 15 universal image; IOSv has no real licence
enforcement, so the output is minimal). On R2:

```text
R2# show license summary
R2# show license status
R2# show license usage
R2# show license udi
```

Catalyst 8000V 17.x uses **Smart Licensing Using Policy**: features run immediately; usage reports are sent to Cisco Smart
Software Manager (directly, via a satellite or offline). Note the throughput level and the reporting state in your record.
Do not register the lab router.

**Task 7 — Off-box copies with SCP.** On SRV1 the `netbackup` user owns `/srv/backups`. From each device:

```text
R1# copy flash0:archive/R1-1 scp://netbackup@10.0.99.100//srv/backups/R1-pre-change.cfg
R2# copy running-config scp://netbackup@10.0.99.100//srv/backups/R2-running.cfg
```

`ip scp server enable` also lets SRV1 **pull** files (`scp netadmin@10.0.99.1:flash0:archive/R1-1 .`) — useful to stage
a new image onto a router: `scp new-image.bin netadmin@10.0.99.1:flash0:new-image.bin`, then `verify /md5` it.

## 9. Verification

| Command | Device | Expected |
|---|---|---|
| `show archive` | R1, R2, SW1 | Archive path, maximum 10, at least two numbered files, next file name |
| `show archive log config all` | R1 | Each configuration command with user `netadmin`, line and time |
| `show logging \| include PARSER` | R1 | `%PARSER-5-CFGLOG_LOGGEDCMD` messages (also on SRV1 syslog) |
| `show archive config differences ...` | R1 | `+`/`-` lines for Loopback0 |
| `configure replace ... list` | R1 | `Rollback Done`; Loopback0 restored |
| Revert timer test | R1 | A rollback message in the log after 5 min (wording varies by release); SSH from SRV1 works again |
| `verify /md5 <image>` | R1, R2 | Hash matches the value published by Cisco |
| `show version \| include register` | R1, R2 | `Configuration register is 0x2102` |
| `show license summary` | R2 | Licence names and `IN USE` state |
| `ls -l /srv/backups` | SRV1 | Files copied by SCP |

## 10. Expected Output

Representative output:

```text
R1# show archive
The maximum archive configurations allowed is 10.
There are currently 3 archive configurations saved.
The next archive file will be named flash0:archive/R1-4
 Archive #  Name
   1        flash0:archive/R1-1
   2        flash0:archive/R1-2
   3        flash0:archive/R1-3 <- Most Recent
```

```text
R1# show archive log config all
 idx   sess           user@line      Logged command
    1     1   netadmin@vty0     |interface Loopback0
    2     1   netadmin@vty0     | description Change-management test object
    3     2   netadmin@vty0     |no interface Loopback0
R1# show logging | include CFGLOG
%PARSER-5-CFGLOG_LOGGEDCMD: User:netadmin  logged command:no interface Loopback0
```

```text
R1# configure replace flash0:archive/R1-1 list
This will apply all necessary additions and deletions
to replace the current running configuration with the
contents of the specified configuration file, which is
assumed to be a complete configuration, not a partial
configuration. Enter Y if you are sure you want to proceed. ? [no]: y
!Pass 1
!List of Commands:
interface Loopback0
 description Change-management test object
 ip address 10.0.0.1 255.255.255.255
end
Total number of passes: 1
Rollback Done
```

```text
R2# show version | include Installation mode|Configuration register
Installation mode is INSTALL
Configuration register is 0x2102
R2# show license summary
License Usage:
  License                 Entitlement Tag               Count Status
  -----------------------------------------------------------------------------
  network-advantage_10M   (DNA_NWStack)                     1 IN USE
  dna-advantage_10M       (DNA_Advantage)                   1 IN USE
```

Licence names and counts depend on the 17.x release and the configured throughput level.

## 11. Troubleshooting Scenarios

**Fault A — Archive path does not exist**

- *Break it:* `delete /force /recursive flash0:archive` and save the configuration.
- *Symptoms:* `write memory` succeeds but `show archive` lists no new file, and `archive config` returns an
  error that the file cannot be opened or written (wording varies by release).
- *Fix:* recreate the directory (`mkdir flash0:archive`) and run `archive config`. Monitor free space with `dir`.

**Fault B — Revert timer not used, lock-out persists**

- *Break it:* repeat Task 4 with plain `configure terminal`, then log out.
- *Symptoms:* nobody can SSH to R1; only the console works.
- *Fix:* from the console `configure replace flash0:archive/R1-<n>` to the last good version. Lesson: when a change can
  cut your own access, always use `configure terminal revert timer` (or `reload in` on platforms without it).

**Fault C — `configure replace` with a partial file**

- *Break it:* create a file containing only the Loopback0 section (`copy running-config` is not partial — use an editor on SRV1
  and SCP it to flash) and run `configure replace` with it.
- *Symptoms:* IOS warns that the file is assumed to be a **complete** configuration; the `list` output shows it would remove
  almost everything, including the management interface.
- *Fix:* answer `no`. Merge partial files with `copy flash0:<file> running-config`; use `configure replace` only with full configs.

**Fault D — Wrong boot statement**

- *Break it:* `boot system flash0:does-not-exist.bin`, save.
- *Symptoms:* `show running-config | include boot` shows the bad line; on reload the router tries it, fails and falls back to the
  first valid image (on some platforms it ends in ROMMON). `show version` then reports an unexpected image file.
- *Fix:* `no boot system flash0:does-not-exist.bin`, add the verified image, save. Always `verify` and `dir` before reload.

## 12. Final Solution

| Control | R1 (IOS) | R2 (IOS XE) | SW1 |
|---|---|---|---|
| Archive path | `flash0:archive/$h` | `bootflash:archive/$h` | `flash0:archive/$h` |
| Rotation / triggers | 10, write-memory, 24 h | 10, write-memory, 24 h | 10, write-memory |
| Change logging | `log config` + syslog, `hidekeys` | same | same |
| Boot | `boot system flash0:<image>`, 0x2102 | `bootflash:packages.conf`, 0x2102 | default |
| File transfer | SCP server | SCP server | — |

Configs: [R1](configs/final/R1.cfg) · [R2](configs/final/R2.cfg) · [SW1](configs/final/SW1.cfg).

## 13. Lessons Learned

- Keep configuration history **on the device and off it**: local archive for fast rollback, SCP copies for disasters.
- `archive log config` + syslog answers "who changed what, when" without TACACS+ command accounting.
- `configure terminal revert timer` turns a lock-out into a five-minute outage; make it a habit for remote changes.
- `configure replace` = true rollback (adds and removes); `copy file running-config` = merge only.
- Verify every image hash before booting it; know whether the platform runs bundle or install mode before planning an upgrade.
- Licensing is part of the device state: record the licence summary before and after every change window.

### References

- Cisco — Configuration Replace and Configuration Rollback: <https://www.cisco.com/c/en/us/td/docs/ios-xml/ios/config-mgmt/configuration/xe-16/config-mgmt-xe-16-book/cm-config-rollback.html>
- Cisco — Configuration Change Notification and Logging: <https://www.cisco.com/c/en/us/td/docs/ios-xml/ios/config-mgmt/configuration/xe-16/config-mgmt-xe-16-book/cm-config-logger.html>
- Cisco — Smart Licensing Using Policy for Cisco Catalyst 8000V: <https://www.cisco.com/c/en/us/td/docs/routers/C8000V/Configuration/c8000v-installation-configuration-guide/m_smart_licensing_using_policy.html>
- Cisco — Software Installation (install mode) on IOS XE routers: <https://www.cisco.com/c/en/us/support/routers/catalyst-8000v-edge-software/products-installation-and-configuration-guides-list.html>

## 14. Cleanup and Reset

1. **Remove the archives** from each device: `delete /force /recursive flash0:archive` (R1, SW1) and
   `delete /force /recursive bootflash:archive` (R2); then `no archive` in global configuration.
2. **Undo boot changes** you tested: `no boot system flash0:does-not-exist.bin`; keep `config-register 0x2102`.
   Delete any test image you copied with SCP (`delete /force flash0:new-image.bin`).
3. **SRV1:** remove `/srv/backups/*` (they contain full device configurations), the `netbackup` user if it was created only
   for this lab, and the lab lines from the rsyslog and chrony configuration.
4. **Full reset:** `write erase` (and `delete flash0:vlan.dat` on SW1 if present), then `reload` without saving.
   On R2, `write erase` keeps the installed packages; nothing else is needed because no upgrade was performed.
5. **Emulator project:** delete the GNS3 project (GUI or the **Delete** button of `python3 tools/gns3_launcher.py`) or stop,
   wipe and delete the CML lab. Rebuild with `python3 tools/gns3_lab.py build <lab-dir> --server <url> --start --push-configs`.
