# Lab 11-03 — Wireless Troubleshooting: AP Join, VLAN Mapping, RADIUS/802.1X and Guest Isolation Faults

| Item | Value |
|---|---|
| Lab ID | `ccna-lab-11-03-wireless-troubleshooting` |
| Track / Module | CCNA — [11 Wireless Networking](../../README.md) |
| Level | 3 Advanced — multi-fault troubleshooting |
| Difficulty | Advanced |
| Estimated time | 180 minutes |
| Platforms | Packet Tracer (end-to-end), GNS3 / EVE-NG / CML (wired side, 9800-CL GUI and NPS; no APs) |
| Requirements | IOSv 15.9 + IOSvL2 15.2 (CML reference images; CML-Free uses IOL/IOL-L2); WLC-2504 + LAPs in Packet Tracer 8.x (free) or 9800-CL + physical APs; Windows Server 2022 NPS (180-day evaluation) or PT Server-PT AAA. 10 nodes — exceeds CML-Free |
| Exam mapping | CCNA 200-301 v1.1 — 2.6, 2.7, 2.9, 4.6, 5.9, 5.10 |
| Validation status | Static review — not executed on an emulator; WLC and NPS steps are a documented GUI procedure |

## 1. Objective

- Troubleshoot a controller-based WLAN end to end with a layered method: AP power/link → AP IP address → WLC discovery → CAPWAP/DTLS join → WLAN-to-VLAN mapping → client DHCP → authentication → policy.
- Separate AP-join faults caused by the wired network (DHCP option 43, native VLAN on a FlexConnect trunk) from faults on the controller (clock and certificates).
- Diagnose 802.1X failures from both ends: the WLC's RADIUS statistics and the NPS event log.
- Find a guest-isolation failure caused by ACL order.
- Produce an incident log that maps every symptom to evidence and to one root cause.

## 2. Scenario

Over a weekend the company from [Lab 11-02](../ccna-lab-11-02-campus-wlc-integration/README.md)
converted the `CORP` SSID from WPA2-PSK to **WPA2-Enterprise (802.1X)** with a new NPS
server, re-addressed the server VLAN, replaced the branch switch, and restored the
WLC from an old backup. On Monday:

| Ticket | Report |
|---|---|
| T1 | "No Wi-Fi at all at HQ" — the HQ APs show no clients; their LEDs keep cycling. |
| T2 | "No Wi-Fi at the branch." |
| T3 | After the HQ APs are back: CORP asks for credentials again and again; nobody can log in. |
| T4 | Floor 2 users who do get in receive floor 1 addresses (10.0.10.x). |
| T5 | Security audit: a guest laptop could open the file server's web page in 10.0.100.0/24. |

Seven faults are present: four in the wired configurations in `configs/initial/`
and three on the WLC and the NPS server, which a partner (or instructor) injects
from the table in section 11 before you start.

## 3. Required Devices

| Device | Role | Packet Tracer model | GNS3 / EVE-NG / CML | Qty |
|---|---|---|---|---|
| R1 | Central DHCP, NTP master, WAN hub | ISR 4331 | IOSv 15.9 | 1 |
| DSW1 | HQ multilayer switch | Catalyst 3650-24PS | IOSvL2 15.2 | 1 |
| WLC1 | Wireless LAN controller | WLC-2504 | Catalyst 9800-CL 17.x | 1 |
| AP1, AP2 | HQ local-mode APs | LAP-PT / 3702i | Physical APs only | 2 |
| BR1-R1, BR1-SW1 | Branch router and switch | ISR 4331, 3560-24PS | IOSv 15.9, IOSvL2 15.2 | 2 |
| AP3 | Branch FlexConnect AP | LAP-PT / 3702i | Physical AP only | 1 |
| SRV-RAD01 | NPS (RADIUS) + DNS, 10.0.100.10 | Server-PT (AAA, DNS services) | Windows Server 2022 (evaluation) | 1 |
| LAPTOP1 | Wireless client | Laptop-PT + WPC300N | Physical Windows client | 1+ |

Requirements, licences and platform limits:

