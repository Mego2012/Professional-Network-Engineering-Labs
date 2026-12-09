# Gap Analysis — Kaspersky Security Center administration (no public exam)

Registry: [`certifications/kaspersky-ksc.yaml`](../../certifications/kaspersky-ksc.yaml) · Track: [`kaspersky/`](../../kaspersky/README.md) (6 modules, 6 labs)
Generated from `python3 tools/coverage.py --gaps kaspersky-ksc` on 2026-12-09. Re-run the tool after every change; the tool is the source of truth.

Kaspersky publishes no public exam objective list. The 12 registry topics are the repository's own curriculum
definition, derived from the main administration scenarios of the official KSC 15.1 documentation.

A topic is **complete** when it has theory (a module mapped with `modules:`) **and** at least 3 labs that cover the
levels fundamentals, intermediate and advanced. None of the 6 labs has a `level` in `lab.yaml` yet (the modules are in
`tools/lab-rule-pending.txt`), so no topic can reach "complete" until levels are set and more labs exist.

## Summary

| Metric | Value |
|---|---|
| Topics (leaf objectives) | 12 |
| Topics with theory | 12 |
| Topics with ≥ 1 lab | 12 |
| Topics complete (theory + 3 labs at 3 levels) | 0 |
| Topics missing (no theory, no lab) | 0 |
| Labs mapped | 6 of 6 |
| **Completion** | **0.0 %** |

Mapping:

| Topic | Theory | Labs |
|---|---|---|
| 1.1 Architecture | [01](../../kaspersky/01-architecture-and-deployment/README.md) | ksc-lab-01-01 |
| 1.2 Installation and initial configuration | [01](../../kaspersky/01-architecture-and-deployment/README.md) | ksc-lab-01-01 |
| 1.3 Discovery and moving rules | [02](../../kaspersky/02-discovery-and-agent-deployment/README.md) | ksc-lab-02-01 |
| 1.4 Network Agent and KES deployment | [02](../../kaspersky/02-discovery-and-agent-deployment/README.md) | ksc-lab-02-01 |
| 1.5 Policies, profiles, inheritance | [03](../../kaspersky/03-policies-tasks-and-profiles/README.md) | ksc-lab-03-01 |
| 1.6 Tasks | [03](../../kaspersky/03-policies-tasks-and-profiles/README.md) | ksc-lab-03-01, ksc-lab-05-01 (KES Update task) |
| 1.7 KES protection components | [04](../../kaspersky/04-endpoint-protection-components/README.md) | ksc-lab-04-01 |
| 1.8 Security controls, encryption | [04](../../kaspersky/04-endpoint-protection-components/README.md) | ksc-lab-04-01 |
| 1.9 Updates and distribution points | [05](../../kaspersky/05-updates-vulnerabilities-and-patches/README.md) | ksc-lab-05-01 |
| 1.10 Vulnerability and patch management, inventory | [05](../../kaspersky/05-updates-vulnerabilities-and-patches/README.md) | ksc-lab-05-01 |
| 1.11 Monitoring, reports, SIEM | [06](../../kaspersky/06-monitoring-reporting-and-maintenance/README.md) | ksc-lab-06-01 |
| 1.12 Maintenance and connectivity troubleshooting | [06](../../kaspersky/06-monitoring-reporting-and-maintenance/README.md), [02](../../kaspersky/02-discovery-and-agent-deployment/README.md) (`klnagchk`) | ksc-lab-01-01, ksc-lab-02-01, ksc-lab-06-01 |

## Missing topics (no theory and no labs)

None. Every topic has a module and at least one lab. Coverage that is thinner than the topic text suggests:

| Id | Official text | Gap inside the existing module |
|---|---|---|
| 1.1 | Architecture: …hierarchy, distribution points | Hierarchy (secondary and virtual Administration Servers) is theory only in [01](../../kaspersky/01-architecture-and-deployment/README.md); no lab builds a secondary server. |
| 1.8 | Security controls: application, device and web control; encryption | [04](../../kaspersky/04-endpoint-protection-components/README.md) explains FDE/FLE, but ksc-lab-04-01 does not configure Web Control or encryption (licence tier *Advanced* needed). |
| 1.2 | …Web Console | Installed in ksc-lab-01-01 but all later labs use the MMC console; KSC 16.x for Linux (Web Console only) has no lab. |

