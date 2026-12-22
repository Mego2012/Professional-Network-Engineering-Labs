# Module 14 — Network Security Fundamentals

**Scope:** Exam — CCNA 200-301 v1.1 (Security Fundamentals domain).

Security is 15 % of the CCNA blueprint. This module covers the vocabulary (threats,
vulnerabilities, exploits, mitigation), security program elements, device access
control and password policy, AAA, VPN concepts and the Layer 2 defenses every access
switch should run: port security, DHCP snooping, Dynamic ARP Inspection (DAI), storm control
and IPv6 Router Advertisement (RA) guard.
ACLs have their own module ([Module 13](../13-access-control-lists/README.md)) and
wireless security is in [Module 11](../11-wireless-networking/README.md).

## Learning Objectives

- Define threat, vulnerability, exploit, risk and mitigation; describe common attacks (DoS/DDoS, spoofing, MITM, reconnaissance, malware, social engineering, password attacks, L2 attacks).
- Describe security program elements: user awareness, training and physical access control.
- Harden device access: enable secret, local users with scrypt hashes, SSH v2 only, exec timeouts, banners, `login block-for`, minimum password length.
- Describe password policy elements: complexity, rotation, MFA, certificates and biometrics.
- Compare authentication, authorization and accounting; compare RADIUS and TACACS+.
- Describe site-to-site and remote-access IPsec VPNs, the IPsec protocols (IKE, ESP, AH) and the tunnel and transport modes.
- Configure and verify port security, DHCP snooping and DAI, and recover err-disabled ports.
- Configure and verify storm control (thresholds, actions) and IPv6 RA guard (host and router policies).

## Exam Mapping

| Blueprint (CCNA 200-301 v1.1) | Covered in |
|---|---|
| 5.1 Define key security concepts (threats, vulnerabilities, exploits, mitigation techniques) | Threat landscape |
| 5.2 Describe security program elements (user awareness, training, physical access control) | Security program |
| 5.3 Configure and verify device access control using local passwords | Device hardening, Labs 14-01, 14-02 |
| 5.4 Describe security password policies elements (management, complexity, password alternatives: MFA, certificates, biometrics) | Password policy |
| 5.5 Describe IPsec remote access and site-to-site VPNs | VPNs |
| 5.7 Configure and verify Layer 2 security features (DHCP snooping, DAI, port security) | Layer 2 security, Labs 14-01, 14-03 |
| 5.8 Compare authentication, authorization, and accounting concepts | AAA |

| Blueprint (CCNA 200-301 v2.0, from 2027-02-03) | Covered in |
|---|---|
| 4.5 Describe IPsec remote access and site-to-site VPNs (protocols and transport modes) | VPNs, IPsec protocols and modes; Labs 14-05, 14-06, 14-08 |
| 4.7.c Storm control | Storm control; Labs 14-09, 14-11 (and Lab 03-02) |
| 4.7.d RA guard | IPv6 RA guard; Labs 14-09, 14-10, 14-11 |

Confirm the v2.0 wording on the official Cisco exam topics page.

## Key Concepts

### Threat landscape

| Term | Meaning | Example |
|---|---|---|
| Vulnerability | Weakness that could be used to compromise a system | Telnet enabled, unpatched IOS, default password |
| Exploit | Code or technique that uses a vulnerability | Script that brute-forces VTY logins |
| Threat | Potential danger that an actor uses an exploit | External attacker, malicious insider |
| Risk | Likelihood × impact | — |
| Mitigation | Control that reduces risk | SSH + ACL + AAA + login block-for |

| Attack | How it works | Typical mitigation |
|---|---|---|
| DoS / DDoS | Exhaust bandwidth, CPU or state tables (SYN flood, reflection/amplification) | Rate limiting, CoPP, upstream scrubbing |
| Spoofing | Forged IP/MAC/ARP/DHCP identities | uRPF, DHCP snooping, DAI, IP Source Guard |
| Man-in-the-middle | Attacker inserts itself in the path (ARP poisoning, rogue DHCP gateway) | DAI, DHCP snooping, encryption |
| Reconnaissance | Ping sweeps, port scans, CDP/LLDP listening | Disable unused services/CDP on edge ports, ACLs |
| MAC flooding | Fill the CAM table so the switch floods frames | Port security |
| VLAN hopping | DTP trunk negotiation or double tagging | `switchport mode access`, `nonegotiate`, unused native VLAN |
| Password attacks | Brute force, dictionary, credential stuffing | Strong hashes, lockout, MFA |
| Malware | Viruses, worms, trojans, ransomware | Endpoint protection, segmentation, patching |
| Social engineering | Phishing, vishing, tailgating | User awareness and training |

### Security program elements

