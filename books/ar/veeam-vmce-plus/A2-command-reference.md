## الملحق A2 — مرجع الأوامر (Command reference)

يجمع هذا الملحق الأوامر التي استُخدمت في أقسام الكتاب في مكان واحد، مرتبة حسب المهمة لا حسب الحرف، لأنك في العمل اليومي تبحث عن «كيف أتحقق من آخر Session؟» لا عن اسم Cmdlet. الأوامر نوعان: **Veeam PowerShell** (وحدة `Veeam.Backup.PowerShell` التي تُثبت مع الـ Console) وأوامر **Linux** للتحقق من الـ Hardened repository والجهاز البرمجي. وأضفنا في النهاية نمط استدعاء **REST API** للأتمتة.

**قواعد عامة قبل الاستخدام:**

- كل الأمثلة **تمثيلية** وكُتبت بالمراجعة الساكنة؛ أسماء الـ Jobs والـ Servers من بيئة الكتاب (`BJ-HV-DAILY`، `HARD-REPO-01`، `vbr01.corp.example.com`). جربها في Lab قبل الإنتاج.
- أسماء الـ Cmdlets تحققنا من وجودها في مرجع PowerShell لـ v13 على Help Center، لكن **أسماء الخصائص** في مخرجات `Select-Object` قد تختلف بين الإصدارات؛ استخدم `Get-Member` للتأكد.
- **لا تكتب كلمة مرور في Script أبداً.** استخدم `Get-Credential` أو `Read-Host -AsSecureString`، أو اعتماداً محفوظاً في Credentials Manager.
- في بيئة فيها **Four-eyes authorization** ستُعلق بعض العمليات الحساسة حتى يوافق مسؤول ثانٍ، ولو نُفذت من PowerShell.
- شغّل الـ Scripts بحساب له الدور الأدنى اللازم: **Backup Viewer** للتقارير، و**Backup Operator** لتشغيل الـ Jobs.

### 1) الاتصال والجلسة

| المهمة | الأمر |
|---|---|
| الاتصال بالـ Backup Server | `Connect-VBRServer -Server vbr01.corp.example.com -Credential (Get-Credential)` |
| معرفة الـ Server المتصل به | `Get-VBRServerSession` |
| قطع الاتصال | `Disconnect-VBRServer` |
| معلومات الـ Host المحلي | `Get-VBRLocalhost` |

```powershell
Import-Module Veeam.Backup.PowerShell
$cred = Get-Credential -Message 'VBR operator account'
Connect-VBRServer -Server 'vbr01.corp.example.com' -Credential $cred
```

### 2) البنية: Servers والـ Proxies والمخازن

| المهمة | الأمر | القسم |
|---|---|---|
| قائمة الـ Managed servers | `Get-VBRServer \| Select-Object Name, Type` | 1.2 |
| Proxies لـ Hyper-V / vSphere | `Get-VBRHvProxy` / `Get-VBRViProxy` | 1.2 |
| المخازن | `Get-VBRBackupRepository` | 1.2 |
| الـ SOBR فقط | `Get-VBRBackupRepository -ScaleOut` | 1.2 |
| مخازن الكائنات | `Get-VBRObjectStorageRepository` | 1.9 |
| الاعتماد المحفوظ | `Get-VBRCredentials \| Select-Object Name, Description` | 1.10 |
| إضافة اعتماد | `Add-VBRCredentials -Credential (Get-Credential) -Description 'HV hosts'` | 1.10 |
| الـ License | `Get-VBRInstalledLicense` | 1.5 |

```powershell
# تقرير سريع بالمخازن
# قائمة المخازن ونوعها؛ افحص الخصائص المتاحة في بنائك أولاً:
# Get-VBRBackupRepository | Select-Object -First 1 | Get-Member -MemberType Property
Get-VBRBackupRepository | Select-Object Name, Type
Get-VBRBackupRepository -ScaleOut | Select-Object Name
```

### 3) الـ Jobs والجلسات

