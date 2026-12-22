# Lab 12-04 — DNS Records A, AAAA, CNAME, MX, NS and PTR: Build, Query and Diagnose

| Item | Value |
|---|---|
| Lab ID | `ccna-lab-12-04-dns-records-bind-ios-client` |
| Track / Module | CCNA — [12 IP Services: DHCP, DNS, NAT, NTP](../../README.md) |
| Level | 1 Fundamentals — every record type built, queried and broken once |
| Difficulty | Beginner |
| Estimated time | 100 minutes |
| Platforms | GNS3, EVE-NG, CML (5 nodes, fits CML-Free) |
| Requirements | Cisco IOSv 15.9 (CML reference image; CML-Free uses IOL-XE), 3 Ubuntu containers with BIND 9, dig, curl and netcat (free) — details in section 3 |
| Exam mapping | CCNA 200-301 v1.1 — 4.3; CCNA 200-301 v2.0 — 4.4 |
| Validation status | Static review — not executed on an emulator; zone files parsed with dnspython |

## 1. Objective

- Write a forward zone with SOA, NS, A, AAAA, CNAME and MX records and IPv4 and IPv6 reverse zones with PTR records.
- Query each record type with `dig` and read the header (status, `aa` flag), answer, authority and additional sections.
- Use an IOS router as a DNS client (`ip name-server`, `ip domain name`, `show hosts`) and see which record types it uses.
- Tell **NXDOMAIN**, **NODATA** (NOERROR with no answer) and **SERVFAIL** apart, and map each to a record problem.
- Diagnose four typical record faults: a missing AAAA, a CNAME with a missing trailing dot, an MX target without an
  address, and a missing PTR.

## 2. Scenario

The office is moving its web server and mail relay to a new server LAN and gets its own internal DNS zone,
`corp.example.com`. The helpdesk needs a reference: what each record does, how to check it in seconds, and what the
four most common record mistakes look like from a client. You build the zone on NS1, prove every record from PC1 and
R1, then break it four times on purpose.

## 3. Required Devices

| Device | Role | Image | Qty |
|---|---|---|---|
| R1 | Router between LANs, IOS DNS client | Cisco IOSv 15.9 | 1 |
| SRVSW | Server LAN switch | Unmanaged switch (GNS3 Ethernet switch / CML unmanaged switch) | 1 |
| NS1 | Authoritative and recursive DNS server | Ubuntu 22.04/24.04 with `bind9`, `bind9-dnsutils` | 1 |
| SRV1 | Web (10.0.100.80) and mail (10.0.100.25) host | Ubuntu 22.04/24.04 with `python3`, `netcat-openbsd` | 1 |
| PC1 | Client | Ubuntu 22.04/24.04 with `bind9-dnsutils` (dig), `curl` | 1 |

**Requirements and licensing:** IOSv is a Cisco reference platform image (CML; GNS3/EVE-NG need a legally obtained
copy); CML-Free substitutes IOL-XE. Everything else is free. 5 nodes fit CML-Free. Packet Tracer's Server-PT DNS
service can do A, CNAME, NS and MX records, but not AAAA or PTR zones, so only Tasks 3 and 6 (partly) work there.

## 4. Topology

