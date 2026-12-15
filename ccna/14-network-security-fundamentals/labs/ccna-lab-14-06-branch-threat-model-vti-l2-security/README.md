# Lab 14-06 — Branch Threat Model: IKEv2 VTI Tunnel, Layer 2 Security and a Branch Security Program

| Item | Value |
|---|---|
| Lab ID | `ccna-lab-14-06-branch-threat-model-vti-l2-security` |
| Track / Module | CCNA — [14 Network Security Fundamentals](../../README.md) |
| Level | 2 Intermediate — threat-driven design and verification across WAN, LAN and people |
| Difficulty | Intermediate |
| Estimated time | 180 minutes |
| Platforms | GNS3, EVE-NG, CML |
| Requirements | IOSv 15.9 (×3) + IOSvL2 15.2 (CML reference images; CML-Free uses IOL-XE/IOL-L2), Ubuntu/Alpine hosts with `dnsmasq`, `dsniff`, `rsyslog` (free), Wireshark (free); 8 nodes — exceeds CML-Free, see section 3 |
| Exam mapping | CCNA 200-301 v1.1 — 5.1, 5.2, 5.5, 5.7 |
| Validation status | Static review — not executed on an emulator |

## 1. Objective

- Build a **threat register** for a branch office: for each asset, name the threat, the vulnerability, a concrete
  exploit and the mitigation — then prove each mitigation by running the exploit against it.
- Replace a crypto-map VPN with a **route-based IPsec VPN**: IKEv2 proposal/policy/keyring/profile, IPsec profile and
  a static **virtual tunnel interface** (VTI) carrying OSPF.
- Configure and verify **DHCP snooping** (including option 82 with an IOS DHCP server), **Dynamic ARP Inspection**
  (with an ARP ACL for a static printer) and **port security** on the branch switch, with err-disable recovery.
- Write the branch addendum to the security program (awareness, training, physical access) and implement its
  network supports: a trained "remote hands" role at privilege level 5 and security events sent to HQ by syslog.

## 2. Scenario

The company from Lab 14-05 opens a sales branch (BR1) with eight staff and **no on-site IT**. The previous branch was
compromised twice: a staff member plugged in a home router "to get better Wi-Fi" (rogue DHCP), and a contractor ran an
ARP-spoofing tool in the meeting room. HQ also wants OSPF between the sites, which the crypto-map design of Lab 14-05
cannot carry. You must design, implement and *prove* the branch security baseline before the branch opens.

| # | Requirement |
|---|---|
| R1 | Branch ↔ HQ traffic encrypted (IKEv2, AES-256, SHA-256, DH 14, PFS); routes exchanged with OSPF through the tunnel |
| R2 | Internet traffic leaves locally with PAT; tunnel traffic is never NATed |
| R3 | Only BR1-R1 may answer DHCP; only legitimate IP/MAC pairs may send ARP; at most two MACs per desk port |
| R4 | Every Layer 2 security event reaches the HQ syslog server (10.0.100.10) |
| R5 | A trained branch employee can re-enable a desk port after HQ approval, but cannot change anything else |
| R6 | A threat register and a branch security program addendum with acceptance tests exist and pass |

## 3. Required Devices

| Device | Role | GNS3 / EVE-NG / CML image | Qty |
|---|---|---|---|
| HQ-R1 | HQ edge, VTI peer, OSPF, PAT | Cisco IOSv 15.9 (CML-Free: IOL-XE) | 1 |
| ISP | Simulated provider | Cisco IOSv 15.9 (CML-Free: IOL-XE) | 1 |
| BR1-R1 | Branch edge, VTI peer, DHCP server, PAT | Cisco IOSv 15.9 (CML-Free: IOL-XE) | 1 |
| BR1-SW1 | Branch access switch, Layer 2 security | Cisco IOSvL2 15.2 (CML-Free: IOL-L2) | 1 |
| SRV-HQ | Syslog collector 10.0.100.10 | Ubuntu 22.04/24.04 or Alpine with `rsyslog` | 1 |
| BR1-PC1 | Branch user, DHCP | Alpine or Ubuntu (`udhcpc`/`dhclient`) | 1 |
| BR1-PRN | Static-IP printer 10.1.10.50, MAC 5254.00aa.0050 | Alpine Linux (`ip link set dev eth0 address 52:54:00:aa:00:50`) | 1 |
| ATTACKER | Rogue DHCP, ARP spoofing, MAC flooding | Ubuntu 22.04 with `dnsmasq`, `dsniff` (`arpspoof`, `macof`), `tcpdump` | 1 |

