# Module 20 — Router Fundamentals: Hardware, Boot Process, IOS and Configuration Files

**Scope:** Supplementary — beyond the current exam blueprint

> This module supports CCNA 200-301 v1.1 objective **1.1.a (Routers)** and gives the
> router-specific depth that the blueprint assumes but does not list: hardware
> components, the boot sequence, the configuration register, configuration files
> and recovery. It is part of **Phase 2** of the
> [routing-before-switching learning path](../../docs/learning-path/NETWORKING-ROUTING-FIRST.md).

A router is the first device most network engineers configure by hand, and the
first one they break. This module explains what is inside a Cisco router, what it
does from power-on to a working prompt, how IOS and IOS XE organise commands and
configuration files, and how to back up, restore, harden and recover a router
without losing its configuration.

Prerequisites: [Module 01 — Network Fundamentals](../01-network-fundamentals/README.md)
and [Module 04 — IPv4 and IPv6 Addressing](../04-ipv4-and-ipv6-addressing/README.md).
Management-plane services (syslog, SNMP, NTP, archive) are covered in depth in
[Module 15 — Device Management](../15-device-management/README.md); this module
focuses on the router itself.

## Learning Objectives

After this module you will be able to:

- Explain what a router does and how it differs from a Layer 3 switch in forwarding hardware, interfaces and features.
- Name the hardware components of a router (CPU, RAM, NVRAM, flash, ROM) and say what each one stores.
- Describe the boot sequence step by step: POST, bootstrap, ROMMON, image selection and configuration loading.
- Decode the configuration register values `0x2102`, `0x2142` and `0x2100` and change them from IOS and from ROMMON.
- Explain the difference between IOS XE **bundle** mode and **install** mode at an overview level.
- Move between CLI modes, use context-sensitive help and filter `show` output.
- Explain running-config versus startup-config and choose correctly between `copy`, `configure replace` and `erase`.
- Back up and restore a configuration to a TFTP or SCP server.
- Configure interfaces and addressing, and verify them with `show ip interface brief`, `show interfaces`, `show version` and `show inventory`.
- Verify neighbours and cabling with CDP and LLDP.
- Apply a baseline hardening template (hostname, banner, scrypt secret, local user, SSH only, timeouts).
- Describe the password recovery procedure and its emulator-safe equivalent.

## Exam Mapping

| Blueprint item | Relationship to this module |
|---|---|
| CCNA 200-301 v1.1 **1.1.a** Routers | Supported directly: role of the router, hardware, boot process (Key Concepts) |
| CCNA 200-301 v1.1 **2.3** CDP and LLDP | Practised in Lab 20-01 and Lab 20-03 (neighbour and cabling verification) |
| CCNA 200-301 v1.1 **4.8** SSH remote access | Practised in Lab 20-01 (baseline hardening) and Lab 20-03 (SSH fault) |
| CCNA 200-301 v1.1 **4.9** TFTP/FTP | Practised in Lab 20-02 (backup and restore to a lab server) |
| CCNA 200-301 v1.1 **5.3** Local passwords | Hardening section and Lab 20-01 |
| Boot sequence, configuration register, ROMMON, IOS XE packaging, password recovery | **Supplementary — not on the current exam blueprint** |

> **CCNA v2.0 note:** Cisco announced that v2.0 of the exam goes live on
> 2027-02-03. Router operation remains foundation knowledge; confirm the final
> objective list on the official Cisco exam page before you book.

## Key Concepts

### What a router does

A router connects **different IP networks** and forwards packets between them by
looking up the destination address in its routing table. It also terminates the
boundaries that a switch does not: it separates broadcast domains, provides the
default gateway for hosts, and is usually where WAN links, NAT, VPNs and edge
security policies live.

Every router has three logical planes:

| Plane | Job | Examples |
|---|---|---|
| Control plane | Builds the forwarding tables | OSPF, RIP, BGP, ARP, static routes |
| Data (forwarding) plane | Moves transit packets | Longest-prefix lookup, rewrite of the Layer 2 header, TTL decrement |
| Management plane | Lets people and systems manage the device | SSH, SNMP, syslog, NTP, NETCONF/RESTCONF |

### Router versus Layer 3 switch

Both devices route IP packets, so the difference is in how and where they are used.

