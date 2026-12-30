# Lab 01-07 — FlexVPN and GETVPN Enterprise Overlay: Six Faults and a PQC Readiness Plan

| Item | Value |
|---|---|
| Lab ID | `scor-lab-01-07-flexvpn-getvpn-pqc-readiness` |
| Track / Module | Security — CCNP Security SCOR — [01 Security Concepts](../../README.md) |
| Level | 3 Advanced |
| Difficulty | Expert |
| Estimated time | 300 minutes |
| Platforms | GNS3, CML, EVE-NG — 5 × Catalyst 8000V (8 GB host RAM per node recommended for 17.x; CSR1000v needs less) |
| Requirements | Catalyst 8000V / CSR1000v images obtained legally; lab 01-02 PKI; Python 3.10+. Open-source path covers FlexVPN only (strongSwan) |
| Exam mapping | Cisco 350-701 SCOR v2.0 — 1.1, 1.5, 1.6 |
| Validation status | Static review — router configs not executed on an emulator; IOS XE output is representative. `sign-router-csr.sh` and `pqc_readiness.py` were executed while writing the lab (section 10, real output) |

## 1. Objective

- Build and troubleshoot **FlexVPN** hub-and-spoke with RSA certificates, certificate maps, IKEv2 configuration
  exchange (address pool), **IKEv2 routing** (route injection with a floating distance) and NHRP spoke-to-spoke
  shortcuts over Virtual-Templates.
- Build and troubleshoot **GETVPN**: key server, GDOI registration (UDP 848), group policy ACL, unicast rekeys
  signed with an RSA key, tunnel-header preservation on a private WAN with OSPF.
- Explain why GETVPN fits a private any-to-any WAN and FlexVPN/DMVPN fit the Internet (objective 1.6).
- Produce a post-quantum migration plan from a crypto inventory: harvest-now-decrypt-later exposure, hybrid ML-KEM,
  IKEv2 PPK, signature migration (objectives 1.1, 1.5).

## 2. Scenario

*corp.example.com* buys a private MPLS WAN (any-to-any, carrier is not trusted with clear text) and keeps the
Internet as backup. Design: GETVPN on the WAN (no tunnels, the carrier keeps routing on original addresses, full
mesh for free), FlexVPN with certificates on the Internet (distance 250, used only when OSPF over MPLS fails).
After a partner's change the network is unstable. Then the board asks: *"Is our VPN quantum-safe?"*

## 3. Required Devices

| Device | Image | Role |
|---|---|---|
| HQ-R1 | Catalyst 8000V 17.x | FlexVPN hub (`FLEX-HUB`, Virtual-Template1, pool 10.254.0.10–50), GETVPN GM, OSPF CE |
| BR1-R1, BR2-R1 | Catalyst 8000V 17.x | FlexVPN spokes (Tunnel1 + Virtual-Template1 for shortcuts), GETVPN GMs |
| ISP | Catalyst 8000V 17.x | Internet (global) + private WAN in VRF `MPLS` running OSPF with the CEs |
| KS1 | Catalyst 8000V 17.x | GETVPN key server and NTP master |

## 4. Topology

```mermaid
flowchart TB
    KS["KS1 key server<br/>10.0.100.10"] ---|"G1 – G4 10.0.100.0/24"| HQ
    HQ["HQ-R1<br/>G1 203.0.113.2 · G3 172.20.0.2<br/>Lo100 10.254.0.1 · LAN 10.0.10.1/24"]
    ISP["ISP<br/>global: Internet G1–G3<br/>VRF MPLS: G4–G6 + OSPF"]
    B1["BR1-R1<br/>G1 198.51.100.2 · G3 172.20.1.2<br/>LAN 10.1.10.1/24"]
    B2["BR2-R1<br/>G1 198.51.100.6 · G3 172.20.2.2<br/>LAN 10.2.10.1/24"]
    HQ ---|"G1–G1 Internet"| ISP
    HQ ---|"G3–G4 MPLS"| ISP
    B1 ---|"G1–G2 Internet"| ISP
    B1 ---|"G3–G5 MPLS"| ISP
    B2 ---|"G1–G3 Internet"| ISP
    B2 ---|"G3–G6 MPLS"| ISP
    HQ -. "FlexVPN (IKEv2 certs) backup" .- B1
    HQ -. "FlexVPN backup" .- B2
    B1 -. "NHRP shortcut (Virtual-Access)" .- B2
```

