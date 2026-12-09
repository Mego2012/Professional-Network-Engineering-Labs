# Lab 14-02 — Centralised AAA with RADIUS, SSH Hardening and 802.1X

| Item | Value |
|---|---|
| Lab ID | `ccna-lab-14-02-aaa-radius-8021x` |
| Track / Module | CCNA — [14 Network Security Fundamentals](../../README.md) |
| Level | 2 Intermediate — integrate devices with a central AAA server |
| Difficulty | Intermediate |
| Estimated time | 150 minutes |
| Platforms | GNS3, EVE-NG, CML |
| Requirements | IOSv 15.9, IOSvL2 15.2, Ubuntu + FreeRADIUS, Linux clients (free); 5 nodes, fits CML-Free (IOL substitution) — see section 3 |
| Exam mapping | CCNA 200-301 v1.1 — 5.3, 5.4, 5.8, 4.8 |
| Validation status | Static review — not executed on an emulator |

## 1. Objective

- Move administrator authentication from local accounts (Lab 14-01) to a **RADIUS** server, keeping a
  **local break-glass** account that works only when RADIUS is unreachable.
- Separate **authentication**, **authorization** (privilege level returned by RADIUS) and **accounting** (exec start/stop records).
- Use named method lists: console = local only; VTY = RADIUS then local.
- Harden SSH: dedicated 2048-bit RSA key pair, version 2, short timeouts, retry limits, VTY ACL, login blocking.
- Configure **802.1X** port-based authentication with a guest VLAN for clients without a supplicant.
- Troubleshoot the classic RADIUS failures: unknown client / wrong source address, key mismatch, server dead.

## 2. Scenario

The company from Lab 14-01 now has 40 network devices and three administrators. Auditors found shared local
passwords, no record of who logged in, and an open meeting-room port that gave visitors full LAN access. The new
standard is:

| # | Requirement |
|---|---|
| A1 | Administrators log in with personal RADIUS accounts; the RADIUS server decides the privilege level |
| A2 | One local `breakglass` account per device works only if RADIUS is down; the console never depends on RADIUS |
| A3 | Every exec session is recorded (start/stop) on the RADIUS server |
| A4 | SSH only, version 2, 2048-bit keys, only from MGMT; repeated failures block logins |
| A5 | User ports require 802.1X; devices that do not speak 802.1X land in the GUEST VLAN with Internet-only access |

## 3. Required Devices

| Device | Role | GNS3 / EVE-NG / CML image | Qty |
|---|---|---|---|
| R1 | Router-on-a-stick, DHCP, RADIUS client | Cisco IOSv 15.9 (CML-Free: IOL-XE) | 1 |
| SW1 | Access switch, 802.1X authenticator, RADIUS client | Cisco IOSvL2 15.2 (CML-Free: IOL-L2) | 1 |
| SRV-RADIUS | RADIUS server | Ubuntu 22.04/24.04 + FreeRADIUS 3.x | 1 |
| PC1 | 802.1X supplicant | Ubuntu or Alpine Linux with `wpa_supplicant` | 1 |
| PC-ADMIN | Administrator workstation | Alpine Linux with `openssh-client` | 1 |

> **Requirements and licensing:** IOSv/IOSvL2 are Cisco CML reference platform images (CML Personal/Enterprise; GNS3
> and EVE-NG need a legally obtained copy); CML-Free substitutes IOL-XE/IOL-L2 and the 5 nodes fit its limit.
> FreeRADIUS, Ubuntu, Alpine and `wpa_supplicant` are free. Cisco ISE (90-day evaluation) can replace FreeRADIUS.
> **802.1X caveat:** IOSvL2 and IOL-L2 accept the 802.1X commands, but EAPOL handling on virtual switches varies by
> image release. If authentication never starts (`show authentication sessions` stays empty while the supplicant
> sends EAPOL-Start), do Tasks 1–6 on the virtual lab and Task 7 on a physical Catalyst 2960/9200 or treat it as a
> configuration walk-through. Packet Tracer supports RADIUS AAA for logins but not a real 802.1X/PEAP exchange.

## 4. Topology

