## الفصل 4 — خدمات الشبكة والأمان (Network Services and Security)

يجمع هذا الفصل الخدمات التي تجعل الشبكة قابلة للإدارة والاستخدام بأمان، ووزنه في المخطط 20%. يبدأ بحماية مستوى الإدارة نفسه: من يدخل إلى الجهاز وكيف يُتحقق من هويته محلياً أو عبر خادم AAA بـ TACACS+ وRADIUS (4.1)، وكيف تُنقل ملفات الإعدادات والصور بأمان عبر SFTP وSCP بدلاً من TFTP وFTP (4.2). ثم ينتقل إلى خدمتين يعتمد عليهما كل مستخدم: ترجمة العناوين NAT/PAT على موجهات IOS XE (4.3)، وسجلات DNS التي تجعل الوصول إلى الأجهزة والمواقع وخوادم البريد بالاسم ممكناً، مع طريقة تشخيص أعطالها (4.4).

النصف الثاني من الفصل أمني بالكامل: شبكات IPsec الافتراضية الخاصة بنوعيها وبروتوكولاتها ووضعي النقل والنفق (4.5)، وقوائم التحكم بالوصول في IPv4 بأنواعها القياسية والموسعة والمرقمة والمسماة (4.6)، ثم خمس ميزات لأمان الطبقة الثانية على سويتش الوصول: DHCP Snooping وDAI والتحكم بالعواصف (Storm control) وحارس إعلانات الراوتر في IPv6 (RA Guard) وأمان المنافذ (4.7.a إلى 4.7.e). لاحظ أن أفعال المخطط هنا عملية في الغالب (Configure وManage وDiagnose)، فالمطلوب أن تكتب الإعدادات وتقرأ مخرجات التحقق وتحدد سبب العطل، لا أن تحفظ التعريفات فقط. والموضوع الوحيد الوصفي هو 4.5.

<a id="topic-4.1"></a>
### 4.1 — إعداد أجهزة الشبكة بأسماء مستخدمين محلية وكعميل AAA عبر TACACS+ وRADIUS للإدارة (Configure network devices with local usernames and as an AAA client (TACACS+ and RADIUS) for management)

#### الشرح

هذا الموضوع يخص **الوصول الإداري (Management access)**: المهندس الذي يدخل إلى الراوتر أو السويتش عبر الكونسول أو SSH ليقرأ الحالة أو يغير الإعدادات. وفي الإصدار 2.0 دُمج فيه ما كان موزعاً في الإصدار 1.1 بين كلمات المرور المحلية ومفاهيم AAA، وأصبح الفعل **Configure**، فالمطلوب أن تكتب الإعدادات بنفسك في الحالتين: قاعدة مستخدمين محلية على الجهاز، وجهاز يعمل **عميلاً لخادم AAA** مركزي.

**أولاً: أسماء المستخدمين المحلية (Local usernames).** كلمة مرور مشتركة على خطوط VTY (`password` مع `login`) لا تعرف من دخل، ولا يمكن سحبها من شخص واحد. البديل حساب لكل مهندس بالأمر `username <name> privilege <0-15> secret <password>`، ثم إلزام الخطوط باستخدام هذه القاعدة بالأمر `login local`. نقاط يجب ضبطها:

- **نوع التخزين:** `secret` يخزن الكلمة بدالة تجزئة (Hash). في إصدارات IOS XE الحديثة تستطيع اختيار الخوارزمية بـ `algorithm-type scrypt` (النوع 9) أو `sha256` (النوع 8)، وهما أقوى من MD5 القديم (النوع 5). أما `username ... password` فيخزن الكلمة نصاً واضحاً أو بالنوع 7 إذا فُعل `service password-encryption`، والنوع 7 تشويش يمكن عكسه بسهولة وليس تشفيراً حقيقياً.
- **مستوى الامتياز (Privilege level):** من 0 إلى 15. المستوى 1 هو وضع المستخدم `>`، والمستوى 15 هو الوضع المميز `#`. الحساب الذي ليس له مستوى صريح يدخل بالمستوى 1، ثم يحتاج إلى `enable secret` ليرتقي.
- **حماية الخطوط:** `transport input ssh` على `line vty 0 15` يمنع Telnet، و`exec-timeout` ينهي الجلسات الخاملة، و`login block-for` يوقف محاولات الدخول مؤقتاً بعد عدد من الإخفاقات، و`security passwords min-length` يفرض طولاً أدنى لكلمات المرور الجديدة.

**ثانياً: الجهاز كعميل AAA.** عندما يكبر عدد الأجهزة يصبح إنشاء حساب على كل جهاز وحذفه عند مغادرة موظف أمراً غير عملي. الحل أن تُحفظ الهويات في **خادم AAA** (مثل Cisco ISE أو خادم RADIUS/TACACS+ آخر)، ويكون الجهاز **عميلاً (AAA client)** يرسل إليه بيانات الدخول ويطبق قراره. ويُسمى الجهاز في مصطلحات الخادم Network Access Device أو Network Device. خطوات الإعداد المنطقية دائماً:

