# Lab 01-02 — Hashing, PKI, TLS 1.3 and an IKEv2 Static VTI

| Item | Value |
|---|---|
| Lab ID | `scor-lab-01-02-crypto-pki-ikev2-vti` |
| Track / Module | Security — CCNP Security SCOR — [01 Security Concepts](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Intermediate |
| Estimated time | 180 minutes |
| Platforms | GNS3, CML, EVE-NG (Cisco path); VirtualBox / VMware with Ubuntu (strongSwan path) |
| Requirements | Catalyst 8000V/CSR1000v (or IOL-XE in CML-Free) **or** three Ubuntu 24.04 VMs with strongSwan; OpenSSL 3 |
| Exam mapping | Cisco 350-701 SCOR v2.0 — 1.5, 1.6 |
| Validation status | Static review of the router and strongSwan configs. `scripts/pki-lab.sh` (OpenSSL 3.0.13) was executed while writing the lab — section 10 quotes its real output. IOS XE output is representative |

## 1. Objective

- Tell hashing, HMAC, symmetric encryption, asymmetric signatures and key exchange apart by **what each proves**.
- Build a two-tier PKI (offline root, issuing CA), issue certificates with the right Key Usage / EKU / SAN, verify a
  chain, and see a TLS 1.3 handshake negotiate AES-GCM with an ephemeral X25519 key.
- Configure a **route-based** IKEv2 site-to-site VPN on IOS XE with a static VTI (objective 1.6), AES-GCM-256,
  ECDH group 20/19 and PFS — first with a PSK, then with RSA certificates (objective 1.5).
- Read `show crypto ikev2 sa detailed` and `show crypto ipsec sa` and explain NAT-T (UDP 4500).

## 2. Scenario

*corp.example.com* opens a branch (BR1) and wants an encrypted, routable link to HQ over the Internet. Security
policy says: Suite-B-class algorithms, PFS, and certificate authentication once the internal PKI exists. You build
the PKI, prove it with a TLS test, bring the tunnel up with a temporary PSK, and then switch to certificates.

## 3. Required Devices

| Device | Cisco path | Free path | Role |
|---|---|---|---|
| HQ-R1 | Catalyst 8000V 17.x / CSR1000v | Ubuntu 24.04 + strongSwan (`configs/strongswan/swanctl-hq.conf`) | HQ head-end |
| BR1-R1 | Catalyst 8000V 17.x / CSR1000v | Ubuntu 24.04 + strongSwan (mirror of the HQ file) | Branch router |
| ISP | Catalyst 8000V / IOSv | Ubuntu with `net.ipv4.ip_forward=1` | Simulated Internet |
| HQ-PC1 | Ubuntu 24.04 (OpenSSL 3) | same | PKI work and test host |
| BR1-PC1 | Alpine Linux | same | Branch test host |

Cisco images: CML reference images or a Cisco download with a service contract — never unofficial copies.

## 4. Topology

```mermaid
flowchart LR
    PC1["HQ-PC1<br/>10.0.10.10"] ---|"10.0.10.0/24"| HQ["HQ-R1<br/>G2 10.0.10.1<br/>G1 203.0.113.2"]
    HQ ---|"G1 203.0.113.0/30"| ISP["ISP<br/>G1 .1 / G2 .1"]
    ISP ---|"G2 198.51.100.0/30"| BR["BR1-R1<br/>G1 198.51.100.2<br/>G2 10.1.10.1"]
    BR ---|"10.1.10.0/24"| PC2["BR1-PC1<br/>10.1.10.10"]
    HQ -. "Tunnel0 10.255.0.1/30 ⇄ 10.255.0.2/30<br/>IKEv2 UDP 500/4500, ESP 50" .- BR
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| HQ-R1 | GigabitEthernet1 | 203.0.113.2/30 | Internet |
| HQ-R1 | GigabitEthernet2 | 10.0.10.1/24 | HQ LAN |
| HQ-R1 | Tunnel0 | 10.255.0.1/30 | sVTI to BR1 |
| ISP | GigabitEthernet1 / 2 | 203.0.113.1/30, 198.51.100.1/30 | Transit |
| BR1-R1 | GigabitEthernet1 | 198.51.100.2/30 | Internet |
| BR1-R1 | GigabitEthernet2 | 10.1.10.1/24 | Branch LAN |
| BR1-R1 | Tunnel0 | 10.255.0.2/30 | sVTI to HQ |
| HQ-PC1 / BR1-PC1 | eth0 | 10.0.10.10/24, 10.1.10.10/24 | Test hosts |

## 6. VLAN Table

Not applicable — routed interfaces only.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [scripts/pki-lab.sh](scripts/pki-lab.sh) | Root + issuing CA, router and TLS certificates, hashing/HMAC/signature demo, TLS 1.3 test |
| [configs/final/HQ-R1.cfg](configs/final/HQ-R1.cfg), [BR1-R1.cfg](configs/final/BR1-R1.cfg), [ISP.cfg](configs/final/ISP.cfg) | IOS XE final configs (PSK stage) |
| [configs/strongswan/swanctl-hq.conf](configs/strongswan/swanctl-hq.conf) | strongSwan route-based equivalent (XFRM interface) |

## 8. Implementation Steps

**Task 1 — Crypto building blocks and PKI (HQ-PC1).**

```bash
bash scripts/pki-lab.sh ./pki-work
```

Read the script while it runs. For each section write one sentence: what is proven and to whom.

| Primitive | Key | Proves | Example in the script |
|---|---|---|---|
| Hash (SHA-256) | none | the data did not change (only if the hash itself is protected) | `openssl dgst -sha256` |
| HMAC | shared secret | integrity **and** origin among key holders | `-hmac` |
| Signature | private key / public key in a certificate | integrity, origin, non-repudiation | `-sign` / `-verify` |
| Symmetric cipher (AES-GCM) | shared session key | confidentiality + integrity (AEAD) | TLS ciphersuite, ESP |
| Key exchange (ECDHE, X25519) | ephemeral key pairs | a shared secret nobody on the wire learns; PFS | `Server Temp Key` |

**Task 2 — Base routing.** Paste `configs/final/ISP.cfg`, then only the interface and `ip route 0.0.0.0` lines of
HQ-R1 and BR1-R1. Prove `ping 198.51.100.2 source 203.0.113.2` works before any crypto.

**Task 3 — IKEv2 with PSK (static VTI).** Paste the crypto sections in this order on both routers: proposal →
policy → keyring → profile → transform set → IPsec profile → `interface Tunnel0` → `ip route <remote LAN> Tunnel0`.
Explain each object:

| Object | Purpose |
|---|---|
| `crypto ikev2 proposal` | IKE SA algorithms: AES-GCM-256 (no separate integrity with AEAD), PRF SHA-384, DH 20 then 19 |
| `crypto ikev2 policy` | Which proposals are offered (can match local address / VRF) |
| `crypto ikev2 keyring` | PSK per peer (address or identity) |
| `crypto ikev2 profile` | Peer identity match, local identity, auth methods, DPD, lifetime |
| `crypto ipsec transform-set` / `ipsec profile` | Child SA (ESP) algorithms, PFS group, lifetime, links to the IKEv2 profile |
| `tunnel mode ipsec ipv4` + `tunnel protection` | Makes Tunnel0 a static VTI: one IPsec SA pair, proxy IDs 0.0.0.0/0, routing decides what is encrypted |

**Task 4 — Prove it.** From HQ-PC1 `ping 10.1.10.10`; on HQ-R1 run the section 9 commands. Then let the IKE and
child SAs rekey (`clear crypto session` forces a new negotiation) and watch `show crypto ikev2 sa detailed`.

**Task 5 — Move to certificate authentication.** Enrol each router with the issuing CA using terminal enrolment
(`crypto pki trustpoint CORP-ISSUING` / `enrollment terminal` / `revocation-check none` in the lab, `crl` in
production), import the issuing and root CA certificates (`crypto pki authenticate`), paste the router certificate
(`crypto pki import CORP-ISSUING certificate`) and change the profile:

```text
crypto pki trustpoint CORP-ISSUING
 enrollment terminal
 subject-name CN=hq-r1.corp.example.com,OU=VPN,O=Corp Example
 subject-alt-name hq-r1.corp.example.com
 revocation-check none
 rsakeypair HQ-R1-IKE 2048
!
crypto pki certificate map CM-VPN 10
 subject-name co ou = vpn
!
crypto ikev2 profile IKEV2-BR1-R1
 no match identity remote address 198.51.100.2 255.255.255.255
 match certificate CM-VPN
 identity local dn
 authentication remote rsa-sig
 authentication local rsa-sig
 pki trustpoint CORP-ISSUING
```

(The CSR is produced on the router with `crypto pki enroll CORP-ISSUING`; sign it with the issuing CA as
`pki-lab.sh` does for its own CSRs.) Remove the PSK from the keyring when certificates work.

**Task 6 — Free path.** Build the same tunnel with `swanctl-hq.conf` (and its mirror on BR1), then
`swanctl --load-all` and `swanctl --list-sas`.

## 9. Verification

| # | Success criterion | Command |
|---|---|---|
| 1 | `openssl verify` returns OK for the router and portal certificates | `pki-lab.sh` section 4 |
| 2 | TLS test negotiates TLSv1.3 with AES-GCM and verification OK; a TLS 1.2-only client is refused | `pki-lab.sh` section 6 |
| 3 | IKE SA `READY`, encryption AES-GCM 256, DH group 20 | `show crypto ikev2 sa detailed` |
| 4 | Encaps and decaps counters both increase when you ping across | `show crypto ipsec sa \| include pkts` |
| 5 | Tunnel0 is up/up and the remote LAN is routed via Tunnel0 | `show ip interface brief`, `show ip route 10.1.10.0` |
| 6 | After Task 5, `Local/Remote auth method` shows `RSA` | `show crypto ikev2 sa detailed` |

## 10. Expected Output

Real output of `pki-lab.sh` (OpenSSL 3.0.13; hashes will match yours because the messages are fixed, the HMAC too):

```text
== 4. Chain verification ==
hq-r1.corp.example.com.crt: OK
portal.crt: OK
subject=O = Corp Example, OU = VPN, CN = hq-r1.corp.example.com
issuer=O = Corp Example, CN = Corp Example Issuing CA
X509v3 Key Usage: critical
    Digital Signature, Key Encipherment
X509v3 Extended Key Usage:
    TLS Web Server Authentication, TLS Web Client Authentication
X509v3 Subject Alternative Name:
    DNS:hq-r1.corp.example.com
== 5. Hashing: integrity, not confidentiality ==
SHA2-256(msg.txt)= 8b3ffb1046027eabfcb0f27f0b0dadbcbd035b5b128061de84689eb24e0015e3
SHA2-256(msg2.txt)= eaba617db0159b8609704b27cb315b12d0f0b161ca267fa375d59ce5d7f5ab91
HMAC (needs a shared key):
HMAC-SHA2-256(msg.txt)= 3b59b637c22aacbd226d14fdcba57b810346c06c024ae4f77640ebd0d019bf5f
Signature (needs the private key, verified with the certificate's public key):
Verified OK
== 6. TLS 1.3 handshake against a local test server ==
Protocol version: TLSv1.3
Ciphersuite: TLS_AES_256_GCM_SHA384
Peer certificate: O = Corp Example, CN = portal.corp.example.com
Verification: OK
Server Temp Key: X25519, 253 bits
...:error:0A00042E:SSL routines:ssl3_read_bytes:tlsv1 alert protocol version:...:SSL alert number 70
```

One character changed in the message gives a completely different SHA-256 (avalanche effect). The last line is the
TLS 1.2-only client being refused by a TLS 1.3-only server (alert 70, *protocol_version*).

Representative IOS XE output:

```text
HQ-R1# show crypto ikev2 sa detailed
 IPv4 Crypto IKEv2  SA
Tunnel-id Local                 Remote                fvrf/ivrf            Status
1         203.0.113.2/500       198.51.100.2/500      none/none            READY
      Encr: AES-GCM, keysize: 256, PRF: SHA384, Hash: None, DH Grp:20, Auth sign: PSK, Auth verify: PSK
      Life/Active Time: 28800/412 sec
      CE id: 1001, Session-id: 1
      Local spi: 6A1F0C2D9B3E4A51       Remote spi: 1C9D2E7F40A3B865
      Status Description: Negotiation done
      Local id: 203.0.113.2
      Remote id: 198.51.100.2
      Local req msg id:  2              Remote req msg id:  0
      DPD configured for 10 seconds, retry 3
      NAT-T is not detected

HQ-R1# show crypto ipsec sa | include interface|peer|pkts|transform|PFS
interface: Tunnel0
   current_peer 198.51.100.2 port 500
    #pkts encaps: 25, #pkts encrypt: 25, #pkts digest: 25
    #pkts decaps: 25, #pkts decrypt: 25, #pkts verify: 25
        transform: esp-gcm 256 ,
        PFS (Y/N): Y, DH group: group20
```

If the ISP performed NAT on the branch side you would see `NAT-T is detected outside`, `port 4500` and ESP
encapsulated in UDP 4500 (RFC 3948).

## 11. Troubleshooting Scenarios

| # | Break it | Symptom | Diagnose | Root cause and fix |
|---|---|---|---|---|
| 1 | On BR1-R1 change the proposal to `group 14` only | No IKE SA; `debug crypto ikev2` shows `NO_PROPOSAL_CHOSEN` | `show crypto ikev2 sa` empty; debug | No common DH group — align proposals (`group 20 19` on both) |
| 2 | Change the PSK on one side | IKE_AUTH fails: `Failed to verify the proposed policy` / authentication failed | `debug crypto ikev2` | PSK mismatch — re-enter the PSK on both keyrings |
| 3 | Remove `set pfs group20` on one side only | IKE SA READY but no IPsec SA (`TS_UNACCEPTABLE` or `NO_PROPOSAL_CHOSEN` for the child) | `show crypto ipsec sa` shows no SPIs | PFS must match for CREATE_CHILD_SA — set on both or neither |
| 4 | Delete `ip route 10.1.10.0 255.255.255.0 Tunnel0` | Tunnel up, encaps counter stays 0 | `show ip route 10.1.10.0` → default route | Route-based VPN: no route via the VTI means no encryption |
| 5 (Task 5) | Issue BR1's certificate without the `clientAuth`/`serverAuth` EKU or let it expire | `AUTH_FAILED`, `certificate validation failed` | `show crypto pki certificates verbose`, clock | Check validity dates (`show clock`, NTP!), EKU, chain and revocation settings |

## 12. Final Solution

Final IOS XE configs are in [`configs/final/`](configs/final/); the certificate stage is the Task 5 change set.
The PKI artefacts are generated by [`pki-lab.sh`](scripts/pki-lab.sh); the strongSwan path is in
[`configs/strongswan/`](configs/strongswan/swanctl-hq.conf).

## 13. Lessons Learned

- AEAD (AES-GCM) gives confidentiality and integrity in one pass, which is why the IKEv2 proposal has a PRF but no
  `integrity` line.
- A static VTI is a routed interface: routing, not crypto ACLs, decides what is encrypted, and QoS/ACLs apply to it.
- PSKs do not scale and cannot be revoked per device; certificates need a working clock, a reachable CRL/OCSP in
  production, and correct identities.
- Today's ECDH is breakable by a future quantum computer: traffic recorded now could be decrypted later. Plan
  hybrid post-quantum key exchange (ML-KEM in TLS 1.3 and in IKEv2 additional key exchanges, RFC 9370).

## 14. Cleanup and Reset

```bash
rm -rf ./pki-work            # lab private keys are stored unencrypted - delete them
```

On the routers: `write erase` and reload, or reset the GNS3/CML nodes; delete the trustpoint with
`no crypto pki trustpoint CORP-ISSUING` if you keep the routers. Free path: `swanctl --terminate --ike br1`,
`ip link del xfrm-br1`, remove `/etc/swanctl/conf.d/*.conf`.
