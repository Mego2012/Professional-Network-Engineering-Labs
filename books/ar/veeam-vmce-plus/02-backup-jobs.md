## الفصل 2 — مهام النسخ الاحتياطي (Backup jobs, agents and unstructured data)

هذا الفصل هو قلب العمل اليومي لمهندس Veeam: إنشاء الـ Jobs التي تحمي الـ Workloads، وضبطها بحيث تنتهي في نافذتها، وتكون متسقة مع التطبيقات، وتكتب سلاسل يمكن الاحتفاظ بها وفق الـ Policy. يبدأ بالموضوع 1.4 الذي يتناول الـ Backup Job للـ VMs والـ Backup Copy Job الذي يصنع النسخة الثانية في قاعدة 3-2-1، ويشرح سلاسل الـ Backup (Forward وReverse وForever forward) وGFS والـ Health check والتشفير. ثم الموضوع 1.5 عن حماية الـ Servers الفعلية وكل ما لا يعمل كـ VM بـ Veeam Agents: الـ Protection groups، والفرق بين Agent backup job وAgent backup policy، وأوضاع الـ Backup، والـ Recovery media. ويختم الموضوع 1.6 بالبيانات غير المهيكلة (Unstructured data): مشاركات SMB وNFS والـ File Servers والـ NAS، ومكونات الـ File Backup Job من General-purpose proxy وCache repository وArchive repository.

كل مثال مبني على البيئة المرجعية في Labs المسار: `VBR01` بعنوان `10.0.100.40`، والـ Host `HV01`، والـ Repository `REPO-XFS-01` على Linux، والـ Hardened Repository `HARD-REPO-01`، والـ Domain `corp.example.com`. والمخرجات تمثيلية.

<a id="topic-1.4"></a>
### 1.4 إعداد Backup Job وBackup Copy Job وفق سيناريو (Given a scenario, configure a backup job and backup copy job)

#### الشرح

**كيف يعمل Backup الـ VM على مستوى الصورة (Image-level).** حين يبدأ الـ Job: (1) إن كان **Application-aware processing (AAP)** مفعلاً ينشر VBR عملية مؤقتة داخل الـ Guest ويستدعي **VSS** لتجميد التطبيقات (SQL وExchange وAD) وتفريغ بياناتها إلى القرص؛ (2) يُنشأ **Checkpoint** على Hyper-V (Production checkpoint) أو **Snapshot** على vSphere؛ (3) يُذاب الـ VSS بعد ثوانٍ؛ (4) يقرأ الـ Proxy الكتل المتغيرة فقط مستعيناً بـ **RCT** على Hyper-V أو **CBT** على vSphere؛ (5) يضغط ويزيل التكرار ويشفر ويرسل إلى الـ Repository؛ (6) يُحذف الـ Checkpoint؛ (7) تُقتطع سجلات المعاملات (Logs) إن طُلب ذلك.

**خطوات المعالج المهمة:**

| الخطوة | ما تحدده | التوصية |
|---|---|---|
| **Virtual Machines** | الكائنات المحمية واستثناءاتها | أضف **Containers** (Host أو Cluster أو Folder أو Tag) لا VMs فردية، فتُحمى الـ VMs الجديدة تلقائياً؛ واستثنِ الأقراص التي لا تلزم |
| **Storage** | الـ Repository والـ Proxy والـ Retention | Retention بالأيام أو بعدد النقاط؛ و**GFS** للاحتفاظ الطويل |
| **Advanced → Backup** | طريقة السلسلة | Forward incremental مع **Synthetic full** أسبوعي، أو **Active full** دوري |
| **Advanced → Maintenance** | **Health check** و**Compact full** | Health check شهري يتحقق من سلامة الكتل ويصلح ما يمكن |
| **Advanced → Storage** | Inline deduplication، واستبعاد ملفات الـ Swap والكتل المحذوفة (BitLooker)، و**Compression** (الافتراضي Optimal)، و**Storage optimization** (حجم الكتلة؛ الافتراضي 1 MB)، و**Encryption** | لا تغيّر الافتراضيات بلا سبب؛ وتغيير حجم الكتلة لا يطبق إلا بعد Active full التالي |
| **Guest Processing** | AAP والاعتماد والفهرسة | حساب مخصص للـ Guests، وفهرسة الملفات فقط حيث تلزم |
| **Schedule** | الجدول والـ Retry ونافذة الـ Backup | Retry تلقائي (الافتراضي ثلاث مرات)، ونافذة تنهي الـ Job الطويل |

**سلاسل الـ Backup.** الملف `.vbk` Full، و`.vib` Incremental للأمام، و`.vrb` Rollback للخلف، و`.vbm` وصف السلسلة:

| الطريقة | المزايا | العيوب | مع الـ Immutability |
|---|---|---|---|
| **Forward incremental** + Synthetic full دوري | سريعة، والـ Synthetic full شبه مجاني مع **Fast Clone** (ReFS أو XFS reflink) | أكثر من Full على القرص (تخففه Fast Clone) | **مدعومة** |
| Forward incremental + **Active full** | Full مستقل جديد من المصدر | ضغط على الإنتاج والشبكة | مدعومة |
| **Forever forward incremental** | Full واحد فقط وأقل مساحة | دمج يومي (Merge) ثقيل | **غير مدعومة** |
| **Reverse incremental** (Deprecated في وثائق v13) | آخر نقطة دائماً Full | ثلاث عمليات I/O لكل كتلة متغيرة؛ بطيئة | **غير مدعومة** |

