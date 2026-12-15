# Lab 11-05 — 5 GHz Channel Plan, Channel Width and an RF Validation Survey

| Item | Value |
|---|---|
| Lab ID | `ccna-lab-11-05-5ghz-channel-plan-rf-survey` |
| Track / Module | CCNA — [11 Wireless Networking](../../README.md) |
| Level | 2 Intermediate — dual-band design with DFS and channel-width trade-offs, controller RRM settings and a measured survey |
| Difficulty | Intermediate |
| Estimated time | 180 minutes |
| Platforms | Physical WLC + APs (recommended), Packet Tracer for the configuration part, GNS3/EVE-NG/CML for the wired part |
| Requirements | Cisco WLC (AireOS 8.x or Catalyst 9800) with 4 dual-band lightweight APs, or Packet Tracer 8.x (free) for configuration only; a laptop with Wi-Fi and `iw`/`netsh`/`wdutil`; spreadsheet; sample survey data provided |
| Exam mapping | CCNA 200-301 v1.1 — 1.11.a, 1.11.c |
| Validation status | Static review — R1/SW1 configs checked by `tools/lint_configs.py`; WLC steps and survey are documented procedures, not executed |

## 1. Objective

- Count the non-overlapping 5 GHz channels per **U-NII band** and per **channel width** (20/40/80 MHz) for a given
  regulatory domain, and identify which ones require **DFS**.
- Choose a channel width with arithmetic: throughput gain versus fewer channels and a higher noise floor (lower SNR).
- Configure the controller: 5 GHz DCA channel list and width, and a static per-AP channel/width plan for four APs.
- Run an RF **validation survey** at defined points, compute primary and secondary coverage, SNR and co-channel
  overlap, and decide whether the design passes.
- Interpret a DFS radar event and its effect on the channel plan.

## 2. Scenario

The office from Lab 11-04 moves its users to 5 GHz. The floor (40 m × 30 m) now has four dual-band APs in a 2 × 2
grid: AP1 (north-west), AP2 (north-east), AP3 (south-west), AP4 (south-east), about 20 m apart. A neighbouring
company on the same floor uses 80 MHz channels and the building is 4 km from an airport weather radar.

Design requirements:

| # | Requirement |
|---|---|
| D1 | Every point of the floor: primary 5 GHz RSSI ≥ −67 dBm and SNR ≥ 25 dB |
| D2 | Voice roaming: a **secondary** AP at ≥ −70 dBm at every point |
| D3 | No two of our APs on the same 5 GHz channel; prefer non-DFS channels |
| D4 | Highest practical throughput without breaking D1–D3 |

## 3. Required Devices

| Device | Role | Physical / emulated | Packet Tracer | Qty |
|---|---|---|---|---|
| R1 | VLAN gateways, DHCP with option 43 | IOSv 15.9 / any ISR | ISR4331 | 1 |
| SW1 | PoE access switch | Catalyst 9200-P / IOSvL2 15.2 (no PoE) | 3560-24PS | 1 |
| WLC1 | Controller, management 10.0.99.10 | AireOS 3504/5520 (8.10) or Catalyst 9800 (17.x) | WLC-2504 | 1 |
| AP1–AP4 | Dual-band lightweight APs, local mode | Cisco 2800/3800/9100 series | LAP 3702i | 4 |
| LAPTOP1 | Survey client | Laptop with 802.11ac/ax adapter | Laptop-PT | 1 |

> **Platform honesty:** 5 GHz behaviour (DFS, channel width, RSSI) exists only on real radios. Packet Tracer lets you
> practise the controller workflow but does not compute RF values or DFS events, and its WLC GUI may not expose every
> RRM page — use the AireOS CLI commands below on real hardware, or do Tasks 1–3 and 6–7 on paper with the sample data.
> Catalyst 9800-CL can be emulated, but virtual APs cannot join it. Check your country's regulatory domain: this lab
> uses the FCC (-A/-B) channel set; ETSI (-E) domains differ (U-NII-3 is often not available for indoor WLAN).

## 4. Topology

```mermaid
flowchart TB
    R1["R1<br/>Gi0/0.10 10.0.10.1 · Gi0/0.99 10.0.99.1"] == "Gi0/0 — trunk 10,99 native 999 — Gi0/0" === SW1["SW1<br/>Vlan99 10.0.99.2"]
    SW1 == "Gi0/1 — trunk 10,99 — port 1" === WLC1["WLC1<br/>10.0.99.10"]
    SW1 -- "Gi0/2 VLAN 99" --- AP1["AP1 NW · 149/153"]
    SW1 -- "Gi0/3 VLAN 99" --- AP2["AP2 NE · 36/40"]
    SW1 -- "Gi1/0 VLAN 99" --- AP3["AP3 SW · 157/161"]
    SW1 -- "Gi1/1 VLAN 99" --- AP4["AP4 SE · 44/48"]
    AP1 -. "5 GHz survey" .- LAP["LAPTOP1"]
```

