## الفصل 3 — النسخ المتماثل والحماية المستمرة (Replication and continuous data protection)

الـ Backup يجيب عن سؤال «هل أستطيع استعادة بياناتي؟»، أما هذا الفصل فيجيب عن سؤال أصعب: «كم دقيقة تحتاج الخدمة لتعود إذا احترق مركز البيانات كله؟». الموضوع 1.7 يشرح قدرات الـ Replication في Veeam: الـ Replication المبني على الـ Snapshots للـ VMs، والبذر (Seeding) وربط الـ Replica بـ VM موجودة (Mapping)، والنسخ من الـ Backup بدلاً من الإنتاج، وربط الشبكات وتغيير العناوين (Re-IP)، وحالات الـ Failover والـ Failback، وخطط التعافي (Failover plans)، ثم الحماية المستمرة CDP بنوعيها. والموضوع 1.8 هو موضوع القرار: متى تكفي الـ Backup، ومتى تحتاج Replica، ومتى تستحق الحماية المستمرة تكلفتها، وكيف تجمع بينها في تصميم واحد يحقق أهداف الأعمال.

البيئة المرجعية: موقع رئيسي `HQ` بالشبكة `10.0.100.0/24` وموقع تعافٍ `DR` بالشبكة `10.1.100.0/24`، والـ Hosts `HV01` و`HV02`، والـ Backup Server الذي يملك الـ Replication في موقع التعافي. المخرجات تمثيلية.

<a id="topic-1.7"></a>
### 1.7 قدرات Veeam في النسخ المتماثل (Describe Veeam's replication capabilities)

#### الشرح

**ما الـ Replica؟** نسخة كاملة من الـ VM على Host في موقع آخر، **مطفأة** وجاهزة للتشغيل، تُحدَّث دورياً. يقرأ الـ Replication Job الكتل المتغيرة تماماً كما يفعل الـ Backup Job (مستعيناً بـ RCT أو CBT)، ثم ينقلها عبر **Source proxy** إلى **Target proxy** في موقع التعافي الذي يكتبها في أقراص الـ Replica. والفارق الجوهري: البيانات لا تُخزن في ملفات Backup مضغوطة، بل في أقراص VM حقيقية على Storage الإنتاج في الموقع الآخر، فتعمل الـ Replica بأدائها الكامل فور تشغيلها.

**نقاط الاستعادة في الـ Replica.** تُحفظ كـ **Snapshots** على vSphere أو **Checkpoints** على Hyper-V للـ Replica نفسها، وعددها محدود بالإعداد *Restore points to keep*، لأن سلسلة طويلة من الـ Snapshots تضر بالأداء. لذلك الـ Replica تعطيك أياماً قليلة من التاريخ، لا شهوراً.

**تقليل حجم النقل الأول.** أول Replication ينقل الـ VM كاملة، وهو عبء على الـ WAN. يقدم VBR طريقتين: **Replica seeding** (تنقل Backup للـ VM إلى موقع التعافي على وسيط مادي أو مسبقاً، ثم يبني الـ Job الـ Replica منه وينقل الفرق فقط)، و**Replica mapping** (تربط الـ Job بـ VM موجودة مسبقاً في الموقع الآخر، مثل Replica قديمة أو استعادة سابقة). ويمكن تسريع الـ Links البطيئة بـ **WAN Accelerators**.

**النسخ من الـ Backup (Replica from backup).** يمكن أن يكون مصدر الـ Replication ملفات الـ Backup في Repository بدلاً من الـ VM الحية، فلا يضغط الـ Job على الإنتاج مرة ثانية، ويصبح الـ RPO للـ Replica مساوياً لـ RPO الـ Backup.