GETVPN has no tunnels: every GM encrypts LAN-to-LAN traffic on its MPLS interface with the **group** SA it
downloaded from KS1, keeping the original IP header.

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| HQ-R1 | G1 / G2 / G3 / G4 / Lo100 | 203.0.113.2/30, 10.0.10.1/24, 172.20.0.2/30, 10.0.100.1/24, 10.254.0.1/32 | Internet, users, MPLS, DC, overlay |
| BR1-R1 | G1 / G2 / G3 / Tunnel1 | 198.51.100.2/30, 10.1.10.1/24, 172.20.1.2/30, from FLEX-POOL | |
| BR2-R1 | G1 / G2 / G3 / Tunnel1 | 198.51.100.6/30, 10.2.10.1/24, 172.20.2.2/30, from FLEX-POOL | |
| ISP | G1 / G2 / G3 (global) | 203.0.113.1/30, 198.51.100.1/30, 198.51.100.5/30 | Internet |
| ISP | G4 / G5 / G6 (VRF MPLS) | 172.20.0.1/30, 172.20.1.1/30, 172.20.2.1/30 | Private WAN PE |
| KS1 | G1 | 10.0.100.10/24 | Key server, NTP |

## 6. VLAN Table

Not applicable — routed interfaces only.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [configs/initial/](configs/initial/) | Starting configs with six injected faults |
| [configs/final/](configs/final/) | Working configs (`HQ-R1`, `BR1-R1`, `BR2-R1`, `ISP`, `KS1`) |
| [scripts/sign-router-csr.sh](scripts/sign-router-csr.sh) | Signs a router CSR with the lab 01-02 issuing CA |
| [scripts/pqc_readiness.py](scripts/pqc_readiness.py), [data/crypto-inventory.csv](data/crypto-inventory.csv) | PQC triage |

## 8. Implementation Steps

**Task 1 — PKI preparation.** Build the PKI with lab 01-02 (`bash ../scor-lab-01-02-crypto-pki-ikev2-vti/scripts/pki-lab.sh ./pki-work`).
On KS1 generate the rekey key first: `crypto key generate rsa label GETVPN-REKEY modulus 2048 exportable`.

**Task 2 — Load the initial configs**, then enrol the three routers:

```text
HQ-R1(config)# crypto pki authenticate CORP-ISSUING      ! paste issuing.crt (and trust root.crt as a second trustpoint in production)
HQ-R1(config)# crypto pki enroll CORP-ISSUING            ! copy the CSR it prints into hq-r1.csr
$ bash scripts/sign-router-csr.sh pki-work hq-r1.csr hq-r1.corp.example.com
HQ-R1(config)# crypto pki import CORP-ISSUING certificate   ! paste the signed certificate
```

Check `show clock` and `show ntp associations` first — certificates are date-checked.

**Task 3 — Bring up GETVPN and find its faults.**

| Check | Command | Healthy |
|---|---|---|
| OSPF over MPLS | `show ip ospf neighbor` on each CE | FULL to the PE |
| GM registration | `show crypto gdoi group GETVPN-WAN` (GM) | `Registration status: Registered`, KS 10.0.100.10 |
| Policy | `show crypto gdoi gm acl` (GM), `show crypto gdoi ks policy` (KS) | Deny lines for 848/OSPF/KS, permit 10/8 ↔ 10/8 |
| Members | `show crypto gdoi ks members` (KS) | 3 GMs |
| Data plane | `show crypto ipsec sa interface GigabitEthernet3` | One inbound/outbound SA pair shared by **all** peers |
| Rekey | `show crypto gdoi ks rekey`, `show crypto gdoi gm rekey` | Unicast rekeys sent / received |

**Task 4 — Bring up FlexVPN and find its faults.**

| Check | Command | Healthy |
|---|---|---|
| Certificates | `show crypto pki certificates verbose`, `show crypto pki trustpoints status` | Valid, issuer *Corp Example Issuing CA* |
| IKEv2 | `show crypto ikev2 sa detailed`, `debug crypto ikev2` | READY, `Auth sign: RSA`, `Auth verify: RSA` |
| Authorization | `show crypto ikev2 session detailed` | Assigned address from FLEX-POOL, routes received |
| Routes | `show ip route static` on spokes | `S 10.0.0.0/16 [250/0] via Tunnel1` (floating) |
| Shortcut | Shut BR1 G3 (MPLS), `traceroute 10.2.10.1 source 10.1.10.1` twice, `show ip nhrp`, `show interfaces virtual-access 1` | Second trace direct to BR2 over a Virtual-Access |

**Task 5 — Failover test.** With all faults fixed, shut `GigabitEthernet3` on BR1-R1. Within the OSPF dead
interval (40 s on point-to-point) BR1 must use the FlexVPN routes for 10.0.0.0/16 and 10.2.0.0/16. Restore G3 and
confirm the OSPF routes win again (AD 110 < 250).