```mermaid
flowchart TB
    R1["R1<br/>Gi0/0.10 10.0.10.1 · .30 10.0.30.1<br/>.99 10.0.99.1 · .100 10.0.100.1"] == "Gi0/0 — trunk 10,30,99,100 native 999 — Gi0/0" === SW1["SW1<br/>Vlan99 10.0.99.2<br/>802.1X authenticator"]
    SW1 -- "Gi0/1 802.1X<br/>VLAN 10 / guest VLAN 30" --- PC1["PC1<br/>wpa_supplicant (alice)"]
    SW1 -- "Gi0/2 VLAN 100" --- RAD["SRV-RADIUS<br/>10.0.100.20<br/>UDP 1812/1813"]
    SW1 -- "Gi0/3 VLAN 99" --- ADM["PC-ADMIN<br/>10.0.99.10"]
```

RADIUS clients: R1 sources requests from Gi0/0.99 (10.0.99.1), SW1 from Vlan99 (10.0.99.2).

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| R1 | Gi0/0.10 | 10.0.10.1/24 | USERS gateway, DHCP pool USERS |
| R1 | Gi0/0.30 | 10.0.30.1/24 | GUEST gateway, DHCP pool GUEST, ACL GUEST-IN |
| R1 | Gi0/0.99 | 10.0.99.1/24 | MGMT, RADIUS source |
| R1 | Gi0/0.100 | 10.0.100.1/24 | SERVERS gateway |
| SW1 | Vlan99 | 10.0.99.2/24, GW 10.0.99.1 | Management SVI, RADIUS source |
| SRV-RADIUS | eth0 | 10.0.100.20/24, GW 10.0.100.1 | FreeRADIUS |
| PC1 | eth0 | DHCP (10.0.10.x or 10.0.30.x) | Supplicant |
| PC-ADMIN | eth0 | 10.0.99.10/24, GW 10.0.99.1 | Admin |

## 6. VLAN Table

| VLAN | Name | Subnet | Gateway | Ports |
|---|---|---|---|---|
| 10 | USERS | 10.0.10.0/24 | 10.0.10.1 | Gi0/1 after successful 802.1X |
| 30 | GUEST | 10.0.30.0/24 | 10.0.30.1 | Gi0/1 when no EAPOL response |
| 99 | MGMT | 10.0.99.0/24 | 10.0.99.1 | Gi0/3, SVI |
| 100 | SERVERS | 10.0.100.0/24 | 10.0.100.1 | Gi0/2 |
| 666 | BLACKHOLE | — | — | Gi1/0–3 (shutdown) |
| 999 | NATIVE-UNUSED | — | — | Native VLAN on the trunk |

## 7. Configuration Files

| File | Purpose |
|---|---|
| [configs/final/R1.cfg](configs/final/R1.cfg) | R1 final configuration |
| [configs/final/SW1.cfg](configs/final/SW1.cfg) | SW1 final configuration |
| [scripts/setup_freeradius.sh](scripts/setup_freeradius.sh) | Installs FreeRADIUS, adds R1/SW1 as clients and three users; prompts for secrets; `--dry-run` available |
| [scripts/pc1-wpa_supplicant.conf](scripts/pc1-wpa_supplicant.conf) | Wired 802.1X (PEAP-MSCHAPv2) supplicant configuration for PC1 |

Machine-readable topology: [lab.yaml](lab.yaml).

## 8. Implementation Steps

**Task 1 — Baseline.** Configure VLANs, trunk, subinterfaces, DHCP pools and the SVI from the final configs, but
**without** any `aaa` command yet. Create the local `breakglass` user, generate the key pair and test SSH with it:

```text
crypto key generate rsa modulus 2048 label SSH-KEY
ip ssh rsa keypair-name SSH-KEY
ip ssh version 2
```

A named key pair (`label`) lets you rotate the SSH key without touching keys used by other features.

**Task 2 — RADIUS server.** On SRV-RADIUS run `sudo ./setup_freeradius.sh --dry-run`, read the output, then run it
without `--dry-run`. It prompts for the shared secret and three passwords. Verify locally:

```bash
radtest netadmin '<password>' 127.0.0.1 0 testing123    # uses FreeRADIUS' built-in localhost client
```

