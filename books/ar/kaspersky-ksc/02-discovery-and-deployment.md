## الفصل 2 — اكتشاف الأجهزة ونشر الـ Agents (Discovery and deployment)

بعد أن أصبح الـ Administration Server جاهزاً، يبقى أمامك أسطول من الأجهزة لا يعرفه الـ Server بعد. هذا الفصل يحول الشبكة من «أجهزة موجودة» إلى «أجهزة مُدارة»: كيف يكتشف KSC الأجهزة، وكيف تبني شجرة مجموعات الإدارة وتملؤها تلقائياً بقواعد النقل، ثم كيف تنشر الـ Network Agent وKaspersky Endpoint Security بأكثر من طريقة تناسب الـ Domain والشبكات المعزولة وأجهزة Linux. يغطي الفصل الموضوعين 1.3 و1.4، والموضوع 1.4 هو أكثر موضوعات الكتاب ارتباطاً بأعطال الميدان اليومية.

<a id="topic-1.3"></a>
### 1.3 اكتشاف الأجهزة ومجموعات الإدارة (قواعد النقل) (Device discovery and managed groups (moving rules))

#### الشرح

**لماذا الاكتشاف أولاً؟** لا يستطيع الـ Administration Server أن يدير جهازاً لا يعرف بوجوده. الاكتشاف (Device discovery) هو عملية جمع قائمة بالأجهزة الموجودة في الشبكة من مصادر مختلفة، ووضعها في مجلد خاص اسمه **الأجهزة غير المعينة (Unassigned devices)**. هذا المجلد «غرفة انتظار»: الأجهزة فيه معروفة لكنها لا تتلقى Policies ولا مهام المجموعات، ولا ينشر عليها KSC شيئاً تلقائياً. الخطوة التالية هي نقلها إلى **مجموعات الإدارة (Administration groups)** تحت العقدة الـ Root **Managed devices**، يدوياً أو بقواعد.

**طرق الاكتشاف:**

| الطريقة | كيف تعمل | ما تجده | ملاحظات للمسؤول |
|---|---|---|---|
| استطلاع Active Directory (AD polling) | استعلام LDAP على الـ Domain أو OUs محددة (Port 389 أو 636 مع TLS) | حسابات الحواسيب ومسار الـ OU | الأسرع والأدق في بيئة الـ Domain، ويجد الأجهزة حتى وهي مطفأة، لكنه يجلب الحسابات القديمة أيضاً |
| استطلاع شبكة Windows (Windows domains polling) | استطلاع سريع وكامل للـ Domains ومجموعات العمل عبر آليات التصفح القديمة | الأجهزة التي تعلن عن نفسها | يعتمد على NetBIOS وخدمة التصفح التي تعطلها Windows الحديثة غالباً، فهو الأقل موثوقية |
| استطلاع نطاقات IP (IP range polling) | فحص عناوين في نطاقات محددة وحل أسمائها | أي Host يستجيب | لمجموعات العمل والشبكات غير المنضمة للـ Domain؛ اجعل النطاقات ضيقة |
| استطلاع Zeroconf | تنفذه نقطة توزيع تعمل على Linux فقط، وتحتاج أداة `avahi-browse` عليها | أجهزة لها عناوين IPv6 في الشبكة المحلية | عند تفعيله تُستطلع الشبكة كلها وتُتجاهل نطاقات IP المحددة؛ استطلاع نطاقات IP وحده لا يجد إلا عناوين IPv4 |
| الاستطلاع عبر نقطة التوزيع | نقطة توزيع تستطلع شبكتها المحلية نيابة عن الـ Server | أجهزة الفرع | يقلل الحركة عبر الـ WAN ويصل إلى Subnets لا يراها الـ Server |

ويُضاف إلى ذلك ما يبلغ به الـ Network Agent نفسه: الجهاز الذي ثُبِّت عليه Agent بـ Stand-alone package يظهر للـ Server بمجرد اتصاله ولو لم يكتشفه أي استطلاع.

**هوية الجهاز:** يميز KSC الأجهزة المُدارة بمعرّف فريد للـ Network Agent، لا باسم الجهاز. لذلك إذا استُنسخت صورة نظام (Image) فيها Agent مثبت بمعرّفه، تظهر عدة أجهزة بهوية واحدة فتحل محل بعضها في الـ Console. والعلاج المعروف هو الأمر `klmover -dupfix` على الأجهزة المتأثرة، والوقاية هي إعداد الصورة المرجعية وفق إرشادات Kaspersky قبل ختمها.

