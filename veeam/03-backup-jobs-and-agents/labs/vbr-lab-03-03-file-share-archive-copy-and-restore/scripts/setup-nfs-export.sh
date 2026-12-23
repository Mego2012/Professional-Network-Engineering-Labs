#!/usr/bin/env bash
# setup-nfs-export.sh - NFS export with test data for a Veeam file backup job (lab 03-03).
#
# Lab: vbr-lab-03-03-file-share-archive-copy-and-restore   Validation status: static review
# (bash -n and ShellCheck clean; not executed on a VM).
#
# Usage (as root on LNX-NFS01, Ubuntu Server 24.04):
#   setup-nfs-export.sh setup  [-p /srv/nfs/engineering] [-c 10.0.100.40] [-n 500]
#   setup-nfs-export.sh change [-p /srv/nfs/engineering] [-n 20]
#   setup-nfs-export.sh status [-p /srv/nfs/engineering]
#
#   setup  : installs nfs-kernel-server, creates the export with -n test files owned by several users
#            (one directory readable by root only, used in Fault A), exports it READ-ONLY to the Veeam
#            proxy only, opens NFS in ufw for that address, and writes a SHA-256 manifest.
#   change : rewrites -n random files (new content) so the next backup has changed files.
#   status : read-only: exportfs -v, file count, manifest comparison.

set -euo pipefail

EXPORT_DIR="/srv/nfs/engineering"
PROXY_IP="10.0.100.40"
COUNT=500
MANIFEST="/root/engineering-manifest.sha256"

log() { printf '[%s] %s\n' "$(date -u +%H:%M:%S)" "$*"; }
die() { printf 'ERROR: %s\n' "$*" >&2; exit 1; }
usage() { sed -n '2,17p' "$0"; exit 1; }

require_root() { [[ ${EUID} -eq 0 ]] || die "run as root"; }

do_setup() {
    require_root
    apt-get update -q
    apt-get install -y -q nfs-kernel-server ufw
    id eng1 >/dev/null 2>&1 || useradd --no-create-home --shell /usr/sbin/nologin eng1
    id eng2 >/dev/null 2>&1 || useradd --no-create-home --shell /usr/sbin/nologin eng2
    mkdir -p "${EXPORT_DIR}/designs" "${EXPORT_DIR}/reports" "${EXPORT_DIR}/restricted"
    local i owner
    for ((i = 1; i <= COUNT; i++)); do
        if (( i % 2 )); then owner=eng1; else owner=eng2; fi
        head -c $(( (RANDOM % 64 + 4) * 1024 )) /dev/urandom > "${EXPORT_DIR}/designs/part-${i}.bin"
        chown "${owner}:${owner}" "${EXPORT_DIR}/designs/part-${i}.bin"
    done
    printf 'quarterly report %s\n' "$(date -u +%F)" > "${EXPORT_DIR}/reports/q-report.txt"
    head -c 65536 /dev/urandom > "${EXPORT_DIR}/restricted/payroll.bin"
    chmod 700 "${EXPORT_DIR}/restricted"
    chmod 600 "${EXPORT_DIR}/restricted/payroll.bin"

    # Read-only export to the proxy only. no_root_squash lets the proxy read root-only files (Fault A).
    local line="${EXPORT_DIR} ${PROXY_IP}(ro,sync,no_subtree_check,no_root_squash)"
    grep -qF "${EXPORT_DIR} " /etc/exports 2>/dev/null && sed -i "\#^${EXPORT_DIR} #d" /etc/exports
    echo "${line}" >> /etc/exports
    exportfs -ra
    systemctl enable --now nfs-server

    ufw allow from "${PROXY_IP}" to any port nfs
    ufw allow from "${PROXY_IP}" to any port 111
    ufw allow from 10.0.100.0/24 to any port 22 proto tcp
    ufw --force enable

    (cd "${EXPORT_DIR}" && find . -type f -print0 | sort -z | xargs -0 sha256sum) > "${MANIFEST}"
    log "Export ready: ${line}; manifest ${MANIFEST} ($(wc -l < "${MANIFEST}") files)"
}

do_change() {
    require_root
    local f size
    find "${EXPORT_DIR}/designs" -type f | shuf -n "${COUNT}" | while read -r f; do
        size=$(stat -c %s "${f}")
        head -c "${size}" /dev/urandom > "${f}.new"
        chown --reference="${f}" "${f}.new"
        mv -f "${f}.new" "${f}"
    done
    log "Changed ${COUNT} files in ${EXPORT_DIR}/designs"
}

do_status() {
    exportfs -v
    echo "files: $(find "${EXPORT_DIR}" -type f | wc -l)"
    if [[ -f ${MANIFEST} ]]; then
        local failed
        failed=$(cd "${EXPORT_DIR}" && sha256sum --quiet -c "${MANIFEST}" 2>/dev/null | wc -l || true)
        echo "files differing from manifest: ${failed}"
    fi
}

[[ $# -ge 1 ]] || usage
CMD="$1"; shift
while getopts ":p:c:n:" opt; do
    case ${opt} in
        p) EXPORT_DIR="${OPTARG}" ;;
        c) PROXY_IP="${OPTARG}" ;;
        n) COUNT="${OPTARG}" ;;
        *) usage ;;
    esac
done

case ${CMD} in
    setup) do_setup ;;
    change) do_change ;;
    status) do_status ;;
    *) usage ;;
esac
