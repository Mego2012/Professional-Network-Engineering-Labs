# 03-03 — NPS (RADIUS) and Remote Access

**Scope:** Modern — Windows Server 2022/2025; AZ-802 skill area "Manage Windows Server networking (remote access, NPS)"; Legacy MCSA mapping: 70-741 (Implement network connectivity and remote access solutions; Implement NPS).

| Technology | Status (checked 2026-11-28) |
|---|---|
| NPS as RADIUS server/proxy | Current; in-box role (Network Policy and Access Services) |
| RRAS VPN (SSTP, IKEv2, L2TP/IPsec) | Current; PPTP deprecated and insecure — do not deploy |
| Always On VPN (device + user tunnels, Intune/ProfileXML) | **Modern** remote-access design for Windows clients |
| DirectAccess | **Legacy** — Microsoft no longer recommends it for new deployments and lists it as deprecated; migrate to Always On VPN (or cloud ZTNA such as Entra Private Access) |
| Routing and NAT in RRAS | Current but niche (labs, small sites) |

## Learning Objectives

- Explain the RADIUS model (client = NAS, server, proxy), ports 1812/1813, shared secrets and the role of EAP.
- Install NPS, register it in AD, define RADIUS clients and build connection request and network policies.
- Configure a Cisco switch as a RADIUS client for 802.1X port authentication with dynamic VLAN assignment and for device-administration logins.
- Choose between PEAP-MSCHAPv2, EAP-TLS and PEAP-TLS and explain certificate requirements.
- Deploy RRAS as an SSTP/IKEv2 VPN server that uses NPS for authorization, and describe Always On VPN as the modern client design.
- Configure RRAS routing and NAT and recognise DirectAccess as legacy.
- Troubleshoot authentication with NPS event IDs 6272/6273 and reason codes.

## Exam Mapping

| Track | Area | Notes |
|---|---|---|
| Legacy — MCSA 70-741 (retired 2021-01-31) | Implement NPS (RADIUS, templates, policies, certificates); Implement VPN and DirectAccess; Implement routing and NAT | DirectAccess content is legacy |
| Modern — AZ-802 *Windows Server Administrator Associate* | Networking skill area: implement remote access (VPN/Always On VPN, NPS), hybrid connectivity (Azure VPN Gateway, Azure Network Adapter) | Confirm current objective wording on learn.microsoft.com |

## Key Concepts

### RADIUS roles

| Term | Meaning | In this module |
|---|---|---|
| Supplicant | Device requesting access | Windows client with Wired AutoConfig service |
| Authenticator / NAS / RADIUS client | Device enforcing access, relays EAP inside RADIUS | Cisco switch, RRAS server, wireless controller |
| Authentication server | Validates credentials and returns attributes | NPS on SRV-NPS01 |
| RADIUS proxy | Forwards requests to remote RADIUS server groups by realm/attribute | NPS with connection request policies |

RADIUS uses UDP **1812** (auth) and **1813** (accounting); NPS also listens on legacy 1645/1646. The **shared secret** authenticates the NAS-to-server leg and obfuscates the User-Password attribute; it must be long and random, unique per client.

```mermaid
sequenceDiagram
    participant PC as CL01 (supplicant)
    participant SW as ASW1 (authenticator)
    participant NPS as SRV-NPS01 (NPS)
    participant DC as DC01 (AD)
    PC->>SW: EAPOL-Start
    SW->>PC: EAP-Request/Identity
    PC->>SW: EAP-Response/Identity (CORP\user or host/CL01)
    SW->>NPS: Access-Request (EAP-Message, NAS-Port-Type=Ethernet)
    NPS-->>PC: PEAP TLS tunnel (server certificate), inner MSCHAPv2 or TLS
    NPS->>DC: Verify account, groups, dial-in property
    NPS->>SW: Access-Accept + Tunnel-Type=VLAN, Tunnel-Medium-Type=802, Tunnel-Pvt-Group-ID=10
    SW->>PC: EAP-Success, port authorized in VLAN 10
```

### NPS policy processing

