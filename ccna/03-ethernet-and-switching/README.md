# Module 03 — Ethernet and Switching

**Scope:** Exam — CCNA 200-301 v1.1 (1.3, 1.4, 1.13; port security from 5.7)

Ethernet is the Layer 1/Layer 2 technology of almost every wired LAN. This module
explains Ethernet standards and addressing, exactly how a switch learns, floods,
forwards and filters frames, how speed and duplex are negotiated, how to read
interface error counters, and how to protect access ports with port security and
error-disable recovery.

## Learning Objectives

- Identify Ethernet standards (IEEE 802.3 names, speeds, media) and MAC address types.
- Explain MAC learning, aging, forwarding, filtering and flooding, and predict a switch's action for any frame.
- Compare store-and-forward and cut-through switching.
- Configure and verify speed and duplex, and recognise auto-negotiation failures and duplex mismatches.
- Interpret `show interfaces` counters (CRC, runts, giants, collisions, late collisions, input/output errors, drops).
- Configure static MAC entries and MAC aging.
- Configure, verify and troubleshoot port security (maximum, sticky, violation modes) and errdisable recovery.

## Exam Mapping

| Blueprint item (CCNA 200-301 v1.1) | Covered in |
|---|---|
| 1.3 Compare physical interface and cabling types (copper/fibre, shared media vs point-to-point) | Key Concepts — Ethernet standards |
| 1.4 Identify interface and cable issues (collisions, errors, duplex and/or speed mismatch) | Key Concepts — Speed, duplex, counters; Troubleshooting |
| 1.13 Describe switching concepts (MAC learning and aging, frame switching, frame flooding, MAC address table) | Key Concepts — How a switch forwards |
| 5.7 Configure and verify Layer 2 security features (port security part) | Configuration Reference; Lab 03-01 |

> DHCP snooping and Dynamic ARP Inspection (the rest of 5.7) are covered in
> [Module 14](../14-network-security-fundamentals/README.md). Check the v2.0
> blueprint (live 2027-02-03) for any re-numbering.

## Key Concepts

### Ethernet standards

| Common name | IEEE | Speed | Medium | Max distance |
|---|---|---|---|---|
| 10BASE-T | 802.3i | 10 Mb/s | Cat 3+ UTP, 2 pairs | 100 m |
| Fast Ethernet 100BASE-TX | 802.3u | 100 Mb/s | Cat 5 UTP, 2 pairs | 100 m |
| Gigabit 1000BASE-T | 802.3ab | 1 Gb/s | Cat 5e UTP, 4 pairs | 100 m |
| 1000BASE-SX / LX | 802.3z | 1 Gb/s | MMF / SMF | ~550 m / 5–10 km |
| 10GBASE-T | 802.3an | 10 Gb/s | Cat 6a UTP | 100 m |
| 10GBASE-SR / LR | 802.3ae | 10 Gb/s | MMF / SMF | 300–400 m / 10 km |
| 25G/40G/100GBASE-SR/LR | 802.3by/ba | 25–100 Gb/s | MMF / SMF | data-center links |
| 2.5G/5GBASE-T (mGig) | 802.3bz | 2.5/5 Gb/s | Cat 5e/6 | 100 m (Wi-Fi 6 APs) |

### MAC addresses

- 48 bits written as `0050.56ab.cd01` (Cisco), `00:50:56:AB:CD:01` or `00-50-56-AB-CD-01`.
- First 3 bytes = **OUI** (IEEE-assigned to the vendor); last 3 bytes = vendor serial.
- **Unicast**: least-significant bit of the first byte = 0. **Multicast**: that bit = 1
  (`01:00:5E` for IPv4 multicast, `33:33` for IPv6, `01:00:0C:CC:CC:CC` for CDP).
  **Broadcast**: `FFFF.FFFF.FFFF`.
- The second-least-significant bit of the first byte is the U/L bit (locally administered when 1) — the bit that IPv6 EUI-64 flips.

### How a switch forwards frames

