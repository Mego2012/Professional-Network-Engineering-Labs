# Module 13 — Enterprise Wireless (RF, Roaming, WLC and AP Modes, 802.1X/WPA3)

**Scope:** Supplementary — beyond the current exam blueprint. Wireless was **removed from ENCOR 350-401 in v1.2** (live 2026-03-19); enterprise wireless is now covered by Cisco's wireless-specific certification exams (CCNP Enterprise wireless concentration). It was objectives 1.3 (deployment models), 3.3 (wireless) and 5.4 (wireless security) in ENCOR v1.1. Check the [official Cisco exam pages](https://learningnetwork.cisco.com/s/encor-exam-topics) for the current mapping.

This module stays in the ENCOR track because every enterprise network engineer still
has to design switch ports for APs, integrate WLCs with AAA and troubleshoot roaming.

## Learning Objectives

- Explain RF fundamentals: bands, channels, channel width, dBm/mW, RSSI, SNR, EIRP, antennas and interference.
- Compare WLC deployment models (centralized, FlexConnect, SD-Access fabric, embedded/cloud) and AP modes.
- Describe CAPWAP AP discovery and join, and the Catalyst 9800 profile/tag configuration model.
- Explain intra- and inter-controller roaming (L2 and L3/anchor-foreign) and the 802.11r/k/v amendments.
- Configure WPA2/WPA3-Personal and WPA3-Enterprise WLANs with 802.1X/EAP against RADIUS.
- Configure the wired side: AP access ports, FlexConnect trunks, WLC uplinks and DHCP option 43.

## Exam Mapping

| Topic | ENCOR v1.1 (retired) | Status in ENCOR v1.2 |
|---|---|---|
| Wireless deployment models | 1.3 | Removed — Supplementary |
| Layer 1 RF, AP modes, AP join, roaming, troubleshooting client connectivity | 3.3 | Removed — Supplementary |
| Wireless security: EAP, WebAuth, PSK | 5.4 | Removed — Supplementary |
| 802.1X on wired ports | 5.x (NAC) | Still in scope — see [Module 14](../14-network-security/README.md) |

Because wireless was **reduced to zero objectives in ENCOR v1.2**, the labs of this module map only to objectives that
still exist in the repository's registries: the CCNA 200-301 wireless objectives (v1.1 1.11, 2.7, 5.9 and v2.0 1.5,
1.6, 2.2.b), the ENCOR v1.2 trunking objective 3.1.a where an AP or WLC uplink trunk is configured and verified, and
ENARSI 4.4 for DHCP option 43. They count as supplementary for ENCOR.

## Key Concepts

### RF fundamentals

| Quantity | Meaning | Rule of thumb |
|---|---|---|
| dBm | Absolute power relative to 1 mW | 0 dBm = 1 mW, 10 dBm = 10 mW, 20 dBm = 100 mW, 30 dBm = 1 W |
| dB | Relative change | +3 dB ≈ double power, +10 dB = ×10, −3 dB = half |
| dBi | Antenna gain relative to an isotropic radiator | Omni ~2–4 dBi, patch ~6–9 dBi, Yagi 10+ dBi |
| EIRP | Tx power − cable loss + antenna gain | Regulated per band/country |
| RSSI | Received signal strength (dBm, negative) | Data: ≥ −67 dBm; voice design target −67 dBm at the cell edge |
| Noise floor | Background energy | Typically −90 to −95 dBm |
| SNR | RSSI − noise floor | ≥ 25 dB for voice and high data rates |

| Band | Non-overlapping channels | Notes |
|---|---|---|
| 2.4 GHz | 1, 6, 11 (20 MHz) | Long range, crowded, Bluetooth/microwave interference; usually only 20 MHz |
| 5 GHz | Up to ~25 × 20 MHz (UNII-1/2/2e/3) | DFS channels (UNII-2/2e) must vacate on radar detection; 40/80 MHz common |
| 6 GHz (Wi-Fi 6E/7) | Up to 59 × 20 MHz | WPA3 and PMF **mandatory**, no legacy clients, PSC channels for discovery |

Standards: 802.11n (Wi-Fi 4, MIMO), 802.11ac (Wi-Fi 5, 5 GHz, MU-MIMO downlink),
802.11ax (Wi-Fi 6/6E, OFDMA, BSS colouring, TWT), 802.11be (Wi-Fi 7, 320 MHz, MLO).

Physical effects: absorption (water, people, concrete), reflection (metal → multipath),
refraction, scattering and diffraction. Free-space path loss grows with distance and
frequency, so 5/6 GHz cells are smaller than 2.4 GHz cells at the same power.

