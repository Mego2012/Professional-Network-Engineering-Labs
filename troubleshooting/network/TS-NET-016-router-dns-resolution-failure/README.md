# TS-NET-016 — Branch router cannot resolve any hostname; NTP by name never syncs

| Item | Value |
|---|---|
| Domain | IP services (DNS client on IOS) |
| Difficulty | Beginner |
| Devices | BR1-R1 (branch), HQ-R1 (HQ) — IOSv |
| Related module | [CCNA 12 — IP Services: DHCP, DNS, NAT, NTP](../../../ccna/12-ip-services-dhcp-dns-nat-ntp/) |
| Validation status | Static review — not executed on an emulator |

## Scenario

```mermaid
flowchart LR
    BL["BR1 USERS 10.1.10.0/24"] --- BR1["BR1-R1<br/>Lo0 10.1.0.1"]
    BR1 -- "Gi0/1 10.255.1.2 ⇄ Gi0/1 10.255.1.1" --- HQ["HQ-R1<br/>Lo0 10.0.0.1"]
    HQ -- "Gi0/0 10.0.100.1/24" --- DC["DC01 10.0.100.10<br/>DC02 10.0.100.11<br/>(AD-integrated DNS)"]
```

> **Ticket #6470 (NOC):** "BR1-R1 clock is 6 minutes off and its syslog timestamps
> are useless. NTP is configured by name (`ntp1.corp.example.com`). Engineers also
> complain they cannot `ping`/`ssh` by hostname from the router."

## Symptoms

| Works | Does not work |
|---|---|
| `ping 10.0.100.10` from BR1-R1 | `ping srv-fs01.corp.example.com` → *Unrecognized host or address* |
| Routing branch ↔ HQ | `show ntp associations` shows no valid peer |
| Branch PCs resolve names (they use the DCs directly) | Mistyped commands no longer hang — which hints at the first cause |

## Diagnostic Commands

**1. Try a name.**

```text
BR1-R1# ping srv-fs01.corp.example.com
% Unrecognized host or address, or protocol not running.
```

No "Translating..." line → the router did not even try DNS.

**2. Check resolver settings.**

```text
BR1-R1# show hosts summary
Name lookup view: Global
Default domain is corp.example.com
Name/address lookup uses static mappings
                            <- not "uses domain service"
BR1-R1# show running-config | include domain|name-server
no ip domain-lookup
ip domain-name corp.example.com
ip name-server 10.0.100.100
```

`no ip domain-lookup` disables DNS queries entirely (it is in the hardening template
to stop typos at the CLI from triggering lookups).

**3. Enable lookup temporarily and test again.**

```text
BR1-R1(config)# ip domain-lookup
BR1-R1# ping srv-fs01.corp.example.com
Translating "srv-fs01.corp.example.com"...domain server (10.0.100.100)
% Unrecognized host or address, or protocol not running.
```

Now the query is sent — to **10.0.100.100**, which does not exist (DCs are .10 and
.11).

**4. Prove the right server answers.**

```text
BR1-R1# ping 10.0.100.100
.....
BR1-R1# ping 10.0.100.10 source Loopback0
!!!!!
```

## Root Cause Analysis

Two settings from a branch template combined: `no ip domain-lookup` stops all
resolution, and the name-server address was mistyped (`10.0.100.100`). Because
NTP is configured by name, the router never learns its server address, so the clock
free-runs and drifts; on IOS a hostname in `ntp server` is resolved when the command
is entered/at boot.

**Root cause:** `no ip domain-lookup` plus `ip name-server 10.0.100.100` on BR1-R1.

## Correction

BR1-R1 ([`fixed/BR1-R1.cfg`](fixed/BR1-R1.cfg); broken in
[`broken/BR1-R1.cfg`](broken/BR1-R1.cfg)):

```diff
-no ip domain-lookup
+ip domain-lookup
 ip domain-name corp.example.com
-ip name-server 10.0.100.100
+ip name-server 10.0.100.10 10.0.100.11
+ip domain-lookup source-interface Loopback0
```

Then re-enter the NTP server so the name is resolved:

```text
BR1-R1(config)# no ntp server ntp1.corp.example.com
BR1-R1(config)# ntp server ntp1.corp.example.com
```

To keep the CLI typo protection without breaking DNS, use `transport preferred
none` on the vty/console lines instead of `no ip domain-lookup`.

## Verification

```text
BR1-R1# ping srv-fs01.corp.example.com
Translating "srv-fs01.corp.example.com"...domain server (10.0.100.10) [OK]
!!!!!
BR1-R1# show hosts | include ntp1
ntp1.corp.example.com    None  (temp, OK)  0   IP    10.0.100.10

BR1-R1# show ntp associations
  address         ref clock       st   when   poll reach  delay  offset   disp
*~10.0.100.10     10.0.100.11      3     21     64   377  2.112  -0.413  1.904
 * sys.peer, # selected, + candidate, - outlyer, x falseticker, ~ configured
```

## Lessons Learned

- `no ip domain-lookup` is a convenience, not a security control; use `transport
  preferred none` instead on devices that need DNS.
- Prefer NTP by IP address on network devices (or resolve and verify at deploy
  time) — time is a dependency for logging, certificates and Kerberos-integrated
  services.
- Source DNS and NTP from Loopback0 and permit that address on server ACLs.