```mermaid
flowchart TD
    A["Frame arrives on port P in VLAN V"] --> B["Learn: add/refresh source MAC -> port P, VLAN V (reset aging timer)"]
    B --> C{"Destination MAC type?"}
    C -- "Broadcast / unknown multicast" --> F["Flood out all ports in VLAN V except P"]
    C -- Unicast --> D{"Destination in MAC table for VLAN V?"}
    D -- No --> F2["Unknown unicast: flood in VLAN V except P"]
    D -- "Yes, on port P" --> G["Filter: drop (destination is on the arrival port)"]
    D -- "Yes, on port Q" --> H["Forward only out port Q"]
```

| Action | When |
|---|---|
| **Learn** | Always, from the *source* MAC of every good frame (unless port security limits it) |
| **Forward** | Destination unicast MAC known on a different port of the same VLAN |
| **Filter** | Destination is on the same port the frame came in |
| **Flood** | Broadcast, unknown unicast, and multicast without IGMP snooping state |
| **Age** | Dynamic entries not refreshed within the aging time (default **300 s**) are removed |

The MAC address table (CAM table) is per VLAN — the same MAC can appear in two
VLANs. Static entries (`mac address-table static`) never age. If the table fills
up (a CAM overflow attack), the switch floods unknown unicast, which is one
reason to limit MACs per port with port security.

### Switching methods

| Method | Behaviour | Latency | Error handling |
|---|---|---|---|
| Store-and-forward | Receives the entire frame, checks FCS, then forwards | Highest, depends on frame size | Drops corrupted frames — default on Catalyst access switches |
| Cut-through | Forwards after reading the destination MAC (first 6 bytes after the preamble) | Lowest, constant | Propagates errored frames (data-center switches such as Nexus) |
| Fragment-free | Waits for the first 64 bytes (collision window) | Middle | Filters most collision fragments (legacy) |

### Speed, duplex and auto-negotiation

- **Half duplex** uses CSMA/CD: listen, transmit, detect collision, back off. Only
  needed on hubs/shared media.
- **Full duplex** sends and receives simultaneously; no collisions possible; required for 1 Gb/s and above in practice.
- **Auto-negotiation** (IEEE 802.3u clause 28) exchanges fast link pulses so both
  ends choose the highest common speed and full duplex.
- If one end is hard-coded and the other is auto: the auto side can still *sense
  speed* from the signal, but it cannot learn duplex. IEEE rules say it then uses
  **half duplex for 10/100 Mb/s** and full for 1 Gb/s. The result is the classic
  **duplex mismatch**: the full-duplex side logs CRC/runts/input errors, the
  half-duplex side logs **late collisions**.
- Best practice: leave both ends on auto, or hard-code **both** ends identically.
  Never mix. Note that Auto-MDIX depends on auto-negotiation.

### Interface counters

| Counter | Meaning | Typical cause |
|---|---|---|
| `runts` | Frames < 64 bytes with good or bad FCS | Duplex mismatch, collisions, faulty NIC |
| `giants` | Frames > maximum size | MTU mismatch, jumbo frames on one side, bad NIC |
| `CRC` | FCS check failed | Bad cable/connector, EMI, duplex mismatch |
| `input errors` | Sum of runts, giants, CRC, frame, overrun, ignored | Physical issue |
| `collisions` | Collisions while transmitting | Normal on half duplex, abnormal on full duplex |
| `late collision` | Collision after the first 64 bytes | Duplex mismatch (seen on half-duplex side) or cable too long |
| `output drops` / `Total output drops` | Egress queue full | Congestion, speed mismatch between ingress and egress |
| `input queue drops`, `overrun`, `ignored` | Receive buffer exhausted | CPU or hardware oversubscription |
| `interface resets` | Interface restarted | Keepalive failure, flapping link |

Use `clear counters GigabitEthernet0/1` before a test so new errors stand out.

### Port security

Port security limits which, and how many, source MAC addresses a switchport accepts.

