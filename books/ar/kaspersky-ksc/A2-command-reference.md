## الملحق A2 — مرجع الأوامر والإعدادات (Command and Configuration Reference)

KSC منتج يُدار أساساً من الـ Console، لكن المسؤول المحترف يحتاج مجموعة صغيرة من أدوات الـ CLI وأوامر PowerShell وLinux للتحقق والتشخيص والأتمتة، إضافة إلى جدول ثابت للـ Ports والمسارات والخدمات. هذا الملحق يجمعها في مكان واحد مع القسم الذي يشرح كل منها. المخرجات في الكتاب تمثيلية، والمواقع الافتراضية للملفات والخيارات قد تختلف بين الإصدارات؛ تحقق دائماً من مساعدة إصدارك قبل استخدام أي أمر في الإنتاج.

### A2.1 الـ Ports (KSC 15.1 لنظام Windows)

| Port | البروتوكول | المستمع | الغرض | القسم |
|---|---|---|---|---|
| 13000 | TCP (TLS) | الـ Administration Server ونقاط التوزيع | الـ Network Agents والـ Servers الثانوية | 1.1 |
| 13000 | UDP | الـ Administration Server | معلومات إطفاء الأجهزة | 1.1 |
| 13001 | TCP (TLS) | الـ Server حين يعمل نقطة توزيع | اتصالات الأجهزة به بصفته نقطة توزيع | 1.9 |
| 14000 | TCP | الـ Administration Server | اتصال الـ Agent دون TLS (اختياري) | 1.1 |
| 13291 | TCP (TLS) | الـ Administration Server | الـ Administration Console (MMC) | 1.1، L1 |
| 13299 | TCP (TLS) | الـ Administration Server | الـ Web Console والـ OpenAPI | 1.1 |
| 8060 / 8061 | TCP / TCP (TLS) | الـ Administration Server | نشر الـ Stand-alone packages | 1.4 |
| 8080 | TCP (TLS) | الـ Web Console | دخول المتصفح | 1.2 |
| 13111 / 15111 | TCP / UDP | KSN Proxy | طلبات السمعة | 1.7 |
| 17000 | TCP (TLS) | Activation proxy | تفعيل التطبيقات | 1.1 |
| 13292 | TCP (TLS) | الـ Administration Server | الأجهزة المحمولة (عند إدارتها) | 1.1 |
| 13294 | TCP (TLS) | الـ Administration Server | أجهزة حماية UEFI (عند إدارتها) | 1.1 |
| 17100 | TCP (TLS) | Activation proxy | تفعيل التطبيقات على الأجهزة المحمولة | 1.1 |
| 17111 | HTTPS | KSN Proxy على نقطة التوزيع | طلبات KSN | 1.7 |
| 30522 / 30523 | TCP (localhost) | الـ Server والـ Agent | FileTransferBridge لنقل التحديثات محلياً | 1.9 |
| 161 | SNMP | الـ Network Agent | مراقبة أجهزة الشبكة واكتشافها | 1.3 |
| 13295 | TCP (TLS) | نقطة التوزيع | Push server | 1.9 |
| 13296 | TCP (TLS) | الـ Administration Server | Metrics Prometheus | 1.11 |
| 19170 | HTTPS (TLS) | الـ Administration Server | الـ Tunneling والاتصال عن بعد بالأجهزة المُدارة | 1.12 |
| 15000 | UDP | الـ Network Agent | إشارات الإدارة من الـ Server أو نقطة التوزيع | 1.1 |
| 15001 | UDP | الـ Network Agent | طلبات Multicast من نقطة التوزيع | 1.9 |
| 389 / 636 | LDAP / LDAPS | الـ Domain Controller | استطلاع AD | 1.3 |
| 22 | SSH | جهاز Linux غير مُدار | التثبيت عن بعد على Linux | 1.4 |
| 445 و135 + ديناميكية | SMB وRPC | جهاز Windows غير مُدار | التثبيت بموارد نظام التشغيل | 1.4 |

