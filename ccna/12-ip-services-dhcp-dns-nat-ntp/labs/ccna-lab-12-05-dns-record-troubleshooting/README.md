# Lab 12-05 — DNS Record Troubleshooting: Six Tickets Across AAAA, CNAME, MX, NS, Serials and PTR

| Item | Value |
|---|---|
| Lab ID | `ccna-lab-12-05-dns-record-troubleshooting` |
| Track / Module | CCNA — [12 IP Services: DHCP, DNS, NAT, NTP](../../README.md) |
| Level | 2 Intermediate — primary/secondary servers, a delegated subdomain and a faulty real-world change |
| Difficulty | Intermediate |
| Estimated time | 150 minutes |
| Platforms | GNS3, EVE-NG, CML |
| Requirements | Cisco IOSv 15.9 (CML reference image; CML-Free uses IOL-XE), 4 Ubuntu containers with BIND 9, dig, curl and Python (free); 6 nodes — CML-Free variant in section 3 |
| Exam mapping | CCNA 200-301 v1.1 — 4.3; CCNA 200-301 v2.0 — 4.4 |
| Validation status | Static review — not executed on an emulator; zone files parsed with dnspython, `dns_audit.py` checked with `ruff` and run against a simulated `dig` |

## 1. Objective

- Operate a primary/secondary DNS pair (zone transfer, NOTIFY, SOA serial) and a delegated child zone.
- Diagnose user-visible failures caused by DNS records: wrong **AAAA**, broken **CNAME** target, **MX** target without an
  address, **NS** delegation pointing to the wrong address, a **serial** that was not incremented, and a **PTR** that does
  not match the forward record.
- Collect evidence with `dig` (status, flags, sections, `+norecurse`, `@server`), with an IOS DNS client, and with a
  read-only audit script.
- Fix a zone safely: validate, increment the serial, reload, and prove both authoritative servers agree.

## 2. Scenario

Yesterday evening a colleague implemented change **CHG-1205** on NS1:

1. New web portal `portal.corp.example.com` on SRV1 (10.0.100.81, 2001:db8:0:100::81).
2. Alias `intranet` for `www`.
3. New primary mail exchanger `mx1` (10.0.100.26) with preference 10; the old `mail` host becomes the backup (20).
4. Delegation of `lab.corp.example.com` to NS2, which hosts that zone for the test team.
5. Reverse records for the new addresses.

This morning the helpdesk has six tickets. The delivered zone files are in [dns/chg-1205](dns/chg-1205/).

| Ticket | User report |
|---|---|
| T1 | "The portal loads after a long pause from my dual-stack laptop; colleagues on IPv4-only PCs say it is instant." |
| T2 | "`intranet` does not exist, but `www` works." |
| T3 | "External partners say our mail bounces or is delayed; the mail team sees nothing arrive on mx1." |
| T4 | "Nothing in `lab.corp.example.com` resolves — `app1.lab` worked when we tested directly against NS2." |
| T5 | "The branch office (resolver NS2) cannot find `portal` at all; head office can." |
| T6 | "The portal's access logs and our SIEM show `web-old.corp.example.com`, and a mail filter flags mx1 as having no reverse DNS." |

## 3. Required Devices

| Device | Role | Image | Qty |
|---|---|---|---|
| R1 | Router between LANs, IOS DNS client | Cisco IOSv 15.9 | 1 |
| SRVSW | Server LAN | Unmanaged switch | 1 |
| NS1 | Primary: corp.example.com, 100.0.10.in-addr.arpa; head-office resolver | Ubuntu with `bind9`, `bind9-dnsutils` | 1 |
| NS2 | Secondary for both zones, primary for lab.corp.example.com; branch resolver | Ubuntu with `bind9`, `bind9-dnsutils` | 1 |
| SRV1 | srv1/portal web, mail and mx1 listeners | Ubuntu with `python3`, `netcat-openbsd` | 1 |
| PC1 | Helpdesk client | Ubuntu with `bind9-dnsutils`, `curl`, Python 3.10+ | 1 |

**Requirements and licensing:** IOSv is a Cisco reference platform image (CML; GNS3/EVE-NG need a legally obtained
copy); CML-Free substitutes IOL-XE. All Linux software is free. **6 nodes** — one above CML-Free: run the PC1 steps on
NS1 instead (install `curl` there) and leave PC1 out.

