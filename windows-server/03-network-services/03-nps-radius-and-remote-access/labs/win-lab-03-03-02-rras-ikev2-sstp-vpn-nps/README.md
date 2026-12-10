# Lab 03-03-02 — Remote Access VPN with RRAS (IKEv2 and SSTP), NPS Policies and Certificates

| Item | Value |
|---|---|
| Lab ID | `win-lab-03-03-02-rras-ikev2-sstp-vpn-nps` |
| Track / Module | Windows Server — [03-03 NPS, RADIUS and Remote Access](../../README.md) |
| Level | 2 Intermediate (lab.yaml `level: intermediate`) — integrate RRAS, NPS, AD CS and an Internet edge |
| Difficulty | Advanced |
| Estimated time | 180 minutes |
| Platforms | GNS3, EVE-NG, CML, Hyper-V, VMware Workstation |
| Requirements | Windows Server 2022/2025 evaluation (180-day, free) x3; Windows 11 Enterprise evaluation (90-day, free); Cisco IOSv 15.9 (CML licence or own image) — details in section 3 |
| Exam mapping | Not in AZ-802 (RRAS/NPS were AZ-800 4.3, retired 2026-09-30) — supplementary enterprise skill; Legacy: MCSA 70-741 "Implement VPN", "Implement NPS" |
| Scope | Supplementary — Windows Server 2022/2025 RRAS and NPS (still supported; Microsoft positions Always On VPN on top of them) |
| Validation status | Static review — not executed on an emulator |

## 1. Objective

- Issue a VPN server certificate with the correct subject and EKUs (Server Authentication + IP security IKE intermediate) and publish a CRL that Internet clients can reach.
- Install RRAS as a VPN server with two NICs, a static client address pool and **RADIUS** authentication to NPS.
- Harden IKEv2 with a custom IPsec policy (AES-256, SHA-256, DH group 14, PFS) on server and client, and bind the SSTP certificate.
- Write NPS network policies that differ by group: staff (always) and contractors (working hours, 30-minute idle timeout, IP filter to one server).
- Build the client VPN profile with PowerShell (IKEv2 with SSTP fallback, PEAP-MSCHAPv2, split tunnelling) and prove which policy authorised the session.
- Allow only VPN protocols through the Internet edge router.

## 2. Scenario

Corp Example's staff work from home two days a week and a contractor team needs access to one application server
(SRV-APP01, 10.0.100.45) during office hours only. Security requires certificate-based server authentication, central
authorisation in NPS (the same NPS that already handles 802.1X), modern IPsec cryptography, and an edge filter that exposes
nothing but VPN ports. Hotel networks often block UDP 500/4500, so a TLS-based fallback (SSTP on TCP 443) is required.

## 3. Required Devices

| Device | Role | Image | vCPU / RAM | Qty |
|---|---|---|---|---|
| DC01 | DC, DNS, Enterprise Root CA `CORP-ROOT-CA` | Windows Server 2022/2025 | 2 / 4 GB | 1 |
| SRV-NPS01 | NPS (from lab 03-03) | Windows Server 2022/2025 | 2 / 2 GB | 1 |
| SRV-VPN01 | RRAS VPN server, IIS for the public CRL | Windows Server 2022/2025, **two vNICs** | 2 / 4 GB | 1 |
| R1 | Simulated Internet edge with ACL | Cisco IOSv 15.9 | 1 / 512 MB | 1 |
| CL-REMOTE | Domain-joined laptop "at home" | Windows 11 Pro/Enterprise | 2 / 4 GB | 1 |
| LAB-INT / LAB-DMZ | Isolated segments | Hyper-V private switches / unmanaged switches | — | 2 |

