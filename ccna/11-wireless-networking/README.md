# Module 11 — Wireless Networking

**Scope:** Exam — CCNA 200-301 v1.1 (wireless principles, architectures, AP modes, WLC connectivity, WPA2/WPA3, WLAN GUI configuration).

This module explains how 802.11 wireless LANs work at the RF and MAC layers, how
Cisco builds them (autonomous, controller-based, cloud-managed), how APs and WLCs
connect to the wired network, and how to secure WLANs with WPA2 and WPA3 in
Personal (PSK/SAE) and Enterprise (802.1X) modes.

Prerequisites: [Module 06 — VLANs and Trunking](../06-vlans-and-trunking/README.md)
and [Module 12 — IP Services](../12-ip-services-dhcp-dns-nat-ntp/README.md) (DHCP).

## Learning Objectives

- Explain RF fundamentals: frequency bands, channels, non-overlapping channels, channel width, SNR and RSSI.
- Describe BSS, ESS, IBSS, SSID, BSSID and the 802.11 association process.
- Compare autonomous, lightweight (split-MAC with CAPWAP) and cloud-managed (Meraki) architectures.
- Describe AP modes: local, FlexConnect, monitor, sniffer, rogue detector, SE-Connect, bridge/mesh.
- Connect APs and WLCs to switches correctly (access vs trunk ports, LAG, PoE, DHCP option 43).
- Compare WEP, WPA, WPA2 and WPA3 and their authentication/encryption methods.
- Interpret and configure a WLAN in the WLC GUI using WPA2-PSK (and WPA3-SAE / 802.1X design).
- Troubleshoot AP join failures and client connectivity issues.

## Exam Mapping

| Blueprint (CCNA 200-301 v1.1) | Covered in |
|---|---|
| 1.11 Describe wireless principles (nonoverlapping Wi-Fi channels, SSID, RF, encryption) | RF fundamentals, 802.11 standards |
| 2.6 Compare Cisco wireless architectures and AP modes | Architectures, AP modes; Lab 11-02 (FlexConnect) |
| 2.7 Describe physical infrastructure connections of WLAN components (AP, WLC, access/trunk ports, LAG) | Wired connectivity, Lab 11-01; Lab 11-02 (LAG) |
| 2.8 Describe network device management access (Telnet, SSH, HTTP, HTTPS, console, TACACS+/RADIUS, cloud managed) | WLC management |
| 2.9 Interpret the wireless LAN GUI configuration for client connectivity (WLAN creation, security settings, QoS profiles, advanced settings) | WLC GUI walkthrough, Labs 11-01, 11-02, 11-03 |
| 5.9 Describe wireless security protocols (WPA, WPA2, WPA3) | Wireless security; Lab 11-03 (802.1X troubleshooting) |
| 5.10 Configure and verify WLAN within the GUI using WPA2 PSK | Lab 11-01 |

## Key Concepts

### RF fundamentals

| Band | Channels (common) | Notes |
|---|---|---|
| 2.4 GHz | 1–13 (1–11 in the US); **1, 6, 11** non-overlapping at 20 MHz | Longer range, more interference (Bluetooth, microwaves), only 3 usable channels |
| 5 GHz | 36–165 (UNII-1/2/2e/3); ~25 non-overlapping 20 MHz channels | Some channels need DFS (radar detection); bonds to 40/80/160 MHz |
| 6 GHz (Wi-Fi 6E/7) | 1–233; up to 59 × 20 MHz | WPA3 mandatory, no legacy clients |

- **RSSI** — received signal strength in dBm (−30 excellent, −67 good for voice/video, −80 poor).
- **Noise floor** — background RF energy (e.g. −95 dBm).
- **SNR** = RSSI − noise (25 dB or more is good for data).
- Wider channels give more throughput but fewer non-overlapping channels; in dense
  deployments 20 MHz (2.4 GHz) and 20/40 MHz (5 GHz) are typical.
- Co-channel interference occurs when neighbouring APs share a channel; adjacent-channel
  interference when they use overlapping channels (e.g. 1 and 3 in 2.4 GHz).

### 802.11 standards