**Task 6 — PQC readiness.**

```bash
python3 scripts/pqc_readiness.py data/crypto-inventory.csv --horizon 7
python3 scripts/pqc_readiness.py data/crypto-inventory.csv --horizon 12
```

Write a one-page plan: what to do now (TLS 1.3 everywhere, AES-256, PPK or hybrid ML-KEM where vendor support
exists, crypto-agility: algorithms in profiles not hard-coded), what to plan (PQC PKI), and what is fine.

## 9. Verification

| # | Success criterion (measurable) | Command |
|---|---|---|
| 1 | KS1 lists **3** registered GMs; each GM `Registered` with the same TEK SPI | `show crypto gdoi ks members`, `show crypto gdoi` |
| 2 | OSPF FULL on all three CE–PE links **after** GM registration | `show ip ospf neighbor` |
| 3 | `ping 10.2.10.1 source 10.1.10.1 repeat 100` 100 %; encrypt/decrypt counters on G3 rise by ≥ 100 | `show crypto ipsec sa interface G3 \| include pkts` |
| 4 | On HQ-R1 two IKEv2 SAs with `Auth sign: RSA`; each spoke has an address from 10.254.0.10–50 | `show crypto ikev2 sa detailed`, `show ip interface brief` |
| 5 | With BR1 G3 down, `show ip route 10.0.10.0` on BR1 shows the static route with distance 250 via Tunnel1, and 10.2.10.1 is reached over a Virtual-Access after the second traceroute | Task 5 |
| 6 | PQC plan lists 3 P1 items with a concrete action and owner | Task 6 |

## 10. Expected Output

Representative IOS XE output (final state):

```text
KS1# show crypto gdoi ks members | include Group Member ID|Rekeys sent
Group Member ID    : 172.20.0.2       GM Version: 1.0.x
 Rekeys sent       : 2
Group Member ID    : 172.20.1.2       GM Version: 1.0.x
 Rekeys sent       : 2
Group Member ID    : 172.20.2.2       GM Version: 1.0.x
 Rekeys sent       : 2

BR1-R1# show crypto gdoi | include Group Name|Registration status|Key Server|Rekeys received
    Group Name               : GETVPN-WAN
       Registration status    : Registered
       Registered with        : 10.0.100.10
       Rekeys received        : 2

HQ-R1# show crypto ikev2 sa detailed | include Remote|Auth|Encr
Tunnel-id Local                 Remote                fvrf/ivrf            Status
      Encr: AES-GCM, keysize: 256, PRF: SHA384, Hash: None, DH Grp:20, Auth sign: RSA, Auth verify: RSA
      Remote id: hostname=br1-r1.corp.example.com,cn=br1-r1.corp.example.com,ou=VPN,o=Corp Example

BR1-R1# show ip route 10.0.10.0          ! with G3 (MPLS) shut
Routing entry for 10.0.0.0/16
  Known via "static", distance 250, metric 0 (connected)
  Routing Descriptor Blocks:
  * directly connected, via Tunnel1
```

Real output of the helper scripts:

```text
$ bash scripts/sign-router-csr.sh pki-work br2-r1.csr br2-r1.corp.example.com > br2-r1.pem
Certificate request self-signature verify OK
subject=O = Corp Example, OU = VPN, CN = br2-r1.corp.example.com
issuer=O = Corp Example, CN = Corp Example Issuing CA
notBefore=Dec 30 13:05:38 2026 GMT
notAfter=Dec 30 13:05:38 2027 GMT

$ python3 scripts/pqc_readiness.py data/crypto-inventory.csv
P1  FlexVPN Internet overlay     HNDL: quantum-vulnerable key exchange protects data for 10y >= 7y -> hybrid ML-KEM (TLS 1.3 X25519MLKEM768 / IKEv2 RFC 9370) or IKEv2 PPK (RFC 8784)
P1  GETVPN private WAN           HNDL: quantum-vulnerable key exchange protects data for 10y >= 7y -> hybrid ML-KEM (TLS 1.3 X25519MLKEM768 / IKEv2 RFC 9370) or IKEv2 PPK (RFC 8784)
P1  Payroll archive TLS export   HNDL: quantum-vulnerable key exchange protects data for 25y >= 7y -> hybrid ML-KEM (TLS 1.3 X25519MLKEM768 / IKEv2 RFC 9370) or IKEv2 PPK (RFC 8784); no forward secrecy / legacy TLS -> move to TLS 1.3 now; AES-128 -> prefer AES-256 for long-lived data
P2  Router certificates          quantum-vulnerable signatures -> plan ML-DSA/SLH-DSA PKI, trust anchors first
P2  Root CA                      quantum-vulnerable signatures -> plan ML-DSA/SLH-DSA PKI, trust anchors first
P3  Remote-access VPN            quantum-vulnerable key exchange, short data lifetime -> migrate with vendor support
P3  Customer portal TLS          quantum-vulnerable key exchange, short data lifetime -> migrate with vendor support
P3  SSH to network devices       quantum-vulnerable key exchange, short data lifetime -> migrate with vendor support
P4  Backup encryption at rest    symmetric 256-bit / no public-key dependency: adequate
```

