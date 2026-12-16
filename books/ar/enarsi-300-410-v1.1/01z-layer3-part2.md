## الفصل 1 (تابع) — تقنيات الطبقة الثالثة (Layer 3 Technologies)

<a id="topic-1.10.a"></a>
### 1.10.a — عائلات العناوين في OSPF (Address families (IPv4, IPv6))

#### الشرح

يندرج هذا الموضوع تحت الهدف الرسمي 1.10 «استكشاف أعطال OSPF بإصداريه v2 وv3» (Troubleshoot OSPF (v2/v3)). المقصود بعائلة العناوين (Address family) نوعُ العناوين التي يحملها البروتوكول ويبني لها جدول توجيه: عائلة IPv4 وعائلة IPv6. في OSPF توجد طريقتان لتشغيل العائلتين، ولكل منهما أعطالها الخاصة، لذلك يجب أن تعرف أي إصدار يحمل أي عائلة وكيف.

**OSPFv2 (RFC 2328)** يحمل IPv4 فقط. رسائله تُنقل فوق IPv4 برقم البروتوكول 89، ويستخدم العنوانين المتعددين `224.0.0.5` (كل راوترات OSPF) و`224.0.0.6` (الراوتر المعيّن DR والاحتياطي BDR). العناوين نفسها جزء من إعلانات LSA من النوع 1 و2، أي أن «الطوبولوجيا» و«البادئات» مخلوطتان في الإعلان نفسه.

**OSPFv3 (RFC 5340)** صُمم أصلاً لـ IPv6. يُنقل فوق IPv6 برقم البروتوكول 89 أيضاً، ويستخدم عناوين الربط المحلي (Link-local) مصدراً لرسائله، والعنوانين المتعددين `FF02::5` و`FF02::6`. أهم فرق معماري فيه أنه **فصل الطوبولوجيا عن البادئات**: إعلانات Router LSA (النوع 1) وNetwork LSA (النوع 2) لا تحمل أي عنوان، بل تصف الروابط فقط، وأضيف نوعان جديدان: **Link LSA (النوع 8)** الذي ينتشر على الرابط وحده ويحمل عنوان Link-local للراوتر وبادئات الرابط، و**Intra-Area-Prefix LSA (النوع 9)** الذي يحمل بادئات المنطقة. كما تغيّر اسم النوع 3 إلى Inter-Area-Prefix والنوع 4 إلى Inter-Area-Router. ولهذا عند تغيير عنوان على واجهة لا يُعاد حساب SPF بالكامل، بل تُحدَّث البادئات فقط.

**عائلات العناوين في OSPFv3 (RFC 5838):** أضيفت لاحقاً قدرة OSPFv3 على حمل IPv4 أيضاً، فصار بالإمكان تشغيل عملية واحدة `router ospfv3` فيها قسمان: `address-family ipv6 unicast` و`address-family ipv4 unicast`. كل عائلة تعمل كـ **نسخة مستقلة (Instance)** لها LSDB خاصة وعلاقات جوار خاصة، ويميّز بينها حقل **Instance ID** في ترويسة الرسالة: المدى 0 إلى 31 لعائلة IPv6 Unicast، والمدى 64 إلى 95 لعائلة IPv4 Unicast. والنقطة الأهم: حتى عائلة IPv4 تُنقل رسائلها فوق IPv6 (من عنوان Link-local)، لذلك **يجب تفعيل IPv6 على الواجهة** (`ipv6 enable` يكفي) وإلا لن تُرسل أي رسالة لعائلة IPv4.

**معرّف الراوتر (Router ID):** في الإصدارين هو رقم من 32 بتاً يُكتب بصيغة IPv4. في OSPFv3 يختاره الراوتر تلقائياً من أعلى عنوان IPv4 على Loopback ثم على الواجهات الفعالة، فإذا كان الراوتر يعمل بـ IPv6 فقط ولا يملك أي عنوان IPv4 لن تبدأ العملية حتى تضبط `router-id` يدوياً.

**طريقتا الإعداد على IOS:**

| البند | الطريقة التقليدية | الطريقة الحديثة (عائلات العناوين) |
|---|---|---|
| العملية | `ipv6 router ospf 1` (لـ IPv6 فقط) | `router ospfv3 1` مع `address-family` |
| تفعيل الواجهة | `ipv6 ospf 1 area 0` | `ospfv3 1 ipv6 area 0` و`ospfv3 1 ipv4 area 0` |
| العائلات المدعومة | IPv6 فقط (IPv4 يبقى في OSPFv2) | IPv6 وIPv4 في عملية واحدة |
| أوامر التحقق | `show ipv6 ospf neighbor` | `show ospfv3 neighbor` |
| النقل | IPv6 | IPv6 للعائلتين |

**متى تختار أيهما؟** في شبكة ثنائية المكدس (Dual-stack) يمكنك تشغيل OSPFv2 لـ IPv4 وOSPFv3 لـ IPv6 جنباً إلى جنب، وهذا شائع ومفهوم للفرق. أو توحيد الإعداد تحت `router ospfv3` بعائلتين، فتقل الأوامر ويصبح شكل الإعداد واحداً، مع اشتراط وجود IPv6 على كل رابط. الخياران لا يتشاركان LSDB: لكل عملية أو عائلة قاعدة بيانات وحساب SPF مستقلان، فمشكلة في عائلة لا تُسقط الأخرى إلا إذا كان السبب مشتركاً (رابط معطل أو MTU مختلف).

**المصادقة في OSPFv3** مختلفة عن OSPFv2: لا توجد حقول مصادقة في ترويسة OSPFv3 الأصلية، فاعتمد التصميم على **IPsec (AH أو ESP)**، ثم أضاف RFC 7166 **مقطورة المصادقة (Authentication trailer)** التي تدعمها إصدارات IOS الأحدث (حسب الإصدار). تفاصيل المصادقة في الموضوع 1.10.b.

#### مثال عملي

راوتران R1 وR2 على الرابط `Gi0/0`، والمطلوب تشغيل عائلتي IPv4 وIPv6 في عملية OSPFv3 واحدة.

```text
R1(config)# ipv6 unicast-routing
R1(config)# interface Loopback0
R1(config-if)#  ip address 10.255.0.1 255.255.255.255
R1(config-if)#  ipv6 address 2001:db8:ff::1/128
R1(config-if)#  ospfv3 1 ipv4 area 0
R1(config-if)#  ospfv3 1 ipv6 area 0
R1(config)# interface GigabitEthernet0/0
R1(config-if)#  ip address 10.1.12.1 255.255.255.252
R1(config-if)#  ipv6 address 2001:db8:12::1/64
R1(config-if)#  ospfv3 1 ipv4 area 0
R1(config-if)#  ospfv3 1 ipv6 area 0
R1(config-if)#  ospfv3 network point-to-point
R1(config)# router ospfv3 1
R1(config-router)#  router-id 10.255.0.1
R1(config-router)#  address-family ipv4 unicast
R1(config-router-af)#   passive-interface default
R1(config-router-af)#   no passive-interface GigabitEthernet0/0
R1(config-router-af)#  exit-address-family
R1(config-router)#  address-family ipv6 unicast
R1(config-router-af)#   passive-interface default
R1(config-router-af)#   no passive-interface GigabitEthernet0/0
R1(config-router-af)#  exit-address-family
```

التحقق (مخرجات تمثيلية، يختلف شكلها قليلاً حسب الإصدار):

```text
R1# show ospfv3 neighbor

          OSPFv3 1 address-family ipv4 (router-id 10.255.0.1)

Neighbor ID     Pri   State           Dead Time   Interface ID    Interface
10.255.0.2        0   FULL/  -        00:00:35    3               GigabitEthernet0/0

          OSPFv3 1 address-family ipv6 (router-id 10.255.0.1)

Neighbor ID     Pri   State           Dead Time   Interface ID    Interface
10.255.0.2        0   FULL/  -        00:00:37    3               GigabitEthernet0/0

R1# show ipv6 route ospf
O   2001:DB8:FF::2/128 [110/1]
     via FE80::2, GigabitEthernet0/0
```

لاحظ أمرين: الجوار ظهر مرتين لأن لكل عائلة علاقة مستقلة، والعنوان التالي (Next hop) في مسار IPv6 هو عنوان Link-local للجار وليس عنوانه العام. أما مسارات IPv4 المتعلمة من OSPFv3 فتظهر في `show ip route` بالرمز `O` كالمعتاد.

```mermaid
flowchart LR
    A["router ospfv3 1"] --> B["address-family ipv4 unicast<br/>Instance ID 64"]
    A --> C["address-family ipv6 unicast<br/>Instance ID 0"]
    B --> D["LSDB خاصة بـ IPv4"]
    C --> E["LSDB خاصة بـ IPv6"]
    B -. "النقل فوق IPv6 Link-local" .-> F["الواجهة يجب أن تملك IPv6"]
    C -.-> F
```

#### الأخطاء الشائعة

- **نسيان `ipv6 unicast-routing`**: بدونه لا يوجّه الراوتر حزم IPv6، وقد لا تبدأ عملية OSPFv3 لـ IPv6 أصلاً.
- **تفعيل عائلة IPv4 على واجهة بلا IPv6**: لا تُرسل رسائل Hello لأن النقل يحتاج عنوان Link-local؛ يكفي `ipv6 enable`.
- **غياب Router ID** على راوتر IPv6 فقط: العملية لا تعمل حتى يُضبط `router-id` يدوياً.
- **الخلط بين `ipv6 ospf` و`ospfv3`** على الراوتر نفسه أو بين الجارين؛ الجوار يتكون عادة لأن الرسائل متوافقة لعائلة IPv6، لكن المراقبة والأوامر تختلف، فالتزم بأسلوب واحد في الشبكة.
- **توقع ظهور البادئات في Router LSA** كما في OSPFv2؛ في OSPFv3 ابحث عنها في Intra-Area-Prefix LSA وLink LSA.
- **قائمة تحكم IPv6 على الواجهة** تمنع `FF02::5` أو رسائل OSPF من عناوين `FE80::/10`.

#### استكشاف الأعطال

1. `show ospfv3` أو `show ospfv3 1 ipv4`: تأكد أن العملية تعمل وأن لها Router ID، وأن العائلة المطلوبة مفعلة.
2. `show ospfv3 interface brief`: هل الواجهة مدرجة تحت العائلة الصحيحة والمنطقة الصحيحة؟ وما حالتها (P2P أو DR أو DROTH)؟
3. `show ipv6 interface brief`: هل للواجهة عنوان Link-local وحالتها `up/up`؟ هذا شرط لعائلة IPv4 أيضاً.
4. `show ospfv3 neighbor`: غياب الجار في عائلة واحدة فقط يعني أن المشكلة خاصة بتلك العائلة (واجهة غير مفعلة فيها، أو Passive، أو منطقة مختلفة).
5. `show ospfv3 database`: ابحث عن LSA من النوع 8 و9 للتأكد من وصول البادئات، ثم `show ipv6 route ospf` و`show ip route ospf`.
6. `debug ospfv3 hello` في اللاب فقط لرؤية سبب رفض Hello.

#### نقاط مهمة للامتحان

- OSPFv2 لـ IPv4 فقط فوق IPv4، وOSPFv3 يحمل IPv6 ويمكنه حمل IPv4 بعائلات العناوين، ورسائله دائماً فوق IPv6.
- العناوين المتعددة: `224.0.0.5`/`224.0.0.6` في v2، و`FF02::5`/`FF02::6` في v3، ورقم البروتوكول 89 في الاثنين.
- Router ID في OSPFv3 ما زال 32 بتاً بصيغة IPv4، ويجب ضبطه يدوياً إذا لم يوجد أي عنوان IPv4.
- OSPFv3 يفصل البادئات عن الطوبولوجيا: LSA جديدان هما Link (النوع 8) وIntra-Area-Prefix (النوع 9).
- لكل عائلة في `router ospfv3` جوار وLSDB مستقلان، ويميّزها Instance ID (0–31 لـ IPv6 و64–95 لـ IPv4).
- العنوان التالي في مسارات OSPFv3 لـ IPv6 هو عنوان Link-local للجار.

#### أسئلة مراجعة

1. راوتر في شبكة IPv6 فقط، ضبطت عليه `router ospfv3 1` وفعّلت الواجهات، لكن لا يظهر أي جار. `show ospfv3` لا يعرض Router ID. ما السبب والحل؟
   <details><summary>الإجابة</summary>لا يوجد عنوان IPv4 يختار منه الراوتر Router ID، فلا تبدأ العملية. الحل ضبط `router-id 10.255.0.x` يدوياً داخل `router ospfv3 1`.</details>
2. فعّلت `ospfv3 1 ipv4 area 0` على واجهة عليها عنوان IPv4 فقط، فلم يتكون جوار عائلة IPv4. لماذا؟
   <details><summary>الإجابة</summary>لأن رسائل OSPFv3 لكل العائلات تُنقل فوق IPv6 من عنوان Link-local، والواجهة لا تملك IPv6. أضف `ipv6 enable` أو عنوان IPv6.</details>
3. أين تجد بادئات IPv6 لرابط ما داخل LSDB في OSPFv3، ولماذا لا تجدها في Router LSA؟
   <details><summary>الإجابة</summary>في Intra-Area-Prefix LSA (النوع 9) على مستوى المنطقة وفي Link LSA (النوع 8) على مستوى الرابط. OSPFv3 فصل البادئات عن الطوبولوجيا، فـ Router LSA يصف الروابط فقط.</details>
4. في `show ospfv3 neighbor` يظهر الجار نفسه مرتين. هل هذا عطل؟
   <details><summary>الإجابة</summary>لا. لكل عائلة عناوين (IPv4 وIPv6) نسخة مستقلة لها جوارها الخاص، فيظهر الجار مرة لكل عائلة.</details>
5. مسار OSPFv3 لـ IPv6 يظهر `via FE80::2`. لماذا لا يظهر العنوان العام للجار؟
   <details><summary>الإجابة</summary>لأن OSPFv3 يستخدم عناوين Link-local مصدراً لرسائله، فيصبح عنوان Link-local للجار هو العنوان التالي، ويُقرن دائماً باسم الواجهة الخارجة.</details>
6. ما قيمة Instance ID التي تميز عائلة IPv4 Unicast في OSPFv3، ولماذا وجد هذا الحقل؟
   <details><summary>الإجابة</summary>من المدى 64–95 (وعائلة IPv6 Unicast من 0–31). وُجد ليسمح بتشغيل أكثر من نسخة OSPFv3 على الرابط نفسه دون أن تقبل نسخةٌ رسائل الأخرى.</details>

#### اللابات وبنك الأسئلة

