# Lab 10-04 — OSPF Router ID: Selection Rules, Duplicate IDs and an IPv6-Only Router

| Item | Value |
|---|---|
| Lab ID | `ccna-lab-10-04-ospf-router-id-conflicts` |
| Track / Module | CCNA — [10 OSPF](../../README.md) |
| Level | 3 Advanced |
| Difficulty | Advanced |
| Estimated time | 135 minutes |
| Platforms | GNS3, EVE-NG, CML (5 nodes: fits CML-Free), Packet Tracer partially |
| Requirements | 5 x Cisco IOSv 15.9 (CML licence or own images; CML-Free uses IOL) or free Packet Tracer — details in section 3 |
| Exam mapping | CCNA 200-301 v1.1 — 3.4.a, 3.4.d |
| Validation status | Static review — not executed on an emulator; all output is representative |

## 1. Objective

- Predict the OSPF router ID of each router from the selection order: `router-id` command, then the highest loopback address, then the highest address of an active interface.
- Prove that the router ID is chosen once, when the process starts, and only changes after `clear ip ospf process` or a reload.
- Reproduce a duplicate router ID between **neighbors** (no adjacency) and between **non-neighbors** in the same area (LSA flood war) and tell the two apart from their symptoms.
- Start OSPFv3 on a router that has no IPv4 address and fix the missing router ID.
- Write and roll out a router-ID standard with a maintenance-window procedure, and verify it from the link-state database.

## 2. Scenario

After a merger, five routers in one OSPF area were configured by three different teams. Two incidents are open:
a new link between two routers "never comes up", and a remote site's routes "flap every few seconds" although no
link is unstable. The architecture team suspects router IDs and wants a standard (router ID = Loopback0 =
10.0.0.n, set explicitly) — but also wants proof of what is happening today before anything is changed.

## 3. Required Devices

| Device | Role | GNS3 / EVE-NG / CML image | Packet Tracer model | Qty |
|---|---|---|---|---|
| R1 | Two loopbacks | Cisco IOSv 15.9 | ISR 4331 | 1 |
| R2 | No loopback at first, one shut interface | Cisco IOSv 15.9 | ISR 4331 | 1 |
| R3 | Manual router ID | Cisco IOSv 15.9 | ISR 4331 | 1 |
| R4 | OSPFv2 and OSPFv3 | Cisco IOSv 15.9 | ISR 4331 | 1 |
| R5 | IPv6-only, OSPFv3 | Cisco IOSv 15.9 | ISR 4331 | 1 |

**Requirements and licensing** (also in `lab.yaml`):

- Cisco IOSv 15.9 x5 — licensed Cisco images included with CML; CML-Free substitutes IOL. 5 nodes fit CML-Free.
- Packet Tracer 8.x (free) can do Tasks 1–3 and 5; log messages and the non-adjacent duplicate behaviour of Task 4 may differ from IOS.

## 4. Topology

```mermaid
flowchart LR
    R1["R1<br/>Lo0 10.0.0.1<br/>Lo1 172.16.0.1"] -- "Gi0/0 .1 — .2 Gi0/0<br/>10.255.12.0/30" --- R2["R2<br/>(Lo0 10.0.0.2 added later)<br/>Gi0/2 192.168.99.2 shut"]
    R2 -- "Gi0/1 .1 — .2 Gi0/0<br/>10.255.23.0/30" --- R3["R3<br/>Lo0 10.0.0.3<br/>router-id 10.0.0.3"]
    R3 -- "Gi0/1 .1 — .2 Gi0/0<br/>10.255.34.0/30" --- R4["R4<br/>Lo0 10.0.0.4<br/>2001:db8::4"]
    R4 -- "Gi0/1 — Gi0/0<br/>2001:db8:ffff:45::/64<br/>OSPFv3 only" --- R5["R5<br/>IPv6 only<br/>Lo0 2001:db8::5"]
```

All OSPFv2 links are point-to-point network type in area 0; OSPFv3 runs between R4 and R5 in area 0.

## 5. IP Addressing Table