**GFS (Grandfather-Father-Son).** يعلّم Fulls مختارة بأنها أسبوعية أو شهرية أو سنوية ويحتفظ بها للمدة المحددة، مستقلة عن الـ Retention القصير. وتُنشأ نقاط GFS بشكل Synthetic، فلا تحتاج Active full إضافياً مع Fast Clone.

**Backup Copy Job.** يصنع نسخة ثانية **مستقلة** بـ Retention وGFS خاصين بها، وغالباً على Repository مختلف (Hardened أو Object Storage أو موقع آخر). وله وضعان:

| الوضع | السلوك | الاستخدام |
|---|---|---|
| **Immediate copy** (Mirroring) | ينسخ كل نقطة جديدة فور ظهورها في الـ Repository المصدر، ويمكنه نسخ Log backups | معظم النسخ خارج الموقع |
| **Periodic copy** (Pruning) | ينسخ أحدث نقطة مرة كل فترة | Links ضعيفة، أو أرشيف GFS فقط |

ويمكن أن يمر الـ Backup Copy عبر **WAN Accelerators** في الـ Links البطيئة. وهو نسخ لا نقل: السلسلة الأصلية تبقى. وبديله في بعض التصاميم هو الـ **Capacity Tier** في SOBR بوضع Copy، لكن الـ Backup Copy Job يتيح Retention مختلفاً وهدفاً من أي نوع.

**التشفير.** AES-256 على مستوى الـ Job (Storage → Advanced → Enable backup file encryption) بكلمة مرور أو بمفتاح من **KMS**، وتشفير حركة البيانات بين الـ Data Movers. ضياع كلمة المرور بلا آلية استرداد (Enterprise Manager أو KMS) يعني ضياع الـ Backup نهائياً.

```mermaid
flowchart LR
    VMS["Container: Cluster HV<br/>(كل الـ VMs)"] --> BJ["BJ-HV-DAILY<br/>Forward inc. + Synthetic full السبت<br/>Retention 14 يوماً"]
    BJ --> R1[("REPO-XFS-01<br/>Fast Clone")]
    R1 --> BCJ["BCJ-HV-HARD<br/>Immediate copy<br/>Retention 30 يوماً + GFS 4W/12M"]
    BCJ --> R2[("HARD-REPO-01<br/>Immutable 30 يوماً")]
```

#### مثال عملي

السيناريو: «احمِ كل الـ VMs في Cluster الـ Hyper-V يومياً الساعة 22:00 مع اتساق التطبيقات، واحتفظ بـ 14 يوماً محلياً، وانسخ كل نقطة فوراً إلى Hardened Repository بـ Retention 30 يوماً مع 4 أسبوعيات و12 شهرية، وكل النسخ مشفرة».

```powershell
Connect-VBRServer -Server 'vbr01.corp.example.com' -Credential (Get-Credential)
$repo    = Get-VBRBackupRepository -Name 'REPO-XFS-01'
$cluster = Find-VBRHvEntity -Name 'HVCLU01'
$job = Add-VBRHvBackupJob -Name 'BJ-HV-DAILY' -Entity $cluster -BackupRepository $repo
# كلمة مرور التشفير تُقرأ بأمان ولا تُكتب في النص
$pw  = Read-Host -AsSecureString -Prompt 'Encryption password'
$key = Add-VBREncryptionKey -Password $pw -Description 'BJ-HV-DAILY 2026'
Set-VBRJobAdvancedStorageOptions -Job $job -EnableEncryption $true -EncryptionKey $key
$sched = Set-VBRJobSchedule -Job $job -Daily -At '22:00'
Enable-VBRJobSchedule -Job $job
```

ثم ننشئ الـ Backup Copy Job من المعالج: Home → Backup Copy → Virtual machine، الوضع **Immediate copy**، المصدر `BJ-HV-DAILY`، الهدف `HARD-REPO-01`، Retention 30 يوماً، وGFS: Weekly 4 وMonthly 12، وتشفير بكلمة مرور مختلفة. ونتحقق:

```powershell
Get-VBRBackupCopyJob -Name 'BCJ-HV-HARD' | Format-List *   # راجع الوضع (Mode) والهدف في المخرجات
Get-VBRJob -Name 'BJ-HV-DAILY' | Get-VBRJobObject | Select-Object Name, Type
```

```text
Name : BCJ-HV-HARD          (representative)
Mode : Immediate
```

حساب المساحة التقريبي لـ VM حجمها 1 TB وتغيرها 5% يومياً مع ضغط 50%: الـ Full نحو 500 GB، وكل Incremental نحو 25 GB، فأربعة عشر يوماً مع Synthetic full أسبوعي على Fast Clone تستهلك قرابة 500 + 14 × 25 = 850 GB فعلياً (فالـ Synthetic full على Fast Clone لا يستهلك تقريباً مساحة جديدة)، بينما يضيف كل Synthetic full بلا Fast Clone نحو 500 GB كاملة، فيبلغ الاستهلاك 1.35 TB مع Full إضافي واحد ويزيد مع كل Full آخر يبقى في السلسلة.

#### الأخطاء الشائعة

- إضافة VMs فردية للـ Job، ثم إنشاء VM جديدة لا يحميها أحد.
- اختيار Forever forward أو Reverse incremental على Repository Immutable؛ لا يعمل لأن الملفات المقفلة لا تُدمج.
- جدولة عشرات الـ Jobs بـ «After this job» (Chaining)، فيؤخر فشل واحد كل ما بعده؛ الأفضل جداول زمنية مع Resource scheduling.
- Retention قصير جداً على الـ Backup Copy بحيث لا يغطي فترة اكتشاف الهجوم (غالباً أسابيع).
- تفعيل التشفير ونسيان حفظ كلمة المرور في خزنة، دون Enterprise Manager أو KMS.

