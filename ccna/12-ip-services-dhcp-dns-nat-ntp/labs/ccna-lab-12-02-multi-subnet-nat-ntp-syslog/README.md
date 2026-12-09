# Lab 12-02 — Multi-Subnet NAT/PAT with Port Forwarding, NTP Hierarchy and Syslog Timestamps

| Item | Value |
|---|---|
| Lab ID | `ccna-lab-12-02-multi-subnet-nat-ntp-syslog` |
| Track / Module | CCNA — [12 IP Services](../../README.md) |
| Level | 2 Intermediate |
| Difficulty | Intermediate |
| Estimated time | 120 minutes |
| Platforms | Packet Tracer (partial), GNS3, EVE-NG, CML |
| Requirements | Cisco IOSv 15.9 + IOSvL2 15.2 (CML reference images; CML-Free uses IOL/IOL-L2), Ubuntu Server LTS (free), VPCS (free); or Packet Tracer 8.x (free, partial). 6 nodes — drop PC2 to fit CML-Free |
| Exam mapping | CCNA 200-301 v1.1 — 4.1, 4.2, 4.5, 4.6 |
| Validation status | Static review — not executed on an emulator |

## 1. Objective

- Translate several inside subnets with **different** policies: interface PAT for staff and servers, pool PAT on a dedicated public address for guests.
- Publish one server on a routed public block with **static PAT (port forwarding)**, including a port change (public TCP 2222 → inside TCP 22), and understand `extendable`.
- Protect a routed public block with a Null0 discard route.
- Build an authenticated NTP hierarchy ISP (stratum 3) → R1 (4) → SW1 (5) and restrict who may sync to and from R1 with `ntp access-group`.
- Send syslog from every device to a central server with time-zone-aware, millisecond, year-stamped timestamps, and read the clock-state markers in log lines.

## 2. Scenario

The company from Lab 12-01 has moved to a new office with a proper edge design.
The provider assigned a link network `203.0.113.0/30` and routes an additional
block `203.0.113.16/29` to the customer. Requirements:

| # | Requirement |
|---|---|
| 1 | Staff (VLAN 10) and servers (VLAN 100) browse via R1's link address 203.0.113.2. |
| 2 | Guests (VLAN 30) must appear on the Internet as **203.0.113.22** only, so that abuse reports can be separated from staff traffic. |
| 3 | SRV1 publishes HTTP/HTTPS on 203.0.113.18; administrators reach its SSH from outside on **203.0.113.18:2222** (port 22 must not be exposed). |
| 4 | All network devices share one authenticated time source; R1 must only sync to the ISP and only serve the inside. |
| 5 | Logs from all devices go to SRV1 with local time (CET/CEST), milliseconds and the year, so incidents can be correlated across devices. |

## 3. Required Devices

| Device | Role | GNS3 / EVE-NG / CML image | Packet Tracer model | Qty |
|---|---|---|---|---|
| ISP | Provider, NTP master stratum 3, "Internet" host 198.51.100.10 | Cisco IOSv 15.9 | ISR 4331 | 1 |
| R1 | Edge: NAT, DHCP, NTP, router-on-a-stick | Cisco IOSv 15.9 | ISR 4331 | 1 |
| SW1 | Access switch, NTP and syslog client | Cisco IOSvL2 15.2 | Catalyst 2960 | 1 |
| PC1, PC2 | Staff and guest DHCP clients | VPCS / Alpine (CML) | PC-PT | 2 |
| SRV1 | Web (nginx), SSH, DNS, syslog (rsyslog) | Ubuntu Server 24.04 LTS | Server-PT (HTTP, DNS, SYSLOG services) | 1 |

Licensing and images: IOSv/IOSvL2 are CML reference-platform images (CML-Free maps
them to IOL-XE/IOL-L2 with `tools/cml_lab.py --profile free`); GNS3/EVE-NG need legally
obtained images. Ubuntu Server and VPCS are free. The lab has 6 nodes; CML-Free allows
5 — drop PC2 (guest PAT then cannot be tested). Packet Tracer 8.x (free) runs the NAT
pools, NTP and syslog parts; its support for static PAT with a port change and for
`ntp access-group` is limited, so use an emulator for requirement 3 and Task 6.

## 4. Topology

