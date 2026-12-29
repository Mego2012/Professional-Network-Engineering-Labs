#!/usr/bin/env bash
# Security+ lab 01-07: create a LUKS2 encrypted volume and mount it on /srv/crm.
# Usage: sudo bash luks_volume.sh /dev/sdb     (DESTROYS all data on that disk)
#        sudo bash luks_volume.sh loop         (uses a 512 MB file /var/tmp/crm-volume.img)
# The passphrase is typed interactively by cryptsetup; it is never stored in this script.
set -euo pipefail
[[ $EUID -eq 0 ]] || { echo "run as root" >&2; exit 1; }
TARGET=${1:?device or 'loop'}
apt-get install -y -qq cryptsetup >/dev/null
if [[ $TARGET == loop ]]; then
  truncate -s 512M /var/tmp/crm-volume.img
  TARGET=$(losetup --find --show /var/tmp/crm-volume.img)
fi
read -rp "ALL data on $TARGET will be destroyed. Type YES to continue: " ok
[[ $ok == YES ]] || exit 1
cryptsetup luksFormat --type luks2 --cipher aes-xts-plain64 --key-size 512 --pbkdf argon2id "$TARGET"
cryptsetup open "$TARGET" crmdata
mkfs.ext4 -q -L crmdata /dev/mapper/crmdata
mkdir -p /srv/crm && mount /dev/mapper/crmdata /srv/crm
echo "Add a recovery key slot now (recommended):  cryptsetup luksAddKey $TARGET"
echo "Back up the header off this disk:           cryptsetup luksHeaderBackup $TARGET --header-backup-file /root/crmdata.luksheader"
lsblk -f "$TARGET"