Floor grid (survey points P1–P9 on a 3 × 3 grid between the APs):

```mermaid
flowchart TB
    subgraph North
    A1["AP1 149/153"] --- P2["P2"] --- A2["AP2 36/40"]
    end
    subgraph Middle
    P4["P4"] --- P5["P5 (centre)"] --- P6["P6"]
    end
    subgraph South
    A3["AP3 157/161"] --- P8["P8"] --- A4["AP4 44/48"]
    end
    A1 --- P4 --- A3
    A2 --- P6 --- A4
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | Description |
|---|---|---|---|---|
| R1 | Gi0/0.10 | 10.0.10.1/24 | — | Wireless users |
| R1 | Gi0/0.99 | 10.0.99.1/24 | — | Management, AP pool .100–.254 with option 43 |
| SW1 | Vlan99 | 10.0.99.2/24 | 10.0.99.1 | Switch management |
| WLC1 | management | 10.0.99.10/24 | 10.0.99.1 | Controller |
| WLC1 | dynamic `users` | 10.0.10.5/24 | 10.0.10.1 | Client VLAN 10 |
| AP1–AP4 | Gi0 | DHCP 10.0.99.100+ | 10.0.99.1 | Local mode |
| LAPTOP1 | wlan0 | DHCP 10.0.10.10+ | 10.0.10.1 | Survey client |

## 6. VLAN Table

| VLAN | Name | Subnet | Gateway | SW1 ports |
|---|---|---|---|---|
| 10 | USERS | 10.0.10.0/24 | 10.0.10.1 | Trunks |
| 99 | MGMT | 10.0.99.0/24 | 10.0.99.1 | Gi0/2, Gi0/3, Gi1/0, Gi1/1 (APs), trunks, SVI |
| 666 | BLACKHOLE | — | — | Gi1/2–Gi1/3 (shutdown) |
| 999 | NATIVE-UNUSED | — | — | Native VLAN on trunks |

## 7. Configuration Files

| Device | File |
|---|---|
| R1 | [configs/final/R1.cfg](configs/final/R1.cfg) |
| SW1 | [configs/final/SW1.cfg](configs/final/SW1.cfg) |
| WLC1 | CLI/GUI procedure in section 8, Tasks 4–5 |

Machine-readable topology: [lab.yaml](lab.yaml).

## 8. Implementation Steps

**Task 1 — 5 GHz channel inventory (worksheet W1).** The centre frequency of 5 GHz channel *n* is **5000 + 5·n MHz**.
For the FCC domain fill in, per band: channel numbers, DFS yes/no, and the number of non-overlapping channels at 20, 40
and 80 MHz.

| Band | 20 MHz channels | DFS | # 20 MHz | # 40 MHz | # 80 MHz |
|---|---|---|---|---|---|
| U-NII-1 | 36, 40, 44, 48 | | | | |
| U-NII-2A | 52, 56, 60, 64 | | | | |
| U-NII-2C | 100 … 144 | | | | |
| U-NII-3 | 149, 153, 157, 161, 165 | | | | |

Then answer: how many 40 MHz channels are available **without DFS**? Calculate the centre frequency of channel 36 and
of the 40 MHz channel made of 36 + 40 (centre channel 38).

**Task 2 — Channel width trade-off (worksheet W2).**

1. Thermal noise rises by 10·log10(2) ≈ 3 dB every time the channel width doubles. If a client measures −62 dBm and
   the noise floor is −95 dBm at 20 MHz, what is the SNR at 20, 40 and 80 MHz?
2. The neighbour's 80 MHz channel is 36–48 (centre 42). Which of your channels does it overlap at 20, 40 and 80 MHz?
3. Path loss at 5180 MHz is higher than at 2437 MHz by 20·log10(5180 / 2437). How many dB? What does that mean for
   5 GHz cell size at the same EIRP?
4. Choose the width for D4 and justify it with D1 and D3.

**Task 3 — Channel plan (deliverable).** Assign one 40 MHz channel to each AP so that no channel repeats, no DFS
channel is used, and the APs nearest the neighbour (AP1 and AP3, west wall) avoid the neighbour's 36–48 where possible. Write
the plan as *primary channel / width*. Explain what you would change if the regulatory domain were ETSI (no U-NII-3).

**Task 4 — Controller RRM settings (AireOS CLI).** Global 802.11a parameters are changed with the 5 GHz network
disabled — do this in a maintenance window:

```text
config 802.11a disable network
config advanced 802.11a channel dca chan-width 40
config advanced 802.11a channel delete 52
config advanced 802.11a channel delete 56
config advanced 802.11a channel delete 60
config advanced 802.11a channel delete 64
config 802.11a enable network
```

Delete the U-NII-2C DFS channels (100–144) the same way if your design avoids DFS completely. GUI: **Wireless →
802.11a/n/ac → RRM → DCA** (channel width, DCA channel list); **Wireless → 802.11a/n/ac → Network** (Network Status).
On a Catalyst 9800: **Configuration → Radio Configurations → RRM → 5 GHz Band → DCA**.

**Task 5 — Static per-AP plan.** Apply your Task 3 plan, for example:

```text
config 802.11a disable AP1
config 802.11a chan_width AP1 40
config 802.11a channel ap AP1 149
config 802.11a txPower ap AP1 2
config 802.11a enable AP1
```

Repeat for AP2 (36), AP3 (157) and AP4 (44), then `save config`. The primary channel is the one you set; with
40 MHz width the AP bonds the adjacent channel (149 + 153). 9800 exec equivalents:
`ap name AP1 dot11 5ghz channel width 40`, `ap name AP1 dot11 5ghz channel 149`, `ap name AP1 dot11 5ghz txpower 2`.

**Task 6 — Validation survey (worksheet W3).** Walk the nine points P1–P9 with LAPTOP1. At each point record, for
every one of your 5 GHz BSSIDs: channel, RSSI and noise. Linux:

```bash
sudo iw dev wlan0 scan freq 5180 5220 5745 5785 | grep -E "^BSS|freq:|signal:|SSID:"
iw dev wlan0 survey dump | grep -E "frequency|noise"
```

Windows: `netsh wlan show networks mode=bssid` (signal in %, channel). macOS: `sudo wdutil info` or Option-click the
Wi-Fi icon. Signal percentages are not dBm — note which tool you used and convert only if the vendor documents the
mapping. For each point compute: strongest AP (primary), second-strongest (secondary), SNR = primary RSSI − noise.
Mark every point PASS/FAIL against D1 and D2.

**Task 7 — Compare with RRM and analyse a DFS event.**

1. Run `show ap auto-rf 802.11a AP1` and record noise, interference, load and the nearby-AP list with RSSI and
   channel (this is RRM's own measurement from the AP's point of view).
2. Optional: set one AP back to `config 802.11a channel ap AP2 global` and let DCA choose; compare its choice with
   yours after `config advanced 802.11a channel global once`.
3. Read this trap log from a site that used channel 100 and answer: what happened, what did the clients experience,
   and why does your plan avoid it?

```text
Radar signals have been detected on channel 100 by 802.11a radio with MAC: 00:2a:10:44:a1:10 and slot 1
Channel changed for Base Radio MAC: 00:2a:10:44:a1:10 on 802.11a radio. Old channel: 100. New Channel: 36. Why: Radar.
```

## 9. Verification

| # | Command / check | Expected | Proves |
|---|---|---|---|
| 1 | WLC `show advanced 802.11a channel` | DCA width 40 MHz; 52–64 (and optionally 100–144) not in the DCA list | Controller settings |
| 2 | WLC `show advanced 802.11a summary` | AP1 149, AP2 36, AP3 157, AP4 44 (custom `*`), no repeats | 1.11.a plan |
| 3 | WLC `show ap config 802.11a AP1` | Channel 149, width 40 MHz, power level 2 | Per-AP width |
| 4 | WLC `show ap auto-rf 802.11a AP1` | Noise around −90 to −95 dBm; neighbour AP list with our APs on other channels | RF view of the AP |
| 5 | LAPTOP1 `iw dev wlan0 link` at P5 | freq 5180, 5220, 5745 or 5785 (one of our primaries), signal ≥ −67 dBm | Client view |
| 6 | Worksheets W1–W3 | Match section 10; every survey point PASS or a documented corrective action | 1.11.a/1.11.c design and measurement |

## 10. Expected Output

Representative output; values and column layout differ by AP model and release.

```text
(WLC1) >show advanced 802.11a summary
Member RRM Information
AP Name            MAC Address        Slot  Admin    Oper  Channel      TxPower
-----------------  -----------------  ----  -------  ----  -----------  ---------------
AP1                00:2a:10:44:a1:10  1     ENABLED  UP    (149,153)*   *2/7 (17 dBm)
AP2                00:2a:10:44:a2:10  1     ENABLED  UP    (36,40)*     *2/7 (17 dBm)
AP3                00:2a:10:44:a3:10  1     ENABLED  UP    (157,161)*   *2/7 (17 dBm)
AP4                00:2a:10:44:a4:10  1     ENABLED  UP    (44,48)*     *2/7 (17 dBm)
```

**W1 answers (FCC):**

| Band | DFS | # 20 MHz | # 40 MHz | # 80 MHz |
|---|---|---|---|---|
| U-NII-1 (36–48) | No | 4 | 2 | 1 |
| U-NII-2A (52–64) | Yes | 4 | 2 | 1 |
| U-NII-2C (100–144) | Yes | 12 | 6 | 3 |
| U-NII-3 (149–165) | No | 5 | 2 | 1 |
| **Total** | | **25** | **12** | **6** |

Without DFS: 4 × 40 MHz (36/40, 44/48, 149/153, 157/161). Channel 36 = 5180 MHz; the 36 + 40 channel is centred on
channel 38 = 5190 MHz.

**W2 answers:** SNR 33 dB (20 MHz), 30 dB (40 MHz), 27 dB (80 MHz). The neighbour's 80 MHz block 36–48 overlaps 36, 40,
44, 48 at 20 MHz, 36/40 and 44/48 at 40 MHz, and is identical to 36–48 at 80 MHz. 20·log10(5180/2437) ≈ 6.5 dB more loss
→ smaller 5 GHz cells at equal EIRP (offset with higher 5 GHz power or more APs). 40 MHz meets D1 (≈ 30 dB SNR in the
example), gives four non-DFS channels for four APs (D3) and doubles throughput versus 20 MHz (D4); 80 MHz would leave
only two non-DFS channels and 3 dB less SNR.

**Plan answer:** two APs must use the U-NII-1 channels that the neighbour's 80 MHz block overlaps, so give them to
the APs farthest from the neighbour's (west) wall: AP1 149, AP3 157 (west side, U-NII-3) and AP2 36, AP4 44 (east side,
U-NII-1). No two adjacent APs share a channel. Under ETSI: 20 MHz with 36–48 plus DFS 52–64/100–140, or 40 MHz using DFS channels
with the radar risk documented.

**Sample W3 survey data** (dBm; noise −94 dBm everywhere; 40 MHz):

| Point | AP1 149 | AP2 36 | AP3 157 | AP4 44 | Primary | Secondary | SNR | D1 | D2 |
|---|---|---|---|---|---|---|---|---|---|
| P1 (at AP1) | −38 | −66 | −67 | −74 | AP1 | AP2 −66 | 56 | PASS | PASS |
| P2 | −55 | −54 | −72 | −71 | AP2 | AP1 −55 | 40 | PASS | PASS |
| P5 (centre) | −63 | −62 | −64 | −65 | AP2 | AP1 −63 | 32 | PASS | PASS |
| P6 | −70 | −55 | −73 | −57 | AP2 | AP4 −57 | 39 | PASS | PASS |
| P8 | −72 | −75 | −58 | −69 | AP3 | AP4 −69 | 36 | PASS | PASS |
| P9 (corner, storeroom) | −78 | −74 | −71 | −69 | AP4 | AP3 −71 | 25 | FAIL (−69 dBm) | FAIL (−71 dBm) |

Corrective action for P9: raise AP4 by one power level or move AP4 2–3 m towards the storeroom, then re-measure.

**DFS answer:** the AP detected radar on channel 100, stopped transmitting on it, and moved to channel 36. Clients
were disconnected and had to rescan; with many APs this causes a cascade of channel changes. Avoiding DFS channels near
the radar avoids the outage.

## 11. Troubleshooting Scenarios

**Fault A — Width too wide for the AP density**

- *Break it:* `config advanced 802.11a channel dca chan-width 80` and set all four APs to `global` (RRM).
- *Symptoms:* two APs end up on the same 80 MHz block (only two non-DFS 80 MHz channels exist), throughput at P5 falls,
  retries rise.
- *Diagnose:* `show advanced 802.11a summary` (duplicate channel blocks), `show ap auto-rf 802.11a AP1` (nearby APs on
  the same channel with strong RSSI), W1 arithmetic.
- *Fix:* return to 40 MHz, or keep 80 MHz only with DFS channels and a documented radar risk.

**Fault B — Client cannot see the SSID on 5 GHz**

- *Break it:* on WLC1 `config 802.11a disable network` and forget to re-enable it after Task 4.
- *Symptoms:* LAPTOP1 sees `CORP` only on 2.4 GHz; `iw dev wlan0 link` shows freq 2412/2437/2462.
- *Diagnose:* `show 802.11a` → `802.11a Network ... Disabled`; `show advanced 802.11a summary` shows Oper DOWN.
- *Fix:* `config 802.11a enable network`.

**Fault C — Survey numbers do not match the controller**

- *Break it:* survey with Windows `netsh` and compare the signal percentage directly with the −67 dBm target.
- *Symptoms:* every point "passes" with 80–99 % although P9 is below −67 dBm.
- *Diagnose:* the percentage is a vendor-specific quality value, not dBm; compare with `show client detail <mac>` on
  the WLC (RSSI and SNR as seen by the AP) or use `iw`/`wdutil`, which report dBm.
- *Fix:* survey with a tool that reports dBm and record the tool and adapter in the report — different adapters
  measure differently, so always survey with the same client type the users have.

**Fault D — DFS channel left in a static plan**

- *Break it:* set AP3 to channel 100 statically.
- *Symptoms:* AP3 takes about a minute to start transmitting after boot or a channel change (channel availability
  check); on a radar event it moves away and clients drop.
- *Fix:* follow the Task 3 rule (non-DFS where possible) or accept DFS with the documented risk.

## 12. Final Solution

| AP | Position | Primary channel | Width | Bonded channels | DFS | Power level |
|---|---|---|---|---|---|---|
| AP1 | NW (neighbour wall) | 149 | 40 MHz | 149 + 153 | No | 2 |
| AP2 | NE | 36 | 40 MHz | 36 + 40 | No | 2 |
| AP3 | SW (neighbour wall) | 157 | 40 MHz | 157 + 161 | No | 2 |
| AP4 | SE | 44 | 40 MHz | 44 + 48 | No | 2 (raise to 1 if P9 fails) |

Controller: DCA width 40 MHz, DFS channels 52–64 removed from the DCA list. Wired configs:
[R1](configs/final/R1.cfg) · [SW1](configs/final/SW1.cfg).

## 13. Lessons Learned

- 5 GHz has about 25 non-overlapping 20 MHz channels (FCC), but only 4 non-DFS 40 MHz and 2 non-DFS 80 MHz channels;
  width multiplies throughput and divides the channel count.
- Every doubling of width costs about 3 dB of SNR; wide channels need strong signals.
- 5 GHz loses about 6.5 dB more than 2.4 GHz over the same distance, so cell size differs between the bands.
- DFS channels add capacity but can move on radar detection — plan where radar is likely.
- A design is only valid after a validation survey with the client type the users have, in dBm.

> **ملاحظة:** مضاعفة عرض القناة تضاعف السرعة النظرية، لكنها تقلل عدد القنوات المتاحة وترفع مستوى الضوضاء بحوالي 3 dB، لذلك ليست الأعرض دائماً الأفضل.

### References

- Cisco — Radio Resource Management White Paper (DCA, channel width): <https://www.cisco.com/c/en/us/td/docs/wireless/controller/technotes/8-3/b_RRM_White_Paper.html>
- Cisco — Dynamic Frequency Selection (DFS) on Cisco access points: <https://www.cisco.com/c/en/us/support/docs/wireless-mobility/wireless-lan-wlan/212432-dynamic-frequency-selection-dfs-on-cisco.html>
- Cisco Wireless Controller Configuration Guide (AireOS 8.10): <https://www.cisco.com/c/en/us/td/docs/wireless/controller/8-10/config-guide/b_cg810.html>
- FCC — U-NII rules (47 CFR Part 15 Subpart E): <https://www.ecfr.gov/current/title-47/chapter-I/subchapter-A/part-15/subpart-E>

## 14. Cleanup and Reset

1. **Return the APs to RRM:** for each AP `config 802.11a disable APn`, `config 802.11a channel ap APn global`,
   `config 802.11a txPower ap APn global`, `config 802.11a chan_width APn 20` (or your default), `config 802.11a enable APn`.
2. **Restore the DCA list and width:** `config 802.11a disable network`, `config advanced 802.11a channel add 52` (and 56,
   60, 64, plus any 100–144 you removed), `config advanced 802.11a channel dca chan-width 20` (or your site default),
   `config 802.11a enable network`, `save config`.
3. **R1/SW1:** `clear ip dhcp binding *`; full reset with `write erase`, `delete flash:vlan.dat` (SW1) and `reload`.
4. **LAPTOP1:** forget the lab SSID and delete survey files that contain building plans you may not share.
5. **Packet Tracer / emulator:** close without saving; delete the GNS3 project or Stop → Wipe → Delete the CML lab.
