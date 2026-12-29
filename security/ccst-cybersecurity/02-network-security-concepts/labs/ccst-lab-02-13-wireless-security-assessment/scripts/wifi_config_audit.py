#!/usr/bin/env python3
"""Defensive configuration audit of your OWN SoHo Wi-Fi settings (lab 02-13).

    python3 wifi_config_audit.py --hostapd ../configs/hostapd-weak.conf \
        --router ../data/router-export-weak.json --log ../data/ap-log-excerpt.log
    python3 wifi_config_audit.py --hostapd ../configs/hostapd-hardened.conf --router ../data/router-export-hardened.json

Reads files only: it sends nothing, scans nothing and never prints passphrases, PINs or passwords.
Inputs (any combination, at least one):
  --hostapd  hostapd.conf (first block = radio + BSS 1, every "bss=" line starts another BSS)
  --router   settings export in the synthetic "lab-synthetic-soho-v1" JSON format of this lab
  --log      syslog-style excerpt (WPS events, negotiated ciphers, admin logins, UPnP mappings, firmware checks)
Severity: HIGH, MEDIUM, LOW (weak or misleading setting) and INFO (accepted/documented exception, no action).
Exit code: 2 if any HIGH, 1 if any MEDIUM or LOW, 0 if only INFO or nothing. Standard library only.
"""

from __future__ import annotations

import argparse
import ipaddress
import json
import re
import sys
from dataclasses import dataclass
from pathlib import Path

SEV_ORDER = {"HIGH": 0, "MEDIUM": 1, "LOW": 2, "INFO": 3}
DEFAULT_SSID_RE = re.compile(r"^(HOMEROUTER|DEFAULT|WIRELESS|SETUP|ROUTER)[-_ ]?", re.I)
# 2.4 GHz channels permitted for an AP per regulatory domain (small lab table, not a regulatory reference).
CHANNELS_24 = {"US": range(1, 12), "CA": range(1, 12), "DE": range(1, 14), "GB": range(1, 14),
               "FR": range(1, 14), "AE": range(1, 14), "SA": range(1, 14), "EG": range(1, 14), "JP": range(1, 14)}
RISKY_PORTS = {21, 22, 23, 445, 3389, 5900}


@dataclass(frozen=True)
class Finding:
    severity: str
    check: str
    source: str
    obj: str
    message: str


def parse_hostapd(path: Path) -> list[dict[str, str]]:
    """Return one dict per BSS; radio-wide keys of the first block are copied into every BSS."""
    bsses: list[dict[str, str]] = [{}]
    for raw in path.read_text(encoding="utf-8").splitlines():
        line = raw.strip()
        if not line or line.startswith("#") or "=" not in line:
            continue
        key, value = (part.strip() for part in line.split("=", 1))
        if key == "bss":
            bsses.append({"interface": value})
            continue
        bsses[-1][key] = value
    radio_keys = ("country_code", "hw_mode", "channel", "ieee80211d")
    for bss in bsses[1:]:
        for key in radio_keys:
            if key in bsses[0]:
                bss.setdefault(key, bsses[0][key])
    return bsses


def is_guest(name: str, bridge: str) -> bool:
    return "guest" in name.lower() or "guest" in bridge.lower()


