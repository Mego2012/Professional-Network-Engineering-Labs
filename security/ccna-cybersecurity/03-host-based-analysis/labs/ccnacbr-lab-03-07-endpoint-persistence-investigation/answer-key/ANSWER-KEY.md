# Answer Key — Lab 03-07

## Planted hunt-configuration faults

| # | Fault in `configs/initial/hunt-config.json` | Missed persistence |
|---|---|---|
| F1 | No `systemd_user` | `~ops/.config/systemd/user/tracker-sync.service` (curl \| sh) |
| F2 | `crontab` only — no `cron_d`, no `user_crontabs` | `/etc/cron.d/apt-compat-check`, `www-data` @reboot web-shell launcher |
| F3 | No `shell_profiles` | `PROMPT_COMMAND` beacon in `~ops/.bashrc` |
| F4 | No `ld_preload`, `rc_local`, `suid` | `/etc/ld.so.preload` process hider, `rc.local` launcher, SUID `ntpdate-helper` |
| F5 | Windows event IDs limited to 1 and 13 | 4698 task, 11 Startup-folder LNK, 7045 service, 19/20/21 WMI subscription |

Initial run: 5 findings. Corrected run: 18 findings (10 Linux, 8 Windows) — the `.bashrc` comment line is skipped by design.

## Linux APP03 timeline (mtime, UTC 2026-12-02)

03:10 systemd unit → 03:11 user unit → 03:12 cron.d → 03:13 www-data crontab → 03:14 .bashrc → 03:15 authorized_keys →
03:16 ld.so.preload → 03:17 passwd (UID 0) → 03:18 rc.local → 03:19 SUID file. Ten mechanisms in ten minutes: scripted.
mtimes can be forged (timestomping) — corroborate with auth/journal logs or filesystem change times (ctime) on the real host.

## Windows WS12

schtasks → task `\Microsoft\Windows\UpdateOrchestrator\Refresh` (masquerades in a Microsoft folder) running `igfxupd.exe` at logon as SYSTEM,
HKU Run `IntelGfx`, Startup-folder LNK, service `IntelGfxSvc`, WMI filter/consumer/binding — five mechanisms for one binary in
`C:\ProgramData\Intel\`. The `SecurityHealth` Run value set by msiexec is known-good.

## IOC vs IOA, evidence types

- IOC: `/var/lib/.cache/dbh`, 203.0.113.61, attacker key comment `root@kali`, `igfxupd.exe` path, task name, service name, WMI names.
- IOA: creating UID 0 accounts, writing ld.so.preload, multiple persistence mechanisms in minutes, WMI permanent subscriptions.
- Best evidence: the original files and event records (hashed). Corroborative: the same binary path appearing in task, service, Run key and WMI.
  Indirect: mtimes clustering at 03:10–03:19 (needs inference, can be forged).

## Success criteria

All 18 findings explained with OS component and technique; F1–F5 fixed; timeline and IOC/IOA table produced.
