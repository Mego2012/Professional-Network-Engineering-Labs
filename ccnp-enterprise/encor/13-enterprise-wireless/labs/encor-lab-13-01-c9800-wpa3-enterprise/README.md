# Lab 13-01 — Catalyst 9800 WPA3-Enterprise and Guest WLANs with Switch Integration

| Item | Value |
|---|---|
| Lab ID | `encor-lab-13-01-c9800-wpa3-enterprise` |
| Track / Module | CCNP ENCOR — [13 Enterprise Wireless](../../README.md) (Supplementary) |
| Level | 2 Intermediate |
| Difficulty | Advanced |
| Estimated time | 120 minutes |
| Platforms | GNS3 (via tools/gns3_lab.py), CML, EVE-NG (Catalyst 9800-CL + IOSvL2); a physical Catalyst 9100 AP for client tests |
| Requirements | Catalyst 9800-CL 17.9+ (your own Cisco entitlement/evaluation), IOSvL2 15.2, FreeRADIUS 3 on Ubuntu (free) or Windows NPS (evaluation); optional physical Catalyst 9100 AP for client tests |
| Exam mapping | Supplementary — removed from ENCOR 350-401 v1.2 (was v1.1 1.3, 3.3, 5.4); trunk troubleshooting ENCOR v1.2 3.1.a; DHCP option 43 ENARSI 4.4; CCNA 200-301 v1.1 1.11.b, 2.7, 5.9 / v2.0 1.5.c, 2.2.b |
| Validation status | Static review — configurations checked by `tools/lint_configs.py`, not executed on an emulator |

> **Limitations.** The Catalyst 9800-CL image is downloadable from Cisco with a
> Cisco.com account and runs in CML/EVE-NG. Emulators have **no virtual access point
> that can join a 9800 and serve real Wi-Fi clients**, so the WLC configuration, AAA,
> switch integration and RADIUS can be built and verified virtually, but client
> association tests (Tasks 8–9) need a physical Cisco AP bridged into the lab (or a
> lab rack). Everything that needs an AP is marked **[AP]**.

## 1. Objective

- Integrate a Catalyst 9800-CL into a switched network with a trunked wireless management interface.
- Configure RADIUS server groups and method lists for 802.1X on the WLC.
- Build a WPA3-Enterprise WLAN (AKM 802.1X-SHA256, PMF mandatory) and a WPA3/WPA2 transition-mode PSK guest WLAN.
- Use policy profiles, a policy tag, an AP join profile and a site tag, and assign them to an AP by MAC.
- Configure the switch side: AP access port, WLC trunk, SVIs, DHCP pools and option 43, guest ACL.
- Troubleshoot AP join, RADIUS and VLAN-mapping faults.

## 2. Scenario

The HQ office is replacing an old autonomous-AP deployment. Employees must
authenticate with their directory credentials (PEAP or EAP-TLS) and land in VLAN 10.
Visitors use a passphrase SSID that must work for both new (WPA3) and old (WPA2)
devices and may reach only the Internet. All APs run in local mode with central
switching through WLC1.

## 3. Required Devices