### Deployment models

| Model | Controller location | Data path | Typical use |
|---|---|---|---|
| **Centralized (local mode)** | Campus/DC WLC (Catalyst 9800-40/80, 9800-CL) | All client data CAPWAP-tunnelled to the WLC | Campus, consistent policy, easy L3 roaming |
| **FlexConnect** | Central WLC over WAN | Locally switched at the AP (per WLAN), or central | Branches; survives WAN loss for local auth/switching |
| **SD-Access fabric** | Fabric WLC (control only) | VXLAN from AP to fabric edge | SD-Access campuses (Module 12) |
| **Embedded Wireless Controller (EWC)** | Controller runs on a Catalyst 9100 AP or 9300 switch | Local | Small sites |
| **Cloud-managed** | Meraki dashboard | Local | Cloud-first organisations |

### AP modes

| Mode | Behaviour |
|---|---|
| Local | Serves clients, tunnels data to WLC, scans off-channel briefly for RRM/rogues |
| FlexConnect | Serves clients, can switch locally and authenticate locally when WLC is unreachable |
| Monitor | No clients; dedicated scanning for RRM, rogues, wIPS, location |
| Sniffer | Captures 802.11 frames on one channel and forwards them to a Wireshark host (UDP 5555 in AiroPeek format) |
| Rogue detector | Wired-side listening to correlate rogue MACs on the LAN (legacy) |
| SE-Connect | Spectrum analysis with Cisco Spectrum Expert/CleanAir tools |
| Bridge / Flex+Bridge | Mesh backhaul (root AP and mesh APs) |

### CAPWAP discovery and join

```mermaid
sequenceDiagram
    participant AP
    participant DHCP
    participant DNS
    participant WLC as WLC 10.0.99.10
    AP->>DHCP: DHCP Discover (VCI "Cisco AP c9xxx")
    DHCP-->>AP: IP + option 43 (TLV f1 04 0a00630a = 10.0.99.10)
    AP->>WLC: CAPWAP Discovery Request (UDP 5246)
    Note over AP,DNS: Alternatives: L2 broadcast, previously joined WLC,<br/>DNS CISCO-CAPWAP-CONTROLLER.<domain>, PnP
    WLC-->>AP: Discovery Response
    AP->>WLC: DTLS handshake (certificates), Join Request
    WLC-->>AP: Join Response, image check/download, configuration
    AP->>WLC: CAPWAP control (UDP 5246) + data (UDP 5247)
```

Controller selection order: primary/secondary/tertiary configured WLC → master
controller (AireOS) → least-loaded WLC that answered. Join fails if the regulatory
domain, image or certificate/time is wrong.

### Catalyst 9800 configuration model

```mermaid
flowchart LR
    AP["AP (by MAC, or by filter/location)"] --> PT["Policy tag"]
    AP --> ST["Site tag"]
    AP --> RT["RF tag"]
    PT --> MAP["WLAN profile ↔ Policy profile pairs"]
    MAP --> WP["WLAN profile:<br/>SSID, security, AKM"]
    MAP --> PP["Policy profile:<br/>VLAN, ACL, QoS, central/local switching"]
    ST --> APJ["AP join profile:<br/>CAPWAP timers, SSH, syslog"]
    ST --> FP["Flex profile:<br/>native VLAN, VLAN map (if not local site)"]
    RT --> RF["RF profiles 2.4/5/6 GHz:<br/>data rates, TPC, DCA"]
```

APs without explicit tags get `default-policy-tag`, `default-site-tag` and
`default-rf-tag`. Changing tags causes the AP to rejoin.

### Roaming

| Roam type | What happens | Client IP |
|---|---|---|
| Intra-controller | Client re-associates to an AP on the same WLC; WLC updates its database | Same |
| Inter-controller **L2** | New WLC has the same client VLAN/subnet; client entry is moved between WLCs (mobility group) | Same |
| Inter-controller **L3** | Different subnets; old WLC becomes **anchor**, new WLC **foreign**; traffic tunnelled foreign → anchor (CAPWAP mobility tunnel, UDP 16666/16667) | Same (symmetric tunnelling) |
| Guest anchor | All guest traffic tunnelled to a DMZ anchor WLC regardless of location | DMZ subnet |

Mobility groups share keys and client context so roams do not need a full re-auth.
Fast roaming amendments:

