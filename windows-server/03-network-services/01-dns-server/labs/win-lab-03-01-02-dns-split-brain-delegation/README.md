# Lab 03-01-02 — Split-Brain DNS with Policies, Child-Zone Delegation and Transfer Security

| Item | Value |
|---|---|
| Lab ID | `win-lab-03-01-02-dns-split-brain-delegation` |
| Track / Module | Windows Server — [03-01 DNS Server](../../README.md) |
| Level | 2 Intermediate (lab.yaml `level: intermediate`) — real-world edge DNS design and integration with AD DNS |
| Difficulty | Advanced |
| Estimated time | 150 minutes |
| Platforms | GNS3 (via tools/gns3_lab.py), CML, Hyper-V, VMware Workstation, VirtualBox |
| Requirements | Windows Server 2022/2025 evaluation (180-day, free) x2; Windows 11 Enterprise evaluation (90-day, free); Ubuntu Server 24.04 (free); any hypervisor — 4 VMs + 2 unmanaged switches, details in section 3 |
| Exam mapping | Modern: AZ-802 networking — DNS zones, conditional forwarding, DNS policies (confirm on learn.microsoft.com); Legacy: MCSA 70-741 "Implement advanced DNS solutions" |
| Scope | Modern — Windows Server 2022/2025 |
| Validation status | Static review — not executed on an emulator |

## 1. Objective

- Delegate the child zone `branch.corp.example.com` from the AD-integrated parent to a non-DC DNS server, with correct NS and glue records, and prove the referral with a non-recursive query.
- Make the parent DC a secondary for the child zone and lock the transfer down with an IP allow-list, NOTIFY and a server-level **zone transfer policy** that ignores requests arriving on the DMZ interface.
- Publish `portal.example.net` from one dual-homed server as a **split-brain** zone: the default zone scope holds public (RFC 5737) answers, the `internal` zone scope holds private answers, selected by the receiving interface.
- Disable recursion for the Internet side with **recursion scopes**, so the edge server is not an open resolver, while LAN clients still recurse.
- Block a malicious domain with a query resolution policy and enable Response Rate Limiting (RRL) with an exception list.
- Connect the corporate DNS to the edge server with a forest-wide conditional forwarder and explain which source IP the policy sees.

## 2. Scenario

Corp Example publishes a customer portal (`www.portal.example.net`, `api.portal.example.net`).
Customers on the Internet must reach the public load-balancer addresses in 203.0.113.0/24;
staff on the LAN must reach the same names on the internal web farm in 10.0.100.0/24 without
hair-pinning through the firewall. Management wants a single DNS server for both views
(SRV-DNS02, one NIC in the LAN, one in the DMZ), and the security team insists that it must
not resolve arbitrary Internet names for outsiders, must not hand its zones to anyone but DC01
and must survive a simple reflection/amplification flood.

At the same time the new branch office team will run its own DNS for
`branch.corp.example.com` on SRV-DNS02. The parent zone on DC01 must delegate to it and keep a
read-only copy so that HQ still resolves branch names when the branch server is down.

## 3. Required Devices

| Device | Role | OS / image | vCPU / RAM | Qty |
|---|---|---|---|---|
| DC01 | Forest root DC, AD-integrated `corp.example.com`, delegation, secondary for the child | Windows Server 2022/2025 (Desktop Experience) | 2 / 4 GB | 1 |
| SRV-DNS02 | Workgroup edge DNS: split-brain `portal.example.net`, primary `branch.corp.example.com` | Windows Server 2022/2025 (Server Core is fine), **two vNICs** | 2 / 2 GB | 1 |
| CL01 | Domain-joined client on the LAN | Windows 11 Pro/Enterprise | 2 / 4 GB | 1 |
| EXT01 | Internet test client with `dig` | Ubuntu Server 24.04 LTS | 1 / 1 GB | 1 |
| LAB-INT / LAB-DMZ | Isolated segments (Hyper-V private switch, VMware LAN segment, VirtualBox internal network, GNS3/CML unmanaged switch) | — | — | 2 |

Prerequisites: DC01 is a domain controller for `corp.example.com` (lab
[03-01](../win-lab-03-01-dns-zones-dnssec/README.md) or
[AD DS deployment](../../../../02-active-directory/01-adds-deployment/README.md)); CL01 is joined.
SRV-DNS02 stays in a workgroup on purpose — an edge DNS server should not be a domain member.

