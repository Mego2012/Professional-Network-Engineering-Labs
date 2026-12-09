# Lab 11-02 — Campus WLC Integration: LAG, DHCP Relay, AP Groups, Guest Isolation and a FlexConnect Branch

| Item | Value |
|---|---|
| Lab ID | `ccna-lab-11-02-campus-wlc-integration` |
| Track / Module | CCNA — [11 Wireless Networking](../../README.md) |
| Level | 2 Intermediate |
| Difficulty | Intermediate |
| Estimated time | 150 minutes |
| Platforms | Packet Tracer (end-to-end), GNS3 / EVE-NG / CML (wired side + 9800-CL GUI; no APs) |
| Requirements | Cisco IOSv 15.9 + IOSvL2 15.2 (CML reference images; CML-Free uses IOL/IOL-L2); WLC-2504 + LAP in Packet Tracer 8.x (free) or Catalyst 9800-CL + physical APs. 9 nodes — exceeds CML-Free |
| Exam mapping | CCNA 200-301 v1.1 — 2.6, 2.7, 2.9, 4.6, 5.10 |
| Validation status | Static review — not executed on an emulator; WLC steps are a documented GUI/CLI procedure |

## 1. Objective

- Integrate a WLC into a **routed** campus: multilayer-switch gateways, a central DHCP server reached by relay, and a WLC uplink built as a **static LAG** (`mode on`).
- Serve one corporate SSID in **two VLANs** by mapping it per floor with AP groups (AireOS) / policy tags (9800).
- Isolate a guest SSID twice: at Layer 2 on the WLC (peer-to-peer blocking) and at Layer 3 on the switch (inbound ACL that still permits DHCP).
- Run a branch AP in **FlexConnect** mode: corporate traffic switched locally in the branch VLAN, guest traffic tunnelled back to HQ.
- Explain where each DHCP request goes (WLC DHCP proxy vs switch relay vs branch router relay) and verify every path.

## 2. Scenario

Lab 11-01 built a single-site WLAN behind a router-on-a-stick. The company now
has a two-floor HQ with a multilayer distribution switch and a small branch
connected over a WAN. Requirements from the network design review:

- One SSID, `CORP` (WPA2-PSK in this lab — 802.1X is covered in Labs 11-01 and 11-03), but each floor gets its own /24 so that broadcast domains stay small.
- `GUEST` users must not reach any private address and must not see each other.
- All IP addressing comes from one central DHCP server (R1); no DHCP on access devices.
- The WLC must survive the loss of one uplink cable.
- The branch must keep corporate Wi-Fi traffic local (no hairpin over the WAN); guest traffic must exit at HQ.

## 3. Required Devices

| Device | Role | Packet Tracer model | GNS3 / EVE-NG / CML | Qty |
|---|---|---|---|---|
| R1 | Central DHCP server, WAN hub | ISR 4331 | IOSv 15.9 | 1 |
| DSW1 | HQ multilayer switch, PoE for APs | Catalyst 3650-24PS (add power supply) | IOSvL2 15.2 (no PoE) | 1 |
| WLC1 | Wireless LAN controller | WLC-2504 | Catalyst 9800-CL 17.x | 1 |
| AP1, AP2 | Local-mode APs, floors 1 and 2 | LAP-PT / 3702i | Physical Cisco APs only | 2 |
| BR1-R1 | Branch router (ROAS) | ISR 4331 | IOSv 15.9 | 1 |
| BR1-SW1 | Branch PoE switch | Catalyst 3560-24PS | IOSvL2 15.2 (no PoE) | 1 |
| AP3 | FlexConnect branch AP | LAP-PT / 3702i | Physical Cisco AP only | 1 |
| LAPTOP1 | Wireless client | Laptop-PT + WPC300N | Physical client | 1+ |

Requirements, licences and platform limits:

- **IOSv / IOSvL2** are CML reference-platform images (CML Personal/Enterprise); GNS3/EVE-NG need legally obtained images. CML-Free (IOL-XE/IOL-L2 via `tools/cml_lab.py --profile free`) allows 5 nodes — this lab's 6 emulated nodes do not fit.
- **WLC:** Packet Tracer 8.x (free with a Networking Academy account) includes the WLC-2504 with an AireOS-style GUI. The Catalyst 9800-CL virtual controller is downloadable with a Cisco account; check Cisco's current licensing/evaluation terms before use.
- **Access points cannot be emulated** in GNS3, CML or EVE-NG: `tools/gns3_lab.py` and `tools/cml_lab.py` skip AP1–AP3 and the wireless association. For an end-to-end test use Packet Tracer, or bridge the emulator to a physical switch with real APs.
- Packet Tracer's WLC model does not implement every AireOS feature; if a menu described below (LAG, AP groups, FlexConnect VLAN mapping) is missing in your PT version, do that task on a 9800-CL or real controller and keep the rest in PT.

