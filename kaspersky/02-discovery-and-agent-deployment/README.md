# Module 02 — Device Discovery and Network Agent Deployment

**Scope:** Modern — Kaspersky Security Center 15.1 for Windows, Network Agent and Kaspersky Endpoint Security for Windows 12.x. Facts checked 2026-12-03; confirm menus and defaults in the help for your build.

A device is only *managed* when its **Network Agent** is installed and
connected to the Administration Server. This module covers how KSC finds
devices, how to get them into the right **administration groups**, and the
four practical ways to install Network Agent and KES: remote installation
tasks (push), Active Directory Group Policy, stand-alone packages, and
manual/scripted installation. It finishes with the client prerequisites for
push installation and the `klnagchk` utility that every KSC administrator
uses to check agent connectivity.

## Learning Objectives

- Configure device discovery by Active Directory, Windows network polling and IP ranges, and explain what each method finds.
- Design an administration group tree and create **moving rules** that place unassigned devices automatically.
- Distinguish installation packages, stand-alone packages and published packages, and choose a deployment method per scenario.
- Prepare Windows clients for push installation (admin share, firewall rules, credentials, UAC remote restrictions) and test readiness with PowerShell.
- Deploy Network Agent and KES with a remote installation task and with an AD Group Policy.
- Check Network Agent connectivity with `klnagchk` and interpret its output.

## Exam Mapping

No public exam code exists for KSC. The topics map to the device discovery and
deployment chapters of Kaspersky's official KSC administration training. See
<https://www.kaspersky.com/enterprise-security/training> for the current course
catalogue.

| Training area | This module |
|---|---|
| Network poll and device discovery | Key Concepts — Discovery |
| Administration groups and moving rules | Key Concepts — Groups |
| Deployment of Network Agent and protection | Key Concepts — Deployment methods; Lab 02-01 |

## Key Concepts

### Discovery

| Method | How it works | Finds | Notes |
|---|---|---|---|
| **Active Directory polling** | LDAP query of the domain (or selected OUs) | Computer accounts, OU path | Fast and reliable in domains; finds objects even when the device is off. Stale accounts appear too. |
| **Windows network polling** | Quick and full polls of Windows domains/workgroups (legacy NetBIOS browsing) | Devices that announce themselves | Depends on legacy browsing that modern Windows often disables; least reliable. |
| **IP range polling** | Probes addresses in configured ranges (ICMP/ name resolution) | Any responding host | Use for workgroups and non-domain segments; keep ranges tight. |
| **Zeroconf / network segments** | Available in some versions/editions for IPv6 or specific networks | — | Check the help for your version. |

Discovered devices land in **Unassigned devices**. Nothing is deployed to them
until you move them to a managed group or target them in a task.

### Administration groups and moving rules

```mermaid
flowchart TB
    MD["Managed devices (root)<br/>top-level policies"]
    WS["Workstations"]
    SRVG["Servers"]
    HQ["HQ"]
    BR["Branch-1"]
    UNA["Unassigned devices"]
    MD --> WS
    MD --> SRVG
    WS --> HQ
    WS --> BR
    UNA -- "moving rule:<br/>AD OU = Workstations,HQ" --> HQ
    UNA -- "moving rule:<br/>IP 10.1.10.0/24" --> BR
    UNA -- "moving rule:<br/>OS = Windows Server" --> SRVG
```

- Groups form a tree; **policies and tasks are inherited down** (Module 03). Design the tree by *how you want to manage* (OS role, location, risk), not by the org chart.
- **Moving rules** evaluate unassigned devices (and optionally devices already in groups) against conditions: AD OU or group membership, IP range, network location, OS, device name, tags, Network Agent installed, and others.
- Each rule has an **apply** mode: run once per device, once per device and again after Network Agent reinstall, or continuously. "Continuously" keeps devices in the right group when they move between OUs, but can fight administrators who move devices by hand.
- Rule order matters: rules are evaluated top-down and the first match moves the device.
- Alternative: **synchronize the group structure with AD OUs** (an option on the group) — simple, but mirrors AD design decisions that may not suit security management.

### Installation packages

| Object | What it is | Use |
|---|---|---|
| **Installation package** | The product distribution plus settings (server address, ports, license, components), stored in the shared folder | Basis of every remote installation task |
| **Stand-alone installation package** | A single executable built from an installation package (optionally Network Agent + KES together), optionally with a move-to-group rule | USB/email/manual installs, scripted installs, devices outside the domain |
| **Published package** | A stand-alone package published on the server's web server (HTTP 8060 / HTTPS 8061 by default) with a download link | Users install themselves |
| **Network Agent settings in the package** | Administration Server address, SSL port, proxy, "use as distribution point" options | Wrong address here = agents installed but never connecting |

