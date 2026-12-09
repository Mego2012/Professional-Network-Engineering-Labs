# Lab 06-02 — VTP Domains, Voice VLAN and a Dedicated Management VLAN

| Item | Value |
|---|---|
| Lab ID | `ccna-lab-06-02-vtp-voice-management-vlan` |
| Track / Module | CCNA — [06 VLANs and Trunking](../../README.md) |
| Level | 2 Intermediate |
| Difficulty | Intermediate |
| Estimated time | 120 minutes |
| Platforms | Packet Tracer, GNS3, EVE-NG, CML |
| Requirements | Cisco IOSvL2 15.2 (CML licence or own image; CML-Free uses IOL-L2) or free Packet Tracer; free VPCS hosts; optional PT IP Phone 7960 — details in section 3 |
| Exam mapping | CCNA 200-301 v1.1 — 2.1, 2.2, 2.3, 4.8 (VTP as supplementary) |
| Validation status | Static review — not executed on an emulator |

## 1. Objective

- Build a three-switch VTP version 2 domain with one server, one client and one transparent switch, and explain what each mode stores and forwards.
- Measure the VTP configuration revision and reproduce (safely) the revision-number overwrite that deletes VLANs network-wide.
- Configure access ports that carry a data VLAN **and** a voice VLAN, and verify what CDP/LLDP tell an IP phone.
- Move all switch management into VLAN 99: SVIs, default gateway, SSH only, VTY access restricted to the management subnet, VLAN 1 SVI shut.
- Decide, with reasons, whether an enterprise should run VTP server/client, transparent or VTPv3.

## 2. Scenario

The office from Lab 06-01 is growing: a distribution switch (DSW1) now aggregates two
access switches, and the company is rolling out Cisco IP phones with a PC daisy-chained
behind each phone. The network team inherited a half-finished VTP design: the previous
engineer wanted DSW1 to "push VLANs automatically", but the security officer has heard of
outages caused by VTP and wants evidence before approving it. Your tasks:

1. Build the VTP domain `ACADEMY` (server DSW1, client ASW1) and keep ASW2 transparent as a control.
2. Give every desk port data VLAN 10 and voice VLAN 20.
3. Make every switch reachable only by SSH from VLAN 99.
4. Demonstrate the VTP revision risk in the lab and write a recommendation.

## 3. Required Devices

| Device | Role | GNS3 / EVE-NG / CML image | Packet Tracer model | Qty |
|---|---|---|---|---|
| DSW1 | Distribution switch, VTP server | Cisco IOSvL2 15.2 | Catalyst 3560-24PS | 1 |
| ASW1 | Access switch, VTP client | Cisco IOSvL2 15.2 | Catalyst 2960-24TT | 1 |
| ASW2 | Access switch, VTP transparent | Cisco IOSvL2 15.2 | Catalyst 2960-24TT | 1 |
| PC1, PC2 | Desk PCs | VPCS | PC-PT (PC1 behind an IP Phone 7960) | 2 |

**Requirements and licensing** (also in `lab.yaml`):

- Cisco IOSvL2 15.2 — licensed Cisco image, included with CML; CML-Free substitutes IOL-L2 (the tool renames interfaces). Free alternative: Packet Tracer 8.x (Cisco Networking Academy account).
- VPCS — free and open source, built into GNS3.
- Optional: Packet Tracer IP Phone 7960 (power it with the power adapter in its physical view) to see a phone take its voice VLAN from CDP. Emulators have no IP phone image; the voice VLAN is verified from the switch side.
- 5 nodes in total — fits CML-Free.

> **Emulator notes.** IOSvL2 needs `switchport trunk encapsulation dot1q`; a 2960 rejects it
> (dot1q only). On a Packet Tracer 2960 use `Gi0/1`/`Gi0/2` as uplinks and `Fa0/x` for desks.
> IOSvL2 does not run inline power or phone QoS, so `mls qos trust device cisco-phone` is
> not used here; on physical Catalyst access switches add it together with
> `mls qos trust cos` as the QoS module of your platform requires.

