# Answer Key — Lab 02-13

`config/inherited.json`: **15 items, waves {1: 4, 2: 3, 3: 5, 4: 3}** and a NOTE that a branch finding is attributed to
HQ. Reference `config/program.json`: **21 items, waves {1: 5, 2: 9, 3: 5, 4: 2}**.

## Faults in `config/inherited.json`

| # | Setting | Fault | Effect | Fix |
|---|---|---|---|---|
| 1 | `dedupe_key` | `["hostname"]` | Two different printers named PRN01 (HQ and BR1, different MACs) merge; BR1's Telnet/SNMP finding is assigned to HQ facilities | `["site", "hostname", "mac"]` — never deduplicate on a name alone |
| 2 | `include_sources` | `cloud` missing | Supplier without MFA (domain admin via RMM), public HR bucket, RDP open to the Internet, secrets in a public repository, shadow-IT SaaS all disappear (5 items) | Add `cloud`; the attack surface includes cloud, SaaS and suppliers |
| 3 | `max_scan_age_days` | `0` disables the freshness check | BR1's external scan is 211 days old; nobody knows what BR1 exposes today | `30` — stale data is itself a finding |
| 4 | `honor_expired_exceptions` | `true` | FS-OLD's risk acceptance expired 2026-11-30 but still discounts the risk (wave 4, "EXPIRED!") | `false`; renew with fresh approval or remediate |
| 5 | `internet_weight` | `1.0` | Internet-exposed assets are not prioritised: residual HQ exposure drops from 183 to 135 | `1.5` (or any weight > 1 justified by the program) |
| 6 | `wave_days["1"]` | `30` | Wave 1 (KEV or risk ≥ 25) due 2027-01-29 instead of 2027-01-06 | `7` days for known-exploited / critical-exposure items |

## Expected judgement calls

- **VPN01 (2.4.j zero-day, no patch):** apply the vendor mitigation now, restrict the portal by source, hunt for
  compromise, monitor for the patch — "no patch" is not "no action".
- **HMI-2 (obsolete, legacy OT):** the exception is valid until 2027-06-30 with real compensating controls
  (segmentation, allow-listing, data diode); plan replacement before expiry.
- **PLC-1 (2.4.h):** cannot be "patched" quickly — add a Modbus-aware firewall that allows writes only from the
  engineering workstation, and alert on writes from anywhere else.
- **Supplier (2.3.i):** the highest non-CVE risk in the report — enforce MFA, scope the RMM, review the contract.
- **BR1-CAM1 (2.4.c, Internet-exposed EoL):** remove the exposure today (wave timing is not the only lever).
