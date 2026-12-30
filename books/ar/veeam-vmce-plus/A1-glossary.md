## الملحق A1 — قاموس المصطلحات (Glossary)

يجمع هذا القاموس المصطلحات التقنية التي وردت في فصول الكتاب الستة وفي التمهيد والجزء L1، مرتبة أبجدياً حسب الاسم الإنجليزي، لأن شاشات VBR ووثائق Help Center ورسائل الأخطاء وأسئلة الامتحان كلها بالإنجليزية. لكل مصطلح: اسمه كما يظهر في المنتج، وشرح مختصر بعربية واضحة، وLink إلى القسم الذي يشرحه بالتفصيل. الشرح هنا تذكير سريع لا بديل عن القسم؛ فأسئلة VMCE+ نادراً ما تسأل «ما تعريف كذا؟»، وكثيراً ما تعطيك سيناريو وتطلب الأداة أو الإعداد المناسب.

**كيف تستخدم هذا الملحق؟**

- **أثناء القراءة:** إذا صادفت مصطلحاً غير واضح ابحث عنه هنا (Ctrl+F)، ثم افتح القسم المرتبط لتراه في سياقه.
- **للمراجعة الذاتية:** غطِّ عمود الشرح وحاول شرح المصطلح بكلماتك، ثم غطِّ عمود المصطلح واقرأ الشرح وحاول تسميته.
- **مصطلحات يكثر الخلط بينها:** Backup Copy وCapacity Tier (نسخة مستقلة بـ Retention خاص مقابل طبقة في SOBR)؛ Replica وInstant Recovery (VM جاهزة في موقع آخر مقابل تشغيل مؤقت من ملف الـ Backup)؛ Suspicious وInfected (سلوك مشبوه مقابل إصابة مؤكدة بالتوقيع)؛ Security Officer وSecurity Administrator (حساب في الجهاز البرمجي مقابل دور في VBR)؛ Restore Operator في VBR وRestore Operator في Enterprise Manager (دوران بالاسم نفسه في منتجين).
- **الأسماء القديمة والجديدة:** NAS backup job أصبح File backup job، وReporter في Veeam ONE حل محله Web Client، وVeeam Availability Suite حلت محلها باقات Veeam Data Platform.

