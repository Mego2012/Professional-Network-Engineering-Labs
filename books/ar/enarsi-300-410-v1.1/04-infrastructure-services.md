## الفصل 4 — خدمات البنية التحتية (Infrastructure Services)

يغطي هذا الفصل المجال الرسمي 4.0، وهو أثقل مجالات الامتحان بوزن 25%. موضوعه الخدمات التي تجعل الشبكة قابلة للإدارة والمراقبة: الدخول إلى الأجهزة عبر الكونسول وخطوط VTY وبروتوكولات Telnet وSSH وHTTP(S) ونقل الملفات بـ SCP وFTP وTFTP، ثم أدوات الرؤية: SNMP والسجلات وأوامر debug، ثم خدمة DHCP في IPv4 وIPv6، وقياس الأداء بـ IP SLA، وتحليل الحركة بـ NetFlow، وأخيراً منصة Cisco DNA Center (التي صار اسمها Catalyst Center) ووظيفة الضمان (Assurance) فيها.

كل موضوعات هذا الفصل تبدأ بالفعل «Troubleshoot»، والسبب أن هذه الخدمات هي أدوات المهندس نفسه في استكشاف الأعطال. فمن لا يستطيع الدخول إلى الراوتر أو لا تصله سجلاته أو لا تعمل عنده أوامر debug بأمان، لا يستطيع حل أي عطل آخر. لذلك يجمع كل قسم بين معرفة الإعداد الصحيح، والأوامر التي تثبت أن الخدمة تعمل، والأخطاء الصغيرة التي تعطلها.

<a id="topic-4.1.a"></a>
### 4.1.a — الكونسول وخطوط VTY (Console and VTY)

#### الشرح

يقع هذا الموضوع تحت الهدف 4.1 «استكشاف أعطال إدارة الأجهزة» (Troubleshoot device management). أي دخول إلى واجهة الأوامر في IOS يمر عبر **خط (Line)**، والخطوط نوعان أساسيان:

- **خط الكونسول (`line con 0`):** منفذ مادي (RJ-45 أو USB) يتصل به الحاسوب مباشرة بكابل. لا يعتمد على أي عنوان IP أو توجيه، فهو طريق الإنقاذ الأخير عندما تفشل الشبكة. إعدادات الطرفية الافتراضية الشائعة 9600 بت في الثانية، و8 بتات بيانات، دون تكافؤ، وبت توقف واحد، ودون تحكم في التدفق.
- **خطوط الطرفية الافتراضية (`line vty`):** خطوط منطقية تخدم الجلسات عبر الشبكة (Telnet وSSH). عددها يتبع المنصة والإصدار: كثير من الراوترات تبدأ بـ `vty 0 4` (خمس جلسات متزامنة) ويمكن توسيعها حتى `vty 0 15` أو أكثر. وكل جلسة تحجز أول خط VTY متاح.
- وفي بعض الراوترات **خط مساعد (`line aux 0`)** كان يُستخدم لمودم إدارة خارجي، ويُستحسن تعطيله بـ `no exec` إن لم يُستخدم.

**طرق المصادقة على الخط:**

| الإعداد تحت الخط | المعنى |
|---|---|
| `login` مع `password` | كلمة مرور واحدة للخط دون اسم مستخدم |
| `login local` | اسم مستخدم وكلمة مرور من قاعدة البيانات المحلية (`username`) |
| `no login` | دخول دون أي مصادقة، وهو خطير |
| `login authentication <list>` | مع `aaa new-model`: قائمة طرق AAA كما في القسم 3.1 |

وعلى خطوط VTY إذا كان `login` موجوداً دون أي كلمة مرور، يرفض IOS الجلسة برسالة تفيد بأن كلمة المرور مطلوبة ولم تُضبط. هذا سلوك مقصود يمنع فتح الجهاز للشبكة دون حماية. أما الكونسول فلا يطلب كلمة مرور افتراضياً.

**إعدادات مهمة أخرى:**

- `exec-timeout <minutes> <seconds>`: مدة الخمول قبل قطع الجلسة، والافتراضي 10 دقائق. القيمة `0 0` تلغي المهلة، وهي مريحة في المختبر وخطيرة في الإنتاج لأن جلسة منسية تحجز خطاً إلى الأبد.
- `transport input`: البروتوكولات المسموحة للدخول إلى الخط (`ssh`، `telnet`، `all`، `none`). القيمة الافتراضية تختلف حسب المنصة والإصدار، لذلك اكتبها صراحة دائماً.
- `transport output`: البروتوكولات التي يستطيع المستخدم الخروج بها من الجهاز إلى جهاز آخر.
- `transport preferred none`: يمنع IOS من تفسير الكلمة المكتوبة خطأ كاسم جهاز يحاول الاتصال به عبر Telnet.
- `access-class <acl> in` و`ipv6 access-class <acl> in`: تحديد عناوين المصدر المسموح لها بالدخول، و`access-class <acl> out` لتقييد الوجهات التي يُسمح بالخروج إليها من جلسة على الجهاز.
- `privilege level 15`: يضع المستخدم مباشرة في الوضع المميز بعد الدخول، دون `enable`.
- `logging synchronous`: يعيد كتابة السطر الذي تكتبه بعد ظهور رسالة سجل، فلا تختلط الرسائل بالأمر.
- `login block-for <sec> attempts <n> within <sec>` (أمر عام): يوقف قبول الدخول مدة محددة بعد عدد من المحاولات الفاشلة، ويمكن استثناء شبكة الإدارة بـ `login quiet-mode access-class`.

**أوامر المراقبة:** `show users` يعرض الجلسات الحالية وخط كل منها ومصدرها، و`show line` يعرض حالة كل الخطوط ومن يستخدمها، و`clear line <n>` يقطع جلسة عالقة. وفي الجلسات المتداخلة يستخدم تسلسل الهروب `Ctrl+Shift+6` ثم `x` للعودة إلى الجهاز الأصلي دون إغلاق الجلسة.

**الإنقاذ عند فقدان الدخول:** إذا لم يعد أحد يستطيع الدخول لا من الشبكة ولا من الكونسول، يبقى إجراء استعادة كلمة المرور من الكونسول بقطع الإقلاع والدخول إلى ROMMON وتغيير سجل الإعداد (`confreg 0x2142`) لتجاهل ملف الإعداد المحفوظ، ثم إعادة كل شيء إلى `0x2102`. وهذا يفترض أن الوصول المادي ممكن وأن الميزة `no service password-recovery` غير مفعّلة.

#### مثال عملي

إعداد آمن لخطوط R1، ثم تحليل شكوى «لا أستطيع الدخول عبر SSH من محطة الإدارة».

```text
R1(config)# username netadmin privilege 15 algorithm-type scrypt secret CHANGE_ME_LAB_ONLY
R1(config)# ip access-list standard MGMT-HOSTS
R1(config-std-nacl)# permit 10.0.100.0 0.0.0.255
R1(config-std-nacl)# exit
R1(config)# login block-for 120 attempts 3 within 60
R1(config)# login quiet-mode access-class MGMT-HOSTS
R1(config)# line con 0
R1(config-line)# login local
R1(config-line)# exec-timeout 10 0
R1(config-line)# logging synchronous
R1(config-line)# line aux 0
R1(config-line)# no exec
R1(config-line)# transport input none
R1(config-line)# line vty 0 15
R1(config-line)# login local
R1(config-line)# transport input ssh
R1(config-line)# transport preferred none
R1(config-line)# access-class MGMT-HOSTS in
R1(config-line)# exec-timeout 10 0
```

بعد أسبوع جاءت شكوى من مدير على المحطة `10.0.100.25`. الفحص (مخرجات تمثيلية):

```text
R1# show users
    Line       User       Host(s)              Idle       Location
*  0 con 0     netadmin   idle                 00:00:00
 866 vty 0     ops2       idle                 3d02h      10.0.100.31
 867 vty 1     ops3       idle                 2d19h      10.0.100.40
 ...
 881 vty 15    ops1       idle                 1d04h      10.0.100.12
R1# show running-config | section line vty
line vty 0 15
 exec-timeout 0 0
 ...
```

كل الخطوط الستة عشر محجوزة بجلسات خاملة منذ أيام، لأن أحدهم غيّر المهلة إلى `0 0`. الحل: إعادة `exec-timeout 10 0`، ثم `clear line vty 0` وما بعدها لتحرير الخطوط (أو `clear line` مع الرقم المطلق في العمود الأول، وهذا الرقم يختلف من منصة إلى أخرى).

```mermaid
flowchart TD
  A["فشل الدخول عن بعد"] --> B{"هل الجهاز يرد على ping من المحطة؟"}
  B -- "لا" --> L3["مشكلة توجيه أو قائمة على الواجهة"]
  B -- "نعم" --> C{"transport input يسمح بالبروتوكول؟"}
  C -- "لا" --> C1["عدّل transport input"]
  C -- "نعم" --> D{"access-class تسمح بالمصدر؟"}
  D -- "لا" --> D1["عدّل القائمة"]
  D -- "نعم" --> E{"خطوط VTY متاحة؟ show users"}
  E -- "لا" --> E1["clear line وضبط exec-timeout"]
  E -- "نعم" --> F["المصادقة: login وAAA والحسابات"]
```

#### الأخطاء الشائعة

- **`login` على VTY دون كلمة مرور ودون حسابات،** فتُرفض كل الجلسات.
- **`login local` دون أي `username`،** فلا يستطيع أحد الدخول، وإن كان على الكونسول فقد أُقفل الجهاز.
- **`exec-timeout 0 0`** على خطوط VTY فتُحجز كلها بجلسات منسية.
- **تطبيق `access-class` على `vty 0 4` فقط** بينما الخطوط `5 15` مفتوحة بلا قيود، أو العكس عند إضافة خطوط جديدة بلا إعداد.
- **`transport input telnet`** وحده ثم محاولة الدخول بـ SSH، أو `transport input ssh` قبل إنشاء مفاتيح RSA.
- **الخلط بين `ip access-group` و`access-class`** على الخطوط.
- **قائمة VTY تذكر عنوان المحطة قبل NAT** بينما الراوتر يرى العنوان بعد الترجمة.

#### استكشاف الأعطال

1. افحص الطبقات الدنيا أولاً: `ping` من المحطة إلى عنوان الراوتر، وقوائم الواجهات في المسار.
2. `show running-config | section line` لمعرفة `login` و`transport input` و`access-class` و`exec-timeout` لكل مجموعة خطوط.
3. `show line` و`show users` لمعرفة الخطوط المحجوزة، و`clear line` لتحريرها.
4. `show ip access-lists <vty-acl>` لترى هل تزيد عدادات قاعدة الرفض عند المحاولة.
5. `show login` و`show login failures` لمعرفة هل الجهاز في وضع الحظر المؤقت بسبب `login block-for` ومن هي المصادر الفاشلة.
6. إن كانت المصادقة عبر AAA فانتقل إلى خطوات القسم 3.1.

#### نقاط مهمة للامتحان

- الكونسول لا يحتاج شبكة، وإعداداته الافتراضية الشائعة 9600 و8N1 دون تحكم في التدفق.
- `login` على VTY دون كلمة مرور يرفض الجلسات، و`login local` يحتاج حسابات `username`.
- `exec-timeout` الافتراضي 10 دقائق، و`0 0` يلغي المهلة.
- `transport input` يحدد بروتوكولات الدخول، و`access-class` (و`ipv6 access-class`) يحدد المصادر المسموحة.
- `show users` و`show line` و`clear line` لإدارة الجلسات، و`login block-for` لصد التخمين.

#### أسئلة مراجعة

1. ضُبط على `line vty 0 4` الأمر `login` فقط، ولا توجد كلمة مرور للخط ولا AAA. ماذا يحدث عند محاولة Telnet؟
   <details><summary>الإجابة</summary>تُرفض الجلسة لأن الخط يطلب كلمة مرور غير مضبوطة. IOS يرفض الدخول عن بعد عندما يطلب الخط مصادقة لا يمكن تحقيقها.</details>
2. يستطيع خمسة مديرين الدخول بالضبط، والسادس يفشل دائماً، مع أن الإعداد على `vty 0 15` صحيح ظاهرياً. ما الذي تفحصه؟
   <details><summary>الإجابة</summary>تفحص هل للخطوط `5 15` إعداد مختلف، كأن تكون `transport input none` أو قائمة `access-class` مختلفة، بالأمر `show running-config | section line vty`. فإعدادات `vty 0 4` و`vty 5 15` قد تظهر في مجموعتين منفصلتين.</details>
3. ما فائدة `transport preferred none` على خطوط VTY والكونسول؟
   <details><summary>الإجابة</summary>تمنع IOS من محاولة فتح جلسة Telnet عندما يكتب المستخدم كلمة غير معروفة كأمر، فلا ينتظر المستخدم محاولة حل اسم واتصال لا معنى لها.</details>
4. المحطة `10.0.100.25` لا تدخل، و`show login` يبين أن الجهاز في وضع الحظر. ما السبب، وكيف تحمي شبكة الإدارة من ذلك مستقبلاً؟
   <details><summary>الإجابة</summary>تجاوزت محاولات فاشلة الحد المضبوط بـ `login block-for` فدخل الجهاز وضع الهدوء (Quiet mode). يُستثنى المصدر الموثوق بالأمر `login quiet-mode access-class` مع قائمة تسمح بشبكة الإدارة.</details>
5. لماذا يُعد الكونسول آخر خط يجوز ربطه بمصادقة تعتمد على خادم بعيد وحده؟
   <details><summary>الإجابة</summary>لأن الكونسول يُستخدم عندما تتعطل الشبكة، فإن اعتمد على خادم لا يمكن الوصول إليه لن يستطيع أحد الدخول. لذلك يُعطى قائمة محلية أو خادماً مع احتياط محلي.</details>

#### اللابات وبنك الأسئلة

