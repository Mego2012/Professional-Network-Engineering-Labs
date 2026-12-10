# 03-04 — Windows Defender Firewall with Advanced Security

**Scope:** Modern — Windows Server 2022/2025; AZ-802 skill area "Secure Windows Server (firewall, connection security)"; Legacy MCSA mapping: 70-741 / 70-740 (network security, Windows Firewall, IPsec) and 70-744.

> Windows Defender Firewall and connection security rules are current technology. Some older
> IPsec features (Network Access Protection, IPsec-based "server and domain isolation" built by
> the IPsec Policy snap-in for Windows XP) are legacy; use the WFAS / NetSecurity tooling shown here.

## Learning Objectives

- Explain the three firewall profiles and how Network Location Awareness (NLA) selects the Domain profile.
- Create, scope and order inbound/outbound rules with `New-NetFirewallRule`, and explain rule precedence (block vs allow, authenticated bypass).
- Deploy firewall rules and profile settings through Group Policy, including rule merging (`AllowLocalFirewallRules`).
- Build connection security (IPsec) rules for domain/server isolation and combine them with "allow if secure" firewall rules.
- Enable and read firewall logging and use it, plus `Get-NetFirewallRule` filters, to troubleshoot blocked services.

## Exam Mapping

| Track | Area | Notes |
|---|---|---|
| Legacy — MCSA 70-740/70-741 (retired 2021-01-31) | Configure Windows Firewall, connection security rules, IPsec; firewall profiles via GPO | Historical mapping; deeper IPsec content was in 70-744 |
| Modern — AZ-802 *Windows Server Administrator Associate* | Secure Windows Server: configure Windows Defender Firewall, connection security rules, domain isolation | Confirm current objective wording on learn.microsoft.com |

## Key Concepts

### Profiles and Network Location Awareness

| Profile | Selected when | Typical policy |
|---|---|---|
| Domain | The NLA service can authenticate to a DC of the computer's domain over that interface (LDAP to a DC found via DNS) | Allow management traffic from internal ranges |
| Private | User/admin marked the network private | Rare on servers |
| Public | Default for any unidentified network | Most restrictive |

Each interface has its own category, and each active profile applies to the traffic on its interface. A server that cannot reach a DC at boot (DNS misconfigured, DC down, NIC binding order) falls back to **Public**, and rules scoped only to *Domain* stop matching — one of the most common "service suddenly blocked" causes. `Get-NetConnectionProfile` shows the category; restarting the *NlaSvc* service or disabling/enabling the NIC re-runs detection.

### Rule processing

```mermaid
flowchart TD
    P["Inbound packet"] --> A{"Matches an<br/>authenticated-bypass rule<br/>(Allow if secure + override)?"}
    A -- yes --> ALLOW["Allow"]
    A -- no --> B{"Matches a<br/>Block rule?"}
    B -- yes --> BLOCK["Drop (logged if LogBlocked)"]
    B -- no --> C{"Matches an<br/>Allow rule?"}
    C -- yes --> ALLOW
    C -- no --> D{"Profile default<br/>inbound action"}
    D -- "Block (default)" --> BLOCK
    D -- Allow --> ALLOW
```

- There is **no rule order** in WFAS: explicit block beats allow, except an allow rule with *Override block rules* (requires IPsec authentication).
- A rule matches only if *all* its conditions match: profile, program/service, protocol, local/remote port, local/remote address, interface type, authorized users/computers.
- Rules from all sources are merged: local store + every GPO. Set `AllowLocalFirewallRules False` in a GPO to ignore locally-created rules (stops software installers from opening ports), and `AllowLocalIPsecRules False` similarly.
- Predefined rule groups (`-DisplayGroup 'File and Printer Sharing'`, `'Remote Desktop'`, `'Windows Remote Management'`) are the cleanest way to enable role traffic.

### Policy stores

| Store | Meaning |
|---|---|
| `PersistentStore` | Local rules (default for cmdlets) |
| `ActiveStore` | Effective merged policy (read-only) — what is enforced |
| `RSOP` | Rules from GPOs (read-only) |
| `<domain>\<GPO name>` | Edit a GPO directly; use `Open-NetGPO`/`Save-NetGPO` to batch changes in one session |

