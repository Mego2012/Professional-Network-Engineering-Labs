# 10 — GitOps CI Pipeline for Network Configuration

| Item | Value |
|---|---|
| Tooling | Git, GitHub Actions, Python 3.10+, Jinja2, PyYAML, yamllint, ruff |
| Devices | Cisco IOS access switches (configs rendered, not pushed, by default) |
| Offline demo | Yes — everything except the optional deploy job runs without devices |
| Changes devices? | No (the example deploy job only diffs) |
| Validation status | Static review + offline unit tests; the workflow is an example and is not executed in this repository |

## Purpose

GitOps applies software-engineering discipline to the network: the **desired
state lives in Git as data**, every change is a pull request, automated checks
gate the merge, and a pipeline — not a person with a console cable — produces
the configuration.

```mermaid
flowchart LR
    DEV[Engineer edits<br/>data/devices/*.yml] --> PR[Pull request]
    PR --> CI{{"CI: yamllint + ruff + pytest<br/>render_configs.py<br/>config_audit.py --fail-on high"}}
    CI -- fail --> FIX[Fix and push again]
    CI -- pass --> REVIEW[Peer review<br/>CODEOWNERS approval]
    REVIEW --> MERGE[Merge to main]
    MERGE --> APPROVE[Environment 'production'<br/>manual approval]
    APPROVE --> DEPLOY[Deploy job on self-hosted runner<br/>diff / push in change window]
```

This project contains the pieces:

| Path | Role |
|---|---|
| [`data/common.yml`](data/common.yml) | Site-wide values: VLANs, NTP, syslog, management ACL |
| [`data/devices/`](data/devices/) | One YAML file per switch |
| [`templates/access-switch.j2`](templates/access-switch.j2) | Hardened access-switch template |
| [`render_configs.py`](render_configs.py) | Validates data, renders `rendered/<HOST>.cfg`, `--check` detects drift |
| [`examples/network-ci.yml`](examples/network-ci.yml) | **Example** GitHub Actions workflow (not under `.github/`, so it never runs here) |
| [`../02-config-audit`](../02-config-audit/README.md) | Compliance policy reused as a CI gate |

## Requirements

- Python 3.10+, `pip install -r requirements.txt` (plus `yamllint`, `ruff` for the lint step).
- For the real pipeline: a GitHub repository, Actions enabled, and — only for
  deployment — a self-hosted runner inside the management network.

## Usage

Offline, exactly what CI does:

```bash
cd automation/10-gitops-ci-pipeline
yamllint -s data examples
python3 render_configs.py -o rendered                      # validate + render
python3 ../02-config-audit/config_audit.py -c rendered -o /tmp/audit --fail-on high
python3 -m pytest -q tests
python3 render_configs.py --check -o sample-output         # are committed configs current?
```

Making a change the GitOps way:

```bash
git switch -c feature/hq-asw1-desk-2f-03
$EDITOR data/devices/HQ-ASW1.yml          # add an access port
python3 render_configs.py -o rendered && python3 ../02-config-audit/config_audit.py -c rendered --fail-on high
git commit -am "HQ-ASW1: add desk 2F-03 on Gi0/3 (CHG0001234)"
git push -u origin feature/hq-asw1-desk-2f-03                 # open a pull request
```

Live deployment (optional, after merge): the `deploy` job in the example
workflow runs on a self-hosted runner, requires approval of the `production`
environment, and in this example only **diffs** rendered vs running configs using
[06-config-diff](../06-config-diff/README.md). Pushing could use
[07-vlan-deployment-ansible](../07-vlan-deployment-ansible/README.md) or NAPALM
`load_replace_candidate` + `compare_config` + `commit_config`.

### Branch protection and review flow

Configure on the `main` branch (Settings → Branches → Branch protection rules or Rulesets):

| Setting | Why |
|---|---|
| Require a pull request before merging, ≥ 1 approval | Four-eyes principle for every network change |
| Require review from Code Owners | e.g. `/data/ @network-core-team`, `/templates/ @network-architects` in `CODEOWNERS` |
| Dismiss stale approvals on new commits | Approval covers exactly what is merged |
| Require status checks: *Lint data, render configs, audit compliance* | A failing audit blocks merge |
| Require branches to be up to date | Checks ran against the latest `main` |
| Require linear history / signed commits (optional) | Clean audit trail |
| Do not allow bypass; restrict force-push and deletion | Nobody rewrites the change history |

Environments: create `production` with required reviewers and a wait timer;
store `NET_USERNAME`/`NET_PASSWORD` as **environment secrets**, so they are
available only to the approved deploy job and never to pull requests from forks.

## Sample Input

- [`data/common.yml`](data/common.yml), [`data/devices/HQ-ASW1.yml`](data/devices/HQ-ASW1.yml),
  [`data/devices/HQ-ASW2.yml`](data/devices/HQ-ASW2.yml)
- [`templates/access-switch.j2`](templates/access-switch.j2)

## Sample Output

[`sample-output/HQ-ASW1.cfg`](sample-output/HQ-ASW1.cfg) and
[`sample-output/HQ-ASW2.cfg`](sample-output/HQ-ASW2.cfg) are the configurations
rendered from the sample data (representative — regenerate with
`python3 render_configs.py -o sample-output`). Both score 100 % against the
project 02 policy:

```text
HQ-ASW1      passed=14  failed=0   score=100.0%
HQ-ASW2      passed=14  failed=0   score=100.0%
```

## Safe Execution

- **Secrets never enter Git.** Templates emit the placeholder `CHANGE_ME_LAB_ONLY`;
  real secrets are injected at deploy time from a vault or environment secret.
- **Validation before rendering:** VLAN ranges/reserved IDs, gateway inside the
  management subnet, every referenced VLAN defined, no interface used twice.
  Jinja2 `StrictUndefined` turns a typo in a variable name into a hard error.
- **Least privilege in CI:** `permissions: contents: read`; pull-request jobs have
  no device access and no secrets; deployment runs only from `main`, only after
  manual approval, only on a runner in the management network.
- **Timeouts and concurrency:** `timeout-minutes` on every job and a concurrency
  group so two pipelines never deploy at once.
- The example deploy step ends with `|| true` because `config_diff.py` exits 1
  when it finds differences — that is information, not failure.

## Tests

`tests/test_gitops_render.py`: rendering, validation errors, `--check` drift
detection, StrictUndefined behaviour, and that every rendered config passes the
02-config-audit policy (the same gate CI applies).