## 4. Topology

```mermaid
flowchart TB
    DSW1["DSW1 — VTP server<br/>VLAN 99: 10.0.99.2"]
    ASW1["ASW1 — VTP client<br/>VLAN 99: 10.0.99.11"]
    ASW2["ASW2 — VTP transparent<br/>VLAN 99: 10.0.99.12"]
    PH1["IP phone (PT only)<br/>voice VLAN 20"]
    PC1["PC1 10.0.10.21/24"]
    PC2["PC2 10.0.10.22/24"]
    DSW1 == "Gi0/1 — trunk native 999, allowed 10,20,99 — Gi0/0" === ASW1
    DSW1 == "Gi0/2 — trunk native 999, allowed 10,20,99 — Gi0/0" === ASW2
    ASW1 -- "Gi0/1 access 10 / voice 20" --- PH1
    PH1 -. "PC port (untagged VLAN 10)" .- PC1
    ASW2 -- "Gi0/1 access 10 / voice 20" --- PC2
```

In GNS3/EVE-NG/CML PC1 connects directly to ASW1 Gi0/1 (no phone).

## 5. IP Addressing Table

| Device | Interface | IPv4 address | Default gateway | Description |
|---|---|---|---|---|
| DSW1 | Vlan99 | 10.0.99.2/24 | 10.0.99.254 (future router) | Management SVI |
| ASW1 | Vlan99 | 10.0.99.11/24 | 10.0.99.254 | Management SVI |
| ASW2 | Vlan99 | 10.0.99.12/24 | 10.0.99.254 | Management SVI |
| PC1 | eth0 | 10.0.10.21/24 | 10.0.10.254 | Desk PC, ASW1 |
| PC2 | eth0 | 10.0.10.22/24 | 10.0.10.254 | Desk PC, ASW2 |
| MGMT-PC (optional) | eth0 | 10.0.99.50/24 | 10.0.99.254 | Admin station if you add one in VLAN 99 |
| IP phone (PT) | — | 10.0.20.0/24 (DHCP in Module 12) | 10.0.20.254 | Voice VLAN |

The `.254` gateways are reserved for the inter-VLAN routing added in Module 07.

## 6. VLAN Table

| VLAN | Name | Subnet | Where defined | Ports | Notes |
|---|---|---|---|---|---|
| 10 | USERS | 10.0.10.0/24 | DSW1 (server) → ASW1 by VTP; ASW2 locally | ASW1 Gi0/1–2, ASW2 Gi0/1–2 (data) | Untagged on desk ports |
| 20 | VOICE | 10.0.20.0/24 | same | same ports (voice) | Tagged by the phone, CoS 5 |
| 99 | MGMT | 10.0.99.0/24 | same | SVIs only | Allowed on all trunks |
| 666 | BLACKHOLE | — | same | unused ports | Shut down |
| 999 | NATIVE-UNUSED | — | same | trunk native | No user traffic |

## 7. Configuration Files

| Device | Final solution |
|---|---|
| DSW1 | [configs/final/DSW1.cfg](configs/final/DSW1.cfg) |
| ASW1 | [configs/final/ASW1.cfg](configs/final/ASW1.cfg) |
| ASW2 | [configs/final/ASW2.cfg](configs/final/ASW2.cfg) |

Starting point: factory-default switches (no `configs/initial`). Machine-readable topology: [lab.yaml](lab.yaml).

## 8. Implementation Steps

**Task 1 — Record the factory VTP state (all switches).**

```text
show vtp status
```

Note *VTP Operating Mode* (server by default), *Configuration Revision* (0) and the empty
domain name. A switch with a null domain adopts the domain name of the first VTP
advertisement it receives on a trunk — one reason why default switches are risky.

**Task 2 — Build the VTP server (DSW1).**

```text
configure terminal
 hostname DSW1
 vtp domain ACADEMY
 vtp version 2
 vtp password CHANGE_ME_LAB_ONLY
 vtp mode server
 vlan 10
  name USERS
 vlan 20
  name VOICE
 vlan 99
  name MGMT
 vlan 666
  name BLACKHOLE
 vlan 999
  name NATIVE-UNUSED
 end
show vtp status
```