| Standard | Wi-Fi name | Bands | Max PHY rate (theoretical) |
|---|---|---|---|
| 802.11b/g | — | 2.4 GHz | 11 / 54 Mbps |
| 802.11a | — | 5 GHz | 54 Mbps |
| 802.11n | Wi-Fi 4 | 2.4 / 5 GHz | 600 Mbps |
| 802.11ac | Wi-Fi 5 | 5 GHz | ~6.9 Gbps |
| 802.11ax | Wi-Fi 6 / 6E | 2.4 / 5 / 6 GHz | ~9.6 Gbps |
| 802.11be | Wi-Fi 7 | 2.4 / 5 / 6 GHz | ~46 Gbps |

### Service sets

| Term | Meaning |
|---|---|
| BSS | One AP and its associated clients; identified by the **BSSID** (AP radio MAC per SSID) |
| ESS | Multiple BSSs with the same SSID joined by a distribution system (the wired LAN); allows roaming |
| IBSS | Ad hoc, client-to-client, no AP |
| SSID | Human-readable WLAN name (up to 32 octets); one AP can broadcast several SSIDs, each mapped to a VLAN |
| Repeater / WGB / bridge | Extends coverage, connects wired devices over Wi-Fi, links buildings |

Association sequence: probe request/response (or passive beacon listening) →
802.11 open authentication → association request/response → security
(4-way handshake for PSK/SAE, or 802.1X/EAP then 4-way handshake for Enterprise) → DHCP.

Wireless is **half-duplex** and uses **CSMA/CA** (collision avoidance with ACKs),
not CSMA/CD.

### Cisco wireless architectures

```mermaid
flowchart LR
    subgraph AUT["Autonomous"]
        A1["Autonomous AP<br/>config per AP<br/>trunk to switch"]
    end
    subgraph CTRL["Controller-based (split MAC)"]
        LAP["Lightweight AP<br/>real-time: beacons, ACKs, encryption"] == "CAPWAP control UDP 5246<br/>data UDP 5247" ==> WLC["WLC<br/>auth, roaming, RF mgmt, policy"]
    end
    subgraph CLOUD["Cloud-managed"]
        MR["Meraki AP"] -. "HTTPS mgmt only" .-> DASH["Meraki cloud dashboard"]
    end
```

| Architecture | Management | Data path | Typical use |
|---|---|---|---|
| Autonomous | Each AP individually (CLI/GUI) | Locally switched by the AP onto VLANs | Very small sites |
| Controller-based (lightweight + WLC) | Centralized on WLC (AireOS 2504/3504/5520 or Catalyst 9800 IOS-XE) | CAPWAP tunnel to WLC (local mode) or local switching (FlexConnect) | Campuses |
| Embedded / Mobility Express / EWC | Controller function runs on an AP or a Catalyst 9000 switch | As controller-based | Branches |
| Cloud (Meraki) | Web dashboard; only management traffic goes to the cloud | Local | Distributed enterprises |

**Split-MAC:** the AP handles time-critical 802.11 functions (beacons, probe
responses, ACKs, retransmissions, encryption); the WLC handles authentication,
association, roaming, RF management (RRM) and security policy. CAPWAP (RFC 5415)
carries control (UDP 5246, DTLS-encrypted) and data (UDP 5247) between them.

Deployment models for WLCs: **unified** (appliance in the data center),
**cloud** (9800-CL in a private/public cloud), **embedded** (in a switch) and
**Mobility Express / EWC** (on an AP).

### AP modes

| Mode | Behaviour |
|---|---|
| Local (default) | Serves clients; all client traffic tunneled to the WLC via CAPWAP; scans other channels briefly |
| FlexConnect | Serves clients; can switch traffic locally to VLANs and keep working if the WAN to the WLC fails |
| Monitor | No clients; dedicated to IDS/rogue detection and location (RTLS) |
| Sniffer | Captures 802.11 frames and forwards them to a host running Wireshark |
| Rogue detector | Radios off; listens on the wired side for MACs of rogue clients via ARP |
| SE-Connect | Spectrum analysis (Cisco CleanAir / spectrum expert) |
| Bridge / Mesh | AP-to-AP backhaul links (outdoor, building-to-building) |
| Flex+Bridge | FlexConnect on mesh APs |

### Wired connectivity of APs and WLCs

