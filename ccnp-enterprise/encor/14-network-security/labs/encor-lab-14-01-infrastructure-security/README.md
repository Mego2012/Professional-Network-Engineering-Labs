# Lab 14-01 — Infrastructure Security: AAA, iACL, CoPP, uRPF and 802.1X/MAB

| Item | Value |
|---|---|
| Lab ID | `encor-lab-14-01-infrastructure-security` |
| Track / Module | CCNP ENCOR — [14 Network Security](../../README.md) |
| Level | 3 Advanced |
| Difficulty | Advanced |
| Estimated time | 180 minutes |
| Platforms | CML, EVE-NG, GNS3 (IOSv, IOSvL2, Linux or ISE VM) |
| Requirements | IOSv 15.9 / IOSvL2 15.2 (CML reference images), Ubuntu with FreeRADIUS 3 + tac_plus-ng (free) or ISE evaluation, wpa_supplicant; 7 nodes (exceeds CML-Free) |
| Exam mapping | ENCOR 350-401 v1.2 — Security: device access control, infrastructure security (ACLs, CoPP), NAC |
| Validation status | Static review — configurations checked by `tools/lint_configs.py`, not executed on an emulator |

## 1. Objective

- Harden management access: scrypt local users, SSH v2 only, VTY `access-class`, login rate limiting, timeouts, archive logging.
- Configure TACACS+ for administrator login, exec and command authorization and accounting, with local fallback and a local-only console.
- Configure RADIUS for 802.1X/MAB and CoA on the access switch.
- Build an infrastructure ACL that blocks spoofed sources and protects the router's own address while allowing transit.
- Rate-limit traffic to the route processor with CoPP.
- Apply strict uRPF on the campus side and loose uRPF with `allow-default` and bogon Null0 routes on the Internet side.
- Authenticate a PC with 802.1X (MAB fallback) and a printer with MAB.

## 2. Scenario

After a penetration test, an engineering firm must fix four findings on its Internet edge
and campus: shared local passwords on every device with no audit trail; the edge router
answers SSH and Telnet from the Internet; spoofed RFC 1918 packets reach internal hosts;
and anyone can plug into a wall port and get an IP. You implement centralized AAA,
infrastructure protection and port-based network access control.

## 3. Required Devices

| Device | Role | Image | Qty |
|---|---|---|---|
| R1 | Internet edge | IOSv 15.9 | 1 |
| SW1 | L3 access switch with NAC | IOSvL2 15.2 | 1 |
| ISP | Provider, Internet host 198.51.100.10 | IOSv 15.9 | 1 |
| SRV-AAA | RADIUS + TACACS+ + syslog | Cisco ISE (90-day eval) **or** Ubuntu with FreeRADIUS 3 and a TACACS+ daemon (e.g. `tac_plus-ng`) | 1 |
| PC1 | 802.1X supplicant | Windows (Wired AutoConfig service) or Linux `wpa_supplicant -D wired` | 1 |
| PRN1 | MAB endpoint | VPCS or Linux | 1 |
| ADMIN-PC | Management station | Linux VM | 1 |

> **Emulator note:** IOSvL2 implements the classic `authentication`/`dot1x`/`mab`
> commands, but EAPoL handling in emulated switches is not guaranteed on every release.
> If 802.1X does not start, verify the RADIUS side with `test aaa` and treat the port
> configuration as static review, or use a physical Catalyst switch.

## 4. Topology