```mermaid
flowchart LR
    ISP["ISP<br/>Lo0 198.51.100.10<br/>NTP stratum 3<br/>route 203.0.113.16/29 → R1"] -- "Gi0/0 .1 — Gi0/0 .2<br/>203.0.113.0/30 (NAT outside)" --- R1
    R1["R1 Lo0 10.0.0.1<br/>PAT, static PAT, DHCP<br/>NTP stratum 4"] == "Gi0/1 — Gi0/0 trunk<br/>10,30,99,100 native 999" === SW1["SW1 Vlan99 10.0.99.2<br/>NTP stratum 5"]
    SW1 -- "Gi0/1 VLAN 10" --- PC1["PC1 staff<br/>DHCP 10.0.10.11+"]
    SW1 -- "Gi0/2 VLAN 30" --- PC2["PC2 guest<br/>DHCP 10.0.30.11+"]
    SW1 -- "Gi0/3 VLAN 100" --- SRV1["SRV1 10.0.100.10<br/>web/SSH/DNS/syslog<br/>public 203.0.113.18"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | NAT role / description |
|---|---|---|---|---|
| ISP | Gi0/0 | 203.0.113.1/30 | — | Provider edge |
| ISP | Lo0 | 198.51.100.10/32 | — | Internet test host |
| R1 | Gi0/0 | 203.0.113.2/30 | 203.0.113.1 | `ip nat outside`; PAT address for staff/servers |
| R1 | Lo0 | 10.0.0.1/32 | — | NTP/syslog source |
| R1 | Gi0/1.10 | 10.0.10.1/24 | — | USERS, `ip nat inside`, DHCP pool USERS |
| R1 | Gi0/1.30 | 10.0.30.1/24 | — | GUEST, `ip nat inside`, DHCP pool GUEST |
| R1 | Gi0/1.99 | 10.0.99.1/24 | — | MGMT, not translated; NTP server address for SW1 |
| R1 | Gi0/1.100 | 10.0.100.1/24 | — | SERVERS, `ip nat inside` |
| SW1 | Vlan99 | 10.0.99.2/24 | 10.0.99.1 | Management |
| SRV1 | eth0 | 10.0.100.10/24 (static) | 10.0.100.1 | Inside local for 203.0.113.18 |
| PC1 / PC2 | eth0 | DHCP | .1 | Staff / guest |

### Public address plan

| Public address | Use |
|---|---|
| 203.0.113.1 / .2 | ISP / R1 link (PAT for NAT-STAFF) |
| 203.0.113.16/29 | Routed customer block (.17–.22 usable); R1 holds a Null0 route for it |
| 203.0.113.18 | SRV1 static PAT: TCP 80, 443, 2222→22 |
| 203.0.113.22 | Pool GUEST-PUBLIC (PAT for NAT-GUEST) |

### NAT and NTP policy

| Inside source | Translation | Command |
|---|---|---|
| 10.0.10.0/24, 10.0.100.0/24 | 203.0.113.2 + ports | `ip nat inside source list NAT-STAFF interface Gi0/0 overload` |
| 10.0.30.0/24 | 203.0.113.22 + ports | `ip nat inside source list NAT-GUEST pool GUEST-PUBLIC overload` |
| 10.0.100.10 TCP 80/443/22 | 203.0.113.18 TCP 80/443/2222 | `ip nat inside source static tcp ... extendable` |

| NTP device | Stratum | Upstream | Key | Restriction |
|---|---|---|---|---|
| ISP | 3 (`ntp master 3`) | — | 1 | — |
| R1 | 4 | 203.0.113.1 | 1 upstream, 2 inside | `peer` ACL 21 (ISP only), `serve-only` ACL 22 (10.0.0.0/16) |
| SW1 | 5 | 10.0.99.1 | 2 | — |

## 6. VLAN Table

| VLAN | Name | Subnet | Gateway | SW1 ports | NAT |
|---|---|---|---|---|---|
| 10 | USERS | 10.0.10.0/24 | R1 Gi0/1.10 | Gi0/1 | Interface PAT |
| 30 | GUEST | 10.0.30.0/24 | R1 Gi0/1.30 | Gi0/2 | Pool PAT 203.0.113.22 |
| 99 | MGMT | 10.0.99.0/24 | R1 Gi0/1.99 | SVI | None |
| 100 | SERVERS | 10.0.100.0/24 | R1 Gi0/1.100 | Gi0/3 | Interface PAT + static PAT |
| 666 | BLACKHOLE | — | — | Gi1/0–1/3 (shut) | — |
| 999 | NATIVE-UNUSED | — | — | trunk native | — |

## 7. Configuration Files

| Device | Final solution |
|---|---|
| ISP | [configs/final/ISP.cfg](configs/final/ISP.cfg) |
| R1 | [configs/final/R1.cfg](configs/final/R1.cfg) |
| SW1 | [configs/final/SW1.cfg](configs/final/SW1.cfg) |
| SRV1 | Linux commands in Task 7 |

Every `CHANGE_ME_LAB_ONLY` (enable secret, user secret, NTP keys) is replaced at
build time; `tools/gns3_lab.py` prompts for a lab secret. NTP keys must be identical
on both ends of each association. Machine-readable topology: [lab.yaml](lab.yaml).

## 8. Implementation Steps

**Task 1 — Addressing, VLANs and DHCP.** Configure the ROAS subinterfaces, SW1
VLANs and trunk, and the USERS/GUEST pools. PC1 and PC2: `ip dhcp`.

**Task 2 — Mark inside and outside.** `ip nat outside` on Gi0/0; `ip nat inside` on
Gi0/1.10, .30 and .100. Leave Gi0/1.99 untranslated (management never needs the
Internet).

**Task 3 — Staff/server PAT and guest PAT.**

```text
ip access-list standard NAT-STAFF
 permit 10.0.10.0 0.0.0.255
 permit 10.0.100.0 0.0.0.255
