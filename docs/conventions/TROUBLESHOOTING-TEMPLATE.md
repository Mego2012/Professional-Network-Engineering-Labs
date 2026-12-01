# Troubleshooting Ticket Template

Every ticket in [`troubleshooting/`](../../troubleshooting) lives in its own
directory:

```text
troubleshooting/<domain>/<ticket-id>/
├── README.md     # the ticket (required headings below)
├── ticket.yaml   # metadata (schema: ticket-schema.json)
├── broken/       # configurations / scripts that reproduce the fault
└── fixed/        # corrected configurations / scripts
```

Broken and fixed material is **always** kept in separate directories so learners
can load the broken state, diagnose it, and compare against the solution only at
the end.

## Required README headings (in order)

````markdown
# TS-NET-001 — <Short problem statement as a user would report it>

| Item | Value |
|---|---|
| Domain | Switching |
| Difficulty | Intermediate |
| Related lab | [link](...) |
| Validation status | Static review — not executed on an emulator |

## Scenario
Topology summary (Mermaid) and the help-desk ticket text.

## Symptoms
What users and monitoring report. What still works (equally important).

## Diagnostic Commands
Commands in a logical order (bottom-up / follow-the-path), with representative
output that *reveals* the fault.

## Root Cause Analysis
How the evidence leads to the root cause. Name the exact misconfiguration.

## Correction
The minimal change set (diff-style or command list), linking to `fixed/`.

## Verification
Commands proving the fault is resolved and nothing else broke.

## Lessons Learned
Prevention: standards, monitoring, change-control notes.
````
