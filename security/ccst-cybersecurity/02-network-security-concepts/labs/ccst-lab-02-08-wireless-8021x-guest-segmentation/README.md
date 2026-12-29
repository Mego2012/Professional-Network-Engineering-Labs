# Lab 02-08 — Enterprise Wi-Fi: 802.1X, RADIUS-Assigned VLANs and an Isolated Guest Network

| Item | Value |
|---|---|
| Lab ID | `ccst-lab-02-08-wireless-8021x-guest-segmentation` |
| Track / Module | Security — CCST Cybersecurity — [02 Basic Network Security Concepts](../../README.md) |
| Level | 2 Intermediate — from one shared passphrase to per-user Wi-Fi authentication and segmentation |
| Difficulty | Intermediate |
| Estimated time | 240 minutes |
| Platforms | Physical (Linux access point with a USB Wi-Fi adapter) + VirtualBox/Hyper-V VM for RAD1; Packet Tracer for a reduced WPA2-Enterprise variant |
| Requirements | Ubuntu 24.04 host with an AP-mode USB Wi-Fi adapter (`hostapd`, `dnsmasq`, `nftables`), Ubuntu Server 24.04 VM (`freeradius`), two or three Wi-Fi clients you own — all software free |
| Exam mapping | CCST Cybersecurity 100-160 — 2.4 |
| Validation status | Static review. **Executed here:** `nft -c -f configs/nftables-ap1.conf` (syntax check passed). hostapd, FreeRADIUS and client behaviour not executed; dynamic VLAN support depends on how your hostapd package was built |

> **Legal and ethics:** run the access point on a channel and power level allowed in your country (`country_code`)
> and only in your own premises. The rogue-AP test in section 11 uses your own second device and SSID; never
> imitate a real organisation's network.

## 1. Objective

- Replace a shared Wi-Fi passphrase with **WPA2/WPA3-Enterprise (802.1X)**: each user authenticates with their own
  credentials through a **RADIUS** server, and access can be revoked per user.
- Understand the roles **supplicant / authenticator / authentication server** and follow an **EAP-PEAP** exchange in
  the FreeRADIUS debug output.
- Place users into different **VLANs** from RADIUS (`Tunnel-Private-Group-Id`) and enforce a policy between them.
- Build a **guest SSID** with **WPA3-SAE**, **PMF required** and **client isolation**, routed to the Internet only.
- Configure clients to **validate the RADIUS server certificate** and explain the evil-twin risk if they do not.
- Troubleshoot four injected faults.

## 2. Scenario

The shop from Lab 02-04 has grown into a 30-person office. Everybody shares one WPA2 passphrase, which three former
employees still know; contractors are on the same network as finance; and visitors ask for the password daily. You
build a pilot: staff and contractors log in with personal accounts and land in different VLANs, leavers are disabled
in one place, and visitors get an isolated guest SSID.

## 3. Required Devices

| Device | Role | Image / hardware | Qty |
|---|---|---|---|
| AP1 | Linux access point (authenticator), router and DHCP for the wireless segments | Ubuntu 24.04 on a PC/laptop/mini-PC + USB Wi-Fi adapter supporting AP mode and two BSSIDs (`iw list` → *valid interface combinations*) | 1 |
| RAD1 | FreeRADIUS 3.2 (authentication server) | Ubuntu Server 24.04 VM bridged to AP1's wired LAN | 1 |
| CL1 | Staff laptop (`staff1`) | Windows 11 or Ubuntu laptop | 1 |
| CL2 | Contractor (`contractor1`) | Second laptop or phone | 1 |
| CL3 | Guest | Phone | 1 |
| UPLINK | Wired LAN / router to the Internet (optional) | Home router or lab router at 10.0.99.1 | 1 |

Packet Tracer variant (no dynamic VLANs): `WLC-PT`/`LAP-PT` or `AccessPoint-PT` with *WPA2-Enterprise*, and a
`Server-PT` with the *AAA* service as RADIUS server.

## 4. Topology

