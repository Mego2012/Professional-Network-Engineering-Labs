# Lab 02-01 — Layer 2 Infrastructure Security

| Item | Value |
|---|---|
| Lab ID | `scor-lab-02-01-layer2-infrastructure-security` |
| Track / Module | Security — CCNP Security SCOR — [02 Network Security](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Intermediate |
| Estimated time | 180 minutes |
| Platforms | GNS3, CML (4 nodes, CML-Free OK), EVE-NG |
| Requirements | IOSvL2 15.2 (or IOL-L2); two Ubuntu hosts, scapy on ATTACKER; optional Catalyst 9000 for SGTs |
| Exam mapping | Cisco 350-701 SCOR v2.0 — 2.3 |
| Validation status | Static review of the switch configs; IOS output is representative. The scapy generator was executed in dry-run mode while writing the lab (frames built, not sent) — that output is real |

> **Legal and ethics.** The attacks run only from the lab-owned ATTACKER VM against your own lab switch. Sending
> them on any other network can disrupt it and is illegal without written permission.

## 1. Objective

- Configure and verify port security, DHCP snooping, Dynamic ARP Inspection (DAI), IP Source Guard, storm control,
  BPDU guard, root guard and VLAN-hopping defences on an access switch.
- Explain which attack each control stops, which table it depends on (MAC table, DHCP snooping binding table) and
  why the order of deployment matters (snooping before DAI and IPSG).
- Describe segmentation with VLANs and with Security Group Tags (SGTs).

## 2. Scenario

A penetration test of *corp.example.com*'s HQ floor found that any laptop plugged into a wall port could become the
DHCP server, impersonate the gateway and reach the management VLAN. You harden the access layer and prove every
fix with the same attacks.

## 3. Required Devices

| Device | Image | Role |
|---|---|---|
| DSW1 | IOSvL2 15.2 | SVI gateway 10.0.10.1, DHCP server, STP root for VLAN 10/99, root guard on the downlink |
| ASW1 | IOSvL2 15.2 | Access switch under test |
| PC1 | Ubuntu 24.04 / Alpine | DHCP client in VLAN 10 |
| ATTACKER | Ubuntu 24.04 + `python3-scapy` | Runs `scripts/l2_attacks.py` |

## 4. Topology

```mermaid
flowchart TB
    D["DSW1<br/>Vlan10 10.0.10.1 · Vlan99 10.0.99.1<br/>DHCP server, STP root"]
    A["ASW1<br/>Vlan99 10.0.99.12"]
    P["PC1<br/>DHCP 10.0.10.100+"]
    X["ATTACKER<br/>VLAN 10"]
    D ---|"Gi0/0 ↔ Gi0/0 trunk 10,99 · native 999 · nonegotiate"| A
    A ---|"Gi0/1 access 10"| P
    A ---|"Gi0/2 access 10"| X
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| DSW1 | Vlan10 / Vlan99 | 10.0.10.1/24, 10.0.99.1/24 | Gateway, management |
| ASW1 | Vlan99 | 10.0.99.12/24 | Management |
| PC1 | eth0 | DHCP (pool 10.0.10.100–254) | |
| ATTACKER | eth0 | DHCP, later static 10.0.10.66 for the rogue-server test | |

## 6. VLAN Table

| VLAN | Name | Subnet | Gateway | Ports |
|---|---|---|---|---|
| 10 | USERS | 10.0.10.0/24 | 10.0.10.1 | ASW1 Gi0/1–0/2 |
| 99 | MGMT | 10.0.99.0/24 | 10.0.99.1 | SVIs only |
| 666 | BLACKHOLE | — | — | Unused ports (shut) |
| 999 | NATIVE-UNUSED | — | — | Trunk native VLAN, carries no user traffic |

## 7. Configuration Files

| File | Purpose |
|---|---|
| [configs/final/DSW1.cfg](configs/final/DSW1.cfg), [configs/final/ASW1.cfg](configs/final/ASW1.cfg) | Hardened final state |
| [scripts/l2_attacks.py](scripts/l2_attacks.py) | Lab-only scapy generator: rogue-dhcp, arp-spoof, double-tag, bpdu, mac-flood, dtp |

## 8. Implementation Steps

**Task 1 — Baseline without controls.** Configure only VLANs, the trunk (leave DTP and native VLAN 1 at defaults)
and access ports. From ATTACKER run each attack with `--send` and record the effect (PC1's lease, PC1's ARP table,
`show mac address-table count`, `show spanning-tree vlan 10`, `show interfaces trunk`):

```bash
sudo python3 scripts/l2_attacks.py rogue-dhcp --send --iface eth0 --i-own-this-lab
sudo python3 scripts/l2_attacks.py arp-spoof --send --iface eth0 --i-own-this-lab --count 1
sudo python3 scripts/l2_attacks.py mac-flood --count 5000 --send --iface eth0 --i-own-this-lab
sudo python3 scripts/l2_attacks.py dtp --send --iface eth0 --i-own-this-lab
sudo python3 scripts/l2_attacks.py bpdu --send --iface eth0 --i-own-this-lab
```

**Task 2 — VLAN hygiene and STP protection.** Apply the trunk and STP parts of `ASW1.cfg`/`DSW1.cfg`: native VLAN
999, explicit allowed list, `switchport mode trunk` + `switchport nonegotiate`, access ports with
`switchport mode access` + `nonegotiate`, unused ports shut in VLAN 666, `spanning-tree portfast edge bpduguard
default`, root priority on DSW1 and `spanning-tree guard root` on its downlink.

**Task 3 — DHCP snooping, then DAI, then IP Source Guard.** Order matters: DAI and IPSG validate against the DHCP
snooping binding table, so the table must exist (and contain PC1) first.

```text
ASW1(config)# ip dhcp snooping vlan 10
ASW1(config)# no ip dhcp snooping information option
ASW1(config)# ip dhcp snooping
ASW1(config)# interface GigabitEthernet0/0
ASW1(config-if)# ip dhcp snooping trust
! renew PC1's lease (sudo dhclient -r eth0 && sudo dhclient eth0), check the binding, then:
ASW1(config)# ip arp inspection vlan 10
ASW1(config)# ip arp inspection validate src-mac dst-mac ip
ASW1(config)# interface GigabitEthernet0/0
ASW1(config-if)# ip arp inspection trust
ASW1(config)# interface range GigabitEthernet0/1 - 2
ASW1(config-if-range)# ip verify source
```

`no ip dhcp snooping information option` stops ASW1 inserting option 82 — otherwise the IOS DHCP server on DSW1
drops the requests (giaddr 0 with option 82) unless told to trust them.

**Task 4 — Port security and storm control.** Apply the access-port block of `ASW1.cfg`. Note `violation restrict`
(drop and count, port stays up) vs `shutdown` (err-disable) vs `protect` (drop silently).

**Task 5 — Re-run every attack** and fill in the section 9 table.

**Task 6 — Segmentation with SGTs (concept, Catalyst 9000, static review).** VLANs segment by subnet; TrustSec
segments by **role**, independent of addressing. An SGT is assigned at access (by ISE after 802.1X/MAB, or statically),
carried inline (CMD field) or via SXP, and enforced by an SGACL at egress:

```text
cts role-based enforcement
cts role-based enforcement vlan-list 10
cts role-based sgt-map 10.0.10.0/24 sgt 10        ! static mapping for the lab (ISE assigns it in production)
cts role-based sgt-map 10.0.100.20 sgt 20
ip access-list role-based NO-USERS-TO-PAYROLL
 deny tcp dst eq 1433
 permit icmp
cts role-based permissions from 10 to 20 NO-USERS-TO-PAYROLL
```

## 9. Verification

| # | Attack | Control | Success criterion | Command |
|---|---|---|---|---|
| 1 | rogue-dhcp | DHCP snooping | PC1 keeps a lease from 10.0.10.1; untrusted-port OFFER drops counted | `show ip dhcp snooping statistics`, `show ip dhcp snooping binding` |
| 2 | arp-spoof | DAI | PC1's ARP entry for 10.0.10.1 still has DSW1's MAC; DAI drop log | `show ip arp inspection statistics vlan 10`, `show logging \| include DAI` |
| 3 | mac-flood | Port security | `show mac address-table count` grows by ≤ 2 on Gi0/2; violation counter > 0 | `show port-security interface Gi0/2` |
| 4 | dtp | Nonegotiate | Gi0/2 stays an access port | `show interfaces Gi0/2 switchport` (`Negotiation of Trunking: Off`) |
| 5 | double-tag | Native VLAN 999 | Frame does not reach VLAN 99 (no hit on ASW1 Vlan99) | `show interfaces trunk` (native 999), capture on DSW1 |
| 6 | bpdu | BPDU guard | Gi0/2 err-disabled (`bpduguard`), DSW1 remains root | `show interfaces status err-disabled`, `show spanning-tree vlan 10` |
| 7 | spoofed source IP | IP Source Guard | Packets from a static IP not in the binding table are dropped | `show ip verify source` |

## 10. Expected Output

Real dry-run output of the generator (frames built, nothing sent):

```text
$ python3 scripts/l2_attacks.py arp-spoof
Ether / ARP is at 02:00:00:66:66:66 says 10.0.10.1
dry run - nothing sent (use --send --iface IFACE --i-own-this-lab in your isolated lab)
$ python3 scripts/l2_attacks.py double-tag
Ether / Dot1Q / Dot1Q / IP / UDP 10.0.10.66:40000 > 10.0.99.12:discard / Raw
$ python3 scripts/l2_attacks.py mac-flood --count 1000 | tail -2
... 1000 frames in total
dry run - nothing sent (use --send --iface IFACE --i-own-this-lab in your isolated lab)
```

Representative switch output after the attacks:

```text
ASW1# show ip dhcp snooping binding
MacAddress          IpAddress        Lease(sec)  Type           VLAN  Interface
------------------  ---------------  ----------  -------------  ----  --------------------
52:54:00:12:34:01   10.0.10.100      86321       dhcp-snooping   10    GigabitEthernet0/1
Total number of bindings: 1

ASW1# show ip arp inspection statistics vlan 10
 Vlan      Forwarded        Dropped     DHCP Drops      ACL Drops
 ----      ---------        -------     ----------      ---------
   10             41              5              5              0

%SW_DAI-4-DHCP_SNOOPING_DENY: 1 Invalid ARPs (Res) on Gi0/2, vlan 10.([0200.0066.6666/10.0.10.1/ffff.ffff.ffff/10.0.10.1/...])

ASW1# show port-security interface GigabitEthernet0/2
Port Security              : Enabled
Port Status                : Secure-up
Violation Mode             : Restrict
Maximum MAC Addresses      : 2
Total MAC Addresses        : 2
Sticky MAC Addresses       : 2
Security Violation Count   : 4998

%SPANTREE-2-BLOCK_BPDUGUARD: Received BPDU on port Gi0/2 with BPDU Guard enabled. Disabling port.
%PM-4-ERR_DISABLE: bpduguard error detected on Gi0/2, putting Gi0/2 in err-disable state
```

## 11. Troubleshooting Scenarios

| # | Break it | Symptom | Diagnose | Root cause and fix |
|---|---|---|---|---|
| 1 | Enable DAI before DHCP snooping has a binding for PC1 | PC1 loses its gateway (ARP replies dropped) | `show ip arp inspection statistics`, empty binding table | DAI checks ARP against bindings. Build bindings first (renew leases) or add an ARP ACL for static hosts |
| 2 | Remove `ip dhcp snooping trust` from the uplink | Nobody gets an address; drops counted on Gi0/0 | `show ip dhcp snooping statistics` | The legitimate server is behind an untrusted port — trust only the uplinks toward servers |
| 3 | Leave option 82 insertion on (remove `no ip dhcp snooping information option`) | DISCOVERs reach DSW1 but no OFFER | `debug ip dhcp server packet` on DSW1 | IOS DHCP server rejects option-82 packets with giaddr 0. Disable insertion or `ip dhcp relay information trust-all` on DSW1 |
| 4 | Set the trunk native VLAN back to 10 | Double-tag frames reach VLAN 99 | `show interfaces trunk` | Native VLAN equals a user VLAN — use an unused native VLAN (or `vlan dot1q tag native`) |

## 12. Final Solution

[`configs/final/ASW1.cfg`](configs/final/ASW1.cfg) and [`configs/final/DSW1.cfg`](configs/final/DSW1.cfg).

| Attack | Control | Where |
|---|---|---|
| Rogue DHCP / DHCP starvation | DHCP snooping + rate limit | ASW1 access ports untrusted, uplink trusted |
| ARP spoofing / MITM | DAI with validation | ASW1 VLAN 10 |
| IP spoofing | IP Source Guard | ASW1 access ports |
| MAC flooding / CAM overflow | Port security (max 2, restrict, sticky) | ASW1 access ports |
| Broadcast/multicast storms | Storm control | ASW1 access ports |
| Rogue switch / STP root takeover | BPDU guard (edge), root guard (DSW1 downlink), fixed root priority | ASW1, DSW1 |
| VLAN hopping (switch spoofing / double tagging) | `mode access`/`mode trunk` + `nonegotiate`, native VLAN 999, allowed-VLAN list, unused ports shut | ASW1, DSW1 |

## 13. Lessons Learned

- Layer 2 controls depend on each other: snooping builds the table that DAI and IPSG enforce.
- Every untrusted edge port should be: access mode, no DTP, BPDU guard, port security, snooping/DAI untrusted.
- Native VLAN 1 and DTP defaults are the root of VLAN-hopping attacks — set both explicitly everywhere.
- VLANs segment by address; SGTs segment by identity and scale without re-addressing (see module 06 for ISE).

## 14. Cleanup and Reset

On ASW1: `errdisable recovery` will re-enable ports after 300 s, or `shutdown`/`no shutdown` Gi0/2; clear counters with
`clear port-security sticky interface Gi0/2`, `clear ip arp inspection statistics`, `clear ip dhcp snooping
statistics`. Reset all nodes in GNS3/CML to repeat. On ATTACKER: `sudo dhclient -r eth0`.