**Requirements (lab.yaml `requirements`):**

- Windows Server 2022 or 2025 evaluation (180-day, free from the Microsoft Evaluation Center) or licensed media, 2 VMs
- Windows 11 Enterprise evaluation (90-day, free) or Windows 11 Pro/Enterprise licence
- Ubuntu Server 24.04 LTS (free) with the `bind9-dnsutils` package (`dig`)
- Hypervisor: Hyper-V, VMware Workstation, VirtualBox (free) or GNS3/CML with self-built Windows QEMU images

Four VMs plus two unmanaged switches fit the CML-Free node limit as computed by `tools/cml_lab.py`. No Cisco image is needed.

## 4. Topology

```mermaid
flowchart LR
    subgraph INT["LAB-INT — 10.0.100.0/24"]
        DC01["DC01<br/>Ethernet 10.0.100.10/24<br/>corp.example.com (AD)<br/>branch.corp.example.com (secondary)"]
        CL01["CL01<br/>Ethernet 10.0.100.50/24<br/>DNS 10.0.100.10"]
    end
    subgraph DMZ["LAB-DMZ — 203.0.113.0/24 (simulated Internet)"]
        EXT01["EXT01 (Ubuntu)<br/>eth0 203.0.113.50/24<br/>dig @203.0.113.53"]
    end
    DNS02["SRV-DNS02<br/>Internal 10.0.100.13/24<br/>DMZ 203.0.113.53/24<br/>portal.example.net (2 scopes)<br/>branch.corp.example.com (primary)"]
    CL01 -- "UDP/TCP 53" --> DC01
    DC01 -- "conditional forwarder portal.example.net<br/>delegation branch → 10.0.100.13<br/>IXFR TCP 53 + NOTIFY" --> DNS02
    DNS02 ---|"Internal NIC"| INT
    DNS02 ---|"DMZ NIC"| DMZ
    EXT01 -- "UDP/TCP 53 to 203.0.113.53" --> DNS02
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | DNS servers | Description |
|---|---|---|---|---|---|
| DC01 | Ethernet | 10.0.100.10/24 | 10.0.100.1 (optional) | 127.0.0.1, 10.0.100.10 | DC + DNS |
| SRV-DNS02 | Internal | 10.0.100.13/24 | none | 127.0.0.1 | LAN listener — internal view, recursion allowed |
| SRV-DNS02 | DMZ | 203.0.113.53/24 | 203.0.113.1 (not present, optional) | — | Internet listener — public view, no recursion |
| CL01 | Ethernet | 10.0.100.50/24 | 10.0.100.1 | 10.0.100.10 | Staff client |
| EXT01 | eth0 | 203.0.113.50/24 | none | 203.0.113.53 | Internet test client |

DNS records published by this lab:

| Name | Default scope (public) | `internal` scope | Notes |
|---|---|---|---|
| `www.portal.example.net` | 203.0.113.80 | 10.0.100.80 | Web front end |
| `api.portal.example.net` | 203.0.113.81 | 10.0.100.81 | API gateway |
| `fs01.branch.corp.example.com` | 10.1.100.40 | — | Branch file server (child zone, no scopes) |
| `srv-dns02.corp.example.com` | 10.0.100.13 | — | Glue/host record in the parent zone |

> SRV-DNS02 must not register its DMZ address in any internal zone. On the DMZ NIC clear
> *Register this connection's addresses in DNS* (`Set-DnsClient -InterfaceAlias DMZ -RegisterThisConnectionsAddress $false`).

## 6. VLAN Table

| Segment | Hyper-V switch type | VLAN ID | Subnet | VMs |
|---|---|---|---|---|
| LAB-INT | Private | 100 (access, optional) | 10.0.100.0/24 | DC01, SRV-DNS02 (Internal), CL01 |
| LAB-DMZ | Private | none | 203.0.113.0/24 | SRV-DNS02 (DMZ), EXT01 |

No 802.1Q trunking is involved: each vNIC is an access port on an isolated segment. In GNS3/CML the two
segments are unmanaged switches generated from lab.yaml.

## 7. Configuration Files

| Script | Run on | Purpose |
|---|---|---|
| [scripts/Initialize-EdgeDnsServer.ps1](scripts/Initialize-EdgeDnsServer.ps1) | SRV-DNS02 | DNS role, child zone, split-brain zone scopes, recursion scopes, block policy, transfer policy, RRL |
| [scripts/Set-CorpDnsDelegation.ps1](scripts/Set-CorpDnsDelegation.ps1) | DC01 | Glue record, delegation, conditional forwarder, secondary zone for the child |
| [scripts/Test-SplitBrainDns.ps1](scripts/Test-SplitBrainDns.ps1) | CL01 or DC01 | Internal-view, delegation and transfer checks |
| [scripts/test-external-view.sh](scripts/test-external-view.sh) | EXT01 | Public view, recursion refused, AXFR refused, blocked domain |

Machine-readable topology: [lab.yaml](lab.yaml).

## 8. Implementation Steps

**Task 1 — Network and base settings.**

```powershell
# Hyper-V host
New-VMSwitch -Name LAB-INT -SwitchType Private
New-VMSwitch -Name LAB-DMZ -SwitchType Private
Add-VMNetworkAdapter -VMName SRV-DNS02 -SwitchName LAB-DMZ -Name DMZ
# SRV-DNS02 (rename the adapters to match the table first)
Rename-NetAdapter -Name 'Ethernet' -NewName 'Internal'; Rename-NetAdapter -Name 'Ethernet 2' -NewName 'DMZ'
New-NetIPAddress -InterfaceAlias Internal -IPAddress 10.0.100.13 -PrefixLength 24
New-NetIPAddress -InterfaceAlias DMZ -IPAddress 203.0.113.53 -PrefixLength 24
Set-DnsClient -InterfaceAlias DMZ -RegisterThisConnectionsAddress $false
```

On EXT01: `sudo ip addr add 203.0.113.50/24 dev eth0` (or netplan) and `sudo apt install bind9-dnsutils`.

**Task 2 — Build the edge server (SRV-DNS02).**

```powershell
.\Initialize-EdgeDnsServer.ps1 -InternalAddress 10.0.100.13 -DmzAddress 203.0.113.53 -SecondaryServer 10.0.100.10 -WhatIf
.\Initialize-EdgeDnsServer.ps1 -InternalAddress 10.0.100.13 -DmzAddress 203.0.113.53 -SecondaryServer 10.0.100.10
```

What it configures, in order (order matters, see the notes):

1. Installs the DNS role and creates the file-backed primary `branch.corp.example.com` with the record `fs01`.
   It replaces the auto-generated NS record (the workgroup host name) with `srv-dns02.corp.example.com`,
   the name the parent will delegate to — otherwise the delegation is *lame*.
2. Allows transfers of the child zone only to 10.0.100.10 and sends NOTIFY to it.
3. Creates `portal.example.net` with the **public** records in the default scope, then the zone scope
   `internal` with the private records.
4. Adds the query resolution policy `SplitBrainZonePolicy` (`-ServerInterfaceIP 'EQ,10.0.100.13'` → scope `internal`).
   Queries arriving on the DMZ address match no policy and get the default (public) scope.
5. Turns recursion off in the default recursion scope (`.`), creates `InternalRecursionScope` with recursion on and the
   policy `SplitBrainRecursionPolicy -ApplyOnRecursion` for the internal interface.
6. Adds a server-level zone transfer policy `DenyDmzTransfers` (`-Action IGNORE`, DMZ interface).
7. Adds `BlockMalwareDomain` (`-Action IGNORE -FQDN 'EQ,*.malware.example'`) with processing order 1.
8. Enables RRL in `LogOnly` mode with the internal subnet in an exception list. Switch to `Enable` after a day of
   logging in production; the script does it with `-EnforceRrl`.

**Task 3 — Delegate and integrate on DC01.** Run first with only the delegation, test, then add the secondary:

```powershell
.\Set-CorpDnsDelegation.ps1 -ChildServer 10.0.100.13 -SkipSecondary -WhatIf
.\Set-CorpDnsDelegation.ps1 -ChildServer 10.0.100.13 -SkipSecondary
Resolve-DnsName fs01.branch.corp.example.com -Server 10.0.100.10 -NoRecursion   # referral: NS in Authority section
Resolve-DnsName fs01.branch.corp.example.com -Server 10.0.100.10                # recursive: answer 10.1.100.40
.\Set-CorpDnsDelegation.ps1 -ChildServer 10.0.100.13
```

The second run adds the secondary zone `branch.corp.example.com` on DC01. From now on DC01 answers the child
zone **authoritatively** (aa flag) from its copy; the delegation stays in the parent zone for every other server
that resolves through the AD zone (for example a second DC, or clients of the DNS policy tests).
It also adds a forest-replicated conditional forwarder `portal.example.net → 10.0.100.13`.

**Task 4 — Think about the source address.** CL01 asks DC01, DC01 forwards to 10.0.100.13. The edge
server therefore sees the query arriving on its **internal** interface from 10.0.100.10 — the policy matches
on the interface (or would see DC01's IP if you used `-ClientSubnet`), never on CL01's address.
Write down what would break if you used `-ClientSubnet 'EQ,Clients'` with only 10.0.10.0/24 in the subnet.

**Task 5 — Run the tests.**

```powershell
# CL01
.\Test-SplitBrainDns.ps1 -CorpDnsServer 10.0.100.10 -EdgeInternal 10.0.100.13 -EdgeDmz 203.0.113.53
```

```bash
# EXT01
bash test-external-view.sh 203.0.113.53
```

## 9. Verification

| Check | Command | Proves |
|---|---|---|
| Delegation exists | `Get-DnsServerZoneDelegation -Name corp.example.com -ChildZoneName branch` (DC01) | NS `srv-dns02.corp.example.com`, glue 10.0.100.13 |
| Referral is correct | `Resolve-DnsName fs01.branch.corp.example.com -Server 10.0.100.13 -NoRecursion` | Child answers authoritatively (aa) |
| Secondary current | `Get-DnsServerZone branch.corp.example.com` on DC01 vs `Resolve-DnsName branch.corp.example.com -Type SOA -Server 10.0.100.13` | Same serial |
| Internal view | `Resolve-DnsName www.portal.example.net` on CL01 | 10.0.100.80 |
| Public view | `dig +short www.portal.example.net @203.0.113.53` on EXT01 | 203.0.113.80 |
| Not an open resolver | `dig www.example.org @203.0.113.53` on EXT01 | `status: REFUSED` and flag `ra` absent |
| Transfers locked | `dig axfr branch.corp.example.com @203.0.113.53` on EXT01 | `Transfer failed` / timeout (IGNORE) |
| Block policy | `Resolve-DnsName test.malware.example -Server 10.0.100.13` | Timeout (IGNORE drops the query) |
| Policies | `Get-DnsServerQueryResolutionPolicy -ZoneName portal.example.net`; `Get-DnsServerQueryResolutionPolicy` (server level) | Enabled, processing orders as designed |
| RRL | `Get-DnsServerResponseRateLimiting` | Mode `LogOnly` (or `Enable`) |

## 10. Expected Output

Representative output; serials and TTLs will differ.

```text
PS C:\> Get-DnsServerZoneDelegation -Name corp.example.com -ChildZoneName branch

