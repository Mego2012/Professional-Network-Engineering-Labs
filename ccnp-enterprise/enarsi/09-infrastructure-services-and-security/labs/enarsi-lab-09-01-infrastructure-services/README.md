# Lab 09-01 — Infrastructure Services and Security

| Item | Value |
|---|---|
| Lab ID | `enarsi-lab-09-01-infrastructure-services` |
| Track / Module | CCNP ENARSI — [09 Infrastructure Services and Security](../../README.md) |
| Level | Fundamentals (lab.yaml `level`) |
| Difficulty | Advanced |
| Estimated time | 180 minutes |
| Platforms | GNS3, EVE-NG, CML (IOSv 15.9(3)M, IOSvL2 15.2, Ubuntu server) |
| Requirements | IOSv, IOSvL2, Ubuntu Server, VPCS/Linux (all free or CML reference images; 7 nodes exceed CML-Free) |
| Exam mapping | ENARSI 300-410 v1.1 — 3.1–3.4, 4.1–4.6 |
| Validation status | Static review — configurations checked by `tools/lint_configs.py`, not executed on an emulator |

**Scope:** Exam — ENARSI 300-410 v1.1 (3.x Infrastructure Security, 4.x Infrastructure Services)

## 1. Objective

- Provide DHCPv4 locally and through a relay, stateless DHCPv6 locally and stateful DHCPv6 through a relay.
- Protect the HQ access VLAN with DHCP snooping, IPv6 RA guard and DHCPv6 guard.
- Apply uRPF strict mode with `allow-default` at the Internet edge and strict mode on the user LAN.
- Authenticate, authorize and account administrator sessions with TACACS+ and a safe local fallback.
- Restrict device access (SSH only, VTY ACL, login blocking, SCP, HTTP disabled) and protect the CPU with CoPP.
- Monitor with SNMPv3 authPriv, syslog with timestamps, NTP, IP SLA (ICMP echo with tracking, UDP jitter) and Flexible NetFlow.

## 2. Scenario

The audit of a mid-sized company found an HQ router that was reachable by Telnet
from anywhere, used SNMPv2c with a default community, and had no logging. You are
asked to rebuild the services layer on R1, extend IPv4/IPv6 address assignment to
the branch behind R2, and harden the HQ access switch against rogue IPv6 routers
and rogue DHCP servers. The management server SRV1 (10.0.100.10) runs a TACACS+
daemon, syslog, an SNMP manager, an NTP server and a NetFlow collector.

## 3. Required Devices

| Device | Role | Image | Qty |
|---|---|---|---|
| ISP | Upstream / SLA target | IOSv 15.9(3)M | 1 |
| R1 | HQ services router | IOSv 15.9(3)M | 1 |
| R2 | Branch router | IOSv 15.9(3)M | 1 |
| SW1 | HQ access switch | IOSvL2 15.2 | 1 |
| SRV1 | Management server | Ubuntu 22.04 with `tacacs+` (tac_plus), `rsyslog`, `snmp`, `nfdump`, `chrony` | 1 |
| PC1, PC2 | Clients | VPCS (IPv4) or a Linux VM (IPv4 + IPv6) | 2 |

> IOSvL2 implements RA guard and DHCPv6 guard only partially; if a command is
> rejected, run the switch part on a Catalyst 9000v / physical switch, where the
> same commands are attached together with a `device-tracking` policy.

## 4. Topology

