# Lab 14-06 — Securing RESTCONF: HTTPS Only, Trusted Certificate, AAA Authorization and API Access Control

**Scope:** Exam — ENCOR 350-401 v1.2

| Item | Value |
|---|---|
| Lab ID | `encor-lab-14-06-securing-restconf-https-aaa` |
| Track / Module | CCNP ENCOR — [14 Network Security](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Intermediate |
| Estimated time | 120 minutes |
| Platforms | CML, EVE-NG, GNS3 |
| Requirements | Catalyst 8000V 17.x (CML reference image; RESTCONF is IOS XE only), 2 × Ubuntu with curl/openssl/nmap/Python 3 (free), Wireshark (free). 3 nodes — fits CML-Free |
| Exam mapping | ENCOR 350-401 v1.2 — 5.3 Describe REST API security (also 4.6 RESTCONF) |
| Validation status | Static review — configurations checked by `tools/lint_configs.py`; the Python client was syntax- and lint-checked only, not run against a router |

## 1. Objective

- Show, with a packet capture, why HTTP Basic authentication without TLS exposes credentials.
- Enable RESTCONF over HTTPS only, with a named trustpoint whose certificate carries the router's DNS name.
- Make clients trust that certificate explicitly (no `curl -k`, no `verify=False`) and verify its fingerprint out of band.
- Enforce TLS 1.2 or later and inspect the negotiated protocol and ciphers.
- Authenticate API users through AAA, require privilege 15 for RESTCONF, and restrict which hosts may reach the API.
- Limit connections and session lifetime, keep secrets out of scripts and shell history, and interpret API security failures.

## 2. Scenario

The automation team wants RESTCONF on all routers. The security review rejected the pilot because the
scripts used `curl -k`, credentials were stored in a Git repository, and the API answered from every user
VLAN. You must deliver an API that is reachable only from the automation host, encrypted with a certificate
that clients verify, protected by AAA, and a reference client that does it right.

## 3. Required Devices

| Device | Role | Suggested image | Qty |
|---|---|---|---|
| R1 | RESTCONF server | Catalyst 8000V 17.x (CML reference platform). IOSv has no RESTCONF | 1 |
| AUTOMATION | API client | Ubuntu 22.04/24.04: `curl`, `openssl`, `nmap`, `jq`, `python3`, `tcpdump`/Wireshark (free) | 1 |
| PC1 | Unauthorised client on the user LAN | Ubuntu 22.04/24.04 with `curl` (free) | 1 |

## 4. Topology

```mermaid
flowchart LR
    AUTO["AUTOMATION<br/>10.0.99.50<br/>curl / Python"] -- "Gi1 — 10.0.99.0/24<br/>HTTPS 443 allowed" --- R1["R1 (Cat8000v)<br/>RESTCONF over HTTPS<br/>r1.lab.example.com = 10.0.99.1"]
    PC1["PC1<br/>10.0.10.10"] -- "Gi2 — 10.0.10.0/24<br/>denied by API-CLIENTS" --- R1
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Notes |
|---|---|---|---|
| R1 | Lo0 | 10.0.0.1/32 | Router ID |
| R1 | Gi1 | 10.0.99.1/24 | API endpoint, `r1.lab.example.com` |
| R1 | Gi2 | 10.0.10.1/24 | User LAN |
| AUTOMATION | eth0 | 10.0.99.50/24 | `/etc/hosts`: `10.0.99.1 r1.lab.example.com` |
| PC1 | eth0 | 10.0.10.10/24 | gateway 10.0.10.1 |

## 6. VLAN Table

Not applicable — routed interfaces only.

## 7. Configuration Files

| Item | File |
|---|---|
| R1 final configuration | [configs/final/R1.cfg](configs/final/R1.cfg) |
| Reference client | [scripts/restconf_secure_get.py](scripts/restconf_secure_get.py) |

## 8. Implementation Steps

**Task 1 — Baseline and the clear-text problem.** Address the devices. On R1 configure a local user and the
legacy HTTP server:

```text
username apiuser privilege 15 algorithm-type scrypt secret CHANGE_ME_LAB_ONLY
ip http server
ip http authentication local
```

On AUTOMATION start `sudo tcpdump -i eth0 -w /tmp/http.pcap port 80`, then
`curl -s -o /dev/null -w '%{http_code}\n' -u apiuser http://10.0.99.1/` (curl prompts for the password).
Stop the capture and open it in Wireshark: the `Authorization: Basic ...` header is visible. Decode it with
`echo '<value>' | base64 -d` — the password is recovered. Basic authentication is encoding, not encryption.

**Task 2 — Certificate trustpoint with the right identity.**

```text
ip domain name lab.example.com
crypto pki trustpoint RESTCONF-TP
 enrollment selfsigned
 subject-name CN=r1.lab.example.com,O=Lab,C=US
 subject-alt-name r1.lab.example.com
 revocation-check none
 rsakeypair RESTCONF-KEY 2048
 hash sha256
R1# crypto pki enroll RESTCONF-TP
```

In production the certificate comes from an enterprise CA (Lab 14-08 builds one); a self-signed certificate is
acceptable only when clients pin it explicitly, as in Task 4.

**Task 3 — HTTPS-only RESTCONF with AAA.**

```text
no ip http server
ip http secure-server
ip http secure-trustpoint RESTCONF-TP
ip http tls-version TLSv1.2
aaa new-model
aaa authentication login default local
aaa authentication login HTTP-AUTH local
aaa authorization exec default local
aaa authorization exec HTTP-AUTHZ local
ip http authentication aaa login-authentication HTTP-AUTH
ip http authentication aaa exec-authorization HTTP-AUTHZ
restconf
```

Create a second user `viewer` at privilege 1 for the negative test. Wait until `show platform software yang-management process`
shows the `nginx` and `confd` processes running.

**Task 4 — Trust the certificate on the client.** On AUTOMATION:

```bash
echo '10.0.99.1 r1.lab.example.com' | sudo tee -a /etc/hosts
openssl s_client -connect r1.lab.example.com:443 -servername r1.lab.example.com </dev/null 2>/dev/null \
  | openssl x509 -out ~/r1-restconf.pem
openssl x509 -in ~/r1-restconf.pem -noout -subject -ext subjectAltName -fingerprint -sha1
```

On R1 compare with `show crypto pki certificates RESTCONF-TP` (Fingerprint SHA1). Only if they match — an
out-of-band check through the console — store the PEM as trusted. Then:

```bash
read -rs RESTCONF_PASS; export RESTCONF_PASS          # not stored in shell history
curl -s --cacert ~/r1-restconf.pem -u "apiuser:$RESTCONF_PASS" \
  -H 'Accept: application/yang-data+json' \
  https://r1.lab.example.com/restconf/data/ietf-interfaces:interfaces | jq '.["ietf-interfaces:interfaces"].interface[].name'
curl -s -o /dev/null -w '%{http_code}\n' --cacert ~/r1-restconf.pem https://10.0.99.1/restconf/  # name mismatch -> curl error 60
```

**Task 5 — TLS policy check.**

```bash
openssl s_client -connect r1.lab.example.com:443 -tls1_1 </dev/null    # must fail the handshake
openssl s_client -connect r1.lab.example.com:443 -tls1_2 </dev/null | grep -E 'Protocol|Cipher'
nmap --script ssl-enum-ciphers -p 443 10.0.99.1
```

Record the protocol versions and the cipher grades nmap reports.

**Task 6 — Restrict API clients and sessions.**

```text
ip access-list standard API-CLIENTS
 10 permit host 10.0.99.50
 20 deny   any log
ip http access-class ipv4 API-CLIENTS
ip http max-connections 5
ip http timeout-policy idle 60 life 300 requests 50
```

From PC1: `curl -m5 -sk https://10.0.10.1/restconf/` → connection refused/reset; check the ACL deny counter.
(PC1 uses `-k` only because it is the negative test — it never gets far enough for TLS to matter.)

**Task 7 — Authorization tests and status codes.**

| Test | Command | Expected |
|---|---|---|
| Correct admin | `curl ... -u "apiuser:$RESTCONF_PASS"` | `200` |
| Wrong password | `curl ... -u apiuser:wrong` | `401` |
| Privilege 1 user | `curl ... -u "viewer:$VIEWER_PASS"` | rejected (`401`; some releases answer `403`) |
| Non-existent path | `.../restconf/data/ietf-interfaces:nothing` | `400` or `404` with an `ietf-restconf:errors` body |

Use `-o /dev/null -w '%{http_code}\n'` to print only the status.

**Task 8 — Reference client.** Run the script with the secret in the environment, never as an argument:

```bash
export RESTCONF_CA=~/r1-restconf.pem RESTCONF_HOST=r1.lab.example.com RESTCONF_USER=apiuser
python3 scripts/restconf_secure_get.py         # prompts with getpass if RESTCONF_PASS is unset
```

Read the script: it builds a default TLS context (certificate and host name verified, TLS ≥ 1.2) and has no
option to disable verification. Change `RESTCONF_HOST` to `10.0.99.1` and observe the verification error message.

## 9. Verification

| Command | What it proves |
|---|---|
| `show ip http server status` | HTTP server disabled, HTTPS enabled, trustpoint, TLS version, authentication method, access class, max connections |
| `show ip http server secure status` | Secure server parameters (cipher suites, trustpoint) |
| `show crypto pki certificates RESTCONF-TP` | Subject, SAN, validity, fingerprint used for pinning |
| `show running-config \| include restconf\|ip http` | RESTCONF enabled, HTTPS-only settings |
| `show ip access-lists API-CLIENTS` | Hits from 10.0.99.50 and denied PC1 attempts |
| `show platform software yang-management process` | confd/nginx running for RESTCONF |
| `openssl s_client ... -tls1_1` | Old TLS versions refused |
| `curl -w '%{http_code}'` / Python client | 200 vs 401 vs TLS errors interpreted correctly |

## 10. Expected Output

Representative output:

```text
R1# show ip http server status | include server status|secure server|trustpoint|authentication|access class|TLS
HTTP server status: Disabled
HTTP secure server status: Enabled
HTTP secure server trustpoint: RESTCONF-TP
HTTP server authentication method: aaa
HTTP server access class: API-CLIENTS
HTTP secure server TLS version: TLSv1.2
```

```text
$ curl -s -o /dev/null -w '%{http_code}\n' --cacert ~/r1-restconf.pem -u apiuser:wrong \
    https://r1.lab.example.com/restconf/data/ietf-interfaces:interfaces
401
$ curl --cacert ~/r1-restconf.pem https://10.0.99.1/restconf/
curl: (60) SSL: no alternative certificate subject name matches target host name '10.0.99.1'
```

```text
$ python3 scripts/restconf_secure_get.py
HTTP 200: OK - authenticated, authorised, data returned
  GigabitEthernet1         enabled=True
  GigabitEthernet2         enabled=True
  Loopback0                enabled=True
```

## 11. Troubleshooting Scenarios

**Fault A — Client works only with `-k`**

- *Break it:* `no subject-alt-name r1.lab.example.com` in RESTCONF-TP, re-enroll (`crypto pki enroll RESTCONF-TP` after removing the old certificate with `no crypto pki certificate chain RESTCONF-TP`).
- *Symptoms:* curl error 60 / Python `Hostname mismatch` even with the new PEM; the team "fixes" it with `-k`.
- *Diagnose:* `openssl x509 -in r1-restconf.pem -noout -ext subjectAltName` — empty; modern clients ignore the CN.
- *Fix:* restore the SAN and re-enroll; never ship `-k` / `verify=False`.

**Fault B — PC1 can reach the API**

- *Break it:* `no ip http access-class ipv4 API-CLIENTS`.
- *Symptoms:* PC1 gets a TLS handshake and a `401` prompt — the API is exposed to password guessing from the user LAN.
- *Diagnose:* `show ip http server status | include access class`.
- *Fix:* restore the access class (and, in production, also filter TCP 443 to the router with the iACL from Lab 14-05).

**Fault C — Every API call returns 401 after enabling AAA**

- *Break it:* remove `ip http authentication aaa exec-authorization HTTP-AUTHZ` and `aaa authorization exec default local`.
- *Symptoms:* apiuser authenticates but RESTCONF answers 401.
- *Root cause:* RESTCONF requires privilege 15; without exec authorization the session gets privilege 1.
- *Fix:* restore exec authorization for HTTP.

**Fault D — Legacy client fails after hardening**

- *Break it:* on AUTOMATION run `curl --tls-max 1.1 ...`.
- *Symptoms:* `TLS alert, protocol version` / handshake failure.
- *Diagnose:* `openssl s_client -tls1_1` fails, `-tls1_2` works; `show ip http server status | include TLS`.
- *Fix:* upgrade the client — do not lower the server's minimum.

## 12. Final Solution

R1 serves RESTCONF only over HTTPS with trustpoint RESTCONF-TP (CN and SAN `r1.lab.example.com`), TLS 1.2 minimum,
AAA login and exec authorization (privilege 15 required), access limited to 10.0.99.50, at most five connections and
bounded session lifetimes. Clients pin the certificate verified out of band, read credentials from the environment
or getpass, and handle 401/403/TLS errors explicitly. Config: [R1](configs/final/R1.cfg) · client: [restconf_secure_get.py](scripts/restconf_secure_get.py).

## 13. Lessons Learned

- REST API security = transport (TLS with a verified identity) + authentication + authorization + exposure control + secret hygiene + logging.
- `-k` and `verify=False` turn TLS into encryption to an unknown party; fix the certificate instead.
- The certificate SAN must match the name clients use; the CN alone is ignored.
- Basic authentication is acceptable only inside TLS and with least-privilege accounts; tokens (Lab 14-07) reduce password exposure further.
- Restrict *who can connect* (access-class/iACL) as well as *who can log in*.

> **ملاحظة:** المصادقة Basic مجرد ترميز Base64 وليست تشفيراً؛ لا تُستخدم إلا داخل TLS مع التحقق من الشهادة.

## 14. Cleanup and Reset

1. `no restconf`, `no ip http secure-server`, `no ip http access-class ipv4 API-CLIENTS`, `no ip http authentication aaa`.
2. Remove the certificate and keys: `no crypto pki trustpoint RESTCONF-TP` and `crypto key zeroize rsa RESTCONF-KEY`.
3. `no username viewer`, `no aaa new-model` (from the console).
4. On AUTOMATION remove `~/r1-restconf.pem`, `/tmp/http.pcap`, the `/etc/hosts` line, and `unset RESTCONF_PASS`.
5. Full reset: `write erase` + `reload` without saving. GNS3: delete or rebuild with `python3 tools/gns3_lab.py build ccnp-enterprise/encor/14-network-security/labs/encor-lab-14-06-securing-restconf-https-aaa --replace`. CML: Stop → Wipe → Delete.
