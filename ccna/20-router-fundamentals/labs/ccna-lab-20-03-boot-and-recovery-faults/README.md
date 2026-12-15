# Lab 20-03 — Boot and Recovery Fault Hunt: Configuration Register, Lost Startup-Config, Interface and SSH Faults

| Item | Value |
|---|---|
| Lab ID | `ccna-lab-20-03-boot-and-recovery-faults` |
| Track / Module | CCNA — [20 Router Fundamentals](../../README.md) (supplementary) |
| Level | 3 Advanced — multi-fault troubleshooting |
| Difficulty | Advanced |
| Estimated time | 120 minutes |
| Platforms | GNS3, EVE-NG, CML |
| Requirements | Cisco IOSv 15.9 (CML reference image; CML-Free uses IOL-XE), VPCS (free). 4 nodes — fits CML-Free. No real ROMMON in emulators: the ROMMON step is staged from IOS |
| Exam mapping | Supplementary — supports CCNA 200-301 v1.1 1.1.a; practises 2.3 and 4.8 |
| Validation status | Static review — not executed on an emulator |

## 1. Objective

- Recognise from `show version` and the boot messages why a router came up with a blank configuration.
- Restore a router whose configuration register was left at `0x2142` without losing its saved configuration, and handle the "interfaces stay shut" merge trap.
- Restore a router whose startup-config was erased, choosing between `copy ... startup-config` + reload and `configure replace`.
- Use CDP/LLDP to prove which port a cable is on and correct an addressing-on-the-wrong-port fault.
- Find an interface mask fault from the host's point of view and from the router's routing table.
- Restore SSH access (domain name, keys, VTY transport).
- Perform the password recovery procedure in its emulator-safe form, and explain what differs on real hardware.

## 2. Scenario

Last night an outsourced technician performed "maintenance" on the two office
routers from the [Lab 20-01](../ccna-lab-20-01-initial-router-setup/README.md)
design. He did a password recovery on R1 and "cleaned up" R2. This morning:

| Ticket | Report |
|---|---|
| T1 | R1 answers on the console with `Would you like to enter the initial configuration dialog?` every time it is reloaded. |
| T2 | R2 also asked for the setup dialog after its reload; the technician left a file `flash0:R2-lastbackup.cfg` "just in case". |
| T3 | Even after R2's configuration is back, the routers cannot ping each other. |
| T4 | PC1 cannot ping its default gateway 10.0.10.1. |
| T5 | The security team says R2 accepts Telnet and refuses SSH. |

The design specification (source of truth) is the addressing in section 5, SSH-only
VTY access, configuration register `0x2102` and a saved configuration on both routers.

## 3. Required Devices

| Device | Role | GNS3 / EVE-NG / CML image | Qty |
|---|---|---|---|
| R1, R2 | Office routers | Cisco IOSv 15.9 (CML-Free: IOL-XE) | 2 |
| PC1, PC2 | Test hosts | VPCS or Alpine Linux (CML) | 2 |

Licensing and images: IOSv is a CML reference-platform image; GNS3/EVE-NG need a
legally obtained image. CML-Free runs the 4 nodes with IOL-XE (`--profile free`);
replace `flash0:` with `unix:` there. VPCS is free.

> **Emulator limits — read before you start.**
>
> - IOSv and IOL have **no real ROMMON and no Break sequence**. On hardware, password
>   recovery starts with Break → `rommon 1 > confreg 0x2142` → `reset`. In this lab we
>   create the identical *result* from IOS with `config-register 0x2142` and a reload.
> - IOSv often reports `Configuration register is 0x0` on a fresh node, and not every
>   IOSv/IOL build honours the register. If R1 still loads its configuration after the
>   staging reload in Task 1, your image ignores bit 6: note this, read the expected
>   output in section 10 for Fault 1, and still perform the repair commands — the other
>   faults are unaffected. (Not verified on every image; this lab is static-review.)
> - Packet Tracer can show `config-register` but is not suitable for the staged reloads
>   and `configure replace`.

## 4. Topology