| المهمة | الأمر | القسم |
|---|---|---|
| كل الـ Jobs | `Get-VBRJob \| Select-Object Name, JobType` | 1.4 |
| Backup Copy Jobs | `Get-VBRBackupCopyJob` | 1.4 |
| Jobs الـ Agents وسياساتها | `Get-VBRComputerBackupJob` | 1.5 |
| Protection groups | `Get-VBRProtectionGroup` | 1.5 |
| إعادة اكتشاف Protection group | `Rescan-VBREntity -Entity $pg -Wait` | 1.5 |
| Jobs البيانات غير المهيكلة | `Get-VBRUnstructuredBackupJob` | 1.6 |
| تشغيل / إيقاف Job | `Start-VBRJob -Job $job` / `Stop-VBRJob -Job $job` | 1.14 |
| الـ Sessions | `Get-VBRBackupSession` | 1.14 |
| مهام Session (لكل VM) | `Get-VBRTaskSession -Session $s` | 1.14 |

```powershell
# الجلسات الفاشلة أو التحذيرية في آخر 24 ساعة
Get-VBRBackupSession |
  Where-Object { $_.CreationTime -gt (Get-Date).AddDays(-1) -and $_.Result -ne 'Success' } |
  Select-Object JobName, Result, CreationTime, EndTime | Sort-Object CreationTime
```

```text
JobName        Result   CreationTime          EndTime              (representative)
-------        ------   ------------          -------
BJ-AGENTS-WIN  Warning  2026-12-29 22:00:05   2026-12-29 22:41:17
```

### 4) نقاط الاستعادة والاستعادة

| المهمة | الأمر | القسم |
|---|---|---|
| ملفات الـ Backup | `Get-VBRBackup -Name 'BJ-HV-DAILY'` | 1.12 |
| نقاط VM معينة | `Get-VBRRestorePoint -Backup $b -Name 'SQL01'` | 1.12 |
| استعادة VM كاملة | `Start-VBRHvRestoreVM` لـ Hyper-V / `Start-VBRRestoreVM` لـ VMware (`-RestorePoint $rp -Reason 'Ticket 1234'`) | 1.12 |
| Instant Recovery على Hyper-V | `Start-VBRHvInstantRecovery -RestorePoint $rp -Server $hvHost -Path 'D:\IR' -PowerUp $true -NICsEnabled $true -Reason '...'` | 1.12 |
| Sessions Instant Recovery القائمة | `Get-VBRInstantRecovery` | 1.12 |
| VeeamZIP | `Start-VBRZip -Entity $vm -BackupRepository $repo -EncryptionKey $key` | L1.5 |

```powershell
$b  = Get-VBRBackup -Name 'BJ-HV-DAILY'
$rp = Get-VBRRestorePoint -Backup $b -Name 'APP01' | Sort-Object CreationTime | Select-Object -Last 1
$rp | Select-Object Name, CreationTime, Type
```

### 5) الـ Replication والـ CDP

| المهمة | الأمر | القسم |
|---|---|---|
| الـ Replicas | `Get-VBRReplica` | 1.7 |
| إنشاء Replication Job لـ Hyper-V | `Add-VBRHvReplicaJob` | 1.7 |
| Failover لـ Replica | `Start-VBRHvReplicaFailover -RestorePoint $rp -Reason '...'` | 1.7 |
| Failover plans | `Get-VBRFailoverPlan` ثم `Start-VBRFailoverPlan -FailoverPlan $fp -Wait` | 1.7 |
| CDP Policies | `Get-VBRCDPPolicy` | 1.7 |

### 6) الحماية والأمان

| المهمة | الأمر | القسم |
|---|---|---|
| SureBackup Jobs | `Get-VBRSureBackupJob` / `Start-VBRSureBackupJob -Job $sb` | 1.9 |
| مفاتيح التشفير | `Get-VBREncryptionKey` | 1.10 |
| إنشاء مفتاح بكلمة مرور آمنة | `Add-VBREncryptionKey -Password (Read-Host -AsSecureString) -Description '...'` | 1.10 |
| Configuration backup | `Get-VBRConfigurationBackupJob` / `Start-VBRConfigurationBackupJob` | 1.10 |
| ضبط تشفير الـ Configuration backup | `Set-VBRConfigurationBackupJob -Repository $repo -EnableEncryption -EncryptionKey $key` | 1.10 |
| تعيينات الأدوار | `Get-VBRUserRoleAssignment` | 1.10 |
| أحداث الـ Malware | `Get-VBRMalwareDetectionEvent` | 1.11 |