- **User awareness** — everyone recognizes phishing and reports incidents.
- **Training** — role-specific, e.g. secure configuration for network engineers.
- **Physical access control** — locked racks and wiring closets, badge readers, console
  access protection (a console cable plus password recovery equals full control).

### Device access control

| Control | IOS command | Why |
|---|---|---|
| Privileged password | `enable algorithm-type scrypt secret ...` | Type 9 (scrypt) hash; never use `enable password` (type 0/7 is reversible) |
| Local users | `username X privilege 15 algorithm-type scrypt secret ...` | Individual accountability |
| Obfuscate remaining type-7 passwords | `service password-encryption` | Weak (reversible) but hides passwords from shoulder-surfing |
| Minimum length | `security passwords min-length 10` | Rejects short new passwords |
| SSH only | `ip ssh version 2`, `transport input ssh`, RSA ≥ 2048 | Telnet sends credentials in clear text |
| Brute-force protection | `login block-for 120 attempts 3 within 60` | Quiet period after repeated failures |
| Local lockout | `aaa local authentication attempts max-fail 5` | Locks the local account (unlock with `clear aaa local user lockout`) |
| Idle timeout | `exec-timeout 10 0` | Closes forgotten sessions |
| Legal notice | `banner motd` / `banner login` | Supports prosecution; never reveal device details |
| Unused services | `no ip http server`, `no cdp enable` on edge ports | Smaller attack surface |

IOS password hash types: 0 (clear text), 5 (MD5), 7 (Vigenère, reversible), 8 (PBKDF2-SHA256),
9 (scrypt). Use 8 or 9.

### Password policy elements

- **Management** — unique per user and device, stored in a vault, rotated on staff changes.
- **Complexity** — length beats complexity rules; prefer long passphrases (NIST SP 800-63B).
- **Alternatives:** **MFA** (something you know + have + are), **certificates** (PKI, e.g. EAP-TLS,
  SSH certificates), **biometrics** (fingerprint, face) — usually combined with another factor.

### AAA

| Function | Question | Example |
|---|---|---|
| Authentication | Who are you? | Username/password, certificate, token |
| Authorization | What may you do? | Privilege level, command sets, VLAN assignment |
| Accounting | What did you do? | Session start/stop, commands entered |

| | RADIUS | TACACS+ |
|---|---|---|
| Transport | UDP 1812/1813 (legacy 1645/1646) | TCP 49 |
| Encryption | Password field only | Entire payload |
| AuthN/AuthZ | Combined | Separate (per-command authorization) |
| Typical use | Network access (802.1X, VPN, Wi-Fi) | Device administration |
| Standard | Open (RFC 2865/2866) | Cisco-developed, documented in RFC 8907 |

Method lists define the order of sources: `aaa authentication login default group TACACS-SRV local`
tries the servers first and falls back to the local database only if the servers are unreachable
(not if they reject the user).

### VPNs

```mermaid
flowchart LR
    subgraph S2S["Site-to-site IPsec"]
        HQ["HQ router"] == "IPsec tunnel over Internet<br/>(IKEv2, ESP AES-GCM)" === BR["Branch router"]
    end
    subgraph RA["Remote access"]
        LAPTOP["Laptop + VPN client"] == "TLS/DTLS or IPsec" === FW["VPN headend (FTD/ASA)"]
    end
```

- **Site-to-site:** two gateways protect traffic between networks; hosts are unaware. IKE
  (ISAKMP, UDP 500/4500) negotiates keys; ESP (IP protocol 50) provides confidentiality,
  integrity and anti-replay; AH (51) provides integrity only and is rarely used.
- **Remote access:** a client on a user device builds a tunnel to a headend (Cisco Secure Client
  over TLS/DTLS, or IPsec IKEv2). Clientless SSL VPN gives browser-based access to web apps.
- GRE over IPsec and DMVPN add multicast/routing support (see [ENCOR 08](../../ccnp-enterprise/encor/08-vrf-gre-and-ipsec/README.md)).

#### IPsec protocols

IPsec is a framework, not one protocol. Each part answers one question:

| Component | Protocol / transport | Job |
|---|---|---|
| IKE (Internet Key Exchange) | UDP 500; UDP 4500 once NAT is detected (NAT-T) | Authenticate the peers (pre-shared key or certificates), agree on algorithms, create keys and security associations (SAs) |
| ESP (Encapsulating Security Payload) | IP protocol 50 (inside UDP 4500 with NAT-T) | Confidentiality (AES), integrity (SHA-2 HMAC or AES-GCM), anti-replay — the normal choice |
| AH (Authentication Header) | IP protocol 51 | Integrity and anti-replay of the payload **and** the outer IP header; no encryption; breaks through NAT |
| Diffie-Hellman group | inside IKE | Derives shared keys over an untrusted network (groups 14, 19, 20 or higher today; 1, 2, 5 are obsolete) |