| Component | Switch port | Why |
|---|---|---|
| Lightweight AP in local mode | **Access** port in the AP management VLAN, PoE | Client traffic is inside CAPWAP; the switch sees only the AP's IP |
| FlexConnect AP (local switching) | **Trunk** (native = AP management VLAN) | The AP drops client frames onto client VLANs itself |
| Autonomous AP | **Trunk** | Each SSID maps to a VLAN on the AP |
| WLC (AireOS/9800) | **Trunk** carrying management and all WLAN (dynamic interface) VLANs | WLC bridges CAPWAP-decapsulated client traffic onto VLANs |
| WLC with multiple ports | **LAG** = static EtherChannel (`channel-group N mode on`) — AireOS does **not** support LACP/PAgP | Bandwidth and redundancy |

AP discovery of a WLC: broadcast on the local subnet, previously learned/primed WLC
addresses, **DHCP option 43** (vendor-specific, contains WLC IPs), DNS lookup of
`CISCO-CAPWAP-CONTROLLER.<domain>`. Option 43 for one WLC is TLV type `f1`, length
`04` × number of controllers, followed by the IP in hex.

### WLC interfaces and ports (AireOS)

| Term | Meaning |
|---|---|
| Port | Physical Ethernet (distribution system) port |
| Service port | Out-of-band management (not on all models) |
| Management interface | In-band IP for GUI/SSH and CAPWAP termination |
| Virtual interface | Non-routable address (e.g. 192.0.2.1) for DHCP relay/web-auth redirect |
| Dynamic interface | One per client VLAN; a WLAN is mapped to a dynamic interface |

On the Catalyst 9800 (IOS-XE) the equivalent building blocks are the **WLAN profile**,
**policy profile** (VLAN, QoS), **policy tag** (WLAN ↔ policy mapping) and **site / RF tags**
applied to APs.

### Wireless security

| Protocol | Authentication | Encryption / integrity | Status |
|---|---|---|---|
| WEP | Open or shared key (static 40/104-bit key) | RC4 | Broken — never use |
| WPA | PSK or 802.1X | TKIP (RC4 based) + MIC | Deprecated |
| WPA2 | PSK or 802.1X | **AES-CCMP** (128-bit) | Widely deployed; PSK vulnerable to offline dictionary attacks if weak |
| WPA3 | **SAE** (Personal) or 802.1X (Enterprise, optional 192-bit suite) | AES-GCMP-256 / CCMP-128, **PMF mandatory** | Current; forward secrecy, resistant to offline guessing |
| OWE (Enhanced Open) | None | Opportunistic encryption for open/guest SSIDs | Guest networks |

- **Personal** mode uses a pre-shared key (WPA2-PSK) or a password with SAE (WPA3).
- **Enterprise** mode uses **802.1X/EAP** with a RADIUS server: supplicant (client),
  authenticator (WLC/AP), authentication server (e.g. Cisco ISE, Windows NPS). Common EAP
  methods: PEAP-MSCHAPv2, EAP-TLS (certificates both sides), EAP-FAST.
- **Transition mode** (WPA2+WPA3 on one SSID) lets old clients use PSK while new ones use SAE.
- **PMF (802.11w)** protects deauthentication/disassociation management frames.

### Designing SSIDs

Keep the number of SSIDs small (each SSID adds beacon overhead per radio — aim for ≤ 4).

| SSID | Security | VLAN | Purpose |
|---|---|---|---|
| CORP-ENT | WPA2/WPA3-Enterprise (802.1X, RADIUS) | 10 USERS | Domain laptops — per-user identity, dynamic VLAN possible |
| CORP-PSK | WPA2-PSK + WPA3-SAE (transition) | 40 PRINTERS/IoT | Devices without 802.1X support |
| GUEST | WPA2-PSK (rotated) or OWE + web portal | 30 GUEST | Internet only, peer-to-peer blocking |

### WLC GUI — what to interpret (AireOS)

| GUI tab | Key fields |
|---|---|
| WLANs → General | Profile name, SSID, WLAN ID, **Status Enabled**, interface/interface group (VLAN), broadcast SSID |
| WLANs → Security → Layer 2 | Security type (WPA+WPA2/WPA3), WPA2 policy, encryption **AES**, auth key management (**PSK**, 802.1X, SAE, FT), PSK format ASCII/HEX |
| WLANs → Security → AAA Servers | RADIUS authentication/accounting servers for 802.1X |
| WLANs → QoS | QoS profile: **Platinum** (voice), **Gold** (video), **Silver** (best effort, default), **Bronze** (background) |
| WLANs → Advanced | Allow AAA override, session timeout, client exclusion, DHCP address assignment required, FlexConnect local switching, max clients |
| Controller → Interfaces | Management and dynamic interfaces with VLAN ID, IP, gateway, DHCP server |