- **IOSv / IOSvL2:** CML reference-platform images; GNS3/EVE-NG need legally obtained images. CML-Free allows 5 nodes; the 7 emulated nodes here do not fit.
- **WLC:** Packet Tracer 8.x (free with a Networking Academy account) includes the WLC-2504; the Catalyst 9800-CL is downloadable with a Cisco account (check current licensing/evaluation terms).
- **APs cannot be emulated** in GNS3/CML/EVE-NG — `tools/gns3_lab.py` and `tools/cml_lab.py` skip them. Use Packet Tracer, or real APs on a physical switch bridged to the emulator. Packet Tracer does not model the AP certificate check, so Fault 3 can only be reproduced on real hardware; in PT treat it as a paper exercise.
- **NPS:** Windows Server 2022 evaluation (180 days, free from the Microsoft Evaluation Center). PEAP needs a server certificate on NPS; a self-signed or lab-CA certificate is fine if the lab client is set to trust it. In Packet Tracer use Server-PT → Services → AAA instead.

## 4. Topology

```mermaid
flowchart TB
    subgraph HQ["HQ - site 0"]
        R1["R1 Lo0 10.0.0.1<br/>DHCP + NTP master"]
        DSW1["DSW1<br/>Vlan10/11/30/99/100 gateways<br/>GUEST-IN ACL"]
        WLC1["WLC1 10.0.99.10"]
        RAD["SRV-RAD01<br/>10.0.100.10 NPS + DNS"]
        AP1["AP1 floor 1"]
        AP2["AP2 floor 2"]
    end
    subgraph BR["Branch 1"]
        BRR["BR1-R1"]
        BRSW["BR1-SW1"]
        AP3["AP3 FlexConnect"]
    end
    R1 -- "10.255.0.0/30" --- DSW1
    DSW1 == "Po1 static LAG<br/>trunk 10,11,30,99" === WLC1
    DSW1 -- "Gi0/3 access VLAN 100" --- RAD
    DSW1 -- "Gi1/0 VLAN 99" --- AP1
    DSW1 -- "Gi1/1 VLAN 99" --- AP2
    R1 -- "WAN 10.255.1.0/30" --- BRR
    BRR == "trunk 10,99" === BRSW
    BRSW -- "Gi0/1 trunk native 99" --- AP3
    WLC1 -. "RADIUS UDP 1812/1813" .-> RAD
    AP1 -. "CAPWAP" .-> WLC1
    AP3 -. "CAPWAP over WAN" .-> WLC1
```

## 5. IP Addressing Table