1. إنشاء حساب محلي احتياطي بالمستوى 15 **قبل** أي شيء آخر.
2. `aaa new-model` لتفعيل إطار AAA. بعد هذا الأمر يتوقف `login local` و`password` على الخطوط عن العمل، وتحكم قوائم الطرق (Method lists) عملية الدخول. وإذا لم توجد قائمة `default` يطبق IOS المصادقة المحلية على الخطوط غير الكونسول.
3. تعريف الخادم: `tacacs server <name>` أو `radius server <name>`، وتحته `address ipv4` والمفتاح المشترك `key` الذي يجب أن يطابق ما سُجل للجهاز في الخادم.
4. تجميع الخوادم في مجموعة `aaa group server tacacs+|radius <group>`.
5. كتابة قوائم الطرق: `aaa authentication login`، و`aaa authorization exec` (ليعطي الخادم مستوى الامتياز مباشرة)، و`aaa accounting`.
6. ربط القوائم بالخطوط إن كانت مسماة (`login authentication <list>`)، وتحديد واجهة المصدر بـ `ip tacacs source-interface` أو `ip radius source-interface` حتى يصل الطلب بالعنوان المسجل في الخادم.

**قائمة الطرق تعمل بالترتيب:** في `group TAC-GRP local` يُسأل الخادم أولاً، ولا يُنتقل إلى `local` إلا إذا **لم يرد أي خادم** (خطأ أو مهلة). أما إذا رد الخادم بالرفض (FAIL) فالدخول مرفوض نهائياً.

**المقارنة التي يركز عليها الامتحان:**

| المعيار | TACACS+ | RADIUS |
|---|---|---|
| النقل والمنفذ | TCP 49 | UDP 1812 للمصادقة و1813 للمحاسبة (وقديماً 1645 و1646) |
| ما يُشفر | جسم الرسالة كاملاً | حقل كلمة المرور فقط |
| فصل AAA | يفصل المصادقة والتفويض والمحاسبة | يجمع المصادقة والتفويض في رد واحد |
| تفويض كل أمر | مدعوم (`aaa authorization commands`) | غير متاح عملياً |
| الاستخدام الأشهر | إدارة الأجهزة (Device administration) | وصول المستخدمين إلى الشبكة (802.1X والوايرلس وVPN)، ويمكن استخدامه للإدارة أيضاً |
| المعيار | من Cisco، ووُثق في RFC 8907 | معيار مفتوح (RFC 2865 و2866) |

مع RADIUS للإدارة يعيد الخادم مستوى الامتياز في سمة خاصة بـ Cisco (`shell:priv-lvl=15` ضمن `cisco-av-pair`)، ولذلك تحتاج `aaa authorization exec` حتى يُطبق.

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

راوتر IOS XE اسمه R1، وواجهة الإدارة `Loopback0` بالعنوان `10.0.99.1`. المطلوب: TACACS+ للمهندسين مع RADIUS خادماً ثانياً لمجموعة أخرى من الأجهزة، والكونسول يعمل محلياً دائماً حتى لو تعطلت الخوادم.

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

عرّفنا `RAD1` هنا لترى صيغة RADIUS، ولو أردنا استخدامه لأنشأنا له `aaa group server radius RAD-GRP` وأشرنا إليه في قائمة طرق. التحقق (مخرجات تمثيلية ومختصرة):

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

عداد `reject 1` يعني أن الخادم رد ورفض محاولة واحدة، أي أن الاتصال بالخادم سليم والمشكلة في بيانات المستخدم.

#### الأخطاء الشائعة

- **تفعيل `aaa new-model` من جلسة SSH قبل إنشاء حساب محلي:** تطلب خطوط VTY فوراً اسم مستخدم من القاعدة المحلية الفارغة، فتُغلق على نفسك.
- **وضع `local` قبل الخادم في القائمة:** عندها لا يُسأل الخادم أبداً لمن له حساب محلي، وتفقد السجل المركزي.
- **الظن أن رفض الخادم يؤدي إلى تجربة الحساب المحلي.** الانتقال يحدث عند عدم الرد فقط.
- **مفتاح مشترك مختلف بين الجهاز والخادم:** مع TACACS+ يظهر خطأ أو مهلة، ومع RADIUS يتجاهل الخادم الطلب غالباً لأن توقيعه غير صحيح.
- **واجهة مصدر غير مسجلة في الخادم:** الطلب يخرج من واجهة أخرى بعنوان لا يعرفه الخادم فيُهمل.
- **نسيان `aaa authorization exec`:** يدخل المهندس بنجاح لكن إلى `R1>` بالمستوى 1 لا إلى `R1#`.

#### استكشاف الأعطال

1. `show aaa servers` يوضح حالة كل خادم (UP أو DEAD) وعدادات الطلبات والقبول والرفض والمهلات. مهلات متزايدة دون ردود تعني مشكلة وصول أو منفذ أو مفتاح.
2. `test aaa group TAC-GRP netadmin CHANGE_ME_LAB_ONLY legacy` (الصيغة حسب الإصدار) يختبر الخادم دون الخروج من الجلسة الحالية.
3. `debug aaa authentication` و`debug tacacs` أو `debug radius` في بيئة الاختبار تعرض الطريقة التي جُربت والانتقال إلى `local`.
4. `ping 10.0.100.21 source Loopback0` يتحقق من المسار من واجهة المصدر نفسها.
5. إذا دخل المستخدم لكنه في المستوى الخطأ فالمشكلة في التفويض أو في السمة التي يعيدها الخادم، لا في المصادقة.

#### نقاط مهمة للامتحان