```mermaid
flowchart LR
    ISP["ISP<br/>203.0.113.1<br/>Lo1 198.51.100.1"] -- "Gi0/0 203.0.113.0/30 Gi0/0" --- R1["R1 services<br/>Lo0 10.0.0.1"]
    R1 -- "Gi0/1 10.0.100.0/24" --- SRV1["SRV1 10.0.100.10<br/>TACACS+ syslog SNMP NTP NetFlow"]
    R1 -- "Gi0/3 10.0.10.0/24 Gi0/0" --- SW1["SW1<br/>RA guard, DHCPv6 guard,<br/>DHCP snooping"]
    SW1 -- "Gi0/1" --- PC1["PC1 HQ"]
    R1 -- "Gi0/2 10.255.12.0/30 Gi0/0" --- R2["R2 branch<br/>DHCPv4/v6 relay"]
    R2 -- "Gi0/1 10.1.10.0/24" --- PC2["PC2 branch"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | IPv6 | Notes |
|---|---|---|---|---|
| ISP | Gi0/0 | 203.0.113.1/30 | — | SLA target |
| R1 | Gi0/0 | 203.0.113.2/30 | — | NAT outside, uRPF rx allow-default, FNF |
| R1 | Gi0/1 | 10.0.100.1/24 | 2001:db8:0:100::1/64 | Server segment, AAA/syslog/SNMP/NTP/FNF source |
| R1 | Gi0/2 | 10.255.12.1/30 | 2001:db8:ffff:12::1/64 | DHCPv6 server for relayed branch |
| R1 | Gi0/3 | 10.0.10.1/24 | 2001:db8:0:10::1/64 | HQ users, O flag, uRPF strict |
| R2 | Gi0/0 | 10.255.12.2/30 | 2001:db8:ffff:12::2/64 | SLA responder |
| R2 | Gi0/1 | 10.1.10.1/24 | 2001:db8:1:10::1/64 | Helper, M flag, DHCPv6 relay, IPv6 filter |
| SW1 | Vlan10 | 10.0.10.2/24 | — | Management |
| SRV1 | eth0 | 10.0.100.10/24 | 2001:db8:0:100::10/64 | Gateway 10.0.100.1 |
| PC1 | eth0 | DHCP (10.0.10.11+) | SLAAC 2001:db8:0:10::/64 + DNS via stateless DHCPv6 | |
| PC2 | eth0 | DHCP (10.1.10.11+) | Stateful DHCPv6 from 2001:db8:1:10::/64 | Gateway from RA |

## 6. VLAN Table

| VLAN | Name | Subnet | Gateway | Ports (SW1) |
|---|---|---|---|---|
| 10 | USERS | 10.0.10.0/24, 2001:db8:0:10::/64 | R1 Gi0/3 | Gi0/0 (uplink, trusted), Gi0/1–2 (hosts) |
| 666 | BLACKHOLE | — | — | Gi0/3 (shutdown) |

## 7. Configuration Files

| Device | Final |
|---|---|
| ISP | [configs/final/ISP.cfg](configs/final/ISP.cfg) |
| R1 | [configs/final/R1.cfg](configs/final/R1.cfg) |
| R2 | [configs/final/R2.cfg](configs/final/R2.cfg) |
| SW1 | [configs/final/SW1.cfg](configs/final/SW1.cfg) |

SRV1 is configured with Linux packages (see Task 1). Metadata: [lab.yaml](lab.yaml).

## 8. Implementation Steps

**Task 1 — Management server.** Install a TACACS+ daemon with a user `netadmin`
(privilege 15) and the shared key you will place on R1, rsyslog listening on UDP 514,
net-snmp tools, nfdump (`nfcapd -p 2055`) and chrony as NTP server. Store keys in the
daemon configuration on the server only — never in this repository.

**Task 2 — Routing baseline.** OSPF area 0 between R1 and R2, IPv6 static routes,
NAT overload on R1 Gi0/0, IP SLA 1 + track 1 + tracked default route,
`default-information originate`.

**Task 3 — DHCPv4.** R1 pools HQ-LAN10 and BR1-LAN10 with excluded addresses. R2:
`ip helper-address 10.255.12.1` on Gi0/1. On SW1 enable DHCP snooping on VLAN 10,
trust Gi0/0 and disable option 82 insertion (`no ip dhcp snooping information option`)
because R1 is an IOS server on the same VLAN and would drop requests carrying option 82 with giaddr 0.

**Task 4 — DHCPv6.** HQ: SLAAC + stateless (`ipv6 nd other-config-flag`, pool with
DNS only, `ipv6 dhcp server HQ-V6-STATELESS` on Gi0/3). Branch: R2 sets the M and O
flags, disables SLAAC for the prefix (`no-autoconfig`) and relays to
2001:db8:ffff:12::1; R1 serves pool BR1-V6-STATEFUL on Gi0/2, the interface on which relayed messages arrive.

**Task 5 — IPv6 first-hop security (SW1).** RA guard policies RA-ROUTER (uplink)
and RA-HOST (access), DHCPv6 guard policies DHCP6-SERVER (uplink) and DHCP6-CLIENT (access).

**Task 6 — AAA and access.** `aaa new-model`, TACACS+ server and group, method
lists VTY-AUTH (TACACS+ then local) and CONSOLE (local only), exec and level-15
command authorization, accounting; VTY: `access-class MGMT-ACL in`, SSH only,
`login block-for`; disable HTTP; enable SCP.

**Task 7 — uRPF and CoPP.** Gi0/0: `ip verify unicast source reachable-via rx allow-default`.
Gi0/3: strict without `allow-default`. Apply PM-COPP to the control plane (routing
monitored, management and ICMP policed, class-default policed).

**Task 8 — Monitoring.** SNMPv3 view/group/user (authPriv) restricted by SNMP-ACL,
traps to SRV1; syslog with timestamps and source interface; NTP; IP SLA 2 UDP
jitter to R2 (`ip sla responder` on R2); Flexible NetFlow FNF-MON on Gi0/0 in/out.

## 9. Verification

| Command | Device | Proves |
|---|---|---|
| `show ip dhcp binding` | R1 | Leases in 10.0.10.0/24 and 10.1.10.0/24 |
| `show ipv6 dhcp binding` | R1 | PC2 IA_NA address from 2001:db8:1:10::/64 |
| `show ipv6 dhcp interface` | R1, R2 | R1 Gi0/2 server pool BR1-V6-STATEFUL, Gi0/3 HQ-V6-STATELESS; R2 Gi0/1 relay destination |
| `show ipv6 interface Gi0/1 \| i hosts use` | R2 | `Hosts use DHCP to obtain routable addresses` and `other configuration` |
| `show ip dhcp snooping binding` | SW1 | PC1 lease learned on Gi0/1 |
| `show ipv6 nd raguard policy RA-HOST` | SW1 | Attached to Gi0/1–2 |
| `show tacacs` / `show aaa servers` | R1 | TAC1 up, successful authentications |
| `show ip interface Gi0/0 \| i verify` | R1 | `IP verify source reachable-via RX, allow default` |
| `show policy-map control-plane` | R1 | Packets in each class |
| `show snmp user` / `show snmp group` | R1 | nmsuser, group NMS-GRP v3 priv |
| `show logging \| i Trap\|host` | R1 | Trap level informational, host 10.0.100.10 |
| `show ip sla statistics` / `show track 1` | R1 | SLA 1 OK, track Up; SLA 2 RTT/jitter values |
| `show flow monitor FNF-MON cache` | R1 | Flows to 198.51.100.1 |
| `show flow exporter statistics` | R1 | Packets sent to 10.0.100.10:2055 |

## 10. Expected Output

```text
R1# show ip sla statistics 1
IPSLAs Latest Operation Statistics
IPSLA operation id: 1
        Latest RTT: 2 milliseconds
