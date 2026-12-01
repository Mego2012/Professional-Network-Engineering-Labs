# TS-NET-008 — OSPF neighbor flaps between EXSTART and DOWN after WAN change

| Item | Value |
|---|---|
| Domain | Routing |
| Difficulty | Intermediate |
| Devices | R1 (HQ), R2 (Branch 1) — IOSv |
| Related module | [ENCOR 03 — OSPF Advanced](../../../ccnp-enterprise/encor/03-ospf-advanced/) |
| Validation status | Static review — not executed on an emulator |

## Scenario

```mermaid
flowchart LR
    R1["R1<br/>RID 10.0.0.1<br/>Gi0/0 MTU 1500"]
    R2["R2<br/>RID 10.0.0.2<br/>Gi0/0 ip mtu ???"]
    R1 -- "Metro-Ethernet circuit<br/>10.255.0.0/30, area 0" --- R2
    R1 --- L0["10.0.10.0/24"]
    R2 --- L1["10.1.10.0/24"]
```

> **Change CHG-881 (last night):** "Prepare R2 for future GRE/IPsec overlay — set
> lower IP MTU on WAN interface." **Ticket #6141 (this morning):** "Branch 1 lost
> all access to HQ applications."

## Symptoms

| Works | Does not work |
|---|---|
| Ping across the /30 with default (100-byte) packets | No OSPF routes in either direction |
| Hellos are received — each router lists the other as neighbor | Neighbor state stuck in `EXSTART`/`EXCHANGE`, then `DOWN` with "Too many retransmissions" |
| | `ping 10.255.0.1 size 1500 df-bit` from R2 fails locally |

A neighbor that is **seen** but never reaches FULL means hello parameters match (so
2-WAY is reached) but the database exchange fails. MTU is the classic cause.

## Diagnostic Commands

**1. Neighbor state.**

```text
R1# show ip ospf neighbor
Neighbor ID     Pri   State           Dead Time   Address         Interface
10.0.0.2          1   EXSTART/DR      00:00:37    10.255.0.2      GigabitEthernet0/0

R2# show ip ospf neighbor
Neighbor ID     Pri   State           Dead Time   Address         Interface
10.0.0.1          1   EXCHANGE/BDR    00:00:33    10.255.0.1      GigabitEthernet0/0
```

**2. Log messages after several minutes.**

```text
%OSPF-5-ADJCHG: Process 1, Nbr 10.0.0.2 on GigabitEthernet0/0 from EXSTART to DOWN, Neighbor Down: Too many retransmissions
%OSPF-5-ADJCHG: Process 1, Nbr 10.0.0.2 on GigabitEthernet0/0 from DOWN to INIT, Received Hello
```

**3. Debug the adjacency on the router with the smaller MTU.**

```text
R2# debug ip ospf adj
OSPF-1 ADJ   Gi0/0: Rcv DBD from 10.0.0.1 seq 0x1A2B flag 0x7 len 32  mtu 1500 state EXSTART
OSPF-1 ADJ   Gi0/0: Nbr 10.0.0.1 has larger interface MTU
R2# undebug all
```

**4. Compare the MTUs.**

```text
R1# show ip interface GigabitEthernet0/0 | include MTU
  MTU is 1500 bytes

R2# show ip interface GigabitEthernet0/0 | include MTU
  MTU is 1400 bytes

R2# show running-config interface GigabitEthernet0/0
interface GigabitEthernet0/0
 description Metro-E to R1 Gi0/0
 ip address 10.255.0.2 255.255.255.252
 ip mtu 1400
```

## Root Cause Analysis

Database Description (DBD) packets carry the sender's interface MTU. RFC 2328
§10.6 requires a router to reject a DBD whose MTU is larger than what it can
receive. R2 (1400) rejects every DBD from R1 (1500); R1 keeps retransmitting until
the retransmission limit tears the adjacency down, and the cycle repeats. Without a
full LSDB exchange no SPF result includes the remote LANs.

**Root cause:** `ip mtu 1400` was added to R2 Gi0/0 by CHG-881 while R1 remained
at 1500. The lower MTU belongs on the future tunnel interface, not on the physical
underlay.

## Correction

On R2 (see [`fixed/R2.cfg`](fixed/R2.cfg); broken in [`broken/R2.cfg`](broken/R2.cfg)):

```diff
 interface GigabitEthernet0/0
  description Metro-E to R1 Gi0/0
  ip address 10.255.0.2 255.255.255.252
- ip mtu 1400
```

`ip ospf mtu-ignore` on both sides would also bring the neighbor FULL, but it
hides a real mismatch: large packets (e.g. big LSUs or 1500-byte data with DF set)
would still be dropped. Fix the MTU; use `mtu-ignore` only when the provider
genuinely forces asymmetric MTUs and you understand the consequences.

## Verification

```text
R2# show ip ospf neighbor
Neighbor ID     Pri   State           Dead Time   Address         Interface
10.0.0.1          1   FULL/BDR        00:00:38    10.255.0.1      GigabitEthernet0/0

R2# show ip route ospf | include 10.0.10
O        10.0.10.0/24 [110/2] via 10.255.0.1, 00:00:12, GigabitEthernet0/0

R2# ping 10.255.0.1 size 1500 df-bit
Type escape sequence to abort.
Sending 5, 1500-byte ICMP Echos to 10.255.0.1, timeout is 2 seconds:
Packet sent with the DF bit set
!!!!!
```

## Lessons Learned

- EXSTART/EXCHANGE stuck = MTU (or duplicate router ID) until proven otherwise.
- MTU changes are *link* changes: apply them to both ends in the same change.
- Lower MTU and `ip tcp adjust-mss` on tunnel interfaces, not the transport.
- Add a 1500-byte DF ping to WAN acceptance tests.
