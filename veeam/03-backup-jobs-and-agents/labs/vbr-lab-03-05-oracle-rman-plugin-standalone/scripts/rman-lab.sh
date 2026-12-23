#!/usr/bin/env bash
# rman-lab.sh - Oracle test data and RMAN commands for the Veeam Plug-in for Oracle RMAN labs (03-05, 03-06, 04-03).
#
# Labs: vbr-lab-03-05-oracle-rman-plugin-standalone, vbr-lab-03-06-managed-plugin-policy-and-backup-copy,
#       vbr-lab-04-03-oracle-recovery-drill.   Validation status: static review (bash -n and ShellCheck clean;
#       not executed against a database).
#
# Run as the oracle OS user (member of dba/OSDBA) on ORA01 with ORACLE_HOME and ORACLE_SID set.
# Uses OS authentication only ("/ as sysdba", "rman target /"): no password appears in this script or on a
# command line.
#
# Usage:
#   rman-lab.sh check                 read-only: log mode, SBT_TAPE configuration, FRA, plug-in config file
#   rman-lab.sh archivelog            switches the database to ARCHIVELOG mode (restarts the instance)
#   rman-lab.sh seed [-p PDB]         creates tablespace LABTS and table LABAPP.ORDERS with 10,000 rows in the PDB
#   rman-lab.sh addrows [-p PDB] [-n N]  inserts N rows, prints SCN and time (use them as PITR targets)
#   rman-lab.sh count [-p PDB]        prints the row count and the max order id (verification after restores)
#   rman-lab.sh backup                RMAN: BACKUP DATABASE PLUS ARCHIVELOG to the default device (SBT_TAPE = Veeam)
#   rman-lab.sh archlog               RMAN: BACKUP ARCHIVELOG ALL NOT BACKED UP
#   rman-lab.sh list                  RMAN: LIST BACKUP SUMMARY; SHOW ALL
#   rman-lab.sh validate              RMAN: RESTORE DATABASE VALIDATE (reads backups from Veeam, writes nothing)
#   rman-lab.sh logrpo                read-only: age of the newest archived-log backup and of the newest full/incr
#                                     backup on SBT_TAPE (the achieved log RPO right now, in minutes)

set -euo pipefail

PDB="ORCLPDB1"
# shellcheck disable=SC2016  # literal container name, not a variable
CDB_ROOT='CDB$ROOT'
ROWS=1000

die() { printf 'ERROR: %s\n' "$*" >&2; exit 1; }
usage() { sed -n '2,26p' "$0"; exit 1; }


sql() {
    # $1 = container (CDB root or a PDB name); SQL text from stdin
    {
        printf 'WHENEVER SQLERROR EXIT SQL.SQLCODE\nSET PAGESIZE 100 LINESIZE 200 FEEDBACK ON\n'
        printf 'ALTER SESSION SET CONTAINER = %s;\n' "$1"
        cat
        printf 'EXIT;\n'
    } | "${SQLPLUS}" -S / as sysdba
}

rman_run() {
    # RMAN script from stdin; EXIT is appended as recommended by Veeam/Oracle
    { cat; printf 'EXIT;\n'; } | "${RMAN}" target /
}

do_check() {
    sql "${CDB_ROOT}" <<'SQL'
SELECT name, log_mode, open_mode FROM v$database;
SELECT name, value FROM v$parameter WHERE name IN ('db_recovery_file_dest','db_recovery_file_dest_size','control_file_record_keep_time');
SQL
    printf 'SHOW DEFAULT DEVICE TYPE;\nSHOW CHANNEL;\nSHOW DEVICE TYPE;\n' | rman_run
    ls -l /opt/veeam/VeeamPluginforOracleRMAN/veeam_config.xml 2>/dev/null || echo "veeam_config.xml not found (plug-in not configured yet)"
}

do_archivelog() {
    "${SQLPLUS}" -S / as sysdba <<'SQL'
SHUTDOWN IMMEDIATE
STARTUP MOUNT
ALTER DATABASE ARCHIVELOG;
ALTER DATABASE OPEN;
ALTER PLUGGABLE DATABASE ALL OPEN;
ALTER PLUGGABLE DATABASE ALL SAVE STATE;
ARCHIVE LOG LIST
EXIT;
SQL
}

