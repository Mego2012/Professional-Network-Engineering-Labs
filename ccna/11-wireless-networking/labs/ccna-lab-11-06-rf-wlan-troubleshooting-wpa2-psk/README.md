# Lab 11-06 — RF and WPA2-PSK WLAN Troubleshooting, then a Clean GUI Rebuild

| Item | Value |
|---|---|
| Lab ID | `ccna-lab-11-06-rf-wlan-troubleshooting-wpa2-psk` |
| Track / Module | CCNA — [11 Wireless Networking](../../README.md) |
| Level | 3 Advanced — seven-fault ticket across RF, interference and WLAN security, closed by a GUI rebuild |
| Difficulty | Advanced |
| Estimated time | 180 minutes |
| Platforms | Physical WLC + APs (recommended), Packet Tracer (WLAN faults F4–F7 and the GUI rebuild), GNS3/EVE-NG/CML for the wired part |
| Requirements | Cisco WLC (AireOS 8.x GUI/CLI, or Catalyst 9800) with 3 dual-band lightweight APs, or Packet Tracer 8.x (free) for the WLAN part; two clients (one 2.4 GHz-only); a partner or instructor to inject faults |
| Exam mapping | CCNA 200-301 v1.1 — 1.11.a, 1.11.c, 5.10 |
| Validation status | Static review — R1/SW1 configs checked by `tools/lint_configs.py`; WLC steps are documented procedures, not executed |

## 1. Objective

- Diagnose a "Wi-Fi is bad" ticket with **seven independent faults** using controller data (`show advanced`,
  `show ap auto-rf`, `show wlan`, `show client detail`) and client data (channel, RSSI, SNR, failure reason).
- Separate the three RF problem classes: **adjacent-channel interference** (overlapping 2.4 GHz channels),
  **co-channel interference** (same 5 GHz channel, too wide, too loud) and **non-Wi-Fi interference** (raised noise floor).
- Find the WLAN-level faults behind a WPA2-PSK SSID: cipher, PSK format, interface/VLAN mapping and radio policy.
- **Rebuild the WPA2-PSK WLAN from scratch in the WLC GUI**, screen by screen, and verify every setting from the
  client and the controller.

## 2. Scenario

The ticket from the office manager reads: "Since the contractor 'optimised' the Wi-Fi on Friday: laptops connect but
are slow; some new laptops say *Can't connect to this network*; the barcode scanners in the warehouse no longer see
CORP at all; people near the kitchen lose Wi-Fi at lunchtime; and someone noticed their laptop got a 10.0.99.x address."

You have read access to the controller history (none — the contractor did not save notes), full access to WLC1, a
modern laptop (LAPTOP1, dual-band, Wi-Fi 6) and a barcode scanner (IOT1, 2.4 GHz only, WPA2-PSK). The design standard
the site should meet is the one from Labs 11-04 and 11-05.

| Expected state | Value |
|---|---|
| 2.4 GHz plan | AP1 = 1, AP2 = 6, AP3 = 11, 20 MHz, power level 3 |
| 5 GHz plan | AP1 = 36, AP2 = 44, AP3 = 149, 40 MHz, power level 2 |
| WLAN 1 | SSID CORP, WPA2, AES (CCMP), PSK ASCII passphrase, interface `users` (VLAN 10), all radios |

## 3. Required Devices

| Device | Role | Physical / emulated | Packet Tracer | Qty |
|---|---|---|---|---|
| R1 | VLAN gateways, DHCP (option 43) | IOSv 15.9 / any ISR | ISR4331 | 1 |
| SW1 | PoE access switch | Catalyst 9200-P / IOSvL2 15.2 | 3560-24PS | 1 |
| WLC1 | Controller, management 10.0.99.10 | AireOS 3504/5520 (8.10) or Catalyst 9800 (17.x) | WLC-2504 | 1 |
| AP1–AP3 | Dual-band lightweight APs | Cisco 2800/3800/9100 series | LAP 3702i | 3 |
| LAPTOP1 | Dual-band Wi-Fi 6 client | Windows 11 / Linux / macOS laptop | Laptop-PT | 1 |
| IOT1 | 2.4 GHz-only WPA2-PSK client | Older laptop/USB adapter limited to 2.4 GHz, or a scanner | Laptop-PT with a 2.4 GHz card | 1 |