```mermaid
flowchart LR
    PC1["PC1<br/>10.0.10.11<br/>2001:db8:0:10::11<br/>resolver 10.0.100.53"] -- "eth0 — Gi0/0<br/>10.0.10.0/24<br/>2001:db8:0:10::/64" --- R1["R1<br/>ip name-server 10.0.100.53"]
    R1 -- "Gi0/1<br/>10.0.100.0/24<br/>2001:db8:0:100::/64" --- SW["SRVSW"]
    SW --- NS1["NS1 BIND 9<br/>10.0.100.53<br/>2001:db8:0:100::53"]
    SW --- SRV1["SRV1<br/>web .80 / ::80<br/>mail .25 / ::25"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | IPv6 | DNS name |
|---|---|---|---|---|
| R1 | Gi0/0 | 10.0.10.1/24 | 2001:db8:0:10::1/64 | r1.corp.example.com |
| R1 | Gi0/1 | 10.0.100.1/24 | 2001:db8:0:100::1/64 | — |
| NS1 | eth0 | 10.0.100.53/24 | 2001:db8:0:100::53/64 | ns1.corp.example.com |
| SRV1 | eth0 | 10.0.100.80/24 | 2001:db8:0:100::80/64 | srv1 (alias www, intranet) |
| SRV1 | eth0 (second address) | 10.0.100.25/24 | 2001:db8:0:100::25/64 | mail.corp.example.com |
| PC1 | eth0 | 10.0.10.11/24 | 2001:db8:0:10::11/64 | — |

## 6. VLAN Table

Not applicable — two routed LANs without VLANs (the server LAN uses an unmanaged switch).

## 7. Configuration Files

| File | Purpose |
|---|---|
| [configs/final/R1.cfg](configs/final/R1.cfg) | R1 with DNS client settings |
| [dns/named.conf.options](dns/named.conf.options) | NS1 options: recursion for the lab ACL only |
| [dns/named.conf.local](dns/named.conf.local) | NS1 zone declarations |
| [dns/db.corp.example.com](dns/db.corp.example.com) | Forward zone |
| [dns/db.10.0.100](dns/db.10.0.100) | IPv4 reverse zone 100.0.10.in-addr.arpa |
| [dns/db.2001.db8.0.100](dns/db.2001.db8.0.100) | IPv6 reverse zone for 2001:db8:0:100::/64 |

Machine-readable topology: [lab.yaml](lab.yaml).

## 8. Implementation Steps

**Task 1 — Build the network.** Load [R1.cfg](configs/final/R1.cfg). Configure the Linux hosts:

```bash
# NS1
sudo ip addr add 10.0.100.53/24 dev eth0; sudo ip -6 addr add 2001:db8:0:100::53/64 dev eth0
sudo ip route add default via 10.0.100.1; sudo ip -6 route add default via 2001:db8:0:100::1
sudo apt install -y bind9 bind9-dnsutils
# SRV1 (two identities: web and mail)
sudo ip addr add 10.0.100.80/24 dev eth0; sudo ip addr add 10.0.100.25/24 dev eth0
sudo ip -6 addr add 2001:db8:0:100::80/64 dev eth0; sudo ip -6 addr add 2001:db8:0:100::25/64 dev eth0
sudo ip route add default via 10.0.100.1; sudo ip -6 route add default via 2001:db8:0:100::1
sudo python3 -m http.server 80 --bind :: &        # web on IPv4 and IPv6
sudo nc -lk 25 &                                   # stand-in SMTP listener
# PC1
sudo ip addr add 10.0.10.11/24 dev eth0; sudo ip -6 addr add 2001:db8:0:10::11/64 dev eth0
sudo ip route add default via 10.0.10.1; sudo ip -6 route add default via 2001:db8:0:10::1
echo -e "nameserver 10.0.100.53\nsearch corp.example.com" | sudo tee /etc/resolv.conf
```

PC1 `ping -c2 10.0.100.53` and `ping -c2 2001:db8:0:100::53` must work before any DNS work.

**Task 2 — Load and check the zones on NS1.**

```bash
sudo mkdir -p /etc/bind/zones
sudo cp db.corp.example.com db.10.0.100 db.2001.db8.0.100 /etc/bind/zones/
sudo cp named.conf.options named.conf.local /etc/bind/
sudo named-checkconf
sudo named-checkzone corp.example.com /etc/bind/zones/db.corp.example.com
sudo named-checkzone 100.0.10.in-addr.arpa /etc/bind/zones/db.10.0.100
sudo named-checkzone 0.0.1.0.0.0.0.0.8.b.d.0.1.0.0.2.ip6.arpa /etc/bind/zones/db.2001.db8.0.100
sudo systemctl restart named          # service name is bind9 on older Ubuntu releases
```

Every `named-checkzone` must print `loaded serial 2026120401` and `OK`. Read the forward zone and note why the
CNAME and MX targets end with a dot (fully qualified) and why the IPv6 PTR owner names have 16 nibbles.

**Task 3 — Query every record type from PC1 and fill in the table.**

```bash
dig corp.example.com SOA
dig corp.example.com NS
dig srv1.corp.example.com A
dig srv1.corp.example.com AAAA
dig intranet.corp.example.com A          # follows two CNAMEs
dig corp.example.com MX
dig -x 10.0.100.80
dig -x 2001:db8:0:100::80
```

| Record | Query | Answer (value) | TTL | `aa` flag? | Used by |
|---|---|---|---|---|---|
| SOA | | | | | Secondary servers, negative caching |
| NS | | | | | Delegation: which servers are authoritative |
| A / AAAA | | | | | Any IPv4 / IPv6 connection by name |
| CNAME | | | | | Alias; the client re-queries the target |
| MX | | | | | Mail servers looking for where to deliver |
| PTR | | | | | Logs, SSH/mail checks, `traceroute` output |

Then test the applications by name: `curl -4 http://www.corp.example.com/`, `curl -6 http://www.corp.example.com/`
and `nc -vz mail.corp.example.com 25`.

