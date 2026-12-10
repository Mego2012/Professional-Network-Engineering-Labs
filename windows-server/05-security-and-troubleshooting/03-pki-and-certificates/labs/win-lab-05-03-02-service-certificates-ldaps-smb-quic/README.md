# Lab 05-03-02 — Service Certificates: HTTPS with SANs, LDAPS with LDAP Signing and Channel Binding, SMB over QUIC

| Item | Value |
|---|---|
| Lab ID | `win-lab-05-03-02-service-certificates-ldaps-smb-quic` |
| Track / Module | Windows Server — [05-03 PKI and Certificates](../../README.md) |
| Level | 2 Intermediate |
| Difficulty | Advanced |
| Estimated time | 180 minutes |
| Platforms | GNS3 (via tools/gns3_lab.py), Hyper-V, VMware Workstation, VirtualBox |
| Requirements | Windows Server 2025 evaluation (SMB over QUIC on FS01), Windows 11 Enterprise 24H2 evaluation; the PKI from Lab 05-03; not CML-Free compatible |
| Exam mapping | AZ-802 — 5.2.d SMB over QUIC, 6.2.d harden domain controllers (LDAP signing, channel binding); AD CS itself is outside AZ-802 |
| Validation status | Static review — not executed on an emulator |

## 1. Objective

- Design a **web server template** (supply subject in request, limited enrollment) and request certificates with multiple **Subject Alternative Names** using `certreq`.
- Bind an HTTPS site with the certificate and validate the chain and revocation from a client.
- Enable **LDAPS** on a domain controller with a *Kerberos Authentication* certificate, then audit and enforce **LDAP signing** and **LDAP channel binding**.
- Publish a file share over **SMB over QUIC** (UDP 443, TLS 1.3) on Windows Server 2025 and prove the client uses QUIC.

## 2. Scenario

With the two-tier PKI from Lab 05-03 in place, three teams at `corp.example.com` request certificates: the web team
needs `https://web.corp.example.com` (also reachable as `reports.corp.example.com`), the identity team must enforce
LDAP signing and channel binding on DCs without breaking applications, and the field engineers need access to the
`Projects` share from hotel networks where TCP 445 is blocked — the chosen solution is SMB over QUIC on the new
Windows Server 2025 file server FS01.

## 3. Required Devices

| Device | Role | Suggested image | vCPU / RAM | Qty |
|---|---|---|---|---|
| DC01 | AD DS + DNS, LDAPS target | Windows Server 2025/2022 Datacenter | 2 / 4 GB | 1 |
| CA-ISS01 | Enterprise issuing CA `CORP-ISSUING-CA01` + IIS CDP/AIA (from Lab 05-03) | Windows Server 2025/2022 Standard | 2 / 4 GB | 1 |
| SRV01 | IIS web server (`web`, `reports`) | Windows Server 2025/2022 Standard | 2 / 2 GB | 1 |
| FS01 | File server with SMB over QUIC | **Windows Server 2025** Standard/Datacenter | 2 / 4 GB | 1 |
| CL01 | Client, RSAT, test host | Windows 11 Enterprise 24H2 | 2 / 4 GB | 1 |
| LAB-SW | Isolated virtual switch | Hyper-V private virtual switch | — | 1 |

The offline root CA-ROOT01 from Lab 05-03 stays **powered off**. SMB over QUIC is in every Windows Server 2025
edition (on 2022 only Azure Edition), and the client must be Windows 11. Licences: Windows Server 2025 evaluation
(180 days) and Windows 11 Enterprise evaluation (90 days). Six nodes; not CML-Free compatible (no Windows images in CML).

## 4. Topology

