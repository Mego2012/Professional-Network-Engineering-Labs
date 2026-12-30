# Lab 05-12 — Ethical Phishing Simulation and Targeted Training

| Item | Value |
|---|---|
| Lab ID | `secplus-lab-05-12-phishing-simulation-and-targeted-training` |
| Track / Module | Security — CompTIA Security+ — [05 Security Program Management and Oversight](../../README.md) |
| Level | 2 Intermediate |
| Difficulty | Intermediate |
| Estimated time | 210 minutes |
| Platforms | VirtualBox, Hyper-V, VMware Workstation |
| Requirements | Ubuntu Server 24.04 + Docker (GoPhish, MailHog — open source), Ubuntu 24.04 Desktop + Thunderbird + Python 3; all free |
| Exam mapping | CompTIA Security+ SY0-801 V8 — 5.6.a–5.6.d, 5.5.g |
| Validation status | Static review — `campaign_analysis.py` was run here on the synthetic event exports; GoPhish/MailHog were not deployed here; GoPhish column and event names are modelled on its raw-events export and must be checked against your version |

> **Ethics and legal note:** run simulations only against mailboxes you own in an isolated lab. In a real
> organisation a simulation needs written approval, HR involvement and rules like those in
> [data/campaign-approval.md](data/campaign-approval.md). Never capture passwords, never imitate real third-party
> brands, and never use results for discipline. Sending deceptive e-mail to people outside an approved programme
> may be illegal.

## 1. Objective

- Plan a simulation as part of an awareness programme: approval, rules, audience, content limits.
- Deploy a simulation platform and a mail catcher on an isolated segment.
- Deliver **just-in-time** learning (training page on click) and measure behaviour — a **behavioural test**.
- Report **metrics** (open, click, submit, report, time-to-report) and a **managerial report** by department.
- Generate **corrective** (LMS or **one-to-one**) and **targeted** (self-service portal) assignments; identify
  repeat behaviour for **personnel behaviour risk** follow-up.
- Cover the training topics the campaign exposes: social engineering, BEC, situational awareness, emerging threats.

## 2. Scenario

After the programme design in lab 05-06, *Example Logistics Ltd* (fictional) runs its November simulation: a parcel
notice from an outside domain, sent to 25 lab mailboxes. The CISO wants the report within a week and training
assignments imported into the LMS automatically. A September campaign already ran (its export is in `data/`).

## 3. Required Devices

| Device | Role | Suggested image | vCPU / RAM | Qty | Free option |
|---|---|---|---|---|---|
| SIM01 | GoPhish + MailHog | Ubuntu Server 24.04 LTS + `docker.io` + compose plugin | 2 / 4 GB | 1 | Yes |
| CLIENT01 | Lab user + analyst | Ubuntu 24.04 LTS Desktop + Thunderbird + Python 3 | 2 / 4 GB | 1 | Yes |
| GRC-NET | Isolated segment | VirtualBox internal network / Hyper-V private switch | — | 1 | Yes |

## 4. Topology

```mermaid
flowchart LR
    S["SIM01 10.0.105.70/24<br/>GoPhish admin :3333, landing :8080<br/>MailHog SMTP :1025, UI :8025"] --- N(("GRC-NET<br/>10.0.105.0/24<br/>no Internet"))
    C["CLIENT01 10.0.105.71/24<br/>Thunderbird / MailHog UI<br/>campaign_analysis.py"] --- N
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| SIM01 | ens3 | 10.0.105.70/24 | Simulation platform; temporary NAT only for `docker compose pull` |
| CLIENT01 | ens3 | 10.0.105.71/24 | User and analyst |

## 6. VLAN Table

Not applicable — single isolated untagged segment.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [scripts/docker-compose.yml](scripts/docker-compose.yml) | GoPhish and MailHog bound to 10.0.105.70 only |
| [scripts/campaign_analysis.py](scripts/campaign_analysis.py) | Rates, timing, departments, repeat clickers, LMS assignment CSV |
| [data/email-template.html](data/email-template.html) | Benign simulation e-mail |
| [data/landing-training-page.html](data/landing-training-page.html) | Training page shown on click |
| [data/campaign-approval.md](data/campaign-approval.md) | Approval and rules |
| [data/staff.csv](data/staff.csv), [data/events-2026-09.csv](data/events-2026-09.csv), [data/events-2026-11.csv](data/events-2026-11.csv) | Synthetic staff list and raw-event exports |
| [solution/campaign-report.md](solution/campaign-report.md) | Answer key |

## 8. Implementation Steps

**Task 1 — Approval (5.6.a)**

Sign [data/campaign-approval.md](data/campaign-approval.md). Decide who is told in advance (HR, staff representative,
SOC — so the reports are triaged as a simulation), and who is not (targets).

**Task 2 — Deploy (SIM01)**

```bash
sudo apt install -y docker.io docker-compose-v2
sudo docker compose -f docker-compose.yml pull      # with temporary NAT, then remove NAT
sudo docker compose -f docker-compose.yml up -d
sudo docker compose -f docker-compose.yml logs gophish | grep -i password   # initial admin password
```

Log in to `https://10.0.105.70:3333` (self-signed certificate) and change the admin password at once.

**Task 3 — Build the campaign in GoPhish**