Always check the **server address** in the Network Agent package properties
before deploying. It must be the FQDN or IP that clients can resolve and reach.

### Deployment methods

```mermaid
sequenceDiagram
    participant AS as KSC01 Administration Server
    participant CL as CL01
    Note over AS,CL: Remote installation task — "Using operating system resources"
    AS->>CL: SMB 445 connect to ADMIN$ with svc-ksc-install
    AS->>CL: Copy package to %SystemRoot%\Temp (via ADMIN$)
    AS->>CL: RPC/SCM (135 + dynamic) create temporary service
    CL->>CL: Service runs setup (Network Agent, then KES)
    CL->>AS: Network Agent connects TCP 13000
    AS->>CL: Task status, policies, tasks
```

| Method | Requirements | Pros / cons |
|---|---|---|
| **Remote installation task — operating system resources** | Admin share `ADMIN$`, SMB (TCP 445), RPC endpoint mapper (TCP 135) and dynamic RPC to the Service Control Manager, an account that is local admin on the target | Fast, reports per-device status; blocked by client firewalls by default |
| **Remote installation task — via Network Agent** | Network Agent already installed | Used to install KES or upgrade apps on devices that already have an agent; no SMB needed |
| **Remote installation task — assign via AD group policies** | Domain; KSC creates a GPO that installs the package at startup | Works without inbound SMB to clients; install happens at next reboot |
| **Manual GPO / startup script with a stand-alone package** | File share readable by `Domain Computers` | Full control, auditable in GPMC; you maintain the GPO |
| **Stand-alone package by hand or via other tools** | Local admin | For isolated, non-domain or remote devices; scriptable with MDM/RMM tools |

**Remote installation with distribution points.** For branches, the task can
send packages through a distribution point so the WAN carries each package
only once.

### Client prerequisites for push installation

| Requirement | Why | How (lab) |
|---|---|---|
| `ADMIN$` share present | Package copy target | Default on Windows; check `Get-SmbShare -Special $true` |
| File and Printer Sharing (SMB-In) TCP 445 allowed from KSC01 | Copy over SMB | GPO firewall rule scoped to 10.0.100.20 |
| Remote Service Management (RPC, RPC-EPMAP) from KSC01 | Create the setup service | GPO: enable rule group *Remote Service Management* scoped to KSC01 |
| Account with local admin rights | ADMIN$ and SCM need admin | Domain group `GG-KSC-Installers` added to local Administrators by GPO |
| No `LocalAccountTokenFilterPolicy` issue | UAC remote restrictions block **local** accounts remotely | Use a **domain** account; do not weaken UAC |
| DNS name resolution of the client | Task resolves device names | Forward lookup zone with dynamic registration |
| Outbound TCP 13000 to KSC01 | Agent connects after install | Default outbound allow |

Kaspersky also documents an option to use a **UDP port for the Network Agent**
(15000 by default) so the server can ask an agent to synchronize immediately;
allow it inbound from KSC01 if you rely on "force synchronization".

### Network Agent connectivity — klnagchk