```mermaid
flowchart LR
    CL01["CL01 (Win 11)<br/>10.0.100.50/24"] -- "HTTPS 443/TCP" --> SRV01
    CL01 -- "SMB over QUIC 443/UDP" --> FS01
    CL01 -- "LDAPS 636/TCP" --> DC01
    DC01["DC01<br/>10.0.100.10/24<br/>LDAPS"] -- "Ethernet / port1" --- SW(("LAB-SW<br/>VLAN 100<br/>10.0.100.0/24"))
    SRV01["SRV01<br/>10.0.100.20/24<br/>IIS web/reports"] -- "Ethernet / port2" --- SW
    FS01["FS01 (WS2025)<br/>10.0.100.22/24<br/>Projects share"] -- "Ethernet / port3" --- SW
    CAISS["CA-ISS01<br/>10.0.100.31/24<br/>CORP-ISSUING-CA01"] -- "Ethernet / port4" --- SW
    CL01 -- "Ethernet / port5" --- SW
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | DNS | DNS records |
|---|---|---|---|---|
| DC01 | Ethernet | 10.0.100.10/24 | 127.0.0.1 | `dc01.corp.example.com` |
| SRV01 | Ethernet | 10.0.100.20/24 | 10.0.100.10 | A `web`, A `reports` → 10.0.100.20 |
| FS01 | Ethernet | 10.0.100.22/24 | 10.0.100.10 | `fs01.corp.example.com`, A `files` → 10.0.100.22 |
| CA-ISS01 | Ethernet | 10.0.100.31/24 | 10.0.100.10 | CNAME `pki` → `ca-iss01` |
| CL01 | Ethernet | 10.0.100.50/24 | 10.0.100.10 | `cl01.corp.example.com` |

Gateway 10.0.100.1 is reserved; no router is needed.

## 6. VLAN Table

| VLAN | Name | Subnet | Gateway | Members |
|---|---|---|---|---|
| 100 | SERVERS | 10.0.100.0/24 | 10.0.100.1 (reserved) | All nodes, untagged |

## 7. Configuration Files

| Script | Run on | Purpose |
|---|---|---|
| [scripts/New-LabServiceCertificate.ps1](scripts/New-LabServiceCertificate.ps1) | SRV01, FS01 | certreq INF with SANs → submit → accept |
| [scripts/Enable-LabSmbOverQuic.ps1](scripts/Enable-LabSmbOverQuic.ps1) | FS01 | Validate certificate, create SMB server certificate mapping, open UDP 443 |
| [scripts/Test-LabTlsEndpoint.ps1](scripts/Test-LabTlsEndpoint.ps1) | CL01 | Read-only TLS handshake + chain/revocation check (636, 443) |

## 8. Implementation Steps

**Task 1 — Template `CorpWebServer` (CA-ISS01, `certtmpl.msc`)**

1. Duplicate *Web Server*. *Compatibility*: CA and recipient Windows Server 2016.
2. *General*: display name and template name `CorpWebServer`, validity 1 year.
3. *Request Handling*: private key **not** exportable. *Cryptography*: Key Storage Provider, minimum key size 2048.
4. *Subject Name*: **Supply in the request** (needed for SANs — this is why enrollment must be restricted).
5. *Security*: remove *Domain Users*/*Authenticated Users* Enroll; add `GG-Service-Cert-Servers` with **Read + Enroll**.
6. Optionally *Issuance Requirements*: **CA certificate manager approval** for production.

```powershell
# DC01
New-ADGroup -Name GG-Service-Cert-Servers -GroupScope Global -GroupCategory Security -Path 'OU=Servers,DC=corp,DC=example,DC=com'
Add-ADGroupMember -Identity GG-Service-Cert-Servers -Members (Get-ADComputer SRV01), (Get-ADComputer FS01)
Add-DnsServerResourceRecordA -ZoneName corp.example.com -Name reports -IPv4Address 10.0.100.20
Add-DnsServerResourceRecordA -ZoneName corp.example.com -Name files -IPv4Address 10.0.100.22
# CA-ISS01
Add-CATemplate -Name CorpWebServer -Force
Add-CATemplate -Name KerberosAuthentication -Force
```

Restart SRV01 and FS01 (or `klist -li 0x3e7 purge`) so their new group membership is in the computer token.

**Task 2 — HTTPS on SRV01 (elevated)**

```powershell
Install-WindowsFeature Web-Server -IncludeManagementTools
.\New-LabServiceCertificate.ps1 -DnsName web.corp.example.com, reports.corp.example.com -WhatIf
$c = .\New-LabServiceCertificate.ps1 -DnsName web.corp.example.com, reports.corp.example.com
New-WebBinding -Name 'Default Web Site' -Protocol https -Port 443 -HostHeader web.corp.example.com -SslFlags 1
(Get-WebBinding -Name 'Default Web Site' -Protocol https -HostHeader web.corp.example.com).AddSslCertificate($c.Thumbprint, 'My')
```

`-SslFlags 1` enables SNI. On CL01: `.\Test-LabTlsEndpoint.ps1 -HostName web.corp.example.com -Port 443`.

**Task 3 — LDAPS on DC01**

Link the existing `PKI-AutoEnrollment-Computers` GPO (Lab 05-03) to `OU=Domain Controllers`, then on DC01:

```powershell
gpupdate /force
certutil -pulse
Get-ChildItem Cert:\LocalMachine\My | Where-Object { $_.EnhancedKeyUsageList.FriendlyName -contains 'KDC Authentication' } |
    Format-List Subject, Issuer, NotAfter, DnsNameList