**الشبكة: Network mapping وRe-IP.** حين تعمل الـ Replica في الموقع الآخر يجب أن تتصل بالشبكة الصحيحة وأن يكون لها عنوان صالح هناك. **Network mapping** يربط بطاقة الـ Replica بالـ Virtual switch أو الـ Port group المقابل في الموقع الآخر. و**Re-IP rules** (للـ Guests بنظام Windows) تغير عنوان الـ Guest وقناعه وبوابته والـ Name Servers عند الـ Failover وفق قاعدة مثل: كل `10.0.100.*` يصبح `10.1.100.*` بالـ Gateway `10.1.100.1`. والبديل شبكة Layer 2 ممتدة بين الموقعين تحتفظ بالعناوين نفسها، وهي أسهل للـ Replication لكنها أصعب في التصميم وتوسّع نطاق الأعطال. وبعد الـ Re-IP يجب تحديث سجلات DNS أو خفض مدة الـ TTL مسبقاً.

**عمليات الـ Failover والـ Failback:**

| العملية | متى تستخدمها | ماذا يحدث |
|---|---|---|
| **Failover now** | كارثة غير مخططة | تُشغَّل الـ Replica من نقطة تختارها، وتذهب الكتابات إلى Snapshot أو Checkpoint جديد |
| **Planned failover** | نقل مخطط أو صيانة | مزامنة تزايدية، ثم إطفاء المصدر، ثم مزامنة أخيرة، ثم الـ Failover؛ بلا فقد بيانات |
| **Undo failover** | انتهى الاختبار أو تعافى الإنتاج | تُطفأ الـ Replica وتُهمل تغييراتها |
| **Failback to production** | العودة إلى الموقع الأصلي | تُنقل تغييرات الـ Replica إلى الـ VM الأصلية أو إلى VM مستعادة أو في مكان جديد، ثم يتحول المستخدمون إليها |
| **Commit failback** | تأكدت سلامة الإنتاج | تعود الـ Replica إلى حالة الجاهزية ويستأنف الـ Replication |
| **Permanent failover** | الموقع الأصلي لن يعود | تصبح الـ Replica هي الإنتاج، وتُحذف نقاطها وتخرج من الـ Job |

**خطط التعافي (Failover plans).** تجمع عدة Replicas وتشغلها **بترتيب** مع **فاصل زمني (Delay)** بين كل مجموعة، مع Scripts قبل الـ Failover وبعده: مثلاً DC وDNS أولاً، ثم انتظار 120 ثانية، ثم قاعدة البيانات، ثم 60 ثانية، ثم التطبيق والويب. وتشغيل الخطة ينفذ Failover لكل أعضائها، و*Undo* يعكسها كلها. ويجب أن يكون الـ Backup Server الذي يملك الـ Replication في **موقع التعافي** (أو أن يتوفر Server احتياطي هناك يُستعاد من Configuration Backup)، وإلا فلن يجد أحد زراً يضغطه حين يسقط الموقع الرئيسي.

**الحماية المستمرة (CDP).** بدلاً من Snapshots دورية، تلتقط CDP كل عملية كتابة وترسلها باستمرار، فتعطي **RPO بالثواني**. وفي v13 نوعان:

| | **CDP for VMware vSphere** | **Universal CDP** |
|---|---|---|
| ما يحميه | VMs على vSphere | Workloads متنوعة: افتراضية وفعلية وسحابية تعمل بـ Windows Server أو Linux مدعوم |
| آلية الالتقاط | **I/O filter** عبر vSphere APIs for I/O Filtering (VAIO) يُثبت على الـ Clusters من خلال vCenter، بلا Snapshots | **Veeam CDP Agent Service** و**Veeam CDP Volume Filter Driver** داخل نظام التشغيل |
| الهدف | Host أو Cluster في vSphere | Host أو Cluster في vSphere |
| أنظمة المصدر | لا يهم نظام الـ Guest | في الإصدار 13.0.1 أنظمة Windows Server 2016 إلى 2025 (64-bit) فقط؛ وتضيف وثائق v13 الأحدث (13.1 فما بعد) توزيعات Linux بنواة 5.10 فأحدث، مثل RHEL وRocky وAlma 9.x و10.x وUbuntu LTS، وغيرها تجريبية. راجع جدول الدعم لبنائك بالضبط |