```mermaid
flowchart LR
    ISP["ISP<br/>Gi0/0 203.0.113.2<br/>Lo0 198.51.100.10"] -- "203.0.113.0/30" --- R1["R1<br/>Gi0/0 203.0.113.1 (iACL, loose uRPF, NAT outside)<br/>Gi0/1 10.255.0.1 (strict uRPF)<br/>Lo0 10.0.0.1"]
    R1 -- "Gi0/1 — 10.255.0.0/30 — Gi0/0 (routed)" --- SW1["SW1<br/>SVIs 10.0.10.1 / 40.1 / 99.1 / 100.1"]
    SW1 -- "Gi0/1 802.1X → VLAN 10" --- PC1["PC1"]
    SW1 -- "Gi0/2 MAB → VLAN 40" --- PRN1["PRN1"]
    SW1 -- "Gi0/3 VLAN 100" --- AAA["SRV-AAA<br/>10.0.100.20"]
    SW1 -- "Gi1/0 VLAN 99" --- ADM["ADMIN-PC<br/>10.0.99.50"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| R1 | Loopback0 | 10.0.0.1/32 | Router ID, AAA/syslog/SSH source |
| R1 | Gi0/0 | 203.0.113.1/30 | Internet; PAT pool 192.0.2.1–6 (/29) |
| R1 | Gi0/1 | 10.255.0.1/30 | Campus link |
| ISP | Gi0/0 / Lo0 | 203.0.113.2/30 / 198.51.100.10/32 | Provider / Internet host |
| SW1 | Gi0/0 | 10.255.0.2/30 | Routed uplink |
| SW1 | Vlan10 / Vlan40 / Vlan99 / Vlan100 | 10.0.10.1, 10.0.40.1, 10.0.99.1, 10.0.100.1 (/24) | Gateways |
| SRV-AAA | eth0 | 10.0.100.20/24 | RADIUS 1812/1813, TACACS+ 49, syslog 514 |
| ADMIN-PC | eth0 | 10.0.99.50/24 | Only subnet allowed to SSH |
| PC1 / PRN1 | eth0 | DHCP from SW1 (VLAN 10 / 40) | Endpoints |

## 6. VLAN Table

| VLAN | Name | Subnet | Ports | Access control |
|---|---|---|---|---|
| 10 | USERS | 10.0.10.0/24 | Gi0/1 | 802.1X, MAB fallback, multi-auth |
| 40 | PRINTERS | 10.0.40.0/24 | Gi0/2 | MAB only, single-host |
| 99 | MGMT | 10.0.99.0/24 | Gi1/0 | Management; source of VTY/CoPP permits |
| 100 | SERVERS | 10.0.100.0/24 | Gi0/3 | AAA server |
| 666 | BLACKHOLE | — | Gi1/1–3 | Unused, shutdown |

## 7. Configuration Files

| Device | Final solution |
|---|---|
| R1 | [configs/final/R1.cfg](configs/final/R1.cfg) |
| SW1 | [configs/final/SW1.cfg](configs/final/SW1.cfg) |
| ISP | [configs/final/ISP.cfg](configs/final/ISP.cfg) |

AAA server objects you must create (ISE or FreeRADIUS/TACACS+): network devices R1
(source 10.0.0.1) and SW1 (source 10.0.99.1) with the shared secrets; TACACS+ user
`alice` with `priv-lvl=15` and a command set permitting all commands; RADIUS user for
PC1 (PEAP) and an authorized MAC entry for PRN1.

## 8. Implementation Steps

**Task 1 — Baseline and lockout protection (do this first).** Configure the local
`netadmin` user and `aaa authentication login CONSOLE local` and apply it to `line con 0`
*before* any TACACS+ method. Keep a console session open while you work on AAA.

**Task 2 — TACACS+ for device administration (R1 and SW1).**

```text
tacacs server TAC1
 address ipv4 10.0.100.20
 key CHANGE_ME_LAB_ONLY
 timeout 5
aaa group server tacacs+ TAC-GRP
 server name TAC1
 ip tacacs source-interface Loopback0
aaa authentication login VTY-AUTH group TAC-GRP local
aaa authorization exec VTY-AUTH group TAC-GRP local if-authenticated
aaa authorization commands 15 VTY-AUTH group TAC-GRP local if-authenticated
aaa accounting exec VTY-ACCT start-stop group TAC-GRP
aaa accounting commands 15 VTY-ACCT start-stop group TAC-GRP
```

The server must know the router by its **source** address (Loopback0). `if-authenticated`
lets an already-authenticated user continue if the server dies mid-session.

**Task 3 — VTY hardening.** `access-class MGMT-ONLY in`, `transport input ssh`,
`exec-timeout 10 0`, `login block-for 120 attempts 5 within 60`, and `transport input
none` on unused VTYs 5–15. Generate RSA keys in exec mode: `crypto key generate rsa
modulus 2048`.

**Task 4 — Internet edge routing and PAT.** Default route to the ISP, 10.0.0.0/16 to
SW1, PAT to 192.0.2.1–6. The Null0 route for 192.0.2.0/29 anchors the pool so the router
owns the prefix even when no translation exists.

**Task 5 — Infrastructure ACL** inbound on Gi0/0 (see R1.cfg, IACL-OUTSIDE-IN). Order
matters: anti-spoofing → permits to 203.0.113.1 → deny to 203.0.113.1 → permit transit
to 192.0.2.0/29 → deny all. Return traffic for PAT sessions is addressed to the pool, so
it matches the transit permit.

**Task 6 — CoPP.** Create the class ACLs and policy, attach under `control-plane`.
Management is policed with `exceed-action transmit` (monitoring only); ICMP and
class-default drop excess; Telnet/HTTP/TFTP to the router are dropped outright.

**Task 7 — uRPF.**

```text
interface GigabitEthernet0/1
 ip verify unicast source reachable-via rx
interface GigabitEthernet0/0
 ip verify unicast source reachable-via any allow-default
