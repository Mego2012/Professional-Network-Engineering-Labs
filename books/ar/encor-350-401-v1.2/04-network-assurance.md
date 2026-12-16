## الفصل 4 — ضمان الشبكة (Network Assurance)

**ضمان الشبكة (Network Assurance)** هو أن تعرف حالة شبكتك قبل أن يخبرك المستخدمون بها، وأن تملك الأدوات التي تثبت أين المشكلة عندما تقع. يغطي هذا الفصل المجال الرسمي 4.0 (10% من الامتحان) بموضوعاته الستة: أدوات التشخيص الكلاسيكية (ping وtraceroute وdebug الشرطي وSNMP وSyslog)، وجمع بيانات التدفقات بـ Flexible NetFlow، ونسخ المرور للتحليل بـ SPAN وRSPAN وERSPAN، والقياس النشط بـ IP SLA، ومنصة Cisco Catalyst Center بسير عملها التقليدي والمعتمد على الذكاء الاصطناعي، وأخيراً الإدارة المبنية على النماذج بـ NETCONF وRESTCONF.

تعتمد الأمثلة على مخطط لاب الوحدة 20: فرع يقوده الراوتر R1 (Catalyst 8000V بنظام IOS XE) متصلاً بمزودين عبر `203.0.113.0/30` (الأساسي على `Gi1`) و`198.51.100.0/30` (الاحتياطي على `Gi2`)، وشبكة المستخدمين `10.0.10.0/24` على `Gi3.10`، وشبكة الإدارة `10.0.99.0/24` على `Gi3.99`، وخادم تجميع `10.0.99.50` يستقبل Syslog وSNMP وNetFlow ونسخ ERSPAN، والسويتش SW1 خلفه. المخرجات تمثيلية ما لم يُذكر غير ذلك.

<a id="topic-4.1"></a>
### 4.1 — تشخيص مشكلات الشبكة بـ debug الشرطي وtraceroute وping وSNMP وSyslog (Diagnose network problems using such as debugs, conditional debugs, traceroute, ping, SNMP, and syslog)

#### الشرح

الفعل هنا **التشخيص (Diagnose)**: لا يكفي أن تعرف الأداة، بل أن تختار الأداة المناسبة لكل مرحلة وتفسر نتيجتها. والأدوات في نص الموضوع تنقسم إلى ثلاث فئات: أدوات **اختبار نشط** (ping وtraceroute)، وأدوات **رؤية داخل الجهاز** (debug والـ debug الشرطي)، وأدوات **مراقبة مركزية** (SNMP وSyslog).

**منهجية قبل الأدوات:** الأسلوب المنظم يوفر الوقت: (1) حدد المشكلة بدقة (من؟ ماذا؟ منذ متى؟ ماذا تغير؟)، (2) اجمع المعلومات، (3) ضع فرضية، (4) اختبرها، (5) طبّق الحل ووثّقه. وطرق التقسيم الشائعة: **من الأسفل إلى الأعلى (Bottom-up)** في طبقات OSI، أو **من الأعلى إلى الأسفل (Top-down)**، أو **فرّق تسد (Divide and conquer)** بالبدء من طبقة الشبكة بـ ping، أو **اتباع المسار (Follow the path)** قفزة بعد قفزة، أو **مقارنة الإعدادات** بجهاز سليم.

**1. ping:** يرسل ICMP Echo Request وينتظر Echo Reply. الصيغة الموسعة في IOS تتيح تحديد **المصدر** (`source`) — وهو الأهم، لأن ping من الراوتر يخرج افتراضياً بعنوان واجهة الخروج، فقد ينجح بينما يفشل المستخدم الذي مسار عودته مختلف — و**الحجم** (`size`) و**منع التجزئة** (`df-bit`) لاكتشاف مشكلات MTU، و**التكرار** (`repeat`) و**المهلة** (`timeout`). رموز النتائج في IOS:

| الرمز | المعنى |
|---|---|
| `!` | وصل رد |
| `.` | انتهت المهلة دون رد |
| `U` | وصلت رسالة Destination Unreachable |
| `Q` | Source quench |
| `M` | تعذّر الإرسال لأن الحزمة تحتاج إلى تجزئة وعليها DF |
| `?` | نوع حزمة غير معروف |
| `&` | انتهى عمر الحزمة (TTL) |

`.!!!!` في أول ping طبيعي غالباً: الحزمة الأولى ضاعت أثناء حل ARP.

**2. traceroute:** يكشف القفزات على المسار بإرسال مسابرات بـ **TTL** متزايد (1 ثم 2 ثم 3...)، فيرد كل راوتر تنتهي عنده المسابرة برسالة ICMP Time Exceeded، والوجهة الأخيرة ترد بـ Port Unreachable. في IOS وLinux تُرسل المسابرات **UDP إلى منافذ عالية** (تبدأ في IOS من 33434)، بينما `tracert` في Windows يستخدم **ICMP Echo**. ثلاث مسابرات لكل قفزة افتراضياً. النجمة `*` تعني عدم الرد (قد يكون راوتراً يحد معدل ICMP ولا يعني بالضرورة عطلاً)، و`!H` أو `!N` أو `!P` تعني عدم وصول للمضيف أو الشبكة أو البروتوكول، و`!A` يعني المنع الإداري (ACL). ويتيح الإصدار الموسع في IOS اختيار المصدر وأقل وأعلى TTL.

**3. debug:** يعرض أحداثاً داخلية لحظة وقوعها. لكنه **يستهلك المعالج** لأن المخرجات تمر بمستوى العمليات، وdebug عام على راوتر إنتاجي مزدحم (مثل `debug ip packet` دون قيد) قد يوقفه. قواعد الاستخدام الآمن:
- أرسل المخرجات إلى **المخزن المؤقت** لا إلى وحدة التحكم: `logging buffered <size> debugging` مع `no logging console` أو رفع مستواه، ثم اقرأها بـ `show logging`. وفي جلسة SSH يلزم `terminal monitor` لرؤية الرسائل.
- اعرف ما هو مفعّل: `show debugging`. وأوقف كل شيء: `undebug all` (أو `no debug all`).
- ضع طوابع زمنية بالميلي ثانية: `service timestamps debug datetime msec`.

