# Lab 06-05-06 — SMB over QUIC Deployment: AD CS Certificate, Certificate Mapping, UDP 443, QUIC-Only Client and KDC Proxy

| Item | Value |
|---|---|
| Lab ID | `win-lab-06-05-06-smb-over-quic-deployment` |
| Track / Module | Windows Server — [06-05 Hybrid Storage and Files](../../README.md) |
| Level | 1 Fundamentals (lab.yaml `level: fundamentals`) |
| Difficulty | Beginner |
| Estimated time | 120 minutes |
| Platforms | Hyper-V, VirtualBox or VMware Workstation (4 VMs, two virtual switches) |
| Requirements | Windows Server 2025 evaluation x3, Windows 11 Enterprise 24H2 evaluation — section 3 |
| Exam mapping | AZ-802 5.2.d (confirm on learn.microsoft.com) |
| Scope | Modern — Windows Server 2025 SMB over QUIC server (all editions), Windows 11 24H2 client |
| Validation status | Static review — not executed on a hypervisor; outputs are representative |

## 1. Objective

- Build a certificate template for SMB over QUIC and enrol a certificate whose SAN covers the name remote users type.
- Map the certificate to the SMB server and confirm the server listens on UDP 443.
- Allow only UDP 443 through the edge and prove the remote client uses the QUIC transport (no TCP 445).
- Add a KDC proxy so the remote client obtains Kerberos tickets over HTTPS instead of falling back to NTLM.

## 2. Scenario

Field engineers need the `Data` share from hotels and customer sites. The security team refuses a full VPN for this
group and will never open TCP 445 to the Internet. You publish the file server with SMB over QUIC behind a firewall
that forwards only UDP 443 and TCP 443.

## 3. Required Devices

| Device | Role | Image | vCPU / RAM | Qty |
|---|---|---|---|---|
| DC01 | DC, DNS, Enterprise CA `CORP-CA` | Windows Server 2025 evaluation | 2 / 4 GB | 1 |
| SRV-FS01 | File server `fs.corp.example.com`, KDC proxy | Windows Server 2025 evaluation | 2 / 4 GB | 1 |
| R-EDGE | Router/firewall (RRAS with inbound filters) | Windows Server 2025 evaluation | 1 / 2 GB | 1 |
| CL-REMOTE | Remote Windows 11 client (not domain-joined for this lab) | Windows 11 Enterprise 24H2 evaluation | 2 / 4 GB | 1 |

**Requirements (lab.yaml `requirements`):**

- Windows Server 2025 evaluation (180-day, free) x3 — the SMB over QUIC **server** needs Windows Server 2025 (any edition) or 2022 Datacenter: Azure Edition.
- Windows 11 Enterprise 24H2 evaluation (90-day, free) — 24H2 adds `-TransportType` to `New-SmbMapping`.
- Hypervisor: Hyper-V, VirtualBox or VMware Workstation with two virtual switches.

## 4. Topology