1. **Connection Request Policies (CRP)** — decide whether the request is processed locally or forwarded (proxy). The default CRP "Use Windows authentication for all users" processes locally.
2. **Network Policies (NP)** — evaluated in processing order; the **first policy whose conditions match** is applied (Grant or Deny), then constraints are checked. If constraints fail, the request is rejected — evaluation does not continue to the next policy.
3. **Account dial-in property** — the user/computer object's *Network Access Permission*: *Control access through NPS Network Policy* (default) defers to the policy; *Allow* / *Deny* override the policy's permission.

| Policy element | Examples |
|---|---|
| Conditions | Windows Groups, Machine Groups, NAS Port Type (Ethernet, Wireless-IEEE 802.11, Virtual (VPN)), Client IPv4 Address, Day and time, Called-Station-ID |
| Constraints | Authentication methods (EAP types), idle timeout, session timeout, NAS port type |
| Settings | RADIUS standard attributes (Tunnel-*, Service-Type, Framed-*), vendor-specific (Cisco-AV-Pair), encryption, IP filters |

### EAP methods

| Method | Client credential | Server credential | Notes |
|---|---|---|---|
| PEAP-MSCHAPv2 | Username/password (or computer account password) | Server certificate trusted by clients | Easy; vulnerable to credential capture if clients do not validate the server certificate |
| EAP-TLS | Client certificate | Server certificate | Strongest; needs PKI auto-enrolment ([PKI module](../../05-security-and-troubleshooting/03-pki-and-certificates/README.md)) |
| PEAP-TLS (PEAP with EAP-TLS inner) | Client certificate | Server certificate | Used by Always On VPN user tunnels |

Credential Guard (enabled by default on Windows 11 22H2+ Enterprise) blocks MSCHAPv2 single sign-on with saved credentials — another reason to move to EAP-TLS.

### Cisco 802.1X essentials

- `aaa new-model`, a RADIUS server definition with the shared secret, `aaa authentication dot1x`, `aaa authorization network` (needed for VLAN assignment) and `dot1x system-auth-control`.
- Per port: `authentication port-control auto`, `dot1x pae authenticator`. Fallback with `authentication event no-response action authorize vlan <guest>` and `authentication event fail action authorize vlan <restricted>`. MAB (`mab`) for printers that have no supplicant.
- IOS-XE 16.x+ on Catalyst 9000 can use the newer IBNS 2.0 (`policy-map type control subscriber`) syntax; the legacy `authentication` commands shown here still work with `authentication display legacy`.

### RRAS VPN

| Protocol | Transport | Notes |
|---|---|---|
| IKEv2 | UDP 500/4500, IPsec ESP | Preferred; supports MOBIKE (network roaming); machine certificate or EAP |
| SSTP | TCP 443 (TLS) | Traverses almost any firewall; server certificate with Server Authentication EKU whose subject matches the public name |
| L2TP/IPsec | UDP 500/4500/1701 | Legacy; pre-shared key or certificate |
| PPTP | TCP 1723, GRE | **Insecure — do not use** |

RRAS can authenticate locally (Windows authentication) or forward to NPS (RADIUS authentication). In a two-NIC design, the external NIC faces the perimeter and the internal NIC the corporate LAN; clients receive addresses from a static pool or via DHCP relay.

**Always On VPN** (modern): a *device tunnel* (IKEv2, machine certificate, connects before logon, limited to management servers) and a *user tunnel* (IKEv2 or SSTP, PEAP-TLS) deployed by Intune or ProfileXML; RRAS or a third-party gateway provides the head end and NPS performs authorization. **DirectAccess** (legacy) used IPv6 transition technologies (IP-HTTPS, Teredo, 6to4) and was domain-joined/Enterprise-only; do not design new solutions with it.

### Routing and NAT with RRAS

RRAS can act as a LAN router (static routes, RIPv2) and as a NAT device for lab or small-branch Internet access (`Install-RemoteAccess -VpnType RoutingOnly`, then `netsh routing ip nat`). For anything beyond a lab, a dedicated router/firewall is preferable.

## Configuration Reference

