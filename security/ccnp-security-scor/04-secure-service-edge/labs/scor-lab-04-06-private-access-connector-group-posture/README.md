# Lab 04-06 — Private Access in Production: Connector Group, Posture and a Five-Fault Outage

| Item | Value |
|---|---|
| Lab ID | `scor-lab-04-06-private-access-connector-group-posture` |
| Track / Module | Security — CCNP Security SCOR — [04 Secure Service Edge](../../README.md) |
| Level | 2 Intermediate |
| Difficulty | Advanced |
| Estimated time | 240 minutes |
| Platforms | GNS3, CML, EVE-NG (9 nodes + 3 unmanaged switches) |
| Requirements | IOSv 15.9; Ubuntu 24.04 with WireGuard, nginx, oauth2-proxy, chrony, Keycloak (free); optional Cisco Secure Access trial |
| Exam mapping | CCNP Security SCOR 350-701 v2.0 — 4.1, 4.3 |
| Validation status | Static review — configs and `ztna_probe.sh` (shellcheck) were checked, not run on devices; output is representative |

## 1. Objective

- Operate private access with **redundant connectors in one connector group** and see how redundancy can hide a broken
  connector.
- Resolve private resources with **internal DNS** from the connectors, and keep resource definitions (FQDN, port)
  aligned with the real application.
- Enforce an **endpoint requirement** (managed-device certificate) in addition to user identity and group.
- Diagnose an outage across connector, edge, IdP and time, and restore it with measurable proof.

**Success criteria (measurable):** `ztna_probe.sh 20 …` on CL1 prints `success: 20/20`; the ZTNA-EDGE log shows both
`upstream=172.16.250.2:8080` and `upstream=172.16.251.2:8080`; CL2 (no device certificate) gets
`400 No required SSL certificate was sent`; bob (not in `finance`) gets 403; `chronyc tracking` on ZTNA-EDGE shows
`Leap status: Normal` with an offset under 1 s; the five faults are documented with evidence.

## 2. Scenario

After lab 04-02 Corp moved APP1 to port 8080 and added a second connector for resilience. Monday morning: the help desk
reports "the finance app fails for everyone", then "it works for some people sometimes", and security reports that a
personal laptop was seen using the app. You own the incident.

## 3. Required Devices

| Device | Role | Suggested image | Free option | Qty |
|---|---|---|---|---|
| R1 | DC edge, internal DNS (`ip dns server`) | IOSv 15.9 | CML Free reference image | 1 |
| ISP | Internet + NTP master | IOSv 15.9 | CML Free reference image | 1 |
| APP1 | Private app on 8080 | Ubuntu Server 24.04 + nginx | Yes | 1 |
| CONN-A, CONN-B | Connector group DC1 | Ubuntu Server 24.04 + WireGuard + nginx stream | Yes | 2 |
| ZTNA-EDGE | TLS, device certificate check, OIDC, upstream load balancing | Ubuntu Server 24.04 + nginx + oauth2-proxy | Yes | 1 |
| IDP | Keycloak realm `corp`, group `finance` | Ubuntu Server 24.04 + Keycloak | Yes | 1 |
| CL1 / CL2 | Managed laptop with device certificate / BYOD | Ubuntu desktop containers | Yes | 2 |
| SW-DC, SW-CLOUD, SW-USERS | LANs | Unmanaged switch | Yes | 3 |

## 4. Topology