```powershell
# هل الـ Configuration backup مشفر ويعمل؟
Get-VBRConfigurationBackupJob | Select-Object Enabled, Repository, EncryptionOptions
# آخر نتيجة تُقرأ من Home → Last 24 hours أو من سجل الـ Configuration backup في الـ Console
```

### 7) أوامر Linux للـ Hardened repository والأجهزة

تُنفذ هذه الأوامر للقراءة والتحقق فقط؛ لا تزل علامة Immutable يدوياً ولا تعدل ملفات الـ Backup.

| المهمة | الأمر | ما تتوقعه |
|---|---|---|
| حالة خدمة النقل | `systemctl status veeamtransport` | تعمل بحساب غير Root |
| حالة خدمة الـ Immutability | `systemctl status veeamimmureposvc` | تعمل بصلاحية Root |
| علامة Immutable على الملفات | `lsattr /backups/BJ-HV-DAILY/*.vbk` | الحرف `i` ظاهر |
| دعم Fast Clone (XFS reflink) | `xfs_info /backups \| grep reflink` | `reflink=1` |
| المساحة | `df -h /backups` | سعة كافية للـ Retention |
| مزامنة الوقت | `timedatectl` / `chronyc tracking` | الساعة متزامنة (مهم للـ Immutability) |
| الـ Port المستمع | `ss -ltnp \| grep 6162` | Data Mover يستمع |
| السجلات | `journalctl -u veeamtransport --since today` | بلا أخطاء اتصال |

```text
$ lsattr /backups/BJ-HV-DAILY/APP01D2026-12-29T220012.vbk     (representative)
----i---------e------- /backups/BJ-HV-DAILY/APP01D2026-12-29T220012.vbk
```

### 8) أوامر Windows مساعدة

| المهمة | الأمر |
|---|---|
| اختبار Port | `Test-NetConnection repo01.corp.example.com -Port 6162` |
| خدمات Veeam | `Get-Service Veeam* \| Select-Object Name, Status` |
| كتّاب VSS داخل Guest | `vssadmin list writers` |
| Cluster Hyper-V | `Get-ClusterNode` و`Get-VM -ComputerName hv01` |

### 9) نمط REST API (الـ Port 443 في v13)

في v13 يستمع VBR REST API على الـ Port **443** (عبر الـ Reverse proxy)، ويبقى **9419** لـ Swagger وللتوافق مع الأدوات المكتوبة لـ v12. النمط العام: طلب Token عبر `POST /api/oauth2/token` بنوع `password` ثم استدعاء الموارد بالـ Header `Authorization: Bearer` وHeader `x-api-version` بالقيمة المذكورة في مرجع REST لإصدارك.

```powershell
$cred = Get-Credential
$body = @{ grant_type = 'password'; username = $cred.UserName; password = $cred.GetNetworkCredential().Password }
$hdr  = @{ 'x-api-version' = '<version-from-your-REST-reference>' }
$tok  = Invoke-RestMethod -Method Post -Uri 'https://vbr01.corp.example.com/api/oauth2/token' -Headers $hdr -Body $body
$hdr['Authorization'] = "Bearer $($tok.access_token)"
Invoke-RestMethod -Uri 'https://vbr01.corp.example.com/api/v1/jobs' -Headers $hdr
```

استخدم حساباً بدور **Backup Viewer** للتقارير، ودور **Incident API Operator** لتكاملات الـ EDR التي ترسل أحداث الـ Malware فقط، ولا تحفظ الـ Token في ملفات.

### 10) منافذ تحتاجها مع هذه الأوامر

| الـ Port | الاستخدام |
|---|---|
| 443 | الـ Console والـ Web UI والـ REST API إلى الـ Backup Server في v13 |
| 9392 | الـ Console في v12، واتصال Enterprise Manager الأولي بـ Backup Server على Windows |
| 9419 | Swagger والتوافق القديم للـ REST API |
| 6160 / 6162 | Installer service / Data Mover |
| 2500–3300 | قنوات نقل البيانات |
| 10443 | Host Management في الجهاز البرمجي |
| 9443 | Web UI لـ Enterprise Manager |
| 6180 | Cloud gateway في Cloud Connect (و6169 من الـ Gateway إلى SP backup server) |
| 6164 / 6165 | بين الـ WAN Accelerators |

راجع قائمة **Used Ports** الرسمية لإصدارك قبل فتح أي Port، فالقائمة الكاملة أطول وتختلف حسب الأدوار.