المكونات: الـ Backup Server (تعمل عليه خدمة **Veeam CDP Coordinator Service**، وتوصي Veeam بوضعه في موقع الهدف)، و**CDP proxies** في جهتي المصدر والهدف، والـ Hosts. وتُعرّف الحماية بـ **CDP policy**: الـ RPO من **ثانيتين** كحد أدنى (والقيمة المثلى لا تقل عن 15 ثانية) إلى **60 دقيقة** كحد أقصى؛ ونقاط **قصيرة المدى** متسقة على مستوى الأعطال (Crash-consistent) تُحفظ في سجل لمدة أقصاها **168 ساعة (7 أيام)**؛ ونقاط **طويلة المدى** دورية يمكن أن تكون متسقة مع التطبيقات إن فُعّل الـ AAP. ولا توجد CDP على مستوى الـ Hypervisor لـ Hyper-V؛ أفضل RPO لـ VM على Hyper-V هو Replication متكرر بالدقائق، أو Universal CDP على مستوى نظام تشغيل الـ Guest إذا كان الهدف vSphere.

```mermaid
stateDiagram-v2
    [*] --> Ready: Replication Job يعمل
    Ready --> Failover: Failover now / Planned failover
    Failover --> Ready: Undo failover
    Failover --> Failback: Failback to production
    Failback --> Ready: Commit failback
    Failback --> Failover: Undo failback
    Failover --> Permanent: Permanent failover
    Permanent --> [*]
```

#### مثال عملي

نحمي `APP01` و`SQL01` و`DC01` من الموقع الرئيسي إلى `HV02` في موقع التعافي كل 30 دقيقة، مع Re-IP وخطة تعافٍ مرتبة.

```powershell
Connect-VBRServer -Server 'vbrdr01.corp.example.com' -Credential (Get-Credential)
$target = Get-VBRServer -Name 'hv02.corp.example.com'
$vms    = Find-VBRHvEntity -Name 'APP01','SQL01','DC01'
$job = Add-VBRHvReplicaJob -Name 'RJ-HQ-TO-DR' -Server $target -Path 'D:\Replicas' -Entity $vms -Suffix '_replica'
# الجدول وعدد النقاط وقواعد الـ Re-IP تُكمل في المعالج (Job Settings / Re-IP)
Get-VBRReplica | Select-Object Name, @{n='Points';e={(Get-VBRRestorePoint -Backup $_).Count}}
```

في المعالج: *Network* يربط `HQ-SW` بـ `DR-SW`؛ و*Re-IP* بالقاعدة `10.0.100.*` → `10.1.100.*` مع الـ Gateway `10.1.100.1` وDNS `10.1.100.10`؛ و*Restore points to keep* سبعة؛ والجدول كل 30 دقيقة. ثم خطة التعافي `FP-HQ`: المجموعة الأولى `DC01_replica` مع فاصل 120 ثانية، ثم `SQL01_replica` مع 60 ثانية، ثم `APP01_replica`.

```powershell
# في يوم الكارثة: تشغيل الخطة كاملة من موقع التعافي
$plan = Get-VBRFailoverPlan -Name 'FP-HQ'
Start-VBRFailoverPlan -FailoverPlan $plan -Wait
# أو Failover لـ VM واحدة من آخر نقطة
$rp = Get-VBRRestorePoint -Backup (Get-VBRReplica -Name 'RJ-HQ-TO-DR') -Name 'APP01' |
      Sort-Object CreationTime | Select-Object -Last 1
Start-VBRHvReplicaFailover -RestorePoint $rp -Reason 'HQ power loss'
```

```text
FP-HQ  DC01_replica   Failover  Success  00:02:10   (representative)
FP-HQ  SQL01_replica  Failover  Success  00:04:35
FP-HQ  APP01_replica  Failover  Success  00:06:02
```

#### الأخطاء الشائعة