**IKEv1** builds an ISAKMP SA in *phase 1* (main mode, 6 messages, or aggressive mode, 3) and the IPsec SAs in *phase 2*
(quick mode). **IKEv2** (RFC 7296) needs 4 messages for the first child SA, has built-in NAT traversal and liveness
checks, supports EAP for remote users and is the version to choose for new designs. An SA is one-way, so every
protected flow has an inbound and an outbound SA, each identified by an SPI.

#### Tunnel mode and transport mode

```mermaid
flowchart TB
    subgraph T["Tunnel mode — new outer IP header (gateway to gateway)"]
        direction LR
        T1["New IP hdr<br/>203.0.113.1 → 198.51.100.1"] --- T2["ESP hdr"] --- T3["Original IP hdr<br/>10.1.10.5 → 10.2.10.7"] --- T4["TCP/UDP + data"] --- T5["ESP trailer + ICV"]
    end
    subgraph TR["Transport mode — original IP header kept (host to host)"]
        direction LR
        R1["Original IP hdr<br/>203.0.113.1 → 198.51.100.1"] --- R2["ESP hdr"] --- R3["TCP/UDP + data"] --- R4["ESP trailer + ICV"]
    end
```

| | Tunnel mode | Transport mode |
|---|---|---|
| What is protected | The whole original packet, including its IP header | Only the payload (layer 4 and up) |
| Outer header | New header between the two gateways | The original header, unchanged |
| Typical use | Site-to-site VPNs between routers/firewalls; remote-access clients (inner address from the headend pool) | Host-to-host protection; GRE over IPsec (the GRE header already supplies the outer addresses) |
| Overhead | Higher (extra 20-byte IPv4 header) | Lower |
| IOS | `mode tunnel` (default) in the transform set | `mode transport` |

#### Site-to-site and remote access compared

| | Site-to-site | Remote access |
|---|---|---|
| Endpoints | Two gateways (routers, firewalls) | User device (client software) and a headend |
| Who knows about the VPN | Nobody on the LANs; hosts send normal packets | The user starts the client and authenticates |
| Authentication | Pre-shared keys or device certificates | User credentials + MFA (EAP, RADIUS) and often device posture |
| Protocols | IKEv1/IKEv2 + ESP, crypto map or VTI (`tunnel mode ipsec ipv4`) | IKEv2 + ESP (IPsec client) or TLS/DTLS (SSL VPN client, e.g. Cisco Secure Client); clientless SSL VPN in a browser |
| Addressing | Both sites keep their own subnets; NAT must be exempted for VPN traffic | The headend assigns the client an inner address from a pool; split or full tunnel decides what enters the tunnel |

### Layer 2 security

```mermaid
flowchart LR
    R1["R1 — legitimate DHCP server<br/>10.0.10.1"] -- "trusted port Gi0/0" --- SW1{{"SW1<br/>DHCP snooping + DAI"}}
    SW1 -- "untrusted Gi0/1<br/>port security" --- PC1["PC1"]
    SW1 -- "untrusted Gi0/3" --- ROGUE["Rogue DHCP server<br/>OFFERs dropped"]
    SW1 -. "binding table: MAC-IP-VLAN-port" .-> DAI["DAI validates ARP<br/>against bindings"]
```

**Port security** limits which and how many MACs may use an access port.

| Violation mode | Drops offending frames | Log/SNMP + counter | Port state |
|---|---|---|---|
| `protect` | Yes | No | Up |
| `restrict` | Yes | Yes | Up |
| `shutdown` (default) | Yes | Yes | **err-disabled** |

Defaults: maximum 1 MAC, violation shutdown. `sticky` learns MACs dynamically and writes them to
the running config. Recover err-disabled ports with `shutdown` / `no shutdown` or automatically
with `errdisable recovery cause psecure-violation`.

**DHCP snooping** classifies ports as **trusted** (toward legitimate servers and uplinks) or
**untrusted** (default). On untrusted ports it drops server messages (OFFER, ACK, NAK), checks that
the client MAC matches the frame source, rate-limits DHCP and builds a **binding table**
(MAC, IP, lease, VLAN, port). By default the switch inserts **option 82** — an IOS DHCP server that
receives option 82 with giaddr 0.0.0.0 drops the request unless the router is configured with
`ip dhcp relay information trust-all`, or the switch has `no ip dhcp snooping information option`.

**Dynamic ARP Inspection** intercepts ARP on untrusted ports and drops packets whose sender
MAC/IP pair is not in the DHCP snooping binding table (or an ARP ACL for static hosts). It
prevents ARP spoofing/poisoning. DAI depends on DHCP snooping, and trunk/uplink ports must be
trusted.

