#!/bin/sh
# MACsec with static secure association keys (no MKA) - run on H1 and H2 as root, encor-lab-14-14.
# Usage: macsec-static.sh <local-ip/len> <peer-mac>
# Keys are read from the environment: TX_KEY (this host's SAK) and RX_KEY (the peer's SAK), 32 hex characters
# each (128-bit, GCM-AES-128). H1's TX_KEY is H2's RX_KEY and vice versa. Generate with: openssl rand -hex 16
set -eu
LOCAL_IP="$1"
PEER_MAC="$2"
: "${TX_KEY:?export TX_KEY first}"
: "${RX_KEY:?export RX_KEY first}"

ip link del macsec0 2>/dev/null || true
ip link add link eth0 macsec0 type macsec port 1 encrypt on replay on window 0
ip macsec add macsec0 tx sa 0 pn 1 on key 01 "$TX_KEY"
ip macsec add macsec0 rx port 1 address "$PEER_MAC"
ip macsec add macsec0 rx port 1 address "$PEER_MAC" sa 0 pn 1 on key 02 "$RX_KEY"
ip link set macsec0 up
ip addr add "$LOCAL_IP" dev macsec0
ip macsec show macsec0