> **Platform honesty:** faults F1–F3 are RF faults and only show on real radios. In **Packet Tracer** you can inject
> and fix F4–F7 and do the full GUI rebuild (Task 9) on a WLC-2504; treat F1–F3 as data-analysis exercises with the
> representative outputs in section 10. The 9800-CL can be emulated but virtual APs cannot join it. Fault injection uses
> [scripts/wlc1-fault-injection.txt](scripts/wlc1-fault-injection.txt) (AireOS CLI), run by an instructor or a partner;
> on a 9800, apply the same changes in the GUI.

## 4. Topology

```mermaid
flowchart TB
    R1["R1<br/>Gi0/0.10 10.0.10.1 · Gi0/0.99 10.0.99.1<br/>pools WLAN-USERS, AP-MGMT (option 43)"] == "Gi0/0 — trunk 10,99 native 999 — Gi0/0" === SW1["SW1<br/>Vlan99 10.0.99.2"]
    SW1 == "Gi0/1 — trunk 10,99 — port 1" === WLC1["WLC1<br/>management 10.0.99.10 (VLAN 99)<br/>users 10.0.10.5 (VLAN 10)"]
    SW1 -- "Gi0/2 VLAN 99" --- AP1["AP1<br/>office west"]
    SW1 -- "Gi0/3 VLAN 99" --- AP2["AP2<br/>office east"]
    SW1 -- "Gi1/0 VLAN 99" --- AP3["AP3<br/>warehouse, next to kitchen"]
    LAP["LAPTOP1 (dual-band)"] -. "CORP" .- AP2
    IOT["IOT1 (2.4 GHz only)"] -. "CORP" .- AP3
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | Description |
|---|---|---|---|---|
| R1 | Gi0/0.10 | 10.0.10.1/24 | — | Wireless users, pool WLAN-USERS (.10–.254) |
| R1 | Gi0/0.99 | 10.0.99.1/24 | — | Management, pool AP-MGMT (.100–.254), option 43 |
| SW1 | Vlan99 | 10.0.99.2/24 | 10.0.99.1 | Switch management |
| WLC1 | management (VLAN 99) | 10.0.99.10/24 | 10.0.99.1 | Controller, GUI `https://10.0.99.10` |
| WLC1 | dynamic `users` (VLAN 10) | 10.0.10.5/24 | 10.0.10.1 | Client interface for CORP |
| AP1–AP3 | Gi0 | DHCP 10.0.99.100+ | 10.0.99.1 | Local mode |
| LAPTOP1, IOT1 | wlan0 | DHCP 10.0.10.x (correct) | 10.0.10.1 | 10.0.99.x is a symptom of F6 |

## 6. VLAN Table

| VLAN | Name | Subnet | Gateway | SW1 ports | WLC mapping |
|---|---|---|---|---|---|
| 10 | USERS | 10.0.10.0/24 | 10.0.10.1 | Trunks | Interface `users` → WLAN 1 CORP |
| 99 | MGMT | 10.0.99.0/24 | 10.0.99.1 | Gi0/2, Gi0/3, Gi1/0, trunks, SVI | Management interface (no WLAN) |
| 666 | BLACKHOLE | — | — | Gi1/1–Gi1/3 (shutdown) | — |
| 999 | NATIVE-UNUSED | — | — | Native on trunks | — |

## 7. Configuration Files

| Device | File |
|---|---|
| R1 | [configs/final/R1.cfg](configs/final/R1.cfg) |
| SW1 | [configs/final/SW1.cfg](configs/final/SW1.cfg) |
| WLC1 | Baseline in Task 1, faults in [scripts/wlc1-fault-injection.txt](scripts/wlc1-fault-injection.txt), rebuild in Task 9 |

