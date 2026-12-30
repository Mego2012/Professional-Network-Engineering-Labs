# Lab 02-05 — Secure Firewall VPN Fundamentals: Site-to-Site, Remote Access and Tunnel Troubleshooting

| Item | Value |
|---|---|
| Lab ID | `scor-lab-02-05-ftd-site-to-site-remote-access-vpn` |
| Track / Module | Security — CCNP Security SCOR — [02 Network Security](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Intermediate |
| Estimated time | 240 minutes |
| Platforms | One Linux VM (namespaces), or GNS3 / CML (5 nodes) / EVE-NG |
| Requirements | strongSwan 5.9 (`strongswan-swanctl`, `charon-systemd`, `strongswan-pki`, `libcharon-extra-plugins`); Catalyst 8000V for BR-R1; optional FTDv + FMCv 7.4+ and Cisco Secure Client 5.x |
| Exam mapping | Cisco 350-701 SCOR v2.0 — 2.9, 2.10 |
| Validation status | Namespace lab **executed** while writing (strongSwan 5.9.13, userspace IPsec because the build kernel had no ESP support — see section 10); real output quoted. BR-R1 config and FTD/FMC steps are static review; FTD output is representative |

## 1. Objective

- Configure a certificate-authenticated IKEv2 site-to-site VPN (policy-based, as FTD builds it) and a remote-access
  VPN with an address pool, split tunnelling and certificate authentication (as Secure Client does with FTD).
- Know where each setting lives in FMC (topology, endpoints, IKE policy, IPsec proposal, protected networks, NAT
  exemption, access control bypass; RA connection profile, group policy, address pool, client profile).
- Read IKEv2 exchanges (IKE_SA_INIT, IKE_AUTH, CREATE_CHILD_SA) and diagnose the three most common failures —
  proposal mismatch, identity/authentication failure and traffic-selector mismatch — from logs and `show` output.

## 2. Scenario

The HQ firewall terminates (1) a site-to-site tunnel to a branch router and (2) teleworker VPN sessions. Security
policy: IKEv2 only, AES-GCM-256, ECDH group 20 (P-384) or better, certificates from the internal CA (no shared
keys), teleworkers reach only the HQ server LAN (split tunnel).

## 3. Required Devices

| Device | Image | Role |
|---|---|---|
| HQ-FW | Ubuntu 24.04 + strongSwan (or FTDv managed by FMCv) | VPN head-end: outside 203.0.113.1, inside 10.0.10.1 |
| BR-R1 | Catalyst 8000V (or the namespace `vpn-brgw`) | Branch peer 203.0.113.2, LAN 10.20.0.0/24 |
| RA-CLIENT | Ubuntu 24.04 + strongSwan (or Windows/macOS with Secure Client) | Teleworker 203.0.113.50 |
| HQ-SRV | Ubuntu 24.04 | Server 10.0.10.10 |
| INET-SW | Unmanaged switch | Internet segment |

## 4. Topology

```mermaid
flowchart LR
    subgraph HQ["HQ 10.0.10.0/24"]
      SRV["HQ-SRV 10.0.10.10"]
    end
    FW["HQ-FW<br/>outside 203.0.113.1"] --- SRV
    INET(("INET-SW<br/>203.0.113.0/24"))
    FW --- INET
    BR["BR-R1 203.0.113.2<br/>LAN 10.20.0.0/24"] --- INET
    RA["RA-CLIENT 203.0.113.50<br/>pool 10.0.50.10-50"] --- INET
    BR <-. "S2S IKEv2: 10.20.0.0/24 ⇄ 10.0.10.0/24" .-> FW
    RA <-. "RA IKEv2: 10.0.50.x ⇄ 10.0.10.0/24 (split)" .-> FW
```

## 5. IP Addressing Table

| Node | Interface | IPv4 |
|---|---|---|
| HQ-FW | outside / inside | 203.0.113.1/24, 10.0.10.1/24 |
| BR-R1 | G1 / Loopback10 | 203.0.113.2/24, 10.20.0.1/24 |
| RA-CLIENT | eth0 / virtual IP | 203.0.113.50/24, 10.0.50.10–50 from `ra-pool` |
| HQ-SRV | eth0 | 10.0.10.10/24, gateway 10.0.10.1 |

## 6. VLAN Table

Not applicable.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [configs/strongswan/hq/swanctl.conf](configs/strongswan/hq/swanctl.conf) | HQ head-end: `s2s-br` and `ra` connections, `ra-pool` |
| [configs/strongswan/br/swanctl.conf](configs/strongswan/br/swanctl.conf) | Branch peer (namespace path) |
| [configs/strongswan/ra/swanctl.conf](configs/strongswan/ra/swanctl.conf) | Remote-access client |
| [configs/final/BR-R1.cfg](configs/final/BR-R1.cfg) | Catalyst 8000V branch: IKEv2 crypto map to the HQ FTD, NAT exemption |
| [scripts/vpn-netns.sh](scripts/vpn-netns.sh) | `up` (lab CA, 6 namespaces, 3 charon instances), `test`, `break 1/2/3/fix`, `down` |

## 8. Implementation Steps

### Part A — Runnable IKEv2 lab

```bash
sudo apt install -y strongswan-swanctl charon-systemd strongswan-pki libcharon-extra-plugins iputils-ping
sudo bash scripts/vpn-netns.sh up       # add LIBIPSEC=1 if charon.log shows "unable to add SAD entry"
sudo bash scripts/vpn-netns.sh test
```

Read `swanctl.conf` side by side with the FTD terms:

| strongSwan | FTD / FMC |
|---|---|
| `proposals = aes256gcm16-prfsha384-ecp384` | IKEv2 policy: AES-GCM-256, PRF SHA-384, DH group 20 |
| `esp_proposals = aes256gcm16-ecp384` | IKEv2 IPsec proposal ESP AES-GCM-256 + PFS group 20 |
| `local_ts` / `remote_ts` | Protected networks (crypto ACL) of each endpoint |
| `auth = pubkey`, `certs`, `id` | Authentication type *Certificate*, enrolled identity certificate, peer identity |
| `start_action = trap` | Tunnel built on interesting traffic (FTD default) |
| `dpd_delay` | Dead peer detection (IKEv2 policy/tunnel settings) |
| `pools`, `vips` | RA address pool, client virtual IP |
| `ra-split local_ts = 10.0.10.0/24` | Group policy *Split tunnelling: Tunnel networks specified below* |

### Part B — FTD site-to-site in FMC (Cisco path)

1. *Objects → PKI → Cert Enrollment*: enrol HQ-FW (manual/SCEP/PKCS12) with the lab CA; *Devices → Certificates*
   → add to FTD.
2. *Devices → VPN → Site To Site → + Site to Site VPN*: topology **Point to Point**, **IKEv2**, policy-based (crypto
   map). Node A: HQ-FTD, interface `outside`, protected network `HQ-LAN 10.0.10.0/24`. Node B: *Extranet* `BR-R1`
   203.0.113.2, protected network `BR-LAN 10.20.0.0/24`.
3. *IKE* tab: IKEv2 policy AES-GCM-256 / SHA384 PRF / group 20; authentication *Certificate*.
4. *IPsec* tab: proposal ESP AES-GCM-256; enable PFS group 20; lifetime defaults.
5. *Advanced*: leave *Bypass Access Control policy for decrypted traffic (sysopt permit-vpn)* **off** and write ACP
   rules for 10.20.0.0/24 ⇄ 10.0.10.0/24 so decrypted traffic is inspected.
6. *Devices → NAT*: manual NAT rule *before* the dynamic PAT: source `HQ-LAN` → `HQ-LAN` (static, identity),
   destination `BR-LAN` → `BR-LAN`, *Do not proxy ARP*, *Perform route lookup*. Without this exemption, traffic to
   the branch is PAT-ed and no longer matches the protected networks.
7. Deploy. Configure BR-R1 from `configs/final/BR-R1.cfg` and enrol its trustpoint (`crypto pki authenticate
   LAB-CA`, `crypto pki enroll LAB-CA`, sign the CSR with the lab CA, `crypto pki import LAB-CA certificate`).
8. From BR-R1: `ping 10.0.10.10 source Loopback10`.

### Part C — FTD remote access with Secure Client (Cisco path)

1. *Objects → Address Pools*: `RA-POOL` 10.0.50.10–10.0.50.50. *Objects → Secure Client File*: upload the Secure Client
   packages for Windows/macOS/Linux and a client profile (XML created with the profile editor; host entry
   `vpn.corp.example.com`, primary protocol IKEv2 or SSL).
2. *Devices → Remote Access → +* (wizard): name `RA-CORP`, protocols SSL and IPsec-IKEv2, target FTD.
3. Connection profile `CORP`: authentication *Client Certificate Only* (or *AAA Only* with RADIUS to ISE/FreeRADIUS,
   or *Client Certificate & AAA*); address pool `RA-POOL`; group policy `GP-SPLIT`: DNS 10.0.10.53, split tunnel
   *Tunnel networks specified below* with `HQ-LAN`, Secure Client profile attached.
4. Access & certificate: interface `outside`, identity certificate for `vpn.corp.example.com`; enable DTLS; leave
   *Bypass Access Control policy* off and add ACP rule `RA-POOL → HQ-LAN`.
5. NAT exemption `HQ-LAN` ⇄ `RA-POOL` (same pattern as Part B step 6). Deploy.
6. On the client, browse to `https://vpn.corp.example.com` once (web deploy of Secure Client) or install the package,
   connect, and check *Statistics* and *Route Details* (only 10.0.10.0/24 secured).

### Part D — Troubleshooting tunnel establishment (runnable)

Inject one fault at a time and record what each side says, then compare with the FTD equivalents:

```bash
sudo bash scripts/vpn-netns.sh break 1    # ESP proposal mismatch
sudo bash scripts/vpn-netns.sh break 2    # wrong peer identity expected by the branch
sudo bash scripts/vpn-netns.sh break 3    # traffic selector (protected network) mismatch
sudo bash scripts/vpn-netns.sh break fix
```

FTD toolbox: `show crypto ikev2 sa detail`, `show crypto ipsec sa peer 203.0.113.2`, `show vpn-sessiondb l2l`,
`show vpn-sessiondb anyconnect`, `debug crypto ikev2 protocol 127` / `platform 127` (lab only, then
`undebug all`), `capture CAP-IKE interface outside match udp any any eq 500` (and 4500), `packet-tracer input inside
icmp 10.0.10.10 8 0 10.20.0.1 detailed` (shows the VPN phase and the NAT exemption), and FMC *Devices → VPN →
Troubleshooting* / *Overview → Dashboards → Site to Site VPN*.

## 9. Verification

| # | Success criterion (measurable) | Command |
|---|---|---|
| 1 | Site-to-site: 3/3 pings BR LAN → HQ LAN; IKE SA ESTABLISHED, CHILD_SA INSTALLED with ESP AES_GCM_16-256 and non-zero in/out packet counters | `vpn-netns.sh test` |
| 2 | Remote access: client gets 10.0.50.10/32; TS `10.0.50.10/32 === 10.0.10.0/24` (split); 3/3 pings | `vpn-netns.sh test` |
| 3 | Each injected fault produces the log signature in the section 11 table; `break fix` restores the tunnel | `vpn-netns.sh break N` |
| 4 | (Cisco path) `show crypto ipsec sa` encaps/decaps increase on both FTD and BR-R1; `packet-tracer` shows NAT exemption and VPN encrypt phase | FTD / IOS XE |
| 5 | (Cisco path) `show vpn-sessiondb anyconnect` lists the user with the assigned IP and group policy `GP-SPLIT` | FTD |

## 10. Expected Output

Real output of `vpn-netns.sh test` (`LIBIPSEC=1`, strongSwan 5.9.13):

```text
--- site-to-site: traffic from BR LAN triggers the tunnel (start_action = trap)
3 packets transmitted, 3 received, 0% packet loss, time 2003ms
s2s-hq: #1, ESTABLISHED, IKEv2, de35a944ed46f70e_i* 60a57e8eddb2b656_r
local  'CN=br-gw.corp.example.com' @ 203.0.113.2[4500]
remote 'CN=hq-gw.corp.example.com' @ 203.0.113.1[4500]
established 4s ago, rekeying in 14325s
lan-lan: #2, reqid 1, INSTALLED, TUNNEL-in-UDP, ESP:AES_GCM_16-256
installed 4s ago, rekeying in 3325s, expires in 3956s
in  9349284d,    252 bytes,     3 packets,     0s ago
out 8d52e1a9,    252 bytes,     3 packets,     0s ago
--- remote access: client initiates, receives a virtual IP from ra-pool
[IKE] IKE_SA corp-vpn[1] established between 203.0.113.50[CN=alice.corp.example.com]...203.0.113.1[CN=hq-gw.corp.example.com]
[IKE] CHILD_SA corp{1} established with SPIs 2f4e4c15_i 43f7fe82_o and TS 10.0.50.10/32 === 10.0.10.0/24
inet 10.0.50.10/32
3 packets transmitted, 3 received, 0% packet loss, time 2003ms
--- HQ-GW SAs
ra: #2, ESTABLISHED, IKEv2, 86b1043d294f0d1f_i 6c21191925372272_r*
  ra-split: #3, reqid 2, INSTALLED, TUNNEL-in-UDP, ESP:AES_GCM_16-256
s2s-br: #1, ESTABLISHED, IKEv2, de35a944ed46f70e_i 60a57e8eddb2b656_r*
  lan-lan: #2, reqid 1, INSTALLED, TUNNEL-in-UDP, ESP:AES_GCM_16-256
```

`TUNNEL-in-UDP` appears because userspace IPsec always encapsulates ESP in UDP 4500. With kernel ESP (the default on
a normal Ubuntu VM) the mode reads `TUNNEL` and `ip xfrm policy` lists the policies. On the build machine, kernel
mode negotiated IKE successfully but charon logged `unable to add SAD entry ... (FAILED)` because that kernel had no
ESP support — the reason for the `LIBIPSEC=1` switch.

Representative FTD output:

```text
> show crypto ikev2 sa
IKEv2 SAs:
Session-id:3, Status:UP-ACTIVE, IKE count:1, CHILD count:1
Tunnel-id                 Local                 Remote     fvrf/ivrf            Status         Role
 88235421       203.0.113.1/500       203.0.113.2/500      Global/Global         READY    RESPONDER
      Encr: AES-GCM, keysize: 256, Hash: N/A, DH Grp:20, Auth sign: RSA, Auth verify: RSA
      Life/Active Time: 86400/312 sec
Child sa: local selector  10.0.10.0/0 - 10.0.10.255/65535
          remote selector 10.20.0.0/0 - 10.20.0.255/65535
          ESP spi in/out: 0x3c1a77e2/0x9b0e14d5

> show vpn-sessiondb anyconnect
Username     : alice                  Index        : 7
Assigned IP  : 10.0.50.10             Public IP    : 203.0.113.50
Protocol     : AnyConnect-Parent SSL-Tunnel DTLS-Tunnel
Group Policy : GP-SPLIT               Tunnel Group : CORP
```

## 11. Troubleshooting Scenarios

Real log lines from `vpn-netns.sh break N`:

| # | Fault | Initiator (BR) log | Responder (HQ) log | FTD equivalent and fix |
|---|---|---|---|---|
| 1 | ESP proposal `aes128gcm16-modp2048` on BR | `received NO_PROPOSAL_CHOSEN notify, no CHILD_SA built` (IKE SA still up) | `no acceptable proposal found` | `debug crypto ikev2` shows *Failed to find a matching policy* for the child SA. Align IPsec proposal **and** PFS group |
| 2 | BR expects identity `CN=hq-fw...` | `received AUTHENTICATION_FAILED notify error` | `looking for peer configs matching ...[CN=hq-fw.corp.example.com]` → `no matching peer config found` | Wrong remote identity / tunnel group or certificate map. Check the peer ID type (DN vs FQDN vs IP) on both ends |
| 3 | BR protects 10.0.11.0/24 instead of 10.0.10.0/24 | `received TS_UNACCEPTABLE notify, no CHILD_SA built` | `traffic selectors 10.0.11.0/24 === 10.20.0.0/24 unacceptable` | Protected networks / crypto ACLs not mirrored — fix the networks on both endpoints |
| 4 | (FTD) Missing NAT exemption | IKE never starts from HQ side; branch traffic one-way | `packet-tracer` shows dynamic PAT before VPN phase | Add the identity NAT rule above PAT |
| 5 | (FTD) UDP 500/4500 blocked upstream | IKE_SA_INIT retransmits, no response | Capture on outside empty | Allow UDP 500, 4500 (and ESP if no NAT-T) on the path |

Phase logic to remember: an IKE SA that is **up** while the child SA fails points to IPsec proposal, PFS or traffic
selectors; an IKE SA that never authenticates points to identities, certificates (validity, chain, revocation) or
pre-shared keys; no response at all points to reachability, UDP 500/4500 filtering or the wrong peer address.

## 12. Final Solution

The `configs/` files are the final state; `vpn-netns.sh break fix` restores the namespace lab. Cisco path: Part B
and Part C settings with NAT exemptions and ACP rules for decrypted traffic.

## 13. Lessons Learned

- IKEv2 negotiates in two layers: IKE SA (proposal, then authentication) and CHILD SA (ESP proposal, PFS, traffic
  selectors). Logs tell you which layer failed.
- Policy-based tunnels need mirrored protected networks and a NAT exemption; inspect decrypted traffic with ACP
  rules instead of the blanket `sysopt permit-vpn` bypass.
- Certificates remove shared secrets but add PKI dependencies: time, chain, identity type and revocation checks.
- Split tunnelling limits the corporate attack surface reachable by the client but sends other traffic outside
  corporate inspection — pair it with DNS-layer security (module 05).

## 14. Cleanup and Reset

```bash
sudo bash scripts/vpn-netns.sh down       # stops the three charon instances, deletes namespaces and /tmp/vpnlab
```

On BR-R1: `no crypto map CM-INTERNET` on G1, then remove the crypto map, profile, proposal and trustpoint. In FMC
delete the S2S topology, the RA policy, NAT exemptions and ACP rules, and deploy.
