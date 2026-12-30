## الفصل 1 — المعمارية والتثبيت (Architecture and installation)

يضع هذا الفصل الأساس الذي يُبنى عليه كل ما بعده. قبل أن تكتب أول Policy أو تنشر أول Agent يجب أن تعرف من يتحدث مع من، وعلى أي Port، وأين تُخزن البيانات، وماذا يحدث لو توقف أحد المكونات. يغطي الفصل الموضوعين 1.1 (المعمارية) و1.2 (التثبيت والإعداد الأولي)، ويعتمد على الإصدار Kaspersky Security Center 15.1 لنظام Windows مع إشارات مقارنة إلى خط KSC Linux بالإصدار 16.x، كما في سجل الشهادة في هذا المستودع.

> **تذكير مهم:** لا تنشر Kaspersky مخطط امتحان عاماً لإدارة KSC. الموضوعات الاثني عشر في هذا الكتاب منهج يحدده المشروع اعتماداً على سيناريوهات الإدارة الرئيسية في الوثائق الرسمية لـ KSC 15.1، وعبارة «نقاط مهمة للامتحان» تعني هنا ما يُتوقع من مسؤول محترف أن يعرفه في أي تقييم أو مقابلة عمل أو دورة رسمية، لا أسئلة امتحان منشورة.

<a id="topic-1.1"></a>
### 1.1 المعمارية: الـ Administration Server وقاعدة البيانات والـ Network Agent والـ Consoles والتسلسل الهرمي ونقاط التوزيع (Architecture: Administration Server, database, Network Agent, consoles, hierarchy, distribution points)

#### الشرح

**Kaspersky Security Center (KSC)** هو منصة الإدارة المركزية المحلية (On-premises) لمنتجات Kaspersky على الأجهزة الطرفية والـ Servers. وظيفته أن يحول مئات أو آلاف الأجهزة المتفرقة إلى أسطول واحد يُدار من مكان واحد: يكتشف الأجهزة، وينشر عليها البرامج، ويفرض عليها إعدادات موحدة، ويوزع عليها قواعد التحديث، ويجمع منها الأحداث والتقارير. ولفهم أي عطل لاحقاً يجب أن تحفظ صورة المعمارية في ذهنك كما يحفظ مهندس الشبكات الـ Topology.

**المكونات الأساسية:**

1. **الـ Administration Server:** قلب النظام. على Windows يعمل كخدمة باسم `kladminserver` (العملية `klserver.exe`). يحتفظ بقائمة الأجهزة ومجموعات الإدارة والـ Policies والمهام والأحداث، ويستقبل اتصالات الـ Agents، وينفذ مهامه الخاصة مثل تنزيل التحديثات والـ Backup. لا يقوم هو بحماية أي جهاز؛ هو «العقل الإداري» فقط.
2. **قاعدة البيانات (Database):** كل ما يعرفه الـ Server يُخزن في نظام إدارة قواعد بيانات (DBMS) منفصل: Microsoft SQL Server بإصداراته (ومنها Express) أو MySQL أو MariaDB أو PostgreSQL / Postgres Pro بحسب الإصدار والنظام. اسم القاعدة الافتراضي عند التثبيت هو `KAV`. إذا توقفت القاعدة توقف الـ Server عملياً، وإذا امتلأت توقف عن تسجيل الأحداث وتعطلت وظائف كثيرة. لذلك تُعد القاعدة أهم قرار تصميمي بعد اختيار مكان الـ Server.
3. **الـ Network Agent:** برنامج صغير على كل جهاز مُدار (الخدمة `klnagent`). هو وحده من يتحدث مع الـ Administration Server: يتزامن معه، ويستلم الـ Policies والمهام، ويرسل الأحداث وجرد البرامج والـ Hardware، ويبلغ عن حالة الحماية. برنامج الحماية نفسه، مثل **Kaspersky Endpoint Security (KES)**، لا يتصل بالـ Server مباشرة، بل يتلقى إعداداته عبر الـ Network Agent. وهذه أهم حقيقة في المعمارية كلها: **جهاز بلا Network Agent متصل جهاز غير مُدار** حتى لو كان KES مثبتاً عليه. ويُثبت الـ Network Agent على الـ Administration Server نفسه أيضاً.
4. **الـ Consoles (أدوات الإدارة):** يوجد نوعان. **الـ Administration Console** الكلاسيكية المبنية على MMC وتعمل على Windows وتتصل بالـ Server على Port TCP 13291، و**الـ KSC Web Console** التي تعمل في المتصفح؛ المتصفح يتصل بخدمة الـ Web Console (افتراضياً على Port 8080 عبر HTTPS)، وخدمة الـ Web Console تتصل بالـ Server على Port TCP 13299 المخصص للـ Web Console والـ OpenAPI. خط KSC Linux لا يدعم الـ MMC إطلاقاً ويُدار بالـ Web Console فقط، ويجب أن يطابق إصدارها إصدار الـ Server.
5. **إضافات الإدارة (Management plug-ins / Web plug-ins):** كل تطبيق مُدار (KES for Windows، KES for Linux، Kaspersky Security for Windows Server وغيرها) يأتي بإضافة للـ Console تعرض إعداداته داخل الـ Policies والمهام. إذا كانت الإضافة أقدم من إصدار KES على الأجهزة فلن ترى الإعدادات الجديدة، وقد لا تستطيع تعديل الـ Policy أصلاً.
6. **نقطة التوزيع (Distribution point):** ليست Server مستقلاً، بل جهاز عليه Network Agent يُكلَّف بدور إضافي: يخزن نسخة من التحديثات وPackages التثبيت ويوزعها على الأجهزة القريبة منه، ويمكن أن يعمل **Connection gateway** للأجهزة الموجودة خلف DMZ أو في شبكة بعيدة، ويمكنه استكشاف الـ LAN نيابة عن الـ Server. كان اسمها في الإصدارات القديمة «Update agent».