```mermaid
flowchart LR
    PC1["PC1<br/>10.0.10.10/24"] -- "eth0 — Gi0/1 .1<br/>10.0.10.0/24" --- R1["R1<br/>Lo0 10.0.0.1/32<br/>conf-reg 0x2102"]
    R1 -- "Gi0/0 .1 — 10.255.12.0/30 — Gi0/0 .2<br/>(physical cable is on R2 Gi0/0)" --- R2["R2<br/>Lo0 10.0.0.2/32<br/>conf-reg 0x2102"]
    R2 -- "Gi0/1 .1 — eth0<br/>10.0.20.0/24" --- PC2["PC2<br/>10.0.20.10/24"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| R1 | Loopback0 | 10.0.0.1/32 | Management / identity |
| R1 | Gi0/0 | 10.255.12.1/30 | P2P to R2 Gi0/0 |
| R1 | Gi0/1 | 10.0.10.1/24 | LAN PC1 |
| R2 | Loopback0 | 10.0.0.2/32 | Management / identity |
| R2 | Gi0/0 | 10.255.12.2/30 | P2P to R1 Gi0/0 |
| R2 | Gi0/1 | 10.0.20.1/24 | LAN PC2 |
| R1, R2 | Gi0/2, Gi0/3 | — | Unused, shut down |
| PC1 | eth0 | 10.0.10.10/24, GW 10.0.10.1 | Test host |
| PC2 | eth0 | 10.0.20.10/24, GW 10.0.20.1 | Test host |

## 6. VLAN Table

Not applicable — no switches; all router ports are routed interfaces.

## 7. Configuration Files

| Device | Initial (faulty) | Final solution |
|---|---|---|
| R1 | [configs/initial/R1.cfg](configs/initial/R1.cfg) | [configs/final/R1.cfg](configs/final/R1.cfg) |
| R2 | [configs/initial/R2.cfg](configs/initial/R2.cfg) | [configs/final/R2.cfg](configs/final/R2.cfg) |

Machine-readable topology: [lab.yaml](lab.yaml). Do not open the final configs or
diff the files until you have finished — the faults are the exercise.

## 8. Implementation Steps

**Task 1 — Stage the incident (play the technician).** Start both routers blank.

On R1, paste `configs/initial/R1.cfg`, then:

```text
R1# copy running-config startup-config
R1# reload
```

On R2, paste `configs/initial/R2.cfg`, then:

```text
R2# copy running-config flash0:R2-lastbackup.cfg
R2# erase startup-config
R2# reload                                    ! answer "no" to "Save?"
```

Configure the hosts: VPCS `ip 10.0.10.10/24 10.0.10.1` and `ip 10.0.20.10/24 10.0.20.1`.
From here on you are the on-call engineer and only know the tickets in section 2.

**Task 2 — R1: why is it blank?** Answer `no` to the setup dialog, then gather evidence
before changing anything:

```text
Router> enable
Router# show version | include register|returned|image
Router# show startup-config | include hostname
Router# dir nvram:
```

Decide whether the saved configuration still exists and why it was not loaded.

**Task 3 — R1: restore without losing anything.**

```text
Router# copy startup-config running-config
R1# show ip interface brief
```

Explain why Gi0/0 and Gi0/1 are administratively down although the saved
configuration was loaded. Bring them up, fix the register, save and prove it with a
reload:

```text
R1(config)# interface range GigabitEthernet0/0 - 1
R1(config-if-range)# no shutdown
R1(config-if-range)# exit
R1(config)# config-register 0x2102
R1(config)# end
R1# show version | include register
R1# copy running-config startup-config
R1# reload
```

**Task 4 — R2: restore from the technician's backup.** R2 also offers the setup
dialog. Check `show version | include register` (it is `0x2102`, so this is a
different root cause) and `show startup-config` (`startup-config is not present`).
Find the backup with `dir flash0:`. Choose one restore method and justify it:

| Method | Commands | Interfaces afterwards |
|---|---|---|
| A — load at boot | `copy flash0:R2-lastbackup.cfg startup-config`, `reload` | Up: a configuration loaded at boot starts from default (enabled) interfaces |
| B — replace live | `configure replace flash0:R2-lastbackup.cfg list` | Up: replace computes the difference and removes the blank config's `shutdown` lines |
| C — merge live | `copy flash0:R2-lastbackup.cfg running-config` | **Still shut**: merge trap, as on R1 |

**Task 5 — Connectivity between the routers (ticket T3).** Ping 10.255.12.2 from R1.
Then use discovery protocols, not the configuration, to find where the cable really is:

```text
R1# show cdp neighbors
R2# show cdp neighbors
R2# show lldp neighbors
R2# show ip interface brief
```

Fix the configuration so the address sits on the port that is actually cabled.

**Task 6 — PC1 cannot reach its gateway (ticket T4).** From PC1 `ping 10.0.10.1`
fails. On R1 compare `show ip interface brief`, `show running-config interface
GigabitEthernet0/1` and `show ip route connected` with section 5, then fix it.

**Task 7 — SSH on R2 (ticket T5).** From R1: `ssh -l netadmin 10.0.0.2` and
`telnet 10.0.0.2`. On R2 check `show ip ssh`, `show running-config | include domain`
and `show running-config | section line vty`. Restore SSH-only access.

**Task 8 — Save and verify.** `copy running-config startup-config` on both routers,
reload both, and run the verification table in section 9.

**Task 9 — Password recovery drill (emulator-safe).** Pretend the enable secret of R2
is lost. The real-hardware procedure and the emulator substitute differ only in how
you get to "boot ignoring NVRAM":

| Step | Real ISR (ROMMON) | IOSv / IOL in this lab |
|---|---|---|
| 1 | Console, power-cycle, send **Break** within 60 s | You are already privileged: `configure terminal`, `config-register 0x2142`, `end` |
| 2 | `rommon 1 > confreg 0x2142` | (done in step 1) |
| 3 | `rommon 2 > reset` | `reload` (do **not** save if asked; the register is not part of the text config) |

From here the steps are the same:

```text
Would you like to enter the initial configuration dialog? [yes/no]: no
Router> enable
Router# copy startup-config running-config
R2(config)# enable algorithm-type scrypt secret CHANGE_ME_LAB_ONLY
R2(config)# username netadmin privilege 15 algorithm-type scrypt secret CHANGE_ME_LAB_ONLY
R2(config)# interface range GigabitEthernet0/0 - 1
R2(config-if-range)# no shutdown
R2(config-if-range)# exit
R2(config)# config-register 0x2102
R2(config)# end
R2# copy running-config startup-config
```

In production you would set a new, unique secret instead of the placeholder and
record the recovery in the change log.

## 9. Verification

| Command | Device | What it proves |
|---|---|---|
| `show version \| include register` | R1, R2 | `Configuration register is 0x2102` with no pending change |
| `show startup-config \| include hostname` | R1, R2 | A saved configuration exists |
| `show ip interface brief` | R1, R2 | Gi0/0, Gi0/1, Lo0 up/up with the section 5 addresses; Gi0/2–0/3 administratively down |
| `show cdp neighbors` | R1, R2 | Gi0/0 ↔ Gi0/0 |
| `show ip route connected` | R1 | `C 10.0.10.0/24 is directly connected, GigabitEthernet0/1` (not /29) |
| `show ip ssh` | R2 | SSH enabled, version 2.0 |
| `ssh -l netadmin 10.0.0.2` / `telnet 10.0.0.2` | R1 | SSH works; Telnet is refused |
| PC1 `ping 10.0.20.10` | PC1 | End-to-end forwarding |
| Reload both routers | R1, R2 | Both come back fully configured with no intervention |

## 10. Expected Output

Representative output during the faults and after the repairs:

```text
Router# show version | include register|returned
System returned to ROM by reload
Configuration register is 0x2142
```

```text
Router# show startup-config | include hostname
hostname R1
```

(R1's configuration is still in NVRAM — it was ignored, not erased.)

```text
R1# show ip interface brief
Interface              IP-Address      OK? Method Status                Protocol
GigabitEthernet0/0     10.255.12.1     YES TFTP   administratively down down
GigabitEthernet0/1     10.0.10.1       YES TFTP   administratively down down
GigabitEthernet0/2     unassigned      YES unset  administratively down down
GigabitEthernet0/3     unassigned      YES unset  administratively down down
Loopback0              10.0.0.1        YES TFTP   up                    up
```

(The Method column shows how the address was learned; after a copy from NVRAM it can
read `TFTP` or `NVRAM` depending on the release.)

```text
R1# show version | include register
Configuration register is 0x2142 (will be 0x2102 at next reload)
```

```text
Router# show startup-config
startup-config is not present
```

```text
R2# show cdp neighbors
Device ID        Local Intrfce     Holdtme    Capability  Platform  Port ID
R1.lab.example.com
                 Gig 0/0           151              R B   IOSv      Gig 0/0
