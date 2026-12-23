# Module 14 — Network Security: Device Access, Infrastructure Protection and NAC

**Scope:** Exam — ENCOR 350-401 v1.2 (Security domain: device access control, infrastructure security features, REST API security, network security design components)

## Learning Objectives

- Configure device access control with local credentials, privilege levels, line hardening and AAA (RADIUS and TACACS+).
- Explain the differences between RADIUS and TACACS+ and choose the right one for device administration vs network access.
- Build infrastructure ACLs (iACLs) that protect the router's own addresses while permitting transit traffic.
- Protect the control plane with Control Plane Policing (CoPP).
- Deploy Unicast Reverse Path Forwarding (uRPF) in strict and loose mode correctly.
- Configure IEEE 802.1X and MAB on switch ports and explain WebAuth, CoA and monitor/low-impact/closed modes.
- Describe the components of an enterprise security design: threat defense, endpoint security, NGFW, TrustSec, MACsec and NAC.

## Exam Mapping

| ENCOR v1.2 area | Topic | Where |
|---|---|---|
| Security | Device access control: lines and local user authentication, AAA authentication and authorization | [Device access control](#device-access-control) |
| Security | Infrastructure security features: ACLs, CoPP | [Infrastructure protection](#infrastructure-protection) |
| Security | REST API security | [REST API security](#rest-api-security) |
| Security | Network security design: threat defense, endpoint security, NGFW, TrustSec, MACsec, NAC (802.1X, MAB, WebAuth) | [Security design components](#security-design-components) |

Objective numbering changed in v1.2 (wireless security, formerly 5.4, was removed). Check the
official [ENCOR exam topics](https://learningnetwork.cisco.com/s/encor-exam-topics).

## Key Concepts

### Device access control

| Layer | Control | Example |
|---|---|---|
| Who may log in | Local users with scrypt hashes, or AAA servers | `username netadmin privilege 15 algorithm-type scrypt secret ...` |
| From where | VTY `access-class`, management VRF/interface, CoPP | `access-class MGMT-ONLY in` |
| How | SSH v2 only, no Telnet/HTTP | `transport input ssh`, `no ip http server` |
| What they may do | Privilege levels 0–15, AAA command authorization | `aaa authorization commands 15 ...` |
| Record | AAA accounting, syslog, archive logging | `aaa accounting commands 15 ...`, `archive log config` |
| Abuse resistance | Login delays, timeouts | `login block-for 120 attempts 5 within 60`, `exec-timeout 10 0` |

Password storage types: type 0 (clear), type 7 (reversible — never rely on it), type 5
(MD5), type 8 (PBKDF2-SHA256), type 9 (scrypt — preferred). `service password-encryption`
only applies type 7 to legacy `password` lines.

### AAA: RADIUS vs TACACS+

| Feature | RADIUS | TACACS+ |
|---|---|---|
| Transport | UDP 1812/1813 (legacy 1645/1646) | TCP 49 |
| Encryption | Only the password attribute | Entire payload |
| AAA separation | Authentication and authorization combined in Access-Accept | Authentication, authorization and accounting are separate exchanges |
| Command authorization | Not supported per command | Per-command authorization and accounting |
| Typical use | **Network access**: 802.1X, MAB, VPN, Wi-Fi | **Device administration**: CLI login, command control |
| Standard | Open (RFC 2865/2866) | Cisco-originated, documented in RFC 8907 |

```mermaid
sequenceDiagram
    participant Admin
    participant R1 as R1 (NAS)
    participant TAC as TACACS+ server 10.0.100.20
    Admin->>R1: SSH login "alice"
    R1->>TAC: Authentication START (user alice)
    TAC-->>R1: GETPASS
    R1->>TAC: CONTINUE (password)
    TAC-->>R1: PASS
    R1->>TAC: Authorization REQUEST service=shell
    TAC-->>R1: PASS_ADD priv-lvl=15
    Admin->>R1: configure terminal
    R1->>TAC: Authorization REQUEST cmd=configure
    TAC-->>R1: PASS
    R1->>TAC: Accounting START/STOP records
```

Method lists are evaluated left to right; the next method is tried **only if the
previous one returns an error** (server unreachable) — not if it returns a reject. Always
keep `local` as the last method for login and keep the console on a local list so a
failed AAA server cannot lock you out.

### Infrastructure protection

```mermaid
flowchart LR
    I["Internet"] -->|"1. iACL on Gi0/0 in<br/>anti-spoof + protect router IPs"| R1
    subgraph R1["R1"]
        DP["Data plane<br/>(transit forwarding)"]
        CP["Control plane<br/>(route processor)"]
        DP -->|"2. punted packets<br/>(to-the-router, TTL expiry, options)"| COPP["CoPP<br/>service-policy on control-plane"]
        COPP --> CP
    end
    R1 -->|"3. uRPF strict on Gi0/1<br/>internal sources only"| LAN["Campus"]
```

#### Infrastructure ACLs

An iACL is applied **inbound on the edge** and is ordered:

1. **Anti-spoofing** — deny packets whose source is private (RFC 1918), loopback,
   0/8, multicast/reserved, or your own public space.
2. **Permit required infrastructure traffic** to the router's own addresses: BGP from
   the peer, ICMP replies/unreachables/TTL-exceeded, possibly SSH from a jump host.
3. **Deny everything else to infrastructure addresses** (log for visibility).
4. **Permit transit** traffic to the customer's own prefixes (further filtered by a firewall).

#### Control Plane Policing

CoPP is an MQC policy attached under `control-plane` that rate-limits or drops traffic
punted to the route processor. Typical classes: critical (routing protocols), management
(SSH, AAA, NTP, SNMP from known hosts), normal (ICMP), undesirable (drop), and
class-default (low rate). Start with `exceed-action transmit` to baseline, then move to
`drop`. Catalyst 9000 switches ship a **system-defined** CoPP policy (`system-cpp-policy`)
that you tune rather than replace.

#### uRPF

| Mode | Command | Check | Use |
|---|---|---|---|
| Strict | `ip verify unicast source reachable-via rx` | Source must be reachable via **the interface the packet arrived on** | Single-homed customer/campus-facing interfaces |
| Loose | `ip verify unicast source reachable-via any` | Source must exist in the FIB via **any** interface (not Null0) | Multihomed/asymmetric edges, RTBH source filtering |
| `allow-default` | appended keyword | The default route counts as a valid source route | Required on Internet edges whose only route back is the default |

Without `allow-default`, an Internet edge with only a default route drops **all**
inbound traffic under loose mode — a classic outage.

### Network access control

| Method | How the endpoint is identified | Typical endpoint |
|---|---|---|
| **802.1X** | EAP over LAN (EAPoL) between supplicant and switch, relayed in RADIUS to the server | Managed laptops, phones |
| **MAB** | Switch uses the learned MAC as username/password in RADIUS | Printers, cameras, IoT without supplicant |
| **WebAuth** | Browser redirect to a portal (local or central WebAuth via ISE) | Guests, contractors |

Deployment modes: **monitor mode** (`authentication open`, nothing blocked, logs only) →
**low-impact mode** (open + pre-auth port ACL allowing DHCP/DNS/AD) → **closed mode**
(only EAPoL until authenticated). Host modes: `single-host`, `multi-host`, `multi-domain`
(one data + one voice device) and `multi-auth` (every MAC authenticated). **CoA**
(RFC 5176, UDP 1700 on Cisco, 3799 standard) lets ISE re-authenticate, bounce or
disconnect a session after posture or profiling changes.

### Security design components

| Component | Role |
|---|---|
| Threat defense (Cisco Secure Firewall, IPS, Umbrella/SSE, Secure Malware Analytics) | Detect and block threats at network and DNS/web layers |
| Endpoint security (Secure Endpoint / EDR, posture) | Protect and assess hosts; feed context to NAC |
| **NGFW** | Stateful firewall + application visibility (AVC), IPS, URL filtering, TLS decryption, identity-based rules |
| **TrustSec** | Classification (SGT assignment), propagation (inline tagging/SXP), enforcement (SGACL) independent of IP addressing |
| **MACsec** (802.1AE) | Hop-by-hop Layer 2 encryption (AES-GCM) between host–switch (downlink, MKA from 802.1X) or switch–switch (uplink, PSK or 802.1X) |
| NAC (Cisco ISE) | 802.1X/MAB/WebAuth, profiling, posture, guest, TACACS+ device administration |

### REST API security

APIs on controllers and devices (RESTCONF, Catalyst Center, SD-WAN Manager) must use
HTTPS with validated certificates, short-lived tokens instead of embedded passwords,
role-based access, rate limiting and audit logging. Never disable TLS verification in
production scripts. Details and examples: [Module 17](../17-rest-apis/README.md).

## Configuration Reference

### AAA with TACACS+ for administrators and RADIUS for 802.1X

```text
aaa new-model
tacacs server TAC1
 address ipv4 10.0.100.20
 key CHANGE_ME_LAB_ONLY
 timeout 5
radius server RAD1
 address ipv4 10.0.100.20 auth-port 1812 acct-port 1813
 key CHANGE_ME_LAB_ONLY
aaa group server tacacs+ TAC-GRP
 server name TAC1
aaa group server radius RAD-GRP
 server name RAD1
!
aaa authentication login CONSOLE local
aaa authentication login VTY-AUTH group TAC-GRP local
aaa authorization exec VTY-AUTH group TAC-GRP local if-authenticated
aaa authorization commands 15 VTY-AUTH group TAC-GRP local if-authenticated
aaa accounting exec VTY-ACCT start-stop group TAC-GRP
aaa accounting commands 15 VTY-ACCT start-stop group TAC-GRP
!
line con 0
 login authentication CONSOLE
line vty 0 4
 access-class MGMT-ONLY in
 login authentication VTY-AUTH
 authorization exec VTY-AUTH
 authorization commands 15 VTY-AUTH
 accounting exec VTY-ACCT
 accounting commands 15 VTY-ACCT
 transport input ssh
```

### CoPP skeleton

```text
class-map match-all COPP-MGMT
 match access-group name COPP-ACL-MGMT
class-map match-all COPP-ICMP
 match access-group name COPP-ACL-ICMP
policy-map COPP-POLICY
 class COPP-MGMT
  police 256000 conform-action transmit exceed-action transmit
 class COPP-ICMP
  police 64000 conform-action transmit exceed-action drop
 class class-default
  police 128000 conform-action transmit exceed-action drop
control-plane
 service-policy input COPP-POLICY
```

### uRPF

```text
interface GigabitEthernet0/1
 ip verify unicast source reachable-via rx            ! strict, campus-facing
interface GigabitEthernet0/0
 ip verify unicast source reachable-via any allow-default   ! loose, Internet edge
ip route 172.16.0.0 255.240.0.0 Null0                 ! bogon routes make loose uRPF drop them
```

### 802.1X with MAB fallback (IOS 15.2 classic syntax)

```text
dot1x system-auth-control
aaa authentication dot1x default group RAD-GRP
aaa authorization network default group RAD-GRP
aaa accounting dot1x default start-stop group RAD-GRP
interface GigabitEthernet0/1
 switchport mode access
 switchport access vlan 10
 authentication host-mode multi-auth
 authentication order dot1x mab
 authentication priority dot1x mab
 authentication port-control auto
 authentication periodic
 authentication timer reauthenticate server
 authentication violation restrict
 mab
 dot1x pae authenticator
 dot1x timeout tx-period 10
 spanning-tree portfast
```

IOS-XE 16.x+/Catalyst 9000 converts this to IBNS 2.0 (`access-session`, `policy-map type
control subscriber`) when you run `authentication convert-to new-style`.

## Verification Commands

| Command | Purpose |
|---|---|
| `show aaa servers` | Server state (UP/DEAD), request/response counters |
| `test aaa group TAC-GRP alice <password> legacy` | Test authentication without logging out |
| `show tacacs` / `show radius statistics` | Per-protocol statistics |
| `show users` / `show ssh` | Who is connected and how |
| `show access-lists IACL-OUTSIDE-IN` | Hit counters per ACE |
| `show policy-map control-plane` | CoPP per-class conform/exceed counters |
| `show ip interface Gi0/0 \| include verify\|drops` | uRPF mode and drop counters |
| `show ip traffic \| include RPF` | Global uRPF drops |
| `show authentication sessions [interface Gi0/1 details]` | 802.1X/MAB method, status, VLAN, ACL |
| `show dot1x interface Gi0/1 details` | EAPoL state machine |

## Troubleshooting

```mermaid
flowchart TD
    A["Cannot log in via SSH"] --> B{"Reaches VTY? (access-class, CoPP, ACL)"}
    B -- No --> B1["show access-lists MGMT-ONLY / show policy-map control-plane"]
    B -- Yes --> C{"show aaa servers: TACACS UP?"}
    C -- DEAD --> C1["Key mismatch, source-interface not permitted on server, TCP 49 filtered"]
    C -- UP --> D{"Reject or authorization failure?"}
    D -- Reject --> D1["User/group on server, password"]
    D -- "Authz fail" --> D2["priv-lvl attribute missing, command sets, if-authenticated missing"]
```

| Symptom | Likely cause |
|---|---|
| Everyone locked out after enabling AAA | Method list without `local`, or console using the default list pointing to a dead server |
| Commands rejected after login | `aaa authorization commands 15` with no command-authorization rules on the server |
| Internet traffic dropped after enabling uRPF | Loose mode without `allow-default` on a default-only edge, or strict mode on an asymmetric link |
| SSH slow or dropped under scan | CoPP management class too small, or class-default polices SSH because the ACL misses the source |
| 802.1X endpoints fall to MAB/guest | Supplicant not enabled, EAP certificate not trusted, `dot1x timeout tx-period` too long |

## Knowledge Check

**Q1.** Which protocol would you choose to authorize individual CLI commands, and why?

<details><summary>Answer</summary>

TACACS+. It separates authorization from authentication and supports per-command authorization and accounting over TCP 49 with the full payload encrypted. RADIUS cannot authorize individual commands.

</details>

**Q2.** A method list is `group TAC-GRP local`. The TACACS+ server rejects the password. Is the local database tried?

<details><summary>Answer</summary>

No. The next method is used only when the previous method returns an error (no response). A reject is final.

</details>

**Q3.** What is the difference between an iACL and CoPP?

<details><summary>Answer</summary>

An iACL filters traffic on an interface (data plane) before it is forwarded or punted, typically at the network edge. CoPP applies an MQC policy to traffic already punted to the route processor, from any interface, and rate-limits it per class.

</details>

**Q4.** Why does loose uRPF without `allow-default` break a single-homed Internet edge?

<details><summary>Answer</summary>

Internet sources are reachable only via the default route, and uRPF ignores the default route unless `allow-default` is configured, so every Internet-sourced packet fails the check.

</details>

**Q5.** Which uRPF mode is appropriate on a campus-facing interface of a single-homed edge router?

<details><summary>Answer</summary>

Strict mode (`reachable-via rx`): all legitimate sources behind that interface are routed back out the same interface.

</details>

**Q6.** A printer has no 802.1X supplicant. How can the port still enforce access control?

<details><summary>Answer</summary>

With MAB: after 802.1X times out (or in the configured order), the switch sends the printer's MAC address to RADIUS as the identity; ISE authorizes it (often using profiling) and returns a VLAN/ACL.

</details>

**Q7.** What does the 802.1X host mode `multi-auth` allow?

<details><summary>Answer</summary>

Multiple endpoints on the same port, each individually authenticated (one in the voice domain, any number in the data domain).

</details>

**Q8.** What does MACsec protect, and where?

<details><summary>Answer</summary>

It encrypts and integrity-protects Ethernet frames hop by hop (802.1AE, AES-GCM) — between a host and its switch (keys from 802.1X via MKA) or between switches. Traffic is decrypted at every MACsec-capable hop.

</details>

**Q9.** Why should you start a CoPP deployment with `exceed-action transmit`?

<details><summary>Answer</summary>

To baseline real traffic rates per class without dropping anything, then set policing rates and switch to `drop` once you know legitimate peaks — otherwise you risk dropping routing or management traffic.

</details>

**Q10.** In TrustSec, what are the three functions and which protocol propagates tags across devices that cannot tag inline?

<details><summary>Answer</summary>

Classification, propagation and enforcement. SXP (SGT Exchange Protocol) propagates IP-to-SGT mappings over TCP where inline tagging is unsupported.

</details>

## Labs

| Lab | Description |
|---|---|
| [encor-lab-14-01-infrastructure-security](labs/encor-lab-14-01-infrastructure-security/README.md) | Edge router with TACACS+/RADIUS AAA, VTY hardening, iACL, CoPP, strict/loose uRPF and NAT; access switch with 802.1X + MAB and CoA. |
| [encor-lab-14-02-device-access-local-radius](labs/encor-lab-14-02-device-access-local-radius/README.md) | Fundamentals — local users and privilege levels, secured lines, SSH, login block-for, AAA with RADIUS (FreeRADIUS) and local fallback. |
| [encor-lab-14-03-acl-copp-fundamentals](labs/encor-lab-14-03-acl-copp-fundamentals/README.md) | Fundamentals — standard, extended, named and time-based ACLs; first CoPP policy with police/monitor and verification. |
| [encor-lab-14-04-tacacs-command-authorization](labs/encor-lab-14-04-tacacs-command-authorization/README.md) | Intermediate — TACACS+ (tac_plus) per-command authorization and accounting vs RADIUS, fallback behaviour, packet comparison. |
| [encor-lab-14-05-edge-iacl-ipv6-copp-tuning](labs/encor-lab-14-05-edge-iacl-ipv6-copp-tuning/README.md) | Intermediate — object-group infrastructure ACL, IPv6 edge ACL with ND, dual-stack CoPP tuning for BGP/OSPF/ND. |
| [encor-lab-14-06-securing-restconf-https-aaa](labs/encor-lab-14-06-securing-restconf-https-aaa/README.md) | Fundamentals — REST API security: HTTPS-only RESTCONF, trustpoint and TLS version, AAA authz, API access-class, secure Python client. |
| [encor-lab-14-07-api-token-rbac-rate-limit](labs/encor-lab-14-07-api-token-rbac-rate-limit/README.md) | Intermediate — REST API tokens, expiry, RBAC, rate limiting and audit with a mock controller and resilient Python client. |
| [encor-lab-14-08-mtls-api-gateway-troubleshooting](labs/encor-lab-14-08-mtls-api-gateway-troubleshooting/README.md) | Advanced — mutual-TLS API gateway (nginx) with lab CA, CRL, per-identity authorization and rate limits; certificate troubleshooting tickets. |
| [encor-lab-14-09-zbfw-layered-threat-defense](labs/encor-lab-14-09-zbfw-layered-threat-defense/README.md) | Fundamentals — layered threat defense with IOS XE zone-based firewall, self zone, anti-spoofing, logging; NGFW gap analysis. |
| [encor-lab-14-10-endpoint-security-fundamentals](labs/encor-lab-14-10-endpoint-security-fundamentals/README.md) | Fundamentals — endpoint security controls on Linux (host firewall, ClamAV, auditd, posture script) plus DHCP snooping/DAI/port security. |
| [encor-lab-14-11-open-source-ngfw-ips-dns-layer](labs/encor-lab-14-11-open-source-ngfw-ips-dns-layer/README.md) | Intermediate — NGFW functions with nftables + Suricata inline (app-ID, SNI/URL filtering, IPS, file hash) and protective DNS. |
| [encor-lab-14-12-endpoint-telemetry-nac-quarantine](labs/encor-lab-14-12-endpoint-telemetry-nac-quarantine/README.md) | Intermediate — EDR-style telemetry and posture drive MAB/RADIUS VLAN assignment and CoA quarantine via a Python decision engine. |
| [encor-lab-14-13-integrated-threat-response](labs/encor-lab-14-13-integrated-threat-response/README.md) | Advanced — end-to-end threat response: IPS alert → incident record → IOC block → CoA quarantine; five-fault troubleshooting. |
| [encor-lab-14-14-macsec-fundamentals-linux](labs/encor-lab-14-14-macsec-fundamentals-linux/README.md) | Fundamentals — MACsec with static SAKs and MKA PSK on Linux; SecTAG/ICV on the wire, MTU overhead, replay and attacker tests. |
| [encor-lab-14-15-trustsec-sgt-sgacl-inline-tagging](labs/encor-lab-14-15-trustsec-sgt-sgacl-inline-tagging/README.md) | Intermediate — TrustSec on IOS XE: static SGT classification, inline tagging, SGACL matrix enforcement and counters. |
| [encor-lab-14-16-trustsec-sxp-matrix-macsec-design](labs/encor-lab-14-16-trustsec-sxp-matrix-macsec-design/README.md) | Advanced — SXP propagation, default-deny SGT matrix as code with validator/drift check, MACsec placement design, multi-fault troubleshooting. |

## References

- Cisco Guide to Harden Cisco IOS Devices — <https://www.cisco.com/c/en/us/support/docs/ip/access-lists/13608-21.html>
- Control Plane Policing Implementation Best Practices — <https://www.cisco.com/c/en/us/about/security-center/copp-best-practices.html>
- RFC 8907 — TACACS+ Protocol — <https://www.rfc-editor.org/rfc/rfc8907>
- RFC 2865 — RADIUS — <https://www.rfc-editor.org/rfc/rfc2865>
- RFC 3704 — Ingress Filtering for Multihomed Networks (uRPF) — <https://www.rfc-editor.org/rfc/rfc3704>
- RFC 5176 — Dynamic Authorization Extensions to RADIUS (CoA) — <https://www.rfc-editor.org/rfc/rfc5176>

## ملخص بالعربية

تغطي هذه الوحدة أمن البنية التحتية للشبكة. التحكم بالوصول إلى الأجهزة يبدأ بحسابات محلية مشفّرة بـ **scrypt** (type 9)،
و SSH فقط على خطوط VTY مع **access-class**، ثم **AAA**: يُستخدم **TACACS+** (TCP 49، يشفّر كامل الحزمة، يفوّض كل أمر على حدة)
لإدارة الأجهزة، ويُستخدم **RADIUS** (UDP 1812/1813) للوصول إلى الشبكة مثل 802.1X. يجب إبقاء `local` كآخر طريقة في الـ method list
لأن الطريقة التالية تُجرَّب فقط عند عدم استجابة الخادم وليس عند الرفض.

حماية البنية التحتية تتم بثلاث أدوات: **iACL** على واجهة الإنترنت لمنع العناوين المزيّفة وحماية عناوين الموجّه نفسه،
و **CoPP** لتحديد معدل الحزم المتجهة إلى المعالج (control plane)، و **uRPF** بوضع strict على الواجهات الداخلية
وبوضع loose مع `allow-default` على حافة الإنترنت.

التحكم بالوصول إلى الشبكة (**NAC**) يستخدم **802.1X** للأجهزة التي تملك supplicant، و **MAB** للطابعات وأجهزة IoT،
و **WebAuth** للضيوف، مع **CoA** لتغيير صلاحيات الجلسة. مكوّنات التصميم الأمني تشمل الـ **NGFW** و **TrustSec/SGT** و **MACsec** وحماية الأجهزة الطرفية.
