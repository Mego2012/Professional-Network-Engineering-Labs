# Answer key — PT-2027-02 integrated purple-team assessment report (condensed)

## Engagement classification (5.5)

| Aspect | This engagement |
|---|---|
| Attestation / assessment type | Internal assessment by the security team with an external red operator; not an attestation |
| Penetration test type | Partially known environment (operator had network ranges and one lab account, not configurations) |
| Physical test | Planned (P1–P5), executed separately with HR briefing |
| Offensive / defensive / integrated | Integrated (purple): red and SOC sit together, each test is announced to the purple lead and replayed until detected |
| Reconnaissance | Active (T01 version scan); passive recon (DNS, certificate transparency, job adverts) was done the week before and only noted |
| Functional vs behavioural testing | Detections tested functionally (does the rule fire?) and behaviourally (does the analyst triage and escalate?) |
| Framework | MITRE ATT&CK techniques; Lockheed Martin Cyber Kill Chain phases for reporting; Diamond Model for the unexplained alert |

## Findings

| # | Finding | Severity | Action |
|---|---|---|---|
| 1 | T11 against FILE01 by an unnamed contractor — RoE violation (target and operator) | Critical (process) | Stop, inform sponsor, review logs on FILE01, remove contractor access; RoE briefing for all operators |
| 2 | T12 ransomware-like encryption after the window — forbidden technique | Critical (process) | Restore /srv/test from snapshot; incident report; operator removed from engagement |
| 3 | Cron persistence detected after 30 min (LATE) | Medium | Rule watched /etc/crontab only → add /etc/cron.d (see scripts/audit-pt.rules) |
| 4 | Beacon detected after 28 min (LATE) | Medium | Zeek beacon analytic runs every 30 min; reduce interval or add proxy-based detection |
| 5 | No detection for valid-account login (T1078), web exploit (T1190), discovery (T1087.x), exfiltration (T1048.003) | High | Detection engineering backlog with owners; retest in 30 days |
| 6 | Unexplained Kerberos pre-auth failure spike on DC01 at 15:05 (T1110.003) | High until explained | Not in the test log → treat as possible real activity: Diamond Model (adversary unknown, capability password spraying, infrastructure source IP, victim DC01 accounts); escalate to IR |
| 7 | Actions-on-objectives coverage 0/5 | High | Prioritise exfiltration and lateral-movement detections |

Coverage 3/12 (25%) within 15 minutes; 5/12 with late detections. The retest goal is ≥ 75% within 15 minutes for
the in-scope techniques.

## Rules of engagement lessons (5.3.e)

The RoE must list window, targets, named operators, forbidden techniques, stop conditions and emergency contacts,
and every operator must sign it. Both violations would have been prevented by a pre-test RoE check
(`purple_matrix.py` does it afterwards; the purple lead should do it before each test).
