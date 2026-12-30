# Module 03 — Security Architecture

**Scope:** Exam — CompTIA Security+ SY0-801 (V8), domain 3.0 Security Architecture.

Domain 3.0 asks how the shape of an environment decides its security: which architecture model to use and what
each one shifts to the provider, how to place devices and draw zones, how Zero Trust and secure remote access
work, how to manage identities (gMSAs, least privilege, privilege creep), how to protect data in every state and
life-cycle phase, and how resilience and recovery are designed and proven. The module explains every bullet of
objectives 3.1–3.4 in vendor-neutral terms and practises them in fifteen labs built on free tools (nftables,
network namespaces, HAProxy, OpenSSL, WireGuard, Python, Windows Server evaluation).

Related material elsewhere in the repository: network segmentation basics in
[CCST Cybersecurity](../../ccst-cybersecurity/README.md); the SOC view of network and endpoint security in
[CCNA Cybersecurity](../../ccna-cybersecurity/README.md); cryptography, PKI and Zero Trust *principles* in
[module 01](../01-general-security-concepts/README.md).

## Learning Objectives

After this module you can:

- Compare **architecture models** — cloud (public, private, community, hybrid, multicloud, serverless, IaC),
  on-premises, OT, air-gapped, microservices, logical and physical segmentation — and weigh their **technical**
  and **business** considerations (3.1).
- Design **infrastructure**: device placement, security zones, attack surface, diversity; a **Zero Trust
  architecture** with user authentication, device management and application access control; **secure
  communication** (VPN, remote access, tunneling, out-of-band management, file transfer, end-to-end encrypted
  messaging, SSE); **identity management** (gMSAs, least privilege accounts, privilege creep); and appropriate
  **failure modes** (3.2).
- Protect **data** by type, state and classification with masking, hashing, filtering, tokenization, encryption,
  data transpose, de-identification and obfuscation; assign data protection roles; handle, place and geofence
  data; manage its life cycle; meet compliance categories (3.3).
- Build **resilience and recovery**: sites, platform diversity, redundancy and power, storage, backups, testing,
  disaster recovery, business continuity, capacity planning, and RTO/RPO/MTTR/MTBF (3.4).

## Exam Mapping

Registry: [comptia-security-plus-sy0-801](../../../certifications/comptia-security-plus-sy0-801.yaml). Domain 3.0
weighs 19 % of the exam according to the official objectives document. Topic letters are this project's lettering
of CompTIA's bullets (see the registry note).

