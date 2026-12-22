## الفصل 5 — التخزين وخدمات الملفات (Manage storage and file services)

الملفات المشتركة أقدم خدمة في أي شبكة Windows، وأكثرها حضوراً في تذاكر الدعم: «لا أستطيع فتح المجلد»، «امتلأ القرص»، «اختفى الملف»، «الفرع بطيء». يتناول هذا الفصل الطبقات الثلاث لهذه الخدمة كما يراها مسؤول Windows Server الهجين اليوم. يبدأ الهدف الأول (5.1) من السحابة: مشاركات Azure Files وصلاحياتها المبنية على الهوية، ثم Azure File Sync الذي يجعل خادم الفرع ذاكرة مؤقتة (Cache) لمشاركة في Azure، ومراقبته، وطرق الترحيل إليه من DFS Replication ومن خوادم الملفات التقليدية. ويعود الهدف الثاني (5.2) إلى الخادم المحلي: صلاحيات المشاركة وNTFS، وإدارة الحصص وتصنيف الملفات بـ FSRM، ومساحات أسماء DFS ونسخها المتماثل، وSMB عبر QUIC للوصول الآمن من الإنترنت دون VPN، ثم إعدادات SMB الأمنية وإدارتها.

أما الهدف الثالث (5.3) فينزل إلى ما تحت الملفات: الأقراص ووحداتها، وStorage Spaces وStorage Spaces Direct، والنسخ المتماثل على مستوى الكتل بـ Storage Replica، وإزالة التكرار، وSMB Direct عبر RDMA، وجودة خدمة التخزين (Storage QoS)، والاختيار بين NTFS وReFS، وiSCSI، وأخيراً تشفير الوحدات بـ BitLocker واستعادتها عند ضياع المفتاح. الخيط الذي يربط الفصل كله سؤالان يتكرران في الامتحان: **أين يجب أن تعيش البيانات** (محلياً، في Azure، أو في الاثنين معاً)، و**أي طبقة تتحكم في الوصول والأداء والحماية** (الشبكة، أو المشاركة، أو نظام الملفات، أو التخزين نفسه). إذا عرفت في كل سيناريو أي طبقة هي المسؤولة، فستعرف الإجابة غالباً قبل قراءة الخيارات.

<a id="topic-5.1.a"></a>
### 5.1.a — إنشاء مشاركات Azure Files وإدارتها (Create and manage Azure file shares)

#### الشرح

يقع هذا الموضوع تحت الهدف 5.1 «إعداد Azure Files وإدارتها». **ملفات Azure (Azure Files)** خدمة مُدارة بالكامل تقدم مشاركات ملفات في السحابة يمكن الوصول إليها ببروتوكول **SMB** من Windows وLinux وmacOS، أو ببروتوكول **NFS 4.1** من Linux، أو عبر واجهة REST. الفكرة الأساسية: لا يوجد خادم ملفات تديره أنت؛ Microsoft تدير التخزين والتوافر والتحديثات، وأنت تدير المشاركة وحجمها وشبكتها وصلاحياتها. ومسار المشاركة عبر SMB يأخذ الشكل `\\<storage-account>.file.core.windows.net\<share>`.

**حساب التخزين (Storage account)** هو الحاوية التي تُنشأ فيها المشاركات في نموذج الإدارة الكلاسيكي، وتُطبق عليه إعدادات مشتركة لكل مشاركاته: التكرار، والشبكة، والتشفير، وطريقة المصادقة. اسمه فريد على مستوى Azure كله، من 3 إلى 24 حرفاً صغيراً ورقماً فقط. ويوجد نوعان مهمان هنا:

| نوع الحساب | الوسيط | الاستخدام |
|---|---|---|
| الحساب العام v2 (StorageV2 / general-purpose v2) | أقراص HDD (المستوى القياسي Standard) | مشاركات الأقسام العامة والأرشيف ومعظم الأحمال الهجينة |
| حساب FileStorage | أقراص SSD (المستوى المميز Premium) | أحمال حساسة للزمن: قواعد بيانات، وملفات تعريف المستخدمين FSLogix، وNFS |

وتقدم Microsoft حديثاً نموذج إدارة ثانياً تُنشأ فيه المشاركة مورداً مستقلاً دون حساب تخزين (موفر الموارد Microsoft.FileShares)، لكن الامتحان والمواد الحالية ما زالت تبني على النموذج الكلاسيكي، لذلك نعتمده في هذا القسم.

**نماذج الفوترة ومستويات الوصول:** في **الدفع حسب الاستخدام (Pay-as-you-go)** على HDD تدفع مقابل البيانات المخزنة والعمليات (Transactions)، وتختار لكل مشاركة **مستوى وصول (Access tier)**: **مُحسّن للعمليات (Transaction optimized)** وفيه أعلى سعر للتخزين وأقل سعر للعمليات، و**ساخن (Hot)** للأحمال النشطة العادية، و**بارد (Cool)** وفيه أرخص تخزين وأغلى عمليات، ويناسب الأرشيف. المستويات الثلاثة على العتاد نفسه، والفرق في التسعير فقط، ويمكن تغيير المستوى لاحقاً. وفي **النموذج المُجهّز (Provisioned)** تحدد مسبقاً السعة، وفي الإصدار الثاني (Provisioned v2) تحدد معها عدد عمليات الإدخال والإخراج في الثانية (IOPS) والإنتاجية (Throughput) بشكل منفصل، فتدفع مقابل ما حجزته لا مقابل ما استهلكته. مشاركات SSD تعمل بالنموذج المُجهّز دائماً. والنصيحة العملية المعروفة: أثناء الترحيل الأولي ابدأ بمستوى Transaction optimized لأن عمليات النسخ الكثيرة لا تمثل الاستخدام الحقيقي، ثم غيّر المستوى بعد أن تقيس الاستخدام الفعلي.

**التكرار (Redundancy):** يحدد عدد نسخ البيانات ومكانها:

- **LRS:** ثلاث نسخ داخل مركز بيانات واحد.
- **ZRS:** ثلاث نسخ موزعة على مناطق توافر (Availability zones) مختلفة في الإقليم نفسه.
- **GRS وGZRS:** نسخ إضافية غير متزامنة إلى إقليم مقترن بعيد.

مشاركات SSD تدعم LRS وZRS فقط. ولا تدعم Azure Files خيارات القراءة من الإقليم الثانوي (RA-GRS)، فالنسخة الثانوية تُستخدم بعد تجاوز الفشل (Failover) فقط.

**الحدود الأساسية:** أقصى حجم للملف الواحد 4 TiB. وأقصى حجم للمشاركة 100 TiB في الدفع حسب الاستخدام، ويصل في النموذج المُجهّز إلى سعة أكبر حسب نوع المشاركة والإصدار. أما خاصية «المشاركات الكبيرة (Large file shares)» فهي إعداد قديم كان يرفع الحد من 5 TiB، وكل المشاركات الحديثة تتجاوزه تلقائياً. **حصة المشاركة (Quota)** تحدد الحجم الأقصى الذي يراه العميل، وفي النموذج المُجهّز تساوي السعة المحجوزة.

**الشبكة:** يتصل عميل SMB عبر المنفذ **TCP 445**. وكثير من مزودي الإنترنت والشبكات المنزلية يحجبون هذا المنفذ، لذلك فالحلول المعتادة للوصول من المكاتب: VPN موقع إلى موقع أو ExpressRoute، أو **نقطة نهاية خاصة (Private endpoint)** تعطي الحساب عنواناً خاصاً داخل الشبكة الافتراضية مع منطقة DNS `privatelink.file.core.windows.net`، أو تجنب المسألة كلها بـ Azure File Sync (5.1.c) الذي يتصل عبر HTTPS 443. وعلى النقطة العامة يمكن تقييد الوصول بجدار حماية الحساب: قواعد شبكات افتراضية (Service endpoints) وقواعد عناوين IP. وخيار **«النقل الآمن مطلوب» (Secure transfer required)** يجبر SMB على استخدام الإصدار 3.x مع التشفير ويجبر REST على HTTPS، وهو مفعل افتراضياً في الحسابات الجديدة.

**حماية البيانات:** ثلاث أدوات يجب أن تفرق بينها:

1. **لقطات المشاركة (Share snapshots):** نسخة للقراءة فقط على مستوى المشاركة كلها في لحظة معينة، تزايدية (Incremental) تحفظ التغييرات فقط، وحدها الأقصى 200 لقطة للمشاركة الكلاسيكية. ويراها مستخدم Windows في تبويب **Previous Versions** فيستعيد ملفاً بنفسه.
2. **الحذف المؤقت (Soft delete):** إعداد على مستوى الحساب يحفظ المشاركة المحذوفة كاملة مع لقطاتها مدةً تحددها (من يوم إلى 365 يوماً)، ويمكن استرجاعها بـ Undelete. وهو مفعل افتراضياً للحسابات الجديدة. لاحظ أنه يحمي من حذف **المشاركة**، لا من حذف ملف داخلها؛ الملف تعيده اللقطة.
3. **Azure Backup:** يجدول اللقطات ويدير الاحتفاظ اليومي والأسبوعي والشهري والسنوي، ويضع قفل حذف (Resource lock) على الحساب.

