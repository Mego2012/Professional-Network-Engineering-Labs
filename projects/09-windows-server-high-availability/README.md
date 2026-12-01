# Project 09 — Windows Server High Availability

| Item | Value |
|---|---|
| Project ID | `09-windows-server-high-availability` |
| Difficulty | Expert |
| Estimated time | 15 hours (network 3 h, storage + cluster 5 h, DFS/DHCP/Replica 4 h, testing 3 h) |
| Platforms | GNS3, EVE-NG or CML for Cisco; Hyper-V (nested virtualisation for SRV-HV01/02) or VMware Workstation for Windows |
| Exam mapping | AZ-802 clustering/storage/DFS/DHCP/Hyper-V objectives (confirm on the official exam page); legacy 70-740; ENCOR 3.3.a, 1.1.a, 3.2.b |
| Validation status | Static review — not executed on an emulator |

CORP's file service, DHCP and line-of-business VM must survive the loss of any
single server, switch, NIC or cable at HQ, and the BR1 branch must be able to
take over file access and the application VM if HQ is lost. This project builds
the Windows high-availability stack **and** the network underneath it: two
cores with HSRP and separate storage fabrics, a cluster on dual-path iSCSI, DFS
Namespaces with DFSR, DHCP failover, three DCs and Hyper-V Replica over a SET
vSwitch.

Related modules: [iSCSI storage](../../windows-server/04-infrastructure-services/03-iscsi-storage/README.md),
[Failover clustering](../../windows-server/04-infrastructure-services/05-failover-clustering/README.md),
[DFS namespaces and replication](../../windows-server/04-infrastructure-services/02-dfs-namespaces-and-replication/README.md),
[Hyper-V](../../windows-server/04-infrastructure-services/04-hyper-v/README.md),
[ENCOR first-hop redundancy](../../ccnp-enterprise/encor/07-first-hop-redundancy/README.md).

## 1. Business Requirements

| ID | Requirement | Target | Design response |
|---|---|---|---|
| BR-1 | File shares available during planned and unplanned node outages | RTO < 1 min, RPO 0 | Two-node failover cluster, continuously available SMB share `\\FS01\Projects` |
| BR-2 | No single network component can disconnect storage | — | Two iSCSI fabrics (VLAN 110 on CSW1 only, VLAN 111 on CSW2 only) with MPIO, never teamed |
| BR-3 | Branch users read/write project files locally and keep working if the WAN fails | — | DFS-N with site-aware referrals + DFSR to BR1-FS01 |
| BR-4 | Clients obtain addresses if one DHCP server fails | 100 % of scope available | DHCP failover load-balance 50/50, both servers in every `ip helper-address` list |
| BR-5 | Authentication survives loss of one DC per site | — | DC01, DC02 (HQ), DC03 (BR1); all GC + DNS |
| BR-6 | APP01 VM recoverable at BR1 if HQ is lost | RPO 5 min, RTO 30 min | Hyper-V Replica every 300 s with 4 recovery points |
| BR-7 | Default gateway and uplinks survive a core switch failure | < 3 s | HSRPv2 per VLAN split across CSW1/CSW2, LACP Po1, dual routed uplinks to HQ-R1 |
| BR-8 | Host NIC failure is transparent | — | LBFO team on cluster nodes, SET on Hyper-V hosts, NICs split across both switches |

## 2. Architecture

```mermaid
flowchart TB
    subgraph HQ["HQ"]
        subgraph Core["Redundant core"]
            CSW1["HQ-CSW1<br/>HSRP active 99/100<br/>fabric A VLAN 110"]
            CSW2["HQ-CSW2<br/>HSRP active 10<br/>fabric B VLAN 111"]
        end
        subgraph Cluster["FS-CLU01 (10.0.100.20)"]
            N1["SRV-FSN01"]
            N2["SRV-FSN02"]
            FS01["Role FS01 10.0.100.25<br/>\\\\FS01\\Projects (CA)"]
        end
        ISCSI["SRV-ISCSI01<br/>Witness 1 GB + Data01 100 GB"]
        HV1["SRV-HV01 (SET)<br/>APP01 primary"]
        DC["DC01 + DC02<br/>DHCP failover"]
    end
    subgraph BR1["BR1"]
        DC3["DC03 namespace server"]
        BFS["BR1-FS01 DFSR"]
        HV2["SRV-HV02<br/>APP01 replica"]
    end
    N1 -- "MPIO path A" --> ISCSI
    N1 -- "MPIO path B" --> ISCSI
    N2 -- "MPIO path A/B" --> ISCSI
    FS01 -- "DFSR RG-Projects" --> BFS
    HV1 -- "Hyper-V Replica 300 s" --> HV2
    CSW1 === CSW2
```