| Topic | Official bullet (abridged) | Theory | Labs (F = fundamentals, I = intermediate, A = advanced) |
|---|---|---|---|
| 3.1.a | Architecture and infrastructure concepts | [3.1.a](#31a-architecture-and-infrastructure-concepts) | F 03-01, I 03-07, A 03-12 |
| 3.1.b | Technical considerations | [3.1.b](#31b-technical-considerations) | F 03-01, I 03-07, A 03-12 |
| 3.1.c | Business considerations | [3.1.c](#31c-business-considerations) | F 03-01, I 03-07, A 03-12 |
| 3.2.a | Infrastructure considerations: placement, zones, attack surface, diversity | [3.2.a](#32a-infrastructure-considerations) | F 03-02, I 03-07, I 03-08, A 03-12, A 03-13 |
| 3.2.b | Zero Trust architecture | [3.2.b](#32b-zero-trust-architecture) | F 03-02, I 03-08, A 03-13 |
| 3.2.c | Secure communication/access | [3.2.c](#32c-secure-communication-and-access) | F 03-02, I 03-08, A 03-12, A 03-13 |
| 3.2.d | Identity management: gMSAs, least privilege accounts, privilege creep | [3.2.d](#32d-identity-management) | F 03-03, I 03-09, A 03-12 |
| 3.2.e | Failure modes | [3.2.e](#32e-failure-modes) | F 03-02, I 03-08, A 03-12, A 03-13 |
| 3.3.a | Data types | [3.3.a](#33a-data-types-and-33b-data-states) | F 03-04, I 03-10, A 03-14 |
| 3.3.b | Data states | [3.3.b](#33a-data-types-and-33b-data-states) | F 03-04, I 03-10, A 03-14 |
| 3.3.c | Data classifications | [3.3.c](#33c-data-classifications) | F 03-04, I 03-10, A 03-14 |
| 3.3.d | Methods used to secure data | [3.3.d](#33d-methods-used-to-secure-data) | F 03-04, I 03-10, I 01-09, A 03-14 |
| 3.3.e | Data protection roles | [3.3.e](#33e-data-protection-roles) | F 03-04, I 03-10, A 03-14 |
| 3.3.f | Data handling | [3.3.f](#33f-data-handling) | F 03-04, I 03-10, A 03-14 |
| 3.3.g | Data management life cycle | [3.3.g](#33g-data-management-life-cycle) | F 03-04, I 03-10, A 03-14 |
| 3.3.h | Data compliance | [3.3.h](#33h-data-compliance) | F 03-04, I 03-10, A 03-14 |
| 3.4.a | Site considerations | [3.4.a](#34a-site-considerations) | F 03-06, I 03-11, A 03-15 |
| 3.4.b | Platform diversity | [3.4.b](#34b-platform-diversity) | F 03-06, I 03-11, A 03-15 |
| 3.4.c | Redundancy strategies and solutions | [3.4.c](#34c-redundancy-strategies-and-solutions) | F 03-06, I 03-11, A 03-15 |
| 3.4.d | Storage | [3.4.d](#34d-storage) | F 03-05, I 03-11, A 03-15 |
| 3.4.e | Backups | [3.4.e](#34e-backups) | F 03-05, I 03-11, A 03-15 |
| 3.4.f | Testing | [3.4.f](#34f-testing) | F 03-06, I 03-11, A 03-15 |
| 3.4.g | Disaster recovery | [3.4.g](#34g-disaster-recovery-and-34h-business-continuity) | F 03-05, I 03-11, A 03-15 |
| 3.4.h | Business continuity | [3.4.h](#34g-disaster-recovery-and-34h-business-continuity) | F 03-06, I 03-11, A 03-15 |
| 3.4.i | Capacity planning | [3.4.i](#34i-capacity-planning) | F 03-06, I 03-11, A 03-15 |
| 3.4.j | Recovery metrics | [3.4.j](#34j-recovery-metrics) | F 03-05, I 03-11, A 03-15 |

Lab 01-09 lives in [module 01](../01-general-security-concepts/README.md) and adds intermediate practice for 3.3.d.

## Key Concepts

### 3.1.a Architecture and infrastructure concepts

**Cloud deployment models**

| Model | Who uses it | Typical reason | Security note |
|---|---|---|---|
| Public | Any customer of the provider | Elastic scale, no hardware | Shared responsibility; misconfiguration is the top risk |
| Private | One organisation (on its own or hosted hardware) | Control, sovereignty | Same operating burden as on-premises |
| Community | Organisations with shared needs (e.g. public sector, healthcare) | Shared compliance requirements | Governance among members |
| Hybrid | Mix of on-premises/private and public | Keep some data local, burst to cloud | Consistent identity and policy across both is hard |
| Multicloud | Several public providers | Resilience, avoid lock-in, best-of-breed | More skills, more consoles, more misconfiguration chances |

**Service models and responsibility**: IaaS (customer manages OS and up), PaaS (customer manages code and data),
SaaS (customer manages data, identities and configuration). **Serverless** (functions/managed services) moves OS,
runtime and scaling to the provider; the customer still owns code, identities, permissions and data.

**Infrastructure as code (IaC)** describes infrastructure in versioned files (Terraform, Ansible, CloudFormation,
Kubernetes manifests). Benefits: repeatability, peer review, automated policy checks, drift detection, fast
rebuild after an incident. Risks: secrets in code, one bad merge deployed everywhere (lab 03-07).

**On-premises** infrastructure gives full control and full responsibility (hardware, power, cooling, physical
security). **OT** (operational technology: ICS, SCADA, PLCs, medical devices) prioritises availability and safety,
uses long-lived systems that are hard to patch and protocols without authentication — segment it and restrict who
can reach it. An **air-gapped network** has no network path to other networks; data crosses only via controlled
media, so removable-media control and supply chain become the main risks.

**Microservices** split an application into small independently deployed services. Pros: independent scaling and
updates, smaller blast radius per service. Cons: many east-west connections, many identities and secrets, more
complex monitoring — answer with service-to-service authentication (mTLS), micro-segmentation and central logging.

**Logical segmentation** separates traffic with configuration: VLANs, VRFs, subnets with ACLs, security groups,
host firewalls, Kubernetes network policies. **Physical segmentation** uses separate hardware and cabling. Logical
is cheap and flexible but one misconfiguration from failure; physical is stronger and more expensive (lab 03-01).

```mermaid
flowchart LR
    subgraph Logical
      SW["One switch"] --- V10["VLAN 10 IT"]
      SW --- V20["VLAN 20 OT"]
    end
    subgraph Physical
      S1["Switch A"] --- IT["IT"]
      S2["Switch B"] --- OT["OT"]
    end
    AG["Air gap: no link at all"]
```

### 3.1.b Technical considerations

| Consideration | Questions to ask |
|---|---|
| Availability | What uptime does the model offer (SLA) and what does the business need? |
| Resilience | How does it survive component, zone or region failures? |
| Proprietary vs open source | Lock-in, licence cost, transparency, vendor support, community patch speed |
| Usability | Can staff operate it securely? Complex security gets bypassed |
| Responsibility | Which tasks stay with us in the shared responsibility model? |
| Compute | CPU/GPU/memory needs; specialised hardware; latency |
| Power requirements | On-premises power and cooling capacity; edge sites; generator |
| Ease of recovery | Can we rebuild from code and backups? How fast? |

### 3.1.c Business considerations

| Consideration | Meaning |
|---|---|
| Data sovereignty | Data is subject to the laws of the country where it is stored; regulations may require in-country storage |
| Data classification | Higher classifications restrict models, regions and providers |
| Cost | Capital vs operating expense, egress fees, staff skills |
| Ownership | Who owns the hardware, the data, the keys — and who can access them |
| Environmental requirements | Climate, power, cooling, physical risks; sustainability goals |
| Scalability | Ability to grow or shrink with demand (elasticity) |
| Risk | Overall risk appetite: concentration risk on one provider, vendor viability, regulatory risk |

Legal and safety requirements are **filters**; cost and convenience are **weights** (lab 03-01).

### 3.2.a Infrastructure considerations

**Security zones** group systems with the same trust level and exposure; traffic between zones passes a control
point. Common zones: outside/Internet, DMZ (screened subnet), internal users, servers/data, management, OT, guest,
VPN. **Device placement** follows exposure: Internet-facing services in the DMZ, data behind them, management
reachable only from a management zone or bastion, sensors where they see the traffic they must inspect.

```mermaid
flowchart LR
    I["Internet"] --> FW["Firewall"]
    FW --> DMZ["DMZ: reverse proxy, web"]
    FW --> U["Users"]
    DMZ --> APP["App zone"] --> DATA["Data zone"]
    M["Management / bastion"] -.-> DMZ & APP & DATA & FW
```

**Attack surface** = every reachable interface (listening ports, APIs, admin panels, accounts, physical ports)
multiplied by who can reach it. Reduce both: remove services, restrict reachability, require authentication.
**Diversity** (defense through heterogeneity) — different vendors or technologies at successive layers — prevents
one vulnerability from defeating every layer; it costs skills and complexity (see also 3.4.b).

### 3.2.b Zero Trust architecture

Zero Trust architecture (as described in NIST SP 800-207) replaces network-location trust with a decision per
request:

```mermaid
flowchart LR
    S["Subject: user + device"] --> PEP["Policy enforcement point"]
    PEP <--> PDP["Policy decision point<br/>(policy engine + administrator)"]
    IdP["Identity provider (MFA)"] --> PDP
    MDM["Device management (inventory, health)"] --> PDP
    TI["Threat intel, logs"] --> PDP
    PEP --> R["Resource / application"]
```

| Component in the objectives | Practice |
|---|---|
| User authentication | Strong, phishing-resistant MFA through a central IdP; short-lived tokens; continuous re-evaluation |
| Device management — inventory | Only known devices (certificates bound to inventory records) |
| Device management — health | Patch level, disk encryption, EDR running, recent check-in; stale data = unknown |
| Application access control | Per-application policy (role, device level, MFA, context); applications reachable only through the PEP |

Labs 03-08 (build) and 03-13 (bypass hunt) show the two classic failures: paths around the PEP and identity
asserted by headers the client can forge.

### 3.2.c Secure communication and access

| Term | Meaning | Example |
|---|---|---|
| VPN | Encrypted tunnel over an untrusted network | IPsec site-to-site, WireGuard/TLS remote access |
| Remote access | Users reaching internal resources from outside | VPN, ZTNA, VDI, bastion |
| Tunneling | Encapsulating traffic in another protocol | IPsec ESP, WireGuard, TLS, SSH port forwarding; split vs full tunnel |
| User management | Lifecycle of accounts: joiner, mover, leaver; reviews | Automated provisioning from HR, quarterly reviews |
| User access — least privilege | Only the access needed, for as long as needed | Per-app access, JIT admin, chrooted SFTP |
| End-to-end encrypted messaging | Only endpoints hold the keys; the provider relays ciphertext | Signal protocol apps; MLS-based messaging |
| Out-of-band management | Management over a separate network/path from production | Dedicated management VLAN, console servers, iDRAC/iLO on an isolated network, bastion |
| File transfer | Secure exchange of files | SFTP/FTPS instead of FTP; managed file transfer with logging |
| Security Service Edge (SSE) | Cloud-delivered security functions close to users | ZTNA, secure web gateway, CASB, often FWaaS; SASE = SSE + SD-WAN |

**VPN vs ZTNA:** a VPN connects a device to a network once; ZTNA connects a user and device to one application per
decision, hiding everything else (lab 03-08).

### 3.2.d Identity management

**Group Managed Service Accounts (gMSAs)** are Active Directory accounts for services whose 240-character password
is generated and rotated by AD (default 30 days) and retrievable only by the computers listed in
`PrincipalsAllowedToRetrieveManagedPassword`. They remove human-known, never-changing service passwords and blunt
Kerberoasting. Requirements: a KDS root key, the host in the allowed group (fresh computer ticket), matching
Kerberos encryption types, the service configured as `DOMAIN\name$` with no password.

**Least privilege access accounts**: separate daily and administrative identities, delegation on the OU or resource
instead of Domain Admins, tiering (control plane, servers, workstations), Protected Users for privileged accounts,
just-in-time elevation.

**Privilege creep** is the accumulation of rights as people change roles. Controls: role baselines, joiner-mover-
leaver automation, periodic access reviews of *effective* (nested) membership, expiry dates on temporary access
(labs 03-03, 03-09).

### 3.2.e Failure modes

| Mode | Behaviour on failure | Prioritises | Typical use |
|---|---|---|---|
| Fail-open | Traffic/access continues without the control | Availability, safety | Monitoring taps, IPS before life-critical systems (with alerting), fire-exit doors (fail-safe) |
| Fail-closed | Traffic/access stops | Confidentiality, integrity | Firewalls, access-control decisions, payment networks, data-centre doors (fail-secure) |

Decide per device from the CIA priority **and** life safety; document the decision; protect the control plane so
that a failure does not expose management. In physical security the terms are fail-safe (unlocks, people can exit)
and fail-secure (stays locked). An access-control PEP that fails open when its posture feed is down is a
vulnerability (lab 03-13).

### 3.3.a Data types and 3.3.b Data states

| Type | Examples | Protection challenge |
|---|---|---|
| Structured | Database tables, CSV, spreadsheets | Easy to search and classify; large volumes leak at once |
| Unstructured | Documents, e-mail, chat, images, scans | Hard to find and classify; needs content inspection |

| State | Where | Controls |
|---|---|---|
| At rest | Disks, databases, backups, object storage, USB | Encryption (disk, database, field), access control, tokenization |
| In transit | Networks, APIs, e-mail, replication | TLS, IPsec/VPN, SSH, signed and encrypted mail |
| In use | Memory, applications, screens | Least privilege, masking in UIs, secure enclaves/confidential computing, DLP on endpoints |

### 3.3.c Data classifications

| Label | Usual meaning |
|---|---|
| Public | Approved for release |
| Sensitive | Business-sensitive or personal; limited audience (often called internal) |
| Confidential | Damage if disclosed; need-to-know |
| Restricted | Highest commercial level; regulated data (cards, health), strict handling |
| Critical | Essential to operations — a criticality (availability) label rather than secrecy |
| Secret / Top secret | Government levels for serious / exceptionally grave damage to national security |

Commercial and government schemes differ; what matters is that every level has defined handling rules
(labs 03-04, 03-10).

### 3.3.d Methods used to secure data

| Method | How | Reversible? |
|---|---|---|
| Masking | Hide part of a value (`**** 7899`) | Display only; original still stored |
| Hashing | One-way digest (keyed HMAC for pseudonyms) | No (but small value spaces are brute-forced if unkeyed) |
| Filtering | Inspect and block content (DLP, web/mail filters) | — |
| Tokenization | Replace with a random token; mapping in a separate vault | Only via the vault |
| Encryption | Cipher with a key | With the key |
| Data transpose | Reorder/swap values or columns so records no longer line up | Not without the permutation |
| De-identification | Remove or generalise identifiers and quasi-identifiers (k-anonymity) | Ideally not |
| Obfuscation | Make data hard to understand (encoding, scrambling) | Usually yes — not a strong control |

### 3.3.e Data protection roles

| Role | Responsibility |
|---|---|
| Data owner | Senior business person accountable for the data; sets classification and approves access |
| Data custodian | Implements the controls: storage, backup, encryption, access configuration |
| Data steward | Data quality, metadata, labels, correct use |
| Data operator | Uses and processes the data day to day within the rules |
| Data controller | Legal entity deciding why and how personal data is processed (privacy law term) |
| Data subprocessor | Third party engaged by a processor to process data; must be approved and bound by the same terms |

(The *data processor* processes on behalf of the controller; a subprocessor is the processor's own supplier.)

### 3.3.f Data handling

| Item | Practice |
|---|---|
| Endpoints | Where data may be stored or opened: managed devices only, USB control, endpoint DLP, full-disk encryption |
| Marking and labeling | Visible marking (header, watermark) and machine-readable labels (metadata) that tools enforce |
| Geofencing | Allow or deny access or storage based on geographic location (device location, not VPN exit) |
| Data location | Where data physically resides (country, region, site) — sovereignty |
| Data placement | Which system, zone or segment holds it (e.g. restricted data only in the encrypted share, never in temp buckets) |

### 3.3.g Data management life cycle

```mermaid
flowchart LR
    C["Creation<br/>classify at birth"] --> M["Management<br/>store, protect, label, access"] --> D["Distribution<br/>share by approved channels"] --> R["Retention<br/>keep as long as required"] --> X["Disposal<br/>secure deletion, crypto-erase, destruction"]
```

Disposal methods: overwriting (HDDs), crypto-erase (destroy the key), degaussing, shredding/pulverising, with a
certificate of destruction for media. Legal holds suspend disposal.

### 3.3.h Data compliance

| Category | Examples of obligations |
|---|---|
| Standards | ISO/IEC 27001 (ISMS), ISO/IEC 27701 (privacy), PCI DSS (payment cards), NIST frameworks |
| Health data | Health privacy laws and sector regulations; strict access and audit |
| Personal information | Privacy laws: lawful basis, minimisation, data subject rights, breach notification |
| Financial | Card data (PCI DSS), banking and accounting retention rules |
| Child/minor data | Stronger consent and protection requirements in many jurisdictions |
| Intellectual property | Trade secrets, patents, copyrights — confidentiality and access control |
| Legal data | Privileged communications, litigation holds, e-discovery |

Laws differ by jurisdiction; this module names categories, not legal advice.

### 3.4.a Site considerations

| Site | Ready state | Typical RTO | Cost |
|---|---|---|---|
| Hot | Running replica, near-real-time data | Minutes to hours | Highest |
| Warm | Hardware ready, data restored from backup or delayed replication | Hours to a day | Medium |
| Cold | Space, power, cooling only | Days to weeks | Lowest |
| Cloud (pilot light / warm standby) | IaC + replicated data, compute started on demand | Hours | Pay mostly when used |

**Environmental** considerations: distance from the primary (far enough for regional disasters, close enough for
latency and staff), different flood zone, power grid and seismic area, climate, physical security.

### 3.4.b Platform diversity

Using different **vendor platforms**, **hardware** and **virtualization** technologies so that one flaw, bad
update or supply-chain problem does not take out every system. Trade-off: more skills, patching, testing and
integration effort; differences between sites must be tested (lab 03-15 inject I3).

### 3.4.c Redundancy strategies and solutions

| Solution | Protects against |
|---|---|
| Load balancing | Server failure, overload; health checks remove failed members |
| Clustering | Node failure (active/passive, active/active), shared state |
| Autoscaling | Demand spikes, failed instances replaced automatically |
| High availability | Device failure (firewall/LB pairs, VRRP) |
| Multicloud systems | Provider or region outage |
| UPS | Short outages, bridges to the generator, clean shutdown |
| Redundant power supply (RPS) | PSU failure; feed from two circuits/PDUs |
| Power generator | Long outages; needs fuel contracts and load tests |
| Surge protector | Voltage spikes |

### 3.4.d Storage

RAID (1 mirroring, 5/6 parity, 10 striped mirrors) survives disk failures; snapshots give fast point-in-time
rollback; replication (synchronous = no data loss but latency, asynchronous = lag) copies data to another system or
site; NAS/SAN centralise storage; object storage with object lock provides immutability. None of these replace
backups: deletion, corruption and ransomware replicate (labs 03-05, 03-11).

### 3.4.e Backups

| Item | Practice |
|---|---|
| Types | Full; incremental (since last backup — small, long restore chain); differential (since last full — grows, short chain); snapshot |
| Retention | How long and how many generations (GFS: daily/weekly/monthly), from legal and business requirements |
| Immutability | Backups that cannot be altered or deleted before expiry: object lock, WORM, offline media, separate credentials |
| Scope | What is included (data, system state, configurations, keys) and excluded — verify against the source inventory |
| Restoration testing | Regular restores with integrity checks and timing; a backup never restored is not a control |

Rule of thumb 3-2-1-1-0: three copies, two media, one off-site, one offline/immutable, zero errors in restore
tests. Encrypted backups need their keys available at the recovery site.

### 3.4.f Testing

| Test | What it proves |
|---|---|
| Tabletop / simulation | People and decisions: who does what, with injects; no systems touched |
| Failover | Systems actually switch to redundant components or sites; measure RTO/RPO |
| Parallel processing | The recovery site processes real input alongside production and results are compared before relying on it |
| Full interruption | Production is shut down and the DR site takes over (rare, highest risk) |

### 3.4.g Disaster recovery and 3.4.h Business continuity

**Disaster recovery (DR)** restores IT services after a disruption: DR plan, runbooks, roles, sites, data sources,
communication, return to primary. **Business continuity (BC)** keeps essential business functions running during
and after a disruption, including non-IT measures: manual workarounds, alternate staff and locations, supplier
arrangements, customer communication. The **business impact analysis (BIA)** identifies critical functions,
maximum tolerable downtime and the RTO/RPO each needs; DR is part of BC.

### 3.4.i Capacity planning

Ensure enough resources for normal load, growth and failure conditions across **people** (trained staff, on-call
depth), **technology** (servers, licences, bandwidth) and **infrastructure** (space, power, cooling). Plan N+1 or
headroom so that one failure does not overload the rest; include the DR site's capacity and post-outage backlog.

### 3.4.j Recovery metrics

| Metric | Definition | Example |
|---|---|---|
| RTO — recovery time objective | Maximum acceptable time to restore a service | 4 h for the shop |
| RPO — recovery point objective | Maximum acceptable data loss measured in time | 1 h of orders |
| MTTR — mean time to repair | Average time to restore after a failure | Total repair time / number of failures |
| MTBF — mean time between failures | Average operating time between failures | (Operating time) / number of failures |

Availability ≈ MTBF / (MTBF + MTTR). RTO and RPO are targets from the BIA; MTTR and MTBF are measured (lab 03-05).

```mermaid
flowchart LR
    LB["Last good copy"] -- "RPO: data lost" --> F["Failure"] -- "RTO: downtime" --> R["Service restored"]
```

## Configuration Reference

```bash
# --- Segmentation and zones (nftables) ---
nft add table inet fw
nft add chain inet fw forward '{ type filter hook forward priority filter; policy drop; }'
nft add rule inet fw forward ct state established,related accept
nft add rule inet fw forward iifname "o-dmz" oifname "o-srv" ip daddr 10.0.100.20 tcp dport 5432 accept

# --- Remote access (WireGuard) and out-of-band SSH ---
umask 077; wg genkey | tee private.key | wg pubkey > public.key
wg-quick up wg0                                   # AllowedIPs: /32 per peer on the server side
ssh -J bastion.corp.example.com admin@db01        # ProxyJump through the management bastion

# --- Load balancing with health checks (HAProxy) ---
#   option httpchk GET /health ; default-server inter 1s fall 2 rise 2 ; server web3 ... backup
haproxy -c -f /etc/haproxy/haproxy.cfg

# --- Data protection ---
age -R dpo.pub -o file.age file && shred -u file   # encrypt to the owner's key, delete plaintext
sha256sum -c SHA256SUMS                            # backup integrity / restoration test
sudo chattr +i /backup/*.age                       # local immutability demo (real: object lock/WORM)
```

```powershell
# --- gMSA (Windows Server) ---
Add-KdsRootKey -EffectiveImmediately                                   # production: wait 10 h for replication
New-ADServiceAccount gmsa-report -DNSHostName report.corp.example.com `
    -PrincipalsAllowedToRetrieveManagedPassword GG-gMSA-Report-Hosts
Install-ADServiceAccount gmsa-report; Test-ADServiceAccount gmsa-report  # on the member server
Add-ADGroupMember 'Protected Users' adm-amira                            # least-privilege admin account
```

## Verification Commands

| Command | What to look for |
|---|---|
| `nft list ruleset` | Default `policy drop`, explicit inter-zone flows, no destination-less accept rules |
| `ss -tlnp` (per host/namespace) | Only required listeners; no wildcard debug ports |
| `wg show` | Peers with `/32` allowed IPs, recent handshakes |
| `sshd -T` | `permitrootlogin no`, `passwordauthentication no`, `allowtcpforwarding no` (or scoped) |
| HAProxy stats page / `echo "show stat" \| socat ...` | Member states UP/DOWN, backup server use |
| `Get-ADServiceAccount -Properties PrincipalsAllowedToRetrieveManagedPassword` | Only the intended host group |
| `Test-ADServiceAccount` / `klist -li 0x3e7` | gMSA usable; computer ticket includes the group |
| `setspn -Q <SPN>` | Exactly one account per SPN |
| `sha256sum -c`, restore test with timing | Integrity, scope, measured restore time |
| `cat /proc/mdstat` | RAID state (degraded/rebuilding) |

## Troubleshooting

| Symptom | Likely cause | Check |
|---|---|---|
| Users reach an application although the PEP denies them | Network path around the PEP | Router/firewall rules to the app; app bind address |
| Application trusts a forged identity | Identity header accepted from clients | PEP header stripping; app trusts only the PEP (mTLS) |
| Admin access works from unhealthy devices | Device level too low or fail-open on stale posture | Policy `device` requirement and failure mode |
| `Test-ADServiceAccount` returns False | Host not in allowed group / old ticket / encryption types | Group membership, `klist purge -li 0x3e7`, `msDS-SupportedEncryptionTypes` |
| Service logon failure with gMSA | Name without `$` or password set | Service `StartName` |
| Failover loses data | Async replication lag | Replication interval/lag monitoring, RPO vs mode |
| Failover slower than planned | Detection thresholds, DNS TTL, manual steps | Critical path of the runbook |
| Backup restore fails | Corruption, missing scope, missing key at DR site | `sha256sum -c`, inventory vs manifest, key escrow |
| DLP misses obvious data | Pattern too narrow, case-sensitive markings, wildcard allow-lists | Test with known samples |

```mermaid
flowchart TD
    A["Recovery target missed"] --> B{"RTO or RPO?"}
    B -- RTO --> C{"Detection slow?"}
    C -- yes --> D["Tune health checks, monitoring, alerting"]
    C -- no --> E{"Manual / dependent steps?"}
    E -- yes --> F["Automate, parallelise, fix dependencies, lower DNS TTL"]
    E -- no --> G["Capacity or platform issue at DR site"]
    B -- RPO --> H{"Newest usable copy too old?"}
    H -- replication --> I["Lower lag / sync replication; monitor lag"]
    H -- backup --> J["More frequent immutable backups; verify; keys at DR site"]
```

## Knowledge Check

**Q1.** A function-as-a-service workload is compromised through an over-permissive role. Which party was
responsible for that role in the shared responsibility model?

<details><summary>Answer</summary>

The customer. In serverless the provider runs the OS, runtime and scaling, but identities, permissions, code and
data remain the customer's responsibility.

</details>

**Q2.** Why is logical segmentation "one misconfiguration away" from failure, and what does physical
segmentation cost in return?

<details><summary>Answer</summary>

Logical separation (VLANs, ACLs, security groups) depends on configuration on shared hardware — one wrong port or
rule bridges the segments. Physical separation needs separate hardware and cabling: higher cost, less flexibility,
slower change and recovery.

</details>

**Q3.** A hospital requires all patient data to stay in-country. Which 3.1 consideration is this, and is it a weight
or a filter in an architecture decision?

<details><summary>Answer</summary>

Data sovereignty (business consideration). It is a filter: models or regions that cannot meet it are excluded,
not scored lower.

</details>

**Q4.** Name the three inputs a Zero Trust policy decision point evaluates in the Security+ objectives and one
failure that defeats each.

<details><summary>Answer</summary>

User authentication (stolen or long-lived tokens, no MFA), device management — inventory and health (stale posture
accepted, fail-open), application access control (applications reachable around the PEP, forged identity
headers).

</details>

**Q5.** Compare a full-tunnel VPN with ZTNA in one sentence each, and name the SSE functions.

<details><summary>Answer</summary>

A VPN gives a device network-level access after one connect-time decision; ZTNA gives a user and device access to
one application per request with continuous checks. SSE combines ZTNA, a secure web gateway, a CASB and often
FWaaS, delivered from the cloud.

</details>

**Q6.** A service on two servers runs as a domain user in Domain Admins with a password set in 2019. What do you
replace it with, and which three settings must be right for it to work?

<details><summary>Answer</summary>

A group Managed Service Account with only the rights the service needs. Both servers must be in the group allowed
to retrieve the password (with a refreshed computer ticket), Kerberos encryption types must match, and the service
must use `DOMAIN\name$` with an empty password (plus a KDS root key in the forest).

</details>

**Q7.** An inline IPS protects a network of infusion pumps. Should it fail open or closed? A firewall protecting
the card-processing network?

<details><summary>Answer</summary>

The IPS for life-critical devices should usually fail open (bypass) with alerting and compensating segmentation,
because blocking clinical traffic harms patients. The card-processing firewall should fail closed: confidentiality
and integrity outweigh availability there.

</details>

**Q8.** Which data protection method makes an unkeyed SHA-256 of customer numbers unsafe as a pseudonym, and what
fixes it?

<details><summary>Answer</summary>

Hashing of a small, known value space can be recomputed by anyone (dictionary attack). Use a keyed hash (HMAC with
a secret pepper held by the custodian) or tokenization with a separate vault.

</details>

**Q9.** Distinguish data owner, custodian and steward.

<details><summary>Answer</summary>

The owner is accountable and decides classification and access; the custodian implements and operates the
controls (storage, backups, encryption); the steward maintains data quality, metadata and labels.

</details>

**Q10.** Why can a geofence that uses the VPN exit country be bypassed?

<details><summary>Answer</summary>

The VPN concentrator's country reflects where the tunnel ends, not where the user and device are. A user abroad
(or an attacker with stolen credentials) appears to be in the allowed country. Use device location signals.

</details>

**Q11.** Incremental or differential: which restores faster, and which uses less backup space?

<details><summary>Answer</summary>

Differential restores faster (full plus the newest differential); incremental uses less space per backup but a
restore needs the full plus every incremental since.

</details>

**Q12.** A database is replicated synchronously to a second site. Does that meet the backup requirement?

<details><summary>Answer</summary>

No. Synchronous replication gives RPO 0 for site failures but copies deletions, corruption and ransomware
immediately. Separate, immutable, tested backups are still required.

</details>

**Q13.** A server failed five times in a year with a total of 23.5 hours of downtime. Compute MTTR and MTBF
(8,760 h period).

<details><summary>Answer</summary>

MTTR = 23.5 / 5 = 4.7 h. MTBF = (8,760 − 23.5) / 5 ≈ 1,747 h. Availability ≈ 1,747 / (1,747 + 4.7) ≈ 99.73 %.

</details>

**Q14.** A DR runbook's steps add up to 3 hours, but the first real failover took 26 hours. Name a typical cause
outside the IT team's steps.

<details><summary>Answer</summary>

DNS caching: if the record's TTL was 24 hours, clients keep using the old address after the switch. Lower TTLs in
advance; other causes are unavailable keys, untrained staff or capacity shortfalls at the DR site.

</details>

**Q15.** What does a parallel processing test add compared with a failover test?

<details><summary>Answer</summary>

It runs the recovery systems on real input alongside production and compares results, proving correctness of the
recovered environment without switching users over or risking production.

</details>

## Labs

| Lab | Level | Topics | What you do |
|---|---|---|---|
| [01 Architecture Models Decision Matrix](labs/secplus-lab-03-01-architecture-models-decision-matrix/README.md) | 1 Fundamentals | 3.1.a–c | Weighted matrix for eight models with hard filters; logical vs physical segmentation vs air gap in namespaces |
| [02 Zones, Placement and Secure Access](labs/secplus-lab-03-02-zones-placement-secure-access/README.md) | 1 Fundamentals | 3.2.a, 3.2.b, 3.2.c, 3.2.e | Six zones behind nftables, attack surface, fail-open vs fail-closed, WireGuard, bastion, chrooted SFTP |
| [03 gMSA and Least-Privilege Accounts](labs/secplus-lab-03-03-gmsa-least-privilege-accounts/README.md) | 1 Fundamentals | 3.2.d | gMSA for a service, separate delegated admin accounts, privilege-creep report |
| [04 Data Classification and Life Cycle](labs/secplus-lab-03-04-data-classification-lifecycle/README.md) | 1 Fundamentals | 3.3.a–h | Discover, classify, label, encrypt restricted files, dispose of expired records, roles |
| [05 Backups and Recovery Metrics](labs/secplus-lab-03-05-backups-recovery-metrics/README.md) | 1 Fundamentals | 3.4.d, 3.4.e, 3.4.g, 3.4.j | Full/incremental/differential encrypted backups, ransomware restore, immutability, RAID, MTTR/MTBF |
| [06 Redundancy, Sites and Capacity](labs/secplus-lab-03-06-redundancy-sites-capacity/README.md) | 1 Fundamentals | 3.4.a, 3.4.b, 3.4.c, 3.4.f, 3.4.h, 3.4.i | HAProxy failover test, UPS bridging, site selection, capacity forecast |
| [07 IaC Microservices Segmentation](labs/secplus-lab-03-07-iac-microservices-segmentation/README.md) | 2 Intermediate | 3.1.a–c, 3.2.a | Policy-as-code guardrails, rendered micro-segmentation deployed in namespaces, merge-request review, drift |
| [08 Zero Trust Gateway and SSE](labs/secplus-lab-03-08-zero-trust-gateway-sse/README.md) | 2 Intermediate | 3.2.a, 3.2.b, 3.2.c, 3.2.e | mTLS PEP/PDP with token, device posture and app rules; four policy faults |
| [09 Privilege Creep and gMSA Troubleshooting](labs/secplus-lab-03-09-privilege-creep-gmsa-troubleshooting/README.md) | 2 Intermediate | 3.2.d | Nested-group admin paths, gMSA candidates, four gMSA faults on Windows |
| [10 Data Protection Pipeline](labs/secplus-lab-03-10-data-protection-pipeline/README.md) | 2 Intermediate | 3.3.a–h | De-identification with k-anonymity, keyed pseudonyms, transposition, DLP and geofencing faults |
| [11 HA Failover Drill](labs/secplus-lab-03-11-ha-failover-measured-rto-rpo/README.md) | 2 Intermediate | 3.4.a–j | Async vs sync replication, measured RTO/RPO, capacity and site faults |
| [12 Architecture Review Fault Hunt](labs/secplus-lab-03-12-architecture-review-fault-hunt/README.md) | 3 Advanced | 3.1.a–c, 3.2.a, 3.2.c, 3.2.d, 3.2.e | Clinic design package: 15 findings across sovereignty, SPOFs, OT, bastion, vendor VPN, accounts, failure modes |
| [13 Zero Trust Enforcement Bypass Hunt](labs/secplus-lab-03-13-zero-trust-enforcement-bypass-hunt/README.md) | 3 Advanced | 3.2.a, 3.2.b, 3.2.c, 3.2.e | Attack a lab PEP deployment: bypass path, header spoofing, debug port, fail-open; fix in three layers |
| [14 Data Exposure Incident Review](labs/secplus-lab-03-14-data-exposure-incident-review/README.md) | 3 Advanced | 3.3.a–h | Scope a public-bucket exposure, timeline, eleven failed data controls, notification memo |
| [15 Disaster Recovery Exercise](labs/secplus-lab-03-15-disaster-recovery-exercise/README.md) | 3 Advanced | 3.4.a–j | Critical-path RTO, usable-source RPO, damaged backup set, seven injects, corrected plan |

### References

- CompTIA Security+ V8 exam page: <https://www.comptia.org/en-us/certifications/security/v8/>
- NIST SP 800-207 — Zero Trust Architecture: <https://csrc.nist.gov/pubs/sp/800/207/final>
- NIST SP 800-145 — The NIST Definition of Cloud Computing: <https://csrc.nist.gov/pubs/sp/800/145/final>
- NIST SP 800-82 Rev. 3 — Guide to Operational Technology Security: <https://csrc.nist.gov/pubs/sp/800/82/r3/final>
- NIST SP 800-34 Rev. 1 — Contingency Planning Guide for Federal Information Systems: <https://csrc.nist.gov/pubs/sp/800/34/r1/upd1/final>
- NIST SP 800-88 Rev. 1 — Guidelines for Media Sanitization: <https://csrc.nist.gov/pubs/sp/800/88/r1/final>
- NIST SP 800-122 — Guide to Protecting the Confidentiality of PII: <https://csrc.nist.gov/pubs/sp/800/122/final>
- Microsoft Learn — Group Managed Service Accounts overview: <https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/manage/group-managed-service-accounts/group-managed-service-accounts/group-managed-service-accounts-overview>
- WireGuard documentation: <https://www.wireguard.com/>
- HAProxy configuration manual: <https://docs.haproxy.org/2.8/configuration.html>
- nftables wiki: <https://wiki.nftables.org/>

## ملخص بالعربية

تغطي هذه الوحدة المجال الثالث من امتحان CompTIA Security+ SY0-801 وهو **هندسة الأمن**. في الهدف 3.1 نقارن **نماذج
البنية**: السحابة العامة والخاصة والمجتمعية والهجينة والمتعددة، والحوسبة بدون خوادم، والبنية التحتية كرمز (IaC)،
والبنية المحلية، وأنظمة التشغيل الصناعية (OT)، والشبكات المعزولة هوائياً، والخدمات المصغرة، والتقسيم المنطقي
والمادي؛ ونزن الاعتبارات **التقنية** (الإتاحة، المرونة، البرمجيات المملوكة مقابل المفتوحة، سهولة الاستخدام،
المسؤولية المشتركة، الحوسبة، متطلبات الطاقة، سهولة الاستعادة) و**التجارية** (سيادة البيانات، تصنيفها، التكلفة،
الملكية، المتطلبات البيئية، قابلية التوسع، المخاطر). في الهدف 3.2 نصمم **مناطق الأمان** وموضع الأجهزة ونقلل **سطح
الهجوم** ونستخدم التنوع، ونبني **بنية الثقة المعدومة** بنقطة قرار ونقطة تنفيذ تتحققان من هوية المستخدم وجرد الجهاز
وصحته وصلاحية الوصول إلى كل تطبيق؛ ونشرح **الاتصال والوصول الآمن**: الشبكات الافتراضية الخاصة والوصول عن بعد
والأنفاق وإدارة المستخدمين وأقل صلاحية والمراسلة المشفرة من طرف إلى طرف والإدارة خارج النطاق ونقل الملفات الآمن
و**حافة خدمات الأمان (SSE)**؛ و**إدارة الهوية**: حسابات الخدمة المُدارة جماعياً (gMSA) وحسابات أقل صلاحية وتراكم
الصلاحيات؛ و**أنماط الفشل** المفتوح والمغلق مع مراعاة سلامة الأشخاص. في الهدف 3.3 نحمي **البيانات** المنظمة وغير
المنظمة في حالاتها الثلاث (مخزنة، منقولة، قيد الاستخدام)، ونطبق التصنيفات، وطرق الحماية (الإخفاء الجزئي، التجزئة،
التصفية، الترميز بالرموز، التشفير، تبديل البيانات، إزالة الهوية، التمويه)، وأدوار حماية البيانات (المالك، الأمين،
المشرف، المشغل، المتحكم، المعالج من الباطن)، والتعامل مع البيانات (الأجهزة الطرفية، الوسم، السياج الجغرافي، موقع
البيانات وموضعها)، ودورة حياة البيانات، وفئات الامتثال (المعايير، البيانات الصحية، المعلومات الشخصية، المالية،
بيانات القاصرين، الملكية الفكرية، البيانات القانونية). في الهدف 3.4 نبني **المرونة والاستعادة**: المواقع الساخنة
والدافئة والباردة، وتنوع المنصات، والتكرار (موازنة الحمل، العنقدة، التوسع التلقائي، الإتاحة العالية، السحب المتعددة،
مزودات الطاقة غير المنقطعة والمولدات)، والتخزين، والنسخ الاحتياطي (الاحتفاظ، عدم القابلية للتعديل، النطاق، اختبار
الاستعادة)، والاختبار (تجاوز الفشل، المحاكاة، المعالجة المتوازية)، والتعافي من الكوارث، واستمرارية الأعمال، وتخطيط
السعة، ومقاييس الاستعادة RTO وRPO وMTTR وMTBF. تضم الوحدة خمسة عشر معملاً بثلاثة مستويات تُنفَّذ بأدوات مجانية
وبيانات اصطناعية فقط.
