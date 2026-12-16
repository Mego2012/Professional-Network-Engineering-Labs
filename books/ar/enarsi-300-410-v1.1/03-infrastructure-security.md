## الفصل 3 — أمان البنية التحتية (Infrastructure Security)

يغطي هذا الفصل المجال الرسمي 3.0، ووزنه 20% من الامتحان. وموضوعه ليس جدار الحماية ولا أمن المستخدمين، بل حماية الراوتر والسويتش نفسيهما: من يدخل إلى الجهاز وماذا يحق له أن يفعل (AAA)، وأي حركة تعبر الواجهات (قوائم IPv4 وIPv6)، وكيف نرفض العناوين المزوّرة (uRPF)، وكيف نحمي المعالج المركزي من الإغراق (CoPP)، وكيف نحمي الحافة الأولى لشبكات IPv6 من الراوترات والخوادم المزيفة (IPv6 First Hop Security).

صياغة المخطط هنا تبدأ في أغلبها بالفعل «Troubleshoot»، أي أن الامتحان لا يكتفي بأن تعرف الأمر، بل يعطيك إعداداً فيه خطأ واحد ومخرجات `show` أو `debug` وعليك أن تحدد السبب. لذلك يركز كل قسم على الدليل الذي تتركه الميزة في المخرجات: العدادات، ورسائل السجل، وحالات الخادم، وكيف تميز بين الإعداد الصحيح الذي لا يعمل بسبب شيء آخر، والإعداد الخاطئ نفسه. الموضوع 3.4 وحده صياغته «Describe»، فالمطلوب فيه فهم المفاهيم والأدوار لا إتقان كل أمر.

<a id="topic-3.1"></a>
### 3.1 — استكشاف أعطال أمان الأجهزة باستخدام AAA في IOS: TACACS+ وRADIUS وقاعدة البيانات المحلية (Troubleshoot device security using IOS AAA (TACACS+, RADIUS, local database))

#### الشرح

**AAA** اختصار لثلاث وظائف منفصلة: **المصادقة (Authentication)** وتجيب عن سؤال «من أنت؟»، و**التفويض (Authorization)** وتجيب عن «ماذا يحق لك أن تفعل؟»، و**المحاسبة (Accounting)** وتسجل «ماذا فعلت ومتى؟». في IOS لا تعمل أي من أوامر AAA قبل تفعيل النموذج الجديد بالأمر `aaa new-model`. ومن لحظة تفعيله يتغير سلوك الجهاز جذرياً: تُهمل كلمات المرور المكتوبة تحت الخطوط بالأمر `password`، ويصبح الدخول خاضعاً لقوائم الطرق. وإذا لم تُعرّف قائمة `default` لتسجيل الدخول، يستخدم الجهاز قاعدة البيانات المحلية على خطوط VTY، فمن لم يُنشئ مستخدماً محلياً قبل تفعيل AAA قد يغلق الباب على نفسه.

**قائمة الطرق (Method list):** هي قلب AAA. كل قائمة اسمها إما `default` (تُطبق تلقائياً على كل الخطوط والواجهات) أو اسم تختاره (يُطبق يدوياً على خط معين). وتحتوي القائمة على طرق مرتبة مثل `group TAC-GRP` ثم `local` ثم `none`. والقاعدة الأهم في الامتحان: ينتقل IOS إلى الطريقة التالية **فقط عند الخطأ (ERROR)**، أي عندما لا يرد الخادم أو لا يمكن الوصول إليه. أما إذا رد الخادم بالرفض (FAIL) لأن كلمة المرور خاطئة، فالرفض نهائي ولا يُجرب `local`. هذا يفسر حالة شائعة: مستخدم موجود محلياً لكنه غير موجود على خادم TACACS+، فيُرفض دخوله رغم أن `local` موجودة في القائمة.

**أنواع القوائم الرئيسية:**

| الوظيفة | الصيغة | يُطبق على الخط بالأمر |
|---|---|---|
| مصادقة الدخول | `aaa authentication login <list> <methods>` | `login authentication <list>` |
| مصادقة enable | `aaa authentication enable default <methods>` | تُطبق عالمياً |
| تفويض الجلسة (EXEC) | `aaa authorization exec <list> <methods>` | `authorization exec <list>` |
| تفويض الأوامر | `aaa authorization commands <level> <list> <methods>` | `authorization commands <level> <list>` |
| محاسبة الجلسات | `aaa accounting exec <list> start-stop <methods>` | `accounting exec <list>` |
| محاسبة الأوامر | `aaa accounting commands <level> <list> start-stop <methods>` | `accounting commands <level> <list>` |

**مقارنة TACACS+ وRADIUS:**

| البند | TACACS+ | RADIUS |
|---|---|---|
| النقل | TCP المنفذ 49 | UDP، المنافذ القياسية 1812 للمصادقة و1813 للمحاسبة (والقديمة 1645 و1646) |
| التشفير | يشفر جسم الرسالة كاملاً | يخفي كلمة المرور فقط |
| فصل الوظائف | يفصل المصادقة والتفويض والمحاسبة | يدمج المصادقة والتفويض في رد واحد |
| تفويض كل أمر | مدعوم ومستخدم لإدارة الأجهزة | محدود في إدارة الأجهزة |
| الاستخدام المعتاد | إدارة أجهزة الشبكة | وصول المستخدمين إلى الشبكة (802.1X وVPN) |
| المعيار | بروتوكول طورته Cisco ثم نُشر وصفه في RFC 8907 (معلوماتي) | معيار مفتوح من IETF (RFC 2865 للمصادقة وRFC 2866 للمحاسبة) |

**الإعداد الحديث للخوادم:** يُعرّف الخادم ككائن مسمى (`tacacs server NAME` أو `radius server NAME`) فيه العنوان والمفتاح المشترك، ثم يُضم إلى مجموعة خوادم (`aaa group server tacacs+ GRP`). ويُحدد عنوان المصدر بالأمر `ip tacacs source-interface` أو `ip radius source-interface`، لأن الخادم يتحقق من عنوان العميل (الراوتر) قبل أن يقبل الطلب. فإذا خرج الطلب من واجهة غير متوقعة، رفضه الخادم أو تجاهله، وسيبدو الأمر للراوتر كأن الخادم لا يرد.

**قاعدة البيانات المحلية (Local database):** حسابات `username` على الجهاز نفسه. تُستخدم وحدها في الأجهزة الصغيرة، أو طريقةً احتياطية (Fallback) بعد الخادم. وفيها كلمتان مفتاحيتان: `local` لا تميز حالة الأحرف في اسم المستخدم، و`local-case` تميزها. ويُفضل حفظ كلمات المرور بـ `algorithm-type scrypt secret` بدلاً من `password`.

**التفويض ومستوى الصلاحية:** بعد نجاح المصادقة، يضع الجهاز المستخدم في مستوى الصلاحية 1 ما لم يحصل على مستوى آخر من التفويض. لذلك إذا ضبطت خادم TACACS+ ليعطي `priv-lvl=15` ونسيت `aaa authorization exec`، سيدخل المستخدم بعلامة `>` لا `#`. ومع RADIUS يُرسل المستوى عادة في الخاصية `cisco-avpair = "shell:priv-lvl=15"`. وتفويض الأوامر لا يُطبق على خط الكونسول إلا بعد الأمر `aaa authorization console`. أما أوامر وضع الإعداد فتخضع للتفويض افتراضياً بمجرد ضبط `aaa authorization commands` على المستوى المناسب، والأمر `no aaa authorization config-commands` هو الذي يوقف تفويضها (والأمر `aaa authorization config-commands` يعيد الوضع الافتراضي).

**المحاسبة:** الخيار `start-stop` يرسل سجلاً عند البداية وآخر عند النهاية، و`stop-only` عند النهاية فقط. محاسبة الأوامر مع TACACS+ تعطي سجلاً لكل أمر كتبه كل مدير، وهو مطلب تدقيق شائع.

**التصميم السليم:** قائمة مسماة للكونسول تعتمد على `local` حتى لا تُقفل الكونسول عند تعطل الخوادم، وقائمة لخطوط VTY تبدأ بمجموعة الخوادم ثم `local`، وخادمان على الأقل في المجموعة، وحساب محلي طارئ واحد بمستوى 15.

#### مثال عملي

R1 يدير الدخول عبر خادمَي TACACS+ في شبكة الإدارة `10.0.100.0/24`، مع حساب محلي احتياطي، وكونسول لا يعتمد على الشبكة.

```text
R1(config)# username breakglass privilege 15 algorithm-type scrypt secret CHANGE_ME_LAB_ONLY
R1(config)# aaa new-model
R1(config)# tacacs server TAC1
R1(config-server-tacacs)# address ipv4 10.0.100.10
R1(config-server-tacacs)# key CHANGE_ME_LAB_ONLY
R1(config-server-tacacs)# exit
R1(config)# tacacs server TAC2
R1(config-server-tacacs)# address ipv4 10.0.100.11
R1(config-server-tacacs)# key CHANGE_ME_LAB_ONLY
R1(config-server-tacacs)# exit
R1(config)# aaa group server tacacs+ TAC-GRP
R1(config-sg-tacacs+)# server name TAC1
R1(config-sg-tacacs+)# server name TAC2
R1(config-sg-tacacs+)# ip tacacs source-interface GigabitEthernet0/1
R1(config-sg-tacacs+)# exit
R1(config)# aaa authentication login CON-AUTH local
R1(config)# aaa authentication login VTY-AUTH group TAC-GRP local
R1(config)# aaa authorization exec VTY-AUTH group TAC-GRP local if-authenticated
R1(config)# aaa authorization commands 15 VTY-AUTH group TAC-GRP local if-authenticated
R1(config)# aaa accounting exec VTY-AUTH start-stop group TAC-GRP
R1(config)# aaa accounting commands 15 VTY-AUTH start-stop group TAC-GRP
R1(config)# line con 0
R1(config-line)# login authentication CON-AUTH
R1(config-line)# line vty 0 4
R1(config-line)# login authentication VTY-AUTH
R1(config-line)# authorization exec VTY-AUTH
R1(config-line)# authorization commands 15 VTY-AUTH
R1(config-line)# accounting exec VTY-AUTH
R1(config-line)# accounting commands 15 VTY-AUTH
```

اختبار المصادقة من الراوتر نفسه دون فتح جلسة جديدة، ثم فحص الخوادم (مخرجات تمثيلية):

```text
R1# test aaa group TAC-GRP netadmin CHANGE_ME_LAB_ONLY legacy
Attempting authentication test to server-group TAC-GRP using tacacs+
User was successfully authenticated.

R1# show tacacs
Tacacs+ Server -  public  :
               Server name: TAC1
            Server address: 10.0.100.10
               Server port: 49
              Socket opens:         12
             Socket closes:         12
             Socket aborts:          0
             Socket errors:          0
           Socket Timeouts:          0
   Failed Connect Attempts:          0
        Total Packets Sent:         36
        Total Packets Recv:         36
```

لو كانت `Failed Connect Attempts` تزيد مع كل محاولة، فالمشكلة اتصال TCP إلى المنفذ 49 (توجيه أو قائمة وصول أو خادم متوقف)، وسينتقل IOS إلى `TAC2` ثم إلى `local`. أما لو كانت الحزم تُرسل وتُستقبل والدخول يُرفض، فالمشكلة في المفتاح أو في حساب المستخدم على الخادم.

```mermaid
flowchart TD
  A["محاولة دخول على VTY"] --> B{"هل يرد TAC1؟"}
  B -- "لا: ERROR" --> C{"هل يرد TAC2؟"}
  B -- "نعم" --> D{"قبول أم رفض؟"}
  C -- "نعم" --> D
  C -- "لا: ERROR" --> E["الطريقة التالية: local"]
  D -- "PASS" --> F["تفويض exec ومستوى الصلاحية"]
  D -- "FAIL" --> G["رفض نهائي ولا تجربة لـ local"]
  E --> F
```

