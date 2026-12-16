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