## Configuration Reference

### Switch port for a lightweight AP (local mode)

```text
interface GigabitEthernet0/2
 description AP1 (local mode) - CAPWAP to WLC
 switchport mode access
 switchport access vlan 99
 spanning-tree portfast
 power inline auto            ! on PoE switches
```

### Switch trunk to a WLC (and optional LAG)

```text
interface range GigabitEthernet1/0/23 - 24
 description WLC-2504 ports 1-2 (LAG)
 switchport mode trunk
 switchport trunk native vlan 999
 switchport trunk allowed vlan 10,30,99
 channel-group 1 mode on      ! AireOS LAG is static: no LACP/PAgP
```

### DHCP pool with option 43 for AP discovery

```text
ip dhcp pool AP-MGMT
 network 10.0.99.0 255.255.255.0
 default-router 10.0.99.1
 option 43 hex f104.0a00.630a  ! f1 = type, 04 = 1 WLC, 0a00630a = 10.0.99.10
```

### AireOS WLC CLI equivalents of the GUI steps

```text
config wlan create 2 CORP-PSK CORP-PSK
config wlan interface 2 printers
config wlan security wpa enable 2
config wlan security wpa wpa2 enable 2
config wlan security wpa wpa2 ciphers aes enable 2
config wlan security wpa akm 802.1x disable 2
config wlan security wpa akm psk enable 2
config wlan security wpa akm psk set-key ascii <passphrase-8-to-63-chars> 2
config wlan qos 2 silver
config wlan enable 2
```

### Catalyst 9800 (IOS-XE) WLAN for WPA2-PSK

```text
wlan CORP-PSK 2 CORP-PSK
 security wpa psk set-key ascii 0 <passphrase>
 no security wpa akm dot1x
 security wpa akm psk
 no shutdown
wireless profile policy PP-PRINTERS
 vlan 40
 no shutdown
wireless tag policy PT-HQ
 wlan CORP-PSK policy PP-PRINTERS
```

## Verification Commands

| Where | Command / GUI page | What to look for |
|---|---|---|
| Switch | `show interfaces status`, `show power inline` | AP ports up in the right VLAN, PoE class and watts delivered |
| Switch | `show interfaces trunk`, `show etherchannel summary` | WLC trunk carries mgmt + client VLANs; LAG bundled `(SU)`, ports `(P)` |
| Router/DHCP | `show ip dhcp binding` | APs and wireless clients received leases from the right pools |
| AireOS WLC | `show ap summary` / GUI Wireless → All APs | AP joined, model, IP, mode |
| AireOS WLC | `show wlan summary` / GUI WLANs | WLAN ID, SSID, status enabled, interface |
| AireOS WLC | `show client summary`, `show client detail <mac>` | Client state RUN, WLAN, VLAN, IP, security policy completed |
| 9800 | `show ap summary`, `show wlan summary`, `show wireless client summary` | Same information on IOS-XE |
| Client | OS Wi-Fi details | SSID, BSSID, channel, RSSI, security type (WPA2-Personal/WPA3) |

## Troubleshooting

```mermaid
flowchart TD
    A["Wireless client cannot connect"] --> B{"Is the AP joined<br/>to the WLC?"}
    B -- No --> B1["Check PoE, AP VLAN, DHCP lease,<br/>option 43 / DNS, CAPWAP UDP 5246-5247 not blocked, time/certs"]
    B -- Yes --> C{"SSID visible?"}
    C -- No --> C1["WLAN disabled, radio policy/band,<br/>broadcast SSID off, AP group/tag missing"]
    C -- Yes --> D{"Authentication OK?"}
    D -- No --> D1["Wrong PSK, WPA3-only vs WPA2 client,<br/>RADIUS shared secret/server unreachable"]
    D -- Yes --> E{"Got IP address?"}
    E -- No --> E1["WLAN mapped to wrong VLAN/interface,<br/>VLAN not allowed on WLC trunk, DHCP scope/relay"]
    E -- Yes --> F["Check gateway, DNS, ACLs, QoS"]
```

