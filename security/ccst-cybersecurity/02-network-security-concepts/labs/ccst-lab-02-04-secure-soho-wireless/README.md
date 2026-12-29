# Lab 02-04 — Secure SoHo Wireless Set-up

| Item | Value |
|---|---|
| Lab ID | `ccst-lab-02-04-secure-soho-wireless` |
| Track / Module | Security — CCST Cybersecurity — [02 Basic Network Security Concepts](../../README.md) |
| Level | 1 Fundamentals — harden a small-office/home-office wireless router step by step |
| Difficulty | Beginner |
| Estimated time | 120 minutes |
| Platforms | Physical SoHo router you own, or Cisco Packet Tracer (WRT300N / HomeRouter-PT); optional Linux hostapd AP |
| Requirements | A Wi-Fi router/AP you own **or** Packet Tracer 8.x (free with a Cisco Networking Academy account); two client devices (laptop + phone, or PT laptops); optional USB Wi-Fi adapter with AP mode for hostapd |
| Exam mapping | CCST Cybersecurity 100-160 — 2.4 |
| Validation status | Static review — menu names differ between router vendors and firmware versions; client output representative |

> **Legal and ethics:** configure and test **only a router you own** (or a Packet Tracer device). Connecting to,
> or testing, a neighbour's or employer's Wi-Fi without permission is illegal. The MAC-spoofing test uses your own
> two devices on your own test SSID.

## 1. Objective

- Audit a SoHo wireless router against a 16-point checklist (admin, firmware, SSID, encryption, WPS, guest network,
  placement) and record before/after evidence.
- Configure **WPA3-Personal (SAE)** — or **WPA2-Personal with AES/CCMP** where WPA3 is not available — with a long
  passphrase and **Protected Management Frames**; disable **WEP**, **TKIP** and **WPS**.
- Choose a sensible **SSID**, and show that **hiding the SSID** does not hide the network.
- Configure **MAC address filtering** and show, with your own devices, why it is not a security control.
- Create an isolated **guest network** and verify that a guest cannot reach the main LAN.
- Verify from the client which security standard and cipher were actually negotiated.

## 2. Scenario

A family-run shop uses the router the Internet provider installed five years ago: default admin password, an SSID
with the router's model name, WPA/WPA2 mixed mode with TKIP, WPS enabled, and customers on the same network as the
till. The owner read that "hiding the network and allowing only known MAC addresses" makes it safe. You harden the
router properly and explain, with evidence, which of the owner's ideas help and which do not.

## 3. Required Devices

| Device | Role | Option A (physical) | Option B (Packet Tracer) | Qty |
|---|---|---|---|---|
| WR1 | Wireless router | Any SoHo router/AP you own (factory reset recommended) | `WRT300N` or `HomeRouter-PT` | 1 |
| CL1 | Main client (Windows or Linux laptop) | Laptop with Wi-Fi | `Laptop-PT` with `WPC300N` module | 1 |
| CL2 | Second client / "guest" | Phone or second laptop | `Laptop-PT` / `SMARTPHONE-PT` | 1 |
| PC-LAN | Wired LAN host (the "till") | Any PC on a LAN port | `PC-PT` on an Ethernet port | 1 |
| AP-LNX (optional) | Linux access point | Ubuntu/Kali laptop + USB adapter with AP mode, `hostapd` | — | 1 |

Packet Tracer's wireless security options depend on the device and version: if no WPA3 option is offered, use
WPA2-Personal with AES and note it in your checklist.

## 4. Topology

