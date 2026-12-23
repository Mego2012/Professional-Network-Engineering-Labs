#!/usr/bin/env bash
# oracle-drill.sh - timeline and RMAN script generator for the Oracle recovery drill (lab 04-03).
#
# Lab: vbr-lab-04-03-oracle-recovery-drill   Validation status: static review (bash -n and ShellCheck clean;
# not executed against a database).
#
# Usage:
#   oracle-drill.sh mark EVENT          append "UTC-time EVENT" to the drill log (events: T0, DETECTED, RESTORE_START,
#                                       OPEN, VERIFIED, or any word)
#   oracle-drill.sh report [-r MIN]     print the log and the minutes from T0 to OPEN and VERIFIED; compares with the
#                                       RTO target -r (default 60)
#   oracle-drill.sh pitr -s SCN [-p PDB]
#                                       print an RMAN script for point-in-time recovery of one PDB to SCN
#   oracle-drill.sh other -d DBID -b BACKUP_ID -c AUTOBACKUP_PIECE [-s SCN]
#                                       print an RMAN script that restores the control file, database and archived logs
#                                       of another server's backup (SEND srcBackup=...) on this server; with -s the
#                                       recovery stops at SCN, without it RMAN recovers to the last backed-up log and
#                                       ends with RMAN-06054 (expected: open with RESETLOGS)
#
# The script prints RMAN commands for review; it never runs RMAN itself. No credentials are used.

set -euo pipefail

LOG="${DRILL_LOG:-${HOME}/oracle-drill.log}"
PDB="ORCLPDB1"
RTO=60
SCN=""
DBID=""
BACKUP_ID=""
PIECE=""
LIB="/opt/veeam/VeeamPluginforOracleRMAN/libOracleRMANPlugin.so"

die() { printf 'ERROR: %s\n' "$*" >&2; exit 1; }
usage() { sed -n '2,25p' "$0"; exit 1; }

do_mark() {
    local event="${1:-}"
    [[ ${event} =~ ^[A-Za-z0-9_-]+$ ]] || die "event must be one word"
    printf '%s %s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "${event}" >> "${LOG}"
    tail -n 1 "${LOG}"
}

epoch_of() {
    # first timestamp recorded for event $1, as epoch seconds (empty if missing)
    local ts
    ts=$(awk -v e="$1" '$2 == e { print $1; exit }' "${LOG}")
    [[ -n ${ts} ]] && date -u -d "${ts}" +%s
}

do_report() {
    [[ -f ${LOG} ]] || die "no drill log at ${LOG}"
    cat "${LOG}"
    local t0 ev t
    t0=$(epoch_of T0 || true)
    [[ -n ${t0} ]] || die "event T0 not recorded"
    for ev in DETECTED RESTORE_START OPEN VERIFIED; do
        t=$(epoch_of "${ev}" || true)
        if [[ -n ${t} ]]; then
            printf '%-14s +%d min\n' "${ev}" $(( (t - t0) / 60 ))
        fi
    done
    t=$(epoch_of VERIFIED || true)
    if [[ -n ${t} ]]; then
        if (( (t - t0) / 60 <= RTO )); then echo "RTO target ${RTO} min: MET"; else echo "RTO target ${RTO} min: MISSED"; fi
    fi
}

do_pitr() {
    [[ ${SCN} =~ ^[0-9]+$ ]] || die "-s SCN required (number)"
    cat <<RMAN
# RMAN script - PITR of pluggable database ${PDB} to SCN ${SCN} (review before running: rman target /)
ALTER PLUGGABLE DATABASE ${PDB} CLOSE IMMEDIATE;
RUN {
  SET UNTIL SCN ${SCN};
  RESTORE PLUGGABLE DATABASE ${PDB};
  RECOVER PLUGGABLE DATABASE ${PDB};
}
ALTER PLUGGABLE DATABASE ${PDB} OPEN RESETLOGS;
EXIT;
RMAN
}

do_other() {
    [[ ${DBID} =~ ^[0-9]+$ ]] || die "-d DBID required (number)"
    [[ ${BACKUP_ID} =~ ^[0-9a-fA-F-]{36}$ ]] || die "-b BACKUP_ID required (GUID from OracleRMANConfigTool --get-backup-for-restore)"
    [[ ${PIECE} =~ ^[A-Za-z0-9_.-]+$ ]] || die "-c AUTOBACKUP_PIECE required (control file autobackup piece name)"
    local until=""
    if [[ -n ${SCN} ]]; then
        [[ ${SCN} =~ ^[0-9]+$ ]] || die "-s must be a number"
        until="  SET UNTIL SCN ${SCN};"
    fi
    cat <<RMAN
# RMAN script - restore another server's database on this server (review before running: rman target /)
# Prerequisites: same OS distribution as the source, Veeam Plug-in installed and configured here, an init/spfile
# with the source DB_NAME, instance started NOMOUNT, OracleRMANConfigTool --set-auth-data-for-restore done.
SET DBID ${DBID};
RUN {
  ALLOCATE CHANNEL ch1 TYPE sbt_tape PARMS "SBT_LIBRARY=${LIB}" SEND "srcBackup=${BACKUP_ID}";
  SET CONTROLFILE AUTOBACKUP FORMAT FOR DEVICE TYPE 'SBT_TAPE' TO '%F_RMAN_AUTOBACKUP.vab';
  RESTORE CONTROLFILE FROM '${PIECE}';
  ALTER DATABASE MOUNT;
${until}
  RESTORE DATABASE;
  RECOVER DATABASE;
}
ALTER DATABASE OPEN RESETLOGS;
EXIT;
RMAN
}

[[ $# -ge 1 ]] || usage
CMD="$1"; shift
ARG1=""
if [[ ${CMD} == mark ]]; then ARG1="${1:-}"; shift || true; fi
while getopts ":r:s:p:d:b:c:" opt; do
    case ${opt} in
        r) RTO="${OPTARG}" ;;
        s) SCN="${OPTARG}" ;;
        p) PDB="${OPTARG}" ;;
        d) DBID="${OPTARG}" ;;
        b) BACKUP_ID="${OPTARG}" ;;
        c) PIECE="${OPTARG}" ;;
        *) usage ;;
    esac
done
[[ ${RTO} =~ ^[0-9]+$ ]] || die "-r must be minutes"
[[ ${PDB} =~ ^[A-Za-z0-9_]+$ ]] || die "-p must be a PDB name"

case ${CMD} in
    mark) do_mark "${ARG1}" ;;
    report) do_report ;;
    pitr) do_pitr ;;
    other) do_other ;;
    *) usage ;;
esac
