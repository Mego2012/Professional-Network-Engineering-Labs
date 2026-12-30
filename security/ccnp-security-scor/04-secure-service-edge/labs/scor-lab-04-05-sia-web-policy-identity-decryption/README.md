# Lab 04-05 — Secure Internet Access Web Policy: Identity, Decryption and a Fault Hand-over

| Item | Value |
|---|---|
| Lab ID | `scor-lab-04-05-sia-web-policy-identity-decryption` |
| Track / Module | Security — CCNP Security SCOR — [04 Secure Service Edge](../../README.md) |
| Level | 2 Intermediate |
| Difficulty | Advanced |
| Estimated time | 210 minutes |
| Platforms | GNS3, CML, EVE-NG (6 nodes + 1 switch, fits CML Free) |
| Requirements | IOSv 15.9; Ubuntu 24.04 with squid-openssl, nginx, Python 3 + requests (free); optional Cisco Secure Access trial |
| Exam mapping | CCNP Security SCOR 350-701 v2.0 — 4.2, 4.4 |
| Validation status | Static review — Squid, nginx, PAC and IOS configs were not run; `sia_checks.py` was linted (ruff) but not run against a proxy; output is representative |

## 1. Objective

- Configure a web policy the way SSE Internet access rules work: **identity** (users/groups), **destinations**
  (categories, destination lists, applications), **action**, evaluated **top-down, first match wins**.
- Configure **selective TLS decryption** and explain which controls need it (URL path, file type, DLP) and which do not
  (domain/SNI category, destination list).
- Steer traffic with a **PAC file** and stop direct-to-Internet bypass (TCP 80/443 and QUIC UDP 443) at the gateway.
- Find and fix five planted faults in an inherited configuration using logs, not guesswork.

**Success criteria (measurable):** `sia_checks.py` prints `8/8 checks passed`; the Squid access log shows a username and
`bump` for www.example.com but `splice` for bank.example.com; `curl --http3` or any direct 443 attempt from CL1 to
192.0.2.80 fails and increments a deny counter on R1 `USERS-IN`; your fault table lists all five faults with evidence.

## 2. Scenario

A contractor built Corp's web gateway and left. The dashboard shows traffic, so management thinks it works. Audit found:
nobody is asked to log in, everyone uses AI chat sites, executables download freely over HTTPS, the logs do not say who
did what, and some laptops still reach the Internet directly. Policy that must hold:

| Who | Destination | Action |
|---|---|---|
| Everyone | destination list `block` (phishing, C2) | Block |
| Everyone | Gambling | Block |
| Everyone except IT | `.exe .msi .scr .ps1` downloads | Block |
| IT (ivan) | Generative AI | Allow |
| Everyone else | Generative AI | Block |
| Everyone | Finance sites | Allow, **do not decrypt** |
| Authenticated users | Everything else | Allow, decrypt, log user |

## 3. Required Devices

| Device | Role | Suggested image | Free option | Qty |
|---|---|---|---|---|
| R1 | Gateway, anti-bypass ACL | IOSv 15.9 | CML Free reference image | 1 |
| SWG | Squid 6 with SSL-Bump, basic auth | Ubuntu Server 24.04 + squid-openssl | Yes | 1 |
| INT-WEB | Intranet and PAC file | Ubuntu Server 24.04 + nginx | Yes | 1 |
| WEB-EXT | All "Internet" sites, HTTPS with a lab CA | Ubuntu Server 24.04 + nginx | Yes | 1 |
| CL1, CL2 | alice (finance), ivan (IT) | Ubuntu 24.04 containers | Yes | 2 |
| SW1 | LAN | Unmanaged switch | Yes | 1 |

## 4. Topology