The wired side has no faults: R1/SW1 are the same in the initial and final state. Machine-readable topology: [lab.yaml](lab.yaml).

## 8. Implementation Steps

**Task 1 — Baseline (before the faults).** Apply R1/SW1, set up WLC1 (management 10.0.99.10/24 VLAN 99, interface
`users` VLAN 10 → 10.0.10.5/24, DHCP server 10.0.10.1), join AP1–AP3, create WLAN 1 `CORP` as in the expected-state
table and apply the RF plan (Lab 11-04 Task 4 and Lab 11-05 Task 5 commands). Confirm both clients connect and get
10.0.10.x. **Save a baseline:** `show run-config commands` output to a text file (AireOS), or **Commands → Upload File
→ Configuration** from the GUI. Then let your partner run the fault-injection script while you are away.

**Task 2 — Collect symptoms (deliverable: ticket log).** Without changing anything, record from each client: SSID
visible on which band, connection result and error text, IP address, channel, RSSI, SNR/noise, data rate. Linux:
`nmcli -f SSID,CHAN,FREQ,SIGNAL,SECURITY dev wifi list` and `iw dev wlan0 link`; Windows: `netsh wlan show interfaces`
and `netsh wlan show networks mode=bssid`; also note the client's own error ("incorrect password", "can't connect").

**Task 3 — 2.4 GHz plan check.** `show advanced 802.11b summary`. Compare the channels with the expected state and
with the 1/6/11 rule. For each pair of APs calculate whether their 22 MHz channels overlap (centre = 2407 + 5·n MHz,
overlap if centres are < 22–25 MHz apart). Look at `show ap auto-rf 802.11b AP2` (interference, channel utilisation,
nearby APs).

**Task 4 — 5 GHz plan check.** `show advanced 802.11a summary` and `show ap config 802.11a AP2` / `AP3`: channel,
width, power. Two APs on the same channel and width that hear each other (`show ap auto-rf 802.11a AP2` → nearby APs
with RSSI better than about −80 dBm) share airtime as one cell. Decide which setting(s) to change and why.

**Task 5 — Non-Wi-Fi interference near the kitchen (fault F3).** At 12:15 the controller records the data below for
AP3 (from `show ap auto-rf 802.11b AP3` and `show ap auto-rf 802.11a AP3` at 10:00 and 12:15). Read it and answer:
which band is affected, which channels, what kind of source, and what you can change on the WLAN side.

| Time | Band / channel | Noise (dBm) | Interference | Channel utilisation | Clients |
|---|---|---|---|---|---|
| 10:00 | 2.4 GHz / 11 | −95 | 2 % | 18 % | 4 |
| 12:15 | 2.4 GHz / 11 | −72 | 61 % | 88 % | 4 |
| 10:00 | 5 GHz / 149 | −96 | 0 % | 9 % | 6 |
| 12:15 | 5 GHz / 149 | −96 | 0 % | 11 % | 6 |

If your APs support CleanAir, also check **Monitor → Cleanair → Worst Air-Quality Report** or
`show 802.11b cleanair device type all`, which classifies interferers (for example *Microwave Oven*).

**Task 6 — WLAN security and mapping.** `show wlan 1` and, for a failing client, `show client detail <mac>` and the
GUI **Monitor → Clients**. Check: Layer 2 security, WPA2 ciphers, AKM, PSK format, interface name, radio policy,
status. For each finding write the symptom it explains.

**Task 7 — Fix one fault at a time and retest.** After each change: the client-side retest from Task 2 and one
controller command that proves the change. Keep the order RF first (F1, F2), then WLAN (F4–F7), then document F3.
CLI hints (AireOS): `config 802.11b channel ap APn <ch>` and `config 802.11a chan_width APn 40` with the radio disabled;
`config wlan disable 1` before changing WLAN security, `config wlan enable 1` after.

