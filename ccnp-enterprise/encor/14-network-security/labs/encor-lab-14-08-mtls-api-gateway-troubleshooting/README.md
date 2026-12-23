# Lab 14-08 — Mutual-TLS API Gateway with a Private CA in Front of RESTCONF: Build and Troubleshoot

**Scope:** Exam — ENCOR 350-401 v1.2

| Item | Value |
|---|---|
| Lab ID | `encor-lab-14-08-mtls-api-gateway-troubleshooting` |
| Track / Module | CCNP ENCOR — [14 Network Security](../../README.md) |
| Level | 3 Advanced |
| Difficulty | Expert |
| Estimated time | 240 minutes |
| Platforms | CML, EVE-NG, GNS3 |
| Requirements | Catalyst 8000V 17.x (CML reference image; RESTCONF is IOS XE only), Ubuntu gateway with nginx + openssl 3 + chrony (free), 2 × Ubuntu clients (free). 4 nodes — fits CML-Free |
| Exam mapping | ENCOR 350-401 v1.2 — 5.3 Describe REST API security (also 4.6 RESTCONF) |
| Validation status | Static review — router config checked by `tools/lint_configs.py`; `scripts/lab_ca.sh` passes shellcheck; nothing was run on an emulator |

## 1. Objective

- Run a private CA and issue server and client certificates with the correct Extended Key Usage and SAN.
- Enrol IOS XE in that CA with terminal enrolment (CSR on the router, key never leaves it).
- Build an API gateway that terminates mutual TLS, checks revocation, authorises per client certificate and HTTP method, rate-limits per identity, and verifies the upstream router certificate.
- Prevent bypass: the router answers RESTCONF only from the gateway.
- Diagnose six realistic API-security failures from client error messages, gateway logs and IOS PKI output.

## 2. Scenario

After Labs 14-06 and 14-07 the security architect wants no service account to rely on passwords alone. Every
automation job gets its own client certificate; the report job may only read, the change job may read and write.
A gateway enforces this centrally and keeps an audit trail by certificate identity. When a job server is
decommissioned its certificate is revoked. You build the chain, then work through the incident tickets the
operations team raised during the pilot.

## 3. Required Devices

| Device | Role | Suggested image | Qty |
|---|---|---|---|
| R1 | RESTCONF server `r1.lab.example.com` | Catalyst 8000V 17.x (CML reference platform) | 1 |
| GW | mTLS gateway `api.lab.example.com`, lab CA host, NTP server | Ubuntu 22.04/24.04 with `nginx`, `openssl`, `chrony` (free), 2 NICs | 1 |
| AUTOMATION | Client jobs `svc-report` and `svc-admin` | Ubuntu 22.04/24.04 with `curl`, `openssl`, `jq` (free) | 1 |
| PC1 | Tries to reach RESTCONF directly | Ubuntu 22.04/24.04 with `curl` (free) | 1 |

In production the CA is a dedicated, offline-protected system; running it on the gateway is a lab shortcut.

## 4. Topology

```mermaid
flowchart LR
    AUTO["AUTOMATION<br/>10.0.99.50<br/>svc-report / svc-admin certs"] -- "10.0.99.0/24<br/>mTLS 443" --- GW["GW nginx<br/>eth0 10.0.99.10 api.lab.example.com<br/>eth1 10.0.100.10<br/>lab CA, CRL, NTP"]
    GW -- "10.0.100.0/24<br/>TLS 443, upstream cert verified" --- R1["R1 (Cat8000v)<br/>Gi1 10.0.100.1 r1.lab.example.com<br/>RESTCONF, access-class GW only"]
    PC1["PC1<br/>10.0.10.10"] -- "Gi2 — 10.0.10.0/24<br/>bypass attempt" --- R1
```

GW does not route between its interfaces (`net.ipv4.ip_forward=0`), so the only path from AUTOMATION to R1 is through nginx.

## 5. IP Addressing Table

| Device | Interface | IPv4 | Name |
|---|---|---|---|
| R1 | Gi1 | 10.0.100.1/24 | r1.lab.example.com |
| R1 | Gi2 | 10.0.10.1/24 | — |
| R1 | Lo0 | 10.0.0.1/32 | — |
| GW | eth0 | 10.0.99.10/24 | api.lab.example.com |
| GW | eth1 | 10.0.100.10/24 | — |
| AUTOMATION | eth0 | 10.0.99.50/24 | hosts: `10.0.99.10 api.lab.example.com` |
| PC1 | eth0 | 10.0.10.10/24 (gw 10.0.10.1) | — |

## 6. VLAN Table

