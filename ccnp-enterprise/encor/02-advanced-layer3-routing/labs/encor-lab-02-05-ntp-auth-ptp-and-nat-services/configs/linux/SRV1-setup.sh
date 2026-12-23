#!/usr/bin/env bash
# SRV1 (Ubuntu 22.04/24.04) — addressing, chrony NTP client with symmetric keys, test web service.
# Run as root. The key value is a lab placeholder: replace it in both places for any real use.
set -euo pipefail
ip addr add 10.0.100.10/24 dev eth0 || true
ip link set eth0 up
ip route replace default via 10.0.100.1

apt-get install -y chrony openssl python3

cat > /etc/chrony/chrony.keys <<'KEYS'
2 MD5 CHANGE_ME_LAB_ONLY
KEYS
chmod 640 /etc/chrony/chrony.keys

cat > /etc/chrony/conf.d/lab.conf <<'CONF'
# Two authenticated internal servers; iburst speeds up the first synchronisation
server 10.0.0.1 iburst key 2
server 10.0.0.2 iburst key 2
keyfile /etc/chrony/chrony.keys
CONF
# Disable the distribution pools so only the lab servers are used
sed -i 's/^pool /# pool /' /etc/chrony/chrony.conf
systemctl restart chrony

# Self-signed HTTPS test service on 443 (published as 203.0.113.30:443)
mkdir -p /srv/www && echo "SRV1 via static PAT" > /srv/www/index.html
openssl req -x509 -newkey rsa:2048 -nodes -days 7 -subj "/CN=srv1.lab.example.com" \
  -keyout /srv/www/key.pem -out /srv/www/cert.pem
cat > /srv/www/serve.py <<'PY'
import http.server
import ssl

ctx = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
ctx.load_cert_chain("/srv/www/cert.pem", "/srv/www/key.pem")
handler = lambda *a, **k: http.server.SimpleHTTPRequestHandler(*a, directory="/srv/www", **k)
httpd = http.server.ThreadingHTTPServer(("0.0.0.0", 443), handler)
httpd.socket = ctx.wrap_socket(httpd.socket, server_side=True)
httpd.serve_forever()
PY
nohup python3 /srv/www/serve.py >/var/log/srv1-https.log 2>&1 &
echo "SRV1 ready: chronyc sources -v ; chronyc authdata"