### Connection security rules (IPsec)

Connection security rules define *how* two computers authenticate and protect traffic; firewall rules define *whether* traffic is allowed.

| Rule type | Use |
|---|---|
| Isolation | Require/request authentication for all traffic matching endpoints (domain or server isolation) |
| Authentication exemption | Exempt infrastructure (DCs, DHCP, DNS) from IPsec requirements |
| Server-to-server | Protect traffic between specific endpoints |
| Tunnel | Gateway-to-gateway IPsec tunnel (rare; use RRAS or a firewall instead) |

Authentication modes: *Request inbound and outbound* (deploy first, no breakage), *Require inbound, request outbound* (enforcement on servers), *Require both*. Authentication methods: computer Kerberos v5 (default), computer certificate, NTLMv2, user Kerberos (second authentication). Main mode negotiates the IKE/AuthIP SA; quick mode negotiates ESP/AH for data. Microsoft's guidance is to use ESP (integrity or encryption), not AH, so traffic passes through NAT.

Firewall rules can then say **Allow the connection if it is secure** (`-Authentication Required`, optionally `-Encryption Required`) and restrict to authorized computers/users (`-RemoteMachine`/`-RemoteUser` SDDL), giving group-based access control at the host.

### Logging

Per profile: `LogFileName` (default `%systemroot%\system32\LogFiles\Firewall\pfirewall.log`), `LogMaxSizeKilobytes` (max 32767), `LogAllowed`, `LogBlocked`, `LogIgnored`. The log is W3C-style: `date time action protocol src-ip dst-ip src-port dst-port size tcpflags ... path`. For richer data enable auditing of *Filtering Platform Packet Drop* / *Connection* (events 5152/5157 dropped, 5156 allowed) — noisy, enable briefly.

## Configuration Reference

```powershell
# Profile baseline (local)
Set-NetFirewallProfile -Profile Domain,Private,Public -Enabled True -DefaultInboundAction Block -DefaultOutboundAction Allow
Set-NetFirewallProfile -Profile Domain -LogBlocked True -LogMaxSizeKilobytes 16384 `
    -LogFileName '%systemroot%\system32\LogFiles\Firewall\pfirewall.log'

# Simple rules
New-NetFirewallRule -DisplayName 'APP HTTPS 8443 from clients' -Direction Inbound -Protocol TCP -LocalPort 8443 `
    -RemoteAddress 10.0.10.0/24,10.0.100.0/24 -Profile Domain -Action Allow -Group 'Corp App'
New-NetFirewallRule -DisplayName 'Block SMBv1 legacy NetBIOS' -Direction Inbound -Protocol TCP -LocalPort 139 -Action Block
Enable-NetFirewallRule -DisplayGroup 'Remote Desktop'
Set-NetFirewallRule -DisplayGroup 'Windows Remote Management' -RemoteAddress 10.0.100.0/24 -Profile Domain

# GPO-based deployment in a single session
$gpoName = 'corp.example.com\SEC-Firewall-AppServers'
$session = Open-NetGPO -PolicyStore $gpoName
Set-NetFirewallProfile -GPOSession $session -Profile Domain -Enabled True -DefaultInboundAction Block `
    -AllowLocalFirewallRules False -LogBlocked True
New-NetFirewallRule -GPOSession $session -DisplayName 'APP 8443 secure only' -Direction Inbound -Protocol TCP `
    -LocalPort 8443 -Profile Domain -Action Allow -Authentication Required -Encryption Required
Save-NetGPO -GPOSession $session

# IPsec: AES-256/SHA-256 ESP quick mode, require inbound / request outbound for TCP 8443
$qm = New-NetIPsecQuickModeCryptoProposal -Encapsulation ESP -Encryption AES256 -ESPHash SHA256
$qmSet = New-NetIPsecQuickModeCryptoSet -DisplayName 'ESP-AES256-SHA256' -Proposal $qm -PolicyStore $gpoName
New-NetIPsecRule -DisplayName 'Require IPsec to APP 8443' -InboundSecurity Require -OutboundSecurity Request `
    -Protocol TCP -LocalPort 8443 -QuickModeCryptoSet $qmSet.Name -PolicyStore $gpoName

