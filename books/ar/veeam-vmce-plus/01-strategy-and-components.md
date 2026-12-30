## الفصل 1 — استراتيجية الحماية والمكونات والجهاز البرمجي (Strategy, components and the Software Appliance)

قبل أن تنشئ أول Backup Job في Veeam Backup & Replication (VBR) عليك أن تعرف لماذا تنسخ، وإلى أين، وما الذي يجعل النسخة قابلة للاستعادة يوم الكارثة. هذا الفصل هو الأساس الذي يُبنى عليه كل ما بعده. يبدأ بالموضوع 1.1 الذي يشرح استراتيجية Veeam في حماية البيانات: قاعدة 3-2-1-1-0، ومعنى RPO وRTO، والطبقات الثلاث للحماية (Backup ثم Replica ثم CDP)، وفكرة «المرونة في وجه الـ Ransomware» التي صارت محور المنتج منذ الإصدار v12. ثم ينتقل الموضوع 1.2 إلى تشريح المنتج: الـ Backup Server وقاعدة بيانات الإعدادات، والـ Backup Proxy، والـ Backup Repository، والـ Gateway Server، والـ Mount Server، والـ WAN Accelerator، والـ Tape Server، وكيف تتدفق البيانات بينها، وكيف تُحجَّم بمفهوم المهمة (Task). ويختم الموضوع 1.3 بأهم ما جاء به الإصدار v13: الجهاز البرمجي Veeam Software Appliance المبني على Linux، وأخوه Veeam Infrastructure Appliance، وحساب مسؤول الأمن (Security Officer)، وقفل البنية (Backup infrastructure lockdown)، والتحديثات والـ Support bundles.

الخط الأساسي التقني في الكتاب هو VBR v13 (صدر في 19 نوفمبر 2025، وخط الصيانة الحالي 13.x)، مع الإشارة إلى v12 حيث يختلف السلوك. وكل الأوامر مكتوبة بصيغة PowerShell الحقيقية من الوحدة `Veeam.Backup.PowerShell`، لكن مخرجاتها تمثيلية (Representative) ولم تُنفذ على نظام حي. العناوين في الأمثلة من النطاقات الخاصة، والـ Domain هو `corp.example.com`.

<a id="topic-1.1"></a>
### 1.1 استراتيجية Veeam في حماية البيانات (Articulate Veeam's data protection strategy)

#### الشرح

**لماذا نحتاج إلى استراتيجية لا إلى أداة؟** الـ Backup ليس هدفاً بحد ذاته؛ الهدف هو **الاستعادة (Recovery)** في الوقت المطلوب وبالقدر المقبول من فقد البيانات. لذلك تبدأ أي استراتيجية بسؤالين يطرحهما صاحب العمل لا مهندس النظم: كم من البيانات أستطيع أن أخسر؟ وكم من الوقت أستطيع أن أتوقف؟ الإجابة الأولى هي **هدف نقطة الاستعادة (Recovery Point Objective — RPO)**، وتقاس بالزمن: RPO قدره 24 ساعة يعني أن خسارة يوم كامل من البيانات مقبولة. والإجابة الثانية هي **هدف زمن الاستعادة (Recovery Time Objective — RTO)**: المدة القصوى بين وقوع العطل وعودة الخدمة. يحدد الـ RPO **تكرار** الحماية (Backup يومي، أو Replication كل 15 دقيقة، أو حماية مستمرة بالثواني)، ويحدد الـ RTO **طريقة** الاستعادة (استعادة كاملة تأخذ ساعات، أو Instant Recovery بالدقائق، أو Failover إلى Replica جاهزة).

**قاعدة 3-2-1 ثم 3-2-1-1-0.** القاعدة الكلاسيكية تطلب **ثلاث نسخ** من البيانات (الإنتاج ونسختين احتياطيتين)، على **نوعين مختلفين من الوسائط** (قرص محلي وObject Storage أو Tape مثلاً)، و**نسخة واحدة خارج الموقع (Off-site)**. ومع انتشار الـ Ransomware الذي يبحث عن الـ Backups ليحذفها قبل أن يشفر الإنتاج، أضافت Veeam رقمين: **1** لنسخة واحدة **غير متصلة أو معزولة (Offline / Air-gapped) أو غير قابلة للتعديل (Immutable)**، و**0** لـ **صفر أخطاء** بعد التحقق الآلي من قابلية الاستعادة (SureBackup). الرقم الأخير هو الأهم عملياً: نسخة لم تُختبر هي فرضية وليست نسخة.

**الطبقات الثلاث للحماية.** تقدم Veeam ثلاث تقنيات أساسية تختلف في الـ RPO والـ RTO والتكلفة، وتعمل معاً لا بدلاً من بعضها:

| الطبقة | ماذا تحفظ | RPO النموذجي | RTO النموذجي | ما لا تحميك منه وحدها |
|---|---|---|---|---|
| **Backup** (+ Backup Copy) | تاريخ طويل من نقاط الاستعادة في ملفات مضغوطة | ساعات إلى يوم | دقائق (Instant Recovery) إلى ساعات (استعادة كاملة) | — هي الأساس الذي لا غنى عنه |
| **Replica** (Snapshot-based Replication) | نسخة VM جاهزة للتشغيل في موقع آخر مع بضع نقاط استعادة | دقائق إلى ساعة | دقائق بأداء كامل | التاريخ الطويل والـ Immutability |
| **CDP** (Continuous Data Protection) | نسخة شبه لحظية مع سجل (Journal) قصير | ثوانٍ | دقائق | الفساد والتشفير يُنسخان أيضاً خلال ثوانٍ |

**المرونة في وجه الـ Ransomware (Ransomware resilience).** تقوم الاستراتيجية الحديثة في VBR على عدة أعمدة تتكرر في بقية الكتاب: **الـ Immutability** (Hardened Repository على Linux، أو Object Lock في S3، أو Tape معزول)؛ و**فصل الهوية** بحيث لا يستطيع مسؤول الـ Domain الإنتاجي الدخول إلى الـ Backup Server (Workgroup أو Domain إداري منفصل، والجهاز البرمجي في v13 يفرض ذلك تصميماً)؛ و**الـ MFA** و**موافقة الشخصين (Four-eyes authorization)** للعمليات الهدامة؛ و**كشف الـ Malware (Malware detection)** أثناء الـ Backup وبعده؛ و**الاستعادة الآمنة (Secure Restore)** التي تفحص النقطة قبل إعادتها للإنتاج؛ و**التحقق الآلي** بـ SureBackup. وتسمي Veeam هذا كله في تسويقها «Data Resilience»، والمهم للمهندس هو المضمون لا الاسم.

