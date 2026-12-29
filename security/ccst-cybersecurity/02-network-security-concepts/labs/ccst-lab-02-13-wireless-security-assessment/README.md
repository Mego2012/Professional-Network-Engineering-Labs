# Lab 02-13 — SoHo Wireless Security Assessment of Your Own Access Point

| Item | Value |
|---|---|
| Lab ID | `ccst-lab-02-13-wireless-security-assessment` |
| Track / Module | Security — CCST Cybersecurity — [02 Basic Network Security Concepts](../../README.md) |
| Level | 3 Advanced — audit, harden and troubleshoot a small wireless network end to end |
| Difficulty | Advanced |
| Estimated time | 240 minutes (audit part alone: 90 minutes, no Wi-Fi hardware needed) |
| Platforms | Any workstation with Python for the audit; physical Linux access point (USB Wi-Fi adapter) + VirtualBox/physical Ubuntu gateway for the build |
| Requirements | Python 3.10+ (standard library only); Ubuntu 24.04 with an AP-mode USB adapter supporting three BSSIDs (`hostapd`); Ubuntu Server 24.04 as GW1 (`nftables`, `dnsmasq`); three Wi-Fi clients you own (one WPA3-capable, one phone, one WPA2-only legacy device); optional RAD1 from [Lab 02-08](../ccst-lab-02-08-wireless-8021x-guest-segmentation/README.md) — all software free |
| Exam mapping | CCST Cybersecurity 100-160 — 2.4 |
| Validation status | Static review. **Executed here:** `scripts/wifi_config_audit.py` against every file in `configs/` and `data/` (outputs in sections 8 and 10 are real), `nft -c -f configs/gw1-nftables.conf` (syntax check passed), `ruff check`. hostapd, the clients and the gateway were **not** run here: their log lines are representative and differ between driver and hostapd versions |

> **Scope, legal and ethics:** this is a **defensive configuration review of a network you own**. Everything happens
> by reading your own configuration files, your own router's settings and your own logs, and by connecting your own
> clients to your own access point. The lab contains no capture, cracking, spoofing, de-authentication or WPS attack
> steps, and none are needed to reach the objectives. Do not point any tool at a network you do not own or administer
> with written permission. Use a channel and transmit power allowed in your country (`country_code`).

## 1. Objective

- Run a **configuration audit** of a SoHo wireless network from three evidence sources — the AP configuration
  (`hostapd.conf`), the router settings export and a log excerpt — and rank the findings by severity.
- Explain, with reference to how Wi-Fi works, why a **hidden SSID** and **MAC address filtering** are not security
  controls, and what they are still useful for.
- Compare the **encryption standards and protocols**: WEP, WPA (TKIP), WPA2-Personal (CCMP), WPA3-Personal (SAE),
  WPA2/WPA3 transition mode, PMF (802.11w) and WPS — and choose a configuration per client group.
- Rebuild the AP as **WPA3-SAE with PMF required**, a **separate guest SSID/VLAN with client isolation**, a
  **documented WPA2 legacy SSID** for devices that cannot do WPA3, and **WPS disabled**, behind a gateway that enforces
  the zone policy.
- Re-audit to **zero HIGH/MEDIUM/LOW findings** and troubleshoot **five injected post-hardening faults**.

## 2. Scenario

The shop from [Lab 02-04](../ccst-lab-02-04-secure-soho-wireless/README.md) never finished hardening. The owner now
runs a Linux box with a USB adapter as access point (`AP1`) next to the provider's router (`HOMEROUTER-X`), and a
customer told them "your guest Wi-Fi gave me an address in your till's network". The owner asks you for a written
assessment of **their own** network and a fix. You receive:

| Evidence | File | What it represents |
|---|---|---|
| AP configuration as found | [configs/hostapd-weak.conf](configs/hostapd-weak.conf) | AP1's current hostapd file |
| Router settings export | [data/router-export-weak.json](data/router-export-weak.json) | Synthetic export of the fictional router (format invented for this lab) |
| Log excerpt | [data/ap-log-excerpt.log](data/ap-log-excerpt.log) | One morning of router/AP syslog |