Identical to [Lab 11-02 section 5](../ccna-lab-11-02-campus-wlc-integration/README.md#5-ip-addressing-table), plus:

| Device | Interface | IPv4 | Gateway | Description |
|---|---|---|---|---|
| SRV-RAD01 | Ethernet | 10.0.100.10/24 | 10.0.100.1 | NPS (UDP 1812/1813) and DNS for clients |
| R1 | — | NTP master (stratum 3) at 10.0.0.1 | — | Time for WLC1 and DSW1 |
| WLC1 | management | 10.0.99.10/24 | 10.0.99.1 | RADIUS NAS address, NTP client of 10.0.0.1 |

DHCP pools HQ-USERS-F1/F2 now hand out DNS server 10.0.100.10.

## 6. VLAN Table

| VLAN | Name | Subnet | Gateway | Carried on | WLAN mapping |
|---|---|---|---|---|---|
| 10 | USERS-F1 | 10.0.10.0/24 | DSW1 Vlan10 | Po1 | CORP, AP group FLOOR1 |
| 11 | USERS-F2 | 10.0.11.0/24 | DSW1 Vlan11 | Po1 | CORP, AP group FLOOR2 |
| 30 | GUEST | 10.0.30.0/24 | DSW1 Vlan30 | Po1 | GUEST (central) |
| 99 | MGMT | 10.0.99.0/24 | DSW1 Vlan99 | Po1, AP access ports | WLC/AP management |
| 100 | SERVERS | 10.0.100.0/24 | DSW1 Vlan100 | DSW1 Gi0/3 | SRV-RAD01 |
| 10 / 99 (branch) | USERS / MGMT | 10.1.10.0/24 / 10.1.99.0/24 | BR1-R1 | BR1-SW1 trunks; 99 native to AP3 | CORP local switching / AP3 management |

## 7. Configuration Files

| Device | Initial (faulty) | Final solution |
|---|---|---|
| R1 | [configs/initial/R1.cfg](configs/initial/R1.cfg) | [configs/final/R1.cfg](configs/final/R1.cfg) |
| DSW1 | [configs/initial/DSW1.cfg](configs/initial/DSW1.cfg) | [configs/final/DSW1.cfg](configs/final/DSW1.cfg) |
| BR1-R1 | [configs/initial/BR1-R1.cfg](configs/initial/BR1-R1.cfg) | [configs/final/BR1-R1.cfg](configs/final/BR1-R1.cfg) |
| BR1-SW1 | [configs/initial/BR1-SW1.cfg](configs/initial/BR1-SW1.cfg) | [configs/final/BR1-SW1.cfg](configs/final/BR1-SW1.cfg) |
| WLC1, SRV-RAD01 | Build per Lab 11-02 + Task 2 below, then inject faults 3, 4 and 6 | Section 12 |

Machine-readable topology: [lab.yaml](lab.yaml).

## 8. Implementation Steps

**Task 1 — Build the baseline.** Build the WLC exactly as in Lab 11-02 (LAG,
dynamic interfaces, AP groups, FlexConnect AP3, GUEST) and set its NTP server to
10.0.0.1 (*Controller → NTP → Servers*; AireOS CLI `config time ntp server 1 10.0.0.1`).

**Task 2 — Convert CORP to 802.1X.**

1. *SRV-RAD01:* install NPS and add the WLC as a RADIUS client. Read the shared secret
   interactively so it never appears in a script or history:

   ```powershell
   Install-WindowsFeature -Name NPAS -IncludeManagementTools
   $secure = Read-Host -AsSecureString -Prompt 'RADIUS shared secret for WLC1'
   $plain  = [System.Net.NetworkCredential]::new('', $secure).Password
   New-NpsRadiusClient -Name 'WLC1' -Address '10.0.99.10' -SharedSecret $plain
   Remove-Variable plain
   ```

   Then in the NPS console use *Standard Configuration → RADIUS server for 802.1X
   Wireless or Wired Connections → Configure 802.1X*: connection type *Secure Wireless
   Connections*, RADIUS client WLC1, EAP type *Microsoft: Protected EAP (PEAP)* with
   EAP-MSCHAPv2, user group `Wireless-Users` (a domain group, or a local group on a
   stand-alone lab server). Reference: [Microsoft — Network Policy Server](https://learn.microsoft.com/en-us/windows-server/networking/technologies/nps/nps-top).
2. *WLC1:* *Security → AAA → RADIUS → Authentication → New*: server 10.0.100.10, port
   1812, the same shared secret (typed in the GUI only); add accounting on 1813.
3. *WLC1:* WLAN CORP → *Security → Layer 2*: WPA2, AES, AKM **802.1X**; *AAA Servers*:
   10.0.100.10. Keep FlexConnect local switching enabled.

**Task 3 — Load the faults.** Push `configs/initial/` to the wired devices:

```bash
python3 tools/gns3_lab.py build ccna/11-wireless-networking/labs/ccna-lab-11-03-wireless-troubleshooting \
        --replace --start --push-configs --configs initial
```

(In Packet Tracer paste the initial configs.) Ask your partner to apply the three
injected faults from section 11 without telling you which.

**Task 4 — Work the tickets in layer order.** For each AP and each client type walk
the chain and stop at the first broken link:

| Step | Evidence |
|---|---|
| AP has link and power | `show interfaces status`, `show power inline` (PT/hardware) |
| AP has an IP address | R1 `show ip dhcp binding`; `show ip dhcp server statistics` |
| AP knows the WLC | R1 `show running-config \| section pool HQ-AP` (option 43 decode); AP console messages |
| AP joins | WLC `show ap summary`, `show ap join stats summary all`, WLC `show time` |
| WLAN maps to the right VLAN | WLC `show wlan apgroups`, `show client detail <mac>` |
| Client gets DHCP | R1 `show ip dhcp binding`; DSW1 `show interfaces trunk` |
| Client authenticates | WLC `show radius summary`, *Monitor → Statistics → RADIUS Servers*; `debug client <mac>`; NPS event log (Security log events 6272/6273, System log) |
| Policy is enforced | DSW1 `show access-lists GUEST-IN` |

**Task 5 — Log and fix.** For each fault record ticket, symptom, evidence, root
cause and fix. Re-test the ticket after each fix; T1 and T3 each hide two faults.

## 9. Verification

| Command / page | Device | Expected after all fixes |
|---|---|---|
| `show ap summary` | WLC1 | AP1, AP2 (local) and AP3 (FlexConnect) joined |
| `show time` | WLC1 | Current date/time, NTP server 10.0.0.1 synchronised |
| `show ip dhcp binding` | R1 | APs at 10.0.99.100+ and 10.1.99.100+ |
| `show interfaces trunk` | BR1-SW1 | Gi0/1 native VLAN 99, allowed 10,99 |
| `show wlan apgroups` | WLC1 | FLOOR2 maps CORP → `users-f2` |
| `show radius summary` | WLC1 | Server 10.0.100.10 enabled; statistics show Access-Accept |
| `show client detail <mac>` | WLC1 | Policy RSN, AKM 802.1X, EAP type PEAP, correct VLAN |
| NPS Security log | SRV-RAD01 | Event 6272 "Network Policy Server granted access to a user" |
| `show access-lists GUEST-IN` | DSW1 | First entry is the DHCP permit; deny counters increase on guest tests |
| Guest client → 10.0.100.10 | client | Fails |

## 10. Expected Output

Representative output after all fixes:

```text
R1# show running-config | section pool HQ-AP
ip dhcp pool HQ-AP
 network 10.0.99.0 255.255.255.0
 default-router 10.0.99.1
 option 43 hex f104.0a00.630a
```

`f1` = type (Cisco WLC list), `04` = length (one IPv4 address), `0a00630a` = 10.0.99.10.

```text
BR1-SW1# show interfaces trunk
Port        Mode             Encapsulation  Status        Native vlan
Gi0/0       on               802.1q         trunking      999
Gi0/1       on               802.1q         trunking      99

Port        Vlans allowed on trunk
Gi0/0       10,99
Gi0/1       10,99
```

```text
DSW1# show access-lists GUEST-IN
Extended IP access list GUEST-IN
    10 permit udp any eq bootpc any eq bootps (14 matches)
    20 permit udp host 10.0.30.5 eq bootps host 10.0.0.1 eq bootps (9 matches)
    30 permit icmp 10.0.30.0 0.0.0.255 host 10.0.30.1 (4 matches)
    40 deny ip any 10.0.0.0 0.255.255.255 (37 matches)
    50 deny ip any 172.16.0.0 0.15.255.255
    60 deny ip any 192.168.0.0 0.0.255.255
    70 permit ip 10.0.30.0 0.0.0.255 any
```

## 11. Troubleshooting Scenarios

Wired faults are in `configs/initial/`; the partner injects the WLC/NPS faults:

| # | Where | Inject (partner) | Ticket |
|---|---|---|---|
| 1 | R1 | already in initial config | T1 |
| 2 | BR1-SW1 | already in initial config | T2 |
| 3 | WLC1 | *Controller → NTP*: delete server 10.0.0.1; set the clock back several years (*Commands → Set Time*, or `config time manual <MM/DD/YY> <HH:MM:SS>`) | T1 |
| 4 | WLC1 | AP group FLOOR2: map CORP to `users-f1` instead of `users-f2` | T4 |
| 5 | DSW1 | already in initial config | T3 |
| 6 | SRV-RAD01 | RADIUS client WLC1 address changed to 10.0.99.11 | T3 |
| 7 | DSW1 | already in initial config | T5 |

**Fault 1 — Option 43 points to the wrong controller (T1)**

- *Symptoms:* AP1/AP2 obtain 10.0.99.10x addresses but never appear in `show ap summary`; AP3 at the branch (different pool) is unaffected once Fault 2 is fixed — a strong clue.
- *Diagnose:* decode R1 pool HQ-AP option 43: `f104.0a00.630b` → 10.0.99.**11**; compare with BR1-AP (`...630a`). AP console shows discovery requests to 10.0.99.11 without response.
- *Root cause:* typo in the hex value.
- *Fix:* `ip dhcp pool HQ-AP` → `option 43 hex f104.0a00.630a`; bounce the AP ports (`shutdown`/`no shutdown` on DSW1 Gi1/0–1/1) so the APs renew.

**Fault 2 — Wrong native VLAN on the FlexConnect trunk (T2)**

- *Symptoms:* AP3 has link but no IP address; no BR1-AP binding on R1; BR1-R1 `show ip interface Gi0/0.99` relay counters do not move.
- *Diagnose:* BR1-SW1 `show interfaces trunk` → Gi0/1 native VLAN **1**, allowed 10,99. The AP sends untagged CAPWAP/DHCP, which lands in VLAN 1 — not allowed on the trunk, so it is dropped. The port description still says "native VLAN 99": do not trust descriptions.
- *Root cause:* `switchport trunk native vlan 1` on the replaced switch.
- *Fix:* `switchport trunk native vlan 99` on BR1-SW1 Gi0/1.

**Fault 3 — Controller clock wrong; AP certificate check fails (T1, second half)**

- *Symptoms:* after Fault 1 is fixed, HQ APs reach the WLC (discovery responses seen) but the join fails and repeats; branch AP3 may join and drop as well.
- *Diagnose:* WLC `show time` shows a date years in the past and no NTP server; `show ap join stats summary all` / the AP's join statistics show DTLS/certificate failures; AP consoles log DTLS handshake or certificate validity errors (exact text varies by AP and release).
- *Root cause:* CAPWAP control is protected by DTLS using the AP's manufacturer-installed certificate. If the controller's clock is before the certificate's "valid from" date, the certificate is rejected.
- *Fix:* restore NTP server 10.0.0.1 (R1 `ntp master 3`) and correct the time; APs join on the next attempt.

**Fault 4 — Wrong WLAN-to-VLAN mapping in an AP group (T4)**

- *Symptoms:* floor 2 users get 10.0.10.x; floor 1 is fine; no DHCP errors.
- *Diagnose:* `show client detail <mac>` → interface `users-f1`, VLAN 10 while associated to AP2; `show wlan apgroups` → FLOOR2: WLAN 1 → users-f1.
- *Root cause:* AP group interface mapping restored from an old backup.
- *Fix:* *WLANs → Advanced → AP Groups → FLOOR2 → WLANs*: CORP → `users-f2` (CLI `config wlan apgroup interface-mapping add FLOOR2 1 users-f2`). Clients must reconnect.

**Fault 5 — RADIUS server in the wrong VLAN (T3, first half)**

- *Symptoms:* CORP clients are prompted repeatedly; PSK GUEST works. WLC RADIUS statistics show timeouts / no responses for 10.0.100.10.
- *Diagnose:* *Monitor → Statistics → RADIUS Servers* (timeouts increasing); DSW1 `ping 10.0.100.10` fails; `show interfaces Gi0/3 switchport` → access VLAN 10; `show mac address-table interface Gi0/3` shows the server's MAC in VLAN 10.
- *Root cause:* the server port was configured in VLAN 10 during the re-addressing, so 10.0.100.10 is unreachable from its gateway.
- *Fix:* DSW1 `interface Gi0/3` → `switchport access vlan 100`.

**Fault 6 — NPS does not recognise the WLC as a RADIUS client (T3, second half)**

- *Symptoms:* after Fault 5 the server is reachable, but authentication still times out (the WLC sees no reply rather than a reject).
- *Diagnose:* NPS System event log shows an event saying a RADIUS message was received from an invalid RADIUS client IP address (10.0.99.10); NPS console → *RADIUS Clients* lists WLC1 as 10.0.99.11. PowerShell: `Get-NpsRadiusClient`.
- *Root cause:* NPS silently discards requests from unknown clients; the WLC's NAS address is its management interface 10.0.99.10.
- *Fix:* `Set-NpsRadiusClient -Name 'WLC1' -Address '10.0.99.10'` (or edit it in the console). If the secret is also wrong, NPS rejects instead of discarding — the two faults look different from the WLC side.

**Fault 7 — Guest ACL permit placed above the denies (T5)**

- *Symptoms:* guest clients reach 10.0.100.10 and other internal hosts; deny counters on GUEST-IN stay at zero.
- *Diagnose:* `show access-lists GUEST-IN` — the first entry is `permit ip 10.0.30.0 0.0.0.255 any` with all the matches. ACLs are processed top-down; the first match wins.
- *Root cause:* the general permit was added at the top instead of the end.
- *Fix:* `ip access-list extended GUEST-IN` → `no 10` (the misplaced permit; check its sequence number first) so that the existing final permit is the only general permit.

## 12. Final Solution

Wired: R1 hands out option 43 = 10.0.99.10 in both AP pools and is the NTP master;
BR1-SW1 Gi0/1 uses native VLAN 99 for AP3; DSW1 Gi0/3 is in VLAN 100; GUEST-IN
permits DHCP and the gateway test, denies private space and only then permits
the rest. WLC1: NTP 10.0.0.1, AP group FLOOR2 maps CORP to `users-f2`, CORP uses
WPA2-Enterprise with RADIUS 10.0.100.10. NPS: RADIUS client WLC1 = 10.0.99.10 with
the shared secret, 802.1X policy for `Wireless-Users` with PEAP-MSCHAPv2.
Configs: [R1](configs/final/R1.cfg) · [DSW1](configs/final/DSW1.cfg) ·
[BR1-R1](configs/final/BR1-R1.cfg) · [BR1-SW1](configs/final/BR1-SW1.cfg).

| # | Device | Wrong | Right |
|---|---|---|---|
| 1 | R1 pool HQ-AP | `option 43 hex f104.0a00.630b` | `f104.0a00.630a` |
| 2 | BR1-SW1 Gi0/1 | native VLAN 1 | native VLAN 99 |
| 3 | WLC1 | clock years behind, no NTP | NTP 10.0.0.1 |
| 4 | WLC1 AP group FLOOR2 | CORP → users-f1 | CORP → users-f2 |
| 5 | DSW1 Gi0/3 | access VLAN 10 | access VLAN 100 |
| 6 | NPS | RADIUS client 10.0.99.11 | 10.0.99.10 |
| 7 | DSW1 GUEST-IN | general permit first | general permit last |

## 13. Lessons Learned

- Troubleshoot wireless in layers. An AP that "does nothing" can be failing at power, link, DHCP, discovery, DTLS or join — each has its own evidence.
- When some APs work and others do not, compare what differs between them (pool, VLAN, site) before touching the controller.
- Time is a dependency: certificates (AP join, PEAP server certificates) fail when clocks are wrong. Point every controller and server at NTP.
- "Timeout" and "reject" are different RADIUS failures: timeouts mean reachability or an unknown client; rejects mean secret, credentials or policy.
- ACL order matters more than ACL content — always read the hit counters.
- Do not trust interface descriptions after a hardware swap; read the operational state.

> **ملاحظة:** فرّق بين انتهاء المهلة (Timeout) والرفض (Reject) في RADIUS: الأول يعني مشكلة وصول أو عميل RADIUS غير معرّف، والثاني يعني خطأ في كلمة السر المشتركة أو بيانات المستخدم أو السياسة.

## 14. Cleanup and Reset

1. **WLC1:** reset to the Lab 11-02 state or factory defaults: restore NTP and the AP group mapping, change CORP back to PSK if you continue with Lab 11-02, delete the RADIUS server entry (*Security → AAA → RADIUS → Authentication*). Full reset: `clear config` then `reset system` (AireOS); in Packet Tracer delete the WLC.
2. **SRV-RAD01:** remove the RADIUS client and the 802.1X policies (`Remove-NpsRadiusClient -Name 'WLC1'`, delete the policies in the NPS console), or revert the VM to its pre-lab checkpoint (`Restore-VMCheckpoint` on Hyper-V, or the snapshot in VMware/Proxmox).
3. **Wired devices:** to repeat the lab, rebuild from the faulty state with `python3 tools/gns3_lab.py build ccna/11-wireless-networking/labs/ccna-lab-11-03-wireless-troubleshooting --replace --start --push-configs --configs initial`; otherwise `write erase`, `delete flash:vlan.dat` (switches) and `reload`.
4. **Emulator:** delete the GNS3 project or Stop → Wipe → Delete the CML lab. Keep any `.pkt` file outside the repository.
5. Remove any lab user accounts created for 802.1X tests from AD or the local SAM.
