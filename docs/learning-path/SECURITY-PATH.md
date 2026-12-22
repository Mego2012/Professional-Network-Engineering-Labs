# Security Path: From the Basics to CCNP Security

This is the **learning order** for the new `security/` track, registered on 2026-12-16 (CompTIA Security+ added 2026-12-22). It starts from zero
(no security background) and ends at the CCNP Security core exam, with two vendor firewall branches.
The order is a teaching choice. The **official mapping** is unchanged: every future module maps to the objectives
of its official blueprint in [certifications/](../../certifications/) and is counted in [COVERAGE.md](../../COVERAGE.md).

**Status:** blueprints only. No module, lab, question bank or book exists yet for any certification on this path.
Progress is tracked in the [implementation tracker](../IMPLEMENTATION-TRACKER.md) (step 23).

```mermaid
flowchart LR
    N["Networking basics<br/>CCNA 01–05, 13, 14"] --> C1
    C1["1. CCST Cybersecurity<br/>100-160"] --> C2
    C2["2. CompTIA Security+<br/>SY0-801 (V8)"] --> C3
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
| 2 | CompTIA Security+ | SY0-801 (V8, launched 2026-11-17; objectives document version 2.0); SY0-701 (V7) stays available until 2027-06-11 (English) and is not registered | [comptia-security-plus-sy0-801](../../certifications/comptia-security-plus-sy0-801.yaml) | [gap analysis](../gap-analysis/comptia-security-plus-sy0-801.md) | Vendor-neutral breadth: governance, risk, architecture and operations. Official exam facts: maximum 90 questions (multiple-choice and performance-based), 90 minutes, passing score 750 on a 100–900 scale; domains 1.0 16%, 2.0 24%, 3.0 19%, 4.0 27%, 5.0 14% |
| 3 | Cisco CCNA Cybersecurity | 200-201 CCNACBR v1.2 | [ccnacbr-200-201-v1.2](../../certifications/ccnacbr-200-201-v1.2.yaml) | [gap analysis](../gap-analysis/ccnacbr-200-201-v1.2.md) | SOC analyst skills: monitoring, host and network intrusion analysis, incident response. Formerly CyberOps Associate (200-201 CBROPS) |
| 4 | Cisco CCNP Security (core) | 350-701 SCOR v2.0 | [scor-350-701-v2.0](../../certifications/scor-350-701-v2.0.yaml) | [gap analysis](../gap-analysis/scor-350-701-v2.0.md) | Professional level: Secure Firewall, ISE, SSE, endpoint, cloud, XDR. Needs the routing and switching of CCNA and parts of ENCOR |

## Vendor firewall branches

Start a branch after step 1 (or in parallel with steps 2–3). Both branches live in the `firewalls/` track.

| Branch | Level 1 | Level 2 (deeper) | Notes |
|---|---|---|---|
| Fortinet | NSE 4 – FortiOS 7.6 Administrator ([registry](../../certifications/fortinet-nse4-fortios-7.6.yaml), [gap analysis](../gap-analysis/fortinet-nse4-fortios-7.6.md)) | NSE 7 – Secure Networking 7.6 Architect ([registry](../../certifications/fortinet-nse7-secure-networking-7.6.yaml), [gap analysis](../gap-analysis/fortinet-nse7-secure-networking-7.6.md)) | The NSE 7 Secure Networking certification also requires NSE 5 or NSE 6 Secure Networking (for example FortiAnalyzer Administrator); those exams are not registered |
| Sophos | Sophos Firewall support exam ([registry](../../certifications/sophos-firewall-network-support.yaml), [gap analysis](../gap-analysis/sophos-firewall-network-support.md)) | Sophos Firewall Engineer / Architect — **not registered** | No public official outline (re-checked 2026-12-22); see below |

## Labels

Every module on this path will carry the same labels as the [networking path](NETWORKING-ROUTING-FIRST.md):
**Official** (an objective of the named exam, with its blueprint reference), **Additional** (professional knowledge not on
the exam) and **Advanced** (beyond the current step's exam).

## Not registered yet, and why

| Certification | What was verified | What blocks registration |
|---|---|---|
| Sophos Firewall Engineer / Architect | sophos.com/en-us/training (retrieved 2026-12-16) describes partner technical certifications for demonstration (Engineer), deployment (Architect) and support (Technician). docs.sophos.com (re-checked 2026-12-22) publishes only the Support Certification Program exams, already registered as [sophos-firewall-network-support](../../certifications/sophos-firewall-network-support.yaml); it has no Engineer or Architect outline. Search-engine summaries of `community.sophos.com` (partner "Course Communications" release posts and the ATC roadmap wiki) mention only chapter codes changed between course versions (for example v19.5, v21.5 and the v22.0 update of 2025-12-11), not a complete topic list or exam objectives | On 2026-12-22 `community.sophos.com` answered every page, including those posts, with an Incapsula bot-check page (no content); `www.sophos.com` reset the connection (HTTP/2 INTERNAL_ERROR); `events.sophos.com` is not allowed by this environment's network settings. The full course outlines are in the Sophos partner portal (login required). Release notes that list only changed chapters are not an official topic list, so no registry was written. Register the level only when Sophos publishes a public outline (or a partner supplies the official course outline to be recorded with its source) |

### Registered later

| Certification | Date | Notes |
|---|---|---|
| CompTIA Security+ V8 (SY0-801) | 2026-12-22 | Blocked on 2026-12-16 because the objectives PDF host (`lecbyo.files.cmp.optimizely.com`) was unreachable. Registered from that official PDF (document version 2.0) once the host was allowed: 5 domains, 27 objectives, 201 leaf topics |
