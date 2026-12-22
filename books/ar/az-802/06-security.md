## الفصل 6 — تأمين بنية Windows Server (Secure Windows Server infrastructure)

يحمل هذا المجال نحو 12.5% من وزن الامتحان، لكنه يتقاطع مع كل فصل آخر: فالخادم الذي ننشره في الفصل الأول والجهاز الافتراضي في الفصل الثالث والملفات في الفصل الخامس كلها بلا قيمة إذا استطاع مهاجم أن يسرق بيانات اعتماد مسؤول واحد ويتنقل بها. لذلك ينقسم الفصل إلى هدفين رسميين. الأول **تأمين نظام التشغيل Windows Server** نفسه: حماية الذاكرة من الاستغلال (Exploit protection)، والسماح بتشغيل البرامج الموثوقة فقط (Application Control for Windows)، وعزل الأسرار بالحماية المبنية على الافتراضية (Credential Guard)، وفحص سمعة الملفات والمواقع (SmartScreen)، وفرض الإعدادات بنهج المجموعة (Group Policy) أو بمنصة OSConfig الجديدة في Windows Server 2025، وإدارة كلمات مرور المسؤول المحلي بـ Windows LAPS، وربط الخوادم بخطط Microsoft Defender for Servers، وضبط الجدار الناري وقواعد أمان الاتصال (IPsec).

والهدف الثاني **تأمين خدمات مجال Active Directory**: سياسات كلمات المرور الافتراضية والدقيقة، وحظر كلمات المرور الضعيفة بـ Microsoft Entra Password Protection، ومجموعة Protected Users، وتقوية وحدات التحكم بالمجال وتقييد الوصول إليها، وخيارات أمان حسابات المستخدمين والمجموعات الإدارية المدمجة، وتفويض الإدارة (Delegation)، وأخيراً بروتوكولات المصادقة وطرقها مثل Kerberos وNTLM. والخيط الذي يربط الأقسام كلها هو نموذج الطبقات (Tiering): أسرار الطبقة 0 لا تُكتب أبداً على جهاز أقل منها، وكل إعداد قوي يبدأ بوضع التدقيق (Audit) قبل الفرض (Enforce). الخط الأساسي هو Windows Server 2025 مع الإشارة إلى 2022 حيث يختلف السلوك، والمخرجات في الأمثلة تمثيلية ما لم يُذكر غير ذلك.

<a id="topic-6.1.a"></a>
### 6.1.a — إعداد الحماية من الاستغلال وإدارتها (Configure and manage exploit protection)

#### الشرح

**الحماية من الاستغلال (Exploit protection)** مجموعة من وسائل التخفيف (Mitigations) المدمجة في Windows Server منذ 2016 (الإصدار 1709 فما بعده)، وهي الوريث المدمج لأداة EMET القديمة، وتعد جزءاً من حزمة Microsoft Defender Exploit Guard التي تضم أيضاً قواعد تقليل سطح الهجوم (ASR) وحماية الشبكة (Network protection) والوصول المتحكم به للمجلدات (Controlled folder access). الفكرة أن المهاجم الذي يجد ثغرة في برنامج، مثل تجاوز سعة المخزن المؤقت (Buffer overflow)، يحتاج بعدها إلى تنفيذ شيفرته في الذاكرة؛ ووسائل التخفيف لا تصلح الثغرة نفسها، بل تجعل تحويلها إلى تنفيذ شيفرة صعباً أو مستحيلاً. ولا تحتاج الحماية من الاستغلال إلى أن يكون Microsoft Defender Antivirus هو برنامج الحماية النشط، فهي تعمل حتى مع برنامج مكافحة فيروسات من طرف ثالث.

**مستويان للإعداد:**

- **إعدادات النظام (System settings):** تطبق على كل العمليات، وفيها ست وسائل فقط: حارس تدفق التحكم (CFG)، ومنع تنفيذ البيانات (DEP)، وفرض العشوائية على الصور (Mandatory ASLR)، وعشوائية تخصيص الذاكرة (Bottom-up ASLR)، والتحقق من سلاسل الاستثناءات (SEHOP)، والتحقق من سلامة الكومة (Heap integrity). ولكل منها قيمة افتراضية: معظمها مفعّل افتراضياً، بينما Mandatory ASLR معطّل افتراضياً لأنه قد يكسر برامج قديمة لم تُبنَ لتقبل إعادة التوطين.
- **إعدادات البرامج (Program settings):** تطبق على ملف تنفيذي محدد بالاسم (مثل `w3wp.exe`) أو بالمسار الكامل، وتتجاوز إعداد النظام لهذا البرنامج فقط. وهنا توجد وسائل لا تتوفر إلا على مستوى البرنامج، مثل حارس الشيفرة العشوائية (ACG) الذي يمنع إنشاء صفحات ذاكرة قابلة للتنفيذ، و«منع العمليات الفرعية» (Do not allow child processes)، و«حجب الصور البعيدة» و«حجب الصور منخفضة السلامة»، و«حارس سلامة الشيفرة» (Code integrity guard) الذي لا يسمح إلا بتحميل مكتبات موقعة من Microsoft، و«تعطيل استدعاءات Win32k»، ومرشحات عناوين التصدير والاستيراد (EAF/IAF)، ووسائل ROP مثل التحقق من سلامة المكدس (StackPivot) ومحاكاة التنفيذ (SimExec).

**وضع التدقيق (Audit mode):** بعض وسائل البرامج فقط لها وضع تدقيق، مثل ACG ومنع العمليات الفرعية وحجب الخطوط غير الموثوقة وحارس سلامة الشيفرة وتعطيل Win32k؛ في هذا الوضع يُسجَّل الحدث ولا يُمنع البرنامج، فتعرف أثر الإعداد قبل فرضه. أما وسائل النظام الست وكثير من وسائل ROP فليس لها وضع تدقيق، ولذلك يجب اختبارها على خادم تجريبي.

