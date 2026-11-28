# Security Policy

## Scope

This repository contains **educational lab material**. Configurations are
designed for isolated lab environments and use placeholder secrets
(`CHANGE_ME_LAB_ONLY`), documentation IP ranges (RFC 5737 / RFC 3849) and
private ASNs. Before reusing any configuration in production, review it against
your organisation's standards and replace every placeholder.

## Reporting a problem

If you find a committed secret, personal data, or a script that could cause
damage when run as documented, please open a GitHub issue **without** including
the secret itself (say which file and line), or contact the maintainer through
the GitHub profile. It will be removed, and the history rewritten if necessary.

## Safeguards in this repository

- `tools/check_secrets.py` runs in CI on every push and pull request.
- PowerShell scripts support `-WhatIf` and never accept plaintext passwords.
- Automation scripts read credentials from environment variables or prompts and offer offline/dry-run modes.
- Labs that inject faults keep the broken state in clearly named `configs/initial/` or `broken/` directories.

## Safe lab practice

- Run labs on isolated virtual networks, never on a production LAN.
- Use evaluation licences and legally obtained images only.
- Snapshot VMs before running scripts that change AD, DNS, DHCP or firewall state.
