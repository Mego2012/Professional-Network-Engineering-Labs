# Gap Analysis — Fortinet NSE 4 (FortiOS 7.6 Administrator)

Registry: [`certifications/fortinet-nse4-fortios-7.6.yaml`](../../certifications/fortinet-nse4-fortios-7.6.yaml) · Track: `firewalls/` (**does not exist yet**)
Generated from `python3 tools/coverage.py --gaps fortinet-nse4-fortios-7.6` on 2026-12-09.

**No curriculum exists yet.** There is no `firewalls/` directory, no FortiGate module and no FortiGate lab in the
repository (the [lab audit](../LAB-AUDIT.md) lists *Firewalls (FortiGate, Sophos)* as "Not present"). The only
firewall content today is Cisco IOS Zone-Based Firewall inside CCNP modules and Windows Defender Firewall in
[windows-server/03-network-services/04-windows-firewall](../../windows-server/03-network-services/04-windows-firewall/README.md);
neither maps to this blueprint.

The registry holds the 11 topics of the public description of the official *FortiOS 7.6 Administrator* course; the
detailed exam description needs a Fortinet login and was not retrieved. Each topic below gets one module, so the
3-lab rule (fundamentals → intermediate → advanced) applies per topic.

## Summary

| Metric | Value |
|---|---|
| Topics (leaf objectives) | 11 |
| Topics with theory | 0 |
| Topics with ≥ 1 lab | 0 |
| Topics complete | 0 |
| Topics missing (no theory, no lab) | 11 |
| Labs mapped | 0 |
| **Completion** | **0.0 %** |

## Lab platform

- **FortiGate VM (KVM/QEMU image for GNS3 or EVE-NG, Hyper-V or VMware image)** with the free *permanent evaluation
  licence* tied to a FortiCloud account (FortiOS 7.2.1 and later): 1 vCPU, 2 GB RAM, 3 data interfaces, low-encryption
  ciphers only, no FortiGuard updates for AV/IPS/web filtering. Enough for policies, NAT, routing, VPN (with weak
  ciphers), authentication and logging; security-profile labs that need live FortiGuard data require a 30-day trial
  licence from a Fortinet partner. Confirm current limits in the FortiOS 7.6 *Permanent trial mode for FortiGate-VM*
  documentation before writing `requirements`.
- **FortiAnalyzer VM** trial (or local disk logging) for the logging module; **FortiAuthenticator** trial or Windows
  AD + NPS from the Windows Server track for authentication.
- **FortiGate in Cloud** and **FortiSASE** need a cloud subscription (AWS/Azure pay-as-you-go FortiGate image) or a
  FortiSASE trial; state this in each lab's `requirements`.
- Not CML-Free compatible (no FortiGate reference image); GNS3 and EVE-NG are the primary platforms.

## Missing topics (no theory and no labs)

| Id | Official text | Proposed module |
|---|---|---|
| 1.1 | Firewall policies | **NEW** `firewalls/fortigate/01-firewall-policies-and-nat` |
| 1.2 | User authentication | **NEW** `firewalls/fortigate/02-user-authentication` |
| 1.3 | High availability | **NEW** `firewalls/fortigate/03-high-availability` |
| 1.4 | Logging and monitoring | **NEW** `firewalls/fortigate/04-logging-and-monitoring` |
| 1.5 | Site-to-site IPsec VPN | **NEW** `firewalls/fortigate/05-site-to-site-ipsec-vpn` |
| 1.6 | FortiGate in Cloud | **NEW** `firewalls/fortigate/06-fortigate-in-cloud` |
| 1.7 | FortiSASE | **NEW** `firewalls/fortigate/07-fortisase` |
| 1.8 | Security profiles: IPS | **NEW** `firewalls/fortigate/08-security-profiles-ips` |
| 1.9 | Security profiles: antivirus | **NEW** `firewalls/fortigate/09-security-profiles-antivirus` |
| 1.10 | Security profiles: web filtering | **NEW** `firewalls/fortigate/10-security-profiles-web-filtering` |
| 1.11 | Security profiles: application control | **NEW** `firewalls/fortigate/11-security-profiles-application-control` |

A track README (`firewalls/README.md`) and a shared `firewalls/fortigate/00-initial-setup` page (console, interfaces,
administrative access, firmware, backup/restore of the config) are recommended as prerequisites; initial setup is
not a separate blueprint topic, so it can be folded into module 01.

## Topics needing labs — 3 lab ideas per module

