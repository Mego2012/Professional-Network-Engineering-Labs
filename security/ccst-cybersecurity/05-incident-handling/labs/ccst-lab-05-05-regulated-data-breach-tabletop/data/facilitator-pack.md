# Facilitator pack — "Riverbend University Health Clinic" breach tabletop (fictional)

## Setting
A university-affiliated clinic (US) with: patient records (PHI), a card-payment desk, student-nurse
placement records received from the university (FERPA-protected education records), 60 EU exchange
students as patients (GDPR), and a research data system operated for a federal agency under contract
(FISMA obligations flow down through the contract). Participants use their lab 05-02 policy/plan/procedures.

## Roles
Incident commander (IC) · Technical lead · Privacy/legal officer · Communications · Clinic director
(management) · Scribe (keeps the decision log). Facilitator plays everyone else (attacker, regulators,
journalists, vendors).

## Rules
Decisions must cite the plan/procedure section used, or record "plan gap". Times are UTC. The facilitator
may fast-forward time. Nobody "wins"; the outputs are the decision log, notifications and the after-action report.

## Injects (reveal one at a time)

| # | Game time (UTC) | Inject | Phase focus | Expected discussion points |
|---|---|---|---|---|
| 0 | T-30 d | "Your insurer asks: who is on the IR team and how do we reach them at night?" | Preparation (3.1) | Contact list, on-call, jump kit, out-of-band channel |
| 1 | Day 1 08:40 | Billing PC (CL01) EDR alert: credential-dumping tool blocked; second alert: unknown outbound HTTPS to a rare domain | Detection and Analysis (3.2) | Precursor vs indicator, severity, escalation, start incident record, discovery time |
| 2 | 09:15 | Logs show the billing user's account logged into the research server (LNX01) at 02:10 | Detection and Analysis | Scope widening, FISMA reporting clock (1 h to CISA via agency) |
| 3 | 09:30 | **LIVE INJECT**: technical lead isolates CL01 and LNX01 on the lab VMs (scripts) while keeping them running; scribe records exact times | Containment (3.3) | Containment strategy criteria: evidence, availability, effort, duration |
| 4 | 11:00 | Firewall logs: 2.1 GB uploaded from LNX01 and 300 MB from a file share holding patient letters and the student-nurse placement spreadsheet | Analysis / scope | Which data, which frameworks: HIPAA, GDPR (EU patients), FERPA (student records via university), FISMA |
| 5 | 13:00 | The acquirer calls: their fraud system links several cards to your clinic | Analysis | PCI DSS: IR plan 12.10, notify brands/acquirer, PFI investigation, preserve POS evidence |
| 6 | 15:00 | A journalist e-mails asking about "a data leak at the clinic" | Communications | Who speaks, holding statement, no speculation, legal review |
| 7 | Day 2 | Malware removed, passwords reset, LNX01 rebuilt from clean image; university wants to know if its students are affected | Eradication and Recovery (3.3) | Validation before reconnecting, monitoring, notifying data owner (university) |
| 8 | Day 14 | Lessons-learned meeting | Post-Incident (3.4) | What happened, what worked, gaps, owners and dates, metrics, evidence retention |

## Facts for calculations
- 4 800 patients affected, at most 3 100 in one state; 60 EU residents; 410 student records; 2 300 research
  participants; card data: up to 900 cards.
- Discovery (awareness) for the PHI/EU data: Day 1 11:00 UTC when inject 4 confirmed the upload.
- Agency-SOC identification of the research-system incident: Day 1 09:15 UTC.
