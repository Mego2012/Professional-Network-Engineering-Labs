# Module 15 — Device Management

**Scope:** Exam — CCNA 200-301 v1.1 (management-plane services from domains 2 and 4).

Running a network means knowing what each device is doing, what time it is, who changed
what, and how to recover a device when something breaks. This module covers neighbor
discovery (CDP/LLDP), syslog, SNMP (with SNMPv3 authPriv), NTP for management, remote
access methods, the IOS file system, the boot sequence, and configuration backup and
restore with TFTP, FTP and SCP.

Prerequisites: [Module 12 — IP Services](../12-ip-services-dhcp-dns-nat-ntp/README.md) (NTP basics)
and [Module 14 — Network Security Fundamentals](../14-network-security-fundamentals/README.md) (SSH, AAA).

## Learning Objectives

- Configure and verify CDP and LLDP, and decide where to disable them.
- Explain syslog severity levels and message format; send logs to a buffer, console and a syslog server with accurate timestamps.
- Compare SNMPv1/v2c/v3; configure SNMPv3 with authentication and privacy (authPriv) restricted by an ACL.
- Configure NTP clients/servers with authentication for consistent timestamps.
- Compare management access methods (console, Telnet, SSH, HTTP/HTTPS, TACACS+/RADIUS, cloud-managed).
- Navigate the IOS file system, explain the boot sequence and configuration register, and use `boot system`.
- Back up and restore configurations and images with TFTP, FTP and SCP; automate backups with `archive`.

## Exam Mapping

| Blueprint (CCNA 200-301 v1.1) | Covered in |
|---|---|
| 2.3 Configure and verify Layer 2 discovery protocols (CDP and LLDP) | CDP and LLDP, Lab 15-01 |
| 2.8 Describe network device management access (Telnet, SSH, HTTP, HTTPS, console, TACACS+/RADIUS, cloud managed) | Management access methods |
| 4.2 Configure and verify NTP operating in a client and server mode | NTP, Labs 15-01, 15-03 |
| 4.4 Explain the function of SNMP in network operations | SNMP, Labs 15-01, 15-03 |
| 4.5 Describe the use of syslog features including facilities and levels | Syslog, Labs 15-01, 15-02, 15-03 |
| 4.8 Configure network devices for remote access using SSH | Management access methods |
| 4.9 Describe the capabilities and functions of TFTP/FTP in the network | File transfer, backup and restore |

## Key Concepts

### CDP and LLDP

| | CDP | LLDP |
|---|---|---|
| Standard | Cisco proprietary | IEEE 802.1AB |
| Destination MAC | 01:00:0C:CC:CC:CC | 01:80:C2:00:00:0E |
| Default on Cisco IOS | **Enabled** globally and per interface | **Disabled** (`lldp run` to enable) |
| Timers (advertise / hold) | 60 s / 180 s | 30 s / 120 s |
| Information | Device ID, addresses, port ID, platform, capabilities, IOS version, native VLAN, duplex, VTP domain | Chassis ID, port ID, system name/description, capabilities, management address (TLVs) |
| Per-interface control | `no cdp enable` | `no lldp transmit` / `no lldp receive` |

Both run at Layer 2 and do not cross routers. They are invaluable for documenting and
troubleshooting physical topology, but they reveal model and software version to anyone
on the segment — disable them on Internet-facing and untrusted user ports (IP phones still
need CDP/LLDP-MED for voice VLAN discovery).

### Syslog

| Level | Keyword | Example |
|---|---|---|
| 0 | emergencies | System unusable |
| 1 | alerts | Immediate action needed (e.g. temperature) |
| 2 | critical | Critical condition (hardware failure) |
| 3 | errors | `%LINK-3-UPDOWN` |
| 4 | warnings | `%SYS-4-CONFIG_RESOLVE`, `%PORT_SECURITY-2-...` |
| 5 | notifications | `%LINEPROTO-5-UPDOWN`, `%SYS-5-CONFIG_I` |
| 6 | informational | ACL log hits, `%SEC-6-IPACCESSLOGP` |
| 7 | debugging | `debug` output |

Mnemonic: **E**very **A**wesome **C**isco **E**ngineer **W**ill **N**eed **I**ce-cream **D**aily.

