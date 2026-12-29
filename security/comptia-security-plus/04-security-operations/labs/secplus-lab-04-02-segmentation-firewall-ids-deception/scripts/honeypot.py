#!/usr/bin/env python3
"""Lab 04-02: minimal low-interaction honeypot for HONEY01.

Listens on fake service ports, sends a believable banner, records every connection as one JSON line
(local file + syslog to the SIEM) and never executes anything it receives. Run as an unprivileged user;
ports < 1024 need `sudo setcap cap_net_bind_service=+ep $(readlink -f $(which python3))` or a redirect rule.

  python3 honeypot.py --bind 10.0.110.66 --ports 2222:ssh,4450:smb --log honeypot.jsonl [--syslog 10.0.160.10]
"""
import argparse
import asyncio
import json
import logging
import logging.handlers
from datetime import datetime, timezone

BANNERS = {
    "ssh": b"SSH-2.0-OpenSSH_8.9p1 Ubuntu-3ubuntu0.10\r\n",
    "smb": b"",
    "rdp": b"",
    "http": b"HTTP/1.1 401 Unauthorized\r\nServer: Microsoft-IIS/10.0\r\nContent-Length: 0\r\n\r\n",
}
MAX_CAPTURE = 512  # bytes of attacker input kept for evidence


def make_logger(path, syslog_host):
    log = logging.getLogger("honeypot")
    log.setLevel(logging.INFO)
    log.addHandler(logging.FileHandler(path))
    if syslog_host:
        h = logging.handlers.SysLogHandler(address=(syslog_host, 514))
        h.setFormatter(logging.Formatter("honeypot: %(message)s"))
        log.addHandler(h)
    return log


def handler_factory(service, port, log):
    async def handle(reader, writer):
        peer = writer.get_extra_info("peername")
        if BANNERS.get(service):
            writer.write(BANNERS[service])
            await writer.drain()
        try:
            data = await asyncio.wait_for(reader.read(MAX_CAPTURE), timeout=10)
        except asyncio.TimeoutError:
            data = b""
        event = {
            "ts": datetime.now(timezone.utc).isoformat(timespec="seconds"),
            "event": "honeypot_connection",
            "service": service,
            "src_ip": peer[0],
            "src_port": peer[1],
            "dst_port": port,
            "bytes": len(data),
            "first_bytes": data[:64].decode("ascii", "backslashreplace"),
            "severity": "high",
        }
        log.info(json.dumps(event))
        writer.close()
    return handle


async def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--bind", default="127.0.0.1")
    ap.add_argument("--ports", default="2222:ssh")
    ap.add_argument("--log", default="honeypot.jsonl")
    ap.add_argument("--syslog", default=None)
    args = ap.parse_args()
    log = make_logger(args.log, args.syslog)
    servers = []
    for spec in args.ports.split(","):
        port, service = spec.split(":")
        servers.append(await asyncio.start_server(handler_factory(service, int(port), log), args.bind, int(port)))
        print(f"listening {args.bind}:{port} as {service}")
    await asyncio.gather(*(s.serve_forever() for s in servers))


if __name__ == "__main__":
    asyncio.run(main())