**أدوات الإدارة:**

| الأداة | الاستخدام |
|---|---|
| تطبيق Windows Security | *App & browser control > Exploit protection settings* على خادم واحد (في Desktop Experience) |
| PowerShell | `Get-ProcessMitigation` للعرض، و`Set-ProcessMitigation` للتعديل، والتصدير والاستيراد بملف XML |
| نهج المجموعة | *Computer Configuration > Administrative Templates > Windows Components > Microsoft Defender Exploit Guard > Exploit Protection > Use a common set of exploit protection settings* مع مسار ملف XML |
| Intune وMicrosoft Defender for Endpoint | سياسات الحماية من الاستغلال للأجهزة المسجلة |

**دورة العمل المعتمدة:** تضبط الإعدادات على خادم مرجعي، وتصدّرها إلى XML بالأمر `Get-ProcessMitigation -RegistryConfigFilePath`، ثم توزعها بنهج المجموعة على كل الخوادم من مسار يستطيع كل خادم قراءته (مثل مشاركة `NETLOGON`). ويطبق `Set-ProcessMitigation -PolicyFilePath` الملف محلياً، ويحوّل `ConvertTo-ProcessMitigationPolicy` ملفات EMET القديمة إلى الصيغة الجديدة. وتُخزن الإعدادات في السجل تحت مفاتيح *Image File Execution Options*، ولذلك تظهر أيضاً في أدوات مقارنة السجل.

**أين تُرى الأحداث:** في *Applications and Services Logs > Microsoft > Windows > Security-Mitigations* بفرعيه *KernelMode* و*UserMode*، وفي سجل *Microsoft-Windows-Win32k/Operational* لبعض الوسائل. وعند ربط الخادم بـ Defender for Endpoint تظهر هذه الأحداث في بوابة Defender أيضاً.

```mermaid
flowchart LR
    REF["خادم مرجعي<br/>ضبط وتجربة"] -->|"Get-ProcessMitigation<br/>-RegistryConfigFilePath"| XML["ep-approved.xml<br/>في NETLOGON"]
    XML --> GPO["GPO: Use a common set of<br/>exploit protection settings"]
    GPO --> S1["SRV01"]
    GPO --> S2["SRV02"]
    S1 --> LOG["Security-Mitigations<br/>أحداث التدقيق والمنع"]
```

#### مثال عملي

خادم ويب داخلي `WEB01.corp.example.com` يشغّل تطبيقاً قديماً `LegacyApp.exe`. المطلوب فرض DEP وSEHOP على النظام، وتجربة «منع العمليات الفرعية» على التطبيق في وضع التدقيق قبل فرضه، ثم توزيع الإعدادات على خوادم الويب.

```powershell
# 1) عرض إعدادات النظام الحالية
Get-ProcessMitigation -System

# 2) تفعيل DEP وSEHOP على مستوى النظام (يلزم إعادة تشغيل لبعض الوسائل)
Set-ProcessMitigation -System -Enable DEP,SEHOP

# 3) تجربة منع العمليات الفرعية للتطبيق في وضع التدقيق أولاً
Set-ProcessMitigation -Name LegacyApp.exe -Enable AuditChildProcess

# 4) بعد أسبوع من المراقبة دون أحداث غير متوقعة: الفرض
Set-ProcessMitigation -Name LegacyApp.exe -Disable AuditChildProcess -Enable DisallowChildProcessCreation

# 5) تصدير الإعدادات المعتمدة ونسخها إلى مسار يقرؤه كل خادم
Get-ProcessMitigation -RegistryConfigFilePath C:\EP\ep-approved.xml
Copy-Item C:\EP\ep-approved.xml \\corp.example.com\NETLOGON\ep-approved.xml

# 6) التحقق من إعداد البرنامج
Get-ProcessMitigation -Name LegacyApp.exe | Select-Object -ExpandProperty ChildProcess
```

مخرجات تمثيلية للخطوة 6:

```text
DisallowChildProcessCreation : ON
Audit                        : OFF
EnableAuditOnly              : OFF
```

ثم في محرر GPO المرتبط بوحدة `OU=Web,OU=Servers`: *Use a common set of exploit protection settings* = **Enabled**، والمسار `\\corp.example.com\NETLOGON\ep-approved.xml`، ثم `gpupdate /force` على الخوادم والتحقق بالأمر نفسه.

#### الأخطاء الشائعة

- **تفعيل Mandatory ASLR على مستوى النظام دفعة واحدة:** برامج قديمة لم تُبنَ بدعم إعادة التوطين تتوقف عن العمل؛ ابدأ به على مستوى برنامج واحد.
- **فرض وسيلة بلا وضع تدقيق مباشرة في الإنتاج،** مثل ACG على تطبيق يولّد شيفرة أثناء التشغيل (JIT) كمحركات .NET وJavaScript، فيتوقف التطبيق.
- **وضع ملف XML في مسار محلي أو مشاركة لا يقرؤها حساب الكمبيوتر:** نهج المجموعة يُطبَّق بلا خطأ واضح لكن الإعدادات لا تصل.
- **الخلط بين الحماية من الاستغلال وقواعد ASR:** كلاهما جزء من Exploit Guard لكن ASR تعتمد على Defender Antivirus وتمنع سلوكيات (مثل تشغيل ماكرو)، أما الحماية من الاستغلال فتحمي الذاكرة.
- **تعديل الإعدادات يدوياً على خادم يستقبل XML من GPO:** التعديل يُستبدل عند تحديث النهج التالي.

#### استكشاف الأعطال

