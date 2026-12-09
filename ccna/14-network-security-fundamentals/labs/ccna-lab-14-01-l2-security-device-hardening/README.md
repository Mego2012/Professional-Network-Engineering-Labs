# Lab 14-01 — Layer 2 Security and Device Hardening

| Item | Value |
|---|---|
| Lab ID | `ccna-lab-14-01-l2-security-device-hardening` |
| Track / Module | CCNA — [14 Network Security Fundamentals](../../README.md) |
| Level | 1 Fundamentals — core Layer 2 protections and local device hardening |
| Difficulty | Intermediate |
| Estimated time | 120 minutes |
| Platforms | Packet Tracer, GNS3, EVE-NG, CML |
| Requirements | IOSv 15.9, IOSvL2 15.2, VPCS + Linux dnsmasq host (CML-Free substitutes IOL; 7 nodes exceed CML-Free) or free Packet Tracer 8.x — see section 3 |
| Exam mapping | CCNA 200-301 v1.1 — 5.3, 5.4, 5.7, 5.8 |
| Validation status | Static review — configurations checked by `tools/lint_configs.py`, not executed on an emulator |

## 1. Objective

- Harden R1 and SW1: scrypt secrets, minimum password length, SSH v2 only, AAA local login,
  local account lockout, `login block-for` with an admin exception, exec timeouts and a banner.
- Limit MAC addresses per access port with port security (sticky, restrict/shutdown).
- Block a rogue DHCP server with DHCP snooping and build the binding table.
- Stop ARP spoofing with Dynamic ARP Inspection, including a static-IP printer.
- Recover err-disabled ports manually and automatically.

## 2. Scenario

After an audit, a branch office must fix three findings: (1) anyone on the LAN can try
unlimited passwords against the switch and router over Telnet; (2) a test DHCP server
someone plugged in handed out a wrong gateway and took half the office offline; (3) there is
no protection against ARP poisoning or MAC flooding. You implement the remediation on the
branch router (R1) and access switch (SW1) and demonstrate each control against a simulated
attacker (ROGUE).

## 3. Required Devices

| Device | Role | GNS3 / EVE-NG / CML image | Packet Tracer model | Qty |
|---|---|---|---|---|
| R1 | Router-on-a-stick, DHCP server | Cisco IOSv 15.9 | ISR4331 / 2911 | 1 |
| SW1 | Access switch | Cisco IOSvL2 15.2 | 2960-24TT | 1 |
| PC1, PC2 | DHCP clients | VPCS | PC-PT | 2 |
| ROGUE | Rogue DHCP server / attacker | Linux container with dnsmasq | Server-PT with DHCP service | 1 |
| PRINTER1 | Static-IP host (MAC 0050.7966.6850) | VPCS | Printer-PT | 1 |
| PC-ADMIN | Management workstation | VPCS / Linux with SSH client | PC-PT | 1 |

> **Platform notes:** Packet Tracer supports port security, DHCP snooping and DAI on the 2960
> (DAI in recent versions). PT 2960 interfaces are `Fa0/1–24`, `Gi0/1–2`; map trunk → `Gi0/1`,
> PC1/PC2 → `Fa0/1–2`, ROGUE → `Fa0/3`, PRINTER1 → `Fa0/4`, PC-ADMIN → `Fa0/5`. On the 2960,
> omit `switchport trunk encapsulation dot1q`. `aaa local authentication attempts max-fail` and
> `login quiet-mode access-class` are IOS 15 features that PT may not accept — skip them in PT.

> **Requirements and licensing:** IOSv and IOSvL2 are Cisco CML reference platform images (CML Personal/Enterprise; GNS3 and EVE-NG need a legally obtained copy). CML-Free runs IOL-XE/IOL-L2 instead, but this lab has 7 nodes and exceeds its 5-node limit. VPCS and the Linux dnsmasq host are free. Packet Tracer 8.x is free with a Networking Academy account.

## 4. Topology