**طرق المصادقة للوصول:** مفتاح حساب التخزين (Storage account key) يعطي صلاحية كاملة على كل المشاركات كأنه حساب مسؤول أعلى (Superuser)، والأفضل المصادقة المبنية على الهوية التي يشرحها القسم [5.1.b](#topic-5.1.b).

```mermaid
flowchart TD
    SA["حساب التخزين stcorpfiles01<br/>تكرار ZRS - شبكة - تشفير"] --> S1["مشاركة finance<br/>Transaction optimized - حصة 1 TiB"]
    SA --> S2["مشاركة archive<br/>Cool"]
    S1 --> SN["لقطات المشاركة<br/>Previous Versions"]
    SA --> SD["الحذف المؤقت للمشاركات<br/>14 يوماً"]
    C1["عميل Windows في المكتب"] -- "SMB 3.x على TCP 445<br/>عبر VPN ونقطة نهاية خاصة" --> SA
```

#### مثال عملي

المطلوب: حساب تخزين قياسي بتكرار ZRS في إقليم West Europe، فيه مشاركة `finance` بحصة 1 TiB ومستوى Transaction optimized أثناء الترحيل، ثم تحويلها إلى Hot، وتفعيل الحذف المؤقت لمدة 14 يوماً، ثم ربطها من خادم محلي. ننفذ بوحدة Az في PowerShell 7 بعد `Connect-AzAccount`:

```powershell
$rg  = 'rg-files-weu'
$loc = 'westeurope'
$sa  = 'stcorpfiles01'

New-AzResourceGroup -Name $rg -Location $loc
New-AzStorageAccount -ResourceGroupName $rg -Name $sa -Location $loc `
    -Kind StorageV2 -SkuName Standard_ZRS -EnableHttpsTrafficOnly $true -MinimumTlsVersion TLS1_2

New-AzRmStorageShare -ResourceGroupName $rg -StorageAccountName $sa -Name 'finance' `
    -AccessTier TransactionOptimized -QuotaGiB 1024

# Soft delete for file shares (account level)
Update-AzStorageFileServiceProperty -ResourceGroupName $rg -StorageAccountName $sa `
    -EnableShareDeleteRetentionPolicy $true -ShareRetentionDays 14

# After the migration: change the tier and check the result
Update-AzRmStorageShare -ResourceGroupName $rg -StorageAccountName $sa -Name 'finance' -AccessTier Hot
Get-AzRmStorageShare -ResourceGroupName $rg -StorageAccountName $sa -Name 'finance' |
    Select-Object Name, AccessTier, QuotaGiB
```

مخرجات تمثيلية للأمر الأخير:

```text
Name    AccessTier QuotaGiB
----    ---------- --------
finance Hot            1024
```

المكافئ بـ Azure CLI لإنشاء مشاركة ثانية للأرشيف:

```bash
az storage share-rm create --resource-group rg-files-weu --storage-account stcorpfiles01 \
  --name archive --quota 2048 --access-tier Cool
```

قبل الربط من الخادم المحلي `FS01` نختبر المنفذ، ثم نربط بهوية المستخدم المسجل (بعد إعداد المصادقة بالهوية في 5.1.b) دون كتابة أي مفتاح:

```powershell
Test-NetConnection -ComputerName stcorpfiles01.file.core.windows.net -Port 445
New-PSDrive -Name F -PSProvider FileSystem -Root '\\stcorpfiles01.file.core.windows.net\finance' -Persist
```

```text
ComputerName     : stcorpfiles01.file.core.windows.net
RemoteAddress    : 10.20.1.5
RemotePort       : 445
TcpTestSucceeded : True
```

المخرجات تمثيلية؛ العنوان الخاص `10.20.1.5` يدل على أن الاسم يُحل إلى نقطة النهاية الخاصة لا إلى العنوان العام. ولإنشاء لقطة يدوية من البوابة: **Storage accounts > stcorpfiles01 > File shares > finance > Snapshots > + Add snapshot**.

#### الأخطاء الشائعة

- **اختيار حساب StorageV2 لحمل يحتاج SSD أو NFS**؛ مشاركات SSD تحتاج حساب FileStorage، ولا يمكن تحويل نوع الحساب لاحقاً، فيلزم حساب جديد وترحيل.
- **ترك مستوى Cool على مشاركة نشطة جداً**، فتكلف العمليات أكثر مما وفره التخزين الرخيص.
- **الظن أن الحذف المؤقت يعيد ملفاً حُذف من داخل المشاركة**؛ هو يحمي المشاركة نفسها، والملف تعيده اللقطات أو Azure Backup.
- **محاولة الربط من شبكة يحجب مزودها المنفذ 445** ثم البحث عن الخطأ في الصلاحيات.
- **توزيع مفتاح حساب التخزين على المستخدمين** لتسهيل الربط؛ المفتاح يتجاوز كل صلاحيات NTFS.
- **نسيان منطقة DNS الخاصة** بعد إنشاء نقطة نهاية خاصة، فيبقى الاسم يُحل إلى العنوان العام المحجوب بجدار الحماية.

#### استكشاف الأعطال

1. **خطأ الشبكة 53 أو 67 عند الربط:** ابدأ بـ `Test-NetConnection -Port 445`. إذا فشل فالمشكلة في المسار (مزود الإنترنت، أو جدار حماية الحساب، أو DNS)، وليست في الصلاحيات.
2. **خطأ «Access is denied» (5) أو 1326:** راجع طريقة المصادقة: هل الحساب مُعد لمصادقة الهوية؟ وهل للمستخدم دور على مستوى المشاركة؟ وهل خيار «Secure transfer required» مفعل بينما العميل قديم لا يدعم تشفير SMB 3؟
3. **الاسم يُحل إلى عنوان عام رغم وجود نقطة نهاية خاصة:** نفذ `Resolve-DnsName stcorpfiles01.file.core.windows.net` وتأكد من وجود سجل CNAME إلى `privatelink` ومن أن خوادم DNS المحلية تعيد توجيه هذه المنطقة إلى Azure.
4. **خطأ امتلاء المشاركة:** قارن الاستخدام بالحصة من صفحة المشاركة، وارفع الحصة بـ `Update-AzRmStorageShare -QuotaGiB`.
5. **مشاركة محذوفة:** من صفحة **File shares** فعّل عرض المشاركات المحذوفة واستعدها إن كانت ضمن مدة الاحتفاظ.

#### نقاط مهمة للامتحان

- StorageV2 لمشاركات HDD القياسية، وFileStorage لمشاركات SSD المميزة؛ وNFS 4.1 للمشاركات المميزة أساساً.
- مستويات الوصول في الدفع حسب الاستخدام: Transaction optimized وHot وCool، على العتاد نفسه والفرق في السعر.
- SMB يحتاج TCP 445 صادراً؛ إذا كان محجوباً فالحل VPN أو ExpressRoute مع نقطة نهاية خاصة، أو Azure File Sync عبر 443.
- أقصى ملف 4 TiB، وأقصى مشاركة في الدفع حسب الاستخدام 100 TiB، وحتى 200 لقطة لكل مشاركة.
- الحذف المؤقت يحمي المشاركة من الحذف، واللقطات تظهر للمستخدمين في Previous Versions.
- خيارات التكرار LRS وZRS وGRS وGZRS، ولا قراءة من الإقليم الثانوي.

#### أسئلة مراجعة

1. قسم الهندسة يريد مشاركة لملفات التعريف FSLogix بزمن استجابة منخفض جداً. ما نوع حساب التخزين المناسب؟
   <details><summary>الإجابة</summary>حساب FileStorage بمشاركات SSD (Premium)، لأن ملفات التعريف حمل كثيف العمليات حساس للزمن، ومشاركات HDD في حساب StorageV2 لا تقدم الأداء نفسه.</details>
2. نقلت 20 TiB من الأرشيف إلى مشاركة على مستوى Cool، فارتفعت الفاتورة في شهر الترحيل ارتفاعاً كبيراً. لماذا، وما التوصية؟
   <details><summary>الإجابة</summary>لأن الترحيل ينفذ عدداً هائلاً من عمليات الكتابة، وعمليات المستوى Cool هي الأغلى. التوصية أن يتم الترحيل على Transaction optimized ثم يُغير المستوى إلى Cool بعد انتهائه.</details>
3. مستخدم حذف ملفاً من المشاركة `finance` أمس، والحذف المؤقت مفعل على الحساب. هل يكفي ذلك لاسترجاع الملف؟
   <details><summary>الإجابة</summary>لا. الحذف المؤقت يحمي المشاركة كلها من الحذف. استرجاع ملف واحد يتم من لقطة مشاركة (Previous Versions) أو من نسخة Azure Backup، فإن لم توجد لقطة فلا يُسترجع الملف.</details>
4. فشل الربط من الفرع، و`Test-NetConnection` على المنفذ 445 يعطي `TcpTestSucceeded : False`. ما الخطوة التالية الصحيحة؟
   <details><summary>الإجابة</summary>عالج مسار الشبكة لا الصلاحيات: تحقق من حجب المزود أو جدار الحماية للمنفذ 445، ومن جدار حماية حساب التخزين، ومن حل الاسم. الحل الدائم VPN مع نقطة نهاية خاصة أو Azure File Sync عبر HTTPS.</details>
5. تحتاج المشاركة إلى البقاء متاحة إذا تعطلت منطقة توافر كاملة في الإقليم، دون نسخ إلى إقليم آخر. أي تكرار تختار؟
   <details><summary>الإجابة</summary>ZRS، لأنه يوزع ثلاث نسخ متزامنة على مناطق توافر مختلفة داخل الإقليم نفسه. LRS يبقى داخل مركز بيانات واحد، وGRS يضيف إقليماً آخر لم يُطلب.</details>

#### اللابات وبنك الأسئلة

- لا يوجد في المستودع حالياً لاب مرتبط بهذا الموضوع (يتطلب اشتراك Azure)، ولا بنك أسئلة له.
- أقرب وحدة: [وحدة 04-01: تخزين الملفات وصلاحياتها](../../../windows-server/04-infrastructure-services/01-file-storage-and-permissions/README.md) لأساسيات المشاركات وSMB.
- القسم [3.2.a](03-virtual-machines.md#topic-3.2.a) عن تخزين الأجهزة الافتراضية في Azure، والقسم [5.1.c](#topic-5.1.c) عن Azure File Sync.

<a id="topic-5.1.b"></a>
### 5.1.b — إدارة صلاحيات مشاركات Azure Files (Manage permissions for Azure file shares)

#### الشرح

يقع هذا الموضوع تحت الهدف 5.1 «إعداد Azure Files وإدارتها». الصلاحيات في Azure Files تشبه خادم الملفات المحلي في أنها **طبقتان**، لكن الطبقة العليا تُدار من Azure لا من خصائص المشاركة:

1. **صلاحيات مستوى المشاركة (Share-level permissions):** تُمنح بأدوار **Azure RBAC** على المشاركة أو على الحساب، وتحدد من يستطيع الوصول إلى المشاركة عبر SMB أصلاً، وبأي قدرة.
2. **صلاحيات المجلدات والملفات:** قوائم **Windows ACLs** التقليدية (صلاحيات NTFS) المخزنة مع الملفات، وتُعدّل بـ File Explorer أو `icacls` كأنها على خادم عادي.

الصلاحية الفعلية هي **الأشد تقييداً** بين الطبقتين، تماماً كالعلاقة بين صلاحيات المشاركة وNTFS محلياً.

**لماذا تحتاج مصدر هوية؟** حتى يعرف Azure Files من هو المستخدم الذي يطلب الملف، يجب أن يحصل العميل على بطاقة Kerberos للحساب. لذلك يُفعل على حساب التخزين مصدر واحد من مصادر **المصادقة المبنية على الهوية (Identity-based authentication)**:

| المصدر | متى يُستخدم | ملاحظات |
|---|---|---|
| AD DS المحلي | الحالة الهجينة المعتادة: مستخدمون في AD DS متزامنون مع Microsoft Entra ID | يُنشأ لحساب التخزين كائن حساب كمبيوتر (أو حساب خدمة) في AD DS، والعميل يحتاج الوصول إلى وحدة تحكم بالمجال |
| Microsoft Entra Domain Services | بيئات لا تملك AD DS محلياً | الأجهزة منضمة إلى مجال Entra Domain Services |
| Microsoft Entra Kerberos | عملاء Windows منضمون إلى Entra أو هجيناً، دون خط رؤية إلى وحدة تحكم | Entra ID يصدر بطاقة Kerberos؛ مناسب للعمل من المنزل |

وفي حالة AD DS يجب أن تكون هويات المستخدمين **متزامنة** إلى Microsoft Entra ID (عبر Entra Connect أو Cloud Sync)، لأن أدوار RBAC تُمنح لهويات Entra، بينما ACLs تعتمد على معرفات الأمان (SIDs) القادمة من AD DS.

**أدوار مستوى المشاركة المدمجة:**

| الدور | ما يمنحه |
|---|---|
| Storage File Data SMB Share Reader | قراءة الملفات والمجلدات عبر SMB |
| Storage File Data SMB Share Contributor | قراءة وكتابة وحذف |
| Storage File Data SMB Share Elevated Contributor | ما سبق مع تعديل قوائم ACLs |
| Storage File Data SMB Admin | وصول إداري يعادل مفتاح الحساب عبر SMB |
| Storage File Data Privileged Reader / Privileged Contributor | قراءة، أو قراءة وكتابة وتعديل ACLs، **متجاوزةً** قوائم ACLs الموجودة |

وهناك أيضاً **الصلاحية الافتراضية على مستوى المشاركة (Default share-level permission)**: بدلاً من منح دور لكل مجموعة، تُمنح قيمة واحدة (Reader أو Contributor أو Elevated Contributor) لكل الهويات المصادَق عليها، ثم يُترك التحكم الدقيق لـ ACLs. وتفيد عندما لا تكون الهويات متزامنة إلى Entra ID، أو مع حسابات الكمبيوتر وحسابات الخدمة المُدارة (gMSA) التي لا تُزامن عادةً.

**تمييز مهم بين مستويي الإدارة والبيانات:** دور مثل **Contributor** أو **Owner** على حساب التخزين هو دور **إدارة (Control plane)**؛ يسمح بإنشاء المشاركات وحذفها وقراءة مفاتيح الحساب، لكنه لا يمنح بحد ذاته صلاحية قراءة الملفات عبر SMB بالهوية. أدوار «Storage File Data…» هي أدوار **بيانات (Data plane)**. لكن انتبه: من يستطيع قراءة المفتاح يستطيع الربط به وتجاوز كل شيء، لذلك عامل دور Contributor على الحساب على أنه صلاحية واسعة، ويمكن منع الوصول بالمفتاح تماماً إذا لم تحتجه.

**ضبط ACLs أول مرة:** المشاركة الجديدة لها ACLs افتراضية على الجذر. يُربط المسؤول المشاركة بهوية تحمل دوراً إدارياً (مثل Storage File Data SMB Admin أو Privileged Contributor)، أو بمفتاح الحساب في الإعداد الأول فقط، ثم يضبط ACLs الجذر والمجلدات بالأسلوب المعروف: إزالة الوراثة غير المرغوبة، ومنح مجموعات AD DS الصلاحيات (مبدأ AGDLP). ويجب أن تكون مجموعات ACLs **مجموعات أمان من AD DS** لأن Azure Files يقيّم SIDs.

**إعدادات أمنية مكملة على مستوى الحساب:** يمكن تقييد إصدارات SMB وطرق المصادقة (مثل Kerberos فقط) وخوارزميات تشفير Kerberos (AES-256 موصى به) وتشفير القناة، من إعدادات أمان مشاركات الملفات في الحساب.

```mermaid
flowchart LR
    U["مستخدم CORP\\sara"] -- "بطاقة Kerberos لـ cifs/stcorpfiles01.file.core.windows.net" --> A["مصدر الهوية<br/>AD DS أو Entra Kerberos"]
    U --> L1{"الطبقة 1: دور RBAC على المشاركة؟"}
    L1 -- "لا يوجد دور ولا صلاحية افتراضية" --> X["Access denied"]
    L1 -- "Contributor مثلاً" --> L2{"الطبقة 2: Windows ACL على المجلد؟"}
    L2 -- "قراءة فقط" --> R["الصلاحية الفعلية: قراءة<br/>(الأشد تقييداً)"]
```

#### مثال عملي

السيناريو: حساب `stcorpfiles01` في المجال `corp.example.com`، والمطلوب أن تقرأ مجموعة `GG-Finance-Read` وتكتب `GG-Finance-Modify` في المشاركة `finance`، وأن يكون الوصول بالهوية فقط.

**1) ضم الحساب إلى AD DS** (من جهاز منضم إلى المجال، بحساب يملك صلاحية إنشاء الكائنات في الوحدة التنظيمية، بعد تنزيل وحدة AzFilesHybrid):

```powershell
Import-Module AzFilesHybrid
Connect-AzAccount
Join-AzStorageAccount -ResourceGroupName 'rg-files-weu' -StorageAccountName 'stcorpfiles01' `
    -DomainAccountType 'ComputerAccount' `
    -OrganizationalUnitDistinguishedName 'OU=AzureFiles,OU=Servers,DC=corp,DC=example,DC=com'

# Verify the AD DS settings on the account
(Get-AzStorageAccount -ResourceGroupName 'rg-files-weu' -Name 'stcorpfiles01').AzureFilesIdentityBasedAuth.DirectoryServiceOptions
```

مخرجات تمثيلية:

```text
AD
```

**2) أدوار مستوى المشاركة** على نطاق المشاركة وحدها:

```bash
SCOPE="/subscriptions/<subscription-id>/resourceGroups/rg-files-weu/providers/Microsoft.Storage/storageAccounts/stcorpfiles01/fileServices/default/fileshares/finance"
az role assignment create --assignee-object-id <GG-Finance-Read-objectId> --assignee-principal-type Group \
  --role "Storage File Data SMB Share Reader" --scope "$SCOPE"
az role assignment create --assignee-object-id <GG-Finance-Modify-objectId> --assignee-principal-type Group \
  --role "Storage File Data SMB Share Contributor" --scope "$SCOPE"
az role assignment create --assignee-object-id <GG-FileAdmins-objectId> --assignee-principal-type Group \
  --role "Storage File Data SMB Share Elevated Contributor" --scope "$SCOPE"
```

**3) ACLs** من خادم منضم إلى المجال، بحساب عضو في `GG-FileAdmins`:

```powershell
New-PSDrive -Name F -PSProvider FileSystem -Root '\\stcorpfiles01.file.core.windows.net\finance'
icacls F:\ /inheritance:r /grant 'CORP\GG-FileAdmins:(OI)(CI)F' 'CORP\GG-Finance-Modify:(OI)(CI)M' 'CORP\GG-Finance-Read:(OI)(CI)RX'
icacls F:\
```

```text
F:\ CORP\GG-FileAdmins:(OI)(CI)(F)
    CORP\GG-Finance-Modify:(OI)(CI)(M)
    CORP\GG-Finance-Read:(OI)(CI)(RX)
Successfully processed 1 files; Failed processing 0 files
```

المخرجات تمثيلية. بعد ذلك يمكن تعطيل الوصول بمفتاح الحساب من إعدادات الحساب (Allow storage account key access) إذا لم يعتمد عليه أي تطبيق.

#### الأخطاء الشائعة

- **منح أدوار RBAC لمجموعات لم تُزامن إلى Entra ID**؛ الدور لا يجد الهوية، فيُرفض المستخدم رغم صحة ACLs. الحل المزامنة أو الصلاحية الافتراضية.
- **الاكتفاء بدور Contributor على الحساب** ظناً أنه يعطي الوصول إلى الملفات؛ الوصول بالهوية عبر SMB يحتاج دوراً من أدوار «Storage File Data».
- **انتظار تطبيق الدور فوراً**؛ قد يستغرق انتشار الدور بعض الوقت، والعميل قد يحمل بطاقة Kerberos قديمة.
- **ضبط ACLs بمجموعات محلية على الخادم** بدلاً من مجموعات المجال، فلا يعرفها Azure Files.
- **ترك كلمة مرور كائن حساب التخزين في AD DS تنتهي** إذا كانت سياسة المجال تفرض تغيير كلمات مرور حسابات الخدمة، فتفشل المصادقة فجأة؛ يجب تدوير كلمة مرور الكائن بالطريقة المدعومة في AzFilesHybrid.

#### استكشاف الأعطال

1. **فشل الربط بالهوية مع نجاحه بالمفتاح:** المشكلة في Kerberos أو RBAC. نفذ `klist get cifs/stcorpfiles01.file.core.windows.net` على العميل؛ فشل الحصول على البطاقة يعني مشكلة في كائن الحساب في AD DS أو في خط الرؤية إلى وحدة التحكم.
2. **وحدة AzFilesHybrid فيها أمر تشخيص** هو `Debug-AzStorageAccountAuth` يفحص الإعداد على الحساب وفي AD DS ويعرض الخطوة الفاشلة.
3. **المستخدم يقرأ ولا يكتب:** قارن الطبقتين: دوره على المشاركة (Reader؟) وACL على المجلد. الأشد تقييداً هو الفعلي.
4. **«Access denied» عند تعديل ACLs:** المستخدم يحتاج Elevated Contributor أو دوراً إدارياً على المشاركة، لا Contributor فقط.
5. **بعد تغيير الأدوار:** اطلب من المستخدم تسجيل الخروج أو نفذ `klist purge` ثم أعد المحاولة.

#### نقاط مهمة للامتحان

- الصلاحيات طبقتان: أدوار RBAC على مستوى المشاركة، ثم Windows ACLs على المجلدات والملفات، والفعلي هو الأشد تقييداً.
- Reader للقراءة، وContributor للقراءة والكتابة والحذف، وElevated Contributor لتعديل ACLs أيضاً.
- الصلاحية الافتراضية على مستوى المشاركة تمنح دوراً لكل الهويات المصادَق عليها، وتفيد للهويات غير المتزامنة.
- AD DS كمصدر هوية يتطلب ضم الحساب بـ `Join-AzStorageAccount` ومزامنة المستخدمين إلى Entra ID.
- Owner وContributor على الحساب أدوار إدارة، ومفتاح الحساب يتجاوز كل ACLs.

#### أسئلة مراجعة

1. مستخدم عضو في مجموعة لها دور Storage File Data SMB Share Contributor، وACL المجلد يمنحه قراءة فقط. ما صلاحيته الفعلية؟
   <details><summary>الإجابة</summary>قراءة فقط، لأن الصلاحية الفعلية هي الأشد تقييداً بين دور مستوى المشاركة وACL المجلد.</details>
2. خدمة تعمل بحساب gMSA في AD DS تحتاج الكتابة في مشاركة Azure، والحساب غير متزامن مع Entra ID. ما الحل؟
   <details><summary>الإجابة</summary>تفعيل الصلاحية الافتراضية على مستوى المشاركة (مثلاً Contributor) لكل الهويات المصادق عليها، ثم منح gMSA الصلاحية المطلوبة في ACL المجلد. أدوار RBAC الفردية لا تُمنح لهوية غير موجودة في Entra ID.</details>
3. فريق الدعم يحتاج تعديل صلاحيات المجلدات داخل المشاركة دون الحصول على مفتاح الحساب. أي دور يُمنح؟
   <details><summary>الإجابة</summary>Storage File Data SMB Share Elevated Contributor، لأنه يسمح بالقراءة والكتابة وتعديل ACLs عبر SMB بالهوية دون كشف مفتاح الحساب.</details>
4. مسؤول يملك دور Contributor على حساب التخزين، فهل يملك فعلياً الوصول إلى الملفات؟
   <details><summary>الإجابة</summary>ليس بهويته عبر SMB، لأن Contributor دور إدارة لا يمنح وصول بيانات. لكنه يستطيع قراءة مفتاح الحساب والربط به، فيحصل على وصول كامل، لذلك يُعد هذا الدور واسعاً، ويمكن تعطيل الوصول بالمفتاح للحد من ذلك.</details>
5. موظفون يعملون من المنزل بأجهزة Windows 11 منضمة هجيناً، ولا يصلون إلى وحدات التحكم دون VPN. أي مصدر هوية يلائمهم؟
   <details><summary>الإجابة</summary>Microsoft Entra Kerberos، لأن Entra ID هو من يصدر بطاقة Kerberos للمشاركة، فلا يحتاج العميل خط رؤية إلى وحدة تحكم في AD DS للحصول على البطاقة.</details>

#### اللابات وبنك الأسئلة

- لا يوجد في المستودع حالياً لاب لصلاحيات Azure Files، ولا بنك أسئلة لهذا الموضوع.
- لفهم طبقتي المشاركة وACLs محلياً: [لاب 04-01: صلاحيات NTFS والمشاركة وABE وFSRM](../../../windows-server/04-infrastructure-services/01-file-storage-and-permissions/labs/win-lab-04-01-ntfs-fsrm-abe/README.md) — المستوى الأساسي.
- [وحدة 04-01: تخزين الملفات وصلاحياتها](../../../windows-server/04-infrastructure-services/01-file-storage-and-permissions/README.md) للشرح بالإنجليزية.
- القسم [5.2.a](#topic-5.2.a) يشرح العلاقة بين صلاحيات المشاركة وNTFS على Windows Server.

<a id="topic-5.1.c"></a>
### 5.1.c — إعداد Azure File Sync وإدارته (Configure and manage Azure File Sync)

#### الشرح

يقع هذا الموضوع تحت الهدف 5.1 «إعداد Azure Files وإدارتها». **مزامنة ملفات Azure (Azure File Sync)** تجعل مشاركة Azure Files هي المصدر المركزي للبيانات، وتجعل خوادم Windows Server المحلية **ذاكرات مؤقتة (Caches)** قريبة من المستخدمين. المستخدم في الفرع يفتح الملفات من خادم الفرع بسرعة الشبكة المحلية وبالبروتوكولات المعتادة (SMB أو NFS أو FTPS)، والخادم يزامن التغييرات مع السحابة في الخلفية عبر **HTTPS على المنفذ 443** فقط، فلا حاجة إلى فتح المنفذ 445 نحو الإنترنت.

**المكونات:**

| المكون | الوصف |
|---|---|
| خدمة مزامنة التخزين (Storage Sync Service) | مورد Azure الأعلى، يُسجل فيه الخوادم وتُنشأ فيه مجموعات المزامنة |
| الخادم المسجل (Registered server) | خادم أو عنقود عليه وكيل المزامنة، **ويسجل في خدمة مزامنة واحدة فقط** في كل وقت |
| مجموعة المزامنة (Sync group) | تعرف علاقة مزامنة بين نقطة نهاية سحابية واحدة ونقاط نهاية خادم |
| نقطة النهاية السحابية (Cloud endpoint) | مشاركة Azure Files واحدة، **ونقطة سحابية واحدة لكل مجموعة** |
| نقطة نهاية الخادم (Server endpoint) | مسار على خادم مسجل (جذر وحدة أو مجلد)، ويمكن أن يكون للخادم عدة نقاط إذا لم تتداخل مساراتها، لكن لا يكون له نقطتان في المجموعة نفسها |
| الوكيل (Azure File Sync agent) | خدمة FileSyncSvc ومرشح نظام الملفات StorageSync.sys الذي يتيح الطبقات السحابية |

**المتطلبات المحلية:** Windows Server 2016 أو أحدث (حتى Windows Server 2025، بنسختي Full وServer Core)، ونقطة نهاية الخادم على **وحدة NTFS متصلة مباشرة** (قرص محلي أو VHDX أو iSCSI أو CSV)، فلا تُدعم ReFS ولا المشاركات الشبكية المربوطة. والذاكرة الدنيا 2 GiB. وفي عنقود الفشل يُثبت الوكيل على كل العقد بعد إعداد دور File Server for general use. ويمكن تشغيل الفحص المسبق `Invoke-AzStorageSyncCompatibilityCheck` لاكتشاف الأحرف غير المدعومة والمسارات الطويلة قبل البدء.

**الطبقات السحابية (Cloud tiering):** ميزة اختيارية لكل نقطة نهاية خادم. الملفات الباردة تُستبدل على القرص المحلي **بمؤشر (Reparse point)** صغير، والمحتوى الكامل يبقى في Azure. يرى المستخدم الملف باسمه وحجمه، ويحمل الملف سمة Offline، وعند فتحه **يُستدعى (Recall)** المحتوى تلقائياً. وتحكمها سياستان:

- **سياسة المساحة الحرة على الوحدة (Volume free space policy):** نسبة من الوحدة يجب أن تبقى فارغة؛ إذا نقصت المساحة عنها يبدأ الوكيل بنقل أبرد الملفات (حسب خريطة الحرارة Heatmap المبنية على آخر وصول). وهي تطبق على **الوحدة** كلها لا على نقطة النهاية، فإذا تعددت نقاط النهاية على وحدة واحدة طُبقت أعلى نسبة.
- **سياسة التاريخ (Date policy):** تنقل الملفات التي لم يُوصل إليها منذ عدد أيام محدد، بغض النظر عن المساحة.

وإذا اجتمعت السياستان فسياسة المساحة لها الأولوية: قد تُنقل ملفات أحدث من حد التاريخ إذا لزم توفير المساحة. ولا تُدعم الطبقات السحابية على وحدة النظام. ومع **إزالة التكرار (Data Deduplication)** تعمل الطبقات السحابية بتنسيق بينهما، والبيانات في Azure تبقى غير مزالة التكرار.

**سلوك المزامنة الأولية:** عند إنشاء أول نقطة نهاية خادم في المجموعة يُختار سلوك **الرفع الأولي (Initial upload)**: الدمج (Merge) وهو الافتراضي، أو جعل الخادم هو المصدر المعتمد. وللنقاط التالية يُختار سلوك **التنزيل الأولي (Initial download)**: تنزيل مساحة الأسماء أولاً ثم المحتوى، أو مساحة الأسماء فقط والمحتوى عند الطلب، أو تجنب الملفات المتدرجة فلا يظهر الملف حتى ينزل كاملاً. وإعادة استخدام الخادم: خادم بديل لفرع تعطل خادمه يحصل على مساحة الأسماء بسرعة ويبدأ الخدمة فوراً، وهو ما يسمى **الاستعادة السريعة من الكوارث**.

**التغييرات المباشرة في السحابة:** الخادم يكتشف تغييراته المحلية فوراً عبر USN journal، أما التغييرات التي تُكتب مباشرة في مشاركة Azure (عبر SMB أو REST) فتكتشفها **مهمة اكتشاف التغيير (Change detection job)** التي تعمل كل 24 ساعة، ويمكن تشغيلها فوراً بالأمر `Invoke-AzStorageSyncChangeDetection`.

**الصلاحيات:** من يسجل الخادم وينشئ نقطة النهاية السحابية يحتاج دور **Azure File Sync Administrator** أو Owner أو Contributor على خدمة المزامنة، مع صلاحية كافية على حساب التخزين. وتحافظ المزامنة على Windows ACLs والطوابع الزمنية، فتعمل الصلاحيات نفسها سواء وصل المستخدم إلى الخادم أو إلى المشاركة مباشرة.

**إدارة الوكيل:** للوكيل إصدارات تنتهي صلاحيتها؛ يُحدّث من Microsoft Update أو بميزة التحديث التلقائي في الوكيل، والإصدار المنتهي يتوقف عن المزامنة.

```mermaid
flowchart TB
    SSS["Storage Sync Service<br/>sss-corp-weu"] --> SG["Sync group: finance"]
    SG --> CE["Cloud endpoint<br/>stcorpfiles01/finance"]
    SG --> SE1["Server endpoint<br/>HQ-FS01 D:\\Finance<br/>دون طبقات سحابية"]
    SG --> SE2["Server endpoint<br/>BR-FS01 E:\\Finance<br/>طبقات سحابية: 20% مساحة حرة + 30 يوماً"]
    SE1 -. "HTTPS 443" .-> CE
    SE2 -. "HTTPS 443" .-> CE
```

#### مثال عملي

السيناريو: مقر رئيسي فيه `HQ-FS01`، وفرع صغير فيه `BR-FS01` بقرص 500 GiB فقط، والمطلوب أن تكون بيانات `finance` (حوالي 1.5 TiB) متاحة في الاثنين.

**1) في Azure** (وحدة Az.StorageSync):

```powershell
$rg = 'rg-files-weu'
$sss = New-AzStorageSyncService -ResourceGroupName $rg -Name 'sss-corp-weu' -Location 'westeurope'
$sg  = New-AzStorageSyncGroup -ParentObject $sss -Name 'finance'
$sa  = Get-AzStorageAccount -ResourceGroupName $rg -Name 'stcorpfiles01'
New-AzStorageSyncCloudEndpoint -Name 'finance-cloud' -ParentObject $sg `
    -StorageAccountResourceId $sa.Id -AzureFileShareName 'finance'
```

**2) على كل خادم:** ثبّت الوكيل (ملف MSI) ثم سجّل الخادم من الخادم نفسه:

```powershell
Import-Module Az.StorageSync
Connect-AzAccount
$sss = Get-AzStorageSyncService -ResourceGroupName 'rg-files-weu' -Name 'sss-corp-weu'
$reg = Register-AzStorageSyncServer -ParentObject $sss
```

**3) نقاط نهاية الخادم:** المقر دون طبقات سحابية، والفرع مع الطبقات:

```powershell
$sg  = Get-AzStorageSyncGroup -ParentObject $sss -Name 'finance'
$hq  = Get-AzStorageSyncServer -ParentObject $sss | Where-Object FriendlyName -like 'HQ-FS01*'
$br  = Get-AzStorageSyncServer -ParentObject $sss | Where-Object FriendlyName -like 'BR-FS01*'

New-AzStorageSyncServerEndpoint -Name 'HQ-FS01-finance' -SyncGroup $sg `
    -ServerResourceId $hq.ResourceId -ServerLocalPath 'D:\Finance'

New-AzStorageSyncServerEndpoint -Name 'BR-FS01-finance' -SyncGroup $sg `
    -ServerResourceId $br.ResourceId -ServerLocalPath 'E:\Finance' `
    -CloudTiering -VolumeFreeSpacePercent 20 -TierFilesOlderThanDays 30
```

حساب سريع لما سيبقى محلياً في الفرع: القرص 500 GiB والسياسة 20%، فيجب أن يبقى 100 GiB فارغاً، أي يُخزن محلياً حتى 400 GiB تقريباً من أسخن الملفات، والباقي (حوالي 1.1 TiB) يكون مؤشرات تُستدعى عند الطلب. وسياسة التاريخ تنقل كذلك كل ملف لم يُفتح منذ 30 يوماً حتى لو توفرت المساحة.

**4) التحقق على الفرع:**

```powershell
Get-ChildItem E:\Finance -Recurse -File |
    Where-Object { $_.Attributes -band [IO.FileAttributes]::Offline } | Measure-Object
