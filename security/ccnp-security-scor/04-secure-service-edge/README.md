# Module 04 — Secure Service Edge (SSE)

**Scope:** Exam — Cisco 350-701 SCOR v2.0, domain 4.0 Secure Service Edge (10 % of the exam).

Part of the [CCNP Security SCOR track](../README.md). This module moves security from the data-centre perimeter to a
cloud service that sits between users and everything they use: the Internet, SaaS and private applications. You learn
what SSE and SASE are, then configure Cisco Secure Access the way the exam expects — **Secure Internet Access** (DNS
layer, Secure Web Gateway, cloud-delivered firewall), **Secure Private Access** (ZTNA, connectors, VPN as a Service),
**DLP and AI guardrails**, and **Investigate** for domain intelligence. Every Cisco step is paired with an open-source
build (unbound RPZ, Squid, mitmproxy, WireGuard, oauth2-proxy, Keycloak, strongSwan) so all labs run for free.

> Cisco dashboard menu names and API paths in this module were written from Cisco's public documentation and can change
> between releases. They are marked "check the user guide for your release" where that matters. Nothing here is an
> official exam fact beyond the objective wording in the registry.

Related: zero-trust principles in [Module 01](../01-security-concepts/README.md); IPsec fundamentals in
[ENARSI 07 — VPN Technologies](../../../ccnp-enterprise/enarsi/07-vpn-technologies/README.md); web and DNS security
concepts in [Security+](../../comptia-security-plus/README.md).

## Learning Objectives

After this module you can:

- **Describe** SSE and SASE: their components, how traffic reaches the service, and how they differ from a
  perimeter-firewall design (4.1).
- **Configure** Secure Internet Access in Cisco Secure Access: identities, DNS policy, Internet access rules, security
  profiles, decryption, destination lists, traffic steering (DNS forwarding, PAC, Secure Client, IPsec network
  tunnels), and verify it in Activity Search (4.2).
- **Configure** Secure Private Access: Resource Connectors and connector groups, private resources, browser-based and
  client-based ZTNA, VPN as a Service, private access rules with endpoint requirements (4.3).
- **Configure** real-time DLP (data classifications, identifiers, thresholds, destinations, actions) and AI guardrails
  for generative-AI traffic, and know where SaaS API DLP fits (4.4).
- **Interpret** Investigate scores and indicators — categorisation status, security categories, risk score and its
  indicators, DGA, perplexity, entropy, SecureRank2, IP-space scores, fast-flux, geodiversity, WHOIS age — and turn them
  into a defensible decision (4.5).
- **Troubleshoot** SSE deployments: identity, rule order, decryption scope, DNS bypass, connector health, posture,
  IKEv2 network tunnels, MTU.

## Exam Mapping