## 4. Topology

```mermaid
flowchart LR
    PC1["PC1<br/>10.0.10.11<br/>resolver NS1"] -- "eth0 — Gi0/0<br/>10.0.10.0/24" --- R1["R1<br/>name-servers NS1, NS2"]
    R1 -- "Gi0/1 10.0.100.0/24<br/>2001:db8:0:100::/64" --- SW["SRVSW"]
    SW --- NS1["NS1 .53<br/>primary corp + reverse"]
    SW --- NS2["NS2 .54<br/>secondary corp + reverse<br/>primary lab.corp"]
    SW --- SRV1["SRV1<br/>.80 srv1 · .81 portal<br/>.25 mail · .26 mx1"]
    NS1 -. "NOTIFY / AXFR<br/>(serial decides)" .-> NS2
```

```mermaid
flowchart TB
    C["corp.example.com<br/>NS1 primary, NS2 secondary"] -- "lab NS ns2.corp.example.com<br/>ns2 A must be 10.0.100.54" --> L["lab.corp.example.com<br/>NS2 primary"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | IPv6 | DNS name |
|---|---|---|---|---|
| R1 | Gi0/0 / Gi0/1 | 10.0.10.1/24 / 10.0.100.1/24 | 2001:db8:0:10::1/64 / 2001:db8:0:100::1/64 | r1 |
| NS1 | eth0 | 10.0.100.53/24 | 2001:db8:0:100::53/64 | ns1 |
| NS2 | eth0 | 10.0.100.54/24 | 2001:db8:0:100::54/64 | ns2 |
| SRV1 | eth0 | 10.0.100.80, .81, .25, .26 /24 | 2001:db8:0:100::80, ::81 /64 | srv1, portal, mail, mx1 |
| PC1 | eth0 | 10.0.10.11/24 | 2001:db8:0:10::11/64 | — |

## 6. VLAN Table

Not applicable — two routed LANs, no VLANs.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [configs/final/R1.cfg](configs/final/R1.cfg) | R1 with two name servers |
| [dns/named.conf.options](dns/named.conf.options) | Options for NS1 and NS2 |
| [dns/ns1/named.conf.local](dns/ns1/named.conf.local) | NS1 zones: primary, transfer to NS2 only, explicit NOTIFY |
| [dns/ns2/named.conf.local](dns/ns2/named.conf.local) · [dns/ns2/db.lab.corp.example.com](dns/ns2/db.lab.corp.example.com) | NS2 zones and the child zone |
| [dns/baseline/](dns/baseline/) | Zone files before CHG-1205 |
| [dns/chg-1205/](dns/chg-1205/) | Zone files as delivered (faulty) |
| [dns/solution/](dns/solution/) | Corrected zone files (reference — try first) |
| [scripts/dns_audit.py](scripts/dns_audit.py) | Read-only audit: serial, consistency, names, MX, PTR, delegation |

Machine-readable topology: [lab.yaml](lab.yaml).

## 8. Implementation Steps

**Task 1 — Build the network and both servers.** Load [R1.cfg](configs/final/R1.cfg). Address the hosts as in
section 5 (`sudo ip addr add ...`, default routes via R1). On SRV1 start listeners:
`sudo python3 -m http.server 80 --bind :: &` and `sudo nc -lk 25 &`. On NS1 and NS2 install `bind9 bind9-dnsutils`,
copy `named.conf.options` and the server's own `named.conf.local` to `/etc/bind/`, and put the zone files in
`/etc/bind/zones/` (NS1: `baseline/db.corp.example.com`, `baseline/db.10.0.100`; NS2: `db.lab.corp.example.com`).
Run `sudo named-checkconf` and `sudo named-checkzone <zone> <file>` for every zone, then `sudo systemctl restart named`
on NS1 first, then NS2. PC1: `nameserver 10.0.100.53` in `/etc/resolv.conf`.

**Task 2 — Verify the baseline replication.**

```bash
dig @10.0.100.53 corp.example.com SOA +short       # serial 2026121501
dig @10.0.100.54 corp.example.com SOA +short       # same serial: NS2 transferred the zone
dig @10.0.100.54 srv1.corp.example.com +norecurse  # flags include aa: NS2 answers authoritatively
dig @10.0.100.53 corp.example.com AXFR             # from PC1: "Transfer failed." (only NS2 may transfer)
```

On NS2, `sudo journalctl -u named | grep -i transfer` shows the completed AXFR.

**Task 3 — Deploy CHG-1205 as delivered.** On NS1 copy both files from `dns/chg-1205/` over the zone files, run
`named-checkzone` for both (they load — syntax is fine, the faults are in the data) and `sudo rndc reload`. Watch NS1's
log: one zone logs a warning about the serial. Note it; do not fix anything yet.

**Task 4 — Reproduce every ticket from the user's point of view.**

```bash
curl -v --connect-timeout 5 http://portal.corp.example.com/ 2>&1 | grep -E "Trying|Connected"   # T1
curl -s -o /dev/null -w "%{http_code}\n" http://intranet.corp.example.com/                        # T2
nc -vz -w 3 mx1.corp.example.com 25                                                                # T3
dig app1.lab.corp.example.com +short ; dig @10.0.100.54 app1.lab.corp.example.com +short            # T4
dig @10.0.100.54 portal.corp.example.com                                                           # T5
dig -x 10.0.100.81 +short ; dig -x 10.0.100.26 +short                                              # T6
```

And from R1: `ping portal.corp.example.com`, `ping ipv6 portal.corp.example.com`, `traceroute 10.0.100.81`.

**Task 5 — Run the audit.** On PC1:

```bash
python3 scripts/dns_audit.py --zone corp.example.com --servers 10.0.100.53 10.0.100.54 \
    --names www intranet portal srv1 --children lab
