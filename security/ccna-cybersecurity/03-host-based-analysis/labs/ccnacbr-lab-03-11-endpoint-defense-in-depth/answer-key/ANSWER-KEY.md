# Answer Key — Lab 03-11

## Planted faults (initial policy)

| # | Layer | Fault | Step affected | Fix |
|---|---|---|---|---|
| F1 | Host firewall | Template rule "RDP any" above the jump-host rule (first match) | S1 allowed | Delete the template rule |
| F2 | Host firewall | Outbound default allow, dropped packets not logged | S6 allowed, no evidence | Default block outbound + allow 443 and internal DNS; `log_dropped: true` |
| F3 | ASR | Office-child and LSASS rules in **audit** | S2, S7 only detected | `block`, with a narrow exclusion for `splwow64.exe` (L3) |
| F4 | Antimalware | Exclusion of every user's Temp folder | S3 not scanned | Remove; Temp is where droppers write |
| F5 | Application control | Audit mode and `C:\Users\` allowed (user-writable) | S4 runs, not even audited | Enforce; allow only admin-writable paths and signed code |
| F6 | HIDS | Rule 61138 (7045 new service) disabled | S5 missed | Enable |
| F7 | Log forwarding | Event IDs 10 and 1102 not forwarded, so enabled rules 92300/92200 can never fire | S7 (HIDS layer), S8 | Forward 10 and 1102 |

## Over-blocking traps (must stay ALLOWED)

- ASR block without the `splwow64.exe` exclusion → **L3 BROKEN by ASR**.
- Outbound default block without the 443 rule → **L4 BROKEN by firewall**.
- Application control enforcing only `C:\Windows\` → L2 (Program Files) broken.

## Discussion points

- Per-step depth is mostly one layer; depth comes from the **chain**: an attacker who bypasses S2 is still stopped at S3, S4 and S6, and seen at
  S5, S7, S8. Final run: five different layers act on the chain.
- `allow_signed: true` lets signed LOLBins (powershell.exe) through application control — that is why ASR and command-line logging (4688
  with command line) matter for S2.
- HIDS/antimalware/host firewall differ (3.1): firewall decides on network 5-tuple; antimalware on file content (signatures, reputation);
  HIDS on host events and logs; application control on what may execute; ASR on behaviours. Agent-based (host) vs agentless (network)
  visibility: none of the network sensors would see S3, S4, S5, S7.
- OS components (3.2): services (7045, `ImagePath` in a user folder), LSASS (holds credentials), user-writable vs admin-writable paths,
  process parent/child relationships, Security log (1102).
