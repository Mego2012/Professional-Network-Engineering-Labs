#!/usr/bin/env bash
# collect-linux-volatile.sh - read-only volatile-data collection from a Linux host, in order of volatility
# (RFC 3227), with SHA-256 manifest. Output goes to a separate disk/path, never to the suspect's data.
# Usage: sudo bash collect-linux-volatile.sh /media/irdisk/case-2026-001
set -euo pipefail
OUT="${1:?output directory on evidence media}"
umask 077
mkdir -p "$OUT"
run() { local name="$1"; shift; { echo "# $(date -u +%FT%TZ) $*"; "$@"; } > "$OUT/$name.txt" 2>&1 || true; }

run 00-date-time       date -u
run 01-network-conns   ss -tanup
run 02-arp-neighbours  ip neigh
run 03-routes          ip route
run 04-processes       ps auxww --forest
run 05-logged-on       who -a
run 06-open-files      lsof -nP -i
run 07-kernel-modules  lsmod
run 08-mounts          findmnt
run 09-last-logins     last -Faiw
run 10-crontabs        bash -c 'ls -la /etc/cron.* /var/spool/cron/crontabs 2>/dev/null'
tar -czf "$OUT/11-logs.tgz" /var/log/auth.log* /var/log/syslog* 2>/dev/null || true

(cd "$OUT" && sha256sum ./* > MANIFEST.sha256)
echo "Collected $(ls "$OUT" | wc -l) items into $OUT; manifest: $OUT/MANIFEST.sha256"