Each VLAN change increments the configuration revision. Write down the revision
(for example 5 after creating five VLANs plus any renames).

**Task 3 — Configure the trunks (DSW1 Gi0/1–2, ASW1 Gi0/0, ASW2 Gi0/0).**

```text
interface GigabitEthernet0/1
 switchport trunk encapsulation dot1q
 switchport mode trunk
 switchport trunk native vlan 999
 switchport trunk allowed vlan 10,20,99
 switchport nonegotiate
```

VTP, CDP and DTP still use VLAN 1 on the trunk even though VLAN 1 is not in the allowed
list, so VTP keeps working.

**Task 4 — Join ASW1 as a VTP client.** Configure the trunk *first*, then:

```text
vtp domain ACADEMY
vtp version 2
vtp password CHANGE_ME_LAB_ONLY
vtp mode client
```

A client cannot create VLANs (`vlan 50` returns *VTP VLAN configuration not allowed when
device is in CLIENT mode*). After a few seconds `show vlan brief` on ASW1 lists VLANs 10,
20, 99, 666 and 999 and `show vtp status` shows the same revision and MD5 digest as DSW1.

**Task 5 — Keep ASW2 transparent.** Configure `vtp mode transparent` with the same domain,
version and password and create the five VLANs **locally** (see the final config). In
VTPv2 a transparent switch relays VTP advertisements on its trunks but ignores them; its
revision stays 0.

**Task 6 — Desk ports with data and voice VLAN (ASW1, ASW2).**

```text
interface range GigabitEthernet0/1 - 2
 switchport mode access
 switchport access vlan 10
 switchport voice vlan 20
 switchport nonegotiate
 spanning-tree portfast
 spanning-tree bpduguard enable
lldp run
```

The switch advertises VLAN 20 to the phone in CDP (*Appliance VLAN-ID*) and, for
third-party phones, in LLDP-MED network policy TLVs. The phone tags voice with VLAN 20 and
CoS 5; the PC behind it stays untagged in VLAN 10. PortFast is still allowed: the port is an
access port.

**Task 7 — Management plane in VLAN 99 (all switches).**

```text
interface Vlan1
 shutdown
interface Vlan99
 ip address 10.0.99.11 255.255.255.0
 no shutdown
ip default-gateway 10.0.99.254
ip domain-name lab.example.com
crypto key generate rsa modulus 2048
ip ssh version 2
username netadmin privilege 15 algorithm-type scrypt secret <your-lab-secret>
ip access-list standard MGMT-ONLY
 permit 10.0.99.0 0.0.0.255
 deny any log
line vty 0 15
 access-class MGMT-ONLY in
 login local
 transport input ssh
```

An SVI is up/up only when its VLAN exists **and** at least one port in that VLAN (here: a
trunk allowing VLAN 99) is forwarding. RSA keys are not saved in the text configs; generate
them on each switch.

**Task 8 — Hosts.** VPCS: `ip 10.0.10.21/24 10.0.10.254` on PC1 and `ip 10.0.10.22/24 10.0.10.254` on PC2.

**Task 9 — Recommendation.** Write three sentences: which VTP mode you would deploy and why
(see section 13).

## 9. Verification

| Command | What it proves |
|---|---|
| `show vtp status` (all) | Domain ACADEMY, version 2; DSW1 server, ASW1 client with identical revision and MD5 digest; ASW2 transparent with revision 0 |
| `show vtp password` | Same password on all members (a mismatch shows as an MD5 digest mismatch) |
| `show vlan brief` on ASW1 | VLANs learned from the server; desk ports in VLAN 10 |
| `show interfaces trunk` | Trunks on, native 999, allowed and forwarding 10,20,99 |
| `show interfaces Gi0/1 switchport` on ASW1 | Access mode, access VLAN 10, **Voice VLAN: 20** |
| `show cdp neighbors detail` / `show lldp neighbors` | Neighbours on the expected ports; native VLAN 999 advertised |
| `show ip interface brief \| include Vlan` | Vlan1 administratively down, Vlan99 up/up |
| DSW1 `ping 10.0.99.11` and `ssh -l netadmin 10.0.99.12` | Management VLAN crosses both trunks; SSH works |
| `show access-lists MGMT-ONLY` | Matches on the permit line after SSH logins |
| PC1 `ping 10.0.10.22` | VLAN 10 spans ASW1 → DSW1 → ASW2 |

