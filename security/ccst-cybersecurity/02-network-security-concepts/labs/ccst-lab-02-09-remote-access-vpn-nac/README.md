# Lab 02-09 — Remote-Access VPN and Network Access Control (802.1X, MAB, Guest VLAN)

| Item | Value |
|---|---|
| Lab ID | `ccst-lab-02-09-remote-access-vpn-nac` |
| Track / Module | Security — CCST Cybersecurity — [02 Basic Network Security Concepts](../../README.md) |
| Level | 2 Intermediate — secure access for remote users (VPN) and for devices plugged into the LAN (NAC) |
| Difficulty | Intermediate |
| Estimated time | 240 minutes |
| Platforms | GNS3, EVE-NG, CML (6 nodes — CML-Free runs 5: drop PRN1 and test MAB with PC1 by stopping its supplicant) |
| Requirements | Cisco IOSvL2 15.2 (licensed CML image) or IOL-L2; four Ubuntu Server 24.04 / Alpine VMs (`wireguard-tools`, `nftables`, `freeradius`, `freeradius-utils`, `wpasupplicant`) — free |
| Exam mapping | CCST Cybersecurity 100-160 — 2.5 |
| Validation status | Static review. **Executed here:** `nft -c -f configs/nftables-gw1.conf` (syntax check passed) and `shellcheck` on the CoA script. 802.1X/MAB behaviour on IOSvL2 not executed (the virtual switch's 802.1X support is limited in some releases; IOL-L2 or a physical Catalyst behaves as documented); output representative |

## 1. Objective

- Build a **remote-access VPN** with WireGuard and compare **split tunnel** and **full tunnel**: what goes through the
  tunnel, which DNS is used, and what the company can inspect.
- Restrict what VPN users reach with a firewall policy — a VPN is a path into the network, not a permission.
- Implement **network access control (NAC)** on an access switch: **802.1X** for managed PCs, **MAC Authentication
  Bypass (MAB)** for a printer, a **guest/auth-fail VLAN** for unknown devices, RADIUS-assigned VLANs and accounting.
- Use **RADIUS Change of Authorization (CoA)** to re-evaluate a session after a policy change.
- Troubleshoot four injected faults.

## 2. Scenario

Staff of *Corp Example* must reach the intranet from home, and the office LAN ports in the meeting rooms are "open"
— anybody can plug in. You add a WireGuard gateway for remote users, then make every wired port ask "who are you?"
before it gives access: staff PCs authenticate with 802.1X, the printer is recognised by its MAC address and placed
in a locked-down printer VLAN, and everything else lands in a guest VLAN with Internet only.

## 3. Required Devices

| Device | Role | Image | Qty |
|---|---|---|---|
| GW1 | Router, nftables firewall, WireGuard VPN gateway, inter-VLAN routing | Ubuntu Server 24.04 (`wireguard-tools`, `nftables`) | 1 |
| SW1 | Access switch, 802.1X authenticator | IOSvL2 15.2 / IOL-L2 | 1 |
| RAD1 | FreeRADIUS 3.2 + intranet web (HTTPS) on 10.0.99.10 | Ubuntu Server 24.04 (`freeradius`, `freeradius-utils`, `nginx`) | 1 |
| PC1 | Managed PC with wired 802.1X supplicant | Ubuntu 24.04 / Alpine (`wpasupplicant`) | 1 |
| PRN1 | "Printer" without supplicant (MAB) | Alpine Linux | 1 |
| REMOTE1 | Home laptop on the "Internet" | Ubuntu 24.04 (`wireguard-tools`) | 1 |

## 4. Topology

```mermaid
flowchart LR
    REMOTE1["REMOTE1 home<br/>203.0.113.50<br/>wg0 10.200.0.2"] -- "Internet 203.0.113.0/24<br/>UDP 51820" --- GW1["GW1 Linux<br/>eth1 203.0.113.1<br/>wg0 10.200.0.1<br/>eth0.10/.30/.40/.99"]
    GW1 -- "eth0 trunk 10,30,40,99" --- SW1["SW1 802.1X/MAB<br/>Vlan99 10.0.99.2"]
    SW1 -- "Gi0/1 802.1X" --- PC1["PC1 supplicant<br/>user1"]
    SW1 -- "Gi0/2 MAB" --- PRN1["PRN1 printer"]
    SW1 -- "Gi0/3 VLAN 99" --- RAD1["RAD1 FreeRADIUS<br/>+ intranet 10.0.99.10"]
```

```mermaid
flowchart TD
    A["Device connects to Gi0/1 or Gi0/2"] --> B{"EAPOL answer<br/>within 3 x 5 s?"}
    B -- yes --> C{"RADIUS 802.1X result"}
    C -- Accept --> D["VLAN from RADIUS (10 USERS)"]
    C -- Reject --> G["auth-fail VLAN 30 (guest)"]
    B -- no --> E{"MAB: MAC known?"}
    E -- Accept --> F["VLAN from RADIUS (40 PRINTERS)"]
    E -- Reject --> H["no-response VLAN 30 (guest)"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| GW1 | eth1 | 203.0.113.1/24 | "Internet" side, WireGuard endpoint UDP 51820 |
| GW1 | wg0 | 10.200.0.1/24 | VPN gateway |
| GW1 | eth0.10 / .30 / .40 / .99 | 10.0.10.1 / 10.0.30.1 / 10.0.40.1 / 10.0.99.1 (/24) | VLAN gateways (add dnsmasq/DHCP for VLANs 10, 30, 40) |
| SW1 | Vlan99 | 10.0.99.2/24 | Management, RADIUS NAS address |
| RAD1 | eth0 | 10.0.99.10/24 | RADIUS + intranet HTTPS |
| PC1 | eth0 | DHCP (10.0.10.x after 802.1X) | Staff |
| PRN1 | eth0 | DHCP (10.0.40.x after MAB) | Printer |
| REMOTE1 | eth0 / wg0 | 203.0.113.50/24 / 10.200.0.2/32 | Home user |

## 6. VLAN Table

| VLAN | Name | Subnet | Who lands here | Policy on GW1 |
|---|---|---|---|---|
| 10 | USERS | 10.0.10.0/24 | 802.1X Accept (user1) | Intranet 443, printers 631/9100, Internet |
| 30 | GUEST-NOAUTH | 10.0.30.0/24 | No supplicant + unknown MAC, or failed 802.1X | Internet only |
| 40 | PRINTERS | 10.0.40.0/24 | MAB Accept (printer MAC) | Cannot initiate anything |
| 99 | MGMT | 10.0.99.0/24 | Infrastructure (no NAC on server port) | Full internal |
| 999 | NATIVE-UNUSED | — | Trunk native VLAN | — |

## 7. Configuration Files

| File | Where | Purpose |
|---|---|---|
| [configs/final/SW1.cfg](configs/final/SW1.cfg) | SW1 | AAA, RADIUS, 802.1X + MAB, guest/auth-fail VLAN, CoA, accounting |
| [configs/radius-clients-sw1.conf](configs/radius-clients-sw1.conf) | RAD1 | SW1 as RADIUS client |
| [configs/radius-authorize-nac.conf](configs/radius-authorize-nac.conf) | RAD1 | user1 → VLAN 10, printer MAC → VLAN 40 |
| [configs/wpa_supplicant-wired.conf](configs/wpa_supplicant-wired.conf) | PC1 | Wired PEAP supplicant with server validation |
| [configs/gw1-netplan.yaml](configs/gw1-netplan.yaml) | GW1 | VLAN subinterfaces and Internet side |
| [configs/nftables-gw1.conf](configs/nftables-gw1.conf) | GW1 | Zone policy incl. VPN users, NAT |
| [configs/wg0-gw1.conf](configs/wg0-gw1.conf) | GW1 | WireGuard gateway (key loaded from a separate file) |
| [configs/wg0-remote1-split.conf](configs/wg0-remote1-split.conf) / [configs/wg0-remote1-full.conf](configs/wg0-remote1-full.conf) | REMOTE1 | Split vs full tunnel |
| [scripts/coa-reauth.sh](scripts/coa-reauth.sh) | RAD1 | Send a CoA re-authenticate for one session |

## 8. Implementation Steps

### Task 1 — GW1 routing and policy

Apply the netplan file, `sysctl -w net.ipv4.ip_forward=1` (persist in `/etc/sysctl.d/`), the nftables file, and a
small `dnsmasq` with ranges for VLANs 10, 30 and 40 (as in Lab 02-08). On RAD1 install nginx with a self-signed or
Lab 01-07 certificate as the "intranet".

### Task 2 — WireGuard remote access

```bash
# on GW1 and REMOTE1 (each its own key pair; private keys never leave the host)
sudo sh -c 'umask 077; wg genkey > /etc/wireguard/gw1.key'        # REMOTE1: remote1.key
sudo sh -c 'wg pubkey < /etc/wireguard/gw1.key'                   # copy the PUBLIC key to the peer's config
sudo wg-quick up wg0 && sudo wg show
```

Bring up REMOTE1 with the **split** config: `ip route` shows only 10.0.0.0/16 and 10.200.0.0/24 via wg0;
`curl -k https://10.0.99.10` works; `traceroute 198.51.100.1` (any address outside) does not use the tunnel. Then
switch to **full**: the default route goes through wg0 (wg-quick uses a policy-routing rule for 0.0.0.0/0), DNS is
10.0.99.10, and GW1's `nft list ruleset` counters show REMOTE1's Internet traffic. Try `ssh 10.0.99.2` from REMOTE1:
denied (`GW1-FWD-DROP`) — VPN users get the intranet, not the management network.

| | Split tunnel | Full tunnel |
|---|---|---|
| Company traffic | Encrypted to GW1 | Encrypted to GW1 |
| Internet traffic | Direct from home | Through GW1 (company filtering, logging) |
| GW1 bandwidth | Low | High |
| Risk | Home network/Internet can reach the laptop while connected | Lower; laptop always behind company policy |

### Task 3 — RADIUS for NAC

On RAD1 append the client file and the authorize entries; replace the printer MAC with PRN1's real MAC
(`ip link show eth0`), written as 12 lower-case hex digits without separators (FreeRADIUS default rewrites may differ;
the debug output shows exactly what the switch sends). Run `sudo freeradius -X`.

### Task 4 — 802.1X and MAB on SW1

Paste [configs/final/SW1.cfg](configs/final/SW1.cfg). Test the RADIUS path from SW1: `test aaa group NAC user1
<password> new-code` (IOS-specific syntax may vary by release).

1. **PRN1** (no supplicant): after ~15 s of unanswered EAPOL, SW1 tries MAB → Accept → VLAN 40. `show authentication
   sessions interface Gi0/2 details` shows `Method: mab`, `Vlan Group: 40`.
2. **PC1 without supplicant**: MAB → unknown MAC → Reject → `no-response` action → VLAN 30, Internet only.
3. **PC1 with supplicant** (`sudo wpa_supplicant -D wired -i eth0 -c wired.conf`): 802.1X → Accept → VLAN 10. Renew
   DHCP (`sudo dhclient -r eth0 && sudo dhclient eth0`) → 10.0.10.x.
4. **Wrong password**: 802.1X Reject → auth-fail VLAN 30.

### Task 5 — Change of Authorization

Change user1's VLAN to 30 on RAD1 (simulating "this PC failed a compliance check"), restart FreeRADIUS, then run
`scripts/coa-reauth.sh <audit-session-id>` (from `show authentication sessions interface Gi0/1 details`). The switch
re-authenticates the port immediately and PC1 moves to VLAN 30 — no cable unplugging. Revert the VLAN afterwards.

## 9. Verification

| Check | Command | Expected |
|---|---|---|
| VPN handshake | `sudo wg show` | `latest handshake` < 2 min, transfer counters rise |
| Split/full routes | `ip route`, `ip rule` (REMOTE1) | Split: 10.0.0.0/16 via wg0 only; full: table for 0.0.0.0/0 |
| NAC sessions | `show authentication sessions` | Gi0/1 dot1x Authorized (VLAN 10), Gi0/2 mab Authorized (VLAN 40) |
| RADIUS | `show aaa servers` | RAD1 UP, Access-Accepts and Rejects counted |
| Accounting | `/var/log/freeradius/radacct/10.0.99.2/detail-*` | Start/Stop records per session |
| Policy | `nft list ruleset` | Drop counters for REMOTE1 → 10.0.99.2:22 and guest → internal |

### Success criteria (measurable)

- [ ] Split vs full tunnel: route table, DNS and the GW1 counters documented for both.
- [ ] 4/4 NAC cases land in the right VLAN (802.1X ok → 10, MAB ok → 40, unknown → 30, wrong password → 30).
- [ ] VPN users reach 10.0.99.10:443 and nothing else internal.
- [ ] CoA moves a live session to another VLAN in under 10 seconds.
- [ ] All four faults in section 11 diagnosed.

## 10. Expected Output

Representative output:

```text
SW1# show authentication sessions
Interface    MAC Address    Method  Domain  Status Fg  Session ID
Gi0/1        5254.00aa.0010 dot1x   DATA    Auth       0A00630200000012001A2B3C
Gi0/2        5254.00aa.0040 mab     DATA    Auth       0A00630200000013001A2C11

REMOTE1$ sudo wg show
interface: wg0
  listening port: 41022
peer: (GW1 public key)
  endpoint: 203.0.113.1:51820
  allowed ips: 10.0.0.0/16, 10.200.0.0/24
  latest handshake: 21 seconds ago
  transfer: 18.42 KiB received, 9.87 KiB sent
```

## 11. Troubleshooting Scenarios

| # | Injected fault | Symptom |
|---|---|---|
| F1 | `key` in `radius server RAD1` differs from RAD1 | Every device ends in VLAN 30; RAD1 logs warnings for SW1 |
| F2 | Printer MAC in the authorize file written as `52:54:00:aa:00:40` | PRN1 in guest VLAN, other devices fine |
| F3 | On REMOTE1 split config: `AllowedIPs = 10.0.10.0/24` | VPN connects (handshake ok) but intranet 10.0.99.10 unreachable |
| F4 | Delete `iifname "wg0" oifname "eth1" accept` on GW1 | Split tunnel fine; full tunnel: no Internet at all |

<details><summary>Answer key</summary>

**F1** — `show aaa servers` shows requests but no valid responses; `freeradius -X` reports a shared-secret problem
(for example a failing Message-Authenticator check). With a dead/failed RADIUS path the fail actions put everybody
into the guest VLAN — fail-closed for the internal network. Fix: same key; consider `authentication event server
dead action authorize vlan` for availability planning.

**F2** — `freeradius -X` shows `User-Name = "525400aa0040"` and no matching entry → Reject → VLAN 30. Fix: use the
format the switch sends (or normalise MACs with a FreeRADIUS policy). Lesson: MAB is weak identity — anyone can copy
a printer's MAC, so the printer VLAN may not initiate anything.

**F3** — `wg show` shows handshakes; `ip route` on REMOTE1 has only 10.0.10.0/24 via wg0, so 10.0.99.10 leaves via
the home default route. In WireGuard, AllowedIPs is both routing (what is sent into the tunnel) and filtering (which
sources are accepted from the peer). Fix: `10.0.0.0/16` (or the exact intranet prefix).

**F4** — With a full tunnel the default route points into wg0; GW1's forward chain drops wg0 → eth1 (`GW1-FWD-DROP`
counter rises). Fix: restore the rule (and masquerade). Lesson: full tunnel moves the Internet breakout to the
company — the firewall must allow and inspect it.

</details>

## 12. Final Solution

REMOTE1 connects with WireGuard (split or full tunnel) and reaches only the intranet HTTPS service; GW1 controls and
logs what VPN users do. SW1 enforces NAC: 802.1X for staff (VLAN 10 from RADIUS), MAB for the printer (VLAN 40,
cannot initiate), guest VLAN 30 for unknown devices and failed logins, accounting for every session, and CoA so policy
changes take effect immediately.

## 13. Lessons Learned

- A VPN authenticates and encrypts the path; the firewall behind it decides what the user may reach.
- Split tunnel saves bandwidth, full tunnel keeps policy and inspection; choose per risk.
- NAC turns an open wall jack into an authenticated, authorised connection; MAB is a fallback, not strong identity.
- Plan failure modes (RADIUS down, missing attribute) deliberately: fail-closed or fail-open.

## 14. Cleanup and Reset

1. REMOTE1 and GW1: `sudo wg-quick down wg0`, delete `/etc/wireguard/*.key` and `wg0.conf`.
2. GW1: `sudo nft flush ruleset`, remove the netplan file.
3. SW1: `write erase` + `reload`; RAD1: restore `clients.conf` and the authorize file.
4. Or delete the emulator project.