#### Storm control

A **traffic storm** is a flood of broadcast, multicast or unknown-unicast frames — a bridging loop on a desk hub, a
faulty NIC, a malware scan. Switches forward these frames out of every port in the VLAN, so one bad port can load
every link and every CPU in the broadcast domain. **Storm control** measures incoming traffic of one type per port in
1-second intervals and compares it with a **rising** threshold:

| Item | Options (Catalyst IOS) | Notes |
|---|---|---|
| Traffic type | `broadcast`, `multicast`, `unicast` | Each type is policed separately; unicast is rarely limited because normal bulk traffic is unicast |
| Threshold unit | `level <percent>` of the port bandwidth, `level bps <rate>` or `level pps <rate>` (k/m suffixes allowed) | pps is easier to reason about on access ports (ARP + DHCP rarely exceed a few hundred pps) |
| Falling threshold | Optional second value, lower than the rising one | Traffic is forwarded again only when it drops below the falling threshold (hysteresis) |
| Action | Default: drop the excess of that type until the interval is below threshold; `storm-control action trap` adds an SNMP trap + syslog; `storm-control action shutdown` err-disables the port | Recover with `errdisable recovery cause storm-control` or `shutdown`/`no shutdown` |

Storm control is enforced in switch hardware: virtual switch images may accept the commands but not police
traffic, so measure on a physical switch where you can. It limits the damage; STP, BPDU guard and loop detection
remove the cause. Measure a baseline before choosing thresholds — too low and normal ARP/DHCP bursts after a power
cut trigger the action.

#### IPv6 RA guard

IPv6 hosts learn their default gateway, prefixes and SLAAC behaviour from **Router Advertisements** (ICMPv6 type 134)
sent to `ff02::1`. Any host can send one: a misconfigured Windows ICS laptop or an attacker (`fake_router6`) becomes
a default gateway for the whole VLAN — a man-in-the-middle or a black hole — and DHCP snooping does not see it
because RAs are not DHCP. **RA guard** (RFC 6105) is the IPv6 equivalent of DHCP snooping for RAs:

| Policy | Effect on a port |
|---|---|
| `device-role host` (default) | Drops every RA and ICMPv6 redirect arriving on the port — use on access ports |
| `device-role router` | Allows RAs; optional checks inspect them: `match ra prefix-list`, `match ipv6 access-list` (source link-local), `hop-limit minimum/maximum`, `managed-config-flag on/off`, `other-config-flag on/off`, `router-preference maximum` |
| `trusted-port` | Forwards RAs without inspection (still counted) |

Policies are attached per interface (`ipv6 nd raguard attach-policy NAME`) or per VLAN under
`vlan configuration <id>`. Plain RA guard can be evaded with IPv6 extension headers and fragmentation (RFC 7113),
so harden it with an IPv6 port ACL that drops packets whose upper layer cannot be determined
(`deny ipv6 any any undetermined-transport`) where the platform supports it. RA guard protects only the switch it
runs on: unmanaged switches below an access port are outside its control.

## Configuration Reference

### Device hardening

```text
hostname R1
security passwords min-length 10
enable algorithm-type scrypt secret CHANGE_ME_LAB_ONLY
username netadmin privilege 15 algorithm-type scrypt secret CHANGE_ME_LAB_ONLY
service password-encryption
no ip http server
no ip http secure-server
ip domain name lab.example.com
! crypto key generate rsa modulus 2048      ! exec command, run once
ip ssh version 2
ip ssh time-out 60
ip ssh authentication-retries 3
login block-for 120 attempts 3 within 60
login quiet-mode access-class MGMT-ONLY      ! admins can still log in during quiet period
login on-failure log
login on-success log
banner motd #
Authorized access only. Activity is monitored and logged.
#
```

### AAA with local fallback

```text
aaa new-model
aaa authentication login default local
aaa authorization exec default local
aaa local authentication attempts max-fail 5
!
line con 0
 exec-timeout 5 0
line vty 0 15
 access-class MGMT-ONLY in
 exec-timeout 10 0
 transport input ssh
```

With an AAA server (awareness): `radius server ISE1` / `address ipv4 10.0.100.20 auth-port 1812 acct-port 1813` /
`key CHANGE_ME_LAB_ONLY`, then `aaa group server radius ISE-GRP` / `server name ISE1`, and
`aaa authentication login default group ISE-GRP local`.

### Port security

```text
interface GigabitEthernet0/1
 switchport mode access                      ! required — port security fails on dynamic ports
 switchport access vlan 10
 switchport port-security
 switchport port-security maximum 2
 switchport port-security mac-address sticky
 switchport port-security violation restrict
 switchport port-security aging time 60
 switchport port-security aging type inactivity
!
errdisable recovery cause psecure-violation
errdisable recovery interval 300
```