Prerequisites: lab [03-03](../win-lab-03-03-nps-8021x-radius/README.md) (NPS registered in AD with a *RAS and IAS Server* certificate);
AD CS on DC01 (see [PKI and certificates](../../../../05-security-and-troubleshooting/03-pki-and-certificates/README.md));
CL-REMOTE joined to the domain **while on the LAN** (so it trusts `CORP-ROOT-CA`), then moved to the 198.51.100.0/24 segment.
`SRV-APP01` (10.0.100.45) is optional; any server on 10.0.100.0/24 can act as the contractor target.

**Requirements (lab.yaml `requirements`):**

- Windows Server 2022 or 2025 evaluation (180-day, free from the Microsoft Evaluation Center) or licensed media, 3 VMs (DC01 runs AD CS)
- Windows 11 Enterprise evaluation (90-day, free) or Windows 11 Pro/Enterprise licence
- Cisco IOSv 15.9 (CML reference platform image or own licensed image; CML-Free substitutes IOL-XE)
- Emulator or hypervisor: GNS3 2.2 (free), EVE-NG Community (free), CML 2.x, Hyper-V or VMware Workstation

Five VMs/routers plus two unmanaged switches fit the CML-Free node limit as computed by `tools/cml_lab.py`; RAM (≈15 GB) is the practical limit.

## 4. Topology

```mermaid
flowchart LR
    subgraph INT["LAB-INT 10.0.100.0/24"]
        DC01["DC01<br/>10.0.100.10<br/>DNS, CORP-ROOT-CA"]
        NPS["SRV-NPS01<br/>10.0.100.30<br/>RADIUS 1812/1813"]
    end
    VPN["SRV-VPN01<br/>Internal 10.0.100.31<br/>External 203.0.113.10<br/>pool 10.0.100.200-220"]
    R1["R1 (IOSv)<br/>Gi0/0 203.0.113.1<br/>Gi0/1 198.51.100.1<br/>ACL TO-VPN-SERVER out Gi0/0"]
    CL["CL-REMOTE<br/>198.51.100.50<br/>vpn.corp.example.com → 203.0.113.10"]
    VPN -- "Internal" --- INT
    VPN -- "External / LAB-DMZ" --- R1
    R1 -- "Gi0/1" --- CL
    VPN -. "RADIUS UDP 1812/1813" .-> NPS
    CL == "IKEv2 UDP 500/4500 + ESP<br/>or SSTP TCP 443" ==> VPN
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | DNS | Description |
|---|---|---|---|---|---|
| DC01 | Ethernet | 10.0.100.10/24 | — | 127.0.0.1 | DC/DNS/CA |
| SRV-NPS01 | Ethernet | 10.0.100.30/24 | — | 10.0.100.10 | NPS |
| SRV-VPN01 | Internal | 10.0.100.31/24 | **none** | 10.0.100.10 | RADIUS client, LAN side |
| SRV-VPN01 | External | 203.0.113.10/24 | 203.0.113.1 | none | Public VPN endpoint, DNS registration off |
| R1 | Gi0/0 | 203.0.113.1/24 | — | — | DMZ |
| R1 | Gi0/1 | 198.51.100.1/24 | — | — | "Internet" for the client |
| CL-REMOTE | Ethernet | 198.51.100.50/24 | 198.51.100.1 | none (hosts file) | Remote user |
| VPN clients | PPP adapter | 10.0.100.200–220 | — | 10.0.100.10 | RRAS static pool, on-link in 10.0.100.0/24 |

On CL-REMOTE add to `C:\Windows\System32\drivers\etc\hosts`: `203.0.113.10 vpn.corp.example.com` and `203.0.113.10 pki.corp.example.com`
(there is no public DNS in the lab).

## 6. VLAN Table

| Segment | VLAN | Subnet | Members |
|---|---|---|---|
| LAB-INT | 100 (access, optional) | 10.0.100.0/24 | DC01, SRV-NPS01, SRV-VPN01 Internal |
| LAB-DMZ | none | 203.0.113.0/24 | SRV-VPN01 External, R1 Gi0/0 |
| R1 Gi0/1 link | none | 198.51.100.0/24 | CL-REMOTE (direct cable) |

No trunking is used; every interface is an untagged access port.

## 7. Configuration Files

| File | Run on | Purpose |
|---|---|---|
| [configs/final/R1.cfg](configs/final/R1.cfg) | R1 | Edge addressing and ACL `TO-VPN-SERVER` |
| [scripts/Install-LabVpnServer.ps1](scripts/Install-LabVpnServer.ps1) | SRV-VPN01 | RRAS role, VPN with RADIUS and pool, IKEv2 custom policy, SSTP certificate, public CRL folder |
| [scripts/Add-LabVpnRadiusClient.ps1](scripts/Add-LabVpnRadiusClient.ps1) | SRV-NPS01 | RADIUS client SRV-VPN01, groups `VPN-Staff`/`VPN-Contractors`, config backup |
| [scripts/Add-LabVpnClientProfile.ps1](scripts/Add-LabVpnClientProfile.ps1) | CL-REMOTE | IKEv2 and SSTP profiles with PEAP, matching IPsec policy, split-tunnel route |

## 8. Implementation Steps

**Task 1 — Certificate template and CRL (DC01).**

1. In *Certificate Templates* duplicate **RAS and IAS Server** (or *Web Server*) as `CORP-VPN-Server`: *Subject Name* = supply in request,
   *Extensions → Application Policies* = **Server Authentication** and **IP security IKE intermediate** (OID 1.3.6.1.5.5.8.2.2),
   *Security* = Enroll for `SRV-VPN01$`. Publish it (`Add-CATemplate -Name CORP-VPN-Server`).
2. Add an HTTP CDP that Internet clients can reach: CA properties → *Extensions* → add
   `http://pki.corp.example.com/CertEnroll/<CaName><CRLNameSuffix><DeltaCRLAllowed>.crl` with *Include in the CDP extension*. Restart the CA
   and publish a CRL (`certutil -crl`). Without this, SSTP clients fail the revocation check (Fault D).

