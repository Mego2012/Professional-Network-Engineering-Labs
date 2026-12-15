# Lab 20-01 — Initial Router Setup and Verification

| Item | Value |
|---|---|
| Lab ID | `ccna-lab-20-01-initial-router-setup` |
| Track / Module | CCNA — [20 Router Fundamentals](../../README.md) (supplementary) |
| Level | 1 Fundamentals |
| Difficulty | Beginner |
| Estimated time | 75 minutes |
| Platforms | Packet Tracer, GNS3, EVE-NG, CML |
| Requirements | Cisco IOSv 15.9 (CML reference image; CML-Free uses IOL-XE), VPCS (free); or Packet Tracer 8.x (free). 4 nodes — fits CML-Free |
| Exam mapping | Supplementary — supports CCNA 200-301 v1.1 1.1.a; practises 2.3, 4.8, 5.3 |
| Validation status | Static review — configurations checked by `tools/lint_configs.py`, not executed on an emulator |

## 1. Objective

- Move confidently between user EXEC, privileged EXEC, global and interface configuration modes, and use `?`, Tab completion and output filters.
- Identify a router's software, image, memory, configuration register and hardware with `show version`, `show inventory` and `show file systems`.
- Address router interfaces and bring them up, then read `show ip interface brief` and `show interfaces`.
- Apply a hardening baseline: hostname, banner, scrypt enable secret, local user, password policy, login throttling and SSH-only VTY access.
- Verify the physical topology with CDP and LLDP.
- Save the configuration and prove that it survives a reload.

## 2. Scenario

A small company has received two new routers for its two offices, which are joined
by a direct fibre link. Before the routers go into the racks, you prepare them on
the bench: record what hardware and software arrived, give each router an identity
and addresses, lock down management access so only SSH with a named account works,
and confirm with neighbour discovery that the cables are plugged into the ports in
the design. The routers must keep their configuration after a power cut.

## 3. Required Devices

| Device | Role | GNS3 / EVE-NG / CML image | Packet Tracer model | Qty |
|---|---|---|---|---|
| R1, R2 | Office routers | Cisco IOSv 15.9 (CML-Free: IOL-XE) | ISR4331 or 2911 | 2 |
| PC1, PC2 | Test hosts | VPCS or Alpine Linux (CML) | PC-PT | 2 |

Licensing and images: IOSv is a CML reference-platform image; GNS3 and EVE-NG need a
legally obtained image. CML-Free (5 nodes) runs this lab with IOL-XE through
`python3 tools/cml_lab.py export ... --profile free`, which renames `GigabitEthernet0/N`
to `EthernetX/Y`. VPCS is free. Packet Tracer 8.x is free with a Networking Academy
account.

> **Platform notes:** IOSv's writable file system is `flash0:`; IOL uses `unix:` and
> stores its configuration in a file per node; ISR routers use `flash:` (ISR G2) or
> `bootflash:` (IOS XE). `show inventory` on IOSv and IOL shows virtual PIDs rather
> than a real chassis. Packet Tracer ISR4331 interfaces are `Gi0/0/0`–`Gi0/0/2`;
> map `Gi0/0` → `Gi0/0/0` and `Gi0/1` → `Gi0/0/1`. Some Packet Tracer models do not
> accept `algorithm-type scrypt`; use `enable secret CHANGE_ME_LAB_ONLY` there.

## 4. Topology