- `login local` يستخدم قاعدة المستخدمين المحلية قبل AAA، وبعد `aaa new-model` تحل محله قوائم الطرق.
- TACACS+ على TCP 49 ويشفر الرسالة كاملة ويفصل الوظائف الثلاث ويدعم تفويض الأوامر؛ RADIUS على UDP 1812/1813 ويشفر كلمة المرور فقط.
- في قائمة الطرق يُنتقل إلى الطريقة التالية عند عدم الرد (ERROR) فقط، لا عند الرفض (FAIL).
- `secret` يخزن تجزئة، والنوع 7 الناتج عن `service password-encryption` قابل للعكس.
- المستوى 15 هو الوضع المميز، والمستوى 1 وضع المستخدم، و`aaa authorization exec` يجعل الخادم يحدد المستوى عند الدخول.

#### أسئلة مراجعة

1. مهندس أضاف `aaa new-model` على سويتش عن بعد عبر SSH ثم انقطعت جلسته ولم يستطع الدخول مجدداً. ما السبب الأرجح وما الوقاية؟
   <details><summary>الإجابة</summary>بعد `aaa new-model` ودون قائمة طرق تطلب خطوط VTY المصادقة من القاعدة المحلية، ولم يكن فيها حساب. الوقاية: إنشاء `username ... privilege 15 secret ...` أولاً، ثم كتابة قوائم الطرق، ثم اختبار الدخول من جلسة ثانية قبل إغلاق الأولى.</details>
2. القائمة `aaa authentication login default group TAC-GRP local`، والخادم يعمل لكنه لا يعرف المستخدم `backup` الموجود محلياً فقط. هل يدخل `backup`؟
   <details><summary>الإجابة</summary>لا، لأن الخادم رد بالرفض، والرفض ينهي المحاولة. الحساب المحلي يُستخدم فقط إذا لم يرد أي خادم في المجموعة.</details>
3. فريق الأمن يريد تسجيل كل أمر يكتبه المهندسون والسماح لبعضهم بأوامر `show` فقط. أي بروتوكول تختار ولماذا؟
   <details><summary>الإجابة</summary>TACACS+، لأنه يفصل التفويض عن المصادقة ويدعم تفويض كل أمر ومحاسبة الأوامر، ويشفر الرسالة كاملة فلا تظهر الأوامر واضحة على الشبكة.</details>
4. يدخل المهندسون عبر RADIUS بنجاح لكنهم يصلون إلى `R1>` رغم أن الخادم مضبوط لإعطائهم المستوى 15. ما الإعداد الناقص على الراوتر؟
   <details><summary>الإجابة</summary>`aaa authorization exec default group <RADIUS-group> local` أو ما يعادلها، لأن الراوتر لا يطبق سمة `priv-lvl` التي يعيدها الخادم إلا إذا طلب تفويض exec.</details>
5. يظهر في `show aaa servers` أن عدد الطلبات يزيد والمهلات تزيد معه، وعدد القبول والرفض صفر. اذكر سببين محتملين.
   <details><summary>الإجابة</summary>الخادم لا يصل إليه الطلب أو لا يرد: مسار غير موجود أو جدار ناري يمنع TCP 49 أو UDP 1812، أو أن الطلب يخرج من واجهة مصدر غير مسجلة في الخادم، أو أن المفتاح المشترك مختلف فيتجاهل الخادم الطلب.</details>

#### اللابات وبنك الأسئلة