**Task 2 — NPS (SRV-NPS01).**

```powershell
.\Add-LabVpnRadiusClient.ps1 -VpnServerAddress 10.0.100.31 -WhatIf
.\Add-LabVpnRadiusClient.ps1 -VpnServerAddress 10.0.100.31
```

Then create the network policies in the NPS console (there is no NPS cmdlet for network policies), **above** the 802.1X policies of lab 03-03:

| Order | Policy | Conditions | Constraints | Settings |
|---|---|---|---|---|
| 1 | `VPN-Contractors` | Windows Groups = CORP\VPN-Contractors; NAS Port Type = Virtual (VPN) | PEAP (cert `srv-nps01`), inner EAP-MSCHAPv2; **Day and time**: Mon–Fri 07:00–19:00; **Idle timeout** 30 min | IP Filters → IPv4 input filter: permit only 10.0.100.45 (and DNS to 10.0.100.10); Encryption: strongest only |
| 2 | `VPN-Staff` | Windows Groups = CORP\VPN-Staff; NAS Port Type = Virtual (VPN) | PEAP-MSCHAPv2 as above | Encryption: strongest only |
| 3 | `VPN-Deny-Others` | NAS Port Type = Virtual (VPN) | — | Access Permission: Deny |

Disable the default *Connections to Microsoft Routing and Remote Access server* policy so it cannot match first. Back up:
`Export-NpsConfiguration -Path C:\NPS\nps-vpn.xml`.

**Task 3 — RRAS (SRV-VPN01).** Enrol the `CORP-VPN-Server` certificate with subject `CN=vpn.corp.example.com` (MMC → *Certificates (Local Computer)* → Request New Certificate), note the thumbprint, then:

```powershell
.\Install-LabVpnServer.ps1 -RadiusServer 10.0.100.30 -CertificateThumbprint <thumbprint> -WhatIf
.\Install-LabVpnServer.ps1 -RadiusServer 10.0.100.30 -CertificateThumbprint <thumbprint>
```

