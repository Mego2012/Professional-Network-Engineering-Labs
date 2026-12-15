#!/usr/bin/env bash
# IPS1 - inline (bump-in-the-wire) intrusion prevention between CSW1 Gi0/3 and SRV1.
# ccna-lab-01-06-three-tier-wan-ngfw-ips-media. Run as root on Ubuntu 22.04/24.04 with Suricata 6 or 7
# installed beforehand (apt install -y suricata ethtool). Static review only.
#   ./IPS1.sh          start in IPS mode (copy-mode ips: matching "drop" rules block traffic)
#   ./IPS1.sh ids      start in IDS mode (copy-mode tap: traffic still bridged, rules only alert)
set -euo pipefail
cd "$(dirname "$0")"

IN="${IN:-eth1}"      # towards CSW1 Gi0/3
OUT="${OUT:-eth2}"    # towards SRV1 eth0
MODE="${1:-ips}"

command -v suricata >/dev/null || { echo "Suricata is not installed (apt install -y suricata)"; exit 1; }

# The sensor has no IP address on the data path: it is invisible at Layer 3
for i in "$IN" "$OUT"; do
    ip address flush dev "$i"
    ip link set "$i" up promisc on
    # Offloads merge packets into super-frames that cannot be forwarded unchanged
    ethtool -K "$i" gro off lro off tso off gso off 2>/dev/null || true
done

install -d /etc/suricata/lab /var/log/suricata
sed -e "s/@IN@/$IN/g" -e "s/@OUT@/$OUT/g" ips1/suricata-ips.yaml > /etc/suricata/lab/suricata-ips.yaml
if [ "$MODE" = "ids" ]; then
    sed -i 's/copy-mode: ips/copy-mode: tap/' /etc/suricata/lab/suricata-ips.yaml
fi
cp ips1/lab.rules /etc/suricata/lab/lab.rules

pkill -x suricata 2>/dev/null || true
sleep 1
suricata -T -c /etc/suricata/lab/suricata-ips.yaml -S /etc/suricata/lab/lab.rules
suricata -D -c /etc/suricata/lab/suricata-ips.yaml -S /etc/suricata/lab/lab.rules --af-packet -k none
echo "Suricata started in $MODE mode between $IN and $OUT; alerts in /var/log/suricata/fast.log"
