#!/usr/bin/env bash
# Lab 01-12: build SRV-FILES01 in its "as found" state (deliberately misconfigured). Ubuntu Server 24.04, run as root
# from the lab directory on a disposable lab VM only. Usage: sudo ./scripts/build-faulty.sh [--no-firewall]
set -euo pipefail
cd "$(dirname "$0")/.."
apt-get install -y -q acl auditd apparmor-utils nftables openssh-server python3 >/dev/null

for g in finance-rw finance-ro finance-admin auditors web-support contractors; do getent group "$g" >/dev/null || groupadd "$g"; done
add() { id "$1" >/dev/null 2>&1 || useradd -m -s /bin/bash "$1"; usermod -aG "$2" "$1"; }
add ana finance-rw
add carl finance-ro
add erin finance-admin
add bob finance-rw            # bob moved to marketing on 2026-10-01 - nobody removed the group
add dina auditors
add contractor1 contractors,finance-ro
add webops1 web-support
for u in ana carl erin bob dina contractor1 webops1; do passwd -l "$u" >/dev/null; done   # lab: keys or su only

# Share: setgid directory, group rw for finance-rw, read via default ACL for finance-ro and auditors
mkdir -p /srv/finance/reports /srv/finance/payroll
chown -R root:finance-rw /srv/finance
chmod 2770 /srv/finance /srv/finance/reports /srv/finance/payroll
setfacl -R -m g:finance-ro:rX,g:auditors:rX /srv/finance
setfacl -R -d -m g:finance-rw:rwX,g:finance-ro:rX,g:auditors:rX,o::--- /srv/finance
printf 'month,total\n2026-10,LAB-DATA-ONLY\n' > /srv/finance/reports/q4-summary.csv
printf 'employee,salary\nLAB-PERSON-001,LAB-DATA-ONLY\n' > /srv/finance/payroll/payroll-2026-11.csv
chown root:finance-rw /srv/finance/reports/q4-summary.csv /srv/finance/payroll/payroll-2026-11.csv
chmod 0640 /srv/finance/reports/q4-summary.csv
chmod 0644 /srv/finance/payroll/payroll-2026-11.csv                 # "temporary" fix for a broken export job
chmod 0755 /srv/finance /srv/finance/payroll                         # ... and the directories that lead to it
setfacl -m u:contractor1:rwx /srv/finance/payroll                    # owner granted a contractor write access

# Roles in sudo
visudo -cf configs/sudoers-roles >/dev/null && install -m 0440 configs/sudoers-roles /etc/sudoers.d/roles

# Time-based: rule written, PAM module never enabled for sshd
grep -q '^sshd;\*;contractor1' /etc/security/time.conf || echo 'sshd;*;contractor1;Wk0800-1800' >> /etc/security/time.conf

# MAC: profile loaded, but in complain mode
install -m 0755 /dev/stdin /usr/local/bin/report-export <<'PY'
#!/usr/bin/python3
import csv, sys
for row in csv.reader(open(sys.argv[1] if len(sys.argv) > 1 else "/srv/finance/reports/q4-summary.csv")):
    print(",".join(row))
PY
install -m 0644 configs/apparmor-usr.local.bin.report-export /etc/apparmor.d/usr.local.bin.report-export
apparmor_parser -r /etc/apparmor.d/usr.local.bin.report-export || echo "AppArmor not available - MAC part skipped"

# Accounting: auditd running, but no watch on the share
systemctl enable --now auditd >/dev/null 2>&1 || true

if [ "${1:-}" != "--no-firewall" ]; then
  install -m 0644 configs/nftables-srv-files01.conf /etc/nftables.conf && systemctl enable --now nftables && nft -f /etc/nftables.conf
fi
echo "SRV-FILES01 built in its as-found state."