def audit_hostapd(path: Path) -> list[Finding]:
    out: list[Finding] = []
    src = f"hostapd:{path.name}"
    bsses = parse_hostapd(path)
    radio = bsses[0]
    cc = radio.get("country_code", "").upper()
    if not cc:
        out.append(Finding("LOW", "NO-COUNTRY", src, "radio",
                           "country_code not set: channels and power follow the world default, not your country"))
    channel = int(radio.get("channel", "0") or 0)
    if cc and radio.get("hw_mode", "g") == "g" and channel and cc in CHANNELS_24 and channel not in CHANNELS_24[cc]:
        out.append(Finding("MEDIUM", "CHANNEL-NOT-ALLOWED", src, "radio",
                           f"2.4 GHz channel {channel} is not allowed for an AP in {cc}; hostapd will refuse to start"))
    staff_bridge = bsses[0].get("bridge", "")
    for bss in bsses:
        ssid = bss.get("ssid", "?")
        bridge = bss.get("bridge", "")
        obj = f"{bss.get('interface', '?')}/{ssid}"
        wpa = int(bss.get("wpa", "0") or 0)
        key_mgmt = set(bss.get("wpa_key_mgmt", "WPA-PSK" if wpa else "").split())
        ciphers = set((bss.get("wpa_pairwise", "") + " " + bss.get("rsn_pairwise", "")).split())
        pmf = int(bss.get("ieee80211w", "0") or 0)
        wep = any(k.startswith("wep_key") for k in bss)
        guest = is_guest(ssid, bridge)

        if wpa == 0 and not wep:
            out.append(Finding("HIGH", "OPEN-NETWORK", src, obj,
                               "no encryption: traffic readable by anyone in range; use WPA3-SAE (or OWE for public guest)"))
        if wep:
            out.append(Finding("HIGH", "WEP", src, obj, "WEP is broken; remove the SSID or move the device to WPA2/WPA3"))
        if wpa in (1, 3):
            out.append(Finding("HIGH", "WPA1-ENABLED", src, obj, f"wpa={wpa} still offers WPA (version 1); use wpa=2"))
        if "TKIP" in ciphers:
            out.append(Finding("HIGH", "TKIP", src, obj, "TKIP cipher offered; allow CCMP only"))
        if int(bss.get("auth_algs", "1") or 1) & 2:
            out.append(Finding("LOW", "SHARED-KEY-AUTH", src, obj, "auth_algs includes WEP shared-key authentication; use 1"))
        psk = bool(key_mgmt & {"WPA-PSK", "WPA-PSK-SHA256"})
        sae = bool(key_mgmt & {"SAE", "SAE-EXT-KEY"})
        if wpa and psk and not sae:
            if pmf == 0:
                out.append(Finding("MEDIUM", "PMF-OFF", src, obj,
                                   "WPA2-Personal without 802.11w: management frames unprotected; set ieee80211w=1 or 2"))
            elif pmf == 1:
                out.append(Finding("INFO", "WPA2-PMF-OPTIONAL", src, obj,
                                   "WPA2-Personal with optional PMF: acceptable only as a documented legacy exception"))
        if sae and pmf != 2 and not psk:
            out.append(Finding("MEDIUM", "SAE-PMF-NOT-REQUIRED", src, obj, "SAE-only BSS must use ieee80211w=2"))
        if sae and psk:
            out.append(Finding("LOW", "WPA3-TRANSITION", src, obj,
                               "WPA2/WPA3 transition mode: remove WPA-PSK once every client supports SAE, "
                               "or move legacy clients to their own SSID"))
        wps = int(bss.get("wps_state", "0") or 0)
        if wps:
            out.append(Finding("HIGH", "WPS-ENABLED", src, obj, f"wps_state={wps}: disable WPS (wps_state=0)"))
        if bss.get("ap_pin"):
            out.append(Finding("HIGH", "WPS-STATIC-PIN", src, obj, "a static WPS AP PIN is configured (value not shown)"))
        if bss.get("ignore_broadcast_ssid", "0") != "0":
            out.append(Finding("LOW", "HIDDEN-SSID-AS-CONTROL", src, obj,
                               "hidden SSID is not a security control: clients reveal it in probe requests"))
        if bss.get("macaddr_acl", "0") in ("1", "2"):
            out.append(Finding("LOW", "MAC-FILTER-AS-CONTROL", src, obj,
                               "MAC filtering is inventory, not authentication: MAC addresses are visible and changeable"))
        if DEFAULT_SSID_RE.match(ssid):
            out.append(Finding("LOW", "DEFAULT-SSID", src, obj, "SSID looks like a factory default and reveals the model"))
        if guest:
            if bss.get("ap_isolate", "0") != "1":
                out.append(Finding("MEDIUM", "GUEST-NO-ISOLATION", src, obj, "guest BSS without ap_isolate=1"))
            if bss is not bsses[0] and bridge and bridge == staff_bridge:
                out.append(Finding("HIGH", "GUEST-ON-STAFF-LAN", src, obj,
                                   f"guest BSS bridged into the staff bridge {bridge}; use its own bridge/VLAN"))
    return out