> **Requirements and licensing:** IOSv/IOSvL2 are Cisco CML reference platform images (CML Personal/Enterprise;
> GNS3/EVE-NG need legally obtained copies). The lab has **8 nodes**, more than the CML-Free limit of 5: on CML-Free
> run it in two parts — Part A (VTI + OSPF: HQ-R1, ISP, BR1-R1, SRV-HQ, BR1-PC1 behind a BR1-R1 access port) and
> Part B (Layer 2: BR1-R1, BR1-SW1, BR1-PC1, BR1-PRN, ATTACKER) — or use GNS3/EVE-NG. Ubuntu, Alpine, `dnsmasq`,
> `dsniff`, `rsyslog` and Wireshark are free. Run attack tools **only inside this isolated lab**.
> **Packet Tracer** is not suitable: it has no IKEv2 VTI and no attack tooling.

## 4. Topology

```mermaid
flowchart LR
    SRV["SRV-HQ<br/>10.0.100.10/24<br/>rsyslog UDP 514"] -- "10.0.100.0/24" --- HQ["HQ-R1<br/>Gi0/0 10.0.100.1<br/>Gi0/1 203.0.113.1/30<br/>Tunnel0 10.255.0.1/30"]
    HQ -- "Gi0/1 — 203.0.113.0/30 — Gi0/0" --- ISP["ISP<br/>Lo0 192.0.2.1"]
    ISP -- "Gi0/1 — 198.51.100.0/30 — Gi0/1" --- BR["BR1-R1<br/>Gi0/1 198.51.100.1/30<br/>Tunnel0 10.255.0.2/30<br/>Gi0/0.10 10.1.10.1 · .99 10.1.99.1"]
    HQ -. "Tunnel0 IKEv2/IPsec VTI 10.255.0.0/30, OSPF area 0" .- BR
    BR == "Gi0/0 — trunk 10,99 native 999 — Gi0/0 (trusted)" === SW["BR1-SW1<br/>Vlan99 10.1.99.2"]
    SW -- "Gi0/1 VLAN 10" --- PC1["BR1-PC1<br/>DHCP"]
    SW -- "Gi0/2 VLAN 10" --- PRN["BR1-PRN<br/>10.1.10.50 static"]
    SW -- "Gi0/3 VLAN 10 (meeting room)" --- ATT["ATTACKER"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | Description |
|---|---|---|---|---|
| HQ-R1 | Gi0/0 | 10.0.100.1/24 | — | HQ servers, NAT inside, OSPF passive |
| HQ-R1 | Gi0/1 | 203.0.113.1/30 | 203.0.113.2 | WAN, NAT outside, tunnel source |
| HQ-R1 | Tunnel0 | 10.255.0.1/30 | — | VTI to BR1-R1 |
| ISP | Gi0/0 / Gi0/1 / Lo0 | 203.0.113.2/30 / 198.51.100.2/30 / 192.0.2.1/32 | — | Provider |
| BR1-R1 | Gi0/1 | 198.51.100.1/30 | 198.51.100.2 | WAN, NAT outside, tunnel source |
| BR1-R1 | Tunnel0 | 10.255.0.2/30 | — | VTI to HQ-R1 |
| BR1-R1 | Gi0/0.10 | 10.1.10.1/24 | — | USERS, DHCP pool .100–.254, NAT inside |
| BR1-R1 | Gi0/0.99 | 10.1.99.1/24 | — | MGMT |
| BR1-SW1 | Vlan99 | 10.1.99.2/24 | 10.1.99.1 | Management, syslog source |
| SRV-HQ | eth0 | 10.0.100.10/24 | 10.0.100.1 | Syslog collector |
| BR1-PC1 | eth0 | DHCP 10.1.10.100+ | 10.1.10.1 | User |
| BR1-PRN | eth0 | 10.1.10.50/24 | 10.1.10.1 | Static printer |
| ATTACKER | eth0 | DHCP, later static 10.1.10.66/24 | 10.1.10.1 | Attack simulation |

## 6. VLAN Table

| VLAN | Name | Subnet | Gateway | BR1-SW1 ports |
|---|---|---|---|---|
| 10 | USERS | 10.1.10.0/24 | 10.1.10.1 | Gi0/1, Gi0/2, Gi0/3 (snooping, DAI, port security) |
| 99 | MGMT | 10.1.99.0/24 | 10.1.99.1 | SVI |
| 666 | BLACKHOLE | — | — | Gi1/0–Gi1/3 (shutdown) |
| 999 | NATIVE-UNUSED | — | — | Native VLAN on Gi0/0 |

## 7. Configuration Files

| Device | Final solution |
|---|---|
| HQ-R1 | [configs/final/HQ-R1.cfg](configs/final/HQ-R1.cfg) |
| ISP | [configs/final/ISP.cfg](configs/final/ISP.cfg) |
| BR1-R1 | [configs/final/BR1-R1.cfg](configs/final/BR1-R1.cfg) |
| BR1-SW1 | [configs/final/BR1-SW1.cfg](configs/final/BR1-SW1.cfg) |

Linux hosts are configured with the commands in section 8. Machine-readable topology: [lab.yaml](lab.yaml).

## 8. Implementation Steps

**Task 1 — Threat register (deliverable D1), written before any configuration.** Use these columns and at least the
six rows below. Fill *vulnerability*, *exploit* and *mitigation* yourself, then compare with section 12.

| # | Asset | Threat (who/what could cause harm) | Vulnerability (weakness) | Exploit (how it is used) | Mitigation | Test that proves it |
|---|---|---|---|---|---|---|
| T1 | Branch users' traffic | Insider with a rogue DHCP server | … | … | … | Task 7 |
| T2 | Sessions to HQ | Man-in-the-middle on the LAN | … | … | … | Task 8 |
| T3 | Switch CAM table | MAC flooding | … | … | … | Task 9 |
| T4 | Data crossing the Internet | Eavesdropping/tampering on the provider path | … | … | … | Task 4 |
| T5 | Switch ports | Unknown device plugged in by staff or visitor | … | … | … | Task 9 |
| T6 | Branch network | Staff tricked into "fixing" things (social engineering) | … | … | … | Task 10 |

Keep the definitions sharp: a **threat** is the potential danger, a **vulnerability** is the weakness it uses, an
**exploit** is the concrete tool or technique, a **mitigation** reduces likelihood or impact.

**Task 2 — Underlay.** Apply interfaces, default routes and PAT on HQ-R1, ISP and BR1-R1 (no crypto yet). On SRV-HQ:
`ip addr add 10.0.100.10/24 dev eth0`, `ip route add default via 10.0.100.1`. Verify `ping 192.0.2.1` from SRV-HQ.

**Task 3 — IKEv2 and the VTI (both routers, mirrored).**

```text
crypto ikev2 proposal IKEV2-PROP
 encryption aes-cbc-256
 integrity sha256
 group 14