### DHCP snooping and DAI

```text
ip dhcp snooping
ip dhcp snooping vlan 10
no ip dhcp snooping information option       ! IOS DHCP server on R1 without relay
!
interface GigabitEthernet0/0
 description Uplink to R1 (legitimate DHCP server)
 ip dhcp snooping trust
 ip arp inspection trust
!
interface range GigabitEthernet0/1 - 3
 ip dhcp snooping limit rate 15
!
ip arp inspection vlan 10
ip arp inspection validate src-mac dst-mac ip
arp access-list STATIC-HOSTS
 permit ip host 10.0.10.50 mac host 0050.7966.6850
ip arp inspection filter STATIC-HOSTS vlan 10
```

### Storm control

```text
interface range GigabitEthernet0/1 - 3
 storm-control broadcast level pps 500 250   ! rising 500 pps, falling 250 pps
 storm-control multicast level 2.00 1.00     ! percent of the port bandwidth
 storm-control action trap                   ! keep the port up, alert the NMS
!
interface GigabitEthernet0/4
 storm-control broadcast level 1.00
 storm-control action shutdown              ! err-disable on a storm
!
errdisable recovery cause storm-control
errdisable recovery interval 120
```

### IPv6 RA guard

```text
ipv6 nd raguard policy HOSTS
 device-role host
!
ipv6 prefix-list RA-PREFIXES seq 10 permit 2001:db8:0:10::/64
ipv6 access-list RA-SOURCES
 permit ipv6 host FE80::1 any
ipv6 nd raguard policy ROUTER-UPLINK
 device-role router
 match ra prefix-list RA-PREFIXES
 match ipv6 access-list RA-SOURCES
 router-preference maximum medium
!
interface range GigabitEthernet0/1 - 3
 ipv6 nd raguard attach-policy HOSTS
interface GigabitEthernet0/0
 ipv6 nd raguard attach-policy ROUTER-UPLINK
```

Command availability differs by image: IOSvL2 15.2 and Catalyst 2960-X/9000 accept these policies (IOS XE moves
the binding table under `device-tracking`); Packet Tracer does not implement RA guard. Check with `?` first.

## Verification Commands

| Command | What to look for |
|---|---|
| `show port-security` | Per-port max, current count, violation count, action |
| `show port-security interface Gi0/1` | Port status (Secure-up / Secure-shutdown), sticky MACs, last source address |
| `show port-security address` | Secure MAC table with type (SecureSticky/SecureConfigured/SecureDynamic) |
| `show interfaces status err-disabled` | Ports in err-disabled and the reason (psecure-violation, dhcp-rate-limit, arp-inspection) |
| `show ip dhcp snooping` | Enabled VLANs, option 82 setting, trusted ports and rate limits |
| `show ip dhcp snooping binding` | MAC, IP, lease, VLAN, interface for each DHCP client |
| `show ip arp inspection` / `... vlan 10` | Enabled/active, ACL, forwarded/dropped counters, DHCP/ACL drops |
| `show ip arp inspection interfaces` | Trust state and rate limit (15 pps on untrusted by default) |
| `show storm-control` / `show storm-control Gi0/1 broadcast` | Upper/lower thresholds, current level, filter state (Forwarding/Blocking/Link Down) |
| `show interfaces status err-disabled` / `show errdisable recovery` | `storm-control` err-disable cause and recovery timer |
| `show ipv6 nd raguard policy [NAME]` | Policy role and checks, and the ports/VLANs it is attached to |
| `show ipv6 snooping counters interface Gi0/1` (IOS) / `show device-tracking counters interface Gi0/1` (IOS XE) | RA messages received and dropped on the port |
| Host: `ip -6 route show default` / `netsh interface ipv6 show route` | Which routers the host accepted as default gateway |
| `show ip ssh` | SSH enabled, version 2.0, timeouts |
| `show login` / `show login failures` | Block-for settings, quiet mode, failure statistics |
| `show aaa local user lockout` | Locked local accounts |
| `show users` | Active console/VTY sessions |

## Troubleshooting

