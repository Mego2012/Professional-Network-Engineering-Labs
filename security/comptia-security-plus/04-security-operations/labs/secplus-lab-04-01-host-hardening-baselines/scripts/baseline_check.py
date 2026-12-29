#!/usr/bin/env python3
"""Lab 04-01: compare a Linux host's SSH, kernel and service settings with a small CIS-inspired baseline.

Reads files (so it can audit a live host or copies collected agentlessly):
  baseline_check.py --sshd /etc/ssh/sshd_config --sysctl <file> --services <file>
On a live host create the inputs with:
  sudo sshd -T > sshd.txt ; sysctl -a 2>/dev/null > sysctl.txt
  systemctl list-units --type=service --state=running --no-legend | awk '{print $1}' > services.txt
Exit code 0 = compliant, 1 = at least one failed check.
"""
import argparse
import sys

SSHD_EXPECTED = {
    "permitrootlogin": "no",
    "passwordauthentication": "no",
    "permitemptypasswords": "no",
    "x11forwarding": "no",
}
SSHD_MAX = {"maxauthtries": 4, "logingracetime": 60}
SYSCTL_EXPECTED = {
    "net.ipv4.ip_forward": "0",
    "net.ipv4.conf.all.accept_redirects": "0",
    "net.ipv4.conf.all.send_redirects": "0",
    "net.ipv4.conf.all.rp_filter": "1",
    "kernel.randomize_va_space": "2",
    "fs.suid_dumpable": "0",
}
FORBIDDEN_SERVICES = {"telnet.socket", "vsftpd.service", "avahi-daemon.service", "cups.service", "rsh.socket"}
REQUIRED_SERVICES = {"auditd.service", "rsyslog.service", "chrony.service"}


def read_kv(path, sep=None):
    values = {}
    with open(path, encoding="utf-8") as fh:
        for line in fh:
            line = line.strip()
            if not line or line.startswith("#"):
                continue
            if sep and sep in line:
                key, val = line.split(sep, 1)
            else:
                parts = line.split(None, 1)
                if len(parts) != 2:
                    continue
                key, val = parts
            values[key.strip().lower()] = val.strip().lower()
    return values


def read_list(path):
    with open(path, encoding="utf-8") as fh:
        return {ln.strip() for ln in fh if ln.strip() and not ln.startswith("#")}


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--sshd", required=True)
    ap.add_argument("--sysctl", required=True)
    ap.add_argument("--services", required=True)
    args = ap.parse_args()

    results = []
    sshd = read_kv(args.sshd)
    for key, want in SSHD_EXPECTED.items():
        got = sshd.get(key, "<unset>")
        results.append((f"sshd {key} = {want}", got == want, got))
    for key, limit in SSHD_MAX.items():
        got = sshd.get(key, "<unset>")
        ok = got.isdigit() and int(got) <= limit
        results.append((f"sshd {key} <= {limit}", ok, got))

    sysctl = read_kv(args.sysctl, sep="=")
    for key, want in SYSCTL_EXPECTED.items():
        got = sysctl.get(key, "<unset>")
        results.append((f"sysctl {key} = {want}", got == want, got))

    running = read_list(args.services)
    for svc in sorted(FORBIDDEN_SERVICES):
        results.append((f"service {svc} not running", svc not in running, "running" if svc in running else "absent"))
    for svc in sorted(REQUIRED_SERVICES):
        results.append((f"service {svc} running", svc in running, "running" if svc in running else "absent"))

    failed = 0
    for name, ok, got in results:
        failed += not ok
        print(f"[{'PASS' if ok else 'FAIL'}] {name:48} (found: {got})")
    score = 100 * (len(results) - failed) // len(results)
    print(f"\n{len(results) - failed}/{len(results)} checks passed — compliance score {score}%")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