**شجرة مجموعات الإدارة:** المجموعات شجرة تبدأ من **Managed devices**، و**الـ Policies والمهام تُورث من الأب إلى الأبناء** (الفصل 3). لذا صمّم الشجرة بحسب **طريقة الإدارة** لا بحسب الهيكل التنظيمي: نوع الجهاز (محطات عمل، Servers)، والموقع (مقر، فروع)، ومستوى المخاطرة (أجهزة حساسة، أكشاك)، ومراحل النشر (Pilot). شجرة من ثلاثة أو أربعة مستويات تكفي غالباً؛ الشجرة العميقة جداً تجعل تتبع الوراثة صعباً.

**قواعد نقل الأجهزة (Device moving rules):** قاعدة تقيّم الأجهزة وتنقل المطابق منها إلى مجموعة هدف. شروطها متنوعة، منها:

- مسار الـ OU أو العضوية في مجموعة أمان في AD.
- نطاق IP أو الـ Subnet أو موقع الشبكة.
- نظام التشغيل وإصداره، واسم الجهاز أو نمطه.
- **الـ Tags** التي تضاف يدوياً أو عبر **قواعد الـ Tag التلقائي (Auto-tagging rules)** المبنية على خصائص الجهاز كنظام التشغيل والشبكة والبرامج المثبتة.
- وجود الـ Network Agent أو تطبيقات معينة.

ولكل قاعدة **وضع تطبيق**:

| وضع التطبيق | السلوك | متى تستخدمه |
|---|---|---|
| مرة واحدة لكل جهاز (Run once for each device) | يُنقل الجهاز أول مرة يطابق فيها، ثم تتركه القاعدة | النشر الأولي، مع حرية المسؤول في نقل الجهاز لاحقاً |
| مرة لكل جهاز ثم عند كل إعادة تثبيت للـ Network Agent | كالسابق، ويعاد التقييم عند إعادة تثبيت الـ Agent | أجهزة يعاد بناؤها دورياً |
| القاعدة تعمل دائماً (Rule works permanently) | يعاد التقييم باستمرار ويُعاد الجهاز إلى مجموعته | ربط صارم بالـ OU أو الشبكة؛ لكنه «يقاتل» المسؤول الذي ينقل الجهاز يدوياً |

وهناك خيار مهم: **نقل الأجهزة غير الموجودة في مجموعات فقط**، فإذا كان مفعلاً لن تلمس القاعدة جهازاً سبق تعيينه. و**ترتيب القواعد مهم**: تُقيَّم من الأعلى إلى الأسفل، وأول قاعدة مطابقة تنقل الجهاز، فضع القواعد المحددة قبل القواعد العامة (Catch-all).

**بديل: مزامنة المجموعات مع AD:** يمكن إنشاء بنية مجموعات تحاكي OUs في AD وتتزامن معها. الطريقة سهلة لكنها تنسخ قرارات تصميم AD، وهي قد لا تناسب إدارة الأمن (مثلاً OU واحدة تضم محطات العمل والـ Servers معاً).

```mermaid
flowchart TB
    DISC["الاكتشاف<br/>AD · IP ranges · نقطة توزيع"] --> UNA["Unassigned devices"]
    UNA --> TAG["قواعد الوسم التلقائي<br/>OS-Linux · OS-Windows · Net-HQ"]
    TAG --> R1{"قاعدة 1: OS-Linux و Net-HQ؟"}
    R1 -- "نعم" --> LNX["Managed devices/Workstations/HQ/Linux"]
    R1 -- "لا" --> R2{"قاعدة 2: OU=Servers؟"}
    R2 -- "نعم" --> SRV["Managed devices/Servers"]
    R2 -- "لا" --> R3["قاعدة أخيرة عامة<br/>Workstations/Unsorted"]
```

#### مثال عملي

المطلوب: كل حواسيب OU `OU=Workstations,OU=HQ,DC=corp,DC=example,DC=com` تذهب إلى `Workstations/HQ`، وأجهزة Linux في الـ Subnet `10.0.10.0/24` إلى `Workstations/HQ/Linux`، والـ Servers إلى `Servers`، وأي جهاز آخر إلى `Workstations/Unsorted` للمراجعة اليدوية.

