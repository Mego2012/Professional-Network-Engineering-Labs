# TS-NET-014 — Office has no Internet access after edge router replacement

| Item | Value |
|---|---|
| Domain | IP services (NAT) |
| Difficulty | Intermediate |
| Devices | R1 (edge), ISP1 — IOSv |
| Related module | [CCNA 12 — IP Services: DHCP, DNS, NAT, NTP](../../../ccna/12-ip-services-dhcp-dns-nat-ntp/) |
| Validation status | Static review — not executed on an emulator |

## Scenario

```mermaid
flowchart LR
    LAN["LAN USERS 10.0.10.0/24<br/>PC 10.0.10.50"] --- |"Gi0/0 10.0.10.1<br/>NAT inside"| R1["R1 edge<br/>PAT to Gi0/1"]
    R1 -- "Gi0/1 203.0.113.2/30 (NAT outside) ⇄ Gi0/0 203.0.113.1" --- ISP1["ISP1<br/>web server Lo0 192.0.2.10"]
```

ISP1 knows only the /30 link; private 10.x addresses are not routable on the
Internet, so every LAN packet must be translated (PAT) to 203.0.113.2.

> **Ticket #6420:** "Edge router was swapped last night (hardware fault). This
> morning the whole office has no Internet."

## Symptoms

| Works | Does not work |
|---|---|
| PCs ping their gateway 10.0.10.1 | PCs cannot reach 192.0.2.10 (ping or HTTP) |
| R1 itself pings 192.0.2.10 (sourced from 203.0.113.2) | `show ip nat translations` is empty |
| | `ping 192.0.2.10 source 10.0.10.1` on R1 fails |

R1 succeeding from its public address while LAN hosts fail isolates the problem to
translation, not routing or the ISP.

## Diagnostic Commands

**1. Translations and statistics.**

```text
R1# show ip nat translations
R1#
R1# show ip nat statistics
Total active translations: 0 (0 static, 0 dynamic; 0 extended)
Outside interfaces:
  GigabitEthernet0/0
Inside interfaces:
  GigabitEthernet0/1
Hits: 0  Misses: 0
Dynamic mappings:
-- Inside Source
[Id: 1] access-list ACL-NAT-INSIDE interface GigabitEthernet0/1 refcount 0
```

The interface roles are **reversed**: the LAN is "outside", the ISP link "inside".

**2. Check what the ACL matches.**

```text
R1# show ip access-lists ACL-NAT-INSIDE
Standard IP access list ACL-NAT-INSIDE
    10 permit 10.0.1.0, wildcard bits 0.0.0.255
```

The LAN is 10.0.10.0/24 — the ACL would not match LAN sources even with correct
interface roles.

**3. Watch a test packet (lab only — debug is CPU-intensive).**

```text
R1# debug ip nat
R1# ! (PC 10.0.10.50 pings 192.0.2.10)  -> no NAT debug output at all
R1# undebug all
```

No output means no packet was a candidate for translation: inside-source NAT is
evaluated for packets arriving on an *inside* interface and leaving an *outside*
interface whose source matches the ACL.

**4. Confirm from the ISP side.**

```text
ISP1# show ip traffic | include no route
         0 unknown protocol, 0 not a gateway
         0 security failures, 0 bad options, 0 with options
  Drop:  0 encapsulation failed, 0 unresolved, 0 no adjacency
         37 no route, 0 unicast RPF, 0 forced drop
ISP1# show ip route 10.0.10.0
% Network not in table
```

Untranslated packets with source 10.0.10.50 do reach ISP1, but its replies are
dropped as "no route": the ISP (correctly) has no path to RFC 1918 space.

## Root Cause Analysis

| Fault | Effect |
|---|---|
| `ip nat outside` on Gi0/0 (LAN) and `ip nat inside` on Gi0/1 (WAN) | Traffic flows outside→inside from NAT's point of view; inside-source rule never triggers |
| ACL-NAT-INSIDE `permit 10.0.1.0 0.0.0.255` | Even with correct roles, LAN sources 10.0.10.x do not match |

**Root cause:** the replacement R1 was configured from notes that swapped the NAT
interface roles and mistyped the LAN prefix in the NAT ACL.

## Correction

On R1 (see [`fixed/R1.cfg`](fixed/R1.cfg); broken in [`broken/R1.cfg`](broken/R1.cfg)):

```diff
 interface GigabitEthernet0/0
  description LAN USERS 10.0.10.0/24
- ip nat outside
+ ip nat inside
 interface GigabitEthernet0/1
  description INTERNET to ISP1 Gi0/0
- ip nat inside
+ ip nat outside
 ip access-list standard ACL-NAT-INSIDE
- 10 permit 10.0.1.0 0.0.0.255
+ 10 permit 10.0.10.0 0.0.0.255
```

Clear stale state afterwards: `clear ip nat translation *`.

## Verification

```text
R1# show ip nat translations
Pro Inside global         Inside local          Outside local         Outside global
icmp 203.0.113.2:1        10.0.10.50:1          192.0.2.10:1          192.0.2.10:1
tcp 203.0.113.2:49731     10.0.10.50:49731      192.0.2.10:443        192.0.2.10:443

R1# show ip nat statistics | include interfaces|Gigabit|Hits
Outside interfaces:
  GigabitEthernet0/1
Inside interfaces:
  GigabitEthernet0/0
Hits: 142  Misses: 3
```

PCs reach 192.0.2.10; `show ip access-lists ACL-NAT-INSIDE` shows matches.

## Lessons Learned

- Write the NAT design as a table (interface → inside/outside, ACL → prefixes) and
  check `show ip nat statistics` first; it lists both in one screen.
- A NAT ACL is a *selection* list: use the real LAN prefixes from IPAM, and
  remember that standard ACLs use wildcard masks.
- Keep device configs backed up (archive/rancid/Oxidized) so a replacement is a
  restore, not a re-typing exercise.