| Setting | Default | Notes |
|---|---|---|
| Port mode | must be `access` or `trunk` (not dynamic) | `switchport port-security` is rejected on a DTP dynamic port |
| `maximum` | 1 | Phones + PC need 2 (or 3 on some platforms) |
| Learning | dynamic | `mac-address sticky` writes learned MACs into the running-config |
| Violation mode | `shutdown` | |
| Aging | none | `switchport port-security aging time <min>` and `type absolute|inactivity` |

| Violation mode | Drops offending traffic | Syslog/SNMP | Increments violation counter | Shuts port |
|---|---|---|---|---|
| `protect` | Yes | No | No | No |
| `restrict` | Yes | Yes | Yes | No |
| `shutdown` (default) | Yes | Yes | Yes | Yes — err-disabled |

An err-disabled port stays down until you `shutdown` / `no shutdown` it or enable
automatic recovery with `errdisable recovery cause psecure-violation`.

## Configuration Reference

```text
! MAC address table
mac address-table aging-time 600                        ! global aging (seconds; default 300)
mac address-table static 0050.7966.6810 vlan 1 interface GigabitEthernet0/1
!
! Speed and duplex — hard-code BOTH ends or neither
interface GigabitEthernet0/0
 speed 100
 duplex full
!
! Return to auto-negotiation
interface GigabitEthernet0/0
 speed auto
 duplex auto
!
! Port security on an access port
interface GigabitEthernet0/1
 switchport mode access
 switchport port-security
 switchport port-security maximum 2
 switchport port-security mac-address sticky
 switchport port-security violation restrict
 switchport port-security aging time 60
 switchport port-security aging type inactivity
!
! Automatic recovery from err-disabled
errdisable recovery cause psecure-violation
errdisable recovery interval 300
```

> **Platform notes:** IOSvL2 virtual interfaces accept `speed`/`duplex` on some
> releases but the virtual NIC does not emulate a real PHY, so duplex mismatches
> cannot be reproduced realistically there; use Packet Tracer (`FastEthernet` ports
> on a 2960) or hardware for that exercise. Packet Tracer supports port security
> and `errdisable recovery`.

## Verification Commands

| Command | What to look for |
|---|---|
| `show mac address-table` / `show mac address-table dynamic` | MAC, VLAN, type (DYNAMIC/STATIC), port |
| `show mac address-table interface Gi0/1` | MACs learned on one port |
| `show mac address-table address 0050.7966.6810` | Where one MAC lives |
| `show mac address-table aging-time` / `show mac address-table count` | Aging and table utilisation |
| `show interfaces status` | `connected`, `notconnect`, `err-disabled`; `a-full`/`a-100` = auto-negotiated values |
| `show interfaces Gi0/1` | Duplex/speed line, input/CRC errors, collisions, late collisions, drops |
| `show interfaces counters errors` | Per-port FCS, alignment, late/excessive collision counts |
| `show port-security` | Per-port max, current count, violation count, action |
| `show port-security interface Gi0/1` | Status (Secure-up / Secure-shutdown), last source MAC, sticky count |
| `show port-security address` | Secure MACs and their type (SecureSticky, SecureDynamic, SecureConfigured) |
| `show interfaces status err-disabled` / `show errdisable recovery` | Which ports are err-disabled, why, and recovery timers |

## Troubleshooting

```mermaid
flowchart TD
    A["Slow or failing host on a switchport"] --> B{"show interfaces status"}
    B -- err-disabled --> C["show interfaces status err-disabled: reason"]
    C --> C1["psecure-violation: show port-security interface; remove rogue device or adjust max; shut / no shut"]
    B -- connected --> D{"Errors increasing? show interfaces"}
    D -- "CRC/runts on one side, late collisions on other" --> E["Duplex mismatch: set both auto or both identical"]
    D -- "CRC only" --> F["Replace cable, check connector, SFP, EMI"]
    D -- "Output drops" --> G["Congestion: check speed of uplink, QoS"]
    D -- "No errors" --> H{"MAC learned on the port?"}
    H -- No --> H1["Host NIC, VLAN assignment, port security protect mode silently dropping"]
    H -- Yes --> H2["Move up to Layer 3"]
```