```mermaid
flowchart LR
    CL1["CL1 alice 10.0.10.21"] --- SW1["SW1"]
    CL2["CL2 ivan 10.0.10.22"] --- SW1
    SW1 --- SWG["SWG 10.0.10.3:3128<br/>Squid SSL-Bump"]
    SW1 ---|"Gi0/1 10.0.10.1/24<br/>USERS-IN"| R1["R1"]
    R1 ---|"Gi0/2 10.0.100.1/24"| INT["INT-WEB 10.0.100.80<br/>proxy.pac"]
    R1 ---|"Gi0/0 192.0.2.1/24"| WEB["WEB-EXT 192.0.2.80<br/>www / gambling / chat.ai / bank / phish"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| R1 | Gi0/0 | 192.0.2.1/24 | "Internet" |
| R1 | Gi0/1 | 10.0.10.1/24 | USERS |
| R1 | Gi0/2 | 10.0.100.1/24 | SERVERS |
| SWG | eth0 | 10.0.10.3/24, gw 10.0.10.1 | proxy :3128 |
| CL1 / CL2 | eth0 | 10.0.10.21 / 10.0.10.22 | users |
| INT-WEB | eth0 | 10.0.100.80/24 | `intranet.corp.example.com`, PAC |
| WEB-EXT | eth0 | 192.0.2.80/24 | all external names (one IP, name-based virtual hosts) |

## 6. VLAN Table

| VLAN | Name | Subnet | Gateway | Ports |
|---|---|---|---|---|
| 10 | USERS | 10.0.10.0/24 | 10.0.10.1 | SW1 port1–4 (untagged) |
| 100 | SERVERS | 10.0.100.0/24 | 10.0.100.1 | R1 Gi0/2 direct |

## 7. Configuration Files

| File | Purpose |
|---|---|
| [configs/initial/squid.conf](configs/initial/squid.conf), [configs/initial/R1.cfg](configs/initial/R1.cfg) | Inherited state with the planted faults |
| [configs/final/etc-squid/squid.conf](configs/final/etc-squid/squid.conf) | Working policy |
| [configs/final/etc-squid/categories/](configs/final/etc-squid/categories/gambling.txt), [destination-lists/](configs/final/etc-squid/destination-lists/block.txt), [groups/](configs/final/etc-squid/groups/it.txt) | Category, destination-list and group files (copy to `/etc/squid/`) |
| [configs/final/proxy.pac](configs/final/proxy.pac) | Traffic steering |
| [configs/final/R1.cfg](configs/final/R1.cfg) | Anti-bypass including QUIC |
| [scripts/sia_checks.py](scripts/sia_checks.py) | Scored test matrix |

## 8. Implementation Steps

**Task 1 — Build the inherited state.** On WEB-EXT create a lab CA and one certificate with all five names as SANs;
serve each name from nginx (`location ~ \.exe$` returns a small file). On SWG: `apt install squid-openssl
apache2-utils`, create the SSL-Bump CA (`openssl req -x509 -newkey rsa:3072 -nodes -days 30 -keyout ca.key -out ca.crt`,
`cat ca.key ca.crt > /etc/squid/lab-swg-ca.pem`), trust WEB-EXT's CA, initialise `security_file_certgen -c -s
/var/spool/squid/ssl_db -M 8MB`, create users with `htpasswd -c /etc/squid/users.htpasswd alice` (prompts for the
password; add ivan, carol), copy the list files, and load `configs/initial/squid.conf`. Load the initial R1 config.
On CL1/CL2 trust the SWG CA and set the browser/system proxy to the PAC URL.

**Task 2 — Baseline and fault hunt.** Run `python3 sia_checks.py --ca <swg-ca>` from CL1 and record the failures. Use
`tail -f /var/log/squid/access.log`, `squid -k parse`, `show ip access-lists USERS-IN` and `curl -v` to find **five**
faults (four in Squid, one on R1). Write a table: symptom → evidence → root cause → fix. Do not open section 12 yet.

**Task 3 — Fix in order of risk.** Identity first (otherwise group rules can never match), then rule order, then
decryption scope, then logging, then bypass. After each fix: `squid -k parse && squid -k reconfigure` and re-run the
matrix.

**Task 4 — Prove decryption scope.** In the log, `%ssl::bump_mode` must read `bump` for www.example.com and `splice`
for bank.example.com. Explain why `deny cat_gambling` worked even when nothing was decrypted (CONNECT host / SNI is
visible), but the `.exe` rule did not (the path is inside TLS).

**Task 5 — Same policy in Secure Access (optional).** Labels can differ by release; check the user guide.

1. Identity: users and groups from the IdP or AD connector; on roaming endpoints the Secure Client Internet Security
   module supplies the user; on a network tunnel without identity, user-based rules cannot match (only network
   identity) — the cloud equivalent of fault 1.
2. **Secure > Access Policy**, Internet access rules in this order: Block destination list `block`; Block Gambling;
   Allow Generative AI for group IT; Block Generative AI for all; default rule Allow. File-type control (executables)
   lives in the **security profile** (with an exception profile assigned to the IT rule).
3. **Security profile for Internet access**: decryption enabled, **Do Not Decrypt** list with Finance and Health
   categories; file inspection; file-type control; optional SAML authentication; warn pages where policy allows
   "Warn" instead of "Block".
4. Steering: Secure Client (roaming), hosted PAC file, or IPsec network tunnel; DNS over HTTPS and QUIC handled by
   application controls and by blocking UDP 443 on-premises.
5. Verify in **Monitor > Activity Search** filtered by user `alice`: rule name and action per request.

## 9. Verification

| Command (where) | What it proves |
|---|---|
| `python3 sia_checks.py --ca lab-swg.crt` (CL1) | Whole policy: 8/8 |
| `tail /var/log/squid/access.log` (SWG) | user name, action (TCP_DENIED/403 vs TCP_TUNNEL/200), bump vs splice, SNI |
| `squidclient mgr:info` or `squid -k check` (SWG) | Proxy running with the parsed config |
| `curl -v https://www.example.com --noproxy '*'` (CL1) | Direct bypass fails |
| `show ip access-lists USERS-IN` (R1) | Deny counters for 80/443 TCP and UDP 443 |
| `curl -v -x http://10.0.10.3:3128 https://bank.example.com` (CL1) | Certificate issuer is WEB-EXT's CA (spliced), not the SWG CA |