```mermaid
flowchart LR
    PC1["PC1<br/>10.0.10.10/24"] -- "eth0 — Gi0/1 .1<br/>10.0.10.0/24" --- R1["R1<br/>Lo0 10.0.0.1/32"]
    R1 -- "Gi0/0 .1 — 10.255.12.0/30 — Gi0/0 .2" --- R2["R2<br/>Lo0 10.0.0.2/32"]
    R2 -- "Gi0/1 .1 — eth0<br/>10.0.20.0/24" --- PC2["PC2<br/>10.0.20.10/24"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | IPv6 | Description |
|---|---|---|---|---|
| R1 | Loopback0 | 10.0.0.1/32 | — | Management / identity |
| R1 | Gi0/0 | 10.255.12.1/30 | — | P2P to R2 Gi0/0 |
| R1 | Gi0/1 | 10.0.10.1/24 | — | LAN PC1 |
| R1 | Gi0/2, Gi0/3 | — | — | Unused, shut down |
| R2 | Loopback0 | 10.0.0.2/32 | — | Management / identity |
| R2 | Gi0/0 | 10.255.12.2/30 | — | P2P to R1 Gi0/0 |
| R2 | Gi0/1 | 10.0.20.1/24 | — | LAN PC2 |
| R2 | Gi0/2, Gi0/3 | — | — | Unused, shut down |
| PC1 | eth0 | 10.0.10.10/24, GW 10.0.10.1 | — | Test host |
| PC2 | eth0 | 10.0.20.10/24, GW 10.0.20.1 | — | Test host |

IPv6 is not used here; dual-stack addressing is practised in Module 04 and Lab 21-02.

## 6. VLAN Table

Not applicable — the lab has no switches; every router port is a routed interface.

## 7. Configuration Files

| Device | Final solution |
|---|---|
| R1 | [configs/final/R1.cfg](configs/final/R1.cfg) |
| R2 | [configs/final/R2.cfg](configs/final/R2.cfg) |

Machine-readable topology: [lab.yaml](lab.yaml). Start both routers with **no
configuration**: answer `no` to the setup dialog. Type the commands rather than
pasting the final files — the point of this lab is to learn the CLI.

## 8. Implementation Steps

**Task 1 — Explore the CLI before configuring anything.** On R1:

```text
Router> ?
Router> enable
Router# show ?
Router# show ip ?
Router# sh ip int br
Router# configure terminal
Router(config)# interface GigabitEthernet0/0
Router(config-if)# do show ip interface brief
Router(config-if)# end
Router# show running-config | section interface GigabitEthernet0/0
```

Notice how the prompt changes with each mode, that `do` runs an EXEC command from
configuration mode, and that `| section` shows one block. Type a nonsense word such as
`shwo` at the `#` prompt: the router tries to resolve it as a host name and appears to
hang. Press Ctrl+Shift+6 to abort — Task 3 fixes this permanently.

**Task 2 — Record what the router is.** Before changing anything, capture:

```text
Router# show version
Router# show inventory
Router# show file systems
Router# dir flash0:
```

Write down the IOS release, the image file name, RAM, the configuration register and
the writable file system. On IOSv you should see `Configuration register is 0x0` or
`0x2102` depending on the image build and `flash0:` as the writable file system.

**Task 3 — Identity and basic protection (R1 shown; repeat on R2 with its values).**

```text
configure terminal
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
```

`security passwords min-length` applies to secrets configured **after** it, so enter
it first. In a real deployment replace `CHANGE_ME_LAB_ONLY` with a unique secret from
your password manager; the academy uses the placeholder everywhere.

**Task 4 — Interfaces and addressing.**

```text
interface Loopback0
 description Management and router identity
 ip address 10.0.0.1 255.255.255.255
interface GigabitEthernet0/0
 description P2P to R2 Gi0/0
 ip address 10.255.12.1 255.255.255.252
 no shutdown
interface GigabitEthernet0/1
 description LAN 10.0.10.0/24 (PC1)
 ip address 10.0.10.1 255.255.255.0
 no shutdown
interface range GigabitEthernet0/2 - 3
 description UNUSED
 shutdown
```

Router interfaces are shut down by default; switch ports are not. Shutting down
unused ports explicitly documents intent.

**Task 5 — SSH-only management.**

```text
crypto key generate rsa modulus 2048
ip ssh version 2
no ip http server
no ip http secure-server
line con 0
 exec-timeout 10 0
 logging synchronous
 login local
line vty 0 4
 exec-timeout 10 0
 login local
 transport input ssh
```

`crypto key generate rsa` needs the hostname and domain name from Task 3. The keys are
stored outside the text configuration, which is why the final `.cfg` files only
mention them in a comment.

**Task 6 — Reachability between the offices.** Add one static route per remote
prefix (static routing is explained in [Module 09](../../../09-static-routing/README.md)):

```text
R1(config)# ip route 10.0.20.0 255.255.255.0 10.255.12.2
R1(config)# ip route 10.0.0.2 255.255.255.255 10.255.12.2
R2(config)# ip route 10.0.10.0 255.255.255.0 10.255.12.1
R2(config)# ip route 10.0.0.1 255.255.255.255 10.255.12.1
```

