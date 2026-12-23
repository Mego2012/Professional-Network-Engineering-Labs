#!/usr/bin/env bash
# make-evidence-usb.sh - build the 'seized USB stick' for lab 05-03 as a 64 MiB raw file (no real disk is touched).
# Contents: a few documents, a hidden folder, and one file that is deleted (recoverable artefact practice).
# Usage: sudo bash make-evidence-usb.sh /cases/prep/usb.raw
set -euo pipefail
OUT="${1:-/cases/prep/usb.raw}"
[[ $EUID -eq 0 ]] || { echo "run as root" >&2; exit 1; }
command -v mkfs.vfat >/dev/null || apt-get install -y dosfstools
mkdir -p "$(dirname "$OUT")"
[[ ! -e "$OUT" ]] || { echo "refusing to overwrite $OUT" >&2; exit 3; }

truncate -s 64M "$OUT"
mkfs.vfat -n EVIDENCE "$OUT" >/dev/null
mnt="$(mktemp -d)"
mount -o loop "$OUT" "$mnt"
mkdir -p "$mnt/invoices" "$mnt/.cache"
printf 'Invoice 2026-118, Example Dental Group\n' > "$mnt/invoices/inv-118.txt"
printf 'patient_id,name\nP001,Test Patient One\nP002,Test Patient Two\n' > "$mnt/.cache/export.csv"
printf 'Meeting notes: move the export to the personal cloud tonight.\n' > "$mnt/notes.txt"
printf 'temporary list of passwords - LAB DUMMY\n' > "$mnt/todo-delete.txt"
sync
rm "$mnt/todo-delete.txt"
sync
umount "$mnt"
rmdir "$mnt"
chmod 0444 "$OUT"
echo "Created $OUT ($(du -h "$OUT" | cut -f1)). Hand it to the analyst as item E03."
