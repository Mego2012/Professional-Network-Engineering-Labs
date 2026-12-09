# Gap Analysis — Sophos Network Support Certification (Sophos Firewall)

Registry: [`certifications/sophos-firewall-network-support.yaml`](../../certifications/sophos-firewall-network-support.yaml) · Track: `firewalls/` (**does not exist yet**)
Generated from `python3 tools/coverage.py --gaps sophos-firewall-network-support` on 2026-12-09.

**No curriculum exists yet.** There is no `firewalls/` directory, no Sophos Firewall module and no Sophos lab in the
repository (the [lab audit](../LAB-AUDIT.md) lists *Firewalls (FortiGate, Sophos)* as "Not present"). The registry
holds the 21 topics of the official Sophos support-programme exam content (14 Sophos Firewall feature areas plus 7
fundamentals). Each topic below gets one module under `firewalls/sophos/`, so the 3-lab rule (fundamentals →
intermediate → advanced) applies per topic. The exam is support-oriented ("configuration and basic troubleshooting of
each feature"), so every module's advanced lab should be a troubleshooting scenario built from SFOS logs and the
console tools (`tcpdump`, `conntrack`, log viewer, *Diagnostics*).

## Summary

| Metric | Value |
|---|---|
| Topics (leaf objectives) | 21 |
| Topics with theory | 0 |
| Topics with ≥ 1 lab | 0 |
| Topics complete | 0 |
| Topics missing (no theory, no lab) | 21 |
| Labs mapped | 0 |
| **Completion** | **0.0 %** |

## Lab platform

- **Sophos Firewall (SFOS) virtual appliance** for KVM/VMware/Hyper-V with a free 30-day trial, or the free **Sophos
  Firewall Home Edition** (personal use; check current core/RAM limits on sophos.com before writing `requirements`).
  Runs in GNS3/EVE-NG as a QEMU image; not CML-Free compatible.
- **Sophos Central** free account for central management and firmware/backup scheduling (1.3).
- **Sophos AP** hardware or no wireless lab: Wireless Protection (1.13) needs a physical Sophos AP6 access point;
  propose configuration-only labs plus troubleshooting from logs if no AP is available.
- Reuse the Windows Server track (AD DS, DNS, DHCP, NPS) for authentication and services.

## Missing topics (no theory and no labs)

| Id | Official text | Proposed module |
|---|---|---|
| 1.1 | Application Control | **NEW** `firewalls/sophos/01-application-control` |
| 1.2 | Authentication | **NEW** `firewalls/sophos/02-authentication` |
| 1.3 | Central Management | **NEW** `firewalls/sophos/03-central-management` |
| 1.4 | Email Protection | **NEW** `firewalls/sophos/04-email-protection` |
| 1.5 | High Availability | **NEW** `firewalls/sophos/05-high-availability` |
| 1.6 | Network Protection | **NEW** `firewalls/sophos/06-network-protection` |
| 1.7 | SFOS - Getting started | **NEW** `firewalls/sophos/07-sfos-getting-started` |
| 1.8 | SFOS - Overview | **NEW** `firewalls/sophos/08-sfos-overview` |
| 1.9 | Remote Access | **NEW** `firewalls/sophos/09-remote-access` |
| 1.10 | Site-to-Site connections | **NEW** `firewalls/sophos/10-site-to-site-connections` |
| 1.11 | Web Protection | **NEW** `firewalls/sophos/11-web-protection` |
| 1.12 | Web Server Protection | **NEW** `firewalls/sophos/12-web-server-protection` |
| 1.13 | Wireless Protection | **NEW** `firewalls/sophos/13-wireless-protection` |
| 1.14 | Firewall Overview - Log file details | **NEW** `firewalls/sophos/14-log-files-and-diagnostics` |
| 2.1 | Linux | **NEW** `firewalls/sophos/15-linux-for-sfos-support` |
| 2.2 | Networking | **NEW** `firewalls/sophos/16-networking-fundamentals` (cross-reference [CCNA](../../ccna/README.md) modules; do not duplicate their theory) |
| 2.3 | Security | **NEW** `firewalls/sophos/17-security-fundamentals` |
| 2.4 | Subnetting | **NEW** `firewalls/sophos/18-subnetting` (cross-reference the CCNA IPv4 addressing module; labs applied to SFOS zones and NAT) |
| 2.5 | General Troubleshooting | **NEW** `firewalls/sophos/19-general-troubleshooting` |
| 2.6 | DHCP | **NEW** `firewalls/sophos/20-dhcp` (cross-reference [windows-server DHCP](../../windows-server/03-network-services/02-dhcp-and-ipam/README.md)) |
| 2.7 | DNS | **NEW** `firewalls/sophos/21-dns` (cross-reference [windows-server DNS](../../windows-server/03-network-services/01-dns-server/README.md)) |

Module numbering follows the registry order. If the authors prefer a learning order, renumber so that 07 *Getting
started* and 08 *Overview* come first; the registry maps by directory name, so only the `modules:` paths change.

## Topics needing labs — 3 lab ideas per module

| Module | Fundamentals | Intermediate | Advanced |
|---|---|---|---|
| `01-application-control` (1.1) | Application filter policy blocking a category on LAN→WAN rule | Synchronized Application Control with Sophos Endpoint (trial) and custom application objects; traffic shaping per app | Troubleshoot an app not detected (encrypted/QUIC traffic, missing SSL/TLS inspection rule, DPI engine vs proxy) |
| `02-authentication` (1.2) | Local users and groups, captive portal for a guest zone | AD integration (LDAP/Kerberos), STAS/Sophos Authentication for Thin Client, user-based firewall rules | Troubleshoot SSO failures: STAS collector not receiving logon events, clock skew, wrong group mapping (`access_server` logs) |
| `03-central-management` (1.3) | Register the firewall in Sophos Central and view status | Scheduled firmware updates and backups from Central, group policies for two firewalls | Troubleshoot a firewall that drops out of Central (DNS, outbound 443, certificate/time) and a failed group-policy push |
| `04-email-protection` (1.4) | MTA mode relaying mail to an internal server with anti-spam/anti-malware | SPF/DKIM/DMARC checks, quarantine digest, DLP policy for outbound mail | Troubleshoot mail queue build-up, false-positive quarantine and TLS failures from mail logs |
| `05-high-availability` (1.5) | Active-passive HA pair with dedicated HA link and quick setup | Monitored ports, failover tests with sessions, firmware upgrade of an HA pair | Troubleshoot HA not forming (firmware/licence mismatch, HA link, peer administration IPs) and split-brain recovery |
| `06-network-protection` (1.6) | Firewall rules, zones, NAT rules (linked NAT) and IPS policy on a LAN→DMZ path | Advanced threat protection, DoS settings, Security Heartbeat isolation with endpoint trial | Rule/NAT troubleshooting with packet capture, *Policy test* tool and `conntrack`; IPS false positive exception |
| `07-sfos-getting-started` (1.7) | Initial setup wizard, licensing, admin access, interfaces and zones | Backup/restore, firmware update, admin profiles and device access hardening | Recover from lockout (console menu, factory reset with backup restore) and wrong interface/zone assignment |
| `08-sfos-overview` (1.8) | Navigate the control center, routing table, services and reports | Static and SD-WAN routes with gateway health checks; policy routing | Traffic path analysis across DPI engine, proxy and fastpath; troubleshoot asymmetric routing and offloading issues |
| `09-remote-access` (1.9) | Sophos Connect IPsec remote access for AD users | SSL VPN remote access (legacy) vs IPsec, ZTNA overview with Sophos Central trial; split tunnel and DNS | Troubleshoot client connection failures (certificate, MFA/OTP, overlapping subnets, NAT-T) from VPN logs |
| `10-site-to-site-connections` (1.10) | Policy-based IPsec between two SFOS firewalls | Route-based (XFRM) IPsec with dynamic routing and failover; RED/SD-RED concept | Interop with a Cisco IOS or FortiGate peer and troubleshoot phase 1/2 mismatches (`strongswan` logs) |
| `11-web-protection` (1.11) | Web policy with category blocking and block page | User/group-based web policies, quotas, SafeSearch, TLS inspection with CA deployment by GPO | Troubleshoot pages blocked unexpectedly, certificate errors and DPI vs proxy mode differences |
| `12-web-server-protection` (1.12) | WAF rule publishing an internal IIS site with a certificate | Path-specific routing, authentication (reverse proxy auth), protection policies | Troubleshoot WAF false positives (OWASP rules), backend health failures and certificate chain errors from `reverse_proxy` logs |
| `13-wireless-protection` (1.13) | Add a Sophos AP, create an SSID bridged to a zone | WPA2/3-Enterprise with RADIUS (Windows NPS), guest hotspot with vouchers | Troubleshoot AP not appearing (DHCP option, AP LAN zone service), clients not authenticating |
| `14-log-files-and-diagnostics` (1.14) | Log viewer filters, key log files and their meaning | Advanced shell: `tail` of service logs, `tcpdump`, `conntrack`, packet capture in the GUI | Multi-fault ticket solved only from logs (one fault each in firewall, NAT, DNS and authentication) |
| `15-linux-for-sfos-support` (2.1) | Linux shell basics on SFOS advanced shell and a Linux VM (files, processes, logs) | `grep`/`awk`/`less` on large log files, services, disk usage | Diagnose a full partition and a crashing service from the shell |
| `16-networking-fundamentals` (2.2) | OSI/TCP-IP mapping and ARP/ICMP verification through the firewall | Routing and NAT paths with two zones and a router | Packet-capture based diagnosis of MTU, TCP resets and asymmetric routing |
| `17-security-fundamentals` (2.3) | CIA, defence in depth, mapping SFOS features to threats | Certificates and TLS inspection basics: CA, chain, SAN | Simulated attack chain (scan, exploit attempt, C2 beacon) blocked by IPS/ATP and explained from logs |
| `18-subnetting` (2.4) | Design addressing for LAN, DMZ, guest zones | VLSM plan for a three-site SD-WAN design | Troubleshoot overlapping subnets in site-to-site VPN with NAT |
| `19-general-troubleshooting` (2.5) | Structured method (define, isolate, test, fix, document) applied to a no-Internet ticket | Divide-and-conquer with packet captures on two interfaces | Escalation package: collect logs/backups/captures as Sophos Support would request |
| `20-dhcp` (2.6) | SFOS as DHCP server per zone with options | DHCP relay to a Windows DHCP server, static leases | Troubleshoot DHCP across VLANs (relay, zone service access, rogue server) |
| `21-dns` (2.7) | SFOS DNS settings, DNS forwarding and host objects | Conditional DNS request routes to AD DNS, FQDN host objects in rules | Troubleshoot FQDN rules not matching, DNS rebinding/caching and split-DNS problems |

## Retired or changed objectives

- No curriculum exists, so nothing in the repository teaches retired Sophos content.
- The registry is the public support-programme exam content; the Sophos Firewall Engineer/Architect course outlines
  (partner portal) were not retrieved and may add topics such as SD-WAN, ZTNA and Sophos Central firewall reporting.
- SSL VPN remote access is being de-emphasised by Sophos in favour of IPsec (Sophos Connect) and ZTNA; keep it to one
  comparison lab in `09-remote-access`.
- Fundamentals topics 2.2, 2.4, 2.6 and 2.7 overlap with the CCNA and Windows Server tracks. Theory should link to those
  modules; the Sophos modules should contain only the SFOS-specific configuration and the 3 labs.