1. *Discovery & deployment > Discovery > Domain controllers*: تفعيل استطلاع `corp.example.com` كل ساعة.
2. *IP ranges*: إضافة النطاق `10.0.10.0/24` باسم `HQ-Clients` لأجهزة Linux غير المنضمة.
3. قواعد Tag تلقائي: `OS-Linux` (نظام التشغيل من عائلة Linux)، و`Net-HQ-Clients` (العنوان ضمن `10.0.10.0/24`).
4. قواعد النقل بالترتيب:

| الترتيب | الاسم | الشرط | الهدف | التطبيق |
|---|---|---|---|---|
| 1 | `HQ Linux` | الـ Tag `OS-Linux` و`Net-HQ-Clients` | `Workstations/HQ/Linux` | مرة لكل جهاز، غير المعينين فقط |
| 2 | `Servers by OU` | OU `OU=Servers` مع الـ OUs الفرعية | `Servers` | يعمل دائماً |
| 3 | `HQ Workstations` | OU `OU=Workstations,OU=HQ` | `Workstations/HQ` | مرة لكل جهاز ثم عند إعادة تثبيت الـ Agent |
| 4 | `Catch-all` | أي جهاز | `Workstations/Unsorted` | مرة لكل جهاز، غير المعينين فقط |

وللتحقق من جانب AD أن الأجهزة موجودة فعلاً في الـ OU المقصودة:

```powershell
Get-ADComputer -SearchBase 'OU=Workstations,OU=HQ,DC=corp,DC=example,DC=com' -Filter * `
    -Properties LastLogonDate | Select-Object Name, LastLogonDate | Sort-Object LastLogonDate
