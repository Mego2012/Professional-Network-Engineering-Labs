# Lab 03-01-04 — DNSSEC End to End: Explicit Keys, NSEC3, Trust Anchors on a Validating Resolver and NRPT Enforcement on Clients

| Item | Value |
|---|---|
| Lab ID | `win-lab-03-01-04-dnssec-signing-validation-nrpt` |
| Track / Module | Windows Server — [03-01 DNS Server](../../README.md) |
| Level | Intermediate (lab.yaml `level: intermediate`) — full DNSSEC chain plus four layered faults |
| Difficulty | Advanced |
| Estimated time | 150 minutes |
| Platforms | Hyper-V, VMware Workstation, VirtualBox, GNS3 (via tools/gns3_lab.py, self-built Windows images) |
| Requirements | Windows Server 2022/2025 evaluation ×3, Windows 11 Enterprise evaluation; forest `corp.example.com` with AD DNS on DC01/DC02 |
| Exam mapping | Modern AZ-802 4.1.f DNSSEC — confirm on learn.microsoft.com |
| Scope | Modern — Windows Server 2022/2025 DNS |
| Validation status | Static review — not executed by the authors; outputs are representative |

## 1. Objective

- Sign an AD-integrated zone with **explicit** KSK and ZSK parameters, **NSEC3** and **RFC 5011** automated rollover; identify the **Key Master**.
- Understand where trust anchors live: distributed automatically to AD DNS servers, imported manually on a non-AD resolver.
- Make a Windows DNS server a **validating resolver** and prove validation (`AD` flag, SERVFAIL on bogus data).
- Enforce validation on clients with **NRPT** (`DnsSecValidationRequired`), and know that Windows clients are non-validating stubs.
- Diagnose four faults that mask each other.

## 2. Scenario

An audit found that the signed zone `corp.example.com` gives no protection: branch clients use a workgroup resolver
that does not validate, and no client requires validation. You implement end-to-end DNSSEC for the branch, then a
colleague's "maintenance" breaks it in four places at once.

## 3. Required Devices

| Device | Role | Image | vCPU / RAM | Qty |
|---|---|---|---|---|
| DC01 | DC, AD DNS, Key Master | Windows Server 2022/2025 | 2 / 4 GB | 1 |
| DC02 | DC, AD DNS | Windows Server 2022/2025 | 2 / 2 GB | 1 |
| SRV-DNS01 | Workgroup validating resolver | Windows Server 2022/2025 | 2 / 2 GB | 1 |
| CL01 | Domain client, DNS server 10.0.100.12 | Windows 11 Enterprise + RSAT DNS | 2 / 4 GB | 1 |

## 4. Topology

```mermaid
flowchart LR
    CL["CL01 10.0.100.50<br/>NRPT .corp.example.com<br/>DnsSecValidationRequired"]
    R["SRV-DNS01 10.0.100.12<br/>validating resolver<br/>trust anchor (manual)"]
    D1["DC01 10.0.100.10<br/>Key Master, signs corp.example.com<br/>KSK RSA 2048 / ZSK RSA 1024 / NSEC3"]
    D2["DC02 10.0.100.11<br/>AD DNS, trust anchor (distributed)"]
    CL -- "query, DO bit; expects AD bit" --> R
    R -- "conditional forwarder" --> D1
    D1 <-- "AD replication: signed zone + trust anchors" --> D2
```

## 5. IP Addressing Table

| Device | IPv4 | DNS client settings |
|---|---|---|
| DC01 | 10.0.100.10/24 | 10.0.100.11, 127.0.0.1 |
| DC02 | 10.0.100.11/24 | 10.0.100.10, 127.0.0.1 |
| SRV-DNS01 | 10.0.100.12/24 | 127.0.0.1 |
| CL01 | 10.0.100.50/24 | 10.0.100.12 |

## 6. VLAN Table

| VLAN | Subnet | Notes |
|---|---|---|
| 100 | 10.0.100.0/24 | Single server/client segment |

