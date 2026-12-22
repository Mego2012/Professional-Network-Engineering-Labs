## الفصل 2 — إدارة خوادم Windows Server وأحمالها في البيئة الهجينة (Manage Windows Server instances and workloads in a hybrid environment)

يجيب هذا الفصل عن سؤال عملي يواجهه كل مسؤول أنظمة اليوم: كيف أدير عشرات الخوادم الموزعة بين مركز البيانات المحلي وفروع الشركة وAzure، دون أن أجلس أمام كل خادم، ودون أن أفتح ثغرات أمنية في طريقي إليه؟ يبدأ الهدف الأول (2.1) بأدوات الإدارة عن بعد التي تعمل داخل الشبكة: مركز إدارة Windows (Windows Admin Center) محلياً وفي بوابة Azure، وجلسات PowerShell عن بعد مع حل مشكلة القفزة الثانية (Double hop) وتقييد الصلاحيات بـ JEA، ثم الوصول عبر SSH، وأخيراً سطح المكتب البعيد (Remote Desktop) بإعداداته الآمنة.

أما الهدف الثاني (2.2) فينقل الإدارة إلى مستوى Azure: نربط الخوادم المحلية بـ Azure Arc فتظهر كموارد في Azure، ثم نفرض عليها إعدادات قياسية بـ Azure Machine Configuration، وننشر عليها خدمات Azure عبر امتدادات الأجهزة الافتراضية (VM extensions)، وندير تحديثاتها بـ Azure Update Manager، ونؤتمت المهام المتكررة بكتيبات Azure Automation (Runbooks). الخيط الذي يربط الفصل كله هو مبدأ «أقل صلاحية ممكنة» (Least privilege) ومبدأ «اتصال صادر فقط حيث أمكن»، وستجد هذين المبدأين في أسئلة الامتحان أكثر مما تتوقع.

<a id="topic-2.1.a"></a>
### 2.1.a — نشر Windows Admin Center وإدارته محلياً وفي بوابة Azure (Deploy and manage Windows Admin Center on-premises and in the Azure portal)

#### الشرح

يقع هذا الموضوع تحت الهدف 2.1 «إعداد الإدارة عن بعد لخوادم Windows Server في بيئة هجينة». **مركز إدارة Windows (Windows Admin Center — WAC)** أداة إدارة تعمل من المتصفح، وتجمع في واجهة واحدة ما كان موزعاً على أدوات MMC الكثيرة وServer Manager: الخدمات، والأحداث، والتخزين، والشبكة، وHyper-V، والعناقيد (Clusters)، والتحديثات، والشهادات، وغيرها. وهي مجانية مع ترخيص Windows Server، ولا تحتاج وكيلاً (Agent) على الخوادم المُدارة، لأنها تتصل بها عبر **WinRM وPowerShell remoting** وأحياناً WMI/CIM. لذلك فكل خادم يرفض WinRM سيفشل الاتصال به من WAC أيضاً.

**البنية:** يتكون WAC من **بوابة (Gateway)** هي خدمة ويب تستقبل طلبات المتصفح عبر HTTPS، ثم تنفذ الأوامر على الخوادم الهدف عبر WinRM (المنفذ 5985 أو 5986). المتصفح المدعوم هو Microsoft Edge أو Google Chrome.

**أنماط النشر المحلي (On-premises):**

| النمط | أين يُثبت | الاستخدام |
|---|---|---|
| جهاز الإدارة المحلي (Local client / Desktop) | Windows 11 للمسؤول (الوثائق الحالية) | مسؤول واحد أو بيئة صغيرة؛ يعمل باسم المستخدم المسجل |
| بوابة على خادم (Gateway server) | Windows Server مخصص | فريق كامل يتصل عبر المتصفح من أي جهاز؛ الخيار المعتاد في المؤسسات |
| على الخادم المُدار نفسه (Managed server) | الخادم الذي سيُدار | خادم منفرد أو عنقود صغير |
| بوابة عالية الإتاحة (Failover cluster) | عنقود فشل بنودين أو أكثر | عندما يصبح WAC أداة حرجة لا يُقبل توقفها |

**تثبيت WAC على وحدة تحكم بالمجال (Domain controller) غير مدعوم (Not supported)** وفق وثائق Microsoft، والصحيح خادم عضو مخصص. وفي الإصدارات الحديثة (البوابة «المُحدَّثة» Modernized gateway المبنية على .NET وخادم الويب Kestrel، بدءاً من إصدار 2410) يعرض المثبّت نوعين من الإعداد: **Express** الذي يختار الوصول الشبكي والمنفذ تلقائياً حسب نظام التشغيل، و**Custom** الذي تحدد فيه المنفذ والشهادة واسم FQDN وتفعيل WinRM عبر HTTPS؛ ويمكن التثبيت صامتاً بخيارات مثل `/VERYSILENT` و`/HTTPSPortNumber` و`/CertificateThumbprint`. وقد اعتاد المسؤولون المنفذ 443 للبوابة على خادم و6516 للتثبيت على جهاز المسؤول (`https://localhost:6516`)، لكن المنفذ قابل للتغيير، فتحقق منه في إعداد التثبيت لا من الذاكرة. كما تفصل الإصدارات الأحدث بين **وضع الإدارة (Administration Mode)** للإدارة العامة و**وضع المحاكاة الافتراضية (Virtualization Mode)** لإدارة Hyper-V على نطاق واسع، ولا يجتمعان على الجهاز نفسه؛ وموضوعنا هنا وضع الإدارة. ما يهم في الامتحان هو المفهوم: البوابة تحتاج **شهادة TLS**؛ الشهادة ذاتية التوقيع (Self-signed) التي يولدها المثبّت صالحة 60 يوماً فقط وللتجربة، وفي الإنتاج تُستخدم شهادة لـ Server Authentication من جهة إصدار موثوقة (مثل AD CS الداخلية) مثبتة في مخزن `LocalMachine\My`، وإلا ظهر تحذير المتصفح ولم يعمل بعض الوظائف.

**المصادقة والتفويض على مستويين:**

1. **الوصول إلى البوابة:** يتحدد بمجموعتين: **مستخدمو البوابة (Gateway users)** و**مسؤولو البوابة (Gateway administrators)** الذين يغيرون إعدادات الوصول والمصادقة في WAC نفسه؛ والمسؤولون المحليون على جهاز البوابة مسؤولو بوابة دائماً ولا يمكن إزالتهم. وإن لم تُحدد أي مجموعة في قائمة المستخدمين فكل من يصل إلى عنوان البوابة يُقبل، فقيّدها بمجموعات أمان. والوصول إلى البوابة لا يعني صلاحية على الخوادم المُدارة. وتدعم البوابة مصادقة Windows (Active Directory أو المجموعات المحلية)، أو **مصادقة Microsoft Entra ID** كطبقة **إضافية** (يبقى حساب Windows مطلوباً) لتستفيد من المصادقة متعددة العوامل (MFA) والوصول المشروط (Conditional Access). ويمكن أيضاً اشتراط **البطاقات الذكية** بإضافة مجموعة أمان خاصة بها، فيُشترط أن يكون المستخدم عضواً في مجموعة أمان مسموحة **و**في مجموعة البطاقات الذكية معاً.
2. **الوصول إلى الخادم الهدف:** يستخدم WAC هوية المستخدم نفسها عبر Kerberos، أو بيانات اعتماد يدخلها المستخدم في «Manage as». ولأن البوابة وسيط بين المتصفح والخادم الهدف، تظهر هنا **مشكلة القفزة الثانية**: البوابة لا تستطيع تمرير بطاقة Kerberos الخاصة بك إلى الهدف إلا إذا سُمح لها بالتفويض. الحل الموصى به هو **التفويض المقيد المبني على المورد (Resource-based Kerberos constrained delegation — RBCD)** على حساب كمبيوتر كل خادم هدف، بحيث يقبل التفويض من حساب كمبيوتر البوابة. عندها تحصل على **تسجيل دخول موحد (Single sign-on)** دون إدخال كلمة المرور لكل خادم.

**التحكم بالوصول المبني على الأدوار (RBAC) على الخوادم المُدارة:** يستطيع WAC أن يطبق على كل خادم ثلاثة أدوار جاهزة تعتمد داخلياً على **JEA**: «Windows Admin Center Administrators» و«Windows Admin Center Hyper-V Administrators» و«Windows Admin Center Readers». بعد تفعيلها من إعدادات الخادم في WAC (تنشئ نقطة نهاية JEA باسم `Microsoft.Sme.PowerShell` وثلاث مجموعات محلية بأسماء الأدوار، وقد يستغرق التطبيق حتى 10 دقائق ويعيد تشغيل WinRM فيقطع الجلسات مؤقتاً)، يدخل المستخدم بهويته غير الإدارية وينفذ فقط ما يسمح به الدور، والعمليات تُسجّل. هذا مهم لأن الوضع الافتراضي يتطلب أن يكون المستخدم مسؤولاً محلياً على الخادم الهدف. انتبه: هذه الأدوار لا تدعم إدارة العناقيد (Cluster management).

**الإضافات (Extensions):** تُثبت من صفحة الإعدادات «Extensions» من خلال موجز (Feed) رسمي أو موجز داخلي (مشاركة ملفات) للبيئات المعزولة. بعض الإضافات من Microsoft وبعضها من مصنعي الخوادم.

**WAC في بوابة Azure:** هنا لا تثبت بوابة بنفسك؛ بل يُثبت WAC **كامتداد (Extension)** على الجهاز نفسه، وتفتحه من صفحة المورد في بوابة Azure. ويعمل مع نوعين من الأجهزة:

| | الأجهزة الافتراضية في Azure (Azure VMs) | الخوادم الممكّنة بـ Azure Arc |
|---|---|---|
| كيف يصل المتصفح | اتصال مباشر إلى منفذ WAC على الجهاز (افتراضياً 6516): الأفضل عبر **عنوان IP خاص** من جهاز يصل إلى الشبكة الافتراضية (VPN مثلاً) فلا تلزم قاعدة وارد عامة، أو عبر عنوان عام مع قاعدة NSG واردة مقيدة بعناوين المسؤولين | عبر خدمة الاتصال الهجين في Arc (موفر `Microsoft.HybridConnectivity` ووكيل عكسي صادر)، **دون فتح أي منفذ وارد** على الخادم |
| المتطلبات | Windows Server 2016 أو أحدث (أو Windows 10/11)، وذاكرة 3 GiB على الأقل، واتصال صادر HTTPS إلى وسمي الخدمة `WindowsAdminCenter` و`AzureActiveDirectory` | Windows Server 2016 أو أحدث، و3 GB ذاكرة على الأقل، ووكيل Connected Machine بالإصدار 1.13 أو أحدث، واتصال صادر HTTPS إلى نقاط نهاية WAC (`*.service.waconazure.com` أو وسم `WindowsAdminCenter`) و`pas.windows.net` و`*.servicebus.windows.net` |
| الصلاحية المطلوبة | للتثبيت: Owner أو Contributor؛ للاتصال: **Reader** مع **Windows Admin Center Administrator Login** على المورد | للتثبيت: Owner أو Contributor أو Windows Admin Center Administrator Login؛ للاتصال: Reader مع **Windows Admin Center Administrator Login** |

تحذير من الوثائق: إن كان على خادم Arc تثبيت WAC يدوي تستخدمه بوابةً لإدارة خوادم أخرى، فتفعيل WAC من بوابة Azure **يستبدله** ويفقدك إدارة الخوادم الأخرى منه. ودور Windows Admin Center Administrator Login يُسند على نطاق الاشتراك أو مجموعة الموارد أو المورد، لا على مجموعة الإدارة (Management group).

الفكرة الأمنية المهمة: لا يعتمد WAC في Azure على كلمات مرور محلية، بل على **دور Azure RBAC**؛ صلاحية إدارة المورد في Azure (مثل Contributor) شيء، وصلاحية الدخول الإداري إلى نظام التشغيل عبر WAC شيء آخر يُمنح عمداً بهذا الدور المنفصل. تفاصيل المتطلبات (الذاكرة الدنيا، المناطق المدعومة، إصدار الوكيل) تتغير مع الوقت، فارجع إلى صفحة المتطلبات الحالية قبل النشر.

#### مثال عملي

السيناريو: بوابة WAC على الخادم `WAC01.corp.example.com` تدير خادمين `SRV01` و`SRV02`، ونريد تسجيل دخول موحداً، وإتاحة WAC لخادم Arc اسمه `BR-FS01` في بوابة Azure.

**1) تفعيل التفويض المقيد المبني على المورد لكل خادم هدف** (على جهاز فيه وحدة ActiveDirectory):

```powershell
$gateway = Get-ADComputer -Identity 'WAC01'
foreach ($target in 'SRV01','SRV02') {
    Set-ADComputer -Identity $target -PrincipalsAllowedToDelegateToAccount $gateway
}
Get-ADComputer -Identity 'SRV01' -Properties PrincipalsAllowedToDelegateToAccount |
    Select-Object Name, PrincipalsAllowedToDelegateToAccount
```

مخرجات تمثيلية:

```text
Name  PrincipalsAllowedToDelegateToAccount
----  ------------------------------------
SRV01 {CN=WAC01,CN=Computers,DC=corp,DC=example,DC=com}
```

ملاحظة: `-PrincipalsAllowedToDelegateToAccount` **يستبدل** القائمة ولا يضيف إليها؛ إن كان للخادم بوابتان فمرر الحسابين معاً.

**2) التأكد من أن الخادم الهدف يقبل WinRM من البوابة:**

```powershell
Invoke-Command -ComputerName WAC01 -ScriptBlock { Test-WSMan -ComputerName SRV01 -Authentication Kerberos }
```

**3) RBAC على SRV01:** من WAC افتح `SRV01` ثم **Settings > Role-based access control** ثم **Apply**. سيُنشئ WAC نقطة نهاية JEA ومجموعات محلية للأدوار الثلاثة، فتضيف مثلاً مجموعة `CORP\GG-WAC-Readers` إلى «Windows Admin Center Readers».

**4) WAC في بوابة Azure لخادم Arc:** في بوابة Azure: **Azure Arc > Machines > BR-FS01 > Settings > Windows Admin Center > Install**، ثم بعد اكتمال تثبيت الامتداد اضغط **Connect**. ومنح الدور يتم بـ Azure CLI:

```bash
az role assignment create \
  --assignee "helpdesk-lead@corp.example.com" \
  --role "Windows Admin Center Administrator Login" \
  --scope "/subscriptions/<subscription-id>/resourceGroups/rg-arc-branch/providers/Microsoft.HybridCompute/machines/BR-FS01"
```

```mermaid
flowchart LR
    A["متصفح المسؤول<br/>Edge / Chrome"] -- "HTTPS" --> G["بوابة WAC01<br/>شهادة TLS موثوقة"]
    G -- "WinRM 5985/5986<br/>Kerberos + RBCD" --> S1["SRV01"]
    G -- "WinRM" --> S2["SRV02"]
    A -- "HTTPS إلى portal.azure.com<br/>دور Windows Admin Center Administrator Login" --> P["بوابة Azure"]
    P -- "اتصال هجين عبر Arc<br/>دون منفذ وارد" --> R["BR-FS01<br/>امتداد WAC"]
```

#### الأخطاء الشائعة

- **تثبيت البوابة بشهادة ذاتية التوقيع في الإنتاج**، فيرى المستخدمون تحذيراً دائماً، ويتعلمون تجاهل تحذيرات الشهادات، وهذا أخطر من التحذير نفسه.
- **نسيان RBCD** ثم الاستغراب من طلب كلمة المرور عند فتح كل خادم، أو فشل وظائف تحتاج الوصول إلى خادم ثالث.
- **تمرير حساب بوابة واحد في `PrincipalsAllowedToDelegateToAccount`** على خادم كان يقبل بوابة أخرى، فتنقطع البوابة الأولى لأن القائمة استُبدلت.
- **منح مستخدمي الدعم صلاحية مسؤول محلي** بدلاً من استخدام أدوار RBAC الجاهزة في WAC.
- **فتح المنفذ 6516 لجهاز Azure على الإنترنت كله** بدلاً من تقييده بنطاق عناوين المسؤولين، أو بدلاً من استخدام خادم Arc الذي لا يحتاج منفذاً وارداً أصلاً.
- **الخلط بين دور Azure ودور WAC المحلي:** دور Azure «Windows Admin Center Administrator Login» يسمح بالاتصال من البوابة، بينما أدوار RBAC داخل الخادم تحدد ما يُسمح بتنفيذه.

#### استكشاف الأعطال

1. **«You can't connect to this server»:** اختبر من البوابة `Test-WSMan -ComputerName SRV01`، وتحقق من قاعدة الجدار الناري «Windows Remote Management (HTTP-In)» على الهدف، ومن أن خدمة WinRM تعمل.
2. **طلب بيانات الاعتماد المتكرر:** تحقق من `PrincipalsAllowedToDelegateToAccount` على الهدف، ثم امسح ذاكرة بطاقات Kerberos على البوابة لأن الرفض السابق قد يبقى مخزناً لفترة: `klist purge -li 0x3e7` على البوابة (جلسة حساب النظام).
3. **تحذير الشهادة:** افحص الشهادة المربوطة بالبوابة وتاريخ انتهائها، وتأكد أن اسم الشهادة (SAN) يطابق الاسم الذي يكتبه المستخدمون.
4. **WAC في Azure لا يفتح لجهاز Azure:** راجع قاعدة NSG للمنفذ، وأن الامتداد في حالة «Provisioning succeeded»، وأن المستخدم لديه الدور على الجهاز نفسه.
5. **WAC في Azure لا يفتح لخادم Arc:** نفّذ على الخادم `azcmagent show` للتأكد من أن الحالة «Connected»، و`azcmagent check` لاختبار نقاط النهاية الصادرة، و`azcmagent config list` للتأكد من أن منفذ WAC مدرج في `incomingconnections.ports` (وإلا أضفه بـ `azcmagent config set incomingconnections.ports <port>`)، وتأكد أن إصدار الوكيل يدعم الميزة (الإصداران 1.35 و1.36 كانا يكسران الاتصال وأُصلحا في 1.37).

#### نقاط مهمة للامتحان

