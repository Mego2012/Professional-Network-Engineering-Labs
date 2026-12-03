#!/usr/bin/env bash
# report-immutable-chains.sh - read-only report of Veeam backup chains on a hardened repository.
#
# Ticket: TS-VBR-003   Validation status: static review (bash -n and ShellCheck clean, not executed).
# Run as root on the hardened repository console (lsattr needs read access to the files).
#
# Usage: report-immutable-chains.sh [/mnt/veeam-repo1]
#
# For every folder that contains Veeam files it prints the number of full (.vbk) and incremental
# (.vib) files, the oldest file time and how many files carry the immutable attribute (lsattr "i").
# A healthy forward-incremental job with weekly synthetic full shows several .vbk files and at most
# about (retention + immutability) days of .vib files; a forever-forward chain shows one .vbk and an
# ever-growing number of .vib files.
# Veeam PowerShell reference (backup-server side): https://helpcenter.veeam.com/docs/vbr/powershell/

set -euo pipefail

REPO="${1:-/mnt/veeam-repo1}"
[[ -d ${REPO} ]] || { echo "ERROR: ${REPO} is not a directory" >&2; exit 1; }

printf '%-42s %4s %4s %-20s %s\n' "job/machine folder" "vbk" "vib" "oldest_file" "immutable_files"

while IFS= read -r -d '' dir; do
    vbk=$(find "${dir}" -maxdepth 1 -type f -name '*.vbk' | wc -l)
    vib=$(find "${dir}" -maxdepth 1 -type f -name '*.vib' | wc -l)
    (( vbk + vib > 0 )) || continue
    oldest=$(find "${dir}" -maxdepth 1 -type f \( -name '*.vbk' -o -name '*.vib' \) -printf '%TY-%Tm-%Td %TH:%TM\n' \
        | sort | head -n 1)
    immutable=$(find "${dir}" -maxdepth 1 -type f \( -name '*.vbk' -o -name '*.vib' \) -exec lsattr {} + 2>/dev/null \
        | awk '$1 ~ /i/' | wc -l)
    printf '%-42s %4d %4d %-20s %d\n' "${dir#"${REPO}"/}" "${vbk}" "${vib}" "${oldest}" "${immutable}"
done < <(find "${REPO}" -mindepth 1 -type d -print0)

echo
df -h "${REPO}" | tail -n 1
