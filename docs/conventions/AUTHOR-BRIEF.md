# Author Brief (for every contributor, human or AI)

This brief condenses the rules that keep a large, multi-author academy
consistent. Read it together with [STYLE-GUIDE.md](STYLE-GUIDE.md),
[LAB-TEMPLATE.md](LAB-TEMPLATE.md), [TROUBLESHOOTING-TEMPLATE.md](TROUBLESHOOTING-TEMPLATE.md),
[ADDRESSING-STANDARD.md](ADDRESSING-STANDARD.md), [lab-schema.json](lab-schema.json) and
[ticket-schema.json](ticket-schema.json).

The reference implementation of a lab is
[`ccna/06-vlans-and-trunking/labs/ccna-lab-06-01-vlans-trunking`](../../ccna/06-vlans-and-trunking/labs/ccna-lab-06-01-vlans-trunking/README.md).
Match its depth, tone and format.

## Quality bar

- **Real engineering content.** Explanations must be technically correct, specific
  and complete enough to learn from without another book. Prefer tables,
  Mermaid diagrams, annotated commands and "why" explanations over prose padding.
- **Original writing.** Do not reproduce Cisco Press, Microsoft Learn or any other
  copyrighted course text. Paraphrase concepts in your own words; cite official
  documentation in a `References` sub-section where useful (URLs to cisco.com,
  learn.microsoft.com, RFC Editor, IETF).
- **Correct syntax.** Every IOS / IOS-XE / PowerShell / Python command must be
  real syntax for the platform named. If a command differs between IOS and
  IOS-XE or between Packet Tracer and IOSv, say so.
- **Consistency.** Addresses, hostnames and interface names must agree between
  the README tables, the Mermaid diagram, lab.yaml and the config files.
- **No fake files.** Do not create `.pkt`, `.gns3`, `.unl` or other binary or
  proprietary project files. Provide `lab.yaml` + configs + precise build steps.
- **Honesty.** `validation_status: static-review` unless you actually ran it on an
  emulator (you have not). Never write "tested on GNS3" etc. Expected output is
  "representative".
- **Secrets.** Only `CHANGE_ME_LAB_ONLY` in configs; `Get-Credential` /
  `Read-Host -AsSecureString` in PowerShell; environment variables / getpass in
  Python. No real public IPs or ASNs (use RFC 5737 / private ASNs).
- **Exam scope labelling.** Current blueprints (checked 2026-11-28):
  CCNA 200-301 **v1.1** (v2.0 becomes live on 2027-02-03, adds hands-on Ansible/
  automation focus); ENCOR 350-401 **v1.2** (since 2026-03-19; wireless removed);
  ENARSI 300-410 **v1.1**. Microsoft: MCSA retired 2021-01-31 (exams 70-740,
  70-741, 70-742); AZ-800/AZ-801 retired 2026-09-30, replaced by **AZ-802** for the
  *Windows Server Administrator Associate* (formerly Windows Server Hybrid
  Administrator Associate). Ask readers to confirm on the official exam pages.

## Commands to run before you finish

```bash
python3 tools/validate_structure.py <your-dir>
python3 tools/check_links.py <your-dir>
python3 tools/check_secrets.py <your-dir>
python3 tools/lint_configs.py <your-dir>
yamllint -s -c .yamllint <your-dir>
ruff check <your-dir>          # if you wrote Python
python3 -m compileall -q <your-dir>
```

All must pass, except links that point into sections another author owns and
that do not exist yet (list them in your final report).

## The 3-lab rule

Every topic (module) needs at least three labs, `level: fundamentals`, `intermediate` and `advanced`,
each teaching different skills, with section **14. Cleanup and Reset** and a `requirements` list in
lab.yaml. See [STYLE-GUIDE.md](STYLE-GUIDE.md#lab-rule). CI fails if a topic has fewer than three labs.