Configuring a level sends that level **and all more severe (lower-numbered)** levels.
Message format: `seq: timestamp: %FACILITY-SEVERITY-MNEMONIC: description`, for example
`*Nov 28 10:15:02.115 UTC: %LINEPROTO-5-UPDOWN: Line protocol on Interface GigabitEthernet0/1, changed state to down`.

| Destination | Command | Default |
|---|---|---|
| Console | `logging console <level>` | debugging (7) |
| VTY sessions | `logging monitor <level>` + `terminal monitor` per session | debugging |
| RAM buffer | `logging buffered <size> <level>` | enabled, size platform-dependent |
| Syslog server (UDP 514) | `logging host <ip>` + `logging trap <level>` | informational (6) |

Syslog servers use **facilities** (local0–local7, default `local7` on IOS: `logging facility`) to
sort messages from different device groups.

### SNMP

```mermaid
sequenceDiagram
    participant M as NMS (manager) 10.0.99.100
    participant A as Agent on R1 (MIB)
    M->>A: GetRequest / GetBulk ifHCInOctets (UDP 161)
    A-->>M: Response
    M->>A: SetRequest (write, rarely used)
    A-->>M: Response
    A->>M: Trap / Inform linkDown (UDP 162)
    M-->>A: Inform acknowledgement (Informs only)
```

- **Manager** (NMS) polls **agents**; agents expose objects in the **MIB**, identified by
  **OIDs** (e.g. `1.3.6.1.2.1.1.5.0` = sysName).
- Messages: Get, GetNext, GetBulk (v2c+), Set, Trap (unacknowledged), Inform (acknowledged, v2c+).
- Ports: UDP 161 (agent), UDP 162 (traps/informs to manager).

| Version | Security | Notes |
|---|---|---|
| v1 | Community string in clear text | Legacy |
| v2c | Community string in clear text | 64-bit counters, GetBulk, Informs |
| v3 noAuthNoPriv | Username only | — |
| v3 authNoPriv | HMAC-SHA/MD5 authentication | Integrity, no encryption |
| v3 **authPriv** | Authentication + AES/DES encryption | Recommended |

SNMPv3 on IOS uses **views** (which OIDs), **groups** (security level + views + ACL) and
**users** (credentials, member of a group). SNMPv3 user credentials are stored in a local
engine database and do **not** appear in `show running-config`.

### NTP for management

Accurate, synchronized time makes logs from many devices comparable, keeps certificates
and Kerberos valid, and gives meaning to SNMP traps. Use at least two upstream sources in
production, authenticate them, and display timestamps with `service timestamps log datetime msec localtime show-timezone`.
See [Module 12](../12-ip-services-dhcp-dns-nat-ntp/README.md) for NTP fundamentals.

### Management access methods

| Method | Transport | Notes |
|---|---|---|
| Console | Serial (RJ-45/USB), 9600 8N1 | Out-of-band; physical security is essential |
| AUX | Serial via modem | Legacy out-of-band |
| Telnet | TCP 23 | Clear text — avoid |
| SSH | TCP 22 | Encrypted; v2 only |
| HTTP / HTTPS | TCP 80 / 443 | Web GUI, REST APIs (RESTCONF needs HTTPS) |
| TACACS+ / RADIUS | TCP 49 / UDP 1812-1813 | Central AAA for admin logins |
| Cloud-managed | HTTPS to cloud (e.g. Meraki dashboard) | Device calls home; no direct inbound management |

Out-of-band management (dedicated management network/port such as `GigabitEthernet0` on ISR4k)
keeps access available when the production network fails.

### IOS file system and boot sequence

| File system | Content |
|---|---|
| `flash:` (or `flash0:`, `bootflash:`) | IOS images, packages, saved files |
| `nvram:` | `startup-config` |
| `system:` | `running-config` (RAM) |
| `usbflash0:` | USB stick |
| `tftp:`, `ftp:`, `scp:`, `http(s):` | Network file systems |

Useful commands: `dir flash:`, `show file systems`, `show flash:`, `verify /md5 flash:<image>`,
`delete flash:<file>`, `show version` (image, uptime, config register, last reload reason).

