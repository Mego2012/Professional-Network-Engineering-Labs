# Lab 13-02 — RF Design Math, Channel Planning and a WPA3-Personal Autonomous AP on Virtual Radios

**Scope:** Supplementary — wireless was removed from ENCOR 350-401 v1.2 (it was v1.1 3.3/5.4). The lab practises CCNA 200-301 wireless principles and the ENCOR v1.2 trunking objective on the AP uplink.

| Item | Value |
|---|---|
| Lab ID | `encor-lab-13-02-rf-design-and-wpa3-personal-hwsim` |
| Track / Module | CCNP ENCOR — [13 Enterprise Wireless](../../README.md) (Supplementary) |
| Level | 1 Fundamentals |
| Difficulty | Intermediate |
| Estimated time | 150 minutes (Part 1 design: 60, Part 2 build: 90) |
| Platforms | Any Linux host/VM (bare metal, VMware Workstation, VirtualBox, GNS3/CML/EVE-NG Linux node) + IOSvL2 in GNS3, CML or EVE-NG |
| Requirements | Linux kernel with `mac80211_hwsim` (Ubuntu 24.04: `linux-modules-extra-$(uname -r)`), hostapd/wpa_supplicant 2.10+, iw, tcpdump, tshark, python3-yaml — all free. IOSvL2 15.2 (CML reference image). No Wi-Fi hardware needed. 2 nodes — fits CML-Free |
| Exam mapping | ENCOR 350-401 v1.2 — 3.1.a; CCNA 200-301 v1.1 — 1.11.a–d, 2.7, 5.9; CCNA 200-301 v2.0 — 1.5.a–d, 1.6, 2.2.b |
| Validation status | Static review — configurations checked by `tools/lint_configs.py`, scripts by ruff/shellcheck; the lab was **not** executed |

> **What is real and what is simulated.** `mac80211_hwsim` is a Linux kernel driver that creates software radios which
> talk to each other through the kernel instead of the air. hostapd and wpa_supplicant run unchanged on them, so SSIDs,
> beacons, SAE, PMF and the 4-way handshake are the real protocol implementations. The radio link itself is ideal:
> hwsim reports a constant signal level and has no path loss, so **RF behaviour is studied with the design exercise in
> Part 1**, not measured on the virtual radios. A USB adapter with AP mode lets you repeat Part 2 over real RF.

## 1. Objective

- Convert between mW and dBm, calculate EIRP, free-space path loss, RSSI, SNR and a cell radius, and check the answers with a script.
- Correct a faulty AP plan: non-overlapping 2.4 GHz channels, 5 GHz channel width and bonding, DFS avoidance, EIRP limits and co-channel interference; justify disabling redundant 2.4 GHz radios.
- Read the regulatory domain of a radio with `iw` (allowed channels, DFS, maximum power) and compare two countries.
- Build an autonomous AP with hostapd: a WPA3-Personal SSID (SAE, PMF required) and a WPA2/WPA3 transition guest SSID, each mapped to a VLAN on an 802.1Q trunk.
- Configure the switch side (trunk, SVIs, DHCP) and troubleshoot trunk and client security-parameter faults from a Linux client.
- Capture and interpret beacons (RSN AKM, PMF bits), SAE commit/confirm and the EAPOL 4-way handshake.

## 2. Scenario

A small design office will receive Wi-Fi on its second floor (60 m × 40 m, six ceiling AP positions). The previous
contractor left a draft plan that the facilities team suspects is wrong, and the network team wants to prototype the
SSID design before buying controllers: one WPA3-only staff SSID in VLAN 10 and a guest SSID in VLAN 30 that still accepts
older WPA2 phones. You verify the draft with calculations and a checker, then build the SSIDs on a Linux "autonomous AP"
connected by a trunk to the distribution switch SW1, exactly as a standalone AP would be.

## 3. Required Devices