- [لاب ENARSI 10-01: عشر تذاكر أعطال متعددة البروتوكولات](../../../ccnp-enterprise/enarsi/10-advanced-troubleshooting/labs/enarsi-lab-10-01-capstone-troubleshooting/README.md) — مستوى الخبير، وفيه تذاكر دخول إلى الأجهزة.
- لا يوجد بعد بنك أسئلة خاص بموضوعات ENARSI في المستودع.
- [وحدة ENARSI 09: خدمات البنية التحتية وأمانها](../../../ccnp-enterprise/enarsi/09-infrastructure-services-and-security/README.md) و[وحدة CCNA 15: إدارة الأجهزة](../../../ccna/15-device-management/README.md).
- [القسم 5.3 في كتاب CCNA: كلمات المرور المحلية](../ccna-200-301-v1.1/05-security-fundamentals.md#topic-5.3)، و[القسم 3.1 في هذا الكتاب: AAA](03-infrastructure-security.md#topic-3.1).

<a id="topic-4.1.b"></a>
### 4.1.b — بروتوكولات Telnet وHTTP وHTTPS وSSH وSCP (Telnet, HTTP, HTTPS, SSH, SCP)

#### الشرح

ما زلنا تحت الهدف 4.1 «استكشاف أعطال إدارة الأجهزة». بعد الخط (القسم 4.1.a) يأتي البروتوكول الذي يحمل الجلسة. خمسة بروتوكولات مذكورة في المخطط، ولكل منها منفذ وشروط تشغيل مختلفة:

| البروتوكول | المنفذ | التشفير | تفعيله في IOS | الاستخدام |
|---|---|---|---|---|
| Telnet | TCP 23 | لا، كل شيء نص صريح حتى كلمة المرور | `transport input telnet` على VTY | المختبرات والأجهزة القديمة فقط |
| SSH | TCP 22 | نعم | مفاتيح RSA ثم `transport input ssh` | الدخول الإداري الطبيعي |
| HTTP | TCP 80 | لا | `ip http server` | واجهات رسومية قديمة، ويُعطل في الإنتاج |
| HTTPS | TCP 443 | نعم (TLS) | `ip http secure-server` | الواجهة الرسومية وRESTCONF |
| SCP | TCP 22 (فوق SSH) | نعم | `ip scp server enable` | نسخ الملفات والصور بأمان |

**SSH بالتفصيل:** لكي يعمل خادم SSH على IOS يجب توفر أربعة أشياء: اسم للجهاز غير الاسم الافتراضي (`hostname`)، واسم نطاق (`ip domain name`)، لأن الاسم الافتراضي لمفتاح RSA يتكون منهما، ثم **زوج مفاتيح RSA** يُنشأ بـ `crypto key generate rsa modulus 2048`، ثم طريقة مصادقة على الخطوط (`login local` أو AAA). وتوليد المفاتيح هو ما يفعّل الخادم فعلياً؛ فإذا حاولت التوليد دون تسمية صريحة (`label`) قبل تعريف اسم النطاق رفض IOS الأمر. ومع `label` قد يُقبل التوليد دون اسم نطاق في كثير من الإصدارات، لكن ضبط الاثنين هو الممارسة المعتادة وما يتوقعه الامتحان. والإصداران:

- **SSHv1** قديم وفيه ثغرات، و**SSHv2** هو المطلوب ويُفرض بالأمر `ip ssh version 2`، ويحتاج إلى مفتاح لا يقل عن 768 بت (والمستحسن 2048 فأكثر).
- إذا عرض `show ip ssh` الإصدار **1.99** فمعناه أن الخادم يقبل الإصدارين، وهي الحالة الافتراضية في بعض الإصدارات.
- إعدادات أخرى: `ip ssh time-out <sec>` مهلة التفاوض (الافتراضي 120 ثانية)، و`ip ssh authentication-retries <n>` عدد المحاولات (الافتراضي 3)، و`ip ssh source-interface` لتحديد واجهة المصدر عند استخدام الراوتر كعميل SSH.

والراوتر نفسه يستطيع أن يكون عميلاً: `ssh -l netadmin 10.0.100.2`.

**HTTP وHTTPS:** خادم الويب في IOS يخدم الواجهات الرسومية القديمة، وفي IOS XE يخدم أيضاً WebUI وRESTCONF. وعند تفعيل `ip http secure-server` ينشئ IOS عادة شهادة موقعة ذاتياً في نقطة ثقة اسمها يبدأ بـ `TP-self-signed`، ويمكن استبدالها بشهادة من جهة إصدار بالأمر `ip http secure-trustpoint`. وطريقة المصادقة تُحدد بالأمر `ip http authentication local|aaa|enable`؛ وإذا لم تُحدد فقد تُستخدم كلمة مرور enable حسب الإصدار. ويُقيد الوصول بقائمة عبر `ip http access-class`. وفي الإنتاج القاعدة: `no ip http server` وتفعيل HTTPS فقط إذا كانت هناك حاجة حقيقية.

**SCP:** نسخ الملفات عبر SSH، فهو مشفر ومصادق، بخلاف TFTP. تشغيل الراوتر كخادم SCP بالأمر `ip scp server enable` يحتاج إلى `aaa new-model` وقائمة مصادقة دخول وقائمة **تفويض exec** تعطي المستخدم المستوى 15، لأن SCP لا يفتح جلسة تفاعلية تستطيع فيها كتابة `enable`. والراوتر يمكن أن يكون عميل SCP بالأمر `copy scp: flash:` دون الحاجة إلى تفعيل الخادم.

**Telnet في الامتحان:** يظهر غالباً في سؤال «لماذا لا يعمل الدخول؟» بسبب `transport input ssh`، أو في سؤال مقارنة يطلب منك ملاحظة أن كلمة المرور تُرى في التقاط الحزم. وما زال مفيداً كأداة اختبار منفذ: `telnet 10.0.100.10 49` يخبرك هل منفذ TCP مفتوح.

#### مثال عملي

تفعيل SSHv2 وSCP وHTTPS على R1 وإلغاء Telnet وHTTP:

```text
R1(config)# hostname R1
R1(config)# ip domain name corp.example.com
R1(config)# crypto key generate rsa modulus 2048 label R1-SSH
R1(config)# ip ssh rsa keypair-name R1-SSH
R1(config)# ip ssh version 2
R1(config)# ip ssh time-out 60
R1(config)# ip ssh authentication-retries 3
R1(config)# aaa new-model
R1(config)# aaa authentication login default local
R1(config)# aaa authorization exec default local
R1(config)# username netadmin privilege 15 algorithm-type scrypt secret CHANGE_ME_LAB_ONLY
R1(config)# ip scp server enable
R1(config)# no ip http server
R1(config)# ip http secure-server
R1(config)# ip http authentication local
R1(config)# ip http access-class ipv4 name MGMT-HOSTS
R1(config)# line vty 0 15
R1(config-line)# transport input ssh
```

صيغة `ip http access-class` تختلف بين الإصدارات: في IOS XE الحديث تُكتب `ip http access-class ipv4 name <acl>` (أو `ipv4 <number>`)، والإصدارات الأقدم تقبل رقم قائمة قياسية مباشرة `ip http access-class <number>`. التحقق (مخرجات تمثيلية مختصرة):

```text
R1# show ip ssh
SSH Enabled - version 2.0
Authentication methods:publickey,keyboard-interactive,password
Authentication timeout: 60 secs; Authentication retries: 3
R1# show ssh
Connection Version Mode Encryption  Hmac         State           Username
0          2.0     IN   aes256-ctr  hmac-sha2-256 Session started netadmin
0          2.0     OUT  aes256-ctr  hmac-sha2-256 Session started netadmin
R1# show ip http server status | include server status|port
HTTP server status: Disabled
HTTP server port: 80
HTTP secure server status: Enabled
HTTP secure server port: 443
```

نسخ صورة من محطة الإدارة إلى الراوتر (من حاسوب Linux)، ثم نسخ ملف من خادم SCP إلى الراوتر:

```text
admin@srv1:~$ scp c8000v-universalk9.bin netadmin@10.0.100.1:flash:/c8000v-universalk9.bin
R1# copy scp://netadmin@10.0.100.10/configs/R1-backup.cfg flash:R1-backup.cfg
```

```mermaid
sequenceDiagram
  participant C as "محطة الإدارة"
  participant R as "R1 خادم SSH"
  C->>R: "TCP SYN إلى المنفذ 22"
  R-->>C: "SYN-ACK"
  C->>R: "تفاوض الإصدار SSH-2.0"
  C->>R: "تبادل المفاتيح واختيار التشفير"
  R-->>C: "مفتاح RSA للخادم"
  C->>R: "اسم المستخدم وكلمة المرور مشفرة"
  R->>R: "المصادقة: local أو AAA"
  R-->>C: "جلسة exec بالمستوى الممنوح"
```

#### الأخطاء الشائعة

- **عدم توليد مفاتيح RSA،** أو حذفها، فلا يعمل SSH رغم `transport input ssh`.
- **مفتاح صغير جداً** لا يكفي لـ SSHv2، أو عميل حديث يرفض خوارزميات قديمة يعرضها راوتر بإصدار قديم.
- **تغيير اسم الجهاز أو النطاق** بعد توليد المفاتيح دون تسمية صريحة للمفتاح، فيضطرب ربط المفتاح بالخادم حسب الإصدار.
- **SCP دون تفويض exec،** فتُرفض عملية النسخ رغم صحة كلمة المرور.
- **HTTPS مفعّل وطريقة المصادقة غير محددة،** فيُطلب من المستخدم كلمة مرور enable بدلاً من حسابه.
- **ترك `ip http server` مفعّلاً** بعد الانتقال إلى HTTPS، فتبقى الإدارة متاحة بنص صريح.
- **قائمة VTY أو CoPP تمنع المنفذ 22** من شبكة الإدارة.

#### استكشاف الأعطال

1. `show ip ssh` لمعرفة هل الخادم مفعّل وما الإصدار، و`show crypto key mypubkey rsa` للتأكد من وجود المفتاح.
2. `show ssh` للجلسات الحالية وخوارزمياتها، و`debug ip ssh` لمراحل التفاوض والمصادقة.
3. من العميل استخدم وضع التفاصيل (مثل `ssh -v`) لمعرفة هل الفشل في تبادل المفاتيح (اختلاف خوارزميات) أو في المصادقة.
4. `show ip http server status` لحالة HTTP وHTTPS والمنافذ وطريقة المصادقة.
5. لـ SCP: `debug ip scp` مع `debug aaa authorization` لمعرفة هل رُفض التفويض.
6. افحص `transport input` و`access-class` وقوائم الواجهات وCoPP على المسار، واختبر المنفذ بـ `telnet <ip> 22`.

#### نقاط مهمة للامتحان

- SSH يحتاج `hostname` غير افتراضي و`ip domain name` ومفاتيح RSA وطريقة مصادقة على VTY، ويُفرض الإصدار الثاني بـ `ip ssh version 2`.
- الإصدار 1.99 يعني قبول الإصدارين 1 و2.
- Telnet TCP 23 نص صريح، وSSH وSCP على TCP 22، وHTTP 80، وHTTPS 443.
- SCP على الراوتر يحتاج `ip scp server enable` مع AAA وتفويض exec بمستوى 15.
- `ip http authentication` تحدد مصادقة الواجهة الرسومية، و`ip http access-class` تقيد المصادر، و`no ip http server` لتعطيل HTTP.

#### أسئلة مراجعة

1. على راوتر جديد كتب المسؤول `transport input ssh` و`login local` وأنشأ حساباً، لكن عميل SSH يرفض الاتصال فوراً. ما الناقص على الأرجح؟
   <details><summary>الإجابة</summary>زوج مفاتيح RSA، ومعه اسم النطاق. بدون المفاتيح لا يعمل خادم SSH، ولا يمكن توليدها بالاسم الافتراضي قبل تعريف `ip domain name`.</details>
2. يعرض `show ip ssh` العبارة `SSH Enabled - version 1.99`. ماذا تعني، وماذا تفعل؟
   <details><summary>الإجابة</summary>الخادم يقبل SSHv1 وSSHv2. يُفرض الإصدار الثاني فقط بالأمر `ip ssh version 2` لأن الأول ضعيف.</details>
3. محاولة `scp` من حاسوب إلى الراوتر تفشل بعد إدخال كلمة مرور صحيحة، بينما SSH التفاعلي ينجح بالحساب نفسه بعد كتابة `enable`. ما السبب؟
   <details><summary>الإجابة</summary>SCP يحتاج إلى أن يحصل المستخدم على المستوى 15 مباشرة عبر تفويض exec، لأن النسخ لا يمر بجلسة يمكن فيها كتابة `enable`. يلزم `aaa authorization exec` وحساب أو خادم يمنح المستوى 15.</details>
4. لماذا يُعد التقاط حزمة واحدة كافياً لكشف كلمة مرور Telnet؟
   <details><summary>الإجابة</summary>لأن Telnet ينقل كل ما يُكتب، بما في ذلك اسم المستخدم وكلمة المرور، نصاً صريحاً دون تشفير.</details>
5. فعّل مسؤول `ip http secure-server` لكن المتصفح يطلب كلمة مرور enable بدلاً من حساب المستخدم. ما الإعداد المطلوب؟
   <details><summary>الإجابة</summary>`ip http authentication local` لاستخدام قاعدة البيانات المحلية، أو `ip http authentication aaa` لاستخدام قوائم AAA.</details>

#### اللابات وبنك الأسئلة

- [لاب ENARSI 09-01: خدمات البنية التحتية وأمانها](../../../ccnp-enterprise/enarsi/09-infrastructure-services-and-security/labs/enarsi-lab-09-01-infrastructure-services/README.md) — المستوى المتقدم.
- [لاب ENCOR 14-01: أمان البنية التحتية: AAA وiACL وCoPP وuRPF](../../../ccnp-enterprise/encor/14-network-security/labs/encor-lab-14-01-infrastructure-security/README.md) — المستوى المتقدم.
- لا يوجد بعد بنك أسئلة خاص بموضوعات ENARSI في المستودع.
- [وحدة ENARSI 09: خدمات البنية التحتية وأمانها](../../../ccnp-enterprise/enarsi/09-infrastructure-services-and-security/README.md) و[وحدة CCNA 15: إدارة الأجهزة](../../../ccna/15-device-management/README.md).
- [القسم 4.8 في كتاب CCNA: الوصول عن بعد بـ SSH](../ccna-200-301-v1.1/04-ip-services.md#topic-4.8)، و[القسم 4.1.a في هذا الكتاب](#topic-4.1.a).

<a id="topic-4.1.c"></a>
### 4.1.c — نقل الملفات بـ FTP وTFTP ((T)FTP)

#### الشرح

آخر بنود الهدف 4.1 «استكشاف أعطال إدارة الأجهزة». يحتاج المهندس إلى نقل الملفات من الراوتر وإليه باستمرار: نسخ احتياطية لملفات الإعداد، وترقية صور IOS، وتحميل ملفات الترخيص والشهادات. والكتابة `(T)FTP` في المخطط تعني البروتوكولين معاً: **TFTP** و**FTP**. وبجانبهما SCP الذي شرحناه في القسم 4.1.b.

**المقارنة الأساسية:**

| البند | TFTP | FTP | SCP |
|---|---|---|---|
| النقل | UDP 69 للطلب الأول، ثم منافذ عشوائية للبيانات | TCP 21 للتحكم، وقناة بيانات منفصلة | TCP 22 |
| المصادقة | لا توجد | اسم مستخدم وكلمة مرور (نص صريح) | عبر SSH |
| التشفير | لا | لا | نعم |
| عرض محتوى المجلد | لا | نعم | محدود |
| الاعتمادية | يعتمد على إقرار كل كتلة بنفسه | يعتمد على TCP | يعتمد على TCP |
| السرعة للملفات الكبيرة | بطيء | أسرع | جيد |

**كيف يعمل TFTP:** العميل يرسل طلب قراءة (RRQ) أو كتابة (WRQ) إلى المنفذ 69، فيرد الخادم من **منفذ جديد** يختاره، وتستمر البيانات بين المنفذين الجديدين. البيانات تُرسل في كتل (Blocks) حجمها الافتراضي 512 بايت، وكل كتلة لها رقم وينتظر المرسل إقرارها (ACK) قبل إرسال التالية (Lock-step). هذا يجعله بسيطاً جداً لكن بطيئاً على الروابط ذات التأخير العالي. ولأن رقم الكتلة في التصميم الأصلي 16 بتاً، فإن أقصى حجم ملف بكتل 512 بايت يقارب 65535 × 512 = 33,553,920 بايت، أي نحو 32 ميجابايت. وتجاوز هذا الحد ممكن بخيار حجم الكتلة الأكبر (`ip tftp blocksize` في IOS، وفق RFC 2348) أو بخوادم تدعم التفاف رقم الكتلة، وإلا فشل نقل الصور الكبيرة. وبما أن البيانات تأتي من منفذ غير 69، فإن جدار حماية أو قائمة لا تتعامل مع TFTP بشكل خاص ستسمح بالطلب وتمنع البيانات.

**كيف يعمل FTP:** قناة تحكم على TCP 21 يُرسل فيها اسم المستخدم وكلمة المرور والأوامر، وقناة بيانات منفصلة لكل نقل. في **الوضع النشط (Active)** يفتح الخادم قناة البيانات من منفذه 20 إلى منفذ يحدده العميل، فتعترضه غالباً أجهزة NAT وجدران الحماية أمام العميل. وفي **الوضع الخامل (Passive)** يفتح العميل قناة البيانات إلى منفذ يحدده الخادم، وهو الأنسب خلف NAT. وفي IOS يجعل الأمر `ip ftp passive` الراوترَ يستخدم الوضع الخامل وحده، وبدونه يُسمح بالنوعين.

**إعدادات IOS المهمة:**

- `ip tftp source-interface <if>` و`ip ftp source-interface <if>`: واجهة المصدر لطلبات الراوتر. ضرورية عندما يقبل الخادم أو جدار الحماية عناوين محددة فقط.
- `ip ftp username` و`ip ftp password`: الحساب الافتراضي لعمليات FTP، أو كتابة الحساب داخل الرابط مثل `ftp://user:password@host/file` (مع خطر ظهوره في السجلات والتاريخ).
- `tftp-server flash:<file>`: يجعل الراوتر نفسه خادم TFTP لملف محدد، وهو مفيد لنقل صورة بين راوترين.
- `archive` مع `path tftp://...` أو `path ftp://...` و`write-memory` و`time-period`: نسخ احتياطي تلقائي للإعداد عند كل حفظ أو بشكل دوري.
- `verify /md5 flash:<file>`: التحقق من سلامة الصورة بعد النقل بمقارنة البصمة بالقيمة المنشورة.

**مسار نقل الصورة الآمن:** فحص المساحة الحرة بـ `show flash:` أو `dir flash:`، ثم النقل، ثم التحقق بـ MD5، ثم تعديل `boot system`، ثم الحفظ، ثم إعادة التشغيل في نافذة صيانة.

#### مثال عملي

نسخ إعداد R1 احتياطياً إلى خادم TFTP على `10.0.100.10`، ثم تحميل صورة جديدة عبر FTP.

```text
R1(config)# ip tftp source-interface GigabitEthernet0/1
R1(config)# ip ftp source-interface GigabitEthernet0/1
R1(config)# ip ftp username netbackup
R1(config)# ip ftp password CHANGE_ME_LAB_ONLY
R1(config)# ip ftp passive
R1(config)# archive
R1(config-archive)# path tftp://10.0.100.10/backups/$h-$t
R1(config-archive)# write-memory
R1(config-archive)# time-period 1440
R1(config-archive)# end
R1# copy running-config tftp://10.0.100.10/backups/R1-manual.cfg
Address or name of remote host [10.0.100.10]?
Destination filename [backups/R1-manual.cfg]?
!!
4211 bytes copied in 0.412 secs (10221 bytes/sec)
```

المتغيران `$h` و`$t` يُستبدلان باسم الجهاز والوقت. ثم ترقية الصورة (مخرجات تمثيلية):

```text
R1# dir flash: | include bytes
2147483648 bytes total (1288490188 bytes free)
R1# copy ftp://10.0.100.10/images/new-image.bin flash:new-image.bin
Destination filename [new-image.bin]?
Accessing ftp://10.0.100.10/images/new-image.bin...
Loading images/new-image.bin !!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!
[OK - 512839680/4096 bytes]
R1# verify /md5 flash:new-image.bin
.............................Done!
verify /md5 (flash:new-image.bin) = 6f1ed002ab5595859014ebf0951522d9
```

تقارن البصمة الناتجة بالبصمة المنشورة في صفحة تنزيل الصورة قبل تعديل `boot system`. ولو حاولت نقل هذه الصورة (نحو 489 ميجابايت) بـ TFTP بكتل 512 بايت لتجاوزت حد 32 ميجابايت تقريباً بكثير، وقد يتوقف النقل عند هذا الحد ما لم يدعم الطرفان حجم كتلة أكبر أو التفاف الرقم.

```mermaid
sequenceDiagram
  participant R as "R1 عميل TFTP"
  participant S as "الخادم 10.0.100.10"
  R->>S: "WRQ إلى UDP 69 مع اسم الملف"
  S-->>R: "ACK 0 من منفذ جديد"
  R->>S: "DATA 1 بحجم 512 بايت"
  S-->>R: "ACK 1"
  R->>S: "DATA n أقل من 512 بايت: آخر كتلة"
  S-->>R: "ACK n"
```

#### الأخطاء الشائعة

- **الخادم لا يسمح بإنشاء ملفات جديدة:** كثير من خوادم TFTP لا تقبل الكتابة إلا إلى ملف موجود أو تحتاج إلى خيار صريح لإنشاء الملفات، فيفشل النسخ الاحتياطي.
- **صلاحيات المجلد على الخادم** أو مسار غير موجود.
- **واجهة المصدر الخاطئة،** فيرفض جدار الحماية أو الخادم الطلب لأنه جاء من عنوان غير متوقع.
- **قائمة أو جدار حماية يسمح بـ UDP 69 فقط** فيمنع البيانات القادمة من المنفذ الجديد.
- **FTP نشط خلف NAT،** فتنجح المصادقة ويفشل نقل البيانات.
- **حجم الملف** أكبر من حد TFTP، أو مساحة الفلاش غير كافية.
- **عدم التحقق من البصمة** فتُشغّل صورة تالفة ويعلق الراوتر في ROMMON.

#### استكشاف الأعطال

1. `ping <server> source <interface>` من واجهة المصدر نفسها التي يستخدمها النقل.
2. اقرأ رسالة الخطأ بعد `copy`: انتهاء المهلة يشير إلى مشكلة اتصال أو منع للحزم، ورفض الصلاحية أو عدم وجود الملف يشير إلى إعداد الخادم.
3. `debug tftp events` أو `debug tftp packets` (حسب الإصدار) لمتابعة الكتل والإقرارات، و`debug ip ftp` لأوامر FTP وردودها.
4. فحص قوائم الواجهات وجدران الحماية على المسار، خاصة السماح بمنافذ البيانات العشوائية لـ TFTP وFTP.
5. `dir flash:` و`show file systems` لمعرفة المساحة الحرة، و`verify /md5` بعد كل نقل.
6. `show archive` لمعرفة النسخ الاحتياطية التي أنشأها `archive` وأسمائها.

#### نقاط مهمة للامتحان

- TFTP على UDP 69، بلا مصادقة ولا تشفير، بكتل 512 بايت افتراضياً وإقرار لكل كتلة، والبيانات من منفذ جديد غير 69.
- FTP على TCP 21 للتحكم وقناة بيانات منفصلة، والوضع الخامل أنسب خلف NAT، وكلمة المرور نص صريح.
- `ip tftp source-interface` و`ip ftp source-interface` لتحديد عنوان المصدر.
- `verify /md5` للتحقق من سلامة الصورة، و`archive` للنسخ الاحتياطي التلقائي.
- `tftp-server flash:<file>` يجعل الراوتر خادم TFTP.

#### أسئلة مراجعة

1. نسخ الإعداد إلى خادم TFTP ينجح من R1 ويفشل من R2 بانتهاء المهلة، مع أن `ping` من R2 إلى الخادم ينجح. ما أول ما تفحصه؟
   <details><summary>الإجابة</summary>واجهة المصدر: قد يخرج طلب TFTP من R2 بعنوان واجهة لا يسمح بها جدار الحماية أو الخادم أو مسار العودة، بينما `ping` استخدم عنواناً آخر. يُختبر بـ `ping <server> source <if>` ويُضبط `ip tftp source-interface`.</details>
2. قائمة على جدار حماية تسمح بـ UDP 69 إلى الخادم فقط. لماذا يفشل نقل TFTP رغم ذلك؟
   <details><summary>الإجابة</summary>لأن الخادم يرد ويتبادل البيانات من منفذ جديد غير 69، فتُمنع الحزم التالية إن لم يكن الجدار يفهم TFTP أو يسمح بالمنافذ الديناميكية.</details>
3. احسب الحد الأقصى التقريبي لحجم ملف TFTP بكتل 512 بايت ورقم كتلة من 16 بتاً.
   <details><summary>الإجابة</summary>65535 × 512 = 33,553,920 بايت، أي نحو 32 ميجابايت. أكبر من ذلك يحتاج كتلاً أكبر أو دعماً لالتفاف رقم الكتلة.</details>
4. مستخدم خلف NAT ينجح في الدخول إلى خادم FTP لكن عرض المجلد ونقل الملفات يفشلان. ما التفسير والحل؟
   <details><summary>الإجابة</summary>العميل في الوضع النشط، فيحاول الخادم فتح قناة البيانات نحو العميل ويمنعها NAT. الحل استخدام الوضع الخامل، وفي IOS بالأمر `ip ftp passive`.</details>
5. بعد نسخ صورة جديدة، ما الخطوة التي تسبق تعديل `boot system` ولماذا؟
   <details><summary>الإجابة</summary>`verify /md5 flash:<file>` ومقارنة البصمة بالقيمة المنشورة، لأن صورة تالفة أو ناقصة قد تمنع الراوتر من الإقلاع.</details>

#### اللابات وبنك الأسئلة

- لا يوجد في المستودع لاب ENARSI مخصص لهذا الموضوع (والمخطط الرسمي لا يربطه بوحدة)، وأقرب اللابات العملية:
- [لاب CCNA 15-05: تحليل النقل بـ TFTP وFTP](../../../ccna/15-device-management/labs/ccna-lab-15-05-tftp-ftp-transfer-analysis/README.md) — المستوى المتقدم.
- [لاب CCNA 15-02: أرشفة الإعداد ودورة حياة الصورة](../../../ccna/15-device-management/labs/ccna-lab-15-02-config-archive-image-lifecycle/README.md) — المستوى المتوسط.
- [لاب CCNA 15-01: Syslog وSNMPv3 والنسخ الاحتياطي](../../../ccna/15-device-management/labs/ccna-lab-15-01-syslog-snmpv3-backup/README.md) — المستوى المتوسط.
- لا يوجد بعد بنك أسئلة خاص بموضوعات ENARSI في المستودع.
- [وحدة CCNA 15: إدارة الأجهزة](../../../ccna/15-device-management/README.md) و[وحدة ENARSI 09: خدمات البنية التحتية وأمانها](../../../ccnp-enterprise/enarsi/09-infrastructure-services-and-security/README.md).
- [القسم 4.9 في كتاب CCNA: TFTP وFTP](../ccna-200-301-v1.1/04-ip-services.md#topic-4.9)، و[القسم L3.7 في الجزء القديم من كتاب CCNA: إدارة صور IOS](../ccna-200-301-v1.1/L3-legacy-wan-management.md#legacy-boot-password-recovery).

<a id="topic-4.2"></a>
### 4.2 — استكشاف أعطال SNMP بالإصدارين v2c وv3 (Troubleshoot SNMP (v2c, v3))

#### الشرح

**بروتوكول إدارة الشبكة البسيط (SNMP)** هو الطريقة القياسية لتجمع **محطة الإدارة (NMS أو Manager)** معلومات من الأجهزة، مثل استهلاك المعالج وعدادات الواجهات وحالة الجوارات، ولتستلم منها التنبيهات. وعلى كل جهاز **وكيل (Agent)** يعرض المعلومات في **قاعدة معلومات الإدارة (MIB)**، وهي شجرة كل عقدة فيها لها **معرّف كائن (OID)** مثل `1.3.6.1.2.1.1.3.0` لزمن التشغيل.

**المنافذ والعمليات:**

| العملية | الاتجاه | المنفذ | ملاحظة |
|---|---|---|---|
| Get وGetNext وGetBulk | المحطة ← الوكيل | UDP 161 | GetBulk ابتداءً من v2c لجلب جداول كاملة بكفاءة |
| Set | المحطة ← الوكيل | UDP 161 | تحتاج صلاحية كتابة |
| Response | الوكيل ← المحطة | من 161 | |
| Trap | الوكيل ← المحطة | UDP 162 | دون إقرار |
| Inform | الوكيل ← المحطة | UDP 162 | مع إقرار وإعادة إرسال، ابتداءً من v2c |

**الإصدار v2c:** يعتمد على **سلسلة المجتمع (Community string)** وهي كلمة مرور واحدة تُرسل نصاً صريحاً في كل حزمة. تُعرّف بصلاحية قراءة `RO` أو قراءة وكتابة `RW`، ويمكن ربطها بقائمة وصول تحدد عناوين المحطات المسموحة وبعرض (View) يحدد الفروع المسموح قراءتها. أي شخص يلتقط حزمة يعرف السلسلة، لذلك لا يُستخدم `RW` مع v2c في شبكة إنتاجية.

**الإصدار v3:** يضيف الأمان عبر نموذجين: **USM** (User-based Security Model) للمصادقة والتشفير لكل مستخدم، و**VACM** (View-based Access Control Model) لتحديد ما يراه كل مستخدم. ويُبنى على ثلاث طبقات في IOS:

1. **العرض (View):** `snmp-server view <name> <oid-tree> included|excluded` يحدد الفروع المسموحة.
2. **المجموعة (Group):** `snmp-server group <name> v3 noauth|auth|priv read <view> write <view> notify <view> access <acl>` تحدد **مستوى الأمان الأدنى** والعروض المسموحة.
3. **المستخدم (User):** `snmp-server user <user> <group> v3 auth sha <pass> priv aes 128 <pass>` يربط المستخدم بمجموعة ويحدد خوارزميتي المصادقة والتشفير.

**مستويات الأمان في v3:**

| المستوى | الكلمة في IOS | المصادقة | التشفير |
|---|---|---|---|
| noAuthNoPriv | `noauth` | اسم المستخدم فقط | لا |
| authNoPriv | `auth` | HMAC بـ MD5 أو SHA | لا |
| authPriv | `priv` | HMAC بـ MD5 أو SHA | DES أو 3DES أو AES |

والقاعدة الحاسمة في الأعطال: المستخدم يجب أن يدعم مستوى أمان **لا يقل** عن مستوى مجموعته، والمحطة يجب أن تطلب المستوى نفسه أو أعلى. فمجموعة `priv` مع مستخدم أُنشئ بكلمة مصادقة فقط دون `priv` تفشل، وتسجل الوكيل خطأ «مستوى أمان غير مدعوم». وخيارات الخوارزميات (مثل SHA-2 وAES-256) تتوقف على الإصدار.

**حقائق خاصة بـ v3 في IOS:**

- **المستخدمون لا يظهرون في `show running-config`،** لأن كلمات مرورهم تُحول إلى مفاتيح محلية (Localized keys) مرتبطة بـ **معرّف المحرك (engineID)**. اعرضهم بـ `show snmp user`.
- **تغيير engineID المحلي** (بالأمر `snmp-server engineID local`) يُبطل مفاتيح كل المستخدمين فيجب إعادة إنشائهم.
- **Informs في v3** يكون فيها الراوتر هو الطرف المرسل الذي يحتاج إلى معرفة engineID المحطة، فيُعرّف بالأمر `snmp-server engineID remote <ip> <id>` ويُنشأ المستخدم مع الكلمة `remote`.

**التنبيهات (Notifications):** تفعيل الأنواع بـ `snmp-server enable traps <type>`، وتحديد المستلم بـ `snmp-server host <ip> [traps|informs] version 2c|3 [noauth|auth|priv] <community-or-user>`، وواجهة المصدر بـ `snmp-server trap-source <if>`. وTrap تُفقد بصمت إذا فُقدت الحزمة، بينما Inform تُعاد حتى تُقر.

#### مثال عملي

R1 يُراقب من محطة `10.0.100.10`: v2c للقراءة فقط لأداة قديمة، وv3 بمستوى `authPriv` للنظام الحديث، مع إرسال التنبيهات إليه بصيغة Traps في v3 (إرسال Informs في v3 يحتاج إضافة إلى ذلك إلى `snmp-server engineID remote` ومستخدم بالكلمة `remote` كما سبق).

```text
R1(config)# ip access-list standard SNMP-NMS
R1(config-std-nacl)# permit host 10.0.100.10
R1(config-std-nacl)# exit
R1(config)# snmp-server community CHANGE_ME_LAB_ONLY RO SNMP-NMS
R1(config)# snmp-server view NOC-VIEW iso included
R1(config)# snmp-server view NOC-VIEW 1.3.6.1.6.3.15 excluded
R1(config)# snmp-server group NOC v3 priv read NOC-VIEW access SNMP-NMS
R1(config)# snmp-server user nocuser NOC v3 auth sha CHANGE_ME_LAB_ONLY priv aes 128 CHANGE_ME_LAB_ONLY
R1(config)# snmp-server trap-source GigabitEthernet0/1
R1(config)# snmp-server enable traps snmp linkdown linkup
R1(config)# snmp-server enable traps config
R1(config)# snmp-server host 10.0.100.10 version 3 priv nocuser
```

الفرع `1.3.6.1.6.3.15` هو فرع USM، واستثناؤه يمنع قراءة معلومات المستخدمين. الاختبار من المحطة بأداة net-snmp:

```text
admin@srv1:~$ snmpget -v3 -l authPriv -u nocuser -a SHA -A 'CHANGE_ME_LAB_ONLY' \
    -x AES -X 'CHANGE_ME_LAB_ONLY' 10.0.100.1 1.3.6.1.2.1.1.3.0
SNMPv2-MIB::sysUpTime.0 = Timeticks: (51872310) 6 days, 0:05:23.10
```

مخرجات تمثيلية على الراوتر:

```text
R1# show snmp user
User name: nocuser
Engine ID: 800000090300525400123401
storage-type: nonvolatile        active
Authentication Protocol: SHA
Privacy Protocol: AES128
Group-name: NOC
R1# show snmp group | include groupname|security
groupname: NOC                              security model:v3 priv
```

```mermaid
flowchart TD
  Q["طلب SNMPv3 يصل إلى UDP 161"] --> A{"المصدر مسموح في ACL المجموعة؟"}
  A -- "لا" --> X1["تجاهل"]
  A -- "نعم" --> U{"المستخدم معروف؟"}
  U -- "لا" --> X2["Report: unknown user"]
  U -- "نعم" --> L{"المستوى المطلوب يطابق المستخدم والمجموعة؟"}
  L -- "لا" --> X3["Report: unsupported security level"]
  L -- "نعم" --> H{"بصمة المصادقة صحيحة؟"}
  H -- "لا" --> X4["Report: wrong digest"]
  H -- "نعم" --> V{"الـ OID داخل عرض القراءة؟"}
  V -- "لا" --> X5["noSuchObject أو لا قيمة"]
  V -- "نعم" --> OK["Response"]
```

#### الأخطاء الشائعة

- **عدم تطابق مستوى الأمان:** مجموعة `priv` ومستخدم أُنشئ دون `priv`، أو محطة تطلب `authNoPriv` من مستخدم في مجموعة `priv`.
- **اختلاف خوارزمية المصادقة أو التشفير** بين المحطة والراوتر (SHA مقابل MD5، أو AES مقابل DES).
- **قائمة الوصول على المجموعة أو المجتمع** لا تشمل عنوان المحطة، فيتجاهل الراوتر الطلب دون رد.
- **العرض يستثني الفرع المطلوب،** فتُرجع المحطة «لا يوجد كائن» رغم نجاح المصادقة.
- **تغيير engineID أو استبدال الراوتر بإعداد منسوخ** دون إعادة إنشاء المستخدمين.
- **التنبيهات تخرج من عنوان غير معروف للمحطة** لعدم ضبط `trap-source`، فتُرفض أو تُنسب إلى جهاز مجهول.
- **قائمة أو CoPP تمنع UDP 161 أو 162.**

#### استكشاف الأعطال

1. `show snmp` لعدادات الحزم الداخلة والخارجة وأخطاء مثل `Unknown community name` و`Illegal operation for community name supplied`: إذا لم يزد عداد الحزم الداخلة فالطلب لا يصل أصلاً.
2. `show snmp user` و`show snmp group` و`show snmp view` لمطابقة المستويات والعروض والخوارزميات.
3. `show snmp engineID` و`show snmp host` لإعداد المستلمين.
4. `debug snmp packets` لرؤية كل طلب ومصدره ونتيجته.
5. من المحطة استخدم `snmpwalk` أو `snmpget` بالمعاملات الصريحة، فرسائل الأداة تميز بين المستخدم المجهول والبصمة الخاطئة ومهلة عدم الرد.
6. لعدم وصول Traps: افحص `trap-source` والتوجيه من تلك الواجهة، والتقط الحركة على المنفذ 162 في المحطة.

#### نقاط مهمة للامتحان

- الطلبات إلى UDP 161 والتنبيهات إلى UDP 162، وInform يُقر ويُعاد إرساله بينما Trap لا.
- v2c: سلسلة مجتمع نصية صريحة مع RO أو RW وقائمة وصول اختيارية.
- v3: `noauth` و`auth` و`priv`، والبناء عرض ثم مجموعة ثم مستخدم، والمستخدم يجب أن يدعم مستوى مجموعته.
- مستخدمو v3 لا يظهرون في الإعداد الجاري، ويُعرضون بـ `show snmp user`، وتغيير engineID يُبطلهم.
- `snmp-server trap-source` يحدد عنوان مصدر التنبيهات.

#### أسئلة مراجعة

1. المجموعة `NOC` معرّفة بالمستوى `priv`، والمستخدم أُنشئ بالأمر `snmp-server user ops NOC v3 auth sha <pass>`. ما النتيجة؟
   <details><summary>الإجابة</summary>تفشل الطلبات، لأن المستخدم لا يملك مفتاح تشفير بينما المجموعة تشترط `authPriv`. يجب إعادة إنشائه مع `priv aes 128 <pass>`.</details>
2. مسؤول يبحث عن مستخدمي SNMPv3 في `show running-config` فلا يجدهم، ويظن أنهم حُذفوا. هل هذا صحيح؟
   <details><summary>الإجابة</summary>لا بالضرورة. IOS لا يعرض مستخدمي v3 في الإعداد الجاري لأن كلماتهم محولة إلى مفاتيح محلية. يُتحقق منهم بالأمر `show snmp user`.</details>
3. بعد استبدال راوتر معطل وتحميل الإعداد المحفوظ عليه، توقف SNMPv3 مع أن الإعداد متطابق. ما السبب المرجح؟
   <details><summary>الإجابة</summary>المستخدمون غير منقولين في ملف الإعداد أصلاً، وإن نُقلوا بطريقة ما فمفاتيحهم مرتبطة بـ engineID الجهاز القديم. يجب إعادة إنشاء المستخدمين على الجهاز الجديد.</details>
4. المصادقة بـ v3 تنجح، لكن قراءة جدول الواجهات تعود فارغة. ما الذي تفحصه؟
   <details><summary>الإجابة</summary>عرض القراءة في المجموعة بالأمر `show snmp view`: على الأرجح العرض لا يشمل فرع الواجهات أو يستثنيه.</details>
5. لماذا قد تفضل Informs على Traps لإرسال تنبيهات انقطاع الروابط عبر شبكة WAN مزدحمة؟
   <details><summary>الإجابة</summary>لأن Inform تحتاج إلى إقرار من المحطة ويعيد الوكيل إرسالها إن لم يصل الإقرار، بينما Trap تُرسل مرة واحدة وتضيع بصمت إذا فُقدت الحزمة.</details>
6. `show snmp` يبين أن عداد الحزم الداخلة لا يتغير عند تشغيل الاستطلاع من المحطة. أين المشكلة؟
   <details><summary>الإجابة</summary>قبل وصول الطلب إلى وكيل SNMP: توجيه أو قائمة على الواجهة أو CoPP يمنع UDP 161، أو المحطة تستطلع عنواناً آخر للراوتر.</details>

#### اللابات وبنك الأسئلة

- [لاب ENARSI 09-01: خدمات البنية التحتية وأمانها](../../../ccnp-enterprise/enarsi/09-infrastructure-services-and-security/labs/enarsi-lab-09-01-infrastructure-services/README.md) — المستوى المتقدم، وفيه SNMPv3 مع خادم net-snmp.
- [لاب ENCOR 20-01: الضمان: IP SLA وFlexible NetFlow وSNMPv3 والقياس عن بعد](../../../ccnp-enterprise/encor/20-network-assurance/labs/encor-lab-20-01-assurance-netflow-sla-telemetry/README.md) — المستوى المتقدم.
- [لاب CCNA 15-04: الاستطلاع والتنبيهات بـ SNMP](../../../ccna/15-device-management/labs/ccna-lab-15-04-snmp-polling-traps-informs/README.md) — المستوى المتوسط.
- لا يوجد بعد بنك أسئلة خاص بموضوعات ENARSI في المستودع.
- [وحدة ENARSI 09](../../../ccnp-enterprise/enarsi/09-infrastructure-services-and-security/README.md) و[وحدة ENCOR 20: ضمان الشبكة](../../../ccnp-enterprise/encor/20-network-assurance/README.md).
- [القسم 4.4 في كتاب CCNA: وظيفة SNMP](../ccna-200-301-v1.1/04-ip-services.md#topic-4.4).

<a id="topic-4.3"></a>
### 4.3 — استكشاف أعطال الشبكة باستخدام السجلات: المحلية وSyslog وdebug والمشروطة والطوابع الزمنية (Troubleshoot network problems using logging (local, syslog, debugs, conditional debugs, timestamps))

#### الشرح

السجلات هي ذاكرة الشبكة: متى سقط الجوار، ومن غيّر الإعداد، وأي حزم رُفضت. وهذا الموضوع يطلب أن تستخدمها أداةً لحل الأعطال، لا أن تحفظ أوامرها فقط. كل رسالة في IOS لها صيغة ثابتة:

`*Dec 16 10:42:17.381 AST: %OSPF-5-ADJCHG: Process 1, Nbr 10.255.0.2 on GigabitEthernet0/2 from FULL to DOWN, Neighbor Down: Dead timer expired`

وأجزاؤها: الطابع الزمني، ثم **المنشأة (Facility)** وهي المكوّن الذي أنتج الرسالة (`OSPF`)، ثم **الخطورة (Severity)** رقماً (`5`)، ثم **الاسم المختصر (Mnemonic)** (`ADJCHG`)، ثم النص.

**مستويات الخطورة:**

| الرقم | الكلمة | مثال |
|---|---|---|
| 0 | emergencies | النظام غير صالح للاستخدام |
| 1 | alerts | يلزم تدخل فوري |
| 2 | critical | عطل حرج في مكون |
| 3 | errors | خطأ، مثل سقوط واجهة `%LINK-3-UPDOWN` |
| 4 | warnings | تحذير |
| 5 | notifications | حدث طبيعي مهم، مثل `%LINEPROTO-5-UPDOWN` وتغير الجوار |
| 6 | informational | معلومات، مثل رسائل قوائم الوصول `%SEC-6-IPACCESSLOGP` |
| 7 | debugging | مخرجات أوامر debug |

اختيار مستوى لأي وجهة يعني إرسال هذا المستوى **وكل ما هو أخطر منه** (الأرقام الأصغر). فالأمر `logging trap warnings` يرسل المستويات 0 إلى 4.

**الوجهات المحلية (Local):**

- **الكونسول** (`logging console <level>`): المستوى الافتراضي debugging. كل رسالة تُطبع على منفذ بطيء، فإغراق الكونسول بمخرجات debug قد يشل المعالج، ولذلك يُخفض مستواه أو يُعطل في الإنتاج.
- **الطرفيات (Monitor)** (`logging monitor <level>`): جلسات VTY، لكن الجلسة لا ترى الرسائل إلا بعد كتابة `terminal monitor` فيها. وهذا سبب شكوى متكررة: «فعلت debug ولا أرى شيئاً عبر SSH».
- **ذاكرة مؤقتة (Buffer)** (`logging buffered <size> <level>`): ذاكرة دائرية تُقرأ بـ `show logging` وتُمسح بـ `clear logging`. الحجم الافتراضي يختلف حسب المنصة، والرسائل القديمة تُستبدل عند امتلائها، وتضيع عند إعادة التشغيل.

**Syslog البعيد:** `logging host <ip>` يرسل إلى خادم على UDP 514، و`logging trap <level>` يحدد المستوى (الافتراضي informational)، و`logging facility <name>` يحدد منشأة syslog القياسية (الافتراضي `local7`) التي يفرز بها الخادم الملفات، و`logging source-interface <if>` يثبت عنوان المصدر. ويضاف `service sequence-numbers` لترقيم الرسائل فتُكتشف الرسائل المفقودة على UDP.

**الطوابع الزمنية (Timestamps):** الإعداد الافتراضي في الإصدارات الحديثة هو `datetime msec` دون منطقة زمنية، لكن الإصدارات القديمة أو الأجهزة التي عُدّل فيها الأمر قد تطبع **زمن التشغيل** (uptime) مثل `2w3d`، وهو عديم الفائدة لمقارنة الأحداث بين الأجهزة. الصيغة المفيدة: `service timestamps log datetime msec localtime show-timezone year` ومثلها لـ `debug`. ولكي تكون المقارنة صحيحة يجب مزامنة الساعات بـ NTP. والنجمة `*` في بداية الرسالة تعني أن الساعة غير موثوقة (Not authoritative)، والنقطة `.` تعني أن الساعة موثوقة لكن NTP غير متزامن حالياً (كأن فُقدت المزامنة بعد حصولها).

**أوامر debug:** تعرض أحداث العمليات الداخلية لحظة بلحظة بمستوى 7. وهي قوية وخطرة: تعمل بأولوية عالية وقد تستهلك المعالج كله على راوتر مزدحم. قواعدها: استخدم أضيق debug ممكن، وأرسل المخرجات إلى الذاكرة المؤقتة لا إلى الكونسول، وأوقفها بـ `undebug all` (أو `no debug all`) فور الانتهاء، واعرض المفعّل منها بـ `show debugging`. والأمر `debug ip packet` لا يرى إلا الحزم التي تُعالج بالمعالج (Process-switched)، فالحزم التي يمررها CEF لا تظهر فيه، ويُقيد بقائمة وصول: `debug ip packet 110 detail`.

**debug المشروط (Conditional debugging):** يقيد مخرجات debug بشرط، مثل واجهة معينة أو عنوان IP أو اسم مستخدم أو عنوان MAC: `debug condition interface GigabitEthernet0/1` أو `debug condition ip 10.1.10.20`. بعدها تُفعّل debug المطلوب فلا يطبع إلا ما يخص الشرط. يُعرض الشرط بـ `show debug condition` ويُلغى بـ `undebug condition <id>` أو `undebug condition all`. انتبه: **إلغاء آخر شرط بينما debug ما زال مفعلاً يجعله يطبع كل شيء**، وIOS ينبه إلى ذلك. وليس كل أمر debug يحترم الشروط.

#### مثال عملي

إعداد سجلات R1، ثم استخدام debug مشروط لتتبع مشكلة DHCP لعميل واحد دون إغراق الراوتر.

```text
R1(config)# service timestamps log datetime msec localtime show-timezone year
R1(config)# service timestamps debug datetime msec localtime show-timezone year
R1(config)# service sequence-numbers
R1(config)# clock timezone AST 3 0
R1(config)# ntp server 10.0.100.1
R1(config)# logging buffered 131072 debugging
R1(config)# logging console warnings
R1(config)# logging monitor informational
R1(config)# logging host 10.0.100.10
R1(config)# logging trap informational
R1(config)# logging facility local6
R1(config)# logging source-interface GigabitEthernet0/1
R1(config)# end
R1# debug condition interface GigabitEthernet0/2
Condition 1 set
R1# debug ip dhcp server packet
R1# terminal monitor
```

بعد التحقيق:

```text
R1# show debug condition
Condition 1: interface Gi0/2 (1 flags triggered)
        Flags: Gi0/2
R1# undebug all
All possible debugging has been turned off
R1# undebug condition 1
R1# show logging | include Logging|Trap|Buffer
Syslog logging: enabled (0 messages dropped, 3 messages rate-limited, 0 flushes, 0 overruns)
    Console logging: level warnings, 12 messages logged
    Monitor logging: level informational, 208 messages logged
    Buffer logging:  level debugging, 1490 messages logged
    Trap logging: level informational, 341 message lines logged
        Logging to 10.0.100.10  (udp port 514, audit disabled, link up),
```

المخرجات تمثيلية ومختصرة. ترتيب أوامر الإيقاف مهم: أوقف debug أولاً ثم احذف الشرط، حتى لا يطبع debug كل شيء في اللحظة التي بينهما.

```mermaid
flowchart LR
  E["حدث في IOS بخطورة N"] --> C{"N ضمن مستوى الكونسول؟"}
  E --> M{"N ضمن مستوى monitor وterminal monitor مفعّل؟"}
  E --> B{"N ضمن مستوى buffered؟"}
  E --> T{"N ضمن logging trap؟"}
  C -- "نعم" --> C1["الكونسول"]
  M -- "نعم" --> M1["جلسات VTY"]
  B -- "نعم" --> B1["show logging"]
  T -- "نعم" --> T1["خادم Syslog UDP 514"]
```

#### الأخطاء الشائعة

- **عدم رؤية debug عبر SSH** لنسيان `terminal monitor` أو لأن مستوى `logging monitor` أقل من debugging.
- **تفعيل debug واسع على راوتر إنتاجي** مع إرسال المخرجات إلى الكونسول، فيرتفع المعالج ويفقد الجهاز الاستجابة.
- **الطوابع الزمنية بزمن التشغيل** أو دون NTP، فلا يمكن ربط الأحداث بين الأجهزة.
- **خادم Syslog لا يستلم شيئاً** لأن `logging trap` منخفض، أو المصدر غير معروف للخادم، أو قائمة تمنع UDP 514.
- **إلغاء شرط debug قبل إيقاف debug،** فتنهمر المخرجات.
- **الاعتماد على `debug ip packet`** لرؤية حركة يمررها CEF، فلا يظهر شيء.
- **ذاكرة مؤقتة صغيرة** تستبدل الرسائل المهمة قبل قراءتها.

#### استكشاف الأعطال

1. `show logging` يعرض حالة كل وجهة ومستواها وعدد الرسائل، ثم محتوى الذاكرة المؤقتة. استخدم `| include` لتصفية منشأة أو كلمة.
2. `show debugging` قبل أي تحليل لتعرف ما المفعّل، و`show debug condition` لمعرفة الشروط.
3. `show clock detail` و`show ntp associations` لصحة الطوابع.
4. لخادم Syslog: `ping <server> source <logging-source-interface>`، ثم التقاط UDP 514 على الخادم، وفحص المرشح فيه بحسب المنشأة.
5. اقرأ السجل بالترتيب الزمني حول وقت العطل: أول رسالة خطأ غالباً هي السبب، والباقي نتائج.

#### نقاط مهمة للامتحان

- المستويات 0 emergencies حتى 7 debugging، والمستوى المختار يشمل كل ما هو أخطر منه.
- الصيغة `%FACILITY-SEVERITY-MNEMONIC`، و`logging trap` الافتراضي informational، وSyslog على UDP 514، والمنشأة الافتراضية `local7`.
- `terminal monitor` لازم لرؤية الرسائل في جلسة VTY.
- `service timestamps log|debug datetime msec localtime show-timezone` مع NTP لطوابع مفيدة.
- `debug condition` يقيد المخرجات بواجهة أو عنوان أو مستخدم، وحذف آخر شرط يطلق debug على كل شيء.
- `undebug all` يوقف كل debug، و`debug ip packet` لا يرى الحركة الممررة بـ CEF.

#### أسئلة مراجعة

1. ضبط مسؤول `logging trap warnings`، والخادم لا يستلم رسائل تغير جوار OSPF. لماذا؟
   <details><summary>الإجابة</summary>رسائل تغير الجوار بالمستوى 5 (notifications)، والمستوى warnings يرسل 0 إلى 4 فقط. يجب رفعه إلى notifications أو informational.</details>
2. فعّل مهندس `debug ip ospf adj` عبر SSH ولا يرى أي مخرجات، مع أن الجوار يتذبذب. ما الحل؟
   <details><summary>الإجابة</summary>كتابة `terminal monitor` في الجلسة، والتحقق من أن `logging monitor` بمستوى debugging. أو قراءة المخرجات من `show logging` إن كانت الذاكرة المؤقتة بمستوى debugging.</details>
3. تريد تتبع مشكلة DHCP لعميل واحد خلف واجهة على راوتر يخدم آلاف العملاء. كيف تفعل ذلك بأمان؟
   <details><summary>الإجابة</summary>تضع شرطاً يحدد الواجهة أو العنوان، مثل `debug condition interface <if>`، ثم تفعّل debug الخاص بـ DHCP، وترسل المخرجات إلى الذاكرة المؤقتة بدلاً من الكونسول، ثم توقف debug بـ `undebug all` وتحذف الشرط بعده.</details>
4. رسائل السجل على راوترين تبدأ بـ `*` والوقت فيها مختلف بساعات. ماذا يعني ذلك؟
   <details><summary>الإجابة</summary>النجمة تعني أن ساعة الجهاز غير متزامنة وغير موثوقة. يلزم ضبط NTP والمنطقة الزمنية حتى يمكن مقارنة الأحداث.</details>
5. بعد إصلاح عطل، كتب المهندس `undebug condition all` ثم بدأ الراوتر يطبع كماً هائلاً من المخرجات. لماذا؟
   <details><summary>الإجابة</summary>لأن debug ما زال مفعّلاً، وبإزالة كل الشروط صار يطبع لكل الحركة. الترتيب الصحيح `undebug all` أولاً ثم حذف الشروط.</details>

#### اللابات وبنك الأسئلة

- [لاب ENARSI 09-01: خدمات البنية التحتية وأمانها](../../../ccnp-enterprise/enarsi/09-infrastructure-services-and-security/labs/enarsi-lab-09-01-infrastructure-services/README.md) — المستوى المتقدم، وفيه Syslog إلى خادم rsyslog وdebug مشروط.
- [لاب ENCOR 20-01: الضمان: IP SLA وFlexible NetFlow وSNMPv3 والقياس عن بعد](../../../ccnp-enterprise/encor/20-network-assurance/labs/encor-lab-20-01-assurance-netflow-sla-telemetry/README.md) — المستوى المتقدم.
- [لاب CCNA 15-01: Syslog وSNMPv3 والنسخ الاحتياطي](../../../ccna/15-device-management/labs/ccna-lab-15-01-syslog-snmpv3-backup/README.md) — المستوى المتوسط.
- لا يوجد بعد بنك أسئلة خاص بموضوعات ENARSI في المستودع.
- [وحدة ENARSI 09](../../../ccnp-enterprise/enarsi/09-infrastructure-services-and-security/README.md) و[وحدة ENCOR 20: ضمان الشبكة](../../../ccnp-enterprise/encor/20-network-assurance/README.md).
- [القسم 4.5 في كتاب CCNA: ميزات Syslog](../ccna-200-301-v1.1/04-ip-services.md#topic-4.5)، و[القسم 4.2 في كتاب CCNA: NTP](../ccna-200-301-v1.1/04-ip-services.md#topic-4.2).

<a id="topic-4.4"></a>
### 4.4 — استكشاف أعطال DHCP في IPv4 وIPv6: العميل والخادم في IOS والترحيل والخيارات (Troubleshoot IPv4 and IPv6 DHCP (DHCP client, IOS DHCP server, DHCP relay, DHCP options))

#### الشرح

يذكر المخطط أربعة أدوار يجب أن تعرف أعطال كل منها في الإصدارين: **العميل (Client)**، و**خادم IOS (IOS DHCP server)**، و**وكيل الترحيل (Relay)**، و**الخيارات (Options)**.

**DHCPv4 — تبادل DORA:** يرسل العميل **Discover** بثاً من `0.0.0.0` إلى `255.255.255.255` (UDP من 68 إلى 67)، فيرد الخادم بـ **Offer**، ثم يرسل العميل **Request** بثاً ليعلن قبوله عرضاً بعينه، فيؤكده الخادم بـ **Ack** (أو يرفضه بـ **NAK**). وعند انتصاف مدة الإيجار (T1) يجدد العميل مباشرة مع الخادم، وعند 87.5% منها (T2) يحاول مع أي خادم.

**خادم IOS:** خدمة DHCP مفعّلة افتراضياً (`service dhcp`)؛ وتعطيلها بـ `no service dhcp` يوقف الخادم **والترحيل** معاً، وهو سبب عطل خفي. الإعداد:

- `ip dhcp excluded-address <first> [<last>]`: عناوين لا تُوزع، مثل البوابة والخوادم.
- `ip dhcp pool <name>` وتحته `network` و`default-router` و`dns-server` و`domain-name` و`lease` (الافتراضي يوم واحد) و`option <code>`.
- **اختيار المجمّع:** إذا وصل الطلب مباشرة، يختار الخادم المجمّع الذي يطابق شبكة الواجهة المستلمة. وإذا وصل عبر مرحّل، يختار بحسب حقل **giaddr** (عنوان المرحّل). فإن لم يطابق أي مجمّع لم يرد الخادم.
- **كشف التعارض:** قبل عرض عنوان يرسل الخادم ping إليه، فإن رد أحد سجّله في `show ip dhcp conflict` ولم يوزعه.

**الترحيل في IPv4:** البث لا يعبر الراوتر، فإذا كان الخادم في شبكة أخرى يُضبط `ip helper-address <server>` على **الواجهة المواجهة للعملاء**. فيتحول البث إلى طلب أحادي نحو الخادم، ويضع المرحّل عنوان تلك الواجهة في giaddr. والخادم يرسل الرد إلى giaddr، فيجب أن يملك مساراً إلى شبكة العملاء. والأمر `ip helper-address` لا يقتصر على DHCP، بل يرحّل افتراضياً عدة خدمات UDP أخرى (منها TFTP 69 وDNS 53 وTime 37 وTACACS 49 وNetBIOS 137 و138)، ويُتحكم فيها بـ `ip forward-protocol udp`.

**الخيار 82 (Relay Agent Information):** يضيفه المرحّل أو سويتش يعمل بـ DHCP Snooping. والعطل الشائع: سويتش وصول بـ Snooping يضيف الخيار 82 مع giaddr يساوي صفراً، فيرفض الراوتر المرحّل أو خادم IOS الطلب لأنه يعدّه غير موثوق. والحل إما تعطيل إدخال الخيار في السويتش (`no ip dhcp snooping information option`)، أو جعل الراوتر يثق به (`ip dhcp relay information trusted` على الواجهة أو `ip dhcp relay information trust-all`).

**العميل في IOS:** `ip address dhcp` على الواجهة، ويثبت الراوتر المسار الافتراضي المستلم بمسافة إدارية 254. ويُعرض الإيجار بـ `show dhcp lease`.

**الخيارات الشائعة:**

| الرقم | المعنى | أمر IOS |
|---|---|---|
| 3 | البوابة الافتراضية | `default-router` |
| 6 | خوادم DNS | `dns-server` |
| 15 | اسم النطاق | `domain-name` |
| 51 | مدة الإيجار | `lease` |
| 43 | معلومات خاصة بالمصنع، مثل عنوان وحدة تحكم الوايرلس لنقاط الوصول | `option 43 hex <...>` |
| 66 | اسم خادم TFTP | `option 66 ascii <...>` |
| 150 | عناوين خوادم TFTP لهواتف Cisco | `option 150 ip <...>` |
| 82 | معلومات وكيل الترحيل | يضيفه المرحّل |

**DHCPv6 وطرق العنونة في IPv6:** في IPv6 تبدأ القصة بإعلان الراوتر (RA) وأعلامه:

| الطريقة | الأعلام في RA | العنوان من | DNS من | البوابة من |
|---|---|---|---|---|
| SLAAC | A=1 | العميل نفسه | RDNSS في RA إن دعمه | RA |
| DHCPv6 عديم الحالة (Stateless) | A=1 وO=1 | SLAAC | DHCPv6 | RA |
| DHCPv6 ذو الحالة (Stateful) | M=1 (وعادة A=0) | DHCPv6 | DHCPv6 | RA |

لاحظ أن **DHCPv6 لا يحمل خيار بوابة افتراضية**؛ البوابة تأتي دائماً من RA. تبادل ذو الحالة: **Solicit** إلى `FF02::1:2` (UDP من 546 إلى 547)، ثم **Advertise** و**Request** و**Reply** (أو رسالتان فقط مع Rapid Commit). وعديم الحالة: **Information-request** و**Reply**. ويعرّف العميل نفسه بـ **DUID** لا بعنوان MAC. والمرحّل يُضبط بـ `ipv6 dhcp relay destination <server> [<out-if>]`، ويغلّف الطلب في **Relay-forward** فيه حقل link-address الذي يختار به الخادم المجمّع. وفي IOS يُعرّف الخادم بـ `ipv6 dhcp pool` (مع `address prefix` للحالة و`dns-server` و`domain-name`) ويُربط بالواجهة بـ `ipv6 dhcp server <pool>`، والأعلام بـ `ipv6 nd managed-config-flag` و`ipv6 nd other-config-flag`. والعميل في IOS: `ipv6 address dhcp` أو `ipv6 address autoconfig`.

#### مثال عملي

R1 خادم DHCPv4 وDHCPv6 لشبكة الفرع خلف R2. R2 مرحّل للإصدارين على `Gi0/1` (شبكة `10.1.10.0/24` و`2001:db8:1:10::/64`).

```text
R1(config)# ip dhcp excluded-address 10.1.10.1 10.1.10.20
R1(config)# ip dhcp pool BRANCH-V4
R1(dhcp-config)# network 10.1.10.0 255.255.255.0
R1(dhcp-config)# default-router 10.1.10.1
R1(dhcp-config)# dns-server 10.0.100.53
R1(dhcp-config)# domain-name corp.example.com
R1(dhcp-config)# option 150 ip 10.0.100.20
R1(dhcp-config)# lease 2
R1(dhcp-config)# exit
R1(config)# ipv6 dhcp pool BRANCH-V6
R1(config-dhcpv6)# address prefix 2001:db8:1:10::/64 lifetime 172800 86400
R1(config-dhcpv6)# dns-server 2001:db8:0:100::53
R1(config-dhcpv6)# domain-name corp.example.com
R1(config-dhcpv6)# exit
R1(config)# interface GigabitEthernet0/2
R1(config-if)# ipv6 dhcp server BRANCH-V6

R2(config)# interface GigabitEthernet0/1
R2(config-if)# ip address 10.1.10.1 255.255.255.0
R2(config-if)# ip helper-address 10.255.12.1
R2(config-if)# ipv6 address 2001:db8:1:10::1/64
R2(config-if)# ipv6 nd managed-config-flag
R2(config-if)# ipv6 nd prefix 2001:db8:1:10::/64 no-autoconfig
R2(config-if)# ipv6 dhcp relay destination 2001:db8:ffff:12::1
```

لاحظ أن R2 يرحّل إلى عنوان واجهة R1 المتصلة به في الإصدارين (`10.255.12.1` و`2001:db8:ffff:12::1`)، وأن R1 يربط مجمّع IPv6 بالواجهة التي تصل منها رسائل الترحيل. التحقق على R1 (مخرجات تمثيلية مختصرة):

```text
R1# show ip dhcp binding
IP address       Client-ID/Hardware address   Lease expiration          Type   State
10.1.10.21       0152.5400.1234.02            Dec 18 2026 10:12 AM      Automatic  Active
R1# show ip dhcp pool BRANCH-V4 | include Total|Leased|Current
 Total addresses                : 254
 Leased addresses               : 1
R1# show ipv6 dhcp binding
Client: FE80::5054:FF:FE12:3402
  DUID: 00030001525400123402
  IA NA: IA ID 0x00040001, T1 43200, T2 69120
    Address: 2001:DB8:1:10:9C1F:22A1:4B3E:7D10
            preferred lifetime 86400, valid lifetime 172800
```

```mermaid
sequenceDiagram
  participant C as "PC2"
  participant R2 as "R2 المرحّل"
  participant R1 as "R1 الخادم"
  C->>R2: "DISCOVER بث"
  R2->>R1: "DISCOVER أحادي و giaddr = 10.1.10.1"
  R1->>R1: "اختيار المجمّع المطابق لـ giaddr"
  R1-->>R2: "OFFER إلى 10.1.10.1"
  R2-->>C: "OFFER"
  C->>R2: "REQUEST بث"
  R2->>R1: "REQUEST أحادي"
  R1-->>R2: "ACK"
  R2-->>C: "ACK"
```

#### الأخطاء الشائعة

- **`ip helper-address` على الواجهة الخطأ** (المتجهة إلى الخادم بدلاً من المتجهة إلى العملاء).
- **الخادم بلا مسار إلى شبكة giaddr،** فتضيع العروض.
- **لا يوجد مجمّع يطابق giaddr،** أو العناوين المستثناة تستهلك المجمّع كله، أو المجمّع ممتلئ.
- **الخيار 82 مع giaddr صفري** من سويتش بـ Snooping، فيُرفض الطلب بصمت.
- **`no service dhcp`** يعطل الخادم والمرحّل.
- **في IPv6: نسيان العلم M أو O،** فلا يبدأ العميل DHCPv6 أصلاً، أو توقع أن يعطي DHCPv6 البوابة.
- **علم A ما زال مفعّلاً مع الحالة،** فتحصل الأجهزة على عنوانين (SLAAC وDHCPv6) دون قصد.
- **قائمة أو RA Guard أو DHCPv6 Guard** تمنع الرسائل على الطريق (القسم 3.4).

#### استكشاف الأعطال

1. على العميل: هل حصل على عنوان؟ عنوان `169.254.x.x` في IPv4 يعني أنه لم يتلق أي رد.
2. على الخادم: `show ip dhcp binding` و`show ip dhcp pool` و`show ip dhcp conflict` و`show ip dhcp server statistics`.
3. على المرحّل: `show ip interface <if> | include Helper` للتحقق من العنوان والواجهة.
4. `debug ip dhcp server packet` على الخادم (مع شرط كما في القسم 4.3)، و`debug ip dhcp server events`.
5. في IPv6: `show ipv6 interface <if>` لمعرفة الأعلام المعلنة («hosts use DHCP to obtain routable addresses» أو «other configuration»)، و`show ipv6 dhcp pool` و`show ipv6 dhcp binding` و`show ipv6 dhcp interface` و`debug ipv6 dhcp`.
6. تحقق من المسار: `ping <client-gateway> source <server-if>` من الخادم.

#### نقاط مهمة للامتحان

- DHCPv4: DORA، الخادم UDP 67 والعميل 68، والمرحّل يملأ giaddr والخادم يختار المجمّع بحسبه.
- `ip helper-address` على الواجهة المواجهة للعملاء ويرحّل خدمات UDP أخرى افتراضياً، و`no service dhcp` يعطل الخادم والمرحّل.
- `ip dhcp excluded-address` و`show ip dhcp conflict`، والإيجار الافتراضي يوم واحد.
- الخيارات: 3 البوابة، 6 DNS، 15 النطاق، 43 للمصنع، 66 و150 لـ TFTP، 82 معلومات المرحّل.
- IPv6: A لـ SLAAC، وO لعديم الحالة، وM لذي الحالة، والبوابة دائماً من RA لا من DHCPv6.
- DHCPv6: UDP 546 و547 والوجهة `FF02::1:2`، والمرحّل `ipv6 dhcp relay destination`، والعميل يُعرّف بـ DUID.

#### أسئلة مراجعة

1. عملاء الفرع يحصلون على عناوين `169.254.x.x`. المرحّل مضبوط، و`debug` على الخادم يبين وصول DISCOVER وإرسال OFFER. أين المشكلة؟
   <details><summary>الإجابة</summary>في طريق العودة: الخادم يرسل OFFER إلى giaddr، وليس لديه مسار صحيح إلى شبكة الفرع، أو قائمة تمنعه. يُفحص بـ `show ip route 10.1.10.1` على الخادم.</details>
2. بعد تفعيل DHCP Snooping على سويتش الوصول توقف DHCP في VLAN مرحّلة بالراوتر. ما التفسير والحل؟
   <details><summary>الإجابة</summary>السويتش يضيف الخيار 82 مع giaddr صفري، فيرفض الراوتر المرحّل الطلب كغير موثوق. الحل تعطيل إدخال الخيار في السويتش بـ `no ip dhcp snooping information option`، أو جعل الراوتر يثق به بـ `ip dhcp relay information trusted` أو `trust-all`.</details>
3. أجهزة IPv6 تحصل على عنوان من DHCPv6 ذي الحالة لكنها لا تصل إلى خارج الشبكة. أضاف المسؤول خياراً للبوابة في مجمّع DHCPv6 فلم يتغير شيء. لماذا؟
   <details><summary>الإجابة</summary>DHCPv6 لا يوزع البوابة الافتراضية؛ البوابة تأتي من RA. يجب التأكد أن الراوتر يرسل RA على الواجهة (وأن الإرسال غير معطل بـ `ipv6 nd ra suppress`، وأن RA Guard لا يمنعه).</details>
4. أجهزة IPv6 تحصل على عنوان SLAAC لكنها لا تتلقى خادم DNS. والمطلوب عديم الحالة. ما الناقص على الراوتر؟
   <details><summary>الإجابة</summary>العلم O بالأمر `ipv6 nd other-config-flag` على الواجهة، ومجمّع DHCPv6 فيه `dns-server` مربوط بالواجهة أو متاح عبر مرحّل.</details>
5. لماذا يُستخدم `ip dhcp excluded-address` بدلاً من تضييق الأمر `network`؟
   <details><summary>الإجابة</summary>لأن `network` يحدد الشبكة التي يطابقها المجمّع (ويُختار بها حسب giaddr أو الواجهة)، فيجب أن تكون كاملة، بينما `excluded-address` يمنع توزيع عناوين محددة داخلها مثل البوابة والخوادم والطابعات.</details>
6. هواتف IP في شبكة جديدة تحصل على عنوان لكنها لا تحمّل إعدادها. أي خيار تفحص؟
   <details><summary>الإجابة</summary>الخيار 150 (أو 66) الذي يعطي عنوان خادم TFTP، بالأمر `option 150 ip <tftp-server>` في المجمّع.</details>

#### اللابات وبنك الأسئلة

- [لاب ENARSI 09-01: خدمات البنية التحتية وأمانها](../../../ccnp-enterprise/enarsi/09-infrastructure-services-and-security/labs/enarsi-lab-09-01-infrastructure-services/README.md) — المستوى المتقدم، وفيه خادم DHCPv4 وDHCPv6 على R1 وترحيل على R2 وعملاء بالطرق الثلاث.
- [لاب ENCOR 13-01: شبكات WPA3-Enterprise والضيوف على Catalyst 9800](../../../ccnp-enterprise/encor/13-enterprise-wireless/labs/encor-lab-13-01-c9800-wpa3-enterprise/README.md) — المستوى المتقدم، وفيه DHCP لشبكات الوايرلس.
- [لاب CCNA 12-03: استكشاف أعطال خدمات IP](../../../ccna/12-ip-services-dhcp-dns-nat-ntp/labs/ccna-lab-12-03-ip-services-troubleshooting/README.md) — المستوى المتقدم.
- لا يوجد بعد بنك أسئلة خاص بموضوعات ENARSI في المستودع.
- [وحدة ENARSI 09](../../../ccnp-enterprise/enarsi/09-infrastructure-services-and-security/README.md) و[وحدة CCNA 12: خدمات IP](../../../ccna/12-ip-services-dhcp-dns-nat-ntp/README.md).
- [القسم 4.6 في كتاب CCNA: عميل DHCP والترحيل](../ccna-200-301-v1.1/04-ip-services.md#topic-4.6)، و[القسم 3.4 في هذا الكتاب: أمان الحافة الأولى في IPv6](03-infrastructure-security.md#topic-3.4).

<a id="topic-4.5"></a>
### 4.5 — استكشاف أعطال أداء الشبكة باستخدام IP SLA: التذبذب وكائنات التتبع والتأخير والاتصال (Troubleshoot network performance issues using IP SLA (jitter, tracking objects, delay, connectivity))

#### الشرح

**IP SLA** ميزة في IOS تجعل الراوتر يولّد حركة اختبار اصطناعية (Synthetic probes) بشكل دوري، ويقيس نتائجها: هل وصل الرد (**الاتصال، Connectivity**)، وكم استغرق (**التأخير، Delay** أو RTT)، وكم يتغير التأخير بين حزمة وأخرى (**التذبذب، Jitter**)، وكم حزمة فُقدت. والنتيجة يمكن قراءتها مباشرة، أو ربطها بـ **كائن تتبع (Tracking object)** يغيّر سلوك الراوتر تلقائياً، مثل سحب مسار ثابت أو خفض أولوية HSRP. وهذه هي الكلمات الأربع في نص الموضوع.

**أنواع العمليات الأكثر استخداماً:**

| العملية | تقيس | تحتاج Responder؟ |
|---|---|---|
| `icmp-echo` | الاتصال وRTT | لا، أي جهاز يرد على ping |
| `udp-jitter` | التأخير في كل اتجاه، والتذبذب، والفقد، وترتيب الحزم، وتقدير جودة الصوت (MOS) | نعم |
| `udp-echo` | RTT عبر UDP | نعم عادة، إلا مع خدمة echo |
| `tcp-connect` | زمن إنشاء اتصال TCP | نعم للمنافذ غير المعروفة، ولا لمنفذ خدمة حقيقية |
| `http` و`dns` و`dhcp` | زمن استجابة الخدمة نفسها | لا |
| `path-echo` | التأخير لكل قفزة | لا |

**المستجيب (IP SLA Responder):** جهاز Cisco يُفعّل عليه `ip sla responder`. يتفاهم المصدر معه أولاً عبر **بروتوكول تحكم على UDP 1967** ليفتح المنفذ المطلوب مؤقتاً، ثم يضيف المستجيب طوابع زمنية إلى الحزم عند الاستلام والإرسال، فيستطيع المصدر طرح زمن معالجة المستجيب والحصول على قياس أدق. أما قياس **التأخير في اتجاه واحد (One-way delay)** فيحتاج إضافة إلى ذلك إلى مزامنة ساعتي الجهازين بـ NTP، وإلا ظهرت قيم غير منطقية أو لم تُحسب.

**عملية udp-jitter:** ترسل مجموعة حزم بفاصل ثابت (الافتراضي 10 حزم بفاصل 20 مللي ثانية)، أو تحاكي ترميزاً صوتياً بالكلمة `codec` (مثل `g711ulaw` الذي يرسل افتراضياً 1000 حزمة بفاصل 20 مللي ثانية). والتذبذب يُحسب من الفرق بين الفاصل عند الإرسال والفاصل عند الاستلام لكل حزمتين متتاليتين، موجباً وسالباً، ولكل اتجاه.

**المعاملات العامة:** `frequency` (الافتراضي 60 ثانية) هي الفترة بين تشغيلين، و`timeout` (الافتراضي 5000 مللي ثانية) أقصى انتظار للرد، و`threshold` حد التأخير الذي تُعد النتيجة بعده «Over threshold». ويجب أن يكون `timeout` أصغر من `frequency`، وأن تكون مدة العملية نفسها أقصر من `frequency`: عملية `codec g711ulaw` تستمر 1000 × 20 مللي ثانية = 20 ثانية، فلا يصح جدولتها كل 10 ثوانٍ. وتشغيل العملية لا يبدأ إلا بالجدولة: `ip sla schedule <n> life forever start-time now`. وبعد الجدولة لا يُسمح بتعديل معظم معاملات العملية؛ يجب حذفها بـ `no ip sla <n>` وإعادة إنشائها.

**كائنات التتبع (Object tracking):**

- `track <n> ip sla <op> reachability`: الحالة Up إذا كانت نتيجة العملية OK أو Over threshold، أي «هل يوجد رد؟».
- `track <n> ip sla <op> state`: الحالة Up فقط إذا كانت النتيجة OK، فتجاوز الحد يجعله Down. مناسب حين يكون الأداء البطيء بحكم الانقطاع.
- `delay down <sec> up <sec>`: تأخير تغيير الحالة لمنع التذبذب (Flapping).
- `track <n> list boolean and|or` لجمع عدة كائنات.
- ويُستخدم الكائن في: `ip route ... track <n>`، و`standby <grp> track <n> decrement <value>` في HSRP، و`set ip next-hop verify-availability <ip> <seq> track <n>` في PBR.

**الفخ الكلاسيكي — المسار الدائري:** عملية `icmp-echo` تتبع جدول التوجيه. إذا كان هدف الاختبار (مثلاً بوابة المزود الأول) يمكن الوصول إليه أيضاً عبر المسار الافتراضي الاحتياطي، فإنه بعد سقوط المسار الأساسي ستُرسل الاختبارات عبر المزود الثاني وقد تنجح، فيعود الكائن Up ويعود المسار الأساسي، ثم يسقط من جديد، وهكذا. الحل: مسار مضيف ثابت إلى هدف الاختبار عبر المزود الأول تحديداً، و`source-interface` للعملية، أو اختيار هدف لا يمكن الوصول إليه إلا عبر الوصلة المراقبة.

#### مثال عملي

R1 له مزودان: الأساسي عبر `Gi0/0` (البوابة `203.0.113.1`) والاحتياطي عبر `Gi0/4` (البوابة `198.51.100.1`). نراقب الأساسي بـ ICMP ونقيس جودة الصوت إلى R2 بـ udp-jitter.

```text
R1(config)# ip sla 10
R1(config-ip-sla)# icmp-echo 192.0.2.10 source-interface GigabitEthernet0/0
R1(config-ip-sla-echo)# frequency 10
R1(config-ip-sla-echo)# timeout 2000
R1(config-ip-sla-echo)# threshold 300
R1(config-ip-sla-echo)# exit
R1(config)# ip sla schedule 10 life forever start-time now
R1(config)# ip route 192.0.2.10 255.255.255.255 203.0.113.1
R1(config)# track 10 ip sla 10 reachability
R1(config-track)# delay down 15 up 60
R1(config-track)# exit
R1(config)# ip route 0.0.0.0 0.0.0.0 203.0.113.1 track 10
R1(config)# ip route 0.0.0.0 0.0.0.0 198.51.100.1 250
R1(config)# ip sla 20
R1(config-ip-sla)# udp-jitter 10.1.10.1 16384 codec g711ulaw
R1(config-ip-sla-jitter)# frequency 60
R1(config-ip-sla-jitter)# exit
R1(config)# ip sla schedule 20 life forever start-time now

R2(config)# ip sla responder
```

المسار المضيف إلى `192.0.2.10` يجبر الاختبار على المرور بالمزود الأول دائماً، فيمنع الدوران. والقراءات (مخرجات تمثيلية مختصرة):

```text
R1# show ip sla statistics 10
IPSLA operation id: 10
        Latest RTT: NoConnection/Busy/Timeout
Latest operation start time: 10:41:10 AST Wed Dec 16 2026
Latest operation return code: Timeout
Number of successes: 2210
Number of failures: 4
R1# show track 10
Track 10
  IP SLA 10 reachability
  Reachability is Down
    3 changes, last change 00:00:22
  Delay up 60 secs, down 15 secs
  Latest operation return code: Timeout
  Tracked by:
    Static IP Routing 0
R1# show ip sla statistics 20 details | include RTT|Jitter|loss|MOS
        RTT Values:
        Number Of RTT: 1000             RTT Min/Avg/Max: 18/21/37 milliseconds
        Jitter Values:
        MinOfPositivesSD: 1     MaxOfPositivesSD: 9
        Loss Values:
        MOS score: 4.34
```

```mermaid
flowchart LR
  S["ip sla 10: icmp-echo كل 10 ثوان"] --> RC{"رمز النتيجة"}
  RC -- "OK أو Over threshold" --> TU["track 10 Up بعد delay up 60"]
  RC -- "Timeout" --> TD["track 10 Down بعد delay down 15"]
  TU --> R1["المسار الافتراضي عبر 203.0.113.1 في الجدول"]
  TD --> R2["يُسحب المسار ويظهر العائم AD 250 عبر 198.51.100.1"]
```

#### الأخطاء الشائعة

- **نسيان `ip sla schedule`،** فتبقى العملية معرفة دون تشغيل، والكائن في حالته الأولية.
- **عدم تفعيل `ip sla responder`** على الهدف لعملية udp-jitter، فتفشل بخطأ اتصال.
- **قائمة أو جدار حماية يمنع UDP 1967** أو منفذ الاختبار نفسه.
- **قياس التأخير باتجاه واحد دون NTP،** فتظهر قيم سالبة أو غير منطقية.
- **المسار الدائري** الذي يجعل الكائن يتذبذب بعد التحول إلى المزود الاحتياطي.
- **الخلط بين `state` و`reachability`،** فلا يتحول الكائن عند تجاوز الحد أو يتحول دون انقطاع فعلي.
- **`frequency` أصغر من مدة العملية** أو `timeout` أكبر من `frequency`.
- **محاولة تعديل عملية مجدولة** دون حذفها أولاً.

#### استكشاف الأعطال

1. `show ip sla configuration <n>` للمعاملات والجدولة، و`show ip sla summary` لرؤية كل العمليات ورمز آخر نتيجة.
2. `show ip sla statistics <n>` (و`details`) لعدد النجاحات والإخفاقات وآخر رمز نتيجة.
3. `show track <n>` لحالة الكائن وعدد التغيرات ومن يستخدمه، و`show ip route static` لرؤية المسار المسحوب.
4. على المستجيب: `show ip sla responder`.
5. `debug ip sla trace <n>` و`debug ip sla error <n>` لمعرفة سبب فشل عملية.
6. إذا كان الكائن يتذبذب كل بضع دقائق بعد التحول، افحص المسار إلى هدف الاختبار بـ `show ip cef <target>` لترى من أي واجهة يخرج.

#### نقاط مهمة للامتحان

- IP SLA يقيس الاتصال والتأخير والتذبذب والفقد بحركة اصطناعية، ولا يعمل إلا بعد `ip sla schedule`.
- `udp-jitter` يحتاج `ip sla responder` على الهدف، والتحكم على UDP 1967، والتأخير باتجاه واحد يحتاج NTP.
- الافتراضي: `frequency` 60 ثانية و`timeout` 5000 مللي ثانية، و`udp-jitter` 10 حزم بفاصل 20 مللي ثانية.
- `reachability` تعد OK وOver threshold نجاحاً، و`state` تعد OK فقط.
- `delay down/up` يمنع التذبذب، والكائن يُستخدم مع المسارات الثابتة وHSRP وPBR.
- مسار مضيف ثابت إلى هدف الاختبار يمنع التذبذب الدائري.

#### أسئلة مراجعة

1. بعد سقوط المزود الأول يتحول R1 إلى الاحتياطي، ثم يعود إلى الأول بعد دقيقة، ثم يسقط مجدداً، وهكذا. هدف IP SLA هو الخادم العام `192.0.2.10`، ولا يوجد له مسار خاص فيُوجّه بالمسار الافتراضي. فسّر وأصلح.
   <details><summary>الإجابة</summary>بعد سحب المسار الأساسي تخرج الاختبارات عبر المسار الافتراضي الاحتياطي فتنجح، فيعود الكائن Up ويعود المسار الأساسي ثم يفشل من جديد. الحل مسار مضيف ثابت للهدف عبر بوابة المزود الأول ومعه `source-interface`، فلا يُختبر الهدف إلا عبر الوصلة المراقبة.</details>
2. عملية `udp-jitter` إلى راوتر فرع تعطي دائماً فشلاً، بينما `ping` إليه ينجح. ما أول أمر تفحصه على الفرع؟
   <details><summary>الإجابة</summary>وجود `ip sla responder` (بالأمر `show ip sla responder`)، ثم القوائم التي قد تمنع UDP 1967 أو منفذ الاختبار.</details>
3. ما الفرق في سلوك الكائن عندما يتجاوز RTT الحد (threshold) بين `track ... reachability` و`track ... state`؟
   <details><summary>الإجابة</summary>مع `reachability` يبقى Up لأن نتيجة Over threshold تعني أن الرد وصل، ومع `state` يصبح Down لأن النتيجة ليست OK.</details>
4. حاول مسؤول تغيير `frequency` لعملية تعمل فرفض IOS. لماذا وكيف يغيرها؟
   <details><summary>الإجابة</summary>لأن العملية مجدولة، ومعظم معاملاتها لا تُعدل بعد الجدولة. يحذفها بـ `no ip sla <n>` ثم يعيد إنشاءها وجدولتها.</details>
5. قيم التأخير من المصدر إلى الهدف في عملية udp-jitter تظهر سالبة أحياناً. ما السبب؟
   <details><summary>الإجابة</summary>ساعتا الجهازين غير متزامنتين، وقياس التأخير باتجاه واحد يعتمد على مقارنة الطوابع الزمنية للطرفين، فيحتاج إلى NTP.</details>
6. لماذا لا يجوز جدولة عملية `udp-jitter ... codec g711ulaw` كل 10 ثوانٍ بالقيم الافتراضية؟
   <details><summary>الإجابة</summary>لأنها ترسل 1000 حزمة بفاصل 20 مللي ثانية، فتستمر 20 ثانية، وهي أطول من فترة التكرار.</details>

#### اللابات وبنك الأسئلة

- [لاب ENARSI 09-01: خدمات البنية التحتية وأمانها](../../../ccnp-enterprise/enarsi/09-infrastructure-services-and-security/labs/enarsi-lab-09-01-infrastructure-services/README.md) — المستوى المتقدم، وفيه مسار افتراضي متتبع ومستجيب على R2.
- [لاب ENCOR 20-01: الضمان: IP SLA وFlexible NetFlow وSNMPv3 والقياس عن بعد](../../../ccnp-enterprise/encor/20-network-assurance/labs/encor-lab-20-01-assurance-netflow-sla-telemetry/README.md) — المستوى المتقدم.
- [لاب ENCOR 02-01: CEF والمسافة الإدارية والتوجيه بالسياسة](../../../ccnp-enterprise/encor/02-advanced-layer3-routing/labs/encor-lab-02-01-cef-ad-pbr/README.md) — المستوى المتوسط، وفيه تتبع مع PBR.
- [لاب CCNA 16-03: أدوات الاستكشاف وIP SLA](../../../ccna/16-network-troubleshooting/labs/ccna-lab-16-03-tools-sla-ticketing/README.md) — المستوى المتوسط.
- لا يوجد بعد بنك أسئلة خاص بموضوعات ENARSI في المستودع.
- [وحدة ENARSI 09](../../../ccnp-enterprise/enarsi/09-infrastructure-services-and-security/README.md) و[وحدة ENCOR 20: ضمان الشبكة](../../../ccnp-enterprise/encor/20-network-assurance/README.md).
- [القسم L3.6 في الجزء القديم من كتاب CCNA: IP SLA مع تتبع المسارات الثابتة](../ccna-200-301-v1.1/L3-legacy-wan-management.md#legacy-ip-sla).

<a id="topic-4.6"></a>
### 4.6 — استكشاف أعطال NetFlow: الإصدار 5 والإصدار 9 وFlexible NetFlow (Troubleshoot NetFlow (v5, v9, flexible NetFlow))

#### الشرح

SNMP يخبرك **كم** حركة مرت على الواجهة، أما **NetFlow** فيخبرك **من** يتحدث مع **من**، وبأي بروتوكول ومنفذ، وبأي حجم. وهذه المعلومة هي ما تحتاجه عندما يقول المستخدمون «الوصلة بطيئة»: هل هو نسخ احتياطي في غير وقته؟ أم جهاز مصاب يمسح الشبكة؟ أم هجوم إغراق؟

**التدفق (Flow):** مجموعة حزم تشترك في قيم **حقول مفتاحية (Key fields)**. في NetFlow التقليدي المفاتيح سبعة: عنوان المصدر، وعنوان الوجهة، ومنفذ المصدر، ومنفذ الوجهة، وبروتوكول الطبقة الثالثة، وبايت ToS، وواجهة الدخول. أي اختلاف في أحدها يعني تدفقاً جديداً. وتُسجل مع التدفق **حقول غير مفتاحية** تُجمع ولا تفرّق بين التدفقات: عدد الحزم والبايتات، ووقت أول حزمة وآخر حزمة، وأعلام TCP، والقفزة التالية، وأرقام AS.

**الأجزاء الثلاثة:**

1. **ذاكرة التدفقات (Flow cache)** على الراوتر: كل حزمة تُطابق بمدخل في الذاكرة أو تنشئ مدخلاً جديداً.
2. **التصدير (Export):** يُرسل المدخل إلى **المجمّع (Collector)** عبر UDP عندما ينتهي التدفق: بانتهاء مهلة الخمول (**Inactive timeout**، الافتراضي 15 ثانية)، أو بانتهاء المهلة النشطة (**Active timeout**، الافتراضي 30 دقيقة للتدفقات الطويلة)، أو بإغلاق TCP بالعلم FIN أو RST، أو عند امتلاء الذاكرة.
3. **المجمّع والمحلل:** برنامج يخزن السجلات ويعرض التقارير. ولا يوجد منفذ قياسي وحيد؛ القيم الشائعة 2055 و9995 و9996، و4739 لـ IPFIX، والمهم أن يتطابق المنفذ بين الراوتر والمجمّع.

**الإصدارات:**

| البند | v5 | v9 | IPFIX |
|---|---|---|---|
| شكل السجل | ثابت | قوالب (Templates) | قوالب، معيار IETF مبني على v9 |
| IPv6 وMPLS | لا، IPv4 فقط | نعم | نعم |
| التوسعة بحقول جديدة | لا | نعم | نعم، ويدعم الحقول متغيرة الطول |
| المرجع | خاص بـ Cisco | RFC 3954 | RFC 7011، ورقم الإصدار في الرأس 10 |

في v9 يرسل الراوتر أولاً **سجل القالب** الذي يصف الحقول وترتيبها، ثم سجلات البيانات. والمجمّع لا يستطيع فك البيانات حتى يستلم القالب، فبعد إعادة تشغيل المجمّع قد تمر دقائق دون بيانات حتى يُعاد إرسال القالب دورياً.

**NetFlow التقليدي في IOS:** يُفعّل لكل واجهة بـ `ip flow ingress` (أو `egress`)، ويُصدّر بـ `ip flow-export destination <ip> <port>` و`ip flow-export version 5|9` و`ip flow-export source <if>`. والعرض بـ `show ip cache flow` و`show ip flow export`. وهذه الصيغة قديمة، وقد لا تتوفر في منصات IOS XE الحديثة التي تعتمد Flexible NetFlow وحده.

**Flexible NetFlow (FNF):** يفصل الإعداد إلى كائنات قابلة لإعادة الاستخدام:

- **`flow record`:** يحدد بـ `match` الحقول المفتاحية وبـ `collect` الحقول غير المفتاحية. فتستطيع مثلاً بناء تدفقات مفتاحها عنوان الوجهة والتطبيق فقط. وهناك سجلات جاهزة مثل `netflow ipv4 original-input` تحاكي التقليدي.
- **`flow exporter`:** الوجهة والمنفذ وواجهة المصدر والبروتوكول (`export-protocol netflow-v9` أو `netflow-v5` أو `ipfix`)، وفترة إعادة إرسال القوالب (`template data timeout`).
- **`flow monitor`:** يربط سجلاً بمصدّر أو أكثر ويحدد مهل الذاكرة وحجمها.
- **`sampler` (اختياري):** أخذ عينات، مثل حزمة من كل 100، لتخفيف العبء على الوصلات السريعة.
- ثم التطبيق على الواجهة: `ip flow monitor <name> input|output`، و`ipv6 flow monitor` لـ IPv6.

**تحذيرات التصميم:** المراقبة على الدخول والخروج في كل الواجهات تعد الحركة نفسها مرتين، فالشائع المراقبة على الدخول (`input`) في كل الواجهات. والمهلة النشطة الطويلة تجعل التدفقات الطويلة تظهر في المجمّع متأخرة على شكل قفزة واحدة، ولذلك تُخفض كثيراً إلى دقيقة.

#### مثال عملي

R1 يصدّر تدفقات IPv4 الداخلة من واجهة الفرع والإنترنت إلى مجمّع على `10.0.100.10` بالمنفذ 2055 بصيغة v9.

```text
R1(config)# flow record FR-V4
R1(config-flow-record)# match ipv4 source address
R1(config-flow-record)# match ipv4 destination address
R1(config-flow-record)# match ipv4 protocol
R1(config-flow-record)# match transport source-port
R1(config-flow-record)# match transport destination-port
R1(config-flow-record)# match interface input
R1(config-flow-record)# collect counter bytes
R1(config-flow-record)# collect counter packets
R1(config-flow-record)# collect timestamp sys-uptime first
R1(config-flow-record)# collect timestamp sys-uptime last
R1(config-flow-record)# collect transport tcp flags
R1(config-flow-record)# exit
R1(config)# flow exporter FE-SRV1
R1(config-flow-exporter)# destination 10.0.100.10
R1(config-flow-exporter)# source GigabitEthernet0/1
R1(config-flow-exporter)# transport udp 2055
R1(config-flow-exporter)# export-protocol netflow-v9
R1(config-flow-exporter)# template data timeout 60
R1(config-flow-exporter)# exit
R1(config)# flow monitor FM-V4
R1(config-flow-monitor)# record FR-V4
R1(config-flow-monitor)# exporter FE-SRV1
R1(config-flow-monitor)# cache timeout active 60
R1(config-flow-monitor)# cache timeout inactive 15
R1(config-flow-monitor)# exit
R1(config)# interface GigabitEthernet0/2
R1(config-if)# ip flow monitor FM-V4 input
R1(config-if)# interface GigabitEthernet0/0
R1(config-if)# ip flow monitor FM-V4 input
```

التحقق (مخرجات تمثيلية مختصرة):

```text
R1# show flow monitor FM-V4 cache format table
Cache type:                               Normal
Cache size:                                 4096
Current entries:                              37
IPV4 SRC ADDR  IPV4 DST ADDR  TRNS SRC PORT  TRNS DST PORT  INTF INPUT  IP PROT  bytes     pkts
10.1.10.21     10.0.100.20    51522          445            Gi0/2       6        48213992  33410
10.1.10.33     10.0.100.53    60111          53             Gi0/2       17       142       2
R1# show flow exporter FE-SRV1 statistics
Flow Exporter FE-SRV1:
  Packet send statistics (last cleared 00:42:10 ago):
    Successfully sent:         1840                  (2371220 bytes)
  Client send statistics:
    Client: Flow Monitor FM-V4
      Records added:           12044
        - sent:                12044
      Bytes added:             1252576
```

يبيّن السطر الأول أن جهاز الفرع `10.1.10.21` ينقل ملفات بـ SMB بكثافة، وهذا يفسر بطء الوصلة.

```mermaid
flowchart LR
  P["حزم على Gi0/2 input"] --> C["Flow cache: مفاتيح FR-V4"]
  C -- "inactive 15s أو active 60s أو FIN/RST أو امتلاء" --> E["FE-SRV1: قالب v9 ثم بيانات"]
  E -- "UDP 2055 من Gi0/1" --> COL["المجمّع 10.0.100.10"]
```

#### الأخطاء الشائعة

- **منفذ المصدّر لا يطابق منفذ استماع المجمّع.**
- **المجمّع لا يرى عنوان المصدر المتوقع** (لا يوجد `source` في المصدّر)، فيرفض الحزم أو ينسبها إلى جهاز مجهول.
- **المراقب معرّف لكنه غير مطبق على أي واجهة،** أو مطبق في الاتجاه الخطأ.
- **المراقبة على الدخول والخروج معاً،** فتتضاعف الأرقام في التقارير.
- **مهلة نشطة طويلة،** فتظهر التدفقات الطويلة متأخرة وبشكل قفزات.
- **المجمّع يدعم v5 فقط** والراوتر يصدّر v9 أو IPFIX، أو المجمّع أُعيد تشغيله ولم يستلم القالب بعد.
- **قائمة أو جدار حماية بين الراوتر والمجمّع يمنع UDP.**
- **امتلاء الذاكرة** في الشبكات الكبيرة، فتُصدّر التدفقات مبكراً أو تُفقد.

#### استكشاف الأعطال

1. `show flow monitor <name>` لمعرفة السجل والمصدّر والمهل وحالة الذاكرة، و`show flow interface <if>` للتأكد من التطبيق والاتجاه.
2. `show flow monitor <name> cache`: إذا كانت الذاكرة فارغة، فالمشكلة في التطبيق على الواجهة أو أن الحركة لا تمر بها.
3. `show flow monitor <name> statistics` لمعرفة نسبة امتلاء الذاكرة والتدفقات المضافة والمنتهية.
4. `show flow exporter <name> statistics` لعدادات الإرسال وأخطائه: إذا كانت الحزم تُرسل ولا تظهر في المجمّع، فانتقل إلى المسار والمنفذ والمجمّع.
5. `show flow exporter <name> templates` للقوالب المرسلة، وخفّض `template data timeout` مؤقتاً.
6. للتقليدي: `show ip cache flow` و`show ip flow export` و`show ip flow interface`.
7. التقط الحركة على المجمّع على المنفذ المتوقع للتأكد من الوصول.

#### نقاط مهمة للامتحان

- التدفق التقليدي سبعة مفاتيح: المصدر والوجهة ومنفذاهما والبروتوكول وToS وواجهة الدخول.
- v5 ثابت وIPv4 فقط، وv9 بالقوالب ويدعم IPv6 وMPLS، وIPFIX معيار مبني على v9.
- FNF: `flow record` (match للمفاتيح وcollect لغيرها) ثم `flow exporter` ثم `flow monitor` ثم `ip flow monitor <name> input|output`.
- المهل الافتراضية: الخمول 15 ثانية والنشطة 30 دقيقة.
- التحقق: `show flow monitor <name> cache` و`show flow exporter <name> statistics`، والتقليدي `show ip cache flow`.
- المجمّع لا يفك بيانات v9 قبل استلام القالب.

#### أسئلة مراجعة

1. ذاكرة التدفقات على R1 مليئة بالمدخلات، و`show flow exporter` يبين حزماً مرسلة، لكن المجمّع لا يعرض شيئاً. ما الاحتمالات؟
   <details><summary>الإجابة</summary>منفذ الوجهة لا يطابق منفذ استماع المجمّع، أو قائمة تمنع UDP في الطريق، أو المجمّع لا يعرف عنوان المصدر، أو لا يفهم الإصدار المصدّر، أو لم يستلم القالب بعد.</details>
2. تقارير المجمّع تبين أن حجم الحركة ضعف ما تعرضه عدادات SNMP للواجهات. ما السبب المرجح؟
   <details><summary>الإجابة</summary>المراقب مطبق على الدخول والخروج معاً، أو على الدخول في واجهتين يعبرهما التدفق نفسه وعلى الخروج في إحداهما، فتُحسب الحركة مرتين.</details>
3. أرادت الإدارة تقريراً يجمع الحركة حسب عنوان الوجهة والتطبيق فقط. أي ميزة تحقق ذلك ولماذا؟
   <details><summary>الإجابة</summary>Flexible NetFlow، لأنه يسمح بتعريف سجل مخصص بحقول مفتاحية تختارها بـ `match` (الوجهة والتطبيق)، بينما مفاتيح v5 التقليدية ثابتة.</details>
4. نقل ملف ضخم يستمر ساعة، لكنه يظهر في المجمّع على شكل قفزات كبيرة كل نصف ساعة. كيف تحسّن الدقة؟
   <details><summary>الإجابة</summary>تخفيض المهلة النشطة (مثل `cache timeout active 60`) ليُصدّر التدفق الطويل على دفعات متقاربة.</details>
5. لماذا لا يصلح v5 لمراقبة شبكة تعمل بـ IPv6؟
   <details><summary>الإجابة</summary>لأن شكل سجله ثابت ومصمم لحقول IPv4 فقط، بينما v9 وIPFIX يعتمدان على قوالب تستطيع وصف حقول IPv6.</details>

#### اللابات وبنك الأسئلة

- [لاب ENARSI 09-01: خدمات البنية التحتية وأمانها](../../../ccnp-enterprise/enarsi/09-infrastructure-services-and-security/labs/enarsi-lab-09-01-infrastructure-services/README.md) — المستوى المتقدم، وفيه Flexible NetFlow مع مجمّع nfdump.
- [لاب ENCOR 20-01: الضمان: IP SLA وFlexible NetFlow وSNMPv3 والقياس عن بعد](../../../ccnp-enterprise/encor/20-network-assurance/labs/encor-lab-20-01-assurance-netflow-sla-telemetry/README.md) — المستوى المتقدم.
- لا يوجد بعد بنك أسئلة خاص بموضوعات ENARSI في المستودع.
- [وحدة ENARSI 09](../../../ccnp-enterprise/enarsi/09-infrastructure-services-and-security/README.md) و[وحدة ENCOR 20: ضمان الشبكة](../../../ccnp-enterprise/encor/20-network-assurance/README.md).
- [القسم 4.2 في هذا الكتاب: SNMP](#topic-4.2) للمقارنة بين العدادات والتدفقات.

<a id="topic-4.7"></a>
### 4.7 — استكشاف أعطال الشبكة باستخدام ضمان Cisco DNA Center: الاتصال والمراقبة وصحة الأجهزة وصحة الشبكة (Troubleshoot network problems using Cisco DNA Center assurance (connectivity, monitoring, device health, network health))

#### الشرح

**Cisco DNA Center** منصة إدارة مركزية لشبكات الشركات، وقد غيّرت Cisco اسمها إلى **Catalyst Center** في الإصدارات الحديثة، فستجد الاسمين في الوثائق والواجهات حسب الإصدار. وظيفة **الضمان (Assurance)** فيها تجمع البيانات من كل الأجهزة والعملاء، وتحولها إلى درجات صحة (Health scores) ومشكلات مصنفة (Issues) مع أسبابها المحتملة والإجراءات المقترحة. والفرق بينها وبين أدوات المراقبة التقليدية أنها لا تعرض أرقاماً منفصلة فقط، بل تربط الأحداث ببعضها وبالزمن، فتنتقل من «الواجهة فيها أخطاء» إلى «هؤلاء العملاء يعانون بسبب تلك الواجهة».

**مصادر البيانات (لماذا يحتاج الضمان إلى الاتصال):** تعتمد المنصة على ما تجمعه من الأجهزة: الاستطلاع بـ SNMP والدخول بـ SSH (أو NETCONF) لقراءة الحالة والإعداد، ورسائل Syslog وتنبيهات SNMP، وسجلات NetFlow، والقياس عن بعد المتدفق (Streaming telemetry) من الأجهزة الحديثة، وبيانات وحدات تحكم الوايرلس ونقاط الوصول، وبيانات المصادقة من ISE. وعند ضم جهاز إلى المخزون (Inventory) تستطيع المنصة دفع إعدادات القياس عن بعد إليه (وجهة Syslog وSNMP وNetFlow نحو المنصة نفسها). فكل ما تعلمته في الأقسام 4.2 و4.3 و4.6 هو الأساس الذي يقوم عليه الضمان.

**البنود الأربعة في نص الموضوع:**

1. **الاتصال (Connectivity):** بمعنيين. الأول اتصال المنصة بالأجهزة: الجهاز يجب أن يكون **مُداراً (Managed)** في المخزون، يمكن الوصول إليه، وبيانات اعتماد SNMP وSSH صحيحة، وإلا ظهرت حالته غير قابل للوصول (Unreachable) أو فشل الجمع (Collection failure)، وتوقفت درجات صحته. والثاني اتصال العملاء والتطبيقات عبر الشبكة، الذي تفحصه أدوات مثل **تتبع المسار (Path Trace)**: تحدد مصدراً ووجهة (ومنفذاً وبروتوكولاً اختيارياً)، فترسم المنصة المسار طبقة بطبقة عبر الأجهزة وتبين قوائم الوصول التي تمنع الحركة وحالة الواجهات وإحصاءاتها في الطريق.
2. **المراقبة (Monitoring):** لوحات صحة عامة، ومخطط الشبكة الملون بحسب الصحة، وصفحات **360** لكل جهاز (Device 360) وكل عميل (Client 360) وكل تطبيق (Application 360) تعرض خطاً زمنياً للأحداث والمقاييس. وتسمح ميزة الرجوع بالزمن (تسمى Network Time Travel في بعض الإصدارات) بمشاهدة حالة الشبكة في وقت سابق، وهي مفيدة جداً لمشكلات «حدثت أمس الساعة العاشرة ثم اختفت».
3. **صحة الأجهزة (Device health):** درجة من 1 إلى 10 لكل جهاز تُحسب من مؤشرات مثل استهلاك المعالج والذاكرة، وأخطاء الواجهات وانقطاعاتها، وإمكانية الوصول، وحالة الجوارات، وفي نقاط الوصول جودة الراديو والتداخل والاستخدام. والقاعدة المعروفة أن درجة الجهاز تساوي **أدنى** درجة من مؤشراته، فمؤشر واحد سيئ يكفي لإظهار الجهاز بحالة سيئة.
4. **صحة الشبكة (Network health):** النسبة المئوية للأجهزة السليمة من مجموع الأجهزة، مقسمة حسب الفئة (الوصول والتوزيع والنواة والراوترات ووحدات تحكم الوايرلس ونقاط الوصول) وحسب الموقع. وبجانبها **صحة العملاء (Client health)** للعملاء السلكيين واللاسلكيين وتشمل مراحل الانضمام: الارتباط والمصادقة والحصول على عنوان من DHCP.

**ألوان الدرجات:**

| الدرجة | الحالة | اللون المعتاد |
|---|---|---|
| 8–10 | جيدة (Good) | أخضر |
| 4–7 | مقبولة (Fair) | برتقالي |
| 1–3 | سيئة (Poor) | أحمر |
| 0 أو بلا قيمة | لا توجد بيانات (No data) | رمادي |

**المشكلات والرؤى (Issues and insights):** تكتشف المنصة المشكلات بقواعد معرّفة مسبقاً (مثل سقوط جوار، أو ارتفاع المعالج، أو فشل عملاء DHCP في موقع) وتعطيها أولوية (P1 إلى P4)، وتعرض الأثر (أي العملاء والمواقع متأثرون) والأسباب المحتملة والخطوات المقترحة، وأحياناً أوامر جاهزة تُنفذ عبر **مشغل الأوامر (Command Runner)** لجمع مخرجات `show` من عدة أجهزة دفعة واحدة. وفي الإصدارات التي تدعم التحليلات المعتمدة على الذكاء الاصطناعي (AI Network Analytics) تُبنى خطوط أساس ديناميكية فتُكتشف الانحرافات عن السلوك المعتاد لا عن حد ثابت فقط. وفي الوايرلس توجد أدوات إضافية مثل **الالتقاط الذكي (Intelligent Capture)** والحساسات التي تختبر الشبكة كأنها عميل.

**كيف تفكر في الامتحان:** سؤال الضمان عادة يعرض لقطة أو وصفاً: صحة شبكة منخفضة، أو جهاز بدرجة 2، أو عملاء يفشلون في الانضمام. وعليك أن تختار الأداة الصحيحة (Device 360، أو Client 360، أو Path Trace، أو المشكلات) أو أن تستنتج السبب من المؤشر المنخفض. أما مسارات القوائم في الواجهة الرسومية فتتغير بين الإصدارات (غالباً تبدأ من القائمة الرئيسية ثم Assurance ثم Health أو Issues)، فركّز على المفاهيم لا على مواضع الأزرار.

#### مثال عملي

شكوى: «مستخدمو الطابق الثالث في الفرع لا يصلون إلى خادم التطبيقات `10.0.100.80` على المنفذ 443 منذ الصباح». خطوات المهندس على Catalyst Center (الأسماء حسب الإصدار):

| الخطوة | الأداة | ما يظهر | الاستنتاج |
|---|---|---|---|
| 1 | لوحة صحة الشبكة | الصحة العامة 88%، والراوترات 50% | مشكلة في طبقة التوجيه لا في كل الشبكة |
| 2 | قائمة المشكلات | P2: ارتفاع استخدام المعالج على R2، وP3: أخطاء CRC على `R2 Gi0/1` | مؤشران على R2 |
| 3 | Device 360 لـ R2 | الدرجة 3: مؤشر المعالج 3 والذاكرة 9 والواجهات 6 | الدرجة تساوي أدنى مؤشر (المعالج) |
| 4 | Client 360 لعميل متأثر | انضمام ناجح وعنوان من DHCP، لكن تطبيق HTTPS فاشل | ليست مشكلة انضمام |
| 5 | Path Trace من العميل إلى `10.0.100.80` TCP 443 | المسار يعبر R2 ثم R1، وقائمة على R1 `Gi0/2` تمنع الحركة | السبب الحقيقي قائمة وصول عُدلت صباحاً |
| 6 | Command Runner على R1 | `show ip access-lists WAN-IN` يبين عداد رفض يزيد | تأكيد ثم تصحيح القائمة (القسم 3.2.a) |
| 7 | الرجوع بالزمن في Device 360 لـ R2 | ارتفاع المعالج قائم منذ أيام قبل الشكوى | مشكلة مستقلة لا تفسر الشكوى، تُتابع منفصلة |

ثم تُفحص أخطاء CRC على `Gi0/1` في R2 مشكلةً مستقلة في الطبقة الأولى (كابل أو منفذ).

```mermaid
flowchart LR
  D["الأجهزة: SNMP وSyslog وNetFlow وTelemetry وSSH"] --> C["Catalyst Center: الجمع والربط"]
  W["WLC ونقاط الوصول وISE"] --> C
  C --> H["درجات الصحة: الشبكة والأجهزة والعملاء والتطبيقات"]
  C --> I["المشكلات: الأولوية والأثر والسبب المقترح"]
  H --> T["أدوات: 360 وPath Trace وCommand Runner والرجوع بالزمن"]
  I --> T
  T --> F["الإصلاح على الجهاز"]
```

#### الأخطاء الشائعة

- **جهاز بلا درجة صحة (رمادي)** لأن بيانات اعتماد SNMP أو SSH خاطئة، أو الجهاز غير قابل للوصول من المنصة، فيُفسَّر خطأً على أنه سليم.
- **عدم ضبط القياس عن بعد على الجهاز** (وجهة Syslog وNetFlow وSNMP نحو المنصة)، فتظهر الصحة ناقصة والمشكلات غائبة.
- **فرق الساعة** بين الأجهزة والمنصة، فتظهر الأحداث في غير موضعها على الخط الزمني. NTP ضروري هنا أيضاً.
- **قوائم وصول أو CoPP** تمنع حركة المنصة إلى الأجهزة أو حركة القياس منها.
- **الاعتماد على الدرجة العامة** وإهمال المؤشر الأدنى الذي حددها.
- **الخلط بين صحة الشبكة (نسبة الأجهزة السليمة) وصحة العملاء.**

#### استكشاف الأعطال

1. ابدأ بلوحة صحة الشبكة لتحديد الفئة والموقع المتأثرين، ثم قائمة المشكلات المرتبة حسب الأولوية.
2. افتح Device 360 للجهاز المشكوك فيه، وحدد المؤشر الأدنى، ثم تحقق منه على الجهاز بأوامر `show` المعتادة أو عبر Command Runner.
3. لمشكلات مستخدم: Client 360 يحدد في أي مرحلة يفشل (الارتباط أو المصادقة أو DHCP أو التطبيق).
4. لمشكلات وصول بين نقطتين: Path Trace يكشف القوائم والواجهات على المسار.
5. إن كان الجهاز رمادياً: تحقق من حالته في المخزون، ومن بيانات الاعتماد، ومن الوصول بين المنصة والجهاز، ومن إعداد Syslog وSNMP وNetFlow على الجهاز.
6. للمشكلات المتقطعة: الرجوع بالزمن إلى وقت حدوثها.

#### نقاط مهمة للامتحان

- الضمان يجمع SNMP وSyslog وNetFlow والقياس المتدفق وبيانات الوايرلس وISE، ويحولها إلى درجات صحة ومشكلات.
- درجات الصحة من 1 إلى 10: الجيدة 8–10، والمقبولة 4–7، والسيئة 1–3، والرمادي يعني لا بيانات.
- درجة صحة الجهاز تساوي أدنى درجة بين مؤشراته (المعالج والذاكرة والواجهات والوصول وغيرها).
- صحة الشبكة نسبة الأجهزة السليمة، وتُعرض حسب الفئة والموقع.
- Path Trace لتتبع مسار بين نقطتين وكشف القوائم، وصفحات 360 لكل جهاز وعميل وتطبيق، وCommand Runner لجمع المخرجات.
- الجهاز يجب أن يكون مُداراً وقابلاً للوصول وببيانات اعتماد صحيحة حتى تظهر صحته.

#### أسئلة مراجعة

1. جهاز في Device 360 مؤشراته: المعالج 9، والذاكرة 8، والواجهات 2، والوصول 10. ما درجة صحته، وأين تبحث؟
   <details><summary>الإجابة</summary>درجته 2 لأنها تساوي أدنى المؤشرات، فتبحث في الواجهات: الأخطاء، والانقطاعات، والاستخدام، بالأوامر `show interfaces` على الجهاز أو من صفحة الجهاز.</details>
2. ثلاثة سويتشات جديدة تظهر رمادية دون أي درجة صحة. ما الذي تفحصه؟
   <details><summary>الإجابة</summary>حالتها في المخزون (هل هي مُدارة أم غير قابلة للوصول)، وصحة بيانات اعتماد SNMP وSSH، والوصول بين المنصة والسويتشات، وهل دُفع إليها إعداد القياس عن بعد (Syslog وSNMP وNetFlow).</details>
3. مستخدم لاسلكي يشكو من فشل الاتصال صباحاً بشكل متقطع. أي أداتين تستخدم أولاً؟
   <details><summary>الإجابة</summary>Client 360 لمعرفة المرحلة التي يفشل فيها (ارتباط أو مصادقة أو DHCP)، مع الرجوع بالزمن إلى وقت الحدوث، لأن المشكلة متقطعة وقد لا تظهر الآن.</details>
4. عملاء موقع يصلون إلى الإنترنت لكنهم لا يصلون إلى خادم داخلي على منفذ محدد. أي أداة تحدد بسرعة جهاز المسار المسؤول؟
   <details><summary>الإجابة</summary>Path Trace بين العميل والخادم مع تحديد البروتوكول والمنفذ، فهي تعرض المسار وتشير إلى القوائم التي تمنع الحركة على الأجهزة في الطريق.</details>
5. صحة الشبكة 90% لكن صحة العملاء اللاسلكيين 40%. ماذا يعني ذلك؟
   <details><summary>الإجابة</summary>معظم الأجهزة سليمة من حيث مؤشراتها، لكن العملاء يعانون، فالمشكلة غالباً في الانضمام (المصادقة أو DHCP أو التغطية والتداخل) لا في صحة البنية. Client 360 وتصنيف مراحل الانضمام يحددان السبب.</details>

#### اللابات وبنك الأسئلة

- لا يوجد في المستودع لاب عملي لـ DNA Center أو Catalyst Center لأنه يحتاج إلى منصة حقيقية أو مختبر Cisco عن بعد. الأقرب [لاب ENCOR 20-01: الضمان: IP SLA وFlexible NetFlow وSNMPv3 والقياس عن بعد](../../../ccnp-enterprise/encor/20-network-assurance/labs/encor-lab-20-01-assurance-netflow-sla-telemetry/README.md) — المستوى المتقدم، لأنه يبني مصادر البيانات التي يعتمد عليها الضمان.
- لا يوجد بعد بنك أسئلة خاص بموضوعات ENARSI في المستودع.
- [وحدة ENCOR 20: ضمان الشبكة](../../../ccnp-enterprise/encor/20-network-assurance/README.md) للشرح بالإنجليزية.
- [القسم L3.9 في الجزء القديم من كتاب CCNA: APIC-EM وPath Trace وما حل محلهما](../ccna-200-301-v1.1/L3-legacy-wan-management.md#legacy-apic-em)، و[القسم 4.6 في هذا الكتاب: NetFlow](#topic-4.6).