### Design decisions

| Topic | Decision | Why |
|---|---|---|
| Shared storage | Windows iSCSI Target on SRV-ISCSI01 (lab); S2D or a dual-controller SAN in production | iSCSI shows multipath and fabric design clearly; S2D needs 2+ nodes with local disks and RDMA-capable networking, beyond a nested lab. The single target is a documented SPOF. |
| Quorum | Node majority + 1 GB disk witness | Two nodes need a tie-breaker; disk witness lives on the same storage the cluster needs anyway. A cloud or file-share witness at BR1 is the alternative if storage itself is the risk. |
| iSCSI networking | Two isolated non-routed VLANs, one per switch, jumbo MTU, MPIO Round Robin | A switch failure takes out exactly one path. Teaming iSCSI NICs is unsupported; MPIO is the redundancy mechanism. |
| Cluster networks | CLIENT (cluster + client), CLUSTER (cluster only), ISCSI-A/B (none) | Keeps heartbeat/CSV redirect off the storage paths and gives the cluster two communication paths. |
| Client NIC redundancy | LBFO switch-independent team across both switches | No switch-side configuration needed (no MLAG/StackWise required); LBFO is still supported for non-Hyper-V roles on 2022. |
| Hyper-V host networking | SET (Switch Embedded Teaming), Hyper-V Port LB | LBFO under a Hyper-V switch is deprecated; SET is the supported converged design. |
| File share | Continuously available (transparent failover), ABE | SMB 3 clients reconnect to the surviving node without application errors. |
| Branch files | DFS-N + DFSR, not stretched cluster | WAN latency/bandwidth make synchronous replication unrealistic; DFSR is asynchronous and tolerates WAN loss. |
| DHCP | Load balance 50/50, MCLT 1 h, auto state transition 60 min | Both servers active; a partner down for 60 min lets the survivor use the full scope. |
| FHRP | HSRPv2 with split active roles and uplink tracking | Spreads load; `track 1 decrement 20` hands the gateway to the peer if its routed uplink fails. |

## 3. Physical Topology

```mermaid
flowchart TB
    R1["HQ-R1"]
    CSW1["HQ-CSW1"]
    CSW2["HQ-CSW2"]
    N1["SRV-FSN01"]
    N2["SRV-FSN02"]
    IS["SRV-ISCSI01"]
    HV1["SRV-HV01"]
    DC1["DC01"]
    DC2["DC02"]
    B1R["BR1-R1"]
    B1S["BR1-SW1"]
    R1 -- "Gi0/0 — Gi0/0" --- CSW1
    R1 -- "Gi0/1 — Gi0/0" --- CSW2
    R1 -- "Gi0/2 — Gi0/0 WAN" --- B1R
    CSW1 == "Gi0/1-2 Po1 LACP" === CSW2
    CSW1 -- "Gi1/0 CLIENT1, Gi1/1 ISCSI-A, Gi2/3 CLUSTER" --- N1
    CSW2 -- "Gi1/0 CLIENT2, Gi1/1 ISCSI-B" --- N1
    CSW1 -- "Gi1/2 CLIENT1, Gi1/3 ISCSI-A, Gi3/0 CLUSTER" --- N2
    CSW2 -- "Gi1/2 CLIENT2, Gi1/3 ISCSI-B" --- N2
    CSW1 -- "Gi2/0 ISCSI-A, Gi3/1 MGMT" --- IS
    CSW2 -- "Gi2/0 ISCSI-B" --- IS
    CSW1 -- "Gi2/1 SET1 trunk" --- HV1
    CSW2 -- "Gi2/1 SET2 trunk" --- HV1
    CSW1 -- "Gi2/2" --- DC1
    CSW2 -- "Gi2/2" --- DC2
    B1R -- "Gi0/1 — Gi0/0 trunk" --- B1S
    BRS["DC03 (Gi0/1), BR1-FS01 (Gi0/2),<br/>SRV-HV02 (Gi0/3), CL-BR1-01 (Gi1/0)"]
    B1S --- BRS
```