## 3. Required Devices

| Device | Role | Hardware / image | Qty |
|---|---|---|---|
| ANALYST | Audit workstation | Any OS with Python 3.10+ | 1 |
| AP1 | Bridging access point, three SSIDs, 802.1Q trunk to GW1 | Ubuntu 24.04 on a PC/laptop/mini-PC + USB adapter with AP mode and ≥ 3 BSSIDs (`iw list` → *valid interface combinations*: `#{ AP } <= 3` or more) | 1 |
| GW1 | Gateway, DHCP/DNS, zone firewall, NAT | Ubuntu Server 24.04 (VirtualBox VM with a bridged adapter for the trunk, or a second PC) | 1 |
| CL1 | Staff laptop (WPA3-SAE capable) | Windows 11 or Ubuntu laptop | 1 |
| CL2 | Guest | Phone | 1 |
| CL3 | Legacy device (WPA2-Personal only, no PMF) | Old printer, smart plug, old tablet | 1 |
| RAD1 (optional) | RADIUS for the fault F5 enterprise SSID | VM from Lab 02-08 at 192.168.10.10 | 0–1 |

If your adapter offers only two BSSIDs, drop SHOP-IOT and connect the legacy device by cable, or run it as a second
phase. If AP1 and GW1 are the same machine, replace the trunk by local VLAN interfaces — the troubleshooting in F3 then
happens on one host.

## 4. Topology

```mermaid
flowchart LR
    CL1["CL1 staff laptop<br/>WPA3-SAE"] -. "SHOP-STAFF<br/>VLAN 10" .- AP1
    CL2["CL2 guest phone<br/>WPA3-SAE, isolated"] -. "SHOP-GUEST<br/>VLAN 30" .- AP1
    CL3["CL3 legacy device<br/>WPA2-CCMP, PMF optional"] -. "SHOP-IOT<br/>VLAN 40" .- AP1
    AP1["AP1 hostapd (bridge only)<br/>br-staff 192.168.10.5<br/>br-guest / br-iot (no IP)"] -- "eth0 - 802.1Q trunk 10,30,40 - eth1" --- GW1
    GW1["GW1 nftables + dnsmasq<br/>eth1.10 192.168.10.1<br/>eth1.30 192.168.30.1<br/>eth1.40 192.168.40.1"] -- "eth0 WAN (DHCP)" --- INET(("Home router /<br/>Internet"))
    GW1 -. "optional" .- RAD1["RAD1 FreeRADIUS<br/>192.168.10.10"]
```

```mermaid
flowchart TD
    A["1. Audit as-found<br/>(script + manual review)"] --> B["2. Explain non-controls<br/>(hidden SSID, MAC filter)"]
    B --> C["3. Design per client group<br/>(staff / guest / legacy)"]
    C --> D["4. Harden AP1 + GW1"]
    D --> E["5. Re-audit: 0 findings above INFO"]
    E --> F["6. Five injected faults"]
    F --> G["7. Written assessment + cleanup"]
```

## 5. IP Addressing Table

Same addressing family as Lab 02-04 (staff 192.168.10.0/24, guest 192.168.30.0/24), plus an IoT segment.

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| GW1 | eth0 | DHCP from your home router | WAN, NAT (masquerade) |
| GW1 | eth1.10 | 192.168.10.1/24 | Staff gateway, DHCP .100–.150 |
| GW1 | eth1.30 | 192.168.30.1/24 | Guest gateway, DHCP .100–.199 |
| GW1 | eth1.40 | 192.168.40.1/24 | IoT gateway, DHCP .100–.150 |
| AP1 | br-staff (eth0.10) | 192.168.10.5/24 | AP management (SSH from staff only) |
| AP1 | br-guest (eth0.30), br-iot (eth0.40) | — | Layer-2 bridges only, no address |
| RAD1 (optional) | eth0 | 192.168.10.10/24 | FreeRADIUS, syslog target in the hardened export |
| CL1 / CL2 / CL3 | Wi-Fi | DHCP | Staff / guest / IoT |