| Symptom | Likely cause | Fix |
|---|---|---|
| Port goes err-disabled when a hub/phone+PC is connected | Port security maximum too low, violation shutdown | Raise `maximum`, use `restrict`, then shut/no shut |
| `Command rejected: GigabitEthernet0/1 is a dynamic port` | Port security on a DTP dynamic port | `switchport mode access` first |
| Clients get no DHCP lease after enabling snooping | Uplink to the DHCP server not trusted, or option 82 dropped by IOS DHCP server | `ip dhcp snooping trust` on uplink; `no ip dhcp snooping information option` or `ip dhcp relay information trust-all` on R1 |
| Static-IP host loses connectivity after DAI | No binding for the static host | ARP ACL + `ip arp inspection filter` or a static `ip source binding` |
| Everything fails across a trunk after DAI | Trunk not trusted for DAI | `ip arp inspection trust` on trunk/uplinks |
| Port err-disabled `dhcp-rate-limit` / `arp-inspection` | Rate limit exceeded (loop or scan) | Investigate, adjust limit, recover |
| SSH refused | No RSA key, no domain name, `transport input` missing ssh, ACL | `show ip ssh`, `crypto key generate rsa modulus 2048` |
| Admins locked out during attack | `login block-for` quiet period | `login quiet-mode access-class` permitting the admin subnet |
| Access port err-disabled with cause `storm-control` after a power cut | Threshold below the normal broadcast burst, action shutdown | Measure the baseline, raise the threshold or use `action trap`; add `errdisable recovery cause storm-control` |
| Whole VLAN slow, storm control shows *Forwarding* everywhere | Storm enters on a trunk or uplink without storm control, or a unicast flood (not policed) | Find the source with `show interfaces counters` (broadcast rates) and STP; add storm control where the storm enters |
| IPv6 hosts get a second default router / wrong prefix | No RA guard, or the rogue's port is `trusted-port`/`device-role router` | Attach a `device-role host` policy to access ports or the VLAN |
| IPv6 hosts lose their default router after RA guard | `device-role host` policy also applied on the router uplink (VLAN-wide attach) | Attach a `device-role router` policy to the uplink; interface policy overrides the VLAN policy |
| Router RAs dropped on the uplink despite a router policy | `match ra prefix-list`/`match ipv6 access-list` does not match the real prefix or link-local source | Compare `show ipv6 interface` on the router with the lists; fix the prefix list or ACL |

## Knowledge Check

**Q1.** What is the difference between a vulnerability and an exploit?

<details><summary>Answer</summary>

A vulnerability is a weakness (e.g. Telnet enabled); an exploit is the tool or technique that takes advantage of that weakness.

</details>

**Q2.** Which port security violation mode drops the offending traffic and logs it but keeps the port up?

<details><summary>Answer</summary>

`restrict`. `protect` drops silently; `shutdown` err-disables the port.

</details>

**Q3.** Which DHCP messages does DHCP snooping drop on an untrusted port?

<details><summary>Answer</summary>

Server messages — DHCPOFFER, DHCPACK and DHCPNAK (also DHCPLEASEQUERY replies). It also drops client messages whose client MAC differs from the source MAC when MAC verification is on.

</details>

**Q4.** What table does DAI use to validate ARP packets, and how are static-IP hosts handled?

<details><summary>Answer</summary>

The DHCP snooping binding table. Static hosts need an ARP ACL applied with `ip arp inspection filter` (or static source bindings).

</details>

**Q5.** Compare RADIUS and TACACS+ in transport and encryption.

<details><summary>Answer</summary>

RADIUS uses UDP 1812/1813 and encrypts only the password; TACACS+ uses TCP 49 and encrypts the whole payload, and separates authentication from authorization.

</details>

**Q6.** What does `login block-for 120 attempts 3 within 60` do?

<details><summary>Answer</summary>

If 3 login attempts fail within 60 seconds, the device refuses all Telnet/SSH/HTTP logins for 120 seconds (quiet mode), except from hosts permitted by `login quiet-mode access-class`.

</details>

**Q7.** Why is `enable secret` preferred over `enable password`?

<details><summary>Answer</summary>

`enable secret` stores a one-way hash (type 5/8/9); `enable password` is clear text or type 7, which is trivially reversible.

</details>

**Q8.** Name the three factor categories used in MFA.

<details><summary>Answer</summary>

Something you know (password/PIN), something you have (token, phone, smart card) and something you are (biometrics).

</details>

**Q9.** In a site-to-site IPsec VPN, which protocol provides encryption of user data, and which negotiates the keys?

<details><summary>Answer</summary>

ESP (IP protocol 50) encrypts and authenticates data; IKE (UDP 500, or 4500 with NAT traversal) negotiates security associations and keys.

</details>

**Q10.** Clients stop getting addresses after DHCP snooping was enabled on a switch whose DHCP server is an IOS router on the same VLAN. The uplink is trusted. What else is likely?

<details><summary>Answer</summary>

Option 82 insertion: the switch adds option 82 with giaddr 0.0.0.0 and the IOS DHCP server drops it. Use `no ip dhcp snooping information option` on the switch or `ip dhcp relay information trust-all` on the router.

</details>

**Q11.** A packet capture between two VPN routers shows outer addresses 203.0.113.1 → 198.51.100.1 and protocol 50, and no inner addresses are visible. Which IPsec protocol and mode are in use?