| Device | Interface | IPv4 | IPv6 | Notes |
|---|---|---|---|---|
| R1 | Lo0 | 10.0.0.1/32 | — | Standard RID address |
| R1 | Lo1 | 172.16.0.1/32 | — | Higher than Lo0 |
| R1 | Gi0/0 | 10.255.12.1/30 | — | To R2 |
| R2 | Gi0/0 | 10.255.12.2/30 | — | To R1 |
| R2 | Gi0/1 | 10.255.23.1/30 | — | To R3 |
| R2 | Gi0/2 | 192.168.99.2/24 | — | Administratively down |
| R2 | Lo0 | 10.0.0.2/32 (Task 2) | — | Added during the lab |
| R3 | Lo0 | 10.0.0.3/32 | — | `router-id 10.0.0.3` |
| R3 | Gi0/0 / Gi0/1 | 10.255.23.2/30 / 10.255.34.1/30 | — | |
| R4 | Lo0 | 10.0.0.4/32 | 2001:db8::4/128 | |
| R4 | Gi0/0 | 10.255.34.2/30 | — | To R3 |
| R4 | Gi0/1 | — | 2001:db8:ffff:45::4/64 | To R5 |
| R5 | Lo0 | — | 2001:db8::5/128 | No IPv4 anywhere |
| R5 | Gi0/0 | — | 2001:db8:ffff:45::5/64 | To R4 |

## 6. VLAN Table

Not applicable — all links are routed point-to-point; this lab has no Layer 2 segmentation.

## 7. Configuration Files

| Device | Initial (no standard) | Final solution |
|---|---|---|
| R1 | [configs/initial/R1.cfg](configs/initial/R1.cfg) | [configs/final/R1.cfg](configs/final/R1.cfg) |
| R2 | [configs/initial/R2.cfg](configs/initial/R2.cfg) | [configs/final/R2.cfg](configs/final/R2.cfg) |
| R3 | [configs/initial/R3.cfg](configs/initial/R3.cfg) | [configs/final/R3.cfg](configs/final/R3.cfg) |
| R4 | [configs/initial/R4.cfg](configs/initial/R4.cfg) | [configs/final/R4.cfg](configs/final/R4.cfg) |
| R5 | [configs/initial/R5.cfg](configs/initial/R5.cfg) | [configs/final/R5.cfg](configs/final/R5.cfg) |

Machine-readable topology: [lab.yaml](lab.yaml).

## 8. Implementation Steps

**Task 1 — Predict, then read, every router ID**

Before starting the routers, read the initial configs and write down the router ID each router will choose for
OSPFv2 (and for OSPFv3 on R4 and R5), with the rule that decides it. Then load the configs and check:

```text
R1# show ip protocols | include Router ID
R2# show ip ospf | include Router ID
R4# show ipv6 ospf | include Router ID
R1# show ip ospf neighbor
```

Points to explain: R1 does not use Loopback0; R2 does not use 192.168.99.2; R4 uses a loopback that is *lower*
than its physical address. If R2 chose an address you did not expect, check whether its interfaces were up when
the process started — the router ID is picked at that moment, which is one more reason to set it explicitly.

**Task 2 — The router ID is sticky**

On R2 add the standard loopback, then look at the router ID again:

```text
R2(config)# interface Loopback0
R2(config-if)# ip address 10.0.0.2 255.255.255.255
R2(config-if)# ip ospf 1 area 0
R2# show ip ospf | include Router ID
```

It has not changed. Configure the standard explicitly and see what IOS tells you:

```text
R2(config)# router ospf 1
R2(config-router)# router-id 10.0.0.2
% OSPF: Reload or use "clear ip ospf process" command, for this to take effect
R2# clear ip ospf process
Reset ALL OSPF processes? [no]: yes
```

Watch R1 and R3: both adjacencies drop and come back, and `show ip ospf neighbor` now lists *Neighbor ID*
10.0.0.2. `show ip ospf database` still contains the old router LSA from 10.255.23.1 until it is flushed or ages
out — note how long it remains. Changing a router ID is disruptive: plan it in a maintenance window.

**Task 3 — Duplicate router ID between neighbors**

Simulate a copy-and-paste error on R3:

```text
R3(config)# router ospf 1
R3(config-router)# router-id 10.0.0.2
R3# clear ip ospf process
```

Record the symptoms on R2 and R3: the adjacency does not form, `show ip ospf neighbor` is empty on that link,
and the log shows a duplicate-router-ID message naming the interface. Also check R4: what happened to its routes
toward R1 and R2? Fix with `router-id 10.0.0.3` and `clear ip ospf process` on R3.

**Task 4 — Duplicate router ID between non-neighbors (flood war)**

R1 and R4 are not neighbors. Apply the standard on R1 (`router-id 10.0.0.1`, `clear ip ospf process`), then give
R4 the same ID by mistake:

```text
R4(config)# router ospf 1
R4(config-router)# router-id 10.0.0.1
R4# clear ip ospf process
```

All adjacencies come up, so the fault is harder to see. Investigate on R2 and R3:

```text
R2# show ip ospf database router 10.0.0.1
R2# show ip route ospf
R2# show ip ospf statistics
R1# show logging | include OSPF
```