Invoke-StorageSyncFileRecall -Path 'E:\Finance\Budget-2027'
```

الأمر الأول يعد الملفات المتدرجة (التي تحمل سمة Offline)، والثاني يستدعي مجلداً كاملاً مسبقاً قبل اجتماع مهم. والمسار في البوابة: **Storage Sync Services > sss-corp-weu > Sync groups > finance** لرؤية حالة كل نقطة نهاية.

#### الأخطاء الشائعة

- **محاولة تسجيل الخادم في خدمة مزامنة ثانية** وهو مسجل في الأولى؛ يجب إلغاء التسجيل أولاً.
- **إنشاء نقطتي نهاية على الخادم نفسه في المجموعة نفسها**، أو نقاط بمسارات متداخلة؛ الحل مزامنة الجذر المشترك.
- **وضع نقطة النهاية على وحدة ReFS أو على مشاركة شبكية**؛ المدعوم وحدة NTFS متصلة مباشرة.
- **استخدام برنامج نسخ احتياطي يقرأ كل الملفات المتدرجة** فيستدعيها كلها ويملأ القرص؛ يجب أن يكون البرنامج واعياً بالطبقات السحابية أو تُنسخ المشاركة السحابية بـ Azure Backup.
- **توقع ظهور تغيير كُتب مباشرة في Azure على الخوادم فوراً**؛ يظهر بعد مهمة اكتشاف التغيير (كل 24 ساعة) ما لم تُشغّل يدوياً.
- **ترك الوكيل دون تحديث** حتى تنتهي صلاحية إصداره فتتوقف المزامنة.

#### استكشاف الأعطال

1. **الخادم يظهر «Offline» في البوابة:** اختبر الاتصال الصادر بالأمر `Test-StorageSyncNetworkConnectivity` من وحدة الوكيل، وتحقق من الوكيل الوسيط (Proxy) والجدار الناري للمنفذ 443، ومن تشغيل خدمة `FileSyncSvc`.
2. **ملفات لا تُزامن:** شغّل `Debug-StorageSyncServer -FileSyncErrorsReport` (أو السكربت `FileSyncErrorsReport.ps1` في مجلد الوكيل) لرؤية الملفات وأخطائها؛ الأسباب المعتادة: أحرف غير مدعومة، أو ملف مفتوح بقفل، أو مسار أطول من الحد.
3. **امتلاء القرص رغم تفعيل الطبقات:** تحقق من أن الملفات ليست مفتوحة باستمرار، ومن أن برنامج مكافحة الفيروسات أو النسخ الاحتياطي لا يستدعي الملفات، وراجع حدث وضع المساحة المنخفضة (Low disk space mode).
4. **فشل إنشاء نقطة النهاية السحابية:** راجع صلاحياتك على حساب التخزين وخدمة المزامنة، وتأكد أن المشاركة ليست في مجموعة مزامنة أخرى.

#### نقاط مهمة للامتحان

- الخادم يسجل في **خدمة مزامنة واحدة**، ومجموعة المزامنة فيها **نقطة سحابية واحدة** وعدة نقاط خوادم.
- المزامنة عبر HTTPS 443 فقط، فهي حل الفروع التي يُحجب فيها المنفذ 445.
- الطبقات السحابية تعمل بسياستين: المساحة الحرة على الوحدة (لها الأولوية) والتاريخ، ولا تعمل على وحدة النظام.
- نقطة نهاية الخادم على NTFS متصل مباشرة فقط، وعلى Windows Server 2016 أو أحدث.
- التغييرات المباشرة في المشاركة تُكتشف كل 24 ساعة، أو فوراً بـ `Invoke-AzStorageSyncChangeDetection`.
- `Invoke-StorageSyncFileRecall` يستدعي المحتوى المتدرج مسبقاً.

#### أسئلة مراجعة

1. فرع بقرص 2 TiB، وسياسة المساحة الحرة 25%. كم من البيانات يمكن أن يبقى محلياً تقريباً قبل أن يبدأ النقل إلى السحابة؟
   <details><summary>الإجابة</summary>حوالي 1.5 TiB، لأن 25% من 2 TiB (أي 0.5 TiB) يجب أن تبقى فارغة، وما زاد عن الباقي تُنقل أبرد ملفاته إلى السحابة.</details>
2. تريد إضافة مجلدين `D:\HR` و`D:\HR\Payroll` من الخادم نفسه إلى مجموعة المزامنة نفسها. ما المشكلة وما الحل؟
   <details><summary>الإجابة</summary>لا يُسمح بنقطتي نهاية للخادم نفسه في المجموعة نفسها، والمساران متداخلان أيضاً. الحل نقطة نهاية واحدة على `D:\HR` تشمل المجلد الفرعي.</details>
3. خادم فرع تعطل نهائياً. ما أسرع طريقة لإعادة الخدمة للمستخدمين بخادم جديد؟
   <details><summary>الإجابة</summary>تثبيت الوكيل على الخادم الجديد وتسجيله وإنشاء نقطة نهاية خادم في المجموعة نفسها مع الطبقات السحابية وتنزيل مساحة الأسماء أولاً؛ تظهر الملفات بسرعة ويُستدعى المحتوى عند الطلب.</details>
4. تطبيق في Azure يكتب ملفات مباشرة في المشاركة، والمستخدمون في الفرع لا يرونها إلا في اليوم التالي. لماذا، وما الحل؟
   <details><summary>الإجابة</summary>لأن التغييرات المباشرة في المشاركة السحابية تكتشفها مهمة اكتشاف التغيير التي تعمل كل 24 ساعة. الحل تشغيل `Invoke-AzStorageSyncChangeDetection` بعد عمليات التطبيق، أو جعل التطبيق يكتب عبر خادم مسجل.</details>
5. هل يمكن استخدام وحدة ReFS على خادم الفرع لتكون نقطة نهاية خادم؟
   <details><summary>الإجابة</summary>لا. Azure File Sync يدعم نقاط نهاية الخادم على وحدات NTFS متصلة مباشرة فقط.</details>

#### اللابات وبنك الأسئلة

- لا يوجد في المستودع حالياً لاب لـ Azure File Sync (يتطلب اشتراك Azure)، ولا بنك أسئلة لهذا الموضوع.
- أقرب وحدة: [وحدة 04-02: مساحات أسماء DFS ونسخها المتماثل](../../../windows-server/04-infrastructure-services/02-dfs-namespaces-and-replication/README.md)، لأنها الحل المحلي الذي يحل File Sync محله.
- الأقسام المرتبطة: [5.1.d](#topic-5.1.d) للمراقبة، و[5.1.e](#topic-5.1.e) للترحيل من DFS-R، و[2.2.a](02-hybrid-workloads.md#topic-2.2.a) عن إدارة الخوادم الهجينة بـ Azure Arc.

<a id="topic-5.1.d"></a>
### 5.1.d — مراقبة Azure File Sync (Monitor Azure File Sync)

#### الشرح

يقع هذا الموضوع تحت الهدف 5.1 «إعداد Azure Files وإدارتها». Azure File Sync يعمل في الخلفية، ولذلك يكتشف كثيرون عطله متأخرين: يتصل مستخدم ليقول إن ملفاً عدله في الفرع لم يظهر في المقر منذ يومين. المراقبة الجيدة تجيب عن أربعة أسئلة باستمرار: **هل الخادم متصل بالخدمة؟ هل جلسات المزامنة تنجح؟ هل هناك ملفات عالقة لا تُزامن؟ وهل الطبقات السحابية تعمل كما يجب (لا امتلاء للقرص ولا استدعاءات فاشلة)؟** وتتوزع أدوات الإجابة على ثلاثة أماكن:

**1) بوابة Azure:** في مورد **Storage Sync Service** ثلاث صفحات أساسية:

- **Registered servers:** حالة كل خادم مسجل (Online أو Offline)، وإصدار الوكيل، وآخر اتصال. الخادم يتصل بالخدمة دورياً لطلب المهام، وإذا انقطع هذا الاتصال ظهر Offline.
- **Sync groups:** لكل مجموعة حالة كل نقطة نهاية خادم: صحة المزامنة (Health)، ونشاط الرفع والتنزيل، وعدد **الملفات التي لا تُزامن (Files not syncing)** مع تفاصيل الأخطاء في قسم **Errors + troubleshooting** داخل خصائص نقطة النهاية.
- **Cloud tiering status:** في خصائص نقطة نهاية الخادم: المساحة الموفرة، وحجم البيانات المتدرجة والمستدعاة، وأخطاء النقل والاستدعاء.

**2) مقاييس Azure Monitor (Metrics):** مفعلة افتراضياً دون أي إعداد، وتُرسل كل 15 دقيقة تقريباً، وتُعرض من **Storage Sync Service > Metrics**. أهمها:

| المقياس | ماذا يخبرك |
|---|---|
| Server online status | عدد نبضات (Heartbeats) الخادم؛ صفر يعني أن الخادم لا يتصل بالخدمة |
| Sync session result | نجاح جلسات المزامنة (1) أو فشلها (0) |
| Files not syncing | عدد الملفات التي فشلت مزامنتها |
| Files synced / Bytes synced | حجم النشاط في الرفع والتنزيل |
| Cloud tiering recall size / recall success rate | حجم الاستدعاءات ونسبة نجاحها |
| Cloud tiering cache hit rate | نسبة ما خُدم من القرص المحلي مقارنة بما استُدعي من السحابة |
| Cloud tiering low disk space mode | هل دخل الخادم وضع المساحة المنخفضة |
| Server cache size | حجم البيانات المخزنة محلياً |
| Agent version expiration information | هل يقترب إصدار الوكيل من انتهاء صلاحيته |

ومن هذه المقاييس تُبنى **قواعد التنبيه (Alert rules)** مع **مجموعة إجراءات (Action group)** ترسل بريداً أو رسالة أو تستدعي Runbook. أمثلة منطقية: تنبيه عندما تقل نبضات الخادم عن 1 خلال ساعة، أو عندما تفشل جلسات المزامنة، أو عندما يزيد عدد الملفات غير المتزامنة عن حد معين، أو عندما يدخل الخادم وضع المساحة المنخفضة، أو عندما تتجاوز الاستدعاءات حجماً كبيراً في اليوم (علامة على برنامج يقرأ كل الملفات).

**3) سجلات الأحداث على الخادم:** الوكيل يكتب في **Applications and Services Logs > Microsoft > FileSync > Agent**، وأهم سجل هناك هو **Telemetry**، ومنه تُبنى معظم أرقام البوابة. أحداث يجب أن تعرفها:

| الحدث | المعنى |
|---|---|
| 9102 | اكتمال جلسة مزامنة؛ `HResult = 0` يعني نجاحها، و`PerItemErrorCount` عدد الملفات التي فشلت |
| 9302 | تقدم جلسة نشطة كل 5 إلى 10 دقائق: عدد العناصر الكلي والمطبق |
| 9121 | خطأ لكل ملف بعد اكتمال الجلسة، ومنه رقم الخطأ والمسار |
| 9301 | يُسجل كل 30 ثانية عند استعلام الخادم عن المهام؛ الحالة 0 تعني أن الاتصال بالخدمة سليم |
| 9003 / 9016 / 9029 | صحة الطبقات السحابية: أخطاء النقل، ونتائج النقل لكل وحدة، ومعلومات النقل لنقطة النهاية |
| 9005 / 9006 / 9009 / 9059 / 9071 | الاستدعاء: موثوقيته، وأخطاؤه، ونتائج الجلسات، والتطبيقات التي تستدعي، والمساحة الموفرة |

وهناك أيضاً عدادات أداء (Performance counters) للوكيل تقيس البايتات المنقولة وعمليات المزامنة، تُرى في Performance Monitor تحت فئات تبدأ بـ AFS.

**4) أدوات الخادم التفصيلية:** الأمر `Debug-StorageSyncServer -FileSyncErrorsReport` أو السكربت `FileSyncErrorsReport.ps1` في مجلد الوكيل يعرض قائمة الملفات العالقة وأخطاءها، و`Test-StorageSyncNetworkConnectivity` يختبر الوصول إلى نقاط نهاية الخدمة.

**فرق مهم:** الأخطاء العابرة (Transient) كملف مفتوح بقفل حصري تختفي وحدها غالباً في الجلسة التالية، أما الأخطاء الدائمة (Persistent) كاسم ملف فيه حرف غير مدعوم أو مسار طويل جداً فتحتاج تدخلاً، وتفصل البوابة بين النوعين.

```mermaid
flowchart LR
    SRV["الخادم المسجل BR-FS01<br/>سجل Telemetry: 9102 9302 9121 9301"] -- "كل 15 دقيقة تقريباً" --> MON["Azure Monitor Metrics"]
    SRV --> PORTAL["البوابة: Registered servers<br/>Sync groups - Cloud tiering status"]
    MON --> AR["Alert rules"]
    AR --> AG["Action group<br/>بريد - SMS - Runbook"]
    SRV --> DBG["Debug-StorageSyncServer<br/>-FileSyncErrorsReport"]
