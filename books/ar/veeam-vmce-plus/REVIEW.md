# سجل المراجعة التقنية المستقلة — كتاب Veeam بالعربي

يراجع كل قسم مراجعٌ مستقل غير كاتبه. يتحقق من صحة كل معلومة تقنية، وكل رقم وحساب، وصيغة كل أمر وإعداد، ومن تغطية كل بند في نص الموضوع الرسمي. يُصحَّح الخطأ في الكتاب نفسه ثم يُسجَّل هنا. المراجعة نظرية (Static review) ولا تعني التنفيذ على أنظمة حية.

لا يُحتسب القسم مُراجَعاً إلا إذا كانت الحالة في العمود الأخير `reviewed`.

| الموضوع | المراجعة | التاريخ | التصحيحات والملاحظات | الحالة |
|---|---|---|---|---|
| prologue | بانتظار مراجع مستقل | — | — | pending |
| 1.1 | مراجعة تقنية مستقلة | 2026-12-30 | تصحيح مثال PowerShell: استبدال الأساليب غير الموثقة GetTargetRepository()/GetLastResult() بأمر Get-VBRJob عام وقراءة النتيجة من Get-VBRBackupSession (CreationTime/EndTime/Result) مع تنبيه Get-Member؛ تأكيد مكونات 3-2-1-1-0 والأعمدة الأمنية مقابل Help Center v13 | reviewed |
| 1.2 | مراجعة تقنية مستقلة | 2026-12-30 | تصحيح منافذ v13: الـ Console والـ Web UI والـ REST API على TCP 443 عبر الـ Reverse proxy (لا 9392/9419؛ 9419 لـ Swagger والتوافق فقط)، و6162 للـ Data Mover مع 2500–3300 بديلاً، و137/139 قديمان؛ تعديل المخطط ونقاط الامتحان؛ استبدال الخاصية Options.MaxTaskCount بأمر عام مع إحالة إلى Load control؛ تأكيد PostgreSQL الافتراضية وشروط HA (VDP Premium) | reviewed |
| 1.3 | مراجعة تقنية مستقلة | 2026-12-30 | تصحيح دلالة Backup infrastructure lockdown: التفعيل فوري بطلب Host Administrator والإلغاء (Revoke) هو ما يحتاج موافقة الـ Security Officer، مع تعديل المثال العملي والاستكشاف والسؤال 3؛ إضافة موافقات SO الناقصة (Integration components، Network storage management، إضافة Server إلى HA cluster)؛ تليين «الـ MFA إلزامية»؛ منفذ الاختبار 9392→443؛ تأكيد 8 vCPU/16 GB وقرصين ≥240 GB وTemplate Microsoft UEFI CA و10443 والقفل بعد 3 محاولات وفحص Updater كل 12 ساعة | reviewed |
| 1.4 | مراجعة تقنية مستقلة | 2026-12-30 | تصحيح أمر التحقق من Backup Copy إلى Format-List * لأن خاصية Mode غير موثقة في مخرجات Get-VBRBackupCopyJob؛ توضيح حساب المساحة مع/بدون Fast Clone؛ تأكيد: Reverse incremental وRetention بعدد النقاط Deprecated للـ Jobs الجديدة في v13 (Release notes 13.0.1)، الافتراضيات Optimal و1 MB و7 أيام، وCmdlets Add-VBRHvBackupJob وSet-VBRJobAdvancedStorageOptions وSet-VBRJobSchedule | reviewed |
| 1.5 | مراجعة تقنية مستقلة | 2026-12-30 | لا تصحيحات؛ تأكيد Cmdlets الـ Protection group (Get-VBRADDomain، Find-VBRADEntity، New-VBRADContainer، New-VBRProtectionGroupDeploymentOptions، Add-VBRProtectionGroup، Rescan-VBREntity) ومعاملاتها، والفرق بين Agent backup job وAgent backup policy، وGet-VBRComputerBackupJob للـ Agents | reviewed |
| 1.6 | مراجعة تقنية مستقلة | 2026-12-30 | تصحيح أنواع الـ Archive repository: ليست Object Storage فقط بل Windows/Linux/Hardened/مشاركات/أجهزة Dedup مدعومة، والممنوع هو SOBR (لا يطبق النسخ والنقل والأرشفة على الـ Unstructured backups) والـ Rotated drives؛ إضافة أن الـ Cache repository لا يكون SOBR ولا جهاز Dedup؛ تأكيد أوضاع المعالجة الثلاثة وInstant file share recovery (NFS للقراءة، SMB قراءة وكتابة) وCmdlets Add-VBRNASSMBServer وNew-VBRNASBackupJobObject وAdd-VBRNASBackupJob | reviewed |
| 1.7 | مراجعة تقنية مستقلة | 2026-12-30 | إضافة صف أنظمة المصدر لـ Universal CDP (Windows Server 2016–2025 في 13.0.1، وLinux بنواة ≥5.10 في وثائق v13 الأحدث مع تحذير بمراجعة جدول الدعم)؛ تأكيد: RPO من ثانيتين إلى 60 دقيقة والأمثل ≥15 ثانية، والنقاط القصيرة Crash-consistent حتى 168 ساعة، وVAIO I/O filter، وCDP Agent Service وVolume Filter Driver، وRe-IP لـ Windows فقط، وCmdlets Add-VBRHvReplicaJob وStart-VBRHvReplicaFailover وStart-VBRFailoverPlan وGet-VBRCDPPolicy | reviewed |
| 1.8 | مراجعة تقنية مستقلة | 2026-12-30 | تصحيح مثال استخراج الـ RPO الفعلي: استبدال الأسلوب غير الموثق FindLastSession() والخصائص JobType/IsEnabled بقراءة Get-VBRBackupSession (JobName/Result/EndTime) وأمر Get-VBRCDPPolicy عام مع Get-Member؛ تأكيد اختيار التقنية حسب الـ RPO/RTO وأن CDP على مستوى الـ Hypervisor خاص بـ vSphere | reviewed |
| 1.9 | مراجعة تقنية مستقلة | 2026-12-30 | تصحيح فترة Block generation في Object Lock: 10 أيام افتراضياً لمعظم المخازن و30 يوماً لـ Amazon S3 وIBM Cloud وGoogle Cloud و11:11 وVDC Vault على AWS (لا «نحو عشرة أيام» للجميع)؛ تأكيد Hardened repository: veeamtransport بحساب غير Root على 6162، وveeamimmureposvc بصلاحية Root، والـ Immutability من 7 إلى 9999 يوماً، وعدم توافق Forever forward/Reverse incremental، وSureBackup وVirtual lab | reviewed |
| 1.10 | مراجعة تقنية مستقلة | 2026-12-30 | تصحيح اسم الخاصية ModificationDate إلى ModificationDateUtc في مخرجات Get-VBREncryptionKey؛ إكمال قائمة عمليات Four-eyes (Auto log-off بأنواعه، وعمليات Cloud Connect، والرفض التلقائي بعد 7 أيام، ومنع الحذف المحمي من PowerShell/REST/EM، وصاحب الطلب يرفض طلبه فقط)؛ تأكيد قائمة الأدوار ومنها Incident API Operator، وSet-VBRConfigurationBackupJob -Repository -EnableEncryption -EncryptionKey | reviewed |
| 1.11 | مراجعة تقنية مستقلة | 2026-12-30 | لا تصحيحات؛ تأكيد طرق الكشف (Inline entropy analysis، File system activity analysis، Signature/YARA، Incident API)، وحالتي Suspicious وInfected، وأن الدور Backup Administrator وحده يملك وظائف الكشف كاملة، وSecure Restore، واستخدام EICAR فقط في المختبر | reviewed |
| 1.12 | مراجعة تقنية مستقلة | 2026-12-30 | تصحيح أمر Get-VBRInstantRecovery إلى صيغة عامة لأن الخاصيتين VMName/State غير موثقتين؛ تليين ادعاء «Web UI تدعم Explorer الـ AD والـ SQL فقط»؛ تأكيد معاملات Start-VBRHvInstantRecovery (-Server -Path -PowerUp -NICsEnabled -Reason ومعها فحص الـ Antivirus/YARA) ووجود Start-VBRHvInstantRecoveryMigration، وآلية الـ Mount Server وMigrate to production، وقائمة الـ Explorers | reviewed |
| 1.13 | مراجعة تقنية مستقلة | 2026-12-30 | تدقيق قاعدة توافق الإصدارات وفق Release notes لـ 13.1 (Plug-ins < 13.0.0 تتوقف، و13.0.0+ تعمل بلا الميزات الجديدة)؛ تأكيد Ports الـ Plug-ins (10006 و443 إلى الـ Backup Server، و6162 مباشرة إلى الـ Repository)، والإضافات المدارة (Oracle RMAN، SAP HANA، SAP on Oracle، SQL Server) والمستقلة (Db2، MaxDB)، وRecovery token، وApplication backup policy | reviewed |
| 1.14 | بانتظار مراجع مستقل | — | — | pending |
| 1.15 | بانتظار مراجع مستقل | — | — | pending |
| 1.16 | بانتظار مراجع مستقل | — | — | pending |
| legacy-tape | بانتظار مراجع مستقل | — | — | pending |
| legacy-wan-acceleration | بانتظار مراجع مستقل | — | — | pending |
| legacy-cloud-connect | بانتظار مراجع مستقل | — | — | pending |
| legacy-storage-snapshots | بانتظار مراجع مستقل | — | — | pending |
| legacy-veeamzip-quick-backup | بانتظار مراجع مستقل | — | — | pending |
| A1 | بانتظار مراجع مستقل | — | — | pending |
| A2 | بانتظار مراجع مستقل | — | — | pending |
| A3 | بانتظار مراجع مستقل | — | — | pending |
