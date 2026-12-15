# CCNA Objective Mapping Audit

Date: 2026-12-15. Scope: the 66 labs under `ccna/*/labs/*` (modules 01–22).

## Rule applied

A lab was given an extra `objectives` entry only when its README makes the learner **configure, verify or troubleshoot**
that specific blueprint topic, with at least one explicit step (section 8), verification row (section 9) or
troubleshooting scenario (section 11) about it. A term that appears only in theory, a table, a diagram or a
"lessons learned" bullet was not enough, and optional or discussion-only steps were not counted. When in doubt, no
mapping was added. Each CCNA 200-301 v1.1 addition is mirrored to the equivalent CCNA 200-301 v2.0 topic when
`certifications/ccna-200-301-v2.0.yaml` has one and the same evidence applies. A few v2.0 rows only fill in the v2.0
equivalent of a v1.1 mapping the lab already had. No existing mapping was removed, and only `objectives` in `lab.yaml` changed.

The levels used by the 3-lab rule (STYLE-GUIDE section 12) are the labs' existing `level` values; none were changed.
Section numbers (§) refer to the lab README.

Mappings added: **76** (57 v1.1, 19 v2.0) in 29 labs.

The IS-IS labs (module 22, `scope: supplementary`) had no `objectives` before. They are mapped only to
protocol-independent routing-table topics (3.1.x, 3.2.x), the same way the supplementary RIP labs (module 21) already were.

## CCNA 200-301 v1.1