```

#### مثال عملي

**1) قاعدة تنبيه بـ Azure CLI** تنبه فريق الملفات إذا توقف الخادم عن الاتصال بالخدمة. المقياس الداخلي لنبضات الخادم اسمه `StorageSyncServerHeartbeat`، وأسماء المقاييس الداخلية تظهر في البوابة عند إنشاء التنبيه وقد تختلف تسميتها المعروضة:

```bash
SSS_ID=$(az resource show -g rg-files-weu -n sss-corp-weu \
  --resource-type Microsoft.StorageSync/storageSyncServices --query id -o tsv)

az monitor action-group create -g rg-files-weu -n ag-fileops --short-name fileops \
  --action email fileops fileops@corp.example.com

az monitor metrics alert create -g rg-files-weu -n "afs-server-offline" --scopes "$SSS_ID" \
  --condition "total StorageSyncServerHeartbeat < 1" \
  --window-size 1h --evaluation-frequency 15m --severity 2 \
  --action ag-fileops --description "A registered server stopped sending heartbeats"
```

**2) فحص الخادم محلياً بعد بلاغ:** نقرأ آخر نتيجتي جلسة مزامنة من سجل Telemetry:

```powershell
Get-WinEvent -LogName 'Microsoft-FileSync-Agent/Telemetry' -FilterXPath '*[System[EventID=9102]]' -MaxEvents 2 |
    Select-Object TimeCreated, Id, @{n='Summary';e={ ($_.Message -split "`n" | Select-String 'HResult|PerItemErrorCount|SyncDirection') -join '; ' }}
