#!/usr/bin/env bash
# kscl-fault.sh - inject and restore lab faults on a KSC Linux 16.x host (KSCL01).
#
# Lab: ksc-lab-01-03-ksc-linux-deployment-fault-hunt. Validation status: static review.
# FOR ISOLATED LAB HOSTS ONLY. Every fault is reversible with --restore.
# The instructor (or the learner, before reading section 11) injects faults; the learner
# diagnoses them with kscl-health-check.sh, systemctl, journalctl, ss and ufw.
#
# Faults:
#   db        - stop and disable the DBMS service (PostgreSQL by default)
#   firewall  - add an explicit ufw DENY rule for TCP 13000 (Network Agent TLS port)
#   iam       - stop the IAM service used by Web Console 16 logons (kliam_srv)
#   hosts     - map the server FQDN to 127.0.1.1 in /etc/hosts (Debian/Ubuntu installer habit)
#
# Usage:
#   sudo ./kscl-fault.sh --list
#   sudo ./kscl-fault.sh --inject db [--dry-run]
#   sudo ./kscl-fault.sh --restore db [--dry-run]
#   sudo ./kscl-fault.sh --restore all
set -euo pipefail

DB_SERVICE="${DB_SERVICE:-postgresql}"
FQDN="${KSC_FQDN:-kscl01.corp.example.com}"
STATE_DIR="/var/tmp/kscl-lab-faults"
DRY_RUN=0
ACTION=""
FAULT=""

run() {
    if [ "$DRY_RUN" -eq 1 ]; then
        echo "DRY-RUN: $*"
    else
        "$@"
    fi
}

need_root() {
    if [ "$DRY_RUN" -eq 0 ] && [ "$(id -u)" -ne 0 ]; then
        echo "Run as root (sudo)." >&2
        exit 1
    fi
}

list_faults() {
    cat <<'LIST'
db        DBMS service stopped and disabled
firewall  ufw DENY 13000/tcp
iam       kliam_srv stopped
hosts     FQDN mapped to 127.0.1.1 in /etc/hosts
LIST
}

inject() {
    case "$1" in
        db)
            run systemctl disable --now "$DB_SERVICE"
            ;;
        firewall)
            run ufw insert 1 deny 13000/tcp
            ;;
        iam)
            run systemctl stop kliam_srv
            ;;
        hosts)
            run mkdir -p "$STATE_DIR"
            run cp -p /etc/hosts "$STATE_DIR/hosts.before"
            if [ "$DRY_RUN" -eq 1 ]; then
                echo "DRY-RUN: append '127.0.1.1 $FQDN ${FQDN%%.*}' to /etc/hosts"
            else
                printf '127.0.1.1\t%s %s\n' "$FQDN" "${FQDN%%.*}" >> /etc/hosts
            fi
            ;;
        *)
            echo "Unknown fault: $1" >&2
            exit 2
            ;;
    esac
    echo "Injected: $1"
}

restore() {
    case "$1" in
        db)
            run systemctl enable --now "$DB_SERVICE"
            run systemctl restart kladminserver_srv
            ;;
        firewall)
            # 'ufw delete deny 13000/tcp' removes the rule added by inject
            run ufw delete deny 13000/tcp || true
            ;;
        iam)
            run systemctl start kliam_srv
            ;;
        hosts)
            if [ -f "$STATE_DIR/hosts.before" ]; then
                run cp -p "$STATE_DIR/hosts.before" /etc/hosts
            else
                echo "No saved /etc/hosts; remove the 127.0.1.1 $FQDN line manually." >&2
            fi
            ;;
        all)
            for f in hosts iam firewall db; do restore "$f"; done
            return
            ;;
        *)
            echo "Unknown fault: $1" >&2
            exit 2
            ;;
    esac
    echo "Restored: $1"
}

while [ $# -gt 0 ]; do
    case "$1" in
        --list) ACTION="list" ;;
        --inject) ACTION="inject"; FAULT="${2:-}"; shift ;;
        --restore) ACTION="restore"; FAULT="${2:-}"; shift ;;
        --dry-run) DRY_RUN=1 ;;
        *) echo "Unknown argument: $1" >&2; exit 2 ;;
    esac
    shift
done

case "$ACTION" in
    list) list_faults ;;
    inject) need_root; inject "$FAULT" ;;
    restore) need_root; restore "$FAULT" ;;
    *) echo "Usage: $0 --list | --inject FAULT | --restore FAULT|all [--dry-run]" >&2; exit 2 ;;
esac
