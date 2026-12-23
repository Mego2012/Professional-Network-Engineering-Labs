## الفصل 4 — ضمان الشبكة (Network Assurance)

**ضمان الشبكة (Network Assurance)** هو أن تعرف حالة شبكتك قبل أن يخبرك المستخدمون بها، وأن تملك الأدوات التي تثبت أين المشكلة عندما تقع. يغطي هذا الفصل المجال الرسمي 4.0 (10% من الامتحان) بموضوعاته الستة: أدوات التشخيص الكلاسيكية (ping وtraceroute وdebug الشرطي وSNMP وSyslog)، وجمع بيانات التدفقات بـ Flexible NetFlow، ونسخ المرور للتحليل بـ SPAN وRSPAN وERSPAN، والقياس النشط بـ IP SLA، ومنصة Cisco Catalyst Center بسير عملها التقليدي والمعتمد على الذكاء الاصطناعي، وأخيراً الإدارة المبنية على النماذج بـ NETCONF وRESTCONF.

تعتمد الأمثلة على مخطط Lab الوحدة 20: فرع يقوده الـ Router R1 (Catalyst 8000V بنظام IOS XE) متصلاً بمزودين عبر `203.0.113.0/30` (الأساسي على `Gi1`) و`198.51.100.0/30` (الاحتياطي على `Gi2`)، وشبكة المستخدمين `10.0.10.0/24` على `Gi3.10`، وشبكة الإدارة `10.0.99.0/24` على `Gi3.99`، وServer تجميع `10.0.99.50` يستقبل Syslog وSNMP وNetFlow ونسخ ERSPAN، والـ Switch SW1 خلفه. المخرجات تمثيلية ما لم يُذكر غير ذلك.

<a id="topic-4.1"></a>
### 4.1 — تشخيص مشكلات الشبكة بـ debug الشرطي وtraceroute وping وSNMP وSyslog (Diagnose network problems using such as debugs, conditional debugs, traceroute, ping, SNMP, and syslog)

#### الشرح

الفعل هنا **التشخيص (Diagnose)**: لا يكفي أن تعرف الأداة، بل أن تختار الأداة المناسبة لكل مرحلة وتفسر نتيجتها. والأدوات في نص الموضوع تنقسم إلى ثلاث فئات: أدوات **اختبار نشط** (ping وtraceroute)، وأدوات **رؤية داخل الجهاز** (debug والـ debug الشرطي)، وأدوات **مراقبة مركزية** (SNMP وSyslog).

**منهجية قبل الأدوات:** الأسلوب المنظم يوفر الوقت: (1) حدد المشكلة بدقة (من؟ ماذا؟ منذ متى؟ ماذا تغير؟)، (2) اجمع المعلومات، (3) ضع فرضية، (4) اختبرها، (5) طبّق الحل ووثّقه. وطرق التقسيم الشائعة: **من الأسفل إلى الأعلى (Bottom-up)** في طبقات OSI، أو **من الأعلى إلى الأسفل (Top-down)**، أو **فرّق تسد (Divide and conquer)** بالبدء من طبقة الشبكة بـ ping، أو **اتباع المسار (Follow the path)** Hop بعد Hop، أو **مقارنة الإعدادات** بجهاز سليم.

**1. ping:** يرسل ICMP Echo Request وينتظر Echo Reply. الصيغة الموسعة في IOS تتيح تحديد **المصدر** (`source`) — وهو الأهم، لأن ping من الـ Router يخرج افتراضياً بعنوان Interface الخروج، فقد ينجح بينما يفشل المستخدم الذي مسار عودته مختلف — و**الحجم** (`size`) و**منع التجزئة** (`df-bit`) لاكتشاف مشكلات MTU، و**التكرار** (`repeat`) و**الـ Timeout** (`timeout`). رموز النتائج في IOS:

| الرمز | المعنى |
|---|---|
| `!` | وصل رد |
| `.` | انتهت الـ Timeout دون رد |
| `U` | وصلت رسالة Destination Unreachable |
| `Q` | Source quench |
| `M` | تعذّر الإرسال لأن الـ Packet تحتاج إلى تجزئة وعليها DF |
| `?` | نوع Packet غير معروف |
| `&` | انتهى عمر الـ Packet (TTL) |

`.!!!!` في أول ping طبيعي غالباً: الـ Packet الأولى ضاعت أثناء حل ARP.

**2. traceroute:** يكشف الـ Hops على المسار بإرسال مسابرات بـ **TTL** متزايد (1 ثم 2 ثم 3...)، فيرد كل Router تنتهي عنده المسابرة برسالة ICMP Time Exceeded، والوجهة الأخيرة ترد بـ Port Unreachable. في IOS وLinux تُرسل المسابرات **UDP إلى Ports عالية** (تبدأ في IOS من 33434)، بينما `tracert` في Windows يستخدم **ICMP Echo**. ثلاث مسابرات لكل Hop افتراضياً. النجمة `*` تعني عدم الرد (قد يكون Router يحد معدل ICMP ولا يعني بالضرورة عطلاً)، و`!H` أو `!N` أو `!P` تعني عدم وصول للـ Host أو الشبكة أو البروتوكول، و`!A` يعني المنع الإداري (ACL). ويتيح الإصدار الموسع في IOS اختيار المصدر وأقل وأعلى TTL.

**3. debug:** يعرض أحداثاً داخلية لحظة وقوعها. لكنه **يستهلك المعالج** لأن المخرجات تمر بمستوى العمليات، وdebug عام على Router إنتاجي مزدحم (مثل `debug ip packet` دون قيد) قد يوقفه. قواعد الاستخدام الآمن:
- أرسل المخرجات إلى **الـ Buffer** لا إلى الـ Controller: `logging buffered <size> debugging` مع `no logging console` أو رفع مستواه، ثم اقرأها بـ `show logging`. وفي SSH Session يلزم `terminal monitor` لرؤية الرسائل.
- اعرف ما هو مفعّل: `show debugging`. وأوقف كل شيء: `undebug all` (أو `no debug all`).
- ضع طوابع زمنية بالميلي ثانية: `service timestamps debug datetime msec`.

**4. الـ debug الشرطي (Conditional debug):** يقيد المخرجات بشرط، فيصبح استخدام debug آمناً على جهاز إنتاجي:
- `debug condition interface <if>`: يعرض أحداث الـ Interface المحددة فقط لأنواع debug التي تدعم الشروط.
- `debug condition ip <address>` و`debug condition username <name>` وغيرها حسب الميزة.
- `debug ip packet <ACL> [detail]`: مقيد بـ ACL تحدد المصدر والوجهة. تذكر أن هذا الأمر يرى الـ Packets **التي تُعالج بالمعالج** فقط، لا الـ Packets الممررة بـ CEF.
- **في IOS XE** على Routers الحافة (مثل Catalyst 8000) توجد أدوات المنصة: `debug platform condition ipv4 <prefix> both` (أو مع `access-list <ACL>`، وتطلب بعض الإصدارات تحديد الـ Interface: `debug platform condition interface <if> ipv4 ...`) ثم `debug platform condition start`، مع **متتبع الـ Packets (Packet Trace)** `debug platform packet-trace packet <n>` (عدد الـ Packets قوة للعدد 2 مثل 64)، ثم `show platform packet-trace summary` الذي يعرض لكل Packet مُطابِقة الـ Interface الداخلة والخارجة والقرار (`FWD` أو `DROP` مع السبب). هذه أداة قوية لأنها ترى مسار الـ Packet في طبقة الـ Forwarding نفسها، وتختلف التفاصيل بحسب المنصة.

**5. SNMP (Simple Network Management Protocol):** نموذج **مدير (Manager/NMS)** و**Agent** على الجهاز. البيانات منظمة في **MIB**، وكل متغير له **معرّف كائن (OID)** هرمي، مثل عدادات الـ Interfaces في IF-MIB. العمليات: **Get** و**GetNext** و**GetBulk** (من v2c) للقراءة، و**Set** للكتابة، و**Trap** (إشعار بلا تأكيد) و**Inform** (إشعار بتأكيد، من v2c). الـ Ports: **UDP 161** للاستعلامات إلى الـ Agent، و**UDP 162** للإشعارات إلى المدير.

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

تحديد مستوى لوجهة يرسل **ذلك المستوى وكل ما هو أخطر منه**. الوجهات: الـ Controller (`logging console`)، وSessions الطرفية (`logging monitor` مع `terminal monitor`)، والـ Buffer (`logging buffered`)، وServer Syslog (`logging host` مع `logging trap <level>`، والمستوى الافتراضي للـ Server Informational). النقل التقليدي **UDP 514**، و**المنشأة (Facility)** الافتراضية للرسائل المرسلة إلى الـ Server في IOS هي `local7`. وأدوات مفيدة: `logging source-interface Loopback0`، و`service sequence-numbers`، والطوابع الزمنية المعتمدة على NTP (الموضوع 3.3.a) حتى يمكن ربط الأحداث بين الأجهزة.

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

**ping موسع لاكتشاف مشكلة MTU** عبر Tunnel نحو موقع آخر:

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