Not applicable — routed interfaces and point-to-point Linux links only.

## 7. Configuration Files

| Item | File |
|---|---|
| R1 | [configs/final/R1.cfg](configs/final/R1.cfg) |
| GW nginx site | [configs/final/GW/api-gateway.conf](configs/final/GW/api-gateway.conf) |
| Lab CA helper | [scripts/lab_ca.sh](scripts/lab_ca.sh) |

## 8. Implementation Steps

**Task 1 — Time first.** Certificates are only as good as the clocks. On GW: `sudo apt-get install -y nginx chrony`,
add `allow 10.0.100.0/24` and `local stratum 8` to `/etc/chrony/chrony.conf`, restart chrony. On R1:
`clock timezone UTC 0 0`, `ntp server 10.0.100.10`; wait for `show ntp status` → synchronized.

**Task 2 — Lab CA and certificates (on GW).**

```bash
cd ~ && cp /path/to/scripts/lab_ca.sh . && chmod +x lab_ca.sh
./lab_ca.sh init
./lab_ca.sh server api.lab.example.com
./lab_ca.sh client svc-report
./lab_ca.sh client svc-admin
openssl x509 -in lab-ca/issued/svc-report.pem -noout -subject -ext extendedKeyUsage
```

Install the gateway files: `sudo install -d -m 750 /etc/nginx/pki`, copy `lab-ca/ca.pem`, `lab-ca/crl.pem`,
`lab-ca/issued/api.lab.example.com.{pem,key}` there (`chmod 640` on the key, group `www-data`). Copy each client's
`.pem` and `.key` to AUTOMATION over SCP, together with `ca.pem`; then delete the client keys from GW.

**Task 3 — Enrol R1 with terminal enrolment.**

```text
crypto pki trustpoint LAB-CA
 enrollment terminal pem
 subject-name CN=r1.lab.example.com
 subject-alt-name r1.lab.example.com
 revocation-check none
 rsakeypair R1-API-KEY 2048
 hash sha256
R1(config)# crypto pki authenticate LAB-CA        ! paste ca.pem, confirm the fingerprint against
                                                   ! openssl x509 -in lab-ca/ca.pem -noout -fingerprint -sha1
R1(config)# crypto pki enroll LAB-CA               ! answer the prompts; the CSR is printed in PEM
```

Copy the CSR to GW as `r1.csr` and sign it: `./lab_ca.sh sign-csr r1.csr r1.lab.example.com`. Import the result:
`crypto pki import LAB-CA certificate` and paste `lab-ca/issued/r1.lab.example.com.pem`. The private key was
generated on R1 and never left it.

**Task 4 — RESTCONF only for the gateway.** Apply the HTTPS, AAA and `restconf` lines from R1.cfg, including:

```text
ip http secure-trustpoint LAB-CA
ip access-list standard API-GATEWAY-ONLY
 10 permit host 10.0.100.10
 20 deny   any log
ip http access-class ipv4 API-GATEWAY-ONLY
```

From PC1 `curl -m5 -sk https://10.0.10.1/restconf/` must fail. From GW (hosts entry `10.0.100.1 r1.lab.example.com`):
`curl --cacert /etc/nginx/pki/ca.pem -u svc-api https://r1.lab.example.com/restconf/data/ietf-interfaces:interfaces -o /dev/null -w '%{http_code}\n'` → 200.

**Task 5 — Gateway.** Install [api-gateway.conf](configs/final/GW/api-gateway.conf) in `/etc/nginx/conf.d/`, then
`sudo nginx -t && sudo systemctl reload nginx`. Read each block: `ssl_verify_client on` + `ssl_client_certificate`
(mTLS), `ssl_crl` (revocation), the `map` (authorisation per certificate and method), `limit_req` keyed on the
certificate DN (rate limit per identity), `proxy_ssl_verify` + `proxy_ssl_name` (upstream identity), and the audit log format.

**Task 6 — Functional tests from AUTOMATION.**

```bash
read -rs RC_PASS; export RC_PASS
B=https://api.lab.example.com/restconf/data
C="--cacert ca.pem -s -o /dev/null -w %{http_code}\n -u svc-api:$RC_PASS -H Accept:application/yang-data+json"
curl $C --cert svc-report.pem --key svc-report.key $B/ietf-interfaces:interfaces            # 200
curl $C $B/ietf-interfaces:interfaces                                                       # 400 (no client cert)
curl $C --cert svc-report.pem --key svc-report.key -X PATCH -d '{}' $B/Cisco-IOS-XE-native:native  # 403 (report may only GET)
curl $C --cert svc-admin.pem --key svc-admin.key $B/ietf-interfaces:interfaces              # 200
for i in $(seq 30); do curl $C --cert svc-report.pem --key svc-report.key $B/ietf-interfaces:interfaces; done | sort | uniq -c   # 200s then 429s
```

