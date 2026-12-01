# TS-NET-013 — Users cannot open the intranet site or resolve names after ACL change

| Item | Value |
|---|---|
| Domain | Security (ACLs) |
| Difficulty | Intermediate |
| Devices | R1 (IOSv), SW1 (IOSvL2) |
| Related module | [CCNA 13 — Access Control Lists](../../../ccna/13-access-control-lists/) |
| Validation status | Static review — not executed on an emulator |

## Scenario

```mermaid
flowchart LR
    U["VLAN 10 USERS<br/>10.0.10.0/24"] --- SW1["SW1"]
    SW1 -- "Gi0/0 trunk 10,99 ⇄ R1 Gi0/0" --- R1["R1<br/>Gi0/0.10 10.0.10.1<br/>ACL-USERS-IN (in)"]
    R1 -- "Gi0/1 10.0.100.1/24" --- S["SERVER LAN<br/>DC01 10.0.100.10<br/>DC02 10.0.100.11<br/>SRV-WEB01 10.0.100.20"]
```

Security policy for the user VLAN: users may reach the domain controllers for DNS,
Kerberos, LDAP, SMB and NTP, and the intranet web server on HTTPS only; all other
access to the server LAN is denied; everything else is allowed.

> **Change CHG-955:** "Tighten ACL-USERS-IN, log denied server access."
> **Ticket #6401:** "Since this morning nobody can open the intranet, and new
> logons are very slow."

## Symptoms

| Works | Does not work |
|---|---|
| Ping to the gateway 10.0.10.1; DHCP leases | `https://intranet.corp.example.com` (10.0.100.20) times out |
| Internet access by IP address | `nslookup intranet.corp.example.com 10.0.100.10` times out |
| Cached logons; mapped drives already connected | New logons slow (DNS SRV lookups fail, clients fall back/retry over TCP) |

## Diagnostic Commands

**1. Prove the path, then look at the filter.**

```text
C:\> Test-NetConnection 10.0.100.20 -Port 443
WARNING: TCP connect to (10.0.100.20 : 443) failed
PingSucceeded          : False
TcpTestSucceeded       : False

R1# show ip interface GigabitEthernet0/0.10 | include access list
  Outgoing access list is not set
  Inbound  access list is ACL-USERS-IN
```

**2. Read the ACL with hit counters — order matters.**

```text
R1# show ip access-lists ACL-USERS-IN
Extended IP access list ACL-USERS-IN
    30 permit tcp 10.0.10.0 0.0.0.255 10.0.100.10 0.0.0.1 eq domain 88 389 445 (1840 matches)
    40 permit udp 10.0.10.0 0.0.0.255 10.0.100.10 0.0.0.1 eq 88 389 123 (612 matches)
    45 deny ip 10.0.10.0 0.0.0.255 10.0.100.0 0.0.0.255 log (2955 matches)
    50 permit tcp 10.0.10.0 0.0.0.255 host 10.0.100.20 eq 443
    70 permit ip 10.0.10.0 0.0.0.255 any (10233 matches)
    80 permit udp any any eq bootps (88 matches)
```

- Entry **50 has zero matches**: HTTPS to the web server is caught by entry 45 first.
- There is no permit for **UDP 53** — DNS queries also fall into entry 45.

**3. Confirm with the log.**

```text
R1# show logging | include IPACCESSLOGP
%SEC-6-IPACCESSLOGP: list ACL-USERS-IN denied tcp 10.0.10.37(51544) -> 10.0.100.20(443), 12 packets
%SEC-6-IPACCESSLOGP: list ACL-USERS-IN denied udp 10.0.10.37(60112) -> 10.0.100.10(53), 31 packets
```

## Root Cause Analysis

ACL entries are evaluated top-down and the first match wins. The change inserted
the broad deny as sequence **45** — before the HTTPS permit at 50 — instead of after
it, and in the same edit removed the old UDP DNS entries 10 and 20 (they were
considered "duplicates" of entry 30, which only covers **TCP** 53). DNS uses UDP 53
for ordinary queries, so name resolution now hits the deny.

**Root cause:** wrong entry order (deny before specific permit) plus missing UDP 53
permits, in ACL-USERS-IN.

## Correction

On R1 (see [`fixed/R1.cfg`](fixed/R1.cfg); broken in [`broken/R1.cfg`](broken/R1.cfg)),
editing by sequence number so the ACL is never removed from the interface:

```text
R1(config)# ip access-list extended ACL-USERS-IN
R1(config-ext-nacl)# no 45
R1(config-ext-nacl)# 10 permit udp 10.0.10.0 0.0.0.255 host 10.0.100.10 eq domain
R1(config-ext-nacl)# 20 permit udp 10.0.10.0 0.0.0.255 host 10.0.100.11 eq domain
R1(config-ext-nacl)# 60 deny ip 10.0.10.0 0.0.0.255 10.0.100.0 0.0.0.255 log
```

```diff
+ 10 permit udp 10.0.10.0 0.0.0.255 host 10.0.100.10 eq domain
+ 20 permit udp 10.0.10.0 0.0.0.255 host 10.0.100.11 eq domain
  30 permit tcp 10.0.10.0 0.0.0.255 10.0.100.10 0.0.0.1 eq domain 88 389 445
  40 permit udp 10.0.10.0 0.0.0.255 10.0.100.10 0.0.0.1 eq 88 389 123
- 45 deny ip 10.0.10.0 0.0.0.255 10.0.100.0 0.0.0.255 log
  50 permit tcp 10.0.10.0 0.0.0.255 host 10.0.100.20 eq 443
+ 60 deny ip 10.0.10.0 0.0.0.255 10.0.100.0 0.0.0.255 log
  70 permit ip 10.0.10.0 0.0.0.255 any
```

## Verification

```text
R1# clear ip access-list counters ACL-USERS-IN
C:\> Resolve-DnsName intranet.corp.example.com -Server 10.0.100.10
Name                          Type   TTL   Section    IPAddress
intranet.corp.example.com     A      3600  Answer     10.0.100.20
C:\> Test-NetConnection intranet.corp.example.com -Port 443 | Select TcpTestSucceeded
TcpTestSucceeded : True

R1# show ip access-lists ACL-USERS-IN | include 10 |50 |60
    10 permit udp 10.0.10.0 0.0.0.255 host 10.0.100.10 eq domain (214 matches)
    50 permit tcp 10.0.10.0 0.0.0.255 host 10.0.100.20 eq 443 (96 matches)
    60 deny ip 10.0.10.0 0.0.0.255 10.0.100.0 0.0.0.255 log (3 matches)
```

Confirm that the policy still denies what it should: `Test-NetConnection 10.0.100.20
-Port 3389` must fail and increment entry 60.

## Lessons Learned

- Order ACLs from most specific to least specific; place broad denies last.
- Use sequence numbers and leave gaps (10, 20, …) so entries can be inserted in the
  correct position.
- DNS needs **UDP and TCP** 53; Kerberos needs 88/TCP+UDP; AD logons need more
  (RPC, 135 + dynamic ports) when users reach DCs through a filter — test with a
  real logon.
- Review `show ip access-lists` counters before and after every ACL change; a permit
  that stays at zero matches is a red flag.