def audit_router(path: Path) -> list[Finding]:
    out: list[Finding] = []
    src = f"router:{path.name}"
    data = json.loads(path.read_text(encoding="utf-8"))
    dev, admin, svc = data.get("device", {}), data.get("admin", {}), data.get("services", {})
    if admin.get("password_is_factory_default"):
        out.append(Finding("HIGH", "DEFAULT-ADMIN-PASSWORD", src, "admin", "factory-default admin password in use"))
    if admin.get("username", "").lower() in {"admin", "root", "user"}:
        out.append(Finding("LOW", "DEFAULT-ADMIN-USER", src, "admin", "default admin user name; rename if the router allows it"))
    remote = admin.get("remote_management", {})
    if remote.get("enabled"):
        srcs = remote.get("allowed_sources", [])
        sev = "HIGH" if (not srcs or "any" in srcs) else "MEDIUM"
        out.append(Finding(sev, "REMOTE-ADMIN-WAN", src, "admin",
                           f"management reachable from the WAN on {remote.get('protocol')}/{remote.get('port')} "
                           f"from {srcs or 'any'}; disable it (use a VPN to reach the LAN instead)"))
    if "http" in admin.get("local_protocols", []):
        out.append(Finding("LOW", "ADMIN-HTTP", src, "admin", "local web UI also offered over unencrypted HTTP"))
    installed, latest = dev.get("firmware_installed", ""), dev.get("firmware_latest", "")
    if installed and latest and installed != latest:
        out.append(Finding("MEDIUM", "FIRMWARE-OUTDATED", src, "device", f"firmware {installed} installed, {latest} available"))
    if not dev.get("firmware_auto_update"):
        out.append(Finding("LOW", "FIRMWARE-NO-AUTO", src, "device", "automatic firmware updates disabled"))
    if not dev.get("country_code"):
        out.append(Finding("LOW", "NO-COUNTRY", src, "device", "country / regulatory domain not set"))
    if not dev.get("ntp_enabled"):
        out.append(Finding("LOW", "NO-NTP", src, "device", "no time sync: log timestamps cannot be trusted"))
    if svc.get("upnp"):
        out.append(Finding("MEDIUM", "UPNP-ON", src, "services", "UPnP lets any LAN device open inbound ports"))
    wps = svc.get("wps", {})
    if wps.get("enabled"):
        extra = " including PIN method" if wps.get("pin_enabled") else ""
        out.append(Finding("HIGH", "WPS-ENABLED", src, "services", f"WPS enabled{extra}; disable it"))
    if svc.get("dmz_host"):
        out.append(Finding("HIGH", "DMZ-HOST", src, "services",
                           f"'DMZ host' {svc['dmz_host']} receives every unsolicited inbound connection"))
    if svc.get("wan_ping_response"):
        out.append(Finding("INFO", "WAN-PING", src, "services", "router answers ping on the WAN (low risk, optional)"))
    if not svc.get("syslog_server"):
        out.append(Finding("LOW", "NO-REMOTE-LOG", src, "services", "no remote syslog: logs are lost at reboot"))

    vlans = {}
    for net in data.get("wireless", []):
        obj = f"{net.get('name', '?')}/{net.get('ssid', '?')}"
        sec, cipher, pmf = net.get("security", ""), net.get("cipher", ""), net.get("pmf", "disabled")
        vlans.setdefault(net.get("vlan"), []).append(net)
        if sec == "open":
            out.append(Finding("HIGH", "OPEN-NETWORK", src, obj, "no encryption on this SSID"))
        if sec == "wep":
            out.append(Finding("HIGH", "WEP", src, obj, "WEP is broken; replace the device or move it to WPA2-AES"))
        if sec.startswith("wpa-") or sec == "wpa":
            out.append(Finding("HIGH", "WPA1-ENABLED", src, obj, f"security '{sec}' still offers WPA version 1"))
        if "tkip" in cipher:
            out.append(Finding("HIGH", "TKIP", src, obj, "TKIP cipher offered; use AES-CCMP only"))
        if sec.startswith("wpa2") and "wpa3" not in sec:
            if pmf == "disabled":
                out.append(Finding("MEDIUM", "PMF-OFF", src, obj, "WPA2 without PMF (802.11w)"))
            elif pmf == "optional":
                out.append(Finding("INFO", "WPA2-PMF-OPTIONAL", src, obj, "WPA2 with optional PMF: documented legacy exception?"))
        if sec == "wpa3-sae" and pmf != "required":
            out.append(Finding("MEDIUM", "SAE-PMF-NOT-REQUIRED", src, obj, "WPA3-SAE must use PMF required"))
        if "wpa2-wpa3" in sec or "transition" in sec:
            out.append(Finding("LOW", "WPA3-TRANSITION", src, obj, "transition mode left on; needed only for WPA2-only clients"))
        if net.get("hidden"):
            out.append(Finding("LOW", "HIDDEN-SSID-AS-CONTROL", src, obj, "hidden SSID is not a security control"))
        if net.get("mac_filter", {}).get("enabled"):
            out.append(Finding("LOW", "MAC-FILTER-AS-CONTROL", src, obj, "MAC filtering is not authentication"))
        if DEFAULT_SSID_RE.match(net.get("ssid", "")) or net.get("ssid", "").upper().startswith(dev.get("model", "~").upper()):
            out.append(Finding("LOW", "DEFAULT-SSID", src, obj, "SSID reveals the router model / factory default"))
        if net.get("guest"):
            if not net.get("client_isolation"):
                out.append(Finding("MEDIUM", "GUEST-NO-ISOLATION", src, obj, "guest clients can reach each other"))
            if net.get("lan_access"):
                out.append(Finding("HIGH", "GUEST-LAN-ACCESS", src, obj, "guest network may reach the main LAN"))
    for vlan, nets in vlans.items():
        kinds = {bool(n.get("guest")) for n in nets}
        if len(kinds) > 1:
            names = ", ".join(n.get("ssid", "?") for n in nets)
            out.append(Finding("HIGH", "GUEST-ON-STAFF-LAN", src, f"vlan {vlan}", f"guest and staff SSIDs share VLAN {vlan}: {names}"))
    return out