**خطة النسخ تُبنى من الأعمال إلى التقنية.** الخطوات العملية: (1) جرد الـ Workloads وتصنيفها حسب الأهمية (Tier 0 مثل AD وDNS، Tier 1 مثل قواعد البيانات الحرجة، Tier 2 للخدمات العادية)؛ (2) تحديد RPO وRTO ومدة الاحتفاظ (Retention) لكل فئة، ومنها متطلبات الامتثال مثل الاحتفاظ سبع سنوات؛ (3) اختيار التقنية لكل فئة؛ (4) تصميم الأهداف: Repository أساسي سريع قريب من الإنتاج للاستعادة اليومية، ونسخة ثانية Immutable وخارج الموقع؛ (5) كتابة خطة الاستعادة (Runbook) واختبارها دورياً وقياس الـ RTO الفعلي.

```mermaid
flowchart LR
    PROD["الإنتاج<br/>(النسخة 1)"] -- "Backup Job يومي" --> REPO1[("Repository أساسي<br/>XFS reflink — النسخة 2")]
    REPO1 -- "Backup Copy Job" --> HARD[("Hardened Repository<br/>Immutable 14 يوماً")]
    REPO1 -- "SOBR Capacity Tier — Copy" --> S3[("Object Storage خارج الموقع<br/>Object Lock — النسخة 3")]
    REPO1 -. "SureBackup يومي<br/>= الصفر" .-> VLAB["Virtual Lab"]
    PROD -- "Replication كل 30 دقيقة<br/>(Tier 1 فقط)" --> DR["VM Replica في موقع DR"]
```

**أين يقف Veeam ONE وVeeam Recovery Orchestrator؟** شهادة VMCE+ تتطلب أيضاً دورتي Veeam ONE (المراقبة والتقارير) وVeeam Recovery Orchestrator (تنسيق خطط التعافي واختبارها آلياً). هما طبقتان فوق VBR: Veeam ONE يقيس امتثالك للـ RPO وينبهك قبل أن تكتشف المشكلة يوم الاستعادة، وRecovery Orchestrator يحول خطة الـ DR الورقية إلى خطة قابلة للتنفيذ والاختبار والتوثيق. لا تنشر Veeam أهدافاً تفصيلية لهاتين الدورتين، فنذكرهما في هذا الكتاب حيث يلزم دون ادعاء تغطية رسمية لهما.

#### مثال عملي

شركة فيها 60 VM على Hyper-V وServer ملفات فعلي وقاعدة بيانات Oracle. بعد مقابلة أصحاب الخدمات خرجنا بالجدول التالي، ثم ترجمناه إلى Jobs:

| الفئة | الأمثلة | RPO | RTO | التقنية في VBR |
|---|---|---|---|---|
| Tier 0 | DC01 وDC02 وDNS | 24 ساعة | ساعة | Backup يومي مع Application-aware processing، وBackup Copy إلى Hardened Repository |
| Tier 1 | SQL01 وتطبيق المبيعات APP01 | 15 دقيقة | 30 دقيقة | Replication كل 30 دقيقة إلى موقع DR + Backup يومي مع Log backup كل 15 دقيقة |
| Tier 1 | ORA01 (Oracle) | 15 دقيقة | ساعتان | Veeam Plug-in for Oracle RMAN مع Archive log كل 15 دقيقة |
| Tier 2 | بقية الـ VMs والـ Server الفعلي FS-PHY01 | 24 ساعة | 8 ساعات | Backup يومي، وVeeam Agent للـ Server الفعلي، وFile Backup للمشاركات |

ثم نتحقق من القاعدة رقماً رقماً لـ SQL01: النسخة 1 في الإنتاج، والنسخة 2 في Repository الأساسي (قرص)، والنسخة 3 في Object Storage بعيد (وسيط ثانٍ وخارج الموقع)، والنسخة نفسها Immutable بـ Object Lock (الرقم 1 الثاني)، وSureBackup Job يقلع SQL01 كل ليلة في Virtual Lab ويختبر الـ Port 1433 (الصفر). ويمكن قراءة حالة الحماية بـ PowerShell:

```powershell
Connect-VBRServer -Server 'vbr01.corp.example.com' -Credential (Get-Credential)
# كل الـ Jobs ونوعها
# (تمثيلي؛ أسماء الخصائص تختلف بين الإصدارات، فافحصها أولاً بـ Get-Member)
Get-VBRJob | Select-Object Name, JobType
# آخر نتيجة لكل Job من سجل الجلسات
Get-VBRBackupSession | Sort-Object CreationTime -Descending |
    Select-Object -First 20 JobName, Result, CreationTime, EndTime
# عمر آخر نقطة استعادة لكل VM لقياس الـ RPO الفعلي
Get-VBRBackup | ForEach-Object { Get-VBRRestorePoint -Backup $_ |
    Sort-Object CreationTime -Descending | Select-Object -First 1 Name, CreationTime }
```

```text
Name            JobType       Target           LastResult      (representative)
----            -------       ------           ----------
BJ-TIER0-DC     Backup        REPO-XFS-01      Success
BCJ-TIER0-HARD  BackupSync    HARD-REPO-01     Success
RJ-TIER1-DR     Replica       —                Warning
```

#### الأخطاء الشائعة

- الاكتفاء بـ Replica أو CDP على أنها «Backup». الـ Replica تحفظ بضع نقاط فقط، وأي تشفير يصيب الإنتاج يُنسخ إليها، فلا بديل عن Backup بتاريخ طويل.
- وضع النسختين الاحتياطيتين على الـ Storage نفسه أو في الـ Domain الإداري نفسه؛ هذا يحقق الرقم 3 شكلاً ويخالف روحه.
- تحديد RPO وRTO من المهندس دون صاحب العمل، ثم اكتشاف يوم الكارثة أن التوقعات مختلفة تماماً.
- إهمال الرقم 0: لا SureBackup ولا اختبار استعادة دوري، فتظهر الـ Backups الفاسدة أو غير المتسقة يوم الحاجة.
- اعتبار الـ Immutability كافية وحدها، مع أن من يملك Root على الـ Repository أو وصولاً إلى الـ Hypervisor الذي يشغله يستطيع تجاوزها.

#### استكشاف الأعطال