| VM | vCPU / RAM | NICs (names inside Windows) | Disks |
|---|---|---|---|
| SRV-FSN01/02 | 2 / 4 GB | CLIENT1, CLIENT2, ISCSI-A, ISCSI-B, CLUSTER | 40 GB OS |
| SRV-ISCSI01 | 2 / 4 GB | MGMT, ISCSI-A, ISCSI-B | 40 GB OS + 150 GB E: |
| SRV-HV01/02 | 4 / 12 GB, nested virtualisation (`Set-VMProcessor -ExposeVirtualizationExtensions $true`) | SET1, SET2 (HV02: Ethernet) | 40 GB OS + 100 GB D: |
| DC01–DC03, BR1-FS01 | 2 / 4 GB | Ethernet | 40 GB (+50 GB D: on BR1-FS01) |

Each emulated port needs its own bridge to a Windows VM NIC (GNS3 cloud per NIC,
EVE-NG `pnet`, CML external connector). Rename adapters inside Windows to the
names above (`Rename-NetAdapter`) before running the scripts.

## 4. Logical Topology

```mermaid
flowchart LR
    subgraph Routed["Routed (OSPF area 0, HSRP gateways)"]
        V10["VLAN 10 USERS 10.0.10.0/24<br/>VIP .1 active CSW2"]
        V99["VLAN 99 MGMT 10.0.99.0/24<br/>VIP .1 active CSW1"]
        V100["VLAN 100 SERVERS 10.0.100.0/24<br/>VIP .1 active CSW1"]
    end
    subgraph Isolated["Non-routed (no SVI)"]
        V110["VLAN 110 ISCSI-A 10.0.110.0/24<br/>CSW1 only"]
        V111["VLAN 111 ISCSI-B 10.0.111.0/24<br/>CSW2 only"]
        V120["VLAN 120 CLUSTER 10.0.120.0/24"]
        V130["VLAN 130 LIVE-MIGRATION 10.0.130.0/24"]
    end
```

The inter-switch trunk Po1 carries 10, 99, 100, 120, 130 — **never** 110/111.
This keeps each storage fabric physically and logically confined to one switch:
a spanning-tree event or misconfiguration on one fabric cannot affect the other.

### Failover mechanics

| Layer | Detects failure via | Typical time |
|---|---|---|
| HSRP gateway | hello 3 s / hold 10 s (defaults), uplink track | ≤ 10 s |
| LACP Po1 member | link down | < 1 s |
| LBFO / SET member | link down | < 1 s |
| MPIO path | iSCSI session timeout / link down | seconds; I/O retried on the other path |
| Cluster node | heartbeat (SameSubnetDelay 1 s × threshold 10) | ~10 s, then role moves |
| SMB CA share | witness service notifies clients | clients reconnect transparently |
| DHCP partner | MCLT + StateSwitchInterval | survivor serves immediately (own pool); full scope after 60 min |
| DFS-N | client referral cache, target failback | next access after target timeout |
| Hyper-V Replica | manual/planned failover decision | RTO = operator action |

## 5. Addressing Plan