**التسلسل الهرمي للـ Servers (Hierarchy):**

- **الـ Server الثانوي (Secondary Administration Server):** Administration Server كامل له قاعدة بياناته، يظهر كعقدة تحت الـ Server الرئيسي (Primary). يتصل الثانوي بالرئيسي على TCP 13000، ويمكن أن ترث مجموعاته Policies الرئيسي، وتُجمَّع أحداثه وتقاريره عند الرئيسي. يُستخدم عندما يتجاوز عدد الأجهزة قدرة Server واحد، أو عندما يكون للموقع فريق إدارة مستقل، أو عندما تكون الـ Link إلى المركز غير موثوقة.
- **الـ Server الافتراضي (Virtual Administration Server):** Server منطقي داخل Server فعلي واحد، له مجموعاته وPolicies ومسؤولوه، ويشترك في قاعدة بيانات وخدمة الـ Server الفعلي. مصمم أساساً لمقدمي الخدمات المدارة (MSP) وللفصل بين مستأجرين (Tenants)، وله قيود وظيفية موثقة في المساعدة الرسمية، فلا تفترض أنه يملك كل قدرات الـ Server الفعلي.
- **نقطة التوزيع** غالباً هي الجواب الأصح للفرع الصغير بدل Server ثانوي، لأنها لا تحتاج قاعدة بيانات ولا صيانة مستقلة.

**نموذج الاتصال وتدفق البيانات:** الـ Network Agent هو من **يبادر** بالاتصال بالـ Server على TCP 13000 عبر TLS بشكل دوري (فاصل التزامن يُضبط في Policy الـ Network Agent). وعندما يريد الـ Server من الـ Agent أن يتزامن فوراً (مثلاً بعد تعديل Policy) يرسل إشارة على UDP 15000 إلى الجهاز إن كان في الـ LAN، أو يعتمد على **Push server** في نقطة التوزيع (TCP 13295) للأجهزة التي لا تصلها إشارة UDP. ولأن الاتصال الأساسي يبدأ من الجهاز إلى الـ Server، فإن جهازاً خلف NAT يمكن إدارته طالما يصل إلى عنوان الـ Server أو الـ Connection gateway.

| Port | البروتوكول | المستمع | الغرض |
|---|---|---|---|
| 13000 | TCP (TLS) | الـ Administration Server ونقاط التوزيع | اتصالات الـ Network Agents والـ Servers الثانوية |
| 13000 | UDP | الـ Administration Server | معلومات من الـ Agents عن الأجهزة التي تُطفأ |
| 14000 | TCP | الـ Administration Server | اتصال الـ Agent دون TLS (اختياري وقديم، يبقى مغلقاً) |
| 13291 | TCP (TLS) | الـ Administration Server | الـ Administration Console (MMC) |
| 13299 | TCP (TLS) | الـ Administration Server | الـ Web Console والـ OpenAPI |
| 8060 / 8061 | TCP / TCP (TLS) | الـ Administration Server | نشر Packages التثبيت المستقلة عبر HTTP / HTTPS |
| 8080 | TCP (TLS) | خدمة الـ Web Console | دخول المتصفح إلى الـ Web Console |
| 13111 / 15111 | TCP / UDP | KSN Proxy | طلبات سمعة الملفات من الأجهزة عبر الـ Proxy |
| 17000 | TCP (TLS) | Activation proxy | تفعيل التطبيقات من الأجهزة |
| 15000 | UDP | الـ Network Agent على الجهاز | إشارات الإدارة من الـ Server أو نقطة التوزيع |
| 13295 | TCP (TLS) | نقطة التوزيع | اتصالات الأجهزة عند عملها Push server |
| 15001 | UDP | الـ Network Agent على الجهاز | طلبات Multicast من نقطة التوزيع |
| 17111 | HTTPS | KSN Proxy على نقطة التوزيع | طلبات KSN عبر الـ Proxy |
| 19170 | HTTPS (TLS) | الـ Administration Server | الـ Tunneling والاتصال عن بعد بالأجهزة المُدارة |
| 13292 / 13294 | TCP (TLS) | الـ Administration Server | الأجهزة المحمولة / أجهزة حماية UEFI (عند إدارتها فقط) |
| 13296 | TCP (TLS) | الـ Administration Server | نشر الـ Metrics لـ Prometheus |
| 30522 / 30523 | TCP (localhost) | الـ Server والـ Agent | نقل التحديثات محلياً عبر FileTransferBridge |
| 389 / 636 | LDAP / LDAP over TLS | Domain controller | استعلام الـ AD (اكتشاف الأجهزة والحسابات) |
| 22 | SSH | جهاز Linux بلا Agent | التثبيت عن بعد على Linux |