- لا يوجد في المستودع لاب مربوط بهذا الموضوع تحديداً؛ أقرب مادة هي [وحدة ENARSI 01: OSPF المتقدم](../../../ccnp-enterprise/enarsi/01-advanced-ospf/README.md) للشرح الكامل بالإنجليزية.
- [لاب ENARSI 01-01: استكشاف أعطال OSPF متعدد المناطق](../../../ccnp-enterprise/enarsi/01-advanced-ospf/labs/enarsi-lab-01-01-ospf-troubleshooting/README.md) — المستوى المتقدم (advanced)، للتدرب على منهجية الاستكشاف نفسها.
- [قسم OSPFv3 لـ IPv6 في كتاب CCNA (الجزء القديم)](../ccna-200-301-v1.1/L2-legacy-routing.md#legacy-ospfv3) — مراجعة الأساسيات.
- [علاقات الجوار في OSPFv2 في كتاب CCNA](../ccna-200-301-v1.1/03-ip-connectivity.md#topic-3.4.a).

<a id="topic-1.10.b"></a>
### 1.10.b — علاقات الجوار والمصادقة في OSPF (Neighbor relationship and authentication)

#### الشرح

ضمن الهدف 1.10 «استكشاف أعطال OSPF (v2/v3)»، يُعد فشل الجوار أكثر أعطال OSPF شيوعاً، لأن كل شيء آخر (تبادل LSDB وحساب SPF وتثبيت المسارات) يعتمد على وصول العلاقة إلى حالة **Full**. في مستوى CCNP لا يكفي أن تحفظ الحالات السبع، بل يجب أن تربط كل حالة يتوقف عندها الجوار بسببها المحتمل.

**دورة الجوار باختصار:** يرسل الراوتر Hello على الواجهات المفعلة (ما عدا Passive). عند استلام Hello مقبولة يدخل الجار حالة **Init**، وعندما يرى الراوتر معرّفه داخل Hello الجار ينتقل إلى **2-Way**. على شبكات Broadcast وNBMA يجري هنا انتخاب DR/BDR، ولا يكمل إلى التبادل إلا من له علاقة بـ DR أو BDR. ثم **ExStart** لاختيار Master/Slave ورقم التسلسل، ثم **Exchange** لتبادل رسائل DBD، ثم **Loading** لطلب الإعلانات الناقصة، ثم **Full**. وفي NBMA توجد حالة إضافية **Attempt** عندما يرسل الراوتر Hello بالبث الأحادي إلى جار ضُبط يدوياً بالأمر `neighbor` ولم يرد بعد.

**ما يجب أن يتطابق في Hello (وإلا تُرفض الرسالة ولا يظهر الجار):**

| الحقل | ملاحظة |
|---|---|
| Area ID | يجب أن يكون الرابط كله في منطقة واحدة |
| قناع الشبكة | على Broadcast وNBMA فقط؛ لا يُفحص على Point-to-point |
| Hello وDead | الافتراضي 10/40 على Broadcast وP2P، و30/120 على NBMA وP2MP |
| أعلام المنطقة (Stub/NSSA) | بت E وبت N في حقل Options |
| المصادقة | النوع والمفتاح ورقم المفتاح |
| الشبكة الفرعية نفسها | العنوانان في الشبكة نفسها (ما عدا Unnumbered وP2P) |

**ما يمر في Hello لكن يكسر العلاقة لاحقاً:**

- **MTU مختلف:** يُفحص في رسائل DBD، فيعلق الطرف ذو MTU الأصغر في **ExStart/Exchange** لأنه يرفض DBD الكبيرة. الحل تصحيح MTU، أو `ip ospf mtu-ignore` كحل مؤقت فقط.
- **Router ID مكرر:** يظهر تحذير في السجل بوجود Router ID مكرر، والسلوك يختلف بحسب موقع التكرار؛ على الرابط نفسه لا يتكون الجوار، وفي منطقة واحدة على روابط مختلفة تتضارب الإعلانات وتتقلب المسارات.
- **نوع الشبكة غير متطابق:** مثلاً Broadcast على طرف وPoint-to-point على الآخر. المؤقتات متطابقة (10/40) فيصل الجوار إلى Full أحياناً، لكن أحد الطرفين ينتظر Network LSA من DR والآخر لا يستخدمه، فلا تُثبَّت المسارات. وBroadcast مع NBMA يفشل منذ البداية بسبب اختلاف المؤقتات.
- **DR بأولوية 0 للجميع:** إذا كانت أولوية كل الراوترات 0 على شبكة Broadcast لا يُنتخب DR، فتبقى العلاقات في 2-Way ولا تُتبادل LSDB.

**المصادقة في OSPFv2:** تُحمل في ترويسة كل رسالة OSPF، وأنواعها:

- **النوع 0 (Null):** لا مصادقة، وهو الافتراضي.
- **النوع 1 (Plain text):** المفتاح يُرسل نصاً واضحاً؛ `ip ospf authentication` و`ip ospf authentication-key <key>`. لا يوفر أماناً حقيقياً.
- **النوع 2 (Cryptographic):** إما **MD5** بالأمرين `ip ospf authentication message-digest` و`ip ospf message-digest-key <id> md5 <key>`، وإما **HMAC-SHA** (RFC 5709) باستخدام سلسلة مفاتيح `key chain` فيها `cryptographic-algorithm hmac-sha-256` ثم `ip ospf authentication key-chain <name>` على الواجهة (متاح في إصدارات IOS الأحدث، حسب الإصدار). المصادقة التشفيرية تضيف رقم تسلسل تشفيري يمنع إعادة الإرسال (Replay).

يمكن تفعيل نوع المصادقة **على مستوى المنطقة** بـ `area 0 authentication message-digest` داخل `router ospf`، أو **على مستوى الواجهة**؛ وإعداد الواجهة يتقدم على إعداد المنطقة. أما المفتاح فيُضبط دائماً على الواجهة. ملاحظة مهمة: **الرابط الافتراضي (Virtual link) ينتمي إلى المنطقة 0**، فإذا كانت المنطقة 0 مصادَقة فيجب ضبط المصادقة على الرابط الافتراضي أيضاً.

**المصادقة في OSPFv3:** لا يوجد حقل مصادقة في ترويسته الأصلية، فتُستخدم **IPsec** بالأمر `ospfv3 authentication ipsec spi <spi> sha1 <key>` (AH) أو `ospfv3 encryption ipsec spi ...` (ESP) على الواجهة، أو على مستوى المنطقة؛ ويجب أن يتطابق رقم SPI والمفتاح على الطرفين. وفي الإصدارات الأحدث تتوفر مقطورة المصادقة (RFC 7166) بسلسلة مفاتيح (حسب الإصدار).

```mermaid
flowchart TD
    A["الجار لا يصل إلى FULL"] --> B{"هل يظهر في show ip ospf neighbor؟"}
    B -- "لا" --> C["Hello لا تصل أو تُرفض:<br/>Area، مؤقتات، قناع، مصادقة، Stub، Passive، ACL"]
    B -- "INIT" --> D["اتجاه واحد: ACL أو فلترة multicast"]
    B -- "2WAY" --> E["طبيعي بين DROTHER<br/>أو كل الأولويات 0"]
    B -- "EXSTART/EXCHANGE" --> F["MTU غير متطابق<br/>أو Router ID مكرر"]
    B -- "LOADING" --> G["مشكلة في LSR/LSU<br/>LSA تالف أو MTU"]
    B -- "FULL بلا مسارات" --> H["نوع شبكة غير متطابق<br/>أو فلترة أو نوع منطقة"]
```

#### مثال عملي

ربط R1 وR2 بمصادقة HMAC-SHA-256 على الرابط، وMD5 على المنطقة 0 في راوتر آخر للمقارنة.

```text
R1(config)# key chain OSPF-KC
R1(config-keychain)#  key 1
R1(config-keychain-key)#   key-string CHANGE_ME_LAB_ONLY
R1(config-keychain-key)#   cryptographic-algorithm hmac-sha-256
R1(config)# interface GigabitEthernet0/1
R1(config-if)#  ip ospf authentication key-chain OSPF-KC
R1(config-if)#  ip ospf network point-to-point

! أسلوب MD5 على مستوى المنطقة (راوتر آخر)
R3(config)# router ospf 1
R3(config-router)#  area 0 authentication message-digest
R3(config)# interface GigabitEthernet0/0
R3(config-if)#  ip ospf message-digest-key 1 md5 CHANGE_ME_LAB_ONLY
```

التحقق (مخرجات تمثيلية):

```text
R1# show ip ospf interface GigabitEthernet0/1 | include auth|key|Network
  Process ID 1, Router ID 10.255.0.1, Network Type POINT_TO_POINT, Cost: 1
  Cryptographic authentication enabled
    Sending SA: Key 1, Algorithm HMAC-SHA-256 - key chain OSPF-KC

R1# show ip ospf neighbor
Neighbor ID     Pri   State           Dead Time   Address         Interface
10.255.0.2        0   FULL/  -        00:00:36    10.1.12.2       GigabitEthernet0/1
```

لو كان المفتاح مختلفاً على R2 لاختفى الجار بعد انتهاء Dead (40 ثانية)، ولأظهر `debug ip ospf adj` في اللاب رسالة تفيد بعدم تطابق المفتاح أو نوع المصادقة مع عنوان الجار.

حالة ExStart بسبب MTU (مخرجات تمثيلية):

```text
R1# show ip ospf neighbor
Neighbor ID     Pri   State           Dead Time   Address         Interface
10.255.0.4        1   EXSTART/BDR     00:00:33    10.1.14.4       GigabitEthernet0/2
R1# show interfaces GigabitEthernet0/2 | include MTU
  MTU 1500 bytes, BW 1000000 Kbit/sec, DLY 10 usec,
R4# show interfaces GigabitEthernet0/2 | include MTU
  MTU 1400 bytes, BW 1000000 Kbit/sec, DLY 10 usec,
```

الحل الصحيح توحيد `ip mtu` أو `mtu` على الطرفين.

#### الأخطاء الشائعة

- **ضبط `area 0 authentication` دون مفتاح على الواجهات**، أو ضبط المفتاح دون تفعيل النوع؛ الطرفان يجب أن يتفقا على النوع والمفتاح ورقم المفتاح (Key ID) في MD5.
- **نسيان مصادقة الرابط الافتراضي** عندما تكون المنطقة 0 مصادَقة، فيسقط الرابط الافتراضي وحده.
- **مسافة زائدة أو حرف مختلف في المفتاح** عند النسخ واللصق؛ استخدم `show running-config | section key chain` للمقارنة.
- **استخدام `ip ospf mtu-ignore` حلاً دائماً**؛ يخفي المشكلة بينما قد تُسقط الحزم الكبيرة.
- **تغيير Hello على طرف دون الآخر**، أو تغيير نوع الشبكة إلى NBMA على طرف واحد فتتغير المؤقتات تلقائياً إلى 30/120.
- **الظن أن 2-Way عطل** بين راوترين DROTHER.

#### استكشاف الأعطال

1. `show ip ospf neighbor` و`show ospfv3 neighbor`: حدد حالة التوقف واستخدم المخطط أعلاه.
2. `show ip ospf interface <if>`: قارن المنطقة والقناع والمؤقتات ونوع الشبكة والأولوية والمصادقة على الطرفين.
3. `show ip ospf | include ID|Area`: تأكد من عدم تكرار Router ID وأن نوع المنطقة متطابق.
4. `show interfaces <if> | include MTU`: لمشكلات ExStart/Exchange.
5. `show ip access-lists` و`show ip interface <if>`: تحقق من عدم منع البروتوكول 89 أو `224.0.0.5/6`.
6. `debug ip ospf adj` و`debug ip ospf hello` (في اللاب أو بنافذة صيانة) لرؤية سبب الرفض.
7. لـ OSPFv3 مع IPsec: `show crypto ipsec sa` للتأكد من وجود SA بالرقم SPI المتوقع.

#### نقاط مهمة للامتحان

- الجوار يتطلب تطابق Area والقناع (على Broadcast/NBMA) وHello/Dead وأعلام Stub/NSSA والمصادقة، مع Router ID فريد.
- MTU غير المتطابق يعلق الجوار في ExStart/Exchange، ولا يمنع ظهور الجار.
- أنواع مصادقة OSPFv2: 0 Null، و1 نص واضح، و2 تشفيرية (MD5 أو HMAC-SHA عبر key chain).
- مصادقة الواجهة تتقدم على مصادقة المنطقة، والرابط الافتراضي جزء من المنطقة 0.
- OSPFv3 يعتمد على IPsec (AH/ESP مع SPI) للمصادقة، أو على مقطورة RFC 7166 في الإصدارات الأحدث.
- نوع الشبكة غير المتطابق (Broadcast مقابل P2P) قد يعطي FULL دون تثبيت مسارات.

#### أسئلة مراجعة

1. R1 يرى R2 في حالة `INIT` بينما R2 لا يرى R1 إطلاقاً. ما أرجح سبب؟
   <details><summary>الإجابة</summary>Hello تمر في اتجاه واحد فقط: قائمة تحكم واردة على R2 تمنع البروتوكول 89 أو العنوان `224.0.0.5`، أو مصادقة/معامل يجعل R2 يرفض Hello من R1. R1 يستقبل Hello من R2 لكنه لا يجد معرّفه فيها.</details>
2. فعّلت `area 0 authentication message-digest` على كل راوترات المنطقة 0، فسقط فقط الرابط الافتراضي بين ABR1 وABR2 عبر المنطقة 1. لماذا؟
   <details><summary>الإجابة</summary>الرابط الافتراضي جزء من المنطقة 0 فيرث نوع المصادقة، لكنه لا يملك مفتاحاً. أضف المفتاح على الرابط الافتراضي: `area 1 virtual-link <RID> message-digest-key 1 md5 <key>` على الطرفين.</details>
3. جاران يظهران `FULL/  -` من جهة و`FULL/DR` من الجهة الأخرى، والمسارات عبر الرابط لا تُثبّت. ما المشكلة؟
   <details><summary>الإجابة</summary>نوع الشبكة غير متطابق: أحدهما Point-to-point والآخر Broadcast. المؤقتات متطابقة فتكوّن الجوار، لكن وصف الرابط في LSA مختلف فيفشل حساب SPF. وحّد نوع الشبكة.</details>
4. ما الفرق في الأمان بين النوع 1 والنوع 2 من مصادقة OSPFv2؟
   <details><summary>الإجابة</summary>النوع 1 يرسل المفتاح نصاً واضحاً يُقرأ بأي محلل حزم. النوع 2 يرسل بصمة (Digest) محسوبة من الرسالة والمفتاح مع رقم تسلسل يمنع الإعادة، فلا يظهر المفتاح على السلك.</details>
5. جار عالق في `EXSTART`، والـ MTU متطابق على الطرفين. ما السبب الآخر المحتمل؟
   <details><summary>الإجابة</summary>Router ID مكرر بين الجارين يمنع الاتفاق على Master/Slave، أو مشكلة في توصيل حزم DBD أحادية البث (Unicast) بين الطرفين.</details>
6. في OSPFv3 فعّلت المصادقة بـ IPsec على الطرفين، لكن الجوار لا يتكون. ما الذي تقارنه أولاً؟
   <details><summary>الإجابة</summary>رقم SPI وخوارزمية التشفير/التحقق والمفتاح على الطرفين؛ يجب أن تتطابق كلها، ويمكن التأكد بـ `show crypto ipsec sa`.</details>

#### اللابات وبنك الأسئلة

- [لاب ENARSI 01-01: استكشاف أعطال OSPF متعدد المناطق (الجوار والرابط الافتراضي والتلخيص والفلترة)](../../../ccnp-enterprise/enarsi/01-advanced-ospf/labs/enarsi-lab-01-01-ospf-troubleshooting/README.md) — المستوى المتقدم (advanced).
- [لاب ENARSI 10-01: عشر تذاكر استكشاف أعطال متعددة البروتوكولات](../../../ccnp-enterprise/enarsi/10-advanced-troubleshooting/labs/enarsi-lab-10-01-capstone-troubleshooting/README.md) — مستوى الخبراء (expert).
- [وحدة ENARSI 01: OSPF المتقدم](../../../ccnp-enterprise/enarsi/01-advanced-ospf/README.md) للشرح الكامل بالإنجليزية.
- [علاقات الجوار في OSPFv2 في كتاب CCNA](../ccna-200-301-v1.1/03-ip-connectivity.md#topic-3.4.a).
- لا يوجد بعد بنك أسئلة خاص بهذا الموضوع في `questions/enarsi-300-410-v1.1/`.

<a id="topic-1.10.c"></a>
### 1.10.c — أنواع الشبكات والمناطق والراوترات والرابط الافتراضي في OSPF (Network types, area types, and router types; i) Point-to-point, multipoint, broadcast, nonbroadcast; ii) Area type: backbone, normal, transit, stub, NSSA, totally stub; iii) Internal router, backbone router, ABR, ASBR; iv) Virtual link)

#### الشرح

هذا الموضوع جزء من الهدف 1.10 «استكشاف أعطال OSPF (v2/v3)»، ويجمع أربعة محاور: أنواع الشبكات، وأنواع المناطق، وأدوار الراوترات، والرابط الافتراضي. كل محور منها يحدد شكل LSDB وما يصل إلى جدول التوجيه، ومعظم أعطال «المسار موجود هنا وغائب هناك» سببها أحد هذه المحاور.

**أولاً: أنواع الشبكات (Network types)**

نوع الشبكة إعداد على الواجهة (`ip ospf network <type>`) يحدد: هل يُنتخب DR/BDR، وهل تُكتشف الجيران تلقائياً بالبث المتعدد، وما المؤقتات الافتراضية، وكيف يوصف الرابط في LSA.

| النوع | DR/BDR | اكتشاف الجيران | Hello/Dead | الاستخدام النموذجي |
|---|---|---|---|---|
| Broadcast | نعم | تلقائي (Multicast) | 10/40 | Ethernet (الافتراضي) |
| Point-to-point | لا | تلقائي | 10/40 | سيريال HDLC/PPP، وأنفاق GRE، وEthernet بين راوترين فقط |
| Non-broadcast (NBMA) | نعم | يدوي بالأمر `neighbor` | 30/120 | Frame Relay قديماً، وشبكات لا تدعم Multicast |
| Point-to-multipoint | لا | تلقائي | 30/120 | Hub-and-spoke، وأنفاق DMVPN |
| Point-to-multipoint non-broadcast | لا | يدوي بالأمر `neighbor` | 30/120 | Hub-and-spoke بلا Multicast |
| Loopback | — | — | — | يُعلن كـ `/32` دائماً ما لم يُغيّر إلى point-to-point |

نقاط دقيقة: في **Point-to-multipoint** يعلن كل راوتر عنوانه كمسار مضيف `/32`، ولا يوجد DR، فيعمل بشكل صحيح في طوبولوجيا Hub-and-spoke غير مكتملة. أما في **NBMA وBroadcast** على طوبولوجيا Hub-and-spoke فيجب أن يكون **الـ Hub هو DR** (والأولوية `ip ospf priority 0` على الفروع)، لأن الفرع لا يرى الفروع الأخرى فلا يصلح أن يكون DR. والواجهة Ethernet بين راوترين فقط تُضبط عادة Point-to-point لتجنب انتخاب DR وتسريع التقارب.

**ثانياً: أدوار الراوترات (Router types)**

- **راوتر داخلي (Internal router):** كل واجهاته في منطقة واحدة.
- **راوتر العمود الفقري (Backbone router):** له واجهة واحدة على الأقل في المنطقة 0. قد يكون داخلياً في المنطقة 0 أو ABR.
- **راوتر حدود المنطقة (ABR — Area Border Router):** له واجهات في المنطقة 0 ومنطقة أخرى على الأقل، ويملك LSDB لكل منطقة. هو من يولّد Summary LSA (النوع 3) ويمكنه التلخيص بـ `area <id> range`.
- **راوتر حدود النظام المستقل (ASBR):** يحقن مسارات خارجية في OSPF عبر إعادة التوزيع (Redistribution)، فيولّد External LSA (النوع 5)، أو النوع 7 داخل NSSA. ويمكن للراوتر نفسه أن يكون ABR وASBR معاً.

**ثالثاً: أنواع LSA (أساس فهم أنواع المناطق)**

| النوع | الاسم | المولِّد | النطاق |
|---|---|---|---|
| 1 | Router | كل راوتر | المنطقة |
| 2 | Network | DR | المنطقة |
| 3 | Summary (Network) | ABR | يمر بين المناطق |
| 4 | ASBR Summary | ABR | يعرّف بمكان ASBR في المناطق الأخرى |
| 5 | AS External | ASBR | كل المناطق ما عدا Stub وNSSA |
| 7 | NSSA External | ASBR داخل NSSA | NSSA فقط، ويحوّله ABR إلى النوع 5 |

**رابعاً: أنواع المناطق (Area types)**

- **العمود الفقري (Backbone — المنطقة 0):** كل المناطق يجب أن تتصل بها، وكل حركة بين المناطق تمر عبرها. هذه قاعدة منع الحلقات في OSPF بين المناطق.
- **المنطقة العادية (Normal):** تقبل كل أنواع LSA (1، 2، 3، 4، 5).
- **المنطقة الانتقالية (Transit):** منطقة يمر عبرها رابط افتراضي، أو بتعبير أعم منطقة تعبرها حركة ليست موجهة إليها. لا يمكن أن تكون Stub أو NSSA إذا حملت رابطاً افتراضياً.
- **المنطقة الطرفية (Stub):** يمنع ABR دخول النوعين 4 و5، ويحقن مكانها مساراً افتراضياً من النوع 3. لا يُسمح فيها بـ ASBR. الإعداد `area <id> stub` على **كل** راوترات المنطقة، لأن علم Stub يُفحص في Hello.
- **المنطقة الطرفية الكلية (Totally stubby):** مثل Stub مع منع النوع 3 أيضاً، فلا يدخل إلا مسار افتراضي واحد. خاصة بسيسكو، وتُضبط بإضافة `no-summary` **على ABR فقط**: `area <id> stub no-summary`.
- **NSSA (Not-So-Stubby Area):** Stub تسمح بوجود ASBR؛ الأخير يولّد النوع 7، ويحوله ABR إلى النوع 5 عند خروجه. لا يحقن ABR مساراً افتراضياً تلقائياً في NSSA العادية؛ يلزم `area <id> nssa default-information-originate`.
- **Totally NSSA:** `area <id> nssa no-summary` على ABR، فيمنع النوع 3 ويحقن مساراً افتراضياً تلقائياً.

**خامساً: الرابط الافتراضي (Virtual link)**

حين تكون منطقة غير متصلة مباشرة بالمنطقة 0 (مثلاً المنطقة 2 خلف المنطقة 1)، أو حين تنقسم المنطقة 0 إلى جزأين، يُنشأ **رابط افتراضي** عبر منطقة انتقالية بين ABR متصل بالمنطقة 0 وراوتر على حدود المنطقة البعيدة. الأمر `area <transit-area> virtual-link <router-id-of-peer>` على الطرفين، مع استخدام **Router ID** للطرف الآخر لا عنوان واجهته. الرابط يعمل كواجهة غير مرقمة في المنطقة 0، ورسائله أحادية البث، ولا تنتهي LSA عبره بالعمر (DoNotAge). شروطه: المنطقة الانتقالية ليست Stub ولا NSSA، ويوجد مسار داخل المنطقة الانتقالية بين الطرفين. وهو حل مؤقت؛ التصميم الصحيح ربط كل منطقة بالمنطقة 0 فعلياً أو استخدام نفق GRE في المنطقة 0.

```mermaid
flowchart LR
    subgraph A2["Area 2 (بعيدة عن 0)"]
        R4["R4 داخلي"]
    end
    subgraph A1["Area 1 (Transit)"]
        R3["R3 ABR 1/2"]
    end
    subgraph A0["Area 0 (Backbone)"]
        R1["R1 داخلي في 0"]
        R2["R2 ABR 0/1"]
    end
    R4 --- R3
    R3 --- R2
    R2 --- R1
    R2 == "virtual-link عبر Area 1" ==> R3
    EXT["مسارات خارجية"] -->|"redistribute"| R1
```

#### مثال عملي

الطوبولوجيا كما في المخطط: R2 (Router ID `10.255.0.2`) هو ABR بين 0 و1، وR3 (`10.255.0.3`) بين 1 و2. المنطقة 2 غير متصلة بالمنطقة 0، فلا تصل مسارات المنطقة 2 إلى بقية الشبكة.

```text
R2(config)# router ospf 1
R2(config-router)#  area 1 virtual-link 10.255.0.3
R3(config)# router ospf 1
R3(config-router)#  area 1 virtual-link 10.255.0.2
```

التحقق (مخرجات تمثيلية):

```text
R3# show ip ospf virtual-links
Virtual Link OSPF_VL0 to router 10.255.0.2 is up
  Run as demand circuit
  DoNotAge LSA allowed.
  Transit area 1, via interface GigabitEthernet0/0
  Topology-MTID    Cost    Disabled     Shutdown      Topology Name
        0           1         no          no            Base
  Transmit Delay is 1 sec, State POINT_TO_POINT,
  Timer intervals configured, Hello 10, Dead 40, Wait 40, Retransmit 5
    Adjacency State FULL (Hello suppressed)

R3# show ip ospf border-routers
OSPF Router with ID (10.255.0.3) (Process ID 1)
Base Topology (MTID 0)
Internal Router Routing Table
Codes: i - Intra-area route, I - Inter-area route
i 10.255.0.2 [1] via 10.1.23.2, GigabitEthernet0/0, ABR, Area 1, SPF 6
I 10.255.0.1 [2] via 10.1.23.2, GigabitEthernet0/0, ASBR, Area 0, SPF 6
```

الآن تحويل المنطقة 2 إلى Totally stubby لأنها فرع لا يحتاج تفاصيل:

```text
R3(config-router)#  area 2 stub no-summary      ! على ABR
R4(config-router)#  area 2 stub                 ! على الداخلي
R4# show ip route ospf | begin Gateway
Gateway of last resort is 10.2.34.3 to network 0.0.0.0
O*IA  0.0.0.0/0 [110/2] via 10.2.34.3, 00:00:12, GigabitEthernet0/0
```

لاحظ أن المنطقة 2 لا يمكن جعلها Stub إلا بعد أن تصبح المنطقة 1 (الانتقالية) عادية، والمنطقة 1 نفسها **لا يجوز** جعلها Stub ما دام الرابط الافتراضي يمر عبرها.

#### الأخطاء الشائعة

- **استخدام عنوان الواجهة بدل Router ID** في `virtual-link`.
- **جعل المنطقة الانتقالية Stub أو NSSA**، فيسقط الرابط الافتراضي.
- **ضبط `area X stub` على ABR دون الراوترات الداخلية** أو العكس؛ علم Stub غير المتطابق يمنع الجوار.
- **وضع `no-summary` على الراوتر الداخلي** ظناً أنه يصنع Totally stubby؛ لا أثر له إلا على ABR.
- **انتظار مسار افتراضي في NSSA عادية** دون `default-information-originate`.
- **ترك Hub-and-spoke بنوع Broadcast أو NBMA** وفرع ما يفوز بانتخاب DR، فتفشل المسارات بين الفروع.
- **ASBR داخل منطقة Stub**: إعادة التوزيع هناك لن تُنتج LSA من النوع 5؛ استخدم NSSA.

#### استكشاف الأعطال

1. `show ip ospf`: يعرض أدوار الراوتر («It is an area border router» أو «autonomous system boundary router») وعدد المناطق ونوع كل منطقة (stub، nssa، no summary).
2. `show ip ospf interface brief`: المنطقة ونوع الشبكة والحالة (DR، BDR، DROTH، P2P) لكل واجهة.
3. `show ip ospf database` ثم `show ip ospf database summary|external|nssa-external`: هل LSA المطلوب موجود في المنطقة؟ غياب النوع 5 في Stub طبيعي.
4. `show ip ospf border-routers`: هل يعرف الراوتر طريقه إلى ABR وASBR؟ غياب ASBR يعني غياب المسارات الخارجية.
5. `show ip ospf virtual-links`: الحالة `up` والجوار `FULL`، والمنطقة الانتقالية صحيحة.
6. على Hub-and-spoke: `show ip ospf neighbor` على الفرع؛ يجب أن يكون الـ Hub هو DR، أو استخدم Point-to-multipoint.

#### نقاط مهمة للامتحان

- Broadcast وNBMA ينتخبان DR/BDR، وPoint-to-point وPoint-to-multipoint لا ينتخبان؛ NBMA ونسخة P2MP غير البث يحتاجان `neighbor` يدوياً.
- المؤقتات: 10/40 لـ Broadcast وP2P، و30/120 لـ NBMA وP2MP.
- Stub يمنع النوعين 4 و5، وTotally stubby يمنع 3 و4 و5 مع مسار افتراضي، وNSSA يسمح بالنوع 7 الذي يتحول إلى 5 عند ABR.
- `no-summary` يُضبط على ABR فقط، و`stub` أو `nssa` على كل راوترات المنطقة.
- NSSA العادية لا تحصل على مسار افتراضي تلقائياً، أما Totally NSSA فتحصل عليه.
- الرابط الافتراضي يستخدم Router ID، ويمر عبر منطقة انتقالية غير Stub، ويعد جزءاً من المنطقة 0.
- ABR له واجهة في المنطقة 0، وASBR يعيد توزيع مسارات خارجية.

#### أسئلة مراجعة

1. شبكة Hub-and-spoke على DMVPN تعمل بنوع Broadcast، وأحد الفروع فاز بانتخاب DR بعد إعادة تشغيل الـ Hub. ما الأثر والحل؟
   <details><summary>الإجابة</summary>الفروع الأخرى لا تصل إلى ذلك الفرع مباشرة، فلا تكتمل علاقاتها بالـ DR وتضيع المسارات. الحل `ip ospf priority 0` على كل الفروع ليكون الـ Hub وحده مؤهلاً، أو تغيير النوع إلى Point-to-multipoint.</details>
2. ضبطت `area 5 stub no-summary` على الراوتر الداخلي فقط في المنطقة 5. ماذا يحدث؟
   <details><summary>الإجابة</summary>يسقط الجوار بين الداخلي وABR لأن علم Stub لا يتطابق في Hello (ABR لم يُضبط Stub). و`no-summary` لا أثر له على الداخلي أصلاً.</details>
3. فرع في NSSA يعيد توزيع مسار ثابت، ولا يرى مساراً افتراضياً. لماذا؟
   <details><summary>الإجابة</summary>ABR لا يحقن مساراً افتراضياً في NSSA العادية تلقائياً. أضف `area X nssa default-information-originate` على ABR، أو اجعلها Totally NSSA بـ `no-summary`.</details>
4. ما نوع LSA الذي يخبر الراوترات في المنطقة 1 بمكان ASBR الموجود في المنطقة 0، ومن يولّده؟
   <details><summary>الإجابة</summary>ASBR Summary LSA (النوع 4)، ويولّده ABR بين المنطقتين.</details>
5. المنطقة 3 متصلة بالمنطقة 4 فقط، والمنطقة 4 متصلة بالمنطقة 0. أردت جعل المنطقة 4 Totally stubby. ما المشكلة؟
   <details><summary>الإجابة</summary>المنطقة 3 تحتاج رابطاً افتراضياً عبر المنطقة 4 لتتصل بالعمود الفقري، والمنطقة الانتقالية لا يجوز أن تكون Stub. يجب ربط المنطقة 3 بالمنطقة 0 مباشرة أو إبقاء المنطقة 4 عادية.</details>
6. لماذا يظهر عنوان واجهة Loopback `/24` في جداول الجيران كمسار `/32`؟
   <details><summary>الإجابة</summary>نوع الشبكة الافتراضي للـ Loopback في OSPF يعلنه مسار مضيف `/32`. لإعلانه بقناعه الحقيقي استخدم `ip ospf network point-to-point` على الـ Loopback.</details>

#### اللابات وبنك الأسئلة

- [لاب ENCOR 03-01: OSPF متعدد المناطق مع Totally Stubby وNSSA](../../../ccnp-enterprise/encor/03-ospf-advanced/labs/encor-lab-03-01-multi-area-ospf-stub-nssa/README.md) — المستوى المتقدم (advanced).
- [لاب ENARSI 01-01: استكشاف أعطال OSPF متعدد المناطق (الجوار والرابط الافتراضي والتلخيص والفلترة)](../../../ccnp-enterprise/enarsi/01-advanced-ospf/labs/enarsi-lab-01-01-ospf-troubleshooting/README.md) — المستوى المتقدم (advanced).
- [وحدة ENARSI 01: OSPF المتقدم](../../../ccnp-enterprise/enarsi/01-advanced-ospf/README.md) و[وحدة ENCOR 03: OSPF المتقدم](../../../ccnp-enterprise/encor/03-ospf-advanced/README.md).
- [OSPFv2 متعدد المناطق في كتاب CCNA (الجزء القديم)](../ccna-200-301-v1.1/L2-legacy-routing.md#legacy-ospf-multiarea) و[نوع الشبكة نقطة إلى نقطة](../ccna-200-301-v1.1/03-ip-connectivity.md#topic-3.4.b).
- لا يوجد بعد بنك أسئلة خاص بهذا الموضوع.

<a id="topic-1.10.d"></a>
### 1.10.d — تفضيل المسارات في OSPF (Path preference)

#### الشرح

ضمن الهدف 1.10 «استكشاف أعطال OSPF (v2/v3)»، يعالج هذا الموضوع السؤال الذي يطرحه كل مهندس عند رؤية حركة تسلك طريقاً غير متوقع: لماذا اختار OSPF هذا المسار؟ الإجابة تمر بثلاث طبقات بالترتيب: **نوع المسار** أولاً، ثم **التكلفة (Cost)** داخل النوع نفسه، ثم **قواعد كسر التعادل وموازنة الحمل**. وبعد ذلك كله تأتي **المسافة الإدارية (Administrative Distance)** عند المقارنة مع بروتوكولات أخرى.

**1) ترتيب أنواع المسارات (لا تُقارن التكلفة بين نوعين مختلفين):**

| الترتيب | النوع | الرمز في الجدول | المصدر |
|---|---|---|---|
| 1 | داخل المنطقة (Intra-area) | `O` | LSA 1 و2 |
| 2 | بين المناطق (Inter-area) | `O IA` | LSA 3 |
| 3 | خارجي من النوع 1 | `O E1` / `O N1` | LSA 5 / 7 |
| 4 | خارجي من النوع 2 | `O E2` / `O N2` | LSA 5 / 7 (الافتراضي) |

أي أن مساراً داخل المنطقة بتكلفة 500 يُفضَّل على مسار بين المناطق بتكلفة 10 للبادئة نفسها. هذه القاعدة سبب شائع لاختيار «طريق أطول» عن قصد في OSPF. وعند التعادل بين E1 وN1 (أو E2 وN2) للبادئة نفسها بالتكلفة نفسها، تفضّل التطبيقات المتوافقة مع RFC 3101 مسار النوع 5 على النوع 7 (حسب الإصدار).

**2) حساب التكلفة:** تكلفة الواجهة = **عرض النطاق المرجعي (Reference bandwidth) ÷ عرض نطاق الواجهة**، بحد أدنى 1 وتُقرَّب الكسور إلى عدد صحيح. المرجع الافتراضي في IOS هو **100 Mbps**، ولذلك كل واجهة بسرعة 100 Mbps أو أكثر تكلفتها 1، فلا يميز OSPF بين 1G و10G. الحل `auto-cost reference-bandwidth <Mbps>` داخل `router ospf`، ويجب ضبطه **بالقيمة نفسها على كل الراوترات** وإلا صارت التكاليف غير متسقة. ويمكن تجاوز الحساب كلياً بـ `ip ospf cost <n>` على الواجهة، أو التأثير فيه بتغيير `bandwidth` (وهذا يؤثر في بروتوكولات أخرى وQoS، فالأفضل `ip ospf cost`). تكلفة المسار = **مجموع تكاليف الواجهات الخارجة** من الراوتر نحو الهدف، بما فيها واجهة الشبكة الهدف، أي أن التكلفة تُحسب في اتجاه الخروج فقط.

**3) المسارات الخارجية:**

- **E2 (الافتراضي):** تبقى التكلفة كما حددها ASBR (القيمة الأولية Seed metric الافتراضية 20 لمعظم المصادر، و1 للمسارات القادمة من BGP)، ولا تُضاف إليها التكلفة الداخلية. عند تعادل مسارين E2 يكسر التعادل **التكلفة إلى ASBR (Forward metric)**.
- **E1:** التكلفة = القيمة الأولية + التكلفة الداخلية إلى ASBR، فيعكس المسار الحقيقي. يُستخدم عندما يوجد أكثر من ASBR يعلن البادئة نفسها وتريد أن يخرج كل راوتر من الأقرب.
- يُحدد النوع عند إعادة التوزيع: `redistribute static metric-type 1`.
- **عنوان التحويل (Forwarding address):** إذا كان غير صفري في LSA 5 يجب أن يكون معروفاً بمسار OSPF داخلي أو بين المناطق، وإلا لا يُثبَّت المسار الخارجي.

**4) القواعد بين المناطق:** ABR لا يستخدم Summary LSA الواردة من منطقة غير العمود الفقري لحساب مسارات بين المناطق، أي أن الحركة بين المناطق تمر دائماً عبر المنطقة 0. لذلك قد تمر الحركة بطريق أطول رغم وجود رابط مباشر في منطقة غير صفرية، وهذا سلوك مقصود لمنع الحلقات.