| VLAN | Name | Subnet | Gateway | Routed | Notes |
|---|---|---|---|---|---|
| 10 | USERS | 10.0.10.0/24 | VIP .1 (CSW1 .2, CSW2 .3) | yes | DHCP failover scope `.50–.250` |
| 99 | MGMT | 10.0.99.0/24 | VIP .1 (.2/.3) | yes | switch management |
| 100 | SERVERS | 10.0.100.0/24 | VIP .1 (.2/.3) | yes | servers, cluster CNO and role |
| 110 | ISCSI-A | 10.0.110.0/24 | none | no | CSW1 only, MTU 9000 |
| 111 | ISCSI-B | 10.0.111.0/24 | none | no | CSW2 only, MTU 9000 |
| 120 | CLUSTER | 10.0.120.0/24 | none | no | heartbeat, CSV redirect |
| 130 | LIVE-MIGRATION | 10.0.130.0/24 | none | no | SET host vNIC |
| BR1 10 / 99 / 100 | — | 10.1.10.0/24, 10.1.99.0/24, 10.1.100.0/24 | .1 on BR1-R1 | yes | |

| Host / name | VLAN 100 | VLAN 110 | VLAN 111 | VLAN 120 | Other |
|---|---|---|---|---|---|
| DC01 / DC02 | .11 / .12 | — | — | — | DHCP partners |
| FS-CLU01 (CNO) | .20 | — | — | — | |
| SRV-FSN01 | .21 (team CLIENT) | .21 | .21 | .21 | |
| SRV-FSN02 | .22 | .22 | .22 | .22 | |
| FS01 (clustered role) | .25 | — | — | — | `\\FS01\Projects` |
| SRV-ISCSI01 | .30 | .30 (portal) | .30 (portal) | — | |
| SRV-HV01 | .41 (vNIC Management) | — | — | — | 10.0.130.41 LiveMigration |
| DC03 / BR1-FS01 / SRV-HV02 | 10.1.100.11 / .21 / .31 | — | — | — | BR1 |

| Device | Interface | IPv4 |
|---|---|---|
| HQ-R1 | Lo0, Gi0/0, Gi0/1, Gi0/2 | 10.0.0.1/32, 10.255.0.1/30, 10.255.0.5/30, 10.255.1.1/30 |
| HQ-CSW1 | Lo0, Gi0/0 | 10.0.0.2/32, 10.255.0.2/30 |
| HQ-CSW2 | Lo0, Gi0/0 | 10.0.0.3/32, 10.255.0.6/30 |
| BR1-R1 | Lo0, Gi0/0, Gi0/1.10/.99/.100 | 10.1.0.1/32, 10.255.1.2/30, 10.1.x.1/24 |
| BR1-SW1 | Vlan99 | 10.1.99.11/24 |

## 6. Device Configurations

| Device | File | Highlights |
|---|---|---|
| HQ-R1 | [configs/HQ-R1.cfg](configs/HQ-R1.cfg) | ECMP to both cores, WAN class for replication traffic |
| HQ-CSW1 | [configs/HQ-CSW1.cfg](configs/HQ-CSW1.cfg) | fabric A VLAN 110, HSRP active 99/100 + uplink tracking, Po1 LACP, `system mtu jumbo 9000`, SET trunk port |
| HQ-CSW2 | [configs/HQ-CSW2.cfg](configs/HQ-CSW2.cfg) | fabric B VLAN 111, HSRP active 10 + uplink tracking |
| BR1-R1 | [configs/BR1-R1.cfg](configs/BR1-R1.cfg) | relay to both DHCP partners |
| BR1-SW1 | [configs/BR1-SW1.cfg](configs/BR1-SW1.cfg) | DC03, BR1-FS01, SRV-HV02 |

Excerpt — the switch side of a SET host (no port-channel: SET is switch independent):

```text
interface GigabitEthernet2/1
 description SRV-HV01 SET member 1 - trunk for VM and host vNICs
 switchport mode trunk
 switchport trunk allowed vlan 10,100,130
 spanning-tree portfast edge trunk
```

## 7. Server Configurations

