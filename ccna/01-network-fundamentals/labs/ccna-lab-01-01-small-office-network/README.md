# Lab 01-01 — Small Office Network with CDP and LLDP Verification

| Item | Value |
|---|---|
| Lab ID | `ccna-lab-01-01-small-office-network` |
| Track / Module | CCNA — [01 Network Fundamentals](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Beginner |
| Estimated time | 60 minutes |
| Platforms | Packet Tracer, GNS3, EVE-NG, CML |
| Requirements | Cisco IOSv 15.9 / IOSvL2 15.2 images (CML licence or own images; CML-Free uses IOL) or free Packet Tracer; free VPCS/Linux hosts — details in section 3 |
| Exam mapping | CCNA 200-301 v1.1 — 1.1, 1.10, 2.3, 2.8 |
| Validation status | Static review — configurations checked by `tools/lint_configs.py`, not executed on an emulator |

## 1. Objective

- Cable and address a small office network: one router, one switch, two PCs and an upstream provider router.
- Apply a hardened baseline to Cisco devices (hostname, local user, scrypt secrets, banner, console/VTY settings, SSH only).
- Configure a management address and default gateway on a Layer 2 switch.
- Verify host IP parameters from the client side and end-to-end connectivity with `ping` and `traceroute`.
- Use CDP and LLDP to confirm the physical topology, and disable CDP towards the provider.

## 2. Scenario

A five-person accounting office has just signed a contract with a local ISP. You
are the contractor who installs the network: a branch router (R1), a 24-port
switch (SW1) and the first two PCs. The ISP hands off on a /30 from
`203.0.113.0/30` and provides a test server at `198.51.100.1`. The owner wants
the devices manageable only over SSH, and the provider's security policy forbids
leaking Cisco CDP information on the hand-off — LLDP is acceptable because the
provider uses it to document customer connections.

## 3. Required Devices

| Device | Role | GNS3 / EVE-NG / CML image | Packet Tracer model | Qty |
|---|---|---|---|---|
| R1 | Office router | Cisco IOSv 15.9 | ISR 4331 | 1 |
| ISP | Simulated provider | Cisco IOSv 15.9 | ISR 4331 | 1 |
| SW1 | Access switch | Cisco IOSvL2 15.2 | Catalyst 2960-24TT | 1 |
| PC1, PC2 | End hosts | VPCS or Linux container | PC-PT | 2 |

> **Packet Tracer interface mapping:** an ISR 4331 uses `GigabitEthernet0/0/0`–`0/0/2`,
> so replace R1 `Gi0/0` → `Gi0/0/0` and `Gi0/1` → `Gi0/0/1` (same on ISP). A 2960
> uses `FastEthernet0/1-24` and `GigabitEthernet0/1-2`: connect R1 to `Gi0/1`,
> PC1 to `Fa0/1`, PC2 to `Fa0/2`, and shut `Fa0/3 - 24, Gi0/2`. Packet Tracer
> supports LLDP on recent releases (8.x); older releases only support CDP.
> Packet Tracer accepts `enable secret` but may reject `algorithm-type scrypt`;
> use plain `enable secret` there.

> **Requirements and licensing** (also in `lab.yaml`):
>
> - Cisco IOSv 15.9 (CML reference platform image; CML-Free substitutes IOL) or Packet Tracer ISR 4331 (free with a Cisco Networking Academy account)
> - Cisco IOSvL2 15.2 (CML reference platform image; CML-Free substitutes IOL-L2) or Packet Tracer Catalyst 2960
> - VPCS (free, open source, built into GNS3) or Packet Tracer PC-PT; CML uses an Alpine Linux node
> - One emulator: GNS3 2.2 (free), EVE-NG Community (free), Cisco CML 2.x (CML-Free is limited to 5 running nodes) or Packet Tracer 8.x (free)
> - Cisco IOSv/IOSvL2 images are licensed Cisco software (included with a CML licence); Packet Tracer and VPCS are free, so the lab can be completed at no cost in Packet Tracer.

## 4. Topology

```mermaid
flowchart LR
    PC1["PC1<br/>192.168.1.11/24"] -- "Gi0/1" --- SW1
    PC2["PC2<br/>192.168.1.12/24"] -- "Gi0/2" --- SW1
    SW1["SW1<br/>Vlan1 192.168.1.2"] -- "Gi0/0 — Gi0/0<br/>192.168.1.0/24" --- R1["R1"]
    R1 -- "Gi0/1 .2 — Gi0/0 .1<br/>203.0.113.0/30<br/>CDP off, LLDP on" --- ISP["ISP<br/>Lo0 198.51.100.1/32"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 address | Default gateway | Description |
|---|---|---|---|---|
| R1 | Gi0/0 | 192.168.1.1/24 | — | Office LAN gateway |
| R1 | Gi0/1 | 203.0.113.2/30 | 203.0.113.1 (default route) | WAN to ISP |
| ISP | Gi0/0 | 203.0.113.1/30 | — | Customer hand-off |
| ISP | Loopback0 | 198.51.100.1/32 | — | Simulated Internet test server |
| SW1 | Vlan1 | 192.168.1.2/24 | 192.168.1.1 | Switch management |
| PC1 | eth0 | 192.168.1.11/24 | 192.168.1.1 | Staff PC |
| PC2 | eth0 | 192.168.1.12/24 | 192.168.1.1 | Staff PC |

## 6. VLAN Table

Not applicable beyond the default — this introductory lab keeps every port in
VLAN 1 so the focus stays on cabling, addressing and discovery protocols.
Segmentation with VLANs (and moving management off VLAN 1) is the topic of
[Module 06](../../../06-vlans-and-trunking/README.md).

| VLAN | Name | Subnet | Gateway | Ports |
|---|---|---|---|---|
| 1 | default | 192.168.1.0/24 | 192.168.1.1 | Gi0/0–Gi0/2 (Gi0/3, Gi1/0–3 shut down) |

## 7. Configuration Files

| Device | Initial | Final solution |
|---|---|---|
| R1 | [configs/initial/R1.cfg](configs/initial/R1.cfg) | [configs/final/R1.cfg](configs/final/R1.cfg) |
| ISP | [configs/initial/ISP.cfg](configs/initial/ISP.cfg) | [configs/final/ISP.cfg](configs/final/ISP.cfg) |
| SW1 | [configs/initial/SW1.cfg](configs/initial/SW1.cfg) | [configs/final/SW1.cfg](configs/final/SW1.cfg) |

Machine-readable topology: [lab.yaml](lab.yaml).

## 8. Implementation Steps

**Task 1 — Cable the topology.** Use straight-through copper for PC↔SW1 and
SW1↔R1, and a crossover (or rely on Auto-MDIX) for R1↔ISP. In emulators any link
works; in Packet Tracer pick "Copper Straight-Through" / "Copper Cross-Over" to
practise the rule.

**Task 2 — Baseline on every Cisco device** (example for R1).

```text
enable
configure terminal
 hostname R1
 no ip domain-lookup
 ip domain-name lab.example.com
 enable algorithm-type scrypt secret <your-lab-secret>
 username netadmin privilege 15 algorithm-type scrypt secret <your-lab-secret>
 service password-encryption
 banner motd #Authorized access only - lab device R1#
 line con 0
  exec-timeout 15 0
  logging synchronous
  login local
```

`scrypt` (type 9) is the strongest hash IOS offers for local secrets;
`service password-encryption` only obscures any remaining type 7 strings.

**Task 3 — Router interfaces and default route.**

```text
interface GigabitEthernet0/0
 description LAN to SW1 Gi0/0
 ip address 192.168.1.1 255.255.255.0
 no shutdown
interface GigabitEthernet0/1
 description WAN to ISP Gi0/0
 ip address 203.0.113.2 255.255.255.252
 no shutdown
ip route 0.0.0.0 0.0.0.0 203.0.113.1
```

Router interfaces are shut down by default — `no shutdown` is mandatory. The
default route is previewed here and explained in [Module 09](../../../09-static-routing/README.md).

**Task 4 — ISP router.** Configure Gi0/0 `203.0.113.1/30`, Loopback0
`198.51.100.1/32` and the return route `ip route 192.168.1.0 255.255.255.0 203.0.113.2`.

**Task 5 — Switch management.**

```text
interface Vlan1
 ip address 192.168.1.2 255.255.255.0
 no shutdown
ip default-gateway 192.168.1.1
interface range GigabitEthernet0/3, GigabitEthernet1/0 - 3
 shutdown
```

A Layer 2 switch does not route; the default gateway lets it reply to management
traffic coming from other subnets.

**Task 6 — SSH on R1 and SW1.**

```text
crypto key generate rsa modulus 2048
ip ssh version 2
line vty 0 4
 login local
 transport input ssh
```

**Task 7 — Discovery protocols.**

```text
! R1, SW1 and ISP
lldp run
! R1 only
interface GigabitEthernet0/1
 no cdp enable
```

**Task 8 — Hosts.** VPCS: `ip 192.168.1.11/24 192.168.1.1` (PC1) and
`ip 192.168.1.12/24 192.168.1.1` (PC2). On a Linux host:
`sudo ip address add 192.168.1.11/24 dev eth0 && sudo ip route add default via 192.168.1.1`.
Save the router and switch configurations with `copy running-config startup-config`.

## 9. Verification

| Command | Device | What it proves |
|---|---|---|
| `show ip interface brief` | R1, SW1 | Gi0/0, Gi0/1 and Vlan1 are `up/up` with the right addresses |
| `show cdp neighbors` | R1 | SW1 is seen on Gi0/0; **no** ISP entry on Gi0/1 |
| `show cdp neighbors` | ISP | Empty — R1 does not advertise CDP on the hand-off |
| `show lldp neighbors` | R1, ISP | Each sees the other across Gi0/1/Gi0/0 |
| `show cdp neighbors detail` | SW1 | R1 management IP 192.168.1.1 and IOS version, discovered without logging in |
| `show mac address-table dynamic` | SW1 | PC1, PC2 and R1 MAC addresses learned on Gi0/1, Gi0/2, Gi0/0 |
| `show ip` (VPCS) / `ip address show` (Linux) / `ipconfig /all` (Windows) | PC1 | Host IP, mask and gateway are correct |
| `ping 192.168.1.1` then `ping 198.51.100.1` | PC1 | Local and remote reachability |
| `trace 198.51.100.1` | PC1 | Two hops: 192.168.1.1, then 203.0.113.1 |
| `ssh -l netadmin 192.168.1.2` | R1 | SSH management of SW1 works; Telnet is refused |

## 10. Expected Output

Representative output (timers, platform strings and MAC addresses will differ):

```text
R1# show ip interface brief
Interface              IP-Address      OK? Method Status                Protocol
GigabitEthernet0/0     192.168.1.1     YES manual up                    up
GigabitEthernet0/1     203.0.113.2     YES manual up                    up
GigabitEthernet0/2     unassigned      YES unset  administratively down down
GigabitEthernet0/3     unassigned      YES unset  administratively down down
```

```text
R1# show cdp neighbors
Capability Codes: R - Router, T - Trans Bridge, B - Source Route Bridge
                  S - Switch, H - Host, I - IGMP, r - Repeater, P - Phone

Device ID        Local Intrfce     Holdtme    Capability  Platform  Port ID
SW1.lab.example.com
                 Gig 0/0           163             R S I  IOSvL2    Gig 0/0

Total cdp entries displayed : 1
```

```text
R1# show lldp neighbors
Capability codes:
    (R) Router, (B) Bridge, (T) Telephone, (C) DOCSIS Cable Device
    (W) WLAN Access Point, (P) Repeater, (S) Station, (O) Other

Device ID           Local Intf     Hold-time  Capability      Port ID
ISP                 Gi0/1          120        R               Gi0/0
SW1.lab.example.com Gi0/0          120        B,R             Gi0/0

Total entries displayed: 2
```

```text
PC1> trace 198.51.100.1
trace to 198.51.100.1, 8 hops max, press Ctrl+C to stop
 1   192.168.1.1   1.211 ms  0.902 ms  0.874 ms
 2   *198.51.100.1   2.315 ms (ICMP type:3, code:3, Destination port unreachable)
```

## 11. Troubleshooting Scenarios

**Fault A — Router LAN interface left shut down**

- *Break it:* on R1 `interface Gi0/0` → `shutdown`.
- *Symptoms:* PCs can ping each other and SW1 but not 192.168.1.1; `show cdp neighbors` on SW1 no longer lists R1.
- *Diagnose:* `show ip interface brief` on R1 shows `administratively down down`; `show interfaces status` on SW1 shows Gi0/0 `notconnect`.
- *Root cause:* router interfaces are disabled until `no shutdown` is issued.
- *Fix:* `interface Gi0/0` → `no shutdown`.

**Fault B — Wrong default gateway on a PC**

- *Break it:* PC2 `ip 192.168.1.12/24 192.168.1.254`.
- *Symptoms:* PC2 reaches PC1 and SW1 but not 198.51.100.1.
- *Diagnose:* `show ip` on VPCS (or `ipconfig`) shows the wrong gateway; `show ip arp` on R1 has no entry for 192.168.1.12 because PC2 never ARPs for R1.
- *Root cause:* traffic for remote networks is sent to a non-existent gateway.
- *Fix:* `ip 192.168.1.12/24 192.168.1.1`.

**Fault C — Switch unreachable from outside its subnet**

- *Break it:* on SW1 `no ip default-gateway`.
- *Symptoms:* PC1 can SSH to SW1, but `ping 192.168.1.2 source 203.0.113.2` from R1 fails while `ping 192.168.1.2` (sourced from Gi0/0) succeeds.
- *Diagnose:* `show running-config | include default-gateway` on SW1 is empty.
- *Root cause:* the switch has no route back to the 203.0.113.0/30 network.
- *Fix:* `ip default-gateway 192.168.1.1`.

**Fault D — LLDP missing on one side**

- *Break it:* on ISP `no lldp run`.
- *Symptoms:* after up to 120 s the ISP entry ages out of `show lldp neighbors` on R1.
- *Diagnose:* `show lldp` on ISP reports "LLDP is not enabled".
- *Fix:* `lldp run` on ISP.

## 12. Final Solution

R1 routes between the office LAN 192.168.1.0/24 and the ISP /30 with a default
route; the ISP has a return route to the LAN. SW1 is managed on Vlan1 with a
default gateway, unused ports are shut, and both R1 and SW1 accept SSH v2 only
with a local scrypt-hashed user. CDP runs inside the office and is disabled on
the hand-off; LLDP runs on all three Cisco devices. Complete configs:
[R1.cfg](configs/final/R1.cfg) · [ISP.cfg](configs/final/ISP.cfg) · [SW1.cfg](configs/final/SW1.cfg).

## 13. Lessons Learned

- Router interfaces are shut by default; switch ports are not.
- A Layer 2 switch needs `ip default-gateway` to be managed from another subnet.
- CDP and LLDP verify cabling and addressing without logging in to the neighbour — use them first when you inherit an undocumented network.
- Disable CDP (and consider LLDP transmit) on any port facing a provider or untrusted user.
- Keep the baseline consistent on every device: hostname, `no ip domain-lookup`, `logging synchronous`, local user, SSH only, saved configuration.

> **ملاحظة:** الأمر `no cdp enable` يوقف الإرسال والاستقبال لـ CDP على المنفذ فقط، بينما يبقى البروتوكول يعمل على بقية المنافذ.

## 14. Cleanup and Reset

1. Save anything you want to keep (`show running-config` output, your documentation worksheet).
2. **Reset the devices to the lab starting point.** On R1, ISP and SW1 run `write erase` and `reload`
   (answer `no` to *Save?*), then paste [configs/initial](configs/initial/) for the next attempt. The RSA
   key pair created for SSH is not removed by `write erase`; remove it with
   `crypto key zeroize rsa` (answer `yes`) if you want a truly clean device.
3. **Reset the hosts.** In VPCS run `clear ip` and `save` (or simply restart the node); on Linux hosts
   `sudo ip address flush dev eth0`.
4. **Emulator project.** GNS3: delete the project from the GUI or the launcher
   (`python3 tools/gns3_launcher.py`, *Delete*), or rebuild it in one step with
   `python3 tools/gns3_lab.py build <lab-dir> --server http://<gns3>:80 --replace --push-configs --configs initial`.
   CML: stop, wipe and delete the lab (or re-import it with `python3 tools/cml_lab.py import`).
   Packet Tracer: close the file without saving or reopen your saved starting `.pkt`.