## 6. VLAN Table

| VLAN | Name | SSID | Subnet | Security | Isolation | Policy on GW1 |
|---|---|---|---|---|---|---|
| 10 | STAFF | SHOP-STAFF | 192.168.10.0/24 | WPA3-Personal (SAE only), PMF required, CCMP | No | Internet + IoT devices; SSH to GW1 |
| 30 | GUEST | SHOP-GUEST | 192.168.30.0/24 | WPA3-Personal (SAE only), PMF required, CCMP | `ap_isolate=1` | Internet only; DHCP/DNS to GW1 |
| 40 | IOT | SHOP-IOT | 192.168.40.0/24 | WPA2-Personal, CCMP only, PMF optional (documented exception) | `ap_isolate=1` | Internet only; reachable from staff |

## 7. Configuration Files

| File | Where | Purpose |
|---|---|---|
| [configs/hostapd-weak.conf](configs/hostapd-weak.conf) | Evidence | As-found AP1 configuration (do **not** deploy) |
| [data/router-export-weak.json](data/router-export-weak.json) | Evidence | As-found router settings (synthetic format) |
| [data/ap-log-excerpt.log](data/ap-log-excerpt.log) | Evidence | Synthetic log excerpt |
| [scripts/wifi_config_audit.py](scripts/wifi_config_audit.py) | ANALYST | Read-only audit of the three evidence types |
| [configs/hostapd-hardened.conf](configs/hostapd-hardened.conf) | AP1 `/etc/hostapd/hostapd.conf` | Three BSSes: SAE staff, SAE isolated guest, WPA2 legacy IoT |
| [configs/ap1-netplan.yaml](configs/ap1-netplan.yaml) | AP1 `/etc/netplan/60-ap1.yaml` | Trunk sub-interfaces and one bridge per SSID |
| [configs/gw1-netplan.yaml](configs/gw1-netplan.yaml) | GW1 `/etc/netplan/60-gw1.yaml` | WAN + VLAN sub-interfaces |
| [configs/gw1-dnsmasq.conf](configs/gw1-dnsmasq.conf) | GW1 `/etc/dnsmasq.d/gw1.conf` | DHCP per VLAN |
| [configs/gw1-nftables.conf](configs/gw1-nftables.conf) | GW1 `/etc/nftables.conf` | Zone policy and NAT |
| [data/router-export-hardened.json](data/router-export-hardened.json) | Reference | Target router settings (if you keep the provider router as WAN device) |

Every passphrase, PIN and password in the files is the placeholder `CHANGE_ME_LAB_ONLY`. Replace it on your own
devices with a long random value (a password manager can generate 20+ characters), a **different** value per SSID,
and never commit the real value anywhere.

## 8. Implementation Steps

### Task 1 — Run the audit on the as-found evidence

```bash
cd labs/ccst-lab-02-13-wireless-security-assessment/scripts
python3 wifi_config_audit.py --hostapd ../configs/hostapd-weak.conf \
    --router ../data/router-export-weak.json --log ../data/ap-log-excerpt.log
echo "exit code: $?"
```

Real output, first and last lines (49 findings in total, exit code 2 because HIGH findings exist):