crypto ikev2 policy IKEV2-POL
 proposal IKEV2-PROP
crypto ikev2 keyring KR-BR1
 peer BR1-R1
  address 198.51.100.1
  pre-shared-key CHANGE_ME_LAB_ONLY
crypto ikev2 profile IKEV2-BR1
 match identity remote address 198.51.100.1 255.255.255.255
 identity local address 203.0.113.1
 authentication remote pre-share
 authentication local pre-share
 keyring local KR-BR1
 dpd 10 3 on-demand
crypto ipsec transform-set TS-VTI esp-aes 256 esp-sha256-hmac
 mode tunnel
crypto ipsec profile IPSEC-VTI
 set transform-set TS-VTI
 set ikev2-profile IKEV2-BR1
 set pfs group14
interface Tunnel0
 ip address 10.255.0.1 255.255.255.252
 ip mtu 1400
 ip tcp adjust-mss 1360
 tunnel source GigabitEthernet0/1
 tunnel mode ipsec ipv4
 tunnel destination 198.51.100.1
 tunnel protection ipsec profile IPSEC-VTI
```

What changed compared with Lab 14-05:

- **IKEv2** replaces IKEv1: four messages instead of nine, built-in DPD and NAT traversal, and separate local and remote
  authentication methods.
- **Route-based:** there is no crypto ACL. Whatever the routing table sends into `Tunnel0` is encrypted; the IPsec
  selectors are "any ↔ any" between the two tunnel endpoints. You can now run OSPF and multicast across the tunnel.
- `ip mtu 1400` and `ip tcp adjust-mss 1360` leave room for the ESP and outer IP headers so large packets are not
  fragmented after encryption.

**Task 4 — OSPF over the tunnel and NAT interaction.** Add `router ospf 1` from the final configs. Advertise only
10.x networks and the tunnel subnet — **never** the public WAN subnets, otherwise the router may learn the tunnel
destination through the tunnel itself (recursive routing, the tunnel flaps). Then answer in D1/T4: why is traffic from
10.1.10.0/24 to 10.0.100.0/24 not translated by `ip nat inside source list NAT-INSIDE ... overload`? (Hint: which
interface does the routing table choose, and is it `ip nat outside`?)

**Task 5 — DHCP snooping with an IOS DHCP server.** On BR1-SW1:

```text
ip dhcp snooping vlan 10
ip dhcp snooping
interface GigabitEthernet0/0
 ip dhcp snooping trust
