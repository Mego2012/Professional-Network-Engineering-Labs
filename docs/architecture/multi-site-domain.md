# Multi-Site Domain Infrastructure

AD **sites** map the logical directory to the physical network so that clients
authenticate against a nearby DC and replication across slow links is scheduled
and compressed.

```mermaid
flowchart LR
    subgraph HQ["Site HQ — 10.0.0.0/16"]
        DC01["DC01<br/>PDC, RID, Infra, Schema, DNM<br/>GC, DNS"]
        DC02["DC02<br/>GC, DNS, DHCP failover"]
        HQR["HQ-R1"]
    end
    subgraph BR1["Site BR1 — 10.1.0.0/16"]
        DC11["BR1-DC01<br/>RODC, GC, DNS"]
        BR1R["BR1-R1"]
    end
    subgraph BR2["Site BR2 — 10.2.0.0/16"]
        DC21["BR2-DC01<br/>writable DC, GC, DNS"]
        BR2R["BR2-R1"]
    end
    HQR == "WAN / DMVPN" === BR1R
    HQR == "WAN / DMVPN" === BR2R
    DC01 <-. "intra-site: change notification (~15 s)" .-> DC02
    DC01 <-. "site link HQ-BR1, cost 100, every 15 min" .-> DC11
    DC01 <-. "site link HQ-BR2, cost 100, every 15 min" .-> DC21
```

## Building blocks

| Object | Purpose | Example |
|---|---|---|
| Site | Set of well-connected subnets | `HQ`, `BR1`, `BR2` |
| Subnet | Maps client IPs to a site | `10.1.0.0/16 → BR1` |
| Site link | Replication path, cost, schedule, interval | `HQ-BR1` cost 100, 15 min |
| Bridgehead server | DC that replicates between sites | Chosen by ISTG, or set manually |
| KCC / ISTG | Builds the replication topology automatically | Runs every 15 min on each DC |

## Design guidance

- Every routed subnet must be associated with a site, or clients may authenticate across the WAN.
- Place at least one GC and DNS server per site with more than a handful of users.
- Use an RODC where physical security is weak; configure a Password Replication Policy.
- Point DCs' DNS clients at a partner DC first and themselves (loopback) second.
- Open the replication ports between sites (RPC endpoint mapper 135, dynamic RPC 49152–65535, LDAP 389, Kerberos 88, DNS 53, SMB 445, GC 3268).
- Monitor with `repadmin /replsummary`, `dcdiag /e /q` and the Directory Service event log.

Implemented in: [Project 08 — Active Directory Enterprise Deployment](../../projects/08-active-directory-enterprise-deployment/README.md).