#### الأخطاء الشائعة

- **تفعيل `aaa new-model` قبل إنشاء حساب محلي:** تصبح خطوط VTY معتمدة على قاعدة بيانات فارغة فيُقفل الدخول عن بعد.
- **توقع الرجوع إلى `local` عند رفض الخادم:** الرجوع يحدث عند عدم الرد فقط.
- **مفتاح مشترك مختلف** بين الراوتر والخادم. مع TACACS+ تظهر الحزم مُرسلة ومستقبلة لكن الجلسة تفشل، ومع RADIUS يتجاهل الخادم الطلب أو يسجل خطأ في التوقيع.
- **عنوان المصدر:** الخادم يعرّف العميل بعنوان واجهة معينة والطلب يخرج من واجهة أخرى.
- **نسيان `aaa authorization exec`** فيدخل المستخدم بمستوى 1 رغم أن الخادم يعطيه 15.
- **تفويض الأوامر دون `if-authenticated` أو `local` احتياطية:** عند تعطل الخادم لا يستطيع أحد تنفيذ أي أمر من مستوى 15، حتى `configure terminal`.
- **منافذ RADIUS:** في IOS إذا لم تُحدد المنافذ يرسل الراوتر إلى المنفذين القديمين 1645 و1646، بينما كثير من الخوادم الحديثة تستمع على 1812 و1813 (أو العكس). حدد المنافذ صراحة بالأمر `address ipv4 <ip> auth-port 1812 acct-port 1813` تحت `radius server`.
- **قائمة مسماة معرّفة لكنها غير مطبقة على الخط،** فيعمل الخط بالقائمة `default` أو بالمحلية دون أن ينتبه المسؤول.

#### استكشاف الأعطال

1. افتح جلسة كونسول أو جلسة قائمة احتياطاً قبل أي تعديل على AAA.
2. `show running-config | section aaa|tacacs|radius|line` لترى القوائم وأين طُبقت.
3. `show tacacs` و`show aaa servers` لحالة كل خادم (UP أو DEAD) وعداداته.
4. `test aaa group <group> <user> <password> legacy` لعزل المصادقة عن مشكلات الخط والجلسة.
5. `debug aaa authentication` يعرض اسم القائمة المستخدمة والطريقة التي جُربت، و`debug aaa authorization` يعرض مستوى الصلاحية المستلم، و`debug tacacs` أو `debug radius` لتفاصيل البروتوكول. في المخرجات يدل `ERROR` على مشكلة وصول، و`FAIL` على رفض صريح.
6. افحص الاتصال بالخادم من واجهة المصدر نفسها: `ping 10.0.100.10 source GigabitEthernet0/1`، و`telnet 10.0.100.10 49 /source-interface GigabitEthernet0/1` لاختبار منفذ TACACS+.
7. راجع سجلات الخادم نفسه، فهي تذكر غالباً السبب الحقيقي: مفتاح خاطئ أو عميل غير معرّف أو مستخدم مجهول.

#### نقاط مهمة للامتحان

- `aaa new-model` يلغي أثر كلمات مرور الخطوط، والقائمة `default` تُطبق تلقائياً، والمسماة تحتاج تطبيقاً صريحاً على الخط.
- الانتقال إلى الطريقة التالية عند ERROR (لا رد) فقط، والرفض FAIL نهائي.
- TACACS+ على TCP 49 ويشفر الرسالة كاملة ويفصل الوظائف الثلاث، وRADIUS على UDP 1812/1813 (أو 1645/1646) ويخفي كلمة المرور فقط ويدمج المصادقة والتفويض.
- بلا `aaa authorization exec` يبقى المستخدم في المستوى 1 مهما أعطاه الخادم.
- تفويض الأوامر على الكونسول يحتاج `aaa authorization console`، وأوامر وضع الإعداد تُفوَّض افتراضياً مع تفويض الأوامر ويوقفها `no aaa authorization config-commands`.
- `local` لا تميز حالة أحرف اسم المستخدم و`local-case` تميزها، و`none` تسمح بالدخول دون مصادقة وتُستخدم بحذر شديد.

#### أسئلة مراجعة

1. القائمة `aaa authentication login VTY group TAC-GRP local` مطبقة على VTY. خادما TACACS+ يعملان، والمستخدم `ops1` موجود محلياً فقط. لماذا يُرفض دخوله؟
   <details><summary>الإجابة</summary>لأن الخادم رد برفض صريح (FAIL) لأن المستخدم غير معرّف عليه. الانتقال إلى `local` يحدث فقط عند عدم الرد (ERROR)، فلا يُجرب الحساب المحلي.</details>
2. مدير يدخل بنجاح عبر TACACS+ لكنه يرى `R1>` رغم أن الخادم يمنحه المستوى 15. ما السبب الأرجح؟
   <details><summary>الإجابة</summary>غياب `aaa authorization exec` (أو عدم تطبيقها على الخط بالأمر `authorization exec`)، فلا يطلب الراوتر التفويض ولا يستلم `priv-lvl=15`، فيبقى المستخدم في المستوى 1.</details>
3. في `show tacacs` تزيد قيمة `Failed Connect Attempts` مع كل محاولة دخول. ما الذي تفحصه أولاً؟
   <details><summary>الإجابة</summary>الوصول إلى منفذ TCP 49 على الخادم: التوجيه من واجهة المصدر، وأي قائمة وصول في الطريق، وتشغيل خدمة TACACS+ على الخادم. هذه علامة فشل إنشاء الاتصال، لا علامة مفتاح خاطئ.</details>
4. فعّلت تفويض الأوامر بمستوى 15 بالطريقة `group TAC-GRP` وحدها، ثم تعطل الخادمان. ما النتيجة، وكيف تتجنبها؟
   <details><summary>الإجابة</summary>لن يُنفذ أي أمر من مستوى 15 لأن التفويض يفشل دون طريقة بديلة. يُتجنب ذلك بإضافة `local` أو `if-authenticated` بعد المجموعة، وبعدم تطبيق تفويض الأوامر على الكونسول ما لم يكن مقصوداً.</details>
5. لماذا يُفضل TACACS+ على RADIUS لإدارة أجهزة الشبكة؟
   <details><summary>الإجابة</summary>لأنه يشفر الرسالة كاملة، ويفصل التفويض عن المصادقة فيسمح بتفويض كل أمر على حدة، ويعطي محاسبة لكل أمر، ويعمل على TCP فيُكتشف فشل الاتصال بسرعة.</details>
6. خادم RADIUS جديد لا يرى أي طلبات من الراوتر، مع أن `ping` إليه ينجح. ما احتمالان يجب فحصهما؟
   <details><summary>الإجابة</summary>المنافذ (الراوتر يرسل إلى 1645/1646 والخادم يستمع على 1812/1813 أو العكس)، وعنوان المصدر الذي يخرج منه الطلب مقارنة بالعميل المعرّف على الخادم، إضافة إلى أي قائمة وصول تمنع UDP في الطريق.</details>

#### اللابات وبنك الأسئلة