```text
HIGH   GUEST-ON-STAFF-LAN       hostapd:hostapd-weak.conf          wlan0_1/HOMEROUTER-X-GUEST   guest BSS bridged into the staff bridge br-staff; use its own bridge/VLAN
HIGH   OPEN-NETWORK             hostapd:hostapd-weak.conf          wlan0_1/HOMEROUTER-X-GUEST   no encryption: traffic readable by anyone in range; use WPA3-SAE (or OWE for public guest)
HIGH   TKIP                     hostapd:hostapd-weak.conf          wlan0/HOMEROUTER-X-4F2A      TKIP cipher offered; allow CCMP only
HIGH   WPA1-ENABLED             hostapd:hostapd-weak.conf          wlan0/HOMEROUTER-X-4F2A      wpa=3 still offers WPA (version 1); use wpa=2
HIGH   WPS-ENABLED              hostapd:hostapd-weak.conf          wlan0/HOMEROUTER-X-4F2A      wps_state=2: disable WPS (wps_state=0)
HIGH   WPS-STATIC-PIN           hostapd:hostapd-weak.conf          wlan0/HOMEROUTER-X-4F2A      a static WPS AP PIN is configured (value not shown)
HIGH   GUEST-ON-STAFF-LAN       log:ap-log-excerpt.log             line 9                       guest device 'guest-phone' got 192.168.10.131 on br-staff
HIGH   TKIP-IN-USE              log:ap-log-excerpt.log             group=TKIP                   1 event(s)
HIGH   TKIP-IN-USE              log:ap-log-excerpt.log             pairwise=TKIP                1 event(s)
HIGH   UPNP-MAPPING             log:ap-log-excerpt.log             line 14                      UPnP opened TCP/3389 to 192.168.10.23
HIGH   WAN-ADMIN-LOGIN          log:ap-log-excerpt.log             line 12                      successful admin login as 'admin' from 203.0.113.77 on wan after 2 failures - treat as a possible compromise
HIGH   DEFAULT-ADMIN-PASSWORD   router:router-export-weak.json     admin                        factory-default admin password in use
HIGH   DMZ-HOST                 router:router-export-weak.json     services                     'DMZ host' 192.168.10.23 receives every unsolicited inbound connection
...
LOW    HIDDEN-SSID-AS-CONTROL   hostapd:hostapd-weak.conf          wlan0/HOMEROUTER-X-4F2A      hidden SSID is not a security control: clients reveal it in probe requests
LOW    MAC-FILTER-AS-CONTROL    hostapd:hostapd-weak.conf          wlan0/HOMEROUTER-X-4F2A      MAC filtering is inventory, not authentication: MAC addresses are visible and changeable
...
INFO   WAN-PING                 router:router-export-weak.json     services                     router answers ping on the WAN (low risk, optional)
----------------------------------------
Summary: HIGH=21  MEDIUM=11  LOW=17  INFO=1
exit code: 2
```

Copy the full output into a findings table: *ID, severity, evidence (file and line/object), risk in one sentence,
fix, owner*. The script compares settings against rules; it does not know the business. Add at least these manual
findings it cannot make:

| Manual finding | Why the script cannot see it |
|---|---|
| The successful WAN admin login (log line 12) was followed by `settings changed section=services` (line 13) and the UPnP mappings — the DMZ host or UPnP may have been switched on by whoever logged in | Needs correlation of events over time |
| The WEP SSID `OLD-PRINTER` and the RDP mapping point at devices on the staff LAN | Needs knowledge of which device is which |
| The same passphrase may be reused on several SSIDs or known by former staff | Values are never read or printed |
| One client negotiated `pairwise=CCMP group=TKIP` (line 19): a WPA/WPA2 mixed BSS forces the weaker group cipher on everybody | The script counts it but does not explain it |

### Task 2 — Explain the two non-controls (written answer, no testing)

Write one paragraph for each in your assessment, using these points:

| Setting | What it actually does | Why it is not a security control | What it is still good for |
|---|---|---|---|
| Hidden SSID (`ignore_broadcast_ssid=1`) | The AP leaves the network name out of its beacons | The name still travels in clear text in probe requests and association frames whenever a client joins; clients configured for a hidden network also **actively ask for it everywhere they go**, which leaks the name and makes them easier to track | Nothing security-related; it causes join problems with some clients. Use a neutral, non-identifying SSID instead |
| MAC filtering (`macaddr_acl=1`) | The AP accepts only listed hardware addresses | MAC addresses are sent unencrypted in every frame header and can be changed in software; modern phones also **randomise** them per network, so the list breaks legitimate clients | An inventory/allow-list aid on a network that already has strong authentication — never instead of it |