Then read `/var/log/nginx/api_audit.log` on GW: every line names the certificate subject and serial.

**Task 7 — Revocation.** Decommission the report job: on GW `./lab_ca.sh revoke lab-ca/issued/svc-report.pem`,
copy the new `lab-ca/crl.pem` to `/etc/nginx/pki/` and reload nginx. The report call now fails with HTTP 400
("The SSL certificate error"); the audit log shows `verify=FAILED:certificate revoked`. svc-admin still works.

**Task 8 — Incident tickets.** Break, observe and fix each scenario in section 11 one at a time; for each write the
symptom as the user reported it, the evidence you collected, the root cause and the fix.

## 9. Verification

| Command | Where | What it proves |
|---|---|---|
| `show crypto pki certificates verbose LAB-CA` | R1 | CA and router certificates, validity dates, key usage, SAN |
| `show crypto pki trustpoints status` | R1 | Trustpoint LAB-CA granted/enrolled |
| `show ip http server status` | R1 | HTTPS with LAB-CA, AAA, access class API-GATEWAY-ONLY |
| `show ntp status` | R1 | Clock synchronised (certificate validity depends on it) |
| `sudo nginx -t` | GW | Configuration syntax |
| `openssl s_client -connect api.lab.example.com:443 -cert ... -key ... -CAfile ca.pem` | AUTOMATION | Server cert chain, acceptable client CA names, TLS version |
| `tail /var/log/nginx/api_audit.log` | GW | cert DN, serial, verify result, status, upstream status |
| `tail /var/log/nginx/error.log` | GW | Upstream verification and client-certificate errors |
| `curl` status table (Task 6) | AUTOMATION | 200 / 400 / 403 / 429 per identity |

## 10. Expected Output

Representative output:

```text
R1# show crypto pki certificates LAB-CA
Certificate
  Status: Available
  Certificate Serial Number (hex): 1003
  Certificate Usage: General Purpose
  Issuer:
    cn=Lab Root CA
  Subject:
    Name: r1.lab.example.com
    cn=r1.lab.example.com
  Validity Date:
    start date: 10:02:11 UTC Dec 15 2026
    end   date: 10:02:11 UTC Dec 15 2027
  Associated Trustpoints: LAB-CA
CA Certificate
  Status: Available
  ...
    cn=Lab Root CA
```

```text
2026-12-15T10:40:01+00:00 client=10.0.99.50 cert="CN=svc-report" serial=1002 verify=SUCCESS "GET /restconf/data/ietf-interfaces:interfaces" status=200 upstream=200 rt=0.214
2026-12-15T10:40:03+00:00 client=10.0.99.50 cert="CN=svc-report" serial=1002 verify=SUCCESS "PATCH /restconf/data/Cisco-IOS-XE-native:native" status=403 upstream=- rt=0.000
2026-12-15T10:40:09+00:00 client=10.0.99.50 cert="CN=svc-report" serial=1002 verify=SUCCESS "GET /restconf/data/ietf-interfaces:interfaces" status=429 upstream=- rt=0.000
2026-12-15T10:52:40+00:00 client=10.0.99.50 cert="CN=svc-report" serial=1002 verify=FAILED:certificate revoked "GET /restconf/data/ietf-interfaces:interfaces" status=400 upstream=- rt=0.000
```

```text
     12 200
     18 429
```

## 11. Troubleshooting Scenarios

**Ticket 1 — "The report job stopped working overnight"**

- *Break it:* `./lab_ca.sh expired-client svc-old` and use that certificate as the report job's.
- *Symptoms:* HTTP 400 "The SSL certificate error"; job log shows no RESTCONF error body.
- *Evidence:* audit log `verify=FAILED:certificate has expired`; `openssl x509 -in svc-old.pem -noout -dates`.
- *Fix:* issue a new certificate; monitor expiry dates (e.g. 30 days ahead).

**Ticket 2 — "The new job's certificate is rejected although it is from our CA"**

- *Break it:* issue a client certificate with `./lab_ca.sh server svc-new.lab.example.com` (serverAuth EKU) and use it as a client cert.
- *Symptoms:* handshake or 400 error on every call.
- *Evidence:* audit log `verify=FAILED:unsupported certificate purpose`; `openssl x509 -noout -ext extendedKeyUsage` shows only TLS Web Server Authentication.
- *Fix:* issue with the `client` profile (clientAuth EKU).