| Order | Script | Run on | Result |
|---|---|---|---|
| 1 | [Install-DomainController.ps1](servers/Install-DomainController.ps1) | DC01, DC02, DC03 | forest + 2 additional DCs (create sites HQ/BR1 as in project 08 before DC03) |
| 2 | [Set-DhcpFailover.ps1](servers/Set-DhcpFailover.ps1) | DC01 | DHCP on both DCs, scopes HQ/BR1, `DHCP-FO-HQ` 50/50 |
| 3 | [Set-ClusterNodeNetwork.ps1](servers/Set-ClusterNodeNetwork.ps1) | SRV-FSN01 (`-NodeNumber 1`), SRV-FSN02 (`2`) | LBFO CLIENT team, iSCSI/cluster addressing, jumbo, DNS registration off |
| 4 | [Install-IscsiTargetServer.ps1](servers/Install-IscsiTargetServer.ps1) | SRV-ISCSI01 | role, 2 LUNs, IQN-restricted target, portal on storage IPs only |
| 5 | [Connect-IscsiStorage.ps1](servers/Connect-IscsiStorage.ps1) | both nodes (`-InitializeDisks` on node 1) | MPIO, two persistent sessions, disks formatted |
| 6 | [New-FileServerCluster.ps1](servers/New-FileServerCluster.ps1) | SRV-FSN01 | validation, FS-CLU01, disk witness, network roles, FS01 + CA share |
| 7 | [New-DfsNamespaceReplication.ps1](servers/New-DfsNamespaceReplication.ps1) | DC01 | `\\corp.example.com\Files\Projects`, RG-Projects, schedule |
| 8 | [Enable-HyperVReplica.ps1](servers/Enable-HyperVReplica.ps1) | HV01 `-Phase Switch`; HV02 + HV01 `-Phase ReplicaServer`; HV01 `-Phase EnableVm` | SET, live migration network, Replica |

Before step 6, pre-stage the CNO if the installer lacks rights to create computer
objects: create disabled computer `FS-CLU01` in `OU=Servers`, grant the installing
account Full Control. After step 6, grant `FS-CLU01$` *Create Computer objects* on
the OU so it can create the `FS01` VCO.

DFSR on a clustered file server: install `FS-DFS-Replication` on **both** nodes
(done in step 6) and add the clustered role name `FS01` as the member — DFSR
follows the role when it fails over.

## 8. Implementation Procedure

1. **Network** — load the five Cisco configs. Verify `show etherchannel summary`
   (Po1 `SU`, members `P`), `show standby brief` (split active roles),
   `show interfaces trunk` (110/111 absent from Po1), `show ip ospf neighbor`.
2. **Domain** — DC01 forest, DC02 additional (HQ); create sites/subnets HQ
   `10.0.0.0/16` and BR1 `10.1.0.0/16`; DC03 in BR1.
3. **DHCP** — `Set-DhcpFailover.ps1`; check a client on VLAN 10 and BR1 gets a lease.
4. **Storage** — build SRV-ISCSI01, then each node: network script, MPIO
   (reboot), iSCSI connect. `mpclaim -s -d` must show two paths per LUN.
5. **Jumbo check** — `ping -f -l 8972 10.0.110.30` from each node succeeds; if it
   fails, MTU is not 9000 end to end (switch, vNIC, physical NIC).
6. **Cluster** — `New-FileServerCluster.ps1`; read the validation report; resolve
   any *failed* test (warnings about single-path networks are expected in a lab).
7. **DFS** — build BR1-FS01 (share `Projects` on D:), run the DFS script, wait for
   initial sync (Event 4104 on BR1-FS01).
8. **Hyper-V** — enable nested virtualisation on the HV VMs, run the three phases,
   create APP01 on HV01 before `-Phase EnableVm`.
9. **Test** — sections 9 and 11; record timings.

## 9. Failure Scenarios

