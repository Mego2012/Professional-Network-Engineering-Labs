#!/usr/bin/env python3
"""Lab 04-13: a zero-trust segmentation test bench built from Linux network namespaces (run as root on a lab VM).

  sudo python3 zt_netns.py up                     # create namespaces zt-<host>, router zt-fw01, listeners
  sudo python3 zt_netns.py load <ruleset.nft>     # load an nftables ruleset into zt-fw01
  sudo python3 zt_netns.py test [--json]          # run data/flow-matrix.csv, compare with expectations
  sudo python3 zt_netns.py down                   # remove everything
Each zone is a bridge inside zt-fw01; each host is a namespace with one veth into its zone bridge. Only use a
disposable lab VM: the script creates and deletes namespaces whose names start with 'zt-'.
"""
import argparse
import csv
import json
import os
import subprocess
import sys
import time

HERE = os.path.dirname(os.path.abspath(__file__))
DATA = os.path.join(HERE, "..", "data")
FW = "zt-fw01"
HAS_V6 = os.path.isdir("/proc/sys/net/ipv6")
LISTENER = r"""
import os, socket, sys, threading
V6 = os.path.isdir("/proc/sys/net/ipv6")
def serve(p):
    s = socket.socket(socket.AF_INET6 if V6 else socket.AF_INET, socket.SOCK_STREAM)
    if V6:
        s.setsockopt(socket.IPPROTO_IPV6, socket.IPV6_V6ONLY, 0)
    s.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
    s.bind(("::" if V6 else "0.0.0.0", p)); s.listen(16)
    while True:
        c, _ = s.accept(); c.close()
for p in sys.argv[1:]:
    threading.Thread(target=serve, args=(int(p),), daemon=True).start()
threading.Event().wait()
"""


def sh(*args, check=True, ns=None):
    cmd = (["ip", "netns", "exec", ns] if ns else []) + list(args)
    return subprocess.run(cmd, check=check, capture_output=True, text=True)


def rows(name):
    with open(os.path.join(DATA, name), encoding="utf-8") as fh:
        return list(csv.DictReader(fh))


def up():
    zones, hosts = {z["zone"]: z for z in rows("zones.csv")}, rows("hosts.csv")
    sh("ip", "netns", "add", FW)
    sh("ip", "link", "set", "lo", "up", ns=FW)
    sh("sysctl", "-qw", "net.ipv4.ip_forward=1", ns=FW)
    if HAS_V6:
        sh("sysctl", "-qw", "net.ipv6.conf.all.forwarding=1", ns=FW)
    else:
        print("note: kernel without IPv6 - IPv6 addresses and IPv6 flows are skipped")
    for i, z in enumerate(zones.values()):
        br = f"br{i}"
        sh("ip", "link", "add", br, "type", "bridge", ns=FW)
        for gw in z["ipv4_gw"].split():
            sh("ip", "addr", "add", f"{gw}/{z['prefix4']}", "dev", br, ns=FW)
        if z["ipv6_gw"] and HAS_V6:
            sh("ip", "addr", "add", f"{z['ipv6_gw']}/{z['prefix6']}", "dev", br, "nodad", ns=FW)
        sh("ip", "link", "set", br, "up", ns=FW)
        z["br"] = br
    for h in hosts:
        ns, z = f"zt-{h['host']}", zones[h["zone"]]
        sh("ip", "netns", "add", ns)
        sh("ip", "link", "add", f"v-{h['host']}", "type", "veth", "peer", "name", "eth0", "netns", ns)
        sh("ip", "link", "set", f"v-{h['host']}", "netns", FW)
        sh("ip", "link", "set", f"v-{h['host']}", "master", z["br"], "up", ns=FW)
        sh("ip", "link", "set", "lo", "up", ns=ns)
        sh("ip", "link", "set", "eth0", "up", ns=ns)
        for addr in h["ipv4"].split():
            sh("ip", "addr", "add", f"{addr}/{z['prefix4']}", "dev", "eth0", ns=ns)
        sh("ip", "route", "add", "default", "via", z["ipv4_gw"].split()[0], ns=ns)
        if h["ipv6"] and HAS_V6:
            sh("ip", "addr", "add", f"{h['ipv6']}/{z['prefix6']}", "dev", "eth0", "nodad", ns=ns)
            sh("ip", "-6", "route", "add", "default", "via", z["ipv6_gw"], ns=ns)
        if h["listen_ports"]:
            subprocess.Popen(["ip", "netns", "exec", ns, sys.executable, "-c", LISTENER, *h["listen_ports"].split()],
                             stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True)
    time.sleep(1)
    print(f"bench up: {len(hosts)} hosts in {len(zones)} zones behind {FW}")


def load(path):
    r = sh("nft", "-f", os.path.abspath(path), ns=FW, check=False)
    if r.returncode:
        sys.exit(r.stderr)
    print(f"loaded {path} into {FW}")


def probe(src, dst, port):
    code = (f"import socket,sys\ns=socket.create_connection(('{dst}',{port}),timeout=1)\ns.close()")
    return sh(sys.executable, "-c", code, ns=f"zt-{src}", check=False).returncode == 0


def test(as_json):
    results, bad = [], 0
    skipped = 0
    for f in rows("flow-matrix.csv"):
        if ":" in f["dst"] and not HAS_V6:
            skipped += 1
            if not as_json:
                print(f"SKIP {f['id']:>2} {f['src']:6} -> {f['dst']:>17}:{f['port']:<5} (no IPv6 in this kernel)")
            continue
        got = "allow" if probe(f["src"], f["dst"], int(f["port"])) else "deny"
        ok = got == f["expect"]
        bad += not ok
        results.append({**f, "got": got, "ok": ok})
        if not as_json:
            print(f"{'PASS' if ok else 'FAIL'} {f['id']:>2} {f['src']:6} -> {f['dst']:>17}:{f['port']:<5} "
                  f"expect {f['expect']:5} got {got:5}  {f['reason']}")
    if as_json:
        print(json.dumps(results, indent=1))
    print(f"{len(results) - bad}/{len(results)} flows as intended" + (f", {skipped} skipped" if skipped else ""))
    return bad


def down():
    for ns in sh("ip", "netns", "list").stdout.split("\n"):
        name = ns.split(" ")[0]
        if name.startswith("zt-"):
            pids = sh("ip", "netns", "pids", name, check=False).stdout.split()
            for p in pids:
                subprocess.run(["kill", p], check=False)
            sh("ip", "netns", "del", name, check=False)
    print("bench removed")


def main():
    ap = argparse.ArgumentParser()
    sub = ap.add_subparsers(dest="cmd", required=True)
    sub.add_parser("up")
    sub.add_parser("down")
    lp = sub.add_parser("load")
    lp.add_argument("ruleset")
    tp = sub.add_parser("test")
    tp.add_argument("--json", action="store_true")
    a = ap.parse_args()
    if os.geteuid() != 0:
        sys.exit("run as root on a disposable lab VM")
    if a.cmd == "up":
        up()
    elif a.cmd == "load":
        load(a.ruleset)
    elif a.cmd == "test":
        sys.exit(1 if test(a.json) else 0)
    else:
        down()


if __name__ == "__main__":
    main()