```

The LDAP service picks up a suitable Server-Authentication certificate automatically (a restart of the DC or of
the NTDS service may be needed the first time). From CL01: `.\Test-LabTlsEndpoint.ps1 -HostName dc01.corp.example.com -Port 636`
and `ldp.exe` → *Connect* `dc01.corp.example.com`, port 636, *SSL* ✓.

**Task 4 — Audit, then enforce LDAP signing and channel binding (DC01)**

1. Audit: enable LDAP interface diagnostics and wait for events.

```powershell
Set-ItemProperty -Path 'HKLM:\SYSTEM\CurrentControlSet\Services\NTDS\Diagnostics' -Name '16 LDAP Interface Events' -Value 2
# CL01 - generate an unsigned simple bind with ldp.exe (port 389, Bind > Simple bind) to see the event
Get-WinEvent -FilterHashtable @{ LogName = 'Directory Service'; Id = 2889, 2887, 3039, 3040, 3041 } -MaxEvents 20 |
    Format-Table TimeCreated, Id, Message -Wrap
```

Event **2889** names each client that used an unsigned/simple bind; 2887 is the daily summary. Channel-binding
audit events (3039–3041) appear once the channel-binding policy is *When supported* — see
[LDAP channel binding and signing requirements](https://learn.microsoft.com/troubleshoot/windows-server/active-directory/ldap-channel-binding-signing-requirements).

2. Fix the clients found (use signing/sealing or LDAPS), then in a GPO linked to *Domain Controllers*
   (`SEC-DC-LDAP-Hardening`) set *Security Options*:
   *Domain controller: LDAP server signing requirements* = **Require signing**, and
   *Domain controller: LDAP server channel binding token requirements* = **When supported**, later **Always**.
   Clients: *Network security: LDAP client signing requirements* = **Negotiate signing** (default).

```powershell
Set-ItemProperty -Path 'HKLM:\SYSTEM\CurrentControlSet\Services\NTDS\Diagnostics' -Name '16 LDAP Interface Events' -Value 0
```

**Task 5 — SMB over QUIC on FS01 (Windows Server 2025, elevated)**

```powershell
New-Item D:\Shares\Projects -ItemType Directory -Force | Out-Null
New-SmbShare -Name Projects -Path D:\Shares\Projects -ChangeAccess 'CORP\Domain Users'
.\New-LabServiceCertificate.ps1 -DnsName fs01.corp.example.com, files.corp.example.com
.\Enable-LabSmbOverQuic.ps1 -ServerName files.corp.example.com -WhatIf
.\Enable-LabSmbOverQuic.ps1 -ServerName files.corp.example.com
.\Enable-LabSmbOverQuic.ps1 -ServerName fs01.corp.example.com
```

On CL01 (Windows 11 24H2):

```powershell
New-SmbMapping -LocalPath P: -RemotePath \\files.corp.example.com\Projects -TransportType QUIC
Get-ChildItem P:\
```

**Task 6 — Prove QUIC** — on FS01 block SMB over TCP temporarily, then retry from CL01:

```powershell
New-NetFirewallRule -Name 'LAB-Block-SMB-TCP' -DisplayName 'LAB block SMB TCP 445' -Direction Inbound -Protocol TCP -LocalPort 445 -Action Block
# CL01: Remove-SmbMapping P: -Force; New-SmbMapping ... -TransportType QUIC  -> works
# CL01: net use \\fs01.corp.example.com\Projects  (TCP)                       -> fails
Remove-NetFirewallRule -Name 'LAB-Block-SMB-TCP'
```

Check *Applications and Services Logs > Microsoft > Windows > SMBClient > Connectivity* on CL01 for the QUIC
connection, and review client access control and the KDC proxy options in the
[SMB over QUIC documentation](https://learn.microsoft.com/windows-server/storage/file-server/smb-over-quic)
for Internet-facing deployments.

## 9. Verification

| Command | Run on | What it proves |
|---|---|---|
| `.\Test-LabTlsEndpoint.ps1 -HostName web.corp.example.com -Port 443` | CL01 | `NameMatches True`, `ChainValid True`, issuer CORP-ISSUING-CA01 |
| `.\Test-LabTlsEndpoint.ps1 -HostName reports.corp.example.com -Port 443` | CL01 | Same certificate valid for the second SAN |
| `.\Test-LabTlsEndpoint.ps1 -HostName dc01.corp.example.com -Port 636` | CL01 | LDAPS works with the KDC/Kerberos Authentication certificate |
| ldp.exe simple bind on 389 without signing | CL01 | Rejected after enforcement (*Strong authentication required*) |
| `Get-SmbServerCertificateMapping` | FS01 | Mappings for `files` and `fs01` with the right thumbprint |
| `Get-SmbMapping` + TCP 445 blocked | CL01 | Share reachable only through QUIC |
| `certutil -view -restrict "CertificateTemplate=CorpWebServer" -out RequesterName,CommonName,NotAfter` | CA-ISS01 | Only SRV01 and FS01 enrolled |

## 10. Expected Output

Representative output (values will differ):

```text
PS C:\Labs> .\Test-LabTlsEndpoint.ps1 -HostName web.corp.example.com -Port 443

