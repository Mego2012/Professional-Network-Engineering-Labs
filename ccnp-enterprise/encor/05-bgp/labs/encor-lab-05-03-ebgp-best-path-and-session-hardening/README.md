# Lab 05-03 — eBGP Best-Path Selection Step by Step and Neighbor Session Hardening

**Scope:** Exam — ENCOR 350-401 v1.2 (3.2.c eBGP between directly connected neighbors: best-path algorithm and neighbor relationships); ENARSI 300-410 v1.1 1.11.b, 1.11.c, 1.11.e.

| Item | Value |
|---|---|
| Lab ID | `encor-lab-05-03-ebgp-best-path-and-session-hardening` |
| Track / Module | CCNP ENCOR — [05 BGP](../../README.md) |
| Level | 2 Intermediate |
| Difficulty | Advanced |
| Estimated time | 105 minutes |
| Platforms | GNS3, EVE-NG, CML |
| Requirements | IOSv 15.9 (CML reference image; CML-Free uses IOL-XE). 4 nodes — fits CML-Free |
| Exam mapping | ENCOR 350-401 v1.2 — 3.2.c; ENARSI 300-410 v1.1 — 1.11.b, 1.11.c, 1.11.e |
| Validation status | Static review — configurations checked by `tools/lint_configs.py`, not executed on an emulator |

## 1. Objective

- Change one attribute at a time and prove which step of the best-path algorithm decided: weight → local preference → locally originated → AS-path length → origin → MED → eBGP over iBGP → IGP metric → oldest eBGP path → lowest router ID.
- Explain which attributes influence **outbound** traffic (weight, local preference) and which influence **inbound** traffic (AS-path prepend, MED).
- Show that MED is compared only between paths from the same neighbouring AS unless `bgp always-compare-med` is configured.
- Harden eBGP sessions: TCP MD5 authentication, GTSM (`ttl-security hops 1`), timers, `maximum-prefix`, and apply policy changes with route refresh instead of a hard reset.

## 2. Scenario

The dual-homed company from Lab 05-02 now has a traffic policy:

- Traffic **to** the SaaS network 192.0.2.0/24 must leave through ISP2, which has a direct peering with the SaaS provider and a better SLA.
- Traffic **from** the Internet to 203.0.113.0/24 should arrive through ISP1, whose link is larger.
- The providers require MD5 on the sessions, and the security team requires GTSM and a prefix limit.

Before writing the final policy, the architects want proof — on the lab routers — of how each attribute affects the decision.

## 3. Required Devices

| Device | Role | Image | Qty |
|---|---|---|---|
| R1 | Enterprise edge, AS 65001 | IOSv 15.9(3)M | 1 |
| ISP1 | Provider, AS 64500 | IOSv 15.9(3)M | 1 |
| ISP2 | Provider, AS 64501 | IOSv 15.9(3)M | 1 |
| ISP3 | Content network, AS 64502 | IOSv 15.9(3)M | 1 |

## 4. Topology

```mermaid
flowchart LR
    R1["R1 AS 65001<br/>203.0.113.0/24"] -- "Gi0/0 — Gi0/0<br/>198.51.100.0/30<br/>(preferred inbound)" --- ISP1["ISP1 AS 64500"]
    R1 -- "Gi0/1 — Gi0/0<br/>198.51.100.4/30<br/>(LP 150 for SaaS, prepend x2 out)" --- ISP2["ISP2 AS 64501"]
    ISP1 -- "Gi0/1 — Gi0/0<br/>198.51.100.8/30" --- ISP3["ISP3 AS 64502<br/>192.0.2.0/24 SaaS"]
    ISP2 -- "Gi0/1 — Gi0/1<br/>198.51.100.12/30" --- ISP3
```

## 5. IP Addressing Table