### A2.2 الخدمات والعمليات والمسارات

| العنصر | القيمة النموذجية | ملاحظة |
|---|---|---|
| خدمة الـ Administration Server | `kladminserver` (العملية `klserver`) | Windows |
| خدمة الـ Network Agent | `klnagent` على Windows، و`klnagent64` على Linux | |
| خدمة KES for Windows | `avp` | |
| خدمة KES for Linux | `kesl` | |
| مجلد الـ Network Agent على Windows 64 بت | `C:\Program Files (x86)\Kaspersky Lab\NetworkAgent\` | يحتوي `klnagchk.exe` و`klmover.exe` |
| مجلد الـ Administration Server | `C:\Program Files (x86)\Kaspersky Lab\Kaspersky Security Center\` | يحتوي `klbackup.exe` |
| المجلد المشترك | `KLSHARE` | يُختار مكانه أثناء التثبيت |
| قاعدة البيانات | `KAV` | الاسم الافتراضي |
| مفتاح Windows Update على الجهاز | `HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate` | القيمتان `WUServer` و`UseWUServer` |

### A2.3 أدوات Kaspersky لسطر الأوامر

```text
klnagchk                         فحص إعدادات الـ Network Agent ومحاولة الاتصال بالـ Server
klmover -address <server>        تغيير عنوان الـ Administration Server في الـ Network Agent
klmover -dupfix                  إصلاح هوية Network Agent مكررة بعد استنساخ صورة
klbackup                         المعالج التفاعلي للنسخ والاستعادة
klbackup -path <dir> -use_ts -logfile <file>            نسخة صامتة في مجلد بختم زمني (تُطلب كلمة المرور)
klbackup -path <dir> -restore -logfile <file>           استعادة صامتة من مجلد
klbackup -path <dir> -cert_only                          نسخ الشهادة والمفتاح الخاص فقط
avp.com help                     قائمة أوامر أداة KES المحلية (تختلف بين الإصدارات)
```

| الأداة | الاستخدام النموذجي | القسم |
|---|---|---|
| `klnagchk` | أول أمر عند «جهاز غير متصل»: العنوان والـ Ports والـ SSL ونتيجة الاتصال | 1.4، 1.12 |
| `klmover -address` | نقل الأجهزة إلى Server بعنوان جديد والقديم ما زال متاحاً | 1.12 |
| `klmover -dupfix` | أجهزة مستنسخة تحمل الهوية نفسها | 1.3 |
| `klbackup` | الـ Backup قبل الترقية والتعافي من الكوارث | 1.12 |
| `avp.com` | مهام KES المحلية والتحقق؛ استخدمه بحذر ووفق المساعدة | 1.6 |

### A2.4 أوامر PowerShell للتحقق والتشخيص

```powershell
# خدمات KSC وKES
Get-Service kladminserver, klnagent, avp -ErrorAction SilentlyContinue

# المنافذ المستمعة على الـ Server
Get-NetTCPConnection -State Listen -LocalPort 13000,13291,13299 | Select-Object LocalPort, OwningProcess

# الوصول من جهاز إلى الـ Server أو نقطة التوزيع
Test-NetConnection -ComputerName ksc.corp.example.com -Port 13000

# إلى أين يتصل الـ Network Agent فعلاً
Get-NetTCPConnection -RemotePort 13000 -State Established | Select-Object RemoteAddress, OwningProcess

# جاهزية التثبيت عن بعد على جهاز
Test-NetConnection CL01.corp.example.com -Port 445
Test-NetConnection CL01.corp.example.com -Port 135