```mermaid
flowchart TB
    R1["R1<br/>Gi0/0.10 10.0.10.1 (DHCP server)<br/>Gi0/0.99 10.0.99.1"] == "Gi0/0 — trunk 10,99 native 999 — Gi0/0<br/>snooping + DAI TRUSTED" === SW1["SW1<br/>Vlan99 10.0.99.2"]
    SW1 -- "Gi0/1 VLAN 10<br/>port-security max 2 sticky" --- PC1["PC1 (DHCP)"]
    SW1 -- "Gi0/2 VLAN 10" --- PC2["PC2 (DHCP)"]
    SW1 -- "Gi0/3 VLAN 10 untrusted" --- ROGUE["ROGUE<br/>rogue DHCP / ARP spoofer"]
    SW1 -- "Gi1/0 VLAN 10<br/>ARP ACL" --- PRN["PRINTER1<br/>10.0.10.50 static"]
    SW1 -- "Gi1/1 VLAN 99" --- ADM["PC-ADMIN<br/>10.0.99.10"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | Description |
|---|---|---|---|---|
| R1 | Gi0/0.10 | 10.0.10.1/24 | — | USERS gateway, DHCP pool .100–.254 |
| R1 | Gi0/0.99 | 10.0.99.1/24 | — | MGMT gateway |
| SW1 | Vlan99 | 10.0.99.2/24 | 10.0.99.1 | Switch management |
| PC1, PC2 | eth0 | DHCP 10.0.10.100+ | 10.0.10.1 | Users |
| PRINTER1 | eth0 | 10.0.10.50/24 static | 10.0.10.1 | MAC 0050.7966.6850 |
| ROGUE | eth0 | 10.0.10.66/24 static | — | Offers 10.0.10.200+ with gateway 10.0.10.66 |
| PC-ADMIN | eth0 | 10.0.99.10/24 static | 10.0.99.1 | SSH client |

## 6. VLAN Table

| VLAN | Name | Subnet | SW1 ports | Security |
|---|---|---|---|---|
| 10 | USERS | 10.0.10.0/24 | Gi0/1–Gi0/3, Gi1/0 | DHCP snooping + DAI, port security |
| 99 | MGMT | 10.0.99.0/24 | Gi1/1, SVI | Port security (sticky) |
| 666 | BLACKHOLE | — | Gi1/2–Gi1/3 | Shutdown |
| 999 | NATIVE-UNUSED | — | Trunk native | — |

## 7. Configuration Files

| Device | Final solution |
|---|---|
| R1 | [configs/final/R1.cfg](configs/final/R1.cfg) |
| SW1 | [configs/final/SW1.cfg](configs/final/SW1.cfg) |

Machine-readable topology: [lab.yaml](lab.yaml).

## 8. Implementation Steps

**Task 1 — Baseline (insecure).** Build VLANs, the trunk, R1 subinterfaces and the DHCP pool.
Start ROGUE's DHCP service, renew PC1 several times: some leases come from ROGUE (gateway
10.0.10.66). This is the problem you are about to fix.

**Task 2 — Password policy and local users (R1 and SW1).**

```text
security passwords min-length 10
enable algorithm-type scrypt secret <lab-secret>
username netadmin privilege 15 algorithm-type scrypt secret <lab-secret>
service password-encryption
```

Try `username test secret short` — IOS rejects it because of the minimum length.

**Task 3 — SSH and AAA.**

```text
ip domain-name lab.example.com
crypto key generate rsa modulus 2048
ip ssh version 2
aaa new-model
aaa authentication login default local
aaa authorization exec default local
aaa local authentication attempts max-fail 5
ip access-list standard MGMT-ONLY
 permit 10.0.99.0 0.0.0.255
line vty 0 15
 access-class MGMT-ONLY in
 transport input ssh
 exec-timeout 10 0
```

> **Warning:** after `aaa new-model`, the console also uses the default method list (local). Make
> sure the local user exists **before** you enable AAA, or you lock yourself out.

**Task 4 — Brute-force protection.**

```text
login block-for 120 attempts 3 within 60
login quiet-mode access-class MGMT-ONLY
login on-failure log
login on-success log
```

**Task 5 — Port security on user ports (SW1 Gi0/1–Gi0/2).** Mode access first, then
`maximum 2`, `sticky`, `violation restrict`, `switchport port-security`. Gi0/3 keeps the defaults
(max 1, violation shutdown) to demonstrate err-disable.

**Task 6 — DHCP snooping.**

```text
ip dhcp snooping vlan 10
no ip dhcp snooping information option
ip dhcp snooping
interface GigabitEthernet0/0
 ip dhcp snooping trust
interface range GigabitEthernet0/1 - 3
 ip dhcp snooping limit rate 15
```

`no ip dhcp snooping information option` is needed because R1 is an IOS DHCP server on the same
VLAN (no relay): with option 82 inserted and giaddr 0.0.0.0, R1 would discard the requests.

**Task 7 — DAI.**

```text
ip arp inspection vlan 10
ip arp inspection validate src-mac dst-mac ip
arp access-list STATIC-HOSTS
 permit ip host 10.0.10.50 mac host 0050.7966.6850