**Ticket 3 — "Every client fails since Monday"**

- *Break it:* do not regenerate the CRL for more than 7 days (simulate: on GW set the date forward with `sudo date -s '+8 days'` after stopping chrony, then reload nginx).
- *Symptoms:* all clients fail, including svc-admin.
- *Evidence:* audit log `verify=FAILED:CRL has expired`; `openssl crl -in /etc/nginx/pki/crl.pem -noout -nextupdate`.
- *Fix:* regenerate and redeploy the CRL on a schedule shorter than `default_crl_days`; restore the clock and chrony.

**Ticket 4 — "Gateway returns 502 Bad Gateway"**

- *Break it:* change `proxy_ssl_name` to `router1.lab.example.com`.
- *Symptoms:* 502 for all authorised calls; audit log `upstream=502`.
- *Evidence:* `/var/log/nginx/error.log` → `upstream SSL certificate does not match "router1.lab.example.com"`.
- *Fix:* the upstream name must match R1's SAN. Do not "fix" it with `proxy_ssl_verify off`.

**Ticket 5 — "Router refuses to import its certificate"**

- *Break it:* on R1 `no ntp server 10.0.100.10` and `clock set 10:00:00 1 Jan 2020`, then repeat Task 3 with a new key.
- *Symptoms:* `crypto pki import` or `authenticate` fails with a "not yet valid" / validity error.
- *Evidence:* `show clock`; `show crypto pki certificates` validity dates in the future relative to the router clock.
- *Fix:* restore NTP before any PKI operation.

**Ticket 6 — "Someone reached RESTCONF without a certificate"**

- *Break it:* `no ip http access-class ipv4 API-GATEWAY-ONLY` and enable routing on GW (`sysctl -w net.ipv4.ip_forward=1`, add `ip route 10.0.99.0 255.255.255.0 10.0.100.10` on R1).
- *Symptoms:* `curl -k -u svc-api:... https://10.0.100.1/restconf/...` from AUTOMATION succeeds with only a password.
- *Evidence:* the call is missing from the gateway audit log; `show ip http server status` has no access class.
- *Fix:* restore the access class, disable forwarding on GW, remove the route. The gateway is a control only if it cannot be bypassed.

## 12. Final Solution

A private CA issues serverAuth certificates to R1 (key generated on the router) and the gateway, and clientAuth
certificates per job. nginx on GW requires a valid, non-revoked client certificate, allows svc-admin every method and
svc-report only GET, limits each identity to 5 requests/s (burst 10), verifies R1 as `r1.lab.example.com` and logs
identity, serial and result. R1 serves RESTCONF over HTTPS with the CA-issued certificate, AAA and an access class
that admits only the gateway. NTP keeps every certificate check meaningful. Files: [R1](configs/final/R1.cfg) ·
[api-gateway.conf](configs/final/GW/api-gateway.conf) · [lab_ca.sh](scripts/lab_ca.sh).

## 13. Lessons Learned

- mTLS turns "who is calling" into a cryptographic identity that can be authorised, rate-limited, audited and revoked per job.
- Revocation only works if the CRL (or OCSP) is fresh; an expired CRL fails closed for everyone.
- EKU and SAN are part of the identity: server and client certificates are not interchangeable.
- The gateway must verify the upstream too, and the backend must refuse direct access, otherwise it is decoration.
- Time synchronisation is a security dependency for every PKI decision.

> **ملاحظة:** شهادة العميل (mTLS) تعطي كل مهمة آلية هوية مستقلة يمكن تفويضها وتقييدها وإلغاؤها، بشرط أن تكون قائمة الإلغاء CRL حديثة والوقت متزامناً.

## 14. Cleanup and Reset

1. GW: `sudo rm /etc/nginx/conf.d/api-gateway.conf && sudo systemctl reload nginx`; `sudo rm -r /etc/nginx/pki ~/lab-ca`; restore `/etc/chrony/chrony.conf`; `sudo sysctl -w net.ipv4.ip_forward=0`; correct the date if you changed it.
2. AUTOMATION: delete the client keys and certificates, `unset RC_PASS`, remove the hosts entry.
3. R1: `no restconf`, `no ip http secure-server`, `no crypto pki trustpoint LAB-CA`, `crypto key zeroize rsa R1-API-KEY`, then `write erase` + `reload` without saving.
4. GNS3: delete or rebuild with `python3 tools/gns3_lab.py build ccnp-enterprise/encor/14-network-security/labs/encor-lab-14-08-mtls-api-gateway-troubleshooting --replace`. CML: Stop → Wipe → Delete.