interface range GigabitEthernet0/1 - 3
 ip dhcp snooping limit rate 10
```

Start `udhcpc -i eth0` (or `dhclient eth0`) on BR1-PC1. It **fails** at first: the switch inserts DHCP option 82 with a
giaddr of 0.0.0.0, and the IOS DHCP server on BR1-R1 drops such packets as untrusted. Two valid fixes exist:
`no ip dhcp snooping information option` on the switch, or tell the server to trust option 82 from that interface.
Use the second (it keeps the circuit-ID information for troubleshooting):

```text
interface GigabitEthernet0/0.10
 ip dhcp relay information trusted
```

Retry the client, then check `show ip dhcp snooping binding` on BR1-SW1.

**Task 6 — DAI and port security.** On BR1-SW1 add `ip arp inspection vlan 10`, `ip arp inspection validate src-mac
dst-mac ip`, `ip arp inspection trust` on Gi0/0, the `STATIC-HOSTS` ARP ACL with `ip arp inspection filter
STATIC-HOSTS vlan 10` for the printer (it has no DHCP binding), and port security on Gi0/1–Gi0/3 (maximum 2,
`violation restrict`, sticky). Configure BR1-PRN: `ip link set dev eth0 address 52:54:00:aa:00:50`,
`ip addr add 10.1.10.50/24 dev eth0`, `ip route add default via 10.1.10.1`, and verify that it pings 10.1.10.1.
`restrict` is chosen on desk ports so a violation drops and logs the offending frames without disconnecting the
legitimate user; the printer port pins one static MAC and uses the default `shutdown`.

**Task 7 — Exploit T1: rogue DHCP.** On ATTACKER (Gi0/3) run:

```bash
sudo ip addr add 10.1.10.66/24 dev eth0
sudo dnsmasq --no-daemon --interface=eth0 --dhcp-range=10.1.10.200,10.1.10.220,255.255.255.0,1h \
  --dhcp-option=option:router,10.1.10.66 --port=0