Configure the hosts: VPCS `ip 10.0.10.10/24 10.0.10.1` and `ip 10.0.20.10/24 10.0.20.1`.

**Task 7 — Neighbour discovery.** CDP is already running. Enable LLDP on both routers
and wait about 30 seconds:

```text
lldp run
```

**Task 8 — Save and prove it.**

```text
R1# copy running-config startup-config
R1# show startup-config | include hostname|banner
R1# reload
```

After the reload, log in as `netadmin` and confirm the configuration is intact.

## 9. Verification

| Command | Device | What it proves |
|---|---|---|
| `show version` | R1 | Release, image file, uptime and "System returned to ROM by reload" after Task 8, configuration register `0x2102` |
| `show inventory` | R1 | Product ID and serial number of the (virtual) chassis |
| `show ip interface brief` | both | Gi0/0, Gi0/1 and Lo0 up/up with the right addresses; Gi0/2–0/3 administratively down |
| `show interfaces GigabitEthernet0/0` | R1 | Line protocol up, MTU 1500, no input errors |
| `show cdp neighbors` | both | The neighbour is on Gi0/0 and its port is also Gi0/0 — cabling matches the design |
| `show lldp neighbors` | both | Same answer from the standards-based protocol |
| `show ip ssh` | both | "SSH Enabled - version 2.0" |
| `ssh -l netadmin 10.0.0.2` | R1 | SSH from R1 to R2's loopback works; `telnet 10.0.0.2` is refused |
| `show users` | R2 | The `netadmin` session on a VTY line |
| PC1 `ping 10.0.20.10` | PC1 | End-to-end forwarding through both routers |
| `show running-config \| include secret` | R1 | Secrets appear only as `secret 9 $9$...` hashes |

## 10. Expected Output

Representative output (version strings, serial numbers and timers will differ):

```text
R1# show version
Cisco IOS Software, IOSv Software (VIOS-ADVENTERPRISEK9-M), Version 15.9(3)M6, RELEASE SOFTWARE (fc1)
...
ROM: Bootstrap program is IOSv

R1 uptime is 2 minutes
System returned to ROM by reload
System image file is "flash0:/vios-adventerprisek9-m"
...
Cisco IOSv (revision 1.0) with  with 460137K/62464K bytes of memory.
4 Gigabit Ethernet interfaces
DRAM configuration is 72 bits wide with parity disabled.
256K bytes of non-volatile configuration memory.
2097152K bytes of ATA System CompactFlash 0 (Read/Write)
...
Configuration register is 0x2102
```

On some IOSv builds the last line reads `Configuration register is 0x0`; physical ISRs
ship with `0x2102`.

```text
R1# show inventory
NAME: "IOSv", DESCR: "IOSv chassis, Hw Serial#: 9XXXXXXXXXXXXXXXXXXX, Hw Revision: 1.0"
PID: IOSv              , VID: 1.0, SN: 9XXXXXXXXXXXXXXXXXXX
```

```text
R1# show ip interface brief
Interface              IP-Address      OK? Method Status                Protocol
GigabitEthernet0/0     10.255.12.1     YES manual up                    up
GigabitEthernet0/1     10.0.10.1       YES manual up                    up
GigabitEthernet0/2     unassigned      YES unset  administratively down down
GigabitEthernet0/3     unassigned      YES unset  administratively down down
Loopback0              10.0.0.1        YES manual up                    up
```

```text
R1# show cdp neighbors
Capability Codes: R - Router, T - Trans Bridge, B - Source Route Bridge
                  S - Switch, H - Host, I - IGMP, r - Repeater, P - Phone,
                  D - Remote, C - CVTA, M - Two-port Mac Relay

Device ID        Local Intrfce     Holdtme    Capability  Platform  Port ID
R2.lab.example.com
                 Gig 0/0           163              R B   IOSv      Gig 0/0

Total cdp entries displayed : 1
```

```text
R1# show lldp neighbors
Capability codes:
    (R) Router, (B) Bridge, (T) Telephone, (C) DOCSIS Cable Device
    (W) WLAN Access Point, (P) Repeater, (S) Station, (O) Other

Device ID           Local Intf     Hold-time  Capability      Port ID
R2.lab.example.com  Gi0/0          120        R               Gi0/0

Total entries displayed: 1
```