- وضع الـ Backup Server الوحيد في الموقع الرئيسي؛ يسقط معه فلا يستطيع أحد تشغيل الـ Failover.
- نسيان الـ Re-IP أو Network mapping، فتعمل الـ Replicas بعناوين الموقع الرئيسي في شبكة لا تعرفها.
- اختبار الـ Failover على الشبكة الحقيقية لموقع التعافي، فتتعارض الـ Replica مع الإنتاج الذي ما زال يعمل (عنوان مكرر أو DC يغير بياناته).
- ترك الـ Replica في حالة Failover أياماً دون Failback أو Permanent failover، فتتراكم الـ Snapshots ويتوقف الـ Replication.
- الاعتقاد أن الـ Replica تغني عن الـ Backup: التشفير والحذف الخاطئ يُنسخان إليها.

#### استكشاف الأعطال

- **الـ Replica تعمل لكن المستخدمين لا يصلون:** تحقق من الـ Re-IP (هل الـ Guest يعمل بـ Windows ويُدار بحساب له صلاحية؟)، ومن الـ Network mapping، ومن سجلات DNS والـ TTL، ومن قواعد الـ Firewall في موقع التعافي.
- **أول Replication بطيء جداً عبر الـ WAN:** استخدم Seeding من Backup منقول، أو WAN Accelerators، أو Replica from backup في موقع التعافي.
- **فشل الـ Failback:** هل الـ VM الأصلية موجودة؟ إن لم تكن، فاختر Failback إلى VM مستعادة أو مكان جديد. وهل الاتصال بين الموقعين قائم؟
- **الخطة تشغّل التطبيق قبل قاعدة البيانات:** راجع ترتيب المجموعات والفواصل الزمنية، وأضف Script يتحقق من جاهزية الـ Port قبل الانتقال.
- **CDP يتجاوز الـ RPO:** الـ Bandwidth أقل من معدل الكتابة، أو الـ CDP proxies مثقلة؛ فعّل RPO reporting وراقب الإنذارات.

#### نقاط مهمة للامتحان

- نقاط الـ Replica هي **Snapshots** (vSphere) أو **Checkpoints** (Hyper-V)، وعددها محدود.
- **Seeding** و**Mapping** يقللان النقل الأول، و**Replica from backup** يأخذ المصدر من الـ Repository.
- **Network mapping** يربط الشبكات، و**Re-IP** يغير عناوين الـ Windows guests عند الـ Failover.
- العمليات: **Failover now**، و**Planned failover** (بلا فقد بيانات)، و**Undo failover**، و**Failback**، و**Commit failback**، و**Permanent failover**.
- الـ **CDP**: RPO من **ثانيتين** إلى **60 دقيقة** (الأمثل 15 ثانية فأكثر)، ونقاط قصيرة المدى **Crash-consistent** حتى **7 أيام**؛ و**CDP for vSphere** عبر **VAIO I/O filter**، و**Universal CDP** عبر Agent وFilter driver والهدف vSphere.

#### أسئلة مراجعة

1. ما الفرق بين Failover now وPlanned failover؟
   <details><summary>الإجابة</summary>Failover now للكوارث غير المخططة: تشغيل الـ Replica من آخر نقطة متاحة مع قبول فقد ما بعدها. Planned failover للنقل المخطط: يزامن التغييرات، ويطفئ المصدر، ويجري مزامنة أخيرة، ثم يشغل الـ Replica، فلا تُفقد بيانات.</details>
2. شبكة الموقع الرئيسي `10.0.100.0/24` وشبكة موقع التعافي `10.1.100.0/24`. ما الذي تحتاجه حتى تعمل الـ Replicas بعد الـ Failover؟
   <details><summary>الإجابة</summary>Network mapping إلى الـ Virtual switch الصحيح في موقع التعافي، وقاعدة Re-IP تحول `10.0.100.*` إلى `10.1.100.*` مع الـ Gateway وDNS Servers الجديدة، ثم تحديث سجلات DNS أو الاعتماد على التسجيل الديناميكي.</details>