- WAC لا يحتاج وكيلاً على الخوادم المُدارة؛ يعتمد على WinRM/PowerShell remoting، فمشكلات WinRM هي مشكلات WAC.
- لتسجيل الدخول الموحد عبر البوابة استخدم **RBCD**: `Set-ADComputer <target> -PrincipalsAllowedToDelegateToAccount <gateway>`.
- البوابة لها مجموعتا وصول: **Gateway users** و**Gateway administrators**، وتدعم مصادقة Microsoft Entra ID لإضافة MFA.
- أدوار RBAC الثلاثة على الخوادم المُدارة (Administrators وHyper-V Administrators وReaders) مبنية على **JEA**.
- WAC في بوابة Azure يُثبت **كامتداد** (`Microsoft.AdminCenter/AdminCenter`)، ويتطلب الاتصال دوري **Reader** و**Windows Admin Center Administrator Login** على المورد؛ Owner/Contributor وحدهما لا يمنحان الدخول إلى نظام التشغيل.
- تثبيت WAC على وحدة تحكم بالمجال **غير مدعوم**.
- خوادم Arc لا تحتاج منفذاً وارداً لـ WAC في Azure، أما أجهزة Azure فتحتاج الوصول إلى منفذ WAC (افتراضياً 6516).

#### أسئلة مراجعة

1. ثبّت فريقك بوابة WAC على `WAC01`، وكلما فتح مسؤول خادماً طُلبت منه كلمة المرور مرة أخرى. ما الإعداد الناقص؟
   <details><summary>الإجابة</summary>التفويض المقيد المبني على المورد: يجب أن يسمح حساب كمبيوتر كل خادم هدف بالتفويض من حساب كمبيوتر WAC01 عبر `Set-ADComputer -PrincipalsAllowedToDelegateToAccount`. بدونه لا تستطيع البوابة استخدام هوية Kerberos للمستخدم في القفزة إلى الخادم الهدف.</details>
2. تريد أن يرى موظفو الدعم الفني حالة الخدمات والأحداث على خوادم الملفات من WAC دون أن يكونوا مسؤولين محليين. ما الحل؟
   <details><summary>الإجابة</summary>تفعيل RBAC في WAC على تلك الخوادم وإضافة مجموعتهم إلى دور «Windows Admin Center Readers». الدور يعمل عبر JEA فيدخلون بهوياتهم دون صلاحيات إدارية كاملة.</details>
3. خادم فرع متصل بـ Azure Arc خلف جدار ناري لا يسمح بأي اتصال وارد. هل يمكن إدارته بـ WAC من بوابة Azure؟
   <details><summary>الإجابة</summary>نعم. خوادم Arc تستخدم اتصالاً صادراً عبر خدمة الاتصال الهجين، فلا يلزم فتح منفذ وارد. يكفي تثبيت امتداد WAC، ووجود وكيل Arc متصل، ومنح المستخدم دور Windows Admin Center Administrator Login.</details>
4. مسؤول يملك دور Contributor على جهاز Azure، لكنه لا يستطيع الاتصال بـ WAC من البوابة. ما السبب المرجح؟
   <details><summary>الإجابة</summary>ينقصه دور «Windows Admin Center Administrator Login» على المورد (مع Reader)، وهو الدور الذي يسمح بالاتصال الإداري عبر WAC في Azure. صلاحية إدارة المورد في Azure لا تعني صلاحية الدخول إلى نظام التشغيل.</details>
5. لماذا لا تُثبَّت بوابة WAC على وحدة تحكم بالمجال؟
   <details><summary>الإجابة</summary>لأن Microsoft تنص على أن هذا التكوين غير مدعوم أصلاً، ولأن البوابة خدمة ويب يتصل بها كثيرون، وتجميعها مع أخطر خادم في المجال يوسع سطح الهجوم على وحدة التحكم. الصحيح خادم عضو مخصص، أو عنقود للبوابة عند الحاجة إلى إتاحة عالية.</details>

#### اللابات وبنك الأسئلة