`M` تعني أن Hop ما على المسار MTU فيها أقل من 1500، فيجب ضبط `ip mtu` و`ip tcp adjust-mss` على الـ Tunnel.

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
0     Gi3.10            Gi1               FWD
1     Gi1               Gi3.10            DROP   (Ipv4Acl)
R1# debug platform condition stop
R1# clear platform condition all
```

(مخرجات تمثيلية؛ يظهر سبب الإسقاط مع رمز رقمي يختلف بحسب الإصدار.) الـ Packet الذاهبة مُررت، والعائدة أُسقطت بـ ACL داخلة على `Gi1`؛ صار السبب واضحاً دون أي خطر على المعالج.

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

الرسالة الأولى بخطورة 3 (Error) والثانية بخطورة 5 (Notification)، وكلتاهما تصلان إلى الـ Server لأن `logging trap notifications` يرسل المستوى 5 وما دونه رقماً.

#### الأخطاء الشائعة

- **ping من الـ Router دون تحديد المصدر** ثم استنتاج أن المسار سليم للمستخدمين.
- **تفسير `*` في traceroute على أنه عطل** بينما الـ Router فقط لا يرد على المسابرات.
- **تشغيل debug عام مع `logging console`** على جهاز مزدحم، فيتجمد الجهاز.
- **نسيان `undebug all`** أو ترك الشروط بعد الانتهاء.
- **الظن أن `debug ip packet` يرى كل المرور**؛ يرى ما يصل إلى المعالج فقط.
- **عكس معنى مستوى Syslog**: `logging trap warnings` يرسل 0–4 لا 4–7.
- **SNMP v2c بسلسلة `public`** دون ACL، أو v3 بمستوى noAuthNoPriv.
- **غياب NTP**، فتظهر الطوابع الزمنية في السجلات المركزية متضاربة.

#### استكشاف الأعطال

1. `show logging`: حالة كل وجهة ومستواها وعدد الرسائل المرسلة والساقطة إلى الـ Server.
2. `show debugging` و`show debug condition`: ما المفعّل وما الشروط.
3. `show snmp`، و`show snmp user`، و`show snmp group`، و`show snmp host`: الإحصاءات والمستخدمون والوجهات؛ عدادات الأخطاء في `show snmp` (مثل «Unknown community name» في v2c) تكشف خطأ الاعتماد، وفي v3 تكشف عدادات USM (مستخدم غير معروف أو بصمة مصادقة خاطئة، أي usmStatsUnknownUserNames وusmStatsWrongDigests) خطأ اسم المستخدم أو كلمة المصادقة.
4. من المجمّع: هل يصل UDP 161 من المدير إلى الجهاز، وUDP 162/514 من الجهاز إلى المجمّع؟ وهل عنوان المصدر هو المسموح به؟
5. `show processes cpu sorted` قبل أي debug ثقيل وأثناءه.
6. لـ ping وtraceroute: كرر من الـ Host ومن الـ Router وبالمصدر نفسه، وفي الاتجاهين، لاكتشاف مسار العودة غير المتماثل.

#### نقاط مهمة للامتحان

- رموز ping في IOS: `!` نجاح، `.` Timeout، `U` غير قابل للوصول، `M` يحتاج تجزئة مع DF.
- traceroute في IOS بـ UDP وTTL متزايد، وWindows `tracert` بـ ICMP؛ `!A` منع إداري.
- الـ debug الشرطي (`debug condition` وACL مع `debug ip packet` و`debug platform condition` مع packet-trace) يقيد المخرجات ويحمي المعالج.
- SNMP: UDP 161 للاستعلام و162 للإشعارات؛ v3 authPriv هو المطلوب، وInform مؤكد بعكس Trap.
- Syslog: 0 Emergency حتى 7 Debugging، والمستوى يشمل الأخطر منه، والـ Server افتراضياً Informational وUDP 514.
- صيغة الرسالة `%FACILITY-SEVERITY-MNEMONIC`، والرقم في الوسط هو الخطورة.

#### أسئلة مراجعة

1. ping من R1 إلى Server بعيد ينجح، لكن المستخدمين في `10.0.10.0/24` لا يصلون. ما الاختبار التالي؟
   <details><summary>الإجابة</summary>`ping` بالمصدر `Gi3.10` (أو عنوان من شبكة المستخدمين)، لأن ping العادي يخرج بعنوان Interface الخروج، وقد يكون مسار العودة إلى `10.0.10.0/24` مفقوداً أو مفلتراً.</details>
2. ضُبط `logging trap errors`. هل تصل رسالة `%LINEPROTO-5-UPDOWN` إلى Server Syslog؟
   <details><summary>الإجابة</summary>لا؛ errors هو المستوى 3، فيُرسل 0–3 فقط، والرسالة بخطورة 5.</details>
3. لماذا يُعد `debug ip packet` دون ACL خطراً، ولماذا قد لا يعرض المرور العابر أصلاً؟
   <details><summary>الإجابة</summary>لأنه يعرض كل Packet تعالجها وحدة المعالجة فيرهقها على جهاز مزدحم؛ ولأن المرور المحوَّل بـ CEF لا يمر بالمعالج فلا يظهر فيه.</details>
4. ما الفرق بين SNMP Trap وInform؟
   <details><summary>الإجابة</summary>Trap إشعار بلا تأكيد قد يضيع، وInform يطلب من المدير تأكيد الاستلام ويُعاد إرساله إن لم يصل التأكيد.</details>
5. في traceroute ظهرت الـ Hop الثالثة `* * *` ثم أكملت الـ Hops الرابعة والخامسة حتى الوجهة. هل الـ Hop الثالثة معطلة؟
   <details><summary>الإجابة</summary>لا؛ المرور يعبرها بدليل وصول الـ Hops التالية، لكنها لا ترد برسائل Time Exceeded (حد معدل ICMP أو Policy).</details>
6. أي مستوى SNMPv3 يوفر المصادقة والتشفير معاً، وما الأمر الذي يضبطه على مستوى المجموعة؟
   <details><summary>الإجابة</summary>authPriv، ويُضبط بالكلمة `priv` في `snmp-server group <name> v3 priv`.</details>

#### اللابات وبنك الأسئلة

- [Lab ENCOR 20-01: ضمان الشبكة — IP SLA وFlexible NetFlow وSPAN/ERSPAN وSNMPv3 والقياس عن بعد](../../../ccnp-enterprise/encor/20-network-assurance/labs/encor-lab-20-01-assurance-netflow-sla-telemetry/README.md) — المستوى المتقدم.
- [Lab CCNA 15-04: استطلاع SNMP والإشعارات](../../../ccna/15-device-management/labs/ccna-lab-15-04-snmp-polling-traps-informs/README.md) و[Lab CCNA 16-02: عزل الأعطال طبقة بطبقة](../../../ccna/16-network-troubleshooting/labs/ccna-lab-16-02-layered-fault-isolation/README.md) — تدريب تأسيسي.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/encor-350-401-v1.2/4.1.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).
- [وحدة ENCOR 20: ضمان الشبكة](../../../ccnp-enterprise/encor/20-network-assurance/README.md) للشرح الكامل بالإنجليزية.
- مراجعة CCNA: [وظيفة SNMP](../ccna-200-301-v1.1/04-ip-services.md#topic-4.4) و[مستويات Syslog](../ccna-200-301-v1.1/04-ip-services.md#topic-4.5).

<a id="topic-4.2"></a>
### 4.2 — إعداد Flexible NetFlow والتحقق منه (Configure and verify Flexible NetFlow)

#### الشرح

SNMP يخبرك أن الـ Link ممتلئ بنسبة 95%، لكنه لا يخبرك **من** يملؤه. هنا يأتي **NetFlow**: تقنية تجمع على الـ Router أو الـ Switch ملخصاً لكل **تدفق (Flow)** يمر به، وتصدّر هذه الملخصات إلى **مجمّع (Collector)** يحللها ويعرض أكثر المستخدمين استهلاكاً، والتطبيقات، والاتجاهات عبر الزمن. الاستخدامات: تخطيط السعة، وكشف الشذوذ الأمني (مسح Ports أو تسرب بيانات أو هجوم حجب خدمة)، والتحقق من تطبيق Policies QoS، وتحميل الـ Cost على الأقسام.

**ما التدفق؟** مجموعة Packets تشترك في قيم **حقول مفتاحية (Key fields)**. في NetFlow التقليدي الحقول ثابتة وسبعة: عنوان المصدر، وعنوان الوجهة، وPort المصدر، وPort الوجهة، والبروتوكول، وقيمة ToS، والـ Interface الداخلة. أي Packet تختلف في حقل منها تبدأ تدفقاً جديداً. وتُجمع مع كل تدفق **حقول غير مفتاحية (Non-key fields)** تُسجل ولا تميز التدفقات: عدد البايتات والـ Packets، وطابع أول Packet وآخر Packet، وInterface الخروج، وأعلام TCP، والـ Next Hop.

**إصدارات التصدير:**

| الإصدار | الخصائص |
|---|---|
| v5 | صيغة ثابتة لـ IPv4 فقط، شائعة قديماً |
| v9 | مبني على **الـ Templates** (RFC 3954)، يدعم IPv6 وMPLS وحقولاً اختيارية |
| IPFIX | المعيار المفتوح للـ IETF (RFC 7011) المشتق من v9، ويُسمى أحياناً «v10» |

**Flexible NetFlow (FNF)** هو الـ Frame الحالي في IOS XE، و«مرن» لأنك أنت تختار الحقول المفتاحية وغير المفتاحية، فيمكن بناء سجل لأغراض أمنية وآخر لتخطيط السعة على الـ Interface نفسها. يتكون من أربعة كائنات مستقلة يُعاد استخدامها:

1. **سجل التدفق (Flow record):** يعرّف التدفق. أوامر `match` تحدد **الحقول المفتاحية**، وأوامر `collect` تحدد **غير المفتاحية**. وتوجد سجلات جاهزة مثل `netflow ipv4 original-input` تحاكي NetFlow التقليدي.
2. **مُصدِّر التدفق (Flow exporter):** إلى أين تُرسل البيانات وكيف: `destination` (عنوان المجمّع)، و`source` (يُفضل Loopback)، و`transport udp <port>` (الـ Port الشائع 2055، و4739 هو الـ Port القياسي لـ IPFIX)، و`export-protocol` (`netflow-v9` أو `ipfix`)، وTimeout إعادة إرسال الـ Templates `template data timeout`.
3. **مراقب التدفق (Flow monitor):** يربط سجلاً بمُصدِّر واحد أو أكثر، ويملك **ذاكرة التخزين (Cache)** ومؤقتاتها: **الـ Active timeout** تصدّر التدفقات الطويلة دورياً وهي تعمل (الافتراضي 1800 ثانية)، و**Timeout الخمول (Inactive timeout)** تصدّر التدفق وتحذفه بعد توقفه (الافتراضي 15 ثانية)، إضافة إلى انتهاء TCP بـ FIN أو RST. تقليل الـ Timeout النشطة إلى 60 ثانية يعطي رسوماً أدق للتدفقات الطويلة.
4. **مُعايِن العينات (Sampler) — اختياري:** يفحص Packet من كل N Packet على الـ Links عالية السرعة لتخفيف الحمل، على حساب الدقة.

ثم يُطبق المراقب على الـ Interface واتجاهها: `ip flow monitor <name> input` أو `output` (و`ipv6 flow monitor` لـ IPv6). والأفضل عادة المراقبة **الداخلة** على كل الـ Interfaces بدل الداخلة والخارجة معاً، كي لا يُحسب التدفق مرتين.

**حدود يجب فهمها:** NetFlow يصف **من تكلم مع من، ومتى، وبكم**؛ لا يحمل الـ Payload ولا محتوى الـ Packets (لذلك يُكمل بـ SPAN في الموضوع 4.3). ويستهلك ذاكرة ومعالجاً على الجهاز بحسب عدد التدفقات، وعلى Switches Catalyst يُنفذ في الـ Hardware بحدود تختلف حسب الطراز. وفي IOS XE يمكن إضافة حقول تعريف التطبيقات بـ NBAR (`match application name`) ضمن حلول **AVC**، وتستهلك Catalyst Center وSD-WAN Manager بيانات التدفقات نفسها في لوحاتها.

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
192.0.2.2        10.0.10.10                 443          52044        6  Gi1          912004112     611234
10.0.10.10       192.0.2.2                    0           2048        1  Gi3.10             840         10

R1# show flow exporter FE-COL statistics
Flow Exporter FE-COL:
  Packet send statistics (last cleared 00:12:40 ago):
    Successfully sent:         412                   (538212 bytes)
```

القراءة: السطر الثاني هو التدفق العائد من الـ Server إلى المستخدم، وحجمه نحو 912 مليون بايت، أي أن `10.0.10.10` ينزّل ملفاً كبيراً. وفي سطر ICMP يظهر Port الوجهة `2048`، وهو ترميز نوع ICMP ورمزه في حقل الـ Port (النوع 8 × 256 + الرمز 0 = 2048 لـ Echo Request). وعداد `Successfully sent` المتزايد يثبت أن التصدير يعمل.

#### الأخطاء الشائعة

