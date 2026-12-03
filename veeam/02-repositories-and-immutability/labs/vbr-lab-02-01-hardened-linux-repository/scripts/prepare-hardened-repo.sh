#!/usr/bin/env bash
# prepare-hardened-repo.sh - prepare and finalize an Ubuntu Server 24.04 host as a
# Veeam Backup & Replication hardened (immutable) Linux repository.
#
# Lab: vbr-lab-02-01-hardened-linux-repository   Validation status: static review
# (bash -n and ShellCheck clean; not executed on a VM).
#
# Usage (run as root on the repository CONSOLE, not over a shared SSH session):
#   prepare-hardened-repo.sh prepare  [-d /dev/sdb] [-u veeamrepo] [-m /mnt/veeam-repo1]
#                                     [-n 10.0.100.10] [-s 10.0.100.40] [-l 10.0.100.0/24]
#   prepare-hardened-repo.sh finalize [-u veeamrepo] [-s 10.0.100.40]
#   prepare-hardened-repo.sh status   [-u veeamrepo] [-m /mnt/veeam-repo1]
#
#   prepare  : installs xfsprogs/chrony/ufw, partitions and formats the data disk as XFS
#              with reflink, mounts it by UUID, creates the non-root data mover user,
#              grants TEMPORARY sudo, enables SSH from the backup server only.
#              The password of the user is set interactively with passwd (never in this file).
#   finalize : run AFTER the repository was added in VBR with single-use credentials:
#              removes sudo from the user, disables and masks SSH, removes the SSH firewall rule.
#   status   : read-only report (reflink, ownership, sudo membership, SSH, time sync, firewall).
#
# Ports: VBR -> repository TCP 22 (deployment only), TCP 6162 (Data Mover),
#        TCP 2500-3300 (data transfer). Confirm in "Used Ports" for your VBR version.
# Reference: Veeam Help Center, "Hardened Repository" (helpcenter.veeam.com/docs/vbr/).
# Veeam PowerShell reference for the backup-server side: https://helpcenter.veeam.com/docs/vbr/powershell/

set -euo pipefail

DISK="/dev/sdb"
REPO_USER="veeamrepo"
MOUNT_POINT="/mnt/veeam-repo1"
NTP_SERVER="10.0.100.10"
VBR_SERVER="10.0.100.40"
LAB_NET="10.0.100.0/24"

log() { printf '[%s] %s\n' "$(date -u +%H:%M:%S)" "$*"; }
die() { printf 'ERROR: %s\n' "$*" >&2; exit 1; }

usage() {
    sed -n '2,24p' "$0"
    exit 1
}

require_root() {
    [[ ${EUID} -eq 0 ]] || die "run as root (sudo -i on the repository console)"
}

partition_name() {
    # /dev/sdb -> /dev/sdb1, /dev/nvme1n1 -> /dev/nvme1n1p1
    local disk="$1"
    if [[ ${disk} =~ [0-9]$ ]]; then
        printf '%sp1\n' "${disk}"
    else
        printf '%s1\n' "${disk}"
    fi
}