```

Release and renew on BR1-PC1. It must still receive 10.1.10.1 as gateway. On BR1-SW1 check
`show ip dhcp snooping statistics` and the log message that the DHCP server message was dropped on an untrusted port.

**Task 8 — Exploit T2: ARP spoofing.** On ATTACKER: `sudo arpspoof -i eth0 -t <BR1-PC1 address> 10.1.10.1`.
On BR1-PC1 `ip neigh show 10.1.10.1` must keep the router's real MAC. On BR1-SW1 `show ip arp inspection statistics
vlan 10` shows drops, and `show ip arp inspection log` lists the forged packets.

**Task 9 — Exploit T3/T5: MAC flooding and an unknown device.** On ATTACKER: `sudo macof -i eth0 -n 200`. Port
security keeps the CAM entries for Gi0/3 at two; `show port-security interface Gi0/3` shows the violation count
rising, and `show mac address-table count vlan 10` stays small. Then move the ATTACKER cable to Gi1/0 — the port is
shut and in VLAN 666, so nothing happens.

**Task 10 — Branch security program addendum (deliverable D2) and its network supports.** The branch has no IT staff,
so people controls carry more weight. Write one page with these sections and an acceptance test for each:

| Element | Minimum content | Acceptance test |
|---|---|---|
| User awareness | What staff must report (unknown devices, cables in the meeting room, calls asking them to "reset the network") and to whom | Every security event in Tasks 7–9 appears on SRV-HQ within 60 s |
| Training | Who may do what: "remote hands" may re-enable a desk port only after HQ approval, after a 30-minute trained procedure | `remotehands` can run `shutdown`/`no shutdown` on an interface and nothing else |
| Physical access | Lockable comms cabinet, console timeout, unused ports parked, meeting-room port monitored | `show interfaces status` and `show running-config \| section line con` |

Implement the supports on BR1-SW1:

```text
logging source-interface Vlan99
logging host 10.0.100.10
logging trap notifications
username remotehands privilege 5 algorithm-type scrypt secret CHANGE_ME_LAB_ONLY
privilege exec level 5 configure terminal
privilege configure level 5 interface
privilege interface level 5 shutdown
privilege interface level 5 no shutdown
aaa authorization console
```

On SRV-HQ enable UDP reception in rsyslog (`module(load="imudp")` and `input(type="imudp" port="514")` in
`/etc/rsyslog.d/10-udp.conf`, then `sudo systemctl restart rsyslog`) and watch `sudo tail -f /var/log/syslog`
while you repeat Tasks 7–9. `logging trap notifications` sends severity 0–5, which includes
`%DHCP_SNOOPING-5`, `%SW_DAI-4` and `%PORT_SECURITY-2` messages. Then log in as `remotehands` and test the allowed and forbidden
commands listed in section 9.

**Task 11 — Close the register.** For every row of D1 record the evidence (command output, log line or capture) and
mark it *mitigated*, *partly mitigated* (explain the residual risk) or *open*.

## 9. Verification

| # | Command / check | Expected | Proves |
|---|---|---|---|
| 1 | HQ-R1 `show crypto ikev2 sa` | One SA 203.0.113.1/500 ⇄ 198.51.100.1/500, status `READY`, AES-CBC 256, SHA256, DH group 14 | IKEv2 phase |
| 2 | HQ-R1 `show crypto ipsec sa interface Tunnel0` | Selectors 0.0.0.0/0 ⇄ 0.0.0.0/0 (no GRE with `tunnel mode ipsec ipv4`), encaps/decaps increase | Route-based IPsec, R1 |
| 3 | HQ-R1 `show ip ospf neighbor` / `show ip route ospf` | 10.1.0.1 FULL on Tunnel0; `O 10.1.10.0/24`, `O 10.1.99.0/24` via 10.255.0.2 | OSPF through the VTI |
| 4 | BR1-R1 `show ip nat translations` while BR1-PC1 pings 192.0.2.1 and 10.0.100.10 | Entries only for 192.0.2.1 | R2 |
| 5 | BR1-SW1 `show ip dhcp snooping binding` | BR1-PC1 MAC, 10.1.10.1xx, VLAN 10, Gi0/1 | Snooping table |
| 6 | Task 7: BR1-PC1 `ip route` | Default via 10.1.10.1; snooping drop counters increase | T1 mitigated |
| 7 | Task 8: `show ip arp inspection statistics vlan 10` | Dropped > 0, BR1-PC1 ARP entry for 10.1.10.1 unchanged | T2 mitigated |
| 8 | BR1-PRN `ping 10.1.10.1` with DAI on | Succeeds (ARP ACL permits it) | DAI does not break static hosts |
| 9 | Task 9: `show port-security interface Gi0/3` | `Security Violation Count` > 0, `Last Source Address` one of the random MACs, port Secure-up | T3 mitigated |
| 10 | SRV-HQ `grep -E "DHCP_SNOOPING\|SW_DAI\|PORT_SECURITY" /var/log/syslog` | Events from 10.1.99.2 | R4, awareness test |
| 11 | Log in as `remotehands`: `configure terminal`, `interface Gi0/3`, `shutdown`, `no shutdown`, then `vlan 20` and `show running-config` | Interface commands accepted; `vlan 20` and `show running-config` rejected or show nothing useful | R5, training test |

## 10. Expected Output

Representative output; SPIs, counters, MACs and times will differ.

```text
HQ-R1# show crypto ikev2 sa
 IPv4 Crypto IKEv2  SA

