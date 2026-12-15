# Lab 11-04 — RF Math and a 2.4 GHz Non-Overlapping Channel Plan

| Item | Value |
|---|---|
| Lab ID | `ccna-lab-11-04-rf-math-24ghz-channel-plan` |
| Track / Module | CCNA — [11 Wireless Networking](../../README.md) |
| Level | 1 Fundamentals — calculate, plan, configure and measure one 2.4 GHz floor |
| Difficulty | Beginner |
| Estimated time | 120 minutes |
| Platforms | Packet Tracer (WLC-2504 + LAPs or AccessPoint-PT), physical Wi-Fi client for measurements; GNS3/EVE-NG/CML for the wired part (Catalyst 9800-CL + physical APs) |
| Requirements | Calculator or spreadsheet; Packet Tracer 8.x (free) or a Cisco WLC (AireOS 8.x / Catalyst 9800) with lightweight APs; any laptop with Wi-Fi for Task 5 (sample data provided if you have none) |
| Exam mapping | CCNA 200-301 v1.1 — 1.11.a, 1.11.c |
| Validation status | Static review — R1/SW1 configs checked by `tools/lint_configs.py`; WLC steps and measurements are documented procedures, not executed |

## 1. Objective

- Derive the 2.4 GHz channel centre frequencies and prove with arithmetic why only **1, 6 and 11** do not overlap.
- Do the RF math a WLAN engineer uses every day: **mW ↔ dBm**, the 3 dB and 10 dB rules, **EIRP**, **free-space
  path loss**, a simple **link budget**, **RSSI** and **SNR**.
- Build a channel plan for two floors so that no AP shares a channel with a neighbour beside, above or below it.
- Configure the plan on a WLC by setting a **static channel and transmit power** per AP radio, and verify it.
- **Measure** RSSI, noise and channel from a real client, and compare the measurements with your predictions.

## 2. Scenario

A 40 m × 20 m open-plan office has three ceiling-mounted lightweight APs on one line (AP1, AP2, AP3, 13 m apart).
Users complain about slow 2.4 GHz Wi-Fi. The previous installer left every AP on channel 6 at full power because
"auto never worked". Before RRM is trusted again, the facilities manager wants a documented, measurable static plan
for 2.4 GHz, and a plan for the second floor that is being fitted out directly above (AP4–AP6).

Design targets (typical for data and light voice):

| Target | Value |
|---|---|
| Minimum RSSI at the cell edge | −67 dBm |
| Minimum SNR at the cell edge | 25 dB |
| 2.4 GHz channel width | 20 MHz only |
| Same-channel neighbours | None beside, above or below |

## 3. Required Devices

| Device | Role | Packet Tracer | Real / emulated alternative | Qty |
|---|---|---|---|---|
| R1 | VLAN gateways, DHCP with option 43 | ISR4331 or 2911 | IOSv 15.9 | 1 |
| SW1 | PoE access switch | 3560-24PS | IOSvL2 15.2 (no PoE) / Catalyst 9200-P | 1 |
| WLC1 | Wireless LAN controller, management 10.0.99.10 | WLC-2504 | AireOS 3504/5520 or Catalyst 9800-CL 17.x | 1 |
| AP1–AP3 | Lightweight APs, local mode | LAP-PT / 3702i | Any Cisco lightweight AP (hardware) | 3 |
| LAPTOP1 | Measurement client | Laptop-PT with wireless card | Linux, Windows or macOS laptop with Wi-Fi | 1 |

> **Platform honesty:** RF cannot be emulated in GNS3/EVE-NG/CML, and virtual 9800-CL controllers cannot join
> virtual APs. Packet Tracer models association and channels but not real dBm values, and its WLC-2504 GUI does not
> expose every per-AP RF setting on every PT release — if the AP radio page is missing, set the channel on
> standalone **AccessPoint-PT** devices (Config → Port 1 → Channel) for the plan part. The **measurement** part
> (Task 5) needs a physical Wi-Fi client and any access point; if you have none, use the sample measurements in
> section 10 and do the comparison on paper. R1 and SW1 configs run on IOSv/IOSvL2 for the wired part.