| Aspect | Router (for example ISR 1000/4000, Catalyst 8000 Edge) | Layer 3 switch (for example Catalyst 9300) |
|---|---|---|
| Forwarding | Software (CPU) or a programmable network processor (QuantumFlow Processor on ISR 4000/Catalyst 8000) | Fixed-function ASICs with TCAM lookups at line rate |
| Port density | A few Ethernet ports, modular WAN slots | 24–48 Ethernet ports plus uplinks |
| WAN interfaces | Serial, DSL, LTE/5G, SFP uplinks | Ethernet only |
| Typical features | NAT, IPsec/DMVPN, QoS shaping, voice gateway, full BGP tables, zone-based firewall | VLANs, SVIs, STP, PoE, access security; limited NAT and route scale (TCAM-bound) |
| Typical place | WAN edge, Internet edge, branch | Campus access, distribution and core |

Rule of thumb: route **between sites and to the Internet** with routers; route
**between VLANs inside a campus** with Layer 3 switches.

### Hardware components

| Component | Volatile? | What it holds | Commands that show it |
|---|---|---|---|
| CPU | — | Runs IOS processes: routing protocols, management, process-switched packets | `show processes cpu sorted`, `show version` |
| RAM (DRAM) | Yes | The running IOS, **running-config**, routing table, ARP/CEF tables, packet buffers | `show version` (memory line), `show memory statistics` |
| NVRAM | No | **startup-config**; on classic platforms also the configuration register value | `show startup-config`, `dir nvram:` |
| Flash (`flash:`, `flash0:`, `bootflash:`) | No | IOS / IOS XE images, packages, archived configs, licence files | `dir flash:`, `show flash:`, `show file systems` |
| ROM | No | POST, bootstrap program and **ROMMON** (ROM monitor) | `show version` ("ROM: ..." line) |
| USB / SD | No | Optional: image transfer and recovery | `dir usbflash0:` |

The name of the writable file system depends on the platform: `flash:` on most ISR G2
routers, `flash0:` on IOSv, `bootflash:` on IOS XE routers. Always check
`show file systems` before writing a file.

### Boot sequence

```mermaid
flowchart TD
    P["1. Power-on — POST<br/>(ROM: test CPU, memory, interfaces)"] --> B["2. Bootstrap loads<br/>from ROM"]
    B --> CR{"3. Read configuration register<br/>boot field (last hex digit)"}
    CR -- "0x0 (e.g. 0x2100)" --> RM["ROMMON prompt<br/>rommon 1 &gt;"]
    CR -- "0x2–0xF (e.g. 0x2102)" --> BS{"4. boot system commands<br/>in startup-config?"}
    BS -- "Yes" --> TRY["Try each boot system entry in order<br/>(flash, TFTP, ...)"]
    BS -- "No" --> FIRST["Load first valid image in flash"]
    TRY -- "All fail" --> FIRST
    FIRST -- "No valid image" --> RM
    TRY --> LOAD["5. Decompress IOS into RAM"]
    FIRST --> LOAD
    LOAD --> CFG{"6. Bit 6 (0x0040) set?<br/>e.g. 0x2142"}
    CFG -- "Yes — ignore NVRAM" --> SETUP["Setup dialog / blank config<br/>(startup-config still in NVRAM)"]
    CFG -- "No" --> NV{"startup-config present?"}
    NV -- "Yes" --> RUN["7. Copy startup-config into RAM<br/>= running-config"]
    NV -- "No" --> SETUP
```

1. **POST** — ROM code tests the hardware.
2. **Bootstrap** — a small program in ROM reads the configuration register.
3. **Boot field** — the last hex digit of the configuration register decides where
   to look for an operating system.
4. **Image selection** — with a boot field of 2–F the router follows the
   `boot system` statements in the startup-config in order; if there are none, or
   all fail, it loads the first valid image in flash. If no image is usable it stops
   in ROMMON.
5. **Load** — the image is decompressed into RAM.
6. **Configuration** — unless bit 6 says "ignore NVRAM", the startup-config is
   copied into RAM and becomes the running-config. With no startup-config the
   router offers the **System Configuration Dialog** (setup mode); IOS XE routers
   may also try Plug and Play / autoinstall.

### The configuration register

The configuration register is a 16-bit value written in hex. Only a few bits matter
in practice:

| Value | Meaning | Typical use |
|---|---|---|
| `0x2102` | Boot field 2 (use `boot system`/first image), Break disabled after boot, console 9600 baud, **read startup-config** | Normal factory default |
| `0x2142` | As `0x2102` plus bit 6 (`0x0040`): **ignore the startup-config** | Password recovery |
| `0x2100` | Boot field 0: stop in **ROMMON** | Image recovery, low-level diagnostics |
| `0x2101` | Boot field 1: boot the first image / boot helper (platform-dependent) | Rare; legacy platforms |

Change it from IOS (takes effect at the **next reload**):

```text
R1(config)# config-register 0x2102
R1# show version | include register
Configuration register is 0x2142 (will be 0x2102 at next reload)
```

Change it from ROMMON (classic ISR syntax):

```text
rommon 1 > confreg 0x2142
rommon 2 > reset
```

> **Never leave `0x2142` in place.** A router with `0x2142` boots with a blank
> configuration after every reload, even though the startup-config is still in NVRAM.
> This is one of the most common "the router lost its config" tickets.

### ROMMON

ROMMON is a minimal command shell in ROM. It cannot route traffic, but it can
change the configuration register, list and boot images, and on many platforms
download an image over TFTP (`tftpdnld` on ISR G2 with the variables `IP_ADDRESS`,
`IP_SUBNET_MASK`, `DEFAULT_GATEWAY`, `TFTP_SERVER`, `TFTP_FILE`) or boot from USB.
You reach ROMMON by setting boot field 0, when no image can be loaded, or by sending
a **Break** sequence on the console during the first seconds of boot (unless
`no service password-recovery` is configured).

### IOS image selection and IOS XE packaging

Classic IOS (ISR G2, IOSv) is a **single image file** (for example
`c2900-universalk9-mz.SPA.157-3.M.bin`). Use explicit `boot system` statements so a
second image left in flash is not loaded by accident:

```text
boot system flash:c2900-universalk9-mz.SPA.157-3.M8.bin   ! first choice
boot system flash:c2900-universalk9-mz.SPA.157-3.M4.bin   ! fallback
```

IOS XE (ISR 1000/4000, Catalyst 8000, Catalyst 9000 switches) runs on a Linux
kernel and can boot in two ways:

| Mode | Boots from | Characteristics |
|---|---|---|
| **Bundle** | The `.bin` file itself (`boot system bootflash:isr4300-universalk9.17.09.04a.SPA.bin`) | Simple, one file; packages are extracted into RAM at every boot, so boot is slower and uses more memory |
| **Install** | `bootflash:packages.conf`, a list of extracted `.pkg` files | Recommended by Cisco; faster boot, less RAM, supports SMUs (patches) and rollback; managed with `install add file ... activate commit` |

Check the mode from the boot variable (`show running-config | include boot system`,
`show bootvar` where supported) and, on Catalyst 9000 and recent IOS XE routers, from
`show version` ("Installation mode is INSTALL/BUNDLE"). CCNA candidates only need to
recognise the two modes; ENCOR covers upgrades.

### CLI modes and help

```mermaid
flowchart LR
    U["User EXEC<br/>R1&gt;"] -- "enable" --> P["Privileged EXEC<br/>R1#"]
    P -- "disable" --> U
    P -- "configure terminal" --> G["Global configuration<br/>R1(config)#"]
    G -- "interface Gi0/0" --> I["Interface<br/>R1(config-if)#"]
    G -- "router rip / router ospf 1" --> RT["Routing process<br/>R1(config-router)#"]
    G -- "line vty 0 4" --> L["Line<br/>R1(config-line)#"]
    I -- "exit" --> G
    I -- "end / Ctrl+Z" --> P
```

| Help and editing feature | Example | Result |
|---|---|---|
| List commands | `?` | Commands available in the current mode |
| Complete a word | `sh?` | `show  shutdown` ... words starting with `sh` |
| Next argument | `show ip ?` | Every keyword that can follow |
| Tab completion | `conf<Tab>` | `configure` |
| Abbreviation | `sh ip int br` | Accepted if unambiguous |
| Run EXEC from config | `do show ip interface brief` | Avoids leaving configuration mode |
| Filter output | `show running-config \| section line vty` | `include`, `exclude`, `begin`, `section` |
| Stop a running command | Ctrl+Shift+6 | Interrupts ping, traceroute or a DNS lookup |
| No paging | `terminal length 0` | Useful when capturing output |

Error messages: `% Invalid input detected at '^' marker` (typo or wrong mode),
`% Incomplete command`, `% Ambiguous command` (abbreviation too short).