## 7. Configuration Files

| Script | Run on | Purpose |
|---|---|---|
| [scripts/Initialize-DnssecLab.ps1](scripts/Initialize-DnssecLab.ps1) | DC01 (`-Role Signer`), SRV-DNS01 (`-Role Resolver`), CL01 (`-Role Client`) | Baseline |
| [scripts/Invoke-DnssecFaults.ps1](scripts/Invoke-DnssecFaults.ps1) | CL01 | Injects faults 1–4 (do not read before solving) |

## 8. Implementation Steps

**Task 1 — Sign (DC01).** If the zone is already signed from the fundamentals lab, unsign it first (`Invoke-DnsServerZoneUnsign -ZoneName corp.example.com -Force`).

```powershell
.\Initialize-DnssecLab.ps1 -Role Signer -WhatIf
.\Initialize-DnssecLab.ps1 -Role Signer
Get-DnsServerDnsSecZoneSetting -ZoneName corp.example.com | Format-List KeyMasterServer, DenialOfExistence, DistributeTrustAnchor, IsKeyMasterServer
Get-DnsServerResourceRecord -ZoneName corp.example.com -RRType DnsKey
```

Answer: which server is Key Master, why NSEC3 with 0 iterations and no salt is current practice, what
`DistributeTrustAnchor DnsKey` does.

**Task 2 — Trust anchors in AD.** On DC02: `Get-DnsServerTrustAnchor -Name corp.example.com` (after replication). Note the
`TrustAnchors` zone in DNS Manager. These servers are authoritative for the zone — they serve, not validate, it.

**Task 3 — Validating resolver (SRV-DNS01).**

```powershell
.\Initialize-DnssecLab.ps1 -Role Resolver
Resolve-DnsName dc01.corp.example.com -Server 127.0.0.1 -DnssecOk | Format-Table Name, Type, Section
```

The answer includes an `RRSIG`. Run the same query from CL01 with `-Server 10.0.100.12 -DnssecOk`.

**Task 4 — Client enforcement (CL01).**

```powershell
.\Initialize-DnssecLab.ps1 -Role Client
Resolve-DnsName dc01.corp.example.com
Get-DnsClientNrptPolicy
```

In production deploy the rule with GPO (*Computer Configuration → Policies → Windows Settings → Name Resolution Policy*).

**Task 5 — Prove failure modes.** On SRV-DNS01 temporarily remove the trust anchor and re-add it with random data; CL01 must
now fail (SERVFAIL). Restore with `-Role Resolver`.

**Task 6 — Faults.** SRV-DNS01 is in a workgroup, so on CL01 first allow it for WinRM: `Set-Item WSMan:\localhost\Client\TrustedHosts -Value SRV-DNS01 -Concatenate`. Checkpoint all VMs, run `.\Invoke-DnssecFaults.ps1` on CL01 and force AD replication
(`repadmin /syncall /AdeP`). Ticket: *"Security re-test: DNSSEC enforcement for corp.example.com fails the audit again."*

## 9. Verification

| # | Criterion | Measure |
|---|---|---|
| 1 | Zone signed, KSK RSA/SHA-256 2048, ZSK 1024, NSEC3, RFC 5011 on | `Get-DnsServerSigningKey`, `Get-DnsServerDnsSecZoneSetting` |
| 2 | DC02 holds a distributed trust anchor for the zone | `Get-DnsServerTrustAnchor -ComputerName DC02` |
| 3 | SRV-DNS01 validates: `EnableDnsSec True`, trust anchor matches DC01's current KSK | `Get-DnsServerSetting -All`; compare key data |
| 4 | CL01 NRPT rule `.corp.example.com` with validation required; `Resolve-DnsName dc01.corp.example.com` succeeds | `Get-DnsClientNrptPolicy` |
| 5 | Negative test: a bogus trust anchor on SRV-DNS01 makes CL01 fail; restoring fixes it | Task 5 |