- **الـ RPO الفعلي أكبر من المطلوب:** قارن وقت آخر نقطة ناجحة لكل Workload بوقت الآن (تقرير RPO في Veeam ONE أو الأمر أعلاه). الأسباب المعتادة: Job ينتهي بعد نافذته، أو Retry يفشل، أو VM جديدة خارج نطاق الـ Job لأنك أضفت VMs فردية بدل Container.
- **الـ RTO المقاس في الاختبار أطول من الهدف:** هل الاستعادة كاملة بدل Instant Recovery؟ هل الـ Repository بطيء (Deduplication appliance) فلا يصلح لـ Instant Recovery؟ هل تنتظر الخدمة DC وDNS لم يُستعادا بعد؟
- **النسخة خارج الموقع متأخرة:** راجع حالة Backup Copy Job أو Offload الـ Capacity Tier، والـ Bandwidth في الـ Link، وجدول نافذة النسخ.
- **أداة القياس:** لا تثق بالشعور؛ سجّل وقت إعلان العطل ووقت عودة الخدمة في كل اختبار، وقارنه بالهدف.

#### نقاط مهمة للامتحان

- قاعدة **3-2-1-1-0**: ثلاث نسخ، وسيطان، نسخة خارج الموقع، نسخة **Offline أو Air-gapped أو Immutable**، و**صفر أخطاء** بعد التحقق الآلي (SureBackup).
- **RPO** = أقصى فقد مقبول للبيانات (يتحكم فيه تكرار الحماية)، و**RTO** = أقصى زمن توقف مقبول (تتحكم فيه طريقة الاستعادة).
- الـ **Backup** للتاريخ الطويل، والـ **Replica** لـ RTO بالدقائق وRPO بالدقائق، والـ **CDP** لـ RPO بالثواني؛ والـ Replica والـ CDP لا تغنيان عن الـ Backup.
- عناصر المرونة في وجه الـ Ransomware: Immutability، وفصل الهوية عن الـ Domain الإنتاجي، وMFA وFour-eyes، وMalware detection، وSecure Restore، وSureBackup.
- Veeam ONE وVeeam Recovery Orchestrator جزء من متطلبات VMCE+ لكن أهدافهما التفصيلية غير منشورة علناً.

#### أسئلة مراجعة

1. ما الفرق بين RPO وRTO، وأي إعداد في VBR يؤثر في كل منهما؟
   <details><summary>الإجابة</summary>الـ RPO هو أقصى كمية بيانات يمكن فقدها مقاسة بالزمن، ويتحكم فيه تكرار الـ Backup أو الـ Replication أو استخدام CDP. الـ RTO هو أقصى زمن لعودة الخدمة، ويتحكم فيه نوع الاستعادة: Failover إلى Replica، أو Instant Recovery، أو استعادة كاملة للـ VM.</details>
2. شركة لديها Backup يومي على NAS في غرفة الـ Servers نفسها، ونسخة على قرص USB يأخذه المدير إلى البيت أسبوعياً. أي أرقام قاعدة 3-2-1-1-0 تتحقق وأيها لا؟
   <details><summary>الإجابة</summary>ثلاث نسخ (نعم)، ووسيطان (NAS وUSB: نعم)، ونسخة خارج الموقع (USB: نعم لكن بـ RPO أسبوعي)، ونسخة Offline (USB حين يكون مفصولاً: نعم جزئياً). الرقم 0 غير متحقق لأنه لا يوجد تحقق آلي من الاستعادة. والتصميم هش لأنه يعتمد على شخص.</details>
3. لماذا لا تكفي CDP بـ RPO عشر ثوانٍ لحماية قاعدة بيانات من الـ Ransomware؟
   <details><summary>الإجابة</summary>لأن CDP تنسخ كل عملية كتابة خلال ثوانٍ، فالتشفير يصل إلى الـ Replica أيضاً، والسجل قصير المدى محدود (حتى 7 أيام كحد أقصى للنقاط قصيرة المدى). المطلوب Backup بتاريخ أطول على Repository Immutable للعودة إلى نقطة نظيفة قبل بداية الهجوم.</details>
4. رتب هذه الطرق من الأسرع RTO إلى الأبطأ: استعادة VM كاملة، Failover إلى Replica، Instant Recovery.
   <details><summary>الإجابة</summary>Failover إلى Replica (الـ VM جاهزة على Storage الإنتاج في الموقع الآخر)، ثم Instant Recovery (دقائق لكن تعمل من ملف الـ Backup بأداء أقل حتى Migrate to production)، ثم الاستعادة الكاملة (ساعات حسب الحجم).</details>
5. ما الذي يعنيه «فصل الهوية» في استراتيجية Veeam، ولماذا هو جزء من حماية الـ Backup؟
   <details><summary>الإجابة</summary>ألا يكون الـ Backup Server وأدوار الـ Backup الحساسة أعضاء في الـ Domain الإنتاجي، أو أن يكونوا في Domain إداري منفصل بلا ثقة تسمح بالدخول. فإن اخترق المهاجم الـ Domain الإنتاجي لا يحصل تلقائياً على صلاحية حذف الـ Backups. والجهاز البرمجي في v13 لا يُضم إلى الـ Domain الإنتاجي تصميماً.</details>
6. أين يقع Veeam ONE في الاستراتيجية؟
   <details><summary>الإجابة</summary>في طبقة المراقبة والتقارير: يقيس الامتثال للـ RPO، ويكشف الـ VMs غير المحمية، ويرفع Alarms عن امتلاء الـ Repositories أو أحداث الـ Malware أو تغيّر إعدادات الـ Immutability، فيحوّل الاستراتيجية من وثيقة إلى حالة مقاسة يومياً.</details>

#### اللابات وبنك الأسئلة

- [Lab 05-03: DR Drill with Measured RPO and RTO](../../../veeam/05-replication-and-disaster-recovery/labs/vbr-lab-05-03-dr-drill-rpo-rto/README.md) — المستوى المتقدم.
- [Lab 05-02: Replication Basics and Protection Tiers](../../../veeam/05-replication-and-disaster-recovery/labs/vbr-lab-05-02-replication-basics-and-protection-tiers/README.md) — المستوى الأساسي.
- [Lab 02-02: Backup Chains, Fast Clone and a Measured 3-2-1-1-0 Baseline](../../../veeam/02-repositories-and-immutability/labs/vbr-lab-02-02-backup-chains-and-3-2-1-1-0-baseline/README.md) — المستوى الأساسي.
- [Lab 02-03: SOBR with an Object Lock Capacity Tier](../../../veeam/02-repositories-and-immutability/labs/vbr-lab-02-03-sobr-object-lock-capacity-tier/README.md) — المستوى المتوسط.
- الوحدات النظرية: [وحدة 02: Repositories and Immutability](../../../veeam/02-repositories-and-immutability/README.md) و[وحدة 05: Replication and DR](../../../veeam/05-replication-and-disaster-recovery/README.md).
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/veeam-vmce-plus/1.1.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).