```mermaid
flowchart LR
    POST["1. POST<br/>(ROM)"] --> BOOT["2. Bootstrap<br/>(ROM)"]
    BOOT --> FIND["3. Locate IOS<br/>config register + boot system<br/>default: first image in flash"]
    FIND --> LOAD["4. Load IOS<br/>into RAM"]
    LOAD --> CFG["5. Locate config<br/>startup-config in NVRAM<br/>(0x2142 ignores it)"]
    CFG --> RUN["running-config in RAM"]
```

- **Configuration register** `0x2102` = normal boot; `0x2142` = ignore startup-config (password
  recovery); change with `config-register 0x2102` or in ROMMON `confreg`.
- `boot system flash:<image>` lists images in order of preference; if none boots, the router
  tries the next statement, then ROMMON.
- If no startup-config exists, IOS enters the setup dialog.

### Backup and restore

| Protocol | Transport | Authentication | Encryption | Typical use |
|---|---|---|---|---|
| TFTP | UDP 69 | None | None | Quick lab/ZTP transfers |
| FTP | TCP 20/21 | Username/password (clear) | None | Larger files |
| SCP | TCP 22 (SSH) | SSH credentials | Yes | Production backups and image upgrades |

- `copy running-config tftp:` / `copy tftp: running-config` — copying **into** the running-config
  **merges** with the current configuration; it does not replace it.
- `configure replace flash:<file>` performs a true replacement (with rollback).
- `archive` automatically saves a copy on every `write memory` and/or periodically.

## Configuration Reference

### CDP and LLDP

```text
cdp run                              ! global (default on)
lldp run                             ! global (default off)
interface GigabitEthernet0/1
 description Internet / untrusted edge
 no cdp enable
 no lldp transmit
 no lldp receive
```

### Syslog

```text
service timestamps log datetime msec localtime show-timezone
service timestamps debug datetime msec localtime show-timezone
logging buffered 64000 informational
logging console warnings
logging monitor informational
logging trap informational
logging facility local6
logging source-interface GigabitEthernet0/0
logging host 10.0.99.100
```

### SNMPv3 authPriv

```text
ip access-list standard SNMP-MGR
 permit host 10.0.99.100
snmp-server view NMS-VIEW iso included
snmp-server group NMS-GROUP v3 priv read NMS-VIEW access SNMP-MGR
snmp-server user nmsuser NMS-GROUP v3 auth sha CHANGE_ME_LAB_ONLY priv aes 128 CHANGE_ME_LAB_ONLY
snmp-server host 10.0.99.100 version 3 priv nmsuser
snmp-server enable traps snmp linkdown linkup coldstart
snmp-server location HQ-Rack-A1
snmp-server contact noc@corp.example.com
```

(SNMPv2c for comparison only — avoid in production: `snmp-server community CHANGE_ME_LAB_ONLY RO SNMP-MGR`.)

### NTP client with authentication

```text
ntp authentication-key 1 md5 CHANGE_ME_LAB_ONLY
ntp trusted-key 1
ntp authenticate
ntp server 10.0.99.1 key 1
ntp source GigabitEthernet0/0
clock timezone UTC 0
```

### File transfer and backup

```text
ip tftp source-interface GigabitEthernet0/0
ip ftp source-interface GigabitEthernet0/0
ip scp server enable                 ! allows "scp R1:running-config ." from a workstation
!
archive
 path tftp://10.0.99.100/$h-config   ! $h = hostname, timestamp/sequence appended
 write-memory                        ! archive on every "write memory"
 time-period 1440                    ! and every 24 h
```

Exec-mode examples (not part of a config file):

```text
copy running-config startup-config
copy running-config tftp://10.0.99.100/R1-confg
copy scp://backup@10.0.99.100/R1-confg flash:R1-restore.cfg
configure replace flash:R1-restore.cfg list
dir flash:
show archive
```

## Verification Commands

