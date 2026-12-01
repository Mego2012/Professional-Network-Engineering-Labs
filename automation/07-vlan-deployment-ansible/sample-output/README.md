# Sample output (representative)

- `HQ-ASW1.txt`, `HQ-ASW2.txt` — produced offline by `ansible-playbook playbooks/render_vlans.yml`
  (copied from `rendered/`).
- `deploy-check-diff.txt` — illustrative output of a `--check --diff` run; it was
  **not** captured from a live switch. VLAN 10 and 99 already existed in that
  example, so only the missing VLANs appear as commands.