**4. الـ debug الشرطي (Conditional debug):** يقيد المخرجات بشرط، فيصبح استخدام debug آمناً على جهاز إنتاجي:
- `debug condition interface <if>`: يعرض أحداث الواجهة المحددة فقط لأنواع debug التي تدعم الشروط.
- `debug condition ip <address>` و`debug condition username <name>` وغيرها حسب الميزة.
- `debug ip packet <ACL> [detail]`: مقيد بقائمة وصول تحدد المصدر والوجهة. تذكر أن هذا الأمر يرى الحزم **التي تُعالج بالمعالج** فقط، لا الحزم الممررة بـ CEF.
- **في IOS XE** على راوترات الحافة (مثل Catalyst 8000) توجد أدوات المنصة: `debug platform condition ipv4 <prefix> both` ثم `debug platform condition start`، مع **متتبع الحزم (Packet Tracer)** `debug platform packet-trace packet <n>`، ثم `show platform packet-trace summary` الذي يعرض لكل حزمة مُطابِقة الواجهة الداخلة والخارجة والقرار (`FWD` أو `DROP` مع السبب). هذه أداة قوية لأنها ترى مسار الحزمة في طبقة التمرير نفسها، وتختلف التفاصيل بحسب المنصة.

**5. SNMP (Simple Network Management Protocol):** نموذج **مدير (Manager/NMS)** و**وكيل (Agent)** على الجهاز. البيانات منظمة في **MIB**، وكل متغير له **معرّف كائن (OID)** هرمي، مثل عدادات الواجهات في IF-MIB. العمليات: **Get** و**GetNext** و**GetBulk** (من v2c) للقراءة، و**Set** للكتابة، و**Trap** (إشعار بلا تأكيد) و**Inform** (إشعار بتأكيد، من v2c). المنافذ: **UDP 161** للاستعلامات إلى الوكيل، و**UDP 162** للإشعارات إلى المدير.

| الإصدار | الأمان | ملاحظة |
|---|---|---|
| v1 | سلسلة مجتمع (Community) نصية | قديم |
| v2c | سلسلة مجتمع نصية | أضاف GetBulk وInform وعدادات 64 بت |
| v3 | **USM**: مستخدمون ومصادقة وتشفير | ثلاثة مستويات: noAuthNoPriv وauthNoPriv و**authPriv** |

في SNMPv3 تُعرّف **مجموعة (Group)** بمستوى أمانها و**عرض (View)** يحدد الفروع المسموحة من MIB، ثم **مستخدمون** ينتمون إليها. المستوى المطلوب في الإنتاج **authPriv** (مصادقة SHA وتشفير AES)، مع ACL تحدد من يستعلم.

**6. Syslog:** الجهاز يولد رسائل أحداث بصيغة `%FACILITY-SEVERITY-MNEMONIC: description`، مثل `%LINEPROTO-5-UPDOWN`. مستويات الخطورة الثمانية (الأدنى رقماً أخطر):

| الرقم | الاسم | الرقم | الاسم |
|---|---|---|---|
| 0 | Emergency | 4 | Warning |
| 1 | Alert | 5 | Notification |
| 2 | Critical | 6 | Informational |
| 3 | Error | 7 | Debugging |

تحديد مستوى لوجهة يرسل **ذلك المستوى وكل ما هو أخطر منه**. الوجهات: وحدة التحكم (`logging console`)، وجلسات الطرفية (`logging monitor` مع `terminal monitor`)، والمخزن المؤقت (`logging buffered`)، وخادم Syslog (`logging host` مع `logging trap <level>`، والمستوى الافتراضي للخادم Informational). النقل التقليدي **UDP 514**، و**المنشأة (Facility)** الافتراضية للرسائل المرسلة إلى الخادم في IOS هي `local7`. وأدوات مفيدة: `logging source-interface Loopback0`، و`service sequence-numbers`، والطوابع الزمنية المعتمدة على NTP (الموضوع 3.3.a) حتى يمكن ربط الأحداث بين الأجهزة.

```mermaid
flowchart TD
    A["المستخدم: التطبيق لا يعمل"] --> B["ping من المضيف ومن الراوتر بالمصدر نفسه"]
    B -- "ينجح" --> C["المشكلة أعلى من الطبقة الثالثة:<br/>المنفذ، ACL، التطبيق"]
    B -- "يفشل" --> D["traceroute: أين يتوقف المسار؟"]
    D --> E["على الجهاز المشبوه:<br/>show logging / Syslog المركزي"]
    E --> F["debug شرطي مقيد بالمصدر أو الواجهة<br/>أو packet-trace في IOS XE"]
    F --> G["سبب محدد ← إصلاح ← تحقق ← توثيق"]
    H["SNMP: رسوم العدادات والأخطاء والإشعارات"] -.-> A
```

#### مثال عملي

**ping موسع لاكتشاف مشكلة MTU** عبر نفق نحو موقع آخر:

```text
R1# ping 10.20.0.1 source Loopback0 size 1500 df-bit repeat 3
Type escape sequence to abort.
Sending 3, 1500-byte ICMP Echos to 10.20.0.1, timeout is 2 seconds:
Packet sent with a source address of 10.0.0.1
Packet sent with the DF bit set
MMM
Success rate is 0 percent (0/3)
R1# ping 10.20.0.1 source Loopback0 size 1400 df-bit repeat 3
!!!
Success rate is 100 percent (3/3), round-trip min/avg/max = 8/9/11 ms
```

`M` تعني أن قفزة ما على المسار MTU فيها أقل من 1500، فيجب ضبط `ip mtu` و`ip tcp adjust-mss` على النفق.

**debug شرطي آمن** لمعرفة سبب رفض اتصال من `10.0.10.10`:

```text
R1(config)# ip access-list extended DBG
R1(config-ext-nacl)# permit ip host 10.0.10.10 host 192.0.2.2
R1(config-ext-nacl)# permit ip host 192.0.2.2 host 10.0.10.10
R1(config)# logging buffered 128000 debugging
R1# debug platform condition ipv4 access-list DBG both
R1# debug platform packet-trace packet 64
R1# debug platform condition start
R1# show platform packet-trace summary
Pkt   Input             Output            State  Reason
0     Gi3.10            Gi2               FWD
1     Gi2               Gi3.10            DROP   (Ipv4Acl)
R1# debug platform condition stop
R1# clear platform condition all
```