الفهرس الحرفي: [A–B](#gl-ab) · [C–D](#gl-cd) · [E–G](#gl-eg) · [H–I](#gl-hi) · [J–M](#gl-jm) · [N–P](#gl-np) · [Q–R](#gl-qr) · [S](#gl-s) · [T–Z](#gl-tz)

<a id="gl-ab"></a>
### A–B

| المصطلح | الشرح | القسم |
|---|---|---|
| Active full | نقطة Full جديدة تُقرأ كاملة من المصدر، مستقلة عن السلسلة السابقة | [1.4](02-backup-jobs.md#topic-1.4) |
| Agent backup job | Job للـ Agents يبدأه الـ Backup Server (Managed by backup server)، للـ Servers والـ Failover clusters | [1.5](02-backup-jobs.md#topic-1.5) |
| Agent backup policy | إعدادات تُدفع إلى الـ Agent فيجدول الـ Backup بنفسه (Managed by agent)، للأجهزة غير المتصلة دائماً | [1.5](02-backup-jobs.md#topic-1.5) |
| Air gap | عزل مادي أو منطقي للنسخة عن الشبكة، مثل شريط في خزنة | [1.1](01-strategy-and-components.md#topic-1.1) |
| Application-aware processing (AAP) | معالجة داخل الـ Guest تستدعي VSS لاتساق التطبيقات وتعالج سجلات المعاملات | [1.4](02-backup-jobs.md#topic-1.4) |
| Application backup policy | سياسة مركزية لـ Veeam Plug-ins المدارة: الجدول والـ Retention والـ Log backups | [1.13](05-recovery-and-plugins.md#topic-1.13) |
| Application group | VMs تُشغَّل أولاً في الـ Virtual lab لخدمة الـ VMs المُتحقق منها (DC وDNS مثلاً) | [1.9](04-resilience-and-security.md#topic-1.9) |
| Archive repository | مخزن مستقل (Object Storage غالباً، ولا يكون SOBR) للاحتفاظ الطويل بإصدارات ملفات File backup | [1.6](02-backup-jobs.md#topic-1.6) |
| Archive tier | طبقة SOBR الباردة لنقاط GFS طويلة المدى | [1.2](01-strategy-and-components.md#topic-1.2) |
| Auto log-off | إغلاق جلسات الـ Console الخاملة تلقائياً | [1.10](04-resilience-and-security.md#topic-1.10) |
| Backup Administrator | الدور الإداري الكامل في VBR | [1.10](04-resilience-and-security.md#topic-1.10) |
| Backup copy job | Job ينسخ نقاط الاستعادة إلى Repository آخر بـ Retention وGFS خاصين | [1.4](02-backup-jobs.md#topic-1.4) |
| Backup from Storage Snapshots | قراءة الـ Backup من Snapshot نظام التخزين لتقصير عمر الـ VM snapshot | [L1.4](L1-legacy-vmce-topics.md#legacy-storage-snapshots) |
| Backup infrastructure lockdown | قفل في الجهاز البرمجي يُفعَّل فوراً ويمنع إضافة Managed servers جديدة؛ وإلغاؤه يحتاج موافقة الـ Security Officer | [1.3](01-strategy-and-components.md#topic-1.3) |
| Backup Operator | دور يشغل الـ Jobs ويوقفها ويصدر الـ Backups وينسخها وينشئ VeeamZIP | [1.10](04-resilience-and-security.md#topic-1.10) |
| Backup proxy | مكون يقرأ بيانات المصدر ويضغطها ويزيل تكرارها ويشفرها ويرسلها | [1.2](01-strategy-and-components.md#topic-1.2) |
| Backup repository | مكان تخزين ملفات الـ Backup | [1.2](01-strategy-and-components.md#topic-1.2) |
| Backup server | العقل المدبر: الجدولة والإدارة وقاعدة الإعدادات | [1.2](01-strategy-and-components.md#topic-1.2) |
| Backup Viewer | دور للقراءة فقط | [1.10](04-resilience-and-security.md#topic-1.10) |
| Bare-metal recovery | استعادة جهاز كامل على عتاد جديد بالإقلاع من Recovery media | [1.5](02-backup-jobs.md#topic-1.5) |
| BitLooker | استبعاد الكتل المحذوفة في NTFS من الـ Backup | [1.4](02-backup-jobs.md#topic-1.4) |
| Block generation | تمديد قفل Object Lock على دفعات (10 أيام افتراضياً، و30 يوماً لـ Amazon S3 وبعض المزودين)، فقد تبقى الكائنات مقفلة أياماً إضافية | [1.9](04-resilience-and-security.md#topic-1.9) |
| Bottleneck | المرحلة الأبطأ في الجلسة: Source أو Proxy أو Network أو Target | [1.14](06-operations.md#topic-1.14) |

<a id="gl-cd"></a>
### C–D

| المصطلح | الشرح | القسم |
|---|---|---|
| Cache repository | مخزن البيانات الوصفية (`.vcache`) لـ File backup قرب الـ Proxy | [1.6](02-backup-jobs.md#topic-1.6) |
| Capacity tier | طبقة Object Storage في SOBR بوضع Copy أو Move | [1.1](01-strategy-and-components.md#topic-1.1) |
| CBT (Changed Block Tracking) | تتبع الكتل المتغيرة في vSphere | [1.4](02-backup-jobs.md#topic-1.4) |
| CDP (Continuous Data Protection) | حماية مستمرة بالتقاط كل كتابة، RPO بالثواني | [1.7](03-replication-and-cdp.md#topic-1.7) |
| CDP policy | تعريف حماية CDP: الـ RPO والـ Retention قصيرة وطويلة المدى | [1.7](03-replication-and-cdp.md#topic-1.7) |
| CDP proxy | Proxy في جهتي المصدر والهدف لحركة CDP | [1.7](03-replication-and-cdp.md#topic-1.7) |
| Cloud Connect | تقنية تتيح لمزود خدمة استضافة Backups وReplicas المستأجرين | [L1.3](L1-legacy-vmce-topics.md#legacy-cloud-connect) |
| Cloud gateway | نقطة دخول المستأجرين إلى بنية مزود Cloud Connect (المنفذ 6180) | [L1.3](L1-legacy-vmce-topics.md#legacy-cloud-connect) |
| Commit failback | تأكيد الرجوع إلى الإنتاج وإعادة الـ Replica إلى الجاهزية | [1.7](03-replication-and-cdp.md#topic-1.7) |
| Configuration backup | نسخة من قاعدة إعدادات VBR؛ تُشفَّر لتحمل كلمات المرور | [1.10](04-resilience-and-security.md#topic-1.10) |
| Configuration database | قاعدة إعدادات VBR (PostgreSQL افتراضياً منذ v12 أو SQL Server) | [1.2](01-strategy-and-components.md#topic-1.2) |
| Crash-consistent | حالة تشبه انقطاع التيار المفاجئ، دون تجميد التطبيقات | [1.8](03-replication-and-cdp.md#topic-1.8) |
| Credentials Manager | مخزن الاعتماد المشفر في VBR | [1.10](04-resilience-and-security.md#topic-1.10) |
| Custom role | دور مخصص بنطاقات دقيقة في v13 | [1.10](04-resilience-and-security.md#topic-1.10) |
| Data Mover | خدمة نقل البيانات على المكونات (المنفذ 6162) | [1.2](01-strategy-and-components.md#topic-1.2) |
| Deduplication appliance | جهاز تخزين يزيل تكرار الكتل؛ بطيء في الـ Instant Recovery | [1.2](01-strategy-and-components.md#topic-1.2) |
| Direct storage access | وضع نقل في vSphere يقرأ مباشرة من SAN أو NFS | [1.2](01-strategy-and-components.md#topic-1.2) |

<a id="gl-eg"></a>
### E–G

| المصطلح | الشرح | القسم |
|---|---|---|
| Encryption Key Restore | معالج على الـ Backup Server ينشئ Request لاسترداد كلمة مرور مفقودة عبر Enterprise Manager | [1.15](06-operations.md#topic-1.15) |
| Enterprise Manager (EM) | واجهة ويب توحد عدة Backup Servers وتدير المفاتيح والاستعادة المفوضة | [1.15](06-operations.md#topic-1.15) |
| Enterprise Manager keyset | زوج مفاتيح في EM لحماية مفاتيح التخزين من الضياع | [1.15](06-operations.md#topic-1.15) |
| Entire VM restore | استعادة VM كاملة بالنسخ إلى المكان الأصلي أو مكان جديد | [1.12](05-recovery-and-plugins.md#topic-1.12) |
| Event forwarding | إرسال أحداث VBR إلى Syslog أو SNMP | [1.14](06-operations.md#topic-1.14) |
| Export backup | إنشاء ملف `.vbk` مستقل من نقاط مختارة | [L1.5](L1-legacy-vmce-topics.md#legacy-veeamzip-quick-backup) |
| Export Logs | معالج جمع السجلات للدعم الفني | [1.16](06-operations.md#topic-1.16) |
| Failback | إعادة تغييرات الـ Replica إلى الإنتاج | [1.7](03-replication-and-cdp.md#topic-1.7) |
| Failover plan | تشغيل عدة Replicas بترتيب وفواصل زمنية | [1.7](03-replication-and-cdp.md#topic-1.7) |
| Fast Clone | بناء Synthetic full بالإشارة إلى الكتل (ReFS أو XFS reflink) | [1.4](02-backup-jobs.md#topic-1.4) |
| File backup job | Job للبيانات غير المهيكلة (سابقاً NAS backup job) | [1.6](02-backup-jobs.md#topic-1.6) |
| File system activity analysis | كشف نشاط مشبوه من بيانات الفهرسة | [1.11](04-resilience-and-security.md#topic-1.11) |
| Forever forward incremental | سلسلة بـ Full واحدة ودمج يومي؛ لا تتوافق مع الـ Immutability | [1.4](02-backup-jobs.md#topic-1.4) |
| Four-eyes authorization | موافقة مسؤول ثانٍ على العمليات الحساسة | [1.10](04-resilience-and-security.md#topic-1.10) |
| Gateway server | يشغّل الـ Data Mover لمخازن SMB وNFS وObject وDedup | [1.2](01-strategy-and-components.md#topic-1.2) |
| General-purpose backup proxy | Proxy للـ Unstructured data والـ Plug-ins | [1.6](02-backup-jobs.md#topic-1.6) |
| GFS (Grandfather-Father-Son) | احتفاظ طويل بنقاط أسبوعية وشهرية وسنوية | [1.4](02-backup-jobs.md#topic-1.4) |
| GFS media pool | Media pool للـ Tape بخمس مجموعات تدوير | [L1.1](L1-legacy-vmce-topics.md#legacy-tape) |
| Global cache | ذاكرة الكتل في الـ WAN Accelerator الهدف | [L1.2](L1-legacy-vmce-topics.md#legacy-wan-acceleration) |
| Guest interaction proxy | ينشر عملية الـ Runtime داخل الـ Guests | [1.2](01-strategy-and-components.md#topic-1.2) |
| Guest OS file restore | استعادة ملفات من داخل الـ Guest | [1.12](05-recovery-and-plugins.md#topic-1.12) |

<a id="gl-hi"></a>
### H–I

| المصطلح | الشرح | القسم |
|---|---|---|
| Hardened repository | Repository على Linux بملفات Immutable ودون كلمات مرور محفوظة | [1.9](04-resilience-and-security.md#topic-1.9) |
| Health check | فحص دوري لسلامة كتل الـ Backup | [1.4](02-backup-jobs.md#topic-1.4) |
| Helper appliance / Helper host | مكون مؤقت أو Linux مُدار لتركيب أنظمة ملفات Linux عند الاستعادة | [1.12](05-recovery-and-plugins.md#topic-1.12) |
| High Availability cluster | عقدتان للـ Backup Server على الجهاز البرمجي (Primary وSecondary) | [1.2](01-strategy-and-components.md#topic-1.2) |
| Host Management | واجهة إدارة نظام الجهاز البرمجي على المنفذ 10443 | [1.3](01-strategy-and-components.md#topic-1.3) |
| Hot-add (Virtual appliance) | وضع نقل في vSphere يركب الأقراص على Proxy افتراضي | [1.2](01-strategy-and-components.md#topic-1.2) |
| Immediate copy | وضع Backup Copy ينسخ كل نقطة فور ظهورها | [1.4](02-backup-jobs.md#topic-1.4) |
| Immutability | منع تعديل النسخة أو حذفها حتى موعد محدد | [1.9](04-resilience-and-security.md#topic-1.9) |
| Incident API | واجهة REST لاستقبال أحداث الأمن من أنظمة خارجية | [1.11](04-resilience-and-security.md#topic-1.11) |
| Incident API Operator | دور لطلبات REST الخاصة بأحداث الـ Malware فقط | [1.10](04-resilience-and-security.md#topic-1.10) |
| Infected | حالة نقطة أو Workload بعد كشف بالتوقيعات أو YARA | [1.11](04-resilience-and-security.md#topic-1.11) |
| Inline entropy analysis | تحليل الكتل أثناء الـ Backup لكشف التشفير ورسائل الفدية | [1.11](04-resilience-and-security.md#topic-1.11) |
| Insider protection | احتفاظ مزود Cloud Connect بالـ Backups المحذوفة لعدد أيام | [L1.3](L1-legacy-vmce-topics.md#legacy-cloud-connect) |
| Instant disk recovery | نشر قرص من الـ Backup لـ VM قائمة | [1.12](05-recovery-and-plugins.md#topic-1.12) |
| Instant file share recovery | نشر حالة مشاركة من الـ Backup فوراً | [1.6](02-backup-jobs.md#topic-1.6) |
| Instant Recovery | تشغيل VM أو جهاز من الـ Backup خلال دقائق | [1.12](05-recovery-and-plugins.md#topic-1.12) |

<a id="gl-jm"></a>
### J–M

| المصطلح | الشرح | القسم |
|---|---|---|
| JeOS (Veeam JeOS) | نظام Linux مختصر مبني على Rocky Linux تحت الأجهزة البرمجية | [1.3](01-strategy-and-components.md#topic-1.3) |
| KMS keys | مفاتيح تشفير يديرها خادم KMS خارجي بدل كلمات المرور | [1.10](04-resilience-and-security.md#topic-1.10) |
| Linked job | Backup Job تُختبر VMs منه في SureBackup | [1.9](04-resilience-and-security.md#topic-1.9) |
| Long-term restore point | نقطة CDP دورية قد تكون متسقة مع التطبيقات | [1.7](03-replication-and-cdp.md#topic-1.7) |
| Malware detection event | حدث يسجل كشف نشاط مشبوه أو إصابة | [1.11](04-resilience-and-security.md#topic-1.11) |
| Masquerade network | عناوين بديلة للوصول إلى الـ VMs المعزولة في الـ Virtual lab | [1.9](04-resilience-and-security.md#topic-1.9) |
| Media pool / Media vault | مجموعة شرائط بإعدادات واحدة / تنظيم الشرائط خارج الجهاز | [L1.1](L1-legacy-vmce-topics.md#legacy-tape) |
| MFA | مصادقة متعددة العوامل لمستخدمي الـ Console والويب | [1.10](04-resilience-and-security.md#topic-1.10) |
| Migrate to production | إنهاء Instant Recovery بنقل الأقراص إلى Storage الإنتاج | [1.12](05-recovery-and-plugins.md#topic-1.12) |
| Migration Tool | أداة نقل Backup Server من Windows إلى الجهاز البرمجي | [1.3](01-strategy-and-components.md#topic-1.3) |
| Mount server | يركب نقاط الاستعادة للاستعادة والـ Instant Recovery | [1.2](01-strategy-and-components.md#topic-1.2) |

<a id="gl-np"></a>
### N–P

| المصطلح | الشرح | القسم |
|---|---|---|
| Network mapping | ربط بطاقات الـ Replica بشبكة موقع التعافي | [1.7](03-replication-and-cdp.md#topic-1.7) |
| Nosnap agent | إصدار Veeam Agent for Linux بلا وحدة Kernel | [1.5](02-backup-jobs.md#topic-1.5) |
| Object Lock | ميزة S3 لمنع حذف الكائنات حتى موعد محدد | [1.9](04-resilience-and-security.md#topic-1.9) |
| Off-host / On-host proxy | قراءة Hyper-V من Server منفصل / من الـ Host نفسه | [1.2](01-strategy-and-components.md#topic-1.2) |
| Password loss protection | استرداد كلمات مرور التشفير عبر Enterprise Manager | [1.15](06-operations.md#topic-1.15) |
| Periodic copy | وضع Backup Copy ينسخ أحدث نقطة كل فترة | [1.4](02-backup-jobs.md#topic-1.4) |
| Permanent failover | جعل الـ Replica هي الإنتاج نهائياً | [1.7](03-replication-and-cdp.md#topic-1.7) |
| Planned failover | Failover مخطط بمزامنة أخيرة بلا فقد بيانات | [1.7](03-replication-and-cdp.md#topic-1.7) |
| Plug-in (Veeam Plug-in) | جسر بين أداة Backup قاعدة البيانات الأصلية ومخازن Veeam | [1.13](05-recovery-and-plugins.md#topic-1.13) |
| Portal Administrator / Portal User | أدوار Enterprise Manager | [1.15](06-operations.md#topic-1.15) |
| Protection group | حاوية حواسيب يكتشفها VBR وينشر عليها الـ Agents أو الـ Plug-ins | [1.5](02-backup-jobs.md#topic-1.5) |
| Proxy appliance | VM في الـ Virtual lab تفصل الإنتاج عن الشبكة المعزولة وتترجم العناوين | [1.9](04-resilience-and-security.md#topic-1.9) |

<a id="gl-qr"></a>
### Q–R

| المصطلح | الشرح | القسم |
|---|---|---|
| Quick Backup | Incremental عند الطلب لـ VM محمية بـ Job | [L1.5](L1-legacy-vmce-topics.md#legacy-veeamzip-quick-backup) |
| Quick rollback | استعادة الكتل المتغيرة فقط لـ VM موجودة | [1.12](05-recovery-and-plugins.md#topic-1.12) |
| RCT (Resilient Change Tracking) | تتبع الكتل المتغيرة في Hyper-V منذ 2016 | [1.4](02-backup-jobs.md#topic-1.4) |
| Re-IP | تغيير عناوين Windows guests عند الـ Failover | [1.7](03-replication-and-cdp.md#topic-1.7) |
| Recovery media | ISO قابل للإقلاع لـ Bare-metal recovery | [1.5](02-backup-jobs.md#topic-1.5) |
| Replica | VM جاهزة مطفأة في موقع آخر تُحدّث دورياً | [1.7](03-replication-and-cdp.md#topic-1.7) |
| Replica mapping / seeding | ربط الـ Job بـ VM موجودة / بناء الـ Replica من Backup منقول | [1.7](03-replication-and-cdp.md#topic-1.7) |
| Restore Operator | دور الاستعادة في VBR، ودور باسم مماثل في Enterprise Manager | [1.10](04-resilience-and-security.md#topic-1.10) |
| Restore scope | نطاق ما يستعيد منه دور في Enterprise Manager | [1.15](06-operations.md#topic-1.15) |
| Reverse incremental | سلسلة آخر نقطة فيها Full؛ لا تتوافق مع الـ Immutability وهي Deprecated في وثائق v13 | [1.4](02-backup-jobs.md#topic-1.4) |
| RPO / RTO | أقصى فقد مقبول للبيانات / أقصى زمن توقف مقبول | [1.1](01-strategy-and-components.md#topic-1.1) |

<a id="gl-s"></a>
### S

| المصطلح | الشرح | القسم |
|---|---|---|
| Scale-out Backup Repository (SOBR) | تجميع مخازن في طبقات Performance وCapacity وArchive | [1.2](01-strategy-and-components.md#topic-1.2) |
| Scan Backup | فحص نقاط الاستعادة بالتوقيعات أو YARA وإيجاد آخر نقطة نظيفة | [1.11](04-resilience-and-security.md#topic-1.11) |
| Secure Restore | فحص الـ Malware قبل الاستعادة | [1.11](04-resilience-and-security.md#topic-1.11) |
| Security & Compliance Analyzer | قائمة فحص أفضل الممارسات الأمنية المدمجة | [1.10](04-resilience-and-security.md#topic-1.10) |
| Security Administrator | دور يدير الاعتماد والمحلل ويوافق على Four-eyes | [1.10](04-resilience-and-security.md#topic-1.10) |
| Security Officer (`veeamso`) | حساب الجهاز البرمجي الذي يوافق على العمليات الحساسة | [1.3](01-strategy-and-components.md#topic-1.3) |
| Self-Service File Restore Portal | بوابة `/selfrestore` في EM لاستعادة ملفات الأجهزة ذاتياً | [1.15](06-operations.md#topic-1.15) |
| Short-term restore point | نقطة CDP Crash-consistent تُحفظ حتى 7 أيام | [1.7](03-replication-and-cdp.md#topic-1.7) |
| Single-use credentials | اعتماد يُستخدم مرة لنشر الـ Hardened repository ولا يُحفظ | [1.9](04-resilience-and-security.md#topic-1.9) |
| Storage optimization | حجم الكتلة في الـ Job (الافتراضي 1 MB) | [1.4](02-backup-jobs.md#topic-1.4) |
| SureBackup | التحقق الآلي من قابلية الاستعادة | [1.9](04-resilience-and-security.md#topic-1.9) |
| Suspicious | حالة سلوك مشبوه من التحليل غير المعتمد على التوقيعات | [1.11](04-resilience-and-security.md#topic-1.11) |
| Synthetic full | Full تُبنى من النقاط الموجودة دون قراءة المصدر | [1.4](02-backup-jobs.md#topic-1.4) |

<a id="gl-tz"></a>
### T–Z

| المصطلح | الشرح | القسم |
|---|---|---|
| Task | وحدة المعالجة: قرص افتراضي واحد في Backup الـ VMs | [1.2](01-strategy-and-components.md#topic-1.2) |
| Tape server | مكون ينقل البيانات إلى جهاز الـ Tape | [L1.1](L1-legacy-vmce-topics.md#legacy-tape) |
| Threat Center | لوحة الأمان في Veeam ONE | [1.14](06-operations.md#topic-1.14) |
| Time shift protection | إيقاف خدمات الجهاز البرمجي عند تغير مفاجئ في الوقت | [1.3](01-strategy-and-components.md#topic-1.3) |
| Universal CDP | CDP على مستوى نظام التشغيل لأنظمة Windows Server وLinux مدعومة إلى vSphere | [1.7](03-replication-and-cdp.md#topic-1.7) |
| Universal Storage API | إطار إضافات المصنعين للتكامل مع أنظمة التخزين | [L1.4](L1-legacy-vmce-topics.md#legacy-storage-snapshots) |
| Unstructured data | مشاركات الملفات ومخازن الكائنات | [1.6](02-backup-jobs.md#topic-1.6) |
| VAIO (vSphere APIs for I/O Filtering) | آلية التقاط الكتابات لـ CDP for vSphere | [1.7](03-replication-and-cdp.md#topic-1.7) |
| `.vbk` / `.vib` / `.vrb` / `.vbm` | Full / Incremental / Rollback / بيانات السلسلة الوصفية | [1.4](02-backup-jobs.md#topic-1.4) |
| Veeam Data Analyzer Service | الخدمة التي تدير كشف الـ Malware | [1.11](04-resilience-and-security.md#topic-1.11) |
| Veeam Explorers | أدوات استعادة عناصر التطبيقات | [1.12](05-recovery-and-plugins.md#topic-1.12) |
| Veeam Infrastructure Appliance (VIA) | جهاز Linux مدار لأدوار البنية أو Hardened repository | [1.3](01-strategy-and-components.md#topic-1.3) |
| Veeam ONE | منتج المراقبة والتقارير والإنذارات | [1.14](06-operations.md#topic-1.14) |
| Veeam Software Appliance (VSA) | جهاز Linux مدار يحمل الـ Backup Server | [1.3](01-strategy-and-components.md#topic-1.3) |
| Veeam Universal License (VUL) | ترخيص بالـ Instances قابل للنقل بين أنواع الـ Workloads | [1.5](02-backup-jobs.md#topic-1.5) |
| VeeamZIP | Full مستقلة فورية بلا Job | [L1.5](L1-legacy-vmce-topics.md#legacy-veeamzip-quick-backup) |
| Virtual lab | بيئة معزولة لتشغيل الـ VMs من الـ Backup في SureBackup | [1.9](04-resilience-and-security.md#topic-1.9) |
| VSS | خدمة Windows لتجميد التطبيقات وإنشاء نسخ متسقة | [1.4](02-backup-jobs.md#topic-1.4) |
| WAN accelerator | مكون يزيل تكرار البيانات عبر الـ WAN | [L1.2](L1-legacy-vmce-topics.md#legacy-wan-acceleration) |
| WORM | وسائط تُكتب مرة وتُقرأ مراراً | [L1.1](L1-legacy-vmce-topics.md#legacy-tape) |
| YARA | لغة قواعد لكشف أنماط في الملفات، تستخدم في Scan Backup وSecure Restore | [1.11](04-resilience-and-security.md#topic-1.11) |
| 3-2-1-1-0 | ثلاث نسخ، وسيطان، واحدة خارج الموقع، واحدة Offline أو Immutable، وصفر أخطاء | [1.1](01-strategy-and-components.md#topic-1.1) |