### Running-config versus startup-config

| | running-config | startup-config |
|---|---|---|
| Location | RAM | NVRAM |
| Changes when | Immediately, with every configuration command | Only when you save |
| Survives reload | No | Yes |
| View | `show running-config` | `show startup-config` |

| Command | Effect |
|---|---|
| `copy running-config startup-config` (= `write memory`) | Saves RAM to NVRAM |
| `copy startup-config running-config` | **Merges** NVRAM into RAM; it does not remove lines |
| `copy tftp: running-config` | **Merges** a remote file into RAM |
| `configure replace flash0:file [list]` | **Replaces** the running-config with the file, removing anything not in it (needs the archive feature on some releases) |
| `erase startup-config` (= `write erase`) | Deletes the startup-config; the running-config is untouched until reload |
| `reload in 10` / `reload cancel` | Scheduled reload — a safety net for remote changes |
| `configure terminal revert timer 5` + `configure confirm` | Rolls back automatically unless you confirm (needs `archive path`) |

> **Merge trap:** after a reload with a blank configuration, `copy startup-config
> running-config` restores addresses, users and routing, but **interfaces stay
> administratively down**. A saved configuration does not contain `no shutdown`
> (it is the default and is not displayed), so nothing in the file brings the
> interfaces up. You must `no shutdown` them by hand.

### Backup and restore with TFTP and SCP

| Protocol | Transport | Authentication | Encryption | Use |
|---|---|---|---|---|
| TFTP | UDP 69 | None | None | Lab transfers, zero-touch provisioning, ROMMON recovery |
| FTP | TCP 21/20 | Username/password (clear text) | None | Legacy servers |
| SCP | TCP 22 (SSH) | SSH credentials | Yes | Production backups and image copies |

```text
copy running-config tftp://10.0.100.10/R1-confg            ! backup (router is TFTP client)
copy tftp://10.0.100.10/R1-confg flash0:R1-restore.cfg      ! stage the file locally first
configure replace flash0:R1-restore.cfg list               ! true replacement, shows what changes
copy running-config scp://backup@10.0.100.10/R1-confg      ! encrypted; prompts for the password
```

The router can also be an SCP **server** (`ip scp server enable`, which needs
`aaa new-model` with `aaa authorization exec`), so a backup server can pull files
with `scp`.

### Interfaces and addressing basics

```text
interface GigabitEthernet0/0
 description P2P to R2 Gi0/0
 ip address 10.255.12.1 255.255.255.252
 ipv6 address 2001:db8:ffff:12::1/64
 no shutdown
```

Router interfaces are **shut down by default** (switch ports are not). IPv6
forwarding also needs `ipv6 unicast-routing`.

| `show ip interface brief` Status / Protocol | Meaning | Typical cause |
|---|---|---|
| up / up | Working | — |
| administratively down / down | Shut down by configuration | Missing `no shutdown` |
| down / down | No physical signal | Cable unplugged, far end shut, wrong port |
| up / down | Layer 1 fine, Layer 2 failing | Encapsulation or keepalive mismatch (serial), err-disabled far end |

`show interfaces` adds MTU, bandwidth, duplex/speed, input/output rates and error
counters (CRC, runts, giants, input errors, output drops). `show ip interface`
shows ACLs, helper addresses and other per-interface IP features.

### Neighbour discovery with CDP and LLDP

| | CDP | LLDP |
|---|---|---|
| Standard | Cisco proprietary | IEEE 802.1AB |
| Default on Cisco IOS routers | Enabled | **Disabled** (`lldp run` enables it) |
| Timers | 60 s advertisements, 180 s holdtime | 30 s advertisements, 120 s holdtime |
| Global disable | `no cdp run` | `no lldp run` |
| Per interface | `no cdp enable` | `no lldp transmit` / `no lldp receive` |

`show cdp neighbors` answers "which device and port is this cable plugged into?" —
the fastest way to catch a cabling error. `show cdp neighbors detail` and
`show lldp neighbors detail` add the neighbour's IP address, platform and software
version. Both protocols leak inventory information, so disable them on interfaces
facing the Internet or untrusted users.

### Identity and inventory: show version and show inventory

`show version` answers most "what is this box?" questions in one screen:

| Line | Tells you |
|---|---|
| `Cisco IOS Software, ... Version 15.9(3)M...` | Software train and release |
| `ROM: Bootstrap program is ...` | ROM / ROMMON version |
| `R1 uptime is ...` / `System returned to ROM by ...` | Last reload and why (`reload`, `power-on`, crash) |
| `System image file is "flash0:/vios-adventerprisek9-m"` | Which image actually booted |
| `... bytes of memory` | RAM installed |
| `... bytes of non-volatile configuration memory` / `... flash` | NVRAM and flash sizes |
| `Configuration register is 0x2102` | Current value (and the next-reload value if changed) |

`show inventory` lists every field-replaceable unit with its product ID (PID),
version ID (VID) and serial number (SN) — what you quote to Cisco TAC or put in an
asset register. `show license summary` (IOS XE) or `show license` (IOS 15)
shows the feature licences.

### Baseline hardening

| Control | Command(s) | Why |
|---|---|---|
| Identity | `hostname R1` | Prompts, logs and SSH keys depend on it |
| No DNS lookup on typos | `no ip domain-lookup` | A mistyped command is not resolved as a host name |
| Legal banner | `banner motd #...#` | Warns unauthorised users; often a legal requirement |
| Privileged secret | `enable algorithm-type scrypt secret CHANGE_ME_LAB_ONLY` | Type 9 (scrypt) hash; never `enable password` |
| Local user | `username netadmin privilege 15 algorithm-type scrypt secret CHANGE_ME_LAB_ONLY` | Per-person accountability |
| Minimum length | `security passwords min-length 10` | Rejects short passwords |
| Login throttling | `login block-for 120 attempts 3 within 60` | Slows brute-force attempts |
| SSH only | `ip domain-name lab.example.com`, `crypto key generate rsa modulus 2048` (EXEC-like, run once), `ip ssh version 2`, `line vty 0 4` → `login local`, `transport input ssh` | Encrypted management; Telnet disabled |
| Idle timeout | `exec-timeout 10 0` on console and VTY | Closes forgotten sessions |
| Obfuscate type 7 | `service password-encryption` | Hides any remaining type 7 strings from shoulder-surfing (not real encryption) |
| Unused services | `no ip http server`, `no ip http secure-server` | Smaller attack surface |

### Password recovery

The procedure relies on the configuration register, so it needs **physical console
access** — which is why physical security matters.

```mermaid
sequenceDiagram
    participant Eng as Engineer (console)
    participant RM as ROMMON
    participant IOS as IOS
    Eng->>IOS: Power-cycle the router
    Eng->>RM: Send Break within the first 60 s
    Eng->>RM: confreg 0x2142
    Eng->>RM: reset
    RM->>IOS: Boot, ignoring startup-config
    Eng->>IOS: Answer "no" to the setup dialog, enable
    Eng->>IOS: copy startup-config running-config
    Eng->>IOS: Set new enable secret and user secrets
    Eng->>IOS: no shutdown on the interfaces in use
    Eng->>IOS: config-register 0x2102
    Eng->>IOS: copy running-config startup-config
```

Points to remember:

- The startup-config is never deleted by the procedure; only the **boot** ignores it.
- Copy startup **to** running, never the reverse, or you overwrite the saved
  configuration with a blank one.
- Re-enable interfaces (see the merge trap above) and restore `0x2102`.
- `no service password-recovery` blocks the Break-to-ROMMON path; recovery is then
  only possible by agreeing to **erase** the configuration. Use it on devices in
  physically insecure locations, and keep an offline backup.
- Emulators (IOSv, IOL) have no real ROMMON Break. In labs, simulate the state that
  ROMMON would create by setting `config-register 0x2142` from IOS and reloading
  (Lab 20-03 does this).

## Configuration Reference

### Initial router baseline (IOSv 15.9)

```text
hostname R1
no ip domain-lookup
ip domain-name lab.example.com
service password-encryption
service timestamps log datetime msec
security passwords min-length 10
enable algorithm-type scrypt secret CHANGE_ME_LAB_ONLY
username netadmin privilege 15 algorithm-type scrypt secret CHANGE_ME_LAB_ONLY
login block-for 120 attempts 3 within 60
banner motd #Authorized access only - lab device R1#
!
ip ssh version 2
no ip http server
no ip http secure-server
lldp run                                ! CDP is already on; LLDP is off by default on routers
!
interface GigabitEthernet0/0
 description P2P to R2 Gi0/0
 ip address 10.255.12.1 255.255.255.252
 no shutdown
!
line con 0
 exec-timeout 10 0
 logging synchronous
 login local
line vty 0 4
 exec-timeout 10 0
 login local
 transport input ssh
!
! In EXEC mode, once (keys are stored outside the text config):
! R1(config)# crypto key generate rsa modulus 2048
```

