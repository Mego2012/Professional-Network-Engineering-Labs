# Threat simulation drill — kill-chain report (template)

| Field | Value |
|---|---|
| Drill date / time zone | YYYY-MM-DD, UTC |
| Analyst | |
| Systems | FS1, IOT1, FW1, C2SIM |

## 1. Timeline (UTC)

| Time | Source of evidence | Event | Threat (1.2 term) | Kill-chain phase |
|---|---|---|---|---|
| | auditd `share_write` | | ransomware | Actions on objectives |
| | tshark / beacon_detect.py | | botnet / C2 | Command and control |
| | mosquitto_sub / tshark | | IoT vulnerability | Reconnaissance |
| | auditd `hr_read`, `net_tool` | | insider threat | Actions on objectives (exfiltration) |

## 2. Attacker profile (1.1)

| Question | Answer and evidence |
|---|---|
| Type of attacker (script kiddie, hacktivist, organised crime, nation-state/APT, insider) | |
| Probable reason (money, ideology, espionage, revenge, curiosity) | |
| Attack vector used | |
| Vulnerability exploited and threat realised | |

## 3. Impact on CIA

| Asset | Confidentiality | Integrity | Availability |
|---|---|---|---|

## 4. Would this be an APT? (1.2)

Explain persistence, stealth, objective and resources; list what you would expect to see over weeks instead of minutes.

## 5. Recommendations (defense-in-depth)

| Layer | Control | Owner | Due |
|---|---|---|---|