**Task 8 — Root-cause summary.** One line per fault: symptom → evidence → root cause → fix. Add the preventive action
(change control, saved baseline, RRM settings).

**Task 9 — Rebuild the WPA2-PSK WLAN cleanly in the GUI.** Delete WLAN 1 (**WLANs** → select CORP → **Remove Selected**
→ Go) and build it again so that nothing the contractor touched survives. AireOS GUI, step by step (screens as on
AireOS 8.10 / Packet Tracer WLC-2504; labels may vary slightly):

1. **Log in** at `https://10.0.99.10` → *Login* screen; click **Advanced** in the top-right corner if the
   Monitoring dashboard opens (8.x defaults to the Network Summary view).
2. **WLANs** tab → drop-down **Create New** → **Go**. The *WLANs > New* screen shows four fields:
   **Type** = WLAN, **Profile Name** = `CORP`, **SSID** = `CORP`, **ID** = 1 → **Apply**.
3. **WLANs > Edit 'CORP' → General** tab. The screen shows Profile Name, Type, SSID, Status, Security Policies,
   Radio Policy, Interface/Interface Group(G), Broadcast SSID. Set **Status** ☑ Enabled, **Radio Policy** = All,
   **Interface/Interface Group(G)** = `users`, **Broadcast SSID** ☑ Enabled. The *Security Policies* line still reads
   `[WPA2][Auth(802.1X)]` — the default you will change next.
4. **Security** tab → **Layer 2** sub-tab. *Layer 2 Security* drop-down = **WPA+WPA2**. In *WPA+WPA2 Parameters*:
   ☐ WPA Policy, ☑ **WPA2 Policy**, *WPA2 Encryption* ☑ **AES**, ☐ TKIP (and ☐ CCMP256/GCMP on 8.x if shown).
   In *Authentication Key Management*: ☐ 802.1X, ☑ **PSK**; *PSK Format* = **ASCII**; type the passphrase (8–63
   characters) in the field below it. Leave *Fast Transition* and *PMF* at their defaults unless your clients need them.
5. **Security** tab → **Layer 3** sub-tab: *Layer 3 Security* = **None**. **AAA Servers** sub-tab: leave empty (PSK
   needs no RADIUS).
6. **QoS** tab: *Quality of Service* = **Silver (best effort)**.
7. **Advanced** tab: *Allow AAA Override* ☐ (not needed for PSK), *Client Exclusion* ☑ Enabled (60 s), *DHCP Addr. Assignment*
   ☑ Required (blocks clients with a static address), *P2P Blocking Action* = **Disabled** (office) — then **Apply**.
   Acknowledge the pop-up that changing parameters disconnects clients.
8. **Save Configuration** (link at the top right) → **OK**. The WLANs list now shows *WLAN ID 1, Type WLAN, Profile
   Name CORP, WLAN SSID CORP, Admin Status Enabled, Security Policies [WPA2][Auth(PSK)]*.

Catalyst 9800 GUI equivalent: **Configuration → Tags & Profiles → WLANs → + Add** → *General*: Profile Name/SSID
`CORP`, WLAN ID 1, Status Enabled, Radio Policy all bands → *Security → Layer2*: **WPA2 Policy**, *WPA2 Encryption*
**AES(CCMP128)**, *Auth Key Mgmt* **PSK**, *Pre-Shared Key* (ASCII) → **Apply to Device**; then **Policy** profile with
VLAN 10 and a **Policy Tag** mapping WLAN CORP → that policy profile, assigned to AP1–AP3.

Connect LAPTOP1 and IOT1 again and run section 9.

## 9. Verification