ZoneName              ChildZoneName                  NameServer                   IPAddress
--------              -------------                  ----------                   ---------
corp.example.com      branch.corp.example.com        srv-dns02.corp.example.com.  10.0.100.13
```

```text
PS C:\> Resolve-DnsName www.portal.example.net           # CL01, via DC01 -> edge internal NIC

Name                         Type   TTL   Section    IPAddress
----                         ----   ---   -------    ---------
www.portal.example.net       A      3600  Answer     10.0.100.80
```

```text
user@EXT01:~$ dig www.portal.example.net @203.0.113.53 +noall +answer +comments
;; ->>HEADER<<- opcode: QUERY, status: NOERROR, id: 4711
;; flags: qr aa rd; QUERY: 1, ANSWER: 1, AUTHORITY: 0, ADDITIONAL: 1
www.portal.example.net. 3600    IN      A       203.0.113.80

user@EXT01:~$ dig www.example.org @203.0.113.53 +noall +comments
;; ->>HEADER<<- opcode: QUERY, status: REFUSED, id: 1312
;; flags: qr rd; QUERY: 1, ANSWER: 0, AUTHORITY: 0, ADDITIONAL: 1
;; WARNING: recursion requested but not available
```

```text
PS C:\> Get-DnsServerQueryResolutionPolicy | Format-Table Name,ProcessingOrder,IsEnabled,Action