- **802.11r (FT)** — fast transition, pre-derives keys so an 802.1X client roams without a full EAP exchange (target < 50 ms for voice).
- **802.11k** — neighbour reports so the client scans fewer channels.
- **802.11v** — BSS transition management: the AP can suggest a better AP.
- **OKC / CCKM** — older key-caching methods.

### Wireless security

| Mode | Authentication | Encryption | Notes |
|---|---|---|---|
| Open / WebAuth | Captive portal (local or ISE CWA) | None (or OWE) | Guest; pair with OWE "Enhanced Open" for encryption |
| WPA2-Personal | PSK, 4-way handshake | AES-CCMP-128 | Offline dictionary attack possible on captured handshake |
| WPA3-Personal | **SAE** (Dragonfly), PMF required | AES-CCMP-128 | Resists offline dictionary attacks, forward secrecy; transition mode allows WPA2 clients |
| WPA2-Enterprise | 802.1X/EAP to RADIUS | AES-CCMP-128 | PMF optional |
| WPA3-Enterprise | 802.1X/EAP, AKM 802.1X-SHA256 (or FT), **PMF required** | AES-CCMP-128; 192-bit mode uses GCMP-256 + Suite B | 192-bit for government/high-security |

**802.1X roles:** supplicant (client), authenticator (AP/WLC or switch), authentication
server (RADIUS: Cisco ISE, Windows NPS, FreeRADIUS). Common EAP methods: **PEAP-MSCHAPv2**
(server certificate + username/password), **EAP-TLS** (certificates on both sides —
strongest), **EAP-FAST** (PAC tunnel), **EAP-TTLS**. The PMK from EAP seeds the 4-way handshake.

## Configuration Reference

### Wired side for APs (IOS switch)

```text
! Local-mode AP: plain access port in the AP management VLAN
interface GigabitEthernet1/0/10
 description AP-LOCAL-MODE
 switchport mode access
 switchport access vlan 99
 spanning-tree portfast
!
! FlexConnect AP with local switching: trunk, native VLAN = AP management VLAN
interface GigabitEthernet1/0/11
 description AP-FLEXCONNECT
 switchport mode trunk
 switchport trunk native vlan 99
 switchport trunk allowed vlan 10,30,99
 spanning-tree portfast trunk
!
! DHCP pool for APs with option 43 pointing to WLC 10.0.99.10
ip dhcp pool AP-MGMT
 network 10.0.99.0 255.255.255.0
 default-router 10.0.99.1
 option 43 hex f104.0a00.630a
```

Option 43 format for Cisco APs: type `f1`, length `04` × number of WLCs, then each WLC
IP in hex (10.0.99.10 → `0a00630a`).

### Catalyst 9800 — RADIUS and WPA3-Enterprise WLAN

```text
radius server RAD1
 address ipv4 10.0.100.20 auth-port 1812 acct-port 1813
 key CHANGE_ME_LAB_ONLY
aaa group server radius RAD-GRP
 server name RAD1
aaa authentication dot1x DOT1X-LIST group RAD-GRP
aaa authorization network AUTHZ-LIST group RAD-GRP
aaa accounting identity ACCT-LIST start-stop group RAD-GRP
!
wlan CORP-WPA3 1 CORP-WPA3
 no security wpa akm dot1x
 no security wpa wpa2
 security wpa wpa3
 security wpa akm dot1x-sha256
 security pmf mandatory
 security dot1x authentication-list DOT1X-LIST
 no shutdown
!
wireless profile policy CORP-POLICY
 aaa-override
 vlan 10
 no shutdown
!
wireless tag policy HQ-POLICY-TAG
 wlan CORP-WPA3 policy CORP-POLICY
```

### WPA3-Personal (SAE) and WPA2 PSK

On current 9800 releases the SAE passphrase is entered with the same `psk set-key`
command used for WPA2-PSK; confirm against the configuration guide for your release.

```text
wlan HOME-SAE 2 HOME-SAE
 no security wpa akm dot1x
 no security wpa wpa2
 security wpa wpa3
 security wpa akm sae
 security wpa akm psk set-key ascii 0 CHANGE_ME_LAB_ONLY
 security pmf mandatory
 no shutdown
```

## Verification Commands