### Boot and configuration register

```text
boot system flash0:vios-adventerprisek9-m     ! explicit image; use the name from show version
config-register 0x2102                        ! normal boot, read startup-config
```

### Saving, backing up and restoring

```text
copy running-config startup-config
copy running-config flash0:R1-baseline.cfg
copy running-config tftp://10.0.100.10/R1-confg
copy tftp://10.0.100.10/R1-confg flash0:R1-restore.cfg
configure replace flash0:R1-restore.cfg list
!
archive
 path flash0:archive/$h                       ! mkdir flash0:archive first
 maximum 5
 write-memory
!
configure terminal revert timer 5             ! auto-rollback in 5 min unless...
configure confirm                             ! ...you confirm the change
```

### CDP and LLDP

```text
cdp run                                       ! default
lldp run
interface GigabitEthernet0/3
 no cdp enable                                ! e.g. Internet-facing interface
 no lldp transmit
 no lldp receive
```

## Verification Commands

| Command | What to look for |
|---|---|
| `show version` | Software release, uptime and reload reason, image file that booted, RAM/NVRAM/flash sizes, **configuration register** (and "will be ... at next reload") |
| `show inventory` | PID, VID and serial number of chassis and modules |
| `show file systems` / `dir flash0:` | Name of the writable file system, free space, images and backup files |
| `show running-config` / `show startup-config` | Whether the change is saved; `startup-config is not present` means NVRAM is empty |
| `show ip interface brief` | Address and Status/Protocol of every interface |
| `show interfaces GigabitEthernet0/0` | MTU, bandwidth, duplex, error counters, last input/output |
| `show cdp neighbors [detail]` | Neighbour hostname, local and remote port, platform, IP address |
| `show lldp neighbors [detail]` | Same for multi-vendor neighbours |
| `show ip ssh` / `show ssh` | SSH version enabled and active sessions |
| `show users` | Who is logged in on console and VTY lines |
| `show archive` | Archive path and the archived configuration files |
| `show bootvar` (platform-dependent) | BOOT variable and configuration register on IOS XE |

## Troubleshooting

```mermaid
flowchart TD
    A["Router problem after a reload"] --> B{"Prompt reached?"}
    B -- "rommon &gt;" --> C{"show version not available —<br/>check: confreg value, dir flash:"}
    C --> C1["Boot field 0 → confreg 0x2102, reset;<br/>no image → tftpdnld / USB"]
    B -- "Setup dialog" --> D{"show version:<br/>config register?"}
    D -- "0x2142" --> D1["copy startup-config running-config,<br/>no shutdown, config-register 0x2102, save"]
    D -- "0x2102" --> D2{"show startup-config"}
    D2 -- "not present" --> D3["Config never saved or erased:<br/>restore from backup (flash, TFTP, SCP)"]
    B -- "Normal prompt" --> E{"show ip interface brief"}
    E -- "admin down" --> E1["no shutdown (merge trap?)"]
    E -- "down/down" --> E2["show cdp neighbors: wrong port or cable"]
    E -- "up/up" --> F["Addressing, routing, ACLs — Modules 04, 09, 13"]
```

| Symptom | Likely cause | Check / fix |
|---|---|---|
| Router boots to the setup dialog every time | Config register `0x2142` left from recovery | `show version`; `config-register 0x2102`, save, reload |
| Setup dialog once, after maintenance | Running-config was never saved, or `write erase` was run | `show startup-config`; restore from `flash0:`/TFTP/SCP backup |
| `rommon 1 >` after reload | Boot field 0, or no valid image (deleted, wrong `boot system`) | `confreg`, `dir flash:`, `boot flash:<image>`; fix `boot system` |
| Interfaces down after recovery | `copy start run` merges; `no shutdown` is not in the saved file | `show ip interface brief`, `no shutdown` |
| SSH refused | No RSA keys (needs hostname and `ip domain-name`), `transport input telnet`, no local user | `show ip ssh`, `show running-config \| section vty` |
| `% Invalid input` on a config line | Wrong mode, typo or feature not in this image | `?` help, `show version` (feature set) |
| `copy ... tftp:` times out | Server not running, no route back, wrong source interface | Ping the server, `ip tftp source-interface`, server logs |
| Wrong neighbour on a port | Cabling error | `show cdp neighbors`, `show lldp neighbors` |
| Typing a wrong command freezes the CLI | DNS lookup on a mistyped word | Ctrl+Shift+6, then `no ip domain-lookup` |

