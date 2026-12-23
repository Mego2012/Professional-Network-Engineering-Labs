# Lab 13-03 — WPA3-Enterprise with FreeRADIUS, 802.11r Fast Roaming and 802.11v Steering on Virtual Radios

**Scope:** Supplementary — wireless (roaming, EAP) was removed from ENCOR 350-401 v1.2 (it was v1.1 3.3 and 5.4). The lab practises CCNA 200-301 wireless security and Linux client troubleshooting at an enterprise level.

| Item | Value |
|---|---|
| Lab ID | `encor-lab-13-03-wpa3-enterprise-ft-roaming-hwsim` |
| Track / Module | CCNP ENCOR — [13 Enterprise Wireless](../../README.md) (Supplementary) |
| Level | 3 Advanced |
| Difficulty | Advanced |
| Estimated time | 180 minutes |
| Platforms | Any Linux host/VM (bare metal, VMware Workstation, VirtualBox, GNS3/CML/EVE-NG Linux node) + IOSvL2 in GNS3, CML or EVE-NG |
| Requirements | Linux kernel with `mac80211_hwsim`, hostapd/wpa_supplicant 2.10+, FreeRADIUS 3.2, OpenSSL, tc/netem, tcpdump, tshark — all free (Ubuntu 24.04 archive). IOSvL2 15.2 (CML reference image). No Wi-Fi hardware or WLC needed. 2 nodes — fits CML-Free |
| Exam mapping | CCNA 200-301 v1.1 — 1.11.d, 5.9; CCNA 200-301 v2.0 — 1.5.c, 1.6 (wireless roaming/EAP were ENCOR v1.1 3.3/5.4) |
| Validation status | Static review — switch config checked by `tools/lint_configs.py`, scripts by shellcheck; the lab was **not** executed |

> **Before you start.** Complete [Lab 13-02](../encor-lab-13-02-rf-design-and-wpa3-personal-hwsim/README.md) first: it
> explains `mac80211_hwsim`, the `sta` namespace and the capture point `hwsim0`. Virtual radios run the real
> hostapd/wpa_supplicant protocol code but have no RF: roaming is triggered with commands, not by walking away.

## 1. Objective

- Build an 802.1X authentication chain: lab CA and RADIUS server certificate, FreeRADIUS (PEAP-MSCHAPv2), hostapd as authenticator, and a supplicant that validates the server.
- Configure WPA3-Enterprise (AKM 802.1X-SHA256, PMF required) with 802.11r (FT-802.1X) on two APs in one mobility domain.
- Measure and compare three roams — full 802.1X, PMKSA caching and 802.11r FT — under emulated RADIUS latency, and prove each from a frame capture.
- Steer a client with an 802.11v BSS Transition Management request and explain why PMF hides those frames in the capture.
- Troubleshoot a multi-fault ticket: shared secret, server certificate trust, PMF, mobility domain and credentials.

## 2. Scenario

A hospital wing is moving its clinical tablets from WPA2-PSK to **WPA3-Enterprise**. The tablets run voice and
telemetry apps that tolerate at most ~50 ms of interruption when a nurse walks from one AP to the next; the RADIUS
servers are in a data centre about 25 ms away (one way). Before the purchase, the architect wants evidence: how long a
roam takes with full 802.1X, with PMKSA caching and with 802.11r, and whether the security team's requirement (the
client must verify the RADIUS server certificate) is compatible with fast roaming. You build the prototype on one Linux
host with two virtual APs, a virtual tablet and FreeRADIUS.

## 3. Required Devices

| Device | Role | Image / software | Qty |
|---|---|---|---|
| WLAN-HOST | AP1 (radio 0, channel 1, `wlan0`), AP2 (radio 1, channel 6, `wlan1`) in one hostapd process; FreeRADIUS on 127.0.0.1; client (radio 2, `wlan2`) in namespace `sta`; management 10.0.99.20 | Ubuntu 24.04 LTS with `linux-modules-extra`, hostapd, wpasupplicant, freeradius, openssl, iw, tcpdump, tshark, isc-dhcp-client | 1 |
| SW1 | Trunk, VLAN 10 gateway and DHCP | IOSvL2 15.2 (or any Catalyst) | 1 |

