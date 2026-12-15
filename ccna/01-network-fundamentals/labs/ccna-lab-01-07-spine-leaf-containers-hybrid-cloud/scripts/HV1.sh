#!/usr/bin/env bash
# HV1 - virtualization host with containers on VLANs, for ccna-lab-01-07-spine-leaf-containers-hybrid-cloud.
# Run as root on Ubuntu 22.04/24.04 with Docker installed and the nginx:alpine image already pulled
# (docker pull nginx:alpine while the VM has Internet access, or docker load from a saved archive).
# Static review only - not executed on an emulator.
set -euo pipefail

TRUNK="${TRUNK:-eth1}"          # NIC cabled to LEAF1 Gi0/2 (802.1Q trunk: VLAN 99, 110, 120)

command -v docker >/dev/null || { echo "Docker is not installed (apt install -y docker.io)"; exit 1; }
docker image inspect nginx:alpine >/dev/null 2>&1 || { echo "Image nginx:alpine missing - pull or load it first"; exit 1; }

# 1. The host itself: management address on VLAN 99 (a VLAN sub-interface of the trunk NIC)
ip link set "$TRUNK" up
ip link add link "$TRUNK" name "$TRUNK.99" type vlan id 99
ip link set "$TRUNK.99" up
ip address add 10.20.99.10/24 dev "$TRUNK.99"
ip route replace default via 10.20.99.1

# 2. Container networks bound to VLANs: Docker creates eth1.110 / eth1.120 because the parent has a dot
docker network create -d macvlan --subnet 10.20.110.0/24 --gateway 10.20.110.1 \
    -o parent="$TRUNK.110" vlan110-web
docker network create -d macvlan --subnet 10.20.120.0/24 --gateway 10.20.120.1 \
    -o parent="$TRUNK.120" vlan120-app

# 3. Workloads: each container gets its own MAC and IP directly on the VLAN
docker run -d --name web1 --network vlan110-web --ip 10.20.110.11 nginx:alpine
docker run -d --name web2 --network vlan110-web --ip 10.20.110.12 nginx:alpine
docker run -d --name app1 --network vlan120-app --ip 10.20.120.11 nginx:alpine
# Contrast: a container on Docker's default bridge (docker0), reachable only through host port NAT
docker run -d --name nat-web -p 8080:80 nginx:alpine

for c in web1 web2 app1 nat-web; do
    docker exec "$c" sh -c "echo $c on HV1 > /usr/share/nginx/html/index.html"
done
docker ps --format 'table {{.Names}}\t{{.Image}}\t{{.Ports}}'