| Command (9800) | Purpose |
|---|---|
| `show ap summary` | Joined APs, model, IP, state |
| `show ap tag summary` | Policy/site/RF tag per AP |
| `show wlan summary` / `show wlan name CORP-WPA3` | WLAN state and security (AKM, PMF) |
| `show wireless client summary` | Clients, AP, WLAN, state (Run = fully authenticated) |
| `show wireless client mac-address <mac> detail` | Policy, VLAN, EAP type, roam history |
| `show wireless mobility summary` | Mobility peers and tunnel state |
| `show ap dot11 5ghz summary` | Channel, Tx power per radio |
| `show radius statistics`, `test aaa group RAD-GRP <user> <pw> new-code` | RADIUS reachability |
| `show logging profile wireless` / RadioActive traces (`debug wireless mac <mac>`) | Per-client troubleshooting |

## Troubleshooting

```mermaid
flowchart TD
    A["Client cannot connect"] --> B{"AP joined? show ap summary"}
    B -- No --> B1["DHCP/option 43, CAPWAP UDP 5246/5247 blocked, clock/certificate, regulatory domain"]
    B -- Yes --> C{"SSID visible?"}
    C -- No --> C1["WLAN shut, not in AP's policy tag, radio disabled, 6 GHz without WPA3"]
    C -- Yes --> D{"Association OK, auth fails?"}
    D -- Yes --> D1["RADIUS key/reachability, EAP certificate trust on client, AKM/PMF mismatch with client capability"]
    D -- No --> E{"Authenticated but no IP?"}
    E -- Yes --> E1["VLAN in policy profile missing on WLC trunk / switch, DHCP relay"]
    E -- No --> F["RF: low RSSI/SNR, co-channel interference, sticky client, roaming config"]
```

| Symptom | Likely cause |
|---|---|
| APs stuck in discovery | No option 43/DNS, WLC management interface unreachable, ACL blocks UDP 5246 |
| Older clients cannot join WPA3 SSID | Client lacks SAE/PMF; use WPA3 transition mode or separate SSID |
| Clients get IP from wrong VLAN | AAA override returning a VLAN, or policy profile VLAN name/ID mismatch |
| Voice drops while walking | No 802.11r, cell overlap too small, roaming between subnets without mobility peering |

## Knowledge Check

**Q1.** An AP transmits at 17 dBm through a cable with 2 dB loss and a 4 dBi antenna. What is the EIRP?

<details><summary>Answer</summary>

17 − 2 + 4 = 19 dBm (about 80 mW).

</details>

**Q2.** RSSI is −65 dBm and the noise floor −92 dBm. What is the SNR, and is it good enough for voice?

<details><summary>Answer</summary>

27 dB. Yes — voice designs target at least 25 dB SNR and −67 dBm RSSI.

</details>

**Q3.** Which AP mode keeps client traffic local at a branch and continues serving clients if the WAN to the WLC fails?

<details><summary>Answer</summary>

FlexConnect, with local switching (and local authentication if configured).

</details>

**Q4.** What does DHCP option 43 value `f108.0a00630a.0a00630b` tell an AP?

<details><summary>Answer</summary>

Type f1, length 8 → two WLC addresses: 10.0.99.10 and 10.0.99.11.

</details>

**Q5.** In a Layer 3 inter-controller roam, which controller keeps the client's IP point of presence?

<details><summary>Answer</summary>

The anchor (original) controller; the new foreign controller tunnels the client's traffic back to it.

</details>

**Q6.** Name two mandatory differences between WPA3-Personal and WPA2-Personal.

<details><summary>Answer</summary>

WPA3-Personal uses SAE instead of the PSK 4-way handshake alone (resisting offline dictionary attacks, providing forward secrecy) and requires Protected Management Frames.

</details>

**Q7.** On a Catalyst 9800, which object maps an SSID to its VLAN?

<details><summary>Answer</summary>

The policy tag maps a WLAN profile to a policy profile; the VLAN is set in the policy profile.

</details>

**Q8.** Which EAP method requires a certificate on both the client and the server?

<details><summary>Answer</summary>

EAP-TLS.

</details>

**Q9.** What does 802.11k provide?

<details><summary>Answer</summary>

Neighbour reports: the AP tells the client which neighbouring APs/channels exist so it scans less before roaming.

</details>

**Q10.** Why will a WPA2-only SSID not appear on a 6 GHz radio?

<details><summary>Answer</summary>

6 GHz requires WPA3 (SAE, OWE or WPA3-Enterprise) with PMF; legacy security is not allowed.

</details>

## Labs

