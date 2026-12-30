# Answer key — request handling log

| Ticket | Right | Command | Outcome | Deadline note |
|---|---|---|---|---|
| DSR-101 | Opt-out of marketing | `consent C004 out` | Removed from campaign export (13 → 12 recipients) | Act without delay; opt-out must be as easy as opt-in |
| DSR-102 | Data correction | `correct C002 email ...` | Corrected; tell the mailing processor to update its copy | One month under GDPR-like laws |
| DSR-103 | Processing restriction | `restrict C007` | Kept but excluded from scoring (`skipped 1`) until the dispute is resolved; tell the customer before lifting | — |
| DSR-104 | Objection → processing prevention | `object C010` | Excluded from profiling and campaigns | — |
| DSR-105 | Right to be forgotten | `erase C030` | Erased except one invoice inside the 7-year retention requirement, which is restricted; customer told what was kept and why | — |
| DSR-106 | Erasure vs legal hold | `erase C002` → refused | Legal hold MATTER-2026-014 prevails; restrict processing, inform the requester of the reason (as advised by Legal) | — |
| DSR-107 | Access | **not yet** | Identity not verified: sending everything to an unverified address would itself be a breach. Verify via the address on file first | Clock usually starts once identity is verified — check local law |

## Retention purge fault

`data/retention.json` sets `"honour_legal_hold": false` for invoices: the dry run warns that 2 held invoices of
C002 would be destroyed (spoliation of evidence). `solution/retention-fixed.json` removes the override: dry run
deletes 58 records and spares everything on hold. Always dry-run purges after a new hold is placed.

## Controller and processor

Example Logistics is the controller: it decides purposes (billing, marketing, scoring). The mailing service is a
processor: it receives only `campaign` output and must delete it after the send. Sharing restricted, objected or
erased customers with the processor would breach the controller's duties and the DPA.