الحزمة الذاهبة مُررت، والعائدة أُسقطت بقائمة وصول على `Gi2`؛ صار السبب واضحاً دون أي خطر على المعالج.

**SNMPv3 وSyslog نحو المجمّع:**

```text
R1(config)# ip access-list standard SNMP-NMS
R1(config-std-nacl)# permit host 10.0.99.50
R1(config)# snmp-server view V-ALL iso included
R1(config)# snmp-server group NMS v3 priv read V-ALL access SNMP-NMS
R1(config)# snmp-server user nmsuser NMS v3 auth sha CHANGE_ME_LAB_ONLY priv aes 128 CHANGE_ME_LAB_ONLY
R1(config)# snmp-server enable traps snmp linkdown linkup
R1(config)# snmp-server host 10.0.99.50 version 3 priv nmsuser
R1(config)# logging source-interface Loopback0
R1(config)# logging host 10.0.99.50
R1(config)# logging trap notifications
R1(config)# service timestamps log datetime msec localtime show-timezone
```

ملاحظة: مستخدمو SNMPv3 لا يظهرون في `show running-config` لأن مفاتيحهم تُخزن مشتقة؛ تحقق منهم بـ `show snmp user`. ومخرجات تمثيلية:

```text
R1# show logging | include UPDOWN
Dec 16 10:22:41.118 AST: %LINK-3-UPDOWN: Interface GigabitEthernet2, changed state to down
Dec 16 10:22:42.120 AST: %LINEPROTO-5-UPDOWN: Line protocol on Interface GigabitEthernet2, changed state to down
```

الرسالة الأولى بخطورة 3 (Error) والثانية بخطورة 5 (Notification)، وكلتاهما تصلان إلى الخادم لأن `logging trap notifications` يرسل المستوى 5 وما دونه رقماً.

#### الأخطاء الشائعة

- **ping من الراوتر دون تحديد المصدر** ثم استنتاج أن المسار سليم للمستخدمين.
- **تفسير `*` في traceroute على أنه عطل** بينما الراوتر فقط لا يرد على المسابرات.
- **تشغيل debug عام مع `logging console`** على جهاز مزدحم، فيتجمد الجهاز.
- **نسيان `undebug all`** أو ترك الشروط بعد الانتهاء.
- **الظن أن `debug ip packet` يرى كل المرور**؛ يرى ما يصل إلى المعالج فقط.
- **عكس معنى مستوى Syslog**: `logging trap warnings` يرسل 0–4 لا 4–7.
- **SNMP v2c بسلسلة `public`** دون ACL، أو v3 بمستوى noAuthNoPriv.
- **غياب NTP**، فتظهر الطوابع الزمنية في السجلات المركزية متضاربة.

#### استكشاف الأعطال

1. `show logging`: حالة كل وجهة ومستواها وعدد الرسائل المرسلة والساقطة إلى الخادم.
2. `show debugging` و`show debug condition`: ما المفعّل وما الشروط.
3. `show snmp`, `show snmp user`, `show snmp group`, `show snmp host`: الإحصاءات والمستخدمون والوجهات؛ عدادات «Unknown user names» أو «Wrong digests» تكشف خطأ المستخدم أو كلمة المصادقة.
4. من المجمّع: هل يصل UDP 161 من المدير إلى الجهاز، وUDP 162/514 من الجهاز إلى المجمّع؟ وهل عنوان المصدر هو المسموح به؟
5. `show processes cpu sorted` قبل أي debug ثقيل وأثناءه.
6. لـ ping وtraceroute: كرر من المضيف ومن الراوتر وبالمصدر نفسه، وفي الاتجاهين، لاكتشاف مسار العودة غير المتماثل.

#### نقاط مهمة للامتحان

- رموز ping في IOS: `!` نجاح، `.` مهلة، `U` غير قابل للوصول، `M` يحتاج تجزئة مع DF.
- traceroute في IOS بـ UDP وTTL متزايد، وWindows `tracert` بـ ICMP؛ `!A` منع إداري.
- الـ debug الشرطي (`debug condition` وACL مع `debug ip packet` و`debug platform condition` مع packet-trace) يقيد المخرجات ويحمي المعالج.
- SNMP: UDP 161 للاستعلام و162 للإشعارات؛ v3 authPriv هو المطلوب، وInform مؤكد بعكس Trap.
- Syslog: 0 Emergency حتى 7 Debugging، والمستوى يشمل الأخطر منه، والخادم افتراضياً Informational وUDP 514.
- صيغة الرسالة `%FACILITY-SEVERITY-MNEMONIC`، والرقم في الوسط هو الخطورة.

#### أسئلة مراجعة

1. ping من R1 إلى خادم بعيد ينجح، لكن المستخدمين في `10.0.10.0/24` لا يصلون. ما الاختبار التالي؟
   <details><summary>الإجابة</summary>`ping` بالمصدر `Gi3.10` (أو عنوان من شبكة المستخدمين)، لأن ping العادي يخرج بعنوان واجهة الخروج، وقد يكون مسار العودة إلى `10.0.10.0/24` مفقوداً أو مفلتراً.</details>
2. ضُبط `logging trap errors`. هل تصل رسالة `%LINEPROTO-5-UPDOWN` إلى خادم Syslog؟
   <details><summary>الإجابة</summary>لا؛ errors هو المستوى 3، فيُرسل 0–3 فقط، والرسالة بخطورة 5.</details>
3. لماذا يُعد `debug ip packet` دون ACL خطراً، ولماذا قد لا يعرض المرور العابر أصلاً؟
   <details><summary>الإجابة</summary>لأنه يعرض كل حزمة تعالجها وحدة المعالجة فيرهقها على جهاز مزدحم؛ ولأن المرور المحوَّل بـ CEF لا يمر بالمعالج فلا يظهر فيه.</details>
4. ما الفرق بين SNMP Trap وInform؟
   <details><summary>الإجابة</summary>Trap إشعار بلا تأكيد قد يضيع، وInform يطلب من المدير تأكيد الاستلام ويُعاد إرساله إن لم يصل التأكيد.</details>
