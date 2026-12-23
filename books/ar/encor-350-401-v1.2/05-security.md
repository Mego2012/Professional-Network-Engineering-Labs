## الفصل 5 — الأمان (Security)

يغطي هذا الفصل المجال الرسمي 5.0، ووزنه 20% من الامتحان، وهو ثاني أثقل المجالات بعد البنية التحتية. يبدأ الفصل من الجهاز نفسه: من يحق له الدخول إلى الـ Router أو الـ Switch، ومن أين، وبأي صلاحيات (الخطوط والمستخدمون المحليون ثم AAA). ثم ينتقل إلى حماية البنية التحتية من الحركة العابرة والحركة الموجهة إلى المعالج (قوائم ACL وCoPP)، ثم إلى أمان الـ APIs REST التي صارت باباً جديداً لإدارة الشبكة، وينتهي بمكونات التصميم الأمني الشامل: الدفاع ضد التهديدات، وأمان الأجهزة الطرفية، والـ Firewall من الجيل التالي، وTrustSec وMACsec.

لاحظ أن إصدار المخطط 1.2 حذف أمان الشبكات اللاسلكية الذي كان بنداً مستقلاً في الإصدار 1.1، فلم يعد له قسم هنا، لكن مفاهيم 802.1X وRADIUS التي تشرحها أقسام هذا الفصل هي نفسها أساس WPA2/WPA3 Enterprise. الفصل مكتوب على مستوى CCNP: نفترض أنك تعرف أساسيات CCNA (كلمات المرور المحلية وACL ومفهوم AAA)، ونبني عليها التصميم والتشغيل واستكشاف الأعطال.

<a id="topic-5.1.a"></a>
### 5.1.a — الخطوط والمصادقة بالمستخدمين المحليين (Lines and local user authentication)

#### الشرح

الهدف الرسمي 5.1 هو «إعداد التحكم في الوصول إلى الجهاز والتحقق منه» (Configure and verify device access control)، والبند الأول منه يتناول طريقة الدخول الأساسية التي لا تعتمد على أي Server خارجي: **الخطوط (Lines)** و**قاعدة المستخدمين المحلية (Local user database)**. هذه الطريقة ليست للمختبرات فقط؛ ففي أي تصميم احترافي يبقى حساب محلي واحد على الأقل خطةً احتياطية عندما يتعطل AAA Server.

**أنواع الخطوط في Cisco IOS XE:**

| الخط | الاستخدام | ملاحظات |
|---|---|---|
| `line console 0` | الدخول المباشر بـ Cable الـ Console | يبقى متاحاً حتى لو انقطعت الشبكة، لذلك يجب حمايته دائماً |
| `line aux 0` | Port مساعد (قديماً لمودم) | غير موجود على كثير من الأجهزة الحديثة؛ إن وُجد فأغلقه بـ `no exec` إن لم يُستخدم |
| `line vty 0 4` وما بعدها | الـ Sessions الافتراضية عبر الشبكة (SSH أو Telnet) | عدد الخطوط المتاحة يختلف حسب المنصة، ويجب أن تكون الإعدادات متطابقة على كل مجموعات VTY |

**طرق المصادقة على الخط** (قبل تفعيل `aaa new-model`):

- `login` مع `password <كلمة>`: كلمة مرور واحدة مشتركة على الخط، بلا اسم مستخدم ولا محاسبة فردية. لا تصلح لبيئة إنتاج.
- `login local`: يطلب اسم مستخدم وكلمة مرور من قاعدة المستخدمين المحلية المعرفة بالأمر `username`. كل مسؤول يدخل باسمه، فتظهر هويته في `show users` وفي السجلات.
- `no login`: دخول بلا مصادقة، ولا يُقبل إلا في مختبر معزول.

بعد تفعيل `aaa new-model` يتجاهل الجهاز `login local` ويعتمد على قوائم الطرق (Method lists) في AAA، وهو موضوع القسم التالي 5.1.b.

**تخزين كلمات المرور وأنواعها (Password types):** يحدد رقم النوع خوارزمية التخزين في ملف الإعداد:

| النوع | الخوارزمية | التقييم |
|---|---|---|
| 0 | نص واضح | مرفوض |
| 7 | تشفير Cisco عكسي ضعيف (يُنتج بـ `service password-encryption`) | يُكسر فوراً، يُستخدم فقط لإخفاء الكلمة عن النظر |
| 5 | MD5 مع ملح (Salt) | قديم وضعيف أمام الهجمات الحديثة |
| 8 | PBKDF2 مع SHA-256 | جيد |
| 9 | scrypt | الموصى به حالياً |

لذلك نكتب `enable algorithm-type scrypt secret ...` و`username ... algorithm-type scrypt secret ...` بدلاً من `enable password` و`username ... password`. والأمر `service password-encryption` لا يحسّن إلا الكلمات المخزنة بالنوع 0 فيحولها إلى النوع 7، ولا يمس كلمات `secret`.

**مستويات الصلاحية (Privilege levels):** يملك IOS ستة عشر مستوى من 0 إلى 15. المستوى 1 هو وضع المستخدم (User EXEC) والمستوى 15 هو الوضع المميز الكامل (Privileged EXEC). يمكن تعريف مستخدم بمستوى ثابت (`username op privilege 5 ...`) ونقل أوامر معينة إلى مستوى أدنى (`privilege exec level 5 show running-config`)، فيدخل المستخدم مباشرة إلى المستوى المحدد. هذا التخصيص المحلي محدود ويصعب صيانته على عشرات الأجهزة؛ لذلك يُفضَّل في المؤسسات تفويض الأوامر مركزياً عبر TACACS+.

**تقوية الخطوط (Line hardening):** مجموعة إعدادات تُطبق معاً:

- `transport input ssh` على خطوط VTY لمنع Telnet الذي ينقل الكلمات نصاً واضحاً.
- SSH الإصدار 2 (`ip ssh version 2`) ويتطلب زوج مفاتيح RSA؛ وإنشاء المفاتيح يحتاج اسم Host `hostname` واسم نطاق `ip domain name`، والطول الموصى به 2048 بت أو أكثر.
- `access-class <ACL> in` لتقييد عناوين المصدر المسموح لها بفتح Session إدارة.
- `exec-timeout` لإنهاء الـ Session الخاملة (القيمة الافتراضية 10 دقائق)، و`exec-timeout 0 0` يلغي الـ Timeout وهو خطأ أمني.
- الحماية من التخمين (Login enhancements): `login block-for 120 attempts 5 within 60` يوقف قبول محاولات الدخول 120 ثانية إذا فشلت 5 محاولات خلال 60 ثانية (وضع الصمت Quiet mode)، ويمكن استثناء شبكة الإدارة بالأمر `login quiet-mode access-class`. ويضاف `login on-failure log` و`login on-success log` لتسجيل المحاولات.
- `security passwords min-length` لفرض حد أدنى لطول الكلمات الجديدة.

```mermaid
flowchart TD
    A["طلب دخول إلى الجهاز"] --> B{"أي خط؟"}
    B -->|"Console"| C["line con 0<br/>login local"]
    B -->|"VTY"| D{"access-class يسمح بالمصدر؟"}
    D -->|"لا"| X["رفض الاتصال"]
    D -->|"نعم"| E{"transport input ssh؟"}
    E -->|"Telnet"| X
    E -->|"SSH v2"| F["login local: مطابقة username/secret"]
    C --> G{"المصادقة ناجحة؟"}
    F --> G
    G -->|"لا"| H["عداد login block-for"]
    G -->|"نعم"| I["الدخول بمستوى الصلاحية المحدد للمستخدم"]
```

#### مثال عملي

المطلوب على الـ Router `R1`: حسابان محليان (مسؤول كامل ومشغل بصلاحية محدودة)، وSSH فقط من شبكة الإدارة `10.0.100.0/24`، وحماية من التخمين، وTimeout خمول 10 دقائق.

```text
R1(config)# hostname R1
R1(config)# ip domain name corp.example.com
R1(config)# crypto key generate rsa modulus 2048 label R1-SSH
R1(config)# ip ssh version 2
R1(config)# ip ssh rsa keypair-name R1-SSH
R1(config)# security passwords min-length 12
R1(config)# enable algorithm-type scrypt secret CHANGE_ME_LAB_ONLY
R1(config)# username netadmin privilege 15 algorithm-type scrypt secret CHANGE_ME_LAB_ONLY
R1(config)# username noc privilege 5 algorithm-type scrypt secret CHANGE_ME_LAB_ONLY
R1(config)# privilege exec level 5 show ip interface brief
R1(config)# ip access-list standard MGMT-ONLY
R1(config-std-nacl)# permit 10.0.100.0 0.0.0.255
R1(config-std-nacl)# deny any log
R1(config-std-nacl)# exit
R1(config)# login block-for 120 attempts 5 within 60
R1(config)# login quiet-mode access-class MGMT-ONLY
R1(config)# login on-failure log
R1(config)# line con 0
R1(config-line)# login local
R1(config-line)# exec-timeout 10 0
R1(config-line)# line vty 0 4
R1(config-line)# access-class MGMT-ONLY in
R1(config-line)# login local
R1(config-line)# transport input ssh
R1(config-line)# exec-timeout 10 0
```

التحقق (مخرجات تمثيلية):

```text
R1# show ip ssh
SSH Enabled - version 2.0
Authentication methods:publickey,keyboard-interactive,password
Authentication timeout: 120 secs; Authentication retries: 3
R1# show users
    Line       User       Host(s)              Idle       Location
*   1 vty 0    netadmin   idle                 00:00:00   10.0.100.15
R1# show running-config | include username
username netadmin privilege 15 secret 9 $9$<hash>
username noc privilege 5 secret 9 $9$<hash>
```

لاحظ أن الكلمة تظهر بالنوع 9 في الإعداد، ولا تظهر بصيغتها الأصلية أبداً. وعند دخول المستخدم `noc` يكون في المستوى 5 مباشرة، فيستطيع تنفيذ `show ip interface brief` ولا يستطيع `configure terminal`.

#### الأخطاء الشائعة

- **إنشاء المستخدمين قبل `login local` أو العكس دون اختبار:** إذا كتبت `login local` على VTY ولا يوجد أي `username`، فلن يدخل أحد. اختبر دائماً من Session ثانية قبل إغلاق الـ Session الحالية.
- **استخدام `password` بدلاً من `secret`:** حتى مع `service password-encryption` تبقى الكلمة بالنوع 7 القابل للعكس.
- **نسيان بعض خطوط VTY:** حماية `line vty 0 4` وترك `line vty 5 15` بلا `access-class` أو بـ `transport input telnet` يفتح ثغرة.
- **فشل إنشاء مفاتيح RSA** بسبب غياب `ip domain name`، فلا يعمل SSH.
- **مستوى صلاحية مخصص بلا تخطيط:** نقل `show running-config` إلى مستوى أدنى لا يُظهر للمستخدم إلا ما يستطيع تعديله، فيظن المشغل أن الإعداد ناقص.
- **`exec-timeout 0 0`** على الـ Console أو VTY يترك Sessions مفتوحة إلى ما لا نهاية.

#### استكشاف الأعطال

1. **SSH لا يتصل:** تحقق بـ `show ip ssh` من أن الإصدار 2 مفعل وأن المفاتيح موجودة (`show crypto key mypubkey rsa`). ثم راجع `transport input` على الخطوط.
2. **الاتصال يُرفض فوراً:** راجع `show ip access-lists MGMT-ONLY` ولاحظ عداد قاعدة `deny`، فغالباً المصدر خارج شبكة الإدارة.
3. **الجهاز لا يقبل أي محاولة دخول:** قد يكون في وضع الصمت؛ `show login` يعرض الحالة والوقت المتبقي، و`show login failures` يعرض المحاولات الفاشلة ومصادرها.
4. **المستخدم يدخل بمستوى غير متوقع:** `show privilege` يعرض المستوى الحالي، وراجع تعريف `username` و`privilege exec level`.
5. **عدد الـ Sessions المسموح به نفد:** `show line` و`show users` يكشفان الخطوط المشغولة، و`clear line vty <n>` يحرر خطاً عالقاً.

#### نقاط مهمة للامتحان

- `login local` يستخدم قاعدة `username` المحلية، و`login` مع `password` يستخدم كلمة الخط فقط؛ وبعد `aaa new-model` تحكم قوائم AAA.
- النوع 9 (scrypt) هو الأقوى، والنوع 8 جيد، والنوع 7 قابل للعكس، و`service password-encryption` ينتج النوع 7 فقط.
- SSH يحتاج `hostname` و`ip domain name` ومفاتيح RSA، و`ip ssh version 2` لفرض الإصدار الثاني.
- `access-class` على VTY لتقييد المصدر، و`transport input ssh` لمنع Telnet.
- مستويات الصلاحية من 0 إلى 15، والافتراضي للمستخدم العادي 1 وللوضع المميز 15.
- `login block-for` يحمي من التخمين ويدخل الجهاز في وضع الصمت.

#### أسئلة مراجعة

1. مسؤول أضاف `login local` على `line vty 0 15` ثم أغلق جلسته، فلم يعد أحد قادراً على الدخول عبر SSH رغم صحة الكلمات. ما أول شيء تتحقق منه؟
   <details><summary>الإجابة</summary>تحقق من وجود حسابات `username` على الجهاز أصلاً، ثم من أن `aaa new-model` غير مفعل (لأنه إذا كان مفعلاً تُتجاهل `login local` وتُطبق قائمة AAA الافتراضية). وتحقق أيضاً من `transport input` ومن مفاتيح RSA.</details>
2. وجدت في ملف الإعداد السطر `username ops password 7 0822455D0A16`. ما مشكلته وما البديل؟
   <details><summary>الإجابة</summary>النوع 7 تشفير عكسي ضعيف يمكن استرجاع الكلمة منه فوراً. البديل `username ops algorithm-type scrypt secret ...` لتخزينها بالنوع 9.</details>
3. تريد أن يتمكن فريق المراقبة من تنفيذ `show ip interface brief` فقط دون الدخول إلى الوضع المميز، وبلا AAA Server. كيف؟
   <details><summary>الإجابة</summary>تعريف مستخدم بمستوى صلاحية وسيط مثل `username noc privilege 5 ...` ثم نقل الأمر إلى ذلك المستوى بـ `privilege exec level 5 show ip interface brief`.</details>
4. بعد أن تعرض الـ Router لهجوم تخمين، صار المسؤولون أنفسهم لا يستطيعون الدخول لدقيقتين. كيف تمنع ذلك دون إلغاء الحماية؟
   <details><summary>الإجابة</summary>باستثناء شبكة الإدارة من وضع الصمت بالأمر `login quiet-mode access-class <ACL>`، فتبقى المحاولات من الشبكة المسموح بها مقبولة أثناء الحجب.</details>
5. لماذا يُنصح بالإبقاء على حساب محلي واحد على الأقل حتى في شبكة تستخدم TACACS+ بالكامل؟
   <details><summary>الإجابة</summary>لأنه خطة احتياطية: إذا تعطل Server TACACS+ أو انقطع الطريق إليه، تنتقل قائمة الطرق إلى `local` فيستطيع المسؤول الدخول وإصلاح العطل.</details>

#### اللابات وبنك الأسئلة