#### استكشاف الأعطال

- **«Unable to create checkpoint» على Hyper-V:** تحقق من Integration Services والـ VSS داخل الـ Guest، ومن مساحة الـ CSV، ومن عدم وجود Checkpoint يتيم سابق.
- **الـ Job ينجح بتحذير عن AAP:** الاعتماد لا يملك صلاحية Administrators في الـ Guest، أو الـ Ports إلى الـ Guest مغلقة؛ استخدم **Guest interaction proxy** قريباً منه أو PowerShell Direct على Hyper-V حيث يدعم.
- **الـ Backup Copy في حالة «Idle» طويلاً:** في Immediate copy ينتظر نقاطاً جديدة من الـ Job المصدر؛ تأكد أن المصدر يعمل وأن الـ Job المصدر ضمن قائمته.
- **Health check وجد كتلاً تالفة:** يحاول الإصلاح في الـ Session التالية؛ افحص الـ Storage وفكر في Active full.
- **المساحة تمتلئ قبل حذف السلسلة القديمة:** طبيعي في Forward incremental: السلسلة تُحذف بعد أن تكتمل السلسلة الجديدة بعدد كافٍ من النقاط.

#### نقاط مهمة للامتحان

- **Forward incremental + Synthetic full** هو الخيار الموصى به مع Fast Clone، وهو المتوافق مع الـ **Immutability**؛ وForever forward وReverse incremental غير متوافقين معها.
- الـ Backup Copy له وضعان: **Immediate copy** (كل نقطة فوراً، ويمكنه نسخ Logs) و**Periodic copy** (أحدث نقطة كل فترة).
- الـ **GFS** يعلّم Fulls أسبوعية وشهرية وسنوية، والـ **Health check** يتحقق من سلامة الملفات.
- القيم الافتراضية: Compression **Optimal**، وStorage optimization **1 MB**، وتغيير حجم الكتلة يطبق بعد **Active full** التالي.
- أضف Containers لا VMs، واستخدم AAP لاتساق التطبيقات، والتشفير **AES-256**.

#### أسئلة مراجعة

1. ما الطريقة التي تختارها لـ Job يكتب إلى Hardened Repository، ولماذا؟
   <details><summary>الإجابة</summary>Forward incremental مع Synthetic full دوري (أو Active full). لأن الملفات Immutable لا يمكن دمجها أو تعديلها، فطرق Forever forward وReverse incremental التي تعدل الـ Full القائم غير مدعومة.</details>
2. لماذا يُفضّل Immediate copy لنسخة خارج الموقع؟
   <details><summary>الإجابة</summary>لأنه ينسخ كل نقطة فور إنشائها، فيقترب الـ RPO للنسخة الثانية من الـ RPO للنسخة الأولى، ويمكنه نسخ Log backups لقواعد البيانات. أما Periodic فينسخ أحدث نقطة فقط كل فترة.</details>
3. غيّرت Storage optimization من 1 MB إلى 4 MB لـ Job قائم. متى يُطبق التغيير؟
   <details><summary>الإجابة</summary>بعد أول Active full تالية؛ السلسلة القائمة تبقى بحجم الكتلة القديم.</details>
4. ما فائدة Fast Clone في الـ Synthetic full؟
   <details><summary>الإجابة</summary>بدل نسخ الكتل فعلياً لبناء Full جديد، يشير نظام الملفات (ReFS أو XFS reflink) إلى الكتل الموجودة، فيُبنى الـ Synthetic full بسرعة ويستهلك مساحة قليلة جداً.</details>
5. Job فيه 30 VM مضافة فردياً، وأنشأ فريق التطبيقات 3 VMs جديدة. ما المشكلة وكيف تمنعها؟
   <details><summary>الإجابة</summary>الـ VMs الجديدة غير محمية لأنها ليست في الـ Job. الحل إضافة Container (Cluster أو Host أو Folder أو Tag) مع استثناءات عند الحاجة، ومراقبة الـ VMs غير المحمية بتقرير في Veeam ONE.</details>
6. ما الذي يحدث إذا فُقدت كلمة مرور تشفير Job ولا يوجد Enterprise Manager ولا KMS؟
   <details><summary>الإجابة</summary>لا يمكن استعادة الـ Backups المشفرة بها؛ لا يوجد باب خلفي. ولهذا يُوصى بـ Password loss protection في Enterprise Manager أو بمفاتيح KMS، وبحفظ كلمات المرور في خزنة.</details>

#### اللابات وبنك الأسئلة

- [Lab 02-02: Backup Chains, Fast Clone and a Measured 3-2-1-1-0 Baseline](../../../veeam/02-repositories-and-immutability/labs/vbr-lab-02-02-backup-chains-and-3-2-1-1-0-baseline/README.md) — المستوى الأساسي.
- [Lab 03-02: Protect a Physical File Server — Agent and File Backup Job](../../../veeam/03-backup-jobs-and-agents/labs/vbr-lab-03-02-file-server-agent-and-file-share-backup/README.md) — المستوى الأساسي.
- [Lab 03-01: Hyper-V VM Backup with Application-Aware Processing, Veeam Agent and Backup Copy](../../../veeam/03-backup-jobs-and-agents/labs/vbr-lab-03-01-hyperv-and-agent-backup/README.md) — المستوى المتوسط.
- [Lab 03-03: Unstructured Data at Scale — Secondary Copy and Restore Measurements](../../../veeam/03-backup-jobs-and-agents/labs/vbr-lab-03-03-file-share-archive-copy-and-restore/README.md) — المستوى المتوسط.
- [Lab 03-06: Managed Veeam Plug-ins — Policy and Plug-in Backup Copy](../../../veeam/03-backup-jobs-and-agents/labs/vbr-lab-03-06-managed-plugin-policy-and-backup-copy/README.md) — المستوى المتوسط.
- [Lab 02-01: Hardened Linux Repository with XFS Reflink and Immutability](../../../veeam/02-repositories-and-immutability/labs/vbr-lab-02-01-hardened-linux-repository/README.md) — المستوى المتقدم.
- الوحدة النظرية: [وحدة 03: Backup Jobs and Agents](../../../veeam/03-backup-jobs-and-agents/README.md).
- بنك الأسئلة: [23 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/veeam-vmce-plus/1.4.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).

