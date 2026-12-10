# Lab 03-01-03 — DNS Resolution Failure Hunt: Stale Records, Scavenging, Forwarder Loop and DNSSEC

| Item | Value |
|---|---|
| Lab ID | `win-lab-03-01-03-dns-resolution-failure-hunt` |
| Track / Module | Windows Server — [03-01 DNS Server](../../README.md) |
| Level | 3 Advanced (lab.yaml `level: advanced`) — multi-fault troubleshooting across servers and the client resolver |
| Difficulty | Expert |
| Estimated time | 180 minutes |
| Platforms | GNS3 (via tools/gns3_lab.py), CML, Hyper-V, VMware Workstation, VirtualBox |
| Requirements | Windows Server 2022/2025 evaluation (180-day, free) x3; Windows 11 Enterprise evaluation (90-day, free); any hypervisor — 4 VMs + 1 switch, details in section 3 |
| Exam mapping | Modern: AZ-802 "Troubleshoot name resolution", DNS forwarding, DNSSEC (confirm on learn.microsoft.com); Legacy: MCSA 70-741 DNS objectives |
| Scope | Modern — Windows Server 2022/2025, Windows 11 |
| Validation status | Static review — not executed on an emulator |

## 1. Objective

- Build a healthy baseline (two AD-integrated DNS servers, a workgroup resolver with a signed zone, a client) and record its known-good answers.
- Inject six independent faults at once and restore service using a repeatable method: **query matrix → isolate layer → inspect configuration → prove root cause → fix → re-test**.
- Distinguish client-resolver faults (NRPT, cache) from server faults with `Resolve-DnsName` versus `nslookup`.
- Find a forwarder loop and a non-replicated conditional forwarder by comparing per-server behaviour.
- Diagnose DNSSEC validation failure after a key rollover and repair the trust anchor.
- Find out why scavenging never runs and why a "deleted" server keeps receiving traffic (stale static record).

## 2. Scenario

Monday morning ticket bundle at Corp Example:

1. *"The app01 web app fails every second time."*
2. *"Old PCs that left months ago still resolve — the zone is full of junk."*
3. *"Internet names work from some PCs and time out on others."*
4. *"Since the weekend nobody can reach www.secure.example.net, but the partner team says their DNS is fine."*
5. *"partner.example.org only works for some users."*
6. *"On CL01 nothing in corp.example.com resolves, yet nslookup works!"*

Everything was healthy on Friday (your baseline). Over the weekend a contractor "tidied up" DNS. Find every
change, fix it with the least invasive action and document root cause per ticket.

## 3. Required Devices

| Device | Role | OS / image | vCPU / RAM | Qty |
|---|---|---|---|---|
| DC01 | Forest root DC, DNS, scavenging server | Windows Server 2022/2025 | 2 / 4 GB | 1 |
| DC02 | Additional DC, DNS | Windows Server 2022/2025 | 2 / 4 GB | 1 |
| SRV-DNS01 | Workgroup DNS: `partner.example.org`, DNSSEC-signed `secure.example.net`, upstream resolver | Windows Server 2022/2025 Server Core | 2 / 2 GB | 1 |
| CL01 | Domain client | Windows 11 Pro/Enterprise | 2 / 4 GB | 1 |
| LAB-SW | Isolated segment (Hyper-V private switch / unmanaged switch) | — | — | 1 |

Prerequisites: forest `corp.example.com` with DC01 and DC02 (both DNS servers, AD replication healthy —
`repadmin /replsummary` shows 0 failures); CL01 joined, DNS servers 10.0.100.10, 10.0.100.11.
SRV-DNS01 from lab [03-01](../win-lab-03-01-dns-zones-dnssec/README.md) can be reused.

**Requirements (lab.yaml `requirements`):**