- [لاب ENARSI 09-01: خدمات البنية التحتية وأمانها](../../../ccnp-enterprise/enarsi/09-infrastructure-services-and-security/labs/enarsi-lab-09-01-infrastructure-services/README.md) — المستوى المتقدم، وفيه AAA مع TACACS+ واحتياط محلي.
- [لاب ENCOR 14-01: أمان البنية التحتية: AAA وiACL وCoPP وuRPF](../../../ccnp-enterprise/encor/14-network-security/labs/encor-lab-14-01-infrastructure-security/README.md) — المستوى المتقدم.
- لا يوجد بعد بنك أسئلة خاص بموضوعات ENARSI في المستودع، وأسئلة المراجعة أعلاه بديل مؤقت.
- [وحدة ENARSI 09: خدمات البنية التحتية وأمانها](../../../ccnp-enterprise/enarsi/09-infrastructure-services-and-security/README.md) و[وحدة ENCOR 14: أمان الشبكة](../../../ccnp-enterprise/encor/14-network-security/README.md) للشرح بالإنجليزية.
- [القسم 5.8 في كتاب CCNA: مفاهيم AAA](../ccna-200-301-v1.1/05-security-fundamentals.md#topic-5.8) لمراجعة الأساسيات.

<a id="topic-3.2.a"></a>
### 3.2.a — قوائم التحكم بالوصول في IPv4: القياسية والموسعة والمعتمدة على الوقت (IPv4 access control lists (standard, extended, time-based))

#### الشرح

يقع هذا الموضوع تحت الهدف 3.2 «استكشاف أعطال ميزات أمان الراوتر» (Troubleshoot router security features). في CCNA تعلمت كيف تكتب القائمة، وهنا المطلوب أن تقرأ قائمة مكتوبة وتعرف لماذا تقطع حركة لم يُقصد قطعها، أو تمرر حركة كان يجب رفضها. والقواعد الأساسية لا تتغير: تُقارن الحزمة بالقواعد من الأعلى إلى الأسفل، وأول تطابق يُنهي البحث، وفي آخر كل قائمة **رفض ضمني (implicit deny)** غير مرئي.

**الأنواع ونطاقات الأرقام:**

| النوع | ما يطابقه | الأرقام | الموضع المفضل |
|---|---|---|---|
| قياسية (Standard) | عنوان المصدر فقط | 1–99 و1300–1999 | قرب الوجهة |
| موسعة (Extended) | البروتوكول والمصدر والوجهة والمنافذ وأعلام TCP وICMP وDSCP وغيرها | 100–199 و2000–2699 | قرب المصدر |
| مسماة (Named) | قياسية أو موسعة باسم | — | حسب نوعها |
| معتمدة على الوقت (Time-based) | قاعدة موسعة أو قياسية مرتبطة بـ `time-range` | — | حسب نوعها |

**القائمة الموسعة بالتفصيل:** تطابق البروتوكول (`ip`، `tcp`، `udp`، `icmp`، `ospf`، `eigrp`، `gre`، `esp`، أو رقم بروتوكول)، والمصدر والوجهة بالقناع العكسي (Wildcard)، والمنافذ بالمعاملات `eq` و`neq` و`lt` و`gt` و`range`. وموضع المنفذ مهم: المنفذ المكتوب بعد المصدر هو منفذ المصدر، والمكتوب بعد الوجهة هو منفذ الوجهة. وكلمة `established` تطابق حزم TCP التي فيها العلم ACK أو RST، أي ردود الجلسات التي بدأت من الداخل. وكلمة `log` تولّد رسالة سجل للحزم المطابقة، و`log-input` تضيف الواجهة الداخلة وعنوان MAC للمصدر.

**أرقام التسلسل (Sequence numbers):** كل قاعدة في القائمة لها رقم (10، 20، 30...) يظهر في `show ip access-lists`، حتى في القوائم المرقمة. وتستطيع إدراج قاعدة برقم بينهما أو حذفها برقمها من وضع `ip access-list extended <name>`، وتعيد الترقيم بالأمر `ip access-list resequence <name> 10 10`.

**القائمة المعتمدة على الوقت (Time-based ACL):** تتكون من كائن `time-range` تُربط به قاعدة أو أكثر بالكلمة `time-range`. والكائن يحتوي على:

- `periodic`: نافذة تتكرر، مثل `periodic weekdays 8:00 to 18:00` أو `periodic Saturday 9:00 to 13:00`. والكلمات المتاحة تشمل أيام الأسبوع و`daily` و`weekdays` و`weekend`.
- `absolute`: فترة واحدة لها بداية ونهاية مثل `absolute start 08:00 01 January 2027 end 18:00 31 March 2027`، ويمكن أن يجتمع مع `periodic` فلا تعمل الفترة الدورية إلا داخل الفترة المطلقة.

خارج النافذة تُعامل القاعدة كأنها غير موجودة، فتنتقل المقارنة إلى ما بعدها، وتظهر في `show ip access-lists` بالعلامة `(inactive)`. والقرار مبني على **ساعة الراوتر المحلية**، فساعة خاطئة أو منطقة زمنية غير مضبوطة تجعل القائمة تعمل في غير وقتها. لذلك تُربط هذه القوائم دائماً بضبط NTP والمنطقة الزمنية.

**أين تؤثر القائمة:** على الواجهة بالأمر `ip access-group <acl> in|out`، وعلى خطوط VTY بالأمر `access-class <acl> in`. ولكل واجهة قائمة واحدة لكل اتجاه لكل بروتوكول. وفي استكشاف أعطال ENARSI تذكّر ثلاث حقائق:

1. **القائمة الداخلة تطابق حركة بروتوكولات التوجيه أيضاً.** قائمة `in` على رابط بين راوترين لا تسمح صراحة بـ OSPF (البروتوكول 89) أو EIGRP (البروتوكول 88) أو BGP (TCP 179) أو BFD أو LDP ستقطع الجوار عند انتهاء مؤقته.
2. **الحركة التي ينشئها الراوتر نفسه** (مثل ping منه، أو رسائل Hello) لا تمر عبر القائمة الخارجة `out` على واجهته.
3. **القائمة المطبقة غير المعرّفة:** إذا طُبق اسم قائمة على الواجهة ولم تُنشأ القائمة بعد، تمر الحركة كلها في IOS، فلا تفترض أن مجرد ظهور الاسم في `show ip interface` يعني الحماية.

وفي المقابل، القوائم نفسها تُستخدم أيضاً كأداة **تصنيف** لا تصفية: في `route-map` و`distribute-list` وNAT وQoS وCoPP وIPsec. هنا `permit` تعني «طابِق» و`deny` تعني «لا تطابِق»، ولا تُرفض أي حزمة بسببها مباشرة. والخلط بين المعنيين مصدر خطأ متكرر.

#### مثال عملي

المطلوب على R1 (رابط WAN هو `GigabitEthernet0/2` إلى R2 بالشبكة `10.255.12.0/30`): حماية الشبكة الداخلية مع الحفاظ على جوار OSPF، والسماح لشبكة المقاولين `10.1.20.0/24` بالوصول إلى خادم الملفات `10.0.100.20` عبر SMB في أيام العمل فقط.

```text
R1(config)# clock timezone AST 3 0
R1(config)# ntp server 10.0.100.1
R1(config)# time-range CONTRACTOR-HOURS
R1(config-time-range)# periodic weekdays 8:00 to 17:00
R1(config-time-range)# exit
R1(config)# ip access-list extended WAN-IN
R1(config-ext-nacl)# remark --- control plane first ---
R1(config-ext-nacl)# permit ospf host 10.255.12.2 any
R1(config-ext-nacl)# permit icmp 10.1.0.0 0.0.255.255 any echo
R1(config-ext-nacl)# permit icmp any any echo-reply
R1(config-ext-nacl)# remark --- contractors, business hours only ---
R1(config-ext-nacl)# permit tcp 10.1.20.0 0.0.0.255 host 10.0.100.20 eq 445 time-range CONTRACTOR-HOURS
R1(config-ext-nacl)# deny ip 10.1.20.0 0.0.0.255 any log
R1(config-ext-nacl)# permit ip 10.1.0.0 0.0.255.255 10.0.0.0 0.0.255.255
R1(config-ext-nacl)# deny ip any any log
R1(config-ext-nacl)# exit
R1(config)# interface GigabitEthernet0/2
R1(config-if)# ip access-group WAN-IN in
```

التحقق مساء الأحد (مخرجات تمثيلية):

```text
R1# show time-range
time-range entry: CONTRACTOR-HOURS (inactive)
   periodic weekdays 8:00 to 17:00
   used in: IP ACL entry
R1# show ip access-lists WAN-IN
Extended IP access list WAN-IN
    10 permit ospf host 10.255.12.2 any (1210 matches)
    20 permit icmp 10.1.0.0 0.0.255.255 any echo (14 matches)
    30 permit icmp any any echo-reply (9 matches)
    40 permit tcp 10.1.20.0 0.0.0.255 host 10.0.100.20 eq 445 time-range CONTRACTOR-HOURS (inactive) (388 matches)
    50 deny ip 10.1.20.0 0.0.0.255 any log (6 matches)
    60 permit ip 10.1.0.0 0.0.255.255 10.0.0.0 0.0.255.255 (52014 matches)
    70 deny ip any any log (3 matches)
```

لاحظ ترتيب القاعدتين 40 و50: لو كانت القاعدة 60 قبلهما لمرّت حركة المقاولين في كل وقت لأن `10.1.20.0/24` جزء من `10.1.0.0/16`.

```mermaid
flowchart TD
  P["حزمة تدخل Gi0/2"] --> A{"قائمة مطبقة in؟"}
  A -- "لا" --> R["التوجيه"]
  A -- "نعم" --> S["مقارنة من القاعدة 10"]
  S --> M{"تطابق؟ والقاعدة نشطة زمنياً؟"}
  M -- "لا" --> N{"توجد قاعدة تالية؟"}
  N -- "نعم" --> S
  N -- "لا" --> D["رفض ضمني"]
  M -- "permit" --> R
  M -- "deny" --> X["إسقاط ورسالة ICMP unreachable حسب الإعداد"]
```

#### الأخطاء الشائعة

- **نسيان بروتوكول التوجيه** في قائمة داخلة على رابط الجوار، فيسقط الجوار بعد انتهاء مؤقت Dead أو Hold.
- **قاعدة عامة قبل قاعدة خاصة،** فتظهر عدادات القاعدة الخاصة صفراً دائماً.
- **القناع العكسي الخاطئ،** مثل `0.0.0.254` بدل `0.0.0.255`، أو كتابة القناع العادي بدل العكسي.
- **عكس المنفذ:** كتابة `eq 445` بعد المصدر يجعلها تطابق منفذ المصدر، فلا تتطابق حركة العميل الذي يستخدم منفذاً عشوائياً.
- **ساعة الراوتر خاطئة** أو بلا منطقة زمنية، فتنشط القائمة الزمنية في الساعات الخطأ.
- **الاتجاه الخاطئ** أو تطبيق القائمة على الواجهة الخطأ، أو استخدام `ip access-group` على خط VTY بدل `access-class`.
- **معاملة قائمة التصنيف كقائمة تصفية،** مثل الاعتقاد أن `deny` في قائمة تستخدمها `route-map` ستسقط الحزم.

#### استكشاف الأعطال

1. `show ip interface <if> | include access list` لمعرفة القائمة واتجاهها على كل واجهة في مسار الحركة، في الاتجاهين.
2. `show ip access-lists <name>` وقراءة العدادات: صفّرها بـ `clear ip access-list counters <name>` ثم كرر الاختبار وانظر أي قاعدة تزيد.
3. قواعد `log` على الرفض تعطي رسائل `%SEC-6-IPACCESSLOGP` (لـ TCP وUDP) و`%SEC-6-IPACCESSLOGDP` (لـ ICMP)، وفيها المصدر والوجهة والمنافذ. والرسائل مجمّعة زمنياً فلا تتوقع سطراً لكل حزمة.
4. للقوائم الزمنية: `show clock detail` و`show ntp status` و`show time-range`.
5. عند سقوط جوار توجيه بعد إضافة قائمة، ابحث في السجل عن تغير حالة الجوار وقارن الوقت بوقت تطبيق القائمة، وتحقق أن عداد قاعدة البروتوكول يزيد.
6. اختبر من جهاز خلف الراوتر لا من الراوتر نفسه عند فحص قائمة `out`، أو استخدم `ping` مع `source` من واجهة داخلية لاختبار قائمة `in` على الطرف الآخر.

#### نقاط مهمة للامتحان

- القياسية 1–99 و1300–1999 وتطابق المصدر، والموسعة 100–199 و2000–2699.
- قائمة `in` على رابط الجوار يجب أن تسمح بـ OSPF (89) أو EIGRP (88) أو BGP (TCP 179)، وإلا سقط الجوار.
- القاعدة المرتبطة بـ `time-range` تظهر `(inactive)` خارج نافذتها، والقرار حسب ساعة الراوتر، و`periodic` للتكرار و`absolute` لفترة واحدة.
- `established` تطابق حزم TCP التي فيها ACK أو RST.
- الحركة الصادرة من الراوتر نفسه لا تخضع لقائمة `out` على واجهته.
- في `route-map` وNAT وCoPP القائمة أداة تصنيف: `deny` تعني «لا تطابق» لا «أسقط».

#### أسئلة مراجعة

1. بعد تطبيق قائمة موسعة `in` على رابط بين R1 وR2 تعمل الحركة بين المستخدمين، لكن جوار EIGRP يسقط بعد نحو 15 ثانية. ما السبب؟
   <details><summary>الإجابة</summary>القائمة لا تسمح بحزم EIGRP (البروتوكول 88) فيرفضها الرفض الضمني، فتنقطع رسائل Hello وينتهي مؤقت Hold (افتراضياً 15 ثانية على الروابط السريعة) ويسقط الجوار. الحل إضافة `permit eigrp host <neighbor> any` في أعلى القائمة.</details>
2. قاعدة `permit tcp 10.1.20.0 0.0.0.255 eq 445 host 10.0.100.20` عدادها صفر رغم أن المقاولين يتصلون بالخادم. لماذا؟
   <details><summary>الإجابة</summary>المنفذ 445 مكتوب بعد المصدر، فيطابق منفذ المصدر، بينما العميل يرسل من منفذ عشوائي إلى المنفذ 445 في الوجهة. الصحيح `permit tcp 10.1.20.0 0.0.0.255 host 10.0.100.20 eq 445`.</details>
3. قائمة زمنية بنافذة `weekdays 8:00 to 17:00` تسمح بالحركة حتى الساعة 20:00. ما أول ما تفحصه؟
   <details><summary>الإجابة</summary>ساعة الراوتر ومنطقته الزمنية بالأمر `show clock detail`، ومزامنة NTP. الأرجح أن الساعة مضبوطة على UTC دون فرق المنطقة الزمنية.</details>
4. كيف تضيف قاعدة بين القاعدتين 20 و30 في قائمة مسماة دون إعادة كتابتها؟
   <details><summary>الإجابة</summary>من وضع `ip access-list extended <name>` تكتب القاعدة مسبوقة برقم بينهما، مثل `25 permit ...`. وإن لم يبق فراغ بين الأرقام تعيد الترقيم بالأمر `ip access-list resequence <name> 10 10`.</details>
5. مسؤول يختبر قائمة `out` على واجهة WAN بأمر `ping` من الراوتر نفسه وينجح الاختبار رغم أن القائمة ترفض ICMP. هل القائمة معطلة؟
   <details><summary>الإجابة</summary>لا. الحزم التي ينشئها الراوتر نفسه لا تُفحص بقائمة `out` على واجهته، والاختبار الصحيح من جهاز خلف الراوتر تعبر حركته الراوتر.</details>
6. قائمة `ACL-NAT` فيها `deny ip 10.0.10.0 0.0.0.255 any` وتُستخدم في `ip nat inside source list ACL-NAT`. هل تُسقط حزم الشبكة `10.0.10.0/24`؟
   <details><summary>الإجابة</summary>لا، فهنا القائمة أداة تصنيف، و`deny` تعني أن هذه الحزم لا تخضع للترجمة فقط، ثم تُوجّه عادياً دون NAT.</details>

#### اللابات وبنك الأسئلة

- [لاب ENCOR 14-01: أمان البنية التحتية: AAA وiACL وCoPP وuRPF](../../../ccnp-enterprise/encor/14-network-security/labs/encor-lab-14-01-infrastructure-security/README.md) — المستوى المتقدم، وفيه قائمة حماية البنية التحتية iACL.
- [لاب ENARSI 10-01: عشر تذاكر أعطال متعددة البروتوكولات](../../../ccnp-enterprise/enarsi/10-advanced-troubleshooting/labs/enarsi-lab-10-01-capstone-troubleshooting/README.md) — مستوى الخبير، وفيه تذاكر قوائم تقطع الجوار.
- لا يوجد بعد بنك أسئلة خاص بموضوعات ENARSI في المستودع.
- [وحدة ENARSI 09: خدمات البنية التحتية وأمانها](../../../ccnp-enterprise/enarsi/09-infrastructure-services-and-security/README.md) و[وحدة CCNA 13: قوائم التحكم بالوصول](../../../ccna/13-access-control-lists/README.md).
- [القسم 5.6 في كتاب CCNA: إعداد قوائم التحكم بالوصول](../ccna-200-301-v1.1/05-security-fundamentals.md#topic-5.6) لمراجعة الأساسيات.

<a id="topic-3.2.b"></a>
### 3.2.b — مرشح حركة IPv6 (IPv6 traffic filter)

#### الشرح

ما زلنا تحت الهدف 3.2 «استكشاف أعطال ميزات أمان الراوتر». **مرشح حركة IPv6 (IPv6 traffic filter)** هو الاسم الذي يستخدمه IOS لتطبيق قائمة تحكم بوصول IPv6 على واجهة، والأمر نفسه يحمل هذا الاسم: `ipv6 traffic-filter <name> in|out`. والفكرة مماثلة لقوائم IPv4، لكن الفروق الصغيرة بينهما هي ما يصنع الأعطال وأسئلة الامتحان.

**الفروق الجوهرية عن قوائم IPv4:**

| البند | IPv4 | IPv6 |
|---|---|---|
| الأنواع | قياسية وموسعة، مرقمة ومسماة | نوع واحد: مسماة وموسعة دائماً |
| كتابة العنوان | عنوان مع قناع عكسي | بادئة بطول (Prefix/length) مثل `2001:db8:1::/48` |
| التطبيق على الواجهة | `ip access-group` | `ipv6 traffic-filter` |
| التطبيق على VTY | `access-class` | `ipv6 access-class` |
| القواعد الضمنية في الآخر | `deny ip any any` | `permit icmp any any nd-na` ثم `permit icmp any any nd-ns` ثم `deny ipv6 any any` |
| أمر العرض | `show ip access-lists` | `show ipv6 access-list` |
| إضافة رقم تسلسل | الرقم في بداية السطر | الكلمة `sequence <n>` في بداية السطر |

**القواعد الضمنية ولماذا وُجدت:** في IPv6 لا يوجد ARP، والذي يحل محله هو **اكتشاف الجيران (Neighbor Discovery)** عبر رسائل ICMPv6: طلب الجار (NS) وإعلان الجار (NA). لو منعتها القائمة لما استطاع الراوتر معرفة عنوان MAC لأي جار، فينقطع كل شيء. لذلك أضافت Cisco قاعدتين ضمنيتين تسمحان بـ NS وNA قبل الرفض الضمني. المشكلة أن هذه القواعد تأتي **بعد** آخر قاعدة تكتبها، فإذا ختمت القائمة بقاعدة صريحة `deny ipv6 any any log` (وهي عادة شائعة لتسجيل المرفوض) فإنها تطابق NS وNA قبل أن تصل إلى القواعد الضمنية وتقطع حل العناوين. الحل أن تكتب قبلها صراحة `permit icmp any any nd-ns` و`permit icmp any any nd-na`.

**رسائل ICMPv6 الأخرى التي لا يجوز منعها بلا تفكير:**

- **Router Solicitation وRouter Advertisement** (النوعان 133 و134): ضروريان لـ SLAAC ولمعرفة البوابة الافتراضية على الشبكة المحلية. ليسا ضمن القواعد الضمنية.
- **Packet Too Big** (النوع 2): الراوترات في IPv6 لا تجزّئ الحزم، والمصدر يعتمد على هذه الرسالة لاكتشاف أقصى حجم للمسار (PMTUD). منعها يسبب جلسات تبدأ ثم تتجمد عند نقل بيانات كبيرة.
- **Echo request وEcho reply** للاختبار، و**Time exceeded** لعمل traceroute.

**حركة بروتوكولات التوجيه في IPv6:** OSPFv3 يستخدم البروتوكول 89 وعناوين المصدر المحلية للرابط `FE80::/10` والوجهات المتعددة `FF02::5` و`FF02::6`. وEIGRP لـ IPv6 يستخدم البروتوكول 88 والوجهة `FF02::A`. وDHCPv6 يستخدم UDP 546 للعميل و547 للخادم والمرحّل والوجهة `FF02::1:2`. قائمة داخلة تسمح فقط بالبادئات العامة للشبكة ستقطع هذه البروتوكولات لأن مصدرها عنوان محلي للرابط.

**مطابقات خاصة بـ IPv6:** تستطيع القائمة مطابقة نوع رأس التوجيه (`routing-type`)، والأجزاء (`fragments`)، والحزم التي لا يمكن تحديد بروتوكول طبقة النقل فيها بسبب سلسلة رؤوس امتداد (`undetermined-transport`)، وقيمة `flow-label` و`dscp`. ولا يُتوقع حفظ كل هذه التفاصيل، لكن معرفة وجودها تفيد في قراءة قائمة جاهزة.

**قيود التطبيق:** قائمة IPv6 واحدة لكل واجهة لكل اتجاه، ومستقلة تماماً عن قائمة IPv4 على الواجهة نفسها. وكما في IPv4، الحركة التي ينشئها الراوتر نفسه لا تمر بقائمة `out` على واجهته.

#### مثال عملي

R2 يحمي شبكة الفرع `2001:db8:1:10::/64` على الواجهة `GigabitEthernet0/1`، ويتعلم المسارات من R1 بـ OSPFv3 عبر `GigabitEthernet0/0`. المطلوب: السماح لشبكة المستخدمين بالخروج إلى أي مكان، وقبول الحركة الداخلة من الإنترنت فقط إذا كانت ردوداً أو ICMPv6 ضرورية، مع تسجيل المرفوض.

```text
R2(config)# ipv6 access-list WAN6-IN
R2(config-ipv6-acl)# remark routing protocol from link-local neighbor
R2(config-ipv6-acl)# permit 89 FE80::/10 any
R2(config-ipv6-acl)# permit icmp any any nd-ns
R2(config-ipv6-acl)# permit icmp any any nd-na
R2(config-ipv6-acl)# permit icmp any any packet-too-big
R2(config-ipv6-acl)# permit icmp any any echo-reply
R2(config-ipv6-acl)# permit icmp any any time-exceeded
R2(config-ipv6-acl)# permit tcp any 2001:db8:1:10::/64 established
R2(config-ipv6-acl)# permit udp 2001:db8:0:100::/64 eq domain 2001:db8:1:10::/64
R2(config-ipv6-acl)# permit ipv6 2001:db8::/48 2001:db8:1:10::/64
R2(config-ipv6-acl)# deny ipv6 any any log
R2(config-ipv6-acl)# exit
R2(config)# interface GigabitEthernet0/0
R2(config-if)# ipv6 traffic-filter WAN6-IN in
R2(config-if)# exit
R2(config)# ipv6 access-list VTY6
R2(config-ipv6-acl)# permit ipv6 2001:db8:0:100::/64 any
R2(config-ipv6-acl)# exit
R2(config)# line vty 0 4
R2(config-line)# ipv6 access-class VTY6 in
```

التحقق (مخرجات تمثيلية). لاحظ أن IOS يعرض رقم التسلسل في آخر السطر:

```text
R2# show ipv6 access-list WAN6-IN
IPv6 access list WAN6-IN
    permit 89 FE80::/10 any (412 matches) sequence 10
    permit icmp any any nd-ns (37 matches) sequence 20
    permit icmp any any nd-na (35 matches) sequence 30
    permit icmp any any packet-too-big (2 matches) sequence 40
    permit icmp any any echo-reply (18 matches) sequence 50
    permit icmp any any time-exceeded sequence 60
    permit tcp any 2001:DB8:1:10::/64 established (8812 matches) sequence 70
    permit udp 2001:DB8:0:100::/64 eq domain 2001:DB8:1:10::/64 (291 matches) sequence 80
    permit ipv6 2001:DB8::/48 2001:DB8:1:10::/64 (1520 matches) sequence 90
    deny ipv6 any any log (44 matches) sequence 100
R2# show ipv6 interface GigabitEthernet0/0 | include access list
  Inbound access list WAN6-IN
```

ولإدراج قاعدة بين 50 و60: `sequence 55 permit icmp any any destination-unreachable`.

```mermaid
flowchart LR
  A["حزمة IPv6 داخلة"] --> B["القواعد التي كتبتها بالترتيب"]
  B -- "لا تطابق" --> C["ضمني: permit nd-na"]
  C -- "لا تطابق" --> D["ضمني: permit nd-ns"]
  D -- "لا تطابق" --> E["ضمني: deny ipv6 any any"]
  B -- "deny ipv6 any any صريحة" --> F["NS وNA تُرفض هنا قبل الوصول إلى الضمني"]
```

#### الأخطاء الشائعة

- **قاعدة `deny ipv6 any any` صريحة في الآخر** دون السماح بـ NS وNA قبلها، فينقطع حل العناوين ويفشل كل اتصال بعد انتهاء صلاحية مدخلات جدول الجيران.
- **منع Packet Too Big،** فتنجح الصفحات الصغيرة و`ping` بينما تتجمد النقلات الكبيرة.
- **نسيان المصادر المحلية للرابط** لبروتوكولات التوجيه، فيسقط جوار OSPFv3 أو EIGRP لـ IPv6.
- **استخدام `ip access-group` أو `access-class`** بدلاً من `ipv6 traffic-filter` و`ipv6 access-class`، أو افتراض أن قائمة IPv4 تحمي IPv6.
- **محاولة كتابة قناع عكسي** في قائمة IPv6، وهي تقبل البادئة والطول فقط.
- **السماح بالشبكة الداخلية وحدها** وإهمال RA على واجهة تحتاج إلى SLAAC من راوتر آخر.

#### استكشاف الأعطال

1. `show ipv6 interface <if>` لمعرفة القائمة المطبقة واتجاهها، و`show ipv6 access-list <name>` للعدادات.
2. صفّر العدادات بالأمر `clear ipv6 access-list <name>` ثم كرر الاختبار.
3. `show ipv6 neighbors`: إذا ظهرت حالة `INCMP` للجيران بعد تطبيق القائمة، فالقائمة تمنع NS أو NA.
4. `show ipv6 ospf neighbor` أو `show ipv6 eigrp neighbors` لتأكيد بقاء الجوار، ومقارنة وقت سقوطه بوقت تطبيق القائمة.
5. لمشكلات الجلسات التي تتجمد: اختبر بحجم كبير، مثل `ping 2001:db8:0:100::10 size 1500`، وتحقق من عداد قاعدة `packet-too-big`.
6. أضف `log` إلى قاعدة الرفض مؤقتاً، واقرأ السجل لمعرفة المصدر والوجهة ونوع ICMPv6 المرفوض.

#### نقاط مهمة للامتحان

- قوائم IPv6 مسماة وموسعة فقط، وتُطبق بـ `ipv6 traffic-filter` على الواجهة و`ipv6 access-class` على VTY.
- القواعد الضمنية: `permit icmp any any nd-na`، و`permit icmp any any nd-ns`، ثم `deny ipv6 any any`.
- `deny ipv6 any any` صريحة في الآخر تمنع NS/NA ما لم تُسمح قبلها.
- RS وRA وPacket Too Big ليست مسموحة ضمنياً، ومنع Packet Too Big يعطل PMTUD لأن الراوترات لا تجزّئ في IPv6.
- OSPFv3 يستخدم مصادر `FE80::/10` والوجهتين `FF02::5` و`FF02::6`، وEIGRP لـ IPv6 الوجهة `FF02::A`.
- الأمر `sequence <n>` لإدراج قاعدة في مكان محدد.

#### أسئلة مراجعة

1. بعد تطبيق قائمة IPv6 تنتهي بـ `deny ipv6 any any log` على واجهة LAN، يعمل الاتصال بضع دقائق ثم ينقطع للأجهزة كلها. فسّر.
   <details><summary>الإجابة</summary>القاعدة الصريحة تمنع NS وNA قبل وصولها إلى القواعد الضمنية التي تسمح بها. المدخلات الموجودة في جدول الجيران تعمل حتى تحتاج إلى تحقق أو تجديد، ثم يفشل حل العناوين فينقطع الاتصال. الحل إضافة `permit icmp any any nd-ns` و`nd-na` قبل قاعدة الرفض.</details>
2. مستخدمو الفرع يفتحون صفحات صغيرة عبر IPv6 لكن تنزيل الملفات يتجمد. القائمة الداخلة تسمح بـ `echo-reply` و`established`. ما الناقص؟
   <details><summary>الإجابة</summary>السماح برسائل ICMPv6 Packet Too Big. بدونها لا يعرف الخادم أن الحزم أكبر من MTU المسار، ولا يجزّئها الراوتر في IPv6، فتُسقط الحزم الكبيرة.</details>
3. قائمة داخلة على رابط OSPFv3 تحتوي `permit ipv6 2001:db8::/32 any` ثم الرفض الضمني. لماذا يسقط الجوار؟
   <details><summary>الإجابة</summary>لأن رسائل OSPFv3 تُرسل من العنوان المحلي للرابط (`FE80::/10`)، وهو ليس ضمن `2001:db8::/32`، فيرفضها الرفض الضمني.</details>
4. ما الأمر الذي يقيد دخول SSH إلى الراوتر عبر IPv6 من شبكة الإدارة فقط؟
   <details><summary>الإجابة</summary>قائمة IPv6 تسمح بشبكة الإدارة، تُطبق تحت `line vty` بالأمر `ipv6 access-class <name> in`. الأمر `access-class` وحده يخص IPv4.</details>
5. كيف تدرج قاعدة بين `sequence 20` و`sequence 30` في قائمة IPv6؟
   <details><summary>الإجابة</summary>من وضع `ipv6 access-list <name>` تكتب `sequence 25 permit ...` (أو `deny`).</details>

#### اللابات وبنك الأسئلة

- [لاب ENARSI 09-01: خدمات البنية التحتية وأمانها](../../../ccnp-enterprise/enarsi/09-infrastructure-services-and-security/labs/enarsi-lab-09-01-infrastructure-services/README.md) — المستوى المتقدم، وفيه عناوين IPv6 وحماية الحافة الأولى بجانب قوائم الواجهات. لا يوجد لاب مخصص لمرشح حركة IPv6 وحده في المستودع.
- لا يوجد بعد بنك أسئلة خاص بموضوعات ENARSI في المستودع.
- [وحدة ENARSI 09: خدمات البنية التحتية وأمانها](../../../ccnp-enterprise/enarsi/09-infrastructure-services-and-security/README.md) للشرح بالإنجليزية.
- [القسم 5.6 في كتاب CCNA: إعداد قوائم التحكم بالوصول](../ccna-200-301-v1.1/05-security-fundamentals.md#topic-5.6)، و[القسم 3.2.a في هذا الكتاب](#topic-3.2.a).

<a id="topic-3.2.c"></a>
### 3.2.c — التحقق من المسار العكسي للحزم الأحادية (Unicast reverse path forwarding (uRPF))

#### الشرح

آخر بنود الهدف 3.2 «استكشاف أعطال ميزات أمان الراوتر». معظم هجمات الإغراق (DoS) تستخدم **عناوين مصدر مزوّرة (Spoofed source addresses)** حتى لا يُعرف المهاجم ولا تصل الردود إليه. والراوتر العادي يقرر التمرير بالنظر إلى عنوان **الوجهة** فقط، فلا يهتم من أين جاءت الحزمة. **uRPF** يضيف فحصاً على عنوان **المصدر**: يبحث عنه في جدول التمرير FIB الذي يبنيه CEF، ويسأل: «هل أعرف طريقاً للعودة إلى هذا المصدر؟». فإن لم يجد إجابة مقبولة أسقط الحزمة. وهذه هي الآلية التي توصي بها وثائق تصفية الدخول المعروفة BCP 38 (RFC 2827) وRFC 3704.

**شرط التشغيل:** uRPF يعتمد على جدول FIB، فيحتاج إلى تشغيل CEF (`ip cef` و`ipv6 cef`)، وهو مفعّل افتراضياً في معظم الراوترات الحديثة. ويُطبق على الواجهة في الاتجاه الداخل فقط.

**الأوضاع:**

| الوضع | الأمر | شرط النجاح | الاستخدام |
|---|---|---|---|
| الصارم (Strict) | `ip verify unicast source reachable-via rx` | أفضل مسار إلى المصدر يخرج من **الواجهة نفسها** التي دخلت منها الحزمة | واجهات الحافة ذات الاتجاه الواحد: شبكة مستخدمين أو عميل له اتصال وحيد |
| المرن (Loose) | `ip verify unicast source reachable-via any` | يوجد **أي** مسار إلى المصدر في FIB، عبر أي واجهة | الوصلات متعددة الاتجاهات حيث التوجيه غير متماثل، مثل وصلات مزودي الخدمة |

والأمر القديم `ip verify unicast reverse-path` يعادل الوضع الصارم.

**الخيارات الإضافية:**

- `allow-default`: افتراضياً **يتجاهل uRPF المسار الافتراضي**، فلا يُعد `0.0.0.0/0` دليلاً على وجود طريق إلى المصدر. على راوتر حافة يعرف الإنترنت عبر مسار افتراضي فقط، فإن تفعيل uRPF على واجهة الإنترنت دون هذا الخيار يُسقط كل الحركة القادمة من الإنترنت. ومع الوضع الصارم يجب أيضاً أن يشير المسار الافتراضي إلى الواجهة نفسها.
- `allow-self-ping`: يسمح للراوتر بعمل ping لنفسه عبر الواجهة، وهو معطل افتراضياً ولا يُنصح به.
- **قائمة وصول (ACL)** بعد الأمر: عندما يفشل الفحص لا تُسقط الحزمة مباشرة بل تُعرض على القائمة؛ إن سمحت بها مُررت، وإن رفضتها أُسقطت. وتُستخدم القائمة مع `log` لمعرفة المصادر المرفوضة، أو لاستثناء مصادر معروفة.

**مسار Null0:** إذا كان أفضل مسار إلى المصدر يشير إلى `Null0`، يُعد الفحص فاشلاً في الوضعين. وهذا أساس تقنية «الثقب الأسود بحسب المصدر» (Source-based RTBH): يُنشر مسار للمصدر المهاجم إلى Null0 فيُسقطه uRPF على كل الحواف.

**المسارات متساوية الكلفة (ECMP):** في التنفيذ القائم على CEF يكفي في الوضع الصارم أن تكون الواجهة الداخلة إحدى الواجهات متساوية الكلفة نحو المصدر، مع حدود لعدد المسارات تختلف حسب المنصة.

**IPv6:** الفكرة نفسها بالأمر `ipv6 verify unicast source reachable-via rx|any`.

**مكان التطبيق في التصميم:** الوضع الصارم على الواجهات المواجهة للمستخدمين وعلى وصلات العملاء وحيدة الاتصال، والوضع المرن على وصلات الإنترنت متعددة المزودين. ولا يوضع الصارم أبداً على وصلة قد تصلها حركة عائدة من طريق مختلف عن طريق الذهاب.

#### مثال عملي

R1 راوتر حافة: الواجهة `GigabitEthernet0/0` إلى الإنترنت (`203.0.113.0/30`) بمسار افتراضي وحيد، و`GigabitEthernet0/3` إلى شبكة المستخدمين `10.0.10.0/24`.

```text
R1(config)# ip access-list extended URPF-LOG
R1(config-ext-nacl)# deny ip any any log
R1(config-ext-nacl)# exit
R1(config)# interface GigabitEthernet0/3
R1(config-if)# ip verify unicast source reachable-via rx URPF-LOG
R1(config-if)# exit
R1(config)# interface GigabitEthernet0/0
R1(config-if)# ip verify unicast source reachable-via rx allow-default
```

على الواجهة الداخلية، حزمة من جهاز مصاب يزوّر المصدر `198.51.100.77` تفشل لأن أفضل مسار إلى هذا العنوان هو المسار الافتراضي عبر `Gi0/0`، فضلاً عن أن الوضع يتجاهل المسار الافتراضي. وعلى واجهة الإنترنت، حزمة مصدرها `198.51.100.77` تنجح لأن `allow-default` مفعّل والمسار الافتراضي يخرج من `Gi0/0` نفسها. أما حزمة تصل من الإنترنت بمصدر داخلي مزوّر مثل `10.0.10.5` فتفشل، لأن أفضل مسار إليه يخرج من `Gi0/3`.

```mermaid
flowchart TD
  A["حزمة تدخل الواجهة X بمصدر S"] --> B["بحث عن S في FIB"]
  B --> C{"وُجد مسار؟"}
  C -- "لا، أو المسار الافتراضي دون allow-default، أو Null0" --> F["فشل"]
  C -- "نعم" --> D{"الوضع"}
  D -- "loose" --> OK["تمرير"]
  D -- "strict" --> E{"المسار يخرج من X؟"}
  E -- "نعم" --> OK
  E -- "لا" --> F
  F --> G{"ACL مرتبطة؟"}
  G -- "permit" --> OK
  G -- "deny أو لا توجد" --> DROP["إسقاط وزيادة عداد verification drops"]
```

التحقق (مخرجات تمثيلية):

```text
R1# show ip interface GigabitEthernet0/3 | include verif
  IP verify source reachable-via RX, ACL URPF-LOG
   41 verification drops
   0 suppressed verification drops
R1# show ip traffic | include RPF
         0 no route, 41 unicast RPF, 0 forced drop
%SEC-6-IPACCESSLOGP: list URPF-LOG denied udp 198.51.100.77(5353) -> 10.0.100.53(53), 1 packet
```

#### الأخطاء الشائعة

- **الوضع الصارم على رابط فيه توجيه غير متماثل،** كراوتر له وصلتان إلى مزودين، فتدخل الردود من وصلة بينما أفضل مسار إلى مصدرها عبر الأخرى، فتُسقط حركة مشروعة.
- **نسيان `allow-default`** على راوتر يعتمد على مسار افتراضي، فتنقطع الإنترنت كلها بعد التفعيل.
- **CEF معطل** على الراوتر أو على الواجهة، فلا يعمل الفحص كما يُتوقع.
- **التغيير في التوجيه بعد تطبيق uRPF،** مثل تعديل كلفة أو سياسة BGP، يجعل المسار الأفضل إلى بعض المصادر يمر بواجهة أخرى، فتبدأ الإسقاطات فجأة دون تغيير في إعداد uRPF نفسه.
- **عدم الانتباه إلى Null0:** مسار تلخيص يشير إلى Null0 قد يغطي مصادر حقيقية لم يُعرف لها مسار أدق.

#### استكشاف الأعطال

1. `show ip interface <if> | include verif` لمعرفة الوضع والخيارات وعداد `verification drops`.
2. `show ip traffic | include RPF` لعداد الإسقاط العام بسبب uRPF.
3. لمصدر محدد: `show ip cef <source-ip>` لمعرفة الواجهة التي يشير إليها أفضل مسار، وقارنها بالواجهة الداخلة. إن اختلفتا والوضع صارم فهذا سبب الإسقاط.
4. اربط قائمة بالأمر مع `deny ip any any log` لمعرفة المصادر المرفوضة بالتحديد، أو `permit ... log` لتمرير مؤقت أثناء التحقيق.
5. للتوجيه غير المتماثل، تتبع مسار الذهاب والعودة بـ `traceroute` من الطرفين، ثم انقل الواجهة إلى الوضع المرن.
6. لـ IPv6: `show ipv6 interface <if>` و`show ipv6 cef <prefix>`.

#### نقاط مهمة للامتحان

- uRPF يفحص عنوان **المصدر** في FIB ويحتاج إلى CEF ويطبق على الاتجاه الداخل.
- الصارم `reachable-via rx`: أفضل مسار إلى المصدر عبر الواجهة الداخلة نفسها، ويتعطل مع التوجيه غير المتماثل.
- المرن `reachable-via any`: يكفي وجود أي مسار، ويناسب الوصلات متعددة المزودين.
- المسار الافتراضي مُستبعد افتراضياً ويحتاج `allow-default`، والمسار إلى Null0 يُعد فشلاً.
- القائمة المرتبطة تُستشار فقط عند فشل الفحص: `permit` يمرر و`deny` يُسقط.
- التحقق بـ `show ip interface` (verification drops) و`show ip traffic` (unicast RPF).

#### أسئلة مراجعة

1. راوتر حافة لديه مسار افتراضي فقط إلى المزود. فُعّل `ip verify unicast source reachable-via rx` على واجهة الإنترنت فتوقفت الحركة الواردة. لماذا؟
   <details><summary>الإجابة</summary>لأن uRPF يتجاهل المسار الافتراضي افتراضياً، فلا يجد مساراً صالحاً إلى أي مصدر خارجي فيُسقط كل الحزم. الحل إضافة `allow-default`.</details>
2. راوتر متصل بمزودين، والحركة الخارجة تمر عبر المزود A والعائدة تصل أحياناً عبر B. أي وضع تستخدم على الواجهتين؟
   <details><summary>الإجابة</summary>الوضع المرن `reachable-via any`، لأن الصارم سيسقط الردود الداخلة عبر B ما دام أفضل مسار إلى مصدرها عبر A.</details>
3. يزداد عداد `verification drops` على واجهة المستخدمين وتريد معرفة العناوين المرفوضة دون تعطيل الحماية. ماذا تفعل؟
   <details><summary>الإجابة</summary>تربط قائمة وصول بأمر uRPF تحتوي `deny ip any any log`، فتظهر المصادر المرفوضة في السجل بينما يبقى الإسقاط قائماً.</details>
4. حزمة تصل من الإنترنت بمصدر `10.0.10.5` وهو عنوان من شبكة المستخدمين الداخلية. ماذا يفعل uRPF الصارم على واجهة الإنترنت؟
   <details><summary>الإجابة</summary>يُسقطها، لأن أفضل مسار إلى `10.0.10.5` يخرج من الواجهة الداخلية لا من واجهة الإنترنت، فهي حزمة مزوّرة على الأرجح.</details>
5. كيف يُستخدم uRPF مع مسارات Null0 لصد هجوم من مصدر معروف على كل حواف الشبكة؟
   <details><summary>الإجابة</summary>يُنشر (عادة عبر BGP) مسار للمصدر المهاجم يشير إلى Null0 على كل راوترات الحافة. ولأن uRPF يعد المسار إلى Null0 فشلاً، تُسقط حزم ذلك المصدر في الوضعين، وهذه تقنية الثقب الأسود بحسب المصدر.</details>

#### اللابات وبنك الأسئلة

- [لاب ENARSI 09-01: خدمات البنية التحتية وأمانها](../../../ccnp-enterprise/enarsi/09-infrastructure-services-and-security/labs/enarsi-lab-09-01-infrastructure-services/README.md) — المستوى المتقدم، وفيه uRPF على حافة الإنترنت.
- [لاب ENCOR 14-01: أمان البنية التحتية: AAA وiACL وCoPP وuRPF](../../../ccnp-enterprise/encor/14-network-security/labs/encor-lab-14-01-infrastructure-security/README.md) — المستوى المتقدم.
- لا يوجد بعد بنك أسئلة خاص بموضوعات ENARSI في المستودع.
- [وحدة ENARSI 09: خدمات البنية التحتية وأمانها](../../../ccnp-enterprise/enarsi/09-infrastructure-services-and-security/README.md) و[وحدة ENCOR 14: أمان الشبكة](../../../ccnp-enterprise/encor/14-network-security/README.md).
- [القسم 3.2.a في هذا الكتاب: قوائم IPv4](#topic-3.2.a).

<a id="topic-3.3"></a>
### 3.3 — استكشاف أعطال حماية مستوى التحكم بالتقييد (Troubleshoot control plane policing (CoPP) (Telnet, SSH, HTTP(S), SNMP, EIGRP, OSPF, BGP))

#### الشرح

يعمل الراوتر على ثلاثة مستويات: **مستوى البيانات (Data plane)** يمرر حزم المستخدمين بالعتاد أو بـ CEF بسرعة كبيرة، و**مستوى التحكم (Control plane)** يشغّل بروتوكولات التوجيه مثل OSPF وEIGRP وBGP، و**مستوى الإدارة (Management plane)** يخدم جلسات Telnet وSSH وHTTP(S) وSNMP. حزم المستويين الأخيرين لا تُمرر، بل تُرفع (Punt) إلى **المعالج المركزي (CPU)** لأن وجهتها الراوتر نفسه. والمعالج مورد محدود جداً مقارنة بالعتاد؛ فسيل من حزم SSH أو SNMP أو ICMP الموجهة إلى الراوتر يكفي لرفع استهلاكه إلى 100%، فتتأخر رسائل Hello وتسقط الجوارات وتنهار الشبكة رغم أن الهجوم صغير الحجم.

**CoPP** يحل هذه المشكلة بتطبيق سياسة جودة خدمة من نوع MQC على واجهة منطقية اسمها `control-plane`، فتُصنف الحزم المتجهة إلى المعالج في فئات، ويُحدد لكل فئة معدل أقصى يُسقط ما زاد عليه. والهدف ليس منع الإدارة أو التوجيه، بل ضمان ألا تستطيع فئة واحدة إغراق المعالج على حساب الباقي.

**البناء من ثلاث طبقات:**

1. **قوائم وصول تصنيف:** قائمة لكل نوع حركة. تذكر أن `permit` هنا تعني «هذه الحزمة من الفئة» و`deny` تعني «ليست منها، جرّب الفئة التالية»؛ فـ `deny` في قائمة CoPP لا تُسقط شيئاً.
2. **`class-map`** يربط القائمة بفئة بالأمر `match access-group name <acl>`. والكلمة `match-all` تشترط تحقق كل شروط `match`، و`match-any` يكفي أحدها.
3. **`policy-map`** يعطي كل فئة إجراء `police` بمعدل بالبت في الثانية وحجم دفعة، مع إجراء للحزم المطابقة للمعدل (`conform-action transmit`) وإجراء للزائد (`exceed-action drop`). وتُقيّم الفئات بترتيب كتابتها، وأول فئة تطابق الحزمة هي التي تُطبق، وما لم يطابق أي فئة يقع في `class-default`.

ثم تُطبق السياسة بالأمر `service-policy input <policy>` تحت `control-plane`.

**تصنيف البروتوكولات المذكورة في المخطط:**

| البروتوكول | ما يُطابَق في القائمة | ملاحظة |
|---|---|---|
| Telnet | `tcp ... eq 23` | يُفضل وضعه في فئة تُسقط كلياً إن لم يكن مستخدماً |
| SSH | `tcp <mgmt-subnet> any eq 22` | يحدد المصدر بشبكة الإدارة |
| HTTP وHTTPS | `tcp ... eq www` و`eq 443` | للواجهة الرسومية وRESTCONF |
| SNMP | `udp <nms> any eq snmp` (161) | الطلبات من محطة الإدارة إلى الراوتر |
| EIGRP | `permit eigrp any any` (البروتوكول 88) | متعدد البث إلى 224.0.0.10 |
| OSPF | `permit ospf any any` (البروتوكول 89) | إلى 224.0.0.5 و224.0.0.6 ووحيد البث على بعض الشبكات |
| BGP | `tcp host <peer> any eq bgp` **و** `tcp host <peer> eq bgp any` | الجلسة قد يبدأها أي طرف، فالمنفذ 179 قد يكون منفذ الوجهة أو المصدر |

**مبادئ ضبط المعدلات:** فئة التوجيه تُعطى معدلاً مرتفعاً أو `exceed-action transmit` أثناء مرحلة المراقبة، وفئة الإدارة معدلاً متوسطاً، وفئة ICMP معدلاً منخفضاً، و`class-default` معدلاً منخفضاً لكن غير صفري لأن فيها بروتوكولات لم تفكر فيها (ARP على بعض المنصات، وNTP، وDHCP، وBFD). والمنهج الآمن: ابدأ بسياسة كل إجراءاتها `transmit`، وراقب العدادات أسابيع لتعرف الأحجام الطبيعية، ثم فعّل الإسقاط.

**ملاحظات على المنصات:** في الراوترات التي تعمل بـ IOS وIOS XE تكتب السياسة بنفسك كما سبق. أما سويتشات Catalyst 9000 فتأتي بسياسة نظامية جاهزة (`system-cpp-policy`) مفعّلة افتراضياً، وفئاتها ثابتة ويمكن تعديل معدلاتها فقط حسب الإصدار. وهناك امتداد اسمه **حماية مستوى التحكم (CPPr)** يقسم `control-plane` إلى واجهات فرعية `host` و`transit` و`cef-exception` لتطبيق سياسات أدق، وهو متاح على بعض المنصات فقط. والحركة التي **ينشئها** الراوتر نفسه لا تمر بسياسة `input`.

#### مثال عملي

R1 راوتر توزيع فيه جوار OSPF وEIGRP وجلسة eBGP مع `203.0.113.1`، وشبكة الإدارة `10.0.100.0/24`.

```text
R1(config)# ip access-list extended COPP-ROUTING
R1(config-ext-nacl)# permit ospf any any
R1(config-ext-nacl)# permit eigrp any any
R1(config-ext-nacl)# permit tcp host 203.0.113.1 any eq bgp
R1(config-ext-nacl)# permit tcp host 203.0.113.1 eq bgp any
R1(config-ext-nacl)# ip access-list extended COPP-MGMT
R1(config-ext-nacl)# permit tcp 10.0.100.0 0.0.0.255 any eq 22
R1(config-ext-nacl)# permit tcp 10.0.100.0 0.0.0.255 any eq 443
R1(config-ext-nacl)# permit udp 10.0.100.0 0.0.0.255 any eq snmp
R1(config-ext-nacl)# ip access-list extended COPP-UNDESIRED
R1(config-ext-nacl)# permit tcp any any eq telnet
R1(config-ext-nacl)# permit tcp any any eq www
R1(config-ext-nacl)# ip access-list extended COPP-ICMP
R1(config-ext-nacl)# permit icmp any any
R1(config-ext-nacl)# exit
R1(config)# class-map match-all CM-ROUTING
R1(config-cmap)# match access-group name COPP-ROUTING
R1(config-cmap)# class-map match-all CM-MGMT
R1(config-cmap)# match access-group name COPP-MGMT
R1(config-cmap)# class-map match-all CM-UNDESIRED
R1(config-cmap)# match access-group name COPP-UNDESIRED
R1(config-cmap)# class-map match-all CM-ICMP
R1(config-cmap)# match access-group name COPP-ICMP
R1(config-cmap)# exit
R1(config)# policy-map PM-COPP
R1(config-pmap)# class CM-ROUTING
R1(config-pmap-c)# police 1000000 conform-action transmit exceed-action transmit
R1(config-pmap-c)# class CM-MGMT
R1(config-pmap-c)# police 256000 conform-action transmit exceed-action drop
R1(config-pmap-c)# class CM-UNDESIRED
R1(config-pmap-c)# police 8000 conform-action drop exceed-action drop
R1(config-pmap-c)# class CM-ICMP
R1(config-pmap-c)# police 64000 conform-action transmit exceed-action drop
R1(config-pmap-c)# class class-default
R1(config-pmap-c)# police 128000 conform-action transmit exceed-action drop
R1(config-pmap-c)# exit
R1(config-pmap)# exit
R1(config)# control-plane
R1(config-cp)# service-policy input PM-COPP
```

العدادات بعد هجوم ping مكثف (مخرجات تمثيلية، مختصرة):

```text
R1# show policy-map control-plane
 Control Plane
  Service-policy input: PM-COPP
    Class-map: CM-ROUTING (match-all)
      18320 packets, 1702114 bytes
      police: cir 1000000 bps, bc 31250 bytes
        conformed 18320 packets; actions: transmit
        exceeded 0 packets; actions: transmit
    Class-map: CM-ICMP (match-all)
      912004 packets, 91200400 bytes
      police: cir 64000 bps, bc 2000 bytes
        conformed 7410 packets; actions: transmit
        exceeded 904594 packets; actions: drop
    Class-map: class-default (match-any)
      2210 packets, 190112 bytes
      police: cir 128000 bps, bc 4000 bytes
        conformed 2210 packets; actions: transmit
        exceeded 0 packets; actions: drop
```

الهجوم امتُص في فئة ICMP، والجوارات في فئة التوجيه لم تتأثر.

```mermaid
flowchart LR
  P["حزمة وجهتها الراوتر"] --> R{"CM-ROUTING؟"}
  R -- "نعم" --> R1["police 1 Mbps"]
  R -- "لا" --> M{"CM-MGMT؟"}
  M -- "نعم" --> M1["police 256 kbps"]
  M -- "لا" --> U{"CM-UNDESIRED؟"}
  U -- "نعم" --> U1["drop"]
  U -- "لا" --> I{"CM-ICMP؟"}
  I -- "نعم" --> I1["police 64 kbps"]
  I -- "لا" --> D["class-default: police 128 kbps"]
  R1 --> CPU["المعالج المركزي"]
  M1 --> CPU
  I1 --> CPU
  D --> CPU
```

#### الأخطاء الشائعة

- **BGP في اتجاه واحد فقط:** مطابقة `eq bgp` على الوجهة وحدها، فإذا بدأ الراوتر الجلسة كانت ردود الجار من المنفذ 179 مصدراً، فتقع في `class-default` المقيدة وتتعثر الجلسة تحت الحمل.
- **فئة توجيه مفقودة أو معدل منخفض:** تقع رسائل OSPF أو EIGRP في `class-default` أو تُقيد بشدة، فتتذبذب الجوارات عند ارتفاع الحركة.
- **استخدام `deny` في قائمة التصنيف لقصد الإسقاط:** الحزمة تنتقل إلى الفئة التالية ولا تُسقط.
- **ترتيب الفئات:** فئة عامة مثل «كل TCP» قبل فئة SSH تجعل SSH يخضع لمعدلها.
- **شبكة الإدارة الخاطئة في القائمة،** فيقع SSH من محطة الإدارة في الفئة الافتراضية ويُبطئ أو يُرفض تحت الحمل.
- **إسقاط `class-default` كلياً،** فتنقطع بروتوكولات لم يفكر فيها المصمم مثل NTP أو DHCP أو BFD.
- **نسيان تطبيق السياسة** تحت `control-plane`، أو تطبيقها على واجهة عادية بدلاً منه.

#### استكشاف الأعطال

1. `show policy-map control-plane`: ابحث عن عدادات `exceeded` تزيد في فئة لا يُفترض أن تُسقط شيئاً.
2. لمعرفة الفئة التي تقع فيها حركة معينة: صفّر العدادات بـ `clear control-plane *` إن كان مدعوماً على المنصة، وإلا قارن قراءتين، ثم ولّد الحركة وانظر أي فئة تزيد.
3. `show ip access-lists COPP-*` لعدادات القوائم، فهي تظهر إن كانت الحزم تطابق القاعدة المتوقعة.
4. `show processes cpu sorted` و`show processes cpu history` لربط ارتفاع المعالج بالحادثة.
5. عند تذبذب الجوار، قارن أوقات رسائل السجل لتغير حالة الجوار بزيادة عدادات `exceeded`، وتحقق أن رسائل Hello تطابق فئة التوجيه.
6. للاختبار الآمن، غيّر `exceed-action` إلى `transmit` مؤقتاً: إذا اختفى العطل فالسبب المعدل أو التصنيف.

#### نقاط مهمة للامتحان

- CoPP سياسة MQC تُطبق بالأمر `service-policy input` تحت `control-plane`، وتحمي المعالج من الحركة المتجهة إلى الراوتر.
- في قوائم التصنيف `permit` تعني الانتماء إلى الفئة و`deny` تعني الانتقال إلى الفئة التالية.
- الفئات تُقيّم بالترتيب، والمتبقي في `class-default`.
- OSPF البروتوكول 89، وEIGRP البروتوكول 88، وBGP منفذ TCP 179 في الاتجاهين، وSSH 22، وTelnet 23، وHTTP 80، وHTTPS 443، وSNMP UDP 161.
- التحقق بـ `show policy-map control-plane` ومراقبة `conformed` و`exceeded`.
- الحركة التي ينشئها الراوتر نفسه لا تخضع لسياسة `input`.

#### أسئلة مراجعة

1. بعد تفعيل CoPP تتذبذب جلسة eBGP كلما ارتفعت الحركة، مع أن القائمة تحتوي `permit tcp host 203.0.113.1 any eq bgp`. ما السبب الأرجح؟
   <details><summary>الإجابة</summary>القائمة تطابق المنفذ 179 كوجهة فقط. إذا كان R1 هو من بدأ الجلسة فإن حزم الجار تأتي بمنفذ مصدر 179 إلى منفذ عشوائي، فتقع في `class-default` ذات المعدل المنخفض. الحل إضافة `permit tcp host 203.0.113.1 eq bgp any`.</details>
2. أراد مسؤول إسقاط Telnet، فكتب في قائمة فئة الإدارة `deny tcp any any eq telnet` ثم `permit tcp any any eq 22`. هل يُسقط Telnet؟
   <details><summary>الإجابة</summary>لا. `deny` تجعل الحزمة خارج هذه الفئة فقط، فتنتقل إلى الفئات التالية وقد تُقبل في `class-default`. للإسقاط تُنشأ فئة تطابق Telnet بـ `permit` ويُعطى إجراؤها `drop`.</details>
3. في `show policy-map control-plane` يزيد عداد `exceeded` في فئة الإدارة، والمسؤولون يشكون من بطء SSH. ما الخطوتان التاليتان؟
   <details><summary>الإجابة</summary>معرفة مصدر الحركة الزائدة (قد تكون محطة SNMP تستطلع بكثافة أو هجوماً على المنفذ 22) عبر عدادات قوائم الوصول والسجلات، ثم إما فصل SNMP في فئة مستقلة أو رفع المعدل أو تقييد المصادر.</details>
4. لماذا لا يُنصح بجعل `class-default` بإجراء `drop` كامل؟
   <details><summary>الإجابة</summary>لأن فيها كل الحركة المتجهة إلى المعالج التي لم تُصنف، مثل NTP وDHCP وBFD وغيرها، فإسقاطها كلياً يعطل خدمات ضرورية لم يحسب لها المصمم حساباً.</details>
5. ما المنهج الآمن لتفعيل CoPP على شبكة إنتاجية لأول مرة؟
   <details><summary>الإجابة</summary>البدء بسياسة كل إجراءاتها `transmit` حتى للحركة الزائدة، ومراقبة العدادات مدة كافية لمعرفة المعدلات الطبيعية، ثم ضبط المعدلات وتفعيل الإسقاط تدريجياً بدءاً بالفئات الأقل أهمية.</details>

#### اللابات وبنك الأسئلة

- [لاب ENARSI 09-01: خدمات البنية التحتية وأمانها](../../../ccnp-enterprise/enarsi/09-infrastructure-services-and-security/labs/enarsi-lab-09-01-infrastructure-services/README.md) — المستوى المتقدم، وفيه سياسة CoPP للإدارة والتوجيه.
- [لاب ENCOR 14-01: أمان البنية التحتية: AAA وiACL وCoPP وuRPF](../../../ccnp-enterprise/encor/14-network-security/labs/encor-lab-14-01-infrastructure-security/README.md) — المستوى المتقدم.
- لا يوجد بعد بنك أسئلة خاص بموضوعات ENARSI في المستودع.
- [وحدة ENARSI 09: خدمات البنية التحتية وأمانها](../../../ccnp-enterprise/enarsi/09-infrastructure-services-and-security/README.md) و[وحدة ENCOR 14: أمان الشبكة](../../../ccnp-enterprise/encor/14-network-security/README.md).
- [القسم 3.2.a في هذا الكتاب: قوائم IPv4](#topic-3.2.a)، و[القسم 4.7 في كتاب CCNA: جودة الخدمة](../ccna-200-301-v1.1/04-ip-services.md#topic-4.7) لمراجعة مفهوم التقييد (Policing).

<a id="topic-3.4"></a>
### 3.4 — ميزات أمان الحافة الأولى في IPv6 (Describe IPv6 First Hop security features (RA guard, DHCP guard, binding table, ND inspection/snooping, source guard))

#### الشرح

**الحافة الأولى (First hop)** هي الرابط بين جهاز المستخدم والسويتش الذي يصله بالراوتر. في IPv4 تعلمت حمايتها بـ DHCP Snooping وDAI وIP Source Guard. وفي IPv6 المشكلة أكبر، لأن الأجهزة تثق تلقائياً برسائل بروتوكول **اكتشاف الجيران (NDP)** المبني على ICMPv6: أي جهاز على الشبكة المحلية يستطيع أن يرسل **إعلان راوتر (Router Advertisement, RA)** فيصبح بوابة افتراضية للجميع، أو يرد على طلبات DHCPv6 فيوزع عناوين وخوادم DNS مزيفة، أو يرسل **إعلان جار (Neighbor Advertisement, NA)** يدّعي فيه عنوان غيره. لهذا جمعت Cisco مجموعة ميزات تُسمى **أمان الحافة الأولى في IPv6 (IPv6 First Hop Security, FHS)**، تعمل على سويتش الوصول لا على الراوتر. وصياغة الموضوع «Describe»، فالمطلوب أن تعرف ماذا تحمي كل ميزة وكيف.

**الهجمات التي تعالجها:**

| الهجوم | ما يحدث | الميزة المضادة |
|---|---|---|
| راوتر مزيف أو خاطئ (Rogue RA) | جهاز يعلن نفسه بوابة أو يعلن بادئة خاطئة، فتتحول الحركة إليه (رجل في المنتصف) أو تتعطل | RA Guard |
| خادم DHCPv6 مزيف | يوزع عناوين أو DNS مزيفاً | DHCPv6 Guard |
| انتحال عنوان في ND | جهاز يرسل NA بعنوان غيره فيسرق حركته | ND Inspection مع جدول الارتباطات |
| انتحال المصدر | حزم بعناوين مصدر لم تُخصص للجهاز | IPv6 Source Guard (وPrefix Guard) |
| استنزاف ذاكرة ND | مسح عناوين كثيرة غير موجودة في الشبكة `/64` يملأ جدول الجيران في الراوتر | Destination Guard |

**جدول الارتباطات (Binding table):** هو الأساس الذي تعتمد عليه معظم الميزات الأخرى. يبنيه السويتش بالتنصت على الحركة (**Snooping** أو Gleaning) لرسائل ND ورسائل DHCPv6 (وARP وDHCPv4 في التنفيذ الموحد)، ويسجل لكل جهاز: عنوان IPv6، وعنوان MAC، وVLAN، والمنفذ، وحالة الإدخال مثل `REACHABLE` و`STALE` و`TENTATIVE` و`VERIFY`. وقد تُضاف إدخالات ثابتة يدوياً. في الإصدارات القديمة كان اسمه **IPv6 Snooping**، وفي الإصدارات الحديثة على Catalyst 9000 أصبح جزءاً من **SISF** (Switch Integrated Security Features) ويُدار بأوامر `device-tracking`.

**RA Guard:** يفحص رسائل RA الداخلة على كل منفذ حسب دوره (`device-role`): المنفذ المعرّف `host` تُسقط فيه كل رسائل RA وRedirect لأن الأجهزة الطرفية لا يجوز أن تعلن نفسها راوترات، والمنفذ المعرّف `router` (الوصلة إلى الراوتر الحقيقي) تُقبل فيه. ويمكن في وضع `router` التحقق من محتوى RA أيضاً: البادئات المعلنة مقابل قائمة بادئات، وأقصى أولوية راوتر (`router-preference maximum`)، وحدود عدد القفزات (`hop-limit`)، وعلما `managed-config-flag` و`other-config-flag`. والمعيار الذي يصفه RFC 6105. ومن قيوده المعروفة أن بعض التطبيقات القديمة كانت تُخدع برسائل RA مخبأة خلف رؤوس امتداد أو مجزأة، وعالج ذلك RFC 7113.

**DHCPv6 Guard:** يشبه RA Guard لكن لرسائل DHCPv6 الصادرة عن الخوادم والمرحّلات (Advertise وReply). المنفذ المعرّف `client` تُسقط فيه هذه الرسائل، والمنفذ المعرّف `server` تُقبل فيه، ويمكن التحقق من عنوان الخادم المسموح وبادئات العناوين المعطاة وقيمة الأفضلية.

**ND Inspection (ويسمى أيضاً ND Snooping):** يفحص رسائل NS وNA وRS وRA وRedirect، ويتعلم منها الارتباطات، ثم يقارن كل رسالة لاحقة بالجدول: إذا ادعى جهاز على منفذ ما عنواناً مسجلاً لجهاز آخر على منفذ آخر، أُسقطت الرسالة. وهو المقابل في IPv6 لـ DAI في IPv4.

**IPv6 Source Guard:** يمنع أي حزمة بيانات عنوان مصدرها غير مسجل في جدول الارتباطات لذلك المنفذ، وهو المقابل لـ IP Source Guard في IPv4. ويحتاج إلى جدول ارتباطات صحيح، وإلا أسقط حركة الأجهزة المشروعة. و**Prefix Guard** يكمله فيسمح فقط بالمصادر التي تنتمي إلى بادئة معلنة على الرابط.

**كيف تجتمع الميزات:**

```mermaid
flowchart TD
  T["Binding table: IPv6 وMAC وVLAN والمنفذ والحالة"]
  ND["رسائل ND"] -- "تعلّم" --> T
  DH["رسائل DHCPv6"] -- "تعلّم" --> T
  T --> NDI["ND Inspection: رفض NA وNS المنتحلة"]
  T --> SG["Source Guard: رفض المصادر غير المسجلة"]
  T --> DG["Destination Guard: رفض الحل لوجهات مجهولة"]
  RA["RA Guard: حسب device-role"] -.-> P["منفذ الوصول"]
  DHG["DHCPv6 Guard: حسب device-role"] -.-> P
```

#### مثال عملي

سويتش وصول Catalyst 9300 (صيغة SISF؛ الصيغ تختلف حسب الإصدار والمنصة): المنفذ `GigabitEthernet1/0/48` يصل الراوتر R1، والمنافذ `1/0/1-24` للمستخدمين، وخادم DHCPv6 خلف الراوتر.

```text
SW1(config)# device-tracking policy DT-ACCESS
SW1(config-device-tracking)# security-level guard
SW1(config-device-tracking)# tracking enable
SW1(config-device-tracking)# exit
SW1(config)# ipv6 nd raguard policy RA-HOST
SW1(config-nd-raguard)# device-role host
SW1(config-nd-raguard)# exit
SW1(config)# ipv6 nd raguard policy RA-ROUTER
SW1(config-nd-raguard)# device-role router
SW1(config-nd-raguard)# exit
SW1(config)# ipv6 dhcp guard policy DH-CLIENT
SW1(config-dhcp-guard)# device-role client
SW1(config-dhcp-guard)# exit
SW1(config)# ipv6 dhcp guard policy DH-SERVER
SW1(config-dhcp-guard)# device-role server
SW1(config-dhcp-guard)# exit
SW1(config)# interface range GigabitEthernet1/0/1 - 24
SW1(config-if-range)# device-tracking attach-policy DT-ACCESS
SW1(config-if-range)# ipv6 nd raguard attach-policy RA-HOST
SW1(config-if-range)# ipv6 dhcp guard attach-policy DH-CLIENT
SW1(config-if-range)# exit
SW1(config)# interface GigabitEthernet1/0/48
SW1(config-if)# ipv6 nd raguard attach-policy RA-ROUTER
SW1(config-if)# ipv6 dhcp guard attach-policy DH-SERVER
```

جدول الارتباطات بعد اتصال جهازين (مخرجات تمثيلية مختصرة):

```text
SW1# show device-tracking database
    Network Layer Address          Link Layer Address  Interface  vlan  prlvl  age    state
ND  FE80::5054:FF:FE12:3401        5254.0012.3401      Gi1/0/1    10    0005   45s    REACHABLE
DH6 2001:DB8:0:10::1A              5254.0012.3401      Gi1/0/1    10    0024   2mn    REACHABLE
ND  2001:DB8:0:10::5054:FF:FE12:3402 5254.0012.3402    Gi1/0/2    10    0005   3mn    STALE
```

لو وصل حاسوب يعمل عليه نظام مشاركة اتصال يرسل RA إلى المنفذ `Gi1/0/5`، تسقط رسائله بسياسة `RA-HOST` ولا تتغير البوابة الافتراضية لبقية الأجهزة.

#### الأخطاء الشائعة

- **ربط سياسة `host` بالمنفذ المتجه إلى الراوتر** (أو إلى سويتش أعلى يأتي منه RA)، فتُسقط رسائل RA الحقيقية وتفقد الأجهزة بوابتها وعناوين SLAAC.
- **ربط DHCPv6 Guard بدور `client` على منفذ الخادم أو المرحّل،** فلا يصل أي رد DHCPv6.
- **تفعيل Source Guard قبل أن يمتلئ جدول الارتباطات** أو مع أجهزة لا يراها السويتش تتعلم عناوينها (عناوين ثابتة لم ترسل ND)، فتُسقط حركتها.
- **الخلط بين مستوى الدور:** RA Guard وDHCPv6 Guard يعتمدان على دور المنفذ، أما ND Inspection وSource Guard فيعتمدان على جدول الارتباطات.
- **افتراض الدعم الكامل في الصور الافتراضية** مثل IOSvL2، فهي تدعم جزءاً فقط من هذه الميزات.

#### استكشاف الأعطال

1. `show device-tracking database` (أو `show ipv6 neighbor binding` في الإصدارات القديمة) للتأكد من أن الأجهزة مسجلة على المنافذ الصحيحة.
2. `show device-tracking policies` و`show ipv6 nd raguard policy <name>` و`show ipv6 dhcp guard policy <name>` لمعرفة السياسات والمنافذ المرتبطة بها.
3. على جهاز المستخدم: إذا لم تظهر بوابة افتراضية أو عنوان SLAAC، فافحص هل تصل رسائل RA، وهل منفذ الراوتر مربوط بسياسة `router`.
4. `show device-tracking counters` (أو ما يقابله حسب الإصدار) لعدادات الرسائل المسقطة لكل منفذ وسببها.
5. عند فشل DHCPv6 المحلي: تحقق من دور المنفذ المتجه إلى الخادم أو المرحّل.

#### نقاط مهمة للامتحان

- RA Guard يسقط رسائل RA على المنافذ بدور `host` ويقبلها على المنافذ بدور `router`، ويستطيع فحص البادئات والأولوية في وضع `router`.
- DHCPv6 Guard يسقط رسائل الخادم (Advertise وReply) على منافذ `client` ويقبلها على منافذ `server`.
- جدول الارتباطات يُبنى بالتنصت على ND وDHCPv6، ويُدار في الإصدارات الحديثة بـ `device-tracking` (SISF)، وكان اسمه IPv6 Snooping.
- ND Inspection يقابل DAI، وIPv6 Source Guard يقابل IP Source Guard، وكلاهما يعتمد على جدول الارتباطات.
- Destination Guard يحمي جدول الجيران في الراوتر من الاستنزاف بمسح الشبكة `/64`.
- هذه الميزات تُطبق على سويتش الوصول عند الحافة الأولى لا على الراوتر.

#### أسئلة مراجعة

1. بعد تفعيل RA Guard فقدت أجهزة VLAN 10 بوابتها الافتراضية في IPv6، رغم أن الراوتر يعمل. ما الخطأ المرجح؟
   <details><summary>الإجابة</summary>المنفذ المتجه إلى الراوتر الحقيقي (أو الوصلة الصاعدة) مربوط بسياسة دورها `host`، فتُسقط رسائل RA الحقيقية. يجب ربط سياسة دورها `router` بذلك المنفذ.</details>
2. أي ميزة تمنع جهازاً على منفذ وصول من إرسال NA يدّعي فيه عنوان البوابة الافتراضية؟
   <details><summary>الإجابة</summary>ND Inspection، إذ يقارن الرسالة بجدول الارتباطات فيجد أن العنوان مسجل على منفذ آخر (منفذ الراوتر) فيُسقطها.</details>
3. ما العلاقة بين IPv6 Source Guard وجدول الارتباطات، وما خطر تفعيله مبكراً؟
   <details><summary>الإجابة</summary>Source Guard يسمح فقط بالمصادر المسجلة في الجدول على ذلك المنفذ. إذا فُعّل قبل أن يتعلم السويتش عناوين الأجهزة، أو لأجهزة بعناوين لم يرصدها، فستُسقط حركتها المشروعة.</details>
4. ما الفرق بين ما يحمي منه RA Guard وما يحمي منه DHCPv6 Guard؟
   <details><summary>الإجابة</summary>RA Guard يحمي من الراوترات المزيفة التي تعلن نفسها بوابة أو تعلن بادئات خاطئة عبر RA، وDHCPv6 Guard يحمي من خوادم DHCPv6 المزيفة التي توزع عناوين أو DNS أو معلومات خاطئة.</details>
5. ما الهجوم الذي يعالجه Destination Guard، ولماذا هو خاص بـ IPv6؟
   <details><summary>الإجابة</summary>استنزاف ذاكرة اكتشاف الجيران في الراوتر بإرسال حزم إلى عناوين كثيرة غير موجودة داخل شبكة `/64`، فيحاول الراوتر حلها كلها. هو خاص بـ IPv6 لأن الشبكة `/64` فيها عدد هائل من العناوين الممكنة لا يمكن مسحه في IPv4.</details>

#### اللابات وبنك الأسئلة

- [لاب ENARSI 09-01: خدمات البنية التحتية وأمانها](../../../ccnp-enterprise/enarsi/09-infrastructure-services-and-security/labs/enarsi-lab-09-01-infrastructure-services/README.md) — المستوى المتقدم، وفيه RA Guard وDHCPv6 Guard على SW1.
- لا يوجد بعد بنك أسئلة خاص بموضوعات ENARSI في المستودع.
- [وحدة ENARSI 09: خدمات البنية التحتية وأمانها](../../../ccnp-enterprise/enarsi/09-infrastructure-services-and-security/README.md) للشرح بالإنجليزية.
- [القسم 5.7 في كتاب CCNA: DHCP Snooping وDAI وPort Security](../ccna-200-301-v1.1/05-security-fundamentals.md#topic-5.7) لمقابلاتها في IPv4، و[القسم 3.2.b في هذا الكتاب](#topic-3.2.b).