```powershell
# NPS role and AD registration (adds the computer to 'RAS and IAS Servers')
Install-WindowsFeature -Name NPAS -IncludeManagementTools
netsh ras add registeredserver domain=corp.example.com server=SRV-NPS01

# RADIUS client (shared secret entered at runtime; the cmdlet takes a string)
$s = Read-Host -AsSecureString 'Shared secret for ASW1'
$b = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($s)
New-NpsRadiusClient -Name 'ASW1' -Address '10.0.100.5' -SharedSecret ([Runtime.InteropServices.Marshal]::PtrToStringBSTR($b))
[Runtime.InteropServices.Marshal]::ZeroFreeBSTR($b)

Get-NpsRadiusClient
Export-NpsConfiguration -Path 'C:\NPS\nps-backup.xml'      # contains secrets — protect the file
Import-NpsConfiguration -Path 'C:\NPS\nps-backup.xml'      # restore / copy to a second NPS

# Accounting to text log (or SQL Server)
netsh nps show config

# RRAS VPN server (two NICs), SSTP + IKEv2, RADIUS authentication to NPS
Install-WindowsFeature -Name RemoteAccess, DirectAccess-VPN, Routing -IncludeManagementTools
Install-RemoteAccess -VpnType Vpn
Set-VpnAuthProtocol -UserAuthProtocolAccepted EAP -TunnelAuthProtocolsAdvertised Certificates `
    -RootCertificateNameToAccept (Get-ChildItem Cert:\LocalMachine\Root | Where-Object Subject -like '*CORP-ROOT-CA*')
Set-RemoteAccess -SslCertificate (Get-ChildItem Cert:\LocalMachine\My | Where-Object Subject -eq 'CN=vpn.corp.example.com')
Set-VpnIPAddressAssignment -IPAssignmentMethod StaticPool -IPAddressRange 10.0.150.10,10.0.150.200
Add-RemoteAccessRadius -ServerName '10.0.100.30' -SharedSecret $plainSecret -Purpose Authentication
# Alternatively pass -RadiusServer/-SharedSecret directly to Install-RemoteAccess -VpnType Vpn
Get-RemoteAccess | Select-Object VpnStatus, VpnS2SStatus, SslCertificate
Get-VpnServerConfiguration

# Routing-only RRAS with NAT (lab Internet edge)
Install-RemoteAccess -VpnType RoutingOnly
netsh routing ip nat install
netsh routing ip nat add interface name="External" mode=full
netsh routing ip nat add interface name="Internal" mode=private
```

Cisco switch (IOS 15.2 legacy syntax), see the lab's full configuration:

```text
aaa new-model
radius server NPS01
 address ipv4 10.0.100.30 auth-port 1812 acct-port 1813
 key CHANGE_ME_LAB_ONLY
aaa group server radius RADIUS-NPS
 server name NPS01
 ip radius source-interface Vlan100
aaa authentication login VTY-AUTH group RADIUS-NPS local
aaa authentication dot1x default group RADIUS-NPS
aaa authorization network default group RADIUS-NPS
aaa accounting dot1x default start-stop group RADIUS-NPS
dot1x system-auth-control
interface GigabitEthernet1/0/1
 switchport mode access
 authentication port-control auto
 dot1x pae authenticator
