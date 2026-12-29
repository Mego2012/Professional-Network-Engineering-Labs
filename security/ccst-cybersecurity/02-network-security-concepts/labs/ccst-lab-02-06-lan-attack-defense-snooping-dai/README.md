# Lab 02-06 — LAN Attacks and Defences: DHCP Snooping, DAI, Port Security and IP Source Guard

| Item | Value |
|---|---|
| Lab ID | `ccst-lab-02-06-lan-attack-defense-snooping-dai` |
| Track / Module | Security — CCST Cybersecurity — [02 Basic Network Security Concepts](../../README.md) |
| Level | 2 Intermediate — attack, defend, and troubleshoot the defences |
| Difficulty | Intermediate |
| Estimated time | 210 minutes |
| Platforms | GNS3, EVE-NG, CML (5 nodes) |
| Requirements | Cisco IOSv 15.9 + IOSvL2 15.2 (licensed CML images) or IOL-XE + IOL-L2 in CML-Free; Kali Linux (dsniff, yersinia, dnsmasq); two Ubuntu/Alpine hosts — free |
| Exam mapping | CCST Cybersecurity 100-160 — 2.1 |
| Validation status | Static review — configs pass the repository linter; IOS feature behaviour from Cisco Catalyst security configuration guides; output representative. IOSvL2 implements these features in software; some counters may differ from hardware switches |

> **Legal and ethics:** the rogue DHCP server, DHCP starvation, ARP poisoning and MAC flooding are run from KALI1
> against VMs you own on an emulator with no external connection. The attack script refuses to run outside the lab
> subnet. Running these tools on any real network without written authorisation is illegal and can disrupt business.

## 1. Objective

- Carry out four classic LAN attacks against your own lab — **rogue DHCP**, **DHCP starvation**, **ARP poisoning
  (man-in-the-middle)** and **MAC flooding** — and record their effect on victims.
- Mitigate them on the access switch with **DHCP snooping**, **Dynamic ARP Inspection (DAI)**, **port security**,
  **IP Source Guard** and **BPDU Guard**, and prove each mitigation with counters and logs.
- Handle the two classic side effects: **option 82** with an IOS DHCP server, and **static-IP devices** under DAI/IPSG.
- Troubleshoot four injected faults with show commands.

## 2. Scenario

At a small office, staff report "the Internet is strange": some PCs get odd addresses, some web pages fail, and once
the network "slowed to a crawl". An intern admits to experimenting with tools from a security course on the office
network. You rebuild the situation in the lab, reproduce each attack, and harden the access switch so the same tools
fail — without breaking the printer that uses a static address.

## 3. Required Devices

| Device | Role | Image | Qty |
|---|---|---|---|
| R1 | Gateway and legitimate DHCP/DNS server | IOSv 15.9 / IOL-XE | 1 |
| SW1 | Access switch (the control point) | IOSvL2 15.2 / IOL-L2 | 1 |
| PC1 | Victim, DHCP client | Ubuntu 24.04 / Alpine Linux | 1 |
| PC2 | "Printer" with static IP 10.10.10.30 | Ubuntu 24.04 / Alpine Linux | 1 |
| KALI1 | Lab attacker, static 10.10.10.66 | Kali Linux (`dsniff`, `yersinia`, `dnsmasq`, `tshark`) | 1 |

IOSv/IOSvL2 are licensed CML reference images; CML-Free provides IOL-XE and IOL-L2 at no cost (5 nodes — this lab
fits).

## 4. Topology