(القيم مطابقة لجدول «Ports used by Kaspersky Security Center» في مساعدة 15.1 وقت كتابة الكتاب؛ راجع الجدول الرسمي لإصدارك قبل أي طلب تغيير في الـ Firewall.)

```mermaid
flowchart TB
    subgraph HQ["المقر الرئيسي"]
        AS["Administration Server<br/>kladminserver"]
        DB[("DBMS<br/>قاعدة KAV")]
        WC["Web Console<br/>HTTPS 8080"]
        AS --- DB
        WC -- "TCP 13299" --> AS
        CL1["أجهزة HQ<br/>Network Agent + KES"] -- "TCP 13000 TLS" --> AS
    end
    MMC["Administration Console<br/>MMC"] -- "TCP 13291" --> AS
    subgraph BR["فرع صغير"]
        DP["نقطة توزيع<br/>Network Agent"]
        CL2["أجهزة الفرع"] -- "TCP 13000" --> DP
    end
    DP -- "TCP 13000 عبر الـ WAN" --> AS
    SEC["Server ثانوي<br/>موقع كبير مستقل"] -- "TCP 13000" --> AS
    AS -. "UDP 15000 طلب تزامن" .-> CL1
```

**كيف تختار التصميم؟** القاعدة العملية: Server واحد مع قاعدة SQL كاملة يكفي معظم المؤسسات المتوسطة؛ تضيف نقاط توزيع في كل فرع أو Subnet كبيرة لتوفير الـ Bandwidth؛ وتلجأ إلى Server ثانوي فقط عند الحاجة الحقيقية (حجم كبير جداً، أو فصل إداري، أو موقع شبه مستقل). وتستخدم الـ Servers الافتراضية للفصل بين شركات عميلة أو شركات تابعة داخل بنية واحدة. وكل Server إضافي يعني قاعدة بيانات إضافية ونسخاً احتياطياً إضافياً وترقية إضافية، فلا تضفه للزينة.

**اعتبارات قاعدة البيانات:** SQL Server Express محدود بحجم 10 GB لكل قاعدة، وهو مناسب للمختبرات والمواقع الصغيرة فقط؛ الأحداث هي المحرك الأول لنمو القاعدة، لذا تُضبط حدود تخزين الأحداث في خصائص الـ Server. ومع الشبكات الكبيرة يُفضَّل DBMS على Server مخصص، مع منح حساب خدمة الـ Administration Server الصلاحيات التي تذكرها المساعدة فقط. وراجع دائماً صفحة «Hardware and software requirements» لإصدارك، لأن قائمة إصدارات DBMS المدعومة تتغير مع كل تحديث.

**KSC for Windows مقابل KSC Linux:** خط Windows (15.1 حالياً) يدعم SQL Server وMySQL/MariaDB وPostgreSQL والـ Consoles الاثنتين. خط Linux (16.x) يعمل على توزيعات Linux المدعومة، ويستخدم MySQL أو MariaDB أو PostgreSQL / Postgres Pro دون SQL Server، ويُدار بالـ Web Console المطابقة فقط. والاثنان يديران منتجات الحماية نفسها، مع فروق في بعض الوظائف يذكرها جدول المقارنة في المساعدة.

#### مثال عملي

شركة `corp.example.com` لديها مقر رئيسي فيه 1,800 جهاز، وفرعان في كل منهما 40 جهازاً عبر WAN Links بطيئة، وشركة تابعة مستقلة إدارياً فيها 300 جهاز يريد فريقها أن يدير Policies خاصة دون أن يرى أجهزة الشركة الأم. التصميم المقترح:

| المكون | القرار | المبرر |
|---|---|---|
| الـ Administration Server | `KSC01` على Windows Server، عنوان 10.0.100.20، باسم بديل DNS `ksc.corp.example.com` | الاسم البديل يسهل نقل الـ Server لاحقاً دون تعديل الـ Agents |
| قاعدة البيانات | SQL Server Standard على `SQL01` بدل Express | 2,200 جهاز مع أحداث 30 يوماً قد تتجاوز 10 GB |
| الفرعان | نقطة توزيع في كل فرع على جهاز مكتبي دائم التشغيل، بنطاق «موقع الشبكة» حسب الـ Subnet | الـ Packages والتحديثات تعبر الـ WAN مرة واحدة |
| الشركة التابعة | Administration Server افتراضي `VS-Subsidiary` | فصل المسؤولين والمجموعات دون Server وقاعدة جديدين |
| الـ Consoles | Web Console على `KSCWEB01` منفصل، والـ MMC على محطة الإدارة فقط | فصل الـ Interface المعرضة للمستخدمين عن الـ Server |