Real security on a SoHo network comes from **authentication and encryption** (WPA3-SAE / WPA2-CCMP with a strong
passphrase, or 802.1X as in Lab 02-08) and from **segmentation**.

### Task 3 — Design per client group

Before editing anything, test what each client supports and record it:

- Windows: `netsh wlan show drivers` → *Authentication and cipher supported in infrastructure mode* (look for
  `WPA3-Personal`).
- Linux: `iw list | grep -A12 "Supported Ciphers"` and `wpa_cli -i wlan0 get_capability key_mgmt` (look for `SAE`).
- Phones: the settings page of a known network shows the security type.

| Client group | Supports | Decision |
|---|---|---|
| Staff laptops and phones | WPA3-SAE + PMF | SHOP-STAFF: SAE only, `ieee80211w=2` — no transition mode needed |
| Guests | Mostly WPA3 (recent phones); older guests may need WPA2 | SHOP-GUEST: SAE, isolated. Alternative if many old guest devices: transition mode on the **guest** SSID only |
| Legacy device(s) | WPA2-PSK, no PMF | SHOP-IOT: WPA2, CCMP only, `ieee80211w=1`, isolated, Internet only. Write it down as an accepted exception with an owner and a replacement date |
| `OLD-PRINTER` (WEP only) | WEP | Cannot be secured: replace, or connect by cable to the IoT VLAN |

**Transition mode** (`wpa_key_mgmt=SAE WPA-PSK`, `ieee80211w=1`) lets WPA2 and WPA3 clients share one SSID, but the
SSID is then only as strong as WPA2-PSK and any client that connects via WPA2 loses SAE's protection against offline
passphrase guessing. Use it only where an SSID really must serve both, and plan its removal.

### Task 4 — Build GW1

```bash
sudo apt install -y nftables dnsmasq
sudo cp gw1-netplan.yaml /etc/netplan/60-gw1.yaml && sudo chmod 600 /etc/netplan/60-gw1.yaml && sudo netplan apply
sudo cp gw1-dnsmasq.conf /etc/dnsmasq.d/gw1.conf && sudo systemctl restart dnsmasq
sudo cp gw1-nftables.conf /etc/nftables.conf && sudo nft -c -f /etc/nftables.conf && sudo nft -f /etc/nftables.conf
sudo systemctl enable nftables
echo 'net.ipv4.ip_forward=1' | sudo tee /etc/sysctl.d/90-forward.conf && sudo sysctl --system
```

Adjust interface names (`ip -br link`). In VirtualBox, the trunk adapter must be *Bridged* to the NIC cabled to AP1
and use *Promiscuous mode: Allow All* so tagged frames pass.

### Task 5 — Build AP1

```bash
iw list | grep -A8 "valid interface combinations"     # need room for 3 AP interfaces
iw reg get                                             # regulatory domain in force
sudo apt install -y hostapd
sudo cp ap1-netplan.yaml /etc/netplan/60-ap1.yaml && sudo chmod 600 /etc/netplan/60-ap1.yaml && sudo netplan apply
sudo cp hostapd-hardened.conf /etc/hostapd/hostapd.conf && sudo chmod 600 /etc/hostapd/hostapd.conf
sudoedit /etc/hostapd/hostapd.conf       # country_code, channel, three different passphrases
sudo hostapd -dd /etc/hostapd/hostapd.conf             # first run in the foreground
```

When it works, stop it and run it as a service: `sudo systemctl unmask hostapd && sudo systemctl enable --now hostapd`.

### Task 6 — Join the clients and prove the design

1. CL1 → SHOP-STAFF: address 192.168.10.x; security shown as WPA3-Personal.
2. CL2 → SHOP-GUEST: 192.168.30.x; Internet works; `ping 192.168.10.5` and `ping 192.168.10.1` fail (GW1 drops
   guest → staff, `GW1-FWD-DROP` / `GW1-IN-DROP` in `journalctl -k`); a second guest device cannot reach CL2.