- **إنشاء السجل والمُصدِّر والمراقب ثم نسيان تطبيق المراقب على الـ Interface.**
- **تعديل سجل مستخدم في مراقب مطبق**؛ يرفض IOS التعديل غالباً حتى يُزال المراقب من الـ Interfaces.
- **المراقبة الداخلة والخارجة على كل الـ Interfaces**، فيتضاعف المرور في التقارير.
- **المجمّع ينتظر IPFIX على 4739 والمُصدِّر يرسل v9 على 2055**، أو Firewall يمنع UDP.
- **مصدر التصدير عنوان Interface متغير** لا يعرفه المجمّع، فيُنسب المرور إلى جهاز مجهول.
- **ترك الـ Timeout النشطة على 1800 ثانية** ثم الاستغراب من «Hops» في الرسوم كل نصف ساعة.
- **الظن أن NetFlow يلتقط الـ Payload.**

#### استكشاف الأعطال

1. `show flow interface <if>`: هل المراقب مطبق وبالاتجاه الصحيح؟
2. `show flow monitor <name> cache`: هل تمتلئ الذاكرة بالتدفقات؟ إن كانت فارغة فالمرور لا يمر بالـ Interface المراقبة أو الاتجاه خاطئ.
3. `show flow monitor <name> statistics`: التدفقات المضافة والمصدّرة وحالات امتلاء الذاكرة.
4. `show flow exporter <name> statistics` و`show flow exporter <name> templates`: هل تُرسل الـ Packets والـ Templates؟
5. `show flow record <name>` لمراجعة الحقول المفتاحية.
6. على المجمّع: التقاط `udp port 2055` للتأكد من الوصول، والتأكد من أن الـ Templates وصلت قبل البيانات (مع v9/IPFIX لا تُفك البيانات دون الـ Template).

#### نقاط مهمة للامتحان

- مكونات FNF: Flow record (match = مفتاحي، collect = غير مفتاحي)، وFlow exporter، وFlow monitor، وSampler اختياري.
- يُطبق بـ `ip flow monitor <name> input|output` على الـ Interface.
- v5 ثابت لـ IPv4، وv9 بالـ Templates، وIPFIX معيار IETF مبني على v9.
- الـ Timeout النشطة الافتراضية 1800 ثانية، وTimeout الخمول 15 ثانية.
- التحقق: `show flow monitor <name> cache` و`show flow exporter statistics` و`show flow interface`.
- NetFlow يصف بيانات التدفق الوصفية لا محتوى الـ Packets.

#### أسئلة مراجعة

1. ما الفرق بين `match ipv4 source address` و`collect ipv4 source address` في سجل التدفق؟
   <details><summary>الإجابة</summary>`match` يجعل العنوان حقلاً مفتاحياً، فكل عنوان مصدر مختلف يكوّن تدفقاً مستقلاً؛ `collect` يسجله فقط مع التدفق دون أن يميز به التدفقات.</details>
2. ذاكرة المراقب مليئة بالتدفقات، لكن المجمّع لا يعرض شيئاً. ما الذي تفحصه؟
   <details><summary>الإجابة</summary>`show flow exporter statistics` لعدد الـ Packets المرسلة، والـ Port والبروتوكول (v9 أم IPFIX) المتوقعين على المجمّع، والوصول عبر UDP، وعنوان المصدر، ووصول الـ Templates.</details>
3. لماذا يُفضل تطبيق المراقبة الداخلة على كل الـ Interfaces بدل الداخلة والخارجة؟
   <details><summary>الإجابة</summary>لأن كل تدفق عابر يدخل Interface ويخرج من أخرى؛ مراقبة الاتجاهين على الجميع تحسبه مرتين في التقارير.</details>
4. تدفق Backup يستمر ساعتين. متى يظهر على المجمّع لأول مرة بالإعدادات الافتراضية؟
   <details><summary>الإجابة</summary>بعد الـ Timeout النشطة الافتراضية (1800 ثانية = 30 دقيقة)، ثم كل 30 دقيقة، وأخيراً عند انتهائه؛ لذلك تُقلل الـ Timeout النشطة للحصول على رؤية أدق.</details>
5. لماذا يحتاج المجمّع إلى رسائل الـ Template في NetFlow v9؟
   <details><summary>الإجابة</summary>لأن سجلات البيانات لا تحمل أسماء الحقول ولا أطوالها؛ الـ Template يصف بنيتها، ودونه لا يستطيع المجمّع تفسيرها.</details>

#### اللابات وبنك الأسئلة

