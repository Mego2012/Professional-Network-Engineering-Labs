#!/usr/bin/env bash
# HARMLESS ransomware SIMULATION for an isolated lab VM. It is not malware: it does not spread, persist, contact
# the network or touch anything outside a directory whose path contains "/labshare/". Files are encrypted with a
# key the script saves, so "decrypt" always restores them. The drill's real recovery path is the backup, not the key.
#
# Usage (as root on FS1):
#   LAB_SIM_CONFIRM=yes ./sim-ransomware.sh seed    /srv/labshare   # create synthetic finance/hr files
#   LAB_SIM_CONFIRM=yes ./sim-ransomware.sh encrypt /srv/labshare/finance
#   LAB_SIM_CONFIRM=yes ./sim-ransomware.sh decrypt /srv/labshare/finance
set -euo pipefail

mode="${1:?seed|encrypt|decrypt}"
target="${2:?target directory}"
keyfile="${SIM_KEYFILE:-${HOME}/ransom-sim.key}"

[[ "${LAB_SIM_CONFIRM:-}" == "yes" ]] || { echo "Refusing: set LAB_SIM_CONFIRM=yes (isolated lab VM only)."; exit 2; }
case "${target}/" in
  */labshare/*) ;;
  *) echo "Refusing: target must be inside a directory named labshare."; exit 2 ;;
esac

case "${mode}" in
  seed)
    mkdir -p "${target}/finance" "${target}/hr"
    for i in $(seq 1 20); do
      printf 'invoice,%04d,amount,%d,customer,Test Customer %d\n' "$i" $((i * 137)) "$i" > "${target}/finance/invoice-${i}.csv"
    done
    for i in $(seq 1 10); do
      printf 'employee,%03d,name,Synthetic Person %d,salary_band,%s\n' "$i" "$i" "B$((i % 4))" > "${target}/hr/staff-${i}.txt"
    done
    echo "Seeded $(find "${target}" -type f | wc -l) synthetic files under ${target}"
    ;;
  encrypt)
    [[ -f "${keyfile}" ]] || { openssl rand -hex 32 > "${keyfile}"; chmod 600 "${keyfile}"; }
    count=0
    while IFS= read -r -d '' f; do
      openssl enc -aes-256-cbc -pbkdf2 -salt -pass "file:${keyfile}" -in "${f}" -out "${f}.locked"
      rm -f -- "${f}"
      count=$((count + 1))
    done < <(find "${target}" -maxdepth 1 -type f ! -name '*.locked' ! -name 'HOW-TO-RESTORE-LAB.txt' -print0)
    cat > "${target}/HOW-TO-RESTORE-LAB.txt" <<'NOTE'
LAB DRILL - this is a simulated ransom note created by sim-ransomware.sh.
Your files were encrypted by a training script. Do NOT pay anyone. Follow your incident response plan:
isolate, preserve evidence, restore from the offline backup, report.
NOTE
    echo "Simulated encryption of ${count} files in ${target}"
    ;;
  decrypt)
    while IFS= read -r -d '' f; do
      openssl enc -d -aes-256-cbc -pbkdf2 -pass "file:${keyfile}" -in "${f}" -out "${f%.locked}"
      rm -f -- "${f}"
    done < <(find "${target}" -maxdepth 1 -type f -name '*.locked' -print0)
    rm -f -- "${target}/HOW-TO-RESTORE-LAB.txt"
    echo "Decrypted files in ${target}"
    ;;
  *) echo "unknown mode ${mode}"; exit 2 ;;
esac