## 4. Topology

```mermaid
flowchart LR
    subgraph HOST["WLAN-HOST (Ubuntu 24.04)"]
        direction TB
        RAD["FreeRADIUS 3.2<br/>127.0.0.1:1812/1813<br/>PEAP-MSCHAPv2, lab CA cert"]
        AP1["AP1 wlan0 (radio 0)<br/>BSSID 02:00:00:00:00:00<br/>ch 1, NAS-ID ap1.lab.example.com"]
        AP2["AP2 wlan1 (radio 1)<br/>BSSID 02:00:00:00:01:00<br/>ch 6, NAS-ID ap2.lab.example.com"]
        STA["Client wlan2 (radio 2)<br/>namespace sta<br/>alice / PEAP"]
        BR["br10 = eth0.10 + wlan0 + wlan1<br/>eth0.99 10.0.99.20/24"]
        AP1 -- "RADIUS (netem delay on lo)" --- RAD
        AP2 -- "RADIUS" --- RAD
        STA -. "SSID CORP-SECURE<br/>MDID 4c41" .- AP1
        STA -. "roam (FT / PMKSA / full)" .- AP2
        AP1 --- BR
        AP2 --- BR
    end
    BR -- "eth0 — Gi0/0<br/>802.1Q trunk 10,99<br/>native 999" --- SW1["SW1<br/>Vlan10 10.0.10.1/24 + DHCP<br/>Vlan99 10.0.99.1/24"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| SW1 | Vlan10 | 10.0.10.1/24 | Gateway and DHCP (10.0.10.21–254) for CORP-SECURE |
| SW1 | Vlan99 | 10.0.99.1/24 | Management gateway |
| WLAN-HOST | eth0.99 | 10.0.99.20/24 | Host management |
| WLAN-HOST | lo | 127.0.0.1 | RADIUS server and NAS address (`own_ip_addr`) |
| WLAN-HOST | br10 | none (Layer 2 only) | Both APs bridge CORP-SECURE into VLAN 10 — one subnet, so roaming is Layer 2 |
| Client (ns `sta`) | wlan2 | DHCP 10.0.10.x | Keeps its address across roams |

## 6. VLAN Table

| VLAN | Name | Subnet | Gateway | Carried on |
|---|---|---|---|---|
| 10 | WLAN-CORP | 10.0.10.0/24 | 10.0.10.1 | SW1 Gi0/0 trunk ↔ eth0.10 → br10 → AP1 and AP2 |
| 99 | MGMT | 10.0.99.0/24 | 10.0.99.1 | SW1 Gi0/0 trunk ↔ eth0.99 |
| 999 | NATIVE-UNUSED | — | — | Trunk native VLAN |

## 7. Configuration Files

| File | Purpose |
|---|---|
| [configs/final/SW1.cfg](configs/final/SW1.cfg) | Switch final configuration |
| [configs/final/hostapd-ap1.conf](configs/final/hostapd-ap1.conf) / [hostapd-ap2.conf](configs/final/hostapd-ap2.conf) | WPA3-Enterprise + FT-802.1X + 802.11v, RADIUS client settings |
| [configs/final/wpa_supplicant-sta.conf](configs/final/wpa_supplicant-sta.conf) | Client: PEAP-MSCHAPv2, server validation, FT preferred |
| [configs/final/freeradius/clients.conf.snippet](configs/final/freeradius/clients.conf.snippet) | RADIUS client (the NAS) |
| [configs/final/freeradius/authorize.snippet](configs/final/freeradius/authorize.snippet) | Lab users |
| [configs/final/freeradius/eap.snippet](configs/final/freeradius/eap.snippet) | EAP module: PEAP default, lab certificate |
| [scripts/make-lab-ca.sh](scripts/make-lab-ca.sh) | Creates the lab CA and the RADIUS server certificate |
| [scripts/setup-hwsim-roaming.sh](scripts/setup-hwsim-roaming.sh) | Three radios, br10, VLAN 99, namespace `sta` (`teardown` to undo) |

Topology: [lab.yaml](lab.yaml). Replace every `CHANGE_ME_LAB_ONLY…` placeholder with your own values; never commit the
generated keys.

## 8. Implementation Steps

**Task 1 — Packages and switch**

```bash
sudo apt update
sudo apt install -y linux-modules-extra-$(uname -r) hostapd wpasupplicant freeradius openssl iw tcpdump tshark isc-dhcp-client
sudo systemctl disable --now hostapd wpa_supplicant freeradius 2>/dev/null || true
```

Apply [SW1.cfg](configs/final/SW1.cfg) and check `show interfaces trunk` (VLANs 10 and 99 on Gi0/0).

**Task 2 — Lab PKI**

```bash
./scripts/make-lab-ca.sh ~/lab-pki
sudo install -d -o freerad -g freerad -m 750 /etc/freeradius/3.0/certs/lab
sudo install -o freerad -g freerad -m 640 ~/lab-pki/{ca.pem,server.pem,server.key} /etc/freeradius/3.0/certs/lab/
sudo install -m 644 ~/lab-pki/ca.pem /etc/wpa_supplicant/lab-ca.pem
openssl x509 -in ~/lab-pki/server.pem -noout -subject -ext subjectAltName,extendedKeyUsage
```

Record the subject, SAN (`DNS:radius.lab.example.com`) and EKU (`TLS Web Server Authentication`). The client will accept
the server only if the certificate chains to `lab-ca.pem` **and** matches `domain_match`.

**Task 3 — FreeRADIUS**

Back up the shipped configuration first: `sudo cp -a /etc/freeradius/3.0 /root/freeradius-3.0.backup`.
Apply the three snippets ([clients](configs/final/freeradius/clients.conf.snippet),
[authorize](configs/final/freeradius/authorize.snippet), [eap](configs/final/freeradius/eap.snippet)) with your own
secret and passwords. Then check the configuration and start the server in debug mode in a **second terminal**:

```bash
sudo freeradius -XC | tail -2          # "Configuration appears to be OK"
sudo freeradius -X                     # leave running; read every request here
```

From a third terminal test the users file and the shared secret with PAP (not yet EAP):

```bash
radtest alice '<alice-password>' 127.0.0.1 0 '<shared-secret>'     # expect Access-Accept
```

**Task 4 — Radios and APs**

```bash
sudo UPLINK=eth0 ./scripts/setup-hwsim-roaming.sh     # use your uplink NIC name, often ens4 in a VM
FTKEY=$(openssl rand -hex 32)
for f in ap1 ap2; do
  sudo install -m 600 configs/final/hostapd-$f.conf /etc/hostapd/lab13-03-$f.conf
  sudo sed -i "s/CHANGE_ME_LAB_ONLY_FT_KEY/$FTKEY/; s/CHANGE_ME_LAB_ONLY/<shared-secret>/" /etc/hostapd/lab13-03-$f.conf