<details><summary>Answer</summary>

ESP (protocol 50) in tunnel mode: the original packet, including the private 10.x addresses, is encrypted behind a new outer header between the gateways. In transport mode the original header would remain the outer header.

</details>

**Q12.** Why is AH rarely used in VPNs that cross the Internet?

<details><summary>Answer</summary>

AH provides no confidentiality, and because its integrity check covers the outer IP header, any NAT device that rewrites the address breaks the check. ESP with NAT-T (UDP 4500) works through NAT.

</details>

**Q13.** `storm-control broadcast level 1.00 0.50` is configured on a 1 Gb/s port. What happens when broadcast traffic reaches 15 Mb/s, and when does forwarding resume?

<details><summary>Answer</summary>

15 Mb/s is 1.5 % of the bandwidth, above the 1 % rising threshold, so the switch drops broadcasts on that port (and, with `action trap` or `shutdown`, also alerts or err-disables). Broadcasts are forwarded again when the rate falls below the 0.5 % falling threshold.

</details>

**Q14.** Which ICMPv6 message does RA guard filter, and why does DHCP snooping not protect against a rogue IPv6 router?

<details><summary>Answer</summary>

Router Advertisements (ICMPv6 type 134), and also redirects on `device-role host` ports. DHCP snooping inspects DHCPv4 messages only; IPv6 hosts learn the default gateway from RAs, so a rogue RA bypasses DHCP-based protection entirely.

</details>

**Q15.** An RA guard policy with `device-role host` is attached to VLAN 10. IPv6 hosts in VLAN 10 lose their default gateway. What is missing?

<details><summary>Answer</summary>

A `device-role router` (or `trusted-port`) policy on the port toward the legitimate router. A VLAN-wide host policy blocks the real router's RAs too; the interface-level policy on the uplink takes precedence over the VLAN policy.

</details>

## Labs

| Lab | Level | Purpose |
|---|---|---|
| [Lab 14-01 — Layer 2 security and device hardening](labs/ccna-lab-14-01-l2-security-device-hardening/README.md) | Fundamentals | Port security, DHCP snooping, DAI, SSH, local AAA, login block-for and password policy on one switch and router |
| [Lab 14-02 — Centralised AAA with RADIUS, SSH hardening and 802.1X](labs/ccna-lab-14-02-aaa-radius-8021x/README.md) | Intermediate | FreeRADIUS integration with local break-glass fallback, privilege from RADIUS, accounting, hardened SSH, 802.1X with guest VLAN |
| [Lab 14-03 — Layer 2 security incident response](labs/ccna-lab-14-03-l2-attack-incident-response/README.md) | Advanced | Detect, preserve evidence, contain and remediate a live rogue DHCP + ARP spoofing attack, handling hardening side effects |
| [Lab 14-04 — Security program baseline](labs/ccna-lab-14-04-security-program-physical-access/README.md) | Fundamentals | Program matrix with measurable criteria, phishing metrics, training-based privilege levels, console/AUX, parked ports, lobby jack and change logging proven by tests |
| [Lab 14-05 — Site-to-site IPsec with a crypto map](labs/ccna-lab-14-05-site-to-site-ipsec-crypto-map/README.md) | Fundamentals | IKEv1 policy, pre-shared key, ESP tunnel-mode transform set, mirrored crypto ACLs and crypto map; Wireshark proof of IKE and ESP; site-to-site vs remote-access classification |
| [Lab 14-06 — Branch threat model, IKEv2 VTI and Layer 2 security](labs/ccna-lab-14-06-branch-threat-model-vti-l2-security/README.md) | Intermediate | Threat register proven against dnsmasq/arpspoof/macof; IKEv2 static VTI with OSPF and PAT; snooping with option 82, DAI, port security; branch program addendum with remote-hands role and syslog |
| [Lab 14-07 — Password policy, TACACS+ vs RADIUS and access audit](labs/ccna-lab-14-07-password-policy-aaa-tacacs-radius/README.md) | Advanced | Credential-type audit, scrypt and Common Criteria policy, login blocking, TACACS+ command authorization vs RADIUS, SSH public-key alternative, MFA design, break-glass and an evidence-based access review |
| [Lab 14-08 — IPsec VPN troubleshooting and remote-access design](labs/ccna-lab-14-08-ipsec-vpn-troubleshooting-remote-access/README.md) | Advanced | Five-fault hunt on a hub-and-spoke crypto-map VPN with NAT exemption; remote-access VPN design against explicit criteria |
| [Lab 14-09 — Storm control and RA guard on an access switch](labs/ccna-lab-14-09-storm-control-ra-guard-basics/README.md) | Fundamentals | Measure a broadcast baseline, set storm-control thresholds and actions, stop a rogue IPv6 router with a host RA guard policy |
| [Lab 14-10 — RA guard policies across a two-switch IPv6 access layer](labs/ccna-lab-14-10-ra-guard-router-policy-vlan/README.md) | Intermediate | Host and router RA guard policies per VLAN and per port, prefix-list and source checks, router preference, trunk handling and a rogue RA test matrix |
| [Lab 14-11 — Layer 2 storm and rogue-RA incident](labs/ccna-lab-14-11-l2-storm-rogue-ra-incident/README.md) | Advanced | Multi-fault hunt: loop-driven broadcast storm, err-disable recovery, wrong pps thresholds, RA guard on the wrong port, prefix mismatch and fragmented-RA evasion |