**Task 4 — Use R1 as a DNS client.**

```text
R1# ping srv1.corp.example.com
R1# ping www
R1# ping ipv6 srv1.corp.example.com
R1# traceroute 10.0.100.80
R1# show hosts
```

`ping www` works because `ip domain name corp.example.com` appends the domain. `show hosts` lists the cached entries
with their remaining TTL and the record types IOS learned; `traceroute` prints the PTR name of each hop.

**Task 5 — Learn the three failure answers.** Query names that do not exist in three different ways and record the
`status:` line and the AUTHORITY section:

```bash
dig nosuchhost.corp.example.com A         # status: NXDOMAIN, SOA in AUTHORITY
dig r1.corp.example.com AAAA              # status: NOERROR, ANSWER: 0 -> NODATA (name exists, type does not)
dig @10.0.100.53 www.corp.example.net A   # SERVFAIL (or a timeout) - NS1 cannot reach any server for that zone
```

| Response | Means | Typical record cause |
|---|---|---|
| NXDOMAIN | The name does not exist at all | Typo, missing record, broken CNAME target |
| NODATA | The name exists, but not with that type | Missing AAAA or missing PTR type at an existing name |
| SERVFAIL | The resolver could not get an answer | Broken delegation, unreachable or lame NS, zone not loaded |
| REFUSED / timeout | Server will not or cannot answer | ACL (`allow-query`/`allow-recursion`), firewall, wrong server |

**Task 6 — Diagnose four record faults.** For each fault: make the change on NS1, **increment the serial**, run
`sudo named-checkzone ...` and `sudo rndc reload`, then on PC1 reproduce the user's symptom, find the evidence with
`dig`, fix it and verify. Flush PC1's cache if it runs a local resolver (`resolvectl flush-caches`).

| # | Break it in the zone | User symptom | Evidence with dig |
|---|---|---|---|
| 6a | Delete the `srv1 AAAA` line | `curl -6 http://www.corp.example.com/` → *Could not resolve host*; IPv4 works | `dig www.corp.example.com AAAA` → NOERROR, CNAME only, no AAAA (NODATA) |
| 6b | Change `www IN CNAME srv1.corp.example.com.` to `... srv1.corp.example.com` (no dot) | `www` and `intranet` fail, `srv1` works | `dig www.corp.example.com` → CNAME `srv1.corp.example.com.corp.example.com.` then NXDOMAIN |
| 6c | Delete the `mail A` and `mail AAAA` lines | Mail delivery fails; MX lookup "looks fine" | `dig corp.example.com MX` OK, `dig mail.corp.example.com A` → NXDOMAIN |
| 6d | Delete the `80 PTR` line in db.10.0.100 | `traceroute 10.0.100.80` on R1 shows only the address; logs show IPs | `dig -x 10.0.100.80` → NXDOMAIN with the reverse zone's SOA |

