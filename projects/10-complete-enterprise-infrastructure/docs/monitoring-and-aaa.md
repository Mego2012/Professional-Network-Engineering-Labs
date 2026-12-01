# Monitoring, AAA and Configuration Backup Servers (Project 10)

Configuration notes for the two Linux servers in VLAN 110 (MGMT-TOOLS) of
[project 10](../README.md). Both run Ubuntu Server 24.04 LTS. Static review only —
package names and paths are those documented by the respective projects; check the
current upstream documentation before installing.

| Server | Address | Services | Inbound ports |
|---|---|---|---|
| MON01 | 10.0.110.10/24, gw 10.0.110.1 | LibreNMS (SNMPv3 polling, traps), rsyslog, NetFlow collector (nfcapd) | UDP 161/162, UDP 514, UDP 2055, TCP 443 |
| SRV-AAA01 | 10.0.110.11/24, gw 10.0.110.1 | TACACS+ (tac_plus), config backup automation | TCP 49 (from 10.0.0.0/8), SSH from 10.0.99.0/24 |

## 1. MON01 — LibreNMS

1. Install LibreNMS following the official guide (Ubuntu 24.04, Nginx, PHP-FPM, MariaDB):
   <https://docs.librenms.org/Installation/Install-LibreNMS/>.
2. Add devices with SNMPv3 authPriv to match the Cisco configuration
   (`snmp-server user librenms NMS-RO v3 auth sha ... priv aes 128 ...`):

   ```bash
   sudo -u librenms lnms device:add --v3 --seclevel authPriv \
       --authalgo SHA --authname librenms --authpass "$SNMP_AUTH" \
       --cryptoalgo AES --cryptopass "$SNMP_PRIV" 10.0.0.1
   ```

   Read `SNMP_AUTH`/`SNMP_PRIV` from a protected environment file; never put them
   in shell history. Repeat for every loopback/management address in the
   addressing plan, or enable auto-discovery for `10.0.0.0/16`, `10.1.0.0/16`,
   `10.2.0.0/16` with the same v3 credentials.
3. Alert rules to create (Alerts → Alert Rules → "Create rule from collection"):
   *Device Down (ICMP)*, *Port status up/down* on uplinks and tunnels,
   *BGP session down*, *OSPF neighbour down*, *Sensor over limit* (CPU > 80 % for 10 min),
   and an *IP SLA* rule on `rtt_sla` jitter > 30 ms for the branch probes (`ip sla 101/102`).
4. Syslog integration: enable `$config['enable_syslog'] = 1;` and point rsyslog
   at LibreNMS as described in <https://docs.librenms.org/Extensions/Syslog/>.

### Zabbix alternative

Zabbix 7.0 LTS covers the same scope with the *Cisco IOS by SNMP* template:
create a host per device, SNMPv3 interface with security name `librenms`,
authPriv, SHA/AES, then link the template. Zabbix also accepts traps through
`snmptrapd` + `zabbix_trap_receiver.pl`.

## 2. MON01 — syslog and NetFlow

`/etc/rsyslog.d/20-network.conf`:

```text
module(load="imudp")
template(name="NetDevice" type="string"
         string="/var/log/network/%FROMHOST-IP%/%$YEAR%%$MONTH%%$DAY%.log")
ruleset(name="net") {
    action(type="omfile" dynaFile="NetDevice" createDirs="on")
}
input(type="imudp" port="514" ruleset="net")
```

NetFlow v9 from HQ-R1, BR1-R1, BR2-R1 (`flow exporter FE-MON01`, UDP 2055) is
collected with nfdump:

```bash
sudo apt install nfdump
sudo mkdir -p /var/cache/nfdump
sudo nfcapd -D -w /var/cache/nfdump -S 1 -p 2055 -t 300
# Top talkers in the last hour through the edge:
nfdump -R /var/cache/nfdump -t -3600 -s srcip/bytes -n 10
```

LibreNMS does not analyse flows itself; use nfdump/NfSen, ElastiFlow or the
Zabbix NetFlow add-ons for dashboards. Retention: 90 days logs, 30 days flows.

Firewall on MON01:

```bash
sudo ufw allow from 10.0.0.0/8 to any port 514,2055,161,162 proto udp
sudo ufw allow from 10.0.99.0/24 to any port 443 proto tcp
```

## 3. SRV-AAA01 — TACACS+

Ubuntu provides the classic Shrubbery-based daemon as package `tacacs+`
(binary `tac_plus`); the actively maintained alternative is `tac_plus-ng` from
the event-driven-servers project (built from source). Example for `tac_plus`
(`/etc/tacacs+/tac_plus.conf`); the key must equal the `tacacs server AAA01` key on
every device and is shown here only as the repository placeholder:

```text
key = CHANGE_ME_LAB_ONLY
accounting file = /var/log/tac_plus.acct

group = netadmins {
    default service = permit
    service = exec { priv-lvl = 15 }
}
group = netops {
    service = exec { priv-lvl = 15 }
    cmd = show      { permit .* }
    cmd = ping      { permit .* }
    cmd = traceroute { permit .* }
    cmd = clear     { permit "ip bgp .* soft" deny .* }
    cmd = exit      { permit .* }
}
group = backup {
    service = exec { priv-lvl = 15 }
    cmd = show { permit "running-config" }
    cmd = terminal { permit "length 0" permit "width 511" }
}
user = DEFAULT { login = PAM }
user = alice     { member = netadmins login = PAM }
user = bob       { member = netops    login = PAM }
user = svc-backup { member = backup   login = PAM }
```

`login = PAM` lets the daemon authenticate against the host's PAM stack — join
SRV-AAA01 to `corp.example.com` with `realm join` (SSSD) so administrators use
their AD accounts while authorisation stays in this file. Because the devices
use `aaa authorization commands 15 ... if-authenticated`, the `netops` group
can only run the listed commands even at privilege 15, and every command is
accounted (`aaa accounting commands 15`).

Verify from a device: `test aaa group TACACS-GRP alice <password> new-code`,
then `show tacacs`.

## 4. SRV-AAA01 — configuration backups

[`automation/backup_configs.py`](../automation/backup_configs.py) pulls the
running configuration of every device over SSH with the `svc-backup` account and
commits changes to a local Git repository:

```bash
python3 -m venv /opt/netbackup && /opt/netbackup/bin/pip install netmiko
git init /srv/netbackup
# /etc/cron.d/netbackup  (credentials from a root-only environment file)
15 2 * * * netbackup . /etc/netbackup.env && /opt/netbackup/bin/python /opt/netbackup/backup_configs.py --backup-dir /srv/netbackup
```

The devices also keep 14 local archive versions (`archive path flash:$h-cfg`,
`write-memory`) so `configure replace flash:<host>-cfg-<n> list` can roll back a
bad change without the server. Copy `/srv/netbackup` off-site nightly as part
of the backup/DR plan in the project README.