| # | Command / check | Expected after the repair | Proves |
|---|---|---|---|
| 1 | WLC `show advanced 802.11b summary` | AP1 1, AP2 6, AP3 11 | F1 fixed, 1.11.a |
| 2 | WLC `show advanced 802.11a summary` | AP1 36, AP2 44, AP3 149, 40 MHz, level 2 | F2 fixed, 1.11.a |
| 3 | WLC `show ap auto-rf 802.11a AP2` | No neighbour of ours on the same channel; interference low | 1.11.c CCI removed |
| 4 | F3 analysis | 2.4 GHz noise −95 → −72 dBm only at lunchtime, 5 GHz unchanged → microwave oven near AP3; move AP3's clients to 5 GHz (band select) and/or relocate AP3/the oven; 2.4 GHz channel choice cannot fix a broadband interferer | 1.11.c interference |
| 5 | WLC `show wlan 1` | Status Enabled, Interface `users`, Radio Policy All, WPA2 Enabled, AES Enabled, TKIP Disabled, PSK Enabled, 802.1X Disabled | 5.10 configuration |
| 6 | WLAN list in the GUI | `[WPA2][Auth(PSK)]`, Admin Status Enabled | 5.10 GUI |
| 7 | WLC `show client detail <LAPTOP1 mac>` | Policy Manager State RUN, Policy Type RSN (WPA2), Encryption Cipher CCMP (AES), AKM PSK, Interface `users`, VLAN 10, RSSI/SNR values | 5.10 end-to-end, 1.11.c |
| 8 | IOT1 | Sees CORP on 2.4 GHz, connects, gets 10.0.10.x | F7 fixed |
| 9 | LAPTOP1 `ping 10.0.10.1`, `ip addr` / `ipconfig` | 10.0.10.x, gateway reachable | F6 fixed |

## 10. Expected Output

Representative output; values and exact layout differ by release and AP model.

**As found (with faults):**

```text
(WLC1) >show advanced 802.11b summary
AP Name            MAC Address        Slot  Admin    Oper  Channel   TxPower
-----------------  -----------------  ----  -------  ----  --------  ---------------
AP1                00:2a:10:55:a1:10  0     ENABLED  UP    1*        *3/8 (11 dBm)
AP2                00:2a:10:55:a2:10  0     ENABLED  UP    3*        *3/8 (11 dBm)
AP3                00:2a:10:55:a3:10  0     ENABLED  UP    6*        *3/8 (11 dBm)

(WLC1) >show advanced 802.11a summary
AP Name            MAC Address        Slot  Admin    Oper  Channel            TxPower
-----------------  -----------------  ----  -------  ----  -----------------  ---------------
AP1                00:2a:10:55:a1:10  1     ENABLED  UP    (36,40)*           *2/7 (17 dBm)
AP2                00:2a:10:55:a2:10  1     ENABLED  UP    (36,40,44,48)*     *1/7 (20 dBm)
AP3                00:2a:10:55:a3:10  1     ENABLED  UP    (36,40,44,48)*     *1/7 (20 dBm)
```

```text
(WLC1) >show wlan 1
WLAN Identifier.................................. 1
Profile Name..................................... CORP
Network Name (SSID).............................. CORP
Status........................................... Enabled
...
Interface........................................ management
Radio Policy..................................... 802.11a only
...
Security
   802.11 Authentication:........................ Open System
   ...
   Wi-Fi Protected Access (WPA/WPA2/WPA3)........ Enabled
      WPA (SSN IE)............................... Disabled
      WPA2 (RSN IE).............................. Enabled
         TKIP Cipher............................. Enabled
         AES Cipher.............................. Disabled
      Auth Key Management
         802.1x.................................. Disabled
         PSK..................................... Enabled
```

(The PSK format is not shown in `show wlan`; check it in the GUI Layer 2 tab or in `show run-config commands`, where the
key itself is hidden.)

**After the repair:**