| Lab | Added objective | Evidence |
|---|---|---|
| [ccna-lab-01-01-small-office-network](../../ccna/01-network-fundamentals/labs/ccna-lab-01-01-small-office-network/README.md) | `ccna-200-301-v1.1:1.3.a` | §8 Task 1: cable PC↔SW1 and SW1↔R1 with straight-through copper and R1↔ISP with a crossover ("Copper Straight-Through" / "Copper Cross-Over" in Packet Tracer) |
| [ccna-lab-03-01-mac-learning-port-security](../../ccna/03-ethernet-and-switching/labs/ccna-lab-03-01-mac-learning-port-security/README.md) | `ccna-200-301-v1.1:1.1.b` | §8 Task 2: `clear mac address-table dynamic`, `ping 192.168.30.21`, `show mac address-table dynamic` on SW1/SW2 — the learner watches the Layer 2 switch learn, flood and forward |
| [ccna-lab-03-02-interface-tuning-storm-control](../../ccna/03-ethernet-and-switching/labs/ccna-lab-03-02-interface-tuning-storm-control/README.md) | `ccna-200-301-v1.1:1.13.b` | §11 Fault A: static MAC on the wrong port sends every unicast frame to SRV1 out Gi0/2; diagnose with `show mac address-table address 5254.0000.4010` |
| [ccna-lab-03-02-interface-tuning-storm-control](../../ccna/03-ethernet-and-switching/labs/ccna-lab-03-02-interface-tuning-storm-control/README.md) | `ccna-200-301-v1.1:1.13.c` | §11 Fault C: `mac address-table aging-time 10 vlan 40` causes unknown-unicast flooding; diagnose with `show mac address-table aging-time` / `show mac address-table notification change` |
| [ccna-lab-05-01-vlsm-design](../../ccna/05-subnetting-and-vlsm/labs/ccna-lab-05-01-vlsm-design/README.md) | `ccna-200-301-v1.1:3.1.b` | §8 Task 4 static routes per prefix; §9 `show ip route static` (/25, /26, /27, /32, /22 Null0) and `show ip route 172.16.1.150` → longest match 172.16.1.128/26 |
| [ccna-lab-05-01-vlsm-design](../../ccna/05-subnetting-and-vlsm/labs/ccna-lab-05-01-vlsm-design/README.md) | `ccna-200-301-v1.1:3.1.c` | §8 Task 4 `ip route 172.16.1.0 255.255.255.128 …` (one mask per LAN); §9 `show ip route static` shows /25, /26, /27, /32 and /22 masks |
| [ccna-lab-05-03-readdressing-overlap](../../ccna/05-subnetting-and-vlsm/labs/ccna-lab-05-03-readdressing-overlap/README.md) | `ccna-200-301-v1.1:3.1.b` | §9 `show ip route static` on HQ-R1: one route per site (10.40.4.0/23, 10.40.6.0/24) and the /21 Null0 |
| [ccna-lab-05-03-readdressing-overlap](../../ccna/05-subnetting-and-vlsm/labs/ccna-lab-05-03-readdressing-overlap/README.md) | `ccna-200-301-v1.1:3.1.c` | §11 Fault A: gateway configured with 255.255.255.0 instead of 255.255.254.0; `show ip interface Gi0/0 \| include Internet` and `show ip route 10.40.1.200` |
| [ccna-lab-05-03-readdressing-overlap](../../ccna/05-subnetting-and-vlsm/labs/ccna-lab-05-03-readdressing-overlap/README.md) | `ccna-200-301-v1.1:3.2.a` | §11 Fault A: `show ip route 10.40.1.200` on HQ-R1 matches the /21 Null0 route instead of a connected route, so replies are discarded |
| [ccna-lab-07-03-inter-vlan-fault-hunt](../../ccna/07-inter-vlan-routing/labs/ccna-lab-07-03-inter-vlan-fault-hunt/README.md) | `ccna-200-301-v1.1:1.1.b` | §8 Task 4: `DSW1# show ip interface brief \| include Vlan`, `DSW1# show ip route` — verify the multilayer switch routes between SVIs while ASW2 stays Layer 2 |
| [ccna-lab-07-03-inter-vlan-fault-hunt](../../ccna/07-inter-vlan-routing/labs/ccna-lab-07-03-inter-vlan-fault-hunt/README.md) | `ccna-200-301-v1.1:3.1.d` | §11 Fault 4: R1 `show ip route 10.2.10.0` → `% Subnet not in table`; static route next hop 10.255.0.6 is not on a connected subnet |
| [ccna-lab-08-02-lacp-etherchannel](../../ccna/08-stp-and-etherchannel/labs/ccna-lab-08-02-lacp-etherchannel/README.md) | `ccna-200-301-v1.1:2.5.a` | §8 Task 1: make DSW1 root (priority 24576) and DSW2 backup (28672); §9 ASW1 `show spanning-tree vlan 10` → Po2 Root FWD, Po3 Altn BLK |
| [ccna-lab-09-01-static-floating-routes](../../ccna/09-static-routing/labs/ccna-lab-09-01-static-floating-routes/README.md) | `ccna-200-301-v1.1:3.1.b` | §9 `show ip route 10.0.0.2` → host route /32 chosen over 10.0.0.0/16 and 0.0.0.0/0 |
| [ccna-lab-09-01-static-floating-routes](../../ccna/09-static-routing/labs/ccna-lab-09-01-static-floating-routes/README.md) | `ccna-200-301-v1.1:3.1.c` | §8 Task 3 `ip route 10.0.0.0 255.255.0.0 …` / `ip route 10.0.0.2 255.255.255.255 …`; §9 `show ip route 10.0.0.2` compares /32, /16 and /0 |
| [ccna-lab-09-01-static-floating-routes](../../ccna/09-static-routing/labs/ccna-lab-09-01-static-floating-routes/README.md) | `ccna-200-301-v1.1:3.1.d` | §9 `show ip route 10.0.10.12` → matches 10.0.0.0/16 via 10.255.1.2; after failover `trace 198.51.100.1` second hop becomes 10.255.2.2 |
| [ccna-lab-09-02-multisite-summary-routes](../../ccna/09-static-routing/labs/ccna-lab-09-02-multisite-summary-routes/README.md) | `ccna-200-301-v1.1:3.1.d` | §9 `show ip route 10.1.20.5` → 10.1.0.0/16 via 10.255.1.2; §11 Fault D `show ip route 10.2.10.1` on HQ-R1 shows the wrong next hop |
| [ccna-lab-09-03-static-failover-troubleshooting](../../ccna/09-static-routing/labs/ccna-lab-09-03-static-failover-troubleshooting/README.md) | `ccna-200-301-v1.1:3.1.b` | §8 Task 2 "Read the routing tables, prefix by prefix": `show ip route 10.0.10.12`, `show ip cef 10.0.10.12`, `show ipv6 route 2001:db8:1:10::` |
| [ccna-lab-10-02-ospf-p2p-and-ospfv3](../../ccna/10-ospf/labs/ccna-lab-10-02-ospf-p2p-and-ospfv3/README.md) | `ccna-200-301-v1.1:3.1.f` | §8 Task 2 `auto-cost reference-bandwidth 10000`; §9 `show ip route ospf` → remote LANs `[110/20]`, loopbacks `[110/11]` |
| [ccna-lab-10-02-ospf-p2p-and-ospfv3](../../ccna/10-ospf/labs/ccna-lab-10-02-ospf-p2p-and-ospfv3/README.md) | `ccna-200-301-v1.1:3.2.c` | §9 `show ip ospf interface brief` (cost 10) and `show ip route ospf` `[110/20]` — OSPF cost selects the installed path |
| [ccna-lab-10-03-ospf-troubleshooting](../../ccna/10-ospf/labs/ccna-lab-10-03-ospf-troubleshooting/README.md) | `ccna-200-301-v1.1:3.1.a` | §9 `show ip route ospf \| include 0.0.0.0` → `O*E2 0.0.0.0/0 [110/1]`; R1 `show ip route static` → `S* 0.0.0.0/0` |
| [ccna-lab-11-01-wlc-wlan-wpa2-wpa3](../../ccna/11-wireless-networking/labs/ccna-lab-11-01-wlc-wlan-wpa2-wpa3/README.md) | `ccna-200-301-v1.1:1.1.d` | §8 Task 6 AP join; §9 WLC `show ap summary` → AP1 and AP2 joined, mode Local |
| [ccna-lab-11-01-wlc-wlan-wpa2-wpa3](../../ccna/11-wireless-networking/labs/ccna-lab-11-01-wlc-wlan-wpa2-wpa3/README.md) | `ccna-200-301-v1.1:1.1.e` | §8 Task 2 WLC initial setup (management interface VLAN 99, virtual interface) and Task 3 dynamic interfaces (`config interface create users 10`) |
| [ccna-lab-11-01-wlc-wlan-wpa2-wpa3](../../ccna/11-wireless-networking/labs/ccna-lab-11-01-wlc-wlan-wpa2-wpa3/README.md) | `ccna-200-301-v1.1:1.1.h` | §9 SW1 `show power inline` → APs draw power (class and watts) on the PoE access ports |
| [ccna-lab-11-02-campus-wlc-integration](../../ccna/11-wireless-networking/labs/ccna-lab-11-02-campus-wlc-integration/README.md) | `ccna-200-301-v1.1:1.1.d` | §8 Task 8 "Confirm all three APs joined"; §9 `show ap summary` (AP1/AP2 local, AP3 FlexConnect) and `show ap config general AP3` |
| [ccna-lab-11-02-campus-wlc-integration](../../ccna/11-wireless-networking/labs/ccna-lab-11-02-campus-wlc-integration/README.md) | `ccna-200-301-v1.1:1.1.e` | §8 Task 2 WLC initial setup, Task 3 LAG (`config lag enable`), Task 4 dynamic interfaces; §9 `show lag summary` |
| [ccna-lab-11-02-campus-wlc-integration](../../ccna/11-wireless-networking/labs/ccna-lab-11-02-campus-wlc-integration/README.md) | `ccna-200-301-v1.1:1.11.b` | §8 WLAN table: create SSIDs CORP and GUEST; Task 6 AP groups map CORP to users-f1/users-f2; §9 `show wlan apgroups` |
| [ccna-lab-11-02-campus-wlc-integration](../../ccna/11-wireless-networking/labs/ccna-lab-11-02-campus-wlc-integration/README.md) | `ccna-200-301-v1.1:1.11.d` | §8 WLAN table: Security → Layer 2 = WPA2, AES, AKM PSK for CORP and GUEST |
| [ccna-lab-11-02-campus-wlc-integration](../../ccna/11-wireless-networking/labs/ccna-lab-11-02-campus-wlc-integration/README.md) | `ccna-200-301-v1.1:5.9` | §8 WLAN table: configure WPA2 (AES, PSK) on CORP and GUEST in the WLC GUI |
| [ccna-lab-11-03-wireless-troubleshooting](../../ccna/11-wireless-networking/labs/ccna-lab-11-03-wireless-troubleshooting/README.md) | `ccna-200-301-v1.1:1.1.d` | §8 diagnostic table "AP joins": WLC `show ap summary`, `show ap join stats summary all`; §9 `show ap summary` → AP1, AP2 and AP3 joined |
| [ccna-lab-11-03-wireless-troubleshooting](../../ccna/11-wireless-networking/labs/ccna-lab-11-03-wireless-troubleshooting/README.md) | `ccna-200-301-v1.1:1.1.e` | §8 Task 1 build the WLC (LAG, dynamic interfaces, AP groups, NTP `config time ntp server 1 10.0.0.1`) and Task 2 RADIUS server on the WLC; §9 `show time`, `show radius summary` |
| [ccna-lab-11-03-wireless-troubleshooting](../../ccna/11-wireless-networking/labs/ccna-lab-11-03-wireless-troubleshooting/README.md) | `ccna-200-301-v1.1:1.1.h` | §8 diagnostic table "AP has link and power": `show interfaces status`, `show power inline` |
| [ccna-lab-11-03-wireless-troubleshooting](../../ccna/11-wireless-networking/labs/ccna-lab-11-03-wireless-troubleshooting/README.md) | `ccna-200-301-v1.1:1.11.b` | §8 Task 2 reconfigure WLAN/SSID CORP for 802.1X; §9 `show wlan apgroups` → FLOOR2 maps CORP → users-f2 |
| [ccna-lab-11-03-wireless-troubleshooting](../../ccna/11-wireless-networking/labs/ccna-lab-11-03-wireless-troubleshooting/README.md) | `ccna-200-301-v1.1:1.11.d` | §8 Task 2 step 3: WLAN CORP → Security → Layer 2 = WPA2, AES, AKM 802.1X; §9 `show client detail <mac>` → Policy RSN |
| [ccna-lab-13-02-mgmt-plane-dmz-acls](../../ccna/13-access-control-lists/labs/ccna-lab-13-02-mgmt-plane-dmz-acls/README.md) | `ccna-200-301-v1.1:1.7` | §8 Task 3 EDGE-IN lines 10–60 drop RFC 1918 sources; §9 test 4 ISP `ping 203.0.113.10 source Loopback99` (10.0.10.99) fails with `denied ... 10.0.10.99` |
| [ccna-lab-14-01-l2-security-device-hardening](../../ccna/14-network-security-fundamentals/labs/ccna-lab-14-01-l2-security-device-hardening/README.md) | `ccna-200-301-v1.1:5.1` | §2 audit findings (threats) mapped to controls; §9 ROGUE runs `arpspoof -i eth0 -t 10.0.10.100 10.0.10.1` and a rogue DHCP server — DAI/DHCP snooping mitigate the exploit |
| [ccna-lab-14-01-l2-security-device-hardening](../../ccna/14-network-security-fundamentals/labs/ccna-lab-14-01-l2-security-device-hardening/README.md) | `ccna-200-301-v1.1:5.8` | §8 Task 3: `aaa new-model`, `aaa authentication login default local`, `aaa authorization exec default local` |
| [ccna-lab-14-02-aaa-radius-8021x](../../ccna/14-network-security-fundamentals/labs/ccna-lab-14-02-aaa-radius-8021x/README.md) | `ccna-200-301-v1.1:5.4` | §8 Task 6: `security passwords min-length 12`, `login block-for 120 attempts 5 within 60`, `login on-failure log` |
| [ccna-lab-20-01-initial-router-setup](../../ccna/20-router-fundamentals/labs/ccna-lab-20-01-initial-router-setup/README.md) | `ccna-200-301-v1.1:2.8` | §8 `line con 0` / `line vty 0 4` with `login local`, `transport input ssh`, `no ip http server`, `no ip http secure-server`; §9 `ssh -l netadmin 10.0.0.2` works, `telnet 10.0.0.2` is refused |
| [ccna-lab-20-03-boot-and-recovery-faults](../../ccna/20-router-fundamentals/labs/ccna-lab-20-03-boot-and-recovery-faults/README.md) | `ccna-200-301-v1.1:2.8` | §8 Task 7: `ssh -l netadmin 10.0.0.2` and `telnet 10.0.0.2`, `show ip ssh`, `show running-config \| section line vty`; §11 Fault 5 Telnet instead of SSH |
| [ccna-lab-21-01-ripv2-basics](../../ccna/21-rip-ripv2-ripng/labs/ccna-lab-21-01-ripv2-basics/README.md) | `ccna-200-301-v1.1:3.1.b` | §8 Task 4: `show ip route rip` — identify for each route the code, prefix/mask, [AD/metric], next hop |
| [ccna-lab-21-01-ripv2-basics](../../ccna/21-rip-ripv2-ripng/labs/ccna-lab-21-01-ripv2-basics/README.md) | `ccna-200-301-v1.1:3.1.c` | §8 Task 4: `show ip route rip` — identify prefix/mask of each route |
| [ccna-lab-21-01-ripv2-basics](../../ccna/21-rip-ripv2-ripng/labs/ccna-lab-21-01-ripv2-basics/README.md) | `ccna-200-301-v1.1:3.1.d` | §8 Task 4: identify the next hop of each route and the prefix with two equal-cost next hops; §9 `show ip route 10.0.30.0` → next hop 10.255.13.2 |
| [ccna-lab-21-01-ripv2-basics](../../ccna/21-rip-ripv2-ripng/labs/ccna-lab-21-01-ripv2-basics/README.md) | `ccna-200-301-v1.1:3.2.c` | §8 Task 5 "Hop count beats bandwidth": `show ip route 10.0.30.0` and `traceroute 10.0.30.10` — the one-hop 10 Mb/s path wins |
| [ccna-lab-21-02-ripv2-auth-default-ripng](../../ccna/21-rip-ripv2-ripng/labs/ccna-lab-21-02-ripv2-auth-default-ripng/README.md) | `ccna-200-301-v1.1:1.9.c` | §9 `show ipv6 rip RIPNG` → UDP port 521, multicast group FF02::9 |
| [ccna-lab-21-02-ripv2-auth-default-ripng](../../ccna/21-rip-ripv2-ripng/labs/ccna-lab-21-02-ripv2-auth-default-ripng/README.md) | `ccna-200-301-v1.1:3.1.b` | §9 R2 `show ip route rip` → `R 10.3.10.0/23`, no 10.3.10.0/24 or 10.3.11.0/24 (summary prefix) |
| [ccna-lab-21-02-ripv2-auth-default-ripng](../../ccna/21-rip-ripv2-ripng/labs/ccna-lab-21-02-ripv2-auth-default-ripng/README.md) | `ccna-200-301-v1.1:3.1.c` | §8 Task 5 manual summarization; §10 `show ip route 10.3.10.0 255.255.254.0` |
| [ccna-lab-21-03-rip-troubleshooting](../../ccna/21-rip-ripv2-ripng/labs/ccna-lab-21-03-rip-troubleshooting/README.md) | `ccna-200-301-v1.1:3.2.c` | §8 Task 7 compare `show ip route rip` metrics with the expected hop count; §11 Fault 5 `offset-list 0 in 14` pushes routes to 16 (inaccessible) |
| [ccna-lab-22-01-single-area-isis](../../ccna/22-is-is/labs/ccna-lab-22-01-single-area-isis/README.md) | `ccna-200-301-v1.1:3.1.a` | §8 Task 9 `show ip route isis` — routes appear as `i L2` |
| [ccna-lab-22-01-single-area-isis](../../ccna/22-is-is/labs/ccna-lab-22-01-single-area-isis/README.md) | `ccna-200-301-v1.1:3.1.d` | §8 Task 9: on R4 the R2–R3 link 10.255.23.0/30 has two equal-cost next hops |
| [ccna-lab-22-01-single-area-isis](../../ccna/22-is-is/labs/ccna-lab-22-01-single-area-isis/README.md) | `ccna-200-301-v1.1:3.1.e` | §8 Task 9: routes appear as `i L2` with AD 115 |
| [ccna-lab-22-01-single-area-isis](../../ccna/22-is-is/labs/ccna-lab-22-01-single-area-isis/README.md) | `ccna-200-301-v1.1:3.1.f` | §9 `show ip route isis` → `[115/20]` and `[115/30]`; `show isis topology` → metrics 10/20 |
| [ccna-lab-22-02-multi-area-isis-ipv6](../../ccna/22-is-is/labs/ccna-lab-22-02-multi-area-isis-ipv6/README.md) | `ccna-200-301-v1.1:3.1.a` | §9 `show ip route isis` → `i*L1 0.0.0.0/0`, `i ia 10.0.50.0/24`; `show ipv6 route isis` → `I1`, `I2` codes |
| [ccna-lab-22-02-multi-area-isis-ipv6](../../ccna/22-is-is/labs/ccna-lab-22-02-multi-area-isis-ipv6/README.md) | `ccna-200-301-v1.1:3.1.f` | §9 R1 `i ia 10.0.50.0/24 [115/40]` via R2 only; R4 branch prefixes via R2 (metric 30), not via R3 |
| [ccna-lab-22-02-multi-area-isis-ipv6](../../ccna/22-is-is/labs/ccna-lab-22-02-multi-area-isis-ipv6/README.md) | `ccna-200-301-v1.1:3.1.g` | §8 Task 4 "Observe the attached bit and the default route": `show ip route isis` → `i*L1 0.0.0.0/0` via R2 and R3, Gateway of last resort |
| [ccna-lab-22-02-multi-area-isis-ipv6](../../ccna/22-is-is/labs/ccna-lab-22-02-multi-area-isis-ipv6/README.md) | `ccna-200-301-v1.1:3.2.a` | §11 Fault A: leaked 10.0.50.0/24 is more specific than the ATT default, so all server traffic follows it; `show ip route 10.0.50.0` on R1 |
| [ccna-lab-22-02-multi-area-isis-ipv6](../../ccna/22-is-is/labs/ccna-lab-22-02-multi-area-isis-ipv6/README.md) | `ccna-200-301-v1.1:3.2.c` | §8 Task 3 `isis metric 100 level-2` makes the backup link worse; §9 R4 `show ip route isis` → via R2 (metric 30), not via R3 |
| [ccna-lab-22-03-isis-troubleshooting](../../ccna/22-is-is/labs/ccna-lab-22-03-isis-troubleshooting/README.md) | `ccna-200-301-v1.1:3.1.a` | §9 `show ip route isis` → `i*L1 0.0.0.0/0` on R1/R5 and both LANs as `i L2 [115/30]` on R3 |