3. لماذا يوصى بأن يكون الـ Backup Server المسؤول عن الـ Replication في موقع التعافي؟
   <details><summary>الإجابة</summary>لأنه هو من ينفذ الـ Failover وخطط التعافي؛ إن كان في الموقع الرئيسي وسقط معه فلن تستطيع تشغيل الـ Replicas بسهولة.</details>
4. متى تستخدم Permanent failover؟
   <details><summary>الإجابة</summary>حين يتقرر أن الموقع أو الـ VM الأصلية لن تعود (أو عند ترحيل دائم). تصبح الـ Replica هي الإنتاج وتُزال نقاط استعادتها وتخرج من الـ Job، فيجب إنشاء Backup لها فوراً.</details>
5. ما الحد الأدنى والأقصى للـ RPO في CDP policy، وما القيمة المثلى؟
   <details><summary>الإجابة</summary>الحد الأدنى ثانيتان والأقصى 60 دقيقة، والقيمة المثلى لا تقل عن 15 ثانية لتجنب الضغط على الـ Proxies عند كثرة الـ Workloads.</details>
6. هل يمكن حماية VM على Hyper-V بـ RPO بالثواني في v13؟
   <details><summary>الإجابة</summary>ليس بـ CDP على مستوى الـ Hypervisor؛ فـ CDP for vSphere خاص بـ vSphere. يمكن ذلك بـ Universal CDP على مستوى نظام تشغيل الـ Guest إذا كان مدعوماً وكان الهدف vSphere. وإن بقي الهدف Hyper-V فأفضل خيار هو Replication متكرر بالدقائق.</details>

#### اللابات وبنك الأسئلة

- [Lab 05-02: Replication Basics and Protection Tiers](../../../veeam/05-replication-and-disaster-recovery/labs/vbr-lab-05-02-replication-basics-and-protection-tiers/README.md) — المستوى الأساسي.
- [Lab 05-01: Two-Site Hyper-V Replication with Re-IP, Failover Plan, Failover and Failback](../../../veeam/05-replication-and-disaster-recovery/labs/vbr-lab-05-01-hyperv-replication-failover/README.md) — المستوى المتوسط.
- [Lab 05-03: DR Drill with Measured RPO and RTO](../../../veeam/05-replication-and-disaster-recovery/labs/vbr-lab-05-03-dr-drill-rpo-rto/README.md) — المستوى المتقدم.
- الوحدة النظرية: [وحدة 05: Replication and DR](../../../veeam/05-replication-and-disaster-recovery/README.md).
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/veeam-vmce-plus/1.7.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).

<a id="topic-1.8"></a>
### 1.8 اختيار الـ Backup أو الـ Replica أو الـ CDP لكل حالة (Determine appropriate use case for backups, replicas and continuous data protection)

#### الشرح

هذا موضوع قرار لا موضوع إعداد. سيعطيك الامتحان، والعمل الحقيقي قبله، سيناريو فيه أهداف ومخاطر وقيود، ويطلب منك اختيار التقنية الأنسب. والقاعدة الذهبية: **الـ Backup إلزامي دائماً**، والـ Replica والـ CDP طبقات **إضافية** فوقه حين تفرضها أهداف الـ RPO والـ RTO.

**ما الذي يميز كل تقنية؟**

| المعيار | **Backup** | **Replica** | **CDP** |
|---|---|---|---|
| RPO النموذجي | ساعات إلى يوم (أو دقائق لقواعد البيانات مع Log backup) | 15 دقيقة إلى ساعات | ثوانٍ |
| RTO النموذجي | دقائق بـ Instant Recovery (بأداء منخفض) أو ساعات بالاستعادة الكاملة | دقائق بأداء كامل | دقائق بأداء كامل |
| التاريخ | أسابيع وسنوات (GFS، أرشيف) | أيام قليلة | ساعات أو أيام (حتى 7 أيام قصيرة المدى) + نقاط طويلة المدى |
| الـ Immutability والعزل | نعم (Hardened، Object Lock، Tape) | لا | لا |
| الحماية من الـ Ransomware | الأساس | ضعيفة (التشفير يُنسخ) | ضعيفة (التشفير يُنسخ خلال ثوانٍ) |
| التكلفة | Storage رخيص مضغوط | موقع ثانٍ بموارد حوسبة وStorage إنتاجي | ذلك كله + عرض نطاق يكافئ معدل الكتابة + CDP proxies |
| المنصات | كل شيء تقريباً | VMs على vSphere وHyper-V وغيرها | vSphere، أو Universal CDP لأنظمة Windows Server وLinux مدعومة إلى vSphere |

