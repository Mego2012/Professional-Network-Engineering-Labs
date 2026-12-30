## موضوعات من مناهج VMCE السابقة: ميزات ما زالت حية خارج أهداف v13 (Legacy part: earlier VMCE-era topics still relevant)

يجمع هذا الجزء موضوعات **ليست ضمن قائمة الأهداف التعليمية المنشورة لدورة VBR v13** التي تقوم عليها VMCE+ في هذا الكتاب، لكنها كانت جزءاً معتاداً من تدريب مهندسي Veeam في عهد شهادات VMCE السابقة (حتى VMCE v12؛ وتصف صفحة الأسئلة الشائعة لتدريب Veeam شهادتي VMCA وVMCE بأنهما متقاعدتان (Retired) دون أن تذكر تاريخاً محدداً، فراجع الصفحة نفسها إن احتجت التاريخ الدقيق)، وما زالت ميزات **موجودة ومدعومة في v13** تراها في كل بيئة مؤسسية تقريباً: الأرشفة إلى الـ Tape، وتسريع الـ WAN، وVeeam Cloud Connect لمزودي الخدمة، والتكامل مع Snapshots أنظمة التخزين، والنسخ الفورية خارج الجدول (VeeamZIP وQuick Backup). لا تنشر Veeam قائمة أهداف علنية لامتحانات VMCE القديمة بصيغة يمكن الاستشهاد بها بنداً بنداً، لذلك لا ننسب أياً من هذه الأقسام إلى رقم هدف قديم بعينه، بل نقدمها على أنها ميزات من عهد تلك المناهج بقيت مهمة.

**لا شيء في هذا الجزء مطلوب كهدف مستقل في المخطط الحالي.** لكنه يستحق وقتك لثلاثة أسباب. أولاً: هذه المكونات ظهرت في الموضوع 1.2 كأدوار في البنية (Tape server وWAN accelerator)، وفهم تشغيلها يكمل صورة المعماري. ثانياً: كثير من المؤسسات في المنطقة العربية تعتمد على الـ Tape للامتثال وعلى مزودي خدمة سحابية محليين عبر Cloud Connect. ثالثاً: أسئلة المقابلات الوظيفية لمهندس Backup تتناولها كثيراً («كيف تنقل نسخة إلى موقع بعيد على Link بسعة 20 Mbit/s؟»، «كيف تحمي نسخ المزود من حذف المستأجر المخترق؟»).

<a id="legacy-tape"></a>
### L1.1 — الأرشفة إلى الـ Tape (Tape infrastructure, media pools and backup to tape)

#### الشرح

> **من مناهج سابقة:** كان إعداد الـ Tape جزءاً معتاداً من تدريب VMCE في الإصدارات السابقة. في أهداف v13 يظهر الـ Tape ضمنياً كوسيط Offline في قاعدة 3-2-1-1-0 (الموضوع 1.1) وكدور في البنية (الموضوع 1.2)، دون هدف مخصص لإعداده.

**لماذا ما زال الـ Tape حياً؟** لأنه يجمع ثلاث صفات يصعب جمعها: أرخص تكلفة للتخزين الطويل، وعزل حقيقي (Air gap) حين يُخرج الشريط من المكتبة ويوضع في خزنة، وشرائط **WORM** لا تُعاد كتابتها. وتصفه وثائق Veeam بأنه من أكثر الوسائط استخداماً للنسخ خارج الموقع وللأرشفة الطويلة والامتثال. وعيبه الأساسي بطء الاستعادة إذا كانت الشرائط خارج الموقع.

**مكونات بنية الـ Tape في VBR:**

| المكون | الدور |
|---|---|
| **Tape device** | جهاز مفرد (Standalone drive) أو مكتبة آلية (Tape library) بمحركات وفتحات |
| **Tape server** | مكون مُدار يتصل به جهاز الـ Tape وينقل البيانات بين المصدر والشريط |
| **Media pool** | مجموعة منطقية من الشرائط بإعدادات Retention ونطاق إضافة الشرائط الفارغة |
| **GFS media pool** | Media pool خاص بتدوير GFS بخمس مجموعات: يومية وأسبوعية وشهرية وربع سنوية وسنوية، ويمكن تعطيل ما لا يلزم |
| **WORM media pool** | Pool منفصل لشرائط WORM (عادي أو GFS) |
| **Media vault** | تنظيم الشرائط الموجودة خارج الجهاز (في خزنة أو موقع آخر) لتتبعها |
| **Catalog** | فهرس ما على كل شريط، يسمح بالاستعادة دون قراءة الشريط كله |

**أنواع Jobs الـ Tape:**

- **Backup to tape:** ينسخ ملفات Backups موجودة (من Jobs الـ VMs والـ Agents وغيرها) إلى الشريط، بإعداد بسيط أو بتدوير **GFS** من خلال GFS media pool. وهو التطبيق المباشر لنموذج D2D2T.
- **File to tape:** ينسخ ملفات ومجلدات من Servers مُدارة أو مشاركات إلى الشريط، مع إمكانية GFS أيضاً.
- **Object storage to tape:** ينسخ بيانات من Object Storage إلى الشريط في الإصدارات الحديثة.

**سير العمل:** وصّل الجهاز وتأكد من تعريفه في نظام التشغيل؛ أضف Tape server؛ حمّل الشرائط ونفذ **Inventory** أو **Import**؛ أنشئ Media pools؛ أنشئ Media vaults للشرائط خارج الموقع؛ ثم أنشئ الـ Jobs وجدولها بعد Jobs المصدر. ويمكن تشفير الشرائط على مستوى الـ Media pool أو بتشفير الجهاز، وتنطبق مفاهيم إدارة كلمات المرور نفسها.

**الاستعادة من الـ Tape:** استعادة VM إلى البنية الافتراضية مباشرة، أو استعادة ملفات الـ Backup إلى Repository ثم الاستعادة منها بالطرق المعتادة، أو استعادة ملفات File to tape. واحسب في الـ RTO زمن جلب الشريط من الخزنة.

```mermaid
flowchart LR
    BJ["Backup Jobs يومية"] --> R[("Repository")]
    R --> BTT["GFS Backup to Tape Job<br/>بعد انتهاء الـ Jobs"]
    BTT --> TS["Tape server"] --> LIB["Tape library<br/>LTO"]
    LIB -- "Export شرائط الشهر" --> VAULT["Media vault<br/>خزنة خارج الموقع"]
```

#### مثال عملي

مؤسسة مالية تحتاج احتفاظاً سنوياً لسبع سنوات بنسخة غير متصلة. التصميم: GFS media pool باسم `GFS-LTO` بمجموعات أسبوعية (4 أسابيع) وشهرية (12 شهراً) وسنوية (7 سنوات)، مع تعطيل المجموعة اليومية؛ وMedia vault باسم `VAULT-OFFSITE`؛ وGFS Backup to Tape Job مصدره `BJ-HV-DAILY` وJob الـ Agents؛ وشرائط الشهر تُصدَّر من المكتبة أول كل شهر وتُنقل إلى الخزنة.

