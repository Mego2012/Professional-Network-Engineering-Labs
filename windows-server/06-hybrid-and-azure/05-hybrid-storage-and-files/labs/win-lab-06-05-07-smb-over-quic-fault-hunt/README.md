# Lab 06-05-07 — SMB over QUIC Client Access Control and Fault Hunt: Client Certificates, Grant/Block Lists, Renewal and Transport Faults

| Item | Value |
|---|---|
| Lab ID | `win-lab-06-05-07-smb-over-quic-fault-hunt` |
| Track / Module | Windows Server — [06-05 Hybrid Storage and Files](../../README.md) |
| Level | 3 Advanced (lab.yaml `level: advanced`) — access control build, five injected faults, answer key |
| Difficulty | Expert |
| Estimated time | 180 minutes |
| Platforms | Hyper-V, VirtualBox or VMware Workstation (5 VMs) |
| Requirements | Completed lab 06-05-06; Windows Server 2025 x3; Windows 11 Enterprise 24H2 x2 — section 3 |
| Exam mapping | AZ-802 5.2.d (confirm on learn.microsoft.com) |
| Scope | Modern — Windows Server 2025 SMB over QUIC client access control |
| Validation status | Static review — not executed on a hypervisor; outputs are representative |

## 1. Objective

- Restrict SMB over QUIC to company devices with **client access control**: client certificates, client-side certificate mappings and server-side grant/block lists.
- Explain the evaluation order: a **block** entry (SHA256 or issuer) wins over any grant.
- Handle certificate life-cycle events: server certificate renewal, a lost laptop, a reissued client certificate.
- Diagnose five faults with `Get-SmbServerCertificateMapping`, `Get-SmbClientAccessToServer`, `Get-SmbClientCertificateMapping`, SMB server/client configuration and event logs.

### Success criteria (measurable)

| # | Criterion | Evidence |
|---|---|---|
| S1 | CL-REMOTE maps `\\fs.corp.example.com\Data` over QUIC | `Get-SmbMapping` TransportType Quic |
| S2 | CL-REMOTE2 is denied while "lost" and works again after it is "found" | Two time-stamped attempts |
| S3 | A Windows 11 device **without** a client certificate is denied | Attempt from CL-REMOTE with mapping removed |
| S4 | Mapping uses a certificate valid for at least 30 days | `Get-SmbServerCertificateMapping` + `Get-Item Cert:\LocalMachine\My\<thumb>` |
| S5 | All five faults have a root-cause row (symptom, evidence, fix, prevention) | Your notes |

## 2. Scenario

After lab 06-05-06 the security team asks for device-level control: only laptops with a company certificate may reach
the QUIC endpoint, and a lost laptop must be cut off within minutes without touching the others. One quarter later the
server certificate is renewed and several tickets arrive at the same time.

## 3. Required Devices

| Device | Role | Image | vCPU / RAM | Qty |
|---|---|---|---|---|
| DC01 | DC, DNS, `CORP-CA` | Windows Server 2025 evaluation | 2 / 4 GB | 1 |
| SRV-FS01 | `fs.corp.example.com`, QUIC with client access control | Windows Server 2025 evaluation | 2 / 4 GB | 1 |
| R-EDGE | RRAS NAT: UDP/TCP 443 only | Windows Server 2025 evaluation | 1 / 2 GB | 1 |
| CL-REMOTE / CL-REMOTE2 | Field laptops | Windows 11 Enterprise 24H2 evaluation | 2 / 4 GB | 2 |

**Requirements (lab.yaml `requirements`):**

- Starting state: [lab 06-05-06](../win-lab-06-05-06-smb-over-quic-deployment/README.md) complete.
- Windows Server 2025 evaluation x3 and Windows 11 Enterprise 24H2 evaluation x2 (free).
- Hypervisor: Hyper-V, VirtualBox or VMware Workstation.

## 4. Topology