Name                       ProcessingOrder IsEnabled Action
----                       --------------- --------- ------
BlockMalwareDomain         1               True      Ignore
SplitBrainRecursionPolicy  2               True      Allow
```

## 11. Troubleshooting Scenarios

**Fault A — Lame delegation (NS name does not match the child zone)**

- *Break it:* on SRV-DNS02 delete the NS record `srv-dns02.corp.example.com` in `branch.corp.example.com` and let the
  zone keep only the workgroup name: `Remove-DnsServerResourceRecord -ZoneName branch.corp.example.com -RRType NS -Name '@' -RecordData 'srv-dns02.corp.example.com.' -Force`
  and `Add-DnsServerResourceRecord -ZoneName branch.corp.example.com -NS -Name '@' -NameServer 'SRV-DNS02.'`.
  On DC01 remove the secondary zone so DC01 must follow the delegation.
- *Symptoms:* branch names resolve intermittently or only after long delays; `dcdiag /test:dns` on DC01 reports delegation errors.
- *Diagnose:* `Resolve-DnsName branch.corp.example.com -Type NS -Server 10.0.100.13` returns a name that does not exist in
  any zone; compare with `Get-DnsServerZoneDelegation`. `Resolve-DnsName SRV-DNS02 -Server 10.0.100.10` fails.
- *Root cause:* the parent delegates to one name but the child advertises an unresolvable NS. Resolvers that re-query the
  child's NS set (and secondary zones that use it for NOTIFY) fail.
- *Fix:* restore the NS record with the resolvable FQDN (Initialize-EdgeDnsServer.ps1 step 1) and keep parent NS, glue A record and
  child NS identical.

**Fault B — Split-brain policy bound to the wrong interface (internal users hair-pin)**

- *Break it:* `Set-DnsServerQueryResolutionPolicy -Name SplitBrainZonePolicy -ZoneName portal.example.net -ServerInterfaceIP 'EQ,10.0.100.31'`
  (if `Set-` does not accept the criterion on your build, remove and re-add the policy with the wrong IP).
- *Symptoms:* CL01 resolves `www.portal.example.net` to 203.0.113.80; staff traffic goes to the firewall and is dropped.
- *Diagnose:* `Get-DnsServerQueryResolutionPolicy -ZoneName portal.example.net | Select-Object -ExpandProperty Criteria`;
  `Resolve-DnsName www.portal.example.net -Server 10.0.100.13` returns the public IP; enable the
  *Microsoft-Windows-DNSServer/Analytical* log and look at the `PolicyName` field (empty = no policy matched).
- *Root cause:* no criterion matches, so the server falls back to the default zone scope, which holds the public data.
- *Fix:* `-ServerInterfaceIP 'EQ,10.0.100.13'`; then `Clear-DnsServerCache -Force` on DC01 (it cached the wrong answer for the TTL).

**Fault C — Open resolver on the DMZ**

- *Break it:* `Set-DnsServerRecursionScope -Name . -EnableRecursion $true`.
- *Symptoms:* `dig www.example.org @203.0.113.53` from EXT01 no longer returns REFUSED; the `ra` flag is set; in production
  the server would join reflection/amplification attacks.
- *Diagnose:* `Get-DnsServerRecursionScope` shows `.` with `EnableRecursion True`; `Get-DnsServerQueryResolutionPolicy`
  shows the recursion policy is present but irrelevant because the default already allows recursion.
- *Fix:* `Set-DnsServerRecursionScope -Name . -EnableRecursion $false`. The default scope must be the restrictive one.

**Fault D — Zone transfer to DC01 refused after a "hardening" change**

- *Break it:* `Remove-DnsServerZoneTransferPolicy -Name DenyDmzTransfers -Force` and add
  `Add-DnsServerZoneTransferPolicy -Name DenyAllTransfers -Action IGNORE -TransportProtocol 'EQ,TCP'`.
- *Symptoms:* the secondary on DC01 keeps the old serial; `Start-DnsServerZoneTransfer -Name branch.corp.example.com -FullTransfer`
  logs zone transfer failure events in the DNS Server log; after the SOA expire interval DC01 stops answering for the zone.
- *Diagnose:* `Get-DnsServerZoneTransferPolicy`; compare SOA serials; the zone's own ACL (`Get-DnsServerZone branch.corp.example.com | fl SecureSecondaries,SecondaryServers`) is still correct, which points to a policy.
- *Root cause:* zone transfer policies are evaluated **before** the zone's SecureSecondaries list. An IGNORE policy that matches all
  TCP traffic drops every AXFR/IXFR, including the legitimate one.
- *Fix:* remove the broad policy and restore the interface-scoped one (`-ServerInterfaceIP 'EQ,203.0.113.53'`).

## 12. Final Solution

- **SRV-DNS02** ([Initialize-EdgeDnsServer.ps1](scripts/Initialize-EdgeDnsServer.ps1)): primary `branch.corp.example.com`
  (NS `srv-dns02.corp.example.com`, transfers and NOTIFY only to 10.0.100.10); `portal.example.net` with default (public) and
  `internal` scopes; policies `SplitBrainZonePolicy` (zone), `SplitBrainRecursionPolicy`, `BlockMalwareDomain` (server);
  recursion scope `.` disabled, `InternalRecursionScope` enabled; zone transfer policy `DenyDmzTransfers`; RRL with
  `InternalNet` exception.
- **DC01** ([Set-CorpDnsDelegation.ps1](scripts/Set-CorpDnsDelegation.ps1)): host record `srv-dns02`, delegation
  `branch` → `srv-dns02.corp.example.com`/10.0.100.13, secondary zone `branch.corp.example.com`, forest-wide conditional forwarder
  `portal.example.net` → 10.0.100.13.
- **CL01/EXT01:** [Test-SplitBrainDns.ps1](scripts/Test-SplitBrainDns.ps1) and [test-external-view.sh](scripts/test-external-view.sh) pass.

## 13. Lessons Learned

- A delegation has three parts that must agree: NS in the parent, glue A in the parent, NS in the child. Any mismatch is a lame delegation.
- A parent that also hosts a secondary of the child answers from its copy; the delegation still matters for every other resolver.
- Split-brain with policies is per server and per interface. Policies see the address of whoever sends the query — usually
  a forwarding DC, not the end client — so prefer `-ServerInterfaceIP` on a dual-homed edge server, or include resolver IPs in client subnets.
- Zone scopes are not transferred: a secondary only receives the default scope. Every server that must give split answers needs its own scopes and policies.
- Make the default recursion scope the restrictive one and grant recursion by policy, never the reverse.
- Zone transfer policies are evaluated before the per-zone ACL — a broad IGNORE silently breaks legitimate secondaries.

References: Microsoft Learn — [Split-brain DNS deployment using DNS policy](https://learn.microsoft.com/windows-server/networking/dns/deploy/split-brain-dns-deployment),
[DNS policies for zone transfer](https://learn.microsoft.com/windows-server/networking/dns/deploy/zone-transfer-policies),
[Response Rate Limiting](https://learn.microsoft.com/windows-server/networking/dns/deploy/rrl).

## 14. Cleanup and Reset

1. **Checkpoints (fastest).** Take `pre-lab-03-01-02` on SRV-DNS02, CL01 and EXT01 before Task 1. DC01 can be reverted only together
   with all other DCs of the lab forest; otherwise clean it up with the commands below.
2. **DC01:** `Remove-DnsServerZone -Name branch.corp.example.com -Force` (secondary),
   `Remove-DnsServerZone -Name portal.example.net -Force` (conditional forwarder),
   `Remove-DnsServerZoneDelegation -Name corp.example.com -ChildZoneName branch -Force`,
   `Remove-DnsServerResourceRecord -ZoneName corp.example.com -RRType A -Name srv-dns02 -Force`, then `Clear-DnsServerCache -Force`.
3. **SRV-DNS02:** remove the policies and scopes before the zones:
   `'BlockMalwareDomain','SplitBrainRecursionPolicy' | ForEach-Object { Remove-DnsServerQueryResolutionPolicy -Name $_ -Force }`,
   `Remove-DnsServerQueryResolutionPolicy -Name SplitBrainZonePolicy -ZoneName portal.example.net -Force`,
   `Remove-DnsServerZoneTransferPolicy -Name DenyDmzTransfers -Force`, `Remove-DnsServerRecursionScope -Name InternalRecursionScope -Force`,
   `Set-DnsServerRecursionScope -Name . -EnableRecursion $true`, `Set-DnsServerResponseRateLimiting -Mode Disable`,
   `Remove-DnsServerZone -Name portal.example.net -Force`, `Remove-DnsServerZone -Name branch.corp.example.com -Force`.
   Or simply revert the checkpoint.
4. **CL01:** `Clear-DnsClientCache`.
5. **Emulator project.** GNS3: delete the project in `python3 tools/gns3_launcher.py` or rebuild with
   `python3 tools/gns3_lab.py build <lab-dir> --server http://<gns3>:80 --replace`. CML: stop, wipe and delete the lab.
   Hyper-V: `Remove-VMSwitch LAB-DMZ` when no other lab needs it.