3. CL3 → SHOP-IOT: 192.168.40.x; Internet works; CL1 can reach CL3 (e.g. print), CL3 cannot open connections to
   192.168.10.0/24.

### Task 7 — Re-audit

```bash
python3 wifi_config_audit.py --hostapd ../configs/hostapd-hardened.conf --router ../data/router-export-hardened.json
```

Then run it on **your** edited `/etc/hostapd/hostapd.conf` (copy it to the workstation; the script never prints the
passphrases). Only INFO lines may remain, and each must appear in your exception list.

## 9. Verification

| Check | Command | Expected |
|---|---|---|
| Audit result | `wifi_config_audit.py ...` | `HIGH=0 MEDIUM=0 LOW=0`, exit code 0 |
| BSSes up | `iw dev` / `hostapd_cli -i wlan0 status` | Three AP interfaces, SSIDs SHOP-STAFF/GUEST/IOT, `state=ENABLED` |
| Negotiated security | `netsh wlan show interfaces` (CL1) / `wpa_cli -i wlan0 status` | CL1: `WPA3-Personal`/`key_mgmt=SAE`, cipher CCMP; CL3: `WPA2-PSK`, CCMP |
| PMF | `hostapd_cli -i wlan0 all_sta` | Staff stations show the MFP flag (`[MFP]` in `flags=`) |
| WPS off | `hostapd_cli -i wlan0 get_config` | No WPS state, `wps_state=disabled` or absent |
| Tagging | `sudo tcpdump -eni eth0 vlan` on AP1 | Frames tagged 10, 30 or 40 according to SSID |
| Segmentation | ping/curl from CL2 and CL3 | Guest → 0 internal addresses; IoT → no new connections to staff |
| Router | Web UI / export of the provider router | Matches `router-export-hardened.json` (or the router is in modem/bridge mode) |

### Success criteria (measurable)

| # | Criterion | Target |
|---|---|---|
| 1 | Findings table for the as-found evidence | All 21 HIGH and 11 MEDIUM script findings + ≥ 4 manual findings, each with risk and fix |
| 2 | Hidden SSID and MAC filter explanation | Both paragraphs state what the setting does, why it is not a control, and what replaces it |
| 3 | Re-audit of the hardened files and of your own AP config | 0 HIGH, 0 MEDIUM, 0 LOW; every INFO in the exception list |
| 4 | Client security | CL1 on SAE + PMF; CL3 on WPA2-CCMP (never TKIP); no client on WEP or open |
| 5 | Segmentation tests | 6/6 pass: guest → staff blocked, guest → guest blocked, guest → Internet ok, IoT → staff blocked, staff → IoT ok, IoT → Internet ok |
| 6 | Faults | 5/5 faults in section 11 diagnosed with the evidence named in the answer key |
| 7 | Written assessment | ≤ 2 pages: summary, findings table, exceptions with owner and review date, residual risk |

## 10. Expected Output

Re-audit of the hardened target files (real output from this repository):

```text
INFO   WPA2-PMF-OPTIONAL        hostapd:hostapd-hardened.conf      wlan0_2/SHOP-IOT             WPA2-Personal with optional PMF: acceptable only as a documented legacy exception
INFO   WPA2-PMF-OPTIONAL        router:router-export-hardened.json iot-legacy/SHOP-IOT          WPA2 with optional PMF: documented legacy exception?
----------------------------------------
Summary: HIGH=0  MEDIUM=0  LOW=0  INFO=2
```

hostapd start-up (representative — exact wording depends on the hostapd version and driver):

```text
wlan0: interface state UNINITIALIZED->COUNTRY_UPDATE
wlan0: interface state COUNTRY_UPDATE->ENABLED
wlan0: AP-ENABLED
wlan0_1: AP-ENABLED
wlan0_2: AP-ENABLED
wlan0: STA 02:00:00:00:10:21 IEEE 802.11: authenticated
wlan0: STA 02:00:00:00:10:21 IEEE 802.11: associated (aid 1)
wlan0: AP-STA-CONNECTED 02:00:00:00:10:21
```

