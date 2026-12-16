# Security Path: From the Basics to CCNP Security

This is the **learning order** for the new `security/` track, registered on 2026-12-16. It starts from zero
(no security background) and ends at the CCNP Security core exam, with two vendor firewall branches.
The order is a teaching choice. The **official mapping** is unchanged: every future module maps to the objectives
of its official blueprint in [certifications/](../../certifications/) and is counted in [COVERAGE.md](../../COVERAGE.md).

**Status:** blueprints only. No module, lab, question bank or book exists yet for any certification on this path.
Progress is tracked in the [implementation tracker](../IMPLEMENTATION-TRACKER.md) (step 23).

```mermaid
flowchart LR
    N["Networking basics<br/>CCNA 01–05, 13, 14"] --> C1
    C1["1. CCST Cybersecurity<br/>100-160"] --> C2
    C2["2. CompTIA Security+<br/>SY0-801 (V8)<br/>not registered yet"] --> C3
    C3["3. CCNA Cybersecurity<br/>200-201 CCNACBR v1.2<br/>(formerly CyberOps Associate)"] --> C4
    C4["4. CCNP Security core<br/>350-701 SCOR v2.0"]
    C1 -.-> F1["Fortinet NSE 4<br/>FortiOS 7.6"] --> F2["Fortinet NSE 7<br/>Secure Networking 7.6 Architect"]
    C1 -.-> S1["Sophos Firewall<br/>support exam"] --> S2["Sophos Firewall<br/>Engineer / Architect<br/>not registered yet"]
```

## Main path

| Step | Certification | Exam (version) | Registry | Gap analysis | Why this position |
|---|---|---|---|---|---|
| 0 | Networking prerequisite | — | — | — | Study [CCNA 01–05](../../ccna/README.md) (models, addressing, subnetting), [CCNA 13 ACLs](../../ccna/13-access-control-lists/README.md) and [CCNA 14 security fundamentals](../../ccna/14-network-security-fundamentals/README.md) first; every security exam assumes them |
| 1 | Cisco CCST Cybersecurity | 100-160 (Cisco publishes no version number) | [ccst-cybersecurity-100-160](../../certifications/ccst-cybersecurity-100-160.yaml) | [gap analysis](../gap-analysis/ccst-cybersecurity-100-160.md) | Entry level: principles, threats, basic network and endpoint security, risk, incident handling. Cisco calls it a first step toward the associate cybersecurity certification |
| 2 | CompTIA Security+ | SY0-801 (V8, launched 2026-11-17); SY0-701 (V7) retires 2027-06-11 (English) | **not registered** | — | Vendor-neutral breadth: governance, risk, architecture and operations. Registration is blocked: see below |
| 3 | Cisco CCNA Cybersecurity | 200-201 CCNACBR v1.2 | [ccnacbr-200-201-v1.2](../../certifications/ccnacbr-200-201-v1.2.yaml) | [gap analysis](../gap-analysis/ccnacbr-200-201-v1.2.md) | SOC analyst skills: monitoring, host and network intrusion analysis, incident response. Formerly CyberOps Associate (200-201 CBROPS) |
| 4 | Cisco CCNP Security (core) | 350-701 SCOR v2.0 | [scor-350-701-v2.0](../../certifications/scor-350-701-v2.0.yaml) | [gap analysis](../gap-analysis/scor-350-701-v2.0.md) | Professional level: Secure Firewall, ISE, SSE, endpoint, cloud, XDR. Needs the routing and switching of CCNA and parts of ENCOR |

## Vendor firewall branches

Start a branch after step 1 (or in parallel with steps 2–3). Both branches live in the `firewalls/` track.

| Branch | Level 1 | Level 2 (deeper) | Notes |
|---|---|---|---|
| Fortinet | NSE 4 – FortiOS 7.6 Administrator ([registry](../../certifications/fortinet-nse4-fortios-7.6.yaml), [gap analysis](../gap-analysis/fortinet-nse4-fortios-7.6.md)) | NSE 7 – Secure Networking 7.6 Architect ([registry](../../certifications/fortinet-nse7-secure-networking-7.6.yaml), [gap analysis](../gap-analysis/fortinet-nse7-secure-networking-7.6.md)) | The NSE 7 Secure Networking certification also requires NSE 5 or NSE 6 Secure Networking (for example FortiAnalyzer Administrator); those exams are not registered |
| Sophos | Sophos Firewall support exam ([registry](../../certifications/sophos-firewall-network-support.yaml), [gap analysis](../gap-analysis/sophos-firewall-network-support.md)) | Sophos Firewall Engineer / Architect — **not registered** | No public official outline; see below |

## Labels

Every module on this path will carry the same labels as the [networking path](NETWORKING-ROUTING-FIRST.md):
**Official** (an objective of the named exam, with its blueprint reference), **Additional** (professional knowledge not on
the exam) and **Advanced** (beyond the current step's exam).

## Not registered yet, and why

| Certification | What was verified | What blocks registration |
|---|---|---|
| CompTIA Security+ V8 (SY0-801) | comptia.org (retrieved 2026-12-16): V8 is the recommended version, launched 2026-11-17, maximum 90 questions, 90 minutes, passing score 750 (100–900), English; domains General Security Concepts 16%, Threats, Vulnerabilities, and Attacks 24%, Security Architecture 19%, Security Operations 27%, Security Program Management and Oversight 14%. V7 (SY0-701) English retires 2027-06-11 | The numbered official objectives are only in the PDF served from `lecbyo.files.cmp.optimizely.com`, which this environment cannot reach. The comptia.org page shows only an unnumbered summary, so no registry was written |
| Sophos Firewall Engineer / Architect | sophos.com describes Engineer (demonstration), Architect (deployment) and Technician (support) partner certifications | No public outline or exam objective list on sophos.com or docs.sophos.com. Course details are in the partner portal (login) and on `community.sophos.com` / `events.sophos.com`, which this environment cannot reach |