done
sudo hostapd -B -P /run/hostapd-lab13-03.pid -t -f /var/log/hostapd-lab13-03.log \
     /etc/hostapd/lab13-03-ap1.conf /etc/hostapd/lab13-03-ap2.conf
sudo hostapd_cli -p /run/hostapd -i wlan0 status | grep -E '^(state|channel|bssid\[0\]|ssid\[0\])'
sudo hostapd_cli -p /run/hostapd -i wlan1 status | grep -E '^(state|channel|bssid\[0\]|ssid\[0\])'
```

Confirm that the BSSIDs match the `r0kh`/`r1kh` lines (edit both files if your hwsim addresses differ). Both APs run in
one hostapd process, so FT key messages between them are delivered inside the process. On separate physical APs the same
messages travel over the wired network (RRB, Ethertype 0x890d) and the keys must be protected and identical.

**Task 5 — First connection with server validation**

Install [wpa_supplicant-sta.conf](configs/final/wpa_supplicant-sta.conf) as `/etc/wpa_supplicant/lab13-03-sta.conf`
with alice's password, then:

```bash
sudo ip netns exec sta wpa_supplicant -B -i wlan2 -c /etc/wpa_supplicant/lab13-03-sta.conf -t -f /var/log/wpa-sta13.log
sudo ip netns exec sta wpa_cli -p /run/wpa_supplicant-sta -i wlan2 status
sudo ip netns exec sta dhclient -v wlan2 && sudo ip netns exec sta ping -c 3 10.0.10.1
```

Expected: `wpa_state=COMPLETED`, `key_mgmt=FT-EAP`, `EAP state=SUCCESS`,
`selectedMethod=25 (EAP-PEAP)`. In the FreeRADIUS terminal find: the outer identity `anonymous@lab.example.com`, the
inner identity `alice` in the `inner-tunnel` server, MS-CHAPv2 success and `Access-Accept` with MPPE keys. Explain why
the outer identity is anonymous.

**Task 6 — Emulate a distant RADIUS server and capture**

```bash
sudo tc qdisc add dev lo root netem delay 25ms         # +50 ms per RADIUS round trip
sudo tcpdump -i hwsim0 -w /tmp/lab13-03-roam.pcap &
```

**Task 7 — Measure three roams**

Use these helpers (client namespace):

```bash
W="sudo ip netns exec sta wpa_cli -p /run/wpa_supplicant-sta -i wlan2"
$W status | grep -E '^(bssid|key_mgmt|wpa_state)'
```

| Case | Preparation | Roam command | What must happen |
|---|---|---|---|
| 1 Full 802.1X | `$W set_network 0 key_mgmt WPA-EAP-SHA256`, `$W set_network 0 proactive_key_caching 0`, `$W pmksa_flush`, `$W reassociate` (connects to one AP with full EAP) | `$W roam <other BSSID>` | Open authentication, association, complete PEAP exchange, 4-way handshake |
| 2 PMKSA caching | none (the client already has a PMKSA for the first AP) | `$W roam <first BSSID>` | Association with a PMKID, **no EAP**, 4-way handshake |
| 2b OKC (optional) | `$W set_network 0 proactive_key_caching 1`, `$W pmksa_flush`, `$W reassociate` | `$W roam <other BSSID>` | First visit to the other AP without EAP: the APs share the PMK cache (`okc=1`, one hostapd process) |
| 3 802.11r FT | `$W set_network 0 key_mgmt "WPA-EAP-SHA256 FT-EAP"`, `$W set_network 0 proactive_key_caching 1`, `$W pmksa_flush`, `$W reassociate` | `$W roam <other BSSID>` | FT authentication (algorithm 2) and reassociation only — **no EAP, no 4-way handshake** |

Stop the capture (`sudo pkill tcpdump`) and extract each roam:

```bash
tshark -r /tmp/lab13-03-roam.pcap \
  -Y 'wlan.fc.type_subtype == 0x000b || (wlan.fc.type_subtype >= 0x0000 && wlan.fc.type_subtype <= 0x0003) || eapol' \
  -T fields -e frame.time_relative -e wlan.sa -e wlan.da -e wlan.fixed.auth.alg -e _ws.col.Info