do_seed() {
    sql "${PDB}" <<'SQL'
CREATE TABLESPACE labts DATAFILE SIZE 200M AUTOEXTEND ON NEXT 50M MAXSIZE 2G;
CREATE USER labapp NO AUTHENTICATION DEFAULT TABLESPACE labts QUOTA UNLIMITED ON labts;
CREATE TABLE labapp.orders (
  order_id   NUMBER PRIMARY KEY,
  created_at TIMESTAMP DEFAULT SYSTIMESTAMP,
  customer   VARCHAR2(40),
  amount     NUMBER(10,2)
) TABLESPACE labts;
INSERT INTO labapp.orders (order_id, customer, amount)
  SELECT level, 'CUST' || TO_CHAR(MOD(level, 500)), ROUND(DBMS_RANDOM.VALUE(1, 5000), 2)
  FROM dual CONNECT BY level <= 10000;
COMMIT;
SELECT COUNT(*) AS rows_seeded FROM labapp.orders;
SQL
}

do_addrows() {
    sql "${PDB}" <<SQL
INSERT INTO labapp.orders (order_id, customer, amount)
  SELECT (SELECT NVL(MAX(order_id), 0) FROM labapp.orders) + level, 'CUST-NEW', 100
  FROM dual CONNECT BY level <= ${ROWS};
COMMIT;
SELECT COUNT(*) AS row_count, MAX(order_id) AS max_id FROM labapp.orders;
SELECT TO_CHAR(SYSTIMESTAMP, 'YYYY-MM-DD HH24:MI:SS') AS now_time, CURRENT_SCN FROM v\$database;
SQL
}

do_count() {
    sql "${PDB}" <<'SQL'
SELECT COUNT(*) AS row_count, MAX(order_id) AS max_id FROM labapp.orders;
SQL
}

do_logrpo() {
    sql "${CDB_ROOT}" <<'SQL'
COLUMN kind FORMAT A12
SELECT CASE s.backup_type WHEN 'L' THEN 'ARCHIVELOG' WHEN 'D' THEN 'FULL' WHEN 'I' THEN 'INCREMENTAL' END AS kind,
       TO_CHAR(MAX(s.completion_time), 'YYYY-MM-DD HH24:MI:SS') AS newest,
       ROUND((SYSDATE - MAX(s.completion_time)) * 1440) AS age_minutes
  FROM v$backup_set s
 WHERE EXISTS (SELECT 1 FROM v$backup_piece p WHERE p.set_stamp = s.set_stamp AND p.set_count = s.set_count AND p.device_type = 'SBT_TAPE')
 GROUP BY s.backup_type
 ORDER BY 1;
SQL
}

[[ $# -ge 1 ]] || usage
CMD="$1"; shift
while getopts ":p:n:" opt; do
    case ${opt} in
        p) PDB="${OPTARG}" ;;
        n) ROWS="${OPTARG}" ;;
        *) usage ;;
    esac
done
[[ ${ROWS} =~ ^[0-9]+$ ]] || die "-n must be a number"
[[ ${PDB} =~ ^[A-Za-z0-9_]+$ ]] || die "-p must be a PDB name"
[[ -n ${ORACLE_HOME:-} && -n ${ORACLE_SID:-} ]] || die "set ORACLE_HOME and ORACLE_SID (e.g. . oraenv)"
SQLPLUS="${ORACLE_HOME}/bin/sqlplus"
RMAN="${ORACLE_HOME}/bin/rman"

case ${CMD} in
    check) do_check ;;
    archivelog) do_archivelog ;;
    seed) do_seed ;;
    addrows) do_addrows ;;
    count) do_count ;;
    backup) printf 'RUN { BACKUP DATABASE PLUS ARCHIVELOG; }\n' | rman_run ;;
    archlog) printf 'BACKUP ARCHIVELOG ALL NOT BACKED UP;\n' | rman_run ;;
    list) printf 'LIST BACKUP SUMMARY;\nSHOW ALL;\n' | rman_run ;;
    logrpo) do_logrpo ;;
    validate) printf 'RESTORE DATABASE VALIDATE;\n' | rman_run ;;
    *) usage ;;
esac
