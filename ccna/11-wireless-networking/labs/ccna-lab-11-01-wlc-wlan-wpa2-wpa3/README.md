# Lab 11-01 — WLC-based WLAN with WPA2/WPA3-PSK and an 802.1X Enterprise SSID

| Item | Value |
|---|---|
| Lab ID | `ccna-lab-11-01-wlc-wlan-wpa2-wpa3` |
| Track / Module | CCNA — [11 Wireless Networking](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Intermediate |
| Estimated time | 120 minutes |
| Platforms | GNS3 (via tools/gns3_lab.py), Packet Tracer (WLC-2504 + LAP 3702i), EVE-NG / CML (Catalyst 9800-CL + physical or virtual APs) |
| Requirements | IOSv 15.9 + IOSvL2 15.2 (CML reference images; CML-Free uses IOL/IOL-L2); WLC-2504 + LAPs in Packet Tracer 8.x (free) or 9800-CL + physical APs; Windows Server 2022 NPS (evaluation) or PT AAA |
| Exam mapping | CCNA 200-301 v1.1 — 1.11, 2.6, 2.7, 2.9, 5.9, 5.10 |
| Validation status | Static review — router/switch configs checked by `tools/lint_configs.py`; WLC steps are a documented GUI/CLI procedure, not executed on an emulator |

## 1. Objective

- Connect a WLC (trunk) and lightweight APs (access, PoE) to the wired network correctly.
- Provide VLAN gateways and DHCP, including **option 43** so APs discover the WLC.
- Create dynamic interfaces on the WLC and map WLANs to VLANs.
- Build three WLANs in the WLC GUI: **CORP-PSK** (WPA2-PSK, optionally WPA3-SAE transition),
  **CORP-ENT** (WPA2/WPA3-Enterprise, 802.1X with RADIUS) and **GUEST** (WPA2-PSK, isolated).
- Verify AP join, client association, DHCP and guest isolation.

## 2. Scenario

A head office is replacing consumer-grade Wi-Fi routers with a controller-based
WLAN. Domain laptops must authenticate individually with 802.1X so that leavers can
be disabled centrally; printers and IoT devices that only support a passphrase get a
separate PSK SSID in their own VLAN; visitors get Internet-style access that cannot
reach any internal network. The wired team owns R1 and SW1; you must also document
the WLC procedure for the wireless team.

## 3. Required Devices

| Device | Role | Packet Tracer model | EVE-NG / CML | Qty |
|---|---|---|---|---|
| R1 | Router-on-a-stick, DHCP | ISR4331 (`Gi0/0/0`) or 2911 (`Gi0/0`) | IOSv 15.9 | 1 |
| SW1 | PoE access switch | 3560-24PS (`Fa0/x`, `Gi0/x`) | IOSvL2 15.2 (no PoE) | 1 |
| WLC1 | Wireless LAN controller | WLC-2504 | Catalyst 9800-CL 17.x | 1 |
| AP1, AP2 | Lightweight APs | LAP-PT or 3702i | Catalyst 9100 APs (hardware) | 2 |
| SRV-RAD01 | RADIUS (NPS/ISE/PT AAA) + DNS | Server-PT (AAA + DNS services) | Windows Server 2022 NPS | 1 |
| LAPTOP1 | Wireless client | Laptop-PT with WPC300N card | Windows/Linux client | 1+ |

> **Platform honesty:** virtual 9800-CL cannot join virtual APs in most emulators, so
> end-to-end wireless testing needs Packet Tracer or real APs. Packet Tracer's WLC-2504
> GUI supports WPA2-PSK and WPA2-Enterprise; WPA3 options depend on the PT version —
> configure WPA3 on a real 9800 or AireOS 8.10+ controller.

> **Packet Tracer interface mapping (3560-24PS):** use `Gi0/1` for R1, `Gi0/2` for WLC1,
> `Fa0/1`–`Fa0/2` for AP1/AP2 and `Fa0/3` for SRV-RAD01. The committed IOSvL2 config uses
> `Gi0/0`–`Gi1/0` as in the tables below.

## 4. Topology

```mermaid
flowchart TB
    R1["R1<br/>Gi0/0 subinterfaces .10 .30 .40 .99 .100<br/>DHCP + option 43"] == "Gi0/0 — trunk 10,30,40,99,100 native 999 — Gi0/0" === SW1["SW1<br/>Vlan99 10.0.99.2"]
    SW1 == "Gi0/1 — trunk 10,30,40,99 — port 1" === WLC1["WLC1<br/>mgmt 10.0.99.10 (VLAN 99)"]
    SW1 -- "Gi0/2 access VLAN 99, PoE" --- AP1["AP1 (local mode)<br/>DHCP 10.0.99.100+"]
    SW1 -- "Gi0/3 access VLAN 99, PoE" --- AP2["AP2 (local mode)"]
    SW1 -- "Gi1/0 access VLAN 100" --- RAD["SRV-RAD01<br/>10.0.100.10 RADIUS + DNS"]
    AP1 -. "CAPWAP UDP 5246/5247" .-> WLC1
    AP2 -. "CAPWAP" .-> WLC1
    LAPTOP1["LAPTOP1"] -. "802.11 CORP-ENT / CORP-PSK / GUEST" .- AP1
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | Description |
|---|---|---|---|---|
| R1 | Gi0/0.10 | 10.0.10.1/24 | — | USERS (CORP-ENT clients) |
| R1 | Gi0/0.30 | 10.0.30.1/24 | — | GUEST, ACL GUEST-IN inbound |
| R1 | Gi0/0.40 | 10.0.40.1/24 | — | PRINTERS/IoT (CORP-PSK clients) |
| R1 | Gi0/0.99 | 10.0.99.1/24 | — | MGMT (WLC, APs, SW1) |
| R1 | Gi0/0.100 | 10.0.100.1/24 | — | SERVERS |
| SW1 | Vlan99 | 10.0.99.2/24 | 10.0.99.1 | Switch management |
| WLC1 | management (VLAN 99) | 10.0.99.10/24 | 10.0.99.1 | GUI/SSH, CAPWAP, RADIUS NAS IP |
| WLC1 | dyn. `users` (VLAN 10) | 10.0.10.5/24 | 10.0.10.1 | DHCP server 10.0.10.1 |
| WLC1 | dyn. `guest` (VLAN 30) | 10.0.30.5/24 | 10.0.30.1 | DHCP server 10.0.30.1 |
| WLC1 | dyn. `printers` (VLAN 40) | 10.0.40.5/24 | 10.0.40.1 | DHCP server 10.0.40.1 |
| WLC1 | virtual | 192.0.2.1 | — | Non-routed, DHCP relay / web-auth |
| AP1, AP2 | Gi0 | DHCP 10.0.99.100–254 | 10.0.99.1 | Learn WLC via option 43 |
| SRV-RAD01 | eth0 | 10.0.100.10/24 | 10.0.100.1 | RADIUS (UDP 1812/1813) and DNS |
| Wireless clients | wlan0 | DHCP .10–.254 of their VLAN | .1 | — |

Option 43 value: `f1` (type) `04` (length, one controller) `0a00630a` (10.0.99.10) → `f104.0a00.630a`.

## 6. VLAN Table

| VLAN | Name | Subnet | Gateway | SW1 ports | WLAN |
|---|---|---|---|---|---|
| 10 | USERS | 10.0.10.0/24 | 10.0.10.1 | trunks | CORP-ENT (WLAN ID 1) |
| 30 | GUEST | 10.0.30.0/24 | 10.0.30.1 | trunks | GUEST (WLAN ID 3) |
| 40 | PRINTERS | 10.0.40.0/24 | 10.0.40.1 | trunks | CORP-PSK (WLAN ID 2) |
| 99 | MGMT | 10.0.99.0/24 | 10.0.99.1 | Gi0/2, Gi0/3 (APs), trunks, SVI | — |
| 100 | SERVERS | 10.0.100.0/24 | 10.0.100.1 | Gi1/0, trunk to R1 | — |
| 666 | BLACKHOLE | — | — | Gi1/1–Gi1/3 (shutdown) | — |
| 999 | NATIVE-UNUSED | — | — | native on trunks | — |

## 7. Configuration Files

| Device | Final solution |
|---|---|
| R1 | [configs/final/R1.cfg](configs/final/R1.cfg) |
| SW1 | [configs/final/SW1.cfg](configs/final/SW1.cfg) |
| WLC1 | GUI/CLI procedure in section 8 (Tasks 3–6) |
| SRV-RAD01 | RADIUS client definition in Task 7 |

Machine-readable topology: [lab.yaml](lab.yaml).

## 8. Implementation Steps

**Task 1 — Wired side.** Apply [SW1.cfg](configs/final/SW1.cfg) and [R1.cfg](configs/final/R1.cfg).
Check `show interfaces trunk` on SW1 and `show ip interface brief` on R1.

**Task 2 — WLC initial setup.** In Packet Tracer, connect a PC to the WLC and browse to
the default address, or run the CLI startup wizard on a 9800/AireOS console. Set:
system name `WLC1`, admin user `netadmin` with your own lab password, management
interface 10.0.99.10/24, VLAN **99** (tagged), gateway 10.0.99.1, DHCP server 10.0.99.1,
virtual interface 192.0.2.1, NTP server 10.0.99.1 or your lab NTP source. Accurate time
matters: AP certificates are validated during the CAPWAP DTLS handshake.

**Task 3 — Dynamic interfaces (Controller → Interfaces → New).**

| Name | VLAN | IP | Gateway | Primary DHCP server | Port |
|---|---|---|---|---|---|
| users | 10 | 10.0.10.5 | 10.0.10.1 | 10.0.10.1 | 1 |
| guest | 30 | 10.0.30.5 | 10.0.30.1 | 10.0.30.1 | 1 |
| printers | 40 | 10.0.40.5 | 10.0.40.1 | 10.0.40.1 | 1 |

AireOS CLI equivalent (one interface shown):

```text
config interface create users 10
config interface address dynamic-interface users 10.0.10.5 255.255.255.0 10.0.10.1
config interface port users 1
config interface dhcp dynamic-interface users primary 10.0.10.1
```

**Task 4 — RADIUS server (Security → AAA → RADIUS → Authentication → New).**
Server IP 10.0.100.10, port 1812, shared secret = your lab secret (enter it in the GUI only;
never commit it), Network User + Management enabled as required. Add accounting on 1813.

**Task 5 — WLANs (WLANs → Create New → Go).**

| Field | CORP-ENT | CORP-PSK | GUEST |
|---|---|---|---|
| WLAN ID | 1 | 2 | 3 |
| General → Status | Enabled | Enabled | Enabled |
| General → Interface | users | printers | guest |
| Security → Layer 2 | WPA+WPA2 (and WPA3 on 8.10+/9800) | WPA+WPA2 (WPA3 transition optional) | WPA+WPA2 |
| WPA2 encryption | AES | AES | AES |
| Auth key mgmt | 802.1X (WPA3: 802.1X-SHA256) | **PSK** (+ SAE for WPA3 transition) | PSK |
| PSK format | — | ASCII, 8–63 characters | ASCII, rotated monthly |
| PMF (802.11w) | Optional (Required if WPA3-only) | Optional for transition | Disabled/optional |
| AAA Servers | 10.0.100.10 | — | — |
| QoS | Silver (Gold if video-heavy) | Bronze | Bronze |
| Advanced | Allow AAA override (dynamic VLAN), session timeout 28800 s | DHCP Addr. Assignment required | Peer-to-peer blocking: Drop, client exclusion |

AireOS CLI equivalent for the CORP-PSK WLAN:

```text
config wlan create 2 CORP-PSK CORP-PSK
config wlan interface 2 printers
config wlan security wpa enable 2
config wlan security wpa wpa2 enable 2
config wlan security wpa wpa2 ciphers aes enable 2
config wlan security wpa akm 802.1x disable 2
config wlan security wpa akm psk enable 2
config wlan security wpa akm psk set-key ascii <your-8-to-63-char-passphrase> 2
config wlan qos 2 bronze
config wlan enable 2
```

On a Catalyst 9800 the same WLAN is a WLAN profile + policy profile (VLAN 40) + policy tag;
the QoS levels are set in the policy profile, and WPA3-SAE is `security wpa akm sae`
with `security pmf optional` for transition mode.

**Task 6 — AP join.** Power on AP1/AP2. They obtain 10.0.99.10x from pool AP-MGMT, read
option 43, send CAPWAP discovery to 10.0.99.10 and join. In Wireless → All APs confirm
mode **Local**, then optionally rename APs and set AP groups/tags.

**Task 7 — RADIUS server.** On SRV-RAD01 add WLC1 (10.0.99.10) as a RADIUS client with the
same shared secret, and create a network policy that permits the `Wireless-Users` group with
PEAP-MSCHAPv2 (or EAP-TLS with certificates). In Packet Tracer: Server → Services → AAA,
client name WLC1, IP 10.0.99.10, server type RADIUS, then add user accounts.

**Task 8 — Clients.** Join LAPTOP1 to CORP-PSK with the passphrase, then to CORP-ENT with
a RADIUS user, then to GUEST.

## 9. Verification

| Command / page | What it proves |
|---|---|
| SW1 `show interfaces trunk` | Gi0/0 and Gi0/1 trunking with native 999; VLANs 10,30,40,99 on the WLC trunk |
| SW1 `show power inline` (PoE switch) | APs draw power (class and watts) |
| R1 `show ip dhcp binding` | APs in 10.0.99.100+, clients in .10+ of their VLAN |
| WLC `show ap summary` / Wireless → All APs | AP1 and AP2 joined, mode Local, IP from VLAN 99 |
| WLC `show wlan summary` / WLANs | WLAN 1–3 enabled, mapped to users/printers/guest |
| WLC `show client summary` | LAPTOP1 state Associated/RUN, WLAN ID, protocol 802.11n/ac |
| WLC `show client detail <mac>` | Policy type RSN (WPA2), cipher CCMP (AES), AKM PSK or 802.1X, VLAN |
| Guest client `ping 10.0.10.1` | **Fails** (ACL) |
| Guest client `ping 10.0.30.1`, DNS query to 10.0.100.10 | Succeeds |
| R1 `show access-lists GUEST-IN` | Match counters increase on deny lines |

## 10. Expected Output

Representative output:

```text
R1# show ip dhcp binding
Bindings from all pools not associated with VRF:
IP address      Client-ID/              Lease expiration        Type       State      Interface
                Hardware address/
                User name
10.0.40.10      0100.5079.6668.03       Nov 29 2026 10:14 AM    Automatic  Active     GigabitEthernet0/0.40
10.0.99.100     0100.2a10.33c1.f0       Nov 29 2026 09:58 AM    Automatic  Active     GigabitEthernet0/0.99
10.0.99.101     0100.2a10.33c2.10       Nov 29 2026 09:58 AM    Automatic  Active     GigabitEthernet0/0.99
```

```text
(WLC1) >show ap summary
Number of APs.................................... 2

AP Name   Slots  AP Model              Ethernet MAC       Location   Country  IP Address      Clients
--------  -----  --------------------  -----------------  ---------  -------  --------------  -------
AP1       2      AIR-CAP3702I-A-K9     00:2a:10:33:c1:f0  default    US       10.0.99.100     1
AP2       2      AIR-CAP3702I-A-K9     00:2a:10:33:c2:10  default    US       10.0.99.101     0
```

```text
(WLC1) >show wlan summary
Number of WLANs.................................. 3

WLAN ID  WLAN Profile Name / SSID          Status    Interface Name        PMIPv6 Mobility
-------  --------------------------------  --------  --------------------  ---------------
1        CORP-ENT / CORP-ENT               Enabled   users                 none
2        CORP-PSK / CORP-PSK               Enabled   printers              none
3        GUEST / GUEST                     Enabled   guest                 none
```

```text
R1# show access-lists GUEST-IN
Extended IP access list GUEST-IN
    10 permit udp any eq bootpc any eq bootps
    20 permit udp host 10.0.30.5 eq bootps host 10.0.30.1 eq bootps (6 matches)
    30 permit udp 10.0.30.0 0.0.0.255 host 10.0.100.10 eq domain (12 matches)
    40 deny ip any 10.0.0.0 0.255.255.255 (4 matches)
    50 deny ip any 172.16.0.0 0.15.255.255
    60 deny ip any 192.168.0.0 0.0.255.255
    70 permit ip 10.0.30.0 0.0.0.255 any
```

(Sequence numbers are shown with remarks omitted.)

## 11. Troubleshooting Scenarios

**Fault A — APs never join the WLC**

- *Break it:* on R1 `ip dhcp pool AP-MGMT` → `no option 43`, and make sure the WLC is on a
  different subnet from the APs (or change the AP access VLAN to 10 on SW1).
- *Symptoms:* APs get an address but `show ap summary` shows 0 APs; AP console logs repeated
  CAPWAP discovery messages with no response.
- *Diagnose:* `show ip dhcp binding` (AP has a lease), `show running-config | section AP-MGMT`,
  `show interfaces Gi0/2 switchport` on SW1.
- *Root cause:* layer-3 discovery has no WLC address (no option 43, no DNS entry, no broadcast reach).
- *Fix:* restore `option 43 hex f104.0a00.630a` and the access VLAN 99, then bounce the AP port.

**Fault B — Clients associate but receive no IP address**

- *Break it:* on SW1 Gi0/1 `switchport trunk allowed vlan remove 40`.
- *Symptoms:* CORP-PSK clients authenticate (WLC shows the PSK handshake completed) but stay in
  DHCP_REQD state or self-assign 169.254.x.x; CORP-ENT and GUEST still work.
- *Diagnose:* SW1 `show interfaces trunk` — VLAN 40 missing on Gi0/1; WLC `show client detail`
  shows the client in VLAN 40 without an IP.
- *Fix:* `switchport trunk allowed vlan add 40`.

**Fault C — 802.1X fails on CORP-ENT**

- *Break it:* enter a different RADIUS shared secret on the WLC than on SRV-RAD01.
- *Symptoms:* PSK WLANs work; CORP-ENT clients are repeatedly prompted for credentials; the
  WLC logs RADIUS server timeouts or the NPS log shows "invalid Message-Authenticator".
- *Diagnose:* WLC Monitor → Statistics → RADIUS servers (timeouts/rejects), NPS event log 6273,
  `ping 10.0.100.10` from the WLC.
- *Fix:* set the same shared secret on both sides; confirm UDP 1812/1813 are not filtered.

**Fault D — Guests reach internal servers**

- *Break it:* on R1 `interface Gi0/0.30` → `no ip access-group GUEST-IN in`.
- *Symptoms:* guest client pings 10.0.10.1 and 10.0.100.10 successfully.
- *Fix:* reapply `ip access-group GUEST-IN in`; verify with `show ip interface Gi0/0.30`.

## 12. Final Solution

R1 provides gateways for VLANs 10/30/40/99/100, DHCP pools (with option 43 for APs) and a
guest isolation ACL. SW1 trunks VLANs to R1 and the WLC (native 999) and puts local-mode APs
on PoE access ports in VLAN 99. WLC1 has a tagged management interface in VLAN 99, dynamic
interfaces in VLANs 10/30/40 and three WLANs: CORP-ENT (802.1X via RADIUS 10.0.100.10),
CORP-PSK (WPA2-PSK, optional WPA3-SAE transition) and GUEST (WPA2-PSK, peer-to-peer
blocking). Configs: [R1](configs/final/R1.cfg) · [SW1](configs/final/SW1.cfg).

## 13. Lessons Learned

- Local-mode APs belong on access ports; WLCs and FlexConnect APs need trunks.
- Option 43 (or DNS `CISCO-CAPWAP-CONTROLLER`) is what lets APs find a WLC across subnets.
- A WLAN works only if its VLAN exists end to end: dynamic interface → WLC trunk → switch → gateway → DHCP.
- Use 802.1X for user devices; reserve PSK SSIDs for devices that cannot do 802.1X and rotate the key.
- WPA3 transition mode eases migration; WPA3-only SSIDs lock out older clients.
- Never commit PSKs or RADIUS secrets — they live in the controller and the secrets vault only.

> **ملاحظة:** الـ AP في وضع Local يوصل بمنفذ Access لأن حركة العملاء تمر داخل نفق CAPWAP إلى الـ WLC، أما الـ WLC نفسه فيوصل بمنفذ Trunk.

## 14. Cleanup and Reset

1. **WLC1:** delete WLANs 1–3, the RADIUS server entry and the dynamic interfaces `users`, `guest`, `printers` (or `clear config` + `reset system` on AireOS for a factory reset; in Packet Tracer delete the WLC).
2. **SRV-RAD01:** remove the RADIUS client WLC1 and the wireless network policy, or revert the VM to its pre-lab checkpoint; delete test user accounts.
3. **R1 / SW1:** `clear ip dhcp binding *` to release AP and client leases; for a full reset `write erase`, `delete flash:vlan.dat` on SW1, and `reload` without saving.
4. **Emulator:** delete the GNS3 project or rebuild it with `python3 tools/gns3_lab.py build ccna/11-wireless-networking/labs/ccna-lab-11-01-wlc-wlan-wpa2-wpa3 --replace`; in CML Stop → Wipe → Delete. Keep any `.pkt` file outside the repository.