```mermaid
flowchart TB
    R1["R1 gateway + DHCP<br/>Gi0/0 10.10.10.1/24"] -- "Gi0/0 (trusted)" --- SW1["SW1 IOSvL2<br/>VLAN 10, SVI 10.10.10.2"]
    SW1 -- Gi0/1 --- PC1["PC1 victim<br/>DHCP"]
    SW1 -- Gi0/2 --- PC2["PC2 printer<br/>10.10.10.30 static"]
    SW1 -- Gi0/3 --- KALI1["KALI1 attacker<br/>10.10.10.66 static"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| R1 | Gi0/0 | 10.10.10.1/24 | Gateway, DHCP pool .50–.254 |
| SW1 | Vlan10 | 10.10.10.2/24 | Management |
| PC1 | eth0 | DHCP | Victim |
| PC2 | eth0 | 10.10.10.30/24 static | Printer |
| KALI1 | eth0 | 10.10.10.66/24 static | Attacker |

## 6. VLAN Table

| VLAN | Name | Subnet | Gateway | Ports |
|---|---|---|---|---|
| 10 | USERS | 10.10.10.0/24 | 10.10.10.1 | SW1 Gi0/0–Gi0/3 |

## 7. Configuration Files

| File | Purpose |
|---|---|
| [configs/final/R1.cfg](configs/final/R1.cfg) | Gateway and DHCP pool |
| [configs/initial/SW1.cfg](configs/initial/SW1.cfg) | Unprotected switch (attack phase) |
| [configs/final/SW1.cfg](configs/final/SW1.cfg) | Hardened switch |
| [scripts/lan-attacks.sh](scripts/lan-attacks.sh) | `rogue-dhcp`, `starve`, `arp-mitm`, `macflood` with lab-subnet safety check |

## 8. Implementation Steps

### Task 1 — Build and baseline

Load R1 final and SW1 **initial**. PC1 gets a lease (`ip -4 addr`, `ip route`); on R1 `show ip dhcp binding`.
On SW1 record `show mac address-table count` and `show mac address-table dynamic`. On PC1: `ip neigh` shows R1's
real MAC for 10.10.10.1.

### Task 2 — Attack phase (unprotected switch)

Run each attack from KALI1 (`sudo LAB_ATTACK_CONFIRM=yes ./lan-attacks.sh <attack>`) and observe the victim:

| Attack | Victim test | What you should see |
|---|---|---|
| `rogue-dhcp` | PC1: `sudo dhclient -r && sudo dhclient -v` | Offer from 10.10.10.66 may win; PC1's gateway/DNS = 10.10.10.66 |
| `starve` (stop after 30 s) | R1: `show ip dhcp pool`; PC1 renews | Pool exhausted, PC1 gets no address (169.254.x.x) unless the rogue server answers |
| `arp-mitm` | PC1: `ip neigh show 10.10.10.1`; KALI1: `sudo tshark -i eth0 -Y "http.request or icmp"` while PC1 runs `curl http://10.10.10.1/` | Gateway MAC = KALI1's MAC; PC1's traffic visible on KALI1 |
| `macflood` | SW1: `show mac address-table count`; KALI1: capture | CAM table full; unicast between PC1 and R1 flooded and visible on KALI1 |

Restore normal state between attacks: `clear ip dhcp binding *` on R1, `clear mac address-table dynamic` on SW1, renew
PC1.

### Task 3 — DHCP snooping

Add the snooping lines from the final config **without** `no ip dhcp snooping information option` first, trust
Gi0/0, set rate limits. Renew PC1 → **no lease**. On R1 `debug ip dhcp server packet` shows `inconsistent relay
information`. Explanation: the switch inserts option 82 with giaddr 0.0.0.0, and an IOS DHCP server rejects it. Fix
with `no ip dhcp snooping information option` on SW1 (or `ip dhcp relay information trust-all` on R1). Then
re-run `rogue-dhcp` and `starve`: PC1 gets its lease from R1 only; `show ip dhcp snooping statistics` counts dropped
packets; the starvation port exceeds 15 pps and goes **err-disabled** (`%DHCP_SNOOPING-4-…`, `show interfaces status
err-disabled`).

### Task 4 — Dynamic ARP Inspection and the static printer

Enable `ip arp inspection vlan 10` and trust Gi0/0. Test: PC2 (static, no DHCP binding) can no longer reach R1 —
`show ip arp inspection statistics vlan 10` shows drops and the log shows `%SW_DAI-4-DHCP_SNOOPING_DENY … 10.10.10.30`.
Add the static binding `ip source binding <PC2-MAC> vlan 10 10.10.10.30 interface Gi0/2` (DAI uses static bindings
too). PC2 works again. Run `arp-mitm`: PC1's gateway MAC stays correct; DAI logs `Invalid ARPs` from Gi0/3.

### Task 5 — Port security, IP Source Guard, BPDU Guard

Apply the remaining interface lines. Run `macflood`: on Gi0/3 the third MAC causes a **violation** → the port shuts
down (`violation shutdown`, err-disabled, auto-recovers after 120 s). On KALI1 change its IP to PC1's address
(`sudo ip addr replace 10.10.10.55/24 dev eth0`) after the port recovers: **IP Source Guard** drops its traffic
(`show ip verify source`) because the port has no binding for that address. Revert KALI1 to 10.10.10.66.

### Task 6 — Faults

Run the troubleshooting scenarios in section 11.

## 9. Verification

| Check | Command | Expected |
|---|---|---|
| Snooping enabled | `show ip dhcp snooping` | VLAN 10 enabled, Gi0/0 trusted, rate 15 on access ports, option 82 insertion disabled |
| Bindings | `show ip dhcp snooping binding` | PC1 MAC/IP on Gi0/1 |
| Static binding | `show ip source binding static` | PC2 on Gi0/2 |
| DAI | `show ip arp inspection statistics vlan 10` | Drops during `arp-mitm`; PC1/PC2 forwarded |
| Port security | `show port-security interface Gi0/3` | Violation count > 0 after `macflood` |
| IPSG | `show ip verify source` | Filter type ip on Gi0/1–3 with the bound addresses |
| Err-disable | `show interfaces status err-disabled`, `show errdisable recovery` | Ports and recovery timer |