```

مخرجات تمثيلية:

```text
TimeCreated          Id   Summary
-----------          --   -------
22/12/2026 09:41:07  9102 SyncDirection: Upload; HResult: 0; PerItemErrorCount: 3
22/12/2026 09:39:55  9102 SyncDirection: Download; HResult: 0; PerItemErrorCount: 0
```

الجلسة نجحت (`HResult: 0`) لكن ثلاثة ملفات فشلت في الرفع، فنستخرج أسماءها:

```powershell
Import-Module "C:\Program Files\Azure\StorageSyncAgent\StorageSync.Management.ServerCmdlets.dll"
Debug-StorageSyncServer -FileSyncErrorsReport
```

يعرض التقرير لكل ملف مساره ورمز الخطأ؛ ملف مفتوح بقفل من برنامج المحاسبة خطأ عابر، وملف ينتهي اسمه بمسافة أو نقطة خطأ دائم يحتاج إعادة تسمية.

#### الأخطاء الشائعة

- **الاعتماد على البوابة وحدها** دون قواعد تنبيه، فلا يعرف أحد بالمشكلة حتى يشتكي المستخدمون.
- **اعتبار `HResult = 0` في الحدث 9102 دليلاً على أن كل شيء سليم**؛ يجب النظر أيضاً إلى عدد الأخطاء لكل عنصر.
- **البحث عن أحداث المزامنة في سجل System أو Application**؛ هي في سجلات FileSync الخاصة.
- **تجاهل تنبيه انتهاء صلاحية الوكيل** حتى تتوقف المزامنة فعلاً.
- **ضبط تنبيه على Files not syncing بحد صفر**، فيضج بالأخطاء العابرة التي تزول وحدها.

#### استكشاف الأعطال

1. **Server online status صفر:** على الخادم تحقق من خدمة `FileSyncSvc`، ثم من الحدث 9301، ثم من `Test-StorageSyncNetworkConnectivity` وإعدادات الوكيل الوسيط والجدار الناري للمنفذ 443، ومن صحة ساعة الخادم.
2. **جلسات فاشلة متكررة (HResult غير صفري في 9102):** ابحث عن رمز الخطأ في صفحة أخطاء Azure File Sync؛ أخطاء المصادقة أو حذف المشاركة أو امتلاؤها تظهر هنا.
3. **ملفات عالقة:** صنفها بـ `Debug-StorageSyncServer -FileSyncErrorsReport` إلى عابرة ودائمة، وأصلح الدائمة (الأسماء والمسارات والصلاحيات).
4. **استدعاءات كثيرة جداً:** راجع الحدث 9059 أو مقياس الاستدعاء حسب التطبيق لمعرفة البرنامج المسؤول (مكافحة فيروسات أو نسخ احتياطي أو فهرسة).
5. **وضع المساحة المنخفضة:** حرر مساحة أو خفف الاستدعاءات؛ الخادم يعود للوضع الطبيعي تلقائياً عندما تتجاوز المساحة الحد.

#### نقاط مهمة للامتحان

- مقاييس Azure File Sync مفعلة افتراضياً وتُرسل إلى Azure Monitor كل 15 دقيقة، وعليها تُبنى التنبيهات ومجموعات الإجراءات.
- سجل الخادم الأهم: Applications and Services Logs > Microsoft > FileSync > Agent > Telemetry.
- الحدث 9102 لنتيجة الجلسة، و9302 للتقدم، و9121 لأخطاء الملفات، و9301 لاتصال الخادم بالخدمة.
- `Debug-StorageSyncServer -FileSyncErrorsReport` يحدد الملفات التي لا تُزامن.
- مقياس Server online status يكشف الخادم المنقطع، وLow disk space mode يكشف مشكلات الطبقات السحابية.

#### أسئلة مراجعة

1. تريد أن يصلك بريد إذا توقف خادم فرع عن الاتصال بخدمة المزامنة أكثر من ساعة. ماذا تُعد؟
   <details><summary>الإجابة</summary>قاعدة تنبيه في Azure Monitor على مقياس Server online status (نبضات الخادم) بشرط أقل من 1 خلال نافذة ساعة، مرتبطة بمجموعة إجراءات ترسل البريد.</details>
2. الحدث 9102 يظهر `HResult: 0` و`PerItemErrorCount: 12`. كيف تفسره؟
   <details><summary>الإجابة</summary>الجلسة نفسها اكتملت بنجاح، لكن 12 ملفاً فشلت مزامنتها. يجب استخراج أسمائها وأسباب فشلها بـ `Debug-StorageSyncServer -FileSyncErrorsReport` أو من البوابة.</details>
3. مقياس الاستدعاء يرتفع كل ليلة إلى مئات الجيجابايت على خادم بطبقات سحابية. ما السبب المرجح وكيف تتأكد؟
   <details><summary>الإجابة</summary>برنامج يقرأ كل الملفات ليلاً، غالباً نسخ احتياطي أو فحص مضاد فيروسات غير واعٍ بالطبقات السحابية. تتأكد من مقياس الاستدعاء حسب التطبيق أو من الحدث 9059 الذي يذكر اسم التطبيق.</details>
4. أين تبحث على الخادم عن أحداث تقدم المزامنة الجارية؟
   <details><summary>الإجابة</summary>في سجل Telemetry تحت Microsoft > FileSync > Agent، الحدث 9302 الذي يُسجل كل 5 إلى 10 دقائق أثناء الجلسة النشطة.</details>
5. البوابة تعرض الخادم Offline، والحدث 9301 على الخادم يُظهر حالة غير صفرية. ما الخطوات؟
   <details><summary>الإجابة</summary>الخادم لا يستطيع التواصل مع الخدمة. اختبر الاتصال بـ `Test-StorageSyncNetworkConnectivity`، وراجع الوكيل الوسيط والجدار الناري للمنفذ 443، وتأكد من تشغيل FileSyncSvc وصلاحية إصدار الوكيل.</details>

#### اللابات وبنك الأسئلة

- لا يوجد في المستودع حالياً لاب لمراقبة Azure File Sync، ولا بنك أسئلة لهذا الموضوع.
- أقرب وحدة: [وحدة 05-04: التدقيق وسجلات الأحداث](../../../windows-server/05-security-and-troubleshooting/04-auditing-and-event-logs/README.md) لقراءة السجلات وتصفيتها بـ PowerShell.
- القسم [5.1.c](#topic-5.1.c) لإعداد المزامنة نفسها، والفصل السابع [المراقبة واستكشاف الأعطال](07-monitoring-troubleshooting.md) لـ Azure Monitor بشكل عام.

<a id="topic-5.1.e"></a>
### 5.1.e — ترحيل DFS إلى Azure File Sync (Migrate Distributed File System (DFS) to Azure File Sync)

#### الشرح

يقع هذا الموضوع تحت الهدف 5.1 «إعداد Azure Files وإدارتها». كثير من الشركات تستخدم **نسخ DFS المتماثل (DFS Replication - DFS-R)** لإبقاء نسخة من بيانات المقر في كل فرع، و**مساحة أسماء DFS (DFS Namespaces - DFS-N)** لتقديم مسار موحد مثل `\\corp.example.com\Files\Finance` يوجّه كل مستخدم إلى أقرب خادم. المشكلة أن كل فرع يحتاج قرصاً يتسع **للبيانات كلها**، وأن النسخ الاحتياطي يجب أن يتم في مكان ما محلياً، وأن إصلاح DFS-R عند تعطله (Backlog ضخم، أو إيقاف غير نظيف للقاعدة) عمل مرهق.

Azure File Sync يقدم البديل: نسخة كاملة واحدة في مشاركة Azure (تُنسخ احتياطياً هناك)، وخوادم الفروع تخزن **الساخن فقط** بالطبقات السحابية. ولهذا توصي Microsoft في أغلب الحالات **باستبدال DFS-R بـ Azure File Sync** لأن كليهما حل نسخ متماثل ولا معنى لتشغيلهما على البيانات نفسها دائماً. أما **DFS-N فيبقى** كما هو، لأنه طبقة أسماء لا نسخ، ويعمل بالكامل مع Azure File Sync: الأهداف (Folder targets) تبقى خوادم الملفات نفسها، والمستخدمون لا يلاحظون التغيير.

**تذكر الاستثناء المهم:** DFS-R يُستخدم أيضاً لنسخ **SYSVOL** بين وحدات التحكم بالمجال، وهذا لا يُرحل إلى Azure File Sync أبداً. الحديث هنا عن مجموعات النسخ التي تحمل بيانات المستخدمين فقط.

**متى يعمل الاثنان معاً؟** في حالتين: أثناء فترة الترحيل نفسها، وفي تصميم يكون فيه بعض خوادم الفروع غير متصلة بالإنترنت أصلاً، فتجمع DFS-R بياناتها في خادم مركزي (Hub)، والخادم المركزي وحده يزامن مع Azure. ولتشغيلهما معاً قواعد:

- **عطّل الطبقات السحابية** على الوحدات التي تحتوي مجلدات تنسخها DFS-R، لأن DFS-R ستقرأ المؤشرات وتستدعي الملفات أو تنسخها بشكل غير صحيح.
- **لا تنشئ نقطة نهاية خادم على مجلد DFS-R للقراءة فقط (Read-only replicated folder).**
- **نقطة نهاية خادم واحدة فقط** يجوز أن تتداخل مع مسار DFS-R؛ تعدد نقاط النهاية المتداخلة مع مواقع DFS-R نشطة يسبب تعارضات.

**خطة الترحيل المعتمدة** (مجموعة نسخ واحدة تُستبدل بمجموعة مزامنة واحدة):

1. أنشئ مجموعة مزامنة تمثل طوبولوجيا DFS-R التي ستستبدلها.
2. ابدأ بالخادم الذي يحمل **البيانات الكاملة** (عادة خادم المقر). ثبت الوكيل وسجله وأنشئ نقطة نهاية خادم على مسار المجلد المنسوخ، **دون طبقات سحابية**.
3. انتظر حتى ترتفع كل البيانات إلى المشاركة السحابية.
4. ثبت الوكيل وسجل كل خادم من خوادم DFS-R الباقية.
5. **عطّل DFS-R.**
6. أنشئ نقطة نهاية خادم على كل خادم من الباقين، دون طبقات سحابية أيضاً. بما أن بياناتها متطابقة مع المشاركة تقريباً، فالدمج الأولي يمر سريعاً بلا تعارضات تُذكر.
7. تأكد من اكتمال المزامنة واختبر الطوبولوجيا.
8. **أوقف DFS-R نهائياً** (احذف مجموعة النسخ؛ البيانات لا تُحذف من الأقراص).
9. الآن فقط فعّل الطبقات السحابية على نقاط النهاية التي تحتاجها (خوادم الفروع ذات الأقراص الصغيرة).

**لماذا لا تُفعل الطبقات السحابية مبكراً؟** لأن DFS-R ما زالت تعمل في المراحل الأولى، والقاعدة تمنع اجتماعهما على الوحدة نفسها. ولماذا نبدأ بخادم واحد ثم نعطل DFS-R قبل إضافة الباقين؟ حتى لا يعمل محركا نسخ على المجلد نفسه في الخادم نفسه فينقلان التغيير ذاته مرتين بطريقين مختلفين.

**قبل البدء:** تأكد من أن **Backlog** في DFS-R صفر أو قريب منه بين كل الأعضاء، وإلا فبيانات بعض الفروع لم تصل بعد إلى الخادم الكامل، وستضيع أو تظهر كتعارضات. وشغّل فحص التوافق لـ Azure File Sync على البيانات. وخطط **للحجم**: المشاركة يجب أن تتسع لكل البيانات، والخوادم يجب أن تكون Windows Server 2016 أو أحدث وعلى NTFS.

**بديل آخر لمساحة الأسماء:** يمكن لاحقاً أن يشير أحد أهداف DFS-N مباشرة إلى مشاركة Azure Files (عبر مسار UNC للحساب) لمن يصل إلى المنفذ 445، لكن السيناريو المعتاد في الامتحان هو بقاء الأهداف على الخوادم المحلية التي تخدم بوصفها ذاكرات مؤقتة.

```mermaid
flowchart TB
    subgraph BEFORE["قبل: DFS-R"]
        H1["HQ-FS01<br/>بيانات كاملة 1.5 TiB"] <-- "DFS-R" --> B1["BR-FS01<br/>نسخة كاملة 1.5 TiB"]
        H1 <-- "DFS-R" --> B2["BR-FS02<br/>نسخة كاملة 1.5 TiB"]
    end
    subgraph AFTER["بعد: Azure File Sync + DFS-N كما هو"]
        CE["مشاركة Azure finance<br/>النسخة الكاملة + Azure Backup"]
        H2["HQ-FS01 دون طبقات"] -- "443" --> CE
        B3["BR-FS01 طبقات سحابية"] -- "443" --> CE
        B4["BR-FS02 طبقات سحابية"] -- "443" --> CE
    end
    BEFORE --> AFTER
```

#### مثال عملي

مجموعة النسخ `RG-Finance` تنسخ المجلد `Finance` بين `HQ-FS01` و`BR-FS01` و`BR-FS02`، ومساحة الأسماء `\\corp.example.com\Files\Finance` لها ثلاثة أهداف.

**1) قبل البدء: Backlog وحالة الأعضاء** (وحدة DFSR):

```powershell
foreach ($br in 'BR-FS01','BR-FS02') {
    $b = Get-DfsrBacklog -GroupName 'RG-Finance' -FolderName 'Finance' `
          -SourceComputerName $br -DestinationComputerName 'HQ-FS01' -Verbose 4>&1
    "$br -> HQ-FS01: " + ($b | Where-Object { $_ -is [System.Management.Automation.VerboseRecord] } |
        Select-Object -Last 1)
}
```

مخرجات تمثيلية:

```text
BR-FS01 -> HQ-FS01: No backlog for the replicated folder named "Finance"
BR-FS02 -> HQ-FS01: No backlog for the replicated folder named "Finance"
```

**2) الخادم الكامل أولاً:** بعد تسجيل `HQ-FS01` (كما في 5.1.c):

