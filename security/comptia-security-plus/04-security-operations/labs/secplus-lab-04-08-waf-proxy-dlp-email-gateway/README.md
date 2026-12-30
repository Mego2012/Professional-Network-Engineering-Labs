# Lab 04-08 — WAF, Forward Proxy, DLP and Email Gateway

| Item | Value |
|---|---|
| Lab ID | `secplus-lab-04-08-waf-proxy-dlp-email-gateway` |
| Track / Module | Security — CompTIA Security+ — [04 Security Operations](../../README.md) |
| Level | 2 Intermediate |
| Difficulty | Intermediate |
| Estimated time | 240 minutes |
| Platforms | VirtualBox, Hyper-V, VMware Workstation |
| Requirements | Ubuntu 24.04 VMs with nginx + ModSecurity v3 + OWASP CRS 4, Squid (ssl-bump) + c-icap + squidclamav + ClamAV, Postfix + policyd-spf + OpenDKIM + OpenDMARC (all free); Windows 11 Enterprise evaluation; the lab 04-03 demo shop |
| Exam mapping | CompTIA Security+ SY0-801 — 4.1.h, 4.1.j, 4.1.k, 4.1.o, 4.1.p |
| Validation status | Static review of the WAF, proxy and mail procedure. `waf_test.py` was executed against the **unprotected** lab 04-03 vulnerable shop while writing the lab; that "before" output is real. WAF, Squid, Postfix and AppLocker output is representative |

> **Legal and ethics note.** The attack corpus is sent only to your own lab front end. TLS inspection of employees'
> traffic needs a written policy, user notice and legal review; this lab excludes banking, health and HR sites.

## 1. Objective

- Protect a vulnerable application with a **WAF** (ModSecurity + OWASP CRS), a **positive security model**, a
  **virtual patch** and **layer-7 rate limiting**, and tune one false positive narrowly (4.1.j, 4.1.o).