Windows client (representative):

```text
    SSID                   : SHOP-STAFF
    Authentication         : WPA3-Personal
    Cipher                 : CCMP
```

## 11. Troubleshooting Scenarios

Inject one fault at a time on the working build, observe, diagnose from evidence, then restore.

| # | Injected fault | Symptom |
|---|---|---|
| F1 | Connect the WPA2-only legacy device to **SHOP-STAFF** instead of SHOP-IOT (someone typed the staff passphrase into it) | The device sees SHOP-STAFF but never connects, or reports "can't connect to this network"; staff devices are fine |
| F2 | On CL1, keep the **old** passphrase in the saved SHOP-STAFF profile after you changed `sae_password` on AP1 | CL1 loops at "Connecting…" then asks for the password; other staff devices with the new passphrase join |
| F3 | On GW1, delete the `eth1.30` block from the netplan file and `sudo netplan apply` (the guest VLAN is no longer configured on the uplink) | CL2 associates to SHOP-GUEST but gets no address (Android "Obtaining IP address…", Windows 169.254.x.x) |
| F4 | On AP1 set `country_code=US` and `channel=13` | hostapd does not start; no SSIDs are visible |
| F5 (optional) | Add the enterprise BSS below, but point it at `auth_server_addr=192.168.10.100` (wrong address) | 802.1X clients loop in authentication; hostapd logs RADIUS timeouts |

Optional BSS for F5 (append to `hostapd-hardened.conf`; RAD1 configured as in Lab 02-08 with AP1 192.168.10.5 as a
client and the same shared secret):

```text
bss=wlan0_3
ssid=SHOP-ENTERPRISE
bridge=br-staff
wpa=2
wpa_key_mgmt=WPA-EAP WPA-EAP-SHA256
rsn_pairwise=CCMP
ieee80211w=2
ieee8021x=1
own_ip_addr=192.168.10.5
auth_server_addr=192.168.10.100
auth_server_port=1812
auth_server_shared_secret=CHANGE_ME_LAB_ONLY
wps_state=0
```

<details><summary>Answer key</summary>

**F1 — legacy client and PMF required.** SHOP-STAFF advertises SAE only and `ieee80211w=2`. A WPA2-only device finds
no AKM it supports (and could not satisfy *PMF required* anyway), so it fails before the four-way handshake; with
`hostapd -dd` you see an association attempt rejected because the RSN element does not match (for example an
*invalid AKMP* / *robust management frame policy* rejection — wording varies). The client's own message is often just
"can't connect". **Fix:** connect the device to SHOP-IOT, which exists for exactly this case. Do **not** weaken
SHOP-STAFF to transition mode or `ieee80211w=1` for one device — that lowers every staff client to WPA2's level.

**F2 — SAE password mismatch.** In SAE both sides prove knowledge of the password in the commit/confirm exchange
before association. With a wrong password the confirm values differ, hostapd logs repeated SAE authentication
failures for that station (debug output shows the SAE confirm failing), and the client asks for the password again.
Because SAE detects a wrong password live, each attempt costs one exchange with the AP; there is nothing an observer
can test offline. **Fix:** forget the profile on CL1 and re-enter the current passphrase. Process lesson: when you
change a shared passphrase, plan the update of every device (password manager entry, QR code for the SSID).

**F3 — guest VLAN not on the uplink.** Evidence chain: `hostapd_cli -i wlan0_1 all_sta` shows CL2 associated →
Layer 2 to the AP is fine. On AP1, `sudo tcpdump -eni eth0 vlan 30` shows DHCPDISCOVER leaving **tagged 30** → AP1
is correct. On GW1, `ip -d link show` has no `eth1.30` and `journalctl -u dnsmasq` shows no DISCOVER for the guest
range → GW1 drops the tag. **Fix:** restore `eth1.30` in the netplan file, `sudo netplan apply`,
`sudo systemctl restart dnsmasq`. The opposite mistake — guest bridged untagged into the staff VLAN — is worse because
it *works*: guests receive 192.168.10.x, exactly what the as-found log line 9 shows. Always test that a guest gets an
address from the **guest** range.

