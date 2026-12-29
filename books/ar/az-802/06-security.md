## الفصل 6 — تأمين بنية Windows Server (Secure Windows Server infrastructure)

يحمل هذا المجال نحو 12.5% من وزن الامتحان، لكنه يتقاطع مع كل فصل آخر: فالـ Server الذي ننشره في الفصل الأول والـ VM في الفصل الثالث والملفات في الفصل الخامس كلها بلا قيمة إذا استطاع مهاجم أن يسرق بيانات اعتماد مسؤول واحد ويتنقل بها. لذلك ينقسم الفصل إلى هدفين رسميين. الأول **تأمين نظام التشغيل Windows Server** نفسه: حماية الذاكرة من الاستغلال (Exploit protection)، والسماح بتشغيل البرامج الموثوقة فقط (Application Control for Windows)، وعزل الأسرار بالحماية المبنية على الافتراضية (Credential Guard)، وفحص سمعة الملفات والمواقع (SmartScreen)، وفرض الإعدادات بالـ Group Policy أو بمنصة OSConfig الجديدة في Windows Server 2025، وإدارة كلمات مرور المسؤول المحلي بـ Windows LAPS، وربط الـ Servers بخطط Microsoft Defender for Servers، وضبط الـ Firewall وقواعد أمان الاتصال (IPsec).

والهدف الثاني **تأمين Active Directory Domain Services**: Password Policies الافتراضية والدقيقة، وحظر كلمات المرور الضعيفة بـ Microsoft Entra Password Protection، ومجموعة Protected Users، وتقوية الـ Domain Controllers وتقييد الوصول إليها، وخيارات أمان حسابات المستخدمين والمجموعات الإدارية المدمجة، وتفويض الإدارة (Delegation)، وأخيراً بروتوكولات المصادقة وطرقها مثل Kerberos وNTLM. والخيط الذي يربط الأقسام كلها هو نموذج الطبقات (Tiering): أسرار الطبقة 0 لا تُكتب أبداً على جهاز أقل منها، وكل إعداد قوي يبدأ بوضع التدقيق (Audit) قبل الفرض (Enforce). الخط الأساسي هو Windows Server 2025 مع الإشارة إلى 2022 حيث يختلف السلوك، والمخرجات في الأمثلة تمثيلية ما لم يُذكر غير ذلك.

<a id="topic-6.1.a"></a>
### 6.1.a — إعداد الحماية من الاستغلال وإدارتها (Configure and manage exploit protection)

#### الشرح

**الحماية من الاستغلال (Exploit protection)** مجموعة من وسائل التخفيف (Mitigations) المدمجة في Windows منذ Windows 10 الإصدار 1709، وفي Windows Server منذ 2019 (لا تتوفر في Windows Server 2016)، وهي الوريث المدمج لأداة EMET القديمة، وتعد جزءاً من حزمة Microsoft Defender Exploit Guard التي تضم أيضاً قواعد تقليل سطح الهجوم (ASR) وحماية الشبكة (Network protection) والوصول المتحكم به للمجلدات (Controlled folder access). الفكرة أن المهاجم الذي يجد ثغرة في برنامج، مثل تجاوز سعة الـ Buffer (Buffer overflow)، يحتاج بعدها إلى تنفيذ شيفرته في الذاكرة؛ ووسائل التخفيف لا تصلح الثغرة نفسها، بل تجعل تحويلها إلى تنفيذ شيفرة صعباً أو مستحيلاً. ولا تحتاج الحماية من الاستغلال إلى أن يكون Microsoft Defender Antivirus هو برنامج الحماية النشط، فهي تعمل حتى مع برنامج مكافحة فيروسات من طرف ثالث.

**مستويان للإعداد:**

- **إعدادات النظام (System settings):** تطبق على كل العمليات، وفيها ست وسائل فقط: حارس تدفق التحكم (CFG)، ومنع تنفيذ البيانات (DEP)، وفرض العشوائية على الصور (Mandatory ASLR)، وعشوائية تخصيص الذاكرة (Bottom-up ASLR)، والتحقق من سلاسل الاستثناءات (SEHOP)، والتحقق من سلامة الكومة (Heap integrity). ولكل منها قيمة افتراضية تظهر بجانب الخيار *Use default* في تطبيق Windows Security: معظمها مفعّل افتراضياً، بينما Mandatory ASLR معطّل افتراضياً لأنه قد يكسر برامج قديمة لم تُبنَ لتقبل إعادة التوطين. ومنها ما لا يُضبط إلا لبرامج 32 بت، مثل DEP (مفعّل دائماً لبرامج 64 بت) وSEHOP. ويظهر خيار High-entropy ASLR كخيار فرعي من Bottom-up ASLR لا كوسيلة سابعة.
- **إعدادات البرامج (Program settings):** تطبق على ملف تنفيذي محدد بالاسم (مثل `w3wp.exe`) أو بالمسار الكامل، وتتجاوز إعداد النظام لهذا البرنامج فقط. وهنا توجد وسائل لا تتوفر إلا على مستوى البرنامج، مثل حارس الشيفرة العشوائية (ACG) الذي يمنع إنشاء صفحات ذاكرة قابلة للتنفيذ، و«منع العمليات الفرعية» (Do not allow child processes)، و«حجب الصور البعيدة» و«حجب الصور منخفضة السلامة»، و«حارس سلامة الشيفرة» (Code integrity guard) الذي لا يسمح إلا بتحميل مكتبات موقعة من Microsoft، و«تعطيل استدعاءات Win32k»، ومرشحات عناوين التصدير والاستيراد (EAF/IAF)، ووسائل ROP مثل التحقق من سلامة المكدس (StackPivot) ومحاكاة التنفيذ (SimExec).

**وضع التدقيق (Audit mode):** بعض وسائل البرامج فقط لها وضع تدقيق، مثل ACG (`AuditDynamicCode`) ومنع العمليات الفرعية (`AuditChildProcess`) وحجب الخطوط غير الموثوقة وحجب الصور منخفضة السلامة وحارس سلامة الشيفرة وتعطيل Win32k؛ في هذا الوضع يُسجَّل الحدث ولا يُمنع البرنامج، فتعرف أثر الإعداد قبل فرضه. ووسائل EAF/IAF وROP لها وضع تدقيق في واجهة Windows Security لكن لا تتوفر له أوامر PowerShell. أما وسائل النظام الست وحجب الصور البعيدة وتعطيل نقاط التوسعة فليس لها وضع تدقيق أصلاً، ولذلك يجب اختبارها على Server تجريبي.

**أدوات الإدارة:**

| الأداة | الاستخدام |
|---|---|
| تطبيق Windows Security | *App & browser control > Exploit protection settings* على Server واحد (في Desktop Experience) |
| PowerShell | `Get-ProcessMitigation` للعرض، و`Set-ProcessMitigation` للتعديل، والتصدير والاستيراد بملف XML |
| الـ Group Policy | *Computer Configuration > Administrative Templates > Windows Components > Microsoft Defender Exploit Guard > Exploit Protection > Use a common set of exploit protection settings* مع مسار ملف XML |
| Intune وMicrosoft Defender for Endpoint | Policies الحماية من الاستغلال للأجهزة المسجلة |

**دورة العمل المعتمدة:** تضبط الإعدادات على Server مرجعي، وتصدّرها إلى XML بالأمر `Get-ProcessMitigation -RegistryConfigFilePath`، ثم توزعها بالـ Group Policy على كل الـ Servers من مسار يستطيع كل Server قراءته (مثل مشاركة `NETLOGON`). ويطبق `Set-ProcessMitigation -PolicyFilePath` الملف محلياً، ويحوّل `ConvertTo-ProcessMitigationPolicy` ملفات EMET القديمة إلى الصيغة الجديدة. وتُخزن الإعدادات في السجل تحت مفاتيح *Image File Execution Options*، ولذلك تظهر أيضاً في أدوات مقارنة السجل.

**أين تُرى الأحداث:** في *Applications and Services Logs > Microsoft > Windows > Security-Mitigations* بفرعيه *KernelMode* و*UserMode*، وفي سجل *Microsoft-Windows-Win32k/Operational* لبعض الوسائل. وعند ربط الـ Server بـ Defender for Endpoint تظهر هذه الأحداث في الـ Defender portal أيضاً.

```mermaid
flowchart LR
    REF["خادم مرجعي<br/>ضبط وتجربة"] -->|"Get-ProcessMitigation<br/>-RegistryConfigFilePath"| XML["ep-approved.xml<br/>في NETLOGON"]
    XML --> GPO["GPO: Use a common set of<br/>exploit protection settings"]
    GPO --> S1["SRV01"]
    GPO --> S2["SRV02"]
    S1 --> LOG["Security-Mitigations<br/>أحداث التدقيق والمنع"]
```

#### مثال عملي

Web Server داخلي `WEB01.corp.example.com` يشغّل تطبيقاً قديماً `LegacyApp.exe`. المطلوب فرض DEP وSEHOP على النظام، وتجربة «منع العمليات الفرعية» على التطبيق في وضع التدقيق قبل فرضه، ثم توزيع الإعدادات على الـ Web Servers.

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
```

(أسماء الحقول وترتيبها قد تختلف قليلاً بين إصدارات الوحدة.)

ثم في محرر GPO المرتبط بوحدة `OU=Web,OU=Servers`: *Use a common set of exploit protection settings* = **Enabled**، والمسار `\\corp.example.com\NETLOGON\ep-approved.xml`، ثم `gpupdate /force` على الـ Servers والتحقق بالأمر نفسه.

#### الأخطاء الشائعة

- **تفعيل Mandatory ASLR على مستوى النظام دفعة واحدة:** برامج قديمة لم تُبنَ بدعم إعادة التوطين تتوقف عن العمل؛ ابدأ به على مستوى برنامج واحد.
- **فرض وسيلة بلا وضع تدقيق مباشرة في الإنتاج،** مثل ACG على تطبيق يولّد شيفرة أثناء التشغيل (JIT) كمحركات .NET وJavaScript، فيتوقف التطبيق.
- **وضع ملف XML في مسار محلي أو مشاركة لا يقرؤها حساب الكمبيوتر:** الـ Group Policy يُطبَّق بلا خطأ واضح لكن الإعدادات لا تصل.
- **الخلط بين الحماية من الاستغلال وقواعد ASR:** كلاهما جزء من Exploit Guard لكن ASR تعتمد على Defender Antivirus وتمنع سلوكيات (مثل تشغيل ماكرو)، أما الحماية من الاستغلال فتحمي الذاكرة.
- **تعديل الإعدادات يدوياً على Server يستقبل XML من GPO:** التعديل يُستبدل عند تحديث النهج التالي.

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

1. تريد توزيع إعدادات حماية من الاستغلال جربتها على Server واحد إلى 40 Server في الـ Domain. ما الخطوات؟
   <details><summary>الإجابة</summary>تصدير الإعدادات بالأمر `Get-ProcessMitigation -RegistryConfigFilePath <file>.xml`، ووضع الملف في مشاركة يقرؤها حساب كل كمبيوتر، ثم تفعيل إعداد GPO *Use a common set of exploit protection settings* بمسار الملف وربطه بوحدة الـ Servers.</details>
2. مدير التطبيقات يخشى أن يكسر «منع العمليات الفرعية» تطبيق التقارير. كيف تقيس الأثر دون مخاطرة؟
   <details><summary>الإجابة</summary>بتفعيل وضع التدقيق `AuditChildProcess` لهذا البرنامج ومراقبة سجل Security-Mitigations مدة كافية؛ الحدث يسجل ما كان سيُمنع دون منعه، ثم تفرض `DisallowChildProcessCreation` إذا لم تظهر أحداث مشروعة.</details>
3. هل يمكن تفعيل Arbitrary Code Guard لكل العمليات من إعدادات النظام؟
   <details><summary>الإجابة</summary>لا. ACG وسيلة على مستوى البرنامج فقط، ولا تتوفر على مستوى النظام إلا ست وسائل (CFG وDEP ونوعا ASLR وSEHOP وHeap integrity).</details>
4. Server يستخدم برنامج حماية من طرف ثالث وDefender Antivirus في الوضع السلبي. هل تعمل الحماية من الاستغلال؟
   <details><summary>الإجابة</summary>نعم، لأنها جزء من نظام التشغيل ولا تتطلب أن يكون Defender Antivirus المحرك النشط، بخلاف قواعد ASR التي تعتمد عليه.</details>
5. عدّل مسؤول وسيلة على Server يدوياً، وفي اليوم التالي عادت القيمة القديمة. لماذا؟
   <details><summary>الإجابة</summary>لأن الـ Server يستقبل ملف XML عبر الـ Group Policy، فيعيد تطبيقه في دورة التحديث ويستبدل التعديل المحلي؛ يجب تعديل الملف المعتمد في المصدر.</details>
6. بعد تفعيل Mandatory ASLR على مستوى النظام توقف برنامج قديم عن التشغيل. ما الحل الأدق؟
   <details><summary>الإجابة</summary>إعادة الإعداد العام إلى قيمته الافتراضية، ثم تفعيل `ForceRelocateImages` على البرامج التي تحتمله فقط، أو استثناء البرنامج القديم بإعداد برنامج يعطّل الوسيلة له وحده.</details>

#### اللابات وبنك الأسئلة

- [Lab 05-01-03: البحث عن انحراف خط الأساس وOSConfig والحماية من الاستغلال والتراجع](../../../windows-server/05-security-and-troubleshooting/01-hardening-and-security-policies/labs/win-lab-05-01-03-baseline-drift-and-exploit-protection/README.md) — المستوى المتقدم.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/az-802/6.1.a.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).
- [الوحدة 05-01: التقوية وSecurity Policies](../../../windows-server/05-security-and-troubleshooting/01-hardening-and-security-policies/README.md) للشرح بالإنجليزية.
- أقسام مرتبطة: [6.1.b التحكم بالتطبيقات](#topic-6.1.b)، و[6.1.e أمان النظام بالـ Group Policy](#topic-6.1.e)، و[6.1.f خط أساس OSConfig](#topic-6.1.f).
- Labs إضافية لهذا الموضوع: [WIN 05-01-04](../../../windows-server/05-security-and-troubleshooting/01-hardening-and-security-policies/labs/win-lab-05-01-04-app-control-exploit-protection-smartscreen/README.md) (أساسي)، [WIN 05-01-05](../../../windows-server/05-security-and-troubleshooting/01-hardening-and-security-policies/labs/win-lab-05-01-05-app-control-enforcement-rollout/README.md) (متوسط).

<a id="topic-6.1.b"></a>
### 6.1.b — إعداد التحكم بالتطبيقات في Windows وإدارته (Configure and manage Application Control for Windows)

#### الشرح

**التحكم بالتطبيقات في Windows (Application Control for Windows)** هو الاسم الجامع الذي تستخدمه Microsoft لتقنيتين: **App Control for Business** (الاسم الحالي لما عُرف سابقاً بـ Windows Defender Application Control أو WDAC) وهي موضوع هذا القسم أساساً، و**AppLocker** الأقدم. وفكرة App Control «القائمة المسموحة» (Allow-listing): بدلاً من محاولة التعرف على كل برنامج خبيث، لا يُسمح إلا بتشغيل الشيفرة التي تثق بها الـ Policy، وكل ما عداها يُمنع. ويطبَّق القرار في نواة النظام عبر سلامة الشيفرة (Code Integrity) على برامج التشغيل وعلى شيفرة وضع المستخدم (UMCI)، ويشمل الملفات التنفيذية والمكتبات والـ Scripts المدعومة وMSI Packages. وتعده Microsoft حدّاً أمنياً (Security boundary) تعالج ثغراته، بخلاف AppLocker الذي يعد طبقة دفاع إضافية فقط.

**مقارنة مع AppLocker:**

| | App Control for Business | AppLocker |
|---|---|---|
| نطاق الـ Policy | الجهاز كله | لكل مستخدم أو مجموعة |
| مكان التنفيذ | النواة (Code Integrity) ووضع المستخدم | خدمة Application Identity في وضع المستخدم |
| حد أمني | نعم | لا |
| أنواع القواعد | الموقّع والناشر والتجزئة والمسار وسمات الملف وManaged Installer وISG | المسار والناشر والتجزئة |
| الاستخدام الموصى به | القائمة المسموحة الأساسية للـ Servers وأجهزة الإدارة | استثناءات لكل مستخدم فوق الأولى |

**مكونات الـ Policy:**

- **ملف XML** يحوي خيارات القواعد (Rule options) والموقّعين وقواعد الملفات، ويُحوَّل إلى ملف ثنائي `.cip` يحمل اسم معرف الـ Policy.
- **مستوى القاعدة (Rule level):** يحدد كيف يُعرَّف الملف: بالتجزئة (Hash) وهي الأدق لكنها تتغير مع كل تحديث، أو بالناشر وسمات الملف (FilePublisher) وهو التوازن الموصى به عادة، أو بشهادة الموقّع (LeafCertificate/PcaCertificate)، أو بالمسار (FilePath) الذي لا يُقبل افتراضياً إلا لمسارات لا يكتب فيها إلا المسؤولون. ويحدد معامل الاحتياط (Fallback) المستوى البديل عندما لا يتوفر الأول، مثل ملف غير موقّع فيُعرّف بتجزئته.
- **خيارات القواعد المهمة:** الخيار 0 *Enabled:UMCI* لتطبيق الـ Policy على شيفرة المستخدم، والخيار 3 *Enabled:Audit Mode* لوضع التدقيق، والخيار 13 *Enabled:Managed Installer* للثقة بما تثبته أداة نشر معتمدة، والخيار 14 لاعتماد سمعة Intelligent Security Graph، والخيار 16 لتحديث الـ Policy دون إعادة تشغيل، والخيار 17 للسماح بـ Policies تكميلية.
- **الـ Policy الأساسية والـ Policies التكميلية (Base/Supplemental):** في صيغة الـ Policies المتعددة (Multiple policy format) تعمل عدة Policies معاً؛ الأساسية تحدد ما يُسمح به، والتكميلية لا يمكنها إلا التوسيع (السماح بالمزيد) لـ Policy أساسية محددة بمعرّفها.

**أدوات الإنشاء والنشر:**

- **App Control Wizard** على جهاز إدارة لإنشاء الـ Policies من الـ Templates أو من سجلات الأحداث.
- **وحدة ConfigCI في PowerShell:** `New-CIPolicy` و`Merge-CIPolicy` و`Set-RuleOption` و`Set-CIPolicyIdInfo` و`ConvertFrom-CIPolicy`. وتوجد Templates جاهزة في `C:\Windows\schemas\CodeIntegrity\ExamplePolicies` مثل `DefaultWindows_Audit.xml` و`AllowMicrosoft.xml`.
- **CiTool.exe** (في Windows Server 2025 وWindows 11 22H2 فما بعد): `--update-policy` لتطبيق ملف `.cip` و`--list-policies` للعرض و`--remove-policy` للحذف، غالباً دون إعادة تشغيل.
- **OSConfig في Windows Server 2025:** يطبق الـ Policy الافتراضية من Microsoft للـ Server في وضع التدقيق أو الفرض مع حماية من الانحراف (Drift control)، كما في المثال.
- **الـ Group Policy:** الإعداد *Deploy App Control for Business* تحت *Administrative Templates > System > Device Guard* يدعم Policy واحدة بصيغة الـ Policy المفردة، ولذلك يُفضَّل في الصيغة المتعددة نسخ ملفات `.cip` إلى `C:\Windows\System32\CodeIntegrity\CiPolicies\Active\` أو استخدام CiTool أو Intune أو OSConfig.

**الأحداث:** في سجل *Microsoft-Windows-CodeIntegrity/Operational*، الحدث 3076 يعني «كان سيُمنع» في وضع التدقيق، و3077 يعني «مُنع فعلاً» في وضع الفرض. وأحداث الـ Scripts وMSI Packages في سجل *Microsoft-Windows-AppLocker/MSI and Script*.

```mermaid
flowchart TD
    A["قالب أو سياسة Microsoft الافتراضية"] --> B["نشر في وضع التدقيق<br/>(الخيار 3)"]
    B --> C["جمع الأحداث 3076"]
    C --> D["سياسة تكميلية للبرامج المشروعة"]
    D --> E["إزالة الخيار 3 = الفرض"]
    E --> F["مراقبة الأحداث 3077"]
```

#### مثال عملي

Application Server جديد `APP01` يعمل بـ Windows Server 2025. نطبق الـ Policy الافتراضية من Microsoft عبر OSConfig في وضع التدقيق، ونجمع الأحداث، ثم نضيف Policy تكميلية لتطبيق داخلي، ثم نفرض.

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

ننقل ملف الأحداث إلى جهاز الإدارة، وننشئ منه Policy تكميلية بـ App Control Wizard (*Policy Editor > Convert Event Logs to a Policy*)، ثم نجهزها على الـ Server ونربطها بالـ Policy الأساسية وفق معرّفها الذي تذكره وثائق OSConfig، ونطبقها بالأمر `Set-OSConfigDesiredConfiguration -Scenario AppControl -Name Policies -Value <مسار ملف XML>` (توصي الوثائق قبلها بإعادة تعيين معرّف الـ Policy وضبط إصدارها بـ `Set-CIPolicyIdInfo` و`Set-CIPolicyVersion`). وعند الاطمئنان ننتقل إلى الفرض بإزالة سيناريوهات التدقيق وتطبيق `AppControl\WS2025\DefaultPolicy\Enforce` و`AppControl\WS2025\AppBlockList\Enforce`، فتصبح الأسماء المعروضة منتهية بـ `_Enforce`.

وعلى Server لا يستخدم OSConfig، يكون المسار اليدوي بالوحدة ConfigCI:

```powershell
Copy-Item C:\Windows\schemas\CodeIntegrity\ExamplePolicies\DefaultWindows_Audit.xml C:\AC\Base.xml
Set-CIPolicyIdInfo -FilePath C:\AC\Base.xml -ResetPolicyID     # معرّف جديد، ويحوّل السياسة إلى صيغة السياسات المتعددة
$id = ([xml](Get-Content C:\AC\Base.xml)).SiPolicy.PolicyID
ConvertFrom-CIPolicy -XmlFilePath C:\AC\Base.xml -BinaryFilePath "C:\AC\$id.cip"
CiTool.exe --update-policy "C:\AC\$id.cip"            # اسم الملف {PolicyID}.cip هو المطلوب عند النسخ اليدوي إلى CiPolicies\Active
# لاحقاً، للفرض: إزالة خيار التدقيق ثم إعادة التحويل والتطبيق
Set-RuleOption -FilePath C:\AC\Base.xml -Option 3 -Delete
```

#### الأخطاء الشائعة

- **البدء بالفرض مباشرة:** قد يمنع برنامج تشغيل أو خدمة إقلاع، وقد لا يقلع الـ Server. ابدأ دائماً بالخيار 3.
- **قواعد التجزئة لبرامج تتحدث كثيراً:** كل تحديث يغير التجزئة فيُمنع البرنامج؛ استخدم FilePublisher.
- **إزالة Policy طبقها OSConfig يدوياً بـ CiTool:** حماية الانحراف تعيدها بعد دورة التحديث (أربع ساعات افتراضياً)؛ أزلها بـ `Remove-OSConfigDesiredConfiguration`.
- **ظن أن الـ Policy التكميلية تستطيع المنع:** التكميلية توسّع فقط، والمنع مكانه الـ Policy الأساسية أو قائمة الحظر.
- **استخدام AppLocker وحده لحماية Server حساس:** لا يُعد حداً أمنياً ويمكن تجاوزه بصلاحيات المسؤول المحلي.

#### استكشاف الأعطال

1. برنامج لا يعمل بعد الفرض: ابحث في *CodeIntegrity/Operational* عن الحدث 3077 باسم الملف، فهو يذكر الـ Policy التي منعته.
2. نفّذ `citool -lp` لترى الـ Policies النشطة فعلاً وأوضاعها؛ Policy متوقعة غير ظاهرة تعني أن النشر لم يكتمل.
3. الـ Server لا يقلع بعد Policy خاطئة: استخدم بيئة الاسترداد لحذف ملف `.cip` من مجلد `CiPolicies\Active` ثم أعد التشغيل، ثم صحح الـ Policy في وضع التدقيق.
4. PowerShell Scripts تعمل بوضع اللغة المقيد (ConstrainedLanguage) بعد الفرض: هذا سلوك متوقع لـ UMCI، والحل توقيع الـ Scripts أو السماح بها في الـ Policy.

#### نقاط مهمة للامتحان

- Application Control for Windows اسم جامع لـ App Control for Business (WDAC سابقاً) وAppLocker؛ App Control لكل الجهاز ويعد حداً أمنياً؛ AppLocker لكل مستخدم أو مجموعة وليس حداً أمنياً.
- الخيار 3 *Enabled:Audit Mode*؛ حذفه يعني الفرض. والحدث 3076 للتدقيق و3077 للمنع في *CodeIntegrity/Operational*.
- الـ Policy التكميلية تتطلب الخيار 17 في الـ Policy الأساسية، ولا يمكنها إلا التوسيع.
- في Windows Server 2025 يطبق OSConfig Policy Microsoft الافتراضية بسيناريوهات `AppControl\WS2025\DefaultPolicy\Audit|Enforce`، ويتحقق منها بـ `citool -lp`.
- مستوى FilePublisher هو التوازن المعتاد بين الأمان وسهولة الصيانة.

#### أسئلة مراجعة

1. تريد منع أي برنامج غير معتمد على Servers قاعدة البيانات، وتريد حماية لا يتجاوزها مسؤول محلي بسهولة. أي تقنية تختار؟
   <details><summary>الإجابة</summary>App Control for Business (WDAC سابقاً)، لأنه يطبق في النواة على مستوى الجهاز وتعده Microsoft حداً أمنياً، بخلاف AppLocker.</details>
2. طبقت Policy في وضع التدقيق. ما الحدث الذي تراجعه لمعرفة ما كان سيُمنع؟
   <details><summary>الإجابة</summary>الحدث 3076 في سجل *Microsoft-Windows-CodeIntegrity/Operational*؛ أما 3077 فيظهر بعد الفرض عندما يُمنع الملف فعلاً.</details>
3. فريق التطبيقات يريد السماح ببرنامج جديد دون تعديل الـ Policy الأساسية التي يملكها فريق الأمن. كيف؟
   <details><summary>الإجابة</summary>بـ Policy تكميلية (Supplemental) ترتبط بمعرّف الـ Policy الأساسية، بشرط أن تحتوي الأساسية على الخيار 17 *Enabled:Allow Supplemental Policies*.</details>
4. حذف مسؤول Policy طبقها OSConfig بالأمر CiTool، ثم عادت بعد ساعات. لماذا وما الطريقة الصحيحة؟
   <details><summary>الإجابة</summary>لأن حماية الانحراف في OSConfig تعيد تطبيق السيناريو في دورة التحديث (أربع ساعات افتراضياً). الطريقة الصحيحة `Remove-OSConfigDesiredConfiguration` للسيناريو نفسه.</details>
5. لماذا لا يُنصح بقواعد التجزئة لبرنامج مراقبة يتحدث أسبوعياً؟
   <details><summary>الإجابة</summary>لأن كل تحديث يغير تجزئة الملفات فتُمنع النسخة الجديدة؛ قاعدة FilePublisher تعتمد على الناشر واسم الملف والحد الأدنى للإصدار فتبقى صالحة بعد التحديث.</details>

#### اللابات وبنك الأسئلة

- لا يوجد في المستودع بعد Lab مخصص للتحكم بالتطبيقات؛ أقرب مادة عملية هي [Lab 05-01-03: انحراف خط الأساس وOSConfig والحماية من الاستغلال](../../../windows-server/05-security-and-troubleshooting/01-hardening-and-security-policies/labs/win-lab-05-01-03-baseline-drift-and-exploit-protection/README.md) — المستوى المتقدم، لأنه يثبت وحدة OSConfig المستخدمة هنا.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/az-802/6.1.b.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).
- [الوحدة 05-01: التقوية وSecurity Policies](../../../windows-server/05-security-and-troubleshooting/01-hardening-and-security-policies/README.md)، القسم 8 (Application control) للشرح بالإنجليزية.
- أقسام مرتبطة: [6.1.a الحماية من الاستغلال](#topic-6.1.a)، و[6.1.f خط أساس OSConfig](#topic-6.1.f).
- Labs إضافية لهذا الموضوع: [WIN 05-01-04](../../../windows-server/05-security-and-troubleshooting/01-hardening-and-security-policies/labs/win-lab-05-01-04-app-control-exploit-protection-smartscreen/README.md) (أساسي)، [WIN 05-01-05](../../../windows-server/05-security-and-troubleshooting/01-hardening-and-security-policies/labs/win-lab-05-01-05-app-control-enforcement-rollout/README.md) (متوسط)، [WIN 05-01-06](../../../windows-server/05-security-and-troubleshooting/01-hardening-and-security-policies/labs/win-lab-05-01-06-endpoint-protection-fault-hunt/README.md) (متقدم).

<a id="topic-6.1.c"></a>
### 6.1.c — إعداد Credential Guard وإدارته (Configure and manage Credential Guard)

#### الشرح

عندما يسجل مستخدم دخوله إلى Windows، تحتفظ عملية سلطة الأمان المحلية **LSASS** في ذاكرتها بأسرار تسمح بالدخول الأحادي (SSO): تجزئة NTLM للمستخدم، وتذاكر Kerberos ومنها تذكرة منح التذاكر (TGT)، وبيانات الاعتماد المخزنة في Credential Manager للـ Domain. والمهاجم الذي يحصل على صلاحيات مسؤول على الـ Server يستطيع قراءة ذاكرة LSASS بأدوات معروفة وسرقة هذه الأسرار، ثم استخدامها على أجهزة أخرى دون معرفة كلمة المرور، وهذا ما يسمى تمرير التجزئة (Pass-the-Hash) وتمرير التذكرة (Pass-the-Ticket).

**Credential Guard** يمنع ذلك بعزل الأسرار في بيئة محمية بالافتراضية (VBS: Virtualization-based security). يستخدم المشرف (Hypervisor) لإنشاء ذاكرة معزولة لا يصل إليها حتى نواة Windows العادية، وتعمل فيها عملية صغيرة اسمها **LSAIso** (LSA المعزولة). تبقى LSASS في النظام العادي، لكنها عندما تحتاج سراً تطلب من LSAIso تنفيذ العملية عبر قناة محددة، فلا يخرج السر نفسه أبداً. والنتيجة أن تفريغ ذاكرة LSASS لا يعطي المهاجم تجزئات أو تذاكر قابلة لإعادة الاستخدام.

**ما الذي يحميه وما الذي لا يحميه:**

- يحمي تجزئات NTLM، وتذاكر Kerberos TGT، وبيانات اعتماد الـ Domain المخزنة.
- لا يحمي حسابات المستخدمين المحلية (SAM) ولا حسابات Microsoft، ولا يمنع راصد لوحة المفاتيح (Keylogger) من التقاط كلمة المرور أثناء كتابتها، ولا يحمي قاعدة NTDS على الـ Domain Controller.
- بعد تفعيله تتوقف بعض الوظائف القديمة لأنها تتطلب إخراج السر: تشفير DES في Kerberos، والتفويض غير المقيد (Unconstrained delegation)، واستخراج TGT، وNTLMv1. كما أن تطبيقات تستخدم Digest أو CredSSP أو MS-CHAPv2 أو تفويض بيانات الاعتماد لا تستفيد من بيانات الاعتماد المحفوظة ويُطلب من المستخدم إدخالها، مما يعرّضها للخطر أصلاً.

**المتطلبات:** تذكر وثائق Microsoft متطلبين: VBS (معالج 64 بت مع امتدادات الافتراضية Intel VT-x أو AMD-V ودعم SLAT) وSecure Boot؛ ويُوصى إضافةً بـ TPM (1.2 أو 2.0) وبقفل UEFI وحماية DMA. وعلى VM في Hyper-V تشترط الوثائق أن يكون الجهاز من الجيل الثاني (Generation 2؛ الجيل الأول غير مدعوم) وأن يملك الـ Host IOMMU، ويُفعَّل Secure Boot ويُضاف TPM افتراضي للحماية الأقوى؛ ولا تذكر الوثائق الافتراضية المتداخلة شرطاً. والحماية داخل الـ VM تصد الهجمات من داخله فقط، لا من مسؤول الـ Host. ولا يحتاج Credential Guard إلى دور Hyper-V مثبت على الـ Server. ولا تدعمه Microsoft على Exchange Server.

**التفعيل الافتراضي:** بدءاً من Windows Server 2025 يُفعَّل Credential Guard تلقائياً على الـ Servers التي تستوفي المتطلبات والـ License، وتكون **منضمة إلى Domain، وليست Domain Controller**، ولم يُعطَّل فيها صراحة من قبل (التعطيل الصريح قبل الترقية يبقى سارياً). والتفعيل التلقائي يكون **بلا قفل UEFI** حتى يمكن تعطيله عن بعد، ولا يشترط Secure Boot لتشغيل VBS في هذه الحالة وإن كان موصى به. أما Windows Server 2022 وما قبله فيحتاج تفعيلاً صريحاً. ويمكن اختيارياً توسيع الحماية لتشمل كلمة مرور حساب الكمبيوتر في AD (وضع تدقيق أو فرض).

**لماذا ليس على الـ Domain Controllers:** Microsoft لا توصي به على DC لأنه لا يضيف حماية هناك (الأسرار موجودة أصلاً في قاعدة NTDS)، وقد يسبب مشكلات توافق. وتُحمى الـ Domain Controllers بانضباط الطبقة 0 وبحماية LSA (`RunAsPPL`) كما في [6.2.d](#topic-6.2.d).

**طرق الإعداد:**

| الطريقة | الإعداد |
|---|---|
| الـ Group Policy | *Computer Configuration > Administrative Templates > System > Device Guard > Turn On Virtualization Based Security* = Enabled، وفي *Credential Guard Configuration* اختر *Enabled with UEFI lock* أو *Enabled without lock* |
| السجل | `HKLM\SYSTEM\CurrentControlSet\Control\DeviceGuard\EnableVirtualizationBasedSecurity = 1`، و`RequirePlatformSecurityFeatures = 1` (Secure Boot) أو `3` (مع DMA)، و`HKLM\SYSTEM\CurrentControlSet\Control\Lsa\LsaCfgFlags = 1` (مع قفل) أو `2` (بلا قفل) |
| Intune | إعداد Credential Guard في Settings catalog بالقيمتين نفسيهما |

**قفل UEFI:** مع القفل تُحفظ الإعدادات في متغيرات الـ Firmware، فلا يكفي تغيير السجل أو النهج لتعطيله، بل يلزم إجراء خاص يتطلب حضوراً فعلياً عند الإقلاع. القفل أقوى ضد مهاجم يملك صلاحيات المسؤول، لكنه يصعّب التراجع؛ لذلك جرّب بلا قفل أولاً.

**التحقق:** في `msinfo32` يظهر *Virtualization-based security Services Running: Credential Guard*، وفي PowerShell تحتوي الخاصية `SecurityServicesRunning` في الصنف `Win32_DeviceGuard` على القيمة `1`، وتظهر عملية `LsaIso.exe` في مدير المهام.

```mermaid
flowchart LR
    U["مستخدم يسجل الدخول"] --> L["LSASS<br/>(النظام العادي)"]
    L <-->|"طلب عملية لا السر"| I["LSAIso<br/>(ذاكرة VBS معزولة)"]
    M["مهاجم يفرغ ذاكرة LSASS"] -.->|"لا يجد تجزئات أو TGT"| L
    H["المشرف Hypervisor"] --- I