ip route 10.0.0.0 255.0.0.0 Null0
ip route 172.16.0.0 255.240.0.0 Null0
ip route 192.168.0.0 255.255.0.0 Null0
```

Inside, any source not in 10.0.0.0/16 (e.g. a misconfigured host using 192.168.1.10) is
dropped. Outside, `allow-default` keeps Internet traffic flowing; sources matching a
Null0 route fail the check. Note that a spoofed *internal* source (10.0.10.5) arriving
from the Internet still passes loose uRPF — that is why the iACL anti-spoofing lines exist.

**Task 8 — RADIUS, 802.1X and MAB on SW1.** Apply the RADIUS server/group,
`aaa authentication dot1x default group RAD-GRP`, `aaa authorization network default
group RAD-GRP`, `dot1x system-auth-control`, the CoA client (`aaa server radius
dynamic-author`) and the port configuration for Gi0/1 and Gi0/2. `authentication order
dot1x mab` tries EAPoL first (three tx-periods of 10 s) then MAB; `priority dot1x mab`
lets a late 802.1X success replace a MAB session.

**Task 9 — Tests.** SSH from ADMIN-PC as `alice` (TACACS+), then as `netadmin` with the
server stopped (local fallback). From the ISP: `ssh 203.0.113.1` and `telnet 203.0.113.1`
(both must fail), `ping 203.0.113.1` (allowed by iACL), and `ping 198.51.100.10 source`
tests from PC1 through PAT.

## 9. Verification

| Command | Device | What it proves |
|---|---|---|
| `show aaa servers` | R1, SW1 | TACACS+/RADIUS server UP, counters increasing |
| `test aaa group TAC-GRP alice <pw> legacy` | R1 | Credentials and shared secret correct |
| `show users`, `show ssh` | R1 | Admin session via SSH v2 from 10.0.99.50 |
| `show access-lists IACL-OUTSIDE-IN` | R1 | Hit counters on the deny-to-infrastructure and transit lines |
| `show policy-map control-plane` | R1 | Per-class conform/exceed counters |
| `show ip interface Gi0/0 \| include verify` | R1 | Loose uRPF with allow-default |
| `show ip traffic \| include RPF` | R1 | uRPF drop counter |
| `show ip nat translations` | R1 | PC1 → 198.51.100.10 translated to 192.0.2.x |
| `show authentication sessions` | SW1 | Gi0/1 method dot1x Authz Success; Gi0/2 method mab |
| `show authentication sessions interface Gi0/1 details` | SW1 | Username, VLAN, timeout, server-pushed attributes |

## 10. Expected Output

Representative output:

```text
R1# show aaa servers | include TACACS|State
TACACS+: id 1, priority 1, host 10.0.100.20, auth-port 49
     State: current UP, duration 1843s, previous duration 0s
```

```text
R1# show access-lists IACL-OUTSIDE-IN
Extended IP access list IACL-OUTSIDE-IN
    10 deny ip 0.0.0.0 0.255.255.255 any
    20 deny ip 10.0.0.0 0.255.255.255 any (12 matches)
    ...
    110 permit icmp any host 203.0.113.1 echo-reply (5 matches)
    140 permit icmp host 203.0.113.2 host 203.0.113.1 echo (10 matches)
    150 deny ip any host 203.0.113.1 log (7 matches)
    160 permit ip any 192.0.2.0 0.0.0.7 (240 matches)
    170 deny ip any any log
```

```text
R1# show policy-map control-plane
 Control Plane
  Service-policy input: COPP-POLICY
    Class-map: COPP-UNDESIRABLE (match-all)
      3 packets, 180 bytes
      drop
    Class-map: COPP-MGMT (match-all)
      412 packets, 31840 bytes
      police:
          cir 256000 bps, bc 8000 bytes
        conformed 412 packets, 31840 bytes; actions:
          transmit
        exceeded 0 packets, 0 bytes; actions:
          transmit
    Class-map: COPP-ICMP (match-all)
      ...
