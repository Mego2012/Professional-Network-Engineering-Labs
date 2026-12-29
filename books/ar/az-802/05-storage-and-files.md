## الفصل 5 — التخزين وخدمات الملفات (Manage storage and file services)

الملفات المشتركة أقدم خدمة في أي شبكة Windows، وأكثرها حضوراً في تذاكر الدعم: «لا أستطيع فتح المجلد»، «امتلأ القرص»، «اختفى الملف»، «الفرع بطيء». يتناول هذا الفصل الطبقات الثلاث لهذه الخدمة كما يراها مسؤول Windows Server الهجين اليوم. يبدأ الهدف الأول (5.1) من السحابة: مشاركات Azure Files وصلاحياتها المبنية على الهوية، ثم Azure File Sync الذي يجعل الـ Server في الفرع Cache لمشاركة في Azure، ومراقبته، وطرق الترحيل إليه من DFS Replication ومن الـ File Servers التقليدية. ويعود الهدف الثاني (5.2) إلى الـ Server المحلي: صلاحيات المشاركة وNTFS، وإدارة الحصص وتصنيف الملفات بـ FSRM، ومساحات أسماء DFS والـ Replication الخاص بها، وSMB عبر QUIC للوصول الآمن من الإنترنت دون VPN، ثم إعدادات SMB الأمنية وإدارتها.

أما الهدف الثالث (5.3) فينزل إلى ما تحت الملفات: الأقراص ووحداتها، وStorage Spaces وStorage Spaces Direct، والـ Replication على مستوى الـ Blocks بـ Storage Replica، وإزالة التكرار، وSMB Direct عبر RDMA، وجودة خدمة التخزين (Storage QoS)، والاختيار بين NTFS وReFS، وiSCSI، وأخيراً تشفير الوحدات بـ BitLocker واستعادتها عند ضياع المفتاح. الخيط الذي يربط الفصل كله سؤالان يتكرران في الامتحان: **أين يجب أن تعيش البيانات** (محلياً، في Azure، أو في الاثنين معاً)، و**أي طبقة تتحكم في الوصول والأداء والحماية** (الشبكة، أو المشاركة، أو نظام الملفات، أو التخزين نفسه). إذا عرفت في كل سيناريو أي طبقة هي المسؤولة، فستعرف الإجابة غالباً قبل قراءة الخيارات.

<a id="topic-5.1.a"></a>
### 5.1.a — إنشاء مشاركات Azure Files وإدارتها (Create and manage Azure file shares)

#### الشرح

يقع هذا الموضوع تحت الهدف 5.1 «إعداد Azure Files وإدارتها». **ملفات Azure (Azure Files)** خدمة مُدارة بالكامل تقدم مشاركات ملفات في السحابة يمكن الوصول إليها ببروتوكول **SMB** من Windows وLinux وmacOS، أو ببروتوكول **NFS 4.1** من Linux، أو عبر REST Interface. الفكرة الأساسية: لا يوجد File Server تديره أنت؛ Microsoft تدير التخزين والتوافر والتحديثات، وأنت تدير المشاركة وحجمها وشبكتها وصلاحياتها. ومسار المشاركة عبر SMB يأخذ الشكل `\\<storage-account>.file.core.windows.net\<share>`.

**حساب التخزين (Storage account)** هو الوعاء الذي تُنشأ فيه المشاركات في نموذج الإدارة الكلاسيكي، وتُطبق عليه إعدادات مشتركة لكل مشاركاته: التكرار، والشبكة، والتشفير، وطريقة المصادقة. اسمه فريد على مستوى Azure كله، من 3 إلى 24 حرفاً صغيراً ورقماً فقط. ويوجد نوعان مهمان هنا:

| نوع الحساب | الوسيط | الاستخدام |
|---|---|---|
| الحساب العام v2 (StorageV2 / general-purpose v2) | أقراص HDD (المستوى القياسي Standard) | مشاركات الأقسام العامة والأرشيف ومعظم الأحمال الهجينة |
| حساب FileStorage | أقراص SSD (المستوى المميز Premium) | أحمال حساسة للزمن: قواعد بيانات، وملفات تعريف المستخدمين FSLogix، وNFS |

وتقدم Microsoft حديثاً نموذج إدارة ثانياً تُنشأ فيه المشاركة مورداً مستقلاً دون حساب تخزين (موفر الموارد Microsoft.FileShares)، لكن الامتحان والمواد الحالية ما زالت تبني على النموذج الكلاسيكي، لذلك نعتمده في هذا القسم.

**نماذج الفوترة ومستويات الوصول:** في **الدفع حسب الاستخدام (Pay-as-you-go)** على HDD تدفع مقابل البيانات المخزنة والعمليات (Transactions)، وتختار لكل مشاركة **مستوى وصول (Access tier)**: **مُحسّن للعمليات (Transaction optimized)** وفيه أعلى سعر للتخزين وأقل سعر للعمليات، و**ساخن (Hot)** للأحمال النشطة العادية، و**بارد (Cool)** وفيه أرخص تخزين وأغلى عمليات، ويناسب الأرشيف. المستويات الثلاثة على الـ Hardware نفسه، والفرق في التسعير فقط، ويمكن تغيير المستوى لاحقاً. وفي **النموذج المُجهّز (Provisioned)** تحدد مسبقاً السعة، وفي الإصدار الثاني (Provisioned v2) تحدد معها عدد عمليات الإدخال والإخراج في الثانية (IOPS) والإنتاجية (Throughput) بشكل منفصل، فتدفع مقابل ما حجزته لا مقابل ما استهلكته. مشاركات SSD تعمل بالنموذج المُجهّز دائماً. والنصيحة العملية المعروفة: أثناء الترحيل الأولي ابدأ بمستوى Transaction optimized لأن عمليات النسخ الكثيرة لا تمثل الاستخدام الحقيقي، ثم غيّر المستوى بعد أن تقيس الاستخدام الفعلي.

**التكرار (Redundancy):** يحدد عدد نسخ البيانات ومكانها:

- **LRS:** ثلاث نسخ داخل مركز بيانات واحد.
- **ZRS:** ثلاث نسخ موزعة على مناطق توافر (Availability zones) مختلفة في الإقليم نفسه.
- **GRS وGZRS:** نسخ إضافية غير متزامنة إلى إقليم مقترن بعيد.

مشاركات SSD تدعم LRS وZRS فقط. ولا تدعم Azure Files خيارات القراءة من الإقليم الثانوي (RA-GRS)، فالنسخة الثانوية تُستخدم بعد الـ Failover فقط.

**الحدود الأساسية:** أقصى حجم للملف الواحد 4 TiB. وأقصى حجم للمشاركة 100 TiB في الدفع حسب الاستخدام وفي SSD provisioned v1، و256 TiB في النموذج المُجهّز v2 (Provisioned v2) على HDD وSSD. أما خاصية «المشاركات الكبيرة (Large file shares)» فهي إعداد قديم كان يسمح لمشاركات الدفع حسب الاستخدام بتجاوز 5 TiB، وفي الحسابات الحديثة تكون مفعلة عادةً فتنمو المشاركة حتى 100 TiB، أما في حساب قديم فقد يلزم تفعيلها (وهو تغيير لا رجعة فيه) قبل رفع الحصة فوق 5 TiB. **حصة المشاركة (Quota)** تحدد الحجم الأقصى الذي يراه الـ Client، وفي النموذج المُجهّز تساوي السعة المحجوزة.

**الشبكة:** يتصل SMB Client عبر الـ Port **TCP 445**. وكثير من مزودي الإنترنت والشبكات المنزلية يحجبون هذا الـ Port، لذلك فالحلول المعتادة للوصول من المكاتب: VPN موقع إلى موقع أو ExpressRoute، أو **نقطة نهاية خاصة (Private endpoint)** تعطي الحساب عنواناً خاصاً داخل الشبكة الافتراضية مع منطقة DNS `privatelink.file.core.windows.net`، أو تجنب المسألة كلها بـ Azure File Sync (5.1.c) الذي يتصل عبر HTTPS 443. وعلى النقطة العامة يمكن تقييد الوصول بـ Firewall الحساب: قواعد شبكات افتراضية (Service endpoints) وقواعد عناوين IP. وخيار **«النقل الآمن مطلوب» (Secure transfer required)** يجبر SMB على استخدام الإصدار 3.x مع التشفير ويجبر REST على HTTPS، وهو مفعل افتراضياً في الحسابات الجديدة.

**حماية البيانات:** ثلاث أدوات يجب أن تفرق بينها:

1. **Snapshots المشاركة (Share snapshots):** نسخة للقراءة فقط على مستوى المشاركة كلها في لحظة معينة، تزايدية (Incremental) تحفظ التغييرات فقط، وحدها الأقصى 200 Snapshot للمشاركة الكلاسيكية. ويراها مستخدم Windows في تبويب **Previous Versions** فيستعيد ملفاً بنفسه.
2. **Soft delete (الحذف الـ Timer):** إعداد على مستوى الحساب يحفظ المشاركة المحذوفة كاملة مع لقطاتها مدةً تحددها (من يوم إلى 365 يوماً)، ويمكن استرجاعها بـ Undelete. وهو مفعل افتراضياً للحسابات الجديدة. لاحظ أنه يحمي من حذف **المشاركة**، لا من حذف ملف داخلها؛ الملف تعيده الـ Snapshot.
3. **Azure Backup:** يجدول الـ Snapshots ويدير الاحتفاظ اليومي والأسبوعي والشهري والسنوي، ويضع قفل حذف (Resource lock) على الحساب.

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

المطلوب: حساب تخزين قياسي بتكرار ZRS في إقليم West Europe، فيه مشاركة `finance` بحصة 1 TiB ومستوى Transaction optimized أثناء الترحيل، ثم تحويلها إلى Hot، وتفعيل الحذف المؤقت لمدة 14 يوماً، ثم ربطها من Server محلي. ننفذ بوحدة Az في PowerShell 7 بعد `Connect-AzAccount`:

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

قبل الربط من الـ Server المحلي `FS01` نختبر الـ Port، ثم نربط بهوية المستخدم المسجل (بعد إعداد المصادقة بالهوية في 5.1.b) دون كتابة أي مفتاح:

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

المخرجات تمثيلية؛ العنوان الخاص `10.20.1.5` يدل على أن الاسم يُحل إلى نقطة النهاية الخاصة لا إلى العنوان العام. ولإنشاء Snapshot يدوية من الـ Azure portal: **Storage accounts > stcorpfiles01 > File shares > finance > Snapshots > + Add snapshot**.

#### الأخطاء الشائعة

- **اختيار حساب StorageV2 لحمل يحتاج SSD أو NFS**؛ مشاركات SSD تحتاج حساب FileStorage، ولا يمكن تحويل نوع الحساب لاحقاً، فيلزم حساب جديد وترحيل.
- **ترك مستوى Cool على مشاركة نشطة جداً**، فتكلف العمليات أكثر مما وفره التخزين الرخيص.
- **الظن أن الحذف المؤقت يعيد ملفاً حُذف من داخل المشاركة**؛ هو يحمي المشاركة نفسها، والملف تعيده الـ Snapshots أو Azure Backup.
- **محاولة الربط من شبكة يحجب مزودها الـ Port 445** ثم البحث عن الخطأ في الصلاحيات.
- **توزيع مفتاح حساب التخزين على المستخدمين** لتسهيل الربط؛ المفتاح يتجاوز كل صلاحيات NTFS.
- **نسيان منطقة DNS الخاصة** بعد إنشاء نقطة نهاية خاصة، فيبقى الاسم يُحل إلى العنوان العام المحجوب بالـ Firewall.

#### استكشاف الأعطال

1. **خطأ الشبكة 53 أو 67 أو 87 عند الربط:** ابدأ بـ `Test-NetConnection -Port 445`. إذا فشل فالمشكلة في المسار (مزود الإنترنت، أو Firewall الحساب، أو DNS)، وليست في الصلاحيات. وإن نجح فتحقق من أن الـ Client يدعم تشفير SMB 3 حين يكون خيار «Secure transfer required» مفعلاً؛ الـ Client الذي لا يدعمه (مثل SMB 2.1) يُرفض بهذه الأخطاء نفسها.
2. **خطأ «Access is denied» (5) أو 1326:** راجع طريقة المصادقة: هل الحساب مُعد لمصادقة الهوية؟ وهل للمستخدم دور على مستوى المشاركة؟ وهل يمنع Firewall الحساب (قواعد الشبكات الافتراضية وعناوين IP) هذا الـ Client؟
3. **الاسم يُحل إلى عنوان عام رغم وجود نقطة نهاية خاصة:** نفذ `Resolve-DnsName stcorpfiles01.file.core.windows.net` وتأكد من وجود سجل CNAME إلى `privatelink` ومن أن DNS Servers المحلية تعيد توجيه هذه المنطقة إلى Azure.
4. **خطأ امتلاء المشاركة:** قارن الاستخدام بالحصة من صفحة المشاركة، وارفع الحصة بـ `Update-AzRmStorageShare -QuotaGiB`.
5. **مشاركة محذوفة:** من صفحة **File shares** فعّل عرض المشاركات المحذوفة واستعدها إن كانت ضمن مدة الاحتفاظ.

#### نقاط مهمة للامتحان

- StorageV2 لمشاركات HDD القياسية، وFileStorage لمشاركات SSD المميزة؛ وNFS 4.1 متاح لمشاركات SSD فقط.
- مستويات الوصول في الدفع حسب الاستخدام: Transaction optimized وHot وCool، على الـ Hardware نفسه والفرق في السعر.
- SMB يحتاج TCP 445 صادراً؛ إذا كان محجوباً فالحل VPN أو ExpressRoute مع نقطة نهاية خاصة، أو Azure File Sync عبر 443.
- أقصى ملف 4 TiB، وأقصى مشاركة في الدفع حسب الاستخدام 100 TiB، وحتى 200 Snapshot لكل مشاركة.
- الحذف المؤقت يحمي المشاركة من الحذف، والـ Snapshots تظهر للمستخدمين في Previous Versions.
- خيارات التكرار LRS وZRS وGRS وGZRS، ولا قراءة من الإقليم الثانوي.

#### أسئلة مراجعة

1. قسم الهندسة يريد مشاركة لملفات التعريف FSLogix بزمن استجابة منخفض جداً. ما نوع حساب التخزين المناسب؟
   <details><summary>الإجابة</summary>حساب FileStorage بمشاركات SSD (Premium)، لأن ملفات التعريف حمل كثيف العمليات حساس للزمن، ومشاركات HDD في حساب StorageV2 لا تقدم الأداء نفسه.</details>
2. نقلت 20 TiB من الأرشيف إلى مشاركة على مستوى Cool، فارتفعت الفاتورة في شهر الترحيل ارتفاعاً كبيراً. لماذا، وما التوصية؟
   <details><summary>الإجابة</summary>لأن الترحيل ينفذ عدداً هائلاً من عمليات الكتابة، وعمليات المستوى Cool هي الأغلى. التوصية أن يتم الترحيل على Transaction optimized ثم يُغير المستوى إلى Cool بعد انتهائه.</details>
3. مستخدم حذف ملفاً من المشاركة `finance` أمس، والحذف المؤقت مفعل على الحساب. هل يكفي ذلك لاسترجاع الملف؟
   <details><summary>الإجابة</summary>لا. الحذف المؤقت يحمي المشاركة كلها من الحذف. استرجاع ملف واحد يتم من Snapshot مشاركة (Previous Versions) أو من نسخة Azure Backup، فإن لم توجد Snapshot فلا يُسترجع الملف.</details>
4. فشل الربط من الفرع، و`Test-NetConnection` على الـ Port 445 يعطي `TcpTestSucceeded : False`. ما الخطوة التالية الصحيحة؟
   <details><summary>الإجابة</summary>عالج مسار الشبكة لا الصلاحيات: تحقق من حجب المزود أو الـ Firewall للـ Port 445، ومن Firewall حساب التخزين، ومن حل الاسم. الحل الدائم VPN مع نقطة نهاية خاصة أو Azure File Sync عبر HTTPS.</details>
5. تحتاج المشاركة إلى البقاء متاحة إذا تعطلت منطقة توافر كاملة في الإقليم، دون نسخ إلى إقليم آخر. أي تكرار تختار؟
   <details><summary>الإجابة</summary>ZRS، لأنه يوزع ثلاث نسخ متزامنة على مناطق توافر مختلفة داخل الإقليم نفسه. LRS يبقى داخل مركز بيانات واحد، وGRS يضيف إقليماً آخر لم يُطلب.</details>

#### اللابات وبنك الأسئلة

- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/az-802/5.1.a.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).
- أقرب وحدة: [وحدة 04-01: تخزين الملفات وصلاحياتها](../../../windows-server/04-infrastructure-services/01-file-storage-and-permissions/README.md) لأساسيات المشاركات وSMB.
- القسم [3.2.a](03-virtual-machines.md#topic-3.2.a) عن تخزين الـ VMs في Azure، والقسم [5.1.c](#topic-5.1.c) عن Azure File Sync.
- Labs إضافية لهذا الموضوع: [WIN 06-05-01](../../../windows-server/06-hybrid-and-azure/05-hybrid-storage-and-files/labs/win-lab-06-05-01-azure-file-share-basics/README.md) (أساسي)، [WIN 06-05-03](../../../windows-server/06-hybrid-and-azure/05-hybrid-storage-and-files/labs/win-lab-06-05-03-identity-based-azure-files-migration/README.md) (متوسط)، [WIN 06-05-05](../../../windows-server/06-hybrid-and-azure/05-hybrid-storage-and-files/labs/win-lab-06-05-05-hybrid-file-services-fault-hunt/README.md) (متقدم).

<a id="topic-5.1.b"></a>
### 5.1.b — إدارة صلاحيات مشاركات Azure Files (Manage permissions for Azure file shares)

#### الشرح

يقع هذا الموضوع تحت الهدف 5.1 «إعداد Azure Files وإدارتها». الصلاحيات في Azure Files تشبه الـ File Server المحلي في أنها **طبقتان**، لكن الطبقة العليا تُدار من Azure لا من خصائص المشاركة:

1. **صلاحيات مستوى المشاركة (Share-level permissions):** تُمنح بأدوار **Azure RBAC** على المشاركة أو على الحساب، وتحدد من يستطيع الوصول إلى المشاركة عبر SMB أصلاً، وبأي قدرة.
2. **صلاحيات المجلدات والملفات:** قوائم **Windows ACLs** التقليدية (صلاحيات NTFS) المخزنة مع الملفات، وتُعدّل بـ File Explorer أو `icacls` كأنها على Server عادي.

الصلاحية الفعلية هي **الأشد تقييداً** بين الطبقتين، تماماً كالعلاقة بين صلاحيات المشاركة وNTFS محلياً.

**لماذا تحتاج مصدر هوية؟** حتى يعرف Azure Files من هو المستخدم الذي يطلب الملف، يجب أن يحصل الـ Client على بطاقة Kerberos للحساب. لذلك يُفعل على حساب التخزين مصدر واحد من مصادر **المصادقة المبنية على الهوية (Identity-based authentication)**:

| المصدر | متى يُستخدم | ملاحظات |
|---|---|---|
| AD DS المحلي | الحالة الهجينة المعتادة: مستخدمون في AD DS متزامنون مع Microsoft Entra ID | يُنشأ لحساب التخزين كائن حساب كمبيوتر (أو حساب خدمة) في AD DS، والـ Client يحتاج الوصول إلى Domain Controller |
| Microsoft Entra Domain Services | بيئات لا تملك AD DS محلياً | الأجهزة منضمة إلى Domain Entra Domain Services |
| Microsoft Entra Kerberos | Windows Clients منضمون إلى Entra أو هجيناً، دون خط رؤية إلى Domain Controller | Entra ID يصدر بطاقة Kerberos؛ مناسب للعمل من المنزل. صُمم أصلاً للهويات الهجينة، ودعم الهويات السحابية فقط (Cloud-only) إضافة أحدث تحقق من حالتها. وضبط ACLs بهويات هجينة من File Explorer ما زال يحتاج اتصالاً بـ Domain Controller |

وفي حالة AD DS يجب أن تكون هويات المستخدمين **متزامنة** إلى Microsoft Entra ID (عبر Entra Connect أو Cloud Sync)، لأن أدوار RBAC تُمنح لهويات Entra، بينما ACLs تعتمد على معرفات الأمان (SIDs) القادمة من AD DS.

**أدوار مستوى المشاركة المدمجة:**

| الدور | ما يمنحه |
|---|---|
| Storage File Data SMB Share Reader | قراءة الملفات والمجلدات عبر SMB |
| Storage File Data SMB Share Contributor | قراءة وكتابة وحذف |
| Storage File Data SMB Share Elevated Contributor | ما سبق مع تعديل قوائم ACLs |
| Storage File Data SMB Admin | وصول إداري يعادل مفتاح الحساب عبر SMB |
| Storage File Data Privileged Reader / Privileged Contributor | للوصول عبر REST بـ OAuth (الـ Azure portal وPowerShell وأدوات مثل AzCopy) لا عبر SMB: قراءة، أو قراءة وكتابة وتعديل ACLs، **متجاوزةً** قوائم ACLs الموجودة |

وهناك أيضاً **الصلاحية الافتراضية على مستوى المشاركة (Default share-level permission)**: بدلاً من منح دور لكل مجموعة، تُمنح قيمة واحدة (Reader أو Contributor أو Elevated Contributor) لكل الهويات المصادَق عليها، ثم يُترك التحكم الدقيق لـ ACLs. وتفيد عندما لا تكون الهويات متزامنة إلى Entra ID، أو مع حسابات الكمبيوتر وحسابات الخدمة المُدارة (gMSA) التي لا تُزامن عادةً.

**تمييز مهم بين مستويي الإدارة والبيانات:** دور مثل **Contributor** أو **Owner** على حساب التخزين هو دور **إدارة (Control plane)**؛ يسمح بإنشاء المشاركات وحذفها وقراءة مفاتيح الحساب، لكنه لا يمنح بحد ذاته صلاحية قراءة الملفات عبر SMB بالهوية. أدوار «Storage File Data…» هي أدوار **بيانات (Data plane)**. لكن انتبه: من يستطيع قراءة المفتاح يستطيع الربط به وتجاوز كل شيء، لذلك عامل دور Contributor على الحساب على أنه صلاحية واسعة، ويمكن منع الوصول بالمفتاح تماماً إذا لم تحتجه.

**ضبط ACLs أول مرة:** المشاركة الجديدة لها ACLs افتراضية على الـ Root. يربط المسؤول المشاركة بهوية تحمل دوراً يسمح بتعديل ACLs عبر SMB (مثل Storage File Data SMB Share Elevated Contributor أو SMB Admin)، أو بمفتاح الحساب في الإعداد الأول فقط، ثم يضبط ACLs الـ Root والمجلدات بالأسلوب المعروف: إزالة الوراثة غير المرغوبة، ومنح مجموعات AD DS الصلاحيات (مبدأ AGDLP). ويجب أن تكون مجموعات ACLs **مجموعات أمان من AD DS** لأن Azure Files يقيّم SIDs.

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

السيناريو: حساب `stcorpfiles01` في الـ Domain `corp.example.com`، والمطلوب أن تقرأ مجموعة `GG-Finance-Read` وتكتب `GG-Finance-Modify` في المشاركة `finance`، وأن يكون الوصول بالهوية فقط.

**1) ضم الحساب إلى AD DS** (في Windows PowerShell 5.1 على جهاز منضم إلى الـ Domain، بحساب يملك صلاحية إنشاء الكائنات في الـ OU، بعد تنزيل وحدة AzFilesHybrid). القيمة الافتراضية لـ `-DomainAccountType` هي `ComputerAccount`، والبديل `ServiceLogonAccount`:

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

**3) ACLs** من Server منضم إلى الـ Domain، بحساب عضو في `GG-FileAdmins`:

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
- **انتظار تطبيق الدور فوراً**؛ قد يستغرق انتشار الدور بعض الوقت، والـ Client قد يحمل بطاقة Kerberos قديمة.
- **ضبط ACLs بمجموعات محلية على الـ Server** بدلاً من مجموعات الـ Domain، فلا يعرفها Azure Files.
- **إهمال كلمة مرور كائن حساب التخزين في AD DS**؛ حساب الخدمة (Service logon account) قد تنتهي كلمة مروره حسب Policy الـ Domain، وحساب الكمبيوتر لا يغير كلمة مروره بنفسه لأن حساب التخزين ليس جهازاً حقيقياً. في الحالتين حدّث كلمة المرور قبل بلوغ أقصى عمر لها بـ `Update-AzStorageAccountADObjectPassword` من AzFilesHybrid، أو ضع الكائن في OU لا تنتهي فيها كلمات المرور، وإلا تفشل المصادقة فجأة.

#### استكشاف الأعطال

1. **فشل الربط بالهوية مع نجاحه بالمفتاح:** المشكلة في Kerberos أو RBAC. نفذ `klist get cifs/stcorpfiles01.file.core.windows.net` على الـ Client؛ فشل الحصول على البطاقة يعني مشكلة في كائن الحساب في AD DS أو في خط الرؤية إلى الـ Domain Controller.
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
5. موظفون يعملون من المنزل بأجهزة Windows 11 منضمة هجيناً، ولا يصلون إلى الـ Domain Controllers دون VPN. أي مصدر هوية يلائمهم؟
   <details><summary>الإجابة</summary>Microsoft Entra Kerberos، لأن Entra ID هو من يصدر بطاقة Kerberos للمشاركة، فلا يحتاج الـ Client خط رؤية إلى Domain Controller في AD DS للحصول على البطاقة.</details>

#### اللابات وبنك الأسئلة

- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/az-802/5.1.b.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).
- لفهم طبقتي المشاركة وACLs محلياً: [Lab 04-01: صلاحيات NTFS والمشاركة وABE وFSRM](../../../windows-server/04-infrastructure-services/01-file-storage-and-permissions/labs/win-lab-04-01-ntfs-fsrm-abe/README.md) — المستوى الأساسي.
- [وحدة 04-01: تخزين الملفات وصلاحياتها](../../../windows-server/04-infrastructure-services/01-file-storage-and-permissions/README.md) للشرح بالإنجليزية.
- القسم [5.2.a](#topic-5.2.a) يشرح العلاقة بين صلاحيات المشاركة وNTFS على Windows Server.
- Labs إضافية لهذا الموضوع: [WIN 06-05-01](../../../windows-server/06-hybrid-and-azure/05-hybrid-storage-and-files/labs/win-lab-06-05-01-azure-file-share-basics/README.md) (أساسي)، [WIN 06-05-03](../../../windows-server/06-hybrid-and-azure/05-hybrid-storage-and-files/labs/win-lab-06-05-03-identity-based-azure-files-migration/README.md) (متوسط)، [WIN 06-05-05](../../../windows-server/06-hybrid-and-azure/05-hybrid-storage-and-files/labs/win-lab-06-05-05-hybrid-file-services-fault-hunt/README.md) (متقدم).

<a id="topic-5.1.c"></a>
### 5.1.c — إعداد Azure File Sync وإدارته (Configure and manage Azure File Sync)

#### الشرح

يقع هذا الموضوع تحت الهدف 5.1 «إعداد Azure Files وإدارتها». **مزامنة ملفات Azure (Azure File Sync)** تجعل مشاركة Azure Files هي المصدر المركزي للبيانات، وتجعل Windows Servers المحلية **ذاكرات مؤقتة (Caches)** قريبة من المستخدمين. المستخدم في الفرع يفتح الملفات من Server الفرع بسرعة الـ LAN وبالبروتوكولات المعتادة (SMB أو NFS أو FTPS)، والـ Server يزامن التغييرات مع السحابة في الخلفية عبر **HTTPS على الـ Port 443** فقط، فلا حاجة إلى فتح الـ Port 445 نحو الإنترنت.

**المكونات:**

| المكون | الوصف |
|---|---|
| خدمة مزامنة التخزين (Storage Sync Service) | مورد Azure الأعلى، يُسجل فيه الـ Servers وتُنشأ فيه مجموعات المزامنة |
| الـ Registered server | Server أو Cluster عليه Agent المزامنة، **ويسجل في خدمة مزامنة واحدة فقط** في كل وقت |
| مجموعة المزامنة (Sync group) | تعرف علاقة مزامنة بين نقطة نهاية سحابية واحدة ونقاط نهاية Server |
| نقطة النهاية السحابية (Cloud endpoint) | مشاركة Azure Files واحدة، **ونقطة سحابية واحدة لكل مجموعة** |
| نقطة نهاية الـ Server (Server endpoint) | مسار على Server مسجل (Root وحدة أو مجلد)، ويمكن أن يكون للـ Server عدة نقاط إذا لم تتداخل مساراتها، لكن لا يكون له نقطتان في المجموعة نفسها |
| الـ Agent (Azure File Sync agent) | خدمة FileSyncSvc ومرشح نظام الملفات StorageSync.sys الذي يتيح الطبقات السحابية |

**المتطلبات المحلية:** Windows Server 2016 أو أحدث (حتى Windows Server 2025، بنسختي Full وServer Core)، ونقطة نهاية الـ Server على **وحدة NTFS متصلة مباشرة** (قرص محلي أو VHDX أو LUN عبر iSCSI)، فلا تُدعم ReFS ولا المشاركات الشبكية المربوطة، ولا وحدات CSV في الـ Cluster. والذاكرة الدنيا 2 GiB. وفي الـ Failover Cluster يُثبت الـ Agent على كل العقد بعد إعداد دور File Server for general use. ويمكن تشغيل الفحص المسبق `Invoke-AzStorageSyncCompatibilityCheck` لاكتشاف الأحرف غير المدعومة والمسارات الطويلة قبل البدء.

**الطبقات السحابية (Cloud tiering):** ميزة اختيارية لكل نقطة نهاية Server. الملفات الباردة تُستبدل على القرص المحلي **بمؤشر (Reparse point)** صغير، والمحتوى الكامل يبقى في Azure. يرى المستخدم الملف باسمه وحجمه، ويحمل الملف سمة Offline، وعند فتحه **يُستدعى (Recall)** المحتوى تلقائياً. وتحكمها سياستان:

- **Policy المساحة الحرة على الوحدة (Volume free space policy):** نسبة من الوحدة يجب أن تبقى فارغة؛ إذا نقصت المساحة عنها يبدأ الـ Agent بنقل أبرد الملفات (حسب خريطة الحرارة Heatmap المبنية على آخر وصول). وهي تطبق على **الوحدة** كلها لا على نقطة النهاية، فإذا تعددت نقاط النهاية على وحدة واحدة طُبقت أعلى نسبة.
- **Policy التاريخ (Date policy):** تنقل الملفات التي لم يُوصل إليها منذ عدد أيام محدد، بغض النظر عن المساحة.

وإذا اجتمعت السياستان فـ Policy المساحة لها الأولوية: قد تُنقل ملفات أحدث من حد التاريخ إذا لزم توفير المساحة. ولا تُدعم الطبقات السحابية على وحدة النظام. ومع **إزالة التكرار (Data Deduplication)** تعمل الطبقات السحابية بتنسيق بينهما، والبيانات في Azure تبقى غير مزالة التكرار.

**سلوك المزامنة الأولية:** عند إنشاء أول نقطة نهاية Server في المجموعة يُختار سلوك **الرفع الأولي (Initial upload)**: الدمج (Merge) وهو الافتراضي، أو جعل الـ Server هو المصدر المعتمد. وللنقاط التالية يُختار سلوك **التنزيل الأولي (Initial download)**: تنزيل مساحة الأسماء أولاً ثم المحتوى، أو مساحة الأسماء فقط والمحتوى عند الطلب، أو تجنب الملفات المتدرجة فلا يظهر الملف حتى ينزل كاملاً. وإعادة استخدام الـ Server: Server بديل لفرع تعطل خادمه يحصل على مساحة الأسماء بسرعة ويبدأ الخدمة فوراً، وهو ما يسمى **الاستعادة السريعة من الكوارث**.

**التغييرات المباشرة في السحابة:** الـ Server يكتشف تغييراته المحلية فوراً عبر USN journal، أما التغييرات التي تُكتب مباشرة في مشاركة Azure (عبر SMB أو REST) فتكتشفها **مهمة اكتشاف التغيير (Change detection job)** التي تعمل كل 24 ساعة، ويمكن تشغيلها فوراً بالأمر `Invoke-AzStorageSyncChangeDetection`.

**الصلاحيات:** من يسجل الـ Server وينشئ نقطة النهاية السحابية يحتاج دور **Azure File Sync Administrator** أو Owner أو Contributor على خدمة المزامنة، مع صلاحية كافية على حساب التخزين. وتحافظ المزامنة على Windows ACLs والطوابع الزمنية، فتعمل الصلاحيات نفسها سواء وصل المستخدم إلى الـ Server أو إلى المشاركة مباشرة.

**إدارة الـ Agent:** للـ Agent إصدارات تنتهي صلاحيتها؛ يُحدّث من Microsoft Update أو بميزة التحديث التلقائي في الـ Agent، والإصدار المنتهي يتوقف عن المزامنة.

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

**2) على كل Server:** ثبّت الـ Agent (ملف MSI) ثم سجّل الـ Server من الـ Server نفسه:

```powershell
Import-Module Az.StorageSync
Connect-AzAccount
$sss = Get-AzStorageSyncService -ResourceGroupName 'rg-files-weu' -Name 'sss-corp-weu'
$reg = Register-AzStorageSyncServer -ParentObject $sss
```

**3) نقاط نهاية الـ Server:** المقر دون طبقات سحابية، والفرع مع الطبقات:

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

حساب سريع لما سيبقى محلياً في الفرع: القرص 500 GiB والـ Policy 20%، فيجب أن يبقى 100 GiB فارغاً، أي يُخزن محلياً حتى 400 GiB تقريباً من أسخن الملفات، والباقي (حوالي 1.1 TiB) يكون مؤشرات تُستدعى عند الطلب. وPolicy التاريخ تنقل كذلك كل ملف لم يُفتح منذ 30 يوماً حتى لو توفرت المساحة.

**4) التحقق على الفرع:**

```powershell
Get-ChildItem E:\Finance -Recurse -File |
    Where-Object { $_.Attributes -band [IO.FileAttributes]::Offline } | Measure-Object
Invoke-StorageSyncFileRecall -Path 'E:\Finance\Budget-2027'
```

الأمر الأول يعد الملفات المتدرجة (التي تحمل سمة Offline)، والثاني يستدعي مجلداً كاملاً مسبقاً قبل اجتماع مهم. والمسار في الـ Azure portal: **Storage Sync Services > sss-corp-weu > Sync groups > finance** لرؤية حالة كل نقطة نهاية.

#### الأخطاء الشائعة

- **محاولة تسجيل الـ Server في خدمة مزامنة ثانية** وهو مسجل في الأولى؛ يجب إلغاء التسجيل أولاً.
- **إنشاء نقطتي نهاية على الـ Server نفسه في المجموعة نفسها**، أو نقاط بمسارات متداخلة؛ الحل مزامنة الـ Root المشترك.
- **وضع نقطة النهاية على وحدة ReFS أو على مشاركة شبكية**؛ المدعوم وحدة NTFS متصلة مباشرة.
- **استخدام برنامج Backup يقرأ كل الملفات المتدرجة** فيستدعيها كلها ويملأ القرص؛ يجب أن يكون البرنامج واعياً بالطبقات السحابية أو تُنسخ المشاركة السحابية بـ Azure Backup.
- **توقع ظهور تغيير كُتب مباشرة في Azure على الـ Servers فوراً**؛ يظهر بعد مهمة اكتشاف التغيير (كل 24 ساعة) ما لم تُشغّل يدوياً.
- **ترك الـ Agent دون تحديث** حتى تنتهي صلاحية إصداره فتتوقف المزامنة.

#### استكشاف الأعطال

1. **الـ Server يظهر «Offline» في الـ Azure portal:** اختبر الاتصال الصادر بالأمر `Test-StorageSyncNetworkConnectivity` من وحدة الـ Agent، وتحقق من الـ Proxy والـ Firewall للـ Port 443، ومن تشغيل خدمة `FileSyncSvc`.
2. **ملفات لا تُزامن:** شغّل `Debug-StorageSyncServer -FileSyncErrorsReport` (أو الـ Script `FileSyncErrorsReport.ps1` في مجلد الـ Agent) لرؤية الملفات وأخطائها؛ الأسباب المعتادة: أحرف غير مدعومة، أو ملف مفتوح بقفل، أو مسار أطول من الحد.
3. **امتلاء القرص رغم تفعيل الطبقات:** تحقق من أن الملفات ليست مفتوحة باستمرار، ومن أن برنامج مكافحة الفيروسات أو الـ Backup لا يستدعي الملفات، وراجع حدث وضع المساحة المنخفضة (Low disk space mode).
4. **فشل إنشاء نقطة النهاية السحابية:** راجع صلاحياتك على حساب التخزين وخدمة المزامنة، وتأكد أن المشاركة ليست في مجموعة مزامنة أخرى.

#### نقاط مهمة للامتحان

- الـ Server يسجل في **خدمة مزامنة واحدة**، ومجموعة المزامنة فيها **نقطة سحابية واحدة** وعدة نقاط Servers.
- المزامنة عبر HTTPS 443 فقط، فهي حل الفروع التي يُحجب فيها الـ Port 445.
- الطبقات السحابية تعمل بسياستين: المساحة الحرة على الوحدة (لها الأولوية) والتاريخ، ولا تعمل على وحدة النظام.
- نقطة نهاية الـ Server على NTFS متصل مباشرة فقط، وعلى Windows Server 2016 أو أحدث.
- التغييرات المباشرة في المشاركة تُكتشف كل 24 ساعة، أو فوراً بـ `Invoke-AzStorageSyncChangeDetection`.
- `Invoke-StorageSyncFileRecall` يستدعي المحتوى المتدرج مسبقاً.

#### أسئلة مراجعة

1. فرع بقرص 2 TiB، وPolicy المساحة الحرة 25%. كم من البيانات يمكن أن يبقى محلياً تقريباً قبل أن يبدأ النقل إلى السحابة؟
   <details><summary>الإجابة</summary>حوالي 1.5 TiB، لأن 25% من 2 TiB (أي 0.5 TiB) يجب أن تبقى فارغة، وما زاد عن الباقي تُنقل أبرد ملفاته إلى السحابة.</details>
2. تريد إضافة مجلدين `D:\HR` و`D:\HR\Payroll` من الـ Server نفسه إلى مجموعة المزامنة نفسها. ما المشكلة وما الحل؟
   <details><summary>الإجابة</summary>لا يُسمح بنقطتي نهاية للـ Server نفسه في المجموعة نفسها، والمساران متداخلان أيضاً. الحل نقطة نهاية واحدة على `D:\HR` تشمل المجلد الفرعي.</details>
3. Server فرع تعطل نهائياً. ما أسرع طريقة لإعادة الخدمة للمستخدمين بـ Server جديد؟
   <details><summary>الإجابة</summary>تثبيت الـ Agent على الـ Server الجديد وتسجيله وإنشاء نقطة نهاية Server في المجموعة نفسها مع الطبقات السحابية وتنزيل مساحة الأسماء أولاً؛ تظهر الملفات بسرعة ويُستدعى المحتوى عند الطلب.</details>