**Task 3 — AAA on R1 (order matters).** Configure the console method list **first**, so you cannot lock yourself out:

```text
aaa new-model
aaa authentication login CONSOLE local
line con 0
 login authentication CONSOLE
```

Then add the RADIUS server, the server group with its **source interface**, and the VTY lists:

```text
radius server RAD1
 address ipv4 10.0.100.20 auth-port 1812 acct-port 1813
 key CHANGE_ME_LAB_ONLY
aaa group server radius RAD-LAB
 server name RAD1
 ip radius source-interface GigabitEthernet0/0.99
aaa authentication login VTY-AUTH group RAD-LAB local
aaa authorization exec VTY-AUTH group RAD-LAB local
aaa accounting exec default start-stop group RAD-LAB
line vty 0 15
 login authentication VTY-AUTH
 authorization exec VTY-AUTH
```

How the method list behaves: IOS tries RADIUS first. **Access-Reject** ends the attempt — `local` is *not* tried. Only
if RADIUS does not answer (timeout, server marked dead) does IOS fall back to the local database. This is exactly what
a break-glass account needs.

**Task 4 — Authorization from RADIUS.** `aaa authorization exec` makes IOS apply the `shell:priv-lvl` attribute that
FreeRADIUS returns (`Cisco-AVPair = "shell:priv-lvl=15"` for `netadmin`, `=1` for `helpdesk`). Log in as each user
and compare `show privilege`. RADIUS cannot authorize individual commands; per-command authorization and command
accounting need **TACACS+** (`aaa authorization commands`, `aaa accounting commands`) — one of the main RADIUS vs
TACACS+ differences in the CCNA blueprint.

**Task 5 — Dead-server detection.** `radius-server dead-criteria time 5 tries 3` declares the server dead after 3
unanswered retransmissions in 5 s; `radius-server deadtime 1` skips it for 1 minute, so fallback logins are fast instead
of waiting for every timeout.

**Task 6 — Repeat on SW1** with `ip radius source-interface Vlan99`, then add the SSH/login hardening from the final
config to both devices: `ip ssh time-out 60`, `ip ssh authentication-retries 3`, `login block-for 120 attempts 5 within 60`,
`login on-failure log`, `security passwords min-length 12`, `access-class VTY-MGMT in`, `transport input ssh`. On releases
that support it, you can also restrict SSH algorithms (`ip ssh server algorithm encryption aes256-ctr ...`) — check with
`ip ssh server algorithm ?` and the SSH configuration guide for your release before relying on it.

**Task 7 — 802.1X on Gi0/1.**

```text
aaa authentication dot1x default group RAD-LAB
aaa authorization network default group RAD-LAB
dot1x system-auth-control
interface GigabitEthernet0/1
 authentication host-mode single-host
 authentication event no-response action authorize vlan 30
 authentication port-control auto
 dot1x pae authenticator
 dot1x timeout tx-period 10
```

Roles: PC1 = **supplicant**, SW1 = **authenticator** (relays EAP between EAPOL and RADIUS), SRV-RADIUS = **authentication
server**. Until authentication succeeds the port forwards only EAPOL. If the client never answers the EAP identity
requests (3 × `tx-period`), the port is authorized into guest VLAN 30.

Start the supplicant on PC1 (`sudo wpa_supplicant -D wired -i eth0 -c wired-8021x.conf`), then request an address
(`sudo dhclient eth0` or `udhcpc -i eth0`). Then stop `wpa_supplicant`, bounce the port and watch PC1 land in VLAN 30.

## 9. Verification