```

#### مثال عملي

File Server افتراضي `FS02` من الجيل الثاني على Hyper-V Host، يعمل بـ Windows Server 2022، والمطلوب تفعيل Credential Guard بلا قفل بالـ Group Policy والتحقق.

على الـ Host (والجهاز مطفأ):

```powershell
Set-VMFirmware -VMName FS02 -EnableSecureBoot On
Set-VMKeyProtector -VMName FS02 -NewLocalKeyProtector
Enable-VMTPM -VMName FS02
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

- **تفعيله على الـ Domain Controllers** اتباعاً لقاعدة «فعّله في كل مكان»؛ Microsoft لا توصي بذلك.
- **قراءة «Configured» على أنها «Running»:** إذا كانت `SecurityServicesConfigured` تحوي 1 و`SecurityServicesRunning` فارغة، فالمتطلبات غير مستوفاة (VBS أو Secure Boot، أو VM من الجيل الأول، أو Host بلا IOMMU).
- **تفعيله على Exchange Server:** غير مدعوم وقد يسبب مشكلات أداء.
- **التفعيل مع قفل UEFI قبل الاختبار** ثم اكتشاف تطبيق يحتاج التفويض غير المقيد؛ التراجع يصبح عملية يدوية مرهقة.
- **ظن أنه يحمي الحسابات المحلية:** لا يحمي SAM، ولذلك يبقى Windows LAPS ضرورياً ([6.1.g](#topic-6.1.g)).
- **تطبيقات VPN أو Wi-Fi بـ MS-CHAPv2:** تفقد الدخول الأحادي ويُطلب من المستخدم كلمة المرور كل مرة.

#### استكشاف الأعطال

1. `msinfo32` أو `Win32_DeviceGuard`: قارن المُعد بالعامل. ثم افحص في الـ VM جيله (`Get-VM -Name X | Select Generation`) وحالة Secure Boot (`Get-VMFirmware`) ووجود vTPM (`Get-VMSecurity`).
2. راجع سجل *System* عند الإقلاع لأحداث مصدرها *Wininit* تذكر حالة Credential Guard وأي فشل في تشغيله.
3. تطبيق توقف عن المصادقة بعد التفعيل: تحقق هل يعتمد على NTLMv1 أو DES أو التفويض غير المقيد، والحل نقله إلى Kerberos مع تفويض مقيد أو مبني على المورد (RBCD).
4. تريد تعطيله: احذف الإعداد من النهج أو اجعل `LsaCfgFlags = 0` في المسارين (`HKLM\SYSTEM\CurrentControlSet\Control\Lsa` و`HKLM\SOFTWARE\Policies\Microsoft\Windows\DeviceGuard`) ثم أعد التشغيل؛ ومع قفل UEFI يلزم الإجراء الخاص الموثق من Microsoft.

#### نقاط مهمة للامتحان

- Credential Guard يعزل تجزئات NTLM وتذاكر TGT وبيانات اعتماد الـ Domain في LSAIso داخل VBS، ويحمي من Pass-the-Hash وPass-the-Ticket.
- مفعّل افتراضياً في Windows Server 2025 على الـ Servers المنضمة إلى Domain التي ليست Domain Controllers وتستوفي المتطلبات، وبلا قفل UEFI.
- لا يُوصى به على الـ Domain Controllers، ولا يحمي SAM المحلية.
- GPO: *System > Device Guard > Turn On Virtualization Based Security*؛ السجل `LsaCfgFlags`: 1 مع القفل، 2 بلا قفل، 0 معطّل.
- يكسر DES وNTLMv1 والتفويض غير المقيد واستخراج TGT.
- في Hyper-V: جيل ثانٍ إلزامياً وHost بـ IOMMU، مع Secure Boot وvTPM للحماية الأقوى.

#### أسئلة مراجعة

1. مهاجم حصل على صلاحيات مسؤول على Application Server يعمل بـ Credential Guard، وفرّغ ذاكرة LSASS. ماذا يجد؟
   <details><summary>الإجابة</summary>لا يجد تجزئات NTLM أو تذاكر TGT قابلة لإعادة الاستخدام لحسابات الـ Domain، لأنها محفوظة في LSAIso داخل الذاكرة المعزولة؛ لكن الحسابات المحلية في SAM تبقى غير محمية بهذه الميزة.</details>
2. Server بنظام Windows Server 2025 عضو في Domain يستوفي المتطلبات ولم يضبطه أحد. هل Credential Guard يعمل؟
   <details><summary>الإجابة</summary>نعم في الغالب، لأن Windows Server 2025 يفعّله افتراضياً على الـ Servers المنضمة إلى Domain غير الـ Domain Controllers إذا استوفت المتطلبات والـ License ولم يُعطّل صراحة، وبلا قفل UEFI.</details>
3. تقرير `Win32_DeviceGuard` يظهر أن Credential Guard مُعد لكنه لا يعمل على VM. ما أول ما تفحصه؟
   <details><summary>الإجابة</summary>أن الجهاز من الجيل الثاني (الجيل الأول غير مدعوم)، وأن الـ Host يملك IOMMU، وأن Secure Boot مفعّل وvTPM مضاف، ثم سجل System (أحداث Wininit) لسبب عدم التشغيل.</details>
4. فريق الأمن يريد تفعيل Credential Guard على الـ Domain Controllers أيضاً. بماذا تنصحه؟
   <details><summary>الإجابة</summary>بعدم ذلك؛ Microsoft لا توصي به على الـ Domain Controllers لأنه لا يضيف حماية (الأسرار في NTDS) وقد يسبب مشكلات توافق. الحماية هناك بعزل الطبقة 0 وحماية LSA وتقوية DC.</details>
5. ما الفرق العملي بين «Enabled with UEFI lock» و«Enabled without lock»؟
   <details><summary>الإجابة</summary>مع القفل تُحفظ الإعدادات في متغيرات UEFI فلا يعطّلها تعديل السجل أو النهج عن بعد، وهذا أقوى ضد المهاجم لكنه يتطلب إجراء خاصاً للتعطيل؛ بلا قفل يمكن تعطيله مركزياً، ولذلك يناسب مرحلة التجربة.</details>
6. بعد تفعيل Credential Guard فشل تطبيق قديم يستخدم التفويض غير المقيد. ما الحل الموصى به؟
   <details><summary>الإجابة</summary>تحويل التطبيق إلى التفويض المقيد (Constrained) أو المبني على المورد (RBCD)، لأن Credential Guard يمنع التفويض غير المقيد لأنه يتطلب إرسال TGT للمستخدم.</details>

#### اللابات وبنك الأسئلة

- [Lab 05-01-02: عزل الطبقة 0 بصومعة الـ Authentication Policies وقيود الدخول وCredential Guard](../../../windows-server/05-security-and-troubleshooting/01-hardening-and-security-policies/labs/win-lab-05-01-02-tier0-silo-and-credential-guard/README.md) — المستوى المتوسط.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/az-802/6.1.c.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).
- [الوحدة 05-01: التقوية وSecurity Policies](../../../windows-server/05-security-and-troubleshooting/01-hardening-and-security-policies/README.md)، القسم 5 للشرح بالإنجليزية.
- أقسام مرتبطة: [3.1.c الافتراضية المتداخلة](03-virtual-machines.md#topic-3.1.c)، و[6.2.c مجموعة Protected Users](#topic-6.2.c)، و[6.2.d تقوية الـ Domain Controllers](#topic-6.2.d).
- Labs إضافية لهذا الموضوع: [WIN 05-01-07](../../../windows-server/05-security-and-troubleshooting/01-hardening-and-security-policies/labs/win-lab-05-01-07-osconfig-baseline-and-credential-guard/README.md) (أساسي)، [WIN 05-01-06](../../../windows-server/05-security-and-troubleshooting/01-hardening-and-security-policies/labs/win-lab-05-01-06-endpoint-protection-fault-hunt/README.md) (متقدم).

<a id="topic-6.1.d"></a>
### 6.1.d — إعداد Microsoft Defender SmartScreen (Configure Microsoft Defender SmartScreen)

#### الشرح

**Microsoft Defender SmartScreen** خدمة حماية تعتمد على السمعة (Reputation-based protection): قبل أن يفتح المستخدم موقعاً أو يشغّل ملفاً نزّله من الإنترنت، يسأل Windows خدمة SmartScreen السحابية عن سمعة هذا الموقع أو الملف، ثم يقرر هل يمرّره أو يعرض تحذيراً أو يمنعه. وهي لا تفحص محتوى الملف كما يفعل برنامج مكافحة الفيروسات، بل تجيب عن سؤالين: هل هذا العنوان أو الملف معروف بأنه خبيث أو تصيّدي؟ وهل هذا الملف شائع ومعروف أصلاً؟ فالملف التنفيذي الجديد النادر الذي لم يره أحد يحصل على تحذير حتى لو لم يكن خبيثاً، لأن قلة الانتشار في حد ذاتها إشارة خطر.

**لماذا يهم على الـ Server:** الـ Server ليس جهاز تصفح، لكن المسؤولين ينزّلون عليه أدوات وبرامج تشغيل وتحديثات، وكثير من الاختراقات يبدأ بأداة مزيفة نُزّلت من موقع شبيه بالموقع الأصلي. ولأن المسؤول يعمل بصلاحيات عالية، فأي ملف خبيث يشغله يصبح خطيراً جداً. ووثائق SmartScreen لدى Microsoft تذكر Windows 10 و11 صراحة، لكن مكوناتها موجودة عملياً في تثبيتات Windows Server بتجربة سطح المكتب (Desktop Experience) لأنها مرتبطة بمستكشف الملفات (File Explorer) والمتصفح Microsoft Edge، وتُضبط بإعدادات النهج نفسها؛ فتحقق من السلوك على إصدارك قبل الاعتماد عليه. أما Server Core فلا يحوي هذه الواجهات.

**مكونات SmartScreen:**

- **سمعة التطبيقات والملفات (Check apps and files):** يعمل في مستكشف الملفات عند تشغيل ملف يحمل «علامة الويب» (Mark of the Web)، وهي تدفق بيانات بديل اسمه `Zone.Identifier` يكتبه المتصفح على الملفات المنزّلة ويحدد منطقتها (Zone 3 = الإنترنت). الملف المنسوخ من مشاركة داخلية أو USB لا يحمل العلامة عادةً فلا يُفحص.
- **SmartScreen في Microsoft Edge:** يحمي من مواقع الـ Phishing والـ Malware ومواقع الاحتيال، ويفحص التنزيلات قبل اكتمالها.
- **حجب التطبيقات غير المرغوب فيها (PUA) وتطبيقات المتجر،** وعلى Windows 11 فقط «الحماية المحسّنة من الـ Phishing» (Enhanced Phishing Protection) التي تحذّر عند إدخال كلمة مرور Windows في موقع أو تطبيق خطر.

**سلوك التحذير:** افتراضياً يعرض SmartScreen تحذيراً يستطيع المستخدم تجاوزه بالضغط على *More info > Run anyway*. وتوصي Microsoft بمنع هذا التجاوز في المؤسسات، أي ضبط الوضع **Warn and prevent bypass**، لأن المستخدم الذي يريد تشغيل أداة سيضغط «تشغيل على أي حال» دون تفكير.

**إعدادات الـ Group Policy:**

| الإعداد (تحت Computer Configuration > Administrative Templates) | الغرض | التوصية |
|---|---|---|
| *Windows Components > Windows Defender SmartScreen > Explorer > Configure Windows Defender SmartScreen* (في Templates أقدم: *Windows Components > File Explorer*) | تشغيل سمعة الملفات في المستكشف، واختيار *Warn* أو *Warn and prevent bypass* | Enabled مع *Warn and prevent bypass* |
| *Windows Components > Windows Defender SmartScreen > Explorer > Configure App Install Control* | السماح بتثبيت التطبيقات من المتجر فقط أو التحذير | حسب الـ Policy؛ لا يؤثر في الملفات من الشبكة الداخلية أو USB |
| *Microsoft Edge > SmartScreen settings > Configure Microsoft Defender SmartScreen* | تشغيل SmartScreen في Edge ومنع المستخدم من إطفائه | Enabled |
| *Microsoft Edge > SmartScreen settings > Prevent bypassing Microsoft Defender SmartScreen prompts for sites* | منع تجاوز تحذير المواقع | Enabled |
| *Microsoft Edge > SmartScreen settings > Prevent bypassing of Microsoft Defender SmartScreen warnings about downloads* | منع تنزيل الملفات غير الموثقة بعد التحذير | Enabled |

إعدادات Edge تتطلب إضافة ADMX Templates الخاصة بـ Microsoft Edge إلى المخزن المركزي (Central Store). وكل إعداد «Enabled» يعني أن المستخدم لا يستطيع إطفاءه، و«Disabled» يعني أنه مطفأ ولا يستطيع تشغيله، و«Not configured» يترك القرار للمستخدم. وتقابل إعدادات Explorer في السجل القيمتين `EnableSmartScreen` و`ShellSmartScreenLevel` (Warn أو Block) تحت `HKLM\SOFTWARE\Policies\Microsoft\Windows\System`.

**الاعتماد على الشبكة:** يحتاج SmartScreen إلى الوصول إلى خدمات Microsoft السحابية. الـ Server المعزول عن الإنترنت لا يحصل على حكم سمعة، فيعرض رسالة بأن SmartScreen غير قابل للوصول، ولذلك يجب السماح بعناوينه عبر الـ Proxy أو قبول أن الحماية محدودة على الشبكات المعزولة. وعند ربط الـ Server بـ Microsoft Defender for Endpoint يمكن إضافة مؤشرات مخصصة (Custom indicators) لمنع عناوين أو ملفات بعينها، يطبقها SmartScreen في Edge وحماية الشبكة (Network protection) في بقية المتصفحات.

```mermaid
sequenceDiagram
    participant A as "المسؤول على SRV01"
    participant E as "Edge / File Explorer"
    participant S as "خدمة SmartScreen السحابية"
    A->>E: تنزيل tool.exe ثم تشغيله
    E->>S: سمعة العنوان والملف؟
    S-->>E: "غير معروف / خبيث / موثوق"
    alt خبيث أو غير معروف مع Warn and prevent bypass
        E-->>A: تحذير بلا زر Run anyway
    else موثوق
        E-->>A: يعمل الملف
    end
```

#### مثال عملي

المطلوب على الـ Jump Servers في `OU=Admin-Jump,OU=Servers`: تفعيل SmartScreen في المستكشف وEdge مع منع التجاوز.

```powershell
New-GPO -Name 'SEC-SmartScreen-JumpServers' |
    New-GPLink -Target 'OU=Admin-Jump,OU=Servers,DC=corp,DC=example,DC=com'

# المستكشف: تشغيل SmartScreen ومنع التجاوز (المقابل لـ Warn and prevent bypass)
Set-GPRegistryValue -Name 'SEC-SmartScreen-JumpServers' -Key 'HKLM\SOFTWARE\Policies\Microsoft\Windows\System' `
    -ValueName EnableSmartScreen -Type DWord -Value 1
Set-GPRegistryValue -Name 'SEC-SmartScreen-JumpServers' -Key 'HKLM\SOFTWARE\Policies\Microsoft\Windows\System' `
    -ValueName ShellSmartScreenLevel -Type String -Value 'Block'
```

إعدادات Edge الثلاثة تُضبط من محرر GPO بعد نسخ Edge Templates إلى `\\corp.example.com\SYSVOL\corp.example.com\Policies\PolicyDefinitions`. ثم على الـ Jump Server:

```powershell
gpupdate /force
Get-ItemProperty 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\System' |
    Select-Object EnableSmartScreen, ShellSmartScreenLevel
# اختبار: ملف منزّل يحمل علامة الويب
Get-Content .\Downloads\tool.exe -Stream Zone.Identifier
```

مخرجات تمثيلية:

```text
EnableSmartScreen ShellSmartScreenLevel
----------------- ---------------------
                1 Block

[ZoneTransfer]
ZoneId=3
```

`ZoneId=3` يعني أن الملف من منطقة الإنترنت، فيمر عبر SmartScreen عند تشغيله، ولن يظهر للمسؤول زر *Run anyway* إذا كانت سمعته سيئة أو مجهولة.

#### الأخطاء الشائعة

- **تفعيل SmartScreen دون منع التجاوز:** المستخدم يضغط *Run anyway* فتفقد الحماية معناها.
- **إزالة علامة الويب بـ `Unblock-File` بشكل روتيني** على كل ما يُنزّل، فيتجاوز الملف فحص السمعة.
- **الاعتقاد أن SmartScreen بديل لمكافحة الفيروسات:** هو فحص سمعة فقط، ولا يفحص الملفات المنسوخة من الشبكة الداخلية.
- **نسيان ADMX Templates الخاصة بـ Edge** فلا تظهر إعداداته في محرر النهج.
- **Servers بلا وصول للإنترنت** يُتوقع منها حماية كاملة، بينما لا تستطيع الاستعلام عن السمعة أصلاً.

#### استكشاف الأعطال

1. التحذير لا يظهر: تحقق من وجود علامة الويب بالأمر `Get-Item <file> -Stream *`؛ الملف بلا `Zone.Identifier` لا يُفحص.
2. الإعداد لا يُطبق: `gpresult /h` ثم افحص قيم السجل تحت `Policies\Microsoft\Windows\System` وفي Edge صفحة `edge://policy`.
3. رسالة «SmartScreen can't be reached»: افحص الـ Proxy والـ Firewall الخارج إلى خدمات Microsoft.
4. أداة داخلية مشروعة تُمنع: وقّعها بشهادة توقيع شيفرة موثوقة، أو انشرها من مشاركة داخلية أو بأداة نشر، بدلاً من إضعاف الـ Policy للجميع.
5. للتشخيص التفصيلي يمكن تفعيل سجل *Microsoft-Windows-SmartScreen/Debug* في عارض الأحداث (أو بالأمر `wevtutil sl Microsoft-Windows-SmartScreen/Debug /e:true`)، وهو معطل افتراضياً.

#### نقاط مهمة للامتحان

- SmartScreen حماية بالسمعة للمواقع والتنزيلات والتطبيقات، وتفحص الملفات التي تحمل علامة الويب (`Zone.Identifier`).
- الافتراضي يسمح بتجاوز التحذير؛ التوصية *Warn and prevent bypass* في المستكشف، وتفعيل *Prevent bypassing* للمواقع والتنزيلات في Edge.
- إعداد المستكشف تحت *Windows Components > Windows Defender SmartScreen > Explorer*، وإعدادات Edge تتطلب ADMX Templates الخاصة به.
- *Configure App Install Control* يتحكم بتثبيت التطبيقات من خارج المتجر ولا يؤثر في الملفات من الـ LAN أو USB.
- يحتاج اتصالاً بخدمات Microsoft السحابية، ويرتبط بمؤشرات Defender for Endpoint المخصصة.

#### أسئلة مراجعة

1. مسؤول نزّل أداة مزيفة، فظهر تحذير SmartScreen لكنه ضغط *Run anyway*. أي إعداد كان سيمنع ذلك؟
   <details><summary>الإجابة</summary>ضبط *Configure Windows Defender SmartScreen* في المستكشف على *Warn and prevent bypass*، وفي Edge تفعيل *Prevent bypassing of Microsoft Defender SmartScreen warnings about downloads*.</details>
2. نُسخ ملف تنفيذي مشبوه من مشاركة داخلية إلى الـ Server وشُغّل دون أي تحذير من SmartScreen. لماذا؟
   <details><summary>الإجابة</summary>لأن الملف لا يحمل علامة الويب (`Zone.Identifier`)؛ SmartScreen في المستكشف يفحص الملفات القادمة من الإنترنت، ولذلك نحتاج طبقات أخرى مثل مكافحة الفيروسات والتحكم بالتطبيقات.</details>
3. لماذا لا تظهر إعدادات SmartScreen الخاصة بـ Edge في محرر النهج رغم وجود إعداد المستكشف؟
   <details><summary>الإجابة</summary>لأن ADMX Templates الخاصة بـ Microsoft Edge غير مضافة إلى المخزن المركزي؛ يجب تنزيلها ونسخها إلى `PolicyDefinitions`.</details>
4. هل يناسب SmartScreen Server من نوع Server Core معزولاً تماماً عن الإنترنت؟
   <details><summary>الإجابة</summary>لا يقدم فيه حماية تذكر: Server Core لا يحوي المستكشف وEdge، والـ Server المعزول لا يستطيع الاستعلام عن السمعة من الخدمة السحابية.</details>
5. ما الفرق بين وضعي *Warn* و*Warn and prevent bypass*؟
   <details><summary>الإجابة</summary>في *Warn* يرى المستخدم التحذير ويستطيع المتابعة، وفي *Warn and prevent bypass* لا يستطيع تشغيل الملف المصنف خطراً أو المجهول بعد التحذير.</details>

#### اللابات وبنك الأسئلة

- لا يوجد في المستودع بعد Lab مخصص لـ SmartScreen؛ أقرب مادة هي [الوحدة 05-01: التقوية وSecurity Policies](../../../windows-server/05-security-and-troubleshooting/01-hardening-and-security-policies/README.md) و[Lab 02-03-02: استيراد خط أساس أمني وتفضيلات النهج](../../../windows-server/02-active-directory/03-group-policy/labs/win-lab-02-03-02-baseline-preferences-targeting/README.md) — المستوى المتوسط، لتوزيع الإعدادات بالـ Group Policy.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/az-802/6.1.d.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).
- أقسام مرتبطة: [6.1.e أمان النظام بالـ Group Policy](#topic-6.1.e)، و[6.1.h Defender for Servers](#topic-6.1.h)، و[1.4.a تطبيق الـ Group Policy](01-ad-ds.md#topic-1.4.a).
- Labs إضافية لهذا الموضوع: [WIN 05-01-04](../../../windows-server/05-security-and-troubleshooting/01-hardening-and-security-policies/labs/win-lab-05-01-04-app-control-exploit-protection-smartscreen/README.md) (أساسي)، [WIN 05-01-05](../../../windows-server/05-security-and-troubleshooting/01-hardening-and-security-policies/labs/win-lab-05-01-05-app-control-enforcement-rollout/README.md) (متوسط)، [WIN 05-01-06](../../../windows-server/05-security-and-troubleshooting/01-hardening-and-security-policies/labs/win-lab-05-01-06-endpoint-protection-fault-hunt/README.md) (متقدم).

<a id="topic-6.1.e"></a>
### 6.1.e — تطبيق أمان نظام التشغيل باستخدام نهج المجموعة (Implement operating system security by using Group Policies)

#### الشرح

الـ Group Policy هو الوسيلة التقليدية والأكثر انتشاراً لفرض إعدادات الأمان على الـ Servers المنضمة إلى الـ Domain. والفكرة هنا ليست ضبط إعداد واحد، بل بناء **خط أساس أمني (Security baseline)**: مجموعة موثقة ومرقمة الإصدار من الإعدادات يجب أن يستوفيها كل Server بحسب دوره، تُطبَّق تلقائياً وتُعاد كل دورة تحديث (كل 90 دقيقة تقريباً مع فارق عشوائي حتى 30 دقيقة للأعضاء، و5 دقائق للـ Domain Controllers)، وإعدادات الأمان تُعاد أيضاً كل 16 ساعة حتى لو لم يتغير النهج.

**أين توجد إعدادات الأمان:** تحت *Computer Configuration > Policies > Windows Settings > Security Settings*:

| العقدة | ما تضبطه |
|---|---|
| Account Policies | كلمات المرور وقفل الحساب وKerberos؛ تؤثر في حسابات الـ Domain فقط عند ربطها بالـ Domain ([6.2.a](#topic-6.2.a)) |
| Local Policies > Audit Policy | التدقيق الأساسي القديم (يُفضّل المتقدم) |
| Local Policies > User Rights Assignment | من يسجل الدخول محلياً أو عبر RDP أو الشبكة، ومن يملك امتيازات مثل Debug programs |
| Local Policies > Security Options | عشرات الإعدادات: مستوى مصادقة LAN Manager، وتوقيع SMB، وتقييد NTLM، وحسابات Administrator وGuest، ورسائل الدخول، وUAC |
| Event Log | أحجام السجلات والاحتفاظ بها |
| Restricted Groups | فرض عضوية مجموعات محلية (مثل Administrators) |
| System Services | نوع بدء الخدمات (مثل تعطيل Print Spooler على DC) وأذوناتها |
| Registry وFile System | أذونات مفاتيح السجل والملفات |
| Windows Defender Firewall with Advanced Security | ملفات تعريف الجدار وقواعده وقواعد أمان الاتصال ([6.1.i](#topic-6.1.i)) |
| Application Control Policies | AppLocker |
| Advanced Audit Policy Configuration | التدقيق المتقدم بـ 50+ فئة فرعية |

ومعها إعدادات في *Administrative Templates* مثل *System > Device Guard* (Credential Guard)، و*System > LAPS*، و*Windows Components > Microsoft Defender Antivirus* و*Microsoft Defender Exploit Guard* و*Windows Defender SmartScreen*، و*Network > Lanman Workstation / Lanman Server* (إعدادات SMB في 2025).

**مصادر خطوط الأساس:** خط أساس Microsoft الأمني ضمن **Security Compliance Toolkit (SCT)** المجاني، ويأتي بـ Backups لكائنات GPO لكل دور (Domain Controller وMember Server وDomain Security)، ومعه أداة **Policy Analyzer** لمقارنة النهج والقيم الفعلية وأداة **LGPO.exe** لتطبيق النهج على الـ Servers في مجموعة العمل. وهناك أيضاً معايير CIS (المستوى 1 والمستوى 2) ودليل DISA STIG للجهات الحكومية. وفي Windows Server 2025 يوجد بديل ثالث هو OSConfig ([6.1.f](#topic-6.1.f)).

**التصميم:** كائنات GPO منفصلة لكل غرض (خط أساس الأعضاء، خط أساس الـ Domain Controllers، الـ Firewall، LAPS)، مرتبطة بـ OUs مصممة حسب الطبقة والدور (`OU=Tier1,OU=Servers`)، وتُجرّب أولاً على وحدة تجريبية. وتذكّر ترتيب المعالجة **LSDOU**: المحلي ثم الموقع ثم الـ Domain ثم الـ OUs من الأعلى إلى الأسفل، والأخير يفوز عند التعارض إلا إذا كان Link أعلى «Enforced». والتصفية الأمنية (Security filtering) وتصفية WMI تحددان على من يُطبَّق الكائن. وأدوات **الـ Security Templates** القديمة (ملفات `.inf` مع `secedit` وأداة Security Configuration and Analysis) تبقى مفيدة لتصدير الإعدادات الفعلية ومقارنتها.

**مبادئ عملية:** لا تعدّل *Default Domain Policy* إلا لـ Account Policy، ولا *Default Domain Controllers Policy* إلا لحقوق المستخدمين ونهج التدقيق الخاص بالـ Domain Controllers؛ واجعل باقي الإعدادات في كائنات مستقلة. ولا تمنع حق الدخول لمجموعة واسعة مثل *Authenticated Users* دون اختبار، لأن ذلك قد يقفل الـ Server أمام الجميع.

```mermaid
flowchart TD
    SCT["SCT: نسخ GPO لخط أساس Microsoft"] -->|"Import-GPO"| G1["SEC-Baseline-MemberServer"]
    G1 --> PIL["OU=Pilot<br/>تجربة وPolicy Analyzer"]
    PIL -->|"نجاح"| T1["OU=Tier1,OU=Servers"]
    G2["SEC-Firewall-Servers"] --> T1
    G3["SEC-LAPS"] --> T1
    T1 --> R["gpresult /h<br/>التحقق من النتيجة الفعلية"]
```

#### مثال عملي

استيراد خط أساس Microsoft للـ Member Servers وتجربته على وحدة تجريبية، ثم إضافة إعدادات مخصصة: تعطيل Print Spooler على الـ Servers التي لا تطبع، وحرمان مجموعة مسؤولي الـ Domain من الدخول المحلي إلى الـ Servers في الطبقة 1.

```powershell
# 1) استيراد النسخة الاحتياطية من حزمة SCT (اسم النسخة كما في المجلد الذي نزّلته؛ ولخوادم 2025 استخدم حزمة خط أساس 2025 إن توفرت في SCT)
Import-GPO -BackupGpoName 'MSFT Windows Server 2022 - Member Server' `
    -Path 'C:\SCT\Windows Server 2022 Security Baseline\GPOs' `
    -TargetName 'SEC-Baseline-MemberServer' -CreateIfNeeded
New-GPLink -Name 'SEC-Baseline-MemberServer' -Target 'OU=Pilot,OU=Servers,DC=corp,DC=example,DC=com'

# 2) كائن مستقل للإضافات الخاصة بالمؤسسة
New-GPO -Name 'SEC-Tier1-Custom' | New-GPLink -Target 'OU=Tier1,OU=Servers,DC=corp,DC=example,DC=com'
# تعطيل خدمة Spooler: من المحرر > System Services > Print Spooler = Disabled
# حقوق المستخدم: User Rights Assignment > Deny log on locally + Deny log on through Remote Desktop Services
#                = CORP\Domain Admins, CORP\Enterprise Admins  (أسرار الطبقة 0 لا تُكتب على الطبقة 1)

# 3) على خادم تجريبي
gpupdate /force
gpresult /scope computer /r
secedit /export /cfg C:\Temp\effective.inf /areas USER_RIGHTS
Select-String -Path C:\Temp\effective.inf -Pattern 'SeDenyInteractiveLogonRight'
```

مخرجات تمثيلية (مختصرة):

```text
    Applied Group Policy Objects
    -----------------------------
        SEC-Tier1-Custom
        SEC-Baseline-MemberServer
        Default Domain Policy

SeDenyInteractiveLogonRight = *S-1-5-21-...-512,*S-1-5-21-...-519
```

الـ RID 512 هو Domain Admins و519 هو Enterprise Admins. ثم نقارن النهج المطبق بخط الأساس في Policy Analyzer قبل نقل الـ Link إلى وحدات الإنتاج.

#### الأخطاء الشائعة

- **وضع كل شيء في Default Domain Policy:** يصعب التتبع والتراجع، ويطبق إعدادات الـ Servers على كل جهاز في الـ Domain.
- **ربط الـ Password Policy بـ OU** ظناً أنها ستؤثر في مستخدمي الـ Domain فيها؛ هي تؤثر في الحسابات المحلية لأجهزة تلك الوحدة فقط.
- **رفض حق الدخول لمجموعة واسعة** مثل Administrators أو Authenticated Users، فيُقفل الـ Server.
- **تطبيق خط أساس الأعضاء على الـ Domain Controllers** أو العكس؛ لكل دور خط أساس مختلف.
- **تعارض GPO مع OSConfig** على الإعداد نفسه فيتبدل كل دورة.

#### استكشاف الأعطال

1. الإعداد لم يُطبق: `gpresult /h report.html` وابحث عن الكائن في *Applied* أو *Denied* مع السبب (تصفية أمنية، WMI، Link معطل).
2. الإعداد طُبق لكن بقيمة أخرى: ابحث في التقرير عن *Winning GPO* لمعرفة الكائن الفائز حسب LSDOU وEnforced.
3. راجع *Applications and Services Logs > Microsoft > Windows > GroupPolicy > Operational*، وفي سجل Application الحدث 1704 من المصدر *SceCli* يؤكد تطبيق نهج الأمان بنجاح، والحدث 1202 من المصدر نفسه يشير إلى خطأ في تطبيق إعدادات الأمان، غالباً بسبب حساب أو مجموعة لا يمكن تحويلها إلى SID.
4. `Get-GPInheritance -Target <OU>` لرؤية ترتيب الـ Links والوراثة.

#### نقاط مهمة للامتحان

- إعدادات الأمان في *Computer Configuration > Policies > Windows Settings > Security Settings*، وأهمها User Rights Assignment وSecurity Options.
- الـ Password Policy لحسابات الـ Domain تأتي فقط من GPO مرتبط بجذر الـ Domain (عادة Default Domain Policy)، أو من PSO.
- ترتيب المعالجة LSDOU، والأقرب يفوز إلا مع Enforced؛ وإعدادات الأمان تُعاد كل 16 ساعة حتى بلا تغيير.
- SCT يوفر خطوط Microsoft الأساسية وPolicy Analyzer وLGPO للـ Servers خارج الـ Domain.
- اختبر على OU تجريبية، وابدأ إعدادات NTLM والتطبيقات في وضع التدقيق.

#### أسئلة مراجعة

1. ربط مسؤول GPO فيه طول أدنى لكلمة المرور 14 حرفاً بوحدة `OU=Finance`، لكن المستخدمين ما زالوا يضعون كلمات من 8 أحرف. لماذا؟
   <details><summary>الإجابة</summary>لأن الـ Password Policy لحسابات الـ Domain لا تأتي إلا من GPO مرتبط بجذر الـ Domain؛ ربطها بـ OU يؤثر فقط في الحسابات المحلية لأجهزة تلك الوحدة. الحل للمجموعة المحددة هو Fine-Grained Password Policy (PSO).</details>
2. تريد منع أعضاء Domain Admins من الدخول إلى الـ Application Servers. أي إعدادات تستخدم؟
   <details><summary>الإجابة</summary>حقوق المستخدم *Deny log on locally* و*Deny log on through Remote Desktop Services* (ومعها عادة *Deny log on as a batch job* و*as a service* و*Deny access to this computer from the network*) في GPO مرتبط بوحدة الـ Servers في الطبقة 1.</details>
3. Server في مجموعة عمل خارج الـ Domain، وتريد تطبيق خط أساس Microsoft عليه. ما الأداة؟
   <details><summary>الإجابة</summary>LGPO.exe من Security Compliance Toolkit لاستيراد نسخة GPO إلى النهج المحلي، أو OSConfig بسيناريو WorkgroupMember إذا كان Windows Server 2025.</details>
4. في تقرير `gpresult` يظهر كائن خط الأساس تحت *Denied GPOs* بسبب *Security Filtering*. ما معنى ذلك؟
   <details><summary>الإجابة</summary>أن حساب الكمبيوتر ليس ضمن من يملكون إذن *Apply group policy* على الكائن، فيجب إضافة الكمبيوتر أو مجموعته (أو Authenticated Users مع إذن القراءة) إلى التصفية الأمنية.</details>
5. لماذا يُنصح بكائنات GPO منفصلة للـ Firewall وLAPS وخط الأساس بدلاً من كائن واحد؟
   <details><summary>الإجابة</summary>لتسهيل التتبع والتجربة والتراجع وتحديد المسؤولية، ولربط كل منها بنطاق مختلف عند الحاجة، ولأن تحديث خط الأساس من SCT يستبدل الكائن كاملاً فلا يجب أن يحتوي إعدادات مخصصة.</details>

#### اللابات وبنك الأسئلة

- [Lab 02-03: تصميم GPO، والمخزن المركزي، والفرض، والتصفية الأمنية وWMI، والاسترجاع الحلقي](../../../windows-server/02-active-directory/03-group-policy/labs/win-lab-02-03-gpo-design-and-filtering/README.md) — المستوى الأساسي.
- [Lab 05-01: خط الأساس الأمني وتقوية SMB وWindows LAPS وتدقيق المسؤولين المحليين](../../../windows-server/05-security-and-troubleshooting/01-hardening-and-security-policies/labs/win-lab-05-01-baseline-hardening-and-laps/README.md) — المستوى الأساسي.
- [Lab 03-04: خط أساس الـ Firewall بـ GPO وIPsec والتسجيل](../../../windows-server/03-network-services/04-windows-firewall/labs/win-lab-03-04-firewall-gpo-ipsec/README.md) — المستوى الأساسي.
- [Lab 05-04: نهج التدقيق المتقدم وتحقيق القفل وإعادة توجيه الأحداث](../../../windows-server/05-security-and-troubleshooting/04-auditing-and-event-logs/labs/win-lab-05-04-advanced-audit-and-wef/README.md) — المستوى الأساسي.
- [Lab 02-03-02: استيراد خط أساس أمني وتفضيلات النهج والاستهداف](../../../windows-server/02-active-directory/03-group-policy/labs/win-lab-02-03-02-baseline-preferences-targeting/README.md) — المستوى المتوسط.
- [Lab 03-04-02: Firewall Policy حسب الدور بـ GPO](../../../windows-server/03-network-services/04-windows-firewall/labs/win-lab-03-04-02-role-based-firewall-policy/README.md) — المستوى المتوسط.
- [Lab 05-01-02: عزل الطبقة 0 وCredential Guard](../../../windows-server/05-security-and-troubleshooting/01-hardening-and-security-policies/labs/win-lab-05-01-02-tier0-silo-and-credential-guard/README.md) — المستوى المتوسط.
- [Lab 05-01-03: انحراف خط الأساس وOSConfig والحماية من الاستغلال](../../../windows-server/05-security-and-troubleshooting/01-hardening-and-security-policies/labs/win-lab-05-01-03-baseline-drift-and-exploit-protection/README.md) — المستوى المتقدم.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/az-802/6.1.e.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).
- [الوحدة 05-01: التقوية وSecurity Policies](../../../windows-server/05-security-and-troubleshooting/01-hardening-and-security-policies/README.md) و[الوحدة 02-03: الـ Group Policy](../../../windows-server/02-active-directory/03-group-policy/README.md) للشرح بالإنجليزية.
- أقسام مرتبطة: [1.4.a تطبيق الـ Group Policy](01-ad-ds.md#topic-1.4.a)، و[6.1.f خط أساس OSConfig](#topic-6.1.f).

<a id="topic-6.1.f"></a>
### 6.1.f — إدارة خط الأساس الأمني لـ Windows Server باستخدام OSConfig (Manage Windows Server security baseline by using OSConfig)

#### الشرح

**OSConfig** منصة إعداد أمني جديدة مدمجة في **Windows Server 2025 فقط** (لا تدعم الإصدارات السابقة)، تطبق مجموعة إعدادات محددة مسبقاً تسمى **سيناريو (Scenario)**، ثم تحافظ عليها طوال عمر الـ Server. وتتكون من وحدة PowerShell اسمها `Microsoft.OSConfig` تُثبت من PowerShell Gallery، وAPIs في النظام، وتعريفات سيناريوهات تصف الإعدادات بأزواج «اسم/قيمة» مع ترتيبها واعتمادياتها، ثم مزودات إعداد (مثل CSP والسجل) تطبقها فعلياً.

**الفرق عن الـ Group Policy:** الـ Group Policy يعيد تطبيق الإعدادات دورياً لكنه يحتاج Domain وكائنات GPO وتصميم OUs، ولا يعطي تقرير امتثال مباشر لكل إعداد. أما OSConfig فيعمل محلياً على الـ Server سواء كان في Domain أو مجموعة عمل أو متصلاً بـ Azure Arc، ويعطي لكل إعداد حالة امتثال (Compliant/NotCompliant) وسبباً، ويملك **التحكم بالانحراف (Drift control)**: مهمة تحديث دورية (كل أربع ساعات افتراضياً) تعيد أي إعداد غيّره أحد إلى القيمة المطلوبة.

**السيناريوهات المتاحة:**

| الغرض | اسم السيناريو |
|---|---|
| خط أساس Domain Controller | `SecurityBaseline/WindowsServer/2025/DomainController` |
| خط أساس Member Server | `SecurityBaseline/WindowsServer/2025/MemberServer` |
| خط أساس Server في مجموعة عمل | `SecurityBaseline/WindowsServer/2025/WorkgroupMember` |
| Secured-core | `SecuredCore` |
| Microsoft Defender Antivirus | `Defender/Antivirus/WindowsServer/2025` |
| Windows LAPS (للأعضاء فقط) | `LAPS/WindowsServer/2025/MemberServer` |
| التحكم بالتطبيقات | `AppControl\WS2025\DefaultPolicy\Audit` أو `Enforce` ([6.1.b](#topic-6.1.b)) |

ملاحظة إصدار: الوثائق والإصدارات الأولى من الوحدة (عند صدور Windows Server 2025) استخدمت الصيغة `SecurityBaseline/WS2025/MemberServer`، أما الوثائق الحالية فتستخدم `SecurityBaseline/WindowsServer/2025/<Role>` وهي المعتمدة في هذا الكتاب؛ وإذا وجدت الصيغة القديمة في مرجع أو Script قديم فاستبدلها بالحالية. وسيناريوهات التحكم بالتطبيقات ما زالت في الوثائق الحالية بالصيغة `AppControl\WS2025\...`.

**ماذا يفعل خط الأساس:** يضم بضع مئات من الإعدادات موزعة على خمسة محاور: تقليل التعرض الشبكي (تشغيل الـ Firewall بكل ملفاته مع رفض الوارد افتراضياً، وتعطيل SMBv1 وفرض SMB 3.0 حداً أدنى، وتعطيل LLMNR وNetBIOS، وTLS 1.2 فأعلى)، ومقاومة سرقة بيانات الاعتماد (Credential Guard، وتشغيل LSASS عملية محمية PPL، وNTLMv2 فقط)، ومنع التنقل الجانبي (توقيع SMB إلزامي، وفلترة UAC البعيدة للحسابات المحلية، وقفل الحساب)، ومنع الاستمرار والعبث (ميزات Secured-core، وتعطيل AutoRun)، والتدقيق (فئات التدقيق المتقدم وتسجيل سطر الأوامر في الحدث 4688 وتكبير سجل الأمان).

**آثار يجب توقعها:** بعد تطبيق خط الأساس على Member Server أو Server في مجموعة عمل يجب تغيير كلمة مرور المسؤول المحلي لتوافق التعقيد وطول 14 حرفاً على الأقل؛ ويُمنع نسخ الملفات عبر RDP Session؛ وقد تفشل الاتصالات بأنظمة قديمة لا تدعم TLS 1.2 أو SMB 3.0. والتطبيق والإزالة يتطلبان إعادة تشغيل. والإزالة لا تضمن عودة كل إعداد إلى قيمته قبل التطبيق.

**التخصيص:** يمكن تغيير إعداد واحد مع بقاء حماية الانحراف، مثل `Set-OSConfigDesiredConfiguration -Scenario ... -Setting AuditDetailedFileShare -Value 3`. وبعض الإعدادات تطلب إدخالاً عند تخصيصها، مثل نص رسالة الدخول واسم حساب المسؤول الجديد.

**الإدارة على نطاق واسع وتعدد السلطات:** يعمل OSConfig مع PowerShell محلياً، ومع Windows Admin Center (أداة Security)، ومع **Azure Policy وتهيئة الأجهزة (Machine Configuration)** للـ Servers المتصلة بـ Azure Arc لمراقبة الامتثال. وعندما تدير أكثر من جهة الإعدادات نفسها يطبق OSConfig ترتيب أولوية: السلطة السحابية (Azure Policy) أولاً، ثم السلطة المحلية (Windows Admin Center وPowerShell)، ثم أي أداة أخرى. وإذا تغير دور الـ Server بعد ربطه بـ Arc (مثلاً ترقيته إلى Domain Controller) يجب حذف التعيين وإعادة تطبيقه.

**الإصدارات:** خطوط الأساس مرقمة الإصدار داخل وحدة OSConfig نفسها، واسم السيناريو لا يحوي رقم إصدار. للترقية: `Update-Module -Name Microsoft.OSConfig` ثم إعادة تطبيق السيناريو، فيُطلب منك إزالة الإصدار السابق ثم يُطبق الجديد كاملاً.

**قاعدة ذهبية:** لا تدر الإعداد نفسه بأداتين. إذا طبقت GPO وOSConfig على القيمة نفسها بقيمتين مختلفتين، فسيتبدل الإعداد كل دورة؛ اختر مصدراً واحداً لكل إعداد.

```mermaid
flowchart TB
    subgraph SRC["مصادر الإدارة"]
        AP["Azure Policy / Machine Configuration<br/>(أولوية أعلى)"]
        WAC["Windows Admin Center"]
        PS["PowerShell المحلي"]
    end
    AP --> MOD["وحدة Microsoft.OSConfig"]
    WAC --> MOD
    PS --> MOD
    MOD --> API["منصة OSConfig على الخادم"]
    API --> PROV["مزودات الإعداد: CSP والسجل"]
    PROV --> SEC["ميزات الأمان"]
    API -->|"مهمة تحديث كل 4 ساعات"| DRIFT["تصحيح الانحراف"]
```

#### مثال عملي

Member Server جديد `SRV02.corp.example.com` بإصدار Windows Server 2025، نطبق عليه خط الأساس ونقرأ الامتثال ونخصص إعداداً واحداً.

```powershell
# جلسة PowerShell بصلاحيات مسؤول
Install-Module -Name Microsoft.OSConfig -Scope AllUsers -Repository PSGallery -Force
Get-Module -ListAvailable -Name Microsoft.OSConfig

# التطبيق ثم إعادة التشغيل
Set-OSConfigDesiredConfiguration -Scenario SecurityBaseline/WindowsServer/2025/MemberServer -Default
Restart-Computer

# بعد الإقلاع: تقرير الامتثال
Get-OSConfigDesiredConfiguration -Scenario SecurityBaseline/WindowsServer/2025/MemberServer |
    Format-Table Name, @{Name='Status';Expression={$_.Compliance.Status}},
                 @{Name='Reason';Expression={$_.Compliance.Reason}} -AutoSize -Wrap

# تخصيص إعداد واحد مع بقاء حماية الانحراف
Set-OSConfigDesiredConfiguration -Scenario SecurityBaseline/WindowsServer/2025/MemberServer `
    -Setting AuditDetailedFileShare -Value 3
Get-OSConfigDesiredConfiguration -Scenario SecurityBaseline/WindowsServer/2025/MemberServer `
    -Setting AuditDetailedFileShare
```

مخرجات تمثيلية (مقتطع):

```text
Name                                   Status       Reason
----                                   ------       ------
AuditCredentialValidation              Compliant
EnableSMB1ProtocolServer               Compliant
RequireSecuritySignatureServer         Compliant
LmCompatibilityLevel                   Compliant
CredentialGuardConfiguration           NotCompliant  Hardware requirement not met
```

أسماء الإعدادات والسبب في هذا المقتطع توضيحية؛ اعتمد الأسماء التي تعرضها وحدتك. والسطر الأخير مثال لإعداد لا يتحقق لأن الـ Hardware لا يدعمه، وهو ما يجب توثيقه أو إصلاحه (مثل جيل ثانٍ مع Secure Boot وvTPM للـ VM). وعلى Server معزول عن الإنترنت تُحفظ الوحدة على جهاز متصل بالأمر `Save-Module -Name Microsoft.OSConfig -Path <مجلد>` ثم تُنسخ وتُستورد.

#### الأخطاء الشائعة

- **محاولة استخدام OSConfig على Windows Server 2022:** غير مدعوم؛ استخدم GPO وخطوط SCT هناك.
- **تطبيق سيناريو MemberServer على Domain Controller** أو العكس؛ لكل دور سيناريو.
- **ترك GPO يضبط القيمة نفسها** فيتصارع المصدران ويظهر الإعداد متقلباً في تقارير الامتثال.
- **نسيان تغيير كلمة مرور المسؤول المحلي** بعد التطبيق فتفشل عمليات لاحقة أو الدخول.
- **إزالة الإعداد يدوياً ثم التعجب من عودته:** هذا هو التحكم بالانحراف؛ الإزالة الصحيحة بـ `Remove-OSConfigDesiredConfiguration`.
- **ترقية Server مربوط بـ Arc إلى Domain Controller دون إعادة التعيين** فيبقى السيناريو القديم.

#### استكشاف الأعطال

1. إعداد يظهر NotCompliant: اقرأ عمود Reason؛ كثيراً ما يكون متطلب Hardware أو تعارض مع مصدر آخر.
2. قيمة تتبدل بين دورتين: ابحث عن GPO يضبطها (`gpresult /h`) وأزل أحد المصدرين.
3. انقطاع اتصال بـ Linux File Server أو جهاز تخزين قديم بعد التطبيق: السبب غالباً SMB 3.0 أو توقيع SMB أو TLS 1.2؛ إما تحديث الجهاز أو تخصيص الإعداد مع قبول موثق للمخاطرة.
4. أخطاء ترجمة SID في التقرير ضمن بعض بيئات الـ Domain يمكن تجاهلها لأنها لا تؤثر في بقية خط الأساس.
5. الامتثال على نطاق واسع: راجع تعيينات Azure Policy للـ Servers المتصلة بـ Arc بدلاً من فتح كل Server.

#### نقاط مهمة للامتحان

- OSConfig لـ Windows Server 2025 فقط، ويُثبت بالوحدة `Microsoft.OSConfig` من PowerShell Gallery.
- `Set-OSConfigDesiredConfiguration -Scenario <name> -Default` للتطبيق، و`Get-...` للتحقق والامتثال، و`Remove-...` للإزالة؛ وكلها تتطلب إعادة تشغيل للتطبيق والإزالة.
- ثلاثة خطوط أساس حسب الدور: DomainController وMemberServer وWorkgroupMember، وسيناريوهات مرافقة لـ SecuredCore وDefender Antivirus وLAPS.
- التحكم بالانحراف يعيد الإعدادات تلقائياً، وأولوية السلطات: Azure Policy ثم المحلي ثم الأدوات الأخرى.
- لا تدر الإعداد نفسه بـ GPO وOSConfig معاً.

#### أسئلة مراجعة

1. تريد خط أساس أمني على Server بنظام Windows Server 2025 في مجموعة عمل في موقع بعيد، مع تقرير امتثال لكل إعداد وتصحيح تلقائي. ما الحل؟
   <details><summary>الإجابة</summary>OSConfig بسيناريو `SecurityBaseline/WindowsServer/2025/WorkgroupMember`، فهو لا يحتاج Domain، ويعطي امتثالاً لكل إعداد، ويصحح الانحراف تلقائياً.</details>
2. طبقت خط أساس OSConfig على Member Server، ثم لاحظت أن إعداد توقيع SMB يتبدل بين قيمتين. ما السبب المحتمل؟
   <details><summary>الإجابة</summary>وجود GPO يضبط الإعداد نفسه بقيمة مختلفة، فيكتب كل منهما قيمته في دورته. الحل إبقاء مصدر واحد لهذا الإعداد.</details>
3. وصلت نسخة أحدث من خط الأساس. كيف تنقل الـ Server إليها؟
   <details><summary>الإجابة</summary>`Update-Module -Name Microsoft.OSConfig` ثم إعادة تشغيل `Set-OSConfigDesiredConfiguration` للسيناريو نفسه بالمعامل `-Default`، والموافقة على إزالة الإصدار السابق، ثم إعادة التشغيل.</details>
4. ما الأمر الذي يغير إعداداً واحداً في خط الأساس دون فقدان التحكم بالانحراف؟
   <details><summary>الإجابة</summary>`Set-OSConfigDesiredConfiguration -Scenario <name> -Setting <SettingName> -Value <value>`، فتصبح القيمة الجديدة هي الحالة المطلوبة التي يحافظ عليها OSConfig.</details>
5. Server متصل بـ Azure Arc ومطبق عليه خط أساس الأعضاء رُقّي إلى Domain Controller. ماذا يجب أن تفعل؟
   <details><summary>الإجابة</summary>حذف تعيين خط الأساس وإعادة تطبيقه حتى تتعرف منصة Machine Configuration على الدور الجديد وتطبق سيناريو DomainController.</details>

#### اللابات وبنك الأسئلة

- [Lab 05-01-03: البحث عن انحراف خط الأساس: OSConfig والحماية من الاستغلال والتراجع](../../../windows-server/05-security-and-troubleshooting/01-hardening-and-security-policies/labs/win-lab-05-01-03-baseline-drift-and-exploit-protection/README.md) — المستوى المتقدم.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/az-802/6.1.f.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).
- [الوحدة 05-01: التقوية وSecurity Policies](../../../windows-server/05-security-and-troubleshooting/01-hardening-and-security-policies/README.md) للشرح بالإنجليزية.
- أقسام مرتبطة: [2.2.b ضبط الإعدادات بـ Azure Arc](02-hybrid-workloads.md#topic-2.2.b)، و[6.1.e أمان النظام بالـ Group Policy](#topic-6.1.e)، و[6.1.b التحكم بالتطبيقات](#topic-6.1.b).
- Labs إضافية لهذا الموضوع: [WIN 05-01-07](../../../windows-server/05-security-and-troubleshooting/01-hardening-and-security-policies/labs/win-lab-05-01-07-osconfig-baseline-and-credential-guard/README.md) (أساسي)، [WIN 05-01-08](../../../windows-server/05-security-and-troubleshooting/01-hardening-and-security-policies/labs/win-lab-05-01-08-osconfig-drift-and-laps-rollout/README.md) (متوسط).

<a id="topic-6.1.g"></a>
### 6.1.g — تطبيق حل كلمات مرور المسؤول المحلي في Windows (Implement Windows Local Administrator Password Solution)

#### الشرح

لكل Windows Server حساب مسؤول محلي مدمج (RID 500). وفي مؤسسات كثيرة يُبنى كل Server من الصورة نفسها، فتكون كلمة مرور هذا الحساب واحدة على كل الـ Servers. والمهاجم الذي يسرق تجزئة هذه الكلمة من Server واحد يستطيع الدخول إلى كل الـ Servers الأخرى بتمرير التجزئة، وهذا من أسرع طرق التنقل الجانبي (Lateral movement). **Windows LAPS** يحل المشكلة بأن يجعل لكل جهاز كلمة مرور **فريدة وعشوائية ومتغيرة تلقائياً**، ويحفظها Backup في Active Directory أو في Microsoft Entra ID، فلا يقرؤها إلا من أُعطي الإذن.

**Windows LAPS مقابل LAPS القديم:** LAPS القديم (Microsoft LAPS) كان MSI Package تُثبت على كل جهاز وتستخدم السمة `ms-Mcs-AdmPwd` بنص واضح محمي بالأذونات فقط. أما **Windows LAPS** فمدمج في النظام منذ تحديث أبريل 2023 لـ Windows Server 2019 و2022، وفي Windows Server 2025 أصلاً، ويضيف: تشفير كلمة المرور في AD (يتطلب مستوى وظيفي للمجال 2016 فأعلى)، وسجلاً لكلمات المرور السابقة المشفرة، وحفظ كلمة مرور وضع إصلاح خدمات الدليل (DSRM) للـ Domain Controllers، وإجراءات بعد المصادقة، ووحدة PowerShell باسم `LAPS`. ويمكن تشغيله في وضع محاكاة LAPS القديم أثناء الترحيل، لكن لا يجوز أن يدير المنتجان الحساب نفسه في الوقت نفسه.

**خطوات النشر في AD:**

1. **توسيع المخطط** بالأمر `Update-LapsADSchema` (عضو Schema Admins) لإضافة السمات `msLAPS-Password` و`msLAPS-EncryptedPassword` و`msLAPS-EncryptedPasswordHistory` و`msLAPS-EncryptedDSRMPassword` و`msLAPS-EncryptedDSRMPasswordHistory` و`msLAPS-PasswordExpirationTime`، وفي نسخة 2025 أيضاً `msLAPS-CurrentPasswordVersion`.
2. **إذن الكتابة الذاتية** بالأمر `Set-LapsADComputerSelfPermission -Identity <OU>` حتى يستطيع كل كمبيوتر كتابة كلمته على كائنه.
3. **أذونات القراءة وإعادة التعيين** بالأمرين `Set-LapsADReadPasswordPermission` و`Set-LapsADResetPasswordPermission` لمجموعة الدعم المناسبة. ومع التشفير يقرر إعداد *Configure authorized password decryptors* من يستطيع فك التشفير (افتراضياً Domain Admins).
4. **الـ Group Policy** تحت *Computer Configuration > Administrative Templates > System > LAPS*.

**أهم إعدادات النهج:**

| الإعداد | المعنى والقيم |
|---|---|
| Configure password backup directory | Disabled (الافتراضي، أي لا نسخ) أو Active Directory أو Microsoft Entra ID؛ مكان واحد فقط لكل جهاز |
| Password Settings | التعقيد (افتراضياً الأحرف الكبيرة والصغيرة والأرقام والرموز)، والطول (افتراضياً 14)، والعمر (افتراضياً 30 يوماً) |
| Name of administrator account to manage | لإدارة حساب محلي مخصص بدلاً من الحساب المدمج |
| Enable password encryption | تشفير كلمة المرور في AD (يتطلب DFL 2016) |
| Configure authorized password decryptors | المجموعة التي تفك التشفير |
| Configure size of encrypted password history | عدد الكلمات السابقة المحفوظة (0 إلى 12) |
| Enable password backup for DSRM accounts | للـ Domain Controllers فقط |
| Post-authentication actions | بعد استخدام الكلمة ومرور Timeout (افتراضياً 24 ساعة): إعادة تعيين الكلمة، مع تسجيل الخروج أو إعادة التشغيل، وفي 2025 خيار إنهاء العمليات المتبقية |
| Do not allow password expiration time longer than required by policy | يمنع تمديد الصلاحية يدوياً أبعد من الـ Policy |

**جديد Windows Server 2025:** إدارة الحساب تلقائياً (Automatic account management) حيث ينشئ LAPS حساباً محلياً باسم تحدده أو باسم عشوائي ويمكنه تعطيله عند عدم الاستخدام؛ وعبارات المرور (Passphrases) من قائمة كلمات بدلاً من الأحرف العشوائية، وخيار «سهولة القراءة» الذي يستبعد الأحرف المتشابهة؛ و**كشف التراجع عن الصورة (Image rollback detection)**: إذا أُعيد الجهاز إلى نقطة استعادة قديمة فإن كلمة المرور المحلية لن تطابق ما في AD، فيقارن LAPS المعرف `msLAPS-CurrentPasswordVersion` ويغيّر الكلمة فوراً. وهذه الميزة تتطلب تشغيل `Update-LapsADSchema` بنسخته الحديثة؛ وإلا يسجل تحذيراً ويستمر في العمل. وفي OSConfig يوجد سيناريو `LAPS/WindowsServer/2025/MemberServer`.

**دورة المعالجة:** يعالج LAPS النهج في دورة خلفية خاصة به كل ساعة تقريباً، ويغير الكلمة عند انتهاء عمرها. ويمكن فرض المعالجة بالأمر `Invoke-LapsPolicyProcessing` وفرض تغيير الكلمة بـ `Reset-LapsPassword` محلياً أو بـ `Set-LapsADPasswordExpirationTime` من AD. والأحداث في سجل *Microsoft-Windows-LAPS/Operational*. وفي ADUC يظهر تبويب **LAPS** في خصائص الكمبيوتر لعرض الكلمة وموعد انتهائها.

```mermaid
sequenceDiagram
    participant S as "SRV01 (Windows LAPS)"
    participant DC as "وحدة تحكم AD"
    participant H as "عضو GG-Tier1-Helpdesk"
    S->>S: معالجة النهج كل ساعة: هل انتهت الكلمة؟
    S->>S: توليد كلمة عشوائية وتغيير الحساب المحلي
    S->>DC: كتابة msLAPS-EncryptedPassword وموعد الانتهاء
    H->>DC: Get-LapsADPassword SRV01 -AsPlainText
    DC-->>H: فك التشفير إذا كان من authorized decryptors
    H->>S: الدخول بالحساب المحلي
    S->>S: بعد المهلة: إعادة تعيين الكلمة وتسجيل الخروج
```

#### مثال عملي

نشر Windows LAPS مشفّر للـ Servers في الطبقة 1، مع مجموعة دعم تستطيع القراءة وفك التشفير.

```powershell
# مرة واحدة في الغابة (Schema Admins)
Update-LapsADSchema -Verbose

$ou = 'OU=Tier1,OU=Servers,DC=corp,DC=example,DC=com'
Set-LapsADComputerSelfPermission -Identity $ou
Set-LapsADReadPasswordPermission -Identity $ou -AllowedPrincipals 'CORP\GG-Tier1-Helpdesk'
Set-LapsADResetPasswordPermission -Identity $ou -AllowedPrincipals 'CORP\GG-Tier1-Helpdesk'
Find-LapsADExtendedRights -Identity $ou      # من يملك حق القراءة فعلاً
```

في GPO اسمه `SEC-LAPS-Tier1`: *Configure password backup directory* = Active Directory، و*Password Settings* = طول 20 وعمر 30 يوماً، و*Enable password encryption* = Enabled، و*Configure authorized password decryptors* = `CORP\GG-Tier1-Helpdesk`، و*Post-authentication actions* = إعادة التعيين وتسجيل الخروج بعد 8 ساعات. ثم على الـ Server ومن جهاز الدعم:

```powershell
Invoke-LapsPolicyProcessing                         # على SRV01
Get-LapsADPassword -Identity SRV01 -AsPlainText      # من جهاز الدعم بحساب عضو المجموعة
```

مخرجات تمثيلية:

```text
ComputerName        : SRV01
DistinguishedName   : CN=SRV01,OU=Tier1,OU=Servers,DC=corp,DC=example,DC=com
Account             : Administrator
Password            : CHANGE_ME_LAB_ONLY
PasswordUpdateTime  : 12/20/2026 09:14:03
ExpirationTimestamp : 1/19/2027 09:14:03
Source              : EncryptedPassword
DecryptionStatus    : Success
AuthorizedDecryptor : CORP\GG-Tier1-Helpdesk
```

(القيمة في حقل Password هنا عنصر نائب؛ في الواقع تظهر كلمة عشوائية من 20 حرفاً.)

#### الأخطاء الشائعة

- **نسيان إذن الكتابة الذاتية** فلا يستطيع الكمبيوتر حفظ كلمته، وتظهر أخطاء في سجل LAPS.
- **تفعيل التشفير في Domain بمستوى وظيفي أقل من 2016.**
- **منح إذن القراءة دون إضافة المجموعة إلى authorized decryptors:** المستخدم يرى أن الكلمة موجودة لكن `DecryptionStatus` تكون Unauthorized.
- **تشغيل LAPS القديم وWindows LAPS على الحساب نفسه** فيتنافسان على تغيير الكلمة.
- **منح Read All Properties أو Extended Rights على نطاق واسع** لمجموعات كثيرة، فيستطيع من لا يحتاج قراءة الكلمات.
- **إعادة الـ VM إلى نقطة استعادة قديمة** في إصدارات قبل 2025 دون فرض تغيير الكلمة، فلا تعمل الكلمة المحفوظة.

#### استكشاف الأعطال

1. `Get-LapsADPassword` لا يعيد شيئاً: راجع سجل *Microsoft-Windows-LAPS/Operational* على الـ Server، وتأكد من تطبيق النهج (`gpresult`)، ومن تنفيذ `Update-LapsADSchema` و`Set-LapsADComputerSelfPermission`.
2. استخدم `Get-LapsDiagnostics` لجمع تقرير تشخيصي كامل لدورة المعالجة.
3. `DecryptionStatus: Unauthorized`: أضف المجموعة إلى *authorized password decryptors* أو استخدم حساباً منها.
4. كلمة المرور لا تعمل بعد التراجع عن صورة: في 2025 تحقق من وجود سمة `msLAPS-CurrentPasswordVersion` (ترقية المخطط)، وفي ما قبلها افرض التغيير بالأمر `Reset-LapsPassword` بعد الدخول بحساب آخر.
5. `Find-LapsADExtendedRights` يكشف من يملك حق القراءة على كل OU.

#### نقاط مهمة للامتحان

- Windows LAPS مدمج في Windows Server 2019 (بعد تحديث أبريل 2023) و2022 و2025، ويحفظ في AD أو Entra ID (واحد منهما).
- الخطوات: `Update-LapsADSchema` ثم `Set-LapsADComputerSelfPermission` ثم أذونات القراءة ثم GPO تحت *System > LAPS*.
- التشفير وسجل الكلمات ونسخ DSRM تتطلب مستوى وظيفياً للمجال 2016.
- الافتراضي: 14 حرفاً و30 يوماً ومجلد النسخ Disabled.
- 2025: إدارة الحساب التلقائية، وعبارات المرور، وكشف التراجع عن الصورة (`msLAPS-CurrentPasswordVersion`)، وإجراء إنهاء العمليات.
- `Get-LapsADPassword -AsPlainText` للقراءة، و`Reset-LapsPassword` و`Invoke-LapsPolicyProcessing` على الجهاز.

#### أسئلة مراجعة

1. مهاجم سرق تجزئة المسؤول المحلي من Web Server واستخدمها على Database Server بنجاح. أي ميزة تمنع ذلك؟
   <details><summary>الإجابة</summary>Windows LAPS، لأنه يجعل كلمة المسؤول المحلي فريدة وعشوائية لكل Server، فلا تصلح تجزئة Server لـ Server آخر.</details>
2. عضو الدعم يرى كلمة مرور Server في AD لكنها تظهر «Unauthorized». ما السبب؟
   <details><summary>الإجابة</summary>التشفير مفعّل ومجموعته ليست في إعداد *Configure authorized password decryptors*؛ إذن القراءة وحده لا يكفي لفك التشفير.</details>
3. تريد أن تتغير الكلمة تلقائياً بعد كل استخدام لها. أي إعداد؟
   <details><summary>الإجابة</summary>*Post-authentication actions*: بعد Timeout محدد من أول دخول بالحساب المُدار يعيد LAPS تعيين الكلمة مع تسجيل الخروج أو إعادة التشغيل (أو إنهاء العمليات في 2025).</details>
4. مجالك بمستوى وظيفي 2012 R2. أي ميزات Windows LAPS لن تتوفر؟
   <details><summary>الإجابة</summary>تشفير الكلمة في AD، وسجل الكلمات المشفرة، ونسخ كلمة DSRM، لأنها تتطلب مستوى وظيفياً 2016؛ تبقى الكلمة محفوظة بنص محمي بالأذونات فقط.</details>
5. أعدت جهازاً افتراضياً يعمل بـ Windows Server 2025 إلى نقطة استعادة عمرها شهر. كيف يتصرف LAPS؟
   <details><summary>الإجابة</summary>إذا كان المخطط محدثاً بسمة `msLAPS-CurrentPasswordVersion` يكتشف أن المعرف المحلي لا يطابق ما في AD فيغير الكلمة فوراً ويحفظها، فتبقى الكلمة في AD صالحة.</details>
6. ما الأمر الذي يفرض تغيير كلمة الجهاز الحالي فوراً وهو مسجل عليه؟
   <details><summary>الإجابة</summary>`Reset-LapsPassword`؛ أما من AD فيُضبط موعد الانتهاء بـ `Set-LapsADPasswordExpirationTime` فيغيرها الجهاز في دورته التالية.</details>

#### اللابات وبنك الأسئلة

- [Lab 05-01: خط الأساس الأمني وتقوية SMB وWindows LAPS وتدقيق المسؤولين المحليين](../../../windows-server/05-security-and-troubleshooting/01-hardening-and-security-policies/labs/win-lab-05-01-baseline-hardening-and-laps/README.md) — المستوى الأساسي.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/az-802/6.1.g.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).
- [الوحدة 05-01: التقوية وSecurity Policies](../../../windows-server/05-security-and-troubleshooting/01-hardening-and-security-policies/README.md)، القسم 3 للشرح بالإنجليزية.
- أقسام مرتبطة: [1.1.d أمان الحسابات على RODC](01-ad-ds.md#topic-1.1.d)، و[6.1.f OSConfig](#topic-6.1.f)، و[6.2.g المجموعات الإدارية المدمجة](#topic-6.2.g).
- Labs إضافية لهذا الموضوع: [WIN 05-01-08](../../../windows-server/05-security-and-troubleshooting/01-hardening-and-security-policies/labs/win-lab-05-01-08-osconfig-drift-and-laps-rollout/README.md) (متوسط)، [WIN 05-01-10](../../../windows-server/05-security-and-troubleshooting/01-hardening-and-security-policies/labs/win-lab-05-01-10-dc-hardening-audit-hunt/README.md) (متقدم).

<a id="topic-6.1.h"></a>
### 6.1.h — إعداد Defender for Servers وإدارته (Configure and manage Defender for Servers)

#### الشرح

**Microsoft Defender for Servers** خطة مدفوعة داخل **Microsoft Defender for Cloud**، تحمي أنظمة تشغيل الـ Servers (Windows وLinux) سواء كانت VMs في Azure أو في AWS وGCP أو Servers محلية. وما يجمع هذه البيئات أن الـ Server غير الموجود في Azure يُربط أولاً بـ **Azure Arc** فيصبح مورداً في Azure يمكن تطبيق الخطة عليه ([2.2.a](02-hybrid-workloads.md#topic-2.2.a)). ومن دون Arc يمكن ربط الـ Server المحلي بـ Defender for Endpoint مباشرة، لكن عندها لا تتوفر إلا ميزات الخطة الأولى.

**ما تقدمه الخطة:** الكشف والاستجابة على الأجهزة (EDR) عبر **Microsoft Defender for Endpoint** المضمّن في الخطة، والحماية من الجيل التالي (مكافحة الفيروسات)، وقواعد تقليل سطح الهجوم، وجرد البرامج وتقييم الثغرات، وتقييم الامتثال التنظيمي، وتوصيات لتحسين وضع الأمان، وتنبيهات تهديدات تعتمد على التحليلات وذكاء التهديدات.

**الخطتان:**

| الميزة | Plan 1 | Plan 2 |
|---|---|---|
| Defender for Endpoint (EDR ومكافحة الفيروسات وASR) والربط التلقائي | نعم | نعم |
| جرد البرامج وتقييم الثغرات بالـ Agent | نعم | نعم |
| تقييم الامتثال التنظيمي | نعم | نعم |
| فحص بلا Agent (Agentless) للثغرات والـ Malware والأسرار | — | نعم |
| ميزات Defender Vulnerability Management المتقدمة | — | نعم |
| مراقبة سلامة الملفات (FIM) | — | نعم |
| الوصول في الوقت المحدد للـ VMs (JIT VM access) | — | نعم (Azure وAWS) |
| تقييم أخطاء إعداد نظام التشغيل مقابل خط أساس Microsoft Cloud Security Benchmark | — | نعم (يتطلب امتداد Machine Configuration) |
| تنبيهات DNS والطبقة الشبكية في Azure، وخريطة الشبكة | — | نعم |
| تقييم تحديثات النظام (OS system updates) للـ Servers المربوطة بـ Arc | — | نعم |
| 500 ميغابايت يومياً من استيعاب البيانات المجاني لأنواع محددة في Log Analytics | — | نعم |

**نطاق التفعيل:** يُوصى بتفعيل الخطة على مستوى **الـ Subscription** فتشمل كل Server يُضاف لاحقاً. ويمكن تفعيل Plan 1 أو تعطيله لمورد واحد، أما Plan 2 فلا يُفعّل لمورد واحد، لكن يمكن تعطيله لمورد. وعند تفعيل الخطة تبدأ فترة تجربة 30 يوماً لا يمكن إيقافها أو تمديدها. والتسعير لكل Server بالساعة، فراجع صفحة التسعير بدلاً من حفظ أرقام.

**ربط Defender for Endpoint تلقائياً:** عند تفعيل الخطة مع إعداد *Endpoint protection* يوزّع Defender for Cloud امتداد Defender for Endpoint على الـ Servers المدعومة (Azure VMs وArc-enabled servers) ويربطها بالـ Tenant. وعلى Windows Server 2019 و2022 و2025 يكون المستشعر (خدمة `Sense`) مدمجاً في النظام ويحتاج إلى الربط فقط، بينما يستخدم 2012 R2 و2016 الـ Package الموحدة. ولم تعد الخطة تعتمد على Agent Log Analytics (MMA) أو Azure Monitor Agent لمعظم ميزاتها؛ الفحص بلا Agent وDefender for Endpoint يقومان بالعمل.

**أين تُدار:** في الـ Azure portal: *Microsoft Defender for Cloud > Environment settings > <الاشتراك> > Defender plans > Servers* لتشغيل الخطة واختيار Plan 1 أو Plan 2، ورابط *Settings* بجانب خطة Servers لمكونات الخطة (Endpoint protection والفحص بلا Agent وتقييم الثغرات وFIM). والتنبيهات والتوصيات في صفحات *Recommendations* و*Security alerts* و*Inventory*، والتحقيق العميق في الـ Microsoft Defender portal. وتظهر الخطة أيضاً في Windows Admin Center للـ Servers المتصلة بـ Arc.

```mermaid
flowchart LR
    ONP["خادم محلي SRV01"] -->|"وكيل Azure Connected Machine"| ARC["مورد Azure Arc"]
    AVM["جهاز Azure VM"] --> SUB["اشتراك Azure"]
    ARC --> SUB
    SUB --> DFC["Defender for Cloud<br/>Defender for Servers P1/P2"]
    DFC -->|"توزيع امتداد MDE"| MDE["Defender for Endpoint<br/>EDR ومكافحة الفيروسات"]
    DFC --> REC["توصيات وتنبيهات<br/>وتقييم الثغرات"]
    MDE --> XDR["بوابة Microsoft Defender"]
```

#### مثال عملي

ثلاثة Servers محلية مربوطة بـ Azure Arc في الـ Resource Group `rg-hybrid-servers`. المطلوب تفعيل Plan 2 على الـ Subscription والتحقق من ربط Defender for Endpoint.

```powershell
# Az PowerShell (وحدة Az.Security). اسم التسعير للخوادم هو VirtualMachines
Connect-AzAccount
Set-AzContext -Subscription 'Contoso-Hybrid'
Set-AzSecurityPricing -Name 'VirtualMachines' -PricingTier 'Standard' -SubPlan 'P2'
Get-AzSecurityPricing -Name 'VirtualMachines' | Select-Object Name, PricingTier, SubPlan
```

أو بـ Azure CLI:

```bash
az security pricing create --name VirtualMachines --tier standard --subplan P2
az security pricing show --name VirtualMachines --query "{tier:pricingTier, plan:subPlan}"
```

مخرجات تمثيلية:

```text
Name            PricingTier SubPlan
----            ----------- -------
VirtualMachines Standard    P2
```

ثم على أحد الـ Servers بعد فترة التوزيع:

```powershell
Get-Service -Name Sense | Select-Object Name, Status, StartType
Get-MpComputerStatus | Select-Object AMRunningMode, RealTimeProtectionEnabled, AntivirusSignatureLastUpdated
```

مخرجات تمثيلية:

```text
Name  Status  StartType
----  ------  ---------
Sense Running Automatic

AMRunningMode RealTimeProtectionEnabled AntivirusSignatureLastUpdated
------------- ------------------------- -----------------------------
Normal        True                      12/22/2026 06:10:44
```

وفي الـ Azure portal: *Defender for Cloud > Inventory* يظهر الـ Server بالخطة Defender for Servers P2، وصفحة *Recommendations* تعرض توصيات مثل تحديثات النظام المفقودة ونتائج تقييم الثغرات.

#### الأخطاء الشائعة

- **ربط الـ Servers المحلية بـ Defender for Endpoint مباشرة دون Arc ثم توقع ميزات Plan 2** مثل الفحص بلا Agent وتقييم خط الأساس؛ Arc شرط للوظائف الكاملة.
- **محاولة تفعيل Plan 2 لـ Server واحد:** غير مدعوم على مستوى المورد؛ يُفعّل على الـ Subscription ويُعطّل لمورد عند الحاجة.
- **الظن أن الخطة تحتاج Log Analytics agent:** لم تعد معظم الميزات تعتمد عليه.
- **وجود برنامج مكافحة فيروسات آخر** يجعل Defender Antivirus في الوضع السلبي؛ هذا مقبول لكن يجب فهم أن الحماية الفورية تأتي من المنتج الآخر.
- **حظر عناوين Defender for Endpoint في الـ Proxy الشبكي** فيبقى الـ Server غير مربوط.

#### استكشاف الأعطال

1. الـ Server لا يظهر في Defender for Cloud: تحقق من حالة الـ Arc Agent بالأمر `azcmagent show` وأنه *Connected*.
2. امتداد Defender for Endpoint فشل: في الـ Azure portal افتح المورد > *Extensions* واقرأ رسالة الامتداد (`MDE.Windows`)، وتحقق من الاتصال بعناوين Defender.
3. خدمة `Sense` متوقفة أو غير موجودة: على 2012 R2 و2016 يلزم الـ Package الموحدة، وعلى الأحدث تحقق من نجاح الربط في سجل *Microsoft-Windows-SENSE/Operational*.
4. الخطة لا تُطبق على Server: افحص هل عُطّلت على مستوى المورد، وهل الـ Subscription الصحيح هو الذي فُعّلت فيه.
5. لا تظهر نتائج تقييم إعدادات النظام: تأكد من Plan 2 ومن تثبيت امتداد Azure Machine Configuration.

#### نقاط مهمة للامتحان

- Defender for Servers خطة في Defender for Cloud بخطتين؛ كلاهما يتضمن Defender for Endpoint.
- الـ Servers المحلية وAWS وGCP تُربط عبر Azure Arc للحصول على الوظائف الكاملة؛ الربط المباشر بـ MDE يعطي ميزات Plan 1 فقط.
- Plan 2 يضيف الفحص بلا Agent، وFIM، وJIT VM access، وتقييم خط أساس النظام، و500 ميغابايت استيعاباً مجانياً.
- يُفعّل على مستوى الـ Subscription من *Environment settings > Defender plans*؛ Plan 1 فقط يُفعّل لمورد واحد.
- تجربة مجانية 30 يوماً تبدأ عند التفعيل.

#### أسئلة مراجعة

1. تريد مراقبة سلامة الملفات (FIM) على File Servers محلية. ما المتطلبات؟
   <details><summary>الإجابة</summary>ربط الـ Servers بـ Azure Arc، وتفعيل Defender for Servers Plan 2 على الـ Subscription، ثم إعداد FIM لأنه ميزة في Plan 2 فقط.</details>
2. يريد مدير تفعيل Plan 2 على جهازي Server فقط من مئة في الـ Subscription. هل يمكن ذلك؟
   <details><summary>الإجابة</summary>لا يمكن تفعيل Plan 2 لمورد واحد؛ يُفعّل على الـ Subscription كله ثم يمكن تعطيله لموارد بعينها، أو تُنقل الـ Servers إلى Subscription منفصل. أما Plan 1 فيمكن تفعيله لكل مورد.</details>
3. ربط فريق Servers محلية بـ Defender for Endpoint بالـ Package مباشرة. ما الذي يفقدونه؟
   <details><summary>الإجابة</summary>يحصلون على ميزات Plan 1 فقط، ويفقدون ميزات مثل الفحص بلا Agent وتقييم خط أساس النظام التي تعتمد على كون الـ Server مورداً في Azure عبر Arc.</details>
4. ما الخدمة التي تتحقق منها على Windows Server 2022 لمعرفة أن مستشعر Defender for Endpoint يعمل؟
   <details><summary>الإجابة</summary>خدمة `Sense` (Windows Defender Advanced Threat Protection Service)، ويُراجع سجل *Microsoft-Windows-SENSE/Operational* لحالة الربط.</details>
5. أين تختار بين Plan 1 وPlan 2 في الـ Gateway؟
   <details><summary>الإجابة</summary>*Microsoft Defender for Cloud > Environment settings > <الاشتراك> > Defender plans*، ثم تشغيل Servers واختيار الخطة من إعداداتها.</details>

#### اللابات وبنك الأسئلة

- لا يوجد في المستودع بعد Lab مخصص لـ Defender for Servers؛ أقرب مادة هي [الوحدة 05-01: التقوية وSecurity Policies](../../../windows-server/05-security-and-troubleshooting/01-hardening-and-security-policies/README.md) و[Lab 05-01-03: انحراف خط الأساس وOSConfig](../../../windows-server/05-security-and-troubleshooting/01-hardening-and-security-policies/labs/win-lab-05-01-03-baseline-drift-and-exploit-protection/README.md) — المستوى المتقدم.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/az-802/6.1.h.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).
- أقسام مرتبطة: [2.2.a الـ Servers في Azure Arc](02-hybrid-workloads.md#topic-2.2.a)، و[2.2.c امتدادات الـ VMs](02-hybrid-workloads.md#topic-2.2.c)، و[2.2.d Azure Update Manager](02-hybrid-workloads.md#topic-2.2.d).
- Labs إضافية لهذا الموضوع: [WIN 06-06-01](../../../windows-server/06-hybrid-and-azure/06-hybrid-security-and-monitoring/labs/win-lab-06-06-01-defender-for-servers-and-password-protection/README.md) (أساسي)، [WIN 06-06-03](../../../windows-server/06-hybrid-and-azure/06-hybrid-security-and-monitoring/labs/win-lab-06-06-03-hybrid-security-rollout-tickets/README.md) (متوسط)، [WIN 06-06-05](../../../windows-server/06-hybrid-and-azure/06-hybrid-security-and-monitoring/labs/win-lab-06-06-05-hybrid-security-fault-hunt/README.md) (متقدم).

<a id="topic-6.1.i"></a>
### 6.1.i — إدارة جدار Windows الناري بما فيه قواعد أمان الاتصال (Manage Windows Firewall, including connection security rules)

#### الشرح

**جدار Windows Defender الناري مع الأمان المتقدم (Windows Defender Firewall with Advanced Security)** Firewall يعمل على كل Server ويتتبع حالة الاتصالات (Stateful)، ويجمع في واجهة واحدة شيئين: **قواعد الجدار (Firewall rules)** التي تقرر أي حركة تُسمح أو تُمنع، و**قواعد أمان الاتصال (Connection security rules)** التي تقرر متى يجب أن تكون الحركة مصادقة ومشفرة بـ IPsec.

**ملفات التعريف (Profiles):** يحدد Windows لكل بطاقة شبكة ملف تعريف بخدمة إدراك موقع الشبكة (NLA): **Domain** إذا استطاع الوصول إلى Domain Controller في الـ Domain الخاص به والمصادقة عليه، و**Private** لشبكة يثق بها المسؤول، و**Public** لكل ما عدا ذلك (وهو الأكثر تشدداً). الافتراضي لكل ملف: الوارد ممنوع إلا ما تسمح به قاعدة، والخارج مسموح. ومن أشهر أعطال الـ Servers أن يصبح ملف التعريف Public لأن NLA لم يجد الـ Domain Controller عند الإقلاع، فتتوقف قواعد مكتوبة لملف Domain فقط.

**ترتيب تقييم القواعد:** لا يعتمد على ترتيب الإنشاء بل على نوع القاعدة: (1) قواعد السماح الموثقة التي تتجاوز المنع (*Allow if secure* مع *Override block rules*)، ثم (2) قواعد المنع، ثم (3) قواعد السماح، ثم (4) السلوك الافتراضي للملف. لذلك **المنع يغلب السماح** دائماً إلا في الحالة الأولى.

**مكونات القاعدة:** البرنامج أو الخدمة، والبروتوكول والـ Ports، والعناوين المحلية والبعيدة (Scope)، وملف التعريف، ونوع الـ Interface، والمستخدمون أو الأجهزة المصرّح لها (مع IPsec)، والإجراء: *Allow*، أو *Allow the connection if it is secure* (يتطلب مصادقة IPsec وربما تشفيراً)، أو *Block*.

**قواعد أمان الاتصال:** لا تسمح ولا تمنع بذاتها، بل تطلب أو تفرض IPsec بين أجهزة. أنواعها: **Isolation** (عزل الـ Domain: لا يقبل الـ Server إلا أجهزة تصادق بعضوية الـ Domain)، و**Authentication exemption** (استثناء أجهزة لا تدعم IPsec مثل DHCP وDNS والـ Gateways)، و**Server-to-server** (بين مجموعتي عناوين محددتين)، و**Tunnel** (Tunnel بين بوابتين)، و**Custom**. ولكل قاعدة متطلب مصادقة: *Request inbound and outbound* (يحاول ويقبل بدونها، مناسب للتجربة)، أو *Require inbound and request outbound*، أو *Require inbound and outbound*، أو *Do not authenticate*. وطرق المصادقة: Kerberos V5 للكمبيوتر (وللمستخدم كمصادقة ثانية)، أو شهادة كمبيوتر من CA، أو NTLMv2، أو المفتاح المشترك مسبقاً (Preshared key) الذي لا يُوصى به إلا للاختبار. وإعدادات التشفير وتبادل المفاتيح في *IPsec Settings* (الوضع الرئيسي Main mode لتبادل المفاتيح، والوضع السريع Quick mode لحماية البيانات بـ ESP أو AH).

**ربط النوعين:** النمط الشائع هو قاعدة أمان اتصال تطلب المصادقة، ثم قاعدة جدار واردة بإجراء *Allow the connection if it is secure* مع تحديد *Authorized computers* أو *Authorized users*، فلا يصل إلى الـ SQL Port مثلاً إلا أجهزة مجموعة الـ Application Servers بعد مصادقتها بـ Kerberos.

**الإدارة:** وحدة `wf.msc`، وPowerShell (`NetSecurity`: `New-NetFirewallRule` و`Set-NetFirewallProfile` و`New-NetIPsecRule` و`Get-NetIPsecMainModeSA` و`Get-NetIPsecQuickModeSA`)، والأمر القديم `netsh advfirewall`، والـ Group Policy تحت *Computer Configuration > Policies > Windows Settings > Security Settings > Windows Defender Firewall with Advanced Security*. وفي GPO يقرر إعداد *Rule merging* هل تُدمج القواعد المحلية مع قواعد النهج؛ ضبطه على *No* يجعل النهج المصدر الوحيد. ويمكن كتابة القواعد في GPO مباشرة من PowerShell بالمعامل `-PolicyStore 'corp.example.com\<GPO>'`.

**التسجيل:** لكل ملف تعريف ملف سجل، المسار الافتراضي `%SystemRoot%\System32\LogFiles\Firewall\pfirewall.log` بحجم افتراضي 4096 كيلوبايت، وتسجيل الـ Packets المرفوضة والاتصالات الناجحة معطّل افتراضياً. ويمكن تدقيق قرارات منصة التصفية (WFP) بأحداث الأمان: 5156 (اتصال مسموح) و5157 (اتصال محجوب) بتفعيل الفئة الفرعية *Filtering Platform Connection*، و5152 (Packet مُسقطة) بتفعيل *Filtering Platform Packet Drop*.

```mermaid
flowchart TD
    P["حزمة واردة إلى SQL01:1433"] --> CSR{"قاعدة أمان اتصال<br/>Require inbound"}
    CSR -->|"لا مصادقة IPsec"| DROP["تُسقط"]
    CSR -->|"مصادقة Kerberos ناجحة"| R1{"قاعدة Allow if secure<br/>Authorized computers = GG-AppServers"}
    R1 -->|"الجهاز ليس في المجموعة"| BLK{"قاعدة Block مطابقة؟"}
    R1 -->|"الجهاز في المجموعة"| OK["يُسمح"]
    BLK -->|"لا"| DEF["السلوك الافتراضي للملف: منع"]
```

#### مثال عملي

Database Server `SQL01` (`10.10.20.15`). المطلوب: السماح بالـ Port TCP 1433 فقط للـ Application Servers المصادَق عليها بـ IPsec، والسماح بإدارة WinRM من شبكة أجهزة الإدارة `10.10.99.0/27` فقط، وتسجيل الـ Packets المرفوضة. نبدأ بطلب المصادقة ثم نشددها بعد التحقق.

```powershell
$gpo = 'corp.example.com\SEC-Firewall-SQL'
New-GPO -Name 'SEC-Firewall-SQL' | New-GPLink -Target 'OU=SQL,OU=Tier1,OU=Servers,DC=corp,DC=example,DC=com'

# ملفات التعريف: تشغيل الجدار ومنع الوارد افتراضياً وتسجيل المرفوض
Set-NetFirewallProfile -PolicyStore $gpo -Profile Domain,Private,Public -Enabled True `
    -DefaultInboundAction Block -DefaultOutboundAction Allow -LogBlocked True -LogMaxSizeKilobytes 16384

# قاعدة أمان اتصال: طلب المصادقة أولاً (Request) بكيربيروس الكمبيوتر
New-NetIPsecRule -PolicyStore $gpo -DisplayName 'CSR - App to SQL' `
    -InboundSecurity Request -OutboundSecurity Request `
    -LocalAddress 10.10.20.15 -RemoteAddress 10.10.30.0/24

# قاعدة جدار: السماح بـ 1433 فقط إذا كان الاتصال مصادقاً ومن أجهزة مجموعة خوادم التطبيقات
$sddl = 'D:(A;;CC;;;S-1-5-21-1111111111-2222222222-3333333333-4101)'   # SID المجموعة GG-AppServers (مثال)
New-NetFirewallRule -PolicyStore $gpo -DisplayName 'SQL 1433 from App servers (secure)' `
    -Direction Inbound -Protocol TCP -LocalPort 1433 -Profile Domain `
    -Authentication Required -RemoteMachine $sddl -Action Allow

# إدارة WinRM من شبكة الإدارة فقط
New-NetFirewallRule -PolicyStore $gpo -DisplayName 'WinRM from PAW subnet' `
    -Direction Inbound -Protocol TCP -LocalPort 5985,5986 -RemoteAddress 10.10.99.0/27 -Action Allow
```

بعد `gpupdate /force` على `SQL01` وعلى Application Server، ثم اتصال تجريبي:

```powershell
Get-NetConnectionProfile | Select-Object InterfaceAlias, NetworkCategory
Get-NetIPsecMainModeSA  | Select-Object LocalEndpoint, RemoteEndpoint
Get-NetIPsecQuickModeSA | Select-Object LocalEndpoint, RemoteEndpoint, LocalPort
```

مخرجات تمثيلية:

```text
InterfaceAlias NetworkCategory
-------------- ---------------
Ethernet       DomainAuthenticated

LocalEndpoint RemoteEndpoint
------------- --------------
10.10.20.15   10.10.30.21

LocalEndpoint RemoteEndpoint LocalPort
------------- -------------- ---------
10.10.20.15   10.10.30.21    1433
```

وجود ارتباطات الأمان (SA) في الوضعين يؤكد أن IPsec يعمل؛ عندها نغير القاعدة إلى `-InboundSecurity Require` لفرض المصادقة.

#### الأخطاء الشائعة

- **كتابة القواعد لملف Domain فقط** بينما يتحول الـ Server إلى Public بعد إقلاع لم يجد فيه الـ Domain Controller.
- **ظن أن قاعدة السماح الأحدث تتغلب على المنع:** المنع يغلب السماح دائماً إلا مع *Override block rules*.
- **البدء بـ *Require inbound and outbound*** فينقطع كل ما لا يدعم IPsec، بما فيه DNS وDHCP والـ Domain Controllers إن لم تُستثنَ.
- **إطفاء الـ Firewall لحل مشكلة اتصال** بدلاً من كتابة قاعدة؛ وإطفاء خدمة الجدار (`mpssvc`) يكسر أيضاً IPsec وميزات أخرى.
- **ضبط *Rule merging* = No** دون نقل القواعد المحلية اللازمة إلى النهج، فتتوقف تطبيقات أضافت قواعدها محلياً.
- **استخدام المفتاح المشترك مسبقاً في الإنتاج.**

#### استكشاف الأعطال

1. `Get-NetConnectionProfile` لمعرفة ملف التعريف الفعلي؛ إذا لم يكن DomainAuthenticated فتحقق من DNS والوصول إلى DC، وأعد تشغيل خدمة NLA إذا لزم.
2. `Get-NetFirewallRule -PolicyStore ActiveStore` يعرض القواعد الفعلية بعد دمج المحلي والنهج، ومعه `Get-NetFirewallPortFilter` و`Get-NetFirewallAddressFilter` لتفاصيل الـ Ports والعناوين.
3. فعّل `-LogBlocked True` واقرأ `pfirewall.log` لترى الـ Port والعنوان المرفوضين، أو فعّل تدقيق *Filtering Platform Packet Drop* و*Filtering Platform Connection* وراجع الأحداث 5152 و5157.
4. مشكلات IPsec: `Get-NetIPsecMainModeSA` فارغ يعني فشل المصادقة في الوضع الرئيسي (Kerberos أو الشهادات)؛ وجود Main mode دون Quick mode يشير إلى عدم تطابق إعدادات حماية البيانات. وراجع أحداث *Audit IPsec Main Mode* في سجل الأمان.
5. `Test-NetConnection -ComputerName SQL01 -Port 1433` من المصدر لتأكيد الوصول بعد كل تغيير.

#### نقاط مهمة للامتحان

- ثلاثة ملفات تعريف (Domain وPrivate وPublic)، وتحديدها بواسطة NLA؛ الافتراضي منع الوارد والسماح بالخارج.
- ترتيب التقييم: Allow-if-secure مع Override block، ثم Block، ثم Allow، ثم الافتراضي.
- أنواع قواعد أمان الاتصال: Isolation وAuthentication exemption وServer-to-server وTunnel وCustom؛ ابدأ بـ Request ثم Require.
- *Allow the connection if it is secure* تربط قاعدة الجدار بـ IPsec وتسمح بتحديد الأجهزة والمستخدمين المصرّح لهم.
- السجل الافتراضي `pfirewall.log` بحجم 4096 KB والتسجيل معطّل افتراضياً؛ و`-PolicyStore` يكتب القواعد في GPO مباشرة.

#### أسئلة مراجعة

1. بعد انقطاع كهرباء، أقلع Server قبل الـ Domain Controllers، فتوقف الوصول إلى تطبيقه رغم سلامة القواعد. ما السبب المرجح وما الحل؟
   <details><summary>الإجابة</summary>NLA لم يجد الـ Domain Controller فصنّف الشبكة Public، بينما القاعدة مكتوبة لملف Domain فقط. الحل التحقق بـ `Get-NetConnectionProfile` وإعادة تقييم الملف بعد توفر DC، وتصميم القواعد الحرجة بحيث تشمل الملفات المناسبة أو ضمان ترتيب الإقلاع.</details>
2. لديك قاعدة Block لنطاق `10.10.30.0/24` وقاعدة Allow أحدث للعنوان `10.10.30.21`. هل يصل الجهاز؟
   <details><summary>الإجابة</summary>لا، لأن قواعد المنع تُقيّم قبل قواعد السماح بغض النظر عن ترتيب الإنشاء. الاستثناء الوحيد قاعدة *Allow if secure* مع *Override block rules* وتتطلب IPsec.</details>
3. تريد ألا يصل إلى SQL Port إلا أجهزة مجموعة محددة، حتى لو كانت في الـ Subnet نفسه مع أجهزة أخرى. كيف؟
   <details><summary>الإجابة</summary>قاعدة أمان اتصال تطلب مصادقة Kerberos للكمبيوتر، وقاعدة جدار واردة بإجراء *Allow the connection if it is secure* مع *Authorized computers* = مجموعة الأجهزة؛ فالقرار مبني على هوية الجهاز لا على عنوانه.</details>
4. لماذا يُنصح بالبدء بمتطلب *Request inbound and outbound* في عزل الـ Domain؟
   <details><summary>الإجابة</summary>لأنه يحاول IPsec ويقبل الاتصال بدونه، فتتحقق من نجاح المصادقة (ارتباطات SA) دون قطع الأجهزة التي لم تستقبل النهج أو لا تدعم IPsec، ثم تنتقل إلى Require.</details>
5. كيف تعرف أن ارتباط IPsec قام فعلاً بين جهازي Server؟
   <details><summary>الإجابة</summary>بالأمرين `Get-NetIPsecMainModeSA` و`Get-NetIPsecQuickModeSA` (أو *Monitoring > Security Associations* في `wf.msc`)؛ وجود ارتباطات في الوضعين يعني نجاح المصادقة وحماية البيانات.</details>
6. ما أثر ضبط *Apply local firewall rules* (Rule merging) على *No* في GPO؟
   <details><summary>الإجابة</summary>تُتجاهل القواعد التي يضيفها المسؤولون المحليون أو برامج التثبيت، وتبقى قواعد النهج وحدها فعالة؛ وهذا يمنع الانحراف لكنه يتطلب نقل كل قاعدة لازمة إلى النهج.</details>

#### اللابات وبنك الأسئلة

- [Lab 03-04: خط أساس الـ Firewall بـ GPO والوصول المؤمَّن بـ IPsec والتسجيل](../../../windows-server/03-network-services/04-windows-firewall/labs/win-lab-03-04-firewall-gpo-ipsec/README.md) — المستوى الأساسي.
- [Lab 03-04-02: Firewall Policy حسب الدور بـ GPO: قواعد الطبقات والـ Management Interface وتصفية الخارج والتسجيل](../../../windows-server/03-network-services/04-windows-firewall/labs/win-lab-03-04-02-role-based-firewall-policy/README.md) — المستوى المتوسط.
- [Lab 03-04-03: البحث عن أعطال الـ Firewall: ملفات التعريف ونطاق القواعد وأسبقية المنع وIPsec](../../../windows-server/03-network-services/04-windows-firewall/labs/win-lab-03-04-03-firewall-outage-hunt/README.md) — المستوى المتقدم.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/az-802/6.1.i.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).
- [الوحدة 03-04: جدار Windows الناري](../../../windows-server/03-network-services/04-windows-firewall/README.md) للشرح بالإنجليزية.
- أقسام مرتبطة: [6.1.e أمان النظام بالـ Group Policy](#topic-6.1.e)، و[2.1.b الإدارة عن بعد بـ PowerShell](02-hybrid-workloads.md#topic-2.1.b).

<a id="topic-6.2.a"></a>
### 6.2.a — إعداد سياسات كلمات المرور (Configure password policies)

#### الشرح

الـ Password Policy في AD DS تحدد قواعد إنشاء كلمة المرور وعمرها وما يحدث عند تكرار المحاولات الخاطئة. وفي الـ Domain مصدران لهذه الـ Policy: **الـ Policy الافتراضية للـ Domain** من الـ Group Policy، و**الـ Fine-Grained Password Policies**.

**1) الـ Policy الخاصة بالـ Domain من GPO:** تُضبط تحت *Computer Configuration > Policies > Windows Settings > Security Settings > Account Policies*، وفيها ثلاث عقد: *Password Policy* و*Account Lockout Policy* و*Kerberos Policy*. والقاعدة الحاسمة: **لا يقرأ الـ Domain Controller الـ Account Policies لمستخدمي الـ Domain إلا من كائن GPO مرتبط بجذر الـ Domain**؛ والفائز بينها حسب ترتيب الـ Links هو الـ Policy الوحيدة للـ Domain كله، وعادة يكون Default Domain Policy. أما ربطها بـ OU فيؤثر في الحسابات المحلية على الأجهزة الموجودة فيها فقط.

| الإعداد | القيمة الافتراضية في Default Domain Policy | ملاحظة |
|---|---|---|
| Enforce password history | 24 كلمة | يمنع إعادة استخدام كلمات قديمة |
| Maximum password age | 42 يوماً | 0 يعني لا تنتهي |
| Minimum password age | يوم واحد | يمنع تدوير الكلمات سريعاً للعودة إلى القديمة |
| Minimum password length | 7 أحرف | الحد الأعلى التقليدي 14، ويمكن رفعه حتى 128 في الإصدارات الحديثة بتفعيل *Relax minimum password length limits* (في الـ Domain يجب أن تدعمه كل الـ Domain Controllers قبل تفعيله) |
| Password must meet complexity requirements | مفعّل | ثلاث فئات من أربع (كبيرة، صغيرة، أرقام، رموز)، وألا تحتوي اسم الحساب أو أجزاء من الاسم الكامل |
| Store passwords using reversible encryption | معطّل | لا تفعّله إلا لبروتوكول قديم يتطلبه |
| Account lockout threshold | 0 (لا قفل) | عند ضبطه يقترح المحرر قيم المدة وإعادة العداد |
| Account lockout duration / Reset account lockout counter after | غير محدد حتى يُضبط الحد | يجب أن تكون مدة إعادة العداد أقل من مدة القفل أو مساوية لها |

وفي *Kerberos Policy* القيم الافتراضية: عمر تذكرة المستخدم 10 ساعات، وتجديدها حتى 7 أيام، وعمر تذكرة الخدمة 600 دقيقة، والحد الأقصى لفارق الساعة 5 دقائق.

**2) الـ Fine-Grained Password Policies (PSO):** منذ مستوى المجال 2008 يمكن إنشاء كائنات إعدادات كلمة مرور (Password Settings Objects) من الصنف `msDS-PasswordSettings` داخل `CN=Password Settings Container,CN=System`، تحمل الإعدادات نفسها تقريباً (كلمات المرور والقفل) وتُطبق على **مستخدمين** أو **مجموعات أمان عامة (Global security groups)** فقط، لا على الـ OUs. ولتطبيقها على OU نستخدم «مجموعة ظل» (Shadow group) يُحدّث أعضاؤها بـ Script.

**الأسبقية عند تعدد PSO:** لكل PSO قيمة `msDS-PasswordSettingsPrecedence`؛ الرقم **الأصغر يفوز**. وإذا طُبق PSO على المستخدم مباشرة فإنه يفوز على كل ما يأتي عبر المجموعات بغض النظر عن الرقم. وإذا لم ينطبق أي PSO فتسري الـ Policy الخاصة بالـ Domain. والسمة المحسوبة `msDS-ResultantPSO` على المستخدم تذكر الكائن الفائز.

**التصميم الحديث:** إرشادات Microsoft الحالية تفضّل الطول على التعقيد، وعدم فرض انتهاء دوري لكلمات المرور ما لم يوجد دليل اختراق، وحظر الكلمات الشائعة والضعيفة (وهذا ما يقدمه [6.2.b](#topic-6.2.b))، مع المصادقة متعددة العوامل. والعملي في كثير من البيئات: Domain Policy معتدلة للمستخدمين، وPSO أشد للحسابات الإدارية (طول 15 فأكثر)، وPSO لحسابات الخدمة القديمة التي لا يمكن تحويلها إلى gMSA. ويجب تذكر أن قفل الحساب يحمي من التخمين لكنه يتيح هجوم حجب الخدمة بقفل الحسابات عمداً، فلا تجعل الحد منخفضاً جداً.

```mermaid
flowchart TD
    U["المستخدم alice"] --> Q1{"PSO مطبق عليها مباشرة؟"}
    Q1 -->|"نعم"| W1["يفوز PSO المباشر<br/>(الأصغر أسبقية إن تعدد)"]
    Q1 -->|"لا"| Q2{"PSO عبر مجموعات عامة؟"}
    Q2 -->|"نعم"| W2["يفوز الأصغر msDS-PasswordSettingsPrecedence"]
    Q2 -->|"لا"| W3["سياسة المجال من GPO مرتبط بجذر المجال"]
```

#### مثال عملي

المطلوب: الحسابات الإدارية في المجموعة `GG-Tier0-Admins` بطول 16 وتاريخ 24 وقفل بعد 5 محاولات لمدة 30 دقيقة، وحسابات الخدمة القديمة في `GG-Legacy-SvcAccounts` بطول 25 وعمر أقصى طويل (سنة).

```powershell
New-ADFineGrainedPasswordPolicy -Name 'PSO-Tier0-Admins' -Precedence 10 `
    -MinPasswordLength 16 -PasswordHistoryCount 24 -ComplexityEnabled $true `
    -MinPasswordAge '1.00:00:00' -MaxPasswordAge '180.00:00:00' -ReversibleEncryptionEnabled $false `
    -LockoutThreshold 5 -LockoutDuration '00:30:00' -LockoutObservationWindow '00:30:00'
Add-ADFineGrainedPasswordPolicySubject -Identity 'PSO-Tier0-Admins' -Subjects 'GG-Tier0-Admins'

New-ADFineGrainedPasswordPolicy -Name 'PSO-Legacy-Svc' -Precedence 20 `
    -MinPasswordLength 25 -PasswordHistoryCount 24 -ComplexityEnabled $true `
    -MaxPasswordAge '365.00:00:00' -LockoutThreshold 0
Add-ADFineGrainedPasswordPolicySubject -Identity 'PSO-Legacy-Svc' -Subjects 'GG-Legacy-SvcAccounts'

# ما السياسة الفعلية على حساب إداري؟
Get-ADUserResultantPasswordPolicy -Identity adm0-alice | Select-Object Name, Precedence, MinPasswordLength
Get-ADDefaultDomainPasswordPolicy | Select-Object MinPasswordLength, MaxPasswordAge, LockoutThreshold
```

مخرجات تمثيلية:

```text
Name             Precedence MinPasswordLength
----             ---------- -----------------
PSO-Tier0-Admins         10                16

MinPasswordLength MaxPasswordAge LockoutThreshold
----------------- -------------- ----------------
                7 42.00:00:00                   0
```

ويمكن عمل الشيء نفسه من Active Directory Administrative Center: *System > Password Settings Container > New > Password Settings*. والقيم غير المحددة في `New-ADFineGrainedPasswordPolicy` تأخذ قيماً افتراضية (مثل عمر أقصى 42 يوماً)، فحدد كل قيمة تهمك صراحة. والقيمة 0 لعمر كلمة المرور الأقصى تعني «لا تنتهي» في الـ Policy الافتراضية للـ Domain؛ أما في PSO فالأوضح استخدام عمر طويل أو إلغاء خيار *Enforce maximum password age* من ADAC.

#### الأخطاء الشائعة

- **ربط GPO كلمات المرور بـ OU** لتطبيقها على مستخدميها؛ لا يؤثر في حسابات الـ Domain.
- **تطبيق PSO على OU أو مجموعة محلية للـ Domain (Domain local) أو مجموعة توزيع:** PSO يقبل المستخدمين ومجموعات الأمان العامة فقط.
- **رقمان متساويان للأسبقية:** يفوز عندها الكائن صاحب أصغر GUID، وهذا يصعب توقعه؛ أعطِ كل PSO رقماً فريداً.
- **قفل منخفض جداً** (مثل 3 محاولات) في Domain كبير، فيتكرر قفل المستخدمين بسبب أجهزة تحفظ كلمات قديمة.
- **تفعيل التشفير القابل للعكس** لأجل تطبيق قديم، فتصبح الكلمات قابلة للاستعادة.

#### استكشاف الأعطال

1. «لماذا يُطلب من المستخدم طول 16 وليس 7؟»: `Get-ADUserResultantPasswordPolicy` أو سمة `msDS-ResultantPSO` تكشف PSO الفائز.
2. الـ Policy الجديدة لم تسرِ: تحقق أن GPO مرتبط بجذر الـ Domain وأنه الفائز على Default Domain Policy في ترتيب الـ Links، ثم `gpupdate` على الـ Domain Controller.
3. قفل متكرر: فعّل تدقيق *Account Lockout* وابحث في سجل الأمان على وحدة محاكي PDC عن الحدث 4740 الذي يذكر الجهاز المصدر، ثم الحدث 4771 أو 4625 على المصدر.
4. التغيير يُرفض برسالة عامة: افحص الطول والتعقيد والتاريخ والعمر الأدنى، ثم أي مرشح كلمات مرور إضافي مثل Entra Password Protection.

#### نقاط مهمة للامتحان

- الـ Password Policy لحسابات الـ Domain من GPO مرتبط بجذر الـ Domain فقط؛ واحدة للـ Domain كله.
- افتراضيات Default Domain Policy: 24 تاريخاً، 42 يوماً، يوم واحد، 7 أحرف، التعقيد مفعّل، القفل 0.
- PSO تتطلب مستوى المجال 2008، وتطبق على المستخدمين ومجموعات الأمان العامة؛ الأسبقية الأصغر تفوز، والمباشر على المستخدم يفوز على المجموعة.
- `New-ADFineGrainedPasswordPolicy` و`Add-ADFineGrainedPasswordPolicySubject` و`Get-ADUserResultantPasswordPolicy`.
- Kerberos: TGT 10 ساعات، تجديد 7 أيام، فارق ساعة 5 دقائق.

#### أسئلة مراجعة

1. مستخدم عضو في مجموعتين: الأولى عليها PSO بأسبقية 20 وطول 12، والثانية PSO بأسبقية 5 وطول 15. وطُبق عليه مباشرة PSO بأسبقية 50 وطول 10. ما الطول المطلوب منه؟
   <details><summary>الإجابة</summary>10 أحرف، لأن PSO المطبق على المستخدم مباشرة يفوز على كل ما يأتي عبر المجموعات بغض النظر عن رقم الأسبقية.</details>
2. تريد Policy أشد لكل مستخدمي `OU=Finance`. لماذا لا يكفي ربط PSO بالوحدة وما البديل؟
   <details><summary>الإجابة</summary>لأن PSO لا يُطبق على الـ OUs. البديل مجموعة ظل عامة تضم مستخدمي الوحدة (يحدّثها Script)، ثم تطبيق PSO عليها.</details>
3. ما الحد الأدنى لمستوى الـ Domain الوظيفي لاستخدام PSO؟
   <details><summary>الإجابة</summary>Windows Server 2008.</details>
4. بعد ضبط حد القفل على 5، يُقفل حساب مستخدم كل صباح. كيف تجد المصدر؟
   <details><summary>الإجابة</summary>بالبحث عن الحدث 4740 في سجل الأمان على الـ Domain Controller صاحب دور محاكي PDC، فهو يذكر اسم الجهاز الذي جاءت منه المحاولات، ثم فحص ذلك الجهاز عن خدمة أو مهمة أو Session تستخدم كلمة قديمة.</details>
5. لماذا توصي الإرشادات الحديثة بعدم فرض تغيير دوري لكلمات المرور؟
   <details><summary>الإجابة</summary>لأن التغيير الدوري يدفع المستخدمين إلى أنماط متوقعة (زيادة رقم في آخر الكلمة)، والأفضل كلمات طويلة غير شائعة مع حظر الكلمات الضعيفة والمصادقة متعددة العوامل، وتغييرها عند وجود دليل اختراق.</details>

#### اللابات وبنك الأسئلة

- [Lab 05-02-02: الـ Password Policies وخيارات أمان الحسابات وتقييد NTLM وKerberos بـ AES فقط](../../../windows-server/05-security-and-troubleshooting/02-authentication-and-kerberos/labs/win-lab-05-02-02-password-policy-and-ntlm-restriction/README.md) — المستوى المتوسط.
- [Lab 02-02-03: تدقيق الوصول المميز: التفويض والـ Fine-Grained Password Policies وProtected Users وAdminSDHolder](../../../windows-server/02-active-directory/02-ous-users-and-groups/labs/win-lab-02-02-03-privileged-access-audit/README.md) — المستوى المتقدم.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/az-802/6.2.a.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).
- [الوحدة 02-02: الـ OUs والمستخدمون والمجموعات](../../../windows-server/02-active-directory/02-ous-users-and-groups/README.md) للشرح بالإنجليزية.
- أقسام مرتبطة: [1.3.a مستخدمو AD DS ومجموعاته](01-ad-ds.md#topic-1.3.a)، و[6.2.b Entra Password Protection](#topic-6.2.b)، و[6.2.f خيارات أمان الحسابات](#topic-6.2.f).
- Labs إضافية لهذا الموضوع: [WIN 05-01-09](../../../windows-server/05-security-and-troubleshooting/01-hardening-and-security-policies/labs/win-lab-05-01-09-domain-controller-hardening/README.md) (أساسي).

<a id="topic-6.2.b"></a>
### 6.2.b — تطبيق Microsoft Entra Password Protection لـ AD DS (Implement Microsoft Entra Password Protection for AD DS)

#### الشرح

شرط التعقيد في الـ Password Policy في AD يقبل كلمة مثل `Summer2026!` لأنها تحوي أحرفاً كبيرة وصغيرة وأرقاماً ورموزاً، مع أنها من أول ما يجربه أي هجوم رش كلمات المرور (Password spray). **Microsoft Entra Password Protection** يسد هذه الثغرة بحظر الكلمات الضعيفة المعروفة ومشتقاتها. في السحابة يعمل تلقائياً على تغيير كلمات Entra ID، و«للبيئة المحلية» نثبت مكونات تجعل الـ Domain Controllers في AD DS تطبق القوائم نفسها عند تغيير كلمة المرور أو إعادة تعيينها.

**القائمتان:**

- **القائمة العامة (Global banned password list):** تديرها Microsoft وتحدثها من تحليل الهجمات والكلمات المسربة، ولا يمكن تعديلها أو الاطلاع عليها.
- **القائمة المخصصة (Custom banned password list):** يضيف فيها المسؤول كلمات خاصة بالمؤسسة، مثل اسم الشركة ومنتجاتها ومدينتها وفريقها الرياضي المحلي (حتى 1000 مصطلح قصير). ولا حاجة لإضافة كل التنويعات، لأن الخوارزمية تعالجها.

**كيف تُقيّم الكلمة:** تُحوّل الكلمة أولاً إلى صورة موحدة: أحرف صغيرة، واستبدال الرموز الشائعة (مثل `0` إلى `o` و`@` إلى `a` و`$` إلى `s`). ثم يُبحث فيها عن الكلمات المحظورة مع مطابقة تقريبية (اختلاف حرف واحد)، ويُفحص أيضاً احتواؤها على اسم المستخدم. ثم تُحسب نقاط: كل كلمة محظورة موجودة تُحسب نقطة واحدة، وكل حرف متبقٍ نقطة، ويجب أن يكون المجموع **5 نقاط على الأقل**. مثال محسوب مع وجود «contoso» في القائمة المخصصة: `C0ntoso!1` تُطبَّع إلى `contoso!1` فتعطي نقطة للكلمة المحظورة ونقطتين لـ `!` و`1`، المجموع 3 فتُرفض؛ أما `C0ntoso2026!` فتعطي نقطة واحدة و5 نقاط للأحرف المتبقية `2026!`، المجموع 6 فتُقبل. ولذلك يبقى شرط الطول في الـ Password Policy في AD مهماً إلى جانب هذه الميزة.

**المعمارية المحلية:**

| المكون | أين يُثبت | الدور |
|---|---|---|
| **DC Agent** (خدمة ومرشح كلمات مرور DLL) | على **كل** Domain Controller قابل للكتابة في الـ Domain | يستقبل طلب التحقق من نظام التشغيل عند تغيير أو تعيين كلمة، ويقيّمها مقابل الـ Policy المحفوظة محلياً، ويرد بقبول أو رفض |
| **Proxy service** | Member Server واحد أو أكثر منضم إلى الـ Forest (اثنان على الأقل للإتاحة) | يوصل طلبات تنزيل الـ Policy من الـ Domain Controllers إلى Entra ID ويعيد الرد |

مبادئ التصميم: **الـ Domain Controllers لا تتصل بالإنترنت مباشرة** أبداً، ولا تُفتح عليها Ports جديدة، ولا يُعدّل المخطط، ولا تغادر الكلمة الصريحة الـ Domain Controller. يتصل DC Agent بالبروكسي عبر RPC على TCP (الـ Port 135 ثم Port ديناميكي من النطاق 49152–65535 أو Port ثابت يُضبط بـ `Set-AzureADPasswordProtectionProxyConfiguration -StaticPort <رقم>` مع إعادة تشغيل خدمة البروكسي)، والبروكسي يتصل بـ Entra ID عبر HTTPS. تُحفظ الـ Policy المنزّلة في مجلد خاص في SYSVOL فتتكرر إلى كل الـ Domain Controllers، ويطلب الـ Agent، عند بدء تشغيله، Policy جديدة ثم يفحص عمرها كل ساعة. وإذا لم تتوفر Policy بعد، **تُقبل الكلمة** ويُسجل تحذير. ويجب أن يستخدم SYSVOL الـ Replication بـ DFSR لا FRS.

**المتطلبات المهمة:** Windows Server 2012 R2 فأحدث (بما فيه Server Core) لأجهزة الـ Agent والبروكسي، و.NET 4.7.2، وUniversal C Runtime، وتفعيل خدمة Key Distribution Service على الـ Domain Controllers؛ وLicense Microsoft Entra ID P1 أو P2 لاستخدام الميزة مع AD المحلي؛ ولا يُدعم البروكسي على RODC ولا حاجة للـ Agent عليها (تُمرر التغييرات إلى وحدة قابلة للكتابة)؛ ويجب منح الـ Domain Controllers حق *Access this computer from the network* على الـ Server الذي يشغّل البروكسي؛ ويجب تسجيل الـ Forest والبروكسي في **Tenant واحد** فقط. وأول تسجيل لبروكسي في الـ Tenant يتطلب دور Global Administrator ثم يكفي Security Administrator، وتسجيل الـ Forest يتطلب أيضاً صلاحيات Enterprise Admin محلياً. وتثبيت DC Agent أو إزالته يتطلب إعادة تشغيل الـ Domain Controller (لأن مرشح كلمات المرور يُحمَّل عند الإقلاع)، أما البروكسي فلا.

**الوضعان:** في مركز إدارة Microsoft Entra، تحت *Authentication methods > Password protection* (تغيّر موقع القائمة العلوية بين إصدارات الـ portal)، يُفعّل *Enable password protection on Windows Server Active Directory*، ويُختار الوضع **Audit** (الافتراضي: يُسجل ما كان سيُرفض ويُقبل) أو **Enforced** (يُرفض فعلاً). وفي الصفحة نفسها القائمة المخصصة وإعدادات القفل الذكي الخاصة بالسحابة. ابدأ دائماً بالتدقيق، لأن الفرض قد يكشف أن كلمة DSRM أو كلمة المسؤول المحلي في أدوات الترقية ضعيفة فتفشل الترقية.

**ملاحظة جوهرية:** الميزة **مكملة** للـ Password Policy في AD وليست بديلاً عنها؛ يجب أن تقبل الكلمة كل المكونات (الطول والتعقيد وأي مرشح آخر). وهي لا تفحص الكلمات الموجودة، بل تعمل **فقط عند تغيير الكلمة أو تعيينها**، فالكلمات الضعيفة القديمة تبقى حتى تتغير.

```mermaid
sequenceDiagram
    participant U as "المستخدم"
    participant DC as "DC + DC Agent"
    participant P as "Proxy على SRV-PP01"
    participant E as "Microsoft Entra ID"
    DC->>P: طلب سياسة جديدة (RPC)
    P->>E: HTTPS
    E-->>P: القائمة العامة + المخصصة
    P-->>DC: السياسة (تُحفظ في SYSVOL)
    U->>DC: تغيير كلمة المرور إلى Contoso2026!
    DC->>DC: سياسة AD + تقييم الوكيل محلياً
    DC-->>U: رفض (Enforced) أو قبول مع حدث تدقيق (Audit)
```

#### مثال عملي

الـ Forest `corp.example.com` فيها ثلاث Domain Controllers. نثبت البروكسي على `SRV-PP01` و`SRV-PP02`، ثم الـ Agent على كل Domain Controller.

```powershell
# على SRV-PP01 (وكرر على SRV-PP02) بعد تنزيل الحزمتين من Microsoft Download Center
.\AzureADPasswordProtectionProxySetup.exe /quiet   # تثبيت صامت، لا يحتاج إعادة تشغيل
Import-Module AzureADPasswordProtection           # PowerShell 64 بت
Get-Service AzureADPasswordProtectionProxy | Format-List Name, Status

# تسجيل البروكسي ثم الغابة في المستأجر (تفاعلياً مع MFA؛ على Server Core أضف -AuthenticateUsingDeviceCode)
Register-AzureADPasswordProtectionProxy -AccountUpn 'admin@yourtenant.onmicrosoft.com'
Register-AzureADPasswordProtectionForest -AccountUpn 'admin@yourtenant.onmicrosoft.com'
Test-AzureADPasswordProtectionProxyHealth -TestAll
```

ثم على كل Domain Controller: `msiexec.exe /i AzureADPasswordProtectionDCAgentSetup.msi /quiet /qn /norestart` ثم إعادة التشغيل في نافذة صيانة. وفي الـ Entra admin center: إضافة `contoso` و`fabrikam` واسم المدينة إلى القائمة المخصصة، والوضع **Audit**. بعد أسابيع من المراقبة:

```powershell
Get-AzureADPasswordProtectionDCAgent | Select-Object ServerFQDN, SoftwareVersion, HeartbeatUTC
Get-AzureADPasswordProtectionSummaryReport -Domain corp.example.com   # أوامر الوحدة على خادم البروكسي فقط
```

مخرجات تمثيلية:

```text
DomainController                : DC01.corp.example.com
PasswordChangesValidated        : 412
PasswordSetsValidated           : 37
PasswordChangesRejected         : 0
PasswordSetsRejected            : 0
PasswordChangeAuditOnlyFailures : 58
PasswordSetAuditOnlyFailures    : 4
PasswordChangeErrors            : 0
PasswordSetErrors               : 0
```

58 تغييراً كان سيُرفض في وضع الفرض؛ بعد التواصل مع المستخدمين ننتقل إلى **Enforced**، فتظهر الأحداث 10016 (تغيير مرفوض) و10017 (إعادة تعيين مرفوضة) بدلاً من 10024 و10025 (قبول بسبب وضع التدقيق).

#### الأخطاء الشائعة

- **تثبيت DC Agent على بعض الـ Domain Controllers فقط:** لا يمكن التحكم بأي DC يعالج تغيير كلمة المستخدم، فيمر بعضها دون فحص. التثبيت الجزئي للتجربة فقط.
- **فتح الإنترنت للـ Domain Controllers:** غير مطلوب؛ البروكسي وحده يتصل بـ Entra ID.
- **بروكسي واحد فقط:** يصبح نقطة فشل وحيدة لتحديث الـ Policy (مع أن الـ Policy المحفوظة تبقى تعمل).
- **Domain ما زال يستخدم FRS لـ SYSVOL:** يجب الترحيل إلى DFSR أولاً.
- **تسجيل الـ Forest في Tenant والبروكسي في آخر:** تفشل تنزيلات الـ Policy.
- **الظن أنها تفحص الكلمات الحالية:** تعمل عند التغيير أو التعيين فقط.

#### استكشاف الأعطال

1. لا تُرفض أي كلمة: تحقق من الوضع (Audit أم Enforced) ومن *Enable password protection on Windows Server Active Directory* في الـ Entra admin center، وابحث عن الحدث 30001 (قُبلت لعدم توفر Policy) أو 30019 (الميزة معطلة).
2. سجلات الـ Agent في *Applications and Services Logs > Microsoft > AzureADPasswordProtection > DCAgent > Admin* و*Operational*؛ والنطاقات: 10000–19999 للمرشح، و30000–39999 لمنطق الـ Policy.
3. الـ Agent لا يجد بروكسي: تحقق من كائنات serviceConnectionPoint ومن وصول RPC (135 والـ Port الديناميكي أو الثابت) من DC إلى البروكسي، ثم `Test-AzureADPasswordProtectionProxyHealth -TestAll`.
4. البروكسي لا يصل إلى Entra: افحص HTTPS الخارج وإعدادات الـ Proxy الشبكي، ويمكن تفعيل سجل نصي للبروكسي من السجل `EnableTextLogging`.
5. فشل ترقية DC بعد الفرض: كلمة DSRM ضعيفة وتُرفض؛ استخدم كلمة قوية.

#### نقاط مهمة للامتحان

- مكونان: DC Agent على كل Domain Controller (يحتاج إعادة تشغيل)، وProxy على Servers أعضاء (اثنان للإتاحة)؛ الـ Domain Controllers لا تتصل بالإنترنت.
- القائمة العامة من Microsoft + القائمة المخصصة (حتى 1000 مصطلح)؛ التطبيع والمطابقة التقريبية وحد 5 نقاط.
- ابدأ بـ Audit ثم Enforced؛ والتسجيل بـ `Register-AzureADPasswordProtectionProxy` و`Register-AzureADPasswordProtectionForest`.
- مكملة للـ Password Policy في AD وتعمل عند التغيير أو التعيين فقط؛ تتطلب DFSR لـ SYSVOL وLicense Entra ID P1/P2.
- الحدث 10014 تغيير ناجح (10015 للتعيين)، و10016 تغيير مرفوض (10017 للتعيين)، و10024 قبول بسبب التدقيق (10025 للتعيين)، و30001 قبول لعدم توفر Policy.

#### أسئلة مراجعة

1. فريق الأمن يرفض أي اتصال إنترنت من الـ Domain Controllers. هل يمنع ذلك نشر Entra Password Protection؟
   <details><summary>الإجابة</summary>لا. الـ Domain Controllers تتصل فقط بخدمة البروكسي داخل الـ Forest عبر RPC، والبروكسي على Server عضو هو الذي يتصل بـ Entra ID عبر HTTPS.</details>
2. ثبّت الـ Agent على اثنين فقط من خمسة Domain Controllers، ولاحظت أن بعض الكلمات الضعيفة ما زالت تُقبل. لماذا؟
   <details><summary>الإجابة</summary>لأن تغيير الكلمة يُعالج على أي Domain Controller يختاره الـ Client، والثلاثة الباقية بلا Agent لا تفحص؛ يجب تثبيت الـ Agent على كل الـ Domain Controllers القابلة للكتابة.</details>
3. أضفت «contoso» إلى القائمة المخصصة. هل يجب أيضاً إضافة `C0nt0s0` و`contoso1`؟
   <details><summary>الإجابة</summary>لا، لأن الكلمة تُطبّع (استبدال 0 بـ o وتحويل الأحرف) وتُطابق تقريبياً، فتلتقط هذه التنويعات تلقائياً.</details>
4. كيف تقيس أثر الميزة على المستخدمين قبل فرضها؟
   <details><summary>الإجابة</summary>بتشغيلها في وضع Audit ومراجعة أحداث 10024/10025 أو تقرير `Get-AzureADPasswordProtectionSummaryReport` (حقول AuditOnlyFailures)، ثم التحول إلى Enforced.</details>
5. Domain Controller لم يحصل على أي Policy بعد بسبب عطل في البروكسي. ماذا يحدث لتغييرات الكلمات عليه؟
   <details><summary>الإجابة</summary>تُقبل الكلمات (مع بقاء الـ Password Policy في AD سارية) ويُسجل الحدث 30001 تحذيراً بعدم توفر Policy؛ ولهذا يُنصح ببروكسيين على الأقل.</details>

#### اللابات وبنك الأسئلة

- لا يوجد في المستودع بعد Lab لـ Entra Password Protection؛ أقرب مادة عملية [Lab 05-02-02: الـ Password Policies وتقييد NTLM](../../../windows-server/05-security-and-troubleshooting/02-authentication-and-kerberos/labs/win-lab-05-02-02-password-policy-and-ntlm-restriction/README.md) — المستوى المتوسط.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/az-802/6.2.b.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).
- [الوحدة 05-02: المصادقة وKerberos](../../../windows-server/05-security-and-troubleshooting/02-authentication-and-kerberos/README.md) للشرح بالإنجليزية.
- أقسام مرتبطة: [6.2.a الـ Password Policies](#topic-6.2.a)، و[1.2.c الـ Replication](01-ad-ds.md#topic-1.2.c).
- Labs إضافية لهذا الموضوع: [WIN 06-06-01](../../../windows-server/06-hybrid-and-azure/06-hybrid-security-and-monitoring/labs/win-lab-06-06-01-defender-for-servers-and-password-protection/README.md) (أساسي)، [WIN 06-06-03](../../../windows-server/06-hybrid-and-azure/06-hybrid-security-and-monitoring/labs/win-lab-06-06-03-hybrid-security-rollout-tickets/README.md) (متوسط)، [WIN 06-06-05](../../../windows-server/06-hybrid-and-azure/06-hybrid-security-and-monitoring/labs/win-lab-06-06-05-hybrid-security-fault-hunt/README.md) (متقدم).

<a id="topic-6.2.c"></a>
### 6.2.c — إدارة المستخدمين المحميين (Manage protected users)

#### الشرح

**Protected Users** مجموعة أمان عامة مدمجة (RID 525) ظهرت مع Windows Server 2012 R2، وظيفتها أن تطبق على أعضائها مجموعة حمايات لا يمكن تعطيلها لكل عضو على حدة، كلها تهدف إلى منع ترك بيانات اعتماد قابلة للسرقة على الأجهزة. الفكرة أن الحسابات الإدارية القوية (الطبقة 0) لا تحتاج التوافق مع البروتوكولات القديمة، فنُسقطها عنها مقابل حماية أعلى.

**الحمايات على جهاز الـ Client** (Windows 8.1 / Server 2012 R2 فأحدث) عندما يسجل العضو دخوله:

- لا تُخزن بيانات الاعتماد الافتراضية في **CredSSP** ولا في **Digest**، فلا تبقى الكلمة الصريحة في الذاكرة حتى مع تفعيل «السماح بتفويض بيانات الاعتماد الافتراضية».
- لا يحتفظ **NTLM** بتجزئة الكلمة (NTOWF) في الذاكرة.
- لا يستخدم Kerberos مفاتيح **DES** أو **RC4**، ولا يحتفظ بمفاتيح الكلمة طويلة الأمد بعد الحصول على TGT.
- **لا يُخزن مُحقق الدخول المؤقت (Cached logon)**، فلا يستطيع العضو الدخول دون اتصال بـ Domain Controller.

**الحمايات على الـ Domain Controller** (عندما يكون مستوى الـ Domain الوظيفي 2012 R2 فأعلى):

- **رفض مصادقة NTLM** للعضو بالكامل.
- **رفض DES وRC4** في المصادقة المسبقة لـ Kerberos، أي AES فقط.
- **لا تفويض** للعضو: لا غير مقيد ولا مقيد.
- **عمر TGT أربع ساعات** لا يُجدد بعدها، بدلاً من 10 ساعات وتجديد 7 أيام؛ ويمكن تغيير ذلك بالـ Authentication Policies.

**من يضاف ومن لا يضاف:**

- يُضاف: الحسابات الإدارية البشرية ذات الامتيازات (أعضاء Domain Admins وEnterprise Admins وحسابات الطبقة 0 والطبقة 1 الإدارية) بعد الاختبار.
- **لا يُضاف:** حسابات الخدمات وحسابات الكمبيوتر وgMSA، لأن الحماية مصممة لمستخدمين يسجلون الدخول تفاعلياً، وتطبيقها على حساب خدمة يكسر المصادقة (لا NTLM، لا تفويض، تذكرة أربع ساعات). كما لا يُنصح بإضافة كل حسابات المسؤولين دفعة واحدة؛ احتفظ بحساب طوارئ (Break-glass) خارجها للتعافي إن انقطعت المصادقة.

**آثار جانبية يجب توقعها:** العضو لا يستطيع الوصول إلى Server بعنوان IP (لأن ذلك يفرض NTLM افتراضياً، ما لم يُسجَّل SPN بعنوان IP ويُفعَّل دعم Kerberos لعناوين IP على الـ Client)، ولا إلى نظام لا يدعم AES، ويجب أن تكون كلمة مروره قد تغيرت بعد رفع المستوى الوظيفي إلى 2008 حتى توجد مفاتيح AES له. ولا يعمل تحت الحماية الكاملة إذا كان الجهاز أقدم من الإصدارات المذكورة.

**المراقبة:** في *Applications and Services Logs > Microsoft > Windows > Authentication* سجلان على الـ Domain Controllers: `ProtectedUserFailures-DomainController` و`ProtectedUserSuccesses-DomainController` (يحتاجان تفعيلاً)، وهما يوضحان سبب فشل مصادقة عضو مثل محاولة NTLM.

**علاقة بميزات أخرى:** Protected Users يكمل Credential Guard ([6.1.c](#topic-6.1.c)): الأول يمنع إنشاء الأسرار الضعيفة أصلاً، والثاني يعزل ما يُنشأ. ومع الـ Authentication Policies وصوامعها ([6.2.e](#topic-6.2.e)) نحدد أيضاً **أين** يستطيع العضو الدخول. ويُوصى أيضاً بخيار *Account is sensitive and cannot be delegated* للحسابات الإدارية ([6.2.f](#topic-6.2.f)).

| الحماية | المكان | الشرط |
|---|---|---|
| لا CredSSP/Digest ولا تجزئة NTLM في الذاكرة ولا مُحقق مؤقت ولا DES/RC4 | جهاز الـ Client | Windows 8.1 / Server 2012 R2 فأحدث |
| رفض NTLM وDES/RC4 والتفويض، وTGT أربع ساعات | الـ Domain Controller | مستوى المجال 2012 R2 فأعلى |

```mermaid
flowchart LR
    A["adm0-alice عضو في Protected Users"] --> B{"المصادقة"}
    B -->|"NTLM (الدخول بعنوان IP)"| X1["مرفوض على DC"]
    B -->|"Kerberos RC4"| X2["مرفوض"]
    B -->|"Kerberos AES"| OK["TGT لمدة 4 ساعات بلا تجديد"]
    OK --> D{"طلب تفويض من خدمة؟"}
    D --> X3["مرفوض"]
```

#### مثال عملي

إضافة حسابات الطبقة 0 الإدارية إلى Protected Users بعد التحقق من الشروط، مع إبقاء حساب الطوارئ خارجها.

```powershell
# 1) مستوى المجال
(Get-ADDomain).DomainMode

# 2) الحسابات التي لم تتغير كلمتها منذ زمن قد تفتقد مفاتيح AES: نراجع تاريخ آخر تغيير
Get-ADGroupMember 'GG-Tier0-Admins' | Get-ADUser -Properties PasswordLastSet, msDS-SupportedEncryptionTypes |
    Select-Object SamAccountName, PasswordLastSet, msDS-SupportedEncryptionTypes

# 3) الإضافة (باستثناء حساب الطوارئ)
Get-ADGroupMember 'GG-Tier0-Admins' | Where-Object SamAccountName -ne 'adm0-breakglass' |
    ForEach-Object { Add-ADGroupMember -Identity 'Protected Users' -Members $_ }

# 4) بعد تسجيل دخول جديد لعضو: التحقق من التذاكر
klist
```

مخرجات تمثيلية مقتطعة من `klist` للعضو:

```text
#0>     Client: adm0-alice @ CORP.EXAMPLE.COM
        Server: krbtgt/CORP.EXAMPLE.COM @ CORP.EXAMPLE.COM
        KerbTicket Encryption Type: AES-256-CTS-HMAC-SHA1-96
        Start Time: 12/22/2026 8:00:12 (local)
        End Time:   12/22/2026 12:00:12 (local)
        Renew Time: 12/22/2026 12:00:12 (local)
```

لاحظ أن TGT ينتهي بعد أربع ساعات ووقت التجديد مساوٍ لوقت الانتهاء، وأن التشفير AES. ولتفعيل سجلات التشخيص على الـ Domain Controller:

```powershell
wevtutil sl Microsoft-Windows-Authentication/ProtectedUserFailures-DomainController /e:true
```

#### الأخطاء الشائعة

- **إضافة حسابات خدمة أو gMSA أو حسابات كمبيوتر:** تنكسر خدماتها لأنها تعتمد على NTLM أو التفويض أو تذاكر طويلة.
- **إضافة كل المسؤولين دفعة واحدة دون حساب طوارئ:** خطأ في البيئة قد يقفل الجميع.
- **الوصول إلى الـ Servers بعناوين IP:** يفرض NTLM فيُرفض العضو؛ استخدم أسماء FQDN.
- **حسابات قديمة بلا مفاتيح AES:** تفشل مصادقتها حتى تُغير كلمتها.
- **الاعتماد على Protected Users وحده** دون منع الحسابات من الدخول إلى طبقات أدنى.

#### استكشاف الأعطال

1. عضو لا يستطيع الدخول: راجع سجل `ProtectedUserFailures-DomainController` على الـ Domain Controller لمعرفة السبب (NTLM أو تشفير غير مدعوم).
2. تطبيق إداري توقف عن العمل للعضو: ابحث هل يستخدم NTLM أو التفويض، وجرب تشغيله بحساب ليس عضواً للمقارنة.
3. `klist` يُظهر RC4 لحساب عضو: كلمته لم تُغير منذ رفع المستوى الوظيفي، أو `msDS-SupportedEncryptionTypes` على الخدمة لا يشمل AES.
4. انقطاع الـ Session بعد أربع ساعات: سلوك متوقع لعمر TGT؛ اضبطه بـ Authentication Policy إن لزم.

#### نقاط مهمة للامتحان

- Protected Users مجموعة عامة مدمجة منذ 2012 R2 (RID 525)، وحماية DC تتطلب مستوى المجال 2012 R2.
- العضو: لا NTLM، لا DES/RC4، لا تفويض، لا تخزين مؤقت للدخول، لا CredSSP/Digest، TGT أربع ساعات بلا تجديد.
- لا تُضف حسابات الخدمات أو الكمبيوتر أو gMSA، واحتفظ بحساب طوارئ خارجها.
- سجلات التشخيص: `ProtectedUserFailures-DomainController` و`ProtectedUserSuccesses-DomainController`.
- مكملة لـ Credential Guard والـ Authentication Policies وخيار *Account is sensitive and cannot be delegated*.

#### أسئلة مراجعة

1. أضفت حساب مسؤول إلى Protected Users، فصار لا يستطيع الاتصال بـ `\\10.10.20.15\c$`، بينما يعمل `\\SQL01.corp.example.com\c$`. لماذا؟
   <details><summary>الإجابة</summary>الوصول بعنوان IP لا يجد افتراضياً SPN مناسباً فيلجأ إلى NTLM، وNTLM مرفوض لأعضاء Protected Users؛ أما الاسم الكامل فيسمح بـ Kerberos.</details>
2. مدير يريد إضافة حساب خدمة SQL إلى Protected Users لحمايته. ما ردك؟
   <details><summary>الإجابة</summary>لا يُنصح بذلك لأن الحماية مصممة للمستخدمين التفاعليين، وتكسر الخدمات (لا NTLM ولا تفويض وتذكرة أربع ساعات). الأفضل تحويله إلى gMSA وتقييد صلاحياته.</details>
3. ما مدة TGT لعضو في Protected Users افتراضياً، وهل تُجدد؟
   <details><summary>الإجابة</summary>أربع ساعات ولا تُجدد بعدها، فيجب الحصول على TGT جديد؛ ويمكن تغيير المدة بالـ Authentication Policies.</details>
4. مسؤول يعمل على حاسوب محمول عضو في Protected Users ويسافر دون اتصال. ماذا يحدث عند محاولة الدخول؟
   <details><summary>الإجابة</summary>يفشل الدخول لأن مُحقق الدخول المؤقت لا يُخزن للأعضاء، فلا يمكن الدخول دون الوصول إلى Domain Controller.</details>
5. ما الشرط لكي يرفض الـ Domain Controller NTLM للأعضاء؟
   <details><summary>الإجابة</summary>أن يكون مستوى الـ Domain الوظيفي Windows Server 2012 R2 فأعلى؛ قبل ذلك تُطبق حمايات جهاز الـ Client فقط.</details>

#### اللابات وبنك الأسئلة

- [Lab 05-02: أسماء SPN وklist والتفويض المقيد بالمورد وProtected Users](../../../windows-server/05-security-and-troubleshooting/02-authentication-and-kerberos/labs/win-lab-05-02-kerberos-spn-and-delegation/README.md) — المستوى الأساسي.
- [Lab 02-02-03: تدقيق الوصول المميز: التفويض وPSO وProtected Users وAdminSDHolder](../../../windows-server/02-active-directory/02-ous-users-and-groups/labs/win-lab-02-02-03-privileged-access-audit/README.md) — المستوى المتقدم.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/az-802/6.2.c.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).
- [الوحدة 05-02: المصادقة وKerberos](../../../windows-server/05-security-and-troubleshooting/02-authentication-and-kerberos/README.md) و[الوحدة 02-02: المستخدمون والمجموعات](../../../windows-server/02-active-directory/02-ous-users-and-groups/README.md) للشرح بالإنجليزية.
- أقسام مرتبطة: [6.1.c Credential Guard](#topic-6.1.c)، و[6.2.e تقييد الوصول إلى الـ Domain Controllers](#topic-6.2.e)، و[6.2.i بروتوكولات المصادقة](#topic-6.2.i).
- Labs إضافية لهذا الموضوع: [WIN 02-02-05](../../../windows-server/02-active-directory/02-ous-users-and-groups/labs/win-lab-02-02-05-delegation-and-protected-users-rollout/README.md) (متوسط).

<a id="topic-6.2.d"></a>
### 6.2.d — تقوية وحدات التحكم بالمجال (Harden domain controllers)

#### الشرح

الـ DC يحمل قاعدة NTDS.dit التي تضم تجزئات كلمات مرور كل الحسابات، ومنها حساب `krbtgt` الذي يوقّع كل تذاكر Kerberos. فمن يسيطر على Domain Controller واحد يسيطر على الـ Forest كلها، ولذلك تقع الـ Domain Controllers في **الطبقة 0** مع ما يتحكم فيها: خدمات الشهادات (AD CS)، وMicrosoft Entra Connect، وAD FS، والـ Virtualization Hosts التي تشغّل Domain Controllers افتراضية، وأدوات الـ Backup التي تحفظ حالة النظام. وتقوية الـ Domain Controller تعني تقليل ما يعمل عليه، وتشديد إعداداته، وحماية بياناته، ومراقبته.

**1) تقليل سطح الهجوم:**

- **Server Core** للتثبيت قدر الإمكان، فلا متصفح ولا GUI ولا تحديثات لمكونات لا حاجة لها.
- **دور واحد:** AD DS وDNS فقط. لا تطبيقات ولا Agents غير ضرورية ولا مشاركات ملفات إضافية ولا دور طباعة. وتوصي Microsoft بتعطيل خدمة **Print Spooler** على الـ Domain Controllers لأنها كانت سبباً لثغرات خطيرة ولا حاجة لها هناك.
- **لا تصفح للإنترنت ولا بريد** من الـ Domain Controller، وتقييد الاتصال الخارج إلى ما يلزم فقط (التحديثات وما يشبهها).

**2) خط أساس الإعدادات:** طبّق خط الأساس الخاص بالـ Domain Controllers، إما بـ GPO من حزمة SCT (*Domain Controller*) مرتبطاً بوحدة `Domain Controllers`، أو بسيناريو OSConfig `SecurityBaseline/WindowsServer/2025/DomainController` على Windows Server 2025 ([6.1.f](#topic-6.1.f)). ومن أهم الإعدادات:

| الإعداد | الهدف |
|---|---|
| *Domain controller: LDAP server signing requirements* = Require signing | منع ربط LDAP غير الموقّع الذي يتيح هجمات الترحيل والتلاعب |
| *Domain controller: LDAP server channel binding token requirements* = Always (بعد التدقيق) | ربط LDAPS Session بقناة TLS لمنع الترحيل |
| توقيع SMB مطلوب للـ Server والـ Client | منع ترحيل NTLM إلى SMB (على الـ Domain Controllers مطلوب للوارد افتراضياً منذ زمن، وWindows Server 2025 يطلبه افتراضياً للاتصالات الخارجة أيضاً) |
| *Network security: LAN Manager authentication level* = NTLMv2 only, refuse LM & NTLM | إسقاط LM وNTLMv1 |
| تقييد NTLM تدريجياً (تدقيق ثم منع) | تقليل الاعتماد على NTLM |
| تشغيل LSA كعملية محمية (`RunAsPPL`) | منع قراءة ذاكرة LSASS من عمليات غير محمية |
| التدقيق المتقدم وتكبير سجل الأمان | رؤية تغييرات الحسابات والمجموعات وخدمات الدليل |

وفي Windows Server 2025 تحسينات مدمجة: النشر الجديد للـ Domain يطلب توقيع وختم LDAP افتراضياً بعد ربط SASL، ويدعم LDAP بروتوكول TLS 1.3، ولا يصدر مركز توزيع المفاتيح تذاكر TGT بتشفير RC4، وتُولد كلمات مرور حسابات الكمبيوتر الافتراضية عشوائياً، وعمليات LDAP على السمات السرية تتطلب اتصالاً مشفراً.

**ملاحظة عن Credential Guard:** لا يُوصى به على الـ Domain Controllers ([6.1.c](#topic-6.1.c))؛ الحماية هناك بحماية LSA وتقليل من يدخل إليها.

**3) حماية البيانات والمنصة:**

- **Secure Boot وTPM وتشفير BitLocker** لأقراص الـ Domain Controller، خاصة في الفروع. وللمواقع غير الآمنة فعلياً استخدم **RODC** ([1.1.c](01-ad-ds.md#topic-1.1.c)).
- **الـ Domain Controllers الافتراضية:** مسؤولو Hyper-V Host أو VMware يستطيعون نسخ القرص الافتراضي، فهم Tier 0 فعلياً. استخدم TPM افتراضياً وتشفير القرص، وحصر إدارة الـ Host، والأجهزة المحمية (Shielded VMs) في البيئات التي تدعمها. وفي Azure: لا عنوان IP عاماً، وNSG مقيدة، وتشفير الأقراص، وحصر صلاحيات RBAC على الجهاز والـ Resource Group ([1.1.b](01-ad-ds.md#topic-1.1.b)).
- **كلمة DSRM:** فريدة لكل DC وتدار بأمان، ويمكن لـ Windows LAPS حفظها في AD مشفرة ([6.1.g](#topic-6.1.g)).
- **حساب krbtgt:** غيّر كلمته دورياً وبعد أي اشتباه اختراق، **مرتين** بفاصل يتجاوز عمر التذاكر (10 ساعات افتراضياً) زائداً زمن الـ Replication، لأن AD يحتفظ بالكلمة الحالية والسابقة.
- **الـ Backup لحالة النظام** بانتظام، وحماية النسخ كأصول من الطبقة 0.

**4) التحديث والمراقبة:** تحديثات أمنية سريعة، ومراقبة بأدوات مثل Microsoft Defender for Identity (مستشعر على كل Domain Controller يكشف هجمات مثل DCSync وGolden Ticket)، وإعادة توجيه الأحداث الحساسة (تغيير المجموعات المحمية 4728/4732/4756، وتغيير GPO، وإنشاء حسابات).

```mermaid
flowchart TB
    DC["وحدة تحكم بالمجال - الطبقة 0"]
    DC --- A["تقليل السطح:<br/>Server Core، AD DS + DNS فقط، Spooler معطل"]
    DC --- B["خط أساس:<br/>SCT GPO أو OSConfig DC، LDAP signing، SMB signing، RunAsPPL"]
    DC --- C["المنصة:<br/>Secure Boot، TPM، BitLocker، حماية المضيف"]
    DC --- D["الأسرار:<br/>DSRM عبر LAPS، تدوير krbtgt مرتين"]
    DC --- E["المراقبة:<br/>تدقيق متقدم، Defender for Identity، نسخ حالة النظام"]
```

#### مثال عملي

تقوية `DC01` و`DC02` في `corp.example.com`: تعطيل Spooler، وتدقيق ربط LDAP غير الموقّع قبل فرض التوقيع، وتشغيل LSA محمياً.

```powershell
# 1) تعطيل Print Spooler على كل وحدات التحكم (والأفضل عبر GPO > System Services)
Invoke-Command -ComputerName DC01, DC02 -ScriptBlock {
    Stop-Service -Name Spooler -Force
    Set-Service -Name Spooler -StartupType Disabled
}

# 2) قبل فرض توقيع LDAP: تشغيل تشخيص أحداث واجهة LDAP لرؤية العملاء غير الموقعين (الحدث 2889)
Invoke-Command -ComputerName DC01 -ScriptBlock {
    New-ItemProperty -Path 'HKLM:\SYSTEM\CurrentControlSet\Services\NTDS\Diagnostics' `
        -Name '16 LDAP Interface Events' -PropertyType DWord -Value 2 -Force
}
# بعد أيام:
Get-WinEvent -ComputerName DC01 -FilterHashtable @{LogName='Directory Service'; Id=2889} -MaxEvents 20 |
    Select-Object TimeCreated, Message

# 3) حماية LSA (تُفضَّل عبر GPO بعد اختبار برامج التشغيل والإضافات)
Invoke-Command -ComputerName DC01 -ScriptBlock {
    New-ItemProperty -Path 'HKLM:\SYSTEM\CurrentControlSet\Control\Lsa' -Name RunAsPPL -Value 1 -PropertyType DWord -Force
}
```

مخرجات تمثيلية للحدث 2889:

```text
TimeCreated          Message
-----------          -------
12/21/2026 10:42:07  The following client performed a SASL (Negotiate/Kerberos/NTLM/Digest) LDAP bind without
                     requesting signing (integrity verification), or performed a simple bind over a clear text
                     (non-SSL/TLS-encrypted) LDAP connection.
                     Client IP address: 10.10.40.17:51522
                     Identity the client attempted to authenticate as: CORP\svc-scanner
```

نُصلح الجهاز `10.10.40.17` (جهاز مسح ضوئي يستخدم ربطاً بسيطاً) بنقله إلى LDAPS، ثم نضبط في Default Domain Controllers Policy أو كائن خط الأساس: *Domain controller: LDAP server signing requirements* = **Require signing**. ثم نعيد تشغيل الـ Server بعد تفعيل RunAsPPL ونتحقق من الحدث 12 في سجل System الذي يؤكد تشغيل LSASS محمياً.

#### الأخطاء الشائعة

- **تثبيت أدوار وتطبيقات إضافية على الـ Domain Controller** (File Server، Backup Agent لطرف ثالث بصلاحيات واسعة، أدوات مراقبة كثيرة).
- **فرض توقيع LDAP أو Channel binding دون تدقيق** فتتوقف أجهزة وتطبيقات تستخدم ربطاً بسيطاً.
- **تغيير كلمة krbtgt مرتين متتاليتين بسرعة** فتُبطل كل التذاكر الصالحة وتتعطل المصادقة.
- **معاملة Hyper-V Host أو حساب الـ Backup كأصل من الطبقة 1** بينما يستطيع نسخ NTDS.dit.
- **تفعيل Credential Guard على الـ Domain Controllers.**
- **كلمة DSRM واحدة ومعروفة لكل الـ Domain Controllers منذ سنوات.**

#### استكشاف الأعطال

1. تطبيق فشل بعد فرض توقيع LDAP: ابحث عن أحداث 2889 السابقة لعنوانه، وانقله إلى LDAPS (636) أو إلى ربط SASL موقّع؛ والحدث 2887 يعطي ملخصاً يومياً لعدد الربط غير الموقّع.
2. فشل تحميل إضافة LSA بعد RunAsPPL: سجل *CodeIntegrity* يذكر الوحدة غير الموقعة؛ حدّث المنتج أو أوقف الإعداد مؤقتاً.
3. مشكلات الـ Replication أو المصادقة بعد تدوير krbtgt: تحقق من اكتمال النسخ بالأمر `repadmin /replsummary` قبل التدوير الثاني.
4. مراجعة خط الأساس: `gpresult /h` على DC أو تقرير امتثال OSConfig للسيناريو DomainController.
5. للتأكد من عدم وجود أدوار زائدة: `Get-WindowsFeature | Where-Object Installed`.

#### نقاط مهمة للامتحان

- الـ Domain Controllers وكل ما يديرها (AD CS وEntra Connect والـ Virtualization Hosts والـ Backup) في الطبقة 0.
- خط الأساس: SCT Domain Controller GPO أو OSConfig `DomainController`؛ LDAP signing وchannel binding بعد تدقيق الحدث 2889.
- عطّل Print Spooler على الـ Domain Controllers، وفضّل Server Core.
- Windows Server 2025: توقيع LDAP افتراضي في النشر الجديد، وTLS 1.3 لـ LDAP، ولا TGT بـ RC4.
- krbtgt يُدوّر مرتين بفاصل أطول من عمر التذكرة والـ Replication؛ وكلمة DSRM يمكن حفظها بـ Windows LAPS.
- Credential Guard غير موصى به على الـ Domain Controllers؛ استخدم RunAsPPL.

#### أسئلة مراجعة

1. تريد فرض توقيع LDAP دون كسر تطبيقات قديمة. ما الخطوات؟
   <details><summary>الإجابة</summary>تفعيل تشخيص *16 LDAP Interface Events* بالقيمة 2، وجمع أحداث 2889 لمعرفة الـ Clients غير الموقعين وإصلاحهم (LDAPS أو ربط موقّع)، ثم ضبط *Domain controller: LDAP server signing requirements* على Require signing.</details>
2. مسؤول Hyper-V في الطبقة 1 يدير Host يشغّل Domain Controller كـ VM. ما المشكلة؟
   <details><summary>الإجابة</summary>يستطيع نسخ القرص الافتراضي واستخراج NTDS.dit، فهو فعلياً يملك صلاحيات الطبقة 0. يجب أن يكون الـ Host ومسؤولوه في الطبقة 0 أو تُنقل الـ Domain Controller إلى Host من الطبقة 0.</details>
3. بعد اشتباه في هجوم Golden Ticket، كيف تتعامل مع حساب krbtgt؟
   <details><summary>الإجابة</summary>تغيير كلمته مرتين، مع انتظار اكتمال الـ Replication ومرور مدة أطول من أقصى عمر للتذكرة (10 ساعات افتراضياً) بين المرتين، لأن AD يقبل الكلمة الحالية والسابقة.</details>
4. لماذا يُعطَّل Print Spooler على الـ Domain Controllers؟
   <details><summary>الإجابة</summary>لأنه لا حاجة له هناك، وقد استُغل في ثغرات خطيرة وفي إجبار الـ Domain Controller على المصادقة لجهاز مهاجم، فتعطيله يقلل سطح الهجوم.</details>
5. ما الطريقة الحديثة لإدارة كلمة DSRM لكل Domain Controller؟
   <details><summary>الإجابة</summary>Windows LAPS مع إعداد *Enable password backup for DSRM accounts* على الـ Domain Controllers، فتُحفظ الكلمة مشفرة في AD وتُدوّر (يتطلب مستوى المجال 2016).</details>

#### اللابات وبنك الأسئلة

- [Lab 05-03-02: شهادات الخدمات: HTTPS بأسماء بديلة، وLDAPS مع توقيع LDAP وربط القناة، وSMB over QUIC](../../../windows-server/05-security-and-troubleshooting/03-pki-and-certificates/labs/win-lab-05-03-02-service-certificates-ldaps-smb-quic/README.md) — المستوى المتوسط.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/az-802/6.2.d.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).
- [الوحدة 05-01: التقوية وSecurity Policies](../../../windows-server/05-security-and-troubleshooting/01-hardening-and-security-policies/README.md) و[الوحدة 05-03: البنية التحتية للمفتاح العام والشهادات](../../../windows-server/05-security-and-troubleshooting/03-pki-and-certificates/README.md) للشرح بالإنجليزية.
- أقسام مرتبطة: [1.1.a نشر الـ Domain Controllers](01-ad-ds.md#topic-1.1.a)، و[1.1.c RODC](01-ad-ds.md#topic-1.1.c)، و[6.2.e تقييد الوصول إلى الـ Domain Controllers](#topic-6.2.e).
- Labs إضافية لهذا الموضوع: [WIN 05-01-09](../../../windows-server/05-security-and-troubleshooting/01-hardening-and-security-policies/labs/win-lab-05-01-09-domain-controller-hardening/README.md) (أساسي)، [WIN 05-01-10](../../../windows-server/05-security-and-troubleshooting/01-hardening-and-security-policies/labs/win-lab-05-01-10-dc-hardening-audit-hunt/README.md) (متقدم).

<a id="topic-6.2.e"></a>
### 6.2.e — تقييد الوصول إلى وحدات التحكم بالمجال (Restrict access to domain controllers)

#### الشرح

إذا كانت التقوية ([6.2.d](#topic-6.2.d)) تحمي الـ Domain Controller من الداخل، فتقييد الوصول يحدد **من** يستطيع الوصول إليه و**من أين** و**متى**. والقاعدة الحاكمة في نموذج الوصول المؤسسي (Enterprise access model) وريث نموذج الطبقات: بيانات اعتماد الطبقة 0 لا تُكتب إلا على أجهزة من الطبقة 0، وأجهزة الطبقات الأدنى لا تملك طريقاً لإدارة الـ Domain Controllers.

**1) حقوق المستخدم على الـ Domain Controllers:** تُضبط في *Default Domain Controllers Policy* (أو كائن مرتبط بوحدة `Domain Controllers`) تحت *User Rights Assignment*:

| الحق | التوصية |
|---|---|
| Allow log on locally | يشمل افتراضياً المسؤولين ومجموعات المشغلين (Account/Server/Print/Backup Operators)؛ قلّصه إلى Administrators وما تحتاجه فعلاً، وأفرغ مجموعات المشغلين |
| Allow log on through Remote Desktop Services | Administrators فقط (أو مجموعة إدارية من الطبقة 0) |
| Access this computer from the network | الافتراضي واسع لأن المستخدمين يصادقون عبر الشبكة؛ لا تقلصه دون فهم أثره على المصادقة |
| Deny log on locally / through RDS / as a batch job / as a service | للحسابات التي لا يجب أن تدخل الـ Domain Controllers، مثل حسابات الخدمات وحسابات الطبقة 1 و2 |
| Backup files and directories / Restore | محدود، لأنه يتيح قراءة NTDS.dit |

**2) الـ Authentication Policies وصوامعها (Authentication Policies and Silos):** منذ مستوى المجال 2012 R2 يمكن إنشاء **Authentication Policy** تحدد لحساب ما: عمر TGT، ومن أين يُسمح له بطلب TGT (شرط على الجهاز)، وإلى أي خدمات. و**الصومعة (Silo)** حاوية تضم مستخدمين وأجهزة وحسابات خدمة، وتربطهم بـ Authentication Policy. النتيجة الأقوى: حسابات الطبقة 0 لا تستطيع الحصول على TGT إلا من أجهزة داخل الصومعة (الـ Domain Controllers وأجهزة PAW)، فحتى لو سُرقت كلمة مرور مسؤول، لا يستطيع المهاجم استخدامها من جهاز موظف عادي.

المتطلبات: تفعيل إعداد GPO *KDC support for claims, compound authentication and Kerberos armoring* = Supported على الـ Domain Controllers (*System > KDC*)، و*Kerberos client support for claims, compound authentication and Kerberos armoring* على الأجهزة (*System > Kerberos*)، لأن الشرط يعتمد على مطالبة (Claim) ودرع Kerberos (FAST). وتبدأ الـ Policy والصومعة في **وضع التدقيق** (دون `-Enforce`) ثم تُفرض. والأحداث في *Microsoft-Windows-Authentication/AuthenticationPolicyFailures-DomainController*.

**3) أجهزة الوصول المميز (PAW) والـ Jump Servers:** إدارة الـ Domain Controllers تتم من أجهزة مخصصة مقواة (Credential Guard، تحكم بالتطبيقات، بلا بريد أو تصفح). ويُستخدم جدار Windows الناري على الـ Domain Controllers لقصر Ports الإدارة (RDP 3389 وWinRM 5985/5986) على شبكة PAW فقط ([6.1.i](#topic-6.1.i))، مع ترك الـ Ports الخاصة بخدمات AD (DNS وKerberos وLDAP وSMB وRPC) مفتوحة للـ Clients.

**4) الوصول في الوقت المحدد (JIT):** ميزة **Privileged Access Management** في AD (تتطلب مستوى الـ Forest 2016) تسمح بعضوية مجموعة محددة المدة (Time-to-live)، فيُضاف المسؤول إلى Domain Admins لساعتين ثم يُزال تلقائياً وتنتهي تذاكره. وتفعيلها لا رجعة فيه. والفكرة نفسها في السحابة: Microsoft Entra PIM، وJIT VM access في Defender for Servers للـ Domain Controllers في Azure ([6.1.h](#topic-6.1.h)).

**5) طبقات الوصول غير المباشر:** من يدير الـ Virtualization Host أو وحدة التخزين أو نظام الـ Backup أو Azure Subscription الذي يحوي الـ Domain Controllers يملك وصولاً فعلياً إليها؛ يجب أن تُقيَّد هذه الأدوار بالمستوى نفسه. وفي Azure: Azure Bastion أو JIT بدلاً من فتح RDP، وRBAC بأقل صلاحية على الجهاز والـ Resource Group.

```mermaid
flowchart LR
    subgraph SILO["صومعة Tier0-Silo"]
        PAW["PAW0-01"]
        DC1["DC01 / DC02"]
        ADM["adm0-alice"]
    end
    ADM -->|"TGT مسموح من PAW"| PAW
    PAW -->|"RDP/WinRM من 10.10.99.0/27"| DC1
    WS["حاسوب موظف WS-114"] -.->|"طلب TGT لـ adm0-alice: مرفوض"| DC1
    SRV["خادم Tier1"] -.->|"Deny log on لحسابات Tier1"| DC1
```

#### مثال عملي

إنشاء صومعة للطبقة 0 في وضع التدقيق، ثم إضافة عضوية مؤقتة لـ Domain Admins.

```powershell
# بعد ضبط إعدادي GPO الخاصين بدعم المطالبات ودرع Kerberos على وحدات التحكم والأجهزة
$cond = 'O:SYG:SYD:(XA;OICI;CR;;;WD;(@USER.ad://ext/AuthenticationSilo == "Tier0-Silo"))'
New-ADAuthenticationPolicy -Name 'Tier0-Policy' -UserTGTLifetimeMins 240 `
    -UserAllowedToAuthenticateFrom $cond -ProtectedFromAccidentalDeletion $true
New-ADAuthenticationPolicySilo -Name 'Tier0-Silo' -UserAuthenticationPolicy 'Tier0-Policy' `
    -ComputerAuthenticationPolicy 'Tier0-Policy' -ServiceAuthenticationPolicy 'Tier0-Policy'
# بدون -Enforce = وضع التدقيق

foreach ($acct in 'adm0-alice', 'DC01$', 'DC02$', 'PAW0-01$') {
    Grant-ADAuthenticationPolicySiloAccess -Identity 'Tier0-Silo' -Account $acct
}
Set-ADUser -Identity adm0-alice -AuthenticationPolicySilo 'Tier0-Silo'
'DC01','DC02','PAW0-01' | ForEach-Object { Set-ADComputer -Identity $_ -AuthenticationPolicySilo 'Tier0-Silo' }

# بعد أسبوع دون أحداث فشل غير متوقعة: الفرض
Set-ADAuthenticationPolicySilo -Identity 'Tier0-Silo' -Enforce $true
Set-ADAuthenticationPolicy -Identity 'Tier0-Policy' -Enforce $true

# عضوية مؤقتة (تتطلب تفعيل ميزة PAM، وتفعيلها لا رجعة فيه)
Enable-ADOptionalFeature 'Privileged Access Management Feature' -Scope ForestOrConfigurationSet -Target corp.example.com
Add-ADGroupMember -Identity 'Domain Admins' -Members adm0-bob -MemberTimeToLive (New-TimeSpan -Hours 2)
Get-ADGroup 'Domain Admins' -Property member -ShowMemberTimeToLive | Select-Object -ExpandProperty member
```

مخرجات تمثيلية للسطر الأخير:

```text
<TTL=7187>,CN=adm0-bob,OU=Tier0,OU=Admin,DC=corp,DC=example,DC=com
CN=adm0-alice,OU=Tier0,OU=Admin,DC=corp,DC=example,DC=com
```

القيمة `TTL=7187` هي الثواني المتبقية قبل إزالة العضوية تلقائياً. واختبار الصومعة: محاولة دخول `adm0-alice` من `WS-114` تُسجل في وضع التدقيق حدثاً في سجل *AuthenticationPolicyFailures-DomainController*، وبعد الفرض تُرفض.

#### الأخطاء الشائعة

- **ترك مجموعات المشغلين (Account/Server/Print Operators) بأعضاء:** لها حق الدخول المحلي إلى الـ Domain Controllers وصلاحيات واسعة.
- **فرض الصومعة قبل تفعيل دعم المطالبات ودرع Kerberos** أو قبل إضافة الـ Domain Controllers وPAW إليها، فيُقفل المسؤولون.
- **منع *Access this computer from the network* عن مجموعة واسعة على الـ Domain Controllers** فتتوقف مصادقة المستخدمين والـ Group Policy.
- **فتح RDP للـ Domain Controllers من كل الشبكة الداخلية** أو من الإنترنت في Azure.
- **نسيان أن تفعيل ميزة PAM لا يمكن التراجع عنه.**

#### استكشاف الأعطال

1. مسؤول لا يستطيع الدخول بعد فرض الصومعة: راجع *AuthenticationPolicyFailures-DomainController* على الـ Domain Controller؛ والسبب غالباً أن الجهاز الذي يدخل منه ليس في الصومعة أو أن الجهاز لا يدعم درع Kerberos.
2. `Get-ADUser adm0-alice -Properties AuthenticationPolicySilo, AuthenticationPolicy` لتأكيد الإسناد.
3. رفض دخول غير متوقع: `gpresult /h` على الـ Domain Controller لرؤية حقوق المستخدم الفعلية والكائن الفائز.
4. اتصال RDP مرفوض: افحص قاعدة الجدار ونطاق العناوين وحق *Allow log on through Remote Desktop Services*.
5. العضوية المؤقتة لا تظهر: تأكد من تفعيل ميزة PAM (`Get-ADOptionalFeature -Filter *`) ومستوى الـ Forest 2016.

#### نقاط مهمة للامتحان

- حقوق المستخدم على الـ Domain Controllers في Default Domain Controllers Policy؛ أفرغ مجموعات المشغلين وقيّد RDP.
- الـ Authentication Policies وصوامعها: مستوى المجال 2012 R2، ودعم KDC والـ Client للمطالبات ودرع Kerberos، والتدقيق قبل `-Enforce`.
- PAM: عضوية مؤقتة بـ `-MemberTimeToLive`، تتطلب مستوى الـ Forest 2016، وتفعيلها لا رجعة فيه.
- الإدارة من PAW فقط، وقصر Ports الإدارة بالـ Firewall على شبكة PAW.
- مسؤولو الـ Host والـ Backup وAzure Subscription الحاوي للـ Domain Controllers هم Tier 0 فعلياً.

#### أسئلة مراجعة

1. سُرقت كلمة مرور مسؤول من الطبقة 0 عبر الـ Phishing. أي إعداد كان سيمنع استخدامها من حاسوب المهاجم داخل الشبكة؟
   <details><summary>الإجابة</summary>صومعة Authentication Policy مفروضة تسمح لحساب المسؤول بطلب TGT من أجهزة الصومعة فقط (الـ Domain Controllers وPAW)، فيُرفض طلبه من أي جهاز آخر.</details>
2. أنشأت صومعة وفرضتها مباشرة، فلم يستطع أي مسؤول الدخول. ما الخطأ المحتمل؟
   <details><summary>الإجابة</summary>عدم تفعيل *KDC support for claims, compound authentication and Kerberos armoring* على الـ Domain Controllers ودعم الـ Client على الأجهزة، أو عدم إضافة الـ Domain Controllers وPAW إلى الصومعة، أو تخطي وضع التدقيق الذي يكشف ذلك.</details>
3. تريد أن يكون المسؤول عضواً في Enterprise Admins لساعة واحدة فقط لتنفيذ تغيير. ما الطريقة في AD؟
   <details><summary>الإجابة</summary>تفعيل ميزة Privileged Access Management (مستوى الـ Forest 2016) ثم `Add-ADGroupMember -MemberTimeToLive (New-TimeSpan -Hours 1)`، فتُزال العضوية وتنتهي التذاكر تلقائياً.</details>
4. لماذا يُعد عضو Server Operators خطراً على الـ Domain Controllers؟
   <details><summary>الإجابة</summary>لأن المجموعة تملك افتراضياً حق الدخول المحلي إلى الـ Domain Controllers وإدارة خدماتها وإيقافها، ما يتيح التصعيد إلى صلاحيات الطبقة 0؛ لذلك يُوصى بإبقائها فارغة.</details>
5. كيف تسمح بإدارة الـ Domain Controllers عن بعد من أجهزة PAW فقط دون تعطيل خدمات AD للـ Clients؟
   <details><summary>الإجابة</summary>بقواعد Firewall على الـ Domain Controllers تقصر Ports الإدارة (3389 و5985/5986) على شبكة PAW، مع ترك الـ Ports الخاصة بـ DNS وKerberos وLDAP وSMB وRPC مفتوحة، إضافة إلى حق RDP لمجموعة إدارية واحدة.</details>

#### اللابات وبنك الأسئلة

- [Lab 05-01-02: عزل الطبقة 0 بصومعة الـ Authentication Policies وقيود الدخول وCredential Guard](../../../windows-server/05-security-and-troubleshooting/01-hardening-and-security-policies/labs/win-lab-05-01-02-tier0-silo-and-credential-guard/README.md) — المستوى المتوسط.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/az-802/6.2.e.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).
- [الوحدة 05-01: التقوية وSecurity Policies](../../../windows-server/05-security-and-troubleshooting/01-hardening-and-security-policies/README.md)، القسم 4 (نموذج الطبقات) للشرح بالإنجليزية.
- أقسام مرتبطة: [6.2.d تقوية الـ Domain Controllers](#topic-6.2.d)، و[6.2.g المجموعات الإدارية المدمجة](#topic-6.2.g)، و[2.1.d الوصول بسطح المكتب البعيد](02-hybrid-workloads.md#topic-2.1.d).
- Labs إضافية لهذا الموضوع: [WIN 05-01-09](../../../windows-server/05-security-and-troubleshooting/01-hardening-and-security-policies/labs/win-lab-05-01-09-domain-controller-hardening/README.md) (أساسي)، [WIN 05-01-10](../../../windows-server/05-security-and-troubleshooting/01-hardening-and-security-policies/labs/win-lab-05-01-10-dc-hardening-audit-hunt/README.md) (متقدم).

<a id="topic-6.2.f"></a>
### 6.2.f — إعداد خيارات الأمان لحسابات المستخدمين (Configure security options for user accounts)

#### الشرح

لكل حساب مستخدم في AD مجموعة خيارات تتحكم في كيف ومتى ومن أين يستطيع المصادقة، وأغلبها أعلام في السمة `userAccountControl` أو سمات مستقلة. وتظهر في *Active Directory Users and Computers* في تبويب **Account** من خصائص المستخدم، وفي Active Directory Administrative Center في قسم *Account*، وفي PowerShell عبر `Set-ADUser` و`Set-ADAccountControl`. وفهمها مهم لأن بعضها يقوّي الحساب وبعضها يفتح ثغرة خطيرة إذا فُعّل خطأ.

**خيارات الحساب (Account options):**

| الخيار | الأثر الأمني | التوصية |
|---|---|---|
| User must change password at next logon | يجبر المستخدم على كلمة يعرفها وحده | للحسابات الجديدة وبعد إعادة التعيين |
| User cannot change password | المستخدم لا يغير كلمته | نادراً؛ لا يناسب البشر |
| Password never expires | يتجاوز العمر الأقصى | فقط لحسابات خدمة قديمة لا يمكن تحويلها إلى gMSA، مع PSO وكلمة طويلة |
| Store password using reversible encryption | الكلمة قابلة للاستعادة | لا تفعّله؛ فقط لبروتوكولات قديمة جداً |
| Account is disabled | يمنع كل مصادقة | للحسابات غير المستخدمة والمغادرين |
| Smart card is required for interactive logon | الدخول التفاعلي بالبطاقة فقط، وتُضبط للحساب كلمة عشوائية | للحسابات الإدارية حيث تتوفر PKI |
| Account is sensitive and cannot be delegated | لا يمكن لأي خدمة انتحال الحساب بالتفويض | لكل حساب إداري |
| Use only Kerberos DES encryption types | يفرض تشفيراً مكسوراً | لا تفعّله أبداً |
| This account supports Kerberos AES 128 / AES 256 bit encryption | يعلن دعم AES | مفعّل للحسابات التي تحتاجه |
| Do not require Kerberos preauthentication | يتيح طلب تذكرة دون إثبات معرفة الكلمة، فيسرق المهاجم بيانات قابلة للكسر دون اتصال (AS-REP roasting) | لا تفعّله؛ ابحث عنه دورياً |

**قيود أخرى على الحساب:**

- **Logon Hours:** ساعات يُسمح فيها بالدخول. ويقابلها في GPO الإعداد *Network security: Force logoff when logon hours expire* لقطع Sessions الشبكة.
- **Log On To:** قائمة أجهزة محددة بأسمائها يُسمح للحساب بالدخول إليها (السمة `userWorkstations`)، وهي أداة بسيطة لحسابات الطوارئ أو الحسابات الخاصة.
- **Account expires:** تاريخ انتهاء، مناسب للمتعاقدين والمؤقتين.
- **Member Of وPrimary group:** عضوية المجموعات تحدد الصلاحيات؛ والتغييرات فيها تُدقق بالأحداث 4728/4732/4756.

**خيارات الأمان في الـ Group Policy المتعلقة بالحسابات:** تحت *Security Options* إعدادات مثل *Accounts: Administrator account status* و*Accounts: Rename administrator account* و*Accounts: Guest account status* (معطل) و*Accounts: Limit local account use of blank passwords to console logon only* (مفعّل)، و*Interactive logon: Do not display last signed-in* و*Machine inactivity limit* و*Message text/title for users attempting to log on*، و*Network security: Do not store LAN Manager hash value on next password change* (مفعّل). وتسري على الحسابات المحلية وSessions الأجهزة التي يُطبق عليها النهج.

**البطاقة الذكية وتدوير الأسرار:** عند تفعيل *Smart card is required* تُعيّن للحساب كلمة عشوائية لا يعرفها أحد، لكن تجزئتها تبقى ثابتة ويمكن سرقتها. ومنذ مستوى المجال 2016 يمكن تفعيل تدوير هذه الأسرار تلقائياً على مستوى الـ Domain (السمة `msDS-ExpirePasswordsOnSmartCardOnlyAccounts` على كائن الـ Domain، أو خانة تدوير أسرار NTLM المنتهية في خصائص الـ Domain في ADAC)، فتنتهي الكلمة العشوائية حسب عمر كلمة المرور وتُولد تجزئة جديدة عند الدخول.

**نظافة الحسابات:** الحسابات الخاملة والقديمة هدف سهل. استخدم `Search-ADAccount` للبحث عن الحسابات غير النشطة والمنتهية وذات الكلمات التي لا تنتهي، وعطّلها ثم انقلها قبل الحذف، وفعّل سلة محذوفات AD للتعافي.

```mermaid
flowchart TD
    N["حساب جديد"] --> A["User must change password at next logon"]
    A --> B{"نوع الحساب"}
    B -->|"إداري"| C["Sensitive and cannot be delegated<br/>Smart card required<br/>AES فقط، Protected Users"]
    B -->|"متعاقد"| D["Account expires<br/>Logon Hours / Log On To"]
    B -->|"خدمة قديمة"| E["gMSA إن أمكن<br/>وإلا Password never expires + PSO طويل"]
    C --> F["مراجعة دورية: Search-ADAccount<br/>DoesNotRequirePreAuth, PasswordNeverExpires"]
    D --> F
    E --> F
```

#### مثال عملي

تقوية الحسابات الإدارية وحسابات متعاقدين، ثم البحث عن الإعدادات الخطرة.

```powershell
# الحسابات الإدارية: لا تفويض، وبطاقة ذكية، وAES فقط
Get-ADGroupMember 'GG-Tier0-Admins' | ForEach-Object {
    Set-ADAccountControl -Identity $_ -AccountNotDelegated $true
    Set-ADUser -Identity $_ -SmartcardLogonRequired $true -KerberosEncryptionType AES128,AES256
}

# متعاقد: ينتهي الحساب بنهاية العقد، ودخول من أجهزة محددة وساعات العمل فقط
Set-ADUser -Identity ext-omar -AccountExpirationDate '2027-03-31' -LogonWorkstations 'WS-EXT01,WS-EXT02'
# ساعات الدخول تُضبط من تبويب Account > Logon Hours (السمة logonHours ثنائية)

# مراجعة الإعدادات الخطرة
Get-ADUser -Filter 'DoesNotRequirePreAuth -eq $true' | Select-Object SamAccountName
Get-ADUser -LDAPFilter '(userAccountControl:1.2.840.113556.1.4.803:=128)' | Select-Object SamAccountName   # البت 0x80: Reversible encryption
Search-ADAccount -PasswordNeverExpires -UsersOnly | Select-Object SamAccountName, Enabled
Search-ADAccount -AccountInactive -TimeSpan 90.00:00:00 -UsersOnly | Select-Object SamAccountName, LastLogonDate
```

مخرجات تمثيلية:

```text
SamAccountName
--------------
svc-oldscanner

SamAccountName Enabled
-------------- -------
svc-sql01         True
svc-oldscanner    True

SamAccountName LastLogonDate
-------------- -------------
j.doe          8/14/2026 09:12:40
```

الحساب `svc-oldscanner` لا يتطلب المصادقة المسبقة، فهو عرضة لـ AS-REP roasting؛ نصلحه بالأمر `Set-ADAccountControl -Identity svc-oldscanner -DoesNotRequirePreAuth $false` ونتحقق أن الجهاز يعمل، ونعطّل `j.doe` غير النشط منذ أكثر من 90 يوماً بعد التأكد.

#### الأخطاء الشائعة

- **تفعيل *Do not require Kerberos preauthentication*** لحل مشكلة توافق، فيصبح الحساب هدفاً سهلاً.
- **Password never expires على حسابات بشرية** لتجنب شكاوى التغيير.
- **تفعيل البطاقة الذكية دون تدوير الأسرار** والاعتقاد أن الحساب صار بلا تجزئة قابلة للسرقة.
- **نسيان *Account is sensitive and cannot be delegated*** على الحسابات الإدارية، فتستطيع خدمة مخترقة بتفويض غير مقيد انتحالها.
- **الاعتماد على *Logon Hours* لإنهاء الـ Sessions التفاعلية:** يمنع الدخول الجديد، ولا يقطع الـ Session التفاعلية الحالية تلقائياً.

#### استكشاف الأعطال

1. مستخدم لا يستطيع الدخول: `Get-ADUser <u> -Properties Enabled, LockedOut, AccountExpirationDate, PasswordExpired, LogonWorkstations` يكشف أغلب الأسباب.
2. رسالة «Your account has time restrictions»: ساعات الدخول؛ و«not allowed to log on at this computer»: قائمة Log On To.
3. خدمة فشلت بعد تفعيل *sensitive and cannot be delegated* على حسابها: هذا متوقع إذا كانت تعتمد على التفويض؛ لا تضبط الخيار لحسابات الخدمات التي تحتاج انتحالاً محكوماً.
4. حساب بطاقة ذكية لا يدخل: تحقق من شهادة المستخدم وثقة CA ومن أن الجهاز يدعم الدخول بالبطاقة.

#### نقاط مهمة للامتحان

- *Account is sensitive and cannot be delegated* (`-AccountNotDelegated`) لكل حساب إداري.
- *Do not require Kerberos preauthentication* يفتح AS-REP roasting، وDES وreversible encryption لا تُفعّل.
- *Smart card is required* يضع كلمة عشوائية، وتدويرها يتطلب مستوى المجال 2016.
- `Set-ADAccountControl` للأعلام، و`Set-ADUser` لانتهاء الحساب والأجهزة وأنواع التشفير، و`Search-ADAccount` للمراجعة.
- Logon Hours وLog On To وAccount expires أدوات تقييد للحسابات المؤقتة والخاصة.

#### أسئلة مراجعة

1. أداة اختبار اختراق استخرجت بيانات قابلة للكسر لحساب دون معرفة كلمته ودون أي صلاحيات. أي خيار في الحساب مسؤول غالباً؟
   <details><summary>الإجابة</summary>*Do not require Kerberos preauthentication*، الذي يسمح بطلب رد AS مشفر بمفتاح المستخدم دون إثبات معرفة الكلمة، فيُكسر دون اتصال (AS-REP roasting).</details>
2. تريد منع Application Server بتفويض غير مقيد من انتحال حسابات المسؤولين. ما الإعداد على الحسابات؟
   <details><summary>الإجابة</summary>*Account is sensitive and cannot be delegated*، أو إضافتها إلى Protected Users التي تمنع التفويض أيضاً.</details>
3. متعاقد يعمل ستة أشهر من جهازين فقط. ما الخيارات المناسبة؟
   <details><summary>الإجابة</summary>*Account expires* بتاريخ نهاية العقد، و*Log On To* بالجهازين، ويمكن إضافة *Logon Hours* لساعات العمل.</details>
4. فعّلت *Smart card is required* لحسابات المسؤولين. هل اختفت تجزئة NTLM لهم؟
   <details><summary>الإجابة</summary>لا؛ يُعيّن لهم سر عشوائي له تجزئة NTLM ثابتة يمكن سرقتها واستخدامها. الحل تفعيل تدوير الأسرار المنتهية (مستوى المجال 2016) لتتغير دورياً.</details>
5. كيف تجد كل الحسابات التي لا تنتهي كلمة مرورها؟
   <details><summary>الإجابة</summary>`Search-ADAccount -PasswordNeverExpires -UsersOnly`، ثم مراجعة كل حساب: تحويل حسابات الخدمة إلى gMSA، وإزالة الخيار عن الحسابات البشرية.</details>

#### اللابات وبنك الأسئلة

- [Lab 02-02-02: أتمتة دورة حياة الهوية من بيانات الموارد البشرية ونظافة الحسابات القديمة](../../../windows-server/02-active-directory/02-ous-users-and-groups/labs/win-lab-02-02-02-identity-lifecycle-automation/README.md) — المستوى المتوسط.
- [Lab 05-02-02: الـ Password Policies وخيارات أمان الحسابات وتقييد NTLM](../../../windows-server/05-security-and-troubleshooting/02-authentication-and-kerberos/labs/win-lab-05-02-02-password-policy-and-ntlm-restriction/README.md) — المستوى المتوسط.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/az-802/6.2.f.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).
- [الوحدة 02-02: الـ OUs والمستخدمون والمجموعات](../../../windows-server/02-active-directory/02-ous-users-and-groups/README.md) للشرح بالإنجليزية.
- أقسام مرتبطة: [1.3.a مستخدمو AD DS ومجموعاته](01-ad-ds.md#topic-1.3.a)، و[1.3.c حسابات الخدمات](01-ad-ds.md#topic-1.3.c)، و[6.2.c Protected Users](#topic-6.2.c).
- Labs إضافية لهذا الموضوع: [WIN 05-01-09](../../../windows-server/05-security-and-troubleshooting/01-hardening-and-security-policies/labs/win-lab-05-01-09-domain-controller-hardening/README.md) (أساسي)، [WIN 05-01-10](../../../windows-server/05-security-and-troubleshooting/01-hardening-and-security-policies/labs/win-lab-05-01-10-dc-hardening-audit-hunt/README.md) (متقدم).

<a id="topic-6.2.g"></a>
### 6.2.g — إعداد خيارات الأمان للمجموعات الإدارية المدمجة (Configure security options for built-in administrative groups)

#### الشرح

ينشئ AD DS عند بناء الـ Forest والـ Domain مجموعات إدارية مدمجة بصلاحيات واسعة جداً. وأغلب الاختراقات الكبيرة تنتهي بأن يصبح المهاجم عضواً في إحداها أو يسرق بيانات اعتماد عضو فيها. ولذلك فإن «خيارات الأمان» لهذه المجموعات تعني ثلاثة أشياء: **من يكون عضواً** (وأقل عدد ممكن)، و**أين يُسمح لأعضائها بالدخول**، و**كيف تُراقب العضوية**.

**المجموعات الأساسية ومستواها:**

| المجموعة | النطاق والمكان | الصلاحية | التوصية |
|---|---|---|---|
| Enterprise Admins | عامة (Universal) في الـ Forest Root Domain فقط | تحكم كامل في الـ Forest كلها | فارغة دائماً، يُضاف إليها مؤقتاً عند الحاجة (إضافة Domain، تغيير على مستوى الـ Forest) |
| Schema Admins | عامة في الـ Root Domain فقط | تعديل المخطط | فارغة دائماً إلا أثناء توسيع المخطط |
| Domain Admins | عامة على مستوى الـ Domain (Global) | تحكم كامل في الـ Domain، وعضو في Administrators على كل جهاز منضم | عدد قليل جداً من حسابات الطبقة 0، يفضل بعضوية مؤقتة |
| Administrators (Builtin) | محلية للـ Domain (Domain local) | تحكم كامل في الـ Domain Controllers والدليل | تحتوي DA وEA وحساب المسؤول المدمج فقط |
| Account Operators | Builtin | إنشاء وتعديل معظم الحسابات والدخول المحلي إلى الـ Domain Controllers | فارغة |
| Server Operators | Builtin | إدارة الـ Domain Controllers (خدمات، مشاركات، نسخ، إيقاف) | فارغة |
| Backup Operators | Builtin | نسخ واستعادة أي ملف على الـ Domain Controller، ومنها NTDS.dit | فارغة أو حسابات نسخ محمية كالطبقة 0 |
| Print Operators | Builtin | إدارة الطابعات وتحميل برامج تشغيل على الـ Domain Controllers | فارغة |
| DnsAdmins | محلية للـ Domain | إدارة DNS Server؛ وقد وثّق باحثون أمنيون أنها تستطيع جعل خدمة DNS على DC تحمّل مكتبة إضافية تعمل بصلاحيات SYSTEM | أعضاء قليلون ومعاملتهم كطبقة 0 |
| Group Policy Creator Owners | عامة | إنشاء كائنات GPO | محدودة، والربط بحاجة إلى صلاحية منفصلة |

والمجموعات المحمية (Protected groups) منها تحمي أعضاءها آلية **AdminSDHolder**: كل 60 دقيقة تقريباً تعيد عملية SDProp قائمة الأذونات على حسابات الأعضاء إلى نسخة الـ Template، وتضع على الحسابات `adminCount = 1`، فلا يصلح التفويض العادي لإدارتها ([6.2.h](#topic-6.2.h)).

**حساب Administrator المدمج (RID 500):** يملك صلاحيات كاملة ولا تقفله الـ Account Lockout Policy تقليدياً، ولذلك يصبح هدفاً للتخمين. التوصيات: كلمة طويلة جداً محفوظة بأمان للطوارئ، وتفعيل *Account is sensitive and cannot be delegated*، و*Smart card is required* حيث يمكن، ومنعه بالـ Group Policy من الدخول إلى الـ Servers الأعضاء ومحطات العمل، ومراقبة استخدامه. وإعادة تسميته لا تحمي كثيراً لأن الـ SID ثابت، لكنها تقلل الهجمات الآلية البسيطة.

**تقييد أماكن الدخول بالـ Group Policy:** في كائن GPO مرتبط بوحدات الـ Servers الأعضاء ومحطات العمل، تُضاف Enterprise Admins وDomain Admins (ومجموعات الطبقة 0 المخصصة) إلى حقوق المستخدم: *Deny access to this computer from the network*، و*Deny log on as a batch job*، و*Deny log on as a service*، و*Deny log on locally*، و*Deny log on through Remote Desktop Services*. ولا تُضف مجموعة Administrators المدمجة إلى هذه الحقوق في GPO للأجهزة الأعضاء: معرّفها المعروف `S-1-5-32-544` هو نفسه معرّف مجموعة Administrators المحلية على كل جهاز، فيُمنع كل المسؤولين المحليين ومنهم حساب LAPS. بذلك لا تُكتب بيانات اعتماد الطبقة 0 على أجهزة الطبقات الأدنى، ولا يمكن سرقتها منها. وتُدار الأجهزة الأعضاء بمجموعات منفصلة لكل طبقة.

**التحكم بالعضوية:** عضوية المجموعات المحلية على الـ Servers (مثل Administrators المحلية) تُفرض بـ *Restricted Groups* (يستبدل العضوية كاملة) أو بتفضيلات *Local Users and Groups* (إضافة وحذف محددان). وعضوية مجموعات الـ Domain الحساسة تراقب بالتدقيق المتقدم (*Audit Security Group Management*): الأحداث 4728 (إضافة إلى مجموعة عامة Global)، و4732 (محلية)، و4756 (Universal)، وما يقابلها للإزالة. ومع ميزة PAM يمكن جعل العضوية مؤقتة ([6.2.e](#topic-6.2.e)). وتُضاف الحسابات البشرية في هذه المجموعات إلى Protected Users ([6.2.c](#topic-6.2.c)).

```mermaid
flowchart LR
    EA["Enterprise Admins<br/>فارغة"] --> ADM["Administrators (Builtin)"]
    DA["Domain Admins<br/>2-4 حسابات Tier 0"] --> ADM
    OPS["Account/Server/Print/Backup Operators<br/>فارغة"] -.-> DC["وحدات التحكم"]
    ADM --> DC
    DA -.->|"Deny log on (GPO)"| T1["خوادم Tier 1 ومحطات العمل"]
    EA -.->|"Deny log on (GPO)"| T1
    T1A["GG-Tier1-ServerAdmins"] --> T1
```

#### مثال عملي

مراجعة عضوية المجموعات الإدارية، وإفراغ مجموعات المشغلين، وتقييد الحساب المدمج.

```powershell
$groups = 'Enterprise Admins','Schema Admins','Domain Admins','Administrators',
          'Account Operators','Server Operators','Backup Operators','Print Operators','DnsAdmins'
foreach ($g in $groups) {
    $m = Get-ADGroupMember -Identity $g -Recursive -ErrorAction SilentlyContinue
    [pscustomobject]@{ Group = $g; Count = @($m).Count; Members = ($m.SamAccountName -join ', ') }
}

# إفراغ Server Operators بعد التأكد من عدم الحاجة
Get-ADGroupMember 'Server Operators' | ForEach-Object { Remove-ADGroupMember 'Server Operators' -Members $_ -Confirm:$false }

# الحساب المدمج: لا تفويض، وبطاقة ذكية
$admin = Get-ADUser -Filter * | Where-Object { $_.SID -like '*-500' }
Set-ADAccountControl -Identity $admin -AccountNotDelegated $true
Set-ADUser -Identity $admin -SmartcardLogonRequired $true

# الحسابات التي تحمل adminCount=1 (أعضاء حاليون أو سابقون في مجموعات محمية)
Get-ADUser -Filter 'adminCount -eq 1' | Select-Object SamAccountName, Enabled
```

مخرجات تمثيلية:

```text
Group             Count Members
-----             ----- -------
Enterprise Admins     0
Schema Admins         0
Domain Admins         3 Administrator, adm0-alice, adm0-bob
Administrators        3 Administrator, adm0-alice, adm0-bob
Account Operators     0
Server Operators      1 it-ahmed
Backup Operators      1 svc-backup
Print Operators       0
DnsAdmins             1 adm1-dnsteam
```

نتائج تحتاج إجراء: `it-ahmed` في Server Operators يُزال، و`svc-backup` يُعامل كأصل من الطبقة 0، و`adm1-dnsteam` من الطبقة 1 في DnsAdmins يمثل طريق تصعيد إلى الطبقة 0 فيُراجع. ثم نضيف Enterprise Admins وDomain Admins إلى حقوق *Deny* في GPO `SEC-Deny-Tier0-On-Tier1` المرتبط بوحدات الـ Servers الأعضاء ومحطات العمل.

#### الأخطاء الشائعة

- **أعضاء دائمون في Enterprise Admins أو Schema Admins.**
- **إضافة حسابات خدمات إلى Domain Admins** لأن «التطبيق يحتاج صلاحيات»؛ ابحث عن الصلاحيات الفعلية وفوّضها.
- **الاستهانة بـ Backup Operators وDnsAdmins وPrint Operators:** كلها طرق معروفة للتصعيد إلى الـ Domain Controller.
- **الدخول بحساب Domain Admin إلى محطة عمل للدعم** فتبقى بيانات اعتماده هناك.
- **الاعتماد على إعادة تسمية Administrator** وحدها حماية.
- **إزالة حساب من مجموعة محمية دون معالجة `adminCount`** والأذونات الموروثة المعطلة عليه.

#### استكشاف الأعطال

1. مسؤول لم يعد يستطيع الدخول إلى Server عضو بعد نهج الرفض: هذا المقصود؛ يُستخدم حساب الطبقة 1 المخصص.
2. التفويض لا يعمل على حساب كان عضواً سابقاً في مجموعة محمية: `adminCount = 1` والوراثة معطلة؛ أعد تفعيل الوراثة واضبط `adminCount` بعد التأكد أنه لم يعد عضواً.
3. تغيير مفاجئ في العضوية: ابحث في سجلات الأمان على الـ Domain Controllers عن 4728/4732/4756 ومن نفذها.
4. `gpresult` على الـ Server العضو لتأكيد وصول حقوق *Deny*.

#### نقاط مهمة للامتحان

- Enterprise Admins وSchema Admins في الـ Root Domain فقط وتبقى فارغة؛ Domain Admins قليلة جداً.
- مجموعات المشغلين (Account/Server/Print/Backup Operators) فارغة لأنها تملك وصولاً إلى الـ Domain Controllers.
- حقوق *Deny* الخمسة لـ EA وDA على الـ Servers الأعضاء ومحطات العمل (لا تُضف Administrators المدمجة لأن SID‏ S-1-5-32-544 هو نفسه المحلي).
- الحساب المدمج RID 500: sensitive and cannot be delegated، وبطاقة ذكية، ومنع الدخول خارج الـ Domain Controllers.
- AdminSDHolder/SDProp كل 60 دقيقة وadminCount=1؛ وتدقيق 4728/4732/4756.

#### أسئلة مراجعة

1. لماذا يُعد عضو في Backup Operators خطراً على الـ Domain كله؟
   <details><summary>الإجابة</summary>لأنه يستطيع الدخول إلى الـ Domain Controllers ونسخ أي ملف متجاوزاً الأذونات، ومنها NTDS.dit وخلية SYSTEM، فيستخرج تجزئات كل الحسابات.</details>
2. ما الإعدادات التي تمنع أعضاء Domain Admins من الدخول إلى محطات العمل؟
   <details><summary>الإجابة</summary>حقوق المستخدم في GPO مرتبط بوحدة محطات العمل: Deny access from network، وDeny log on as batch job، وas a service، وlocally، وthrough Remote Desktop Services.</details>
3. فوّضت مكتب الدعم بإعادة تعيين كلمات المرور في OU، لكنه لا يستطيع ذلك لحساب في الوحدة نفسها. ما السبب المحتمل؟
   <details><summary>الإجابة</summary>الحساب عضو (أو كان عضواً) في مجموعة محمية، فتعيد SDProp أذوناته إلى الـ AdminSDHolder Template وتعطل الوراثة، فلا يصل إليه التفويض الموروث من الوحدة.</details>
4. فريق DNS من الطبقة 1 عضو في DnsAdmins. ما المشكلة؟
   <details><summary>الإجابة</summary>DnsAdmins تستطيع جعل خدمة DNS على الـ Domain Controller تحمّل مكتبة بصلاحيات SYSTEM، فهي طريق تصعيد إلى الطبقة 0؛ يجب معاملة أعضائها كطبقة 0 أو تقليصها.</details>
5. أي أحداث تراقب إضافة عضو إلى Domain Admins؟
   <details><summary>الإجابة</summary>الحدث 4728 (إضافة عضو إلى مجموعة أمان عامة Global) في سجل الأمان على الـ Domain Controllers، مع تفعيل *Audit Security Group Management*.</details>

#### اللابات وبنك الأسئلة

- [Lab 05-01-02: عزل الطبقة 0 بصومعة الـ Authentication Policies وقيود الدخول وCredential Guard](../../../windows-server/05-security-and-troubleshooting/01-hardening-and-security-policies/labs/win-lab-05-01-02-tier0-silo-and-credential-guard/README.md) — المستوى المتوسط.
- [Lab 02-02-03: تدقيق الوصول المميز: التفويض وPSO وProtected Users وAdminSDHolder](../../../windows-server/02-active-directory/02-ous-users-and-groups/labs/win-lab-02-02-03-privileged-access-audit/README.md) — المستوى المتقدم.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/az-802/6.2.g.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).
- [الوحدة 05-01: التقوية وSecurity Policies](../../../windows-server/05-security-and-troubleshooting/01-hardening-and-security-policies/README.md) و[الوحدة 02-02: المستخدمون والمجموعات](../../../windows-server/02-active-directory/02-ous-users-and-groups/README.md) للشرح بالإنجليزية.
- أقسام مرتبطة: [1.3.a مستخدمو AD DS ومجموعاته](01-ad-ds.md#topic-1.3.a)، و[6.2.e تقييد الوصول إلى الـ Domain Controllers](#topic-6.2.e)، و[6.2.h تفويض الإدارة](#topic-6.2.h).
- Labs إضافية لهذا الموضوع: [WIN 05-01-09](../../../windows-server/05-security-and-troubleshooting/01-hardening-and-security-policies/labs/win-lab-05-01-09-domain-controller-hardening/README.md) (أساسي).

<a id="topic-6.2.h"></a>
### 6.2.h — إدارة التفويض في AD (Manage AD delegation)

#### الشرح

**التفويض (Delegation)** في AD يعني منح مجموعة صلاحية إدارية محددة على جزء محدد من الدليل دون منحها عضوية مجموعة إدارية واسعة. فمكتب الدعم يحتاج إعادة تعيين كلمات المرور وفتح الحسابات المقفلة لمستخدمي فرعه، لا أن يصبح Domain Admin. وهذا تطبيق مباشر لمبدأ أقل صلاحية (Least privilege)، وهو ما يجعل تصميم **الـ OU** مهماً: نصمم الوحدات حسب من يديرها، لأن التفويض يُمنح على الوحدة ويُورث لما تحتها.

**كيف يعمل:** كل كائن في AD له واصف أمان (Security descriptor) فيه ACL (DACL) من إدخالات (ACE). والتفويض هو إضافة إدخالات تسمح لمجموعة بإجراء معين، وتحدد في كل إدخال:

- **الإذن:** عام (Read وWrite وCreate/Delete child وFull Control)، أو على سمة محددة (Write `telephoneNumber`)، أو **حق موسّع (Extended right)** مثل *Reset Password*.
- **نوع الكائن المستهدف:** كل الكائنات، أو كائنات المستخدم فقط، أو الكمبيوتر، أو المجموعة.
- **مجال الوراثة:** هذا الكائن فقط، أو هذا الكائن وكل ما تحته، أو الكائنات الفرعية من نوع معين فقط.

**الأدوات:**

- **Delegation of Control Wizard** في ADUC (زر يمين على الوحدة > *Delegate Control*): مهام جاهزة مثل *Reset user passwords and force password change at next logon*، و*Create, delete, and manage user accounts*، و*Modify the membership of a group*، و*Manage Group Policy links*، و*Join a computer to the domain* (تظهر عند تشغيل المعالج على جذر الـ Domain)، أو مهمة مخصصة. لكن المعالج **لا يملك زر تراجع**؛ إزالة التفويض تكون من *Properties > Security > Advanced* (مع تفعيل *View > Advanced Features*).
- **dsacls** في الـ CLI لعرض الأذونات ومنحها وإزالتها بدقة.
- **PowerShell** عبر محرك `AD:` مع `Get-Acl` و`Set-Acl` وفئة `ActiveDirectoryAccessRule` للأتمتة والمراجعة.
- **تفويض الـ Group Policy** من تبويب *Delegation* في GPMC: من ينشئ GPO، ومن يعدّل كائناً محدداً، ومن يربط النهج بوحدة، ومن يشغّل RSoP.
- **تفويض إدارة الـ Server** خارج AD: JEA في PowerShell ([2.1.b](02-hybrid-workloads.md#topic-2.1.b)) وفصل أدوار مسؤول RODC ([1.1.c](01-ad-ds.md#topic-1.1.c)).

**التصميم الجيد:**

- فوّض لمجموعات لا لأفراد، وفق AGDLP: مجموعة محلية للـ Domain تحمل الإذن (`DL-Helpdesk-Sales-ResetPwd`) وتضم مجموعة عامة للأشخاص.
- امنح الحد الأدنى: إعادة تعيين كلمة المرور تحتاج الحق الموسّع *Reset Password* وكتابة `pwdLastSet` (لإجبار التغيير عند الدخول)؛ وفتح القفل يحتاج كتابة `lockoutTime`. لا داعي لـ Full Control.
- لا تفوّض على جذر الـ Domain أو على الـ Containers الخاصة بالنظام إلا لضرورة.
- **AdminSDHolder:** الحسابات الأعضاء في المجموعات المحمية لا ترث التفويض من وحداتها، لأن SDProp يعيد أذوناتها كل 60 دقيقة إلى الـ Template في `CN=AdminSDHolder,CN=System`. وهذا مقصود: مكتب الدعم لا يجب أن يعيد تعيين كلمة مرور Domain Admin. ولا تعدّل الـ AdminSDHolder Template لتوسيع الصلاحيات.
- راجع التفويضات دورياً: التفويضات القديمة المنسية طرق تصعيد مفضلة للمهاجمين، وكذلك أذونات مثل *GenericAll* و*WriteDACL* و*WriteOwner* على كائنات حساسة.

| الصلاحية المطلوبة | الإدخال الأدنى |
|---|---|
| إعادة تعيين كلمة المرور | Extended right *Reset Password* + Write `pwdLastSet` على كائنات User |
| فتح الحساب المقفل | Write `lockoutTime` على كائنات User |
| ضم أجهزة إلى الـ Domain في وحدة | Create/Delete Computer objects على الوحدة + أذونات الكتابة على كائنات Computer الفرعية |
| إدارة عضوية مجموعات محددة | Write `member` على كائنات Group في الوحدة |

```mermaid
flowchart TD
    P["أفراد مكتب الدعم"] --> GG["GG-Helpdesk-Sales<br/>(عامة)"]
    GG --> DL["DL-Helpdesk-Sales-ResetPwd<br/>(محلية للمجال)"]
    DL -->|"ACE: Reset Password + Write pwdLastSet/lockoutTime<br/>Descendant User objects"| OU["OU=Sales,OU=Users"]
    OU --> U1["مستخدم عادي: يرث التفويض"]
    OU --> U2["عضو Domain Admins: adminCount=1<br/>لا يرث (AdminSDHolder)"]
```

#### مثال عملي

تفويض مكتب دعم فرع المبيعات بإعادة تعيين كلمات المرور وفتح الحسابات المقفلة فقط، ثم مراجعة التفويض.

```powershell
$ou = 'OU=Sales,OU=Users,DC=corp,DC=example,DC=com'
New-ADGroup -Name 'DL-Helpdesk-Sales-ResetPwd' -GroupScope DomainLocal -GroupCategory Security -Path 'OU=Groups,DC=corp,DC=example,DC=com'
Add-ADGroupMember -Identity 'DL-Helpdesk-Sales-ResetPwd' -Members 'GG-Helpdesk-Sales'
```

```text
dsacls "OU=Sales,OU=Users,DC=corp,DC=example,DC=com" /I:S /G "CORP\DL-Helpdesk-Sales-ResetPwd:CA;Reset Password;user"
dsacls "OU=Sales,OU=Users,DC=corp,DC=example,DC=com" /I:S /G "CORP\DL-Helpdesk-Sales-ResetPwd:WP;pwdLastSet;user"
dsacls "OU=Sales,OU=Users,DC=corp,DC=example,DC=com" /I:S /G "CORP\DL-Helpdesk-Sales-ResetPwd:WP;lockoutTime;user"
```

`/I:S` يعني الوراثة للكائنات الفرعية فقط، و`CA` حق التحكم (Control access) للحق الموسّع، و`WP` كتابة الخاصية، و`user` نوع الكائن الذي يُطبق عليه. ثم المراجعة:

```powershell
(Get-Acl "AD:$ou").Access |
    Where-Object IdentityReference -like '*Helpdesk*' |
    Select-Object IdentityReference, ActiveDirectoryRights, ObjectType, InheritedObjectType, InheritanceType
```

مخرجات تمثيلية:

```text
IdentityReference                  ActiveDirectoryRights ObjectType                           InheritedObjectType                  InheritanceType
-----------------                  --------------------- ----------                           -------------------                  ---------------
CORP\DL-Helpdesk-Sales-ResetPwd    ExtendedRight         00299570-246d-11d0-a768-00aa006e0529 bf967aba-0de6-11d0-a285-00aa003049e2 Descendents
CORP\DL-Helpdesk-Sales-ResetPwd    WriteProperty         bf967a0a-0de6-11d0-a285-00aa003049e2 bf967aba-0de6-11d0-a285-00aa003049e2 Descendents
CORP\DL-Helpdesk-Sales-ResetPwd    WriteProperty         28630ebf-41d5-11d1-a9c1-0000f80367c1 bf967aba-0de6-11d0-a285-00aa003049e2 Descendents
```

المعرّفات هي GUIDs الحق الموسّع *Reset Password* وسمتي `pwdLastSet` و`lockoutTime` وصنف `user`. والاختبار: عضو مكتب الدعم يعيد تعيين كلمة مستخدم عادي في الوحدة بنجاح، ويفشل مع حساب إداري موجود فيها، وهذا السلوك الصحيح.

#### الأخطاء الشائعة

- **منح Full Control على الوحدة** لأنه «أسرع».
- **التفويض لأفراد** بدلاً من مجموعات، فتصعب المراجعة عند تغير الوظائف.
- **استخدام المعالج ثم البحث عن «إلغاء التفويض»:** لا يوجد؛ يجب إزالة الإدخالات يدوياً، ولذلك وثّق كل تفويض.
- **تعديل الـ AdminSDHolder Template** ليستطيع مكتب الدعم إدارة المسؤولين، فيُمنح فعلياً طريقاً إلى الطبقة 0.
- **وضع حسابات إدارية في وحدات المستخدمين العاديين** ثم التفاجؤ بسلوك مختلف بسبب AdminSDHolder؛ ضعها في وحدة إدارية منفصلة.
- **نسيان أن «Join a computer to the domain» مسموح افتراضياً لكل مستخدم موثق حتى 10 أجهزة** (السمة `ms-DS-MachineAccountQuota`)؛ اجعلها 0 وفوّض الضم صراحةً.

#### استكشاف الأعطال

1. التفويض لا يعمل: في *Advanced Security Settings* > *Effective Access* اختر المستخدم وتحقق من الإذن الفعلي على الكائن الهدف.
2. يعمل مع معظم الحسابات ويفشل مع بعضها: افحص `adminCount` والوراثة على الحساب المستهدف.
3. `dsacls <DN>` لعرض كل الأذونات، وابحث عن إدخالات Deny أو وراثة معطلة.
4. التغييرات لا تظهر فوراً في فرع بعيد: انتظر الـ Replication أو نفّذ على الـ Domain Controller نفسه.
5. للمراجعة الشاملة صدّر قوائم ACL للوحدات بـ Script وقارنها بالتوثيق دورياً.

#### نقاط مهمة للامتحان

- التفويض بـ Delegation of Control Wizard أو dsacls أو PowerShell؛ المعالج بلا تراجع.
- فوّض لمجموعات محلية للـ Domain على الـ OUs، بأقل إذن (Reset Password + pwdLastSet، وlockoutTime لفتح القفل).
- AdminSDHolder/SDProp يمنع وراثة التفويض على أعضاء المجموعات المحمية كل 60 دقيقة.
- *Effective Access* لتشخيص الصلاحيات الفعلية؛ و`ms-DS-MachineAccountQuota` يسمح افتراضياً بضم 10 أجهزة.
- تفويض GPO من تبويب Delegation في GPMC، وتفويض إدارة الـ Servers بـ JEA.

#### أسئلة مراجعة

1. تريد أن يفتح مكتب الدعم الحسابات المقفلة فقط دون إعادة تعيين كلماتها. ما الإذن الأدنى؟
   <details><summary>الإجابة</summary>Write Property على السمة `lockoutTime` لكائنات User في الوحدة (وراثة للكائنات الفرعية)، دون الحق الموسّع Reset Password.</details>
2. استخدمت المعالج لتفويض خاطئ لمجموعة. كيف تتراجع؟
   <details><summary>الإجابة</summary>من ADUC مع *Advanced Features*: خصائص الوحدة > Security > Advanced، وحذف الإدخالات التي تخص المجموعة، أو بالأمر `dsacls <DN> /R <group>`؛ لا يوجد تراجع في المعالج.</details>
3. لماذا لا يستطيع مكتب الدعم المفوض على `OU=IT` إعادة تعيين كلمة حساب عضو في Domain Admins موجود في الوحدة نفسها؟
   <details><summary>الإجابة</summary>لأن SDProp يطبق الـ AdminSDHolder Template على أعضاء المجموعات المحمية ويعطل الوراثة، فلا يصل التفويض الموروث من الوحدة إلى هذا الحساب، وهذا سلوك أمني مقصود.</details>
4. مستخدم عادي ضم 8 أجهزة إلى الـ Domain دون أي تفويض. كيف أمكنه ذلك وكيف تمنعه؟
   <details><summary>الإجابة</summary>لأن `ms-DS-MachineAccountQuota` يسمح افتراضياً لكل مستخدم موثق بإنشاء 10 حسابات كمبيوتر؛ اضبطه على 0 وفوّض الضم لمجموعة محددة على وحدة الأجهزة.</details>
5. ما الأداة التي تريك هل يملك مستخدم معين فعلاً إذن تعديل سمة على كائن؟
   <details><summary>الإجابة</summary>تبويب *Effective Access* في *Advanced Security Settings* للكائن، الذي يحسب الإذن الفعلي من كل العضويات والوراثة وإدخالات المنع.</details>

#### اللابات وبنك الأسئلة

- [Lab 02-02: تصميم الوحدات والمستخدمين بالجملة ومجموعات AGDLP والتفويض وgMSA وسلة المحذوفات](../../../windows-server/02-active-directory/02-ous-users-and-groups/labs/win-lab-02-02-ou-delegation-gmsa/README.md) — المستوى الأساسي.
- [Lab 02-02-03: تدقيق الوصول المميز: مراجعة التفويض وPSO وProtected Users وAdminSDHolder](../../../windows-server/02-active-directory/02-ous-users-and-groups/labs/win-lab-02-02-03-privileged-access-audit/README.md) — المستوى المتقدم.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/az-802/6.2.h.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).
- [الوحدة 02-02: الـ OUs والمستخدمون والمجموعات](../../../windows-server/02-active-directory/02-ous-users-and-groups/README.md) للشرح بالإنجليزية.
- أقسام مرتبطة: [1.3.a مستخدمو AD DS ومجموعاته](01-ad-ds.md#topic-1.3.a)، و[2.1.b JEA](02-hybrid-workloads.md#topic-2.1.b)، و[6.2.g المجموعات الإدارية المدمجة](#topic-6.2.g).
- Labs إضافية لهذا الموضوع: [WIN 02-02-05](../../../windows-server/02-active-directory/02-ous-users-and-groups/labs/win-lab-02-02-05-delegation-and-protected-users-rollout/README.md) (متوسط).

<a id="topic-6.2.i"></a>
### 6.2.i — إدارة بروتوكولات المصادقة وطرقها في AD DS (Manage authentication protocols and methods for AD DS)

#### الشرح

يدعم AD DS بروتوكولين رئيسيين للمصادقة: **Kerberos** وهو الافتراضي والمفضل، و**NTLM** وهو البديل القديم الذي يُستخدم عندما لا يمكن استخدام Kerberos. وفوقهما طرق لإثبات الهوية: كلمة المرور، والبطاقة الذكية والشهادات، وWindows Hello for Business، والمصادقة الهجينة مع Microsoft Entra ID. وإدارة هذا الموضوع تعني: فهم متى يُستخدم كل بروتوكول، وتقوية Kerberos، وتقليص NTLM حتى إيقافه، واختيار طرق مصادقة أقوى من كلمة المرور.

**Kerberos v5:** يعتمد على طرف ثالث موثوق هو مركز توزيع المفاتيح (KDC) على كل Domain Controller. الخطوات: (1) **AS-REQ/AS-REP**: يثبت المستخدم معرفة كلمته بالمصادقة المسبقة (طابع زمني مشفر بمفتاحه)، فيحصل على **TGT** مشفر بمفتاح `krbtgt`؛ (2) **TGS-REQ/TGS-REP**: يقدم TGT ويطلب تذكرة خدمة لاسم خدمة (**SPN**) مثل `MSSQLSvc/sql01.corp.example.com:1433`؛ (3) **AP-REQ**: يقدم تذكرة الخدمة للـ Server. شروطه: وجود SPN صحيح ووحيد لحساب الخدمة، وفارق ساعة لا يتجاوز 5 دقائق، والوصول بالاسم لا بعنوان IP (افتراضياً؛ دعم Kerberos لعناوين IP يحتاج SPN بالعنوان وإعداداً على الـ Client)، وتوافق أنواع التشفير. وأنواع التشفير تُضبط بالإعداد *Network security: Configure encryption types allowed for Kerberos* والسمة `msDS-SupportedEncryptionTypes`؛ والهدف AES فقط. وفي Windows Server 2025 لم يعد KDC يصدر TGT بتشفير RC4، ولم يعد يحترم مفتاح السجل القديم لأنواع التشفير، فيُضبط ذلك بالـ Group Policy. **درع Kerberos (FAST)** يحمي تبادل AS بقناة مشفرة ويلزم للمطالبات والـ Authentication Policies ([6.2.e](#topic-6.2.e)).

**تفويض Kerberos:** يسمح لخدمة بانتحال المستخدم أمام خدمة أخرى. **غير المقيد (Unconstrained)** خطير لأن الخدمة تتلقى TGT المستخدم؛ **المقيد (Constrained)** يحدد الخدمات الهدف على حساب الخدمة الأمامية؛ **المبني على المورد (RBCD)** يُضبط على الخدمة الخلفية (`PrincipalsAllowedToDelegateToAccount`) ولا يحتاج صلاحيات Domain Admin، وهو المفضل حديثاً.

**NTLM:** بروتوكول تحدٍ واستجابة لا يحتاج Domain Controller وسيطاً للتذكرة، ويُستخدم عند الوصول بعنوان IP، أو لأجهزة خارج الـ Domain، أو عند غياب SPN. ضعفه أنه عرضة لتمرير التجزئة والترحيل (Relay). يُضبط مستواه بالإعداد *Network security: LAN Manager authentication level* (القيم 0 إلى 5، والمطلوب **5: Send NTLMv2 response only. Refuse LM & NTLM**)، ويُمنع تخزين تجزئة LM. وتذكر قائمة الميزات المزالة لدى Microsoft أن NTLMv1 أزيل بدءاً من Windows 11 24H2 وWindows Server 2025، وأن NTLM عموماً (v1 وv2) ميزة مُهملة (Deprecated) في طريق الإيقاف التدريجي؛ لذلك لا تبنِ أي اعتماد جديد عليه.

**خطة تقليص NTLM (تدقيق ← تقييد ← منع):** تحت *Security Options > Network security: Restrict NTLM*: (1) على الـ Domain Controllers *Audit NTLM authentication in this domain* = Enable all، وعلى الـ Servers *Audit Incoming NTLM Traffic* = Enable auditing for all accounts؛ (2) جمع الأحداث من سجل *Microsoft-Windows-NTLM/Operational* أسابيع؛ (3) إصلاح التطبيقات (SPN، الأسماء بدل العناوين)؛ (4) إضافة استثناءات *Add server exceptions in this domain*، ثم *Restrict NTLM: NTLM authentication in this domain* = Deny بالنطاق المطلوب. ويمنع توقيع SMB وتوقيع LDAP وربط القناة هجمات الترحيل في الأثناء.

**طرق المصادقة:**

| الطريقة | آلية العمل في AD | ملاحظات |
|---|---|---|
| كلمة المرور | Kerberos أو NTLM | الأضعف؛ تُقوّى بالطول والحظر ([6.2.a](#topic-6.2.a)، [6.2.b](#topic-6.2.b)) |
| البطاقة الذكية / الشهادة | Kerberos PKINIT بشهادة من AD CS | خيار *Smart card is required*؛ وبعد تحديثات ربط الشهادات القوي (Strong certificate mapping، KB5014754) أصبحت الـ Domain Controllers تفرض ربطاً قوياً للشهادة بالحساب (مثل امتداد SID في الشهادة) |
| Windows Hello for Business | مفتاح أو شهادة مرتبطة بالجهاز (TPM)؛ في البيئة الهجينة نموذج Cloud Kerberos trust أو Key trust أو Certificate trust | بلا كلمة مرور، مقاوم للـ Phishing |
| هجين مع Entra ID | مزامنة تجزئة كلمة المرور (PHS) أو المصادقة العابرة (PTA) أو الاتحاد (AD FS) | تتيح MFA والوصول المشروط للتطبيقات السحابية |
| حسابات الخدمات المُدارة (gMSA) | كلمة 240 بايت يديرها AD | بديل حسابات الخدمة بكلمة ثابتة ([1.3.c](01-ad-ds.md#topic-1.3.c)) |

```mermaid
sequenceDiagram
    participant C as "العميل (alice)"
    participant K as "KDC على DC01"
    participant S as "SQL01 (MSSQLSvc)"
    C->>K: AS-REQ + مصادقة مسبقة (AES)
    K-->>C: AS-REP: TGT (عمره 10 ساعات افتراضياً)
    C->>K: TGS-REQ: TGT + SPN MSSQLSvc/sql01.corp.example.com:1433
    K-->>C: تذكرة خدمة
    C->>S: AP-REQ
    Note over C,S: بعنوان IP بدل الاسم لا يوجد SPN فيُستخدم NTLM
```

#### مثال عملي

تطبيق تقارير يتصل بـ SQL01 بـ NTLM، والمطلوب: كشف السبب، وإصلاح SPN، وفرض AES، وتدقيق NTLM قبل تقييده.

```powershell
# 1) سجل NTLM على الخادم بعد تفعيل التدقيق بالنهج
Get-WinEvent -LogName 'Microsoft-Windows-NTLM/Operational' -MaxEvents 5 | Select-Object Id, TimeCreated, Message

# 2) SPN لحساب الخدمة: البحث عن المفقود أو المكرر
setspn -L CORP\svc-sql01
setspn -Q MSSQLSvc/sql01.corp.example.com*
setspn -X
setspn -S MSSQLSvc/sql01.corp.example.com:1433 CORP\svc-sql01

# 3) AES فقط على حساب الخدمة
Set-ADUser -Identity svc-sql01 -KerberosEncryptionType AES128,AES256

# 4) RBCD: السماح لخادم الويب بالتفويض إلى SQL01 (يُضبط على حساب الخدمة الخلفية)
Set-ADUser -Identity svc-sql01 -PrincipalsAllowedToDelegateToAccount (Get-ADComputer WEB01)

# 5) التحقق من العميل بعد الاتصال
klist purge
Test-NetConnection sql01.corp.example.com -Port 1433 | Out-Null
klist
```

مخرجات تمثيلية مقتطعة:

```text
setspn -X
Checking domain DC=corp,DC=example,DC=com
Processing entry 0
found 0 group of duplicate SPNs.

#1>     Client: alice @ CORP.EXAMPLE.COM
        Server: MSSQLSvc/sql01.corp.example.com:1433 @ CORP.EXAMPLE.COM
        KerbTicket Encryption Type: AES-256-CTS-HMAC-SHA1-96
```

لاحظ أن `Test-NetConnection` يفتح TCP Port فقط ولا يطلب تذكرة؛ التذكرة تظهر بعد اتصال التطبيق الفعلي بالاسم الكامل. وبعد أسابيع من التدقيق دون أحداث NTLM لهذا الـ Server، يُضاف إلى نطاق *Restrict NTLM: Incoming NTLM traffic* = Deny all accounts.

#### الأخطاء الشائعة

- **الوصول بعناوين IP أو بأسماء مستعارة دون SPN** فيسقط الاتصال إلى NTLM بصمت.
- **SPN مكرر على حسابين** فتفشل Kerberos بخطأ KRB_AP_ERR_MODIFIED أو يُستخدم NTLM.
- **منع NTLM مباشرة دون تدقيق** فتتوقف تطبيقات وأجهزة كثيرة.
- **إبقاء التفويض غير المقيد** على Servers، فتجمع TGT كل من يتصل بها.
- **إيقاف RC4 قبل التأكد من مفاتيح AES** للحسابات القديمة التي لم تتغير كلمتها منذ سنوات.
- **فارق ساعة أكثر من 5 دقائق** بسبب تكوين الوقت في الـ VMs.

#### استكشاف الأعطال

1. `klist` على الـ Client: هل توجد تذكرة للخدمة؟ ما نوع تشفيرها؟ غيابها مع نجاح الاتصال يعني NTLM.
2. سجل *Microsoft-Windows-NTLM/Operational* (أحداث التدقيق 8001–8004، وأحداث المنع من سلسلة 400x) يحدد الـ Server والـ Client والحساب.
3. على الـ Domain Controller: الحدث 4768 (طلب TGT) و4769 (طلب تذكرة خدمة) مع نوع التشفير، و4771 لفشل المصادقة المسبقة، و4776 للتحقق بـ NTLM.
4. `setspn -X` و`setspn -Q` للمكرر والمفقود، و`w32tm /query /status` لفارق الوقت، و`nltest /sc_verify:corp.example.com` لسلامة القناة الآمنة.
5. فشل التفويض: تحقق من نوعه وإعداده على الحساب الصحيح (الأمامي للمقيد، الخلفي لـ RBCD)، ومن أن المستخدم ليس في Protected Users أو *sensitive and cannot be delegated*.

#### نقاط مهمة للامتحان

- Kerberos الافتراضي ويحتاج SPN صحيحاً ووحيداً وفارق ساعة ≤ 5 دقائق والوصول بالاسم؛ NTLM احتياطي.
- LAN Manager authentication level = 5 (NTLMv2 فقط ورفض LM وNTLM)، وتقليص NTLM بالترتيب: تدقيق ثم تقييد ثم منع.
- أنواع التشفير بـ *Configure encryption types allowed for Kerberos* والهدف AES؛ Windows Server 2025 لا يصدر TGT بـ RC4.
- RBCD يُضبط على المورد الخلفي بـ `PrincipalsAllowedToDelegateToAccount`؛ التفويض غير المقيد خطر.
- الطرق الأقوى: البطاقة الذكية/PKINIT، وWindows Hello for Business، والمصادقة الهجينة مع MFA، وgMSA للخدمات.

#### أسئلة مراجعة

1. مستخدمون يصلون إلى مشاركة بالعنوان `\\10.10.20.30\data` بدلاً من الاسم. ما البروتوكول المستخدم ولماذا هذا سيئ؟
   <details><summary>الإجابة</summary>NTLM، لأنه لا يوجد SPN لعنوان IP فلا يمكن طلب تذكرة Kerberos؛ وNTLM أضعف وعرضة للترحيل، ويمنع تقييد NTLM لاحقاً. الحل الوصول بالاسم الكامل.</details>
2. تريد معرفة أي التطبيقات ما زالت تستخدم NTLM قبل منعه. ما الإعدادات والسجلات؟
   <details><summary>الإجابة</summary>*Audit NTLM authentication in this domain* = Enable all على الـ Domain Controllers، و*Audit Incoming NTLM Traffic* على الـ Servers، ثم مراجعة سجل *Microsoft-Windows-NTLM/Operational* (الأحداث 8001–8004) لأسابيع.</details>
3. تطبيق ويب يحتاج انتحال المستخدمين أمام SQL01، وفريق قاعدة البيانات يريد التحكم بمن يفوض إليه دون صلاحيات Domain Admin. أي نوع تفويض؟
   <details><summary>الإجابة</summary>RBCD، لأنه يُضبط على حساب خدمة SQL (المورد الخلفي) بالسمة `msDS-AllowedToActOnBehalfOfOtherIdentity` عبر `PrincipalsAllowedToDelegateToAccount`، ويمكن لمالك المورد إدارته.</details>
4. مصادقة Kerberos تفشل لخدمة بعد نقلها إلى حساب جديد، والسجل يذكر خطأ في فك تشفير التذكرة. ما أول ما تفحصه؟
   <details><summary>الإجابة</summary>وجود SPN مكرر على الحساب القديم والجديد بالأمر `setspn -X`، لأن KDC قد يصدر التذكرة بمفتاح الحساب الخاطئ؛ يجب أن يكون SPN على حساب واحد فقط.</details>
5. ما القيمة الموصى بها للإعداد *LAN Manager authentication level* ولماذا؟
   <details><summary>الإجابة</summary>*Send NTLMv2 response only. Refuse LM & NTLM* (المستوى 5)، لأنها تمنع LM وNTLMv1 الضعيفين في الإرسال والقبول ولا تسمح إلا بـ NTLMv2.</details>
6. أي طريقة مصادقة تتيح للمستخدمين الدخول بلا كلمة مرور بمفتاح محمي في TPM مع بقاء الوصول إلى موارد AD المحلية؟
   <details><summary>الإجابة</summary>Windows Hello for Business في نموذج هجين (مثل Cloud Kerberos trust)، حيث يحصل المستخدم على تذاكر Kerberos للموارد المحلية بعد المصادقة بالمفتاح المرتبط بالجهاز.</details>

#### اللابات وبنك الأسئلة

- [Lab 05-02: أسماء SPN وklist والتفويض المقيد بالمورد وProtected Users](../../../windows-server/05-security-and-troubleshooting/02-authentication-and-kerberos/labs/win-lab-05-02-kerberos-spn-and-delegation/README.md) — المستوى الأساسي.
- [Lab 05-02-02: الـ Password Policies وخيارات أمان الحسابات وتقييد NTLM وKerberos بـ AES فقط](../../../windows-server/05-security-and-troubleshooting/02-authentication-and-kerberos/labs/win-lab-05-02-02-password-policy-and-ntlm-restriction/README.md) — المستوى المتوسط.
- [Lab 05-01-02: عزل الطبقة 0 وCredential Guard](../../../windows-server/05-security-and-troubleshooting/01-hardening-and-security-policies/labs/win-lab-05-01-02-tier0-silo-and-credential-guard/README.md) — المستوى المتوسط.
- [Lab 05-02-03: البحث عن أعطال المصادقة: SPN والوقت وأنواع التشفير والتفويض والقناة الآمنة](../../../windows-server/05-security-and-troubleshooting/02-authentication-and-kerberos/labs/win-lab-05-02-03-authentication-failure-hunt/README.md) — المستوى المتقدم.
- [Lab 01-02-03: استكشاف أعطال أمان الإدارة عن بعد: الـ Hop الثاني وSPN والرجوع إلى NTLM وJEA](../../../windows-server/01-fundamentals/02-powershell-administration/labs/win-lab-01-02-03-remoting-security-troubleshooting/README.md) — المستوى المتقدم.
- [Lab 05-01-03: انحراف خط الأساس وOSConfig والحماية من الاستغلال](../../../windows-server/05-security-and-troubleshooting/01-hardening-and-security-policies/labs/win-lab-05-01-03-baseline-drift-and-exploit-protection/README.md) — المستوى المتقدم.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/az-802/6.2.i.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).
- [الوحدة 05-02: المصادقة وKerberos](../../../windows-server/05-security-and-troubleshooting/02-authentication-and-kerberos/README.md) للشرح بالإنجليزية.
- أقسام مرتبطة: [1.3.c حسابات الخدمات](01-ad-ds.md#topic-1.3.c)، و[6.2.c Protected Users](#topic-6.2.c)، و[6.2.e تقييد الوصول إلى الـ Domain Controllers](#topic-6.2.e).