The script installs *DirectAccess-VPN* and *Routing* with IIS, runs `Install-RemoteAccess -VpnType Vpn` with the RADIUS server,
the RADIUS shared secret (secure prompt) and the static pool 10.0.100.200–220, binds the SSTP certificate (`Set-RemoteAccess -SslCertificate`),
applies the IKEv2 custom policy and creates `C:\inetpub\wwwroot\CertEnroll` for the CRL copy. Copy the CRL from DC01
(`C:\Windows\System32\CertSrv\CertEnroll\*.crl`) there after every CRL publication (schedule it in production).

**Task 4 — Edge (R1).** Paste [R1.cfg](configs/final/R1.cfg). Read the ACL: what would break if `permit esp` were missing? (Fault B.)

**Task 5 — Client (CL-REMOTE).**

```powershell
.\Add-LabVpnClientProfile.ps1 -ServerAddress vpn.corp.example.com -WhatIf
.\Add-LabVpnClientProfile.ps1 -ServerAddress vpn.corp.example.com
rasdial "Corp VPN IKEv2"            # prompts for CORP\user and password
```

Open the profile properties once and, under *Security → Properties (PEAP)*, tick *Verify the server's identity*, enter `srv-nps01.corp.example.com`
and trust `CORP-ROOT-CA` — `New-EapConfiguration` does not set the server-name list.

**Task 6 — Prove the authorisation path.** On SRV-NPS01 find event 6272 for the user and read *Network Policy Name*; on SRV-VPN01
`Get-RemoteAccessConnectionStatistics` and `Get-VpnServerConfiguration`. Log on as a contractor and confirm only 10.0.100.45 is reachable.

## 9. Verification

| Check | Command | Proves |
|---|---|---|
| RRAS configured | `Get-RemoteAccess` (SRV-VPN01) | VpnStatus Installed, SSL certificate bound |
| RADIUS in use | `Get-RemoteAccessRadius` | 10.0.100.30, purpose Authentication/Accounting |
| IKEv2 policy | `Get-VpnServerConfiguration` | CustomPolicy True, AES256 / SHA256 / Group14 / PFS2048 |
| Certificate | `Get-ChildItem Cert:\LocalMachine\My \| Where-Object Subject -like '*vpn.corp*' \| Format-List Subject,EnhancedKeyUsageList,NotAfter` | Both EKUs, valid |
| CRL reachable from the Internet | `certutil -url <exported .cer>` or `Invoke-WebRequest http://pki.corp.example.com/CertEnroll/` on CL-REMOTE | CRL downloads |
| Tunnel | `Get-VpnConnection -Name 'Corp VPN IKEv2'` and `Get-NetIPConfiguration -InterfaceAlias 'Corp VPN IKEv2'` | ConnectionStatus Connected, IP 10.0.100.2xx |
| Policy used | NPS event 6272, *Network Policy Name* | `VPN-Staff` or `VPN-Contractors` |
| SA crypto | `Get-NetIPsecQuickModeSA` on CL-REMOTE | ESP AES-256 / SHA-256 |
| Edge filter | `show access-lists TO-VPN-SERVER` on R1 | Hits on isakmp/esp or 443, deny counter for anything else |

## 10. Expected Output

Representative output; thumbprints, counters and times will differ.

```text
PS C:\> Get-VpnServerConfiguration        # SRV-VPN01

TunnelType                      : IKEv2, Sstp, ...
EncryptionMethod                : AES256
IntegrityCheckMethod            : SHA256
CipherTransformConstants        : AES256
AuthenticationTransformConstants: SHA256128
DHGroup                         : Group14
PfsGroup                        : PFS2048
CustomPolicy                    : True
SALifeTimeSeconds               : 28800
```

```text
PS C:\> rasdial "Corp VPN IKEv2"
Connecting to Corp VPN IKEv2...
Verifying username and password...
Registering your computer on the network...
Successfully connected to Corp VPN IKEv2.
Command completed successfully.
```

