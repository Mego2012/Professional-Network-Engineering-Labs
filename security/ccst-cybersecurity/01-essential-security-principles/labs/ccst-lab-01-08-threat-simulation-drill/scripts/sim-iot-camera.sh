#!/usr/bin/env bash
# Simulated IoT camera on IOT1: publishes telemetry to its own MQTT broker, which (like many cheap devices)
# accepts anonymous clients on cleartext port 1883. Install first: sudo apt install -y mosquitto mosquitto-clients
# and copy configs/mosquitto-insecure.conf to /etc/mosquitto/conf.d/lab.conf.
set -euo pipefail
while true; do
  mosquitto_pub -h 127.0.0.1 -t "cam/lobby/status" -m "{\"cam\":\"lobby\",\"motion\":$((RANDOM % 2)),\"fw\":\"1.0.3\"}"
  mosquitto_pub -h 127.0.0.1 -t "cam/lobby/door" -m "{\"door\":\"main\",\"state\":\"$([ $((RANDOM % 2)) -eq 0 ] && echo open || echo closed)\"}"
  sleep 10
done