- [لاب 01-01: نشر Server Core وخط الأساس والإدارة عن بعد](../../../windows-server/01-fundamentals/01-installation-and-deployment/labs/win-lab-01-01-server-core-deployment/README.md) — المستوى الأساسي.
- [لاب 01-01-02: الصورة الذهبية والنشر غير المراقب وإدارة الخوادم في WAC](../../../windows-server/01-fundamentals/01-installation-and-deployment/labs/win-lab-01-01-02-golden-image-unattend/README.md) — المستوى المتوسط.
- لا يوجد في المستودع حالياً لاب لـ WAC في بوابة Azure، ولا بنك أسئلة لهذا الموضوع.
- [وحدة 01-01: التثبيت والنشر](../../../windows-server/01-fundamentals/01-installation-and-deployment/README.md) للشرح بالإنجليزية.
- القسم [2.1.b](#topic-2.1.b) يشرح القفزة الثانية وJEA بالتفصيل.

<a id="topic-2.1.b"></a>
### 2.1.b — الإدارة عن بعد بـ PowerShell مع القفزة الثانية وJEA (Configure remote management by using PowerShell, including double-hop and Just Enough Administration (JEA))

#### الشرح

ضمن الهدف 2.1، تُعد **جلسات PowerShell عن بعد (PowerShell remoting)** الأساس الذي تقوم عليه أغلب أدوات الإدارة: Server Manager وWAC وكثير من السكربتات. وتعمل في Windows فوق بروتوكول **WS-Management** الذي تنفذه خدمة **WinRM**.

**التفعيل والمنافذ:** على Windows Server يكون remoting مفعلاً افتراضياً منذ Windows Server 2012 للشبكات من نوع Domain وPrivate. والأمر `Enable-PSRemoting -Force` يشغل خدمة WinRM، وينشئ المستمع (Listener) على **HTTP 5985**، ويسجل نقاط النهاية (Session configurations)، ويفتح قاعدة الجدار الناري. أما **HTTPS 5986** فيحتاج مستمعاً منفصلاً مرتبطاً بشهادة. ورغم أن 5985 «HTTP»، فالمحتوى مشفر برسائل Kerberos أو NTLM بعد المصادقة. وفي PowerShell 7 ينشئ `Enable-PSRemoting` نقطة نهاية باسم مثل `PowerShell.7` إلى جانب نقطة نهاية Windows PowerShell 5.1 المسماة `Microsoft.PowerShell`.

**أنماط الاستخدام:**

| النمط | الأمر | متى |
|---|---|---|
| تفاعلي واحد لواحد | `Enter-PSSession -ComputerName SRV01` | فحص سريع على خادم واحد |
| واحد إلى كثير | `Invoke-Command -ComputerName SRV01,SRV02 -ScriptBlock {...}` | تنفيذ متوازٍ (الحد الافتراضي 32 اتصالاً متزامناً عبر `-ThrottleLimit`) |
| جلسة دائمة | `New-PSSession` ثم `Invoke-Command -Session` | الحفاظ على الحالة بين أوامر متتالية |
| عبر SSH | `Enter-PSSession -HostName srv01 -UserName ...` | PowerShell 7، وأجهزة Linux أو خارج المجال (انظر 2.1.c) |

**المصادقة:** داخل المجال تُستخدم **Kerberos** تلقائياً عند الاتصال بالاسم (لا بعنوان IP). أما مع عنوان IP أو جهاز في مجموعة عمل (Workgroup) فتُستخدم **NTLM**، ويجب إضافة الهدف إلى قائمة **TrustedHosts** في العميل، أو الأفضل استخدام HTTPS. وTrustedHosts لا يمنح ثقة أمنية حقيقية؛ هو فقط إقرار منك بأنك تقبل الاتصال دون التحقق المتبادل من هوية الخادم.

**مشكلة القفزة الثانية (Double hop / Second hop):** تتصل من جهاز الإدارة `MGMT01` إلى `SRV01` (القفزة الأولى)، ثم تطلب داخل الجلسة موردًا على خادم ثالث مثل `\\FS01\Share` (القفزة الثانية). تفشل العملية برسالة «Access is denied»، لأن SRV01 حصل على بطاقة خدمة Kerberos تخصه، لكنه لا يملك بيانات اعتماد قابلة للتمرير باسمك إلى FS01. الحلول مرتبة هنا تقريباً من الأكثر أماناً إلى الأقل (وثيقة Microsoft ترتبها بمعيار مختلف يوازن السهولة والأمان، فتضع CredSSP أولاً لسهولته مع التحذير من خطره):

| الحل | الفكرة | ملاحظات |
|---|---|---|
| تجنب القفزة | نفّذ الأمر مباشرة على FS01 | أبسط حل وأكثرها أماناً |
| **RBCD** (Resource-based Kerberos constrained delegation) | حساب FS01 يقبل التفويض من حساب SRV01: `Set-ADComputer FS01 -PrincipalsAllowedToDelegateToAccount (Get-ADComputer SRV01)` | لا يحتاج Domain Admin (يكفي حق الكتابة على كائن الهدف)، ويعمل عبر المجالات والغابات، لكنه **لا يدعم WinRM كخدمة في القفزة الثانية** |
| Kerberos constrained delegation التقليدي | يُحدد على SRV01 قائمة خدمات FS01 المسموح التفويض إليها | يحتاج صلاحية مسؤول مجال، ومحصور في مجال واحد، ولا يدعم WinRM في القفزة الثانية أيضاً |
| تمرير بيانات اعتماد صراحة | `Invoke-Command -ScriptBlock { ... -Credential $using:cred }` | يعمل دائماً، لكن السكربت يتعامل مع بيانات الاعتماد |
| JEA بهوية gMSA | تعمل الجلسة بحساب خدمة مُدار له هوية شبكية | انظر أدناه |
| `RunAsCredential` على نقطة نهاية في SRV01 | الجلسة تعمل بحساب مخزن على الوسيط | يحتاج صيانة كلمة مرور ذلك الحساب |
| **CredSSP** | يرسل كلمة المرور نفسها إلى SRV01 فيستخدمها | أخطر الحلول: لو اختُرق SRV01 سُرقت بياناتك؛ ولا يعمل مع أعضاء Protected Users |

أما التفويض غير المقيد (Unconstrained delegation) فلا يتحكم أين تُستخدم البطاقة المفوضة، وMicrosoft لا توصي به إلا للاختبار. ولا يعمل أي نوع من تفويض Kerberos مع الحسابات المعلّمة بـ «Account is sensitive and cannot be delegated».

بعد ضبط RBCD قد يستمر الرفض حتى 15 دقيقة، لأن مركز توزيع المفاتيح يخزن نتيجة الرفض السابقة؛ يمكن تسريع ذلك بمسح بطاقات حساب النظام على الخادم الوسيط: `klist purge -li 0x3e7`.

**الإدارة بأقل صلاحية — Just Enough Administration (JEA):** JEA نقطة نهاية remoting مقيدة. يتصل المستخدم بحسابه العادي (غير الإداري)، فلا يرى إلا الأوامر المسموح بها، وتُنفذ هذه الأوامر بهوية مؤقتة ذات صلاحية. مكوناته:

- **ملف قدرات الدور (Role capability, `.psrc`):** يُنشأ بـ `New-PSRoleCapabilityFile`، ويحدد `VisibleCmdlets` و`VisibleFunctions` و`VisibleExternalCommands`، ويمكن تقييد قيم المعاملات بـ `ValidateSet` أو `ValidatePattern`. يجب أن يوضع داخل مجلد اسمه **`RoleCapabilities`** في وحدة (Module) موجودة في `$env:PSModulePath`، واسم الدور هو اسم الملف دون امتداد.
- **ملف تكوين الجلسة (Session configuration, `.pssc`):** يُنشأ بـ `New-PSSessionConfigurationFile`، وفيه `SessionType RestrictedRemoteServer` (يضبط لغة الجلسة على `NoLanguage` ويُظهر أوامر أساسية قليلة فقط)، و`RoleDefinitions` التي تربط مجموعة أمان بدور، و`RunAsVirtualAccount` أو `GroupManagedServiceAccount`، و`TranscriptDirectory` لتسجيل كل جلسة.
- **التسجيل:** `Register-PSSessionConfiguration -Name <اسم> -Path <ملف.pssc>`، ويعيد تشغيل WinRM.

**الحساب الافتراضي (Virtual account)** مؤقت ويكون عضواً في مجموعة المسؤولين المحليين على الخادم العضو، أما على وحدة التحكم بالمجال فيكون بصلاحيات مسؤول مجال، فاحذر. ولا يملك الحساب الافتراضي هوية شبكية خاصة به (يظهر على الشبكة كحساب كمبيوتر الخادم). فإذا احتاجت أوامر JEA الوصول إلى موارد شبكية، استخدم **gMSA**. وأخطر ما يمكن كشفه عبر JEA دون قيود: `Invoke-Expression`، و`Start-Process`، و`Add-LocalGroupMember`، و`New-Service`، أو `cmd.exe` و`powershell.exe` كأوامر خارجية؛ أيٌّ منها يتيح الهروب إلى صلاحيات الحساب الافتراضي كاملة.

#### مثال عملي

نقطة JEA باسم `HelpDesk` على `SRV01` تسمح لمجموعة `CORP\GG-SRV-Helpdesk` بقراءة الخدمات وإعادة تشغيل خدمتين فقط:

```powershell
# على SRV01 — إنشاء وحدة الدور
$mod = 'C:\Program Files\WindowsPowerShell\Modules\CorpJEA'
New-Item -Path "$mod\RoleCapabilities" -ItemType Directory -Force | Out-Null
New-ModuleManifest -Path "$mod\CorpJEA.psd1"
New-PSRoleCapabilityFile -Path "$mod\RoleCapabilities\HelpDeskOperator.psrc" `
    -VisibleCmdlets 'Get-Service',
        @{ Name = 'Restart-Service'; Parameters = @{ Name = 'Name'; ValidateSet = 'Spooler','W32Time' } }

# ملف تكوين الجلسة
New-PSSessionConfigurationFile -Path 'C:\JEA\HelpDesk.pssc' `
    -SessionType RestrictedRemoteServer -RunAsVirtualAccount `
    -TranscriptDirectory 'C:\ProgramData\JEA\Transcripts' `
    -RoleDefinitions @{ 'CORP\GG-SRV-Helpdesk' = @{ RoleCapabilities = 'HelpDeskOperator' } }
Test-PSSessionConfigurationFile -Path 'C:\JEA\HelpDesk.pssc'
Register-PSSessionConfiguration -Name 'HelpDesk' -Path 'C:\JEA\HelpDesk.pssc' -Force

# التحقق: ما الأوامر التي سيراها مستخدم معين؟
Get-PSSessionCapability -ConfigurationName 'HelpDesk' -Username 'CORP\helpdesk1'
```

من جهاز موظف الدعم:

```powershell
Enter-PSSession -ComputerName SRV01 -ConfigurationName HelpDesk
[SRV01]: PS> Restart-Service -Name Spooler        # مسموح
[SRV01]: PS> Restart-Service -Name WinRM          # مرفوض
```

مخرجات تمثيلية للأمر المرفوض:

```text
Cannot validate argument on parameter 'Name'. The argument "WinRM" does not belong to the set "Spooler,W32Time" ...
```

وحل القفزة الثانية لسكربت يعمل على SRV01 ويقرأ مشاركة على FS01:

```powershell
Set-ADComputer -Identity FS01 -PrincipalsAllowedToDelegateToAccount (Get-ADComputer SRV01)
Invoke-Command -ComputerName SRV01 -ScriptBlock { klist purge -li 0x3e7 }
Invoke-Command -ComputerName SRV01 -ScriptBlock { Get-ChildItem \\FS01\Share }
```

```mermaid
sequenceDiagram
    participant M as MGMT01 (المسؤول)
    participant S as SRV01 (القفزة الأولى)
    participant F as FS01 (القفزة الثانية)
    M->>S: Invoke-Command (Kerberos — بطاقة خدمة لـ SRV01)
    S->>F: طلب SMB باسم المستخدم
    alt دون تفويض
        F-->>S: Access is denied
    else RBCD: FS01 يقبل التفويض من SRV01
        S->>F: بطاقة S4U2Proxy باسم المستخدم
        F-->>S: قائمة الملفات
    end
```

#### الأخطاء الشائعة

- **الاتصال بعنوان IP داخل المجال** ثم التفاجؤ بالخطأ الذي يطلب HTTPS أو TrustedHosts؛ لأن Kerberos يحتاج اسم الخادم.
- **وضع `*` في TrustedHosts** على كل الأجهزة، فيُلغى التحقق من هوية الخوادم تماماً.
- **تفعيل CredSSP كحل أول للقفزة الثانية**، مع أنه يكشف كلمة مرور المسؤول للخادم الوسيط.
- **توقع أن RBCD يحل القفزة الثانية إلى WinRM** (مثلاً `Invoke-Command` متداخل)؛ هو يحلها لـ SMB وخدمات أخرى، لا لـ WinRM.
- **وضع ملف `.psrc` خارج مجلد `RoleCapabilities`** أو في وحدة غير موجودة في `PSModulePath`، فتفشل الجلسة بعدم العثور على الدور.
- **كشف أوامر خطيرة في JEA دون قيود معاملات**، أو تشغيل JEA بحساب افتراضي على وحدة تحكم بالمجال دون إدراك أن صلاحياته فيها واسعة جداً.

#### استكشاف الأعطال

1. `Test-WSMan -ComputerName SRV01` يتحقق من وصول المستمع؛ ثم `Test-NetConnection SRV01 -Port 5985`.
2. على الهدف: `Get-Item WSMan:\localhost\Listener\*` للمستمعات، و`Get-PSSessionConfiguration` لنقاط النهاية المسجلة وصلاحياتها.
3. القفزة الثانية: `klist` داخل الجلسة يكشف البطاقات المتاحة، و`Get-ADComputer FS01 -Properties PrincipalsAllowedToDelegateToAccount` يكشف إعداد RBCD.
4. JEA: `Get-PSSessionCapability -ConfigurationName HelpDesk -Username CORP\user` يعرض ما سيراه المستخدم فعلاً، وملفات `TranscriptDirectory` تعرض ما فعله.
5. السجلات: `Microsoft-Windows-WinRM/Operational` للاتصال، و`Microsoft-Windows-PowerShell/Operational` (الحدث 4104 لـ Script block logging).

#### نقاط مهمة للامتحان

- WinRM: HTTP على **5985** وHTTPS على **5986**؛ Kerberos يحتاج الاسم، وNTLM مع IP أو Workgroup يحتاج TrustedHosts أو HTTPS.
- القفزة الثانية: الحل الموصى به **RBCD** عبر `PrincipalsAllowedToDelegateToAccount` على **المورد الهدف**، وCredSSP آخر الحلول.
- RBCD لا يحتاج صلاحية مسؤول مجال ويعمل عبر الغابات، لكنه لا يدعم WinRM في القفزة الثانية.
- JEA: ملف `.psrc` داخل مجلد `RoleCapabilities` + ملف `.pssc` بـ `SessionType RestrictedRemoteServer` + `Register-PSSessionConfiguration`.
- الحساب الافتراضي في JEA مسؤول محلي وليس له هوية شبكية؛ للوصول الشبكي استخدم gMSA.
- `Get-PSSessionCapability` يتحقق من الأوامر المتاحة لمستخدم بعينه.

#### أسئلة مراجعة

1. سكربت يعمل بـ `Invoke-Command` على `SRV01` وينسخ ملفات من `\\FS01\Backup` ويفشل بـ «Access is denied»، مع أن المستخدم يملك الصلاحية على المشاركة. ما السبب وما الحل الأفضل؟
   <details><summary>الإجابة</summary>هذه مشكلة القفزة الثانية. الحل الأفضل RBCD: `Set-ADComputer FS01 -PrincipalsAllowedToDelegateToAccount (Get-ADComputer SRV01)`، ثم مسح بطاقات SRV01 أو الانتظار حتى تنتهي ذاكرة الرفض. CredSSP يعمل أيضاً لكنه يكشف بيانات الاعتماد.</details>
2. أنشأت نقطة JEA ولكن المستخدم يحصل على خطأ بأن الدور غير موجود. الملف `HelpDeskOperator.psrc` موجود في `C:\JEA`. ما الخطأ؟
   <details><summary>الإجابة</summary>ملف قدرات الدور يجب أن يكون داخل مجلد `RoleCapabilities` ضمن وحدة موجودة في `$env:PSModulePath`، مثل `C:\Program Files\WindowsPowerShell\Modules\CorpJEA\RoleCapabilities\`.</details>
3. نقطة JEA تعمل بـ `RunAsVirtualAccount`، وأحد أوامرها يقرأ ملفاً من مشاركة على خادم آخر فيفشل. كيف تعالج ذلك دون CredSSP؟
   <details><summary>الإجابة</summary>استبدل الحساب الافتراضي بحساب gMSA عبر `GroupManagedServiceAccount` في ملف `.pssc`، وامنح الـ gMSA الصلاحية على المشاركة؛ الحساب الافتراضي ليست له هوية شبكية خاصة.</details>
4. لماذا يُعد كشف `Start-Process` في ملف `.psrc` دون قيود خطراً؟
   <details><summary>الإجابة</summary>لأن المستخدم يستطيع تشغيل أي برنامج (مثل `powershell.exe`) بهوية الحساب الافتراضي الذي هو مسؤول محلي، فيهرب من القيود ويحصل على صلاحيات كاملة.</details>
5. مسؤول يتصل بـ `Enter-PSSession -ComputerName 10.20.1.15` من جهاز في المجال إلى خادم في المجال نفسه فيفشل. ما السبب وما الحلان؟
   <details><summary>الإجابة</summary>الاتصال بعنوان IP يمنع Kerberos فيُستخدم NTLM، وهو غير مسموح إلا مع TrustedHosts أو HTTPS. الحل الأفضل الاتصال باسم الخادم، أو بديلاً إعداد مستمع HTTPS على 5986.</details>

#### اللابات وبنك الأسئلة

- [لاب 01-02: PowerShell Remoting ونقطة JEA للدعم الفني وتسجيل التدقيق](../../../windows-server/01-fundamentals/02-powershell-administration/labs/win-lab-01-02-powershell-remoting-jea/README.md) — المستوى الأساسي.
- [لاب 05-02: SPN وklist والتفويض المقيد المبني على المورد وProtected Users](../../../windows-server/05-security-and-troubleshooting/02-authentication-and-kerberos/labs/win-lab-05-02-kerberos-spn-and-delegation/README.md) — المستوى الأساسي.
- [لاب 01-01: نشر Server Core والإدارة عن بعد](../../../windows-server/01-fundamentals/01-installation-and-deployment/labs/win-lab-01-01-server-core-deployment/README.md) — المستوى الأساسي.
- [لاب 01-02-02: وحدة جرد CIM والتقارير ومهمة مجدولة بـ gMSA](../../../windows-server/01-fundamentals/02-powershell-administration/labs/win-lab-01-02-02-cim-inventory-reporting/README.md) — المستوى المتوسط.
- [لاب 01-01-02: الصورة الذهبية والنشر غير المراقب](../../../windows-server/01-fundamentals/01-installation-and-deployment/labs/win-lab-01-01-02-golden-image-unattend/README.md) — المستوى المتوسط.
- [لاب 01-02-03: استكشاف أعطال أمان Remoting — القفزة الثانية وSPN والرجوع إلى NTLM وهوية JEA الشبكية](../../../windows-server/01-fundamentals/02-powershell-administration/labs/win-lab-01-02-03-remoting-security-troubleshooting/README.md) — المستوى المتقدم.
- [لاب 01-01-03: التعافي من أعطال النشر وثقة WinRM HTTPS](../../../windows-server/01-fundamentals/01-installation-and-deployment/labs/win-lab-01-01-03-deployment-fault-recovery/README.md) — المستوى المتقدم.
- لا يوجد بنك أسئلة لهذا الموضوع بعد.
- [وحدة 01-02: إدارة PowerShell](../../../windows-server/01-fundamentals/02-powershell-administration/README.md) للشرح بالإنجليزية.

<a id="topic-2.1.c"></a>
### 2.1.c — إعداد Secure Shell (SSH) للإدارة عن بعد وإدارته (Configure and manage remote Secure Shell (SSH))

#### الشرح

ما زلنا في الهدف 2.1. **SSH (Secure Shell)** بروتوكول وصول آمن يعمل افتراضياً على **TCP 22**، وهو لغة الإدارة المشتركة بين Windows وLinux وأجهزة الشبكة. يضم Windows Server تنفيذ Microsoft لمشروع **OpenSSH** (المعروف باسم Win32-OpenSSH)، ويتكون من:

- **عميل OpenSSH:** الأوامر `ssh` و`scp` و`sftp` و`ssh-keygen` و`ssh-add`، ومثبت افتراضياً في الإصدارات الحديثة.
- **خادم OpenSSH:** خدمة **`sshd`**، وخدمة مساعدة اختيارية **`ssh-agent`** لحفظ المفاتيح الخاصة للمستخدم في جلسته.

**التثبيت حسب الإصدار:** في Windows Server 2019 و2022 يُثبت خادم OpenSSH كـ **قدرة اختيارية (Windows capability)** باسم `OpenSSH.Server~~~~0.0.1.0` عبر `Add-WindowsCapability`، أو من **Settings > System > Optional features**. أما في **Windows Server 2025** فخادم OpenSSH **مثبت افتراضياً**، لكن الخدمة `sshd` لا تعمل حتى تفعّلها: من **Server Manager > Local Server > Remote SSH Access** (اختر Enabled)، أو بـ `Start-Service sshd` ثم `Set-Service sshd -StartupType Automatic`. وفي 2025 تُستخدم المجموعة المحلية **OpenSSH Users** لتحديد المستخدمين والمجموعات المسموح لهم بالوصول عبر SSH. وعند التثبيت تُنشأ وتُفعّل قاعدة جدار ناري واردة للمنفذ 22 باسم `OpenSSH-Server-In-TCP` (تحقق من وجودها وأنشئها إن غابت).

**ملف الإعداد والمسارات:**

| العنصر | المسار في Windows |
|---|---|
| ملف إعداد الخادم | `C:\ProgramData\ssh\sshd_config` |
| مفاتيح المضيف (Host keys) | `C:\ProgramData\ssh\ssh_host_*_key` تُنشأ عند أول تشغيل لـ sshd |
| مفاتيح المستخدم العادي المسموح بها | `C:\Users\<user>\.ssh\authorized_keys` |
| مفاتيح أعضاء مجموعة Administrators | `C:\ProgramData\ssh\administrators_authorized_keys` |
| السجل | Event Viewer: **Applications and Services Logs > OpenSSH > Operational** |

النقطة التي يخطئ فيها كثيرون: ملف `sshd_config` الافتراضي في Windows يحتوي كتلة `Match Group administrators` تجعل **أعضاء مجموعة المسؤولين المحليين** يُصادَقون بالمفاتيح الموجودة في `administrators_authorized_keys` **لا** في ملفهم الشخصي. ويجب أن تكون صلاحيات هذا الملف لـ **Administrators** و**SYSTEM** فقط، وإلا يرفض sshd استخدامه بصمت لأسباب أمنية.

**طرق المصادقة:**

- **كلمة المرور:** حساب محلي (`ssh admin@srv01`) أو حساب مجال بصيغة `corp\user` أو `user@corp.example.com`. وكلمات المرور عرضة للتخمين، لذلك يُفضل تعطيلها في الإنتاج بالتوجيه `PasswordAuthentication no` بعد التأكد من عمل المفاتيح.
- طرق المصادقة المتاحة في OpenSSH لـ Windows هي `password` و`publickey` (وGSSAPI/Kerberos اختيارياً بدءاً من Windows Server 2022 وهو معطل افتراضياً)، ولا تُدعم المصادقة بحساب Microsoft Entra على خوادم Windows.
- **المفاتيح العامة (Public key):** يُنشأ زوج مفاتيح بـ `ssh-keygen -t ed25519`، ويوضع المفتاح العام في ملف المفاتيح المسموح بها على الخادم، ويبقى المفتاح الخاص لدى المستخدم ويُحمى بعبارة مرور (Passphrase) ويُحمَّل في `ssh-agent`.

**الصدفة الافتراضية (Default shell):** عند الدخول بـ SSH تبدأ افتراضياً جلسة `cmd.exe`. لتكون PowerShell هي الصدفة الافتراضية تُضبط قيمة السجل `DefaultShell` تحت `HKLM:\SOFTWARE\OpenSSH` على مسار `powershell.exe` أو `pwsh.exe`.

**PowerShell remoting فوق SSH:** في PowerShell 7 يمكن استخدام SSH بدلاً من WinRM كناقل للجلسات، وهو مفيد مع Linux والأجهزة خارج المجال. يتطلب سطر **Subsystem** في `sshd_config` على الخادم يشير إلى `pwsh.exe` مع المعامل `-sshs`، ويُكتب المسار بالصيغة القصيرة 8.3 (مثل `c:/progra~1/powershell/7/pwsh.exe`) لأن OpenSSH على Windows لا يتعامل صحيحاً مع المسافات في مسار هذا السطر. ثم تُستخدم المعاملات `-HostName` و`-UserName` و`-KeyFilePath` بدلاً من `-ComputerName`. لاحظ أن JEA وإعدادات نقاط النهاية الخاصة بـ WinRM لا تنطبق على remoting فوق SSH.

**إدارة الوصول وتقويته (Hardening):** توجيهات `sshd_config` الأهم: `AllowGroups` و`AllowUsers` و`DenyUsers` و`DenyGroups`، و`PasswordAuthentication`، و`PubkeyAuthentication`، و`Port`. تُعالج توجيهات السماح والمنع بالترتيب `DenyUsers` ثم `AllowUsers` ثم `DenyGroups` ثم `AllowGroups`، وتُكتب كل أسماء الحسابات **بأحرف صغيرة**، وحسابات المجال بصيغة `domain_short_name\name` (مثل `AllowGroups corp\sshadmins`)، ويمكن استخدام النمط `user?domain*` لتغطية صيغ الأسماء الأخرى. ولا يوجد `PermitRootLogin` في Windows؛ لمنع المسؤولين استخدم `DenyGroups administrators`. وبعد أي تعديل تُعاد خدمة sshd لأنها تقرأ الملف عند بدء التشغيل فقط. ويُقيد نطاق قاعدة الجدار الناري بشبكة الإدارة فقط.

**SSH في البيئة الهجينة:** تدعم Azure Arc ميزة **SSH عبر Arc** التي تتيح الاتصال بـ SSH بخادم Arc عبر الاتصال الصادر نفسه دون فتح المنفذ 22 للإنترنت، باستخدام الأمر `az ssh arc` (من إضافة Azure CLI المسماة `ssh`: `az extension add --name ssh`) أو وحدتي Az.Ssh وAz.Ssh.ArcProxy في PowerShell. المتطلبات: تسجيل موفر الموارد `Microsoft.HybridConnectivity` مرة لكل اشتراك، ووكيل Connected Machine بالإصدار 1.31 أو أحدث، وخدمة `sshd` مفعلة على الخادم، ودور Owner أو Contributor على مورد الخادم، وإعداد خدمة SSH في نقطة الاتصال الافتراضية (Connectivity endpoint) على منفذ واحد (تحاول أدوات CLI ضبطه تلقائياً). على Windows يكون الدخول بحساب محلي (أو حساب مجال) بكلمة مرور أو مفتاح؛ أما الدخول بحساب Microsoft Entra فمدعوم لـ Linux فقط. ولإيقاف كل وصول وارد عبر Arc على جهاز: `azcmagent config set incomingconnections.enabled false`.

#### مثال عملي

تفعيل SSH على `SRV-CORE01` (Windows Server 2022)، مع مصادقة مفاتيح لمسؤول محلي، وPowerShell صدفة افتراضية، وremoting فوق SSH:

```powershell
# على الخادم
Get-WindowsCapability -Online -Name OpenSSH.Server*
Add-WindowsCapability -Online -Name 'OpenSSH.Server~~~~0.0.1.0'
Set-Service -Name sshd -StartupType Automatic
Start-Service -Name sshd
Get-NetFirewallRule -Name 'OpenSSH-Server-In-TCP' | Select-Object Name, Enabled, Direction

# قصر القاعدة على شبكة الإدارة
Set-NetFirewallRule -Name 'OpenSSH-Server-In-TCP' -RemoteAddress '10.10.50.0/24'

# PowerShell صدفة افتراضية
New-ItemProperty -Path 'HKLM:\SOFTWARE\OpenSSH' -Name DefaultShell `
    -Value 'C:\Windows\System32\WindowsPowerShell\v1.0\powershell.exe' -PropertyType String -Force
```

على جهاز المسؤول: توليد المفتاح ونسخ المفتاح العام إلى ملف المسؤولين:

```powershell
ssh-keygen -t ed25519 -f $env:USERPROFILE\.ssh\id_ed25519
$pub = Get-Content $env:USERPROFILE\.ssh\id_ed25519.pub
Invoke-Command -ComputerName SRV-CORE01 -ScriptBlock {
    Add-Content -Path 'C:\ProgramData\ssh\administrators_authorized_keys' -Value $using:pub
    icacls.exe 'C:\ProgramData\ssh\administrators_authorized_keys' /inheritance:r /grant 'Administrators:F' /grant 'SYSTEM:F'
}
ssh -i $env:USERPROFILE\.ssh\id_ed25519 corp\adm-ali@SRV-CORE01
```

ثم أضف في `sshd_config` على الخادم سطر الـ Subsystem وعطّل كلمات المرور، وأعد تشغيل الخدمة:

```text
Subsystem powershell c:/progra~1/powershell/7/pwsh.exe -sshs -nologo
PasswordAuthentication no
```

```powershell
Restart-Service sshd
# من PowerShell 7 على جهاز المسؤول
Enter-PSSession -HostName SRV-CORE01 -UserName 'corp\adm-ali' -KeyFilePath $env:USERPROFILE\.ssh\id_ed25519
```

```mermaid
flowchart TD
    A["ssh corp\\adm-ali@SRV-CORE01"] --> B{"المستخدم عضو في<br/>Administrators المحلية؟"}
    B -- نعم --> C["sshd يقرأ<br/>C:\\ProgramData\\ssh\\administrators_authorized_keys"]
    B -- لا --> D["sshd يقرأ<br/>C:\\Users\\user\\.ssh\\authorized_keys"]
    C --> E{"صلاحيات الملف<br/>Administrators وSYSTEM فقط؟"}
    E -- لا --> F["تجاهل المفتاح<br/>الرجوع لكلمة المرور أو الرفض"]
    E -- نعم --> G["مطابقة المفتاح العام"]
    D --> G
    G --> H["الصدفة الافتراضية<br/>DefaultShell أو cmd.exe"]
```

#### الأخطاء الشائعة

- **وضع مفتاح مسؤول في `C:\Users\<user>\.ssh\authorized_keys`** ثم التساؤل عن سبب طلب كلمة المرور؛ للمسؤولين يُقرأ ملف `administrators_authorized_keys`.
- **صلاحيات واسعة على ملف المفاتيح** (موروثة من `ProgramData` مثلاً) فيتجاهله sshd.
- **تعطيل `PasswordAuthentication` قبل اختبار المفاتيح** على خادم Core بلا وصول آخر، فتُغلق الباب على نفسك.
- **كتابة مسار `pwsh.exe` بمسافات في سطر Subsystem**؛ يجب الصيغة القصيرة 8.3.
- **فتح المنفذ 22 لكل العناوين** على خادم مكشوف بدلاً من تقييد القاعدة أو استخدام SSH عبر Arc أو Azure Bastion.
- **الظن أن JEA يحمي جلسات remoting فوق SSH**؛ JEA مرتبط بنقاط نهاية WinRM.

#### استكشاف الأعطال

1. `Get-Service sshd` و`Test-NetConnection SRV-CORE01 -Port 22` للتأكد من الخدمة والمنفذ.
2. من العميل: `ssh -v user@host` (أو `-vvv`) يعرض مراحل المصادقة ويكشف هل جُرّب المفتاح ورُفض.
3. على الخادم: سجل **OpenSSH/Operational**؛ وللتشخيص العميق أوقف الخدمة وشغّل `sshd -d` في نافذة مسؤول لرؤية سبب الرفض مباشرة.
4. افحص صلاحيات ملفات المفاتيح بـ `icacls`، وتأكد من عدم وجود أسطر فارغة غريبة أو ترميز خاطئ في الملف (كتابته بترميز UTF-16 من محرر قديم يفسده).
5. بعد تعديل `sshd_config` تحقق من صحة الصيغة بـ `sshd -t` قبل إعادة التشغيل.

#### نقاط مهمة للامتحان

- خادم OpenSSH: قدرة اختيارية في 2019/2022 (`OpenSSH.Server~~~~0.0.1.0`)، ومضمّن معطلاً في **Windows Server 2025** يُفعَّل من Server Manager.
- الإعداد في `C:\ProgramData\ssh\sshd_config`؛ والمنفذ الافتراضي **TCP 22**.
- مفاتيح أعضاء Administrators في **`administrators_authorized_keys`** بصلاحيات Administrators وSYSTEM فقط.
- الصدفة الافتراضية `cmd.exe`، وتُغير بقيمة السجل `DefaultShell` تحت `HKLM:\SOFTWARE\OpenSSH`.
- remoting فوق SSH يحتاج PowerShell 7 وسطر `Subsystem powershell` ويستخدم `-HostName` بدلاً من `-ComputerName`.
- أسماء الحسابات في `AllowGroups`/`AllowUsers` بأحرف صغيرة وبصيغة `domain\name`؛ والمصادقة المتاحة على Windows: كلمة المرور والمفتاح العام (وGSSAPI اختيارياً)، ولا Entra ID.
- SSH عبر Arc (`az ssh arc`) لا يحتاج منفذاً وارداً ولا IP عاماً، ويتطلب `Microsoft.HybridConnectivity` ووكيلاً 1.31+.

#### أسئلة مراجعة

1. أضفت مفتاحك العام إلى `C:\Users\adm-ali\.ssh\authorized_keys` على الخادم، والحساب عضو في Administrators المحلية، ومع ذلك يطلب الخادم كلمة المرور. لماذا؟
   <details><summary>الإجابة</summary>لأن كتلة `Match Group administrators` في `sshd_config` الافتراضي توجه sshd إلى ملف `C:\ProgramData\ssh\administrators_authorized_keys` لأعضاء المسؤولين، فيُتجاهل ملفك الشخصي.</details>
2. على Windows Server 2025 جديد، لا يستجيب المنفذ 22 رغم أنك لم تثبت شيئاً بعد. هل تحتاج `Add-WindowsCapability`؟
   <details><summary>الإجابة</summary>لا عادةً؛ خادم OpenSSH مضمّن في Windows Server 2025 لكنه معطل. فعّله من Server Manager (Remote SSH Access) أو بضبط الخدمة `sshd` على Automatic وتشغيلها.</details>
3. تريد إدارة خادم Linux وخادم Windows خارج المجال من سكربت PowerShell واحد. أي ناقل تختار ولماذا؟
   <details><summary>الإجابة</summary>PowerShell remoting فوق SSH من PowerShell 7، لأنه يعمل عبر المنصات ولا يحتاج Kerberos أو TrustedHosts، مع مصادقة بالمفاتيح.</details>
4. بعد إضافة سطر Subsystem يشير إلى `C:\Program Files\PowerShell\7\pwsh.exe` فشلت جلسات `-HostName`. ما الخطأ؟
   <details><summary>الإجابة</summary>المسار يحتوي مسافة، وسطر Subsystem في OpenSSH لا يقبلها؛ استخدم الصيغة القصيرة `c:/progra~1/powershell/7/pwsh.exe -sshs -nologo` ثم أعد تشغيل sshd.</details>
5. خادم فرع متصل بـ Azure Arc وتريد الدخول إليه بـ SSH دون فتح أي منفذ وارد في جدار الفرع. ما الخيار؟
   <details><summary>الإجابة</summary>SSH عبر Azure Arc بالأمر `az ssh arc`، الذي يمر عبر اتصال Arc الصادر، بعد تفعيل نقطة الاتصال الهجين لمنفذ SSH على الجهاز.</details>

#### اللابات وبنك الأسئلة

- لا يوجد في المستودع حالياً لاب مخصص لـ SSH على Windows Server، ولا بنك أسئلة لهذا الموضوع.
- [وحدة 01-02: إدارة PowerShell](../../../windows-server/01-fundamentals/02-powershell-administration/README.md) — أقرب وحدة، وفيها remoting فوق SSH.
- [لاب 01-02: PowerShell Remoting ونقطة JEA](../../../windows-server/01-fundamentals/02-powershell-administration/labs/win-lab-01-02-powershell-remoting-jea/README.md) — المستوى الأساسي، للمقارنة مع ناقل WinRM.
- مفهوم SSH نفسه على أجهزة الشبكة: [كتاب CCNA — القسم 4.8](../ccna-200-301-v1.1/04-ip-services.md#topic-4.8).

<a id="topic-2.1.d"></a>
### 2.1.d — إعداد الوصول بسطح المكتب البعيد وإدارته (Configure and manage remote desktop access)

#### الشرح

آخر أدوات الهدف 2.1 هو **سطح المكتب البعيد (Remote Desktop)** الذي يعمل ببروتوكول **RDP (Remote Desktop Protocol)** على المنفذ **3389** عبر TCP، ويستخدم UDP على المنفذ نفسه أيضاً لتحسين الأداء عند توفره. وهو الأداة الأقرب لتجربة الجلوس أمام الخادم، لكنه أيضاً من أكثر المنافذ استهدافاً بالهجمات، لذلك يركز الامتحان على **تفعيله بأمان** لا على تفعيله فقط.

**وضع الإدارة (Remote Desktop for Administration):** كل Windows Server يسمح دون أي ترخيص إضافي بـ **جلستين بعيدتين متزامنتين** لأغراض الإدارة، إضافة إلى جلسة وحدة التحكم (Console). أما استخدام الخادم كخادم تطبيقات لعدد كبير من المستخدمين فيحتاج دور **Remote Desktop Services** وخادم ترخيص **RD Licensing** مع تراخيص وصول العملاء (RDS CALs)، وبعد فترة سماح محدودة يرفض الخادم الاتصالات إن لم يجد خادم ترخيص.

**طرق التفعيل:**

| الطريقة | التفاصيل |
|---|---|
| Server Manager | **Local Server > Remote Desktop** ثم اختيار «Allow remote connections to this computer» |
| أداة `sconfig` | الخيار الخاص بـ Remote Desktop في Server Core |
| خصائص النظام | `SystemPropertiesRemote.exe` |
| PowerShell/السجل | القيمة `fDenyTSConnections = 0` تحت `HKLM:\System\CurrentControlSet\Control\Terminal Server`، ثم تفعيل مجموعة قواعد الجدار الناري «Remote Desktop» |
| Group Policy | **Computer Configuration > Administrative Templates > Windows Components > Remote Desktop Services > Remote Desktop Session Host > Connections > Allow users to connect remotely by using Remote Desktop Services** |
| WAC | صفحة إعدادات الخادم في Windows Admin Center، وفيه أيضاً أداة «Remote Desktop» للاتصال من المتصفح |

**مصادقة مستوى الشبكة (Network Level Authentication — NLA):** تُلزم المستخدم بالمصادقة **قبل** إنشاء جلسة سطح المكتب وتحميل شاشة الدخول، عبر CredSSP. هذا يقلل استهلاك موارد الخادم من الاتصالات غير المصادق عليها ويحمي من فئة من الهجمات على خدمة RDP. وهي مفعلة افتراضياً في الإصدارات الحديثة، ويُفرض بالسياسة «Require user authentication for remote connections by using Network Level Authentication» تحت **Remote Desktop Session Host > Security**.

**من يحق له الدخول؟** حق المستخدم **Allow log on through Remote Desktop Services** يُمنح افتراضياً للمجموعتين **Administrators** و**Remote Desktop Users** على الخوادم الأعضاء. فلإعطاء مستخدم غير مسؤول حق الدخول تضيفه إلى **Remote Desktop Users** المحلية (يفضل عبر Group Policy بـ Restricted Groups أو Group Policy Preferences). وعلى وحدات التحكم بالمجال يقتصر هذا الحق افتراضياً على المسؤولين. وفي المقابل يمكن منع حسابات بعينها بحق **Deny log on through Remote Desktop Services**، كمنع الحسابات المحلية من الدخول البعيد.

**حماية بيانات الاعتماد عند الاتصال بخادم قد يكون مخترقاً:**

| الخيار | كيف يعمل | القيود |
|---|---|---|
| RDP العادي | تُرسل بيانات الاعتماد إلى الخادم البعيد وتُخزن في ذاكرته (LSASS) | لو كان الخادم مخترقاً أمكن سرقتها |
| **Restricted Admin mode** (`mstsc /restrictedAdmin`) | لا تُرسل بيانات الاعتماد؛ تعمل الجلسة البعيدة بهوية حساب الكمبيوتر عند الوصول للشبكة | للمسؤولين فقط، ويُفعَّل على الهدف، ولا تصل الجلسة إلى موارد الشبكة بهويتك |
| **Remote Credential Guard** (`mstsc /remoteGuard`) | تبقى بيانات الاعتماد على جهازك، وتُعاد طلبات Kerberos إليه | Kerberos فقط (لا NTLM)، والجهازان في المجال نفسه أو مجالات بينها ثقة، ويجب السماح به على الهدف (قيمة السجل `DisableRestrictedAdmin = 0` تحت `HKLM:\System\CurrentControlSet\Control\Lsa`، وهي القيمة نفسها التي تفعّل Restricted Admin) |

ويُفرض الخياران على أجهزة الإدارة (العملاء) بالسياسة **Restrict delegation of credentials to remote servers** تحت **Computer Configuration > Administrative Templates > System > Credentials Delegation**، وفيها أوضاع: اشتراط Remote Credential Guard، أو اشتراط Restricted Admin، أو تقييد التفويض (يُستخدم أيهما متاح).

**شهادة RDP:** افتراضياً ينشئ الخادم شهادة ذاتية التوقيع، فيرى المستخدم تحذيراً لا يميز بين الخادم الحقيقي وخادم منتحل. في بيئة المجال تُوزع شهادات من AD CS عبر السياسة «Server authentication certificate template» تحت **Remote Desktop Session Host > Security**.

**تغيير المنفذ وحدود الجلسات:** يمكن تغيير منفذ الاستماع بقيمة السجل `PortNumber` تحت `...\Terminal Server\WinStations\RDP-Tcp` مع تعديل قاعدة الجدار الناري، لكن هذا تمويه لا أمان حقيقي. والأهم ضبط مهلات الجلسات غير النشطة والمنفصلة تحت **Session Time Limits** حتى لا تبقى جلسات المسؤولين مفتوحة.

**الوصول من خارج الشبكة وفي البيئة الهجينة:** لا يُكشف المنفذ 3389 للإنترنت أبداً. البدائل: **RD Gateway** الذي يغلف RDP داخل HTTPS على 443 ويفرض سياسات وصول (CAP/RAP) ويمكن ربطه بالمصادقة متعددة العوامل؛ أو الشبكة الافتراضية الخاصة (VPN)؛ أو لأجهزة Azure: **Azure Bastion** والوصول في الوقت المناسب (JIT) من Defender for Cloud، فيصل المسؤول من البوابة دون عنوان IP عام على الجهاز.

#### مثال عملي

تفعيل RDP على خادم Core `SRV-APP01` مع NLA، وتقييد الجدار الناري بشبكة الإدارة، ومنح مجموعة دعم حق الدخول:

```powershell
Invoke-Command -ComputerName SRV-APP01 -ScriptBlock {
    $ts = 'HKLM:\System\CurrentControlSet\Control\Terminal Server'
    Set-ItemProperty -Path $ts -Name fDenyTSConnections -Value 0
    Set-ItemProperty -Path "$ts\WinStations\RDP-Tcp" -Name UserAuthentication -Value 1   # NLA
    Enable-NetFirewallRule -DisplayGroup 'Remote Desktop'
    Get-NetFirewallRule -DisplayGroup 'Remote Desktop' | Set-NetFirewallRule -RemoteAddress '10.10.50.0/24'
    Add-LocalGroupMember -Group 'Remote Desktop Users' -Member 'CORP\GG-APP-Support'
    Get-NetTCPConnection -LocalPort 3389 -State Listen | Select-Object LocalAddress, LocalPort
}
```

مخرجات تمثيلية:

```text
LocalAddress LocalPort PSComputerName
------------ --------- --------------
0.0.0.0           3389 SRV-APP01
::                3389 SRV-APP01
```

اتصال مسؤول بوضع Remote Credential Guard، ثم عرض الجلسات وإنهاء جلسة منفصلة قديمة:

```powershell
mstsc.exe /v:SRV-APP01.corp.example.com /remoteGuard
qwinsta /server:SRV-APP01
logoff 3 /server:SRV-APP01
```

```mermaid
flowchart LR
    U["مسؤول عن بعد"] -- "HTTPS 443 + MFA" --> GW["RD Gateway<br/>في الشبكة المحيطة"]
    GW -- "RDP 3389 داخلي" --> S["SRV-APP01<br/>NLA + شهادة من AD CS"]
    A["مسؤول في Azure Portal"] -- "HTTPS" --> B["Azure Bastion"]
    B -- "RDP عنوان خاص" --> V["VM في Azure<br/>دون IP عام"]
```

#### الأخطاء الشائعة

- **تفعيل RDP من السجل دون تفعيل قواعد الجدار الناري**، فيبقى الخادم لا يستجيب.
- **إضافة المستخدمين إلى Administrators** لمجرد منحهم RDP، بدلاً من Remote Desktop Users.
- **تعطيل NLA** لحل مشكلة اتصال من عميل قديم، فيُفتح الخادم لاتصالات غير مصادقة.
- **نشر 3389 على الإنترنت** أو على عنوان IP عام لجهاز Azure بدلاً من RD Gateway أو Bastion.
- **محاولة استخدام Remote Credential Guard بعنوان IP أو مع حساب يعتمد NTLM**؛ هو يحتاج Kerberos.
- **الظن أن تغيير المنفذ 3389 يكفي للحماية**.
- **تجاوز حد الجلستين** على خادم غير مرخص لـ RDS فيظهر للمستخدم أن عليه فصل جلسة أخرى.

#### استكشاف الأعطال

1. `Test-NetConnection SRV-APP01 -Port 3389` لفحص المسار والجدار الناري.
2. على الخادم: قيمة `fDenyTSConnections`، وأن الخدمة **TermService** تعمل، و`Get-NetTCPConnection -LocalPort 3389` للاستماع.
3. رسالة عن عدم امتلاك الحق في الدخول: تحقق من عضوية Remote Desktop Users ومن سياسة **Allow/Deny log on through Remote Desktop Services** النافذة (`gpresult /h`).
4. أخطاء NLA أو CredSSP: تحقق من تحديث العميل والخادم، ومن قدرة العميل على الوصول إلى وحدة تحكم بالمجال للمصادقة.
5. السجلات: **TerminalServices-RemoteConnectionManager/Operational** (الحدث 1149 «User authentication succeeded»، ويُسجَّل عند إنشاء الاتصال الشبكي فلا يعني وحده أن الدخول إلى الجلسة اكتمل)، و**TerminalServices-LocalSessionManager/Operational** لأحداث تسجيل الدخول والانفصال، وسجل Security للحدث 4624 بنوع الدخول 10 (RemoteInteractive).

#### نقاط مهمة للامتحان

- RDP على **3389** TCP (وUDP)، والتفعيل بقيمة `fDenyTSConnections = 0` + قواعد الجدار الناري «Remote Desktop».
- وضع الإدارة يسمح **بجلستين** متزامنتين دون تراخيص RDS؛ أكثر من ذلك يحتاج دور RDS وRD Licensing.
- **NLA** تصادق قبل إنشاء الجلسة، وتُفرض بسياسة تحت Remote Desktop Session Host > Security.
- **Remote Desktop Users** هي المجموعة الصحيحة لمنح RDP لغير المسؤولين.
- Restricted Admin لا يرسل بيانات الاعتماد للهدف؛ وRemote Credential Guard يبقيها على العميل ويتطلب Kerberos.
- للوصول من الخارج: RD Gateway على 443، ولأجهزة Azure: Bastion أو JIT.

#### أسئلة مراجعة

1. مستخدم دعم يجب أن يدخل بـ RDP إلى خادم تطبيقات دون أي صلاحية إدارية. ما أقل إعداد يحقق ذلك؟
   <details><summary>الإجابة</summary>إضافة حسابه أو مجموعته إلى المجموعة المحلية Remote Desktop Users على الخادم (يفضل عبر Group Policy)، مع التأكد أن RDP مفعّل وقواعد الجدار الناري مفتوحة.</details>
2. مسؤول يخشى أن يكون أحد الخوادم مخترقاً، ويحتاج إلى الدخول إليه بـ RDP والوصول منه إلى مشاركة ملفات بهويته. أي خيار يناسبه؟
   <details><summary>الإجابة</summary>Remote Credential Guard، لأنه يبقي بيانات الاعتماد على جهاز المسؤول ويعيد طلبات Kerberos إليه، فتصل الجلسة إلى موارد الشبكة بهويته دون أن تُخزن بياناته على الخادم. Restricted Admin يحمي البيانات أيضاً لكن الوصول الشبكي فيه يكون بهوية حساب الكمبيوتر.</details>
3. ثلاثة مسؤولين يحاولون الدخول بـ RDP إلى خادم ملفات في الوقت نفسه، والثالث يُطلب منه فصل أحد الآخرين. ما التفسير؟
   <details><summary>الإجابة</summary>وضع الإدارة يسمح بجلستين بعيدتين متزامنتين فقط دون تراخيص RDS. الحل إنهاء الجلسات المنفصلة القديمة أو تنظيم العمل، وليس تثبيت RDS على خادم ملفات لأغراض إدارية.</details>
4. فعّلت RDP بتعديل `fDenyTSConnections` على خادم Core لكن `Test-NetConnection -Port 3389` يفشل. ما الخطوة المنسية غالباً؟
   <details><summary>الإجابة</summary>تفعيل مجموعة قواعد الجدار الناري: `Enable-NetFirewallRule -DisplayGroup 'Remote Desktop'`.</details>
5. لماذا لا يكفي تغيير منفذ RDP إلى 50389 لتأمين خادم مكشوف على الإنترنت، وما البديل الصحيح؟
   <details><summary>الإجابة</summary>لأن الماسحات تكتشف خدمة RDP على أي منفذ بسرعة، فتغيير المنفذ تمويه فقط. البديل عدم كشف RDP مطلقاً واستخدام RD Gateway على 443 مع MFA، أو VPN، أو Azure Bastion لأجهزة Azure.</details>

#### اللابات وبنك الأسئلة

- [لاب 01-01: نشر Server Core وخط الأساس والإدارة عن بعد](../../../windows-server/01-fundamentals/01-installation-and-deployment/labs/win-lab-01-01-server-core-deployment/README.md) — المستوى الأساسي، وفيه تفعيل Remote Desktop على Server Core.
- لا يوجد لاب متوسط أو متقدم مخصص لـ RDP حالياً، ولا بنك أسئلة لهذا الموضوع.
- [وحدة 01-01: التثبيت والنشر](../../../windows-server/01-fundamentals/01-installation-and-deployment/README.md) للشرح بالإنجليزية.
- [وحدة 05-01: التقوية وسياسات الأمان](../../../windows-server/05-security-and-troubleshooting/01-hardening-and-security-policies/README.md) لحقوق المستخدمين وCredential Guard.

<a id="topic-2.2.a"></a>
### 2.2.a — تنفيذ خوادم Windows Server الممكّنة بـ Azure Arc (Implement Azure Arc–enabled Windows Server instances)

#### الشرح

يبدأ الهدف 2.2 «إدارة خوادم Windows Server وأحمالها باستخدام خدمات Azure في بيئة هجينة» من هذه الخطوة: **Azure Arc–enabled servers** تجعل خادماً موجوداً خارج Azure (في مركز بياناتك، أو فرع، أو سحابة أخرى) يظهر في Azure Resource Manager **كمورد** من النوع `Microsoft.HybridCompute/machines`، له مجموعة موارد (Resource group) ووسوم (Tags) وصلاحيات Azure RBAC وهوية مُدارة (Managed identity). وبعد ذلك تُطبق عليه خدمات Azure كما تُطبق على جهاز في Azure: السياسات، والامتدادات، والتحديثات، والمراقبة، وDefender for Cloud. والخادم لا يُنقل ولا يُستضاف في Azure؛ يبقى حيث هو.

**وكيل الأجهزة المتصلة (Azure Connected Machine agent):** يُثبت على الخادم ويتكون من ثلاث خدمات رئيسية:

| المكون | الخدمة في Windows | الوظيفة |
|---|---|---|
| Hybrid Instance Metadata Service (HIMDS) | `himds` | يدير الاتصال بـ Azure والهوية المُدارة للجهاز، ويرسل نبض الحياة (Heartbeat) |
| وكيل إعداد الجهاز (Machine configuration agent) | `GCArcService` | يقيّم إعدادات Azure Machine Configuration (انظر 2.2.b) |
| مدير الامتدادات (Extension manager) | `ExtensionService` | يثبت امتدادات الأجهزة ويحدثها ويزيلها (انظر 2.2.c) |

وأداة سطر الأوامر هي **`azcmagent`**: `connect` و`disconnect` و`show` و`check` و`config` و`logs`.

**الشبكة:** يحتاج الوكيل **اتصالاً صادراً فقط عبر HTTPS (TCP 443)** إلى نقاط نهاية Azure (مثل نقاط Microsoft Entra ID وAzure Resource Manager وخدمة Arc). لا يُفتح أي منفذ وارد. وتوجد ثلاثة خيارات للاتصال:

1. **نقاط النهاية العامة** مباشرة أو عبر جدار ناري يسمح بها، ويمكن استخدام وسوم الخدمات (Service tags) في قواعده.
2. **خادم وكيل (Proxy)** يُضبط بـ `azcmagent config set proxy.url`.
3. **Azure Private Link** عبر **Azure Arc Private Link Scope** ونقطة نهاية خاصة (Private endpoint)، فيمر الاتصال عبر VPN أو ExpressRoute دون الإنترنت العام.

**طرق التسجيل (Onboarding):**

| الطريقة | متى |
|---|---|
| سكربت تفاعلي من بوابة Azure (**Azure Arc > Machines > Add/Create > Add a single server**) | خادم أو بضعة خوادم؛ يسجل المسؤول الدخول تفاعلياً |
| سكربت بـ **كيان خدمة (Service principal)** | النشر على نطاق واسع دون تفاعل؛ يُمنح الكيان دور **Azure Connected Machine Onboarding** فقط |
| Group Policy أو Configuration Manager أو Ansible أو أدوات أتمتة أخرى | مئات الخوادم بأداة نشر موجودة |
| **Windows Admin Center** | ربط خادم يديره WAC من واجهته |
| **Azure Arc Setup** في Windows Server 2022 و2025 | ميزة مضمنة (أيقونة في شريط المهام ومعالج إعداد) تثبت الوكيل وتربطه |

**المتطلبات المسبقة:** اشتراك Azure فيه موفرو الموارد مسجلون (`Microsoft.HybridCompute` و`Microsoft.GuestConfiguration` و`Microsoft.HybridConnectivity`، و`Microsoft.AzureArcData` لخوادم SQL)، ومجموعة موارد، ونظام تشغيل مدعوم، وصلاحية مسؤول محلي على الخادم.

**الأدوار:** **Azure Connected Machine Onboarding** للتسجيل فقط (مثالي لكيان الخدمة في السكربتات)، و**Azure Connected Machine Resource Administrator** لإدارة الموارد بعد التسجيل.

**حالات الجهاز في Azure:** يرسل الوكيل نبض حياة كل خمس دقائق تقريباً. **Connected** ما دام النبض يصل، و**Disconnected** إذا توقف النبض (تتغير الحالة خلال 15 إلى 30 دقيقة، وتعود Connected تلقائياً عند عودة النبض)، و**Expired** إذا بقي الجهاز منقطعاً نحو 45 يوماً، لأن بيانات اعتماد الهوية المُدارة صالحة حتى 90 يوماً وتتجدد كل 45 يوماً. الجهاز المنتهي لا يُدار عبر Arc حتى يفصله المسؤول ويعيد ربطه.

**ما الذي يتيحه Arc لـ Windows Server تحديداً؟**

- **ترخيص الدفع حسب الاستخدام (Pay-as-you-go)** لـ Windows Server 2025 عبر اشتراك Azure بدلاً من التراخيص الدائمة.
- **التحديثات الساخنة (Hotpatching)** لـ Windows Server 2025 Standard وDatacenter خارج Azure عبر Arc (كانت اشتراكاً مدفوعاً، وتشير الوثائق الحالية إلى إتاحتها دون تكلفة إضافية).
- **تحديثات الأمان الممتدة (ESU)** لـ Windows Server 2012/2012 R2 تُشترى وتُفعّل عبر Arc.
- **Windows Server Management enabled by Azure Arc**: مزايا إدارة (مثل Update Manager وMachine Configuration وWAC في Azure وغيرها) تُتاح دون رسوم إضافية لعملاء Software Assurance أو الاشتراكات المؤهلة، حسب شروط Microsoft الحالية.

ملاحظة مهمة: **Azure Arc–enabled servers غير مصمم ولا مدعوم لإدارة أجهزة تعمل في Azure**؛ فجهاز Azure VM مورد Azure أصلاً. ويكتشف الوكيل عادةً أنه على Azure ويرفض الربط، ولا يُتجاوز ذلك إلا في بيئات تقييم واختبار موثقة.

#### مثال عملي

تسجيل `BR-FS01` (فرع جدة) بكيان خدمة، مع وكيل HTTP للفرع، ثم التحقق. الكيان أُنشئ مسبقاً بدور Azure Connected Machine Onboarding على مجموعة الموارد فقط. لا تُكتب الأسرار في السكربت: يُقرأ سر الكيان وقت التشغيل.

```powershell
# على BR-FS01 بعد تثبيت الوكيل بحزمة MSI (AzureConnectedMachineAgent.msi)
& "$env:ProgramFiles\AzureConnectedMachineAgent\azcmagent.exe" config set proxy.url 'http://proxy.corp.example.com:8080'

$spCred = Get-Credential -Message 'App ID كاسم مستخدم، والسر ككلمة مرور'
& "$env:ProgramFiles\AzureConnectedMachineAgent\azcmagent.exe" connect `
    --service-principal-id $spCred.UserName `
    --service-principal-secret $spCred.GetNetworkCredential().Password `
    --tenant-id '<tenant-id>' --subscription-id '<subscription-id>' `
    --resource-group 'rg-arc-branch' --location 'westeurope' `
    --tags 'Site=Jeddah,Role=FileServer'

& "$env:ProgramFiles\AzureConnectedMachineAgent\azcmagent.exe" show
```

مخرجات تمثيلية مختصرة لـ `azcmagent show`:

```text
Resource Name                           : BR-FS01
Resource Group Name                     : rg-arc-branch
Location                                : westeurope
Agent Status                            : Connected
Agent Last Heartbeat                    : 2026-12-20T09:41:12Z
Dependent Service Status
  Agent Service (himds)                 : running
  GC Service (gcarcservice)             : running
  Extension Service (extensionservice)  : running
```

ومن Azure CLI لاستعراض الخوادم المتصلة في المجموعة:

```bash
az connectedmachine list --resource-group rg-arc-branch --query "[].{name:name, status:status, os:osName}" -o table
```

```mermaid
flowchart LR
    S["BR-FS01<br/>وكيل Connected Machine<br/>himds / GCArcService / ExtensionService"] -- "HTTPS 443 صادر فقط<br/>(مباشر أو Proxy أو Private Link)" --> ARM["Azure Resource Manager<br/>Microsoft.HybridCompute/machines"]
    ARM --> P["Azure Policy و<br/>Machine Configuration"]
    ARM --> E["الامتدادات:<br/>AMA وMDE وCustom Script"]
    ARM --> U["Azure Update Manager"]
    ARM --> R["RBAC والوسوم<br/>والهوية المُدارة"]
```

#### الأخطاء الشائعة

- **استخدام حساب مسؤول شخصي أو كيان خدمة بدور Contributor على الاشتراك** في سكربت التسجيل الجماعي؛ الصحيح كيان بدور Azure Connected Machine Onboarding على أضيق نطاق.
- **كتابة سر كيان الخدمة نصاً واضحاً في سكربت** يُوزع عبر GPO أو يبقى في مشاركة ملفات.
- **حجب نقاط نهاية Arc في الجدار الناري أو فحص TLS عليها** فيفشل الاتصال أو يتحول الجهاز إلى Disconnected.
- **نسيان تسجيل موفري الموارد** في الاشتراك فيفشل `azcmagent connect`.
- **استنساخ (Clone) خادم متصل بـ Arc** دون فصله؛ تتكرر الهوية ويتعارض الخادمان.
- **محاولة تسجيل Azure VM في Arc** للحصول على «إدارة موحدة»؛ أجهزة Azure تُدار مباشرة.

#### استكشاف الأعطال

1. `azcmagent check` يختبر الوصول إلى نقاط النهاية المطلوبة (مع الوكيل أو Private Link) ويبين أيها فشل.
2. `azcmagent show` يعرض الحالة وآخر نبض وحالة الخدمات الثلاث.
3. السجلات في `%ProgramData%\AzureConnectedMachineAgent\Log\` (مثل `himds.log` و`azcmagent.log`)، و`azcmagent logs` يجمعها في ملف مضغوط للدعم.
4. حالة **Expired**: افصل الوكيل (`azcmagent disconnect`، أو `azcmagent disconnect --force-local-only` إن تعذر الوصول إلى Azure ثم احذف المورد القديم يدوياً) وأعد الربط بـ `azcmagent connect`.
5. أخطاء الصلاحية عند التسجيل: تحقق من دور الكيان ونطاقه ومن انتهاء صلاحية سره.
6. أخطاء 429 أو حالة تتقلب بين Connected وDisconnected قد تعني خادماً مستنسخاً بطريقة خاطئة يشارك هوية خادم آخر.

#### نقاط مهمة للامتحان

- الخادم الممكّن بـ Arc مورد من نوع **`Microsoft.HybridCompute/machines`** له RBAC ووسوم وهوية مُدارة.
- الوكيل يحتاج **HTTPS 443 صادراً فقط**، عبر الإنترنت أو Proxy أو **Private Link Scope**.
- للتسجيل الجماعي: كيان خدمة بدور **Azure Connected Machine Onboarding**.
- خدمات الوكيل: **himds** و**GCArcService** و**ExtensionService**، والأداة **azcmagent** (`connect`/`show`/`check`/`disconnect`).
- Arc يتيح لـ Windows Server 2025 الترخيص بالدفع حسب الاستخدام والتحديث الساخن خارج Azure، وESU لـ 2012/2012 R2.

#### أسئلة مراجعة

1. تريد ربط 400 خادم بـ Arc عبر Group Policy. ما الهوية التي تستخدمها في السكربت وما دورها؟
   <details><summary>الإجابة</summary>كيان خدمة مخصص بدور Azure Connected Machine Onboarding على مجموعة الموارد المستهدفة فقط، وسره يُحمى ويُدار بدورة انتهاء قصيرة. هذا الدور يكفي للتسجيل ولا يمنح إدارة أوسع.</details>
2. بيئة لا تسمح لأي خادم بالوصول إلى الإنترنت العام، ولديها ExpressRoute إلى Azure. كيف تربط الخوادم بـ Arc؟
   <details><summary>الإجابة</summary>بـ Azure Arc Private Link Scope ونقطة نهاية خاصة في شبكة Azure الافتراضية، مع ضبط DNS المحلي لحل أسماء نقاط النهاية إلى العناوين الخاصة، فيمر اتصال الوكيل عبر ExpressRoute.</details>
3. أي منفذ وارد يجب فتحه على الخادم ليعمل وكيل Arc؟
   <details><summary>الإجابة</summary>لا شيء؛ الوكيل يبدأ كل الاتصالات صادرةً عبر HTTPS 443.</details>
4. ظهر خادم في البوابة بحالة Expired بعد أن بقي مطفأً أشهراً. ما الإجراء؟
   <details><summary>الإجابة</summary>بقي منقطعاً أكثر من نحو 45 يوماً فانتهت بيانات اعتماد الهوية المُدارة؛ يُفصل الوكيل (محلياً بـ `--force-local-only` مع حذف المورد القديم من Azure إن لزم)، ثم يُعاد الربط بـ `azcmagent connect`.</details>
5. شركة تريد تشغيل Windows Server 2025 في مركز بياناتها والدفع شهرياً حسب عدد الأنوية بدلاً من شراء التراخيص. ما المتطلب؟
   <details><summary>الإجابة</summary>ربط الخادم بـ Azure Arc وتفعيل ترخيص الدفع حسب الاستخدام (Pay-as-you-go) من خلاله، فتُحتسب التكلفة على اشتراك Azure.</details>

#### اللابات وبنك الأسئلة

- لا يوجد في المستودع حالياً لاب لـ Azure Arc ولا بنك أسئلة لهذا الموضوع.
- [وحدة 01-01: التثبيت والنشر](../../../windows-server/01-fundamentals/01-installation-and-deployment/README.md) — أقرب وحدة، وفيها ملاحظة عن ترخيص Windows Server 2025 بالدفع حسب الاستخدام عبر Arc.
- القسم [2.2.b](#topic-2.2.b) و[2.2.c](#topic-2.2.c) و[2.2.d](#topic-2.2.d) تبني على هذا القسم.

<a id="topic-2.2.b"></a>
### 2.2.b — ضبط إعدادات الأجهزة باستخدام Azure Arc (Implement device configuration by using Azure Arc)

#### الشرح

بعد ربط الخادم بـ Arc (القسم 2.2.a) يأتي السؤال التالي في الهدف 2.2: كيف أضمن أن إعدادات نظام التشغيل في مئات الخوادم مطابقة لمعيار الشركة، وأعرف فوراً أيها انحرف؟ في البيئة المحلية كان الجواب Group Policy، وهو يعمل فقط مع الأجهزة المنضمة إلى المجال. أما في Azure فالجواب هو **Azure Machine Configuration** (كان اسمها سابقاً **Azure Policy Guest Configuration**)، وهي تعمل على أجهزة Azure وخوادم Arc معاً، داخل المجال أو خارجه.

**الفرق بين مستويين من السياسات:**

| المستوى | ماذا يقيّم | مثال |
|---|---|---|
| Azure Policy العادية | خصائص **المورد** في Azure Resource Manager | «يجب أن يحمل كل خادم Arc الوسم Site»، أو «ثبّت امتداد Azure Monitor Agent» |
| **Machine Configuration** | إعدادات **داخل نظام التشغيل** | سياسة كلمات المرور المحلية، والخدمات، ومفاتيح السجل، وبروتوكولات TLS، وأعضاء المجموعات المحلية |

**كيف تعمل؟** تُسند تعريف سياسة (Policy definition) من فئة **Guest Configuration** إلى نطاق (اشتراك أو مجموعة موارد). ينشئ Azure Policy لكل جهاز داخل النطاق مورداً فرعياً يسمى **تعيين الضيف (Guest assignment)** من النوع `Microsoft.GuestConfiguration/guestConfigurationAssignments`. يقرأ **وكيل إعداد الجهاز** على الخادم (في Arc هو الخدمة `GCArcService` ضمن الوكيل نفسه؛ وفي أجهزة Azure يلزم امتداد Machine Configuration وهوية مُدارة يعينها النظام) التعيين، فينزّل **حزمة الإعداد (Configuration package)**، وهي ملف مضغوط يضم إعداداً مكتوباً بـ **PowerShell DSC** (ملف MOF والموارد اللازمة)، ثم يقيّم الجهاز دورياً (يبحث الوكيل عن تعيينات جديدة أو معدلة كل 5 دقائق، ويعيد فحص إعدادات كل تعيين كل 15 دقيقة، ولا يتجاوز 5% من المعالج) ويرسل النتيجة إلى Azure فتظهر في **Azure Policy > Compliance** وفي صفحة **Machine Configuration** للجهاز.

**أوضاع التعيين (Assignment types):**

| الوضع | السلوك |
|---|---|
| `Audit` | يقيّم ويبلغ عن عدم الامتثال دون تغيير شيء |
| `ApplyAndMonitor` | يطبق الإعداد مرة، ثم يبلغ عن الانحراف دون تصحيحه تلقائياً |
| `ApplyAndAutoCorrect` | يطبق الإعداد ويصحح أي انحراف لاحق تلقائياً |

وتأثيرات السياسات المقابلة: **AuditIfNotExists** للتدقيق فقط، و**DeployIfNotExists** عندما تُنشئ السياسة التعيين وتطبق الإعداد، ويحتاج هذا الأخير **مهمة معالجة (Remediation task)** للأجهزة الموجودة قبل إسناد السياسة، و**هوية مُدارة** للتعيين نفسه لها صلاحية إنشاء الموارد.

**السياسات الجاهزة (Built-in):** أشهرها تعريف السياسة **«Windows machines should meet requirements of the Azure compute security baseline»** الذي يدقق عدداً كبيراً من الإعدادات الأمنية، وسياسات مثل تدقيق المجموعات المحلية، والتحقق من إعدادات المنطقة الزمنية، وغيرها. ولـ Windows Server 2025 خط أمان أساسي مبني على **OSConfig** تتيح Microsoft تطبيقه ومراقبته على أجهزة Azure وخوادم Arc عبر Machine Configuration (وبعض هذه التعريفات قد يكون في المعاينة، فتحقق من حالتها الحالية؛ ويُشرح OSConfig في فصل الأمان). ولأجهزة Azure تنشر المبادرة الجاهزة «Deploy prerequisites to enable Guest Configuration policies on virtual machines» الامتداد والهوية المُدارة دفعة واحدة.

**الإعدادات المخصصة (Custom):** تُكتب بـ **PowerShell 7** ووحدة `PSDesiredStateConfiguration` الإصدار 2 (2.0.7 في الوثائق) ووحدة **`GuestConfiguration`**:

1. اكتب إعداد DSC وولّد ملف MOF.
2. `New-GuestConfigurationPackage` لإنشاء الحزمة، بنوع `Audit` أو `AuditAndSet`.
3. اختبرها محلياً: `Get-GuestConfigurationPackageComplianceStatus` و`Start-GuestConfigurationPackageRemediation`.
4. ارفعها إلى حساب تخزين (Blob) يصل إليه الوكيل، عبر رابط SAS أو هوية مُدارة.
5. `New-GuestConfigurationPolicy` لتوليد تعريف السياسة، ثم انشره وأسنده.

**موقعها بين أدوات الإعداد الأخرى:** Group Policy تبقى الأداة الأساسية لأجهزة المجال، وMachine Configuration لا تحل محلها بالضرورة؛ هي تضيف **تدقيقاً مركزياً موحداً** يشمل خوادم خارج المجال، وتقارير امتثال في Azure، وتصحيحاً للانحراف. وعند التعارض بين أداتين على الإعداد نفسه ستتقاذفان القيمة، فاختر أداة واحدة لكل إعداد. وتسعير Machine Configuration لخوادم Arc يعتمد على الخطة (فهي مشمولة في Windows Server Management enabled by Azure Arc وبعض خطط Defender for Servers حسب شروط Microsoft الحالية).

#### مثال عملي

نريد التأكد أن كل خوادم Arc في مجموعة الموارد `rg-arc-branch` تطابق خط الأمان الأساسي، ثم فرض إعداد مخصص يضمن أن خدمة `Spooler` معطلة.

**1) إسناد السياسة الجاهزة للتدقيق** بـ Azure CLI:

```bash
az policy definition list --query "[?contains(displayName,'Azure compute security baseline')].{name:name, displayName:displayName}" -o table

az policy assignment create --name "win-baseline-audit" \
  --display-name "Windows baseline audit - branch" \
  --scope "/subscriptions/<subscription-id>/resourceGroups/rg-arc-branch" \
  --policy "<definition-name-from-previous-command>"
```

**2) حزمة مخصصة لتعطيل Spooler** (PowerShell 7 على محطة التطوير):

```powershell
Install-Module -Name PSDesiredStateConfiguration -RequiredVersion 2.0.7 -Scope CurrentUser
Install-Module -Name GuestConfiguration, PSDscResources -Scope CurrentUser
Configuration DisableSpooler {
    Import-DscResource -ModuleName PSDscResources
    Node localhost {
        Service Spooler { Name = 'Spooler'; State = 'Stopped'; StartupType = 'Disabled' }
    }
}
DisableSpooler -OutputPath .\out
New-GuestConfigurationPackage -Name 'DisableSpooler' -Configuration .\out\localhost.mof `
    -Type AuditAndSet -Force
Get-GuestConfigurationPackageComplianceStatus -Path .\DisableSpooler.zip
```

مخرجات تمثيلية للاختبار المحلي على جهاز تعمل فيه الخدمة:

```text
complianceStatus resources
---------------- ---------
           False {@{complianceStatus=False; properties=...; reasons=...}}
```

ثم تُرفع الحزمة إلى Blob، ويُنشأ تعريف السياسة بـ `New-GuestConfigurationPolicy` بوضع `ApplyAndAutoCorrect`، ويُسند إلى المجموعة، وتُشغل مهمة معالجة للأجهزة الحالية من **Azure Policy > Remediation**.

```mermaid
sequenceDiagram
    participant A as المسؤول
    participant P as Azure Policy
    participant G as Guest assignment (مورد)
    participant V as GCArcService على BR-FS01
    participant B as Blob (حزمة DSC)
    A->>P: إسناد سياسة DeployIfNotExists
    P->>G: إنشاء تعيين الضيف لكل جهاز (معالجة)
    V->>G: قراءة التعيين دورياً
    V->>B: تنزيل الحزمة
    V->>V: Test ثم Set حسب الوضع
    V->>G: إرسال حالة الامتثال
    P-->>A: Compliant / Non-compliant
```

#### الأخطاء الشائعة

- **إسناد سياسة DeployIfNotExists دون مهمة معالجة**، فتُطبق فقط على الأجهزة الجديدة وتبقى القديمة غير ممتثلة.
- **نسيان الهوية المُدارة لأجهزة Azure** أو امتداد Machine Configuration؛ خوادم Arc لا تحتاج الامتداد لأن الوكيل مدمج.
- **استخدام `ApplyAndAutoCorrect` لإعداد تديره Group Policy أيضاً** فيحدث صراع مستمر.
- **كتابة الحزمة المخصصة بـ Windows PowerShell 5.1 وDSC 1.1**؛ الأداة تعتمد PowerShell 7 وPSDSC 2.
- **رابط SAS منتهي الصلاحية** للحزمة فيفشل التنزيل بعد أشهر من النشر.
- **الخلط بين امتثال المورد وامتثال نظام التشغيل**: سياسة الوسوم لا تقول شيئاً عن إعدادات Windows.

#### استكشاف الأعطال

1. في **Azure Policy > Compliance** افتح السياسة ثم الجهاز لترى «Reasons» لكل إعداد غير ممتثل.
2. افحص تعيين الضيف نفسه من صفحة الجهاز (**Settings > Machine Configuration**) وحالته (Pending/Compliant/NonCompliant).
3. على الخادم: تأكد أن خدمة `GCArcService` تعمل، وراجع سجلات الوكيل تحت `C:\ProgramData\GuestConfig\` (على خوادم Arc الملف `arc_policy_logs\gc_agent.log`، وعلى أجهزة Azure `gc_agent_logs\gc_agent.log`)، وفيه أيضاً مجلد الحزم المنزّلة.
4. اختبر الحزمة محلياً بـ `Get-GuestConfigurationPackageComplianceStatus` قبل اتهام الخدمة.
5. لعدم وصول الحزمة: تحقق من وصول الجهاز إلى حساب التخزين ومن صلاحية رابط SAS.

#### نقاط مهمة للامتحان

- **Azure Machine Configuration** (Guest Configuration سابقاً) تدقق وتطبق إعدادات **داخل نظام التشغيل** على أجهزة Azure وخوادم Arc.
- خوادم Arc لا تحتاج امتداداً إضافياً؛ وكيل Machine Configuration جزء من وكيل Connected Machine.
- أوضاع التعيين: **Audit** و**ApplyAndMonitor** و**ApplyAndAutoCorrect**.
- **DeployIfNotExists** يحتاج هوية مُدارة للتعيين، و**Remediation task** للموارد الموجودة مسبقاً.
- الحزم المخصصة: PowerShell 7 + وحدة GuestConfiguration + `New-GuestConfigurationPackage` ثم `New-GuestConfigurationPolicy`.

#### أسئلة مراجعة

1. لديك خوادم في مجموعة عمل (Workgroup) في موقع شريك، وتريد تقريراً موحداً عن امتثالها لخط أمان أساسي. لماذا لا تكفي Group Policy وما البديل؟
   <details><summary>الإجابة</summary>Group Policy تحتاج انضمام الأجهزة إلى المجال. البديل ربطها بـ Azure Arc وإسناد مبادرة Machine Configuration الجاهزة لخط الأمان، فتظهر النتائج في Azure Policy Compliance.</details>
2. أسندت سياسة DeployIfNotExists لتطبيق إعداد، فطُبقت على خادم أضفته اليوم لكن 50 خادماً قديماً بقيت غير ممتثلة. ما السبب؟
   <details><summary>الإجابة</summary>السياسات من نوع DeployIfNotExists تُطبق تلقائياً على الموارد الجديدة أو المعدلة فقط، أما الموجودة فتحتاج مهمة معالجة (Remediation task).</details>
3. تريد أن تعرف الانحراف دون أن يغير Azure شيئاً على الخوادم الآن. أي وضع تختار؟
   <details><summary>الإجابة</summary>`Audit` (تأثير AuditIfNotExists)، لأنه يقيّم ويبلغ فقط.</details>
4. ما الفرق في المتطلبات بين جهاز Azure VM وخادم Arc لاستخدام Machine Configuration؟
   <details><summary>الإجابة</summary>جهاز Azure يحتاج امتداد Machine Configuration وهوية مُدارة يعينها النظام، أما خادم Arc فالوكيل وهويته موجودان أصلاً ضمن Connected Machine agent.</details>
5. قيمة إعداد تتغير كل ساعتين بين حالتين على أحد الخوادم. ما السبب المرجح؟
   <details><summary>الإجابة</summary>تعارض بين أداتين تفرضان الإعداد نفسه بقيمتين مختلفتين، مثل Group Policy وتعيين Machine Configuration بوضع ApplyAndAutoCorrect. يجب أن يدار كل إعداد بأداة واحدة.</details>

#### اللابات وبنك الأسئلة

- لا يوجد في المستودع حالياً لاب لـ Azure Machine Configuration ولا بنك أسئلة لهذا الموضوع.
- [وحدة 01-02: إدارة PowerShell](../../../windows-server/01-fundamentals/02-powershell-administration/README.md) — أقرب وحدة، وفيها أجيال DSC وموقع Azure Machine Configuration منها.
- [وحدة 02-03: Group Policy](../../../windows-server/02-active-directory/03-group-policy/README.md) للمقارنة مع أداة الإعداد المحلية.

<a id="topic-2.2.c"></a>
### 2.2.c — نشر خدمات Azure بامتدادات الأجهزة الافتراضية على أجهزة خارج Azure (Deploy Azure services with virtual machine (VM) extensions on non–Azure machines)

#### الشرح

في Azure تُضاف القدرات إلى الجهاز الافتراضي عبر **امتدادات الأجهزة الافتراضية (VM extensions)**: برامج صغيرة يثبتها Azure ويديرها داخل نظام التشغيل، مثل وكيل المراقبة أو وكيل مكافحة البرمجيات الخبيثة. وضمن الهدف 2.2 يطلب هذا الموضوع أن تعرف أن **الآلية نفسها تعمل على خوادم Arc**: يتولى **مدير الامتدادات (`ExtensionService`)** في وكيل Connected Machine تنزيل الامتداد وتثبيته وتحديثه وإزالته، وتُدار الامتدادات من Azure كموارد فرعية من النوع `Microsoft.HybridCompute/machines/extensions`.

**امتدادات شائعة لخوادم Windows في Arc:**

| الامتداد (Publisher / Type) | الخدمة التي يقدمها |
|---|---|
| `Microsoft.Azure.Monitor` / `AzureMonitorWindowsAgent` | **وكيل Azure Monitor (AMA)** لجمع الأحداث وعدادات الأداء إلى Log Analytics، ويحتاج **قاعدة جمع بيانات (DCR)** مرتبطة بالجهاز ليجمع شيئاً |
| `Microsoft.Azure.AzureDefenderForServers` / `MDE.Windows` | دمج **Microsoft Defender for Endpoint** ضمن Defender for Servers، وغالباً يُنشر تلقائياً من Defender for Cloud |
| `Microsoft.Compute` / `CustomScriptExtension` | تشغيل سكربت مرة واحدة (تنزيل ملفات ثم تنفيذ أمر) |
| `Microsoft.Azure.Key.Vault` / `KeyVaultForWindows` | تحديث الشهادات تلقائياً من Azure Key Vault إلى مخزن الشهادات المحلي |
| `Microsoft.Azure.Automation.HybridWorker` / `HybridWorkerForWindows` | تحويل الخادم إلى Hybrid Runbook Worker (القسم 2.2.e) |
| `Microsoft.AdminCenter` / `AdminCenter` | Windows Admin Center في بوابة Azure (القسم 2.1.a) |
| `Microsoft.Azure.Monitoring.DependencyAgent` / `DependencyAgentWindows` | خريطة الاتصالات بين العمليات في VM Insights |

ملاحظة تاريخية مهمة: **وكيل Log Analytics القديم (MMA/OMS)** توقف دعمه في أغسطس 2024، والبديل هو AMA. فكل سؤال عن «وكيل المراقبة الحالي» جوابه AMA مع DCR.

**طرق النشر:** بوابة Azure (**Azure Arc > Machines > <الخادم> > Settings > Extensions > Add**)، وAzure PowerShell (`New-AzConnectedMachineExtension`)، وAzure CLI (`az connectedmachine extension create`)، وقوالب ARM/Bicep، و**Azure Policy بتأثير DeployIfNotExists** وهي الطريقة الأفضل على نطاق واسع لأنها تثبت الامتداد على كل خادم جديد تلقائياً (مثل سياسة «Configure Windows Arc-enabled machines to run Azure Monitor Agent»). كما تنشر بعض الخدمات امتداداتها بنفسها عند تفعيلها، مثل Defender for Cloud وVM Insights.

**الإعدادات العامة والمحمية:** لكل امتداد إعدادات عامة (`settings`) تظهر في المورد، وإعدادات محمية (`protectedSettings`) لا تُحفظ في Azure ولا تُعرض بعد الإرسال، وتُخزن مشفرة على الخادم؛ أي سر (مثل رمز وصول أو كلمة مرور) يوضع في المحمية فقط. وكل عملية تثبيت أو تحديث لامتداد تبدأ من Azure فتُسجل في سجل النشاط (Activity Log)، ويتحقق مدير الامتدادات من سلامة الحزمة بملف كتالوج موقّع قبل تشغيلها.

**التحديث التلقائي:** يمكن تفعيل **Automatic extension upgrade** (`-EnableAutomaticUpgrade`) لامتدادات تدعمه، فيحدثها Azure بإصدارات فرعية جديدة على مراحل آمنة. وإلا يحدَّث الامتداد يدوياً.

**التحكم الأمني في الامتدادات المحلية:** لأن الامتدادات تنفذ برامج بصلاحية SYSTEM على خادمك، يتيح الوكيل إعدادات محلية لا يستطيع أي شخص في Azure تجاوزها:

| الإعداد (`azcmagent config set`) | الأثر |
|---|---|
| `extensions.allowlist` | السماح فقط بامتدادات محددة بصيغة `Publisher/Type` |
| `extensions.blocklist` | منع امتدادات بعينها (مثل Custom Script) |
| `extensions.enabled false` | تعطيل إدارة الامتدادات كلياً |
| `guestconfiguration.enabled false` | تعطيل Machine Configuration |
| `config.mode monitor` | **وضع المراقبة**: قائمة سماح تديرها Microsoft لامتدادات المراقبة والأمان فقط (مثل AMA وDefender)، ويعطل وكيل Machine Configuration، ولا يمكن تعديل قوائم السماح والمنع ما دام مفعلاً (العودة بـ `config.mode full`) |

هذه الإعدادات **لا تُضبط إلا بأمر على الخادم نفسه** ولا يمكن تغييرها من Azure، وهي ممتازة للخوادم الحساسة (وحدات التحكم بالمجال وخوادم PKI مثلاً): حتى لو حصل مهاجم على صلاحية Owner في Azure، لن يستطيع تشغيل سكربت على الخادم إذا كان Custom Script ممنوعاً. وتفضّل Microsoft **قائمة السماح** على قائمة المنع لأنها تحجب تلقائياً أي امتداد جديد مستقبلاً. انتبه: ضبط القوائم لا يزيل امتداداً مثبتاً مسبقاً، وطلبات الحذف مقبولة دائماً؛ ولمنع تنفيذ السكربتات كلياً احجب أيضاً Run Command (`Microsoft.CPlat.Core/RunCommandHandlerWindows`). وتعطيل `extensions.enabled` يوقف الامتدادات التي يستضيفها مدير الامتدادات (مثل AMA) دون أن يزيلها.

**أين تعيش الامتدادات على الخادم؟** تُنزّل الحزم إلى `C:\Packages\Plugins\<Publisher.Type>\<version>\`، وسجلات مدير الامتدادات في `C:\ProgramData\GuestConfig\extension_logs\`.

#### مثال عملي

تثبيت AMA على `BR-FS01` مع التحديث التلقائي، ثم منع Custom Script Extension محلياً على خادم حساس آخر:

```powershell
Connect-AzAccount
New-AzConnectedMachineExtension -ResourceGroupName 'rg-arc-branch' -MachineName 'BR-FS01' `
    -Location 'westeurope' -Name 'AzureMonitorWindowsAgent' `
    -Publisher 'Microsoft.Azure.Monitor' -ExtensionType 'AzureMonitorWindowsAgent' `
    -EnableAutomaticUpgrade

Get-AzConnectedMachineExtension -ResourceGroupName 'rg-arc-branch' -MachineName 'BR-FS01' |
    Select-Object Name, ProvisioningState, TypeHandlerVersion
```

مخرجات تمثيلية:

```text
Name                     ProvisioningState TypeHandlerVersion
----                     ----------------- ------------------
AzureMonitorWindowsAgent Succeeded         1.x
```

بعدها يُربط الجهاز بقاعدة جمع بيانات (من **Azure Monitor > Data Collection Rules > Resources > Add**)، وإلا لن يُرسل AMA شيئاً.

على الخادم الحساس `HQ-PKI01` (تشغيل محلي بصلاحية مسؤول):

```powershell
azcmagent config set extensions.blocklist 'Microsoft.Compute/CustomScriptExtension'
azcmagent config list
```

```mermaid
flowchart TD
    A["طلب امتداد من Azure<br/>(بوابة / PowerShell / Policy)"] --> B["ExtensionService على الخادم"]
    B --> C{"extensions.enabled؟"}
    C -- false --> X["رفض"]
    C -- true --> D{"في blocklist؟"}
    D -- نعم --> X
    D -- لا --> E{"allowlist موجودة<br/>والامتداد خارجها؟"}
    E -- نعم --> X
    E -- لا --> F["تنزيل إلى C:\\Packages\\Plugins<br/>وتثبيت بصلاحية SYSTEM"]
    F --> G["الإبلاغ: Succeeded / Failed"]
```

#### الأخطاء الشائعة

- **تثبيت AMA ثم انتظار البيانات دون ربط DCR**؛ الوكيل لا يجمع شيئاً بدونها.
- **وضع أسرار في `settings` العامة** لامتداد Custom Script فتظهر لكل من يقرأ المورد.
- **تثبيت الامتدادات يدوياً جهازاً جهازاً** بدلاً من سياسة DeployIfNotExists، فتفوتك الخوادم الجديدة.
- **الخلط بين تحديث الوكيل وتحديث الامتداد**: تحديث وكيل Connected Machine نفسه يتم عبر Microsoft Update أو أداة النشر، أما الامتدادات فعبر التحديث التلقائي للامتدادات.
- **الاستمرار في الاعتماد على MMA** بعد توقف دعمه.
- **ترك Custom Script مسموحاً على خوادم حساسة** رغم أنه يمنح من يملك صلاحية Azure القدرة على تنفيذ أي أمر.

#### استكشاف الأعطال

1. حالة الامتداد في البوابة أو `Get-AzConnectedMachineExtension`؛ رسالة الخطأ في `StatusMessage` غالباً تكفي.
2. على الخادم: `azcmagent show` لحالة `ExtensionService`، و`azcmagent config list` للتأكد من أن قوائم السماح والمنع لا تحجب الامتداد.
3. سجلات مدير الامتدادات في `C:\ProgramData\GuestConfig\extension_logs\`، وسجلات الامتداد نفسه داخل مجلده تحت `C:\Packages\Plugins\` أو مجلد السجلات الخاص به.
4. تحقق من وصول الخادم إلى نقاط النهاية الخاصة بالخدمة نفسها (مثل نقاط Azure Monitor)، لا إلى نقاط Arc فقط.
5. امتداد عالق: أزله (`Remove-AzConnectedMachineExtension`) ثم أعد تثبيته بعد إصلاح السبب.

#### نقاط مهمة للامتحان

- امتدادات Arc تُدار بـ **ExtensionService** وتُنشر من البوابة أو `New-AzConnectedMachineExtension` أو `az connectedmachine extension create` أو **Azure Policy**.
- وكيل المراقبة الحالي **AMA** ويحتاج **DCR**؛ وMMA متوقف منذ أغسطس 2024.
- الأسرار في `protectedSettings` فقط.
- التحكم المحلي: `azcmagent config set extensions.allowlist/blocklist`، و`config.mode monitor`؛ تُضبط على الخادم فقط ولا يتجاوزها حتى Owner في Azure، وقائمة السماح أفضل من قائمة المنع.
- للنشر على نطاق واسع: سياسات **DeployIfNotExists** مع مهمة معالجة.

#### أسئلة مراجعة

1. ثبّت AMA على 30 خادم Arc قبل أسبوع ولا تظهر أي أحداث في مساحة Log Analytics. ما المفقود؟
   <details><summary>الإجابة</summary>قاعدة جمع بيانات (DCR) مرتبطة بالخوادم تحدد ما يُجمع وإلى أي وجهة. AMA لا يجمع شيئاً دون DCR.</details>
2. فريق الأمن يخشى أن يستخدم أي شخص لديه صلاحية Contributor في Azure امتداد Custom Script لتنفيذ أوامر على خوادم PKI. كيف تمنع ذلك من الخادم نفسه؟
   <details><summary>الإجابة</summary>بإعداد محلي في الوكيل: `azcmagent config set extensions.blocklist 'Microsoft.Compute/CustomScriptExtension'`، أو قائمة سماح بالامتدادات المطلوبة فقط، أو وضع `config.mode monitor`. هذه الإعدادات لا تُغير من Azure.</details>
3. تريد أن يُثبت وكيل المراقبة تلقائياً على كل خادم يُربط بـ Arc مستقبلاً. ما الأداة؟
   <details><summary>الإجابة</summary>سياسة Azure Policy بتأثير DeployIfNotExists لتثبيت AMA على خوادم Arc، مسندة على النطاق المناسب، مع مهمة معالجة للخوادم الحالية.</details>
4. سكربت امتداد Custom Script يحتاج رمز وصول لتنزيل ملف من مستودع داخلي. أين تضعه؟
   <details><summary>الإجابة</summary>في `protectedSettings`، لأنها مشفرة ولا تُعرض بعد الحفظ، بخلاف `settings` العامة.</details>
5. ما الامتداد المطلوب لكي يصبح خادم Arc عامل تشغيل هجيناً لكتيبات Azure Automation؟
   <details><summary>الإجابة</summary>امتداد Hybrid Runbook Worker (`HybridWorkerForWindows`)، ويُضاف الخادم إلى مجموعة عمال هجينة في حساب Automation.</details>

#### اللابات وبنك الأسئلة

- لا يوجد في المستودع حالياً لاب لامتدادات Azure Arc ولا بنك أسئلة لهذا الموضوع.
- [وحدة 05-04: التدقيق وسجلات الأحداث](../../../windows-server/05-security-and-troubleshooting/04-auditing-and-event-logs/README.md) — أقرب وحدة لما يجمعه وكيل المراقبة من سجلات.
- القسم [2.2.a](#topic-2.2.a) لوكيل Connected Machine، والقسم [2.2.e](#topic-2.2.e) للعامل الهجين.

<a id="topic-2.2.d"></a>
### 2.2.d — إدارة التحديثات باستخدام Azure Update Manager (Manage updates by using Azure Update Manager)

#### الشرح

إدارة التحديثات أهم عمل أمني متكرر للمسؤول. ضمن الهدف 2.2 يقدم **Azure Update Manager** لوحة واحدة لتقييم التحديثات وتثبيتها وجدولتها على **أجهزة Azure** و**خوادم Arc** (محلية أو في سحابات أخرى)، لأنظمة Windows وLinux. وهو خدمة أصلية في Azure **لا تحتاج وكيلاً إضافياً ولا مساحة Log Analytics ولا حساب Automation**: يكفي وكيل Azure VM في أجهزة Azure، أو وكيل Connected Machine في خوادم Arc، ويُثبت امتداد التحديث تلقائياً عند الحاجة. وقد حل محل الحل القديم **Automation Update Management** الذي اعتمد على وكيل Log Analytics وتوقف في أغسطس 2024.

**مصدر التحديثات:** لا يغير Update Manager مصدر التحديث على الخادم؛ يستخدم ما هو مضبوط فيه: **Windows Update** أو **Microsoft Update** أو خادم **WSUS** داخلي. فإن كان الخادم موجهاً إلى WSUS، فلن يُثبت إلا ما وافق عليه WSUS.

**القدرات الأساسية:**

| القدرة | الوصف |
|---|---|
| **التقييم عند الطلب (Check for updates)** | فحص فوري يبين التحديثات الناقصة مصنفة |
| **التقييم الدوري (Periodic assessment)** | فحص تلقائي كل 24 ساعة تقريباً؛ يُفعَّل لكل جهاز أو على نطاق واسع بسياسة Azure Policy |
| **التحديث لمرة واحدة (One-time update / Install now)** | تثبيت فوري خارج أي جدول، مثلاً لثغرة طارئة |
| **الجدولة (Scheduled patching)** | عبر **إعداد صيانة (Maintenance configuration)** من النوع `InGuestPatch` يحدد النافذة الزمنية والتكرار والتصنيفات وخيار إعادة التشغيل |
| **النطاقات الديناميكية (Dynamic scopes)** | ربط الجدول بمعايير (اشتراكات، مجموعات موارد، مواقع، نوع نظام التشغيل، وسوم) بدلاً من قائمة أجهزة ثابتة، فيدخل كل خادم جديد يحمل الوسم المناسب تلقائياً |
| **أحداث قبل وبعد (Pre/Post events)** | تشغيل كتيب Automation أو Function أو Webhook عبر Event Grid قبل النافذة أو بعدها، مثل إيقاف تطبيق أو أخذ لقطة |
| **التحديث الساخن (Hotpatching)** | لأجهزة Azure بصور Windows Server 2022/2025 Datacenter: Azure Edition، ولخوادم Windows Server 2025 Standard وDatacenter المتصلة بـ Arc بعد تفعيل الميزة من بوابة Arc |
| **التقارير** | لوحة امتثال في البوابة ومصنفات (Workbooks) وتنبيهات، والسجل محفوظ في **Azure Resource Graph**: آخر تقييمات 7 أيام، وسجل عمليات التثبيت 30 يوماً، للاستعلام والتقارير |

**إعداد الصيانة بالتفصيل:** يحدد:

- **وقت البدء والمنطقة الزمنية والمدة**، مع تكرار (يومي أو أسبوعي أو شهري، مثل «ثاني ثلاثاء» أو «السبت الأخير»). المدة يجب أن تتسع للتثبيت وإعادة التشغيل، والخدمة تحجز جزءاً من النافذة في نهايتها لإعادة التشغيل، فلا تبدأ تثبيتات جديدة إذا قارب الوقت على الانتهاء.
- **التصنيفات (Classifications)** لـ Windows: Critical وSecurity وUpdate rollups وFeature packs وService packs وDefinition updates وTools وUpdates، مع إمكانية **تضمين أو استثناء أرقام KB** بعينها.
- **إعادة التشغيل (Reboot setting):** `IfRequired` (الافتراضي المعتاد) أو `Never` أو `Always`.

**شرط مهم لأجهزة Azure فقط:** لكي يعمل الجدول على جهاز Azure يجب ضبط **وضع تنسيق التحديث (Patch orchestration)** على **Customer Managed Schedules** (أي `AutomaticByPlatform` مع خاصية تجاوز فحوص المنصة عند الجدولة). أما خوادم Arc فلا تحتاج هذا الإعداد. وفي أجهزة Azure يجب أيضاً ألا يتعارض الجدول مع التحديث التلقائي داخل Windows؛ من الأفضل أن يتولى Update Manager التحكم ويُعطل التثبيت التلقائي المحلي.

**التحديث الساخن:** يثبت تحديثات الأمان الشهرية **دون إعادة تشغيل** لأنه يعدل الكود في الذاكرة للعمليات العاملة. لكن كل ثلاثة أشهر يأتي **تحديث أساس مخطط (Planned baseline)** تراكمي يتطلب إعادة تشغيل (مثلاً يناير ثم Hotpatch في فبراير ومارس)، فتصبح إعادات التشغيل المخططة نحو أربع في السنة مع ثمانية إصدارات Hotpatch، وقد يأتي **أساس غير مخطط** لثغرة طارئة لا تصلح كـ Hotpatch. ولا يشمل Hotpatch التحديثات غير الأمنية ولا تحديثات .NET ولا التعريفات والبرامج الثابتة، فهذه ما زالت تتطلب إعادة تشغيل. ومن متطلباته على خوادم Arc تفعيل الأمان المبني على المحاكاة الافتراضية (VBS). وكان Hotpatch لخوادم Arc اشتراكاً مدفوعاً، ثم أعلنت Microsoft إتاحته دون تكلفة إضافية لـ Windows Server 2025 عبر Arc؛ راجع الشروط الحالية.

**التسعير والصلاحيات:** لأجهزة Azure لا رسوم إضافية للخدمة، أما خوادم Arc فتُحتسب رسوم شهرية لكل خادم إلا إذا كانت مشمولة بـ ESU عبر Arc أو Defender for Servers Plan 2 أو Windows Server Management enabled by Azure Arc، حسب شروط Microsoft الحالية. وتنفيذ العمليات يحتاج صلاحيات على الأجهزة وعلى موارد `Microsoft.Maintenance`. ويُثبت على خوادم Arc امتداد التحديث `Microsoft.SoftwareUpdateManagement/WindowsOsUpdateExtension` تلقائياً عند أول عملية.

#### مثال عملي

سياسة الشركة: خوادم الفروع (Arc) تحمل الوسم `PatchGroup=Branch-Sat`، وتُحدّث كل سبت الساعة 01:00 بتوقيت الرياض لمدة ثلاث ساعات، بالتصنيفين Critical وSecurity، مع إعادة تشغيل عند الحاجة.

**عبر البوابة:** **Azure Update Manager > Machines** للتقييم عند الطلب، ثم **Maintenance configurations > Create**: الاسم `mc-branch-saturday`، والنطاق `Guest (Azure VM, Arc-enabled VMs/servers)`، ثم **Schedule** بالأسبوعي يوم السبت 01:00 لمدة 03:00، ثم **Dynamic scopes** بالوسم `PatchGroup = Branch-Sat` ونوع النظام Windows، ثم **Updates** باختيار Critical وSecurity وReboot `Reboot if required`.

**وبـ Azure PowerShell** (وحدة Az.Maintenance):

```powershell
$params = @{
    ResourceGroupName                         = 'rg-patching'
    Name                                      = 'mc-branch-saturday'
    Location                                  = 'westeurope'
    MaintenanceScope                          = 'InGuestPatch'
    StartDateTime                             = '2027-01-02 01:00'
    TimeZone                                  = 'Arab Standard Time'
    Duration                                  = '03:00'
    RecurEvery                                = 'Week Saturday'
    InstallPatchRebootSetting                 = 'IfRequired'
    WindowParameterClassificationToInclude    = 'Critical','Security'
    ExtensionProperty                         = @{ InGuestPatchMode = 'User' }
}
New-AzMaintenanceConfiguration @params
```

إنشاء إعداد الصيانة وحده لا يحدّث شيئاً؛ يجب ربط الأجهزة به، إما بنطاق ديناميكي (Dynamic scope) كما في البوابة، أو بإسناد مباشر لكل جهاز بـ `New-AzConfigurationAssignment` (مع `-ProviderName Microsoft.HybridCompute -ResourceType machines` لخوادم Arc).

**تقييم فوري لخادم Arc واحد** قبل الجدول (وحدة Az.ConnectedMachine):

```powershell
Invoke-AzConnectedAssessMachinePatch -ResourceGroupName 'rg-arc-branch' -Name 'BR-FS01'
```

ومن Azure Resource Graph لعرض آخر نتيجة تقييم لكل خادم:

```text
patchassessmentresources
| where type =~ "microsoft.hybridcompute/machines/patchassessmentresults"
| project machine = tostring(split(id, "/")[8]), status = properties.status, lastModified = properties.lastModifiedDateTime
```

```mermaid
flowchart LR
    T["وسم PatchGroup=Branch-Sat"] --> DS["نطاق ديناميكي"]
    DS --> MC["إعداد صيانة mc-branch-saturday<br/>السبت 01:00 — 3 ساعات<br/>Critical + Security — IfRequired"]
    MC --> PRE["حدث قبلي<br/>كتيب يوقف التطبيق"]
    PRE --> I["تثبيت على BR-FS01 وBR-FS02...<br/>من مصدر التحديث المضبوط (WU أو WSUS)"]
    I --> POST["حدث بعدي<br/>كتيب يتحقق من الخدمات"]
    I --> ARG["النتائج في Azure Resource Graph<br/>التثبيت 30 يوماً — التقييم 7 أيام"]
```

#### الأخطاء الشائعة

- **انتظار التثبيت المجدول على جهاز Azure لم يُضبط على Customer Managed Schedules**، فلا يحدث شيء.
- **ربط الجدول بقائمة أجهزة ثابتة** بدلاً من نطاق ديناميكي، فتُنسى الخوادم الجديدة.
- **نافذة صيانة قصيرة جداً** فلا تكتمل التحديثات الكبيرة وإعادة التشغيل.
- **التوقع أن Update Manager يتجاوز WSUS**؛ هو يحترم مصدر التحديث المضبوط على الخادم.
- **ترك التحديث التلقائي المحلي في Windows مفعلاً** مع جدول Update Manager، فيعيد الخادم التشغيل في وقت غير متوقع.
- **الخلط مع Automation Update Management القديم** ومحاولة إنشاء مساحة Log Analytics أو تثبيت MMA له.

#### استكشاف الأعطال

1. **Update Manager > History** يعرض كل عملية تقييم أو تثبيت مع رسالة الخطأ لكل جهاز.
2. لخوادم Arc: `azcmagent show` لحالة الاتصال، وتأكد من نجاح امتداد التحديث في صفحة الامتدادات.
3. على الخادم: سجل **Windows Update** المعتاد (`Get-WindowsUpdateLog`) وإعدادات WSUS في `HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate`.
4. تحقق من أن الجهاز داخل النطاق الديناميكي فعلاً (الوسم مكتوب بدقة، ونوع النظام صحيح) من صفحة إعداد الصيانة.
5. لأجهزة Azure: راجع خاصية Patch orchestration في **Updates > Update settings**.

#### نقاط مهمة للامتحان

- Update Manager يدير أجهزة Azure **وخوادم Arc** دون مساحة Log Analytics أو حساب Automation؛ وحل Automation Update Management القديم متوقف.
- الجدولة عبر **Maintenance configuration** بنطاق **InGuestPatch**، مع **Dynamic scopes** حسب الوسوم والمجموعات.
- التقييم الدوري كل 24 ساعة تقريباً، ويُفعَّل على نطاق واسع بسياسة Azure Policy.
- أجهزة Azure تحتاج Patch orchestration = **Customer Managed Schedules** للجدولة؛ Arc لا يحتاج ذلك.
- يحترم مصدر التحديث المحلي (WSUS)؛ وسجل التثبيت في Azure Resource Graph لمدة 30 يوماً (وتاريخ التقييمات 7 أيام).
- Hotpatch لـ Windows Server 2025: تحديثات شهرية دون إعادة تشغيل، وتحديث أساس كل ثلاثة أشهر يتطلبها.

#### أسئلة مراجعة

1. أنشأت إعداد صيانة وربطت به عشرة أجهزة Azure، وجاء موعد النافذة ولم يُثبت شيء. أجهزة Arc في الجدول نفسه تحدّثت. ما السبب المرجح؟
   <details><summary>الإجابة</summary>أجهزة Azure لم يُضبط فيها Patch orchestration على Customer Managed Schedules، وهو شرط للجدولة في أجهزة Azure فقط.</details>
2. تريد أن يدخل كل خادم فرع جديد تلقائياً في جدول التحديث الأسبوعي دون تعديل الجدول. كيف؟
   <details><summary>الإجابة</summary>استخدم نطاقاً ديناميكياً (Dynamic scope) في إعداد الصيانة مبنياً على وسم يُضاف للخادم عند تسجيله في Arc (مثل `PatchGroup=Branch-Sat`).</details>
3. الخوادم موجهة إلى WSUS، وتحديث أمني لم يوافق عليه فريق WSUS بعد. هل سيثبته Update Manager في النافذة القادمة؟
   <details><summary>الإجابة</summary>لا؛ Update Manager يستخدم مصدر التحديث المضبوط على الخادم، فلا يرى إلا التحديثات الموافق عليها في WSUS.</details>
4. تطبيق على الخوادم يجب إيقافه بشكل منظم قبل التحديث وتشغيله بعده. ما الميزة المناسبة؟
   <details><summary>الإجابة</summary>الأحداث القبلية والبعدية (Pre/Post events) في إعداد الصيانة، التي تشغل مثلاً كتيب Azure Automation أو Azure Function عبر Event Grid.</details>
5. لماذا تنخفض إعادات التشغيل بسبب التحديث في خادم Windows Server 2025 يستخدم Hotpatch، ولماذا لا تختفي تماماً؟
   <details><summary>الإجابة</summary>لأن تحديثات Hotpatch الشهرية تُطبق في الذاكرة دون إعادة تشغيل، لكن تحديثات الأساس التراكمية كل ثلاثة أشهر (والأساس غير المخطط عند الطوارئ) تتطلب إعادة تشغيل، وكذلك التحديثات غير المشمولة مثل .NET والتعريفات.</details>

#### اللابات وبنك الأسئلة

- لا يوجد في المستودع حالياً لاب لـ Azure Update Manager ولا بنك أسئلة لهذا الموضوع.
- [وحدة 04-06: النسخ الاحتياطي وWSUS](../../../windows-server/04-infrastructure-services/06-backup-and-wsus/README.md) — أقرب وحدة، وتشرح WSUS الذي يحترمه Update Manager كمصدر للتحديثات.
- القسم [2.2.a](#topic-2.2.a) لربط الخوادم بـ Arc، والقسم [2.2.e](#topic-2.2.e) للكتيبات المستخدمة في الأحداث القبلية والبعدية.

<a id="topic-2.2.e"></a>
### 2.2.e — إنشاء كتيبات Azure Automation وتشغيلها (Create and run Azure Automation runbooks)

#### الشرح

آخر موضوعات الهدف 2.2 هو الأتمتة. **Azure Automation** خدمة تشغّل سكربتاتك في Azure دون أن تدير خادماً لتشغيلها، وتسمى هذه السكربتات **كتيبات التشغيل (Runbooks)**. وكل شيء يبدأ من **حساب Automation (Automation account)**، وهو المورد الذي يحوي الكتيبات وأصولها (Assets) وجداولها وعمالها الهجينة.

**أنواع الكتيبات:**

| النوع | ملاحظات |
|---|---|
| **PowerShell** | الأكثر استخداماً؛ بإصدارات تشغيل PowerShell 5.1 أو PowerShell 7.x (الإصدارات المتاحة تتغير مع الوقت، وتُختار عبر **بيئات التشغيل Runtime environments** التي تحدد إصدار اللغة والوحدات) |
| **Python** | إصدارات Python 3 حسب المتاح |
| **رسومي (Graphical)** | تصميم بالسحب والإفلات فوق PowerShell 5.1 |
| **PowerShell Workflow** | قديم، يدعم نقاط الحفظ (Checkpoints)، ولا يعمل على PowerShell 7؛ يُفضل تجنبه في الجديد |

**دورة حياة الكتيب:** إنشاء أو استيراد ← تحرير (المسودة Draft) ← **اختبار** في لوحة الاختبار (Test pane) ← **نشر (Publish)** ← تشغيل. والنسخة المنشورة هي ما يعمل فعلياً؛ تعديل المسودة لا يؤثر على الإنتاج حتى تُنشر من جديد.

**طرق التشغيل:**

1. يدوياً من البوابة أو بـ `Start-AzAutomationRunbook`.
2. **جدول (Schedule)** مرة واحدة أو متكرر، يُربط بالكتيب مع قيم المعاملات.
3. **Webhook**: رابط HTTPS يبدأ الكتيب عند استدعائه بـ POST، مفيد للتكامل مع أنظمة خارجية. **الرابط يظهر مرة واحدة فقط عند الإنشاء** وله تاريخ انتهاء، ويعامل كسر لأن من يملكه يستطيع تشغيل الكتيب.
4. من خدمات أخرى: تنبيهات Azure Monitor (Action group)، وأحداث Update Manager القبلية والبعدية، وLogic Apps، وEvent Grid.

**المصادقة على Azure من داخل الكتيب:** الطريقة الحالية هي **الهوية المُدارة (Managed identity)** لحساب Automation، المعينة من النظام أو من المستخدم، ويمنحها المسؤول أدوار RBAC بأقل صلاحية على الموارد المطلوبة، ثم يتصل الكتيب بـ `Connect-AzAccount -Identity`. أما **حسابات Run As** القديمة المعتمدة على الشهادات فقد أُوقفت في سبتمبر 2023.

**الأصول المشتركة (Shared assets):** **المتغيرات (Variables)** ويمكن تشفيرها، و**بيانات الاعتماد (Credentials)** تُقرأ داخل الكتيب بـ `Get-AutomationPSCredential`، و**الشهادات**، و**الاتصالات (Connections)**، و**الجداول**، و**الوحدات (Modules)** التي تُستورد إلى بيئة التشغيل. وبهذا لا تُكتب الأسرار في نص الكتيب أبداً.

**أين يعمل الكتيب؟**

| | Azure sandbox (السحابي) | **Hybrid Runbook Worker** |
|---|---|---|
| المكان | بيئة معزولة مؤقتة في Azure | خادمك: جهاز Azure أو **خادم Arc** محلي |
| الوصول | موارد Azure العامة فقط | موارد شبكتك المحلية: AD وملفات وخدمات Windows |
| مدة التشغيل | محدودة بمبدأ **الحصة العادلة (Fair share)**: تُوقف المهمة بعد **3 ساعات** (ويستأنف Workflow من آخر نقطة حفظ) | لا يخضع لحد الساعات الثلاث |
| الهوية داخل الجهاز | — | حساب **Local System** افتراضياً، أو بيانات اعتماد مخصصة (Hybrid worker credentials) تُحدد لمجموعة العمال |

**العامل الهجين المبني على الامتداد (Extension-based):** هو الطريقة الحالية: تُنشئ **مجموعة عمال هجينة (Hybrid worker group)** في حساب Automation، وتضيف إليها خوادم Arc أو أجهزة Azure، فيُثبت امتداد `HybridWorkerForWindows` تلقائياً. أما العامل القديم المعتمد على وكيل Log Analytics (Agent-based) فتوقف في أغسطس 2024. وعند التشغيل تختار **«Run on: Hybrid Worker»** واسم المجموعة، فينفذ الكتيب أي عامل متاح فيها، ما يعطيك إتاحة عالية بوضع عاملين أو أكثر. ويتطلب العامل المبني على الامتداد هوية مُدارة معينة من النظام على الجهاز (تُفعَّل تلقائياً عند الإضافة إن لم تكن مفعلة)، وانتبه إلى الهوية التي يستخدمها `Connect-AzAccount -Identity` على عامل هجين: إن كانت الهوية المُدارة المعينة من النظام مفعلة على حساب Automation فهي المستخدمة (ولا تُستخدم الهوية المعينة من المستخدم لحساب Automation على العامل الهجين)، وإلا فتُستخدم هوية الجهاز نفسه (هوية خادم Arc أو جهاز Azure). امنح أدوار RBAC للهوية التي ستُستخدم فعلاً. ولاحظ أن الوحدات (Modules) التي يحتاجها الكتيب يجب أن تكون مثبتة على العامل نفسه.

**حالات المهمة (Job statuses):** Queued ثم Starting ثم Running، وتنتهي بـ Completed أو Failed أو Stopped أو Suspended. والمخرجات مقسمة إلى مسارات (Output وError وWarning وVerbose)، و**Verbose** لا يُسجل إلا إذا فعّلته في إعدادات تسجيل الكتيب.

#### مثال عملي

كتيب `Restart-StuckSpooler` يعمل على مجموعة عمال هجينة `hwg-branch` تضم خوادم Arc للفروع، ويعيد تشغيل خدمة الطباعة إذا توقفت، ويُشغّل يومياً وعند الطلب عبر Webhook.

**1) إنشاء الحساب ومجموعة العمال:** من البوابة: **Automation Accounts > Create** (مع تفعيل الهوية المُدارة المعينة من النظام)، ثم **Process Automation > Hybrid worker groups > Create hybrid worker group** باسم `hwg-branch`، وإضافة `BR-FS01` و`BR-FS02` من قائمة خوادم Arc.

**2) نص الكتيب** (ملف `Restart-StuckSpooler.ps1`):

```powershell
param([string]$ServiceName = 'Spooler')
$svc = Get-Service -Name $ServiceName -ErrorAction Stop
if ($svc.Status -ne 'Running') {
    Write-Output "$env:COMPUTERNAME : $ServiceName is $($svc.Status) - restarting"
    Start-Service -Name $ServiceName
} else {
    Write-Output "$env:COMPUTERNAME : $ServiceName is running"
}
```

**3) الاستيراد والنشر والجدولة والتشغيل** بوحدة Az.Automation:

```powershell
$aa = @{ ResourceGroupName = 'rg-automation'; AutomationAccountName = 'aa-corp-ops' }
Import-AzAutomationRunbook @aa -Name 'Restart-StuckSpooler' -Path '.\Restart-StuckSpooler.ps1' -Type PowerShell
Publish-AzAutomationRunbook @aa -Name 'Restart-StuckSpooler'

New-AzAutomationSchedule @aa -Name 'daily-0600' -StartTime (Get-Date '2027-01-01 06:00') -DayInterval 1 -TimeZone 'Arab Standard Time'
Register-AzAutomationScheduledRunbook @aa -RunbookName 'Restart-StuckSpooler' -ScheduleName 'daily-0600' -RunOn 'hwg-branch'

$job = Start-AzAutomationRunbook @aa -Name 'Restart-StuckSpooler' -RunOn 'hwg-branch'
# المهمة غير متزامنة: انتظر انتهاءها قبل قراءة المخرجات
do { Start-Sleep -Seconds 15; $j = Get-AzAutomationJob @aa -Id $job.JobId } while ($j.Status -notin 'Completed','Failed','Stopped','Suspended')
Get-AzAutomationJobOutput @aa -Id $job.JobId -Stream Output
```

مخرجات تمثيلية:

```text
StreamType Summary
---------- -------
Output     BR-FS01 : Spooler is Stopped - restarting
```

**4) Webhook:** `New-AzAutomationWebhook @aa -Name 'wh-spooler' -RunbookName 'Restart-StuckSpooler' -IsEnabled $true -ExpiryTime (Get-Date).AddMonths(6) -RunOn 'hwg-branch' -Force` يعيد كائناً فيه خاصية `WebhookURI`؛ احفظها فوراً في مخزن أسرار لأنها لن تظهر مرة أخرى.

```mermaid
flowchart LR
    S["جدول daily-0600"] --> J["مهمة Job في aa-corp-ops"]
    W["Webhook (POST HTTPS)"] --> J
    AL["تنبيه Azure Monitor"] --> J
    J -- "Run on: Azure" --> SB["Azure sandbox<br/>حد 3 ساعات<br/>Connect-AzAccount -Identity"]
    J -- "Run on: hwg-branch" --> HW["عامل هجين على BR-FS01<br/>امتداد HybridWorkerForWindows<br/>يعمل بهوية SYSTEM"]
    HW --> L["موارد محلية:<br/>خدمات Windows وAD والملفات"]
```

#### الأخطاء الشائعة

- **تعديل الكتيب دون نشره** ثم الاستغراب من أن الجدول ما زال ينفذ النسخة القديمة.
- **تشغيل كتيب يحتاج موارد محلية في Azure sandbox** فيفشل الوصول إلى الخوادم الداخلية؛ يجب اختيار العامل الهجين.
- **كتابة كلمات المرور في نص الكتيب** بدلاً من أصول Credentials أو الهوية المُدارة.
- **منح الهوية المُدارة دور Contributor على الاشتراك كله** بدلاً من أقل صلاحية على مجموعة الموارد المطلوبة.
- **عدم حفظ رابط Webhook عند إنشائه**، أو نسيان تاريخ انتهائه فيتوقف التكامل فجأة.
- **مهام طويلة في الـ sandbox** تتجاوز 3 ساعات فتتوقف؛ الحل عامل هجين أو تقسيم العمل.
- **الاعتماد على العامل الهجين القديم** المبني على وكيل Log Analytics بعد توقفه.

#### استكشاف الأعطال

1. **Jobs** في حساب Automation: الحالة ومسارات Output وError وException لكل مهمة.
2. كتيب عالق في **Queued** على مجموعة هجينة: لا يوجد عامل متاح؛ تحقق من حالة العمال في المجموعة، ومن امتداد `HybridWorkerForWindows` على خادم Arc، ومن اتصال الخادم.
3. أخطاء الصلاحية من `Connect-AzAccount -Identity`: تحقق من تفعيل الهوية المُدارة ومن أدوار RBAC الممنوحة لها.
4. وحدة غير موجودة: تأكد أن الوحدة مستوردة في بيئة التشغيل الصحيحة (إصدار PowerShell المناسب)، وعلى العامل الهجين تأكد أنها مثبتة على الخادم نفسه.
5. على العامل: سجلات الامتداد ووقت تشغيل المهام تحت `C:\WindowsAzure\Logs\Plugins\Microsoft.Azure.Automation.HybridWorker.HybridWorkerForWindows`، وأحداث حالة المهام في سجل **Applications and Services Logs > Microsoft-SMA > Operational**، وملفات الامتداد نفسه تحت `C:\Packages\Plugins\`. وإن استخدمت بيانات اعتماد مخصصة لمجموعة العمال فامنح الحساب صلاحيات القراءة على هذه المجلدات (وعلى `C:\ProgramData\AzureConnectedMachineAgent\Tokens` في خوادم Arc) وإلا عُلّقت المهام (Suspended).

#### نقاط مهمة للامتحان

- الكتيب: مسودة ← اختبار ← **نشر** ← تشغيل؛ النسخة المنشورة فقط تعمل في الجداول والـ Webhooks.
- المصادقة الحالية **الهوية المُدارة** (`Connect-AzAccount -Identity`)؛ حسابات Run As متوقفة.
- الـ sandbox يوقف المهام بعد **3 ساعات** (Fair share)، والعامل الهجين لا يخضع لهذا الحد ويصل للموارد المحلية.
- العامل الهجين الحالي **مبني على الامتداد** ويعمل على أجهزة Azure وخوادم Arc، ضمن **Hybrid worker group**.
- رابط **Webhook** يظهر مرة واحدة فقط عند الإنشاء وله تاريخ انتهاء.
- الأسرار في أصول **Credentials** أو المتغيرات المشفرة، وتُقرأ بـ `Get-AutomationPSCredential`.

#### أسئلة مراجعة

1. كتيب يعيد تشغيل خدمة على خادم ملفات محلي متصل بـ Arc، ويفشل عند تشغيله من البوابة بإعدادات التشغيل الافتراضية. ما السبب؟
   <details><summary>الإجابة</summary>الإعداد الافتراضي يشغّل الكتيب في Azure sandbox الذي لا يرى الشبكة المحلية. يجب إضافة الخادم إلى مجموعة عمال هجينة واختيار «Run on: Hybrid Worker».</details>
2. كتيب يحتاج قراءة حسابات تخزين في اشتراك واحد. كيف تمنحه الصلاحية بأمان؟
   <details><summary>الإجابة</summary>تفعيل الهوية المُدارة لحساب Automation ومنحها دوراً للقراءة على النطاق المطلوب فقط، ثم استخدام `Connect-AzAccount -Identity` داخل الكتيب، دون أي كلمات مرور أو شهادات.</details>
3. عدّلت كتيباً مجدولاً وأضفت خطوة جديدة، لكن المهمة التالية لم تنفذها. لماذا؟
   <details><summary>الإجابة</summary>التعديل بقي في المسودة؛ الجداول تشغّل النسخة المنشورة فقط، فيجب نشر الكتيب.</details>
4. مهمة تنسخ ملفات كبيرة تتوقف دائماً بعد نحو ثلاث ساعات في Azure. ما الحل؟
   <details><summary>الإجابة</summary>الـ sandbox يطبق حد الحصة العادلة (3 ساعات). شغّل الكتيب على عامل هجين لا يخضع لهذا الحد، أو قسّم العمل إلى مهام أقصر.</details>
5. فقدت رابط Webhook لكتيب بعد إنشائه. هل يمكن استرجاعه من البوابة؟
   <details><summary>الإجابة</summary>لا؛ الرابط يظهر مرة واحدة عند الإنشاء. أنشئ Webhook جديداً، واحذف القديم إن لم يعد مستخدماً، واحفظ الرابط في مخزن أسرار.</details>

#### اللابات وبنك الأسئلة

- لا يوجد في المستودع حالياً لاب لـ Azure Automation ولا بنك أسئلة لهذا الموضوع.
- [وحدة 01-02: إدارة PowerShell](../../../windows-server/01-fundamentals/02-powershell-administration/README.md) — أقرب وحدة، وفيها كتابة السكربتات الآمنة التي تُبنى عليها الكتيبات.
- [لاب 01-02-02: وحدة جرد CIM والتقارير ومهمة مجدولة بـ gMSA](../../../windows-server/01-fundamentals/02-powershell-administration/labs/win-lab-01-02-02-cim-inventory-reporting/README.md) — المستوى المتوسط، وهو المكافئ المحلي للأتمتة المجدولة.
- القسم [2.2.c](#topic-2.2.c) لامتداد العامل الهجين، والقسم [2.2.d](#topic-2.2.d) للأحداث القبلية والبعدية.
