# Sample Output (representative)

The files in this folder are **representative examples** written by hand to show the shape of
each script's output. They were **not** produced by running the scripts against a live lab; names,
numbers and timestamps are fictitious (`corp.example.com`).

| File | Produced by |
|---|---|
| [Import-AcademyADUsers-sample.csv](Import-AcademyADUsers-sample.csv) | `Import-AcademyADUsersFromCsv.ps1 -CsvPath ..\sample-data\users.csv` (second run shows idempotency: rows become `NoChange`) |
| [ServerHealth-sample-summary.csv](ServerHealth-sample-summary.csv) | `Get-AcademyServerHealth.ps1 -ComputerName (Get-Content ..\sample-data\servers.txt)` |
| [ServerHealth-sample.html](ServerHealth-sample.html) | Same run, HTML report (abridged) |
| [BackupStatus-sample.csv](BackupStatus-sample.csv) | `Test-AcademyBackupStatus.ps1 -ComputerName DC01, DC02, SRV01` |
| [EventSummary-sample-security.csv](EventSummary-sample-security.csv) | `Get-AcademyEventLogSummary.ps1 -ComputerName DC01 -Hours 24` |
| [Set-AcademyDnsConfiguration-sample.txt](Set-AcademyDnsConfiguration-sample.txt) | `Set-AcademyDnsConfiguration.ps1 -ConfigPath ..\config\dns-config.psd1 -WhatIf` |