**F4 — regulatory domain and channel.** 2.4 GHz channel 13 is not permitted for AP use in the US domain, so hostapd
refuses to start (messages such as *Channel 13 (primary) not allowed for AP mode* / *Could not select hw_mode and
channel*). `iw reg get` shows the active domain and its frequency ranges. The audit script flags it as
`CHANNEL-NOT-ALLOWED` before you even start hostapd (verified here on a modified copy of the hardened file). **Fix:**
set `country_code` to the country where the AP physically operates and pick a channel allowed there (1, 6 or 11 are
non-overlapping almost everywhere). Never set a foreign country code to unlock channels or power — it is illegal and
interferes with other users.

**F5 — RADIUS server unreachable.** hostapd logs *RADIUS No response from Authentication server 192.168.10.100:1812*
and retransmits; RAD1's `freeradius -X` shows nothing because no request arrives. Check in order: address and port in
hostapd, `ping`/`ip route get 192.168.10.10` from AP1, the firewall on RAD1 (`sudo ss -lunp | grep 1812`, `ufw
status`), and that RAD1 lists 192.168.10.5 in `clients.conf` with the **same** shared secret (a wrong secret looks
different: RAD1 receives the request but logs a shared-secret problem, and hostapd ignores the reply). **Fix:**
`auth_server_addr=192.168.10.10`. Remove the BSS afterwards if you do not need it.

</details>

## 12. Final Solution

AP1 is a bridge-only access point with three SSIDs on an 802.1Q trunk: SHOP-STAFF (WPA3-SAE, PMF required) in VLAN
10, SHOP-GUEST (WPA3-SAE, PMF required, client isolation) in VLAN 30 and SHOP-IOT (WPA2-CCMP, PMF optional,
isolated, documented exception) in VLAN 40. WPS, WPA1, TKIP, WEP, open networks, the hidden SSID and the MAC filter
are gone; the SSIDs are neutral names; `country_code` matches the real location. GW1 hands out addresses per VLAN and
enforces staff → Internet/IoT, guest → Internet only, IoT → Internet only. The provider router has a unique admin
password, no WAN management, no UPnP, no DMZ host, current firmware with auto-update, NTP and remote syslog — or it is
put into modem/bridge mode. The audit returns only the documented INFO exception.

## 13. Lessons Learned

- Audit from **evidence** (config, settings export, logs) and correlate it: the WAN login followed by a settings
  change matters more than any single setting.
- Hidden SSIDs and MAC filters change *visibility*, not *access*; authentication, encryption and segmentation do the
  real work.
- Choose security per client group instead of lowering everybody to the weakest client: SAE + PMF where possible, a
  separate, isolated legacy SSID where not, replacement for WEP-only devices.
- A guest network is only isolated if the guest VLAN really ends on a firewall — test that a guest gets a guest
  address and cannot reach internal ones.
- Regulatory settings are part of a correct configuration, not decoration.

## 14. Cleanup and Reset

1. AP1: `sudo systemctl disable --now hostapd`, remove `/etc/hostapd/hostapd.conf` and `/etc/netplan/60-ap1.yaml`,
   `sudo netplan apply`.
2. GW1: `sudo nft flush ruleset`, restore the original `/etc/nftables.conf`, remove `/etc/dnsmasq.d/gw1.conf` and
   `/etc/netplan/60-gw1.yaml`, delete `/etc/sysctl.d/90-forward.conf`, `sudo netplan apply`; or revert the VM
   snapshot.
3. RAD1 (if used): remove the AP1 client entry from `clients.conf`.
4. Clients: forget SHOP-STAFF, SHOP-GUEST, SHOP-IOT and SHOP-ENTERPRISE.
5. Delete copies of real configuration files and your audit output from the workstation if they contain real
   passphrases or addresses; keep only the written assessment.