> **Packet Tracer mapping:** 3650 `Gi1/0/1` = DSW1 `Gi0/0` (routed), `Gi1/0/2-3` = Po1
> members, `Gi1/0/5-6` = AP1/AP2. 3560 `Gi0/1` = BR1-SW1 uplink, `Fa0/1` = AP3. ISR 4331
> `Gi0/0/0` = `Gi0/0`. Omit `switchport trunk encapsulation dot1q` on the 3650.

## 4. Topology

```mermaid
flowchart TB
    subgraph HQ["HQ - site 0"]
        R1["R1<br/>Lo0 10.0.0.1 DHCP server"]
        DSW1["DSW1 ip routing<br/>Vlan10 .1 / Vlan11 .1 / Vlan30 .1 / Vlan99 .1<br/>helper 10.0.0.1"]
        WLC1["WLC1<br/>mgmt 10.0.99.10 VLAN 99"]
        AP1["AP1 floor 1<br/>local mode"]
        AP2["AP2 floor 2<br/>local mode"]
    end
    subgraph BR["Branch 1 - site 1"]
        BRR["BR1-R1<br/>Gi0/0.10 10.1.10.1<br/>Gi0/0.99 10.1.99.1"]
        BRSW["BR1-SW1"]
        AP3["AP3 FlexConnect"]
    end
    R1 -- "Gi0/0 .1 — Gi0/0 .2<br/>10.255.0.0/30" --- DSW1
    DSW1 == "Po1 static LAG (Gi0/1-2 — ports 1-2)<br/>trunk 10,11,30,99 native 999" === WLC1
    DSW1 -- "Gi1/0 access 99" --- AP1
    DSW1 -- "Gi1/1 access 99" --- AP2
    R1 -- "Gi0/1 .1 — Gi0/1 .2<br/>WAN 10.255.1.0/30" --- BRR
    BRR == "Gi0/0 — Gi0/0 trunk 10,99" === BRSW
    BRSW -- "Gi0/1 trunk native 99, allowed 10,99" --- AP3
    AP1 -. "CAPWAP" .-> WLC1
    AP2 -. "CAPWAP" .-> WLC1
    AP3 -. "CAPWAP over WAN<br/>(control + GUEST data)" .-> WLC1
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | Description |
|---|---|---|---|---|
| R1 | Lo0 | 10.0.0.1/32 | — | Router ID, DHCP server address for every relay |
| R1 | Gi0/0 | 10.255.0.1/30 | — | To DSW1 |
| R1 | Gi0/1 | 10.255.1.1/30 | — | WAN to BR1-R1 |
| DSW1 | Gi0/0 (routed) | 10.255.0.2/30 | — | To R1 |
| DSW1 | Vlan10 / Vlan11 | 10.0.10.1/24 / 10.0.11.1/24 | — | CORP floor 1 / floor 2 |
| DSW1 | Vlan30 | 10.0.30.1/24 | — | GUEST, ACL GUEST-IN |
| DSW1 | Vlan99 / Vlan100 | 10.0.99.1/24 / 10.0.100.1/24 | — | MGMT / SERVERS |
| WLC1 | management (VLAN 99) | 10.0.99.10/24 | 10.0.99.1 | GUI, CAPWAP |
| WLC1 | `users-f1` (VLAN 10) | 10.0.10.5/24 | 10.0.10.1 | DHCP server 10.0.0.1 |
| WLC1 | `users-f2` (VLAN 11) | 10.0.11.5/24 | 10.0.11.1 | DHCP server 10.0.0.1 |
| WLC1 | `guest` (VLAN 30) | 10.0.30.5/24 | 10.0.30.1 | DHCP server 10.0.0.1 |
| WLC1 | virtual | 192.0.2.1 | — | Non-routed |
| AP1, AP2 | Gi0 | DHCP 10.0.99.100+ | 10.0.99.1 | Option 43 → 10.0.99.10 |
| BR1-R1 | Gi0/0.10 / Gi0/0.99 | 10.1.10.1/24 / 10.1.99.1/24 | — | Branch users / AP management, helper 10.0.0.1 |
| BR1-R1 | Gi0/1 | 10.255.1.2/30 | 10.255.1.1 | WAN |
| BR1-SW1 | Vlan99 | 10.1.99.2/24 | 10.1.99.1 | Management |
| AP3 | Gi0 (native VLAN 99) | DHCP 10.1.99.100+ | 10.1.99.1 | Option 43 → 10.0.99.10 |
| Clients | wlan0 | DHCP .21+ of their VLAN | .1 | — |

## 6. VLAN Table

| VLAN | Name | Subnet | Gateway | Where it is carried | Mapped from |
|---|---|---|---|---|---|
| 10 | USERS-F1 | 10.0.10.0/24 | DSW1 Vlan10 | Po1 | CORP on AP group FLOOR1 (AP1) |
| 11 | USERS-F2 | 10.0.11.0/24 | DSW1 Vlan11 | Po1 | CORP on AP group FLOOR2 (AP2) |
| 30 | GUEST | 10.0.30.0/24 | DSW1 Vlan30 | Po1 | GUEST on every AP (central switching) |
| 99 | MGMT | 10.0.99.0/24 | DSW1 Vlan99 | Po1, AP1/AP2 access ports | WLC management, AP CAPWAP |
| 100 | SERVERS | 10.0.100.0/24 | DSW1 Vlan100 | Gi0/3 | Used by Lab 11-03 |
| 10 (branch) | USERS | 10.1.10.0/24 | BR1-R1 Gi0/0.10 | BR1-SW1 trunks | CORP on AP3, FlexConnect local switching |
| 99 (branch) | MGMT | 10.1.99.0/24 | BR1-R1 Gi0/0.99 | native on the AP3 trunk | AP3 management |
| 666 / 999 | BLACKHOLE / NATIVE-UNUSED | — | — | unused ports / trunk native | — |

## 7. Configuration Files

| Device | Final solution |
|---|---|
| R1 | [configs/final/R1.cfg](configs/final/R1.cfg) |
| DSW1 | [configs/final/DSW1.cfg](configs/final/DSW1.cfg) |
| BR1-R1 | [configs/final/BR1-R1.cfg](configs/final/BR1-R1.cfg) |
| BR1-SW1 | [configs/final/BR1-SW1.cfg](configs/final/BR1-SW1.cfg) |
| WLC1 | GUI/CLI procedure in section 8 (Tasks 3–8) — controller configs are not stored as files |

Machine-readable topology: [lab.yaml](lab.yaml).

## 8. Implementation Steps

The WLC steps use the AireOS GUI (Packet Tracer WLC-2504, AireOS 8.x) with CLI
equivalents. A Catalyst 9800 equivalent is given at the end of each task; check the
[Catalyst 9800 configuration guide](https://www.cisco.com/c/en/us/support/wireless/catalyst-9800-series-wireless-controllers/products-installation-and-configuration-guides-list.html)
for the exact screens of your release.

**Task 1 — Wired network.** Apply the four configs. Check:

```text
DSW1# show etherchannel summary          ! Po1(SU) appears only once the WLC LAG is up
DSW1# show ip interface brief | include Vlan
R1#   show ip route static
BR1-R1# ping 10.0.0.1 source GigabitEthernet0/0.99
```

**Task 2 — WLC initial setup.** Start-up wizard or GUI: system name `WLC1`, admin
`netadmin` with your own lab password (never stored in the repository),
management interface 10.0.99.10/24 tagged VLAN 99, gateway 10.0.99.1, DHCP server
10.0.0.1, virtual interface 192.0.2.1, NTP server 10.0.0.1 or your lab NTP source.

**Task 3 — LAG.** *Controller → General → LAG Mode on next reboot: Enabled → Apply*,
save and reboot. CLI: `config lag enable`, `save config`, `reset system`. With LAG
enabled all interfaces use "port 1" logically and the controller load-shares over
both physical ports. AireOS does not negotiate LACP/PAgP, which is why DSW1 uses
`channel-group 1 mode on`.
*9800-CL:* a virtual controller normally uses a single virtual trunk port; skip LAG
or consult the 9800 port-channel documentation for your release.

**Task 4 — Dynamic interfaces** (*Controller → Interfaces → New*), all on port 1:

| Name | VLAN | IP / mask | Gateway | Primary DHCP server |
|---|---|---|---|---|
| users-f1 | 10 | 10.0.10.5 /24 | 10.0.10.1 | 10.0.0.1 |
| users-f2 | 11 | 10.0.11.5 /24 | 10.0.11.1 | 10.0.0.1 |
| guest | 30 | 10.0.30.5 /24 | 10.0.30.1 | 10.0.0.1 |

```text
config interface create users-f2 11
config interface address dynamic-interface users-f2 10.0.11.5 255.255.255.0 10.0.11.1
config interface dhcp dynamic-interface users-f2 primary 10.0.0.1
```

DHCP path: with **DHCP proxy** enabled (*Controller → Advanced → DHCP*, CLI
`show dhcp proxy`) the WLC itself unicasts client requests to 10.0.0.1 from the
dynamic-interface address; with proxy disabled the client broadcast is bridged into
the VLAN and DSW1's `ip helper-address` relays it. Both work here — that is why the
guest ACL permits `10.0.30.5 → 10.0.0.1` on UDP 67.

**Task 5 — WLANs** (*WLANs → Create New → Go*):

| Field | CORP (ID 1) | GUEST (ID 2) |
|---|---|---|
| General → Interface | users-f1 (default mapping) | guest |
| Security → Layer 2 | WPA2, AES, AKM PSK | WPA2, AES, AKM PSK |
| PSK | your lab passphrase (8–63 chars, GUI only) | separate guest passphrase |
| QoS | Silver | Bronze |
| Advanced → P2P Blocking Action | Disabled | **Drop** |
| Advanced → FlexConnect Local Switching | **Enabled** | Disabled (central) |

CLI for the guest isolation and local switching settings:

```text
config wlan peer-blocking drop 2
config wlan flexconnect local-switching 1 enable
```

**Task 6 — AP groups (per-floor VLANs).** *WLANs → Advanced → AP Groups → Add Group*:
`FLOOR1` and `FLOOR2`. Edit `FLOOR2` → *WLANs* tab → *Add New* → WLAN `CORP`,
interface `users-f2`; add `GUEST` → `guest`. Edit `FLOOR1` the same way with
`users-f1`. On the *APs* tab add AP1 to FLOOR1 and AP2 to FLOOR2 (the APs reboot).

```text
config wlan apgroup add FLOOR2
config wlan apgroup interface-mapping add FLOOR2 1 users-f2
config ap group-name FLOOR2 AP2
```

*9800:* create two policy profiles (VLAN 10 and VLAN 11) and two policy tags that
map the CORP WLAN profile to each; assign the tags to AP1/AP2.

**Task 7 — FlexConnect branch AP.** After AP3 joins (it gets 10.1.99.x via the
BR1-R1 relay and option 43): *Wireless → All APs → AP3 → General → AP Mode:
FlexConnect* (AP reboots). Then *FlexConnect* tab → *VLAN Support* checked, *Native
VLAN ID* 99 → Apply → *VLAN Mappings*: WLAN 1 (CORP) → VLAN 10.

```text
config ap mode flexconnect AP3
config ap flexconnect vlan enable AP3
config ap flexconnect vlan native 99 AP3
config ap flexconnect vlan wlan 1 10 AP3
```

CORP clients on AP3 are bridged by the AP into branch VLAN 10 (gateway BR1-R1,
DHCP via BR1-R1's relay); GUEST is not locally switched, so it is tunnelled in
CAPWAP to WLC1 and leaves in HQ VLAN 30.
*9800:* a flex profile with native VLAN 99 and VLAN 10, a site tag with *Enable
Local Site* unchecked, and a policy profile with central switching/DHCP disabled
for CORP.

**Task 8 — AP join and clients.** Confirm all three APs joined, then associate
LAPTOP1 to CORP near AP1, near AP2 and near AP3, and to GUEST. Record the
address each time.

## 9. Verification

| Command / page | Device | What it proves |
|---|---|---|
| `show etherchannel summary` | DSW1 | `Po1(SU)`, Gi0/1 and Gi0/2 `(P)`, protocol `-` (static) |
| `show lag summary` | WLC1 | LAG enabled |
| `show ip dhcp binding` | R1 | APs in 10.0.99.100+ and 10.1.99.100+; clients in the right pool per floor/site |
| `show ip dhcp server statistics` | R1 | Relayed DISCOVER/REQUEST counters increasing |
| `show ap summary` / *Wireless → All APs* | WLC1 | AP1, AP2 local; AP3 FlexConnect; all joined |
| `show wlan apgroups` | WLC1 | FLOOR1: CORP→users-f1; FLOOR2: CORP→users-f2 |
| `show ap config general AP3` | WLC1 | AP mode FlexConnect, native VLAN 99, WLAN 1 → VLAN 10 |
| `show client detail <mac>` | WLC1 | Client VLAN / interface; for AP3 CORP clients "local switching" |
| `show access-lists GUEST-IN` | DSW1 | Deny counters increase when a guest tests a private address |
| Guest client → another guest client | client | Fails (P2P blocking) |
| Guest client → 10.0.10.1, 10.0.100.1 | client | Fails (ACL); → 10.0.30.1 works |

## 10. Expected Output

Representative output:

```text
DSW1# show etherchannel summary | begin Group
Group  Port-channel  Protocol    Ports
------+-------------+-----------+-----------------------------------------------
1      Po1(SU)          -        Gi0/1(P)    Gi0/2(P)
```

```text
R1# show ip dhcp binding
Bindings from all pools not associated with VRF:
IP address      Client-ID/              Lease expiration        Type       State      Interface
                Hardware address/
                User name