```

Note which checks fail. Notice that the **serial** check passes while **consistent** fails — explain why.

**Task 6 — Prove each root cause with one record.** For every ticket, write in your ticket notes: the record (owner,
type, value), the `dig` command that shows it, and why it causes exactly the reported symptom. Use these tools:

| Ticket | Commands that isolate the record |
|---|---|
| T1 | `dig portal.corp.example.com AAAA +short`, `ping -6 -c2 <that address>`, compare with `ip -6 addr` on SRV1 |
| T2 | `dig intranet.corp.example.com` — read the CNAME target in the ANSWER section and the status |
| T3 | `dig corp.example.com MX +short`, then `dig <each target> A +short`; `dig corp.example.com AXFR @10.0.100.53` from NS2 to see what really exists |
| T4 | `dig @10.0.100.53 lab.corp.example.com NS +norecurse` (referral: AUTHORITY + ADDITIONAL sections), `dig @10.0.100.54 lab.corp.example.com SOA +norecurse` |
| T5 | `dig @10.0.100.53 corp.example.com SOA +short` vs `@10.0.100.54`; `sudo journalctl -u named | grep serial` on NS1 |
| T6 | `dig -x 10.0.100.81 +short` → name → `dig <name> A +short`; `dig -x 10.0.100.26` status |

**Task 7 — Fix the zone correctly.** Edit your own copy of the CHG-1205 files (do not open `dns/solution` yet): correct
each record, **set the serial higher than any serial NS2 has ever loaded**, run `named-checkzone`, `sudo rndc reload`,
and confirm NS1 logs `sending notifies` and NS2 logs a transfer of the new serial. Then compare your files with
[dns/solution](dns/solution/).

**Task 8 — Verify and close the tickets.** Re-run Task 4 and the audit script: every check must PASS. On R1 clear the
host cache (`clear host *`) before re-testing, and on any resolver that cached a negative answer either wait for the
negative-caching TTL (300 s, the last SOA field) or run `sudo rndc flush`. Close each ticket with the evidence line.

## 9. Verification

| Command | What it proves |
|---|---|
| `dig @10.0.100.53 corp.example.com SOA +short` and `@10.0.100.54` | Same serial (2026121503 with the reference solution) |
| `dig @10.0.100.54 portal.corp.example.com +norecurse +short` | NS2 has the new data (T5) |
| `dig portal.corp.example.com AAAA +short` + `curl -6 -sI http://portal.corp.example.com/` | AAAA 2001:db8:0:100::81 answers (T1) |
| `dig intranet.corp.example.com +short` | intranet → www → srv1 → 10.0.100.80 (T2) |
| `dig corp.example.com MX +short` then `dig mx1.corp.example.com +short` | MX 10 mx1 → 10.0.100.26; `nc -vz mx1.corp.example.com 25` succeeds (T3) |
| `dig app1.lab.corp.example.com +short` (via NS1) | 10.0.100.80 through the delegation (T4) |
| `dig -x 10.0.100.81 +short`, `dig -x 10.0.100.26 +short` | portal / mx1, each resolving forward to the same address (T6) |
| `python3 scripts/dns_audit.py ...` | `0 check(s) failed` |
| R1 `ping portal.corp.example.com`, `traceroute 10.0.100.81` | IOS client resolves the name and prints the PTR name |