| Exam topic | Where in this module | Labs |
|---|---|---|
| 4.1 Describe SSE and SASE | [4.1](#41-sse-and-sase) | 04-01, 04-02, 04-06, 04-08 |
| 4.2 Configure Secure Access Secure Internet Access | [4.2](#42-secure-internet-access) | 04-01, 04-05, 04-07, 04-08, 04-09 |
| 4.3 Configure Secure Access Secure Private Access | [4.3](#43-secure-private-access) | 04-02, 04-06, 04-08 |
| 4.4 Configure DLP and AI guardrails for secure Internet access | [4.4](#44-data-loss-prevention-and-ai-guardrails) | 04-04, 04-05, 04-09 |
| 4.5 Interpret Secure Access Investigate scores and indicators | [4.5](#45-investigate-scores-and-indicators) | 04-03, 04-07, 04-09 |

## Key Concepts

### 4.1 SSE and SASE

**The problem SSE solves.** In a classic design every user sits behind the corporate firewall, so the firewall,
proxy and VPN concentrator see everything. Today users work from anywhere, applications are SaaS or in several clouds,
and branches have direct Internet. Backhauling all of that to HQ is slow and still misses traffic. SSE moves the
security stack into a cloud service with many points of presence; the user's traffic goes to the nearest one.

**Definitions (vendor-neutral).**

| Term | Meaning |
|---|---|
| **SSE — Security Service Edge** | Cloud-delivered *security* functions for access to the web, SaaS and private apps: SWG, CASB, ZTNA, DLP, FWaaS, DNS security, RBI. |
| **SASE — Secure Access Service Edge** | SSE **plus** the networking side (SD-WAN, path selection, WAN optimisation) delivered and managed as one architecture. SASE = network + security converged at the edge. |
| **ZTNA** | Per-application access granted after verifying identity, device posture and context; the user is never placed "on the network". |
| **SWG** | Secure Web Gateway: full proxy for HTTP/HTTPS with URL/category filtering, malware inspection, file controls, DLP. |
| **CASB** | Cloud Access Security Broker: discovery of SaaS use (shadow IT), control of sanctioned apps (tenant restrictions, activity control) and API scanning of data at rest. |
| **FWaaS / CDFW** | Firewall delivered from the cloud for non-web traffic (L3/L4, application, IPS). |
| **RBI** | Remote Browser Isolation: the page runs in a cloud browser; the user receives a safe rendering. |

```mermaid
flowchart LR
    subgraph Users
      R["Roaming users<br/>Secure Client"]
      B["Branch / HQ<br/>router, SD-WAN, firewall"]
      U["Unmanaged / BYOD<br/>browser only"]
    end
    subgraph SSE["Cisco Secure Access (SSE)"]
      DNS["DNS-layer security"]
      SWG["SWG + decryption<br/>file inspection, AVC"]
      CASB["CASB / app control"]
      DLPX["DLP + AI guardrails"]
      FW["Cloud-delivered firewall + IPS"]
      ZT["ZTNA / VPNaaS"]
      RBI["Remote browser isolation"]
    end
    R --> SSE
    B -- "IPsec IKEv2 network tunnels" --> SSE
    U -- "browser-based ZTNA" --> ZT
    SSE --> INET["Internet & SaaS"]
    ZT -- "Resource Connectors (outbound)" --> DC["Private apps (DC / IaaS)"]
```

**Cisco Secure Access building blocks.**

| Component | Function | Typical traffic source |
|---|---|---|
| DNS-layer security | Policy resolver: blocks by security category, content category, destination list | DNS forwarding from a registered network, Virtual Appliance, Secure Client, tunnel |
| Secure Web Gateway | Proxy with TLS decryption, URL categories, file inspection/type control, tenant controls, AVC | Secure Client, PAC/proxy chaining, network tunnel |
| Cloud-delivered firewall + IPS | L3/L4/L7 rules and intrusion prevention for non-web ports | network tunnels, VPNaaS |
| CASB | App discovery, risk ratings, app/tenant controls, SaaS API scanning | logs + inline traffic, SaaS APIs |
| DLP | Real-time (inline) and SaaS API (at rest) data protection; AI guardrails for AI apps | decrypted web traffic; SaaS tenants |
| ZTNA | Client-based (Secure Client Zero Trust Access module) and browser-based access to private resources | Secure Client, browser |
| VPN as a Service | Full remote-access VPN terminated in the cloud for protocols ZTNA does not cover | Secure Client VPN |
| RBI | Isolate risky or uncategorised sites | SWG rule action *Isolate* |
| Investigate | Domain/IP/hash intelligence console and API | analysts, automation |
| Digital experience monitoring | Path and application performance visibility (ThousandEyes integration) | endpoints, tunnels |

**Traffic acquisition — how traffic gets to SSE, and what identity comes with it.**

| Method | Covers | Identity the cloud sees | Lab |
|---|---|---|---|
| DNS forwarding from a registered network | DNS only | Egress public IP (one site identity) | 04-01 |
| Virtual Appliance on-premises | DNS only | Internal IP + AD user (via connector) | — |
| Secure Client roaming / Internet Security module | DNS + web | User and device | 04-05 |
| PAC file / explicit proxy | Web | User if SAML/proxy auth is used | 04-04, 04-05 |
| IPsec IKEv2 network tunnel (router, firewall, SD-WAN) | All IP traffic | Tunnel/network (no user unless added) | 04-08 |
| Resource Connector (outbound) | Private apps | n/a — carries ZTNA sessions to apps | 04-02, 04-06 |

**SSE versus perimeter design.**

| Aspect | Perimeter (HQ firewall + VPN) | SSE |
|---|---|---|
| Where inspection happens | HQ/DC | Nearest cloud PoP |
| Remote user access | Full-tunnel VPN onto the network | Per-app ZTNA; Internet via SWG near the user |
| Inbound exposure | VPN/portal listening on the Internet | Connectors dial out; no inbound ports |
| Policy | Per device, per site | One policy, identity-based, everywhere |
| Scaling | Hardware sizing | Provider capacity |
| Trade-offs | Control and locality | Dependency on provider, decryption privacy, data residency |

### 4.2 Secure Internet Access

**Policy model.** Secure Access evaluates a single, ordered **access policy**. Internet access rules (and private access
rules) are evaluated **top-down; the first matching rule applies**, then the *default* rule.

| Rule part | Content |
|---|---|
| **From** (sources) | Users, groups (from IdP/SCIM or AD connector), registered networks, network tunnels, Secure Client devices |
| **To** (destinations) | Destination lists, content categories, security categories, applications / application categories, IPs and ports (CDFW) |
| **Action** | Allow, Block, Warn (user can continue), Isolate (RBI) |
| **Security profile** | For Internet rules: DNS and web defaults, **decryption** and do-not-decrypt lists, file inspection (malware), file type control, tenant controls, SAML authentication, block/warn pages |

**DNS-layer security.** The resolver answers or blocks per policy before any connection is made; blocked names get a
block-page answer (web) or NXDOMAIN-like handling. Strengths: protocol-agnostic, covers IoT, cheap, stops C2 call-home
by name. Limits: sees no URL, no content, no file; can be bypassed by direct IPs, other resolvers, DoH/DoT.
Anti-bypass: block outbound 53/853 except from your forwarder; block DoH with application controls; keep internal
domains local (Internal Domains list) so internal names are never sent out.

**Secure Web Gateway.** A full proxy. With **decryption** enabled (the Secure Access root CA trusted on endpoints) it
can enforce URL paths, file types, malware inspection, DLP and tenant controls; without decryption it sees only the SNI
/ CONNECT host. Keep a **do-not-decrypt** list for categories such as Finance and Health and for applications that pin
certificates; review it — an over-broad exception is a blind spot (lab 04-09).

**Destination lists.** Named allow/block lists of domains, URLs or IPs, referenced by rules. Global allow/block lists
exist by default. Lists can be managed through the Policies API: OAuth 2.0 client credentials to `/auth/v2/token`, then
`/policies/v2/destinationlists` (lab 04-01, 04-07; confirm paths in the API reference).

**Identity sources.** SAML/SCIM from the IdP; AD connector and Virtual Appliances on-premises; Secure Client on
endpoints. A user-based rule cannot match traffic that carries only a network identity (DNS forwarding, tunnels) —
the most common "rule does not match" cause.

**Order-of-operations walk-through (web request from a roaming laptop).**

```mermaid
sequenceDiagram
    participant C as Laptop (Secure Client)
    participant D as Secure Access DNS
    participant S as Secure Access SWG
    participant W as Website
    C->>D: DNS query (user + device identity)
    D-->>C: answer (or block page IP)
    C->>S: HTTPS via SWG (identity attached)
    S->>S: rule match top-down: From / To / Action
    S->>S: security profile: decrypt? file type? malware? DLP? tenant control?
    S->>W: request (if allowed)
    W-->>S: response, files inspected
    S-->>C: content, warn page, block page or isolated rendering
```

### 4.3 Secure Private Access

**Why ZTNA.** A VPN authenticates once and places the device on a network segment; lateral movement is then a routing
question. ZTNA authorises an **identity on a compliant device to one application**, per session, and hides the
application from the Internet.

**Components in Cisco Secure Access.**

| Component | What it does | Notes |
|---|---|---|
| **Resource Connector** | VM in the DC/IaaS that makes outbound connections to Secure Access and forwards authorised sessions to private apps | Deploy at least two per **connector group**; needs internal DNS and outbound reachability only |
| **Connector group** | Set of connectors serving the same networks; resources are bound to a group | Redundancy and capacity |
| **Private resource** | Internal address/FQDN + protocol + port(s), connector group, allowed access methods | Must match the real app (lab 04-06 fault) |
| **Client-based ZTNA** | Secure Client Zero Trust Access module intercepts traffic to private resources, with device posture | Any TCP/UDP app supported by the module |
| **Browser-based ZTNA** | Secure Access publishes an HTTPS URL; user authenticates with the IdP; works on unmanaged devices | Web apps; browser posture |
| **VPN as a Service** | Remote-access VPN terminated in Secure Access, governed by private access rules | Non-web/legacy protocols, full-network needs |
| **Private access rule** | From (users/groups) → To (private resources) + **endpoint requirements** (posture) + action, optional IPS | Same ordered policy as Internet rules |

```mermaid
sequenceDiagram
    participant U as User + Secure Client (ZTA)
    participant IdP as IdP (SAML/OIDC)
    participant SA as Secure Access
    participant RC as Resource Connector (DC)
    participant A as Private app
    RC->>SA: outbound tunnel (persistent)
    U->>IdP: enrol / authenticate (MFA)
    U->>SA: request app1.corp.example.com:443 + posture
    SA->>SA: private access rule: user/group, resource, endpoint requirements
    SA->>RC: forward session over the connector tunnel
    RC->>A: connect (internal DNS)
    A-->>U: application data via RC and SA
```

### 4.4 Data Loss Prevention and AI guardrails

| Element | Meaning |
|---|---|
| **Data identifier** | A detector: built-in (credit card numbers, national IDs, IBAN, keys …), custom regex or keyword dictionary; validation (checksums, context) reduces false positives |
| **Data classification** | A named set of identifiers (+ thresholds/occurrences) — the "what" of a rule |
| **Exact Data Match / Indexed Document Matching** | Fingerprints of real records or documents for high-precision matching |
| **Real-time DLP rule** | Inline, on decrypted web traffic: identities + destinations (apps, categories) + classification + action (Monitor/Block) + severity |
| **SaaS API DLP rule** | Out-of-band scanning of data at rest in sanctioned SaaS tenants via API; remediation such as quarantine or revoking sharing |
| **AI guardrails** | Protections for traffic to AI applications that look at what the prompt *does*: prompt injection, jailbreak attempts, harmful content, sensitive data in prompts — used with DLP and with an AI access policy (sanction one app, block the rest) |

Design rules: decryption first; scope rules to destinations (AI apps, personal storage, **uncategorised** sites); start in
Monitor, measure false positives, then Block; keep do-not-decrypt exceptions exact and time-limited.

### 4.5 Investigate scores and indicators

| Indicator | Range / direction | Use |
|---|---|---|
| Categorisation status | −1 malicious, 0 unclassified, 1 benign | Verdict |
| Security categories | Malware, Phishing, Command and Control, Cryptomining, Newly Seen Domains, DNS tunnelling, … | Why it is bad |
| Content categories | Acceptable-use categories | Policy, context |
| **Risk score** | 0–100, higher = riskier; driven by **indicators** (lexical, keyword, popularity over 1/7/30/90 days, geo popularity, TLD rank, existing block status) each normalised 0–100 | Predictive |
| DGA score | −100 (algorithm-like) … 0 | Predictive |
| Perplexity, entropy | higher = more random | Predictive |
| SecureRank2 | about −100…+100, negative = suspicious query pattern | Predictive |
| ASN / prefix / RIP scores | more negative = worse hosting neighbourhood | Infrastructure reputation |
| Fast-flux | short-TTL, many A records | Botnets **and** CDNs |
| Geodiversity, KS test | where queries come from; anomaly vs normal | Context |
| WHOIS, passive DNS, co-occurrences, related domains, samples | registration age, IP history, campaign links, malware linked to the domain | Pivoting |

Reading rule: a verdict (status −1, security category) is actionable alone; a prediction is actionable only with
corroboration (labs 04-03, 04-07). Record the analysis date — categories and ages change (lab 04-09).

## Configuration Reference

**Branch IKEv2 network tunnel to SSE (Catalyst 8000V; values come from the tunnel group in the dashboard).**

```text
crypto ikev2 proposal SSE-PROP
 encryption aes-gcm-256
 prf sha256 sha384
 group 19 20
crypto ikev2 policy SSE-POL
 proposal SSE-PROP
crypto ikev2 keyring SSE-KR
 peer HUB1
  address 198.51.100.100
  pre-shared-key CHANGE_ME_LAB_ONLY
crypto ikev2 profile SSE-IKEV2
 match identity remote fqdn domain sse.example.com
 identity local email br1-tunnel@sse.example.com      ! tunnel ID is an e-mail-type IKE ID
 authentication remote pre-share
 authentication local pre-share
 keyring local SSE-KR
 dpd 10 3 periodic
crypto ipsec transform-set SSE-TS esp-gcm 256
 mode tunnel
crypto ipsec profile SSE-IPSEC
 set transform-set SSE-TS
 set ikev2-profile SSE-IKEV2
interface Tunnel1
 ip address 169.254.10.2 255.255.255.252
 ip mtu 1400
 ip tcp adjust-mss 1360
 tunnel source GigabitEthernet1
 tunnel mode ipsec ipv4
 tunnel destination 198.51.100.100
 tunnel protection ipsec profile SSE-IPSEC
ip route 198.51.100.100 255.255.255.255 203.0.113.5   ! underlay
ip route 0.0.0.0 0.0.0.0 Tunnel1                       ! overlay
```

**DNS anti-bypass on an IOS edge (inbound on the inside interface — outbound on the NAT outside interface would only
see post-NAT addresses).**

```text
ip access-list extended USERS-IN
 permit udp 10.0.10.0 0.0.0.255 host 10.0.100.53 eq domain
 permit tcp 10.0.10.0 0.0.0.255 host 10.0.100.53 eq domain
 deny   udp 10.0.10.0 0.0.0.255 any eq domain log
 deny   tcp 10.0.10.0 0.0.0.255 any eq domain log
 deny   tcp 10.0.10.0 0.0.0.255 any eq 853 log
 deny   udp 10.0.10.0 0.0.0.255 any eq 853 log
 permit ip 10.0.10.0 0.0.0.255 any
```

**Secure Access dashboard tasks (check the user guide for your release).**

| Task | Path |
|---|---|
| Registered network (egress IP) | Connect > Network Connections > Networks |
| Network tunnel group | Connect > Network Connections > Network Tunnel Groups |
| Connector group / Resource Connectors | Connect > Network Connections > Connector Groups |
| Private resources | Resources > Private Resources |
| Destination lists | Resources > Destination Lists |
| Access policy (Internet + private rules) | Secure > Access Policy |
| Security profiles (decryption, file controls) | Secure > Security Profiles (for Internet access) |
| DLP rules | Secure > Data Loss Prevention Policy |
| API keys | Admin > API Keys |
| Events | Monitor > Activity Search; reports |

**Policies API (Python, credentials from the environment) — see [lab 04-01](labs/scor-lab-04-01-sse-architecture-dns-internet-access/scripts/sa_policy_api.py).**

## Verification Commands

| Where | Command | Look for |
|---|---|---|
| Client | `dig <domain>` / `nslookup` | policy answer vs real answer; NXDOMAIN or block-page IP |
| Client | `curl -v https://site` via proxy | certificate issuer (decrypted = proxy CA), block/warn page |
| IOS edge | `show ip access-lists USERS-IN` | DNS/DoT bypass attempts |
| IOS XE | `show crypto ikev2 sa detailed`, `show crypto ipsec sa`, `show crypto session` | READY, encaps/decaps both rising |
| IOS XE | `show interfaces Tunnel1`, `show ip route 0.0.0.0` | up/up, MTU, overlay route |
| Dashboard | Monitor > Activity Search | identity, rule, action, categories per event |
| Dashboard | Connector group status | every connector connected |
| ZTNA lab | `wg show`, oauth2-proxy and nginx logs | tunnel handshake, user, upstream used, posture result |

## Troubleshooting

| Symptom | Likely cause | Check |
|---|---|---|
| Nothing blocked | Traffic not reaching SSE (forwarder, PAC, client off, tunnel down) | Activity Search empty for that identity; resolver/forwarder config |
| User rule never matches | Traffic has only network identity | Event identity column; add Secure Client or SAML auth |
| Broad allow wins | Rule order | First match in the policy |
| URL/file/DLP rules ignored on HTTPS | Decryption off or do-not-decrypt exception | Certificate issuer, decrypted flag in logs |
| Users bypass | Other resolvers, DoH/DoT, QUIC, direct IP | Edge ACL counters, application controls |
| Private app: 502/timeout | Connector down, wrong port, connector DNS | Connector status, resource definition, `getent hosts` on the connector |
| Private app: authenticates then denied | Group/claim mismatch, posture failure | IdP token claims, rule endpoint requirements |
| Login loops/errors | Clock skew, redirect URI mismatch | NTP, IdP client config |
| Tunnel will not establish | Proposal, IKE ID type/value, PSK | `debug crypto ikev2 error`, tunnel group details |
| Tunnel up, no traffic | ESP filtered, routing | encaps vs decaps, WAN ACL, routes |
| Large downloads stall | MTU/MSS | `ip mtu`, `ip tcp adjust-mss`, df-bit pings |

## Knowledge Check

**Q1.** What is the difference between SSE and SASE?

<details><summary>Answer</summary>

SSE is the cloud-delivered security set (SWG, CASB, ZTNA, DLP, FWaaS, DNS security, RBI). SASE combines SSE with the
networking side (SD-WAN and path optimisation) in one architecture and operating model.

</details>

**Q2.** A site forwards DNS to Secure Access from behind PAT. Which identity does the DNS policy see, and what does
that mean for user-based rules?

<details><summary>Answer</summary>

The egress public IP of the registered network. All users share one identity, so user/group rules cannot match;
per-user policy needs a Virtual Appliance with AD integration or Secure Client.

</details>

**Q3.** Which controls require TLS decryption on the SWG and which do not?

<details><summary>Answer</summary>

Need decryption: URL path filtering, file type control and malware inspection of HTTPS content, inline DLP, many
application activity controls. Without decryption the proxy still sees the SNI/CONNECT host, so domain categories and
destination lists still work.

</details>

**Q4.** Why should anti-bypass ACLs for DNS be applied inbound on the inside interface of an IOS NAT router?

<details><summary>Answer</summary>

On IOS an outbound ACL on the NAT outside interface is evaluated after inside-to-outside translation, so it sees the
translated (global) source address and cannot tell users from the forwarder.

</details>

**Q5.** What properties make a Resource Connector deployment "zero trust" from the DC firewall's point of view?

<details><summary>Answer</summary>

The connectors initiate outbound connections only; no inbound port is opened. Access is per private resource
(address/protocol/port) and every session is authorised by a rule with identity and endpoint requirements.

</details>

**Q6.** When would you choose browser-based ZTNA, client-based ZTNA and VPN as a Service?

<details><summary>Answer</summary>

Browser-based: web apps for unmanaged/BYOD or third parties (no client). Client-based: managed devices, non-web TCP/UDP
apps, stronger posture. VPNaaS: protocols or use cases ZTNA cannot serve, or full-network access needs.

</details>

**Q7.** A real-time DLP rule for Generative AI is set to Block but a 2 MB upload of card data to a new AI wrapper site
produced no DLP event. Give two likely reasons.

<details><summary>Answer</summary>

The site was not decrypted (do-not-decrypt exception or decryption off), and/or the destination was not in the rule's
scope (uncategorised/newly seen rather than Generative AI).

</details>

**Q8.** How do AI guardrails differ from DLP?

<details><summary>Answer</summary>

DLP detects sensitive data leaving. AI guardrails evaluate the prompt's intent and content for AI apps — prompt
injection, jailbreaks, harmful content, secrets — and protect the AI interaction itself; they complement DLP.

</details>

**Q9.** Investigate shows status 0, risk score 84, top indicators Keyword and Popularity 30 Day, SecureRank2 −12,
created 10 days ago. Verdict?

<details><summary>Answer</summary>

Unclassified but several corroborating predictive signals (high risk, login-themed keywords, rarely queried, young,
negative SecureRank2): block it via a destination list and hunt for clients that visited.

</details>

**Q10.** What does a DGA score of −94 mean, and how does it compare with a risk score of 94?

<details><summary>Answer</summary>

DGA ranges from −100 (very algorithm-like) to 0, so −94 is highly suspicious. Risk score runs 0–100 with high = risky,
so 94 is also high risk. The directions are opposite; read each score on its own scale.

</details>

**Q11.** An IKEv2 tunnel from a C8000V to SSE fails at IKE_AUTH with "no peer config found" on the head-end. What do
you check first?

<details><summary>Answer</summary>

The local IKE identity: type and value must match the tunnel ID (an e-mail-type ID such as `identity local email …`),
then the pre-shared key.

</details>

**Q12.** Why can a connector group with two members hide a failure?

<details><summary>Answer</summary>

Sessions fail over to the healthy member, so users see only occasional errors or latency; monitor each connector and
resource definition, not just overall reachability.

</details>

## Labs

| Lab | Level | Topics | Skills |
|---|---|---|---|
| [04-01 SSE architecture and DNS-layer Internet access](labs/scor-lab-04-01-sse-architecture-dns-internet-access/README.md) | Fundamentals | 4.1, 4.2 | registered network, DNS policy (RPZ), anti-bypass, destination-list API |
| [04-02 ZTNA private access fundamentals](labs/scor-lab-04-02-ztna-private-access-fundamentals/README.md) | Fundamentals | 4.1, 4.3 | outbound connector, OIDC broker, group authorisation, no inbound exposure |
| [04-03 Investigate scores and indicators](labs/scor-lab-04-03-investigate-scores-and-indicators/README.md) | Fundamentals | 4.5 | reading every score, decision script |
| [04-04 DLP identifiers and AI guardrails](labs/scor-lab-04-04-dlp-identifiers-ai-guardrails/README.md) | Fundamentals | 4.4 | identifiers, thresholds, guardrails, monitor→block |
| [04-05 SIA web policy: identity and decryption](labs/scor-lab-04-05-sia-web-policy-identity-decryption/README.md) | Intermediate | 4.2, 4.4 | rule order, identity, selective decryption, PAC, 5 faults |
| [04-06 Private access: connector group and posture](labs/scor-lab-04-06-private-access-connector-group-posture/README.md) | Intermediate | 4.1, 4.3 | redundancy, internal DNS, device posture, 5 faults |
| [04-07 Investigate API triage automation](labs/scor-lab-04-07-investigate-api-triage-automation/README.md) | Intermediate | 4.5, 4.2 | API pipeline, 429 handling, idempotency, dry run |
| [04-08 SASE branch IKEv2 tunnels, multi-fault](labs/scor-lab-04-08-sase-branch-ipsec-tunnel-multifault/README.md) | Advanced | 4.1, 4.2, 4.3 | dual tunnels, failover, CDFW, DNS on tunnels, 5 faults |
| [04-09 DLP / AI exfiltration incident](labs/scor-lab-04-09-dlp-ai-exfiltration-incident/README.md) | Advanced | 4.4, 4.5, 4.2 | correlation, Investigate pivot, policy remediation |

### References

- Cisco Secure Access documentation and user guide: <https://docs.sse.cisco.com/>
- Cisco Secure Access API reference (Developer): <https://developer.cisco.com/docs/cloud-security/>
- Cisco SCOR v2.0 exam topics: see the registry [scor-350-701-v2.0.yaml](../../../certifications/scor-350-701-v2.0.yaml)
- NIST SP 800-207, *Zero Trust Architecture*: <https://csrc.nist.gov/pubs/sp/800/207/final>
- RFC 7296 IKEv2: <https://www.rfc-editor.org/rfc/rfc7296>
- Unbound RPZ documentation: <https://unbound.docs.nlnetlabs.nl/>
- Squid SSL-Bump: <https://wiki.squid-cache.org/Features/SslPeekAndSplice>

## ملخص بالعربية

**SSE** (Security Service Edge) هي مجموعة خدمات أمنية سحابية تقف بين المستخدم وكل ما يصل إليه: الإنترنت وتطبيقات SaaS
والتطبيقات الخاصة. تشمل DNS-layer security و Secure Web Gateway مع فك تشفير TLS، و CASB و DLP و ZTNA وجدار ناري سحابي
و RBI. أما **SASE** فهي SSE مضافاً إليها جانب الشبكة (SD-WAN واختيار المسار) في معمارية واحدة. في Cisco Secure Access
تُطبَّق سياسة واحدة مرتبة من الأعلى للأسفل، وأول قاعدة مطابقة هي التي تُنفَّذ؛ كل قاعدة تتكون من From (هوية) و To (وجهة)
و Action، وللإنترنت Security profile يحدد فك التشفير وفحص الملفات. الهوية هي مفتاح كل شيء: إذا وصلت الحركة عبر DNS
forwarding أو IPsec tunnel فلا يرى السحاب إلا هوية الشبكة، فلن تطابق قواعد المستخدمين إلا مع Secure Client أو SAML.
للوصول الخاص (**Secure Private Access**) نستخدم Resource Connectors تتصل للخارج فقط ضمن Connector group، ونعرّف Private
resource بالعنوان والمنفذ والبروتوكول، ونختار browser-based أو client-based ZTNA أو VPNaaS، ونضيف Endpoint requirements
(posture). أما **DLP** فيعتمد على فك التشفير و Data classification و Identifiers مع checksum وعتبات، ويبدأ بوضع Monitor
ثم Block، وتضيف **AI guardrails** حماية ضد prompt injection وتسريب الأسرار في المحادثات مع تطبيقات الذكاء الاصطناعي.
وأخيراً **Investigate**: الحالة (−1 خبيث، 0 غير مصنف، 1 سليم) وفئات الأمن حكمٌ نهائي، بينما Risk score (0–100، الأعلى
أخطر) و DGA score (من −100 الأسوأ إلى 0) و SecureRank2 وعمر النطاق تنبؤات تحتاج إلى أكثر من دليل قبل الحظر.