```

## Verification Commands

| Command | Look for |
|---|---|
| `Get-NpsRadiusClient` | Each NAS listed with the correct address; `Enabled True` |
| `Get-WinEvent -FilterHashtable @{LogName='Security'; Id=6272,6273}` | 6272 = access granted (policy name), 6273 = denied (Reason Code) |
| `netsh nps show config` | CRPs, NPs, processing order |
| `Get-ADGroupMember 'RAS and IAS Servers'` | NPS computer account present (can read dial-in properties) |
| `auditpol /get /subcategory:"Network Policy Server"` | Success and Failure auditing enabled |
| `show authentication sessions interface Gi1/0/1 details` (IOS) | Status Authorized, method dot1x, Vlan Policy 10 |
| `show dot1x interface Gi1/0/1 details` | PAE state, supplicant MAC |
| `show aaa servers` | RADIUS server UP, request/accept/reject counters |
| `test aaa group RADIUS-NPS <user> <password> new-code` | Quick RADIUS test from the switch (lab only) |
| `Get-RemoteAccessConnectionStatistics` | Connected VPN users |
| `Get-VpnServerConfiguration` | Enabled tunnel types, auth methods |
| Client: `netsh lan show interfaces`, Wired-AutoConfig/Operational log | 802.1X state, EAP failure reason |

## Troubleshooting

| Symptom | Likely cause | Diagnostic |
|---|---|---|
| Switch shows RADIUS server DEAD, NPS logs nothing | UDP 1812 blocked, wrong server IP, NAS source IP not a RADIUS client | `show aaa servers`; NPS firewall rule *Network Policy Server (RADIUS Authentication - UDP-In)*; event 13 (*request from unknown client*) |
| Event 18 / "Access-Request from client had invalid Message Authenticator" | Shared secret mismatch | Re-enter secret on both sides |
| Event 6273 reason 48 | Request did not match any network policy (wrong NAS Port Type or group) | Compare conditions with request attributes in event |
| Event 6273 reason 66 | Authentication method in policy constraints does not match the client's EAP type | Policy constraints vs client settings |
| Event 6273 reason 16 / 265 | Bad credentials / certificate chain not trusted by NPS | Check user, CA, CRL reachability |
| Event 6273 reason 22 | Client could not be authenticated because the EAP type cannot be processed (no server certificate) | Enrol NPS certificate (Server Authentication EKU) |
| User authenticated but lands in wrong VLAN | Missing Tunnel-* attributes or `aaa authorization network` | `show authentication sessions ... details` |
| VPN connects but no LAN access | No route back to VPN pool, NAT, or static pool overlaps LAN | `Get-VpnIPAddressAssignment`, routing table |
| SSTP error 0x80092013 | Client cannot reach CRL of the server certificate | Publish CRL on a reachable HTTP CDP |

## Knowledge Check

**Q1.** What is the difference between a connection request policy and a network policy?

<details><summary>Answer</summary>

A connection request policy decides *where* the request is processed — locally or forwarded to a remote RADIUS server group. A network policy, applied only to locally processed requests, decides *whether* access is granted and with which constraints and attributes.

</details>

**Q2.** Network policies P1 (deny, group Contractors) and P2 (grant, group Domain Users) exist in that order. A contractor is also in Domain Users. What happens?

<details><summary>Answer</summary>

Access is denied. NPS applies the first policy whose conditions match (P1); it does not continue to P2. Processing order is critical.

</details>

**Q3.** Which three RADIUS attributes assign a VLAN to an 802.1X session?

<details><summary>Answer</summary>

Tunnel-Type = Virtual LANs (VLAN, value 13), Tunnel-Medium-Type = 802 (value 6), and Tunnel-Pvt-Group-ID = VLAN ID or name. The switch also needs `aaa authorization network default group <radius-group>`.

</details>

**Q4.** Why should every RADIUS client have a unique shared secret?

<details><summary>Answer</summary>

The secret authenticates the NAS and protects password attributes. Reusing it means compromise of one device (config backup leak) allows impersonating every NAS and attacking captured RADIUS traffic for all of them.

</details>

**Q5.** Why is SSTP useful and what certificate requirement does it have?

<details><summary>Answer</summary>

SSTP runs over TCP 443, so it works through restrictive firewalls and proxies. The VPN server needs a certificate with the Server Authentication EKU whose subject/SAN matches the name clients connect to, issued by a CA the clients trust, with a reachable CRL.

</details>

**Q6.** What does the NPS event reason code 48 mean?

<details><summary>Answer</summary>

"The connection request did not match any configured network policy." Check the policy conditions (NAS Port Type, Windows group, client IP) against the request.

</details>

**Q7.** Why is DirectAccess labelled legacy, and what replaces it?

<details><summary>Answer</summary>

DirectAccess depends on IPv6 transition technologies, works only for domain-joined Enterprise clients and is no longer recommended or developed by Microsoft. Always On VPN (device and user tunnels, managed by Intune) replaces it on-premises; cloud ZTNA services are another modern option.

</details>

**Q8.** What extra AAA command is needed on a Cisco switch to allow SSH logins authenticated by NPS at privilege 15?

<details><summary>Answer</summary>

`aaa authorization exec <list> group <radius-group> local` applied to the VTY lines, with NPS returning Service-Type = Administrative or the Cisco-AV-Pair `shell:priv-lvl=15`.

</details>

**Q9.** How do you make NPS readable for dial-in properties of users in a domain?

<details><summary>Answer</summary>

Register NPS in Active Directory (`netsh ras add registeredserver` or the NPS console), which adds its computer account to the *RAS and IAS Servers* group in that domain.

</details>

## Labs

| Lab | Level | Purpose |
|---|---|---|
| [win-lab-03-03-nps-8021x-radius](labs/win-lab-03-03-nps-8021x-radius/README.md) | Fundamentals | First NPS deployment: RADIUS client, wired 802.1X (PEAP-MSCHAPv2) with dynamic VLAN and guest fallback, RADIUS-based switch device administration |
| [win-lab-03-03-02-rras-ikev2-sstp-vpn-nps](labs/win-lab-03-03-02-rras-ikev2-sstp-vpn-nps/README.md) | Intermediate | RRAS remote-access VPN (IKEv2 with custom IPsec policy, SSTP fallback) authenticated by NPS policies per group, AD CS certificates with an Internet-reachable CRL, IOSv edge ACL |
| [win-lab-03-03-03-radius-8021x-fault-hunt](labs/win-lab-03-03-03-radius-8021x-fault-hunt/README.md) | Advanced | Redundant NPS pair and a six-fault hunt: RADIUS source address, backup server address, secret mismatch, friendly-name condition, supplicant certificate trust, VLAN attribute |

Related: [Windows Firewall](../04-windows-firewall/README.md), [PKI and certificates](../../05-security-and-troubleshooting/03-pki-and-certificates/README.md), ENCOR [network security](../../../ccnp-enterprise/encor/14-network-security/README.md).

### References

- Microsoft Learn — Network Policy Server: <https://learn.microsoft.com/windows-server/networking/technologies/nps/nps-top>
- Microsoft Learn — Always On VPN: <https://learn.microsoft.com/windows-server/remote/remote-access/overview-always-on-vpn>
- Microsoft Learn — RemoteAccess PowerShell module: <https://learn.microsoft.com/powershell/module/remoteaccess/>
- Cisco — IEEE 802.1X port-based authentication configuration guide (Catalyst): <https://www.cisco.com/c/en/us/support/switches/index.html>
- RFC 2865 (RADIUS), RFC 2866 (accounting), RFC 3579 (RADIUS EAP), RFC 3580 (802.1X RADIUS usage), RFC 5216 (EAP-TLS)

## ملخص بالعربية

يعمل **NPS** في Windows Server كخادم RADIUS: الجهاز الشبكي (مثل محوّل Cisco أو خادم VPN) هو RADIUS client يرسل طلبات المصادقة على المنفذ UDP 1812 والمحاسبة على 1813، ويتم التحقق منه بـ shared secret يجب أن يكون فريداً لكل جهاز.

تُعالج الطلبات أولاً عبر **Connection Request Policies** (محلياً أو تمرير إلى خادم آخر)، ثم عبر **Network Policies** بالترتيب، وأول سياسة تتطابق شروطها هي التي تُطبق. في 802.1X يُرسل NPS السمات Tunnel-Type وTunnel-Medium-Type وTunnel-Pvt-Group-ID لوضع المستخدم في الـ VLAN المناسبة. طريقة PEAP-MSCHAPv2 سهلة لكن EAP-TLS بالشهادات أقوى.

خادم **RRAS** يقدم VPN عبر IKEv2 وSSTP (منفذ 443)، ويمكنه استخدام NPS للتفويض. الحل الحديث للعملاء هو **Always On VPN**، أما **DirectAccess** فهو تقنية قديمة (legacy) لا يُنصح بها. للتشخيص راجع الأحداث 6272 (سماح) و6273 (رفض مع Reason Code) في سجل Security، و`show authentication sessions` على المحوّل.