ip access-list standard NAT-GUEST
 permit 10.0.30.0 0.0.0.255
ip nat pool GUEST-PUBLIC 203.0.113.22 203.0.113.22 prefix-length 29
ip nat inside source list NAT-STAFF interface GigabitEthernet0/0 overload
ip nat inside source list NAT-GUEST pool GUEST-PUBLIC overload
```

A pool of one address with `overload` is still PAT — thousands of guest sessions
share 203.0.113.22, distinguished by source port.

**Task 4 — Port forwarding.**

```text
ip nat inside source static tcp 10.0.100.10 80 203.0.113.18 80 extendable
ip nat inside source static tcp 10.0.100.10 443 203.0.113.18 443 extendable
ip nat inside source static tcp 10.0.100.10 22 203.0.113.18 2222 extendable
```

`extendable` allows several static entries for the same inside local address
(IOS normally adds it automatically). Only the listed ports are reachable from
outside — unlike one-to-one static NAT in Lab 12-01.

**Task 5 — Routing for the public block.** `ip route 0.0.0.0 0.0.0.0 203.0.113.1`
and `ip route 203.0.113.16 255.255.255.248 Null0`. Without the Null0 route a packet
from the Internet to an unused address such as 203.0.113.20 would follow R1's default
route back to the ISP, which routes it to R1 again — a loop until the TTL expires.

**Task 6 — NTP hierarchy with access control.** Apply the NTP sections of
[R1.cfg](configs/final/R1.cfg) and [SW1.cfg](configs/final/SW1.cfg). Note the two
access groups on R1: `peer` lists the servers R1 may synchronise **to**; `serve-only`
lists the clients R1 answers. Once any `ntp access-group` exists, everything not
listed is refused — forgetting the `peer` entry stops R1's own synchronisation.
Allow several minutes for the hierarchy to converge (`show ntp status`).

**Task 7 — Syslog server on SRV1 (Ubuntu).** Give SRV1 its static address with
netplan, then enable UDP syslog reception and write one file per sending device:

```bash
sudo tee /etc/rsyslog.d/10-network.conf >/dev/null <<'EOF'
module(load="imudp")
input(type="imudp" port="514")
template(name="PerDevice" type="string" string="/var/log/network/%FROMHOST-IP%.log")
if $fromhost-ip startswith "10.0." then {
  action(type="omfile" dynaFile="PerDevice")
  stop
}
EOF
sudo install -d -o syslog -g adm /var/log/network
sudo systemctl restart rsyslog
sudo ss -ulpn | grep ':514'
```

Install `nginx` and `openssh-server` for the port-forwarding tests (`sudo apt install nginx openssh-server`).
On Packet Tracer use Server-PT → Services → SYSLOG.

**Task 8 — Timestamps.** Apply the `clock timezone`, `clock summer-time` and
`service timestamps ... show-timezone year` lines on R1 and SW1, then generate an
event (`shutdown` / `no shutdown` on an unused port of SW1 that you first move out
of BLACKHOLE) and compare the log line on the device and on SRV1.

## 9. Verification

| Command | Device | What it proves |
|---|---|---|
| `show ip nat translations` | R1 | Static PAT entries for 203.0.113.18 always present; dynamic entries with 203.0.113.2 (staff) and 203.0.113.22 (guest) |
| `show ip nat statistics` | R1 | Inside/outside interfaces listed correctly; hits increase |
| PC1 `ping 198.51.100.10`, PC2 `ping 198.51.100.10` | PCs | Both reach the Internet; translations show different inside global addresses |
| `telnet 203.0.113.18 80 /source-interface Loopback0` | ISP | Web server reachable through static PAT |
| `ssh -l <user> -p 2222 203.0.113.18` | ISP | SSH forwarded to SRV1:22; `telnet 203.0.113.18 22` must fail |
| `ping 203.0.113.20` | ISP | Fails quickly; `show ip route 203.0.113.20` on R1 → Null0 |
| `show ntp associations` | R1, SW1 | `*` (sys.peer) on 203.0.113.1 / 10.0.99.1 |
| `show ntp status` | R1, SW1 | Synchronized, stratum 4 / 5 |
| `show ntp associations detail \| include authenticated` | R1, SW1 | The association is authenticated |
| `show logging` | R1, SW1 | `Trap logging: level informational ... Logging to 10.0.100.10`; messages sent counter increases |
| `sudo tail -f /var/log/network/10.0.0.1.log` | SRV1 | R1 messages arrive with CET/CEST timestamps |

## 10. Expected Output

Representative output:

```text
R1# show ip nat translations
Pro Inside global         Inside local          Outside local         Outside global
tcp 203.0.113.18:80       10.0.100.10:80        ---                   ---
tcp 203.0.113.18:443      10.0.100.10:443       ---                   ---
tcp 203.0.113.18:2222     10.0.100.10:22        ---                   ---
icmp 203.0.113.2:1        10.0.10.11:1          198.51.100.10:1       198.51.100.10:1
icmp 203.0.113.22:1       10.0.30.11:1          198.51.100.10:1       198.51.100.10:1
tcp 203.0.113.18:2222     10.0.100.10:22        198.51.100.10:41822   198.51.100.10:41822
```

```text
R1# show ntp associations

  address         ref clock       st   when   poll reach  delay  offset   disp
