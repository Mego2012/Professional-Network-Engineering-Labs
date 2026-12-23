#!/usr/bin/env bash
# setup-minio-objectlock.sh - single-node MinIO with TLS and an Object Lock bucket for a Veeam capacity tier.
#
# Lab: vbr-lab-02-03-sobr-object-lock-capacity-tier   Validation status: static review
# (bash -n and ShellCheck clean; not executed on a VM).
#
# Prerequisite: the minio and mc binaries are already built from source and copied to /usr/local/bin
# (see the lab README, Task 1). This script never downloads anything.
#
# Usage (as root on MINIO01):
#   setup-minio-objectlock.sh server [-d /dev/sdb] [-n minio01.corp.example.com] [-i 10.0.100.49] [-s 10.0.100.40]
#   setup-minio-objectlock.sh bucket [-b veeam-sobr] [-k veeam-sobr]
#   setup-minio-objectlock.sh status [-b veeam-sobr]
#
#   server : formats the data disk as XFS, creates the minio-user service account, a self-signed TLS
#            certificate with DNS and IP SAN, /etc/default/minio (root password typed interactively),
#            a systemd unit, and ufw rules (S3 API 9000 only from the backup server, console 9001 only
#            from the admin workstation subnet).
#   bucket : creates the bucket WITH Object Lock (versioning is enabled automatically), a bucket-scoped
#            IAM policy and the access key used by Veeam (secret key typed interactively).
#   status : read-only: server info, bucket lock configuration, object count and a sample retention.
#
# Secrets are never written to this file or passed on the command line of a long-running process.
# The root credential stays on MINIO01; Veeam receives only the bucket-scoped access key.

set -euo pipefail

DISK="/dev/sdb"
FQDN="minio01.corp.example.com"
IP_ADDR="10.0.100.49"
VBR_IP="10.0.100.40"
ADMIN_NET="10.0.100.0/24"
BUCKET="veeam-sobr"
VEEAM_KEY="veeam-sobr"
DATA_DIR="/srv/minio/data"
CERT_DIR="/home/minio-user/.minio/certs"
ALIAS="lab"

log() { printf '[%s] %s\n' "$(date -u +%H:%M:%S)" "$*"; }
die() { printf 'ERROR: %s\n' "$*" >&2; exit 1; }

usage() {
    sed -n '2,25p' "$0"
    exit 1
}

require_root() {
    [[ ${EUID} -eq 0 ]] || die "run as root"
}

require_bin() {
    command -v "$1" >/dev/null 2>&1 || die "$1 not found in PATH - build it from source first (README Task 1)"
}