```text
(WLC1) >show client detail 5c:e9:1e:10:20:30
Client MAC Address............................... 5c:e9:1e:10:20:30
Client Username ................................. N/A
AP Name.......................................... AP2
Client State..................................... Associated
Wireless LAN Id.................................. 1
Wireless LAN Network Name (SSID)................. CORP
IP Address....................................... 10.0.10.12
Channel.......................................... 44
Policy Manager State............................. RUN
Policy Type...................................... RSN (WPA2)
Authentication Key Management.................... PSK
Encryption Cipher................................ CCMP (AES)
Interface........................................ users
VLAN............................................. 10
Radio Signal Strength Indicator.................. -55 dBm
Signal to Noise Ratio............................ 38 dB
```

## 11. Troubleshooting Scenarios

The seven faults the ticket contains, with the reasoning you should have documented in Task 8.

**F1 — 2.4 GHz adjacent-channel interference** (AP1 1, AP2 3, AP3 6)

- *Symptom:* slow 2.4 GHz, high retries everywhere, though no two APs share a channel.
- *Evidence:* channel 3 (2411–2433 MHz) overlaps channel 1 (2401–2423) and channel 6 (2426–2448); `show ap auto-rf
  802.11b AP2` shows high interference.
- *Fix:* AP2 → 6, AP3 → 11.

**F2 — 5 GHz co-channel interference** (AP2 and AP3 both 36 at 80 MHz, maximum power)

- *Symptom:* laptops are connected on 5 GHz with strong RSSI but throughput is far below expectations.
- *Evidence:* both radios on (36,40,44,48); each lists the other as a nearby AP on the same channel with strong RSSI;
  channel utilisation high on both.
- *Root cause:* one 80 MHz channel shared by two cells (they defer to each other), and maximum power makes the shared
  area larger. Also 80 MHz overlaps AP1's 36/40.
- *Fix:* 40 MHz, AP2 → 44, AP3 → 149, power level 2.

**F3 — Non-Wi-Fi interference at lunchtime** (microwave oven near AP3)

- *Symptom:* Wi-Fi drops near the kitchen around 12:00–13:00.
- *Evidence:* 2.4 GHz noise floor −95 → −72 dBm and utilisation 88 % on AP3 only at 12:15; 5 GHz unaffected;
  CleanAir (if available) reports a microwave oven. A microwave oven radiates around 2.45 GHz, strongest across the
  upper 2.4 GHz channels.
- *Fix:* steer capable clients to 5 GHz (band select / design), move the AP or the oven, keep 2.4 GHz for devices
  that need it. Changing channel helps little against a broadband interferer.

**F4 — TKIP only on a WPA2 WLAN**

- *Symptom:* new Wi-Fi 6 laptops show *Can't connect to this network*; older clients connect but stay at 54 Mb/s or less.
- *Evidence:* `show wlan 1` → TKIP Enabled, AES Disabled. 802.11n/ac/ax high-throughput rates require CCMP (AES);
  many current client drivers refuse TKIP.
- *Fix:* AES enabled, TKIP disabled (`config wlan security wpa wpa2 ciphers aes enable 1`,
  `config wlan security wpa wpa2 ciphers tkip disable 1`).

**F5 — PSK stored as HEX**

- *Symptom:* every client that types the published passphrase gets "incorrect password"; the WLC client list shows
  the client failing in the 4-way handshake (`show client detail` stays in `8021X_REQD`/`START`, or the trap log shows
  MIC failures for the client).
- *Evidence:* GUI **Security → Layer 2** → PSK Format = HEX. A 64-hex-digit PSK is the raw key, not a passphrase; the
  passphrase users type is hashed (PBKDF2 with the SSID) into a different key.
- *Fix:* PSK Format ASCII, re-enter the passphrase.

**F6 — WLAN mapped to the management interface**

- *Symptom:* clients get 10.0.99.x (from pool AP-MGMT) instead of 10.0.10.x; users can reach the controller and AP
  addresses; AP-MGMT addresses run out.
- *Evidence:* `show wlan 1` → Interface `management`; R1 `show ip dhcp binding` shows client MACs in 10.0.99.x.
- *Fix:* interface `users`; on R1 `clear ip dhcp binding <address>` for the wrong leases.

**F7 — Radio policy 802.11a only**

