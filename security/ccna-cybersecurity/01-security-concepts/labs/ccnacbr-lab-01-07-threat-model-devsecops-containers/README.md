# Lab 01-07 — Threat Model and DevSecOps Pipeline for a Containerised Cloud Service

| Item | Value |
|---|---|
| Lab ID | `ccnacbr-lab-01-07-threat-model-devsecops-containers` |
| Track / Module | Security — CCNA Cybersecurity — [01 Security Concepts](../../README.md) |
| Level | 2 Intermediate |
| Difficulty | Advanced |
| Estimated time | 210 minutes |
| Platforms | Ubuntu 24.04 VM with Docker (VirtualBox, VMware Workstation, Hyper-V) or a physical Linux host |
| Requirements | Docker Engine + compose plugin, Trivy, Gitleaks, Hadolint, bandit — all free; Internet for images and the Trivy DB; no cloud account |
| Exam mapping | CCNA Cybersecurity 200-201 v1.2 — 1.1, 1.2.e, 1.2.f, 1.3.h, 1.3.i, 1.4.a–d, 1.5, 1.7.a–g |
| Validation status | Static review — Docker, Trivy, Gitleaks and Hadolint steps not executed. bandit 1.9 and the CVSS calculator were executed on these files while writing the lab; that output is real. Other tool output is representative |

> **Safety:** `app/app.py` is deliberately vulnerable. Run it only inside the lab VM, bound to the VM, never exposed
> to a real network. The Terraform files are scanned, never applied.

## 1. Objective

- Draw a data-flow diagram with **trust boundaries** for a containerised API with a cloud storage bucket and produce a
  **STRIDE threat model** (1.3.h).
- Separate **threat, vulnerability, exploit and risk** for each finding and choose a treatment (1.4.a–d).
- Build a local **DevSecOps** pipeline with six gates — secret scan, SAST, SCA, Dockerfile lint, IaC scan, image scan —
  and make it fail and pass for the right reasons (1.3.i).
- Harden the **container** image and runtime and compare container isolation with a VM (1.2.e).
- Fix a **cloud** deployment misconfiguration before it is deployed and state who is responsible under the shared
  responsibility model (1.2.f).
- Score the findings with **CVSS v3.1** base, temporal and environmental metrics (1.7.a–g) and map every control to a
  **defense-in-depth** layer and a **CIA** property (1.5, 1.1).

## 2. Scenario

The finance-tools team built *invoice-api*: a Flask service in a container that serves invoices and exports them to a
cloud bucket. It goes live next week. The SOC wants it threat-modelled and wants security gates in the build so that
the same mistakes cannot return. You receive the repository as it is today (`app/`, `iac/`) and must deliver a threat
model, a pipeline, fixes, and a scored finding list for the risk owner.

## 3. Required Devices

| Device | Role | Image | Free option | Qty |
|---|---|---|---|---|
| DEV01 | Developer / CI host | Ubuntu 24.04 LTS, 2 vCPU / 4 GB, 20 GB disk | Yes | 1 |

Install on DEV01: `sudo apt install -y docker.io docker-compose-v2 python3-venv git`; `bandit` in a virtual
environment; Trivy, Gitleaks and Hadolint from their official GitHub release pages (single binaries in
`/usr/local/bin`). Add your user to the `docker` group (log out and in).

## 4. Topology

```mermaid
flowchart LR
    subgraph DEV01["DEV01 (lab VM)"]
      direction LR
      GIT["Git repo ~/lab0107"] --> PIPE["pipeline.sh<br/>gitleaks · bandit · trivy fs · hadolint · trivy config · trivy image"]
      PIPE --> IMG["Image lab/invoice-api"]
      IMG --> CT["Container invoice-api<br/>127.0.0.1:8080"]
    end
    CT -. "exports (designed, not deployed)" .-> S3["Cloud bucket<br/>iac/main.tf"]
```

Application data flow used for the threat model:

```mermaid
flowchart LR
    U["Finance user<br/>(browser)"] -->|"HTTPS + X-User header"| API["invoice-api container"]
    API -->|"SQL"| DB[("SQLite /data")]
    API -->|"shell: sqlite3 export"| SH["/bin/sh in container"]
    API -->|"PUT export"| BKT[("Cloud bucket")]
    API -.->|"docker.sock mount"| HOST["Docker host"]
    subgraph TB1["Trust boundary: container"]
      API; DB; SH
    end
    subgraph TB2["Trust boundary: cloud account"]
      BKT
    end
```