## Topics needing labs

| Id | Labs now | Labs needed | Suggested lab ideas at the missing levels |
|---|---|---|---|
| 1.1 | 1 (01-01 → F) | 2 | I: add a secondary Administration Server and a virtual server for a tenant; verify the hierarchy and policy inheritance across servers. A: design and build distribution points for two branches with a gateway DP for an out-of-office segment; troubleshoot agents that pick the wrong DP. |
| 1.2 | 1 (01-01 → F) | 2 | I: KSC 16 for Linux (PostgreSQL/MariaDB) with the Web Console only, migrated settings from the Windows server. A: install with a remote SQL Server and a custom certificate, then recover from a broken Administration Server certificate (agents fail to connect). |
| 1.3 | 1 (02-01 → F) | 2 | I: IP-range and Windows-network polling with tag-based moving rules for mixed AD/non-AD devices. A: large tree redesign — reorganise 3 sites, fix overlapping moving rules and devices stuck in *Unassigned devices*. |
| 1.4 | 1 (02-01 → F) | 2 | I: stand-alone and published packages, deployment through a distribution point to a remote segment. A: deploy to Linux endpoints (KESL) and to a workgroup segment with credentials; troubleshoot UAC remote restrictions and Admin$ failures. |
| 1.5 | 1 (03-01 → F) | 2 | I: out-of-office policy plus profiles activated by network location and tags. A: multi-level inheritance with locks across a secondary server; troubleshoot a setting that cannot be overridden and a profile priority conflict. |
| 1.6 | 2 (03-01, 05-01) | 1 + levels | Set 03-01 → F, 05-01 → I. A: maintenance-window design — chained tasks (update → scan → install application) with randomised start, wake-on-LAN and failure handling for offline devices. |
| 1.7 | 1 (04-01 → I) | 2 | F: Threat protection components only (File/Web/Mail Threat Protection) with EICAR tests. A: Exploit Prevention, Behavior Detection and remediation engine against simulated attack tools (safe samples); tune exclusions without disabling protection. |
| 1.8 | 1 (04-01 → I) | 2 | F: Web Control categories and Device Control allow-list. A: Full Disk Encryption with BitLocker management via KSC and recovery of a locked device; File Level Encryption with offline access requests. |
| 1.9 | 1 (05-01 → I) | 2 | F: Download updates to the repository task and KES Update task only. A: offline/air-gapped update source (shared folder copied from an Internet-facing server) plus update rollback after a faulty database. |
| 1.10 | 1 (05-01 → I) | 2 | F: application registry and executable inventory, application categories for Application Control. A: patch-management workflow with approval rules, third-party updates and a failed patch rollback; vulnerability report before/after. |
| 1.11 | 1 (06-01 → I) | 2 | F: dashboard widgets, device statuses and email notifications. A: SIEM integration with a real collector (Wazuh/Graylog, free) parsing KSC syslog events and an alert on virus detection. |
| 1.12 | 3 (01-01, 02-01, 06-01) | levels only | Set 01-01 → F, 02-01 → I, 06-01 → A. No new lab needed; an optional upgrade lab (KSC 14.2 → 15.1 in place) would strengthen the "upgrade" part. |

## Retired or changed objectives

- No official exam exists, so nothing is formally retired. Points to watch:
  - **Product transition.** Kaspersky is moving management to the Web Console and to **Open Single Management
    Platform (OSMP)**; the MMC Administration Console is legacy. All current labs use the MMC console for most steps.
    New labs should be written for the Web Console first.
  - **KSC 15.1 for Windows vs 16.x for Linux.** The registry version names both, but the track is Windows-only.
  - **Licensing.** Vulnerability and patch management (1.10) and encryption (1.8) need *KES Advanced* or *Kaspersky
    Next EDR* tiers; the free 30-day trial covers them, but labs must say so in `requirements`.
  - **Regional availability.** Kaspersky products are restricted in some countries (for example sales and updates in
    the US ended in 2024); labs should state that trial downloads may be unavailable depending on the learner's region.