4. تطبيق في Azure يكتب ملفات مباشرة في المشاركة، والمستخدمون في الفرع لا يرونها إلا في اليوم التالي. لماذا، وما الحل؟
   <details><summary>الإجابة</summary>لأن التغييرات المباشرة في المشاركة السحابية تكتشفها مهمة اكتشاف التغيير التي تعمل كل 24 ساعة. الحل تشغيل `Invoke-AzStorageSyncChangeDetection` بعد عمليات التطبيق، أو جعل التطبيق يكتب عبر Server مسجل.</details>
5. هل يمكن استخدام وحدة ReFS على Server الفرع لتكون نقطة نهاية Server؟
   <details><summary>الإجابة</summary>لا. Azure File Sync يدعم نقاط نهاية الـ Server على وحدات NTFS متصلة مباشرة فقط.</details>

#### اللابات وبنك الأسئلة

- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/az-802/5.1.c.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).
- أقرب وحدة: [وحدة 04-02: مساحات أسماء DFS ونسخها المتماثل](../../../windows-server/04-infrastructure-services/02-dfs-namespaces-and-replication/README.md)، لأنها الحل المحلي الذي يحل File Sync محله.
- الأقسام المرتبطة: [5.1.d](#topic-5.1.d) للمراقبة، و[5.1.e](#topic-5.1.e) للترحيل من DFS-R، و[2.2.a](02-hybrid-workloads.md#topic-2.2.a) عن إدارة الـ Servers الهجينة بـ Azure Arc.
- Labs إضافية لهذا الموضوع: [WIN 06-05-02](../../../windows-server/06-hybrid-and-azure/05-hybrid-storage-and-files/labs/win-lab-06-05-02-azure-file-sync-deployment/README.md) (أساسي)، [WIN 06-05-04](../../../windows-server/06-hybrid-and-azure/05-hybrid-storage-and-files/labs/win-lab-06-05-04-dfsr-to-file-sync-migration/README.md) (متوسط)، [WIN 06-05-05](../../../windows-server/06-hybrid-and-azure/05-hybrid-storage-and-files/labs/win-lab-06-05-05-hybrid-file-services-fault-hunt/README.md) (متقدم).

<a id="topic-5.1.d"></a>
### 5.1.d — مراقبة Azure File Sync (Monitor Azure File Sync)

#### الشرح

يقع هذا الموضوع تحت الهدف 5.1 «إعداد Azure Files وإدارتها». Azure File Sync يعمل في الخلفية، ولذلك يكتشف كثيرون عطله متأخرين: يتصل مستخدم ليقول إن ملفاً عدله في الفرع لم يظهر في المقر منذ يومين. المراقبة الجيدة تجيب عن أربعة أسئلة باستمرار: **هل الـ Server متصل بالخدمة؟ هل Sessions المزامنة تنجح؟ هل هناك ملفات عالقة لا تُزامن؟ وهل الطبقات السحابية تعمل كما يجب (لا امتلاء للقرص ولا استدعاءات فاشلة)؟** وتتوزع أدوات الإجابة على ثلاثة أماكن:

**1) بوابة Azure:** في مورد **Storage Sync Service** ثلاث صفحات أساسية:

- **Registered servers:** حالة كل Server مسجل (Online أو Offline)، وإصدار الـ Agent، وآخر اتصال. الـ Server يتصل بالخدمة دورياً لطلب المهام، وإذا انقطع هذا الاتصال ظهر Offline.
- **Sync groups:** لكل مجموعة حالة كل نقطة نهاية Server: صحة المزامنة (Health)، ونشاط الرفع والتنزيل، وعدد **الملفات التي لا تُزامن (Files not syncing)** مع تفاصيل الأخطاء في قسم **Errors + troubleshooting** داخل خصائص نقطة النهاية.
- **Cloud tiering status:** في خصائص نقطة نهاية الـ Server: المساحة الموفرة، وحجم البيانات المتدرجة والمستدعاة، وأخطاء النقل والاستدعاء.

**2) Metrics Azure Monitor (Metrics):** مفعلة افتراضياً دون أي إعداد، وتُرسل كل 15 دقيقة تقريباً، وتُعرض من **Storage Sync Service > Metrics**. أهمها:

| الـ Metric | ماذا يخبرك |
|---|---|
| Server online status | عدد نبضات (Heartbeats) الـ Server؛ صفر يعني أن الـ Server لا يتصل بالخدمة |
| Sync session result | نجاح Sessions المزامنة (1) أو فشلها (0) |
| Files not syncing | عدد الملفات التي فشلت مزامنتها |
| Files synced / Bytes synced | حجم النشاط في الرفع والتنزيل |
| Cloud tiering recall size / recall success rate | حجم الاستدعاءات ونسبة نجاحها |
| Cloud tiering recall size by application | حجم الاستدعاء موزعاً على التطبيقات التي طلبته |
| Cloud tiering cache hit rate | نسبة ما خُدم من القرص المحلي مقارنة بما استُدعي من السحابة |
| Cloud tiering low disk space mode | هل دخل الـ Server وضع المساحة المنخفضة |
| Server cache size | حجم البيانات المخزنة محلياً |

ومن هذه الـ Metrics تُبنى **قواعد التنبيه (Alert rules)** مع **مجموعة إجراءات (Action group)** ترسل بريداً أو رسالة أو تستدعي Runbook. أمثلة منطقية: تنبيه عندما تقل نبضات الـ Server عن 1 خلال ساعة، أو عندما تفشل Sessions المزامنة، أو عندما يزيد عدد الملفات غير المتزامنة عن حد معين، أو عندما يدخل الـ Server وضع المساحة المنخفضة، أو عندما تتجاوز الاستدعاءات حجماً كبيراً في اليوم (علامة على برنامج يقرأ كل الملفات).

**3) سجلات الأحداث على الـ Server:** الـ Agent يكتب في **Applications and Services Logs > Microsoft > FileSync > Agent**، وأهم سجل هناك هو **Telemetry**، ومنه تُبنى معظم أرقام الـ Azure portal. أحداث يجب أن تعرفها:

| الحدث | المعنى |
|---|---|
| 9102 | اكتمال Session مزامنة؛ `HResult = 0` يعني نجاحها، و`PerItemErrorCount` عدد الملفات التي فشلت |
| 9302 | تقدم Session نشطة كل 5 إلى 10 دقائق: عدد العناصر الكلي والمطبق |
| 9121 | خطأ لكل ملف بعد اكتمال الـ Session، ومنه رقم الخطأ والمسار |
| 9301 | يُسجل كل 30 ثانية عند استعلام الـ Server عن المهام؛ الحالة 0 تعني أن الاتصال بالخدمة سليم |
| 9003 / 9016 / 9029 | صحة الطبقات السحابية: أخطاء النقل، ونتائج النقل لكل وحدة، ومعلومات النقل لنقطة النهاية |
| 9005 / 9006 / 9009 / 9059 / 9071 | الاستدعاء: موثوقيته، وتوزيع أخطائه، ومعلومات جلساته، والتطبيقات التي تستدعي، وكفاءة الطبقات السحابية على الـ Server |

وهناك أيضاً عدادات أداء (Performance counters) للـ Agent تقيس البايتات المنقولة وعمليات المزامنة، تُرى في Performance Monitor تحت فئات تبدأ بـ AFS.

**4) أدوات الـ Server التفصيلية:** الأمر `Debug-StorageSyncServer -FileSyncErrorsReport` أو الـ Script `FileSyncErrorsReport.ps1` في مجلد الـ Agent يعرض قائمة الملفات العالقة وأخطاءها، و`Test-StorageSyncNetworkConnectivity` يختبر الوصول إلى نقاط نهاية الخدمة.

**فرق مهم:** الأخطاء العابرة (Transient) كملف مفتوح بقفل حصري تختفي وحدها غالباً في الـ Session التالية، أما الأخطاء الدائمة (Persistent) كاسم ملف فيه حرف غير مدعوم أو مسار طويل جداً فتحتاج تدخلاً، وتفصل الـ Azure portal بين النوعين.

```mermaid
flowchart LR
    SRV["الخادم المسجل BR-FS01<br/>سجل Telemetry: 9102 9302 9121 9301"] -- "كل 15 دقيقة تقريباً" --> MON["Azure Monitor Metrics"]
    SRV --> PORTAL["الـ Azure portal: Registered servers<br/>Sync groups - Cloud tiering status"]
    MON --> AR["Alert rules"]
    AR --> AG["Action group<br/>بريد - SMS - Runbook"]
    SRV --> DBG["Debug-StorageSyncServer<br/>-FileSyncErrorsReport"]
```

#### مثال عملي

**1) قاعدة تنبيه بـ Azure CLI** تنبه فريق الملفات إذا توقف الـ Server عن الاتصال بالخدمة. الـ Metric الداخلي لنبضات الـ Server اسمه `StorageSyncServerHeartbeat`، وأسماء الـ Metrics الداخلية تظهر في الـ Azure portal عند إنشاء التنبيه وقد تختلف تسميتها المعروضة:

```bash
SSS_ID=$(az resource show -g rg-files-weu -n sss-corp-weu \
  --resource-type Microsoft.StorageSync/storageSyncServices --query id -o tsv)

az monitor action-group create -g rg-files-weu -n ag-fileops --short-name fileops \
  --action email fileops fileops@corp.example.com

az monitor metrics alert create -g rg-files-weu -n "afs-server-offline" --scopes "$SSS_ID" \
  --condition "max StorageSyncServerHeartbeat < 1" \
  --window-size 1h --evaluation-frequency 15m --severity 2 \
  --action ag-fileops --description "A registered server stopped sending heartbeats"
```

**2) فحص الـ Server محلياً بعد بلاغ:** نقرأ آخر نتيجتي Session مزامنة من سجل Telemetry:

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

الـ Session نجحت (`HResult: 0`) لكن ثلاثة ملفات فشلت في الرفع، فنستخرج أسماءها:

```powershell
Import-Module "C:\Program Files\Azure\StorageSyncAgent\StorageSync.Management.ServerCmdlets.dll"
Debug-StorageSyncServer -FileSyncErrorsReport
```

يعرض التقرير لكل ملف مساره ورمز الخطأ؛ ملف مفتوح بقفل من برنامج المحاسبة خطأ عابر، وملف ينتهي اسمه بمسافة أو نقطة خطأ دائم يحتاج إعادة تسمية.

#### الأخطاء الشائعة

- **الاعتماد على الـ Azure portal وحدها** دون قواعد تنبيه، فلا يعرف أحد بالمشكلة حتى يشتكي المستخدمون.
- **اعتبار `HResult = 0` في الحدث 9102 دليلاً على أن كل شيء سليم**؛ يجب النظر أيضاً إلى عدد الأخطاء لكل عنصر.
- **البحث عن أحداث المزامنة في سجل System أو Application**؛ هي في سجلات FileSync الخاصة.
- **تجاهل تحذير الـ Azure portal من قرب انتهاء صلاحية إصدار الـ Agent** (في صفحة Registered servers) حتى تتوقف المزامنة فعلاً.
- **ضبط تنبيه على Files not syncing بحد صفر**، فيضج بالأخطاء العابرة التي تزول وحدها.

#### استكشاف الأعطال

1. **Server online status صفر:** على الـ Server تحقق من خدمة `FileSyncSvc`، ثم من الحدث 9301، ثم من `Test-StorageSyncNetworkConnectivity` وإعدادات الـ Proxy والـ Firewall للـ Port 443، ومن صحة ساعة الـ Server.
2. **Sessions فاشلة متكررة (HResult غير صفري في 9102):** ابحث عن رمز الخطأ في صفحة أخطاء Azure File Sync؛ أخطاء المصادقة أو حذف المشاركة أو امتلاؤها تظهر هنا.
3. **ملفات عالقة:** صنفها بـ `Debug-StorageSyncServer -FileSyncErrorsReport` إلى عابرة ودائمة، وأصلح الدائمة (الأسماء والمسارات والصلاحيات).
4. **استدعاءات كثيرة جداً:** راجع الحدث 9059 أو Metric الاستدعاء حسب التطبيق لمعرفة البرنامج المسؤول (مكافحة فيروسات أو Backup أو فهرسة).
5. **وضع المساحة المنخفضة:** حرر مساحة أو خفف الاستدعاءات؛ الـ Server يعود للوضع الطبيعي تلقائياً عندما تتجاوز المساحة الحد.

#### نقاط مهمة للامتحان

- Metrics Azure File Sync مفعلة افتراضياً وتُرسل إلى Azure Monitor كل 15 دقيقة، وعليها تُبنى التنبيهات ومجموعات الإجراءات.
- سجل الـ Server الأهم: Applications and Services Logs > Microsoft > FileSync > Agent > Telemetry.
- الحدث 9102 لنتيجة الـ Session، و9302 للتقدم، و9121 لأخطاء الملفات، و9301 لاتصال الـ Server بالخدمة.
- `Debug-StorageSyncServer -FileSyncErrorsReport` يحدد الملفات التي لا تُزامن.
- Metric Server online status يكشف الـ Server المنقطع، وLow disk space mode يكشف مشكلات الطبقات السحابية.

#### أسئلة مراجعة

1. تريد أن يصلك بريد إذا توقف Server فرع عن الاتصال بخدمة المزامنة أكثر من ساعة. ماذا تُعد؟
   <details><summary>الإجابة</summary>قاعدة تنبيه في Azure Monitor على Metric Server online status (نبضات الـ Server) بشرط أقل من 1 خلال نافذة ساعة، مرتبطة بمجموعة إجراءات ترسل البريد.</details>
2. الحدث 9102 يظهر `HResult: 0` و`PerItemErrorCount: 12`. كيف تفسره؟
   <details><summary>الإجابة</summary>الـ Session نفسها اكتملت بنجاح، لكن 12 ملفاً فشلت مزامنتها. يجب استخراج أسمائها وأسباب فشلها بـ `Debug-StorageSyncServer -FileSyncErrorsReport` أو من الـ Azure portal.</details>
3. Metric الاستدعاء يرتفع كل ليلة إلى مئات الجيجابايت على Server بطبقات سحابية. ما السبب المرجح وكيف تتأكد؟
   <details><summary>الإجابة</summary>برنامج يقرأ كل الملفات ليلاً، غالباً Backup أو فحص مضاد فيروسات غير واعٍ بالطبقات السحابية. تتأكد من Metric الاستدعاء حسب التطبيق أو من الحدث 9059 الذي يذكر اسم التطبيق.</details>
4. أين تبحث على الـ Server عن أحداث تقدم المزامنة الجارية؟
   <details><summary>الإجابة</summary>في سجل Telemetry تحت Microsoft > FileSync > Agent، الحدث 9302 الذي يُسجل كل 5 إلى 10 دقائق أثناء الـ Session النشطة.</details>
5. الـ Azure portal تعرض الـ Server Offline، والحدث 9301 على الـ Server يُظهر حالة غير صفرية. ما الخطوات؟
   <details><summary>الإجابة</summary>الـ Server لا يستطيع التواصل مع الخدمة. اختبر الاتصال بـ `Test-StorageSyncNetworkConnectivity`، وراجع الـ Proxy والـ Firewall للـ Port 443، وتأكد من تشغيل FileSyncSvc وصلاحية إصدار الـ Agent.</details>

#### اللابات وبنك الأسئلة

- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/az-802/5.1.d.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).
- أقرب وحدة: [وحدة 05-04: التدقيق وسجلات الأحداث](../../../windows-server/05-security-and-troubleshooting/04-auditing-and-event-logs/README.md) لقراءة السجلات وتصفيتها بـ PowerShell.
- القسم [5.1.c](#topic-5.1.c) لإعداد المزامنة نفسها، والفصل السابع [المراقبة واستكشاف الأعطال](07-monitoring-troubleshooting.md) لـ Azure Monitor بشكل عام.
- Labs إضافية لهذا الموضوع: [WIN 06-05-02](../../../windows-server/06-hybrid-and-azure/05-hybrid-storage-and-files/labs/win-lab-06-05-02-azure-file-sync-deployment/README.md) (أساسي)، [WIN 06-05-04](../../../windows-server/06-hybrid-and-azure/05-hybrid-storage-and-files/labs/win-lab-06-05-04-dfsr-to-file-sync-migration/README.md) (متوسط)، [WIN 06-05-05](../../../windows-server/06-hybrid-and-azure/05-hybrid-storage-and-files/labs/win-lab-06-05-05-hybrid-file-services-fault-hunt/README.md) (متقدم).

<a id="topic-5.1.e"></a>
### 5.1.e — ترحيل DFS إلى Azure File Sync (Migrate Distributed File System (DFS) to Azure File Sync)

#### الشرح

يقع هذا الموضوع تحت الهدف 5.1 «إعداد Azure Files وإدارتها». كثير من الشركات تستخدم **نسخ DFS المتماثل (DFS Replication - DFS-R)** لإبقاء نسخة من بيانات المقر في كل فرع، و**مساحة أسماء DFS (DFS Namespaces - DFS-N)** لتقديم مسار موحد مثل `\\corp.example.com\Files\Finance` يوجّه كل مستخدم إلى أقرب Server. المشكلة أن كل فرع يحتاج قرصاً يتسع **للبيانات كلها**، وأن الـ Backup يجب أن يتم في مكان ما محلياً، وأن إصلاح DFS-R عند تعطله (Backlog ضخم، أو إيقاف غير نظيف للقاعدة) عمل مرهق.

Azure File Sync يقدم البديل: نسخة كاملة واحدة في مشاركة Azure (تُنسخ احتياطياً هناك)، وServers الفروع تخزن **الساخن فقط** بالطبقات السحابية. ولهذا توصي Microsoft في أغلب الحالات **باستبدال DFS-R بـ Azure File Sync** لأن كليهما حل Replication ولا معنى لتشغيلهما على البيانات نفسها دائماً. أما **DFS-N فيبقى** كما هو، لأنه طبقة أسماء لا نسخ، ويعمل بالكامل مع Azure File Sync: الأهداف (Folder targets) تبقى الـ File Servers نفسها، والمستخدمون لا يلاحظون التغيير.

**تذكر الاستثناء المهم:** DFS-R يُستخدم أيضاً لنسخ **SYSVOL** بين الـ Domain Controllers، وهذا لا يُرحل إلى Azure File Sync أبداً. الحديث هنا عن مجموعات النسخ التي تحمل بيانات المستخدمين فقط.

**متى يعمل الاثنان معاً؟** في حالتين: أثناء فترة الترحيل نفسها، وفي تصميم يكون فيه بعض Servers الفروع غير متصلة بالإنترنت أصلاً، فتجمع DFS-R بياناتها في Server مركزي (Hub)، والـ Server المركزي وحده يزامن مع Azure. ولتشغيلهما معاً قواعد:

- **عطّل الطبقات السحابية** على الوحدات التي تحتوي مجلدات تنسخها DFS-R، لأن DFS-R ستقرأ المؤشرات وتستدعي الملفات أو تنسخها بشكل غير صحيح.
- **لا تنشئ نقطة نهاية Server على مجلد DFS-R للقراءة فقط (Read-only replicated folder).**
- **نقطة نهاية Server واحدة فقط** يجوز أن تتداخل مع مسار DFS-R؛ تعدد نقاط النهاية المتداخلة مع مواقع DFS-R نشطة يسبب تعارضات.

**خطة الترحيل المعتمدة** (مجموعة نسخ واحدة تُستبدل بمجموعة مزامنة واحدة):

1. أنشئ مجموعة مزامنة تمثل Topology DFS-R التي ستستبدلها.
2. ابدأ بالـ Server الذي يحمل **البيانات الكاملة** (عادة Server المقر). ثبت الـ Agent وسجله وأنشئ نقطة نهاية Server على مسار المجلد المنسوخ، **دون طبقات سحابية**.
3. انتظر حتى ترتفع كل البيانات إلى المشاركة السحابية.
4. ثبت الـ Agent وسجل كل Server من Servers DFS-R الباقية.
5. **عطّل DFS-R.**
6. أنشئ نقطة نهاية Server على كل Server من الباقين، دون طبقات سحابية أيضاً. بما أن بياناتها متطابقة مع المشاركة تقريباً، فالدمج الأولي يمر سريعاً بلا تعارضات تُذكر.
7. تأكد من اكتمال المزامنة واختبر الـ Topology.
8. **أوقف DFS-R نهائياً** (احذف مجموعة النسخ؛ البيانات لا تُحذف من الأقراص).
9. الآن فقط فعّل الطبقات السحابية على نقاط النهاية التي تحتاجها (Servers الفروع ذات الأقراص الصغيرة).

**لماذا لا تُفعل الطبقات السحابية مبكراً؟** لأن DFS-R ما زالت تعمل في المراحل الأولى، والقاعدة تمنع اجتماعهما على الوحدة نفسها. ولماذا نبدأ بـ Server واحد ثم نعطل DFS-R قبل إضافة الباقين؟ حتى لا يعمل محركا نسخ على المجلد نفسه في الـ Server نفسه فينقلان التغيير ذاته مرتين بطريقين مختلفين.

**قبل البدء:** تأكد من أن **Backlog** في DFS-R صفر أو قريب منه بين كل الأعضاء، وإلا فبيانات بعض الفروع لم تصل بعد إلى الـ Server الكامل، وستضيع أو تظهر كتعارضات. وشغّل فحص التوافق لـ Azure File Sync على البيانات. وخطط **للحجم**: المشاركة يجب أن تتسع لكل البيانات، والـ Servers يجب أن تكون Windows Server 2016 أو أحدث وعلى NTFS.

**بديل آخر لمساحة الأسماء:** يمكن لاحقاً أن يشير أحد أهداف DFS-N مباشرة إلى مشاركة Azure Files (عبر مسار UNC للحساب) لمن يصل إلى الـ Port 445، لكن السيناريو المعتاد في الامتحان هو بقاء الأهداف على الـ Servers المحلية التي تخدم بوصفها ذاكرات مؤقتة.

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

**2) الـ Server الكامل أولاً:** بعد تسجيل `HQ-FS01` (كما في 5.1.c):

```powershell
New-AzStorageSyncServerEndpoint -Name 'HQ-FS01-finance' -SyncGroup $sg `
    -ServerResourceId $hq.ResourceId -ServerLocalPath 'D:\Shares\Finance'
```

وننتظر حتى تُظهر الـ Azure portal اكتمال الرفع (أو الحدث 9102 للرفع بلا أخطاء).

**3) تعطيل DFS-R** بعد تسجيل خادمي الفرعين، بتعطيل عضوية كل Server في المجلد المنسوخ؛ الملفات تبقى على الأقراص ومجموعة النسخ تبقى موجودة حتى مرحلة الإيقاف النهائي:

```powershell
Set-DfsrMembership -GroupName 'RG-Finance' -FolderName 'Finance' `
    -ComputerName 'HQ-FS01','BR-FS01','BR-FS02' -DisableMembership $true -Force
```

**4) نقاط نهاية الفرعين دون طبقات، ثم الإيقاف النهائي لـ DFS-R، ثم تفعيل الطبقات:**

```powershell
$br1 = Get-AzStorageSyncServer -ParentObject $sss | Where-Object FriendlyName -like 'BR-FS01*'
$br2 = Get-AzStorageSyncServer -ParentObject $sss | Where-Object FriendlyName -like 'BR-FS02*'
foreach ($srv in $br1, $br2) {
    New-AzStorageSyncServerEndpoint -Name "$($srv.FriendlyName)-finance" -SyncGroup $sg `
        -ServerResourceId $srv.ResourceId -ServerLocalPath 'E:\Shares\Finance'
}
# Later, after sync completes and is tested: retire DFS-R (data stays on disk), then enable tiering
Remove-DfsReplicationGroup -GroupName 'RG-Finance' -RemoveReplicatedFolders -Force
Set-AzStorageSyncServerEndpoint -InputObject (Get-AzStorageSyncServerEndpoint -ParentObject $sg -Name 'BR-FS01-finance') `
    -CloudTiering -VolumeFreeSpacePercent 30
```

**5) مساحة الأسماء** لا تتغير، ونتحقق من أن أهدافها ما زالت تعمل:

```powershell
Get-DfsnFolderTarget -Path '\\corp.example.com\Files\Finance' | Select-Object TargetPath, State, ReferralPriorityClass
```

حساب الفائدة: كان كل فرع يحتاج 1.5 TiB. بعد الترحيل، إذا كان قرص الفرع 600 GiB وPolicy المساحة 30%، يبقى محلياً قرابة 420 GiB من أسخن البيانات، ويمكن تقليص أقراص الفروع أو إعادة استخدامها.

#### الأخطاء الشائعة

- **ترحيل مجموعة SYSVOL** أو التفكير في ذلك؛ SYSVOL خارج نطاق Azure File Sync تماماً.
- **البدء قبل أن يصبح Backlog صفراً**، فتضيع تعديلات لم تصل إلى الـ Server الكامل أو تتحول إلى تعارضات.
- **تفعيل الطبقات السحابية بينما DFS-R ما زالت تنسخ** على الوحدة نفسها.
- **إنشاء نقاط نهاية على كل الـ Servers في وقت واحد مع بقاء DFS-R نشطة**، فيعمل محركا نسخ على المجلد نفسه.
- **حذف مساحة الأسماء** ظناً أن Azure File Sync يستبدلها؛ هو يستبدل DFS-R فقط.
- **وضع نقطة نهاية Server على عضو كان للقراءة فقط في DFS-R** دون إزالة هذا الدور أولاً.

#### استكشاف الأعطال

1. **ملفات تعارض كثيرة بعد إضافة Server فرع:** غالباً كان فيه تعديلات لم تُنسخ قبل تعطيل DFS-R. قارن النسخ يدوياً، وفي المرة القادمة تحقق من Backlog أولاً.
2. **الفرع يستدعي ملفات باستمرار بعد تفعيل الطبقات:** تحقق من عدم بقاء أي عضوية DFS-R على الوحدة بـ `Get-DfsrMembership`.
3. **المستخدمون يصلون إلى Server بعيد:** راجع ترتيب الإحالات (Referrals) وتكلفة المواقع في DFS-N، فالمشكلة في مساحة الأسماء لا في المزامنة.
4. **المزامنة الأولية للـ Server الكامل بطيئة جداً:** راجع الـ Bandwidth وحدود الخدمة، وتذكر أن المرحلة الأولى ترفع كل البيانات؛ يمكن البدء بها قبل موعد الترحيل بوقت كافٍ.

#### نقاط مهمة للامتحان

- Azure File Sync **يستبدل DFS-R** في معظم الحالات، و**DFS-N يبقى** ويعمل معه بالكامل.
- الترتيب: الـ Server ذو البيانات الكاملة أولاً دون طبقات، ثم تسجيل الباقين، ثم تعطيل DFS-R، ثم نقاط نهايتهم، ثم إيقاف DFS-R نهائياً، ثم تفعيل الطبقات.
- عند التشغيل المشترك: لا طبقات سحابية على وحدات DFS-R، ولا نقاط نهاية على مجلدات القراءة فقط، ونقطة نهاية واحدة فقط تتداخل مع موقع DFS-R.
- SYSVOL لا يُرحل.
- تحقق من Backlog الصفري قبل الترحيل.

#### أسئلة مراجعة

1. لديك ثلاثة Servers في مجموعة DFS-R. بأي Server تبدأ عند الترحيل إلى Azure File Sync، ولماذا؟
   <details><summary>الإجابة</summary>بالـ Server الذي يحمل مجموعة البيانات الكاملة (غالباً Server المقر)، لأنه سيرفع النسخة المرجعية إلى المشاركة السحابية، فتلتحق الـ Servers الأخرى بها لاحقاً بدمج سريع.</details>
2. فرع غير متصل بالإنترنت يجب أن يبقى ينسخ بياناته إلى المقر، والمقر يزامن مع Azure. هل يجوز الجمع بين DFS-R وAzure File Sync؟ وبأي شروط؟
   <details><summary>الإجابة</summary>نعم، هذه إحدى حالتي الجمع المدعومتين. بشرط تعطيل الطبقات السحابية على وحدة المقر التي فيها المجلد المنسوخ، وعدم وضع نقطة نهاية على مجلد للقراءة فقط، ووجود نقطة نهاية واحدة فقط تتداخل مع موقع DFS-R.</details>
3. هل يجب تعديل مساحة الأسماء `\\corp.example.com\Files` بعد الترحيل؟
   <details><summary>الإجابة</summary>لا في السيناريو المعتاد؛ الأهداف تبقى الـ Servers نفسها التي أصبحت ذاكرات مؤقتة لـ Azure File Sync، فيبقى المسار نفسه للمستخدمين.</details>
4. متى تفعّل الطبقات السحابية على Servers الفروع في خطة الترحيل؟
   <details><summary>الإجابة</summary>في النهاية، بعد تعطيل DFS-R وإيقافها نهائياً واكتمال المزامنة واختبارها، لأن الطبقات السحابية لا تُفعل على وحدات تعمل عليها DFS-R.</details>
5. لماذا يُعد التحقق من Backlog خطوة إلزامية قبل الترحيل؟
   <details><summary>الإجابة</summary>لأن الـ Backlog غير الصفري يعني تغييرات في أعضاء لم تصل بعد إلى الـ Server الكامل. إذا عُطلت DFS-R في هذه الحالة فقد تضيع هذه التغييرات أو تظهر تعارضات عند انضمام تلك الـ Servers إلى مجموعة المزامنة.</details>

#### اللابات وبنك الأسئلة

- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/az-802/5.1.e.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html). لكن DFS Labs هي نقطة البداية للترحيل:
- [Lab 04-02: مساحة أسماء على مستوى الـ Domain مع DFS Replication](../../../windows-server/04-infrastructure-services/02-dfs-namespaces-and-replication/labs/win-lab-04-02-dfs-namespace-replication/README.md) — المستوى الأساسي.
- [Lab 04-02-02: DFS متعدد المواقع وTopology Hub-and-Spoke والنسخ للقراءة فقط](../../../windows-server/04-infrastructure-services/02-dfs-namespaces-and-replication/labs/win-lab-04-02-02-multisite-dfs-hub-spoke-readonly/README.md) — المستوى المتوسط.
- [Lab 04-02-03: Backlog في DFSR والتعافي](../../../windows-server/04-infrastructure-services/02-dfs-namespaces-and-replication/labs/win-lab-04-02-03-dfsr-backlog-recovery/README.md) — المستوى المتقدم.
- [وحدة 04-02: مساحات أسماء DFS ونسخها المتماثل](../../../windows-server/04-infrastructure-services/02-dfs-namespaces-and-replication/README.md)، والأقسام [5.2.c](#topic-5.2.c) و[5.1.c](#topic-5.1.c).
- Labs إضافية لهذا الموضوع: [WIN 06-05-02](../../../windows-server/06-hybrid-and-azure/05-hybrid-storage-and-files/labs/win-lab-06-05-02-azure-file-sync-deployment/README.md) (أساسي)، [WIN 06-05-04](../../../windows-server/06-hybrid-and-azure/05-hybrid-storage-and-files/labs/win-lab-06-05-04-dfsr-to-file-sync-migration/README.md) (متوسط)، [WIN 06-05-05](../../../windows-server/06-hybrid-and-azure/05-hybrid-storage-and-files/labs/win-lab-06-05-05-hybrid-file-services-fault-hunt/README.md) (متقدم).

<a id="topic-5.1.f"></a>
### 5.1.f — الترحيل من مشاركات الملفات إلى Azure Files (Migrate from file shares to Azure Files)

#### الشرح

يقع هذا الموضوع تحت الهدف 5.1 «إعداد Azure Files وإدارتها». الترحيل الناجح لا يعني «نسخ الملفات» فقط، بل نقلها **بأمانة كاملة (Full fidelity)**: المحتوى، والسمات (Attributes)، والطوابع الزمنية، وقوائم الصلاحيات (ACLs) والمالك، ثم **تحويل المستخدمين (Cutover)** إلى الموقع الجديد بأقل توقف. ولذلك قبل اختيار الأداة يجب الإجابة عن أربعة أسئلة:

1. **ما الوجهة النهائية؟** مشاركة Azure يصل إليها المستخدمون مباشرة عبر SMB (يتطلب الـ Port 445 أو VPN)، أم نشر هجين بـ Azure File Sync يبقي Server محلياً كـ Cache؟
2. **ما المصدر؟** Windows Server 2016 أو أحدث، أم Server أقدم (2012 R2 وما قبله)، أم جهاز NAS أو Linux؟
3. **كم حجم البيانات والـ Bandwidth المتاح؟** هل يمكن نقلها عبر الشبكة في وقت معقول أم تحتاج نقلاً مادياً؟
4. **هل الهوية جاهزة؟** يجب إعداد المصادقة بالهوية على حساب التخزين (5.1.b) **قبل** النسخ، حتى تبقى ACLs ذات معنى بعد النقل.

**الأدوات المعتمدة ومتى تُستخدم:**

| الأداة | الفكرة | ملاحظات |
|---|---|---|
| Azure File Sync | ثبت الـ Agent على الـ Server الحالي فيرفع بياناته إلى المشاركة | الأسهل لـ Servers 2016+؛ يمكن بعد الانتهاء إزالة نقطة النهاية والاستغناء عن الـ Server، أو إبقاؤه Cache |
| Robocopy | نسخ إلى مشاركة Azure مربوطة على Server | مدمج في Windows، يحافظ على ACLs مع الخيارات الصحيحة، ويسمح بجولات متكررة سريعة |
| Azure Storage Mover | خدمة ترحيل مُدارة بـ Agent محلي (VM) | أمانة كاملة، وإدارة مركزية لمهام ترحيل كثيرة من NAS وServers |
| Azure Data Box | جهاز مادي يُشحن ممتلئاً إلى مركز بيانات Azure | لكميات ضخمة أو Links بطيئة؛ موجه أساساً لمشاركات SMB |
| Storage Migration Service | ميزة في Windows Server تنقل Server قديماً إلى Server جديد بهويته | للمصادر القديمة (2012 R2 وما قبله): انقل إلى Server 2019+ ثم انشر Azure File Sync |
| AzCopy | أداة سطر أوامر عبر REST | مدعومة لكنها ليست الخيار الموصى به لمشاركات SMB؛ `sync` لا يحذف من الوجهة ما حُذف من المصدر |

أدوات مثل Storage Explorer تفقد ACLs، فلا تصلح لترحيل File Server مؤسسي.

**Robocopy بالتفصيل:** النمط الموصى به هو النسخ **المتكرر**. الجولة الأولى تنقل كل شيء وقد تستغرق أياماً بينما المستخدمون يعملون على المصدر. الجولات التالية بالخيار `/MIR` تنقل الفروق فقط فتصبح أسرع كل مرة. وفي نافذة التحويل تُوقف الكتابة على المصدر، وتُشغل جولة أخيرة قصيرة، ثم يُوجه المستخدمون إلى الوجهة. أهم الخيارات:

- `/MIR`: يجعل الوجهة مرآة للمصدر، بما فيها **حذف** ما ليس في المصدر؛ لذلك يجب التأكد من أن الوجهة الصحيحة هي المحددة قبل التنفيذ.
- `/COPY:DATSO` للملفات و`/DCOPY:DAT` للمجلدات: البيانات والسمات والطوابع الزمنية، والأمان (ACLs) والمالك للملفات.
- `/B`: وضع الـ Backup، لقراءة الملفات حتى لو لم يكن للحساب صلاحية في ACL.
- `/IT`: يلتقط تغييرات ACL وحدها في الجولات التالية (حين لا يتغير المحتوى).
- `/MT:n`: عدد الخيوط المتوازية، و`/R:n /W:n`: إعادة المحاولة والانتظار، ويجب تقليلهما حتى لا يتعطل النسخ على ملف مقفل.
- `/UNILOG:<file>` مع `/NP /NFL /NDL`: سجل بصيغة Unicode دون إغراقه بأسماء كل ملف.
- `/XD "System Volume Information"`: استبعاد مجلد النظام.

**التحويل (Cutover):** الطرق المعتادة لتوجيه المستخدمين إلى الموقع الجديد دون تغيير عاداتهم: تحديث هدف DFS-N، أو تغيير خريطة محركات الأقراص بالـ Group Policy (Drive Maps في GPP)، أو في النموذج الهجين إبقاء اسم الـ Server نفسه إذا أصبح ذاكرة لـ Azure File Sync. وبعد التحويل اجعل المصدر للقراءة فقط مدة احتياطية قبل حذفه.

**تخطيط المشاركات:** المشاركة في Azure ليست مجلداً في Server؛ لها حدود حجم وأداء. وقد تجمع عدة مشاركات محلية في مشاركة Azure واحدة (بمزامنة الـ Root الذي يحتويها)، أو تفصل مشاركة كبيرة جداً إلى عدة مشاركات. وفي الدفع حسب الاستخدام ابدأ بمستوى Transaction optimized لتجنب تكلفة العمليات الكثيرة أثناء الترحيل.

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

**التقدير الزمني:** Link 1 Gbps بكفاءة 80% ينقل 0.8 Gbit في الثانية. 4 TiB تساوي 4 × 2^40 × 8 ≈ 3.52 × 10^13 بت، فالجولة الأولى تستغرق نحو 44,000 ثانية ≈ **12.2 ساعة** نظرياً، وعملياً أكثر بسبب ملايين الملفات الصغيرة. أما لو كان الـ Link 100 Mbps مستخدماً بنصف طاقته، فإن 1.5 TiB وحدها تحتاج نحو 73 ساعة، وهنا يصبح Data Box أو Azure File Sync خياراً أفضل.

**الجولة الأولى** على Server وسيط منضم إلى الـ Domain، بحساب له صلاحية كاملة على الوجهة عبر SMB (دور Storage File Data SMB Admin، أو ربط المشاركة بمفتاح الحساب مؤقتاً كما تفعل كثير من أدلة الترحيل) وعضو في Backup Operators على المصدر:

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

ستة ملفات فشلت (غالباً مقفلة)؛ تُعاد في الجولة التالية. **الجولات التالية** بالأمر نفسه مع سجل جديد، وتنقل الفروق فقط. **ليلة التحويل:** نجعل المشاركة القديمة للقراءة فقط ونغلق الـ Sessions المفتوحة، ثم الجولة الأخيرة، ثم نحدّث هدف مساحة الأسماء:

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
- **استخدام AzCopy sync أو Storage Explorer** لترحيل File Server مؤسسي.
- **ترحيل المصدر القديم (2012 R2) بتثبيت Azure File Sync عليه**؛ الـ Agent يحتاج 2016 أو أحدث.
- **نسيان أن المستخدمين المنزليين قد لا يصلون إلى الـ Port 445** بعد تحويلهم إلى مشاركة Azure مباشرة.

#### استكشاف الأعطال

1. **ملفات FAILED في سجل Robocopy:** ابحث في السجل عن رمز الخطأ؛ 32 يعني ملفاً مستخدماً، و5 يعني رفض وصول (أضف `/B` وتأكد من صلاحية Backup Operators)، والمسارات الطويلة تحتاج مراجعة.
2. **ACLs تظهر كـ SIDs غير معروفة على الوجهة:** المصادقة بالهوية غير مُعدة على الحساب أو المجموعات ليست من AD DS.
3. **الجولة الثانية بطيئة كالأولى:** تحقق من أن المصدر والوجهة لم يتغيرا، وأن الطوابع الزمنية تُنسخ (`/COPY:DATSO`)، وإلا يرى Robocopy كل الملفات مختلفة.
4. **فاتورة مرتفعة أثناء الترحيل:** راجع مستوى الوصول للمشاركة وانقله إلى Transaction optimized مؤقتاً.
5. **المستخدمون ما زالوا يكتبون على المصدر بعد التحويل:** تحقق من ذاكرة الإحالات في DFS-N لدى الـ Clients (`dfsutil cache referral flush`) ومن خرائط الأقراص القديمة في GPO.

#### نقاط مهمة للامتحان

- الأمانة الكاملة تعني نقل البيانات والسمات والطوابع الزمنية وACLs؛ Robocopy وAzure File Sync وStorage Mover وData Box تحققها.
- Robocopy: نسخ متكرر بـ `/MIR`، و`/COPY:DATSO` لنقل الأمان والمالك، و`/B` لوضع الـ Backup.
- Servers 2016+ تُرحل بسهولة بـ Azure File Sync؛ الأقدم تُنقل أولاً بـ Storage Migration Service إلى Server حديث.
- Data Box للبيانات الضخمة أو الـ Links البطيئة، وهو موجه أساساً لمشاركات SMB.
- أعد المصادقة بالهوية قبل النسخ، وابدأ الترحيل على مستوى Transaction optimized.

#### أسئلة مراجعة

1. Server Windows Server 2012 R2 يحمل 6 TiB، والفرع سيبقي Server محلياً. ما مسار الترحيل المناسب؟
   <details><summary>الإجابة</summary>نقل البيانات أولاً إلى Server Windows Server 2019 أو أحدث (مثلاً بـ Storage Migration Service أو Robocopy)، ثم تثبيت Azure File Sync عليه لمزامنتها مع مشاركة Azure، لأن الـ Agent لا يدعم 2012 R2.</details>
2. لماذا يُنصح بجولات Robocopy متكررة بدلاً من جولة واحدة في ليلة التحويل؟
   <details><summary>الإجابة</summary>لأن الجولة الأولى طويلة جداً، فتُنفذ والمستخدمون يعملون، ثم تنقل الجولات التالية بـ `/MIR` الفروق فقط، فتكون الجولة الأخيرة في نافذة التوقف قصيرة.</details>
3. ما الخيار في Robocopy الذي ينقل ACLs والمالك للملفات؟
   <details><summary>الإجابة</summary>`/COPY:DATSO`، حيث S تعني الأمان (ACLs) وO تعني المالك، إضافة إلى D للبيانات وA للسمات وT للطوابع الزمنية.</details>
4. شركة لديها 200 TiB على NAS وLink إنترنت 200 Mbps. ما الأداة الأنسب للدفعة الأولى؟
   <details><summary>الإجابة</summary>Azure Data Box لأن نقل 200 TiB عبر هذا الـ Link يستغرق أشهراً، ثم تُنقل الفروق بعد ذلك عبر الشبكة (Storage Mover أو Robocopy أو File Sync).</details>
5. بعد الترحيل ظهرت ACLs على الوجهة كمعرفات SIDs لا تُحل إلى أسماء. ما السبب الأرجح؟
   <details><summary>الإجابة</summary>عدم إعداد المصادقة المبنية على الهوية (مثل AD DS) على حساب التخزين، أو استخدام مجموعات محلية على الـ Server القديم بدلاً من مجموعات الـ Domain، فلا تُعرف هذه المعرفات في سياق المشاركة.</details>

#### اللابات وبنك الأسئلة

- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/az-802/5.1.f.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).
- أقرب Lab لفهم ACLs قبل نقلها: [Lab 04-01-03: البحث عن أسباب رفض الوصول في ACLs وطبقة المشاركة](../../../windows-server/04-infrastructure-services/01-file-storage-and-permissions/labs/win-lab-04-01-03-access-denied-hunt-acl-smb-audit/README.md) — المستوى المتقدم.
- [وحدة 04-01: تخزين الملفات وصلاحياتها](../../../windows-server/04-infrastructure-services/01-file-storage-and-permissions/README.md)، والأقسام [5.1.a](#topic-5.1.a) و[5.1.b](#topic-5.1.b) و[5.1.c](#topic-5.1.c).
- Labs إضافية لهذا الموضوع: [WIN 06-05-01](../../../windows-server/06-hybrid-and-azure/05-hybrid-storage-and-files/labs/win-lab-06-05-01-azure-file-share-basics/README.md) (أساسي)، [WIN 06-05-03](../../../windows-server/06-hybrid-and-azure/05-hybrid-storage-and-files/labs/win-lab-06-05-03-identity-based-azure-files-migration/README.md) (متوسط)، [WIN 06-05-05](../../../windows-server/06-hybrid-and-azure/05-hybrid-storage-and-files/labs/win-lab-06-05-05-hybrid-file-services-fault-hunt/README.md) (متقدم).

<a id="topic-5.2.a"></a>
### 5.2.a — إعداد الوصول إلى مشاركات Windows Server (Configure access to Windows Server file shares)

#### الشرح

يقع هذا الموضوع تحت الهدف 5.2 «إعداد مشاركات ملفات Windows Server وإدارتها». عندما يفتح مستخدم `\\FS01\Finance` تمر محاولته عبر **بوابتين** متتاليتين، وفهم هاتين البوابتين هو نصف ما يُسأل عنه في هذا الموضوع:

| | صلاحيات المشاركة (Share permissions) | صلاحيات NTFS |
|---|---|---|
| متى تُطبق | عند الوصول عبر الشبكة (SMB) فقط | محلياً وعبر الشبكة |
| الدقة | ثلاث صلاحيات على Root المشاركة: Full Control وChange وRead | Full Control وModify وRead & Execute وList folder contents وRead وWrite، وصلاحيات خاصة كثيرة، لكل ملف ومجلد، مع الوراثة |
| أين تُخزن | في تعريف المشاركة لدى خدمة Server | في واصف الأمان (Security descriptor) على كل كائن في نظام الملفات |

**القاعدة الذهبية:** داخل كل طبقة تُجمع صلاحيات المستخدم من كل مجموعاته (تراكمية)، ثم **الصلاحية الفعلية عبر الشبكة هي الأشد تقييداً بين الطبقتين**. مستخدم له Change على المشاركة وRead في NTFS يقرأ فقط؛ وآخر له Full Control في NTFS وRead على المشاركة يقرأ فقط عبر الشبكة، لكنه يكتب لو جلس على الـ Server نفسه.

**ترتيب التقييم داخل NTFS:** الرفض الصريح (Explicit Deny) ثم السماح الصريح ثم الرفض الموروث ثم السماح الموروث. ولذلك فسماح صريح على مجلد فرعي يتغلب على رفض موروث من الأب، وهي نقطة يحب الامتحان اختبارها. ويُفضل عموماً تجنب Deny واستخدام غياب السماح بدلاً منه.

**التصميم الموصى به:** امنح على المشاركة صلاحية واسعة (مثل Authenticated Users: Full Control أو Change)، وضع التحكم الحقيقي كله في NTFS، فيكون مكان الخطأ واحداً. وطبق نموذج **AGDLP**: الحسابات (Accounts) في مجموعات عامة (Global) تمثل الأدوار، والمجموعات العامة في مجموعات محلية للـ Domain (Domain Local) تمثل الصلاحية على المورد، مثل `DL-FS-Finance-Modify`، والصلاحية تُمنح للمجموعة المحلية فقط. وتذكر أن تغيير عضوية المجموعات لا يظهر إلا بعد تسجيل دخول جديد، لأن المجموعات مضمنة في رمز الوصول (Access token).

**الملكية (Owner) وCREATOR OWNER:** مالك الكائن يستطيع دائماً تغيير صلاحياته. والمسؤول يستطيع **أخذ الملكية** لاستعادة الوصول إلى مجلد أُغلق على الجميع. والمدخل `CREATOR OWNER` في ACL يمنح من ينشئ الملف صلاحيات معينة عليه، وهو مفيد في مجلدات الاستلام (Drop folders).

**إعدادات المشاركة الأخرى المهمة:**

- **التعداد المبني على الوصول (Access-Based Enumeration - ABE):** يخفي عن المستخدم الملفات والمجلدات التي لا يملك عليها صلاحية قراءة، فلا يرى أسماء مجلدات الأقسام الأخرى. هو خاصية للمشاركة، ومتاح كذلك لمساحات أسماء DFS.
- **الـ Cache دون اتصال (Offline files caching):** `Manual` (الافتراضي)، أو `Documents`، أو `Programs`، أو `None`، أو `BranchCache`. يُعطل لمشاركات بيانات التطبيقات.
- **التوافر المستمر (Continuous availability):** للمشاركات على Failover Cluster، تسمح بالـ Failover الشفاف دون انقطاع مقابض الملفات، وهي أساسية لـ Hyper-V وSQL Server على SMB.
- **التشفير لكل مشاركة** و**الحد الأقصى للمستخدمين**، ويُشرحان في [5.2.e](#topic-5.2.e).

**إنشاء المشاركة:** من **Server Manager > File and Storage Services > Shares > Tasks > New Share** تختار ملفاً شخصياً (Profile): **SMB Share – Quick** للمشاركة العامة، و**SMB Share – Advanced** الذي يضيف ملكية المجلد وتصنيفه وحصص FSRM، و**SMB Share – Applications** لـ Hyper-V وقواعد البيانات، و**NFS Share – Quick/Advanced** لـ Clients UNIX/Linux. أو بالأمر `New-SmbShare`، ولاحظ أنه إذا لم تحدد صلاحيات تُمنح Everyone صلاحية Read افتراضياً. وتوجد مشاركات إدارية مخفية (C$ وADMIN$ وIPC$)، وأي مشاركة ينتهي اسمها بـ `$` لا تظهر في التصفح لكنها ليست محمية بذلك.

**أداة الحسم:** تبويب **Effective Access** في **Advanced Security Settings** يحسب الصلاحية الفعلية لمستخدم أو مجموعة أو جهاز، بما فيها صلاحيات المشاركة عند فتحه من مسار المشاركة.

```mermaid
flowchart LR
    U["CORP\\omar<br/>رمز الوصول: المستخدم + مجموعاته"] --> S{"طبقة المشاركة<br/>تراكمي من كل المجموعات"}
    U --> N{"طبقة NTFS<br/>Deny صريح > Allow صريح > Deny موروث > Allow موروث"}
    S --> M["الأشد تقييداً"]
    N --> M
    M --> R["الوصول الفعلي عبر SMB"]
```

#### مثال عملي

المطلوب على `FS01`: مجلد `D:\Shares\Finance`، تقرأ فيه مجموعة `DL-FS-Finance-Read` وتعدل `DL-FS-Finance-Modify`، والمسؤولون Full Control، مع ABE ودون تخزين مؤقت.

```powershell
New-Item -Path 'D:\Shares\Finance' -ItemType Directory | Out-Null

# NTFS: remove inheritance, keep SYSTEM and Administrators, add AGDLP groups
icacls 'D:\Shares\Finance' /inheritance:r /grant:r 'SYSTEM:(OI)(CI)F' 'BUILTIN\Administrators:(OI)(CI)F' `
    'CORP\DL-FS-Finance-Modify:(OI)(CI)M' 'CORP\DL-FS-Finance-Read:(OI)(CI)RX'

# Share: wide share permission, real control in NTFS
New-SmbShare -Name 'Finance' -Path 'D:\Shares\Finance' -FullAccess 'NT AUTHORITY\Authenticated Users' `
    -FolderEnumerationMode AccessBased -CachingMode None

Get-SmbShareAccess -Name 'Finance'
```

مخرجات تمثيلية:

```text
Name    ScopeName AccountName               AccessControlType AccessRight
----    --------- -----------               ----------------- -----------
Finance *         NT AUTHORITY\Authenticated Users Allow        Full
```

ثم نختبر مستخدماً من مجموعة القراءة: نفتح **Properties > Security > Advanced > Effective Access** على `\\FS01\Finance`، ونختار `CORP\omar`، فتظهر Read وList وExecute فقط. ولو أُضيف `omar` حديثاً إلى `GG-Finance` فيجب أن يسجل الخروج والدخول قبل أن يعمل الوصول.

#### الأخطاء الشائعة

- **ترك صلاحية المشاركة الافتراضية Everyone: Read** ثم الاستغراب من عدم قدرة أحد على الكتابة رغم صلاحيات NTFS.
- **استخدام Deny لمجموعة كبيرة** (مثل Domain Users) فيُرفض معها المسؤولون أعضاء تلك المجموعة.
- **منح الصلاحيات للمستخدمين مباشرة** بدلاً من مجموعات AGDLP، فتصبح ACLs غير قابلة للصيانة.
- **قطع الوراثة بـ `/inheritance:r` دون إعادة SYSTEM والمسؤولين**، فيفقد الـ Backup ومضاد الفيروسات الوصول.
- **الاعتقاد بأن الشرطة `$` تؤمن المشاركة**؛ هي تخفيها فقط.
- **نسيان أن ABE يخفي فقط** ولا يمنع الوصول بالمسار المباشر إذا كانت ACL تسمح.

#### استكشاف الأعطال

1. **«Access is denied» عبر الشبكة ومحلياً يعمل:** المشكلة في طبقة المشاركة؛ راجع `Get-SmbShareAccess`.
2. **مرفوض في الحالتين:** راجع NTFS بتبويب Effective Access، وابحث عن Deny صريح. وغياب صلاحية Traverse على مجلد أب نادراً ما يكون السبب، لأن حق Bypass traverse checking ممنوح افتراضياً لـ Everyone، إلا إذا سُحب بالـ Group Policy.
3. **أُضيف إلى المجموعة ولا يعمل:** نفذ `whoami /groups` على جهاز المستخدم؛ إذا لم تظهر المجموعة فالرمز قديم ويحتاج تسجيل دخول جديداً.
4. **مجلد لا يستطيع أحد فتحه:** خذ الملكية بـ `takeown /f <path> /r /d y` (أو من Advanced Security) ثم أصلح ACL.
5. **التدقيق:** فعّل تدقيق File System وFile Share في نهج التدقيق المتقدم، وراجع الأحداث 4663 و5145 في سجل Security لمعرفة من رُفض ولماذا.

#### نقاط مهمة للامتحان

- الصلاحية الفعلية عبر الشبكة = الأشد تقييداً بين المشاركة وNTFS؛ وداخل كل طبقة الصلاحيات تراكمية.
- ترتيب NTFS: Deny صريح، Allow صريح، Deny موروث، Allow موروث.
- صلاحيات المشاركة ثلاث فقط: Full Control وChange وRead، ولا تُطبق على الوصول المحلي.
- ABE يخفي ما لا يملك المستخدم قراءته، والتوافر المستمر للمشاركات العنقودية.
- Effective Access يحسب الصلاحية الفعلية، وتغيير العضوية يحتاج رمزاً جديداً.

#### أسئلة مراجعة

1. مستخدم له Full Control على المشاركة، وModify في NTFS، ورفض Write صريح من مجموعة أخرى في NTFS. ماذا يستطيع عبر الشبكة؟
   <details><summary>الإجابة</summary>القراءة والتنفيذ دون الكتابة، لأن الرفض الصريح للكتابة يتغلب على السماح داخل NTFS، ثم الفعلي هو الأشد تقييداً مع المشاركة.</details>
2. المجلد الأب يرفض بالوراثة صلاحية Read لمجموعة، والمجلد الفرعي يسمح لها صراحة بـ Read. هل تقرأ المجموعة الفرعي؟
   <details><summary>الإجابة</summary>نعم، لأن السماح الصريح يتقدم على الرفض الموروث في ترتيب تقييم NTFS.</details>
3. تريد ألا يرى موظفو المبيعات أسماء مجلدات قسم الموارد البشرية في المشاركة نفسها. ما الإعداد؟
   <details><summary>الإجابة</summary>تفعيل Access-Based Enumeration على المشاركة (`-FolderEnumerationMode AccessBased`) مع ACLs لا تمنحهم القراءة على تلك المجلدات.</details>
4. مسؤول أنشأ مشاركة بالأمر `New-SmbShare -Name Data -Path D:\Data` دون تحديد صلاحيات، ومنح المستخدمين Modify في NTFS، لكنهم لا يستطيعون الحفظ. لماذا؟
   <details><summary>الإجابة</summary>لأن المشاركة أُنشئت بصلاحية Everyone: Read الافتراضية، والأشد تقييداً هو Read. الحل منح Change أو Full Control على المشاركة.</details>
5. لماذا يُنصح بمنح صلاحية واسعة على المشاركة وضبط NTFS بدقة؟
   <details><summary>الإجابة</summary>لأن NTFS أدق ويُطبق محلياً وعبر الشبكة ويدعم الوراثة، فيصبح مكان التحكم واحداً وتقل أخطاء التعارض بين الطبقتين.</details>

#### اللابات وبنك الأسئلة

- [Lab 04-01: صلاحيات NTFS والمشاركة وABE وFSRM والتخزين المرن](../../../windows-server/04-infrastructure-services/01-file-storage-and-permissions/labs/win-lab-04-01-ntfs-fsrm-abe/README.md) — المستوى الأساسي.
- [Lab 04-05: File Server Cluster بعقدتين مع Disk Witness وCAU](../../../windows-server/04-infrastructure-services/05-failover-clustering/labs/win-lab-04-05-failover-cluster-fs/README.md) — المستوى الأساسي.
- [Lab 04-01-03: البحث عن أسباب رفض الوصول: ACLs المحمية والملاك اليتامى وTraverse وطبقة المشاركة وتدقيق الوصول](../../../windows-server/04-infrastructure-services/01-file-storage-and-permissions/labs/win-lab-04-01-03-access-denied-hunt-acl-smb-audit/README.md) — المستوى المتقدم.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/az-802/5.2.a.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html). الشرح بالإنجليزية في [وحدة 04-01](../../../windows-server/04-infrastructure-services/01-file-storage-and-permissions/README.md)، وانظر [1.3.a](01-ad-ds.md#topic-1.3.a) لأنواع المجموعات ونطاقاتها.
- Labs إضافية لهذا الموضوع: [WIN 04-01-04](../../../windows-server/04-infrastructure-services/01-file-storage-and-permissions/labs/win-lab-04-01-04-storage-spaces-dedup-and-share-access/README.md) (متوسط).

<a id="topic-5.2.b"></a>
### 5.2.b — إعداد مدير موارد خادم الملفات (Configure File Server Resource Manager (FSRM))

#### الشرح

يقع هذا الموضوع تحت الهدف 5.2 «إعداد مشاركات ملفات Windows Server وإدارتها». **File Server Resource Manager (FSRM)** خدمة دور ضمن File and Storage Services تعطي المسؤول أدوات للتحكم في **كمية** ما يُخزن و**نوعه**، ولمعرفة **ماذا** يوجد على الـ Server، ولأتمتة التعامل مع الملفات حسب خصائصها. يُثبت بالميزة `FS-Resource-Manager` ويُدار من وحدة MMC «File Server Resource Manager» أو من وحدة PowerShell المسماة FileServerResourceManager. وخمس وظائف رئيسية:

**1) الحصص (Quotas):** تحدد الحجم الأقصى **لمجلد** (لا لمستخدم):

- **حصة صارمة (Hard quota):** تمنع الكتابة عند بلوغ الحد.
- **حصة مرنة (Soft quota):** لا تمنع شيئاً، بل للمراقبة والتنبيه فقط.
- **العتبات (Thresholds):** نسب مئوية (مثل 85% و95% و100%) يُنفذ عند بلوغها إجراء أو أكثر: بريد إلكتروني إلى المسؤول أو المستخدم، وحدث في سجل الأحداث، وتشغيل أمر، وإنشاء تقرير.
- **Template الحصة (Quota template):** تعريف قابل لإعادة الاستخدام؛ إذا عُدّل الـ Template يمكن تطبيق التعديل على كل الحصص المشتقة منه.
- **الحصة التلقائية (Auto-apply quota):** تطبق الـ Template على كل مجلد فرعي موجود **وكل مجلد فرعي يُنشأ لاحقاً**، وهي الحل المثالي لمجلدات المستخدمين الشخصية (Home folders).

والفرق عن **حصص NTFS القديمة (Disk quotas)**: تلك تُحسب لكل مستخدم على الوحدة كلها حسب ملكية الملفات، أما حصص FSRM فتُحسب لكل مجلد بغض النظر عن المالك.

**2) حجب الملفات (File screening):** يمنع أو يرصد حفظ أنواع معينة من الملفات بناءً على **مجموعات الملفات (File groups)** المعرفة بأنماط أسماء مثل `*.mp4` و`*.iso`. وهناك مجموعات جاهزة مثل «Audio and Video Files» و«Executable Files». والحجب نوعان: **نشط (Active)** يمنع الحفظ، و**سلبي (Passive)** يسمح ويسجل وينبه فقط. ويمكن إنشاء **استثناء (File screen exception)** لمجلد فرعي يحتاج تلك الأنواع. تذكر أن الحجب يعتمد على **امتداد الاسم** لا على محتوى الملف؛ إعادة تسمية الملف تتجاوزه. ومن الاستخدامات المعروفة حجب أنماط ملفات برامج الفدية المعروفة كإنذار مبكر.

**3) تقارير التخزين (Storage reports):** تقارير جاهزة مجدولة أو فورية: الملفات الكبيرة، والملفات المكررة، والملفات حسب المالك أو مجموعة الملفات، والملفات غير المستخدمة منذ مدة، واستخدام الحصص، وتدقيق الحجب، وغيرها، بصيغ HTML أو CSV أو غيرهما، وتُرسل بالبريد.

**4) تصنيف الملفات (File Classification Infrastructure - FCI):** تعرّف **خصائص تصنيف (Classification properties)** مثل `Confidentiality` بقيم High/Medium/Low، ثم **قواعد تصنيف (Classification rules)** تعطي الملفات قيمها تلقائياً بإحدى الطرق: **مصنف المجلد (Folder classifier)** حسب مكان الملف، أو **مصنف المحتوى (Content classifier)** حسب نص أو تعبير نمطي داخل الملف (مثل نمط رقم بطاقة)، أو مصنف PowerShell مخصص. والتصنيف يمكن أن يُشغل بجدول أو باستمرار للملفات الجديدة. وتُستخدم الخصائص في التقارير، وفي مهام إدارة الملفات، وفي **التحكم الديناميكي بالوصول (Dynamic Access Control)** عبر Policies الوصول المركزية.

**5) مهام إدارة الملفات (File management tasks):** تنفذ إجراء على الملفات التي تطابق شروطاً (خاصية تصنيف، أو عمر الملف، أو تاريخ آخر وصول/تعديل): **انتهاء الصلاحية (File expiration)** ينقل الملفات القديمة إلى مجلد أرشيف، أو **أمر مخصص (Custom)**. وتُشغل بجدول وتنبه المالكين قبل التنفيذ بعدد أيام.

**إعدادات البريد:** الإشعارات تحتاج ضبط SMTP Server وعناوين المرسل والمسؤول في **FSRM Options**، أو بالأمر `Set-FsrmSetting`. وهناك حد افتراضي يمنع تكرار الإشعار نفسه كثيراً (فاصل زمني بين الرسائل).

```mermaid
flowchart TB
    FSRM["FSRM على FS01"] --> Q["الحصص<br/>صارمة / مرنة - قوالب - تلقائية"]
    FSRM --> FS["حجب الملفات<br/>نشط / سلبي - مجموعات - استثناءات"]
    FSRM --> R["تقارير التخزين"]
    FSRM --> C["التصنيف<br/>خصائص + قواعد"]
    C --> FMT["مهام إدارة الملفات<br/>انتهاء صلاحية - أمر مخصص"]
    C --> DAC["Dynamic Access Control"]
```

#### مثال عملي

المطلوب على `FS01`: حصة صارمة 5 GiB لكل مجلد شخصي تحت `D:\Home` الحالي والمستقبلي مع تنبيه عند 85%، وحجب نشط لملفات الفيديو في `D:\Shares` مع استثناء لمجلد التسويق، وتقرير أسبوعي بالملفات الكبيرة.

```powershell
Install-WindowsFeature FS-Resource-Manager -IncludeManagementTools
Set-FsrmSetting -SmtpServer 'smtp.corp.example.com' -AdminEmailAddress 'fileops@corp.example.com' `
    -FromEmailAddress 'fsrm-fs01@corp.example.com'

# Quota template with an e-mail at 85 %
$mail = New-FsrmAction -Type Email -MailTo '[Admin Email];[Source Io Owner Email]' `
    -Subject 'Quota at 85% on [Quota Path]' -Body '[Source Io Owner] used [Quota Used Percent]% of [Quota Limit MB] MB.'
$th   = New-FsrmQuotaThreshold -Percentage 85 -Action $mail
New-FsrmQuotaTemplate -Name 'Home 5GB Hard' -Size 5GB -Threshold $th
New-FsrmAutoQuota -Path 'D:\Home' -Template 'Home 5GB Hard'

# File screening
New-FsrmFileScreen -Path 'D:\Shares' -IncludeGroup 'Audio and Video Files' -Active
New-FsrmFileScreenException -Path 'D:\Shares\Marketing' -IncludeGroup 'Audio and Video Files'

# Weekly large-files report
$sched = New-FsrmScheduledTask -Time (Get-Date '2027-01-04 06:00') -Weekly Monday
New-FsrmStorageReport -Name 'Weekly large files' -Namespace 'D:\Shares' -ReportType LargeFiles `
    -LargeFileMinimum 500MB -Schedule $sched -MailTo 'fileops@corp.example.com'

Get-FsrmQuota -Path 'D:\Home\*' | Select-Object Path, Size, Usage, SoftLimit
```

مخرجات تمثيلية:

```text
Path          Size       Usage      SoftLimit
----          ----       -----      ---------
D:\Home\omar  5368709120 4721139712     False
D:\Home\sara  5368709120  812646400     False
```

`SoftLimit = False` تعني حصة صارمة. المستخدم `omar` استهلك قرابة 88% (4721139712 ÷ 5368709120 ≈ 0.879)، فيكون قد وصله بريد العتبة 85%. القيم بين أقواس مربعة مثل `[Quota Path]` متغيرات جاهزة في FSRM تُستبدل عند الإرسال.

ولتصنيف تلقائي بالمكان: خاصية `Department` وقاعدة تضع القيمة Finance لكل ما تحت `D:\Shares\Finance`:

```powershell
New-FsrmClassificationPropertyDefinition -Name 'Department' -Type SingleChoice `
    -PossibleValue (New-FsrmClassificationPropertyValue -Name 'Finance'), (New-FsrmClassificationPropertyValue -Name 'HR')
New-FsrmClassificationRule -Name 'Finance folder' -Property 'Department' -PropertyValue 'Finance' `
    -Namespace @('D:\Shares\Finance') -ClassificationMechanism 'Folder Classifier'
Start-FsrmClassification -Confirm:$false
```

#### الأخطاء الشائعة

- **تطبيق حصة عادية على D:\Home** بدلاً من الحصة التلقائية، فلا تشمل المجلدات الجديدة للمستخدمين الجدد.
- **الخلط بين حصة FSRM لكل مجلد وحصة NTFS لكل مستخدم.**
- **حجب نشط دون استثناءات** يوقف عمل قسم يحتاج تلك الملفات فعلاً، أو تجربة الحجب مباشرة في الإنتاج بدلاً من البدء بحجب سلبي.
- **الاعتماد على الحجب كحماية أمنية**؛ هو مبني على الامتداد ويُتجاوز بإعادة التسمية.
- **عدم ضبط SMTP** فلا تصل أي إشعارات رغم تعريف العتبات.
- **تعديل الـ Template دون تطبيق التعديل على الحصص المشتقة**، فتبقى الحصص الموجودة على القيم القديمة.

#### استكشاف الأعطال

1. **المستخدم يرى «There is not enough space» والقرص فيه مساحة:** حصة صارمة؛ راجع `Get-FsrmQuota -Path`. والمساحة التي يراها الـ Client في المستكشف هي حد الحصة لا حجم القرص.
2. **لا تصل رسائل التنبيه:** اختبر الإعداد بـ `Send-FsrmTestEmail -ToEmailAddress ...` وراجع السماح بالترحيل (Relay) على SMTP Server.
3. **ملف يُرفض حفظه:** ابحث في سجل Application عن أحداث المصدر SRMSVC، وفيها اسم الحجب ومجموعة الملفات.
4. **الاستخدام في الحصة لا يطابق حجم المجلد:** نفذ `Update-FsrmQuota` لإعادة فحص الاستخدام.
5. **التصنيف لا يعطي قيماً:** تحقق من نطاق القاعدة (Namespace) ومن تشغيل التصنيف، ومن أن الملفات تدعم تخزين الخصائص.

#### نقاط مهمة للامتحان

- الحصة الصارمة تمنع، والمرنة تراقب؛ الحصة التلقائية تشمل المجلدات الفرعية الحالية والمستقبلية.
- حجب الملفات النشط يمنع، والسلبي يسجل فقط، ويعتمد على مجموعات ملفات بأنماط الأسماء، مع استثناءات للمجلدات الفرعية.
- التصنيف: خاصية + قاعدة (مجلد أو محتوى أو PowerShell)، ويُستخدم في مهام إدارة الملفات وDynamic Access Control.
- مهام إدارة الملفات تنفذ انتهاء الصلاحية أو أمراً مخصصاً على الملفات المطابقة.
- الإشعارات تحتاج إعداد SMTP في خيارات FSRM.

#### أسئلة مراجعة

1. تريد حداً 10 GiB لكل مجلد شخصي للموظفين الحاليين والجدد دون تدخل يدوي. ما الحل؟
   <details><summary>الإجابة</summary>Template حصة صارمة 10 GiB ثم حصة تلقائية (Auto-apply quota) على المجلد الأب للمجلدات الشخصية، فتُطبق على كل مجلد فرعي موجود أو جديد.</details>
2. الإدارة تريد معرفة من يحفظ ملفات فيديو قبل منعها. أي نوع حجب تبدأ به؟
   <details><summary>الإجابة</summary>حجب سلبي (Passive) يسمح بالحفظ ويسجل وينبه، فتعرف الحجم والمستخدمين قبل التحول إلى حجب نشط.</details>
3. هل يمنع الحجب النشط لملفات `*.exe` مستخدماً يعيد تسمية الملف إلى `setup.txt`؟
   <details><summary>الإجابة</summary>لا، لأن حجب الملفات يعتمد على نمط الاسم والامتداد لا على محتوى الملف.</details>
4. تحتاج نقل الملفات التي لم تُعدل منذ ثلاث سنوات في مشاركة المشاريع إلى مجلد أرشيف شهرياً. أي ميزة تستخدم؟
   <details><summary>الإجابة</summary>مهمة إدارة ملفات (File management task) من نوع انتهاء الصلاحية (File expiration) بشرط تاريخ آخر تعديل، مجدولة شهرياً.</details>
5. ما الفرق في الحساب بين حصة FSRM وحصة NTFS القديمة؟
   <details><summary>الإجابة</summary>حصة FSRM تُحسب على مجلد بغض النظر عن مالك الملفات، وحصة NTFS تُحسب لكل مستخدم على الوحدة كلها حسب ملكية الملفات.</details>

#### اللابات وبنك الأسئلة

- [Lab 04-01: صلاحيات NTFS والمشاركة وABE وFSRM والتخزين المرن](../../../windows-server/04-infrastructure-services/01-file-storage-and-permissions/labs/win-lab-04-01-ntfs-fsrm-abe/README.md) — المستوى الأساسي.
- [Lab 04-01-02: الأقراص والوحدات وتصنيف FSRM وإدارة الملفات ونسخ الظل وتقوية SMB وSMB عبر QUIC](../../../windows-server/04-infrastructure-services/01-file-storage-and-permissions/labs/win-lab-04-01-02-disks-fsrm-classification-smb-quic/README.md) — المستوى المتوسط.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/az-802/5.2.b.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html). الشرح بالإنجليزية في [وحدة 04-01](../../../windows-server/04-infrastructure-services/01-file-storage-and-permissions/README.md).
- Labs إضافية لهذا الموضوع: [WIN 04-01-05](../../../windows-server/04-infrastructure-services/01-file-storage-and-permissions/labs/win-lab-04-01-05-file-server-capacity-incident/README.md) (متقدم).

<a id="topic-5.2.c"></a>
### 5.2.c — تنفيذ DFS وإعداده (Implement and configure DFS)

#### الشرح

يقع هذا الموضوع تحت الهدف 5.2 «إعداد مشاركات ملفات Windows Server وإدارتها». **نظام الملفات الموزع (Distributed File System - DFS)** في Windows Server تقنيتان مستقلتان تُستخدمان معاً عادةً، ولكل منهما خدمة دور منفصلة:

**1) مساحات أسماء DFS (DFS Namespaces - DFS-N):** طبقة **أسماء** افتراضية. المستخدم يفتح `\\corp.example.com\Files\Finance`، والمسار لا يمثل Server حقيقياً بل يحيله إلى Server أو أكثر يحمل البيانات فعلاً. المكونات:

- **Server مساحة الأسماء (Namespace server):** يستضيف الـ Root ويجيب طلبات الإحالة.
- **Root مساحة الأسماء (Namespace root)** و**المجلدات (Folders)** داخله.
- **أهداف المجلد (Folder targets):** مسارات UNC حقيقية مثل `\\HQ-FS01\Finance` و`\\BR-FS01\Finance`.

ونوعان من مساحات الأسماء:

| | قائمة على الـ Domain (Domain-based) | مستقلة (Stand-alone) |
|---|---|---|
| المسار | `\\corp.example.com\Files` لا يعتمد على اسم Server | `\\FS01\Files` |
| التخزين | في AD DS | في سجل الـ Server |
| الإتاحة | عدة Servers مساحة أسماء | Failover Cluster للإتاحة العالية |
| ملاحظات | وضع Windows Server 2008 يدعم ABE وأكثر من 5000 مجلد | لبيئات بلا Domain أو تحتاج Cluster |

**الإحالات (Referrals):** عندما يطلب الـ Client مجلداً يعطيه الـ Server قائمة أهداف مرتبة. والترتيب الافتراضي يضع الأهداف في **موقع AD DS** الخاص بالـ Client أولاً، ثم البقية حسب الإعداد: **أقل تكلفة (Lowest cost)** حسب تكلفة الـ Site Links، أو **عشوائي (Random order)**، أو **استبعاد الأهداف خارج موقع الـ Client**. ويمكن تجاوز الترتيب لكل هدف بأولوية (First/Last among all targets أو among same-cost targets). و**إعادة الـ Client إلى الهدف المفضل (Client failback)** تعيده إلى هدف موقعه بعد عودته من العطل. ويخزن الـ Client الإحالة مدة (TTL)، افتراضياً 300 ثانية للـ Root و1800 ثانية للمجلدات، ولذلك لا يظهر أثر تغيير الأهداف فوراً.

**2) نسخ DFS المتماثل (DFS Replication - DFS-R):** محرك **نسخ** متعدد الرئيسيين (Multi-master) يبقي مجلدات متطابقة على عدة Servers، ويعتمد على USN journal لاكتشاف التغييرات على NTFS، وعلى **ضغط الفروق عن بعد (Remote Differential Compression - RDC)** لنقل الأجزاء المتغيرة من الملف فقط عبر الـ Links البطيئة. المكونات:

- **مجموعة النسخ (Replication group):** أعضاء (Servers) واتصالات بينهم، وTopology **شبكة كاملة (Full mesh)** أو **محور وأطراف (Hub and spoke)**.
- **المجلد المنسوخ (Replicated folder):** المجلد الذي يُنسخ، ولكل عضو مساره المحلي.
- **العضو الأساسي (Primary member):** مصدر البيانات المرجعي أثناء **المزامنة الأولية** فقط؛ محتواه يفوز على الأعضاء الآخرين في هذه المرحلة.
- **مجلد التجهيز (Staging):** منطقة مؤقتة لتجهيز الملفات قبل الإرسال؛ حصته الافتراضية 4 GB، والتوصية أن تساوي على الأقل حجم أكبر 32 ملفاً في المجلد المنسوخ (وأكبر 16 للمجلدات للقراءة فقط).
- **مجلد ConflictAndDeleted:** يحفظ الخاسر عند تعارض تعديلين، والملفات المحذوفة، ضمن حصة افتراضية 660 MB.
- **الجدول والـ Bandwidth (Schedule and bandwidth throttling):** لتقييد النسخ أثناء ساعات العمل.
- **المجلدات للقراءة فقط (Read-only replicated folders):** لعضو في فرع يجب ألا يغير البيانات.
- **المرشحات (Filters):** افتراضياً تُستبعد الملفات `~*` و`*.bak` و`*.tmp`، ولا تُنسخ الملفات ذات السمة المؤقتة (Temporary).

**صحة DFS-R:** **الـ Backlog** هو عدد التغييرات المنتظرة بين عضوين، ويُقرأ بـ `Get-DfsrBacklog`. والحدث 4104 يعلن اكتمال المزامنة الأولية. والحدث 2213 يعني أن قاعدة البيانات أُغلقت إغلاقاً غير نظيف وأن النسخ **متوقف** حتى يستأنفه المسؤول (السلوك الافتراضي منذ Windows Server 2012). وإذا انقطع عضو أكثر من **60 يوماً** (القيمة الافتراضية لـ MaxOfflineTimeInDays) يتوقف النسخ معه بالحدث 4012 لمنع إعادة ملفات قديمة محذوفة. وللمزامنة الأولية لمجموعات ضخمة يمكن **استنساخ قاعدة البيانات (Database cloning)** بـ `Export-DfsrClone` و`Import-DfsrClone` بعد نقل البيانات مسبقاً (Pre-seeding).

**ملاحظات تصميم:** لا تستخدم DFS-R لملفات تتغير باستمرار وتُفتح من عدة مواقع (لا يوجد قفل موزع للملفات، فيفوز آخر من يكتب)، ولا لملفات قواعد البيانات أو ملفات VHDX المشغلة. وللحالات الهجينة الحديثة يحل Azure File Sync محل DFS-R ([5.1.e](#topic-5.1.e)).

```mermaid
flowchart LR
    C["عميل في موقع BR1"] -- "1 طلب \\\\corp.example.com\\Files\\Finance" --> NS["خادم مساحة الأسماء"]
    NS -- "2 إحالة: BR-FS01 أولاً (الموقع نفسه) ثم HQ-FS01" --> C
    C -- "3 SMB" --> B["BR-FS01\\Finance"]
    B <-- "DFS-R مع RDC وجدول عرض نطاق" --> H["HQ-FS01\\Finance<br/>العضو الأساسي"]
```

#### مثال عملي

مساحة أسماء على مستوى الـ Domain `\\corp.example.com\Files` على اثنين من الـ Servers، فيها مجلد `Finance` بهدفين، مع نسخ DFS-R بينهما.

```powershell
Install-WindowsFeature FS-DFS-Namespace, FS-DFS-Replication, RSAT-DFS-Mgmt-Con -IncludeManagementTools  # on each server