```mermaid
flowchart LR
    CL1["CL1 staff1<br/>PEAP"] -. "CORP-WIFI<br/>802.1X" .- AP1
    CL2["CL2 contractor1<br/>PEAP"] -. "CORP-WIFI<br/>802.1X" .- AP1
    CL3["CL3 guest"] -. "CORP-GUEST<br/>WPA3-SAE, isolated" .- AP1
    AP1["AP1 hostapd<br/>brvlan10 10.0.10.1 (staff)<br/>brvlan20 10.0.20.1 (contractor)<br/>br-guest 10.0.30.1<br/>eth0 10.0.99.5"] -- "eth0" --- LAN(("Wired LAN<br/>10.0.99.0/24"))
    LAN --- RAD1["RAD1 FreeRADIUS<br/>10.0.99.10<br/>UDP 1812/1813"]
    LAN --- UP["Uplink router<br/>10.0.99.1"]
```

```mermaid
sequenceDiagram
    participant C as CL1 (supplicant)
    participant A as AP1 hostapd (authenticator)
    participant R as RAD1 FreeRADIUS
    C->>A: Associate CORP-WIFI (WPA-EAP)
    A->>C: EAP-Request/Identity
    C->>A: EAP-Response/Identity staff1
    A->>R: Access-Request (EAP-Message)
    R-->>C: PEAP: TLS tunnel, server certificate (client must validate it)
    C-->>R: MSCHAPv2 inside the tunnel
    R->>A: Access-Accept + VLAN 10 + MSK
    A->>C: EAP-Success, 4-way handshake, port open in VLAN 10
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| AP1 | eth0 | 10.0.99.5/24 | Wired management / uplink, RADIUS NAS address |
| AP1 | brvlan10 | 10.0.10.1/24 | Staff WLAN gateway, DHCP .100–.199 |
| AP1 | brvlan20 | 10.0.20.1/24 | Contractor WLAN gateway, DHCP .100–.199 |
| AP1 | br-guest | 10.0.30.1/24 | Guest WLAN gateway, DHCP .100–.199 |
| RAD1 | eth0 | 10.0.99.10/24 | FreeRADIUS |
| UPLINK | LAN | 10.0.99.1/24 | Default gateway / DNS |

## 6. VLAN Table

| VLAN | Name | Subnet | Assigned by | Policy (nftables on AP1) |
|---|---|---|---|---|
| 10 | WLAN-STAFF | 10.0.10.0/24 | RADIUS (`staff1`) | Servers + Internet |
| 20 | WLAN-CONTRACTOR | 10.0.20.0/24 | RADIUS (`contractor1`) | Internet + HTTPS portal on 10.0.99.0/24 only |
| — | GUEST (separate SSID/bridge) | 10.0.30.0/24 | SSID `CORP-GUEST` | Internet only; client isolation |

## 7. Configuration Files

| File | Where | Purpose |
|---|---|---|
| [configs/hostapd-corp.conf](configs/hostapd-corp.conf) | AP1 | Two BSSes: 802.1X with dynamic VLAN, and WPA3-SAE guest with isolation |
| [configs/hostapd.vlan](configs/hostapd.vlan) | AP1 | VLAN IDs RADIUS may assign |
| [configs/ap1-netplan.yaml](configs/ap1-netplan.yaml) | AP1 | Wired address and the three bridges |
| [configs/dnsmasq-ap1.conf](configs/dnsmasq-ap1.conf) | AP1 | DHCP per segment |
| [configs/nftables-ap1.conf](configs/nftables-ap1.conf) | AP1 | Inter-segment policy and NAT |
| [configs/radius-clients-ap1.conf](configs/radius-clients-ap1.conf) | RAD1 | AP1 as RADIUS client |
| [configs/authorize-wifi.conf](configs/authorize-wifi.conf) | RAD1 | Users and their VLANs |
| [configs/wpa_supplicant-peap.conf](configs/wpa_supplicant-peap.conf) | Linux client | PEAP with strict server-certificate validation |

## 8. Implementation Steps

### Task 1 — Check the hardware

On AP1: `iw list | grep -A10 "Supported interface modes"` must include `AP`; `iw list | grep -A6 "valid interface
combinations"` must allow `#{ AP } <= 2` (or more) for two SSIDs. If only one BSS is possible, build CORP-WIFI first
and run the guest SSID as a second phase.

### Task 2 — RADIUS server

On RAD1: `sudo apt install -y freeradius`. Append [configs/radius-clients-ap1.conf](configs/radius-clients-ap1.conf)
to `clients.conf` and add [configs/authorize-wifi.conf](configs/authorize-wifi.conf) to the top of the authorize file
(lab passwords instead of the placeholder). FreeRADIUS creates a test server certificate at installation; for a
realistic set-up issue `rad1.corp.example.com` from the Lab 01-07 issuing CA and set `private_key_file`,
`certificate_file` and `ca_file` in `mods-available/eap` (`tls-config tls-common`). Start `sudo freeradius -X`.