<a id="topic-1.2"></a>
### 1.2 دور كل مكون أساسي في Veeam (Explain the role of each of Veeam's core components)

#### الشرح

VBR نظام موزّع: **عقل واحد** يخطط ويجدول ويحفظ الإعدادات، و**أيدٍ كثيرة** تنقل البيانات. أغلب مشكلات الأداء والأمان في الواقع مشكلات تصميم للمكونات، لا مشكلات في الـ Jobs نفسها.

**الـ Backup Server.** هو العقل: تعمل عليه خدمة `Veeam Backup Service` التي تشغّل الـ Scheduler ومدير الـ Jobs وفهرس الملفات (Catalog) وإدارة الـ License والـ REST API. في v13 يجمع **Reverse proxy** حركة الخدمات على **Primary service port** (الافتراضي TCP 443)، ويستمع الـ REST API عليه أيضاً، ويبقى TCP 9419 لـ Swagger وللتوافق مع الأدوات القديمة. لكل تثبيت Backup Server واحد، ويمكن توحيد عدة تثبيتات في Interface واحدة عبر Enterprise Manager. فقدان الـ Backup Server لا يعني فقدان الـ Backups؛ فهي في الـ Repositories، ويُستعاد الـ Server من **Configuration Backup**. في v13 يمكن أن يعمل على Windows Server أو على **Veeam Software Appliance** المبني على Linux (الموضوع 1.3)، ويمكن على الجهاز البرمجي بناء **High Availability cluster** من عقدتين (Primary للقراءة والكتابة وSecondary للقراءة فقط مع Switchover وFailover)، بشرط License Veeam Data Platform Premium.

**قاعدة بيانات الإعدادات (Configuration database).** تحفظ البنية والـ Jobs والـ Sessions وبيانات نقاط الاستعادة الوصفية، لا بيانات الـ Backup نفسها. منذ v12 صارت **PostgreSQL** الافتراضية في التثبيت الجديد، وما زال Microsoft SQL Server مدعوماً (غالباً في التثبيتات المرقّاة من إصدارات قديمة). وتُحمى بـ Configuration Backup مشفّر يُكتب إلى Repository غير قرص الـ Backup Server نفسه.

**الـ Console والـ Web UI.** الـ Backup & Replication Console هو Interface الإدارة الكلاسيكية، يتصل بالـ Backup Server في v13 على **TCP 443** (كان 9392 في v12 وما قبله، فانتبه للمراجع القديمة)، ويجب أن يطابق إصداره إصدار الـ Server. وأضاف v13 **Web UI** تغطي جزءاً متزايداً من المهام، وهي الطريقة الأساسية لإدارة الجهاز البرمجي.

**الـ Backup Proxy.** «اليد» التي تقرأ بيانات المصدر وتعالجها: تقرأ الكتل المتغيرة، وتضغطها، وتزيل التكرار، وتشفرها إن طُلب، ثم ترسلها إلى الـ Repository. على VMware يختار الـ Proxy **وضع النقل (Transport mode)**: Direct storage access (SAN أو NFS)، أو Virtual appliance (Hot-add)، أو Network (NBD/NBDSSL)، وفي الوضع التلقائي يتراجع بهذا الترتيب. وعلى Hyper-V يكون الـ Proxy إما **On-host** (الـ Host نفسه يقرأ؛ بسيط لكنه يحمّل الـ Host) أو **Off-host** (Server Windows منفصل يقرأ Snapshot عتادياً للـ CSV أو SMB3). وهناك أنواع أخرى: **General-purpose backup proxy** للـ Unstructured data والـ Plug-ins، و**CDP proxy** للحماية المستمرة.

**الـ Backup Repository.** مكان تخزين ملفات الـ Backup: Windows (ReFS مع Block cloning)، أو Linux (XFS مع reflink)، أو **Hardened Repository** (Linux بـ Immutability)، أو مشاركات SMB/NFS، أو أجهزة Deduplication، أو Object Storage. ويجمع **Scale-out Backup Repository (SOBR)** عدة Repositories في طبقات: Performance وCapacity (Object) وArchive. وهناك **Cache repository** لبيانات الـ Unstructured data الوصفية.

**مكونات مساعدة:**

| المكون | الدور | متى تحتاجه |
|---|---|---|
| **Gateway Server** | يشغّل الـ Data Mover نيابة عن Repository لا يستطيع تشغيله (SMB، NFS، Object Storage، Deduplication appliance) | دائماً مع هذه الأنواع؛ يُختار تلقائياً أو يدوياً |
| **Mount Server** | يركّب نقاط الاستعادة لاستعادة الملفات وللـ Instant Recovery | افتراضياً هو الـ Repository أو الـ Backup Server؛ ضعه قريباً من الـ Repository |
| **Guest interaction proxy** | ينشر عملية التشغيل المؤقتة (Runtime process) داخل الـ Windows guests للـ Application-aware processing والفهرسة | الفروع والـ DMZ حيث لا مسار مباشر من الـ Backup Server |
| **WAN Accelerator** | تخزين مؤقت عام وإزالة تكرار عبر الـ WAN لـ Backup Copy والـ Replication | Links بطيئة بين المواقع؛ يعمل زوجاً (مصدر وهدف) |
| **Tape Server** | ينقل البيانات بين المصدر وجهاز الـ Tape | أرشفة طويلة ونسخة Offline |
| **Enterprise Manager** | Web UI توحّد عدة Backup Servers، والاستعادة الذاتية، وإدارة مفاتيح التشفير | المؤسسات متعددة المواقع والتفويض |
| **Veeam Agents** | برامج على الأجهزة الفعلية والسحابية | Workloads لا تعمل كـ VM مدعومة |

