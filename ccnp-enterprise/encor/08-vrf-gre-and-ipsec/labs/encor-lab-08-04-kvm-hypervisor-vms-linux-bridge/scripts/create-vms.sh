#!/usr/bin/env bash
# Create VM1 and VM2 for encor-lab-08-04 from the Ubuntu 24.04 cloud image.
# Each VM gets a thin qcow2 overlay (backing file = the shared base image) and one vNIC on
# the libvirt "default" network. Run as a user in the libvirt group; uses sudo for the image directory.
# Usage: PUBKEY=~/.ssh/id_ed25519.pub ./create-vms.sh
set -euo pipefail

IMG_DIR=/var/lib/libvirt/images
BASE="$IMG_DIR/noble-server-cloudimg-amd64.img"
PUBKEY="${PUBKEY:-$HOME/.ssh/id_ed25519.pub}"
HERE="$(cd "$(dirname "$0")" && pwd)"

[ -r "$PUBKEY" ] || { echo "No public key at $PUBKEY - create one with ssh-keygen -t ed25519" >&2; exit 1; }
if [ ! -f "$BASE" ]; then
  sudo curl -fL -o "$BASE" https://cloud-images.ubuntu.com/noble/current/noble-server-cloudimg-amd64.img
fi

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
sed "s|REPLACE_WITH_YOUR_PUBLIC_KEY|$(cat "$PUBKEY")|" "$HERE/cloud-init-user-data" > "$WORK/user-data"

for VM in vm1 vm2; do
  if virsh dominfo "$VM" >/dev/null 2>&1; then
    echo "$VM already exists - skipping"; continue
  fi
  sudo qemu-img create -f qcow2 -F qcow2 -b "$BASE" "$IMG_DIR/$VM.qcow2" 10G
  printf 'instance-id: %s\nlocal-hostname: %s\n' "$VM" "$VM" > "$WORK/meta-data-$VM"
  virt-install --connect qemu:///system \
    --name "$VM" --memory 1024 --vcpus 1 --import \
    --disk path="$IMG_DIR/$VM.qcow2",format=qcow2,bus=virtio \
    --os-variant ubuntu24.04 \
    --network network=default,model=virtio \
    --cloud-init user-data="$WORK/user-data",meta-data="$WORK/meta-data-$VM" \
    --graphics none --noautoconsole
done
virsh --connect qemu:///system list --all