## 10. Expected Output

Representative output.

```text
PS CL01> Resolve-DnsName dc01.corp.example.com -Server 10.0.100.12 -DnssecOk
Name                    Type   TTL   Section    IPAddress
----                    ----   ---   -------    ---------
dc01.corp.example.com   A      3600  Answer     10.0.100.10
Name        : dc01.corp.example.com
QueryType   : RRSIG
TypeCovered : A
Algorithm   : 8
Signer      : corp.example.com

PS CL01> Get-DnsClientNrptPolicy | ft Namespace, DnsSecValidationRequired
Namespace          DnsSecValidationRequired
---------          ------------------------
.corp.example.com  True

PS CL01> Resolve-DnsName dc01.corp.example.com      # with a bogus trust anchor on SRV-DNS01
Resolve-DnsName : dc01.corp.example.com : DNS server failure
```

## 11. Troubleshooting Scenarios

The faults mask each other: fix them in the order the evidence reveals them.

<details><summary>Fault 3 — enforcement rule on the wrong namespace (seen first)</summary>

Names resolve fine, which is the problem: `Get-DnsClientNrptPolicy` shows the rule for `.corp.example.net`, so nothing requires validation for `.corp.example.com`. Recreate the rule for `.corp.example.com`. Afterwards CL01 fails — revealing fault 2.

</details>

<details><summary>Fault 2 — resolver no longer validates</summary>

With the rule fixed, CL01 gets "DNS server failure"/unsecure-response errors because SRV-DNS01 returns answers without the AD bit. `Get-DnsServerSetting -All | fl EnableDnsSec` on SRV-DNS01 is False. Set it True and restart DNS. Now SRV-DNS01 itself returns SERVFAIL — revealing faults 1 and 4.

</details>

<details><summary>Fault 4 — zone unsigned on the Key Master</summary>

`Resolve-DnsName corp.example.com -Type DNSKEY -Server 10.0.100.10` returns no DNSKEY; `Get-DnsServerZone corp.example.com | fl IsSigned` is False. A validator that has a trust anchor for the zone treats unsigned answers as bogus. Re-sign on DC01 (`-Role Signer`) and let AD replicate. If new keys were generated, the trust anchor on SRV-DNS01 is outdated as well.

</details>

<details><summary>Fault 1 — wrong trust anchor on the resolver</summary>

The trust anchor on SRV-DNS01 does not match any DNSKEY of the zone (compare its Base64 data or key tag with `Resolve-DnsName -Type DNSKEY` from DC01). Replace it with the current KSK (`-Role Resolver` re-imports it). Long term: when the resolver is outside AD, plan KSK rollovers with RFC 5011 or update static anchors as part of the change.

</details>

## 12. Final Solution

DC01: corp.example.com signed (KSK RSA/SHA-256 2048, ZSK 1024, NSEC3 0 iterations, RFC 5011, trust anchors distributed
to AD DNS). SRV-DNS01: conditional forwarder to DC01, `EnableDnsSec True`, trust anchor = current KSK. CL01: NRPT
`.corp.example.com` with `DnsSecValidationRequired`.

## 13. Lessons Learned

- Signing protects nothing until someone validates; validation protects clients only if they require it.
- AD distributes trust anchors to AD DNS servers; non-AD resolvers need a managed anchor and a rollover plan.
- A wrong NRPT namespace fails *open* — test enforcement with a negative test, not only with a successful lookup.
- An unsigned zone behind an existing trust anchor is bogus, not "insecure".

## 14. Cleanup and Reset

1. Revert all VMs to the checkpoint from Task 6, or fix the faults (section 12).
2. To return to the fundamentals baseline: `Remove-DnsClientNrptRule` on CL01, remove the trust anchor and conditional forwarder on SRV-DNS01, and either keep or unsign the zone on DC01 (`Invoke-DnsServerZoneUnsign`).
