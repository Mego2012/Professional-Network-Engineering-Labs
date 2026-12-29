# Answer Key — Lab 03-08

## Planted playbook faults (`configs/initial/playbook.json`)

| # | Fault | Effect in the run | Fix |
|---|---|---|---|
| F1 | `dedup_key: ["rule_id"]` | A-902 (FIN-LT07) and A-904 (HR-WS02) merged into one case — the HR host disappears (asset attribution, 3.3.a) | Deduplicate per rule **and** host (or user) |
| F2 | `asset_lookup_field: "dstip"` | Endpoint alerts have no dstip → asset `?`; A-903 enriched with the external IP | Look up the reporting agent / affected host |
| F3 | Rule order: `source_internal → close_low` before `level>=12` | Every alert closed; the VPN pool address (10.20.200.41) counts as "internal" though it is a remote user | Remove the rule; internal ≠ trusted |
| F4 | `else: close_low` | Unknown cases auto-closed | `queue_analyst` |
| F5 | Containment order `quarantine_file → collect_file → hash_file` | Evidence altered before collection; hash no longer of the original location (chain of custody, 3.3.e) | collect → hash → quarantine |
| F6 | No approved-test exception | (Final) EICAR on IT-LAB01 would be escalated without one | `approved_test → close_benign` scoped to the asset |

Initial summary: all five alerts `close_low`. Final: A-901–A-904 escalate, A-905 close_benign.

## Interpretation (3.5) and attribution (3.3)

- A-901 07:58: r.ali VPN logon after failures, from the VPN pool. A-902 08:03: r.ali on **FIN-LT07 in the office** opens `q4.xlsm`, Excel spawns
  encoded PowerShell; A-903 08:05: FIN-LT07 contacts newly seen `ledger-sync.example` (203.0.113.120). The same account active remotely
  and locally within minutes: likely credential compromise plus a malicious workbook — two IOAs, one user.
- A-904 08:20: HR-WS02, Word macro runs `cmd` copying `salaries.xlsx` from `\\FS01\hr$` — separate host, separate case.
- A-905: approved EICAR test (benign true positive).
- Assets: FIN-LT07 (payment approval), HR-WS02 and FS01 HR share, VPN-GW. Threat actor: not determinable from five alerts — state it.
- IOCs: hashes of q4.xlsm and policy.docm, 203.0.113.120, ledger-sync.example. IOAs: Office → script interpreter, failures-then-success.
- Evidence types: SIEM alerts are derived (point to best evidence: the endpoint event logs and the collected files, hashed);
  VPN logs corroborate A-901; the simultaneous remote/local use of r.ali is indirect evidence of credential theft.