1. *Sending profile*: SMTP host `10.0.105.70:1025` (MailHog), from `Depot Services <parcel-desk@example.net>`.
2. *Users & groups*: import `data/staff.csv` (GoPhish expects columns First Name, Last Name, Email, Position —
   map `department` to Position).
3. *Email template*: paste `data/email-template.html`.
4. *Landing page*: paste `data/landing-training-page.html`; leave **Capture Submitted Data** off for the first run
   (or on with **Capture Passwords** off), so no secrets are stored.
5. *Campaign*: URL `http://10.0.105.70:8080`, launch.

**Task 4 — Act as users (5.5.g)**

In the MailHog UI (`http://10.0.105.70:8025`) or Thunderbird, open a few messages, click some links, and "report"
one message (in the lab, use GoPhish's report endpoint or mark the result as reported). Watch the GoPhish dashboard.

**Task 5 — Analyse (5.6.c)**

Export *Raw Events* to CSV from the campaign page (or use the supplied November file) and run:

```bash
python3 scripts/campaign_analysis.py data/events-2026-11.csv --staff data/staff.csv \
    --previous data/events-2026-09.csv --assign assignments.csv
```

Answer: why does the warning about `old.user@` matter? Which group submitted data? Did reports arrive before the first
click? Who gets one-to-one coaching and why?

**Task 6 — Training and reporting (5.6.a, 5.6.b, 5.6.d)**

Import `assignments.csv` into the LMS (lab 05-06 optional Moodle). Write the managerial report per department with
aggregates only. Choose the next campaign's theme from emerging topics (QR-code phishing, voice-cloning callback).

## 9. Verification

| Check | Expected |
|---|---|
| Isolation | `sudo ss -tlnp` on SIM01 shows listeners only on 10.0.105.70; no default route during the campaign |
| Delivery | 25 messages in MailHog; none left the lab |
| No secrets stored | GoPhish result details show no password fields |
| Analysis | Supplied data: clicked 28%, submitted 8%, reported 16%; 8 assignments (7 corrective, 4 one-to-one) |
| Report | Department aggregates, actions, next theme |

## 10. Expected Output

Real output on the supplied November export:

```text
Targets: 25  (WARNING: 1 address(es) not in staff list: old.user@corp.example.com)
  Email Opened     16    64%
  Clicked Link      7    28%
  Submitted Data    2     8%
  Email Reported    4    16%
  Median time to first click: 179 min; to report: 166 min
  First click after 90 min, first report after 134 min -> the first click came before any report
By department (click / submit / report):
  Finance      n=5     40%   40%   20%
  HR           n=2      0%    0%   50%
  IT           n=3     33%    0%   33%
  Operations   n=8     12%    0%    0%
  Sales        n=6     50%    0%   17%
  UNKNOWN      n=1      0%    0%    0%
Training assignments: 8 (7 corrective, 4 one-to-one)
Assignments written to assignments.csv (import into the LMS)
```

```text
$ cat assignments.csv
email,type,delivery,reason
finance1@corp.example.com,corrective,one-to-one,Submitted data in simulation
finance2@corp.example.com,targeted,self-service portal,High-exposure role did not report
finance3@corp.example.com,corrective,lms,Submitted data in simulation
it2@corp.example.com,corrective,one-to-one,Clicked link in simulation (repeat)
operations4@corp.example.com,corrective,one-to-one,Clicked link in simulation (repeat)
sales1@corp.example.com,corrective,one-to-one,Clicked link in simulation (repeat)
sales3@corp.example.com,corrective,lms,Clicked link in simulation
sales5@corp.example.com,corrective,lms,Clicked link in simulation
```

## 11. Troubleshooting Scenarios

| # | Fault | Symptom | Root cause | Fix |
|---|---|---|---|---|
| 1 | Sending profile host `localhost:1025` | GoPhish shows "Error" per recipient | Inside the GoPhish container, localhost is the container itself | Use `10.0.105.70:1025` (or the compose service name `mailhog:1025`) |
| 2 | Campaign URL `http://localhost` | Links in MailHog open nothing on CLIENT01 | URL must be reachable from the user's machine | `http://10.0.105.70:8080` |
| 3 | Stale group member (in data) | `WARNING ... not in staff list` | Target group maintained by hand | Build groups from the HR feed before every campaign |
| 4 | "Capture Passwords" left on | Passwords stored in GoPhish results | Default thinking "more data is better" | Turn off; delete the campaign data; report the near-miss |
| 5 | Open rate 0% | Clients block remote images | Open tracking uses an image pixel | Use clicks and reports, not opens, as metrics |

## 12. Final Solution

A signed approval, an isolated GoPhish/MailHog stack, a campaign with a training page and no password capture, the
analysis showing Finance and Sales as focus groups and a late first report, eight LMS assignments and a department
report. See [solution/campaign-report.md](solution/campaign-report.md).

## 13. Lessons Learned

- A simulation is a behavioural test inside a programme, with approval, ethics and a learning purpose.
- Report rate and time-to-first-report are the metrics that protect the company.
- Repeat behaviour deserves one-to-one support; first-time clicks get short just-in-time training.
- Target lists, template content and data handling are where simulations go wrong.

## 14. Cleanup and Reset

1. `sudo docker compose -f docker-compose.yml down -v` on SIM01 (removes containers and campaign data).
2. Delete `assignments.csv` and exported results; revert SIM01 and CLIENT01 snapshots.