grep -E 'SME: Trying to authenticate|CTRL-EVENT-CONNECTED|FT: ' /var/log/wpa-sta13.log
```

Deliverable — fill in from **your** capture (roam time = first Authentication frame to the target BSSID → last frame
before user data can flow: EAPOL message 4, or the Reassociation Response for FT):

| Case | Auth algorithm | EAP frames | EAPOL-Key frames | Roam time (ms) | Meets the 50 ms target? |
|---|---|---|---|---|---|
| 1 Full 802.1X | 0 (Open) | | 4 | | |
| 2 PMKSA caching | 0 (Open) | 0 | 4 | | |
| 2b OKC (optional) | 0 (Open) | 0 | 4 | | |
| 3 802.11r FT | 2 (FT) | 0 | 0 | | |

Expect case 1 to take several hundred ms (one 50 ms RADIUS round trip per EAP exchange, plus TLS); cases 2 and 3 do not
contact RADIUS at all. Explain why PMKSA caching only helps when the client returns to an AP it already authenticated
with (or with OKC), while FT works on the first visit to any AP in the mobility domain. Remove the delay afterwards:
`sudo tc qdisc del dev lo root`.

**Task 8 — AP-steered roaming with 802.11v**

```bash
STA=$($W status | awk -F= '/^address=/{print $2}')
CUR=$($W status | awk -F= '/^bssid=/{print $2}')     # send the request from the AP the client is on
IF=$([ "$CUR" = "02:00:00:00:00:00" ] && echo wlan0 || echo wlan1)
TGT=$([ "$IF" = wlan0 ] && echo "02:00:00:00:01:00,0x0000,81,6,7" || echo "02:00:00:00:00:00,0x0000,81,1,7")
sudo hostapd_cli -p /run/hostapd -i "$IF" bss_tm_req "$STA" pref=1 disassoc_imminent=1 disassoc_timer=200 neighbor="$TGT"
$W status | grep ^bssid
grep -E 'WNM|BSS Transition' /var/log/wpa-sta13.log | tail -5
```

The neighbor element is `<BSSID>,<BSSID information>,<operating class 81 = 2.4 GHz>,<channel>,<PHY type 7 = HT>`. The client
moves to the suggested AP (with FT). Now look for the request in the capture: with PMF the WNM action frame is a
**robust management frame** and is encrypted, so you see only a protected action frame — verify the steering from the
logs instead and explain why this protection matters (forged steering/disassociation attacks).

**Task 9 — Map the prototype to a Catalyst 9800 (comparison only)**

Fill in the table and check each command against the 9800 configuration guide of your release; this part is not run in
the lab.

| hostapd setting | Purpose | Catalyst 9800 WLAN equivalent (verify) |
|---|---|---|
| `wpa_key_mgmt=WPA-EAP-SHA256 FT-EAP` | WPA3-Enterprise + FT | `security wpa akm dot1x-sha256`, `security wpa akm ft dot1x`, `security ft` |
| `ieee80211w=2` | PMF required | `security pmf mandatory` |
| `mobility_domain=4c41` | FT domain | Mobility domain derived by the controller/mobility group |
| `bss_transition=1` | 802.11v | `bss-transition` |
| `auth_server_*` | RADIUS | `radius server` + `aaa authentication dot1x` (see [Lab 13-01](../encor-lab-13-01-c9800-wpa3-enterprise/README.md)) |

## 9. Verification

| Command | Device | What it proves |
|---|---|---|
| `show interfaces trunk` / `show ip dhcp binding` | SW1 | VLAN 10 carried; the client keeps one lease across roams |
| `freeradius -X` output | WLAN-HOST | Access-Accept for alice in the inner tunnel; one request sequence per full authentication only |
| `hostapd_cli -p /run/hostapd -i wlan0 all_sta` and `-i wlan1 all_sta` | WLAN-HOST | The client is listed on the AP it roamed to, with `AKMSuiteSelector=000fac-3` (FT-802.1X) |
| `wpa_cli … status` | ns sta | `key_mgmt=FT-EAP`, `EAP state=SUCCESS`, new `bssid` after each roam |
| `tshark … wlan.fixed.auth.alg` | WLAN-HOST | Algorithm 2 for FT roams, 0 for the others |
| `tshark … eapol` | WLAN-HOST | 4 EAPOL-Key frames for full and PMKSA roams, none for FT |
| `grep WNM /var/log/wpa-sta13.log` | WLAN-HOST | The client received and accepted the BSS Transition Management request |

## 10. Expected Output

Representative output (addresses, counters and times differ):

```text
$ sudo ip netns exec sta wpa_cli -p /run/wpa_supplicant-sta -i wlan2 status
bssid=02:00:00:00:01:00
freq=2437
ssid=CORP-SECURE
id=0
mode=station
pairwise_cipher=CCMP
group_cipher=CCMP
key_mgmt=FT-EAP
wpa_state=COMPLETED
ip_address=10.0.10.21
address=02:00:00:00:02:00
Supplicant PAE state=AUTHENTICATED
suppPortStatus=Authorized
EAP state=SUCCESS
selectedMethod=25 (EAP-PEAP)
eap_session_id=19a3...
```

```text
FT roam (case 3) from the capture
12.418220  02:00:00:00:02:00  02:00:00:00:01:00  2   Authentication, SN=0, FN=0, Flags=........
12.418905  02:00:00:00:01:00  02:00:00:00:02:00  2   Authentication, SN=1, FN=0, Flags=........
12.419301  02:00:00:00:02:00  02:00:00:00:01:00      Reassociation Request, SN=1, FN=0, Flags=........, SSID="CORP-SECURE"
12.420014  02:00:00:00:01:00  02:00:00:00:02:00      Reassociation Response, SN=2, FN=0, Flags=........
```

```text
FreeRADIUS -X (excerpt, full authentication)
(9) Received Access-Request Id 9 from 127.0.0.1:41123 to 127.0.0.1:1812 length 236
(9)   User-Name = "anonymous@lab.example.com"
(9)   NAS-Identifier = "ap2.lab.example.com"
...
(9) inner-tunnel: mschap: Authentication succeeded
...
(17) Sent Access-Accept Id 17 from 127.0.0.1:1812 to 127.0.0.1:41123
```

## 11. Troubleshooting Scenarios

**Fault A — Shared secret mismatch on one AP**

- *Break it:* change `auth_server_shared_secret` in `/etc/hostapd/lab13-03-ap2.conf` only and restart hostapd.
- *Symptoms:* full authentication works on AP1 and fails on AP2; FT roams to AP2 still succeed (no RADIUS involved) until the client must re-authenticate there.
- *Diagnose:* FreeRADIUS `-X`: `Received packet from 127.0.0.1 with invalid Message-Authenticator! (Shared secret is incorrect.)`; hostapd log shows retransmissions/no response for NAS-ID ap2.
- *Fix:* align the secret. Lesson: a fault that only shows up on full authentication can hide behind fast roaming.

**Fault B — Client does not trust the server**

- *Break it:* in the client profile set `domain_match="radius.example.org"` and `$W reconfigure`.
- *Symptoms:* the client never reaches COMPLETED; the log shows `CTRL-EVENT-EAP-TLS-CERT-ERROR` and `CTRL-EVENT-EAP-FAILURE`; FreeRADIUS logs a TLS alert from the client after sending its certificate.
- *Diagnose:* compare `openssl x509 -in /etc/freeradius/3.0/certs/lab/server.pem -noout -ext subjectAltName` with `domain_match`.
- *Fix:* the expected name must match the SAN. Never "fix" this by removing `ca_cert`/`domain_match`: that enables credential theft by a rogue AP.

**Fault C — PMF disabled on the client**

- *Break it:* `$W set_network 0 ieee80211w 0` then `$W reassociate`.
- *Symptoms:* the client does not associate; scan results show `[WPA2-EAP-SHA256+FT/EAP-CCMP]` but the network is not selected.
- *Fix:* `ieee80211w 2`. WPA3-Enterprise requires PMF.

**Fault D — FT never happens**

- *Break it:* set `mobility_domain=4c42` in the AP2 file and restart hostapd.
- *Symptoms:* roams to AP2 use algorithm 0 with a full EAP exchange (or a PMKSA-cached 4-way handshake); voice drops during the roam.
- *Diagnose:* beacons: `tshark -r … -Y 'wlan.fc.type_subtype == 0x0008' -T fields -e wlan.bssid -e wlan.mobility_domain.mdid | sort -u` shows two different MDIDs; `grep 'FT:' /var/log/wpa-sta13.log`.
- *Fix:* one mobility domain (and one set of R0KH/R1KH keys) for all APs between which FT must work.

**Fault E — Wrong credentials**

- *Break it:* `$W set_network 0 password '"wrong-password"'`, `$W reassociate`.
- *Symptoms:* `CTRL-EVENT-EAP-FAILURE`; FreeRADIUS `-X` shows `mschap: MS-CHAP2-Response is incorrect` and `Access-Reject`.
- *Fix:* restore the password; check the RADIUS log before blaming the Wi-Fi.

**Ticket WLAN-1303 (combined, instructor-applied)** — "Tablets sometimes lose calls when nurses walk to the east
corridor, and after a reboot some tablets cannot join at all near the east corridor." Apply Faults A and D together on
AP2 without telling the learner. Expected resolution path: capture shows non-FT roams to AP2 (MDID mismatch); after
fixing the mobility domain, new connections on AP2 still fail with full EAP — the RADIUS log shows the bad shared secret.

## 12. Final Solution

FreeRADIUS authenticates `alice` with PEAP-MSCHAPv2 using a server certificate from the lab CA; the client validates the
CA and the server name. AP1 (channel 1) and AP2 (channel 6), both in one hostapd process, offer CORP-SECURE with AKMs
802.1X-SHA256 and FT-802.1X, PMF required, mobility domain 4c41 and 802.11v, bridged into VLAN 10 on the trunk to SW1.
With 50 ms RADIUS RTT, full 802.1X roams take hundreds of ms, while PMKSA-cached and FT roams avoid RADIUS entirely and FT
also skips the 4-way handshake. Files: [SW1.cfg](configs/final/SW1.cfg) · [AP1](configs/final/hostapd-ap1.conf) ·
[AP2](configs/final/hostapd-ap2.conf) · [client](configs/final/wpa_supplicant-sta.conf) · [FreeRADIUS snippets](configs/final/freeradius/).

## 13. Lessons Learned

| Roam type | RADIUS contacted | Frames after the decision to roam | Requirement |
|---|---|---|---|
| Full 802.1X | Yes (whole EAP method) | Auth + assoc + EAP + 4-way | None |
| PMKSA caching / OKC | No | Auth + assoc (PMKID) + 4-way | Previous authentication with that AP (or OKC support) |
| 802.11r FT | No | 2 FT auth + reassoc | Same mobility domain, key holders configured, client FT support |

- WPA3-Enterprise = 802.1X with SHA-256 AKMs (or FT) **and** PMF required; it still needs proper server-certificate validation on the client.
- 802.11k (neighbor reports) and 802.11v (BSS transition) help the client choose *where* to roam; 802.11r makes the roam itself fast.
- Fast roaming can hide RADIUS faults: test full authentication on every AP.

> **ملاحظة:** التجوال الكامل عبر 802.1X يمر بخادم RADIUS في كل مرة ويتأثر بزمن الاستجابة، بينما يتجاوز 802.11r (FT) خادم RADIUS ومصافحة 4-way بالكامل، لذلك يجب أن تكون كل نقاط الوصول في نفس mobility domain وبنفس المفاتيح.

## 14. Cleanup and Reset

1. Stop the client: `sudo ip netns exec sta wpa_cli -p /run/wpa_supplicant-sta -i wlan2 terminate` and `sudo ip netns exec sta dhclient -r wlan2`.
2. Stop the capture and FreeRADIUS debug (Ctrl+C), remove the latency `sudo tc qdisc del dev lo root`, then run `sudo UPLINK=eth0 ./scripts/setup-hwsim-roaming.sh teardown` (stops hostapd, deletes the namespace, VLAN interfaces, br10 and unloads hwsim).
3. Restore FreeRADIUS from the Task 3 backup: `sudo rm -rf /etc/freeradius/3.0 && sudo cp -a /root/freeradius-3.0.backup /etc/freeradius/3.0` (this also removes `certs/lab/`), then delete `~/lab-pki` (contains private keys).
4. Delete `/etc/hostapd/lab13-03-*.conf`, `/etc/wpa_supplicant/lab13-03-sta.conf`, `/etc/wpa_supplicant/lab-ca.pem`, `/tmp/lab13-03-roam.pcap` and the logs in `/var/log/`.
5. SW1: `write erase`, `delete flash:vlan.dat`, `reload`. GNS3: stop the nodes and delete the project, or rebuild with `python3 tools/gns3_lab.py build ccnp-enterprise/encor/13-enterprise-wireless/labs/encor-lab-13-03-wpa3-enterprise-ft-roaming-hwsim --replace`. CML: Stop → Wipe → Delete the lab.
