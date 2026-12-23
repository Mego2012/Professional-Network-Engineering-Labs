#!/usr/bin/env bash
# prepare-web01.sh - victim setup for lab 05-04 (LAB VM only): nginx, a weak-password account 'webadmin',
# dummy "patient" data, and a rotating packet capture. The weak password is chosen interactively and must
# be one of the words in the attacker's tiny wordlist (data/wordlist-lab.txt) so the guessing succeeds.
set -euo pipefail
[[ $EUID -eq 0 ]] || { echo "run as root" >&2; exit 1; }
apt-get install -y nginx openssh-server tcpdump tshark
id webadmin >/dev/null 2>&1 || useradd -m -s /bin/bash webadmin
echo "Set a password for webadmin taken from data/wordlist-lab.txt (lab only):"
passwd webadmin
# SSH password authentication must be on for the exercise (Ubuntu cloud images often disable it)
echo "PasswordAuthentication yes" > /etc/ssh/sshd_config.d/50-lab0504.conf
systemctl restart ssh
mkdir -p /srv/dummy
printf 'patient_id,name,dob\nP9001,Dummy Person A,1970-01-01\nP9002,Dummy Person B,1980-02-02\n' > /srv/dummy/patients-dummy.csv
chown -R webadmin: /srv/dummy
mkdir -p /var/capture && chmod 700 /var/capture
echo "Start the sensor before the attack:"
echo "  sudo tcpdump -i ens3 -nn -s 0 -w /var/capture/web01-%Y%m%d%H%M.pcap -G 3600 'host 10.0.110.66'"