## 10. Expected Output

Representative output (revision numbers, digests and timers will differ):

```text
ASW1# show vtp status
VTP Version capable             : 1 to 3
VTP version running             : 2
VTP Domain Name                 : ACADEMY
VTP Pruning Mode                : Disabled
VTP Traps Generation            : Disabled
Device ID                       : 5000.0002.0000
Configuration last modified by 10.0.99.2 at 12-9-26 10:14:03

Feature VLAN:
--------------
VTP Operating Mode                : Client
Maximum VLANs supported locally   : 1005
Number of existing VLANs          : 10
Configuration Revision            : 5
MD5 digest                        : 0x3A 0x9C 0x11 0x52 0x7E 0x0B 0xD4 0x6F
                                    0x21 0x88 0xC0 0x5A 0x19 0x33 0xE7 0x02
```

```text
ASW1# show interfaces GigabitEthernet0/1 switchport
Name: Gi0/1
Switchport: Enabled
Administrative Mode: static access
Operational Mode: static access
Administrative Trunking Encapsulation: negotiate
Operational Trunking Encapsulation: native
Negotiation of Trunking: Off
Access Mode VLAN: 10 (USERS)
Trunking Native Mode VLAN: 1 (default)
Administrative Native VLAN tagging: enabled
Voice VLAN: 20 (VOICE)
...
```

```text
ASW2# show vtp status | include Operating|Revision
VTP Operating Mode                : Transparent
Configuration Revision            : 0
```

## 11. Troubleshooting Scenarios

**Fault A — VTP revision overwrite (the classic outage)**

- *Break it (lab only):* on ASW2 `vtp mode server`, then create and delete a throw-away VLAN
  until ASW2's revision is higher than DSW1's (`vlan 500` / `no vlan 500`, repeat), then
  `no vlan 10`.
- *Symptoms:* within seconds VLAN 10 disappears from DSW1 and ASW1; desk ports on ASW1 show
  *Access Mode VLAN: 10 (Inactive)*; PC1 ↔ PC2 fails. Logs may show nothing at all.
- *Diagnose:* `show vtp status` on DSW1 — *Configuration last modified by 10.0.99.12* and a
  revision equal to ASW2's.
- *Root cause:* ASW2 joined the domain as a server with the same domain and password and a
  **higher** revision; every switch in the domain adopted its VLAN database.
- *Fix:* set ASW2 back to `vtp mode transparent` (this resets its revision to 0), recreate VLAN
  10 on DSW1 (the revision increases and the change propagates to ASW1). Prevention: before
  connecting any switch, set it transparent (or change its domain name) to zero the revision,
  protect the domain with a password, or use VTPv3 where only the primary server can change
  the database.

**Fault B — Client does not learn VLANs**

- *Break it:* on ASW1 `vtp password Wrong-Lab-Pass` (or `vtp domain ACADEMY2`).
- *Symptoms:* new VLANs created on DSW1 never appear on ASW1; any port assigned to such a
  VLAN is inactive.
- *Diagnose:* `show vtp status` — the MD5 digest differs from DSW1, or the domain differs;
  `show vtp counters` shows received advertisements but no updates applied, or digest errors.
- *Fix:* identical domain (case-sensitive), version and password on every member.

**Fault C — Phones get no service: voice VLAN not carried**

- *Break it:* on DSW1 Gi0/1 `switchport trunk allowed vlan 10,99`.
- *Symptoms:* PCs still work; phones (PT) register on nothing / get no DHCP address because VLAN
  20 stops at ASW1.