## 10. Expected Output

Representative:

```text
CL1$ python3 sia_checks.py --ca /usr/local/share/ca-certificates/lab-swg.crt
PASS  alice  https://www.example.com/                      expected=allow got=allow
PASS  alice  https://gambling.example.org/                 expected=block got=block
PASS  alice  https://phish.example.org/login               expected=block got=block
PASS  alice  https://chat.ai.example.net/                  expected=block got=block
PASS  ivan   https://chat.ai.example.net/                  expected=allow got=allow
PASS  alice  https://www.example.com/tools/setup.exe       expected=block got=block
PASS  ivan   https://www.example.com/tools/setup.exe       expected=allow got=allow
PASS  alice  https://bank.example.com/                     expected=allow got=allow

8/8 checks passed

SWG$ tail -3 /var/log/squid/access.log
1767096245.112 10.0.10.21 alice TCP_DENIED/403 GET https://www.example.com/tools/setup.exe bump www.example.com
1767096247.540 10.0.10.21 alice TCP_TUNNEL/200 CONNECT bank.example.com:443 splice bank.example.com
1767096249.006 10.0.10.22 ivan TCP_MISS/200 GET https://chat.ai.example.net/ bump chat.ai.example.net
```

## 11. Troubleshooting Scenarios

The five planted faults (answer key in section 12): try them yourself first.

| # | Symptom you should observe | Diagnostic |
|---|---|---|
| 1 | No login prompt; log user column `-` | access.log `%un`; `http_access` order |
| 2 | Everyone reaches AI chat | first matching line for alice + chat.ai |
| 3 | `.exe` over HTTPS downloads for alice | `bump_mode` column says `splice` everywhere |
| 4 | Log lacks user and SNI | `access_log ... squid` default format |
| 5 | Some apps reach the Internet without the proxy | `curl --http3`/QUIC from CL1 succeeds; no UDP 443 deny on R1 |

**Extra fault (instructor) — "Intranet broke after PAC rollout".** Remove the `dnsDomainIs(host, ".corp.example.com")`
line. Symptom: intranet requests go to the SWG, which denies them (`!lan` is fine, but WEB-EXT has no such name) or
leaks internal names to the proxy logs. Fix: keep internal domains DIRECT (Secure Access: internal domains / PAC bypass).

## 12. Final Solution

| # | Root cause | Fix |
|---|---|---|
| 1 | `http_access allow lan` placed before `deny !authenticated`: first match allows everything unauthenticated | Remove it; end with `allow lan authenticated` |
| 2 | `allow cat_genai` above the group rule: AI allowed for all | `allow cat_genai grp_it` then `deny cat_genai` |
| 3 | `ssl_bump splice all` before `bump`: nothing decrypted, so path/file-type rules never see HTTPS URLs; the finance exception logic was inverted | `peek step1`, `splice nobump_sni`, `bump all` |
| 4 | Default log format: no user, no bump mode, no SNI — investigations impossible | custom `logformat swg` |
| 5 | R1 blocked TCP 443 but not UDP 443: QUIC/HTTP3 bypasses the proxy | `deny udp 10.0.10.0 0.0.0.255 any eq 443 log` |

Final files: [squid.conf](configs/final/etc-squid/squid.conf), [R1.cfg](configs/final/R1.cfg),
[proxy.pac](configs/final/proxy.pac).

## 13. Lessons Learned

- Rule order is policy: a broad allow above a specific block silently disables it — in Squid and in Secure Access.
- User/group rules need identity on the traffic; check the log's user column before debugging the rule.
- Decryption scope decides which controls work; document the do-not-decrypt categories and why.
- Steering is part of enforcement: PAC + DIRECT exceptions for internal names + blocking direct TCP/UDP 443.
- Prove a policy with a matrix of who/where/expected, not with "the dashboard shows traffic".

## 14. Cleanup and Reset

1. Restore `configs/initial/*` (or delete and re-import the GNS3/CML project) to repeat the lab.
2. On SWG delete `/etc/squid/lab-swg-ca.pem`, `/var/spool/squid/ssl_db`, `/etc/squid/users.htpasswd`.
3. On CL1/CL2 remove the SWG CA from the trust store (`update-ca-certificates --fresh`) and the proxy/PAC settings.
4. In a real tenant delete the lab Internet rules, the custom security profile and the lab destination list.
