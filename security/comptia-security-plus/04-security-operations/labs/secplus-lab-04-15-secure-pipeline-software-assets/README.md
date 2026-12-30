# Lab 04-15 — Secure Build Pipeline, SBOM and Software Asset Control (8 Faults)

| Item | Value |
|---|---|
| Lab ID | `secplus-lab-04-15-secure-pipeline-software-assets` |
| Track / Module | Security — CompTIA Security+ — [04 Security Operations](../../README.md) |
| Level | 3 Advanced |
| Difficulty | Advanced |
| Estimated time | 360 minutes |
| Platforms | VirtualBox, Hyper-V, VMware Workstation (the gate runs on one Linux VM) |
| Requirements | Ubuntu 24.04 with Python 3.10+, Bandit and OpenSSL 3 (free); optional Gitea + act_runner, Syft/Grype or Dependency-Track, Docker/Podman, fapolicyd |
| Exam mapping | CompTIA Security+ SY0-801 — 4.1.c, 4.1.h, 4.1.n, 4.1.o, 4.1.q, 4.2.a–f, 4.3.a–e, 4.6.b, 4.6.e, 4.6.f |
| Validation status | The gate, deploy check and where-used query were **executed** while writing the lab (Python 3.13, Bandit 1.9.4, OpenSSL 3.0.13) on the faulty and final projects; that output is real. Gitea CI, container builds and fapolicyd enforcement are static review. Packages and advisories are fictitious |

## 1. Objective

- Build a release gate that **blocks** on secrets, SAST findings, vulnerable or unpinned dependencies, disallowed
  licences, an end-of-life base image and an unsigned artifact (4.1.n, 4.1.o, 4.3.a, 4.3.b).
- Produce an **SBOM** for every build and use SBOMs to **enumerate** where a vulnerable component runs (4.2.c, 4.3.b).
- Sign artifacts and enforce **application control** on the target: only signed, allow-listed hashes run (4.1.h).
- Treat the pipeline definition as **configuration management**: required steps cannot be disabled quietly (4.1.q).
- Cover software **acquisition** (supplier, licence), **ownership**, **monitoring** and **disposal** (end of support)
  (4.2.a, 4.2.b, 4.2.e, 4.2.f) and **patching** through rebuilds (4.1.c, 4.3.c, 4.3.d).
- Weigh automation benefits and considerations (4.6.b, 4.6.e, 4.6.f) and fix **eight faults**.

## 2. Scenario

A supplier advisory lands on Friday: `fastjsonx` below 2.4.1 allows code execution and is being exploited (KEV). The
security team must answer within an hour where it runs. Meanwhile the orders-api team wants to ship release 1.4.0 on a
pipeline that "has security scans". You discover the scans do not block anything.

## 3. Required Devices

| Device | Role | Image | vCPU / RAM | Free option |
|---|---|---|---|---|
| BUILD01 | Pipeline runner: Python, Bandit, OpenSSL | Ubuntu Server 24.04 | 2 / 4 GB | Yes |
| GIT01 (optional) | Gitea repository + CI | Ubuntu Server 24.04 | 2 / 2 GB | Yes |
| REPO01 (optional) | Artifact and SBOM store | Ubuntu Server 24.04 | 1 / 2 GB | Yes |
| SRV-APP01 (optional) | Production target with fapolicyd | Ubuntu Server 24.04 | 1 / 2 GB | Yes |

## 4. Topology