### Success criteria (measurable)

- [ ] All 4 attacks succeed against the initial config (evidence for each).
- [ ] With the final config, all 4 attacks fail: PC1 keeps R1's lease and R1's real gateway MAC; CAM table stays below
      10 entries; KALI1 sees no PC1–R1 unicast.
- [ ] PC2 (static) reaches R1 with DAI and IPSG enabled.
- [ ] All 4 faults in section 11 diagnosed with the named command.

## 10. Expected Output

Representative output:

```text
SW1# show ip dhcp snooping
Switch DHCP snooping is enabled
DHCP snooping is configured on following VLANs:
10
Insertion of option 82 is disabled
Interface                  Trusted    Allow option    Rate limit (pps)
-----------------------    -------    ------------    ----------------
GigabitEthernet0/0         yes        yes             unlimited
GigabitEthernet0/1         no         no              15
GigabitEthernet0/2         no         no              15
GigabitEthernet0/3         no         no              15

SW1# show ip dhcp snooping binding
MacAddress          IpAddress        Lease(sec)  Type           VLAN  Interface
------------------  ---------------  ----------  -------------  ----  --------------------
52:54:00:11:22:01   10.10.10.51      7184        dhcp-snooping   10    GigabitEthernet0/1

SW1# show ip arp inspection statistics vlan 10
 Vlan      Forwarded        Dropped     DHCP Drops      ACL Drops
 ----      ---------        -------     ----------      ---------
   10            118             64             64              0

%SW_DAI-4-DHCP_SNOOPING_DENY: 1 Invalid ARPs (Res) on Gi0/3, vlan 10.([5254.0011.2266/10.10.10.1/5254.0011.2201/10.10.10.51/...])
%PM-4-ERR_DISABLE: psecure-violation error detected on Gi0/3, putting Gi0/3 in err-disable state
```

## 11. Troubleshooting Scenarios

| # | Injected fault | Symptom |
|---|---|---|
| F1 | `no ip dhcp snooping trust` on Gi0/0 | No client gets a lease |
| F2 | Remove `no ip dhcp snooping information option` | No client gets a lease; R1 debug shows relay-information errors |
| F3 | Remove the static `ip source binding` for PC2 | Printer unreachable; everything else fine |
| F4 | Set `switchport port-security maximum 1` on Gi0/1 and connect a VM with two MACs (e.g. a bridge/VM inside PC1) | PC1 port drops traffic or shuts down intermittently |

<details><summary>Answer key</summary>

**F1** — `show ip dhcp snooping` lists Gi0/0 as untrusted; `show ip dhcp snooping statistics` shows server messages
dropped on an untrusted port. The legitimate server's Offers are treated like a rogue's. Fix: trust the uplink.

**F2** — Option 82 inserted by the switch with giaddr 0; IOS DHCP server rejects it. Fix: disable insertion on SW1 or
`ip dhcp relay information trust-all` on R1. Lesson: a security feature's defaults must match the design (relay vs
local server).

**F3** — DAI and IPSG accept only addresses in the binding table; static hosts have none. `show ip arp inspection
statistics` (DHCP Drops) and `%SW_DAI-4-DHCP_SNOOPING_DENY … 10.10.10.30`. Fix: static binding or ARP ACL
(`arp access-list` + `ip arp inspection filter`). Lesson: inventory static devices before enabling DAI.

**F4** — `show port-security interface Gi0/1` shows violations and the last source MAC from the nested VM/bridge.
Fix: set the maximum to the real number of MACs (PC + IP phone = 2, or more for hypervisors) — port security must be
sized per port role.

</details>

## 12. Final Solution

SW1 ([configs/final/SW1.cfg](configs/final/SW1.cfg)) runs DHCP snooping on VLAN 10 with the R1 uplink trusted,
option 82 insertion disabled and 15 pps limits; DAI with source/destination MAC validation; a static binding for the
printer; port security sized per port; IP Source Guard; BPDU Guard and automatic err-disable recovery. All four attacks
from KALI1 fail and are logged.

## 13. Lessons Learned

- Layer-2 attacks need no exploit: ARP, DHCP and CAM tables trust whatever arrives on a port.
- DHCP snooping is the foundation — DAI and IP Source Guard rely on its binding table.
- Security features have operational side effects (option 82, static hosts, multi-MAC ports): plan and test them.
- An attacker on a switched network needs ARP poisoning or MAC flooding to sniff others — these defences remove both.

## 14. Cleanup and Reset

1. KALI1: stop any running attack (Ctrl+C), `sudo sysctl -w net.ipv4.ip_forward=0`, set the address back to
   10.10.10.66.
2. SW1: reload with [configs/initial/SW1.cfg](configs/initial/SW1.cfg) to repeat, or `write erase` + `reload`.
3. R1: `clear ip dhcp binding *`; or delete the emulator project.