## CCNA 200-301 v2.0

| Lab | Added objective | Evidence |
|---|---|---|
| [ccna-lab-05-01-vlsm-design](../../ccna/05-subnetting-and-vlsm/labs/ccna-lab-05-01-vlsm-design/README.md) | `ccna-200-301-v2.0:3.1` | Same evidence as v1.1 3.1.b/3.1.c (§9 `show ip route 172.16.1.150` → prefix/mask and next hop 172.16.1.230) |
| [ccna-lab-05-03-readdressing-overlap](../../ccna/05-subnetting-and-vlsm/labs/ccna-lab-05-03-readdressing-overlap/README.md) | `ccna-200-301-v2.0:3.1` | Same evidence as v1.1 3.1.b/3.1.c/3.2.a (§11 Fault A `show ip route 10.40.1.200`) |
| [ccna-lab-07-02-multilayer-switch-svi](../../ccna/07-inter-vlan-routing/labs/ccna-lab-07-02-multilayer-switch-svi/README.md) | `ccna-200-301-v2.0:3.1` | Equivalent of existing v1.1 3.1.g: §9 DSW1 `show ip route` → `S*` default via 10.255.0.1, "Gateway of last resort is 10.255.0.1" |
| [ccna-lab-07-03-inter-vlan-fault-hunt](../../ccna/07-inter-vlan-routing/labs/ccna-lab-07-03-inter-vlan-fault-hunt/README.md) | `ccna-200-301-v2.0:2.1.b` | Equivalent of existing v1.1 2.2.a/2.2.b: §11 Fault 3 — ASW2 `show interfaces trunk` shows allowed 40,99 (VLAN 10 missing) |
| [ccna-lab-07-03-inter-vlan-fault-hunt](../../ccna/07-inter-vlan-routing/labs/ccna-lab-07-03-inter-vlan-fault-hunt/README.md) | `ccna-200-301-v2.0:3.1` | Same evidence as v1.1 3.1.d (§11 Fault 4, next hop of `ip route 10.2.0.0 255.255.0.0`) |
| [ccna-lab-08-02-lacp-etherchannel](../../ccna/08-stp-and-etherchannel/labs/ccna-lab-08-02-lacp-etherchannel/README.md) | `ccna-200-301-v2.0:2.5.a` | Same evidence as v1.1 2.5.a |
| [ccna-lab-10-02-ospf-p2p-and-ospfv3](../../ccna/10-ospf/labs/ccna-lab-10-02-ospf-p2p-and-ospfv3/README.md) | `ccna-200-301-v2.0:3.1` | Same evidence as v1.1 3.1.f (§9 `show ip route ospf`, `show ipv6 route ospf` → `O 2001:db8:0:30::/64 [110/20] via FE80::3`) |
| [ccna-lab-11-02-campus-wlc-integration](../../ccna/11-wireless-networking/labs/ccna-lab-11-02-campus-wlc-integration/README.md) | `ccna-200-301-v2.0:1.5.c` | Same evidence as v1.1 1.11.d / 5.9 |
| [ccna-lab-16-01-multi-fault-troubleshooting](../../ccna/16-network-troubleshooting/labs/ccna-lab-16-01-multi-fault-troubleshooting/README.md) | `ccna-200-301-v2.0:2.1.b` | Equivalent of existing v1.1 2.2.a: §8 Task 3 `show interfaces trunk`; §11 Fault 3 VLAN 20 not allowed on the trunk (`switchport trunk allowed vlan add 20`) |
| [ccna-lab-20-01-initial-router-setup](../../ccna/20-router-fundamentals/labs/ccna-lab-20-01-initial-router-setup/README.md) | `ccna-200-301-v2.0:2.3` | Equivalent of existing v1.1 2.3: §8 Task 7 `lldp run`; §9 `show cdp neighbors` / `show lldp neighbors` → "cabling matches the design" |
| [ccna-lab-20-01-initial-router-setup](../../ccna/20-router-fundamentals/labs/ccna-lab-20-01-initial-router-setup/README.md) | `ccna-200-301-v2.0:4.1` | Equivalent of existing v1.1 5.3: §8 `username netadmin privilege 15 algorithm-type scrypt secret …`, `login local`; §9 `ssh -l netadmin 10.0.0.2`, `show users` |
| [ccna-lab-20-02-config-backup-restore-rollback](../../ccna/20-router-fundamentals/labs/ccna-lab-20-02-config-backup-restore-rollback/README.md) | `ccna-200-301-v2.0:4.2` | Equivalent of existing v1.1 4.9 (SCP part): §8 Task 4 `copy running-config scp://backup@10.0.100.10/R2-confg-scp`, Task 5 `scp -O netadmin@10.0.100.1:flash0:R1-pull.cfg` |
| [ccna-lab-20-03-boot-and-recovery-faults](../../ccna/20-router-fundamentals/labs/ccna-lab-20-03-boot-and-recovery-faults/README.md) | `ccna-200-301-v2.0:2.3` | Equivalent of existing v1.1 2.3: §8 `show cdp neighbors` / `show lldp neighbors`; §11 cable found on R2 Gi0/0 by CDP |
| [ccna-lab-21-01-ripv2-basics](../../ccna/21-rip-ripv2-ripng/labs/ccna-lab-21-01-ripv2-basics/README.md) | `ccna-200-301-v2.0:3.1` | Equivalent of existing v1.1 3.1.a/3.1.e/3.1.f and the additions above (§8 Task 4 `show ip route rip`) |
| [ccna-lab-21-02-ripv2-auth-default-ripng](../../ccna/21-rip-ripv2-ripng/labs/ccna-lab-21-02-ripv2-auth-default-ripng/README.md) | `ccna-200-301-v2.0:3.1` | Equivalent of existing v1.1 3.1.a/3.1.g: §9 `show ip route \| include Gateway` on R3, `R* 0.0.0.0/0 [120/1]` |
| [ccna-lab-21-03-rip-troubleshooting](../../ccna/21-rip-ripv2-ripng/labs/ccna-lab-21-03-rip-troubleshooting/README.md) | `ccna-200-301-v2.0:3.1` | Equivalent of existing v1.1 3.1.f: §8 Task 2 list each prefix with its metric; §9 `show ip route rip` on R1/R2/R4 |
| [ccna-lab-22-01-single-area-isis](../../ccna/22-is-is/labs/ccna-lab-22-01-single-area-isis/README.md) | `ccna-200-301-v2.0:3.1` | Same evidence as v1.1 3.1.a/d/e/f (§8 Task 9 `show ip route isis`) |
| [ccna-lab-22-02-multi-area-isis-ipv6](../../ccna/22-is-is/labs/ccna-lab-22-02-multi-area-isis-ipv6/README.md) | `ccna-200-301-v2.0:3.1` | Same evidence as v1.1 3.1.a/f/g and 3.2.a (§9 `show ip route isis`, §11 Fault A) |
| [ccna-lab-22-03-isis-troubleshooting](../../ccna/22-is-is/labs/ccna-lab-22-03-isis-troubleshooting/README.md) | `ccna-200-301-v2.0:3.1` | Same evidence as v1.1 3.1.a (§8 Task 1 baseline `show ip route isis`, §9) |