Endpoint     : web.corp.example.com:443
Protocol     : Tls13
Subject      : CN=web.corp.example.com
SAN          : web.corp.example.com, reports.corp.example.com
Issuer       : CN=CORP-ISSUING-CA01, DC=corp, DC=example, DC=com
NotAfter     : 12/09/2027 10:12:44
NameMatches  : True
ChainValid   : True
ChainProblem :
```

```text
PS C:\> Get-SmbServerCertificateMapping | Format-Table Name, Thumbprint, StoreName

Name                   Thumbprint                               StoreName
----                   ----------                               ---------
files.corp.example.com 3F2A...C91D                              My
fs01.corp.example.com  3F2A...C91D                              My
```

```text
Log Name: Directory Service   Event ID: 2889
The following client performed a SASL (Negotiate/Kerberos/NTLM/Digest) LDAP bind without requesting
signing (integrity verification), or performed a simple bind over a clear text (non-SSL/TLS-encrypted) LDAP connection.
Client IP address: 10.0.100.50:51544
Identity the client attempted to authenticate as: CORP\user1
```

## 11. Troubleshooting Scenarios

**Fault A — `certreq -submit` denied**

- *Break it:* remove `GG-Service-Cert-Servers` Enroll from `CorpWebServer`, or request before restarting SRV01 after the group change.
- *Symptoms:* script error *certreq -submit failed*; CA-ISS01 *Failed Requests* shows *Denied by Policy Module — The permissions on the certificate template do not allow the current user to enroll*.
- *Diagnose:* `certutil -template CorpWebServer` (ACL); on SRV01 `whoami /groups` in a SYSTEM context or `klist -li 0x3e7` (computer ticket age).
- *Fix:* restore Enroll for the group; purge the computer tickets (`klist -li 0x3e7 purge`) or restart, then request again.

**Fault B — Browser warns about the name on `reports`**

- *Break it:* request with `-DnsName web.corp.example.com` only.
- *Symptoms:* `https://reports.corp.example.com` shows *NET::ERR_CERT_COMMON_NAME_INVALID*; `Test-LabTlsEndpoint.ps1 -HostName reports...` → `NameMatches False`.
- *Root cause:* modern clients ignore CN and only use SAN entries.
- *Fix:* re-request with both names, rebind, revoke the old certificate (`certutil -revoke <serial> 4` = superseded on CA-ISS01).

**Fault C — SMB over QUIC fails, TCP works**