| ID | Failure | Inject | Expected behaviour |
|---|---|---|---|
| FS-1 | Active cluster node crash | Turn off the owner of FS01 | Cluster detects in ~10 s, FS01 role and disks move to the other node; SMB CA clients pause then continue; a file copy in progress completes. |
| FS-2 | HQ-CSW1 failure | Power off HQ-CSW1 | HSRP VLAN 99/100 moves to CSW2 (≤ 10 s); fabric A disappears — every node keeps fabric B (MPIO 1 path); CLIENT teams and SET lose one member; CLUSTER network (CSW1 only) goes down, cluster communication continues over CLIENT. No role failover. |
| FS-3 | One iSCSI path cut | `shutdown` CSW2 Gi1/1 | Node 1 loses path B only; I/O continues on A; Event 32/MPIO path failure; no cluster action. |
| FS-4 | Storage (SRV-ISCSI01) lost | Turn off SRV-ISCSI01 | Both nodes lose disks; FS01 and witness offline — the documented SPOF. Cluster keeps quorum (2 node votes of 3). Recovery: restore target, `Start-ClusterGroup FS01`. |
| FS-5 | DHCP partner down | Stop DHCP on DC02 | DC01 answers all clients (its 50 % immediately; after MCLT and state switchover it owns the full scope). |
| FS-6 | WAN down | `shutdown` HQ-R1 Gi0/2 | BR1 users keep working on `\\corp.example.com\Files\Projects` via BR1-FS01 (referral to own site, DC03 namespace server); DFSR backlog grows and drains when the WAN returns. Conflicting edits of the same file: last writer wins, loser moved to `ConflictAndDeleted`. |
| FS-7 | HQ site loss (DR) | Turn off SRV-HV01 | On HV02: `Start-VMFailover -VMName APP01` (choose recovery point), `Complete-VMFailover`, start VM; re-IP if BR1 uses a different subnet (configure failover TCP/IP with `Set-VMNetworkAdapterFailoverConfiguration`). |
| FS-8 | Quorum loss | Turn off one node **and** detach the witness LUN | Remaining node has 1 of 3 votes → cluster service stops. Force start with `Start-ClusterNode -FixQuorum` only after confirming the other node is truly down. |

## 10. Troubleshooting

```mermaid
flowchart TD
    A["Clients cannot open \\\\FS01\\Projects"] --> B{"Get-ClusterGroup FS01<br/>Online?"}
    B -- "no" --> C{"Get-ClusterResource<br/>which resource failed?"}
    C -- "Physical Disk" --> D["Get-IscsiSession, mpclaim -s -d,<br/>switch ports VLAN 110/111"]
    C -- "IP / Network Name" --> E["Duplicate IP, CNO permissions on OU,<br/>Get-ClusterLog"]
    B -- "yes" --> F{"Resolve-DnsName FS01<br/>= 10.0.100.25?"}
    F -- "no" --> G["DNS record / stale cache"]
    F -- "yes" --> H["SMB: Get-SmbShare -ScopeName FS01,<br/>NTFS/share permissions, firewall"]
```

| Area | Commands |
|---|---|
| Cluster | `Get-ClusterNode`, `Get-ClusterGroup`, `Get-ClusterResource`, `Get-ClusterNetwork`, `Get-ClusterQuorum`, `Get-ClusterLog -Destination C:\Temp -TimeSpan 30` |
| iSCSI / MPIO | `Get-IscsiSession`, `Get-IscsiConnection`, `mpclaim -s -d`, `Get-MSDSMGlobalDefaultLoadBalancePolicy`; on target `Get-IscsiServerTarget` |
| SMB CA | `Get-SmbShare -ScopeName FS01 \| fl ContinuouslyAvailable`, `Get-SmbWitnessClient`, `Get-SmbOpenFile` |
| DFS | `dfsutil /pktinfo`, `Get-DfsnFolderTarget`, `Get-DfsrBacklog`, `Get-DfsrState`, DFSR event log 2213 (dirty shutdown: `Resume` via WMI/`dfsrdiag`) |
| DHCP failover | `Get-DhcpServerv4Failover`, `Get-DhcpServerv4ScopeStatistics -Failover`, Event 20255+ in DHCP-Server/Operational |
| Hyper-V Replica | `Measure-VMReplication`, `Get-VMReplication`, `Resume-VMReplication -Resynchronize` |
| Network | `show standby brief`, `show etherchannel summary`, `show interfaces trunk`, `show spanning-tree vlan 110`, `show system mtu`, `show mac address-table vlan 110` |

## 11. Testing and Validation