- Windows Server 2022 or 2025 evaluation (180-day, free from the Microsoft Evaluation Center) or licensed media, 3 VMs
- Windows 11 Enterprise evaluation (90-day, free) or Windows 11 Pro/Enterprise licence
- Hypervisor: Hyper-V, VMware Workstation, VirtualBox (free) or GNS3/CML with self-built Windows QEMU images

Four VMs and one unmanaged switch fit the CML-Free node limit; the RAM total (≈14 GB) is the practical limit.

## 4. Topology

```mermaid
flowchart LR
    CL01["CL01<br/>Ethernet 10.0.100.50/24<br/>DNS 10.0.100.10, 10.0.100.11"]
    DC01["DC01<br/>Ethernet 10.0.100.10/24<br/>corp.example.com (AD)<br/>scavenging server"]
    DC02["DC02<br/>Ethernet 10.0.100.11/24<br/>corp.example.com (AD)"]
    DNS01["SRV-DNS01<br/>Ethernet 10.0.100.12/24<br/>partner.example.org<br/>secure.example.net (DNSSEC)"]
    SW["LAB-SW<br/>10.0.100.0/24"]
    CL01 --- SW
    DC01 --- SW
    DC02 --- SW
    DNS01 --- SW
    DC01 <-. "AD replication (DomainDnsZones / ForestDnsZones)" .-> DC02
    DC01 -. "conditional forwarders partner / secure → 10.0.100.12" .-> DNS01
    DC02 -. "conditional forwarders (replicated)" .-> DNS01
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | DNS servers | Description |
|---|---|---|---|---|---|
| DC01 | Ethernet | 10.0.100.10/24 | 10.0.100.1 (optional) | 10.0.100.11, 127.0.0.1 | DC + DNS |
| DC02 | Ethernet | 10.0.100.11/24 | 10.0.100.1 (optional) | 10.0.100.10, 127.0.0.1 | DC + DNS |
| SRV-DNS01 | Ethernet | 10.0.100.12/24 | 10.0.100.1 (optional) | 127.0.0.1 | Workgroup DNS |
| CL01 | Ethernet | 10.0.100.50/24 | 10.0.100.1 | 10.0.100.10, 10.0.100.11 | Client |

Known-good answers (the baseline):

| Name | Correct answer | Served by |
|---|---|---|
| `app01.corp.example.com` | 10.0.100.70 only | AD zone |
| `intranet.corp.example.com` | 10.0.100.40 | AD zone |
| `app.partner.example.org` | 10.0.100.80 | SRV-DNS01 via conditional forwarder (forest scope) |
| `www.secure.example.net` | 10.0.100.90, validated (trust anchor on the DCs) | SRV-DNS01 via conditional forwarder |
| `www.example.org` (Internet) | answer or clean NXDOMAIN via root hints / forwarder — no timeout | forwarders / root hints |

## 6. VLAN Table

Not applicable — all four VMs share one isolated Layer 2 segment (`LAB-SW`, 10.0.100.0/24, optional access VLAN 100 on Hyper-V).

## 7. Configuration Files

| Script | Run on | Purpose |
|---|---|---|
| [scripts/Initialize-DnsHuntBaseline.ps1](scripts/Initialize-DnsHuntBaseline.ps1) | SRV-DNS01, then DC01, then DC02 (`-Role`) | Builds the healthy baseline, signs `secure.example.net`, exports/imports the trust anchor |
| [scripts/Invoke-DnsHuntFault.ps1](scripts/Invoke-DnsHuntFault.ps1) | SRV-DNS01, DC01, CL01 | Injects the faults that belong to the local machine (`-Fault All`) |
| [scripts/Get-DnsHealthReport.ps1](scripts/Get-DnsHealthReport.ps1) | CL01 (matrix), any DNS server (`-IncludeLocalConfig`) | Read-only query matrix and configuration dump |

Do **not** read `Invoke-DnsHuntFault.ps1` before you have finished the hunt — it is the answer key.

## 8. Implementation Steps

**Task 1 — Baseline.** Checkpoint every VM (`pre-lab-03-01-03`), then:

```powershell
# SRV-DNS01 first: creates and signs the zones, exports the public keys to C:\LabKeys
.\Initialize-DnsHuntBaseline.ps1 -Role EdgeResolver -WhatIf
.\Initialize-DnsHuntBaseline.ps1 -Role EdgeResolver
# Copy C:\LabKeys\keyset-secure.example.net to C:\LabKeys on DC01, then on DC01:
.\Initialize-DnsHuntBaseline.ps1 -Role PrimaryDC -KeySetFile C:\LabKeys\keyset-secure.example.net
# DC02 (forwarders only; zones and conditional forwarders arrive by AD replication)
.\Initialize-DnsHuntBaseline.ps1 -Role SecondaryDC
```

**Task 2 — Record the known-good state.** On CL01:

```powershell
.\Get-DnsHealthReport.ps1 -Servers 10.0.100.10,10.0.100.11,10.0.100.12 | Export-Csv C:\Lab\baseline.csv -NoTypeInformation
```

Every row must be `OK`. Keep the CSV — comparing later output to it is the fastest way to localise a fault.

**Task 3 — Break it.** Without reading the script:

```powershell
.\Invoke-DnsHuntFault.ps1 -Fault All     # on SRV-DNS01, then DC01, then CL01
```

Wait 15 minutes (AD replication within the site) or run `repadmin /syncall /AdeP` on DC01.

**Task 4 — Hunt.** Use this method for each ticket and write the root cause before you fix anything:

1. **Matrix:** `Get-DnsHealthReport.ps1` on CL01 — which names fail on which server? A fault on one server only is server
   configuration; a fault on every server is data (zone/record) or upstream; a fault only through the client resolver is client-side.
2. **Client vs server:** compare `Resolve-DnsName <name>` with `nslookup <name> 10.0.100.10`. `nslookup` ignores the NRPT,
   the hosts file and the client cache.
3. **Server configuration:** `Get-DnsHealthReport.ps1 -IncludeLocalConfig` on each DNS server (forwarders, conditional forwarders,
   aging, scavenging, trust anchors).
4. **Evidence:** DNS Server event log, `Get-DnsServerStatistics`, analytic log
   (`wevtutil sl Microsoft-Windows-DNSServer/Analytical /e:true`), debug log for a short window.
5. **Fix, clear caches** (`Clear-DnsServerCache -Force` on the servers, `Clear-DnsClientCache` on CL01), **re-run the matrix**.

**Task 5 — Close.** The matrix matches `baseline.csv`; write one line of root cause and fix per ticket.

## 9. Verification

| Check | Command | Proves |
|---|---|---|
| Query matrix | `.\Get-DnsHealthReport.ps1 -Servers 10.0.100.10,10.0.100.11,10.0.100.12` | All names correct on all servers |
| Client resolver path | `Resolve-DnsName intranet.corp.example.com` and `Get-DnsClientNrptPolicy` on CL01 | No NRPT redirect; resolver uses the DCs |
| Single A record for app01 | `Get-DnsServerResourceRecord -ZoneName corp.example.com -Name app01` | One record, 10.0.100.70 |
| Scavenging works | `Get-DnsServerZoneAging corp.example.com`; `Get-DnsServerScavenging` | ScavengeServers = 10.0.100.10, LastScavengeTime populated after `Start-DnsServerScavenging` |
| No loop | `Get-DnsServerForwarder` on DC01 and SRV-DNS01 | SRV-DNS01 does not forward back to a DC; `UseRootHint` true |
| DNSSEC | `Resolve-DnsName www.secure.example.net -DnssecOk -Server 10.0.100.10`; `Get-DnsServerTrustAnchor -Name secure.example.net` | Answer returned; anchor key tag equals the current KSK |
| Forwarder on both DCs | `Get-DnsServerZone -Name partner.example.org -ComputerName DC02` | Zone type Forwarder, IsDsIntegrated True |

## 10. Expected Output

Representative output; key tags, timestamps and counters will differ.

```text
PS C:\> .\Get-DnsHealthReport.ps1 -Servers 10.0.100.10,10.0.100.11,10.0.100.12   # after Task 3, before fixing