**5) موازنة الحمل:** يثبت OSPF حتى **4 مسارات** متساوية التكلفة افتراضياً (ECMP)، ويمكن رفعها بـ `maximum-paths <n>` (الحد الأقصى يعتمد على المنصة). ولا يدعم OSPF موازنة الحمل غير المتساوية.

**6) المسافة الإدارية:** القيمة الافتراضية **110** لكل أنواع OSPF، ويمكن تمييزها بـ `distance ospf intra-area <n> inter-area <n> external <n>`. تغيير AD لا يغير اختيار المسار داخل OSPF، بل يؤثر فقط في المقارنة مع بروتوكولات أخرى (مثلاً EIGRP بـ 90 يتقدم على OSPF).

**7) أدوات أخرى تؤثر على التفضيل:** التلخيص على ABR (`area <id> range`) وعلى ASBR (`summary-address`) يجعل البادئة الأطول أكثر تحديداً تتقدم وفق قاعدة **أطول تطابق (Longest match)** في جدول التوجيه قبل أي مقارنة تكلفة؛ وفلترة النوع 3 (`area <id> filter-list prefix`) أو `distribute-list in` (يمنع التثبيت في الجدول لا انتشار LSA).

```mermaid
flowchart TD
    A["بادئة لها أكثر من مسار OSPF"] --> B{"نوع المسار"}
    B --> C["Intra-area O"]
    B --> D["Inter-area O IA"]
    B --> E["External E1/N1"]
    B --> F["External E2/N2"]
    C -->|"يفوز دائماً على ما تحته"| G{"أقل تكلفة كلية؟"}
    G -- "تعادل" --> H["ECMP حتى maximum-paths (4 افتراضياً)"]
    F --> I{"تعادل E2؟"}
    I -- "نعم" --> J["أقل تكلفة إلى ASBR"]
```