- [لاب 01-01: شبكة مكتب صغير مع التحقق بـ CDP وLLDP](../../../ccna/01-network-fundamentals/labs/ccna-lab-01-01-small-office-network/README.md) — المستوى الأساسي.
- [لاب 20-01: الإعداد الأولي للراوتر والتقوية وSSH](../../../ccna/20-router-fundamentals/labs/ccna-lab-20-01-initial-router-setup/README.md) — المستوى الأساسي.
- [لاب 14-01: أمان الطبقة الثانية وتقوية الأجهزة](../../../ccna/14-network-security-fundamentals/labs/ccna-lab-14-01-l2-security-device-hardening/README.md) — المستوى الأساسي.
- [لاب 14-02: AAA مركزي مع RADIUS واحتياط محلي و802.1X](../../../ccna/14-network-security-fundamentals/labs/ccna-lab-14-02-aaa-radius-8021x/README.md) — المستوى المتوسط.
- [لاب 14-07: سياسة كلمات المرور وTACACS+ مقابل RADIUS مع تفويض الأوامر](../../../ccna/14-network-security-fundamentals/labs/ccna-lab-14-07-password-policy-aaa-tacacs-radius/README.md) — المستوى المتقدم.
- [لاب 15-03: استعادة مستوى الإدارة بعد انقطاعه](../../../ccna/15-device-management/labs/ccna-lab-15-03-mgmt-plane-outage-recovery/README.md) — المستوى المتقدم.
- لا يوجد بعد بنك أسئلة خاص بالإصدار 2.0 لهذا الموضوع؛ تدرب بـ [بنك أسئلة 5.3](../../../questions/ccna-200-301-v1.1/5.3.yaml) و[بنك أسئلة 5.8](../../../questions/ccna-200-301-v1.1/5.8.yaml) من الإصدار 1.1.
- أقسام مرتبطة: [5.3 كلمات المرور المحلية](../ccna-200-301-v1.1/05-security-fundamentals.md#topic-5.3) و[5.8 مفاهيم AAA](../ccna-200-301-v1.1/05-security-fundamentals.md#topic-5.8) و[4.8 SSH](../ccna-200-301-v1.1/04-ip-services.md#topic-4.8) في كتاب الإصدار 1.1، و[3.1 استكشاف أعطال AAA](../enarsi-300-410-v1.1/03-infrastructure-security.md#topic-3.1) في كتاب ENARSI.
- [وحدة CCNA 14: أساسيات أمان الشبكات](../../../ccna/14-network-security-fundamentals/README.md) للشرح الكامل بالإنجليزية.

<a id="topic-4.2"></a>
### 4.2 — إدارة ملفات الإعدادات والبرمجيات بعمليات نقل آمنة عبر SFTP وSCP (Manage device configuration and software files using secure file transfer operations with SFTP/SCP)

#### الشرح

كل جهاز شبكة يحمل نوعين من الملفات المهمة: **ملفات الإعدادات (Configuration files)**، أي `running-config` في الذاكرة و`startup-config` المحفوظة، و**ملفات البرمجيات (Software files)**، أي صورة نظام التشغيل (Image) وملفات الحزم على `bootflash:` أو `flash:`. إدارتها تعني ثلاث عمليات متكررة: أخذ نسخة احتياطية من الإعدادات خارج الجهاز، واسترجاعها عند الحاجة، ونقل صورة جديدة إلى الجهاز للترقية. في الإصدار 1.1 كان المطلوب وصف TFTP وFTP، أما الإصدار 2.0 فيطلب **إدارة** هذه الملفات بنقل **آمن**، أي بـ SCP وSFTP.

**لماذا لا يكفي TFTP وFTP؟** بروتوكول TFTP يعمل على UDP 69 دون أي مصادقة أو تشفير، فأي جهاز على المسار يرى ملف الإعدادات كاملاً بما فيه المفاتيح المشتركة وأسماء المستخدمين، وأي شخص يعرف اسم الملف يستطيع رفع ملف مكانه. وFTP يعمل على TCP 21 للتحكم و20 (أو منفذ متغير) للبيانات، ويطلب اسماً وكلمة مرور لكنه يرسلهما نصاً واضحاً. ملف الإعدادات أخطر ملف في الشبكة، فنقله دون تشفير خطأ أمني.

**SCP وSFTP يعملان فوق SSH** على TCP 22، فيرثان منه ثلاث خصائص: التشفير (Confidentiality)، وسلامة البيانات (Integrity) لأن كل رسالة محمية بكود تحقق، والمصادقة (Authentication) للمستخدم بكلمة مرور أو مفتاح، وللخادم بمفتاح المضيف (Host key).

| المعيار | TFTP | FTP | SCP | SFTP |
|---|---|---|---|---|
| النقل والمنفذ | UDP 69 | TCP 21 (و20 للبيانات في الوضع النشط) | TCP 22 عبر SSH | TCP 22 عبر SSH |
| المصادقة | لا توجد | اسم وكلمة مرور بنص واضح | مستخدم SSH | مستخدم SSH |
| التشفير | لا | لا (إلا مع FTPS) | نعم | نعم |
| الإمكانات | نسخ ملف فقط | نسخ وسرد ملفات وأوامر | نسخ ملف فقط، بسيط وسريع | نظام ملفات كامل: سرد وحذف وإعادة تسمية واستكمال نقل |

**الفرق بين SCP وSFTP:** SCP بروتوكول قديم بسيط وظيفته نسخ ملف في اتجاه واحد عبر قناة SSH. وSFTP **نظام فرعي (Subsystem)** من SSH يتيح عمليات ملفات كاملة. من جهة الامتحان كلاهما آمن، والمهم أن تعرف متى يكون الجهاز **عميلاً** ومتى يكون **خادماً**:

- **الجهاز عميل (Client):** يكتب المهندس على الراوتر `copy` ومصدر أو وجهة بصيغة `scp://user@server/path` أو `sftp://user@server/path`، والخادم جهاز Linux أو Windows يشغل خادم SSH. هذا الأسلوب لا يحتاج إلى إعداد خاص على الراوتر غير الوصول إلى الخادم، ويُسأل المهندس عن كلمة المرور إن لم تُكتب.
- **الجهاز خادم (Server):** يسحب المهندس الملفات من حاسوبه بأمر `scp`. يحتاج الراوتر هنا إلى خادم SSH يعمل (اسم مضيف واسم نطاق ومفتاح RSA و`ip ssh version 2`)، وإلى `aaa new-model` مع `aaa authentication login` و`aaa authorization exec`، لأن خادم SCP في IOS يتطلب أن يحصل المستخدم على المستوى 15 مباشرة عبر التفويض، ثم الأمر `ip scp server enable`. أما خادم SFTP على الجهاز نفسه فيختلف دعمه وطريقة تفعيله حسب المنصة والإصدار، فراجع وثائق إصدارك قبل الاعتماد عليه.

**إدارة الملفات على الجهاز:** `dir bootflash:` يعرض الملفات والمساحة الحرة، و`show file systems` يعرض أنظمة الملفات المتاحة (`bootflash:` و`nvram:` و`system:` وغيرها). بعد نقل صورة جديدة تحقق من سلامتها بمقارنة بصمتها بما نشرته Cisco: `verify /md5 bootflash:<file>` (وتدعم إصدارات أحدث خوارزميات SHA أقوى). وعلى IOS XE توجد طريقتان للإقلاع: **وضع الحزمة الواحدة (Bundle mode)** حيث يشير `boot system` إلى ملف `.bin`، و**وضع التثبيت (Install mode)** في سويتشات Catalyst 9000 حيث تُستخدم أوامر `install add file ... activate commit`. والقاعدة الذهبية قبل أي ترقية: نسخة احتياطية من الإعدادات خارج الجهاز، ومساحة كافية، وبصمة صحيحة، وخطة رجوع.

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

**1. نسخ احتياطي للإعدادات من R1 إلى خادم Linux عبر SCP** (R1 عميل):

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

**3. R1 خادم SCP** يسحب منه المهندس الإعدادات من حاسوبه:

```text
R1(config)# ip domain name corp.example.com
R1(config)# crypto key generate rsa modulus 2048
R1(config)# ip ssh version 2
R1(config)# aaa new-model
R1(config)# aaa authentication login default local
R1(config)# aaa authorization exec default local
R1(config)# ip scp server enable
```

ومن حاسوب Linux: `scp -O netadmin@10.0.99.1:running-config ./R1.cfg`. الخيار `-O` يفرض بروتوكول SCP القديم، لأن إصدارات OpenSSH الحديثة (9.0 وما بعدها) تجعل الأمر `scp` يستخدم SFTP داخلياً افتراضياً، وهذا يفشل مع جهاز لا يقدم إلا خادم SCP.

#### الأخطاء الشائعة

- **استخدام TFTP لأنه «أسهل»** في شبكة إنتاج، فيمر ملف الإعدادات بكل ما فيه دون تشفير.
- **نسيان `ip scp server enable`** أو نسيان `aaa authorization exec`، فيُرفض النسخ رغم نجاح دخول SSH.
- **حساب بمستوى امتياز أقل من 15** يحاول الكتابة إلى `bootflash:` أو قراءة `running-config`.
- **عدم التحقق من المساحة الحرة** قبل نقل صورة، فيفشل النقل في منتصفه أو يُحذف ملف ضروري على عجل.
- **تجاهل التحقق من البصمة** ثم الإقلاع بصورة تالفة أو معدلة.
- **مسارات خاطئة على الخادم:** المسار في `scp://` نسبي إلى مجلد المستخدم المنزلي غالباً، فإذا لم يوجد المجلد `backups` يفشل الحفظ.

#### استكشاف الأعطال

1. **فشل الاتصال من البداية:** تحقق من الوصول إلى TCP 22 (قوائم ACL وجدران نارية)، ومن أن خدمة SSH تعمل على الخادم. على الراوتر يعرض `show ip ssh` الإصدار والحالة عندما يكون خادماً.
2. **فشل تبادل المفاتيح أو الخوارزميات:** عملاء SSH الحديثون عطلوا خوارزميات قديمة مثل توقيعات `ssh-rsa` المبنية على SHA-1، فقد يفشل الاتصال مع إصدار IOS قديم. الحل الصحيح ترقية الجهاز أو ضبط الخوارزميات المدعومة، لا إضعاف العميل بشكل دائم.
3. **نجح الدخول وفشل النسخ:** راجع مستوى الامتياز و`aaa authorization exec` و`ip scp server enable`، واستخدم `debug ip scp` في بيئة الاختبار.
4. **النقل يتوقف:** `dir bootflash:` للمساحة، و`show logging` لرسائل الأخطاء، وجرب SFTP بدل SCP على الروابط غير المستقرة لأنه يدعم الاستكمال في كثير من العملاء.
5. **بعد الاسترجاع لم تعمل الإعدادات كما يجب:** النسخ إلى `running-config` يدمج الأسطر ولا يستبدل الإعدادات، فاستخدم `configure replace` إذا أردت استبدالاً كاملاً.

#### نقاط مهمة للامتحان

- SCP وSFTP يعملان فوق SSH على TCP 22 ويوفران التشفير والسلامة والمصادقة؛ TFTP على UDP 69 بلا مصادقة، وFTP على TCP 21 بكلمات مرور واضحة.
- الراوتر عميلاً: `copy <source> scp://user@host/path` أو `copy sftp://user@host/path bootflash:`.
- الراوتر خادم SCP يحتاج: SSH مفعلاً، و`aaa new-model` مع مصادقة وتفويض exec، ومستخدماً بالمستوى 15، و`ip scp server enable`.
- SFTP يقدم عمليات ملفات كاملة (سرد وحذف واستكمال)، وSCP نسخ فقط.
- تحقق من الصورة بـ `verify /md5` ومن المساحة بـ `dir` قبل تغيير `boot system`.

#### أسئلة مراجعة

1. تدقيق أمني وجد أن النسخ الاحتياطي الليلي للإعدادات يتم عبر TFTP. ما الخطر، وما البديل الذي لا يتطلب إعداداً خاصاً على الراوترات؟
   <details><summary>الإجابة</summary>الخطر أن الملف يمر دون تشفير ودون مصادقة فيمكن قراءته أو استبداله. البديل أن يكون الراوتر عميلاً يرسل الملف بـ `copy running-config scp://...` أو `sftp://` إلى خادم SSH، فلا يحتاج الراوتر إلى خادم SCP مفعّل.</details>
2. مهندس يدخل إلى R1 عبر SSH بنجاح، لكن الأمر `scp netadmin@R1:running-config .` من حاسوبه يفشل. اذكر ثلاثة أسباب محتملة على R1.
   <details><summary>الإجابة</summary>عدم تفعيل `ip scp server enable`، أو غياب `aaa new-model` مع `aaa authorization exec`، أو أن المستخدم لا يحصل على المستوى 15 مباشرة. ومن جهة العميل قد يحتاج OpenSSH الحديث إلى `-O`.</details>
3. ما الميزة التي يقدمها SFTP ولا يقدمها SCP؟
   <details><summary>الإجابة</summary>SFTP نظام ملفات كامل فوق SSH: سرد المجلدات وحذف الملفات وإعادة تسميتها واستكمال النقل المنقطع في العملاء الداعمين، أما SCP فينسخ الملف فقط.</details>
4. نُقلت صورة جديدة إلى `bootflash:` عبر SCP بنجاح. ما الخطوتان قبل تعديل `boot system` وإعادة التشغيل؟
   <details><summary>الإجابة</summary>التحقق من سلامة الملف بـ `verify /md5` ومقارنة البصمة بالقيمة المنشورة، وأخذ نسخة احتياطية من الإعدادات خارج الجهاز مع حفظها (`copy running-config startup-config`) وخطة رجوع إلى الصورة القديمة.</details>
5. لماذا يُعد استرجاع الإعدادات بالأمر `copy scp://... running-config` غير كافٍ أحياناً؟
   <details><summary>الإجابة</summary>لأن النسخ إلى `running-config` يدمج الأسطر المنسوخة مع الإعدادات الحالية ولا يحذف ما ليس في الملف، فتبقى أسطر قديمة. للاستبدال الكامل يُستخدم `configure replace`.</details>

#### اللابات وبنك الأسئلة

- [لاب 15-01: خط أساس مستوى الإدارة مع النسخ الاحتياطي](../../../ccna/15-device-management/labs/ccna-lab-15-01-syslog-snmpv3-backup/README.md) — المستوى الأساسي.
- [لاب 15-02: أرشيف الإعدادات ودورة حياة الصورة](../../../ccna/15-device-management/labs/ccna-lab-15-02-config-archive-image-lifecycle/README.md) — المستوى المتوسط.
- [لاب 20-02: النسخ الاحتياطي والاسترجاع عبر TFTP وSCP والرجوع](../../../ccna/20-router-fundamentals/labs/ccna-lab-20-02-config-backup-restore-rollback/README.md) — المستوى المتوسط.
- [لاب 15-05: مقارنة TFTP وFTP وSCP بالالتقاط والسلامة](../../../ccna/15-device-management/labs/ccna-lab-15-05-tftp-ftp-transfer-analysis/README.md) — المستوى المتقدم.
- لا يوجد بعد بنك أسئلة خاص بالإصدار 2.0 لهذا الموضوع؛ تدرب بـ [بنك أسئلة 4.9 (TFTP/FTP)](../../../questions/ccna-200-301-v1.1/4.9.yaml) و[بنك أسئلة 4.8 (SSH)](../../../questions/ccna-200-301-v1.1/4.8.yaml) من الإصدار 1.1.
- أقسام مرتبطة: [4.9 TFTP وFTP](../ccna-200-301-v1.1/04-ip-services.md#topic-4.9) و[4.8 SSH](../ccna-200-301-v1.1/04-ip-services.md#topic-4.8) في كتاب الإصدار 1.1، و[4.1.b بروتوكولات الإدارة وSCP](../enarsi-300-410-v1.1/04-infrastructure-services.md#topic-4.1.b) في كتاب ENARSI.
- [وحدة CCNA 15: إدارة الأجهزة](../../../ccna/15-device-management/README.md) للشرح الكامل بالإنجليزية.

<a id="topic-4.3"></a>
### 4.3 — إعداد NAT وPAT على موجهات IOS XE (Configure NAT/PAT on IOS XE routers)

#### الشرح

**ترجمة عناوين الشبكة (Network Address Translation, NAT)** تغير عنوان IP في رأس الحزمة أثناء مرورها بالراوتر. السبب الأساسي أن عناوين RFC 1918 الخاصة (`10.0.0.0/8` و`172.16.0.0/12` و`192.168.0.0/16`) لا تُوجه على الإنترنت، وأن عناوين IPv4 العامة قليلة، فتُترجم عناوين الأجهزة الداخلية إلى عنوان عام واحد أو أكثر عند الخروج. ويذكر المخطط **IOS XE** تحديداً لأنه نظام الموجهات الحالية (Catalyst 8000 وISR 4000 والموجه الافتراضي Catalyst 8000V). صيغة أوامر NAT فيه هي صيغة IOS التقليدية نفسها، والفرق العملي الذي ستلاحظه أسماء الواجهات (`GigabitEthernet1` على الموجه الافتراضي، و`GigabitEthernet0/0/0` على كثير من الموجهات المادية)، وأن الترجمة تُنفذ في مستوى البيانات بالعتاد أو بالمعالج المخصص للحزم في كثير من المنصات.

**المصطلحات الأربعة** تُقرأ من منظور الراوتر: «Inside/Outside» تعني لمن ينتمي الجهاز، و«Local/Global» تعني من أي جهة نرى العنوان.

| المصطلح | معناه | مثال في هذا القسم |
|---|---|---|
| Inside local | عنوان الجهاز الداخلي كما يراه الداخل (الحقيقي غالباً خاص) | `10.1.10.11` |
| Inside global | عنوان الجهاز الداخلي كما يراه الخارج بعد الترجمة | `203.0.113.2` |
| Outside local | عنوان الجهاز الخارجي كما يراه الداخل | `198.51.100.80` |
| Outside global | عنوان الجهاز الخارجي الحقيقي على الإنترنت | `198.51.100.80` |

في الحالات العادية لا نترجم العناوين الخارجية، فيتساوى Outside local وOutside global.

**أنواع الترجمة:**

- **NAT الثابت (Static NAT):** ربط دائم واحد إلى واحد بين عنوان داخلي وعنوان عام، بالأمر `ip nat inside source static <local> <global>`. يُستخدم لخادم يجب أن يصل إليه الخارج، ويعمل في الاتجاهين.
- **ترجمة المنافذ الثابتة (Static PAT أو Port forwarding):** ربط منفذ محدد على العنوان العام بمنفذ على جهاز داخلي: `ip nat inside source static tcp <local> <port> <global> <port>`. مفيد عندما لا تملك إلا عنواناً عاماً واحداً.
- **NAT الديناميكي (Dynamic NAT):** مجمّع عناوين عامة `ip nat pool` تُعطى منه العناوين للأجهزة الداخلية واحداً لكل جهاز ما دامت الترجمة نشطة. إذا نفد المجمّع تُرفض الاتصالات الجديدة.
- **PAT أو التحميل الزائد (Overload):** عدة أجهزة داخلية تشترك في عنوان عام واحد، ويميز الراوتر بين جلساتها برقم المنفذ (أو معرف ICMP). يُكتب بإضافة `overload` إلى الأمر، إما مع `interface <outside-if>` لاستخدام عنوان الواجهة الخارجية (الحالة الأشهر، وتناسب العنوان المأخوذ من DHCP)، أو مع `pool`. والراوتر يحاول أولاً الإبقاء على منفذ المصدر الأصلي، ولا يغيره إلا عند التعارض.

**خطوات الإعداد الثلاث في كل الأنواع:**

1. تحديد الواجهات: `ip nat inside` على واجهات الشبكة الداخلية، و`ip nat outside` على الواجهة نحو الإنترنت.
2. تحديد ما يُترجم: قائمة ACL قياسية تطابق العناوين الداخلية للترجمة الديناميكية، أو العناوين مباشرة في الترجمة الثابتة.
3. أمر الربط `ip nat inside source ...` الذي يجمع القائمة مع المجمّع أو الواجهة.

**ترتيب العمليات:** في الحركة من الداخل إلى الخارج يُنفذ التوجيه **ثم** الترجمة، أي أن الراوتر يقرر الواجهة الخارجة بالعنوان الأصلي أولاً. وفي الحركة من الخارج إلى الداخل تُنفذ الترجمة **ثم** التوجيه، فيبحث عن الوجهة بالعنوان الداخلي بعد عكس الترجمة. لذلك تُكتب قوائم ACL على الواجهة الخارجة الداخلة (`in`) بالعناوين العامة.

```mermaid
flowchart LR
  PC["PC1 10.1.10.11"] --> G2["Gi2 ip nat inside"]
  G2 --> R{{"R-EDGE: توجيه ثم ترجمة"}}
  R --> G1["Gi1 ip nat outside 203.0.113.2"]
  G1 --> NET["الإنترنت 198.51.100.80"]
  SRV["خادم الويب 10.1.50.10"] -. "NAT ثابت إلى 203.0.113.3" .-> R
```

#### مثال عملي

موجه حافة IOS XE اسمه R-EDGE. حصلنا من مزود الخدمة على الشبكة `203.0.113.0/29`: البوابة `.1`، والواجهة الخارجية `.2`، وخادم الويب يُنشر بالعنوان `.3`. المستخدمون في `10.1.10.0/24` و`10.1.20.0/24`، والخوادم في `10.1.50.0/24`.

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

السطر الأخير ينشر خادم SSH الداخلي `10.1.50.20` على المنفذ 2222 من عنوان الواجهة الخارجية. التحقق (مخرجات تمثيلية):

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

**حساب سعة PAT:** عنوان عام واحد يقدم نظرياً قرابة 64,512 منفذاً لكل بروتوكول إذا استُخدمت المنافذ من 1024 إلى 65535، لكن العدد الفعلي يعتمد على المنصة وعلى مدد بقاء الترجمات، ولذلك يُستخدم مجمّع عناوين مع `overload` في الشبكات الكبيرة.

#### الأخطاء الشائعة

- **عكس `ip nat inside` و`ip nat outside`،** أو نسيان أحدهما، فلا تُنشأ أي ترجمة.
- **قائمة ACL لا تطابق الشبكة الداخلية** بسبب قناع عكسي خاطئ أو شبكة ناقصة، فيخرج جزء من المستخدمين ولا يخرج الباقي.
- **نسيان `overload`** مع مجمّع صغير، فيعمل أول عدد من الأجهزة بقدر عناوين المجمّع ويفشل الباقي.
- **مجمّع عناوين لا يوجهه المزود إلى الراوتر،** فتخرج الحزم وتضيع الردود.
- **كتابة قاعدة ACL على الواجهة الخارجية بالعنوان الداخلي** بدل العنوان العام، متجاهلاً ترتيب العمليات.
- **ترجمة ثابتة لعنوان مستخدم أصلاً** على الواجهة أو في مجمّع آخر، فيحدث تعارض.

#### استكشاف الأعطال

1. `show ip nat translations` : هل أُنشئت ترجمة للجهاز؟ إذا لم تظهر فالمشكلة في الواجهات أو القائمة أو أمر الربط.
2. `show ip nat statistics` : يعرض الواجهات الداخلية والخارجية كما يراها الراوتر، وعداد `Misses` وحالة المجمّع؛ ازدياد الإخفاقات مع مجمّع ممتلئ يعني نفاد العناوين.
3. `show ip access-lists NAT-USERS` : هل تزيد عدادات التطابق عند الاختبار؟
4. تحقق من المسار الافتراضي ومن أن الردود تعود إلى العنوان العام نفسه.
5. `clear ip nat translation *` يمسح الترجمات الديناميكية بعد تعديل الإعدادات، ولا يمسح الثابتة.
6. أوامر `debug` الخاصة بـ NAT تختلف بين IOS التقليدي وIOS XE حسب المنصة والإصدار، فاستخدم أوامر `show` أولاً، واحذر من التصحيح المكثف على موجه إنتاج.

#### نقاط مهمة للامتحان

- Inside local هو العنوان الخاص الحقيقي، وInside global هو العنوان العام الذي يمثله في الخارج.
- PAT = `overload`، ومع `interface` يستخدم عنوان الواجهة الخارجية.
- الثابت `static` واحد إلى واحد ويعمل في الاتجاهين، والديناميكي من مجمّع `ip nat pool ... netmask` أو `prefix-length`.
- من الداخل إلى الخارج: توجيه ثم ترجمة؛ ومن الخارج إلى الداخل: ترجمة ثم توجيه.
- صيغة NAT على IOS XE هي صيغة IOS نفسها؛ تحقق بـ `show ip nat translations` و`show ip nat statistics`.

#### أسئلة مراجعة

1. أي مصطلح يصف العنوان `203.0.113.3` في المثال، وأيها يصف `10.1.50.10`؟
   <details><summary>الإجابة</summary>`203.0.113.3` هو Inside global لخادم الويب، و`10.1.50.10` هو Inside local له.</details>
2. شركة لديها عنوان عام واحد مأخوذ بـ DHCP من المزود و200 مستخدم. ما أمر الترجمة المناسب؟
   <details><summary>الإجابة</summary>`ip nat inside source list <ACL> interface <outside-if> overload`، لأنه يستخدم عنوان الواجهة أياً كان، ويسمح لكل المستخدمين بمشاركته عبر المنافذ.</details>
3. بعد إعداد NAT ديناميكي بمجمّع من أربعة عناوين، يصل أربعة مستخدمين فقط إلى الإنترنت. ما السبب والحل؟
   <details><summary>الإجابة</summary>NAT الديناميكي دون `overload` يعطي عنواناً لكل جهاز، فنفد المجمّع. الحل إضافة `overload` إلى أمر `ip nat inside source list ... pool ...`.</details>
4. لا تظهر أي ترجمة في `show ip nat translations` رغم صحة القائمة وأمر الربط، و`show ip nat statistics` لا يعرض أي واجهة خارجية. ما العطل؟
   <details><summary>الإجابة</summary>لم يُكتب `ip nat outside` على الواجهة المتجهة إلى الإنترنت، والترجمة تحتاج إلى واجهة داخلية وواجهة خارجية معاً.</details>
5. تريد السماح من الإنترنت بـ HTTPS فقط إلى خادم الويب المنشور بـ NAT ثابت، بقائمة ACL داخلة على الواجهة الخارجية. بأي عنوان وجهة تكتب القاعدة ولماذا؟
   <details><summary>الإجابة</summary>بالعنوان العام `203.0.113.3`، لأن الحركة القادمة من الخارج تُفحص بالقائمة الداخلة على الواجهة الخارجية قبل أن تُترجم ثم تُوجه.</details>

#### اللابات وبنك الأسئلة

- [لاب 12-01: DHCP وDNS وNAT الثابت مع PAT](../../../ccna/12-ip-services-dhcp-dns-nat-ntp/labs/ccna-lab-12-01-dhcp-dns-nat-ntp/README.md) — المستوى الأساسي.
- [لاب 12-02: NAT/PAT لعدة شبكات مع إعادة توجيه المنافذ](../../../ccna/12-ip-services-dhcp-dns-nat-ntp/labs/ccna-lab-12-02-multi-subnet-nat-ntp-syslog/README.md) — المستوى المتوسط.
- [لاب 13-02: حماية الحافة وDMZ ومستوى الإدارة بالقوائم](../../../ccna/13-access-control-lists/labs/ccna-lab-13-02-mgmt-plane-dmz-acls/README.md) — المستوى المتوسط.
- [لاب 12-03: البحث عن أعطال خدمات IP ومنها قائمة NAT](../../../ccna/12-ip-services-dhcp-dns-nat-ntp/labs/ccna-lab-12-03-ip-services-troubleshooting/README.md) — المستوى المتقدم.
- اللابات تستخدم IOS التقليدي، والصيغة مطابقة لـ IOS XE؛ إن توفر لديك Catalyst 8000V فأعد اللاب عليه بأسماء الواجهات الجديدة.
- لا يوجد بعد بنك أسئلة خاص بالإصدار 2.0 لهذا الموضوع؛ تدرب بـ [بنك أسئلة 4.1 (NAT)](../../../questions/ccna-200-301-v1.1/4.1.yaml) من الإصدار 1.1.
- أقسام مرتبطة: [4.1 NAT في كتاب الإصدار 1.1](../ccna-200-301-v1.1/04-ip-services.md#topic-4.1) و[3.3.b NAT وPAT في كتاب ENCOR](../encor-350-401-v1.2/03-infrastructure.md#topic-3.3.b).
- [وحدة CCNA 12: خدمات IP](../../../ccna/12-ip-services-dhcp-dns-nat-ntp/README.md) للشرح الكامل بالإنجليزية.