*~203.0.113.1     127.127.1.1      3     37     64   377  1.204  -0.412  1.951
 * sys.peer, # selected, + candidate, - outlyer, x falseticker, ~ configured

R1# show ntp status
Clock is synchronized, stratum 4, reference is 203.0.113.1
```

```text
SW1# show ntp status
Clock is synchronized, stratum 5, reference is 10.0.99.1
```

Log lines before and after synchronisation (the leading `*` means the clock is not
authoritative; it disappears once NTP has synchronised):

```text
*Dec  9 2026 09:12:03.417 CET: %SYS-5-CONFIG_I: Configured from console by netadmin on console
Dec  9 2026 09:31:44.102 CET: %LINK-3-UPDOWN: Interface GigabitEthernet1/0, changed state to up
```

## 11. Troubleshooting Scenarios

**Fault A — Guest traffic leaves from the staff address**

- *Break it:* R1 `ip access-list standard NAT-STAFF` → `permit 10.0.30.0 0.0.0.255`.
- *Symptoms:* PC2's translations show inside global 203.0.113.2 instead of .22 (or a mix).
- *Diagnose:* `show ip nat translations | include 10.0.30.`; `show access-lists NAT-STAFF NAT-GUEST` match counters.
- *Root cause:* overlapping NAT ACLs — the guest subnet matches both rules; which one wins is not something to rely on.
- *Fix:* remove the guest entry from NAT-STAFF; keep the ACLs mutually exclusive. `clear ip nat translation *` to flush old entries.

**Fault B — Port forwarding works from inside tests but not from the Internet**

- *Break it:* R1 `no ip route 203.0.113.16 255.255.255.248 Null0` **and** on the ISP `no ip route 203.0.113.16 255.255.255.248 203.0.113.2`.
- *Symptoms:* `telnet 203.0.113.18 80` from the ISP fails; `show ip nat translations` on R1 shows no outside hits.
- *Diagnose:* ISP `show ip route 203.0.113.18` → not in table. The provider must route the public block to the customer; NAT on R1 never sees the packet.
- *Fix:* restore the ISP route (and the Null0 discard route on R1).

**Fault C — R1 loses NTP sync after "hardening"**

- *Break it:* R1 `no ntp access-group peer 21`.
- *Symptoms:* after a few poll intervals `show ntp status` shows `Clock is unsynchronized`; SW1 follows; new log lines start with `*` again.
- *Diagnose:* `show running-config | include ntp access-group` — only `serve-only` remains, which does not allow R1 to synchronise to anyone.
- *Fix:* re-add `ntp access-group peer 21`.

**Fault D — SW1 never synchronises**

- *Break it:* SW1 `no ntp server 10.0.99.1 key 2`, `ntp server 10.0.99.1 key 1` (key 1 is not defined or trusted on SW1).
- *Symptoms:* `show ntp associations` on SW1 shows the server but never `*`; `show ntp associations detail` reports the association as not authenticated / insane.
- *Fix:* use a key that is defined, trusted and identical on both ends (`key 2`).

**Fault E — Syslog messages missing on SRV1**

- *Break it:* SW1 `logging trap warnings`.
- *Symptoms:* only severity 0–4 messages reach SRV1: `%LINK-3-UPDOWN` arrives, but `%LINEPROTO-5-UPDOWN` and `%SYS-5-CONFIG_I` are visible in `show logging` on SW1 and missing on SRV1.
- *Diagnose:* `show logging | include Trap` → `level warnings`.
- *Fix:* `logging trap informational`.

## 12. Final Solution

R1 translates staff and servers to its interface address and guests to the
dedicated pool address 203.0.113.22, both with overload; SRV1 is published on
203.0.113.18 with three static PAT entries (80, 443, 2222→22); the routed public
block is protected with a Null0 route. NTP flows ISP (3) → R1 (4) → SW1 (5) with
MD5 keys 1 and 2 and access groups on R1. R1 and SW1 log informational messages to
SRV1 with CET/CEST, millisecond and year timestamps.
Configs: [ISP](configs/final/ISP.cfg) · [R1](configs/final/R1.cfg) · [SW1](configs/final/SW1.cfg).

## 13. Lessons Learned

- One NAT rule per population: separate ACLs (and public addresses) for staff, guests and servers make abuse handling and troubleshooting easy.
- Static PAT exposes only chosen ports and can change them; one-to-one static NAT exposes the whole host.
- A routed public block needs a route at the provider and a Null0 discard route at the customer.
- `ntp access-group peer` controls who you sync **to**; `serve-only` controls who you answer. Adding one without the other can break your own time.
- Without synchronised time and time zones in the timestamps, logs from different devices cannot be correlated — fix NTP before you rely on syslog.
- Syslog severity is a threshold: `logging trap informational` sends levels 0–6.

> **ملاحظة:** الأمر `ntp access-group peer` يحدد الخوادم التي يتزامن معها الراوتر، والأمر `serve-only` يحدد العملاء الذين يخدمهم؛ إضافة أحدهما دون الآخر قد توقف تزامن الراوتر نفسه.

## 14. Cleanup and Reset

1. On R1: `clear ip nat translation *` (static entries remain until removed), and remove the NAT and NTP configuration if the router is reused (`no ip nat inside source ...`, `no ip nat pool GUEST-PUBLIC`, `no ntp server 203.0.113.1`, `no ntp access-group peer 21`, `no ntp access-group serve-only 22`).
2. Full reset: `write erase` and `reload` without saving on ISP, R1 and SW1 (SW1 also `delete flash:vlan.dat`); `clear ip` on the VPCS hosts.
3. SRV1: `sudo rm /etc/rsyslog.d/10-network.conf && sudo systemctl restart rsyslog`, remove `/var/log/network/`, or revert the VM to its pre-lab snapshot.
4. GNS3: delete the project, or rebuild a clean copy with `python3 tools/gns3_lab.py build ccna/12-ip-services-dhcp-dns-nat-ntp/labs/ccna-lab-12-02-multi-subnet-nat-ntp-syslog --replace`. CML: Stop → Wipe → Delete the lab.
