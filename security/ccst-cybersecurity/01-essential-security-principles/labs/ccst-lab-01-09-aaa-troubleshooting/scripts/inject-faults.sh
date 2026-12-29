#!/usr/bin/env bash
# Inject the Lab 01-09 faults. Run ONCE per machine after taking a snapshot named "pre-faults".
# The learner should not read this file before finishing the lab (the answer key is in the README).
#   AAA1 (root):   ./inject-faults.sh aaa1
#   JUMP1 (root):  ./inject-faults.sh jump1
#   WS1 (root):    ./inject-faults.sh ws1
# R1: paste configs/broken/R1.cfg.
set -euo pipefail
role="${1:?aaa1|jump1|ws1}"

case "${role}" in
  aaa1)
    conf=/etc/freeradius/3.0/clients.conf
    cp -n "${conf}" "${conf}.pre-faults"
    # unknown client: R1's address is mistyped in the client block
    sed -i '/client r1-mgmt/,/}/ s/ipaddr *= *10\.10\.99\.1$/ipaddr    = 10.10.99.11/' "${conf}"
    # shared secret drift: the server-side secret no longer matches the one on R1
    sed -i '/client r1-mgmt/,/}/ s/^\( *secret *= *\)\(.*\)$/\1\2-rotated/' "${conf}"
    # password policy: lockout after 3 failures, never unlocks automatically
    sed -i 's/^#* *deny *=.*/deny = 3/; s/^#* *unlock_time *=.*/unlock_time = 0/' /etc/security/faillock.conf
    systemctl restart freeradius
    echo "aaa1 faults injected"
    ;;
  jump1)
    timedatectl set-ntp false
    date -s '+4 minutes' > /dev/null
    echo "jump1 faults injected"
    ;;
  ws1)
    apt-get install -y sshpass > /dev/null
    cat > /usr/local/bin/lab-legacy-sync.sh <<'SYNC'
#!/usr/bin/env bash
# "Legacy sync job" still using an old password for carol (a random wrong value each run)
SSHPASS="$(openssl rand -hex 8)" sshpass -e ssh -o StrictHostKeyChecking=accept-new \
  -o PubkeyAuthentication=no -o ConnectTimeout=5 carol@10.10.99.10 true || true
SYNC
    chmod 755 /usr/local/bin/lab-legacy-sync.sh
    cat > /etc/systemd/system/lab-legacy-sync.service <<'UNIT'
[Unit]
Description=Legacy file sync (lab)
[Service]
Type=oneshot
ExecStart=/usr/local/bin/lab-legacy-sync.sh
UNIT
    cat > /etc/systemd/system/lab-legacy-sync.timer <<'UNIT'
[Unit]
Description=Run legacy file sync every minute (lab)
[Timer]
OnBootSec=30
OnUnitActiveSec=60
[Install]
WantedBy=timers.target
UNIT
    systemctl daemon-reload
    systemctl enable --now lab-legacy-sync.timer
    echo "ws1 faults injected"
    ;;
  *) echo "unknown role ${role}"; exit 2 ;;
esac
