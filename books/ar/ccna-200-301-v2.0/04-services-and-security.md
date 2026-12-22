## الفصل 4 — خدمات الشبكة والأمان (Network Services and Security)

يجمع هذا الفصل الخدمات التي تجعل الشبكة قابلة للإدارة والاستخدام بأمان، ووزنه في المخطط 20%. يبدأ بحماية الـ Management Plane نفسه: من يدخل إلى الجهاز وكيف يُتحقق من هويته محلياً أو عبر AAA Server بـ TACACS+ وRADIUS (4.1)، وكيف تُنقل ملفات الإعدادات والصور بأمان عبر SFTP وSCP بدلاً من TFTP وFTP (4.2). ثم ينتقل إلى خدمتين يعتمد عليهما كل مستخدم: الـ NAT/PAT على موجهات IOS XE (4.3)، وسجلات DNS التي تجعل الوصول إلى الأجهزة والمواقع والـ Mail Servers ممكناً بالاسم، مع طريقة تشخيص أعطالها (4.4).

النصف الثاني من الفصل أمني بالكامل: شبكات IPsec VPN بنوعيها وبروتوكولاتها ووضعي النقل والـ Tunnel (4.5)، والـ ACLs في IPv4 بأنواعها القياسية والموسعة والمرقمة والمسماة (4.6)، ثم خمس ميزات لأمان الطبقة الثانية على الـ Access Switch، هي DHCP Snooping وDAI والتحكم بالعواصف (Storm control) وحارس إعلانات الـ Router في IPv6 (RA Guard) وأمان الـ Ports (4.7.a إلى 4.7.e). لاحظ أن أفعال المخطط هنا عملية في الغالب (Configure وManage وDiagnose)، فالمطلوب أن تكتب الإعدادات وتقرأ مخرجات التحقق وتحدد سبب العطل، لا أن تحفظ التعريفات فقط. والموضوع الوحيد الوصفي هو 4.5.

<a id="topic-4.1"></a>
### 4.1 — إعداد أجهزة الشبكة بأسماء مستخدمين محلية وكعميل AAA عبر TACACS+ وRADIUS للإدارة (Configure network devices with local usernames and as an AAA client (TACACS+ and RADIUS) for management)

#### الشرح

هذا الموضوع يخص **الوصول الإداري (Management access)**: المهندس الذي يدخل إلى الـ Router أو الـ Switch عبر الـ Console أو SSH ليقرأ الحالة أو يغير الإعدادات. وفي الإصدار 2.0 دُمج فيه ما كان موزعاً في الإصدار 1.1 بين كلمات المرور المحلية ومفاهيم AAA، وأصبح الفعل **Configure**، فالمطلوب أن تكتب الإعدادات بنفسك في الحالتين: قاعدة مستخدمين محلية على الجهاز، وجهاز يعمل كـ **Client لـ AAA Server** مركزي.

**أولاً: أسماء المستخدمين المحلية (Local usernames).** كلمة مرور مشتركة على خطوط VTY (`password` مع `login`) لا تعرف من دخل، ولا يمكن سحبها من شخص واحد. البديل حساب لكل مهندس بالأمر `username <name> privilege <0-15> secret <password>`، ثم إلزام الخطوط باستخدام هذه القاعدة بالأمر `login local`. نقاط يجب ضبطها:

- **نوع التخزين:** `secret` يخزن الكلمة بدالة تجزئة (Hash). في إصدارات IOS XE الحديثة تستطيع اختيار الخوارزمية بـ `algorithm-type scrypt` (النوع 9) أو `sha256` (النوع 8)، وهما أقوى من MD5 القديم (النوع 5). أما `username ... password` فيخزن الكلمة نصاً واضحاً أو بالنوع 7 إذا فُعل `service password-encryption`، والنوع 7 تشويش يمكن عكسه بسهولة وليس تشفيراً حقيقياً.
- **مستوى الامتياز (Privilege level):** من 0 إلى 15. المستوى 1 هو وضع المستخدم `>`، والمستوى 15 هو الوضع المميز `#`. الحساب الذي ليس له مستوى صريح يدخل بالمستوى 1، ثم يحتاج إلى `enable secret` ليرتقي.
- **حماية الخطوط:** `transport input ssh` على `line vty 0 15` يمنع Telnet، و`exec-timeout` ينهي الـ Sessions الخاملة، و`login block-for` يوقف محاولات الدخول مؤقتاً بعد عدد من الإخفاقات، و`security passwords min-length` يفرض طولاً أدنى لكلمات المرور الجديدة.

**ثانياً: الجهاز كـ AAA Client.** عندما يكبر عدد الأجهزة يصبح إنشاء حساب على كل جهاز وحذفه عند مغادرة موظف أمراً غير عملي. الحل أن تُحفظ الهويات في **AAA Server** (مثل Cisco ISE أو أي RADIUS/TACACS+ Server آخر)، ويكون الجهاز **Client (AAA client)** يرسل إليه بيانات الدخول ويطبق قراره. ويُسمى الجهاز في مصطلحات الـ Server باسم Network Access Device أو Network Device. خطوات الإعداد المنطقية دائماً:

1. إنشاء حساب محلي احتياطي بالمستوى 15 **قبل** أي شيء آخر.
2. تفعيل إطار عمل AAA بالأمر `aaa new-model`. بعد هذا الأمر يتوقف `login local` و`password` على الخطوط عن العمل، وتحكم قوائم الطرق (Method lists) عملية الدخول. وإذا لم توجد قائمة `default` يطبق IOS المصادقة المحلية على الخطوط غير الـ Console.
3. تعريف الـ Server: `tacacs server <name>` أو `radius server <name>`، وتحته `address ipv4` والمفتاح المشترك `key` الذي يجب أن يطابق ما سُجل للجهاز في الـ Server.
4. تجميع الـ Servers في مجموعة `aaa group server tacacs+|radius <group>`.
5. كتابة قوائم الطرق: `aaa authentication login`، و`aaa authorization exec` (ليعطي الـ Server مستوى الامتياز مباشرة)، و`aaa accounting`.
6. ربط القوائم بالخطوط إن كانت مسماة (`login authentication <list>`)، وتحديد الـ Source Interface بـ `ip tacacs source-interface` أو `ip radius source-interface` حتى يصل الطلب بالعنوان المسجل في الـ Server.

**قائمة الطرق تعمل بالترتيب:** في `group TAC-GRP local` يُسأل الـ Server أولاً، ولا يُنتقل إلى `local` إلا إذا **لم يرد أي Server** (خطأ أو Timeout). أما إذا رد الـ Server بالرفض (FAIL) فالدخول مرفوض نهائياً.

**المقارنة التي يركز عليها الامتحان:**

| المعيار | TACACS+ | RADIUS |
|---|---|---|
| النقل والـ Port | TCP 49 | UDP 1812 للمصادقة و1813 للمحاسبة (وقديماً 1645 و1646) |
| ما يُشفر | جسم الرسالة كاملاً | حقل كلمة المرور فقط |
| فصل AAA | يفصل المصادقة والتفويض والمحاسبة | يجمع المصادقة والتفويض في رد واحد |
| تفويض كل أمر | مدعوم (`aaa authorization commands`) | غير متاح عملياً |
| الاستخدام الأشهر | إدارة الأجهزة (Device administration) | وصول المستخدمين إلى الشبكة (802.1X والـ Wireless وVPN)، ويمكن استخدامه للإدارة أيضاً |
| المعيار | من Cisco، ووُثق في RFC 8907 | معيار مفتوح (RFC 2865 و2866) |

مع RADIUS للإدارة يعيد الـ Server مستوى الامتياز في سمة خاصة بـ Cisco (`shell:priv-lvl=15` ضمن `cisco-av-pair`)، ولذلك تحتاج `aaa authorization exec` حتى يُطبق.

```mermaid
sequenceDiagram
    participant A as "المهندس (SSH)"
    participant R as "R1 عميل AAA"
    participant T as "خادم TACACS+ 10.0.100.21"
    A->>R: اسم المستخدم وكلمة المرور
    R->>T: START مصادقة على TCP 49
    T-->>R: PASS
    R->>T: طلب تفويض exec
    T-->>R: priv-lvl=15
    R->>T: سجل محاسبة start
    R-->>A: R1#
    Note over R,T: إذا لم يرد الخادم تُستخدم القاعدة المحلية
```

#### مثال عملي

لدينا Router يعمل بـ IOS XE اسمه R1، والـ Interface المخصصة للإدارة فيه هي `Loopback0` بالعنوان `10.0.99.1`. المطلوب: TACACS+ للمهندسين مع RADIUS Server ثانٍ لمجموعة أخرى من الأجهزة، والـ Console يعمل محلياً دائماً حتى لو تعطلت الـ Servers.

```text
R1(config)# username netadmin privilege 15 algorithm-type scrypt secret CHANGE_ME_LAB_ONLY
R1(config)# enable algorithm-type scrypt secret CHANGE_ME_LAB_ONLY
R1(config)# aaa new-model
R1(config)# tacacs server TAC1
R1(config-server-tacacs)# address ipv4 10.0.100.21
R1(config-server-tacacs)# key CHANGE_ME_LAB_ONLY
R1(config-server-tacacs)# exit
R1(config)# radius server RAD1
R1(config-radius-server)# address ipv4 10.0.100.22 auth-port 1812 acct-port 1813
R1(config-radius-server)# key CHANGE_ME_LAB_ONLY
R1(config-radius-server)# exit
R1(config)# aaa group server tacacs+ TAC-GRP
R1(config-sg-tacacs+)# server name TAC1
R1(config-sg-tacacs+)# exit
R1(config)# ip tacacs source-interface Loopback0
R1(config)# aaa authentication login default group TAC-GRP local
R1(config)# aaa authentication login CONSOLE local
R1(config)# aaa authorization exec default group TAC-GRP local
R1(config)# aaa accounting exec default start-stop group TAC-GRP
R1(config)# line console 0
R1(config-line)# login authentication CONSOLE
R1(config-line)# line vty 0 15
R1(config-line)# transport input ssh
R1(config-line)# exec-timeout 10 0
```

يفترض المثال أن SSH مُعد مسبقاً على R1 (Hostname واسم نطاق ومفتاح RSA و`ip ssh version 2`) كما في القسم 4.2. وعرّفنا `RAD1` هنا لترى صيغة RADIUS، ولو أردنا استخدامه لأنشأنا له `aaa group server radius RAD-GRP` وأشرنا إليه في قائمة طرق. التحقق (مخرجات تمثيلية ومختصرة):

```text
R1# show aaa servers
TACACS+: id 1, priority 1, host 10.0.100.21, auth-port 49, acct-port 49
     State: current UP, duration 3600s, previous duration 0s
     ...
     Authen: request 4, timeouts 0, failover 0, retransmission 0
             Response: accept 3, reject 1, challenge 0
R1# show users
    Line       User       Host(s)              Idle       Location
*  2 vty 0     netadmin   idle                 00:00:00 10.0.99.50
```

عداد `reject 1` يعني أن الـ Server رد ورفض محاولة واحدة، أي أن الاتصال بالـ Server سليم والمشكلة في بيانات المستخدم.

#### الأخطاء الشائعة

- **تفعيل `aaa new-model` من داخل SSH Session قبل إنشاء حساب محلي:** تطلب خطوط VTY فوراً اسم مستخدم من القاعدة المحلية الفارغة، فتُغلق على نفسك.
- **وضع `local` قبل الـ Server في القائمة:** عندها لا يُسأل الـ Server أبداً لمن له حساب محلي، وتفقد السجل المركزي.
- **الظن أن رفض الـ Server يؤدي إلى تجربة الحساب المحلي.** الانتقال يحدث عند عدم الرد فقط.
- **مفتاح مشترك مختلف بين الجهاز والـ Server:** مع TACACS+ لا يستطيع الطرفان فك تشفير الرسائل فتظهر أخطاء أو مهلات، ومع RADIUS يتجاهل بعض الـ Servers الطلب ويرفضه بعضها لأن كلمة المرور تُفك بشكل خاطئ، حسب الـ Server وإعداداته. وفي الحالتين يسجل الـ Server عادة خطأ «shared secret» يدل على السبب.
- **عدم تسجيل الـ Source Interface في الـ Server:** الطلب يخرج من Interface أخرى بعنوان لا يعرفه الـ Server فيُهمل.
- **نسيان `aaa authorization exec`:** يدخل المهندس بنجاح لكن إلى `R1>` بالمستوى 1 لا إلى `R1#`.

#### استكشاف الأعطال

1. الأمر `show aaa servers` يوضح حالة كل Server (UP أو DEAD) وعدادات الطلبات والقبول والرفض والمهلات. مهلات متزايدة دون ردود تعني مشكلة وصول أو Port أو مفتاح.
2. الأمر `test aaa group TAC-GRP netadmin CHANGE_ME_LAB_ONLY legacy` (الصيغة حسب الإصدار) يختبر الـ Server دون الخروج من الـ Session الحالية.
3. الأوامر `debug aaa authentication` و`debug tacacs` أو `debug radius` في بيئة الاختبار تعرض الطريقة التي جُربت والانتقال إلى `local`.
4. الأمر `ping 10.0.100.21 source Loopback0` يتحقق من المسار انطلاقاً من الـ Source Interface نفسها.
5. إذا دخل المستخدم لكنه في المستوى الخطأ فالمشكلة في التفويض أو في السمة التي يعيدها الـ Server، لا في المصادقة.

#### نقاط مهمة للامتحان

- الأمر `login local` يستخدم قاعدة المستخدمين المحلية دون AAA، وبعد `aaa new-model` تحل محله قوائم الطرق.
- يعمل TACACS+ على TCP 49 ويشفر الرسالة كاملة ويفصل الوظائف الثلاث ويدعم تفويض الأوامر؛ RADIUS على UDP 1812/1813 ويشفر كلمة المرور فقط.
- في قائمة الطرق يُنتقل إلى الطريقة التالية عند عدم الرد (ERROR) فقط، لا عند الرفض (FAIL).
- الخيار `secret` يخزن تجزئة، والنوع 7 الناتج عن `service password-encryption` قابل للعكس.
- المستوى 15 هو الوضع المميز، والمستوى 1 وضع المستخدم، و`aaa authorization exec` يجعل الـ Server يحدد المستوى عند الدخول.

#### أسئلة مراجعة

1. مهندس أضاف `aaa new-model` على Switch عن بعد عبر SSH ثم انقطعت جلسته ولم يستطع الدخول مجدداً. ما السبب الأرجح وما الوقاية؟
   <details><summary>الإجابة</summary>بعد `aaa new-model` ودون قائمة طرق تطلب خطوط VTY المصادقة من القاعدة المحلية، ولم يكن فيها حساب. الوقاية: إنشاء `username ... privilege 15 secret ...` أولاً، ثم كتابة قوائم الطرق، ثم اختبار الدخول من Session ثانية قبل إغلاق الأولى.</details>
2. القائمة `aaa authentication login default group TAC-GRP local`، والـ Server يعمل لكنه لا يعرف المستخدم `backup` الموجود محلياً فقط. هل يدخل `backup`؟
   <details><summary>الإجابة</summary>لا، لأن الـ Server رد بالرفض، والرفض ينهي المحاولة. الحساب المحلي يُستخدم فقط إذا لم يرد أي Server في المجموعة.</details>
3. فريق الأمن يريد تسجيل كل أمر يكتبه المهندسون والسماح لبعضهم بأوامر `show` فقط. أي بروتوكول تختار ولماذا؟
   <details><summary>الإجابة</summary>TACACS+، لأنه يفصل التفويض عن المصادقة ويدعم تفويض كل أمر ومحاسبة الأوامر، ويشفر الرسالة كاملة فلا تظهر الأوامر واضحة على الشبكة.</details>
4. يدخل المهندسون عبر RADIUS بنجاح لكنهم يصلون إلى `R1>` رغم أن الـ Server مضبوط لإعطائهم المستوى 15. ما الإعداد الناقص على الـ Router؟
   <details><summary>الإجابة</summary>`aaa authorization exec default group <RADIUS-group> local` أو ما يعادلها، لأن الـ Router لا يطبق سمة `priv-lvl` التي يعيدها الـ Server إلا إذا طلب تفويض exec.</details>
5. يظهر في `show aaa servers` أن عدد الطلبات يزيد والمهلات تزيد معه، وعدد القبول والرفض صفر. اذكر سببين محتملين.
   <details><summary>الإجابة</summary>الـ Server لا يصل إليه الطلب أو لا يرد: مسار غير موجود أو Firewall يمنع TCP 49 أو UDP 1812، أو أن الطلب يخرج من Source Interface غير مسجلة في الـ Server، أو أن المفتاح المشترك مختلف فيتجاهل الـ Server الطلب.</details>

#### اللابات وبنك الأسئلة