Server       Name                          Expected      Answer                    Status
------       ----                          --------      ------                    ------
10.0.100.10  app01.corp.example.com        10.0.100.70   10.0.100.70,10.0.100.71   WRONG
10.0.100.10  app.partner.example.org       10.0.100.80   10.0.100.80               OK
10.0.100.11  app.partner.example.org       10.0.100.80   (ServerFailure)           FAIL
10.0.100.10  www.secure.example.net        10.0.100.90   (ServerFailure)           FAIL
10.0.100.12  www.secure.example.net        10.0.100.90   10.0.100.90               OK
10.0.100.10  www.example.org               any           (timeout)                 FAIL
10.0.100.11  www.example.org               any           NXDOMAIN/answer           OK
Client       intranet.corp.example.com     10.0.100.40   (timeout)                 FAIL
```

```text
PS C:\> Get-DnsClientNrptPolicy        # CL01

Namespace                        : .corp.example.com
QueryPolicy                      :
SecureNameQueryFallback          :
DirectAccessQueryIPsecRequired   :
NameServers                      : 10.0.100.99
```

```text
PS C:\> Get-DnsServerZoneAging -Name corp.example.com      # DC01, before fixing

ZoneName             : corp.example.com
AgingEnabled         : True
AvailForScavengeTime : 12/9/2026 6:00:00 AM
RefreshInterval      : 7.00:00:00
NoRefreshInterval    : 7.00:00:00
ScavengeServers      : {10.0.100.19}
```

## 11. Troubleshooting Scenarios

Each injected fault, with the evidence that proves it. Use this section to check your hunt.

**Fault 1 — Stale static A record (ticket 1)**

- *Injected:* a second, **static** A record `app01 → 10.0.100.71` (the server's address before a migration).
- *Symptoms:* the DNS server returns both addresses (round robin); clients that try 10.0.100.71 first time out.
- *Diagnose:* `Resolve-DnsName app01.corp.example.com -DnsOnly` returns two A records;
  `Get-DnsServerResourceRecord -ZoneName corp.example.com -Name app01 | Format-Table HostName,Timestamp,RecordData` — the stale one has an empty
  Timestamp (static), so scavenging will never remove it.
- *Root cause:* static records are never aged; migrations must delete them explicitly.
- *Fix:* `Remove-DnsServerResourceRecord -ZoneName corp.example.com -RRType A -Name app01 -RecordData 10.0.100.71 -Force`.

**Fault 2 — Scavenging bound to a retired DC (ticket 2)**

- *Injected:* `Set-DnsServerZoneAging corp.example.com -ScavengeServers 10.0.100.19` and server scavenging disabled on DC01.
- *Symptoms:* stale dynamic records (the `ws-old-*` set created by the baseline with `-AgeRecord`) are never deleted.
- *Diagnose:* `Get-DnsServerZoneAging` shows a scavenge server that does not exist; `Get-DnsServerScavenging` shows `ScavengingState False`
  and no recent `LastScavengeTime`; event 2501 (scavenging completed) is absent from the DNS Server log.
- *Root cause:* when ScavengeServers is set, only those servers may scavenge the zone; the listed DC was decommissioned.
- *Fix:* `Set-DnsServerZoneAging corp.example.com -ScavengeServers 10.0.100.10`; `Set-DnsServerScavenging -ScavengingState $true -ScavengingInterval 7.00:00:00`;
  `Start-DnsServerScavenging -Force`. Records are deleted only once they are older than NoRefresh + Refresh — that is correct behaviour, not a new fault.

**Fault 3 — Forwarder loop (ticket 3)**

- *Injected:* DC01 forwards to 10.0.100.12 with `UseRootHint $false`; SRV-DNS01 forwards to 10.0.100.10 with `UseRootHint $false`.
- *Symptoms:* Internet names time out or return SERVFAIL via DC01 (and SRV-DNS01) but work via DC02; CPU and
  `RecursionStatistics` counters climb on both servers.
- *Diagnose:* `Get-DnsServerForwarder` on DC01 and SRV-DNS01 — each points at the other; a 60-second debug log
  (`Set-DnsServerDiagnostics -Queries $true -SendPackets $true -ReceivePackets $true -EnableLoggingToFile $true -LogFilePath C:\DNSLogs\dns.log`) shows the same
  question ID bouncing between the two addresses.
- *Root cause:* no server in the chain can resolve iteratively, so each query circulates until it times out.
- *Fix:* SRV-DNS01 must not forward to a DC: `Remove-DnsServerForwarder -IPAddress 10.0.100.10 -Force` and
  `Set-DnsServerForwarder -UseRootHint $true` there; on DC01 restore the baseline forwarders with `UseRootHint $true`. Disable debug logging afterwards.

**Fault 4 — DNSSEC key rollover without trust-anchor update (ticket 4)**

- *Injected:* on SRV-DNS01 `secure.example.net` was unsigned and re-signed (`Invoke-DnsServerZoneUnsign`, `Invoke-DnsServerZoneSign -SignWithDefault`), creating new KSK/ZSK. The DCs still hold the old trust anchor.
- *Symptoms:* `www.secure.example.net` → SERVFAIL via DC01/DC02; correct answer directly from 10.0.100.12.
- *Diagnose:* `Get-DnsServerTrustAnchor -Name secure.example.net` key tag ≠ `Resolve-DnsName secure.example.net -Type DNSKEY -Server 10.0.100.12 -DnssecOk`
  KSK (flags 257) key tag; DNS Server events on the DC report DNSSEC validation failure for the zone.
- *Root cause:* the validating resolver no longer has a key that can validate the new DNSKEY RRset; for a zone with no parent DS chain,
  the trust anchor is the only trust path.
- *Fix:* on SRV-DNS01 `Export-DnsServerDnsSecPublicKey -ZoneName secure.example.net -Path C:\LabKeys`; on DC01 remove the stale anchor
  (`Remove-DnsServerTrustAnchor -Name secure.example.net -Force`; see the cmdlet help to remove a single key tag) and
  `Import-DnsServerTrustAnchor -KeySetFile C:\LabKeys\keyset-secure.example.net`; then `Clear-DnsServerCache -Force` on both DCs.
  In production use a key rollover (`Step-DnsServerSigningKeyRollover`) with RFC 5011 automatic trust-anchor updates instead of re-signing.

**Fault 5 — Conditional forwarder not replicated (ticket 5)**

- *Injected:* the forest-replicated conditional forwarder `partner.example.org` was deleted and recreated on DC01 **without** `-ReplicationScope` (stored only in DC01's registry).
- *Symptoms:* clients using DC02 get SERVFAIL/NXDOMAIN-from-root for `app.partner.example.org`; clients using DC01 succeed.
- *Diagnose:* `Get-DnsServerZone -Name partner.example.org` on DC01 shows `IsDsIntegrated False`; on DC02 the zone is absent.
- *Root cause:* a non-AD-integrated conditional forwarder exists only on the server where it was created.
- *Fix:* `Remove-DnsServerZone -Name partner.example.org -Force` on DC01, then
  `Add-DnsServerConditionalForwarderZone -Name partner.example.org -MasterServers 10.0.100.12 -ReplicationScope Forest`.

**Fault 6 — NRPT redirect on the client (ticket 6)**

- *Injected:* on CL01 `Add-DnsClientNrptRule -Namespace '.corp.example.com' -NameServers 10.0.100.99` (looks like a DirectAccess leftover).
- *Symptoms:* `Resolve-DnsName intranet.corp.example.com` and every application fail; `nslookup intranet.corp.example.com` succeeds.
- *Diagnose:* `Get-DnsClientNrptPolicy` shows the rule; `Get-DnsClientNrptRule` shows it is local (in production also check `gpresult /h` for an NRPT GPO).
- *Root cause:* the NRPT is consulted before the interface DNS servers; nslookup bypasses it.
- *Fix:* `Get-DnsClientNrptRule | Where-Object Namespace -eq '.corp.example.com' | Remove-DnsClientNrptRule -Force`; `Clear-DnsClientCache`.

## 12. Final Solution

After the hunt the environment equals the baseline built by
[Initialize-DnsHuntBaseline.ps1](scripts/Initialize-DnsHuntBaseline.ps1): one A record for `app01`; aging 7/7 days with DC01 as the
only scavenging server and scavenging enabled; DC forwarders with root-hint fallback and SRV-DNS01 resolving via root hints; trust anchor
matching the current KSK of `secure.example.net`; forest-replicated conditional forwarders for `partner.example.org` and
`secure.example.net`; no NRPT rule on CL01. [Get-DnsHealthReport.ps1](scripts/Get-DnsHealthReport.ps1) reports `OK` on every row.

## 13. Lessons Learned

- Start with a per-server query matrix: the *pattern* of failures (one server, all servers, client only) halves the search space immediately.
- `nslookup` and `Resolve-DnsName` take different paths; a difference between them points to the client (NRPT, hosts, cache).
- Static records never scavenge, and scavenging bound to a list of servers silently stops when those servers are retired.
- Forwarding chains need one end that can iterate (root hints) — never let two resolvers forward to each other.
- Re-signing a zone is a key rollover; every validating resolver with a manual trust anchor breaks unless anchors are updated or RFC 5011 rollover is used.
- Conditional forwarders created without `-ReplicationScope` exist on one server only — always check every DC.
- Clear both server and client caches after each fix, or yesterday's negative answers will mislead you.

References: Microsoft Learn — [Troubleshooting DNS servers](https://learn.microsoft.com/troubleshoot/windows-server/networking/troubleshoot-dns-server),
[DNSSEC key management](https://learn.microsoft.com/windows-server/networking/dns/dnssec-overview), [Resolve-DnsName](https://learn.microsoft.com/powershell/module/dnsclient/resolve-dnsname).

## 14. Cleanup and Reset

1. **Revert checkpoints** `pre-lab-03-01-03` on SRV-DNS01 and CL01. Revert DC01 and DC02 **together** (both DCs of the lab forest),
   never one alone, to avoid a USN rollback:
   `'DC01','DC02','SRV-DNS01','CL01' | ForEach-Object { Restore-VMCheckpoint -VMName $_ -Name 'pre-lab-03-01-03' -Confirm:$false }`.
2. **Without checkpoints:** apply every fix in section 11, then remove the lab data on DC01:
   `Remove-DnsServerResourceRecord -ZoneName corp.example.com -RRType A -Name app01 -Force`, the `ws-old-*` records,
   `Remove-DnsServerZone partner.example.org -Force`, `Remove-DnsServerZone secure.example.net -Force`,
   `Remove-DnsServerTrustAnchor -Name secure.example.net -Force`. On SRV-DNS01 remove `secure.example.net` and delete `C:\LabKeys`.
   Disable debug logging (`Set-DnsServerDiagnostics -All $false`) and the analytic log (`wevtutil sl Microsoft-Windows-DNSServer/Analytical /e:false`).
3. **Client:** `Clear-DnsClientCache`; confirm `Get-DnsClientNrptRule` is empty.
4. **Emulator project.** GNS3: delete the project in `python3 tools/gns3_launcher.py` or rebuild with
   `python3 tools/gns3_lab.py build <lab-dir> --server http://<gns3>:80 --replace`. CML: stop, wipe and delete the lab.