## 4. Topology

```mermaid
flowchart TB
    R1["R1<br/>Gi0/0.10 10.0.10.1 · Gi0/0.99 10.0.99.1<br/>DHCP + option 43"] == "Gi0/0 — trunk 10,99 native 999 — Gi0/0" === SW1["SW1<br/>Vlan99 10.0.99.2"]
    SW1 == "Gi0/1 — trunk 10,99 — port 1" === WLC1["WLC1<br/>10.0.99.10"]
    SW1 -- "Gi0/2 VLAN 99 PoE" --- AP1["AP1 · ch 1"]
    SW1 -- "Gi0/3 VLAN 99 PoE" --- AP2["AP2 · ch 6"]
    SW1 -- "Gi1/0 VLAN 99 PoE" --- AP3["AP3 · ch 11"]
    AP1 -. "802.11 2.4 GHz" .- LAP["LAPTOP1<br/>measurement client"]
```

Floor plan (top view, floor 1; floor 2 is identical and directly above):

```mermaid
flowchart LR
    A1["AP1 (x = 7 m)<br/>F1: ch 1 · F2: AP4 ch 6"] --- A2["AP2 (x = 20 m)<br/>F1: ch 6 · F2: AP5 ch 11"] --- A3["AP3 (x = 33 m)<br/>F1: ch 11 · F2: AP6 ch 1"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | Description |
|---|---|---|---|---|
| R1 | Gi0/0.10 | 10.0.10.1/24 | — | Wireless users, pool WLAN-USERS |
| R1 | Gi0/0.99 | 10.0.99.1/24 | — | Management, pool AP-MGMT (.100–.254) with option 43 |
| SW1 | Vlan99 | 10.0.99.2/24 | 10.0.99.1 | Switch management |
| WLC1 | management (VLAN 99) | 10.0.99.10/24 | 10.0.99.1 | Controller |
| WLC1 | dynamic `users` (VLAN 10) | 10.0.10.5/24 | 10.0.10.1 | Client VLAN |
| AP1–AP3 | Gi0 | DHCP 10.0.99.100+ | 10.0.99.1 | Join WLC via option 43 (`f104.0a00.630a`) |
| LAPTOP1 | wlan0 | DHCP 10.0.10.10+ | 10.0.10.1 | Measurement client |

## 6. VLAN Table

| VLAN | Name | Subnet | Gateway | SW1 ports |
|---|---|---|---|---|
| 10 | USERS | 10.0.10.0/24 | 10.0.10.1 | Trunks Gi0/0, Gi0/1 |
| 99 | MGMT | 10.0.99.0/24 | 10.0.99.1 | Gi0/2, Gi0/3, Gi1/0 (APs), trunks, SVI |
| 666 | BLACKHOLE | — | — | Gi1/1–Gi1/3 (shutdown) |
| 999 | NATIVE-UNUSED | — | — | Native VLAN on trunks |

## 7. Configuration Files

| Device | File |
|---|---|
| R1 | [configs/final/R1.cfg](configs/final/R1.cfg) |
| SW1 | [configs/final/SW1.cfg](configs/final/SW1.cfg) |
| WLC1 | CLI/GUI procedure in section 8, Task 4 |

Machine-readable topology: [lab.yaml](lab.yaml).

## 8. Implementation Steps

**Task 1 — Wired side and AP join.** Apply [R1.cfg](configs/final/R1.cfg) and [SW1.cfg](configs/final/SW1.cfg).
Bring up WLC1 with management 10.0.99.10/24 (VLAN 99 tagged, gateway 10.0.99.1), a dynamic interface `users` in
VLAN 10 and one WPA2-PSK WLAN `CORP` on that interface (exactly as in [Lab 11-01](../ccna-lab-11-01-wlc-wlan-wpa2-wpa3/README.md)
Tasks 2–5). Power the APs and confirm all three joined (`show ap summary`). Record the as-found state with
`show advanced 802.11b summary`: all on channel 6, power level 1.

**Task 2 — 2.4 GHz channel arithmetic (worksheet W1).** The centre frequency of 2.4 GHz channel *n* (1–13) is
**2407 + 5·n MHz**. A DSSS/HR-DSSS (802.11b) signal occupies 22 MHz, an OFDM (802.11g/n) signal 20 MHz.

1. Calculate the centre frequencies of channels 1, 3, 6, 11 and 13.
2. Calculate the occupied range (centre ± 11 MHz) of channels 1, 3, 6 and 11.
3. Show which pairs overlap and how many MHz apart two centres must be so that 22 MHz signals do not overlap.
4. Explain why a European site (channels 1–13) can use 1, 5, 9, 13 with 20 MHz OFDM-only clients but the CCNA answer
   remains 1, 6, 11.
5. Explain why a 40 MHz channel in 2.4 GHz leaves no second non-overlapping channel.

**Task 3 — RF math (worksheet W2).** Use dBm = 10·log10(P / 1 mW), the rules "+3 dB ≈ ×2, +10 dB = ×10", and the
free-space path loss FSPL(dB) = 20·log10(d in km) + 20·log10(f in MHz) + 32.44.

1. Convert to dBm: 100 mW, 50 mW, 25 mW, 1 mW, 0.001 mW. Convert to mW: 23 dBm, −70 dBm.
2. An AP radio transmits 17 dBm into a 2 m cable with 2 dB loss and a 4 dBi antenna. What is the **EIRP** in dBm and mW?
3. FSPL on channel 6 (2437 MHz) at 1 m, 10 m and 20 m. What happens to FSPL every time the distance doubles?
4. **Link budget:** with the EIRP from step 2, a client 15 m away behind two drywalls (3 dB each) and a 0 dBi client
   antenna: what RSSI do you expect? With a noise floor of −92 dBm, what is the SNR?
5. Cell edge check: at 25 m through three drywalls, is the −67 dBm / 25 dB SNR target met?
6. Why should the AP's transmit power roughly match the client's (≈ 14–17 dBm), even if the AP could transmit louder?

**Task 4 — Configure the static channel plan on WLC1.** Disable each radio while you change it (its clients are
disconnected by a channel change anyway), set channel and power, then enable it again:

```text
config 802.11b disable AP1
config 802.11b channel ap AP1 1
config 802.11b txPower ap AP1 3
config 802.11b enable AP1
config 802.11b disable AP2
config 802.11b channel ap AP2 6
config 802.11b txPower ap AP2 3
config 802.11b enable AP2
config 802.11b disable AP3
config 802.11b channel ap AP3 11
config 802.11b txPower ap AP3 3
config 802.11b enable AP3
save config
```

GUI equivalent (AireOS): **Wireless → Access Points → Radios → 802.11b/g/n** → blue arrow next to AP1 → **Configure**
→ *RF Channel Assignment*: **Custom**, channel 1 → *Tx Power Level Assignment*: **Custom**, level 3 → **Apply**, then
**Save Configuration**. Catalyst 9800 CLI (exec mode): `ap name AP1 dot11 24ghz channel 1` and
`ap name AP1 dot11 24ghz txpower 3`; GUI: **Configuration → Wireless → Access Points → 2.4 GHz Radios**.

Power levels are relative: level 1 is the radio's maximum for the regulatory domain and each step down is roughly
−3 dB (half the power). Level 3 is therefore about 6 dB below maximum — check the dBm value the controller shows for
your AP model. A static (custom) channel removes that radio from Dynamic Channel Assignment.

Write the floor 2 plan (AP4–AP6) into worksheet W1 as well, following the rule "no same channel beside, above or below".

**Task 5 — Measure from a client (worksheet W3).** Associate LAPTOP1 to `CORP` and measure at 1 m, 5 m and 10 m from
AP1 in line of sight, and at 10 m behind one wall. Use one of:

```bash
# Linux (iw)
sudo iw dev wlan0 scan | grep -E "^BSS|freq:|signal:|SSID:|DS Parameter set"
iw dev wlan0 link                 # connected BSSID, freq, signal, tx bitrate
iw dev wlan0 survey dump          # noise per frequency (driver dependent)
```

```text
:: Windows
netsh wlan show interfaces            :: channel, radio type, signal %, receive/transmit rate
netsh wlan show networks mode=bssid   :: every BSSID with its channel and signal %
```

macOS: hold **Option** and click the Wi-Fi icon (RSSI, noise, channel), or `sudo wdutil info`.

For each point record channel, RSSI (dBm), noise (dBm), SNR = RSSI − noise, and the data rate. Then compare the 1 m
and 10 m RSSI difference with the 20 dB that free space predicts for ×10 distance, and explain the deviation
(multipath, antenna pattern, body loss, walls). Finally, list every BSSID you hear on 2.4 GHz with its channel —
neighbours on channels other than 1/6/11 are a finding for the report.

## 9. Verification

| # | Command / check | Expected | Proves |
|---|---|---|---|
| 1 | WLC `show ap summary` | AP1–AP3 joined, local mode | Lab ready |
| 2 | WLC `show advanced 802.11b summary` | AP1 ch 1, AP2 ch 6, AP3 ch 11, power level 3, marked as custom (`*`) | 1.11.a plan applied |
| 3 | WLC `show ap config 802.11b AP2` | `Current Channel ... 6`, `Channel Assignment ... Custom`, Tx power level 3 | Per-AP setting |
| 4 | Worksheet W1 | Values match section 10; floor 2: AP4 = 6, AP5 = 11, AP6 = 1 | 1.11.a reasoning |
| 5 | Worksheet W2 | Values match section 10 within ±0.5 dB | 1.11.c RF math |
| 6 | LAPTOP1 `iw dev wlan0 link` / `netsh wlan show interfaces` near AP1 | Channel 1 (2412 MHz), RSSI near the prediction | Measurement |
| 7 | Worksheet W3 | RSSI drops ≈ 15–25 dB from 1 m to 10 m, wall adds a few dB; SNR ≥ 25 dB inside the cell | 1.11.c measurement vs model |

## 10. Expected Output

Representative output; MACs, power values in dBm and exact column layout differ by AP model and release.

```text
(WLC1) >show advanced 802.11b summary
Member RRM Information
AP Name            MAC Address        Slot  Admin    Oper  Channel   TxPower
-----------------  -----------------  ----  -------  ----  --------  ---------------
AP1                00:2a:10:33:c1:f0  0     ENABLED  UP    1*        *3/8 (11 dBm)
AP2                00:2a:10:33:c2:10  0     ENABLED  UP    6*        *3/8 (11 dBm)
AP3                00:2a:10:33:c3:20  0     ENABLED  UP    11*       *3/8 (11 dBm)
```

(`*` = globally/custom assigned, not chosen by RRM.)

```text
$ iw dev wlan0 link
Connected to 00:2a:10:33:c1:f2 (on wlan0)
        SSID: CORP
        freq: 2412
        signal: -41 dBm
        tx bitrate: 72.2 MBit/s MCS 7 short GI