10.0.10.21      0100.1a2b.3c4d.01       Dec 10 2026 10:02 AM    Automatic  Active     GigabitEthernet0/0
10.0.11.21      0100.1a2b.3c4d.01       Dec 10 2026 10:09 AM    Automatic  Active     GigabitEthernet0/0
10.0.99.100     0100.2a10.33c1.f0       Dec 10 2026 09:41 AM    Automatic  Active     GigabitEthernet0/0
10.0.99.101     0100.2a10.33c2.10       Dec 10 2026 09:41 AM    Automatic  Active     GigabitEthernet0/0
10.1.10.21      0100.1a2b.3c4d.01       Dec 10 2026 10:15 AM    Automatic  Active     GigabitEthernet0/1
10.1.99.100     0100.2a10.33c3.30       Dec 10 2026 09:44 AM    Automatic  Active     GigabitEthernet0/1
```

```text
(WLC1) >show ap summary
Number of APs.................................... 3

AP Name   Slots  AP Model              Ethernet MAC       Location   Country  IP Address      Clients
--------  -----  --------------------  -----------------  ---------  -------  --------------  -------
AP1       2      AIR-CAP3702I-A-K9     00:2a:10:33:c1:f0  floor-1    US       10.0.99.100     1
AP2       2      AIR-CAP3702I-A-K9     00:2a:10:33:c2:10  floor-2    US       10.0.99.101     0
AP3       2      AIR-CAP3702I-A-K9     00:2a:10:33:c3:30  branch-1   US       10.1.99.100     0
```

The same laptop (one MAC) received three different addresses as it moved: floor 1,
floor 2 and the branch — the SSID is the same, the VLAN mapping is not.

## 11. Troubleshooting Scenarios

**Fault A — LAG mode mismatch**

- *Break it:* DSW1 `interface range Gi0/1 - 2` → `channel-group 1 mode active`.
- *Symptoms:* Po1 does not bundle (members `(I)` stand-alone or `(s)` suspended depending on the release); the WLC may lose connectivity or flap; APs drop.
- *Diagnose:* `show etherchannel summary`, `show lacp neighbor` (no partner — the WLC sends no LACPDUs).
- *Root cause:* AireOS LAG is static only.
- *Fix:* `no channel-group 1`, then `channel-group 1 mode on` on both members.

**Fault B — Floor-2 clients get no address**

- *Break it:* DSW1 `interface Po1` → `switchport trunk allowed vlan remove 11`.
- *Symptoms:* CORP works on floor 1 but clients near AP2 stay without an IP; WLC shows them in DHCP_REQD state on `users-f2`.
- *Diagnose:* `show interfaces trunk` on DSW1 (VLAN 11 missing on Po1); `show interfaces vlan 11` — the SVI may stay up only if another port carries VLAN 11 (here none, so it goes up/down and `C 10.0.11.0/24` disappears).
- *Fix:* `switchport trunk allowed vlan add 11` on Po1.

**Fault C — Branch AP never joins**

- *Break it:* BR1-R1 `interface Gi0/0.99` → `no ip helper-address 10.0.0.1`.
- *Symptoms:* AP3 has no IP (or falls back to a self-assigned address) and does not appear in `show ap summary`.
- *Diagnose:* R1 `show ip dhcp binding | include 10.1.99` (empty); BR1-R1 `show ip interface Gi0/0.99 | include Helper`.
- *Fix:* restore the helper; bounce BR1-SW1 Gi0/1 to restart the AP.

**Fault D — Guests lose DHCP after "tightening" the ACL**

- *Break it:* DSW1 `ip access-list extended GUEST-IN` → `no permit udp host 10.0.30.5 eq bootps host 10.0.0.1 eq bootps`.
- *Symptoms:* with DHCP proxy enabled on the WLC, guests associate but get no address; with proxy disabled they still work.
- *Diagnose:* `show access-lists GUEST-IN` — the `deny ip any 10.0.0.0 0.255.255.255` counter increases with each attempt; WLC `show dhcp proxy`.
- *Root cause:* the WLC's proxied DHCP request enters Vlan30 from 10.0.30.5 towards the private server address and is denied.
- *Fix:* restore the permit entry above the deny lines.

**Fault E — Branch corporate traffic hairpins over the WAN**

- *Break it:* WLC1 WLAN CORP → *Advanced* → uncheck *FlexConnect Local Switching*.
- *Symptoms:* branch clients on CORP receive HQ addresses (10.0.10.x) instead of 10.1.10.x; WAN utilisation rises.
- *Diagnose:* `show client detail <mac>` (VLAN/interface is users-f1), R1 `show ip dhcp binding`.
- *Fix:* re-enable local switching on the WLAN and check AP3's VLAN mapping.

## 12. Final Solution

R1 is the single DHCP server (pools per VLAN and site, option 43 for both AP pools).
DSW1 routes the HQ VLANs, relays DHCP, bundles the WLC uplinks into a static LAG,
and filters guest traffic with GUEST-IN. WLC1 maps CORP to `users-f1` or `users-f2`
by AP group and GUEST to `guest` with peer-to-peer blocking. AP3 runs FlexConnect
with native VLAN 99 and switches CORP locally into branch VLAN 10, while GUEST is
tunnelled to HQ. Configs: [R1](configs/final/R1.cfg) · [DSW1](configs/final/DSW1.cfg) ·
[BR1-R1](configs/final/BR1-R1.cfg) · [BR1-SW1](configs/final/BR1-SW1.cfg).

## 13. Lessons Learned

- An SSID is not a VLAN: AP groups / policy tags let one SSID land in different VLANs per location.
- AireOS LAG is static (`mode on`); a negotiation protocol on the switch side breaks it.
- Know which device sends each DHCP request (client broadcast relayed by the gateway, WLC DHCP proxy, or branch relay) — ACLs and helpers must allow every path.
- FlexConnect needs a trunk with the AP management VLAN as native; locally switched WLANs need a VLAN mapping that exists on the branch switch and router.
- Guest isolation belongs in two places: the WLC (client-to-client) and the first Layer 3 hop (to internal networks).
- Physical APs are required for real RF tests — plan lab time on Packet Tracer or hardware for that part.

> **ملاحظة:** الـ SSID ليس VLAN؛ يمكن ربط نفس الـ SSID بـ VLAN مختلفة لكل طابق عبر AP Groups، وفي الفروع يتيح وضع FlexConnect تحويل حركة المستخدمين محلياً دون المرور عبر الـ WAN.

## 14. Cleanup and Reset

1. **WLC1:** delete the AP groups (*WLANs → Advanced → AP Groups*, move the APs back to `default-group` first), delete WLANs 1–2, the dynamic interfaces `users-f1`, `users-f2`, `guest`, and disable LAG if the controller is reused (`config lag disable`, `save config`, `reset system`). For a full factory reset use `clear config` then `reset system` (AireOS) — or, in Packet Tracer, delete and re-add the WLC.
2. **APs:** set AP3 back to local mode (`config ap mode local AP3`) or factory-reset the APs per their documentation; in Packet Tracer simply delete them.
3. **Wired devices:** `write erase` and `reload` without saving on R1, DSW1, BR1-R1 and BR1-SW1 (switches also `delete flash:vlan.dat`), or clear R1's leases only with `clear ip dhcp binding *`.
4. **Emulator:** delete the GNS3 project or rebuild it with `python3 tools/gns3_lab.py build ccna/11-wireless-networking/labs/ccna-lab-11-02-campus-wlc-integration --replace`; in CML Stop → Wipe → Delete the lab. Save a copy of the `.pkt` file only outside the repository (binary project files are not committed).