- *Diagnose:* `show interfaces trunk` on DSW1 — VLAN 20 absent from the allowed list; on ASW1
  the voice VLAN is configured correctly, which misleads people who only check the access port.
- *Fix:* `switchport trunk allowed vlan add 20`.

**Fault D — Switch unreachable for management**

- *Break it:* on ASW2 `interface Vlan99` → `shutdown`, or remove VLAN 99 from ASW2's
  trunk allowed list.
- *Symptoms:* `ping 10.0.99.12` from DSW1 fails; console still works.
- *Diagnose:* `show ip interface brief | include Vlan99` — *administratively down* (first case)
  or *up/down* (second case: no forwarding port in VLAN 99).
- *Fix:* `no shutdown` on the SVI, or `switchport trunk allowed vlan add 99`.

## 12. Final Solution

DSW1 is the VTP version 2 server of domain ACADEMY with a domain password, ASW1 is a client
that learns VLANs 10, 20, 99, 666 and 999, and ASW2 is transparent with a local copy of the
same VLANs. All trunks are static 802.1Q with native VLAN 999 and allowed VLANs 10, 20, 99.
Desk ports carry data VLAN 10 and voice VLAN 20 with PortFast and BPDU guard. Management is
SSH-only on VLAN 99, restricted by the `MGMT-ONLY` ACL, and the VLAN 1 SVI is shut.
Configs: [DSW1.cfg](configs/final/DSW1.cfg) · [ASW1.cfg](configs/final/ASW1.cfg) ·
[ASW2.cfg](configs/final/ASW2.cfg).

## 13. Lessons Learned

- VTP saves typing but makes the VLAN database a shared, unversioned object: one switch with a higher revision can delete VLANs everywhere. Most enterprises run transparent mode (or `vtp mode off` in VTPv3) and manage VLANs with templates or automation.
- If VTP is required, use VTPv3: only the designated primary server can change the database, which removes the accidental-overwrite risk.
- VTP does not assign ports to VLANs; a client still needs every access port configured locally.
- A voice VLAN keeps the port an access port; the phone, not the switch, tags voice frames. The voice VLAN must also be allowed on every trunk toward the voice gateway.
- Management belongs in its own VLAN with SSH only, an ACL on the VTY lines and VLAN 1 unused; an SVI is only up when its VLAN has a forwarding port.

### References

- Cisco — Configuring VTP (Catalyst 2960-X, 15.2(7)E): <https://www.cisco.com/c/en/us/td/docs/switches/lan/catalyst2960x/software/15-2_7_e/vlan/configuration_guide/b_1527e_vlan_2960x_cg.html>
- Cisco — Configuring Voice VLAN (Catalyst 9300, 17.9): <https://www.cisco.com/c/en/us/td/docs/switches/lan/catalyst9300/software/release/17-9/configuration_guide/vlan/b_179_vlan_9300_cg/configuring_voice_vlan.html>

## 14. Cleanup and Reset

1. **Undo the overwrite test** if you stopped half-way: put ASW2 back in `vtp mode transparent`
   and recreate any VLAN deleted on DSW1.
2. **Reset the switches.** On every switch run `write erase`, `delete flash:vlan.dat` (confirm) and
   `reload` (answer `no` to *Save?*). Deleting `vlan.dat` is essential: VTP mode, domain, password,
   revision and the VLAN database live there and survive `write erase`. After the reload
   `show vtp status` must show server mode, an empty domain and revision 0.
3. **Remove the SSH key pair** with `crypto key zeroize rsa` if the switches are reused for other labs.
4. **Reset the hosts.** VPCS: `clear ip` and restart the node.
5. **Emulator project.** GNS3: delete the project (GUI or *Delete* in `python3 tools/gns3_launcher.py`) or
   rebuild it from scratch with `python3 tools/gns3_lab.py build <lab-dir> --server http://<gns3>:80 --replace`.
   CML: stop, wipe and delete the lab. Packet Tracer: close without saving.