### Task 3 — Access point

```bash
sudo apt install -y hostapd dnsmasq nftables
sudo cp ap1-netplan.yaml /etc/netplan/60-ap1.yaml && sudo netplan apply
sudo cp hostapd-corp.conf /etc/hostapd/hostapd.conf && sudo cp hostapd.vlan /etc/hostapd/
sudo cp dnsmasq-ap1.conf /etc/dnsmasq.d/ap1.conf && sudo systemctl restart dnsmasq
sudo cp nftables-ap1.conf /etc/nftables.conf && sudo nft -c -f /etc/nftables.conf && sudo nft -f /etc/nftables.conf
echo 'net.ipv4.ip_forward=1' | sudo tee /etc/sysctl.d/90-forward.conf && sudo sysctl --system
sudo hostapd -dd /etc/hostapd/hostapd.conf          # foreground with debug for the first run
```

Set `country_code` to your country and the same RADIUS secret as on RAD1.

### Task 4 — Join as staff1 and contractor1

On CL1 (Windows): *Settings → Wi-Fi → CORP-WIFI*, user `staff1`; when Windows shows the server certificate, compare
its fingerprint with RAD1's (`openssl x509 -in <cert> -noout -fingerprint -sha256`) before you accept. On Linux use
[configs/wpa_supplicant-peap.conf](configs/wpa_supplicant-peap.conf) or NetworkManager with *CA certificate* and
*Domain* filled in. Use the user name as identity (no anonymous outer identity) — in this lab the VLAN attributes are
added by the outer `files` lookup; with an anonymous identity they must be copied from the inner tunnel in
`sites-enabled/inner-tunnel` post-auth.

Watch three windows: `freeradius -X` (Access-Accept with `Tunnel-Private-Group-Id = "10"`), `hostapd -dd`
(`VLAN ID 10`), and the client (`ip -4 addr` → 10.0.10.x). Repeat with contractor1 on CL2 → 10.0.20.x. Try
`leaver1` → rejected.

### Task 5 — Guest SSID

Join `CORP-GUEST` from CL3 with the guest passphrase. CL3 gets 10.0.30.x; Internet works (if UPLINK has it), but
`ping 10.0.99.10` and `ping 10.0.10.x` fail (`AP1-FWD-DROP` in `journalctl -k`). Join a second guest device and ping
CL3 → fails (`ap_isolate=1`).

### Task 6 — Revocation

Change staff1's entry to `Auth-Type := Reject` on RAD1, restart FreeRADIUS, and disconnect/reconnect CL1: access is
refused without changing anything on AP1 or other users — the main benefit over a shared passphrase.

## 9. Verification

| Check | Command | Expected |
|---|---|---|
| RADIUS decision | `freeradius -X` | `Sent Access-Accept` with Tunnel-* attributes for staff1/contractor1, Reject for leaver1 |
| VLAN on AP | `hostapd_cli -i wlan0 all_sta` | `vlan_id=10` / `vlan_id=20` per station |
| Client segment | `ip -4 addr` / `ipconfig` | 10.0.10.x for staff1, 10.0.20.x for contractor1 |
| Encryption | `netsh wlan show interfaces` / `wpa_cli status` | `WPA2-Enterprise`/`WPA3-Enterprise`, `CCMP`, key_mgmt WPA-EAP |
| Policy | `sudo nft list ruleset` counters | Drops for contractor → internal non-443 and guest → internal |
| Isolation | Guest-to-guest ping | Fails |

### Success criteria (measurable)

- [ ] 3/3 authentication tests correct (staff1 → VLAN 10, contractor1 → VLAN 20, leaver1 → rejected).
- [ ] Contractors reach 10.0.99.10 only on TCP 443; guests reach 0 internal addresses.
- [ ] Every client shows CCMP and Enterprise (CORP-WIFI) or SAE (CORP-GUEST) with PMF.
- [ ] Revoking one user takes effect at next connection without touching AP1 or other users.
- [ ] All four faults in section 11 diagnosed.

## 10. Expected Output

Representative output:

```text
(9) Sent Access-Accept Id 41 from 10.0.99.10:1812 to 10.0.99.5:43901 length 0
(9)   MS-MPPE-Recv-Key = 0x...
(9)   MS-MPPE-Send-Key = 0x...
(9)   EAP-Message = 0x03090004
(9)   Message-Authenticator = 0x00000000000000000000000000000000
(9)   User-Name = "staff1"
(9)   Tunnel-Type = VLAN
(9)   Tunnel-Medium-Type = IEEE-802
(9)   Tunnel-Private-Group-Id = "10"
```

```text
wlan0: STA 3c:a9:f4:12:34:56 IEEE 802.1X: authorizing port
wlan0: STA 3c:a9:f4:12:34:56 RADIUS: VLAN ID 10
wlan0: AP-STA-CONNECTED 3c:a9:f4:12:34:56 vlan_id=10
```

## 11. Troubleshooting Scenarios

| # | Injected fault | Symptom |
|---|---|---|
| F1 | Different `auth_server_shared_secret` on AP1 | Clients loop at "Connecting…"; hostapd shows no Access-Accept |
| F2 | Remove the `Tunnel-*` lines for contractor1 | contractor1 lands in VLAN 10 with staff |
| F3 | Set RAD1's clock one year ahead (`sudo date -s '+1 year'`) and restart FreeRADIUS | All clients fail in the TLS phase |
| F4 | Configure CL2 with "Do not validate server certificate", then start a second AP with the same SSID and its own RADIUS test certificate (your own devices) | CL2 joins the fake AP and sends its MSCHAPv2 exchange to it |

<details><summary>Answer key</summary>

**F1** — hostapd debug: `RADIUS: Received ... with invalid Message-Authenticator` or responses dropped; FreeRADIUS
-X shows the request but its reply is ignored, or a warning about the shared secret. Fix: same secret. Same lesson as
Lab 01-09.

**F2** — `hostapd_cli all_sta` shows no `vlan_id` (or 0) for contractor1 → station put on the BSS default bridge
(brvlan10). Fix: restore the attributes. Lesson: a missing authorization attribute often fails *open* to the default
VLAN — choose a restrictive default (or `dynamic_vlan=2` to require a VLAN).

**F3** — FreeRADIUS -X: TLS alert/`certificate expired` or not-yet-valid errors depending on which side's clock is
wrong; clients report an authentication failure. Fix: NTP on RAD1. Certificate validity is time-based, like TOTP.

**F4** — Without server validation the client trusts any certificate, so an evil-twin AP collects credentials (the
MSCHAPv2 exchange can be attacked offline). Fix: validate the CA **and** the server name (`ca_cert` + `domain_match`,
Windows "Connect to these servers" + trusted root); deploy settings centrally. With validation on, CL2 refuses the
fake AP. Delete the fake AP and its SSID immediately after the test.

</details>

## 12. Final Solution

AP1 runs CORP-WIFI with WPA2/WPA3-Enterprise and RADIUS-assigned VLANs 10 (staff) and 20 (contractor), plus
CORP-GUEST with WPA3-SAE, PMF required and client isolation. nftables on AP1 enforces staff → servers/Internet,
contractor → Internet + portal, guest → Internet only. RAD1 holds per-user credentials and VLAN attributes; leavers are
rejected centrally. Clients validate the RADIUS server certificate and name.

## 13. Lessons Learned

- Enterprise Wi-Fi turns "who knows the password" into "who is allowed today" — per-user, revocable, logged.
- Authorization (the VLAN) is as important as authentication; decide what happens when it is missing.
- 802.1X is only as strong as the client's certificate validation; misconfigured clients enable evil twins.
- Guests and contractors need different segments and policies, not just different passwords.

## 14. Cleanup and Reset

1. AP1: stop hostapd (`Ctrl+C` or `sudo systemctl disable --now hostapd`), `sudo nft flush ruleset`, remove
   `/etc/netplan/60-ap1.yaml`, `/etc/dnsmasq.d/ap1.conf`, `/etc/hostapd/hostapd.conf` and `hostapd.vlan`; `sudo netplan apply`.
2. RAD1: restore `clients.conf` and the authorize file, `sudo timedatectl set-ntp true`; revert the VM snapshot.
3. Clients: delete the CORP-WIFI and CORP-GUEST profiles; remove the test second AP/SSID used in F4.