#### مثال عملي

R1 يصل إلى الشبكة `10.50.0.0/24` على R5 عبر طريقين: **أ** عبر R2 بروابط 1 Gbps، و**ب** عبر R3 بروابط 10 Gbps، وواجهة الشبكة الهدف على R5 بسرعة 1 Gbps في الحالتين.

| الطريق | التكلفة بالمرجع 100 Mbps | التكلفة بالمرجع 10000 Mbps |
|---|---|---|
| أ: 1G + 1G + LAN 1G | 1 + 1 + 1 = 3 | 10 + 10 + 10 = 30 |
| ب: 10G + 10G + LAN 1G | 1 + 1 + 1 = 3 | 1 + 1 + 10 = 12 |

بالمرجع الافتراضي يتعادل الطريقان ويوزع R1 الحمل عليهما رغم الفرق الكبير في السرعة. بعد تغيير المرجع على **كل** الراوترات:

```text
R1(config)# router ospf 1
R1(config-router)#  auto-cost reference-bandwidth 10000
% OSPF: Reference bandwidth is changed.
        Please ensure reference bandwidth is consistent across all routers.

R1# show ip route 10.50.0.0
Routing entry for 10.50.0.0/24
  Known via "ospf 1", distance 110, metric 12, type intra area
  Last update from 10.1.13.3 on TenGigabitEthernet0/1, 00:00:21 ago
  Routing Descriptor Blocks:
  * 10.1.13.3, from 10.255.0.5, 00:00:21 ago, via TenGigabitEthernet0/1
      Route metric is 12, traffic share count is 1
```

(مخرجات تمثيلية.) مثال خارجي: ASBR1 وASBR2 يعلنان `0.0.0.0/0` كـ E2 بقيمة 20؛ يرى R1 القيمة 20 من الاثنين، فيختار الأقرب إلى ASBR (Forward metric). لو كانت التكلفة الداخلية إلى ASBR1 هي 10 وإلى ASBR2 هي 30، فبالنوع E1 تصبح القيمتان 30 و50، ويظهر الفرق صراحة في الجدول.

#### الأخطاء الشائعة

- **تغيير `auto-cost reference-bandwidth` على بعض الراوترات فقط**، فتصبح القرارات غير متسقة وقد تنشأ مسارات غير متناظرة.
- **محاولة جعل مسار بين المناطق يتقدم على مسار داخلي بتخفيض التكلفة**؛ النوع يُقارن أولاً.
- **قراءة قيمة E2 في الجدول على أنها التكلفة الحقيقية**؛ هي القيمة الأولية فقط.
- **تعديل `bandwidth` لتغيير مسار OSPF** فيتأثر EIGRP وQoS والمراقبة.
- **توقع أن `distance` تغير المسار داخل OSPF**؛ هي للمقارنة بين المصادر فقط.
- **نسيان أن التكلفة تُحسب في اتجاه الخروج**، فتختلف التكلفة من A إلى B عنها من B إلى A إذا اختلفت قيم الواجهات.

#### استكشاف الأعطال

1. `show ip route <prefix>`: نوع المسار (intra/inter/external type 1/2) والتكلفة ومن أعلنه (`from <RID>`).
2. `show ip ospf interface brief`: عمود `Cost` لكل واجهة على كل راوتر في الطريق.
3. `show ip ospf | include Reference`: تحقق من تطابق المرجع على الراوترات.
4. `show ip ospf database router <RID>` و`summary <prefix>` و`external <prefix>`: تتبع التكاليف المعلنة، وحقل `Metric Type` و`Forward Address` في LSA الخارجي.
5. `show ip ospf border-routers`: التكلفة إلى ABR/ASBR، وهي التي تكسر تعادل E2.
6. `traceroute` لتأكيد الطريق الفعلي، و`show ip protocols` لرؤية `maximum-paths` والمسافات.

#### نقاط مهمة للامتحان

- الترتيب: Intra-area ثم Inter-area ثم E1/N1 ثم E2/N2، ولا تُقارن التكلفة بين نوعين.
- التكلفة = المرجع ÷ عرض النطاق، والمرجع الافتراضي 100 Mbps، فكل واجهة ≥ 100 Mbps تكلفتها 1.
- E2 هو النوع الافتراضي، وقيمته الأولية 20 (و1 للمسارات من BGP)، وتعادله يُكسر بالتكلفة إلى ASBR.
- E1 يضيف التكلفة الداخلية، ويُختار بـ `metric-type 1` عند إعادة التوزيع.
- ECMP حتى 4 مسارات افتراضياً، ولا موازنة غير متساوية في OSPF.
- AD الافتراضية 110 لكل أنواع OSPF، وتُخصص بـ `distance ospf`.

#### أسئلة مراجعة

1. لراوتر مساران إلى البادئة نفسها: `O IA` بتكلفة 5 و`O` بتكلفة 200. أيهما يُثبَّت؟
   <details><summary>الإجابة</summary>المسار `O` (داخل المنطقة) رغم تكلفته الأعلى، لأن نوع المسار يُقارن قبل التكلفة.</details>
2. ما تكلفة واجهة 1 Gbps إذا كان المرجع 10000 Mbps؟ وما تكلفة واجهة 40 Gbps بالمرجع نفسه؟
   <details><summary>الإجابة</summary>10000 ÷ 1000 = 10. و10000 ÷ 40000 = 0.25 فتُرفع إلى الحد الأدنى 1.</details>
3. ASBR1 وASBR2 يعلنان البادئة نفسها E2 بقيمة 20. R7 أقرب إلى ASBR2. ما الذي يختاره ولماذا؟
   <details><summary>الإجابة</summary>يختار الطريق عبر ASBR2 لأن تعادل E2 يُكسر بأقل تكلفة إلى ASBR (Forward metric)، مع أن القيمة الظاهرة في الجدول 20 للاثنين.</details>
4. رابط مباشر بين R4 (منطقة 1) وR6 (منطقة 1)، لكن الحركة من منطقة 2 إلى منطقة 1 تمر عبر المنطقة 0 بطريق أطول. لماذا؟
   <details><summary>الإجابة</summary>الحركة بين المناطق يجب أن تمر عبر العمود الفقري؛ ABR لا يستخدم Summary LSA الواردة من منطقة غير صفرية لحساب مسارات بين المناطق، وهذا لمنع الحلقات.</details>
5. تريد أن يفضّل كل الراوترات خط الإنترنت الأقرب لها من بين ASBRين. ما الإعداد المناسب؟
   <details><summary>الإجابة</summary>إعادة توزيع المسار الافتراضي (أو الخارجي) بالنوع E1، مثلاً `default-information originate metric-type 1`، فتضاف التكلفة الداخلية ويختار كل راوتر الأقرب.</details>
6. غيّرت `distance ospf external 200` على R1. هل يتغير اختياره بين مسارين E2 من OSPF؟
   <details><summary>الإجابة</summary>لا. المسافة الإدارية تقارن بين مصادر مختلفة فقط؛ قد يجعل ذلك مساراً ثابتاً أو من بروتوكول آخر يتقدم، لكن اختيار OSPF الداخلي بين مساريه لا يتغير.</details>

#### اللابات وبنك الأسئلة

