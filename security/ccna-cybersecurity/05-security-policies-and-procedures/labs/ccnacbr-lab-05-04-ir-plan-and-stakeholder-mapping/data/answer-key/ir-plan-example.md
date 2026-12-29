# Harbor Health Partners — Incident Response Plan (example answer, fictional organisation)

## Mission
Protect patient care, patient and staff data and the clinics' ability to operate by detecting,
analysing and containing security incidents quickly, restoring services safely and learning from
every incident.

## Strategies and Goals
- Triage every high-severity alert within 15 minutes, 24x7.
- Contain a confirmed ransomware or account-takeover incident within 60 minutes of declaration.
- Meet every legal notification deadline (HIPAA, PCI DSS contracts, state law) with evidence of timing.
- Keep the EHR available: clinical downtime procedures start when the EHR is unavailable for 30 minutes.

## Senior Management Approval
Approved by the CEO and the board's risk committee on 2026-10-01; reviewed every 12 months and after
every Severity 1 incident. Owner: CISO.

## Organizational Approach to Incident Response
Central in-house CSIRT (IR lead + 4 analysts) with a partly outsourced model: a managed detection
provider covers nights and weekends and escalates to the on-call IR lead. Forensic retainer with an
external firm for Severity 1 incidents.

## Communication with the Organization and Other Organizations
- Internal: incident channel per case; out-of-band group chat and phone bridge when e-mail or AD may be compromised.
- Only public affairs speaks to media; only legal contacts law enforcement and regulators.
- External parties: law enforcement, card acquirer (PCI DSS), cyber insurer, MDR provider, EHR vendor, HHS (HIPAA breach reports).

## Metrics for Measuring Incident Response Capability
- Mean time to detect (event start to detection), mean time to respond, mean time to contain, time to control.
- Incidents per category and per severity per quarter; percentage of incidents found internally.
- Percentage of lessons-learned actions closed within 90 days.

## Roadmap for Maturing the Capability
Q1 deploy EDR to all servers; Q2 SOAR playbooks for phishing and account lockout; Q3 purple-team
exercise; Q4 align the plan with NIST SP 800-61 Rev. 3 and the CSF 2.0 functions.

## How the Program Fits into the Overall Organization
The plan is part of the enterprise risk programme; it triggers the business-continuity and clinical
downtime plans, feeds the vulnerability- and change-management processes, and supports the privacy
officer's breach-assessment process.
