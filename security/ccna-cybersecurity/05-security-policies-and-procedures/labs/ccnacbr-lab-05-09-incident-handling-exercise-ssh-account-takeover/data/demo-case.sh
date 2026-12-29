#!/usr/bin/env bash
# Lab 05-09: replay a recorded exercise into a case journal (contains two deliberate process faults).
#   bash data/demo-case.sh /tmp/IR-2026-040.json
set -euo pipefail
CASE=${1:?usage: demo-case.sh <case.json>}
HERE=$(cd "$(dirname "$0")" && pwd)
C="python3 $HERE/../scripts/case.py --case $CASE"
rm -f "$CASE"
$C open "SSH account takeover on srv01" --data-class pii --at 2026-12-28T09:05:30Z
$C log preparation "Playbook PB-07 (account compromise) and jump kit verified at shift start" --at 2026-12-28T07:00:00Z
$C milestone first_malicious_activity --at 2026-12-28T09:02:10Z
$C milestone detected --at 2026-12-28T09:04:58Z
$C log detection_and_analysis "SIEM alert: multiple failed SSH logins then success for intern from 172.20.99.66" --at 2026-12-28T09:04:58Z
$C milestone responded --at 2026-12-28T09:05:30Z
$C log detection_and_analysis "auth.log: 3 failures, password success 09:02:38, publickey success 09:02:43 -> key added" --at 2026-12-28T09:09:00Z
$C log detection_and_analysis "Declared incident, severity High (valid account misuse, PII share readable)" --at 2026-12-28T09:11:00Z
$C notify ir-lead "Incident declared, severity High" --at 2026-12-28T09:11:30Z
$C notify system-owner "srv01 owner informed; approve isolation" --at 2026-12-28T09:12:00Z
$C log containment_eradication_recovery "Locked intern (usermod -L), killed sessions, blocked 172.20.99.66 on host firewall" --at 2026-12-28T09:14:00Z
$C milestone contained --at 2026-12-28T09:14:00Z
$C evidence "$HERE/evidence/auth-srv01.log" --volatile no --collector analyst-1 --at 2026-12-28T09:16:00Z
$C evidence "$HERE/evidence/ss-srv01.txt" --volatile yes --collector analyst-1 --at 2026-12-28T09:17:00Z
$C evidence "$HERE/evidence/audit-srv01.txt" --volatile no --collector analyst-1 --at 2026-12-28T09:18:00Z
$C notify legal "PII roster read and copied; breach assessment requested" --at 2026-12-28T09:40:00Z
$C log containment_eradication_recovery "Removed key from authorized_keys and intern crontab; disabled SSH password auth" --at 2026-12-28T09:45:00Z
$C milestone controlled --at 2026-12-28T10:30:00Z
$C log post_incident "Lessons learned held: weak password, no MFA on SSH, alert worked within 3 min" --at 2027-01-05T14:00:00Z
$C milestone closed --at 2027-01-05T15:00:00Z
$C classify E1 reconnaissance infrastructure "172.20.99.66 nmap -sV" 
$C classify E2 exploitation capability "hydra password guessing (valid account obtained)"
$C classify E3 installation capability "SSH key in authorized_keys + cron beacon"
$C classify E4 actions-on-objectives victim "intern account, /srv/hr/dummy-roster.csv (PII)"
$C classify E5 actions-on-objectives infrastructure "scp to 172.20.99.66"
$C report