| Device | Role | Image | Qty |
|---|---|---|---|
| WLC1 | Wireless LAN controller | Catalyst 9800-CL 17.9+ (min. 4 vCPU / 8 GB for small scale) | 1 |
| DSW1 | Distribution/L3 switch, DHCP | IOSvL2 15.2 (or Catalyst 9300) | 1 |
| SRV-RAD1 | RADIUS server | Ubuntu + FreeRADIUS 3, or Windows Server NPS ([NPS module](../../../../../windows-server/03-network-services/03-nps-radius-and-remote-access/README.md)) | 1 |
| AP1 | Local-mode AP **[AP]** | Physical Catalyst 9115/9120/9130 | 0–1 |
| ADMIN-PC | GUI access to WLC (https://10.0.99.10) | Any VM with a browser | 1 |

## 4. Topology

```mermaid
flowchart LR
    WLC1["WLC1 (C9800-CL)<br/>Vlan99 10.0.99.10<br/>wireless mgmt"] -- "Gi2 — trunk 10,30,99 native 999 — Gi0/0" --- DSW1["DSW1<br/>SVIs .1 in VLAN 10/30/99/100<br/>DHCP + option 43"]
    DSW1 -- "Gi0/1 access VLAN 99" --- AP1["AP1 (physical, optional)<br/>DHCP 10.0.99.x"]
    DSW1 -- "Gi0/2 access VLAN 100" --- RAD["SRV-RAD1<br/>10.0.100.20<br/>RADIUS 1812/1813"]
    DSW1 -- "Gi0/3 access VLAN 99" --- PC["ADMIN-PC<br/>10.0.99.50"]
    AP1 -. "CAPWAP UDP 5246/5247" .- WLC1
    CL["Wi-Fi clients<br/>CORP-WPA3 → VLAN 10<br/>GUEST-PSK → VLAN 30"] -. 802.11 .- AP1
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| WLC1 | Vlan99 | 10.0.99.10/24, gw 10.0.99.1 | Wireless management interface |
| DSW1 | Vlan10 | 10.0.10.1/24 | Corporate wireless clients gateway |
| DSW1 | Vlan30 | 10.0.30.1/24 | Guest gateway, ACL GUEST-INTERNET-ONLY |
| DSW1 | Vlan99 | 10.0.99.1/24 | Management / AP gateway, NTP master |
| DSW1 | Vlan100 | 10.0.100.1/24 | Servers |
| SRV-RAD1 | eth0 | 10.0.100.20/24, gw 10.0.100.1 | RADIUS + DNS |
| AP1 | Gi0 | DHCP from 10.0.99.21–254 | Learns WLC via option 43 |
| ADMIN-PC | eth0 | 10.0.99.50/24 | Admin workstation |

## 6. VLAN Table

| VLAN | Name | Subnet | Carried on | Purpose |
|---|---|---|---|---|
| 10 | USERS | 10.0.10.0/24 | WLC trunk | CORP-WPA3 clients (policy profile CORP-POLICY) |
| 30 | GUEST | 10.0.30.0/24 | WLC trunk | GUEST-PSK clients (GUEST-POLICY) |
| 99 | MGMT | 10.0.99.0/24 | WLC trunk, AP and admin ports | WLC management, AP CAPWAP |
| 100 | SERVERS | 10.0.100.0/24 | DSW1 Gi0/2 | RADIUS/DNS |
| 999 | NATIVE-UNUSED | — | trunk native | No user traffic |

In local mode client VLANs exist only on the WLC trunk, not on AP ports — client data
arrives at the WLC inside CAPWAP and is bridged onto VLAN 10/30 there.

## 7. Configuration Files

| Device | Final solution |
|---|---|
| WLC1 | [configs/final/WLC1.cfg](configs/final/WLC1.cfg) |
| DSW1 | [configs/final/DSW1.cfg](configs/final/DSW1.cfg) |

RADIUS server example (FreeRADIUS `clients.conf` entry — use your own secret, matching
the WLC `key`):

```text
client WLC1 {
    ipaddr = 10.0.99.10
    secret = CHANGE_ME_LAB_ONLY
    shortname = wlc1
}
```

Topology: [lab.yaml](lab.yaml).

## 8. Implementation Steps

**Task 1 — Switch.** Apply [DSW1.cfg](configs/final/DSW1.cfg). Note the trunk to the
WLC carries only VLANs 10, 30 and 99, and the AP port is an *access* port in VLAN 99.

**Task 2 — WLC day-0.** Boot the 9800-CL, skip the GUI day-0 wizard (answer *no* to the
initial dialog), then configure hostname, VLANs, the Gi2 trunk and `interface Vlan99`.
`wireless management interface Vlan99` tells the WLC which interface terminates CAPWAP.
Set the country code with `ap country US` (use your regulatory domain).

**Task 3 — Device certificate (9800-CL only).** The virtual controller has no
manufacturer-installed certificate; generate a self-signed one in exec mode or APs
cannot complete the DTLS join:

```text
WLC1# wireless config vwlc-ssc key-size 2048 signature-algo sha256 password 0 <lab-secret>
```

**Task 4 — AAA.**

```text
aaa new-model
radius server RAD1
 address ipv4 10.0.100.20 auth-port 1812 acct-port 1813
 key CHANGE_ME_LAB_ONLY
aaa group server radius RAD-GRP
 server name RAD1
 ip radius source-interface Vlan99
aaa authentication login default local
aaa authentication dot1x DOT1X-LIST group RAD-GRP
aaa authorization exec default local
aaa authorization network AUTHZ-LIST group RAD-GRP
aaa accounting identity ACCT-LIST start-stop group RAD-GRP
```

Keep `login default local` — enabling `aaa new-model` without a login method list can
otherwise change how you log in to the WLC. Test reachability:
`test aaa group RAD-GRP testuser <password> new-code`.

**Task 5 — WLAN profiles.**

```text
wlan CORP-WPA3 1 CORP-WPA3
 no security wpa akm dot1x
 no security wpa wpa2
 security wpa wpa3
 security wpa akm dot1x-sha256
 security pmf mandatory
 security dot1x authentication-list DOT1X-LIST
 no shutdown
wlan GUEST-PSK 2 GUEST-PSK
 no security wpa akm dot1x
 security wpa wpa3
 security wpa akm psk
 security wpa akm sae
 security wpa akm psk set-key ascii 0 CHANGE_ME_LAB_ONLY
 security pmf optional
 no shutdown
```

A new WLAN defaults to WPA2 + AKM 802.1X, so the `no` commands remove the defaults.
GUEST-PSK is *transition mode*: WPA2 (PSK) and WPA3 (SAE) both enabled, PMF optional so
WPA2 clients that do not support PMF can still join.

**Task 6 — Policy profiles and tags.**

```text
wireless profile policy CORP-POLICY
 aaa-override
 accounting-list ACCT-LIST
 vlan 10
 no shutdown
wireless profile policy GUEST-POLICY
 vlan 30
 no shutdown
wireless tag policy HQ-POLICY-TAG
 wlan CORP-WPA3 policy CORP-POLICY
 wlan GUEST-PSK policy GUEST-POLICY
ap profile HQ-AP-JOIN
wireless tag site HQ-SITE-TAG
 ap-profile HQ-AP-JOIN
```

`aaa-override` lets RADIUS return a different VLAN (Tunnel-Private-Group-ID) or ACL per
user. A policy profile must be `no shutdown` or its WLANs are not broadcast.

**Task 7 — Assign tags to the AP.**

```text
ap 0000.5e00.5301
 policy-tag HQ-POLICY-TAG
 site-tag HQ-SITE-TAG
 rf-tag default-rf-tag
```

Replace the MAC with your AP's Ethernet MAC. Production deployments usually use
tag rules (regex on AP name) or Catalyst Center instead of static MAC mappings.

**Task 8 — [AP] Join.** Connect AP1 to DSW1 Gi0/1. It obtains 10.0.99.x, decodes option
43 (`f104` + `0a00630a` = 10.0.99.10) and joins. Watch `show ap summary`.

**Task 9 — [AP] Clients.** Connect a WPA3-capable laptop to CORP-WPA3 with PEAP or
EAP-TLS (trust the RADIUS server certificate), and a phone to GUEST-PSK. Verify VLAN and
the guest ACL (guest cannot ping 10.0.10.1/10.0.100.1 except DNS).

## 9. Verification

| Command | Device | What it proves |
|---|---|---|
| `show interfaces trunk` | DSW1 | Gi0/0 trunking, native 999, VLANs 10,30,99 |
| `ping 10.0.100.20 source Vlan99` | WLC1 | WLC reaches RADIUS |
| `show wireless interface summary` | WLC1 | Vlan99 is the wireless management interface |
| `show wlan summary` | WLC1 | Both WLANs UP with the expected security |
| `show wlan name CORP-WPA3` | WLC1 | WPA3, AKM 802.1X-SHA256, PMF required, auth list DOT1X-LIST |
| `show wireless tag policy detailed HQ-POLICY-TAG` | WLC1 | WLAN → policy profile pairs |
| `show aaa servers` | WLC1 | RAD1 state UP, request counters |
| `show ip dhcp binding` | DSW1 | AP and clients receive leases |
| `show ap summary` **[AP]** | WLC1 | AP1 registered |
| `show wireless client summary` **[AP]** | WLC1 | Clients in *Run* state on the right WLAN |

## 10. Expected Output

Representative output (fields differ slightly between releases):

```text
WLC1# show wlan summary
Number of WLANs: 2

ID   Profile Name                     SSID                             Status Security
-------------------------------------------------------------------------------------------------
1    CORP-WPA3                        CORP-WPA3                        UP     [WPA3][802.1x-SHA256][AES]
2    GUEST-PSK                        GUEST-PSK                        UP     [WPA2][WPA3][PSK][SAE][AES]
```

```text
WLC1# show wireless tag policy detailed HQ-POLICY-TAG
Policy Tag Name : HQ-POLICY-TAG
Description     : HQ SSIDs
Number of WLAN-POLICY maps: 2
WLAN Profile Name                 Policy Name
------------------------------------------------------------------------
CORP-WPA3                         CORP-POLICY
GUEST-PSK                         GUEST-POLICY
```

```text
WLC1# show ap summary
Number of APs: 1
AP Name          Slots AP Model        Ethernet MAC   Radio MAC      Location     Country IP Address   State
-----------------------------------------------------------------------------------------------------------
AP1              2     C9120AXI-B      0000.5e00.5301 0000.5e00.5310 default loc  US      10.0.99.21   Registered
```

```text
WLC1# show wireless client summary
MAC Address    AP Name      Type ID   State  Protocol Method     Role
------------------------------------------------------------------------
0000.5e00.53a1 AP1          WLAN 1    Run    11ax(5)  Dot1x      Local
0000.5e00.53a2 AP1          WLAN 2    Run    11ac     SAE        Local
```

## 11. Troubleshooting Scenarios

**Fault A — APs never join (no WLC discovery)**

- *Break it:* on DSW1 remove `option 43 hex f104.0a00.630a` from pool AP-MGMT and move the AP to a VLAN without the WLC (or block L2 broadcast discovery by placing AP1 in VLAN 100 temporarily).
- *Symptoms:* AP console loops through `CAPWAP discovery` messages; `show ap summary` is empty.
- *Diagnose:* AP console `show capwap client config`/`show capwap ip config`; `show ip dhcp binding` on DSW1; `show wireless stats ap join summary` on WLC1.
- *Root cause:* the AP has no way to learn the WLC address (no option 43, no DNS `CISCO-CAPWAP-CONTROLLER`, no same-subnet broadcast).
- *Fix:* restore option 43 (or add the DNS record); bounce the AP port.

**Fault B — 802.1X fails: RADIUS shared secret mismatch**

- *Break it:* change the secret in FreeRADIUS `clients.conf` so it differs from the WLC's.
- *Symptoms:* clients on CORP-WPA3 loop "connecting"; FreeRADIUS (`freeradius -X`) logs *Dropping packet without response because of error: Received packet from 10.0.99.10 with invalid Message-Authenticator*.
- *Diagnose:* `show aaa servers` (timeouts increase), `test aaa group RAD-GRP ...` fails, RadioActive trace for the client MAC.
- *Root cause:* RADIUS packets are authenticated with the shared secret; mismatched secrets are silently discarded.
- *Fix:* align the secrets (placeholder CHANGE_ME_LAB_ONLY in the committed files).

**Fault C — Clients authenticate but get no IP**

- *Break it:* on DSW1 `switchport trunk allowed vlan 30,99` on Gi0/0 (VLAN 10 removed).
- *Symptoms:* CORP clients reach *IP Learn* state and stay there; guest works.
- *Diagnose:* `show wireless client mac-address <mac> detail` (VLAN 10, no IP), `show interfaces trunk` on DSW1.
- *Root cause:* the client VLAN from the policy profile is not carried on the WLC uplink, so DHCP never reaches DSW1.
- *Fix:* `switchport trunk allowed vlan add 10`.

**Fault D — Older laptop cannot see/join CORP-WPA3**

- *Symptoms:* a Windows 8 laptop or old Wi-Fi card reports "can't connect"; association rejected.
- *Root cause:* the client does not support WPA3/802.1X-SHA256 or PMF, both mandatory on CORP-WPA3.
- *Fix (design decision):* upgrade the client driver, or create a WPA2/WPA3-Enterprise transition WLAN (`security wpa wpa2` + `akm dot1x` + `akm dot1x-sha256`, `pmf optional`) for legacy devices, with a migration deadline.

## 12. Final Solution

WLC1 terminates CAPWAP on Vlan99 (10.0.99.10) over a trunk to DSW1, authenticates
CORP-WPA3 users with WPA3-Enterprise against RADIUS 10.0.100.20 and places them in VLAN
10, and serves a WPA3/WPA2 transition PSK guest WLAN in VLAN 30. HQ-POLICY-TAG and
HQ-SITE-TAG are assigned to AP1. DSW1 provides SVIs, DHCP (option 43 for APs), NTP and a
guest Internet-only ACL. Configs: [WLC1](configs/final/WLC1.cfg) · [DSW1](configs/final/DSW1.cfg).

## 13. Lessons Learned

- On the 9800, nothing is broadcast until a WLAN, an enabled policy profile and a policy tag reach the AP.
- Local-mode AP ports are access ports; FlexConnect local-switching AP ports are trunks.
- WPA3-Enterprise and 6 GHz require PMF — plan for legacy clients with a transition SSID.
- RADIUS problems are usually reachability, shared secret or certificate trust on the client — check them in that order.
- Without a physical AP, validate the controller and AAA path and be honest about what was not tested.

> **ملاحظة:** في وضع Local تصل بيانات العملاء إلى الـ WLC داخل نفق CAPWAP، لذلك يجب أن تكون شبكات VLAN 10 و 30 مسموحة على الـ trunk الخاص بالـ WLC وليس على منفذ الـ AP.

## 14. Cleanup and Reset

1. Undo the faults: restore option 43 in pool AP-MGMT, align the RADIUS secret in `clients.conf` with the WLC key, `switchport trunk allowed vlan 10,30,99` on DSW1 Gi0/0.
2. WLC1 partial reset: `no ap 0000.5e00.5301`, `no wireless tag policy HQ-POLICY-TAG`, `no wireless tag site HQ-SITE-TAG`, `no wireless profile policy CORP-POLICY`, `no wireless profile policy GUEST-POLICY`, `no wlan CORP-WPA3`, `no wlan GUEST-PSK` (shut the WLANs and policy profiles first if the CLI refuses).
3. Full reset: WLC1 `write erase` and `reload` (the 9800-CL then starts the day-0 dialog again); DSW1 `write erase`, `delete flash:vlan.dat`, `reload`. On SRV-RAD1 remove the `WLC1` client block from `/etc/freeradius/3.0/clients.conf` and restart FreeRADIUS.
4. Physical AP: `capwap ap erase all` (or reset to factory defaults with the mode button) before reusing it in another lab.
5. GNS3: stop the nodes and delete the project, or rebuild with `python3 tools/gns3_lab.py build ccnp-enterprise/encor/13-enterprise-wireless/labs/encor-lab-13-01-c9800-wpa3-enterprise --replace`. CML: Stop → Wipe → Delete the lab.