# Namespace (root shares \\NS01\Files and \\NS02\Files must exist)
New-DfsnRoot -Path '\\corp.example.com\Files' -TargetPath '\\NS01\Files' -Type DomainV2 -EnableAccessBasedEnumeration $true
New-DfsnRootTarget -Path '\\corp.example.com\Files' -TargetPath '\\NS02\Files'
New-DfsnFolder -Path '\\corp.example.com\Files\Finance' -TargetPath '\\HQ-FS01\Finance' -EnableTargetFailback $true
New-DfsnFolderTarget -Path '\\corp.example.com\Files\Finance' -TargetPath '\\BR-FS01\Finance'

# Replication
New-DfsReplicationGroup -GroupName 'RG-Finance' |
    New-DfsReplicatedFolder -FolderName 'Finance' |
    Add-DfsrMember -ComputerName 'HQ-FS01','BR-FS01'
Add-DfsrConnection -GroupName 'RG-Finance' -SourceComputerName 'HQ-FS01' -DestinationComputerName 'BR-FS01'
Set-DfsrMembership -GroupName 'RG-Finance' -FolderName 'Finance' -ComputerName 'HQ-FS01' `
    -ContentPath 'D:\Shares\Finance' -PrimaryMember $true -StagingPathQuotaInMB 16384 -Force
Set-DfsrMembership -GroupName 'RG-Finance' -FolderName 'Finance' -ComputerName 'BR-FS01' `
    -ContentPath 'E:\Shares\Finance' -StagingPathQuotaInMB 16384 -Force
Update-DfsrConfigurationFromAD -ComputerName 'HQ-FS01','BR-FS01'
```

**حساب حصة التجهيز:** إذا كان مجموع أحجام أكبر 32 ملفاً في المجلد 14.2 GiB، فإن 16384 MB (16 GiB) تكفي:

```powershell
$sum = (Get-ChildItem 'D:\Shares\Finance' -Recurse -File | Sort-Object Length -Descending |
        Select-Object -First 32 | Measure-Object Length -Sum).Sum
'{0:N1} GiB' -f ($sum / 1GB)
```

ثم التحقق من الإحالة على Client في الفرع ومن الـ Backlog:

```powershell
dfsutil client property state '\\corp.example.com\Files\Finance'
Get-DfsrBacklog -GroupName 'RG-Finance' -FolderName 'Finance' -SourceComputerName 'HQ-FS01' -DestinationComputerName 'BR-FS01'
```

وعلى الـ Client يُظهر تبويب **DFS** في خصائص المجلد الهدف النشط حالياً.

#### الأخطاء الشائعة

- **اعتبار DFS-N حلاً للنسخ**؛ هي أسماء فقط، والأهداف تبقى مختلفة المحتوى ما لم يُعد DFS-R أو Azure File Sync.
- **ترك حصة التجهيز الافتراضية 4 GB** مع ملفات كبيرة، فيتباطأ النسخ وتتكرر أحداث تنظيف التجهيز.
- **تحديد العضو الأساسي الخطأ**، فتطغى بيانات قديمة على البيانات الصحيحة في المزامنة الأولية.
- **استخدام DFS-R لملفات يعدلها مستخدمون في موقعين في الوقت نفسه**، فتضيع تعديلات في ConflictAndDeleted.
- **ترك عضو منقطعاً أكثر من 60 يوماً** ثم إعادته فجأة.
- **نسيان أن تغيير الأهداف يظهر بعد انتهاء TTL الإحالة** على الـ Clients.

#### استكشاف الأعطال

1. **الـ Client يذهب إلى Server بعيد:** تحقق من موقع الـ Client في AD DS (`nltest /dsgetsite`)، ومن ترتيب الإحالة وتكاليف المواقع، وامسح ذاكرة الإحالات بـ `dfsutil cache referral flush`.
2. **الملفات لا تصل إلى الفرع:** اقرأ الـ Backlog، ثم سجل **DFS Replication** في Event Viewer؛ الحدث 2213 يحتاج استئناف النسخ بالأمر الوارد في نص الحدث نفسه.
3. **ملف عُدل في الموقعين واختفى تعديل:** ابحث عنه في `DfsrPrivate\ConflictAndDeleted` وفي ملف البيان `ConflictAndDeletedManifest.xml`.
4. **ملفات معينة لا تُنسخ أبداً:** راجع المرشحات والسمة المؤقتة (`fsutil usn readdata <file>` يظهر السمات).
5. **تقرير شامل:** `Write-DfsrHealthReport` ينشئ تقرير صحة لكل الأعضاء.

#### نقاط مهمة للامتحان

- DFS-N أسماء وإحالات، وDFS-R نسخ متعدد الرئيسيين؛ تقنيتان منفصلتان.
- مساحة الأسماء القائمة على الـ Domain تعطي مساراً مستقلاً عن الـ Servers وإتاحة بعدة Servers؛ المستقلة تُتاح بـ Cluster.
- الإحالة ترتب أهداف موقع الـ Client أولاً، ثم حسب التكلفة أو عشوائياً، وClient failback يعيده إلى المفضل.
- حصة التجهيز الافتراضية 4 GB، والتوصية حجم أكبر 32 ملفاً؛ ConflictAndDeleted افتراضياً 660 MB.
- العضو الأساسي مهم في المزامنة الأولية فقط؛ و`Get-DfsrBacklog` لقياس التأخر.
- المجلدات للقراءة فقط مناسبة لـ Servers الفروع التي لا يجب أن تغير البيانات.

#### أسئلة مراجعة

1. تريد أن يبقى مسار المستخدمين صالحاً حتى لو استُبدل الـ File Server باسم جديد. أي نوع مساحة أسماء تختار؟
   <details><summary>الإجابة</summary>مساحة أسماء قائمة على الـ Domain، لأن مسارها يبدأ باسم الـ Domain لا باسم Server، ويكفي تعديل أهداف المجلد عند الاستبدال.</details>
2. في المزامنة الأولية بين اثنين من الـ Servers فيهما نسخ مختلفة من البيانات، أيهما يفوز؟
   <details><summary>الإجابة</summary>العضو الأساسي (Primary member)، لأن محتواه يُعامل مرجعاً في المزامنة الأولية فقط، ثم يصبح كل الأعضاء متساوين.</details>
3. أكبر 32 ملفاً في مجلد منسوخ مجموعها 20 GiB. هل تكفي حصة التجهيز الافتراضية؟
   <details><summary>الإجابة</summary>لا، فالافتراضي 4 GB، والتوصية ألا تقل الحصة عن مجموع أكبر 32 ملفاً، أي 20 GiB على الأقل في هذه الحالة.</details>
4. بعد انقطاع كهرباء ظهر الحدث 2213 على Server فرع وتوقف النسخ. ما المعنى وما الإجراء؟
   <details><summary>الإجابة</summary>قاعدة بيانات DFS-R أُغلقت إغلاقاً غير نظيف، والإعداد الافتراضي يوقف النسخ لحماية البيانات. يُراجع الوضع ثم يُستأنف النسخ يدوياً بالأمر الوارد في نص الحدث.</details>
5. موظفو الفرع يجب أن يقرؤوا الكتالوج المنسوخ من المقر دون أن يعدلوه على Server الفرع. ما الإعداد؟
   <details><summary>الإجابة</summary>جعل عضوية Server الفرع في المجلد المنسوخ للقراءة فقط (Read-only replicated folder)، فلا تُقبل التعديلات المحلية ولا تُنسخ إلى الأعضاء الآخرين.</details>

#### اللابات وبنك الأسئلة

- [Lab 04-02: مساحة أسماء على مستوى الـ Domain مع DFS Replication](../../../windows-server/04-infrastructure-services/02-dfs-namespaces-and-replication/labs/win-lab-04-02-dfs-namespace-replication/README.md) — المستوى الأساسي.
- [Lab 04-02-02: DFS متعدد المواقع: تكلفة المواقع وServers مساحة أسماء في الفروع وHub-and-Spoke وجداول الـ Bandwidth والنسخ للقراءة فقط](../../../windows-server/04-infrastructure-services/02-dfs-namespaces-and-replication/labs/win-lab-04-02-02-multisite-dfs-hub-spoke-readonly/README.md) — المستوى المتوسط.
- [Lab 04-02-03: Backlog في DFSR والتعافي: الإيقاف غير النظيف والتعارضات والمرشحات وإعادة المزامنة](../../../windows-server/04-infrastructure-services/02-dfs-namespaces-and-replication/labs/win-lab-04-02-03-dfsr-backlog-recovery/README.md) — المستوى المتقدم.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/az-802/5.2.c.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html). الشرح بالإنجليزية في [وحدة 04-02](../../../windows-server/04-infrastructure-services/02-dfs-namespaces-and-replication/README.md)، ونسخ SYSVOL في [1.2.c](01-ad-ds.md#topic-1.2.c).

<a id="topic-5.2.d"></a>
### 5.2.d — إعداد SMB عبر QUIC (Configure Server Message Block (SMB) over QUIC)

#### الشرح

يقع هذا الموضوع تحت الهدف 5.2 «إعداد مشاركات ملفات Windows Server وإدارتها». المشكلة التي يحلها: موظف يعمل من فندق أو من المنزل يحتاج ملفات من Server الشركة. نشر الـ Port TCP 445 على الإنترنت خطأ أمني جسيم، وVPN مرهق للمستخدمين ويحتاج بنية خاصة. **SMB عبر QUIC (SMB over QUIC)** يقدم بديلاً: SMB نفسه يعمل داخل **TLS 1.3 Tunnel** يحمله بروتوكول **QUIC** على **UDP 443**، وهو Port مفتوح تقريباً في كل الشبكات. كل حركة SMB، بما فيها المصادقة والتفويض، تمر داخل الـ Tunnel المشفر ولا تظهر للشبكة الوسيطة، وداخل الـ Tunnel يعمل SMB كما هو: التوقيع والتشفير والصلاحيات وKerberos. ولذلك توصف الميزة أحياناً بأنها «VPN خاص بـ SMB».

**أين تتوفر؟**

| الجهة | الأنظمة المدعومة |
|---|---|
| الـ Server | **كل إصدارات Windows Server 2025** (Standard وDatacenter)، وWindows Server 2022 Datacenter: Azure Edition |
| الـ Client | Windows 11 (وبعض أنظمة الأجهزة المحمولة حسب الإصدار) |

وفي Windows Server 2022 العادي (Standard وDatacenter غير Azure Edition) لا يتوفر الـ Server، وهذا فرق يُسأل عنه كثيراً.

**متطلبات الشهادة:** الشهادة هي أساس الـ Tunnel، ويجب أن يثق بها الـ Client. مواصفاتها كما توثقها Microsoft:

- استخدام المفتاح: توقيع رقمي (Digital signature)، والغرض: **مصادقة الـ Server (Server Authentication)**.
- خوارزمية التوقيع SHA256 أو أقوى، والمفتاح ECDSA P-256 أو أقوى، أو RSA بطول 2048 على الأقل.
- **اسم بديل للموضوع (SAN)** لكل اسم DNS كامل يستخدمه الـ Clients للوصول إلى الـ Server، وحقل Subject موجود.
- مثبتة في مخزن **Local Computer > Personal** مع مفتاحها الخاص.
- صادرة من جهة موثوقة لدى الـ Clients: جهة إصدار مؤسسية (AD CS) للأجهزة المُدارة، أو جهة عامة.

ولا تضع **عناوين IP** في SAN ولا تتصل بالـ Server بعنوان IP، لأن ذلك يجبر المصادقة على NTLM حتى لو كان Kerberos متاحاً.

**ربط الشهادة:** بعد تثبيت الشهادة تُربط بالاسم بالأمر `New-SmbServerCertificateMapping -Name <FQDN> -Thumbprint <thumbprint> -StoreName My`، مرة لكل اسم في SAN. ويمكن الإعداد أيضاً من **Windows Admin Center > Files & file sharing > File server settings > SMB over QUIC** الذي يختار الشهادة وينشئ الربط.

**المصادقة عبر الإنترنت:** داخل الـ Tunnel يحاول الـ Client Kerberos، لكن الـ Client خارج الشبكة لا يصل إلى Domain Controller. الحل الموصى به **KDC Proxy**: خدمة على الـ Server (`kpssvc`) تستقبل طلبات Kerberos عبر HTTPS وتمررها إلى الـ Domain Controllers، مع Group Policy على الـ Clients يحدد عنوان الـ KDC Proxy للـ Domain. بدون KDC Proxy يرجع الـ Client إلى NTLMv2 داخل الـ Tunnel المشفر، وهو أقل أماناً ولا يُنصح بالاعتماد عليه.

**التحكم بوصول الـ Clients (Client access control):** افتراضياً يتصل أي Client يثق بسلسلة شهادة الـ Server. في Windows Server 2025 يمكن اشتراط أن يقدم الـ Client **شهادته الخاصة** وأن يكون في **قائمة سماح**: يُفعل ذلك بـ `Set-SmbServerCertificateMapping -RequireClientAuthentication $true`، ثم تُدار القوائم بـ `Grant-SmbClientAccessToServer` و`Revoke-SmbClientAccessToServer` للسماح، و`Block-SmbClientAccessToServer` للحظر، بمعرف الشهادة (بصمة SHA256 أو اسم الجهة المصدرة). هذا يضيف طبقة «الجهاز» قبل أن يبدأ أي حوار SMB.

**الشبكة والـ Firewall:** اسمح بـ **UDP 443 وارداً** إلى الـ File Server على الـ Interface العامة، و**لا تسمح بـ TCP 445 وارداً** من الإنترنت. ويمكن تغيير الـ Port الافتراضي إذا كان 443 مستخدماً (الـ Ports البديلة في 2025)، لكن الـ Client يجب أن يُعد لاستخدامه. وفي أجهزة Azure التي تعمل خلف الـ NAT يجب الاتصال بالاسم لا بالعنوان.

**الاتصال من الـ Client:** إذا لم يصل الـ Client إلى الـ Server عبر TCP، فإنه يجرب QUIC تلقائياً. ويمكن فرض QUIC بالأمر `net use Z: \\fs-edge.corp.example.com\Projects /TRANSPORT:QUIC`. وفي Windows 11 24H2 يسجل الـ Client اتصالات QUIC في سجل **Microsoft > Windows > SMBClient > Connectivity** بالحدث 30832، مما يسهل التحقق من استخدام QUIC فعلاً.

```mermaid
sequenceDiagram
    participant C as "عميل Windows 11 خارج الشبكة"
    participant FW as "الجدار الناري: UDP 443 فقط"
    participant FS as "FS-EDGE01 (Windows Server 2025)"
    participant DC as "وحدة تحكم بالمجال"
    C->>FW: QUIC + TLS 1.3 إلى fs-edge.corp.example.com:443
    FW->>FS: تمرير UDP 443
    FS-->>C: شهادة الخادم (SAN = fs-edge.corp.example.com)
    C->>FS: طلب Kerberos عبر KDC Proxy (HTTPS)
    FS->>DC: تمرير الطلب
    DC-->>C: بطاقة الخدمة عبر الوكيل
    C->>FS: جلسة SMB 3.1.1 داخل النفق
```

#### مثال عملي

الـ Server `FS-EDGE01` (Windows Server 2025 Standard) يُنشر في شبكة طرفية، واسمه الخارجي `fs-edge.corp.example.com` يُحل من الإنترنت إلى عنوان عام (نستخدم في المثال `203.0.113.40`). جهة الإصدار المؤسسية أصدرت شهادة من Template «SMB over QUIC Server» يحقق المتطلبات.

```powershell
# 1) Find the certificate by SAN and map it
$cert = Get-ChildItem Cert:\LocalMachine\My |
    Where-Object { $_.DnsNameList.Unicode -contains 'fs-edge.corp.example.com' -and
                   $_.EnhancedKeyUsageList.ObjectId -contains '1.3.6.1.5.5.7.3.1' }
New-SmbServerCertificateMapping -Name 'fs-edge.corp.example.com' -Thumbprint $cert.Thumbprint -StoreName My
Get-SmbServerCertificateMapping | Select-Object Name, Subject, Flags

# 2) Firewall: QUIC in, no SMB/TCP from the internet profile
New-NetFirewallRule -DisplayName 'SMB over QUIC (UDP 443)' -Direction Inbound -Protocol UDP -LocalPort 443 `
    -Action Allow -Profile Public
Get-NetFirewallRule -DisplayGroup 'File and Printer Sharing' | Where-Object Profile -match 'Public' |
    Disable-NetFirewallRule

# 3) Optional: require client certificates and allow one device certificate
Set-SmbServerCertificateMapping -Name 'fs-edge.corp.example.com' -RequireClientAuthentication $true
Grant-SmbClientAccessToServer -Name 'fs-edge.corp.example.com' -IdentifierType SHA256 -Identifier '<client-cert-sha256-hash>'
```

مخرجات تمثيلية للربط:

```text
Name                     Subject                      Flags
----                     -------                      -----
fs-edge.corp.example.com CN=fs-edge.corp.example.com  None
```

على جهاز Windows 11 للموظف خارج الشبكة:

```powershell
net use Z: \\fs-edge.corp.example.com\Projects /TRANSPORT:QUIC
Get-SmbConnection -ServerName fs-edge.corp.example.com | Select-Object ServerName, ShareName, Dialect
```

```text
ServerName               ShareName Dialect
----------               --------- -------
fs-edge.corp.example.com Projects  3.1.1
```

وللـ KDC Proxy (وهو اختياري لكنه موصى به) نعد على الـ Server حجز URL وربط الشهادة نفسها بالـ Port، ثم نجعل خدمة `kpssvc` تبدأ تلقائياً:

```powershell
netsh http add urlacl url=https://+:443/KdcProxy user="NT AUTHORITY\Network Service"
$appId = [guid]::NewGuid().ToString('B')
netsh http add sslcert hostnameport=fs-edge.corp.example.com:443 certhash=$($cert.Thumbprint) appid=$appId certstorename=MY
Set-Service -Name kpssvc -StartupType Automatic
Start-Service -Name kpssvc
```

وعلى الـ Clients يُنشر النهج **Computer Configuration > Administrative Templates > System > Kerberos > Specify KDC proxy servers for Kerberos clients** بإدخال اسمه `corp.example.com` وقيمته `<https fs-edge.corp.example.com:443:kdcproxy />`. وتتيح إصدارات حديثة من WAC إعداد KDC Proxy ضمن خطوات SMB over QUIC نفسها.

#### الأخطاء الشائعة

- **محاولة تفعيله على Windows Server 2022 Standard/Datacenter** العادي؛ يحتاج 2025 أو 2022 Azure Edition.
- **شهادة دون SAN صحيح**، أو بعنوان IP، أو من جهة لا يثق بها الـ Client، فيفشل الـ Tunnel.
- **ترك TCP 445 مفتوحاً من الإنترنت** «احتياطاً»، فيُلغى سبب الميزة.
- **نسيان KDC Proxy**، فتعمل الاتصالات بـ NTLM فقط، أو تفشل إذا كان NTLM محجوباً.
- **تفعيل اشتراط شهادة الـ Client دون إضافة الأجهزة إلى قائمة السماح**، فيُرفض الجميع.
- **الربط بالاسم الداخلي** بينما الشهادة تحمل الاسم الخارجي فقط.

#### استكشاف الأعطال

1. **لا اتصال إطلاقاً:** تأكد أن الـ Firewall والمزود يمرران UDP 443، وأن الاسم يُحل إلى العنوان العام الصحيح من خارج الشبكة.
2. **خطأ في الشهادة:** راجع `Get-SmbServerCertificateMapping` (هل الاسم مطابق؟) وصلاحية الشهادة وسلسلتها لدى الـ Client، ووجود المفتاح الخاص.
3. **الاتصال يعمل لكن بـ NTLM:** راجع إعداد KDC Proxy ونهج الـ Clients، وتأكد من عدم استخدام عنوان IP، ومن تسجيل أسماء الـ Server الخارجية كأسماء أساسية للخدمة (SPN) عند الحاجة.
4. **Client مرفوض بعد تفعيل التحكم بالوصول:** تحقق من أن شهادة الـ Client موجودة وأن معرفها في قائمة السماح، وأنه ليس في قائمة الحظر.
5. **التحقق من النقل المستخدم:** سجل SMBClient Connectivity (الحدث 30832) على Windows 11 24H2، أو `Get-SmbConnection` مع `Get-SmbMultichannelConnection`.

#### نقاط مهمة للامتحان

- SMB عبر QUIC: TLS 1.3 على **UDP 443**، بديل عن VPN للوصول إلى الملفات، ولا يُفتح TCP 445 من الإنترنت.
- الـ Server: كل إصدارات Windows Server 2025، أو 2022 Datacenter: Azure Edition؛ الـ Client: Windows 11.
- الشهادة: Server Authentication، SAN بكل الأسماء الكاملة، مفتاح ECDSA P-256 أو RSA 2048+، ثم `New-SmbServerCertificateMapping`.
- KDC Proxy يسمح بـ Kerberos من خارج الشبكة؛ بدونه يرجع الـ Client إلى NTLM.
- التحكم بوصول الـ Clients يشترط شهادة للـ Client وقائمة سماح عبر `Grant-SmbClientAccessToServer`.

#### أسئلة مراجعة

1. شركة تملك Windows Server 2022 Datacenter على Hardware محلي وتريد SMB عبر QUIC. ما الخيار؟
   <details><summary>الإجابة</summary>الترقية أو النشر على Windows Server 2025 (أي إصدار)، أو استخدام Windows Server 2022 Datacenter: Azure Edition، لأن الإصدار العادي من 2022 لا يدعم SMB Server عبر QUIC.</details>
2. ما الـ Ports التي تفتحها واردة على الـ Firewall لـ QUIC Server، وما الذي تغلقه؟
   <details><summary>الإجابة</summary>تفتح UDP 443 (أو الـ Port البديل المعد)، ولا تفتح TCP 445 من الإنترنت.</details>
3. المستخدمون يتصلون بنجاح، لكن سجلات الأمان تظهر مصادقة NTLM لكل جلساتهم. ما الإضافة المطلوبة؟
   <details><summary>الإجابة</summary>KDC Proxy على الـ Server مع الـ Group Policy على الـ Clients الذي يحدد الـ KDC Proxy، ليحصل الـ Clients على بطاقات Kerberos عبر HTTPS دون خط رؤية إلى الـ Domain Controllers.</details>
4. لماذا يُنصح بعدم وضع عنوان IP في SAN شهادة Server QUIC؟
   <details><summary>الإجابة</summary>لأن الاتصال بعنوان IP يجبر المصادقة على NTLM حتى لو كان Kerberos متاحاً، كما أن الاتصال عبر NAT بعنوان IP غير مدعوم.</details>
5. الإدارة تريد ألا يتصل بالـ Server إلا أجهزة الشركة المحمولة حتى لو عرف شخص كلمة مرور مستخدم. ما الميزة؟
   <details><summary>الإجابة</summary>التحكم بوصول SMB Clients عبر QUIC: `Set-SmbServerCertificateMapping -RequireClientAuthentication $true` ثم السماح لشهادات أجهزة الشركة بـ `Grant-SmbClientAccessToServer`، فيُرفض أي جهاز لا يقدم شهادة مسموحة قبل بدء SMB.</details>

#### اللابات وبنك الأسئلة

- [Lab 04-01-02: الأقراص والوحدات وتصنيف FSRM ونسخ الظل وتقوية SMB وSMB عبر QUIC](../../../windows-server/04-infrastructure-services/01-file-storage-and-permissions/labs/win-lab-04-01-02-disks-fsrm-classification-smb-quic/README.md) — المستوى المتوسط.
- [Lab 05-03-02: شهادات الخدمات: HTTPS مع SANs وLDAPS وSMB عبر QUIC](../../../windows-server/05-security-and-troubleshooting/03-pki-and-certificates/labs/win-lab-05-03-02-service-certificates-ldaps-smb-quic/README.md) — المستوى المتوسط.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/az-802/5.2.d.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html). الشرح بالإنجليزية في [وحدة 04-01](../../../windows-server/04-infrastructure-services/01-file-storage-and-permissions/README.md) و[وحدة 05-03: PKI والشهادات](../../../windows-server/05-security-and-troubleshooting/03-pki-and-certificates/README.md).
- Labs إضافية لهذا الموضوع: [WIN 06-05-06](../../../windows-server/06-hybrid-and-azure/05-hybrid-storage-and-files/labs/win-lab-06-05-06-smb-over-quic-deployment/README.md) (أساسي)، [WIN 06-05-07](../../../windows-server/06-hybrid-and-azure/05-hybrid-storage-and-files/labs/win-lab-06-05-07-smb-over-quic-fault-hunt/README.md) (متقدم).

<a id="topic-5.2.e"></a>
### 5.2.e — إعداد إعدادات SMB وإدارتها (Configure SMB settings and management)

#### الشرح

يقع هذا الموضوع تحت الهدف 5.2 «إعداد مشاركات ملفات Windows Server وإدارتها». بروتوكول **Server Message Block (SMB)** هو لغة مشاركة الملفات في Windows، وإعداداته تحدد الأمان والأداء والتوافق مع الأجهزة القديمة. تُدار الإعدادات على مستويين: **إعدادات الـ Server** بـ `Get/Set-SmbServerConfiguration` و**إعدادات الـ Client** بـ `Get/Set-SmbClientConfiguration`، إضافة إلى خصائص كل مشاركة بـ `Set-SmbShare`، ويمكن فرض كثير منها بالـ Group Policy.

**1) إصدارات البروتوكول (Dialects):** SMB 1 قديم وخطير (استغلته برامج فدية شهيرة)، وهو **معطل وغير مثبت افتراضياً** في الأنظمة الحديثة، ويجب أن يبقى كذلك: `Set-SmbServerConfiguration -EnableSMB1Protocol $false` وإزالة الميزة `FS-SMB1`. ثم SMB 2.x، ثم SMB 3.0 الذي أضاف التشفير وSMB Multichannel وSMB Direct والتوافر المستمر، ثم **SMB 3.1.1** الذي أضاف التحقق من سلامة ما قبل المصادقة (Pre-authentication integrity) وخوارزميات GCM. الطرفان يتفاوضان تلقائياً على أعلى إصدار مشترك. وفي Windows Server 2025 وWindows 11 24H2 يمكن تحديد **حد أدنى وأقصى** للإصدار على الـ Server والـ Client، مثل `-Smb2DialectMin SMB311` لرفض كل ما دون 3.1.1.

**2) التوقيع (SMB signing):** يضيف توقيعاً لكل رسالة يمنع التعديل في الطريق وهجمات الترحيل (Relay). يمكن أن يكون مطلوباً على الاتجاه الصادر (الـ Client) أو الوارد (الـ Server) أو كليهما. وتغير الافتراضي مؤخراً: **Windows Server 2025 يتطلب التوقيع للاتصالات الصادرة**، وWindows 11 24H2 (Enterprise وPro وEducation) يتطلبه صادراً ووارداً، والـ Domain Controllers تتطلبه وارداً منذ زمن. اشتراط التوقيع يكسر الاتصال بالأجهزة القديمة أو أجهزة NAS التي لا تدعمه، ويرفض الدخول كضيف (Guest). الإعداد: `-RequireSecuritySignature $true` على الـ Server أو الـ Client، أو نهج «Microsoft network server/client: Digitally sign communications (always)».

**3) التشفير (SMB encryption):** يشفر البيانات من طرف إلى طرف دون حاجة إلى IPsec. يُفعل **لكل مشاركة** (`Set-SmbShare -EncryptData $true`) أو **للـ Server كله** (`Set-SmbServerConfiguration -EncryptData $true`). الـ Clients القدامى (SMB 2.x) الذين لا يدعمون التشفير يُرفضون إذا كان `RejectUnencryptedAccess` مفعلاً (وهو الافتراضي). وفي 3.1.1 تُستخدم AES-128/256 بنمطي GCM وCCM، ويمكن ترتيب الخوارزميات بـ `-EncryptionCiphers`. وفي 2025 يمكن للـ Client نفسه أن **يفرض** التشفير على كل اتصالاته الصادرة: `Set-SmbClientConfiguration -RequireEncryption $true`. والتشفير لا يُفعل افتراضياً لأن له كلفة في المعالج، وإن كانت صغيرة على المعالجات الحديثة.

**4) حماية المصادقة في Windows Server 2025:**

- **محدد معدل المصادقة (Authentication rate limiter):** مفعل افتراضياً، يضيف تأخيراً **2 ثانية** بعد كل محاولة مصادقة فاشلة (NTLM أو PKU2U)، فيبطئ هجمات تخمين كلمات المرور بشكل هائل. يُضبط بـ `-InvalidAuthenticationDelayTimeInMs`.
- **حظر NTLM على SMB Client:** `Set-SmbClientConfiguration -BlockNTLM $true` يمنع الـ Client من إرسال NTLM إلى الـ Servers البعيدة، مع استثناءات لـ Servers محددة.
- **منع الدخول كضيف غير الآمن** وإزالة Ports NetBIOS من قواعد الـ Firewall الافتراضية لمشاركة الملفات.
- **التدقيق:** يمكن تدقيق الـ Clients الذين لا يدعمون التوقيع أو التشفير قبل فرضهما، ومعرفة استخدام QUIC.

**5) الأداء:** **SMB Multichannel** (مفعل افتراضياً) يستخدم عدة Network Interfaces أو عدة مسارات بين الـ Client والـ Server معاً لزيادة الإنتاجية والتحمل. و**SMB Direct** ينقل عبر RDMA ([5.3.f](#topic-5.3.f)). و**ضغط SMB (SMB compression)** يضغط البيانات أثناء النقل، ويفيد للملفات الكبيرة القابلة للضغط على الـ Links البطيئة، ويُفعل لكل مشاركة (`-CompressData $true`) أو يطلبه الـ Client. و**حدود الـ Bandwidth لـ SMB** (ميزة `FS-SMBBW`) تحدد نصيب فئات مثل الترحيل الحي (LiveMigration) أو حركة الـ VMs من SMB.

**6) إدارة الـ Sessions والملفات المفتوحة:** `Get-SmbSession` لمعرفة من متصل وبأي إصدار، و`Get-SmbOpenFile` و`Close-SmbOpenFile` لإغلاق ملف عالق، و`Get-SmbConnection` على الـ Client لمعرفة الإصدار المتفاوض عليه وهل الاتصال مشفر وموقع.

| الإعداد | الأمر | الافتراضي في Windows Server 2025 |
|---|---|---|
| SMB 1 | `EnableSMB1Protocol` | معطل والميزة غير مثبتة |
| التوقيع الصادر | `Set-SmbClientConfiguration -RequireSecuritySignature` | مطلوب |
| التوقيع الوارد | `Set-SmbServerConfiguration -RequireSecuritySignature` | غير مطلوب (مطلوب على الـ Domain Controllers) |
| تشفير الـ Server/المشاركة | `EncryptData` | معطل |
| تأخير المصادقة الفاشلة | `InvalidAuthenticationDelayTimeInMs` | 2000 مللي ثانية |
| Multichannel | `EnableMultiChannel` | مفعل |

```mermaid
flowchart TD
    A["عميل يتصل بـ \\\\FS01\\HR"] --> B{"تفاوض الإصدار<br/>ضمن الحد الأدنى والأقصى"}
    B -- "SMB 1 أو أقل من الحد" --> X["رفض"]
    B -- "3.1.1" --> C{"توقيع مطلوب؟"}
    C --> D{"المشاركة مشفرة؟"}
    D -- "نعم والعميل لا يدعم التشفير" --> X2["رفض (RejectUnencryptedAccess)"]
    D -- "نعم" --> E["جلسة موقعة ومشفرة AES-GCM"]
```

#### مثال عملي

Server `FS01` فيه مشاركة `HR` حساسة. المطلوب: التأكد من غياب SMB 1، وتشفير `HR` فقط، وفرض التوقيع الوارد، ومعرفة من سيتأثر قبل رفع الحد الأدنى للإصدار إلى 3.0.

```powershell
# Baseline
Get-SmbServerConfiguration | Select-Object EnableSMB1Protocol, RequireSecuritySignature, EncryptData,
    RejectUnencryptedAccess, EnableMultiChannel, InvalidAuthenticationDelayTimeInMs
Get-WindowsFeature FS-SMB1 | Select-Object Name, InstallState

# Who is connected and with which dialect?
Get-SmbSession | Group-Object Dialect | Select-Object Name, Count
```

مخرجات تمثيلية:

```text
EnableSMB1Protocol                 : False
RequireSecuritySignature           : False
EncryptData                        : False
RejectUnencryptedAccess            : True
EnableMultiChannel                 : True
InvalidAuthenticationDelayTimeInMs : 2000

Name     InstallState
----     ------------
FS-SMB1     Available

Name  Count
----  -----
3.1.1   212
2.1       3
```

ثلاث Sessions بإصدار 2.1 (جهاز NAS قديم وطابعات مسح ضوئي غالباً)؛ لذلك لن نرفع الحد الأدنى قبل استبدالها. ننفذ الباقي:

```powershell
Set-SmbShare -Name 'HR' -EncryptData $true -Force
Set-SmbServerConfiguration -RequireSecuritySignature $true -Force

# Later, after the legacy devices are replaced (Windows Server 2025):
Set-SmbServerConfiguration -Smb2DialectMin SMB300 -Force
```

وعلى Client نتحقق من الاتصال بالمشاركة المشفرة:

```powershell
Get-SmbConnection -ServerName FS01 | Select-Object ShareName, Dialect, Encrypted, Signed
```

```text
ShareName Dialect Encrypted Signed
--------- ------- --------- ------
HR        3.1.1        True  False
```

`Signed = False` مع `Encrypted = True` طبيعي: التشفير في SMB 3 (AES-GCM أو AES-CCM) مصادَق يوفر السلامة أيضاً، فلا تُضاف طبقة توقيع منفصلة على الرسائل المشفرة.

#### الأخطاء الشائعة

- **إعادة تثبيت SMB 1** لتشغيل جهاز قديم بدلاً من تحديثه أو عزله.
- **فرض التوقيع أو رفع الحد الأدنى للإصدار دون تدقيق مسبق**، فتنقطع أجهزة NAS والطابعات القديمة.
- **تفعيل `EncryptData` على مستوى الـ Server بينما بعض الـ Clients SMB 2.x**، فيُرفضون بسبب `RejectUnencryptedAccess`.
- **الاعتقاد بأن التشفير يغني عن صلاحيات NTFS**؛ التشفير يحمي الطريق لا الملف.
- **تعطيل Multichannel** لحل مشكلة أداء لم تُشخص.
- **الخلط بين التوقيع الصادر (الـ Client) والوارد (الـ Server)** عند قراءة الافتراضيات الجديدة.

#### استكشاف الأعطال

1. **جهاز قديم لا يتصل بعد التحديث إلى 2025:** تحقق إن كان يطلب SMB 1 أو الدخول كضيف أو لا يدعم التوقيع؛ سجل **Microsoft > Windows > SMBServer > Security** وسجل **SMBClient** يكشفان السبب.
2. **«Access denied» على مشاركة مشفرة لـ Client قديم:** الـ Client لا يدعم SMB 3؛ أحدثه بدلاً من إيقاف `RejectUnencryptedAccess`.
3. **ملف «مستخدم بواسطة عملية أخرى» على الـ Server:** `Get-SmbOpenFile | Where-Object Path -like '*budget*'` ثم `Close-SmbOpenFile -FileId <id>`.
4. **بطء غير مبرر:** راجع `Get-SmbMultichannelConnection` لمعرفة عدد المسارات، ومراقب الأداء لعدادات SMB Server Shares.
5. **مصادقة بطيئة جداً لحساب معين:** قد يكون محدد المعدل يؤخر محاولات فاشلة من خدمة تستخدم كلمة مرور قديمة؛ راجع أحداث الأمان 4625.

#### نقاط مهمة للامتحان

- SMB 1 معطل وغير مثبت افتراضياً، وSMB 3.1.1 هو الأحدث ويضيف سلامة ما قبل المصادقة وAES-GCM.
- Windows Server 2025 يتطلب التوقيع للاتصالات الصادرة افتراضياً؛ الـ Domain Controllers تتطلبه وارداً.
- التشفير لكل مشاركة أو للـ Server كله، و`RejectUnencryptedAccess` يرفض الـ Clients الذين لا يدعمونه؛ الـ Client في 2025 يستطيع فرض التشفير.
- محدد معدل المصادقة مفعل افتراضياً بتأخير 2 ثانية، و`BlockNTLM` على الـ Client يمنع NTLM.
- `Get-SmbSession` و`Get-SmbConnection` و`Get-SmbOpenFile` لإدارة الـ Sessions والتحقق.

#### أسئلة مراجعة

1. تريد تشفير حركة مشاركة الرواتب فقط دون التأثير على المشاركات الأخرى. ما الأمر؟
   <details><summary>الإجابة</summary>`Set-SmbShare -Name Payroll -EncryptData $true`، لأن التشفير يمكن تفعيله لكل مشاركة بدلاً من الـ Server كله.</details>
2. بعد ترقية File Server إلى Windows Server 2025 توقف جهاز NAS قديم عن الاتصال به كـ Client. ما أول شيء تفحصه؟
   <details><summary>الإجابة</summary>دعم الجهاز لتوقيع SMB والإصدار والمصادقة: الإعدادات الافتراضية الجديدة تتطلب التوقيع في اتجاهات معينة وترفض الضيف، وقد يحتاج الجهاز SMB 1 غير المثبت. سجلات SMBServer تحدد السبب، والحل تحديث الجهاز لا إضعاف الـ Server.</details>
3. ما فائدة محدد معدل المصادقة في Windows Server 2025، وما قيمته الافتراضية؟
   <details><summary>الإجابة</summary>يؤخر كل محاولة مصادقة فاشلة ثانيتين افتراضياً، فيصبح تخمين كلمات المرور عبر SMB بطيئاً جداً وغير مجدٍ.</details>
4. كيف تعرف قبل رفع الحد الأدنى لإصدار SMB أي الـ Clients سيتأثرون؟
   <details><summary>الإجابة</summary>بقراءة الـ Sessions الحالية `Get-SmbSession` وتجميعها حسب `Dialect` على فترة كافية، واستخدام التدقيق المتاح في 2025 للـ Clients الذين لا يدعمون التوقيع أو التشفير.</details>
5. ما الأمر الذي يمنع أجهزة Windows 11 في الشركة من إرسال NTLM إلى أي Server SMB؟
   <details><summary>الإجابة</summary>`Set-SmbClientConfiguration -BlockNTLM $true` (أو النهج المكافئ)، مع استثناءات لـ Servers محددة إن لزم.</details>

#### اللابات وبنك الأسئلة

- [Lab 04-01: صلاحيات NTFS والمشاركة وABE وFSRM](../../../windows-server/04-infrastructure-services/01-file-storage-and-permissions/labs/win-lab-04-01-ntfs-fsrm-abe/README.md) — المستوى الأساسي.
- [Lab 04-05: File Server Cluster بعقدتين](../../../windows-server/04-infrastructure-services/05-failover-clustering/labs/win-lab-04-05-failover-cluster-fs/README.md) — المستوى الأساسي.
- [Lab 05-01: خط الأساس الأمني وتقوية SMB وWindows LAPS](../../../windows-server/05-security-and-troubleshooting/01-hardening-and-security-policies/labs/win-lab-05-01-baseline-hardening-and-laps/README.md) — المستوى الأساسي.
- [Lab 04-01-02: تقوية SMB وSMB عبر QUIC](../../../windows-server/04-infrastructure-services/01-file-storage-and-permissions/labs/win-lab-04-01-02-disks-fsrm-classification-smb-quic/README.md) — المستوى المتوسط.
- [Lab 04-01-03: طبقة المشاركة وتشفير SMB وتدقيق الوصول](../../../windows-server/04-infrastructure-services/01-file-storage-and-permissions/labs/win-lab-04-01-03-access-denied-hunt-acl-smb-audit/README.md) — المستوى المتقدم.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/az-802/5.2.e.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html). الوحدتان: [04-01](../../../windows-server/04-infrastructure-services/01-file-storage-and-permissions/README.md) و[05-01: التقوية والـ Policies الأمنية](../../../windows-server/05-security-and-troubleshooting/01-hardening-and-security-policies/README.md).