do_prepare() {
    require_root
    [[ -b ${DISK} ]] || die "${DISK} is not a block device"
    if lsblk -no FSTYPE "${DISK}" | grep -q '[a-z]'; then
        die "${DISK} already contains a file system or partitions; refusing to format it"
    fi

    log "Installing packages (xfsprogs, chrony, ufw, parted)"
    export DEBIAN_FRONTEND=noninteractive
    apt-get update -q
    apt-get install -y -q xfsprogs chrony ufw parted

    log "Partitioning ${DISK} (GPT, one partition)"
    parted -s "${DISK}" mklabel gpt mkpart veeam xfs 0% 100%
    udevadm settle
    local part
    part="$(partition_name "${DISK}")"

    log "Formatting ${part} as XFS with reflink (fast clone)"
    mkfs.xfs -f -b size=4096 -m reflink=1,crc=1 -L veeamrepo1 "${part}"

    local uuid
    uuid="$(blkid -s UUID -o value "${part}")"
    mkdir -p "${MOUNT_POINT}"
    if ! grep -q "${uuid}" /etc/fstab; then
        printf 'UUID=%s %s xfs defaults,nofail 0 0\n' "${uuid}" "${MOUNT_POINT}" >> /etc/fstab
    fi
    systemctl daemon-reload
    mount "${MOUNT_POINT}"

    log "Creating non-root data mover user ${REPO_USER}"
    if ! id "${REPO_USER}" >/dev/null 2>&1; then
        useradd --create-home --shell /bin/bash "${REPO_USER}"
    fi
    log "Set the password for ${REPO_USER} now (used ONCE as single-use credentials in VBR)"
    passwd "${REPO_USER}"

    chown "${REPO_USER}:${REPO_USER}" "${MOUNT_POINT}"
    chmod 700 "${MOUNT_POINT}"

    log "Granting TEMPORARY sudo to ${REPO_USER} (removed by: $0 finalize)"
    usermod -aG sudo "${REPO_USER}"

    log "Configuring time sync against ${NTP_SERVER}"
    sed -i -E 's/^(pool|server) /# &/' /etc/chrony/chrony.conf
    if ! grep -q "^server ${NTP_SERVER} " /etc/chrony/chrony.conf; then
        printf 'server %s iburst\n' "${NTP_SERVER}" >> /etc/chrony/chrony.conf
    fi
    systemctl restart chrony

    log "Configuring host firewall"
    ufw default deny incoming
    ufw default allow outgoing
    ufw allow from "${VBR_SERVER}" to any port 22 proto tcp comment 'Veeam deployment (temporary)'
    ufw allow from "${LAB_NET}" to any port 6162 proto tcp comment 'Veeam Data Mover'
    ufw allow from "${LAB_NET}" to any port 2500:3300 proto tcp comment 'Veeam data transfer'
    ufw --force enable

    systemctl enable --now ssh.service
    log "Prepared. Now add the repository in VBR with single-use credentials, then run: $0 finalize"
}

do_finalize() {
    require_root
    log "Removing ${REPO_USER} from sudo"
    if id -nG "${REPO_USER}" | tr ' ' '\n' | grep -qx sudo; then
        gpasswd -d "${REPO_USER}" sudo
    fi
    log "Disabling SSH (use the VM/physical console for maintenance)"
    systemctl disable --now ssh.socket ssh.service 2>/dev/null || true
    systemctl mask ssh.socket ssh.service
    ufw --force delete allow from "${VBR_SERVER}" to any port 22 proto tcp || true
    log "Finalized."
    do_status
}

do_status() {
    printf '%-28s %s\n' "Check" "Result"
    printf '%-28s %s\n' "reflink on ${MOUNT_POINT}" \
        "$(xfs_info "${MOUNT_POINT}" 2>/dev/null | grep -o 'reflink=[01]' || echo 'not XFS/not mounted')"
    printf '%-28s %s\n' "owner/mode ${MOUNT_POINT}" "$(stat -c '%U:%G %a' "${MOUNT_POINT}" 2>/dev/null || echo missing)"
    printf '%-28s %s\n' "groups of ${REPO_USER}" "$(id -nG "${REPO_USER}" 2>/dev/null || echo 'no such user')"
    printf '%-28s %s\n' "ssh.service" "$(systemctl is-enabled ssh.service 2>/dev/null || true)"
    printf '%-28s %s\n' "time synchronised" "$(timedatectl show -p NTPSynchronized --value 2>/dev/null || echo unknown)"
    printf '%-28s %s\n' "ufw" "$(ufw status 2>/dev/null | head -n 1)"
    printf '%-28s %s\n' "immutable files (lsattr i)" \
        "$(find "${MOUNT_POINT}" -type f \( -name '*.vbk' -o -name '*.vib' \) -exec lsattr {} + 2>/dev/null \
            | awk '$1 ~ /i/' | wc -l)"
}

main() {
    [[ $# -ge 1 ]] || usage
    local action="$1"
    shift
    while getopts ':d:u:m:n:s:l:' opt; do
        case "${opt}" in
            d) DISK="${OPTARG}" ;;
            u) REPO_USER="${OPTARG}" ;;
            m) MOUNT_POINT="${OPTARG}" ;;
            n) NTP_SERVER="${OPTARG}" ;;
            s) VBR_SERVER="${OPTARG}" ;;
            l) LAB_NET="${OPTARG}" ;;
            *) usage ;;
        esac
    done
    case "${action}" in
        prepare) do_prepare ;;
        finalize) do_finalize ;;
        status) do_status ;;
        *) usage ;;
    esac
}

main "$@"
