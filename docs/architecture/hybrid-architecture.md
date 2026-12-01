# Hybrid Network and Server Architecture

This diagram shows how the Cisco network and the Microsoft server
infrastructure depend on each other. Most "network" incidents in an enterprise
cross this boundary: DHCP relay, DNS, RADIUS, time and certificates.

```mermaid
flowchart TB
    subgraph ACCESS["Access layer (Cisco)"]
        PC["Windows 11 client"] -- "802.1X EAP-TLS / PEAP" --> ASW["ASW1<br/>dot1x, DHCP snooping"]
    end
    subgraph DIST["Distribution (Cisco)"]
        DSW["DSW1<br/>SVI 10.0.10.1<br/>ip helper-address 10.0.100.11"]
    end
    subgraph SERVERS["Server VLAN 100 — 10.0.100.0/24 (Microsoft)"]
        DC01["DC01 10.0.100.10<br/>AD DS, DNS, PDC (time)"]
        DHCP["SRV-DHCP01 10.0.100.11<br/>DHCP failover partner"]
        NPS["SRV-NPS01 10.0.100.12<br/>RADIUS"]
        CA["SRV-CA01 10.0.100.13<br/>Enterprise CA"]
        MON["SRV-MON01 10.0.100.20<br/>syslog, SNMP, NetFlow"]
    end
    subgraph CLOUD["Cloud / hybrid (optional)"]
        ENTRA["Microsoft Entra ID<br/>via Entra Connect"]
        AZ["Azure Arc / Update Manager / Backup"]
    end
    ASW -- "RADIUS 1812/1813" --> NPS
    NPS -- "LDAP/Kerberos group lookup" --> DC01
    DSW -- "DHCP relay (unicast to server)" --> DHCP
    PC -. "DNS SRV _ldap._tcp" .-> DC01
    PC -. "auto-enrollment" .-> CA
    ASW -. "NTP" .-> DSW
    DSW -. "NTP" .-> DC01
    ASW & DSW -. "syslog / SNMPv3 / NetFlow" .-> MON
    DC01 -. "identity sync" .-> ENTRA
    SERVERS -. "management" .-> AZ
```

## Dependency matrix

| Service | Provided by | Cisco dependency | Typical failure |
|---|---|---|---|
| IP addressing | Windows DHCP | `ip helper-address` on every client SVI | Helper missing or wrong after a VLAN is added |
| Name resolution / DC location | AD-integrated DNS | ACLs permit UDP/TCP 53 | Clients given an ISP DNS server → domain join fails |
| Network access control | NPS (RADIUS) | `radius server`, `aaa`, `dot1x` | Shared secret or NAS client IP mismatch |
| Time | PDC emulator → DCs → members; NTP for network | NTP source alignment | Kerberos fails beyond 5 minutes skew |
| Certificates | AD CS | 802.1X EAP-TLS, HTTPS management | Expired CRL makes EAP-TLS fail |
| Monitoring | Syslog/SNMP/NetFlow collector | `logging host`, `snmp-server`, `flow exporter` | Collector unreachable through ACL |

Implemented in: [Project 07 — Cisco and Microsoft Integrated Infrastructure](../../projects/07-cisco-microsoft-integrated-infrastructure/README.md) ·
[Project 10 — Complete Enterprise Infrastructure](../../projects/10-complete-enterprise-infrastructure/README.md) ·
[Integrated troubleshooting tickets](../../troubleshooting/README.md).