**مفهوم المهمة (Task) والتحجيم.** يعالج VBR العمل في **مهام**: المهمة الواحدة في Backup الـ VM هي **قرص افتراضي واحد**. لكل Proxy وRepository حد أقصى للمهام المتزامنة (Max concurrent tasks)، وما يزيد عنه ينتظر في Queue (Resource scheduling). القاعدة العامة المستخدمة في مراجعات التصميم: نواة معالج واحدة وقرابة 2 GB RAM لكل مهمة متزامنة على الـ Proxy، مع التحقق من bp.veeam.com لإصدارك. والتحجيم يبدأ من نافذة الـ Backup: كمية التغيير اليومي ÷ النافذة = الإنتاجية المطلوبة، مع الانتباه إلى أن أول Full هو الأثقل دائماً.

```mermaid
flowchart LR
    CON["Console / Web UI"] -- "TCP 443" --> VBR
    subgraph MGMT["طبقة الإدارة"]
        VBR["Backup Server<br/>Scheduler — Catalog — REST على 443"]
        DB[("Configuration DB<br/>PostgreSQL / SQL")]
        VBR --- DB
    end
    SRC["Hyper-V / vSphere"] == "قراءة الكتل المتغيرة" ==> PX["Backup Proxy"]
    PX == "TCP 6162 / 2500-3300" ==> REPO[("Repository")]
    PX == "عبر" ==> GW["Gateway Server"] ==> S3[("SMB / NFS / Object")]
    REPO --- MNT["Mount Server"]
    VBR -. "تحكم 6160/6162" .-> PX
    VBR -. "تحكم" .-> REPO
```

**الـ Ports الأساسية (v13).** الـ Console والـ Web UI والـ Mount server والـ VIA إلى الـ Server على **443**، والـ REST API على 443 أيضاً (9419 لـ Swagger والتوافق)، وHost Management على **10443** في الأجهزة البرمجية فقط؛ نشر المكونات على Windows يحتاج 445 (و137/139 القديمين مع SMB 1.0 فقط) ونطاق RPC؛ خدمة Installer على 6160 والـ Data Mover على **6162**، ويُستخدم النطاق **2500–3300** بديلاً (Failover) إن لم يتوفر 6162 وقنواتٍ لنقل البيانات؛ وLinux يحتاج SSH 22 أثناء النشر (لا يلزم مع VIA المقترن بالشهادة) ثم 6162. القائمة الكاملة في صفحة **Used Ports** لإصدارك في Help Center، وهي المرجع لقواعد الـ Firewall.

#### مثال عملي

بيئة فيها 80 VM بإجمالي 160 قرصاً، والتغيير اليومي 600 GB، ونافذة الـ Backup ست ساعات. نحسب: 600 000 MB ÷ 21 600 ثانية ≈ 28 MB/s متوسطاً، وهو رقم صغير. لكن أول Full حجمه 12 TB: 12 000 000 MB ÷ 21 600 ≈ 555 MB/s، وهو ما يحدد التصميم. نختار Proxy بـ 8 مهام متزامنة (8 أنوية و16 GB RAM تقريباً) على كل Host من الـ Hosts الثلاثة (On-host)، وRepository بـ 24 مهمة، ونجدول أول Full في عطلة نهاية الأسبوع.

```powershell
# قائمة المكونات المسجلة ونوع كل منها
Get-VBRServer | Select-Object Name, Type | Sort-Object Type
# المخازن المسجلة (حد المهام يُقرأ من خصائص الـ Repository → Load control في الـ Console)
Get-VBRBackupRepository | Select-Object Name, Type
# لمعرفة الخصائص المتاحة في إصدارك:
# Get-VBRBackupRepository | Select-Object -First 1 | Get-Member -MemberType Property
# فحص المنافذ من الـ Backup Server إلى Host جديد قبل إضافته
'6160','6162','445' | ForEach-Object { Test-NetConnection hv01.corp.example.com -Port $_ |
    Select-Object RemotePort, TcpTestSucceeded }
```

```text
RemotePort TcpTestSucceeded     (representative)
---------- ----------------
6160       True
6162       True
445        True
```

#### الأخطاء الشائعة

- وضع كل الأدوار على الـ Backup Server في بيئة إنتاج متوسطة، فيصبح نقطة فشل واحدة واختناقاً في الأداء.
- ترك **Default Backup Repository** على قرص النظام في الـ Backup Server واستخدامه للـ Jobs.
- Proxy بمهام أكثر من أنويته، أو Repository بمهام أقل من مجموع مهام الـ Proxies، فتبقى الـ Proxies تنتظر («Waiting for resources»).
- نسيان أن الـ Gateway Server يقرأ ويكتب كل بيانات الـ SMB Repository عبر الشبكة، ووضعه في موقع بعيد عن المشاركة.
- اختلاف إصدار الـ Console عن إصدار الـ Server بعد تحديث جزئي.

#### استكشاف الأعطال

- **Job عالق في Pending:** انظر في سجل الـ Session إلى «Waiting for backup infrastructure resources availability»؛ زد عدد المهام أو أضف Proxy أو وزع جداول الـ Jobs.
- **عنق الزجاجة (Bottleneck):** إحصائيات كل Session تعرض نسب Source وProxy وNetwork وTarget؛ النسبة الأعلى تحدد المكون البطيء. Source مرتفع يعني Storage الإنتاج أو وضع النقل، وTarget مرتفع يعني Repository بطيئاً.
- **فشل إضافة Server:** افحص DNS ثم الـ Ports 445/135/6160/6162 ثم الاعتماد (Credentials) وعضويته في Administrators المحلية وقيود UAC عن بعد.
- **السجلات:** على Windows في `%ProgramData%\Veeam\Backup`، وعلى Linux في `/var/log/VeeamBackup/`.

#### نقاط مهمة للامتحان

- الـ **Backup Server** يجدول ويدير ويحفظ الإعدادات؛ الـ **Proxy** يقرأ ويعالج؛ الـ **Repository** يخزّن؛ الـ **Gateway** يشغّل الـ Data Mover لمخازن لا تشغّله؛ الـ **Mount Server** يركّب النقاط للاستعادة.
- المهمة (Task) = **قرص افتراضي واحد** في Backup الـ VMs، والتحجيم يقوم على عدد المهام المتزامنة.
- **PostgreSQL** افتراضية منذ v12، وقاعدة الإعدادات لا تحمل بيانات الـ Backup.
- أوضاع النقل على VMware: **Direct storage access ثم Virtual appliance (Hot-add) ثم Network**؛ وعلى Hyper-V: **On-host** أو **Off-host**.
- الـ Ports في v13: **443** للـ Console والـ Web UI والـ REST API (و**9419** لـ Swagger والتوافق، و**9392** هو Port الـ Console في v12)، و**6160/6162** للخدمات، و**2500–3300** لنقل البيانات.