- *Break it:* on FS01 `Disable-NetFirewallRule -Name LAB-SMB-QUIC-In`, or map a certificate that is not trusted by CL01 / lacks the name used by the client.
- *Symptoms:* `New-SmbMapping ... -TransportType QUIC` fails (*The network path was not found* or a certificate error); SMBClient/Connectivity logs a QUIC connection failure.
- *Diagnose:* `Test-NetConnection` cannot test UDP — check `Get-NetFirewallRule -Name LAB-SMB-QUIC-In`; `Get-SmbServerCertificateMapping`; `.\Test-LabTlsEndpoint.ps1` is TCP-only, so compare the mapped thumbprint with `Get-ChildItem Cert:\LocalMachine\My` and its SANs.
- *Fix:* enable the UDP 443 rule; map a certificate whose SAN matches the name clients use, issued by a CA the client trusts.

**Fault D — Application breaks after LDAP signing is required**

- *Break it:* enforce Task 4 before looking at 2889 events; use ldp.exe simple bind on 389.
- *Symptoms:* *Strong authentication is required for this operation*; the app's LDAP login fails.
- *Fix:* reconfigure the app to LDAPS 636 or SASL with signing; the events from the audit phase name every such client.

## 12. Final Solution

`CorpWebServer` (supply in request, Enroll restricted to `GG-Service-Cert-Servers`) issued an RSA 2048 certificate with
SANs `web`/`reports` to SRV01 (HTTPS with SNI) and one with `fs01`/`files` to FS01. DC01 holds a *Kerberos Authentication*
certificate and serves LDAPS; `SEC-DC-LDAP-Hardening` requires LDAP signing and channel binding after a clean audit
phase. FS01 (Windows Server 2025) serves `Projects` over SMB over QUIC on UDP 443, verified with TCP 445 blocked.
Scripts: [New-LabServiceCertificate.ps1](scripts/New-LabServiceCertificate.ps1) ·
[Enable-LabSmbOverQuic.ps1](scripts/Enable-LabSmbOverQuic.ps1) · [Test-LabTlsEndpoint.ps1](scripts/Test-LabTlsEndpoint.ps1).

## 13. Lessons Learned

- "Supply in the request" lets the requester choose any name: restrict Enroll tightly or require manager approval (a classic AD CS escalation path when misconfigured).
- SAN is what clients check; plan all names (short, FQDN, aliases) before requesting.
- LDAP hardening is audit → fix clients → enforce; events 2889/2887 are the inventory.
- SMB over QUIC is just a certificate plus UDP 443 on Windows Server 2025 — and the certificate's SAN must match the name clients type.
- Test endpoints with a tool that validates the full chain online, not only "the padlock is there".

> **ملاحظة:** خيار "Supply in the request" خطير إذا مُنح التسجيل للجميع؛ قيّد صلاحية Enroll على مجموعة خوادم محددة.

## 14. Cleanup and Reset

Lab 05-03-03 needs the PKI and the SRV01 HTTPS certificate; checkpoint all VMs as `05-03-02-done` if you continue.

**Option A — revert checkpoints** (Hyper-V host): restore `pre-05-03-02` on DC01, CA-ISS01, SRV01, FS01 and CL01.

**Option B — remove what the lab created.**

```powershell
# CL01
Remove-SmbMapping -LocalPath P: -Force
# FS01
Get-SmbServerCertificateMapping | Remove-SmbServerCertificateMapping -Force
Remove-NetFirewallRule -Name 'LAB-SMB-QUIC-In'
Remove-SmbShare -Name Projects -Force
# SRV01
Remove-WebBinding -Name 'Default Web Site' -Protocol https -Port 443 -HostHeader web.corp.example.com
# CA-ISS01 - revoke (reason 5 = cessation of operation) and unpublish the template
certutil -view -restrict "CertificateTemplate=CorpWebServer" -out SerialNumber   # note the serials
certutil -revoke <serial> 5
Remove-CATemplate -Name CorpWebServer -Force
certutil -crl
# DC01
Remove-GPO -Name 'SEC-DC-LDAP-Hardening'      # only in the lab - keep LDAP hardening in production
Remove-DnsServerResourceRecord -ZoneName corp.example.com -Name files -RRType A -Force
Remove-DnsServerResourceRecord -ZoneName corp.example.com -Name reports -RRType A -Force
Remove-ADGroup -Identity GG-Service-Cert-Servers -Confirm:$false
```

Delete the issued certificates from `Cert:\LocalMachine\My` on SRV01/FS01 and `C:\LabCerts`. Remove the
`CorpWebServer` template object with `certtmpl.msc` if it is no longer needed.

**Option C — tear down.** Delete the VMs or the GNS3 project.
