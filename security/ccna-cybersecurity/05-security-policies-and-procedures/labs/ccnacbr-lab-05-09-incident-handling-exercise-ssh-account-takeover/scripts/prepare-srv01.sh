#!/usr/bin/env bash
# Lab 05-09: prepare SRV01 (Ubuntu Server 24.04) as the exercise target. Lab use only.
# Creates the weak account 'intern' (password typed at the prompt; use the lab placeholder),
# dummy HR data, auditd rules and SSH password authentication for the exercise.
set -euo pipefail
[ "$(id -u)" -eq 0 ] || { echo "run with sudo"; exit 1; }
apt-get install -y auditd openssh-server >/dev/null
id intern >/dev/null 2>&1 || useradd -m -s /bin/bash intern
read -r -s -p "Lab password for intern (use CHANGE_ME_LAB_ONLY): " PW; echo
echo "intern:$PW" | chpasswd
unset PW
mkdir -p /srv/hr
printf 'employee_id,full_name,home_email\nE-0201,Lena Marsh,lena.m@example.com\nE-0202,Owen Price,owen.p@example.net\n' > /srv/hr/dummy-roster.csv
chmod 0644 /srv/hr/dummy-roster.csv
cat > /etc/ssh/sshd_config.d/50-lab0509.conf <<'CONF'
PasswordAuthentication yes
MaxAuthTries 10
CONF
systemctl reload ssh
cat > /etc/audit/rules.d/lab0509.rules <<'RULES'
-w /home/intern/.ssh/ -p wa -k ssh_keys
-w /var/spool/cron/ -p wa -k cron
-w /srv/hr/ -p r -k hr_data
-a always,exit -F arch=b64 -S execve -F auid>=1000 -F auid!=unset -k user_exec
RULES
augenrules --load
echo "SRV01 ready. Sync time: timedatectl set-ntp true; capture: tcpdump -i ens3 -w /var/tmp/lab0509.pcap port 22 &"