التحقق من صحة البنية بعد التثبيت، من الـ Server ثم من جهاز Client:

```powershell
# على KSC01: الخدمات والمنافذ المستمعة
Get-Service kladminserver, klnagent | Format-Table Name, Status
Get-NetTCPConnection -State Listen -LocalPort 13000,13291,13299 |
    Select-Object LocalPort, OwningProcess

# من جهاز عميل في الفرع: هل يصل إلى نقطة التوزيع والـ Server؟
Test-NetConnection -ComputerName ksc.corp.example.com -Port 13000
Test-NetConnection -ComputerName dp-br1.corp.example.com -Port 13000
```

مخرجات تمثيلية:

```text
Name          Status
----          ------
kladminserver Running
klnagent      Running

LocalPort OwningProcess
--------- -------------
    13000          4120
    13291          4120
    13299          4120

ComputerName     : ksc.corp.example.com
RemotePort       : 13000
TcpTestSucceeded : True
```

#### الأخطاء الشائعة

- **الخلط بين KES والـ Network Agent:** يثبّت المسؤول KES يدوياً ثم يتساءل لماذا لا يظهر الجهاز في الـ Console. الجهاز يحتاج الـ Network Agent ليُدار.
- **SQL Server Express لشبكة كبيرة:** يعمل في الأشهر الأولى ثم تمتلئ القاعدة عند 10 GB فتتوقف الأحداث ويبطؤ كل شيء.
- **Server ثانوي لكل فرع صغير:** يضاعف عبء الصيانة والـ Backup والترقية، بينما نقطة توزيع تؤدي المهمة.
- **نسيان تحديث إضافة الإدارة:** ترقية KES على الأجهزة قبل تثبيت الإضافة المطابقة على كل Console.
- **ربط الـ Agents بعنوان IP مباشر أو باسم الجهاز الفعلي:** يجعل نقل الـ Server أو استعادته على جهاز جديد مشروعاً كاملاً بدل تعديل سجل DNS واحد.
- **فتح TCP 14000 «احتياطاً»:** يسمح باتصال غير مشفر لا حاجة له.
- **افتراض أن الـ Server الافتراضي يملك كل قدرات الـ Server الفعلي** دون قراءة قيوده الموثقة.

#### استكشاف الأعطال

1. **الجهاز لا يظهر مُداراً:** تأكد أولاً من وجود الـ Network Agent وتشغيله (`Get-Service klnagent`)، ثم شغّل `klnagchk.exe` من مجلد الـ Network Agent لترى عنوان الـ Server المخزن ونتيجة محاولة الاتصال.
2. **الاتصال يفشل:** اختبر `Test-NetConnection <server> -Port 13000` من الجهاز. الفشل يعني Firewall أو ACL أو DNS، والنجاح مع فشل الـ Agent يشير إلى الشهادة أو الإعدادات داخل الـ Agent.
3. **الـ Console لا تتصل:** للـ MMC افحص TCP 13291 وحالة `kladminserver`؛ للـ Web Console افحص أن صفحة الدخول تُفتح على 8080، ثم أن خدمة الـ Web Console تصل إلى الـ Server على 13299 وتثق بشهادته.
4. **بطء عام وفشل تسجيل الأحداث:** افحص حجم القاعدة والمساحة الحرة (راجع الموضوع 1.12 وبطاقة TS-KSC-005).
5. **الـ Server الثانوي يظهر غير متصل:** افحص المسار من الثانوي إلى الرئيسي على TCP 13000، وتذكر أنه في تصميم DMZ يمكن عكس الاتجاه بخيار اتصال الرئيسي بالثانوي.
6. **إعدادات جديدة لا تظهر في الـ Policy:** قارن إصدار الإضافة على الـ Console بإصدار KES على الأجهزة.

#### نقاط مهمة للامتحان

- الـ Network Agent هو المكون الوحيد على الجهاز الذي يتصل بالـ Administration Server؛ KES يُدار عبره.
- TCP 13000 (TLS) للـ Agents والـ Servers الثانوية، وTCP 13291 للـ MMC، وTCP 13299 للـ Web Console والـ OpenAPI، و8080 لمتصفح الـ Web Console، وUDP 15000 على الأجهزة.
- SQL Server Express محدود بـ 10 GB للقاعدة، والأحداث هي سبب النمو الأول.
- نقطة التوزيع جهاز عليه Network Agent يخزن التحديثات والـ Packages ويعمل Connection gateway، والـ Server الثانوي Server كامل بقاعدة بياناته.
- الـ Server الافتراضي للفصل بين المستأجرين داخل Server فعلي واحد.
- KSC Linux يُدار بالـ Web Console المطابقة لإصداره فقط ولا يدعم SQL Server.

#### أسئلة مراجعة