1. برنامج توقف بعد تطبيق النهج: افتح سجل *Security-Mitigations* وابحث عن حدث يذكر اسم العملية والوسيلة التي منعته.
2. نفّذ `Get-ProcessMitigation -Name <exe>` لترى الوسائل الفعلية؛ القيمة `NOTSET` تعني أن البرنامج يرث إعداد النظام.
3. عطّل الوسيلة المسببة بالأمر `Set-ProcessMitigation -Name <exe> -Disable <Mitigation>` كإصلاح مؤقت، ثم صحح الملف المعتمد في المصدر (XML وGPO) وإلا عاد الخلل.
4. لم تصل الإعدادات: `gpresult /h` لتأكيد تطبيق GPO، ثم تحقق أن حساب الكمبيوتر يستطيع قراءة ملف XML.
5. لتحديد هل السبب وسيلة نظام أم برنامج، قارن `Get-ProcessMitigation -System` بإعداد البرنامج.

#### نقاط مهمة للامتحان

- ست وسائل فقط على مستوى النظام: CFG وDEP وMandatory ASLR وBottom-up ASLR وSEHOP وHeap integrity، والبقية على مستوى البرنامج فقط.
- `Get-ProcessMitigation -RegistryConfigFilePath` للتصدير، و`Set-ProcessMitigation -PolicyFilePath` للاستيراد، والتوزيع بإعداد GPO *Use a common set of exploit protection settings*.
- وضع التدقيق متاح لبعض وسائل البرامج فقط (مثل ACG ومنع العمليات الفرعية وحارس سلامة الشيفرة).
- لا تعتمد الحماية من الاستغلال على أن يكون Defender Antivirus هو المحرك النشط، وهي البديل المدمج لـ EMET.
- الأحداث في سجل *Microsoft-Windows-Security-Mitigations*.

#### أسئلة مراجعة

1. تريد توزيع إعدادات حماية من الاستغلال جربتها على خادم واحد إلى 40 خادماً في المجال. ما الخطوات؟
   <details><summary>الإجابة</summary>تصدير الإعدادات بالأمر `Get-ProcessMitigation -RegistryConfigFilePath <file>.xml`، ووضع الملف في مشاركة يقرؤها حساب كل كمبيوتر، ثم تفعيل إعداد GPO *Use a common set of exploit protection settings* بمسار الملف وربطه بوحدة الخوادم.</details>
2. مدير التطبيقات يخشى أن يكسر «منع العمليات الفرعية» تطبيق التقارير. كيف تقيس الأثر دون مخاطرة؟
   <details><summary>الإجابة</summary>بتفعيل وضع التدقيق `AuditChildProcess` لهذا البرنامج ومراقبة سجل Security-Mitigations مدة كافية؛ الحدث يسجل ما كان سيُمنع دون منعه، ثم تفرض `DisallowChildProcessCreation` إذا لم تظهر أحداث مشروعة.</details>
3. هل يمكن تفعيل Arbitrary Code Guard لكل العمليات من إعدادات النظام؟
   <details><summary>الإجابة</summary>لا. ACG وسيلة على مستوى البرنامج فقط، ولا تتوفر على مستوى النظام إلا ست وسائل (CFG وDEP ونوعا ASLR وSEHOP وHeap integrity).</details>
4. خادم يستخدم برنامج حماية من طرف ثالث وDefender Antivirus في الوضع السلبي. هل تعمل الحماية من الاستغلال؟
   <details><summary>الإجابة</summary>نعم، لأنها جزء من نظام التشغيل ولا تتطلب أن يكون Defender Antivirus المحرك النشط، بخلاف قواعد ASR التي تعتمد عليه.</details>
5. عدّل مسؤول وسيلة على خادم يدوياً، وفي اليوم التالي عادت القيمة القديمة. لماذا؟
   <details><summary>الإجابة</summary>لأن الخادم يستقبل ملف XML عبر نهج المجموعة، فيعيد تطبيقه في دورة التحديث ويستبدل التعديل المحلي؛ يجب تعديل الملف المعتمد في المصدر.</details>
6. بعد تفعيل Mandatory ASLR على مستوى النظام توقف برنامج قديم عن التشغيل. ما الحل الأدق؟
   <details><summary>الإجابة</summary>إعادة الإعداد العام إلى قيمته الافتراضية، ثم تفعيل `ForceRelocateImages` على البرامج التي تحتمله فقط، أو استثناء البرنامج القديم بإعداد برنامج يعطّل الوسيلة له وحده.</details>

#### اللابات وبنك الأسئلة