**شجرة القرار العملية:**

1. هل تحتاج إلى استعادة من نقطة قبل أسابيع، أو إلى الامتثال، أو إلى حماية من الحذف والتشفير؟ نعم دائماً ← **Backup** مع نسخة Immutable.
2. هل الـ RTO المطلوب دقائق وبأداء كامل حتى لو سقط الموقع كله؟ ← أضف **Replica** في موقع ثانٍ. وإن كان الـ RTO دقائق لكن الأداء المنخفض مؤقتاً مقبول ولا يوجد موقع ثانٍ ← **Instant Recovery** من الـ Backup يكفي.
3. هل فقد دقائق من البيانات غير مقبول لأن كل ثانية معاملات مالية أو طلبات؟ ← **CDP** إن كانت المنصة مدعومة، أو حلول التكرار الأصلية للتطبيق (مثل Always On في SQL Server أو Data Guard في Oracle) مع Backup.
4. هل الـ Bandwidth يكفي؟ الـ CDP تحتاج عرض نطاق يكافئ معدل **الكتابة** المستمر، والـ Replica تحتاج عرض نطاق يكافئ **التغيير** في الفترة، والـ Backup Copy يمكن جدولته في الليل.

**مثال على المنطق:** قاعدة بيانات تنتج 20 MB/s كتابة في وقت الذروة. لـ CDP تحتاج Link يحمل قرابة 160 Mbit/s مستمرة قبل التحسينات (والـ CDP تزيل الكتل المكررة والصفرية وتضغط، فقد يقل الرقم)، وإلا يتراكم التأخر ويتجاوز الـ RPO. أما Replication كل 30 دقيقة فينقل التغيير الفعلي فقط (الكتل التي تغيرت ولو كُتبت مراراً)، وقد يكون أقل بكثير.

**مزيج نموذجي:** Tier 0 وTier 1 الحرجان ← Backup يومي + Backup Copy Immutable + Replica أو CDP. Tier 2 ← Backup + Backup Copy فقط، والاعتماد على Instant Recovery. البيانات غير المهيكلة ← File backup مع Archive. وكل هذا يُختبر بـ SureBackup وبتمارين تعافٍ دورية، ويمكن تنسيقه واختباره آلياً بـ Veeam Recovery Orchestrator.

```mermaid
flowchart TD
    A["Workload جديد"] --> B["Backup + نسخة Immutable<br/>(إلزامي دائماً)"]
    B --> C{"RTO دقائق بأداء كامل<br/>عند سقوط الموقع؟"}
    C -- "لا" --> IR["Instant Recovery يكفي"]
    C -- "نعم" --> D{"RPO بالثواني؟"}
    D -- "لا" --> REP["Replica كل 15-60 دقيقة"]
    D -- "نعم" --> E{"المنصة مدعومة<br/>وعرض النطاق كافٍ؟"}
    E -- "نعم" --> CDP["CDP policy"]
    E -- "لا" --> NAT["تكرار أصلي للتطبيق<br/>+ Replica"]
```

#### مثال عملي

ثلاثة أنظمة في شركة توزيع، والمطلوب قرار مكتوب لكل منها:

| النظام | المتطلب | القرار | السبب |
|---|---|---|---|
| ERP على vSphere (كتابة 8 MB/s) | RPO 30 ثانية، RTO 15 دقيقة | CDP policy بـ RPO 15 ثانية إلى موقع التعافي + Backup يومي + Backup Copy إلى Object Lock | RPO بالثواني على منصة مدعومة، والـ Link بسعة 1 Gbit/s كافٍ |
| موقع خدمة الـ Clients على Hyper-V | RPO 30 دقيقة، RTO 30 دقيقة | Replication كل 20 دقيقة + Backup يومي | لا CDP على مستوى الـ Hypervisor لـ Hyper-V، والـ Replica تحقق الهدف |
| Server الموارد البشرية | RPO 24 ساعة، RTO 8 ساعات | Backup يومي + Backup Copy Immutable، والاستعادة بـ Instant Recovery | لا يبرر تكلفة موقع ثانٍ |

ونسجل في وثيقة التصميم الـ RPO والـ RTO المقاسين في آخر تمرين، لا المأمولين فقط. ويمكن استخراج دليل الـ RPO الفعلي:

```powershell
# آخر جلسة ناجحة لكل Job (Backup وReplication) من سجل الجلسات
Get-VBRBackupSession | Where-Object { $_.Result -eq 'Success' } |
  Group-Object JobName | ForEach-Object {
    $_.Group | Sort-Object EndTime -Descending | Select-Object -First 1 JobName, EndTime }
# سياسات CDP؛ افحص الخصائص المتاحة في بنائك بـ Get-Member قبل اختيار أعمدة بعينها
Get-VBRCDPPolicy | Select-Object Name
```

#### الأخطاء الشائعة

- اختيار CDP لكل شيء «لأنه الأحدث»، ثم اكتشاف أن الـ Bandwidth والـ Proxies لا يكفيان وأن الـ RPO يُتجاوز باستمرار.
- إلغاء الـ Backup لأن «لدينا Replica»، فيصبح الـ Ransomware أو الحذف الخاطئ كارثة نهائية.
- الخلط بين Instant Recovery (تشغيل من الـ Backup بأداء أقل) والـ Replica (VM جاهزة بأداء كامل).
- تجاهل حلول التكرار الأصلية لقواعد البيانات حين تكون أنسب من حماية على مستوى الـ VM.
- عدم قياس الـ RTO في تمرين حقيقي، والاكتفاء بالرقم النظري.

#### استكشاف الأعطال

- **الـ RPO المحقق أسوأ من التصميم:** قارن معدل التغيير الفعلي بالـ Bandwidth، وراجع إحصائيات الـ Bottleneck، وراجع جدولة الـ Jobs المتزاحمة.
- **الـ RTO في التمرين ضعف الهدف:** حلل الخط الزمني: كم استغرق قرار إعلان الكارثة؟ كم استغرقت الـ VMs لتقلع؟ كم استغرق تحويل DNS؟ غالباً المشكلة في الإجراءات لا في التقنية.
- **CDP Policy في حالة Warning مستمرة:** فعّل RPO reporting بعتبات واقعية، وزد موارد الـ CDP proxies، أو ارفع الـ RPO.
- **تكلفة موقع التعافي مرتفعة:** انقل Tier 2 من Replica إلى Backup مع Instant Recovery، أو استخدم Replica from backup.

#### نقاط مهمة للامتحان

- **الـ Backup إلزامي** لكل Workload، والـ Replica والـ CDP **إضافات** لتحسين الـ RTO والـ RPO.
- الـ Replica تعطي **RTO بالدقائق وبأداء كامل** و**RPO بالدقائق**؛ والـ CDP تعطي **RPO بالثواني**.
- **Instant Recovery** يعطي RTO بالدقائق من الـ Backup بلا موقع ثانٍ، لكن بأداء الـ Repository حتى **Migrate to production**.
- الـ CDP تحتاج عرض نطاق يكافئ **معدل الكتابة** المستمر، وتعمل لـ **vSphere** (أو Universal CDP إلى vSphere).
- لا الـ Replica ولا الـ CDP تحمي وحدها من الـ Ransomware؛ الحماية في **Backup Immutable** مع تاريخ كافٍ.