```mermaid
flowchart LR
    ISP(("ISP / Internet<br/>(PT: Cloud-PT or leave unconnected)")) --- WR1["WR1 SoHo router<br/>LAN 192.168.10.1/24<br/>Guest 192.168.30.1/24"]
    WR1 -- "LAN port 1" --- PCLAN["PC-LAN (till)<br/>192.168.10.20"]
    WR1 -. "SSID SHOP-STAFF<br/>WPA3-SAE / WPA2-AES" .- CL1["CL1 laptop<br/>DHCP 192.168.10.x"]
    WR1 -. "SSID SHOP-GUEST<br/>isolated, Internet only" .- CL2["CL2 phone<br/>DHCP 192.168.30.x"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| WR1 | LAN / staff SSID | 192.168.10.1/24 | Router, DHCP 192.168.10.100–150 |
| WR1 | Guest SSID | 192.168.30.1/24 (vendor-dependent) | Guest DHCP, isolated |
| PC-LAN | Ethernet | 192.168.10.20/24 | Wired "till" |
| CL1 | Wi-Fi | DHCP (staff) | Main client |
| CL2 | Wi-Fi | DHCP (guest) | Guest client |

Many consumer routers choose the guest subnet automatically; record what yours uses. Single-topic labs may use
`192.168.x.0/24` (addressing standard).

## 6. VLAN Table

| Network | SSID | Subnet | Isolation |
|---|---|---|---|
| Staff | `SHOP-STAFF` | 192.168.10.0/24 | Normal LAN |
| Guest | `SHOP-GUEST` | 192.168.30.0/24 | Client isolation + no access to the staff LAN (the router implements it internally, often as a separate VLAN/bridge) |

## 7. Configuration Files

| File | Purpose |
|---|---|
| [configs/soho-hardening-checklist.csv](configs/soho-hardening-checklist.csv) | 16 checks with insecure example, target, before/after and evidence columns |
| [configs/hostapd-soho-wpa3.conf](configs/hostapd-soho-wpa3.conf) | Optional Linux AP: WPA3-SAE + WPA2 transition, PMF, WPS off |
| [scripts/Get-LabWifiStatus.ps1](scripts/Get-LabWifiStatus.ps1) | Windows client: negotiated authentication/cipher, nearby networks, profiles that probe for hidden SSIDs |
| [scripts/wifi-client-check.sh](scripts/wifi-client-check.sh) | Linux client: `iw`, `nmcli`, `wpa_cli` view of the connection |

## 8. Implementation Steps

### Task 1 — Baseline audit (do not change anything yet)

Log in to WR1's admin page (`http://192.168.10.1` or the address on the label). Fill the **before** column of the
checklist for all 16 rows. On CL1 run `Get-LabWifiStatus.ps1` (Windows) or `wifi-client-check.sh` (Linux) and save
the output: it shows what the client negotiates today (for example `Authentication: WPA2-Personal`, `Cipher: TKIP`
in mixed mode).

### Task 2 — Secure administration and firmware

1. Change the admin password to a unique long passphrase (store it in a password manager).
2. Disable **remote/WAN management**; enable HTTPS for the admin page if offered.
3. Check the firmware version against the vendor's support page; update; enable automatic updates if offered. A router
   without updates any more should be replaced — note it as a risk.
4. Disable **UPnP** unless a documented application needs it.

### Task 3 — SSID and encryption

1. Rename the SSID to `SHOP-STAFF` (no model name, no shop address).
2. Security mode: **WPA3-Personal**; if some staff devices cannot join, **WPA2/WPA3 transition** (mixed) mode; if
   neither exists, **WPA2-Personal with AES only** (never "TKIP" or "TKIP+AES").
3. Passphrase: at least 15 characters (several random words work well). Record only its **length** in the checklist.
4. PMF / 802.11w: required (WPA3) or capable (transition).
5. **WPS: off** (both PIN and push-button where the router allows).
6. Reconnect CL1 and run the client script again: expect `WPA3-Personal` (or `WPA2-Personal`) and cipher `CCMP`.

Packet Tracer: *Wireless → Basic Wireless Settings* (Network Name), *Wireless → Wireless Security* (Security Mode
WPA2 Personal, Encryption AES, Passphrase), then on the laptop *Config → Wireless0* enter the same SSID, mode and
passphrase.

### Task 4 — Hidden SSID: does it hide anything?

1. Disable **SSID broadcast**. On CL2 the network disappears from the list.
2. On CL1 (already connected) run the client script: the profile still connects, and on Windows it is listed under
   "profiles that connect even when the SSID is hidden" — such clients **call out the SSID name** in probe requests
   wherever they are. With a Linux monitor-mode capture of your own network (`sudo airodump-ng wlan1mon`) the hidden
   network's name appears as soon as a client associates.
3. Re-enable broadcast and record the result in row W06.

### Task 5 — MAC filtering: test it with your own devices

1. Create a temporary **open** test SSID `MAC-TEST` (or use the guest SSID with no password for five minutes) and set
   MAC filtering to "allow only" CL1's Wi-Fi MAC.
2. CL2 cannot join. Now set CL2's MAC to CL1's (Linux: `sudo ip link set wlan0 down; sudo ip link set wlan0 address
   <CL1-MAC>; sudo ip link set wlan0 up`; Windows: adapter *Advanced → Network Address*). Disconnect CL1 and connect
   CL2: it joins. Any person nearby can read allowed MACs from the air in the same way.
3. Delete `MAC-TEST`, restore CL2's MAC, and record the result in row W12.

### Task 6 — Guest network

Enable the guest network `SHOP-GUEST` with WPA3/WPA2 and its own passphrase (or OWE/"Enhanced Open" if offered), with
**client isolation** and **no access to the local network**. Connect CL2 and test: Internet works (if WR1 has an
uplink), `ping 192.168.10.20` (the till) fails, `ping 192.168.10.1` (admin page) fails or the admin page refuses
guests. Move any IoT device (smart TV, camera) to the guest SSID.

### Task 7 — Optional: the same with hostapd