<a id="topic-1.5"></a>
### 1.5 حماية الـ Servers الفعلية بـ Veeam Agents (Protect physical servers with Veeam agents)

#### الشرح

**لماذا Agents؟** لا يعمل كل شيء كـ VM على Hypervisor مدعوم: Servers فعلية لقواعد البيانات، وFile Servers قديمة، وأجهزة محمولة للمديرين، وVMs في سحابة عامة أو على Hypervisor غير مدعوم مباشرة، وClusters فعلية. لهذه كلها تقدم Veeam **Agents** تعمل داخل نظام التشغيل: Veeam Agent for Microsoft Windows، وVeeam Agent for Linux (بإصدار بوحدة Kernel وإصدار **Nosnap** بلا وحدة Kernel)، وAgents لـ IBM AIX وOracle Solaris وMac. يستطيع الـ Agent العمل مستقلاً (Standalone) أو مُداراً من الـ Backup Server، والإدارة المركزية هي ما يعنينا في VMCE+.

**الـ Protection group.** Container من الحواسيب يكتشفها الـ Backup Server وينشر عليها الـ Agent ويحدّثه. أنواعها:

| النوع | الاستخدام |
|---|---|
| **Individual computers** | قائمة بأسماء DNS أو عناوين IP |
| **Microsoft Active Directory objects** | OU أو Group أو Cluster من AD؛ تُكتشف الأجهزة الجديدة تلقائياً |
| **Computers listed in a CSV file** | قوائم يولّدها نظام جرد خارجي |
| **Computers with pre-installed backup agents** | أجهزة لا يصل إليها الـ Backup Server لنشر الـ Agent (DMZ، أجهزة متنقلة)؛ يُثبّت الـ Agent بـ Package جاهزة يولّدها VBR |
| **Cloud machines** | VMs في سحابة عامة |

لكل Protection group جدول **Rescan** يكتشف الأجهزة الجديدة وينشر الـ Agent أو يحدثه تلقائياً، ويمكن نشر **CBT driver** على Windows Servers لتسريع الـ Incrementals.

**Job أم Policy؟** هذا أهم قرار في الموضوع:

| | **Agent backup job** (Managed by backup server) | **Agent backup policy** (Managed by agent) |
|---|---|---|
| من يبدأ الـ Backup | الـ Backup Server، مثل Job الـ VMs | الـ Agent نفسه وفق Policy دُفعت إليه |
| الأنسب لـ | **Servers** دائمة الاتصال و**Failover clusters** | **Workstations** والأجهزة المحمولة التي قد تكون غير متصلة، وأيضاً Servers |
| الاعتماد على الشبكة | الـ Server يجب أن يصل إلى الجهاز وقت الـ Job | الجهاز يعمل وحده ويرسل حين يتصل |
| الأهداف | Veeam Repository أو Cloud Connect | إضافة إلى ذلك: Shared folder أو Local storage أو Object storage حسب النوع |

**أوضاع الـ Backup.** **Entire computer** (كل الأقراص؛ يسمح بـ Bare-metal recovery وهو الموصى به للـ Servers)، و**Volume level** (أقراص محددة)، و**File level** (مجلدات وأنماط؛ أبطأ وأكبر في الفهرسة، ومناسب لبيانات المستخدم على الـ Workstations). ويدعم Agent Windows الـ **Application-aware processing** لـ SQL Server وExchange وSharePoint وOracle وAD، مع اقتطاع السجلات أو Log backup لـ SQL وOracle، كما في الـ VMs.

**الاستعادة.** من Backup الـ Agent يمكن: استعادة ملفات، أو أقراص (Volume restore)، أو **Bare-metal recovery** بالإقلاع من **Recovery media** (ISO قابل للإقلاع يحمل الـ Drivers)، أو **Instant Recovery** إلى Hyper-V أو vSphere، أو **Export as virtual disks**، أو الاستعادة إلى سحابة. أي أن Backup الـ Agent هو أيضاً طريق ترحيل من فعلي إلى افتراضي (P2V).

**اعتبارات التصميم.** قبل أن تنشر الـ Agents على مئات الأجهزة فكّر في أربعة أسئلة. أولاً: من أين تصل الأجهزة إلى الـ Repository؟ فالبيانات تنتقل من الجهاز المحمي مباشرة إلى الـ Repository، لا عبر الـ Backup Server، فيجب أن تسمح الشبكة بذلك، وأن تكون الأجهزة البعيدة قريبة من Repository مناسب أو من مزود خدمة سحابية. ثانياً: كم جهازاً سيبدأ في الوقت نفسه؟ فمئة جهاز يبدأ نسخها في الدقيقة نفسها تستهلك مهام الـ Repository كلها، والأفضل توزيع الجداول على فترات. ثالثاً: من يملك الجهاز؟ فالمستخدم الذي يستطيع إيقاف الـ Agent أو تغيير إعداداته يضعف الحماية، والإدارة المركزية تمنع ذلك. رابعاً: كيف ستستعيد؟ اكتب خطة الاستعادة لكل فئة قبل أن تحتاجها: هل تستعيد ملفات المستخدم فقط، أم الجهاز كاملاً على جهاز بديل، أم ترحّل الخدمة إلى VM مؤقت حتى يصل البديل؟