| Command | What to look for |
|---|---|
| `show cdp neighbors [detail]` | Device ID, local/remote interface, capability, platform; detail adds IP and IOS version |
| `show lldp neighbors [detail]` | Same for LLDP; "Total entries displayed" |
| `show cdp interface` / `show lldp interface` | Which interfaces send/receive |
| `show logging` | Logging destinations and levels, buffer contents, "Trap logging: level informational, N message lines logged", host status |
| `show snmp user` | User, engine ID, auth protocol SHA, priv protocol AES128, group |
| `show snmp group` | Group NMS-GROUP, security model v3 priv, read view, access list |
| `show snmp host` | Notification host, UDP 162, security level priv |
| `show ntp associations`, `show ntp status` | Synchronized, stratum, reference |
| `show clock detail` | "Time source is NTP" |
| `show version` | Image file, uptime, config register 0x2102 |
| `show file systems`, `dir flash:` | Free space, images |
| `show archive` | Archived config files and the next file name |
| `show ip ssh`, `show users` | SSH v2, active sessions |

## Troubleshooting

| Symptom | Likely cause | Fix |
|---|---|---|
| No LLDP neighbors | LLDP disabled globally (default) or per interface | `lldp run`; check `show lldp interface` |
| CDP shows neighbor across a "routed" path | Neighbor is directly connected at L2 via an unmanaged switch | Expected — CDP never crosses a router |
| Syslog server receives nothing | `logging trap` level too low (e.g. errors), wrong source/ACL, UDP 514 blocked, server listening on TCP only | `show logging`, ping server from source interface |
| Timestamps differ across devices | NTP not synchronized; timestamps use uptime | Fix NTP; `service timestamps log datetime msec` |
| SNMPv3 manager times out | Wrong auth/priv protocol or password, ACL in group blocks manager, engine ID changed | `show snmp user`, `show snmp group`, check ACL |
| `copy ... tftp:` fails | TFTP server not running, wrong path/permissions, source interface unreachable | `ip tftp source-interface`, ping, check server root |
| Router boots to setup dialog after restart | Config register 0x2142 left from password recovery, or config not saved | `config-register 0x2102`, `copy run start` |
| Router boots ROMMON | Image deleted/corrupt or wrong `boot system` | `tftpdnld`/USB recovery, fix `boot system` |
| Restored config leaves old lines behind | `copy tftp: running-config` merges | `configure replace` |

## Knowledge Check

**Q1.** Which discovery protocol is enabled by default on Cisco IOS, and which is an IEEE standard?

<details><summary>Answer</summary>

CDP is enabled by default (Cisco proprietary). LLDP is IEEE 802.1AB and is disabled by default on most Cisco IOS devices.

</details>

**Q2.** With `logging trap warnings`, which severity levels reach the syslog server?

<details><summary>Answer</summary>

Levels 0–4: emergencies, alerts, critical, errors and warnings.

</details>

**Q3.** What severity is `%LINEPROTO-5-UPDOWN`?

<details><summary>Answer</summary>

5 — notifications.

</details>

**Q4.** Which SNMPv3 security level provides both authentication and encryption, and which IOS keyword selects it?

<details><summary>Answer</summary>

authPriv, selected with the `priv` keyword (e.g. `snmp-server group NMS-GROUP v3 priv`).

</details>

**Q5.** What is the difference between an SNMP trap and an inform?

<details><summary>Answer</summary>

Both are agent-initiated notifications to UDP 162. A trap is not acknowledged; an inform is acknowledged by the manager and retransmitted if not.

</details>

**Q6.** Which protocol would you use to copy a configuration backup securely, and on which port?

<details><summary>Answer</summary>

SCP, over SSH on TCP 22. TFTP (UDP 69) and FTP (TCP 21) send data in clear text.

</details>

**Q7.** What does configuration register 0x2142 do?

<details><summary>Answer</summary>

It makes the router ignore the startup-config in NVRAM at boot (used for password recovery). 0x2102 is the normal value.

</details>

**Q8.** Does `copy tftp: running-config` replace the running configuration?

<details><summary>Answer</summary>

No — it merges the file into the running configuration. Use `configure replace` for a full replacement.

</details>

**Q9.** Why disable CDP on an Internet-facing interface?

<details><summary>Answer</summary>

CDP advertises the platform, software version and addresses, which helps attackers with reconnaissance. It is only useful toward trusted neighbors.

</details>

**Q10.** Which command makes syslog messages show date and millisecond timestamps instead of uptime?

<details><summary>Answer</summary>

`service timestamps log datetime msec` (optionally `localtime show-timezone`).

</details>

## Labs