```mermaid
flowchart LR
    C1["CL-REMOTE 198.51.100.50<br/>client cert A"] --> R["R-EDGE 198.51.100.1 / 10.0.100.1<br/>UDP 443 + TCP 443 → .40"]
    C2["CL-REMOTE2 198.51.100.51<br/>client cert B"] --> R
    R --> FS["SRV-FS01 10.0.100.40<br/>mapping fs.corp.example.com<br/>RequireClientAuthentication<br/>grant: SHA256(A), SHA256(B)"]
    FS --- DC["DC01 10.0.100.10 CORP-CA"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway |
|---|---|---|---|
| DC01 | Ethernet | 10.0.100.10/24 | 10.0.100.1 |
| SRV-FS01 | Ethernet | 10.0.100.40/24 | 10.0.100.1 |
| R-EDGE | LAN / INET | 10.0.100.1/24 / 198.51.100.1/24 | — |
| CL-REMOTE | Ethernet | 198.51.100.50/24 | 198.51.100.1 |
| CL-REMOTE2 | Ethernet | 198.51.100.51/24 | 198.51.100.1 |

## 6. VLAN Table

| Segment | Subnet | Members |
|---|---|---|
| LAN-SW | 10.0.100.0/24 | DC01, SRV-FS01, R-EDGE |
| INET-SW | 198.51.100.0/24 | R-EDGE, CL-REMOTE, CL-REMOTE2 |

## 7. Configuration Files

| File | Run on | Purpose |
|---|---|---|
| [scripts/Invoke-LabQuicFault.ps1](scripts/Invoke-LabQuicFault.ps1) | SRV-FS01 (F1, F2, F4), CL-REMOTE (F3), CL-REMOTE2 (F5) | **Answer key** — injects the five faults; `-WhatIf` supported |

## 8. Implementation Steps

### Task 1 — Client certificate template (DC01)

Duplicate **Workstation Authentication** (or *User*) → `SMBQuicClient`; *Client Authentication* EKU; *Subject Name*:
*Supply in the request* (laptops are not domain-joined in this lab); allow export of the **public** part only. Publish
the template. Enrol one certificate per laptop (`certreq` with an INF, or the CA web enrolment) and install it in
*LocalMachine\My* on each laptop with its private key.

### Task 2 — Client-side mapping (each laptop)

```powershell
$thumb = (Get-ChildItem Cert:\LocalMachine\My | Where-Object { $_.EnhancedKeyUsageList.FriendlyName -contains 'Client Authentication' }).Thumbprint
New-SmbClientCertificateMapping -Namespace fs.corp.example.com -Thumbprint $thumb -StoreName My
(Get-Item Cert:\LocalMachine\My\$thumb).GetCertHashString('SHA256')     # send this value to the server admin
```

### Task 3 — Server-side access control (SRV-FS01)

```powershell
Set-SmbServerCertificateMapping -Name fs.corp.example.com -RequireClientAuthentication $true
Grant-SmbClientAccessToServer -Name fs.corp.example.com -IdentifierType SHA256 -Identifier '<SHA256 of CL-REMOTE>'
Grant-SmbClientAccessToServer -Name fs.corp.example.com -IdentifierType SHA256 -Identifier '<SHA256 of CL-REMOTE2>'
Get-SmbClientAccessToServer -Name fs.corp.example.com
```

Test S1 from both laptops, and S3 by removing the client mapping on one laptop temporarily.

### Task 4 — Lost laptop drill

```powershell
Block-SmbClientAccessToServer -Name fs.corp.example.com -IdentifierType SHA256 -Identifier '<SHA256 of CL-REMOTE2>'
# CL-REMOTE2 tries again -> denied (S2, part 1)
Unblock-SmbClientAccessToServer -Name fs.corp.example.com -IdentifierType SHA256 -Identifier '<SHA256 of CL-REMOTE2>'
```

Existing sessions are not necessarily torn down by a new block entry: close them with
`Get-SmbSession | Where-Object ClientComputerName -eq '<address>' | Close-SmbSession -Force`.

### Task 5 — Fault hunt

Partner injects all faults (`-Fault F1,F2,F4` on SRV-FS01, `F3` on CL-REMOTE, `F5` on CL-REMOTE2). Ticket texts:

1. *"Since the certificate renewal nobody outside can connect."*
2. *"Even after IT fixed the certificate, all laptops are still refused."*
3. *"CL-REMOTE: 'access denied' while CL-REMOTE2 works."*
4. *"Internal users fine, every external user times out."*
5. *"CL-REMOTE2 maps the share but `Get-SmbMapping` shows TCP and the connection fails outside the office."*

Evidence sources: `Get-SmbServerCertificateMapping`, `Get-Item Cert:\LocalMachine\My\<thumb> | Select NotAfter`,
`Get-SmbClientAccessToServer`, `Get-SmbServerConfiguration | Select EnableSMBQUIC`, `Get-SmbClientConfiguration`,
`Get-NetUDPEndpoint -LocalPort 443`, logs `Microsoft-Windows-SMBServer/Operational`, `Microsoft-Windows-SMBServer/Security`
and on the client `Microsoft-Windows-SMBClient/Connectivity`.

## 9. Verification

| Check | Command | Expected |
|---|---|---|
| Server mapping | `Get-SmbServerCertificateMapping` | Thumbprint of the CA-issued, valid certificate; client authentication required |
| Access list | `Get-SmbClientAccessToServer -Name fs.corp.example.com` | Two SHA256 *Allow* entries, no issuer block |
| QUIC on | `Get-SmbServerConfiguration`, `Get-SmbClientConfiguration` | `EnableSMBQUIC True` on server and both clients |
| Client mapping | `Get-SmbClientCertificateMapping` on each laptop | `fs.corp.example.com` → its certificate |
| S1–S5 | Section 1 table | All met |

## 10. Expected Output

```text
PS> Get-SmbClientAccessToServer -Name fs.corp.example.com
Name                 IdentifierType Identifier                                                        Access
----                 -------------- ----------                                                        ------
fs.corp.example.com  SHA256         9F2C...E01A                                                       Allow
fs.corp.example.com  SHA256         41B7...77D3                                                       Allow
fs.corp.example.com  ISSUER         CN=CORP-CA, DC=corp, DC=example, DC=com                           Deny     <- fault F2
```

```text
PS> Get-SmbServerCertificateMapping | Select Name, Thumbprint      # fault F1
Name                Thumbprint
fs.corp.example.com 0D4E...9B11
PS> Get-Item Cert:\LocalMachine\My\0D4E...9B11 | Select Subject, Issuer, NotAfter
Subject                Issuer                 NotAfter
CN=fs.corp.example.com CN=fs.corp.example.com 28.12.2026      <- self-signed and expired
```

## 11. Troubleshooting Scenarios

<details><summary>Answer key</summary>

| Fault | Ticket | Evidence | Root cause | Fix | Prevention |
|---|---|---|---|---|---|
| F1 | 1 | Mapping thumbprint points to an expired, self-signed certificate; client Connectivity log shows TLS/QUIC failures | Renewal created a new certificate but the mapping still uses the old one | `Set-SmbServerCertificateMapping` / recreate the mapping with the current thumbprint and `-RequireClientAuthentication $true` | Renewal runbook step "re-map"; monitor `NotAfter` of mapped certificates |
| F2 | 2 | `Get-SmbClientAccessToServer` shows an ISSUER *Deny* for CORP-CA | Block by issuer overrides every SHA256 grant | `Unblock-SmbClientAccessToServer -IdentifierType ISSUER ...` | Use SHA256 blocks for single devices; review access list changes |
| F3 | 3 | `Get-SmbClientCertificateMapping` empty on CL-REMOTE; server Security log shows rejected client authentication | Client presents no certificate | `New-SmbClientCertificateMapping` with the laptop's certificate | Deploy mappings by script/Intune with the certificate |
| F4 | 4 | `EnableSMBQUIC False`; no UDP 443 listener | QUIC disabled on the server | `Set-SmbServerConfiguration -EnableSMBQUIC $true -Force` | Configuration baseline/drift check |
| F5 | 5 | `Get-SmbClientConfiguration` shows `EnableSMBQUIC False` | QUIC disabled on the client, falls back to TCP 445 which the edge drops | `Set-SmbClientConfiguration -EnableSMBQUIC $true -Force` | Client baseline; mapping with `-TransportType QUIC` fails fast instead of silently using TCP |

</details>

## 12. Final Solution

SRV-FS01 maps `fs.corp.example.com` to the current CA-issued certificate with client authentication required; the
access list contains one SHA256 grant per laptop and no issuer block; QUIC is enabled on the server and both clients;
each laptop has a client certificate mapping. The lost-laptop procedure (block SHA256, close sessions, unblock) is
documented and S1–S5 are met.

## 13. Lessons Learned

- Client access control turns QUIC into device-authenticated access — but only if every laptop has a mapped certificate.
- Block entries beat grants; an issuer-wide block cuts everybody off.
- Every certificate renewal on a QUIC server is also a mapping change.
- QUIC can be disabled on either side; check both before blaming the network.

## 14. Cleanup and Reset

```powershell
# SRV-FS01
Get-SmbClientAccessToServer -Name fs.corp.example.com | ForEach-Object {
  Revoke-SmbClientAccessToServer -Name $_.Name -IdentifierType $_.IdentifierType -Identifier $_.Identifier -Force }
Set-SmbServerCertificateMapping -Name fs.corp.example.com -RequireClientAuthentication $false
Set-SmbServerConfiguration -EnableSMBQUIC $true -Force
Get-ChildItem Cert:\LocalMachine\My | Where-Object { $_.Issuer -eq $_.Subject -and $_.Subject -eq 'CN=fs.corp.example.com' } | Remove-Item
# Laptops
Get-SmbClientCertificateMapping | Remove-SmbClientCertificateMapping -Force; Set-SmbClientConfiguration -EnableSMBQUIC $true -Force
```

Revoke the client certificates in `certsrv.msc` and unpublish the `SMBQuicClient` template, or revert all VMs.