# Exempt DCs from IPsec requirements
New-NetIPsecRule -DisplayName 'Exempt DCs' -RemoteAddress 10.0.100.10,10.0.100.11 -InboundSecurity None `
    -OutboundSecurity None -Mode Transport -PolicyStore $gpoName
```

`netsh advfirewall` still works (`netsh advfirewall show allprofiles`, `netsh advfirewall export C:\fw.wfw`) and is handy for backup/restore of the whole policy.

## Verification Commands

| Command | Look for |
|---|---|
| `Get-NetConnectionProfile` | `NetworkCategory DomainAuthenticated` on LAN interfaces |
| `Get-NetFirewallProfile -PolicyStore ActiveStore` | Effective enabled state, defaults, logging, `AllowLocalFirewallRules` |
| `Get-NetFirewallRule -PolicyStore ActiveStore -Enabled True -Direction Inbound \| Where-Object DisplayName -like '*8443*'` | Rule present from the GPO (`PolicyStoreSourceType GroupPolicy`) |
| `Get-NetFirewallRule -DisplayName 'APP 8443 secure only' \| Get-NetFirewallPortFilter` | Protocol/port as intended |
| `Get-NetFirewallRule ... \| Get-NetFirewallAddressFilter` / `Get-NetFirewallSecurityFilter` | Scope and authentication requirements |
| `Show-NetFirewallRule` | Full dump including filters |
| `Get-NetIPsecMainModeSA`, `Get-NetIPsecQuickModeSA` | Security associations exist between the peers |
| `Test-NetConnection srv-app01 -Port 8443` | `TcpTestSucceeded True` |
| `Get-Content $env:SystemRoot\System32\LogFiles\Firewall\pfirewall.log -Tail 20` | DROP lines for blocked attempts |
| `gpresult /h report.html` | GPO applied to the computer |

## Troubleshooting

| Symptom | Likely cause | Diagnostic |
|---|---|---|
| Service reachable after reboot only sometimes | NIC came up as Public (DC not reachable at boot); rules scoped to Domain | `Get-NetConnectionProfile`; DNS on the NIC; restart NlaSvc |
| Rule created locally has no effect | GPO sets `AllowLocalFirewallRules False` | `Get-NetFirewallProfile -PolicyStore ActiveStore` |
| Allow rule exists but traffic dropped | Matching block rule elsewhere, wrong profile, `-Program` path mismatch, remote address scope | `Get-NetFirewallRule -PolicyStore ActiveStore -Action Block`, pfirewall.log |
| "Allow if secure" rule blocks everyone | No connection security rule on the client (no SA) or encryption required but quick mode integrity-only | `Get-NetIPsecQuickModeSA` on both sides |
| IPsec breaks DC/DNS traffic | No authentication exemption for infrastructure | Add exemption rule |
| No log file written | Logging disabled for active profile or folder ACL (MpsSvc needs write) | `Get-NetFirewallProfile`, folder permissions |

## Knowledge Check

**Q1.** A domain server's file shares become unreachable after a power cut, though the firewall GPO allows SMB on the Domain profile. Why?

<details><summary>Answer</summary>

The server probably booted before the DCs and NLA classified the network as Public; Domain-profile rules no longer match. Restore DC/DNS availability and restart NlaSvc or the NIC to re-detect.

</details>

**Q2.** An allow rule and a block rule both match a packet. Which wins?

<details><summary>Answer</summary>

The block rule, unless the allow rule requires IPsec authentication and has *Override block rules* (authenticated bypass) set.

</details>

**Q3.** What does `AllowLocalFirewallRules False` in a GPO do?

<details><summary>Answer</summary>

The computer ignores rules in its local persistent store and enforces only GPO-delivered rules (plus predefined rules enabled by GPO). Local administrators and installers can still create rules, but they have no effect.

</details>

**Q4.** What is the difference between a firewall rule and a connection security rule?

<details><summary>Answer</summary>

A connection security rule negotiates IPsec authentication and protection between endpoints; it does not permit traffic. A firewall rule permits or blocks traffic and can require that the traffic is authenticated/encrypted by an existing IPsec SA.

</details>

**Q5.** Why deploy isolation rules in "request" mode first?