Tunnel-id Local                 Remote                fvrf/ivrf            Status
1         203.0.113.1/500       198.51.100.1/500      none/none            READY
      Encr: AES-CBC, keysize: 256, PRF: SHA256, Hash: SHA256, DH Grp:14, Auth sign: PSK, Auth verify: PSK
      Life/Active Time: 86400/1290 sec
```

```text
HQ-R1# show ip route ospf
      10.0.0.0/8 is variably subnetted, 6 subnets, 3 masks
O        10.1.10.0/24 [110/1001] via 10.255.0.2, 00:21:40, Tunnel0
O        10.1.99.0/24 [110/1001] via 10.255.0.2, 00:21:40, Tunnel0
```

(Tunnel interfaces have a low default bandwidth, so the OSPF cost is high; this does not matter with a single path.)

```text
BR1-SW1# show ip dhcp snooping binding
MacAddress          IpAddress        Lease(sec)  Type           VLAN  Interface
------------------  ---------------  ----------  -------------  ----  --------------------
52:54:00:12:34:01   10.1.10.100      86310       dhcp-snooping   10    GigabitEthernet0/1
Total number of bindings: 1
```

```text
BR1-SW1# show ip arp inspection statistics vlan 10

 Vlan      Forwarded        Dropped     DHCP Drops      ACL Drops
 ----      ---------        -------     ----------      ---------
   10             41             37             37              0
