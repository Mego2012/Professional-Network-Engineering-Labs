# shellcheck shell=bash
# Helper functions for ccna-lab-01-05 (sourced by the part-*.sh scripts, not run directly).
# Every "device" in the sandbox is a Linux network namespace: its own interfaces, addresses,
# ARP table and routing table, sharing the host's single kernel (the same isolation containers use).

ns() { ip netns exec "$@"; }

# mkns NAME [router]  - create a namespace; "router" enables IPv4 forwarding inside it
mkns() {
    ip netns add "$1"
    ns "$1" ip link set lo up
    if [ "${2:-}" = "router" ]; then
        ns "$1" sysctl -qw net.ipv4.ip_forward=1
    fi
}

# p2p NS_A IF_A ADDR_A NS_B IF_B ADDR_B  - a virtual cable (veth pair) between two namespaces.
# ADDR is "-" when that end gets no IP address (for example a bridge port).
p2p() {
    ip link add "$2" netns "$1" type veth peer name "$5" netns "$4"
    ns "$1" ip link set "$2" up
    ns "$4" ip link set "$5" up
    if [ "$3" != "-" ]; then ns "$1" ip address add "$3" dev "$2"; fi
    if [ "$6" != "-" ]; then ns "$4" ip address add "$6" dev "$5"; fi
}

# mkbridge NS PORT...  - a virtual switch (Linux bridge br0) inside NS with the given ports
mkbridge() {
    local n="$1"; shift
    ns "$n" ip link add br0 type bridge
    ns "$n" ip link set br0 up
    for p in "$@"; do
        ns "$n" ip link set "$p" master br0
    done
}

# wan_delay NS IF DELAY  - add one-way delay on the egress of an interface (tc netem)
wan_delay() {
    ns "$1" tc qdisc replace dev "$2" root netem delay "$3"
}