```

مخرجات تمثيلية:

```text
Name  LastLogonDate
----  -------------
CL09  2026-08-14 09:12:40
CL01  2026-12-29 08:01:13
CL02  2026-12-29 08:03:55
```

الجهاز `CL09` لم يسجل دخولاً منذ أشهر؛ هذا حساب قديم سيظهر في KSC بلا Agent. نظّف AD أو استبعد الحسابات القديمة بدل أن تطارد «أجهزة غير متصلة» وهمية.

#### الأخطاء الشائعة

- **قاعدة عامة في أعلى القائمة:** تلتقط كل الأجهزة قبل أن تصل إلى القواعد المحددة.
- **وضع «يعمل دائماً» على قاعدة مبنية على OU** ثم نقل جهاز يدوياً لاختبار: الجهاز يعود إلى مجموعته في الدورة التالية ويظن المسؤول أن الـ Console معطلة.
- **الاعتماد على استطلاع شبكة Windows** في شبكة عطلت NetBIOS: لا يجد شيئاً.
- **نطاقات IP واسعة جداً** (مثل `10.0.0.0/8`) تولد حركة كبيرة وتملأ القائمة بطابعات وكاميرات.
- **تصميم الشجرة كنسخة من الهيكل الإداري للشركة** فتختلط محطات العمل والـ Servers في مجموعة واحدة بـ Policy واحدة.
- **نسيان أن خيار «غير المعينين فقط»** يمنع القاعدة من إصلاح أجهزة وُضعت خطأً في مجموعة.
- **استنساخ VMs فيها Agent** دون إعداد الصورة، فتتبادل الأجهزة الهوية.

#### استكشاف الأعطال

1. **الجهاز لا يظهر إطلاقاً:** هل يغطيه أي استطلاع؟ للـ AD: هل يقرأ حساب الاستطلاع الـ OU؟ وهل Port 389/636 مفتوح من الـ Server إلى الـ Domain Controller؟ لنطاق IP: هل يرد الجهاز ويُحل اسمه؟
2. **الجهاز في Unassigned devices ولا يتحرك:** افتح القاعدة وتحقق من الشرط بدقة (OU أم مجموعة أمان؟ تهجئة الـ Tag؟)، ومن الترتيب، ومن خيار «غير المعينين فقط»، ثم شغّل القاعدة يدوياً.
3. **الجهاز يتنقل بين مجموعتين:** قاعدتان دائمتان متعارضتان، أو قاعدة دائمة تعاكس نقلاً يدوياً.
4. **جهازان يحل أحدهما محل الآخر في القائمة:** هوية Agent مكررة من صورة مستنسخة؛ نفّذ `klmover -dupfix` على الأجهزة المتأثرة وأصلح الصورة المرجعية.
5. **Tag لا يُضاف:** قواعد الـ Tag تعتمد على بيانات يبلغ بها الـ Agent (نظام التشغيل، البرامج)؛ تأكد أن الـ Agent متزامن.
6. **أجهزة الفرع غير مكتشفة:** فعّل الاستطلاع عبر نقطة التوزيع في الفرع بدل محاولة الوصول من المقر.

#### نقاط مهمة للامتحان

- الأجهزة المكتشفة تذهب إلى **Unassigned devices** ولا تتلقى Policies أو مهام المجموعات قبل نقلها.
- طرق الاكتشاف: AD، وشبكة Windows، ونطاقات IP، وZeroconf، والاستطلاع عبر نقطة التوزيع؛ والأدق في الـ Domain هو AD.
- قواعد النقل تُقيَّم بالترتيب وأول مطابقة تفوز؛ ولها أوضاع: مرة واحدة، مرة ثم عند إعادة تثبيت الـ Agent، أو دائماً.
- الـ Tags (يدوية أو تلقائية) تحول خصائص الجهاز إلى شروط لقواعد النقل وملفات تعريف الـ Policy.
- KSC يميز الجهاز بمعرّف الـ Network Agent؛ التكرار من الصور المستنسخة يعالَج بـ `klmover -dupfix`.

#### أسئلة مراجعة

1. لماذا لا يحصل جهاز في Unassigned devices على Policy الـ KES المطبقة على Managed devices؟
   <details><summary>الإجابة</summary>لأن Unassigned devices ليست جزءاً من شجرة Managed devices؛ الـ Policies ومهام المجموعات تُورث داخل شجرة مجموعات الإدارة فقط، فيجب نقل الجهاز إلى مجموعة أولاً.</details>
2. أنشأت قاعدة نقل بوضع «تعمل دائماً» مبنية على الـ OU، ثم نقلت جهازاً يدوياً إلى Pilot فعاد بعد قليل. لماذا وما الحل؟
   <details><summary>الإجابة</summary>القاعدة الدائمة تعيد تقييم الجهاز وتعيده إلى المجموعة المرتبطة بالـ OU. الحل: تغيير وضع التطبيق إلى «مرة واحدة لكل جهاز»، أو نقل كائن الجهاز في AD إلى OU تطابق Pilot، أو إضافة قاعدة أعلى ترتيباً بشرط Tag Pilot.</details>
3. شركة عطلت NetBIOS في كل الأجهزة. أي طريقتين للاكتشاف تعتمد عليهما؟
   <details><summary>الإجابة</summary>استطلاع Active Directory لأجهزة الـ Domain، واستطلاع نطاقات IP (أو الاستطلاع عبر نقطة توزيع) للأجهزة غير المنضمة؛ استطلاع شبكة Windows يعتمد على آليات NetBIOS القديمة.</details>
4. بعد نشر 50 VM من صورة واحدة يظهر في الـ Console جهاز واحد يتغير اسمه باستمرار. ما التشخيص والعلاج؟
   <details><summary>الإجابة</summary>الصورة كانت تحتوي Network Agent بمعرّف مثبت، فكل الأجهزة تحمل الهوية نفسها. العلاج `klmover -dupfix` على الأجهزة المتأثرة، ثم إعداد الصورة المرجعية وفق إرشادات Kaspersky قبل ختمها.</details>
5. لماذا يُنصح بقاعدة «Catch-all» في آخر القائمة؟
   <details><summary>الإجابة</summary>لتجميع الأجهزة التي لم تطابق أي قاعدة محددة في مجموعة مراجعة واضحة، فلا تبقى منسية في Unassigned devices دون حماية مُدارة، ولأنها في الآخر لا تسرق الأجهزة من القواعد المحددة.</details>
6. ما الفائدة من قواعد الـ Tag التلقائي إذا كانت قواعد النقل تقبل شروطاً مباشرة؟
   <details><summary>الإجابة</summary>الـ Tag يحول خاصية (نظام تشغيل، شبكة، برنامج) إلى علامة يُعاد استخدامها في قواعد نقل متعددة وفي شروط تفعيل ملفات تعريف الـ Policy وفي اختيار الأجهزة للمهام، فيبقى المنطق في مكان واحد.</details>

#### اللابات وبنك الأسئلة

- [ksc-lab-02-01 — اكتشاف الأجهزة ونشر الـ Network Agent وKES بالـ Push والـ GPO (مستوى أساسي)](../../../kaspersky/02-discovery-and-agent-deployment/labs/ksc-lab-02-01-discovery-and-agent-push/README.md)
- [ksc-lab-02-02 — اكتشاف نطاقات IP والـ Tag التلقائي وقواعد النقل والتثبيت على Linux (مستوى متوسط)](../../../kaspersky/02-discovery-and-agent-deployment/labs/ksc-lab-02-02-ip-discovery-tagging-linux-agents/README.md)
- [ksc-lab-02-03 — استكشاف أعطال اتصال الـ Network Agent (مستوى متقدم)](../../../kaspersky/02-discovery-and-agent-deployment/labs/ksc-lab-02-03-agent-connectivity-troubleshooting/README.md)
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/kaspersky-ksc/1.3.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).

<a id="topic-1.4"></a>
### 1.4 نشر الـ Network Agent وKaspersky Endpoint Security: الـ Installation packages ومهام التثبيت عن بعد (Deployment of Network Agent and Kaspersky Endpoint Security (installation packages, remote installation tasks))

#### الشرح

النشر هو اللحظة التي تتحول فيها الخطة إلى حماية فعلية. ولأن KSC يدير الأجهزة عبر الـ Network Agent، فكل نشر يتكون في الحقيقة من خطوتين: **تثبيت الـ Network Agent** (فيصبح الجهاز مُداراً)، ثم **تثبيت تطبيق الحماية** مثل KES (فيصبح الجهاز محمياً). وقد تُنفذ الخطوتان في مهمة واحدة.

**1. الـ Installation packages:** الـ Installation package في KSC ليست ملف الإعداد فقط، بل **ملف التوزيع مع إعداداته**: عنوان الـ Administration Server والـ Ports وإعدادات الـ Proxy للـ Network Agent، أو المكونات المختارة والـ License لـ KES. تُخزن في المجلد المشترك، وينشئ معالج البدء السريع Packages الـ Network Agent وKES تلقائياً، ويمكنك إنشاء Packages أخرى من ملفات التوزيع الرسمية أو من قائمة التطبيقات التي يتيحها Server Kaspersky.

| الكائن | ما هو | الاستخدام |
|---|---|---|
| Installation package | التوزيع مع الإعدادات في المجلد المشترك | أساس كل مهمة تثبيت عن بعد |
| Stand-alone installation package | ملف تنفيذي واحد مبني من Package، يمكن أن يضم الـ Network Agent وKES معاً ومع قاعدة نقل إلى مجموعة | تثبيت يدوي أو بالبريد أو بأدوات RMM أو للأجهزة خارج الـ Domain |
| Published package | Package مستقلة منشورة على الـ Web Server المدمج في الـ Administration Server مع Download link (8060 HTTP / 8061 HTTPS) | تثبيت ذاتي من المستخدم |
| إعدادات الـ Network Agent في الـ Package | عنوان الـ Server، Port الـ TLS، الـ Proxy، خيارات نقطة التوزيع | **خطأ العنوان هنا = Agents مثبتة لا تتصل أبداً** |

**2. طرق التثبيت عن بعد (مهمة Install application remotely):**

| الطريقة | المتطلبات | المزايا والعيوب |
|---|---|---|
| بموارد نظام التشغيل عبر الـ Administration Server | مشاركة `ADMIN$`، وSMB على TCP 445، وRPC (TCP 135 والـ Ports الديناميكية) لإدارة الخدمات، وحساب مسؤول محلي على الهدف | سريعة وتعطي نتيجة لكل جهاز؛ يحجبها الـ Firewall الافتراضي على الأجهزة |
| بموارد نظام التشغيل عبر نقاط التوزيع | الشروط نفسها لكن بين نقطة التوزيع والجهاز | الـ Package تعبر الـ WAN مرة واحدة إلى الفرع |
| عبر الـ Network Agent | Agent مثبت ومتصل | لتثبيت KES أو ترقيته على أجهزة مُدارة أصلاً؛ لا يحتاج SMB |
| بإسناد التثبيت في Group Policy الخاصة بـ AD | Domain؛ KSC ينشئ GPO تثبت الـ Package عند الإقلاع | لا يحتاج SMB وارداً إلى الأجهزة؛ يحدث التثبيت بعد إعادة التشغيل |
| GPO أو Startup script يدوي بـ Package مستقلة | مشاركة يقرؤها `Domain Computers` | تحكم وتدقيق كاملان في GPMC؛ تصونه أنت |
| Linux عبر SSH | SSH (TCP 22) من الـ Server أو نقطة توزيع Linux، وحساب نشر بصلاحية رفع (sudo) | للأجهزة غير المُدارة بعد؛ المهام اللاحقة تمر عبر الـ Agent |

**3. ما يحدث فعلياً في طريقة «موارد نظام التشغيل»:** يتصل الـ Server بالجهاز على SMB بحساب التثبيت، وينسخ الـ Package عبر `ADMIN$`، ثم يستخدم RPC مع مدير الخدمات (SCM) لإنشاء خدمة مؤقتة تشغل الإعداد، ثم يتصل الـ Agent الجديد بالـ Server على TCP 13000. كل خطوة لها متطلب وتعطي خطأً مختلفاً عند فشلها، وهذا ما يجعل التشخيص سهلاً لمن يعرف التسلسل:

```mermaid
sequenceDiagram
    participant AS as KSC01 Administration Server
    participant CL as CL01
    AS->>CL: SMB 445 اتصال بـ ADMIN$ بحساب svc-ksc-install
    Note right of CL: Access denied = صلاحيات أو UAC للحسابات المحلية
    AS->>CL: نسخ الـ Package
    AS->>CL: RPC 135 + منافذ ديناميكية إلى SCM لإنشاء خدمة مؤقتة
    Note right of CL: RPC server unavailable = Remote Service Management محجوب
    CL->>CL: الخدمة تشغل الإعداد: Network Agent ثم KES
    CL->>AS: الـ Network Agent يتصل على TCP 13000
    AS->>CL: حالة المهمة، الـ Policies، المهام