| Lab | Level | Purpose |
|---|---|---|
| [Lab 15-01 — Syslog, SNMPv3, NTP, CDP/LLDP and configuration backup](labs/ccna-lab-15-01-syslog-snmpv3-backup/README.md) | Fundamentals | Build the complete management-plane baseline for two routers and a switch |
| [Lab 15-02 — Configuration archive, safe rollback and IOS image lifecycle](labs/ccna-lab-15-02-config-archive-image-lifecycle/README.md) | Intermediate | Local archive with change logging, revert timer, `configure replace`, image/boot verification, licensing, SCP |
| [Lab 15-03 — Management-plane outage recovery](labs/ccna-lab-15-03-mgmt-plane-outage-recovery/README.md) | Advanced | Recover from six faults (SSH, VTY ACL, NTP key, syslog host, SNMP ACL, config register 0x2142) and document password recovery |
| [Lab 15-04 — SNMP polling, traps and informs](labs/ccna-lab-15-04-snmp-polling-traps-informs/README.md) | Intermediate | SNMPv3 views and polling from a Linux NMS, traps vs informs with retransmission, ifIndex persistence |
| [Lab 15-05 — TFTP, FTP and SCP transfer analysis](labs/ccna-lab-15-05-tftp-ftp-transfer-analysis/README.md) | Advanced | Capture and compare TFTP/FTP/SCP, fix source-interface and ephemeral-port filter faults, measure TFTP block-size throughput, verify MD5 |

Related automation: [Module 17 — Automation and Programmability](../17-automation-and-programmability/README.md).

### References

- RFC 5424 — The Syslog Protocol: <https://www.rfc-editor.org/rfc/rfc5424>
- RFC 3411 / 3414 — SNMP architecture and SNMPv3 USM: <https://www.rfc-editor.org/rfc/rfc3414>
- IEEE 802.1AB — LLDP: <https://standards.ieee.org/ieee/802.1AB/6047/>
- Cisco Network Management Configuration Guide (SNMP, syslog, CDP, LLDP): <https://www.cisco.com/c/en/us/td/docs/ios-xml/ios/snmp/configuration/xe-16/snmp-xe-16-book.html>
- Cisco Configuration Replace and Configuration Rollback: <https://www.cisco.com/c/en/us/td/docs/ios-xml/ios/config-mgmt/configuration/xe-16/config-mgmt-xe-16-book/cm-config-rollback.html>

## ملخص بالعربية

- **CDP وLLDP:** بروتوكولات اكتشاف على الطبقة الثانية. CDP خاص بـ Cisco ومفعّل افتراضياً، وLLDP معيار IEEE 802.1AB ويحتاج `lldp run`. يُفضّل تعطيلهما على الواجهات المواجهة للإنترنت لأنهما يكشفان نوع الجهاز وإصداره.
- **Syslog:** ثمانية مستويات من 0 (emergencies) إلى 7 (debugging). تحديد مستوى يرسل هذا المستوى وكل المستويات الأخطر منه. الوجهات: الكونسول، والذاكرة (buffer)، وجلسات VTY، وخادم Syslog على UDP 514 عبر `logging host` و`logging trap`.
- **SNMP:** المدير (NMS) يستعلم من الوكيل (Agent) على UDP 161، والوكيل يرسل Trap أو Inform على UDP 162. الإصداران v1 وv2c يرسلان الـ Community بنص واضح، أما v3 مع مستوى authPriv فيوفر المصادقة والتشفير. في IOS نستخدم view ثم group ثم user.
- **NTP:** ضروري لتوحيد أوقات السجلات والشهادات، ويُفضل مع المصادقة.
- **طرق الإدارة:** Console وSSH (بدلاً من Telnet) وHTTPS وTACACS+/RADIUS والإدارة السحابية.
- **نظام الملفات والإقلاع:** flash للصور، وNVRAM للـ startup-config، وRAM للـ running-config. سجل الإعداد 0x2102 للإقلاع العادي و0x2142 لتجاهل الإعدادات المحفوظة.
- **النسخ الاحتياطي:** TFTP (UDP 69 بدون أمان)، وFTP (TCP 21)، وSCP (عبر SSH ومشفّر). النسخ إلى running-config يدمج ولا يستبدل، و`archive` يحفظ نسخة تلقائياً.