```mermaid
flowchart LR
    CL["CL-REMOTE<br/>198.51.100.50<br/>hosts: fs.corp.example.com → 198.51.100.1"] -- "INET-SW 198.51.100.0/24" --> R["R-EDGE<br/>INET 198.51.100.1 · LAN 10.0.100.1<br/>static NAT UDP/TCP 443 → 10.0.100.40<br/>TCP 445 dropped"]
    R -- "LAN-SW 10.0.100.0/24" --> FS["SRV-FS01 10.0.100.40<br/>fs.corp.example.com<br/>QUIC UDP 443 · KDC proxy TCP 443"]
    R --- DC["DC01 10.0.100.10<br/>CORP-CA"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | DNS |
|---|---|---|---|---|
| DC01 | Ethernet | 10.0.100.10/24 | 10.0.100.1 | 127.0.0.1 |
| SRV-FS01 | Ethernet | 10.0.100.40/24 | 10.0.100.1 | 10.0.100.10 |
| R-EDGE | LAN / INET | 10.0.100.1/24 / 198.51.100.1/24 | — | 10.0.100.10 |
| CL-REMOTE | Ethernet | 198.51.100.50/24 | 198.51.100.1 | hosts file entry for `fs.corp.example.com` |

## 6. VLAN Table

| Segment | Subnet | Members |
|---|---|---|
| LAN-SW | 10.0.100.0/24 | DC01, SRV-FS01, R-EDGE LAN |
| INET-SW (simulated Internet) | 198.51.100.0/24 (RFC 5737) | R-EDGE INET, CL-REMOTE |

## 7. Configuration Files

| File | Run on | Purpose |
|---|---|---|
| [scripts/Set-LabQuicServer.ps1](scripts/Set-LabQuicServer.ps1) | SRV-FS01 | Enrol the certificate, create the mapping, enable QUIC, firewall; `-EnableKdcProxy` adds the KDC proxy; `-WhatIf` supported |

## 8. Implementation Steps

### Task 1 — Certificate template (DC01)

1. `certtmpl.msc` → duplicate **Web Server** → name `SMBoverQUIC`.
2. *Compatibility*: Windows Server 2016 / Windows 10. *Cryptography*: provider category **Key Storage Provider**, algorithm ECDH_P256 or RSA 2048.
3. *Subject Name*: *Supply in the request*. *Security*: `SRV-FS01$` (or a group of file servers) **Enroll**.
4. `certsrv.msc` → *Certificate Templates* → *New → Certificate Template to Issue* → `SMBoverQUIC`.

### Task 2 — Share and QUIC mapping (SRV-FS01)

```powershell
New-Item D:\Data -ItemType Directory; New-SmbShare -Name Data -Path D:\Data -FullAccess 'CORP\Domain Admins' -ChangeAccess 'CORP\Domain Users'
Add-DnsServerResourceRecordA -ComputerName DC01 -ZoneName corp.example.com -Name fs -IPv4Address 10.0.100.40
.\Set-LabQuicServer.ps1 -WhatIf
.\Set-LabQuicServer.ps1
Get-NetUDPEndpoint -LocalPort 443          # the SMB server (System) listens on UDP 443
```

### Task 3 — Edge (R-EDGE)

Install *Routing* (RRAS), enable NAT on the INET interface, add static port mappings for **UDP 443** and **TCP 443** to
10.0.100.40. Do **not** map TCP 445. Verify from CL-REMOTE: `Test-NetConnection 198.51.100.1 -Port 445` must fail.

### Task 4 — Remote client

1. Copy `CORP-CA`'s root certificate to CL-REMOTE (`certutil -ca.cert C:\Lab\corp-ca.cer` on DC01) and import it into
   *Local Computer > Trusted Root Certification Authorities*.
2. Add `198.51.100.1 fs.corp.example.com` to `C:\Windows\System32\drivers\etc\hosts` (stand-in for public DNS).
3. Map over QUIC:

```powershell
$cred = Get-Credential CORP\fin.user1
New-SmbMapping -LocalPath X: -RemotePath \\fs.corp.example.com\Data -TransportType QUIC -UserName $cred.UserName -Password $cred.GetNetworkCredential().Password
Get-SmbConnection | Select-Object ServerName, ShareName, Dialect, Encrypted
Get-NetTCPConnection -RemotePort 445 -ErrorAction SilentlyContinue      # nothing: the session is not on TCP
```

`New-SmbMapping` needs the password as a string parameter; it is taken from the credential object in memory, never typed in clear text.

### Task 5 — KDC proxy

```powershell
# SRV-FS01
.\Set-LabQuicServer.ps1 -EnableKdcProxy
```

On CL-REMOTE (local policy `gpedit.msc`): *Computer Configuration > Administrative Templates > System > Kerberos >
Specify KDC proxy servers for Kerberos clients* → Enabled → value name `corp.example.com`, value
`<https fs.corp.example.com:443:kdcproxy />`. Then:

```powershell
Remove-SmbMapping X: -Force; klist purge
New-SmbMapping -LocalPath X: -RemotePath \\fs.corp.example.com\Data -TransportType QUIC -UserName $cred.UserName -Password $cred.GetNetworkCredential().Password
klist      # a ticket for cifs/fs.corp.example.com obtained through the proxy
```

Without the proxy the remote client cannot reach a KDC and the SMB session authenticates with NTLMv2.

## 9. Verification

| Check | Command | Expected |
|---|---|---|
| Mapping | `Get-SmbServerCertificateMapping` | `fs.corp.example.com`, thumbprint of the CA-issued certificate |
| QUIC enabled | `Get-SmbServerConfiguration \| Select EnableSMBQUIC` | True |
| Listener | `Get-NetUDPEndpoint -LocalPort 443` | Bound on 0.0.0.0 / :: |
| Edge | `Test-NetConnection 198.51.100.1 -Port 445` from CL-REMOTE | `TcpTestSucceeded False` |
| Transport | `Get-SmbMapping` on CL-REMOTE | `TransportType Quic` (24H2 output) |
| Kerberos | `klist` on CL-REMOTE after task 5 | `cifs/fs.corp.example.com` ticket |
| Server audit | `Get-WinEvent -LogName Microsoft-Windows-SMBServer/Operational -MaxEvents 20` | Session events for `fin.user1` |

## 10. Expected Output

```text
PS> Get-SmbServerCertificateMapping
Name                 Subject                Thumbprint                               StoreName Type Flags
----                 -------                ----------                               --------- ---- -----
fs.corp.example.com  CN=fs.corp.example.com 3A7F...C21E                              My        QUIC None