```mermaid
flowchart LR
    DEV["Developer push"] --> GIT01["GIT01 10.0.110.80<br/>Gitea"]
    GIT01 --> BUILD01["BUILD01 10.0.110.85<br/>pipeline_gate.py"]
    BUILD01 -->|"artifact + .sig + SBOM + allow-list entry"| REPO01["REPO01 10.0.110.86"]
    REPO01 --> SRV["SRV-APP01 10.0.110.40<br/>deploy_check.py · fapolicyd"]
    FEED["Advisory feed (KEV, vendor)"] -.-> BUILD01
    REPO01 -.->|"SBOM inventory"| SEC["Security: where_used.py"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway |
|---|---|---|---|
| SRV-APP01 | ens3 | 10.0.110.40/24 | 10.0.110.1 |
| GIT01 | ens3 | 10.0.110.80/24 | 10.0.110.1 |
| BUILD01 | ens3 | 10.0.110.85/24 | 10.0.110.1 |
| REPO01 | ens3 | 10.0.110.86/24 | 10.0.110.1 |

## 6. VLAN Table

| VLAN | Name | Subnet | Notes |
|---|---|---|---|
| 110 | SERVERS | 10.0.110.0/24 | All lab nodes; in production the build runner sits in its own segment with egress only to approved registries |

## 7. Configuration Files

| File | Purpose |
|---|---|
| [scripts/make_project.py](scripts/make_project.py) | Generates `orders-api` as `--variant faulty` (8 faults) or `final` |
| [configs/final/security-policy.json](configs/final/security-policy.json) | Allowed licences, CVSS/KEV blocking, approved base images, EOL runtimes, required steps |
| [data/advisories.json](data/advisories.json), [data/components.json](data/components.json) | Fictitious advisory feed and package metadata (licence, supplier, end of support) |
| [scripts/pipeline_gate.py](scripts/pipeline_gate.py) | The release gate (all stages, SBOM, reproducible build, signing, allow-list entry) |
| [scripts/deploy_check.py](scripts/deploy_check.py) | Target-side check: valid signature **and** allow-listed hash |
| [data/sbom-inventory.csv](data/sbom-inventory.csv), [data/deployments.csv](data/deployments.csv), [scripts/where_used.py](scripts/where_used.py) | Software inventory and "where used" query |

## 8. Implementation Steps

**Task 1 — Answer the advisory first (4.2.c, 4.3.b, 4.3.e)**

1. `python3 scripts/where_used.py data/sbom-inventory.csv data/deployments.csv data/advisories.json`
2. Report: which servers, which environment, which owner, and why the release candidate on `srv-test01` is affected too.
   Without SBOMs this answer would require logging in to every server.

**Task 2 — Run the gate on the inherited project**

1. `pip install bandit` (in a virtual environment), then
   `python3 scripts/make_project.py work --variant faulty`
2. `python3 scripts/pipeline_gate.py work --policy configs/final/security-policy.json --advisories data/advisories.json --components data/components.json --today 2026-12-30 --out build`
3. Group the 11 findings into the eight faults (section 11).

**Task 3 — Fix the project (4.1.o, 4.1.c, 4.1.q)**

1. Fix each fault in `work/` (code, requirements, settings, Dockerfile, pipeline) and re-run the gate after each.
2. Rotate the leaked token (in real life: revoke it at the provider, then remove it from history) and read it from the
   `API_TOKEN` environment variable / secret store.
3. Generate the signing key on BUILD01 and keep the private key off the shared file system:
   `openssl genpkey -algorithm ed25519 -out release.key && chmod 600 release.key && openssl pkey -in release.key -pubout -out release.pub`
4. Run the gate with `--signing-key release.key` until `RELEASE APPROVED`.

**Task 4 — Reproducibility and SBOM (4.2.c, 4.2.d)**

1. Run the gate twice into different output folders and compare the artifact hashes — they must be identical.
2. Open `orders-api-1.4.0.cdx.json`: component, version, purl, licence, supplier. Compare with the faulty build's SBOM
   where `tinyhttpd-lab` shows `UNPINNED (>=1.9)` — an SBOM is only as precise as the pins.
3. Optional: run Syft on the container image and Grype or Dependency-Track on the SBOM and compare.

**Task 5 — Application control on the target (4.1.h)**

1. Copy artifact, `.sig`, `release.pub` and `allowlist.sha256` to SRV-APP01 and run `deploy_check.py`.
2. Tamper with one byte of the artifact and run it again — `REFUSE`.
3. Enforce at execution time too: add the deployed files' hashes to a fapolicyd trust file (lab 04-01) so even a
   correctly signed but different binary cannot run.

**Task 6 — Ownership, monitoring and disposal (4.2.b, 4.2.e, 4.2.f)**

1. Every application in `deployments.csv` has an owner; every component in `components.json` has a supplier and an
   end-of-support date. Change `--today` to `2028-02-01` and run the gate again — what happens and why?
2. Decommissioning: when `orders-api 1.3.2` is replaced, remove its hashes from the allow list, archive its SBOM, and
   delete it from `deployments.csv`; explain why stale allow-list entries are a risk.

**Task 7 — Automation considerations (4.6.b, 4.6.e, 4.6.f)**

Benefits (consistent enforcement, speed, audit trail) versus considerations (complexity, cost, a single gate becoming a
single point of failure, technical debt in custom scripts, ongoing supportability, false positives slowing teams).

## 9. Verification

| # | Success criterion | Evidence |
|---|---|---|
| 1 | Where-used answer lists 3 servers for LABSA-2026-0007 with owners | `where_used.py` |
| 2 | Faulty project: `RELEASE BLOCKED: 11 finding(s)`, exit code 1 | Gate output |
| 3 | Fixed project: every stage PASS, artifact built, signed, allow-listed, exit code 0 | Gate output |
| 4 | Two builds produce the same SHA-256 | Two gate runs |
| 5 | `deploy_check.py` → `DEPLOY` for the original, `REFUSE` after tampering | Output |
| 6 | All eight faults named with fix | Answer key |
| 7 | With `--today 2028-02-01` the gate blocks on end of support | Gate output |

## 10. Expected Output

Real output while writing the lab:

```text
$ python3 scripts/where_used.py data/sbom-inventory.csv data/deployments.csv data/advisories.json
LABSA-2026-0007 fastjsonx < 2.4.1 (CVSS 9.1, KEV)
   srv-app01   production orders-api 1.3.2 uses fastjsonx 2.3.0 - owner Sales IT
   srv-app02   production orders-api 1.3.2 uses fastjsonx 2.3.0 - owner Sales IT
   srv-test01  test       orders-api 1.4.0-rc1 uses fastjsonx 2.3.0 - owner Sales IT