```

```text
SRV-HQ$ grep -E "DHCP_SNOOPING|SW_DAI|PORT_SECURITY" /var/log/syslog
Dec 15 10:12:03 10.1.99.2 %DHCP_SNOOPING-5-DHCP_SNOOPING_UNTRUSTED_PORT: DHCP_SNOOPING drop message on untrusted port, message type: DHCPOFFER, MAC sa: 5254.0066.0003
Dec 15 10:14:40 10.1.99.2 %SW_DAI-4-DHCP_SNOOPING_DENY: 1 Invalid ARPs (Res) on Gi0/3, vlan 10.([5254.0066.0003/10.1.10.1/5254.0012.3401/10.1.10.100/10:14:40 UTC Tue Dec 15 2026])
Dec 15 10:17:02 10.1.99.2 %PORT_SECURITY-2-PSECURE_VIOLATION: Security violation occurred, caused by MAC address 3a2f.9c11.08d4 on port GigabitEthernet0/3.
```

Note that `%DHCP_SNOOPING-5-...` is severity 5: with `logging trap warnings` it would not be forwarded and the D2
awareness test would fail for T1. Record the trade-off in D2 (more events at HQ vs. more noise).

**Task 4 answer:** the route to 10.0.100.0/24 points to Tunnel0, which is neither `ip nat inside` nor `ip nat
outside`, so the PAT rule on Gi0/1 never sees the packet; the encrypted ESP packet leaves Gi0/1 with the router's own
address as source.

## 11. Troubleshooting Scenarios

**Fault A — DHCP fails after snooping is enabled**

- *Break it:* remove `ip dhcp relay information trusted` from BR1-R1 Gi0/0.10.
- *Symptoms:* BR1-PC1 never gets an address; `show ip dhcp snooping statistics` shows packets forwarded to the trusted port, but no replies.
- *Diagnose:* BR1-R1 `debug ip dhcp server packet` shows the DISCOVER arriving with option 82 and being dropped (`inconsistent relay information`).
- *Fix:* `ip dhcp relay information trusted` on the subinterface, or `no ip dhcp snooping information option` on the switch.

**Fault B — The printer is cut off by DAI**

- *Break it:* `no ip arp inspection filter STATIC-HOSTS vlan 10`.
- *Symptoms:* the printer stops responding after its ARP entry ages out; `show ip arp inspection log` shows `DHCP_SNOOPING_DENY` for 10.1.10.50.
- *Root cause:* DAI validates ARP against the DHCP snooping binding table; a static host has no binding.
- *Fix:* restore the ARP ACL filter (or add a static binding with `ip source binding` — check that your image supports it).

**Fault C — Tunnel flaps every few seconds**

- *Break it:* on BR1-R1 add `network 198.51.100.0 0.0.0.3 area 0` and on HQ-R1 `network 203.0.113.0 0.0.0.3 area 0`.
- *Symptoms:* `%TUN-5-RECURDOWN: Tunnel0 temporarily disabled due to recursive routing`, OSPF neighbor goes up and down.
- *Diagnose:* `show ip route 198.51.100.1` on HQ-R1 points to Tunnel0 when OSPF is up.
- *Fix:* never advertise the tunnel destination through the tunnel; remove the WAN networks from OSPF.

**Fault D — IKEv2 never completes**

- *Break it:* on BR1-R1 change `match identity remote address 203.0.113.1 255.255.255.255` to `198.51.100.2 255.255.255.255`.
- *Symptoms:* `show crypto ikev2 sa` is empty or stuck in `IN-NEG`; Tunnel0 line protocol stays down.
- *Diagnose:* `debug crypto ikev2` on BR1-R1 reports that no IKEv2 profile matched the peer identity.
- *Fix:* the remote identity must match what the peer sends (`identity local address 203.0.113.1`).

## 12. Final Solution

**D1 reference threat register (condensed):**

| # | Vulnerability | Exploit | Mitigation | Evidence |
|---|---|---|---|---|
| T1 | DHCP has no server authentication | `dnsmasq` hands out 10.1.10.66 as gateway | DHCP snooping, trusted uplink only | Snooping drops, client gateway unchanged |
| T2 | ARP has no authentication | `arpspoof` poisons the client's cache | DAI using the snooping table + ARP ACL | DAI drop counters, client ARP cache |
| T3 | CAM table is finite | `macof` floods random source MACs | Port security maximum 2, restrict | Violation counter, CAM count |
| T4 | Internet path is untrusted | Capture or modify traffic at the provider | IKEv2/IPsec VTI, AES-256/SHA-256/PFS | `show crypto ipsec sa`, ESP-only capture |
| T5 | Any live jack joins the LAN | Plug in an unknown device | Unused ports shut in VLAN 666; port security | `show interfaces status` |
| T6 | Staff trust callers | Caller asks staff to plug a cable or reset the switch | Awareness (report path), training (remote-hands procedure), privilege level 5 | D2 acceptance tests, syslog at HQ |

Configs: [HQ-R1](configs/final/HQ-R1.cfg) · [ISP](configs/final/ISP.cfg) · [BR1-R1](configs/final/BR1-R1.cfg) · [BR1-SW1](configs/final/BR1-SW1.cfg).

## 13. Lessons Learned

- Write the threat register first; every control you configure should answer a row, and every row needs a test.
- A VTI makes IPsec a routed interface: no crypto ACLs, routing protocols work, NAT exemption is implicit.
- DHCP snooping is the foundation: DAI (and IP Source Guard) reuse its binding table; static hosts need ARP ACLs.
- Option 82 inserted by the switch breaks an IOS DHCP server unless it trusts the relay information.
- Technical controls do not stop a convinced employee; awareness and trained procedures close that gap, and syslog
  gives the security team the evidence that the program works.

> **ملاحظة:** الثغرة (vulnerability) هي نقطة الضعف، والاستغلال (exploit) هو الأداة أو الطريقة التي تستخدم هذه الثغرة، أما التهديد (threat) فهو الخطر المحتمل نفسه.

### References

- Cisco — FlexVPN and Internet Key Exchange Version 2 Configuration Guide: <https://www.cisco.com/c/en/us/td/docs/ios-xml/ios/sec_conn_ike2vpn/configuration/xe-16/sec-flex-vpn-xe-16-book.html>
- Cisco — IPsec Virtual Tunnel Interfaces: <https://www.cisco.com/c/en/us/td/docs/ios-xml/ios/sec_conn_vpnips/configuration/xe-16/sec-sec-for-vpns-w-ipsec-xe-16-book/sec-ipsec-virt-tunnl.html>
- Cisco Catalyst — DHCP snooping and Dynamic ARP Inspection: <https://www.cisco.com/c/en/us/td/docs/switches/lan/catalyst9300/software/release/17-9/configuration_guide/sec/b_179_sec_9300_cg.html>
- RFC 7296 — Internet Key Exchange Protocol Version 2 (IKEv2): <https://www.rfc-editor.org/rfc/rfc7296>
- RFC 3046 — DHCP Relay Agent Information Option: <https://www.rfc-editor.org/rfc/rfc3046>

## 14. Cleanup and Reset

1. **Stop the attack tools** on ATTACKER (`Ctrl+C` for `dnsmasq`, `arpspoof`, `macof`) and remove its address:
   `sudo ip addr flush dev eth0`. Never connect this VM to a production network.
2. **Clear switch state:** `clear ip dhcp snooping binding *`, `clear port-security sticky`, `clear errdisable interface
   GigabitEthernet0/3` (or `shutdown`/`no shutdown`), `clear ip arp inspection log`.
3. **Remove the VPN** on both routers: `interface Tunnel0` → `no tunnel protection ipsec profile IPSEC-VTI`, then
   `no interface Tunnel0`, `no crypto ipsec profile IPSEC-VTI`, `no crypto ikev2 profile ...`, `no crypto ikev2 keyring ...`,
   `no crypto ikev2 policy IKEV2-POL`, `no crypto ikev2 proposal IKEV2-PROP`.
4. **Full reset:** `write erase`, `delete flash:vlan.dat` (BR1-SW1), `reload` without saving on every Cisco node.
5. **SRV-HQ:** delete `/etc/rsyslog.d/10-udp.conf`, restart rsyslog, and remove the lab lines from `/var/log/syslog`
   if you keep the VM.
6. **Emulator project:** delete the GNS3 project or Stop → Wipe → Delete the CML lab(s).