PS> Get-SmbConnection   # on CL-REMOTE
ServerName           ShareName UserName          Credential        Dialect NumOpens
----------           --------- --------          ----------        ------- --------
fs.corp.example.com  Data      CL-REMOTE\lab     CORP\fin.user1    3.1.1   2
```

## 11. Troubleshooting Scenarios

| # | How to break it | Symptom | Diagnose | Root cause | Fix |
|---|---|---|---|---|---|
| 1 | Change the hosts entry to `remote.corp.example.com` and map that name | Mapping fails; SMBClient Connectivity event 30832 | Certificate SAN lacks the name used | Name mismatch | Use a name in the SAN or re-enrol with the extra DNS name and add a second mapping |
| 2 | Remove the root CA from CL-REMOTE | TLS failure, mapping fails | `certutil -verify` on an exported copy of the server cert fails on the client | Chain not trusted | Re-import the root (or use a public CA) |
| 3 | Delete the UDP 443 NAT mapping on R-EDGE | Timeout | `Test-NetConnection` cannot test UDP — use the RRAS NAT mapping table and the SRV-FS01 firewall log | Edge drops UDP 443 | Restore the mapping |
| 4 | `Stop-Service kpssvc` | Mapping still works but `klist` has no `cifs/` ticket | NTLM used (SMBServer security log shows NTLM) | Proxy down | Start `kpssvc`; check the `netsh http show sslcert` binding |

## 12. Final Solution

SRV-FS01 holds a CA-issued certificate for `fs.corp.example.com` mapped to SMB over QUIC; UDP 443 and TCP 443 (KDC
proxy) are the only ports published at R-EDGE; CL-REMOTE trusts `CORP-CA`, maps `\\fs.corp.example.com\Data` with
`TransportType QUIC`, and authenticates with Kerberos through the KDC proxy.

## 13. Lessons Learned

- SMB over QUIC is still SMB 3.1.1; only the transport changes (QUIC/TLS 1.3 over UDP 443).
- The certificate name must match exactly what the user types; plan the SAN before enrolment.
- Without a KDC proxy remote users fall back to NTLM — workable, but weaker and blocked where NTLM is disabled.
- Keep TCP 445 closed at the edge; test it, do not assume it.

## 14. Cleanup and Reset

```powershell
# SRV-FS01
Remove-SmbServerCertificateMapping -Name fs.corp.example.com -Force
Remove-NetFirewallRule -DisplayName 'LAB SMB over QUIC (UDP 443)', 'LAB KDC proxy (TCP 443)'
Stop-Service kpssvc; Set-Service kpssvc -StartupType Manual
netsh http delete sslcert ipport=0.0.0.0:443; netsh http delete urlacl url=https://+:443/KdcProxy
Remove-SmbShare Data -Force
# CL-REMOTE: Remove-SmbMapping X: -Force; remove the hosts entry, the root certificate and the KDC proxy policy
```

Revoke the certificate in `certsrv.msc` if the CA is shared, or revert all VMs to the pre-lab checkpoint.