| # | Test | Expected | Proves |
|---|---|---|---|
| 1 | PC-ADMIN `ssh netadmin@10.0.99.1`, then `show privilege` | Login OK, level 15 | A1 (authn + authz) |
| 2 | PC-ADMIN `ssh helpdesk@10.0.99.2`, then `show privilege` | Level 1 | A1 |
| 3 | PC-ADMIN `ssh breakglass@10.0.99.1` with RADIUS running | Rejected (user unknown to RADIUS) | A2 |
| 4 | Stop FreeRADIUS, then `ssh breakglass@10.0.99.1` | Login OK after the dead timer | A2 fallback |
| 5 | Console login on R1 with RADIUS stopped | Works (local list) | A2 |
| 6 | SRV-RADIUS `tail /var/log/freeradius/radacct/10.0.99.1/detail-*` | `Acct-Status-Type = Start/Stop` records | A3 |
| 7 | R1 `show ip ssh` | `SSH Enabled - version 2.0`, retries 3, timeout 60 | A4 |
| 8 | PC1 with supplicant: `show authentication sessions interface Gi0/1 details` | `Status: Authorized`, method dot1x, VLAN 10 | A5 |
| 9 | PC1 without supplicant | Authorized into VLAN 30, address 10.0.30.x | A5 |
| 10 | R1/SW1 `show aaa servers` | RAD1 `State: current UP`, request/response counters increment | integration |

## 10. Expected Output

Representative output:

```text
R1# show aaa servers
RADIUS: id 1, priority 1, host 10.0.100.20, auth-port 1812, acct-port 1813
     State: current UP, duration 1843s, previous duration 0s
     Dead: total time 0s, count 0
     Authen: request 6, timeouts 0, failover 0, retransmission 0
             Response: accept 4, reject 2, challenge 0
     Account: request 8, timeouts 0, failover 0, retransmission 0
```

```text
R1# show privilege
Current privilege level is 15
R1# show users
    Line       User       Host(s)              Idle       Location
*  2 vty 0     netadmin   idle                 00:00:00 10.0.99.10
```

```text
SW1# show authentication sessions interface GigabitEthernet0/1 details
            Interface:  GigabitEthernet0/1
          MAC Address:  5254.0012.3456
           IP Address:  10.0.10.11
            User-Name:  alice
               Status:  Authorized
               Domain:  DATA
       Oper host mode:  single-host
     Oper control dir:  both
      Session timeout:  N/A
    Common Session ID:  0A00630200000012001A2B3C
      Acct Session ID:  0x00000009
               Handle:  0x5A000004
Runnable methods list:
       Method   State
       dot1x    Authc Success
```

Field layout differs between IOS 15.2 classic and IOS XE (`show access-session` on newer releases).

## 11. Troubleshooting Scenarios

**Fault A — RADIUS request from an unknown source address**

- *Break it:* on R1 remove `ip radius source-interface GigabitEthernet0/0.99` from the server group.
- *Symptoms:* RADIUS users cannot log in; after the timeout `breakglass` works. `show aaa servers` shows timeouts.
- *Diagnose:* on SRV-RADIUS run `sudo freeradius -X` (service stopped) — it prints
  `Ignoring request to auth address * port 1812 ... from unknown client 10.0.100.1`. R1 sourced the packet from the
  interface closest to the server (Gi0/0.100), not from 10.0.99.1. `debug radius authentication` on R1 shows retransmits.
- *Fix:* restore the source interface (or add the address to `clients.conf` — but a stable source is the better design).

**Fault B — Shared-secret mismatch**

- *Break it:* change `key` under `radius server RAD1` on SW1 to a different value.
- *Symptoms:* logins with correct RADIUS passwords fail immediately; `breakglass` is **also** rejected.
- *Diagnose:* `freeradius -X` decodes the User-Password with the wrong key and warns
  `Unprintable characters in the password. Double-check the shared secret on the server and the NAS!`, followed by
  `Login incorrect`. SW1 `show aaa servers` shows responses, so the server is not dead
  and the local fallback is never used.
- *Root cause / lesson:* the key protects the User-Password attribute and the packet authenticators; a mismatch looks
  like a wrong password. Fallback only happens on *no response*.
- *Fix:* re-enter the same key on both sides.

**Fault C — Console locked to RADIUS**

- *Break it:* `aaa authentication login default group RAD-LAB` and remove `login authentication CONSOLE` from `line con 0`.
- *Symptoms:* while RADIUS is reachable the console asks for a RADIUS account; when RADIUS is down the console waits for
  the dead timer before falling back — or locks you out completely if `local` was omitted.
- *Fix:* keep a dedicated local console method list; never let the last-resort access path depend on the network.

**Fault D — 802.1X client stays unauthorized**