- [Lab 14-01: أمان البنية التحتية — AAA وiACL وCoPP وuRPF و802.1X/MAB](../../../ccnp-enterprise/encor/14-network-security/labs/encor-lab-14-01-infrastructure-security/README.md) — المستوى المتقدم.
- [وحدة ENCOR 14: أمان الشبكة والتحكم في الوصول إلى الأجهزة](../../../ccnp-enterprise/encor/14-network-security/README.md) للشرح الكامل بالإنجليزية.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/encor-350-401-v1.2/5.1.a.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).
- للمراجعة من مستوى CCNA: [القسم 5.3 في كتاب CCNA: كلمات المرور المحلية](../ccna-200-301-v1.1/05-security-fundamentals.md#topic-5.3).

<a id="topic-5.1.b"></a>
### 5.1.b — المصادقة والتفويض باستخدام AAA (Authentication and authorization using AAA)

#### الشرح

**AAA** Frame من ثلاث وظائف: **المصادقة (Authentication)** تجيب عن «من أنت؟»، و**التفويض (Authorization)** يجيب عن «ماذا يُسمح لك أن تفعل؟»، و**المحاسبة (Accounting)** تسجل «ماذا فعلت ومتى؟». ونص البند الرسمي يذكر المصادقة والتفويض صراحة، لكن المحاسبة تأتي معهما في كل تصميم حقيقي لأنها مصدر سجل التدقيق.

**التفعيل وقوائم الطرق (Method lists):** يبدأ كل شيء بالأمر `aaa new-model`، وبعده يصبح سلوك الدخول محكوماً بقوائم طرق. القائمة اسم (أو `default`) يحمل ترتيباً من الطرق، مثل `group TAC-GRP local`. يجرب الجهاز الطريقة الأولى؛ فإذا **لم تُجب** (خطأ: الـ Server غير متاح أو انتهت الـ Timeout) ينتقل إلى التالية. أما إذا أجاب الـ Server **بالرفض (Reject)** فينتهي الأمر بالرفض ولا يجرَّب `local`. هذه نقطة أساسية في الامتحان وفي التشغيل.

القائمة `default` تُطبق تلقائياً على كل الخطوط التي لم يُحدد لها اسم، أما القائمة المسماة فلا تعمل إلا إذا رُبطت بالخط (`login authentication <name>` تحت `line`). ومن الممارسات الجيدة إعطاء الـ Console قائمة منفصلة تعتمد `local` فقط، لتبقى طريق نجاة إذا أخطأت في قائمة VTY.

**أنواع المصادقة والتفويض والمحاسبة الشائعة:**

| النوع | الأمر | الغرض |
|---|---|---|
| مصادقة الدخول | `aaa authentication login` | من يدخل إلى الخطوط |
| مصادقة enable | `aaa authentication enable` | من ينتقل إلى الوضع المميز |
| مصادقة الوصول الشبكي | `aaa authentication dot1x` | 802.1X على الـ Ports |
| تفويض EXEC | `aaa authorization exec` | هل يحصل المستخدم على Shell وبأي مستوى صلاحية (من سمة `priv-lvl`) |
| تفويض الأوامر | `aaa authorization commands <level>` | كل أمر من مستوى معين يُرسل للـ Server ليقرر |
| تفويض الشبكة | `aaa authorization network` | سمات الوصول الشبكي (VLAN، ACL قابلة للتنزيل) |
| محاسبة | `aaa accounting exec/commands/network` | سجل البداية والنهاية والأوامر المنفذة |

**RADIUS مقابل TACACS+:**

| الخاصية | RADIUS | TACACS+ |
|---|---|---|
| النقل | UDP، الـ Ports 1812/1813 (القديمة 1645/1646) | TCP الـ Port 49 |
| التشفير | كلمة المرور فقط | جسم الرسالة كاملاً |
| فصل الوظائف | المصادقة والتفويض معاً في Access-Accept | المصادقة والتفويض والمحاسبة تبادلات منفصلة |
| تفويض كل أمر | غير مدعوم عملياً | مدعوم مع محاسبة كل أمر |
| الاستخدام المعتاد | الوصول الشبكي: 802.1X وVPN والـ Wireless | إدارة الأجهزة: دخول CLI والتحكم في الأوامر |
| المعيار | مفتوح (RFC 2865/2866) | من Cisco في الأصل، ووُثق في RFC 8907 |

القاعدة العملية: **TACACS+ لإدارة الأجهزة (Device administration)، وRADIUS للوصول الشبكي (Network access)**. وServer Cisco ISE يقدم الاثنين.

**التفويض بالتفصيل:** في TACACS+ يرسل الجهاز بعد نجاح المصادقة طلب تفويض لخدمة `shell`، فيرد الـ Server بسمات مثل `priv-lvl=15`. ثم إذا فُعل `aaa authorization commands 15` يُرسل كل أمر في المستوى 15 إلى الـ Server قبل تنفيذه، فيستطيع الـ Server السماح بـ `show` ورفض `reload` مثلاً. وفي RADIUS يُمرَّر مستوى الصلاحية عادة بالسمة `cisco-av-pair` بقيمة `shell:priv-lvl=15` ضمن Access-Accept.

الكلمة `if-authenticated` في آخر قائمة التفويض تعني: إذا لم يُجب الـ Server، اسمح للمستخدم الذي نجحت مصادقته. وتُستخدم بحذر لأنها تمنح الصلاحية دون فحص عند انقطاع الـ Server.

**المصدر والمجموعات:** تُعرّف الـ Servers بأسمائها (`tacacs server` و`radius server`) ثم تُجمع في مجموعات (`aaa group server`) لتُذكر في القوائم. ويجب تثبيت عنوان المصدر (`ip tacacs source-interface Loopback0` أو تحت المجموعة) لأن الـ Server يتعرف على الجهاز (NAS/Network device) بعنوانه، وإذا خرجت الـ Packages من Interface أخرى يرفضها الـ Server.

```mermaid
sequenceDiagram
    participant A as المسؤول
    participant R as R1 (NAS)
    participant T as TACACS+ 10.0.100.20
    A->>R: SSH باسم alice
    R->>T: Authentication START
    T-->>R: GETPASS
    R->>T: CONTINUE (كلمة المرور)
    T-->>R: PASS
    R->>T: Authorization service=shell
    T-->>R: PASS_ADD priv-lvl=15
    A->>R: reload
    R->>T: Authorization cmd=reload
    T-->>R: FAIL
    R-->>A: Command authorization failed
    R->>T: Accounting STOP (سجل لكل أمر منفذ)
```

#### مثال عملي

المطلوب: دخول المسؤولين عبر TACACS+ مع رجوع إلى الحسابات المحلية عند تعطل الـ Server، وتفويض أوامر المستوى 15 ومحاسبتها، والـ Console محلي دائماً.

```text
R1(config)# aaa new-model
R1(config)# tacacs server TAC1
R1(config-server-tacacs)# address ipv4 10.0.100.20
R1(config-server-tacacs)# key CHANGE_ME_LAB_ONLY
R1(config-server-tacacs)# timeout 5
R1(config-server-tacacs)# exit
R1(config)# aaa group server tacacs+ TAC-GRP
R1(config-sg-tacacs+)# server name TAC1
R1(config-sg-tacacs+)# ip tacacs source-interface Loopback0
R1(config-sg-tacacs+)# exit
R1(config)# aaa authentication login CONSOLE local
R1(config)# aaa authentication login VTY-AUTH group TAC-GRP local
R1(config)# aaa authorization exec VTY-AUTH group TAC-GRP local if-authenticated
R1(config)# aaa authorization commands 15 VTY-AUTH group TAC-GRP local if-authenticated
R1(config)# aaa accounting exec VTY-ACCT start-stop group TAC-GRP
R1(config)# aaa accounting commands 15 VTY-ACCT start-stop group TAC-GRP
R1(config)# line con 0
R1(config-line)# login authentication CONSOLE
R1(config-line)# line vty 0 4
R1(config-line)# login authentication VTY-AUTH
R1(config-line)# authorization exec VTY-AUTH
R1(config-line)# authorization commands 15 VTY-AUTH
R1(config-line)# accounting exec VTY-ACCT
R1(config-line)# accounting commands 15 VTY-ACCT
```

التحقق (مخرجات تمثيلية مختصرة):

```text
R1# show tacacs
Tacacs+ Server - public  :
               Server name: TAC1
            Server address: 10.0.100.20
               Server port: 49
              Socket opens:         12
             Socket closes:         12
               Total Packets Sent:  48
               Total Packets Recv:  48
R1# show aaa servers | include TACACS|State
TACACS+: id 1, priority 1, host 10.0.100.20, auth-port 49
     State: current UP, duration 3600s, previous duration 0s
```

اختبار سير العمل كاملاً: سجّل الدخول من Session ثانية بحساب TACACS+، ونفّذ أمراً مسموحاً وآخر ممنوعاً، ثم أوقف الوصول إلى الـ Server مؤقتاً وتأكد من أن الحساب المحلي يعمل.

#### الأخطاء الشائعة

- **توقع أن `local` يُجرَّب بعد رفض الـ Server:** الانتقال يحدث عند الخطأ فقط، فالحساب المحلي لا يدخل إذا كان الـ Server متاحاً ويرفضه.
- **تفعيل `aaa authorization commands` دون اختبار:** إذا لم يكن الـ Server معداً للأوامر يُرفض كل أمر، حتى `configure terminal`، ويُغلق المسؤول على نفسه. ابدأ بـ Session احتياطية مفتوحة.
- **قائمة مسماة غير مربوطة بالخط** فلا تعمل، أو قائمة `default` تشمل الـ Console دون قصد.
- **عنوان المصدر خاطئ:** الـ Server يرى الطلب من عنوان غير معرف فيرفضه أو يتجاهله.
- **المفتاح المشترك (Shared secret) غير متطابق** بين الجهاز والـ Server: في RADIUS لا يستطيع الـ Server فك حقل كلمة المرور بشكل صحيح فيبدو الأمر ككلمة مرور خاطئة أو يسجل الـ Server خطأ في المفتاح المشترك، ويرفض الجهاز ردود الـ Server لفشل التحقق من Response Authenticator؛ وفي TACACS+ يفشل فك تشفير جسم الرسالة.
- **استخدام RADIUS لتفويض الأوامر:** لا يقدم تفويض كل أمر كما يفعل TACACS+.

#### استكشاف الأعطال

1. `show aaa servers` يعرض حالة كل Server (UP/DEAD) وعدد الطلبات والردود والمهلات.
2. `test aaa group TAC-GRP <user> <password> legacy` يختبر المصادقة مع الـ Server دون تسجيل دخول فعلي (الصيغة الدقيقة للخيار الأخير تختلف حسب الإصدار ونوع الـ Server).
3. `debug aaa authentication` و`debug aaa authorization` و`debug tacacs` (أو `debug radius`) تُظهر أي طريقة جُربت وما الرد. شغّلها مع `terminal monitor` لفترة قصيرة.
4. راجع سجلات الـ Server (في ISE: TACACS Live Logs أو RADIUS Live Logs) لمعرفة سبب الرفض: مستخدم غير موجود، أو جهاز غير معرف، أو Policy لا تطابق.
5. إذا كانت المصادقة تنجح والأوامر تُرفض، فالمشكلة في مجموعة أوامر (Command set) على الـ Server أو في `priv-lvl` الممنوح.

#### نقاط مهمة للامتحان

- `aaa new-model` يفعّل AAA ويجعل قوائم الطرق تحكم الدخول بدلاً من `login local`.
- الانتقال إلى الطريقة التالية يحدث عند **الخطأ** فقط، لا عند **الرفض**.
- TACACS+ على TCP 49 ويشفر الرسالة كلها ويفصل الوظائف الثلاث ويدعم تفويض الأوامر؛ RADIUS على UDP 1812/1813 ويشفر كلمة المرور فقط.
- `default` تُطبق تلقائياً، والقائمة المسماة تحتاج ربطاً بالخط.
- `aaa authorization exec` يحدد الحصول على Shell ومستوى الصلاحية، و`aaa authorization commands 15` يفحص كل أمر في المستوى 15.
- `if-authenticated` يسمح بالتفويض عند تعذر الوصول إلى الـ Server لمن نجحت مصادقته.

#### أسئلة مراجعة

1. قائمة الطرق هي `group TAC-GRP local`. المستخدم `bob` موجود محلياً فقط وليس على Server TACACS+ الذي يعمل بشكل طبيعي. هل يستطيع الدخول؟
   <details><summary>الإجابة</summary>لا. الـ Server متاح ويرد بالرفض لأن المستخدم غير موجود فيه، والرفض ينهي المحاولة؛ لا يُجرَّب `local` إلا عند خطأ أو Timeout.</details>
2. تريد منع المسؤولين المبتدئين من تنفيذ `reload` و`write erase` مع السماح لهم بباقي أوامر المستوى 15. أي بروتوكول وأي أمر تستخدم؟
   <details><summary>الإجابة</summary>TACACS+ مع `aaa authorization commands 15 <list> group <TAC-GRP> ...`، وعلى الـ Server مجموعة أوامر ترفض هذين الأمرين لهذه المجموعة من المستخدمين.</details>
3. بعد تفعيل AAA عمل الدخول عبر SSH بحسابات الـ Server، لكن الـ Console صار يطلب الـ Server أيضاً، وعند انقطاع الشبكة لم يدخل أحد. ما الخطأ في التصميم؟
   <details><summary>الإجابة</summary>استُخدمت قائمة `default` تعتمد على الـ Server فطُبقت على الـ Console، أو لم تتضمن `local`. الحل قائمة منفصلة للـ Console مثل `aaa authentication login CONSOLE local` وربطها بـ `line con 0`.</details>
4. RADIUS Server يسجل محاولات الدخول من العنوان `192.0.2.1` بينما الجهاز معرف لديه بعنوان Loopback `10.255.0.1`، فتُرفض الطلبات. ما الحل؟
   <details><summary>الإجابة</summary>تثبيت عنوان المصدر على Loopback بالأمر `ip radius source-interface Loopback0` (أو تحت مجموعة الـ Servers)، أو تعريف الجهاز على الـ Server بالعنوان الصحيح.</details>
5. لماذا لا يكفي RADIUS لتسجيل كل أمر ينفذه المسؤول على الـ Router؟
   <details><summary>الإجابة</summary>لأن محاسبة الأوامر وتفويضها أمراً أمراً من خصائص TACACS+ الذي يفصل الوظائف ويرسل كل أمر في تبادل خاص؛ أما RADIUS فيدمج المصادقة والتفويض في رد واحد ولا يدعم تفويض كل أمر عملياً.</details>

#### اللابات وبنك الأسئلة

- [Lab 14-01: أمان البنية التحتية — AAA وiACL وCoPP وuRPF و802.1X/MAB](../../../ccnp-enterprise/encor/14-network-security/labs/encor-lab-14-01-infrastructure-security/README.md) — المستوى المتقدم.
- [وحدة ENCOR 14: أمان الشبكة](../../../ccnp-enterprise/encor/14-network-security/README.md) للشرح الكامل بالإنجليزية.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/encor-350-401-v1.2/5.1.b.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).
- للمراجعة من مستوى CCNA: [القسم 5.8 في كتاب CCNA: مفاهيم AAA](../ccna-200-301-v1.1/05-security-fundamentals.md#topic-5.8).
- القسم السابق: [5.1.a الخطوط والمستخدمون المحليون](#topic-5.1.a).

<a id="topic-5.2.a"></a>
### 5.2.a — قوائم التحكم بالوصول (ACLs)

#### الشرح

الهدف الرسمي 5.2 هو «إعداد ميزات أمان البنية التحتية والتحقق منها» (Configure and verify infrastructure security features)، وقوائم ACL أولى هذه الميزات. على مستوى CCNA تعلمنا القوائم القياسية والموسعة وقاعدة «أول تطابق ثم رفض ضمني». أما على مستوى CCNP فالسؤال هو: **أين** نضع القائمة في الجهاز وفي الشبكة، و**أي نوع** نستخدم، وكيف نحمي بها البنية التحتية نفسها.

**مراجعة سريعة للمنطق:** تُقارن الـ Packet بالقواعد من الأعلى إلى الأسفل، وأول تطابق ينفذ ويوقف البحث، وفي آخر كل قائمة رفض ضمني (Implicit deny). الـ Wildcard Mask (Wildcard) يحدد البتات المطلوب مطابقتها (0 = طابق، 1 = تجاهل). القياسية (1–99 و1300–1999) تفحص المصدر فقط، والموسعة (100–199 و2000–2699) تفحص البروتوكول والمصدر والوجهة والـ Ports وأعلام TCP. والمسماة (Named) تتيح أرقام تسلسل لإدراج القواعد وحذفها، ويمكن إعادة ترقيمها بالأمر `ip access-list resequence`.

**أنواع القوائم حسب موقع التطبيق في الجهاز:**

| النوع | أين يُطبق | الأمر | ما يُفلتر |
|---|---|---|---|
| RACL (Router ACL) | Interface طبقة ثالثة أو SVI | `ip access-group NAME in/out` | الحركة الموجهة بين الشبكات |
| PACL (Port ACL) | Port طبقة ثانية (access أو trunk) | `ip access-group NAME in` على الـ Port | الحركة الداخلة إلى الـ Port حتى لو بقيت في نفس VLAN؛ دعم الاتجاه الخارج يختلف حسب المنصة |
| VACL (VLAN ACL / VLAN access-map) | VLAN كاملة | `vlan access-map` ثم `vlan filter` | كل الحركة داخل VLAN وفي دخولها وخروجها، بما فيها الحركة بين جهازين في نفس الشبكة |
| VTY ACL | خطوط الإدارة | `access-class NAME in` | من يفتح SSH Session إلى الجهاز |
| IPv6 ACL | Interface | `ipv6 traffic-filter NAME in/out` | دائماً مسماة وموسعة، وفيها قواعد ضمنية تسمح بـ ND قبل الرفض |

ترتيب التقييم على Switch طبقة ثالثة لـ Packet تُوجَّه بين VLANين: PACL الداخلة على الـ Port أولاً، ثم VACL الخاصة بـ VLAN الدخول، ثم RACL الداخلة على SVI الدخول، ثم التوجيه، ثم RACL الخارجة على SVI الخروج، ثم VACL الخاصة بـ VLAN الخروج (ثم PACL الخارجة إن كانت المنصة تدعمها). فإذا رفضت أي مرحلة الـ Packet لا تصل إلى ما بعدها. أما الحركة داخل VLAN واحدة فلا تمر بأي RACL.

**VACL** تختلف في بنيتها: هي خريطة (Access map) بأرقام تسلسل، كل مدخل فيه `match` على ACL و`action forward` أو `action drop`. هنا تعني `permit` في ACL «طابِق» فقط، والقرار يأتي من `action`. وإذا لم تطابق الـ Packet أي مدخل تُرفض، لذلك ينتهي التصميم عادة بمدخل أخير يمرر الباقي.

**قوائم البنية التحتية (Infrastructure ACL – iACL):** قائمة تُطبق داخلة على Interfaces الحافة لحماية عناوين أجهزة الشبكة نفسها، وتُرتب هكذا:

1. **منع الانتحال (Anti-spoofing):** رفض المصادر التي لا يمكن أن تأتي من الخارج: RFC 1918، و`127.0.0.0/8`، و`0.0.0.0/8`، والمتعدد الـ Broadcast كمصدر، وعناوين الشبكة الداخلية نفسها.
2. **السماح بحركة البنية الضرورية** إلى عناوين الـ Routers: BGP من الـ Neighbor المعروف فقط، ورسائل ICMP الضرورية (unreachable وtime-exceeded وecho-reply)، وSSH من Jump host إن لزم.
3. **رفض كل ما عدا ذلك** إذا كان موجهاً إلى عناوين البنية التحتية، مع `log` للرؤية.
4. **السماح بالحركة العابرة** إلى شبكات المستخدمين والـ Servers، لتفحصها بعد ذلك الـ Firewalls.

**مزايا متقدمة في IOS XE:**

- **مجموعات الكائنات (Object groups):** `object-group network` و`object-group service` تجمع العناوين والـ Ports فتصبح القاعدة الواحدة مقروءة وقصيرة.
- **الكلمة `established`** في قاعدة TCP تطابق المقاطع التي فيها علم ACK أو RST، فتسمح بالردود على اتصالات بدأت من الداخل، وهي فلترة غير حالية (Stateless) يسهل خداعها.
- **القوائم المحددة بوقت (Time-based ACLs)** عبر `time-range`.
- **`log` و`log-input`** لتسجيل التطابقات، مع مراعاة أن التسجيل يُعالج في المعالج فيُحدّ معدله.
- القوائم لا تحتفظ بحالة الـ Session؛ لذلك لا تغني عن الـ Firewall الحالي (Stateful) أو Zone-Based Firewall.

```mermaid
flowchart LR
    H1["مضيف في VLAN 10"] --> PACL["PACL على المنفذ<br/>(in)"]
    PACL --> VACL1["VACL لـ VLAN 10"]
    VACL1 --> RACL["RACL على SVI 10 (in)<br/>ثم التوجيه"]
    RACL --> RACL2["RACL على SVI 20 (out)"]
    RACL2 --> VACL2["VACL لـ VLAN 20"]
    VACL2 --> H2["خادم في VLAN 20"]
```

#### مثال عملي

**الجزء الأول — iACL على حافة الإنترنت للـ Router `EDGE1`:** الـ Interface `Gi0/0/0` متصلة بالمزود، والـ Neighbor BGP هو `203.0.113.1`، وعنوان الـ Router `203.0.113.2`، والشبكة العامة للمؤسسة `198.51.100.0/24`.

```text
EDGE1(config)# object-group network BOGONS
EDGE1(config-network-group)# 10.0.0.0 255.0.0.0
EDGE1(config-network-group)# 172.16.0.0 255.240.0.0
EDGE1(config-network-group)# 192.168.0.0 255.255.0.0
EDGE1(config-network-group)# 127.0.0.0 255.0.0.0
EDGE1(config-network-group)# 0.0.0.0 255.0.0.0
EDGE1(config-network-group)# 198.51.100.0 255.255.255.0
EDGE1(config-network-group)# exit
EDGE1(config)# ip access-list extended IACL-IN
EDGE1(config-ext-nacl)# 10 deny ip object-group BOGONS any log
EDGE1(config-ext-nacl)# 20 permit tcp host 203.0.113.1 host 203.0.113.2 eq bgp
EDGE1(config-ext-nacl)# 30 permit tcp host 203.0.113.1 eq bgp host 203.0.113.2
EDGE1(config-ext-nacl)# 40 permit icmp any host 203.0.113.2 echo-reply
EDGE1(config-ext-nacl)# 50 permit icmp any host 203.0.113.2 unreachable
EDGE1(config-ext-nacl)# 60 permit icmp any host 203.0.113.2 time-exceeded
EDGE1(config-ext-nacl)# 70 deny ip any host 203.0.113.2 log
EDGE1(config-ext-nacl)# 80 permit ip any 198.51.100.0 0.0.0.255
EDGE1(config-ext-nacl)# exit
EDGE1(config)# interface GigabitEthernet0/0/0
EDGE1(config-if)# ip access-group IACL-IN in
```

القاعدتان 20 و30 تسمحان بـ BGP Session في الاتجاهين (من يبدأ الاتصال قد يكون أي طرف). والقاعدة 80 هي الحركة العابرة؛ وكل ما لم يطابق يُرفض ضمنياً.

**الجزء الثاني — VACL على Switch التوزيع `DSW1`:** منع كاميرات VLAN 30 من التحدث إلى بعضها مباشرة (حماية من الانتشار الجانبي)، مع السماح بباقي الحركة.

```text
DSW1(config)# ip access-list extended CAM-TO-CAM
DSW1(config-ext-nacl)# permit ip 10.30.0.0 0.0.0.255 10.30.0.0 0.0.0.255
DSW1(config-ext-nacl)# exit
DSW1(config)# vlan access-map VLAN30-MAP 10
DSW1(config-access-map)# match ip address CAM-TO-CAM
DSW1(config-access-map)# action drop
DSW1(config-access-map)# vlan access-map VLAN30-MAP 20
DSW1(config-access-map)# action forward
DSW1(config-access-map)# exit
DSW1(config)# vlan filter VLAN30-MAP vlan-list 30
```

ملاحظة: القائمة تطابق `10.30.0.0/24` إلى نفسها، لكن حركة الكاميرا إلى بوابتها أو إلى DHCP تطابق أيضاً لأن عنوان الـ Gateway في نفس الشبكة. في التصميم الحقيقي تُضاف قاعدة `deny` للـ Gateway ولـ Server الخدمة قبل `permit` في القائمة المطابِقة، حتى لا تُرفض. التحقق (مخرجات تمثيلية):

```text
EDGE1# show ip access-lists IACL-IN
Extended IP access list IACL-IN
    10 deny ip object-group BOGONS any log (214 matches)
    20 permit tcp host 203.0.113.1 host 203.0.113.2 eq bgp (37 matches)
    70 deny ip any host 203.0.113.2 log (1890 matches)
    80 permit ip any 198.51.100.0 0.0.0.255 (552103 matches)
DSW1# show vlan access-map VLAN30-MAP
Vlan access-map "VLAN30-MAP"  10
  Match clauses:
    ip  address: CAM-TO-CAM
  Action:
    drop
Vlan access-map "VLAN30-MAP"  20
  Match clauses:
  Action:
    forward
DSW1# show vlan filter
VLAN Map VLAN30-MAP is filtering VLANs:
  30
```

#### الأخطاء الشائعة

- **نسيان السماح بحركة التحكم** في iACL (BGP أو OSPF أو BFD أو IPsec)، فتسقط الـ Sessions فور تطبيق القائمة.
- **منع ICMP كله** فيتعطل اكتشاف MTU المسار (PMTUD) لأن رسائل `packet-too-big`/`unreachable` تُرفض.
- **VACL بلا مدخل أخير `action forward`** فتُرفض كل حركة VLAN.
- **الخلط بين `permit` في القائمة المطابِقة وقرار الخريطة** في VACL.
- **تطبيق قائمة على الاتجاه الخاطئ** أو على الـ Interface الخطأ في Switch طبقة ثالثة (على الـ Port بدلاً من SVI).
- **اختبار قائمة `out` بـ ping من الـ Router نفسه:** الحركة المتولدة محلياً لا تمر بالقائمة الخارجة.
- **الإسراف في `log`:** التسجيل يرفع حمل المعالج، ويُقيد معدله بـ `ip access-list logging interval`.

#### استكشاف الأعطال

1. `show ip access-lists <name>` وراقب العدادات: قاعدة لا تزيد رغم وجود حركة تعني أن قاعدة قبلها تطابق، أو الـ Mask خاطئ.
2. `show ip interface <if>` يؤكد اسم القائمة واتجاهها على الـ Interface، و`show running-config interface` على Port الطبقة الثانية يكشف PACL.
3. `show vlan access-map` و`show vlan filter` لتأكيد الخريطة والـ VLAN المرتبطة.
4. على منصات Catalyst تُبرمج القوائم في ذاكرة TCAM؛ إذا امتلأت قد لا تُطبق القائمة كما ينبغي. راجع رسائل السجل وأوامر موارد المنصة الخاصة بإصدارك.
5. أضف `log` مؤقتاً لقاعدة الرفض لترى رسائل `%SEC-6-IPACCESSLOGP` التي تحدد المصدر والـ Port.
6. استخدم `clear ip access-list counters` قبل الاختبار للحصول على قراءة نظيفة.

#### نقاط مهمة للامتحان

- أول تطابق ينهي البحث، ورفض ضمني في الآخر، وقائمة واحدة لكل Interface واتجاه وبروتوكول.
- RACL على Interface L3، وPACL على Port L2، وVACL على VLAN كاملة عبر `vlan access-map` و`vlan filter`.
- في VACL القرار من `action forward/drop`، والـ Packet التي لا تطابق أي مدخل تُرفض.
- iACL: منع الانتحال أولاً، ثم السماح بحركة البنية الضرورية، ثم رفض الباقي إلى عناوين البنية، ثم السماح بالعابر.
- `access-class` لخطوط VTY، و`ipv6 traffic-filter` لـ IPv6.
- القوائم غير حالية (Stateless)، و`established` لا يعادل الـ Firewall الحالي.

#### أسئلة مراجعة

1. Switch طبقة ثالثة عليه PACL على الـ Port وVACL على VLAN 10 وRACL على `interface Vlan10`. Packet من Host في VLAN 10 إلى Host آخر في نفس VLAN 10. أي القوائم تُقيّم؟
   <details><summary>الإجابة</summary>PACL على Port الدخول ثم VACL الخاصة بـ VLAN 10 فقط. لا تُقيّم RACL لأن الـ Packet لا تُوجَّه عبر SVI.</details>
2. بعد تطبيق iACL على حافة الإنترنت سقطت BGP Session مع المزود. القائمة تحتوي `permit tcp host 203.0.113.1 host 203.0.113.2 eq bgp` فقط. ما السبب المحتمل؟
   <details><summary>الإجابة</summary>إذا كان الـ Router المحلي هو من بدأ الـ Session، فردود المزود تأتي من الـ Port المصدر 179 إلى Port عشوائي عندنا، ولا تطابق القاعدة. نحتاج قاعدة ثانية `permit tcp host 203.0.113.1 eq bgp host 203.0.113.2`.</details>
3. كتبت VACL بمدخل واحد `match ip address BLOCK-X` و`action drop`، فانقطعت VLAN كلها. لماذا؟
   <details><summary>الإجابة</summary>لأن الـ Packets التي لا تطابق أي مدخل في الخريطة تُرفض. يجب إضافة مدخل أخير بلا `match` مع `action forward`.</details>
4. لماذا يُعد رفض كل ICMP على حافة الإنترنت قراراً سيئاً؟
   <details><summary>الإجابة</summary>لأنه يمنع رسائل ICMP الضرورية مثل unreachable (ومنها fragmentation-needed) وtime-exceeded، فيتعطل اكتشاف MTU المسار وأدوات مثل traceroute، وتظهر مشكلات صعبة التشخيص في اتصالات TCP الكبيرة.</details>
5. فريق الأمن يريد قاعدة واحدة تسمح لثلاثة Servers بالـ Ports 443 و8443 و22 من شبكتين. كيف تجعل القائمة قصيرة وسهلة الصيانة؟
   <details><summary>الإجابة</summary>باستخدام `object-group network` للـ Servers وأخرى للشبكتين، و`object-group service` للـ Ports، ثم قاعدة واحدة في القائمة الموسعة تشير إلى هذه المجموعات.</details>

#### اللابات وبنك الأسئلة

- [Lab 14-01: أمان البنية التحتية — AAA وiACL وCoPP وuRPF و802.1X/MAB](../../../ccnp-enterprise/encor/14-network-security/labs/encor-lab-14-01-infrastructure-security/README.md) — المستوى المتقدم.
- [وحدة ENCOR 14: أمان الشبكة وحماية البنية التحتية](../../../ccnp-enterprise/encor/14-network-security/README.md) للشرح الكامل بالإنجليزية.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/encor-350-401-v1.2/5.2.a.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).
- للمراجعة من مستوى CCNA: [القسم 5.6 في كتاب CCNA: إعداد قوائم ACL](../ccna-200-301-v1.1/05-security-fundamentals.md#topic-5.6).
- القسم التالي يكمل حماية الجهاز: [5.2.b حماية الـ Control Plane CoPP](#topic-5.2.b).

<a id="topic-5.2.b"></a>
### 5.2.b — حماية مستوى التحكم (CoPP)

#### الشرح

لكل Router أو Switch ثلاثة مستويات منطقية: **الـ Data plane** الذي يمرر الـ Packets العابرة بسرعة في الـ Hardware (CEF أو ASIC)، و**الـ Control plane** الذي يشغّل الـ Routing Protocols وSTP وARP، و**الـ Management plane** الذي يخدم SSH وSNMP وNTP وAAA. المستويان الأخيران يعملان على **المعالج المركزي (Route processor / CPU)**، وهو مورد محدود جداً مقارنة بالـ Hardware الذي يمرر الحركة العابرة.

**الـ Packets المحوّلة إلى المعالج (Punted packets):** بعض الـ Packets لا يستطيع الـ Hardware معالجتها فيرسلها إلى المعالج، ومنها: الـ Packets الموجهة إلى عناوين الجهاز نفسه (BGP وOSPF وSSH وping إلى الجهاز)، والـ Packets التي ينتهي عمرها TTL فتحتاج رسالة time-exceeded، والـ Packets ذات خيارات IP، وطلبات ARP، وPackets تحتاج تسجيلاً بسبب `log` في ACL. لو أغرق مهاجم المعالج بهذه الـ Packets (مثلاً فيض من ping أو SYN إلى عنوان الـ Router) سيرتفع استهلاكه إلى 100%، فتسقط OSPF Sessions وBGP ويعجز المسؤول عن الدخول، رغم أن الـ Hardware سليم.

**CoPP** هي Policy جودة خدمة (MQC) تُطبق على كيان منطقي اسمه `control-plane`، فتحدد معدل كل نوع من الحركة المتجهة إلى المعالج: تمرر الحركة الحرجة بمعدل كافٍ، وتحدّ الحركة العادية، وتسقط غير المرغوب فيها. وهي تعمل في اتجاه الدخول إلى المعالج أساساً (`service-policy input`).

**بنية الـ Policy (MQC):**

1. **ACLs** تصف الحركة. ملاحظة مهمة: في سياق CoPP تعني `permit` «ضع الـ Packet في هذا الصنف»، و`deny` تعني «لا تطابق هنا، جرّب الصنف التالي»، وليست قرار رفض.
2. **`class-map`** تربط القوائم بأصناف.
3. **`policy-map`** تعطي كل صنف أداة `police` بمعدل (bps أو pps حسب المنصة) مع `conform-action` و`exceed-action`.
4. **`control-plane`** ثم `service-policy input <policy>`.

**الأصناف المعتادة في التصميم:**

| الصنف | أمثلة | المعاملة |
|---|---|---|
| حرج (Critical) | BGP وOSPF وEIGRP وBFD وHSRP من الـ Neighbors المعروفين | معدل مرتفع، لا إسقاط عملياً |
| إدارة (Management) | SSH وSNMP وNTP وTACACS+/RADIUS من شبكة الإدارة | معدل متوسط |
| عادي (Normal) | ICMP echo وtraceroute | معدل منخفض، الزائد يُسقط |
| غير مرغوب (Undesirable) | Ports معروفة بالهجمات أو بروتوكولات غير مستخدمة | إسقاط |
| الافتراضي (class-default) | أي شيء لم يصنف | معدل منخفض مع إسقاط الزائد |

**منهجية النشر:** لا تبدأ بالإسقاط. طبّق الـ Policy أولاً بـ `exceed-action transmit` لتقيس المعدلات الطبيعية (Baseline) عبر العدادات، ثم اضبط المعدلات بهامش، ثم حوّل إلى `drop`. هكذا لا تقطع Routing Protocol لم تحسب حسابه.

**CoPP على Catalyst 9000:** تأتي هذه الـ Switches بـ Policy نظامية جاهزة اسمها `system-cpp-policy` مرتبطة بالـ Control Plane ومقسمة حسب Queues المعالج (مثل Queues الـ Routing Protocols وARP وBPDU وغيرها). لا تُستبدل هذه الـ Policy بـ Policy كاملة من صنعك؛ بل تُعدّل معدلات الأصناف المحددة مسبقاً حسب ما يسمح به الإصدار، وتعرضها أوامر المنصة الخاصة. أما الـ Routers (مثل ISR وASR وCatalyst 8000) فتُكتب لها الـ Policy يدوياً بالطريقة الكلاسيكية.

**أدوات مكملة:**

- **حماية الـ Management Plane (Management Plane Protection – MPP):** تحت `control-plane host` يُحدد أن بروتوكولات الإدارة (SSH وSNMP وHTTPS) لا تُقبل إلا على Interface إدارة معينة، حيث تدعمها المنصة.
- **حماية الـ Control Plane (Control Plane Protection – CPPr):** يقسم الـ Control Plane إلى أجزاء فرعية (host وtransit وcef-exception) لـ Policies أدق، ودعمه يختلف حسب المنصة والإصدار.
- **iACL** في القسم السابق تمنع الحركة غير المرغوبة قبل أن تصل إلى المعالج أصلاً، وCoPP خط الدفاع الأخير أمامه.

```mermaid
flowchart LR
    IN["حركة داخلة"] --> HW{"العتاد: هل الحزمة عابرة؟"}
    HW -->|"نعم"| FWD["تمرير في مستوى البيانات<br/>(لا تمر بـ CoPP)"]
    HW -->|"لا: موجهة للجهاز أو TTL=1 أو خيارات"| CL["تصنيف CoPP"]
    CL --> C1["صنف حرج: police مرتفع"]
    CL --> C2["صنف إدارة: police متوسط"]
    CL --> C3["صنف عادي: police منخفض"]
    CL --> C4["غير مرغوب: drop"]
    C1 --> CPU["المعالج المركزي"]
    C2 --> CPU
    C3 --> CPU
```

#### مثال عملي

Policy CoPP على Router IOS XE: يتعامل مع BGP مع `203.0.113.1` وOSPF داخلياً، والإدارة من `10.0.100.0/24`.

```text
R1(config)# ip access-list extended COPP-ACL-ROUTING
R1(config-ext-nacl)# permit tcp host 203.0.113.1 any eq bgp
R1(config-ext-nacl)# permit tcp host 203.0.113.1 eq bgp any
R1(config-ext-nacl)# permit ospf any any
R1(config-ext-nacl)# ip access-list extended COPP-ACL-MGMT
R1(config-ext-nacl)# permit tcp 10.0.100.0 0.0.0.255 any eq 22
R1(config-ext-nacl)# permit udp 10.0.100.0 0.0.0.255 any eq snmp
R1(config-ext-nacl)# permit udp any any eq ntp
R1(config-ext-nacl)# ip access-list extended COPP-ACL-ICMP
R1(config-ext-nacl)# permit icmp any any
R1(config-ext-nacl)# ip access-list extended COPP-ACL-BAD
R1(config-ext-nacl)# permit tcp any any eq telnet
R1(config-ext-nacl)# exit
R1(config)# class-map match-all COPP-ROUTING
R1(config-cmap)# match access-group name COPP-ACL-ROUTING
R1(config-cmap)# class-map match-all COPP-MGMT
R1(config-cmap)# match access-group name COPP-ACL-MGMT
R1(config-cmap)# class-map match-all COPP-ICMP
R1(config-cmap)# match access-group name COPP-ACL-ICMP
R1(config-cmap)# class-map match-all COPP-BAD
R1(config-cmap)# match access-group name COPP-ACL-BAD
R1(config-cmap)# exit
R1(config)# policy-map COPP-POLICY
R1(config-pmap)# class COPP-ROUTING
R1(config-pmap-c)# police 1000000 conform-action transmit exceed-action transmit
R1(config-pmap-c)# class COPP-MGMT
R1(config-pmap-c)# police 256000 conform-action transmit exceed-action drop
R1(config-pmap-c)# class COPP-ICMP
R1(config-pmap-c)# police 64000 conform-action transmit exceed-action drop
R1(config-pmap-c)# class COPP-BAD
R1(config-pmap-c)# drop
R1(config-pmap-c)# class class-default
R1(config-pmap-c)# police 128000 conform-action transmit exceed-action drop
R1(config-pmap-c)# exit
R1(config-pmap)# exit
R1(config)# control-plane
R1(config-cp)# service-policy input COPP-POLICY
```

لاحظ أن صنف التوجيه يبقى `transmit` حتى في حالة التجاوز، فلا نسقط BGP أبداً بسبب تقدير خاطئ للمعدل. التحقق (مخرجات تمثيلية مختصرة):

```text
R1# show policy-map control-plane input class COPP-ICMP
 Control Plane
  Service-policy input: COPP-POLICY
    Class-map: COPP-ICMP (match-all)
      18234 packets, 1458720 bytes
      5 minute offered rate 71000 bps, drop rate 7000 bps
      Match: access-group name COPP-ACL-ICMP
      police:
          cir 64000 bps, bc 2000 bytes
        conformed 16950 packets, 1356000 bytes; actions:
          transmit
        exceeded 1284 packets, 102720 bytes; actions:
          drop
```

القراءة: المعدل المعروض لـ ICMP (71 kbps) يتجاوز الحد (64 kbps) فيُسقط الزائد، والمعالج محمي. حساب سريع: حد 64000 bps لـ Packets ping بحجم 100 بايت يعادل 64000 ÷ (100 × 8) = 80 Packet في الثانية تقريباً.

#### الأخطاء الشائعة

- **نسيان بروتوكول تحكم** (مثل BFD أو HSRP أو LDP أو حركة IPsec IKE) في صنف حرج، فيقع في `class-default` بمعدل منخفض وتتذبذب الـ Sessions عند الضغط.
- **الإسقاط من اليوم الأول** دون قياس، فتنقطع خدمات مشروعة.
- **فهم `deny` في ACL الخاصة بـ CoPP على أنه رفض:** هو فقط عدم تطابق مع الصنف.
- **محاولة حذف `system-cpp-policy` على Catalyst 9000** بدلاً من تعديل معدلاتها.
- **توقع أن CoPP تحمي من فيض الحركة العابرة:** CoPP لا ترى إلا ما يذهب إلى المعالج.
- **معدلات صغيرة جداً للإدارة** فيصبح SSH بطيئاً أثناء الـ Backup أو SNMP polling.

#### استكشاف الأعطال

1. `show policy-map control-plane` يعرض لكل صنف عدد الـ Packets المطابقة والمسقطة والمعدل الحالي؛ ابدأ دائماً منه.
2. إذا كانت Session توجيه تتذبذب، تحقق هل حزمها تقع في الصنف الصحيح أم في `class-default`، بمقارنة عدادات `show ip access-lists COPP-ACL-ROUTING`.
3. `show processes cpu sorted` و`show processes cpu history` لمعرفة هل المعالج تحت ضغط ومن أي عملية.
4. على Catalyst 9000 استخدم أوامر المنصة لعرض إحصاءات Queues المعالج والمسقطات لكل Queue (مثل `show platform hardware fed switch active qos queue stats internal cpu policer`، وتختلف الصيغة حسب الإصدار).
5. لمعرفة نوع الحركة التي تُحوّل إلى المعالج، استخدم أداة التقاط المعالج في منصتك مثل Embedded Packet Capture أو FED CPU packet capture حسب الإصدار.

#### نقاط مهمة للامتحان

- CoPP MQC Policy تُطبق تحت `control-plane` بالأمر `service-policy input`.
- تحمي المعالج من الحركة الموجهة إليه أو المحوّلة إليه، ولا تؤثر في الحركة العابرة المعالجة في الـ Hardware.
- في ACL المستخدمة لتصنيف CoPP، `permit` تعني تطابق الصنف و`deny` تعني عدم التطابق.
- ابدأ بـ `exceed-action transmit` لقياس الخط الأساسي ثم انتقل إلى `drop`.
- Catalyst 9000 يأتي بـ Policy `system-cpp-policy` جاهزة تُعدّل ولا تُستبدل.
- `show policy-map control-plane` أهم أمر للتحقق.

#### أسئلة مراجعة

1. Router يتعرض لفيض ping موجه إلى عنوان واجهته، فارتفع المعالج إلى 99% وسقطت OSPF Session. أي ميزة تمنع تكرار ذلك، وكيف تصمم أصنافها؟
   <details><summary>الإجابة</summary>CoPP: صنف حرج لـ OSPF بمعدل مرتفع بلا إسقاط، وصنف ICMP بمعدل منخفض مع إسقاط الزائد، وصنف افتراضي محدود. فيُسقط فيض ping قبل أن يصل إلى المعالج وتبقى OSPF سليمة.</details>
2. بعد تطبيق CoPP صارت BFD Sessions تسقط عند الضغط، رغم أن صنف التوجيه يحوي BGP وOSPF. ما السبب الأرجح؟
   <details><summary>الإجابة</summary>BFD Packets لا تطابق ACL صنف التوجيه فتقع في `class-default` ذي المعدل المنخفض، فتُسقط عند الضغط. يجب إضافة BFD إلى الصنف الحرج (UDP Ports الوجهة 3784 لرسائل التحكم أحادية الـ Hop و3785 لوضع Echo و4784 للمتعدد الـ Hops).</details>
3. في ACL مرتبطة بصنف CoPP يوجد السطر `deny udp any any eq snmp`. ماذا يحدث لـ Packets SNMP؟
   <details><summary>الإجابة</summary>لا تُرفض بسبب هذا السطر؛ هي فقط لا تُصنف في هذا الصنف، وتنتقل إلى الأصناف التالية حتى تقع في `class-default` إن لم تطابق غيره.</details>
4. لماذا لا تفيد CoPP في حماية Server داخلي من هجوم حجب الخدمة يمر عبر الـ Router؟
   <details><summary>الإجابة</summary>لأن الحركة الموجهة إلى الـ Server عابرة، تُمرر في الـ Data Plane ولا تمر بالمعالج، وCoPP لا ترى إلا الحركة المتجهة إلى المعالج.</details>
5. حد CoPP لصنف ICMP هو 128000 bps وحجم Packets ping هو 64 بايت. كم Packet في الثانية تقريباً تمر قبل الإسقاط؟
   <details><summary>الإجابة</summary>128000 ÷ (64 × 8) = 250 Packet في الثانية تقريباً، مع إهمال حمل الطبقة الثانية الذي يختلف حسب طريقة حساب المنصة.</details>

#### اللابات وبنك الأسئلة

- [Lab 14-01: أمان البنية التحتية — AAA وiACL وCoPP وuRPF و802.1X/MAB](../../../ccnp-enterprise/encor/14-network-security/labs/encor-lab-14-01-infrastructure-security/README.md) — المستوى المتقدم.
- [وحدة ENCOR 14: أمان الشبكة وحماية البنية التحتية](../../../ccnp-enterprise/encor/14-network-security/README.md) للشرح الكامل بالإنجليزية.
- [وحدة ENCOR 10: الـ QoS QoS](../../../ccnp-enterprise/encor/10-qos/README.md) لأن CoPP مبنية على أدوات MQC نفسها.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/encor-350-401-v1.2/5.2.b.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).
- القسم السابق: [5.2.a قوائم ACL وiACL](#topic-5.2.a).

<a id="topic-5.3"></a>
### 5.3 — أمان الواجهات البرمجية REST (Describe REST API security)

#### الشرح

صارت الـ APIs طريقاً أساسياً لإدارة الشبكة: Catalyst Center وSD-WAN Manager يُداران عبر REST، وأجهزة IOS XE نفسها تقدم RESTCONF. هذا يعني أن الـ API باب إدارة كامل الصلاحية مثل SSH تماماً، بل أخطر أحياناً لأن طلباً واحداً قد يغير إعدادات مئات الأجهزة عبر الـ Controller. والهدف الرسمي 5.3 يطلب **وصف** أمان REST API: ما المخاطر، وما الضوابط، وأين تُطبق.

**الطبقات التي يجب تأمينها:**

1. **النقل (Transport):** HTTPS فقط عبر TLS (الإصدار 1.2 أو 1.3)، مع **التحقق من الشهادة (Certificate validation)**. تعطيل التحقق في الـ Script (`verify=False`) يجعل الاتصال عرضة لهجوم الوسيط (Man-in-the-middle) الذي يسرق كلمة المرور أو الرمز. الحل الصحيح: شهادة صادرة من CA داخلية للجهاز أو الـ Controller، وتمرير ملف CA إلى الـ Client. وعلى IOS XE: `ip http secure-server` مع `no ip http server` لإغلاق HTTP العادي.
2. **المصادقة (Authentication):** من يتصل؟

| الطريقة | الآلية | ملاحظات |
|---|---|---|
| HTTP Basic | الـ Header `Authorization: Basic` تحمل `user:password` بترميز Base64 مع كل طلب | Base64 ترميز وليس تشفيراً؛ آمنة فقط داخل TLS. يستخدمها RESTCONF على IOS XE |
| الرمز (Token) | تبادل بيانات الاعتماد مرة واحدة مقابل رمز قصير العمر يُرسل في الطلبات التالية | Catalyst Center: طلب POST إلى `/dna/system/api/v1/auth/token` بـ Basic، ثم الـ Header `X-Auth-Token`؛ عمر الرمز محدود (نحو ساعة حسب الإصدار) |
| مفتاح API (API key) | مفتاح ثابت في Header | سهل لكنه طويل العمر؛ يجب تقييد نطاقه وتدويره |
| OAuth 2.0 | Server تفويض يمنح رموز وصول محددة النطاق (Scopes) والعمر | شائع في الخدمات السحابية، وتدفق Client credentials للأتمتة |
| Session وكوكي مع رمز CSRF | دخول بنموذج يعطي كوكي Session، ورمز XSRF مطلوب لعمليات الكتابة | SD-WAN Manager: `j_security_check` ثم `JSESSIONID` والـ Header `X-XSRF-TOKEN` |
| الشهادات (mTLS) | الـ Client يقدم شهادة رقمية أثناء TLS | أقوى، وتستخدم بين المكونات |

3. **التفويض (Authorization):** ماذا يحق لهذا الحساب أن يفعل؟ مبدأ **أقل صلاحية (Least privilege)** عبر **التحكم بالأدوار (RBAC)**: حساب لوحة المراقبة يحتاج دوراً للقراءة فقط (Observer)، وحساب التهيئة الآلية يحتاج صلاحية الكتابة في نطاق محدد. Catalyst Center وSD-WAN Manager يقدمان أدواراً مدمجة وأدواراً مخصصة، ويمكن ربطهما بـ AAA خارجي (RADIUS/TACACS+ عبر ISE). وعلى IOS XE يمر RESTCONF بـ AAA الجهاز، والحساب يحتاج المستوى 15 للوصول الكامل.
4. **حماية الأسرار (Secrets handling):** لا تُكتب كلمات المرور أو الرموز في الـ Script ولا في مستودع Git. تُقرأ من متغيرات البيئة أو من خزنة أسرار (Vault)، أو تُطلب تفاعلياً بـ `getpass`. ولا تُطبع الرموز في السجلات.
5. **حماية الـ Server من سوء الاستخدام:** **تحديد المعدل (Rate limiting)** يعيد الرمز 429 Too Many Requests مع Header `Retry-After`؛ و**التحقق من المدخلات (Input validation)** وحدود حجم الـ Payload لمنع الحقن وحجب الخدمة؛ و**سجل التدقيق (Audit log)** الذي يربط كل تغيير بالحساب الذي نفذه.
6. **تقليص سطح الهجوم:** حصر الوصول إلى Port الـ API بشبكة الإدارة (`ip http access-class` على IOS XE، أو Firewall أمام الـ Controller)، وتعطيل الخدمات غير المستخدمة.

**المخاطر الشائعة** التي تلخصها قوائم مثل OWASP API Security Top 10: تفويض مكسور على مستوى الكائن (يقرأ المستخدم كائناً لا يخصه بتغيير المعرف في الـ Link)، ومصادقة مكسورة، وتعرض البيانات الزائد، وغياب حدود المعدل، وسوء الإعداد الأمني (TLS معطل، رسائل خطأ تكشف تفاصيل داخلية).

```mermaid
sequenceDiagram
    participant S as سكربت الأتمتة
    participant CC as Catalyst Center
    Note over S: كلمة المرور من متغير بيئة<br/>والتحقق من الشهادة مفعل
    S->>CC: POST /dna/system/api/v1/auth/token (TLS + Basic)
    CC-->>S: 200 {"Token": "..."}
    S->>CC: GET /dna/intent/api/v1/network-device (X-Auth-Token)
    CC-->>S: 200 {"response": [...]}
    S->>CC: طلبات كثيرة متتالية
    CC-->>S: 429 Too Many Requests + Retry-After
    Note over S,CC: بعد انتهاء عمر الرمز: 401 فيطلب السكربت رمزاً جديداً
```

#### مثال عملي

**الجهة الخادمة — تأمين RESTCONF على Router IOS XE:**

```text
R1(config)# username api-svc privilege 15 algorithm-type scrypt secret CHANGE_ME_LAB_ONLY
R1(config)# ip access-list standard API-CLIENTS
R1(config-std-nacl)# permit 10.0.99.0 0.0.0.255
R1(config-std-nacl)# exit
R1(config)# no ip http server
R1(config)# ip http secure-server
R1(config)# ip http secure-trustpoint CORP-CA-TP
R1(config)# ip http authentication local
R1(config)# ip http access-class ipv4 name API-CLIENTS
R1(config)# restconf
```

هنا: حساب خدمة مخصص للأتمتة (يحتاج RESTCONF على IOS XE المستوى 15، لذلك يُقيَّد بقائمة المصادر وبتفويض الأوامر عبر AAA إن لزم)، ولا HTTP عادي، وشهادة من نقطة ثقة (Trustpoint) مسجلة لدى CA المؤسسة بدلاً من الشهادة الذاتية، ومصادقة محلية (أو `ip http authentication aaa` لربطها بـ AAA Server)، ولا يصل إلى الـ API إلا شبكة الأتمتة.

**الجهة العميلة — Python Script آمن مع Catalyst Center:** بيانات الاعتماد من متغيرات البيئة، والتحقق من الشهادة مفعل، وTimeout لكل طلب، ومعالجة 429.

```python
import os
import requests

CC_URL = os.environ["CC_URL"]                      # مثال: https://cc.corp.example.com
CA_BUNDLE = os.environ.get("CC_CA_BUNDLE", True)    # ملف CA الداخلي أو مخزن النظام


def get_token() -> str:
    resp = requests.post(
        f"{CC_URL}/dna/system/api/v1/auth/token",
        auth=(os.environ["CC_USER"], os.environ["CC_PASSWORD"]),
        verify=CA_BUNDLE,
        timeout=(5, 30),
    )
    resp.raise_for_status()                          # 401 يعني بيانات اعتماد خاطئة
    return resp.json()["Token"]


def list_devices(token: str) -> list:
    resp = requests.get(
        f"{CC_URL}/dna/intent/api/v1/network-device",
        headers={"X-Auth-Token": token, "Accept": "application/json"},
        params={"offset": 1, "limit": 100},
        verify=CA_BUNDLE,
        timeout=(5, 30),
    )
    if resp.status_code == 429:
        raise RuntimeError(f"rate limited, retry after {resp.headers.get('Retry-After')} s")
    resp.raise_for_status()
    return resp.json()["response"]


if __name__ == "__main__":
    for dev in list_devices(get_token()):
        print(dev["hostname"], dev["managementIpAddress"])
```

قارن ذلك بالنمط الخطير المنتشر في الأمثلة على الإنترنت: كلمة المرور مكتوبة في الـ Script، و`verify=False`، وتعطيل تحذيرات `urllib3`. هذا النمط يعمل في المختبر لكنه يسرّب بيانات الاعتماد ويخفي هجوم الوسيط.

#### الأخطاء الشائعة

- **`verify=False` في الإنتاج** لإسكات خطأ الشهادة بدلاً من إضافة CA الصحيحة.
- **كتابة الأسرار في الكود أو في ملف داخل المستودع**، أو طباعتها في سجل التنفيذ.
- **الظن أن Base64 تشفير:** Header Basic تُفك فوراً، وأمانها كله من TLS.
- **حساب API واحد بصلاحية المسؤول الكامل** لكل الـ Scripts، فلا يمكن تتبع من غيّر ماذا، ويصبح تسرب رمز واحد كارثياً.
- **ترك HTTP العادي مفعلاً** (`ip http server`) بجانب HTTPS.
- **تجاهل 429** وإعادة المحاولة فوراً في Loop، فيتفاقم الحجب.
- **تخزين رموز طويلة العمر** بدلاً من طلب رمز جديد عند انتهاء الصلاحية.

#### استكشاف الأعطال

1. **خطأ `SSLError: certificate verify failed`:** الشهادة ذاتية أو صادرة من CA غير موثوقة لدى الـ Client، أو الاسم في الشهادة لا يطابق الـ Hostname المستخدم في الـ Link. الحل إضافة ملف CA وتطابق الاسم، لا تعطيل التحقق.
2. **401 Unauthorized:** بيانات اعتماد خاطئة أو رمز منتهٍ أو Header باسم خاطئ (مثلاً `Authorization` بدلاً من `X-Auth-Token` في Catalyst Center).
3. **403 Forbidden:** المصادقة نجحت لكن الدور لا يملك الصلاحية؛ راجع RBAC، أو مستوى الصلاحية على IOS XE، أو رمز XSRF في SD-WAN Manager لعمليات الكتابة.
4. **الـ Timeout أو رفض الاتصال:** `ip http access-class` أو Firewall يمنع المصدر، أو `ip http secure-server` غير مفعل. على IOS XE راجع `show ip http server status`.
5. **429 Too Many Requests:** احترم `Retry-After` وأضف تأخيراً تصاعدياً (Exponential back-off) وقلل التوازي.

#### نقاط مهمة للامتحان

- HTTPS مع التحقق من الشهادة إلزامي، وBasic تعتمد على TLS لأن Base64 ليس تشفيراً.
- Catalyst Center: رمز من `/dna/system/api/v1/auth/token` يُرسل في الـ Header `X-Auth-Token`.
- SD-WAN Manager: Session `JSESSIONID` بعد `j_security_check`، ورمز `X-XSRF-TOKEN` لعمليات الكتابة.
- RESTCONF على IOS XE: Basic عبر HTTPS ويمر بـ AAA الجهاز.
- 401 = مصادقة فاشلة، و403 = لا صلاحية، و429 = تجاوز حد المعدل.
- الضوابط: أقل صلاحية وRBAC، ورموز قصيرة العمر، وأسرار خارج الكود، وتحديد المعدل، وسجل التدقيق، وحصر مصادر الوصول.

#### أسئلة مراجعة

1. Script يعمل في المختبر بـ `verify=False`، والمطلوب نقله إلى الإنتاج. ما التعديل الصحيح ولماذا؟
   <details><summary>الإجابة</summary>تثبيت شهادة صادرة من CA المؤسسة على الجهاز أو الـ Controller وتمرير ملف CA إلى الـ Client (`verify="/path/ca.pem"`). تعطيل التحقق يسمح لأي وسيط بانتحال الـ Server وسرقة بيانات الاعتماد أو الرمز.</details>
2. لوحة مراقبة تحتاج قراءة صحة الأجهزة من Catalyst Center فقط. أي نوع حساب تمنحها؟
   <details><summary>الإجابة</summary>حساب مخصص بدور قراءة فقط (مثل Observer أو دور مخصص محدود)، تطبيقاً لمبدأ أقل صلاحية؛ فلو تسرب رمزه لا يستطيع المهاجم تعديل الشبكة.</details>
3. Script يقرأ من SD-WAN Manager بنجاح، لكن أي طلب POST يفشل بـ 403 رغم أن الحساب مسؤول. ما السبب الأرجح؟
   <details><summary>الإجابة</summary>لم يُرسل رمز XSRF في الـ Header `X-XSRF-TOKEN`، وهو مطلوب لعمليات الكتابة بعد الحصول عليه من نقطة رمز الـ Client في SD-WAN Manager.</details>
4. لماذا لا يكفي القول إن RESTCONF «مشفر لأن بيانات الاعتماد مرمزة بـ Base64»؟
   <details><summary>الإجابة</summary>لأن Base64 ترميز قابل للعكس بلا مفتاح؛ الحماية الحقيقية تأتي من TLS في HTTPS. لذلك يجب إغلاق HTTP العادي والتحقق من الشهادة.</details>
5. Script تهيئة يرسل آلاف الطلبات في دقائق فيتلقى 429 ثم يعيد المحاولة فوراً. ما المشكلة وما الحل؟
   <details><summary>الإجابة</summary>تجاوز حد المعدل الذي يفرضه الـ Server؛ وإعادة المحاولة الفورية تزيد الحمل. الحل احترام Header `Retry-After`، والتأخير التصاعدي، وتقليل التوازي أو استخدام Interfaces الدفعات (Bulk) إن وجدت.</details>

#### اللابات وبنك الأسئلة

- [Lab 17-01: REST Interfaces بمكتبة requests — عمليات RESTCONF وتحليل JSON](../../../ccnp-enterprise/encor/17-rest-apis/labs/encor-lab-17-01-restconf-requests-json/README.md) — المستوى المتوسط.
- [وحدة ENCOR 17: REST Interfaces](../../../ccnp-enterprise/encor/17-rest-apis/README.md) و[وحدة ENCOR 14: أمان الشبكة](../../../ccnp-enterprise/encor/14-network-security/README.md) للشرح الكامل بالإنجليزية.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/encor-350-401-v1.2/5.3.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).
- للمراجعة من مستوى CCNA: [القسم 6.5 في كتاب CCNA: خصائص REST Interfaces](../ccna-200-301-v1.1/06-automation-and-programmability.md#topic-6.5).
- أقسام مرتبطة في هذا الكتاب: [6.4 Interfaces Catalyst Center وSD-WAN Manager](06-automation-and-ai.md#topic-6.4) و[6.5 رموز الاستجابة](06-automation-and-ai.md#topic-6.5).

<a id="topic-5.4.a"></a>
### 5.4.a — الدفاع ضد التهديدات (Threat defense)

#### الشرح

الهدف الرسمي 5.4 هو «وصف مكونات تصميم أمن الشبكة» (Describe the components of network security design). المطلوب هنا ليس إعداد منتج بعينه، بل فهم **دور كل مكون** في البنية الأمنية للمؤسسة، ولماذا لا يكفي مكون واحد. والبند الأول هو **الدفاع ضد التهديدات (Threat defense)**: مجموعة القدرات التي تمنع الهجمات وتكتشفها وتستجيب لها عبر الشبكة كلها.

**مبدأ الدفاع المتعدد الطبقات (Defense in depth):** لا يوجد جهاز يوقف كل الهجمات. لذلك تُوزع الضوابط على طبقات: عند حافة الإنترنت، وعلى مستوى DNS والويب، وداخل الشبكة بين الـ Areas، وعلى الأجهزة الطرفية، وفي البريد، وفي السحابة. إذا تجاوز المهاجم طبقة اصطدم بالتالية، وكل طبقة تولد أدلة تساعد على الاكتشاف.

**دورة الهجوم ومراحل الدفاع:** يفكر مصمم الأمن في ثلاث مراحل زمنية:

| المرحلة | السؤال | أمثلة على القدرات |
|---|---|---|
| قبل الهجوم (Before) | كيف أقلل سطح الهجوم وأمنع الوصول؟ | التقسيم (Segmentation)، والتحكم في الوصول (NAC)، وPolicies الـ Firewall، وإدارة الثغرات والترقيع |
| أثناء الهجوم (During) | كيف أكتشف الهجوم وأوقفه لحظياً؟ | IPS، وفحص الملفات والـ Malware، وفلترة DNS وURL، ومنع الاتصال بـ Servers التحكم (Command and control) |
| بعد الهجوم (After) | كيف أحدد النطاق وأحتوي وأصلح؟ | التحليل الارتدادي (Retrospective)، وتحليل سلوك الشبكة، والسجلات المركزية (SIEM)، والاستجابة المنسقة (XDR/SOAR) |

**مكونات الدفاع ضد التهديدات في منظومة Cisco** (الأسماء التجارية تتغير بين الحين والآخر، والمهم وظيفة كل مكون):

- **الـ Firewall من الجيل التالي (NGFW) – Cisco Secure Firewall:** فحص حالي مع رؤية التطبيقات وIPS وفلترة URL، ويُشرح في القسم 5.4.c.
- **نظام منع التسلل (IPS):** يفحص الحركة بتواقيع (Signatures) وقواعد تعتمد على محرك Snort في منتجات Cisco، فيكتشف محاولات استغلال الثغرات ويوقفها عندما يكون في وضع مضمن (Inline). أما IDS فيعمل على نسخة من الحركة (Passive) فيكتشف ولا يمنع.
- **الأمان على مستوى DNS والويب – Cisco Umbrella / Secure Access (SSE):** يفحص استعلامات DNS قبل إنشاء الاتصال، فيمنع الوصول إلى النطاقات الخبيثة أياً كان الـ Port أو البروتوكول، ويحمي المستخدمين خارج المكتب. وفي نموذج SSE/SASE تُقدم وظائف الـ Gateway الآمنة (SWG) وCASB وZTNA والـ Firewall كخدمة سحابية.
- **تحليل الـ Malware (Sandboxing) – Secure Malware Analytics:** يشغّل الملفات المشبوهة في بيئة معزولة ويراقب سلوكها ويُرجع حكماً (Verdict) ومؤشرات اختراق (IOCs).
- **تحليل سلوك الشبكة – Secure Network Analytics:** يجمع NetFlow/IPFIX من الـ Switches والـ Routers، ويبني خطاً أساسياً لسلوك كل Host، فيكتشف الحركة الشاذة مثل تسريب البيانات أو المسح الداخلي أو الحركة الجانبية، حتى لو كانت الحركة مشفرة. وهنا تظهر قيمة Flexible NetFlow التي تُدرس في مجال ضمان الشبكة.
- **أمان البريد الإلكتروني – Secure Email:** البريد أكبر ناقل للـ Phishing والـ Malware.
- **استخبارات التهديدات – Cisco Talos:** فريق يحلل التهديدات ويغذي كل المنتجات بالتواقيع وسمعة العناوين والنطاقات والملفات.
- **التنسيق والاستجابة – Cisco XDR:** يجمع الأدلة من الشبكة والأجهزة الطرفية والبريد والسحابة في Interface واحدة، ويربط الأحداث ويؤتمت خطوات الاستجابة.
- **التحكم في الوصول والتقسيم – Cisco ISE وTrustSec:** يحددان من يدخل الشبكة وإلى أين يصل، ويستطيع ISE تنفيذ **احتواء سريع (Rapid Threat Containment)** بتغيير Policy جهاز مصاب عبر CoA بناءً على إشارة من منتج أمني آخر.

**منظور الثقة الصفرية (Zero Trust):** لا يُمنح الوثوق لمجرد وجود الجهاز داخل الشبكة؛ كل وصول يُتحقق منه بالهوية والحالة والسياق، ويُمنح بأقل صلاحية، ويُراقب باستمرار. Threat defense هو الطبقة التي تراقب وتتصرف عندما يخرج السلوك عن المتوقع.

```mermaid
flowchart LR
    U["مستخدم أو جهاز"] --> NAC["ISE: 802.1X/MAB<br/>ووضع الجهاز"]
    NAC --> SEG["TrustSec / VLAN / VRF<br/>تقسيم"]
    SEG --> FW["NGFW + IPS<br/>بين المناطق وعلى الحافة"]
    U -.->|"DNS"| DNS["Umbrella / SSE"]
    FW --> NET["الإنترنت والسحابة"]
    SW["السويتشات والراوترات"] -.->|"NetFlow"| SNA["Secure Network Analytics"]
    FW -.->|"أحداث"| XDR["XDR / SIEM"]
    SNA -.-> XDR
    DNS -.-> XDR
    XDR -.->|"احتواء عبر CoA"| NAC
    TALOS["Talos"] -.->|"تواقيع وسمعة"| FW
    TALOS -.-> DNS
```

#### مثال عملي

**سيناريو تصميم:** مؤسسة متوسطة لها مقر رئيسي وعشرون فرعاً متصلة بـ SD-WAN، وموظفون يعملون من المنزل. المطلوب اقتراح طبقات الدفاع ضد التهديدات وتوضيح ما يوقفه كل مكون في هجوم تصيد نموذجي.

**مسار الهجوم ومن يوقفه:**

| خطوة الهجوم | المكون الذي يتصدى | كيف |
|---|---|---|
| 1. بريد تصيد بمرفق خبيث | Secure Email + Sandboxing | فحص السمعة والمرفق في بيئة معزولة قبل التسليم |
| 2. المستخدم ينقر Link لنطاق جديد خبيث | Umbrella / SSE | حجب استعلام DNS للنطاق المصنف خبيثاً، حتى خارج المكتب |
| 3. برمجية تصل إلى الجهاز عبر USB | Secure Endpoint (EDR) | اكتشاف الملف بالسمعة والسلوك وعزله (القسم 5.4.b) |
| 4. الجهاز المصاب يحاول الاتصال بـ Server تحكم | NGFW/IPS + DNS | تواقيع C2 وسمعة العناوين من Talos |
| 5. المهاجم يمسح الشبكة الداخلية بحثاً عن Servers | Secure Network Analytics + TrustSec | اكتشاف سلوك المسح من NetFlow، والتقسيم يمنع الوصول أصلاً |
| 6. الاحتواء | XDR + ISE | تغيير Policy الـ Port عبر CoA إلى VLAN حجر صحي أو SGT معزول |

**أين تُوضع المكونات:** NGFW على حافة الإنترنت في المقر وبين Area الـ Servers وباقي الشبكة؛ الفروع تخرج إلى الإنترنت مباشرة (Direct Internet Access) عبر SD-WAN مع Firewall مدمج في Router الفرع أو عبر SSE سحابي؛ وNetFlow مفعل على Switches التوزيع وRouters الحافة. وعلى الـ Router يكفي تصدير NetFlow إلى المحلل، مثل هذا المقتطف التمثيلي:

```text
flow exporter EXP-SNA
 destination 10.0.200.50
 source Loopback0
 transport udp 2055
flow monitor MON-SNA
 exporter EXP-SNA
 record netflow ipv4 original-input
interface GigabitEthernet0/0/1
 ip flow monitor MON-SNA input
```

رقم الـ Port ونوع السجل يعتمدان على إعداد المحلل المستخدم؛ والمهم أن الشبكة نفسها تصبح «حساساً» أمنياً.

#### الأخطاء الشائعة

- **الاعتماد على جدار الحافة وحده** وافتراض أن كل ما في الداخل موثوق، فيتحرك المهاجم جانبياً بلا عائق.
- **نشر IPS في وضع الكشف فقط** للأبد خوفاً من الإيجابيات الكاذبة، فلا يُمنع شيء.
- **إهمال طبقة DNS:** أغلب الاتصالات الخبيثة تبدأ باستعلام DNS، وهي أرخص نقطة للمنع.
- **عدم ربط المكونات ببعضها:** كل منتج يرى جزءاً من الصورة، وبدون XDR/SIEM تبقى التنبيهات متفرقة.
- **الخلط بين IDS وIPS:** الأول يرى نسخة من الحركة ولا يمنع، والثاني مضمن في المسار.
- **تجاهل الحركة المشفرة:** دون فك TLS أو تحليل سلوكي تبقى الحركة المشفرة نقطة عمياء.

#### استكشاف الأعطال

1. **تهديد لم يُكتشف:** ابدأ بالسؤال: أي طبقة كانت يجب أن تراه؟ هل تمر الحركة فعلاً عبر NGFW (توجيه غير متماثل قد يتجاوزه)؟ هل يستخدم الجهاز DNS المؤسسة أم DNS خارجياً؟
2. **إيجابيات كاذبة كثيرة من IPS:** راجع Policy التواقيع، واضبطها حسب الأنظمة الموجودة فعلاً في الشبكة بدلاً من تعطيل IPS.
3. **محلل NetFlow لا يرى بيانات:** تحقق من وصول التصدير (`show flow exporter statistics`) ومن أن الـ Port الصحيح مفتوح بين الـ Router والمحلل.
4. **الاحتواء الآلي لا يعمل:** تحقق من إعداد CoA بين ISE والـ Switch (`aaa server radius dynamic-author`) ومن أن الـ Port يعمل بـ 802.1X/MAB أصلاً.

#### نقاط مهمة للامتحان

- الدفاع المتعدد الطبقات: لا مكون واحد يكفي، وكل طبقة تمنع وتولد أدلة.
- IPS مضمن ويمنع، وIDS سلبي ويكتشف فقط.
- Umbrella/SSE يحمي على مستوى DNS والويب، داخل المكتب وخارجه.
- Secure Network Analytics يعتمد على NetFlow/IPFIX لاكتشاف السلوك الشاذ، حتى في الحركة المشفرة.
- Talos يغذي المنتجات باستخبارات التهديدات، وXDR يربط الأحداث وينسق الاستجابة.
- ISE مع CoA يتيح احتواء جهاز مصاب آلياً.

#### أسئلة مراجعة

1. موظف يعمل من المقهى دون VPN، ونقر Link لنطاق خبيث. أي مكون يستطيع منع الاتصال؟
   <details><summary>الإجابة</summary>الأمان على مستوى DNS والويب السحابي (Umbrella / Secure Access)، لأنه يعمل عبر Client على الجهاز أو إعداد DNS ولا يعتمد على وجود المستخدم داخل الشبكة.</details>
2. ما الفرق في التصميم بين وضع جهاز الفحص كـ IDS ووضعه كـ IPS؟
   <details><summary>الإجابة</summary>IDS يتلقى نسخة من الحركة (عبر SPAN أو TAP) فيكتشف وينبه دون تأثير على المسار ولا يمنع. IPS يوضع مضمناً في المسار فيستطيع إسقاط الـ Packets الخبيثة، لكنه يصبح جزءاً من مسار البيانات فيؤثر عطله أو بطؤه على الحركة.</details>
3. كيف يكتشف تحليل NetFlow تسريب بيانات عبر اتصال TLS مشفر لا يمكن فكه؟
   <details><summary>الإجابة</summary>من البيانات الوصفية للتدفق: حجم البيانات الخارجة غير المعتاد، ووجهة غير مألوفة، وتوقيت غريب، مقارنة بالخط الأساسي لسلوك الـ Host، دون الحاجة لرؤية المحتوى.</details>
4. أداة XDR اكتشفت جهازاً مصاباً على Port Switch في الطابق الثالث. كيف يُعزل آلياً؟
   <details><summary>الإجابة</summary>ترسل XDR إشارة إلى ISE، فيرسل ISE رسالة CoA إلى الـ Switch لإعادة تفويض الـ Session بـ Policy حجر (VLAN معزولة أو ACL مقيدة أو SGT خاص)، دون تدخل يدوي.</details>
5. لماذا يُعد الاعتماد على Firewall واحد في الحافة تصميماً ضعيفاً؟
   <details><summary>الإجابة</summary>لأنه لا يرى الحركة الداخلية بين الأجهزة، ولا يحمي المستخدمين خارج المكتب، ولا يكتشف تهديداً دخل عبر قناة أخرى (USB، بريد، VPN)؛ أي أن الاختراق الداخلي يتحرك بحرية.</details>

#### اللابات وبنك الأسئلة

- لا يوجد في المستودع Lab مخصص لمكونات الدفاع ضد التهديدات لأنه موضوع وصفي؛ أقرب مادة هي [وحدة ENCOR 14: مكونات التصميم الأمني](../../../ccnp-enterprise/encor/14-network-security/README.md).
- [Lab 20-01: ضمان الشبكة — NetFlow وIP SLA والقياس عن بعد](../../../ccnp-enterprise/encor/20-network-assurance/labs/encor-lab-20-01-assurance-netflow-sla-telemetry/README.md) — المستوى المتقدم، لتطبيق تصدير NetFlow الذي تعتمد عليه تحليلات السلوك.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/encor-350-401-v1.2/5.4.a.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).
- للمراجعة من مستوى CCNA: [القسم 5.1 في كتاب CCNA: التهديدات والثغرات](../ccna-200-301-v1.1/05-security-fundamentals.md#topic-5.1).

<a id="topic-5.4.b"></a>
### 5.4.b — أمان الأجهزة الطرفية (Endpoint security)

#### الشرح

**الجهاز الطرفي (Endpoint)** هو أي جهاز يتصل بالشبكة ويستخدمها: حاسوب محمول، هاتف، Server، طابعة، كاميرا، جهاز طبي أو صناعي. هذه الأجهزة هي الهدف الأول للمهاجمين لأنها تحمل المستخدمين وبياناتهم، ولأنها تتنقل بين الشبكات. ويتناول أمان الأجهزة الطرفية في تصميم الشبكة محورين متكاملين: **حماية الجهاز نفسه** بالبرمجيات المثبتة عليه، و**التحكم في دخول الجهاز إلى الشبكة** بحسب هويته وحالته، وهو ما يسمى **التحكم في الوصول إلى الشبكة (Network Access Control – NAC)**.

**المحور الأول — الحماية على الجهاز:**

| الفئة | الوظيفة |
|---|---|
| مكافحة الـ Malware التقليدية (Antivirus/EPP) | منع التهديدات المعروفة بالتواقيع والسمعة قبل التنفيذ |
| الاكتشاف والاستجابة (EDR) | مراقبة سلوك العمليات والملفات والاتصالات باستمرار، واكتشاف ما فات المنع، والتحقيق الارتدادي ورسم مسار الإصابة، وعزل الجهاز عن بُعد |
| XDR | توسيع EDR ليربط أدلة الجهاز بأدلة الشبكة والبريد والسحابة |
| Firewall مضيفي وتشفير القرص وإدارة الترقيعات | تقليل سطح الهجوم على الجهاز |
| Client الوصول الآمن (مثل Cisco Secure Client) | VPN، ووحدة فحص الوضع (Posture)، وحماية DNS خارج المكتب |

في منظومة Cisco يقدم **Cisco Secure Endpoint** (المعروف سابقاً باسم AMP for Endpoints) قدرات EPP وEDR، ويستفيد من استخبارات Talos والتحليل الارتدادي: إذا تبين لاحقاً أن ملفاً مر سابقاً خبيث، يحدد النظام كل الأجهزة التي وصل إليها.

**المحور الثاني — NAC عبر Cisco ISE:** يقرر من يدخل الشبكة وبأي صلاحية. طرق تحديد هوية الجهاز:

- **802.1X:** معيار IEEE للتحكم بالوصول على الـ Port. ثلاثة أدوار: **المتقدم (Supplicant)** وهو برنامج على الجهاز، و**المُصادِق (Authenticator)** وهو الـ Switch أو الـ Access Point/الـ Controller، و**Server المصادقة (Authentication server)** وهو RADIUS Server مثل ISE. بين الجهاز والـ Switch يجري EAP over LAN (EAPoL)، وبين الـ Switch وISE يُنقل EAP داخل RADIUS. قبل نجاح المصادقة لا يُمرر الـ Port إلا EAPoL (في الوضع المغلق). طرق EAP الشائعة: EAP-TLS (شهادات للطرفين، الأقوى)، وPEAP مع MSCHAPv2 (اسم وكلمة مرور داخل TLS Tunnel)، وEAP-FAST، وTEAP الذي يدعم التسلسل (Chaining) بين مصادقة الجهاز والمستخدم.
- **MAB (MAC Authentication Bypass):** للأجهزة التي لا تملك Supplicant (طابعات، كاميرات، أجهزة IoT): يرسل الـ Switch عنوان MAC إلى ISE كاسم مستخدم، فيقرر ISE حسب قائمة أو حسب **التنميط (Profiling)**. عنوان MAC يسهل انتحاله، لذلك تُعطى هذه الأجهزة صلاحيات ضيقة.
- **مصادقة الويب (WebAuth):** إعادة توجيه المتصفح إلى Gateway دخول، محلية على الـ Switch/الـ Controller أو مركزية على ISE (Central WebAuth)، وتُستخدم للضيوف والمتعاقدين.

**قدرات ISE المكملة:**

- **التنميط (Profiling):** تحديد نوع الجهاز من مجسات (Probes) مثل DHCP وRADIUS وCDP/LLDP وHTTP وNetFlow، فيُعرف أن هذا العنوان «كاميرا من نوع كذا».
- **فحص الوضع (Posture assessment):** التأكد من أن الجهاز مطابق للـ Policy (مضاد الفيروسات يعمل ومحدّث، الترقيعات مثبتة، القرص مشفر) قبل منحه الوصول الكامل؛ غير المطابق يوضع في شبكة إصلاح (Remediation).
- **تغيير التفويض (Change of Authorization – CoA، RFC 5176):** يسمح لـ ISE بإعادة مصادقة Session قائمة أو تغيير سياستها أو قطعها عندما تتغير حالة الجهاز (بعد فحص الوضع أو التنميط أو تنبيه من EDR). الـ Port القياسي في المعيار 3799، وتستخدم أجهزة Cisco تقليدياً 1700.
- **نتائج التفويض:** VLAN ديناميكية، وACL قابلة للتنزيل (dACL)، وSGT Tag لـ TrustSec (القسم 5.4.d).

**أوضاع النشر (Deployment modes)** لتجنب قطع المستخدمين عند البدء:

| الوضع | السلوك | الغرض |
|---|---|---|
| المراقبة (Monitor mode) | الـ Port مفتوح (`authentication open`) وكل شيء يُسجل ولا شيء يُمنع | اكتشاف الأجهزة والأخطاء قبل الفرض |
| التأثير المنخفض (Low-impact mode) | الـ Port مفتوح مع ACL مسبقة تسمح بـ DHCP وDNS وخدمات الإقلاع فقط حتى تنجح المصادقة | فرض تدريجي |
| المغلق (Closed mode) | لا شيء غير EAPoL قبل المصادقة | أعلى أمان |

**أوضاع الـ Host على الـ Port (Host modes):** `single-host` (جهاز واحد)، و`multi-host` (يُصادق الأول ويمر الباقون)، و`multi-domain` (جهاز بيانات واحد وهاتف IP واحد)، و`multi-auth` (كل MAC يُصادق منفرداً).

```mermaid
sequenceDiagram
    participant E as الجهاز (Supplicant)
    participant SW as السويتش (Authenticator)
    participant ISE as ISE (RADIUS)
    E->>SW: EAPoL-Start
    SW->>E: EAP-Request/Identity
    E->>SW: EAP-Response/Identity
    SW->>ISE: RADIUS Access-Request (EAP)
    ISE-->>SW: Access-Challenge (EAP-TLS)
    SW-->>E: EAP-Request
    E->>SW: EAP-Response (شهادة)
    SW->>ISE: Access-Request
    ISE-->>SW: Access-Accept (VLAN / dACL / SGT)
    SW-->>E: EAP-Success، المنفذ مفوض
    Note over ISE,SW: لاحقاً: فحص الوضع يفشل → CoA Reauthenticate
```

#### مثال عملي

Access Port على Switch Catalyst يعمل بـ 802.1X مع رجوع إلى MAB للطابعات، ووضع `multi-auth`، ودعم CoA من ISE (`10.0.100.30`). الصيغة الكلاسيكية التالية مفهومة على أغلب الإصدارات، وتحولها منصات IOS XE الحديثة إلى نمط IBNS 2.0 (`access-session` و`policy-map type control subscriber`) عند تنفيذ `authentication convert-to new-style`.

```text
SW1(config)# aaa new-model
SW1(config)# radius server ISE1
SW1(config-radius-server)# address ipv4 10.0.100.30 auth-port 1812 acct-port 1813
SW1(config-radius-server)# key CHANGE_ME_LAB_ONLY
SW1(config-radius-server)# exit
SW1(config)# aaa group server radius ISE-GRP
SW1(config-sg-radius)# server name ISE1
SW1(config-sg-radius)# exit
SW1(config)# aaa authentication dot1x default group ISE-GRP
SW1(config)# aaa authorization network default group ISE-GRP
SW1(config)# aaa accounting dot1x default start-stop group ISE-GRP
SW1(config)# aaa server radius dynamic-author
SW1(config-locsvr-da-radius)# client 10.0.100.30 server-key CHANGE_ME_LAB_ONLY
SW1(config-locsvr-da-radius)# exit
SW1(config)# dot1x system-auth-control
SW1(config)# interface GigabitEthernet1/0/10
SW1(config-if)# switchport mode access
SW1(config-if)# switchport access vlan 10
SW1(config-if)# authentication host-mode multi-auth
SW1(config-if)# authentication order dot1x mab
SW1(config-if)# authentication priority dot1x mab
SW1(config-if)# authentication port-control auto
SW1(config-if)# mab
SW1(config-if)# dot1x pae authenticator
SW1(config-if)# spanning-tree portfast
```

التحقق (مخرجات تمثيلية مختصرة):

```text
SW1# show authentication sessions interface GigabitEthernet1/0/10 details
            Interface:  GigabitEthernet1/0/10
          MAC Address:  0050.56aa.1001
         IPv4 Address:  10.10.10.25
            User-Name:  host/pc-101.corp.example.com
               Status:  Authorized
               Domain:  DATA
       Oper host mode:  multi-auth
      Server Policies:
              Vlan Group:  Vlan: 10
               SGT Value:  10
      Method status list:
       Method           State
        dot1x           Authc Success
```

#### الأخطاء الشائعة

- **البدء بالوضع المغلق مباشرة** فتنقطع الطابعات والهواتف والأجهزة التي لا تملك Supplicant.
- **نسيان `dot1x system-auth-control`** فلا تعمل 802.1X على أي Port رغم إعداد الـ Interfaces.
- **غياب `aaa server radius dynamic-author`** فلا يستطيع ISE إرسال CoA، ويتوقف فحص الوضع عند مرحلة الإصلاح.
- **منح أجهزة MAB صلاحيات واسعة** مع أن انتحال MAC سهل.
- **مهلات 802.1X الافتراضية الطويلة** تجعل الانتقال إلى MAB يستغرق وقتاً طويلاً، فيظن المستخدم أن الـ Port معطل؛ تُضبط `dot1x timeout tx-period` حسب التصميم.
- **الاعتماد على مضاد فيروسات تقليدي فقط** دون EDR، فلا رؤية لما بعد الإصابة.

#### استكشاف الأعطال

1. `show authentication sessions` (أو `show access-session` في IBNS 2.0) لمعرفة حالة كل Session وطريقتها ونتيجة التفويض.
2. في ISE راجع RADIUS Live Logs: سبب الرفض يظهر بوضوح (شهادة غير موثوقة، مستخدم غير موجود، Policy لم تطابق).
3. `debug dot1x all` و`debug radius authentication` لفترة قصيرة لرؤية تبادل EAP.
4. إذا كانت المصادقة تنجح والجهاز بلا اتصال، فتحقق من نتيجة التفويض: VLAN غير موجودة على الـ Switch، أو dACL تمنع الحركة.
5. `test aaa group ISE-GRP <user> <password> new-code` يختبر الاتصال بـ RADIUS Server.

#### نقاط مهمة للامتحان

- أدوار 802.1X: Supplicant وAuthenticator وAuthentication server؛ EAPoL على الـ Link وEAP داخل RADIUS إلى الـ Server.
- MAB للأجهزة بلا Supplicant، وWebAuth للضيوف.
- EAP-TLS يستخدم شهادات للطرفين وهو الأقوى، وPEAP يستخدم كلمة مرور داخل TLS Tunnel.
- أوضاع النشر: مراقبة ثم تأثير منخفض ثم مغلق.
- CoA (RFC 5176) يسمح لـ ISE بتغيير Session قائمة؛ يحتاج `aaa server radius dynamic-author`.
- EDR يراقب السلوك ويكتشف ما بعد الاختراق، وEPP يمنع المعروف قبل التنفيذ؛ Cisco Secure Endpoint يقدم الاثنين.

#### أسئلة مراجعة

1. كاميرا مراقبة لا تدعم 802.1X يجب أن تتصل بـ Port مفعل عليه NAC. ما الطريقة المناسبة، وما الاحتياط الأمني؟
   <details><summary>الإجابة</summary>MAB مع تنميط ISE لتأكيد أن الجهاز كاميرا فعلاً، ومنحها صلاحية ضيقة (dACL أو SGT يسمح فقط بالوصول إلى Server التسجيل)، لأن عنوان MAC يسهل انتحاله.</details>
2. نجح الحاسوب في 802.1X، ثم اكتشف فحص الوضع أن مضاد الفيروسات معطل. كيف ينتقل الجهاز إلى شبكة الإصلاح دون فصل الـ Cable؟
   <details><summary>الإجابة</summary>يرسل ISE رسالة CoA إلى الـ Switch لإعادة تفويض الـ Session، فتُطبق Policy الإصلاح (VLAN أو dACL أو SGT مقيد).</details>
3. مؤسسة تريد نشر 802.1X على 5000 Port دون مخاطرة بقطع المستخدمين. ما خطة النشر؟
   <details><summary>الإجابة</summary>البدء بوضع المراقبة لتسجيل كل الأجهزة واكتشاف الفاشلة دون منع، ثم الانتقال إلى وضع التأثير المنخفض مع ACL مسبقة، ثم إلى الوضع المغلق حيث يلزم.</details>
4. ما الفرق بين EPP وEDR في سيناريو Malware جديدة لا توقيع لها؟
   <details><summary>الإجابة</summary>EPP يعتمد كثيراً على التواقيع والسمعة فقد لا يمنعها. EDR يراقب السلوك المستمر فيكتشف نشاطاً مريباً (تشفير ملفات جماعي، اتصال بـ Server تحكم) ويتيح عزل الجهاز والتحقيق في مسار الإصابة.</details>
5. Port يتصل به هاتف IP وخلفه حاسوب. أي وضع Host تختار؟
   <details><summary>الإجابة</summary>`multi-domain`: يسمح بجهاز واحد في نطاق الصوت (الهاتف) وجهاز واحد في نطاق البيانات (الحاسوب)، ولكل منهما مصادقته.</details>

#### اللابات وبنك الأسئلة

- [Lab 14-01: أمان البنية التحتية — AAA وiACL وCoPP وuRPF و802.1X/MAB](../../../ccnp-enterprise/encor/14-network-security/labs/encor-lab-14-01-infrastructure-security/README.md) — المستوى المتقدم، ويطبق 802.1X وMAB.
- [وحدة ENCOR 14: التحكم في الوصول إلى الشبكة](../../../ccnp-enterprise/encor/14-network-security/README.md) للشرح الكامل بالإنجليزية.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/encor-350-401-v1.2/5.4.b.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).
- أقسام مرتبطة: [5.1.b المصادقة والتفويض بـ AAA](#topic-5.1.b) و[5.4.d TrustSec وMACsec](#topic-5.4.d).

<a id="topic-5.4.c"></a>
### 5.4.c — الجدار الناري من الجيل التالي (Next-generation firewall)

#### الشرح

**تطور الـ Firewalls:** مرت الـ Firewalls بثلاث مراحل رئيسية:

1. **فلترة الـ Packets غير الحالية (Stateless packet filtering):** تفحص كل Packet منفردة بالعناوين والـ Ports، مثل ACL على الـ Router. لا تعرف هل الـ Packet رد على اتصال قائم.
2. **الفحص الحالي (Stateful inspection):** يحتفظ الجدار بـ **جدول Sessions (Connection/state table)**؛ يسمح باتجاه البدء حسب الـ Policy، ويسمح بالردود تلقائياً لأنها تنتمي إلى Session معروفة، ويتحقق من تسلسل TCP. هذا هو نموذج Cisco ASA التقليدي ومستويات الأمان (Security levels) بين الـ Interfaces.
3. **الجيل التالي (NGFW):** فحص حالي **بالإضافة إلى** فهم المحتوى والسياق: أي تطبيق هذا، ومن المستخدم، وهل في الحركة استغلال لثغرة أو ملف خبيث.

**القدرات التي تميز NGFW:**

| القدرة | الشرح |
|---|---|
| رؤية التطبيقات والتحكم بها (Application Visibility and Control – AVC) | تعرّف التطبيق من سلوكه ومحتواه لا من رقم الـ Port فقط؛ فيُسمح بـ Webex ويُمنع تطبيق مشاركة ملفات حتى لو استخدم الـ Port 443. في منتجات Cisco يعتمد ذلك على محرك OpenAppID |
| منع التسلل المدمج (IPS) | تواقيع لاستغلال الثغرات، مبنية على Snort في Cisco Secure Firewall (Snort 3 في الإصدارات الحديثة) |
| فلترة الـ Links (URL filtering) | حسب الفئة (قمار، Malware، تواصل اجتماعي) والسمعة |
| حماية من الـ Malware | فحص الملفات العابرة بالسمعة وإرسال المشبوه إلى بيئة معزولة (Sandbox) |
| فك تشفير TLS | فحص المحتوى المشفر عند الحاجة وحسب الـ Policy والقانون، مع استثناء فئات حساسة كالمصارف والصحة |
| Policies قائمة على الهوية (Identity-based) | قواعد باسم المستخدم أو المجموعة بدلاً من عنوان IP، بربط الجدار بـ AD أو ISE (عبر pxGrid مثلاً)، وبـ SGT Tags |
| استخبارات التهديدات | قوائم سمعة العناوين والنطاقات من Talos، وتحديثها التلقائي |

**منتجات Cisco:** **Cisco Secure Firewall Threat Defense (FTD)** هو برنامج NGFW الذي يعمل على أجهزة Secure Firewall (سلاسل 1000 و3100 و4200 وغيرها) وكـ VM (Threat Defense Virtual) في مراكز البيانات والسحابة. يُدار عبر **Firewall Management Center (FMC)** مركزياً، أو عبر **Firewall Device Manager (FDM)** محلياً لجهاز واحد، أو عبر خدمة سحابية (Security Cloud Control / cdFMC حسب التسمية الحالية). وCisco ASA ما زال موجوداً كجدار حالي تقليدي مع VPN.

**أوضاع النشر:**

- **الوضع الموجه (Routed mode):** كل Interface في شبكة مختلفة، والجدار Layer 3 hop. الأكثر شيوعاً.
- **الوضع الشفاف (Transparent mode):** الجدار Bridge من الطبقة الثانية (Bump in the wire)، يُدخل في الشبكة دون تغيير العناوين.
- **IPS Interfaces المضمنة (Inline sets) أو السلبية (Passive):** لنشر الجهاز كـ IPS فقط.
- **التوفر العالي:** زوج نشط/احتياطي (Active/Standby) يتشارك جدول الـ Sessions عبر Link الحالة (State link) فلا تنقطع الاتصالات عند الانتقال، أو العنقدة (Clustering) لتوسيع الأداء.

**أين يوضع NGFW في تصميم المؤسسة:**

- **حافة الإنترنت:** بين الشبكة الداخلية والإنترنت وDMZ Area.
- **بين المناطق الداخلية (Internal segmentation):** أمام مركز البيانات أو بين شبكة المستخدمين وشبكة التقنيات التشغيلية (OT).
- **الفروع:** جدار مدمج في Router SD-WAN أو جهاز صغير، أو جدار سحابي ضمن SSE.
- **السحابة:** نسخ افتراضية لحماية أحمال العمل.

**ترتيب معالجة الـ Packet (مبسط):** عند وصول أول Packet في الاتصال يفحص الجدار قوائم الحظر بالسمعة (Security Intelligence)، ثم الوجهة والمصدر والـ Ports وهوية المستخدم في Policy التحكم بالوصول (Access control policy). وبما أن التطبيق لا يُعرف من أول Packet، تُمرر Packets قليلة حتى يتعرف المحرك على التطبيق، ثم تُطبق القاعدة النهائية (Allow مع فحص IPS والملفات، أو Block، أو Trust الذي يمرر دون فحص عميق). ودقة الترتيب تختلف حسب الإصدار؛ ففي FTD مثلاً تُقيّم Policy التصفية المسبقة (Prefilter policy) في محرك LINA قبل محرك Snort، فتستطيع تمرير حركة سريعاً (Fastpath) أو حظرها قبل فحص السمعة، وتسبق Policy فك التشفير وPolicy الهوية قواعدَ التحكم بالوصول. والفكرة الثابتة أن التعرف على التطبيق يحتاج عدة Packets.

```mermaid
flowchart TD
    P["أول حزمة في الاتصال"] --> SI{"Security Intelligence<br/>سمعة IP/URL/DNS"}
    SI -->|"خبيث"| BL["حظر"]
    SI -->|"سليم"| PRE{"قواعد L3/L4<br/>المصدر والوجهة والمنفذ والمنطقة"}
    PRE --> APP["تعرّف التطبيق والمستخدم<br/>(AVC + Identity)"]
    APP --> AC{"قاعدة Access Control"}
    AC -->|"Block"| BL
    AC -->|"Trust"| FWD["تمرير بلا فحص عميق"]
    AC -->|"Allow"| DEEP["IPS + فحص الملفات + URL"]
    DEEP -->|"تهديد"| BL
    DEEP -->|"سليم"| FWD
```

#### مثال عملي

**تصميم NGFW Policy لحافة الإنترنت.** الـ Areas: `INSIDE` (المستخدمون `10.10.0.0/16`)، و`DMZ` (Server ويب عام `192.0.2.10` بعد NAT)، و`OUTSIDE`. المطلوب: السماح للمستخدمين بالويب مع فحص كامل، ومنع فئات URL محددة، والسماح لفريق المالية وحده بتطبيق مصرفي، والسماح من الإنترنت إلى Server الويب على 443 فقط مع IPS.

| الترتيب | المصدر | الوجهة | التطبيق / الـ Port | المستخدم | الإجراء | الفحص |
|---|---|---|---|---|---|---|
| 1 | أي | أي | — | — | Block (Security Intelligence) | قوائم سمعة Talos |
| 2 | INSIDE | OUTSIDE | فئات URL: Malware، تصيد، قمار | أي | Block | — |
| 3 | INSIDE | OUTSIDE | تطبيق مصرفي محدد | مجموعة FINANCE | Allow | IPS + ملفات |
| 4 | INSIDE | OUTSIDE | تطبيق مصرفي محدد | أي | Block | — |
| 5 | INSIDE | OUTSIDE | HTTP/HTTPS وPorts ويب | أي | Allow | IPS + ملفات + URL |
| 6 | OUTSIDE | DMZ `192.0.2.10` | TCP 443 | — | Allow | IPS بـ Policy Servers الويب |
| 7 | DMZ | INSIDE | أي | — | Block | — |
| Default | — | — | — | — | Block مع تسجيل | — |

**قراءة التصميم:**

- القاعدة 3 قبل 4 لأن أول تطابق يفوز؛ ولو عُكست لمُنع فريق المالية أيضاً.
- القاعدة 7 تمنع DMZ Server المخترق من الوصول إلى الداخل، وهذا جوهر فكرة DMZ.
- لا نستخدم `Trust` للويب العام لأنه يلغي فحص IPS والملفات.
- لفك TLS Decryption policy تستثني فئات المصارف والصحة لاعتبارات الخصوصية والقانون.
- الهوية تأتي من ISE أو من خدمة هوية مرتبطة بـ Active Directory، فتصبح القاعدة 3 صحيحة حتى لو تغيرت عناوين IP للمستخدمين.

#### الأخطاء الشائعة

- **ترتيب القواعد الخاطئ** حيث تأتي قاعدة عامة قبل قاعدة استثناء.
- **الاعتماد على رقم الـ Port** في عصر يمر فيه كل شيء تقريباً عبر 443، وتجاهل AVC.
- **استخدام إجراء Trust بكثرة** لتحسين الأداء، فتمر الحركة دون IPS.
- **عدم فك TLS ولا تحليل بديل** فتصبح أغلب الحركة غير مرئية لمحركات الفحص.
- **إهمال التوفر العالي وLink الحالة:** عند فشل الجهاز تنقطع كل الـ Sessions.
- **توجيه غير متماثل (Asymmetric routing):** يرى الجدار اتجاهاً واحداً من الاتصال فيسقط الردود لأنها لا تنتمي إلى Session معروفة.

#### استكشاف الأعطال

1. **تطبيق مسموح يُحظر:** راجع أحداث الاتصال (Connection events) في مدير الجدار لترى أي قاعدة طابقت فعلاً، وهل تعرّف المحرك على التطبيق كما توقعت.
2. **الاتصال يفشل بعد Packets قليلة:** غالباً قاعدة تعتمد على التطبيق أو URL تطابق بعد التعرف عليه، أو IPS أسقط الحركة؛ راجع أحداث التسلل (Intrusion events).
3. **أداة packet-tracer** في FTD/ASA تحاكي مرور Package وتعرض كل مرحلة (التوجيه، NAT، القاعدة المطابقة) والقرار النهائي، و**الالتقاط (capture)** على الـ Interfaces يؤكد وصول الـ Packages فعلاً.
4. **فقدان الـ Sessions عند الانتقال في التوفر العالي:** تحقق من Link الحالة وتزامن الإعداد بين الجهازين.
5. **ردود مسقطة:** تحقق من التوجيه المتماثل عبر الجدار في الاتجاهين.

#### نقاط مهمة للامتحان

- الجدار الحالي يحتفظ بجدول Sessions ويسمح بالردود تلقائياً؛ NGFW يضيف AVC وIPS وURL وفحص الملفات والهوية وفك TLS.
- NGFW يتعرف على التطبيق من المحتوى والسلوك لا من الـ Port فقط.
- Cisco Secure Firewall Threat Defense يُدار مركزياً عبر FMC أو محلياً عبر FDM، وIPS فيه مبني على Snort.
- أوضاع النشر: موجه (L3) أو شفاف (L2)، وIPS مضمن أو سلبي.
- التوفر العالي النشط/الاحتياطي يتشارك جدول الـ Sessions عبر Link الحالة.
- ترتيب القواعد يحدد النتيجة: أول تطابق يفوز.

#### أسئلة مراجعة

1. مؤسسة تريد منع تطبيق مشاركة ملفات يعمل على الـ Port 443، دون منع باقي مواقع الويب. هل يكفي Firewall حالي تقليدي؟
   <details><summary>الإجابة</summary>لا. الجدار التقليدي يرى TCP 443 فقط ولا يميز التطبيق. يلزم NGFW بقدرة AVC للتعرف على التطبيق من سلوكه ومحتواه ثم حظره.</details>
2. تريد إدخال Firewall بين Switch التوزيع والـ Router دون تغيير أي عنوان IP في الشبكة. أي وضع تختار؟
   <details><summary>الإجابة</summary>الوضع الشفاف (Transparent)، لأن الجدار يعمل كـ Bridge من الطبقة الثانية فلا يحتاج تغيير العناوين أو التوجيه.</details>
3. قاعدة «السماح لمجموعة HR بالوصول إلى نظام الرواتب» تعمل اليوم وتفشل غداً بعد تغير عناوين DHCP. كيف تجعلها ثابتة؟
   <details><summary>الإجابة</summary>بجعلها قائمة على الهوية: ربط الجدار بمصدر هوية (ISE أو AD) واستخدام اسم المجموعة في القاعدة، أو استخدام SGT Tags، بدلاً من عناوين IP.</details>
4. بعد نشر NGFW صارت بعض الاتصالات تنقطع، وتبين أن الذهاب يمر بالجدار والعودة تمر بمسار آخر. لماذا تسقط الردود؟
   <details><summary>الإجابة</summary>لأن الجدار الحالي لا يرى بداية الاتصال في جدول الـ Sessions (أو لا يرى الاتجاه المعاكس)، فيعتبر الـ Packets غير منتمية لـ Session صحيحة ويسقطها. الحل ضمان التوجيه المتماثل عبر الجدار.</details>
5. لماذا يُعد استخدام إجراء Trust لكل حركة الويب الصادرة خطأً تصميمياً؟
   <details><summary>الإجابة</summary>لأن Trust يمرر الحركة دون فحص IPS والملفات وURL، فيخسر الجدار قيمته كـ NGFW ويصبح جداراً حالياً عادياً لهذه الحركة.</details>

#### اللابات وبنك الأسئلة

- لا يوجد في المستودع Lab مخصص لـ NGFW لأن الموضوع وصفي في هذا الامتحان؛ أقرب مادة هي [وحدة ENCOR 14: مكونات التصميم الأمني](../../../ccnp-enterprise/encor/14-network-security/README.md).
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/encor-350-401-v1.2/5.4.c.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).
- أقسام مرتبطة: [5.4.a الدفاع ضد التهديدات](#topic-5.4.a) و[5.2.a قوائم ACL غير الحالية](#topic-5.2.a).

<a id="topic-5.4.d"></a>
### 5.4.d — TrustSec وMACsec

#### الشرح

هاتان التقنيتان تكملان بعضهما: **TrustSec** يجيب عن «من يُسمح له بالتحدث مع من؟» عبر Policy قائمة على المجموعات بدلاً من العناوين، و**MACsec** يجيب عن «كيف نمنع التنصت والعبث بالـ Frames على السلك؟» عبر تشفير الطبقة الثانية.

**أولاً: Cisco TrustSec**

المشكلة التي يحلها: ACL Policies التقليدية مبنية على عناوين IP، والعناوين تتغير (DHCP، تنقل المستخدمين، الشبكات الافتراضية)، فتتضخم القوائم وتصعب صيانتها على مئات الأجهزة. TrustSec يعطي كل جهاز أو مستخدم **Tag (Security Group Tag – SGT)**، وهو رقم من 16 بت يمثل الدور (موظف، متعاقد، كاميرا، Server مالية)، ثم تُكتب الـ Policy بين الـ Tags: «المتعاقدون لا يصلون إلى Servers المالية»، أياً كانت العناوين. وتسمى الوظائف الثلاث:

1. **التصنيف (Classification):** إسناد SGT للجهاز.
   - **ديناميكي:** ISE يعيد SGT ضمن نتيجة التفويض بعد 802.1X أو MAB أو WebAuth (القسم 5.4.b).
   - **ثابت:** ربط عنوان أو شبكة بـ Tag (IP-to-SGT)، أو VLAN بـ Tag (VLAN-to-SGT)، أو Port بـ Tag؛ ويُستخدم للـ Servers والأجهزة التي لا تُصادق.
2. **النشر (Propagation):** نقل الـ Tag عبر الشبكة إلى نقطة الفرض.
   - **الـ Tag المضمن (Inline tagging):** يُضاف الـ Tag داخل Ethernet Frame في Header Cisco Metadata (CMD) بنوع Frame `0x8909`، ويتطلب عتاداً يدعمه على طرفي الـ Link. وفي SD-Access يُنقل الـ Tag داخل VXLAN Header، وفي SD-WAN وIPsec يمكن نقله في Headers الـ Tunnels حسب المنصة.
   - **بروتوكول تبادل SGT (SGT Exchange Protocol – SXP):** يعمل فوق TCP على الـ Port 64999، وينقل جداول ربط IP-to-SGT من جهاز يعرفها (Speaker) إلى جهاز يفرض الـ Policy (Listener) عبر أجهزة لا تدعم الـ Tag المضمن.
3. **الفرض (Enforcement):** تطبيق الـ Policy. على الـ Switches والـ Routers عبر **SGACL** (قائمة تحكم تُطبق بين Tag المصدر وTag الوجهة) وتُفرض غالباً عند الخروج (Egress) قرب الوجهة، وتُنزل من ISE على شكل مصفوفة (Matrix): صفوف للمصدر وأعمدة للوجهة. وعلى الـ Firewalls تُكتب قواعد تستخدم الـ Tags مباشرة.

**مثال مصفوفة Policy:**

| المصدر \ الوجهة | Finance_Servers (SGT 20) | Web_Servers (SGT 30) | Cameras (SGT 40) |
|---|---|---|---|
| Employees (SGT 10) | Permit HTTPS | Permit IP | Deny IP |
| Contractors (SGT 15) | Deny IP | Permit HTTPS | Deny IP |
| Cameras (SGT 40) | Deny IP | Deny IP | Deny IP (منع الحركة الجانبية) |

TrustSec هو أساس **التقسيم الدقيق (Micro-segmentation)** في SD-Access، حيث يتحكم SGT في الحركة داخل الشبكة الافتراضية الواحدة (VN)، بينما يفصل VRF/VN بين الشبكات الكبرى (Macro-segmentation).

**ثانياً: MACsec (IEEE 802.1AE)**

MACsec يشفر الـ Frames ويتحقق من سلامتها **Hop-by-hop** على الطبقة الثانية: يُفك التشفير عند كل جهاز ليتمكن من التحويل، ثم يُعاد التشفير على الـ Link التالية. يستخدم AES-GCM بمفتاح 128 أو 256 بت، ويضيف Header SecTAG وقيمة تحقق ICV إلى الـ Frame، فيزيد حجمه (نحو 32 بايت عادة) وهو ما يجب حسابه في MTU. يحمي من التنصت على الـ Links (في الخزائن، وبين المباني، وعبر Links مستأجرة من الطبقة الثانية) ومن حقن الـ Frames.

**إدارة المفاتيح:** يتفق الطرفان على المفاتيح عبر **بروتوكول MKA (MACsec Key Agreement)** المعرف في IEEE 802.1X-2010. وهناك حالتان:

| الحالة | الطرفان | مصدر المفتاح الرئيسي |
|---|---|---|
| Link سفلية (Downlink) | جهاز المستخدم والـ Switch | يُشتق من Session 802.1X (EAP) مع ISE، ويحتاج Supplicant يدعم MACsec |
| Uplink | Switch إلى Switch أو Router | مفتاح مشترك مسبق (PSK) بسلسلة مفاتيح MKA، أو 802.1X بين الجهازين |

واستخدمت TrustSec في بداياتها بروتوكول Cisco الخاص SAP (Security Association Protocol) لتبادل مفاتيح MACsec بين الـ Switches (مع `cts manual` أو `cts dot1x`)، وما زال مدعوماً على بعض المنصات؛ أما اليوم فـ MKA المعياري هو الخيار المفضل.

**الفرق بين MACsec وIPsec:** MACsec على الطبقة الثانية وHop بـ Hop وبسرعة خط كاملة في الـ Hardware، وIPsec على الطبقة الثالثة ومن طرف إلى طرف عبر شبكات موجهة.

```mermaid
flowchart LR
    PC["PC<br/>802.1X → SGT 10"] -- "MACsec downlink<br/>(MKA من 802.1X)" --- ACC["Access SW<br/>تصنيف"]
    ACC -- "MACsec uplink (MKA PSK)<br/>+ وسم مضمن CMD" --- DIST["Distribution SW"]
    DIST -- "SXP TCP 64999<br/>IP→SGT" --- DC["DC SW / Firewall<br/>فرض SGACL"]
    DC --- SRV["Finance server<br/>SGT 20 ثابت"]
    ISE["ISE"] -. "SGT + مصفوفة SGACL" .-> ACC
    ISE -. "SGACL" .-> DC
```

#### مثال عملي

**الجزء الأول — MACsec بين اثنين من الـ Switches بمفتاح مشترك عبر MKA:**

```text
DSW1(config)# key chain MKA-KC macsec
DSW1(config-keychain-macsec)# key 01
DSW1(config-keychain-macsec-key)# cryptographic-algorithm aes-128-cmac
DSW1(config-keychain-macsec-key)# key-string CHANGE_ME_LAB_ONLY
DSW1(config-keychain-macsec-key)# exit
DSW1(config-keychain-macsec)# exit
DSW1(config)# mka policy MKA-POL
DSW1(config-mka-policy)# macsec-cipher-suite gcm-aes-128
DSW1(config-mka-policy)# exit
DSW1(config)# interface TenGigabitEthernet1/1/1
DSW1(config-if)# macsec network-link
DSW1(config-if)# mka policy MKA-POL
DSW1(config-if)# mka pre-shared-key key-chain MKA-KC
```

يُكرر الإعداد نفسه على الـ Switch المقابل. ملاحظة: في الجهاز الحقيقي يجب أن يكون `key-string` سلسلة سداسية عشرية بطول يناسب الخوارزمية (32 رمزاً لـ aes-128-cmac)، ورقم المفتاح (CKN) متطابقاً على الطرفين. هنا نكتب العنصر النائب المعتمد في المستودع.

التحقق (مخرجات تمثيلية مختصرة):

```text
DSW1# show mka sessions
Total MKA Sessions....... 1
      Secured Sessions... 1
      Pending Sessions... 0
Interface      Local-TxSCI         Policy-Name      Inherited         Key-Server
Port-ID        Peer-RxSCI          MACsec-Peers     Status            CKN
Te1/1/1        00a3.d14f.1a01/0013 MKA-POL          NO                YES
19             00a3.d14f.2b01/0013 1                Secured           01
DSW1# show macsec summary
Interface                     Transmit SC         Receive SC
TenGigabitEthernet1/1/1          1                   1
```

**الجزء الثاني — TrustSec يدوي: Tag ثابت لـ Server وفرض SGACL:**

```text
DC-SW(config)# cts role-based enforcement
DC-SW(config)# cts role-based sgt-map 10.50.0.10 sgt 20
DC-SW(config)# ip access-list role-based CONTRACTOR-TO-FIN
DC-SW(config-rb-acl)# deny ip log
DC-SW(config-rb-acl)# exit
DC-SW(config)# cts role-based permissions from 15 to 20 CONTRACTOR-TO-FIN
DC-SW(config)# cts sxp enable
DC-SW(config)# cts sxp default password CHANGE_ME_LAB_ONLY
DC-SW(config)# cts sxp connection peer 10.0.1.2 source 10.0.1.1 password default mode peer speaker
```

هنا `DC-SW` يستقبل جداول IP-to-SGT من Switch الوصول (`10.0.1.2`) الذي يعمل Speaker، وتعني `mode peer speaker` أن الطرف الآخر هو المتحدث، فيكون هذا الجهاز مستمعاً. في الشبكات الكبيرة تأتي المصفوفة والـ Tags من ISE بدلاً من الإعداد اليدوي. للتحقق: `show cts role-based sgt-map all` يعرض الربط، و`show cts role-based permissions` يعرض المصفوفة، و`show cts role-based counters` يعرض عدد الـ Packets المسموحة والمرفوضة لكل زوج Tags، و`show cts sxp connections` يعرض حالة SXP Sessions.

#### الأخطاء الشائعة

- **نسيان `cts role-based enforcement`** فتُنزّل الـ Policies ولا تُفرض.
- **عدم تطابق MKA على الطرفين:** مفتاح أو CKN أو مجموعة تشفير مختلفة، فلا تقوم الـ Session وينقطع الـ Link إن كانت الـ Policy تمنع الحركة غير المشفرة.
- **تجاهل زيادة حجم الـ Frame** بسبب MACsec وCMD Tag، فتظهر مشكلات MTU في الـ Packets الكبيرة.
- **Tag مضمن على Link طرفها الآخر لا يدعمه** فتُسقط الـ Frames؛ هنا يُستخدم SXP.
- **خلط اتجاه SXP:** الطرفان كلاهما مستمع أو كلاهما متحدث، فلا تُنقل الجداول.
- **الظن أن MACsec تشفير من طرف إلى طرف:** هو Hop بـ Hop، والـ Frame مكشوف داخل كل Switch.

#### استكشاف الأعطال

1. **MACsec لا يعمل:** `show mka sessions` لمعرفة الحالة (Secured أو Pending)، و`show mka sessions interface <if> detail` للتفاصيل، و`show macsec interface <if>` لعدادات الـ Frames المشفرة والمسقطة. تأكد من دعم الـ Port والـ License لـ MACsec على المنصة.
2. **حركة تُرفض بلا سبب ظاهر:** `show cts role-based counters` يحدد زوج الـ Tags الذي يُرفض، ثم `show cts role-based sgt-map` لتأكيد الـ Tag المسند لكل عنوان.
3. **الجهاز يحمل Tag خاطئاً:** راجع نتيجة التفويض في ISE وSession الـ Switch (`show authentication sessions ... details` تعرض SGT).
4. **SXP لا ينقل الربط:** `show cts sxp connections` يعرض حالة الـ Session (On/Off) والدور؛ تحقق من الوصول على TCP 64999 وتطابق كلمة المرور وعناوين المصدر.

#### نقاط مهمة للامتحان

- TrustSec ثلاث وظائف: تصنيف (ديناميكي من ISE أو ثابت)، ونشر (Tag مضمن CMD أو SXP)، وفرض (SGACL غالباً عند الخروج).
- SGT رقم من 16 بت يمثل دوراً، والـ Policy مصفوفة بين Tag المصدر وTag الوجهة مستقلة عن العناوين.
- SXP يعمل على TCP 64999 بين Speaker وListener لنقل جداول IP-to-SGT.
- MACsec هو IEEE 802.1AE: تشفير الطبقة الثانية Hop بـ Hop بخوارزمية AES-GCM.
- MKA (ضمن 802.1X-2010) يدير مفاتيح MACsec: من 802.1X للـ Link السفلية، ومن PSK أو 802.1X للـ Uplink.
- MACsec يزيد حجم الـ Frame ويجب مراعاة MTU.

#### أسئلة مراجعة

1. Switch وصول قديم لا يدعم الـ Tag المضمن، والـ Policy تُفرض في Switch مركز البيانات. كيف تصل معلومات SGT إلى نقطة الفرض؟
   <details><summary>الإجابة</summary>عبر SXP: Switch الوصول (Speaker) يرسل جدول ربط IP-to-SGT إلى Switch مركز البيانات (Listener) عبر TCP 64999، فيعرف الأخير Tag كل عنوان مصدر.</details>
2. مؤسسة تستأجر Ethernet Link من الطبقة الثانية بين مبنيين وتخشى التنصت عليها. ما الحل الأنسب ولماذا؟
   <details><summary>الإجابة</summary>MACsec بين الـ Switches الاثنين على طرفي الـ Link مع MKA ومفتاح مشترك، لأنه يشفر الـ Frames بسرعة الخط في الـ Hardware ويحمي من التنصت والحقن على تلك الـ Link.</details>
3. لماذا يُعد TrustSec أسهل صيانة من ACL مبنية على العناوين في شبكة فيها آلاف المستخدمين المتنقلين؟
   <details><summary>الإجابة</summary>لأن الـ Policy تُكتب بين الأدوار (SGT) لا بين العناوين، فلا تتغير عند تغير عنوان المستخدم أو مكانه؛ ISE يسند الـ Tag عند الدخول، والمصفوفة واحدة تُنزل إلى كل نقاط الفرض.</details>
4. بعد تفعيل MACsec على Uplink صارت الـ Packets الكبيرة تفشل والصغيرة تعمل. ما التفسير؟
   <details><summary>الإجابة</summary>MACsec (ومعه CMD Tag إن وُجد) يزيد حجم الـ Frame، فيتجاوز MTU الـ Link أو الأجهزة الوسيطة؛ يجب رفع MTU على الـ Link أو ضبط الحجم المناسب.</details>
5. جهاز يحمل SGT 15، والمصفوفة تمنع 15 إلى 20، لكن العداد لا يُظهر أي رفض والحركة تمر. ما أول ما تتحقق منه؟
   <details><summary>الإجابة</summary>أن `cts role-based enforcement` مفعل على جهاز الفرض (وعلى الـ VLAN المعنية حيث يلزم)، وأن عنوان الوجهة مربوط فعلاً بالـ Tag 20 في `show cts role-based sgt-map`.</details>

#### اللابات وبنك الأسئلة

- [Lab 12-01: Fabric SD-Access — LISP وIS-IS في الطبقة السفلية](../../../ccnp-enterprise/encor/12-sd-access/labs/encor-lab-12-01-lisp-fabric-isis-underlay/README.md) — المستوى المتقدم، لفهم موقع SGT في Fabric SD-Access.
- [Lab 14-01: أمان البنية التحتية — 802.1X/MAB](../../../ccnp-enterprise/encor/14-network-security/labs/encor-lab-14-01-infrastructure-security/README.md) — المستوى المتقدم، وهو أساس التصنيف الديناميكي.
- [وحدة ENCOR 14: أمان الشبكة](../../../ccnp-enterprise/encor/14-network-security/README.md) و[وحدة ENCOR 12: SD-Access](../../../ccnp-enterprise/encor/12-sd-access/README.md) للشرح الكامل بالإنجليزية.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/encor-350-401-v1.2/5.4.d.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).
- أقسام مرتبطة: [5.4.b أمان الأجهزة الطرفية و802.1X](#topic-5.4.b).