LABSA-2026-0012 tinyhttpd-lab < 1.9.0 (CVSS 5.3)
   srv-app01   production orders-api 1.3.2 uses tinyhttpd-lab 1.8.4 - owner Sales IT
   srv-app02   production orders-api 1.3.2 uses tinyhttpd-lab 1.8.4 - owner Sales IT

$ python3 scripts/pipeline_gate.py faulty ... --out build-faulty; echo "exit $?"
[pipeline] BLOCK
    - step 'sast' is non-blocking (continue-on-error)
    - step 'sign' is disabled
[secrets] BLOCK
    - possible hard-coded secret config/settings.ini:3
[sast] BLOCK
    - B602 HIGH: subprocess call with shell=True identified, security issue. (orders.py:6)
    - B324 HIGH: Use of weak MD5 hash for security. Consider usedforsecurity=False (orders.py:7)
[dependencies] BLOCK
    - fastjsonx==2.3.0: LABSA-2026-0007 CVSS 9.1 KEV - upgrade to 2.4.1
    - tinyhttpd-lab: not pinned ('>=1.9') - build not reproducible, SBOM version unknown
    - pdfgen-copyleft: licence GPL-3.0-only not allowed
[container] BLOCK
    - base image python:3.8 not on the approved list
    - base image python:3.8: runtime end of life 2024-10-07
    - container runs as root (no USER)
[sbom] written orders-api-1.4.0.cdx.json
RELEASE BLOCKED: 11 finding(s); artifact not built or signed
exit 1

$ python3 scripts/pipeline_gate.py final ... --out build --signing-key release.key; echo "exit $?"
[pipeline] PASS
[secrets] PASS
[sast] PASS
[dependencies] PASS
[container] PASS
[sbom] written orders-api-1.4.0.cdx.json
[build] orders-api-1.4.0.tar.gz sha256 8d3567d33b7ebf0f379546d37a5027c3c0e173cb239c9653d9131f0562860a70
[sign] orders-api-1.4.0.tar.gz.sig (Ed25519)
RELEASE APPROVED: artifact, signature, SBOM and allow-list entry are in build
exit 0