**الـ License.** الـ Agents تستهلك Instances من **Veeam Universal License**، وتختلف أوزان الـ Servers عن الـ Workstations؛ راجع Policy الـ License الحالية.

```mermaid
flowchart LR
    subgraph VBR["VBR01"]
        PG["Protection group<br/>AD OU=Physical Servers<br/>Rescan يومي"]
        JOB["Agent backup job<br/>Managed by backup server"]
        POL["Agent backup policy<br/>Managed by agent"]
    end
    PG -- "نشر وتحديث الـ Agent" --> FS["FS-PHY01<br/>Windows Server فعلي"]
    PG --> LNX["DB-LNX01<br/>Linux"]
    PG --> LAP["لابتوبات المديرين"]
    JOB -- "الـ Server يبدأ" --> FS
    JOB --> LNX
    POL -- "Policy تُدفع<br/>والـ Agent يجدول" --> LAP
    FS == "بيانات" ==> REPO[("REPO-XFS-01")]
    LNX ==> REPO
    LAP ==> REPO
```

#### مثال عملي

نحمي File Server فعلياً `FS-PHY01` ومجموعة لابتوبات. أولاً Protection group من AD:

```powershell
$cred   = Get-VBRCredentials -Name 'CORP\svc-vbr-agent'
$domain = Get-VBRADDomain -ServerName 'corp.example.com' -Credentials $cred
$ou     = Find-VBRADEntity -Domain $domain -Name 'Physical Servers'
$scope  = New-VBRADContainer -Domain $domain -Entity $ou -MasterCredentials $cred
$opts   = New-VBRProtectionGroupDeploymentOptions -InstallAgent -UpgradeAutomatically -InstallDriver
$pg = Add-VBRProtectionGroup -Name 'PG-PHYSICAL' -Container $scope -DeploymentOptions $opts
Rescan-VBREntity -Entity $pg -Wait   # يكتشف FS-PHY01 وينشر الـ Agent
```

ثم Agent backup job من المعالج (Home → Backup Job → Windows computer): النوع **Server**، الإدارة **Managed by backup server**، المصدر `PG-PHYSICAL`، الوضع **Entire computer**، الهدف `REPO-XFS-01`، AAP بحساب `CORP\svc-vbr-guest`، وجدول 23:00. وللابتوبات Protection group منفصلة وAgent backup **policy** من نوع Workstation بوضع File level لمجلدات المستخدم، مع تشغيل الـ Backup عند الاتصال بالشبكة.

```text
Name             Type          Agent status   Last backup        (representative)
----             ----          ------------   -----------
FS-PHY01         Windows       Installed      Success 23:41
DB-LNX01         Linux         Installed      Success 23:18
LAP-0142         Windows       Installed      Pending (offline)
```

ولا تنسَ إنشاء Recovery media لـ `FS-PHY01` واختبار الإقلاع منه على Hardware مشابه أو VM؛ هذا ما سيُستخدم يوم يموت القرص.

#### الأخطاء الشائعة

- استخدام Agent backup **job** لأجهزة محمولة؛ يفشل كلما كان الجهاز خارج الشبكة. المناسب لها الـ **Policy**.
- اختيار File level لـ Server كامل؛ أبطأ بكثير، ولا يسمح بـ Bare-metal recovery.
- عدم إنشاء Recovery media أو عدم اختباره؛ ثم يوم الكارثة لا يرى الـ ISO الـ RAID controller لأن الـ Driver غير موجود.
- نسيان فتح الـ Ports من الـ Backup Server إلى الأجهزة لنشر الـ Agent، أو حماية أجهزة الـ DMZ بالنشر المباشر بدل Pre-installed agents.
- حماية الـ Cluster الفعلي كأجهزة منفردة بدل اختيار Failover cluster في الـ Job.

#### استكشاف الأعطال

- **الجهاز لا يظهر بعد Rescan:** هل الحساب يقرأ الـ OU؟ هل الجهاز يرد على DNS؟ هل الـ Ports 445 و135 وRPC مفتوحة للنشر؟ في الأجهزة المعزولة استخدم Pre-installed agents.
- **«Agent is not installed» أو إصدار قديم:** فعّل *Upgrade automatically* في الـ Protection group أو نفذ Upgrade يدوياً.
- **Backup Linux يفشل في الـ Snapshot:** وحدة الـ Kernel (veeamsnap أو blksnap حسب الإصدار) غير مبنية للـ Kernel الحالي بعد تحديثه؛ أعد البناء أو استخدم إصدار Nosnap.
- **Bare-metal recovery لا يرى الأقراص:** أضف الـ Drivers إلى الـ Recovery media أو حمّلها يدوياً من شاشة الاستعادة.
- **Policy لا تعمل على لابتوب:** هل وصلت الـ Policy إلى الجهاز؟ افتح Control Panel الخاص بالـ Agent على الجهاز وتحقق من حالة الإدارة.

#### نقاط مهمة للامتحان

- **Agent backup job** (Managed by backup server) للـ **Servers** والـ **Failover clusters**، و**Agent backup policy** (Managed by agent) للـ **Workstations** والأجهزة غير المتصلة دائماً.
- أنواع الـ **Protection group**: حواسيب فردية، وكائنات AD، وملف CSV، وحواسيب بـ Agents مثبتة مسبقاً، وأجهزة سحابية.
- أوضاع الـ Backup: **Entire computer** (يتيح Bare-metal)، و**Volume level**، و**File level**.
- الاستعادة من Backup الـ Agent تشمل **Bare-metal recovery** بالـ Recovery media، و**Instant Recovery** إلى Hyper-V أو vSphere (P2V).
- الـ Agents تستهلك Instances من الـ **VUL**.

