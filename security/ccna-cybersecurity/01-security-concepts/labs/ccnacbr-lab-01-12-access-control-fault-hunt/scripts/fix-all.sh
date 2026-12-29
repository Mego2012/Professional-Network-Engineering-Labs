#!/usr/bin/env bash
# Lab 01-12 reference fix (use only after your own diagnosis). Run as root on SRV-FILES01 from the lab directory.
set -euo pipefail
cd "$(dirname "$0")/.."
# 1 DAC: no access for "other"; directories setgid 2770, files 0660 (with ACLs the group bits are the mask)
chmod 2770 /srv/finance /srv/finance/payroll /srv/finance/reports
find /srv/finance -type f -exec chmod 0660 {} +
# 2 DAC: remove the owner-granted named-user exception; contractor1 keeps read through finance-ro
setfacl -x u:contractor1 /srv/finance/payroll 2>/dev/null || true
# 3 RBAC: mover clean-up
gpasswd -d bob finance-rw >/dev/null 2>&1 || true
# 4 RBAC/least privilege: exact sudo commands, wrapper for ACL changes
install -m 0755 scripts/finance-acl /usr/local/sbin/finance-acl
visudo -cf configs/sudoers-roles.fixed >/dev/null && install -m 0440 configs/sudoers-roles.fixed /etc/sudoers.d/roles
# 5 Rule-based: remove the "temporary" SSH-from-anywhere rule
if [ "${1:-}" != "--no-firewall" ]; then
  sed '/temporary - vendor support/d' configs/nftables-srv-files01.conf > /etc/nftables.conf && nft -f /etc/nftables.conf
fi
# 6 MAC: enforce the AppArmor profile
sed -i 's/ flags=(complain)//' /etc/apparmor.d/usr.local.bin.report-export 2>/dev/null && apparmor_parser -r /etc/apparmor.d/usr.local.bin.report-export || true
# 7 Time-based: enable pam_time for sshd (account phase)
if [ -f /etc/pam.d/sshd ] && ! grep -q '^account\s\+required\s\+pam_time.so' /etc/pam.d/sshd; then
  sed -i '0,/^@include common-account/s//account    required     pam_time.so\n@include common-account/' /etc/pam.d/sshd
fi
# 8 AAA accounting: audit every access to the share
echo '-w /srv/finance -p rwa -k finance_share' > /etc/audit/rules.d/finance.rules 2>/dev/null && augenrules --load >/dev/null 2>&1 || true
echo "Reference fixes applied. Re-run collect-evidence.sh and access_audit.py."