- لا يوجد في المستودع لاب مربوط بهذا الموضوع وحده؛ أقرب لاب هو [لاب ENARSI 01-01: استكشاف أعطال OSPF متعدد المناطق](../../../ccnp-enterprise/enarsi/01-advanced-ospf/labs/enarsi-lab-01-01-ospf-troubleshooting/README.md) — المستوى المتقدم (advanced)، وفيه التلخيص والفلترة التي تؤثر في التفضيل.
- [لاب ENARSI 05-01: إعادة التوزيع المتبادل مع الوسوم وضبط AD](../../../ccnp-enterprise/enarsi/05-route-redistribution/labs/enarsi-lab-05-01-mutual-redistribution/README.md) — مستوى الخبراء (expert)، لأثر E1/E2 والمسافة الإدارية.
- [وحدة ENARSI 01: OSPF المتقدم](../../../ccnp-enterprise/enarsi/01-advanced-ospf/README.md) للشرح الكامل بالإنجليزية.
- [الموضوع 1.10.c في هذا الفصل](#topic-1.10.c) لأنواع LSA والمناطق.

<a id="topic-1.11.a"></a>
### 1.11.a — عائلات العناوين في BGP (Address families (IPv4, IPv6))

#### الشرح

يندرج هذا الموضوع تحت الهدف 1.11 «استكشاف أعطال BGP الداخلي والخارجي، للبث الأحادي (Unicast) وVRF-Lite» (Troubleshoot BGP (Internal and External, unicast, and VRF-Lite)). BGP الأصلي (RFC 4271) صُمم لنقل بادئات IPv4 فقط. ثم جاءت **امتدادات BGP متعددة البروتوكولات (MP-BGP — RFC 4760)** فأضافت مفهوم **عائلة العناوين** حتى يحمل الجلسة الواحدة أنواعاً مختلفة من المعلومات: IPv4 Unicast، وIPv6 Unicast، وVPNv4 (لـ MPLS L3VPN، الموضوع 2.2)، وIPv4 Multicast وغيرها.

**كيف يعمل؟** تُعرَّف كل عائلة بزوج من المعرّفين: **AFI (Address Family Identifier)** وقيمته 1 لـ IPv4 و2 لـ IPv6، و**SAFI (Subsequent AFI)** وقيمته 1 لـ Unicast و2 لـ Multicast و128 لـ MPLS VPN. عند فتح الجلسة يعلن كل طرف في رسالة **Open** قدرة (Capability) «متعدد البروتوكولات» لكل عائلة يريدها، ولا تُتبادل عائلة إلا إذا أعلنها **الطرفان**. ثم تُحمل البادئات في سمتين جديدتين داخل رسائل Update: **MP_REACH_NLRI** للبادئات المتاحة مع العنوان التالي الخاص بالعائلة، و**MP_UNREACH_NLRI** للبادئات المسحوبة. وهذا مهم: **نوع عناوين الجلسة (Transport) مستقل عن العائلة المنقولة**؛ يمكن نقل بادئات IPv6 فوق جلسة TCP بين عنواني IPv4، والعكس.

**بنية الإعداد في IOS:**

- `router bgp <ASN>` ثم `neighbor <addr> remote-as <ASN>` يعرّف الجار على المستوى العام (العنوان، والـ AS، والمؤقتات، والمصادقة، و`update-source`، و`ebgp-multihop`).
- داخل `address-family ipv4 unicast` أو `address-family ipv6 unicast` تُفعَّل العائلة للجار بـ `neighbor <addr> activate`، وتوضع السياسات الخاصة بالعائلة: `network`، و`redistribute`، و`route-map`، و`next-hop-self`، و`route-reflector-client`، و`soft-reconfiguration`.
- **سلوك افتراضي مهم:** IOS يفعّل عائلة IPv4 Unicast تلقائياً لكل جار يُعرَّف، حتى لجيران IPv6. لذلك يُفضل الأمر `no bgp default ipv4-unicast` ثم تفعيل كل عائلة صراحة؛ وإلا قد تجد جار IPv6 يحاول تبادل IPv4.

**العنوان التالي في IPv6 (Next hop):** عندما تُنقل بادئات IPv6 عبر جلسة IPv4، يحتاج MP_REACH_NLRI عنوان IPv6 تالياً. إن لم يُحدد، يضع IOS عنواناً على شكل **IPv4-mapped** (مثل `::FFFF:192.0.2.1`)، وهو غير قابل للوصول، فتصبح البادئات **غير صالحة** ولا تُختار. الحل إما جلسة IPv6 مستقلة لعائلة IPv6 (الأسلوب الأوضح والأكثر شيوعاً)، أو route-map صادر بـ `set ipv6 next-hop <global-address>`. وعلى جلسات IPv6 بين جيران مباشرين يُرسل العنوان العام وعنوان Link-local معاً.

**VRF-Lite وعائلة IPv4 لـ VRF:** الهدف الأب يذكر VRF-Lite صراحة. في VRF-Lite تُفصل جداول التوجيه بالـ VRF دون MPLS، ويمكن تشغيل جلسة BGP داخل كل VRF بالقسم `address-family ipv4 vrf <name>` (يحتاج IOS وجود `rd` في تعريف الـ VRF حتى يقبل هذا القسم في كثير من الإصدارات). الجار في هذا القسم يُتبادل معه داخل جدول الـ VRF فقط، فتظهر بادئاته في `show bgp vpnv4 unicast vrf <name>` أو `show ip bgp vpnv4 vrf <name>`، وفي `show ip route vrf <name>`.

| العائلة | AFI/SAFI | أوامر العرض |
|---|---|---|
| IPv4 Unicast | 1/1 | `show bgp ipv4 unicast summary` أو `show ip bgp summary` |
| IPv6 Unicast | 2/1 | `show bgp ipv6 unicast summary` |
| IPv4 Unicast داخل VRF | 1/1 مع الجار داخل الـ VRF | `show bgp vpnv4 unicast vrf CUST summary` |
| VPNv4 (MPLS L3VPN) | 1/128 | `show bgp vpnv4 unicast all` |

```mermaid
sequenceDiagram
    participant R1 as "R1 AS 65001"
    participant R2 as "R2 AS 65002"
    R1->>R2: "TCP SYN إلى المنفذ 179"
    R1->>R2: "Open: Capabilities = IPv4 Unicast، IPv6 Unicast، 4-byte AS، Route Refresh"
    R2->>R1: "Open: Capabilities = IPv6 Unicast، 4-byte AS، Route Refresh"
    Note over R1,R2: "العائلة المشتركة فقط تُفعَّل: IPv6 Unicast"
    R2->>R1: "Update: MP_REACH_NLRI (AFI 2، SAFI 1) + Next hop IPv6"
```

#### مثال عملي

R1 (AS 65001) وR2 (AS 65002) بجلستين منفصلتين: IPv4 بين `198.51.100.1` و`198.51.100.2`، وIPv6 بين `2001:db8:12::1` و`2001:db8:12::2`.

```text
R1(config)# router bgp 65001
R1(config-router)#  bgp router-id 10.255.0.1
R1(config-router)#  no bgp default ipv4-unicast
R1(config-router)#  neighbor 198.51.100.2 remote-as 65002
R1(config-router)#  neighbor 2001:db8:12::2 remote-as 65002
R1(config-router)#  address-family ipv4 unicast
R1(config-router-af)#   network 10.10.0.0 mask 255.255.0.0
R1(config-router-af)#   neighbor 198.51.100.2 activate
R1(config-router-af)#  exit-address-family
R1(config-router)#  address-family ipv6 unicast
R1(config-router-af)#   network 2001:db8:10::/48
R1(config-router-af)#   neighbor 2001:db8:12::2 activate
R1(config-router-af)#  exit-address-family
```

التحقق (مخرجات تمثيلية):

```text
R1# show bgp ipv6 unicast summary
BGP router identifier 10.255.0.1, local AS number 65001
Neighbor        V           AS MsgRcvd MsgSent   TblVer  InQ OutQ Up/Down  State/PfxRcd
2001:DB8:12::2  4        65002      14      15        4    0    0 00:09:41        2

R1# show bgp ipv6 unicast 2001:db8:20::/48
BGP routing table entry for 2001:DB8:20::/48, version 4
Paths: (1 available, best #1, table default)
  65002
    2001:DB8:12::2 (FE80::2) from 2001:DB8:12::2 (10.255.0.2)
      Origin IGP, metric 0, localpref 100, valid, external, best
```

لاحظ أن العنوان التالي يظهر بالعنوان العام وبجانبه Link-local. لو فعّلت عائلة IPv6 على الجار `198.51.100.2` (جلسة IPv4) دون route-map للعنوان التالي، لظهر العنوان التالي `::FFFF:198.51.100.2` ولما وُصفت البادئة بأنها `best`.

مثال VRF-Lite مختصر:

```text
R1(config)# vrf definition CUST
R1(config-vrf)#  rd 65001:10
R1(config-vrf)#  address-family ipv4
R1(config)# router bgp 65001
R1(config-router)#  address-family ipv4 vrf CUST
R1(config-router-af)#   neighbor 172.16.10.2 remote-as 65010
R1(config-router-af)#   neighbor 172.16.10.2 activate
```

#### الأخطاء الشائعة

- **نسيان `neighbor activate`** داخل العائلة بعد `no bgp default ipv4-unicast`؛ تبقى الجلسة قائمة لكن `PfxRcd` لا يظهر للعائلة أو يظهر الجار في حالة غير مفعلة.
- **وضع `network` لبادئة IPv6 تحت عائلة IPv4** أو العكس؛ كل `network` يتبع عائلته.
- **نقل IPv6 فوق جلسة IPv4 دون ضبط العنوان التالي** فتصبح البادئات غير صالحة.
- **وضع سياسة جار في المكان الخطأ**: `route-map` و`next-hop-self` و`soft-reconfiguration` داخل العائلة، بينما `update-source` و`password` و`ebgp-multihop` على المستوى العام.
- **الخلط بين `show ip bgp` وعائلة IPv6**؛ استخدم `show bgp ipv6 unicast`.
- **تعريف جار VRF في القسم العام** بدل `address-family ipv4 vrf`، فيبحث الراوتر عنه في الجدول العام ولا يصل إليه.

#### استكشاف الأعطال

1. `show bgp <afi> unicast summary`: هل الجار ظاهر في العائلة المطلوبة؟ وهل العمود الأخير رقم (بادئات) أم حالة (Idle/Active)؟
2. `show bgp <afi> unicast neighbors <addr>`: قسم `Neighbor capabilities` يبين العائلات المعلنة والمستلمة (`advertised and received`)؛ عائلة معلنة من طرف واحد لن تعمل.
3. `show running-config | section router bgp`: تأكد من `activate` تحت العائلة الصحيحة.
4. `show bgp ipv6 unicast <prefix>`: افحص العنوان التالي وهل هو قابل للوصول (`inaccessible` تعني غير صالح).
5. لـ VRF-Lite: `show bgp vpnv4 unicast vrf <name> summary` و`ping vrf <name> <addr>` للتحقق من الوصول داخل الـ VRF.
6. بعد إضافة عائلة لجار قائم قد تُعاد الجلسة (حسب الإصدار)؛ خطط لنافذة صيانة.

#### نقاط مهمة للامتحان

- MP-BGP (RFC 4760) يضيف عائلات العناوين عبر AFI/SAFI وسمتي MP_REACH_NLRI وMP_UNREACH_NLRI.
- العائلة لا تعمل إلا إذا أعلنها الطرفان في Open (Capability).
- IOS يفعّل IPv4 Unicast تلقائياً لكل جار؛ `no bgp default ipv4-unicast` يلغي ذلك.
- نوع عناوين جلسة TCP مستقل عن العائلة؛ نقل IPv6 فوق IPv4 يحتاج عنواناً تالياً IPv6 صالحاً.
- السياسات الخاصة بالبادئات داخل `address-family`، وخصائص الجلسة على المستوى العام.
- BGP داخل VRF-Lite يُضبط بـ `address-family ipv4 vrf <name>`.

#### أسئلة مراجعة

1. جار IPv6 يظهر في `show bgp ipv6 unicast summary` بحالة `Established` لكن دون أي بادئة مستلمة، والجار يعلن بادئات. ماذا تفحص؟
   <details><summary>الإجابة</summary>هل فُعّلت العائلة على الطرفين (`neighbor activate` تحت `address-family ipv6 unicast`)؟ افحص `Neighbor capabilities` في `show bgp ipv6 unicast neighbors`، ثم أي فلترة واردة.</details>
2. ما معنى AFI=2 وSAFI=1؟
   <details><summary>الإجابة</summary>عائلة IPv6 Unicast.</details>
3. بادئات IPv6 مستلمة عبر جلسة IPv4 تظهر بعنوان تالٍ `::FFFF:203.0.113.1` وليست best. لماذا وما الحل؟
   <details><summary>الإجابة</summary>العنوان IPv4-mapped غير قابل للوصول في جدول IPv6. الحل route-map صادر على الجار المرسل بـ `set ipv6 next-hop <global IPv6>`، أو جلسة IPv6 مستقلة.</details>
4. لماذا يُنصح بـ `no bgp default ipv4-unicast` في شبكة ثنائية المكدس؟
   <details><summary>الإجابة</summary>لأن IOS يفعّل IPv4 Unicast لكل جار جديد تلقائياً، حتى لجيران IPv6، فيتبادل عائلات غير مقصودة. الأمر يجعل كل عائلة تُفعَّل صراحة.</details>
5. عرّفت جار PE-CE في VRF اسمه CUST على المستوى العام لـ `router bgp`، والجلسة في حالة Active. لماذا؟
   <details><summary>الإجابة</summary>الجار معرّف في الجدول العام، فيحاول الراوتر الوصول إليه عبر جدول التوجيه العام بينما العنوان موجود في الـ VRF. يجب تعريفه تحت `address-family ipv4 vrf CUST`.</details>

#### اللابات وبنك الأسئلة

- لا يوجد في المستودع لاب مربوط بهذا الموضوع تحديداً؛ أقرب لاب هو [لاب ENARSI 08-01: VRF-Lite مع عناوين متداخلة وMPLS L3VPN مع MP-BGP VPNv4](../../../ccnp-enterprise/enarsi/08-vrf-and-mp-bgp/labs/enarsi-lab-08-01-vrf-lite-and-l3vpn/README.md) — المستوى المتقدم (advanced).
- [لاب ENARSI 03-01: اختيار المسار في BGP لمؤسسة مزدوجة الاتصال](../../../ccnp-enterprise/enarsi/03-bgp-policy-and-path-selection/labs/enarsi-lab-03-01-bgp-path-selection/README.md) — المستوى المتقدم (advanced).
- [وحدة ENARSI 03: سياسات BGP واختيار المسار](../../../ccnp-enterprise/enarsi/03-bgp-policy-and-path-selection/README.md) و[وحدة ENARSI 08: VRF وMP-BGP](../../../ccnp-enterprise/enarsi/08-vrf-and-mp-bgp/README.md).
- [eBGP لاتصال فرع بمزود واحد في كتاب CCNA (الجزء القديم)](../ccna-200-301-v1.1/L2-legacy-routing.md#legacy-ebgp-single-homed).

<a id="topic-1.11.b"></a>
### 1.11.b — علاقات الجوار والمصادقة في BGP (Neighbor relationship and authentication (next-hop, mulithop, 4-byte AS, private AS, route refresh, synchronization, operation, peer group, states and timers))

#### الشرح

ضمن الهدف 1.11 «استكشاف أعطال BGP الداخلي والخارجي وVRF-Lite»، هذا الموضوع هو الأوسع في BGP لأنه يجمع كل ما يلزم لتقوم الجلسة وتبقى قائمة وتنقل بادئات قابلة للاستخدام. سنمر على كل بند في نص الموضوع.

**التشغيل (Operation):** BGP بروتوكول **متجه المسار (Path-vector)** يعمل فوق **TCP المنفذ 179**، فلا يكتشف جيرانه تلقائياً؛ كل جار يُعرَّف يدوياً بـ `neighbor <ip> remote-as <asn>`. إذا تطابق `remote-as` مع رقم AS المحلي فالجلسة **iBGP**، وإلا فهي **eBGP**. أنواع الرسائل: **Open** (الإصدار وAS والـ Hold time وRouter ID والقدرات)، و**Update** (بادئات وسماتها أو سحبها)، و**Keepalive** (الحفاظ على الجلسة)، و**Notification** (خطأ يغلق الجلسة مع رمز وسبب)، و**Route-Refresh**. منع الحلقات في eBGP يتم بسمة **AS_PATH**: الراوتر يرفض أي بادئة تحمل رقم AS الخاص به. وفي iBGP لا يتغير AS_PATH، لذلك توجد قاعدة **أفق iBGP المنقسم (iBGP split horizon)**: البادئة المتعلمة من جار iBGP لا تُعلن لجار iBGP آخر، ومن هنا الحاجة إلى شبكة كاملة (Full mesh) أو عاكس مسارات (الموضوع 1.11.d).

**الحالات (States):**

| الحالة | المعنى | دلالة التوقف عندها |
|---|---|---|
| Idle | لا محاولة اتصال، أو انتظار بعد خطأ | لا مسار إلى الجار، أو الجار مغلق إدارياً `(Admin)`، أو بادئات تجاوزت `maximum-prefix` `(PfxCt)` |
| Connect | محاولة فتح TCP جارية | — |
| Active | فشل TCP ويعيد المحاولة | الجار لا يرد: `remote-as` خاطئ في الطرف الآخر، أو عنوان مصدر غير متوقع، أو ACL تمنع 179، أو الطرف الآخر لا يعرّفنا |
| OpenSent | أرسل Open وينتظر | — |
| OpenConfirm | استلم Open مقبولة وينتظر Keepalive | — |
| Established | الجلسة قائمة وتُتبادل Updates | العمود الأخير في summary يعرض عدد البادئات |

التوقف المتكرر بين Active وIdle هو أشهر علامة على مشكلة اتصال TCP أو عدم تطابق الإعداد. وعدم تطابق رقم AS يُكتشف في Open فيرسل الطرف Notification «Bad Peer AS» وتعود الجلسة إلى Idle.

**المؤقتات (Timers):** الافتراضي في IOS **Keepalive 60 ثانية وHold 180 ثانية**. تُتفاوض قيمة Hold في Open ويُستخدم **الأصغر** بين الطرفين، ثم يُشتق Keepalive ثلث Hold المتفق عليه (أو القيمة المضبوطة إن كانت أصغر). Hold بقيمة 0 يعني تعطيل الكشف، وإلا فأقل قيمة مقبولة 3 ثوانٍ. الإعداد عاماً `timers bgp <keepalive> <hold>` أو لكل جار `neighbor <ip> timers <keepalive> <hold>`. للتقارب السريع يُفضّل **BFD** (`neighbor <ip> fall-over bfd`) بدل خفض المؤقتات كثيراً.

**المصادقة (Authentication):** BGP يعتمد على **مصادقة TCP MD5 (RFC 2385)** بالأمر `neighbor <ip> password <key>`؛ كل مقطع TCP يحمل بصمة MD5. إذا اختلفت الكلمة أو وُجدت على طرف فقط، لا يكتمل TCP وتبقى الجلسة Active، ويظهر في السجل تحذير `%TCP-6-BADAUTH` عن بصمة MD5 غير صالحة أو مفقودة. الإصدارات الأحدث تدعم **TCP-AO (RFC 5925)** بسلسلة مفاتيح (حسب الإصدار). تغيير كلمة المرور على جلسة قائمة لا يسقطها فوراً، لكنها تسقط عند انتهاء Hold إذا لم يُغيّر الطرف الآخر.

**العنوان التالي (Next-hop):** قاعدة BGP الأساسية: **eBGP يغيّر العنوان التالي إلى عنوانه**، و**iBGP يمرره دون تغيير**. فالراوتر الداخلي يستلم بادئة خارجية عنوانها التالي هو عنوان الجار الخارجي، فإن لم يكن له مسار إليه (عبر IGP) تُعد البادئة **غير قابلة للوصول (inaccessible)** ولا تُختار. الحلان: `neighbor <ibgp-peer> next-hop-self` على راوتر الحافة، أو إعلان شبكة الربط الخارجية في IGP (كواجهة Passive). وعلى الشبكات متعددة الوصول قد يحتفظ eBGP بالعنوان التالي الأصلي إذا كان في الشبكة نفسها (Third-party next hop).

**التعدد القفزي (Multihop):** حزم eBGP تُرسل افتراضياً بـ **TTL = 1**، ويفترض IOS أن الجار متصل مباشرة. عند الربط بين عناوين Loopback يلزم: `neighbor <ip> update-source Loopback0` (ليكون عنوان المصدر هو المتوقع لدى الطرف الآخر)، و`neighbor <ip> ebgp-multihop <ttl>` (مثلاً 2)، ومسار ثابت أو IGP إلى Loopback الجار. البديل لجارين متصلين مباشرة بين Loopbacks هو `neighbor <ip> disable-connected-check`. وفي iBGP يكون TTL عالياً أصلاً، لكن `update-source` ضروري عند الربط بالـ Loopback وإلا رُفض الاتصال لأن عنوانه المصدر غير معرّف لدى الجار. أما **GTSM** (`neighbor <ip> ttl-security hops <n>`) فيرسل TTL=255 ويرفض ما هو أقل من الحد، ولا يجتمع مع `ebgp-multihop`.

**AS بطول 4 بايت (4-byte AS — RFC 6793):** المدى الأصلي 16 بتاً (1–65535)، والموسع 32 بتاً (حتى 4294967295). يُكتب بصيغة **asplain** (مثل `4200000010`) أو **asdot** (مثل `64086.59914`)، والتحويل بالأمر `bgp asnotation dot`. القدرة تُعلن في Open؛ ومع جار قديم لا يدعمها يوضع الرقم المحجوز **AS_TRANS = 23456** في AS_PATH، ويُنقل المسار الحقيقي في سمة AS4_PATH.

**AS الخاص (Private AS):** المدى **64512–65534** (16 بت) و**4200000000–4294967294** (32 بت) للاستخدام الداخلي فقط، مثل عملاء متعددي الاتصال بمزود واحد. يجب ألا تظهر في الإنترنت، فيزيلها المزود بـ `neighbor <ip> remove-private-as` (ولها خيارات `all` و`replace-as` حسب الإصدار). وفي iBGP لا معنى لإزالتها.

**تحديث المسارات (Route refresh — RFC 2918):** بعد تغيير سياسة واردة يجب إعادة تقييم البادئات. `clear ip bgp <ip>` (Hard reset) يسقط الجلسة، فهو مزعج. البديل **Soft reset**: `clear ip bgp <ip> soft in` يطلب من الجار إعادة الإرسال عبر رسالة Route-Refresh إذا أعلن الطرفان هذه القدرة، و`clear ip bgp <ip> soft out` يعيد إرسال ما لدينا. وقبل وجود هذه القدرة كان الحل `neighbor <ip> soft-reconfiguration inbound` الذي يحتفظ بنسخة غير مفلترة من كل ما يصل (Adj-RIB-In) فيستهلك ذاكرة، لكنه يسمح بـ `show ip bgp neighbors <ip> received-routes`.

**المزامنة (Synchronization):** قاعدة قديمة تقول: لا تستخدم بادئة متعلمة من iBGP ولا تعلنها لجار eBGP حتى تتعلمها من IGP أيضاً، لتجنب الثقوب السوداء في AS لا يشغل BGP على كل راوتراته. هي **معطلة افتراضياً** منذ IOS 12.2(8)T، وأُزيل الأمر من الإصدارات الحديثة، والتصميم الحديث يعتمد على شبكة iBGP كاملة أو عاكس مسارات أو MPLS. إن صادفتها مفعلة في إصدار قديم فسترى بادئات iBGP صالحة لكنها غير مثبتة بسبب عدم المزامنة.

**مجموعات الجيران (Peer group):** تجمع جيراناً بسياسات صادرة متطابقة: `neighbor SPOKES peer-group` ثم إعداد المجموعة (remote-as، update-source، route-map) ثم `neighbor <ip> peer-group SPOKES`. فائدتها تبسيط الإعداد وتقليل الحساب لأن التحديث يُبنى مرة للمجموعة. في IOS الحديث تتكون **مجموعات التحديث (Update groups)** تلقائياً، ويوجد بديل مرن هو **قوالب الجيران (Peer templates)** للجلسة والسياسة. تذكر أن الجار يرث إعداد المجموعة، وأي إعداد صادر مختلف لعضو واحد يناقض فكرة المجموعة.

```mermaid
stateDiagram-v2
    Idle --> Connect: "Start"
    Connect --> OpenSent: "اكتمل TCP"
    Connect --> Active: "فشل TCP"
    Active --> OpenSent: "اكتمل TCP"
    Active --> Idle: "خطأ أو انتهاء المؤقت"
    OpenSent --> OpenConfirm: "Open مقبولة"
    OpenSent --> Idle: "Notification (AS خاطئ مثلاً)"
    OpenConfirm --> Established: "Keepalive"
    Established --> Idle: "Hold انتهى أو Notification"
```

#### مثال عملي

R1 (AS 65001) يربط بمزود R2 (AS 65002) بين Loopbacks، مع مصادقة، وR1 يعلن إلى جاره الداخلي R3 مع `next-hop-self`.

```text
R1(config)# ip route 10.255.0.2 255.255.255.255 198.51.100.2
R1(config)# router bgp 65001
R1(config-router)#  bgp router-id 10.255.0.1
R1(config-router)#  neighbor 10.255.0.2 remote-as 65002
R1(config-router)#  neighbor 10.255.0.2 update-source Loopback0
R1(config-router)#  neighbor 10.255.0.2 ebgp-multihop 2
R1(config-router)#  neighbor 10.255.0.2 password CHANGE_ME_LAB_ONLY
R1(config-router)#  neighbor 10.255.0.2 timers 10 30
R1(config-router)#  neighbor IBGP peer-group
R1(config-router)#  neighbor IBGP remote-as 65001
R1(config-router)#  neighbor IBGP update-source Loopback0
R1(config-router)#  neighbor 10.255.0.3 peer-group IBGP
R1(config-router)#  address-family ipv4 unicast
R1(config-router-af)#   neighbor 10.255.0.2 activate
R1(config-router-af)#   neighbor IBGP next-hop-self
R1(config-router-af)#   neighbor 10.255.0.3 activate
```

التحقق (مخرجات تمثيلية):

```text
R1# show ip bgp neighbors 10.255.0.2 | include state|Hold|External|Route refresh|Four-octets
BGP neighbor is 10.255.0.2,  remote AS 65002, external link
  BGP state = Established, up for 00:12:04
  Hold time is 30, keepalive interval is 10 seconds
    Route refresh: advertised and received(new)
    Four-octets ASN Capability: advertised and received
  External BGP neighbor may be up to 2 hops away.

R3# show ip bgp 203.0.113.0
BGP routing table entry for 203.0.113.0/24, version 7
Paths: (1 available, best #1, table default)
  65002
    10.255.0.1 (metric 2) from 10.255.0.1 (10.255.0.1)
      Origin IGP, metric 0, localpref 100, valid, internal, best
```

بدون `next-hop-self` لظهر العنوان التالي على R3 هو `10.255.0.2` (عنوان المزود) وبجانبه `(inaccessible)` إذا لم يعرفه IGP.

#### الأخطاء الشائعة

- **الربط بين Loopbacks دون `update-source`**؛ الطرف الآخر يرى اتصالاً من عنوان غير معرّف فيرفضه، وتبقى الجلسة Active.
- **نسيان `ebgp-multihop`** فتُرسل الحزم بـ TTL=1 ولا تصل إلى Loopback الجار.
- **غياب `next-hop-self`** على راوتر الحافة، فتصبح البادئات الخارجية غير قابلة للوصول داخلياً.
- **كلمة مرور على طرف واحد** أو مختلفة، فتظهر رسائل `BADAUTH` في السجل.
- **`remote-as` خاطئ**: تصل الجلسة إلى OpenSent ثم تُغلق بـ Notification.
- **تطبيق سياسة جديدة دون Soft reset** فيبدو أن السياسة لا تعمل.
- **إعلان AS خاص إلى الإنترنت** دون `remove-private-as` لدى المزود.
- **Router ID مكرر** بين جارين يمنع الجلسة.

#### استكشاف الأعطال

1. `show ip bgp summary` (أو `show bgp ipv4 unicast summary`): حالة كل جار والمدة وعدد البادئات.
2. إذا كانت Idle/Active: `ping <neighbor> source <update-source>` ثم `telnet <neighbor> 179 /source-interface Loopback0` لاختبار TCP، وافحص ACL والمسار إلى Loopback الجار.
3. `show ip bgp neighbors <ip>`: آخر سبب للإغلاق (`Last reset`)، والمؤقتات المتفق عليها، والقدرات، وTTL المسموح.
4. `show logging | include BGP|BADAUTH`: رسائل Notification وأخطاء المصادقة.
5. `show ip bgp <prefix>`: هل العنوان التالي قابل للوصول؟ وهل البادئة `valid`؟ ثم `show ip route <next-hop>`.
6. `show ip bgp neighbors <ip> advertised-routes` و`routes` (و`received-routes` مع `soft-reconfiguration inbound`) لمقارنة ما أُرسل وما قُبل.
7. `debug ip bgp` في اللاب فقط لرؤية رسائل Open وNotification.

#### نقاط مهمة للامتحان

- BGP فوق TCP 179، وجيرانه يدويون، والحالات: Idle ثم Connect ثم Active ثم OpenSent ثم OpenConfirm ثم Established.
- Keepalive 60 وHold 180 افتراضياً في IOS، والـ Hold المتفق عليه هو الأصغر.
- eBGP يغير العنوان التالي، وiBGP لا يغيره؛ `next-hop-self` يحل ذلك.
- eBGP بـ TTL=1 افتراضياً؛ الربط بين Loopbacks يحتاج `update-source` و`ebgp-multihop` (أو `disable-connected-check`).
- المصادقة TCP MD5 بـ `neighbor password`، وعدم التطابق يبقي الجلسة Active مع رسائل BADAUTH.
- AS الخاص 64512–65534 و4200000000–4294967294، وAS_TRANS هو 23456.
- Soft reset بـ Route-Refresh لا يسقط الجلسة؛ المزامنة معطلة افتراضياً.

#### أسئلة مراجعة

1. جلسة eBGP بين Loopbacks عالقة في Active، وping من Loopback إلى Loopback ينجح. ما الذي ينقص على الأرجح؟
   <details><summary>الإجابة</summary>`neighbor ... ebgp-multihop 2` (أو `disable-connected-check`) لأن TTL الافتراضي 1، وربما `update-source Loopback0` إذا كان الطرف الآخر يتوقع عنوان Loopback مصدراً.</details>
2. R1 يضبط `timers 20 60` وR2 على الافتراضي. ما قيمة Hold المستخدمة؟
   <details><summary>الإجابة</summary>60 ثانية، لأن الأصغر بين 60 و180 هو المعتمد، ويصبح Keepalive 20 ثانية.</details>
3. راوتر داخلي يرى بادئة من iBGP بوصف `(inaccessible)`. ما السبب الأشيع؟
   <details><summary>الإجابة</summary>العنوان التالي هو عنوان الجار الخارجي ولم يُغيّر لأن iBGP لا يغيره، وIGP لا يعرف شبكة الربط. الحل `next-hop-self` على راوتر الحافة أو إعلان شبكة الربط في IGP.</details>
4. مزود يستلم من عميله AS_PATH `64600` ويعيد إعلانه إلى الإنترنت. ما المطلوب؟
   <details><summary>الإجابة</summary>64600 رقم خاص، فيجب على المزود إزالته بـ `neighbor <ip> remove-private-as` نحو جيرانه الخارجيين ليظهر المسار برقم المزود فقط.</details>
5. غيّرت route-map واردة على جار eBGP ولم يتغير شيء. كيف تطبقها دون إسقاط الجلسة؟
   <details><summary>الإجابة</summary>`clear ip bgp <ip> soft in`، الذي يرسل Route-Refresh إذا دعمه الطرفان، أو يستخدم النسخة المحفوظة إذا فُعّل `soft-reconfiguration inbound`.</details>
6. جار قديم لا يدعم 4-byte AS، والراوتر المحلي رقمه 4200000010. ماذا يرى الجار في AS_PATH؟
   <details><summary>الإجابة</summary>يرى AS_TRANS أي 23456 مكان الرقم الحقيقي، ويُنقل المسار الكامل في سمة AS4_PATH الاختيارية العابرة.</details>

#### اللابات وبنك الأسئلة

- [لاب ENCOR 05-01: eBGP متعدد الاتصال وiBGP بين Loopbacks واختيار المسار](../../../ccnp-enterprise/encor/05-bgp/labs/encor-lab-05-01-ebgp-ibgp-path-selection/README.md) — المستوى المتقدم (advanced).
- [لاب ENARSI 03-01: اختيار المسار في BGP لمؤسسة مزدوجة الاتصال](../../../ccnp-enterprise/enarsi/03-bgp-policy-and-path-selection/labs/enarsi-lab-03-01-bgp-path-selection/README.md) — المستوى المتقدم (advanced).
- [لاب ENARSI 10-01: عشر تذاكر استكشاف أعطال متعددة البروتوكولات](../../../ccnp-enterprise/enarsi/10-advanced-troubleshooting/labs/enarsi-lab-10-01-capstone-troubleshooting/README.md) — مستوى الخبراء (expert).
- [وحدة ENARSI 03: سياسات BGP واختيار المسار](../../../ccnp-enterprise/enarsi/03-bgp-policy-and-path-selection/README.md) و[وحدة ENCOR 05: BGP](../../../ccnp-enterprise/encor/05-bgp/README.md).
- [eBGP لاتصال فرع بمزود واحد في كتاب CCNA (الجزء القديم)](../ccna-200-301-v1.1/L2-legacy-routing.md#legacy-ebgp-single-homed).

<a id="topic-1.11.c"></a>
### 1.11.c — تفضيل المسارات في BGP (Path preference (attributes and best-path))

#### الشرح

ضمن الهدف 1.11 «استكشاف أعطال BGP»، يشرح هذا الموضوع كيف يختار BGP **أفضل مسار (Best path)** واحداً لكل بادئة من بين المسارات التي استلمها، وكيف تؤثر **السمات (Attributes)** في هذا الاختيار. BGP لا يستخدم «مقياساً» واحداً كـ OSPF، بل سلسلة خطوات مرتبة؛ تُقارن الخطوة التالية فقط عند تعادل كل ما قبلها.

**تصنيف السمات:** تنقسم سمات المسار (Path attributes) إلى أربع فئات:

- **معروفة إلزامية (Well-known mandatory):** يجب أن يفهمها كل راوتر وأن توجد في كل Update: **ORIGIN** و**AS_PATH** و**NEXT_HOP**.
- **معروفة اختيارية التضمين (Well-known discretionary):** يفهمها الجميع لكنها قد لا تُرسل: **LOCAL_PREF** (داخل iBGP فقط) و**ATOMIC_AGGREGATE**.
- **اختيارية عابرة (Optional transitive):** تُمرر حتى لو لم يفهمها الراوتر: **COMMUNITY** و**AGGREGATOR**.
- **اختيارية غير عابرة (Optional non-transitive):** **MULTI_EXIT_DISC (MED)** وORIGINATOR_ID وCLUSTER_LIST.
- **Weight** ليست سمة BGP قياسية، بل قيمة **خاصة بسيسكو ومحلية للراوتر** لا تُرسل لأي جار.

**شروط الأهلية قبل المقارنة:** المسار يجب أن يكون **صالحاً (valid)**: العنوان التالي قابل للوصول في جدول التوجيه، ولا يوجد رقم AS المحلي في AS_PATH، ولم تُرفضه سياسة واردة، (وفي الإصدارات القديمة مع المزامنة: متزامن مع IGP).

**خوارزمية الاختيار في IOS (بالترتيب):**

| # | المعيار | الأفضل | ملاحظات |
|---|---|---|---|
| 1 | Weight | الأعلى | محلي، الافتراضي 0، و32768 للمسارات المنشأة محلياً |
| 2 | LOCAL_PREF | الأعلى | الافتراضي 100، يُتبادل داخل AS فقط |
| 3 | منشأ محلياً | المحلي | `network` أو `redistribute` أو `aggregate-address` |
| 4 | طول AS_PATH | الأقصر | AS_SET يُحسب 1؛ يُتجاهل بـ `bgp bestpath as-path ignore` |
| 5 | ORIGIN | IGP ثم EGP ثم Incomplete | `i` و`e` و`?` |
| 6 | MED | الأقل | يُقارن افتراضياً فقط بين مسارات من AS الجار نفسه |
| 7 | eBGP على iBGP | eBGP | — |
| 8 | تكلفة IGP إلى العنوان التالي | الأقل | «Hot potato» |
| 9 | Multipath | — | إن فُعّل `maximum-paths` تُثبّت عدة مسارات، ويبقى واحد best |
| 10 | أقدم مسار eBGP | الأقدم | للاستقرار؛ يُتجاوز بـ `bgp bestpath compare-routerid` |
| 11 | Router ID للجار | الأقل | أو ORIGINATOR_ID عند وجود عاكس |
| 12 | طول CLUSTER_LIST | الأقصر | مع عواكس المسارات |
| 13 | عنوان الجار | الأقل | الكاسر الأخير |

**ملاحظات تفصيلية مهمة:**

- **Weight مقابل LOCAL_PREF:** Weight يؤثر في راوتر واحد فقط، وLOCAL_PREF ينتشر داخل AS فيوحد قرار **الخروج** لكل راوترات المؤسسة. لذلك لسياسة «اخرج عبر المزود A» استخدم LOCAL_PREF على الوارد من A.
- **AS_PATH وMED** يؤثران في **الدخول**: تطيل AS_PATH (Prepend) أو تضبط MED في ما ترسله للجار حتى يفضل الطرف الآخر مساراً معيناً للوصول إليك. MED يُعد «تلميحاً» لجار متصل بك بأكثر من رابط، ولا يُقارن بين مسارات من AS مختلفة إلا بـ `bgp always-compare-med`. والمسار بلا MED يُعامل كأن قيمته 0 (الأفضل) ما لم يُضبط `bgp bestpath med missing-as-worst`.
- **ORIGIN:** `i` للبادئات بـ `network`، و`?` للمعاد توزيعها، و`e` تاريخي من بروتوكول EGP القديم.
- **eBGP على iBGP:** عند تعادل كل ما سبق يفضّل المسار الخارجي، لأن الحركة تخرج فوراً.
- **Multipath:** `maximum-paths <n>` لـ eBGP و`maximum-paths ibgp <n>` لـ iBGP، ويشترط تطابق السمات حتى الخطوة 8 (وتطابق AS_PATH في الغالب).

**المسافة الإدارية:** eBGP **20**، وiBGP **200**، والمسارات المحلية (aggregate) 200. أي أن مسار iBGP يخسر أمام OSPF (110) لو تعلّم الراوتر البادئة نفسها من البروتوكولين، وهذا قد يكون مقصوداً أو سبب عطل. وأمر `network ... backdoor` يجعل مسار eBGP بمسافة 200 ليُفضَّل IGP عليه.

```mermaid
flowchart TD
    A["مسارات صالحة للبادئة"] --> W{"Weight الأعلى"}
    W -- "تعادل" --> L{"LOCAL_PREF الأعلى"}
    L -- "تعادل" --> O{"منشأ محلياً؟"}
    O -- "تعادل" --> P{"AS_PATH الأقصر"}
    P -- "تعادل" --> G{"ORIGIN: i ثم e ثم ?"}
    G -- "تعادل" --> M{"MED الأقل (نفس AS الجار)"}
    M -- "تعادل" --> E{"eBGP قبل iBGP"}
    E -- "تعادل" --> I{"أقل تكلفة IGP إلى NEXT_HOP"}
    I -- "تعادل" --> T["الأقدم eBGP ثم أقل Router ID ثم أقل عنوان جار"]
```

#### مثال عملي

مؤسسة AS 65001 لها راوتر حافة R1 متصل بالمزود ISP-A (AS 65010) وR2 متصل بـ ISP-B (AS 65020)، والراوتر الداخلي R3 يستلم من الاثنين عبر iBGP. البادئة `203.0.113.0/24` تأتي من A بمسار `65010 65100` ومن B بمسار `65020 65100`.

حالة ابتدائية على R3 (مخرجات تمثيلية):

```text
R3# show ip bgp 203.0.113.0
BGP routing table entry for 203.0.113.0/24, version 12
Paths: (2 available, best #2, table default)
  65020 65100
    10.255.0.2 (metric 3) from 10.255.0.2 (10.255.0.2)
      Origin IGP, metric 0, localpref 100, valid, internal
  65010 65100
    10.255.0.1 (metric 2) from 10.255.0.1 (10.255.0.1)
      Origin IGP, metric 0, localpref 100, valid, internal, best
```

التحليل: Weight 0 للاثنين، LOCAL_PREF 100 للاثنين، لا أحد منشأ محلياً، طول AS_PATH 2 للاثنين، ORIGIN `i` للاثنين، MED لا يُقارن (AS مختلفة)، كلاهما iBGP، ثم **تكلفة IGP**: 2 إلى R1 مقابل 3 إلى R2، ففاز المسار عبر R1.

المطلوب جعل ISP-B هو المخرج الأساسي لكل المؤسسة. على R2:

```text
R2(config)# route-map FROM-ISPB permit 10
R2(config-route-map)#  set local-preference 200
R2(config)# router bgp 65001
R2(config-router)#  address-family ipv4 unicast
R2(config-router-af)#   neighbor 192.0.2.1 route-map FROM-ISPB in
R2# clear ip bgp 192.0.2.1 soft in
```

بعدها على R3:

```text
R3# show ip bgp | begin Network
     Network          Next Hop            Metric LocPrf Weight Path
 * i 203.0.113.0      10.255.0.1               0    100      0 65010 65100 i
 *>i                  10.255.0.2               0    200      0 65020 65100 i
```

حُسم القرار في الخطوة 2 (LOCAL_PREF) قبل الوصول إلى تكلفة IGP. ولو استخدمت `weight` على R2 فقط لتغير قرار R2 وحده، وبقي R3 يخرج عبر R1. أما للتأثير في الحركة **الداخلة** من الإنترنت فيُستخدم Prepend نحو ISP-A (الموضوع 1.11.e).

#### الأخطاء الشائعة

- **استخدام Weight لسياسة على مستوى المؤسسة**؛ هو محلي للراوتر.
- **ضبط LOCAL_PREF في اتجاه صادر نحو جار eBGP**؛ لا يُرسل خارج AS فلا أثر له هناك.
- **توقع أن MED يُقارن بين مزودين مختلفين** دون `bgp always-compare-med`.
- **نسيان أن المسار غير الصالح لا يدخل المقارنة أصلاً** (العنوان التالي غير قابل للوصول).
- **نسيان Soft reset** بعد تغيير السياسة.
- **الخلط بين اتجاهي التأثير**: LOCAL_PREF وWeight للخروج، وAS_PATH prepend وMED للدخول.
- **مفاجأة AD**: مسار iBGP بمسافة 200 يخسر أمام مسار IGP للبادئة نفسها.

#### استكشاف الأعطال

1. `show ip bgp <prefix>`: كل المسارات المتاحة، وأيها `best`، وأسباب عدم صلاحية أي مسار. بعض إصدارات IOS XE تعرض أيضاً سبب خسارة كل مسار في المخرجات نفسها (حسب الإصدار).
2. قارن المسارات خطوة خطوة بالترتيب أعلاه، وتوقف عند أول اختلاف.
3. `show ip bgp neighbors <ip> routes` للتأكد من تطبيق route-map (قيم LocPrf وWeight وMetric).
4. `show route-map <name>`: عدد المطابقات لكل تسلسل.
5. `show ip route <prefix>`: هل المسار المثبت من BGP فعلاً أم من بروتوكول آخر بمسافة أقل؟
6. `show ip bgp` مع رموز الحالة: `*` صالح، و`>` الأفضل، و`i` تعلم من iBGP، و`r` فشل تثبيت RIB (RIB-failure، غالباً لوجود مسار بمسافة أفضل)، و`s` مكبوت بالتلخيص.

#### نقاط مهمة للامتحان

- الترتيب المختصر: Weight، LOCAL_PREF، محلي، AS_PATH، ORIGIN، MED، eBGP/iBGP، تكلفة IGP، الأقدم، Router ID، CLUSTER_LIST، عنوان الجار.
- Weight الأعلى أفضل، وافتراضيه 0 (و32768 للمحلي)، وهو خاص بسيسكو ومحلي للراوتر.
- LOCAL_PREF الأعلى أفضل، وافتراضيه 100، ويُتبادل داخل AS فقط.
- MED الأقل أفضل، ويُقارن افتراضياً بين مسارات من AS الجار نفسه فقط.
- ORIGIN: `i` أفضل من `e` أفضل من `?`.
- AD: eBGP 20 وiBGP 200.
- LOCAL_PREF وWeight يتحكمان في الحركة الخارجة، وAS_PATH prepend وMED في الحركة الداخلة.

#### أسئلة مراجعة

1. مساران للبادئة نفسها: الأول Weight 0 وLOCAL_PREF 300، والثاني Weight 100 وLOCAL_PREF 100. أيهما يُختار؟
   <details><summary>الإجابة</summary>الثاني، لأن Weight يُقارن أولاً والأعلى يفوز، قبل الوصول إلى LOCAL_PREF.</details>
2. مساران من مزودين مختلفين، الأول MED 50 وAS_PATH بطول 3، والثاني MED 500 وAS_PATH بطول 2. أيهما يُختار مع الإعدادات الافتراضية؟
   <details><summary>الإجابة</summary>الثاني، لأن طول AS_PATH يُقارن قبل MED. وMED لن يُقارن أصلاً لأن المسارين من AS مختلفين.</details>
3. تريد أن تخرج كل حركة المؤسسة عبر راوتر الحافة R2. هل يكفي `weight 500` على R2؟
   <details><summary>الإجابة</summary>لا. Weight محلي لـ R2 فقط. الصحيح رفع LOCAL_PREF على البادئات الواردة من مزود R2 لتنتشر القيمة إلى كل راوترات iBGP.</details>
4. يظهر مسار في `show ip bgp` برمز `r>i`. ماذا يعني؟
   <details><summary>الإجابة</summary>المسار الأفضل في BGP (`>`) ومتعلم من iBGP (`i`)، لكنه لم يُثبّت في جدول التوجيه (RIB-failure) لأن مصدراً آخر بمسافة إدارية أقل يملك البادئة نفسها.</details>
5. مساران iBGP متطابقان في كل السمات، والعنوان التالي للأول بتكلفة IGP 20 وللثاني 10. أيهما يُختار؟
   <details><summary>الإجابة</summary>الثاني، لأن أقل تكلفة IGP إلى العنوان التالي تأتي قبل معايير كسر التعادل الأخيرة.</details>
6. ما قيمة ORIGIN لبادئة أُدخلت إلى BGP بـ `redistribute static`؟
   <details><summary>الإجابة</summary>Incomplete (`?`)، وهي الأسوأ في خطوة ORIGIN.</details>

#### اللابات وبنك الأسئلة

- [لاب ENARSI 03-01: اختيار المسار في BGP لمؤسسة مزدوجة الاتصال (Weight وLocal Preference وMED وPrepend وCommunities)](../../../ccnp-enterprise/enarsi/03-bgp-policy-and-path-selection/labs/enarsi-lab-03-01-bgp-path-selection/README.md) — المستوى المتقدم (advanced).
- [لاب ENCOR 05-01: eBGP متعدد الاتصال وiBGP بين Loopbacks واختيار المسار](../../../ccnp-enterprise/encor/05-bgp/labs/encor-lab-05-01-ebgp-ibgp-path-selection/README.md) — المستوى المتقدم (advanced).
- [وحدة ENARSI 03: سياسات BGP واختيار المسار](../../../ccnp-enterprise/enarsi/03-bgp-policy-and-path-selection/README.md) للشرح الكامل بالإنجليزية.
- [الموضوع 1.11.e في هذا الفصل](#topic-1.11.e) لأدوات التلاعب بالمسار.

<a id="topic-1.11.d"></a>
### 1.11.d — عاكس المسارات في BGP (Route reflector (excluding multiple route reflectors, confederations, dynamic peer))

#### الشرح

ضمن الهدف 1.11 «استكشاف أعطال BGP الداخلي والخارجي»، يعالج هذا الموضوع مشكلة توسّع iBGP. ونص الموضوع يستثني صراحة **العواكس المتعددة** و**الاتحادات (Confederations)** و**الجيران الديناميكيين**، فالمطلوب فهم **عاكس واحد** مع عملائه وغير عملائه، وكيف تُمنع الحلقات، وما الأعطال الشائعة.

**المشكلة:** قاعدة **أفق iBGP المنقسم** تمنع الراوتر من إعادة إعلان بادئة تعلّمها من جار iBGP إلى جار iBGP آخر، لأن AS_PATH لا يتغير داخل AS فلا يمكن كشف الحلقة به. النتيجة: يجب أن يكون كل راوتر iBGP جاراً لكل راوتر آخر، أي **شبكة كاملة (Full mesh)** عدد جلساتها **n(n−1)/2**. مع 10 راوترات تحتاج 45 جلسة، ومع 20 راوتراً 190 جلسة، وكل راوتر جديد يتطلب تعديل كل الراوترات.

**الحل: عاكس المسارات (Route Reflector — RFC 4456).** يُسمح لراوتر واحد (RR) بكسر قاعدة الأفق المنقسم بشروط. الراوترات التي يخدمها تُسمى **عملاء (RR clients)**، وتحتاج كل منها جلسة واحدة فقط إلى العاكس، فيصبح عدد الجلسات n−1 (9 جلسات لعشرة راوترات). والراوترات iBGP الأخرى التي لم تُعرَّف عملاء تُسمى **غير العملاء (Non-clients)**، ويجب أن تبقى في شبكة كاملة مع العاكس ومع بعضها. والعميل **لا يعرف** أنه عميل ولا يحتاج أي إعداد خاص؛ الإعداد كله على العاكس: `neighbor <ip> route-reflector-client` داخل عائلة العناوين.

**قواعد الانعكاس:** عندما يختار العاكس أفضل مسار لبادئة:

| مصدر المسار | يُعلن إلى العملاء؟ | يُعلن إلى غير العملاء؟ | يُعلن إلى جيران eBGP؟ |
|---|---|---|---|
| جار eBGP | نعم | نعم | نعم |
| عميل | نعم (إلى العملاء الآخرين) | نعم | نعم |
| غير عميل | نعم | **لا** | نعم |

أي أن العاكس يعكس من العملاء إلى الجميع، ومن غير العملاء إلى العملاء فقط. ولاحظ أن العاكس **يعلن أفضل مسار لديه فقط**، لا كل المسارات، فقد تختفي مسارات بديلة عن العملاء (يعالجها ADD-PATH، وهو خارج النطاق).

**منع الحلقات:** لأن العاكس يكسر الأفق المنقسم، أضاف RFC 4456 سمتين اختياريتين غير عابرتين:

- **ORIGINATOR_ID:** يضيفه العاكس عند الانعكاس، وقيمته Router ID للراوتر الذي أدخل المسار إلى AS. إذا استلم راوتر مساراً يحمل Router ID الخاص به في ORIGINATOR_ID يرفضه.
- **CLUSTER_LIST:** قائمة معرّفات العناقيد (Cluster ID) التي مر بها المسار. **العنقود (Cluster)** هو العاكس مع عملائه، ومعرّفه افتراضياً Router ID للعاكس أو يُضبط بـ `bgp cluster-id`. إذا وجد العاكس معرّف عنقوده في CLUSTER_LIST يرفض المسار.

وتدخل هاتان السمتان في اختيار المسار: عند التعادل يُستخدم ORIGINATOR_ID بدل Router ID، ثم الأقصر CLUSTER_LIST (انظر 1.11.c).

**سلوكيات لا يغيرها العاكس:** العاكس **لا يغير العنوان التالي** ولا LOCAL_PREF ولا MED ولا AS_PATH عند الانعكاس افتراضياً. لذلك يبقى شرط وصول العملاء إلى العنوان التالي (عادة بـ `next-hop-self` على راوتر الحافة الذي استلم من eBGP، لا على العاكس). محاولة `next-hop-self` على العاكس للمسارات المعكوسة لا تعمل افتراضياً في كثير من الإصدارات إلا بخيار `all` (حسب الإصدار). كما أن العاكس **ليس بالضرورة في مسار البيانات**؛ يمكن أن يكون راوتراً جانبياً للتحكم فقط، بشرط أن تتفق قرارات العملاء مع الطوبولوجيا الفعلية لتجنب الحلقات في مسار البيانات.

**نقطة الفشل الواحدة:** عاكس واحد يعني أن سقوطه يُسقط تبادل المسارات بين العملاء. التصميم الإنتاجي يستخدم عاكسين أو أكثر، لكن ذلك (العواكس المتعددة) خارج نطاق هذا الموضوع.

```mermaid
flowchart TB
    RR["RR (10.255.0.10)<br/>Cluster ID 10.255.0.10"]
    C1["Client R1 (حافة مع ISP)"]
    C2["Client R2"]
    C3["Client R3"]
    NC1["Non-client R8"]
    NC2["Non-client R9"]
    ISP["ISP AS 65010"]
    ISP -- "eBGP" --- C1
    RR --- C1
    RR --- C2
    RR --- C3
    RR --- NC1
    RR --- NC2
    NC1 --- NC2
```

#### مثال عملي

AS 65001 فيه العاكس RR (Router ID `10.255.0.10`) وثلاثة عملاء R1 وR2 وR3، وR1 راوتر حافة يستلم `203.0.113.0/24` من المزود. كل الجلسات بين Loopbacks.

على العاكس فقط:

```text
RR(config)# router bgp 65001
RR(config-router)#  bgp router-id 10.255.0.10
RR(config-router)#  neighbor CLIENTS peer-group
RR(config-router)#  neighbor CLIENTS remote-as 65001
RR(config-router)#  neighbor CLIENTS update-source Loopback0
RR(config-router)#  neighbor 10.255.0.1 peer-group CLIENTS
RR(config-router)#  neighbor 10.255.0.2 peer-group CLIENTS
RR(config-router)#  neighbor 10.255.0.3 peer-group CLIENTS
RR(config-router)#  address-family ipv4 unicast
RR(config-router-af)#   neighbor CLIENTS route-reflector-client
RR(config-router-af)#   neighbor 10.255.0.1 activate
RR(config-router-af)#   neighbor 10.255.0.2 activate
RR(config-router-af)#   neighbor 10.255.0.3 activate
```

وعلى R1 (الحافة): `neighbor 10.255.0.10 next-hop-self` نحو العاكس. أما R2 وR3 فإعدادهما جار iBGP عادي واحد نحو `10.255.0.10`.

التحقق على R3 (مخرجات تمثيلية):

```text
R3# show ip bgp 203.0.113.0
BGP routing table entry for 203.0.113.0/24, version 5
Paths: (1 available, best #1, table default)
  65010
    10.255.0.1 (metric 3) from 10.255.0.10 (10.255.0.10)
      Origin IGP, metric 0, localpref 100, valid, internal, best
      Originator: 10.255.0.1, Cluster list: 10.255.0.10
```

لاحظ: المسار وصل **من** العاكس (`from 10.255.0.10`) لكن العنوان التالي بقي `10.255.0.1` (R1)، وظهرت السمتان Originator وCluster list.

وعلى العاكس:

```text
RR# show ip bgp neighbors 10.255.0.3 | include Reflector
  Route-Reflector Client
```

#### الأخطاء الشائعة

- **وضع `route-reflector-client` على العميل** بدل العاكس.
- **نسيان أن غير العملاء يحتاجون شبكة كاملة بينهم**؛ مسار من غير عميل لا يُعكس إلى غير عميل آخر.
- **توقع أن العاكس يغير العنوان التالي**، فتبقى البادئات غير قابلة للوصول لدى العملاء.
- **عميل ما زال يحتفظ بجلسات iBGP قديمة مع عملاء آخرين** بعد التحول؛ لا يضر عادة لكنه يزيد الحمل ويربك التحليل.
- **وضع العاكس خارج مسار البيانات** مع طوبولوجيا تجعل قرارات العملاء تشير إلى طرق متعارضة، فتنشأ حلقات في مسار البيانات.
- **Cluster ID مضبوط يدوياً بالخطأ** بقيمة مطابقة لعنقود آخر فيرفض العاكس مسارات مشروعة.

#### استكشاف الأعطال

1. على العميل: `show ip bgp summary`: هل الجلسة مع العاكس Established؟ وكم بادئة استُلمت؟
2. على العاكس: `show ip bgp <prefix>`: هل يملك المسار؟ وهل هو best؟ العاكس لا يعكس إلا الأفضل.
3. `show ip bgp neighbors <ip>` على العاكس: هل يظهر `Route-Reflector Client`؟
4. `show ip bgp neighbors <client> advertised-routes` على العاكس: هل أُعلنت البادئة إلى العميل؟
5. على العميل: `show ip bgp <prefix>`: افحص `Originator` و`Cluster list` وقابلية الوصول إلى العنوان التالي.
6. إذا رُفض مسار: ابحث عن Router ID المحلي في ORIGINATOR_ID أو Cluster ID المحلي في CLUSTER_LIST.

#### نقاط مهمة للامتحان

- الشبكة الكاملة تحتاج n(n−1)/2 جلسة؛ مع العاكس يحتاج كل عميل جلسة واحدة.
- الإعداد كله على العاكس بـ `neighbor <ip> route-reflector-client`، والعميل لا يعلم أنه عميل.
- من عميل: يُعكس إلى العملاء وغير العملاء؛ من غير عميل: إلى العملاء فقط؛ من eBGP: إلى الجميع.
- ORIGINATOR_ID وCLUSTER_LIST يمنعان الحلقات، وكلاهما اختياري غير عابر.
- العاكس لا يغير NEXT_HOP ولا سمات المسار افتراضياً، ويعلن أفضل مسار فقط.
- Cluster ID الافتراضي هو Router ID للعاكس.

#### أسئلة مراجعة

1. كم جلسة iBGP تحتاج 12 راوتراً بشبكة كاملة، وكم جلسة مع عاكس واحد وكل البقية عملاء؟
   <details><summary>الإجابة</summary>12×11÷2 = 66 جلسة بالشبكة الكاملة، و11 جلسة مع العاكس.</details>
2. R8 وR9 غير عملاء للعاكس وليس بينهما جلسة. R8 يعلن بادئة. هل تصل إلى R9؟
   <details><summary>الإجابة</summary>لا. العاكس لا يعكس مساراً من غير عميل إلى غير عميل. الحل جلسة مباشرة بين R8 وR9 أو جعل أحدهما عميلاً.</details>
3. العملاء يرون البادئة الخارجية لكنها غير قابلة للوصول. ضبطت `next-hop-self` على العاكس فلم يتغير شيء. ما الحل الصحيح؟
   <details><summary>الإجابة</summary>ضبط `next-hop-self` على راوتر الحافة نحو العاكس (أو إعلان شبكة الربط الخارجية في IGP)، لأن العاكس لا يغير العنوان التالي للمسارات المعكوسة افتراضياً.</details>
4. ما الغرض من ORIGINATOR_ID؟
   <details><summary>الإجابة</summary>منع عودة المسار إلى الراوتر الذي أدخله إلى AS؛ يرفض الراوتر أي مسار يحمل Router ID الخاص به في هذه السمة.</details>
5. عميل له مساران محتملان، لكن العاكس يعلن له مساراً واحداً فقط. لماذا؟
   <details><summary>الإجابة</summary>العاكس يعكس أفضل مسار لديه فقط، فلا يرى العميل المسارات البديلة (إلا بميزات إضافية خارج النطاق مثل ADD-PATH).</details>

#### اللابات وبنك الأسئلة

- لا يوجد في المستودع لاب مربوط بهذا الموضوع تحديداً؛ أقرب لاب هو [لاب ENCOR 05-01: eBGP متعدد الاتصال وiBGP بين Loopbacks واختيار المسار](../../../ccnp-enterprise/encor/05-bgp/labs/encor-lab-05-01-ebgp-ibgp-path-selection/README.md) — المستوى المتقدم (advanced)، ويمكن تحويل شبكة iBGP فيه إلى عاكس وعملاء.
- [لاب ENARSI 08-01: VRF-Lite وMPLS L3VPN مع MP-BGP VPNv4](../../../ccnp-enterprise/enarsi/08-vrf-and-mp-bgp/labs/enarsi-lab-08-01-vrf-lite-and-l3vpn/README.md) — المستوى المتقدم (advanced).
- [وحدة ENARSI 03: سياسات BGP واختيار المسار](../../../ccnp-enterprise/enarsi/03-bgp-policy-and-path-selection/README.md) للشرح الكامل بالإنجليزية.
- [الموضوع 1.11.b في هذا الفصل](#topic-1.11.b) لقاعدة العنوان التالي في iBGP.

<a id="topic-1.11.e"></a>
### 1.11.e — سياسات BGP: الفلترة الواردة والصادرة والتلاعب بالمسار (Policies (inbound/outbound filtering, path manipulation))

#### الشرح

ضمن الهدف 1.11 «استكشاف أعطال BGP»، السياسة هي ما يجعل BGP بروتوكولاً «للسياسات» لا مجرد بروتوكول توجيه: أنت تقرر ماذا تقبل، وماذا تعلن، وكيف تؤثر في اختيار المسار داخل AS وخارجه. يتناول الموضوع محورين: **الفلترة** في الاتجاهين، و**التلاعب بالمسار (Path manipulation)**.

**الاتجاهان:** السياسة **الواردة (in)** تُطبق على ما يستلمه الراوتر من جار قبل دخوله جدول BGP، فتتحكم في ما تعرفه شبكتك وفي **الحركة الخارجة** منها. والسياسة **الصادرة (out)** تُطبق على ما يعلنه الراوتر للجار، فتتحكم في ما يعرفه الآخرون عنك وفي **الحركة الداخلة** إليك.

**أدوات الفلترة على مستوى الجار:**

| الأداة | الأمر | تطابق على |
|---|---|---|
| قائمة بادئات | `neighbor <ip> prefix-list <name> in\|out` | البادئة وطولها (مع `ge` و`le`) |
| قائمة توزيع | `neighbor <ip> distribute-list <acl> in\|out` | البادئة بقائمة ACL (قياسية أو موسعة) |
| قائمة مسار AS | `neighbor <ip> filter-list <n> in\|out` | AS_PATH بتعبير منتظم |
| خريطة مسارات | `neighbor <ip> route-map <name> in\|out` | أي شيء: بادئة، AS_PATH، Community، Next hop، ثم `set` |
| حد البادئات | `neighbor <ip> maximum-prefix <n>` | عدد البادئات (حماية) |

لا يجوز ضبط `prefix-list` و`distribute-list` معاً لنفس الجار والاتجاه. ويمكن الجمع بين الأدوات الأخرى، وعندها يجب أن **تسمح كلها** بالبادئة حتى تمر. وفي كل قائمة يوجد **رفض ضمني (Implicit deny)** في آخرها؛ قائمة فيها `deny` فقط تمنع كل شيء.

**قوائم البادئات (Prefix lists):** `ip prefix-list NAME seq 10 permit 10.0.0.0/8 le 24` يطابق كل بادئة داخل `10.0.0.0/8` بطول من 8 إلى 24. و`ge` يحدد الحد الأدنى للطول. و`0.0.0.0/0` وحده يطابق المسار الافتراضي فقط، بينما `0.0.0.0/0 le 32` يطابق كل شيء. هي الأداة المفضلة لفلترة البادئات لأنها أوضح وأسرع من ACL.

**التعابير المنتظمة لـ AS_PATH (Regular expressions):** `ip as-path access-list <n> permit <regex>`، وأهم الرموز: `^` البداية، و`$` النهاية، و`_` فاصل (مسافة أو بداية أو نهاية)، و`.` أي حرف، و`*` صفر أو أكثر، و`+` واحد أو أكثر. أمثلة: `^$` مسارات منشأة داخل AS المحلي (AS_PATH فارغ)، و`^65010_` مسارات متعلمة من الجار 65010 مباشرة، و`_65100$` مسارات منشأها AS 65100، و`_65100_` مسارات مرت بـ 65100. مثال كلاسيكي: منع شبكتك من أن تصبح **عبوراً (Transit)** بين مزوديها بإعلان `^$` فقط إلى المزودين.

**أدوات التلاعب بالمسار:**

- **Weight** (وارد، محلي للراوتر): `neighbor <ip> weight <n>` أو `set weight` في route-map.
- **LOCAL_PREF** (وارد من eBGP، ينتشر في AS): `set local-preference <n>`؛ لاختيار **مخرج** المؤسسة. ويمكن تغيير الافتراضي بـ `bgp default local-preference`.
- **AS_PATH prepend** (صادر): `set as-path prepend 65001 65001` يطيل المسار المعلن فيبدو أبعد، لتوجيه **الحركة الداخلة** نحو رابط آخر. يجب أن يُكرر رقم AS الخاص بك فقط.
- **MED** (صادر): `set metric <n>` في route-map صادرة؛ يقترح على **جار واحد متصل بك بعدة روابط** أي رابط يستخدمه للدخول، والأقل أفضل.
- **المجتمعات (Communities):** وسوم 32 بت بصيغة `ASN:value` (بعد `ip bgp-community new-format`) تُضاف بـ `set community` وتُطابق بـ `ip community-list`. لا تُرسل إلى الجار إلا مع `neighbor <ip> send-community` (و`both` أو `extended` للمجتمعات الموسعة). المجتمعات المعروفة: **no-export** (لا تُعلن خارج AS أو الاتحاد)، و**no-advertise** (لا تُعلن لأي جار)، و**local-AS** (لا تُعلن خارج AS الفرعي في الاتحاد)، و**internet** (تُعلن عادياً). كثير من المزودين يقبلون مجتمعات معينة من عملائهم لضبط LOCAL_PREF لديهم، فيتحكم العميل في دخول الحركة.

**ضرورة إعادة التقييم:** السياسة الجديدة لا تُطبق على المسارات الموجودة حتى تُنفذ `clear ip bgp <ip> soft in|out` (انظر 1.11.b).

```mermaid
flowchart LR
    ISP["Peer eBGP"] -- "Update" --> IN["سياسة واردة: prefix-list ثم filter-list ثم route-map (set weight/local-pref)"]
    IN --> BGPT["جدول BGP واختيار الأفضل"]
    BGPT --> RIB["جدول التوجيه"]
    BGPT --> OUT["سياسة صادرة: prefix-list/filter-list/route-map (prepend/MED/community)"]
    OUT -- "Update" --> PEER2["Peer آخر"]
```

#### مثال عملي

R1 (AS 65001) متصل بـ ISP-A (`198.51.100.1`، AS 65010) وISP-B (`192.0.2.1`، AS 65020). المتطلبات: (1) قبول المسار الافتراضي وبادئات بطول حتى `/24` فقط من ISP-A ورفض شبكاتنا الخاصة، (2) عدم أن نكون عبوراً، (3) جعل الحركة الداخلة تفضل ISP-B عبر Prepend نحو ISP-A، (4) وسم بادئة `10.10.20.0/24` بـ `no-export` نحو ISP-B.

```text
ip prefix-list FROM-ISP seq 5  deny 10.0.0.0/8 le 32
ip prefix-list FROM-ISP seq 10 permit 0.0.0.0/0
ip prefix-list FROM-ISP seq 20 permit 0.0.0.0/0 le 24
!
ip as-path access-list 1 permit ^$
!
route-map TO-ISPA permit 10
 set as-path prepend 65001 65001 65001
!
ip prefix-list LAB20 seq 5 permit 10.10.20.0/24
route-map TO-ISPB permit 10
 match ip address prefix-list LAB20
 set community no-export
route-map TO-ISPB permit 20
!
router bgp 65001
 address-family ipv4 unicast
  neighbor 198.51.100.1 prefix-list FROM-ISP in
  neighbor 198.51.100.1 filter-list 1 out
  neighbor 198.51.100.1 route-map TO-ISPA out
  neighbor 192.0.2.1 filter-list 1 out
  neighbor 192.0.2.1 route-map TO-ISPB out
  neighbor 192.0.2.1 send-community
!
R1# clear ip bgp * soft
```

لاحظ أن `route-map TO-ISPB permit 20` بلا شروط ضروري، وإلا رُفضت كل البادئات الأخرى بالرفض الضمني.

التحقق (مخرجات تمثيلية):

```text
R1# show ip bgp neighbors 198.51.100.1 advertised-routes
     Network          Next Hop            Metric LocPrf Weight Path
 *>  10.10.0.0/16     0.0.0.0                  0         32768 i
 *>  10.10.20.0/24    0.0.0.0                  0         32768 i
Total number of prefixes 2

ISP-A# show ip bgp 10.10.0.0
  65001 65001 65001 65001
    198.51.100.2 from 198.51.100.2 (10.255.0.1)
      Origin IGP, metric 0, localpref 100, valid, external, best
```

أُعلنت بادئاتنا فقط (لا بادئات ISP-B، فلسنا عبوراً)، وظهر AS_PATH لدى ISP-A بطول 4 بعد الإطالة. ملاحظة: `advertised-routes` يعرض البادئات بعد الفلترة لكنه في كثير من الإصدارات لا يعرض أثر `set` في route-map الصادرة، لذلك تحقق من جهة الجار.

#### الأخطاء الشائعة

- **route-map بلا تسلسل `permit` أخير**، فتُرفض كل البادئات غير المطابقة.
- **نسيان `send-community`** فتُزال المجتمعات قبل الإرسال.
- **Prepend برقم AS ليس لك**، فقد ترفضه الجيران أو تُنشئ سلوكاً غير متوقع.
- **قائمة بادئات بلا `le`** فلا تطابق الشبكات الفرعية، أو `0.0.0.0/0 le 32` حين تقصد المسار الافتراضي فقط.
- **تعبير منتظم خاطئ**: `^65010` يطابق أيضاً 650100؛ استخدم `^65010_`.
- **تطبيق السياسة في الاتجاه الخطأ**: LOCAL_PREF على الصادر نحو eBGP، أو Prepend على الوارد.
- **عدم تنفيذ Soft reset** فيبدو أن السياسة لا تعمل.

#### استكشاف الأعطال

1. `show ip bgp neighbors <ip> | include policy|route-map|prefix|filter`: تحقق من السياسات المطبقة والاتجاه (حسب الإصدار يظهر قسم Inbound/Outbound policy).
2. `show ip bgp neighbors <ip> received-routes` (مع soft-reconfiguration) مقابل `routes`: الفرق هو ما رفضته السياسة الواردة.
3. `show ip bgp neighbors <ip> advertised-routes`: ما أُعلن فعلاً.
4. `show ip prefix-list detail <name>` و`show route-map <name>`: عدادات المطابقة (hit count) لكل سطر.
5. `show ip bgp regexp <regex>`: اختبار التعبير المنتظم على الجدول الحالي قبل استخدامه في filter-list.
6. `show ip bgp community no-export` و`show ip bgp <prefix>` لرؤية المجتمعات المرفقة.
7. بعد أي تعديل: `clear ip bgp <ip> soft in` أو `out`.

#### نقاط مهمة للامتحان

- الوارد يتحكم في الحركة الخارجة (Weight وLOCAL_PREF)، والصادر يتحكم في الحركة الداخلة (Prepend وMED والمجتمعات).
- أدوات الفلترة: prefix-list وdistribute-list وfilter-list (AS_PATH) وroute-map، ولا يجتمع prefix-list مع distribute-list لنفس الاتجاه.
- `^$` يطابق المسارات المحلية، ويُستخدم لمنع العبور.
- المجتمعات لا تُرسل دون `send-community`؛ no-export لا يخرج من AS، وno-advertise لا يُعلن لأي جار.
- لكل قائمة ولكل route-map رفض ضمني في النهاية.
- السياسة الجديدة تحتاج Soft reset لتطبيقها على المسارات القائمة.

#### أسئلة مراجعة

1. مؤسسة مزدوجة الاتصال لاحظت أن ISP-B يمرر حركة ISP-A عبرها. ما الحل الأبسط؟
   <details><summary>الإجابة</summary>تطبيق `ip as-path access-list 1 permit ^$` وربطه بـ `neighbor <isp> filter-list 1 out` لكل مزود، فلا يُعلن إلا ما نشأ داخل AS.</details>
2. ما البادئات التي يطابقها `ip prefix-list X permit 172.16.0.0/16 ge 24 le 26`؟
   <details><summary>الإجابة</summary>كل بادئة داخل `172.16.0.0/16` طولها من 24 إلى 26، مثل `172.16.5.0/24` و`172.16.5.64/26`، ولا تطابق `172.16.0.0/16` نفسها.</details>
3. تريد أن تدخل الحركة من الإنترنت عبر ISP-B بدل ISP-A. أي أداة تستخدم وفي أي اتجاه؟
   <details><summary>الإجابة</summary>AS_PATH prepend في route-map صادرة نحو ISP-A، فيبدو المسار عبره أطول لبقية الإنترنت. (MED يصلح فقط لجار واحد بعدة روابط.)</details>
4. ضبطت `set community 65001:300` في route-map صادرة، لكن المزود لا يرى المجتمع. ما الناقص؟
   <details><summary>الإجابة</summary>`neighbor <ip> send-community` تحت عائلة العناوين، لأن IOS لا يرسل المجتمعات افتراضياً.</details>
5. بعد تطبيق `route-map FILTER in` بتسلسل `deny 10` يطابق بادئة واحدة، اختفت كل البادئات من الجار. لماذا؟
   <details><summary>الإجابة</summary>لا يوجد تسلسل `permit` بعد `deny`، فالرفض الضمني في نهاية route-map يرفض كل البادئات الأخرى. أضف `route-map FILTER permit 20` بلا شروط.</details>
6. ما الفرق بين التعبيرين `_65100$` و`^65100_`؟
   <details><summary>الإجابة</summary>الأول يطابق المسارات التي نشأت في AS 65100 (آخر رقم في المسار)، والثاني يطابق المسارات المتعلمة مباشرة من جار رقمه 65100 (أول رقم في المسار).</details>

#### اللابات وبنك الأسئلة

- [لاب ENARSI 03-01: اختيار المسار في BGP لمؤسسة مزدوجة الاتصال (Weight وLocal Preference وMED وPrepend وCommunities)](../../../ccnp-enterprise/enarsi/03-bgp-policy-and-path-selection/labs/enarsi-lab-03-01-bgp-path-selection/README.md) — المستوى المتقدم (advanced).
- [لاب ENARSI 04-01: Route Maps وقوائم البادئات (ge/le) وقوائم التوزيع وقوائم AS-Path](../../../ccnp-enterprise/enarsi/04-route-maps-and-prefix-lists/labs/enarsi-lab-04-01-route-maps-prefix-lists/README.md) — المستوى المتوسط (intermediate).
- [وحدة ENARSI 03: سياسات BGP واختيار المسار](../../../ccnp-enterprise/enarsi/03-bgp-policy-and-path-selection/README.md) و[وحدة ENARSI 04: Route Maps وقوائم البادئات](../../../ccnp-enterprise/enarsi/04-route-maps-and-prefix-lists/README.md).
- [الموضوع 1.11.c في هذا الفصل](#topic-1.11.c) لترتيب اختيار المسار.