- *Symptom:* IOT1 (2.4 GHz only) does not see CORP at all; LAPTOP1 is unaffected.
- *Evidence:* `show wlan 1` → Radio Policy 802.11a only; a scan from IOT1 lists no CORP BSSID.
- *Fix:* Radio Policy All (`config wlan radio 1 all`).

## 12. Final Solution

| Area | Final state |
|---|---|
| 2.4 GHz | AP1 1, AP2 6, AP3 11, 20 MHz, level 3 |
| 5 GHz | AP1 36, AP2 44, AP3 149, 40 MHz, level 2 |
| Interference | AP3 area: 5 GHz preferred for capable clients; oven or AP relocated (facilities ticket) |
| WLAN 1 CORP | Enabled, interface `users` (VLAN 10), radio policy All, WPA2 + AES, PSK ASCII, Silver QoS, DHCP required, rebuilt in the GUI |
| Process | Saved baseline, change record for every RF/WLAN change |

Wired configs (unchanged): [R1](configs/final/R1.cfg) · [SW1](configs/final/SW1.cfg). Fault list:
[scripts/wlc1-fault-injection.txt](scripts/wlc1-fault-injection.txt).

## 13. Lessons Learned

- Start with the RF layer: overlapping channels, shared channels and raised noise floors look like "slow Wi-Fi"
  long before any configuration error does.
- Adjacent-channel interference (1/3/6) corrupts frames; co-channel interference (same channel) costs airtime;
  non-Wi-Fi interference raises the noise floor and lowers SNR.
- WPA2 means AES/CCMP; TKIP is legacy and blocks modern clients and high data rates.
- PSK format matters: ASCII = passphrase (8–63 characters), HEX = 64-digit raw key.
- A WLAN works only when SSID, security, interface/VLAN and radio policy are all correct — check `show wlan` and a
  real client's `show client detail` together.
- Save a baseline before anyone "optimises" the controller.

> **ملاحظة:** تداخل القنوات المتجاورة (مثل 1 و3) يُفسد الإطارات، أما مشاركة القناة نفسها فتقسم وقت البث بين الخلايا؛ والفرن الميكروويف يرفع مستوى الضوضاء في 2.4 GHz فقط.

### References

- Cisco Wireless Controller Configuration Guide (AireOS 8.10), WLANs and WPA2: <https://www.cisco.com/c/en/us/td/docs/wireless/controller/8-10/config-guide/b_cg810.html>
- Cisco — Catalyst 9800 WLAN configuration (WPA2-PSK): <https://www.cisco.com/c/en/us/support/wireless/catalyst-9800-series-wireless-controllers/products-installation-and-configuration-guides-list.html>
- Cisco — CleanAir technology overview: <https://www.cisco.com/c/en/us/td/docs/wireless/controller/technotes/8-6/b_CleanAir_Deployment_Guide.html>
- IEEE 802.11-2020 (RSN, CCMP, PSK derivation): <https://standards.ieee.org/ieee/802.11/7028/>

## 14. Cleanup and Reset

1. **Restore or reset WLC1:** load your Task 1 baseline (**Commands → Download File → Configuration**), or remove the
   lab objects: WLAN 1, the `users` interface, and return every radio to RRM (`config 802.11b channel ap APn global`,
   `config 802.11a channel ap APn global`, `config 802.11a txPower ap APn global`, `config 802.11a chan_width APn 20`).
   For a factory reset: `clear config` then `reset system` (AireOS); delete the WLC in Packet Tracer.
2. **Fault script:** delete any local copy of the injection file in which you typed a real hex key.
3. **R1/SW1:** `clear ip dhcp binding *`; full reset with `write erase`, `delete flash:vlan.dat` (SW1) and `reload`.
4. **Clients:** forget the CORP profile on LAPTOP1 and IOT1.
5. **Packet Tracer / emulator:** close without saving or keep the `.pkt` outside the repository; delete the GNS3
   project or Stop → Wipe → Delete the CML lab.