```text
Event 6272, Microsoft Windows security auditing (SRV-NPS01)
Network Policy Server granted access to a user.
  Account Name:            CORP\contractor1
  NAS IPv4 Address:        10.0.100.31
  NAS Port-Type:           Virtual
  Client Friendly Name:    SRV-VPN01
  Network Policy Name:     VPN-Contractors
  Authentication Type:     PEAP
  EAP Type:                Microsoft: Secured password (EAP-MSCHAP v2)
```

```text
R1# show access-lists TO-VPN-SERVER
Extended IP access list TO-VPN-SERVER
    10 permit udp any host 203.0.113.10 eq isakmp (12 matches)
    20 permit udp any host 203.0.113.10 eq non500-isakmp
    30 permit esp any host 203.0.113.10 (348 matches)
    ...
    90 deny ip any any log (4 matches)
```

## 11. Troubleshooting Scenarios

**Fault A — IKEv2 error 13801 (certificate not acceptable)**

- *Break it:* enrol a VPN certificate from the plain *Web Server* template (Server Authentication only) or with subject `CN=srv-vpn01.corp.example.com`, and bind that instead.
- *Symptoms:* IKEv2 fails with error **13801** *"IKE authentication credentials are unacceptable"*; SSTP still works.
- *Diagnose:* `Get-ChildItem Cert:\LocalMachine\My | Format-List Subject,EnhancedKeyUsageList`; compare the subject with the profile's `ServerAddress`.
- *Root cause:* the Windows IKEv2 client requires the server certificate's subject/SAN to match the name it dialled and expects the IKE intermediate EKU in addition to Server Authentication.
- *Fix:* enrol from `CORP-VPN-Server` with `CN=vpn.corp.example.com`, restart RemoteAccess (`Restart-Service RemoteAccess`).

**Fault B — IKEv2 error 809 (edge filter)**

- *Break it:* on R1 `ip access-list extended TO-VPN-SERVER` / `no permit esp any host 203.0.113.10` (or remove UDP 4500).
- *Symptoms:* IKEv2 hangs and fails with error **809** *"The network connection between your computer and the VPN server could not be established"*; SSTP connects.
- *Diagnose:* `show access-lists TO-VPN-SERVER` — deny counter rises while isakmp matches; `debug ip packet` is not needed: the logged deny line names protocol 50.
- *Root cause:* IKE (UDP 500) succeeds but the data plane (ESP, or UDP 4500 when NAT-T is used) is dropped.
- *Fix:* restore the ACE. Real hotel networks cause the same symptom — that is why the SSTP fallback profile exists.

**Fault C — Error 812, access denied by policy**

- *Break it:* in `VPN-Staff` change the condition *NAS Port Type* from *Virtual (VPN)* to *Ethernet*.
- *Symptoms:* staff get error **812** *"The connection was prevented because of a policy configured on your RAS/VPN server"*; contractors still connect during working hours.
- *Diagnose:* SRV-NPS01 event **6273** — read *Network Policy Name* (`VPN-Deny-Others`), *Reason Code* and *Reason* (an explicit deny policy and "no policy matched", reason code 48, are logged differently); `Get-NpsLabAuthEvent.ps1` from lab 03-03 summarises them.
- *Root cause:* no grant policy matched the RADIUS attributes the VPN server sends (NAS-Port-Type = Virtual), so the request fell through to the deny policy.
- *Fix:* restore the condition; always verify against the attributes in the 6273 event rather than guessing.

**Fault D — SSTP error 0x80092013 (revocation check)**