## 11. Troubleshooting Scenarios

Six faults are in `configs/initial/`. Symptoms in the order you will meet them:

| # | Symptom |
|---|---|
| T1 | As soon as the first GM registers, OSPF on that CE goes down and the GM later fails to re-register |
| T2 | BR2-R1 never registers; KS1 logs a registration for an unknown group |
| T3 | No spoke can build FlexVPN; HQ-R1 debug: *no matching profile / certificate map* |
| T4 | After T3, BR1-R1 still fails; BR2-R1 works; BR1 logs certificate validation failures that mention the CRL |
| T5 | FlexVPN up, but during the failover test BR1 cannot reach 10.0.10.0/24 (routes from the hub missing) |
| T6 | During failover BR1→BR2 traffic always hairpins through the hub; BR2 rejects the shortcut IKE session |

<details><summary>Answer key</summary>

| # | Device | Root cause | Fix | Lesson |
|---|---|---|---|---|
| T1 | KS1 | Group policy `permit ip any any` encrypts OSPF to the PE (not a GM) and GDOI UDP 848 itself | Specific policy: deny 848, OSPF and KS traffic; permit 10/8 ↔ 10/8 | GETVPN policy defines what is encrypted for **every** GM — exclude control-plane and KS traffic |
| T2 | BR2-R1 | `identity number 1001` — no such group on the KS | `identity number 1000` | Group identity must match the KS |
| T3 | HQ-R1 | Certificate map `issuer-name co cn = corp example root ca`, but router certificates are issued by the *Issuing* CA | `issuer-name co cn = corp example issuing ca` | A cert map matches the **end-entity** certificate fields |
| T4 | BR1-R1 | `revocation-check crl` and the CDP `http://pki.corp.example.com/issuing.crl` is unreachable — validation fails closed | Publish the CRL, or in the lab `revocation-check crl none` (CRL, fall back to none) | Revocation must be reachable; decide fail-open vs fail-closed deliberately |
| T5 | HQ-R1 | `route set access-list FLEX-ROUTES` missing in the hub's authorization policy: hub sends only its interface route | Add it | IKEv2 routing: what each side advertises is in its own authorization policy |
| T6 | BR2-R1 | FLEX-SPOKE profile has no `virtual-template 1`, so BR2 cannot accept the incoming shortcut IKE session from BR1 | Add `virtual-template 1` | Spoke-to-spoke needs a Virtual-Template on the *receiving* spoke too |

</details>

## 12. Final Solution

Load [configs/final/](configs/final/). Summary of the design:

| Function | GETVPN (private WAN) | FlexVPN (Internet) |
|---|---|---|
| Topology | Any-to-any, tunnel-less, group SA | Hub-and-spoke + dynamic spoke-to-spoke |
| Keying | KS distributes TEK/KEK via GDOI (UDP 848), unicast rekeys signed by RSA | IKEv2 per peer, RSA certificates, cert map |
| Header | Original IP header preserved — carrier routes on it, QoS/multicast work | New outer header (GRE/IPsec) |
| Routing | OSPF CE–PE, unchanged | IKEv2 route injection, floating distance 250 |
| Needs | Private routed WAN (not the Internet — RFC 1918 headers exposed) | Any IP transport, NAT-T |

## 13. Lessons Learned

- Pick the VPN type for the transport: GETVPN needs a private network that routes your addresses; FlexVPN/DMVPN
  build their own overlay over the Internet.
- Most certificate-based VPN failures are time, chain, map, or revocation problems — check them in that order.
- In GETVPN the KS policy is the single most dangerous object: one `permit ip any any` breaks routing everywhere.
- Quantum risk is about data lifetime: anything that must stay secret for years and crosses the Internet today
  needs a hybrid post-quantum key exchange plan now.

## 14. Cleanup and Reset

Wipe the five nodes (GNS3/CML reset or `write erase` + reload), or reload `configs/initial` to repeat. Delete the lab
PKI and CSRs: `rm -rf pki-work *.csr *.crt *.pem`. On KS1 remove the key with
`crypto key zeroize rsa GETVPN-REKEY` if you keep the node.