read_secret() {
    # read_secret <prompt> <variable-name>; asks twice, min. 12 characters
    local prompt="$1" first second
    read -rsp "${prompt}: " first; echo
    read -rsp "Repeat: " second; echo
    [[ ${first} == "${second}" ]] || die "entries do not match"
    [[ ${#first} -ge 12 ]] || die "use at least 12 characters"
    printf -v "$2" '%s' "${first}"
}

do_server() {
    require_root
    require_bin minio
    [[ -b ${DISK} ]] || die "${DISK} is not a block device"

    log "Installing xfsprogs, openssl, ufw, chrony"
    apt-get update -q
    apt-get install -y -q xfsprogs openssl ufw chrony

    if ! blkid "${DISK}" >/dev/null 2>&1; then
        log "Formatting ${DISK} as XFS"
        mkfs.xfs -L minio-data "${DISK}"
    fi
    mkdir -p "${DATA_DIR}"
    local uuid
    uuid=$(blkid -s UUID -o value "${DISK}")
    grep -q "${uuid}" /etc/fstab || echo "UUID=${uuid} ${DATA_DIR} xfs defaults,noatime 0 2" >> /etc/fstab
    mount -a

    id minio-user >/dev/null 2>&1 || useradd --system --create-home --shell /usr/sbin/nologin minio-user
    chown -R minio-user:minio-user "${DATA_DIR}"

    log "Creating self-signed TLS certificate for ${FQDN} / ${IP_ADDR}"
    mkdir -p "${CERT_DIR}"
    openssl req -x509 -newkey rsa:3072 -nodes -days 365 \
        -keyout "${CERT_DIR}/private.key" -out "${CERT_DIR}/public.crt" \
        -subj "/CN=${FQDN}" -addext "subjectAltName=DNS:${FQDN},IP:${IP_ADDR}"
    chown -R minio-user:minio-user /home/minio-user/.minio
    chmod 600 "${CERT_DIR}/private.key"

    local root_user="minio-root-lab" root_secret
    read_secret "MinIO root password for ${root_user}" root_secret
    umask 077
    cat > /etc/default/minio <<EOF_ENV
MINIO_VOLUMES="${DATA_DIR}"
MINIO_OPTS="--address :9000 --console-address :9001 --certs-dir ${CERT_DIR}"
MINIO_ROOT_USER="${root_user}"
MINIO_ROOT_PASSWORD="${root_secret}"
EOF_ENV
    chmod 600 /etc/default/minio
    unset root_secret

    cat > /etc/systemd/system/minio.service <<'EOF_UNIT'
[Unit]
Description=MinIO object storage (lab)
Wants=network-online.target
After=network-online.target

[Service]
User=minio-user
Group=minio-user
EnvironmentFile=/etc/default/minio
ExecStart=/usr/local/bin/minio server $MINIO_OPTS $MINIO_VOLUMES
Restart=always
LimitNOFILE=65536

[Install]
WantedBy=multi-user.target
EOF_UNIT
    systemctl daemon-reload
    systemctl enable --now minio

    log "Firewall: 9000 from the backup server only, 9001 from the admin subnet, SSH from the admin subnet"
    ufw default deny incoming
    ufw allow from "${VBR_IP}" to any port 9000 proto tcp
    ufw allow from "${ADMIN_NET}" to any port 9001 proto tcp
    ufw allow from "${ADMIN_NET}" to any port 22 proto tcp
    ufw --force enable
    log "Done. Copy ${CERT_DIR}/public.crt to VBR01 to compare its thumbprint in the Veeam wizard."
}

do_bucket() {
    require_bin mc
    log "Configuring mc alias '${ALIAS}' - mc prompts for the ROOT access and secret key"
    mc alias set "${ALIAS}" "https://${FQDN}:9000" --insecure

    if ! mc ls --insecure "${ALIAS}/${BUCKET}" >/dev/null 2>&1; then
        log "Creating bucket ${BUCKET} with Object Lock"
        mc mb --insecure --with-lock "${ALIAS}/${BUCKET}"
    fi

    local policy_file
    policy_file=$(mktemp)
    cat > "${policy_file}" <<EOF_POLICY
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Action": ["s3:ListAllMyBuckets", "s3:GetBucketLocation"],
      "Resource": ["arn:aws:s3:::*"]
    },
    {
      "Effect": "Allow",
      "Action": [
        "s3:ListBucket", "s3:ListBucketVersions", "s3:GetBucketVersioning",
        "s3:GetBucketObjectLockConfiguration"
      ],
      "Resource": ["arn:aws:s3:::${BUCKET}"]
    },
    {
      "Effect": "Allow",
      "Action": [
        "s3:GetObject", "s3:GetObjectVersion", "s3:PutObject",
        "s3:DeleteObject", "s3:DeleteObjectVersion",
        "s3:GetObjectRetention", "s3:PutObjectRetention"
      ],
      "Resource": ["arn:aws:s3:::${BUCKET}/*"]
    }
  ]
}
EOF_POLICY
    mc admin policy create --insecure "${ALIAS}" "${BUCKET}-policy" "${policy_file}"
    rm -f "${policy_file}"

    local veeam_secret
    read_secret "Secret key for access key ${VEEAM_KEY} (enter it later in the Veeam credential manager)" veeam_secret
    mc admin user add --insecure "${ALIAS}" "${VEEAM_KEY}" "${veeam_secret}"
    unset veeam_secret
    mc admin policy attach --insecure "${ALIAS}" "${BUCKET}-policy" --user "${VEEAM_KEY}"
    log "Bucket ${BUCKET} ready; Veeam access key ${VEEAM_KEY} can use only this bucket."
}

do_status() {
    require_bin mc
    mc admin info --insecure "${ALIAS}" || true
    echo "--- Object Lock configuration"
    mc retention info --insecure --default "${ALIAS}/${BUCKET}" || true
    echo "--- Versioning"
    mc version info --insecure "${ALIAS}/${BUCKET}" || true
    echo "--- Objects (current versions)"
    mc ls --insecure --recursive "${ALIAS}/${BUCKET}" | wc -l
    echo "--- Sample object retention"
    local sample
    sample=$(mc ls --insecure --recursive --json "${ALIAS}/${BUCKET}" | head -n 1 | sed -n 's/.*"key":"\([^"]*\)".*/\1/p')
    if [[ -n ${sample} ]]; then
        mc retention info --insecure "${ALIAS}/${BUCKET}/${sample}" || true
    else
        echo "no objects yet"
    fi
}

[[ $# -ge 1 ]] || usage
CMD="$1"; shift
while getopts ":d:n:i:s:b:k:" opt; do
    case ${opt} in
        d) DISK="${OPTARG}" ;;
        n) FQDN="${OPTARG}" ;;
        i) IP_ADDR="${OPTARG}" ;;
        s) VBR_IP="${OPTARG}" ;;
        b) BUCKET="${OPTARG}" ;;
        k) VEEAM_KEY="${OPTARG}" ;;
        *) usage ;;
    esac
done

case ${CMD} in
    server) do_server ;;
    bucket) do_bucket ;;
    status) do_status ;;
    *) usage ;;
esac