1. مسؤول ثبت KES على 20 جهازاً من وسيط USB، ولا تظهر الأجهزة كمُدارة في KSC. ما السبب الأرجح وما الحل؟
   <details><summary>الإجابة</summary>لم يُثبت الـ Network Agent على هذه الأجهزة أو لم يُضبط على عنوان الـ Server. الحل: تثبيت الـ Network Agent بـ Package تحمل عنوان الـ Server الصحيح (مثلاً بـ Package مستقلة تضم الـ Agent وKES)، ثم التحقق بـ `klnagchk`.</details>
2. فرع فيه 35 جهازاً على WAN Link بطيئة. هل تختار Server ثانوياً أم نقطة توزيع؟ ولماذا؟
   <details><summary>الإجابة</summary>نقطة توزيع، لأنها تخزن التحديثات والـ Packages محلياً فتعبر الـ WAN مرة واحدة، ولا تحتاج قاعدة بيانات أو ترقية أو نسخاً احتياطياً مستقلاً كالـ Server الثانوي.</details>
3. صفحة دخول الـ Web Console تُفتح، لكن الدخول يفشل برسالة عدم الاتصال بالـ Server. أي مسار تفحص؟
   <details><summary>الإجابة</summary>المسار من خدمة الـ Web Console إلى الـ Administration Server على TCP 13299 (Web Console وOpenAPI)، والثقة بشهادة الـ Server؛ أما المتصفح فقد وصل بالفعل إلى 8080.</details>
4. لماذا يُنصح بأن تشير الـ Agents إلى اسم DNS بديل مثل `ksc.corp.example.com`؟
   <details><summary>الإجابة</summary>لأن نقل الـ Server أو استعادته على جهاز جديد يصبح تعديلاً لسجل DNS واحد، بدل تغيير العنوان في كل Agent بـ `klmover` أو بمهمة.</details>
5. شركة خدمات مدارة تريد إدارة خمس شركات عميلة بفصل كامل للمسؤولين والمجموعات، دون خمس قواعد بيانات. ما الميزة المناسبة؟
   <details><summary>الإجابة</summary>الـ Administration Servers الافتراضية داخل Server فعلي واحد، لكل شركة عميلة Server افتراضي بمجموعاته وPolicies ومسؤوليه.</details>
6. ما دور UDP 15000 على الأجهزة، وماذا يحدث لو أُغلق؟
   <details><summary>الإجابة</summary>يستقبل الـ Agent عليه إشارات الإدارة (مثل طلب التزامن الفوري). لو أُغلق تبقى الإدارة تعمل لأن الـ Agent يتصل دورياً على TCP 13000، لكن التغييرات تصل عند التزامن التالي لا فوراً.</details>

#### اللابات وبنك الأسئلة

- [ksc-lab-01-01 — تثبيت KSC 15.1 مع SQL Server Express (مستوى أساسي)](../../../kaspersky/01-architecture-and-deployment/labs/ksc-lab-01-01-administration-server-install/README.md)
- [ksc-lab-01-02 — Web Console على Host منفصل، Server ثانوي وServer افتراضي (مستوى متوسط)](../../../kaspersky/01-architecture-and-deployment/labs/ksc-lab-01-02-web-console-hierarchy-virtual-servers/README.md)
- [ksc-lab-01-03 — نشر KSC Linux 16.x مع PostgreSQL وصيد خمسة أعطال (مستوى متقدم)](../../../kaspersky/01-architecture-and-deployment/labs/ksc-lab-01-03-ksc-linux-deployment-fault-hunt/README.md)
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/kaspersky-ksc/1.1.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).

<a id="topic-1.2"></a>
### 1.2 تثبيت الـ Administration Server والـ Web Console وإعدادهما الأولي (Installation and initial configuration of the Administration Server and Web Console)

#### الشرح

التثبيت الجيد لـ KSC يبدأ قبل تشغيل ملف الإعداد بأيام: تخطيط الاسم والعنوان، والحسابات، وقاعدة البيانات، والمجلد المشترك، والـ Firewall، والـ License. أغلب مشكلات الإنتاج التي يراها المهندسون بعد سنة كان يمكن منعها بقرار صحيح في هذه المرحلة.

**1. قائمة ما قبل التثبيت (Pre-installation checklist):**

| البند | القرار الموصى به | لماذا |
|---|---|---|
| نظام التشغيل | إصدار Windows Server مدعوم في صفحة المتطلبات لإصدارك، عضو في الـ Domain | الدعم الرسمي ومصادقة Windows مع SQL |
| الاسم | اسم ثابت مع سجل DNS بديل (CNAME أو A) للـ Agents | سهولة النقل والاستعادة |
| DBMS | Express للمختبر والمواقع الصغيرة، إصدار كامل للإنتاج المتوسط والكبير | حد 10 GB في Express |
| حساب الخدمة | الحساب المحلي الذي ينشئه الإعداد تلقائياً، أو حساب Domain مخصص (أو gMSA حيث يدعمها الإصدار) مع SQL بعيد | مصادقة Windows على SQL البعيد |
| المجلد المشترك | `KLSHARE` على قرص بيانات منفصل بمساحة كافية | يخزن الـ Packages والتحديثات ويكبر بسرعة |
| الـ Firewall | قواعد صريحة للـ Ports المطلوبة فقط | قابلية التدقيق، وتجنب الاعتماد على الاستثناءات التلقائية حين تدار القواعد بالـ Group Policy |
| الـ License | مفتاح أو ملف License تجاري أو تجريبي | يحدد الوظائف المتاحة (مثل إدارة الثغرات والتشفير) |
| التوافر القانوني | التحقق من جواز شراء المنتج وتشغيله في بلدك | منتجات Kaspersky ممنوعة البيع في بعض الدول |