LOG_PATTERNS = [
    (re.compile(r"(WPS-(?:PBC|PIN)-ACTIVE|WPS-REG-SUCCESS|WPS-REG-FAILURE)"), "WPS-ACTIVITY", "MEDIUM"),
    (re.compile(r"pairwise=TKIP|group=TKIP"), "TKIP-IN-USE", "HIGH"),
]
ADMIN_RE = re.compile(r"admin login (success|failed) user=(\S+) src=(\S+) iface=(\S+)")
UPNP_RE = re.compile(r"add port mapping \S+:(\d+) -> (\S+):\d+ protocol (\w+)")
FW_RE = re.compile(r"installed=(\S+) latest=(\S+)")
DHCP_BRIDGE_RE = re.compile(r"DHCPACK\((\S+)\) (\S+) \S+ (\S+)")


def audit_log(path: Path) -> list[Finding]:
    out: list[Finding] = []
    src = f"log:{path.name}"
    counts: dict[tuple[str, str, str], int] = {}
    failed: dict[str, int] = {}
    for n, line in enumerate(path.read_text(encoding="utf-8").splitlines(), start=1):
        if line.startswith("#"):
            continue
        for pattern, check, sev in LOG_PATTERNS:
            m = pattern.search(line)
            if m:
                key = (sev, check, m.group(0))
                counts[key] = counts.get(key, 0) + 1
        m = ADMIN_RE.search(line)
        if m:
            result, user, addr, iface = m.groups()
            public = not ipaddress.ip_address(addr).is_private if _is_ip(addr) else True
            if result == "failed":
                failed[addr] = failed.get(addr, 0) + 1
            if result == "success" and (iface == "wan" or public):
                out.append(Finding("HIGH", "WAN-ADMIN-LOGIN", src, f"line {n}",
                                   f"successful admin login as '{user}' from {addr} on {iface} "
                                   f"after {failed.get(addr, 0)} failures - treat as a possible compromise"))
        m = UPNP_RE.search(line)
        if m:
            port, inside, proto = int(m.group(1)), m.group(2), m.group(3)
            sev = "HIGH" if port in RISKY_PORTS else "MEDIUM"
            out.append(Finding(sev, "UPNP-MAPPING", src, f"line {n}", f"UPnP opened {proto}/{port} to {inside}"))
        m = FW_RE.search(line)
        if m and m.group(1) != m.group(2):
            out.append(Finding("MEDIUM", "FIRMWARE-OUTDATED", src, f"line {n}", f"installed {m.group(1)}, latest {m.group(2)}"))
        m = DHCP_BRIDGE_RE.search(line)
        if m and "guest" in m.group(3).lower() and "guest" not in m.group(1).lower():
            out.append(Finding("HIGH", "GUEST-ON-STAFF-LAN", src, f"line {n}",
                               f"guest device '{m.group(3)}' got {m.group(2)} on {m.group(1)}"))
    for (sev, check, text), count in sorted(counts.items()):
        out.append(Finding(sev, check, src, text, f"{count} event(s)"))
    return out


def _is_ip(value: str) -> bool:
    try:
        ipaddress.ip_address(value)
    except ValueError:
        return False
    return True


def main(argv: list[str] | None = None) -> int:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--hostapd", type=Path)
    ap.add_argument("--router", type=Path)
    ap.add_argument("--log", type=Path)
    args = ap.parse_args(argv)
    if not (args.hostapd or args.router or args.log):
        ap.error("give at least one of --hostapd, --router, --log")
    findings: list[Finding] = []
    if args.hostapd:
        findings += audit_hostapd(args.hostapd)
    if args.router:
        findings += audit_router(args.router)
    if args.log:
        findings += audit_log(args.log)
    findings.sort(key=lambda f: (SEV_ORDER[f.severity], f.source, f.check, f.obj))
    for f in findings:
        print(f"{f.severity:<6} {f.check:<24} {f.source:<34} {f.obj:<28} {f.message}")
    totals = {s: sum(1 for f in findings if f.severity == s) for s in SEV_ORDER}
    print("-" * 40)
    print("Summary: " + "  ".join(f"{s}={n}" for s, n in totals.items()))
    if totals["HIGH"]:
        return 2
    return 1 if totals["MEDIUM"] or totals["LOW"] else 0


if __name__ == "__main__":
    sys.exit(main())