$ python3 scripts/deploy_check.py build/orders-api-1.4.0.tar.gz --pubkey release.pub --allowlist build/allowlist.sha256
signature: valid; allow list: listed
DEPLOY
$ printf 'x' >> build/orders-api-1.4.0.tar.gz; python3 scripts/deploy_check.py ...
signature: INVALID or missing; allow list: NOT listed
REFUSE
```

A second build into another folder produced the same SHA-256 on the test machine. The hash depends on the generated
files and the zlib version, so your value may differ — what matters is that two builds on your runner match.

## 11. Troubleshooting Scenarios

| # | Fault | Gate evidence |
|---|---|---|
| F1 | Hard-coded API token in `config/settings.ini` | `[secrets]` |
| F2 | Command injection and weak hash in `app/orders.py` | `[sast]` B602, B324 |
| F3 | SAST step marked `continue-on-error: true` | `[pipeline]` |
| F4 | `fastjsonx==2.3.0` with a KEV advisory | `[dependencies]` |
| F5 | `tinyhttpd-lab>=1.9` not pinned | `[dependencies]`, SBOM `UNPINNED` |
| F6 | `pdfgen-copyleft` licence not allowed for this product | `[dependencies]` |
| F7 | `FROM python:3.8` (unapproved, end of life) and no `USER` | `[container]` |
| F8 | Signing step disabled — unsigned artifacts would reach production | `[pipeline]`, `deploy_check.py` REFUSE |

<details><summary>Answer key</summary>

| # | Fix | Lesson |
|---|---|---|
| F1 | Remove the value, read `API_TOKEN` from the environment/secret store, revoke and rotate the token, purge history | A secret in Git is compromised even after deletion |
| F2 | Argument list without a shell, input validation (`isdigit`), SHA-256 | SAST findings need code fixes, not suppression |
| F3 | Remove `continue-on-error` | A scan that cannot fail the build is a report, not a control |
| F4 | `fastjsonx==2.4.1`; rebuild and redeploy all three affected servers (where-used list) | Patching libraries means rebuilding and redeploying |
| F5 | Pin `tinyhttpd-lab==1.9.2` (and ideally hash-pin in a lock file) | Reproducibility and accurate SBOMs need exact versions |
| F6 | Replace with `pdfgen-permissive` (BSD-3-Clause) or get a legal decision | Licence compliance is part of acquisition |
| F7 | `FROM python:3.12-slim`, create and switch to a non-root user | Secure baselines apply to containers too; track runtime end of life |
| F8 | Enable signing; target accepts only signed, allow-listed hashes | Integrity from build to execution (application control) |

</details>

## 12. Final Solution

The final project (`make_project.py --variant final`) passes every stage. The gate refuses releases with secrets,
medium/high SAST findings, vulnerable (CVSS ≥ 7 or KEV) or unpinned dependencies, disallowed licences, unapproved or
end-of-life base images or root containers, and it builds reproducibly, signs with Ed25519, emits a CycloneDX SBOM and
an allow-list entry. Targets deploy only artifacts that are both validly signed and allow-listed and enforce execution
with fapolicyd. The SBOM inventory answers "where used" in seconds, and owners, suppliers and end-of-support dates drive
upgrades and decommissioning.

## 13. Lessons Learned

- Security steps must be able to stop a release; check the pipeline definition, not just the scanner list.
- SBOMs turn an advisory into a target list — but only with pinned versions.
- Patching modern software means rebuild, re-sign and redeploy.
- Signing plus allow-listing protects the path from build server to execution.
- Every software asset has an owner, a supplier, a licence and an end date.

## 14. Cleanup and Reset

1. Delete `work/`, `build*/` folders and the generated projects.
2. Securely delete the lab signing key: `shred -u release.key` (keep nothing secret in the repository).
3. SRV-APP01: remove the lab artifact, allow-list entries and fapolicyd trust entries; `fapolicyd-cli --update`.
4. GIT01: delete the lab repository and CI runner registration.
