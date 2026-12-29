# RBK-007 Runbook — Baseline drift detected on a Linux server

| Step | Action | Command / tool | Done when |
|---|---|---|---|
| 1 | Run the baseline check and save evidence | `baseline_check.py baseline.json --evidence before.json` | Evidence file stored in the change ticket |
| 2 | Raise a standard change "baseline remediation" (pre-approved change type) | ITSM | Ticket number |
| 3 | Dry-run the remediation | `ansible-playbook ... --check --diff` | Diff reviewed by a second engineer |
| 4 | Apply | `ansible-playbook ...` | `failed=0` |
| 5 | Functional tests | SSH root login, password login, TLS 1.1 handshake, port scan from outside 10.0.105.0/24 | All refused |
| 6 | Re-run the check and attach evidence | `--evidence after.json` | `0 fail` (exceptions listed) |
| 7 | Investigate root cause of the drift (image, cloud-init, manual change) and fix the source | Image pipeline | Problem ticket closed |