## Mappings added per topic

| Certification | Topic | Labs added |
|---|---|---|
| v1.1 | 1.1.b | 2 |
| v1.1 | 1.1.d | 3 |
| v1.1 | 1.1.e | 3 |
| v1.1 | 1.1.h | 2 |
| v1.1 | 1.3.a | 1 |
| v1.1 | 1.7 | 1 |
| v1.1 | 1.9.c | 1 |
| v1.1 | 1.11.b | 2 |
| v1.1 | 1.11.d | 2 |
| v1.1 | 1.13.b | 1 |
| v1.1 | 1.13.c | 1 |
| v1.1 | 2.5.a | 1 |
| v1.1 | 2.8 | 2 |
| v1.1 | 3.1.a | 4 |
| v1.1 | 3.1.b | 6 |
| v1.1 | 3.1.c | 5 |
| v1.1 | 3.1.d | 5 |
| v1.1 | 3.1.e | 1 |
| v1.1 | 3.1.f | 3 |
| v1.1 | 3.1.g | 1 |
| v1.1 | 3.2.a | 2 |
| v1.1 | 3.2.c | 4 |
| v1.1 | 5.1 | 1 |
| v1.1 | 5.4 | 1 |
| v1.1 | 5.8 | 1 |
| v1.1 | 5.9 | 1 |
| v2.0 | 1.5.c | 1 |
| v2.0 | 2.1.b | 2 |
| v2.0 | 2.3 | 2 |
| v2.0 | 2.5.a | 1 |
| v2.0 | 3.1 | 11 |
| v2.0 | 4.1 | 1 |
| v2.0 | 4.2 | 1 |