| Fault | Symptom | Diagnose | Fix |
|---|---|---|---|
| Duplex mismatch | Slow transfers, late collisions on half-duplex side, CRC on full side | `show interfaces` on both ends | Match duplex/speed on both ends |
| Port security violation (shutdown) | Port err-disabled, `%PM-4-ERR_DISABLE: psecure-violation` | `show port-security interface` | Remove unauthorised device, `shutdown`/`no shutdown` |
| Port security protect mode | A new device silently gets no connectivity | Violation counter stays 0 in protect mode; check secure MAC list | Clear sticky entry: `clear port-security sticky interface Gi0/1` |
| Port security refused | `Command rejected: GigabitEthernet0/1 is a dynamic port` | `show interfaces switchport` | `switchport mode access` first |
| Flooding everything / poor performance | Hosts see traffic not meant for them | `show mac address-table count` near maximum | Port security max, investigate MAC flood |
| MAC flapping | `%SW_MATRIX-4-MACFLAP_NOTIF` / `%MAC_MOVE-SP-4-NOTIF` | MAC moving between ports | Look for a Layer 2 loop (STP) or duplicate MAC |

## Knowledge Check

**Q1.** A switch receives a unicast frame whose destination MAC is not in its table. What does it do?

<details><summary>Answer</summary>

It floods the frame out of every port in the same VLAN except the port where the frame arrived (unknown unicast flooding), and it learns the source MAC.

</details>

**Q2.** What is the default MAC address table aging time on Catalyst switches?

<details><summary>Answer</summary>

300 seconds. Entries not refreshed by a frame from that source within 5 minutes are removed.

</details>

**Q3.** Which side of a duplex mismatch logs late collisions?

<details><summary>Answer</summary>

The half-duplex side. The full-duplex side transmits whenever it wants, so the half-duplex side detects collisions after the first 64 bytes; the full-duplex side sees runts and CRC errors.

</details>

**Q4.** A 100 Mb/s port is hard-coded to `speed 100` / `duplex full`; the PC NIC is left on auto. What will the PC choose?

<details><summary>Answer</summary>

100 Mb/s (it senses speed) but **half** duplex, because it cannot negotiate duplex with a non-negotiating partner and IEEE defaults to half at 10/100. The result is a duplex mismatch.

</details>

**Q5.** List the three port-security violation modes and which one increments the violation counter without shutting the port.

<details><summary>Answer</summary>

`protect`, `restrict` and `shutdown`. `restrict` drops the traffic, sends a log/SNMP message and increments the counter but keeps the port up. `protect` drops silently; `shutdown` err-disables the port.

</details>

**Q6.** What does `switchport port-security mac-address sticky` do?

<details><summary>Answer</summary>

Dynamically learned secure MAC addresses are converted to sticky entries and added to the running configuration; if the configuration is saved they survive a reload.

</details>

**Q7.** What is the difference between store-and-forward and cut-through switching?

<details><summary>Answer</summary>

Store-and-forward receives the whole frame and verifies the FCS before forwarding (drops errored frames, higher latency). Cut-through starts forwarding once the destination MAC is read (lower latency, but errored frames are propagated).

</details>

**Q8.** Name two ways to bring an err-disabled port back up.

<details><summary>Answer</summary>

Manually with `shutdown` then `no shutdown` on the interface, or automatically with `errdisable recovery cause <cause>` (for example `psecure-violation`) and an interval.

</details>

**Q9.** Is an IPv4 multicast destination MAC unicast or multicast at Layer 2, and how can you tell?

<details><summary>Answer</summary>

Multicast: it starts with `01:00:5E`, and the least-significant bit of the first byte (the I/G bit) is 1.

</details>

## Labs