**2. نوعا التثبيت:**

- **التثبيت القياسي (Standard installation):** قيم افتراضية في أغلب الشاشات؛ يصلح للمختبرات والشبكات الصغيرة.
- **التثبيت المخصص (Custom installation):** تختار فيه المكونات (مثل دعم الأجهزة المحمولة)، ونوع DBMS واسم الـ Instance واسم القاعدة، وحساب الخدمة، والمجلد المشترك، والـ Ports. استخدمه لأي إنتاج.

**3. تسلسل التثبيت على Windows:**

1. ضم الـ Server إلى الـ Domain وإنشاء الحسابات في AD: حساب خدمة (مثل `CORP\svc-ksc`) إذا كان SQL بعيداً، وحساب منفصل لمهام التثبيت عن بعد (`CORP\svc-ksc-install`) له صلاحية مسؤول محلي على الأجهزة فقط، ومجموعة لمسؤولي KSC (`CORP\GG-KSC-Admins`).
2. تثبيت DBMS المدعوم. مع SQL باسم Instance مسمى (Named instance) تذكر أن خدمة SQL Browser تلزم لاكتشاف الـ Port الديناميكي، أو ثبّت Port الـ Instance صراحة.
3. تنزيل الـ Package الكاملة لـ KSC من الموقع الرسمي والتحقق من توقيعها الرقمي.
4. تشغيل الإعداد واختيار **Custom installation**، ثم اختيار المكونات، ثم DBMS والـ Instance، ثم حساب الخدمة، ثم مسار `KLSHARE`، ثم الـ Ports (اتركها افتراضية إلا عند تعارض).
5. تثبيت **KSC Web Console** (خيار في الإعداد أو مثبت منفصل)، واختيار الـ Port (8080 افتراضياً) والشهادة وعنوان الـ Administration Server الذي ستتصل به (Port 13299). على Host منفصل يجب أن تثق الـ Web Console بشهادة الـ Server.
6. تشغيل **معالج البدء السريع (Quick Start Wizard)** عند أول اتصال.
7. تثبيت إضافات الإدارة (Management plug-ins) للـ MMC، والإضافات الويب (Web plug-ins) للـ Web Console، بإصدار KES الذي ستنشره.

**4. معالج البدء السريع:** يمر بك على الإعدادات التي لا يعمل النظام دونها: إضافة الـ License، والمشاركة في **Kaspersky Security Network (KSN)** وقبول بيانها، وإعداد الوصول إلى الإنترنت والـ Proxy، وإعدادات الإشعارات بالبريد، وإنشاء مهمة **Download updates to the Administration Server repository**، وإنشاء Policy افتراضية لـ KES ومهام أساسية (التحديث والفحص)، وأحياناً تهيئة اكتشاف الأجهزة. يمكنك إعادة تشغيله لاحقاً، لكن كل ما ينشئه يمكن تعديله يدوياً أيضاً.

**5. الإعداد الأولي بعد المعالج (ما يفعله المحترف في اليوم الأول):**

- إضافة مجموعة AD للمسؤولين في **إعدادات الأمان للـ Server** بأدوار مناسبة (مثل مسؤول كامل لفريق صغير، وأدوار قراءة فقط لفريق المراقبة)، وتقليل الاعتماد على الحسابات المحلية.
- ضبط **حدود تخزين الأحداث** فوراً، خاصة مع Express.
- جدولة مهمة **Backup of Administration Server data** إلى مسار خارج الـ Server، مع كلمة مرور قوية تُحفظ في خزنة كلمات المرور.
- مراجعة شهادة الـ Server: الإعداد ينشئ شهادة ذاتية التوقيع افتراضياً، ويمكن إصدار شهادة من PKI داخلية بشروط توثقها المساعدة. **أي تغيير غير مخطط لشهادة الـ Server يقطع ثقة الـ Agents به.**
- تفعيل المصادقة الثنائية لحسابات المسؤولين حيث يدعمها إصدارك.
- إنشاء هيكل مجموعات أولي (Workstations / Servers / Pilot) قبل نشر أي Agent.

**6. KSC Linux باختصار:** تثبيت DBMS المدعوم (مثلاً PostgreSQL)، ثم Package الـ Administration Server (`.deb` أو `.rpm`) وتشغيل Script ما بعد التثبيت الذي يسألك عن القاعدة وحساب الخدمة والمستخدم المسؤول، ثم تثبيت Web Console بالإصدار نفسه. لا MMC هنا، وتُضبط قواعد الـ Firewall بأدوات النظام (ufw أو firewalld).