```

```text
SW1# show authentication sessions
Interface    MAC Address    Method   Domain   Status Fg Session ID
Gi0/1        0000.5e00.5311 dot1x    DATA     Auth        0A00630100000012000A1B2C
Gi0/2        0000.5e00.5340 mab      DATA     Auth        0A00630100000013000A1C3D
```

## 11. Troubleshooting Scenarios

**Fault A — Locked out after enabling AAA**

- *Break it:* change `aaa authentication login VTY-AUTH group TAC-GRP` (remove `local`) and stop the TACACS+ service.
- *Symptoms:* SSH prompts for credentials and always fails; `%SEC_LOGIN-4-LOGIN_FAILED` messages.
- *Diagnose (console):* `show aaa servers` → DEAD; `debug aaa authentication` (lab only).
- *Root cause:* the only method returns an error and there is no fallback.
- *Fix:* add `local` as the final method; keep the console on the `CONSOLE` (local) list.

**Fault B — All Internet traffic dropped by uRPF**

- *Break it:* on R1 Gi0/0 `ip verify unicast source reachable-via any` (no `allow-default`).
- *Symptoms:* PC1 cannot reach 198.51.100.10; outbound pings leave but replies never arrive.
- *Diagnose:* `show ip interface Gi0/0` (verify drops increasing), `show ip traffic | include RPF`.
- *Root cause:* Internet sources are reachable only via the default route, which loose uRPF ignores without `allow-default`.
- *Fix:* re-enter the command with `allow-default`.

**Fault C — TACACS+ server rejects R1 (wrong source)**

- *Break it:* remove `ip tacacs source-interface Loopback0` from TAC-GRP.
- *Symptoms:* logins fall back to local; server log shows an unknown client 10.255.0.1.
- *Root cause:* packets now leave Gi0/1 with 10.255.0.1, which is not a defined network device on the server, so the session is dropped (seen by IOS as an error, hence fallback).
- *Fix:* restore the source interface (or add the device entry for the new source).

**Fault D — SSH from ADMIN-PC slow/refused under load**

- *Break it:* change COPP-ACL-MGMT to `permit tcp 10.0.98.0 0.0.0.255 any eq 22` and set class-default to `police 8000`.
- *Symptoms:* SSH sessions stall; `show policy-map control-plane` shows class-default exceeded counters rising.
- *Root cause:* SSH no longer matches the management class and is policed in the tiny class-default.
- *Fix:* correct the ACL source and restore class-default to 128000.

**Fault E — PC1 lands in MAB instead of 802.1X**

- *Break it:* disable the supplicant on PC1 (stop Wired AutoConfig).
- *Symptoms:* `show authentication sessions` shows method *mab* (and Authz Failed if the PC's MAC is not authorized).
- *Diagnose:* `show dot1x interface Gi0/1 details` (no EAPoL responses), RADIUS log.
- *Fix:* enable the supplicant; with `priority dot1x mab`, the port re-authenticates with 802.1X as soon as EAPoL-Start arrives.

## 12. Final Solution

R1 uses TACACS+ (Loopback0 source) with local fallback for VTY login, exec and level-15
command authorization and accounting; local-only console; SSH-only VTYs restricted to
10.0.99.0/24. Gi0/0 carries the iACL, loose uRPF with allow-default (bogons routed to
Null0) and NAT outside; Gi0/1 strict uRPF. CoPP drops undesirable services and polices
management, ICMP and class-default. SW1 runs TACACS+ for admins and RADIUS for 802.1X
(MAB fallback) on Gi0/1, MAB on Gi0/2, and accepts CoA from 10.0.100.20. Configs:
[R1](configs/final/R1.cfg) · [SW1](configs/final/SW1.cfg) · [ISP](configs/final/ISP.cfg).

## 13. Lessons Learned

- Always build the escape hatch (local console list, `local` fallback) before turning on AAA.
- AAA servers authorise clients by source IP — pin the source interface.
- iACL, CoPP and uRPF are complementary: interface filtering, punt-path rate limiting and source validation.
- Loose uRPF on an Internet edge needs `allow-default`; its real value comes from Null0 bogon/RTBH routes.
- Roll NAC out in monitor mode first; MAB needs a maintained endpoint database or profiling.

> **ملاحظة:** الطريقة التالية في الـ method list تُجرَّب فقط إذا لم يستجب الخادم (error)، وليس إذا رفض كلمة المرور (reject).

## 14. Cleanup and Reset

1. On R1 and SW1 remove the AAA configuration from the console first: `no aaa new-model` (this also removes the method lists from the lines), then `no tacacs server TAC1` and `no radius server RAD1`.
2. On R1 remove the CoPP policy (`control-plane` → `no service-policy input COPP-POLICY`), the iACL (`no ip access-group IACL-OUTSIDE-IN in` on Gi0/0) and uRPF (`no ip verify unicast source reachable-via` on Gi0/0 and Gi0/1).
3. On SW1 `default interface range GigabitEthernet0/1 - 2` to clear the 802.1X/MAB port settings and `no dot1x system-auth-control`.
4. On the Linux AAA server remove the lab clients and users from `/etc/freeradius/3.0/clients.conf`, `/etc/freeradius/3.0/mods-config/files/authorize` and the tac_plus-ng configuration, then restart the services (or revert the VM snapshot).
5. Full reset: `write erase` and `reload` on R1, SW1 and ISP without saving. GNS3: delete the project or rebuild it with `python3 tools/gns3_lab.py build ccnp-enterprise/encor/14-network-security/labs/encor-lab-14-01-infrastructure-security --replace`. CML: Stop → Wipe → Delete the lab.