| Module | Fundamentals | Intermediate | Advanced |
|---|---|---|---|
| `01-firewall-policies-and-nat` (1.1) | Factory-reset FortiGate: interfaces, zones, address/service objects, first LAN→WAN policy with source NAT; verify with the policy list counters and `diagnose sniffer packet` | Policy design for three zones (LAN, DMZ, guest): VIPs/port forwarding, IP pools, central SNAT vs policy NAT, schedules, policy lookup tool | Troubleshoot five broken flows with `diagnose debug flow`, implicit deny logging, policy order and shadowed rules; migrate to central NAT without downtime |
| `02-user-authentication` (1.2) | Local users and groups, captive portal for guest Wi-Fi/LAN, user-based firewall policy | LDAP(S) to Windows AD (reuse the Windows Server track DC), RADIUS to NPS, two-factor with FortiToken Mobile trial | FSSO with the collector agent/agentless polling on AD; troubleshoot users not identified (`diagnose debug authd fsso list`, DC event log access) |
| `03-high-availability` (1.3) | FGCP active-passive cluster with two VMs, heartbeat interfaces, config sync, `get system ha status` | Active-active load balancing, link and remote-link monitoring, firmware upgrade of a cluster with minimal downtime | Split-brain and failover troubleshooting: heartbeat loss, session pickup, `diagnose sys ha checksum` mismatch, virtual clustering awareness |
| `04-logging-and-monitoring` (1.4) | Local disk/memory logging, log settings per policy, FortiView and dashboards | Remote logging to FortiAnalyzer (trial) and syslog, reliable logging (OFTP/TCP), alert emails and automation stitches | Incident investigation from logs: reconstruct a blocked/allowed session chain, log rate and disk-full troubleshooting, SNMP monitoring |
| `05-site-to-site-ipsec-vpn` (1.5) | Route-based IKEv2 site-to-site VPN between two FortiGates with static routes | Hub-and-spoke with dial-up spokes, dynamic routing (BGP) over the tunnels, redundant tunnels | FortiGate-to-Cisco IOS VPN interop (reuse a CCNP router) and troubleshooting phase 1/2 mismatches with `diagnose vpn ike` debug |
| `06-fortigate-in-cloud` (1.6) | Deploy a PAYG FortiGate VM in Azure/AWS from the marketplace, protect one subnet with user-defined routes | Site-to-site VPN from the on-prem lab FortiGate to the cloud FortiGate; SDN connector dynamic address objects | Cloud HA pair (active-passive with SDN failover) and troubleshoot asymmetric routing after failover |
| `07-fortisase` (1.7) | FortiSASE trial: onboard a FortiClient endpoint and apply a secure internet access policy | Secure private access to the lab network through a FortiGate SPA hub | Compare and troubleshoot SASE vs on-prem policy enforcement for a roaming user (logs, DNS, split tunnel) |
| `08-security-profiles-ips` (1.8) | Apply the default IPS sensor to an inbound VIP and trigger signatures with safe test traffic | Custom IPS sensor with filters, rate-based signatures, IPS on a DMZ web server, one-arm sniffer | IPS performance and false-positive tuning: exemptions, `diagnose ips` counters, fail-open behaviour |
| `09-security-profiles-antivirus` (1.9) | Flow-based AV on LAN→WAN with EICAR test files over HTTP | Proxy-based AV with full SSL inspection, CA deployment by GPO, protocol options | Troubleshoot AV not triggering (inspection mode, SSL exemptions, oversized files, conserve mode) |
| `10-security-profiles-web-filtering` (1.10) | FortiGuard category filtering with block and warning pages | Static URL filter, web rating overrides, safe search, user-group based profiles | Certificate inspection vs deep inspection pitfalls, HSTS/pinning exemptions, DNS filtering vs web filtering troubleshooting |
| `11-security-profiles-application-control` (1.11) | Default application sensor: monitor and block a category | Application overrides, cloud application control, application-based shaping | Troubleshoot evasive apps (QUIC, DoH), application control in NGFW policy mode, signature update issues |

## Retired or changed objectives

- No curriculum exists, so nothing in the repository teaches retired NSE 4 content. The certification was renamed
  from *FCP – FortiGate 7.6 Administrator* to *NSE 4 – FortiOS 7.6 Administrator*; earlier FortiOS 7.2/7.4 courses
  covered SSL VPN, which is not a 7.6 course topic: Fortinet is phasing out SSL VPN tunnel mode during FortiOS 7.6.x
  in favour of IPsec dial-up VPN and FortiSASE (confirm the exact release in the 7.6 release notes) — do **not** build
  SSL VPN labs.
- When the detailed exam description is retrieved (Fortinet login), split the 11 course topics into the official
  exam objectives and keep these module directories as the theory targets.