`klnagchk.exe` lives in the Network Agent installation folder (on 64-bit
Windows by default `C:\Program Files (x86)\Kaspersky Lab\NetworkAgent\`;
verify on your build). Run it from an elevated prompt. It prints:

- the **connection settings** stored in the agent: Administration Server address, SSL and non-SSL ports, whether SSL is used, proxy, whether the server certificate is present, UDP port, synchronization interval and timeouts;
- whether the Network Agent service is running and agent statistics;
- the result of a **connection attempt** to the Administration Server.

Optional switches (for example, to restart the agent or to send a test event)
exist; check `klnagchk` in the help for the exact switches of your version.
The lab provides [Invoke-KlnagchkReport.ps1](labs/ksc-lab-02-01-discovery-and-agent-push/scripts/Invoke-KlnagchkReport.ps1)
which runs the utility and parses the key lines into an object.

## Configuration Reference

### Discovery settings (Administration Console)

*Administration Server → Device discovery → Domain controllers → Properties*:
enable polling, select `corp.example.com`, schedule every 1 hour for the lab.
*IP ranges*: add `10.0.10.0/24` named `Clients` for non-domain devices.
(Web Console: *Discovery & deployment → Discovery*.)

### Moving rule (lab)

| Setting | Value |
|---|---|
| Name | `HQ Workstations from AD` |
| Target group | `Managed devices/Workstations/HQ` |
| Condition | Device is in AD OU `OU=Workstations,OU=HQ,DC=corp,DC=example,DC=com` (include child OUs) |
| Apply | Run once for each device, then each time Network Agent is reinstalled |
| Move only devices not in groups | Yes |

### Client firewall GPO (on DC01)

```powershell
New-GPO -Name 'SEC - KSC Remote Install Prerequisites' |
    New-GPLink -Target 'OU=Workstations,OU=HQ,DC=corp,DC=example,DC=com'
# Then in GPMC: Computer Configuration > Policies > Windows Settings > Security Settings >
# Windows Defender Firewall with Advanced Security > Inbound Rules:
#   predefined "File and Printer Sharing (SMB-In)" and "Remote Service Management" rule groups,
#   scope Remote IP = 10.0.100.20 only.
```

Lab script [Enable-KscRemoteInstallPrerequisite.ps1](labs/ksc-lab-02-01-discovery-and-agent-push/scripts/Enable-KscRemoteInstallPrerequisite.ps1)
creates equivalent local rules on a single test client.

### Remote installation task (lab)

| Setting | Value |
|---|---|
| Type | *Kaspersky Security Center → Install application remotely* |
| Packages | Network Agent 15.1, then Kaspersky Endpoint Security for Windows 12.x |
| Force download | *Using operating system resources through Administration Server* |
| Account | `CORP\svc-ksc-install` |
| Reboot | Do not restart; prompt user |
| Targets | Group `Workstations/HQ` |

## Verification Commands

| Command | What it proves |
|---|---|
| `.\Test-KscRemoteInstallReadiness.ps1 -ComputerName CL01` (KSC01) | Name resolution, TCP 445/135 open, ADMIN$ reachable with the install account |
| `Get-Service klnagent, avp` (client) | Network Agent and KES services installed and running |
| `.\Invoke-KlnagchkReport.ps1` (client) | Agent settings point to the right server and the connection succeeds |
| Console → *Managed devices → Workstations/HQ* | Devices listed with a green status and recent "Last connected" time |
| Console → task *Install application remotely* → **Results** | Per-device result and error text |
| `Get-WinEvent -LogName 'Kaspersky Event Log' -MaxEvents 20` (client, if present) | Local KES/agent events (log name may differ by version) |

## Troubleshooting

| Symptom | Likely cause | Check / fix |
|---|---|---|
| Task result "Access denied" / "cannot connect to ADMIN$" | Firewall blocks SMB, account not local admin, local account blocked by UAC remote restrictions | [TS-KSC-002](../../troubleshooting/kaspersky/TS-KSC-002-remote-installation-fails-admin-share/README.md) |
| Task result "The RPC server is unavailable" | Remote Service Management/RPC blocked | Enable the rule group, scope to KSC01 |
| Agent installed, device stays in Unassigned / not connected | Wrong server address in the package, TCP 13000 blocked, DNS | `klnagchk`; [TS-KSC-001](../../troubleshooting/kaspersky/TS-KSC-001-devices-not-connecting-port-13000/README.md) |
| Devices with the same name keep "replacing" each other | Cloned image with duplicated Network Agent ID | Prepare images per Kaspersky guidance (remove agent ID before sealing; `klmover -dupfix` on affected devices) |
| Moving rule does nothing | Rule applies only to devices not in groups, or order/apply mode | Check rule conditions and "apply" option; run the rule manually |
| GPO deployment never runs | GPO not linked/filtered, package share not readable by computer accounts | `gpresult /h`, share/NTFS rights for `Domain Computers` |

## Knowledge Check

**Q1.** Why does AD polling list computers that are switched off, while IP range polling does not?

<details><summary>Answer</summary>

AD polling reads computer accounts from the directory; IP polling only finds hosts that answer on the network at the time of the poll.

</details>

**Q2.** A newly discovered device is in *Unassigned devices*. Does the top-level KES policy apply to it?

<details><summary>Answer</summary>

No. Policies apply to administration groups under *Managed devices*. Unassigned devices are outside the managed tree until moved.

</details>

**Q3.** Which three network requirements does a push installation "using operating system resources" have on the client?

<details><summary>Answer</summary>

SMB (TCP 445) access to `ADMIN$`, RPC to the Service Control Manager (TCP 135 plus dynamic RPC ports), and credentials of an account with local administrator rights.

</details>

**Q4.** Why should you use a domain account rather than a local Administrator account for remote installation?

<details><summary>Answer</summary>

UAC remote restrictions filter the token of local accounts connecting over the network, so ADMIN$ and SCM access fail. Domain accounts in the local Administrators group are not filtered. Weakening `LocalAccountTokenFilterPolicy` is a security risk.

</details>

**Q5.** Agents installed successfully, but no device connects. The task shows success. What is the first thing to check in the installation package?

<details><summary>Answer</summary>

The Administration Server address (and ports) in the Network Agent package properties — the agents connect to whatever is stored there.

</details>

**Q6.** What is the difference between an installation package and a stand-alone installation package?

<details><summary>Answer</summary>

An installation package is the distribution plus settings stored on the server and used by tasks. A stand-alone package is a single executable built from it for manual or third-party deployment, optionally bundling Network Agent and KES and a target group.

</details>

**Q7.** What does a moving rule with "apply continuously" do when a computer is moved to another OU?

<details><summary>Answer</summary>

It re-evaluates the device and moves it to the group that matches the new OU, keeping KSC groups aligned with the rule conditions.

</details>

**Q8.** Name two things `klnagchk` shows that help diagnose a disconnected agent.

<details><summary>Answer</summary>

The Administration Server address and ports configured in the agent, and the result of the connection attempt (plus service status and whether the server certificate is present).

</details>

**Q9.** Branch-1 has 40 devices behind a 10 Mbit/s link. How do you avoid pushing the KES package 40 times across the WAN?

<details><summary>Answer</summary>

Assign a distribution point in Branch-1 and let the remote installation task deliver packages through it (or let the branch DP download once and serve locally).

</details>

## Labs

| Lab | Level | Description |
|---|---|---|
| [ksc-lab-02-01-discovery-and-agent-push](labs/ksc-lab-02-01-discovery-and-agent-push/README.md) | Fundamentals | Discover devices from AD, build groups and a moving rule, prepare clients, push Network Agent and KES with a remote installation task, deploy a second client with a GPO-based stand-alone package, verify with klnagchk |
| [ksc-lab-02-02-ip-discovery-tagging-linux-agents](labs/ksc-lab-02-02-ip-discovery-tagging-linux-agents/README.md) | Intermediate | IP range polling with PTR readiness checks, auto-tagging rules, ordered moving rules for Windows and Linux groups, SSH-based remote installation of Network Agent and KES for Linux with temporary sudo rights |
| [ksc-lab-02-03-agent-connectivity-troubleshooting](labs/ksc-lab-02-03-agent-connectivity-troubleshooting/README.md) | Advanced | Four-fault connectivity drill: router ACL permitting 14000 instead of 13000, non-TLS klmover workaround, blocked UDP 15000 and a cloned VM fixed with klmover -dupfix |

Previous: [Module 01](../01-architecture-and-deployment/README.md) · Next: [Module 03 — Policies, Tasks and Profiles](../03-policies-tasks-and-profiles/README.md).

### References

- Kaspersky Security Center 15.1 help (sections *Discovering networked devices*, *Deploying Kaspersky applications*, *Network Agent utility klnagchk*): <https://support.kaspersky.com/KSC/15.1/en-US/>
- Kaspersky Endpoint Security for Windows help: <https://support.kaspersky.com/KESWin/>
- UAC remote restrictions: <https://learn.microsoft.com/troubleshoot/windows-server/windows-security/user-account-control-and-remote-restriction>
- Group Policy management cmdlets: <https://learn.microsoft.com/powershell/module/grouppolicy/>

## ملخص بالعربية

يصبح الجهاز **مُداراً** فقط عندما يُثبَّت عليه **Network Agent** ويتصل بخادم الإدارة. يكتشف KSC الأجهزة عبر
استعلام **Active Directory** (يجد حسابات الأجهزة حتى لو كانت مطفأة) أو مسح **نطاقات IP** أو مسح شبكة
Windows القديم. الأجهزة المكتشفة توضع في **Unassigned devices** ولا تطبق عليها السياسات حتى ننقلها إلى
مجموعة إدارة، يدوياً أو عبر **قواعد النقل Moving rules** المبنية على OU أو نطاق IP أو نظام التشغيل.

للنشر نستخدم **حزم التثبيت** التي تحتوي على عنوان الخادم — وأي خطأ فيه يعني أن الوكيل يُثبت ولا يتصل
أبداً. طرق النشر: مهمة التثبيت عن بعد عبر موارد النظام (تتطلب مشاركة ADMIN$ والمنفذ 445 و RPC 135 وحساب
نطاق بصلاحيات مدير محلي)، أو عبر Group Policy، أو الحزم المستقلة Stand-alone. نستخدم حساب نطاق مخصص وليس
حساب محلي بسبب قيود UAC، ولا نستخدم حساب Domain Admin.

للتحقق من اتصال الوكيل نشغل الأداة **klnagchk** من مجلد Network Agent فتعرض عنوان الخادم والمنافذ وحالة
الخدمة ونتيجة محاولة الاتصال. للفروع البطيئة نستخدم **نقاط التوزيع** حتى لا تعبر الحزم الرابط عدة مرات.