## 10. Expected Output

Representative output with the delivered (faulty) zone:

```text
pc1:~$ python3 scripts/dns_audit.py --zone corp.example.com --servers 10.0.100.53 10.0.100.54 --names www intranet portal srv1 --children lab
PASS  serial     10.0.100.53=2026121501, 10.0.100.54=2026121501
PASS  consistent www.corp.example.com: 10.0.100.53=['10.0.100.80', 'srv1.corp.example.com.']; 10.0.100.54=['10.0.100.80', 'srv1.corp.example.com.']
FAIL  consistent intranet.corp.example.com: 10.0.100.53=['www.corp.example.com.corp.example.com.']; 10.0.100.54=none
FAIL  consistent portal.corp.example.com: 10.0.100.53=['10.0.100.81']; 10.0.100.54=none
PASS  consistent srv1.corp.example.com: 10.0.100.53=['10.0.100.80']; 10.0.100.54=['10.0.100.80']
PASS  names      www.corp.example.com -> srv1.corp.example.com. 10.0.100.80 answers ping
FAIL  names      intranet.corp.example.com -> www.corp.example.com.corp.example.com.: no A/AAAA (status NXDOMAIN)
PASS  names      portal.corp.example.com 10.0.100.81 answers ping
FAIL  names      portal.corp.example.com 2001:db8:0:100::18 does not answer ping
FAIL  mx         10 mx1.corp.example.com.: mx1.corp.example.com has no address
PASS  mx         20 mail.corp.example.com.: mail.corp.example.com 10.0.100.25
FAIL  ptr        10.0.100.81 -> web-old.corp.example.com. -> no A
FAIL  delegation lab.corp.example.com NS ns2.corp.example.com 10.0.100.45: status TIMEOUT, flags []
```

```text
pc1:~$ dig @10.0.100.53 lab.corp.example.com NS +norecurse
;; ->>HEADER<<- opcode: QUERY, status: NOERROR, id: 5121
;; flags: qr; QUERY: 1, ANSWER: 0, AUTHORITY: 1, ADDITIONAL: 2
;; AUTHORITY SECTION:
lab.corp.example.com.   300     IN      NS      ns2.corp.example.com.
;; ADDITIONAL SECTION:
ns2.corp.example.com.   300     IN      A       10.0.100.45
```

```text
pc1:~$ curl -v --connect-timeout 5 http://portal.corp.example.com/ 2>&1 | grep -E "Trying|Connected"
*   Trying [2001:db8:0:100::18]:80...
*   Trying 10.0.100.81:80...
* Connected to portal.corp.example.com (10.0.100.81) port 80
```

NS1 log after Task 3: `zone corp.example.com/IN: zone serial (2026121501) unchanged. zone may fail to transfer to secondaries.`

## 11. Troubleshooting Scenarios

The six faults behind the tickets (the "answers" — check your own notes first):