- *Break it:* delete the CRL from `C:\inetpub\wwwroot\CertEnroll` on SRV-VPN01, or remove `permit tcp … eq www` on R1.
- *Symptoms:* SSTP fails with **0x80092013** *"The revocation function was unable to check revocation because the revocation server was offline"*; IKEv2 unaffected.
- *Diagnose:* on CL-REMOTE export the server certificate from the failed handshake (or copy it from SRV-VPN01) and run `certutil -urlfetch -verify vpn.cer`; the HTTP CDP shows *Failed*.
- *Root cause:* SSTP clients check the server certificate's revocation status before the tunnel exists, so the CRL must be reachable from the Internet.
- *Fix:* republish the CRL to the public path; schedule the copy after every CRL publication.

## 12. Final Solution

- **SRV-VPN01:** [Install-LabVpnServer.ps1](scripts/Install-LabVpnServer.ps1) — RRAS VPN with RADIUS 10.0.100.30, pool 10.0.100.200–220, IKEv2 custom policy, SSTP bound to `CN=vpn.corp.example.com`, public CRL folder.
- **SRV-NPS01:** [Add-LabVpnRadiusClient.ps1](scripts/Add-LabVpnRadiusClient.ps1) plus the three network policies of Task 2; export `C:\NPS\nps-vpn.xml`.
- **R1:** [configs/final/R1.cfg](configs/final/R1.cfg).
- **CL-REMOTE:** [Add-LabVpnClientProfile.ps1](scripts/Add-LabVpnClientProfile.ps1) — profiles `Corp VPN IKEv2` and `Corp VPN SSTP`, matching IPsec policy, route 10.0.100.0/24.

## 13. Lessons Learned

- RRAS terminates the tunnel; NPS decides who may use it. Keep the decision logic (groups, time, filters) in NPS so VPN and 802.1X share one policy engine and one audit trail.
- IKEv2 is the preferred protocol (fast, MOBIKE) but needs UDP 500/4500 and ESP; SSTP over TCP 443 is the fallback that passes almost every firewall.
- Certificates decide most VPN failures: name, EKU, chain and an Internet-reachable CRL.
- Windows clients and RRAS negotiate weak defaults unless you set a custom IPsec policy on **both** sides.
- Read the NPS 6273 reason code before changing anything.

References: Microsoft Learn — [Remote Access VPN overview](https://learn.microsoft.com/windows-server/remote/remote-access/vpn/vpn-top),
[Always On VPN — configure RRAS and NPS](https://learn.microsoft.com/windows-server/remote/remote-access/tutorial-aovpn-deploy-setup),
[NPS network policies](https://learn.microsoft.com/windows-server/networking/technologies/nps/nps-np-overview), [Add-VpnConnection](https://learn.microsoft.com/powershell/module/vpnclient/add-vpnconnection).

## 14. Cleanup and Reset

1. **CL-REMOTE:** `rasdial /disconnect`; `Remove-VpnConnection -Name 'Corp VPN IKEv2' -Force`; `Remove-VpnConnection -Name 'Corp VPN SSTP' -Force`; remove the two hosts-file lines.
2. **SRV-VPN01:** revert checkpoint `pre-lab-03-03-02`, or `Uninstall-RemoteAccess -VpnType Vpn -Force`, remove the certificate from `Cert:\LocalMachine\My`
   and `Uninstall-WindowsFeature DirectAccess-VPN,Routing,Web-Server`.
3. **SRV-NPS01:** delete the three VPN network policies in the console, `Remove-NpsRadiusClient -Name SRV-VPN01`, re-enable the default RRAS policy if you need it;
   or `Import-NpsConfiguration` the backup taken in lab 03-03.
4. **DC01:** remove the groups `VPN-Staff`/`VPN-Contractors`, unpublish the `CORP-VPN-Server` template (`Remove-CATemplate -Name CORP-VPN-Server -Force`),
   revoke the issued VPN certificate if the CA is reused, and remove the extra HTTP CDP only if no other lab needs it.
5. **R1:** `write erase`, `reload`. **Emulator project:** delete in `python3 tools/gns3_launcher.py` or rebuild with
   `python3 tools/gns3_lab.py build <lab-dir> --server http://<gns3>:80 --replace`; CML/EVE-NG: stop, wipe and delete the lab.