- [لاب 05-01-03: البحث عن انحراف خط الأساس وOSConfig والحماية من الاستغلال والتراجع](../../../windows-server/05-security-and-troubleshooting/01-hardening-and-security-policies/labs/win-lab-05-01-03-baseline-drift-and-exploit-protection/README.md) — المستوى المتقدم.
- لا يوجد بعد بنك أسئلة خاص بهذا الموضوع في المستودع.
- [الوحدة 05-01: التقوية وسياسات الأمان](../../../windows-server/05-security-and-troubleshooting/01-hardening-and-security-policies/README.md) للشرح بالإنجليزية.
- أقسام مرتبطة: [6.1.b التحكم بالتطبيقات](#topic-6.1.b)، و[6.1.e أمان النظام بنهج المجموعة](#topic-6.1.e)، و[6.1.f خط أساس OSConfig](#topic-6.1.f).

<a id="topic-6.1.b"></a>
### 6.1.b — إعداد التحكم بالتطبيقات في Windows وإدارته (Configure and manage Application Control for Windows)

#### الشرح

**التحكم بالتطبيقات في Windows (Application Control for Windows)** هو الاسم الحالي لما عُرف سابقاً بـ Windows Defender Application Control (WDAC) ثم App Control for Business. وفكرته «القائمة المسموحة» (Allow-listing): بدلاً من محاولة التعرف على كل برنامج خبيث، لا يُسمح إلا بتشغيل الشيفرة التي تثق بها السياسة، وكل ما عداها يُمنع. ويطبَّق القرار في نواة النظام عبر سلامة الشيفرة (Code Integrity) على برامج التشغيل وعلى شيفرة وضع المستخدم (UMCI)، ويشمل الملفات التنفيذية والمكتبات والسكربتات المدعومة وحزم MSI. وتعده Microsoft حدّاً أمنياً (Security boundary) تعالج ثغراته، بخلاف AppLocker الذي يعد طبقة دفاع إضافية فقط.

**مقارنة مع AppLocker:**

| | Application Control for Windows | AppLocker |
|---|---|---|
| نطاق السياسة | الجهاز كله | لكل مستخدم أو مجموعة |
| مكان التنفيذ | النواة (Code Integrity) ووضع المستخدم | خدمة Application Identity في وضع المستخدم |
| حد أمني | نعم | لا |
| أنواع القواعد | الموقّع والناشر والتجزئة والمسار وسمات الملف وManaged Installer وISG | المسار والناشر والتجزئة |
| الاستخدام الموصى به | القائمة المسموحة الأساسية للخوادم وأجهزة الإدارة | استثناءات لكل مستخدم فوق الأولى |

**مكونات السياسة:**

- **ملف XML** يحوي خيارات القواعد (Rule options) والموقّعين وقواعد الملفات، ويُحوَّل إلى ملف ثنائي `.cip` يحمل اسم معرف السياسة.
- **مستوى القاعدة (Rule level):** يحدد كيف يُعرَّف الملف: بالتجزئة (Hash) وهي الأدق لكنها تتغير مع كل تحديث، أو بالناشر وسمات الملف (FilePublisher) وهو التوازن الموصى به عادة، أو بشهادة الموقّع (LeafCertificate/PcaCertificate)، أو بالمسار (FilePath) الذي لا يُقبل افتراضياً إلا لمسارات لا يكتب فيها إلا المسؤولون. ويحدد معامل الاحتياط (Fallback) المستوى البديل عندما لا يتوفر الأول، مثل ملف غير موقّع فيُعرّف بتجزئته.
- **خيارات القواعد المهمة:** الخيار 0 *Enabled:UMCI* لتطبيق السياسة على شيفرة المستخدم، والخيار 3 *Enabled:Audit Mode* لوضع التدقيق، والخيار 13 *Enabled:Managed Installer* للثقة بما تثبته أداة نشر معتمدة، والخيار 14 لاعتماد سمعة Intelligent Security Graph، والخيار 16 لتحديث السياسة دون إعادة تشغيل، والخيار 17 للسماح بسياسات تكميلية.
- **السياسة الأساسية والسياسات التكميلية (Base/Supplemental):** في صيغة السياسات المتعددة (Multiple policy format) تعمل عدة سياسات معاً؛ الأساسية تحدد ما يُسمح به، والتكميلية لا يمكنها إلا التوسيع (السماح بالمزيد) لسياسة أساسية محددة بمعرّفها.

**أدوات الإنشاء والنشر:**

- **App Control Wizard** على جهاز إدارة لإنشاء السياسات من القوالب أو من سجلات الأحداث.
- **وحدة ConfigCI في PowerShell:** `New-CIPolicy` و`Merge-CIPolicy` و`Set-RuleOption` و`Set-CIPolicyIdInfo` و`ConvertFrom-CIPolicy`. وتوجد قوالب جاهزة في `C:\Windows\schemas\CodeIntegrity\ExamplePolicies` مثل `DefaultWindows_Audit.xml` و`AllowMicrosoft.xml`.
- **CiTool.exe** (في Windows Server 2025 وWindows 11 22H2 فما بعد): `--update-policy` لتطبيق ملف `.cip` و`--list-policies` للعرض و`--remove-policy` للحذف، غالباً دون إعادة تشغيل.
- **OSConfig في Windows Server 2025:** يطبق سياسة Microsoft الافتراضية للخادم في وضع التدقيق أو الفرض مع حماية من الانحراف (Drift control)، كما في المثال.
- **نهج المجموعة:** الإعداد *Deploy App Control for Business* تحت *Administrative Templates > System > Device Guard* يدعم سياسة واحدة بصيغة السياسة المفردة، ولذلك يُفضَّل في الصيغة المتعددة نسخ ملفات `.cip` إلى `C:\Windows\System32\CodeIntegrity\CiPolicies\Active\` أو استخدام CiTool أو Intune أو OSConfig.

**الأحداث:** في سجل *Microsoft-Windows-CodeIntegrity/Operational*، الحدث 3076 يعني «كان سيُمنع» في وضع التدقيق، و3077 يعني «مُنع فعلاً» في وضع الفرض. وأحداث السكربتات وحزم MSI في سجل *Microsoft-Windows-AppLocker/MSI and Script*.

```mermaid
flowchart TD
    A["قالب أو سياسة Microsoft الافتراضية"] --> B["نشر في وضع التدقيق<br/>(الخيار 3)"]
    B --> C["جمع الأحداث 3076"]
    C --> D["سياسة تكميلية للبرامج المشروعة"]
    D --> E["إزالة الخيار 3 = الفرض"]
    E --> F["مراقبة الأحداث 3077"]
```

#### مثال عملي

خادم تطبيقات جديد `APP01` يعمل بـ Windows Server 2025. نطبق سياسة Microsoft الافتراضية عبر OSConfig في وضع التدقيق، ونجمع الأحداث، ثم نضيف سياسة تكميلية لتطبيق داخلي، ثم نفرض.

```powershell
# OSConfig مثبت مسبقاً (انظر 6.1.f). سياسة الخادم الافتراضية في وضع التدقيق:
Set-OSConfigDesiredConfiguration -Scenario AppControl\WS2025\DefaultPolicy\Audit -Default
Set-OSConfigDesiredConfiguration -Scenario AppControl\WS2025\AppBlockList\Audit -Default

# التحقق من السياسات النشطة
citool -lp | findstr /I "WS2025"

# بعد التشغيل الطبيعي للتطبيق مدة كافية: الأحداث التي كانت ستُمنع
Get-WinEvent -LogName 'Microsoft-Windows-CodeIntegrity/Operational' |
    Where-Object Id -eq 3076 | Select-Object -First 5 TimeCreated, Message
```

مخرجات تمثيلية للتحقق:

```text
Friendly Name: BlockUMCI_Microsoft_WS2025_Audit
Friendly Name: AllowMicrosoft_WS2025_Audit
```

ننقل ملف الأحداث إلى جهاز الإدارة، وننشئ منه سياسة تكميلية بـ App Control Wizard (*Policy Editor > Convert Event Logs to a Policy*)، ثم نجهزها على الخادم ونربطها بالسياسة الأساسية وفق معرّفها الذي تذكره وثائق OSConfig، ونطبقها بالأمر `Set-OSConfigDesiredConfiguration -Scenario AppControl -Name Policies -Value <xml>`. وعند الاطمئنان ننتقل إلى الفرض بإزالة سيناريوهات التدقيق وتطبيق `AppControl\WS2025\DefaultPolicy\Enforce` و`AppControl\WS2025\AppBlockList\Enforce`، فتصبح الأسماء المعروضة منتهية بـ `_Enforce`.

وعلى خادم لا يستخدم OSConfig، يكون المسار اليدوي بالوحدة ConfigCI:

```powershell
Copy-Item C:\Windows\schemas\CodeIntegrity\ExamplePolicies\DefaultWindows_Audit.xml C:\AC\Base.xml
Set-CIPolicyIdInfo -FilePath C:\AC\Base.xml -ResetPolicyID     # معرّف جديد للسياسة
$id = ([xml](Get-Content C:\AC\Base.xml)).SiPolicy.PolicyID
ConvertFrom-CIPolicy -XmlFilePath C:\AC\Base.xml -BinaryFilePath "C:\AC\$id.cip"
CiTool.exe --update-policy "C:\AC\$id.cip"
# لاحقاً، للفرض: إزالة خيار التدقيق ثم إعادة التحويل والتطبيق
Set-RuleOption -FilePath C:\AC\Base.xml -Option 3 -Delete
```

#### الأخطاء الشائعة

- **البدء بالفرض مباشرة:** قد يمنع برنامج تشغيل أو خدمة إقلاع، وقد لا يقلع الخادم. ابدأ دائماً بالخيار 3.
- **قواعد التجزئة لبرامج تتحدث كثيراً:** كل تحديث يغير التجزئة فيُمنع البرنامج؛ استخدم FilePublisher.
- **إزالة سياسة طبقها OSConfig يدوياً بـ CiTool:** حماية الانحراف تعيدها بعد دورة التحديث (أربع ساعات افتراضياً)؛ أزلها بـ `Remove-OSConfigDesiredConfiguration`.
- **ظن أن السياسة التكميلية تستطيع المنع:** التكميلية توسّع فقط، والمنع مكانه السياسة الأساسية أو قائمة الحظر.
- **استخدام AppLocker وحده لحماية خادم حساس:** لا يُعد حداً أمنياً ويمكن تجاوزه بصلاحيات المسؤول المحلي.

#### استكشاف الأعطال

1. برنامج لا يعمل بعد الفرض: ابحث في *CodeIntegrity/Operational* عن الحدث 3077 باسم الملف، فهو يذكر السياسة التي منعته.
2. نفّذ `citool -lp` لترى السياسات النشطة فعلاً وأوضاعها؛ سياسة متوقعة غير ظاهرة تعني أن النشر لم يكتمل.
3. الخادم لا يقلع بعد سياسة خاطئة: استخدم بيئة الاسترداد لحذف ملف `.cip` من مجلد `CiPolicies\Active` ثم أعد التشغيل، ثم صحح السياسة في وضع التدقيق.
4. سكربتات PowerShell تعمل بوضع اللغة المقيد (ConstrainedLanguage) بعد الفرض: هذا سلوك متوقع لـ UMCI، والحل توقيع السكربتات أو السماح بها في السياسة.

#### نقاط مهمة للامتحان

- Application Control for Windows (WDAC سابقاً) لكل الجهاز ويعد حداً أمنياً؛ AppLocker لكل مستخدم أو مجموعة وليس حداً أمنياً.
- الخيار 3 *Enabled:Audit Mode*؛ حذفه يعني الفرض. والحدث 3076 للتدقيق و3077 للمنع في *CodeIntegrity/Operational*.
- السياسة التكميلية تتطلب الخيار 17 في السياسة الأساسية، ولا يمكنها إلا التوسيع.
- في Windows Server 2025 يطبق OSConfig سياسة Microsoft الافتراضية بسيناريوهات `AppControl\WS2025\DefaultPolicy\Audit|Enforce`، ويتحقق منها بـ `citool -lp`.
- مستوى FilePublisher هو التوازن المعتاد بين الأمان وسهولة الصيانة.

#### أسئلة مراجعة

1. تريد منع أي برنامج غير معتمد على خوادم قاعدة البيانات، وتريد حماية لا يتجاوزها مسؤول محلي بسهولة. أي تقنية تختار؟
   <details><summary>الإجابة</summary>Application Control for Windows، لأنه يطبق في النواة على مستوى الجهاز وتعده Microsoft حداً أمنياً، بخلاف AppLocker.</details>
2. طبقت سياسة في وضع التدقيق. ما الحدث الذي تراجعه لمعرفة ما كان سيُمنع؟
   <details><summary>الإجابة</summary>الحدث 3076 في سجل *Microsoft-Windows-CodeIntegrity/Operational*؛ أما 3077 فيظهر بعد الفرض عندما يُمنع الملف فعلاً.</details>
3. فريق التطبيقات يريد السماح ببرنامج جديد دون تعديل السياسة الأساسية التي يملكها فريق الأمن. كيف؟
   <details><summary>الإجابة</summary>بسياسة تكميلية (Supplemental) ترتبط بمعرّف السياسة الأساسية، بشرط أن تحتوي الأساسية على الخيار 17 *Enabled:Allow Supplemental Policies*.</details>
4. حذف مسؤول سياسة طبقها OSConfig بالأمر CiTool، ثم عادت بعد ساعات. لماذا وما الطريقة الصحيحة؟
   <details><summary>الإجابة</summary>لأن حماية الانحراف في OSConfig تعيد تطبيق السيناريو في دورة التحديث (أربع ساعات افتراضياً). الطريقة الصحيحة `Remove-OSConfigDesiredConfiguration` للسيناريو نفسه.</details>
5. لماذا لا يُنصح بقواعد التجزئة لبرنامج مراقبة يتحدث أسبوعياً؟
   <details><summary>الإجابة</summary>لأن كل تحديث يغير تجزئة الملفات فتُمنع النسخة الجديدة؛ قاعدة FilePublisher تعتمد على الناشر واسم الملف والحد الأدنى للإصدار فتبقى صالحة بعد التحديث.</details>

#### اللابات وبنك الأسئلة

- لا يوجد في المستودع بعد لاب مخصص للتحكم بالتطبيقات؛ أقرب مادة عملية هي [لاب 05-01-03: انحراف خط الأساس وOSConfig والحماية من الاستغلال](../../../windows-server/05-security-and-troubleshooting/01-hardening-and-security-policies/labs/win-lab-05-01-03-baseline-drift-and-exploit-protection/README.md) — المستوى المتقدم، لأنه يثبت وحدة OSConfig المستخدمة هنا.
- لا يوجد بعد بنك أسئلة خاص بهذا الموضوع في المستودع.
- [الوحدة 05-01: التقوية وسياسات الأمان](../../../windows-server/05-security-and-troubleshooting/01-hardening-and-security-policies/README.md)، القسم 8 (Application control) للشرح بالإنجليزية.
- أقسام مرتبطة: [6.1.a الحماية من الاستغلال](#topic-6.1.a)، و[6.1.f خط أساس OSConfig](#topic-6.1.f).

<a id="topic-6.1.c"></a>
### 6.1.c — إعداد Credential Guard وإدارته (Configure and manage Credential Guard)

#### الشرح

عندما يسجل مستخدم دخوله إلى Windows، تحتفظ عملية سلطة الأمان المحلية **LSASS** في ذاكرتها بأسرار تسمح بالدخول الأحادي (SSO): تجزئة NTLM للمستخدم، وتذاكر Kerberos ومنها تذكرة منح التذاكر (TGT)، وبيانات الاعتماد المخزنة في Credential Manager للمجال. والمهاجم الذي يحصل على صلاحيات مسؤول على الخادم يستطيع قراءة ذاكرة LSASS بأدوات معروفة وسرقة هذه الأسرار، ثم استخدامها على أجهزة أخرى دون معرفة كلمة المرور، وهذا ما يسمى تمرير التجزئة (Pass-the-Hash) وتمرير التذكرة (Pass-the-Ticket).

**Credential Guard** يمنع ذلك بعزل الأسرار في بيئة محمية بالافتراضية (VBS: Virtualization-based security). يستخدم المشرف (Hypervisor) لإنشاء ذاكرة معزولة لا يصل إليها حتى نواة Windows العادية، وتعمل فيها عملية صغيرة اسمها **LSAIso** (LSA المعزولة). تبقى LSASS في النظام العادي، لكنها عندما تحتاج سراً تطلب من LSAIso تنفيذ العملية عبر قناة محددة، فلا يخرج السر نفسه أبداً. والنتيجة أن تفريغ ذاكرة LSASS لا يعطي المهاجم تجزئات أو تذاكر قابلة لإعادة الاستخدام.

**ما الذي يحميه وما الذي لا يحميه:**

- يحمي تجزئات NTLM، وتذاكر Kerberos TGT، وبيانات اعتماد المجال المخزنة.
- لا يحمي حسابات المستخدمين المحلية (SAM) ولا حسابات Microsoft، ولا يمنع راصد لوحة المفاتيح (Keylogger) من التقاط كلمة المرور أثناء كتابتها، ولا يحمي قاعدة NTDS على وحدة التحكم بالمجال.
- بعد تفعيله تتوقف بعض الوظائف القديمة لأنها تتطلب إخراج السر: تشفير DES في Kerberos، والتفويض غير المقيد (Unconstrained delegation)، واستخراج TGT، وNTLMv1. كما أن تطبيقات تستخدم Digest أو CredSSP أو MS-CHAPv2 أو تفويض بيانات الاعتماد لا تستفيد من بيانات الاعتماد المحفوظة ويُطلب من المستخدم إدخالها، مما يعرّضها للخطر أصلاً.

**المتطلبات:** معالج 64 بت مع امتدادات الافتراضية (Intel VT-x أو AMD-V) ودعم SLAT، ويُوصى بشدة بـ Secure Boot وTPM 2.0 (أو 1.2) وحماية DMA. وعلى جهاز افتراضي في Hyper-V يلزم جيل ثانٍ (Generation 2) مع Secure Boot وTPM افتراضي، والافتراضية المتداخلة (Nested virtualization) لأن VBS يحتاج مشرفاً داخل الضيف. ولا يحتاج Credential Guard إلى دور Hyper-V مثبت على الخادم.

**التفعيل الافتراضي:** بدءاً من Windows Server 2025 يُفعَّل Credential Guard تلقائياً على الخوادم التي تستوفي المتطلبات والترخيص، وتكون **منضمة إلى مجال، وليست وحدة تحكم بالمجال**، ولم يُعطَّل فيها صراحة من قبل. والتفعيل التلقائي يكون **بلا قفل UEFI** حتى يمكن تعطيله عن بعد. أما Windows Server 2022 وما قبله فيحتاج تفعيلاً صريحاً.

**لماذا ليس على وحدات التحكم بالمجال:** Microsoft لا توصي به على DC لأنه لا يضيف حماية هناك (الأسرار موجودة أصلاً في قاعدة NTDS)، وقد يسبب مشكلات توافق. وتُحمى وحدات التحكم بانضباط الطبقة 0 وبحماية LSA (`RunAsPPL`) كما في [6.2.d](#topic-6.2.d).

**طرق الإعداد:**

| الطريقة | الإعداد |
|---|---|
| نهج المجموعة | *Computer Configuration > Administrative Templates > System > Device Guard > Turn On Virtualization Based Security* = Enabled، وفي *Credential Guard Configuration* اختر *Enabled with UEFI lock* أو *Enabled without lock* |
| السجل | `HKLM\SYSTEM\CurrentControlSet\Control\DeviceGuard\EnableVirtualizationBasedSecurity = 1`، و`RequirePlatformSecurityFeatures = 1` (Secure Boot) أو `3` (مع DMA)، و`HKLM\SYSTEM\CurrentControlSet\Control\Lsa\LsaCfgFlags = 1` (مع قفل) أو `2` (بلا قفل) |
| Intune | إعداد Credential Guard في Settings catalog بالقيمتين نفسيهما |

**قفل UEFI:** مع القفل تُحفظ الإعدادات في متغيرات البرنامج الثابت، فلا يكفي تغيير السجل أو النهج لتعطيله، بل يلزم إجراء خاص يتطلب حضوراً فعلياً عند الإقلاع. القفل أقوى ضد مهاجم يملك صلاحيات المسؤول، لكنه يصعّب التراجع؛ لذلك جرّب بلا قفل أولاً.

**التحقق:** في `msinfo32` يظهر *Virtualization-based security Services Running: Credential Guard*، وفي PowerShell تحتوي الخاصية `SecurityServicesRunning` في الصنف `Win32_DeviceGuard` على القيمة `1`، وتظهر عملية `LsaIso.exe` في مدير المهام.

```mermaid
flowchart LR
    U["مستخدم يسجل الدخول"] --> L["LSASS<br/>(النظام العادي)"]
    L <-->|"طلب عملية لا السر"| I["LSAIso<br/>(ذاكرة VBS معزولة)"]
    M["مهاجم يفرغ ذاكرة LSASS"] -.->|"لا يجد تجزئات أو TGT"| L
    H["المشرف Hypervisor"] --- I
```

#### مثال عملي

خادم ملفات افتراضي `FS02` من الجيل الثاني على مضيف Hyper-V، يعمل بـ Windows Server 2022، والمطلوب تفعيل Credential Guard بلا قفل بنهج المجموعة والتحقق.

على المضيف (والجهاز مطفأ):

```powershell
Set-VMFirmware -VMName FS02 -EnableSecureBoot On
Set-VMKeyProtector -VMName FS02 -NewLocalKeyProtector
Enable-VMTPM -VMName FS02
Set-VMProcessor -VMName FS02 -ExposeVirtualizationExtensions $true
Start-VM -Name FS02
```

ثم في GPO اسمه `SEC-CredentialGuard` مرتبط بـ `OU=Tier1,OU=Servers,DC=corp,DC=example,DC=com`: *Turn On Virtualization Based Security* = Enabled، و*Select Platform Security Level* = Secure Boot، و*Credential Guard Configuration* = *Enabled without lock*. وعلى `FS02` بعد `gpupdate /force` وإعادة التشغيل:

```powershell
$dg = Get-CimInstance -Namespace root\Microsoft\Windows\DeviceGuard -ClassName Win32_DeviceGuard
$dg | Select-Object VirtualizationBasedSecurityStatus, SecurityServicesConfigured, SecurityServicesRunning
Get-Process LsaIso
```

مخرجات تمثيلية:

```text
VirtualizationBasedSecurityStatus SecurityServicesConfigured SecurityServicesRunning
--------------------------------- -------------------------- -----------------------
                                2 {1}                        {1}

Handles  NPM(K)    PM(K)      WS(K)     CPU(s)     Id  SI ProcessName
-------  ------    -----      -----     ------     --  -- -----------
     45       3     1200       3800       0.02    724   0 LsaIso
```

القيمة 2 لحالة VBS تعني أنه يعمل، و`{1}` في الخدمات العاملة تعني أن Credential Guard يعمل فعلاً لا مجرد مُعدّ.

#### الأخطاء الشائعة

- **تفعيله على وحدات التحكم بالمجال** اتباعاً لقاعدة «فعّله في كل مكان»؛ Microsoft لا توصي بذلك.
- **قراءة «Configured» على أنها «Running»:** إذا كانت `SecurityServicesConfigured` تحوي 1 و`SecurityServicesRunning` فارغة، فالمتطلبات غير مستوفاة (Secure Boot أو الافتراضية المتداخلة أو TPM).
- **التفعيل مع قفل UEFI قبل الاختبار** ثم اكتشاف تطبيق يحتاج التفويض غير المقيد؛ التراجع يصبح عملية يدوية مرهقة.
- **ظن أنه يحمي الحسابات المحلية:** لا يحمي SAM، ولذلك يبقى Windows LAPS ضرورياً ([6.1.g](#topic-6.1.g)).
- **تطبيقات VPN أو Wi-Fi بـ MS-CHAPv2:** تفقد الدخول الأحادي ويُطلب من المستخدم كلمة المرور كل مرة.

#### استكشاف الأعطال

1. `msinfo32` أو `Win32_DeviceGuard`: قارن المُعد بالعامل. ثم افحص في الجهاز الافتراضي `Get-VMProcessor -VMName X | Select ExposeVirtualizationExtensions` و`Get-VMFirmware`.
2. راجع سجل *System* عند الإقلاع لأحداث مصدرها *Wininit* تذكر حالة Credential Guard وأي فشل في تشغيله.
3. تطبيق توقف عن المصادقة بعد التفعيل: تحقق هل يعتمد على NTLMv1 أو DES أو التفويض غير المقيد، والحل نقله إلى Kerberos مع تفويض مقيد أو مبني على المورد (RBCD).
4. تريد تعطيله: احذف الإعداد من النهج أو اجعل `LsaCfgFlags = 0` في المسارين (Control\Lsa وPolicies\Microsoft\Windows\DeviceGuard) ثم أعد التشغيل؛ ومع قفل UEFI يلزم الإجراء الخاص الموثق من Microsoft.

#### نقاط مهمة للامتحان

- Credential Guard يعزل تجزئات NTLM وتذاكر TGT وبيانات اعتماد المجال في LSAIso داخل VBS، ويحمي من Pass-the-Hash وPass-the-Ticket.
- مفعّل افتراضياً في Windows Server 2025 على الخوادم المنضمة إلى مجال التي ليست وحدات تحكم وتستوفي المتطلبات، وبلا قفل UEFI.
- لا يُوصى به على وحدات التحكم بالمجال، ولا يحمي SAM المحلية.
- GPO: *System > Device Guard > Turn On Virtualization Based Security*؛ السجل `LsaCfgFlags`: 1 مع القفل، 2 بلا قفل، 0 معطّل.
- يكسر DES وNTLMv1 والتفويض غير المقيد واستخراج TGT.
- في Hyper-V: جيل ثانٍ + Secure Boot + vTPM + `ExposeVirtualizationExtensions`.

#### أسئلة مراجعة

1. مهاجم حصل على صلاحيات مسؤول على خادم تطبيقات يعمل بـ Credential Guard، وفرّغ ذاكرة LSASS. ماذا يجد؟
   <details><summary>الإجابة</summary>لا يجد تجزئات NTLM أو تذاكر TGT قابلة لإعادة الاستخدام لحسابات المجال، لأنها محفوظة في LSAIso داخل الذاكرة المعزولة؛ لكن الحسابات المحلية في SAM تبقى غير محمية بهذه الميزة.</details>
2. خادم Windows Server 2025 عضو في مجال يستوفي المتطلبات ولم يضبطه أحد. هل Credential Guard يعمل؟
   <details><summary>الإجابة</summary>نعم في الغالب، لأن Windows Server 2025 يفعّله افتراضياً على الخوادم المنضمة إلى مجال غير وحدات التحكم إذا استوفت المتطلبات والترخيص ولم يُعطّل صراحة، وبلا قفل UEFI.</details>
3. تقرير `Win32_DeviceGuard` يظهر أن Credential Guard مُعد لكنه لا يعمل على جهاز افتراضي. ما أول ما تفحصه؟
   <details><summary>الإجابة</summary>أن الجهاز من الجيل الثاني مع Secure Boot وTPM افتراضي، وأن الافتراضية المتداخلة مفعلة بـ `Set-VMProcessor -ExposeVirtualizationExtensions $true`، لأن VBS يحتاجها داخل الضيف.</details>
4. فريق الأمن يريد تفعيل Credential Guard على وحدات التحكم بالمجال أيضاً. بماذا تنصحه؟
   <details><summary>الإجابة</summary>بعدم ذلك؛ Microsoft لا توصي به على وحدات التحكم لأنه لا يضيف حماية (الأسرار في NTDS) وقد يسبب مشكلات توافق. الحماية هناك بعزل الطبقة 0 وحماية LSA وتقوية DC.</details>
5. ما الفرق العملي بين «Enabled with UEFI lock» و«Enabled without lock»؟
   <details><summary>الإجابة</summary>مع القفل تُحفظ الإعدادات في متغيرات UEFI فلا يعطّلها تعديل السجل أو النهج عن بعد، وهذا أقوى ضد المهاجم لكنه يتطلب إجراء خاصاً للتعطيل؛ بلا قفل يمكن تعطيله مركزياً، ولذلك يناسب مرحلة التجربة.</details>
6. بعد تفعيل Credential Guard فشل تطبيق قديم يستخدم التفويض غير المقيد. ما الحل الموصى به؟
   <details><summary>الإجابة</summary>تحويل التطبيق إلى التفويض المقيد (Constrained) أو المبني على المورد (RBCD)، لأن Credential Guard يمنع التفويض غير المقيد لأنه يتطلب إرسال TGT للمستخدم.</details>

#### اللابات وبنك الأسئلة

- [لاب 05-01-02: عزل الطبقة 0 بصومعة سياسات المصادقة وقيود الدخول وCredential Guard](../../../windows-server/05-security-and-troubleshooting/01-hardening-and-security-policies/labs/win-lab-05-01-02-tier0-silo-and-credential-guard/README.md) — المستوى المتوسط.
- لا يوجد بعد بنك أسئلة خاص بهذا الموضوع في المستودع.
- [الوحدة 05-01: التقوية وسياسات الأمان](../../../windows-server/05-security-and-troubleshooting/01-hardening-and-security-policies/README.md)، القسم 5 للشرح بالإنجليزية.
- أقسام مرتبطة: [3.1.c الافتراضية المتداخلة](03-virtual-machines.md#topic-3.1.c)، و[6.2.c مجموعة Protected Users](#topic-6.2.c)، و[6.2.d تقوية وحدات التحكم](#topic-6.2.d).

