## الملحق A2 — مرجع الأوامر والأدوات (Command Reference)

يجمع هذا الملحق الأوامر والأدوات المستخدمة في فصول الكتاب الخمسة: أوامر Windows (موجه الأوامر وPowerShell وMicrosoft Defender)، وأوامر Linux (الشبكات، والسجلات، والصلاحيات، والتحديثات، وClamAV)، وأوامر Cisco IOS XE الأمنية (AAA وRADIUS، وDHCP Snooping وDAI، وACL وNAT، وSyslog)، وأدوات التشفير (OpenSSL وأدوات البصمات)، وأدوات تحليل الشبكة وفحصها (tcpdump وWireshark/tshark وNmap). الأوامر مرتبة حسب المجال، ولكل أمر صيغته ووظيفته بالعربية ورقم القسم الذي يشرحه أو يستخدمه في مثال.

**قبل أن تبدأ:**

- **قاعدة أخلاقية وقانونية:** أدوات الفحص والالتقاط (Nmap وtcpdump وأدوات فحص الثغرات) تُستخدم **فقط** على أنظمة تملكها أو بتصريح مكتوب يحدد النطاق. الفحص غير المصرح به قد يكون جريمة، وقد يعطل أنظمة هشة.
- عمود «القسم» يشير إلى القسم الذي يستخدم الأمر في شرحه أو أمثلته؛ والصف المعلّم «(أمر مكمّل)» أمر مفيد لموضوع ذلك القسم لكنه لا يرد في نصه، فجرّبه في المختبر.
- ما بين `< >` قيمة تضعها أنت، و`[ ]` جزء اختياري. داخل الجداول تُكتب علامة الأنبوب بصيغة `\|`، وهي في الطرفية `|` عادية.
- أوامر PowerShell الإدارية وأوامر `sudo` تحتاج صلاحيات مدير؛ نفذها بأقل صلاحيات ممكنة وفي المختبر أولاً.
- كلمات المرور في أمثلة الإعداد قيمة مختبر `CHANGE_ME_LAB_ONLY`؛ في PowerShell استخدم `Get-Credential` أو `Read-Host -AsSecureString` بدل كتابة كلمة المرور في الأمر.
- أسماء الـ Packages وأسماء ملفات السجلات تختلف قليلاً بين توزيعات Linux (Debian/Ubuntu مقابل Red Hat)، وقد تختلف بعض الخيارات بين إصدارات الأدوات؛ راجع `man <command>` أو `Get-Help <cmdlet>`.

### A2.1 Windows: الشبكة والعمليات والنظام