5. في traceroute ظهرت القفزة الثالثة `* * *` ثم أكملت القفزات الرابعة والخامسة حتى الوجهة. هل القفزة الثالثة معطلة؟
   <details><summary>الإجابة</summary>لا؛ المرور يعبرها بدليل وصول القفزات التالية، لكنها لا ترد برسائل Time Exceeded (حد معدل ICMP أو سياسة).</details>
6. أي مستوى SNMPv3 يوفر المصادقة والتشفير معاً، وما الأمر الذي يضبطه على مستوى المجموعة؟
   <details><summary>الإجابة</summary>authPriv، ويُضبط بالكلمة `priv` في `snmp-server group <name> v3 priv`.</details>

#### اللابات وبنك الأسئلة

- [لاب ENCOR 20-01: ضمان الشبكة — IP SLA وFlexible NetFlow وSPAN/ERSPAN وSNMPv3 والقياس عن بعد](../../../ccnp-enterprise/encor/20-network-assurance/labs/encor-lab-20-01-assurance-netflow-sla-telemetry/README.md) — المستوى المتقدم.
- [لاب CCNA 15-04: استطلاع SNMP والإشعارات](../../../ccna/15-device-management/labs/ccna-lab-15-04-snmp-polling-traps-informs/README.md) و[لاب CCNA 16-02: عزل الأعطال طبقة بطبقة](../../../ccna/16-network-troubleshooting/labs/ccna-lab-16-02-layered-fault-isolation/README.md) — تدريب تأسيسي.
- لا يوجد بعد بنك أسئلة مخصص لهذا الموضوع في `questions/encor-350-401-v1.2/`.
- [وحدة ENCOR 20: ضمان الشبكة](../../../ccnp-enterprise/encor/20-network-assurance/README.md) للشرح الكامل بالإنجليزية.
- مراجعة CCNA: [وظيفة SNMP](../ccna-200-301-v1.1/04-ip-services.md#topic-4.4) و[مستويات Syslog](../ccna-200-301-v1.1/04-ip-services.md#topic-4.5).

<a id="topic-4.2"></a>
### 4.2 — إعداد Flexible NetFlow والتحقق منه (Configure and verify Flexible NetFlow)

#### الشرح

SNMP يخبرك أن الرابط ممتلئ بنسبة 95%، لكنه لا يخبرك **من** يملؤه. هنا يأتي **NetFlow**: تقنية تجمع على الراوتر أو السويتش ملخصاً لكل **تدفق (Flow)** يمر به، وتصدّر هذه الملخصات إلى **مجمّع (Collector)** يحللها ويعرض أكثر المستخدمين استهلاكاً، والتطبيقات، والاتجاهات عبر الزمن. الاستخدامات: تخطيط السعة، وكشف الشذوذ الأمني (مسح منافذ أو تسرب بيانات أو هجوم حجب خدمة)، والتحقق من تطبيق سياسات QoS، وتحميل التكلفة على الأقسام.

**ما التدفق؟** مجموعة حزم تشترك في قيم **حقول مفتاحية (Key fields)**. في NetFlow التقليدي الحقول ثابتة وسبعة: عنوان المصدر، وعنوان الوجهة، ومنفذ المصدر، ومنفذ الوجهة، والبروتوكول، وقيمة ToS، والواجهة الداخلة. أي حزمة تختلف في حقل منها تبدأ تدفقاً جديداً. وتُجمع مع كل تدفق **حقول غير مفتاحية (Non-key fields)** تُسجل ولا تميز التدفقات: عدد البايتات والحزم، وطابع أول حزمة وآخر حزمة، وواجهة الخروج، وأعلام TCP، والقفزة التالية.

**إصدارات التصدير:**

| الإصدار | الخصائص |
|---|---|
| v5 | صيغة ثابتة لـ IPv4 فقط، شائعة قديماً |
| v9 | مبني على **القوالب (Templates)** (RFC 3954)، يدعم IPv6 وMPLS وحقولاً اختيارية |
| IPFIX | المعيار المفتوح للـ IETF (RFC 7011) المشتق من v9، ويُسمى أحياناً «v10» |

**Flexible NetFlow (FNF)** هو الإطار الحالي في IOS XE، و«مرن» لأنك أنت تختار الحقول المفتاحية وغير المفتاحية، فيمكن بناء سجل لأغراض أمنية وآخر لتخطيط السعة على الواجهة نفسها. يتكون من أربعة كائنات مستقلة يُعاد استخدامها:

1. **سجل التدفق (Flow record):** يعرّف التدفق. أوامر `match` تحدد **الحقول المفتاحية**، وأوامر `collect` تحدد **غير المفتاحية**. وتوجد سجلات جاهزة مثل `netflow ipv4 original-input` تحاكي NetFlow التقليدي.
2. **مُصدِّر التدفق (Flow exporter):** إلى أين تُرسل البيانات وكيف: `destination` (عنوان المجمّع)، و`source` (يُفضل Loopback)، و`transport udp <port>` (المنفذ الشائع 2055، و4739 هو المنفذ القياسي لـ IPFIX)، و`export-protocol` (`netflow-v9` أو `ipfix`)، ومهلة إعادة إرسال القوالب `template data timeout`.
3. **مراقب التدفق (Flow monitor):** يربط سجلاً بمُصدِّر واحد أو أكثر، ويملك **ذاكرة التخزين (Cache)** ومؤقتاتها: **المهلة النشطة (Active timeout)** تصدّر التدفقات الطويلة دورياً وهي تعمل (الافتراضي 1800 ثانية)، و**مهلة الخمول (Inactive timeout)** تصدّر التدفق وتحذفه بعد توقفه (الافتراضي 15 ثانية)، إضافة إلى انتهاء TCP بـ FIN أو RST. تقليل المهلة النشطة إلى 60 ثانية يعطي رسوماً أدق للتدفقات الطويلة.
4. **المُعيِّن (Sampler) — اختياري:** يفحص حزمة من كل N حزمة على الروابط عالية السرعة لتخفيف الحمل، على حساب الدقة.

ثم يُطبق المراقب على الواجهة واتجاهها: `ip flow monitor <name> input` أو `output` (و`ipv6 flow monitor` لـ IPv6). والأفضل عادة المراقبة **الداخلة** على كل الواجهات بدل الداخلة والخارجة معاً، كي لا يُحسب التدفق مرتين.

**حدود يجب فهمها:** NetFlow يصف **من تكلم مع من، ومتى، وبكم**؛ لا يحمل الحمولة ولا محتوى الحزم (لذلك يُكمل بـ SPAN في الموضوع 4.3). ويستهلك ذاكرة ومعالجاً على الجهاز بحسب عدد التدفقات، وعلى سويتشات Catalyst يُنفذ في العتاد بحدود تختلف حسب الطراز. وفي IOS XE يمكن إضافة حقول تعريف التطبيقات بـ NBAR (`match application name`) ضمن حلول **AVC**، وتستهلك Catalyst Center وSD-WAN Manager بيانات التدفقات نفسها في لوحاتها.

```mermaid
flowchart LR
    REC["flow record FR-IPV4<br/>match: المصدر، الوجهة، المنافذ، البروتوكول، ToS، الواجهة<br/>collect: البايتات، الحزم، الطوابع، واجهة الخروج"] --> MON["flow monitor FM-IPV4<br/>cache: active 60s / inactive 15s"]
    EXP["flow exporter FE-COL<br/>10.0.99.50 UDP 2055<br/>NetFlow v9 من Loopback0"] --> MON
    MON --> IF1["Gi1 input"]
    MON --> IF2["Gi2 input"]
    MON --> IF3["Gi3.10 input"]
    IF1 -. "سجلات التدفق" .-> COL["المجمّع 10.0.99.50"]
```

#### مثال عملي

مراقبة المرور الداخل على واجهتي المزودين وواجهة المستخدمين في R1، والتصدير إلى `10.0.99.50`:

```text
R1(config)# flow record FR-IPV4
R1(config-flow-record)# match ipv4 tos
R1(config-flow-record)# match ipv4 protocol
R1(config-flow-record)# match ipv4 source address
R1(config-flow-record)# match ipv4 destination address
R1(config-flow-record)# match transport source-port
R1(config-flow-record)# match transport destination-port
R1(config-flow-record)# match interface input
R1(config-flow-record)# collect interface output
R1(config-flow-record)# collect counter bytes long
R1(config-flow-record)# collect counter packets long
R1(config-flow-record)# collect timestamp absolute first
R1(config-flow-record)# collect timestamp absolute last
R1(config)# flow exporter FE-COL
R1(config-flow-exporter)# destination 10.0.99.50
R1(config-flow-exporter)# source Loopback0
R1(config-flow-exporter)# transport udp 2055
R1(config-flow-exporter)# export-protocol netflow-v9
R1(config-flow-exporter)# template data timeout 60
R1(config)# flow monitor FM-IPV4
R1(config-flow-monitor)# record FR-IPV4
R1(config-flow-monitor)# exporter FE-COL
R1(config-flow-monitor)# cache timeout active 60
R1(config-flow-monitor)# cache timeout inactive 15
R1(config)# interface range GigabitEthernet1 - 2
R1(config-if-range)# ip flow monitor FM-IPV4 input
R1(config)# interface GigabitEthernet3.10
R1(config-subif)# ip flow monitor FM-IPV4 input
```

التحقق (مخرجات تمثيلية ومختصرة):

```text
R1# show flow interface GigabitEthernet3.10
Interface GigabitEthernet3.10
  FNF:  monitor:         FM-IPV4
        direction:       Input
        traffic(ip):     on

R1# show flow monitor FM-IPV4 cache format table
  Cache type:                               Normal (Platform cache)
  Current entries:                               3

IPV4 SRC ADDR    IPV4 DST ADDR    TRNS SRC PORT  TRNS DST PORT  IP PROT  intf input  bytes long  pkts long
===============  ===============  =============  =============  =======  ==========  ==========  =========
10.0.10.10       192.0.2.2                52044            443        6  Gi3.10        48213004      33012
192.0.2.2        10.0.10.10                 443          52044        6  Gi2          912004112     611234
10.0.10.10       192.0.2.2                    0           2048        1  Gi3.10             840         10

R1# show flow exporter FE-COL statistics
Flow Exporter FE-COL:
  Packet send statistics (last cleared 00:12:40 ago):
    Successfully sent:         412                   (538212 bytes)
```

القراءة: السطر الثاني هو التدفق العائد من الخادم إلى المستخدم، وحجمه نحو 912 مليون بايت، أي أن `10.0.10.10` ينزّل ملفاً كبيراً. وفي سطر ICMP يظهر منفذ الوجهة `2048`، وهو ترميز نوع ICMP ورمزه في حقل المنفذ (النوع 8 × 256 + الرمز 0 = 2048 لـ Echo Request). وعداد `Successfully sent` المتزايد يثبت أن التصدير يعمل.

#### الأخطاء الشائعة

- **إنشاء السجل والمُصدِّر والمراقب ثم نسيان تطبيق المراقب على الواجهة.**
- **تعديل سجل مستخدم في مراقب مطبق**؛ يرفض IOS التعديل غالباً حتى يُزال المراقب من الواجهات.
- **المراقبة الداخلة والخارجة على كل الواجهات**، فيتضاعف المرور في التقارير.
- **المجمّع ينتظر IPFIX على 4739 والمُصدِّر يرسل v9 على 2055**، أو جدار ناري يمنع UDP.
- **مصدر التصدير عنوان واجهة متغير** لا يعرفه المجمّع، فيُنسب المرور إلى جهاز مجهول.
- **ترك المهلة النشطة على 1800 ثانية** ثم الاستغراب من «قفزات» في الرسوم كل نصف ساعة.
- **الظن أن NetFlow يلتقط الحمولة.**

#### استكشاف الأعطال

1. `show flow interface <if>`: هل المراقب مطبق وبالاتجاه الصحيح؟
2. `show flow monitor <name> cache`: هل تمتلئ الذاكرة بالتدفقات؟ إن كانت فارغة فالمرور لا يمر بالواجهة المراقبة أو الاتجاه خاطئ.
3. `show flow monitor <name> statistics`: التدفقات المضافة والمصدّرة وحالات امتلاء الذاكرة.
4. `show flow exporter <name> statistics` و`show flow exporter <name> templates`: هل تُرسل الحزم والقوالب؟
5. `show flow record <name>` لمراجعة الحقول المفتاحية.
6. على المجمّع: التقاط `udp port 2055` للتأكد من الوصول، والتأكد من أن القوالب وصلت قبل البيانات (مع v9/IPFIX لا تُفك البيانات دون القالب).

#### نقاط مهمة للامتحان

- مكونات FNF: Flow record (match = مفتاحي، collect = غير مفتاحي)، وFlow exporter، وFlow monitor، وSampler اختياري.
- يُطبق بـ `ip flow monitor <name> input|output` على الواجهة.
- v5 ثابت لـ IPv4، وv9 بالقوالب، وIPFIX معيار IETF مبني على v9.
- المهلة النشطة الافتراضية 1800 ثانية، ومهلة الخمول 15 ثانية.
- التحقق: `show flow monitor <name> cache` و`show flow exporter statistics` و`show flow interface`.
- NetFlow يصف بيانات التدفق الوصفية لا محتوى الحزم.

#### أسئلة مراجعة

1. ما الفرق بين `match ipv4 source address` و`collect ipv4 source address` في سجل التدفق؟
   <details><summary>الإجابة</summary>`match` يجعل العنوان حقلاً مفتاحياً، فكل عنوان مصدر مختلف يكوّن تدفقاً مستقلاً؛ `collect` يسجله فقط مع التدفق دون أن يميز به التدفقات.</details>
2. ذاكرة المراقب مليئة بالتدفقات، لكن المجمّع لا يعرض شيئاً. ما الذي تفحصه؟
   <details><summary>الإجابة</summary>`show flow exporter statistics` لعدد الحزم المرسلة، والمنفذ والبروتوكول (v9 أم IPFIX) المتوقعين على المجمّع، والوصول عبر UDP، وعنوان المصدر، ووصول القوالب.</details>
3. لماذا يُفضل تطبيق المراقبة الداخلة على كل الواجهات بدل الداخلة والخارجة؟
   <details><summary>الإجابة</summary>لأن كل تدفق عابر يدخل واجهة ويخرج من أخرى؛ مراقبة الاتجاهين على الجميع تحسبه مرتين في التقارير.</details>
4. تدفق نسخ احتياطي يستمر ساعتين. متى يظهر على المجمّع لأول مرة بالإعدادات الافتراضية؟
   <details><summary>الإجابة</summary>بعد انتهاء المهلة النشطة الافتراضية (1800 ثانية = 30 دقيقة)، ثم كل 30 دقيقة، وأخيراً عند انتهائه؛ لذلك تُقلل المهلة النشطة للحصول على رؤية أدق.</details>
5. لماذا يحتاج المجمّع إلى رسائل القالب في NetFlow v9؟
   <details><summary>الإجابة</summary>لأن سجلات البيانات لا تحمل أسماء الحقول ولا أطوالها؛ القالب يصف بنيتها، ودونه لا يستطيع المجمّع تفسيرها.</details>

#### اللابات وبنك الأسئلة

- [لاب ENCOR 20-01: ضمان الشبكة — IP SLA وFlexible NetFlow وSPAN/ERSPAN وSNMPv3 والقياس عن بعد](../../../ccnp-enterprise/encor/20-network-assurance/labs/encor-lab-20-01-assurance-netflow-sla-telemetry/README.md) — المستوى المتقدم (المهمة 5).
- لا يوجد بعد بنك أسئلة مخصص لهذا الموضوع في `questions/encor-350-401-v1.2/`.
- [وحدة ENCOR 20: ضمان الشبكة](../../../ccnp-enterprise/encor/20-network-assurance/README.md) للشرح الكامل بالإنجليزية.
- مكمّل: [SPAN/RSPAN/ERSPAN](#topic-4.3) لالتقاط الحمولة نفسها.

<a id="topic-4.3"></a>
### 4.3 — إعداد SPAN وRSPAN وERSPAN (Configure SPAN/RSPAN/ERSPAN)

#### الشرح

عندما لا تكفي العدادات والسجلات وNetFlow، تحتاج إلى **الحزم نفسها**: لتحليلها في Wireshark، أو لتغذية نظام كشف التسلل (IDS)، أو أداة مراقبة أداء التطبيقات، أو جهاز تسجيل المكالمات. في شبكة مبنية بالسويتشات لا يرى المحلل المرور بين جهازين آخرين، لأن السويتش يرسل كل إطار إلى منفذ وجهته فقط. الحل هو **نسخ المنافذ (Port mirroring)**، وفي Cisco ثلاثة أشكال تختلف في **مدى بعد** أداة التحليل عن مصدر المرور.

**المفاهيم المشتركة:**

- **الجلسة (Session):** رقم يجمع المصادر والوجهة، ويُضبط بـ `monitor session <n>`. عدد الجلسات المسموح به يختلف حسب المنصة.
- **المصدر (Source):** منافذ أو قنوات EtherChannel أو **شبكات VLAN** كاملة (VSPAN). ويُحدد الاتجاه: `rx` (الداخل)، أو `tx` (الخارج)، أو `both` (الافتراضي).
- **الوجهة (Destination):** المنفذ الذي تتصل به أداة التحليل. منفذ الوجهة **يفقد وظيفته العادية**: لا يشارك في STP، ولا يتعلم عناوين MAC، ولا يمرر المرور الداخل إليه افتراضياً (إلا مع خيار `ingress` حيث تدعمه المنصة). ولا يجوز أن يكون منفذ وجهة مصدراً في جلسة أخرى.
- **الخيارات:** `encapsulation replicate` لنسخ الإطارات بوسوم 802.1Q والبروتوكولات الأخرى كما هي، و`filter vlan` لتقييد المصادر من Trunk إلى شبكات معينة.

**قيود حاسمة:** النسخ عملية أقل أولوية من التمرير العادي؛ إذا كان مجموع مرور المصادر (مثلاً عدة منافذ بالاتجاهين) أكبر من سعة منفذ الوجهة، **تُسقط النسخ** دون أي أثر على المرور الأصلي. والإطارات التالفة (أخطاء CRC) لا تُنسخ عادة. ولهذا فإن البيئات التي تحتاج التقاطاً مضموناً بلا فقد تستخدم **أجهزة TAP** فيزيائية بدل SPAN.

**1. SPAN المحلي (Local SPAN):** المصدر والوجهة على **السويتش نفسه** (أو أعضاء المكدس نفسه). أبسط الأنواع.

**2. RSPAN (Remote SPAN):** المصدر على سويتش والوجهة على سويتش آخر في **الشبكة نفسها من الطبقة الثانية**. تُنقل النسخ عبر **شبكة VLAN خاصة بالنسخ (RSPAN VLAN)** تُنشأ بالأمر `remote-span` تحت VLAN، وتُحمل على الـ Trunks بين السويتشين. خصائصها: لا يُتعلم عليها MAC، ويُعطّل عليها التعلم لأن مرورها نسخ؛ ويجب أن تكون مسموحة على كل Trunk في الطريق؛ وتستهلك عرض نطاق تلك الروابط. على سويتش المصدر: الوجهة هي `remote vlan`؛ وعلى سويتش الوجهة: المصدر هو `remote vlan` والوجهة منفذ الأداة.

**3. ERSPAN (Encapsulated Remote SPAN):** حين تكون أداة التحليل **خلف شبكة موجهة (Layer 3)**، كأن تكون في مركز البيانات والمصدر في فرع. يغلّف الجهاز النسخ في **GRE** مع ترويسة ERSPAN تحمل **معرّف الجلسة (ERSPAN ID)**، ويرسلها كحزم IP عادية إلى عنوان الوجهة. في الطرف الآخر إما جهاز Cisco بجلسة `erspan-destination` يفك التغليف ويخرج الإطارات على منفذ، أو أداة مثل Wireshark تفهم ERSPAN مباشرة. على راوترات IOS XE (مثل Catalyst 8000) وعلى سويتشات Catalyst 9000 تُضبط بجلسة من النوع `erspan-source`، بخيارات: `erspan-id` و`ip address` (الوجهة) و`origin ip address` (المصدر). وللاعتبار: الحزم المغلفة أكبر من الأصلية (ترويسات GRE وERSPAN وIP)، فقد تحتاج إلى MTU أكبر على المسار أو تتجزأ؛ ولا تجعل واجهة يخرج منها مرور ERSPAN نفسه مصدراً للجلسة، وإلا نُسخت النسخ في حلقة.

| المقارنة | SPAN | RSPAN | ERSPAN |
|---|---|---|---|
| موقع الأداة | السويتش نفسه | سويتش آخر في نطاق L2 نفسه | أي مكان قابل للتوجيه |
| النقل | داخلي | RSPAN VLAN على Trunks | GRE فوق IP |
| أوامر خاصة | — | `remote-span` و`remote vlan` | `type erspan-source` و`erspan-id` |
| أثر على الشبكة | لا شيء خارج السويتش | عرض نطاق Trunks | عرض نطاق المسار الموجه وMTU |

**بدائل مكملة في IOS XE:** **الالتقاط المضمّن (Embedded Packet Capture, EPC)** بالأمر `monitor capture` يلتقط الحزم على الجهاز نفسه ويحفظها بصيغة pcap، وهو مفيد عندما لا تتوفر أداة متصلة.

```mermaid
flowchart LR
    subgraph L["SPAN محلي"]
        P1["PC1 Gi0/1 — مصدر"] --> SW1["SW1"] --> A1["Gi0/3 — Wireshark"]
    end
    subgraph R["RSPAN"]
        ASW["ASW1 مصدر Gi1/0/5"] -- "RSPAN VLAN 900 على Trunk" --> DSW["DSW1 الوجهة Gi1/0/24"] --> A2["أداة التحليل"]
    end
    subgraph E["ERSPAN"]
        R1["R1 مصدر Gi1<br/>origin 10.0.0.1"] -- "GRE/ERSPAN ID 10 عبر L3" --> COL["10.0.99.50<br/>Wireshark"]
    end
```

#### مثال عملي

**SPAN محلي على SW1:** نسخ مرور PC1 (`Gi0/1`) في الاتجاهين إلى منفذ المجمّع `Gi0/3`:

```text
SW1(config)# monitor session 1 source interface GigabitEthernet0/1 both
SW1(config)# monitor session 1 destination interface GigabitEthernet0/3
SW1# show monitor session 1
Session 1
---------
Type                     : Local Session
Source Ports             :
    Both                 : Gi0/1
Destination Ports        : Gi0/3
    Encapsulation        : Native
          Ingress        : Disabled
```

(مخرجات تمثيلية.) `Encapsulation: Native` تعني أن النسخ تخرج دون وسوم، و`Ingress: Disabled` تعني أن المنفذ لا يقبل مرور الأداة.

**RSPAN بين ASW1 وDSW1:** نسخ مرور شبكة الصوت VLAN 20 من ASW1 إلى أداة على DSW1:

```text
ASW1(config)# vlan 900
ASW1(config-vlan)# name RSPAN
ASW1(config-vlan)# remote-span
ASW1(config)# monitor session 2 source vlan 20 rx
ASW1(config)# monitor session 2 destination remote vlan 900

DSW1(config)# vlan 900
DSW1(config-vlan)# name RSPAN
DSW1(config-vlan)# remote-span
DSW1(config)# monitor session 2 source remote vlan 900
DSW1(config)# monitor session 2 destination interface GigabitEthernet1/0/24
```

ويجب إضافة 900 إلى قائمة الشبكات المسموح بها على الـ Trunk بينهما: `switchport trunk allowed vlan add 900`.

**ERSPAN على R1:** نسخ مرور الرابط الأساسي `Gi1` إلى المجمّع `10.0.99.50` (الموجود خلف `Gi3.99`):

```text
R1(config)# monitor session 3 type erspan-source
R1(config-mon-erspan-src)# description ISP1-WAN-to-collector
R1(config-mon-erspan-src)# source interface GigabitEthernet1 both
R1(config-mon-erspan-src)# no shutdown
R1(config-mon-erspan-src)# destination
R1(config-mon-erspan-src-dst)# erspan-id 10
R1(config-mon-erspan-src-dst)# ip address 10.0.99.50
R1(config-mon-erspan-src-dst)# origin ip address 10.0.0.1
```

لاحظ أن جلسات ERSPAN تُنشأ **معطلة**، فيلزم `no shutdown`. وعلى المجمّع يُلتقط المرور بمرشح `proto gre` فيظهر في Wireshark كإطارات ERSPAN تحمل الإطار الأصلي. واخترنا `Gi1` لا `Gi3`، لأن النسخ تخرج عبر `Gi3` فلو كان مصدراً لنُسخت النسخ نفسها.

```text
R1# show monitor session 3
Session 3
---------
Type                   : ERSPAN Source Session
Status                 : Admin Enabled
Source Ports           :
    Both               : Gi1
Destination IP Address : 10.0.99.50
Origin IP Address      : 10.0.0.1
ERSPAN ID              : 10
```

#### الأخطاء الشائعة

- **توقع اتصال شبكي عادي على منفذ الوجهة** (مثلاً حاسوب المحلل يحاول تصفح الإنترنت منه).
- **مصادر كثيرة بالاتجاهين على منفذ وجهة بسعة واحدة**، فتُسقط النسخ ويُظن أن الحزم مفقودة في الشبكة.
- **نسيان `remote-span`** على الـ VLAN في أحد السويتشين، أو عدم السماح بها على Trunk وسيط.
- **نسيان `no shutdown`** في جلسة ERSPAN.
- **مصدر ERSPAN على الواجهة التي تخرج منها النسخ.**
- **MTU غير كافٍ على مسار ERSPAN**، فتتجزأ النسخ أو تُسقط.
- **ترك جلسات SPAN قديمة بعد انتهاء التحليل**، فتستهلك موارد وقد تكشف بيانات حساسة.

#### استكشاف الأعطال

1. `show monitor session <n>` (و`detail`): المصادر والاتجاه والوجهة والحالة.
2. `show interfaces <dest> status`: منفذ الوجهة يظهر عادة بحالة `monitoring` أو ما يماثلها.
3. لـ RSPAN: `show vlan remote-span` على كل سويتش، و`show interfaces trunk` للتأكد من مرور VLAN على كل Trunk.
4. لـ ERSPAN: `ping 10.0.99.50 source Loopback0` للتأكد من الوصول من عنوان المصدر، وفحص ACL على GRE (بروتوكول IP 47) في الطريق.
5. قارن عدادات مصدر الجلسة بعدد الحزم الملتقطة؛ فرق كبير يعني إسقاطاً بسبب السعة.
6. على الأداة: هل بطاقة الشبكة في الوضع المختلط (Promiscuous)؟ وهل مرشح الالتقاط صحيح؟

#### نقاط مهمة للامتحان

- SPAN محلي على السويتش نفسه، وRSPAN عبر VLAN خاصة `remote-span` على Trunks، وERSPAN عبر GRE فوق شبكة موجهة.
- المصدر منافذ أو VLANs بالاتجاه `rx` أو `tx` أو `both` (الافتراضي both)، والوجهة منفذ يفقد وظيفته العادية.
- RSPAN: على المصدر `destination remote vlan`، وعلى الوجهة `source remote vlan`.
- ERSPAN: `monitor session <n> type erspan-source` مع `erspan-id` و`ip address` و`origin ip address`، ويحتاج `no shutdown`.
- النسخ أقل أولوية من التمرير؛ زيادة المصادر على سعة الوجهة تسقط النسخ لا المرور الأصلي.

#### أسئلة مراجعة

1. المحلل في مركز بيانات تفصله عن الفرع شبكة WAN موجهة. أي نوع تستخدم؟
   <details><summary>الإجابة</summary>ERSPAN، لأنه يغلّف النسخ في GRE فتعبر الشبكة الموجهة؛ SPAN وRSPAN يحتاجان إلى السويتش نفسه أو نطاق الطبقة الثانية نفسه.</details>
2. جلسة RSPAN مضبوطة على السويتشين، لكن الأداة لا تستقبل شيئاً. ما أول ما تفحصه؟
   <details><summary>الإجابة</summary>أن RSPAN VLAN معرّفة بـ `remote-span` على السويتشين وكل سويتش وسيط، وأنها مسموحة وفعالة على كل Trunk في الطريق.</details>
3. نسخت أربعة منافذ 1 Gbps بالاتجاهين إلى منفذ وجهة 1 Gbps. ما الخطر؟
   <details><summary>الإجابة</summary>قد يصل مجموع النسخ إلى 8 Gbps، فيُسقط السويتش النسخ الزائدة؛ فتبدو الالتقاطات ناقصة رغم سلامة المرور الأصلي.</details>
4. لماذا لا يجوز جعل الواجهة التي يخرج منها مرور ERSPAN مصدراً للجلسة نفسها؟
   <details><summary>الإجابة</summary>لأن حزم ERSPAN الخارجة ستُنسخ بدورها وتُغلف وتُرسل مجدداً، فتتكون حلقة تضخم المرور.</details>
5. ما وظيفة `erspan-id`؟
   <details><summary>الإجابة</summary>تمييز الجلسة في ترويسة ERSPAN، فيستطيع المستقبل أو جلسة `erspan-destination` فصل التدفقات المنسوخة من عدة مصادر.</details>

#### اللابات وبنك الأسئلة

- [لاب ENCOR 20-01: ضمان الشبكة — IP SLA وFlexible NetFlow وSPAN/ERSPAN وSNMPv3 والقياس عن بعد](../../../ccnp-enterprise/encor/20-network-assurance/labs/encor-lab-20-01-assurance-netflow-sla-telemetry/README.md) — المستوى المتقدم (المهمة 6).
- لا يوجد بعد بنك أسئلة مخصص لهذا الموضوع في `questions/encor-350-401-v1.2/`، ولا لاب RSPAN مستقل؛ راجع إعداده هنا وفي الوحدة.
- [وحدة ENCOR 20: ضمان الشبكة](../../../ccnp-enterprise/encor/20-network-assurance/README.md) للشرح الكامل بالإنجليزية.
- ذو صلة: [الـ Trunk والقائمة المسموح بها](03-infrastructure.md#topic-3.1.a) لنقل RSPAN VLAN، و[Flexible NetFlow](#topic-4.2).