<a id="topic-5.3.a"></a>
### 5.3.a — إعداد الأقراص والوحدات (Configure disks and volumes)

#### الشرح

يقع هذا الموضوع تحت الهدف 5.3 «إعداد تخزين Windows Server». قبل أي مشاركة أو Storage Spaces يجب أن يتحول القرص الخام إلى **وحدة تخزين (Volume)** عليها نظام ملفات. والسلسلة دائماً: **قرص (Disk)** ← **تهيئة بنمط أقسام (Partition style)** ← **قسم (Partition)** ← **تنسيق بنظام ملفات** ← **حرف أو مسار ربط**.

**أنماط الأقسام:**

| | MBR | GPT |
|---|---|---|
| أقصى حجم للقرص المستخدم | 2 TiB (بقطاعات 512 بايت) | ضخم جداً (عملياً حدود نظام الملفات) |
| عدد الأقسام | 4 أساسية (أو 3 وقسم ممتد) | 128 قسماً في Windows |
| الحماية | جدول واحد | نسختان من الجدول مع تحقق CRC |
| الإقلاع | BIOS القديم | UEFI (المطلوب في الأجهزة الحديثة والجيل الثاني في Hyper-V) |

القاعدة العملية: **GPT لكل قرص جديد**، وMBR فقط لتوافق قديم. والتحويل بين النمطين في Disk Management أو `diskpart` (`convert gpt`) يتطلب قرصاً فارغاً من الأقسام، أي حذفها وفقد بياناتها أولاً؛ أما قرص النظام فيُحول من MBR إلى GPT دون فقد بيانات بالأداة `mbr2gpt`.