#### أسئلة مراجعة

1. نظام حجوزات يتطلب RPO عشر ثوانٍ وRTO عشر دقائق ويعمل على vSphere. ماذا تختار؟
   <details><summary>الإجابة</summary>CDP policy إلى موقع التعافي بـ RPO مناسب (مع مراعاة أن الأمثل 15 ثانية فأكثر، فإن كان الهدف عشر ثوانٍ يجب التحقق من الحمل والـ Bandwidth)، مع Backup يومي ونسخة Immutable للتاريخ والحماية من الـ Ransomware.</details>
2. شركة صغيرة بلا موقع ثانٍ تريد RTO ساعة واحدة لـ 20 VM. هل تحتاج Replica؟
   <details><summary>الإجابة</summary>غالباً لا. Backup على Repository سريع مع Instant Recovery يعيد الـ VMs خلال دقائق بأداء مقبول مؤقتاً، ثم Migrate to production. الـ Replica تحتاج موقعاً وموارد إضافية.</details>
3. لماذا لا تحمي الـ Replica من الـ Ransomware رغم أنها في موقع آخر؟
   <details><summary>الإجابة</summary>لأن الـ Job ينسخ الكتل المشفرة إلى الـ Replica في الدورة التالية، ونقاط الـ Replica قليلة وقصيرة. إن اكتُشف الهجوم بعد أيام تكون كل نقاط الـ Replica ملوثة.</details>
4. معدل الكتابة لـ VM نحو 30 MB/s والـ Link بين الموقعين 100 Mbit/s. هل الـ CDP مناسبة؟
   <details><summary>الإجابة</summary>لا على الأغلب: 30 MB/s تعادل قرابة 240 Mbit/s، أي أكثر من ضعف سعة الـ Link قبل الضغط وإزالة التكرار، فسيتراكم التأخر ويتجاوز الـ RPO. البديل Replication دوري ينقل التغيير الفعلي، أو زيادة سعة الـ Link.</details>
5. متى تفضل التكرار الأصلي للتطبيق على CDP؟
   <details><summary>الإجابة</summary>حين يكون التطبيق يدعم تكراراً أصلياً متسقاً (مثل SQL Server Always On أو Oracle Data Guard) يعطي RPO أقرب إلى الصفر مع اتساق المعاملات، أو حين لا تدعم المنصة CDP؛ مع الإبقاء على Backup بـ Veeam للتاريخ.</details>
6. ما الذي يجعل نقاط CDP قصيرة المدى أقل من نقاط الـ Backup من ناحية الاتساق؟
   <details><summary>الإجابة</summary>أنها Crash-consistent، أي تشبه انقطاع التيار المفاجئ، بينما الـ Backup مع AAP متسق مع التطبيقات. ولذلك تتيح CDP نقاطاً طويلة المدى متسقة مع التطبيقات حين يُفعل الـ AAP.</details>

#### اللابات وبنك الأسئلة

- [Lab 05-02: Replication Basics and Protection Tiers — Choose Backup, Replica or CDP per Workload](../../../veeam/05-replication-and-disaster-recovery/labs/vbr-lab-05-02-replication-basics-and-protection-tiers/README.md) — المستوى الأساسي.
- [Lab 05-01: Two-Site Hyper-V Replication with Re-IP, Failover Plan, Failover and Failback](../../../veeam/05-replication-and-disaster-recovery/labs/vbr-lab-05-01-hyperv-replication-failover/README.md) — المستوى المتوسط.
- [Lab 05-03: DR Drill with Measured RPO and RTO and a Written CDP Decision](../../../veeam/05-replication-and-disaster-recovery/labs/vbr-lab-05-03-dr-drill-rpo-rto/README.md) — المستوى المتقدم.
- الوحدة النظرية: [وحدة 05: Replication and DR](../../../veeam/05-replication-and-disaster-recovery/README.md) (القسمان 1 و6).
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/veeam-vmce-plus/1.8.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).