```text
R1# show ip ssh
SSH Enabled - version 2.0
Authentication methods:publickey,keyboard-interactive,password
...
```

## 11. Troubleshooting Scenarios

**Fault A — SSH refused after a "clean-up"**

- *Break it:* on R2 `no ip domain-name lab.example.com`, then `crypto key zeroize rsa`
  and try `crypto key generate rsa modulus 2048` again.
- *Symptoms:* key generation fails with `% Please define a domain-name first.`; from R1
  `ssh -l netadmin 10.0.0.2` returns `% Connection refused by remote host`.
- *Diagnose:* `show ip ssh` on R2 shows "SSH Disabled"; `show running-config | include domain`.
- *Root cause:* RSA keys need a hostname and a domain name; without keys the SSH server is off.
- *Fix:* `ip domain-name lab.example.com`, `crypto key generate rsa modulus 2048`.

**Fault B — LAN unreachable after a port change**

- *Break it:* on R1 `interface GigabitEthernet0/1`, `shutdown`.
- *Symptoms:* PC1 cannot ping its gateway; `%LINK-5-CHANGED: Interface GigabitEthernet0/1, changed state to administratively down`.
- *Diagnose:* `show ip interface brief` — Status "administratively down".
- *Root cause:* the interface is disabled by configuration, not by a cable fault (that would be down/down).
- *Fix:* `no shutdown`.

**Fault C — Configuration lost after reload**

- *Break it:* make a change on R2 (for example `banner motd #Test#`), do not save, then `reload` and answer `no` when asked to save.
- *Symptoms:* the change is gone after the reload.
- *Diagnose:* compare `show running-config` and `show startup-config` before reloading — they differ; IOS also prompts `System configuration has been modified. Save? [yes/no]`.
- *Fix:* `copy running-config startup-config` after every verified change.

**Fault D — Wrong cable discovered by CDP**

- *Break it:* in the emulator move the R1–R2 link from R2 Gi0/0 to R2 Gi0/2.
- *Symptoms:* R1 Gi0/0 goes down/down (R2 Gi0/2 is shut down); no ping between routers.
- *Diagnose:* `show cdp neighbors` on R1 is empty; after `no shutdown` on R2 Gi0/2 CDP shows "Port ID Gig 0/2" — the wrong port.
- *Fix:* re-cable to Gi0/0 (or move the configuration); shut Gi0/2 again.

## 12. Final Solution

Both routers have a hostname, banner, scrypt-hashed enable secret and local user,
password length policy and login throttling, SSH version 2 as the only VTY transport,
exec timeouts, unused interfaces shut down, LLDP enabled next to CDP, and one static
route per remote prefix. The configuration is saved, so it survives a reload.
Complete configs: [R1](configs/final/R1.cfg) · [R2](configs/final/R2.cfg).

## 13. Lessons Learned

- Record `show version` and `show inventory` before you change anything: they are the
  baseline for support cases and asset records.
- Router interfaces are shut by default; switch ports are not.
- `no ip domain-lookup` saves minutes of waiting after every typo.
- SSH needs hostname + domain name + RSA keys + local user + `login local` + `transport input ssh`; miss one and it fails.
- `show cdp neighbors` is the fastest proof that cables match the diagram.
- Nothing is permanent until `copy running-config startup-config`.

> **ملاحظة:** الـ running-config موجودة في الذاكرة المؤقتة RAM؛ أي تعديل غير محفوظ بالأمر `copy running-config startup-config` يضيع عند إعادة التشغيل.

## 14. Cleanup and Reset

1. Undo any fault you introduced (domain name, RSA keys, shutdown, cabling) or reload the final configs.
2. To reuse the routers: `erase startup-config` (or `write erase`), `delete flash0:` any files you created, then `reload` and answer `no` to saving.
3. Remove the RSA keys if the routers will be reused for another lab: `crypto key zeroize rsa`.
4. On the VPCS hosts: `clear ip`.
5. GNS3: stop the nodes and delete the project, or rebuild it clean with `python3 tools/gns3_lab.py build ccna/20-router-fundamentals/labs/ccna-lab-20-01-initial-router-setup --replace`. CML: Stop → Wipe → Delete the lab.