On a Linux laptop with an AP-capable USB adapter: `sudo apt install -y hostapd`, copy
[configs/hostapd-soho-wpa3.conf](configs/hostapd-soho-wpa3.conf) to `/etc/hostapd/hostapd.conf`, set the passphrase,
set `country_code` to your country, `sudo hostapd -dd /etc/hostapd/hostapd.conf`. The debug output shows each
client's key management (`SAE` or `WPA-PSK`) when it associates.

## 9. Verification

| Check | How | Expected |
|---|---|---|
| Admin password changed | Try the old/default password | Rejected |
| Remote management off | Admin page from the WAN side (or PT outside PC) | Not reachable |
| Encryption | `Get-LabWifiStatus.ps1` / `wifi-client-check.sh` | `WPA3-Personal` (or `WPA2-Personal`), cipher `CCMP`, no TKIP |
| PMF | `wpa_cli status` (`pmf=`), router status page | Enabled/required |
| WPS | Router WPS page | Off |
| Guest isolation | `ping 192.168.10.20` from CL2 on guest | 100 % loss |
| Checklist | `soho-hardening-checklist.csv` | All 16 `after` values filled with evidence |

### Success criteria (measurable)

- [ ] 16/16 checklist rows have before, after and evidence; at least 12 meet the secure target (explain any that
      cannot, e.g. no WPA3 support).
- [ ] The client reports CCMP (AES) and WPA2 or WPA3 — no WEP, no TKIP.
- [ ] Guest client reaches 0 of the staff LAN hosts.
- [ ] You can explain, with your test results, why SSID hiding and MAC filtering are not security controls.

## 10. Expected Output

Representative Windows output after task 3:

```text
PS> .\Get-LabWifiStatus.ps1
== Current connection (netsh wlan show interfaces)
Name                   : Wi-Fi
State                  : connected
SSID                   : SHOP-STAFF
Radio type             : 802.11ax
Authentication         : WPA3-Personal
Cipher                 : CCMP
Channel                : 36
Signal                 : 92%
```

Representative Linux output:

```text
$ ./wifi-client-check.sh wlan0
== Supplicant view (key management and cipher)
ssid=SHOP-STAFF
pairwise_cipher=CCMP
group_cipher=CCMP
key_mgmt=SAE
pmf=2
wpa_state=COMPLETED
```

## 11. Troubleshooting Scenarios

**Fault 1 — an older laptop or printer cannot join after switching to WPA3-only.** Cause: the client does not support
SAE/PMF. Fix: update the driver/firmware; use WPA2/WPA3 transition mode temporarily; replace devices that never get
WPA3. Record the exception.

**Fault 2 — after disabling TKIP an old device shows "cannot connect".** Cause: it supports only WPA-TKIP. Fix:
replace it or put it on a separate, isolated SSID until replaced — never re-enable TKIP for everyone.

**Fault 3 — guests can still reach the till.** Cause: "allow guests to see each other and access my local network"
left enabled, or the guest network is just a second SSID on the same bridge. Fix: enable isolation; if the router
cannot isolate, use a router that can (VLAN-capable), or a separate AP on its own subnet.

**Fault 4 — Packet Tracer laptop shows "Wireless0 down" after changing security.** Cause: the laptop profile still has
the old mode/passphrase. Fix: *Config → Wireless0*: same SSID, WPA2-PSK, AES, new passphrase.

## 12. Final Solution

WR1 has a unique admin passphrase, no remote management, current firmware and UPnP off. `SHOP-STAFF` broadcasts a
neutral name with WPA3-Personal (or WPA2-AES) and PMF, WPS is disabled, and MAC filtering is not relied upon.
`SHOP-GUEST` is isolated from the staff LAN and from other guests, and IoT devices use it. The checklist documents
each setting with evidence.

## 13. Lessons Learned

- Encryption strength (WPA3/WPA2-AES with a long passphrase) and admin hygiene are what secure SoHo Wi-Fi.
- SSID hiding and MAC filtering add inconvenience, not security: both are visible in the air.
- WPS PINs and TKIP are legacy features that weaken an otherwise strong configuration.
- Guests and IoT devices belong on an isolated network — segmentation applies at home too.
- Always verify from the client what was actually negotiated; menus can be misleading.

## 14. Cleanup and Reset

1. Physical router: keep the hardened configuration (recommended) and export a configuration backup; or factory-reset
   if it was a lab-only device. Delete the `MAC-TEST` SSID and MAC filter entries.
2. Restore the original MAC on CL2; remove saved lab Wi-Fi profiles (`netsh wlan delete profile name=...`,
   `nmcli con delete ...`).
3. Packet Tracer: close without saving, or save as your reference solution.
4. Optional AP: stop hostapd and remove `/etc/hostapd/hostapd.conf`.