```mermaid
flowchart LR
    A["تخطيط: اسم وDNS بديل<br/>حسابات وDBMS وKLSHARE"] --> B["تثبيت DBMS<br/>والتحقق منه"]
    B --> C["Custom installation<br/>للـ Administration Server"]
    C --> D["Web Console<br/>8080 → 13299"]
    D --> E["Quick Start Wizard<br/>ترخيص، KSN، تحديثات، Policy"]
    E --> F["اليوم الأول: أدوار المسؤولين<br/>حدود الأحداث، النسخ الاحتياطي"]
    F --> G["إضافات الإدارة<br/>ثم نشر الـ Agents"]
```

#### مثال عملي

تثبيت `KSC01` (10.0.100.20) في `corp.example.com` مع SQL Server Express على الجهاز نفسه للمختبر. أولاً قواعد Firewall صريحة قابلة للتدقيق:

```powershell
$grp = 'Kaspersky Security Center'
New-NetFirewallRule -DisplayName 'KSC - Network Agent TLS (TCP 13000)' -Direction Inbound `
    -Protocol TCP -LocalPort 13000 -Action Allow -Profile Domain -Group $grp
New-NetFirewallRule -DisplayName 'KSC - Device shutdown info (UDP 13000)' -Direction Inbound `
    -Protocol UDP -LocalPort 13000 -Action Allow -Profile Domain -Group $grp
New-NetFirewallRule -DisplayName 'KSC - Administration Console (TCP 13291)' -Direction Inbound `
    -Protocol TCP -LocalPort 13291 -RemoteAddress 10.0.100.0/24 -Action Allow -Profile Domain -Group $grp
New-NetFirewallRule -DisplayName 'KSC - Web Console HTTPS (TCP 8080)' -Direction Inbound `
    -Protocol TCP -LocalPort 8080 -RemoteAddress 10.0.100.0/24 -Action Allow -Profile Domain -Group $grp
```

ثم التحقق من قاعدة البيانات بعد التثبيت:

```powershell
Get-Service 'MSSQL$KSCSQL' | Format-Table Name, Status
sqlcmd -S .\KSCSQL -E -Q "SELECT name, state_desc FROM sys.databases WHERE name = 'KAV'"
Get-SmbShare -Name KLSHARE | Format-Table Name, Path
```

مخرجات تمثيلية:

```text
Name           Status
----           ------
MSSQL$KSCSQL   Running

name  state_desc
----  ----------
KAV   ONLINE

Name    Path
----    ----
KLSHARE D:\KLSHARE
```

وفي الـ Web Console بعد المعالج: افتح *Administration Server > Properties* وراجع حدود الأحداث، وافتح *Tasks* وتأكد من وجود مهمتي التنزيل إلى المستودع والـ Backup، وافتح *Licensing* وتأكد من الوظائف المتاحة في الـ License.

#### الأخطاء الشائعة

- **استخدام Domain Admin حساباً لمهام التثبيت عن بعد:** الحساب يُخزن في المهام ويُستخدم على أجهزة كثيرة، وتسريبه من جهاز مخترق يسقط الـ Domain كله.
- **وضع `KLSHARE` على قرص النظام:** الـ Packages والتحديثات تملأ القرص فيتوقف الـ Server ونظام التشغيل معاً.
- **SQL Instance مسمى دون SQL Browser أو Port ثابت:** يتوقف الإعداد عند خطوة قاعدة البيانات.
- **تجاهل اختيار KSN في المعالج دون الرجوع إلى قواعد الخصوصية المعتمدة في المؤسسة:** إما مشاركة بيانات غير مقبولة تنظيمياً، أو تعطيل حماية سحابية مفيدة دون قرار واعٍ.
- **ترقية الـ Server دون الـ Web Console المطابقة** (إلزامي في KSC Linux).
- **تأجيل مهمة الـ Backup:** أول عطل في القاعدة يعني فقدان الشهادة ومفاتيح الاسترداد.
- **الاعتماد على الاستثناءات التلقائية في الـ Firewall** في بيئة تدير القواعد مركزياً بالـ Group Policy مع تعطيل دمج القواعد المحلية.

#### استكشاف الأعطال

1. **الإعداد يتوقف عند قاعدة البيانات:** `Get-Service MSSQL*` وتأكد من اسم الـ Instance، وتشغيل SQL Browser للـ Instance المسمى، وصلاحية الحساب في إنشاء قاعدة بيانات.
2. **«Administration Server is unavailable» في الـ MMC:** حالة `kladminserver`، و`Test-NetConnection KSC01 -Port 13291`، وصحة الاسم في DNS.
3. **الـ Web Console تفتح ولا تسجل الدخول:** خدمات الـ Web Console تعمل؟ الاتصال بـ 13299؟ الثقة بالشهادة عند الـ Host المنفصل؟ تطابق الإصدار مع الـ Server في Linux؟
4. **الـ Policy تظهر «plug-in not installed»:** ثبّت إضافة الإدارة لإصدار KES المعني على كل Console.
5. **سجلات الإعداد:** يكتب الإعداد سجلات في مجلد مؤقت للمستخدم الذي شغله؛ ابحث فيها عن أول خطأ لا آخره. ومع KSC Linux راجع مخرجات Script ما بعد التثبيت وسجلات النظام.
6. **الـ Agents لا تثق بالـ Server بعد إعادة تثبيت:** الشهادة تغيرت؛ استعد الشهادة من الـ Backup بدل إعادة نشر كل الـ Agents.