#### أسئلة مراجعة

1. أي مكون يضغط البيانات ويزيل تكرارها قبل إرسالها إلى الـ Repository؟
   <details><summary>الإجابة</summary>الـ Backup Proxy (الـ Data Mover في جهة المصدر). وعلى Hyper-V قد يكون هو الـ Host نفسه في وضع On-host.</details>
2. لماذا تحتاج SMB share مستخدمة كـ Repository إلى Gateway Server؟
   <details><summary>الإجابة</summary>لأن الـ NAS لا يستطيع تشغيل الـ Veeam Data Mover، فيشغّله Gateway Server (Windows أو Linux مُدار) يستقبل البيانات من الـ Proxy ويكتبها إلى المشاركة.</details>
3. Proxy مضبوط على 4 مهام، وJob فيه 10 VMs لكل منها قرصان. كم مهمة تعمل في البداية؟
   <details><summary>الإجابة</summary>أربع فقط (أربعة أقراص)، والستة عشر الباقية تنتظر في الـ Queue حتى تتحرر مهام، بشرط أن يكون لدى الـ Repository مهام كافية أيضاً.</details>
4. فُقد الـ Backup Server تماماً. هل فُقدت الـ Backups؟ وكيف تعود؟
   <details><summary>الإجابة</summary>لا؛ الـ Backups في الـ Repositories. تُنشئ Backup Server جديداً بالإصدار نفسه أو أحدث وتستعيد Configuration Backup (مشفراً ليحمل كلمات المرور)، أو في أسوأ الأحوال تضيف الـ Repositories وتعمل Rescan وImport للـ Backups.</details>
5. في إحصائيات Backup Session ظهر: Source 12% وProxy 20% وNetwork 15% وTarget 91%. أين المشكلة؟
   <details><summary>الإجابة</summary>في الـ Target، أي الـ Repository أو الـ Storage خلفه: قرص بطيء، أو جهاز Deduplication، أو Gateway مزدحم. الحل في تحسين الـ Repository لا في إضافة Proxies.</details>
6. ما شرط بناء High Availability cluster للـ Backup Server في v13؟
   <details><summary>الإجابة</summary>أن يكون الـ Backup Server على Veeam Software Appliance (عقدتان)، وLicense Veeam Data Platform Premium، وإعداد DNS صحيح ولواحق DNS متطابقة، وألا تُستخدم الـ Local repository على الـ Server ضمن الـ Cluster.</details>

#### اللابات وبنك الأسئلة

- [Lab 01-01: Deploy a Veeam Backup Server and Register a Hyper-V Host with Least Privilege](../../../veeam/01-architecture-and-deployment/labs/vbr-lab-01-01-deploy-backup-server/README.md) — المستوى الأساسي.
- [Lab 01-02: Deploy the Veeam Software Appliance](../../../veeam/01-architecture-and-deployment/labs/vbr-lab-01-02-software-appliance-deployment/README.md) — المستوى الأساسي.
- [Lab 01-03: Operate the Veeam Appliances](../../../veeam/01-architecture-and-deployment/labs/vbr-lab-01-03-appliance-operations-and-support/README.md) — المستوى المتوسط.
- [Lab 01-04: Backup Server Loss Drill](../../../veeam/01-architecture-and-deployment/labs/vbr-lab-01-04-backup-server-loss-drill/README.md) — المستوى المتقدم.
- الوحدة النظرية: [وحدة 01: Architecture and Deployment](../../../veeam/01-architecture-and-deployment/README.md).
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/veeam-vmce-plus/1.2.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).

<a id="topic-1.3"></a>
### 1.3 إعداد Veeam Software Appliance وإدارته (Configure and manage the Veeam Software Appliance)

#### الشرح

**ما هو الجهاز البرمجي؟** قدّم الإصدار v13 طريقة جديدة لنشر الـ Backup Server: **Veeam Software Appliance (VSA)**، وهو جهاز مبني على Linux مقوّى مسبقاً (Pre-hardened) تدير Veeam نظام تشغيله وتحديثاته. النظام اسمه **Veeam JeOS** (Just enough OS) مبني على Rocky Linux، ولا تحصل فيه على Root shell مفتوح في التشغيل العادي. الفكرة: الـ Backup Server هو الهدف الأول للمهاجم، فإذا أزلنا Windows والـ Domain والـ Shell المفتوح من المعادلة يصغر سطح الهجوم كثيراً، ولا يعود فريق Windows مسؤولاً عن ترقيع Server النسخ.

**جهازان لا جهاز واحد:**

| الجهاز | الأدوار | الصيغ |
|---|---|---|
| **Veeam Software Appliance** | الـ Backup Server مع قاعدة الإعدادات والـ Web UI، واختيارياً Enterprise Manager | ISO (تختار *Veeam Backup & Replication* عند الإقلاع)، وصيغ جاهزة للـ Hypervisors (OVA لـ vSphere وVHDX لـ Hyper-V) |
| **Veeam Infrastructure Appliance (VIA)** | أدوار البنية المدارة: Infrastructure server (Proxy، CDP proxy، Mount، Gateway، WAN Accelerator، Cache repository)، أو مع iSCSI/FC/NVMe-oF، أو **Hardened Repository** | ISO بتخطيط Standard متعدد الأقراص أو Single-disk؛ يتطلب UEFI Secure Boot |

**التحجيم والنشر.** بحسب Help Center للإصدار v13: الحد الأدنى للـ VSA ثمانية vCPU و16 GB RAM (وستة vCPU مقبولة حتى خمسة Workloads)، وقرصان لا يقل كل منهما عن 240 GB (للنظام والبيانات). بعد الإقلاع من الـ ISO يجري التثبيت، ثم **الإعداد الأولي (Initial configuration)** إما في **Interface نصية (TUI)** على Console الجهاز، أو في **Web UI** تتطلب عنواناً من DHCP. في الإعداد الأولي تحدد: اسم الـ Host، والشبكة (عنوان ثابت وDNS وGateway)، وServer الوقت NTP (الافتراضي `time.nist.gov` فغيّره إلى خادمك الداخلي)، وكلمات مرور الحسابات المدمجة، و**الـ MFA الإلزامية** لحسابات الويب.