| Lab | Level | Purpose | Difficulty |
|---|---|---|---|
| [ccna-lab-03-01-mac-learning-port-security](labs/ccna-lab-03-01-mac-learning-port-security/README.md) | 1 Fundamentals | MAC learning and aging, static MACs, interface counters, speed/duplex, port security and errdisable recovery | Beginner |
| [ccna-lab-03-02-interface-tuning-storm-control](labs/ccna-lab-03-02-interface-tuning-storm-control/README.md) | 2 Intermediate | Access-port standard (descriptions, load interval, logging, PortFast/BPDU guard), storm control, per-VLAN aging, static/drop MAC entries and change notifications | Intermediate |
| [ccna-lab-03-03-errdisable-mac-flapping](labs/ccna-lab-03-03-errdisable-mac-flapping/README.md) | 3 Advanced | Incident handling: stale sticky MAC violation, desk-hub loop tripping BPDU guard, MAC flapping from a cloned VM, per-cause err-disable recovery policy | Advanced |
| [ccna-lab-03-04-unknown-unicast-flooding-analysis](labs/ccna-lab-03-04-unknown-unicast-flooding-analysis/README.md) | 3 Advanced | Predict and prove frame forwarding (known, broadcast, unknown unicast), investigate unknown-unicast flooding from an ARP-timeout/MAC-aging mismatch, MAC move with static entries, storm-control side effect | Advanced |

Previous: [02 — OSI and TCP/IP Models](../02-osi-and-tcpip-models/README.md) · Next: [04 — IPv4 and IPv6 Addressing](../04-ipv4-and-ipv6-addressing/README.md)

### References

- IEEE 802.3 Ethernet standard: <https://standards.ieee.org/ieee/802.3/>
- Cisco — Configuring Port Security (Catalyst): <https://www.cisco.com/c/en/us/td/docs/switches/lan/catalyst2960/software/release/12-2_55_se/configuration/guide/scg_2960/swtrafc.html>
- Cisco — Troubleshooting Ethernet auto-negotiation and duplex: <https://www.cisco.com/c/en/us/support/docs/lan-switching/ethernet/10561-3.html>
- Cisco — Errdisable port state recovery: <https://www.cisco.com/c/en/us/support/docs/lan-switching/spanning-tree-protocol/69980-errdisable-recovery.html>

## ملخص بالعربية

تشرح هذه الوحدة تقنية Ethernet وطريقة عمل الـ Switch. عنوان MAC طوله 48 بت، أول 24 بت منها
هي OUI الخاصة بالشركة المصنعة. يتعلم الـ Switch عنوان MAC المصدر لكل إطار ويسجله في جدول
MAC مع رقم المنفذ والـ VLAN، ثم يقرر بناءً على عنوان الوجهة: Forward إذا كان معروفاً على منفذ
آخر، وFilter إذا كان على نفس منفذ الوصول، وFlood إذا كان Broadcast أو Unknown unicast. تُحذف
المدخلات الديناميكية بعد 300 ثانية من عدم النشاط.

تعمل الروابط الحديثة Full duplex دون تصادمات. إذا ضُبط طرف يدوياً وترك الآخر على Auto،
فقد يختار الطرف الآلي Half duplex على سرعات 10/100 فيحدث Duplex mismatch: تظهر Late collisions
على طرف الـ Half، وأخطاء CRC وRunts على طرف الـ Full. القاعدة: اضبط الطرفين بنفس الطريقة.
عدادات `show interfaces` مثل CRC وGiants وOutput drops تساعد في تحديد سبب المشكلة.

أما Port security فتحدد عدد عناوين MAC المسموح بها على المنفذ (الافتراضي واحد)، ويمكن
استخدام Sticky لحفظ العناوين المتعلمة في الإعدادات. أوضاع المخالفة ثلاثة: Protect (إسقاط صامت)،
وRestrict (إسقاط مع رسالة وعداد)، وShutdown (الافتراضي، يضع المنفذ في حالة err-disabled).
لإعادة المنفذ استخدم `shutdown` ثم `no shutdown` أو `errdisable recovery cause psecure-violation`.
