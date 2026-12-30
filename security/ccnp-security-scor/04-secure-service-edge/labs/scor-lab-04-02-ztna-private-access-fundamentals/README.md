# Lab 04-02 — Secure Private Access Fundamentals (ZTNA Through an Outbound Connector)

| Item | Value |
|---|---|
| Lab ID | `scor-lab-04-02-ztna-private-access-fundamentals` |
| Track / Module | Security — CCNP Security SCOR — [04 Secure Service Edge](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Intermediate |
| Estimated time | 180 minutes |
| Platforms | GNS3, CML, EVE-NG (7 nodes + 2 unmanaged switches) |
| Requirements | IOSv 15.9; Ubuntu Server 24.04 with WireGuard, nftables, nginx, oauth2-proxy; Keycloak 25+ (all free); optional Cisco Secure Access trial |
| Exam mapping | CCNP Security SCOR 350-701 v2.0 — 4.1, 4.3 |
| Validation status | Static review — configs and the Keycloak script were statically checked (shellcheck) but not run on devices; all output is representative |

## 1. Objective

- Explain why ZTNA replaces "publish the app" and "full-tunnel VPN" for private applications: **per-application** access,
  **identity and posture** checked on every session, **no inbound exposure** of the data centre.
- Build the three ZTNA pieces with open-source tools and name their Secure Access equivalents: outbound **connector**
  (Resource Connector), **access broker** that authenticates and authorises (Secure Access cloud + private access rule),
  and the **published resource** (private resource definition).
- Compare **browser-based** (clientless) and **client-based** (Secure Client Zero Trust Access module) access and **VPN
  as a Service**, and know when each is used.

**Success criteria (measurable):** `nmap -Pn -p 1-1024,8080 203.0.113.2` from CL1 shows no open port; alice reaches
`https://app1.ztna.example.com` after SSO and gets the APP1 page; bob authenticates but gets **403** from oauth2-proxy;
from ZTNA-EDGE, `curl --max-time 3 http://10.0.100.10/` fails (only APP1:80 is reachable through the connector);
`wg show` on CONNECTOR shows a handshake younger than 2 minutes.

## 2. Scenario

Corp's expense app (APP1) is published to the Internet with a static NAT on port 8080 so field staff can use it. A
penetration test found it exposed and unpatched. The CISO wants it off the Internet without forcing everyone onto the
full-tunnel VPN. Only the finance group may use it, and the DC must have **no inbound** firewall openings.

## 3. Required Devices

| Device | Role | Suggested image | Free option | Qty |
|---|---|---|---|---|
| R1 | DC edge | IOSv 15.9 | CML Free reference image | 1 |
| ISP | Simulated Internet | IOSv 15.9 | CML Free reference image | 1 |
| APP1 | Private web app | Ubuntu Server 24.04 + nginx | Yes | 1 |
| CONNECTOR | Outbound tunnel + least-privilege forwarding | Ubuntu Server 24.04 + WireGuard + nftables | Yes | 1 |
| ZTNA-EDGE | Access broker: TLS, OIDC, group authorisation, reverse proxy | Ubuntu Server 24.04 + nginx + oauth2-proxy | Yes | 1 |
| IDP | OIDC identity provider | Keycloak 25+ on Ubuntu Server 24.04 | Yes | 1 |
| CL1 | Remote user with browser | Ubuntu desktop / container | Yes | 1 |
| SW-DC, SW-CLOUD | LAN segments | Unmanaged switch | Yes | 2 |
| Secure Access tenant | Optional real build of task 7 | Secure Access trial / dCloud demo, if offered to you | Evaluation only | 0–1 |

## 4. Topology

```mermaid
flowchart LR
    CL1["CL1 192.0.2.50<br/>browser"] ---|"192.0.2.0/24 Gi0/2"| ISP["ISP"]
    ISP ---|"Gi0/1 198.51.100.0/24"| EDGE["ZTNA-EDGE 198.51.100.10<br/>nginx + oauth2-proxy + wg0 172.16.250.1"]
    ISP --- IDP["IDP 198.51.100.20<br/>Keycloak realm corp"]
    ISP ---|"Gi0/0 203.0.113.0/30"| R1["R1 203.0.113.2<br/>WAN-IN: no inbound"]
    R1 ---|"Gi0/1 10.0.100.1/24"| CONN["CONNECTOR 10.0.100.20<br/>wg0 172.16.250.2"]
    R1 --- APP1["APP1 10.0.100.80:80"]
    CONN -. "WireGuard UDP 51820<br/>initiated OUTBOUND" .-> EDGE
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| R1 | Gi0/0 | 203.0.113.2/30 | WAN (PAT) |
| R1 | Gi0/1 | 10.0.100.1/24 | DC servers |
| ISP | Gi0/0 / Gi0/1 / Gi0/2 | 203.0.113.1/30, 198.51.100.1/24, 192.0.2.1/24 | transit |
| APP1 | eth0 | 10.0.100.80/24 | private app (HTTP 80) |
| CONNECTOR | eth0 / wg0 | 10.0.100.20/24 / 172.16.250.2/30 | connector |
| ZTNA-EDGE | eth0 / wg0 | 198.51.100.10/24 / 172.16.250.1/30 | app1.ztna.example.com |
| IDP | eth0 | 198.51.100.20/24 | idp.example.com |
| CL1 | eth0 | 192.0.2.50/24 | remote user; `/etc/hosts` maps the two names |

## 6. VLAN Table

Not applicable — each segment is one flat unmanaged-switch LAN (DC 10.0.100.0/24, cloud 198.51.100.0/24); no 802.1Q.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [configs/initial/R1.cfg](configs/initial/R1.cfg) | Legacy: static NAT 203.0.113.2:8080 → APP1:80 |
| [configs/final/R1.cfg](configs/final/R1.cfg), [configs/final/ISP.cfg](configs/final/ISP.cfg) | No inbound exposure; outbound tunnel only |
| [configs/final/CONNECTOR-wg0.conf](configs/final/CONNECTOR-wg0.conf), [configs/final/CONNECTOR-nftables.conf](configs/final/CONNECTOR-nftables.conf) | Outbound tunnel; forward only to APP1:80 |
| [configs/final/ZTNA-EDGE-wg0.conf](configs/final/ZTNA-EDGE-wg0.conf), [configs/final/ZTNA-EDGE-nginx.conf](configs/final/ZTNA-EDGE-nginx.conf), [configs/final/ZTNA-EDGE-oauth2-proxy.toml](configs/final/ZTNA-EDGE-oauth2-proxy.toml) | Broker: TLS, OIDC, group check |
| [configs/final/IDP-keycloak-setup.sh](configs/final/IDP-keycloak-setup.sh) | Realm, group, users, OIDC client, groups claim |

## 8. Implementation Steps

**Task 1 — See the problem.** Load the initial configs. From CL1: `curl http://203.0.113.2:8080/` returns APP1 and
`nmap -Pn -p 8080 203.0.113.2` shows it open. Anyone on the Internet can attack APP1 directly.

**Task 2 — Identity provider.** Install Keycloak with TLS for `idp.example.com` (lab CA certificate from `openssl req
-x509`; trust it on CL1 and ZTNA-EDGE), then run `IDP-keycloak-setup.sh`. It prompts for every password, creates realm
`corp`, group `app1-users`, users alice (member) and bob (not a member), and client `ztna-app1` with a `groups` claim.

**Task 3 — Outbound connector.** On CONNECTOR and ZTNA-EDGE generate WireGuard keys (`wg genkey | tee priv | wg pubkey`),
put them in the wg0 files, `wg-quick up wg0`. The connector dials out to 198.51.100.10:51820 and keeps the path open
with `PersistentKeepalive`; the edge has no `Endpoint` for it and can never start the conversation. This is the core
Resource Connector property: the DC opens **nothing** inbound. Load `CONNECTOR-nftables.conf` and enable forwarding
(`sysctl -w net.ipv4.ip_forward=1`): tunnel traffic may reach only 10.0.100.80 tcp/80.

**Task 4 — Remove the exposure.** Apply the final R1 config: static NAT gone, `WAN-IN` permits only return traffic and
the WireGuard replies, `DC-OUT-FILTER` lets only CONNECTOR reach the edge on UDP 51820.

**Task 5 — Broker.** On ZTNA-EDGE export `OAUTH2_PROXY_CLIENT_SECRET` (from Keycloak) and `OAUTH2_PROXY_COOKIE_SECRET`
in the service environment (`systemctl edit oauth2-proxy`), start `oauth2-proxy --config ZTNA-EDGE-oauth2-proxy.toml`
and nginx. Request flow: CL1 → TLS to nginx → oauth2-proxy → redirect to Keycloak → login → callback → oauth2-proxy
checks the `groups` claim against `allowed_groups` → proxies to 10.0.100.80 over wg0.

**Task 6 — Test as alice and bob.** Browse to `https://app1.ztna.example.com` as alice (APP1 page) and as bob (403 "You
do not have permission"). In nginx and oauth2-proxy logs each request carries the user — per-request identity that a
network VPN never gives the app owner.

**Task 7 — The same design in Cisco Secure Access (optional, needs a tenant).** Menu labels can change; check the user
guide for your release.

1. **Connect > Network Connections > Connector Groups** — add group `DC1`, choose the hypervisor/cloud, deploy two
   Resource Connector VMs (two for resilience) with the provisioning key, and wait for status *Connected*.
   Connectors need only outbound access to Secure Access.
2. **Resources > Private Resources** — add `APP1`: internal address 10.0.100.80, protocol TCP port 80; connector group
   `DC1`; enable **browser-based access** (Secure Access generates a public URL and front-ends TLS) and/or
   **client-based access** (Secure Client with the Zero Trust Access module intercepts traffic to the resource).
3. **Secure > Access Policy > Add Rule > Private Access** — *From*: group `app1-users` (synced from the IdP via SAML/SCIM);
   *To*: private resource `APP1`; *Endpoint requirements*: posture profile (client-based: OS version, disk encryption,
   firewall, anti-malware; browser-based: browser and OS checks); *Action*: Allow; optionally an IPS profile.
4. Users of applications that need non-HTTP protocols or full network access use **VPN as a Service** (Secure Client
   remote access VPN terminated in Secure Access) with its own private access rules.

## 9. Verification

| Command (where) | What it proves |
|---|---|
| `nmap -Pn -p 1-1024,8080 203.0.113.2` (CL1) | No inbound exposure |
| `wg show` (CONNECTOR) | `latest handshake` recent; tunnel initiated from inside |
| `show ip access-lists WAN-IN` (R1) | `deny ip any any log` counts probes, permits only return traffic |
| `curl -skI https://app1.ztna.example.com` (CL1) | 302 to `/oauth2/start` → IdP: no anonymous access |
| Browser as alice / bob | 200 with APP1 page / 403 |
| `curl --max-time 3 http://10.0.100.10/` (ZTNA-EDGE) | Not routed / dropped: per-app, not per-network |
| `nft list ruleset` + `journalctl -k \| grep ztna-deny` (CONNECTOR) | Least privilege enforced at the connector |

## 10. Expected Output

Representative:

```text
CL1$ nmap -Pn -p 1-1024,8080 203.0.113.2
All 1025 scanned ports on 203.0.113.2 are in ignored states.
Not shown: 1025 filtered tcp ports (no-response)

CONNECTOR$ sudo wg show
interface: wg0
  listening port: 41873
peer: k3Q...=
  endpoint: 198.51.100.10:51820
  allowed ips: 172.16.250.1/32
  latest handshake: 38 seconds ago
  persistent keepalive: every 25 seconds

CL1$ curl -skI https://app1.ztna.example.com/
HTTP/1.1 302 Found
Location: /oauth2/start?rd=%2F

ZTNA-EDGE$ journalctl -u oauth2-proxy | tail -2
198.51.100.1 - ... alice@corp.example.com [..] GET app1.ztna.example.com "/" HTTP/1.1 200
198.51.100.1 - ... bob@corp.example.com [..] GET app1.ztna.example.com "/oauth2/callback" HTTP/1.1 403
```

## 11. Troubleshooting Scenarios

**Fault 1 — Tunnel never comes up.** Break: remove the `permit udp host 10.0.100.20 host 198.51.100.10 eq 51820` line from
`DC-OUT-FILTER`. Symptom: `wg show` has no handshake; the browser gets 502 Bad Gateway from nginx. Diagnose:
`show ip access-lists DC-OUT-FILTER` (deny counter rises), `tcpdump -ni eth0 udp port 51820` on CONNECTOR shows only
outbound attempts. Fix: permit the connector's outbound flow. The real Resource Connector similarly needs its documented
outbound destinations allowed through the DC firewall.

**Fault 2 — Every user gets 403.** Break: in Keycloak delete the `groups` protocol mapper. Symptom: alice now also gets
403. Diagnose: decode the ID token (oauth2-proxy `--show-debug-on-error`, or the Keycloak *Client scopes > Evaluate*
tab) — no `groups` claim. Fix: restore the mapper with *Full group path* on, because `allowed_groups` uses `/app1-users`.

**Fault 3 — "Access works but too much is reachable."** Break: change AllowedIPs on ZTNA-EDGE to `10.0.100.0/24` and the
nftables rule to `ip daddr 10.0.100.0/24 accept`. Symptom: from ZTNA-EDGE you can reach R1 and CONNECTOR. Root cause:
network-level access instead of per-app access — the VPN problem ZTNA was supposed to remove. Fix: final files.

**Fault 4 — Redirect loop after login.** Break: set `redirect_url` to `http://...` (not https). Symptom: Keycloak shows
"Invalid parameter: redirect_uri". Fix: the redirect URI must match the client's registered value exactly.

## 12. Final Solution

Legacy static NAT removed; APP1 reachable only as `https://app1.ztna.example.com` after OIDC login and a group check;
the DC opens no inbound port; the connector forwards only APP1:80. Mapping: CONNECTOR ↔ Resource Connector (connector
group DC1), ZTNA-EDGE + oauth2-proxy ↔ Secure Access cloud with browser-based ZTNA and the private access rule,
`allowed_groups` ↔ rule *From*, nftables + AllowedIPs ↔ private resource definition (address, protocol, port).
Files: [configs/final](configs/final/R1.cfg).

## 13. Lessons Learned

- ZTNA authorises **an identity to an application**, every session; VPN authorises a device onto a network once.
- Outbound-only connectors remove the inbound attack surface, but the connector itself must be least-privilege.
- Browser-based access suits unmanaged devices and HTTP(S) apps (limited posture); client-based access adds stronger
  posture and non-web protocols; VPNaaS covers what ZTNA cannot.
- Group claims and exact redirect URIs are the usual identity-integration failures.

## 14. Cleanup and Reset

1. `wg-quick down wg0` on CONNECTOR and ZTNA-EDGE; delete the generated key files (`shred -u priv`).
2. Stop oauth2-proxy and nginx; remove the systemd environment overrides that hold the client and cookie secrets.
3. In Keycloak delete realm `corp` (removes users, group and client).
4. Restore `configs/initial/R1.cfg`, or delete and re-import the GNS3/CML project.
5. In a real tenant delete the private access rule, the private resource, the connector group and the connector VMs.