#### أسئلة مراجعة

1. لديك 200 لابتوب لموظفين يعملون من المنزل نصف الأسبوع. Job أم Policy؟ ولماذا؟
   <details><summary>الإجابة</summary>Agent backup policy (Managed by agent)، لأن الـ Agent يجدول الـ Backup بنفسه ويعمل حين يكون الجهاز متاحاً، ولا يعتمد على وصول الـ Backup Server إليه في وقت محدد.</details>
2. ما نوع الـ Protection group المناسب لـ Servers في DMZ لا يستطيع الـ Backup Server الوصول إليها بـ SMB؟
   <details><summary>الإجابة</summary>Computers with pre-installed backup agents: يولّد VBR Package تثبيت تحمل الإعداد، فيُثبّت الـ Agent يدوياً أو بأداة نشر، ويتصل الـ Agent بالـ Backup Server من جهته.</details>
3. أي وضع Backup يلزم لاستعادة Server فعلي كامل على Hardware جديد؟
   <details><summary>الإجابة</summary>Entire computer (أو Volume level يشمل كل أقراص النظام)، ثم Bare-metal recovery بالإقلاع من Recovery media.</details>
4. كيف تستخدم Backup الـ Agent لنقل Server فعلي إلى Hyper-V؟
   <details><summary>الإجابة</summary>بـ Instant Recovery إلى Hyper-V من نقطة الاستعادة ثم Migrate to production، أو بـ Export as virtual disks ثم إنشاء VM منها.</details>
5. بعد تحديث Kernel على Server Linux بدأ الـ Backup يفشل. ما السبب المحتمل؟
   <details><summary>الإجابة</summary>وحدة الـ Kernel الخاصة بالـ Snapshot في Veeam Agent for Linux لم تُبنَ للـ Kernel الجديد؛ يجب إعادة بنائها (DKMS) أو تحديث الـ Agent، أو استخدام الإصدار Nosnap إن كان مناسباً.</details>
6. ما الفرق بين حماية Cluster فعلي كـ Failover cluster في الـ Job وحماية عقده كأجهزة منفردة؟
   <details><summary>الإجابة</summary>اختيار Failover cluster يجعل الـ Job يفهم الموارد المشتركة والأدوار المتنقلة بين العقد، فيحمي الـ Shared disks مرة واحدة ويتبع الدور أينما انتقل. حماية العقد منفردة قد تفوّت الأقراص المشتركة أو تكررها.</details>

#### اللابات وبنك الأسئلة

- [Lab 03-02: Protect a Physical File Server — Veeam Agent and File Backup Job](../../../veeam/03-backup-jobs-and-agents/labs/vbr-lab-03-02-file-server-agent-and-file-share-backup/README.md) — المستوى الأساسي.
- [Lab 03-01: Hyper-V VM Backup with Application-Aware Processing, Veeam Agent and Backup Copy](../../../veeam/03-backup-jobs-and-agents/labs/vbr-lab-03-01-hyperv-and-agent-backup/README.md) — المستوى المتوسط.
- [Lab 03-04: File Server Recovery Drill — Bare-Metal Recovery of an Agent-Protected Server](../../../veeam/03-backup-jobs-and-agents/labs/vbr-lab-03-04-agent-and-file-share-recovery-drill/README.md) — المستوى المتقدم.
- الوحدة النظرية: [وحدة 03: Backup Jobs and Agents](../../../veeam/03-backup-jobs-and-agents/README.md) (القسم 4).
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/veeam-vmce-plus/1.5.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).

<a id="topic-1.6"></a>
### 1.6 إعداد Jobs البيانات غير المهيكلة (Configure unstructured data backup jobs — NAS/SMB shares, etc)

#### الشرح

**ما البيانات غير المهيكلة؟** في v13 يسمي VBR مشاركات الملفات ومخازن الكائنات **Unstructured data**: مشاركات SMB (CIFS)، ومشاركات NFS، وFile Servers على Windows أو Linux، وأجهزة NAS من شركات التخزين، وContainers Object Storage. والـ Job الذي يحميها اسمه **File backup job** (في الإصدارات الأقدم *NAS backup job*)، وهناك أيضاً **Object storage backup job** لحماية الـ Buckets نفسها.

**لماذا لا نحمي الـ NAS بـ Backup صورة؟** لأن جهاز NAS ليس VM، ولأن مشاركة فيها مئات الملايين من الملفات تحتاج إلى معالجة على مستوى الملف: Veeam يعدّد المشاركة ويبني **شجرة CRC** للملفات والمجلدات، وفي كل تشغيل لاحق يقارنها وينقل الملفات المتغيرة فقط، ويحتفظ بـ **إصدارات الملفات (File versions)** وفق الـ Retention.

**المكونات:**

