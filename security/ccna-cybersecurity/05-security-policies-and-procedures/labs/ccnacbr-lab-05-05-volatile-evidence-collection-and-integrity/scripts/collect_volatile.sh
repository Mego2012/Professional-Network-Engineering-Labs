#!/usr/bin/env bash
# Lab 05-05: live-response collection on a Linux host in order of volatility (NIST SP 800-86 / RFC 3227).
# Writes every artefact to an EXTERNAL case directory (USB stick or NFS share), never to the suspect disk,
# records start/end time in UTC and a SHA-256 for each file in manifest.csv.
#   sudo bash collect_volatile.sh /mnt/evidence/CASE-2026-014 [--memory /path/to/avml]
set -euo pipefail
export LC_ALL=C

CASE_DIR=${1:?usage: collect_volatile.sh <external-case-dir> [--memory <avml-binary>]}
AVML=""
if [ "${2:-}" = "--memory" ]; then AVML=${3:?path to avml binary}; fi
HOST=$(hostname)
OUT="$CASE_DIR/$HOST-$(date -u +%Y%m%dT%H%M%SZ)"
mkdir -p "$OUT"
MANIFEST="$OUT/manifest.csv"
echo "seq,artefact,command,start_utc,end_utc,sha256" > "$MANIFEST"
SEQ=0

collect() {               # collect <artefact-name> <command...>
  local name=$1; shift
  SEQ=$((SEQ + 1))
  local file
  file="$OUT/$(printf '%02d' "$SEQ")-$name.txt"
  local start end hash
  start=$(date -u +%Y-%m-%dT%H:%M:%S.%NZ)
  "$@" > "$file" 2>&1 || echo "[collector] command exited $?" >> "$file"
  end=$(date -u +%Y-%m-%dT%H:%M:%S.%NZ)
  hash=$(sha256sum "$file" | cut -d' ' -f1)
  printf '%s,%s,"%s",%s,%s,%s\n' "$SEQ" "$name" "$*" "$start" "$end" "$hash" >> "$MANIFEST"
  echo "[$SEQ] $name -> $(basename "$file")"
}

# 1. system time first: every later timestamp is interpreted against it
collect system-time bash -c 'date -u; timedatectl 2>/dev/null || true'
# 2. memory (most volatile, and every later command changes it) - optional, needs AVML or LiME
if [ -n "$AVML" ]; then
  SEQ=$((SEQ + 1)); s=$(date -u +%Y-%m-%dT%H:%M:%S.%NZ)
  "$AVML" "$OUT/$(printf '%02d' "$SEQ")-memory.lime"
  e=$(date -u +%Y-%m-%dT%H:%M:%S.%NZ)
  h=$(sha256sum "$OUT/$(printf '%02d' "$SEQ")-memory.lime" | cut -d' ' -f1)
  printf '%s,memory,"%s",%s,%s,%s\n' "$SEQ" "$AVML" "$s" "$e" "$h" >> "$MANIFEST"
fi
# 3. network state: connections and caches change in seconds
collect network-connections ss -tunap
collect arp-neighbour-cache ip neigh show
collect routing-table ip route show table all
# 4. who is on the system
collect logged-in-users bash -c 'who -a; echo; w'
# 5. processes and what they have open
collect processes ps -eo pid,ppid,user,lstart,etime,cmd --sort=pid
collect open-files bash -c 'command -v lsof >/dev/null && lsof -nP -i || echo "lsof not installed"'
collect process-exe-links bash -c 'for p in /proc/[0-9]*; do printf "%s %s\n" "${p#/proc/}" "$(readlink "$p/exe" 2>/dev/null)"; done'
# 6. configuration that is volatile in practice
collect network-config ip -d address show
collect kernel-modules lsmod
collect mounts cat /proc/mounts
# 7. less volatile but still on the live system
collect scheduled-tasks bash -c 'systemctl list-timers --all --no-pager 2>/dev/null; cat /etc/crontab /etc/cron.d/* 2>/dev/null'
collect recent-logins bash -c 'last -F -n 50 2>/dev/null || true'

# preservation: make the collected set read-only and hash the manifest itself
chmod 0444 "$OUT"/*
(cd "$OUT" && sha256sum manifest.csv > manifest.csv.sha256)
echo "collection complete: $OUT ($SEQ artefacts). Record the manifest hash on the custody form:"
cat "$OUT/manifest.csv.sha256"