| Device | Role | Image / software | Qty |
|---|---|---|---|
| WLAN-HOST | Linux host: radio 0 = AP (hostapd), radio 1 = client (wpa_supplicant in namespace `sta`); management 10.0.99.20 | Ubuntu 24.04 LTS VM or bare metal with `mac80211_hwsim`, hostapd, wpa_supplicant, iw, tcpdump, tshark, isc-dhcp-client, python3-yaml | 1 |
| SW1 | Distribution switch: trunk, SVIs, DHCP pools | IOSvL2 15.2 (or any Catalyst) | 1 |

The two radios, the AP and the client all live inside WLAN-HOST; only the trunk leaves the host.

## 4. Topology

```mermaid
flowchart LR
    subgraph HOST["WLAN-HOST (Ubuntu 24.04)"]
        direction TB
        AP["phy0 / wlan0 — hostapd<br/>SSID LAB-WPA3 → br10<br/>SSID LAB-GUEST (wlan0_1) → br30<br/>channel 6"]
        STA["phy1 / wlan1 — wpa_supplicant<br/>namespace sta (client)"]
        MON["hwsim0<br/>capture point"]
        BR["br10 = eth0.10 + wlan0<br/>br30 = eth0.30 + wlan0_1<br/>eth0.99 10.0.99.20/24"]
        STA -. "virtual 802.11" .- AP
        AP --- BR
    end
    BR -- "eth0 — Gi0/0<br/>802.1Q trunk 10,30,99<br/>native 999" --- SW1["SW1<br/>Vlan10 10.0.10.1/24<br/>Vlan30 10.0.30.1/24<br/>Vlan99 10.0.99.1/24<br/>DHCP pools"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| SW1 | Vlan10 | 10.0.10.1/24 | Gateway and DHCP for SSID LAB-WPA3 (pool 10.0.10.21–254) |
| SW1 | Vlan30 | 10.0.30.1/24 | Gateway and DHCP for SSID LAB-GUEST (pool 10.0.30.21–254), ACL GUEST-NO-INTERNAL |
| SW1 | Vlan99 | 10.0.99.1/24 | Management gateway |
| WLAN-HOST | eth0.99 | 10.0.99.20/24 | AP host management |
| WLAN-HOST | br10 / br30 | none (Layer 2 only) | SSID-to-VLAN bridges |
| Client (ns `sta`) | wlan1 | DHCP 10.0.10.x or 10.0.30.x | Depends on the SSID |

## 6. VLAN Table

| VLAN | Name | Subnet | Gateway | Carried on |
|---|---|---|---|---|
| 10 | WLAN-CORP | 10.0.10.0/24 | 10.0.10.1 | SW1 Gi0/0 trunk ↔ WLAN-HOST eth0.10 → br10 → SSID LAB-WPA3 |
| 30 | WLAN-GUEST | 10.0.30.0/24 | 10.0.30.1 | SW1 Gi0/0 trunk ↔ eth0.30 → br30 → SSID LAB-GUEST |
| 99 | MGMT | 10.0.99.0/24 | 10.0.99.1 | SW1 Gi0/0 trunk ↔ eth0.99 |
| 999 | NATIVE-UNUSED | — | — | Trunk native VLAN, no traffic |

An autonomous AP that bridges several SSIDs to several VLANs needs a **trunk**; a controller-based AP in local mode
needs only an access port (compare [Lab 13-01](../encor-lab-13-01-c9800-wpa3-enterprise/README.md)).

## 7. Configuration Files

| File | Purpose |
|---|---|
| [configs/final/SW1.cfg](configs/final/SW1.cfg) | Switch final configuration |
| [configs/final/hostapd-lab13-02.conf](configs/final/hostapd-lab13-02.conf) | hostapd: two BSSs, SAE/PMF and transition mode |
| [configs/final/wpa_supplicant-sta.conf](configs/final/wpa_supplicant-sta.conf) | Client profiles for both SSIDs |
| [scripts/setup-hwsim-lab.sh](scripts/setup-hwsim-lab.sh) | Loads hwsim, builds VLAN bridges and the client namespace (`teardown` to undo) |
| [scripts/check_rf_design.py](scripts/check_rf_design.py) | Checks the worksheet answers and the channel plan |
| [design/rf-answers.yaml](design/rf-answers.yaml) | Worksheet to fill in |
| [design/channel-plan-draft.yaml](design/channel-plan-draft.yaml) | Faulty draft plan (starting point) |
| [design/channel-plan-final.yaml](design/channel-plan-final.yaml) | Final solution plan |

Topology: [lab.yaml](lab.yaml). Replace every `CHANGE_ME_LAB_ONLY` with your own values before use.

## 8. Implementation Steps

### Part 1 — RF design (no lab equipment needed)

**Task 1 — RF worksheet**

Work out each value by hand (calculator allowed), write it into `design/rf-answers.yaml`, then check:

```bash
python3 scripts/check_rf_design.py answers design/rf-answers.yaml
```

| Key | Question | Formula |
|---|---|---|
| q1 | 50 mW in dBm | dBm = 10·log10(mW) |
| q2 | EIRP with 17 dBm Tx power, 2 dB cable loss, 4 dBi antenna | EIRP = Tx − loss + gain |
| q3 | That EIRP in mW | mW = 10^(dBm/10) |
| q4 | Free-space path loss at 5500 MHz over 20 m | FSPL = 20·log10(d m) + 20·log10(f MHz) − 27.55 |
| q5 | RSSI at that distance through one 3 dB wall, client antenna 0 dBi | RSSI = EIRP − FSPL − wall |
| q6 | SNR with a −92 dBm noise floor | SNR = RSSI − noise |
| q7 | How many dB more does 5500 MHz lose than 2437 MHz at the same distance? | 20·log10(f1/f2) |
| q8 | Free-space distance at which EIRP 19 dBm at 5500 MHz falls to −67 dBm | solve the FSPL formula for d |

Pass criterion: 8/8. Then answer in one sentence each: why is a 5 GHz cell smaller than a 2.4 GHz cell at the same power
(q7), and why does the design target use −67 dBm and an SNR of at least 25 dB for voice?

**Task 2 — Fix the draft channel plan**

```bash
python3 scripts/check_rf_design.py plan design/channel-plan-draft.yaml
```

The checker models path loss as `PL(d) = FSPL(1 m) + 10·n·log10(d)` with the site's exponent n = 3.0, and evaluates:
2.4 GHz channels in {1, 6, 11} at 20 MHz; valid 5 GHz channel/width bonding; no DFS channels (site rule); EIRP within
the limits; cell-edge RSSI ≥ −67 dBm on 5 GHz; and every pair of overlapping radios heard below the −82 dBm
co-channel threshold. Copy the draft to `design/channel-plan-mine.yaml` and edit it until it passes. Constraints: keep the AP
positions, keep at least four 2.4 GHz radios, keep 5 GHz cell-edge coverage.

Deliverable — a design note (half a page) that answers:

| # | Question | Evidence |
|---|---|---|
| 1 | Why can six APs not all have a 2.4 GHz radio on a 20 m grid without co-channel interference? | Number of non-overlapping channels vs neighbours; checker output |
| 2 | Which 2.4 GHz radios did you disable (or put in monitor mode) and why those? | Positions of AP2/AP5 relative to the others |
| 3 | Why 20 MHz instead of 40 MHz on 5 GHz at this site? | Count the non-DFS 40 MHz channels (4) vs 6 APs |
| 4 | What would allowing DFS channels change, and what is the operational risk? | Extra channels vs radar-triggered channel changes |
| 5 | Name three **non-Wi-Fi** interference sources for 2.4 GHz and one for 5 GHz, and how you would find them. | Microwave ovens, Bluetooth, cordless video/baby monitors; radar (5 GHz DFS); spectrum analysis |

Compare your plan with [design/channel-plan-final.yaml](design/channel-plan-final.yaml) — other passing plans are also correct.

### Part 2 — Build the autonomous AP

**Task 3 — Prepare WLAN-HOST and read the regulatory domain**

```bash
sudo apt update
sudo apt install -y linux-modules-extra-$(uname -r) hostapd wpasupplicant iw tcpdump tshark isc-dhcp-client python3-yaml
sudo systemctl disable --now hostapd wpa_supplicant 2>/dev/null || true
sudo modprobe mac80211_hwsim radios=2 && iw dev && sudo modprobe -r mac80211_hwsim   # quick test, then unload
```

Load it again for the measurement, set two regulatory domains in turn and record the 5 GHz channels:

```bash
sudo modprobe mac80211_hwsim radios=2 ; iw dev | grep -E 'phy|Interface'
sudo iw reg set DE ; iw reg get | head -20
iw phy phy0 info | sed -n '/Frequencies:/,/^[[:space:]]*Supported/p' | grep -E 'MHz'
sudo iw reg set US ; iw phy phy0 info | grep -E '\[(52|100|144|165)\]'
sudo modprobe -r mac80211_hwsim
```

The phy number increases each time the module is reloaded (phy0 → phy2 → …); use the name `iw dev` shows.

Deliverable table: for DE and US, list channels 36, 52, 100, 144 and 165 with *allowed / disabled*, *radar detection* (DFS)
and *maximum dBm*. Explain why the same AP model needs a correct country code (`country_code=` in hostapd,
`ap country` on a Catalyst 9800).

**Task 4 — Switch side (SW1)**

Apply [SW1.cfg](configs/final/SW1.cfg). The key part is the AP uplink:

```text
interface GigabitEthernet0/0
 switchport trunk encapsulation dot1q
 switchport mode trunk
 switchport trunk native vlan 999
 switchport trunk allowed vlan 10,30,99
 switchport nonegotiate
 spanning-tree portfast trunk