| المكون | الدور | ملاحظات التصميم |
|---|---|---|
| **Unstructured data source** | المشاركة أو الـ File Server أو الـ NAS أو الـ Bucket | يُضاف من *Inventory → Unstructured Data*؛ صيغة SMB `\\server\share` |
| **General-purpose backup proxy** | يقرأ الملفات ويرسلها | Windows أو Linux مُدار؛ يُحجّم بعدد الملفات لا بالحجم فقط |
| **Cache repository** | يحفظ البيانات الوصفية (ملفات `.vcache`) التي تجعل الـ Incrementals سريعة | قريب من الـ Proxy، وتوصي Veeam ألا يكون على ReFS؛ لا يكون SOBR ولا جهاز Deduplication |
| **Backup repository** | الـ Retention القصير لكل الإصدارات | Repository كتلي أو Object Storage |
| **Archive repository** | الاحتفاظ الطويل بالإصدارات الأقدم | Object Storage غالباً (ويجوز Windows أو Linux أو Hardened repository أو مشاركة أو جهاز Deduplication مدعوم)؛ ولا يكون **SOBR** |
| **Secondary target** | نسخة ثانية من Backup المشاركة | داخل الـ Job أو كـ Backup Copy |

**أوضاع المعالجة (Processing mode)** للمصدر: **Direct** (قراءة المشاركة الحية مباشرة)، و**VSS snapshot** (لـ File Servers على Windows؛ تعطي نقطة زمنية متسقة)، و**Storage snapshot** (قراءة مجلد Snapshot يصنعه الـ NAS نفسه). وفي المشاركات المزدحمة يفضل وضع Snapshot حتى لا تتغير الملفات أثناء القراءة. ويمكن لبعض أجهزة التخزين المدمجة مع VBR أن تُضاف كـ **NAS filer** فيدير VBR الـ Snapshots عليها.

**الـ Retention ونقاط الاستعادة.** الـ Job يحتفظ بكل الإصدارات في الـ Backup repository لمدة قصيرة (مثلاً 30 يوماً)، ثم ينقل الإصدارات الأقدم إلى الـ Archive repository للاحتفاظ الطويل (مثلاً سبع سنوات)، مع إمكانية تحديد أنواع الملفات التي تؤرشف وعدد الإصدارات المحفوظة.

**خيارات الاستعادة:** **Restore specific files and folders**، و**Restore entire share** إلى المكان الأصلي أو آخر، و**Rollback to a point in time** (يعيد فقط الملفات التي تغيرت بعد النقطة المختارة؛ سيناريو الـ Ransomware المثالي)، و**Instant file share recovery** (ينشر حالة نقطة معينة كمشاركة يعمل عليها المستخدمون فوراً؛ قراءة فقط لـ NFS وقراءة وكتابة لـ SMB ثم *Migrate to production*). ويمكن أيضاً فحص Backup المشاركة بحثاً عن الـ Malware في الإصدارات الحديثة.

```mermaid
flowchart LR
    SRC["\\\\fs02\\Projects<br/>SMB — VSS snapshot"] --> PX["General-purpose proxy<br/>PX-FILE01"]
    PX -- "metadata .vcache" --> CACHE[("CACHE-NTFS<br/>قرب الـ Proxy")]
    PX == "الملفات والإصدارات" ==> REPO[("REPO-XFS-01<br/>30 يوماً")]
    REPO -- "الإصدارات الأقدم" --> ARCH[("ARCH-S3<br/>Object — 7 سنوات")]
    REPO -. "Secondary target" .-> HARD[("HARD-REPO-01")]
```

#### مثال عملي

مشاركة المشاريع `\\srv-fs02.corp.example.com\Projects` بحجم 6 TB و40 مليون ملف. المطلوب: Backup كل أربع ساعات، واحتفاظ قصير 30 يوماً، وأرشفة 7 سنوات لملفات Office وPDF، ونسخة ثانية Immutable.

```powershell
$cache = Get-VBRBackupRepository -Name 'CACHE-NTFS'
$cred  = Get-VBRCredentials -Name 'CORP\svc-vbr-nas'
Add-VBRNASSMBServer -Path '\\srv-fs02.corp.example.com\Projects' -AccessCredentials $cred `
    -CacheRepository $cache -ProcessingMode VSSSnapshot
$share = Get-VBRUnstructuredServer -Name '\\srv-fs02.corp.example.com\Projects'
$obj   = New-VBRNASBackupJobObject -Server $share -Path '\\srv-fs02.corp.example.com\Projects'
Add-VBRNASBackupJob -Name 'FB-PROJECTS' -BackupObject $obj `
    -ShortTermBackupRepository (Get-VBRBackupRepository -Name 'REPO-XFS-01')
```

ثم نكمل في المعالج: Retention 30 يوماً، و*Keep previous file versions* في `ARCH-S3` لسبع سنوات مع مرشح الملفات `*.docx, *.xlsx, *.pdf`، و*Secondary target* إلى `HARD-REPO-01`، وجدول كل أربع ساعات. وحساب حجم الـ Cache التقريبي يعتمد على عدد الملفات لا على حجمها؛ لذلك نضعه على قرص SSD قريب من الـ Proxy.

```text
Session FB-PROJECTS   Success   (representative)
Processed: 40 112 455 files   Changed: 18 920 files (31.4 GB)   Duration: 00:22:10
```

#### الأخطاء الشائعة

- وضع الـ Cache repository على ReFS أو بعيداً عبر WAN عن الـ Proxy، فتبطؤ الـ Incrementals كثيراً.
- قراءة مشاركة مزدحمة بوضع Direct، فتظهر ملفات مقفلة أو حالات غير متسقة؛ استخدم VSS أو Storage snapshot.
- محاولة استخدام SOBR (وطبقة الـ Capacity Tier فيه) كـ Archive repository لـ File backup؛ غير مدعوم، لأن الـ SOBR لا يطبق آليات النسخ والنقل والأرشفة على الـ Unstructured backups، فاختر Archive repository مستقلاً (Object Storage عادة) داخل إعدادات الـ Job.
- تحجيم الـ Proxy بالتيرابايت متجاهلاً أن عشرات الملايين من الملفات الصغيرة هي العبء الحقيقي.
- استخدام حساب مشاركة بلا صلاحية قراءة كاملة، فتُتخطى مجلدات دون أن ينتبه أحد إلا من تحذيرات الـ Session.