**الإدارة اليومية: Host Management.** إدارة نظام الجهاز تتم من **Host Management**، وهي Web UI على الـ Port **10443**، إضافة إلى الـ TUI. فيها الشبكة والوقت والتحديثات والسجلات والخدمات والشهادات. والحسابات المدمجة:

| الحساب | الدور |
|---|---|
| `veeamadmin` | **Host Administrator**: الشبكة والوقت والتحديثات والسجلات والخدمات |
| `veeamso` | **Security Officer**: يوافق على الطلبات الحساسة، يدخل من الويب فقط، كلمة مروره 15 حرفاً على الأقل مع MFA ورمز استرداد (Recovery token)، ويحدد عند أول دخول عبارة مرور Configuration Backup |

تُقفل الحسابات بعد ثلاث محاولات فاشلة. وإن تخطيت تعيين الـ Security Officer أثناء الإعداد فلا رجعة إلا بإعادة التثبيت؛ وهذا قرار تصميمي مهم.

**موافقات الـ Security Officer.** فكرة الجهاز أن المسؤول الإداري وحده لا يستطيع إضعاف الأمان. العمليات التي تحتاج موافقة الـ Security Officer تشمل: تفعيل SSH، وإيقاف خدمة، وRoot Session مؤقتة، وإعادة تعيين حساب مقفل، واستيراد ملفات إعداد، وتغيير عضوية الـ Domain، وإضافة Security Officer آخر، وإضافة Backup Server إلى High Availability cluster، والسماح بتثبيت مكونات التكامل (Integration components)، وتفعيل إدارة التخزين الشبكي (Network storage management)، وتعطيل **Backup infrastructure lockdown**، وتغيير شهادة Host Management، وإضافة شهادات موثوقة، ووضع FIPS، و**استعادة إعدادات الـ Backup Server** (ومنها الترحيل من Server Windows).

**قفل البنية (Backup infrastructure lockdown).** يفعّله الـ Host Administrator من *Host Management → Backup Infrastructure → Submit Request* فيسري **فوراً** دون انتظار موافقة، ويمنع إضافة Windows أو Linux managed servers جديدة إلى الـ Console. أما **إلغاؤه (Revoke)** فهو الذي يحتاج موافقة الـ Security Officer. لذلك أضف كل الـ Servers المطلوبة (ومنها Agents الـ Remote data collection) قبل التفعيل. السيناريو الذي يحمي منه: مهاجم سرق كلمة مرور مسؤول الـ Backup ويريد إضافة Server تحت سيطرته كـ Repository أو Proxy ليسحب البيانات أو يعبث بها.

**التحديثات والـ Support bundles والوقت.** التحديثات عبر **Veeam Updater** الذي يفحص المستودع الرسمي كل 12 ساعة ويتطلب License صالحاً، ويمكن تحديد نافذة لتطبيقها. والـ Support bundle من *Host Management → Logs and Services → Logs → Create support bundle*، أو من معالج *Export Logs* في الـ Console. وهناك **حماية من التغيّر المفاجئ في الوقت (Time shift protection)** توقف الخدمات إذا تغيّرت الساعة فجأة، لأن الـ Immutability والـ MFA مبنيان على الوقت؛ وإعادة ضبطها إجراء من الـ TUI.

**إضافة VIA وترحيل Windows.** تُضاف الـ VIA إلى الـ Backup Server بمصادقة الشهادات ورمز اقتران (Pairing code) يظهر في الـ TUI؛ والـ VIA بدور Hardened Repository تدعم Immutability من 7 إلى 9999 يوماً وXFS Fast Clone. أدوار غير مسموحة على VIA: Tape server وOff-host proxy وNDMP. أما الانتقال من Backup Server على Windows إلى الـ VSA فيتم بـ **Veeam Backup & Replication Migration Tool** (البناء نفسه، اتجاه واحد، وتتعطل الـ Jobs في المصدر) أو باستعادة Configuration Backup من *Host Management → Backup Infrastructure → Configuration Restore* بموافقة الـ Security Officer.

```mermaid
sequenceDiagram
    participant ADM as veeamadmin
    participant HM as Host Management :10443
    participant SO as veeamso (Security Officer)
    ADM->>HM: طلب تفعيل SSH لساعتين (دعم فني)
    HM-->>SO: طلب معلّق بانتظار الموافقة
    SO->>HM: دخول بكلمة المرور + MFA ثم Approve
    HM-->>ADM: SSH مفعّل مؤقتاً ويُسجَّل في السجل
    Note over HM: بعد انتهاء المدة يعود SSH معطلاً
```

#### مثال عملي

ننشر VSA باسم `vbr01` على Hyper-V: VM من الجيل الثاني بثمانية vCPU و16 GB RAM وقرصين بحجم 256 GB لكل منهما، مع Secure Boot بـ Template Microsoft UEFI Certificate Authority. نقلع من الـ ISO ونختار Veeam Backup & Replication، وبعد التثبيت نكمل الإعداد في الـ TUI: العنوان `10.0.100.40/24` والـ Gateway `10.0.100.1` والـ DNS `10.0.100.10`، وNTP `10.0.100.10`. ثم في الويب نعيّن كلمة مرور `veeamadmin` ونربط تطبيق المصادقة، ونعيّن `veeamso` بكلمة مرور طويلة ونحفظ رمز الاسترداد في خزنة غير متصلة. بعدها نتصل من Console على محطة إدارة ونتحقق:

```powershell
# من محطة الإدارة؛ الـ Console نفسه يطلب MFA عند الدخول
Test-NetConnection vbr01.corp.example.com -Port 443
Test-NetConnection vbr01.corp.example.com -Port 10443
Connect-VBRServer -Server 'vbr01.corp.example.com' -Credential (Get-Credential)
Get-VBRServer | Select-Object Name, Type
Get-VBRInstalledLicense | Select-Object Edition, Status, ExpirationDate
```

ثم نفعّل Backup infrastructure lockdown (يسري فوراً)، ونجرب إضافة Server Windows جديد فنرى الإضافة مرفوضة. وحين نحتاج فعلاً إلى Server جديد نضغط Revoke، فيبقى طلب الإلغاء معلّقاً حتى يوافق `veeamso`، ثم نضيف الـ Server ونعيد التفعيل. ونضبط نافذة التحديث ليلة الجمعة، ونوجّه Configuration Backup إلى Repository آخر غير القرص المحلي.

#### الأخطاء الشائعة