| Symptom | Likely cause | Fix |
|---|---|---|
| AP boots but never joins | No route/DHCP to WLC, option 43 wrong, CAPWAP blocked by ACL | Verify DHCP binding, `option 43 hex`, permit UDP 5246/5247 |
| AP joins, then drops repeatedly | Duplicate IP, MTU/fragmentation over WAN, wrong date (cert validity) | Fix addressing, configure NTP on WLC |
| Clients associate but get 169.254.x.x | WLC trunk does not allow the client VLAN, dynamic interface VLAN wrong | `switchport trunk allowed vlan add`, correct interface VLAN |
| LAG ports flap / errdisable | Switch uses LACP while AireOS LAG requires mode `on` | `channel-group N mode on` |
| Old clients cannot join new SSID | WPA3-only SSID | Use WPA2/WPA3 transition mode or a separate SSID |
| Poor throughput in 2.4 GHz | Overlapping channels or 40 MHz width | Use 1/6/11 at 20 MHz, steer clients to 5 GHz |

## Knowledge Check

**Q1.** Which three 2.4 GHz channels are non-overlapping at 20 MHz width?

<details><summary>Answer</summary>

Channels 1, 6 and 11 (in North America; the same three are used worldwide for clean designs).

</details>

**Q2.** What two UDP ports does CAPWAP use, and what does each carry?

<details><summary>Answer</summary>

UDP 5246 carries the DTLS-protected control channel; UDP 5247 carries client data.

</details>

**Q3.** A lightweight AP in local mode connects to a switch. Should the port be access or trunk? Why?

<details><summary>Answer</summary>

Access, in the AP management VLAN. All client traffic is encapsulated in CAPWAP toward the WLC, so the switch only carries the AP's own IP traffic.

</details>

**Q4.** Which AP mode allows client traffic to be switched locally at a branch and to keep working if the WAN link to the WLC fails?

<details><summary>Answer</summary>

FlexConnect (with local switching).

</details>

**Q5.** Which EtherChannel mode must the switch use toward an AireOS WLC LAG?

<details><summary>Answer</summary>

`channel-group N mode on` (static). AireOS does not negotiate LACP or PAgP.

</details>

**Q6.** What encryption does WPA2 use, and what replaces the PSK exchange in WPA3-Personal?

<details><summary>Answer</summary>

WPA2 uses AES-CCMP. WPA3-Personal replaces PSK with SAE (Simultaneous Authentication of Equals), which provides forward secrecy and resists offline dictionary attacks.

</details>

**Q7.** In 802.1X, name the three roles and which device plays each in a WLC-based WLAN.

<details><summary>Answer</summary>

Supplicant = wireless client; authenticator = WLC (AP in some FlexConnect designs); authentication server = RADIUS (e.g. ISE or NPS).

</details>

**Q8.** Which WLC QoS profile is intended for voice traffic?

<details><summary>Answer</summary>

Platinum. Gold is for video, Silver is best effort (default), Bronze is background.

</details>

**Q9.** How does DHCP option 43 help a lightweight AP?

<details><summary>Answer</summary>

It delivers the WLC management IP address(es) to the AP in its DHCP lease, so the AP can send CAPWAP discovery requests across routed networks.

</details>

**Q10.** What is the difference between an SSID and a BSSID?

<details><summary>Answer</summary>

The SSID is the network name shared across APs in an ESS; the BSSID is the MAC address that identifies one AP radio's BSS for that SSID.

</details>

## Labs