# قواعد الـ Firewall على الـ Server
New-NetFirewallRule -DisplayName 'KSC - Network Agent TLS (TCP 13000)' -Direction Inbound `
    -Protocol TCP -LocalPort 13000 -Action Allow -Profile Domain -Group 'Kaspersky Security Center'
Get-NetFirewallRule -Group 'Kaspersky Security Center' | Get-NetFirewallPortFilter

# قاعدة البيانات (SQL Server Express محلي)
sqlcmd -S .\KSCSQL -E -Q "SELECT name, state_desc FROM sys.databases WHERE name = 'KAV'"

# برنامج الحماية المسجل في Windows Security Center ووضع Defender
Get-CimInstance -Namespace root/SecurityCenter2 -ClassName AntiVirusProduct | Select-Object displayName, productState
Get-MpComputerStatus | Select-Object AMRunningMode

# مالك Windows Update على الجهاز
Get-ItemProperty 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate' -ErrorAction SilentlyContinue |
    Select-Object WUServer, WUStatusServer

# حالة BitLocker
Get-BitLockerVolume -MountPoint C: | Select-Object VolumeStatus, ProtectionStatus, EncryptionPercentage

# حسابات الحواسيب في OU (لمطابقة استطلاع AD)
Get-ADComputer -SearchBase 'OU=Workstations,OU=HQ,DC=corp,DC=example,DC=com' -Filter * -Properties LastLogonDate |
    Select-Object Name, LastLogonDate
```

### A2.5 أوامر Linux (KSC Linux والأجهزة)

```bash
# حالة الـ Network Agent وKES for Linux على جهاز
sudo systemctl status klnagent64 kesl --no-pager

# الاتصال بالـ Server
sudo ss -tnp | grep 13000

# قواعد ufw على جهاز يُنشر إليه عن بعد: SSH من الـ Server فقط ثم الحذف بعد النشر
sudo ufw allow from 10.0.100.20 to any port 22 proto tcp
sudo ufw status numbered

# التحقق من صلاحيات حساب النشر
sudo -l -U kscdeploy
```

### A2.6 مسارات الإعداد الأكثر استخداماً في الـ Console

| الغرض | المسار التقريبي (الأسماء قد تختلف بين الإصدارات والـ Interfaces) | القسم |
|---|---|---|
| حدود تخزين الأحداث والتصدير إلى SIEM | خصائص الـ Administration Server | 1.11 |
| الاكتشاف | Discovery & deployment > Discovery | 1.3 |
| قواعد النقل | Discovery & deployment > Deployment and assignment > Moving rules | 1.3 |
| الـ Tags وقواعد الـ Tag التلقائي | Assets (Devices) > Tags | 1.3 |
| الـ Packages | Discovery & deployment > Deployment and assignment > Installation packages | 1.4 |
| الـ Policies وملفات التعريف | Assets (Devices) > Policies & profiles | 1.5 |
| المهام | Assets (Devices) > Tasks | 1.6 |
| نقاط التوزيع | خصائص الـ Administration Server > Distribution points | 1.9 |
| المستودع | Operations > Repositories | 1.9 |
| الثغرات والتحديثات | Operations > Patch management / Third-party applications | 1.10 |
| الـ Licenses | Operations > Licensing | 1.2 |
| الأحداث والتقارير | Monitoring & reporting | 1.11 |

### A2.7 بطاقة تشخيص سريعة

| العرض | أول ثلاثة أوامر أو فحوص |
|---|---|
| جهاز غير متصل | `Get-Service klnagent` ← `klnagchk` ← `Test-NetConnection -Port 13000` |
| التثبيت عن بعد يفشل | `Resolve-DnsName` ← `Test-NetConnection -Port 445/135` ← عضوية الحساب في المسؤولين المحليين |
| الـ Web Console لا تدخل | خدمات الـ Web Console ← 13299 من Host الـ Web Console ← الثقة بالشهادة |
| مهمة التنزيل تفشل | DNS ← الـ Proxy ومصادقته ← مساحة قرص المستودع |
| الـ Server بطيء | حجم القاعدة ← حدود الأحداث ← المساحة الحرة |
| ترقيع لا يثبت شيئاً | حالة الموافقة ← مرشح الخطورة ← وظائف الـ License |
| الأجهزة منقطعة بعد نقل الـ Server | سجل DNS البديل ← الشهادة ← `klmover -address` |