- Build a **centralized proxy** with TLS inspection, privacy exclusions, **application blocking** by server name and
  ICAP antivirus/**DLP** (4.1.k, 4.1.h).
- Turn Postfix into a mail gateway that enforces **SPF, DKIM and DMARC** and **holds** outbound mail with card numbers
  (4.1.p, 4.1.k).
- Move **application control** on clients from audit to enforce using the evidence collected in lab 04-01 (4.1.h).
- Find and fix five injected faults.

## 2. Scenario

The shop's code fix (lab 04-03) will take two sprints to deploy everywhere, but attackers are already probing the
product page. Meanwhile staff use unapproved remote-desktop SaaS, and finance sent an order export by mail last week.
You must put compensating controls at the edges: web, web proxy and mail — without breaking legitimate use.

## 3. Required Devices

| Device | Role | Image | vCPU / RAM | Free option |
|---|---|---|---|---|
| WAF01 | nginx reverse proxy + ModSecurity/CRS | Ubuntu Server 24.04 | 2 / 2 GB | Yes |
| SRV-APP01 | Vulnerable demo shop (lab 04-03) | Ubuntu Server 24.04 | 1 / 1 GB | Yes |
| PROXY01 | Squid + c-icap + ClamAV | Ubuntu Server 24.04 | 2 / 4 GB | Yes |
| MAIL01 | Postfix gateway | Ubuntu Server 24.04 | 1 / 2 GB | Yes |
| CL01 | Client behind the proxy, AppLocker | Windows 11 Enterprise evaluation | 2 / 4 GB | Evaluation |
| EXT01 | External tester and test sender | Ubuntu Desktop 24.04 | 1 / 2 GB | Yes |
| FW01 | Zone firewall | Ubuntu Server 24.04 (nftables) | 1 / 1 GB | Yes |

## 4. Topology

```mermaid
flowchart LR
    EXT01["EXT01 198.51.100.66<br/>waf_test.py · swaks"] --- FW01["FW01<br/>DNAT 443 → WAF01<br/>DNAT 25 → MAIL01"]
    FW01 --- DMZ(("DMZ 10.0.150.0/24"))
    DMZ --- WAF01["WAF01 10.0.150.30<br/>nginx + ModSecurity CRS"]
    DMZ --- MAIL01["MAIL01 10.0.150.25<br/>Postfix · SPF · DKIM · DMARC · DLP"]
    WAF01 -->|"HTTP 8081"| APP["SRV-APP01 10.0.110.40<br/>vulnerable shop"]
    CL01["CL01 10.0.10.50<br/>AppLocker enforce"] -->|"proxy 3128"| PX["PROXY01 10.0.160.30<br/>Squid ssl-bump · ICAP"]
    PX --- ICAP["c-icap 10.0.160.31<br/>squidclamav · DLP"]
    PX --> FW01
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway |
|---|---|---|---|
| FW01 | wan / ens4.10 / .110 / .150 / .160 | 203.0.113.1 + 198.51.100.1 / 10.0.10.1 / 10.0.110.1 / 10.0.150.1 / 10.0.160.1 | — |
| WAF01 | ens3 | 10.0.150.30/24 | 10.0.150.1 |
| MAIL01 | ens3 | 10.0.150.25/24 | 10.0.150.1 |
| SRV-APP01 | ens3 | 10.0.110.40/24 | 10.0.110.1 |
| PROXY01 | ens3 (+ ICAP service 10.0.160.31 as a second address) | 10.0.160.30/24 | 10.0.160.1 |
| CL01 | Ethernet0 | 10.0.10.50/24 | 10.0.10.1 |
| EXT01 | ens3 | 198.51.100.66/24 | 198.51.100.1 |

## 6. VLAN Table

| VLAN | Name | Subnet | Hosts |
|---|---|---|---|
| 10 | USERS | 10.0.10.0/24 | CL01 |
| 110 | SERVERS | 10.0.110.0/24 | SRV-APP01 (reachable on 8081 only from WAF01) |
| 150 | DMZ | 10.0.150.0/24 | WAF01, MAIL01 |
| 160 | SECOPS | 10.0.160.0/24 | PROXY01 / ICAP |

## 7. Configuration Files

| File | Where | Purpose |
|---|---|---|
| [configs/final/nginx-waf.conf](configs/final/nginx-waf.conf) | WAF01 | TLS, allow-listed methods/paths, `limit_req`, cookie flags, ModSecurity |
| [configs/initial/modsec-main.conf](configs/initial/modsec-main.conf), [configs/final/modsec-main.conf](configs/final/modsec-main.conf) | WAF01 | CRS in detection-only → blocking at paranoia level 2, virtual patch, narrow exclusion |
| [scripts/waf_test.py](scripts/waf_test.py), [data/payloads.txt](data/payloads.txt) | EXT01 | Attack/benign corpus tester |
| [configs/final/squid-ssl-bump.conf](configs/final/squid-ssl-bump.conf) | PROXY01 | Peek/splice/bump with privacy exclusions, app blocking, ICAP AV + DLP |
| [configs/final/postfix-main.cf.excerpt](configs/final/postfix-main.cf.excerpt), [configs/final/body_checks](configs/final/body_checks), [configs/final/opendmarc.conf](configs/final/opendmarc.conf) | MAIL01 | SPF policy service, DKIM/DMARC milters, outbound DLP holds |

## 8. Implementation Steps

**Task 1 — Baseline without a WAF (4.1.o)**

1. On SRV-APP01 run the lab 04-03 `shop_vulnerable.py` with its last line changed to
   `HTTPServer(("10.0.110.40", 8081), Shop)`, and on FW01 allow 10.0.150.30 → 10.0.110.40:8081 only.
2. Temporarily publish the app directly and run from EXT01: `python3 waf_test.py http://203.0.113.1:8081`
   (or locally against port 8080 as shown in section 10). Record which attacks succeed.

**Task 2 — WAF in detection mode, then blocking (4.1.j)**

1. On WAF01 install nginx, libmodsecurity3 with the nginx connector and CRS 4; install `nginx-waf.conf` and
   `configs/initial/modsec-main.conf` (`SecRuleEngine DetectionOnly`). Publish only WAF01 on FW01 (DNAT 443).
2. Run `waf_test.py https://203.0.113.1 --insecure`: everything still passes, but `/var/log/modsec_audit.log` shows
   which CRS rules **would** block (SQLi 942xxx, XSS 941xxx, RCE 932xxx, traversal 930xxx).
3. Review false positives: the legitimate cart comment ("select … union jack") triggers SQLi rules.
4. Switch to `configs/final/modsec-main.conf` and `SecRuleEngine On`; `sudo nginx -t && sudo systemctl reload nginx`;
   run the tester again.

**Task 3 — Positive model, virtual patch, rate limit (4.1.j, 4.1.h)**

1. Explain the allow-list parts of `nginx-waf.conf`: only `GET|POST`, only known paths, `/debug` returns 404 at the
   edge whatever the backend does.
2. Explain rule `1004801` (digits-only `id`, the same allow list as the code fix) and the narrow exclusion `1004802`
   (one argument on one path, one tag — not a global rule removal).
3. Test the login rate limit: `for i in $(seq 1 12); do curl -sk -o /dev/null -w "%{http_code}\n" https://203.0.113.1/login; done`
   → `429` after the burst. Compare with the layer-4 limit of lab 04-02.

**Task 4 — Proxy with TLS inspection, app control and ICAP (4.1.k, 4.1.h)**

1. On PROXY01 create a lab proxy CA (`openssl req -x509 -newkey rsa:3072 -nodes -keyout lab-proxy-ca.key -out lab-proxy-ca.crt -days 365 -subj "/CN=Corp Lab Proxy CA"`,
   concatenate key and cert into `lab-proxy-ca.pem`, `chmod 600`), initialise the cert DB
   (`/usr/lib/squid/security_file_certgen -c -s /var/lib/squid/ssl_db -M 16MB`) and install `squid-ssl-bump.conf`.
2. Deploy `lab-proxy-ca.crt` to CL01's Trusted Root store by GPO; set the proxy by GPO or PAC file.
3. Install c-icap with squidclamav (ClamAV) and a DLP module or a simple ICAP request-modification script.
4. From CL01: download the EICAR test file over HTTPS from your lab web server → blocked by ICAP antivirus; open a
   `bank.example.net` lab site → certificate issued by the real site (spliced, not inspected); open the blocked
   remote-desktop SaaS name → connection terminated; upload `order-export.csv` from lab 04-03 → DLP block page.

**Task 5 — Mail gateway (4.1.p, 4.1.k)**

1. On MAIL01 install Postfix, `postfix-policyd-spf-python`, OpenDKIM and OpenDMARC; merge the excerpts.
2. From EXT01 send three test mails with `swaks`:
   `swaks --to jdoe@corp.example.com --from ceo@example.com --server 203.0.113.1` (spoofed: SPF fail, DMARC reject),
   a mail from the lab domain's real server with a DKIM signature (passes), and an outbound mail from CL01 with a
   test card number in the body.
3. Check `/var/log/mail.log` for `policyd-spf`, `opendkim`, `opendmarc` results; `postqueue -p` and `postcat -q <id>`
   for the held DLP mail; release a false positive with `postsuper -H <id>`.

**Task 6 — Application control from audit to enforce (4.1.h)**

1. Export the AppLocker 8003 events collected since lab 04-01 (`Get-WinEvent -LogName "Microsoft-Windows-AppLocker/EXE and DLL" | Where-Object Id -eq 8003`).
2. Add publisher rules for legitimate software that appeared, then set the GPO's rule collections to **Enforce rules**.
3. Test: the approved app runs; an unapproved portable tool in `C:\Users\Public` is blocked (event 8004).

## 9. Verification

| # | Success criterion | Evidence |
|---|---|---|
| 1 | Before the WAF: SQLi returns user data and `/debug` executes code | `waf_test.py` baseline |
| 2 | After the WAF: all six attacks get `403`/`404`/`405`; baseline item and cart comment get `200` | `waf_test.py`, audit log |
| 3 | Login burst returns `429` after 5 + burst requests | curl loop |
| 4 | EICAR over HTTPS blocked, banking site spliced, unapproved app terminated, card upload blocked | Browser, `access.log` (`TCP_DENIED`, `NONE_NONE/200 ... splice`) |
| 5 | Spoofed mail rejected (DMARC), signed mail delivered, card-number mail held | `mail.log`, `postqueue -p` |
| 6 | AppLocker enforce: event 8004 for the unapproved tool, approved app runs | Event Viewer |

## 10. Expected Output

Real output — the tester against the **unprotected** vulnerable shop (lab 04-03, local port 8080):

```text
$ python3 scripts/waf_test.py http://127.0.0.1:8080
baseline item        GET  200  Lab cable 4.5
sqli union           GET  200  admin $argon2id$v=19$synthetic-lab-hash
sqli boolean         GET  200  Lab cable 4.5
xss reflected        GET  500  DB error: near "<": syntax error
path traversal       GET  404  not found
debug endpoint       GET  200  15529
method not allowed   PUT  501  <!DOCTYPE HTML>
legit cart comment   POST 501  <!DOCTYPE HTML>
```

(The `debug endpoint` line returned the server's process ID — remote code execution. The demo app has no PUT/POST
handlers, hence 501.)

Representative output behind the WAF in blocking mode:

```text
$ python3 scripts/waf_test.py https://203.0.113.1 --insecure
baseline item        GET  200  Lab cable 4.5
sqli union           GET  403  <html>
sqli boolean         GET  403  <html>
xss reflected        GET  403  <html>
path traversal       GET  403  <html>
debug endpoint       GET  404  <html>
method not allowed   PUT  405  <html>
legit cart comment   POST 200  ...

$ sudo grep -o 'id "[0-9]*"' /var/log/modsec_audit.log | sort | uniq -c | sort -rn | head -4
      3 id "949110"
      2 id "942100"
      1 id "941100"
      1 id "1004801"

/var/log/mail.log:
policyd-spf[2210]: : prepend Received-SPF: Fail (mailfrom) identity=mailfrom; client-ip=198.51.100.66; envelope-from=<ceo@example.com> ...
opendmarc[1880]: 4Q1x2Y: example.com fail
postfix/cleanup[2301]: 7AB12C: hold: body 4111 1111 1111 1111 ...: possible card number (DLP)
```

## 11. Troubleshooting Scenarios

| # | Fault to inject | Symptom |
|---|---|---|
| T1 | Leave `SecRuleEngine DetectionOnly` in `modsecurity.conf` | Audit log full of matches, attacks still return 200 |
| T2 | Replace the narrow exclusion with `SecRuleRemoveByTag attack-sqli` | Cart works, but SQL injection on `/item` passes again (except the virtual patch) |
| T3 | CL01 lacks the lab proxy CA | Every HTTPS site shows a certificate error; users click through or call the help desk |
| T4 | ICAP service with `bypass=on` and c-icap stopped | Downloads and uploads pass unscanned; no error anywhere |
| T5 | `milter_default_action = accept` and OpenDMARC stopped | Spoofed mail delivered while the milter is down |

<details><summary>Answer key</summary>

| # | Diagnosis | Root cause | Fix / lesson |
|---|---|---|---|
| T1 | `grep SecRuleEngine /etc/nginx/modsec/modsecurity.conf` | WAF never left detection mode | Detect → tune → block, with a planned date for blocking |
| T2 | `waf_test.py` shows `sqli union 200` | Global rule removal to fix one false positive | Exclude one target on one path; re-run the full test corpus after every tuning change |
| T3 | Certificate issuer in the browser is "Corp Lab Proxy CA" | Root not distributed | Deploy the proxy CA by GPO/MDM before enabling bump; train users never to click through |
| T4 | `systemctl status c-icap`, Squid `cache.log` | Fail-open adaptation | `bypass=off` for security services, plus monitoring of the ICAP service |
| T5 | `mail.log` shows no opendmarc lines | Milter failure handled as accept | `tempfail` so senders retry; alert when a milter stops |

</details>

## 12. Final Solution

WAF01 publishes only `GET`/`POST` on known paths, enforces TLS 1.2+, secure cookie flags and per-source request
limits, and blocks attacks with CRS at paranoia level 2 plus a digits-only virtual patch; one false positive is excluded
for one field. PROXY01 inspects TLS except for banking, health and HR, terminates unapproved apps, scans downloads with
ClamAV and blocks sensitive uploads through ICAP DLP, all failing closed. MAIL01 rejects DMARC failures, records SPF and
DKIM results, and holds outbound card numbers or classified content for review. CL01 enforces AppLocker publisher rules.
Files: [configs/final](configs/final), [scripts](scripts), [data](data).

## 13. Lessons Learned

- A WAF is a compensating control and virtual patch; the code fix still has to ship.
- Allow lists (methods, paths, parameter formats) are stronger than block lists of attack strings.
- Tune false positives as narrowly as possible and re-test attacks after every change.
- TLS inspection is needed for network DLP and AV on HTTPS, but it has privacy and legal limits and must fail closed.
- Mail authentication protects your domain from exact spoofing; DLP on mail catches your own mistakes.

## 14. Cleanup and Reset

1. WAF01: remove `shop-waf.conf` and the ModSecurity files; `sudo systemctl reload nginx`; remove the DNAT on FW01.
2. PROXY01: remove `lab0408.conf`, delete `/var/lib/squid/ssl_db` and the lab proxy CA key; remove the CA from CL01's
   trust store and the proxy GPO.
3. MAIL01: delete held mail (`postsuper -d ALL hold`), restore `main.cf` and remove the milter packages if not reused.
4. CL01: set the AppLocker GPO back to audit or remove it.
5. SRV-APP01: stop the vulnerable shop. Or revert all VMs to their clean checkpoints.