```

(Taken after `no shutdown` on R2 Gi0/0: the address is still on Gi0/2, but CDP shows the neighbour on **Gi0/0**. R1's `show cdp neighbors` also names `Gig 0/0` as R2's port.)

```text
R1# show ip route connected
      10.0.0.0/8 is variably subnetted, 5 subnets, 4 masks
C        10.0.0.1/32 is directly connected, Loopback0
C        10.0.10.0/29 is directly connected, GigabitEthernet0/1
C        10.255.12.0/30 is directly connected, GigabitEthernet0/0
```

```text
R2(config)# crypto key generate rsa modulus 2048
% Please define a domain-name first.
```

```text
R2# show ip ssh
SSH Enabled - version 2.0
```

## 11. Troubleshooting Scenarios

The five faults, in the order most engineers find them:

**Fault 1 — Configuration register left at 0x2142 (R1)**

- *Symptoms:* setup dialog after every reload; `show startup-config` still shows R1's configuration.
- *Diagnose:* `show version | include register` → `0x2142`; bit 6 = ignore NVRAM.
- *Root cause:* the technician did the ROMMON part of password recovery but never restored `0x2102`.
- *Fix:* `copy startup-config running-config`, `no shutdown` on the used interfaces, `config-register 0x2102`, save, reload to prove it.

**Fault 2 — Startup-config erased (R2)**

- *Symptoms:* setup dialog once; register is `0x2102`; `startup-config is not present`.
- *Diagnose:* `show startup-config`, `dir flash0:` (the backup file).
- *Root cause:* `erase startup-config` followed by a reload without saving.
- *Fix:* method A or B from Task 4. Avoid method C or remember to `no shutdown` afterwards.

**Fault 3 — WAN address on the wrong port (R2)**

- *Symptoms:* R1 cannot ping 10.255.12.2 (R1 Gi0/0 may still show up/up in an emulator; on hardware it is down/down because the far end is shut); R2 shows Gi0/2 with 10.255.12.2 "up/down" or "down/down" (no cable), Gi0/0 administratively down.
- *Diagnose:* `show cdp neighbors` on R2 (once Gi0/0 is enabled) or on R1 → cable is on R2 Gi0/0.
- *Root cause:* the configuration was written for the wrong port.
- *Fix:* move the configuration: Gi0/2 `no ip address`, `shutdown`, `description UNUSED`; Gi0/0 `ip address 10.255.12.2 255.255.255.252`, `no shutdown`, correct description.

**Fault 4 — Wrong mask on the LAN gateway (R1)**

- *Symptoms:* PC1 (10.0.10.10/24) cannot ping 10.0.10.1; R2 still has a static route to 10.0.10.0/24 via R1.
- *Diagnose:* `show ip route connected` → `10.0.10.0/29`; 10.0.10.10 is outside .1–.6, so R1 has no connected route back to PC1.
- *Root cause:* mask 255.255.255.248 instead of 255.255.255.0.
- *Fix:* `ip address 10.0.10.1 255.255.255.0` on Gi0/1.

**Fault 5 — Telnet instead of SSH (R2)**

- *Symptoms:* Telnet works, SSH is refused; key generation fails.
- *Diagnose:* `show ip ssh` (disabled), no `ip domain-name`, VTY `transport input telnet`.
- *Fix:* `ip domain-name lab.example.com`, `crypto key generate rsa modulus 2048`, `line vty 0 4` → `transport input ssh`.

## 12. Final Solution

Both routers boot with configuration register `0x2102` and a saved configuration.
R1's saved configuration was recovered from NVRAM with its interfaces re-enabled and
its LAN mask corrected to /24. R2 was restored from `flash0:R2-lastbackup.cfg`, its
WAN address moved to Gi0/0 where CDP shows the cable, and SSH-only access restored
with a domain name, RSA keys and `transport input ssh`. The password recovery drill
left R2 with the register back at `0x2102`.
Complete configs: [R1](configs/final/R1.cfg) · [R2](configs/final/R2.cfg).

## 13. Lessons Learned

- When a router shows the setup dialog, check `show version` (register) and
  `show startup-config` **before** typing anything — the two root causes need different fixes.
- `copy startup-config running-config` merges and leaves interfaces shut; a reload or
  `configure replace` does not.
- The configuration register is not in the text configuration; check it after every recovery.
- Trust CDP/LLDP over descriptions when the two disagree.
- A wrong mask often hides as "the host is fine, the gateway is fine, but they cannot talk".
- `no service password-recovery` protects configurations from console attackers but turns a lost password into a rebuild — keep off-box backups (Lab 20-02).

> **ملاحظة:** القيمة `0x2142` لا تحذف الإعدادات المحفوظة بل تتجاهلها عند الإقلاع فقط؛ لذلك انسخ الـ startup إلى الـ running ثم أعد السجل إلى `0x2102`.

## 14. Cleanup and Reset

1. Confirm `config-register 0x2102` on both routers — never leave `0x2142` behind, even in a lab.
2. Delete the staged backup: `delete flash0:R2-lastbackup.cfg`.
3. To reuse the routers: `erase startup-config`, `crypto key zeroize rsa`, `reload` without saving.
4. On the VPCS hosts: `clear ip`.
5. To repeat the lab, start from blank routers and redo Task 1 with `configs/initial`.
6. GNS3: stop the nodes and delete the project, or rebuild it clean with `python3 tools/gns3_lab.py build ccna/20-router-fundamentals/labs/ccna-lab-20-03-boot-and-recovery-faults --replace`. CML: Stop → Wipe → Delete the lab.
