# Module 14 — Network Security Fundamentals

**Scope:** Exam — CCNA 200-301 v1.1 (Security Fundamentals domain).

Security is 15 % of the CCNA blueprint. This module covers the vocabulary (threats,
vulnerabilities, exploits, mitigation), security program elements, device access
control and password policy, AAA, VPN concepts and the Layer 2 defenses every access
switch should run: port security, DHCP snooping and Dynamic ARP Inspection (DAI).
ACLs have their own module ([Module 13](../13-access-control-lists/README.md)) and
wireless security is in [Module 11](../11-wireless-networking/README.md).

## Learning Objectives

- Define threat, vulnerability, exploit, risk and mitigation; describe common attacks (DoS/DDoS, spoofing, MITM, reconnaissance, malware, social engineering, password attacks, L2 attacks).
- Describe security program elements: user awareness, training and physical access control.
- Harden device access: enable secret, local users with scrypt hashes, SSH v2 only, exec timeouts, banners, `login block-for`, minimum password length.
- Describe password policy elements: complexity, rotation, MFA, certificates and biometrics.
- Compare authentication, authorization and accounting; compare RADIUS and TACACS+.
- Describe site-to-site and remote-access IPsec VPNs.
- Configure and verify port security, DHCP snooping and DAI, and recover err-disabled ports.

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
