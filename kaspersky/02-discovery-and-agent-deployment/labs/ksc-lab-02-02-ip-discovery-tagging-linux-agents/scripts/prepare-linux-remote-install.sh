#!/usr/bin/env bash
# prepare-linux-remote-install.sh - prepare a Debian/Ubuntu device (LNX01) for remote
# installation of Network Agent for Linux and KES for Linux from Kaspersky Security Center.
#
# Lab: ksc-lab-02-02-ip-discovery-tagging-linux-agents. Validation status: static review.
# What it does (each step can be previewed with --dry-run):
#   1. Creates the local deployment account (default: kscdeploy). The password is set
#      interactively with passwd - it is never passed on the command line.
#   2. Installs a sudoers drop-in for that account, validated with 'visudo -cf' before it is
#      activated. KSC remote installation over SSH runs the installer with sudo; check the help
#      topic "Preparing a Linux device for remote installation" for the exact sudo rights your
#      KSC version needs and remove the drop-in after deployment (--remove).
#   3. Installs and enables openssh-server.
#   4. Allows SSH (22/tcp) only from the Administration Server and UDP 15000 (Network Agent
#      management signals) from the server segment in ufw.
#
# Usage:
#   sudo ./prepare-linux-remote-install.sh [--user NAME] [--ksc 10.0.100.20] [--server-net 10.0.100.0/24] [--dry-run]
#   sudo ./prepare-linux-remote-install.sh --remove [--user NAME]
set -euo pipefail

DEPLOY_USER="kscdeploy"
KSC_ADDR="10.0.100.20"
SERVER_NET="10.0.100.0/24"
DRY_RUN=0
REMOVE=0

run() {
    if [ "$DRY_RUN" -eq 1 ]; then echo "DRY-RUN: $*"; else "$@"; fi
}

while [ $# -gt 0 ]; do
    case "$1" in
        --user) DEPLOY_USER="$2"; shift ;;
        --ksc) KSC_ADDR="$2"; shift ;;
        --server-net) SERVER_NET="$2"; shift ;;
        --dry-run) DRY_RUN=1 ;;
        --remove) REMOVE=1 ;;
        *) echo "Unknown argument: $1" >&2; exit 2 ;;
    esac
    shift
done

if [ "$DRY_RUN" -eq 0 ] && [ "$(id -u)" -ne 0 ]; then
    echo "Run as root (sudo)." >&2
    exit 1
fi

DROPIN="/etc/sudoers.d/90-ksc-remote-install"

if [ "$REMOVE" -eq 1 ]; then
    run rm -f "$DROPIN"
    run ufw delete allow from "$KSC_ADDR" to any port 22 proto tcp || true
    echo "Removed sudo drop-in and SSH rule. Lock or delete the account with: sudo usermod -L $DEPLOY_USER"
    exit 0
fi

# 1. Account
if id "$DEPLOY_USER" >/dev/null 2>&1; then
    echo "Account $DEPLOY_USER exists."
else
    run useradd --create-home --shell /bin/bash "$DEPLOY_USER"
    echo "Set the password for $DEPLOY_USER (typed interactively):"
    run passwd "$DEPLOY_USER"
fi

# 2. sudoers drop-in, validated before activation
tmp="$(mktemp)"
trap 'rm -f "$tmp"' EXIT
printf '# Lab only: KSC remote installation account. Remove after deployment.\n%s ALL=(ALL) NOPASSWD: ALL\n' \
    "$DEPLOY_USER" > "$tmp"
if [ "$DRY_RUN" -eq 1 ]; then
    echo "DRY-RUN: install sudoers drop-in $DROPIN with content:"
    cat "$tmp"
else
    visudo -cf "$tmp"
    install -m 0440 -o root -g root "$tmp" "$DROPIN"
fi

# 3. SSH server
run apt-get update
run apt-get install -y openssh-server
run systemctl enable --now ssh

# 4. Host firewall
run ufw allow from "$KSC_ADDR" to any port 22 proto tcp
run ufw allow from "$SERVER_NET" to any port 15000 proto udp
run ufw --force enable
run ufw status numbered