```

**W1 answers:** centres ch 1 = 2412, ch 3 = 2422, ch 6 = 2437, ch 11 = 2462, ch 13 = 2472 MHz. Ranges (±11 MHz):
ch 1 2401–2423, ch 3 2411–2433, ch 6 2426–2448, ch 11 2451–2473. Channel 3 overlaps both 1 and 6; 1/6/11 do not
overlap. Centres must be at least 22 MHz apart → 5 channel numbers (25 MHz). With 20 MHz OFDM and channels up to 13,
1/5/9/13 are 20 MHz apart and just touch, but 802.11b clients and the US channel set (1–11) make 1/6/11 the safe
answer. A 40 MHz channel covers about 40 of the 83.5 MHz band, so only one fits without overlap.
Floor 2: AP4 = 6, AP5 = 11, AP6 = 1.

**W2 answers:**

| Step | Result |
|---|---|
| 1 | 100 mW = 20 dBm; 50 mW ≈ 17 dBm; 25 mW ≈ 14 dBm; 1 mW = 0 dBm; 0.001 mW = −30 dBm; 23 dBm ≈ 200 mW; −70 dBm = 0.0000001 mW (100 pW) |
| 2 | EIRP = 17 − 2 + 4 = 19 dBm ≈ 79 mW |
| 3 | FSPL ≈ 40.2 dB (1 m), 60.2 dB (10 m), 66.2 dB (20 m); +6 dB per doubling of distance |
| 4 | FSPL(15 m) ≈ 63.7 dB → RSSI = 19 − 63.7 − 6 ≈ −50.7 dBm; SNR ≈ 41.3 dB |
| 5 | FSPL(25 m) ≈ 68.1 dB → RSSI = 19 − 68.1 − 9 ≈ −58.1 dBm, SNR ≈ 33.9 dB → target met |
| 6 | Communication is two-way: a loud AP makes a client think it is close, but the client's weaker uplink fails (asymmetric link); large cells also increase co-channel contention |

**Sample W3 data** (use if you have no hardware):

| Point | Channel | RSSI | Noise | SNR | Rate |
|---|---|---|---|---|---|
| 1 m LOS | 1 | −34 dBm | −94 dBm | 60 dB | 144 Mb/s |
| 5 m LOS | 1 | −46 dBm | −94 dBm | 48 dB | 130 Mb/s |
| 10 m LOS | 1 | −53 dBm | −93 dBm | 40 dB | 104 Mb/s |
| 10 m, one wall | 1 | −58 dBm | −93 dBm | 35 dB | 78 Mb/s |

From 1 m to 10 m the sample drops 19 dB (free space predicts 20 dB); the wall costs 5 dB.

## 11. Troubleshooting Scenarios

**Fault A — The plan disappears after a controller restart**

- *Break it:* apply Task 4 without `save config`, then `reset system` and answer **N** when asked to save.
- *Symptoms:* after the reload all APs are back on channel 6 at power level 1; users report the old slowness.
- *Diagnose:* `show advanced 802.11b summary` (no `*` custom markers, channel 6 everywhere); compare with your W1 plan.
- *Fix:* reapply the per-AP channel and power, then `save config` (GUI: **Save Configuration**). On a 9800, `write memory`.

**Fault B — Adjacent-channel interference from a "creative" plan**

- *Break it:* set AP1 = 1, AP2 = 4, AP3 = 8.
- *Symptoms:* throughput drops in all three cells and retries increase although no two APs share a channel.
- *Diagnose:* W1 ranges show 1/4 and 4/8 overlap; on the client `netsh wlan show networks mode=bssid` or
  `iw dev wlan0 scan` lists the overlapping channels; on the WLC `show ap auto-rf 802.11b AP2` shows high interference
  and channel utilisation.
- *Root cause:* overlapping channels cannot defer to each other with carrier sense, they just corrupt each other's
  frames — worse than sharing a channel.
- *Fix:* return to 1/6/11.

**Fault C — Floor 2 copies floor 1**

- *Break it:* plan AP4 = 1, AP5 = 6, AP6 = 11 (directly above the same channels).
- *Symptoms:* in a real building, users near the ceiling/floor between AP1 and AP4 see co-channel contention; the
  WLC reports AP4 as a strong same-channel neighbour of AP1 (`show ap auto-rf 802.11b AP1` → nearby APs).
- *Fix:* rotate the floor 2 plan (6/11/1) so no channel is stacked.

**Fault D — Strong signal, poor experience**

- *Break it:* set every AP to power level 1.
- *Symptoms:* RSSI looks excellent everywhere, but clients stay connected to a far AP ("sticky clients") and upload
  is slow.
- *Diagnose:* W2 step 6; compare the client's RSSI to its uplink rate in `show client detail <mac>`.
- *Fix:* reduce power (level 3–4) so cells match client power, or let RRM TPC manage it.

## 12. Final Solution

| AP | Floor | Channel | Width | Power level |
|---|---|---|---|---|
| AP1 | 1 | 1 | 20 MHz | 3 |
| AP2 | 1 | 6 | 20 MHz | 3 |
| AP3 | 1 | 11 | 20 MHz | 3 |
| AP4 (planned) | 2, above AP1 | 6 | 20 MHz | 3 |
| AP5 (planned) | 2, above AP2 | 11 | 20 MHz | 3 |
| AP6 (planned) | 2, above AP3 | 1 | 20 MHz | 3 |

Wired configs: [R1](configs/final/R1.cfg) · [SW1](configs/final/SW1.cfg). WLC: Task 4 commands.

## 13. Lessons Learned

- 2.4 GHz has room for exactly three 20 MHz non-overlapping channels in the CCNA sense: 1, 6, 11.
- Overlapping channels (1/4/8) are worse than sharing one channel, because stations cannot defer to each other.
- dB math is additive: EIRP = Tx − cable loss + antenna gain; RSSI = EIRP − path loss − obstacles + client gain.
- Free-space loss grows 6 dB per doubling of distance; walls and bodies add more, which is why you measure.
- SNR, not RSSI alone, decides the data rate a client can use.
- Plan in three dimensions: floors above and below are neighbours too.

> **ملاحظة:** الإشارة الأقوى ليست دائماً أفضل؛ إذا كانت قدرة الـ AP أعلى بكثير من قدرة جهاز العميل يصبح الاتصال غير متماثل ويضعف الرفع (upload).

### References

- Cisco — Radio Resource Management White Paper: <https://www.cisco.com/c/en/us/td/docs/wireless/controller/technotes/8-3/b_RRM_White_Paper.html>
- Cisco Wireless Controller Configuration Guide (AireOS 8.10), Radio Resource Management: <https://www.cisco.com/c/en/us/td/docs/wireless/controller/8-10/config-guide/b_cg810.html>
- Cisco Catalyst 9800 Series Configuration Guide: <https://www.cisco.com/c/en/us/support/wireless/catalyst-9800-series-wireless-controllers/products-installation-and-configuration-guides-list.html>
- `iw` documentation (Linux wireless): <https://wireless.docs.kernel.org/en/latest/en/users/documentation/iw.html>

## 14. Cleanup and Reset

1. **Return the radios to RRM:** for each AP `config 802.11b disable APn`, `config 802.11b channel ap APn global`,
   `config 802.11b txPower ap APn global`, `config 802.11b enable APn`, then `save config` (9800:
   `ap name APn dot11 24ghz channel auto`, `ap name APn dot11 24ghz txpower auto`).
2. **WLC:** delete the `CORP` WLAN and the `users` interface if they were created only for this lab, or reset the
   controller (`clear config` + `reset system` on AireOS; delete the WLC in Packet Tracer).
3. **R1/SW1:** `clear ip dhcp binding *`; full reset with `write erase`, `delete flash:vlan.dat` (SW1) and `reload`.
4. **LAPTOP1:** forget the `CORP` network (`nmcli connection delete CORP`, Windows `netsh wlan delete profile name=CORP`).
5. **Packet Tracer / emulator:** close without saving or keep the `.pkt` outside the repository; delete the GNS3 project
   or Stop → Wipe → Delete the CML lab.