| Test ID | Procedure | Expected result | Actual result |
|---|---|---|---|
| T09-01 | `Test-Cluster` report | No failed tests | to be recorded by learner |
| T09-02 | `mpclaim -s -d` on both nodes | 2 paths per LUN, policy Round Robin | to be recorded by learner |
| T09-03 | `Get-ClusterNetwork` | CLIENT role 3, CLUSTER 1, ISCSI-A/B 0 | to be recorded by learner |
| T09-04 | Copy a 2 GB file to `\\FS01\Projects`, run FS-1 mid-copy | Copy completes without error | to be recorded by learner |
| T09-05 | `Move-ClusterGroup FS01` (planned) | Role moves, clients unaffected | to be recorded by learner |
| T09-06 | FS-2 (power off HQ-CSW1) | No role failover; gateway reachable via CSW2; `mpclaim` shows 1 path | to be recorded by learner |
| T09-07 | `show interfaces trunk` on both cores | VLAN 110/111 not allowed on Po1 | to be recorded by learner |
| T09-08 | FS-5 and renew a lease on CL01 | Lease from DC01 | to be recorded by learner |
| T09-09 | From CL-BR1-01: `dfsutil /pktinfo` after opening the namespace | Active target `\\BR1-FS01\Projects` | to be recorded by learner |
| T09-10 | Create file at BR1, check HQ | Appears on FS01 within the schedule; backlog 0 | to be recorded by learner |
| T09-11 | `Measure-VMReplication -VMName APP01` | State Replicating, Health Normal | to be recorded by learner |
| T09-12 | Test failover `Start-VMFailover -AsTest` on HV02 | Test VM boots isolated; `Stop-VMFailover` cleans up | to be recorded by learner |
| T09-13 | `show standby brief` | Vlan10 active CSW2; Vlan99/100 active CSW1 | to be recorded by learner |

## 12. Final Documentation

### As-built summary

| Component | Value |
|---|---|
| Cluster | FS-CLU01 10.0.100.20, nodes SRV-FSN01/02, quorum node majority + disk witness |
| Clustered role | FS01 10.0.100.25, share `Projects` (CA, ABE) on ReFS `FS01-Data` |
| Storage | SRV-ISCSI01, target `fsclu01`, portals 10.0.110.30 / 10.0.111.30, LUNs Witness 1 GB, Data01 100 GB |
| DFS | `\\corp.example.com\Files` (DC01, DC03), folder Projects → FS01, BR1-FS01; RG-Projects, 32 Mb/s 07:00–19:00 weekdays |
| DHCP | `DHCP-FO-HQ` DC01↔DC02, load balance 50/50, scopes 10.0.10.0, 10.1.10.0 |
| Hyper-V | SET on HV01; Replica HV01 → HV02, 300 s, 4 recovery points, Kerberos/HTTP 80 |
| Network | HSRPv2: VLAN 10 CSW2, VLAN 99/100 CSW1; Po1 LACP; storage VLANs isolated per switch |

### Change log

| Version | Date | Change |
|---|---|---|
| 1.0 | 2026-12-01 | Initial HA design, configs, scripts (static review) |
| 1.1 | to be recorded by learner | As-built corrections |

### Runbook

- **Patch a cluster node (Cluster-Aware Updating or manual):** `Suspend-ClusterNode -Drain`, patch, reboot,
  `Resume-ClusterNode -Failback Immediate`, repeat for the other node. Never patch both at once.
- **Replace a failed switch:** load the saved config, confirm VLAN 110/111 placement, `show etherchannel summary`,
  then verify `mpclaim` shows two paths again.
- **Planned DR test (quarterly):** `Start-VMFailover -AsTest` for APP01 on HV02; record RTO.
- **Real DR:** stop APP01 on HV01 if reachable (`Start-VMFailover -Prepare` for planned), fail over on HV02, complete,
  then `Set-VMReplication -Reverse` once HQ is back.
- **DFSR health weekly:** `Get-DfsrBacklog` < 100 files; investigate staging quota (Event 4202/4204) if higher.
- **Extensions:** replace SRV-ISCSI01 with Storage Spaces Direct; add a cloud/file-share witness at BR1; Storage
  Replica for the data volume; Scale-Out File Server for Hyper-V over SMB.