Further reading: [ENCOR 14 — Network Security](../../ccnp-enterprise/encor/14-network-security/README.md).

### References

- Cisco Catalyst Security Configuration Guide (port security, DHCP snooping, DAI): <https://www.cisco.com/c/en/us/td/docs/switches/lan/catalyst9300/software/release/17-9/configuration_guide/sec/b_179_sec_9300_cg.html>
- Cisco Guide to Harden Cisco IOS Devices: <https://www.cisco.com/c/en/us/support/docs/ip/access-lists/13608-21.html>
- RFC 2865 — RADIUS: <https://www.rfc-editor.org/rfc/rfc2865>
- RFC 8907 — TACACS+ Protocol: <https://www.rfc-editor.org/rfc/rfc8907>
- RFC 4301 — Security Architecture for IP: <https://www.rfc-editor.org/rfc/rfc4301>
- NIST SP 800-63B — Digital Identity Guidelines: <https://pages.nist.gov/800-63-3/sp800-63b.html>

## ملخص بالعربية

- **المفاهيم:** الثغرة (Vulnerability) نقطة ضعف، والاستغلال (Exploit) أداة تستخدمها، والتهديد (Threat) هو احتمال قيام جهة بذلك، والتخفيف (Mitigation) هو الإجراء الذي يقلل الخطر.
- **الهجمات الشائعة:** DoS وDDoS، والانتحال (Spoofing)، وهجوم الرجل في المنتصف عبر ARP أو DHCP مزيف، وإغراق جدول MAC، وVLAN Hopping، وهجمات كلمات المرور، والهندسة الاجتماعية.
- **برنامج الأمان:** توعية المستخدمين، والتدريب، والتحكم في الوصول المادي للأجهزة.
- **تأمين الأجهزة:** `enable secret` بخوارزمية scrypt، ومستخدمون محليون، وSSH الإصدار 2 فقط، و`login block-for` لمنع التخمين، و`security passwords min-length`، ومهلة خمول، ورسالة تحذير.
- **AAA:** المصادقة (من أنت؟)، والتفويض (ماذا يحق لك؟)، والمحاسبة (ماذا فعلت؟). RADIUS يعمل على UDP ويشفر كلمة المرور فقط، وTACACS+ يعمل على TCP 49 ويشفر الحزمة كاملة.
- **VPN:** شبكة Site-to-Site بين موقعين عبر IPsec (IKE للتفاوض وESP للتشفير)، وRemote Access لمستخدم فردي.
- **أمان الطبقة الثانية:** Port Security يحدد عدد عناوين MAC على المنفذ (أوضاع protect وrestrict وshutdown). DHCP Snooping يمنع خوادم DHCP المزيفة ويبني جدول الربط. DAI يفحص رسائل ARP مقابل هذا الجدول لمنع تسميم ARP.
- **بروتوكولات IPsec وأوضاعه:** IKE يتفاوض على المفاتيح عبر UDP 500 (أو 4500 مع NAT-T)، وESP (البروتوكول 50) يشفر ويتحقق من السلامة، وAH (البروتوكول 51) يتحقق فقط ولا يعمل عبر NAT. وضع Tunnel يغلف الحزمة الأصلية كاملة بترويسة IP جديدة بين البوابتين (Site-to-Site)، ووضع Transport يحمي الحمولة فقط ويُبقي الترويسة الأصلية (بين جهازين أو مع GRE).
- **Storm Control:** يقيس البث العام (Broadcast) والمتعدد (Multicast) لكل منفذ كل ثانية، ويُسقط الزائد عن الحد الأعلى حتى ينخفض تحت الحد الأدنى، مع إمكانية إرسال تنبيه (`action trap`) أو تعطيل المنفذ (`action shutdown`). يجب قياس خط الأساس قبل اختيار الحدود.
- **RA Guard:** يمنع رسائل Router Advertisement المزيفة في IPv6 على منافذ المستخدمين (`device-role host`) ويسمح بها فقط من منفذ الموجه الشرعي (`device-role router`) مع إمكانية التحقق من البادئة والعنوان المصدر.