- [Lab 01-01: شبكة مكتب صغير مع التحقق بـ CDP وLLDP](../../../ccna/01-network-fundamentals/labs/ccna-lab-01-01-small-office-network/README.md) — المستوى الأساسي.
- [Lab 20-01: الإعداد الأولي للـ Router والتقوية وSSH](../../../ccna/20-router-fundamentals/labs/ccna-lab-20-01-initial-router-setup/README.md) — المستوى الأساسي.
- [Lab 14-01: أمان الطبقة الثانية وتقوية الأجهزة](../../../ccna/14-network-security-fundamentals/labs/ccna-lab-14-01-l2-security-device-hardening/README.md) — المستوى الأساسي.
- [Lab 14-02: AAA مركزي مع RADIUS واحتياط محلي و802.1X](../../../ccna/14-network-security-fundamentals/labs/ccna-lab-14-02-aaa-radius-8021x/README.md) — المستوى المتوسط.
- [Lab 14-07: سياسة كلمات المرور وTACACS+ مقابل RADIUS مع تفويض الأوامر](../../../ccna/14-network-security-fundamentals/labs/ccna-lab-14-07-password-policy-aaa-tacacs-radius/README.md) — المستوى المتقدم.
- [Lab 15-03: استعادة الـ Management Plane بعد انقطاعه](../../../ccna/15-device-management/labs/ccna-lab-15-03-mgmt-plane-outage-recovery/README.md) — المستوى المتقدم.
- [بنك أسئلة الموضوع 4.1 في الإصدار 2.0](../../../questions/ccna-200-301-v2.0/4.1.yaml) (20 سؤالاً أصلياً، وتجده أيضاً في [محاكي الامتحان](../../../exam/index.html)). وللتدريب الإضافي على هذا الموضوع من الإصدار 1.1: تدرب بـ [بنك أسئلة 5.3](../../../questions/ccna-200-301-v1.1/5.3.yaml) و[بنك أسئلة 5.8](../../../questions/ccna-200-301-v1.1/5.8.yaml).
- أقسام مرتبطة: [5.3 كلمات المرور المحلية](../ccna-200-301-v1.1/05-security-fundamentals.md#topic-5.3) و[5.8 مفاهيم AAA](../ccna-200-301-v1.1/05-security-fundamentals.md#topic-5.8) و[4.8 SSH](../ccna-200-301-v1.1/04-ip-services.md#topic-4.8) في كتاب الإصدار 1.1، و[3.1 استكشاف أعطال AAA](../enarsi-300-410-v1.1/03-infrastructure-security.md#topic-3.1) في كتاب ENARSI.
- [وحدة CCNA 14: أساسيات أمان الشبكات](../../../ccna/14-network-security-fundamentals/README.md) للشرح الكامل بالإنجليزية.

<a id="topic-4.2"></a>
### 4.2 — إدارة ملفات الإعدادات والبرمجيات بعمليات نقل آمنة عبر SFTP وSCP (Manage device configuration and software files using secure file transfer operations with SFTP/SCP)

#### الشرح

كل جهاز شبكة يحمل نوعين من الملفات المهمة: **ملفات الإعدادات (Configuration files)**، أي `running-config` في الذاكرة و`startup-config` المحفوظة، و**ملفات البرمجيات (Software files)**، أي صورة نظام التشغيل (Image) وملفات الـ Packages على `bootflash:` أو `flash:`. إدارتها تعني ثلاث عمليات متكررة: أخذ Backup من الإعدادات خارج الجهاز، واسترجاعها عند الحاجة، ونقل صورة جديدة إلى الجهاز للترقية. في الإصدار 1.1 كان المطلوب وصف TFTP وFTP، أما الإصدار 2.0 فيطلب **إدارة** هذه الملفات بنقل **آمن**، أي بـ SCP وSFTP.

**لماذا لا يكفي TFTP وFTP؟** بروتوكول TFTP يعمل على UDP 69 دون أي مصادقة أو تشفير، فأي جهاز على المسار يرى ملف الإعدادات كاملاً بما فيه المفاتيح المشتركة وأسماء المستخدمين، وأي شخص يعرف اسم الملف يستطيع رفع ملف مكانه. وFTP يعمل على TCP 21 للتحكم و20 (أو Port متغير) للبيانات، ويطلب اسماً وكلمة مرور لكنه يرسلهما نصاً واضحاً. ملف الإعدادات أخطر ملف في الشبكة، فنقله دون تشفير خطأ أمني.

**يعمل SCP وSFTP فوق SSH** على TCP 22، فيرثان منه ثلاث خصائص: التشفير (Confidentiality)، وسلامة البيانات (Integrity) لأن كل رسالة محمية بكود تحقق، والمصادقة (Authentication) للمستخدم بكلمة مرور أو مفتاح، وللـ Server بمفتاح الـ Host (Host key).

| المعيار | TFTP | FTP | SCP | SFTP |
|---|---|---|---|---|
| النقل والـ Port | UDP 69 | TCP 21 (و20 للبيانات في الوضع النشط) | TCP 22 عبر SSH | TCP 22 عبر SSH |
| المصادقة | لا توجد | اسم وكلمة مرور بنص واضح | مستخدم SSH | مستخدم SSH |
| التشفير | لا | لا (إلا مع FTPS) | نعم | نعم |
| الإمكانات | نسخ ملف فقط | نسخ وسرد ملفات وأوامر | نسخ ملف فقط، بسيط وسريع | نظام ملفات كامل: سرد وحذف وإعادة تسمية واستكمال نقل |

**الفرق بين SCP وSFTP:** بروتوكول SCP قديم بسيط وظيفته نسخ ملف في اتجاه واحد عبر قناة SSH. وSFTP **نظام فرعي (Subsystem)** من SSH يتيح عمليات ملفات كاملة. من جهة الامتحان كلاهما آمن، والمهم أن تعرف متى يكون الجهاز **Client** ومتى يكون **Server**:

- **الجهاز Client:** يكتب المهندس على الـ Router `copy` ومصدر أو وجهة بصيغة `scp://user@server/path` أو `sftp://user@server/path`، والـ Server جهاز Linux أو Windows يشغل SSH Server. هذا الأسلوب لا يحتاج إلى إعداد خاص على الـ Router غير الوصول إلى الـ Server، ويُسأل المهندس عن كلمة المرور إن لم تُكتب.
- **الجهاز Server:** يسحب المهندس الملفات من حاسوبه بأمر `scp`. يحتاج الـ Router هنا إلى SSH Server يعمل (Hostname واسم نطاق ومفتاح RSA و`ip ssh version 2`)، وإلى `aaa new-model` مع `aaa authentication login` و`aaa authorization exec`، لأن SCP Server في IOS يتطلب أن يحصل المستخدم على المستوى 15 مباشرة عبر التفويض، ثم الأمر `ip scp server enable`. أما SFTP Server على الجهاز نفسه فيختلف دعمه وطريقة تفعيله حسب المنصة والإصدار، فراجع وثائق إصدارك قبل الاعتماد عليه.

**إدارة الملفات على الجهاز:** الأمر `dir bootflash:` يعرض الملفات والمساحة الحرة، و`show file systems` يعرض أنظمة الملفات المتاحة (`bootflash:` و`nvram:` و`system:` وغيرها). بعد نقل صورة جديدة تحقق من سلامتها بمقارنة بصمتها بما نشرته Cisco: `verify /md5 bootflash:<file>` (وتدعم إصدارات أحدث خوارزميات SHA أقوى). وعلى IOS XE توجد طريقتان للإقلاع: **وضع الـ Package الواحدة (Bundle mode)** حيث يشير `boot system` إلى ملف `.bin`، و**وضع التثبيت (Install mode)** في الـ Switches من سلسلة Catalyst 9000 حيث تُستخدم أوامر `install add file ... activate commit`. والقاعدة الذهبية قبل أي ترقية: Backup من الإعدادات خارج الجهاز، ومساحة كافية، وبصمة صحيحة، وخطة رجوع.

```mermaid
sequenceDiagram
    participant R as "R1 (عميل SCP/SFTP)"
    participant S as "خادم SSH 10.0.99.10"
    R->>S: اتصال TCP 22 وتبادل المفاتيح
    S-->>R: مفتاح المضيف، ثم قناة مشفرة
    R->>S: مصادقة المستخدم netadmin
    R->>S: إرسال running-config أو طلب ملف الصورة
    S-->>R: تأكيد النقل وعدد البايتات
    Note over R: verify /md5 ثم boot system أو install
```

#### مثال عملي

**1. أخذ Backup للإعدادات من R1 إلى Linux Server عبر SCP** (يعمل R1 هنا كـ Client؛ مخرجات تمثيلية، وتسلسل الأسئلة يختلف قليلاً حسب الإصدار):

```text
R1# copy running-config scp://netadmin@10.0.99.10/backups/R1-2026-12-22.cfg
Address or name of remote host [10.0.99.10]?
Destination username [netadmin]?
Destination filename [backups/R1-2026-12-22.cfg]?
Writing backups/R1-2026-12-22.cfg
Password:
!
5126 bytes copied in 1.212 secs (4229 bytes/sec)
```

**2. نقل صورة جديدة عبر SFTP والتحقق منها** (مخرجات تمثيلية؛ اسم الملف رمزي):

```text
R1# dir bootflash: | include free
7897796608 bytes total (6012342272 bytes free)
R1# copy sftp://netadmin@10.0.99.10/images/new-image.SPA.bin bootflash:
Destination filename [new-image.SPA.bin]?
Password:
!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!
R1# verify /md5 bootflash:new-image.SPA.bin
....
verify /md5 (bootflash:new-image.SPA.bin) = <md5-hash>
```

قارن القيمة الناتجة بالقيمة المنشورة للملف، ولا تغير `boot system` قبل تطابقهما.

**3. تشغيل R1 بوصفه SCP Server** ليسحب منه المهندس الإعدادات من حاسوبه (مع الحساب المحلي `netadmin` بالمستوى 15 من القسم 4.1):

```text
R1(config)# ip domain name corp.example.com
R1(config)# crypto key generate rsa modulus 2048
R1(config)# ip ssh version 2
R1(config)# aaa new-model
R1(config)# aaa authentication login default local
R1(config)# aaa authorization exec default local
R1(config)# ip scp server enable
```

ومن حاسوب Linux: `scp -O netadmin@10.0.99.1:running-config ./R1.cfg`. الخيار `-O` يفرض بروتوكول SCP القديم، لأن إصدارات OpenSSH الحديثة (9.0 وما بعدها) تجعل الأمر `scp` يستخدم SFTP داخلياً افتراضياً، وهذا يفشل مع جهاز لا يقدم إلا SCP Server.

#### الأخطاء الشائعة

- **استخدام TFTP لأنه «أسهل»** في شبكة إنتاج، فيمر ملف الإعدادات بكل ما فيه دون تشفير.
- **نسيان `ip scp server enable`** أو نسيان `aaa authorization exec`، فيُرفض النسخ رغم نجاح دخول SSH.
- **حساب بمستوى امتياز أقل من 15** يحاول الكتابة إلى `bootflash:` أو قراءة `running-config`.
- **عدم التحقق من المساحة الحرة** قبل نقل صورة، فيفشل النقل في منتصفه أو يُحذف ملف ضروري على عجل.
- **تجاهل التحقق من البصمة** ثم الإقلاع بصورة تالفة أو معدلة.
- **مسارات خاطئة على الـ Server:** المسار في `scp://` نسبي إلى مجلد المستخدم المنزلي غالباً، فإذا لم يوجد المجلد `backups` يفشل الحفظ.

#### استكشاف الأعطال

1. **فشل الاتصال من البداية:** تحقق من الوصول إلى TCP 22 (قوائم ACL وFirewalls)، ومن أن خدمة SSH تعمل على الـ Server. على الـ Router يعرض `show ip ssh` الإصدار والحالة عندما يعمل كـ Server.
2. **فشل تبادل المفاتيح أو الخوارزميات:** الـ SSH Clients الحديثة عطلت خوارزميات قديمة مثل توقيعات `ssh-rsa` المبنية على SHA-1، فقد يفشل الاتصال مع إصدار IOS قديم. الحل الصحيح ترقية الجهاز أو ضبط الخوارزميات المدعومة، لا إضعاف الـ Client بشكل دائم.
3. **نجح الدخول وفشل النسخ:** راجع مستوى الامتياز و`aaa authorization exec` و`ip scp server enable`، واستخدم `debug ip scp` في بيئة الاختبار.
4. **النقل يتوقف:** افحص `dir bootflash:` للمساحة، و`show logging` لرسائل الأخطاء، وجرب SFTP بدل SCP على الـ Links غير المستقرة لأنه يدعم الاستكمال في كثير من الـ Clients.
5. **بعد الاسترجاع لم تعمل الإعدادات كما يجب:** النسخ إلى `running-config` يدمج الأسطر ولا يستبدل الإعدادات، فاستخدم `configure replace` إذا أردت استبدالاً كاملاً.

#### نقاط مهمة للامتحان

- يعمل SCP وSFTP فوق SSH على TCP 22 ويوفران التشفير والسلامة والمصادقة؛ أما TFTP فيعمل على UDP 69 بلا مصادقة، وFTP على TCP 21 بكلمات مرور واضحة.
- الـ Router كـ Client: `copy <source> scp://user@host/path` أو `copy sftp://user@host/path bootflash:`.
- الـ Router كـ SCP Server يحتاج: SSH مفعلاً، و`aaa new-model` مع مصادقة وتفويض exec، ومستخدماً بالمستوى 15، و`ip scp server enable`.
- يقدم SFTP عمليات ملفات كاملة (سرد وحذف واستكمال)، أما SCP فللنسخ فقط.
- تحقق من الصورة بـ `verify /md5` ومن المساحة بـ `dir` قبل تغيير `boot system`.

#### أسئلة مراجعة

1. تدقيق أمني وجد أن الـ Backup الليلي للإعدادات يتم عبر TFTP. ما الخطر، وما البديل الذي لا يتطلب إعداداً خاصاً على الـ Routers؟
   <details><summary>الإجابة</summary>الخطر أن الملف يمر دون تشفير ودون مصادقة فيمكن قراءته أو استبداله. البديل أن يعمل الـ Router كـ Client يرسل الملف بـ `copy running-config scp://...` أو `sftp://` إلى SSH Server، فلا يحتاج الـ Router إلى SCP Server مفعّل.</details>
2. مهندس يدخل إلى R1 عبر SSH بنجاح، لكن الأمر `scp netadmin@R1:running-config .` من حاسوبه يفشل. اذكر ثلاثة أسباب محتملة على R1.
   <details><summary>الإجابة</summary>عدم تفعيل `ip scp server enable`، أو غياب `aaa new-model` مع `aaa authorization exec`، أو أن المستخدم لا يحصل على المستوى 15 مباشرة. ومن جهة الـ Client قد يحتاج OpenSSH الحديث إلى `-O`.</details>
3. ما الميزة التي يقدمها SFTP ولا يقدمها SCP؟
   <details><summary>الإجابة</summary>يقدم SFTP نظام ملفات كاملاً فوق SSH: سرد المجلدات وحذف الملفات وإعادة تسميتها واستكمال النقل المنقطع في الـ Clients الداعمة، أما SCP فينسخ الملف فقط.</details>
4. نُقلت صورة جديدة إلى `bootflash:` عبر SCP بنجاح. ما الخطوتان قبل تعديل `boot system` وإعادة التشغيل؟
   <details><summary>الإجابة</summary>التحقق من سلامة الملف بـ `verify /md5` ومقارنة البصمة بالقيمة المنشورة، وأخذ Backup من الإعدادات خارج الجهاز مع حفظها (`copy running-config startup-config`) وخطة رجوع إلى الصورة القديمة.</details>
5. لماذا يُعد استرجاع الإعدادات بالأمر `copy scp://... running-config` غير كافٍ أحياناً؟
   <details><summary>الإجابة</summary>لأن النسخ إلى `running-config` يدمج الأسطر المنسوخة مع الإعدادات الحالية ولا يحذف ما ليس في الملف، فتبقى أسطر قديمة. للاستبدال الكامل يُستخدم `configure replace`.</details>

#### اللابات وبنك الأسئلة

- [Lab 15-01: خط أساس الـ Management Plane مع الـ Backup](../../../ccna/15-device-management/labs/ccna-lab-15-01-syslog-snmpv3-backup/README.md) — المستوى الأساسي.
- [Lab 15-02: أرشيف الإعدادات ودورة حياة الصورة](../../../ccna/15-device-management/labs/ccna-lab-15-02-config-archive-image-lifecycle/README.md) — المستوى المتوسط.
- [Lab 20-02: الـ Backup والاسترجاع عبر TFTP وSCP والرجوع](../../../ccna/20-router-fundamentals/labs/ccna-lab-20-02-config-backup-restore-rollback/README.md) — المستوى المتوسط.
- [Lab 15-05: مقارنة TFTP وFTP وSCP بالالتقاط والسلامة](../../../ccna/15-device-management/labs/ccna-lab-15-05-tftp-ftp-transfer-analysis/README.md) — المستوى المتقدم.
- [بنك أسئلة الموضوع 4.2 في الإصدار 2.0](../../../questions/ccna-200-301-v2.0/4.2.yaml) (20 سؤالاً أصلياً، وتجده أيضاً في [محاكي الامتحان](../../../exam/index.html)). وللتدريب الإضافي على هذا الموضوع من الإصدار 1.1: تدرب بـ [بنك أسئلة 4.9 (TFTP/FTP)](../../../questions/ccna-200-301-v1.1/4.9.yaml) و[بنك أسئلة 4.8 (SSH)](../../../questions/ccna-200-301-v1.1/4.8.yaml).
- أقسام مرتبطة: [4.9 TFTP وFTP](../ccna-200-301-v1.1/04-ip-services.md#topic-4.9) و[4.8 SSH](../ccna-200-301-v1.1/04-ip-services.md#topic-4.8) في كتاب الإصدار 1.1، و[4.1.b بروتوكولات الإدارة وSCP](../enarsi-300-410-v1.1/04-infrastructure-services.md#topic-4.1.b) في كتاب ENARSI.
- [وحدة CCNA 15: إدارة الأجهزة](../../../ccna/15-device-management/README.md) للشرح الكامل بالإنجليزية.

<a id="topic-4.3"></a>
### 4.3 — إعداد NAT وPAT على موجهات IOS XE (Configure NAT/PAT on IOS XE routers)

#### الشرح

**الـ NAT (Network Address Translation)** تغير عنوان IP في الـ Header الخاص بالـ Packet أثناء مرورها بالـ Router. السبب الأساسي أن عناوين RFC 1918 الخاصة (`10.0.0.0/8` و`172.16.0.0/12` و`192.168.0.0/16`) لا تُوجه على الإنترنت، وأن عناوين IPv4 العامة قليلة، فتُترجم عناوين الأجهزة الداخلية إلى عنوان عام واحد أو أكثر عند الخروج. ويذكر المخطط **IOS XE** تحديداً لأنه نظام الموجهات الحالية (Catalyst 8000 وISR 4000 والموجه الافتراضي Catalyst 8000V). صيغة أوامر NAT فيه هي صيغة IOS التقليدية نفسها، والفرق العملي الذي ستلاحظه أسماء الـ Interfaces (`GigabitEthernet1` على الموجه الافتراضي، و`GigabitEthernet0/0/0` على كثير من الموجهات المادية)، وأن الترجمة تُنفذ في الـ Data Plane بالـ Hardware أو بالمعالج المخصص للـ Packets في كثير من المنصات.

**المصطلحات الأربعة** تُقرأ من منظور الـ Router: «Inside/Outside» تعني لمن ينتمي الجهاز، و«Local/Global» تعني من أي جهة نرى العنوان.

| المصطلح | معناه | مثال في هذا القسم |
|---|---|---|
| Inside local | عنوان الجهاز الداخلي كما يراه الداخل (الحقيقي غالباً خاص) | `10.1.10.11` |
| Inside global | عنوان الجهاز الداخلي كما يراه الخارج بعد الترجمة | `203.0.113.2` |
| Outside local | عنوان الجهاز الخارجي كما يراه الداخل | `198.51.100.80` |
| Outside global | عنوان الجهاز الخارجي الحقيقي على الإنترنت | `198.51.100.80` |

في الحالات العادية لا نترجم العناوين الخارجية، فيتساوى Outside local وOutside global.

**أنواع الترجمة:**

- **الترجمة الثابتة (Static NAT):** ربط دائم واحد إلى واحد بين عنوان داخلي وعنوان عام، بالأمر `ip nat inside source static <local> <global>`. يُستخدم لـ Server يجب أن يصل إليه الخارج، ويعمل في الاتجاهين.
- **ترجمة الـ Ports الثابتة (Static PAT أو Port forwarding):** ربط Port محدد على العنوان العام بـ Port على جهاز داخلي: `ip nat inside source static tcp <local> <port> <global> <port>`. مفيد عندما لا تملك إلا عنواناً عاماً واحداً.
- **الترجمة الديناميكية (Dynamic NAT):** مجمّع عناوين عامة `ip nat pool` تُعطى منه العناوين للأجهزة الداخلية واحداً لكل جهاز ما دامت الترجمة نشطة. إذا نفد المجمّع تُرفض الاتصالات الجديدة.
- **PAT أو التحميل الزائد (Overload):** عدة أجهزة داخلية تشترك في عنوان عام واحد، ويميز الـ Router بين جلساتها برقم الـ Port (أو معرف ICMP). يُكتب بإضافة `overload` إلى الأمر، إما مع `interface <outside-if>` لاستخدام عنوان الـ Interface الخارجية (الحالة الأشهر، وتناسب العنوان المأخوذ من DHCP)، أو مع `pool`. والـ Router يحاول أولاً الإبقاء على الـ Source Port الأصلي، ولا يغيره إلا عند التعارض.

**خطوات الإعداد الثلاث في كل الأنواع:**

1. تحديد الـ Interfaces: `ip nat inside` على الـ Interfaces المتصلة بالشبكة الداخلية، و`ip nat outside` على الـ Interface نحو الإنترنت.
2. تحديد ما يُترجم: قائمة ACL قياسية تطابق العناوين الداخلية للترجمة الديناميكية، أو العناوين مباشرة في الترجمة الثابتة.
3. أمر الربط `ip nat inside source ...` الذي يجمع القائمة مع المجمّع أو الـ Interface.

**ترتيب العمليات:** في الحركة من الداخل إلى الخارج يُنفذ التوجيه **ثم** الترجمة، أي أن الـ Router يقرر الـ Interface الخارجة بالعنوان الأصلي أولاً. وفي الحركة من الخارج إلى الداخل تُنفذ الترجمة **ثم** التوجيه، فيبحث عن الوجهة بالعنوان الداخلي بعد عكس الترجمة. لذلك تُكتب القائمة المطبقة على الـ Interface الخارجية في اتجاه `in` بالعناوين العامة (Inside global)، لأنها تُفحص قبل عكس الترجمة.

```mermaid
flowchart LR
  PC["PC1 10.1.10.11"] --> G2["Gi2 ip nat inside"]
  G2 --> R{{"R-EDGE: توجيه ثم ترجمة"}}
  R --> G1["Gi1 ip nat outside 203.0.113.2"]
  G1 --> NET["الإنترنت 198.51.100.80"]
  SRV["خادم الويب 10.1.50.10"] -. "NAT ثابت إلى 203.0.113.3" .-> R
```

#### مثال عملي

لدينا Edge Router يعمل بـ IOS XE اسمه R-EDGE. حصلنا من مزود الخدمة على الشبكة `203.0.113.0/29`: الـ Gateway `.1`، والـ Interface الخارجية `.2`، والـ Web Server يُنشر بالعنوان `.3`. المستخدمون في `10.1.10.0/24` و`10.1.20.0/24`، والـ Servers في `10.1.50.0/24`.

```text
R-EDGE(config)# interface GigabitEthernet1
R-EDGE(config-if)# ip address 203.0.113.2 255.255.255.248
R-EDGE(config-if)# ip nat outside
R-EDGE(config-if)# interface GigabitEthernet2
R-EDGE(config-if)# ip nat inside
R-EDGE(config-if)# exit
R-EDGE(config)# ip route 0.0.0.0 0.0.0.0 203.0.113.1
R-EDGE(config)# ip access-list standard NAT-USERS
R-EDGE(config-std-nacl)# permit 10.1.10.0 0.0.0.255
R-EDGE(config-std-nacl)# permit 10.1.20.0 0.0.0.255
R-EDGE(config-std-nacl)# exit
R-EDGE(config)# ip nat inside source list NAT-USERS interface GigabitEthernet1 overload
R-EDGE(config)# ip nat inside source static 10.1.50.10 203.0.113.3
R-EDGE(config)# ip nat inside source static tcp 10.1.50.20 22 203.0.113.2 2222
```

الـ Interface `GigabitEthernet2` متصلة بـ Switch داخلي من الطبقة الثالثة، وحُذف عنوانها ومساراتها إلى الشبكات الداخلية للاختصار. السطر الأخير ينشر الـ SSH Server الداخلي `10.1.50.20` على الـ Port 2222 من عنوان الـ Interface الخارجية. التحقق (مخرجات تمثيلية):

```text
R-EDGE# show ip nat translations
Pro  Inside global         Inside local          Outside local         Outside global
tcp  203.0.113.2:51234     10.1.10.11:51234      198.51.100.80:443     198.51.100.80:443
tcp  203.0.113.2:2222      10.1.50.20:22         ---                   ---
---  203.0.113.3           10.1.50.10            ---                   ---
Total number of translations: 3
R-EDGE# show ip nat statistics
Total active translations: 3 (2 static, 1 dynamic; 2 extended)
Outside interfaces:
  GigabitEthernet1
Inside interfaces:
  GigabitEthernet2
Hits: 1520  Misses: 12
```

**حساب سعة PAT:** عنوان عام واحد يقدم نظرياً قرابة 64,512 Port لكل بروتوكول إذا استُخدمت الـ Ports من 1024 إلى 65535، لكن العدد الفعلي يعتمد على المنصة وعلى مدد بقاء الترجمات، ولذلك يُستخدم مجمّع عناوين مع `overload` في الشبكات الكبيرة.

#### الأخطاء الشائعة

- **عكس `ip nat inside` و`ip nat outside`،** أو نسيان أحدهما، فلا تُنشأ أي ترجمة.
- **قائمة ACL لا تطابق الشبكة الداخلية** بسبب Wildcard Mask خاطئ أو شبكة ناقصة، فيخرج جزء من المستخدمين ولا يخرج الباقي.
- **نسيان `overload`** مع مجمّع صغير، فيعمل أول عدد من الأجهزة بقدر عناوين المجمّع ويفشل الباقي.
- **مجمّع عناوين لا يوجهه المزود إلى الـ Router،** فتخرج الـ Packets وتضيع الردود.
- **كتابة قاعدة ACL على الـ Interface الخارجية بالعنوان الداخلي** بدل العنوان العام، متجاهلاً ترتيب العمليات.
- **ترجمة ثابتة لعنوان مستخدم أصلاً** على الـ Interface أو في مجمّع آخر، فيحدث تعارض.

#### استكشاف الأعطال

1. افحص `show ip nat translations` : هل أُنشئت ترجمة للجهاز؟ إذا لم تظهر فالمشكلة في الـ Interfaces أو القائمة أو أمر الربط.
2. افحص `show ip nat statistics` : يعرض الـ Interfaces الداخلية والخارجية كما يراها الـ Router، وعداد `Misses` وحالة المجمّع؛ ازدياد الإخفاقات مع مجمّع ممتلئ يعني نفاد العناوين.
3. افحص `show ip access-lists NAT-USERS` : هل تزيد عدادات التطابق عند الاختبار؟
4. تحقق من الـ Default Route ومن أن الردود تعود إلى العنوان العام نفسه.
5. الأمر `clear ip nat translation *` يمسح الترجمات الديناميكية بعد تعديل الإعدادات، ولا يمسح الثابتة.
6. أوامر `debug` الخاصة بـ NAT تختلف بين IOS التقليدي وIOS XE حسب المنصة والإصدار، فاستخدم أوامر `show` أولاً، واحذر من التصحيح المكثف على موجه إنتاج.

#### نقاط مهمة للامتحان

- العنوان Inside local هو العنوان الخاص الحقيقي، وInside global هو العنوان العام الذي يمثله في الخارج.
- يُفعَّل PAT بالكلمة `overload`، ومع `interface` يستخدم عنوان الـ Interface الخارجية.
- الثابت `static` واحد إلى واحد ويعمل في الاتجاهين، والديناميكي من مجمّع `ip nat pool ... netmask` أو `prefix-length`.
- من الداخل إلى الخارج: توجيه ثم ترجمة؛ ومن الخارج إلى الداخل: ترجمة ثم توجيه.
- صيغة NAT على IOS XE هي صيغة IOS نفسها؛ تحقق بـ `show ip nat translations` و`show ip nat statistics`.

#### أسئلة مراجعة

1. أي مصطلح يصف العنوان `203.0.113.3` في المثال، وأيها يصف `10.1.50.10`؟
   <details><summary>الإجابة</summary>`203.0.113.3` هو Inside global للـ Web Server، و`10.1.50.10` هو Inside local له.</details>
2. شركة لديها عنوان عام واحد مأخوذ بـ DHCP من المزود و200 مستخدم. ما أمر الترجمة المناسب؟
   <details><summary>الإجابة</summary>`ip nat inside source list <ACL> interface <outside-if> overload`، لأنه يستخدم عنوان الـ Interface أياً كان، ويسمح لكل المستخدمين بمشاركته عبر الـ Ports.</details>
3. بعد إعداد Dynamic NAT بمجمّع من أربعة عناوين، يصل أربعة مستخدمين فقط إلى الإنترنت. ما السبب والحل؟
   <details><summary>الإجابة</summary>الـ Dynamic NAT دون `overload` يعطي عنواناً لكل جهاز، فنفد المجمّع. الحل إضافة `overload` إلى أمر `ip nat inside source list ... pool ...`.</details>
4. لا تظهر أي ترجمة في `show ip nat translations` رغم صحة القائمة وأمر الربط، و`show ip nat statistics` لا يعرض أي Interface خارجية. ما العطل؟
   <details><summary>الإجابة</summary>لم يُكتب `ip nat outside` على الـ Interface المتجهة إلى الإنترنت، والترجمة تحتاج إلى Interface داخلية وInterface خارجية معاً.</details>
5. تريد السماح من الإنترنت بـ HTTPS فقط إلى الـ Web Server المنشور بـ Static NAT، بقائمة ACL داخلة على الـ Interface الخارجية. بأي عنوان وجهة تكتب القاعدة ولماذا؟
   <details><summary>الإجابة</summary>بالعنوان العام `203.0.113.3`، لأن الحركة القادمة من الخارج تُفحص بالقائمة الداخلة على الـ Interface الخارجية قبل أن تُترجم ثم تُوجه.</details>

#### اللابات وبنك الأسئلة

- [Lab 12-01: DHCP وDNS وNAT الثابت مع PAT](../../../ccna/12-ip-services-dhcp-dns-nat-ntp/labs/ccna-lab-12-01-dhcp-dns-nat-ntp/README.md) — المستوى الأساسي.
- [Lab 12-02: NAT/PAT لعدة شبكات مع إعادة توجيه الـ Ports](../../../ccna/12-ip-services-dhcp-dns-nat-ntp/labs/ccna-lab-12-02-multi-subnet-nat-ntp-syslog/README.md) — المستوى المتوسط.
- [Lab 13-02: حماية الحافة وDMZ والـ Management Plane بالقوائم](../../../ccna/13-access-control-lists/labs/ccna-lab-13-02-mgmt-plane-dmz-acls/README.md) — المستوى المتوسط.
- [Lab 12-03: البحث عن أعطال خدمات IP ومنها قائمة NAT](../../../ccna/12-ip-services-dhcp-dns-nat-ntp/labs/ccna-lab-12-03-ip-services-troubleshooting/README.md) — المستوى المتقدم.
- الـ Labs تستخدم IOS التقليدي، والصيغة مطابقة لـ IOS XE؛ إن توفر لديك Catalyst 8000V فأعد الـ Lab عليه بأسماء الـ Interfaces الجديدة.
- [بنك أسئلة الموضوع 4.3 في الإصدار 2.0](../../../questions/ccna-200-301-v2.0/4.3.yaml) (20 سؤالاً أصلياً، وتجده أيضاً في [محاكي الامتحان](../../../exam/index.html)). وللتدريب الإضافي على هذا الموضوع من الإصدار 1.1: تدرب بـ [بنك أسئلة 4.1 (NAT)](../../../questions/ccna-200-301-v1.1/4.1.yaml).
- أقسام مرتبطة: [4.1 NAT في كتاب الإصدار 1.1](../ccna-200-301-v1.1/04-ip-services.md#topic-4.1) و[3.3.b NAT وPAT في كتاب ENCOR](../encor-350-401-v1.2/03-infrastructure.md#topic-3.3.b).
- [وحدة CCNA 12: خدمات IP](../../../ccna/12-ip-services-dhcp-dns-nat-ntp/README.md) للشرح الكامل بالإنجليزية.

<a id="topic-4.4"></a>
### 4.4 — تشخيص أعطال سجلات DNS (A وAAAA وCNAME وMX وNS وPTR) لدعم الوصول بالاسم إلى الأجهزة وتطبيقات الويب وخوادم البريد (Diagnose issues with DNS records (A, AAAA, CNAME, MX, NS, and PTR) to support host, web application, and mail server access by name)

#### الشرح

المستخدم لا يكتب عناوين IP، بل يكتب اسماً مثل `www.corp.example.com`، ونظام **أسماء النطاقات (Domain Name System, DNS)** يحول الاسم إلى عنوان. كثير من أعطال «الموقع لا يعمل» أو «البريد لا يصل» ليست أعطال توجيه، بل سجل DNS خاطئ أو ناقص. الفعل في المخطط **Diagnose**، فالمطلوب أن تعرف ما يجب أن يحتويه كل سجل، وأن تقرأ نتيجة استعلام فتحدد السجل المسؤول عن العطل.

**كيف يعمل الحل (Resolution) باختصار:** يرسل جهاز المستخدم (الـ Client أو Stub resolver) استعلامه إلى **Recursive DNS Server (Recursive resolver)** معرّف في إعداداته، عادة عبر DHCP. إذا لم يكن الجواب في ذاكرته المؤقتة (Cache) يسأل الـ Recursive Server الـ Root Servers، ثم الـ Servers المسؤولة عن النطاق الأعلى مثل `.com`، ثم **الـ Authoritative server** للمنطقة (Zone) التي تحتوي الاسم. ولكل سجل **مدة بقاء (TTL)** بالثواني يحدد كم يبقى الجواب في الـ Cache، فإذا صححت سجلاً خاطئاً سيستمر بعض المستخدمين في رؤية القديم حتى تنتهي هذه المدة. يعمل DNS على الـ Port 53 عبر UDP للاستعلامات العادية، وعبر TCP لنقل المناطق (Zone transfer) وللردود الكبيرة.

**السجلات الستة المطلوبة:**

| السجل | وظيفته | مثال | ما يعطل عند الخطأ |
|---|---|---|---|
| A | اسم إلى عنوان IPv4 | `www  A  203.0.113.10` | الوصول إلى الجهاز أو الموقع عبر IPv4 |
| AAAA | اسم إلى عنوان IPv6 | `www  AAAA  2001:db8:10::10` | الوصول عبر IPv6، أو بطء إذا كان العنوان غير قابل للوصول |
| CNAME | اسم مستعار يشير إلى اسم آخر (الاسم القانوني) | `portal  CNAME  www.corp.example.com.` | الأسماء البديلة للتطبيقات |
| MX | الـ Mail Server الذي يستقبل رسائل النطاق، مع رقم أفضلية | `corp.example.com.  MX  10 mail.corp.example.com.` | وصول البريد الوارد إلى النطاق |
| NS | الـ Authoritative Servers للمنطقة، وبها يتم تفويض النطاقات الفرعية | `corp.example.com.  NS  ns1.corp.example.com.` | حل كل أسماء المنطقة |
| PTR | الحل العكسي: عنوان إلى اسم، في `in-addr.arpa` أو `ip6.arpa` | `25.113.0.203.in-addr.arpa.  PTR  mail.corp.example.com.` | قبول البريد من Servers أخرى، والسجلات والتتبع |

**قواعد مهمة لكل سجل:**

- **CNAME** لا يجوز أن يجتمع مع أي سجل آخر بالاسم نفسه، ولذلك لا يوضع على قمة المنطقة (Zone apex) مثل `corp.example.com` لأنها تحمل NS وSOA. والسلسلة الطويلة من CNAME تبطئ الحل، والـ Loop (A يشير إلى B وB إلى A) تكسره.
- **MX** يشير إلى **اسم** له سجل A أو AAAA، لا إلى عنوان IP، ويجب ألا يكون هذا الاسم اسماً مستعاراً (CNAME) وفق RFC 2181، مع أن بعض الـ Mail Servers تتسامح مع ذلك. الرقم الأصغر **أفضلية أعلى**: يُجرب الـ Server صاحب الرقم 10 قبل الـ Server صاحب الرقم 20 الذي يكون احتياطياً.
- **NS** يجب أن تكون خوادمه موجودة وتجيب فعلاً بإجابات موثوقة. إذا فوضت منطقة إلى Server لا يعرفها نحصل على ما يُسمى **التفويض الأعرج (Lame delegation)**. وإذا كان اسم الـ NS Server داخل المنطقة نفسها تحتاج المنطقة الأم إلى **سجلات الربط (Glue records)** التي تعطي عنوانه.
- **PTR** يُكتب بعكس أجزاء العنوان: فالعنوان `203.0.113.25` يصبح `25.113.0.203.in-addr.arpa`. وفي IPv6 يُكتب كل رقم ست عشري (Nibble) منفصلاً بالعكس تحت `ip6.arpa`. كثير من الـ Mail Servers ترفض أو تعلّم كبريد مزعج رسائل قادمة من عنوان ليس له PTR، أو له PTR لا يتطابق اسمه مع سجل A يعود إلى العنوان نفسه (التحقق الأمامي والعكسي).
- **النقطة الأخيرة:** في ملفات المناطق يُكمل الاسم المكتوب دون نقطة في آخره باسم المنطقة، فيصبح `mail.corp.example.com` المكتوب دون نقطة `mail.corp.example.com.corp.example.com.`، وهو خطأ شائع جداً.

**أدوات التشخيص:** الأداة `nslookup` على كل الأنظمة، و`dig` على Linux وmacOS، و`Resolve-DnsName` في PowerShell. وعلى أجهزة Cisco يعمل الجهاز كـ Client بالأوامر `ip domain lookup` و`ip name-server <ip>` و`ip domain name`، ويمكن تعريف أسماء محلية بـ `ip host`. وتذكر ذاكرة الـ Client المؤقتة: `ipconfig /displaydns` و`ipconfig /flushdns` على Windows.

```mermaid
flowchart TD
  U["المستخدم: portal.corp.example.com"] --> Q{"هل يرد الخادم التكراري؟"}
  Q -- "لا: مهلة" --> S1["مشكلة وصول إلى DNS أو عنوان خادم خاطئ في العميل"]
  Q -- "نعم" --> C{"ما الحالة؟"}
  C -- "NXDOMAIN" --> S2["السجل أو التفويض NS غير موجود أو الاسم مكتوب خطأ"]
  C -- "NOERROR بلا إجابة" --> S3["الاسم موجود لكن لا يوجد نوع السجل المطلوب مثل AAAA أو MX"]
  C -- "SERVFAIL" --> S4["فشل في الخادم الموثوق أو تفويض أعرج"]
  C -- "إجابة" --> S5["قارن العنوان أو الاسم بالمتوقع وانتبه إلى TTL"]
```

#### مثال عملي

ثلاث شكاوى في شركة نطاقها `corp.example.com`. نشخص كل منها باستعلام واحد (المخرجات تمثيلية).

**1. البوابة `portal` تفتح ببطء شديد عند بعض المستخدمين:**

```text
$ dig +noall +answer portal.corp.example.com AAAA
portal.corp.example.com.  300  IN  CNAME  www.corp.example.com.
www.corp.example.com.     300  IN  AAAA   2001:db8:10::10
$ dig +noall +answer portal.corp.example.com A
portal.corp.example.com.  300  IN  CNAME  www.corp.example.com.
www.corp.example.com.     300  IN  A      203.0.113.10
```

الاسم المستعار سليم ويعطي سجلي A وAAAA. وأجهزة المستخدمين ذات IPv6 تفضل سجل AAAA، فإذا كان الـ Server لا يستمع على `2001:db8:10::10` أو كان المسار IPv6 مقطوعاً تنتظر حتى تتراجع إلى IPv4. الحل إصلاح IPv6 على الـ Server أو حذف سجل AAAA حتى يكتمل الإصلاح.

**2. البريد من النطاق يُرفض عند شركاء خارجيين:**

```text
$ dig +short corp.example.com MX
10 mail.corp.example.com.
$ dig +short mail.corp.example.com A
203.0.113.25
$ dig -x 203.0.113.25 +noall +comments | grep status
;; ->>HEADER<<- opcode: QUERY, status: NXDOMAIN, id: 4012
```

سجل MX وسجل A سليمان، لكن العنوان `203.0.113.25` ليس له PTR، فترفض بعض الـ Servers البريد الصادر. يُطلب من مالك نطاق العناوين العكسي (غالباً مزود الخدمة) إضافة `25.113.0.203.in-addr.arpa. PTR mail.corp.example.com.`. ولو كان الـ Server يرسل عبر IPv6 من `2001:db8:10::25` لاحتاج إلى سجل تحت الاسم `5.2.0.0.0.0.0.0.0.0.0.0.0.0.0.0.0.0.0.0.0.1.0.0.8.b.d.0.1.0.0.2.ip6.arpa`.

**3. البريد الوارد لا يصل بعد نقل الـ Server:** الأمر `Resolve-DnsName corp.example.com -Type MX` يعرض القيمة `NameExchange: 203.0.113.25`، أي أن أحدهم كتب عنواناً مكان الاسم في سجل MX. حقل MX يحمل اسماً دائماً، فيعامل الـ Server المرسل هذه الأرقام كاسم ويبحث له عن سجل A فلا يجده، ويفشل التسليم عند معظم الـ Mail Servers. والصحيح أن يشير MX إلى `mail.corp.example.com.` الذي يحمل سجل A.

#### الأخطاء الشائعة

- **تصحيح السجل ثم الاختبار فوراً** دون انتظار انتهاء مدة TTL القديمة أو مسح الـ Cache في الـ Client وفي الـ Recursive Server.
- **سجل AAAA لخدمة لا تعمل على IPv6،** فيظهر العطل بطئاً لا انقطاعاً.
- **وضع CNAME على قمة المنطقة أو بجانب سجلات أخرى** بالاسم نفسه.
- **سجل MX يشير إلى عنوان IP أو إلى CNAME،** أو ترتيب أفضلية معكوس يجعل الـ Server الاحتياطي أساسياً.
- **غياب PTR أو عدم تطابقه** مع اسم الـ Mail Server.
- **نسيان النقطة الأخيرة** في ملف المنطقة، فيتضاعف اسم النطاق.
- **اختبار من Server خاطئ:** الأداة `nslookup` تسأل الـ DNS Server الافتراضي المعرّف في الـ Client، وقد يختلف جوابه عن الـ Authoritative Server.

#### استكشاف الأعطال

1. تأكد أن المشكلة في الاسم لا في الشبكة: هل يعمل `ping 203.0.113.10` بالعنوان بينما يفشل بالاسم؟
2. اسأل الـ Recursive Server ثم الـ Authoritative Server مباشرة، فالأمر `dig @ns1.corp.example.com www.corp.example.com A` يبين هل الخطأ في المصدر أم في Cache قديم.
3. اقرأ رمز الحالة: NXDOMAIN (لا يوجد الاسم)، وNOERROR بلا إجابة (الاسم موجود والنوع غير موجود)، وSERVFAIL (فشل في التفويض أو الـ Authoritative Server)، أو Timeout (لا وصول إلى الـ Server).
4. تتبع السلسلة: CNAME ثم A/AAAA، وMX ثم A/AAAA، وNS ثم وجود الـ Server وسجلات الربط.
5. للبريد افحص الثلاثي: MX للوارد، وA لعنوان الـ Server، وPTR متطابقاً للصادر.
6. على جهاز Cisco: الأمر `show hosts` يعرض الأسماء المحلولة والـ Name Servers المعرفة، وتأكد من `ip domain lookup` و`ip name-server`.

#### نقاط مهمة للامتحان

- السجل A لـ IPv4، وAAAA لـ IPv6، وCNAME اسم مستعار، وMX للـ Mail Server بأفضلية (الأصغر أولاً)، وNS للـ Authoritative Servers والتفويض، وPTR للحل العكسي.
- يُكتب PTR في `in-addr.arpa` بعكس أجزاء IPv4، وفي `ip6.arpa` بعكس كل رقم ست عشري.
- يشير MX وNS إلى أسماء لا عناوين، ولا يجتمع CNAME مع سجلات أخرى بالاسم نفسه.
- يحدد TTL مدة الـ Cache، ولذلك تتأخر التصحيحات في الظهور.
- يستخدم DNS الـ Port 53 عبر UDP للاستعلامات وعبر TCP لنقل المناطق (Zone transfer) والردود الكبيرة.

#### أسئلة مراجعة

1. لدى الشركة اثنان من الـ Mail Servers: `mx1` بأفضلية 10 و`mx2` بأفضلية 50. أيهما يستقبل البريد عادة، ومتى يُستخدم الآخر؟
   <details><summary>الإجابة</summary>`mx1` لأن الرقم الأصغر أفضل، ويُستخدم `mx2` عندما لا يمكن الوصول إلى `mx1`.</details>
2. مهندس ينفذ `dig intranet.corp.example.com AAAA` فيحصل على الحالة NOERROR دون أي سجل في قسم الإجابة، بينما يفتح الموقع عند الزملاء عبر IPv4. ما التفسير؟
   <details><summary>الإجابة</summary>الحالة NOERROR بلا إجابة تعني أن الاسم موجود لكن نوع السجل المطلوب غير موجود: للاسم سجل A وليس له AAAA. هذا ليس عطلاً ما دام الموقع غير منشور على IPv6، والـ Clients ثنائية المكدس (Dual-stack) ستستخدم A تلقائياً.</details>
3. ما الاسم الذي يُكتب له سجل PTR للعنوان `192.0.2.80`؟
   <details><summary>الإجابة</summary>`80.2.0.192.in-addr.arpa`، بعكس ترتيب الأجزاء الأربعة وإضافة `in-addr.arpa`.</details>
4. صُحح سجل A لموقع داخلي قبل خمس دقائق، وما زال بعض المستخدمين يصلون إلى العنوان القديم. ما السبب وكيف تتحقق؟
   <details><summary>الإجابة</summary>السبب هو الـ Cache حسب مدة TTL القديمة في الـ Recursive Server أو في الـ Client. تتحقق بسؤال الـ Authoritative Server مباشرة بـ `dig @<authoritative>` ومقارنته بجواب الـ Recursive Server، ويمكن مسح ذاكرة الـ Client بـ `ipconfig /flushdns`.</details>
5. أراد مدير أن يجعل `corp.example.com` نفسه اسماً مستعاراً لموقع مستضاف خارجياً بسجل CNAME. لماذا يرفض الـ Server ذلك؟
   <details><summary>الإجابة</summary>لأن قمة المنطقة تحمل حتماً سجلي SOA وNS، وCNAME لا يجوز أن يجتمع مع أي سجل آخر بالاسم نفسه. يُستخدم بدلاً منه سجل A/AAAA أو ميزة خاصة يقدمها مزود DNS.</details>

#### اللابات وبنك الأسئلة

- [Lab 02-03: عزل عطل المسار طبقة بطبقة](../../../ccna/02-osi-and-tcpip-models/labs/ccna-lab-02-03-layered-path-isolation/README.md) — المستوى المتقدم، وفيه عطل في حل الأسماء ضمن السلسلة.
- لا يوجد بعد Lab أساسي أو متوسط مخصص لسجلات DNS؛ الأقرب [Lab 12-01: DHCP وDNS Client وNAT](../../../ccna/12-ip-services-dhcp-dns-nat-ntp/labs/ccna-lab-12-01-dhcp-dns-nat-ntp/README.md) و[Lab 12-03: البحث عن أعطال خدمات IP](../../../ccna/12-ip-services-dhcp-dns-nat-ntp/labs/ccna-lab-12-03-ip-services-troubleshooting/README.md).
- [بنك أسئلة الموضوع 4.4 في الإصدار 2.0](../../../questions/ccna-200-301-v2.0/4.4.yaml) (20 سؤالاً أصلياً، وتجده أيضاً في [محاكي الامتحان](../../../exam/index.html)). وللتدريب الإضافي على هذا الموضوع من الإصدار 1.1: تدرب بـ [بنك أسئلة 4.3 (DHCP وDNS)](../../../questions/ccna-200-301-v1.1/4.3.yaml).
- أقسام مرتبطة: [4.3 دور DHCP وDNS في كتاب الإصدار 1.1](../ccna-200-301-v1.1/04-ip-services.md#topic-4.3).
- [وحدة CCNA 12: خدمات IP](../../../ccna/12-ip-services-dhcp-dns-nat-ntp/README.md) للشرح الكامل بالإنجليزية.

<a id="topic-4.5"></a>
### 4.5 — شبكات IPsec VPN للوصول عن بعد وبين المواقع: البروتوكولات وأوضاع النقل (Describe IPsec remote access and site-to-site VPNs (protocols and transport modes))

#### الشرح

**الـ VPN (Virtual Private Network)** تنقل حركة خاصة عبر شبكة غير موثوقة مثل الإنترنت كأنها تمر في Link خاص، وذلك بعمل Encapsulation للـ Packets وحمايتها. و**IPsec** مجموعة معايير تحمي IP Packets في الطبقة الثالثة وتقدم أربع خدمات: **السرية (Confidentiality)** بالتشفير مثل AES، و**سلامة البيانات (Integrity)** بدوال مثل HMAC-SHA-256، و**مصادقة المصدر (Origin authentication)** بمفتاح مشترك مسبقاً (Pre-shared key) أو بشهادات رقمية، و**منع إعادة الإرسال (Anti-replay)** بأرقام تسلسل. الفعل في المخطط **Describe**، والجديد في صياغة الإصدار 2.0 أنه يذكر صراحة **البروتوكولات** و**أوضاع النقل**، فهذا القسم يركز عليهما.

**النوعان حسب الاستخدام:**

| المقارنة | بين المواقع (Site-to-site) | الوصول عن بعد (Remote access) |
|---|---|---|
| طرفا الـ Tunnel | بوابتان: Router أو Firewall في كل موقع | برنامج على جهاز المستخدم وGateway في المقر (Headend) |
| معرفة الأجهزة به | الأجهزة خلف البوابتين لا تعرف بوجوده | المستخدم يشغل الـ Client ويصادق بنفسه |
| مدة العمل | دائم غالباً، يُنشأ عند أول حركة مطابقة | عند الطلب، طوال Session المستخدم |
| الوضع المعتاد | وضع الـ Tunnel (Tunnel mode) | وضع الـ Tunnel، ويحصل الجهاز على عنوان داخلي من مجمّع |
| أمثلة | ربط فرع بالمقر الرئيسي، أو بشبكة سحابية | موظف من المنزل عبر Cisco Secure Client (AnyConnect سابقاً) أو الـ IKEv2 Client المدمج في نظام التشغيل |

في الوصول عن بعد يحدد المسؤول أيضاً هل تمر كل حركة المستخدم في الـ Tunnel (**Full tunnel**) أم حركة الشبكات الداخلية فقط (**Split tunnel**). ولاحظ أن الوصول عن بعد قد يُبنى أيضاً على TLS/DTLS بدلاً من IPsec (ما يُسمى SSL VPN)، والـ Client نفسه قد يدعم الطريقتين، لكن موضوعنا هو IPsec.

**البروتوكولات الثلاثة:**

1. **IKE (Internet Key Exchange):** يتفاوض فيه الطرفان على الخوارزميات، ويصادق كل منهما الآخر، ويولدان المفاتيح بتبادل **Diffie-Hellman**. يعمل على UDP 500، وعلى UDP 4500 عند وجود NAT. في **IKEv1** مرحلتان: الأولى (Phase 1) تبني قناة إدارة آمنة بالوضع الرئيسي (Main mode، ست رسائل) أو العدواني (Aggressive mode، ثلاث رسائل)، والثانية (Phase 2 أو Quick mode) تبني اتحادات IPsec الأمنية. أما **IKEv2** فأبسط وأحدث: تبادلان أوليان من أربع رسائل (`IKE_SA_INIT` ثم `IKE_AUTH`) ينشئان اتحاد IKE وأول اتحاد IPsec (Child SA) معاً، ويدعم اكتشاف NAT ومصادقة EAP للمستخدمين البعيدين.
2. **ESP (Encapsulating Security Payload):** بروتوكول IP رقم **50**. يشفر الـ Payload ويوفر السلامة والمصادقة ومنع إعادة الإرسال. هو المستخدم عملياً في كل الشبكات الحديثة.
3. **AH (Authentication Header):** بروتوكول IP رقم **51**. يوفر السلامة والمصادقة دون أي تشفير، ويحمي أيضاً الحقول الثابتة في الـ IP Header الخارجي، ولهذا **لا يعمل عبر NAT** الذي يغير هذا الـ Header. نادر الاستخدام اليوم.

**الاتحاد الأمني (Security Association, SA)** اتفاق باتجاه واحد على الخوارزميات والمفاتيح، ويُعرف برقم **SPI** في الـ ESP Header، فلكل Tunnel اتحادان على الأقل، واحد لكل اتجاه.

**وضعا النقل (Modes):** هذا هو الجزء الذي أضافه الإصدار 2.0 صراحة.

- **وضع الـ Tunnel (Tunnel mode):** تُغلف الـ IP Packet الأصلية **كاملة** برأسها، ويُضاف IP Header **جديد** عنواناه هما عنوانا البوابتين. العناوين الداخلية الحقيقية مخفية ومشفرة. هو الافتراضي في Cisco IOS، وهو الوضع الطبيعي بين المواقع وللوصول عن بعد، لأن الـ Gateway يحمي حركة أجهزة أخرى.
- **وضع النقل (Transport mode):** يبقى الـ IP Header **الأصلي** كما هو، ويُحمى ما بعده فقط (الـ TCP/UDP Header والبيانات). أصغر حجماً، لكنه لا يصلح إلا عندما يكون طرفا IPsec هما نفسيهما طرفي الاتصال، مثل حماية Session بين اثنين من الـ Hosts، أو حماية GRE Tunnel (**GRE فوق IPsec**) حيث أضاف GRE رأسه الخاص أصلاً فلا داعي لـ Header ثالث.

```mermaid
flowchart TB
  subgraph T["وضع النفق"]
    direction LR
    T1["IP جديد: البوابتان"] --> T2["ESP"] --> T3["IP الأصلي + TCP + بيانات (مشفرة)"] --> T4["ESP trailer + ICV"]
  end
  subgraph P["وضع النقل"]
    direction LR
    P1["IP الأصلي كما هو"] --> P2["ESP"] --> P3["TCP + بيانات (مشفرة)"] --> P4["ESP trailer + ICV"]
  end
```

**لماذا GRE أو VTI؟** لأن IPsec وحده بقائمة تطابق (Crypto map) لا ينقل حركة الـ Multicast، فلا تعمل عليه الـ Routing Protocols مثل OSPF. الحل إما **GRE فوق IPsec** أو **الـ Virtual Tunnel Interface (VTI)**، وهي Interface عادية قابلة للتوجيه ومحمية بـ IPsec. أما عبور NAT فيعالجه **NAT-T** الذي يكتشف وجود NAT أثناء IKE ثم يغلف ESP داخل UDP 4500.

#### مثال عملي

**1. حساب الحجم الإضافي (Overhead):** لدينا Packet أصلية حجمها 1400 بايت تُحمى بـ ESP بخوارزمية AES-GCM (الـ ESP Header 8 بايت، وقيمة تهيئة IV 8 بايت، وكود سلامة ICV بطول 16 بايت، وذيل ESP بايتان، والحشو يكمل الطول إلى مضاعف 4):

| البند | وضع الـ Tunnel | وضع النقل |
|---|---|---|
| IP Header | 20 جديد (والأصلي داخل الـ Payload) | 20 الأصلي |
| ESP Header + IV | 8 + 8 | 8 + 8 |
| الـ Payload المحمية | 1400 | 1380 |
| الحشو + الذيل | 2 + 2 | 2 + 2 |
| ICV | 16 | 16 |
| **الحجم النهائي** | **1456 (زيادة 56)** | **1436 (زيادة 36)** |

ومع NAT-T يضاف UDP Header من 8 بايت فيصبح حجم وضع الـ Tunnel 1464. لهذا يُخفض MTU أو MSS على الـ Tunnel Interfaces تجنباً للتجزئة.

**2. قراءة حالة Tunnel بين موقعين** (مخرجات تمثيلية ومختصرة من Router يعمل بـ IOS XE):

```text
R1# show crypto ikev2 sa
 IPv4 Crypto IKEv2  SA
Tunnel-id Local                 Remote                fvrf/ivrf            Status
1         203.0.113.2/500       198.51.100.2/500      none/none            READY
      Encr: AES-CBC, keysize: 256, PRF: SHA256, Hash: SHA256, DH Grp:19, Auth sign: PSK, Auth verify: PSK
R1# show crypto ipsec sa | include pkts|in use|spi|transform
    #pkts encaps: 120, #pkts encrypt: 120, #pkts digest: 120
    #pkts decaps: 118, #pkts decrypt: 118, #pkts verify: 118
      spi: 0x1A2B3C4D(439041101)
        transform: esp-gcm 256 ,
        in use settings ={Tunnel, }
```

القيمة `READY` تعني اكتمال IKE، وزيادة عدادي الـ Encapsulation وفك الـ Encapsulation معاً تعني أن الحركة تمر في الاتجاهين، و`{Tunnel, }` تبين أن الوضع وضع الـ Tunnel.

#### الأخطاء الشائعة

- **الخلط بين ESP وAH:** فـ AH لا يشفر، ولا يعمل عبر NAT.
- **الظن أن وضع النقل يصلح بين موقعين** لحماية حركة أجهزة خلف البوابتين؛ عناوين الأجهزة تبقى ظاهرة ولا يمكن توجيهها عبر الإنترنت.
- **نسيان أن IPsec بقائمة Crypto map لا يمرر Multicast،** فلا تتكون OSPF Adjacency عبره.
- **وجود Firewall يمنع UDP 500 أو 4500 أو بروتوكول 50،** فلا يكتمل الـ Tunnel أو يكتمل IKE ولا تمر البيانات.
- **خلط Phase 1 وPhase 2** في IKEv1، أو الظن أن IKEv2 يحتاج ست رسائل.

#### استكشاف الأعطال

1. افحص `show crypto ikev2 sa` أو `show crypto isakmp sa` في IKEv1: إذا لم يصل IKE إلى `READY` (أو `QM_IDLE` في IKEv1) فالمشكلة في المرحلة الأولى: عدم تطابق الخوارزميات أو المفتاح المشترك أو الهوية، أو حجب UDP 500/4500.
2. افحص `show crypto ipsec sa`: إذا زاد `encaps` ولم يزد `decaps` فالطرف الآخر لا يرد أو مسار العودة مقطوع أو يُحجب ESP؛ وإذا لم يزد أي منهما فالحركة لا تطابق القائمة المحددة للحركة المهمة أو لا تُوجه إلى الـ Tunnel.
3. تحقق من تطابق قوائم الحركة المهمة (Proxy IDs) في الطرفين، فهي يجب أن تكون مرآة لبعضها.
4. مشاكل التطبيقات الكبيرة فقط مع نجاح `ping` الصغير تدل على MTU والتجزئة.

#### نقاط مهمة للامتحان

- رقم بروتوكول ESP هو 50 ويشفر ويصادق، ورقم بروتوكول AH هو 51 ويصادق فقط ولا يعبر NAT.
- يعمل IKE على UDP 500، وNAT-T على UDP 4500.
- وضع الـ Tunnel يضيف IP Header جديداً ويحمي الـ Packet كاملة (بين المواقع والوصول عن بعد)، ووضع النقل يحمي الـ Payload ويبقي الـ Header الأصلي (بين الـ Hosts مباشرة أو مع GRE).
- بين المواقع: بوابتان والأجهزة لا تعلم؛ الوصول عن بعد: Client على جهاز المستخدم وGateway في المقر.
- يعمل IKEv1 بمرحلتين (Main ست رسائل أو Aggressive ثلاث، ثم Quick mode)، وIKEv2 بأربع رسائل أولية.

#### أسئلة مراجعة

1. فرع يتصل بالمقر عبر الإنترنت، والأجهزة في الفرع تستخدم `10.20.0.0/16`. أي وضع IPsec يجب أن تستخدمه البوابتان، ولماذا؟
   <details><summary>الإجابة</summary>وضع الـ Tunnel، لأن البوابتين تحميان حركة أجهزة أخرى، والعناوين الخاصة يجب أن تُغلف داخل IP Header جديد بعنواني البوابتين العامين حتى تُوجه عبر الإنترنت.</details>
2. مهندس اقترح AH بدل ESP «لأنه أخف». بماذا ترد إذا كان بين الموقعين جهاز NAT؟
   <details><summary>الإجابة</summary>بروتوكول AH يحمي حقول الـ IP Header الخارجي التي يغيرها NAT، فيفشل التحقق ولا يعمل. كما أنه لا يشفر البيانات أصلاً، وESP مع NAT-T هو الخيار الصحيح.</details>
3. لدينا GRE Tunnel بين اثنين من الـ Routers يحمل OSPF، ويراد حمايته بـ IPsec. أي وضع يكفي ولماذا؟
   <details><summary>الإجابة</summary>وضع النقل يكفي، لأن GRE أضاف IP Header خارجياً بعنواني جهازي الـ Router، فيحمي IPsec ما بعد هذا الـ Header دون إضافة Header ثالث، فيقل الحجم الإضافي.</details>
4. في `show crypto ipsec sa` يزداد `#pkts encaps` بينما يبقى `#pkts decaps` صفراً. ماذا تستنتج؟
   <details><summary>الإجابة</summary>الـ Tunnel قائم والحركة تُشفر وتخرج، لكن لا يعود شيء من الطرف الآخر: إما أن الطرف الآخر لا يرى الحركة مطابقة لقائمته، أو لا يملك مساراً عائداً، أو أن ESP أو UDP 4500 محجوب في الاتجاه العائد.</details>
5. ما الفرق في العدد بين رسائل التفاوض الأولية في IKEv1 بالوضع الرئيسي وفي IKEv2؟
   <details><summary>الإجابة</summary>يحتاج IKEv1 إلى ست رسائل في المرحلة الأولى (Main mode) ثم ثلاث في Quick mode، أما IKEv2 فينشئ اتحاد IKE وأول اتحاد IPsec بأربع رسائل (`IKE_SA_INIT` و`IKE_AUTH`).</details>

#### اللابات وبنك الأسئلة

- [Lab 14-05: IPsec Tunnel بين موقعين بـ Crypto map والتحقق بالالتقاط](../../../ccna/14-network-security-fundamentals/labs/ccna-lab-14-05-site-to-site-ipsec-crypto-map/README.md) — المستوى الأساسي.
- [Lab 14-06: نموذج تهديدات الفرع مع IKEv2 VTI وOSPF](../../../ccna/14-network-security-fundamentals/labs/ccna-lab-14-06-branch-threat-model-vti-l2-security/README.md) — المستوى المتوسط.
- [Lab 14-08: استكشاف أعطال IPsec وتصميم الوصول عن بعد](../../../ccna/14-network-security-fundamentals/labs/ccna-lab-14-08-ipsec-vpn-troubleshooting-remote-access/README.md) — المستوى المتقدم.
- [بنك أسئلة الموضوع 4.5 في الإصدار 2.0](../../../questions/ccna-200-301-v2.0/4.5.yaml) (20 سؤالاً أصلياً، وتجده أيضاً في [محاكي الامتحان](../../../exam/index.html)). وللتدريب الإضافي على هذا الموضوع من الإصدار 1.1: تدرب بـ [بنك أسئلة 5.5 (IPsec VPN)](../../../questions/ccna-200-301-v1.1/5.5.yaml).
- أقسام مرتبطة: [5.5 IPsec في كتاب الإصدار 1.1](../ccna-200-301-v1.1/05-security-fundamentals.md#topic-5.5) و[2.2.b GRE Tunnels وIPsec في كتاب ENCOR](../encor-350-401-v1.2/02-virtualization.md#topic-2.2.b) و[2.3.c حماية DMVPN بـ IPsec في كتاب ENARSI](../enarsi-300-410-v1.1/02-vpn-technologies.md#topic-2.3.c).
- [وحدة CCNA 14: أساسيات أمان الشبكات](../../../ccna/14-network-security-fundamentals/README.md) للشرح الكامل بالإنجليزية.

<a id="topic-4.6"></a>
### 4.6 — إعداد قوائم التحكم بالوصول في IPv4: القياسية والموسعة والمرقمة والمسماة (Configure IPv4 access control lists (standard, extended, numbered, and named ACLs))

#### الشرح

**الـ ACL (Access Control List)** هي قائمة مرتبة من **مدخلات (ACEs)**، كل مدخل `permit` أو `deny` مع شروط مطابقة. يستخدمها الـ Router لتصفية الـ Packets المارة بواجهاته، ولتقييد من يدخل إلى خطوط الإدارة، ولتحديد الحركة في ميزات أخرى مثل NAT. حصر الإصدار 2.0 الموضوع في **IPv4** وطلب الأنواع الأربعة بالاسم، وهي في الحقيقة محوران مستقلان: **ماذا تفحص القائمة** (قياسية أو موسعة)، و**كيف تُعرّف** (برقم أو باسم).

**منطق المعالجة (يُسأل عنه دائماً):**

1. تُقارن الـ Packet بالمدخلات من الأعلى إلى الأسفل.
2. عند **أول تطابق** يُنفذ الإجراء ويتوقف البحث، فلا قيمة لأي مدخل بعده لهذه الـ Packet.
3. إذا لم يطابق أي مدخل تُرفض الـ Packet بـ **الرفض الضمني (Implicit deny any)** غير الظاهر في آخر كل قائمة.

ولذلك: المدخلات الأدق أولاً، وكل قائمة تحتاج `permit` واحداً على الأقل، وقائمة مُشار إليها بـ `ip access-group` لكنها غير معرّفة (أو بلا أي مدخل) لا تمنع شيئاً في IOS، بينما قائمة فيها `deny` واحد فقط تمنع كل شيء بسبب الرفض الضمني.

**القياسية مقابل الموسعة:**

| المعيار | القياسية (Standard) | الموسعة (Extended) |
|---|---|---|
| ما تطابقه | عنوان المصدر فقط | البروتوكول (`ip` و`tcp` و`udp` و`icmp`...)، والمصدر، والوجهة، والـ Ports في المصدر والوجهة، وخيارات مثل `established` |
| نطاق الأرقام | 1–99 و1300–1999 | 100–199 و2000–2699 |
| مكان التطبيق المفضل | أقرب ما يمكن إلى **الوجهة** | أقرب ما يمكن إلى **المصدر** |
| الاستخدامات الأخرى | `access-class` على VTY، وتحديد العناوين لـ NAT | التصفية الدقيقة على الـ Interfaces |

سبب قاعدة المكان: القياسية لا ترى الوجهة، فإذا وُضعت قرب المصدر منعت المصدر من كل الوجهات. والموسعة دقيقة، فتُوضع قرب المصدر لتُسقط الحركة غير المرغوبة قبل أن تعبر الشبكة.

**المرقمة مقابل المسماة:**

- **المرقمة (Numbered):** تُكتب من الإعداد العام: `access-list 15 permit 10.0.99.0 0.0.0.255`. رقمها يحدد نوعها. كل سطر جديد يضاف في آخرها.
- **المسماة (Named):** تُنشأ بـ `ip access-list standard|extended <NAME>` وتُكتب مدخلاتها في وضع فرعي. الاسم الوصفي (مثل `GUEST-IN`) يوضح الغرض، والنوع يُحدد صراحة.
- **أرقام التسلسل (Sequence numbers):** كل مدخل في القائمتين يأخذ رقماً (10 ثم 20 ثم 30 افتراضياً). من وضع `ip access-list` تستطيع إدراج مدخل برقم بين رقمين، أو حذف مدخل بـ `no <seq>`، وهذا يعمل أيضاً على القوائم المرقمة إذا دخلت إليها بـ `ip access-list extended 110`. وعند امتلاء الفراغات يعيد `ip access-list resequence <name> 10 10` الترقيم.
- **التوثيق:** الأمر `remark` يضيف سطراً وصفياً داخل القائمة لا يؤثر على المطابقة.

**الـ Wildcard mask:** البت 0 يعني «يجب أن يطابق»، والبت 1 يعني «لا يهم». لشبكة كاملة اطرح الـ Mask من `255.255.255.255`: `/26` يعطي `0.0.0.63`، و`/23` يعطي `0.0.1.255`، و`/19` يعطي `0.0.31.255`. الاختصار `host A.B.C.D` يعني الـ Mask `0.0.0.0`، و`any` يعني كل العناوين.

**مطابقة الـ Ports في الموسعة:** المشغلات `eq` و`neq` و`lt` و`gt` و`range`، ومكانها مهم: الـ Port بعد عنوان المصدر يعني الـ Source Port، وبعد عنوان الوجهة يعني الـ Destination Port. والكلمة `established` تطابق مقاطع TCP التي فيها العلم ACK أو RST، أي الردود على Sessions بدأت من الجهة الأخرى.

**التطبيق:** الأمر `ip access-group <ACL> in|out` على الـ Interface، قائمة واحدة لكل Interface ولكل اتجاه ولكل بروتوكول؛ و`access-class <ACL> in` على `line vty`. والاتجاه يُقرأ من منظور الـ Router: `in` لما يدخل إليه من الـ Interface، و`out` لما يخرج منها.

```mermaid
flowchart TD
  P["حزمة تصل إلى الواجهة"] --> A{"هل توجد قائمة في هذا الاتجاه؟"}
  A -- "لا" --> F["تُمرر"]
  A -- "نعم" --> M{"المدخل التالي يطابق؟"}
  M -- "نعم: permit" --> F
  M -- "نعم: deny" --> D["تُسقط وقد تُسجل إذا وُجد log"]
  M -- "لا" --> L{"هل بقيت مدخلات؟"}
  L -- "نعم" --> M
  L -- "لا" --> D2["الرفض الضمني: تُسقط"]
```

#### مثال عملي

فرع فيه VLAN للضيوف `192.168.50.64/26` على الـ Subinterface `Gi0/0/1.50` في R-BR، وDNS Server داخلي `10.0.50.53`، وشبكة الإدارة `10.0.99.0/24`. المطلوب: الضيوف يصلون إلى الإنترنت وإلى الـ DNS Server فقط، ولا يصلون إلى أي شبكة داخلية `10.0.0.0/8`؛ وإدارة الـ Router من شبكة الإدارة فقط بقائمة مرقمة.

```text
R-BR(config)# ip access-list extended GUEST-IN
R-BR(config-ext-nacl)# remark Guests: DNS to internal resolver only
R-BR(config-ext-nacl)# permit udp 192.168.50.64 0.0.0.63 host 10.0.50.53 eq domain
R-BR(config-ext-nacl)# permit tcp 192.168.50.64 0.0.0.63 host 10.0.50.53 eq domain
R-BR(config-ext-nacl)# deny ip 192.168.50.64 0.0.0.63 10.0.0.0 0.255.255.255 log
R-BR(config-ext-nacl)# permit ip 192.168.50.64 0.0.0.63 any
R-BR(config-ext-nacl)# exit
R-BR(config)# interface GigabitEthernet0/0/1.50
R-BR(config-subif)# ip access-group GUEST-IN in
R-BR(config-subif)# exit
R-BR(config)# access-list 15 remark Management workstations
R-BR(config)# access-list 15 permit 10.0.99.0 0.0.0.255
R-BR(config)# line vty 0 15
R-BR(config-line)# access-class 15 in
```

وُضعت `GUEST-IN` الموسعة في اتجاه `in` على الـ Interface الخاصة بالضيوف، أي أقرب نقطة إلى المصدر. التحقق بعد الاستخدام (مخرجات تمثيلية):

```text
R-BR# show ip access-lists
Standard IP access list 15
    10 permit 10.0.99.0, wildcard bits 0.0.0.255 (6 matches)
Extended IP access list GUEST-IN
    10 permit udp 192.168.50.64 0.0.0.63 host 10.0.50.53 eq domain (311 matches)
    20 permit tcp 192.168.50.64 0.0.0.63 host 10.0.50.53 eq domain
    30 deny ip 192.168.50.64 0.0.0.63 10.0.0.0 0.255.255.255 log (14 matches)
    40 permit ip 192.168.50.64 0.0.0.63 any (2840 matches)
```

انتبه: إذا كان R-BR يعمل كـ DHCP Server للضيوف أو Relay Agent لهم (`ip helper-address`) فإن طلب DISCOVER يصل من `0.0.0.0` ولا يطابق شبكة الضيوف، فيُسقطه الرفض الضمني في هذه القائمة الداخلة. الحل مدخل في أولها مثل `5 permit udp any eq bootpc any eq bootps`.

ثم طُلب السماح للضيوف بالوصول إلى بوابة تسجيل داخلية `10.0.60.10` عبر HTTPS. نُدرج المدخل برقم 25 قبل الرفض دون إعادة كتابة القائمة:

```text
R-BR(config)# ip access-list extended GUEST-IN
R-BR(config-ext-nacl)# 25 permit tcp 192.168.50.64 0.0.0.63 host 10.0.60.10 eq 443
```

#### الأخطاء الشائعة

- **ترتيب خاطئ:** وضع `permit ip ... any` قبل `deny` المحدد يجعل الرفض بلا أثر، لأن أول تطابق يحسم.
- **كتابة الـ Mask العادي بدل العكسي،** مثل `255.255.255.192` مكان `0.0.0.63`.
- **وضع القياسية قرب المصدر** فتمنع المصدر من كل شيء، أو الموسعة قرب الوجهة فتعبر الحركة الشبكة بلا داعٍ.
- **الاتجاه المعكوس** `in` بدل `out` أو العكس.
- **تطبيق قائمة موسعة بالأمر `access-class`** دون انتباه إلى أن الوجهة هي الـ Router، أو استخدام `ip access-group` على خطوط VTY.
- **حذف مدخل من قائمة مرقمة بالأمر `no access-list 110 ...`** من الإعداد العام، فتُحذف القائمة كلها. الحذف الآمن يكون برقم التسلسل من وضع `ip access-list`.
- **نسيان أن الـ Source Port غير الـ Destination Port،** فتُكتب `eq 443` بعد المصدر.

#### استكشاف الأعطال

1. الأمر `show ip interface <if> | include access list` يؤكد القائمة المطبقة واتجاهها.
2. الأمر `show ip access-lists <name>` يعرض عدادات التطابق؛ صفّرها بـ `clear ip access-list counters` ثم أعد الاختبار، وراقب أي مدخل يزيد.
3. أضف `log` مؤقتاً إلى مدخل الرفض لترى الـ Packets المرفوضة في السجل، وأزله بعد الانتهاء لأنه يستهلك المعالج.
4. تذكر أن الحركة التي ينشئها الـ Router نفسه لا تُفحص بقائمة `out` على واجهته، فاختبر من جهاز طرفي حقيقي.
5. إذا انقطعت خدمة لم تُذكر في القائمة فتذكر الرفض الضمني، فمثلاً منع DNS أو DHCP دون قصد.

#### نقاط مهمة للامتحان

- القياسية 1–99 و1300–1999 وتفحص المصدر فقط، والموسعة 100–199 و2000–2699 وتفحص البروتوكول والمصدر والوجهة والـ Ports.
- القياسية قرب الوجهة، والموسعة قرب المصدر.
- من الأعلى إلى الأسفل، وأول تطابق يحسم، والرفض الضمني في الآخر.
- القوائم المسماة وأرقام التسلسل تسمح بالإدراج والحذف دون إعادة الكتابة، و`remark` للتوثيق.
- قائمة واحدة لكل Interface واتجاه وبروتوكول، و`access-class` لخطوط VTY، و`ip access-group` للـ Interfaces.

#### أسئلة مراجعة

1. ما الـ Wildcard Mask لـ `10.40.0.0/22`، وما آخر عنوان يطابقه؟
   <details><summary>الإجابة</summary>`0.0.3.255`، ويطابق من `10.40.0.0` إلى `10.40.3.255`.</details>
2. قائمة موسعة فيها: 10 `permit tcp any any eq 80`، و20 `deny tcp 10.1.1.0 0.0.0.255 any eq 80`. هل يُمنع جهاز `10.1.1.5` من الويب؟
   <details><summary>الإجابة</summary>لا، لأن المدخل 10 يطابق حركته أولاً فيسمح بها، ولا يصل البحث إلى المدخل 20. يجب وضع الرفض المحدد قبل السماح العام.</details>
3. تريد منع شبكة `10.1.1.0/24` من الوصول إلى الـ Server `10.9.9.9` فقط، ولا تملك إلا قائمة قياسية. أين تطبقها وفي أي اتجاه؟
   <details><summary>الإجابة</summary>قرب الوجهة: على الـ Interface المتجهة إلى شبكة الـ Server في اتجاه `out` على الـ Router الأقرب إليه، حتى لا تمنع الشبكة من الوصول إلى الوجهات الأخرى.</details>
4. مهندس أراد حذف سطر واحد من القائمة المرقمة 110 فكتب `no access-list 110 deny tcp any any eq 23`. ماذا حدث، وما الطريقة الصحيحة؟
   <details><summary>الإجابة</summary>حُذفت القائمة 110 كلها في IOS. الطريقة الصحيحة الدخول بـ `ip access-list extended 110` ثم `no <sequence-number>` للمدخل المطلوب.</details>
5. اذكر فرقين بين `access-list 15 ...` و`ip access-list standard MGMT`.
   <details><summary>الإجابة</summary>الأولى مرقمة يحدد رقمها نوعها وتُكتب أسطرها من الإعداد العام، والثانية مسماة يُحدد نوعها صراحة وتُكتب في وضع فرعي باسم وصفي. كلتاهما قياسية تفحص المصدر فقط، ويمكن تعديل كلتيهما بأرقام التسلسل من وضع `ip access-list`.</details>

#### اللابات وبنك الأسئلة

- [Lab 13-01: القوائم القياسية والموسعة والمسماة مع المكان الصحيح](../../../ccna/13-access-control-lists/labs/ccna-lab-13-01-standard-extended-ipv6-acls/README.md) — المستوى الأساسي (جزء IPv6 فيه إضافي في الإصدار 2.0).
- [Lab 16-02: أساسيات الاستكشاف المنظم للأعطال](../../../ccna/16-network-troubleshooting/labs/ccna-lab-16-02-layered-fault-isolation/README.md) — المستوى الأساسي.
- [Lab 13-02: حماية الحافة وDMZ والـ Management Plane بالقوائم](../../../ccna/13-access-control-lists/labs/ccna-lab-13-02-mgmt-plane-dmz-acls/README.md) — المستوى المتوسط.
- [Lab 13-03: البحث عن أعطال القوائم: الترتيب والاتجاه والـ Masks](../../../ccna/13-access-control-lists/labs/ccna-lab-13-03-acl-fault-hunt/README.md) — المستوى المتقدم.
- [Lab 02-03: عزل عطل المسار طبقة بطبقة](../../../ccna/02-osi-and-tcpip-models/labs/ccna-lab-02-03-layered-path-isolation/README.md) — المستوى المتقدم.
- [Lab 16-01: استكشاف أعطال متعددة من الطبقة 1 إلى 4](../../../ccna/16-network-troubleshooting/labs/ccna-lab-16-01-multi-fault-troubleshooting/README.md) — المستوى المتقدم.
- [بنك أسئلة الموضوع 4.6 في الإصدار 2.0](../../../questions/ccna-200-301-v2.0/4.6.yaml) (21 سؤالاً أصلياً، وتجده أيضاً في [محاكي الامتحان](../../../exam/index.html)). وللتدريب الإضافي على هذا الموضوع من الإصدار 1.1: تدرب بـ [بنك أسئلة 5.6 (ACL)](../../../questions/ccna-200-301-v1.1/5.6.yaml).
- أقسام مرتبطة: [5.6 الـ ACLs في كتاب الإصدار 1.1](../ccna-200-301-v1.1/05-security-fundamentals.md#topic-5.6) و[5.2.a قوائم ACL في كتاب ENCOR](../encor-350-401-v1.2/05-security.md#topic-5.2.a) و[3.2.a قوائم IPv4 في كتاب ENARSI](../enarsi-300-410-v1.1/03-infrastructure-security.md#topic-3.2.a).
- [وحدة CCNA 13: الـ ACLs](../../../ccna/13-access-control-lists/README.md) للشرح الكامل بالإنجليزية.

<a id="topic-4.7.a"></a>
### 4.7.a — التطفل على DHCP (DHCP snooping)

#### الشرح

الهدف الأم 4.7 هو **إعداد ميزات أمان الطبقة الثانية (Configure Layer 2 security features)**، أي حماية الـ Access Switch من أجهزة موصولة بالـ Ports المخصصة للمستخدمين تتصرف بشكل ضار أو خاطئ. أول هذه الميزات وأساس بعضها هو **DHCP Snooping**.

**المشكلة:** الـ DHCP Client يقبل أول عرض (OFFER) يصله، ولا يستطيع التمييز بين الـ Server الحقيقي وServer آخر. فإذا وصل أحدهم بالشبكة **DHCP Server مزيفاً (Rogue DHCP server)**، سواء كان مهاجماً أو Router منزلياً وصله موظف دون قصد، تحصل الأجهزة على عناوين خاطئة، أو على Default Gateway وDNS Server يتحكم فيهما المهاجم فيرى كل حركتها (رجل في المنتصف). وهناك هجوم ثانٍ هو **استنزاف DHCP (DHCP starvation)**: جهاز يرسل آلاف طلبات DISCOVER بعناوين MAC وهمية حتى ينفد مجمّع العناوين فلا يحصل المستخدمون الحقيقيون على عناوين.

**الحل: تصنيف الـ Ports.** بعد تفعيل الميزة يصبح كل Port **غير موثوق (Untrusted)** افتراضياً، ويُعرّف المسؤول الـ Ports **الموثوقة (Trusted)** يدوياً: الـ Port المتجه نحو الـ DHCP Server الحقيقي، والـ Uplinks نحو الـ Switches الأعلى أو الـ Router الذي يعمل كـ Relay Agent. القواعد على الـ Port غير الموثوق:

- **رسائل الـ Server تُسقط:** DHCPOFFER وDHCPACK وDHCPNAK، فلا يستطيع Server مزيف خلف Port مخصص لمستخدم أن يرد.
- **فحص رسائل الـ Client:** يتحقق الـ Switch افتراضياً من أن الـ Source MAC في إطار الإيثرنت يطابق حقل عنوان الـ Client `chaddr` داخل رسالة DHCP، فيكشف كثيراً من رسائل الاستنزاف المزيفة. ورسائل DHCPRELEASE وDHCPDECLINE تُقبل فقط إذا جاءت من الـ Port المسجل للـ Client في جدول الربط، فلا يستطيع جهاز آخر أن يحرر عنوان ضحية.
- **رسائل تحمل الخيار 82 أو حقل giaddr غير صفري** تُسقط افتراضياً على الـ Port غير الموثوق، لأن جهاز المستخدم لا يُفترض أن يكون Relay Agent.
- **تحديد المعدل (Rate limiting):** `ip dhcp snooping limit rate <pps>` على الـ Port غير الموثوق؛ إذا تجاوز الـ Port الحد ينتقل إلى حالة **err-disabled** بالسبب `dhcp-rate-limit`. لا يوجد حد افتراضي، فيجب ضبطه صراحة.

**جدول الربط (Binding table):** أهم ناتج للميزة. عندما يكتمل تبادل DHCP عبر Port غير موثوق، يسجل الـ Switch: عنوان MAC، وعنوان IP المعطى، ومدة الإيجار، ونوع الإدخال، وVLAN، والـ Port. هذا الجدول تعتمد عليه ميزتان أخريان: **DAI** (الموضوع 4.7.b) و**IP Source Guard**. والجدول في الذاكرة يضيع عند إعادة التشغيل، ويمكن حفظه في ملف بالأمر `ip dhcp snooping database <url>`.

**الخيار 82 (Relay Agent Information):** عند تفعيل DHCP Snooping تضيف الـ Cisco Switches افتراضياً الخيار 82 إلى طلبات الـ Clients، وفيه معلومات الـ Port وVLAN. لكن الـ Switch لا يملأ حقل giaddr لأنه ليس Relay Agent، فإذا كان الـ Server عبارة عن Router يعمل بـ IOS فقد يرفض الطلب لأنه يحمل الخيار 82 مع giaddr صفري. الحلول: إيقاف الإدراج على الـ Access Switch بـ `no ip dhcp snooping information option`، أو جعل الـ Router يقبل هذه الطلبات (`ip dhcp relay information trust-all` على الـ Router الذي يرحل)، أو السماح بها على الـ Aggregation Switch الذي يستقبلها من Port غير موثوق بـ `ip dhcp snooping information option allow-untrusted`.

**ثلاثة شروط حتى تعمل الميزة:** تفعيلها عالمياً `ip dhcp snooping`، وتحديد الـ VLANs بـ `ip dhcp snooping vlan <list>`، وتعريف الـ Ports الموثوقة. نسيان أي شرط يجعلها لا تعمل أو تقطع DHCP عن الجميع.

```mermaid
sequenceDiagram
    participant PC as "PC1 منفذ غير موثوق Gi1/0/5"
    participant SW as "SW-ACC"
    participant R as "خادم DHCP عبر الوصلة الموثوقة Gi1/0/48"
    participant X as "خادم مزيف Gi1/0/9"
    PC->>SW: DISCOVER
    SW->>R: يمرر DISCOVER
    SW->>X: يصل البث أيضاً
    X-->>SW: OFFER مزيف
    Note over SW: يُسقط لأن Gi1/0/9 غير موثوق
    R-->>SW: OFFER ثم ACK
    SW-->>PC: يمرر من المنفذ الموثوق
    Note over SW: يسجل MAC وIP وVLAN 10 وGi1/0/5 في جدول الربط
```

#### مثال عملي

لدينا Access Switch اسمه SW-ACC عليه VLAN 10 للموظفين وVLAN 20 للهواتف، والـ Uplink فيه `Gi1/0/48` (Trunk) يتجه إلى Distribution Switch يرحّل طلبات DHCP إلى Server مركزي.

```text
SW-ACC(config)# ip dhcp snooping
SW-ACC(config)# ip dhcp snooping vlan 10,20
SW-ACC(config)# no ip dhcp snooping information option
SW-ACC(config)# ip dhcp snooping database flash:dhcp-snooping.db
SW-ACC(config)# interface GigabitEthernet1/0/48
SW-ACC(config-if)# description Uplink to DIST1
SW-ACC(config-if)# ip dhcp snooping trust
SW-ACC(config-if)# exit
SW-ACC(config)# interface range GigabitEthernet1/0/1 - 46
SW-ACC(config-if-range)# ip dhcp snooping limit rate 15
SW-ACC(config-if-range)# exit
SW-ACC(config)# errdisable recovery cause dhcp-rate-limit
```

التحقق (مخرجات تمثيلية ومختصرة):

```text
SW-ACC# show ip dhcp snooping
Switch DHCP snooping is enabled
DHCP snooping is configured on following VLANs:
10,20
DHCP snooping is operational on following VLANs:
10,20
Insertion of option 82 is disabled
Verification of hwaddr field is enabled
Interface                  Trusted    Allow option    Rate limit (pps)
-----------------------    -------    ------------    ----------------
GigabitEthernet1/0/48      yes        yes             unlimited
GigabitEthernet1/0/5       no         no              15
SW-ACC# show ip dhcp snooping binding
MacAddress          IpAddress        Lease(sec)  Type           VLAN  Interface
------------------  ---------------  ----------  -------------  ----  --------------------
00:50:56:A1:10:05   10.10.10.21      86211       dhcp-snooping   10    GigabitEthernet1/0/5
Total number of bindings: 1
```

لاحظ السطر `Verification of hwaddr field is enabled` الذي يمثل فحص `chaddr` الافتراضي. وعند وصل Server مزيف بالـ Port `Gi1/0/9` يظهر في السجل ما يشبه:

```text
%DHCP_SNOOPING-5-DHCP_SNOOPING_UNTRUSTED_PORT: DHCP_SNOOPING drop message on untrusted port, message type: DHCPOFFER, MAC sa: 0011.2233.4455
```

#### الأخطاء الشائعة

- **نسيان `ip dhcp snooping trust` على الـ Uplink،** فتُسقط كل ردود الـ Server ولا يحصل أي Client على عنوان بعد التفعيل مباشرة.
- **تفعيل الميزة عالمياً دون `ip dhcp snooping vlan`،** فلا تعمل على أي VLAN ولا يُبنى جدول ربط.
- **مشكلة الخيار 82 مع Server يعمل بـ IOS** كما شُرحت أعلاه، فيبدو أن الميزة «كسرت» DHCP.
- **حد معدل منخفض جداً** على Port عليه هاتف وحاسوب أو على Port موصول بـ Access Point لاسلكي، فينتقل إلى err-disabled عند عودة التيار وطلب الأجهزة عناوينها معاً.
- **جعل الـ Ports الخاصة بالمستخدمين موثوقة** «لحل المشكلة»، فيضيع الهدف من الميزة.
- **عدم حفظ جدول الربط،** فبعد إعادة تشغيل الـ Switch يفقد DAI مرجعيته حتى تجدد الأجهزة إيجاراتها.

#### استكشاف الأعطال

1. **الـ Clients لا يحصلون على عناوين:** افحص `show ip dhcp snooping` للتأكد من الـ VLANs العاملة والـ Ports الموثوقة، ثم راجع الخيار 82 وسجل الـ Server.
2. **انتقال Port إلى err-disabled:** الأمر `show interfaces status err-disabled` يعرض السبب `dhcp-rate-limit`؛ ارفع الحد أو ابحث عن مصدر الـ Flooding، ثم `shutdown` و`no shutdown`.
3. **الـ Client حصل على عنوان من شبكة غريبة:** الأمر `show ip dhcp snooping binding` لا يحتوي الـ Client، وسجلات `DHCP_SNOOPING_UNTRUSTED_PORT` تكشف الـ Port الذي يتصل به الـ Server المزيف.
4. **الإحصاءات:** الأمر `show ip dhcp snooping statistics` يعرض أعداد الرسائل المسقطة حسب السبب، حسب المنصة.

#### نقاط مهمة للامتحان

- كل الـ Ports غير موثوقة افتراضياً، والـ Port غير الموثوق يُسقط رسائل الـ Server، أي OFFER وACK وNAK.
- الـ Ports الموثوقة: نحو الـ Server الحقيقي والـ Uplinks.
- التشغيل يحتاج `ip dhcp snooping` و`ip dhcp snooping vlan` معاً.
- جدول الربط (MAC وIP وإيجار وVLAN وPort) هو مرجعية DAI وIP Source Guard.
- تجاوز `limit rate` يضع الـ Port في err-disabled بالسبب `dhcp-rate-limit`، والخيار 82 يُدرج افتراضياً.

#### أسئلة مراجعة

1. بعد تفعيل DHCP Snooping على Access Switch وعلى VLAN 10، توقف كل المستخدمين عن الحصول على عناوين. ما أول ما تتحقق منه؟
   <details><summary>الإجابة</summary>أن الـ Uplink نحو الـ Server أو الـ Relay Agent معرّف بـ `ip dhcp snooping trust`، ثم مسألة الخيار 82 مع الـ Server إذا كان الـ Link موثوقاً.</details>
2. موظف وصل Router منزلياً بـ Port مكتبه. ما الذي يحدث لرسائل OFFER التي يرسلها بعد تفعيل الميزة؟
   <details><summary>الإجابة</summary>تُسقط لأنها رسائل Server وصلت على Port غير موثوق، ويُسجل حدث في السجل، فلا تصل إلى أي Client.</details>
3. لماذا يقال إن DHCP Snooping «أساس» لميزات أخرى؟
   <details><summary>الإجابة</summary>لأنه يبني جدول الربط بين MAC وIP وVLAN والـ Port من تبادلات DHCP الحقيقية، وتعتمد عليه DAI للتحقق من رسائل ARP وIP Source Guard للتحقق من عناوين المصدر.</details>
4. انتقل Port عليه Access Point لاسلكي يخدم 40 جهازاً إلى err-disabled صباحاً بالسبب `dhcp-rate-limit`. ما التفسير وما الحل؟
   <details><summary>الإجابة</summary>عدد كبير من الأجهزة طلب عناوين في الوقت نفسه فتجاوز الـ Port الحد المضبوط. الحل رفع الحد على هذا الـ Port بما يناسب عدد الأجهزة، وتفعيل `errdisable recovery cause dhcp-rate-limit` إذا أردت استعادة تلقائية.</details>
5. ما الهجوم الذي يواجهه فحص تطابق الـ Source MAC مع الحقل `chaddr` وتحديد المعدل؟
   <details><summary>الإجابة</summary>استنزاف DHCP (DHCP starvation)، حيث يرسل المهاجم طلبات كثيرة بعناوين Clients وهمية لاستنفاد مجمّع العناوين.</details>

#### اللابات وبنك الأسئلة

- [Lab 14-01: أمان الطبقة الثانية وتقوية الأجهزة](../../../ccna/14-network-security-fundamentals/labs/ccna-lab-14-01-l2-security-device-hardening/README.md) — المستوى الأساسي.
- [Lab 14-06: نموذج تهديدات الفرع مع DHCP Snooping وDAI وPort Security](../../../ccna/14-network-security-fundamentals/labs/ccna-lab-14-06-branch-threat-model-vti-l2-security/README.md) — المستوى المتوسط.
- [Lab 14-03: الاستجابة لحادثة DHCP Server مزيف وتسميم ARP](../../../ccna/14-network-security-fundamentals/labs/ccna-lab-14-03-l2-attack-incident-response/README.md) — المستوى المتقدم.
- [بنك أسئلة الموضوع 4.7.a في الإصدار 2.0](../../../questions/ccna-200-301-v2.0/4.7.a.yaml) (20 سؤالاً أصلياً، وتجده أيضاً في [محاكي الامتحان](../../../exam/index.html)). وللتدريب الإضافي على هذا الموضوع من الإصدار 1.1: تدرب بـ [بنك أسئلة 5.7 (أمان الطبقة الثانية)](../../../questions/ccna-200-301-v1.1/5.7.yaml).
- أقسام مرتبطة: [5.7 أمان الطبقة الثانية في كتاب الإصدار 1.1](../ccna-200-301-v1.1/05-security-fundamentals.md#topic-5.7) و[4.7.b DAI في هذا الفصل](#topic-4.7.b) و[4.4 استكشاف أعطال DHCP في كتاب ENARSI](../enarsi-300-410-v1.1/04-infrastructure-services.md#topic-4.4).
- [وحدة CCNA 14: أساسيات أمان الشبكات](../../../ccna/14-network-security-fundamentals/README.md) للشرح الكامل بالإنجليزية.

<a id="topic-4.7.b"></a>
### 4.7.b — الفحص الديناميكي لرسائل ARP (Dynamic ARP inspection)

#### الشرح

ضمن الهدف الأم **إعداد ميزات أمان الطبقة الثانية**، تعالج **DAI (Dynamic ARP Inspection)** أخطر نقطة ضعف في IPv4 داخل الـ LAN: بروتوكول **ARP** الذي يربط عنوان IP بعنوان MAC لا يملك أي مصادقة. أي جهاز يستطيع أن يرسل رد ARP، حتى دون طلب، يقول فيه «عنوان الـ Gateway `10.10.10.1` يقابل عنوان MAC الخاص بي». الأجهزة تحدّث جداول ARP لديها بهذا الرد، فترسل حركتها المتجهة إلى الـ Gateway إلى المهاجم، وهو يمررها بعد قراءتها أو تعديلها. هذا هو **تسميم ARP (ARP poisoning أو ARP spoofing)**، وهو طريق كلاسيكي لهجوم **رجل في المنتصف (Man-in-the-Middle)**.

**كيف تعمل DAI:** تعمل لكل VLAN، وتقسم الـ Ports مثل DHCP Snooping إلى موثوقة وغير موثوقة (كل الـ Ports غير موثوقة افتراضياً).

- على **الـ Port الموثوق** لا تُفحص رسائل ARP، ويُجعل كذلك على الـ Uplinks بين الـ Switches وعلى الـ Port المتصل بالـ Router، لأن الـ Switch المجاور يفحص ما يدخل من منافذه هو.
- على **الـ Port غير الموثوق** يعترض الـ Switch كل طلب ورد ARP، ويقارن الزوج (الـ Sender IP والـ Sender MAC) الموجود داخل رسالة ARP بمرجعيتين بالترتيب: أولاً **قوائم ARP ACL** إن وُجدت، ثم **جدول ربط DHCP Snooping**. إذا سمحت بها القائمة تُمرر، وإذا رفضتها القائمة بمدخل `deny` صريح تُسقط دون الرجوع إلى الجدول، وإذا لم تطابق أي مدخل يُرجع إلى الجدول: التطابق يعني الـ Forwarding، وعدمه يعني الإسقاط والتسجيل.

لهذا تعتمد DAI عملياً على **DHCP Snooping**: بدونه لا يوجد جدول ربط، فتُسقط رسائل ARP لكل الأجهزة على الـ Ports غير الموثوقة. أما الأجهزة ذات العناوين **الثابتة** (طابعات، Servers، كاميرات) فليست في الجدول لأنها لم تمر بـ DHCP، فتحتاج إلى **ARP ACL** تسمح بزوجها صراحة وتُربط بـ VLAN بالأمر `ip arp inspection filter <acl> vlan <id>`. وإذا أُضيفت الكلمة `static` إلى هذا الأمر فإن عدم التطابق مع القائمة ينهي الفحص بالرفض دون الرجوع إلى جدول الربط.

**فحوص إضافية اختيارية (`ip arp inspection validate`):**

| الخيار | ما يتحقق منه |
|---|---|
| `src-mac` | الـ Source MAC في الـ Ethernet Header يطابق الـ Sender MAC داخل رسالة ARP (في الطلبات والردود) |
| `dst-mac` | الـ Destination MAC في الـ Ethernet Header يطابق الـ Target MAC داخل رد ARP |
| `ip` | رفض عناوين IP غير منطقية مثل `0.0.0.0` و`255.255.255.255` وعناوين الـ Multicast |

تُكتب الخيارات في أمر واحد، لأن كل أمر جديد يستبدل السابق.

**تحديد المعدل:** لأن فحص ARP يتم بالمعالج، يمكن أن يُستخدم ARP Flooding لإرهاق الـ Switch. لذلك تحدد DAI افتراضياً **15 رسالة ARP في الثانية** على كل Port غير موثوق، ولا حد على الـ Ports الموثوقة. إذا تجاوز الـ Port الحد ينتقل إلى **err-disabled** بالسبب `arp-inspection`. ويُعدل الحد بالأمر `ip arp inspection limit rate <pps>` على الـ Port.

```mermaid
flowchart TD
  A["رسالة ARP على منفذ في VLAN مفحوصة"] --> T{"المنفذ موثوق؟"}
  T -- "نعم" --> OK["تُمرر دون فحص"]
  T -- "لا" --> R{"تجاوز حد المعدل؟"}
  R -- "نعم" --> E["err-disabled: arp-inspection"]
  R -- "لا" --> V{"فحوص validate إن فُعلت"}
  V -- "فشل" --> DROP["تُسقط وتُسجل"]
  V -- "نجح" --> ACL{"ARP ACL تطابق؟"}
  ACL -- "permit" --> OK
  ACL -- "deny صريح" --> DROP
  ACL -- "لا تطابق" --> B{"جدول ربط DHCP Snooping يطابق؟"}
  B -- "نعم" --> OK
  B -- "لا" --> DROP
```

#### مثال عملي

نكمل على SW-ACC من القسم السابق، حيث يعمل DHCP Snooping على VLAN 10. وفي VLAN 10 طابعة بعنوان ثابت `10.10.10.5` وعنوان MAC `0050.5600.0105` على `Gi1/0/20`، وAccess Point على `Gi1/0/30` يخدم عدداً كبيراً من الأجهزة.

```text
SW-ACC(config)# arp access-list STATIC-HOSTS
SW-ACC(config-arp-nacl)# permit ip host 10.10.10.5 mac host 0050.5600.0105
SW-ACC(config-arp-nacl)# exit
SW-ACC(config)# ip arp inspection vlan 10
SW-ACC(config)# ip arp inspection filter STATIC-HOSTS vlan 10
SW-ACC(config)# ip arp inspection validate src-mac dst-mac ip
SW-ACC(config)# interface GigabitEthernet1/0/48
SW-ACC(config-if)# ip arp inspection trust
SW-ACC(config-if)# interface GigabitEthernet1/0/30
SW-ACC(config-if)# ip arp inspection limit rate 100
SW-ACC(config-if)# exit
SW-ACC(config)# errdisable recovery cause arp-inspection
```

التحقق (مخرجات تمثيلية ومختصرة):

```text
SW-ACC# show ip arp inspection vlan 10
Source Mac Validation      : Enabled
Destination Mac Validation : Enabled
IP Address Validation      : Enabled
 Vlan     Configuration    Operation   ACL Match          Static ACL
 ----     -------------    ---------   ---------          ----------
   10     Enabled          Active      STATIC-HOSTS       No
SW-ACC# show ip arp inspection interfaces GigabitEthernet1/0/7
 Interface        Trust State     Rate (pps)    Burst Interval
 ---------------  -----------     ----------    --------------
 Gi1/0/7          Untrusted               15                 1
SW-ACC# show ip arp inspection statistics vlan 10
 Vlan      Forwarded        Dropped     DHCP Drops      ACL Drops
 ----      ---------        -------     ----------      ---------
   10           5120             22             22              0
```

جهاز على `Gi1/0/7` (عنوانه من DHCP `10.10.10.33`) بدأ يرسل ردوداً يدعي فيها أنه `10.10.10.1`. هذه الردود لا تطابق جدول الربط فتُسقط، وتظهر في السجل رسائل من نوع `%SW_DAI-4-DHCP_SNOOPING_DENY` تذكر الـ Port وVLAN والزوج المزيف، وعداد `DHCP Drops` يزيد.

#### الأخطاء الشائعة

- **تفعيل DAI قبل DHCP Snooping أو دونه،** فتنقطع كل الأجهزة على الـ Ports غير الموثوقة.
- **نسيان الأجهزة ذات العناوين الثابتة** (الـ Gateway إن كان خلف Port غير موثوق، والطابعات والـ Servers)، فتنقطع بعد التفعيل.
- **عدم جعل الـ Uplinks موثوقة،** فتُفحص رسائل ARP القادمة من Switches أخرى ولا توجد في جدول هذا الـ Switch فتُسقط، وقد يتجاوز الـ Port حد 15 رسالة فيتوقف الـ Link كله.
- **كتابة `validate` في أوامر متتالية** ظناً أنها تتراكم، بينما الأمر الأخير يستبدل ما قبله.
- **إبقاء الحد الافتراضي على Ports مزدحمة** مثل الـ Ports الموصولة بالـ Access Points أو بالـ Servers الافتراضية.

#### استكشاف الأعطال

1. جهاز فقد الاتصال بعد التفعيل: هل هو في `show ip dhcp snooping binding`؟ إن لم يكن (عنوان ثابت) أضف له ARP ACL.
2. افحص `show ip arp inspection statistics vlan <id>` : عداد `DHCP Drops` يعني رسائل لم تطابق الجدول، و`ACL Drops` يعني رفضاً من قائمة ARP.
3. الأمر `show ip arp inspection interfaces` يبين حالة الثقة والحد لكل Port.
4. إذا انتقل Port إلى err-disabled بالسبب `arp-inspection`: ابحث عن مصدر الـ Flooding أو ارفع الحد، ثم أعد تشغيل الـ Port أو اعتمد على `errdisable recovery`.
5. الأمر `show ip arp inspection log` يعرض آخر الرسائل المسقطة إن كان مخزن السجل مفعّلاً.

#### نقاط مهمة للامتحان

- تمنع DAI تسميم ARP بمقارنة زوج IP/MAC داخل رسالة ARP بجدول ربط DHCP Snooping وقوائم ARP ACL.
- كل الـ Ports غير موثوقة افتراضياً، وتُفحص الرسائل على غير الموثوقة فقط.
- الحد الافتراضي 15 رسالة/ثانية على الـ Port غير الموثوق، وتجاوزه يعني err-disabled.
- الأجهزة ذات العناوين الثابتة تحتاج `arp access-list` مع `ip arp inspection filter`.
- الأمر `ip arp inspection validate src-mac dst-mac ip` يضيف فحوصاً إضافية تُكتب في أمر واحد.

#### أسئلة مراجعة

1. بعد تفعيل `ip arp inspection vlan 10` فقط، توقف كل المستخدمين عن الوصول إلى الـ Gateway، مع أن DHCP Snooping لم يُفعل. لماذا؟
   <details><summary>الإجابة</summary>لأن DAI لا تجد جدول ربط تقارن به، فتُسقط رسائل ARP من كل الـ Ports غير الموثوقة، ولا يستطيع أي جهاز حل عنوان الـ Gateway.</details>
2. انقطع Server بعنوان ثابت `10.10.10.200` بعد تفعيل DAI بينما بقيت أجهزة DHCP تعمل. ما الحل؟
   <details><summary>الإجابة</summary>إنشاء `arp access-list` تسمح بزوج IP وMAC للـ Server وربطها بالـ VLAN بالأمر `ip arp inspection filter <acl> vlan 10`.</details>
3. الـ Uplink بين اثنين من الـ Switches أصبح err-disabled بعد تفعيل DAI. ما السبب الأرجح؟
   <details><summary>الإجابة</summary>لم يُعرّف الـ Link كـ Port موثوق، فطُبق عليه الحد الافتراضي 15 رسالة ARP في الثانية، وتجاوزته الحركة المجمعة من Switch آخر. الحل `ip arp inspection trust` على الـ Link.</details>
4. ما الفرق بين ما يفحصه خيار `src-mac` وما تفحصه DAI أساساً؟
   <details><summary>الإجابة</summary>الفحص الأساسي يقارن زوج IP/MAC داخل رسالة ARP بالجدول، أما `src-mac` فيقارن الـ Source MAC في الـ Ethernet Header بالـ Sender MAC داخل رسالة ARP، فيكشف الـ Frames التي يختلف فيها الـ Header عن المحتوى.</details>
5. هل تحمي DAI من مهاجم يرسل IP Packets عادية بعنوان مصدر مزيف دون ARP؟
   <details><summary>الإجابة</summary>لا، DAI تفحص رسائل ARP فقط. انتحال عنوان المصدر في IP Packets تعالجه ميزة IP Source Guard التي تعتمد على جدول الربط نفسه.</details>

#### اللابات وبنك الأسئلة

- [Lab 14-01: أمان الطبقة الثانية وتقوية الأجهزة](../../../ccna/14-network-security-fundamentals/labs/ccna-lab-14-01-l2-security-device-hardening/README.md) — المستوى الأساسي.
- [Lab 14-06: نموذج تهديدات الفرع مع DHCP Snooping وDAI وPort Security](../../../ccna/14-network-security-fundamentals/labs/ccna-lab-14-06-branch-threat-model-vti-l2-security/README.md) — المستوى المتوسط.
- [Lab 14-03: الاستجابة لحادثة DHCP Server مزيف وتسميم ARP](../../../ccna/14-network-security-fundamentals/labs/ccna-lab-14-03-l2-attack-incident-response/README.md) — المستوى المتقدم.
- [بنك أسئلة الموضوع 4.7.b في الإصدار 2.0](../../../questions/ccna-200-301-v2.0/4.7.b.yaml) (20 سؤالاً أصلياً، وتجده أيضاً في [محاكي الامتحان](../../../exam/index.html)). وللتدريب الإضافي على هذا الموضوع من الإصدار 1.1: تدرب بـ [بنك أسئلة 5.7 (أمان الطبقة الثانية)](../../../questions/ccna-200-301-v1.1/5.7.yaml).
- أقسام مرتبطة: [4.7.a DHCP Snooping في هذا الفصل](#topic-4.7.a) و[5.7 أمان الطبقة الثانية في كتاب الإصدار 1.1](../ccna-200-301-v1.1/05-security-fundamentals.md#topic-5.7) و[حارس مصدر IP والتحكم بالعواصف في كتاب ENCOR](../encor-350-401-v1.2/L1-legacy-ccnp-rs.md#legacy-ipsg-storm-control).
- [وحدة CCNA 14: أساسيات أمان الشبكات](../../../ccna/14-network-security-fundamentals/README.md) للشرح الكامل بالإنجليزية.

<a id="topic-4.7.c"></a>
### 4.7.c — التحكم بالعواصف (Storm control)

#### الشرح

ضمن الهدف الأم **إعداد ميزات أمان الطبقة الثانية**، يحمي **التحكم بالعواصف (Storm control)** الشبكة من **عاصفة الـ Packets (Packet storm)**: سيل من الـ Frames يُغرق VLAN كاملة فيستهلك الـ Bandwidth ومعالجات الأجهزة. أشهر أسبابها **Loop في الطبقة الثانية (Layer 2 loop)** عندما يوصل أحدهم Cable بين اثنين من الـ Ports أو Switch صغيراً بطريقة خاطئة وSTP غير قادر على منعها، فتدور الـ Broadcast Frames بلا نهاية لأن الـ Ethernet Header لا يحتوي على TTL. ومن الأسباب أيضاً بطاقة شبكة معطلة ترسل بلا توقف، أو برمجية ضارة، أو تطبيق Multicast خاطئ الإعداد. وهذا موضوع جديد في الإصدار 2.0 بصفته هدفاً مستقلاً.

**كيف يعمل:** يُضبط على كل Port لكل نوع من الحركة على حدة: **الـ Broadcast**، و**الـ Multicast**، و**الـ Unicast**، ويختلف بحسب المنصة هل يقيس هذا الأخير كل حركة unicast أم المجهولة منها فقط. يقيس الـ Switch في الـ Hardware كمية الحركة من هذا النوع الداخلة إلى الـ Port خلال **فترة ثانية واحدة**، ويقارنها بحدين:

- **حد الصعود (Rising threshold):** إذا تجاوزته الحركة يبدأ الـ Switch بإسقاط هذا النوع من الحركة على الـ Port (Filtering)، بينما تبقى الأنواع الأخرى تمر.
- **حد الهبوط (Falling threshold):** اختياري؛ يعود المرور الطبيعي عندما تنخفض الحركة تحته. إذا لم يُضبط يساوي حد الصعود. وجود فرق بين الحدين يمنع التذبذب بين الحجب والمرور.

**وحدات الحدود:** ثلاث صيغ، كلها بالأمر `storm-control <type> level ...`:

| الصيغة | مثال | المعنى |
|---|---|---|
| نسبة مئوية من سرعة الـ Port | `storm-control broadcast level 1.00 0.50` | صعود عند 1% وهبوط عند 0.5% |
| بتات في الثانية | `storm-control broadcast level bps 10m 5m` | صعود عند 10 ميغابت/ث |
| Packets في الثانية | `storm-control broadcast level pps 2k 1k` | صعود عند 2000 Packet/ث |

النسبة المئوية هي الأشهر في الامتحان. وصيغة الـ Packets في الثانية أدق عندما تكون الـ Frames في العاصفة صغيرة، لأن الـ Broadcast Frames الصغيرة تشكل عدداً ضخماً من الـ Packets بحجم بيانات قليل.

**الإجراء عند التجاوز (`storm-control action`):**

- **دون أمر إجراء:** الافتراضي هو الإسقاط فقط (Filter)، ويبقى الـ Port يعمل.
- `shutdown` : يضع الـ Port في **err-disabled** بالسبب `storm-control`، فيتوقف تماماً حتى يعيده المسؤول أو تعيده الاستعادة التلقائية.
- `trap` : يرسل رسالة SNMP Trap ورسالة سجل، مع استمرار الإسقاط.

**أين يُطبق ولماذا لا يغني عن STP:** يوضع على الـ Access ports المتجهة إلى المستخدمين، وأحياناً بحدود أعلى على الـ Uplinks. التحكم بالعواصف يحد من **أثر** العاصفة ولا يمنع **سببها**؛ الوقاية من الـ Loops وظيفة STP وBPDU Guard، والاثنان يعملان معاً: BPDU Guard يغلق الـ Port إذا ظهر عليه Switch، والتحكم بالعواصف يحمي إذا تكونت الـ Loop بحيث لا تعود BPDU إلى الـ Port، مثل Loop خلف جهاز يُسقط BPDU ولا يمررها (بعض الـ Switches غير المُدارة أو أجهزة التجسير البرمجية)، أو Port لم يُفعل عليه BPDU Guard.

```mermaid
flowchart LR
  L["حلقة تحت مكتب: سويتش غير مُدار"] --> P["Gi1/0/5 منفذ وصول"]
  P --> M{"حركة البث خلال ثانية"}
  M -- "أقل من 1%" --> F["تمرير طبيعي"]
  M -- "تجاوزت 1%" --> X["إسقاط البث على المنفذ"]
  X --> A{"storm-control action"}
  A -- "بلا إجراء" --> X2["إسقاط فقط"]
  A -- "trap" --> T["سجل وSNMP Trap"]
  A -- "shutdown" --> S["err-disabled: storm-control"]
```

#### مثال عملي

**1. الحساب:** لدينا Port بسرعة 1 جيجابت/ث وحد Broadcast قدره 1%:

- الـ Bandwidth المسموح للـ Broadcast = 1,000,000,000 × 0.01 = **10 ميغابت/ث**.
- أصغر Ethernet Frame حجمه 64 بايت، ويضاف على السلك 20 بايت (المقدمة Preamble والفاصل بين الـ Frames IFG) فيصبح 84 بايت = 672 بت. أقصى معدل على السلك = 1,000,000,000 ÷ 672 ≈ 1,488,095 Frame/ث، و1% منه ≈ **14,881 Frame/ث**.

يعني ذلك أن حد 1% يسمح بآلاف الـ Broadcast Frames في الثانية، وهو أكثر بكثير مما يحتاجه حاسوب عادي (عشرات قليلة)، لكنه يقطع العاصفة التي تصل إلى مئات الآلاف.

**2. الإعداد** على الـ Ports الخاصة بالمستخدمين في Switch يعمل بـ IOS XE:

```text
SW-ACC(config)# interface range GigabitEthernet1/0/1 - 46
SW-ACC(config-if-range)# storm-control broadcast level 1.00 0.50
SW-ACC(config-if-range)# storm-control multicast level 5.00 2.50
SW-ACC(config-if-range)# storm-control action trap
SW-ACC(config-if-range)# exit
SW-ACC(config)# interface GigabitEthernet1/0/40
SW-ACC(config-if)# description Lab bench - strict
SW-ACC(config-if)# storm-control broadcast level pps 500 300
SW-ACC(config-if)# storm-control action shutdown
SW-ACC(config-if)# exit
SW-ACC(config)# errdisable recovery cause storm-control
SW-ACC(config)# errdisable recovery interval 300
```

**3. التحقق** أثناء عاصفة على `Gi1/0/5` (مخرجات تمثيلية):

```text
SW-ACC# show storm-control GigabitEthernet1/0/5 broadcast
Interface  Filter State   Upper        Lower        Current
---------  -------------  -----------  -----------  ----------
Gi1/0/5    Blocking           1.00%        0.50%        37.40%
SW-ACC# show logging | include STORM
%STORM_CONTROL-3-FILTERED: A packet storm was detected on Gi1/0/5. A packet filter action has been applied on the interface.
```

الحالة `Blocking` تعني أن الـ Broadcast يُسقط الآن على هذا الـ Port، والقيمة الحالية 37.40% تكشف حجم العاصفة. وبعد إزالة الـ Loop تنخفض الحركة تحت 0.50% فتعود الحالة إلى `Forwarding`.

#### الأخطاء الشائعة

- **حدود منخفضة جداً** على Ports تحتاج بثاً أو بثاً متعدداً مشروعاً (Servers، أنظمة صوت أو فيديو)، فتنقطع خدماتها بلا سبب ظاهر.
- **استخدام `shutdown` على كل الـ Ports** دون استعادة تلقائية، فيتحول ارتفاع مؤقت إلى انقطاع طويل يتطلب تدخلاً يدوياً.
- **الظن أن التحكم بالعواصف يمنع الـ Loops،** والصحيح أنه يحد من أثرها فقط؛ الوقاية بـ STP وBPDU Guard.
- **تطبيق حدود الـ Access Ports نفسها على الـ Uplinks،** فتُسقط حركة الـ Broadcast المجمعة المشروعة من Switches كثيرة.
- **نسيان أن الحد يُقاس على الحركة الداخلة إلى الـ Port،** لا على الخارجة منه.
- **افتراض دعم كل الصيغ:** بعض المنصات أو المحاكيات لا تدعم الحركة الأحادية أو حد الهبوط أو صيغة pps، فتحقق من منصتك.

#### استكشاف الأعطال

1. **مستخدمون في VLAN كاملة يشكون البطء:** افحص `show storm-control broadcast` لكل الـ Ports؛ الـ Port في حالة `Blocking` أو بقيمة حالية عالية هو مصدر العاصفة أو مدخلها.
2. **توقف Port:** يظهر في `show interfaces status err-disabled` بالسبب `storm-control`. ابحث عن الـ Loop أو الجهاز المعطل خلفه قبل إعادة تشغيله.
3. **التحقق من الـ Loop:** الأمر `show mac address-table` وسجلات `MACFLAP` (تنقل عنوان MAC نفسه بين اثنين من الـ Ports) دليل على Loop.
4. **سجل الأحداث:** رسائل `STORM_CONTROL` في `show logging` تحدد وقت بدء العاصفة والـ Port.
5. **خدمة توقفت بعد التفعيل:** قارن معدل الـ Broadcast أو الـ Multicast الطبيعي لهذه الخدمة بالحد المضبوط، وارفعه على منفذها فقط.

#### نقاط مهمة للامتحان

- يُضبط لكل نوع حركة (broadcast وmulticast وunicast) وعلى الحركة الداخلة إلى الـ Port، ويُقاس كل ثانية.
- الحد بالنسبة المئوية من سرعة الـ Port (`level 1.00`) أو بـ `bps` أو `pps`، وحد الهبوط اختياري ويساوي حد الصعود إن لم يُكتب.
- الإجراء الافتراضي إسقاط الحركة الزائدة فقط؛ `shutdown` يضع الـ Port في err-disabled، و`trap` يرسل تنبيهاً.
- الأمر `show storm-control` يعرض الحدين والقيمة الحالية والحالة (Forwarding أو Blocking).
- يحد من أثر العواصف ولا يمنع الـ Loops؛ يكمل STP وBPDU Guard.

#### أسئلة مراجعة

1. ضُبط `storm-control broadcast level 2.00` على Port سرعته 100 ميغابت/ث. كم ميغابت/ث من الـ Broadcast يُسمح بها قبل الإسقاط؟
   <details><summary>الإجابة</summary>2% من 100 ميغابت/ث = 2 ميغابت/ث.</details>
2. ضُبط `storm-control broadcast level 1.00 0.50` دون أي أمر `action`. ماذا يحدث عندما يصل الـ Broadcast إلى 30%؟
   <details><summary>الإجابة</summary>يسقط الـ Switch حركة الـ Broadcast على الـ Port ويبقى الـ Port يعمل وتمر الأنواع الأخرى من الحركة، ثم يعود الـ Broadcast إلى المرور عندما ينخفض تحت 0.50%.</details>
3. لماذا قد تختار حداً بالـ Packets في الثانية بدلاً من النسبة المئوية على Port سرعته 10 جيجابت/ث؟
   <details><summary>الإجابة</summary>لأن 1% من 10 جيجابت/ث كبير جداً (100 ميغابت/ث)، وعاصفة من Frames صغيرة قد تُرهق معالجات الأجهزة في الـ VLAN قبل أن تبلغ هذه النسبة، فحد pps يعبر بدقة أكبر عن الحمل الفعلي.</details>
4. بعد تكون Loop خلف Switch منزلي يُسقط BPDU ولا يمررها، لم يتوقف الـ Port بـ BPDU Guard. أي ميزة كانت ستحد من الضرر، وكيف؟
   <details><summary>الإجابة</summary>التحكم بالعواصف: حين يتجاوز الـ Broadcast الحد على الـ Port يُسقط الزائد، ومع `storm-control action shutdown` يوضع الـ Port في err-disabled فتنقطع الـ Loop عن بقية الشبكة.</details>
5. ما الفرق بين حالة الـ Port `Blocking` في `show storm-control` والحالة err-disabled؟
   <details><summary>الإجابة</summary>الحالة `Blocking` تعني أن نوع الحركة المعني يُسقط مؤقتاً بينما الـ Port يعمل والحركة الأخرى تمر، أما err-disabled فتعني أن الـ Port أُغلق بالكامل لأن الإجراء المضبوط `shutdown`.</details>

#### اللابات وبنك الأسئلة

- [Lab 03-02: معايير الـ Access Ports والتحكم بالعواصف وجدول MAC](../../../ccna/03-ethernet-and-switching/labs/ccna-lab-03-02-interface-tuning-storm-control/README.md) — المستوى المتوسط، وهو الـ Lab الوحيد المرتبط بالموضوع حالياً.
- للتدريب الأساسي والمتقدم، الأقرب [Lab 03-03: الـ Ports المتوقفة ومعالجة الانتهاكات وتنقل عناوين MAC](../../../ccna/03-ethernet-and-switching/labs/ccna-lab-03-03-errdisable-mac-flapping/README.md) لأحداث err-disabled وتنقل MAC، و[Lab 03-04: تحليل الـ Flooding للـ Unicast المجهول](../../../ccna/03-ethernet-and-switching/labs/ccna-lab-03-04-unknown-unicast-flooding-analysis/README.md) وفيه أثر جانبي للتحكم بالعواصف.
- [بنك أسئلة الموضوع 4.7.c في الإصدار 2.0](../../../questions/ccna-200-301-v2.0/4.7.c.yaml) (20 سؤالاً أصلياً، وتجده أيضاً في [محاكي الامتحان](../../../exam/index.html)). لم يكن لهذا الموضوع بنك في الإصدار 1.1.
- أقسام مرتبطة: [حارس مصدر IP والتحكم بالعواصف في كتاب ENCOR](../encor-350-401-v1.2/L1-legacy-ccnp-rs.md#legacy-ipsg-storm-control).
- [وحدة CCNA 03: الإيثرنت والـ Switches](../../../ccna/03-ethernet-and-switching/README.md) للشرح الكامل بالإنجليزية.

<a id="topic-4.7.d"></a>
### 4.7.d — حارس إعلانات الراوتر في IPv6 (RA guard)

#### الشرح

ضمن الهدف الأم **إعداد ميزات أمان الطبقة الثانية**، يضيف الإصدار 2.0 ميزة خاصة بـ IPv6 لم تكن في الإصدار 1.1: **RA Guard**. لفهمها نحتاج إلى تذكر كيف يعرف جهاز IPv6 بوابته.

**إعلان الـ Router (Router Advertisement, RA):** في IPv6 لا يأتي عنوان الـ Default Gateway من DHCP كما في IPv4، بل من رسائل **بروتوكول الـ Neighbor Discovery (Neighbor Discovery Protocol, NDP)** المبني على ICMPv6. ويرسل الـ Router دورياً رسالة RA (من النوع 134 في ICMPv6) إلى العنوان `ff02::1` (كل العقد)، ويرد بها على **طلب الـ Router (Router Solicitation, RS)** (النوع 133) الذي يرسله الجهاز عند تشغيله. وتحمل الرسالة: عنوان المصدر المحلي للـ Link (Link-local) للـ Router الذي يصبح Default Gateway، و**مدة صلاحية الـ Router (Router lifetime)** حيث القيمة 0 تعني «لا تستخدمني كـ Gateway»، و**الـ Prefixes (Prefix information)** التي يبني منها الجهاز عنوانه بـ SLAAC، وأولوية الـ Router (High أو Medium أو Low)، والعلمين **M** و**O** اللذين يوجهان الجهاز إلى DHCPv6، وأحياناً MTU وDNS Servers.

**المشكلة:** الأجهزة تقبل أي RA تصلها دون تحقق. فأي جهاز على Port مخصص للمستخدمين يستطيع إرسال RA مزيفة (**Rogue RA**)، سواء كان مهاجماً، أو حاسوباً فُعلت فيه مشاركة الاتصال، أو Router منزلياً وُصل خطأً. النتائج:

- **رجل في المنتصف:** رسالة RA بأولوية `High` تجعل الأجهزة تفضل المهاجم كـ Gateway لها.
- **انقطاع الخدمة:** رسالة RA تحمل عنوان الـ Router الحقيقي المنتحل ومدة صلاحية 0، فتحذف الأجهزة بوابتها الصحيحة؛ أو Prefix خاطئ فتبني الأجهزة عناوين لا تُوجه.
- **الـ Flooding بالإعلانات:** آلاف رسائل RA بـ Prefixes عشوائية ترهق الأجهزة.

**الحل: RA Guard**، وهي ميزة على **الـ Access Switch** (وصفها RFC 6105) تفحص رسائل RA الداخلة إلى كل Port وتقرر بحسب **دور الجهاز (Device role)** المضبوط للـ Port:

| دور الـ Port | ما يحدث لرسائل RA الداخلة | أين يُستخدم |
|---|---|---|
| `host` (الافتراضي في الـ Policy) | تُسقط، ومعها رسائل ICMPv6 Redirect | كل الـ Ports الخاصة بالمستخدمين والطابعات والـ Access Points |
| `router` | تُقبل، ويمكن على بعض المنصات التحقق من محتواها (الـ Prefixes المسموحة، وأقصى أولوية، والأعلام، وحد الـ Hops) | الـ Link إلى الـ Router الحقيقي، والـ Uplinks نحوه |

الفكرة نفسها التي رأيتها في DHCP Snooping: الجهاز الطرفي لا يجوز أن يتصرف كـ Server أو كـ Router، فتُسقط رسائل «الـ Server» على منافذه. وفي IOS XE يُضبط RA Guard بـ Policy: `ipv6 nd raguard policy <name>` ثم `device-role host|router`، ثم تُربط بالـ Port بالأمر `ipv6 nd raguard attach-policy <name>`. وفي الـ Catalyst Switches الحديثة أصبحت هذه الميزة جزءاً من مجموعة **أمان الحافة الأولى في IPv6 (IPv6 First Hop Security)** التي تضم أيضاً **DHCPv6 Guard** وND Inspection وSource Guard.

**حدود الميزة:**

- تحمي من RA القادمة عبر Ports `host` فقط؛ إذا كان المهاجم على Port مضبوط بالدور `router` فلا تحمي.
- محاولات قديمة للتهرب منها بإخفاء RA خلف Extension headers أو بتجزئتها عالجها RFC 7113، والمنصات الحديثة تتعامل معها، لكن مستوى الدعم يختلف بين المنصات.
- لا تمنع DHCPv6 Server مزيفاً، فهذا عمل DHCPv6 Guard.

**تمييز مهم:** الأمر `ipv6 nd ra suppress` يُكتب على **الـ Interface في الـ Router** ليمنعه هو من إرسال RA الدورية (والصيغة `ipv6 nd ra suppress all` تمنعه أيضاً من الرد على RS)، أما RA Guard فيُضبط على **الـ Port في الـ Switch** ليمنع الآخرين. الأول قد يسبب أن يفقد المستخدمون بوابتهم إذا كُتب خطأً على LAN Interface، والثاني لا يمس رسائل الـ Router الحقيقي ما دام منفذه `router`.

```mermaid
flowchart LR
  R1["R1 الراوتر الحقيقي fe80::1"] -- "RA مقبولة" --> U["Gi1/0/48 سياسة ROUTERS: device-role router"]
  U --- SW{{"SW-ACC"}}
  SW --- H1["Gi1/0/5 سياسة HOSTS: PC1"]
  SW --- H2["Gi1/0/9 سياسة HOSTS: جهاز يرسل RA مزيفة"]
  H2 -. "RA تُسقط عند المنفذ" .-> SW
```

#### مثال عملي

في VLAN 10 الـ Prefix `2001:db8:10:10::/64`، والـ Router R1 على الـ Link `Gi1/0/48`. اشتكى مستخدمون من انقطاع متقطع في IPv6. على حاسوب Linux في VLAN 10 ظهر Default Route ثانٍ (مخرجات تمثيلية):

```text
$ ip -6 route show default
default via fe80::1 dev eth0 proto ra metric 1024 expires 1790sec pref medium
default via fe80::a8bb:ccff:fedd:eeff dev eth0 proto ra metric 1024 expires 1795sec pref high
```

الـ Gateway الثاني بأولوية `high` ليس R1، فهي RA مزيفة من جهاز داخل الـ VLAN. الإعداد على SW-ACC:

```text
SW-ACC(config)# ipv6 nd raguard policy HOSTS
SW-ACC(config-nd-raguard)# device-role host
SW-ACC(config-nd-raguard)# exit
SW-ACC(config)# ipv6 nd raguard policy ROUTERS
SW-ACC(config-nd-raguard)# device-role router
SW-ACC(config-nd-raguard)# exit
SW-ACC(config)# interface range GigabitEthernet1/0/1 - 46
SW-ACC(config-if-range)# ipv6 nd raguard attach-policy HOSTS
SW-ACC(config-if-range)# exit
SW-ACC(config)# interface GigabitEthernet1/0/48
SW-ACC(config-if)# ipv6 nd raguard attach-policy ROUTERS
```

التحقق (مخرجات تمثيلية ومختصرة؛ الشكل يختلف حسب الإصدار):

```text
SW-ACC# show ipv6 nd raguard policy HOSTS
RA guard policy HOSTS configuration:
  device-role host
Policy HOSTS is applied on the following targets:
Target               Type  Policy               Feature        Target range
Gi1/0/1              PORT  HOSTS                RA guard       vlan all
Gi1/0/2              PORT  HOSTS                RA guard       vlan all
...
```

بعد انتهاء مدة صلاحية الإعلان المزيف (أو تجديد اتصال الأجهزة) يختفي المسار الثاني من الأجهزة، ويبقى `fe80::1` وحده. ثم يُتتبع الـ Port الذي يتصل به الجهاز المخالف من عنوان MAC المشتق من العنوان المحلي `fe80::a8bb:ccff:fedd:eeff` (أي `aabb.ccdd.eeff` بعد قلب البت السابع في صيغة EUI-64) بالأمر `show mac address-table address aabb.ccdd.eeff`.

#### الأخطاء الشائعة

- **ربط Policy بالدور `host` بالـ Link المتجه إلى الـ Router الحقيقي،** فتُسقط إعلاناته ويفقد الجميع IPv6 Gateway وعناوين SLAAC بعد انتهاء صلاحيتها.
- **الخلط بين RA Guard و`ipv6 nd ra suppress`** على الـ Router، وهما شيئان مختلفان في المكان والغرض.
- **نسيان الـ Uplinks في تصميم متعدد الـ Switches:** إذا كان الـ Router خلف Distribution Switch، فالـ Uplink في الـ Access Switch يجب أن يُضبط بالدور `router` أيضاً.
- **الاكتفاء بـ RA Guard** وترك DHCPv6 دون حماية في شبكة تستخدم العلم M.
- **افتراض أن المحاكي يدعم الميزة:** كثير من صور الـ Virtual Switches تدعمها جزئياً أو لا تدعمها.

#### استكشاف الأعطال

1. **الأجهزة لها IPv6 Gateways متعددة أو غريبة:** نفّذ على الجهاز `ip -6 route` أو `route print -6` أو `netsh interface ipv6 show route`، وقارن عنوان الـ Gateway بعنوان الـ Router المحلي الحقيقي.
2. **بعد التفعيل فقد الجميع IPv6:** افحص `show ipv6 nd raguard policy <name>` لكل Policy؛ تأكد أن الـ Port المتصل بالـ Router مرتبط بـ Policy بالدور `router`. وعلى R1 تأكد أن `show ipv6 interface` لا يذكر أن الإعلانات مكبوتة.
3. **تتبع المصدر:** التقاط الـ Packets (من النوع 134 في ICMPv6) على Port مراقبة يبين الـ Source MAC، ثم يحدد الأمر `show mac address-table` الـ Port.
4. **عدادات الإسقاط:** بحسب المنصة توجد أوامر عرض لعدادات أمان الحافة الأولى، فراجع وثائق إصدارك.

#### نقاط مهمة للامتحان

- رسالة RA من النوع 134 في ICMPv6 ورسالة RS من النوع 133، وتعطي RA الـ Default Gateway والـ Prefix لـ SLAAC والعلمين M وO.
- يعمل RA Guard على الـ Switch في الطبقة الثانية ويُسقط رسائل RA الداخلة من الـ Ports ذات الدور `host` ويقبلها من `router`.
- الإعداد: `ipv6 nd raguard policy` ثم `device-role`، ثم `ipv6 nd raguard attach-policy` على الـ Port.
- يحمي من الـ Gateway المزيف وهجمات رجل في المنتصف وانقطاع الخدمة عبر RA، ولا يحمي من DHCPv6 المزيف (DHCPv6 Guard).
- الأمر `ipv6 nd ra suppress` على الـ Router يمنعه من الإعلان، وليس ميزة حماية على الـ Switch.

#### أسئلة مراجعة

1. ما المعادل في IPv4 للدور الذي يمنعه RA Guard عن الأجهزة الطرفية، ولماذا التشابه؟
   <details><summary>الإجابة</summary>المعادل هو DHCP Snooping الذي يمنع رسائل الـ DHCP Server على الـ Ports غير الموثوقة. في IPv4 يأتي الـ Gateway من DHCP، وفي IPv6 يأتي من RA، فكلتا الميزتين تمنع الجهاز الطرفي من انتحال دور مصدر الـ Gateway.</details>
2. بعد ربط الـ Policy `HOSTS` بكل الـ Ports في الـ Access Switch بما فيها `Gi1/0/48` المتجه إلى الـ Router، توقف IPv6 تدريجياً. لماذا تدريجياً، وما الحل؟
   <details><summary>الإجابة</summary>لأن رسائل RA الحقيقية أصبحت تُسقط، والأجهزة تحتفظ بالـ Gateway والـ Prefix حتى تنتهي مدة صلاحيتهما فتفقدهما واحداً بعد الآخر. الحل ربط Policy بدور `router` بالـ Port `Gi1/0/48`.</details>
3. مهاجم أرسل RA بعنوان الـ Router الحقيقي المحلي ومدة صلاحية 0. ما أثرها على الأجهزة دون RA Guard؟
   <details><summary>الإجابة</summary>تحذف الأجهزة الـ Router الحقيقي من قائمة بواباتها الافتراضية، فينقطع اتصالها بخارج الشبكة عبر IPv6 (هجوم حرمان من الخدمة).</details>
4. لماذا لا تكفي RA Guard لحماية شبكة يضبط الـ Router فيها العلم M في الإعلانات؟
   <details><summary>الإجابة</summary>لأن العلم M يوجه الأجهزة إلى طلب عناوينها من DHCPv6، وDHCPv6 Server مزيف يمكنه أن يرد عليها. حماية ذلك تحتاج DHCPv6 Guard، فـ RA Guard لا يفحص رسائل DHCPv6.</details>
5. ما الفرق في المكان والغرض بين `ipv6 nd ra suppress` و`ipv6 nd raguard attach-policy`؟
   <details><summary>الإجابة</summary>الأول على الـ Interface في الـ Router ويمنع الـ Router نفسه من إرسال RA، والثاني على الـ Port في الـ Switch ويُسقط رسائل RA الواردة من الأجهزة الموصولة بهذا الـ Port حسب دوره.</details>

#### اللابات وبنك الأسئلة

- لا يوجد في المستودع بعد Lab مرتبط بـ RA Guard، وتحليل الفجوات يقترح ثلاثة Labs له. أقرب مادة عملية [Lab 14-01: أمان الطبقة الثانية وتقوية الأجهزة](../../../ccna/14-network-security-fundamentals/labs/ccna-lab-14-01-l2-security-device-hardening/README.md) لمنطق الـ Ports الموثوقة وغير الموثوقة، و[وحدة CCNA 04: عناوين IPv4 وIPv6](../../../ccna/04-ipv4-and-ipv6-addressing/README.md) لرسائل NDP وSLAAC.
- [بنك أسئلة الموضوع 4.7.d في الإصدار 2.0](../../../questions/ccna-200-301-v2.0/4.7.d.yaml) (20 سؤالاً أصلياً، وتجده أيضاً في [محاكي الامتحان](../../../exam/index.html)). لم يكن لهذا الموضوع بنك في الإصدار 1.1.
- أقسام مرتبطة: [3.4 أمان الحافة الأولى في IPv6 في كتاب ENARSI](../enarsi-300-410-v1.1/03-infrastructure-security.md#topic-3.4) للتعمق في DHCPv6 Guard وND Inspection وSource Guard، و[4.7.a DHCP Snooping في هذا الفصل](#topic-4.7.a).
- [وحدة CCNA 14: أساسيات أمان الشبكات](../../../ccna/14-network-security-fundamentals/README.md) للشرح الكامل بالإنجليزية.
- [تحليل الفجوات للإصدار 2.0](../../../docs/gap-analysis/ccna-200-301-v2.0.md) لما هو مخطط من Labs لهذا الموضوع.

<a id="topic-4.7.e"></a>
### 4.7.e — أمان المنافذ (Port security)

#### الشرح

ضمن الهدف الأم **إعداد ميزات أمان الطبقة الثانية**، يتحكم **أمان الـ Ports (Port security)** في **عناوين الـ Source MAC** المسموح لها بإرسال Frames عبر Port في الـ Switch. الـ Switch العادي يتعلم أي عنوان MAC يظهر على أي Port دون حد، وهذا يفتح ثلاث مشكلات: **هجوم الـ Flooding على جدول MAC (MAC flooding)** حيث يرسل جهاز آلاف الـ Frames بعناوين مصدر عشوائية حتى يمتلئ الجدول فيبدأ الـ Switch بعمل Flooding للحركة على كل الـ Ports فيراها المهاجم؛ ووصل **أجهزة غير مصرح بها** بـ Port في مكتب أو قاعة اجتماعات؛ ووصل **Switch صغير** يضاعف عدد الأجهزة خلف Port مخصص لجهاز واحد.

**ما يضبطه المسؤول:**

1. **الحد الأقصى (Maximum):** عدد عناوين MAC الآمنة المسموح بها على الـ Port؛ القيمة الافتراضية **1**. ويمكن تحديد حد لكل VLAN على Port فيه VLAN للصوت، مثل `maximum 1 vlan access` و`maximum 1 vlan voice`.
2. **طريقة تعلم العناوين الآمنة:**
   - **ثابتة (Static):** يكتبها المسؤول `switchport port-security mac-address <mac>`، وتُحفظ في الإعدادات.
   - **ديناميكية (Dynamic):** يتعلمها الـ Port حتى الحد الأقصى، وتُحفظ في جدول العناوين فقط وتضيع عند إعادة تشغيل الـ Switch أو إغلاق الـ Port.
   - **لاصقة (Sticky):** الأمر `switchport port-security mac-address sticky` يجعل الـ Port يتعلمها ديناميكياً ثم يكتبها أسطراً في `running-config`، فتبقى بعد إعادة التشغيل **إذا حُفظت الإعدادات**.
3. **الشيخوخة (Aging):** الأمر `switchport port-security aging time <minutes>` يحذف العناوين الآمنة الديناميكية بعد مدة، والنوع `absolute` (بعد المدة أياً كان النشاط) أو `inactivity` (بعد المدة دون حركة). مفيد في الـ Ports التي يتبدل عليها الأشخاص مثل قاعات الاجتماعات. القيمة الافتراضية 0، أي دون شيخوخة.
4. **وضع الانتهاك (Violation mode):** ماذا يحدث عندما يصل Frame من عنوان جديد بعد بلوغ الحد، أو عندما يظهر عنوان آمن مسجل على Port آمن آخر (عليه Port Security) في VLAN نفسها:

| الوضع | يُسقط الـ Frames المخالفة | رسالة سجل وSNMP | يزيد عداد الانتهاكات | حالة الـ Port |
|---|---|---|---|---|
| `protect` | نعم | لا | لا | يبقى يعمل |
| `restrict` | نعم | نعم | نعم | يبقى يعمل |
| `shutdown` (الافتراضي) | نعم | نعم | نعم | err-disabled بالسبب `psecure-violation` |

**شروط التفعيل:** الـ Port يجب أن يكون في وضع ثابت، أي `switchport mode access` (أو `trunk` على المنصات التي تدعم ذلك)؛ الـ Port في الوضع الديناميكي (`dynamic auto` أو `dynamic desirable`) يرفض الأمر. ولا تكتمل الميزة إلا بالأمر `switchport port-security` نفسه، فكتابة `maximum` و`violation` دونه لا تفعل شيئاً.

**الاستعادة من err-disabled:** يدوياً بـ `shutdown` ثم `no shutdown` بعد إزالة السبب، أو تلقائياً بـ `errdisable recovery cause psecure-violation` حيث يعيد الـ Switch الـ Port بعد مدة الاستعادة (`errdisable recovery interval`، وافتراضياً 300 ثانية).

```mermaid
flowchart TD
  F["إطار يصل إلى منفذ عليه Port Security"] --> K{"هل عنوان المصدر آمن على هذا المنفذ؟"}
  K -- "نعم" --> OK["يُمرر"]
  K -- "لا" --> C{"هل بلغ عدد العناوين الحد الأقصى؟"}
  C -- "لا" --> L["يُتعلم عنواناً آمناً: ديناميكي أو لاصق ثم يُمرر"]
  C -- "نعم" --> V{"وضع الانتهاك"}
  V -- "protect" --> P1["إسقاط بصمت"]
  V -- "restrict" --> P2["إسقاط مع سجل وعداد"]
  V -- "shutdown" --> P3["المنفذ err-disabled"]
```

#### مثال عملي

مكتب فيه هاتف IP وخلفه حاسوب على الـ Port `Gi1/0/12`: VLAN 10 للبيانات وVLAN 20 للصوت. نريد عنواناً واحداً في كل VLAN، يُحفظ لاصقاً، مع تسجيل المخالفات دون إيقاف الهاتف. وعلى الـ Ports في قاعة الاجتماعات `Gi1/0/30 - 33` نريد حاسوباً واحداً في كل مرة مع شيخوخة بعد 30 دقيقة دون نشاط.

```text
SW-ACC(config)# interface GigabitEthernet1/0/12
SW-ACC(config-if)# switchport mode access
SW-ACC(config-if)# switchport access vlan 10
SW-ACC(config-if)# switchport voice vlan 20
SW-ACC(config-if)# switchport port-security maximum 2
SW-ACC(config-if)# switchport port-security maximum 1 vlan access
SW-ACC(config-if)# switchport port-security maximum 1 vlan voice
SW-ACC(config-if)# switchport port-security mac-address sticky
SW-ACC(config-if)# switchport port-security violation restrict
SW-ACC(config-if)# switchport port-security
SW-ACC(config-if)# exit
SW-ACC(config)# interface range GigabitEthernet1/0/30 - 33
SW-ACC(config-if-range)# switchport mode access
SW-ACC(config-if-range)# switchport access vlan 10
SW-ACC(config-if-range)# switchport port-security aging time 30
SW-ACC(config-if-range)# switchport port-security aging type inactivity
SW-ACC(config-if-range)# switchport port-security
SW-ACC(config-if-range)# exit
SW-ACC(config)# errdisable recovery cause psecure-violation
```

الـ Ports في القاعة تبقى على الوضع الافتراضي `shutdown`. بعد تشغيل الهاتف والحاسوب يظهر التعلم اللاصق في الإعدادات الجارية (مخرجات تمثيلية):

```text
SW-ACC# show running-config interface GigabitEthernet1/0/12 | include sticky
 switchport port-security mac-address sticky
 switchport port-security mac-address sticky 0050.5600.1112 vlan access
 switchport port-security mac-address sticky 00a0.c900.2020 vlan voice
SW-ACC# show port-security
Secure Port  MaxSecureAddr  CurrentAddr  SecurityViolation  Security Action
                (Count)       (Count)          (Count)
---------------------------------------------------------------------------
   Gi1/0/12              2            2                  3         Restrict
   Gi1/0/30              1            1                  0         Shutdown
```

عداد الانتهاكات 3 على `Gi1/0/12` يعني أن جهازاً ثالثاً حاول الإرسال (ربما Switch صغير خلف الهاتف)، وبقي الـ Port يعمل لأن الوضع `restrict`، وظهرت في السجل رسائل `%PORT_SECURITY-2-PSECURE_VIOLATION` تذكر عنوان MAC المخالف. ولو حدث ذلك على Port في القاعة لظهرت أيضاً رسالة انتقال الـ Port إلى err-disabled، ثم يعود بعد مدة الاستعادة.

#### الأخطاء الشائعة

- **نسيان الأمر `switchport port-security` نفسه** بعد كتابة الحد والوضع، فلا تعمل الميزة.
- **ترك الـ Port ديناميكياً** فيُرفض أمر التفعيل.
- **حد أقصى 1 على Port يتصل به هاتف وحاسوب،** فيُعد الجهاز الثاني انتهاكاً.
- **الاعتماد على العناوين اللاصقة دون حفظ الإعدادات،** فتضيع بعد إعادة التشغيل ويتعلم الـ Port أي جهاز يُوصل أولاً.
- **نقل جهاز بعنوان آمن إلى Port آمن آخر في VLAN نفسها** بينما عنوانه ما زال مسجلاً على الـ Port القديم، فيُعد انتهاكاً على الـ Port الجديد.
- **استخدام `protect` في بيئة تحتاج تدقيقاً،** فلا يبقى أي أثر للمخالفات.

#### استكشاف الأعطال

1. **مستخدم بلا اتصال:** الأمر `show interfaces status err-disabled` يعرض الـ Ports المتوقفة وسببها `psecure-violation`.
2. **تفاصيل الـ Port:** الأمر `show port-security interface <if>` يعرض الحالة (`Secure-up` أو `Secure-shutdown`)، والوضع، والحد، وعدد العناوين، وآخر عنوان مصدر مع VLAN، وعداد الانتهاكات.
3. **العناوين المسجلة:** الأمر `show port-security address` يعرض كل عنوان آمن ونوعه ومنفذه والمدة المتبقية للشيخوخة؛ قارنه بالأجهزة الموصولة فعلاً.
4. **تغيير جهاز مشروع:** احذف العنوان القديم بـ `clear port-security sticky interface <if>` أو `clear port-security dynamic interface <if>`، وإن كان لاصقاً فتحقق بـ `show running-config interface <if>` أن سطره حُذف (واحذفه يدوياً بـ `no switchport port-security mac-address sticky <mac>` إن بقي)، ثم احفظ الإعدادات وأعد تشغيل الـ Port إن كان err-disabled.
5. **انتهاكات متكررة بلا سبب ظاهر:** ابحث عن Switch صغير أو Access Point أو VM بعنوان MAC إضافي خلف الـ Port.

#### نقاط مهمة للامتحان

- القيم الافتراضية عند التفعيل: حد أقصى 1، والوضع `shutdown`، ودون شيخوخة.
- الوضع `protect` يُسقط بصمت، و`restrict` يُسقط ويسجل ويزيد العداد، و`shutdown` يضع الـ Port في err-disabled.
- الخيار `sticky` يكتب العناوين المتعلمة في `running-config`، والديناميكية تضيع عند إعادة التشغيل.
- يتطلب Port ثابتاً (`switchport mode access` أو trunk على المنصات الداعمة)، والأمر `switchport port-security` لتفعيله.
- الاستعادة: `shutdown` ثم `no shutdown`، أو `errdisable recovery cause psecure-violation` (الفاصل الافتراضي 300 ثانية).

#### أسئلة مراجعة

1. أي وضع انتهاك تختار لـ Port يتصل به هاتف وحاسوب يجب ألا يتوقف أبداً، مع ضرورة معرفة المخالفات؟ ولماذا لا تختار `protect`؟
   <details><summary>الإجابة</summary>`restrict`، لأنه يسقط الـ Frames المخالفة ويسجل الحدث ويزيد العداد مع بقاء الـ Port يعمل. أما `protect` فيسقط بصمت ولا يترك أثراً للمخالفات.</details>
2. كتب مسؤول `switchport port-security maximum 2` و`switchport port-security violation restrict` على Port، ثم وصل ثلاثة أجهزة فعملت كلها. لماذا؟
   <details><summary>الإجابة</summary>لأنه لم يكتب الأمر `switchport port-security` الذي يفعل الميزة، فالأوامر الأخرى مخزنة بلا أثر. وقد يكون الـ Port أيضاً في وضع ديناميكي يمنع التفعيل.</details>
3. أُعيد تشغيل Switch بعد انقطاع الكهرباء، وصار الـ Port اللاصق يقبل جهازاً غير الجهاز الأصلي. ما الخطأ؟
   <details><summary>الإجابة</summary>العناوين اللاصقة كُتبت في `running-config` ولم تُحفظ إلى `startup-config`، فضاعت عند إعادة التشغيل وتعلم الـ Port أول جهاز اتصل به.</details>
4. يتوقف Port في قاعة اجتماعات كلما وصل موظف جديد حاسوبه بعد آخر. كيف تعالج ذلك مع إبقاء حد جهاز واحد؟
   <details><summary>الإجابة</summary>استخدام عناوين ديناميكية (لا لاصقة) مع `switchport port-security aging time` ونوع `inactivity`، فيُحذف عنوان الجهاز السابق بعد مدة دون نشاط ويتعلم الـ Port الجهاز الجديد، ويمكن إضافة `errdisable recovery` للاستعادة التلقائية.</details>
5. ما الهجوم الذي يمنعه الحد الأقصى لعناوين MAC، وما أثره لو نجح؟
   <details><summary>الإجابة</summary>هجوم الـ Flooding على جدول MAC (MAC flooding). لو نجح لامتلأ الجدول فيبدأ الـ Switch بعمل Flooding للـ Frames ذات الوجهة غير المعروفة على كل الـ Ports في الـ VLAN، فيرى المهاجم حركة الآخرين.</details>

#### اللابات وبنك الأسئلة

- [Lab 03-01: تعلم عناوين MAC وعدادات الـ Interfaces وPort Security](../../../ccna/03-ethernet-and-switching/labs/ccna-lab-03-01-mac-learning-port-security/README.md) — المستوى الأساسي.
- [Lab 14-01: أمان الطبقة الثانية وتقوية الأجهزة](../../../ccna/14-network-security-fundamentals/labs/ccna-lab-14-01-l2-security-device-hardening/README.md) — المستوى الأساسي.
- [Lab 14-06: نموذج تهديدات الفرع مع DHCP Snooping وDAI وPort Security](../../../ccna/14-network-security-fundamentals/labs/ccna-lab-14-06-branch-threat-model-vti-l2-security/README.md) — المستوى المتوسط.
- [Lab 03-03: الـ Ports المتوقفة ومعالجة الانتهاكات وتنقل عناوين MAC](../../../ccna/03-ethernet-and-switching/labs/ccna-lab-03-03-errdisable-mac-flapping/README.md) — المستوى المتقدم.
- [Lab 14-03: الاستجابة لحادثة في الطبقة الثانية](../../../ccna/14-network-security-fundamentals/labs/ccna-lab-14-03-l2-attack-incident-response/README.md) — المستوى المتقدم.
- [بنك أسئلة الموضوع 4.7.e في الإصدار 2.0](../../../questions/ccna-200-301-v2.0/4.7.e.yaml) (20 سؤالاً أصلياً، وتجده أيضاً في [محاكي الامتحان](../../../exam/index.html)). وللتدريب الإضافي على هذا الموضوع من الإصدار 1.1: تدرب بـ [بنك أسئلة 5.7 (أمان الطبقة الثانية)](../../../questions/ccna-200-301-v1.1/5.7.yaml).
- أقسام مرتبطة: [5.7 أمان الطبقة الثانية في كتاب الإصدار 1.1](../ccna-200-301-v1.1/05-security-fundamentals.md#topic-5.7) و[4.7.c التحكم بالعواصف في هذا الفصل](#topic-4.7.c).
- [وحدة CCNA 14: أساسيات أمان الشبكات](../../../ccna/14-network-security-fundamentals/README.md) و[وحدة CCNA 03: الإيثرنت والـ Switches](../../../ccna/03-ethernet-and-switching/README.md) للشرح الكامل بالإنجليزية.