| الأمر | الوظيفة | القسم |
|---|---|---|
| `ipconfig /all` | عرض إعدادات IP وDNS وDHCP لكل Interface | [3.2](03-endpoint-security.md#topic-3.2) |
| `netstat -ano` | الاتصالات والـ Ports المستمعة مع رقم العملية (PID) | [3.2](03-endpoint-security.md#topic-3.2) |
| `tasklist /fi "PID eq <pid>"` | اسم العملية صاحبة رقم PID معين | [3.2](03-endpoint-security.md#topic-3.2) |
| `nslookup <name> [server]` | استعلام DNS يدوي | [3.2](03-endpoint-security.md#topic-3.2) |
| `tracert <host>` / `ping <host>` | تتبع المسار واختبار الوصول (رسائل ICMP) | [2.1](02-network-security-concepts.md#topic-2.1) (أمر مكمّل) |
| `arp -a` | جدول ARP (مفيد لكشف تسميم ARP ولجمع الأدلة المتقلبة) | [2.1](02-network-security-concepts.md#topic-2.1) |
| `netsh wlan show interfaces` | حالة الاتصال اللاسلكي ونوع المصادقة والتشفير | [2.4](02-network-security-concepts.md#topic-2.4) |
| `Get-NetFirewallProfile` | حالة ملفات تعريف Firewall: Domain وPrivate وPublic | [3.1](03-endpoint-security.md#topic-3.1) |
| `Get-NetTCPConnection -OwningProcess <pid>` / `-State Established` | اتصالات عملية معينة / الاتصالات القائمة في PowerShell | [3.2](03-endpoint-security.md#topic-3.2) |
| `Get-CimInstance Win32_Process \| Select ProcessId,ParentProcessId,Name,CommandLine` | العمليات مع العملية الأم والـ CLI | [5.2](05-incident-handling.md#topic-5.2) |
| `Get-ScheduledTask` | المهام المجدولة (فحص آليات الثبات) | [5.2](05-incident-handling.md#topic-5.2) |
| `manage-bde -status` | حالة تشفير BitLocker | [3.1](03-endpoint-security.md#topic-3.1) (أمر مكمّل) |
| `whoami /priv` / `whoami /groups` | صلاحيات المستخدم الحالي ومجموعاته | [3.1](03-endpoint-security.md#topic-3.1) (أمر مكمّل) |

### A2.2 Windows: التحديثات والسجلات وDefender

| الأمر | الوظيفة | القسم |
|---|---|---|
| `Get-HotFix \| Sort-Object InstalledOn -Descending` | التحديثات المثبتة | [3.4](03-endpoint-security.md#topic-3.4) |
| `winget upgrade` / `winget upgrade --all` | عرض التطبيقات القابلة للتحديث / تحديثها كلها | [3.4](03-endpoint-security.md#topic-3.4) |
| `pnputil /enum-drivers` / `driverquery /v` | عرض التعريفات المثبتة | [3.4](03-endpoint-security.md#topic-3.4) |
| `DISM /Online /Cleanup-Image /RestoreHealth` ثم `sfc /scannow` | إصلاح ملفات النظام عند فشل التحديثات | [3.4](03-endpoint-security.md#topic-3.4) |
| `eventvwr.msc` | فتح Event Viewer | [3.5](03-endpoint-security.md#topic-3.5) |
| `Get-WinEvent -FilterHashtable @{LogName='Security'; Id=4625}` | أحداث الدخول الفاشل | [3.5](03-endpoint-security.md#topic-3.5) |
| `Get-WinEvent -FilterHashtable @{LogName='Security'; Id=1102}` | هل مُسح سجل التدقيق؟ | [3.5](03-endpoint-security.md#topic-3.5) |
| `auditpol /get /category:*` | عرض Policy التدقيق الفعلية | [3.5](03-endpoint-security.md#topic-3.5) |
| `Update-MpSignature` | تحديث توقيعات Microsoft Defender | [3.6](03-endpoint-security.md#topic-3.6) |
| `Start-MpScan -ScanType QuickScan` / `FullScan` | فحص سريع / كامل (FullScan مكمّل) | [3.6](03-endpoint-security.md#topic-3.6) |
| `Start-MpScan -ScanType CustomScan -ScanPath <path>` | فحص مجلد محدد | [3.6](03-endpoint-security.md#topic-3.6) |
| `Start-MpWDOScan` | فحص دون اتصال (يعيد تشغيل الجهاز) | [3.6](03-endpoint-security.md#topic-3.6) |
| `Get-MpThreatDetection` / `Get-MpThreat` | ما اكتُشف وهل نجح الإجراء | [3.6](03-endpoint-security.md#topic-3.6) |
| `Get-MpComputerStatus` | حالة الحماية الفورية وعمر التوقيعات | [3.1](03-endpoint-security.md#topic-3.1) |
| `Get-FileHash <file> -Algorithm SHA256` | بصمة ملف للتحقق من السلامة وتوثيق الأدلة | [5.2](05-incident-handling.md#topic-5.2) |

**معرفات أحداث للحفظ:** 4624 دخول ناجح، و4625 دخول فاشل، و4672 صلاحيات خاصة، و4688 إنشاء عملية، و4720 إنشاء حساب، و4732 إضافة إلى مجموعة محلية، و4740 قفل حساب، و4698 مهمة مجدولة، و1102 مسح سجل التدقيق، و7045 (System) تثبيت خدمة، و1116/1117 (Defender) اكتشاف/إجراء. أنواع الدخول: 2 تفاعلي، و3 شبكة، و10 RDP.

### A2.3 Linux

| الأمر | الوظيفة | القسم |
|---|---|---|
| `ip a` / `ip r` | العناوين والـ Routing Table | [3.2](03-endpoint-security.md#topic-3.2) (أمر مكمّل) |
| `ss -tulpn` | الـ Ports المستمعة والعمليات صاحبتها | [3.2](03-endpoint-security.md#topic-3.2) |
| `dig <name> [type]` | استعلام DNS | [4.1](04-vulnerability-and-risk-management.md#topic-4.1) |
| `sudo ufw status verbose` / `sudo firewall-cmd --list-all` | حالة الـ Firewall المضيفي (الثاني مكمّل لتوزيعات Red Hat) | [3.1](03-endpoint-security.md#topic-3.1) |
| `ls -l` / `chmod` / `chown` | عرض الصلاحيات وتعديلها | [3.1](03-endpoint-security.md#topic-3.1) |
| `find / -xdev -perm -4000 -type f 2>/dev/null` | البحث عن ملفات SUID (مسارات رفع صلاحيات محتملة) | [3.1](03-endpoint-security.md#topic-3.1) |
| `sudo -l` | ما يُسمح للمستخدم تنفيذه بـ sudo | [3.1](03-endpoint-security.md#topic-3.1) (أمر مكمّل) |
| `sudo apt update && sudo apt upgrade` / `sudo dnf upgrade` | تحديث الـ Packages | [3.4](03-endpoint-security.md#topic-3.4) |
| `cat /var/run/reboot-required` | هل يلزم إعادة تشغيل بعد التحديث | [3.4](03-endpoint-security.md#topic-3.4) |
| `sudo grep "Failed password" /var/log/auth.log` | محاولات SSH الفاشلة (في Red Hat: `/var/log/secure`) | [3.5](03-endpoint-security.md#topic-3.5) |
| `journalctl -u ssh --since today` / `journalctl -p err` | سجلات خدمة / الأخطاء من systemd-journald | [3.5](03-endpoint-security.md#topic-3.5) |
| `ausearch -f /etc/shadow` / `aureport` | البحث في سجلات auditd وتلخيصها | [3.5](03-endpoint-security.md#topic-3.5) |
| `sudo freshclam` | تحديث توقيعات ClamAV | [3.6](03-endpoint-security.md#topic-3.6) |
| `clamscan -r -i --log=<file> <dir>` | فحص متكرر يعرض المصاب فقط مع سجل | [3.6](03-endpoint-security.md#topic-3.6) |
| `sha256sum <file>` / `sha256sum -c SUMS` | حساب البصمة / التحقق منها | [1.4](01-essential-security-principles.md#topic-1.4) و[4.4](04-vulnerability-and-risk-management.md#topic-4.4) |
| `tar -czf` / `tar -xzf` | أرشفة واستعادة للـ Backup واختبارها | [4.4](04-vulnerability-and-risk-management.md#topic-4.4) |
| `dd if=<disk> of=<image> bs=4M conv=noerror,sync` | صورة قرص طبق الأصل (عبر حاجب كتابة) | [5.2](05-incident-handling.md#topic-5.2) |

### A2.4 التشفير وPKI (OpenSSL)

| الأمر | الوظيفة | القسم |
|---|---|---|
| `openssl rand -hex 32` | توليد قيمة عشوائية (مفتاح 256 بت) | [1.4](01-essential-security-principles.md#topic-1.4) (أمر مكمّل) |
| `openssl enc -aes-256-cbc -pbkdf2 -salt -in f -out f.enc` | تشفير متماثل لملف | [1.4](01-essential-security-principles.md#topic-1.4) |
| `openssl genpkey -algorithm RSA -pkeyopt rsa_keygen_bits:3072 -out key.pem` | توليد مفتاح خاص RSA | [1.4](01-essential-security-principles.md#topic-1.4) |
| `openssl req -new -key key.pem -out req.csr` | إنشاء طلب توقيع شهادة (CSR) | [1.4](01-essential-security-principles.md#topic-1.4) |
| `openssl x509 -in cert.pem -noout -text` | قراءة محتوى الشهادة (المُصدر، والصلاحية، والاستخدامات) | [1.4](01-essential-security-principles.md#topic-1.4) |
| `openssl s_client -connect <host>:443 -servername <host>` | فحص اتصال TLS والشهادة التي يقدمها الـ Server | [1.4](01-essential-security-principles.md#topic-1.4) |
| `openssl dgst -sha256 <file>` | بصمة SHA-256 | [1.4](01-essential-security-principles.md#topic-1.4) (أمر مكمّل) |

### A2.5 تحليل الشبكة وفحصها

| الأمر | الوظيفة | القسم |
|---|---|---|
| `sudo tcpdump -i <if> -nn port 53` | التقاط حركة DNS دون تحويل الأسماء | [2.1](02-network-security-concepts.md#topic-2.1) |
| `sudo tcpdump -i <if> -w cap.pcap` / `tcpdump -nn -r cap.pcap` | حفظ الالتقاط في ملف / قراءته | [5.1](05-incident-handling.md#topic-5.1) |
| `tshark -r cap.pcap -q -z conv,ip` | ملخص المحادثات بين العناوين | [5.1](05-incident-handling.md#topic-5.1) |
| `tshark -r cap.pcap -Y 'dns' -T fields -e dns.qry.name` | استخراج أسماء استعلامات DNS | [5.1](05-incident-handling.md#topic-5.1) |
| `nmap -sn <subnet>` | اكتشاف الأجهزة الحية دون فحص Ports | [4.1](04-vulnerability-and-risk-management.md#topic-4.1) |
| `sudo nmap -sS <target>` | فحص SYN (نصف مفتوح) | [4.1](04-vulnerability-and-risk-management.md#topic-4.1) |
| `nmap -sT <target>` | فحص اتصال TCP كامل دون صلاحيات خاصة | [4.1](04-vulnerability-and-risk-management.md#topic-4.1) |
| `sudo nmap -sU -p 53,123,161 <target>` | فحص UDP لـ Ports محددة | [4.1](04-vulnerability-and-risk-management.md#topic-4.1) |
| `nmap -sV -O <target>` | اكتشاف إصدارات الخدمات ونظام التشغيل | [4.1](04-vulnerability-and-risk-management.md#topic-4.1) |
| `nmap -p- <target>` / `--top-ports 100` | كل الـ Ports / أشهر 100 | [4.1](04-vulnerability-and-risk-management.md#topic-4.1) |
| `nmap ... -oX scan.xml` ثم `ndiff old.xml new.xml` | حفظ النتائج ومقارنة فحصين آلياً | [4.1](04-vulnerability-and-risk-management.md#topic-4.1) |
| `whois <domain>` / `dig +short NS <domain>` | استطلاع سلبي لبيانات النطاق | [4.1](04-vulnerability-and-risk-management.md#topic-4.1) |

### A2.6 Cisco IOS XE: إعدادات أمنية

| الأمر | الوضع | الوظيفة | القسم |
|---|---|---|---|
| `aaa new-model` | Global config | تفعيل نموذج AAA على الجهاز | [1.3](01-essential-security-principles.md#topic-1.3) |
| `radius server <name>` ثم `address ipv4 <ip> auth-port 1812 acct-port 1813` و`key CHANGE_ME_LAB_ONLY` | Global / RADIUS server | تعريف Server RADIUS | [1.3](01-essential-security-principles.md#topic-1.3) |
| `aaa authentication login default group radius local` | Global config | المصادقة عبر RADIUS مع الحساب المحلي احتياطياً | [1.3](01-essential-security-principles.md#topic-1.3) |
| `ip dhcp snooping` / `ip dhcp snooping vlan <id>` | Global config | تفعيل DHCP Snooping | [2.1](02-network-security-concepts.md#topic-2.1) |
| `ip dhcp snooping trust` | Interface config | الـ Port الموثوق (نحو Server DHCP الحقيقي) | [2.1](02-network-security-concepts.md#topic-2.1) |
| `ip arp inspection vlan <id>` | Global config | تفعيل Dynamic ARP Inspection | [2.1](02-network-security-concepts.md#topic-2.1) |
| `ip access-list extended <name>` ثم `permit/deny ...` | Global / ACL | ACL ممتدة مسماة | [2.5](02-network-security-concepts.md#topic-2.5) |
| `ip access-group <name> in` | Interface config | تطبيق ACL على Interface | [2.5](02-network-security-concepts.md#topic-2.5) |
| `ip nat inside source list <acl> interface <if> overload` | Global config | PAT للشبكة الداخلية | [2.2](02-network-security-concepts.md#topic-2.2) |
| `dot1x system-auth-control` / `authentication port-control auto` | Global / Interface | تفعيل 802.1X على Ports الوصول | [2.5](02-network-security-concepts.md#topic-2.5) |
| `logging host <ip>` / `logging trap warnings` | Global config | إرسال Syslog إلى Server مركزي بمستوى 4 وما أخطر | [3.5](03-endpoint-security.md#topic-3.5) |
| `service timestamps log datetime msec localtime show-timezone` و`ntp server <ip>` | Global config | طوابع زمنية دقيقة ومزامنة الوقت للسجلات | [3.5](03-endpoint-security.md#topic-3.5) |
| `show logging` | Privileged EXEC | عرض إعداد التسجيل والرسائل | [3.5](03-endpoint-security.md#topic-3.5) |
| `verify /sha512 <file>` | Privileged EXEC | التحقق من بصمة ملف البرنامج قبل التحديث | [3.4](03-endpoint-security.md#topic-3.4) |
| `show ip dhcp snooping binding` / `show ip arp inspection statistics` | Privileged EXEC | التحقق من عمل حماية الطبقة الثانية | [2.1](02-network-security-concepts.md#topic-2.1) |

### A2.7 أرقام وقيم للحفظ

| البند | القيمة |
|---|---|
| RADIUS | UDP 1812 (مصادقة) و1813 (محاسبة) |
| TACACS+ | TCP 49 |
| Syslog | UDP 514؛ وفوق TLS على TCP 6514؛ الدرجات 0 Emergency ← 7 Debug |
| SSH / Telnet / RDP / SMB | TCP 22 / 23 / 3389 / 445 |
| HTTPS / DNS / NTP / SNMP | TCP 443 / 53 (UDP وTCP) / UDP 123 / UDP 161 |
| CVSS | Low 0.1–3.9، وMedium 4.0–6.9، وHigh 7.0–8.9، وCritical 9.0–10.0 |
| الكم في المخاطر | SLE = AV × EF؛ ALE = SLE × ARO |
| قاعدة النسخ | 3-2-1 + نسخة معزولة أو غير قابلة للتعديل |
| GDPR / HIPAA | 72 ساعة للسلطة الرقابية حيثما أمكن / 60 يوماً كحد أقصى للأفراد |
