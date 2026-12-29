#!/usr/bin/env bash
# INET01 for lab ccnacbr-lab-01-06: the simulated Internet (Ubuntu Server 24.04 LTS, root, lab only).
#   ens3 203.0.113.80/24 and 198.51.100.77/32 (secondary). nginx receives uploads on 443 (self-signed)
#   and answers beacons on 80. The access log records the client PORT so the 5-tuple can be rebuilt.
set -euo pipefail

ip addr add 198.51.100.77/32 dev ens3 2>/dev/null || true
apt-get update -q
apt-get install -y -q nginx openssl
openssl req -x509 -newkey rsa:2048 -nodes -days 30 -subj "/CN=drop.example.net" \
  -keyout /etc/ssl/private/lab-drop.key -out /etc/ssl/certs/lab-drop.crt

cat > /etc/nginx/conf.d/lab0106.conf <<'NGX'
log_format tuple '$remote_addr:$remote_port -> $server_addr:$server_port [$time_iso8601] '
                 '"$request" $status req_bytes=$request_length';
server {
  listen 198.51.100.77:443 ssl;
  ssl_certificate     /etc/ssl/certs/lab-drop.crt;
  ssl_certificate_key /etc/ssl/private/lab-drop.key;
  client_max_body_size 200m;
  access_log /var/log/nginx/lab-tuple.log tuple;
  location / { return 200 "ok\n"; }
}
server {
  listen 198.51.100.77:80;
  access_log /var/log/nginx/lab-tuple.log tuple;
  location / { return 204; }
}
NGX
nginx -t && systemctl reload nginx
echo "INET01 ready."