| Lab | Level | Purpose | Difficulty |
|---|---|---|---|
| [ccna-lab-11-01-wlc-wlan-wpa2-wpa3](labs/ccna-lab-11-01-wlc-wlan-wpa2-wpa3/README.md) | Fundamentals | Switch/router side for a WLC + lightweight APs, DHCP option 43, WLAN creation in the WLC GUI (PSK, 802.1X, guest) | Intermediate |
| [ccna-lab-11-02-campus-wlc-integration](labs/ccna-lab-11-02-campus-wlc-integration/README.md) | Intermediate | Routed campus integration: static LAG to the WLC, DHCP relay/proxy, per-floor AP groups, two-layer guest isolation, FlexConnect branch AP | Intermediate |
| [ccna-lab-11-03-wireless-troubleshooting](labs/ccna-lab-11-03-wireless-troubleshooting/README.md) | Advanced | Seven-fault hunt: AP join (option 43, native VLAN, controller clock), WLAN-to-VLAN mapping, RADIUS reachability/client, guest ACL order | Advanced |
| [ccna-lab-11-04-rf-math-24ghz-channel-plan](labs/ccna-lab-11-04-rf-math-24ghz-channel-plan/README.md) | Fundamentals | 2.4 GHz channel arithmetic, mW/dBm, EIRP, free-space path loss and link budget; 1/6/11 plan over two floors; static channel/power per AP on the WLC; client RSSI/SNR measurements vs prediction | Beginner |
| [ccna-lab-11-05-5ghz-channel-plan-rf-survey](labs/ccna-lab-11-05-5ghz-channel-plan-rf-survey/README.md) | Intermediate | 5 GHz U-NII/DFS channel inventory, channel-width vs SNR trade-off, DCA list and per-AP width on the WLC, nine-point validation survey, DFS radar event | Intermediate |
| [ccna-lab-11-06-rf-wlan-troubleshooting-wpa2-psk](labs/ccna-lab-11-06-rf-wlan-troubleshooting-wpa2-psk/README.md) | Advanced | Seven faults: adjacent- and co-channel interference, microwave noise, TKIP-only, HEX PSK, wrong interface, radio policy; clean WPA2-PSK rebuild in the WLC GUI | Advanced |

Advanced wireless design is covered in [ENCOR 13 — Enterprise Wireless](../../ccnp-enterprise/encor/13-enterprise-wireless/README.md)
(note: wireless was removed from ENCOR v1.2 and is kept there as supplementary content).

### References

- IEEE 802.11 working group: <https://www.ieee802.org/11/>
- RFC 5415 — CAPWAP Protocol Specification: <https://www.rfc-editor.org/rfc/rfc5415>
- Cisco Wireless Controller Configuration Guide (AireOS 8.10): <https://www.cisco.com/c/en/us/td/docs/wireless/controller/8-10/config-guide/b_cg810.html>
- Cisco Catalyst 9800 Series Configuration Guide: <https://www.cisco.com/c/en/us/support/wireless/catalyst-9800-series-wireless-controllers/products-installation-and-configuration-guides-list.html>
- Wi-Fi Alliance — WPA3: <https://www.wi-fi.org/discover-wi-fi/security>

## ملخص بالعربية

الشبكات اللاسلكية 802.11 تعمل في نطاقات 2.4 و5 و6 جيجاهرتز. في نطاق 2.4 توجد ثلاث
قنوات غير متداخلة فقط هي 1 و6 و11، بينما يوفر نطاق 5 جيجاهرتز عدداً أكبر من القنوات.
الاتصال اللاسلكي نصف مزدوج ويستخدم CSMA/CA.

- **المصطلحات:** الـ SSID هو اسم الشبكة، والـ BSSID هو عنوان MAC لراديو الـ AP، والـ ESS مجموعة APs بنفس الـ SSID تسمح بالتجوال (Roaming).
- **المعماريات:** Autonomous (كل AP يُدار منفرداً)، وController-based حيث تعمل الـ Lightweight AP مع الـ WLC عبر نفق CAPWAP على منافذ UDP 5246 للتحكم و5247 للبيانات، وCloud-managed مثل Meraki.
- **أوضاع الـ AP:** Local (الافتراضي، كل حركة العملاء تُرسل للـ WLC)، وFlexConnect (تحويل محلي في الفروع)، وMonitor وSniffer وRogue Detector وSE-Connect وBridge.
- **التوصيل السلكي:** منفذ Access للـ AP في وضع Local، ومنفذ Trunk للـ WLC وللـ AP في وضع FlexConnect، والـ LAG على AireOS يتطلب `channel-group mode on` لأنه لا يدعم LACP.
- **اكتشاف الـ WLC:** عبر DHCP option 43 أو DNS أو البث المحلي.
- **الأمان:** WEP وWPA قديمان وغير آمنين. WPA2 يستخدم AES-CCMP. WPA3 يستخدم SAE في الوضع الشخصي ويجعل PMF إلزامياً. الوضع المؤسسي Enterprise يعتمد على 802.1X مع خادم RADIUS.
- **واجهة الـ WLC الرسومية:** إنشاء WLAN، ربطها بواجهة/VLAN، اختيار WPA2 مع AES وPSK، وتحديد ملف QoS مثل Platinum للصوت.