### Common mistakes

- Saving with `copy startup-config running-config` when you meant the opposite —
  the arrow always points **from source to destination**.
- Forgetting that `copy ... running-config` merges and leaves old lines behind.
- Leaving `0x2142` after a password recovery.
- Configuring `crypto key generate rsa` before `hostname` and `ip domain-name`.
- Using `enable password` (reversible) instead of `enable secret` with scrypt.
- Writing to `flash:` on a platform whose file system is `flash0:` or `bootflash:`.
- Disabling CDP everywhere and losing the quickest cabling check — disable it only where needed.

## Knowledge Check

**Q1.** Which memory holds the running-config, and which holds the startup-config?

<details><summary>Answer</summary>

The running-config is in RAM (lost at reload); the startup-config is in NVRAM (survives reload).

</details>

**Q2.** What does configuration register `0x2142` change compared with `0x2102`?

<details><summary>Answer</summary>

Bit 6 (`0x0040`) is set, so the router ignores the contents of NVRAM at boot. The startup-config is still stored; it is just not loaded. Used for password recovery.

</details>

**Q3.** A router shows `Configuration register is 0x2142 (will be 0x2102 at next reload)`. What happened?

<details><summary>Answer</summary>

Someone has already entered `config-register 0x2102` but the router has not been reloaded since. The new value takes effect at the next boot.

</details>

**Q4.** After password recovery you run `copy startup-config running-config` and all interfaces are administratively down. Why?

<details><summary>Answer</summary>

The copy merges the saved configuration into a blank running-config. A saved configuration does not contain `no shutdown` because it is the default state for an enabled interface, so the interfaces keep the "shutdown" state of the blank configuration. Enable them manually.

</details>

**Q5.** In which order does a router with boot field 2 look for an IOS image?

<details><summary>Answer</summary>

It tries each `boot system` command in the startup-config in order; if there are none or all fail, it loads the first valid image in flash; if that fails it stops in ROMMON.

</details>

**Q6.** What is the difference between IOS XE bundle mode and install mode?

<details><summary>Answer</summary>

Bundle mode boots directly from the `.bin` file and extracts packages into RAM at every boot. Install mode boots from `packages.conf`, which points to packages already extracted in flash: it boots faster, uses less memory and supports SMUs and `install` rollback. Cisco recommends install mode.

</details>

**Q7.** Does `copy tftp://10.0.100.10/R1-confg running-config` remove commands that are not in the file?

<details><summary>Answer</summary>

No. It merges the file into the running-config. To get exactly the file's contents, use `configure replace`.

</details>

**Q8.** Which discovery protocol is enabled by default on a Cisco IOS router, and how do you enable the other?

<details><summary>Answer</summary>

CDP is enabled by default. LLDP is disabled on routers by default and is enabled globally with `lldp run`.

</details>

**Q9.** `crypto key generate rsa` fails with `% Please define a domain-name first`. What else is required before SSH works?

<details><summary>Answer</summary>

`ip domain-name` (and a non-default hostname), then the RSA keys, `ip ssh version 2`, a local user (or AAA) with `login local` on the VTY lines, and `transport input ssh`.

</details>

**Q10.** What does `no service password-recovery` do, and what is the trade-off?

<details><summary>Answer</summary>

It prevents entering ROMMON with Break to bypass the configuration. Recovery is still possible, but only by agreeing to erase the startup-config, so the configuration is protected from someone with console access. The trade-off is that a lost password means rebuilding the device from a backup.

</details>

**Q11.** Name two ways a Layer 3 switch differs from a router.

<details><summary>Answer</summary>

It forwards in ASIC/TCAM hardware at line rate with high Ethernet port density, but typically lacks WAN interfaces and has limited NAT, VPN and route-table scale compared with a router.

</details>

## Labs