```powershell
Get-VBRTapeLibrary | Select-Object Name, State
Get-VBRTapeMediaPool | Select-Object Name, Type
Get-VBRTapeMedium | Select-Object Name, Barcode, Free, ExpirationDate -First 10
```

```text
Name        Type       (representative)
----        ----
Free        Free
GFS-LTO     Gfs
Unrecognized Unrecognized
```

ونحسب السعة تقريبياً: إن كانت الـ Full الأسبوعية المضغوطة 8 TB والشريط بسعة أصلية تقارب 18 TB (جيل LTO حديث؛ تحقق من مواصفات جيلك)، فكل Full تحتاج شريطاً واحداً تقريباً، والسنة تحتاج قرابة 4 + 12 + 1 شريطاً للمجموعات الثلاث مع هامش للشرائط التالفة.

#### الأخطاء الشائعة

- خلط شرائط WORM مع الشرائط العادية في Pool واحد؛ يجب Pool منفصل.
- جدولة Backup to Tape في وقت تشغيل Jobs المصدر نفسها، فينتظر أو ينسخ نقاطاً قديمة.
- عدم تتبع الشرائط خارج المكتبة، ثم عدم معرفة مكان شريط مطلوب يوم الاستعادة.
- تشفير الشرائط بكلمة مرور لا تُحفظ في خزنة ولا تُحمى بـ Enterprise Manager.
- الاعتقاد أن الشريط داخل المكتبة المتصلة «Air-gapped»؛ العزل يتحقق حين يخرج الشريط أو يُكتب WORM.

#### استكشاف الأعطال

- **الجهاز لا يظهر في VBR:** تحقق من تعريف الجهاز في نظام تشغيل الـ Tape server ومن الـ Driver الموصى به من المصنع، ثم Rescan.
- **الشرائط «Unrecognized»:** نفذ Inventory أو Catalog، أو انقلها إلى Pool الشرائط الفارغة إن كانت جديدة.
- **الـ Job ينتظر شريطاً:** لا شرائط متاحة في الـ Pool؛ اسمح بإضافة شرائط من Free pool أو حمّل شرائط جديدة.
- **سرعة كتابة منخفضة:** الـ Repository المصدر بطيء في القراءة التسلسلية، أو الشبكة بين الـ Repository والـ Tape server ضيقة؛ الشريط يحتاج تدفقاً ثابتاً.
- **الاستعادة تطلب شريطاً في الخزنة:** راجع الـ Media vault لتحديد الشريط وأعده إلى المكتبة.

#### نقاط مهمة للامتحان

هذه النقاط للمقابلات ولأي امتحان قادم يتناول الـ Tape:

- مكونات الـ Tape: **Tape device** و**Tape server** و**Media pools** و**Media vaults** و**Catalog**.
- **GFS media pool** له خمس مجموعات: **يومية وأسبوعية وشهرية وربع سنوية وسنوية**.
- شرائط **WORM** تحتاج **Media pool منفصلاً**.
- أنواع الـ Jobs: **Backup to tape** و**File to tape** و**Object storage to tape**.
- الـ Tape يحقق **وسيطاً ثانياً** و**نسخة Offline** في 3-2-1-1-0.

#### أسئلة مراجعة

1. لماذا يعد الـ Tape خياراً قوياً للرقم «1» الثاني في 3-2-1-1-0؟
   <details><summary>الإجابة</summary>لأن الشريط المُخرج من المكتبة والمحفوظ في خزنة معزول تماماً عن الشبكة فلا يصله المهاجم، وشرائط WORM لا تُعاد كتابتها. فيحقق شرط Offline أو Air-gapped أو Immutable.</details>
2. ما الفرق بين Backup to tape وFile to tape؟
   <details><summary>الإجابة</summary>Backup to tape ينسخ ملفات Backups موجودة في Repositories (نقاط استعادة VMs وAgents) إلى الشريط. File to tape ينسخ ملفات ومجلدات عادية من Servers أو مشاركات مباشرة إلى الشريط.</details>
3. مؤسسة تريد شرائط سنوية تُحفظ سبع سنوات وشرائط شهرية سنة. ما نوع الـ Media pool؟
   <details><summary>الإجابة</summary>GFS media pool مع تفعيل المجموعتين الشهرية (12 شهراً) والسنوية (7 سنوات) وتعطيل غير المطلوب، ويُستخدم هدفاً لـ GFS Backup to Tape Job.</details>
4. ما دور الـ Media vault؟
   <details><summary>الإجابة</summary>تنظيم وتتبع الشرائط الموجودة خارج جهاز الـ Tape (في خزنة أو موقع آخر)، لمعرفة مكان كل شريط وما عليه عند الحاجة إليه.</details>
5. لماذا تجدول Backup to Tape بعد انتهاء Jobs المصدر؟
   <details><summary>الإجابة</summary>لتنسخ أحدث النقاط المكتملة، ولتجنب التنافس على قراءة الـ Repository وقفل الملفات، ولأن الشريط يحتاج تدفق بيانات ثابتاً لا يتوفر إذا كان الـ Repository مشغولاً بالكتابة.</details>

#### اللابات وبنك الأسئلة