Restore the original zone files (serial incremented again) after each fault.

## 9. Verification

| Command (PC1 unless noted) | What it proves |
|---|---|
| `sudo named-checkzone ...` (NS1) | Each zone loads; serial as expected |
| `dig corp.example.com NS +short` | `ns1.corp.example.com.` is the authoritative server |
| `dig srv1.corp.example.com A +short` / `AAAA +short` | 10.0.100.80 / 2001:db8:0:100::80 |
| `dig intranet.corp.example.com +short` | Chain intranet → www → srv1 → 10.0.100.80 |
| `dig corp.example.com MX +short` | `10 mail.corp.example.com.` |
| `dig -x 10.0.100.25 +short` / `dig -x 2001:db8:0:100::25 +short` | `mail.corp.example.com.` for both families |
| `curl -6 -sI http://www.corp.example.com/` | HTTP answer over IPv6 using the AAAA record |
| R1 `show hosts` | Cached names with flags and the addresses learned from NS1 |
| R1 `traceroute 10.0.100.80` | Final hop shown as `srv1.corp.example.com` (PTR) |

## 10. Expected Output

Representative output (BIND 9.18, dig 9.18).

```text
pc1:~$ dig intranet.corp.example.com A
;; ->>HEADER<<- opcode: QUERY, status: NOERROR, id: 31411
;; flags: qr aa rd ra; QUERY: 1, ANSWER: 3, AUTHORITY: 0, ADDITIONAL: 1

;; ANSWER SECTION:
intranet.corp.example.com. 300  IN      CNAME   www.corp.example.com.
www.corp.example.com.   300     IN      CNAME   srv1.corp.example.com.
srv1.corp.example.com.  300     IN      A       10.0.100.80

pc1:~$ dig corp.example.com MX +short
10 mail.corp.example.com.
pc1:~$ dig -x 2001:db8:0:100::80 +short
srv1.corp.example.com.
```

```text
pc1:~$ dig r1.corp.example.com AAAA
;; ->>HEADER<<- opcode: QUERY, status: NOERROR, id: 6020
;; flags: qr aa rd ra; QUERY: 1, ANSWER: 0, AUTHORITY: 1, ADDITIONAL: 1

;; AUTHORITY SECTION:
corp.example.com.       300     IN      SOA     ns1.corp.example.com. hostmaster.corp.example.com. 2026120401 3600 600 86400 300
```

```text
R1# show hosts
Default domain is corp.example.com
Name/address lookup uses domain service
Name servers are 10.0.100.53

Codes: UN - unknown, EX - expired, OK - OK, ?? - revalidate
       temp - temporary, perm - permanent
       NA - Not Applicable None - Not defined

Host                      Port  Flags      Age Type   Address(es)
srv1.corp.example.com     None  (temp, OK)  0   IP    10.0.100.80
srv1.corp.example.com     None  (temp, OK)  0   IPv6  2001:DB8:0:100::80
www.corp.example.com      None  (temp, OK)  0   IP    10.0.100.80
```

Fault 6b:

```text
pc1:~$ dig www.corp.example.com
;; ->>HEADER<<- opcode: QUERY, status: NXDOMAIN, id: 4410
;; ANSWER SECTION:
www.corp.example.com.   300     IN      CNAME   srv1.corp.example.com.corp.example.com.
```

## 11. Troubleshooting Scenarios

**Fault A — Change made, but clients still use the old address**

- *Break it:* first run `ping srv1.corp.example.com` on R1 so the name is cached, then edit `srv1 A` on NS1 to
  10.0.100.81 **without** changing the serial and run `sudo rndc reload corp.example.com`.
- *Symptoms:* `dig srv1.corp.example.com +short` on PC1 already shows 10.0.100.81 (NS1 is authoritative), but R1 keeps
  pinging 10.0.100.80 — "it works for me" from two different users. BIND logs that the serial is unchanged and that
  the zone may fail to transfer to secondaries.