- [Lab ENCOR 20-01: ضمان الشبكة — IP SLA وFlexible NetFlow وSPAN/ERSPAN وSNMPv3 والقياس عن بعد](../../../ccnp-enterprise/encor/20-network-assurance/labs/encor-lab-20-01-assurance-netflow-sla-telemetry/README.md) — المستوى المتقدم (المهمة 5).
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/encor-350-401-v1.2/4.2.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).
- [وحدة ENCOR 20: ضمان الشبكة](../../../ccnp-enterprise/encor/20-network-assurance/README.md) للشرح الكامل بالإنجليزية.
- مكمّل: [SPAN/RSPAN/ERSPAN](#topic-4.3) لالتقاط الـ Payload نفسها.

<a id="topic-4.3"></a>
### 4.3 — إعداد SPAN وRSPAN وERSPAN (Configure SPAN/RSPAN/ERSPAN)

#### الشرح

عندما لا تكفي العدادات والسجلات وNetFlow، تحتاج إلى **الـ Packets نفسها**: لتحليلها في Wireshark، أو لتغذية نظام كشف التسلل (IDS)، أو أداة مراقبة أداء التطبيقات، أو جهاز تسجيل المكالمات. في شبكة مبنية بالـ Switches لا يرى المحلل المرور بين جهازين آخرين، لأن الـ Switch يرسل كل Frame إلى Port وجهته فقط. الحل هو **نسخ الـ Ports (Port mirroring)**، وفي Cisco ثلاثة أشكال تختلف في **مدى بعد** أداة التحليل عن مصدر المرور.

**المفاهيم المشتركة:**

- **الـ Session:** رقم يجمع المصادر والوجهة، ويُضبط بـ `monitor session <n>`. عدد الـ Sessions المسموح به يختلف حسب المنصة.
- **المصدر (Source):** Ports أو قنوات EtherChannel أو **شبكات VLAN** كاملة (VSPAN). ويُحدد الاتجاه: `rx` (الداخل)، أو `tx` (الخارج)، أو `both` (الافتراضي).
- **الوجهة (Destination):** الـ Port الذي تتصل به أداة التحليل. Port الوجهة **يفقد وظيفته العادية**: لا يشارك في STP، ولا يتعلم عناوين MAC، ولا يمرر المرور الداخل إليه افتراضياً (إلا مع خيار `ingress` حيث تدعمه المنصة). ولا يجوز أن يكون Port وجهة مصدراً في Session أخرى.
- **الخيارات:** `encapsulation replicate` لنسخ الـ Frames بـ Tags 802.1Q والبروتوكولات الأخرى كما هي، و`filter vlan` لتقييد المصادر من Trunk إلى شبكات معينة.

**قيود حاسمة:** النسخ عملية أقل أولوية من الـ Forwarding العادي؛ إذا كان مجموع مرور المصادر (مثلاً عدة Ports بالاتجاهين) أكبر من سعة Port الوجهة، **تُسقط النسخ** دون أي أثر على المرور الأصلي. والـ Frames التالفة (أخطاء CRC) لا تُنسخ عادة. ولهذا فإن البيئات التي تحتاج التقاطاً مضموناً بلا فقد تستخدم **أجهزة TAP** فيزيائية بدل SPAN.

**1. SPAN المحلي (Local SPAN):** المصدر والوجهة على **الـ Switch نفسه** (أو أعضاء المكدس نفسه). أبسط الأنواع.

**2. RSPAN (Remote SPAN):** المصدر على Switch والوجهة على Switch آخر في **الشبكة نفسها من الطبقة الثانية**. تُنقل النسخ عبر **شبكة VLAN خاصة بالنسخ (RSPAN VLAN)** تُنشأ بالأمر `remote-span` تحت VLAN، وتُحمل على الـ Trunks بين الـ Switches الاثنين. خصائصها: لا يُتعلم عليها MAC، ويُعطّل عليها التعلم لأن مرورها نسخ؛ ويجب أن تكون مسموحة على كل Trunk في الطريق؛ وتستهلك عرض نطاق تلك الـ Links. على Switch المصدر: الوجهة هي `remote vlan`؛ وعلى Switch الوجهة: المصدر هو `remote vlan` والوجهة Port الأداة.

**3. ERSPAN (Encapsulated Remote SPAN):** حين تكون أداة التحليل **خلف شبكة موجهة (Layer 3)**، كأن تكون في مركز البيانات والمصدر في فرع. يغلّف الجهاز النسخ في **GRE** مع ERSPAN Header تحمل **معرّف الـ Session (ERSPAN ID)**، ويرسلها كـ IP Packets عادية إلى عنوان الوجهة. في الطرف الآخر إما جهاز Cisco بـ Session `erspan-destination` يفك الـ Encapsulation ويخرج الـ Frames على Port، أو أداة مثل Wireshark تفهم ERSPAN مباشرة. على Routers IOS XE (مثل Catalyst 8000) وعلى Switches Catalyst 9000 تُضبط بـ Session من النوع `erspan-source`، بخيارات: `erspan-id` و`ip address` (الوجهة) و`origin ip address` (المصدر). وللاعتبار: الـ Packets المغلفة أكبر من الأصلية (GRE Headers وERSPAN وIP)، فقد تحتاج إلى MTU أكبر على المسار أو تتجزأ؛ ولا تجعل Interface يخرج منها مرور ERSPAN نفسه مصدراً للـ Session، وإلا نُسخت النسخ في Loop.

| المقارنة | SPAN | RSPAN | ERSPAN |
|---|---|---|---|
| موقع الأداة | الـ Switch نفسه | Switch آخر في نطاق L2 نفسه | أي مكان قابل للتوجيه |
| النقل | داخلي | RSPAN VLAN على Trunks | GRE فوق IP |
| أوامر خاصة | — | `remote-span` و`remote vlan` | `type erspan-source` و`erspan-id` |
| أثر على الشبكة | لا شيء خارج الـ Switch | عرض نطاق Trunks | عرض نطاق المسار الموجه وMTU |

**بدائل مكملة في IOS XE:** **الالتقاط المضمّن (Embedded Packet Capture, EPC)** بالأمر `monitor capture` يلتقط الـ Packages على الجهاز نفسه ويحفظها بصيغة pcap، وهو مفيد عندما لا تتوفر أداة متصلة.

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

**SPAN محلي على SW1:** نسخ مرور PC1 (`Gi0/1`) في الاتجاهين إلى Port المجمّع `Gi0/3`:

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

(مخرجات تمثيلية.) `Encapsulation: Native` تعني أن النسخ تخرج دون Tags، و`Ingress: Disabled` تعني أن الـ Port لا يقبل مرور الأداة.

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

**ERSPAN على R1:** نسخ مرور الـ Link الأساسي `Gi1` إلى المجمّع `10.0.99.50` (الموجود خلف `Gi3.99`):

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

لاحظ أن ERSPAN Sessions تُنشأ **معطلة**، فيلزم `no shutdown`. وعلى المجمّع يُلتقط المرور بمرشح `proto gre` فيظهر في Wireshark كـ ERSPAN Frames تحمل الـ Frame الأصلي. واخترنا `Gi1` لا `Gi3`، لأن النسخ تخرج عبر `Gi3` فلو كان مصدراً لنُسخت النسخ نفسها.

(مخرجات تمثيلية:)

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

- **توقع اتصال شبكي عادي على Port الوجهة** (مثلاً حاسوب المحلل يحاول تصفح الإنترنت منه).
- **مصادر كثيرة بالاتجاهين على Port وجهة بسعة واحدة**، فتُسقط النسخ ويُظن أن الـ Packets مفقودة في الشبكة.
- **نسيان `remote-span`** على الـ VLAN في أحد الـ Switches الاثنين، أو عدم السماح بها على Trunk وسيط.
- **نسيان `no shutdown`** في ERSPAN Session.
- **مصدر ERSPAN على الـ Interface التي تخرج منها النسخ.**
- **MTU غير كافٍ على مسار ERSPAN**، فتتجزأ النسخ أو تُسقط.
- **ترك SPAN Sessions قديمة بعد انتهاء التحليل**، فتستهلك موارد وقد تكشف بيانات حساسة.

#### استكشاف الأعطال

1. `show monitor session <n>` (و`detail`): المصادر والاتجاه والوجهة والحالة.
2. `show interfaces <dest> status`: Port الوجهة يظهر عادة بحالة `monitoring` أو ما يماثلها.
3. لـ RSPAN: `show vlan remote-span` على كل Switch، و`show interfaces trunk` للتأكد من مرور VLAN على كل Trunk.
4. لـ ERSPAN: `ping 10.0.99.50 source Loopback0` للتأكد من الوصول من عنوان المصدر، وفحص ACL على GRE (بروتوكول IP 47) في الطريق.
5. قارن عدادات مصدر الـ Session بعدد الـ Packets الملتقطة؛ فرق كبير يعني إسقاطاً بسبب السعة.
6. على الأداة: هل بطاقة الشبكة في الوضع المختلط (Promiscuous)؟ وهل مرشح الالتقاط صحيح؟

#### نقاط مهمة للامتحان

- SPAN محلي على الـ Switch نفسه، وRSPAN عبر VLAN خاصة `remote-span` على Trunks، وERSPAN عبر GRE فوق شبكة موجهة.
- المصدر Ports أو VLANs بالاتجاه `rx` أو `tx` أو `both` (الافتراضي both)، والوجهة Port يفقد وظيفته العادية.
- RSPAN: على المصدر `destination remote vlan`، وعلى الوجهة `source remote vlan`.
- ERSPAN: `monitor session <n> type erspan-source` مع `erspan-id` و`ip address` و`origin ip address`، ويحتاج `no shutdown`.
- النسخ أقل أولوية من الـ Forwarding؛ زيادة المصادر على سعة الوجهة تسقط النسخ لا المرور الأصلي.

#### أسئلة مراجعة

1. المحلل في مركز بيانات تفصله عن الفرع شبكة WAN موجهة. أي نوع تستخدم؟
   <details><summary>الإجابة</summary>ERSPAN، لأنه يغلّف النسخ في GRE فتعبر الشبكة الموجهة؛ SPAN وRSPAN يحتاجان إلى الـ Switch نفسه أو نطاق الطبقة الثانية نفسه.</details>
2. RSPAN Session مضبوطة على الـ Switches الاثنين، لكن الأداة لا تستقبل شيئاً. ما أول ما تفحصه؟
   <details><summary>الإجابة</summary>أن RSPAN VLAN معرّفة بـ `remote-span` على الـ Switches الاثنين وكل Switch وسيط، وأنها مسموحة وفعالة على كل Trunk في الطريق.</details>
3. نسخت أربعة Ports 1 Gbps بالاتجاهين إلى Port وجهة 1 Gbps. ما الخطر؟
   <details><summary>الإجابة</summary>قد يصل مجموع النسخ إلى 8 Gbps، فيُسقط الـ Switch النسخ الزائدة؛ فتبدو الالتقاطات ناقصة رغم سلامة المرور الأصلي.</details>
4. لماذا لا يجوز جعل الـ Interface التي يخرج منها مرور ERSPAN مصدراً للـ Session نفسها؟
   <details><summary>الإجابة</summary>لأن ERSPAN Packets الخارجة ستُنسخ بدورها وتُغلف وتُرسل مجدداً، فتتكون Loop تضخم المرور.</details>
5. ما وظيفة `erspan-id`؟
   <details><summary>الإجابة</summary>تمييز الـ Session في ERSPAN Header، فيستطيع المستقبل أو Session `erspan-destination` فصل التدفقات المنسوخة من عدة مصادر.</details>

#### اللابات وبنك الأسئلة

- [Lab ENCOR 20-01: ضمان الشبكة — IP SLA وFlexible NetFlow وSPAN/ERSPAN وSNMPv3 والقياس عن بعد](../../../ccnp-enterprise/encor/20-network-assurance/labs/encor-lab-20-01-assurance-netflow-sla-telemetry/README.md) — المستوى المتقدم (المهمة 6).
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/encor-350-401-v1.2/4.3.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html). راجع إعداده هنا وفي الوحدة.
- [وحدة ENCOR 20: ضمان الشبكة](../../../ccnp-enterprise/encor/20-network-assurance/README.md) للشرح الكامل بالإنجليزية.
- ذو صلة: [الـ Trunk والقائمة المسموح بها](03-infrastructure.md#topic-3.1.a) لنقل RSPAN VLAN، و[Flexible NetFlow](#topic-4.2).

<a id="topic-4.4"></a>
### 4.4 — إعداد IP SLA والتحقق منه (Configure and verify IPSLA)

#### الشرح

السيناريو الذي يبني عليه Lab الوحدة حقيقي ومتكرر: انقطع مزود الإنترنت الأساسي في شبكته الداخلية، لكن رابطه مع الفرع بقي `up/up`، فبقي الـ Default Route يشير إليه، وانقطع الفرع أربعين دقيقة دون أن ينتقل إلى المزود الاحتياطي. المشكلة أن الـ Router يحكم على المسار بحالة **الـ Interface**، لا بحالة **الوصول الفعلي**. الحل **IP SLA (IP Service Level Agreement)**.

**ما هو IP SLA؟** ميزة في IOS وIOS XE تولد **مرور اختبار نشطاً (Active probes)** بشكل دوري وتقيس نتائجه: هل وصل الرد؟ وكم استغرق؟ وما التذبذب والفقد؟ الفرق عن NetFlow وSNMP أنهما **سلبيان** يصفان المرور الموجود، بينما IP SLA **ينشئ** مروره الخاص فيقيس المسار حتى لو لم يكن عليه مستخدمون.

**أنواع العمليات (Operations) الشائعة:**

| النوع | ما يقيسه | يحتاج Responder؟ |
|---|---|---|
| `icmp-echo` | الوصول وزمن الذهاب والإياب (RTT) | لا |
| `udp-echo` | الوصول وRTT عبر UDP | يفضَّل |
| `udp-jitter` | RTT والتذبذب (Jitter) في الاتجاهين والفقد والترتيب، وتقدير جودة الصوت MOS عند تحديد `codec` | **نعم** |
| `tcp-connect` | زمن إقامة اتصال TCP بـ Port | لا (إلا لـ Ports غير مستمعة) |
| `http` و`dns` و`dhcp` | الـ Latency على مستوى التطبيق | لا |
| `path-echo` | RTT لكل Hop على المسار | لا |

**المستجيب (IP SLA Responder):** جهاز Cisco يُفعّل عليه `ip sla responder`. فائدته أنه يضيف طوابع زمنية عند الاستلام والإرسال، فيُطرح **زمن المعالجة داخل المستجيب** من القياس، ويصبح حساب التذبذب في كل اتجاه ممكناً. يتفاوض المرسل معه أولاً برسالة تحكم على **UDP الـ Port 1967**، ثم يفتح المستجيب الـ Port المطلوب مؤقتاً للاختبار. والقياس الأحادي الاتجاه الدقيق يحتاج أيضاً إلى تزامن الساعات بـ NTP.

**مكونات الإعداد:**

1. **تعريف العملية:** `ip sla <id>` ثم نوعها وهدفها ومصدرها، مع معاملات أهمها:
   - `frequency <sec>`: فاصل التكرار، الافتراضي **60 ثانية**.
   - `timeout <ms>`: مدة انتظار الرد قبل اعتبار المحاولة فاشلة (الافتراضي 5000 مللي ثانية).
   - `threshold <ms>`: حد RTT الذي يُعد تجاوزه «تجاوزاً للعتبة» (الافتراضي 5000)، ويجب أن يكون ≤ `timeout`.
   - `tos <value>` لتمييز المرور كما يُميَّز المرور الحقيقي؛ القيمة هي بايت ToS كاملاً، فـ DSCP EF (46) = 46 × 4 = **ToS 184** لاختبار مسار الصوت.
2. **الجدولة:** العملية لا تعمل حتى تُجدول: `ip sla schedule <id> life forever start-time now`. وبعد الجدولة يرفض IOS تعديل العملية الجارية؛ يلزم حذفها (`no ip sla <id>`) ثم إعادة تعريفها وجدولتها.
3. **التتبع (Object tracking):** `track <n> ip sla <id> reachability` (Up إذا نجحت المحاولة، وDown عند الفشل أو الـ Timeout) أو `state` (يعتبر تجاوز العتبة فشلاً أيضاً). ومع `delay down <s> up <s>` يُمنع **التأرجح (Flapping)** بانتظار استقرار الحالة قبل تغييرها.
4. **الاستهلاك:** الكائن المتتبع يُربط بما يغير السلوك: **Static Route** (`ip route ... track <n>`)، أو **PBR** (الموضوع 3.2.d)، أو **HSRP/VRRP** (الموضوع 3.3.c)، أو EEM Scripts.
5. **الإشعار:** `ip sla reaction-configuration` لإرسال SNMP trap عند حدث (انتهاء Timeout، تجاوز عتبة)، مع `ip sla logging traps`.

**قاعدة تصميم مهمة — تثبيت مسار هدف القياس:** إذا كان هدف `icmp-echo` يُوصل إليه عبر الـ Default Route نفسه، فعندما يسقط المسار الأساسي ينتقل الـ Default Route إلى المزود الاحتياطي، فيبدأ الاختبار بالنجاح **عبر الاحتياطي**، فيعود المسار الأساسي، فيفشل من جديد... Loop تأرجح. لذلك يُثبت Host Route `/32` لهدف القياس عبر المزود الأساسي، ويُحدد مصدر العملية بـ Interface المزود الأساسي.

```mermaid
flowchart LR
    SLA["ip sla 10<br/>icmp-echo 192.0.2.1<br/>من Gi1 كل 10 ثوانٍ"] --> TR["track 10<br/>reachability<br/>delay down 10 up 30"]
    TR -- "Up" --> P["0.0.0.0/0 عبر ISP1 203.0.113.2<br/>AD 1 مع track 10"]
    TR -- "Down" --> W["يُسحب المسار الأساسي"]
    W --> F["المسار العائم 0.0.0.0/0 عبر ISP2<br/>AD 250"]
    PIN["مسار مضيف ثابت 192.0.2.1/32 عبر ISP1<br/>يمنع التأرجح"] -.-> SLA
```

#### مثال عملي

إعداد R1: اختبار الوصول إلى `192.0.2.1` (عنوان بعيد داخل شبكة ISP1) لتحويل الـ Default Route، واختبار جودة الصوت بـ `udp-jitter` نحو موجّه ISP1 الذي يعمل مستجيباً.

```text
ISP1(config)# ip sla responder

R1(config)# ip sla 10
R1(config-ip-sla)# icmp-echo 192.0.2.1 source-interface GigabitEthernet1
R1(config-ip-sla-echo)# threshold 500
R1(config-ip-sla-echo)# timeout 1000
R1(config-ip-sla-echo)# frequency 10
R1(config)# ip sla schedule 10 life forever start-time now
R1(config)# ip sla 20
R1(config-ip-sla)# udp-jitter 203.0.113.2 16384 codec g711alaw
R1(config-ip-sla-jitter)# tos 184
R1(config-ip-sla-jitter)# frequency 60
R1(config)# ip sla schedule 20 life forever start-time now
R1(config)# track 10 ip sla 10 reachability
R1(config-track)# delay down 10 up 30
R1(config)# ip route 0.0.0.0 0.0.0.0 203.0.113.2 name ISP1-PRIMARY track 10
R1(config)# ip route 0.0.0.0 0.0.0.0 198.51.100.2 250 name ISP2-FLOATING
R1(config)# ip route 192.0.2.1 255.255.255.255 203.0.113.2 name PIN-SLA-PROBE
R1(config)# ip sla reaction-configuration 10 react timeout threshold-type immediate action-type trapOnly
R1(config)# ip sla logging traps
```

التحقق (مخرجات تمثيلية):

```text
R1# show ip sla statistics 10
IPSLAs Latest Operation Statistics

IPSLA operation id: 10
        Latest RTT: 12 milliseconds
Latest operation start time: 10:31:20 AST Wed Dec 16 2026
Latest operation return code: OK
Number of successes: 361
Number of failures: 0
Operation time to live: Forever

R1# show track 10
Track 10
  IP SLA 10 reachability
  Reachability is Up
    3 changes, last change 00:42:11
  Delay up 30 secs, down 10 secs
  Latest operation return code: OK
  Latest RTT (millisecs) 12
  Tracked by:
    Static IP Routing 0

R1# show ip route static | include 0.0.0.0
S*    0.0.0.0/0 [1/0] via 203.0.113.2
```

محاكاة العطل: يوقف ISP1 الوصول إلى `192.0.2.1` من داخل شبكته مع بقاء الـ Link سليماً. بعد فشل المحاولة وانقضاء 10 ثوانٍ (`delay down`):

```text
%TRACK-6-STATE: 10 ip sla 10 reachability Up -> Down
R1# show ip route static | include 0.0.0.0
S*    0.0.0.0/0 [250/0] via 198.51.100.2
```

انتقل المرور إلى ISP2 رغم أن `Gi1` ما زالت `up/up`. وعند العودة ينتظر R1 ثلاثين ثانية من النجاح المتواصل قبل إعادة المسار الأساسي. ونتائج عملية الصوت تُقرأ بـ `show ip sla statistics 20 details`، وفيها التذبذب في كل اتجاه والفقد وتقدير MOS.

#### الأخطاء الشائعة

- **نسيان `ip sla schedule`**، فتبقى العملية معرّفة ولا تعمل، والتتبع لا يتغير.
- **عدم تثبيت مسار هدف القياس عبر المسار الأساسي**، فيتأرجح التحويل.
- **عدم تحديد `source-interface`/`source-ip`**، فيخرج الاختبار من Interface غير المقصودة.
- **`threshold` أكبر من `timeout`**.
- **`udp-jitter` دون `ip sla responder` على الطرف البعيد**، فتفشل العملية.
- **اختيار هدف قريب جداً** (عنوان Interface المزود المباشرة)، فلا يكشف انقطاع شبكة المزود الداخلية.
- **تكرار مرتفع جداً على عشرات العمليات**، فيزيد الحمل على المعالج والـ Link.

#### استكشاف الأعطال

1. `show ip sla configuration <id>`: النوع والهدف والمصدر والـ Timers والجدولة.
2. `show ip sla statistics <id>`: `Latest operation return code` (`OK` أو `Timeout` أو `No connection`...) وعدد النجاحات والفشل.
3. `show ip sla summary` لعرض كل العمليات وحالتها في سطر لكل منها.
4. `show track <n>`: الحالة وعدد التغييرات وما يستخدم الكائن؛ كثرة التغييرات تعني تأرجحاً.
5. `show ip route` للتأكد من تثبيت أو سحب المسار المتتبع، و`show ip static route` لحالة الـ Static Routes.
6. لـ `udp-jitter`: على المستجيب `show ip sla responder`، وتحقق من عدم حجب UDP 1967 والـ Port المستخدم.
7. `debug ip sla trace` أو `debug ip sla error` في Lab.

#### نقاط مهمة للامتحان

- IP SLA يولد مرور اختبار نشطاً؛ أنواعه: icmp-echo وudp-jitter وudp-echo وtcp-connect وhttp وdns وdhcp وpath-echo.
- `udp-jitter` يقيس التذبذب والفقد وMOS ويحتاج `ip sla responder` (التحكم على UDP 1967).
- لا تعمل العملية دون `ip sla schedule`، والتكرار الافتراضي 60 ثانية.
- `track <n> ip sla <id> reachability` أو `state`، ومع `delay` لمنع التأرجح.
- الاستخدام النموذجي: `ip route ... track <n>` مع Floating Static Route بـ Administrative Distance أعلى.
- ثبّت مساراً `/32` لهدف القياس عبر المزود الأساسي.

#### أسئلة مراجعة

1. ضبطت `ip sla 5` و`track 5 ip sla 5 reachability`، لكن الكائن يبقى بحالة Down ولا تظهر أي إحصاءات. ما السبب الأرجح؟
   <details><summary>الإجابة</summary>العملية غير مجدولة؛ يجب `ip sla schedule 5 life forever start-time now`.</details>
2. ما الفرق بين التتبع بـ `reachability` والتتبع بـ `state`؟
   <details><summary>الإجابة</summary>`reachability` يعتبر الكائن Up ما دام الرد يصل (حتى لو تجاوز العتبة)؛ `state` يعتبره Down أيضاً عند تجاوز العتبة، فيستخدم الأداء لا الوصول فقط.</details>
3. بعد سقوط المزود الأساسي يتأرجح الـ Default Route كل بضع ثوانٍ بين المزودين. ما السبب والإصلاح؟
   <details><summary>الإجابة</summary>هدف القياس صار يُوصل إليه عبر المزود الاحتياطي فينجح الاختبار ويعود المسار الأساسي ثم يفشل. الإصلاح Host Route ثابت للهدف عبر المزود الأساسي، وتحديد مصدر العملية، و`delay` في التتبع.</details>
4. لماذا يحتاج `udp-jitter` إلى Responder بينما لا يحتاجه `icmp-echo`؟
   <details><summary>الإجابة</summary>لأن قياس التذبذب في كل اتجاه وطرح زمن المعالجة يتطلبان طوابع زمنية يضيفها الطرف البعيد؛ أما `icmp-echo` فيعتمد على رد ICMP الذي يولده أي Host.</details>
5. اختبار VoIP عبر WAN يجب أن يعكس معاملة QoS نفسها التي يلقاها الصوت. ما الخيار الذي تضيفه؟
   <details><summary>الإجابة</summary>`tos 184` (أي DSCP EF = 46، لأن 46 × 4 = 184)، حتى تُعامل Packets الاختبار في Queues الصوت نفسها.</details>

#### اللابات وبنك الأسئلة

- [Lab ENCOR 20-01: ضمان الشبكة — IP SLA وFlexible NetFlow وSPAN/ERSPAN وSNMPv3 والقياس عن بعد](../../../ccnp-enterprise/encor/20-network-assurance/labs/encor-lab-20-01-assurance-netflow-sla-telemetry/README.md) — المستوى المتقدم.
- [Lab ENCOR 02-01: CEF والـ Administrative Distance والتوجيه المبني على الـ Policies](../../../ccnp-enterprise/encor/02-advanced-layer3-routing/labs/encor-lab-02-01-cef-ad-pbr/README.md) — المستوى المتوسط (IP SLA مع PBR).
- [Lab CCNA 16-03: أدوات الاستكشاف وIP SLA وتوثيق التذاكر](../../../ccna/16-network-troubleshooting/labs/ccna-lab-16-03-tools-sla-ticketing/README.md) — تدريب تأسيسي.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/encor-350-401-v1.2/4.4.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).
- [وحدة ENCOR 20: ضمان الشبكة](../../../ccnp-enterprise/encor/20-network-assurance/README.md) للشرح الكامل بالإنجليزية.
- ذو صلة: [PBR مع التتبع](03-infrastructure.md#topic-3.2.d) و[تتبع الكائنات في FHRP](03-infrastructure.md#topic-3.3.c).

<a id="topic-4.5"></a>
### 4.5 — كيف يُستخدم Cisco Catalyst Center في الإعداد والمراقبة والإدارة بسير عمل تقليدي ومعتمد على الذكاء الاصطناعي (Describe how Cisco Catalyst Center (formerly Cisco DNA Center) is used to apply network configuration, monitoring, and management using traditional and AI-powered workflows)

#### الشرح

الفعل **الوصف (Describe)**، والموضوع جديد الصياغة في الإصدار 1.2: لا يكفي أن تعرف أن Catalyst Center «Controller»، بل أن تصف كيف يُستخدم في ثلاثة أعمال — **الإعداد** و**المراقبة** و**الإدارة** — وكيف يختلف **سير العمل التقليدي** عن **سير العمل المعتمد على الذكاء الاصطناعي**.

**ما هو Catalyst Center؟** **Cisco Catalyst Center** (واسمه السابق **Cisco DNA Center** حتى 2023) هو منصة الإدارة والأتمتة والضمان المركزية لشبكات المؤسسات المبنية بأجهزة Catalyst السلكية واللاسلكية. يعمل على Hardware مخصص أو نسخة افتراضية بحسب الإصدار، وهو **الـ Controller** في معمارية **SD-Access** ([الموضوع 1.3](01-architecture.md#topic-1.3.a))، لكنه يدير أيضاً الشبكات التقليدية غير المبنية على الـ Fabric (Non-fabric). وهو تطبيق عملي لفكرة **الشبكات المبنية على النية (Intent-Based Networking)**: تعبّر عن **ما تريده** (Policy، تصميم موقع، معيار برمجيات)، ويترجمه الـ Controller إلى إعدادات على الأجهزة، ثم يتحقق باستمرار من أن الشبكة تحقق النية.

**كيف يتصل بالأجهزة؟** **جنوباً (Southbound)** بالبروتوكولات المعروفة: SSH/CLI، وSNMP، وNETCONF، والقياس عن بعد (Telemetry)، وSyslog، وNetFlow؛ وأيضاً **Plug and Play (PnP)** للأجهزة الجديدة. و**شمالاً (Northbound)** يعرض **Intent API** (REST Interfaces بصيغة JSON) للتكامل مع أنظمة تذاكر وأتمتة خارجية، إضافة إلى إشعارات الأحداث (Webhooks وغيرها) والتكامل مع ISE وغيره.

**سير العمل الأساسي (التقليدي):** Interface المنصة مقسمة إلى مراحل دورة حياة الشبكة:

| المرحلة | ماذا تفعل فيها | أمثلة |
|---|---|---|
| **Design** (التصميم) | تبني هرمية الشبكة وإعداداتها المشتركة مرة واحدة | الـ Areas والمباني والطوابق، وDHCP Servers وDNS وNTP وAAA وSyslog وSNMP، ومجمّعات العناوين، وصور البرمجيات الذهبية، وملفات الشبكة والـ Templates |
| **Policy** (الـ Policy) | تعرّف النية الأمنية والتطبيقية | الشبكات الافتراضية والمجموعات القابلة للتوسع (SGT) ومصفوفة الـ Policies، وPolicies جودة التطبيقات |
| **Provision** (التزويد) | تطبق التصميم والـ Policy على الأجهزة | الاكتشاف (Discovery) والجرد، وتعيين الجهاز لموقع، وPnP لتشغيل الأجهزة الجديدة دون لمس (Zero-touch)، وLAN Automation، وأدوار الـ Fabric، وCLI Templates |
| **Assurance** (الضمان) | تراقب وتحلل وتقترح | مؤشرات الصحة، وDevice 360 وClient 360، والمشكلات (Issues) مع خطوات مقترحة، وتتبع المسار |
| **Platform** (المنصة) | تكامل وأتمتة خارجية | Intent API والأحداث والـ Packets التكاملية |

**1. الإعداد (Configuration):**
- **الـ Templates:** CLI Templates بمتغيرات (بلغتي Velocity أو Jinja2 حسب الإصدار) تُطبق على مجموعات أجهزة، فتحل محل النسخ اليدوي للإعدادات.
- **Plug and Play:** جهاز جديد في فرع يحصل على عنوان، ويكتشف الـ Controller (عبر خيار DHCP أو DNS أو السحابة)، فيستلم صورة البرمجيات والإعداد تلقائياً.
- **إدارة صور البرمجيات (SWIM):** تحديد صورة ذهبية لكل عائلة أجهزة، ثم الترقية بفحوص قبلية وبعدية.
- **إعدادات الشبكة من التصميم:** تغيير NTP Server أو Syslog مرة واحدة في Design ثم تزويده لكل أجهزة الموقع.

**2. المراقبة (Monitoring / Assurance):** يجمع الـ Controller القياسات من الأجهزة (Telemetry وSNMP وSyslog وNetFlow) ويحسب:
- **مؤشرات الصحة (Health scores):** لكل جهاز ولكل Client (ولصحة التطبيقات) درجة من 1 إلى 10 (الأعلى أفضل)، وتُعرض صحة الشبكة والـ Clients الإجمالية **نسبةً مئوية** من الأجهزة أو الـ Clients الأصحاء.
- **Device 360 وClient 360:** خط زمني لكل جهاز أو مستخدم: أين اتصل، وبأي Access Point، وما نتيجة المصادقة وDHCP، وما جودة الإشارة.
- **المشكلات (Issues):** يكتشفها الـ Controller ويرتبها ويقترح خطوات حلها.
- **تتبع المسار (Path Trace):** يرسم المسار بين مصدر ووجهة Hop بـ Hop ويحلل ACL وQoS على كل جهاز.
- **الاختبارات بالمستشعرات (Sensors)** والالتقاط الذكي (Intelligent Capture) للشبكات اللاسلكية.

**3. الإدارة (Management):** الجرد ودورة الحياة، و**الامتثال (Compliance)**: مقارنة الإعداد الفعلي بالنية والـ Templates وتنبيهات الانحراف، وأرشفة الإعدادات، وتقارير الثغرات الأمنية (Security advisories) ونهاية العمر (EoX)، والتقارير المجدولة، والتحكم بالأدوار (RBAC).

**الفرق بين التقليدي والمعتمد على الذكاء الاصطناعي:**

| المحور | سير العمل التقليدي | سير العمل المعتمد على الذكاء الاصطناعي |
|---|---|---|
| كشف المشكلات | **عتبات ثابتة** يضبطها المسؤول (مثلاً تنبيه عند CPU > 90%) | **خطوط أساس ديناميكية (Dynamic baselines)** يتعلمها النموذج لكل موقع وساعة، فيكشف **الشذوذ (Anomaly)** الحقيقي |
| التحليل | المهندس يربط الأحداث يدوياً | **AI Network Analytics** (تحليل سحابي بتعلم الآلة) يربط العوامل ويقارن بالأقران ويعرض الاتجاهات |
| استنتاج السبب | قراءة السجلات ومخرجات `show` | **محرك الاستدلال الآلي (Machine Reasoning Engine, MRE)** ينفذ سير عمل تشخيصية مبنية على خبرة Cisco ويقترح السبب الجذري |
| تصنيف الأجهزة الطرفية | قواعد تعريف ثابتة | **AI Endpoint Analytics** يصنف الأجهزة بالسلوك وفحص المرور العميق والتعلم |
| الشبكة اللاسلكية | RRM تقليدي بخوارزميات ثابتة | **RRM معزز بالذكاء الاصطناعي** يستخدم بيانات تاريخية لضبط القنوات والقدرة |
| التفاعل | قوائم ونماذج في الـ Interface | في الإصدارات الحديثة **مساعد ذكاء اصطناعي (AI Assistant)** يجيب بلغة طبيعية ويقترح إجراءات، حسب الـ License والإصدار |

خلاصة الفرق: التقليدي **تفاعلي وقائم على القواعد** — أنت تحدد ما «غير الطبيعي» وتربط الأحداث بنفسك؛ والمعتمد على الذكاء الاصطناعي **استباقي وقائم على التعلم** — المنصة تتعلم «الطبيعي» لشبكتك تحديداً، وتكشف الانحراف، وتقترح السبب والإجراء. لكن القرار والتنفيذ يبقيان تحت سيطرة المهندس، وتعتمد الميزات السحابية على الـ License والاتصال بالسحابة وPolicy خصوصية البيانات في المؤسسة.

```mermaid
flowchart LR
    D["Design<br/>المواقع والإعدادات والصور"] --> P["Policy<br/>المجموعات والسياسات"]
    P --> PR["Provision<br/>PnP والقوالب وSWIM"]
    PR --> NET["أجهزة Catalyst<br/>سلكية ولاسلكية"]
    NET -- "Telemetry وSNMP وSyslog وNetFlow" --> A["Assurance<br/>مؤشرات الصحة والمشكلات"]
    A --> AI["AI Network Analytics وMRE<br/>خطوط أساس ديناميكية وسبب جذري"]
    AI -- "إجراء مقترح" --> PR
    API["Intent API (REST/JSON)"] <--> A
```

#### مثال عملي

**سيناريو 1 — فرع جديد (إعداد):** يصل Switch Catalyst جديد إلى فرع. في **Design** يوجد الموقع `Riyadh/Branch-07` بإعدادات NTP `10.0.99.1` وSyslog `10.0.99.50`، وCLI Template للـ Ports. يوصل الفني الـ Switch، فيكتشف الـ Controller عبر **PnP**، فيظهر في قائمة الأجهزة غير المطالب بها؛ يطالب به المهندس ويعيّنه للموقع، فيثبت الـ Controller **الصورة الذهبية** ثم يطبق **الـ Template** والإعدادات المشتركة. لا CLI يدوي، والنتيجة متطابقة مع كل الفروع، و**الامتثال** ينبه لاحقاً لأي تعديل يدوي يخالف الـ Template.

**سيناريو 2 — شكوى مستخدم (مراقبة تقليدية ثم بالذكاء الاصطناعي):** مستخدم يشكو بطء مكالمات Webex. تقليدياً: يبحث المهندس عن المستخدم في **Client 360**، فيرى الـ Access Point وجودة الإشارة ونتيجة DHCP، ثم يشغل **Path Trace** من عنوانه إلى Server التطبيق فيكتشف أن قائمة QoS على أحد الـ Routers لا تطابق المرور. وبالذكاء الاصطناعي: كانت **AI Network Analytics** قد رفعت مسبقاً مشكلة «زمن إقامة الاتصال اللاسلكي أعلى من خط الأساس المعتاد لهذا المبنى في ساعات الذروة»، مع مقارنة بمواقع مماثلة، واقترح محرك الاستدلال الخطوات التالية.

**سيناريو 3 — الإدارة عبر Intent API:** نظام التذاكر يجلب الجرد تلقائياً. الطلب الأول للحصول على رمز، والثاني لقائمة الأجهزة (مخرجات تمثيلية ومختصرة):

```text
$ curl -s -u netops -X POST https://catalyst-center.corp.example.com/dna/system/api/v1/auth/token
Enter host password for user 'netops':
{"Token":"eyJ0eXAiOiJKV1Qi..."}

$ curl -s -H "X-Auth-Token: $TOKEN" \
    "https://catalyst-center.corp.example.com/dna/intent/api/v1/network-device?family=Switches%20and%20Hubs"
{"response":[{"hostname":"DSW1.corp.example.com","managementIpAddress":"10.0.99.11",
  "platformId":"C9300-48P","softwareVersion":"17.12.4","reachabilityStatus":"Reachable",
  "role":"DISTRIBUTION"}],"version":"1.0"}
```

يطلب `curl` كلمة المرور تفاعلياً فلا تُكتب في الأمر، والرمز يُرسل بعد ذلك في الـ Header `X-Auth-Token`.

#### الأخطاء الشائعة

- **الظن أن Catalyst Center لا يعمل إلا مع SD-Access**؛ يدير الشبكات التقليدية أيضاً.
- **تعديل إعدادات أجهزة مُدارة يدوياً بـ CLI**، فتظهر انحرافات امتثال أو يمسحها التزويد التالي.
- **الخلط بين الاسمين**: DNA Center وCatalyst Center المنتج نفسه بعد تغيير الاسم.
- **الظن أن الذكاء الاصطناعي ينفذ التغييرات وحده** دون موافقة؛ هو يقترح ويحلل.
- **نسيان أن الضمان يحتاج بيانات**: دون Telemetry أو NetFlow أو Syslog مضبوطة على الأجهزة تكون مؤشرات الصحة ناقصة.
- **إغفال متطلبات الـ License والاتصال السحابي** لميزات التحليلات المعتمدة على الذكاء الاصطناعي.

#### استكشاف الأعطال

1. **الجهاز لا يظهر في الجرد:** تحقق من بيانات الاعتماد في Discovery (SNMP وSSH/NETCONF)، ومن الوصول من الـ Controller إلى عنوان إدارة الجهاز.
2. **الجهاز «Unreachable» أو «Unmanaged»:** تحقق من SNMP وSSH، ومن عدم تغيير كلمات المرور يدوياً، ومن ACL الإدارة.
3. **PnP لا يعمل:** خيار DHCP أو سجل DNS الذي يدل على الـ Controller، وأن الـ Port الصاعد يعطي الجهاز عنواناً في شبكة PnP.
4. **مؤشرات صحة فارغة:** هل وصل الجهاز إلى حالة Managed؟ وهل فُعّل Telemetry/NetFlow/Syslog نحو الـ Controller من Design؟
5. **فشل التزويد:** اقرأ سجل المهمة في المنصة؛ الأسباب الشائعة تعارض مع إعداد قائم أو أمر غير مدعوم في الـ Template للإصدار.
6. **فشل Intent API:** رمز منتهٍ (401)، أو صلاحيات دور غير كافية (403)، أو تجاوز حد المعدل (429).

#### نقاط مهمة للامتحان

- Catalyst Center = الاسم الجديد لـ DNA Center، ومنصة مركزية للإعداد والمراقبة والإدارة والضمان.
- مراحل سير العمل: Design ثم Policy ثم Provision ثم Assurance، مع Platform للتكامل وIntent API الشمالية.
- الإعداد: الـ Templates وPnP بلا لمس وSWIM للصور الذهبية؛ الإدارة: الجرد والامتثال والتقارير.
- الضمان: مؤشرات الصحة وDevice/Client 360 وIssues وPath Trace.
- التقليدي = عتبات ثابتة وتحليل يدوي؛ المعتمد على الذكاء الاصطناعي = خطوط أساس ديناميكية وكشف الشذوذ (AI Network Analytics) واستدلال آلي (MRE) وتصنيف الأجهزة (AI Endpoint Analytics).
- الـ Northbound API REST: رمز من `/dna/system/api/v1/auth/token` في الـ Header `X-Auth-Token`.

#### أسئلة مراجعة

1. ما الفرق الجوهري بين تنبيه بعتبة ثابتة وتنبيه AI Network Analytics على المؤشر نفسه؟
   <details><summary>الإجابة</summary>العتبة الثابتة قيمة واحدة يضعها المسؤول لكل الأوقات والمواقع؛ التحليلات تتعلم خط أساس ديناميكياً لكل موقع ووقت، فتنبه على الانحراف عن «الطبيعي» الخاص بالشبكة وتقلل الإنذارات الكاذبة.</details>
2. في أي مرحلة من سير العمل تعرّف NTP Servers وSyslog ومجمّعات العناوين للمواقع؟
   <details><summary>الإجابة</summary>في Design، ثم تُطبق على الأجهزة في Provision.</details>
3. فني يركّب Switches في عشرين فرعاً دون أي إعداد يدوي. ما الميزة التي تجعل ذلك ممكناً؟
   <details><summary>الإجابة</summary>Plug and Play (PnP): يكتشف الجهاز الـ Controller ويستلم الصورة والإعداد والـ Template تلقائياً بعد المطالبة به وتعيينه لموقع.</details>
4. مستخدم يشكو من عدم الوصول إلى تطبيق. أي أداتين في Assurance تستخدمهما أولاً؟
   <details><summary>الإجابة</summary>Client 360 لرؤية تاريخ اتصال المستخدم ومصادقته وعنوانه، وPath Trace لرسم المسار إلى التطبيق وتحليل ACL وQoS على كل Hop.</details>
5. ما دور محرك الاستدلال الآلي (MRE)؟
   <details><summary>الإجابة</summary>تنفيذ سير عمل تشخيصية آلية مبنية على خبرة الخبراء، تجمع البيانات من الأجهزة وتستنتج السبب الجذري المحتمل وتقترح الحل.</details>
6. لماذا تظهر أحياناً انحرافات امتثال بعد أن يصلح مهندس عطلاً بـ CLI مباشرة؟
   <details><summary>الإجابة</summary>لأن الإعداد الفعلي لم يعد يطابق النية والـ Templates المحفوظة في الـ Controller؛ يجب نقل التعديل إلى الـ Template أو التصميم ثم التزويد.</details>

#### اللابات وبنك الأسئلة

- لا يوجد في المستودع Lab مخصص لـ Catalyst Center لأنه يحتاج إلى المنصة نفسها؛ أقرب الوحدات: [وحدة ENCOR 20: ضمان الشبكة](../../../ccnp-enterprise/encor/20-network-assurance/README.md) (قسم Catalyst Center assurance) و[وحدة ENCOR 12: SD-Access](../../../ccnp-enterprise/encor/12-sd-access/README.md) (مراحل Design وPolicy وProvision وAssurance).
- [Lab ENCOR 12-01: LISP Fabric بطبقة IS-IS السفلية](../../../ccnp-enterprise/encor/12-sd-access/labs/encor-lab-12-01-lisp-fabric-isis-underlay/README.md) — المستوى المتقدم، لفهم ما يبنيه الـ Controller تحت الـ Interface.
- [Lab ENCOR 17-01: REST Interfaces بـ Python requests](../../../ccnp-enterprise/encor/17-rest-apis/labs/encor-lab-17-01-restconf-requests-json/README.md) — المستوى المتوسط، لأنماط الاستدعاء نفسها المستخدمة مع Intent API.
- بنك الأسئلة: [23 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/encor-350-401-v1.2/4.5.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).
- [وحدة ENCOR 17: REST Interfaces](../../../ccnp-enterprise/encor/17-rest-apis/README.md) لـ Interfaces Catalyst Center البرمجية.

<a id="topic-4.6"></a>
### 4.6 — إعداد NETCONF وRESTCONF والتحقق منهما (Configure and verify NETCONF and RESTCONF)

#### الشرح

الفعل **الإعداد والتحقق (Configure and verify)**: أن تفعّل الـ Interfaces الاثنين على IOS XE بشروطهما، وأن تتحقق من عملهما بأوامر `show` وبطلب حقيقي، وأن تفهم ما يكفي من البروتوكولين لتقرأ رسائلهما. ووضع الموضوع في مجال «ضمان الشبكة» له معنى: الـ Interfaces الاثنان أساس جمع الحالة التشغيلية والقياس عن بعد المبني على النماذج، لا أداة إعداد فقط.

**المشكلة مع CLI:** Interface الأوامر مصممة للبشر: نص حر يختلف بين المنصات والإصدارات، وقراءته آلياً تعني تحليل نص (Screen scraping) ينكسر مع أي تغيير في المخرجات، ولا توجد معاملات (Transactions): إذا فشل السطر العاشر من عشرين بقيت الأسطر التسعة الأولى مطبقة. **البرمجة المبنية على النماذج (Model-driven programmability)** تحل ذلك ببيانات منظمة يصفها **نموذج YANG**.

**YANG (RFC 7950):** لغة لنمذجة البيانات تصف بنية الإعداد والحالة شجرياً: **وحدة (Module)** فيها **Container** و**قوائم (List)** بمفاتيح و**أوراق (Leaf)** بأنواع وقيود. على IOS XE ثلاث عائلات نماذج: **النماذج الأصلية لـ Cisco** (`Cisco-IOS-XE-native` وغيرها، وتغطي كل شيء تقريباً)، و**نماذج IETF** (مثل `ietf-interfaces`)، و**نماذج OpenConfig** المحايدة بين المصنعين. البروتوكولان التاليان ينقلان البيانات نفسها المنظمة بهذه النماذج.

**NETCONF (RFC 6241):** بروتوكول إدارة يعمل بـ **XML** فوق **SSH على الـ Port TCP 830** (نظام فرعي `netconf`). طبقاته الأربع:

| الطبقة | المحتوى |
|---|---|
| المحتوى (Content) | بيانات الإعداد والحالة وفق نماذج YANG |
| العمليات (Operations) | `<get>` و`<get-config>` و`<edit-config>` و`<copy-config>` و`<delete-config>` و`<lock>`/`<unlock>` و`<commit>` و`<validate>` و`<discard-changes>` و`<close-session>` و`<kill-session>` |
| الرسائل (Messages) | `<rpc>` من الـ Client و`<rpc-reply>` من الـ Server (`<ok/>` أو بيانات أو `<rpc-error>`)، و`<notification>` |
| النقل (Transport) | SSH (أو TLS) |

- **تبادل القدرات (Capabilities):** تبدأ الـ Session برسالة `<hello>` من الطرفين يعلن فيها كل منهما قدراته: إصدار الـ Frame (`base:1.0` بفاصل `]]>]]>` أو `base:1.1` بالتقطيع Chunked)، والميزات (`:candidate` و`:validate` و`:xpath` و`:confirmed-commit`...)، والنماذج المدعومة.
- **مخازن البيانات (Datastores):** **running** (الإعداد الفعال)، و**startup** (المحفوظ للإقلاع)، و**candidate** (مسودة تُعدّل ثم تُعتمد بـ `<commit>` دفعة واحدة). على IOS XE يكون running قابلاً للكتابة افتراضياً، ويُفعّل candidate بالأمر `netconf-yang feature candidate-datastore`.
- **المعاملات الآمنة:** `<lock>` ثم `<edit-config>` على candidate ثم `<validate>` ثم `<commit>` (ويمكن `confirmed` مع Timeout، فيتراجع الجهاز تلقائياً إن لم يُؤكد الاعتماد — حماية من قطع الوصول) ثم `<unlock>`. التغيير كله يُطبق أو لا يُطبق شيء.
- **المرشحات (Filters):** `subtree` (هيكل XML يحدد الفرع المطلوب) أو `xpath` (إن أُعلنت القدرة).
- **خاصية `operation`** في `<edit-config>`: `merge` (الافتراضي) و`replace` و`create` و`delete` و`remove`.

**RESTCONF (RFC 8040):** يعرض **نماذج YANG نفسها** عبر **HTTPS (الـ Port 443)** بأسلوب REST، بترميز **JSON** أو **XML**. أبسط للمطورين وأدوات الويب، لكن كل طلب معاملة مستقلة، ولا يوجد مفهوم candidate/commit.

- **عنوان المورد (URI):** `https://<device>/restconf/data/<module>:<container>/<list>=<key>/<leaf>`، مثل `/restconf/data/ietf-interfaces:interfaces/interface=GigabitEthernet1`. وتُرمَّز المحارف الخاصة في المفتاح (مثل `/` في `GigabitEthernet1/0/1` تصبح `%2F`). والـ Root يُكتشف بـ `GET /.well-known/host-meta`، والعمليات (RPC) تحت `/restconf/operations`.
- **أنواع الوسائط:** `application/yang-data+json` و`application/yang-data+xml`، في الترويستين `Accept` و`Content-Type`.
- **ربط الطرق بعمليات NETCONF:**

| HTTP | المكافئ في NETCONF | الرد الناجح المعتاد |
|---|---|---|
| GET | `<get>`/`<get-config>` | 200 OK |
| POST | `<edit-config>` بعملية create (أو تنفيذ RPC) | 201 Created |
| PUT | `<edit-config>` بعملية replace (أو create) | 201 Created أو 204 No Content |
| PATCH | `<edit-config>` بعملية merge | 204 No Content |
| DELETE | `<edit-config>` بعملية delete | 204 No Content |

ومن رموز الخطأ: 400 طلب غير صالح للنموذج، و401 فشل المصادقة، و404 المورد غير موجود، و409 تعارض (مثلاً POST لمورد موجود).

**متطلبات التفعيل على IOS XE:** كلاهما يحتاج **AAA** (`aaa new-model` مع مصادقة وتفويض محليين أو عبر Server) و**مستخدماً بصلاحية 15**. NETCONF يُفعّل بـ `netconf-yang`، وRESTCONF يحتاج **HTTPS Server** (`ip http secure-server`) مع `restconf`. أول تفعيل يشغّل عمليات Interface نماذج البيانات (DMI) ويستغرق دقيقة أو دقيقتين قبل أن تقبل الاتصالات. ويُستحسن تقييد المصادر بـ ACLs — `ip http access-class` لـ HTTPS Server، و`netconf-yang ssh ipv4 access-list name <acl>` لـ NETCONF (وفي الإصدارات الحديثة `restconf ipv4 access-list name <acl>` أيضاً) — وتعطيل HTTP غير المشفر بـ `no ip http server`.

| المقارنة | CLI/SSH | NETCONF | RESTCONF |
|---|---|---|---|
| الترميز | نص حر | XML | JSON أو XML |
| النقل | SSH 22 | SSH 830 | HTTPS 443 |
| المعاملات | لا | نعم (candidate وcommit وlock) | لكل طلب على حدة |
| مخازن البيانات | running/startup | running وcandidate وstartup | عرض موحد تحت `/data` |
| الـ Client النموذجي | Netmiko | ncclient وAnsible وNSO | curl وrequests وPostman |

```mermaid
sequenceDiagram
    participant C as العميل (ncclient)
    participant R as R1 — NETCONF على TCP 830
    C->>R: SSH ثم hello مع القدرات
    R->>C: hello: base:1.1 وcandidate وvalidate والنماذج
    C->>R: rpc lock target=candidate
    C->>R: rpc edit-config target=candidate
    C->>R: rpc validate source=candidate
    C->>R: rpc commit (confirmed، مهلة 120 ثانية)
    R->>C: rpc-reply ok
    C->>R: rpc commit (تأكيد) ثم unlock
```

#### مثال عملي

تفعيل الـ Interfaces الاثنين على R1 (عنوان الإدارة `10.0.99.1` على `Gi3.99`) مع تقييد الـ Clients بشبكة الإدارة:

```text
R1(config)# aaa new-model
R1(config)# aaa authentication login default local
R1(config)# aaa authorization exec default local
R1(config)# username netadmin privilege 15 algorithm-type scrypt secret CHANGE_ME_LAB_ONLY
R1(config)# ip access-list standard API-CLIENTS
R1(config-std-nacl)# permit 10.0.99.0 0.0.0.255
R1(config)# netconf-yang
R1(config)# netconf-yang feature candidate-datastore
R1(config)# netconf-yang ssh ipv4 access-list name API-CLIENTS
R1(config)# no ip http server
R1(config)# ip http secure-server
R1(config)# ip http authentication local
R1(config)# ip http access-class ipv4 name API-CLIENTS
R1(config)# restconf
```

التحقق على الجهاز (مخرجات تمثيلية ومختصرة):

```text
R1# show netconf-yang status
netconf-yang: enabled
netconf-yang candidate-datastore: enabled
netconf-yang side-effect-sync: enabled
netconf-yang ssh port: 830

R1# show platform software yang-management process
confd            : Running
nesd             : Running
syncfd           : Running
ncsshd           : Running
dmiauthd         : Running
nginx            : Running
ndbmand          : Running
pubd             : Running

R1# show netconf-yang sessions
Number of sessions : 1
session-id  transport    username   source-host   global-lock
-------------------------------------------------------------
24          netconf-ssh  netadmin   10.0.99.50    None
```

العملية `nginx` هي Server الويب الذي يخدم RESTCONF، و`ncsshd` SSH Server الخاص بالـ Port 830. وتختلف قائمة العمليات قليلاً بين الإصدارات.

**طلب RESTCONF للقراءة** من محطة الأتمتة `10.0.99.50` (يطلب `curl` كلمة المرور تفاعلياً، و`--cacert` يتحقق من شهادة الجهاز):

```text
$ curl -s -u netadmin --cacert r1-ca.pem \
    -H "Accept: application/yang-data+json" \
    https://10.0.99.1/restconf/data/ietf-interfaces:interfaces/interface=Loopback0
Enter host password for user 'netadmin':
{
  "ietf-interfaces:interface": {
    "name": "Loopback0",
    "description": "Router-ID and management source",
    "type": "iana-if-type:softwareLoopback",
    "enabled": true,
    "ietf-ip:ipv4": {
      "address": [{"ip": "10.0.0.1", "netmask": "255.255.255.255"}]
    }
  }
}
```

**تعديل بـ PATCH** (دمج وصف جديد) والرد `204 No Content`:

```text
$ curl -s -o /dev/null -w "%{http_code}\n" -u netadmin --cacert r1-ca.pem -X PATCH \
    -H "Content-Type: application/yang-data+json" \
    -d '{"ietf-interfaces:interface":{"name":"Loopback0","description":"MGMT via RESTCONF"}}' \
    https://10.0.99.1/restconf/data/ietf-interfaces:interfaces/interface=Loopback0
Enter host password for user 'netadmin':
204
R1# show running-config interface Loopback0 | include description
 description MGMT via RESTCONF
```

**NETCONF Session خام** للتعلم: `ssh -p 830 netadmin@10.0.99.1 -s netconf` يعيد رسالة `<hello>` طويلة تعدد القدرات، منها مثلاً `urn:ietf:params:netconf:base:1.1` و`urn:ietf:params:netconf:capability:candidate:1.0`، وهذه أسرع طريقة للتحقق من أن NETCONF يعمل وأن candidate مفعّل.

#### الأخطاء الشائعة

- **تفعيل `netconf-yang` دون `aaa new-model`** أو بمستخدم صلاحيته أقل من 15، فتُرفض المصادقة.
- **تفعيل `restconf` دون `ip http secure-server`**، فلا يوجد ما يخدم HTTPS.
- **الاتصال بـ NETCONF على الـ Port 22** بدل 830، أو دون `-s netconf`.
- **Headers خاطئة في RESTCONF**: `application/json` بدل `application/yang-data+json`، فقد يرد الجهاز بخطأ (مثل 406 أو 415) بحسب الإصدار.
- **عدم ترميز `/` في أسماء الـ Interfaces** داخل URI.
- **استخدام PUT بدل PATCH** لتعديل ورقة واحدة، فيُستبدل المورد كاملاً ويُحذف ما لم يُرسل.
- **التعديل على running مباشرة بعد تفعيل candidate**؛ يصبح running للقراءة فقط عبر NETCONF ويجب الاعتماد بـ commit.
- **تعطيل التحقق من الشهادة** (`-k` أو `verify=False`) في الإنتاج.

#### استكشاف الأعطال

1. `show netconf-yang status`: هل الخدمة مفعّلة والـ Port 830 وcandidate؟
2. `show platform software yang-management process`: هل كل العمليات `Running`؟ بعد التفعيل مباشرة انتظر دقيقتين.
3. `show ip http server secure status` (أو ما يماثله حسب الإصدار) للتأكد من أن HTTPS يعمل، و`show running-config | include restconf`.
4. `show netconf-yang sessions` و`show netconf-yang datastores`: من يمسك قفلاً على مخزن؟ قفل عالق يمنع التعديلات الأخرى.
5. `show netconf-yang statistics`: عدادات مثل `in-bad-rpcs` و`out-rpc-errors` تكشف رسائل غير صالحة.
6. من الـ Client: رمز HTTP (401 مصادقة، 404 مسار URI أو اسم النموذج، 400 جسم لا يطابق النموذج، 409 تعارض)، ونص `rpc-error` في NETCONF (`error-tag` و`error-message`).
7. `show logging | include DMI` لرسائل التغييرات المطبقة عبر Interface النماذج، وتحقق من ACL على 830 و443 ومن قائمة `ip http access-class`.

#### نقاط مهمة للامتحان

- NETCONF: XML فوق SSH على TCP 830، ورسائل `<hello>` و`<rpc>` و`<rpc-reply>`، والطبقات: المحتوى والعمليات والرسائل والنقل.
- مخازن NETCONF: running وstartup وcandidate؛ وcandidate على IOS XE بـ `netconf-yang feature candidate-datastore` ثم `<commit>`.
- RESTCONF: HTTPS 443، وJSON أو XML بالأنواع `application/yang-data+json` و`+xml`، والمسار `/restconf/data/...`.
- GET = get، وPOST = create، وPUT = replace، وPATCH = merge، وDELETE = delete.
- التفعيل: `aaa new-model` ومستخدم بصلاحية 15، ثم `netconf-yang`، و`ip http secure-server` مع `restconf`.
- التحقق: `show netconf-yang status` و`sessions` و`show platform software yang-management process`.
- النماذج على IOS XE: Cisco native وIETF وOpenConfig.

#### أسئلة مراجعة

1. فعّلت `restconf` وأرسلت طلب GET فلم يرد الجهاز على الـ Port 443. ما الناقص غالباً؟
   <details><summary>الإجابة</summary>HTTPS Server: `ip http secure-server`. RESTCONF يعمل فوقه، وقد يلزم أيضاً `ip http authentication local` وAAA ومستخدم بصلاحية 15.</details>
2. ما عملية NETCONF المكافئة لطلب RESTCONF بطريقة PATCH؟ وما الرد الناجح المعتاد؟
   <details><summary>الإجابة</summary>`<edit-config>` بعملية merge، والرد المعتاد `204 No Content`.</details>
3. لماذا يُفضل NETCONF مع candidate عند تعديل عشرين جهازاً بتغيير معقد؟
   <details><summary>الإجابة</summary>لأنه يتيح القفل والتحقق والاعتماد دفعة واحدة، والاعتماد المؤكد مع Timeout يتراجع تلقائياً إن انقطع الوصول؛ بينما كل طلب RESTCONF معاملة منفصلة دون مخزن مسودة.</details>
4. ما URI لقراءة الـ Interface `GigabitEthernet1/0/1` بنموذج `ietf-interfaces`؟
   <details><summary>الإجابة</summary>`/restconf/data/ietf-interfaces:interfaces/interface=GigabitEthernet1%2F0%2F1`، مع ترميز `/` في المفتاح إلى `%2F`.</details>
5. كيف تتحقق سريعاً من أن الجهاز يدعم candidate وXPath قبل كتابة Script؟
   <details><summary>الإجابة</summary>بفتح Session NETCONF (`ssh -p 830 ... -s netconf` أو `server_capabilities` في ncclient) وقراءة القدرات في رسالة `<hello>` مثل `:candidate` و`:xpath`.</details>
6. أُرسل طلب PUT بجسم يحتوي الوصف فقط لـ Interface لها عنوان IP. ما الخطر؟
   <details><summary>الإجابة</summary>PUT يستبدل المورد كله بما أُرسل، فقد يُحذف عنوان IP وغيره من الإعدادات غير المذكورة؛ لتعديل جزئي يُستخدم PATCH.</details>

#### اللابات وبنك الأسئلة

- [Lab ENCOR 18-01: NETCONF بـ ncclient وRESTCONF على IOS-XE](../../../ccnp-enterprise/encor/18-netconf-and-restconf/labs/encor-lab-18-01-netconf-ncclient-restconf/README.md) — المستوى المتقدم.
- [Lab ENCOR 17-01: REST Interfaces بـ Python requests — عمليات RESTCONF وتحليل JSON](../../../ccnp-enterprise/encor/17-rest-apis/labs/encor-lab-17-01-restconf-requests-json/README.md) — المستوى المتوسط.
- [Lab ENCOR 19-01: نماذج YANG — أشجار pyang والنماذج الأصلية وIETF وOpenConfig ومرشحات XPath](../../../ccnp-enterprise/encor/19-yang-models/labs/encor-lab-19-01-yang-pyang-models-xpath/README.md) — المستوى المتوسط.
- بنك الأسئلة: [23 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/encor-350-401-v1.2/4.6.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).
- [وحدة ENCOR 18: NETCONF وRESTCONF](../../../ccnp-enterprise/encor/18-netconf-and-restconf/README.md) للشرح الكامل بالإنجليزية، و[وحدة ENCOR 19: نماذج YANG](../../../ccnp-enterprise/encor/19-yang-models/README.md).