- لا يوجد في المستودع Lab مخصص للـ Tape (يتطلب عتاداً أو محاكياً لمكتبة شرائط)؛ أقرب Lab هو [Lab 02-02: Backup Chains, Fast Clone and a Measured 3-2-1-1-0 Baseline](../../../veeam/02-repositories-and-immutability/labs/vbr-lab-02-02-backup-chains-and-3-2-1-1-0-baseline/README.md) — المستوى الأساسي، ويمكن إضافة خطوة Backup to Tape إليه إن توفر جهاز.
- الوحدة النظرية: [وحدة 02: Repositories and Immutability](../../../veeam/02-repositories-and-immutability/README.md) (قاعدة 3-2-1-1-0).
- أقسام مرتبطة في المنهج الحالي: [1.1 استراتيجية الحماية](01-strategy-and-components.md#topic-1.1) و[1.2 المكونات](01-strategy-and-components.md#topic-1.2).
- لا يوجد بنك أسئلة مخصص لهذا الموضوع لأنه خارج المنهج الحالي.

<a id="legacy-wan-acceleration"></a>
### L1.2 — تسريع الـ WAN (WAN acceleration for backup copy and replication)

#### الشرح

> **من مناهج سابقة:** كان تصميم الـ WAN Accelerators وتحجيمها موضوعاً معتاداً في تدريب VMCE السابق. في v13 يظهر الـ WAN Accelerator كمكون في الموضوع 1.2، دون هدف مخصص لإعداده.

**المشكلة.** موقع رئيسي يريد نسخ Backups فروعه، أو نسخ الـ Replicas إلى موقع تعافٍ، عبر Link بسعة محدودة. الـ Backup Copy والـ Replication ينقلان الكتل المتغيرة مضغوطة، لكن كثيراً من الكتل المتغيرة **مكررة** بين VMs مختلفة (ملفات نظام التشغيل نفسه في عشرات الـ VMs، وتحديثات Windows نفسها)، أو موجودة أصلاً في الموقع الآخر من نقل سابق.

**الحل: زوج من الـ WAN Accelerators.** واحد في جهة المصدر قريب من الـ Repository أو الـ Host المصدر، وآخر في جهة الهدف قريب من الـ Repository أو الـ Host الهدف. تعمل عليهما خدمة **Veeam WAN Accelerator Service**، ويضيفان طبقة بين الـ Data Movers في الجهتين.

**كيف يعمل (وضع Low bandwidth):**

1. في Backup Copy يفك VBR ضغط ملف الـ Backup ليحلل محتواه.
2. يحلل الـ WAN Accelerator المصدر الكتل وينشئ **بصمات (Digests)** لها ويخزنها في مجلد `VeeamWAN` عنده.
3. تُنقل البيانات مضغوطة، ويملأ الـ WAN Accelerator الهدف **الذاكرة العامة (Global cache)** بالكتل.
4. في الدورة التالية يقارن المصدر بصمات الكتل الجديدة بالبصمات المخزنة؛ فإن كانت الكتلة موجودة لا تُرسل، بل تؤخذ من الـ Global cache في الهدف. ويبحث أيضاً في النقاط المنقولة سابقاً في الهدف.

فلا يعبر الـ WAN إلا الجديد فعلاً.

**وضعا التشغيل:**

| الوضع | متى | ما يستخدمه |
|---|---|---|
| **Low bandwidth mode** | Links بطيئة جداً | البصمات + **Global cache** في الهدف؛ أعلى توفير وأعلى استهلاك للموارد |
| **High bandwidth mode** | Links أسرع حيث يصبح المعالج هو الحد | معالجة أخف؛ **لا يُستخدم Global cache** إذا كان الزوج كلاهما في هذا الوضع |

**التحجيم:** الـ WAN Accelerator المصدر يحتاج مساحة للبصمات تقارب **2% من الحجم المخصص للـ VMs** في وضع Low bandwidth (مثلاً عشر VMs بحجم مخصص 2 TB تحتاج 40 GB على الأقل) ونحو **1%** في وضع High bandwidth. والهدف يحتاج مساحة للـ Global cache (التوصية نحو **10 GB لكل نوع نظام تشغيل** في الـ VMs، والحجم الافتراضي 100 GB)، ومساحة احتياطية للبصمات بالنسب نفسها لأنه قد يحسبها بنفسه إن فُقدت من المصدر. والمسرع يكون Windows أو Linux بمعمارية 64-bit (ويوصى بـ 8 GB RAM فأكثر)، و**لا يمكن** أن يكون Veeam Software Appliance، والميزة تتطلب Enterprise Plus أو Veeam Universal License. وتوصي Veeam بتحجيم المسرعات كأنها ستعمل في وضع Low bandwidth حتى لو بدأت بـ High، لأن التحويل يعيد بناء البيانات. والمصدر يستهلك CPU وRAM كثيراً **ولا يعالج عدة مهام بالتوازي**، فلا تربطه بعدة Jobs متزامنة إلى مواقع مختلفة؛ الأفضل Job واحد يجمع الـ VMs، أما الهدف فيمكن أن يخدم عدة Jobs.

```mermaid
flowchart LR
    subgraph HQ["الفرع"]
        R1[("Repository الفرع")] --> WS["WAN Accelerator مصدر<br/>Digests في VeeamWAN"]
    end
    WS == "Link بطيء<br/>الكتل الجديدة فقط" ==> WT
    subgraph DC["المركز"]
        WT["WAN Accelerator هدف<br/>Global cache"] --> R2[("Repository المركز")]
    end
```

#### مثال عملي

عشرون فرعاً، في كل منها Repository صغير، والمطلوب Backup Copy يومي إلى المركز عبر Links بسعة 20 Mbit/s. نضع WAN Accelerator مصدراً في كل فرع (يمكن أن يكون الـ Server نفسه الذي يحمل الـ Repository إن كانت موارده كافية)، وWAN Accelerator هدفاً واحداً أو اثنين في المركز بأقراص سريعة للـ Global cache. نحسب البصمات لفرع فيه VMs بحجم مخصص 3 TB: 2% = 60 GB. ونجهز الـ Global cache بـ «Populate cache» قبل أول نقل ليمتلئ من Backups موجودة في المركز لنظم التشغيل المشتركة.

```powershell
Get-VBRWANAccelerator | Select-Object Name, Description
# الـ Backup Copy Job يُعدّل في المعالج: Data Transfer → Through built-in WAN accelerators → اختيار المصدر والهدف
```

ثم نقارن إحصائيات الـ Session: البيانات المقروءة مقابل المنقولة عبر الـ WAN، فنرى نسبة التوفير الفعلية.

```text
BCJ-BRANCH07   Read: 41.2 GB   Transferred: 3.9 GB (10.6x)   Duration 01:52   (representative)
```

#### الأخطاء الشائعة

- ربط WAN Accelerator مصدر واحد بعدة Jobs متزامنة إلى مواقع مختلفة، فتتأخر كلها لأنه لا يعالج بالتوازي.
- تحجيم المسرعات لوضع High bandwidth ثم التحول إلى Low فتمتلئ الأقراص.
- وضع الـ Global cache على أقراص بطيئة؛ هي تُقرأ عشوائياً بكثافة.
- استخدام المسرعات على Links سريعة جداً حيث يصبح المعالج هو العائق، والنقل المباشر أسرع.
- نسيان أن المسرعات للـ Backup Copy والـ Replication، لا لكل Backup Job.

#### استكشاف الأعطال

- **التوفير ضعيف:** هل الـ Global cache صغير جداً فتُطرد الكتل؟ هل البيانات مشفرة داخل الـ VMs أو مضغوطة مسبقاً فلا تتكرر؟
- **المسرع المصدر بنسبة CPU 100%:** طبيعي جزئياً في Low bandwidth؛ زد الموارد أو جرب High bandwidth إن كان الـ Link يسمح.
- **فشل الاتصال بين المسرعين:** افحص الـ Firewall بين الموقعين: المسرعان يتواصلان على TCP **6164** و**6165**، والـ Backup Server يصل إلى كل مسرع على 6160 و6162 و6164 (و445 إن لم يكن Veeam Deployment Kit مثبتاً)، ثم راجع قائمة Used Ports لإصدارك.
- **امتلاء القرص:** أعد حساب البصمات (2%) والـ Global cache وفق دليل التحجيم.
- **الـ Job أبطأ مع المسرع من دونه:** الـ Link أسرع من قدرة المعالجة؛ انقل إلى النقل المباشر أو High bandwidth.

#### نقاط مهمة للامتحان

هذه النقاط للمقابلات ولأي امتحان قادم يتناول تسريع الـ WAN:

- الـ WAN Accelerators تعمل **زوجاً**: مصدر وهدف، لـ **Backup Copy** و**Replication**.
- المصدر يخزن **Digests** في `VeeamWAN`، والهدف يخزن **Global cache**.
- **Low bandwidth** يستخدم الـ Global cache، و**High bandwidth** (للزوج كله) لا يستخدمه.
- البصمات تحتاج نحو **2%** من الحجم المخصص للـ VMs، والمسرع المصدر **لا يعالج مهام متوازية**.

#### أسئلة مراجعة

1. لماذا يحقق الـ WAN Accelerator توفيراً حتى مع أن الـ Backup Copy ينقل الكتل المتغيرة فقط؟
   <details><summary>الإجابة</summary>لأن كثيراً من الكتل المتغيرة مكررة بين VMs أو موجودة سابقاً في الهدف. المسرع يقارن بصماتها ويأخذ الموجود من الـ Global cache أو النقاط السابقة في الهدف، فلا يعبر الـ WAN إلا الجديد فعلاً.</details>
2. احسب مساحة البصمات الدنيا لمسرع مصدر يخدم VMs حجمها المخصص 5 TB في وضع Low bandwidth.
   <details><summary>الإجابة</summary>2% من 5 TB = 100 GB على الأقل.</details>
3. متى يُفضل وضع High bandwidth؟
   <details><summary>الإجابة</summary>حين يكون الـ Link سريعاً نسبياً فيصبح المعالج في وضع Low bandwidth هو الحد. High bandwidth يخفف المعالجة ولا يستخدم الـ Global cache إذا كان الزوج كلاهما فيه.</details>
4. لديك ثلاثة Backup Copy Jobs إلى ثلاثة مواقع تبدأ معاً من مسرع مصدر واحد. ما المشكلة؟
   <details><summary>الإجابة</summary>المسرع المصدر لا يعالج عدة مهام بالتوازي ويستهلك موارد كبيرة، فتتأخر الـ Jobs. توصي Veeam بعدم تعيين مسرع مصدر واحد لعدة Jobs متزامنة إلى مواقع بعيدة، أو بجمع الـ VMs في Job واحد.</details>
5. أين يُستخدم الـ Global cache وما الذي يخزنه؟
   <details><summary>الإجابة</summary>في المسرع الهدف، ويخزن كتل بيانات منقولة سابقاً (ويمكن ملؤه مسبقاً) ليؤخذ منها بدل إرسالها عبر الـ WAN.</details>

#### اللابات وبنك الأسئلة

- لا يوجد Lab مخصص للـ WAN Accelerators؛ أقرب Lab هو [Lab 05-01: Two-Site Hyper-V Replication](../../../veeam/05-replication-and-disaster-recovery/labs/vbr-lab-05-01-hyperv-replication-failover/README.md) — المستوى المتوسط، ويمكن إضافة زوج مسرعات بين موقعيه.
- الوحدة النظرية: [وحدة 05: Replication and DR](../../../veeam/05-replication-and-disaster-recovery/README.md).
- أقسام مرتبطة: [1.2 المكونات](01-strategy-and-components.md#topic-1.2) و[1.4 Backup Copy](02-backup-jobs.md#topic-1.4) و[1.7 الـ Replication](03-replication-and-cdp.md#topic-1.7).
- لا يوجد بنك أسئلة مخصص لهذا الموضوع لأنه خارج المنهج الحالي.

<a id="legacy-cloud-connect"></a>
### L1.3 — النسخ إلى مزود خدمة بـ Veeam Cloud Connect (Veeam Cloud Connect for backup and replication)

#### الشرح

> **من مناهج سابقة:** كان Veeam Cloud Connect جزءاً من تدريب VMCE في إصدارات سابقة بوصفه طريقاً للنسخة خارج الموقع. في v13 لا يظهر كهدف مستقل في قائمة الأهداف المنشورة.

**الفكرة.** ليس لدى كل مؤسسة موقع ثانٍ. **Veeam Cloud Connect** يسمح لمزود خدمة (Service Provider, SP) يملك بنية Veeam أن يقدم لعملائه (**Tenants**) مخازن للـ Backup و/أو موارد لاستضافة الـ Replicas، فيرسل المستأجر نسخته إلى المزود من الـ Console نفسه دون VPN، ويديرها كأي Repository.

**المكونات عند المزود:**

| المكون | الدور |
|---|---|
| **SP backup server** | يدير البنية والمستأجرين وحصصهم، وتعمل عليه خدمة Veeam Cloud Connect |
| **Cloud gateway** | يوجه حركة المستأجرين إلى مكونات المزود؛ أي Server بنظام Windows أو Linux (ويمكن أن يكون الـ Backup Server)، ويمكن نشر عدة Gateways أو Gateway pools للتوزيع |
| **Cloud repository** | حصة تخزين لكل مستأجر على Repositories المزود |
| **Cloud host** | موارد حوسبة وتخزين مخصصة (Hardware plan) لاستضافة Replicas المستأجر |
| **شهادة TLS** | تحمي الاتصال ويتحقق منها المستأجر |

**الاتصال:** المستأجر يتصل بالـ Cloud gateway على **TCP/UDP 6180** لنقل البيانات والأوامر، والـ Gateway يمرر الأوامر إلى الـ SP backup server (على 6169). ويحتاج المستأجر الوصول إلى قوائم إلغاء الشهادات (CRL) للجهة المصدرة لشهادة المزود.

**ما يقدمه للمستأجر:** Backup Jobs وBackup Copy Jobs إلى الـ Cloud repository (والـ Backup Copy هو الأكثر شيوعاً كنسخة خارج الموقع)، وJobs الـ Agents، وReplication إلى Cloud host مع **Failover plans** وإعادة الشبكة عبر مكونات المزود، وCDP إلى Cloud host في الإصدارات الحديثة، والتشفير من جهة المستأجر بحيث لا يرى المزود البيانات.

**الحماية من المطلع والمخترق (Insider protection).** إذا اختُرق Backup Server المستأجر وحذف المهاجم الـ Backups من الـ Cloud repository، يحتفظ المزود بالملفات المحذوفة في سلة محذوفات لعدد أيام يضبطه، لا يراها المستأجر ولا يستطيع حذفها، فيستعيدها المزود عند الطلب. وتمنع Four-eyes authorization أيضاً حذف ملفات المستأجرين من جهة المزود، وتنص وثائق v13 على أن المزود لا يستطيع حذف ملفات Backups المستأجرين المخزنة في Cloud Connect repositories.

```mermaid
flowchart LR
    subgraph TEN["المستأجر"]
        TBS["Tenant backup server"] --> TJ["Backup Copy Job"]
    end
    TJ == "TLS — TCP/UDP 6180" ==> GW
    subgraph SP["مزود الخدمة"]
        GW["Cloud gateway"] --> SPS["SP backup server<br/>Cloud Connect Service"]
        SPS --> CR[("Cloud repository<br/>حصة المستأجر")]
        SPS --> CH["Cloud host<br/>لاستضافة الـ Replicas"]
        CR -.-> BIN[("Insider protection<br/>المحذوفات لعدد أيام")]
    end
```

#### مثال عملي

شركة متوسطة بلا موقع ثانٍ، والمطلوب نسخة خارج الموقع Immutable المنطق ومشفرة. من الـ Console: *Backup Infrastructure → Service Providers → Add*، ونكتب عنوان الـ Cloud gateway للمزود (مثلاً `cc.provider.example.com`) والـ Port 6180، ونتحقق من الشهادة، ونُدخل اعتماد المستأجر الذي أعطانا إياه المزود. فتظهر الـ Cloud repository في قائمة المخازن. ثم Backup Copy Job بوضع Immediate من `BJ-HV-DAILY` إلى الـ Cloud repository، بـ Retention 30 يوماً وGFS شهري لسنة، وتشفير بكلمة مرور نملكها نحن لا المزود.

```powershell
Get-VBRCloudProvider | Select-Object DNSName, Port
Test-NetConnection cc.provider.example.com -Port 6180
```

```text
DNSName                    Port     (representative)
-------                    ----
cc.provider.example.com    6180
```

ونطلب من المزود تأكيد مدة الـ Insider protection في عقد الخدمة (مثلاً 14 يوماً)، ونختبر الاستعادة من الـ Cloud repository مرة كل ربع سنة.

#### الأخطاء الشائعة

- عدم تشفير الـ Backup من جهة المستأجر والاعتماد على ثقة المزود وحدها.
- اختيار حصة تخزين لا تكفي الـ Retention والـ GFS فتفشل الـ Jobs عند امتلائها.
- إغلاق الـ Port 6180 في Firewall المستأجر الصادر، أو منع الوصول إلى CRL فيفشل التحقق من الشهادة.
- الظن أن Backup Copy إلى المزود وحده يكفي دون نسخة محلية سريعة للاستعادة اليومية.
- عدم السؤال عن Insider protection ومدتها، وهي خط الدفاع إذا اختُرق الـ Backup Server المحلي.

#### استكشاف الأعطال

- **فشل إضافة المزود:** DNS للـ Gateway، والـ Port 6180، وصلاحية الشهادة والوصول إلى CRL، والاعتماد.
- **Job بطيء:** عرض نطاق الإنترنت، وإمكانية استخدام WAN Accelerators التي يوفرها بعض المزودين، وجدولة النقل.
- **امتلاء الحصة:** راجع الـ Retention والـ GFS، واطلب زيادة الحصة من المزود.
- **حذف مهاجم للـ Backups:** تواصل فوراً مع المزود لاستعادتها من Insider protection قبل انقضاء المدة.
- **فشل Failover إلى Cloud host:** راجع موارد الـ Hardware plan وإعدادات الشبكة عند المزود.

#### نقاط مهمة للامتحان

هذه النقاط للمقابلات ولأي امتحان قادم يتناول Cloud Connect:

- المكونات: **SP backup server** و**Cloud gateway** و**Cloud repository** و**Cloud host**.
- المستأجر يتصل بالـ Gateway على **TCP/UDP 6180** عبر **TLS**.
- **Insider protection** تحتفظ بالـ Backups المحذوفة من الـ Cloud repository لعدد أيام عند المزود.
- التشفير من جهة **المستأجر** يمنع المزود من قراءة البيانات.

#### أسئلة مراجعة

1. ما دور الـ Cloud gateway؟
   <details><summary>الإجابة</summary>نقطة الدخول الوحيدة للمستأجرين: يستقبل اتصالاتهم على 6180 ويوجه الأوامر والبيانات إلى مكونات المزود، فلا يحتاج المستأجر VPN ولا يرى البنية الداخلية للمزود.</details>
2. اختُرق Backup Server المستأجر وحُذفت نسخه في الـ Cloud repository. ما الذي ينقذه؟
   <details><summary>الإجابة</summary>Insider protection عند المزود: الملفات المحذوفة تُحفظ في سلة محذوفات لعدد أيام لا يصلها المستأجر، ويستطيع المزود استعادتها.</details>
3. لماذا تُشفر النسخة من جهة المستأجر؟
   <details><summary>الإجابة</summary>لكي لا يستطيع المزود أو أي طرف عنده قراءة البيانات، فالمفتاح عند المستأجر وحده.</details>
4. ما الفرق بين Cloud repository وCloud host؟
   <details><summary>الإجابة</summary>Cloud repository حصة تخزين للـ Backups. Cloud host موارد حوسبة وتخزين (Hardware plan) لاستضافة الـ Replicas وتشغيلها عند الـ Failover.</details>
5. أي Port تفتحه في Firewall المستأجر الصادر للوصول إلى المزود؟
   <details><summary>الإجابة</summary>TCP و UDP 6180 إلى الـ Cloud gateway، إضافة إلى الوصول إلى عناوين CRL للجهة المصدرة لشهادة المزود.</details>

#### اللابات وبنك الأسئلة

- لا يوجد Lab مخصص لـ Cloud Connect (يتطلب بنية مزود)؛ أقرب Lab هو [Lab 03-01: Hyper-V VM Backup with Backup Copy](../../../veeam/03-backup-jobs-and-agents/labs/vbr-lab-03-01-hyperv-and-agent-backup/README.md) — المستوى المتوسط، لأن Backup Copy هو الطريق المعتاد إلى المزود.
- الوحدة النظرية: [وحدة 03: Backup Jobs and Agents](../../../veeam/03-backup-jobs-and-agents/README.md) (قسم Backup copy).
- أقسام مرتبطة: [1.1 الاستراتيجية](01-strategy-and-components.md#topic-1.1) و[1.4 Backup Copy](02-backup-jobs.md#topic-1.4) و[1.10 الأمان](04-resilience-and-security.md#topic-1.10).
- لا يوجد بنك أسئلة مخصص لهذا الموضوع لأنه خارج المنهج الحالي.

<a id="legacy-storage-snapshots"></a>
### L1.4 — التكامل مع Snapshots أنظمة التخزين (Storage system snapshot integration)

#### الشرح

> **من مناهج سابقة:** كان التكامل مع أنظمة التخزين (Backup from Storage Snapshots واستعادة الملفات من Snapshots التخزين) يُدرّس في تدريب VMCE السابق. في v13 لا يظهر كهدف مستقل.

**المشكلة.** حين يأخذ VBR Backup لـ VM على vSphere ينشئ **VM snapshot** ويقرأ الأقراص ثم يحذف الـ Snapshot. في الـ VMs الكبيرة كثيفة الكتابة (قواعد بيانات، Servers بريد) يطول عمر الـ Snapshot أثناء القراءة، فيكبر ملف التغييرات، ويصبح حذفه (Commit) ثقيلاً قد يجمد الـ VM لحظات ملحوظة. والحل أن نجعل عمر الـ VM snapshot ثوانٍ فقط.

**Backup from Storage Snapshots.** مع نظام تخزين مدعوم يتكامل معه VBR:

1. ينشئ VBR الـ VM snapshot (مع الـ AAP إن كان مفعلاً).
2. يطلب فوراً من نظام التخزين **Storage snapshot** للـ Volume أو الـ LUN، وهو لحظي تقريباً.
3. يحذف الـ VM snapshot مباشرة، فيكون عمره ثوانٍ.
4. يقرأ الـ Backup Proxy البيانات من الـ Storage snapshot (يُقدّم له عبر SAN أو NFS)، لا من الـ Datastore الحي.
5. يحذف الـ Storage snapshot بعد الانتهاء.

فيقل أثر الـ Backup على الإنتاج كثيراً، ويُقرأ الـ Snapshot بسرعة الـ SAN.

**قدرات أخرى للتكامل:**

| القدرة | الفائدة |
|---|---|
| **Backup from Storage Snapshots** | تقليل عمر الـ VM snapshot وأثره |
| **Snapshot-only jobs / Snapshot orchestration** | إنشاء Snapshots تخزين متسقة مع التطبيقات بجدول، كطبقة RPO قصيرة دون Backup كامل |
| **الاستعادة من Snapshots التخزين** | فتح Snapshot تخزين موجود واستعادة VM أو ملفات أو عناصر تطبيقات منه |
| **النسخ إلى Snapshots ثانوية** | الاستفادة من Replication التخزين نفسه |

**أنظمة التخزين المدعومة.** يتكامل VBR مع أنظمة عدد من المصنعين تكاملاً مدمجاً، ومع غيرها عبر **Universal Storage API** بإضافات يقدمها المصنعون (ويجب تثبيت إضافة الـ Universal Storage API على كل عقدة إذا كان الـ Backup Server في High Availability cluster). القائمة تتغير بين الإصدارات، فراجعها في صفحة Storage System Integration لإصدارك قبل التصميم.

**المتطلبات العامة:** أن يرى الـ Backup Proxy الـ Storage snapshots (اتصال SAN أو NFS بالتخزين)، واعتماد لإدارة نظام التخزين، وأن تكون الـ Datastores على Volumes من نظام مدعوم. ويختلف الدعم بين vSphere وHyper-V وحسب نوع الاتصال، فتحقق من القيود لكل منصة.

```mermaid
sequenceDiagram
    participant VBR as Backup Server
    participant VC as vCenter
    participant ST as نظام التخزين
    participant PX as Backup Proxy
    VBR->>VC: VM snapshot (+ AAP)
    VBR->>ST: Storage snapshot للـ Volume
    VBR->>VC: حذف الـ VM snapshot (بعد ثوانٍ)
    ST-->>PX: تقديم الـ Snapshot عبر SAN / NFS
    PX->>PX: قراءة ومعالجة ونقل إلى الـ Repository
    VBR->>ST: حذف الـ Storage snapshot
```

#### مثال عملي

قاعدة بيانات بحجم 6 TB على VM في vSphere، وكل Backup ليلي يسبب «تجمداً» قصيراً للتطبيق عند حذف الـ VM snapshot لأن ملف التغييرات يكبر خلال ساعات القراءة. الحل: نضيف نظام التخزين من *Storage Infrastructure → Add Storage* باعتماد إداري، ونتحقق أن الـ Proxy متصل بالـ SAN ويرى الـ LUNs، ثم نفعّل في الـ Job (*Storage → Advanced → Integration*) خيار *Enable backup from storage snapshots*. وفي الـ Session التالية نقارن عمر الـ VM snapshot: كان ساعات، وصار ثوانٍ.

```text
Session BJ-DB-NIGHTLY   (representative)
VM snapshot created 22:00:03 — removed 22:00:41
Storage snapshot used: VOL_DB01_snap_2200   Transport: Direct SAN (storage snapshot)
```

ونضيف Snapshot-only job كل ساعتين خلال النهار، فيصبح لدينا RPO ساعتين من Snapshots التخزين، مع Backup ليلي إلى Repository Immutable للتاريخ والحماية.

#### الأخطاء الشائعة

- الظن أن Snapshots التخزين وحدها «Backup»؛ هي على النظام نفسه، فإن فُقد النظام أو اختُرق فُقدت معه.
- تفعيل التكامل دون أن يرى الـ Proxy الـ SAN، فيعود الـ Job بصمت إلى طرق نقل أخرى ويفقد الفائدة.
- استخدام اعتماد إداري كامل لنظام التخزين بدلاً من حساب بأقل صلاحيات يسمح بالـ Snapshots فقط.
- نسيان إضافة الـ Universal Storage API على كل العقد في الـ HA cluster.
- عدم مراجعة قائمة الأنظمة المدعومة لإصدار VBR قبل الشراء أو التصميم.

#### استكشاف الأعطال

- **الـ Job لا يستخدم Storage snapshot:** راجع سجل الـ Session: هل فشل إنشاء الـ Snapshot؟ هل الـ Proxy لا يرى الـ LUN؟ هل الـ Volume من نظام مدعوم؟
- **فشل الاتصال بنظام التخزين:** الاعتماد، والـ Port الإداري، والشهادة.
- **Rescan للتخزين لا يكتشف الـ Volumes:** صلاحيات الحساب، أو الـ Volumes غير مقدمة للـ Hosts.
- **Snapshots تخزين يتيمة:** فشل الحذف بعد الـ Job؛ احذفها يدوياً بعد التأكد وراجع السجل.
- **بطء القراءة:** مسار الـ SAN أو الـ Multipathing على الـ Proxy.

#### نقاط مهمة للامتحان

هذه النقاط للمقابلات ولأي امتحان قادم يتناول التكامل مع التخزين:

- **Backup from Storage Snapshots** يجعل عمر الـ **VM snapshot** ثوانٍ، والـ Proxy يقرأ من الـ **Storage snapshot**.
- يتطلب أن يرى الـ **Proxy** الـ Storage snapshots عبر **SAN أو NFS**.
- **Universal Storage API** يوسع التكامل بإضافات من المصنعين.
- Snapshots التخزين **ليست بديلاً عن الـ Backup**؛ هي على النظام نفسه.

#### أسئلة مراجعة

1. ما المشكلة التي يحلها Backup from Storage Snapshots؟
   <details><summary>الإجابة</summary>طول عمر الـ VM snapshot أثناء قراءة VMs كبيرة كثيفة الكتابة، وما يسببه من نمو ملف التغييرات وثقل حذفه وتجمد قصير للـ VM. التكامل يحذف الـ VM snapshot بعد ثوانٍ ويقرأ من Storage snapshot.</details>
2. ما شرط الـ Proxy في هذا التكامل؟
   <details><summary>الإجابة</summary>أن يستطيع الوصول إلى الـ Storage snapshots عبر SAN أو NFS (أي اتصال مباشر بالتخزين) ليقرأ منها.</details>
3. هل تكفي Snapshot-only jobs كل ساعتين لحماية قاعدة بيانات؟
   <details><summary>الإجابة</summary>لا؛ تحسّن الـ RPO لكنها على نظام التخزين نفسه، فلا تحمي من فقد النظام أو اختراقه. يجب الإبقاء على Backup إلى Repository منفصل ونسخة Immutable.</details>
4. ما دور Universal Storage API؟
   <details><summary>الإجابة</summary>API عامة (Framework) تسمح للمصنعين بتقديم إضافات تكامل لأنظمتهم مع VBR، فتتوسع قائمة الأنظمة المدعومة دون انتظار تكامل مدمج.</details>
5. كيف تعرف من سجل الـ Session أن الـ Job استخدم Storage snapshot؟
   <details><summary>الإجابة</summary>يظهر في تفاصيل الـ Session إنشاء الـ Storage snapshot ووضع النقل المستخدم، ويكون عمر الـ VM snapshot ثوانٍ بين الإنشاء والحذف.</details>

#### اللابات وبنك الأسئلة

- لا يوجد Lab مخصص للتكامل مع التخزين (يتطلب نظام تخزين مدعوماً)؛ أقرب Lab هو [Lab 03-01: Hyper-V VM Backup with Application-Aware Processing](../../../veeam/03-backup-jobs-and-agents/labs/vbr-lab-03-01-hyperv-and-agent-backup/README.md) — المستوى المتوسط، لفهم دورة الـ Checkpoint والقراءة التي يختصرها التكامل.
- الوحدة النظرية: [وحدة 03: Backup Jobs and Agents](../../../veeam/03-backup-jobs-and-agents/README.md) (القسم 1).
- أقسام مرتبطة: [1.2 المكونات وأوضاع النقل](01-strategy-and-components.md#topic-1.2) و[1.4 Backup Job](02-backup-jobs.md#topic-1.4).
- لا يوجد بنك أسئلة مخصص لهذا الموضوع لأنه خارج المنهج الحالي.

<a id="legacy-veeamzip-quick-backup"></a>
### L1.5 — النسخ الفوري خارج الجدول: VeeamZIP وQuick Backup ونسخ الـ Backups وتصديرها (VeeamZIP, Quick Backup, copy and export backup)

#### الشرح

> **من مناهج سابقة:** كانت هذه العمليات اليدوية تُشرح في تدريب VMCE السابق ضمن «النسخ عند الطلب». في v13 تظهر ضمنياً في صلاحيات الأدوار (Backup Operator ينشئ VeeamZIP ويصدر الـ Backups وينسخها) وفي Incident API (Quick Backup)، دون هدف مخصص.

**لماذا نحتاج نسخاً خارج الجدول؟** لأن الحياة لا تنتظر الـ Job الليلي: تحديث خطير لنظام ERP بعد ساعة، أو VM ستُحذف ونريد أرشفتها مرة أخيرة، أو فريق الأمن يريد نقطة حديثة لـ Server مشبوه الآن، أو مدقق يطلب نسخة مستقلة لنقطة معينة.

**VeeamZIP.** ينشئ **Full مستقلة** (ملف `.vbk` واحد) لـ VM أو أكثر فوراً، دون Job ولا جدول. تختار الوجهة (Repository، أو مجلد محلي على الـ Backup Server، أو مشاركة شبكية)، ومستوى الضغط، والتشفير، والـ AAP، وخيار حذف الملف تلقائياً بعد مدة. وتظهر النتائج تحت *Backups → Disk (Exported)*. ومن القيود الموثقة: لا تطبق عليه قواعد Throttling الخاصة بالـ Repository، ولا يمكن استخدام Cloud Connect repository هدفاً له. ويمكن الاستعادة منه بالقائمة المعتادة، أو بفتح الملف مباشرة على جهاز مثبت عليه VBR.

**Quick Backup.** ينشئ نقطة **Incremental** إضافية عند الطلب لـ VM **محمية أصلاً** بـ Backup Job على الـ Backup Server ولها نقطة Full: يطلق VBR الـ Job الذي يحميها لإنشاء نقطة لهذه الـ VM فقط في سلسلتها. فإن لم يوجد Job يحميها أو لم توجد Full تفشل المهمة. وإن كانت الـ VM في أكثر من Job يُطلق الـ Job الذي أنشأ أحدث نقطة. وهو أيضاً ما يطلقه **Incident API** تلقائياً عند حدث أمني إذا فُعّل الخيار (الموضوع 1.11).

**Copy backup وExport backup:**

| العملية | ماذا تفعل | متى |
|---|---|---|
| **Copy backup** | تنسخ سلسلة Backup موجودة إلى Repository آخر أو مجلد | نقل يدوي أو نسخة لمرة واحدة |
| **Export backup** | تنشئ من نقاط مختارة ملف `.vbk` مستقلاً (Full مركّبة) يمكن أن يحمل Retention خاصاً | تسليم نقطة لمدقق، أو أرشفة نقطة محددة، أو نقلها إلى بيئة أخرى |
| **Move backup** | تنقل سلسلة Job إلى Repository آخر وتحدث الـ Job ليكتب هناك | إعادة تنظيم المخازن أو إخلاء Repository |

**الصلاحيات:** هذه العمليات متاحة لـ **Backup Operator** (تشغيل الـ Jobs، والتصدير، والنسخ، وVeeamZIP) ولـ Backup Administrator. وتذكر أن ملف VeeamZIP في مجلد محلي أو مشاركة قد يكون **خارج حماية الـ Immutability** إلا إذا وجهته إلى Repository Immutable، وأن تشفيره بكلمة مرور تُحفظ مسؤوليتك.

```mermaid
flowchart TD
    A["أحتاج نسخة الآن"] --> B{"هل الـ VM محمية بـ Job ولها Full؟"}
    B -- "نعم، وأريد نقطة في السلسلة نفسها" --> QB["Quick Backup<br/>Incremental في سلسلة الـ Job"]
    B -- "لا، أو أريد ملفاً مستقلاً" --> VZ["VeeamZIP<br/>Full مستقلة .vbk"]
    A --> C{"أريد نقطة موجودة كملف مستقل؟"}
    C -- "نعم" --> EX["Export backup"]
```

#### مثال عملي

ثلاث حالات في يوم واحد:

1. **تحديث ERP بعد ساعة** والـ VM `ERP01` محمية بـ `BJ-HV-DAILY`: Quick Backup من الـ Console (Inventory → ERP01 → Quick Backup)، فتُضاف نقطة Incremental في السلسلة خلال دقائق.
2. **VM قديمة ستُحذف** وليست في أي Job: VeeamZIP إلى `HARD-REPO-01` مع تشفير وخيار حذف تلقائي بعد ثلاث سنوات حسب Policy الأرشفة.
3. **مدقق يطلب نقطة نهاية السنة لـ `SQL01`**: Export backup للنقطة المحددة إلى ملف `.vbk` مستقل مشفر بكلمة مرور منفصلة تُسلَّم بقناة أخرى.

```powershell
# VeeamZIP لـ VM على Hyper-V (كلمة المرور تُقرأ بأمان)
$vm  = Find-VBRHvEntity -Name 'OLDAPP01'
$key = Add-VBREncryptionKey -Password (Read-Host -AsSecureString -Prompt 'Archive password') -Description 'OLDAPP01 archive'
Start-VBRZip -Entity $vm -BackupRepository (Get-VBRBackupRepository -Name 'HARD-REPO-01') -Compression 5 -EncryptionKey $key
```

```text
VeeamZIP OLDAPP01   Success   Full: OLDAPP01_2026-12-30.vbk   (representative)
```

#### الأخطاء الشائعة

- استخدام VeeamZIP كبديل عن Jobs مجدولة؛ لا Retention منظم ولا GFS ولا مراقبة جيدة.
- حفظ ملفات VeeamZIP على قرص الـ Backup Server المحلي ثم فقدانها مع الـ Server.
- محاولة Quick Backup لـ VM ليست في أي Job أو بلا Full؛ يفشل بالرسالة «No full backup found».
- نسيان كلمة مرور تشفير ملف VeeamZIP أو Export، فيضيع الأرشيف.
- منح Backup Operator لأشخاص كثيرين دون إدراك أنه يستطيع تصدير ونسخ الـ Backups، أي إخراج البيانات.

#### استكشاف الأعطال

- **Quick Backup يفشل:** تحقق من وجود Job يحمي الـ VM على الـ Backup Server نفسه ووجود نقطة Full في سلسلته.
- **VeeamZIP لا يظهر في الـ Console:** ابحث تحت *Backups → Disk (Exported)*، أو استورده إن كان في مجلد خارجي.
- **VeeamZIP بطيء ويؤثر على الـ Repository:** لا تطبق عليه قواعد الـ Throttling؛ جدوله في وقت هادئ.
- **فشل VeeamZIP إلى Cloud Connect:** غير مدعوم؛ استخدم Repository محلياً ثم Backup Copy.
- **الملف المصدر لا يُفتح على جهاز آخر:** يحتاج جهازاً عليه VBR، وكلمة المرور إن كان مشفراً.

#### نقاط مهمة للامتحان

هذه النقاط للمقابلات ولأي امتحان قادم يتناول النسخ عند الطلب:

- **VeeamZIP** = **Full مستقلة** فورية بلا Job، وتظهر تحت **Disk (Exported)**، ولا تقبل **Cloud Connect** هدفاً.
- **Quick Backup** = **Incremental** عند الطلب لـ VM **محمية بـ Job ولها Full**.
- **Export backup** ينشئ ملفاً مستقلاً من نقاط مختارة، و**Copy/Move backup** ينقلان السلاسل.
- **Backup Operator** يستطيع VeeamZIP والتصدير والنسخ، و**Incident API** يمكنه إطلاق **Quick Backup**.

#### أسئلة مراجعة

1. ما الفرق الجوهري بين VeeamZIP وQuick Backup؟
   <details><summary>الإجابة</summary>VeeamZIP ينشئ Full مستقلة خارج أي سلسلة ولا يحتاج Job. Quick Backup ينشئ Incremental داخل سلسلة الـ Job الذي يحمي الـ VM، ويتطلب وجود هذا الـ Job ونقطة Full.</details>
2. VM ستُحذف نهائياً وليست في أي Job، وتريد أرشفتها مرة أخيرة. ماذا تستخدم؟
   <details><summary>الإجابة</summary>VeeamZIP إلى Repository آمن (ويفضل Immutable)، مع تشفير ومدة احتفاظ مناسبة.</details>
3. لماذا فشل Quick Backup برسالة «No full backup found»؟
   <details><summary>الإجابة</summary>لأن الـ VM لا تملك نقطة Full في سلسلة الـ Job الذي يحميها (أو لا يحميها Job أصلاً)، وQuick Backup ينشئ Incremental فيحتاج Full أساساً.</details>
4. أي دور يسمح بإنشاء VeeamZIP دون صلاحيات إدارية كاملة؟
   <details><summary>الإجابة</summary>Backup Operator: يشغل الـ Jobs الموجودة ويوقفها ويصدر الـ Backups وينسخها وينشئ VeeamZIP.</details>
5. مدقق يطلب نقطة محددة كملف مستقل. ما العملية المناسبة؟
   <details><summary>الإجابة</summary>Export backup للنقطة المحددة إلى ملف .vbk مستقل، مع تشفير بكلمة مرور تُسلَّم بقناة منفصلة.</details>

#### اللابات وبنك الأسئلة

- لا يوجد Lab مخصص لـ VeeamZIP؛ أقرب Lab هو [Lab 06-03: Ransomware and Lost-Key Incident Drill](../../../veeam/06-security-monitoring-and-automation/labs/vbr-lab-06-03-ransomware-and-key-loss-incident-drill/README.md) — المستوى المتقدم، حيث يظهر Quick Backup عبر Incident API.
- الوحدة النظرية: [وحدة 06: Security, Monitoring and Automation](../../../veeam/06-security-monitoring-and-automation/README.md).
- أقسام مرتبطة: [1.10 الأدوار](04-resilience-and-security.md#topic-1.10) و[1.11 Incident API](04-resilience-and-security.md#topic-1.11).
- لا يوجد بنك أسئلة مخصص لهذا الموضوع لأنه خارج المنهج الحالي.