Repeat `show ip ospf database router 10.0.0.1` a few times. Each copy of the router LSA describes a **different**
router (R1's links, then R4's links), and the sequence number keeps rising because R1 and R4 each see "their" LSA
coming back with someone else's content and re-originate it. Routes to 172.16.0.1 and 10.0.0.4 appear and
disappear, and the SPF counters grow. Depending on the IOS release, the routers log a flood-war or a
duplicate-router-ID-in-area message. Fix with `router-id 10.0.0.4` on R4 and clear the process.

**Task 5 — OSPFv3 on an IPv6-only router**

R5 has no IPv4 address, so there is nothing to borrow a 32-bit ID from:

```text
R5# show ipv6 ospf
R5# show logging | include OSPFv3
R4# show ipv6 ospf neighbor
```

The process does not start and R4 has no OSPFv3 neighbor. The router ID is a 32-bit number written like an IPv4
address; it does not need to be an address configured on the router:

```text
R5(config)# ipv6 router ospf 1
R5(config-rtr)# router-id 10.0.0.5
```

Verify the adjacency and that R4 learns 2001:db8::5/128 (`show ipv6 route ospf`).

**Task 6 — Roll out the standard**

Write a one-page standard: router ID = Loopback0 address = 10.0.0.n, always set with `router-id` (OSPFv2 and
OSPFv3), registered in the IPAM, changed only in a maintenance window with `clear ip ospf process` on one router at
a time. Apply it to every router (R4: also `router-id 10.0.0.4` under `ipv6 router ospf 1`). Acceptance check: on
any router, `show ip ospf database` lists exactly the advertising routers 10.0.0.1–10.0.0.4 and no stale IDs, and
`show ipv6 ospf database` on R4 lists 10.0.0.4 and 10.0.0.5.

## 9. Verification

| Command | Where | What it proves |
|---|---|---|
| `show ip protocols \| include Router ID` | all OSPFv2 routers | The router ID in use and whether it matches the prediction/standard |
| `show ip ospf neighbor` | R2, R3 | Neighbor IDs equal the standard; adjacency between R2 and R3 restored |
| `show ip ospf database` | any | One router LSA per router, IDs 10.0.0.1–10.0.0.4, no stale entries |
| `show ip ospf database router 10.0.0.1` | R2 | A single, stable LSA describing R1's links; sequence number no longer racing |
| `show ip ospf statistics` | R2 | SPF runs stop increasing once the duplicate is removed |
| `show ipv6 ospf \| include Router ID` | R4, R5 | OSPFv3 router IDs 10.0.0.4 and 10.0.0.5 |
| `show ipv6 ospf neighbor` | R4 | FULL with 10.0.0.5 |
| `show ipv6 route ospf` | R4 | 2001:db8::5/128 learned from R5 |

## 10. Expected Output

Representative output; addresses in the first block depend on interface state at process start.

Task 1 predictions and results:

| Router | OSPFv2 router ID | Rule |
|---|---|---|
| R1 | 172.16.0.1 | highest loopback (Lo1 > Lo0) |
| R2 | 10.255.23.1 | no loopback: highest **active** interface (Gi0/2 is shut) |
| R3 | 10.0.0.3 | `router-id` command |
| R4 | 10.0.0.4 | a loopback beats any physical interface, even a higher one |
| R5 | none | no IPv4 address: OSPFv3 cannot choose an ID |

```text
R2(config-router)# router-id 10.0.0.2
% OSPF: Reload or use "clear ip ospf process" command, for this to take effect
```

Task 3 (adjacent duplicate):

```text
%OSPF-4-DUP_RTRID_NBR: OSPF detected duplicate router-id 10.0.0.2 from 10.255.23.2 on interface GigabitEthernet0/1
```

Task 4 (non-adjacent duplicate) — the sequence number of the same LSA increases quickly:

```text
R2# show ip ospf database router 10.0.0.1 | include Seq|Advertising|Link ID
  Advertising Router: 10.0.0.1
  LS Seq Number: 800000A3
    Link connected to: another Router (point-to-point)
     (Link ID) Neighboring Router ID: 10.0.0.3
R2# show ip ospf database router 10.0.0.1 | include Seq|Advertising|Link ID
  Advertising Router: 10.0.0.1
  LS Seq Number: 800000A7
    Link connected to: another Router (point-to-point)
     (Link ID) Neighboring Router ID: 10.0.0.2
```

Task 5:

```text
%OSPFv3-4-NORTRID: Process OSPFv3-1-IPv6 could not pick a router-id, please configure manually
```

After the standard is applied:

```text
R3# show ip ospf database

            OSPF Router with ID (10.0.0.3) (Process ID 1)

                Router Link States (Area 0)

Link ID         ADV Router      Age         Seq#       Checksum Link count
10.0.0.1        10.0.0.1        112         0x80000004 0x00A1B2 4
10.0.0.2        10.0.0.2        110         0x80000005 0x003C4D 5
10.0.0.3        10.0.0.3        108         0x80000006 0x00D5E6 5
10.0.0.4        10.0.0.4        105         0x80000003 0x007F80 3
```

## 11. Troubleshooting Scenarios

**Fault A — Adjacent duplicate router ID**

- *Break it:* Task 3 (`router-id 10.0.0.2` on R3, clear the process).
- *Symptoms:* the R2–R3 link never reaches FULL; R4 loses every route behind R2; `DUP_RTRID_NBR` messages.
- *Diagnose:* `show ip ospf neighbor` (empty on that link), `show ip ospf | include Router ID` on both ends, `show logging`.
- *Root cause:* OSPF refuses an adjacency with a neighbor whose router ID equals its own.
- *Fix:* unique `router-id`, `clear ip ospf process`.

**Fault B — Non-adjacent duplicate router ID**

- *Break it:* Task 4 (R4 with R1's router ID).
- *Symptoms:* adjacencies are FULL everywhere, but routes flap, the CPU works on constant SPF runs, and the LSA for one ID keeps changing content and sequence number.
- *Diagnose:* repeated `show ip ospf database router <id>`, `show ip ospf statistics`, logs on the two offenders.
- *Root cause:* two routers originate the same router LSA; each flushes or overwrites the other's version.
- *Fix:* unique `router-id`, `clear ip ospf process` on the router that was wrong.

**Fault C — Router ID changed but never applied**

- *Break it:* on R1 change `router-id 10.0.0.1` to `router-id 10.0.0.11` and do **not** clear the process.
- *Symptoms:* the configuration and the IPAM say 10.0.0.11, but neighbors and the database still show 10.0.0.1; the change suddenly "happens" at the next reload, during an unrelated maintenance.
- *Diagnose:* compare `show running-config | section router ospf` with `show ip ospf | include Router ID`.
- *Root cause:* the router ID is only re-evaluated when the process restarts.
- *Fix:* restore `router-id 10.0.0.1`, or complete the change in a maintenance window with `clear ip ospf process`.

## 12. Final Solution

Every router has Loopback0 = 10.0.0.n and the same value configured explicitly with `router-id` (OSPFv2 on R1–R4,
OSPFv3 on R4 and R5). R5 runs OSPFv3 without any IPv4 address thanks to its manual router ID. The link-state
database contains exactly one router LSA per router. Configs: [R1](configs/final/R1.cfg) ·
[R2](configs/final/R2.cfg) · [R3](configs/final/R3.cfg) · [R4](configs/final/R4.cfg) · [R5](configs/final/R5.cfg).

## 13. Lessons Learned

- Router-ID order: `router-id` command, highest loopback, highest active interface — evaluated once, when the process starts.
- A new loopback or a new `router-id` command does nothing until `clear ip ospf process` or a reload; the change resets every adjacency on that router.
- Duplicate IDs between neighbors stop the adjacency (easy to see); duplicates elsewhere in the area cause LSA wars and route flapping (hard to see).
- OSPFv3 still uses a 32-bit router ID; an IPv6-only router must have one configured.
- A router-ID standard (explicit, unique, documented, tied to Loopback0) prevents all of the above.

> **ملاحظة:** يُختار معرّف الموجّه (Router ID) مرة واحدة عند بدء عملية OSPF، ولا يتغير إلا بعد clear ip ospf process أو إعادة التشغيل.

### References

- RFC 2328 — OSPF Version 2 (Router ID): <https://www.rfc-editor.org/rfc/rfc2328>
- RFC 5340 — OSPF for IPv6: <https://www.rfc-editor.org/rfc/rfc5340>
- Cisco — OSPF Configuration Guide: <https://www.cisco.com/c/en/us/td/docs/ios-xml/ios/iproute_ospf/configuration/15-mt/iro-15-mt-book.html>

## 14. Cleanup and Reset

1. **Undo faults** and make sure every router has its standard router ID; run `clear ip ospf process` where you changed it.
2. **Reset the routers:** `write erase` and `reload` (answer `no` to *Save?*), then paste [configs/initial](configs/initial/)
   to repeat the prediction exercise.
3. **Emulator project.** GNS3: delete the project or rebuild it with
   `python3 tools/gns3_lab.py build <lab-dir> --server http://<gns3>:80 --replace --push-configs --configs initial`.
   CML: stop, wipe and delete the lab. Packet Tracer: close without saving.