<details><summary>Answer</summary>

Request mode attempts IPsec but falls back to clear text, so you can verify SAs form (`Get-NetIPsecMainModeSA`) without breaking communication; then switch servers to Require inbound.

</details>

**Q6.** Which PowerShell store shows the effective merged firewall policy?

<details><summary>Answer</summary>

`ActiveStore` — e.g. `Get-NetFirewallRule -PolicyStore ActiveStore`.

</details>

**Q7.** Why use `Open-NetGPO` / `Save-NetGPO` instead of `-PolicyStore` on each command?

<details><summary>Answer</summary>

Each `-PolicyStore` call reads and writes the GPO separately (slow, many SYSVOL writes, risk of conflicts). A GPO session caches all changes locally and commits them once.

</details>

**Q8.** Which audit events reveal a packet dropped by WFP?

<details><summary>Answer</summary>

Security events 5152 (packet dropped) and 5157 (connection blocked), generated when *Audit Filtering Platform Packet Drop/Connection* is enabled; 5156 records allowed connections.

</details>

## Labs

| Lab | Level | Purpose |
|---|---|---|
| [win-lab-03-04-firewall-gpo-ipsec](labs/win-lab-03-04-firewall-gpo-ipsec/README.md) | Fundamentals | Firewall baseline by GPO, application port 8443 allowed only to APP-Clients computers over IPsec ESP, dropped-traffic logging |
| [win-lab-03-04-02-role-based-firewall-policy](labs/win-lab-03-04-02-role-based-firewall-policy/README.md) | Intermediate | Layered baseline + per-role GPOs, management plane only from the MGMT subnet, outbound default-deny on the web tier, dropped-packet logging and WFP audit events |
| [win-lab-03-04-03-firewall-outage-hunt](labs/win-lab-03-04-03-firewall-outage-hunt/README.md) | Advanced | Six-fault outage hunt: network profile from bad DNS, mis-scoped allow rule, GPO block precedence, IPsec Require without a peer, outbound default block, disabled logging |

Related: [Group Policy](../../02-active-directory/03-group-policy/README.md), [hardening and security policies](../../05-security-and-troubleshooting/01-hardening-and-security-policies/README.md), [auditing and event logs](../../05-security-and-troubleshooting/04-auditing-and-event-logs/README.md).

### References

- Microsoft Learn — Windows Firewall overview: <https://learn.microsoft.com/windows/security/operating-system-security/network-security/windows-firewall/>
- Microsoft Learn — NetSecurity PowerShell module: <https://learn.microsoft.com/powershell/module/netsecurity/>
- Microsoft Learn — Domain isolation policy design: <https://learn.microsoft.com/windows/security/operating-system-security/network-security/windows-firewall/>
- RFC 4301 (IPsec architecture), RFC 4303 (ESP), RFC 7296 (IKEv2)

## ملخص بالعربية

جدار الحماية في Windows يعمل بثلاثة ملفات تعريف: **Domain** وPrivate وPublic. يختار خدمة NLA ملف Domain فقط إذا استطاع الخادم الوصول إلى وحدة تحكم بالمجال، وإلا يصبح Public وتتوقف القواعد المحددة لـ Domain عن العمل — وهذا سبب شائع لانقطاع الخدمات بعد إعادة التشغيل.

لا يوجد ترتيب للقواعد: قاعدة **Block** تتغلب على Allow، إلا إذا كانت قاعدة Allow تتطلب مصادقة IPsec مع خيار override. تُنشأ القواعد بالأمر `New-NetFirewallRule`، وتُنشر مركزياً عبر GPO باستخدام `Open-NetGPO` و`Save-NetGPO`، ويمكن منع القواعد المحلية بالخيار `AllowLocalFirewallRules False`.

قواعد **Connection Security** (IPsec) تحدد طريقة المصادقة والتشفير بين الأجهزة (Kerberos أو شهادات)، بينما قواعد الجدار الناري تحدد السماح أو المنع، ويمكن أن تشترط أن يكون الاتصال آمناً ومن مجموعة أجهزة محددة. للتشخيص استخدم `Get-NetConnectionProfile` و`Get-NetFirewallRule -PolicyStore ActiveStore` وملف السجل pfirewall.log.