#### نقاط مهمة للامتحان

- التثبيت المخصص (Custom) هو الخيار الصحيح للإنتاج: اختيار DBMS والحساب والـ Ports والمجلد المشترك.
- المجلد المشترك الافتراضي `KLSHARE` يخزن الـ Packages والتحديثات، واسم القاعدة الافتراضي `KAV`.
- معالج البدء السريع: الـ License وKSN والوصول إلى الإنترنت والإشعارات ومهمة تنزيل التحديثات وPolicy ومهام KES الافتراضية.
- الـ Web Console تستقبل المتصفح على 8080 وتتصل بالـ Server على 13299، وفي Linux يجب أن يطابق إصدارها إصدار الـ Server.
- حساب التثبيت عن بعد منفصل بصلاحية مسؤول محلي فقط، وليس Domain Admin.
- شهادة الـ Server أساس ثقة الـ Agents؛ تُنسخ احتياطياً ولا تُغير دون خطة.

#### أسئلة مراجعة

1. ما الفرق العملي بين التثبيت القياسي والتثبيت المخصص، ومتى تختار كلاً منهما؟
   <details><summary>الإجابة</summary>القياسي يستخدم قيماً افتراضية ويناسب المختبر والشبكات الصغيرة. المخصص يتيح اختيار المكونات وDBMS والـ Instance واسم القاعدة وحساب الخدمة والمجلد المشترك والـ Ports، ويُختار لأي بيئة إنتاج.</details>
2. توقف الإعداد عند خطوة الاتصال بـ `SQL01\KSC`. اذكر ثلاثة أسباب محتملة.
   <details><summary>الإجابة</summary>خدمة SQL Browser متوقفة أو محجوبة فلا يُكتشف Port الـ Instance المسمى؛ الـ Firewall على SQL01 يمنع الـ Port؛ الحساب المستخدم ليس له صلاحية إنشاء قاعدة البيانات (أو اسم الـ Instance خاطئ).</details>
3. لماذا تُنشأ مهمة الـ Backup في اليوم الأول بدل تأجيلها؟
   <details><summary>الإجابة</summary>لأن النسخة تحتوي القاعدة وإعدادات الـ Server وشهادته وبيانات مفاتيح التشفير؛ فقدانها يعني أن الـ Agents لن تثق بـ Server مُعاد بناؤه، وقد تضيع بيانات استرداد الأقراص المشفرة.</details>
4. ثبّت مسؤول Web Console على Host منفصل، والدخول يفشل. ما الذي يجب ضبطه على هذا الـ Host؟
   <details><summary>الإجابة</summary>عنوان الـ Administration Server والـ Port 13299 في إعداد الـ Web Console، والثقة بشهادة الـ Server (تقديم ملف الشهادة أثناء الإعداد)، والسماح بالاتصال على 13299 في الـ Firewall بين الجهازين.</details>
5. ما الإعدادات الأولى التي تضبطها بعد معالج البدء السريع مباشرة؟
   <details><summary>الإجابة</summary>أدوار المسؤولين عبر مجموعات AD، وحدود تخزين الأحداث، ومهمة الـ Backup إلى مسار خارجي بكلمة مرور محفوظة في خزنة، ومراجعة الشهادة، وهيكل المجموعات الأولي، وتثبيت إضافات الإدارة لإصدار KES المستهدف.</details>
6. ما الفرق في الـ Consoles عند تثبيت KSC Linux مقارنة بـ KSC for Windows؟
   <details><summary>الإجابة</summary>KSC Linux لا يدعم الـ Administration Console (MMC) ويُدار بالـ Web Console فقط، ويجب أن يطابق إصدار الـ Web Console إصدار الـ Server، ولا يدعم Microsoft SQL Server كقاعدة بيانات.</details>

#### اللابات وبنك الأسئلة

- [ksc-lab-01-01 — تثبيت KSC 15.1 مع SQL Server Express (مستوى أساسي)](../../../kaspersky/01-architecture-and-deployment/labs/ksc-lab-01-01-administration-server-install/README.md)
- [ksc-lab-01-02 — Web Console على Host منفصل، Server ثانوي وServer افتراضي (مستوى متوسط)](../../../kaspersky/01-architecture-and-deployment/labs/ksc-lab-01-02-web-console-hierarchy-virtual-servers/README.md)
- [ksc-lab-01-03 — نشر KSC Linux 16.x مع PostgreSQL وصيد خمسة أعطال (مستوى متقدم)](../../../kaspersky/01-architecture-and-deployment/labs/ksc-lab-01-03-ksc-linux-deployment-fault-hunt/README.md)
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/kaspersky-ksc/1.2.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).
