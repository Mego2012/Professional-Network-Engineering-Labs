# Contributing

Thank you for improving the academy. Contributions are welcome: corrections,
new labs, emulator test reports, translations and troubleshooting tickets.

## Before you start

1. Read the [Style Guide](docs/conventions/STYLE-GUIDE.md), the
   [Lab Template](docs/conventions/LAB-TEMPLATE.md), the
   [Troubleshooting Template](docs/conventions/TROUBLESHOOTING-TEMPLATE.md) and the
   [Addressing Standard](docs/conventions/ADDRESSING-STANDARD.md).
2. Open an issue describing the change for anything larger than a typo.

## Workflow

```bash
git clone https://github.com/Mego2012/Professional-Network-Engineering-Labs.git
cd Professional-Network-Engineering-Labs
python3 -m venv .venv && source .venv/bin/activate
pip install -r tools/requirements.txt
git checkout -b feature/<short-description>
# ... edit ...
python3 tools/build_indexes.py      # regenerate LAB-INDEX.md / TROUBLESHOOTING-INDEX.md
tools/validate_all.sh               # run every check that CI runs
```

Open a pull request. GitHub Actions ([validate.yml](.github/workflows/validate.yml))
must pass before review.

## Rules that CI enforces

| Rule | Tool |
|---|---|
| Module READMEs contain all required headings | `tools/validate_structure.py` |
| **Every topic has ≥ 3 labs (fundamentals, intermediate, advanced)** | `tools/validate_structure.py` |
| Labs have the 14 numbered sections (incl. Cleanup and Reset), `level` and `requirements` in a schema-valid `lab.yaml`, final configs | `tools/validate_structure.py` |
| Tickets have `broken/`, `fixed/`, `ticket.yaml` and the required headings | `tools/validate_structure.py` |
| No empty files or directories | `tools/validate_structure.py` |
| Relative links and anchors resolve | `tools/check_links.py` |
| No secrets; configs use `CHANGE_ME_LAB_ONLY` | `tools/check_secrets.py` |
| Cisco configs: hostname/filename match, `end`, valid masks and wildcards | `tools/lint_configs.py` |
| YAML/JSON valid, Python compiles and passes ruff, tests pass | yamllint, `check_json.py`, ruff, pytest |
| PowerShell parses and passes PSScriptAnalyzer (Error severity) | `tools/Test-PowerShellSyntax.ps1` |
| Ansible playbooks pass `--syntax-check` | `tools/ansible_syntax.sh` |

## Reporting emulator test results

If you ran a lab in GNS3, EVE-NG, CML, Packet Tracer or on hardware:

1. Change `validation_status` to `emulator-tested` in `lab.yaml`.
2. Add `tested_on: "<platform> <version>, <image + version>, <YYYY-MM-DD>"`.
3. Update the header table of the lab README and correct any expected output that differed.

Never mark a lab as tested without running it.

## Content rules

- Original writing only. Do not paste copyrighted course material, exam dumps or vendor documentation text.
- No real credentials, public IP addresses, real ASNs or personal data.
- English for technical content; Arabic summaries are welcome and encouraged.
- Commit messages: imperative mood, describing *what and why* (`Add OSPF NSSA lab with type-7 translation fault`).

## Code of conduct

Be respectful and constructive. Assume good intent; focus reviews on technical accuracy and learner value.