Identical to [Lab 05-02](../encor-lab-05-02-ebgp-direct-neighbors-basics/README.md#5-ip-addressing-table):

| Device | Interface | IPv4 |
|---|---|---|
| R1 | Gi0/0 / Gi0/1 / Lo0 / Lo1 | 198.51.100.2/30, 198.51.100.6/30, 10.0.0.1/32, 203.0.113.1/25 |
| ISP1 | Gi0/0 / Gi0/1 / Lo0 / Lo1 | 198.51.100.1/30, 198.51.100.9/30, 10.255.255.1/32, 100.64.1.1/24 |
| ISP2 | Gi0/0 / Gi0/1 / Lo0 / Lo1 | 198.51.100.5/30, 198.51.100.13/30, 10.255.255.2/32, 100.64.2.1/24 |
| ISP3 | Gi0/0 / Gi0/1 / Lo0 / Lo1 | 198.51.100.10/30, 198.51.100.14/30, 10.255.255.3/32, 192.0.2.1/24 |

## 6. VLAN Table

Not applicable — routed links only.

## 7. Configuration Files

| Device | Final solution |
|---|---|
| R1 | [configs/final/R1.cfg](configs/final/R1.cfg) |
| ISP1 | [configs/final/ISP1.cfg](configs/final/ISP1.cfg) |
| ISP2 | [configs/final/ISP2.cfg](configs/final/ISP2.cfg) |
| ISP3 | [configs/final/ISP3.cfg](configs/final/ISP3.cfg) |

Start from the Lab 05-02 final configs. The attribute experiments in Tasks 2–6 are temporary; the final configs contain only the policy of Task 7 and the hardening of Task 8.

## 8. Implementation Steps

For every experiment record on R1: `show ip bgp 192.0.2.0` (which path is `best`), `traceroute 192.0.2.1 source Loopback1` (hop 1), and the attribute that decided.
Apply inbound changes with `clear ip bgp <neighbor> soft in` and outbound ones with `clear ip bgp <neighbor> soft out` — never a hard reset.

**Task 1 — Baseline**

Both paths to 192.0.2.0/24 tie on every attribute; R1 picks one by the oldest-path / lowest-router-ID tie-breakers (Lab 05-02). Note which.

**Task 2 — Weight (local to R1 only)**

```text
route-map RM-W permit 10
 match ip address prefix-list PL-SAAS
 set weight 200
route-map RM-W permit 20
ip prefix-list PL-SAAS seq 5 permit 192.0.2.0/24
router bgp 65001
 address-family ipv4
  neighbor 198.51.100.5 route-map RM-W in
```

Path via ISP2 wins at step 1 (weight 200 vs 0). Remove the route-map from the neighbour and soft-clear. Weight is Cisco-specific and never leaves the router.

**Task 3 — Local preference**

Create `RM-ISP2-IN` from the final config (LP 150 for PL-SAAS, permit everything else) and apply it inbound from ISP2. The path via ISP2 wins at step 2. In a network with
several edge routers this would be the right tool, because local preference is carried by iBGP to every router in the AS. Keep it — it is part of the final policy.

**Task 4 — AS-path length (temporarily remove RM-ISP2-IN)**

On ISP1, prepend on the way to R1 for the SaaS prefix:

```text
ip prefix-list PL-SAAS seq 5 permit 192.0.2.0/24
route-map RM-TO-R1 permit 10
 match ip address prefix-list PL-SAAS
 set as-path prepend 64500 64500
route-map RM-TO-R1 permit 20
router bgp 64500
 address-family ipv4
  neighbor 198.51.100.2 route-map RM-TO-R1 out
```

R1 sees `64500 64500 64500 64502` vs `64501 64502` and chooses ISP2 at step 4. Remove the route-map on ISP1.

**Task 5 — Origin**

On ISP2 `route-map RM-TO-R1 permit 10` with `set origin incomplete` for PL-SAAS (plus `permit 20`), applied outbound to R1. R1 now prefers ISP1 (`i` beats `?`). Remove it.

**Task 6 — MED across different neighbouring ASes**

On ISP1 set `set metric 50` and on ISP2 `set metric 10` for PL-SAAS outbound to R1. R1 does **not** use MED to choose, because the paths come from different ASes
(64500 vs 64501) — the decision falls to the later tie-breakers. Add `bgp always-compare-med` under `router bgp 65001`, soft-clear, and ISP2 (MED 10) wins. Remove
`bgp always-compare-med` and the ISP route-maps: comparing MEDs from different providers is rarely meaningful.

**Task 7 — Final policy (R1)**

Re-apply `neighbor 198.51.100.5 route-map RM-ISP2-IN in` (outbound traffic to SaaS via ISP2) and add inbound-traffic engineering:

```text
route-map RM-ISP2-OUT permit 10
 match ip address prefix-list PL-OWN-PREFIX
 set as-path prepend 65001 65001
router bgp 65001
 address-family ipv4
  neighbor 198.51.100.5 route-map RM-ISP2-OUT out
```

On ISP3 `show ip bgp 203.0.113.0`: the path via ISP1 (`64500 65001`) beats the path via ISP2 (`64501 65001 65001 65001`). The prefix-list and route-map work together:
the prefix-list filters, the route-map changes attributes.

**Task 8 — Harden the sessions (R1 and ISP1/ISP2, both ends)**

```text
router bgp 65001
 neighbor 198.51.100.1 password CHANGE_ME_LAB_ONLY
 neighbor 198.51.100.1 ttl-security hops 1
 neighbor 198.51.100.1 timers 10 30
 address-family ipv4
  neighbor 198.51.100.1 maximum-prefix 1000 80 restart 5
```

Configure one side first and observe: with only one side using MD5, the session drops after the hold time and logs `%TCP-6-BADAUTH No MD5 digest from 198.51.100.1`.
With `ttl-security` on one side only, the session cannot form (the other side still sends TTL 1). Then configure the ISP side and confirm Established.
`show ip bgp neighbors 198.51.100.1 | include hold|keepalive|TTL|Maximum` shows the negotiated hold time 30, keepalive 10, minimum incoming TTL 254 and the prefix limit.

## 9. Verification

| Command | Device | What it proves |
|---|---|---|
| `show ip bgp 192.0.2.0` | R1 | Path via 198.51.100.5 is `best`, `localpref 150` |
| `show ip bgp neighbors 198.51.100.5 routes` | R1 | Routes received from ISP2 after inbound policy |
| `show ip bgp neighbors 198.51.100.5 advertised-routes` | R1 | Only 203.0.113.0/24 is sent; the prepend is applied as the update leaves, so check the AS path on ISP2/ISP3 |
| `show ip bgp 203.0.113.0` | ISP3 | Best path via ISP1, path `64500 65001` |
| `traceroute 192.0.2.1 source Loopback1` | R1 | First hop 198.51.100.5 |
| `show ip bgp neighbors 198.51.100.1` | R1 | Established; hold 30/keepalive 10; `Connection is ECN Disabled, Mininum incoming TTL 254`; maximum prefixes 1000 |
| `show tcp brief` / `show ip bgp summary` | R1 | Sessions up after enabling MD5 on both ends |

## 10. Expected Output

Representative output:

```text
R1# show ip bgp 192.0.2.0
BGP routing table entry for 192.0.2.0/24, version 12
Paths: (2 available, best #1, table default)
  Refresh Epoch 2
  64501 64502
    198.51.100.5 from 198.51.100.5 (10.255.255.2)
      Origin IGP, localpref 150, valid, external, best
  Refresh Epoch 1
  64500 64502
    198.51.100.1 from 198.51.100.1 (10.255.255.1)
      Origin IGP, localpref 100, valid, external
```

```text
ISP3# show ip bgp 203.0.113.0
BGP routing table entry for 203.0.113.0/24, version 9
Paths: (2 available, best #2, table default)
  64501 65001 65001 65001
    198.51.100.13 from 198.51.100.13 (10.255.255.2)
      Origin IGP, localpref 100, valid, external
  64500 65001
    198.51.100.9 from 198.51.100.9 (10.255.255.1)
      Origin IGP, localpref 100, valid, external, best
```

```text
R1# show ip bgp neighbors 198.51.100.1 | include hold time|TTL|Maximum
  Last read 00:00:04, last write 00:00:06, hold time is 30, keepalive interval is 10 seconds
  Maximum prefixes allowed 1000
  Mininum incoming TTL 254, Outgoing TTL 255
```

Decision log to hand in (example rows):

| Experiment | Best path | Deciding step |
|---|---|---|
| Baseline | via ISP1 | Oldest eBGP path / lowest router ID |
| Weight 200 from ISP2 | via ISP2 | 1 — weight |
| LP 150 from ISP2 | via ISP2 | 2 — local preference |
| ISP1 prepends twice | via ISP2 | 4 — AS-path length |
| ISP2 origin incomplete | via ISP1 | 5 — origin |
| MED 50/10, different ASes | tie-breaker result | MED skipped |
| MED with `always-compare-med` | via ISP2 | 6 — MED |

## 11. Troubleshooting Scenarios

**Fault A — Route-map without a permit-all clause**

- *Break it:* remove `route-map RM-ISP2-IN permit 20`.
- *Symptoms:* R1 receives only 192.0.2.0/24 from ISP2; every other ISP2 prefix disappears (`show ip bgp neighbors 198.51.100.5 routes`).
- *Diagnose:* a route-map ends with an implicit deny; prefixes that match no clause are dropped.
- *Fix:* restore the empty `permit 20` clause and `clear ip bgp 198.51.100.5 soft in`.

**Fault B — Policy changed but nothing happens**

- *Break it:* change LP to 200 in RM-ISP2-IN and do not clear.
- *Symptoms:* `show ip bgp 192.0.2.0` still shows localpref 150.
- *Diagnose:* policies apply to updates received after the change.
- *Fix:* `clear ip bgp 198.51.100.5 soft in` (route refresh) — no session reset needed.

**Fault C — MD5 on one side only**

- *Break it:* on ISP2 `no neighbor 198.51.100.6 password`.
- *Symptoms:* session drops after the hold time; R1 logs `%TCP-6-BADAUTH`.
- *Fix:* the same password on both ends.

**Fault D — Prefix limit reached**

- *Break it:* on R1 set `neighbor 198.51.100.1 maximum-prefix 2`.
- *Symptoms:* when ISP1 sends more than two prefixes, R1 tears the session down (`%BGP-3-MAXPFXEXCEED`) and, with `restart 5`, retries after five minutes.
- *Diagnose:* `show ip bgp neighbors 198.51.100.1 | include Maximum|Last reset`.
- *Fix:* set a realistic limit or use `warning-only` during a migration.

## 12. Final Solution

R1 prefers ISP2 for 192.0.2.0/24 with local preference 150, prepends its own AS twice towards ISP2 so inbound traffic arrives via ISP1, filters outbound to its own /24,
and every eBGP session uses MD5, GTSM (`ttl-security hops 1`), 10/30 s timers and a 1000-prefix limit.
Configs: [R1](configs/final/R1.cfg) · [ISP1](configs/final/ISP1.cfg) · [ISP2](configs/final/ISP2.cfg) · [ISP3](configs/final/ISP3.cfg).

## 13. Lessons Learned

- Change one attribute at a time and read the `best` path and its reason; the algorithm stops at the first step that differs.
- Weight and local preference steer traffic **leaving** your AS; AS-path prepending (and MED towards a single provider) steer traffic **entering** it — and only as a request the other AS may ignore.
- MED is compared only between paths from the same neighbouring AS by default.
- Hardening is symmetric: MD5 and GTSM must be configured on both peers; `maximum-prefix` protects the router from a provider's leak.
- Use soft reconfiguration (route refresh) to apply policy; a hard reset drops traffic.

> **ملاحظة:** الـ Local Preference والـ Weight يتحكمان في حركة المرور الخارجة من الـ AS، أما الـ AS-path prepend فهو "طلب" للتأثير على حركة المرور الداخلة وقد لا يلتزم به الطرف الآخر.

## 14. Cleanup and Reset

1. Remove experiment leftovers: RM-W on R1, RM-TO-R1 on ISP1/ISP2, `bgp always-compare-med`; `clear ip bgp * soft`.
2. To return to the Lab 05-02 state: remove RM-ISP2-IN/RM-ISP2-OUT from the neighbour and the hardening lines (`no neighbor … password`, `no neighbor … ttl-security hops 1`, `no neighbor … timers`, `no neighbor … maximum-prefix`) on both ends.
3. Full reset: `write erase` and `reload` without saving on all four routers.
4. GNS3: stop the nodes and delete the project, or rebuild it with `python3 tools/gns3_lab.py build ccnp-enterprise/encor/05-bgp/labs/encor-lab-05-03-ebgp-best-path-and-session-hardening --replace`. CML: Stop → Wipe → Delete the lab.