ip arp inspection filter STATIC-HOSTS vlan 10
interface GigabitEthernet0/0
 ip arp inspection trust
```

**Task 8 — Recovery automation.** `errdisable recovery cause psecure-violation` (plus dhcp-rate-limit,
arp-inspection) and `errdisable recovery interval 300`.

## 9. Verification

| Test / command | Expected result |
|---|---|
| PC1/PC2 renew DHCP repeatedly with ROGUE running | Always 10.0.10.1xx from R1, gateway 10.0.10.1 |
| `show ip dhcp snooping binding` | Bindings for PC1 and PC2 on Gi0/1 and Gi0/2 |
| `show ip dhcp snooping statistics` (or `debug ip dhcp snooping packet`) | Server packets dropped on untrusted port Gi0/3 |
| ROGUE runs an ARP spoof (`arpspoof -i eth0 -t 10.0.10.100 10.0.10.1`) | `%SW_DAI-4-DHCP_SNOOPING_DENY` logs; PC1's ARP cache keeps R1's real MAC |
| `show ip arp inspection vlan 10` | DHCP drops increase; PRINTER1 ARPs permitted by ACL |
| Connect a second MAC (e.g. a small switch) to Gi0/3 | Gi0/3 err-disabled (psecure-violation) |
| Add a third MAC on Gi0/1 | Frames dropped, violation counter increments, port stays up (restrict) |
| `show port-security` | Max 2 on Gi0/1–Gi0/2, violations counted |
| PC1 `ssh 10.0.10.1` | Refused (MGMT-ONLY) |
| PC-ADMIN: 3 wrong passwords to SW1, then the right one | Still allowed (quiet-mode exception); from other hosts all logins blocked for 120 s |
| `show login` | "Router enabled to watch for login Attacks", quiet-mode ACL MGMT-ONLY |
| `show ip ssh` | "SSH Enabled - version 2.0" |

## 10. Expected Output

Representative output:

```text
SW1# show ip dhcp snooping binding
MacAddress          IpAddress        Lease(sec)  Type           VLAN  Interface
------------------  ---------------  ----------  -------------  ----  --------------------
00:50:79:66:68:01   10.0.10.100      86331       dhcp-snooping   10    GigabitEthernet0/1
00:50:79:66:68:02   10.0.10.101      86340       dhcp-snooping   10    GigabitEthernet0/2
Total number of bindings: 2
```

```text
SW1# show port-security
Secure Port  MaxSecureAddr  CurrentAddr  SecurityViolation  Security Action
                (Count)       (Count)          (Count)
---------------------------------------------------------------------------
      Gi0/1              2            1                  0         Restrict
      Gi0/2              2            1                  0         Restrict
      Gi0/3              1            1                  1         Shutdown
      Gi1/0              1            1                  0         Shutdown
      Gi1/1              1            1                  0         Shutdown