```powershell
New-AzStorageSyncServerEndpoint -Name 'HQ-FS01-finance' -SyncGroup $sg `
    -ServerResourceId $hq.ResourceId -ServerLocalPath 'D:\Shares\Finance'
```

وننتظر حتى تُظهر البوابة اكتمال الرفع (أو الحدث 9102 للرفع بلا أخطاء).

**3) تعطيل DFS-R** بعد تسجيل خادمي الفرعين، بحذف مجموعة النسخ؛ الملفات تبقى على الأقراص:

```powershell
Remove-DfsReplicationGroup -GroupName 'RG-Finance' -RemoveReplicatedFolders -Force
```

**4) نقاط نهاية الفرعين دون طبقات، ثم تفعيلها بعد اكتمال المزامنة:**

```powershell
foreach ($srv in $br1, $br2) {
    New-AzStorageSyncServerEndpoint -Name "$($srv.FriendlyName)-finance" -SyncGroup $sg `
        -ServerResourceId $srv.ResourceId -ServerLocalPath 'E:\Shares\Finance'
}
# Later, after sync completes and is tested:
Set-AzStorageSyncServerEndpoint -InputObject (Get-AzStorageSyncServerEndpoint -ParentObject $sg -Name 'BR-FS01-finance') `
    -CloudTiering -VolumeFreeSpacePercent 30
```

**5) مساحة الأسماء** لا تتغير، ونتحقق من أن أهدافها ما زالت تعمل:

```powershell
Get-DfsnFolderTarget -Path '\\corp.example.com\Files\Finance' | Select-Object TargetPath, State, ReferralPriorityClass
```

حساب الفائدة: كان كل فرع يحتاج 1.5 TiB. بعد الترحيل، إذا كان قرص الفرع 600 GiB وسياسة المساحة 30%، يبقى محلياً قرابة 420 GiB من أسخن البيانات، ويمكن تقليص أقراص الفروع أو إعادة استخدامها.

#### الأخطاء الشائعة

- **ترحيل مجموعة SYSVOL** أو التفكير في ذلك؛ SYSVOL خارج نطاق Azure File Sync تماماً.
- **البدء قبل أن يصبح Backlog صفراً**، فتضيع تعديلات لم تصل إلى الخادم الكامل أو تتحول إلى تعارضات.
- **تفعيل الطبقات السحابية بينما DFS-R ما زالت تنسخ** على الوحدة نفسها.
- **إنشاء نقاط نهاية على كل الخوادم في وقت واحد مع بقاء DFS-R نشطة**، فيعمل محركا نسخ على المجلد نفسه.
- **حذف مساحة الأسماء** ظناً أن Azure File Sync يستبدلها؛ هو يستبدل DFS-R فقط.
- **وضع نقطة نهاية خادم على عضو كان للقراءة فقط في DFS-R** دون إزالة هذا الدور أولاً.

#### استكشاف الأعطال

1. **ملفات تعارض كثيرة بعد إضافة خادم فرع:** غالباً كان فيه تعديلات لم تُنسخ قبل تعطيل DFS-R. قارن النسخ يدوياً، وفي المرة القادمة تحقق من Backlog أولاً.
2. **الفرع يستدعي ملفات باستمرار بعد تفعيل الطبقات:** تحقق من عدم بقاء أي عضوية DFS-R على الوحدة بـ `Get-DfsrMembership`.
3. **المستخدمون يصلون إلى خادم بعيد:** راجع ترتيب الإحالات (Referrals) وتكلفة المواقع في DFS-N، فالمشكلة في مساحة الأسماء لا في المزامنة.
4. **المزامنة الأولية للخادم الكامل بطيئة جداً:** راجع عرض النطاق وحدود الخدمة، وتذكر أن المرحلة الأولى ترفع كل البيانات؛ يمكن البدء بها قبل موعد الترحيل بوقت كافٍ.

#### نقاط مهمة للامتحان

- Azure File Sync **يستبدل DFS-R** في معظم الحالات، و**DFS-N يبقى** ويعمل معه بالكامل.
- الترتيب: الخادم ذو البيانات الكاملة أولاً دون طبقات، ثم تسجيل الباقين، ثم تعطيل DFS-R، ثم نقاط نهايتهم، ثم إيقاف DFS-R نهائياً، ثم تفعيل الطبقات.
- عند التشغيل المشترك: لا طبقات سحابية على وحدات DFS-R، ولا نقاط نهاية على مجلدات القراءة فقط، ونقطة نهاية واحدة فقط تتداخل مع موقع DFS-R.
- SYSVOL لا يُرحل.
- تحقق من Backlog الصفري قبل الترحيل.

#### أسئلة مراجعة

1. لديك ثلاثة خوادم في مجموعة DFS-R. بأي خادم تبدأ عند الترحيل إلى Azure File Sync، ولماذا؟
   <details><summary>الإجابة</summary>بالخادم الذي يحمل مجموعة البيانات الكاملة (غالباً خادم المقر)، لأنه سيرفع النسخة المرجعية إلى المشاركة السحابية، فتلتحق الخوادم الأخرى بها لاحقاً بدمج سريع.</details>
2. فرع غير متصل بالإنترنت يجب أن يبقى ينسخ بياناته إلى المقر، والمقر يزامن مع Azure. هل يجوز الجمع بين DFS-R وAzure File Sync؟ وبأي شروط؟
   <details><summary>الإجابة</summary>نعم، هذه إحدى حالتي الجمع المدعومتين. بشرط تعطيل الطبقات السحابية على وحدة المقر التي فيها المجلد المنسوخ، وعدم وضع نقطة نهاية على مجلد للقراءة فقط، ووجود نقطة نهاية واحدة فقط تتداخل مع موقع DFS-R.</details>
3. هل يجب تعديل مساحة الأسماء `\\corp.example.com\Files` بعد الترحيل؟
   <details><summary>الإجابة</summary>لا في السيناريو المعتاد؛ الأهداف تبقى الخوادم نفسها التي أصبحت ذاكرات مؤقتة لـ Azure File Sync، فيبقى المسار نفسه للمستخدمين.</details>
4. متى تفعّل الطبقات السحابية على خوادم الفروع في خطة الترحيل؟
   <details><summary>الإجابة</summary>في النهاية، بعد تعطيل DFS-R وإيقافها نهائياً واكتمال المزامنة واختبارها، لأن الطبقات السحابية لا تُفعل على وحدات تعمل عليها DFS-R.</details>
5. لماذا يُعد التحقق من Backlog خطوة إلزامية قبل الترحيل؟
   <details><summary>الإجابة</summary>لأن الـ Backlog غير الصفري يعني تغييرات في أعضاء لم تصل بعد إلى الخادم الكامل. إذا عُطلت DFS-R في هذه الحالة فقد تضيع هذه التغييرات أو تظهر تعارضات عند انضمام تلك الخوادم إلى مجموعة المزامنة.</details>

#### اللابات وبنك الأسئلة

- لا يوجد في المستودع حالياً لاب للترحيل إلى Azure File Sync، ولا بنك أسئلة لهذا الموضوع. لكن لابات DFS هي نقطة البداية للترحيل:
- [لاب 04-02: مساحة أسماء على مستوى المجال مع DFS Replication](../../../windows-server/04-infrastructure-services/02-dfs-namespaces-and-replication/labs/win-lab-04-02-dfs-namespace-replication/README.md) — المستوى الأساسي.
- [لاب 04-02-02: DFS متعدد المواقع وطوبولوجيا Hub-and-Spoke والنسخ للقراءة فقط](../../../windows-server/04-infrastructure-services/02-dfs-namespaces-and-replication/labs/win-lab-04-02-02-multisite-dfs-hub-spoke-readonly/README.md) — المستوى المتوسط.
- [لاب 04-02-03: Backlog في DFSR والتعافي](../../../windows-server/04-infrastructure-services/02-dfs-namespaces-and-replication/labs/win-lab-04-02-03-dfsr-backlog-recovery/README.md) — المستوى المتقدم.
- [وحدة 04-02: مساحات أسماء DFS ونسخها المتماثل](../../../windows-server/04-infrastructure-services/02-dfs-namespaces-and-replication/README.md)، والأقسام [5.2.c](#topic-5.2.c) و[5.1.c](#topic-5.1.c).

<a id="topic-5.1.f"></a>
### 5.1.f — الترحيل من مشاركات الملفات إلى Azure Files (Migrate from file shares to Azure Files)

#### الشرح

يقع هذا الموضوع تحت الهدف 5.1 «إعداد Azure Files وإدارتها». الترحيل الناجح لا يعني «نسخ الملفات» فقط، بل نقلها **بأمانة كاملة (Full fidelity)**: المحتوى، والسمات (Attributes)، والطوابع الزمنية، وقوائم الصلاحيات (ACLs) والمالك، ثم **تحويل المستخدمين (Cutover)** إلى الموقع الجديد بأقل توقف. ولذلك قبل اختيار الأداة يجب الإجابة عن أربعة أسئلة:

1. **ما الوجهة النهائية؟** مشاركة Azure يصل إليها المستخدمون مباشرة عبر SMB (يتطلب المنفذ 445 أو VPN)، أم نشر هجين بـ Azure File Sync يبقي خادماً محلياً كذاكرة مؤقتة؟
2. **ما المصدر؟** Windows Server 2016 أو أحدث، أم خادم أقدم (2012 R2 وما قبله)، أم جهاز NAS أو Linux؟
3. **كم حجم البيانات وعرض النطاق المتاح؟** هل يمكن نقلها عبر الشبكة في وقت معقول أم تحتاج نقلاً مادياً؟
4. **هل الهوية جاهزة؟** يجب إعداد المصادقة بالهوية على حساب التخزين (5.1.b) **قبل** النسخ، حتى تبقى ACLs ذات معنى بعد النقل.

**الأدوات المعتمدة ومتى تُستخدم:**

| الأداة | الفكرة | ملاحظات |
|---|---|---|
| Azure File Sync | ثبت الوكيل على الخادم الحالي فيرفع بياناته إلى المشاركة | الأسهل لخوادم 2016+؛ يمكن بعد الانتهاء إزالة نقطة النهاية والاستغناء عن الخادم، أو إبقاؤه ذاكرة مؤقتة |
| Robocopy | نسخ إلى مشاركة Azure مربوطة على خادم | مدمج في Windows، يحافظ على ACLs مع الخيارات الصحيحة، ويسمح بجولات متكررة سريعة |
| Azure Storage Mover | خدمة ترحيل مُدارة بوكيل محلي (جهاز افتراضي) | أمانة كاملة، وإدارة مركزية لمهام ترحيل كثيرة من NAS وخوادم |
| Azure Data Box | جهاز مادي يُشحن ممتلئاً إلى مركز بيانات Azure | لكميات ضخمة أو روابط بطيئة؛ لمشاركات SMB فقط |
| Storage Migration Service | ميزة في Windows Server تنقل خادماً قديماً إلى خادم جديد بهويته | للمصادر القديمة (2012 R2 وما قبله): انقل إلى خادم 2019+ ثم انشر Azure File Sync |
| AzCopy | أداة سطر أوامر عبر REST | مدعومة لكنها ليست الخيار الموصى به لمشاركات SMB؛ `sync` لا يحذف من الوجهة ما حُذف من المصدر |

أدوات مثل Storage Explorer تفقد ACLs، فلا تصلح لترحيل خادم ملفات مؤسسي.

**Robocopy بالتفصيل:** النمط الموصى به هو النسخ **المتكرر**. الجولة الأولى تنقل كل شيء وقد تستغرق أياماً بينما المستخدمون يعملون على المصدر. الجولات التالية بالخيار `/MIR` تنقل الفروق فقط فتصبح أسرع كل مرة. وفي نافذة التحويل تُوقف الكتابة على المصدر، وتُشغل جولة أخيرة قصيرة، ثم يُوجه المستخدمون إلى الوجهة. أهم الخيارات:

- `/MIR`: يجعل الوجهة مرآة للمصدر، بما فيها **حذف** ما ليس في المصدر؛ لذلك يجب التأكد من أن الوجهة الصحيحة هي المحددة قبل التنفيذ.
- `/COPY:DATSO` للملفات و`/DCOPY:DAT` للمجلدات: البيانات والسمات والطوابع الزمنية، والأمان (ACLs) والمالك للملفات.
- `/B`: وضع النسخ الاحتياطي، لقراءة الملفات حتى لو لم يكن للحساب صلاحية في ACL.
- `/IT`: يلتقط تغييرات ACL وحدها في الجولات التالية (حين لا يتغير المحتوى).
- `/MT:n`: عدد الخيوط المتوازية، و`/R:n /W:n`: إعادة المحاولة والانتظار، ويجب تقليلهما حتى لا يتعطل النسخ على ملف مقفل.
- `/UNILOG:<file>` مع `/NP /NFL /NDL`: سجل بصيغة Unicode دون إغراقه بأسماء كل ملف.
- `/XD "System Volume Information"`: استبعاد مجلد النظام.

**التحويل (Cutover):** الطرق المعتادة لتوجيه المستخدمين إلى الموقع الجديد دون تغيير عاداتهم: تحديث هدف DFS-N، أو تغيير خريطة محركات الأقراص بنهج المجموعة (Drive Maps في GPP)، أو في النموذج الهجين إبقاء اسم الخادم نفسه إذا أصبح ذاكرة لـ Azure File Sync. وبعد التحويل اجعل المصدر للقراءة فقط مدة احتياطية قبل حذفه.

**تخطيط المشاركات:** المشاركة في Azure ليست مجلداً في خادم؛ لها حدود حجم وأداء. وقد تجمع عدة مشاركات محلية في مشاركة Azure واحدة (بمزامنة الجذر الذي يحتويها)، أو تفصل مشاركة كبيرة جداً إلى عدة مشاركات. وفي الدفع حسب الاستخدام ابدأ بمستوى Transaction optimized لتجنب تكلفة العمليات الكثيرة أثناء الترحيل.

```mermaid
flowchart TD
    Q1{"هل يحتفظ الفرع بخادم محلي؟"} -- "نعم: نشر هجين" --> AFS["Azure File Sync على الخادم الحالي<br/>(أو خادم جديد 2016+)"]
    Q1 -- "لا: وصول مباشر" --> Q2{"حجم البيانات وعرض النطاق؟"}
    Q2 -- "يكفي عبر الشبكة" --> RC["Robocopy إلى مشاركة مربوطة<br/>أو Azure Storage Mover"]
    Q2 -- "ضخم أو رابط بطيء" --> DB["Azure Data Box ثم جولة Robocopy للفروق"]
    OLD["مصدر 2012 R2 أو أقدم"] --> SMS["Storage Migration Service إلى خادم 2019+"] --> AFS
```

#### مثال عملي

ترحيل المشاركة `\\OLD-FS02\Projects` (حوالي 4 TiB على Windows Server 2016) إلى مشاركة Azure `projects` يصل إليها المستخدمون مباشرة عبر VPN.

**التقدير الزمني:** رابط 1 Gbps بكفاءة 80% ينقل 0.8 Gbit في الثانية. 4 TiB تساوي 4 × 2^40 × 8 ≈ 3.52 × 10^13 بت، فالجولة الأولى تستغرق نحو 44,000 ثانية ≈ **12.2 ساعة** نظرياً، وعملياً أكثر بسبب ملايين الملفات الصغيرة. أما لو كان الرابط 100 Mbps مستخدماً بنصف طاقته، فإن 1.5 TiB وحدها تحتاج نحو 73 ساعة، وهنا يصبح Data Box أو Azure File Sync خياراً أفضل.

**الجولة الأولى** على خادم وسيط منضم إلى المجال، بحساب له صلاحية كاملة على الوجهة (دور Privileged Contributor أو SMB Admin على المشاركة) وعضو في Backup Operators على المصدر:

```powershell
New-PSDrive -Name P -PSProvider FileSystem -Root '\\stcorpfiles01.file.core.windows.net\projects' -Persist
robocopy \\OLD-FS02\Projects P:\ /MT:20 /R:2 /W:1 /B /MIR /IT /COPY:DATSO /DCOPY:DAT /NP /NFL /NDL /XD "System Volume Information" /UNILOG:C:\MigLogs\projects-pass1.log
```

مقتطف تمثيلي من نهاية السجل:

```text
               Total    Copied   Skipped  Mismatch    FAILED    Extras
    Dirs :     18412     18412         0         0         0         0
   Files :   2310455   2310449         0         0         6         0
   Bytes :   4.012 t   4.012 t         0         0    1.2 m         0
```

ستة ملفات فشلت (غالباً مقفلة)؛ تُعاد في الجولة التالية. **الجولات التالية** بالأمر نفسه مع سجل جديد، وتنقل الفروق فقط. **ليلة التحويل:** نجعل المشاركة القديمة للقراءة فقط ونغلق الجلسات المفتوحة، ثم الجولة الأخيرة، ثم نحدّث هدف مساحة الأسماء:

```powershell
Grant-SmbShareAccess -CimSession OLD-FS02 -Name Projects -AccountName 'CORP\Domain Users' -AccessRight Read -Force
Get-SmbOpenFile -CimSession OLD-FS02 | Where-Object ShareRelativePath -ne $null | Close-SmbOpenFile -Force
# final robocopy pass (same command, new log), then:
New-DfsnFolderTarget -Path '\\corp.example.com\Files\Projects' -TargetPath '\\stcorpfiles01.file.core.windows.net\projects'
Remove-DfsnFolderTarget -Path '\\corp.example.com\Files\Projects' -TargetPath '\\OLD-FS02\Projects' -Force
```

ملاحظة: تحويل صلاحية المشاركة إلى Read يفترض أن المجموعة كانت تملك Change أو Full، ويجب مراجعة صلاحيات المشاركة الفعلية قبل التنفيذ.

#### الأخطاء الشائعة

- **النسخ قبل إعداد المصادقة بالهوية**، أو النسخ بأداة لا تنقل ACLs، فتصل الملفات بلا صلاحيات صحيحة.
- **عكس المصدر والوجهة مع `/MIR`**، فيُحذف ما في المصدر؛ اختبر الأمر على مجلد صغير أولاً.
- **قيم إعادة المحاولة الافتراضية في Robocopy** (مليون مرة بانتظار 30 ثانية)، فيتوقف النسخ أياماً عند ملف مقفل.
- **استخدام AzCopy sync أو Storage Explorer** لترحيل خادم ملفات مؤسسي.
- **ترحيل المصدر القديم (2012 R2) بتثبيت Azure File Sync عليه**؛ الوكيل يحتاج 2016 أو أحدث.
- **نسيان أن المستخدمين المنزليين قد لا يصلون إلى المنفذ 445** بعد تحويلهم إلى مشاركة Azure مباشرة.

#### استكشاف الأعطال

1. **ملفات FAILED في سجل Robocopy:** ابحث في السجل عن رمز الخطأ؛ 32 يعني ملفاً مستخدماً، و5 يعني رفض وصول (أضف `/B` وتأكد من صلاحية Backup Operators)، والمسارات الطويلة تحتاج مراجعة.
2. **ACLs تظهر كـ SIDs غير معروفة على الوجهة:** المصادقة بالهوية غير مُعدة على الحساب أو المجموعات ليست من AD DS.
3. **الجولة الثانية بطيئة كالأولى:** تحقق من أن المصدر والوجهة لم يتغيرا، وأن الطوابع الزمنية تُنسخ (`/COPY:DATSO`)، وإلا يرى Robocopy كل الملفات مختلفة.
4. **فاتورة مرتفعة أثناء الترحيل:** راجع مستوى الوصول للمشاركة وانقله إلى Transaction optimized مؤقتاً.
5. **المستخدمون ما زالوا يكتبون على المصدر بعد التحويل:** تحقق من ذاكرة الإحالات في DFS-N لدى العملاء (`dfsutil cache referral flush`) ومن خرائط الأقراص القديمة في GPO.

#### نقاط مهمة للامتحان

- الأمانة الكاملة تعني نقل البيانات والسمات والطوابع الزمنية وACLs؛ Robocopy وAzure File Sync وStorage Mover وData Box تحققها.
- Robocopy: نسخ متكرر بـ `/MIR`، و`/COPY:DATSO` لنقل الأمان والمالك، و`/B` لوضع النسخ الاحتياطي.
- خوادم 2016+ تُرحل بسهولة بـ Azure File Sync؛ الأقدم تُنقل أولاً بـ Storage Migration Service إلى خادم حديث.
- Data Box للبيانات الضخمة أو الروابط البطيئة، ولمشاركات SMB فقط.
- أعد المصادقة بالهوية قبل النسخ، وابدأ الترحيل على مستوى Transaction optimized.

#### أسئلة مراجعة

1. خادم Windows Server 2012 R2 يحمل 6 TiB، والفرع سيبقي خادماً محلياً. ما مسار الترحيل المناسب؟
   <details><summary>الإجابة</summary>نقل البيانات أولاً إلى خادم Windows Server 2019 أو أحدث (مثلاً بـ Storage Migration Service أو Robocopy)، ثم تثبيت Azure File Sync عليه لمزامنتها مع مشاركة Azure، لأن الوكيل لا يدعم 2012 R2.</details>
2. لماذا يُنصح بجولات Robocopy متكررة بدلاً من جولة واحدة في ليلة التحويل؟
   <details><summary>الإجابة</summary>لأن الجولة الأولى طويلة جداً، فتُنفذ والمستخدمون يعملون، ثم تنقل الجولات التالية بـ `/MIR` الفروق فقط، فتكون الجولة الأخيرة في نافذة التوقف قصيرة.</details>
3. ما الخيار في Robocopy الذي ينقل ACLs والمالك للملفات؟
   <details><summary>الإجابة</summary>`/COPY:DATSO`، حيث S تعني الأمان (ACLs) وO تعني المالك، إضافة إلى D للبيانات وA للسمات وT للطوابع الزمنية.</details>
4. شركة لديها 200 TiB على NAS ورابط إنترنت 200 Mbps. ما الأداة الأنسب للدفعة الأولى؟
   <details><summary>الإجابة</summary>Azure Data Box لأن نقل 200 TiB عبر هذا الرابط يستغرق أشهراً، ثم تُنقل الفروق بعد ذلك عبر الشبكة (Storage Mover أو Robocopy أو File Sync).</details>
5. بعد الترحيل ظهرت ACLs على الوجهة كمعرفات SIDs لا تُحل إلى أسماء. ما السبب الأرجح؟
   <details><summary>الإجابة</summary>عدم إعداد المصادقة المبنية على الهوية (مثل AD DS) على حساب التخزين، أو استخدام مجموعات محلية على الخادم القديم بدلاً من مجموعات المجال، فلا تُعرف هذه المعرفات في سياق المشاركة.</details>

#### اللابات وبنك الأسئلة

- لا يوجد في المستودع حالياً لاب لترحيل المشاركات إلى Azure Files، ولا بنك أسئلة لهذا الموضوع.
- أقرب لاب لفهم ACLs قبل نقلها: [لاب 04-01-03: البحث عن أسباب رفض الوصول في ACLs وطبقة المشاركة](../../../windows-server/04-infrastructure-services/01-file-storage-and-permissions/labs/win-lab-04-01-03-access-denied-hunt-acl-smb-audit/README.md) — المستوى المتقدم.
- [وحدة 04-01: تخزين الملفات وصلاحياتها](../../../windows-server/04-infrastructure-services/01-file-storage-and-permissions/README.md)، والأقسام [5.1.a](#topic-5.1.a) و[5.1.b](#topic-5.1.b) و[5.1.c](#topic-5.1.c).