| Lab | Level | Purpose | Difficulty |
|---|---|---|---|
| [ccna-lab-20-01-initial-router-setup](labs/ccna-lab-20-01-initial-router-setup/README.md) | Fundamentals | Initial setup of two routers from a blank configuration: CLI modes, addressing, hardening, SSH, CDP/LLDP, `show version`/`show inventory`, saving | Beginner |
| [ccna-lab-20-02-config-backup-restore-rollback](labs/ccna-lab-20-02-config-backup-restore-rollback/README.md) | Intermediate | Configuration management with a lab server: local and remote archive, TFTP and SCP backup/restore, `configure replace`, revert timer | Intermediate |
| [ccna-lab-20-03-boot-and-recovery-faults](labs/ccna-lab-20-03-boot-and-recovery-faults/README.md) | Advanced | Boot and recovery fault hunt: config register `0x2142`, erased startup-config, cabling/interface faults, SSH failure, emulator-safe password recovery | Advanced |

Related: [Module 15 — Device Management](../15-device-management/README.md) (syslog, SNMP, NTP, archive);
[Module 09 — Static Routing](../09-static-routing/README.md) (the static routes used in the labs).

### References

- Cisco IOS Configuration Fundamentals Configuration Guide: <https://www.cisco.com/c/en/us/td/docs/ios-xml/ios/fundamentals/configuration/15mt/fundamentals-15-mt-book.html>
- Cisco — Password Recovery Procedures (index by platform): <https://www.cisco.com/c/en/us/support/docs/ios-nx-os-software/ios-software-releases-121-mainline/6130-index.html>
- Cisco — Configuration Replace and Configuration Rollback: <https://www.cisco.com/c/en/us/td/docs/ios-xml/ios/config-mgmt/configuration/xe-16/config-mgmt-xe-16-book/cm-config-rollback.html>
- Cisco CCNA 200-301 exam topics: <https://learningnetwork.cisco.com/s/ccna-exam-topics>

## ملخص بالعربية

الراوتر يربط بين شبكات IP مختلفة ويوجّه الحزم بناءً على جدول التوجيه، وهو عادةً مكان
وصلات WAN وNAT وVPN. يختلف عن سويتش الطبقة الثالثة بأن الأخير يوجّه بسرعة عالية عبر
شرائح ASIC وعدد منافذ Ethernet كبير، بينما يقدّم الراوتر ميزات حافة الشبكة.

- **مكوّنات العتاد:** الـ RAM تحمل نظام IOS العامل والـ running-config وجداول التوجيه (تُفقد عند إعادة التشغيل)، والـ NVRAM تحمل الـ startup-config، والـ flash تحمل صور IOS، والـ ROM تحمل برنامج POST والـ bootstrap والـ ROMMON.
- **تسلسل الإقلاع:** فحص POST، ثم الـ bootstrap يقرأ سجل الإعداد (configuration register)، ثم يبحث عن الصورة عبر أوامر `boot system` أو أول صورة صالحة في الـ flash، ثم يحمّل الـ startup-config إلى الـ RAM.
- **سجل الإعداد:** القيمة `0x2102` للإقلاع العادي، و`0x2142` لتجاهل الإعدادات المحفوظة (لاستعادة كلمة المرور)، و`0x2100` للدخول إلى ROMMON. التغيير يسري عند إعادة التشغيل التالية.
- **IOS XE:** وضع Bundle يقلع من ملف `.bin` واحد، ووضع Install يقلع من `packages.conf` وهو الموصى به.
- **ملفات الإعداد:** الأمر `copy running-config startup-config` يحفظ، والنسخ إلى الـ running-config يدمج ولا يستبدل، أما `configure replace` فيستبدل فعلياً. احفظ نسخاً احتياطية عبر TFTP أو SCP (المشفّر).
- **CDP وLLDP:** الأمر `show cdp neighbors` أسرع طريقة لاكتشاف أخطاء التوصيل. الـ LLDP معطّل افتراضياً على الراوتر ويُفعّل بـ `lldp run`.
- **التحصين الأساسي:** اسم الجهاز، ولافتة تحذير، و`enable secret` بخوارزمية scrypt، ومستخدم محلي، وSSH فقط على خطوط VTY، ومهلة خمول.
- **استعادة كلمة المرور:** الدخول إلى ROMMON عبر Break، ثم `confreg 0x2142`، ثم نسخ الـ startup إلى الـ running، وتغيير كلمات المرور، وتفعيل الواجهات بـ `no shutdown`، وإعادة السجل إلى `0x2102` والحفظ. في المحاكيات نستخدم `config-register 0x2142` من داخل IOS بدلاً من Break.
