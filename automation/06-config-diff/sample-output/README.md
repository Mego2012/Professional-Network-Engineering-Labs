# Sample output (representative)

Generated offline from [`../sample-input/golden/HQ-ASW1.cfg`](../sample-input/golden/HQ-ASW1.cfg)
and [`../sample-input/running/HQ-ASW1.cfg`](../sample-input/running/HQ-ASW1.cfg):

| File | Command |
|---|---|
| `diff-hierarchical.txt` | `python3 config_diff.py sample-input/golden/HQ-ASW1.cfg sample-input/running/HQ-ASW1.cfg --remediation` |
| `diff-unified.txt` | same with `-m unified` |
| `diff.html` | same with `-m html` (open in a browser) |

All three runs exit with code `1` (differences found).