| Lab | Level | Description | Objectives practised |
|---|---|---|---|
| [encor-lab-13-02-rf-design-and-wpa3-personal-hwsim](labs/encor-lab-13-02-rf-design-and-wpa3-personal-hwsim/README.md) | 1 Fundamentals | RF math and a script-checked channel/power plan (overlap, CCI, DFS, EIRP), regulatory domains with `iw`, then a hostapd autonomous AP on `mac80211_hwsim` virtual radios: WPA3-Personal (SAE, PMF) and a WPA2/WPA3 transition guest SSID on VLANs over a trunk; frame capture of beacons, SAE and the 4-way handshake. No Wi-Fi hardware. | CCNA v1.1 1.11.a–d, 2.7, 5.9; CCNA v2.0 1.5.a–d, 1.6, 2.2.b; ENCOR v1.2 3.1.a |
| [encor-lab-13-01-c9800-wpa3-enterprise](labs/encor-lab-13-01-c9800-wpa3-enterprise/README.md) | 2 Intermediate | Catalyst 9800-CL with WPA3-Enterprise (802.1X/RADIUS) and WPA3/WPA2 transition PSK guest WLAN, profiles and tags, plus the distribution switch with AP ports, option 43 and WLC trunk. Client tests need a physical AP. | ENCOR v1.2 3.1.a; ENARSI 4.4; CCNA v1.1 1.11.b, 2.7, 5.9; CCNA v2.0 1.5.c, 2.2.b |
| [encor-lab-13-03-wpa3-enterprise-ft-roaming-hwsim](labs/encor-lab-13-03-wpa3-enterprise-ft-roaming-hwsim/README.md) | 3 Advanced | WPA3-Enterprise with FreeRADIUS (PEAP, lab CA, server validation), two virtual APs with 802.11r and 802.11v, roam-time measurement (full 802.1X vs PMKSA/OKC vs FT) under emulated RADIUS latency, multi-fault ticket. | CCNA v1.1 1.11.d, 5.9; CCNA v2.0 1.5.c, 1.6 |

Labs 13-02 and 13-03 use the Linux `mac80211_hwsim` driver, so they need no Wi-Fi hardware and no controller licence;
Lab 13-01 needs a Catalyst 9800-CL image obtained under your own Cisco entitlement or evaluation terms.

## References

- Cisco Catalyst 9800 Series Configuration Best Practices — <https://www.cisco.com/c/en/us/products/collateral/wireless/catalyst-9800-series-wireless-controllers/guide-c07-743627.html>
- Cisco Catalyst 9800 Software Configuration Guide — <https://www.cisco.com/c/en/us/support/wireless/catalyst-9800-series-wireless-controllers/products-installation-and-configuration-guides-list.html>
- Cisco WPA3 Deployment Guide — <https://www.cisco.com/c/en/us/products/collateral/wireless/catalyst-9100ax-access-points/wpa3-dep-guide-og.html>
- RFC 5415 — CAPWAP Protocol Specification — <https://www.rfc-editor.org/rfc/rfc5415>
- IEEE 802.1X-2020 — <https://standards.ieee.org/ieee/802.1X/7345/>

## ملخص بالعربية

هذه الوحدة **إضافية (Supplementary)** لأن موضوعات اللاسلكي حُذفت من ENCOR في الإصدار v1.2 وأصبحت ضمن امتحانات Cisco المتخصصة في اللاسلكي،
لكن كل مهندس شبكات مؤسسية يحتاجها. تشرح أساسيات الترددات الراديوية: الـ **dBm** و **EIRP** و **RSSI** و **SNR**،
ونطاقات 2.4 و 5 و 6 GHz والقنوات غير المتداخلة (1 و 6 و 11 في 2.4 GHz).

نماذج النشر: **Centralized** حيث تمر البيانات عبر نفق CAPWAP إلى الـ WLC، و **FlexConnect** للفروع حيث تُحوَّل البيانات محلياً،
و **SD-Access fabric**، و **EWC**. أوضاع الـ AP تشمل Local و FlexConnect و Monitor و Sniffer و SE-Connect و Bridge.
ينضم الـ AP إلى الـ WLC عبر **CAPWAP** (UDP 5246/5247) بعد اكتشافه بالـ DHCP option 43 أو DNS.
في Catalyst 9800 تُربط الإعدادات بالـ AP عبر ثلاث **tags**: Policy و Site و RF.

التجوال (**Roaming**) قد يكون داخل الـ WLC نفسه أو بين WLCs على الطبقة الثانية أو الثالثة (Anchor/Foreign)،
وتسرّعه معايير **802.11r/k/v**. الأمان: **WPA3-Personal** يستخدم **SAE** ويفرض **PMF**،
و **WPA3-Enterprise** يستخدم **802.1X/EAP** مع خادم RADIUS، وأقوى طرق EAP هي **EAP-TLS**.