Latest operation start time: 10:42:11 UTC Mon Nov 30 2026
Latest operation return code: OK
Number of successes: 87
Number of failures: 0
Operation time to live: Forever

R1# show track 1
Track 1
  IP SLA 1 reachability
  Reachability is Up
    2 changes, last change 00:14:30
  Delay up 30 secs, down 10 secs
  Latest operation return code: OK
  Latest RTT (millisecs) 2
  Tracked by:
    Static IP Routing 0
```

```text
R1# show ipv6 dhcp binding
Client: FE80::5054:FF:FE12:3456
  DUID: 000300015254001234560
  Username : unassigned
  VRF : default
  Interface : GigabitEthernet0/2
  IA NA: IA ID 0x00040001, T1 43200, T2 69120
    Address: 2001:DB8:1:10:8D4C:2E1A:91B7:3F02
            preferred lifetime 86400, valid lifetime 172800
            expires at Dec 02 2026 10:51 AM (172753 seconds)
```

```text
R1# show ip interface GigabitEthernet0/0 | include verify|drops
  IP verify source reachable-via RX, allow default
   0 verification drops
   0 suppressed verification drops
```

```text
R1# show snmp user
User name: nmsuser
Engine ID: 800000090300525400ABCDEF
storage-type: nonvolatile        active
Authentication Protocol: SHA
Privacy Protocol: AES128
Group-name: NMS-GRP
```

```text
R1# show flow monitor FNF-MON cache format table
IPV4 SRC ADDR    IPV4 DST ADDR    TRNS SRC PORT  TRNS DST PORT  INTF INPUT  IP PROT  bytes long  pkts long
===============  ===============  =============  =============  ==========  =======  ==========  =========
203.0.113.2      198.51.100.1                 0           2048  Null              1        5000         50
```

## 11. Troubleshooting Scenarios

| # | Break it | Symptom | Command → evidence | Root cause | Fix |
|---|---|---|---|---|---|
| A | R1: change the TACACS+ key line to a different placeholder | SSH logins rejected even with the local account | `debug tacacs` → `TPLUS: received bad AUTHEN packet: length = ..., expected ...` or server log "bad secret"; `show tacacs` shows failed connections | Key mismatch — the server is reachable but cannot decrypt the request; the local method is not tried because the server did not time out | Match key; test with `test aaa group TAC-GRP netadmin <pw> legacy` |
| B | R1: `aaa authentication login default group TAC-GRP` and remove the CONSOLE list | With SRV1 down, the console rejects everyone | Console prompt loops `% Authentication failed` | No local fallback on console | Keep CONSOLE list `local` |
| C | R1 Gi0/0: `ip verify unicast source reachable-via rx` (no `allow-default`) | All Internet return traffic dropped; SLA 1 fails, default route withdrawn | `show ip interface Gi0/0 \| i drops` → verification drops increasing; `show track 1` Down | Default route ignored by uRPF | Add `allow-default` |
| D | SW1: remove `no ip dhcp snooping information option` | PC1 gets no address | R1 `debug ip dhcp server packet` → `DHCPD: inconsistent relay information` / `relay info option present but giaddr 0.0.0.0` | Snooping inserts option 82; IOS server drops untrusted option 82 | Disable option 82 insertion, or `ip dhcp relay information trust-all` on R1 |
| E | R2: remove `ipv6 nd managed-config-flag` | PC2 has only a link-local address | `show ipv6 interface Gi0/1` → `Hosts use stateless autoconfig for addresses`; prefix has `no-autoconfig` so SLAAC is off too | No M flag → host never sends Solicit | Restore M flag |
| F | R1 Gi0/2: remove `ipv6 dhcp server BR1-V6-STATEFUL` | Relay works, server silent | `debug ipv6 dhcp` on R1 → `DHCPv6 relay message received on Gi0/2 ... no server configured` (or no reply) | No server bound to the interface receiving relay-forw | Re-attach the pool |
| G | Attach a Linux VM to SW1 Gi0/2 running `radvd` advertising 2001:db8:bad::/64 | With RA guard: no effect. Remove the RA-HOST policy and PC1 gains a rogue prefix/default gateway | `show ipv6 nd raguard policy RA-HOST` → drop counters; PC1 `ip -6 route` shows two default routes | Rogue RA | Keep RA guard (`device-role host`) on all access ports |
| H | R1: `snmp-server group NMS-GRP v3 priv` but recreate user with `auth sha` only | NMS polls time out | `show snmp user` → `Privacy Protocol: None`; `debug snmp packets` → `wrong security level` | Group requires priv | Recreate user with `priv aes 128` |
| I | R1: `logging trap warnings` | SRV1 receives no link up/down messages (level 3/5) except errors | `show logging` → `Trap logging: level warnings, ... messages lines logged` | Severity threshold too low | `logging trap informational` |
| J | R2: `no ip sla responder` | SLA 2 fails | `show ip sla statistics 2` → `Latest operation return code: No connection` | No responder on target | Enable responder |
| K | R1: remove `ip flow monitor FNF-MON input/output` from Gi0/0 | Collector empty | `show flow interface Gi0/0` → no monitor; `show flow exporter statistics` → no new packets | Monitor not applied | Reapply to the interface |
| L | R1: `ip access-list standard MGMT-ACL` → replace permit with `permit 10.0.10.0 0.0.0.255` | NMS SSH refused; `%SEC_LOGIN` silent | `show access-lists MGMT-ACL` → `deny any log` matches; log `%SEC-6-IPACCESSLOGNP` | VTY ACL excludes the server subnet | Correct the ACL |

**Ticket A reasoning — FAIL vs ERROR.** The `local` method after `group TAC-GRP`
is tried only when the group returns an *error* (no server reachable, timeout). If
SRV1 is up but rejects or cannot decode the request, the result is final. That is
why administrators are sometimes locked out "although there is a local user".

**Ticket D reasoning.** DHCP snooping on a Catalyst inserts option 82 by default but
leaves giaddr at 0 because it is not a relay. RFC 3046 servers must then either
trust the option or drop the packet; IOS drops it unless told to trust it.

## 12. Final Solution

R1 provides DHCPv4 (two pools), stateless and stateful DHCPv6, TACACS+ AAA with
local fallback and a local-only console list, SSH-only VTY access filtered by
MGMT-ACL, CoPP, uRPF (rx + allow-default at the edge, strict on users), SNMPv3
authPriv, syslog with timestamps, NTP, IP SLA ICMP echo with tracked default route
and UDP jitter to R2, and Flexible NetFlow exporting v9 to SRV1. R2 relays DHCPv4/v6
and filters IPv6 inbound on the LAN; SW1 enforces DHCP snooping, RA guard and DHCPv6
guard. Configs: [ISP](configs/final/ISP.cfg) · [R1](configs/final/R1.cfg) ·
[R2](configs/final/R2.cfg) · [SW1](configs/final/SW1.cfg).

## 13. Lessons Learned

- AAA fallback happens only on server error; always keep a local-only console method list.
- uRPF strict mode ignores the default route unless `allow-default` is set.
- Stateful DHCPv6 needs the M flag; the default gateway always comes from RA.
- DHCP snooping's option 82 can break an IOS DHCP server on the same VLAN.
- SNMPv3 users live outside the running configuration — document how they are created.
- Timestamps + NTP + correct trap level are prerequisites for any log-based troubleshooting.
- IP SLA is only as useful as the track object and route that consume it.

> **ملاحظة:** في DHCPv6 لا يوجد خيار للبوابة الافتراضية؛ يحصل الجهاز عليها دائماً من رسائل Router Advertisement.

## 14. Cleanup and Reset

On SRV1 stop and remove what the lab installed if the VM is reused (`sudo systemctl stop tacacs_plus nfdump`,
delete `/var/cache/nfdump/*` and the lab lines in `/etc/rsyslog.d/`). On R1, release test leases with
`clear ip dhcp binding *` and `clear ipv6 dhcp binding *`, clear SLA and flow statistics
(`clear flow exporter FNF-EXP statistics`), then re-paste `configs/final/` or `write erase` + `reload` every
device. If you locked yourself out while testing AAA, use the console method list CONSOLE (local only) to recover.
Finally stop, wipe and delete the lab in CML (or delete the GNS3/EVE-NG project).
