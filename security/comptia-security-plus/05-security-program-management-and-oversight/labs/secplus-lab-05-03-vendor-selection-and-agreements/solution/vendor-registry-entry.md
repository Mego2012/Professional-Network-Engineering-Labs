# Vendor registry entry and monitoring plan — Alder MDR

| Field | Value |
|---|---|
| Vendor id | V-0042 |
| Service | Managed detection and response (24x7) |
| Business owner / relationship manager | CISO / SOC Lead |
| Tier | 1 — critical: privileged agent on every endpoint, access to security telemetry |
| Data | Endpoint and identity telemetry (internal), incident case data (confidential) |
| Data region | EU |
| Contracts | MSA (incl. right to audit, breach notice 24 h), SOW-1 onboarding, SLA schedule, mutual NDA |
| Attestations on file | SOC 2 Type II period ending 2026-06-30; ISO/IEC 27001 certificate expiring 2027-11-30 |
| Next assessment | 2027-06 (annual for tier 1) |
| Exit plan | Monthly export of case data in JSON; 90-day transition assistance in the MSA |

## Monitoring plan

| Activity | Frequency | Evidence |
|---|---|---|
| Service-level monitoring: triage and containment times against SLA/SLO from the provider's monthly report, cross-checked with our own SIEM timestamps | Monthly | Service review minutes, credit calculation |
| Vendor assessment questionnaire (security, privacy, resilience, subprocessors) | Yearly | Completed questionnaire and follow-up actions |
| Compliance attestation: obtain new SOC 2 Type II report and ISO certificate; read exceptions and complementary user entity controls | Yearly / at expiry | Report + review memo |
| Right to audit: exercise only when triggered (major incident, failed SLA 3 months running, adverse attestation) | On trigger | Audit report |
| Penetration testing: request summary of the provider's yearly independent test; our own test of the integration only with written permission under agreed rules of engagement | Yearly | Executive summary, our RoE |
| Registry review: owner, tier, contract dates, data, attestations still correct | Quarterly | Registry change log |