- *Break it:* remove `dot1x system-auth-control` (global) on SW1.
- *Symptoms:* PC1 never gets an address; `show authentication sessions` is empty; the supplicant log shows repeated `EAPOL-Start`.
- *Diagnose:* `show dot1x all` reports `Sysauthcontrol Disabled`.
- *Fix:* `dot1x system-auth-control`. Also check `aaa authentication dot1x default` exists — without it the switch has no
  method to forward EAP to RADIUS.

## 12. Final Solution

| Control | R1 | SW1 |
|---|---|---|
| Console authentication | `CONSOLE` = local | `CONSOLE` = local |
| VTY authentication / authorization | `VTY-AUTH` = RADIUS → local | `VTY-AUTH` = RADIUS → local |
| Accounting | exec start-stop | exec + dot1x start-stop |
| RADIUS source | Gi0/0.99 | Vlan99 |
| SSH | v2, key `SSH-KEY` 2048, timeout 60, 3 retries, VTY-MGMT, login block-for | same |
| 802.1X | — | Gi0/1 single-host, guest VLAN 30 |

Configs: [R1](configs/final/R1.cfg) · [SW1](configs/final/SW1.cfg) · RADIUS: [setup_freeradius.sh](scripts/setup_freeradius.sh).

## 13. Lessons Learned

- Configure the console method list before anything else; test a second session before closing the first.
- Local fallback happens only when RADIUS does **not answer**; a reject is final. That makes break-glass accounts safe.
- Pin the RADIUS source interface: the server identifies clients by source IP.
- RADIUS (UDP, encrypts only the password, combines authn+authz) suits network access and 802.1X; TACACS+ (TCP, full
  payload encryption, per-command authorization and accounting) suits device administration.
- 802.1X roles: supplicant, authenticator, authentication server. Guest and auth-fail VLANs decide what unauthenticated
  devices get — design them deliberately.

### References

- Cisco Security Configuration Guide — Configuring RADIUS: <https://www.cisco.com/c/en/us/td/docs/ios-xml/ios/sec_usr_rad/configuration/xe-16/sec-usr-rad-xe-16-book.html>
- Cisco — IEEE 802.1X Port-Based Authentication Configuration Guide: <https://www.cisco.com/c/en/us/td/docs/ios-xml/ios/sec_usr_8021x/configuration/xe-3se/3850/sec-user-8021x-xe-3se-3850-book.html>
- FreeRADIUS documentation: <https://www.freeradius.org/documentation/>
- RFC 2865 — RADIUS: <https://www.rfc-editor.org/rfc/rfc2865>
- IEEE 802.1X — Port-Based Network Access Control: <https://standards.ieee.org/ieee/802.1X/7345/>

## 14. Cleanup and Reset

1. **Return the devices to local login** (keeps them usable for other labs) — on R1 and SW1:

   ```text
   line vty 0 15
    no login authentication VTY-AUTH
    no authorization exec VTY-AUTH
   exit
   no aaa accounting exec default start-stop group RAD-LAB
   no aaa authorization exec VTY-AUTH
   no aaa authentication login VTY-AUTH
   no aaa group server radius RAD-LAB
   no radius server RAD1
   ```

   On SW1 also remove 802.1X: under Gi0/1 `no authentication port-control auto`, `no dot1x pae authenticator`, then
   globally `no dot1x system-auth-control`, `no aaa authentication dot1x default`, `no aaa authorization network default`.
2. **Full reset:** `write erase`, `delete flash:vlan.dat` (SW1), `crypto key zeroize rsa SSH-KEY`, `reload` without saving.
3. **RADIUS server:** restore the backups the script created
   (`sudo cp /etc/freeradius/3.0/clients.conf.bak-<stamp> /etc/freeradius/3.0/clients.conf` and the same for
   `mods-config/files/authorize`), then `sudo systemctl restart freeradius` — or `sudo apt-get purge freeradius` to remove it.
   Delete the accounting files under `/var/log/freeradius/radacct/` if they contain lab user names you do not want to keep.
4. **PC1:** stop `wpa_supplicant` and delete `wired-8021x.conf` (it contains the lab password).
5. **Emulator project:** delete the GNS3 project (GUI or the launcher's **Delete** button) or stop, wipe and delete the CML lab.
