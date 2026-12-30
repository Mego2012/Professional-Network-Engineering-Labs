# Lab 04-01 — SSE Architecture and DNS-Layer Secure Internet Access

| Item | Value |
|---|---|
| Lab ID | `scor-lab-04-01-sse-architecture-dns-internet-access` |
| Track / Module | Security — CCNP Security SCOR — [04 Secure Service Edge](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Intermediate |
| Estimated time | 150 minutes |
| Platforms | GNS3, CML, EVE-NG (7 nodes, fits CML Free) |
| Requirements | IOSv 15.9; Ubuntu Server 24.04 with unbound and nginx (free); Python 3 + requests + pytest (free); optional Cisco Secure Access trial |
| Exam mapping | CCNP Security SCOR 350-701 v2.0 — 4.1, 4.2 |
| Validation status | Static review — `scripts/test_sa_policy_api.py` was run here against the local mock (section 10 shows that real output); IOS, unbound and nginx configs were not run on devices, so their output is representative |

## 1. Objective

- Place each SSE/SASE building block (DNS-layer security, SWG, CASB, DLP, CDFW/FWaaS, ZTNA, RBI, SD-WAN) on a real HQ
  design and say which one answers which risk.
- Build **DNS-layer Secure Internet Access** the way a site without an agent does it: identify the site by its egress IP
  (registered network), forward internal DNS to the policy resolver, and block security categories, a content category
  and a destination list.
- Close the classic gaps: clients that use another resolver, DNS over TLS/QUIC, and internal names leaking to the cloud.
- Manage a destination list through the **Secure Access Policies API** with a small Python client (OAuth 2.0 client
  credentials, Bearer token), proven against a local mock.

**Success criteria (measurable):** `dig @10.0.100.53 www.example.com` returns 192.0.2.80; `malware.example.net` returns
NXDOMAIN with an `rpz: applied [LAB-SSE-POLICY]` log line on SSE-DNS; `curl http://gambling.example.org` shows the block
page (HTTP 403); `dig @192.0.2.80 malware.example.net` from CL1 times out and R1 logs a hit on `USERS-IN`;
`python3 -m pytest -q` in `scripts/` reports `5 passed`.

## 2. Scenario

Corp has one HQ, 120 users, a single Internet link and no budget yet for agents on every laptop. Security wants a first
SSE control live this week: stop malware and phishing domains for everything on the HQ network, including printers and
IoT that will never run an agent. The plan is DNS forwarding to the cloud resolver first, then the Secure Web Gateway
and ZTNA in later phases (labs 04-02 to 04-08). You build the phase-one design and an API script so the SOC can add
domains to the block list without logging into the dashboard.

## 3. Required Devices

| Device | Role | Suggested image | Free option | Qty |
|---|---|---|---|---|
| R1 | HQ edge: PAT, DHCP, DNS anti-bypass ACLs | IOSv 15.9 | CML Free reference image | 1 |
| ISP | Simulated Internet | IOSv 15.9 | CML Free reference image | 1 |
| SW1 | USERS LAN | GNS3 Ethernet switch / CML unmanaged switch | Yes | 1 |
| CL1 | User host (dig, curl) | Ubuntu 24.04 container | Yes | 1 |
| INT-DNS | Internal DNS forwarder | Ubuntu Server 24.04 + unbound | Yes | 1 |
| SSE-DNS | Stand-in for the cloud policy resolver (unbound RPZ + nginx block page) | Ubuntu Server 24.04 | Yes | 1 |
| WEB-EXT | "The Internet": unfiltered resolver + web server for test names | Ubuntu Server 24.04 | Yes | 1 |
| Secure Access tenant | Optional: repeat section 8 task 6 in the real dashboard | Cisco Secure Access trial / dCloud demo, if offered to you | Evaluation only | 0–1 |

> **ملاحظة:** SSE-DNS لا يحاكي خدمة Cisco بالكامل؛ هو فقط يطبّق نفس الفكرة (هوية الموقع من عنوان IP الخارجي + سياسة DNS).

## 4. Topology

```mermaid
flowchart LR
    CL1["CL1 10.0.10.21<br/>(DHCP)"] --- SW1["SW1"]
    SW1 ---|"Gi0/1 10.0.10.1/24<br/>USERS-IN ACL"| R1["R1<br/>PAT → 203.0.113.2"]
    INT["INT-DNS 10.0.100.53<br/>unbound forwarder"] ---|"Gi0/2 10.0.100.1/24<br/>SERVERS-IN ACL"| R1
    R1 ---|"Gi0/0 203.0.113.2/30"| ISP["ISP"]
    ISP ---|"Gi0/1 198.51.100.1/24"| SSE["SSE-DNS 198.51.100.53<br/>RPZ policy + block page"]
    ISP ---|"Gi0/2 192.0.2.1/24"| WEB["WEB-EXT 192.0.2.80<br/>resolver + web"]
```

DNS path in the final state: CL1 → INT-DNS → (NAT 203.0.113.2) → SSE-DNS (policy) → WEB-EXT (recursion).

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| R1 | Gi0/0 | 203.0.113.2/30 | WAN, PAT address = registered-network identity |
| R1 | Gi0/1 | 10.0.10.1/24 | USERS gateway, DHCP server |
| R1 | Gi0/2 | 10.0.100.1/24 | SERVERS gateway |
| ISP | Gi0/0 | 203.0.113.1/30 | to R1, NTP master |
| ISP | Gi0/1 | 198.51.100.1/24 | cloud segment |
| ISP | Gi0/2 | 192.0.2.1/24 | Internet servers |
| CL1 | eth0 | 10.0.10.21/24 (DHCP) | user |
| INT-DNS | eth0 | 10.0.100.53/24, gw 10.0.100.1 | internal forwarder |
| SSE-DNS | eth0 | 198.51.100.53/24, gw 198.51.100.1 | policy resolver and block page |
| WEB-EXT | eth0 | 192.0.2.80/24, gw 192.0.2.1 | resolver for test names and web site |

## 6. VLAN Table

| VLAN | Name | Subnet | Gateway | Ports |
|---|---|---|---|---|
| 10 | USERS | 10.0.10.0/24 | 10.0.10.1 (R1 Gi0/1) | SW1 port1–port2 (unmanaged switch, untagged) |
| 100 | SERVERS | 10.0.100.0/24 | 10.0.100.1 (R1 Gi0/2) | direct link to INT-DNS |

## 7. Configuration Files

| File | Purpose |
|---|---|
| [configs/initial/R1.cfg](configs/initial/R1.cfg), [configs/initial/ISP.cfg](configs/initial/ISP.cfg) | Starting point: routing and PAT only |
| [configs/initial/INT-DNS-unbound.conf](configs/initial/INT-DNS-unbound.conf) | Forwarder pointing at the unfiltered resolver |
| [configs/final/R1.cfg](configs/final/R1.cfg) | DHCP, anti-bypass ACLs `USERS-IN` / `SERVERS-IN` |
| [configs/final/INT-DNS-unbound.conf](configs/final/INT-DNS-unbound.conf) | Forwards `.` to the policy resolver, keeps `corp.example.com` local |
| [configs/final/SSE-DNS-unbound.conf](configs/final/SSE-DNS-unbound.conf), [configs/final/rpz.lab.example.zone](configs/final/rpz.lab.example.zone) | Policy resolver: source-IP identity + RPZ policy |
| [configs/final/SSE-DNS-blockpage-nginx.conf](configs/final/SSE-DNS-blockpage-nginx.conf) | Block page |
| [configs/final/WEB-EXT-unbound.conf](configs/final/WEB-EXT-unbound.conf) | Test names |
| [scripts/sa_policy_api.py](scripts/sa_policy_api.py), [scripts/mock_sa_api.py](scripts/mock_sa_api.py), [scripts/test_sa_policy_api.py](scripts/test_sa_policy_api.py) | Destination-list API client, mock and tests |

## 8. Implementation Steps

**Task 1 — Map SSE/SASE to the design (paper exercise, 15 min).** Fill this table for Corp before touching a device;
the answer is in section 12.

| Risk | SSE/SASE function | Traffic it needs to see | Phase |
|---|---|---|---|
| User resolves a phishing domain | ? | ? | ? |
| User uploads customer data to a personal cloud drive | ? | ? | ? |
| Contractor needs one internal web app, not the whole network | ? | ? | ? |
| Branch needs optimal paths to SaaS and HQ | ? | ? | ? |

**Task 2 — Build the base.** Load `configs/initial/*`. Configure the Linux hosts (`ip addr add`, `ip route add default`),
install `unbound` and `nginx`, copy the WEB-EXT and SSE-DNS files to `/etc/unbound/unbound.conf.d/` and
`/etc/nginx/sites-enabled/`, then `unbound-checkconf` and `systemctl restart unbound nginx`. From CL1:

```bash
dig +short @10.0.100.53 malware.example.net     # 192.0.2.80 - nothing is filtered yet
```

**Task 3 — Make the site a "registered network".** A cloud resolver cannot see 10.0.x.x behind PAT; it sees the
egress address. Secure Access identifies a site without an agent by that public IP. In the lab, SSE-DNS does the same
with `access-control: 203.0.113.2/32 allow`. Check that a query from another source is refused:

```bash
# from WEB-EXT (192.0.2.80), not a registered network
dig @198.51.100.53 www.example.com            # status: REFUSED
```

**Task 4 — Forward internal DNS to the policy resolver.** Replace INT-DNS's config with the final file. Internal names
(`corp.example.com`) stay on the local zone, so they never leak to the cloud resolver: in Secure Access the same idea is
the **Internal Domains** list, which tells the agent and the Virtual Appliance which names to resolve locally.

**Task 5 — Apply the policy (RPZ).** Deploy `rpz.lab.example.zone`. Read it as a policy table: `CNAME .` = NXDOMAIN
(security-category block), `A 198.51.100.53` = redirect to the block page (content category and destination list).

```bash
unbound-checkconf && systemctl restart unbound
unbound-control list_auth_zones                 # rpz.lab.example. serial 2026123001
```

**Task 6 — Same policy in Cisco Secure Access (optional, needs a tenant).** Menu names change between releases; check the
Secure Access user guide for your release.

1. **Connect > Network Connections > Networks** — add network `HQ` with the site's public egress IP (here 203.0.113.2).
2. **Resources > Destination Lists** — create `LAB-BLOCK` (access *Block*), add `phish.example.org`.
3. **Secure > Access Policy > Add Rule > Internet Access** — *From*: network `HQ`; *To*: security categories
   (Malware, Phishing, Command and Control, Newly Seen Domains), content category Gambling, destination list
   `LAB-BLOCK`; *Action*: Block; *Security profile*: the default Internet security profile. Place it above the default
   Internet rule (rules are evaluated top-down, first match wins).
4. Point the internal forwarder (INT-DNS, or a Windows DNS server's forwarders) at the Secure Access DNS resolver
   addresses listed in the documentation.
5. **Monitor > Activity Search** — filter by identity `HQ` and look for *Blocked* DNS events.

**Task 7 — Stop DNS bypass on R1.** A user who types `dig @192.0.2.80` or enables DNS over TLS skips everything above.
Apply the final R1 config: `USERS-IN` lets users query only 10.0.100.53 and drops 53/udp, 53/tcp and 853 elsewhere;
`SERVERS-IN` lets only INT-DNS reach the policy resolver. The ACLs are inbound on the inside interfaces because on IOS
an outbound ACL on the NAT outside interface is checked **after** translation, so it would only see 203.0.113.2.
DNS over HTTPS (443) cannot be stopped by port; it needs the SWG/application control of lab 04-05.

**Task 8 — Destination lists by API.** The SOC adds domains without the dashboard. Create an API key in Secure Access
(**Admin > API Keys**, scope for policies/destination lists), export it only as environment variables, then:

```bash
cd scripts
python3 mock_sa_api.py 8099 &                         # offline practice
export SA_API_BASE=http://127.0.0.1:8099 SA_API_KEY=lab SA_API_SECRET=lab
python3 sa_policy_api.py list
python3 sa_policy_api.py create LAB-BLOCK --access block
python3 sa_policy_api.py add 3 Phish.Example.ORG. c2.example.net
python3 -m pytest -q
```

Read the client: it gets a token from `POST /auth/v2/token` with HTTP Basic (key:secret) and
`grant_type=client_credentials`, reuses it, retries once on 401 (token expiry), and normalises names (lower case, no
trailing dot, no duplicates) before `POST /policies/v2/destinationlists/{id}/destinations`.

## 9. Verification

| Command (where) | What it proves |
|---|---|
| `dig @10.0.100.53 www.example.com` (CL1) | Allowed name resolves through the whole chain |
| `dig @10.0.100.53 malware.example.net` (CL1) | Security-category block: NXDOMAIN |
| `curl -i http://gambling.example.org/` (CL1) | Content-category block: answer points to the block page, HTTP 403 |
| `journalctl -u unbound \| grep rpz` (SSE-DNS) | Policy hit logged with the policy name and the **egress IP** as the client |
| `dig @192.0.2.80 www.example.com` (CL1) | Bypass attempt times out |
| `show ip access-lists USERS-IN` (R1) | Deny counters rise with the bypass attempts |
| `show ip nat translations \| include :53` (R1) | INT-DNS is the only inside host with DNS translations |
| `dig @10.0.100.53 intranet.corp.example.com` (CL1) + SSE-DNS log | Internal name answered locally and absent from SSE-DNS logs |
| `python3 -m pytest -q` (scripts/) | API client logic against the mock |

## 10. Expected Output

Representative device output:

```text
CL1$ dig +noall +comments +answer @10.0.100.53 malware.example.net
;; ->>HEADER<<- opcode: QUERY, status: NXDOMAIN, id: 40211

SSE-DNS$ journalctl -u unbound | grep rpz | tail -2
info: rpz: applied [LAB-SSE-POLICY] malware.example.net. rpz-nxdomain 203.0.113.2@3127 malware.example.net. A IN
info: rpz: applied [LAB-SSE-POLICY] gambling.example.org. local-data 203.0.113.2@40112 gambling.example.org. A IN

CL1$ curl -s http://gambling.example.org/
Blocked by LAB-SSE-POLICY: gambling.example.org is in a blocked category or destination list.

R1# show ip access-lists USERS-IN
Extended IP access list USERS-IN
    10 permit udp 10.0.10.0 0.0.0.255 host 10.0.100.53 eq domain (42 matches)
    20 permit tcp 10.0.10.0 0.0.0.255 host 10.0.100.53 eq domain
    30 deny udp 10.0.10.0 0.0.0.255 any eq domain log (3 matches)
    ...
```

Real output, captured here when the tests were run against the mock:

```text
$ python3 -m pytest -q -p no:cacheprovider
.....                                                                    [100%]
5 passed in 2.60s
```

## 11. Troubleshooting Scenarios

**Fault 1 — "Everything resolves, nothing is blocked."** Break: on INT-DNS set `forward-addr: 192.0.2.80` (the initial
file). Symptom: `malware.example.net` resolves; SSE-DNS logs nothing. Diagnose: `unbound-control list_forwards` on
INT-DNS; `tcpdump -ni eth0 port 53` on SSE-DNS shows no queries. Root cause: the forwarder bypasses the policy resolver
(in production, a Windows DNS server with "use root hints if no forwarders are available" falls back the same way when
the forwarders time out). Fix: forward to the policy resolver and disable root-hint fallback.

**Fault 2 — "All queries REFUSED after an ISP change."** Break: change R1 Gi0/0 to 203.0.113.6/30 (and ISP to .5) without
updating SSE-DNS. Symptom: every lookup fails with SERVFAIL on CL1 and REFUSED on INT-DNS's upstream. Root cause: the
egress IP no longer matches the registered network. In Secure Access the queries would still resolve but fall to the
default policy (or be unattributed), which is worse because it is silent. Fix: update the registered network, or move to
an identity that survives IP changes (Virtual Appliance, Secure Client, IPsec tunnel).

**Fault 3 — "A user still reaches a blocked site."** Break: remove `ip access-group USERS-IN in` from Gi0/1. Symptom:
`dig @192.0.2.80 malware.example.net` answers 192.0.2.80. Diagnose: `show ip interface Gi0/1 | include access list`.
Fix: re-apply the ACL; explain why an outbound ACL on Gi0/0 would not work (post-NAT addresses).

**Fault 4 — API returns 401 on every call.** Break: export a wrong `SA_API_SECRET`. Symptom: `requests.HTTPError: 401`.
Diagnose: the token call itself fails (the client never gets a Bearer token). Fix: regenerate the key/secret pair;
remember the secret is shown once at creation.

## 12. Final Solution

Task 1 answer: phishing domain → DNS-layer security (DNS queries, any port 53 client) phase 1; data upload → SWG with TLS
decryption + inline DLP/CASB (HTTP/HTTPS) phase 2; contractor app → ZTNA private access (per-app, identity + posture)
phase 3; branch paths → SD-WAN, the "network" half of SASE, which together with SSE forms SASE, phase 4.

Final configs: [R1](configs/final/R1.cfg), [ISP](configs/final/ISP.cfg), [INT-DNS](configs/final/INT-DNS-unbound.conf),
[SSE-DNS](configs/final/SSE-DNS-unbound.conf) + [RPZ](configs/final/rpz.lab.example.zone) + [block page](configs/final/SSE-DNS-blockpage-nginx.conf),
[WEB-EXT](configs/final/WEB-EXT-unbound.conf); API client [sa_policy_api.py](scripts/sa_policy_api.py).

## 13. Lessons Learned

- DNS-layer security is the cheapest SSE control and covers every device on the network, but it sees **names, not
  content**: no URLs, no files, no uploads. That is why SSE adds SWG, CASB and DLP.
- Without an agent or Virtual Appliance the cloud sees one identity: the egress IP. Per-user policy and reporting need
  identity (AD connector, VA, Secure Client) — lab 04-05.
- Enforcement is only as good as the bypass controls: block outbound 53/853 except from the forwarder, and handle DoH
  with application control.
- Keep internal domains local; leaking them to any external resolver discloses internal names.
- Automate lists through the API with environment-variable credentials and idempotent, normalised input.

## 14. Cleanup and Reset

1. Stop the mock (`kill %1`) and `unset SA_API_BASE SA_API_KEY SA_API_SECRET`.
2. In a real tenant, delete the `LAB-BLOCK` destination list, the lab Internet rule, the `HQ` network and the API key.
3. Restore `configs/initial/*` on R1, ISP and INT-DNS, or delete and re-import the GNS3/CML project.
4. On SSE-DNS and WEB-EXT remove the files from `/etc/unbound/unbound.conf.d/` and `/etc/nginx/sites-enabled/` and restart
   the services, or revert the VM snapshots.
