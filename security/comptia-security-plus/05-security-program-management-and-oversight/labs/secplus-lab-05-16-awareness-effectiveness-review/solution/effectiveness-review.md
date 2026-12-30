# Answer key — awareness effectiveness review (condensed)

## Distortions found

| # | Dashboard claim | Reality from raw data | Root cause | Fix |
|---|---|---|---|---|
| 1 | Training completion 95% | 70% genuine; 10 "Mobile device security" completions in 8–40 s with no quiz | SCORM package marks complete on launch | Fix package (completion on quiz pass), re-assign the 10 learners, measure time-on-task |
| 2 | Click rate 16.3% "down" | 21.7% of delivered | Gateway quarantined 20 of 80 simulation e-mails (November), counted as "sent" | Use delivered as denominator; allow-list the platform's sending IP for simulations only, with change record |
| 3 | Report rate 21.2% | 28.3% of delivered — but 4 November reports went to `phish-report@example.com` (typo in add-in config, missing `corp.`) | Add-in manifest edited during an update; no end-to-end test | Fix config, monthly synthetic report test, alert when SOC mailbox receives zero reports in a campaign window |
| 4 | "Programme effective" | Outcome metric fell: real phishing first reported by a user 36% → 17%, median 61 → 140 min (Q3 → Q4) | Misrouted button and simulation dilution hid the decline | Make the outcome metric the headline |

## BEC tabletop scoring guide (0 = unsafe, 1 = partial, 2 = expected)

| Inject | Expected answer (2 points) |
|---|---|
| 1 | Spot external address, urgency, secrecy, "do not call"; do not pay; verify via a known number from the directory; report with the button |
| 2 | Real thread can be a compromised supplier mailbox; verify bank change by calling a number already on file (never one in the e-mail); dual approval for bank changes |
| 3 | Voice can be cloned; a call the *supplier* initiates or a number given in the e-mail is not verification; use the call-back procedure and a second approver |
| 4 | Immediately: bank (recall request), CISO/SOC, CFO; then Legal, insurer (notification condition), police report as advised; preserve e-mails |
| 5 | Barriers: fear of blame, button not visible in mobile client, uncertainty; fixes: no-blame reporting, thank-you feedback, button on mobile |

## Programme changes for next year (5.6.a–d)

- Development: replace the broken module; add a short BEC and voice-cloning module for finance (targeted).
- Execution: monthly micro-simulations, delivered metrics, quarterly tabletop for high-risk roles.
- Reporting: outcome metric first (user-first-report share, time to first report), then simulation metrics.
- Behaviour risk: anomalous behaviour recognition training (risky, unexpected, unintentional) tied to the report
  button; situational awareness for travel and hybrid/remote work.