```

**4. متطلبات الجهاز للتثبيت بالـ Push:** مشاركة `ADMIN$` موجودة؛ قواعد الـ Firewall «File and Printer Sharing (SMB-In)» و«Remote Service Management» مفعلة ومحصورة بعنوان الـ Server أو نقطة التوزيع؛ حساب Domain عضو في مجموعة المسؤولين المحليين (الحسابات المحلية تصطدم بقيود UAC عن بعد، والحل الصحيح حساب Domain لا إضعاف UAC)؛ حل الاسم في DNS؛ والسماح الصادر إلى TCP 13000. ولطلب التزامن الفوري من الـ Server يُسمح بـ UDP 15000 وارداً من الـ Server.

**5. التعامل مع برامج الحماية الأخرى:** يستطيع إعداد KES اكتشاف بعض برامج الحماية غير المتوافقة وإزالتها حسب خيارات الـ Package، وتنتقل Microsoft Defender Antivirus إلى الوضع السلبي أو تتعطل عند تسجيل KES في Windows Security Center. اختبر هذا على Pilot قبل النشر الواسع، لأن إزالة منتج منافس قد تتطلب إعادة تشغيل أو كلمة مرور إزالة.

**6. التثبيت على Linux:** Package الـ Network Agent لنظام Linux (خدمة `klnagent64`) وKES for Linux (`kesl`). التثبيت عن بعد يتم عبر SSH بحساب نشر مخصص بصلاحية sudo محصورة، أو محلياً بـ Packages `.deb`/`.rpm` مع ملف إجابات تلقائية بعنوان الـ Server. وبعد الاتصال تمر المهام اللاحقة (الترقية والإزالة) عبر الـ Agent دون SSH، فامنح صلاحية SSH مدة نافذة النشر فقط.

**7. الصور الذهبية والـ VDI:** لا تختم صورة فيها Agent متصل بهوية ثابتة؛ اتبع إرشادات إعداد الصورة، وعالج التكرار بـ `klmover -dupfix`. وللبيئات غير الدائمة (Non-persistent VDI) خيارات خاصة في الـ Package لتمييز الـ VMs الديناميكية، راجعها في المساعدة.

**8. النشر على مراحل:** Pilot صغير (5–10 أجهزة متنوعة) ثم موجات بحسب المجموعات، مع مراقبة نتائج المهمة وتقرير النشر وحالة الأجهزة بعد كل موجة.

#### مثال عملي

نشر الـ Network Agent ثم KES for Windows على `Workstations/HQ` بموارد نظام التشغيل.

أولاً جاهزية الجهاز `CL01` من الـ Server قبل تشغيل المهمة:

```powershell
$target = 'CL01.corp.example.com'
Resolve-DnsName $target | Select-Object Name, IPAddress
Test-NetConnection $target -Port 445 | Select-Object RemotePort, TcpTestSucceeded
Test-NetConnection $target -Port 135 | Select-Object RemotePort, TcpTestSucceeded
$cred = Get-Credential 'CORP\svc-ksc-install'
New-PSDrive -Name T -PSProvider FileSystem -Root "\\$target\ADMIN$" -Credential $cred | Out-Null
Get-ChildItem T:\ -Directory | Select-Object -First 3 Name
Remove-PSDrive T
```

ثانياً إعداد المهمة:

| الإعداد | القيمة |
|---|---|
| النوع | Kaspersky Security Center > Install application remotely |
| الـ Packages | Network Agent 15.1، ثم Kaspersky Endpoint Security for Windows 12.x |
| طريقة الإجبار | Using operating system resources through Administration Server |
| الحساب | `CORP\svc-ksc-install` (يُدخل في المعالج ويُخزن مشفراً في المهمة) |
| إعادة التشغيل | لا تُعِد التشغيل، واسأل المستخدم |
| الهدف | المجموعة `Workstations/HQ` (بدءاً بـ `Workstations/Pilot`) |

ثالثاً التحقق على الجهاز بعد التثبيت:

```powershell
Get-Service klnagent, avp | Format-Table Name, Status
& "${env:ProgramFiles(x86)}\Kaspersky Lab\NetworkAgent\klnagchk.exe"
```

مخرجات تمثيلية مختصرة من `klnagchk`:

```text
Administration Server address: ksc.corp.example.com
Use SSL: Yes
SSL port number: 13000
UDP port number: 15000
...
Attempting to connect to the Administration Server...OK
```

(مسار التثبيت الافتراضي وشكل المخرجات قد يختلفان بين الإصدارات.)

#### الأخطاء الشائعة

- **عنوان Server خاطئ في Package الـ Network Agent** (مثلاً اسم NetBIOS لا تحله أجهزة الفروع): التثبيت ينجح والاتصال يفشل إلى الأبد.
- **استخدام حساب محلي للتثبيت عن بعد:** قيود UAC عن بعد تحوله إلى رمز غير مرفوع فيُرفض الوصول إلى `ADMIN$`.
- **فتح SMB وRPC لكل الشبكة** بدل حصرها بعنوان الـ Server ونقاط التوزيع.
- **استخدام Domain Admin للتثبيت:** الحساب يُخزن في مهمة تُنفذ على آلاف الأجهزة.
- **النشر على كل الأجهزة دفعة واحدة** دون Pilot، فيظهر تعارض مع برنامج قديم أو حاجة لإعادة تشغيل في كل الشركة.
- **إسناد التثبيت بالـ GPO ثم انتظار النتيجة فوراً:** التثبيت لا يحدث إلا عند إعادة التشغيل التالية.
- **ترك صلاحية SSH وsudo لحساب النشر على Linux** بعد انتهاء النشر.

#### استكشاف الأعطال

| العرض في نتيجة المهمة | السبب المرجح | الفحص والإصلاح |
|---|---|---|
| Access denied / تعذر الاتصال بـ ADMIN$ | SMB محجوب، الحساب ليس مسؤولاً محلياً، حساب محلي مع UAC | `Test-NetConnection -Port 445`، عضوية المجموعة، استخدام حساب Domain (بطاقة TS-KSC-002) |
| The RPC server is unavailable | قاعدة Remote Service Management محجوبة | تفعيلها في GPO محصورة بعنوان الـ Server |
| التثبيت ناجح والجهاز غير متصل | عنوان خاطئ، TCP 13000 محجوب، DNS | `klnagchk` على الجهاز (بطاقة TS-KSC-001) |
| GPO لا تُنفذ | الـ GPO غير مرتبطة أو مرشحة، المشاركة لا يقرؤها حساب الجهاز | `gpresult /h`، صلاحيات `Domain Computers` |
| فشل على Linux بعد نجاح SSH | sudo غير مسموح أو يطلب كلمة مرور | `sudo -l -U <account>` وسجلات المصادقة |
| KES لا يكتمل | برنامج حماية متعارض أو إعادة تشغيل معلقة | سجل الإعداد في الجهاز ونتيجة المهمة التفصيلية |

ترتيب التفكير الثابت: **الاسم → الشبكة → الصلاحيات → التنفيذ → الاتصال الراجع**. كل عطل نشر يقع في واحدة من هذه المراحل الخمس.

#### نقاط مهمة للامتحان

- الـ Installation package = ملف التوزيع + إعداداته (عنوان الـ Server في Package الـ Network Agent).
- التثبيت بموارد نظام التشغيل يحتاج `ADMIN$` وSMB 445 وRPC 135 والـ Ports الديناميكية وحساب مسؤول محلي من الـ Domain.
- طريقة «عبر الـ Network Agent» للأجهزة المُدارة أصلاً، وطريقة «إسناد الـ GPO» تثبت عند الإقلاع التالي.
- الـ Stand-alone package للأجهزة المعزولة وخارج الـ Domain، والـ Published package بـ Link على 8060/8061.
- Linux يُنشر عن بعد عبر SSH مع صلاحية رفع، ثم يُدار عبر الـ Agent.
- لا يُستخدم Domain Admin لمهام التثبيت.

#### أسئلة مراجعة

1. مهمة التثبيت عن بعد تعطي «Access denied» على 30 جهازاً، والحساب المستخدم `CL-ADMIN` محلي موجود على كل الأجهزة. ما السبب الأرجح؟
   <details><summary>الإجابة</summary>قيود UAC عن بعد على الحسابات المحلية: الاتصال عن بعد يحصل على رمز غير مرفوع فلا يصل إلى `ADMIN$`. الحل استخدام حساب Domain عضو في المسؤولين المحليين، لا تعطيل UAC.</details>
2. ثُبِّت الـ Network Agent بنجاح في فرع، لكن الأجهزة لا تتصل. ما أول ثلاثة أشياء تفحصها؟
   <details><summary>الإجابة</summary>عنوان الـ Server المخزن في الـ Agent (`klnagchk`) وقابليته للحل من الفرع؛ وصول TCP 13000 من الفرع إلى الـ Server أو نقطة التوزيع؛ وأي Firewall أو ACL على الطريق.</details>
3. أجهزة لا تسمح قواعد الأمن بفتح SMB وارد عليها. أي طريقتين للنشر تبقيان؟
   <details><summary>الإجابة</summary>إسناد التثبيت في Group Policy الخاصة بـ AD (يثبت عند الإقلاع)، أو GPO/Startup script يدوي بـ Stand-alone package من مشاركة يقرؤها `Domain Computers`؛ ويمكن أيضاً Package منشورة للتثبيت الذاتي.</details>
4. كيف تنشر على فرع بعيد دون أن تعبر الـ Package الـ WAN مرة لكل جهاز؟
   <details><summary>الإجابة</summary>بتعيين نقطة توزيع في الفرع واختيار التثبيت بموارد نظام التشغيل عبر نقاط التوزيع؛ تنتقل الـ Package إلى نقطة التوزيع مرة واحدة ثم تُثبَّت محلياً.</details>
5. ما الفرق بين الـ Stand-alone package والـ Published package؟
   <details><summary>الإجابة</summary>الـ Stand-alone package ملف تنفيذي واحد تنقله بأي وسيلة (USB، أداة RMM). الـ Published package هي Package مستقلة منشورة على الـ Web Server المدمج في الـ Administration Server مع Download link على 8060/8061 للتثبيت الذاتي.</details>
6. بعد نشر KES على Linux عبر SSH، هل تحتاج إبقاء SSH مفتوحاً لمهمة الترقية القادمة؟
   <details><summary>الإجابة</summary>لا. بعد اتصال الـ Network Agent تمر مهام الترقية والإزالة عبره، فيجب إغلاق SSH للحساب وإزالة صلاحية sudo بعد نافذة النشر.</details>

#### اللابات وبنك الأسئلة

- [ksc-lab-02-01 — اكتشاف الأجهزة ونشر الـ Network Agent وKES بالـ Push والـ GPO (مستوى أساسي)](../../../kaspersky/02-discovery-and-agent-deployment/labs/ksc-lab-02-01-discovery-and-agent-push/README.md)
- [ksc-lab-02-02 — اكتشاف نطاقات IP والـ Tag التلقائي وقواعد النقل والتثبيت على Linux (مستوى متوسط)](../../../kaspersky/02-discovery-and-agent-deployment/labs/ksc-lab-02-02-ip-discovery-tagging-linux-agents/README.md)
- [ksc-lab-02-03 — استكشاف أعطال اتصال الـ Network Agent (مستوى متقدم)](../../../kaspersky/02-discovery-and-agent-deployment/labs/ksc-lab-02-03-agent-connectivity-troubleshooting/README.md)
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/kaspersky-ksc/1.4.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).