```

**Task 5 — Virtual radios, VLAN bridges and the client namespace**

Copy `scripts/setup-hwsim-lab.sh` to WLAN-HOST and run it (set `UPLINK` to the NIC facing SW1, often `ens4` in a VM):

```bash
sudo UPLINK=eth0 ./setup-hwsim-lab.sh
bridge link show
ip -d link show eth0.10 | grep vlan
ping -c 3 10.0.99.1
```

The AP radio's interface (usually `wlan0`) stays in the root namespace; the client radio (usually `wlan1`) is moved into
namespace `sta`. If your names differ, adapt `interface=` in the hostapd file and the client commands below.

**Task 6 — Start the AP**

Install the hostapd file as `/etc/hostapd/lab13-02.conf`, replace the two passphrases with different values of your own, then:

```bash
sudo hostapd -B -P /run/hostapd-lab.pid -t -f /var/log/hostapd-lab13-02.log /etc/hostapd/lab13-02.conf
iw dev wlan0 info ; iw dev wlan0_1 info
sudo hostapd_cli -p /run/hostapd -i wlan0 status | grep -E 'state|channel|ssid|bssid'
bridge link show | grep -E 'wlan0|eth0'
```

Record both BSSIDs. One radio serves two SSIDs: they share the channel and airtime, so every extra SSID costs beacon airtime.
Change the transmit power and observe it: `sudo iw dev wlan0 set txpower fixed 500` (mBm, = 5 dBm), then `iw dev wlan0 info`.

**Task 7 — Connect the client to LAB-WPA3**

Install the client file as `/etc/wpa_supplicant/lab13-02-sta.conf` with the same passphrases, then:

```bash
sudo ip netns exec sta wpa_supplicant -B -i wlan1 -c /etc/wpa_supplicant/lab13-02-sta.conf -t -f /var/log/wpa-sta.log
sudo ip netns exec sta wpa_cli -p /run/wpa_supplicant-sta -i wlan1 status
sudo ip netns exec sta dhclient -v wlan1
sudo ip netns exec sta ping -c 3 10.0.10.1
```

Expected: `wpa_state=COMPLETED`, `key_mgmt=SAE`, `pairwise_cipher=CCMP`, an address from 10.0.10.0/24. On SW1
`show ip dhcp binding` shows the client's MAC.

**Task 8 — Capture and read the frames**

Start the capture **before** reconnecting the client so that the whole exchange is recorded:

```bash
sudo tcpdump -i hwsim0 -w /tmp/lab13-02.pcap &
sudo ip netns exec sta wpa_cli -p /run/wpa_supplicant-sta -i wlan1 reassociate
sleep 5 ; sudo pkill tcpdump
# Beacons: SSID, BSSID, AKM suite type, PMF required/capable bits
tshark -r /tmp/lab13-02.pcap -Y 'wlan.fc.type_subtype == 0x0008' -T fields \
  -e wlan.bssid -e wlan.ssid -e wlan.rsn.akms.type -e wlan.rsn.capabilities.mfpr -e wlan.rsn.capabilities.mfpc | sort -u
