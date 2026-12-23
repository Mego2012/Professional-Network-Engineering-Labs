# Lab 14-14 — MACsec Fundamentals: Static SAKs and MKA with a Pre-Shared Key on Linux, Seen on the Wire

**Scope:** Exam — ENCOR 350-401 v1.2

| Item | Value |
|---|---|
| Lab ID | `encor-lab-14-14-macsec-fundamentals-linux` |
| Track / Module | CCNP ENCOR — [14 Network Security](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Intermediate |
| Estimated time | 150 minutes |
| Platforms | CML, EVE-NG, GNS3 |
| Requirements | Ubuntu 22.04/24.04 H1, H2, ATTACKER with iproute2, tcpdump, wpasupplicant and the `macsec` kernel module (free); IOSvL2 15.2 SW1 (CML reference image; IOL-L2 on CML-Free; any L2 switch works). 4 nodes — fits CML-Free. No MACsec-capable Cisco hardware needed |
| Exam mapping | ENCOR 350-401 v1.2 — 5.4.d MACsec |
| Validation status | Static review — switch config checked by `tools/lint_configs.py`, the shell script by shellcheck; the `ip macsec` and wpa_supplicant steps were not run |

## 1. Objective

- Explain what 802.1AE MACsec protects (confidentiality, integrity, origin authenticity, replay protection) and where it does it (hop by hop, Layer 2).
- Build a MACsec secure channel with static SAKs and identify SCI, AN, PN, SecTAG and ICV in a capture.
- Measure the MACsec overhead and fix the MTU consequence.
- Prove that a host in the same VLAN without keys can neither read nor inject.
- Replace static keys with MKA using a pre-shared CAK/CKN and compare key management, rekeying and operations.
- Map the Linux building blocks to Cisco switch MACsec: switch-to-host (802.1X + MKA, keys from RADIUS) and switch-to-switch (MKA PSK or SAP).

## 2. Scenario

The security architect wants link encryption on a few sensitive links (a finance floor's access ports and an inter-
building fibre) and asks the team to explain MACsec in practice before buying MACsec-capable switch modules. You use
two Linux VMs: the kernel implements 802.1AE and wpa_supplicant implements MKA, so every concept can be seen on the wire.

| Term | Meaning | Where you see it |
|---|---|---|
| CA / CAK / CKN | Connectivity association, its key and key name | `wpa_supplicant` file (Task 6) |
| SC / SCI | Secure channel (one per direction) and its 64-bit identifier (MAC + port) | `ip macsec show` |
| SA / SAK / AN | Secure association, its key, association number 0–3 | `ip macsec show`, SecTAG |
| PN | Packet number — replay protection and nonce | SecTAG, counters |
| SecTAG / ICV | 8–16-byte header after the source MAC; 16-byte integrity check value | Wireshark |

## 3. Required Devices

| Device | Role | Suggested image | Qty |
|---|---|---|---|
| SW1 | Access switch, VLAN 20, SPAN option | IOSvL2 15.2 (CML reference); any L2 switch | 1 |
| H1, H2 | MACsec peers (two NICs each) | Ubuntu 22.04/24.04 with `iproute2`, `tcpdump`, `wpasupplicant` (free) | 2 |
| ATTACKER | Unauthorised host in the same VLAN | Ubuntu 22.04/24.04 with `tcpdump`, `python3-scapy` (free) | 1 |

## 4. Topology

```mermaid
flowchart LR
    H1["H1<br/>eth0 192.168.20.1 / macsec0 10.20.0.1<br/>eth1 → MKA macsec 10.21.0.1"] -- "Gi0/0" --- SW1["SW1 VLAN 20<br/>(transparent to 0x88E5)"]
    H2["H2<br/>eth0 192.168.20.2 / macsec0 10.20.0.2<br/>eth1 → MKA macsec 10.21.0.2"] -- "Gi0/1" --- SW1
    ATT["ATTACKER<br/>eth0 192.168.20.66"] -- "Gi0/2" --- SW1
    H1 -- "eth1 ↔ eth1 direct (MKA PSK)" --- H2
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Purpose |
|---|---|---|---|
| H1 | eth0 / macsec0 / eth1 MACsec | 192.168.20.1/24, 10.20.0.1/24, 10.21.0.1/24 | Plain, static-SA channel, MKA channel |
| H2 | eth0 / macsec0 / eth1 MACsec | 192.168.20.2/24, 10.20.0.2/24, 10.21.0.2/24 | Same |
| ATTACKER | eth0 | 192.168.20.66/24 (also tries 10.20.0.66/24) | No keys |

## 6. VLAN Table

| VLAN | Name | Ports | Notes |
|---|---|---|---|
| 20 | MACSEC-LAB | Gi0/0–Gi0/2 | H1, H2, ATTACKER |
| 666 | BLACKHOLE | Gi0/3 | SPAN destination if used |

## 7. Configuration Files

| Item | File |
|---|---|
| SW1 | [configs/final/SW1.cfg](configs/final/SW1.cfg) |
| Static-SA script (H1 and H2) | [configs/final/H1/macsec-static.sh](configs/final/H1/macsec-static.sh) |
| MKA PSK file (H1 and H2) | [configs/final/H1/wpa_supplicant-mka.conf](configs/final/H1/wpa_supplicant-mka.conf) |

## 8. Implementation Steps

**Task 1 — Plaintext baseline.** Apply SW1.cfg. Address eth0 on all three hosts (192.168.20.x). Start a capture on
the SW1–H2 link (Wireshark in CML/GNS3/EVE-NG) and from H1 run `ping -c3 192.168.20.2` and
`echo "salary=99999" | nc -u -w1 192.168.20.2 9999` (with `nc -ul 9999` on H2). On ATTACKER, ARP-spoofing is out of
scope — just note that anyone with access to the wire (tap, SPAN, compromised switch) sees `salary=99999` in clear.

**Task 2 — Load the kernel module and generate SAKs.**

```bash
sudo modprobe macsec && lsmod | grep macsec
openssl rand -hex 16          # run twice: KEY_A (H1 transmit) and KEY_B (H2 transmit)
ip link show eth0             # note each host's MAC address
```

Exchange the keys out of band (that is exactly the weakness MKA removes in Task 6).

**Task 3 — Build the static secure channel.** Copy [macsec-static.sh](configs/final/H1/macsec-static.sh) to both hosts.

```bash
# H1
export TX_KEY=<KEY_A> RX_KEY=<KEY_B>; sudo -E ./macsec-static.sh 10.20.0.1/24 <H2-eth0-MAC>
# H2
export TX_KEY=<KEY_B> RX_KEY=<KEY_A>; sudo -E ./macsec-static.sh 10.20.0.2/24 <H1-eth0-MAC>
```

Read the output of `ip macsec show macsec0`: cipher GCM-AES-128, the TXSC (local SCI = MAC + port 1), the RXSC
(peer SCI), SA 0 with PN and key ID. Test: `ping -c3 10.20.0.2` from H1.

**Task 4 — On the wire.** Repeat the `nc` test through the MACsec channel (`nc -u -w1 10.20.0.2 9999`). In the
capture: EtherType `0x88e5`, the SecTAG (TCI/AN, SL, PN — increasing by one per frame — and the SCI because the
default sends it), encrypted payload, 16-byte ICV. Display filter `macsec`. Confirm that `salary=99999` no longer
appears (Edit → Find Packet → String).

**Task 5 — Overhead, MTU and an attacker.**

1. `ip link show macsec0` → MTU 1468 (1500 − 32: 16 SecTAG with SCI + 16 ICV). `ping -M do -s 1440 10.20.0.2` works; `-s 1441` fails locally with "message too long". Explain why a switch-to-switch MACsec link needs a larger *physical* MTU on Cisco gear instead of a smaller IP MTU.
2. ATTACKER: `sudo ip addr add 10.20.0.66/24 dev eth0; ping -c3 10.20.0.1` → no reply. On H1 `ip -s macsec show macsec0` — RXSC counters show no accepted frames from the attacker, and the attacker's plain frames are not delivered to macsec0.
3. ATTACKER replays a captured MACsec frame: save one frame from the capture as `macsec.pcap`, copy it to ATTACKER, `sudo tcpreplay -i eth0 macsec.pcap` (package `tcpreplay`). On H2 `ip -s macsec show` → `InPktsLate` (or `InPktsNotValid`) increases: replay protection rejects the old PN.
4. Change H2's RX key to a wrong value (`ip macsec set`/re-run the script with a wrong RX_KEY) → ping fails and `InPktsNotValid` increases: integrity check fails. Restore.

**Task 6 — MKA with a pre-shared key on the direct link.**

```bash
openssl rand -hex 16    # CAK (same on both peers)
openssl rand -hex 32    # CKN (same on both peers)
sudo install -m 600 wpa_supplicant-mka.conf /etc/wpa_supplicant/mka-eth1.conf   # then edit in the two values
sudo wpa_supplicant -i eth1 -D macsec_linux -c /etc/wpa_supplicant/mka-eth1.conf -dd
```

On each host, a new `macsec` interface appears on eth1 (`ip -d link show type macsec`); address it (10.21.0.x/24)
and ping across. Capture on the H1–H2 direct link: EAPoL-MKA frames (EtherType 0x888E, destination
01:80:c2:00:00:03) carrying the CKN, member identifiers and the *distributed SAK* (wrapped with the KEK derived from
the CAK), then 0x88E5 data frames. `mka_priority` decides the key server (lowest value wins). Change the CAK on one
side → MKA never reaches "live peer", no SAK, no traffic: fail-closed by design.

**Task 7 — Compare and map to Cisco.** Complete the table:

| Question | Static SAK | MKA PSK | MKA with 802.1X (Cisco switch-to-host) |
|---|---|---|---|
| Who creates the SAK? | Admin | Key server (elected) | Switch as key server, CAK derived from EAP (MSK) |
| Rekey without outage? | No | Yes (new SAK, AN changes) | Yes |
| Key distributed by RADIUS? | No | No | Yes (EAP session keys) |
| Typical Cisco use | — | Switch-to-switch uplinks | Access ports with `macsec` + `mka policy` |

## 9. Verification

| Command | Where | What it proves |
|---|---|---|
| `ip macsec show macsec0` | H1/H2 | TXSC/RXSC, SCI, SA, PN, cipher |
| `ip -s macsec show macsec0` | H1/H2 | OK/Invalid/NotValid/Late counters |
| `ip link show macsec0` | H1/H2 | MTU 1468 |
| Wireshark filter `macsec` / `eapol` | Link | SecTAG, ICV, MKA frames |
| `wpa_cli -i eth1 status` (or the `-dd` log) | H1/H2 | MKA participant state, key server |
| `show mac address-table vlan 20` | SW1 | Switch only sees MACs — it neither terminates nor inspects MACsec |

## 10. Expected Output

Representative output:

```text
$ ip macsec show macsec0
9: macsec0: protect on validate strict sc off sa off encrypt on send_sci on end_station off scb off replay on window 0
    cipher suite: GCM-AES-128, using ICV length 16
    TXSC: 5254000a14010001 on SA 0
        0: PN 37, state on, key 01000000000000000000000000000000
    RXSC: 5254000a14020001, state on
        0: PN 35, state on, key 02000000000000000000000000000000
```

```text
Frame 41: 134 bytes on wire
Ethernet II, Src: 52:54:00:0a:14:01, Dst: 52:54:00:0a:14:02
    Type: 802.1AE (MACsec) (0x88e5)
802.1AE Security tag
    TCI: 0x2c, VER: 0x0, SC, E, C
    Short length: 0
    Packet number: 37
    System Identifier: 52:54:00:0a:14:01
    Port Identifier: 1
    ICV: 9f3c…
Data (102 bytes)
```

## 11. Troubleshooting Scenarios

**Fault A — Channel up, no traffic one way**

- *Break it:* on H2 give the RX SA the key of H2's own TX SA.
- *Symptoms:* H1 → H2 fails, `InPktsNotValid` rises on H2; H2 → H1 still decrypts on H1 but replies never arrive.
- *Fix:* the receive SA must use the *peer's* transmit key; check key IDs.

**Fault B — RX channel never matches**

- *Break it:* configure the RXSC with H2's eth0 MAC but port 2.
- *Symptoms:* `InPktsNoSCI`/`InPktsUnknownSCI` rises; nothing decrypts.
- *Fix:* the SCI is MAC **and** port; both must match the peer's TXSC.

**Fault C — Large transfers hang, ping works**

- *Break it:* set `ip link set macsec0 mtu 1500`.
- *Symptoms:* small packets fine, large ones dropped by the underlying 1500-byte link.
- *Fix:* leave MACsec headroom: lower the MACsec interface MTU or raise the physical MTU.

**Fault D — MKA never becomes live**

- *Break it:* different `mka_ckn` on the two peers (or CAK of the wrong length).
- *Symptoms:* `-dd` log shows MKPDUs received but ignored; no macsec interface traffic.
- *Fix:* CKN and CAK must be identical; on Cisco the equivalent is the `key chain ... macsec` key ID (CKN) and `key-string` (CAK).

## 12. Final Solution

H1 and H2 run a static-SAK MACsec channel over VLAN 20 (GCM-AES-128, replay protection on, MTU 1468) and an
MKA-PSK MACsec channel on their direct link. The switch stays unchanged — MACsec is hop-by-hop between the two
MACsec entities. Files: [SW1](configs/final/SW1.cfg) · [macsec-static.sh](configs/final/H1/macsec-static.sh) ·
[wpa_supplicant-mka.conf](configs/final/H1/wpa_supplicant-mka.conf).

## 13. Lessons Learned

- MACsec protects each Layer 2 hop: frames are decrypted at every MACsec device, so a switch can still apply QoS, ACLs and TrustSec in between.
- Static keys prove the mechanism but do not scale and never rekey; MKA is the control plane that makes MACsec operable.
- The 32-byte overhead must be planned (MTU) on every MACsec link.
- MACsec is fail-closed unless the policy says otherwise (`macsec_policy`, Cisco `should-secure` vs `must-secure`).

> **ملاحظة:** يشفّر MACsec الإطارات بين جهازين متجاورين فقط (Hop-by-Hop)، ويحتاج بروتوكول MKA لتوزيع المفاتيح وتجديدها تلقائياً.

## 14. Cleanup and Reset

1. H1/H2: stop wpa_supplicant, `sudo ip link del macsec0` and the MKA macsec interface, `unset TX_KEY RX_KEY`, delete `/etc/wpa_supplicant/mka-eth1.conf` and any saved captures containing key material in the `-dd` log.
2. ATTACKER: remove the 10.20.0.66 address and `macsec.pcap`.
3. SW1: `write erase` + `reload` without saving. GNS3: delete or rebuild with `python3 tools/gns3_lab.py build ccnp-enterprise/encor/14-network-security/labs/encor-lab-14-14-macsec-fundamentals-linux --replace`. CML: Stop → Wipe → Delete.