**الأقراص الأساسية والديناميكية:** **الأساسية (Basic)** هي المعيار، وفيها أقسام عادية. **الديناميكية (Dynamic)** تقنية قديمة تتيح وحدات بسيطة وممتدة ومخططة ومنعكسة وRAID-5 برمجياً، وهي **مُهملة (Deprecated)** لكل الاستخدامات تقريباً، وMicrosoft توصي بـ **Storage Spaces** بدلاً منها ([5.3.b](#topic-5.3.b)). فلا تختر الديناميكي في تصميم جديد.

**عمليات الوحدة الأساسية:**

- **التمديد (Extend):** يحتاج مساحة غير مخصصة **ملاصقة** بعد القسم على القرص نفسه. يعمل مع NTFS وReFS، ويمكن تنفيذه والوحدة متصلة.
- **التقليص (Shrink):** متاح لـ NTFS فقط (ReFS لا يُقلص)، ومحدود بموقع الملفات غير القابلة للنقل.
- **مسارات الربط (Mount points):** بدلاً من حرف، تُربط الوحدة بمجلد فارغ على وحدة NTFS، مثل `D:\Data\Archive`، لتجاوز حد الأحرف أو لتوسيع شجرة مجلدات.
- **حجم وحدة التخصيص (Allocation unit size):** 4 KB هو الافتراضي لوحدات NTFS حتى 16 TB ومناسب لمعظم الحالات، و64 KB شائع لوحدات Hyper-V وSQL Server والـ Backup ذات الـ Blocks الكبيرة. ويؤثر الحجم على الحد الأقصى لحجم وحدة NTFS.

**حالة القرص الجديد:** على Windows Server تجعل **SAN Policy** الافتراضية الأقراص المشتركة الجديدة **غير متصلة (Offline)** (قيمتها الافتراضية Offline Shared)، ولذلك يظهر قرص iSCSI أو SAN، وأحياناً قرص مضاف حديثاً لـ VM، بحالة Offline، ويجب جعله Online وإزالة القراءة فقط قبل تهيئته. وقرص جديد تماماً يظهر بنمط **RAW** حتى تُهيئه.

**الأقراص الافتراضية (VHD/VHDX):** ملفات تمثل أقراصاً كاملة. VHDX أحدث ويدعم حتى 64 TB والحماية من التلف عند انقطاع الكهرباء. يمكن **ربطها (Mount)** في نظام الـ Host من Disk Management أو بالأمر `Mount-VHD` (وحدة Hyper-V) أو `Mount-DiskImage`، فتظهر كقرص عادي. وإدارتها من منظور Hyper-V في [3.1.j](03-virtual-machines.md#topic-3.1.j).

**أدوات الإدارة:** **Disk Management** (`diskmgmt.msc`)، و**Server Manager > File and Storage Services > Volumes > Disks**، و**Windows Admin Center > Storage**، و`diskpart` النصية، ووحدة **Storage** في PowerShell (`Get-Disk` و`Initialize-Disk` و`New-Partition` و`Format-Volume` و`Resize-Partition` و`Get-PartitionSupportedSize` و`Add-PartitionAccessPath` و`Set-Disk`)، وهي الأنسب للأتمتة وServer Core.

**نسخ الظل للمجلدات المشتركة (Shadow Copies of Shared Folders):** خاصية للوحدة تأخذ VSS Snapshots مجدولة (افتراضياً مرتين يومياً في أيام العمل عند تفعيلها من الـ GUI) فيستعيد المستخدمون الإصدارات السابقة بأنفسهم من تبويب Previous Versions، مع تخزين الـ Snapshots في مساحة ظل محدودة، ويُفضل وضعها على وحدة أخرى. هي ليست نسخاً احتياطياً لأنها على الـ Hardware نفسه.

```mermaid
flowchart LR
    D["Disk 2<br/>RAW / Offline"] --> O["Set-Disk: Online + ليس للقراءة فقط"]
    O --> I["Initialize-Disk GPT"]
    I --> P["New-Partition<br/>حرف أو مسار ربط"]
    P --> F["Format-Volume<br/>NTFS/ReFS + حجم وحدة التخصيص"]
    F --> V["وحدة جاهزة: مشاركة - نسخ ظل - حصص"]
```

#### مثال عملي

أُضيف إلى `FS01` قرص 2 TB لبيانات المشاريع، وقرص 500 GB سيُربط كمسار تحت `D:\Projects\Archive`، ثم نمدد الوحدة `E:` بعد توسيع قرصها الافتراضي.

```powershell
Get-Disk | Select-Object Number, FriendlyName, PartitionStyle, OperationalStatus, IsReadOnly, @{n='GB';e={[int]($_.Size/1GB)}}
```

مخرجات تمثيلية:

```text
Number FriendlyName       PartitionStyle OperationalStatus IsReadOnly   GB
------ ------------       -------------- ----------------- ----------   --
     0 Msft Virtual Disk  GPT            Online                 False  127
     1 Msft Virtual Disk  GPT            Online                 False  200
     2 Msft Virtual Disk  RAW            Offline                 True 2048
     3 Msft Virtual Disk  RAW            Offline                 True  500
```

```powershell
foreach ($n in 2,3) { Set-Disk -Number $n -IsOffline $false; Set-Disk -Number $n -IsReadOnly $false
                      Initialize-Disk -Number $n -PartitionStyle GPT }

New-Partition -DiskNumber 2 -UseMaximumSize -DriveLetter D |
    Format-Volume -FileSystem NTFS -AllocationUnitSize 4096 -NewFileSystemLabel 'Projects' -Confirm:$false

New-Item 'D:\Projects\Archive' -ItemType Directory | Out-Null
$p = New-Partition -DiskNumber 3 -UseMaximumSize
$p | Format-Volume -FileSystem NTFS -NewFileSystemLabel 'Archive' -Confirm:$false
$p | Add-PartitionAccessPath -AccessPath 'D:\Projects\Archive\'

# Extend E: after its virtual disk grew from 200 GB to 300 GB
Update-HostStorageCache
$max = (Get-PartitionSupportedSize -DriveLetter E).SizeMax
Resize-Partition -DriveLetter E -Size $max
Get-Volume -DriveLetter D,E | Select-Object DriveLetter, FileSystem, @{n='SizeGB';e={[int]($_.Size/1GB)}}
```

مخرجات تمثيلية:

```text
DriveLetter FileSystem SizeGB
----------- ---------- ------
          D NTFS         2048
          E NTFS          300
```

لاحظ أن القرص 2 بحجم 2 TB كان سيعمل بنمط MBR أيضاً لأنه لا يتجاوز الحد، لكن GPT هو الاختيار الصحيح لأي قرص جديد ولأي توسيع مستقبلي يتجاوز 2 TiB. وفي diskpart تُنفذ عملية التمديد بـ `select volume E` ثم `extend`.

#### الأخطاء الشائعة

- **تهيئة قرص كبير بـ MBR** ثم اكتشاف أن ما بعد 2 TiB غير قابل للاستخدام.
- **محاولة تمديد وحدة لا تليها مساحة غير مخصصة ملاصقة**، أو تمديدها إلى قرص آخر (يتطلب قرصاً ديناميكياً، وهو غير موصى به).
- **محاولة تقليص وحدة ReFS.**
- **نسيان أن القرص الجديد Offline وللقراءة فقط** بسبب SAN Policy.
- **تحويل الأقراص إلى ديناميكية** لتصميم جديد بدلاً من Storage Spaces.
- **وضع مساحة نسخ الظل على الوحدة نفسها المزدحمة** فتُحذف الـ Snapshots القديمة بسرعة.

#### استكشاف الأعطال

1. **القرص لا يظهر:** نفذ `Update-HostStorageCache` أو **Rescan Disks**، وتحقق من وجوده في Device Manager ومن اتصال iSCSI/SAN.
2. **«The disk is offline because of policy set by an administrator»:** SAN Policy؛ اجعله Online بـ `Set-Disk -IsOffline $false`.
3. **Extend Volume رمادي:** لا توجد مساحة ملاصقة؛ تحقق من ترتيب الأقسام بـ `Get-Partition -DiskNumber`، فقد يكون قسم الاسترداد بعد القسم.
4. **التقليص يتوقف عند حجم أكبر من المتوقع:** ملفات غير قابلة للنقل (ملف الترحيل، أو بيانات VSS)؛ راجع حدث Defrag 259 في سجل Application.
5. **مسار ربط لا يعمل:** يجب أن يكون المجلد فارغاً وعلى وحدة NTFS.

#### نقاط مهمة للامتحان

- MBR حتى 2 TiB و4 أقسام أساسية؛ GPT للأقراص الكبيرة وإقلاع UEFI وحتى 128 قسماً.
- الأقراص الديناميكية مهملة، والبديل Storage Spaces.
- التمديد يحتاج مساحة ملاصقة؛ التقليص لـ NTFS فقط.
- SAN Policy تجعل الأقراص الجديدة المشتركة Offline على Windows Server.
- الأوامر: `Initialize-Disk` و`New-Partition` و`Format-Volume` و`Resize-Partition` و`Get-PartitionSupportedSize` و`Add-PartitionAccessPath`.

#### أسئلة مراجعة

1. قرص 6 TB جديد على File Server. أي نمط أقسام تختار ولماذا؟
   <details><summary>الإجابة</summary>GPT، لأن MBR لا يستطيع استخدام أكثر من 2 TiB، وGPT يدعم الأقراص الكبيرة ويحمي جدول الأقسام بنسختين.</details>
2. وسعت قرص VHDX لـ Server من 200 GB إلى 300 GB، لكن الوحدة ما زالت 200 GB. ما الخطوات داخل الـ Server؟
   <details><summary>الإجابة</summary>إعادة فحص التخزين (`Update-HostStorageCache`)، ثم قراءة الحجم الأقصى بـ `Get-PartitionSupportedSize`، ثم `Resize-Partition` إلى هذا الحجم، بشرط أن تكون المساحة الجديدة ملاصقة للقسم.</details>
3. تحتاج مساحة 500 GB إضافية داخل المجلد `D:\Projects\Archive` دون حرف جديد. ما الحل؟
   <details><summary>الإجابة</summary>تنسيق الوحدة الجديدة وربطها بمسار ربط (Mount point) على المجلد الفارغ `D:\Projects\Archive` بالأمر `Add-PartitionAccessPath`.</details>
4. قرص iSCSI جديد يظهر في Disk Management بحالة Offline. لماذا؟
   <details><summary>الإجابة</summary>بسبب SAN Policy الافتراضية في Windows Server التي تجعل الأقراص المشتركة الجديدة Offline لحمايتها من الكتابة المتزامنة من عدة Servers؛ يُجعل Online يدوياً بعد التأكد.</details>
5. مسؤول يريد إنشاء RAID-5 برمجي بأقراص ديناميكية على Server جديد. ما توصيتك؟
   <details><summary>الإجابة</summary>استخدام Storage Spaces بمساحة Parity بدلاً من ذلك، لأن الأقراص الديناميكية مهملة، وStorage Spaces يقدم المرونة والتوسع وإدارة أفضل.</details>

#### اللابات وبنك الأسئلة

- [Lab 04-03-02: أساسيات iSCSI: الهدف والبادئ والأقراص والوحدات](../../../windows-server/04-infrastructure-services/03-iscsi-storage/labs/win-lab-04-03-02-iscsi-target-basics/README.md) — المستوى الأساسي.
- [Lab 04-01-02: الأقراص والوحدات وتصنيف FSRM ونسخ الظل وتقوية SMB](../../../windows-server/04-infrastructure-services/01-file-storage-and-permissions/labs/win-lab-04-01-02-disks-fsrm-classification-smb-quic/README.md) — المستوى المتوسط.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/az-802/5.3.a.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html). الشرح بالإنجليزية في [وحدة 04-01](../../../windows-server/04-infrastructure-services/01-file-storage-and-permissions/README.md)، وانظر [3.1.j](03-virtual-machines.md#topic-3.1.j) لإدارة الأقراص الافتراضية في Hyper-V.
- Labs إضافية لهذا الموضوع: [WIN 04-01-04](../../../windows-server/04-infrastructure-services/01-file-storage-and-permissions/labs/win-lab-04-01-04-storage-spaces-dedup-and-share-access/README.md) (متوسط)، [WIN 04-01-05](../../../windows-server/04-infrastructure-services/01-file-storage-and-permissions/labs/win-lab-04-01-05-file-server-capacity-incident/README.md) (متقدم).

<a id="topic-5.3.b"></a>
### 5.3.b — إعداد Storage Spaces وإدارتها (Configure and manage Storage Spaces)

#### الشرح

يقع هذا الموضوع تحت الهدف 5.3 «إعداد تخزين Windows Server». **مساحات التخزين (Storage Spaces)** هي طريقة Windows Server لبناء تخزين مرن ومحمي من أقراص عادية **دون وحدة RAID عتادية**. بدلاً من أن يرى النظام كل قرص منفصلاً، تجمع الأقراص في مجمع واحد، ثم تُقتطع منه أقراص افتراضية بالحماية والحجم المطلوبين. وهي الأساس الذي يقوم عليه Storage Spaces Direct ([5.3.c](#topic-5.3.c))، والبديل الحديث عن الأقراص الديناميكية.

**الطبقات الثلاث:**

1. **الأقراص المادية (Physical disks):** أقراص SAS أو SATA أو NVMe متصلة مباشرة أو عبر وحدة HBA بنمط التمرير (Pass-through)، وليس عبر RAID عتادي يخفي الأقراص. يجب أن تكون فارغة بلا أقسام وليست قرص النظام. الأقراص المؤهلة تظهر في **المجمع البدائي (Primordial pool)** وتحمل `CanPool = True`. ولا تُستخدم أقراص iSCSI أو Fibre Channel في Storage Spaces.
2. **مجمع التخزين (Storage pool):** مجموعة أقراص مادية تُدار ككيان واحد. يمكن إضافة أقراص لاحقاً لزيادة السعة، وتحديد قرص بوصفه **احتياطياً ساخناً (Hot spare)** يحل محل القرص المعطل تلقائياً.
3. **القرص الافتراضي (Virtual disk / Storage space):** يُقتطع من المجمع، ويظهر للنظام قرصاً عادياً يُهيأ ويُقسم ويُنسق. وعند إنشائه تختار:

**نوع المرونة (Resiliency):**

| النوع | أقل عدد أقراص | يتحمل | كفاءة السعة | الاستخدام |
|---|---|---|---|---|
| بسيط (Simple) | 1 | لا شيء | 100% | بيانات مؤقتة يمكن إعادة إنشائها |
| انعكاس ثنائي (Two-way mirror) | 2 | قرصاً واحداً | 50% | أغلب الأحمال العامة |
| انعكاس ثلاثي (Three-way mirror) | 5 | قرصين | حوالي 33% | أحمال حرجة مع أداء جيد |
| تكافؤ (Parity) | 3 | قرصاً واحداً | (n-1)/n تقريباً | أرشيف وBackup، كتابة أبطأ |
| تكافؤ مزدوج (Dual parity) | 7 | قرصين | أفضل في المجمعات الكبيرة | أرشيف كبير |

**نوع التجهيز (Provisioning):** **ثابت (Fixed)** يحجز المساحة كاملة من المجمع فوراً، و**رقيق (Thin)** يحجز عند الكتابة فقط، فيمكن الوعد بسعة أكبر من المتاح فعلاً (Over-provisioning)، لكن يجب مراقبة امتلاء المجمع لأن امتلاءه يوقف الكتابة على كل الأقراص الرقيقة.

**الأعمدة (Columns):** عدد الأقراص التي تُوزع عليها البيانات بالتوازي في كل شريحة؛ أعمدة أكثر تعني أداء أعلى، لكن **التوسع لاحقاً يحتاج إضافة أقراص بعدد يتناسب مع الأعمدة ونسخ البيانات**، فقرص افتراضي بانعكاس ثنائي وعمودين يحتاج إضافة أربعة أقراص ليتوسع بالطريقة نفسها.

**المستويات (Storage tiers):** إذا جمع المجمع أقراص SSD وHDD يمكن إنشاء قرص افتراضي بطبقتين: سريعة وسعوية، ومهمة مجدولة لتحسين المستويات (Storage Tiers Optimization) تنقل الـ Blocks الساخنة إلى SSD. وتُستخدم SSD أيضاً **ذاكرة كتابة مؤقتة (Write-back cache)** تمتص دفعات الكتابة.

**الوعي بالـ Enclosures (Enclosure awareness):** في التصاميم التي تتصل فيها الأقراص عبر عدة JBOD enclosures، يوزع Storage Spaces النسخ على الـ Enclosures المختلفة فيتحمل تعطل Enclosure بأكمله.

**صيانة الأقراص:** عند تعطل قرص يصبح القرص الافتراضي بحالة **Degraded** لكنه يعمل. الإصلاح: أضف قرصاً جديداً إلى المجمع، وعلّم القرص المعطل **متقاعداً (Retired)**، ثم شغّل **إصلاح القرص الافتراضي (Repair-VirtualDisk)** الذي يعيد بناء النسخ على الأقراص السليمة، ثم أزل القرص القديم من المجمع. وتُتابع عمليات الإصلاح بـ `Get-StorageJob`.

**Storage Spaces على Cluster:** مع أقراص SAS مشتركة في JBOD enclosures متصلة بعدة عقد يُستخدم «Clustered Storage Spaces» بوصفه تخزيناً مشتركاً للـ Cluster. أما الأقراص الداخلية لكل عقدة فهي من اختصاص Storage Spaces Direct.

```mermaid
flowchart TB
    PD["أقراص مادية: 2 SSD + 4 HDD<br/>CanPool = True"] --> POOL["Storage pool: Pool-Data"]
    POOL --> VD1["قرص افتراضي VD-Files<br/>انعكاس ثنائي - ثابت - مستويان"]
    POOL --> VD2["قرص افتراضي VD-Archive<br/>Parity - رقيق"]
    VD1 --> V1["وحدة F: ReFS"]
    VD2 --> V2["وحدة G: NTFS"]
```

#### مثال عملي

الـ File Server `FS02` فيه أربعة أقراص HDD بسعة 2 TB لكل منها. المطلوب قرص افتراضي بانعكاس ثنائي للملفات ووحدة ReFS، ثم استبدال قرص معطل.

```powershell
Get-PhysicalDisk -CanPool $true | Select-Object FriendlyName, SerialNumber, MediaType, BusType, @{n='GB';e={[int]($_.Size/1GB)}}

$disks = Get-PhysicalDisk -CanPool $true
New-StoragePool -FriendlyName 'Pool-Data' -StorageSubSystemFriendlyName 'Windows Storage*' -PhysicalDisks $disks

New-VirtualDisk -StoragePoolFriendlyName 'Pool-Data' -FriendlyName 'VD-Files' `
    -ResiliencySettingName Mirror -NumberOfDataCopies 2 -ProvisioningType Fixed -UseMaximumSize

Get-VirtualDisk -FriendlyName 'VD-Files' | Get-Disk | Initialize-Disk -PartitionStyle GPT -PassThru |
    New-Partition -DriveLetter F -UseMaximumSize |
    Format-Volume -FileSystem ReFS -NewFileSystemLabel 'Files' -Confirm:$false
```

**حساب السعة:** السعة الخام 4 × 2 TB = 8 TB، والانعكاس الثنائي يحفظ نسختين، فالسعة الصافية قرابة 4 TB، مطروحاً منها مساحة صغيرة للبيانات الوصفية للمجمع. ولو اخترنا Parity بأربعة أعمدة على الأقراص الأربعة لكانت السعة قرابة 6 TB (ثلاثة أعمدة بيانات وعمود تكافؤ؛ وبثلاثة أعمدة تنخفض الكفاءة إلى الثلثين)، لكن الكتابة ستكون أبطأ بوضوح.

**بعد أشهر تعطل قرص:**

```powershell
Get-VirtualDisk | Select-Object FriendlyName, OperationalStatus, HealthStatus
Get-PhysicalDisk | Where-Object HealthStatus -ne 'Healthy' | Select-Object FriendlyName, SerialNumber, OperationalStatus
```

مخرجات تمثيلية:

```text
FriendlyName OperationalStatus HealthStatus
------------ ----------------- ------------
VD-Files     Degraded          Warning

FriendlyName SerialNumber OperationalStatus
------------ ------------ -----------------
PhysicalDisk3 Z1X0A7QK    Lost Communication
```

```powershell
$bad = Get-PhysicalDisk -SerialNumber 'Z1X0A7QK'
Add-PhysicalDisk -StoragePoolFriendlyName 'Pool-Data' -PhysicalDisks (Get-PhysicalDisk -CanPool $true)
Set-PhysicalDisk -InputObject $bad -Usage Retired
Repair-VirtualDisk -FriendlyName 'VD-Files'
Get-StorageJob            # wait until the repair job completes
Remove-PhysicalDisk -StoragePoolFriendlyName 'Pool-Data' -PhysicalDisks $bad -Confirm:$false
```

المسار المكافئ في الـ GUI: **Server Manager > File and Storage Services > Volumes > Storage Pools**، ومنها New Storage Pool وNew Virtual Disk وRepair.

#### الأخطاء الشائعة

- **وضع الأقراص خلف RAID عتادي** ثم بناء Storage Spaces فوقه؛ Storage Spaces يحتاج رؤية الأقراص مباشرة.
- **اختيار Parity لأحمال كتابة عشوائية كثيفة** مثل الـ VMs، فيسوء الأداء.
- **التجهيز الرقيق دون مراقبة المجمع**، فيمتلئ فجأة وتتوقف كل الأقراص الرقيقة.
- **إضافة قرص واحد لتوسيع قرص افتراضي متعدد الأعمدة** ثم الاستغراب من عدم القدرة على التمديد.
- **إزالة القرص المعطل من المجمع قبل اكتمال الإصلاح.**
- **الظن أن الانعكاس Backup**؛ الحذف والتشفير بالفدية يُنسخان فوراً إلى كل النسخ.

#### استكشاف الأعطال

1. **قرص لا يظهر في المجمع البدائي:** تحقق من `CanPool` و`CannotPoolReason` في `Get-PhysicalDisk`؛ الأسباب المعتادة: فيه أقسام (امسحه بـ `Clear-Disk`)، أو نوع الناقل غير مدعوم، أو هو قرص النظام.
2. **قرص افتراضي Degraded:** حدد القرص غير السليم، واتبع الاستبدال والإصلاح، وراقب `Get-StorageJob`.
3. **قرص افتراضي Detached بعد إعادة التشغيل:** قد يكون عدد الأقراص المفقودة أكبر مما تتحمله المرونة؛ أعد توصيل الأقراص، ثم `Connect-VirtualDisk`.
4. **المجمع للقراءة فقط:** فقد النصاب (Quorum) من أقراص المجمع؛ أعد الأقراص المفقودة قبل أي تعديل.
5. **أداء ضعيف:** راجع عدد الأعمدة ونوع المرونة، ووجود ذاكرة كتابة مؤقتة على SSD.

#### نقاط مهمة للامتحان

- السلسلة: أقراص مادية ← مجمع ← قرص افتراضي ← وحدة.
- أقل عدد أقراص: Simple 1، وTwo-way mirror 2، وThree-way mirror 5، وParity 3، وDual parity 7.
- التجهيز الثابت يحجز فوراً، والرقيق يحجز عند الكتابة ويسمح بتجاوز السعة الفعلية.
- استبدال القرص: إضافة جديد، ثم Retired، ثم `Repair-VirtualDisk`، ثم إزالة القديم.
- Storage Spaces لا يعمل فوق RAID عتادي ولا على أقراص iSCSI/FC.

#### أسئلة مراجعة

1. لديك خمسة أقراص وتريد تحمل تعطل قرصين مع أداء كتابة جيد. أي مرونة تختار؟
   <details><summary>الإجابة</summary>الانعكاس الثلاثي (Three-way mirror)، لأنه يتحمل تعطل قرصين وحده الأدنى خمسة أقراص، وأداؤه في الكتابة أفضل من التكافؤ المزدوج الذي يحتاج سبعة أقراص.</details>
2. ستة أقراص بسعة 4 TB في انعكاس ثنائي. ما السعة الصافية التقريبية؟
   <details><summary>الإجابة</summary>حوالي 12 TB، لأن السعة الخام 24 TB والانعكاس الثنائي يحفظ نسختين من كل البيانات.</details>
3. قرص لا يظهر عند إنشاء المجمع، و`CannotPoolReason` يقول «Insufficient Capacity». ما السبب المعتاد وماذا تفعل؟
   <details><summary>الإجابة</summary>السبب المعتاد أن على القرص أقساماً قديمة فلا توجد عليه مساحة غير مخصصة؛ بعد التأكد من عدم الحاجة لبياناته امسحه بـ `Clear-Disk -RemoveData` (و`-RemoveOEM` إن لزم) فيصبح `CanPool = True`.</details>
4. ما خطورة إنشاء أقراص افتراضية رقيقة مجموعها أكبر من سعة المجمع؟
   <details><summary>الإجابة</summary>إذا امتلأ المجمع فعلياً تتوقف الكتابة على كل الأقراص الرقيقة فيه وقد تصبح غير متصلة، لذلك يجب مراقبة استهلاك المجمع وإضافة أقراص قبل امتلائه.</details>
5. قرص في مجمع بانعكاس ثنائي أصبح Lost Communication. ما الخطوات الصحيحة بالترتيب؟
   <details><summary>الإجابة</summary>إضافة قرص بديل إلى المجمع، ثم تعليم القرص المعطل Retired، ثم تشغيل `Repair-VirtualDisk` ومتابعة `Get-StorageJob` حتى الاكتمال، ثم إزالة القرص المعطل من المجمع.</details>

#### اللابات وبنك الأسئلة

- [Lab 04-01: صلاحيات NTFS والمشاركة وABE وFSRM والتخزين المرن (Storage Spaces)](../../../windows-server/04-infrastructure-services/01-file-storage-and-permissions/labs/win-lab-04-01-ntfs-fsrm-abe/README.md) — المستوى الأساسي.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/az-802/5.3.b.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html). الشرح بالإنجليزية في [وحدة 04-01](../../../windows-server/04-infrastructure-services/01-file-storage-and-permissions/README.md)، والقسم [5.3.c](#topic-5.3.c) لـ Storage Spaces Direct.
- Labs إضافية لهذا الموضوع: [WIN 04-01-04](../../../windows-server/04-infrastructure-services/01-file-storage-and-permissions/labs/win-lab-04-01-04-storage-spaces-dedup-and-share-access/README.md) (متوسط)، [WIN 04-01-05](../../../windows-server/04-infrastructure-services/01-file-storage-and-permissions/labs/win-lab-04-01-05-file-server-capacity-incident/README.md) (متقدم).

<a id="topic-5.3.c"></a>
### 5.3.c — تنفيذ Storage Spaces Direct وإدارتها (Implement and manage Storage Spaces Direct)

#### الشرح

يقع هذا الموضوع تحت الهدف 5.3 «إعداد تخزين Windows Server». **مساحات التخزين المباشرة (Storage Spaces Direct - S2D)** تأخذ فكرة Storage Spaces وتمدها عبر Failover Cluster: كل عقدة فيها أقراص **داخلية محلية**، وS2D يجمع أقراص كل العقد في **مجمع واحد مشترك افتراضياً**، ثم تُنشأ منه وحدات بمرونة موزعة على العقد، فتبقى البيانات متاحة حتى لو تعطل قرص أو عقدة كاملة. إنها **تخزين معرف بالبرمجيات (Software-defined storage)** بلا SAN ولا Enclosures مشتركة.

**كيف تعمل؟** طبقة **ناقل التخزين البرمجي (Software Storage Bus)** تجعل كل عقدة ترى أقراص كل العقد الأخرى عبر شبكة Ethernet باستخدام SMB 3 مع **SMB Direct (RDMA)** و**SMB Multichannel**. فوقها مجمع واحد، وعليه وحدات تُنسق عادة بـ **ReFS** وتُعرض بوصفها **Cluster Shared Volumes (CSV)** تحت `C:\ClusterStorage\`، فتراها كل العقد في الوقت نفسه.

**نمطا النشر:**

- **متقارب فائق (Hyperconverged):** Hyper-V وS2D على العقد نفسها؛ الـ VMs تعمل على CSV المحلية. الأبسط والأكثر شيوعاً.
- **متقارب (Converged / Disaggregated):** Cluster S2D يقدم التخزين عبر **Scale-Out File Server (SOFS)** بمشاركات SMB 3، وHyper-V Cluster منفصل يستهلكه؛ يسمح بتوسيع الحوسبة والتخزين بشكل مستقل.

**المتطلبات الرئيسية** (لـ Windows Server):

| البند | المتطلب |
|---|---|
| الإصدار | **Datacenter** |
| عدد الـ Servers | من 2 إلى 16، ويُفضل الطراز نفسه |
| الـ Hardware | معتمد في Windows Server Catalog، ويُفضل بتأهيل SDDC؛ ويجب اجتياز `Test-Cluster` |
| الأقراص | SATA أو SAS أو NVMe (وذاكرة دائمة PMem في الإصدارات التي تدعمها) متصلة بـ Server واحد فقط، و4 أقراص سعة على الأقل لكل Server؛ عبر HBA بنمط التمرير؛ **لا RAID ولا SAN ولا MPIO ولا SAS enclosures مشتركة** |
| تماثل الأقراص | عدد ونوع الأقراص نفسه في كل Server |
| أقراص الـ Cache | 32 GB على الأقل، واثنان على الأقل لكل Server عند استخدامها |
| الذاكرة | ذاكرة النظام والأحمال، **إضافة إلى 4 GB لكل TB** من سعة أقراص الـ Cache في كل Server |
| الشبكة | 10 Gbps على الأقل لـ Cluster من 2-3 عقد؛ و25 Gbps مع RDMA (iWARP أو RoCE) موصى بها للعقد الأكثر؛ ويمكن الربط المباشر دون Switch (Switchless) |
| الشاهد (Witness) | مطلوب، خاصة لـ Cluster العقدتين: شاهد سحابي (Cloud witness) أو مشاركة ملفات |

**الـ Cache:** يختار S2D تلقائياً **أسرع الأقراص** (NVMe أو SSD) لتكون Cache، ويربط كل قرص منها بعدد من أقراص السعة. مع HDD تخدم الذاكرة القراءة والكتابة، ومع أقراص سعة SSD تخدم الكتابة فقط. وفي نشر كله من النوع نفسه (All-flash) يمكن ألا توجد Cache.

**المرونة حسب عدد العقد:**

| العقد | الخيارات المعتادة |
|---|---|
| 2 | انعكاس ثنائي، أو **المرونة المتداخلة (Nested resiliency)** التي تتحمل فشلين متزامنين (عقدة وقرص) بسعة أقل |
| 3 | انعكاس ثلاثي (يتحمل فشلين) |
| 4 فأكثر | انعكاس ثلاثي، أو تكافؤ مزدوج، أو **تكافؤ مسرع بالانعكاس (Mirror-accelerated parity)** الذي يكتب في طبقة انعكاس وينقل الـ Blocks الباردة إلى التكافؤ |

ويُترك **احتياطي سعة (Reserve capacity)** غير مخصص يعادل قرص سعة واحداً لكل Server (حتى أربعة أقراص) ليتمكن S2D من **الإصلاح في المكان** فور تعطل قرص دون انتظار البديل.

**الإدارة اليومية:**

- **خدمة الصحة (Health Service):** مدمجة، تراقب الـ Cluster وتعرض الأعطال (`Get-HealthFault`) والأداء (`Get-ClusterPerformanceHistory`).
- **صيانة عقدة:** `Suspend-ClusterNode -Drain` ينقل الأدوار ويوقف العقدة مؤقتاً، ثم بعد العودة `Resume-ClusterNode -Failback Immediate`، ثم **انتظار اكتمال مهام الإصلاح** (`Get-StorageJob`) قبل إيقاف أي عقدة أخرى. هذه أهم قاعدة تشغيلية: إيقاف عقدة ثانية قبل اكتمال المزامنة قد يفقدك الوصول إلى البيانات.
- **التوسع:** إضافة أقراص أو عقد؛ S2D يضمها تلقائياً ويعيد التوازن.
- **Cluster-Aware Updating (CAU)** يطبق خطوات الصيانة نفسها تلقائياً.
- **WAC** يقدم لوحات كاملة لـ S2D والأقراص والوحدات.

```mermaid
flowchart TB
    subgraph N1["Node1"]
        C1["2 NVMe ذاكرة مؤقتة"] --- H1["4 HDD سعة"]
    end
    subgraph N2["Node2"]
        C2["2 NVMe"] --- H2["4 HDD"]
    end
    subgraph N3["Node3"]
        C3["2 NVMe"] --- H3["4 HDD"]
    end
    N1 & N2 & N3 -- "Software Storage Bus عبر SMB Direct/RDMA" --> POOL["S2D pool واحد"]
    POOL --> CSV["وحدة CSV بـ ReFS<br/>انعكاس ثلاثي<br/>C:\\ClusterStorage\\VMs"]
    CSV --> VM["أجهزة Hyper-V افتراضية"]
```

#### مثال عملي

Cluster متقارب فائق من أربع عقد `HCI01`–`HCI04` (Windows Server 2025 Datacenter)، في كل منها قرصا NVMe بسعة 1.6 TB للـ Cache وأربعة أقراص HDD بسعة 4 TB.

```powershell
$nodes = 'HCI01','HCI02','HCI03','HCI04'
Invoke-Command -ComputerName $nodes -ScriptBlock {
    Install-WindowsFeature Hyper-V, Failover-Clustering, Data-Center-Bridging -IncludeManagementTools -Restart }

Test-Cluster -Node $nodes -Include 'Storage Spaces Direct','Inventory','Network','System Configuration'
New-Cluster -Name 'HCI-CL01' -Node $nodes -NoStorage -StaticAddress 10.10.20.50
Set-ClusterQuorum -Cluster 'HCI-CL01' -CloudWitness -AccountName 'stwitnesscorp' -AccessKey (Read-Host -AsSecureString 'Storage key' | ForEach-Object { [Net.NetworkCredential]::new('', $_).Password })

Enable-ClusterStorageSpacesDirect -CimSession 'HCI-CL01'
New-Volume -CimSession 'HCI-CL01' -StoragePoolFriendlyName 'S2D*' -FriendlyName 'VMs01' `
    -FileSystem CSVFS_ReFS -ResiliencySettingName Mirror -PhysicalDiskRedundancy 2 -Size 4TB
```

**حسابات التصميم:** السعة الخام 4 عقد × 4 أقراص × 4 TB = 64 TB. نحجز قرص سعة لكل عقدة (حتى أربعة) = 16 TB، فيبقى 48 TB. والانعكاس الثلاثي يحفظ ثلاث نسخ، فالسعة الصافية القصوى 16 TB، أي 25% من الخام. والذاكرة الإضافية لكل عقدة: Cache 2 × 1.6 = 3.2 TB × 4 GB = 12.8 GB فوق احتياج النظام والـ VMs.

**صيانة عقدة لتحديث الـ Firmware:**

```powershell
Suspend-ClusterNode -Cluster 'HCI-CL01' -Name 'HCI02' -Drain -Wait
# ... firmware update and reboot ...
Resume-ClusterNode -Cluster 'HCI-CL01' -Name 'HCI02' -Failback Immediate
Get-StorageJob -CimSession 'HCI-CL01' | Select-Object Name, JobState, PercentComplete
Get-VirtualDisk -CimSession 'HCI-CL01' | Select-Object FriendlyName, OperationalStatus, HealthStatus
```

مخرجات تمثيلية أثناء الإصلاح:

```text
Name   JobState PercentComplete
----   -------- ---------------
Repair Running               63

FriendlyName OperationalStatus HealthStatus
------------ ----------------- ------------
VMs01        Degraded          Warning
```

لا تنتقل إلى `HCI03` حتى تختفي مهمة الإصلاح ويعود `HealthStatus` إلى Healthy.

ملاحظة على الشاهد السحابي: المعامل `-AccessKey` يستقبل نصاً، فقرأناه من المستخدم كسلسلة آمنة ثم حولناه في الذاكرة فقط بدلاً من كتابته في الـ Script؛ والمسار البديل الأسهل هو إعداد الشاهد من **Failover Cluster Manager > Configure Cluster Quorum Settings** أو من WAC.

#### الأخطاء الشائعة

- **استخدام Windows Server Standard**؛ S2D يتطلب Datacenter.
- **أقراص خلف وحدة RAID بلا نمط تمرير**، أو أقراص SAN، أو SAS enclosure مشترك.
- **عدم تماثل الأقراص بين العقد**، أو نسيان الذاكرة الإضافية 4 GB لكل TB من الـ Cache.
- **Cluster عقدتين بلا شاهد**، فقد يفقد النصاب عند تعطل عقدة.
- **إيقاف عقدة ثانية قبل اكتمال مهام الإصلاح** بعد صيانة الأولى.
- **تخصيص كل سعة المجمع للوحدات** دون احتياطي، فلا يستطيع S2D الإصلاح في المكان.
- **إهمال إعداد RDMA** (وDCB/PFC مع RoCE) فيتراجع الأداء إلى TCP العادي.

#### استكشاف الأعطال

1. **فشل `Enable-ClusterStorageSpacesDirect`:** أعد `Test-Cluster` بفئة Storage Spaces Direct؛ الأسباب المعتادة أقراص عليها أقسام قديمة، أو نوع ناقل غير مدعوم، أو أقراص غير متماثلة.
2. **وحدة Degraded:** `Get-HealthFault` يحدد القرص أو العقدة، و`Get-StorageJob` يظهر الإصلاح الجاري.
3. **وحدة Detached أو CSV في Redirected access:** غالباً فقدت عدة عقد في الوقت نفسه أو شبكة التخزين؛ أعد العقد وتحقق من الشبكة قبل أي إجراء.
4. **أداء ضعيف:** تحقق أن RDMA يعمل فعلاً (`Get-SmbClientNetworkInterface` و`Get-NetAdapterRdma`)، وراجع تاريخ الأداء في WAC.
5. **تشخيص شامل:** `Get-StorageSubSystem Cluster* | Debug-StorageSubSystem` وتقرير `Get-ClusterLog`.

#### نقاط مهمة للامتحان

- S2D: من 2 إلى 16 Server بأقراص محلية، Datacenter، وFailover Cluster، ووحدات CSV عادة بـ ReFS.
- لا RAID ولا SAN ولا MPIO؛ أقراص متماثلة؛ أسرع الأقراص تصبح Cache (32 GB على الأقل).
- ذاكرة إضافية 4 GB لكل TB من سعة الـ Cache.
- عقدتان: انعكاس ثنائي أو مرونة متداخلة مع شاهد؛ ثلاث: انعكاس ثلاثي؛ أربع فأكثر: يضاف التكافؤ والتكافؤ المسرع بالانعكاس.
- الصيانة: `Suspend-ClusterNode -Drain`، ثم `Resume-ClusterNode`، ثم انتظار `Get-StorageJob`.
- `Test-Cluster` و`Enable-ClusterStorageSpacesDirect` و`New-Volume` هي أوامر النشر الأساسية.

#### أسئلة مراجعة

1. فرع يريد Cluster S2D من عقدتين يتحمل تعطل عقدة وقرص في الوقت نفسه. ما خيار المرونة، وما الشرط الإضافي؟
   <details><summary>الإجابة</summary>المرونة المتداخلة (Nested resiliency) على عقدتين، مع شاهد للـ Cluster (سحابي أو مشاركة ملفات) للحفاظ على النصاب.</details>
2. كل عقدة فيها 4 TB من أقراص الـ Cache. كم ذاكرة RAM إضافية يحتاج S2D لكل عقدة؟
   <details><summary>الإجابة</summary>16 GB تقريباً، لأن المتطلب 4 GB لكل TB من سعة أقراص الـ Cache، فوق احتياج النظام والأحمال.</details>
3. بعد صيانة العقدة الأولى أعدتها للعمل وأردت فوراً صيانة الثانية. ما الذي يجب التحقق منه أولاً ولماذا؟
   <details><summary>الإجابة</summary>اكتمال مهام الإصلاح (`Get-StorageJob`) وعودة الوحدات إلى Healthy، لأن البيانات التي كُتبت أثناء غياب الأولى لم تُنسخ إليها بعد، وإيقاف عقدة أخرى قد يفقد آخر نسخة سليمة.</details>
4. خوادمك متصلة بوحدة SAN عبر Fibre Channel. هل يمكن استخدام أقراص SAN في S2D؟
   <details><summary>الإجابة</summary>لا. S2D يتطلب أقراصاً محلية متصلة بـ Server واحد فقط؛ تخزين SAN يُستخدم مع الـ Cluster بطريقة تقليدية لا مع S2D.</details>
5. Cluster من أربع عقد بأربعة أقراص 8 TB لكل عقدة، مع احتياطي قرص لكل عقدة وانعكاس ثلاثي. ما السعة الصافية القصوى التقريبية؟
   <details><summary>الإجابة</summary>32 TB: الخام 128 TB، ناقص 32 TB احتياطي = 96 TB، مقسومة على 3 نسخ.</details>

#### اللابات وبنك الأسئلة

- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/az-802/5.3.c.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).
- أقرب Lab: [Lab 04-05-02: أجهزة Hyper-V عالية الإتاحة على CSV مع Storage QoS](../../../windows-server/04-infrastructure-services/05-failover-clustering/labs/win-lab-04-05-02-cluster-hyperv-csv/README.md) — المستوى المتوسط، لأساسيات الـ Cluster وCSV.
- [وحدة 04-05: Failover Clustering](../../../windows-server/04-infrastructure-services/05-failover-clustering/README.md)، والأقسام [5.3.b](#topic-5.3.b) و[5.3.f](#topic-5.3.f) و[3.1.i](03-virtual-machines.md#topic-3.1.i).
- Labs إضافية لهذا الموضوع: [WIN 04-05-04](../../../windows-server/04-infrastructure-services/05-failover-clustering/labs/win-lab-04-05-04-s2d-smb-direct-and-storage-qos/README.md) (أساسي)، [WIN 04-05-06](../../../windows-server/04-infrastructure-services/05-failover-clustering/labs/win-lab-04-05-06-s2d-and-replica-operations/README.md) (متوسط)، [WIN 04-05-07](../../../windows-server/04-infrastructure-services/05-failover-clustering/labs/win-lab-04-05-07-hci-storage-fault-hunt/README.md) (متقدم).

<a id="topic-5.3.d"></a>
### 5.3.d — إعداد Storage Replica وإدارتها (Configure and manage Storage Replica)

#### الشرح

يقع هذا الموضوع تحت الهدف 5.3 «إعداد تخزين Windows Server». **Storage Replica (SR)** ينسخ **وحدات كاملة على مستوى الـ Blocks (Block-level)** من Server أو Cluster إلى آخر، للتعافي من الكوارث أو لـ Clusters ممتدة بين موقعين. لأنه يعمل تحت نظام الملفات، فهو لا يهتم بنوع البيانات: ملفات، أو VMs، أو قواعد بيانات؛ كل Block يُكتب على المصدر يُنسخ.

**الفرق عن DFS-R:** DFS-R ينسخ **ملفات** بعد إغلاقها، ووجهته قابلة للكتابة، وتأخيره قد يصل ساعات. SR ينسخ **كتلاً** باستمرار، ووجهته **غير متاحة للاستخدام** أثناء النسخ (الوحدة مُنزلة Dismounted)، ويمكن أن يكون تأخيره صفراً في الوضع المتزامن.

**الوضعان:**

- **متزامن (Synchronous):** الكتابة تُسجل في سجل المصدر **وسجل الوجهة** قبل أن يُبلغ التطبيق بنجاحها، فلا تُفقد أي بيانات عند الفشل (RPO = 0)، لكن كل كتابة تنتظر رحلة الشبكة ذهاباً وإياباً. التوصية: متوسط زمن ذهاب وإياب **5 مللي ثانية أو أقل** وعرض نطاق يكفي حمل الكتابة، أي مواقع قريبة.
- **غير متزامن (Asynchronous):** يُبلغ التطبيق بعد الكتابة في سجل المصدر، والنسخ يتبع بأسرع ما يمكن؛ يصلح للمسافات البعيدة، مع احتمال فقد آخر الكتابات. لا توصية زمنية له.

الافتراضي متزامن، ويُغير بـ `-ReplicationMode Asynchronous`.

**الطوبولوجيات:**

| الـ Topology | الوصف |
|---|---|
| Server-to-server | Server مستقل في كل طرف، والتجاوز يدوي |
| Cluster-to-cluster | Cluster منفصل في كل موقع، والتجاوز يدوي أو منسق |
| Stretch cluster | Cluster واحد عقده في موقعين، وكل موقع بتخزين غير متماثل؛ التجاوز تلقائي |
| Server-to-self | بين وحدتين على الـ Server نفسه |

**المكونات:** **مجموعة النسخ (Replication group)** على كل طرف تضم وحدة بيانات أو أكثر **ووحدة سجل (Log volume)**، و**الشراكة (Partnership)** تربط مجموعة المصدر بمجموعة الوجهة. وSR يعتمد على السجل في كل أداء الكتابة، لذلك:

- وحدة السجل يجب أن تكون **أسرع من وحدة البيانات** (SSD أو NVMe)، ولا يُشغل عليها أي حمل آخر.
- حجم السجل الافتراضي **8 GB**، ويُعدل بـ `-LogSizeInBytes` حسب توصية `Test-SRTopology`.
- وحدات البيانات على الطرفين **بالحجم نفسه تماماً**، ووحدات السجل بالحجم نفسه، والأقراص بنمط **GPT** لا MBR.
- لا تُنسخ وحدة النظام ولا وحدة فيها ملف ترحيل الصفحات أو ملفات التفريغ.

**المتطلبات الأخرى:** ميزة **Storage Replica** على كل Server، والانضمام إلى Domain في AD DS، و**Windows Server Datacenter**، أو **Standard** بقيود: منذ Windows Server 2019 تنسخ Standard **وحدة واحدة فقط بحجم حتى 2 TB**. والشبكة: SMB على **TCP 445** (و**5445** لـ SMB Direct مع iWARP)، وWS-Man على **5985** للإدارة، وICMP مطلوب لـ `Test-SRTopology` فقط. ويدعم SR تقييد الشبكة (`Set-SRNetworkConstraint`) لحصر النسخ في Interfaces محددة، وتضيف الإصدارات الحديثة خيار ضغط البيانات المنقولة، وتوفره يختلف حسب الإصدار والطبعة.

**دورة الحياة:**

1. `Test-SRTopology` لفترة تمثل الحمل الحقيقي، ينتج تقرير HTML بالتوصيات (حجم السجل، والقدرة على المتزامن).
2. `New-SRPartnership` لإنشاء المجموعتين والشراكة، فيبدأ **النسخ الأولي (Initial block copy)**. ويمكن **البذر المسبق (Seeding)** إذا كانت الوجهة تحتوي نسخة قريبة من البيانات لتقليل النقل.
3. المراقبة بـ `Get-SRGroup` و`(Get-SRGroup).Replicas` وعدادات الأداء وسجل الأحداث **Microsoft-Windows-StorageReplica/Admin**.
4. **التجاوز (Failover):** عند الكارثة يُعكس الاتجاه بـ `Set-SRPartnership` فتصبح الوجهة مصدراً وتُنزل الوحدة للاستخدام.
5. **اختبار التجاوز** دون قطع النسخ: منذ Windows Server 2019 يمكن ربط Snapshot قابلة للكتابة من الوجهة مؤقتاً (`Mount-SRDestination`) ثم إزالتها.

```mermaid
sequenceDiagram
    participant App as "تطبيق على SR-SRV01"
    participant L1 as "سجل المصدر G:"
    participant L2 as "سجل الوجهة G: على SR-SRV02"
    participant D2 as "بيانات الوجهة F: (غير متاحة)"
    App->>L1: كتابة
    L1->>L2: نسخ عبر SMB 3 (445)
    L2-->>L1: تأكيد
    L1-->>App: نجاح الكتابة (متزامن: بعد تأكيد الوجهة)
    L2->>D2: تفريغ إلى وحدة البيانات لاحقاً
```

#### مثال عملي

موقعان متقاربان بزمن ذهاب وإياب 2 مللي ثانية. الـ Servers هما `SR-SRV01` و`SR-SRV02` (Windows Server 2025 Datacenter)، وعلى كل منهما `F:` للبيانات (2 TB) و`G:` للسجل (SSD بسعة 64 GB).

```powershell
Invoke-Command -ComputerName SR-SRV01, SR-SRV02 -ScriptBlock {
    Install-WindowsFeature Storage-Replica, FS-FileServer -IncludeManagementTools -Restart }

New-Item -Path C:\Temp -ItemType Directory -Force | Out-Null
Test-SRTopology -SourceComputerName SR-SRV01 -SourceVolumeName F: -SourceLogVolumeName G: `
    -DestinationComputerName SR-SRV02 -DestinationVolumeName F: -DestinationLogVolumeName G: `
    -DurationInMinutes 30 -ResultPath C:\Temp

New-SRPartnership -SourceComputerName SR-SRV01 -SourceRGName RG01 -SourceVolumeName F: -SourceLogVolumeName G: `
    -DestinationComputerName SR-SRV02 -DestinationRGName RG02 -DestinationVolumeName F: -DestinationLogVolumeName G: `
    -LogSizeInBytes 32GB -ReplicationMode Synchronous

(Get-SRGroup -ComputerName SR-SRV02 -Name RG02).Replicas |
    Select-Object DataVolume, ReplicationMode, ReplicationStatus, NumOfBytesRemaining
```

مخرجات تمثيلية أثناء النسخ الأولي ثم بعده:

```text
DataVolume ReplicationMode ReplicationStatus NumOfBytesRemaining
---------- --------------- ----------------- -------------------
F:\        Synchronous     InitialBlockCopy        30851203072

DataVolume ReplicationMode ReplicationStatus NumOfBytesRemaining
---------- --------------- ----------------- -------------------
F:\        Synchronous     ContinuouslyReplicating            0
```

**التجاوز المخطط إلى الموقع الثاني** (مثلاً قبل صيانة الموقع الأول):

```powershell
Set-SRPartnership -NewSourceComputerName SR-SRV02 -SourceRGName RG02 `
    -DestinationComputerName SR-SRV01 -DestinationRGName RG01
```

بعده تصبح `F:` على `SR-SRV02` متاحة، و`F:` على `SR-SRV01` غير متاحة وتستقبل النسخ. ولو كان أحدهما Windows Server Standard، فهذا التصميم مقبول ما دامت وحدة واحدة فقط بحجم لا يتجاوز 2 TB.

#### الأخطاء الشائعة

- **أقراص MBR** أو وحدات بيانات بأحجام غير متطابقة، فيرفض SR إنشاء الشراكة.
- **وضع السجل على قرص أبطأ من البيانات** أو مشاركته مع أحمال أخرى، فتتباطأ كل كتابات التطبيق.
- **الوضع المتزامن عبر Link بعيد** بزمن مرتفع، فيصبح التطبيق بطيئاً جداً.
- **محاولة فتح وحدة الوجهة لقراءة البيانات** أثناء النسخ؛ هي غير متاحة بالتصميم (استخدم اختبار التجاوز).
- **نسخ أكثر من وحدة على Standard** أو وحدة أكبر من 2 TB.
- **حجب الـ Ports 445 و5985** بين الموقعين، أو حجب ICMP ثم الاستغراب من فشل `Test-SRTopology`.
- **الاعتقاد أن SR بديل عن الـ Backup**؛ الحذف والتلف يُنسخان فوراً.

#### استكشاف الأعطال

1. **فشل `New-SRPartnership`:** أعد `Test-SRTopology` واقرأ تقريره؛ الأسباب المعتادة: نمط القسم، أو اختلاف الأحجام، أو الـ Firewall، أو الميزة غير مثبتة على أحد الطرفين.
2. **النسخ عالق في InitialBlockCopy طويلاً:** راقب `NumOfBytesRemaining` والـ Bandwidth؛ ففكر في البذر المسبق أو تقييد الشبكة إلى Interface أسرع.
3. **تباطؤ التطبيقات بعد تفعيل SR:** قِس زمن الكتابة في السجل وزمن الشبكة؛ قد يلزم سجل أسرع أو التحول إلى غير المتزامن.
4. **أحداث الخطأ:** سجل **Applications and Services Logs > Microsoft > Windows > StorageReplica > Admin** على الطرفين.
5. **الوجهة تبدو فارغة بعد تجاوز طارئ:** تأكد أن التجاوز تم بـ `Set-SRPartnership` (أو بإزالة الشراكة في الكارثة الكاملة) وأن الوحدة أُنزلت فعلاً.

#### نقاط مهمة للامتحان

- SR ينسخ الـ Blocks على مستوى الوحدة، متزامناً (RPO صفر، زمن 5 ms أو أقل) أو غير متزامن.
- الوجهة غير متاحة أثناء النسخ؛ `Set-SRPartnership` يعكس الاتجاه، و`Mount-SRDestination` لاختبار التجاوز.
- المتطلبات: GPT، وحدات بيانات متطابقة الحجم، وحدات سجل سريعة، سجل افتراضي 8 GB.
- Standard (2019+): وحدة واحدة حتى 2 TB؛ Datacenter بلا هذا القيد.
- الـ Ports: 445 (و5445 لـ iWARP) و5985، وICMP لـ `Test-SRTopology`.
- الطوبولوجيات: Server-to-server، وCluster-to-cluster، وStretch cluster، وServer-to-self.

#### أسئلة مراجعة

1. موقعان بينهما 40 مللي ثانية ذهاباً وإياباً، والمطلوب حماية وحدة 1 TB. أي وضع نسخ تختار؟
   <details><summary>الإجابة</summary>غير متزامن، لأن الوضع المتزامن يوصى به لزمن 5 مللي ثانية أو أقل، و40 مللي ثانية ستبطئ كل كتابة للتطبيق بشكل كبير.</details>
2. هل يمكن استخدام Windows Server 2025 Standard لنسخ وحدتين بحجم 1 TB لكل منهما؟
   <details><summary>الإجابة</summary>لا، فقيود Standard هي وحدة واحدة فقط حتى 2 TB. يلزم Datacenter، أو دمج البيانات في وحدة واحدة لا تتجاوز 2 TB.</details>
3. فريق التدقيق يريد التحقق من صلاحية البيانات في الموقع الثاني دون إيقاف النسخ. ما الطريقة؟
   <details><summary>الإجابة</summary>اختبار التجاوز بربط Snapshot قابلة للكتابة من وحدة الوجهة مؤقتاً (`Mount-SRDestination`) ثم إزالتها، وهذا متاح منذ Windows Server 2019.</details>
4. بعد تفعيل SR المتزامن أصبحت كتابة قاعدة البيانات أبطأ بكثير، والشبكة سريعة. أين تبحث أولاً؟
   <details><summary>الإجابة</summary>في وحدة السجل: يجب أن تكون أسرع من وحدة البيانات (SSD) ومخصصة لـ SR، لأن كل الكتابات تمر عبرها أولاً.</details>
5. ما الأمر الذي يقيس قدرة البيئة ويوصي بحجم السجل قبل إنشاء الشراكة؟
   <details><summary>الإجابة</summary>`Test-SRTopology`، الذي يُشغل لفترة تمثل الحمل وينتج تقريراً بالتوصيات.</details>

#### اللابات وبنك الأسئلة

- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/az-802/5.3.d.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).
- أقرب وحدة: [وحدة 04-05: Failover Clustering](../../../windows-server/04-infrastructure-services/05-failover-clustering/README.md) للـ Clusters الممتدة، و[وحدة 05-05: الـ Backup والتعافي من الكوارث](../../../windows-server/05-security-and-troubleshooting/05-backup-and-disaster-recovery/README.md).
- الأقسام المرتبطة: [5.2.c](#topic-5.2.c) للمقارنة مع DFS-R، و[3.1.n](03-virtual-machines.md#topic-3.1.n) عن Hyper-V Replica.
- Labs إضافية لهذا الموضوع: [WIN 04-05-05](../../../windows-server/04-infrastructure-services/05-failover-clustering/labs/win-lab-04-05-05-storage-replica-server-to-server/README.md) (أساسي)، [WIN 04-05-06](../../../windows-server/04-infrastructure-services/05-failover-clustering/labs/win-lab-04-05-06-s2d-and-replica-operations/README.md) (متوسط)، [WIN 04-05-07](../../../windows-server/04-infrastructure-services/05-failover-clustering/labs/win-lab-04-05-07-hci-storage-fault-hunt/README.md) (متقدم).

<a id="topic-5.3.e"></a>
### 5.3.e — إعداد إزالة تكرار البيانات (Configure Data Deduplication)

#### الشرح

يقع هذا الموضوع تحت الهدف 5.3 «إعداد تخزين Windows Server». في أي File Server توجد آلاف النسخ من الأجزاء نفسها: عروض تقديمية بإصدارات متعددة، وصور ISO متشابهة، وأقراص افتراضية لأجهزة VDI تحمل نظام التشغيل نفسه. **إزالة تكرار البيانات (Data Deduplication)** تجد هذه الأجزاء المكررة وتحفظها مرة واحدة، فتوفر مساحة كبيرة دون أن يلاحظ المستخدم أي تغيير.

**كيف تعمل؟** إزالة التكرار في Windows **لاحقة للكتابة (Post-processing)**: الملفات تُكتب على القرص بشكل عادي، ثم تمر عليها لاحقاً **مهمة التحسين (Optimization job)** التي:

1. تقسم الملف إلى **أجزاء متغيرة الحجم (Chunks)** بين 32 و128 KB تقريباً.
2. تحسب بصمة لكل جزء، وتحفظ الأجزاء الجديدة فقط في **مخزن الأجزاء (Chunk store)** داخل مجلد `System Volume Information`، مع ضغطها.
3. تستبدل الملف الأصلي **بنقطة إعادة توجيه (Reparse point)** تشير إلى أجزائه في المخزن.

عند فتح الملف يعيد مرشح نظام الملفات تجميعه من الأجزاء بشكل شفاف. والكتابة الجديدة على ملف محسّن تُكتب بشكل عادي ثم يُعاد تحسينها لاحقاً. ولهذا لا تؤثر إزالة التكرار على أداء الكتابة لحظياً.

**المهام الأربع:**

| المهمة | العمل |
|---|---|
| التحسين (Optimization) | تقسيم الملفات وإزالة التكرار وضغطها |
| جمع المهملات (Garbage Collection) | استعادة مساحة الأجزاء التي لم يعد أي ملف يشير إليها (بعد حذف الملفات) |
| الفحص (Scrubbing) | التحقق من سلامة المخزن وإصلاح التلف من نسخ إضافية تحتفظ بها للأجزاء الأكثر استخداماً (Hotspots) |
| إلغاء التحسين (Unoptimization) | إعادة الملفات إلى شكلها الكامل، عند تعطيل الميزة على الوحدة |

وتعمل المهام بجدول افتراضي، ويمكن تشغيلها يدوياً بـ `Start-DedupJob`.

**أنواع الاستخدام (Usage types):** عند تفعيل الميزة على وحدة تختار نوعاً يضبط الإعدادات تلقائياً:

| النوع | الحمل | خصائص |
|---|---|---|
| Default | File Server عام: مشاركات الفرق ومجلدات المستخدمين وبرامج التطوير | لا يحسّن الملفات الحديثة جداً (حد أدنى لعمر الملف)، ويعمل في الخلفية |
| HyperV | **VDI** (أقراص الـ VMs لأسطح المكتب) | يحسّن الملفات المفتوحة، ومخصص لهذا الحمل تحديداً |
| Backup | تطبيقات الـ Backup الافتراضية مثل DPM | إعدادات أكثر عدوانية لبيانات الـ Backup |

**الأحمال المناسبة وغير المناسبة:** موصى بها دائماً: الـ File Servers العامة، وVDI، ومستودعات الـ Backup الافتراضية. تُقيَّم حسب المحتوى: Servers لتطبيقات الأعمال، وWeb Servers، وServers للمحتوى الثابت. وغير مناسبة عادة: Hyper-V Hosts العامة (غير VDI)، ووحدات قواعد بيانات SQL Server وExchange العاملة، والملفات التي تتغير باستمرار وتبقى مفتوحة.

**القيود المهمة:**

- لا تعمل على **وحدة النظام أو الإقلاع**، ولا على الأقراص القابلة للإزالة.
- تعمل على **NTFS**، وعلى **ReFS** منذ Windows Server 2019.
- الملفات الصغيرة جداً (أقل من 32 KB) لا تُحسّن، وكذلك الملفات ذات السمات الممتدة وبعض الملفات المشفرة.
- الـ Backup يجب أن يكون **واعياً بإزالة التكرار** لنسخ المخزن بكفاءة، وإلا قرأ الملفات كاملة.
- نسخ ملف محسّن إلى وحدة أخرى ينقله **كاملاً** بعد إعادة تجميعه.
- إلغاء التحسين يحتاج مساحة حرة تكفي الملفات بحجمها الكامل.
- في الـ Failover Cluster يجب تثبيت الميزة على **كل العقد**.

**التقييم قبل التفعيل:** الأداة **DDPEval.exe** (في `C:\Windows\System32` بعد تثبيت الميزة) تقدر التوفير المتوقع على مجلد أو مشاركة قبل تفعيل أي شيء.

```mermaid
flowchart LR
    W["كتابة عادية للملفات"] --> OPT["مهمة التحسين<br/>حسب العمر والجدول"]
    OPT --> CH["تقسيم إلى أجزاء 32-128 KB<br/>بصمة + ضغط"]
    CH --> CS["مخزن الأجزاء<br/>System Volume Information"]
    OPT --> RP["الملف يصبح Reparse point"]
    DEL["حذف ملفات"] --> GC["جمع المهملات يستعيد المساحة"]
    CS --> SC["الفحص يتحقق من السلامة"]
```

#### مثال عملي

وحدة `E:` على `FS01` حجمها 4 TB، فيها 3.2 TB من مشاركات الأقسام.

```powershell
Install-WindowsFeature FS-Data-Deduplication
DDPEval.exe E:\Shares
```

مقتطف تمثيلي من التقييم:

```text
Evaluated folder: E:\Shares
Processed files size: 3.20TB
Optimized files size: 1.34TB
Space savings percent: 58
```

التقدير 58% يعني أن 3.2 TB ستصبح نحو 1.34 TB (3.2 × 0.42). نفعّل الميزة:

```powershell
Enable-DedupVolume -Volume 'E:' -UsageType Default
Set-DedupVolume -Volume 'E:' -MinimumFileAgeDays 3 -ExcludeFolder 'E:\Shares\Scratch'
Start-DedupJob -Volume 'E:' -Type Optimization -Memory 50
Get-DedupJob
# after the job finishes
Get-DedupStatus -Volume 'E:' | Select-Object Volume, FreeSpace, SavedSpace, OptimizedFilesCount, InPolicyFilesCount
```

مخرجات تمثيلية:

```text
Volume FreeSpace SavedSpace OptimizedFilesCount InPolicyFilesCount
------ --------- ---------- ------------------- ------------------
E:     2.61 TB   1.83 TB                 912337             915004
```

`InPolicyFilesCount` أكبر قليلاً من `OptimizedFilesCount` لأن بعض الملفات ما زالت أحدث من حد العمر أو مفتوحة. وبعد حذف أرشيف كبير نشغل `Start-DedupJob -Volume E: -Type GarbageCollection` لاستعادة المساحة فوراً بدلاً من انتظار الجدول الأسبوعي.

ولـ VDI Host نفعّل على وحدة أقراص أسطح المكتب: `Enable-DedupVolume -Volume 'V:' -UsageType HyperV`.

#### الأخطاء الشائعة

- **تفعيلها على وحدة النظام C:**؛ غير مدعوم.
- **اختيار HyperV لـ Hyper-V Host يشغل VMs عامة** (Servers وقواعد بيانات)؛ هذا النوع مخصص لـ VDI.
- **حذف بيانات كثيرة وانتظار تحرر المساحة فوراً**؛ المساحة تعود بعد جمع المهملات.
- **تعطيل الميزة دون مساحة كافية** لإلغاء التحسين، فتمتلئ الوحدة.
- **برنامج Backup غير واعٍ بها** يقرأ كل الملفات مجمعة، فتطول النسخ وتزيد.
- **تثبيتها على عقدة واحدة من Cluster** فتظهر الملفات تالفة عند انتقال الوحدة إلى عقدة أخرى بلا الميزة.

#### استكشاف الأعطال

1. **لا توفير بعد التفعيل:** الملفات أحدث من `MinimumFileAgeDays` أو المهمة لم تعمل؛ راجع `Get-DedupJob` و`Get-DedupSchedule`.
2. **أخطاء في قراءة ملفات محسنة:** شغّل `Start-DedupJob -Type Scrubbing -Full` وراجع سجل **Microsoft > Windows > Deduplication > Scrubbing**.
3. **المساحة لا تعود بعد الحذف:** شغّل GarbageCollection يدوياً (و`-Full` لاستعادة أعمق).
4. **أداء قراءة أبطأ لملفات معينة:** الملفات كثيرة التجزئة على HDD؛ استثنِ المجلدات النشطة جداً بـ `-ExcludeFolder`.
5. **الحالة العامة:** `Get-DedupVolume` و`Get-DedupStatus` و`Get-DedupMetadata` للمخزن.

#### نقاط مهمة للامتحان

- الميزة `FS-Data-Deduplication`، والتفعيل بـ `Enable-DedupVolume -UsageType Default|HyperV|Backup`.
- لاحقة للكتابة: أجزاء متغيرة الحجم في مخزن الأجزاء، والملف يصبح Reparse point.
- المهام: Optimization وGarbageCollection وScrubbing وUnoptimization.
- لا تعمل على وحدة النظام أو الإقلاع؛ تعمل على NTFS، وعلى ReFS منذ 2019.
- HyperV لـ VDI فقط، وBackup لتطبيقات الـ Backup الافتراضية، وDDPEval لتقدير التوفير.

#### أسئلة مراجعة

1. تريد تقدير التوفير على مشاركة قبل تفعيل أي ميزة. أي أداة تستخدم؟
   <details><summary>الإجابة</summary>DDPEval.exe، التي تقدر التوفير المتوقع على مجلد محلي أو مشاركة شبكية دون تغيير البيانات.</details>
2. حذفت 500 GB من وحدة مفعّل عليها إزالة التكرار، لكن المساحة الحرة لم تزد. لماذا؟
   <details><summary>الإجابة</summary>الأجزاء ما زالت في مخزن الأجزاء حتى تعمل مهمة جمع المهملات وتزيل الأجزاء التي لم يعد يشير إليها أي ملف. شغّلها يدوياً بـ `Start-DedupJob -Type GarbageCollection`.</details>
3. أي نوع استخدام تختار لوحدة تحمل أقراص أسطح مكتب افتراضية VDI؟
   <details><summary>الإجابة</summary>HyperV، لأنه مصمم لأحمال VDI ويحسّن الملفات المفتوحة.</details>
4. هل يمكن تفعيل إزالة التكرار على وحدة ReFS في Windows Server 2025؟
   <details><summary>الإجابة</summary>نعم، فدعم ReFS متاح منذ Windows Server 2019.</details>
5. Failover Cluster بعقدتين فيه وحدة مزالة التكرار، وبعد انتقالها إلى العقدة الثانية لم تُفتح الملفات. ما السبب المرجح؟
   <details><summary>الإجابة</summary>الميزة غير مثبتة على العقدة الثانية؛ يجب تثبيت Data Deduplication على كل عقد الـ Cluster لأن المرشح مطلوب لقراءة الملفات المحسنة.</details>

#### اللابات وبنك الأسئلة

- [Lab 04-01: صلاحيات NTFS والمشاركة وABE وFSRM والتخزين المرن (يشمل Data Deduplication)](../../../windows-server/04-infrastructure-services/01-file-storage-and-permissions/labs/win-lab-04-01-ntfs-fsrm-abe/README.md) — المستوى الأساسي.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/az-802/5.3.e.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html). الشرح بالإنجليزية في [وحدة 04-01](../../../windows-server/04-infrastructure-services/01-file-storage-and-permissions/README.md)، وانظر [5.1.c](#topic-5.1.c) لتعامل Azure File Sync مع إزالة التكرار.
- Labs إضافية لهذا الموضوع: [WIN 04-01-04](../../../windows-server/04-infrastructure-services/01-file-storage-and-permissions/labs/win-lab-04-01-04-storage-spaces-dedup-and-share-access/README.md) (متوسط)، [WIN 04-01-05](../../../windows-server/04-infrastructure-services/01-file-storage-and-permissions/labs/win-lab-04-01-05-file-server-capacity-incident/README.md) (متقدم).

<a id="topic-5.3.f"></a>
### 5.3.f — إعداد SMB Direct (SMB عبر RDMA) (Configure SMB direct (SMB over Remote Direct Memory Access [RDMA]))

#### الشرح

يقع هذا الموضوع تحت الهدف 5.3 «إعداد تخزين Windows Server». في الاتصال العادي تمر كل Packet عبر مكدس TCP/IP في نظام التشغيل، فيستهلك المعالج وقتاً في النسخ بين الذاكرة والبطاقة. مع سرعات 25 و100 Gbps يصبح المعالج نفسه عنق الزجاجة. **الوصول المباشر عن بعد إلى الذاكرة (Remote Direct Memory Access - RDMA)** يسمح لبطاقة الشبكة بنقل البيانات **مباشرة بين ذاكرة الجهازين** دون إشراك المعالج تقريباً، فيحقق إنتاجية عالية جداً وزمن استجابة منخفضاً واستهلاكاً قليلاً للمعالج. و**SMB Direct** هو استخدام SMB 3 لهذه البطاقات.

**أين يُستخدم؟** حركة التخزين بين العقد في **Storage Spaces Direct**، والوصول من Hyper-V Hosts إلى **Scale-Out File Server**، و**الترحيل الحي (Live Migration) عبر SMB**، و**Storage Replica**. باختصار: حيثما تكون حركة SMB كثيفة بين الـ Servers في مركز البيانات، لا بين المستخدمين والـ Server.

**أنواع RDMA:**

| النوع | الأساس | متطلبات الشبكة |
|---|---|---|
| iWARP | يعمل فوق TCP | لا يحتاج إعداداً خاصاً للـ Switches؛ Port SMB Direct هو 5445 |
| RoCE (الإصدار 2 هو الشائع) | يعمل فوق UDP/IP | يحتاج شبكة **دون فقد (Lossless)**: إعداد **DCB** مع **PFC** وETS على الـ Hosts **والـ Switches** |
| InfiniBand | شبكة خاصة | بطاقات وSwitches InfiniBand |

لذلك فإن iWARP أبسط تشغيلياً، وRoCE شائع لكنه حساس جداً لإعداد الـ Switches: خطأ في PFC يعني فقد Packets وأداء أسوأ من TCP.

**كيف يُفعّل؟** لا يوجد «زر» خاص لتشغيل SMB Direct: إذا كانت البطاقات تدعم RDMA وكان RDMA مفعلاً عليها في **الطرفين**، فإن SMB 3 يكتشف ذلك عبر **SMB Multichannel** ويستخدم RDMA تلقائياً. لذلك فالشروط:

1. بطاقات تدعم RDMA ومشغلات معتمدة، وRDMA مفعل (`Enable-NetAdapterRdma`).
2. **SMB Multichannel مفعل** (الافتراضي) على الـ Client والـ Server.
3. لـ RoCE: ميزة **Data Center Bridging** وإعداد Policies QoS: تعليم حركة SMB Direct بأولوية (عادة 3)، وتفعيل التحكم بالتدفق لهذه الأولوية فقط، وحجز نسبة من الـ Bandwidth، وتعطيل قبول إعدادات DCBX من الـ Switch إذا كان التصميم يقتضي ذلك.
4. **التجميع (Teaming):** تجميع LBFO التقليدي **لا يدعم RDMA**؛ أما **Switch Embedded Teaming (SET)** في الـ Virtual Switch لـ Hyper-V فيدعمه عبر بطاقات افتراضية للـ Host مفعل عليها RDMA.

وفي Windows Server 2025 تتوفر **Network ATC** التي تطبق إعدادات الشبكة المقصودة (إدارة، وحوسبة، وتخزين) بما فيها RDMA وDCB بشكل متسق على كل العقد، فتقلل أخطاء الإعداد اليدوي.

**التحقق:** `Get-NetAdapterRdma` يظهر البطاقات وحالة RDMA. `Get-SmbClientNetworkInterface` و`Get-SmbServerNetworkInterface` يظهران «RDMA Capable». و`Get-SmbMultichannelConnection` يظهر هل الاتصال الحالي يستخدم RDMA. وفي Performance Monitor عدادات **SMB Direct Connection** و**RDMA Activity**؛ إذا كانت صفراً أثناء نسخ كبير فالحركة تمر عبر TCP.

**التعطيل للاختبار:** `Disable-NetAdapterRdma <name>` لبطاقة، أو `Set-NetOffloadGlobalSetting -NetworkDirect Disabled` لكل البطاقات؛ ومقارنة الأداء قبل وبعد طريقة جيدة لإثبات أن RDMA يعمل.

```mermaid
flowchart LR
    subgraph H1["Hyper-V Host1"]
        A1["SMB client"] --> N1["NIC RDMA<br/>RoCE v2 + PFC أولوية 3"]
    end
    subgraph S1["SOFS Node1"]
        N2["NIC RDMA"] --> B1["SMB server"]
    end
    N1 -- "SMB Direct: ذاكرة إلى ذاكرة دون مكدس TCP" --> SW["سويتش: DCB/PFC أولوية 3<br/>(ليس مطلوباً لـ iWARP)"] --> N2
```

#### مثال عملي

Hyper-V Host `HV01` يصل إلى `SOFS01` ببطاقتي 25 Gbps من نوع RoCE v2. نضبط DCB على الـ Host (ويجب ضبط الـ Switches بالأولوية نفسها من فريق الشبكات):

```powershell
Install-WindowsFeature Data-Center-Bridging

New-NetQosPolicy -Name 'SMB' -NetDirectPortMatchCondition 445 -PriorityValue8021Action 3
New-NetQosPolicy -Name 'Cluster' -Cluster -PriorityValue8021Action 7
Enable-NetQosFlowControl -Priority 3
Disable-NetQosFlowControl -Priority 0,1,2,4,5,6,7
New-NetQosTrafficClass -Name 'SMB' -Priority 3 -BandwidthPercentage 50 -Algorithm ETS
Set-NetQosDcbxSetting -Willing $false -Confirm:$false
Enable-NetAdapterQos -Name 'Storage1','Storage2'
Enable-NetAdapterRdma -Name 'Storage1','Storage2'
```

التحقق على الطرفين:

```powershell
Get-NetAdapterRdma | Select-Object Name, Enabled
Get-SmbClientNetworkInterface | Where-Object RdmaCapable | Select-Object FriendlyName, RdmaCapable, Speed
# while copying a large file to \\SOFS01\VMs
Get-SmbMultichannelConnection -ServerName SOFS01 |
    Select-Object ClientInterfaceFriendlyName, ClientRdmaCapable, ServerRdmaCapable
```

مخرجات تمثيلية:

```text
Name     Enabled
----     -------
Storage1    True
Storage2    True

FriendlyName RdmaCapable Speed
------------ ----------- -----
Storage1            True 25 Gbps
Storage2            True 25 Gbps

ClientInterfaceFriendlyName ClientRdmaCapable ServerRdmaCapable
--------------------------- ----------------- -----------------
Storage1                                 True              True
Storage2                                 True              True
```

ثم نستخدم SMB للترحيل الحي ليستفيد من RDMA:

```powershell
Set-VMHost -VirtualMachineMigrationPerformanceOption SMB
```

#### الأخطاء الشائعة

- **ضبط PFC على الـ Hosts دون الـ Switches** (أو بأولوية مختلفة) مع RoCE، فتُفقد الـ Packets ويسوء الأداء.
- **تجميع البطاقات بـ LBFO** ثم توقع RDMA؛ استخدم SET أو بطاقات منفصلة.
- **تعطيل SMB Multichannel**، فلا يكتشف SMB قدرة RDMA.
- **تفعيل RDMA على طرف واحد فقط.**
- **إغلاق الـ Port 5445** في بيئة iWARP.
- **الحكم على عمل RDMA من `Get-NetAdapterRdma` وحده** دون التحقق من عدادات الأداء أثناء نقل فعلي.

#### استكشاف الأعطال

1. **الحركة تمر عبر TCP:** `Get-SmbMultichannelConnection` يظهر `RdmaCapable = False` لأحد الطرفين؛ راجع المشغل والـ Firmware وتفعيل RDMA.
2. **أداء متذبذب مع RoCE:** راجع عدادات PFC على البطاقات والـ Switches، و`Get-NetQosFlowControl` و`Get-NetAdapterQos` للتأكد من تطابق الأولويات.
3. **عدادات RDMA Activity صفر:** تحقق من أن الوجهة تُخاطب عبر عنوان على البطاقة الداعمة لـ RDMA، ومن عدم تقييد Multichannel بـ Interfaces أخرى (`Get-SmbMultichannelConstraint`).
4. **عزل المشكلة:** عطّل RDMA مؤقتاً بـ `Set-NetOffloadGlobalSetting -NetworkDirect Disabled` وقارن، ثم أعد تفعيله.
5. **في S2D:** `Test-Cluster` بفئة Network، وأداة Validate-DCB من Microsoft إن توفرت لبيئتك.

#### نقاط مهمة للامتحان

- SMB Direct = SMB 3 فوق RDMA: إنتاجية عالية، وزمن منخفض، واستهلاك قليل للمعالج.
- أنواع RDMA: iWARP (فوق TCP، دون إعداد خاص للـ Switches، الـ Port 5445)، وRoCE (يحتاج DCB/PFC على الـ Hosts والـ Switches)، وInfiniBand.
- يعمل تلقائياً عبر SMB Multichannel عندما يدعم الطرفان RDMA.
- LBFO لا يدعم RDMA؛ SET يدعمه.
- التحقق: `Get-NetAdapterRdma` و`Get-SmbClientNetworkInterface` و`Get-SmbMultichannelConnection` وعدادات SMB Direct.

#### أسئلة مراجعة

1. فريق الشبكات لا يستطيع ضبط DCB على الـ Switches. أي نوع RDMA يناسب الـ Cluster الجديد؟
   <details><summary>الإجابة</summary>iWARP، لأنه يعمل فوق TCP ولا يحتاج شبكة دون فقد، بينما RoCE يتطلب إعداد PFC على الـ Switches.</details>
2. Hyper-V Host يجمع بطاقتي RDMA بفريق LBFO، والحركة إلى SOFS لا تستخدم RDMA. لماذا؟
   <details><summary>الإجابة</summary>لأن تجميع LBFO لا يدعم RDMA. الحل استخدام Switch Embedded Teaming مع بطاقات افتراضية للـ Host مفعل عليها RDMA، أو استخدام البطاقتين منفصلتين.</details>
3. ما الإعداد الذي يجب أن يبقى مفعلاً لكي يكتشف SMB قدرة RDMA ويستخدمها؟
   <details><summary>الإجابة</summary>SMB Multichannel على الـ Client والـ Server، لأنه الآلية التي تكتشف الـ Interfaces وقدراتها وتختار RDMA.</details>
4. كيف تثبت أن نسخ ملف كبير يستخدم SMB Direct فعلاً؟
   <details><summary>الإجابة</summary>أثناء النسخ: `Get-SmbMultichannelConnection` يظهر RDMA Capable للطرفين، وعدادات Performance Monitor «SMB Direct Connection» و«RDMA Activity» تتحرك. ومقارنة الأداء مع تعطيل RDMA مؤقتاً تؤكد ذلك.</details>
5. في بيئة RoCE v2، ما الأولوية التي يجب تفعيل التحكم بالتدفق (PFC) لها؟
   <details><summary>الإجابة</summary>الأولوية المخصصة لحركة SMB Direct في Policy QoS (عادة 3)، وحدها، مع تعطيل PFC لبقية الأولويات، وبالقيمة نفسها على الـ Switches.</details>

#### اللابات وبنك الأسئلة

- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/az-802/5.3.f.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).
- أقرب Lab لمفاهيم الشبكات في Hyper-V: [Lab 04-04-03: تجميع SET وQoS في Hyper-V](../../../windows-server/04-infrastructure-services/04-hyper-v/labs/win-lab-04-04-03-hyperv-set-teaming-and-qos/README.md) — المستوى المتوسط.
- [وحدة 04-04: Hyper-V](../../../windows-server/04-infrastructure-services/04-hyper-v/README.md)، والأقسام [3.1.l](03-virtual-machines.md#topic-3.1.l) و[5.3.c](#topic-5.3.c) و[5.2.e](#topic-5.2.e).
- Labs إضافية لهذا الموضوع: [WIN 04-05-04](../../../windows-server/04-infrastructure-services/05-failover-clustering/labs/win-lab-04-05-04-s2d-smb-direct-and-storage-qos/README.md) (أساسي)، [WIN 04-05-06](../../../windows-server/04-infrastructure-services/05-failover-clustering/labs/win-lab-04-05-06-s2d-and-replica-operations/README.md) (متوسط)، [WIN 04-05-07](../../../windows-server/04-infrastructure-services/05-failover-clustering/labs/win-lab-04-05-07-hci-storage-fault-hunt/README.md) (متقدم).

<a id="topic-5.3.g"></a>
### 5.3.g — إعداد جودة خدمة التخزين (Configure Storage QoS)

#### الشرح

يقع هذا الموضوع تحت الهدف 5.3 «إعداد تخزين Windows Server». عندما تتشارك عشرات الـ VMs تخزيناً واحداً تظهر مشكلة **الـ Noisy neighbor**: جهاز واحد يشغل نسخاً احتياطياً أو تقريراً ثقيلاً فيستهلك معظم عمليات الإدخال والإخراج، وتتباطأ بقية الأجهزة. **جودة خدمة التخزين (Storage Quality of Service - Storage QoS)** تقيس أداء كل قرص افتراضي مركزياً وتفرض **حدوداً دنيا وقصوى**.

**أين تعمل؟** في سيناريوهين:

1. **Hyper-V مع Scale-Out File Server:** SOFS Cluster يقدم المشاركات، وHyper-V Hosts تستهلكها.
2. **Hyper-V مع Cluster Shared Volumes:** على Hyper-V Cluster نفسه، بما فيه الـ Clusters المتقاربة الفائقة على S2D.

وفي الـ Cluster يوجد مورد **Storage QoS Policy Manager** (يظهر كمورد «Storage Qos Resource» في مجموعة الـ Cluster الأساسية) يجمع القياسات من كل الـ Hosts ويرسل إليها التعديلات، فيعمل الضبط بشكل متواصل. ودعم Hyper-V لـ Storage QoS مفعل افتراضياً.

**المفاهيم:**

- **IOPS المعيارية (Normalized IOPS):** كل عملية حجمها **8 KB أو أقل** تُحسب عملية واحدة، والأكبر تُحسب عدة عمليات؛ فطلب بحجم 256 KB يُحسب 32 عملية معيارية. يمكن تغيير حجم المعيار على مستوى الـ Cluster، والافتراضي 8 KB.
- **التدفق (Flow):** كل مقبض ملف يفتحه Hyper-V لقرص VHD/VHDX، أي عملياً كل قرص افتراضي لكل جهاز.
- **الـ Policy:** تُخزن في قاعدة بيانات الـ Cluster، وخصائصها: `MinimumIOPS` (الحجز Reservation)، و`MaximumIOPS` (الحد Limit)، و`MaximumIOBandwidth`، ونوع الـ Policy.

**نوعا الـ Policies:**

| النوع | الاسم القديم | السلوك |
|---|---|---|
| مخصصة (Dedicated) | MultiInstance | الحد الأدنى والأقصى يُطبقان على **كل قرص افتراضي منفرداً** |
| مجمعة (Aggregated) | SingleInstance | الحد الأدنى والأقصى **مشتركان** بين كل الأقراص المرتبطة بالـ Policy |

مثال للفرق: Policy بحد أقصى 500 IOPS ترتبط بثلاثة أقراص. إن كانت مخصصة فكل قرص يصل إلى 500 (المجموع حتى 1500). وإن كانت مجمعة فالثلاثة معاً لا يتجاوزون 500. المخصصة مناسبة لفئات الخدمة («كل جهاز من الفئة الذهبية يحصل على...»)، والمجمعة مناسبة لحصة Tenant أو تطبيق كامل. ويمكن تعديل الاسم والحدود بعد الإنشاء، لكن **نوع الـ Policy لا يتغير** بعد إنشائها.

**الحد الأدنى ليس سحراً:** إذا كان مجموع الحدود الدنيا أكبر مما يستطيع التخزين تقديمه، لا يمكن تحقيقها، وتظهر الحالة **InsufficientThroughput**. وإذا ربطت قرصاً بمعرف Policy غير موجودة تظهر **UnknownPolicyId**.

**المراقبة دون Policies:** حتى بلا أي Policy يقيس Storage QoS أداء كل التدفقات، فيمكن معرفة الـ Noisy neighbor بـ `Get-StorageQosFlow` مرتبة حسب IOPS، ومعرفة أداء كل وحدة بـ `Get-StorageQosVolume`.

**تمييز عن QoS المحلي القديم في Hyper-V:** يمكن ضبط `MinimumIOPS` و`MaximumIOPS` مباشرة على قرص جهاز على تخزين محلي غير عنقودي (`Set-VMHardDiskDrive`)، لكنه ضبط محلي لكل قرص دون إدارة مركزية. أما Storage QoS بالـ Policies فهو المقصود في سيناريوهات SOFS وCSV.

```mermaid
flowchart LR
    HV1["مضيف Hyper-V 1<br/>VM-SQL01.vhdx"] -- "قياسات التدفق" --> PM["Storage QoS Policy Manager<br/>(مورد في العنقود)"]
    HV2["مضيف Hyper-V 2<br/>VM-Web01..03"] -- "قياسات" --> PM
    PM -- "حدود معدلة لكل تدفق" --> HV1
    PM -- "حدود معدلة" --> HV2
    POL["سياسات: Gold مخصصة 500-5000<br/>Tenant-A مجمعة حد 3000"] --> PM
```

#### مثال عملي

Hyper-V Cluster على CSV اسمه `HVCL01`. أجهزة الويب الثلاثة لـ Tenant واحد يجب ألا تتجاوز معاً 3000 IOPS، وجهاز SQL يجب أن يضمن 1000 IOPS على الأقل ولا يتجاوز 8000.

```powershell
Get-ClusterResource -Cluster HVCL01 -Name 'Storage Qos Resource'

$tenant = New-StorageQosPolicy -CimSession HVCL01 -Name 'Tenant-A-Web' -PolicyType Aggregated -MaximumIops 3000
$sql    = New-StorageQosPolicy -CimSession HVCL01 -Name 'Gold-SQL' -PolicyType Dedicated -MinimumIops 1000 -MaximumIops 8000

Get-VM -ComputerName (Get-ClusterNode -Cluster HVCL01).Name -Name 'VM-Web*' |
    Get-VMHardDiskDrive | Set-VMHardDiskDrive -QoSPolicyID $tenant.PolicyId
Get-VM -ComputerName (Get-ClusterNode -Cluster HVCL01).Name -Name 'VM-SQL01' |
    Get-VMHardDiskDrive | Set-VMHardDiskDrive -QoSPolicyID $sql.PolicyId

Get-StorageQosFlow -CimSession HVCL01 | Sort-Object StorageNodeIOPS -Descending |
    Format-Table InitiatorName, Status, MinimumIops, MaximumIops, StorageNodeIOPS -AutoSize
```

مخرجات تمثيلية:

```text
InitiatorName Status MinimumIops MaximumIops StorageNodeIOPS
------------- ------ ----------- ----------- ---------------
VM-SQL01      Ok            1000        8000            6120
VM-Web02      Ok               0        1650            1590
VM-Web01      Ok               0         900             870
VM-Web03      Ok               0         450             410
```

لاحظ كيف وزع مدير الـ Policies الحد المجمع 3000 على أجهزة الويب حسب حملها (1650 + 900 + 450 = 3000؛ الأرقام توضيحية، والتوزيع الفعلي يتغير باستمرار مع الحمل). وحساب المعيار: جهاز يرسل 1000 طلب في الثانية بحجم 64 KB يُحسب 1000 × 8 = 8000 IOPS معيارية، أي أنه يصل إلى حد `Gold-SQL` رغم أن عدد طلباته الفعلي 1000 فقط.

#### الأخطاء الشائعة

- **اختيار Aggregated عندما يُقصد حد لكل جهاز**، فتتقاسم الأجهزة حداً صغيراً وتتباطأ كلها.
- **محاولة تغيير نوع الـ Policy بعد إنشائها**؛ يجب إنشاء Policy جديدة وإعادة الربط.
- **ضبط حدود دنيا مجموعها يفوق قدرة التخزين**، فتظهر InsufficientThroughput ولا يُضمن شيء.
- **نسيان أن IOPS معيارية**، فتُفاجأ بأن جهازاً بطلبات كبيرة يصطدم بالحد سريعاً.
- **توقع عمل الـ Policies على تخزين محلي غير عنقودي**؛ Storage QoS بالـ Policies لـ CSV وSOFS.
- **حذف Policy ما زالت أقراص مرتبطة بها**، فتظهر حالة UnknownPolicyId.

#### استكشاف الأعطال

1. **الـ Policies لا تُطبق:** تحقق أن مورد «Storage Qos Resource» في حالة Online في الـ Cluster.
2. **حالة InsufficientThroughput:** قارن مجموع الحدود الدنيا بقدرة التخزين الفعلية بـ `Get-StorageQosVolume`، وخفض الحجوزات أو وسّع التخزين.
3. **UnknownPolicyId:** أعد ربط القرص بـ Policy موجودة أو أعد إنشاء الـ Policy.
4. **معرفة الـ Noisy neighbor:** `Get-StorageQosFlow | Sort-Object StorageNodeIOPS -Descending | Select-Object -First 5`.
5. **أداء Policy معينة:** `Get-StorageQosPolicy -Name 'Gold-SQL' | Get-StorageQosFlow` يعرض كل تدفقاتها وحالتها.

#### نقاط مهمة للامتحان

- Storage QoS لـ Hyper-V على CSV أو مع SOFS، ويديره مورد Policy Manager في الـ Cluster.
- IOPS معيارية بحجم 8 KB افتراضياً؛ طلب 256 KB = 32 عملية.
- Dedicated: الحدود لكل قرص؛ Aggregated: الحدود مشتركة. النوع لا يتغير بعد الإنشاء.
- `New-StorageQosPolicy`، ثم `Set-VMHardDiskDrive -QoSPolicyID`، ثم `Get-StorageQosFlow` للتحقق.
- الحالات: Ok وInsufficientThroughput وUnknownPolicyId.

#### أسئلة مراجعة

1. تريد أن يحصل كل جهاز من فئة «فضية» على حد أقصى 1000 IOPS مستقلاً. أي نوع Policy؟
   <details><summary>الإجابة</summary>مخصصة (Dedicated)، لأن الحدود تُطبق على كل قرص افتراضي منفرداً.</details>
2. Tenant لديه عشرة أجهزة يجب ألا يتجاوز مجموع استهلاكها 5000 IOPS. أي نوع؟
   <details><summary>الإجابة</summary>مجمعة (Aggregated)، لأن الحد الأقصى يُشارك بين كل الأقراص المرتبطة بالـ Policy.</details>
3. جهاز يرسل طلبات بحجم 32 KB بمعدل 500 طلب في الثانية. كم IOPS معيارية يستهلك؟
   <details><summary>الإجابة</summary>2000، لأن كل طلب 32 KB يُحسب 4 عمليات معيارية بحجم 8 KB (500 × 4).</details>
4. أنشأت Policy Aggregated بالخطأ وتريدها Dedicated. ما الإجراء؟
   <details><summary>الإجابة</summary>نوع الـ Policy لا يتغير بعد الإنشاء؛ أنشئ Policy Dedicated جديدة، وأعد ربط الأقراص بها بـ `Set-VMHardDiskDrive -QoSPolicyID`، ثم احذف القديمة.</details>
5. تظهر الحالة InsufficientThroughput على Policy. ماذا تعني؟
   <details><summary>الإجابة</summary>أن الحد الأدنى المطلوب لا يمكن تقديمه، لأن مجموع الحجوزات أكبر من قدرة التخزين أو التخزين مشغول؛ يجب تخفيض الحجوزات أو زيادة قدرة التخزين.</details>

#### اللابات وبنك الأسئلة

- [Lab 04-05-02: أجهزة Hyper-V عالية الإتاحة على CSV مع Storage QoS](../../../windows-server/04-infrastructure-services/05-failover-clustering/labs/win-lab-04-05-02-cluster-hyperv-csv/README.md) — المستوى المتوسط.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/az-802/5.3.g.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html). الشرح بالإنجليزية في [وحدة 04-05: Failover Clustering](../../../windows-server/04-infrastructure-services/05-failover-clustering/README.md)، وانظر [3.1.i](03-virtual-machines.md#topic-3.1.i) و[5.3.c](#topic-5.3.c).
- Labs إضافية لهذا الموضوع: [WIN 04-05-04](../../../windows-server/04-infrastructure-services/05-failover-clustering/labs/win-lab-04-05-04-s2d-smb-direct-and-storage-qos/README.md) (أساسي)، [WIN 04-05-07](../../../windows-server/04-infrastructure-services/05-failover-clustering/labs/win-lab-04-05-07-hci-storage-fault-hunt/README.md) (متقدم).

<a id="topic-5.3.h"></a>
### 5.3.h — اختيار أنظمة الملفات وإعدادها، ومنها NTFS وReFS (Select and configure file systems, including NTFS and ReFS)

#### الشرح

يقع هذا الموضوع تحت الهدف 5.3 «إعداد تخزين Windows Server». يقدم Windows Server نظامي ملفات رئيسيين للـ Servers: **NTFS** نظام الملفات العام الناضج منذ عقود، و**ReFS** (Resilient File System) الأحدث المصمم للسلامة والحجم الكبير وأحمال الـ VMs. السؤال في الامتحان وفي العمل ليس «أيهما أفضل؟» بل «**أيهما يناسب هذا الحمل؟**»، والإجابة تأتي من معرفة ما ينفرد به كل منهما.

**ما يقدمه ReFS:**

- **تدفقات السلامة (Integrity streams):** مجاميع تحقق (Checksums) للبيانات الوصفية دائماً، واختيارياً لبيانات الملفات، فيكتشف التلف الصامت بدقة.
- **الإصلاح الذاتي مع Storage Spaces:** على مساحة منعكسة أو تكافؤ، إذا اكتشف ReFS Block تالفاً قرأ النسخة السليمة الأخرى وأصلح التالفة **والوحدة متصلة**. وإذا لم توجد نسخة بديلة أزال البيانات التالفة من مساحة الأسماء وأبقى الوحدة تعمل غالباً.
- **الماسح (Scrubber):** مهمة دورية تفحص الوحدة وتكتشف التلف الكامن وتصلحه قبل أن يُقرأ.
- **استنساخ الـ Blocks (Block cloning):** نسخ ملف أو جزء منه بتعديل البيانات الوصفية فقط دون نسخ الـ Blocks فعلياً؛ يسرّع دمج الـ Checkpoints في Hyper-V، ويستفيد منه برنامج الـ Backup في المستودعات (Synthetic full backups).
- **طول البيانات الصالحة المتناثر (Sparse VDL):** إنشاء أقراص VHDX ثابتة الحجم في ثوانٍ بدلاً من دقائق، لأن التصفير لا يُكتب فعلياً.
- **التكافؤ المسرع بالانعكاس (Mirror-accelerated parity):** طبقتان في وحدة واحدة، وهو مدعوم في Windows Server على **S2D فقط**.
- **الحجم:** حتى 35 PB للملف والوحدة.
- **Snapshots على مستوى الملف (File-level snapshots)** منذ Windows Server 2022، وإزالة التكرار منذ 2019.

**ما لا يدعمه ReFS (ويبقى لـ NTFS):**

| الميزة | NTFS | ReFS |
|---|---|---|
| الإقلاع من الوحدة (قرص النظام) | نعم | لا |
| حصص الأقراص لكل مستخدم (Disk quotas) | نعم | لا |
| تقليص الوحدة (Shrink) | نعم | لا |
| نقل البيانات المفرغ إلى SAN (ODX) | نعم | لا |
| المعاملات (Transactions) ومعرفات الكائنات (Object IDs) | نعم | لا |
| الأسماء القصيرة 8.3 | نعم | لا (رسمياً) |
| الوسائط القابلة للإزالة | نعم | لا |
| تشفير نظام الملفات EFS | نعم | لا |
| BitLocker وACLs ونقاط الإعادة والارتباطات والـ USN journal ونسخ الظل | نعم | نعم |
| أقصى حجم للوحدة | 256 TB بوحدة تخصيص 64 KB، وحتى 8 PB بوحدة 2 MB (منذ Windows Server 2019) | 35 PB |

**إرشادات الاختيار:**

| الحمل | الاختيار | السبب |
|---|---|---|
| وحدة النظام والإقلاع | NTFS | ReFS غير قابل للإقلاع |
| File Server عام يحتاج حصص المستخدمين أو EFS أو ضغط NTFS أو التقليص | NTFS | ميزات غير موجودة في ReFS |
| وحدات CSV في S2D لأقراص Hyper-V | ReFS | استنساخ الـ Blocks وSparse VDL والإصلاح مع المرونة |
| مستودع Backup | ReFS | استنساخ الـ Blocks وتدفقات السلامة |
| CSV على SAN (iSCSI/FC) | NTFS | ReFS على CSV لا يستخدم الإدخال والإخراج المباشر (Direct I/O) ويعمل بوضع إعادة التوجيه، وODX والتجهيز الرقيق من المصفوفة تحتاج NTFS |
| خدمات تحتاج المعاملات (برامج قديمة) | NTFS | لا معاملات في ReFS |

**حجم وحدة التخصيص:** ReFS يدعم 4 KB و64 KB، و4 KB موصى به لمعظم الحالات، و64 KB للأحمال التسلسلية الكبيرة. وNTFS يدعم أحجاماً متعددة، و4 KB افتراضي لمعظم الوحدات.

**تنبيهات تشغيلية:**

- **لا تحويل في المكان** بين NTFS وReFS؛ يلزم نقل البيانات وإعادة التنسيق.
- **إصدار ReFS على القرص** يُرقّى تلقائياً عند ربط الوحدة على نظام أحدث، فلا تعود الوحدة قابلة للقراءة على نظام أقدم؛ انتبه عند نقل الأقراص بين Servers بإصدارات مختلفة.
- **أدوات الإصلاح مختلفة:** NTFS يُصلح بـ `chkdsk` (مع `/scan` للفحص المتصل و`/spotfix` لإصلاح سريع)، أما ReFS فيصلح نفسه ولا يُستخدم معه `chkdsk` بالطريقة نفسها، وتوجد أداة `refsutil` للحالات الخاصة كاستخراج البيانات من وحدة تالفة.

```mermaid
flowchart TD
    Q1{"وحدة إقلاع؟"} -- "نعم" --> NTFS1["NTFS"]
    Q1 -- "لا" --> Q2{"تحتاج حصص مستخدمين أو EFS أو FSRM أو تقليص أو ODX؟"}
    Q2 -- "نعم" --> NTFS2["NTFS"]
    Q2 -- "لا" --> Q3{"CSV على SAN؟"}
    Q3 -- "نعم" --> NTFS3["NTFS (Direct I/O)"]
    Q3 -- "لا" --> Q4{"أقراص Hyper-V على S2D أو مستودع نسخ احتياطي؟"}
    Q4 -- "نعم" --> REFS["ReFS"]
    Q4 -- "لا" --> ANY["NTFS افتراضياً، أو ReFS مع Storage Spaces للسلامة"]
```

#### مثال عملي

على `FS02` نجهز وحدتين: `F:` بـ ReFS لمستودع الـ Backup على مساحة منعكسة، و`H:` بـ NTFS لمجلدات المستخدمين التي تحتاج حصص NTFS.

```powershell
Format-Volume -DriveLetter F -FileSystem ReFS -AllocationUnitSize 65536 -SetIntegrityStreams $true `
    -NewFileSystemLabel 'BackupRepo' -Confirm:$false
Format-Volume -DriveLetter H -FileSystem NTFS -AllocationUnitSize 4096 -NewFileSystemLabel 'Home' -Confirm:$false

Get-Volume -DriveLetter F,H | Select-Object DriveLetter, FileSystem, AllocationUnitSize, FileSystemLabel
Get-FileIntegrity -FileName 'F:\'
fsutil fsinfo refsinfo F:
```

مخرجات تمثيلية:

```text
DriveLetter FileSystem AllocationUnitSize FileSystemLabel
----------- ---------- ------------------ ---------------
          F ReFS                    65536 BackupRepo
          H NTFS                     4096 Home

FileName Enabled Enforced
-------- ------- --------
F:\         True     True
```

اختيار 64 KB هنا لأن ملفات الـ Backup كبيرة وتُكتب تسلسلياً. وتدفقات السلامة مفيدة في المستودع لأن التلف الصامت في ملف Backup لا يُكتشف إلا عند الاستعادة. ولملف كبير يُعاد كتابته باستمرار يمكن تعطيل السلامة عليه وحده: `Set-FileIntegrity -FileName 'F:\Temp\scratch.bin' -Enable $false`.

ثم نحاول تفعيل حصص NTFS على `F:` لنرى الفرق: علامة التبويب **Quota** غير موجودة في خصائص وحدة ReFS، بينما تظهر في `H:`. ولا يوجد بديل على ReFS عبر FSRM أيضاً، لأن FSRM ([5.2.b](#topic-5.2.b)) يدعم وحدات NTFS فقط؛ فأي حاجة إلى الحصص أو حجب الملفات تعني NTFS.

#### الأخطاء الشائعة

- **محاولة تثبيت Windows على وحدة ReFS** أو اختيار ReFS لقرص النظام.
- **تنسيق CSV على SAN بـ ReFS** ثم ملاحظة أداء منخفض بسبب وضع إعادة التوجيه.
- **انتظار الإصلاح الذاتي من ReFS على قرص بسيط**؛ يحتاج نسخة بديلة من Storage Spaces منعكسة أو تكافؤ.
- **الحاجة لاحقاً إلى تقليص وحدة ReFS**؛ غير ممكن.
- **نقل قرص ReFS من Server أحدث إلى أقدم**، فيظهر RAW بسبب ترقية إصدار ReFS.
- **تشغيل `chkdsk /f` بشكل روتيني على وحدات NTFS كبيرة** في ساعات العمل بدلاً من `/scan` ثم `/spotfix`.

#### استكشاف الأعطال

1. **وحدة NTFS تحتاج فحصاً:** `chkdsk E: /scan` أثناء التشغيل، ثم `chkdsk E: /spotfix` في نافذة قصيرة لإصلاح ما وُجد فقط. وحالة الحاجة إلى الفحص تظهر في `Get-Volume` (HealthStatus) وفي أحداث النظام.
2. **أحداث تلف على ReFS:** راجع أحداث المصدر ReFS في سجل System، وتحقق من وجود مرونة بنسختين لتمكين الإصلاح، وشغّل الماسح يدوياً من مهمة Data Integrity Scan المجدولة إذا لزم.
3. **وحدة ReFS تظهر RAW بعد نقلها:** تحقق من إصدار ReFS ونسخة النظام؛ تُربط على نظام بالإصدار نفسه أو أحدث.
4. **أداء CSV منخفض:** `Get-ClusterSharedVolumeState` يظهر هل الوحدة في وضع إعادة التوجيه وسبب ذلك (مثلاً ReFS على SAN).
5. **ميزة غير متاحة في الـ GUI:** تحقق من نظام الملفات أولاً بـ `Get-Volume`؛ كثير من «المشكلات» هي ميزات NTFS غير موجودة في ReFS.

#### نقاط مهمة للامتحان

- ReFS: تدفقات السلامة، والإصلاح المتصل مع Storage Spaces المرنة، والماسح، واستنساخ الـ Blocks، وSparse VDL، وحتى 35 PB.
- ReFS لا يدعم: الإقلاع، وحصص الأقراص، والتقليص، وODX، والمعاملات، والأسماء القصيرة، والوسائط القابلة للإزالة، وEFS، ولا يعمل معه FSRM.
- NTFS للنظام والإقلاع ولـ File Servers التي تحتاج ميزاته، ولـ CSV على SAN.
- ReFS موصى به لـ CSV على S2D ولأقراص Hyper-V ولمستودعات الـ Backup.
- Mirror-accelerated parity على S2D فقط، وإزالة التكرار على ReFS منذ 2019.
- لا تحويل في المكان بين النظامين.

#### أسئلة مراجعة

1. مستودع Backup يستخدم برنامجاً يدعم النسخ الكاملة الاصطناعية. أي نظام ملفات يسرّع ذلك ويوفر المساحة؟
   <details><summary>الإجابة</summary>ReFS، لأن استنساخ الـ Blocks يسمح بإنشاء النسخ الاصطناعية بالإشارة إلى الـ Blocks الموجودة بدلاً من نسخها، فتكون أسرع وأقل استهلاكاً للمساحة.</details>
2. File Server يحتاج حصصاً لكل مستخدم على مستوى الوحدة وتشفير EFS لبعض المجلدات، ويعمل بـ Windows Server 2022. أي نظام ملفات؟
   <details><summary>الإجابة</summary>NTFS، لأن ReFS لا يدعم حصص الأقراص لكل مستخدم ولا تشفير EFS.</details>
3. Hyper-V Cluster يستخدم CSV على مصفوفة iSCSI. أي نظام ملفات لـ CSV؟
   <details><summary>الإجابة</summary>NTFS، لأن CSV بـ ReFS على SAN لا يستخدم الإدخال والإخراج المباشر ويعمل بوضع إعادة التوجيه، كما أن ODX يحتاج NTFS.</details>
4. وحدة ReFS على قرص بسيط واحد، فهل تستطيع إصلاح Block تالف تلقائياً؟
   <details><summary>الإجابة</summary>لا تستطيع إعادة بنائها لأنها لا تملك نسخة بديلة؛ تكتشف التلف بتدفقات السلامة وتعزل البيانات التالفة. الإصلاح التلقائي يحتاج مساحة Storage Spaces منعكسة أو تكافؤ.</details>
5. تحتاج تقليص وحدة F: بـ ReFS لإفساح مساحة لقسم جديد. ما الحل؟
   <details><summary>الإجابة</summary>ReFS لا يدعم التقليص؛ يلزم نقل البيانات إلى مكان آخر وإعادة إنشاء الوحدة بالحجم المطلوب ثم إعادة البيانات.</details>

#### اللابات وبنك الأسئلة

- [Lab 04-01: صلاحيات NTFS والمشاركة وFSRM والتخزين المرن (NTFS مقابل ReFS)](../../../windows-server/04-infrastructure-services/01-file-storage-and-permissions/labs/win-lab-04-01-ntfs-fsrm-abe/README.md) — المستوى الأساسي.
- [Lab 04-03-02: أساسيات iSCSI: الهدف والبادئ والأقراص والوحدات](../../../windows-server/04-infrastructure-services/03-iscsi-storage/labs/win-lab-04-03-02-iscsi-target-basics/README.md) — المستوى الأساسي.
- [Lab 04-05-02: أجهزة Hyper-V عالية الإتاحة على CSV](../../../windows-server/04-infrastructure-services/05-failover-clustering/labs/win-lab-04-05-02-cluster-hyperv-csv/README.md) — المستوى المتوسط.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/az-802/5.3.h.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html). الشرح بالإنجليزية في [وحدة 04-01](../../../windows-server/04-infrastructure-services/01-file-storage-and-permissions/README.md).
- Labs إضافية لهذا الموضوع: [WIN 04-01-05](../../../windows-server/04-infrastructure-services/01-file-storage-and-permissions/labs/win-lab-04-01-05-file-server-capacity-incident/README.md) (متقدم).

<a id="topic-5.3.i"></a>
### 5.3.i — إعداد iSCSI وإدارته (Configure and manage iSCSI)

#### الشرح

يقع هذا الموضوع تحت الهدف 5.3 «إعداد تخزين Windows Server». **iSCSI** ينقل أوامر SCSI الخاصة بالأقراص عبر شبكة TCP/IP عادية، فيرى الـ Server قرصاً بعيداً كأنه قرص محلي (تخزين على مستوى **الـ Blocks (Block-level)**، لا مشاركة ملفات). وهو طريقة شائعة لتقديم **تخزين مشترك** لـ Failover Clusters دون شبكة Fibre Channel.

**المصطلحات الأساسية:**

| المصطلح | المعنى |
|---|---|
| البادئ (Initiator) | الـ Client الذي يرسل أوامر SCSI؛ مدمج في Windows (خدمة `MSiSCSI` وأداة `iscsicpl.exe` الرسومية) |
| الهدف (Target) | الكائن على الـ Server الذي يقدم التخزين ويعرض الأقراص للـ Initiators المسموح لها |
| IQN | الاسم الفريد بصيغة `iqn.<سنة-شهر>.<نطاق معكوس>:<معرف>` |
| الـ Portal | عنوان IP وPort للهدف، والـ Port الافتراضي **TCP 3260** |
| LUN | وحدة منطقية؛ في iSCSI Target Server من Windows هي **ملف VHDX** |
| الاكتشاف (Discovery) | سؤال الـ Portal عن الأهداف المتاحة (SendTargets)، أو عبر Server iSNS |
| الـ Session والاتصال | Session دخول بين البادئ والهدف، وفيها اتصال TCP أو أكثر |

**iSCSI Target Server في Windows:** خدمة دور ضمن File and Storage Services (الميزة `FS-iSCSITarget-Server`). الأقراص فيه **أقراص iSCSI افتراضية** بصيغة VHDX حتى 64 TB، ديناميكية افتراضياً أو ثابتة الحجم أو تفاضلية. والهدف يحدد الـ Initiators المسموح لها بمعرفاتها: IQN (الأفضل لأنه لا يتغير بتغير العنوان)، أو عنوان IP أو MAC أو اسم DNS. ويمكن أن يكون الدور نفسه عنقودياً لإتاحة عالية. ويُدار من **Server Manager > File and Storage Services > iSCSI** أو من وحدة PowerShell `IscsiTarget`.

**المصادقة:** **CHAP** يجعل البادئ يثبت هويته بسر مشترك قبل الدخول، و**CHAP المتبادل (Mutual CHAP)** يجعل الهدف يثبت هويته أيضاً. وسر CHAP في بادئ Microsoft بين 12 و16 حرفاً. وCHAP **مصادقة فقط وليس تشفيراً**؛ لذلك تُعزل شبكة التخزين.

**تصميم شبكة iSCSI:**

- شبكة أو VLAN **مخصصة** للتخزين، ويُفضل مساران منفصلان، كل منهما في Subnet مختلف.
- بطاقات التخزين **بلا Default Gateway ولا تسجيل في DNS**.
- لتعدد المسارات استخدم **MPIO** وليس تجميع البطاقات (Teaming غير مدعوم لمسار بيانات البادئ البرمجي).
- الـ Jumbo frames من الطرف إلى الطرف أو لا تستخدمها أبداً.
- عطّل استماع الهدف على Interface الإدارة.

**MPIO (Multipath I/O):** ميزة `Multipath-IO`، ويُطالب برنامج DSM من Microsoft بأقراص iSCSI بالأمر `Enable-MSDSMAutomaticClaim -BusType iSCSI` (يحتاج إعادة تشغيل أول مرة). **بدون MPIO يظهر LUN واحد تصله Session عبر كل مسار كقرصين منفصلين**، وهذا خطر على البيانات. وخيارات الـ Load Balancing Policy:

| الـ Policy | السلوك |
|---|---|
| Failover Only | مسار نشط واحد والبقية احتياط |
| Round Robin | كل المسارات نشطة بالتناوب |
| Round Robin with Subset | مجموعة نشطة ومسارات احتياط |
| Least Queue Depth | المسار ذو أقل طلبات معلقة |
| Weighted Paths | أوزان يحددها المسؤول |
| Least Blocks | المسار ذو أقل بايتات معلقة |

**دورة العمل على البادئ:** تشغيل خدمة MSiSCSI تلقائياً، ثم إضافة Portal الهدف، ثم الاتصال بالهدف **بشكل دائم (Persistent)** ليعود بعد إعادة التشغيل مع تفعيل تعدد المسارات، ثم القرص يظهر Offline بسبب SAN Policy، فيُجعل Online ويُهيأ ويُنسق ([5.3.a](#topic-5.3.a)). وفي الـ Cluster يُهيأ القرص على عقدة واحدة فقط ثم يُضاف إلى الـ Cluster.

```mermaid
flowchart LR
    subgraph I["SRV-CLN01 (بادئ + MPIO)"]
        A["iSCSI-A 10.0.110.71"]
        B["iSCSI-B 10.0.111.71"]
    end
    subgraph T["SRV-ISCSI01 (هدف)"]
        TA["10.0.110.50:3260"]
        TB["10.0.111.50:3260"]
        L["LUN: Data1.vhdx"]
    end
    A -- "VLAN 110 مسار A" --> TA
    B -- "VLAN 111 مسار B" --> TB
    TA --> L
    TB --> L
```

#### مثال عملي

**على الهدف `SRV-ISCSI01`:**

```powershell
Install-WindowsFeature FS-iSCSITarget-Server -IncludeManagementTools
Set-IscsiTargetServerSetting -IP 10.0.100.50 -Enable $false      # no iSCSI on the management NIC
New-IscsiVirtualDisk -Path 'E:\iSCSI\Data1.vhdx' -SizeBytes 500GB
New-IscsiServerTarget -TargetName 'fs-target' -InitiatorIds 'IQN:iqn.1991-05.com.microsoft:srv-cln01.corp.example.com'
Add-IscsiVirtualDiskTargetMapping -TargetName 'fs-target' -Path 'E:\iSCSI\Data1.vhdx'
Set-IscsiServerTarget -TargetName 'fs-target' -EnableChap $true -Chap (Get-Credential -UserName 'cln01' -Message 'CHAP secret 12-16 chars')
```

**على البادئ `SRV-CLN01`** (معرفه من `(Get-InitiatorPort).NodeAddress`):

```powershell
Set-Service MSiSCSI -StartupType Automatic; Start-Service MSiSCSI
Install-WindowsFeature Multipath-IO
Enable-MSDSMAutomaticClaim -BusType iSCSI          # reboot once
Set-MSDSMGlobalDefaultLoadBalancePolicy -Policy RR

New-IscsiTargetPortal -TargetPortalAddress 10.0.110.50 -InitiatorPortalAddress 10.0.110.71
New-IscsiTargetPortal -TargetPortalAddress 10.0.111.50 -InitiatorPortalAddress 10.0.111.71
```

ثم الاتصال مع CHAP من الـ GUI لتجنب كتابة السر في Script: **iscsicpl.exe > Targets > fs-target > Connect > Enable multi-path > Advanced**، نختار البادئ المحلي `10.0.110.71` والـ Portal `10.0.110.50`، ونفعّل **Enable CHAP log on** وندخل الاسم والسر، ونكرر للمسار الثاني. بعدها:

```powershell
Get-IscsiSession | Select-Object TargetNodeAddress, InitiatorPortalAddress, IsConnected, IsPersistent, AuthenticationType
mpclaim -s -d
Get-Disk | Where-Object BusType -eq 'iSCSI' | Select-Object Number, OperationalStatus, @{n='GB';e={[int]($_.Size/1GB)}}
```

مخرجات تمثيلية:

```text
TargetNodeAddress                                    InitiatorPortalAddress IsConnected IsPersistent AuthenticationType
-----------------                                    ---------------------- ----------- ------------ ------------------
iqn.1991-05.com.microsoft:srv-iscsi01-fs-target-target 10.0.110.71                 True         True ONEWAYCHAP
iqn.1991-05.com.microsoft:srv-iscsi01-fs-target-target 10.0.111.71                 True         True ONEWAYCHAP

MPIO Disk    System Disk  LB Policy   DSM Name
-------------------------------------------------------------------------------
MPIO Disk0   Disk 2       RR          Microsoft DSM

Number OperationalStatus  GB
------ -----------------  --
     2 Offline           500
```

Session عبر كل مسار وقرص **واحد** (Disk 2) يدل على أن MPIO يطالب بالقرص؛ لو ظهر قرصان بالحجم نفسه لكان MPIO غير مفعل. ثم: `Set-Disk 2 -IsOffline $false` و`Initialize-Disk 2 -PartitionStyle GPT` وإنشاء الوحدة. ولتوسيع LUN لاحقاً: `Resize-IscsiVirtualDisk` على الهدف ثم تمديد القسم على البادئ.

#### الأخطاء الشائعة

- **تجميع بطاقات iSCSI بـ LBFO أو SET** بدلاً من MPIO.
- **فتح Session عبر كل مسار دون MPIO**، فيظهر القرص مرتين ويمكن أن يُكتب عليه من «قرصين» فيتلف.
- **ترك Default Gateway على بطاقات التخزين**، فتخرج حركة iSCSI عبر مسار خاطئ.
- **الاتصال غير الدائم**، فيختفي القرص بعد إعادة التشغيل.
- **السماح للـ Initiators بعنوان IP** بدلاً من IQN، ثم تغيير العنوان.
- **ربط LUN واحد بأكثر من Server خارج أي Cluster** وتنسيقه NTFS عليهما؛ NTFS ليس نظام ملفات مشتركاً، والبيانات ستتلف.
- **اعتبار CHAP تشفيراً.**

#### استكشاف الأعطال

1. **الهدف لا يظهر في الاكتشاف:** `Test-NetConnection 10.0.110.50 -Port 3260`، وتأكد أن البادئ مدرج في معرفات الهدف، وأن الاستماع مفعل على هذه الـ Interface.
2. **فشل المصادقة:** راجع اسم وسر CHAP (12-16 حرفاً) ونوعه (أحادي أو متبادل)، وسجل **iScsiPrt** في System.
3. **القرص يظهر مرتين:** MPIO غير مثبت أو لا يطالب بأقراص iSCSI؛ `Enable-MSDSMAutomaticClaim -BusType iSCSI` ثم إعادة التشغيل، و`mpclaim -s -d` للتحقق.
4. **فقد مسار:** `Get-IscsiConnection` و`mpclaim -s -d <n>` يظهران المسارات؛ تحقق من الـ Cable والـ VLAN ومن عدم تطابق MTU.
5. **القرص Offline بعد كل إعادة تشغيل:** الاتصال غير دائم، أو SAN Policy؛ اجعل الاتصال Persistent وتحقق من `Get-Disk`.
6. **أحداث iScsiPrt 9 أو 39 أو 129** في سجل System تدل على Timeout أو إعادة تعيين، وغالباً مشكلة شبكة أو حمل زائد على الهدف.

#### نقاط مهمة للامتحان

- iSCSI تخزين على مستوى الـ Blocks عبر TCP **3260**؛ البادئ مدمج، والهدف ميزة `FS-iSCSITarget-Server` بأقراص VHDX حتى 64 TB.
- معرفات الـ Initiators في الهدف: IQN أو IP أو MAC أو DNS، وIQN هو الأفضل.
- CHAP أحادي أو متبادل، سر 12-16 حرفاً، ومصادقة لا تشفير.
- MPIO لتعدد المسارات (لا Teaming)، و`Enable-MSDSMAutomaticClaim -BusType iSCSI`، وPolicies مثل Round Robin وFailover Only.
- الاتصال الدائم، وشبكة تخزين معزولة بلا Default Gateway.

#### أسئلة مراجعة

1. بعد إنشاء Session إلى الهدف نفسه عبر كل من المسارين، ظهر في Disk Management قرصان بحجم 500 GB. ما المشكلة؟
   <details><summary>الإجابة</summary>MPIO غير مثبت أو لا يطالب بأقراص iSCSI، فيرى النظام كل مسار قرصاً مستقلاً. يجب تثبيت Multipath-IO وتنفيذ `Enable-MSDSMAutomaticClaim -BusType iSCSI` ثم إعادة التشغيل.</details>
2. تريد أن يثبت الهدف هويته للبادئ أيضاً لا العكس فقط. ما الإعداد؟
   <details><summary>الإجابة</summary>CHAP المتبادل (Mutual CHAP)، حيث يصادق كل طرف الآخر بسر خاص.</details>
3. مسؤول جمع بطاقتي iSCSI في فريق LBFO لزيادة الإتاحة. ما رأيك؟
   <details><summary>الإجابة</summary>غير صحيح؛ التجميع غير مدعوم لمسار بيانات بادئ iSCSI البرمجي. الصحيح بطاقتان منفصلتان، كل منهما في Subnet مختلف، مع MPIO.</details>
4. لماذا يُفضل تعريف الـ Initiators في الهدف بـ IQN بدلاً من عنوان IP؟
   <details><summary>الإجابة</summary>لأن IQN يبقى ثابتاً إذا تغير عنوان الـ Server أو بطاقته، بينما يقطع تغيير العنوان الوصول إذا كان التعريف بالعنوان.</details>
5. القرص iSCSI يختفي من الـ Server بعد كل إعادة تشغيل. ما السبب المرجح؟
   <details><summary>الإجابة</summary>الاتصال بالهدف غير دائم (لم يُضف إلى قائمة الأهداف المفضلة/Persistent)، أو خدمة MSiSCSI لا تبدأ تلقائياً.</details>

#### اللابات وبنك الأسئلة

- [Lab 04-03-02: أساسيات iSCSI: الهدف والبادئ والأقراص والوحدات](../../../windows-server/04-infrastructure-services/03-iscsi-storage/labs/win-lab-04-03-02-iscsi-target-basics/README.md) — المستوى الأساسي.
- [Lab 04-03: iSCSI Target Server وCHAP وMPIO](../../../windows-server/04-infrastructure-services/03-iscsi-storage/labs/win-lab-04-03-iscsi-mpio/README.md) — المستوى المتوسط.
- [Lab 04-03-03: استكشاف أعطال iSCSI المتعددة: LUNs مفقودة ومسارات معطلة](../../../windows-server/04-infrastructure-services/03-iscsi-storage/labs/win-lab-04-03-03-iscsi-path-troubleshooting/README.md) — المستوى المتقدم.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/az-802/5.3.i.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html). الشرح بالإنجليزية في [وحدة 04-03: تخزين iSCSI](../../../windows-server/04-infrastructure-services/03-iscsi-storage/README.md).

<a id="topic-5.3.j"></a>
### 5.3.j — إدارة تشفير محركات الأقراص BitLocker (Manage BitLocker Drive Encryption)

#### الشرح

يقع هذا الموضوع تحت الهدف 5.3 «إعداد تخزين Windows Server». **تشفير محركات الأقراص BitLocker** يشفر وحدات كاملة، فلو سُرق قرص الـ Server أو قرص الـ Backup أو ملف VHDX فلن تُقرأ بياناته دون المفتاح. وهو مهم خاصة للـ Domain Controllers في الفروع، وأقراص الـ Backup التي تحمل حالة النظام بكل كلمات المرور المشفرة، والـ Servers في مواقع غير مؤمنة مادياً.

**التثبيت:** على Windows Server يجب تثبيت الميزة أولاً، وهي ليست مثبتة افتراضياً كما في Windows للـ Clients: `Install-WindowsFeature BitLocker -IncludeAllSubFeature -IncludeManagementTools -Restart`. وهناك ميزات مرتبطة: **BitLocker Network Unlock** على WDS Server، و**عارض كلمات الاسترداد (BitLocker Recovery Password Viewer)** ضمن أدوات RSAT لإظهار تبويب الاسترداد في Active Directory Users and Computers.

**أنواع الوحدات:** **وحدة نظام التشغيل (Operating system drive)** وتحتاج فتحاً قبل الإقلاع، و**وحدات البيانات الثابتة (Fixed data drives)**، و**الوحدات القابلة للإزالة (BitLocker To Go)**. ولكل نوع مجموعة إعدادات خاصة في الـ Group Policy.

**الحماة (Key protectors):** المفتاح الرئيسي للوحدة محمي بواحد أو أكثر من «الحماة»، وأي حامٍ منها يكفي لفتحها:

| الحامي | الوصف | الاستخدام |
|---|---|---|
| TPM | شريحة الثقة تفك المفتاح إذا كانت سلسلة الإقلاع سليمة | وحدة النظام، دون تدخل المستخدم |
| TPM + PIN / مفتاح بدء USB | عامل إضافي قبل الإقلاع | حماية أقوى، لكن الـ Server لا يقلع دون شخص |
| Network Unlock | TPM + مفتاح من الشبكة عبر WDS Server عند الإقلاع داخل الشبكة المؤسسية | Servers بـ TPM+PIN تُعاد تشغيلها دون حضور أحد |
| كلمة مرور (Password) | لوحدات البيانات، أو لوحدة النظام دون TPM إذا سمح النهج | حالات خاصة |
| كلمة مرور الاسترداد (Recovery password) | **48 رقماً** في ثماني مجموعات | الاسترداد، وتُحفظ في AD DS |
| مفتاح الاسترداد (Recovery key) | ملف `.BEK` على وسيط خارجي | الاسترداد |
| حساب أو مجموعة AD (AD account/group) | مبني على SID | وحدات CSV في الـ Cluster (حساب الكائن CNO) |
| شهادة / Data Recovery Agent (DRA) | شهادة مؤسسية تفتح كل الوحدات المحمية بها | استرداد مركزي |

ووحدات البيانات يمكن ضبطها بـ **الفتح التلقائي (Auto-unlock)** بحيث تُفتح تلقائياً عند فتح وحدة النظام المشفرة.

**طريقة التشفير:** الافتراضي **XTS-AES 128-bit**، ويمكن اختيار **XTS-AES 256** عبر النهج أو المعامل، مع AES-CBC للوحدات القابلة للإزالة التي تُقرأ على أنظمة قديمة. ويمكن تشفير **المساحة المستخدمة فقط (Used space only)**، وهو أسرع ومناسب للأقراص الجديدة، أو الوحدة كاملة لأقراص استُخدمت سابقاً وقد تحمل بقايا بيانات محذوفة.

**الـ Servers الافتراضية:** الأجهزة من الجيل الثاني في Hyper-V يمكن منحها **TPM افتراضياً (vTPM)** فتعمل مثل الأجهزة الحقيقية. وفي Azure تُشفر أقراص الـ VMs بآليات Azure الخاصة (مثل Server-side encryption، وEncryption at host، وAzure Disk Encryption الذي يستخدم BitLocker داخل نظام Windows ويحفظ المفاتيح في Key Vault)، ويُختار بينها حسب توصيات Azure الحالية؛ فقد أعلنت Microsoft إيقاف Azure Disk Encryption مستقبلاً وتوصي بـ Encryption at host للأجهزة الجديدة.

**وحدات CSV في الـ Cluster:** يمكن تشفير CSV بـ BitLocker، مع إضافة حامٍ من نوع حساب AD لـ **Cluster Name Object (CNO)** حتى تستطيع كل عقدة فتح الوحدة عند امتلاكها، ويُنفذ ذلك والوحدة في وضع الصيانة على العقدة المالكة.

**الإدارة المركزية بالـ Group Policy:** المسار **Computer Configuration > Administrative Templates > Windows Components > BitLocker Drive Encryption**، وأهم الإعدادات:

- **Choose drive encryption method and cipher strength** لتحديد الخوارزمية.
- **Require additional authentication at startup** لوحدة النظام (السماح بـ TPM فقط أو اشتراط PIN، والسماح بالعمل دون TPM).
- **Choose how BitLocker-protected operating system / fixed / removable drives can be recovered** مع **Save BitLocker recovery information to AD DS** و**Do not enable BitLocker until recovery information is stored to AD DS**. هذا الخيار الأخير هو الضمانة الأهم: لا تشفير دون مفتاح محفوظ.

**التعليق (Suspend):** قبل تحديث الـ Firmware (BIOS/UEFI) أو تعديل إعدادات الإقلاع، علّق الحماية مؤقتاً (`Suspend-BitLocker -RebootCount 1`) لأن TPM سيرى سلسلة إقلاع مختلفة ويطلب الاسترداد. التعليق لا يفك التشفير، بل يترك المفتاح مكشوفاً على القرص مؤقتاً، ثم تُستأنف الحماية تلقائياً بعد عدد عمليات الإقلاع المحدد أو يدوياً بـ `Resume-BitLocker`.

```mermaid
flowchart TB
    GPO["GPO: XTS-AES 256<br/>حفظ الاسترداد في AD DS قبل التشفير"] --> SRV["BR-DC01 (vTPM)"]
    SRV --> OS["C: نظام التشغيل<br/>حامٍ TPM + كلمة استرداد"]
    SRV --> DATA["E: النسخ الاحتياطي<br/>كلمة استرداد + فتح تلقائي"]
    OS -- "msFVE-RecoveryInformation" --> AD["كائن الكمبيوتر في AD DS"]
    DATA -- "msFVE-RecoveryInformation" --> AD
```

#### مثال عملي

Domain Controller في فرع `BR-DC01` (جهاز Hyper-V من الجيل الثاني بـ vTPM) فيها `C:` للنظام و`E:` للـ Backup. نشرنا GPO على وحدة Domain Controllers يحفظ الاسترداد في AD DS ويمنع التشفير قبل الحفظ، ويختار XTS-AES 256.

على الـ Hyper-V Host (والجهاز متوقف):

```powershell
Set-VMKeyProtector -VMName 'BR-DC01' -NewLocalKeyProtector
Enable-VMTPM -VMName 'BR-DC01'
```

داخل `BR-DC01`:

```powershell
Install-WindowsFeature BitLocker -IncludeAllSubFeature -IncludeManagementTools -Restart
# after restart
Get-Tpm | Select-Object TpmPresent, TpmReady

Add-BitLockerKeyProtector -MountPoint 'C:' -RecoveryPasswordProtector   # recovery password first (GPO requires AD DS backup)
Enable-BitLocker -MountPoint 'C:' -EncryptionMethod XtsAes256 -UsedSpaceOnly -TpmProtector

Enable-BitLocker -MountPoint 'E:' -EncryptionMethod XtsAes256 -UsedSpaceOnly -RecoveryPasswordProtector
Enable-BitLockerAutoUnlock -MountPoint 'E:'

Get-BitLockerVolume | Select-Object MountPoint, VolumeStatus, EncryptionMethod, EncryptionPercentage, ProtectionStatus,
    @{n='Protectors';e={($_.KeyProtector.KeyProtectorType) -join ','}}
```

مخرجات تمثيلية:

```text
MountPoint VolumeStatus      EncryptionMethod EncryptionPercentage ProtectionStatus Protectors
---------- ------------      ---------------- -------------------- ---------------- ----------
C:         FullyEncrypted    XtsAes256                         100               On Tpm,RecoveryPassword
E:         FullyEncrypted    XtsAes256                         100               On RecoveryPassword,ExternalKey
```

الحامي `ExternalKey` على `E:` هو الذي أُنشئ للفتح التلقائي. نتأكد أن كلمة الاسترداد لـ `C:` محفوظة في AD DS، وإذا كان الحامي قد أُضيف قبل تطبيق النهج نحفظه يدوياً:

```powershell
$kp = (Get-BitLockerVolume -MountPoint 'C:').KeyProtector | Where-Object KeyProtectorType -eq 'RecoveryPassword'
Backup-BitLockerKeyProtector -MountPoint 'C:' -KeyProtectorId $kp.KeyProtectorId
manage-bde -status C:
```

وقبل تحديث الـ Firmware للـ Host المادي لـ Server آخر: `Suspend-BitLocker -MountPoint 'C:' -RebootCount 1`.

#### الأخطاء الشائعة

- **تفعيل BitLocker دون حفظ كلمة الاسترداد في مكان آمن**، أو دون النهج الذي يمنع التشفير قبل الحفظ.
- **نسيان تثبيت الميزة على Windows Server** ثم البحث عن الخيار في الـ GUI.
- **تحديث BIOS/UEFI دون تعليق الحماية**، فيطلب الـ Server كلمة الاسترداد عند الإقلاع وقد لا يكون أحد في الفرع.
- **TPM + PIN على Server بعيد دون Network Unlock**، فلا يقلع بعد إعادة التشغيل الليلية.
- **الظن أن التعليق يفك التشفير**، أو ترك الوحدة معلقة بلا حد.
- **تشفير CSV دون إضافة حامي حساب الـ Cluster (CNO)**، فلا تستطيع العقد الأخرى فتحها.
- **اعتبار BitLocker حماية أثناء التشغيل**؛ هو يحمي البيانات الساكنة (At rest)، أما الوصول أثناء التشغيل فتحكمه الصلاحيات.

#### استكشاف الأعطال

1. **`Enable-BitLocker` يفشل برسالة عن AD DS:** النهج يشترط الحفظ في AD أولاً، والجهاز لا يستطيع الكتابة إلى كائنه (اتصال بالـ Domain Controller أو صلاحية SELF). راجع `gpresult /h` وسجل **Microsoft-Windows-BitLocker/BitLocker Management**.
2. **TPM غير جاهز:** `Get-Tpm`؛ في Hyper-V فعّل vTPM، وفي الـ Hardware فعّل TPM من UEFI.
3. **التشفير متوقف عند نسبة معينة:** `manage-bde -status` يظهر الحالة؛ قد يكون التشفير متوقفاً مؤقتاً لانخفاض المساحة أو لاستئنافه يدوياً بـ `manage-bde -resume`.
4. **الحماية Off رغم التشفير الكامل:** الوحدة معلقة؛ `Resume-BitLocker`.
5. **لا يظهر تبويب BitLocker Recovery في ADUC:** ثبّت `RSAT-Feature-Tools-BitLocker-BdeAducExt` على جهاز الإدارة.

#### نقاط مهمة للامتحان

- BitLocker ميزة تُثبت على Windows Server (`Install-WindowsFeature BitLocker`).
- الحماة: TPM، وTPM+PIN/USB، وNetwork Unlock، وكلمة مرور، وكلمة استرداد 48 رقماً، ومفتاح استرداد BEK، وحساب AD (لـ CSV)، وDRA.
- الافتراضي XTS-AES 128، وXTS-AES 256 بالنهج؛ وUsed space only أسرع.
- نهج «Do not enable BitLocker until recovery information is stored to AD DS» يضمن حفظ المفتاح.
- `Suspend-BitLocker` قبل تحديث الـ Firmware، والتعليق لا يفك التشفير.
- أجهزة Hyper-V من الجيل الثاني تستخدم vTPM.

#### أسئلة مراجعة

1. Server في فرع بـ TPM+PIN يجب أن يعود للعمل بعد إعادة تشغيل التحديثات ليلاً دون حضور أحد. ما الحل؟
   <details><summary>الإجابة</summary>BitLocker Network Unlock: عند الإقلاع داخل الشبكة المؤسسية يحصل الـ Server على المفتاح من WDS Server الذي عليه ميزة Network Unlock، فيُتجاوز إدخال PIN، وخارج الشبكة يبقى PIN مطلوباً.</details>
2. تريد ضمان ألا يُشفر أي Server ما لم تُحفظ كلمة استرداده في AD DS. أي إعداد؟
   <details><summary>الإجابة</summary>في نهج «Choose how BitLocker-protected ... drives can be recovered» فعّل «Save BitLocker recovery information to AD DS» و«Do not enable BitLocker until recovery information is stored to AD DS».</details>
3. ستحدث الـ Firmware UEFI لـ Server مشفر. ما الإجراء قبلها ولماذا؟
   <details><summary>الإجابة</summary>تعليق الحماية بـ `Suspend-BitLocker -RebootCount 1`، لأن تغيير الـ Firmware يغير قياسات TPM فيطلب الـ Server كلمة الاسترداد عند الإقلاع.</details>
4. جهاز Hyper-V افتراضي من الجيل الثاني لا يظهر فيه TPM. ما المطلوب؟
   <details><summary>الإجابة</summary>تعيين حامي مفاتيح للجهاز (`Set-VMKeyProtector -NewLocalKeyProtector` أو عبر Host Guardian Service) ثم تفعيل vTPM بـ `Enable-VMTPM` والجهاز متوقف.</details>
5. وحدة CSV مشفرة لا تُفتح عندما تنتقل ملكيتها إلى عقدة أخرى. ما الناقص؟
   <details><summary>الإجابة</summary>حامٍ من نوع حساب AD لـ Cluster Name Object (CNO)، الذي يسمح لأي عقدة في الـ Cluster بفتح الوحدة عند امتلاكها.</details>

#### اللابات وبنك الأسئلة

- [Lab 05-05-02: AD Snapshots واستعادة السمات ونسخ GPO الاحتياطية ومزامنة كلمة DSRM والـ Backup المحمي بـ BitLocker](../../../windows-server/05-security-and-troubleshooting/05-backup-and-disaster-recovery/labs/win-lab-05-05-02-ad-snapshots-gpo-and-bitlocker-recovery/README.md) — المستوى المتوسط.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/az-802/5.3.j.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html). الشرح بالإنجليزية في [وحدة 05-05: الـ Backup والتعافي من الكوارث](../../../windows-server/05-security-and-troubleshooting/05-backup-and-disaster-recovery/README.md)، وانظر [1.4.a](01-ad-ds.md#topic-1.4.a) للـ Group Policy و[الفصل 6: تأمين البنية](06-security.md).
- Labs إضافية لهذا الموضوع: [WIN 06-05-08](../../../windows-server/06-hybrid-and-azure/05-hybrid-storage-and-files/labs/win-lab-06-05-08-bitlocker-server-volumes/README.md) (أساسي)، [WIN 06-05-10](../../../windows-server/06-hybrid-and-azure/05-hybrid-storage-and-files/labs/win-lab-06-05-10-encrypted-volume-recovery-hunt/README.md) (متقدم).

<a id="topic-5.3.k"></a>
### 5.3.k — إدارة الوحدات المشفرة واستردادها (Manage and recover encrypted volumes)

#### الشرح

يقع هذا الموضوع تحت الهدف 5.3 «إعداد تخزين Windows Server». التشفير الذي لا يمكن استرداده عند الحاجة يتحول من حماية إلى **سبب لفقد البيانات**. لذلك يركز هذا الموضوع على اليوم الصعب: Server يعرض شاشة استرداد BitLocker، أو قرص Backup مقفل نُقل إلى Server آخر، أو وحدة تالفة جزئياً.

**لماذا يدخل BitLocker وضع الاسترداد؟** لأن الحامي العادي لم يعد يكفي، وأشهر الأسباب:

- تغيير في سلسلة الإقلاع أو الـ Firmware (تحديث BIOS/UEFI، أو تغيير ترتيب الإقلاع، أو تعديل Secure Boot) دون تعليق الحماية.
- تغيير لوحة النظام أو مسح TPM أو نقل القرص إلى جهاز آخر.
- إدخال PIN خطأ عدداً كبيراً من المرات (آلية منع التخمين في TPM).
- نقل قرص بيانات مشفر إلى Server آخر لا يملك الفتح التلقائي له.
- تلف جزئي في القرص أو في بيانات BitLocker الوصفية.

**مصادر كلمة الاسترداد (حسب ما خُطط مسبقاً):**

| المصدر | كيف تصل إليه |
|---|---|
| AD DS | كائنات `msFVE-RecoveryInformation` تحت كائن الكمبيوتر؛ تبويب **BitLocker Recovery** في ADUC (مع عارض كلمات الاسترداد)، أو البحث بمعرف كلمة المرور على مستوى الـ Domain كله، أو PowerShell |
| Microsoft Entra ID / Intune | للأجهزة المنضمة إلى Entra؛ من صفحة الجهاز في المركز الإداري |
| ملف مفتاح الاسترداد (.BEK) أو نسخة مطبوعة أو ملف نصي محفوظ | حسب Policy المؤسسة |
| Data Recovery Agent (DRA) | شهادة مؤسسية مع مفتاحها الخاص تفتح كل وحدات البيانات المحمية بها |
| Azure Key Vault | لأجهزة Azure المشفرة بـ Azure Disk Encryption |

**مطابقة المعرف:** شاشة الاسترداد تعرض **معرف المفتاح (Key ID)**؛ ولكل كلمة استرداد معرف كلمة مرور (Password ID) بصيغة GUID، فيطابق المسؤول أول ثمانية أحرف منه مع ما يظهر على الشاشة ليختار الكلمة الصحيحة إذا كان للجهاز أكثر من كلمة محفوظة. وفي AD DS يتضمن اسم كائن الاسترداد التاريخ ومعرف كلمة المرور.

**فتح الوحدة:**

- **وحدة النظام:** تُدخل كلمة الاسترداد في شاشة ما قبل الإقلاع، أو من الـ CLI في بيئة الاسترداد Windows RE بالأمر `manage-bde -unlock C: -RecoveryPassword ...`.
- **وحدة بيانات:** `Unlock-BitLocker -MountPoint E: -RecoveryPassword ...` أو `manage-bde -unlock E: -RecoveryKey <path-to-.BEK>`، أو من File Explorer: **More options > Enter recovery key**.

**بعد الفتح، ثلاث خطوات لا تُنسى:**

1. **اعرف السبب** من سجل **Microsoft-Windows-BitLocker/BitLocker Management** وسجل النظام، حتى لا يتكرر (مثلاً تحديث برامج ثابتة دون تعليق).
2. **دوّر كلمة الاسترداد (Rotate):** الكلمة المستخدمة أصبحت معروفة لمن قرأها؛ احذف الحامي القديم وأضف جديداً واحفظه في AD DS.
3. **أعد الحماية العادية:** تحقق أن TPM يعمل وأن `ProtectionStatus` عاد On.

**التلف الجزئي: أداة `repair-bde`:** إذا تلفت الوحدة ولا يمكن فتحها حتى بكلمة الاسترداد، تحاول الأداة استخراج البيانات بفك التشفير **إلى وحدة أخرى** لا يقل حجمها عن الوحدة التالفة (ويُمسح محتوى الوجهة). وتحتاج كلمة الاسترداد أو مفتاح الاسترداد، وتستفيد من **الـ Key package** إذا كانت البيانات الوصفية نفسها تالفة؛ والـ Key package يمكن حفظها في AD DS عبر النهج أو تصديرها مسبقاً بـ `manage-bde -KeyPackage`. ولا تُشغّل `chkdsk` على وحدة مشفرة مقفلة.

**إدارة دورية للوحدات المشفرة:** جرد حالة التشفير والحماة على كل الـ Servers (`Get-BitLockerVolume` عن بعد)، والتحقق من أن لكل وحدة كلمة استرداد محفوظة في AD DS، وحذف الحماة غير المستخدمة، وفك التشفير قبل التخلص من وحدة إذا لزم (`Disable-BitLocker`)، أو الأفضل محو القرص بعد الاستغناء عنه لأن التشفير نفسه يجعل البيانات غير قابلة للقراءة دون المفتاح.

```mermaid
flowchart TD
    S["شاشة استرداد BitLocker<br/>Key ID: 1F3A2B7C"] --> F{"أين كلمة الاسترداد؟"}
    F -- "AD DS" --> AD["ADUC تبويب BitLocker Recovery<br/>أو Get-ADObject msFVE-RecoveryInformation"]
    F -- "Entra ID / Intune" --> EN["صفحة الجهاز"]
    F -- "DRA" --> DRA["شهادة المؤسسة"]
    AD --> U["فتح الوحدة"]
    EN --> U
    DRA --> U
    U --> R["معرفة السبب + تدوير كلمة الاسترداد + Resume"]
    S -- "الوحدة تالفة ولا تُفتح" --> RB["repair-bde إلى وحدة أخرى<br/>+ كلمة الاسترداد + حزمة المفاتيح"]
```

#### مثال عملي

القرص `E:` (Backup مشفر) نُقل من `BR-DC01` المعطل إلى الـ Server `SRV02`، فظهر مقفلاً. نسترد كلمة المرور من AD DS دون عرضها على الشاشة، ونفتح الوحدة، ثم ندوّر الكلمة.

```powershell
Get-BitLockerVolume -MountPoint 'E:' | Select-Object MountPoint, LockStatus, VolumeStatus
manage-bde -protectors -get E:
```

مخرجات تمثيلية:

```text
MountPoint LockStatus VolumeStatus
---------- ---------- ------------
E:         Locked     FullyEncrypted

Volume E: [Backup]
All Key Protectors
    Numerical Password:
      ID: {1F3A2B7C-5D6E-4F80-9A1B-2C3D4E5F6071}
```

الأمر يعرض معرفات الحماة حتى والوحدة مقفلة. نبحث عن الكائن المطابق في AD DS (يتطلب صلاحية قراءة كلمات الاسترداد، وهي للمسؤولين افتراضياً):

```powershell
$id  = '1F3A2B7C-5D6E-4F80-9A1B-2C3D4E5F6071'
$dn  = (Get-ADComputer -Identity 'BR-DC01').DistinguishedName
$rec = Get-ADObject -SearchBase $dn -Filter "objectClass -eq 'msFVE-RecoveryInformation'" -Properties 'msFVE-RecoveryPassword' |
       Where-Object { $_.Name -like "*{$id}" }
Unlock-BitLocker -MountPoint 'E:' -RecoveryPassword $rec.'msFVE-RecoveryPassword'
Get-BitLockerVolume -MountPoint 'E:' | Select-Object MountPoint, LockStatus
```

```text
MountPoint LockStatus
---------- ----------
E:         Unlocked
```

**تدوير كلمة الاسترداد** بعد استخدامها وحفظ الجديدة في AD DS (على الـ Server الذي سيحتفظ بالقرص):

```powershell
$old = (Get-BitLockerVolume -MountPoint 'E:').KeyProtector | Where-Object KeyProtectorType -eq 'RecoveryPassword'
Add-BitLockerKeyProtector -MountPoint 'E:' -RecoveryPasswordProtector | Out-Null
$new = (Get-BitLockerVolume -MountPoint 'E:').KeyProtector |
       Where-Object { $_.KeyProtectorType -eq 'RecoveryPassword' -and $_.KeyProtectorId -ne $old.KeyProtectorId }
Backup-BitLockerKeyProtector -MountPoint 'E:' -KeyProtectorId $new.KeyProtectorId
Remove-BitLockerKeyProtector -MountPoint 'E:' -KeyProtectorId $old.KeyProtectorId
```

**وحدة تالفة:** لو فشل الفتح بسبب تلف، نجهز قرصاً سليماً `F:` بحجم لا يقل عن حجم `E:` ونشغل `repair-bde E: F: -RecoveryPassword <48-digit-password> -KeyPackage <path-to-key-package>` من موجه أوامر بصلاحيات مسؤول، ثم نتحقق من الملفات على `F:`. (القيم بين الأقواس الزاوية تُستبدل بالقيم الفعلية التي تُقرأ من AD DS، ولا تُحفظ في Scripts.)

#### الأخطاء الشائعة

- **عدم التخطيط للاسترداد قبل التشفير**: لا AD DS، ولا ملف، ولا DRA، فتضيع البيانات نهائياً.
- **استخدام كلمة الاسترداد دون تدويرها بعد ذلك.**
- **اختيار كلمة استرداد خاطئة** دون مطابقة معرف المفتاح عندما يكون للجهاز أكثر من كلمة.
- **تشغيل `repair-bde` إلى وجهة تحتوي بيانات مهمة**؛ الوجهة تُمسح.
- **تشغيل `chkdsk` أو أدوات إصلاح القرص على وحدة مقفلة** بدلاً من فتحها أولاً.
- **عدم معالجة سبب دخول الاسترداد**، فيتكرر عند كل تحديث للـ Firmware.
- **منح صلاحية قراءة كلمات الاسترداد لمجموعات واسعة** في AD DS.

#### استكشاف الأعطال

1. **لا توجد كلمة استرداد في AD DS:** تحقق من النهج في وقت التشفير (`gpresult`)، وابحث في Entra ID أو الملفات المحفوظة، أو استخدم DRA إن كان مضبوطاً. وبعد الفتح احفظ كل الحماة بـ `Backup-BitLockerKeyProtector`.
2. **الكلمة لا تعمل:** طابق معرف المفتاح؛ قد تكون الكلمة لوحدة أخرى أو لإصدار قديم من الحماة.
3. **الـ Server يدخل الاسترداد بعد كل إعادة تشغيل:** قياسات TPM تتغير؛ راجع ترتيب الإقلاع ووسائط USB المتصلة وتحديثات الـ Firmware، ثم أعد ربط TPM (احذف حامي TPM وأضفه من جديد).
4. **الوحدة تُفتح لكن الملفات تالفة:** شغّل `chkdsk` بعد الفتح، أو `repair-bde` إلى وحدة أخرى إذا كان التلف في بيانات BitLocker الوصفية.
5. **السجلات:** **Applications and Services Logs > Microsoft > Windows > BitLocker-API** و**BitLocker Management** على الـ Server.

#### نقاط مهمة للامتحان

- كلمة الاسترداد 48 رقماً، ومعرفها يطابق Key ID المعروض على شاشة الاسترداد.
- AD DS يحفظها في كائنات `msFVE-RecoveryInformation` تحت كائن الكمبيوتر؛ وعارض كلمات الاسترداد يضيف التبويب في ADUC.
- الفتح: `Unlock-BitLocker -RecoveryPassword` أو `manage-bde -unlock` بكلمة أو بملف BEK، أو DRA.
- `repair-bde` يستخرج البيانات من وحدة تالفة إلى وحدة أخرى بحجم مساوٍ أو أكبر، بمساعدة الـ Key package.
- بعد الاسترداد: معرفة السبب، وتدوير كلمة الاسترداد، واستئناف الحماية.

#### أسئلة مراجعة

1. Server يعرض شاشة استرداد BitLocker بعد تحديث UEFI. ما الإجراءات بالترتيب؟
   <details><summary>الإجابة</summary>استرداد كلمة الاسترداد المطابقة لمعرف المفتاح من AD DS وإدخالها، ثم بعد الإقلاع التأكد من عودة حماية TPM (وإعادة ربطه إن لزم)، ثم تدوير كلمة الاسترداد المستخدمة وحفظ الجديدة في AD DS، وفي المرات القادمة تعليق الحماية قبل التحديث.</details>
2. للجهاز ثلاث كلمات استرداد محفوظة في AD DS. كيف تختار الصحيحة؟
   <details><summary>الإجابة</summary>بمطابقة معرف المفتاح (Key ID) المعروض على شاشة الاسترداد أو في `manage-bde -protectors -get` مع معرف كلمة المرور في اسم كائن الاسترداد.</details>
3. وحدة مشفرة تالفة لا تُفتح حتى بكلمة الاسترداد. ما الأداة، وما شرط الوجهة؟
   <details><summary>الإجابة</summary>`repair-bde` مع كلمة الاسترداد أو مفتاح الاسترداد والـ Key package إن وجدت، والوجهة وحدة أخرى لا يقل حجمها عن حجم الوحدة التالفة وسيُمسح محتواها.</details>
4. لماذا يجب تدوير كلمة الاسترداد بعد استخدامها؟
   <details><summary>الإجابة</summary>لأنها أصبحت معروفة لمن قرأها أو أدخلها، ويمكن استخدامها لاحقاً لفتح الوحدة دون أي عامل آخر؛ التدوير يبطلها ويحفظ بديلاً جديداً.</details>
5. مؤسسة تريد مفتاحاً مركزياً واحداً يفتح كل وحدات البيانات المشفرة حتى لو ضاعت كلمات الاسترداد الفردية. ما الميزة؟
   <details><summary>الإجابة</summary>Data Recovery Agent (DRA): شهادة مؤسسية تُضاف بالـ Group Policy حامياً على الوحدات المشفرة، ويفتح حاملها (مع المفتاح الخاص) أي وحدة محمية بها.</details>

#### اللابات وبنك الأسئلة

- [Lab 05-05-02: AD Snapshots ونسخ GPO الاحتياطية والـ Backup المحمي بـ BitLocker واستعادته](../../../windows-server/05-security-and-troubleshooting/05-backup-and-disaster-recovery/labs/win-lab-05-05-02-ad-snapshots-gpo-and-bitlocker-recovery/README.md) — المستوى المتوسط.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/az-802/5.3.k.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html). الشرح بالإنجليزية في [وحدة 05-05](../../../windows-server/05-security-and-troubleshooting/05-backup-and-disaster-recovery/README.md)، والقسم [5.3.j](#topic-5.3.j)، واستكشاف أعطال التشفير في [الفصل 7](07-monitoring-troubleshooting.md).
- Labs إضافية لهذا الموضوع: [WIN 06-05-08](../../../windows-server/06-hybrid-and-azure/05-hybrid-storage-and-files/labs/win-lab-06-05-08-bitlocker-server-volumes/README.md) (أساسي)، [WIN 06-05-09](../../../windows-server/06-hybrid-and-azure/05-hybrid-storage-and-files/labs/win-lab-06-05-09-azure-vm-disk-encryption/README.md) (متوسط)، [WIN 06-05-10](../../../windows-server/06-hybrid-and-azure/05-hybrid-storage-and-files/labs/win-lab-06-05-10-encrypted-volume-recovery-hunt/README.md) (متقدم).