- *Diagnose:* R1 `show hosts` (cached entry and its age); `dig corp.example.com SOA +short` shows the old serial;
  `sudo journalctl -u named | grep serial` on NS1.
- *Root cause:* caches keep a record until its TTL expires, and secondary servers (Lab 12-05) only transfer a zone
  whose serial increased. Neither was managed.
- *Fix:* always increment the serial; lower the TTL before a planned move; in the lab clear caches (`clear host *` on
  R1, `sudo rndc flush` on a resolver). Restore 10.0.100.80 afterwards.

**Fault B — Zone does not load**

- *Break it:* in db.corp.example.com change `IN  MX    10 mail.corp.example.com.` to `IN  MX    mail.corp.example.com.`
  (missing preference), and restart named.
- *Symptoms:* every query for corp.example.com returns SERVFAIL; reverse lookups still work.
- *Diagnose:* `sudo named-checkzone corp.example.com /etc/bind/zones/db.corp.example.com` reports the bad line;
  `sudo journalctl -u named | tail` shows `zone corp.example.com/IN: not loaded due to errors`.
- *Fix:* restore the preference value. Always run `named-checkzone` before reloading.

**Fault C — IOS router resolves nothing**

- *Break it:* on R1 `no ip domain lookup`.
- *Symptoms:* `ping srv1.corp.example.com` → `% Unrecognized host or address`; `traceroute` shows only numbers.
- *Diagnose:* `show hosts` → `Name/address lookup uses static mappings`.
- *Fix:* `ip domain lookup`. (`no ip domain lookup` is common in labs to stop typos becoming lookups — remember it
  also disables every name lookup.)

## 12. Final Solution

NS1 serves `corp.example.com` (SOA, NS, A/AAAA for ns1, srv1 and mail, A for r1, CNAME chain intranet → www → srv1,
MX 10 mail) and both reverse zones, recursing only for the lab prefixes. R1 uses NS1 with `ip domain name
corp.example.com`. Files: [R1.cfg](configs/final/R1.cfg), [zones and named.conf](dns/).

## 13. Lessons Learned

- Each record answers one question: A/AAAA "where is this name", CNAME "this name is really that one", MX "where does
  mail for this domain go", NS "who is authoritative", PTR "what is the name of this address".
- Read the status line first: NXDOMAIN, NODATA and SERVFAIL point to different records and different fixes.
- A missing trailing dot is the most common zone-file typo — the origin gets appended silently.
- An MX or CNAME that points to a name without A/AAAA records looks fine until you follow it.
- Dual-stack clients prefer AAAA: a missing or wrong AAAA breaks IPv6 users while IPv4 users see no problem.

### References

- RFC 1034 / RFC 1035 — Domain Names: concepts and implementation: <https://www.rfc-editor.org/rfc/rfc1035>
- RFC 3596 — DNS Extensions to Support IPv6 (AAAA, ip6.arpa): <https://www.rfc-editor.org/rfc/rfc3596>
- RFC 2308 — Negative Caching of DNS Queries: <https://www.rfc-editor.org/rfc/rfc2308>
- BIND 9 Administrator Reference Manual: <https://bind9.readthedocs.io/>

## 14. Cleanup and Reset

1. **NS1:** `sudo systemctl stop named`; remove `/etc/bind/zones/` and restore the package defaults of
   `/etc/bind/named.conf.options` and `named.conf.local` (`sudo apt install --reinstall -o Dpkg::Options::=--force-confask bind9`
   or copy them back from a backup), or simply delete the container.
2. **SRV1:** stop the background `python3 -m http.server` and `nc` jobs (`sudo pkill -f http.server; sudo pkill nc`).
3. **PC1:** restore `/etc/resolv.conf` and flush addresses (`sudo ip addr flush dev eth0`).
4. **R1:** `write erase` and `reload`, or remove `ip name-server 10.0.100.53` and `ip domain name corp.example.com`.
5. **Emulator project:** delete the GNS3/EVE-NG project or wipe and delete the CML lab.