```mermaid
flowchart LR
    CL1["CL1 192.0.2.50<br/>device cert"] --- U["SW-USERS 192.0.2.0/24"]
    CL2["CL2 192.0.2.60<br/>BYOD"] --- U
    U ---|"Gi0/2"| ISP["ISP<br/>NTP master"]
    ISP ---|"Gi0/1 198.51.100.0/24"| EDGE["ZTNA-EDGE 198.51.100.10<br/>wg0 .250.1 / wg1 .251.1"]
    ISP --- IDP["IDP 198.51.100.20"]
    ISP ---|"Gi0/0 203.0.113.0/30"| R1["R1 203.0.113.2<br/>DNS 10.0.100.1"]
    R1 ---|"Gi0/1 10.0.100.0/24"| DC["SW-DC"]
    DC --- A["CONN-A 10.0.100.21<br/>wg0 172.16.250.2"]
    DC --- B["CONN-B 10.0.100.22<br/>wg0 172.16.251.2"]
    DC --- APP["APP1 10.0.100.80:8080"]
    A -. "UDP 51820 outbound" .-> EDGE
    B -. "UDP 51821 outbound" .-> EDGE
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| R1 | Gi0/0 / Gi0/1 | 203.0.113.2/30 / 10.0.100.1/24 | edge, DNS for `corp.example.com` |
| ISP | Gi0/0 / Gi0/1 / Gi0/2 | 203.0.113.1/30, 198.51.100.1/24, 192.0.2.1/24 | transit, NTP |
| APP1 | eth0 | 10.0.100.80/24 | `app1.corp.example.com:8080` |
| CONN-A | eth0 / wg0 | 10.0.100.21/24 / 172.16.250.2/30 | connector |
| CONN-B | eth0 / wg0 | 10.0.100.22/24 / 172.16.251.2/30 | connector |
| ZTNA-EDGE | eth0 / wg0 / wg1 | 198.51.100.10/24 / 172.16.250.1/30 / 172.16.251.1/30 | `app1.ztna.example.com` |
| IDP | eth0 | 198.51.100.20/24 | `idp.example.com` |
| CL1 / CL2 | eth0 | 192.0.2.50/24 / 192.0.2.60/24 | users |

## 6. VLAN Table

Not applicable — three flat segments on unmanaged switches; no 802.1Q.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [configs/initial/](configs/initial/R1.cfg) | Outage state (faults are in the CONN-A, CONN-B and ZTNA-EDGE files; R1 and ISP are correct) |
| [configs/final/R1.cfg](configs/final/R1.cfg), [configs/final/ISP.cfg](configs/final/ISP.cfg) | Edge ACLs for two connectors, internal DNS, NTP |
| [configs/final/CONN-A-nginx-stream.conf](configs/final/CONN-A-nginx-stream.conf), [CONN-B](configs/final/CONN-B-nginx-stream.conf), [CONN-A-wg0](configs/final/CONN-A-wg0.conf), [CONN-B-wg0](configs/final/CONN-B-wg0.conf) | Connector group |
| [configs/final/ZTNA-EDGE-nginx.conf](configs/final/ZTNA-EDGE-nginx.conf), [log format](configs/final/ZTNA-EDGE-nginx-logformat.conf), [oauth2-proxy](configs/final/ZTNA-EDGE-oauth2-proxy.toml), [chrony](configs/final/ZTNA-EDGE-chrony.conf), [WireGuard](configs/final/ZTNA-EDGE-wg.conf) | Edge |
| [scripts/ztna_probe.sh](scripts/ztna_probe.sh) | Success-ratio probe |

## 8. Implementation Steps

**Task 1 — Build the device CA and certificates.** On an admin host: create `corp-device-ca` (`openssl req -x509 …`),
issue `cl1-device` (CN=CL1.corp.example.com) and install it on CL1 only. Install the CA certificate on ZTNA-EDGE as
`/etc/ssl/lab/corp-device-ca.crt`. In Keycloak (realm `corp`) create group `finance` with alice as member and bob
outside it, and the `groups` mapper with full path (as in lab 04-02).

**Task 2 — Load the outage state.** Apply all `configs/initial/*` files. Bring up both tunnels, start nginx and
oauth2-proxy (secrets via `systemctl edit` environment). On the instructor console inject the time fault:
`timedatectl set-ntp false && date -s '+12 min'` on ZTNA-EDGE.

**Task 3 — Measure before touching.** Log in as alice from CL1's browser, export the session cookie, then
`./ztna_probe.sh 20 cl1-device.crt cl1-device.key cookies.txt`. Try CL2 as alice. Record the numbers.

**Task 4 — Troubleshoot layer by layer** (fill the fault table as you go):

| Layer | Commands |
|---|---|
| Tunnel | `wg show` on both connectors and the edge: handshakes, transfer counters |
| Connector → app | on each connector: `getent hosts app1.corp.example.com`, `curl -m3 http://app1.corp.example.com:8080/`, `ss -ltnp` |
| Edge → connector | `curl -m3 http://172.16.250.2:8080/` and `.251.2`; `tail /var/log/nginx/ztna.log` (`upstream=`, `status=`) |
| Identity | `journalctl -u oauth2-proxy` — look for `id_token`/`issued in the future`/`expired`, and for 403 "unauthorized group" |
| Posture | nginx log `verify=NONE` vs `SUCCESS`; `curl -v https://app1.ztna.example.com` from CL2 |
| Time | `chronyc sources`, `chronyc tracking`, `date -u` on edge vs IdP |

**Task 5 — Fix and re-measure** until all success criteria hold. Stop CONN-A (`wg-quick down wg0`) and run the probe
again: the group must still return 20/20 through CONN-B. Restart CONN-A.

**Task 6 — Map to Secure Access (optional build).** Labels can differ by release.

| Lab element | Secure Access |
|---|---|
| CONN-A + CONN-B behind one upstream | **Connector group** with two or more Resource Connectors; status per connector in the dashboard; size the group for throughput and redundancy |
| Connector resolves with R1 | Connectors use the DC's DNS: private resources defined by internal FQDN must resolve from the connector's network |
| nginx stream `app1.corp.example.com:8080` | **Private resource**: address(es), protocol and port, connector group, access methods |
| `ssl_verify_client on` | **Endpoint requirements** in the private access rule: client-based posture (OS, disk encryption, firewall, anti-malware, certificates where offered) or browser-based posture |
| `allowed_groups ["/finance"]` | Rule *From*: IdP group, synchronised by SAML/SCIM |
| Edge logs with device + upstream | **Monitor > Activity Search** / private access events: user, resource, rule, posture result, connector |

## 9. Verification

| Command (where) | Expected |
|---|---|
| `./ztna_probe.sh 20 …` (CL1) | `success: 20/20` |
| `grep -c 'upstream=172.16.25[01].2' /var/log/nginx/ztna.log` (edge) | both connectors used |
| `curl -sk https://app1.ztna.example.com/` (CL2) | 400, no required SSL certificate |
| browser as bob (CL1) | 403 |
| `chronyc tracking` (edge) | `Leap status : Normal`, offset < 1 s |
| `show ip access-lists DC-OUT-FILTER` (R1) | permits on both WireGuard ports, DNS to 10.0.100.1 |

## 10. Expected Output

Representative:

```text
CL1$ ./ztna_probe.sh 20 cl1-device.crt cl1-device.key cookies.txt     # before the fixes
request failed: HTTP 502
request failed: HTTP 403
...
success: 0/20  failed: 20

EDGE$ journalctl -u oauth2-proxy | tail -1
[oauthproxy.go] Error redeeming code during OAuth2 callback: could not verify id_token: oidc: token issued in the future

EDGE$ tail -2 /var/log/nginx/ztna.log                                   # after the fixes
2026-12-30T10:14:02+00:00 192.0.2.50 device="CN=CL1.corp.example.com" verify=SUCCESS status=200 upstream=172.16.250.2:8080 rt=0.004
2026-12-30T10:14:02+00:00 192.0.2.50 device="CN=CL1.corp.example.com" verify=SUCCESS status=200 upstream=172.16.251.2:8080 rt=0.005

CL1$ ./ztna_probe.sh 20 cl1-device.crt cl1-device.key cookies.txt
success: 20/20  failed: 0
```

## 11. Troubleshooting Scenarios

| # | Symptom | Evidence to find |
|---|---|---|
| 1 | Login fails for everyone after the IdP redirect | oauth2-proxy: `token issued in the future`; `date -u` differs ~12 min from IDP; chrony has no reachable source |
| 2 | After login, everyone gets 403 | oauth2-proxy: user not in allowed groups; token has `/finance`, config has `finance` |
| 3 | Requests via CONN-A fail | CONN-A: `getent hosts app1.corp.example.com` fails; nginx error log `could not be resolved`; resolver 192.0.2.53 |
| 4 | Requests via CONN-B fail with connection refused | APP1 `ss -ltn` shows only 8080; CONN-B forwards to :80 |
| 5 | BYOD laptop can use the app | edge log `verify=NONE status=200`; `ssl_verify_client optional` |

Note how faults 3 and 4 together give 502 for all; with only one of them, nginx's `max_fails` hides the broken connector
and users report "sometimes slow". Redundancy needs monitoring of each member.

## 12. Final Solution

| # | Root cause | Fix |
|---|---|---|
| 1 | Edge clock 12 min ahead; NTP source unreachable from the lab | chrony to 198.51.100.1 with `makestep` ([file](configs/final/ZTNA-EDGE-chrony.conf)) |
| 2 | `allowed_groups = ["finance"]` vs full-path claim `/finance` | `allowed_groups = ["/finance"]` |
| 3 | CONN-A resolves private names with a public resolver | `resolver 10.0.100.1` |
| 4 | Resource port stale (80) on CONN-B after app moved to 8080 | update the resource definition to 8080 on every connector |
| 5 | Endpoint requirement not enforced | `ssl_verify_client on` |

Final configs: [configs/final](configs/final/ZTNA-EDGE-nginx.conf).

## 13. Lessons Learned

- A connector group is only redundant if every member is healthy; monitor members, not just the service.
- Private resource definitions (name, port) are configuration that drifts with the application; own them with change
  control.
- Connectors must use internal DNS for internal names.
- Identity integrations break on claims format and on time: NTP is a security dependency.
- "Optional" posture is no posture.

## 14. Cleanup and Reset

1. `wg-quick down wg0` on CONN-A and CONN-B, `wg-quick down wg0; wg-quick down wg1` on the edge; shred generated keys.
2. Re-enable NTP on ZTNA-EDGE (`timedatectl set-ntp true`) and fix the clock.
3. Delete the device CA private key and the client certificates; remove realm `corp` in Keycloak.
4. Restore `configs/initial/*` to repeat, or delete and re-import the GNS3/CML project.