- تخطي تعيين الـ Security Officer «لتسريع» الإعداد، ثم اكتشاف أن ذلك لا يُعاد إلا بإعادة التثبيت.
- ترك NTP على الـ Server العام الافتراضي في شبكة لا تصل إلى الإنترنت، فتنحرف الساعة وتتأثر الـ MFA والـ Immutability وقد تتوقف الخدمات بفعل Time shift protection.
- حفظ رمز استرداد الـ Security Officer وكلمة مروره في المكان نفسه مع كلمة مرور `veeamadmin`، فيسقط مبدأ الفصل.
- محاولة تثبيت برامج إضافية أو Agents مراقبة على الجهاز كما على Linux عادي؛ النظام مدار من Veeam وهذا غير مدعوم.
- نسيان أن التحديثات تتطلب License صالحاً ووصولاً إلى المستودع الرسمي أو بديلاً معتمداً.

#### استكشاف الأعطال

- **لا تفتح الـ Web UI الأولية:** الإعداد عبر الويب يحتاج DHCP؛ في شبكة بلا DHCP استخدم الـ TUI.
- **حساب مقفل:** ثلاث محاولات فاشلة تقفل الحساب، وإعادة التعيين طلب يحتاج موافقة الـ Security Officer.
- **الخدمات متوقفة فجأة بعد تغيير وقت الـ Host:** Time shift protection؛ صحّح NTP ثم أعد الضبط من الـ TUI.
- **فشل إضافة Server جديد:** هل الـ Lockdown مفعّل؟ الإضافة مرفوضة ما دام القفل قائماً؛ اطلب الإلغاء (Revoke) وانتظر موافقة الـ Security Officer، ثم أعد التفعيل بعد الإضافة.
- **قبل فتح تذكرة دعم:** أنشئ Support bundle من Host Management، ودوّن البناء (Build) الحالي.

#### نقاط مهمة للامتحان

- الـ **VSA** يحمل الـ Backup Server (واختيارياً Enterprise Manager)، والـ **VIA** يحمل أدوار البنية أو Hardened Repository، وكلاهما على **Veeam JeOS** المبني على Rocky Linux.
- **Host Management** على الـ Port **10443**، والحسابان `veeamadmin` (Host Administrator) و`veeamso` (**Security Officer**).
- عمليات حساسة مثل تفعيل SSH وتعطيل **Backup infrastructure lockdown** واستعادة الإعدادات تحتاج **موافقة الـ Security Officer**.
- الـ **MFA** مفعّلة افتراضياً لحسابات الجهاز (على الـ VSA إن تُخطيت أثناء الإعداد يُطلب ضبطها عند أول دخول قبل الوصول إلى VBR)، والحساب يُقفل بعد **ثلاث** محاولات فاشلة.
- الترحيل من Windows إلى الجهاز: **Migration Tool** أو **Configuration Restore** بموافقة الـ Security Officer.

#### أسئلة مراجعة

1. ما الفرق بين Veeam Software Appliance وVeeam Infrastructure Appliance؟
   <details><summary>الإجابة</summary>الأول يحمل الـ Backup Server نفسه وقاعدة إعداداته وواجهته (واختيارياً Enterprise Manager). الثاني يحمل أدوار البنية مثل الـ Proxy والـ Gateway والـ Mount أو دور Hardened Repository، ويُقرن بالـ Backup Server بشهادة ورمز اقتران.</details>
2. مسؤول الـ Backup يريد تفعيل SSH لمهندس الدعم. ماذا يحدث؟
   <details><summary>الإجابة</summary>يرسل طلباً من Host Management، فيبقى معلقاً حتى يدخل الـ Security Officer من الـ Web UI بكلمة مروره والـ MFA ويوافق. لا يستطيع `veeamadmin` تفعيله وحده.</details>
3. ما الهجوم الذي يمنعه Backup infrastructure lockdown؟
   <details><summary>الإجابة</summary>إضافة Managed servers جديدة (Windows أو Linux) بواسطة شخص يملك صلاحية مسؤول الـ Backup، مثل مهاجم سرق كلمة المرور ويريد إضافة Repository أو Proxy تحت سيطرته. مع القفل تُرفض الإضافة، ولا يُرفع القفل إلا بطلب Revoke يوافق عليه الـ Security Officer؛ أما تفعيله فيتم فوراً بلا موافقة.</details>
4. لماذا يهتم الجهاز بالتغيّرات المفاجئة في الوقت إلى حد إيقاف الخدمات؟
   <details><summary>الإجابة</summary>لأن الـ Immutability (مدة عدم القابلية للتعديل) ورموز الـ MFA تعتمد على الوقت؛ فتغيير متعمد للساعة قد يُستخدم لإنهاء فترة الـ Immutability مبكراً أو للتلاعب بالمصادقة.</details>
5. لديك Backup Server على Windows بإصدار v13 وتريد الانتقال إلى الـ VSA. ما الطريقتان؟
   <details><summary>الإجابة</summary>أداة Veeam Backup & Replication Migration Tool (البناء نفسه، اتجاه واحد، وتُعطَّل الـ Jobs في المصدر)، أو Configuration Backup مشفر من v13 يُستعاد في Host Management (Backup Infrastructure → Configuration Restore) بموافقة الـ Security Officer.</details>
6. ما الحد الأدنى الموثق لموارد الـ VSA؟
   <details><summary>الإجابة</summary>ثمانية vCPU و16 GB RAM (وستة vCPU مقبولة حتى خمسة Workloads)، وقرصان لا يقل كل منهما عن 240 GB. تحقق دائماً من صفحة System Requirements لبنائك.</details>

#### اللابات وبنك الأسئلة

- [Lab 01-02: Deploy the Veeam Software Appliance and Complete Its Initial Configuration](../../../veeam/01-architecture-and-deployment/labs/vbr-lab-01-02-software-appliance-deployment/README.md) — المستوى الأساسي.
- [Lab 01-03: Operate the Veeam Appliances — Lockdown, Updates and Support Bundles](../../../veeam/01-architecture-and-deployment/labs/vbr-lab-01-03-appliance-operations-and-support/README.md) — المستوى المتوسط.
- [Lab 01-04: Backup Server Loss Drill](../../../veeam/01-architecture-and-deployment/labs/vbr-lab-01-04-backup-server-loss-drill/README.md) — المستوى المتقدم.
- الوحدة النظرية: [وحدة 01: Architecture and Deployment](../../../veeam/01-architecture-and-deployment/README.md) (القسم 3a).
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/veeam-vmce-plus/1.3.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).