```

```text
SW1# show interfaces status err-disabled
Port      Name               Status       Reason               Err-disabled Vlans
Gi0/3     Untrusted port (ro err-disabled psecure-violation
```

```text
SW1# show ip arp inspection vlan 10
 Vlan     Configuration    Operation   ACL Match          Static ACL
 ----     -------------    ---------   ---------          ----------
   10     Enabled          Active      STATIC-HOSTS       No

 Vlan      Forwarded        Dropped     DHCP Drops      ACL Drops
 ----      ---------        -------     ----------      ---------
   10             48             17             17              0
```

```text
%SW_DAI-4-DHCP_SNOOPING_DENY: 1 Invalid ARPs (Res) on Gi0/3, vlan 10.([0050.7966.6866/10.0.10.1/0050.7966.6801/10.0.10.100/...])
```

## 11. Troubleshooting Scenarios

**Fault A — All clients lose DHCP after enabling snooping**

- *Break it:* remove `ip dhcp snooping trust` from Gi0/0 (or re-enable `ip dhcp snooping information option`).
- *Symptoms:* PC1/PC2 time out on DHCP; R1 `show ip dhcp server statistics` shows no new messages
  (untrusted uplink) — or, in the option 82 case, R1 logs/debug show the packets discarded
  ("inconsistent relay information").
- *Diagnose:* `show ip dhcp snooping` (trusted interfaces list, "Insertion of option 82 is enabled");
  on R1 `debug ip dhcp server packet`.
- *Root cause:* OFFER/ACK from R1 arrive on an untrusted port and are dropped; or option 82 with
  giaddr 0.0.0.0 is rejected by the IOS DHCP server.
- *Fix:* trust the uplink; `no ip dhcp snooping information option` on SW1 (or
  `ip dhcp relay information trust-all` on R1).

**Fault B — Printer goes offline after DAI**

- *Break it:* `no ip arp inspection filter STATIC-HOSTS vlan 10`.
- *Symptoms:* users can no longer print; PRINTER1 cannot ping its gateway; `%SW_DAI-4-DHCP_SNOOPING_DENY`
  messages for 10.0.10.50.
- *Diagnose:* `show ip arp inspection vlan 10` (ACL Match empty, DHCP drops increasing).
- *Root cause:* static hosts have no DHCP snooping binding.
- *Fix:* reapply the ARP ACL filter (or add `ip source binding 0050.7966.6850 vlan 10 10.0.10.50 interface Gi1/0`).

**Fault C — Port security rejected / not working**

- *Break it:* on Gi0/2 `no switchport mode access` (port becomes dynamic auto) and re-enter
  `switchport port-security`.
- *Symptoms:* `Command rejected: GigabitEthernet0/2 is a dynamic port.`
- *Fix:* `switchport mode access`, then enable port security.

**Fault D — Admin locked out during a password-guessing attack**

- *Break it:* remove `login quiet-mode access-class MGMT-ONLY` and trigger 3 failures from PC-ADMIN.
- *Symptoms:* PC-ADMIN's SSH sessions are refused for 120 s; `show login` → "Router presently in Quiet-Mode".
- *Fix:* restore the quiet-mode exception; wait for the quiet period or log in on the console.

## 12. Final Solution

SW1 trusts only its uplink for DHCP snooping and DAI, limits MACs on every access port (sticky,
restrict on user ports, shutdown elsewhere), rate-limits DHCP, permits the static printer with an
ARP ACL and recovers err-disabled ports after 300 s. Both devices enforce a 10-character minimum,
scrypt hashes, AAA local login with lockout after 5 failures, SSH v2 from MGMT only, login
block-for with a management exception, exec timeouts and a legal banner. Configs:
[R1](configs/final/R1.cfg) · [SW1](configs/final/SW1.cfg).

## 13. Lessons Learned

- Enable DHCP snooping before DAI — DAI relies on the binding table.
- Trust exactly the ports that face legitimate DHCP servers and other switches; everything else stays untrusted.
- Option 82 interaction with IOS DHCP servers is the most common reason DHCP breaks after enabling snooping.
- Port security only works on static access (or trunk) ports, never on DTP dynamic ports.
- `login block-for` without a quiet-mode exception can lock out administrators during an attack.
- Configure the local user before `aaa new-model` — and test from a second session before you log out.

> **ملاحظة:** الـ DAI يعتمد على جدول DHCP Snooping، لذلك الأجهزة ذات العناوين الثابتة تحتاج إلى ARP ACL حتى لا تُرفض رسائل ARP الخاصة بها.

## 14. Cleanup and Reset

1. **Restore err-disabled ports** first so nothing stays down after the attack tests: `show interfaces status err-disabled`,
   then `shutdown` / `no shutdown` on each port (or wait for `errdisable recovery`).
2. **Remove the lab's security objects on SW1** if the switch is reused for another lab:

   ```text
   no ip arp inspection vlan 10
   no ip arp inspection filter STATIC-HOSTS vlan 10
   no arp access-list STATIC-HOSTS
   no ip dhcp snooping vlan 10
   no ip dhcp snooping
   interface range GigabitEthernet0/1 - 3
    no switchport port-security
    no switchport port-security mac-address sticky
   ```

   Clear the learned state with `clear port-security sticky` (where supported), `clear ip dhcp snooping binding *`
   and `clear arp-cache` on R1.
3. **Full reset:** on R1 and SW1 run `write erase`, and on SW1 also `delete flash:vlan.dat` (VTP transparent mode keeps
   the VLANs in both files), then `reload` without saving.
4. **Hosts:** stop `dnsmasq` on ROGUE (`sudo systemctl stop dnsmasq` or kill the foreground process) and release/renew
   the VPCS leases (`clear ip`, `ip dhcp`).
5. **Emulator project:** delete the GNS3 project (GUI or the **Delete** button of `python3 tools/gns3_launcher.py`) or stop,
   wipe and delete the CML lab. Rebuild with `python3 tools/gns3_lab.py build <lab-dir> --server <url> --start` to repeat.
6. **Packet Tracer:** close without saving or reopen your pre-lab copy.