| Ticket | Faulty record | Why the user sees exactly this | Fix |
|---|---|---|---|
| T1 | `portal AAAA 2001:db8:0:100::18` (typo for ::81) | Dual-stack clients try IPv6 first (RFC 6724/8305); the address does not exist, so they wait before falling back to IPv4 | `portal AAAA 2001:db8:0:100::81` |
| T2 | `intranet CNAME www.corp.example.com` (no trailing dot) | The origin is appended: target `www.corp.example.com.corp.example.com.` → NXDOMAIN | Add the trailing dot |
| T3 | `MX 10 mx1...` but the host record was typed `mxl` | Senders find no address for the preferred MX and retry or fall back to `mail` (20), which the team no longer watches | Rename `mxl` to `mx1` |
| T4 | `ns2 A 10.0.100.45` (typo for .54) | The delegation is followed to the address of `ns2`; nothing answers there → SERVFAIL. NS2 itself is fine, so direct tests work | `ns2 A 10.0.100.54` |
| T5 | SOA serial not incremented (2026121501 both before and after) | NS2 compares serials, sees no change, keeps the old zone; resolvers using NS2 get authoritative NXDOMAIN for every new name | Increment the serial above 2026121501 (reverse zone was already incremented, which is why its faults appear on both servers) |
| T6 | `81 PTR web-old.corp.example.com.`; no PTR for .26 | Logs show the stale name; forward-confirmed reverse DNS fails (web-old has no A), and the mail filter finds no PTR for mx1 | `81 PTR portal...`, add `26 PTR mx1...` |

Additional faults to practise (make them on top of the solution, then fix):

- **Lame secondary:** change `primaries { 10.0.100.53; }` on NS2 to `10.0.100.35` and restart NS2 with an empty cache
  directory. NS2 answers SERVFAIL for corp.example.com once the zone file is missing; `journalctl` shows refresh
  failures. After `expire` (86400 s) a secondary that cannot refresh stops answering even with a cached file.
- **Transfer refused:** remove `allow-transfer { 10.0.100.54; };` on NS1. NOTIFY still arrives but NS2 logs
  `Transfer status: REFUSED` — serials diverge on the next change.
- **MX to an alias:** make `mx1` a CNAME to `srv1`. `named-checkzone` warns that the MX refers to a CNAME; RFC 2181 §10.3
  forbids it and some mail servers refuse to deliver. The audit script flags it as `is a CNAME`.

## 12. Final Solution

The corrected zones are in [dns/solution](dns/solution/): serial 2026121503 in both zones, portal AAAA ::81,
`intranet` CNAME with a trailing dot, host `mx1` (10.0.100.26) for MX 10, `ns2` A 10.0.100.54 so the `lab` delegation
works, and PTRs 81 → portal and 26 → mx1. R1 uses both name servers ([R1.cfg](configs/final/R1.cfg)).

## 13. Lessons Learned

- A zone that loads is not a correct zone: `named-checkzone` catches syntax, not wrong addresses or names.
- Follow every pointer to the end: CNAME → target, MX → host → address, NS → server name → address → authoritative answer.
- Same serial on both servers does not mean same data — it can mean the serial was never incremented.
- Dual-stack symptoms ("slow for some users") often mean a wrong AAAA; test `-4` and `-6` separately.
- Reverse DNS is used by logs, mail filters and SSH; keep PTR and A records changed in the same change.
- Close tickets with evidence: the record, the command and its output before and after.

### References

- RFC 1034 / 1035 — Domain Names: <https://www.rfc-editor.org/rfc/rfc1034>
- RFC 1996 — DNS NOTIFY: <https://www.rfc-editor.org/rfc/rfc1996>
- RFC 2181 — Clarifications to the DNS Specification (§10.3 MX and NS must not be aliases): <https://www.rfc-editor.org/rfc/rfc2181>
- RFC 2308 — Negative Caching of DNS Queries: <https://www.rfc-editor.org/rfc/rfc2308>
- RFC 8305 — Happy Eyeballs Version 2: <https://www.rfc-editor.org/rfc/rfc8305>
- BIND 9 Administrator Reference Manual: <https://bind9.readthedocs.io/>

## 14. Cleanup and Reset

1. **Repeat the lab:** on NS1 copy `dns/baseline/*` back, but give them a serial **higher** than the last one NS2 has
   (for example 2026121601), `rndc reload`; or reset NS2 with `sudo rm /var/cache/bind/db.*` and restart it.
2. **Remove BIND:** `sudo systemctl stop named`, delete `/etc/bind/zones/` and the copied `named.conf.*` files (restore
   the package defaults), or delete the containers.
3. **SRV1 / PC1:** stop background jobs (`sudo pkill -f http.server; sudo pkill nc`), restore `/etc/resolv.conf`,
   `sudo ip addr flush dev eth0`.
4. **R1:** `write erase` and `reload`.
5. **Emulator project:** delete the GNS3/EVE-NG project or wipe and delete the CML lab.