## Considered and rejected (too weak)

| Lab | Topic | Why it was not added |
|---|---|---|
| ccna-lab-03-02-interface-tuning-storm-control | v1.1 4.4 SNMP | `snmp-server enable traps mac-notification change` is an optional suggestion in a note, not a step or a test |
| ccna-lab-13-03-acl-fault-hunt | v1.1 1.5 TCP vs UDP | Fault 3 is about source vs destination port (`eq domain` on the wrong side), not a TCP/UDP comparison |
| ccna-lab-02-03-layered-path-isolation | v1.1 1.5 TCP vs UDP | The ACL fault is TCP 8080 vs 80, a port error, not TCP vs UDP |
| ccna-lab-06-01-vlans-trunking, ccna-lab-06-03-multi-switch-vlan-fault-hunt | v1.1 2.1.b Default VLAN | VLAN 1 only appears in expected output or as a side effect of a DTP/native-VLAN fault |
| ccna-lab-03-01-mac-learning-port-security | v1.1 2.1.b Default VLAN | Hosts and the `Vlan1` SVI sit in VLAN 1, but no step asks about the default VLAN itself |
| ccna-lab-03-03-errdisable-mac-flapping | v1.1 1.13.c Frame flooding | "A hub cabled twice is a broadcast storm" is an explanation; flooding is not observed or measured |
| ccna-lab-03-03-errdisable-mac-flapping | v1.1 1.3.b Shared media | HUB1 is emulated by an unmanaged switch; no step examines shared-media behaviour |
| ccna-lab-10-03-ospf-troubleshooting | v1.1 3.4.d Router ID | Router IDs appear only in the addressing table and diagram; no step or fault involves them |
| ccna-lab-04-02-ipv6-dhcpv6-static-routing | v1.1 1.9.c Multicast | `ff02::1:2` is only seen in an optional packet capture (Task 6) |
| ccna-lab-04-02/04-03 | v1.1 1.9.d EUI-64 | "EUI-64 or random" appears only in the addressing table |
| ccna-lab-11-01/02/03 | v1.1 1.11.a channels, 1.11.c RF | No step selects channels or reads RF data (emulators cannot model RF) |
| ccna-lab-11-03-wireless-troubleshooting | v1.1 5.10 WPA2-PSK in the GUI | The lab converts CORP to 802.1X; the PSK GUEST WLAN is only rebuilt "as in Lab 11-02" |
| ccna-lab-11-02-campus-wlc-integration | v1.1 1.7 Private addressing | The GUEST-IN deny of 10.0.0.0/8 is an isolation ACL; 13-02 gives the stronger RFC 1918 evidence |
| ccna-lab-11-02-campus-wlc-integration | v1.1 2.4 EtherChannel (LACP) | The WLC LAG uses `channel-group 1 mode on` (static), not LACP |
| ccna-lab-15-03, ccna-lab-20-03 | v1.1 5.4 Password policy / 4.9 TFTP | Password recovery is not policy; TFTP appears only in the topology or in `show ip interface brief` output |
| ccna-lab-16-03-tools-sla-ticketing | v1.1 3.3.d Floating static | Fault 3 only advises making a backup static floating; nothing is configured |
| ccna-lab-17-01/02/03 | v1.1 6.1–6.4 | No step compares controller-based networking, APIs north/south, or AI; 17-03 mentions Ansible only as an alternative (no v2.0 5.5) |
| routing labs (07-01, 09-02, …) | v1.1 1.1.a Routers | Mapping every routing lab to "role of routers" would inflate coverage; left to the router-fundamentals labs |
| ccna-lab-07-01-router-on-a-stick | v2.0 1.4 | IPv6 is configured but not troubleshot, which the v2.0 wording requires |
