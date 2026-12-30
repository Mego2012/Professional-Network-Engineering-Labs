# Lab 02-02 — Device Hardening, Device AAA and Secure Management Protocols

| Item | Value |
|---|---|
| Lab ID | `scor-lab-02-02-device-hardening-aaa-secure-mgmt` |
| Track / Module | Security — CCNP Security SCOR — [02 Network Security](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Intermediate |
| Estimated time | 210 minutes |
| Platforms | GNS3, CML (fits CML-Free), EVE-NG |
| Requirements | Catalyst 8000V/CSR1000v; Ubuntu 24.04 AAA/NMS VM (tac_plus, FreeRADIUS, snmp, chrony, rsyslog-gnutls); Python 3.10+ |
| Exam mapping | Cisco 350-701 SCOR v2.0 — 2.4, 2.5, 2.6, 2.7 |
| Validation status | Static review of the router and server configs; IOS output is representative. `hardening_audit.py` (on both configs) and the RESTCONF client test suite against the mock were executed while writing the lab — section 10 quotes real output |

## 1. Objective

- Audit a configuration against CIS-style management-, control- and data-plane checks and close every Level-1 gap.
- Configure device AAA with **TACACS+** (authentication, exec and per-command authorisation, accounting) with a
  local break-glass fallback, and compare with **RADIUS** device administration.
- Configure SNMPv3 authPriv with a view and ACL, NTP with authentication, syslog over TLS, NETCONF and RESTCONF,
  restricted to the out-of-band management network.
- Use the RESTCONF API from Python, and choose management options for Secure Firewall (objective 2.4).

## 2. Scenario

The new edge router R1 was installed with Telnet, an SNMP read-write community and local passwords. Before it goes
live the security team requires a clean audit, centralised administrator accounting, and all management traffic on
the out-of-band network 10.0.99.0/24.

## 3. Required Devices

| Device | Image | Role | Licence |
|---|---|---|---|
| R1 | Catalyst 8000V 17.x / CSR1000v | Device being hardened (G1 Internet, G2 inside, G3 OOB management) | CML reference image or service contract |
| AAA1 | Ubuntu 24.04 | `tacacs+` (tac_plus) 10.0.99.20; secondary IPs .21 FreeRADIUS, .30 snmptrapd/NMS, .40 chrony, .50 rsyslog TLS | Free |
| ADMIN1 | Ubuntu 24.04 | SSH, Python RESTCONF client | Free |
| MGMT-SW | Unmanaged switch | OOB segment | Built in |

## 4. Topology

```mermaid
flowchart LR
    INET["Internet 203.0.113.1"] ---|"G1 203.0.113.2/30 (untrusted)"| R1["R1"]
    R1 ---|"G2 10.0.10.1/24 users"| U["Users"]
    R1 ---|"G3 10.0.99.10/24 OOB"| SW["MGMT-SW"]
    SW --- AAA["AAA1<br/>.20 TACACS+ · .21 RADIUS<br/>.30 SNMP NMS · .40 NTP · .50 syslog TLS"]
    SW --- ADM["ADMIN1 .100<br/>SSH, RESTCONF client"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| R1 | GigabitEthernet1 | 203.0.113.2/30 | Internet |
| R1 | GigabitEthernet2 | 10.0.10.1/24 | Users |
| R1 | GigabitEthernet3 | 10.0.99.10/24 | OOB management (source of AAA, SNMP, NTP, syslog) |
| AAA1 | eth0 | 10.0.99.20/24 + .21, .30, .40, .50 | Management services |
| ADMIN1 | eth0 | 10.0.99.100/24 | Administrator |

## 6. VLAN Table

Not applicable — the OOB network is a single unmanaged segment.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [configs/initial/R1.cfg](configs/initial/R1.cfg) / [configs/final/R1.cfg](configs/final/R1.cfg) | Insecure baseline / hardened router |
| [configs/aaa/tac_plus.conf](configs/aaa/tac_plus.conf) | TACACS+ groups netadmins (all commands) and helpdesk (show/ping only) |
| [configs/aaa/freeradius-clients.conf](configs/aaa/freeradius-clients.conf), [configs/aaa/freeradius-users](configs/aaa/freeradius-users) | RADIUS device administration with `shell:priv-lvl` |
| [scripts/hardening_audit.py](scripts/hardening_audit.py) | 27 CIS-style checks (own wording, not CIS text) |
| [scripts/restconf_client.py](scripts/restconf_client.py), [scripts/mock_restconf.py](scripts/mock_restconf.py), [tests/](tests/test_restconf_client.py) | RESTCONF client, local mock, pytest |

## 8. Implementation Steps

**Task 1 — Audit as found.** `python3 scripts/hardening_audit.py configs/initial/R1.cfg`. Group the failures by
plane. Which three would you fix first on an Internet-facing router and why?

**Task 2 — Build AAA1.**

```bash
sudo apt install -y tacacs+ freeradius snmp snmptrapd chrony rsyslog-gnutls
sudo adduser alice; sudo adduser bob        # TACACS+ users authenticate with PAM against these accounts
sudo cp configs/aaa/tac_plus.conf /etc/tacacs+/tac_plus.conf && sudo systemctl restart tacacs_plus
# merge freeradius-clients.conf and freeradius-users into /etc/freeradius/3.0/, then: sudo freeradius -X  (debug)
```

NTP: configure chrony as a server for 10.0.99.0/24 with symmetric key 1 (`keyfile /etc/chrony/chrony.keys`,
`1 MD5 <key>` — same key as the router). Syslog: rsyslog `imtcp` with `StreamDriver="gtls"` on TCP 6514 and a server
certificate from the lab 01-02 PKI.

**Task 3 — Harden R1 in safe order** (keep a console session open; never lock yourself out):

1. Local break-glass user with scrypt secret, `enable algorithm-type scrypt secret`.
2. `aaa new-model`, then the console method list `CONSOLE local`, then the TACACS+ server, group and VTY lists.
   Test `test aaa group TAC-GRP alice <password> new-code` **before** applying the lists to the VTY lines.
3. SSH only, `access-class MGMT-ONLY`, timeouts, `login block-for`.
4. SNMPv3, NTP authentication, TLS syslog, archive logging, NETCONF/RESTCONF.
5. Control plane (CoPP) and data plane (uRPF, no proxy ARP/redirects/CDP on G1).

**Task 4 — Prove AAA.** SSH as `alice` (netadmins) and `bob` (helpdesk): bob can run `show ip interface brief` but
`configure terminal` and `show running-config | include username` behave differently — explain each from the
`tac_plus.conf` rules. Read `/var/log/tac_plus.acct`. Then point VTY to `VTY-RADIUS` and log in as `carol`/`dave`:
privilege level comes from `Cisco-AVPair shell:priv-lvl`, but there is no per-command authorisation.

**Task 5 — Management protocols.** From AAA1:
`snmpwalk -v3 -l authPriv -u nmsuser -a SHA -A <auth> -x AES256 -X <priv> 10.0.99.10 sysName` (net-snmp names the
cipher AES256, matching IOS `priv aes 256`; some net-snmp builds need the Blumenthal variant name — check
`snmpwalk -h`); `chronyc clients`; watch TLS syslog arrive; `ssh -s -p 830 alice@10.0.99.10 netconf` and read the
NETCONF hello capabilities.

**Task 6 — RESTCONF from Python.** First against the mock, then (optionally) against R1:

```bash
pip install requests pytest
(cd tests && python3 -m pytest -v)
MOCK_RC_PORT=8444 python3 scripts/mock_restconf.py &
export RC_URL=http://127.0.0.1:8444 RC_USER=restconf; read -rs RC_PASS && export RC_PASS
python3 scripts/restconf_client.py show
python3 scripts/restconf_client.py describe GigabitEthernet2 "Inside users - VLAN 10"
# real router: RC_URL=https://10.0.99.10 and RC_CA_BUNDLE=<exported router certificate>
```

**Task 7 — Management options (objective 2.4).** Fill the table for a company with 2 data-centre FTD pairs, 40
branch FTDs and a cloud-first strategy, and justify your choice:

| Option | Scope | Where it runs | Fits when |
|---|---|---|---|
| Secure Firewall Device Manager (FDM) | Single device, on-box | On the FTD (in-band, data or management interface) | Small sites, one or two firewalls |
| Secure Firewall Management Center (FMC) | Multi-device, full features (correlation, IPS tuning, multi-domain) | On-premises appliance or virtual, or cloud-delivered FMC | Many FTDs, advanced IPS/analysis |
| Security Cloud Control (formerly CDO) | Multi-device, multi-product (FTD, ASA, Multicloud Defense…) | Cloud SaaS | Distributed estates, cloud-first, consistent policy |
| Out-of-band vs in-band | Dedicated management interface/network vs management over data interfaces | — | OOB isolates management from data-plane attacks and outages; in-band is simpler for remote branches |

**Task 8 — Re-audit.** `python3 scripts/hardening_audit.py configs/final/R1.cfg` (and on R1's real running config:
`show running-config` saved to a file).

## 9. Verification

| # | Success criterion (measurable) | Command |
|---|---|---|
| 1 | Audit: 27/27, 0 level-1 failures | `hardening_audit.py` |
| 2 | `alice` gets privilege 15 and can configure; `bob` is refused `configure terminal`; both appear in the accounting log with every command | SSH, `/var/log/tac_plus.acct` |
| 3 | With TAC1 unreachable, `breakglass` can still log in (local fallback); with TAC1 reachable but rejecting, local is **not** tried | `test aaa`, `debug tacacs` |
| 4 | `snmpwalk` v3 authPriv works from 10.0.99.0/24 and v2c gets no answer | snmpwalk |
| 5 | `show ntp associations` shows the server synchronised (`*`) and `show ntp associations detail` shows `authenticated` | IOS |
| 6 | Syslog over TCP 6514 with TLS reaches AAA1; Telnet to R1 refused; SSH from 10.0.10.0/24 refused | logs, ssh |
| 7 | RESTCONF test suite: 5 passed; the `describe` call changes `show interfaces description` on R1 | pytest, IOS |

## 10. Expected Output

Real output (Python 3.13):

```text
$ python3 scripts/hardening_audit.py configs/initial/R1.cfg | tail -6
FAIL  L1 CP-2  control    No IP source routing
FAIL  L1 DP-1  data       uRPF on the Internet interface
FAIL  L1 DP-2  data       No proxy ARP on interfaces (outside)
FAIL  L2 DP-3  data       No CDP on the untrusted interface
FAIL  L2 DP-4  data       No ICMP redirects on interfaces
score 1/27 - level-1 failures: 21
$ python3 scripts/hardening_audit.py configs/final/R1.cfg | tail -1
score 27/27 - level-1 failures: 0

$ (cd tests && python3 -m pytest -v)
test_restconf_client.py::test_hostname PASSED                            [ 20%]
test_restconf_client.py::test_interfaces_listed PASSED                   [ 40%]
test_restconf_client.py::test_patch_description PASSED                   [ 60%]
test_restconf_client.py::test_wrong_password PASSED                      [ 80%]
test_restconf_client.py::test_plain_json_accept_is_rejected PASSED       [100%]
============================== 5 passed in 0.61s ===============================
```

Representative IOS XE output:

```text
R1# test aaa group TAC-GRP alice <password> new-code
Sending password
User successfully authenticated
USER ATTRIBUTES
priv-lvl             0   15

R1# show tacacs
Tacacs+ Server -  public  :
               Server name: TAC1
            Server address: 10.0.99.20
               Server port: 49
              Socket opens:         12
             Socket closes:         12
              Total packets in:     36
             Total packets out:     36
              Packets with errors:  0

R1# show snmp user
User name: nmsuser
Engine ID: 800000090300525400ABCDEF
storage-type: nonvolatile        active access-list: MGMT-ONLY
Authentication Protocol: SHA
Privacy Protocol: AES256
Group-name: NMS-GRP

R1# show ntp associations
  address         ref clock       st   when   poll reach  delay  offset   disp
*~10.0.99.40      .GPS.            2     33     64   377  1.012   0.214  0.152
 * sys.peer, # selected, + candidate, - outlyer, x falseticker, ~ configured
```

## 11. Troubleshooting Scenarios

| # | Break it | Symptom | Diagnose | Root cause and fix |
|---|---|---|---|---|
| 1 | Change the key on TAC1 only | Logins fall back to… nothing: `% Authentication failed` for alice; `debug tacacs` shows invalid/garbled reply | `show tacacs` (packets with errors), `debug tacacs` | Key mismatch — the server answers, so the method list does **not** fall back to local. Fix the key |
| 2 | Remove `ip tacacs source-interface GigabitEthernet3` and let R1 source from G2 | Server log: connection from unknown host | AAA1 log, `show tacacs` | The server only knows 10.0.99.10 as a client; set the source interface |
| 3 | Remove `ntp trusted-key 1` | NTP never synchronises; association shows `insane`/unauthenticated | `show ntp associations detail` | With `ntp authenticate`, keys must be trusted explicitly |
| 4 | Apply `aaa authorization commands 15 VTY-AUTH` without `if-authenticated` and stop TAC1 | Even breakglass cannot run privileged commands | `debug aaa authorization` | Authorisation falls back to `local` only if listed — keep `local if-authenticated` as the last method |
| 5 | Call RESTCONF with `Accept: application/json` | HTTP 406 from the mock | pytest case 5 | Use `application/yang-data+json` (RFC 8040 media type) |

## 12. Final Solution

[`configs/final/R1.cfg`](configs/final/R1.cfg) with [`configs/aaa/`](configs/aaa/tac_plus.conf). FTD equivalents
(objective 2.5) are set in FMC *Devices → Platform Settings*: HTTPS/SSH access lists for management, external
authentication (RADIUS/LDAP) for FMC/FTD users, SNMPv3, syslog with secure transport, NTP from authenticated sources,
banner, and timeout settings; plus FMC *System* settings for user password policy and audit logging.

## 13. Lessons Learned

- TACACS+ separates authentication, authorisation and accounting and authorises each command — preferred for
  device administration; RADIUS combines authentication and authorisation and is preferred for network access.
- Fallback to `local` happens only when the server is **unreachable**, not when it rejects the user.
- A management plane is secure only when every protocol is authenticated and encrypted (SSH, SNMPv3 authPriv, NTP
  auth, syslog TLS, HTTPS/RESTCONF, NETCONF over SSH) **and** reachable only from the management network.
- Benchmarks give a checklist; automation (an audit script in CI, or CIS-CAT) keeps configurations compliant.

## 14. Cleanup and Reset

Reset R1 (GNS3/CML wipe or `write erase` + reload) or reload `configs/initial/R1.cfg`. On AAA1:
`sudo apt purge tacacs+ freeradius snmptrapd`; `sudo deluser --remove-home alice bob`. On ADMIN1 stop the mock
(`pkill -f mock_restconf.py`) and `unset RC_URL RC_USER RC_PASS`.
