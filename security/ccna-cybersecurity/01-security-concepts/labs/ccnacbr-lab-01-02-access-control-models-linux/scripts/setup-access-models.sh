#!/usr/bin/env bash
# Lab ccnacbr-lab-01-02: build one example of each access control model on Ubuntu Server 24.04.
# Run as root on the lab VM SRV-AC01 only. Accounts are created WITHOUT passwords (locked);
# set a password yourself with `passwd carol` only for the time-based SSH test.
set -euo pipefail

# --- Subjects: users and groups (RBAC roles are groups) ---------------------------------
for g in finance helpdesk contractors auditors; do getent group "$g" >/dev/null || groupadd "$g"; done
declare -A member=([alice]=finance [bob]=helpdesk [carol]=contractors [dave]=auditors)
for u in "${!member[@]}"; do
  id "$u" >/dev/null 2>&1 || useradd -m -s /bin/bash -G "${member[$u]}" "$u"
done

# --- DAC: the owner (alice) controls her files -------------------------------------------
install -d -o alice -g finance -m 2750 /srv/finance /srv/finance/reports
install -d -o root -g finance -m 0750 /srv/finance/payroll
echo "month,revenue" > /srv/finance/reports/q4.csv
echo "employee,salary" > /srv/finance/payroll/2026-12.csv
chown alice:finance /srv/finance/reports/q4.csv && chmod 0640 /srv/finance/reports/q4.csv
chown root:finance /srv/finance/payroll/2026-12.csv && chmod 0640 /srv/finance/payroll/2026-12.csv

# --- RBAC / nondiscretionary: helpdesk role may restart one service, nothing else ----------
cat > /etc/sudoers.d/40-helpdesk <<'SUDO'
%helpdesk ALL=(root) /usr/bin/systemctl restart cron, /usr/bin/systemctl status cron
SUDO
chmod 0440 /etc/sudoers.d/40-helpdesk
visudo -cf /etc/sudoers.d/40-helpdesk

# --- Time-based: contractor carol may use SSH only Mon-Fri 08:00-18:00 ------------------
grep -q '^sshd;\*;carol;' /etc/security/time.conf || echo 'sshd;*;carol;Wk0800-1800' >> /etc/security/time.conf
grep -q 'pam_time.so' /etc/pam.d/sshd || sed -i '0,/^@include common-account/s//account required pam_time.so\n@include common-account/' /etc/pam.d/sshd

# --- Rule-based: nftables rules apply to every subject equally ---------------------------
apt-get install -y -q nftables auditd apparmor-utils acl
cat > /etc/nftables.conf <<'NFT'
#!/usr/sbin/nft -f
flush ruleset
table inet filter {
  chain input {
    type filter hook input priority 0; policy drop;
    ct state established,related accept
    iif lo accept
    ip protocol icmp accept
    tcp dport 22 ip saddr 10.0.99.10 accept
    log prefix "nft-rule-deny " counter drop
  }
}
NFT
systemctl enable --now nftables && nft -f /etc/nftables.conf

# --- MAC: AppArmor confines the export tool even when root runs it -----------------------
cat > /usr/local/bin/report-export <<'TOOL'
#!/usr/bin/bash
# Exports finance reports; must never touch payroll.
out="/tmp/report-export-$(date +%s).csv"
cat /srv/finance/reports/*.csv > "$out" && echo "exported to $out"
cat /srv/finance/payroll/*.csv
TOOL
chmod 0755 /usr/local/bin/report-export
cat > /etc/apparmor.d/usr.local.bin.report-export <<'AA'
abi <abi/4.0>,
include <tunables/global>
profile report-export /usr/local/bin/report-export {
  include <abstractions/base>
  include <abstractions/bash>
  /usr/local/bin/report-export r,
  /usr/bin/bash ix,
  /usr/bin/cat ix,
  /usr/bin/date ix,
  /srv/finance/reports/ r,
  /srv/finance/reports/** r,
  owner /tmp/report-export-*.csv w,
  deny /srv/finance/payroll/** rw,
}
AA
apparmor_parser -r /etc/apparmor.d/usr.local.bin.report-export

# --- Accounting: auditd records who touched finance data and who used sudo ----------------
cat > /etc/audit/rules.d/lab0102.rules <<'AUD'
-w /srv/finance -p rwa -k finance_access
-w /etc/sudoers.d -p wa -k sudoers_change
AUD
augenrules --load
echo "SRV-AC01 ready: DAC, RBAC, time-based, rule-based, MAC and accounting configured."