# SAE authentication (algorithm 3): sequence 1 = commit, 2 = confirm
tshark -r /tmp/lab13-02.pcap -Y 'wlan.fixed.auth.alg == 3' -T fields \
  -e frame.time_relative -e wlan.sa -e wlan.da -e wlan.fixed.auth_seq -e wlan.fixed.status_code
# 4-way handshake
tshark -r /tmp/lab13-02.pcap -Y eapol -T fields -e frame.time_relative -e wlan.sa -e wlan.da -e wlan_rsna_eapol.keydes.msgnr
```

Deliverable table (fill from your capture):

| Item | LAB-WPA3 | LAB-GUEST |
|---|---|---|
| AKM suite types in the beacon | 8 (SAE) | 2 (PSK) and 8 (SAE) |
| PMF required (MFPR) / capable (MFPC) | 1 / 1 | 0 / 1 |
| Authentication frames before association | 2 SAE commits + 2 SAE confirms | Open System (WPA2 client) or SAE (WPA3 client) |
| EAPOL-Key messages after association | 4 | 4 |
| Can the passphrase be attacked offline from this capture? | No — SAE is resistant to offline dictionary attacks | Yes, for WPA2-PSK clients (4-way handshake + dictionary) |

If a field is empty, your Wireshark/tshark version names it differently — find it with `tshark -G fields | grep -i rsn`.

**Task 9 — Guest SSID and VLAN 30**

```bash
sudo ip netns exec sta wpa_cli -p /run/wpa_supplicant-sta -i wlan1 select_network 1
sudo ip netns exec sta dhclient -r wlan1 ; sudo ip netns exec sta dhclient -v wlan1
sudo ip netns exec sta ping -c 2 10.0.30.1      # allowed by GUEST-NO-INTERNAL
sudo ip netns exec sta ping -c 2 10.0.99.1      # must fail: guest may not reach internal networks
```

The client now has a 10.0.30.x address and `key_mgmt=WPA-PSK` (this client profile forces WPA2 to prove the
transition mode works for legacy devices).

## 9. Verification

| Command | Device | What it proves |
|---|---|---|
| `python3 scripts/check_rf_design.py answers design/rf-answers.yaml` | any | 8/8 RF calculations correct |
| `python3 scripts/check_rf_design.py plan design/channel-plan-mine.yaml` | any | Your plan passes every channel, DFS, EIRP, coverage and CCI check |
| `iw reg get` / `iw phy phy0 info` | WLAN-HOST | Country code applied; DFS and power limits per channel |
| `show interfaces trunk` | SW1 | Gi0/0 trunking, native 999, VLANs 10,30,99 allowed and forwarding |
| `iw dev wlan0 info` | WLAN-HOST | Type AP, SSID LAB-WPA3, channel 6, tx power |
| `hostapd_cli -p /run/hostapd -i wlan0 all_sta` | WLAN-HOST | The client MAC is associated and authorized |
| `ip netns exec sta wpa_cli … status` | WLAN-HOST | `wpa_state=COMPLETED`, `key_mgmt=SAE` (or WPA-PSK on the guest SSID) |
| `show ip dhcp binding` | SW1 | Client lease in the pool that matches the SSID |
| `tshark … wlan.rsn.akms.type` | WLAN-HOST | AKM 8 for LAB-WPA3; 2 and 8 for LAB-GUEST |

## 10. Expected Output

Representative output (MAC addresses and timings will differ):

```text
$ python3 scripts/check_rf_design.py plan design/channel-plan-draft.yaml | grep FAIL
[FAIL] AP2 2.4 GHz uses a non-overlapping 20 MHz channel (channel 3, 20 MHz)
[FAIL] AP3 5 GHz EIRP 25.0 dBm (regulatory limit 23 dBm)
[FAIL] AP5 5 GHz avoids DFS channels (uses [100, 104])
[FAIL] AP6 5 GHz channel 165 is valid for 40 MHz
[FAIL] AP1/AP2 2.4 GHz overlap (ch 1/3, 20.0 m): heard at -66.1 dBm (must be below the CCI threshold -82 dBm)
[FAIL] AP1/AP4 5 GHz overlap (ch 36/40, 20.0 m): heard at -68.8 dBm (must be below the CCI threshold -82 dBm)
...
Result: FAIL (12 failed check(s))
```

```text
$ iw dev wlan0 info
Interface wlan0
        ifindex 7
        wdev 0x1
        addr 02:00:00:00:00:00
        ssid LAB-WPA3
        type AP
        wiphy 0
        channel 6 (2437 MHz), width: 20 MHz, center1: 2437 MHz
        txpower 20.00 dBm