#### استكشاف الأعطال

- **الـ Session تنتهي بتحذير «Access denied» لبعض المجلدات:** صلاحيات NTFS أو المشاركة؛ أعطِ الحساب صلاحية القراءة (أو Backup Operators على الـ File Server).
- **فشل VSS snapshot على SMB:** تأكد أن المصدر Windows File Server يدعم ذلك وأن خدمة File Server VSS Agent متاحة، أو انتقل إلى Direct مؤقتاً.
- **كل تشغيل يعالج كل الملفات من جديد:** فُقد الـ Cache أو تغيّر؛ يعاد بناؤه من الـ Repository في التشغيل التالي، ثم تعود الـ Incrementals سريعة.
- **بطء شديد:** راجع إحصائيات الـ Session (Source أم Target)، وعدد الـ Proxies، وتوازي القراءة، وزمن الوصول إلى الـ NAS.
- **Instant file share recovery لا يُكتب عليه:** في NFS هو للقراءة فقط بطبيعته.

#### نقاط مهمة للامتحان

- الـ Job اسمه **File backup job** (سابقاً NAS backup job)، وهو Backup على مستوى الملف لا الصورة، ويعتمد على **شجرة CRC** والـ **Cache repository**.
- المكونات: **General-purpose backup proxy**، و**Cache repository** (ليس ReFS ويفضل قرب الـ Proxy)، و**Backup repository** للقصير، و**Archive repository** (Object Storage عادة، أو أي Repository مستقل مدعوم) للطويل، و**Secondary target**.
- أوضاع المعالجة: **Direct** و**VSS snapshot** و**Storage snapshot**.
- الاستعادة: ملفات ومجلدات، أو المشاركة كاملة، أو **Rollback to a point in time**، أو **Instant file share recovery**.
- الـ Archive repository لا يكون **SOBR** (ولا طبقة الـ Capacity Tier فيه)، ولا مخزن الأقراص المتناوبة (Rotated drives).

#### أسئلة مراجعة

1. ما وظيفة الـ Cache repository في File backup job؟
   <details><summary>الإجابة</summary>يحفظ البيانات الوصفية لشجرة الملفات (CRC) التي يقارن بها الـ Job في كل تشغيل ليعرف ما تغير، فينقل الملفات المتغيرة فقط بسرعة. لا يحمل الملفات نفسها.</details>
2. هاجم Ransomware مشاركة وشفّر 300 ألف ملف خلال ساعة، والملفات الأخرى سليمة. أي خيار استعادة هو الأنسب؟
   <details><summary>الإجابة</summary>Rollback to a point in time إلى نقطة قبل الهجوم؛ يعيد فقط الملفات التي تغيرت بعدها ويترك الباقي، فيوفر الوقت مقارنة باستعادة المشاركة كاملة.</details>
3. لماذا يفضّل VSS snapshot على Direct لمشاركة على Windows File Server مزدحم؟
   <details><summary>الإجابة</summary>لأن الـ Snapshot يعطي حالة ثابتة متسقة في لحظة واحدة، فلا تتغير الملفات أثناء القراءة ولا تُتخطى الملفات المفتوحة.</details>
4. فريق الامتثال يريد الاحتفاظ بإصدارات ملفات PDF سبع سنوات بأقل تكلفة. أين تضعها؟
   <details><summary>الإجابة</summary>في Archive repository على Object Storage (ويمكن أن يكون بطبقة تخزين باردة حسب المزود)، مع مرشح يحدد ملفات PDF، بينما يبقى الـ Retention القصير على الـ Backup repository.</details>
5. ما الفرق بين Instant file share recovery على SMB وعلى NFS؟
   <details><summary>الإجابة</summary>على SMB تُنشر المشاركة للقراءة والكتابة ويمكن لاحقاً تنفيذ Migrate to production؛ وعلى NFS تكون للقراءة فقط.</details>
6. كيف تحجّم الـ General-purpose proxy لمشاركة فيها 80 مليون ملف صغير بحجم 2 TB؟
   <details><summary>الإجابة</summary>بعدد الملفات وتوازي المعالجة لا بالحجم: يحتاج المعالجة إلى CPU وذاكرة لتعداد الملفات ومقارنة الـ CRC، وإلى Cache سريع قريب. ابدأ بالقيم الموصى بها في وثائق الإصدار وقس زمن الـ Session ثم أضف Proxies أو زد المهام.</details>

#### اللابات وبنك الأسئلة

- [Lab 03-02: Protect a Physical File Server — File Backup Job for Its SMB Share](../../../veeam/03-backup-jobs-and-agents/labs/vbr-lab-03-02-file-server-agent-and-file-share-backup/README.md) — المستوى الأساسي.
- [Lab 03-03: Unstructured Data at Scale — SMB and NFS Sources, File Versions, Archive to Object Storage](../../../veeam/03-backup-jobs-and-agents/labs/vbr-lab-03-03-file-share-archive-copy-and-restore/README.md) — المستوى المتوسط.
- [Lab 03-04: File Server Recovery Drill — Ransomware Rollback and Instant File Share Recovery](../../../veeam/03-backup-jobs-and-agents/labs/vbr-lab-03-04-agent-and-file-share-recovery-drill/README.md) — المستوى المتقدم.
- الوحدة النظرية: [وحدة 03: Backup Jobs and Agents](../../../veeam/03-backup-jobs-and-agents/README.md) (القسم 8).
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/veeam-vmce-plus/1.6.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).