## 5. IP Addressing Table

| Endpoint | Address | Notes |
|---|---|---|
| DEV01 | DHCP / any | Lab VM |
| invoice-api (insecure compose) | 0.0.0.0:8080 on DEV01 | Published on every interface — a finding |
| invoice-api (fixed compose) | 127.0.0.1:8080 on DEV01 | Local only; production would sit behind an authenticating reverse proxy |
| Build host SSH (fixed IaC) | 198.51.100.0/28 | Documentation range standing in for the VPN egress |

## 6. VLAN Table

Not applicable — single VM; container networking uses the default Docker bridge.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [app/app.py](app/app.py), [app/requirements.txt](app/requirements.txt), [app/Dockerfile](app/Dockerfile), [app/docker-compose.yml](app/docker-compose.yml) | Insecure starting point |
| [app/fixed/](app/fixed/) (`app.py`, `requirements.txt`, `Dockerfile`, `docker-compose.yml`), [app/seed_db.py](app/seed_db.py), [app/.dockerignore](app/.dockerignore) | Corrected code, pins, image and runtime |
| [iac/main.tf](iac/main.tf) / [iac/fixed/main.tf](iac/fixed/main.tf) | Cloud bucket and security group: insecure / corrected |
| [scripts/pipeline.sh](scripts/pipeline.sh) | Six security gates; `insecure` or `fixed` mode; reports in `reports/` |
| [data/findings-cvss.csv](data/findings-cvss.csv) | Finding vectors for the CVSS step (scored with lab 01-03's [cvss31.py](../ccnacbr-lab-01-03-cvss-scoring-basics/scripts/cvss31.py)) |

## 8. Implementation Steps

**Task 1 — Prepare a repository**

```bash
cp -r ccnacbr-lab-01-07-threat-model-devsecops-containers ~/lab0107 && cd ~/lab0107
git init -q && git add . && git commit -qm "invoice-api as received"
```

**Task 2 — Threat model (1.3.h, 1.4.a–d, 1.1)**

1. Using the data-flow diagram in section 4, list every element (user, API, DB, shell, bucket, Docker host) and every
   flow that crosses a trust boundary.
2. For each element apply STRIDE. Write at least 12 threats in a table: *element, STRIDE letter, threat, the
   vulnerability that enables it, a possible exploit, CIA property, mitigation*. Hints: the `X-User` header,
   `/invoice/<id>`, `/search`, `/export`, `debug=True`, `privileged` + `docker.sock`, `acl = public-read`, SSH from
   `0.0.0.0/0`.
3. Rate each threat qualitatively (likelihood × impact) and pick the top five to fix first.

**Task 3 — Run the pipeline on the insecure code (1.3.i)**

```bash
cd ~/lab0107
docker build -t lab/invoice-api:dev app            # insecure image, needed for the image gate
./scripts/pipeline.sh insecure
```

Read every file in `reports/`. Map each finding to a threat from Task 2. Which threats did *no* tool find
(spoofing via `X-User`, the IDOR)? Those need design review, tests or DAST — tools do not replace threat modelling.

**Task 4 — Container and VM isolation (1.2.e)**

1. Start the insecure service: `docker compose -f app/docker-compose.yml up -d`.
2. Inspect what an attacker who gets code execution inside the container would have:

   ```bash
   docker exec app-invoice-api-1 id
   docker exec app-invoice-api-1 grep CapEff /proc/1/status
   docker exec app-invoice-api-1 ls -l /var/run/docker.sock
   docker inspect app-invoice-api-1 --format 'privileged={{.HostConfig.Privileged}} ro={{.HostConfig.ReadonlyRootfs}}'
   ```

   Root user, full capabilities, privileged, and the Docker API socket: control of the socket is control of the host.
   Do **not** go further than listing the socket.
3. Write three differences between this container and the same app in its own VM (kernel shared vs separate, escape
   surface, start-up time and evidence lifetime).
4. `docker compose -f app/docker-compose.yml down`.

**Task 5 — Fix code, dependencies, image and runtime**

1. Compare `app/app.py` with `app/fixed/app.py` (`diff -u`). Note the authorisation check, parameterised SQL,
   no shell, no debug, local bind by default.
2. Build and run the hardened version:

   ```bash
   docker build -f app/fixed/Dockerfile -t lab/invoice-api:fixed app
   docker compose -f app/fixed/docker-compose.yml up -d --build
   docker exec fixed-invoice-api-1 id                         # uid=10001
   docker exec fixed-invoice-api-1 grep CapEff /proc/1/status # 0000000000000000
   docker exec fixed-invoice-api-1 touch /app/x               # Read-only file system
   curl -s -o /dev/null -w '%{http_code}\n' -H 'X-User: alice' http://127.0.0.1:8080/invoice/1   # 401: X-User ignored
   curl -s -H 'X-Authenticated-User: bob' http://127.0.0.1:8080/invoice/1   # not found: invoice 1 is alice's
   ```

   In the lab no reverse proxy exists, so you send `X-Authenticated-User` yourself to play the proxy's role; in
   production only the proxy may set it.

3. Run `./scripts/pipeline.sh fixed`. All gates must pass. If the image gate fails on a CRITICAL in the base image,
   rebuild with a newer `python:3.12-slim` digest and record it.

**Task 6 — Cloud deployment (1.2.f)**

1. Read `iac/main.tf` and the `iac` report. Explain in two sentences what an Internet user could do with the bucket and
   the security group.
2. Compare with `iac/fixed/main.tf`: public access block, encryption, versioning, SSH only from the VPN egress range.
3. For a bucket in IaaS/PaaS storage, list what the provider secures and what remains yours (bucket policy, ACLs,
   encryption choice, logging, identities). Scanning IaC in CI is the shift-left form of CSPM.

**Task 7 — CVSS and risk (1.7, 1.4)**

```bash
python3 ../ccnacbr-lab-01-03-cvss-scoring-basics/scripts/cvss31.py --csv data/findings-cvss.csv
```

(Adjust the path if you copied only this lab.) For F1, F5 and F6 explain each environmental change: F1 behind the VPN
(MAV:A) with High confidentiality/integrity requirements, F6 holding personal data (CR:H) — why does its environmental
score *rise* from 7.5 to 8.9? — and F5 where only administrators can reach the container (MPR:H). Write the risk
register entry for each: threat, vulnerability, exploit, CVSS (env), likelihood, impact, treatment.

**Task 8 — Defense in depth (1.5)**

Build a table of layers — design (threat model), code (SAST), dependencies (SCA), image (Dockerfile lint, image scan),
runtime (non-root, read-only, no capabilities, no socket), network (local bind, reverse proxy, security group),
cloud (public access block, encryption) and secrets (secret scanning) — with the gate or control at each and what
it would have stopped.

**Task 9 — Fault hunt**

Commit the fixed state (`git commit -qam fixed`), then apply the faults in section 11 one at a time and diagnose.

## 9. Verification

| # | Success criterion | Check |
|---|---|---|
| 1 | Threat model has ≥ 12 STRIDE threats covering all six letters and every trust-boundary flow | Peer review against section 12 |
| 2 | Insecure pipeline: `BUILD FAILED`, with FAIL on at least sast, sca, dockerfile and iac | `./scripts/pipeline.sh insecure` |
| 3 | Fixed pipeline: `BUILD PASSED` (image gate PASS or a documented base-image exception) | `./scripts/pipeline.sh fixed` |
| 4 | Fixed container: uid 10001, `CapEff` all zero, read-only root, no `docker.sock`, port bound to 127.0.0.1 | Task 5 commands; `ss -tln | grep 8080` |
| 5 | Spoofed header no longer works; cross-user invoice read returns 404 | Task 5 `curl` |
| 6 | CVSS: F1 env 7.4, F5 env 8.4, F6 env 8.9 | `cvss31.py --csv` |
| 7 | All five faults found and fixed with evidence | Notes vs answer key |

## 10. Expected Output

Real output (bandit 1.9 on the insecure app; CVSS calculator):

```text
$ bandit -q -r -f custom --msg-template "{relpath}:{line}: {test_id} [{severity}/{confidence}] {msg}" app
app.py:8: B404 [LOW/HIGH] Consider possible security implications associated with the subprocess module.
app.py:35: B608 [MEDIUM/MEDIUM] Possible SQL injection vector through string-based query construction.
app.py:44: B602 [HIGH/HIGH] subprocess call with shell=True identified, security issue.
app.py:44: B608 [MEDIUM/LOW] Possible SQL injection vector through string-based query construction.
app.py:50: B201 [HIGH/MEDIUM] A Flask app appears to be run with debug=True, which exposes the Werkzeug debugger and allows the execution of arbitrary code.
app.py:50: B104 [MEDIUM/MEDIUM] Possible binding to all interfaces.

$ python3 cvss31.py --csv data/findings-cvss.csv
id                 base  temp   env  severity(env)  vector
F1-export-cmdi      8.8   8.8   8.8  High           CVSS:3.1/AV:N/AC:L/PR:L/UI:N/S:U/C:H/I:H/A:H
F2-invoice-idor     6.5   6.5   6.5  Medium         CVSS:3.1/AV:N/AC:L/PR:L/UI:N/S:U/C:H/I:N/A:N
F3-search-sqli      8.1   8.1   8.1  High           CVSS:3.1/AV:N/AC:L/PR:L/UI:N/S:U/C:H/I:H/A:N
F4-debug-console    9.8   9.8   9.8  Critical       CVSS:3.1/AV:N/AC:L/PR:N/UI:N/S:U/C:H/I:H/A:H
F5-docker-sock      9.9   9.9  10.0  Critical       CVSS:3.1/AV:N/AC:L/PR:L/UI:N/S:C/C:H/I:H/A:H
F6-public-bucket    7.5   7.5   7.5  High           CVSS:3.1/AV:N/AC:L/PR:N/UI:N/S:U/C:H/I:N/A:N
F1-env              8.8   8.2   7.4  High           CVSS:3.1/AV:N/AC:L/PR:L/UI:N/S:U/C:H/I:H/A:H/E:F/RL:O/RC:C/CR:H/IR:H/AR:M/MAV:A
F6-env              7.5   7.2   8.9  High           CVSS:3.1/AV:N/AC:L/PR:N/UI:N/S:U/C:H/I:N/A:N/E:H/RL:O/RC:C/CR:H/IR:L/AR:L
F5-env              9.9   9.2   8.4  High           CVSS:3.1/AV:N/AC:L/PR:L/UI:N/S:C/C:H/I:H/A:H/E:F/RL:O/RC:C/MPR:H
```

bandit reports nothing for `app/fixed/app.py` and `app/seed_db.py`.

Representative pipeline output (finding counts depend on the vulnerability database date):

```text
$ ./scripts/pipeline.sh insecure
PASS  secrets
FAIL  sast (see reports/sast.txt)
FAIL  sca (see reports/sca.txt)
FAIL  dockerfile (see reports/dockerfile.txt)
FAIL  iac (see reports/iac.txt)
FAIL  image (see reports/image.txt)
BUILD FAILED

$ head -4 reports/dockerfile.txt
app/Dockerfile:2 DL3006 warning: Always tag the version of an image explicitly
app/Dockerfile:3 DL3020 error: Use COPY instead of ADD for files and folders
app/Dockerfile:5 DL3042 warning: Avoid use of cache directory with pip. Use `pip install --no-cache-dir <package>`
app/Dockerfile:8 DL3025 warning: Use arguments JSON notation for CMD and ENTRYPOINT arguments

$ ./scripts/pipeline.sh fixed
PASS  secrets
PASS  sast
PASS  sca
PASS  dockerfile
PASS  iac
PASS  image
BUILD PASSED
```

`app/Dockerfile` pins `python:3.9` (a tag, but an old major line); hadolint's exact rule list and Trivy's findings
change over time. Treat them as evidence to read, not numbers to match.

## 11. Troubleshooting Scenarios

| # | Fault (apply on the fixed state) | Symptom |
|---|---|---|
| T1 | In `pipeline.sh` change the SCA gate to `--exit-code 0` and put back `flask==2.0.1` in `app/fixed/requirements.txt` | `BUILD PASSED` although `reports/sca.txt` lists HIGH vulnerabilities |
| T2 | Generate a fake key and commit it, then delete it in a second commit: `python3 -c "import secrets,string;print('AWS_ACCESS_KEY_ID=AKIA'+''.join(secrets.choice(string.ascii_uppercase+'234567') for _ in range(16)))" > app/config.env && git add -A && git commit -qm cfg && git rm -q app/config.env && git commit -qm rm` | Secrets gate FAILs although the file no longer exists |
| T3 | Add `user: "0"` under the service in `app/fixed/docker-compose.yml` | `docker exec ... id` shows `uid=0(root)`; Dockerfile still says `USER 10001` |
| T4 | Add `- /var/run/docker.sock:/var/run/docker.sock` under `volumes:` in the fixed compose file | Pipeline passes; container can reach the Docker API |
| T5 | Delete `app/.dockerignore`, create `app/reports/note.txt`, rebuild the insecure image | `trivy image --scanners secret lab/invoice-api:dev` or `docker run --rm lab/invoice-api:dev ls -a /app` shows `.git`/`reports` inside the image |

<details><summary>Answer key</summary>

| # | Evidence | Root cause | Fix and lesson |
|---|---|---|---|
| T1 | `grep exit-code scripts/pipeline.sh`; report shows findings | A gate that never fails is decoration | Restore `--exit-code 1`; protect pipeline files with code-owner review |
| T2 | `gitleaks detect` reports the commit hash and file path | Secret scanners read **history**; deleting a file does not remove it from earlier commits or from clones | Treat the key as exposed: revoke/rotate it (here it is fake), then purge history or record a reviewed baseline entry; add a pre-commit hook so it never lands |
| T3 | `docker inspect --format '{{.Config.User}}' fixed-invoice-api-1` → `0` | Runtime settings override image settings | Remove the override; enforce non-root with policy (admission control in Kubernetes, `--userns-remap` on Docker) |
| T4 | `docker inspect ... --format '{{json .Mounts}}'` lists `docker.sock` | Mounting the Docker socket gives root-equivalent control of the host; the image scanners cannot see runtime mounts | Remove the mount; add a runtime-configuration check (compose/Kubernetes manifest scan) to the pipeline |
| T5 | Files appear in `/app` inside the image | `ADD .`/`COPY .` copies the whole build context; secrets and history end up in image layers, which are hard to remove and get pushed to registries | Restore `.dockerignore`, copy only needed files (as in `fixed/Dockerfile`), add `--scanners secret` to the image gate |

</details>

## 12. Final Solution

**Threat model (excerpt of the expected 12+):**

| Element / flow | STRIDE | Threat → vulnerability | CIA | Mitigation |
|---|---|---|---|---|
| User → API | S | Spoof any user via client-controlled `X-User` | C, I | Identity from an authenticating proxy; strip client headers |
| `/invoice/<id>` | I | Read others' invoices (IDOR, no ownership check) | C | Owner check in query |
| `/search` | T / I | SQL injection via `q` | C, I | Parameterised SQL |
| `/export` → shell | E / T | Command injection via `fmt` | C, I, A | No shell; allow-list |
| Debug console | E | Werkzeug debugger → code execution | C, I, A | `debug=False` in all builds |
| API → Docker host | E | `privileged` + `docker.sock` → host takeover | C, I, A | Remove; non-root; no capabilities |
| API → bucket | I | Public-read exports | C | Public access block, encryption |
| Build host | S / E | SSH from 0.0.0.0/0 | C, I | Restrict to VPN egress, keys only |
| API (all) | R | No audit of who exported what | Accountability | Structured access logs to the SIEM |
| API (all) | D | No limits; one client exhausts the container | A | `pids_limit`, `mem_limit`, rate limiting at the proxy |
| Dependencies | E / T | Old Flask/Werkzeug with published vulnerabilities | C, I, A | SCA gate, update pins |
| Image | I | Build context leaks `.git`/reports into layers | C | `.dockerignore`, explicit `COPY` |

**Pipeline:** six gates in `pipeline.sh` fail the insecure build and pass the fixed one. **Container:** non-root
10001, read-only root, `cap_drop: ALL`, `no-new-privileges`, limits, no socket, local bind. **Cloud:** public access
block, KMS encryption, versioning, SSH only from 198.51.100.0/28. **CVSS (env):** F1 7.4, F5 8.4, F6 8.9 — F6 rises
because CR:H weights the confidentiality impact by 1.5 and an exploit is trivially available (E:H).

## 13. Lessons Learned

- Threat modelling finds design flaws (spoofing, IDOR) that scanners never report; scanners keep known flaw classes
  from coming back. You need both.
- A security gate only works if it can fail the build — and if the pipeline definition itself is protected.
- Container hardening is mostly *runtime* configuration; an image scan cannot see `privileged` or a socket mount.
- Cloud misconfigurations are cheapest to fix in the IaC before deployment; the customer side of the shared
  responsibility model includes every ACL and policy.
- Environmental CVSS can raise a score: protect what matters most to *you*.

## 14. Cleanup and Reset

1. `docker compose -f app/docker-compose.yml down; docker compose -f app/fixed/docker-compose.yml down`
2. `docker image rm lab/invoice-api:dev lab/invoice-api:fixed; docker builder prune -f`
3. `rm -rf ~/lab0107` (this also removes the fake key from T2 and all reports).
4. Optionally remove the tool binaries from `/usr/local/bin` and the bandit virtual environment.