```

```text
$ sudo ip netns exec sta wpa_cli -p /run/wpa_supplicant-sta -i wlan1 status
bssid=02:00:00:00:00:00
freq=2437
ssid=LAB-WPA3
id=0
mode=station
pairwise_cipher=CCMP
group_cipher=CCMP
key_mgmt=SAE
wpa_state=COMPLETED
ip_address=10.0.10.21
```

```text
$ tshark -r /tmp/lab13-02.pcap -Y 'wlan.fixed.auth.alg == 3' -T fields -e frame.time_relative -e wlan.sa -e wlan.da -e wlan.fixed.auth_seq -e wlan.fixed.status_code
0.204117    02:00:00:00:01:00    02:00:00:00:00:00    1    0
0.205902    02:00:00:00:00:00    02:00:00:00:01:00    1    0
0.206410    02:00:00:00:01:00    02:00:00:00:00:00    2    0
0.207333    02:00:00:00:00:00    02:00:00:00:01:00    2    0
```

```text
SW1# show interfaces trunk
Port        Mode             Encapsulation  Status        Native vlan
Gi0/0       on               802.1q         trunking      999

Port        Vlans allowed on trunk
Gi0/0       10,30,99

Port        Vlans allowed and active in management domain
Gi0/0       10,30,99

Port        Vlans in spanning tree forwarding state and not pruned
Gi0/0       10,30,99
```

## 11. Troubleshooting Scenarios

**Fault A — Guests associate but get no address**

- *Break it:* on SW1 `interface Gi0/0` → `switchport trunk allowed vlan 10,99`.
- *Symptoms:* on LAB-GUEST the client reaches `wpa_state=COMPLETED` but `dhclient` times out; LAB-WPA3 still works.
- *Diagnose:* `show interfaces trunk` (VLAN 30 missing), `tcpdump -i eth0 -e vlan 30` on WLAN-HOST shows DHCP Discovers leaving with tag 30 and no Offer returning.
- *Root cause:* the SSID-to-VLAN mapping is correct on the AP, but the trunk does not carry VLAN 30.
- *Fix:* `switchport trunk allowed vlan add 30`. Wireless "connected but no IP" is very often a wired problem.

**Fault B — Client refuses LAB-WPA3**

- *Break it:* in the client file set `ieee80211w=0` for LAB-WPA3, then `wpa_cli … reconfigure`.
- *Symptoms:* the client never completes; `wpa_cli status` stays in SCANNING or ASSOCIATING; the log shows the network is skipped because PMF is required by the AP or the AKM is not supported.
- *Diagnose:* `wpa_cli … scan_results` (flags `[WPA2-SAE-CCMP]`), the capture's beacon MFPR bit = 1, `grep -i pmf /var/log/wpa-sta.log`.
- *Root cause:* WPA3-Personal requires Protected Management Frames; a client profile without PMF cannot join.
- *Fix:* `ieee80211w=2` (or 1). For real legacy clients the answer is the transition SSID, not weakening WPA3.

**Fault C — Wrong passphrase**

- *Break it:* change `sae_password` in the client file only.
- *Symptoms:* repeated SAE commits, no association; the client log shows `CTRL-EVENT-SSID-TEMP-DISABLED … reason=WRONG_KEY`.
- *Diagnose:* the capture shows SAE commit frames but no successful confirm exchange; hostapd's log shows the SAE confirm failing for the client MAC.
- *Fix:* align the passphrase. Note that with SAE an attacker cannot verify passphrase guesses offline from this capture.

**Fault D — Co-channel overlap in the plan**

- *Break it:* in your passing plan set AP3's 2.4 GHz radio to channel 1.
- *Symptoms:* the checker reports CCI between AP1/AP3 and AP3/AP6.
- *Fix:* restore channel 6, or lower power on both radios and re-check coverage — every power change is a coverage trade-off.

## 12. Final Solution

Part 1: the worksheet passes 8/8 and the plan in [design/channel-plan-final.yaml](design/channel-plan-final.yaml) (2.4 GHz
radios on AP1/AP3/AP4/AP6 at channels 1/6/11/1 with 7 dBm EIRP, AP2/AP5 2.4 GHz radios disabled; 5 GHz at 20 MHz on six
distinct non-DFS channels with 17 dBm EIRP) passes all checks. Part 2: hostapd serves LAB-WPA3 (SAE, PMF required) on
br10/VLAN 10 and LAB-GUEST (PSK + SAE transition, PMF optional) on br30/VLAN 30 over an 802.1Q trunk to SW1, which provides
the gateways, DHCP and the guest ACL. Files: [SW1.cfg](configs/final/SW1.cfg) ·
[hostapd-lab13-02.conf](configs/final/hostapd-lab13-02.conf) · [wpa_supplicant-sta.conf](configs/final/wpa_supplicant-sta.conf).

## 13. Lessons Learned

- dB arithmetic: +3 dB doubles power, +10 dB is ×10; EIRP = Tx − cable loss + antenna gain; higher frequency means more path loss.
- 2.4 GHz has three non-overlapping channels; a dense AP grid needs fewer 2.4 GHz radios, not more power.
- On 5 GHz, wider channels mean fewer channels; without DFS only four 40 MHz channels remain.
- WPA3-Personal = SAE + mandatory PMF; transition mode keeps WPA2 clients working but leaves them attackable offline.
- An autonomous AP with one VLAN per SSID needs a trunk; a local-mode controller AP needs an access port.

> **ملاحظة:** الراديو الافتراضي `mac80211_hwsim` يشغّل بروتوكولات Wi-Fi الحقيقية (SAE و PMF و 4-way handshake) لكنه لا يحاكي خصائص الموجات، لذلك تُدرس خصائص RF بالحسابات ومخطط القنوات في الجزء الأول.

## 14. Cleanup and Reset

1. Stop the client and the AP: `sudo ip netns exec sta wpa_cli -p /run/wpa_supplicant-sta -i wlan1 terminate`, `sudo ip netns exec sta dhclient -r wlan1`, then `sudo pkill -F /run/hostapd-lab.pid`.
2. Remove the radios, namespace, VLAN subinterfaces and bridges: `sudo UPLINK=eth0 ./setup-hwsim-lab.sh teardown`.
3. Restore the regulatory domain you use normally (`sudo iw reg set 00` resets to world) and delete `/tmp/lab13-02.pcap`, `/var/log/hostapd-lab13-02.log`, `/var/log/wpa-sta.log`, `/etc/hostapd/lab13-02.conf` and `/etc/wpa_supplicant/lab13-02-sta.conf`.
4. SW1: undo Fault A (`switchport trunk allowed vlan 10,30,99`), or reset with `write erase`, `delete flash:vlan.dat`, `reload`.
5. GNS3: stop the nodes and delete the project, or rebuild with `python3 tools/gns3_lab.py build ccnp-enterprise/encor/13-enterprise-wireless/labs/encor-lab-13-02-rf-design-and-wpa3-personal-hwsim --replace`. CML: Stop → Wipe → Delete the lab.
