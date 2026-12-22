## الفصل 3 — الاتصال عبر IP (IP Connectivity)

يغطي هذا الفصل المجال الرسمي 3.0، وهو الأثقل وزناً بنسبة 25%: مكونات الـ Routing Table، وكيف يختار الـ Router المسار، والتوجيه الثابت لـ IPv4 وIPv6، وبروتوكول OSPFv2 في Area واحدة، وبروتوكولات First Hop Redundancy ‏(FHRP).

تعتمد أقسام 3.1 و3.2 على مخطط واحد نعود إليه مراراً، فاحفظه في ذهنك: الـ Router R1 متصل بالـ Router R2 عبر الـ Link `10.1.12.0/30` على الـ Interface `GigabitEthernet0/0`، وبالـ Router R3 عبر الـ Link `10.1.13.0/30` على `GigabitEthernet0/1`، وبشبكة المستخدمين `192.168.10.0/24` على `GigabitEthernet0/2`، وبمزود الإنترنت عبر `203.0.113.0/30` على `GigabitEthernet0/3`. الـ Routers الثلاثة تتبادل المسارات بـ OSPF، ولكل منها عنوان Loopback0 من النوع `10.0.0.n/32`.

<a id="topic-3.1.a"></a>
### 3.1.a — رمز بروتوكول التوجيه في جدول التوجيه (Routing protocol code)

#### الشرح

**الـ Routing Table** هو قاعدة البيانات التي يرجع إليها الـ Router قبل أن يرسل أي Packet. كل سطر فيه يمثل **مساراً (Route)** واحداً، ويبدأ السطر دائماً بحرف أو حرفين يُسميان **رمز المصدر (Route source code)**، وهو يجيب عن سؤال واحد: من أين عرف الـ Router هذا المسار؟ هذه المعلومة ليست شكلية؛ فمصدر المسار يحدد ثقة الـ Router به، وطريقة تحديثه، وما الذي يجب أن تفحصه إذا اختفى.

الرموز التي يجب أن تعرفها في الامتحان:

- **`C` متصل مباشرة (Connected):** هو Subnet مضبوط على Interface حالتها `up/up`. يضيفه الـ Router تلقائياً بمجرد إعطاء الـ Interface عنواناً وتشغيلها.
- **`L` محلي (Local):** هو Host Route بطول `/32` في IPv4 أو `/128` في IPv6 لعنوان الـ Interface نفسه. يخبر الـ Router بأن الـ Packets الموجهة إلى هذا العنوان تخصه هو ولا تُمرر لأحد.
- **`S` ثابت (Static):** مسار كتبه المسؤول يدوياً بالأمر `ip route` أو `ipv6 route`.
- **`O` من OSPF:** مسار داخل الـ Area نفسها (Intra-area). وتلحقه أحياناً لاحقة: `O IA` مسار من Inter-area، و`O E1` أو `O E2` مسار خارجي أُدخل إلى OSPF من مصدر آخر.
- **`D` من EIGRP:** والحرف مأخوذ من خوارزمية DUAL، و`D EX` لمسار External EIGRP.
- **`R` من RIP، و`B` من BGP، و`i` من IS-IS.**
- **النجمة `*`:** تُضاف بعد الرمز لتدل على أن هذا المسار **مرشح ليكون الـ Default Route (Candidate default)**، مثل `S*` أو `O*E2`.

في أعلى مخرجات `show ip route` يطبع IOS قائمة طويلة باسم `Codes` تشرح كل الرموز، فلا داعي لحفظ النادر منها، لكن الرموز الشائعة أعلاه يجب أن تقرأها دون تردد. والرموز نفسها تقريباً تظهر في `show ipv6 route`، مع رموز إضافية مثل `ND` للـ Default Route الذي تعلمه الـ Router من رسائل اكتشاف الـ Neighbors (Neighbor Discovery).

لماذا يهم الرمز عملياً؟ لأن كل مصدر له **Administrative Distance** مختلفة، وسلوك مختلف عند الأعطال: المسار `C` يختفي فور سقوط الـ Interface، والمسار `S` يبقى ما دام الـ Router يستطيع الوصول إلى العنوان التالي، والمسار `O` يختفي عندما يسقط الـ Adjacency مع الـ Neighbor أو يتوقف وصول الإعلانات. فإذا رأيت شبكة بالرمز `S` وكنت تتوقع أن تراها بالرمز `O`، عرفت فوراً أن هناك مساراً ثابتاً يتغلب على OSPF، وهذا وحده يختصر نصف وقت الاستكشاف.

#### مثال عملي

هذه مخرجات تمثيلية مختصرة من R1 (حُذفت منها قائمة `Codes` الطويلة):

```text
R1# show ip route
Gateway of last resort is 203.0.113.1 to network 0.0.0.0

S*    0.0.0.0/0 [1/0] via 203.0.113.1
      10.0.0.0/8 is variably subnetted, 10 subnets, 3 masks
C        10.0.0.1/32 is directly connected, Loopback0
O        10.0.0.2/32 [110/2] via 10.1.12.2, 00:12:41, GigabitEthernet0/0
O        10.0.0.3/32 [110/2] via 10.1.13.2, 00:12:38, GigabitEthernet0/1
C        10.1.12.0/30 is directly connected, GigabitEthernet0/0
L        10.1.12.1/32 is directly connected, GigabitEthernet0/0
C        10.1.13.0/30 is directly connected, GigabitEthernet0/1
L        10.1.13.1/32 is directly connected, GigabitEthernet0/1
O        10.1.23.0/30 [110/2] via 10.1.13.2, 00:12:38, GigabitEthernet0/1
                      [110/2] via 10.1.12.2, 00:12:41, GigabitEthernet0/0
O        10.2.20.0/24 [110/2] via 10.1.12.2, 00:12:41, GigabitEthernet0/0
O        10.3.30.0/24 [110/2] via 10.1.13.2, 00:12:38, GigabitEthernet0/1
      192.168.10.0/24 is variably subnetted, 2 subnets, 2 masks
C        192.168.10.0/24 is directly connected, GigabitEthernet0/2
L        192.168.10.1/32 is directly connected, GigabitEthernet0/2
      203.0.113.0/24 is variably subnetted, 2 subnets, 2 masks
C        203.0.113.0/30 is directly connected, GigabitEthernet0/3
L        203.0.113.2/32 is directly connected, GigabitEthernet0/3
```

قراءة الرموز سطراً سطراً:

| الرمز | عدد المسارات هنا | ماذا يعني في هذا الجدول |
|---|---|---|
| `S*` | 1 | Static Default Route نحو مزود الخدمة، وهو المرشح الافتراضي |
| `C` | 5 | أربع شبكات على Physical Interfaces، والخامسة عنوان Loopback0 |
| `L` | 4 | عنوان R1 نفسه على كل Physical Interface |
| `O` | 5 | شبكات تعلمها من R2 وR3 عبر OSPF داخل الـ Area 0 |

لاحظ أن Loopback0 مضبوطة بـ Mask `/32`، فلا يظهر له سطر `L` منفصل: الشبكة المتصلة هي العنوان نفسه. ولاحظ أن `10.1.23.0/30` له سطران تحته، أي أن OSPF وجد مسارين متساويين في الـ Cost فوضعهما معاً.

ولعرض مصدر واحد فقط استخدم الكلمة المناسبة بعد الأمر، فهذا أسرع في الشبكات الكبيرة:

```text
R1# show ip route ospf | begin Gateway
Gateway of last resort is 203.0.113.1 to network 0.0.0.0

      10.0.0.0/8 is variably subnetted, 10 subnets, 3 masks
O        10.0.0.2/32 [110/2] via 10.1.12.2, 00:12:41, GigabitEthernet0/0
...
R1# show ip route static | include ^S
S*    0.0.0.0/0 [1/0] via 203.0.113.1
```

#### الأخطاء الشائعة

- **الخلط بين `C` و`L`.** الأول للشبكة كلها والثاني لعنوان الـ Interface وحده. سؤال «كم شبكة متصلة؟» يُعد فيه `C` فقط.
- **قراءة `D` على أنها «Default».** الحرف `D` يعني EIGRP، والـ Default Route تدل عليه النجمة `*`.
- **الظن أن `O E2` مسار داخلي.** اللاحقة `E2` تعني أن المسار جاء من خارج OSPF (مثل Static Route أعيد توزيعه)، ولهذا قد لا يتغير مقياسه مهما طال المسار داخل الشبكة.
- **توقع أن تظهر الشبكة المتصلة والـ Interface `down`.** المسار `C` لا يظهر إلا إذا كانت الـ Interface `up/up`.

#### استكشاف الأعطال

1. ابدأ بـ `show ip route <الوجهة>` لترى هل يوجد مسار أصلاً، وما رمزه.
2. إذا كان الرمز غير المتوقع، فاعرض المصادر كلها بـ `show ip route | include <الشبكة>`، ثم افحص `show running-config | include ip route` بحثاً عن Static Route منسي.
3. إذا غابت شبكة `C`، فافحص `show ip interface brief`: الـ Interface غالباً `down` أو `administratively down`.
4. إذا غابت مسارات `O` كلها من Neighbor معين، فانتقل إلى `show ip ospf neighbor`، لأن المشكلة في الـ Adjacency وليست في الجدول.

#### نقاط مهمة للامتحان

- `C` شبكة متصلة على Interface `up/up`، و`L` Host Route `/32` (أو `/128` في IPv6) لعنوان الـ Interface نفسه، وكلاهما يظهر منذ IOS 15.
- `S` ثابت، `O` من OSPF داخل الـ Area، `O IA` بين الـ Areas، `O E1/E2` خارجي، `D` من EIGRP، `D EX` مسار External EIGRP، `R` من RIP، `B` من BGP، `i` من IS-IS.
- النجمة `*` تعني مرشحاً للـ Default Route، مثل `S*` و`O*E2`.
- الحرف `D` يعني EIGRP وليس Default؛ وهذا فخ متكرر في الأسئلة.
- `show ip route ospf` و`show ip route static` و`show ip route connected` تعرض مصدراً واحداً فقط.

#### أسئلة مراجعة

1. ما الفرق بين السطرين `C 192.168.10.0/24` و`L 192.168.10.1/32` في جدول R1؟
   <details><summary>الإجابة</summary>الأول هو الشبكة المتصلة بالـ Interface كلها، والثاني Host Route لعنوان الـ Interface نفسه يستخدمه الـ Router ليتعرف على الـ Packets الموجهة إليه.</details>
2. ظهر في الـ Routing Table السطر `O*E2 0.0.0.0/0 [110/1] via 10.1.12.2`. ماذا تخبرك الرموز الثلاثة؟
   <details><summary>الإجابة</summary>`O` أنه تُعلّم عبر OSPF، و`E2` أنه مسار خارجي أُدخل إلى OSPF من مصدر آخر، و`*` أنه مرشح ليكون الـ Default Route.</details>
3. لماذا لا يظهر سطر `L` لـ Loopback Interface مضبوطة بالـ Mask `/32`؟
   <details><summary>الإجابة</summary>لأن الشبكة المتصلة نفسها بطول `/32` وتساوي عنوان الـ Interface، فيكفي السطر `C` ولا حاجة لمسار محلي منفصل.</details>
4. أي أمر يعرض مسارات OSPF وحدها من الـ Routing Table؟
   <details><summary>الإجابة</summary>`show ip route ospf`، وفي IPv6 `show ipv6 route ospf`.</details>
5. في الـ Routing Table لأحد الـ Routers ظهر Prefix بالرمز `D`، ولم يظهر بالرمز `O` رغم أن OSPF يعمل ويعرفه. ما التفسير الأرجح؟
   <details><summary>الإجابة</summary>أن الـ Router يعرف الـ Prefix من EIGRP ومن OSPF معاً، فثبّت مسار EIGRP لأن مسافته الإدارية (90) أصغر من OSPF (110)، ويبقى مسار OSPF في قاعدة بياناته احتياطياً.</details>

#### اللابات وبنك الأسئلة

- [Lab 10-01: OSPFv2 في Area واحدة](../../../ccna/10-ospf/labs/ccna-lab-10-01-single-area-ospfv2/README.md) — المستوى الأساسي.
- [Lab 21-01: أساسيات RIPv2](../../../ccna/21-rip-ripv2-ripng/labs/ccna-lab-21-01-ripv2-basics/README.md) — المستوى الأساسي.
- [Lab 22-01: IS-IS في Area واحدة](../../../ccna/22-is-is/labs/ccna-lab-22-01-single-area-isis/README.md) — المستوى الأساسي.
- [Lab 21-02: مصادقة RIPv2 والـ Default Route وRIPng](../../../ccna/21-rip-ripv2-ripng/labs/ccna-lab-21-02-ripv2-auth-default-ripng/README.md) — المستوى المتوسط.
- [Lab 22-02: IS-IS متعدد الـ Areas مع IPv6](../../../ccna/22-is-is/labs/ccna-lab-22-02-multi-area-isis-ipv6/README.md) — المستوى المتوسط.
- [Lab 10-03: استكشاف أعطال OSPFv2 في الـ Area 0](../../../ccna/10-ospf/labs/ccna-lab-10-03-ospf-troubleshooting/README.md) — المستوى المتقدم.
- [Lab 22-03: استكشاف أعطال IS-IS](../../../ccna/22-is-is/labs/ccna-lab-22-03-isis-troubleshooting/README.md) — المستوى المتقدم.
- [بنك أسئلة الموضوع 3.1.a](../../../questions/ccna-200-301-v1.1/3.1.a.yaml) — 21 سؤالاً، ويمكن حلها في [محاكي الامتحانات](../../../exam/index.html) من «اختبار موضوع».
- [وحدة CCNA 09: التوجيه الثابت](../../../ccna/09-static-routing/README.md) للشرح الكامل بالإنجليزية.
- [وحدة CCNA 10: OSPF](../../../ccna/10-ospf/README.md) للشرح الكامل بالإنجليزية.

<a id="topic-3.1.b"></a>
### 3.1.b — البادئة في جدول التوجيه (Prefix)

#### الشرح

**الـ Prefix** في الـ Routing Table هو عنوان الشبكة الوجهة، أي الجزء الذي يأتي مباشرة بعد رمز المصدر، مثل `10.2.20.0` في السطر `O 10.2.20.0/24 ...`. وهو لا يمثل جهازاً بعينه، بل يمثل **مجموعة عناوين** تبدأ من هذا العنوان ويحدد طولها الـ Mask. فالمسار `10.2.20.0/24` يغطي كل العناوين من `10.2.20.0` إلى `10.2.20.255`، والـ Router يستخدمه لأي Packet تقع وجهتها في هذا المدى.

ثلاث حقائق أساسية عن الـ Prefix:

- **الـ Prefix عنوان شبكة دائماً.** بتات الـ Host فيه كلها أصفار. لذلك يكتب الـ Router في الجدول `192.168.10.0/24` وليس `192.168.10.1/24`، حتى لو كان العنوان المضبوط على الـ Interface هو `.1`. وإذا كتبت مساراً ثابتاً مثل `ip route 10.9.9.9 255.255.255.0 ...` فإن IOS يرفضه برسالة `Inconsistent address and mask`، لأن العنوان ليس عنوان شبكة لهذا الـ Mask.
- **الـ Prefix والـ Mask لا ينفصلان.** `10.0.0.0/8` و`10.0.0.0/16` و`10.0.0.0/24` ثلاثة Prefixes مختلفة تماماً رغم أن الأرقام الأربعة متطابقة، وقد تظهر الثلاثة في الجدول نفسه في وقت واحد ولكل منها عنوان تالٍ مختلف.
- **الـ Prefix يمكن أن يكون بأي حجم.** من `/0` الذي يغطي كل عناوين IPv4 (وهو الـ Default Route)، إلى `/32` الذي يغطي عنواناً واحداً فقط (الـ Host Route). وبينهما توجد **الـ Summary Prefixes** التي تجمع عدة شبكات في سطر واحد، مثل `10.20.0.0/22` الذي يغطي أربع شبكات `/24`.

في IPv6 الفكرة نفسها: الـ Prefix مثل `2001:db8:0:20::/64` يمثل كل العناوين التي تبدأ بأول 64 بتاً منه، والـ Default Route هو `::/0`، والـ Host Route `/128`.

عند قراءة الجدول، لاحظ أن IOS يجمع الـ Prefixes تحت **سطر أب (Parent route)** للشبكة الكلاسيكية، مثل `10.0.0.0/8 is variably subnetted`. هذا السطر للعرض والتنظيم فقط، وليس مساراً يمكن إرسال الـ Packets عبره؛ المسارات الحقيقية هي الأسطر المزاحة تحته. وهذا يُربك كثيرين فيظنون أن الـ Router يعرف الطريق إلى `10.0.0.0/8` كلها.

#### مثال عملي

**حساب الـ Prefix:** وصلت Packet إلى R1 وجهتها `10.2.20.55`. هل تقع ضمن الـ Prefix `10.2.20.0/24`؟ نطبق الـ Mask `255.255.255.0` على العنوان فتبقى أول ثلاثة Octets وتصير الرابعة صفراً: `10.2.20.0`. الناتج يساوي الـ Prefix، إذن نعم.

**مثال على Summary Prefix:** المسار `10.20.0.0/22` قناعه `255.255.252.0`، ومقدار القفزة في الـ Octet الثالث 256 − 252 = 4، فهو يغطي من `10.20.0.0` إلى `10.20.3.255`. العنوان `10.20.3.77` يقع فيه، أما `10.20.4.1` فلا.

**التحقق على الجهاز:** الأمر `show ip route` متبوعاً بعنوان يعرض الـ Prefix الذي يطابقه العنوان وكل تفاصيله (مخرجات تمثيلية):

```text
R1# show ip route 10.2.20.55
Routing entry for 10.2.20.0/24
  Known via "ospf 1", distance 110, metric 2, type intra area
  Last update from 10.1.12.2 on GigabitEthernet0/0, 00:14:02 ago
  Routing Descriptor Blocks:
  * 10.1.12.2, from 10.0.0.2, 00:14:02 ago, via GigabitEthernet0/0
      Route metric is 2, traffic share count is 1
```

السطر الأول `Routing entry for 10.2.20.0/24` هو الـ Prefix الذي اختاره الـ Router لهذا العنوان. ولعرض كل الـ Prefixes الأطول التي تقع داخل Prefix ما:

```text
R1# show ip route 10.0.0.0 255.0.0.0 longer-prefixes
      10.0.0.0/8 is variably subnetted, 10 subnets, 3 masks
C        10.0.0.1/32 is directly connected, Loopback0
O        10.0.0.2/32 [110/2] via 10.1.12.2, 00:14:10, GigabitEthernet0/0
...
```

**مقارنة أشكال الـ Prefixes في الجدول:**

| الـ Prefix | النوع | ما الذي تغطيه |
|---|---|---|
| `0.0.0.0/0` | Default Route | كل عناوين IPv4، ويُستخدم أخيراً |
| `10.20.0.0/22` | ملخص (Summary) | أربع شبكات `/24` من `10.20.0.0` إلى `10.20.3.255` |
| `10.2.20.0/24` | شبكة عادية | 256 عنواناً منها 254 للـ Hosts |
| `192.168.10.1/32` | Host Route أو Local | عنوان واحد فقط |
| `2001:db8:0:20::/64` | شبكة IPv6 | كل العناوين التي تبدأ بأول 64 بتاً |

#### الأخطاء الشائعة

- **كتابة عنوان Host بدل عنوان الشبكة** عند إنشاء Static Route، فيُرفض الأمر أو يشير الـ Prefix إلى شبكة غير مقصودة.
- **الاعتقاد بأن السطر الأب مسار حقيقي.** `10.0.0.0/8 is variably subnetted` مجرد عنوان مجموعة.
- **تجاهل الـ Mask عند مقارنة الـ Prefixes.** `172.16.0.0/16` و`172.16.0.0/24` ليسا الـ Prefix نفسه، والمقارنة بينهما بالـ Administrative Distance خطأ لأنهما مساران مختلفان.
- **نسيان أن `/0` Prefix حقيقي** يطابق كل العناوين، وأنه لا يُستخدم إلا إذا لم يوجد Prefix أطول.

#### استكشاف الأعطال

1. استخدم `show ip route <عنوان الوجهة>`: إذا ظهرت `% Network not in table` ولا يوجد Default Route، فالـ Router سيُسقط الـ Packet.
2. إذا ظهر Prefix غير الذي تتوقعه، فقارن طوله بالـ Prefix المقصود؛ غالباً هناك Prefix أطول أو ملخص يلتقط الحركة.
3. استخدم `longer-prefixes` لترى كل الـ Overlapping Prefixes تحت ملخص، وابحث عن Prefix مكرر جاء من مصدرين.
4. في IPv6 استخدم `show ipv6 route <عنوان>` بالطريقة نفسها.

#### نقاط مهمة للامتحان

- الـ Prefix في الجدول عنوان شبكة دائماً، وبتات الـ Host فيه أصفار.
- الـ Prefix لا معنى له دون طوله: `10.0.0.0/8` و`10.0.0.0/24` مساران مختلفان يمكن أن يوجدا معاً.
- `0.0.0.0/0` و`::/0` هما الـ Prefix الخاص بالـ Default Route، و`/32` و`/128` طولا الـ Host Route.
- سطر `is subnetted` أو `is variably subnetted` سطر تنظيمي وليس مساراً قابلاً للاستخدام.
- `show ip route <عنوان>` يعرض الـ Prefix الذي يطابقه العنوان، و`longer-prefixes` يعرض كل ما تحت ملخص.

#### أسئلة مراجعة

1. ما الـ Prefix الذي ينتمي إليه العنوان `192.168.37.200` إذا كان في الجدول مسار بطول `/21`؟
   <details><summary>الإجابة</summary>الـ Mask `255.255.248.0` ومقدار القفزة 8 في الـ Octet الثالث، و37 تقع بين 32 و40، فالـ Prefix هو `192.168.32.0/21`.</details>
2. لماذا يرفض IOS الأمر `ip route 10.9.9.9 255.255.255.0 10.1.12.2`؟
   <details><summary>الإجابة</summary>لأن `10.9.9.9` ليس عنوان شبكة للـ Mask `/24`؛ بتات الـ Host فيه ليست أصفاراً. الـ Prefix الصحيح هو `10.9.9.0`.</details>
3. هل السطر `172.16.0.0/16 is subnetted, 3 subnets` مسار يمكن أن تُرسل عبره Packet؟
   <details><summary>الإجابة</summary>لا، هو سطر تنظيمي يجمع الـ Subnets تحت شبكتها الكلاسيكية، ولا يحمل عنواناً تالياً.</details>
4. ما الـ Prefix الذي ينتمي إليه العنوان `10.20.6.9` إذا كان في الجدول مسار بطول `/22`؟
   <details><summary>الإجابة</summary>مقدار القفزة 4 في الـ Octet الثالث، و6 تقع بين 4 و8، فالـ Prefix هو `10.20.4.0/22`.</details>
5. كم Prefix بطول `/24` يغطيه الملخص `172.16.8.0/21`، وما أولها وآخرها؟
   <details><summary>الإجابة</summary>ثمانية Prefixes (2³)، من `172.16.8.0/24` إلى `172.16.15.0/24`.</details>

#### اللابات وبنك الأسئلة

- [Lab 05-01: تصميم VLSM](../../../ccna/05-subnetting-and-vlsm/labs/ccna-lab-05-01-vlsm-design/README.md) — المستوى الأساسي.
- [Lab 09-01: الـ Static Routes والافتراضية والـ Host Routes والعائمة](../../../ccna/09-static-routing/labs/ccna-lab-09-01-static-floating-routes/README.md) — المستوى الأساسي.
- [Lab 21-01: أساسيات RIPv2](../../../ccna/21-rip-ripv2-ripng/labs/ccna-lab-21-01-ripv2-basics/README.md) — المستوى الأساسي.
- [Lab 05-02: الـ Summarization](../../../ccna/05-subnetting-and-vlsm/labs/ccna-lab-05-02-route-summarization/README.md) — المستوى المتوسط.
- [Lab 09-02: توجيه ثابت متعدد المواقع مع مسارات الـ Summarization والإسقاط](../../../ccna/09-static-routing/labs/ccna-lab-09-02-multisite-summary-routes/README.md) — المستوى المتوسط.
- [Lab 21-02: مصادقة RIPv2 والـ Default Route وRIPng](../../../ccna/21-rip-ripv2-ripng/labs/ccna-lab-21-02-ripv2-auth-default-ripng/README.md) — المستوى المتوسط.
- [Lab 05-03: إعادة الترقيم وحل التداخل](../../../ccna/05-subnetting-and-vlsm/labs/ccna-lab-05-03-readdressing-overlap/README.md) — المستوى المتقدم.
- [Lab 09-03: استكشاف أعطال التوجيه الثابت وفشل التحويل الاحتياطي](../../../ccna/09-static-routing/labs/ccna-lab-09-03-static-failover-troubleshooting/README.md) — المستوى المتقدم.
- [بنك أسئلة الموضوع 3.1.b](../../../questions/ccna-200-301-v1.1/3.1.b.yaml) — 21 سؤالاً، ويمكن حلها في [محاكي الامتحانات](../../../exam/index.html) من «اختبار موضوع».
- [وحدة CCNA 09: التوجيه الثابت](../../../ccna/09-static-routing/README.md) للشرح الكامل بالإنجليزية.
- [وحدة CCNA 10: OSPF](../../../ccna/10-ospf/README.md) للشرح الكامل بالإنجليزية.

<a id="topic-3.1.c"></a>
### 3.1.c — قناع الشبكة في جدول التوجيه (Network mask)

#### الشرح

**الـ Subnet Mask (Network mask)** هو الذي يحدد طول الـ Prefix، أي عدد البتات من بداية عنوان الوجهة التي يجب أن تتطابق مع الـ Prefix حتى يُستخدم المسار. يعرضه IOS في الـ Routing Table افتراضياً بصيغة **طول الـ Prefix (Prefix length)** بعد الشرطة المائلة، مثل `/24`، لا بالصيغة العشرية `255.255.255.0`. المعنى واحد، والفرق في طريقة العرض فقط.

للـ Mask في الـ Routing Table ثلاث وظائف:

- **يحدد حجم المسار:** كلما قصر الـ Mask اتسع المدى الذي يغطيه المسار. `/16` تغطي 65,536 عنواناً و`/24` تغطي 256 و`/32` عنواناً واحداً.
- **يحدد أولوية المسار عند التطابق:** الـ Mask الأطول أدق، والـ Router يفضله دائماً على الأقصر عندما تتطابق الوجهة مع الاثنين. هذه قاعدة **أطول تطابق للـ Prefix (Longest Prefix Match)** التي نشرحها في 3.2.a، والـ Mask هو مادتها الخام.
- **يميز مسارين بالأرقام نفسها:** `10.1.0.0/16` و`10.1.0.0/24` مساران مستقلان؛ وجود أحدهما لا يلغي الآخر.

انتبه إلى **سطور العنوان (Header lines)** في الجدول، فهي تخبرك عن الـ Masks المستخدمة داخل كل شبكة كلاسيكية:

- `172.16.0.0/24 is subnetted, 3 subnets` تعني أن كل الـ Prefixes تحت هذه الشبكة تستخدم الـ Mask نفسه `/24`، ولذلك لا يكرر IOS الـ Mask في الأسطر التي تحته في بعض الإصدارات.
- `10.0.0.0/8 is variably subnetted, 10 subnets, 3 masks` تعني أن هناك Masks مختلفة (**VLSM**)، فيكتب IOS الـ Mask بجانب كل Prefix.

في جدول IPv6 لا توجد شبكات كلاسيكية ولا سطور أب، ويُكتب طول الـ Prefix دائماً مع كل مسار، مثل `2001:DB8:0:20::/64`. والأطوال المألوفة هناك: `/64` للشبكات العادية، و`/127` أو `/64` للـ Links بين الـ Routers، و`/128` لعنوان واحد، و`/0` للـ Default Route.

الـ Mask في الـ Routing Table يأتي من مصدر المسار: للمسار المتصل يأخذه من الـ Mask المضبوط على الـ Interface، وللـ Static Route من الـ Mask الذي كتبته في الأمر، ولمسار OSPF من الـ Mask الذي أعلنه الـ Neighbor. لذلك فإن خطأً في الـ Mask المضبوط على Interface في Router بعيد يظهر مساراً بطول غريب في جدولك أنت.

#### مثال عملي

**عرض الـ Masks بالصيغة العشرية:** الأمر `terminal ip netmask-format decimal` يغير طريقة العرض في الـ Session الحالية فقط، وهو مفيد إذا أردت مقارنة الجدول بالإعدادات المكتوبة بالصيغة العشرية (مخرجات تمثيلية):

```text
R1# terminal ip netmask-format decimal
R1# show ip route 10.2.20.0
Routing entry for 10.2.20.0 255.255.255.0
  Known via "ospf 1", distance 110, metric 2, type intra area
...
R1# terminal ip netmask-format bit-count
```

**جدول تحويل للـ Masks التي ستراها كثيراً في الجدول:**

| طول الـ Prefix | الـ Mask بالصيغة العشرية | عدد العناوين | استخدام نموذجي في الجدول |
|---|---|---|---|
| `/0` | `0.0.0.0` | كل العناوين | الـ Default Route |
| `/16` | `255.255.0.0` | 65,536 | ملخص لموقع كامل |
| `/22` | `255.255.252.0` | 1,024 | ملخص لأربع شبكات `/24` |
| `/24` | `255.255.255.0` | 256 | شبكة مستخدمين |
| `/30` | `255.255.255.252` | 4 | Link بين جهازي Router |
| `/32` | `255.255.255.255` | 1 | Loopback أو Host Route أو مسار `L` |

**قراءة سطر العنوان:** في جدول R1 السابق ظهر `10.0.0.0/8 is variably subnetted, 10 subnets, 3 masks`. الـ Masks الثلاثة هي `/32` (عناوين Loopback ومسارات `L`) و`/30` (الـ Links بين الـ Routers) و`/24` (شبكتا R2 وR3)، وعدد الـ Prefixes عشرة.

#### الأخطاء الشائعة

- **عدم تطابق الـ Mask على طرفي Link.** إذا ضُبط طرف على `/30` والآخر على `/29`، فسيعلن كل منهما Prefix مختلفاً، وتظهر في الجداول Prefixes متداخلة يصعب تفسيرها.
- **كتابة Mask خاطئ في Static Route**، مثل `255.255.0.0` بدل `255.255.255.0`، فيلتقط المسار حركة لم تكن مقصودة.
- **الظن أن «3 masks» تعني ثلاث شبكات.** الرقم يعد الأطوال المختلفة لا الـ Prefixes.
- **نسيان أن OSPF يعلن عنوان Loopback بـ Mask `/32`** افتراضياً مهما كان الـ Mask المضبوط عليه، فلا تستغرب ظهوره كذلك في جدول الـ Neighbor.

#### استكشاف الأعطال

1. قارن الـ Mask في `show ip route` بالـ Mask على الـ Interface التي أُعلنت منها الشبكة: `show ip interface <if> | include Internet address` على الـ Router الذي أعلنها.
2. إذا ظهر في الجدول اثنان من الـ Prefixes متداخلان بطولين مختلفين، فاسأل: هل أحدهما ملخص مقصود أم خطأ في Mask؟
3. راجع الـ Static Routes بـ `show running-config | include ip route` وتأكد أن كل Mask يطابق حجم الشبكة الحقيقي.
4. في OSPF على الشبكات من نوع Broadcast، عدم تطابق الـ Mask على طرفي الـ Link يمنع الـ Adjacency أصلاً، فانتقل إلى `show ip ospf interface`.

#### نقاط مهمة للامتحان

- IOS يعرض الـ Mask افتراضياً بطول الـ Prefix (`/24`)، ويمكن تغيير العرض بـ `terminal ip netmask-format decimal`.
- `is subnetted` تعني Mask واحداً تحت الشبكة الكلاسيكية، و`is variably subnetted ... N masks` تعني VLSM.
- الـ Mask الأطول أدق، ويفوز عند الـ Forwarding على الأقصر مهما كان المصدر.
- OSPF يعلن عنوان Loopback بطول `/32` افتراضياً بغض النظر عن قناعه المضبوط.
- عدم تطابق الـ Mask على Ethernet Link (نوع الشبكة Broadcast الافتراضي) يمنع OSPF Adjacency، ويُنتج Prefixes متداخلة في الجداول؛ أما على نوع Point-to-point فلا يُفحص الـ Mask.

#### أسئلة مراجعة

1. ما صيغة الـ Mask العشرية المقابلة للـ Prefix `/27`، وكم عنواناً يغطي المسار؟
   <details><summary>الإجابة</summary>`255.255.255.224`، ويغطي 2⁵ = 32 عنواناً.</details>
2. ظهر في الجدول السطر `172.16.0.0/16 is variably subnetted, 4 subnets, 2 masks`. ماذا تستنتج؟
   <details><summary>الإجابة</summary>أن هناك أربعة Prefixes داخل `172.16.0.0/16` تستخدم طولين مختلفين للـ Mask، أي أن الشبكة مقسمة بـ VLSM.</details>
3. أي أمر يجعل IOS يعرض الـ Masks بالصيغة العشرية في الـ Session الحالية؟
   <details><summary>الإجابة</summary>`terminal ip netmask-format decimal`.</details>
4. ما طول الـ Prefix المقابل للـ Mask `255.255.255.248`، وكم Host قابلاً للاستخدام فيه؟
   <details><summary>الإجابة</summary>`/29`، وفيه 2³ − 2 = 6 Hosts.</details>
5. ضُبطت Loopback Interface على R2 بالعنوان `10.0.0.2/24`. بأي Mask تظهر في جدول R1 عبر OSPF افتراضياً، وكيف تجعلها تظهر بـ `/24`؟
   <details><summary>الإجابة</summary>تظهر `10.0.0.2/32`، لأن نوع شبكة Loopback يجعل OSPF يعلنها Host Route. ولإعلانها بقناعها الحقيقي يُضبط على الـ Interface `ip ospf network point-to-point`، فتظهر عند R1 بالـ Prefix `10.0.0.0/24`.</details>

#### اللابات وبنك الأسئلة

- [Lab 05-01: تصميم VLSM](../../../ccna/05-subnetting-and-vlsm/labs/ccna-lab-05-01-vlsm-design/README.md) — المستوى الأساسي.
- [Lab 09-01: الـ Static Routes والافتراضية والـ Host Routes والعائمة](../../../ccna/09-static-routing/labs/ccna-lab-09-01-static-floating-routes/README.md) — المستوى الأساسي.
- [Lab 21-01: أساسيات RIPv2](../../../ccna/21-rip-ripv2-ripng/labs/ccna-lab-21-01-ripv2-basics/README.md) — المستوى الأساسي.
- [Lab 05-02: الـ Summarization](../../../ccna/05-subnetting-and-vlsm/labs/ccna-lab-05-02-route-summarization/README.md) — المستوى المتوسط.
- [Lab 09-02: توجيه ثابت متعدد المواقع مع مسارات الـ Summarization والإسقاط](../../../ccna/09-static-routing/labs/ccna-lab-09-02-multisite-summary-routes/README.md) — المستوى المتوسط.
- [Lab 21-02: مصادقة RIPv2 والـ Default Route وRIPng](../../../ccna/21-rip-ripv2-ripng/labs/ccna-lab-21-02-ripv2-auth-default-ripng/README.md) — المستوى المتوسط.
- [Lab 05-03: إعادة الترقيم وحل التداخل](../../../ccna/05-subnetting-and-vlsm/labs/ccna-lab-05-03-readdressing-overlap/README.md) — المستوى المتقدم.
- [بنك أسئلة الموضوع 3.1.c](../../../questions/ccna-200-301-v1.1/3.1.c.yaml) — 21 سؤالاً، ويمكن حلها في [محاكي الامتحانات](../../../exam/index.html) من «اختبار موضوع».
- [وحدة CCNA 09: التوجيه الثابت](../../../ccna/09-static-routing/README.md) للشرح الكامل بالإنجليزية.
- [وحدة CCNA 10: OSPF](../../../ccna/10-ospf/README.md) للشرح الكامل بالإنجليزية.

<a id="topic-3.1.d"></a>
### 3.1.d — العنوان التالي في جدول التوجيه (Next hop)

#### الشرح

**العنوان التالي (Next hop)** هو عنوان الـ Neighbor الذي ستُسلَّم إليه الـ Packet لتكمل طريقها نحو الوجهة. يظهر في الجدول بعد الكلمة `via`، مثل `via 10.1.12.2`، ويتبعه غالباً **الـ Exit Interface** مثل `GigabitEthernet0/0`. المهم أن تفهم أن الـ Router لا يعرف الطريق كاملاً إلى الوجهة؛ يعرف فقط «الخطوة التالية»، ويثق بأن الـ Next-hop Router سيعرف خطوته هو، وهكذا حتى تصل الـ Packet.

أشكال العنوان التالي في الجدول:

- **عنوان IP مع Interface:** هو الشكل المعتاد لمسارات البروتوكولات الديناميكية، مثل `O 10.2.20.0/24 [110/2] via 10.1.12.2, 00:12:41, GigabitEthernet0/0`. الـ Router يعرف العنوان التالي والـ Interface معاً.
- **عنوان IP فقط:** شائع في الـ Static Routes المكتوبة بعنوان تالٍ فقط، مثل `S* 0.0.0.0/0 [1/0] via 203.0.113.1`. هنا يحتاج الـ Router إلى **بحث متكرر (Recursive lookup)**: يبحث أولاً عن الوجهة فيجد العنوان التالي، ثم يبحث مرة ثانية عن العنوان التالي نفسه ليعرف من أي Interface يخرج.
- **Interface فقط:** مثل `is directly connected, GigabitEthernet0/2` للمسارات المتصلة؛ هنا لا يوجد Router تالٍ، والوجهة على الشبكة نفسها، فيرسل الـ Router الـ Packet مباشرة إلى الـ Destination Host بعد أن يعرف عنوانه الفيزيائي بـ ARP.

بعد اختيار العنوان التالي يحتاج الـ Router إلى عنوان MAC الخاص به ليبني الـ Frame في الطبقة الثانية. لذلك ترتبط هذه الخطوة بجدول **ARP** في IPv4، وبجدول **الـ Neighbors (Neighbor table)** في IPv6. الـ Destination IP في الـ Packet Header لا يتغير أبداً على طول الطريق، أما الـ Destination MAC في الـ Frame فيصير عنوان الـ Next-hop Router في كل Hop.

في IPv6 يكون العنوان التالي في مسارات البروتوكولات الديناميكية عادةً **عنوان ربط محلي (Link-local)** يبدأ بـ `FE80::`، لأن الـ Routers تتبادل الإعلانات بهذه العناوين. ولأن عنوان الربط المحلي قد يتكرر على أكثر من Link، يجب أن تُذكر الـ Exit Interface معه.

إذا وجد الـ Router عدة عناوين تالية لـ Prefix واحد بـ Metric متساوٍ، فإنه يضعها كلها تحت الـ Prefix نفسه ويوزع الحركة بينها، وهذا ما يُسمى **الـ Load Balancing بـ Cost متساوٍ (Equal-Cost Multi-Path, ECMP)**.

#### مثال عملي

**تتبع البحث المتكرر:** هذا Static Route مكتوب على R1 بعنوان تالٍ فقط:

```text
R1(config)# ip route 172.20.0.0 255.255.0.0 10.1.13.2
R1(config)# end
R1# show ip route 172.20.0.0
Routing entry for 172.20.0.0/16
  Known via "static", distance 1, metric 0
  Routing Descriptor Blocks:
  * 10.1.13.2
      Route metric is 0, traffic share count is 1
R1# show ip route 10.1.13.2
Routing entry for 10.1.13.0/30
  Known via "connected", distance 0, metric 0 (connected, via interface)
  Routing Descriptor Blocks:
  * directly connected, via GigabitEthernet0/1
      Route metric is 0, traffic share count is 1
```

البحث الأول أعطى العنوان التالي `10.1.13.2` دون Interface، والبحث الثاني بيّن أن هذا العنوان على الشبكة المتصلة `10.1.13.0/30` خلف `GigabitEthernet0/1`. الآن يبحث R1 في جدول ARP عن عنوان MAC لـ `10.1.13.2` ويرسل الـ Frame.

**مسار بعنوانين تاليين (ECMP):**

```text
O        10.1.23.0/30 [110/2] via 10.1.13.2, 00:12:38, GigabitEthernet0/1
                      [110/2] via 10.1.12.2, 00:12:41, GigabitEthernet0/0
```

الـ Cost متساوٍ (2) عبر R2 وعبر R3، فيستخدم R1 الطريقين معاً.

**مثال IPv6:**

```text
R1# show ipv6 route ospf
O   2001:DB8:0:20::/64 [110/2]
     via FE80::2, GigabitEthernet0/0
```

**مقارنة أشكال العنوان التالي:**

| الشكل في الجدول | مثال | يحتاج بحثاً متكرراً؟ | ملاحظة |
|---|---|---|---|
| عنوان تالٍ وInterface | `via 10.1.12.2, ..., GigabitEthernet0/0` | لا | الشكل المعتاد لمسارات OSPF |
| عنوان تالٍ فقط | `via 203.0.113.1` | نعم | Static Route بعنوان تالٍ |
| Interface فقط | `is directly connected, GigabitEthernet0/2` | لا | الوجهة على الشبكة نفسها، أو Static Route بـ Interface |
| Link-local وInterface | `via FE80::2, GigabitEthernet0/0` | لا | الشكل المعتاد في IPv6 |

#### الأخطاء الشائعة

- **عنوان تالٍ غير مباشر الوصول.** إذا كتبت مساراً ثابتاً بعنوان تالٍ لا يقع على أي شبكة متصلة ولا يوجد مسار إليه، فلن يُثبَّت المسار في الجدول أصلاً.
- **كتابة عنوان الـ Router نفسه كعنوان تالٍ** بدل عنوان الـ Neighbor، وهو خطأ شائع عند النسخ بين الطرفين.
- **Static Route بـ Ethernet Interface فقط دون عنوان تالٍ.** يعمل فقط إذا كان الـ Neighbor يرد على **Proxy ARP**، ويملأ جدول ARP بإدخال لكل وجهة؛ الأفضل كتابة العنوان التالي.
- **عنوان Link-local بلا Interface** في مسار IPv6 ثابت؛ يرفضه IOS أو لا يعمل.

#### استكشاف الأعطال

1. اعرض المسار بـ `show ip route <الوجهة>` وسجّل العنوان التالي.
2. اعرض المسار إلى العنوان التالي نفسه؛ يجب أن ينتهي البحث بشبكة متصلة.
3. افحص `show ip arp <العنوان التالي>`: إذا كان الإدخال `Incomplete` فالمشكلة في الطبقة الثانية أو في الـ Neighbor نفسه.
4. اختبر بـ `ping <العنوان التالي>`، ثم `traceroute <الوجهة>` لترى أين يتوقف المسار فعلاً.

#### نقاط مهمة للامتحان

- العنوان التالي يظهر بعد `via`، ويتبعه في المسارات الديناميكية الـ Exit Interface.
- الـ Static Route بعنوان تالٍ فقط يحتاج بحثاً متكرراً، ولا يُثبَّت إذا لم يكن العنوان التالي قابلاً للوصول.
- الـ Destination IP ثابت طوال الرحلة، أما الـ Destination MAC فيتغير في كل Hop إلى عنوان الـ Next-hop Router.
- في IPv6 العنوان التالي لمسارات البروتوكولات عادة Link-local `FE80::`، ويجب أن يرافقه اسم الـ Interface.
- عدة أسطر `via` تحت Prefix واحد تعني ECMP بـ Metric متساوٍ.

#### أسئلة مراجعة

1. ما المقصود بالبحث المتكرر في الـ Routing Table؟
   <details><summary>الإجابة</summary>أن الـ Router يجد للوجهة عنواناً تالياً دون Interface، فيبحث مرة أخرى في الجدول عن العنوان التالي نفسه ليعرف الـ Exit Interface.</details>
2. عند انتقال Packet من R1 إلى R2، أي عنوان في الـ Frame يتغير وأيها يبقى كما هو؟
   <details><summary>الإجابة</summary>يتغير الـ Destination MAC ليصير عنوان الـ Interface في R2، ويبقى الـ Destination IP كما هو.</details>
3. لماذا تظهر العناوين التالية في مسارات OSPFv3 بصيغة `FE80::`؟
   <details><summary>الإجابة</summary>لأن الـ Routers في IPv6 تتبادل رسائل التوجيه بعناوين الربط المحلي، فيكون مصدر الإعلان، وبالتالي العنوان التالي، عنوان Link-local.</details>
4. ماذا يعني ظهور سطرين `via` تحت Prefix واحد؟
   <details><summary>الإجابة</summary>أن للـ Prefix مسارين بالـ Metric نفسه، فيوزع الـ Router الحركة عليهما (ECMP).</details>
5. ما الأشكال الثلاثة التي يمكن أن يُكتب بها Static Route من حيث العنوان التالي؟
   <details><summary>الإجابة</summary>بعنوان تالٍ فقط (يحتاج بحثاً متكرراً)، أو بـ Exit Interface فقط (مسار متصل مباشرة)، أو بالاثنين معاً (Fully specified)، وهو الأفضل على Ethernet Links.</details>

#### اللابات وبنك الأسئلة

- [Lab 09-01: الـ Static Routes والافتراضية والـ Host Routes والعائمة](../../../ccna/09-static-routing/labs/ccna-lab-09-01-static-floating-routes/README.md) — المستوى الأساسي.
- [Lab 21-01: أساسيات RIPv2](../../../ccna/21-rip-ripv2-ripng/labs/ccna-lab-21-01-ripv2-basics/README.md) — المستوى الأساسي.
- [Lab 22-01: IS-IS في Area واحدة](../../../ccna/22-is-is/labs/ccna-lab-22-01-single-area-isis/README.md) — المستوى الأساسي.
- [Lab 09-02: توجيه ثابت متعدد المواقع مع مسارات الـ Summarization والإسقاط](../../../ccna/09-static-routing/labs/ccna-lab-09-02-multisite-summary-routes/README.md) — المستوى المتوسط.
- [Lab 07-03: البحث عن أعطال التوجيه بين VLANs](../../../ccna/07-inter-vlan-routing/labs/ccna-lab-07-03-inter-vlan-fault-hunt/README.md) — المستوى المتقدم.
- [Lab 09-03: استكشاف أعطال التوجيه الثابت وفشل التحويل الاحتياطي](../../../ccna/09-static-routing/labs/ccna-lab-09-03-static-failover-troubleshooting/README.md) — المستوى المتقدم.
- [بنك أسئلة الموضوع 3.1.d](../../../questions/ccna-200-301-v1.1/3.1.d.yaml) — 20 سؤالاً، ويمكن حلها في [محاكي الامتحانات](../../../exam/index.html) من «اختبار موضوع».
- [وحدة CCNA 09: التوجيه الثابت](../../../ccna/09-static-routing/README.md) للشرح الكامل بالإنجليزية.
- [وحدة CCNA 10: OSPF](../../../ccna/10-ospf/README.md) للشرح الكامل بالإنجليزية.

<a id="topic-3.1.e"></a>
### 3.1.e — المسافة الإدارية في جدول التوجيه (Administrative distance)

#### الشرح

**الـ Administrative Distance (AD)** رقم من 0 إلى 255 يعبر عن **درجة ثقة** الـ Router بمصدر المسار: كلما صغر الرقم زادت الثقة. يظهر في الـ Routing Table داخل القوسين المربعين قبل الشرطة المائلة، فالسطر `O 10.2.20.0/24 [110/2]` يعني أن الـ Administrative Distance 110 والـ Metric 2.

لماذا نحتاج هذا الرقم؟ لأن الـ Router قد يعرف الـ Prefix نفسه من أكثر من مصدر في الوقت نفسه: من OSPF ومن Static Route مثلاً. والـ Metrics لا تصلح للمقارنة بين بروتوكولين، فـ OSPF Cost وعدد الـ Hops في RIP وحدات مختلفة تماماً. الـ Administrative Distance هي «الحَكَم» بين المصادر، والقيم الافتراضية التي يجب حفظها:

| المصدر | القيمة الافتراضية للـ Administrative Distance |
|---|---|
| متصل مباشرة (Connected) | 0 |
| ثابت (Static) | 1 |
| External BGP (eBGP) | 20 |
| Internal EIGRP | 90 |
| OSPF | 110 |
| IS-IS | 115 |
| RIP | 120 |
| External EIGRP | 170 |
| Internal BGP (iBGP) | 200 |
| غير موثوق (Unknown) | 255 |

القيمة 255 تعني «لا تثق بهذا المسار أبداً»، والمسار الذي يحملها لا يدخل الجدول. والقيمة 0 خاصة بالشبكات المتصلة، ولا يمكن لأي مصدر آخر أن يتفوق عليها.

نقطتان دقيقتان:

- **الـ Administrative Distance قيمة محلية.** لا تنتقل داخل رسائل البروتوكول، وكل Router يطبق قيمه هو. يمكن تغييرها: للـ Static Route بإضافة رقم في نهاية الأمر (وهذا أساس **الـ Floating Static Route**، القسم 3.3.d)، ولـ OSPF بالأمر `distance` داخل `router ospf`.
- **ما يظهر في الجدول هو الفائز فقط.** إذا عرف الـ Router الـ Prefix من OSPF ومن Static Route، فسيعرض الـ Static Route وحده، ويبقى مسار OSPF في قاعدة بيانات OSPF جاهزاً ليُثبَّت إذا اختفى الـ Static Route.

في المسارات المتصلة تظهر المسافة في الأمر التفصيلي `show ip route <الشبكة>` بالشكل `distance 0`، أما في جدول IPv6 فتظهر حتى للمسارات المتصلة في السطر نفسه مثل `C 2001:DB8:0:10::/64 [0/0]`.

#### مثال عملي

**قراءة المسافة من الجدول:**

```text
S*    0.0.0.0/0 [1/0] via 203.0.113.1
O        10.2.20.0/24 [110/2] via 10.1.12.2, 00:12:41, GigabitEthernet0/0
```

الـ Default Route هنا Static (AD = 1، والـ Metric 0)، ومسار OSPF بمسافة 110 وCost 2.

**تجربة: مصدران للـ Prefix نفسه.** أضاف مسؤول على R1 مساراً ثابتاً إلى شبكة يعرفها R1 أصلاً عبر OSPF:

```text
R1(config)# ip route 10.2.20.0 255.255.255.0 10.1.13.2
R1(config)# end
R1# show ip route 10.2.20.0
Routing entry for 10.2.20.0/24
  Known via "static", distance 1, metric 0
  Routing Descriptor Blocks:
  * 10.1.13.2
      Route metric is 0, traffic share count is 1
```

الـ Static Route (1) تغلب على OSPF (110)، وصارت الحركة تذهب عبر R3 بدل R2 رغم أن OSPF يرى R2 أقرب. هذا قد يكون مقصوداً أو خطأً، والجدول وحده يخبرك.

**تعديل المسافة:** لو أُضيف الرقم 120 في نهاية الأمر نفسه:

```text
R1(config)# no ip route 10.2.20.0 255.255.255.0 10.1.13.2
R1(config)# ip route 10.2.20.0 255.255.255.0 10.1.13.2 120
```

فسيعود مسار OSPF (110 أقل من 120) إلى الجدول، ويبقى الـ Static Route احتياطياً لا يظهر إلا إذا سقط مسار OSPF.

#### الأخطاء الشائعة

- **مقارنة الـ Administrative Distance بين Prefixes مختلفة الطول.** المسافة تحسم فقط بين مسارات للـ Prefix نفسه والـ Mask نفسه. `10.2.0.0/16` من مصدر ثابت لا «يتغلب» على `10.2.20.0/24` من OSPF؛ الاثنان يدخلان الجدول.
- **الخلط بين المسافة والـ Metric.** في `[110/2]` الرقم الأول للمسافة والثاني للـ Metric.
- **الظن أن المسافة تُعلن للـ Neighbors.** هي قرار محلي في كل Router.
- **نسيان أن External EIGRP (170) أضعف من OSPF (110)** بينما Internal EIGRP (90) أقوى منه.

#### استكشاف الأعطال

1. إذا ظهر Prefix بمصدر غير متوقع، فاعرض `show ip route <البادئة>` وسجّل السطر `Known via` والمسافة.
2. ابحث عن المصدر المنافس: `show ip ospf database` أو `show ip ospf rib` لتتأكد أن OSPF يعرف الـ Prefix لكنه خسر.
3. راجع الـ Static Routes بـ `show running-config | include ip route` وانتبه إلى أي رقم في نهاية السطر.
4. بعد أي تعديل، أعد عرض المسار للتأكد من أن المصدر الصحيح هو المثبت.

#### نقاط مهمة للامتحان

- القيم الافتراضية: متصل 0، ثابت 1، eBGP 20، EIGRP 90، OSPF 110، IS-IS 115، RIP 120، External EIGRP 170، iBGP 200، غير موثوق 255.
- الـ Administrative Distance هي الرقم الأول داخل `[AD/Metric]`.
- الأصغر أفضل، والقيمة 255 تمنع تثبيت المسار نهائياً.
- الـ Administrative Distance قيمة محلية لا تُعلن للـ Neighbors، وتُغيّر للـ Static Route برقم في آخر الأمر.
- لا تُستخدم المسافة إلا للمقارنة بين مسارات للـ Prefix نفسه بالطول نفسه.

#### أسئلة مراجعة

1. يعرف أحد الـ Routers الـ Prefix `10.50.0.0/16` من OSPF ومن RIP. أيهما يُثبَّت ولماذا؟
   <details><summary>الإجابة</summary>مسار OSPF، لأن مسافته الإدارية 110 أصغر من مسافة RIP 120.</details>
2. ماذا يحدث لـ Static Route مسافته الإدارية 255؟
   <details><summary>الإجابة</summary>لا يُثبَّت في الـ Routing Table أبداً، لأن القيمة 255 تعني أن المصدر غير موثوق.</details>
3. في السطر `D 172.16.8.0/22 [90/3072]`، ما الـ Administrative Distance وما المصدر؟
   <details><summary>الإجابة</summary>المسافة 90 والمصدر Internal EIGRP (الرمز `D`).</details>
4. لماذا لا تُعد مقارنة OSPF Metric بـ RIP Metric طريقة صالحة لاختيار المسار؟
   <details><summary>الإجابة</summary>لأن المقياسين بوحدتين مختلفتين (Cost مقابل عدد Hops)، ولهذا وُضعت الـ Administrative Distance لتحسم بين المصادر.</details>
5. ما الـ Administrative Distance التي يجب أن تعطيها لـ Static Route حتى يكون احتياطياً لمسار يعرفه الـ Router من Internal EIGRP فقط؟
   <details><summary>الإجابة</summary>أي قيمة أكبر من 90، مثل 95 أو 100، حتى يفوز EIGRP ما دام موجوداً.</details>

#### اللابات وبنك الأسئلة

- [Lab 09-01: الـ Static Routes والافتراضية والـ Host Routes والعائمة](../../../ccna/09-static-routing/labs/ccna-lab-09-01-static-floating-routes/README.md) — المستوى الأساسي.
- [Lab 21-01: أساسيات RIPv2](../../../ccna/21-rip-ripv2-ripng/labs/ccna-lab-21-01-ripv2-basics/README.md) — المستوى الأساسي.
- [Lab 22-01: IS-IS في Area واحدة](../../../ccna/22-is-is/labs/ccna-lab-22-01-single-area-isis/README.md) — المستوى الأساسي.
- [Lab 09-04: Floating Static Route احتياطي لمسار OSPF](../../../ccna/09-static-routing/labs/ccna-lab-09-04-floating-static-backup-for-ospf/README.md) — المستوى المتوسط.
- [Lab 16-03: أدوات الاستكشاف وIP SLA وتوثيق التذاكر](../../../ccna/16-network-troubleshooting/labs/ccna-lab-16-03-tools-sla-ticketing/README.md) — المستوى المتوسط.
- [Lab 09-03: استكشاف أعطال التوجيه الثابت وفشل التحويل الاحتياطي](../../../ccna/09-static-routing/labs/ccna-lab-09-03-static-failover-troubleshooting/README.md) — المستوى المتقدم.
- [بنك أسئلة الموضوع 3.1.e](../../../questions/ccna-200-301-v1.1/3.1.e.yaml) — 20 سؤالاً، ويمكن حلها في [محاكي الامتحانات](../../../exam/index.html) من «اختبار موضوع».
- [وحدة CCNA 09: التوجيه الثابت](../../../ccna/09-static-routing/README.md) للشرح الكامل بالإنجليزية.
- [وحدة CCNA 10: OSPF](../../../ccna/10-ospf/README.md) للشرح الكامل بالإنجليزية.

<a id="topic-3.1.f"></a>
### 3.1.f — المقياس في جدول التوجيه (Metric)

#### الشرح

**الـ Metric** هو الرقم الذي يستخدمه الـ Routing Protocol للمفاضلة بين عدة طرق إلى الـ Prefix نفسه **داخل البروتوكول ذاته**. يظهر في الجدول بعد الشرطة المائلة داخل القوسين: في `[110/2]` الـ Metric 2. والقاعدة بسيطة: **الـ Metric الأصغر أفضل**.

كل بروتوكول يحسب مقياسه بطريقة مختلفة:

- **OSPF:** الـ Metric هو **الـ Cumulative Cost**، أي مجموع قيم الـ Cost لكل Exit Interface على طول الطريق من الـ Router إلى الـ Prefix. ويُحسب الـ Interface Cost افتراضياً هكذا: **الـ Reference bandwidth** ÷ عرض نطاق الـ Interface، والمرجعي الافتراضي 100 Mbps، مع تقريب الناتج إلى الأسفل وحد أدنى 1.
- **RIP:** الـ Metric **عدد الـ Hops (Hop count)**، والحد الأقصى 15؛ القيمة 16 تعني «لا يمكن الوصول».
- **EIGRP:** يستخدم Metric مركباً يعتمد افتراضياً على أقل عرض نطاق على الطريق ومجموع التأخير، ويظهر بأرقام كبيرة مثل `3072` أو `130816`.
- **الـ Static Route والمتصل:** الـ Metric 0.

لاحظ في جدول OSPF أن الـ Cost يُحسب على **الـ Exit Interfaces** فقط في اتجاه الوجهة. فالطريق من R1 إلى شبكة LAN على R2 يمر بالـ Interface في R1 نحو R2 (Cost قدره 1 لـ GigabitEthernet بالمرجع الافتراضي) ثم بالـ Interface في R2 على الشبكة نفسها (1)، فيكون المجموع 2. وهذا يفسر لماذا ظهرت كل المسارات في جدول R1 بالقيمة `[110/2]`.

مشكلة شائعة بالمرجع الافتراضي: كل Interface سرعتها 100 Mbps أو أكثر تأخذ الـ Cost 1، فلا يميز OSPF بين FastEthernet وGigabitEthernet و10GigabitEthernet. الحل هو رفع المرجع بالأمر `auto-cost reference-bandwidth` بالقيمة نفسها على **كل** الـ Routers، أو ضبط الـ Cost مباشرة على الـ Interface بـ `ip ospf cost`.

إذا تساوى Metric طريقين إلى الـ Prefix نفسه، يثبت الـ Router الطريقين معاً ويوزع الحمل بينهما؛ وOSPF يقبل افتراضياً حتى أربعة طرق متساوية، ويمكن تغيير ذلك بـ `maximum-paths`.

#### مثال عملي

**حساب OSPF Cost:** نتحقق من القيم بالمعادلة: الـ Cost = المرجع ÷ الـ Bandwidth، مقرباً للأسفل، ولا يقل عن 1.

| الـ Interface | الـ Bandwidth | الـ Cost بالمرجع 100 Mbps | الـ Cost بالمرجع 10,000 Mbps |
|---|---|---|---|
| Serial (T1) | 1.544 Mbps | 64 | 6476 |
| FastEthernet | 100 Mbps | 1 | 100 |
| GigabitEthernet | 1,000 Mbps | 1 | 10 |
| 10GigabitEthernet | 10,000 Mbps | 1 | 1 |

**رفع المرجع وأثره على الجدول (مخرجات تمثيلية):**

```text
R1(config)# router ospf 1
R1(config-router)# auto-cost reference-bandwidth 10000
% OSPF: Reference bandwidth is changed.
        Please ensure reference bandwidth is consistent across all routers.
R1(config-router)# end
R1# show ip ospf interface brief
Interface    PID   Area            IP Address/Mask    Cost  State Nbrs F/C
Lo0          1     0               10.0.0.1/32        1     LOOP  0/0
Gi0/0        1     0               10.1.12.1/30       10    P2P   1/1
Gi0/1        1     0               10.1.13.1/30       10    P2P   1/1
Gi0/2        1     0               192.168.10.1/24    10    DR    0/0
```

بعد تطبيق الأمر نفسه على R2 وR3، يصير المسار من R1 إلى شبكة R2 بـ Cost 10 + 10 = 20:

```text
O        10.2.20.0/24 [110/20] via 10.1.12.2, 00:00:41, GigabitEthernet0/0
```

#### الأخطاء الشائعة

- **مقارنة الـ Metrics بين بروتوكولين مختلفين.** الـ Metric لا يُقارن إلا داخل البروتوكول نفسه؛ بين البروتوكولات تحسم الـ Administrative Distance.
- **رفع المرجع على Router واحد فقط.** فتصير التكاليف غير متسقة، ويختار OSPF طرقاً غير منطقية.
- **حساب الـ Cost على الـ Ingress Interface** بدل الـ Exit Interface.
- **نسيان أن تغيير `bandwidth` على الـ Interface يغير OSPF Cost** ويؤثر أيضاً في بروتوكولات أخرى وفي حسابات الـ QoS.

#### استكشاف الأعطال

1. إذا اختار OSPF طريقاً غير المتوقع، فاعرض `show ip ospf interface brief` على كل Router في الطريقين واجمع التكاليف يدوياً.
2. تأكد من اتساق المرجع: `show ip ospf | include Reference` على كل Router.
3. ابحث عن `ip ospf cost` أو `bandwidth` مضبوطين يدوياً في `show running-config interface <if>`.
4. إذا اختفى الـ Load Balancing المتوقع، فقارن المقياسين في `show ip route <البادئة>`؛ اختلاف بمقدار 1 يكفي لإلغاء ECMP.

#### نقاط مهمة للامتحان

- الـ Metric هو الرقم الثاني داخل `[AD/Metric]`، والأصغر أفضل، ولا يقارن إلا داخل البروتوكول نفسه.
- OSPF Cost = 100 Mbps ÷ الـ Bandwidth افتراضياً، مقرباً للأسفل وبحد أدنى 1، فكل الـ Interfaces من 100 Mbps فأعلى تكلفتها 1.
- `auto-cost reference-bandwidth` يُضبط بالقيمة نفسها على كل الـ Routers، ويُكتب بوحدة Mbps.
- RIP يستخدم عدد الـ Hops وحده بحد أقصى 15، و16 تعني غير قابل للوصول.
- تساوي الـ Metric يؤدي إلى ECMP، وOSPF يثبت حتى أربعة طرق افتراضياً.

#### أسئلة مراجعة

1. ما OSPF Cost لـ FastEthernet Interface إذا كان المرجع 1,000 Mbps؟
   <details><summary>الإجابة</summary>1000 ÷ 100 = 10.</details>
2. طريقان إلى الـ Prefix نفسه في OSPF: الأول عبر ثلاث Interfaces قيمة الـ Cost لكل منها 10، والثاني عبر اثنتين من الـ Interfaces قيمة الـ Cost لكل منهما 20. أيهما يُختار؟
   <details><summary>الإجابة</summary>الأول، لأن مجموعه 30 وهو أقل من 40.</details>
3. ماذا يعني الـ Metric 16 في RIP؟
   <details><summary>الإجابة</summary>أن الوجهة غير قابلة للوصول، لأن الحد الأقصى لعدد الـ Hops في RIP هو 15.</details>
4. بالمرجع الافتراضي، لماذا تحمل GigabitEthernet Interface وFastEthernet Interface الـ Cost نفسه في OSPF؟
   <details><summary>الإجابة</summary>لأن 100 ÷ 1000 = 0.1 و100 ÷ 100 = 1، والـ Cost لا يقل عن 1، فتصير قيمة الاثنتين 1.</details>
5. ما قيمة الـ Metric للـ Static Route وللمسار المتصل في الجدول؟
   <details><summary>الإجابة</summary>صفر في الحالتين، مثل `[1/0]` للثابت و`[0/0]` للمتصل في IPv6.</details>

#### اللابات وبنك الأسئلة

- [Lab 10-01: OSPFv2 في Area واحدة](../../../ccna/10-ospf/labs/ccna-lab-10-01-single-area-ospfv2/README.md) — المستوى الأساسي.
- [Lab 21-01: أساسيات RIPv2](../../../ccna/21-rip-ripv2-ripng/labs/ccna-lab-21-01-ripv2-basics/README.md) — المستوى الأساسي.
- [Lab 22-01: IS-IS في Area واحدة](../../../ccna/22-is-is/labs/ccna-lab-22-01-single-area-isis/README.md) — المستوى الأساسي.
- [Lab 10-02: نوع الشبكة نقطة إلى نقطة وOSPFv3](../../../ccna/10-ospf/labs/ccna-lab-10-02-ospf-p2p-and-ospfv3/README.md) — المستوى المتوسط.
- [Lab 22-02: IS-IS متعدد الـ Areas مع IPv6](../../../ccna/22-is-is/labs/ccna-lab-22-02-multi-area-isis-ipv6/README.md) — المستوى المتوسط.
- [Lab 10-03: استكشاف أعطال OSPFv2 في الـ Area 0](../../../ccna/10-ospf/labs/ccna-lab-10-03-ospf-troubleshooting/README.md) — المستوى المتقدم.
- [Lab 21-03: استكشاف أعطال RIP](../../../ccna/21-rip-ripv2-ripng/labs/ccna-lab-21-03-rip-troubleshooting/README.md) — المستوى المتقدم.
- [بنك أسئلة الموضوع 3.1.f](../../../questions/ccna-200-301-v1.1/3.1.f.yaml) — 20 سؤالاً، ويمكن حلها في [محاكي الامتحانات](../../../exam/index.html) من «اختبار موضوع».
- [وحدة CCNA 09: التوجيه الثابت](../../../ccna/09-static-routing/README.md) للشرح الكامل بالإنجليزية.
- [وحدة CCNA 10: OSPF](../../../ccna/10-ospf/README.md) للشرح الكامل بالإنجليزية.

<a id="topic-3.1.g"></a>
### 3.1.g — بوابة الملاذ الأخير (Gateway of last resort)

#### الشرح

**الـ Gateway of last resort** هو العنوان التالي الذي يرسل إليه الـ Router أي Packet لا تطابق وجهتها أي Prefix آخر في جدوله. ويُبنى من **الـ Default route**، وهو الـ Prefix `0.0.0.0/0` في IPv4 أو `::/0` في IPv6. ولأن طول هذا الـ Prefix صفر، فهو يطابق كل العناوين، لكنه الأقصر على الإطلاق، فلا يُستخدم إلا عندما لا يجد الـ Router Prefix أطول. لهذا سُميت «الملاذ الأخير».

يعرض IOS حالته في سطر مستقل أعلى `show ip route`، وله صيغتان:

- `Gateway of last resort is 203.0.113.1 to network 0.0.0.0` أي يوجد Default Route وعنوانه التالي `203.0.113.1`.
- `Gateway of last resort is not set` أي لا يوجد Default Route، فأي Packet لا تطابق Prefix محدداً **تُسقط**، ويرد الـ Router غالباً برسالة ICMP «الوجهة غير قابلة للوصول» (Destination unreachable).

من أين يأتي الـ Default Route؟

- **Static Route:** `ip route 0.0.0.0 0.0.0.0 <عنوان تالٍ>` ويظهر بالرمز `S*`. هذا هو الأشيع على الـ Edge Router المتصل بمزود الإنترنت.
- **بروتوكول ديناميكي:** يعلن الـ Edge Router الـ Default Route في OSPF بالأمر `default-information originate`، فيظهر عند الـ Internal Routers بالرمز `O*E2`. بهذا لا تحتاج إلى كتابة Default Route على كل Internal Router.
- **في IPv6:** `ipv6 route ::/0 <عنوان تالٍ>` على الـ Router، وقد يتعلمه الـ Router أيضاً من رسائل **إعلان الـ Router (Router Advertisement)** إذا ضُبطت الـ Interface لتأخذ عنوانها تلقائياً بـ `ipv6 address autoconfig default` (الكلمة `default` هي التي تثبت الـ Default Route، ويظهر بالرمز `ND`).

النجمة `*` بعد الرمز تعني أن المسار **مرشح ليكون الـ Default Route**. وفي الشبكات الصغيرة ذات المخرج الواحد، يكفي Default Route واحد ليختصر جدولاً كان سيحتوي آلاف الـ Prefixes.

مسألة دقيقة: على **Switch من الطبقة الثانية** أو Router أُوقف فيه التوجيه بـ `no ip routing`، يُستخدم الأمر `ip default-gateway` ليصل الجهاز نفسه إلى الشبكات البعيدة لأغراض الإدارة. أما على Router يعمل فيه التوجيه فهذا الأمر **لا يؤثر** في توجيه الـ Packets، والمطلوب هو Default Route حقيقي.

#### مثال عملي

**إنشاء الـ Default Route على R1 والتحقق منه:**

```text
R1(config)# ip route 0.0.0.0 0.0.0.0 203.0.113.1
R1(config)# ipv6 unicast-routing
R1(config)# ipv6 route ::/0 2001:db8:ffff::1
R1(config)# end
R1# show ip route | include Gateway|0.0.0.0/0
Gateway of last resort is 203.0.113.1 to network 0.0.0.0
S*    0.0.0.0/0 [1/0] via 203.0.113.1
```

**نشره في OSPF ليراه R2 وR3:**

```text
R1(config)# router ospf 1
R1(config-router)# default-information originate
R1(config-router)# end

R2# show ip route | include Gateway|0.0.0.0/0
Gateway of last resort is 10.1.12.1 to network 0.0.0.0
O*E2  0.0.0.0/0 [110/1] via 10.1.12.1, 00:00:18, GigabitEthernet0/0
```

لاحظ أن الـ Metric عند R2 هو 1 وليس مجموع التكاليف، لأن المسار خارجي من النوع E2 الذي يبقى مقياسه ثابتاً داخل OSPF.

**تتبع Packet:** وصلت إلى R2 Packet وجهتها `198.51.100.7`. لا يوجد في جدول R2 أي Prefix يحتوي هذا العنوان سوى `0.0.0.0/0`، فيرسلها R2 إلى `10.1.12.1` (أي R1)، وR1 بدوره لا يجد غير مساره الافتراضي فيرسلها إلى مزود الخدمة `203.0.113.1`.

**مقارنة طرق الحصول على الـ Gateway of last resort:**

| الطريقة | الأمر | الرمز في الجدول | الـ Administrative Distance | متى تُستخدم |
|---|---|---|---|---|
| IPv4 Static Route | `ip route 0.0.0.0 0.0.0.0 <next-hop>` | `S*` | 1 | Edge Router بمخرج واحد |
| IPv6 Static Route | `ipv6 route ::/0 <next-hop>` | `S` | 1 | المثل في IPv6 |
| من OSPF | `default-information originate` على الحافة | `O*E2` | 110 | الـ Internal Routers |
| Gateway للإدارة | `ip default-gateway <address>` | لا يظهر | — | Switch لا يوجه الـ Packets |

#### الأخطاء الشائعة

- **استخدام `ip default-gateway` على Router يوجه الـ Packets** وتوقع أن يعمل كـ Default Route.
- **`default-information originate` دون Default Route محلي.** لا يعلن R1 شيئاً ما لم يكن في جدوله Default Route، إلا إذا أُضيفت الكلمة `always`، وهي قد تسبب ثقباً أسود إذا انقطع الـ Link الخارجي.
- **مساران افتراضيان يدفع كل منهما للآخر**، فتدور الـ Packets في Loop حتى ينتهي TTL؛ يظهر ذلك في `traceroute` كتكرار للعنوانين نفسيهما.
- **نسيان `ipv6 unicast-routing`** فلا يوجه الـ Router الـ IPv6 Packets أصلاً.

#### استكشاف الأعطال

1. انظر أولاً إلى سطر `Gateway of last resort`. إذا كان `not set` فابدأ من هنا.
2. إذا كان الـ Default Route ثابتاً، فتحقق من أن العنوان التالي قابل للوصول: `ping 203.0.113.1`.
3. إذا كان متعلماً من OSPF، فافحص الـ Edge Router: هل لديه Default Route، وهل ضُبط عليه `default-information originate`؟
4. استخدم `traceroute` إلى عنوان خارجي: إذا تكرر عنوانان بالتناوب فهناك Routing Loop بين مسارين افتراضيين.

#### نقاط مهمة للامتحان

- الـ Gateway of last resort يُبنى من الـ Default Route `0.0.0.0/0` أو `::/0`، ويظهر في سطر مستقل أعلى `show ip route`.
- `Gateway of last resort is not set` تعني أن الـ Packets غير المطابقة تُسقط.
- الأمر `ip route 0.0.0.0 0.0.0.0 <next-hop>` ينشئ `S*`، و`default-information originate` في OSPF ينشره فيظهر `O*E2` بـ Metric 1.
- `default-information originate` يحتاج مساراً افتراضياً في الجدول، إلا مع `always`.
- `ip default-gateway` لأجهزة لا توجه الـ Packets (Switch من الطبقة الثانية أو `no ip routing`).

#### أسئلة مراجعة

1. ماذا يفعل Router بـ Packet لا تطابق أي Prefix وسطر جدوله يقول `Gateway of last resort is not set`؟
   <details><summary>الإجابة</summary>يسقطها، ويرسل غالباً إلى المصدر رسالة ICMP بأن الوجهة غير قابلة للوصول.</details>
2. لماذا لا يُستخدم الـ Default Route لـ Packet وجهتها `10.2.20.9` إذا كانت `10.2.20.0/24` في الجدول؟
   <details><summary>الإجابة</summary>لأن `/24` أطول من `/0`، والـ Router يختار دائماً أطول Prefix مطابق.</details>
3. بأي رمز يظهر عند الـ Internal Routers مسار Default Route أعلنه الـ Edge Router بالأمر `default-information originate`؟
   <details><summary>الإجابة</summary>`O*E2`.</details>
4. ما الأمر الذي يُنشئ مساراً افتراضياً ثابتاً في IPv6 نحو `2001:db8:ffff::1`؟
   <details><summary>الإجابة</summary>`ipv6 route ::/0 2001:db8:ffff::1`، بعد تفعيل `ipv6 unicast-routing`.</details>
5. لديك Switch من الطبقة الثانية عنوان إدارته `192.168.10.20` لا يستطيع مسؤول من شبكة بعيدة الوصول إليه، بينما يصل إليه المستخدمون على الشبكة نفسها. ما الإعداد الناقص غالباً؟
   <details><summary>الإجابة</summary>`ip default-gateway 192.168.10.1` على الـ Switch، حتى يعرف أين يرسل الردود الموجهة إلى شبكات بعيدة.</details>

#### اللابات وبنك الأسئلة

- [Lab 09-01: الـ Static Routes والافتراضية والـ Host Routes والعائمة](../../../ccna/09-static-routing/labs/ccna-lab-09-01-static-floating-routes/README.md) — المستوى الأساسي.
- [Lab 10-01: OSPFv2 في Area واحدة](../../../ccna/10-ospf/labs/ccna-lab-10-01-single-area-ospfv2/README.md) — المستوى الأساسي.
- [Lab 07-02: التوجيه بين VLANs على Switch متعدد الطبقات](../../../ccna/07-inter-vlan-routing/labs/ccna-lab-07-02-multilayer-switch-svi/README.md) — المستوى المتوسط.
- [Lab 21-02: مصادقة RIPv2 والـ Default Route وRIPng](../../../ccna/21-rip-ripv2-ripng/labs/ccna-lab-21-02-ripv2-auth-default-ripng/README.md) — المستوى المتوسط.
- [Lab 22-02: IS-IS متعدد الـ Areas مع IPv6](../../../ccna/22-is-is/labs/ccna-lab-22-02-multi-area-isis-ipv6/README.md) — المستوى المتوسط.
- [Lab 10-03: استكشاف أعطال OSPFv2 في الـ Area 0](../../../ccna/10-ospf/labs/ccna-lab-10-03-ospf-troubleshooting/README.md) — المستوى المتقدم.
- [بنك أسئلة الموضوع 3.1.g](../../../questions/ccna-200-301-v1.1/3.1.g.yaml) — 21 سؤالاً، ويمكن حلها في [محاكي الامتحانات](../../../exam/index.html) من «اختبار موضوع».
- [وحدة CCNA 09: التوجيه الثابت](../../../ccna/09-static-routing/README.md) للشرح الكامل بالإنجليزية.
- [وحدة CCNA 10: OSPF](../../../ccna/10-ospf/README.md) للشرح الكامل بالإنجليزية.

<a id="topic-3.2.a"></a>
### 3.2.a — أطول تطابق للبادئة (Longest prefix match)

#### الشرح

عندما تصل Packet إلى الـ Router، يقرأ الـ Destination IP ويبحث في الـ Routing Table عن كل الـ Prefixes التي تحتوي هذا العنوان. قد يجد Prefix واحد، وقد يجد عدة Prefixes متداخلة: Default Route `/0`، وملخص `/16`، وشبكة `/24`، وربما Host Route `/32`. القاعدة الحاسمة هنا هي **أطول تطابق للـ Prefix (Longest Prefix Match)**: يختار الـ Router الـ Prefix الذي يتطابق فيه **أكبر عدد من البتات** مع عنوان الوجهة، أي صاحب أطول Mask، لأنه الأكثر تحديداً.

ترتيب قرار التوجيه الافتراضي على Cisco Router هو:

1. **أطول تطابق للـ Prefix** عند الـ Forwarding: يُطبق على كل Packet.
2. **الـ Administrative Distance:** تُستخدم عند **بناء** الجدول، لتختار بين مصادر تقدم الـ Prefix نفسه بالطول نفسه.
3. **الـ Metric:** يُستخدم داخل البروتوكول الواحد ليختار بين طرق مختلفة للـ Prefix نفسه.

الفكرة الأساسية التي يخطئ فيها كثيرون: الـ Administrative Distance والـ Metric يحددان **أي مسار يدخل الجدول** لكل Prefix؛ ثم عند وصول الـ Packet لا يُنظر إلا إلى طول الـ Prefix. لهذا فإن مسار OSPF بطول `/24` يتغلب على Static Route بطول `/16` للـ Packets التي تقع في الـ `/24`، رغم أن الـ Static Route «أوثق».

كيف يطابق الـ Router؟ يطبق Mask كل Prefix على عنوان الوجهة بعملية AND، ويقارن الناتج بالـ Prefix. إذا تساويا فهناك تطابق. ثم يختار من المطابقات الأطول. في الأجهزة الحديثة يتم ذلك عبر جدول **CEF (Cisco Express Forwarding)** المبني مسبقاً من الـ Routing Table، بحيث يحدث البحث بسرعة عالية، لكن النتيجة المنطقية هي نفسها.

القاعدة نفسها تماماً في IPv6: مسار `/128` يتغلب على `/64`، و`/64` يتغلب على `/48`، و`::/0` لا يُستخدم إلا عند غياب أي تطابق آخر.

أهمية هذه القاعدة في التصميم: هي التي تسمح بوضع **ملخص** يغطي موقعاً كاملاً، مع **استثناء** أدق لشبكة واحدة فيه تذهب في طريق آخر، ومع **Default Route** لكل ما عدا ذلك. كل Packet ستذهب إلى أدق مسار يخصها.

#### مثال عملي

الـ Routing Table في R4 يحتوي هذه الـ Prefixes (وكلها مثبتة لأنها بأطوال مختلفة):

| الـ Prefix | المصدر | العنوان التالي |
|---|---|---|
| `0.0.0.0/0` | ثابت | `203.0.113.1` |
| `172.16.0.0/16` | ثابت | `10.4.1.2` |
| `172.16.5.0/24` | OSPF | `10.4.2.2` |
| `172.16.5.128/25` | OSPF | `10.4.3.2` |
| `172.16.5.128/26` | ثابت | `10.4.4.2` |

إلى أين تذهب كل Packet؟ (تحققنا من النتائج حسابياً):

| الوجهة | الـ Prefixes المطابقة | الأطول | العنوان التالي |
|---|---|---|---|
| `172.16.5.130` | `/0` و`/16` و`/24` و`/25` و`/26` | `172.16.5.128/26` | `10.4.4.2` |
| `172.16.5.200` | `/0` و`/16` و`/24` و`/25` | `172.16.5.128/25` | `10.4.3.2` |
| `172.16.5.20` | `/0` و`/16` و`/24` | `172.16.5.0/24` | `10.4.2.2` |
| `172.16.9.9` | `/0` و`/16` | `172.16.0.0/16` | `10.4.1.2` |
| `198.51.100.7` | `/0` فقط | `0.0.0.0/0` | `203.0.113.1` |

لماذا لا يطابق `172.16.5.200` الـ Prefix `/26`؟ لأن `172.16.5.128/26` ينتهي عند `172.16.5.191`.

**التحقق على الجهاز:** الأمر `show ip route <العنوان>` يطبق أطول تطابق ويعرض الـ Prefix الذي فاز مباشرة:

```text
R4# show ip route 172.16.5.200
Routing entry for 172.16.5.128/25
  Known via "ospf 1", distance 110, metric 3, type intra area
  ...
R4# show ip cef 172.16.5.200
172.16.5.128/25
  nexthop 10.4.3.2 GigabitEthernet0/3
```

#### الأخطاء الشائعة

- **تطبيق الـ Administrative Distance قبل طول الـ Prefix.** أطول Mask يفوز دائماً عند الـ Forwarding، مهما كان مصدره.
- **إهمال مدى الـ Prefix.** قبل أن تقول إن الـ Prefix يطابق العنوان، احسب بداية الشبكة ونهايتها.
- **الظن أن الـ Default Route يُستخدم إذا كان أدق Prefix «أبطأ».** الـ Metric لا يدخل في المقارنة بين Prefixes بأطوال مختلفة.
- **نسيان Host Route بطول `/32`** يسحب حركة Server واحد إلى طريق آخر، ويصعب اكتشافه إن لم تبحث عنه بالعنوان الكامل.

#### استكشاف الأعطال

1. لا تبحث في الجدول بعينك؛ استخدم `show ip route <عنوان الوجهة الكامل>` ليطبق الـ Router القاعدة بنفسه.
2. قارن النتيجة بـ `show ip cef <العنوان>`، فهو ما يُستخدم فعلاً في الـ Forwarding.
3. إذا ذهبت الحركة إلى طريق غير متوقع، فابحث عن Prefix أطول: `show ip route <الملخص> <القناع> longer-prefixes`.
4. في IPv6: `show ipv6 route <العنوان>` و`show ipv6 cef <العنوان>`.

#### نقاط مهمة للامتحان

- أطول تطابق للـ Prefix هو أول قاعدة في الـ Forwarding: أطول Mask يفوز مهما كانت الـ Administrative Distance أو الـ Metric.
- الـ Administrative Distance ثم الـ Metric يُستخدمان لاختيار ما يدخل الجدول لكل Prefix بعينه.
- الـ Default Route `/0` يطابق كل شيء ولكنه دائماً الخيار الأخير.
- `show ip route <عنوان>` و`show ip cef <عنوان>` يطبقان القاعدة ويعرضان الـ Prefix الذي فاز.
- القاعدة نفسها في IPv6: `/128` ثم `/64` ثم `/48` ثم `::/0`.

#### أسئلة مراجعة

1. في الجدول مسار OSPF إلى `10.10.10.0/24` وStatic Route إلى `10.10.0.0/16`. أي المسارين تستخدمه Packet وجهتها `10.10.10.5`؟
   <details><summary>الإجابة</summary>مسار OSPF، لأن `/24` أطول من `/16`. الـ Administrative Distance لا تدخل في المقارنة لأن الـ Prefixes هنا مختلفة.</details>
2. وأي مسار تستخدمه Packet وجهتها `10.10.20.5` في الجدول نفسه؟
   <details><summary>الإجابة</summary>الـ Static Route `10.10.0.0/16`، لأنها لا تقع في `10.10.10.0/24`.</details>
3. ما آخر عنوان يغطيه المسار `192.168.1.64/27`؟
   <details><summary>الإجابة</summary>مقدار القفزة 32، فالمدى من `.64` إلى `192.168.1.95`.</details>
4. ما الأمر الذي يعرض الـ Prefix الذي يستخدمه الـ Forwarding فعلياً لعنوان معين؟
   <details><summary>الإجابة</summary>`show ip cef <العنوان>`.</details>
5. في الجدول `192.168.0.0/16` و`192.168.4.0/22` و`192.168.5.0/24`. أي Prefix تستخدمه Packet وجهتها `192.168.6.1`؟
   <details><summary>الإجابة</summary>`192.168.4.0/22`، لأنه يغطي من `192.168.4.0` إلى `192.168.7.255`، و`/24` لا يطابق (يغطي `.5.x` فقط).</details>

#### اللابات وبنك الأسئلة

- [Lab 05-01: تصميم VLSM](../../../ccna/05-subnetting-and-vlsm/labs/ccna-lab-05-01-vlsm-design/README.md) — المستوى الأساسي.
- [Lab 09-01: الـ Static Routes والافتراضية والـ Host Routes والعائمة](../../../ccna/09-static-routing/labs/ccna-lab-09-01-static-floating-routes/README.md) — المستوى الأساسي.
- [Lab 05-02: الـ Summarization](../../../ccna/05-subnetting-and-vlsm/labs/ccna-lab-05-02-route-summarization/README.md) — المستوى المتوسط.
- [Lab 09-02: توجيه ثابت متعدد المواقع مع مسارات الـ Summarization والإسقاط](../../../ccna/09-static-routing/labs/ccna-lab-09-02-multisite-summary-routes/README.md) — المستوى المتوسط.
- [Lab 16-03: أدوات الاستكشاف وIP SLA وتوثيق التذاكر](../../../ccna/16-network-troubleshooting/labs/ccna-lab-16-03-tools-sla-ticketing/README.md) — المستوى المتوسط.
- [Lab 22-02: IS-IS متعدد الـ Areas مع IPv6](../../../ccna/22-is-is/labs/ccna-lab-22-02-multi-area-isis-ipv6/README.md) — المستوى المتوسط.
- [Lab 05-03: إعادة الترقيم وحل التداخل](../../../ccna/05-subnetting-and-vlsm/labs/ccna-lab-05-03-readdressing-overlap/README.md) — المستوى المتقدم.
- [Lab 09-05: الـ Host Routes لتوجيه الحركة وإسقاطها](../../../ccna/09-static-routing/labs/ccna-lab-09-05-host-route-steering-and-blackholing/README.md) — المستوى المتقدم.
- [بنك أسئلة الموضوع 3.2.a](../../../questions/ccna-200-301-v1.1/3.2.a.yaml) — 20 سؤالاً، ويمكن حلها في [محاكي الامتحانات](../../../exam/index.html) من «اختبار موضوع».
- [وحدة CCNA 09: التوجيه الثابت](../../../ccna/09-static-routing/README.md) للشرح الكامل بالإنجليزية.
- [وحدة CCNA 10: OSPF](../../../ccna/10-ospf/README.md) للشرح الكامل بالإنجليزية.

<a id="topic-3.2.b"></a>
### 3.2.b — المسافة الإدارية في قرار التمرير (Administrative distance)

#### الشرح

في القسم 3.1.e تعلمنا أن نقرأ الـ Administrative Distance في الجدول. هنا نتناول دورها في **عملية اتخاذ القرار**. الـ Router يمر بمرحلتين منفصلتين:

- **مرحلة بناء الجدول:** كل مصدر للمسارات (الـ Interfaces المتصلة، الـ Static Routes، OSPF، EIGRP...) يقدم مرشحيه إلى **مدير الـ RIB**. إذا قدم مصدران الـ Prefix **نفسه بالطول نفسه**، يثبت الـ Router المسار صاحب **أصغر Administrative Distance** ويضع الآخر جانباً.
- **مرحلة الـ Forwarding:** عند وصول Packet يختار الـ Router أطول Prefix مطابق من بين المسارات المثبتة فقط.

إذن الـ Administrative Distance **فاصل بين المصادر** لا بين الـ Prefixes. ولو حاولنا تلخيص منطق القرار كله في جملة: «لكل Prefix بعينه: أصغر Administrative Distance أولاً، ثم أصغر Metric داخل المصدر الفائز؛ ولكل Packet: أطول Prefix مطابق».

ما الذي يحدث للمسار الخاسر؟ لا يُحذف من مصدره. مسار OSPF الذي خسر يبقى في قاعدة بيانات OSPF، والـ Static Route الذي خسر يبقى في الإعدادات. إذا سقط المسار الفائز (انقطعت الـ Interface، أو سقط الـ Adjacency، أو لم يعد العنوان التالي قابلاً للوصول)، يقدم المصدر الخاسر مساره من جديد ويُثبَّت تلقائياً. هذه الآلية هي أساس **الـ Floating Static Route** في القسم 3.3.d: نعطي الـ Static Route مسافة أكبر من البروتوكول الديناميكي عمداً ليبقى احتياطياً.

حالات تتكرر في الامتحان:

- **Static Route مقابل OSPF للـ Prefix نفسه:** يفوز الثابت (1 مقابل 110).
- **OSPF مقابل Internal EIGRP للـ Prefix نفسه:** يفوز EIGRP (90 مقابل 110).
- **OSPF مقابل RIP:** يفوز OSPF (110 مقابل 120).
- **مسار متصل مقابل أي شيء:** يفوز المتصل (0).
- **Static Route بمسافة 115 مقابل OSPF:** يفوز OSPF، ويبقى الثابت احتياطياً.

وتذكّر أن الـ Administrative Distance قيمة محلية؛ فإذا عدّلها مسؤول على Router واحد، تغير سلوك ذلك الـ Router وحده.

#### مثال عملي

**مشهد:** R1 يعرف `10.3.30.0/24` عبر OSPF من R3، ويعرفها أيضاً عبر RIP من Router قديم R9 بقي يعمل في الشبكة. لنرَ ما يحدث (مخرجات تمثيلية):

```text
R1# show ip route 10.3.30.0
Routing entry for 10.3.30.0/24
  Known via "ospf 1", distance 110, metric 2, type intra area
  Routing Descriptor Blocks:
  * 10.1.13.2, from 10.0.0.3, 00:20:11 ago, via GigabitEthernet0/1
      Route metric is 2, traffic share count is 1
```

مسار RIP لا يظهر لأنه خسر (120 > 110). لاحظ أن قطع الـ Link R1–R3 وحده لا يكفي لإسقاط مسار OSPF، لأن OSPF سيجد طريقاً بديلاً عبر R2 (المثلث R1–R2–R3) ويبقى فائزاً. لذلك نجعل R3 يتوقف عن إعلان الشبكة في OSPF (على افتراض أنها أُدخلت بأمر `network`):

```text
R3(config)# router ospf 1
R3(config-router)# no network 10.3.30.0 0.0.0.255 area 0
R3(config-router)# end
R1# show ip route 10.3.30.0
Routing entry for 10.3.30.0/24
  Known via "rip", distance 120, metric 2
  ...
```

بعد أن اختفى مسار OSPF من كل الطرق، ثبّت R1 مسار RIP تلقائياً. ولاحظ أن الـ RIP Metric هنا (عدد Hops يساوي 2) لا علاقة له بالـ OSPF Metric السابق (Cost قدره 2) رغم تشابه الرقمين.

**جدول تمرين:** يعرف أحد الـ Routers هذه المسارات. ماذا يثبت؟

| الـ Prefix | المصادر المتاحة | المثبت |
|---|---|---|
| `10.60.0.0/16` | OSPF، ثابت بمسافة 1 | الثابت |
| `10.60.0.0/16` و`10.60.1.0/24` | OSPF للأولى، ثابت للثانية | الاثنان (لأنهما Prefixes مختلفة) |
| `10.70.0.0/24` | Internal EIGRP وOSPF | EIGRP |
| `10.80.0.0/24` | OSPF، ثابت بمسافة 130 | OSPF |

#### الأخطاء الشائعة

- **مقارنة الـ Administrative Distance بين Prefixes بأطوال مختلفة.** هذا أكثر خطأ في أسئلة الامتحان حول هذا الموضوع.
- **الظن أن المسار الخاسر يُحذف نهائياً.** هو ينتظر في مصدره، ويعود إذا سقط الفائز.
- **ضبط مسار احتياطي بمسافة أقل من البروتوكول الأساسي** فيتحول إلى مسار رئيسي دون قصد.
- **تشغيل بروتوكولين للـ Prefixes نفسها دون انتباه للمسافة**، فيختار الـ Router طرقاً لا يتوقعها أحد.

#### استكشاف الأعطال

1. إذا لم يُستخدم المصدر الذي تتوقعه، فاعرض `show ip route <البادئة>` وسجّل `Known via` و`distance`.
2. تحقق من أن المصدر الآخر يعرف الـ Prefix فعلاً: `show ip ospf rib` أو `show ip rip database` بحسب البروتوكول.
3. راجع المسافات المعدلة: `show ip protocols` يعرض المسافة لكل بروتوكول تحت `Distance`.
4. اختبر الاحتياط بقطع المسار الرئيسي في نافذة صيانة، وتحقق أن البديل يُثبَّت.

#### نقاط مهمة للامتحان

- لكل Prefix بالطول نفسه: أصغر Administrative Distance تفوز، ثم أصغر Metric داخل المصدر الفائز.
- المسار الخاسر لا يُحذف؛ يبقى في مصدره ويُثبَّت تلقائياً إذا سقط الفائز.
- ثابت (1) يتغلب على OSPF (110)، وEIGRP (90) يتغلب على OSPF، وOSPF يتغلب على RIP (120).
- الـ Floating Static Route مسافته أكبر من البروتوكول الذي يحميه.
- `show ip protocols` يعرض المسافة المعتمدة لكل بروتوكول، و`show ip route <بادئة>` يعرض `Known via` و`distance`.

#### أسئلة مراجعة

1. يعرف أحد الـ Routers ‏`10.60.0.0/16` عبر OSPF و`10.60.5.0/24` عبر RIP. أي مسار يُستخدم لـ Packet إلى `10.60.5.9`؟
   <details><summary>الإجابة</summary>مسار RIP، لأنه الأطول (`/24`). الـ Administrative Distance لا تُقارن هنا لأن الـ Prefixes هنا مختلفة.</details>
2. لديك Static Route إلى `10.80.0.0/24` بمسافة 130، ومسار OSPF إلى الـ Prefix نفسه. ماذا يحدث إذا سقط الـ OSPF Adjacency؟
   <details><summary>الإجابة</summary>يختفي مسار OSPF، فيُثبَّت الـ Static Route تلقائياً لأنه صار المرشح الوحيد.</details>
3. أي الأوامر يعرض القيمة الافتراضية المعتمدة للـ Administrative Distance لكل بروتوكول على الـ Router؟
   <details><summary>الإجابة</summary>`show ip protocols`.</details>
4. هل يمكن أن يُثبَّت مساران للـ Prefix نفسه من مصدرين مختلفين في الوقت نفسه؟
   <details><summary>الإجابة</summary>لا في الحالة الافتراضية؛ يثبت الـ Router مصدراً واحداً هو صاحب أصغر Administrative Distance، وما الـ Load Balancing إلا بين طرق المصدر نفسه بالـ Metric نفسه.</details>
5. يعرف أحد الـ Routers ‏`10.70.0.0/24` من Internal EIGRP ومن OSPF. ما الذي يُعرض في `show ip route 10.70.0.0`؟
   <details><summary>الإجابة</summary>مسار EIGRP، مع `Known via "eigrp ..."` و`distance 90`، لأن 90 أصغر من 110.</details>

#### اللابات وبنك الأسئلة

- [Lab 09-01: الـ Static Routes والافتراضية والـ Host Routes والعائمة](../../../ccna/09-static-routing/labs/ccna-lab-09-01-static-floating-routes/README.md) — المستوى الأساسي.
- [Lab 21-01: أساسيات RIPv2](../../../ccna/21-rip-ripv2-ripng/labs/ccna-lab-21-01-ripv2-basics/README.md) — المستوى الأساسي.
- [Lab 16-03: أدوات الاستكشاف وIP SLA وتوثيق التذاكر](../../../ccna/16-network-troubleshooting/labs/ccna-lab-16-03-tools-sla-ticketing/README.md) — المستوى المتوسط.
- [Lab 05-03: إعادة الترقيم وحل التداخل](../../../ccna/05-subnetting-and-vlsm/labs/ccna-lab-05-03-readdressing-overlap/README.md) — المستوى المتقدم.
- [Lab 09-03: استكشاف أعطال التوجيه الثابت وفشل التحويل الاحتياطي](../../../ccna/09-static-routing/labs/ccna-lab-09-03-static-failover-troubleshooting/README.md) — المستوى المتقدم.
- [بنك أسئلة الموضوع 3.2.b](../../../questions/ccna-200-301-v1.1/3.2.b.yaml) — 20 سؤالاً، ويمكن حلها في [محاكي الامتحانات](../../../exam/index.html) من «اختبار موضوع».
- [وحدة CCNA 09: التوجيه الثابت](../../../ccna/09-static-routing/README.md) للشرح الكامل بالإنجليزية.
- [وحدة CCNA 10: OSPF](../../../ccna/10-ospf/README.md) للشرح الكامل بالإنجليزية.

<a id="topic-3.2.c"></a>
### 3.2.c — مقياس بروتوكول التوجيه في قرار التمرير (Routing protocol metric)

#### الشرح

بعد أن تحسم الـ Administrative Distance أي **مصدر** يقدم الـ Prefix، يبقى سؤال آخر: إذا وجد البروتوكول نفسه **عدة طرق** إلى الـ Prefix نفسه، فأيها يختار؟ هنا يأتي دور **الـ Metric**: يحسب البروتوكول الـ Metric لكل طريق، ويقدم إلى الجدول الطريق صاحب **أصغر Metric**. وإذا تساوت عدة طرق، يقدمها كلها ويحدث **الـ Load Balancing بـ Cost متساوٍ (Equal-Cost Multi-Path, ECMP)**.

ترتيب القرار كاملاً لـ Prefix معين:

1. من بين المصادر التي تعرف الـ Prefix بالطول نفسه، يفوز صاحب أصغر **Administrative Distance**.
2. داخل المصدر الفائز، يفوز الطريق صاحب أصغر **Metric**.
3. إذا تساوت الـ Metrics، تُثبت الطرق المتساوية معاً حتى الحد الأقصى (`maximum-paths`، وقيمته الافتراضية في OSPF أربعة).

ثم عند الـ Forwarding، يختار الـ Router أطول Prefix مطابق كما في 3.2.a.

**الـ Metric في OSPF** هو مجموع قيم الـ Cost لكل Exit Interface على الطريق. يحسبه كل Router بنفسه بخوارزمية **أقصر مسار أولاً (SPF)** على خريطة الشبكة الكاملة التي يملكها في **قاعدة بيانات حالة الـ Links (LSDB)**. لذلك يمكنك أن تتنبأ باختيار OSPF إذا عرفت الـ Cost لكل Interface: ارسم الطرق، واجمع التكاليف، والأصغر يفوز.

**الـ Metric في RIP** هو عدد الـ Hops فقط، لذا قد يختار RIP طريقاً من Link بطيء واحد (Hop واحد) بدل طريق يمر عبر اثنين من الـ Links السريعة، وهذا من عيوبه المعروفة.

**الـ Metric في EIGRP** يعتمد على أقل عرض نطاق وعلى مجموع التأخير، ولهذا يفضّل الـ Links السريعة.

**مسألة مهمة:** الـ Metric لا يعني شيئاً خارج بروتوكوله. لا يمكن القول إن مسار OSPF بـ Cost 20 أفضل من مسار RIP بـ Metric 2؛ المقارنة بين البروتوكولين تتم بالـ Administrative Distance فقط.

لتغيير اختيار OSPF، عدّل الـ Cost: `ip ospf cost <قيمة>` على الـ Interface هو الأوضح والأدق، و`auto-cost reference-bandwidth` يغير المرجع لكل الـ Interfaces، و`bandwidth` يغير الـ Bandwidth المعلن للـ Interface لكنه يؤثر أيضاً في أمور أخرى.

#### مثال عملي

**مثلث OSPF:** يصل R1 إلى شبكة `10.3.30.0/24` على R3 بطريقين: مباشرة عبر الـ Link R1–R3، أو عبر R2 ثم R3. كل الـ Interfaces من نوع GigabitEthernet، والمرجع 10,000 Mbps، فالـ Cost لكل Interface هو 10. لكن مسؤول الشبكة ضبط الـ Link المباشر R1–R3 على Cost 50 لأنه Backup Link ضعيف:

| الطريق | الـ Interfaces وتكاليفها | المجموع |
|---|---|---|
| R1 → R3 مباشرة | R1 Gi0/1 (50) + R3 LAN (10) | 60 |
| R1 → R2 → R3 | R1 Gi0/0 (10) + R2 نحو R3 (10) + R3 LAN (10) | 30 |

يختار OSPF الطريق عبر R2 (30 < 60):

```text
R1(config)# interface GigabitEthernet0/1
R1(config-if)# ip ospf cost 50
R1(config-if)# end
R1# show ip route 10.3.30.0
Routing entry for 10.3.30.0/24
  Known via "ospf 1", distance 110, metric 30, type intra area
  Routing Descriptor Blocks:
  * 10.1.12.2, from 10.0.0.3, 00:00:09 ago, via GigabitEthernet0/0
      Route metric is 30, traffic share count is 1
```

لو ضُبط الـ Cost على 20 بدل 50، لصار الطريقان بمجموع 30، وظهر عنوانان تاليان تحت الـ Prefix نفسه (ECMP).

#### الأخطاء الشائعة

- **ضبط `ip ospf cost` على طرف واحد** وتوقع أن يتغير الاتجاهان. الـ Cost يُطبق على الحركة **الخارجة** من تلك الـ Interface فقط، فيصير المسار غير متماثل (Asymmetric).
- **نسيان الـ Cost الخاص بالشبكة الوجهة نفسها** عند جمع التكاليف يدوياً.
- **الظن أن ECMP يحتاج أمراً خاصاً.** هو يعمل افتراضياً ما دامت الـ Metrics متساوية تماماً.
- **مقارنة مقياسي بروتوكولين مختلفين** بدل الـ Administrative Distance.

#### استكشاف الأعطال

1. اعرض المسار والـ Metric: `show ip route <البادئة>`.
2. اعرض الـ Cost لكل Interface على الطريق: `show ip ospf interface brief` على كل Router.
3. إذا اختلف الطريق ذهاباً وإياباً، فقارن التكاليف على الطرفين؛ عدم التماثل قد يكون مقصوداً لكنه يربك قراءة `traceroute`.
4. استخدم `traceroute` لترى الطريق الذي اختاره الـ Metric فعلاً.

#### نقاط مهمة للامتحان

- الـ Metric يختار بين طرق البروتوكول نفسه إلى الـ Prefix نفسه؛ الأصغر يفوز.
- OSPF: مجموع قيم الـ Cost لكل Exit Interface، ويحسبه كل Router بـ SPF على LSDB.
- RIP: عدد الـ Hops، وEIGRP: أدنى Bandwidth ومجموع التأخير افتراضياً.
- الطرق ذات الـ Metrics المتساوية تُثبت معاً (ECMP)، وOSPF يقبل أربعة طرق افتراضياً ويُغيّر ذلك بـ `maximum-paths`.
- `ip ospf cost` يؤثر في الحركة الخارجة من الـ Interface فقط، فقد ينتج مساراً غير متماثل.

#### أسئلة مراجعة

1. لماذا قد يختار RIP طريقاً من Link بطيء واحد بدل طريق من اثنين من الـ Links السريعة؟
   <details><summary>الإجابة</summary>لأن الـ RIP Metric هو عدد الـ Hops فقط، ولا يأخذ الـ Bandwidth في الحساب، فـ Hop واحد بطيء أفضل عنده من اثنين من الـ Hops السريعة.</details>
2. طريقان في OSPF إلى الـ Prefix نفسه بـ Cost 25 لكل منهما. ماذا يُثبت في الجدول؟
   <details><summary>الإجابة</summary>الطريقان معاً، ويوزع الـ Router الحركة بينهما (ECMP).</details>
3. ضبطت `ip ospf cost 100` على الـ Interface في R1 المتجهة نحو R2. هل يتغير الطريق الذي يختاره R2 للوصول إلى شبكات R1؟
   <details><summary>الإجابة</summary>لا، لأن الـ Cost يُحسب على الـ Exit Interfaces، والأمر غيّر الـ Exit Interface في R1 فقط؛ أما R2 فيستخدم الـ Cost المضبوط على الـ Interface الخاصة به.</details>
4. ما ترتيب المعايير الثلاثة التي يستخدمها الـ Router من بناء الجدول حتى تمرير الـ Packet؟
   <details><summary>الإجابة</summary>الـ Administrative Distance بين المصادر لكل Prefix، ثم الـ Metric داخل المصدر الفائز، ثم عند الـ Forwarding أطول تطابق للـ Prefix بين المسارات المثبتة.</details>
5. في مثال المثلث، ما الـ Cost الذي يجعل الطريق المباشر R1–R3 هو الوحيد المختار؟
   <details><summary>الإجابة</summary>أي Cost أقل من 20 على `GigabitEthernet0/1`، مثل 10، فيصير المجموع 20 مقابل 30 عبر R2.</details>

#### اللابات وبنك الأسئلة

- [Lab 10-01: OSPFv2 في Area واحدة](../../../ccna/10-ospf/labs/ccna-lab-10-01-single-area-ospfv2/README.md) — المستوى الأساسي.
- [Lab 21-01: أساسيات RIPv2](../../../ccna/21-rip-ripv2-ripng/labs/ccna-lab-21-01-ripv2-basics/README.md) — المستوى الأساسي.
- [Lab 10-02: نوع الشبكة نقطة إلى نقطة وOSPFv3](../../../ccna/10-ospf/labs/ccna-lab-10-02-ospf-p2p-and-ospfv3/README.md) — المستوى المتوسط.
- [Lab 22-02: IS-IS متعدد الـ Areas مع IPv6](../../../ccna/22-is-is/labs/ccna-lab-22-02-multi-area-isis-ipv6/README.md) — المستوى المتوسط.
- [Lab 10-03: استكشاف أعطال OSPFv2 في الـ Area 0](../../../ccna/10-ospf/labs/ccna-lab-10-03-ospf-troubleshooting/README.md) — المستوى المتقدم.
- [Lab 21-03: استكشاف أعطال RIP](../../../ccna/21-rip-ripv2-ripng/labs/ccna-lab-21-03-rip-troubleshooting/README.md) — المستوى المتقدم.
- [بنك أسئلة الموضوع 3.2.c](../../../questions/ccna-200-301-v1.1/3.2.c.yaml) — 20 سؤالاً، ويمكن حلها في [محاكي الامتحانات](../../../exam/index.html) من «اختبار موضوع».
- [وحدة CCNA 09: التوجيه الثابت](../../../ccna/09-static-routing/README.md) للشرح الكامل بالإنجليزية.
- [وحدة CCNA 10: OSPF](../../../ccna/10-ospf/README.md) للشرح الكامل بالإنجليزية.

<a id="topic-3.3.a"></a>
### 3.3.a — المسار الافتراضي الثابت في IPv4 وIPv6 (Default route)

#### الشرح

**التوجيه الثابت (Static routing)** يعني أن يكتب المسؤول المسارات بيده بدل أن يتعلمها الـ Router من بروتوكول ديناميكي. ميزته البساطة والتحكم الكامل وعدم استهلاك موارد المعالج أو الـ Bandwidth في رسائل التحديث، وعيبه أنه لا يتكيف وحده مع تغير الشبكة: إذا تغير طريق، يجب أن يعدله إنسان. لذلك يناسب الشبكات الصغيرة، والفروع ذات المخرج الواحد، والمسارات الاحتياطية، والحالات التي تريد فيها فرض طريق بعينه.

أبسط Static Route وأكثره استخداماً هو **الـ Default route**: مسار إلى الـ Prefix `0.0.0.0/0` في IPv4 أو `::/0` في IPv6، يطابق كل الوجهات، ولا يُستخدم إلا إذا لم يجد الـ Router Prefix أطول. يُسمى أحياناً **مسار «كل ما عدا ذلك»**، ويجعل الـ Router يعرف «الاتجاه العام» دون أن يعرف كل شبكات العالم.

متى نستخدمه؟

- **شبكة طرفية (Stub network):** فرع متصل بالمركز عبر Link واحد. كل ما ليس محلياً يذهب إلى المركز، فلا داعي لأن يعرف الفرع كل شبكات الشركة.
- **الـ Edge Router نحو الإنترنت:** لا يمكن عملياً كتابة مسارات لكل شبكات الإنترنت، فيكفي Default Route نحو مزود الخدمة، ثم ينشره الـ Router داخلياً (كما في 3.1.g).

**الصيغة في IPv4:**

`ip route 0.0.0.0 0.0.0.0 {عنوان-تالٍ | واجهة-خروج [عنوان-تالٍ]} [مسافة-إدارية]`

**الصيغة في IPv6:** يجب أولاً تفعيل توجيه IPv6 بالأمر `ipv6 unicast-routing`، فهو غير مفعل افتراضياً على كثير من المنصات، ثم:

`ipv6 route ::/0 {عنوان-تالٍ | واجهة-خروج [عنوان-تالٍ]} [مسافة-إدارية]`

وفي IPv6 لا يُكتب Mask منفصل؛ طول الـ Prefix يأتي بعد الشرطة المائلة. وإذا كان العنوان التالي عنوان ربط محلي `FE80::`، فيجب ذكر الـ Exit Interface قبله.

**كيف يعمل؟** عندما تصل Packet وجهتها غير موجودة في أي Prefix محدد، يطابقها الـ Default Route، فيرسلها الـ Router إلى العنوان التالي. وفي الـ Routing Table يظهر الـ Static Default Route بالرمز `S*`، ويتغير سطر `Gateway of last resort` ليحمل العنوان التالي. أما في `show ipv6 route` فيظهر بالرمز `S` والـ Prefix `::/0`.

**إعداد المسار بعنوان تالٍ أم بـ Interface؟** على Ethernet Links يُفضل دائماً كتابة العنوان التالي (أو الـ Interface مع العنوان معاً). كتابة الـ Interface وحدها تجعل الـ Router يعتبر كل الإنترنت «متصلاً مباشرة» بهذه الـ Interface، فيرسل طلب ARP لكل وجهة، ويعتمد على **Proxy ARP** عند الـ Neighbor، وهو عادة معطل عند مزودي الخدمة. أما على الـ Links نقطة إلى نقطة مثل Serial بـ PPP أو HDLC فلا مشكلة في الـ Interface وحدها، لأنه لا يوجد إلا Neighbor واحد.

#### مثال عملي

المخطط: فرع BR1 متصل بالمركز R1 عبر الـ Link `10.1.14.0/30` (R1 هو `.1` وBR1 هو `.2`)، وفي IPv6 عبر `2001:db8:14::/64` (R1 هو `::1`). شبكة الفرع `192.168.50.0/24` و`2001:db8:50::/64`.

```text
BR1(config)# ip route 0.0.0.0 0.0.0.0 10.1.14.1
BR1(config)# ipv6 unicast-routing
BR1(config)# ipv6 route ::/0 2001:db8:14::1
BR1(config)# end
BR1# show ip route | begin Gateway
Gateway of last resort is 10.1.14.1 to network 0.0.0.0

S*    0.0.0.0/0 [1/0] via 10.1.14.1
      10.0.0.0/8 is variably subnetted, 2 subnets, 2 masks
C        10.1.14.0/30 is directly connected, GigabitEthernet0/0
L        10.1.14.2/32 is directly connected, GigabitEthernet0/0
      192.168.50.0/24 is variably subnetted, 2 subnets, 2 masks
C        192.168.50.0/24 is directly connected, GigabitEthernet0/1
L        192.168.50.1/32 is directly connected, GigabitEthernet0/1
BR1# show ipv6 route static
S   ::/0 [1/0]
     via 2001:DB8:14::1
```

(مخرجات تمثيلية؛ حُذفت قائمة الرموز من `show ipv6 route`.)

التحقق الوظيفي:

```text
BR1# ping 10.0.0.1 source GigabitEthernet0/1
!!!!!
Success rate is 100 percent (5/5), round-trip min/avg/max = 1/1/2 ms
```

نجاح `ping` من الـ LAN Interface يثبت أن الـ Default Route يعمل ذهاباً، وأن R1 يعرف طريق العودة إلى `192.168.50.0/24`.

**جدول مقارنة بين IPv4 وIPv6 للـ Default Route:**

| البند | IPv4 | IPv6 |
|---|---|---|
| الـ Prefix | `0.0.0.0/0` | `::/0` |
| الأمر | `ip route 0.0.0.0 0.0.0.0 10.1.14.1` | `ipv6 route ::/0 2001:db8:14::1` |
| شرط مسبق | التوجيه مفعل افتراضياً | `ipv6 unicast-routing` |
| الرمز في الجدول | `S*` | `S` |
| أمر التحقق | `show ip route static` | `show ipv6 route static` |

#### الأخطاء الشائعة

- **نسيان مسار العودة.** الـ Default Route على الفرع يوصل الـ Packets إلى المركز، لكن الرد لن يعود إن لم يكن لدى المركز مسار إلى شبكة الفرع.
- **نسيان `ipv6 unicast-routing`.** يُقبل الأمر `ipv6 route`، لكن الـ Router لا يوجه الـ IPv6 Packets بين الـ Interfaces الخاصة به.
- **عنوان Link-local بلا Interface** في `ipv6 route ::/0 FE80::1`؛ لا بد من صيغة `ipv6 route ::/0 GigabitEthernet0/0 FE80::1`.
- **مساران افتراضيان متقابلان** على جهازي Router يشير كل منهما إلى الآخر، فتدور الـ Packets إلى وجهات غير موجودة حتى ينتهي TTL.
- **Default Route بـ Ethernet Interface فقط**، فيمتلئ جدول ARP ويفشل الاتصال إذا كان Proxy ARP معطلاً.

#### استكشاف الأعطال

1. تحقق من وجود المسار: `show ip route static` و`show ipv6 route static`. إذا لم يظهر، فالعنوان التالي غالباً غير قابل للوصول أو الـ Interface `down`.
2. تحقق من العنوان التالي: `ping 10.1.14.1` و`ping 2001:db8:14::1`.
3. اختبر من الـ LAN بـ `ping <وجهة> source <واجهة LAN>` لتختبر الذهاب والإياب معاً.
4. استخدم `traceroute` لترى أين تتوقف الـ Packets، وإذا رأيت عنوانين يتناوبان فهناك Loop.
5. في IPv6 تأكد من `show running-config | include unicast-routing`.

#### نقاط مهمة للامتحان

- `ip route 0.0.0.0 0.0.0.0 <next-hop>` و`ipv6 route ::/0 <next-hop>` هما صيغتا الـ Static Default Route.
- القيمة الافتراضية للـ Administrative Distance في الـ Static Route هي 1، ومقياسه 0، فيظهر `[1/0]`.
- الـ Default Route يظهر بالرمز `S*` ويملأ سطر `Gateway of last resort`.
- توجيه IPv6 يحتاج `ipv6 unicast-routing`، والعنوان التالي Link-local يحتاج ذكر الـ Interface.
- الـ Default Route هو الأقصر (`/0`)، فلا يُستخدم إلا عند غياب Prefix أطول.

#### أسئلة مراجعة

1. اكتب الأمر الذي يُنشئ مساراً افتراضياً في IPv4 نحو `10.1.14.1`.
   <details><summary>الإجابة</summary>`ip route 0.0.0.0 0.0.0.0 10.1.14.1`.</details>
2. ضُبط `ipv6 route ::/0 2001:db8:14::1` على Router، لكن الـ IPv6 Packets لا تُمرر بين الـ Interfaces الخاصة به. ما السبب الأرجح؟
   <details><summary>الإجابة</summary>لم يُفعّل `ipv6 unicast-routing`، فالـ Router يتصرف في IPv6 كـ Host لا كـ Router.</details>
3. لماذا يُعد الـ Default Route مناسباً لفرع متصل بالمركز عبر Link واحد؟
   <details><summary>الإجابة</summary>لأن كل ما ليس محلياً يجب أن يمر بالـ Link نفسه، فلا فائدة من معرفة كل الشبكات البعيدة؛ مسار واحد يكفي ويبسط الإدارة.</details>
4. ما مشكلة الأمر `ip route 0.0.0.0 0.0.0.0 GigabitEthernet0/0` على Ethernet Link إلى مزود الخدمة؟
   <details><summary>الإجابة</summary>يعتبر الـ Router كل الوجهات متصلة مباشرة، فيرسل ARP لكل عنوان ويعتمد على Proxy ARP عند المزود، وغالباً يفشل ويملأ جدول ARP.</details>
5. اكتب صيغة الـ Default Route في IPv6 إذا كان العنوان التالي `FE80::1` على `GigabitEthernet0/0`.
   <details><summary>الإجابة</summary>`ipv6 route ::/0 GigabitEthernet0/0 FE80::1`.</details>

#### اللابات وبنك الأسئلة

- [Lab 09-01: الـ Static Routes والافتراضية والـ Host Routes والعائمة](../../../ccna/09-static-routing/labs/ccna-lab-09-01-static-floating-routes/README.md) — المستوى الأساسي.
- [Lab 04-02: خطة عناونة IPv6 مع DHCPv6 وStatic Routes](../../../ccna/04-ipv4-and-ipv6-addressing/labs/ccna-lab-04-02-ipv6-dhcpv6-static-routing/README.md) — المستوى المتوسط.
- [Lab 05-02: الـ Summarization](../../../ccna/05-subnetting-and-vlsm/labs/ccna-lab-05-02-route-summarization/README.md) — المستوى المتوسط.
- [Lab 07-02: التوجيه بين VLANs على Switch متعدد الطبقات](../../../ccna/07-inter-vlan-routing/labs/ccna-lab-07-02-multilayer-switch-svi/README.md) — المستوى المتوسط.
- [Lab 09-02: توجيه ثابت متعدد المواقع مع مسارات الـ Summarization والإسقاط](../../../ccna/09-static-routing/labs/ccna-lab-09-02-multisite-summary-routes/README.md) — المستوى المتوسط.
- [Lab 01-03: تشخيص شبكة مكتب بها أخطاء Cables وعناونة](../../../ccna/01-network-fundamentals/labs/ccna-lab-01-03-office-fault-diagnosis/README.md) — المستوى المتقدم.
- [Lab 04-03: استكشاف أعطال المكدس المزدوج (Dual-Stack)](../../../ccna/04-ipv4-and-ipv6-addressing/labs/ccna-lab-04-03-dual-stack-troubleshooting/README.md) — المستوى المتقدم.
- [بنك أسئلة الموضوع 3.3.a](../../../questions/ccna-200-301-v1.1/3.3.a.yaml) — 20 سؤالاً، ويمكن حلها في [محاكي الامتحانات](../../../exam/index.html) من «اختبار موضوع».
- [وحدة CCNA 09: التوجيه الثابت](../../../ccna/09-static-routing/README.md) للشرح الكامل بالإنجليزية.

<a id="topic-3.3.b"></a>
### 3.3.b — مسار الشبكة الثابت في IPv4 وIPv6 (Network route)

#### الشرح

**مسار الشبكة الثابت (Static network route)** هو مسار يدوي إلى Subnet محدد، مثل `192.168.50.0/24`، وليس إلى كل شيء كالـ Default Route ولا إلى عنوان واحد كالـ Host Route. نستخدمه عندما نريد أن يعرف الـ Router الطريق إلى شبكة بعينها، وأشهر مثال: المركز يحتاج إلى مسار نحو شبكة كل فرع ليرسل إليها الردود.

**الصيغة في IPv4:**

`ip route <بادئة-الشبكة> <القناع> {عنوان-تالٍ | واجهة-خروج | واجهة-خروج عنوان-تالٍ} [مسافة-إدارية] [name <اسم>] [permanent]`

**الصيغة في IPv6:**

`ipv6 route <البادئة/الطول> {عنوان-تالٍ | واجهة-خروج | واجهة-خروج عنوان-تالٍ} [مسافة-إدارية]`

للـ Static Route ثلاثة أشكال من حيث وجهته التالية، وكلها مطلوبة في الامتحان:

- **مسار بعنوان تالٍ (Next-hop static route):** يكتب فيه المسؤول عنوان الـ Neighbor فقط. الـ Router يحتاج إلى **بحث متكرر** ليعرف الـ Exit Interface، ويثبت المسار فقط إذا كان العنوان التالي قابلاً للوصول.
- **مسار متصل مباشرة (Directly attached static route):** يكتب فيه الـ Exit Interface فقط. يظهر في الجدول كأنه متصل `is directly connected`، وهو مناسب للـ Serial Links من نوع نقطة إلى نقطة، وغير مناسب لـ Ethernet للسبب الذي شرحناه في 3.3.a.
- **مسار محدد بالكامل (Fully specified static route):** يكتب فيه الـ Interface والعنوان التالي معاً. لا يحتاج بحثاً متكرراً، ويعمل جيداً على Ethernet، وهو **إلزامي في IPv6** عندما يكون العنوان التالي Link-local.

**قواعد ذهبية للـ Static Routes:**

- **الـ Prefix يجب أن يكون عنوان شبكة** مطابقاً للـ Mask، وإلا رُفض الأمر.
- **المسارات في اتجاه واحد.** كل Static Route يحتاج مساراً مقابلاً على الطرف الآخر لتعود الردود، وأكثر أعطال التوجيه الثابت سببها مسار عودة منسي.
- **المسار يختفي من الجدول** إذا سقطت الـ Exit Interface الخاصة به، أو إذا لم يعد عنوانه التالي قابلاً للوصول عبر أي مسار آخر. ويبقى في الإعدادات، ويعود تلقائياً إذا عاد الشرط. الكلمة `permanent` تبقيه في الجدول حتى مع سقوط الـ Interface، ونادراً ما يُنصح بها.
- **الـ Static Summary Route:** يمكن أن يشير Prefix واحد أقصر إلى عدة شبكات متتالية، مثل `192.168.48.0/22` لأربع شبكات `/24` في فرع واحد، فيقل حجم الجدول.

يمكن أيضاً كتابة مسار شبكة ثابت يشير إلى Interface **`Null0`**، وهي «ثقب أسود» تُسقط أي Packet تُرسل إليها. يُستخدم ذلك مع الملخصات لمنع الـ Loops عندما لا توجد إحدى الـ Subnets فعلياً.

#### مثال عملي

R1 في المركز يحتاج إلى الوصول إلى شبكة الفرع `192.168.50.0/24` و`2001:db8:50::/64` خلف BR1 (`10.1.14.2` و`2001:db8:14::2`)، والـ Link إلى BR1 على الـ Interface `GigabitEthernet0/4` في R1:

```text
R1(config)# ip route 192.168.50.0 255.255.255.0 10.1.14.2
R1(config)# ip route 192.168.51.0 255.255.255.0 GigabitEthernet0/4 10.1.14.2
R1(config)# ipv6 route 2001:db8:50::/64 2001:db8:14::2
R1(config)# ipv6 route 2001:db8:51::/64 GigabitEthernet0/4 FE80::2
R1(config)# end
R1# show ip route static | begin Gateway
Gateway of last resort is 203.0.113.1 to network 0.0.0.0

S*    0.0.0.0/0 [1/0] via 203.0.113.1
S     192.168.50.0/24 [1/0] via 10.1.14.2
S     192.168.51.0/24 [1/0] via 10.1.14.2, GigabitEthernet0/4
R1# show ipv6 route static
S   2001:DB8:50::/64 [1/0]
     via 2001:DB8:14::2
S   2001:DB8:51::/64 [1/0]
     via FE80::2, GigabitEthernet0/4
```

(مخرجات تمثيلية.) الشبكة الأولى مكتوبة بعنوان تالٍ فقط، والثانية محددة بالكامل، ولذلك ظهرت معها الـ Interface.

**مقارنة الأشكال الثلاثة:**

| الشكل | مثال IPv4 | ظهوره في الجدول | البحث المتكرر | الاستخدام المناسب |
|---|---|---|---|---|
| عنوان تالٍ | `ip route 192.168.50.0 255.255.255.0 10.1.14.2` | `via 10.1.14.2` | نعم | الأشيع وسهل القراءة |
| Interface فقط | `ip route 192.168.50.0 255.255.255.0 Serial0/1/0` | `is directly connected, Serial0/1/0` | لا | Point-to-point Links |
| محدد بالكامل | `ip route 192.168.50.0 255.255.255.0 Gi0/4 10.1.14.2` | `via 10.1.14.2, GigabitEthernet0/4` | لا | Ethernet وLink-local في IPv6 |

**مسار تلخيص:** الشبكات `192.168.48.0/24` إلى `192.168.51.0/24` كلها خلف BR1، فيكفي `ip route 192.168.48.0 255.255.252.0 10.1.14.2`.

#### الأخطاء الشائعة

- **نسيان مسار العودة** على الـ Router الآخر، فينجح الذهاب ويفشل الرد.
- **كتابة عنوان الـ Router نفسه** كعنوان تالٍ بدل عنوان الـ Neighbor.
- **كتابة Mask خاطئ** يجعل الـ Prefix أوسع أو أضيق من المقصود.
- **ملخص يغطي شبكات غير موجودة خلف الـ Neighbor**، فتذهب حركتها إلى مكان خطأ أو تدور في Loop؛ هنا يفيد مسار `Null0`.
- **في IPv6 كتابة العنوان التالي بشكل خاطئ** أو استخدام Link-local دون Interface.

#### استكشاف الأعطال

1. `show ip route static` و`show ipv6 route static`: هل المسار مثبت؟ إذا كان في الإعدادات وغائباً عن الجدول، فالعنوان التالي غير قابل للوصول أو الـ Interface `down`.
2. `show running-config | include ip route` لمراجعة الـ Masks والعناوين التالية.
3. `ping` إلى العنوان التالي، ثم `ping` بمصدر من الـ LAN إلى الشبكة البعيدة.
4. على الـ Router الآخر تحقق من مسار العودة بـ `show ip route <شبكة المصدر>`.
5. `traceroute` لتحديد الـ Hop الذي تتوقف عنده الـ Packets.

#### نقاط مهمة للامتحان

- الأشكال الثلاثة: بعنوان تالٍ (بحث متكرر)، بـ Interface فقط (يظهر متصلاً مباشرة)، محدد بالكامل (Interface + عنوان).
- المسار المحدد بالكامل إلزامي في IPv6 عند استخدام عنوان Link-local كعنوان تالٍ.
- الـ Static Route يختفي من الجدول إذا سقطت الـ Exit Interface الخاصة به أو صار العنوان التالي غير قابل للوصول، ويعود تلقائياً.
- كل Static Route يحتاج مسار عودة على الطرف المقابل.
- الصيغة في IPv4 بـ Mask عشري، وفي IPv6 بطول Prefix: `ipv6 route 2001:db8:50::/64 ...`.

#### أسئلة مراجعة

1. ما الفرق في الجدول بين `ip route 10.5.0.0 255.255.0.0 10.1.12.2` و`ip route 10.5.0.0 255.255.0.0 Serial0/1/0`؟
   <details><summary>الإجابة</summary>الأول يظهر `via 10.1.12.2` ويحتاج بحثاً متكرراً، والثاني يظهر `is directly connected, Serial0/1/0` دون عنوان تالٍ.</details>
2. ما الـ Summary Route الواحد الذي يغطي `172.16.4.0/24` حتى `172.16.7.0/24`؟
   <details><summary>الإجابة</summary>`172.16.4.0 255.255.252.0`، أي `172.16.4.0/22`.</details>
3. أضفت على R1 مساراً إلى شبكة BR1 وأصبح `ping` من R1 إلى `192.168.50.1` ينجح، لكن `ping` من حاسوب في المركز يفشل. أين تبحث أولاً؟
   <details><summary>الإجابة</summary>عن مسار العودة على BR1 نحو شبكة المركز (أو Default Route)؛ ping من R1 نجح لأن مصدره عنوان الـ Link المتصل بـ BR1.</details>
4. اكتب مساراً ثابتاً في IPv6 إلى `2001:db8:60::/64` عبر `FE80::3` على `GigabitEthernet0/1`.
   <details><summary>الإجابة</summary>`ipv6 route 2001:db8:60::/64 GigabitEthernet0/1 FE80::3`.</details>
5. لماذا يُضاف أحياناً Static Route إلى `Null0`؟
   <details><summary>الإجابة</summary>لإسقاط الحركة الموجهة إلى أجزاء غير مستخدمة من ملخص، فيمنع الـ Loops أو إرسالها إلى الـ Default Route.</details>

#### اللابات وبنك الأسئلة

- [Lab 05-01: تصميم VLSM](../../../ccna/05-subnetting-and-vlsm/labs/ccna-lab-05-01-vlsm-design/README.md) — المستوى الأساسي.
- [Lab 09-01: الـ Static Routes والافتراضية والـ Host Routes والعائمة](../../../ccna/09-static-routing/labs/ccna-lab-09-01-static-floating-routes/README.md) — المستوى الأساسي.
- [Lab 16-02: أساسيات العزل المنهجي للأعطال](../../../ccna/16-network-troubleshooting/labs/ccna-lab-16-02-layered-fault-isolation/README.md) — المستوى الأساسي.
- [Lab 04-02: خطة عناونة IPv6 مع DHCPv6 وStatic Routes](../../../ccna/04-ipv4-and-ipv6-addressing/labs/ccna-lab-04-02-ipv6-dhcpv6-static-routing/README.md) — المستوى المتوسط.
- [Lab 05-02: الـ Summarization](../../../ccna/05-subnetting-and-vlsm/labs/ccna-lab-05-02-route-summarization/README.md) — المستوى المتوسط.
- [Lab 09-02: توجيه ثابت متعدد المواقع مع مسارات الـ Summarization والإسقاط](../../../ccna/09-static-routing/labs/ccna-lab-09-02-multisite-summary-routes/README.md) — المستوى المتوسط.
- [Lab 02-03: عزل عطل المسار طبقةً طبقة](../../../ccna/02-osi-and-tcpip-models/labs/ccna-lab-02-03-layered-path-isolation/README.md) — المستوى المتقدم.
- [Lab 05-03: إعادة الترقيم وحل التداخل](../../../ccna/05-subnetting-and-vlsm/labs/ccna-lab-05-03-readdressing-overlap/README.md) — المستوى المتقدم.
- [Lab 07-03: البحث عن أعطال التوجيه بين VLANs](../../../ccna/07-inter-vlan-routing/labs/ccna-lab-07-03-inter-vlan-fault-hunt/README.md) — المستوى المتقدم.
- [Lab 09-03: استكشاف أعطال التوجيه الثابت وفشل التحويل الاحتياطي](../../../ccna/09-static-routing/labs/ccna-lab-09-03-static-failover-troubleshooting/README.md) — المستوى المتقدم.
- [Lab 09-05: الـ Host Routes لتوجيه الحركة وإسقاطها](../../../ccna/09-static-routing/labs/ccna-lab-09-05-host-route-steering-and-blackholing/README.md) — المستوى المتقدم.
- [بنك أسئلة الموضوع 3.3.b](../../../questions/ccna-200-301-v1.1/3.3.b.yaml) — 20 سؤالاً، ويمكن حلها في [محاكي الامتحانات](../../../exam/index.html) من «اختبار موضوع».
- [وحدة CCNA 09: التوجيه الثابت](../../../ccna/09-static-routing/README.md) للشرح الكامل بالإنجليزية.

<a id="topic-3.3.c"></a>
### 3.3.c — مسار المضيف الثابت في IPv4 وIPv6 (Host route)

#### الشرح

**الـ Host route** مسار إلى عنوان واحد فقط: بطول `/32` في IPv4 (الـ Mask `255.255.255.255`)، أو `/128` في IPv6. لأنه الأطول على الإطلاق، فهو يتغلب في أطول تطابق للـ Prefix على أي مسار آخر يغطي العنوان نفسه، سواء كان ملخصاً أو شبكة `/24` أو مساراً افتراضياً. هذا ما يجعله أداة دقيقة لاستثناء جهاز واحد من القاعدة العامة.

الـ Host Routes في الـ Routing Table تأتي من ثلاثة مصادر:

- **تلقائية محلية:** المسارات `L` التي يضيفها الـ Router لكل عنوان على الـ Interfaces الخاصة به، مثل `L 10.1.12.1/32`. لا يكتبها أحد.
- **من بروتوكول ديناميكي:** مثل عناوين Loopback التي يعلنها OSPF بطول `/32`، كما رأينا `O 10.0.0.2/32`.
- **ثابتة:** يكتبها المسؤول بيده، وهي موضوع هذا القسم.

**الصيغة:**

- IPv4: `ip route <العنوان> 255.255.255.255 {عنوان-تالٍ | واجهة [عنوان-تالٍ]} [مسافة]`
- IPv6: `ipv6 route <العنوان>/128 {عنوان-تالٍ | واجهة [عنوان-تالٍ]} [مسافة]`

**لماذا نستخدم Static Host Route؟**

- **توجيه حركة Server واحد في طريق مختلف (Traffic steering):** مثلاً إرسال حركة الـ Backup Server عبر Link مخصص، بينما تبقى بقية الشبكة على الطريق المعتاد.
- **ضمان الوصول إلى عنوان إدارة:** Host Route إلى عنوان جهاز مهم، مثل الـ Syslog Server أو جهاز المراقبة، عبر طريق مستقل لا يتأثر بتغيرات التوجيه العامة.
- **الإسقاط المتعمد (Black-holing):** Host Route إلى `Null0` يُسقط كل حركة نحو عنوان معين، مثل عنوان يتعرض لهجوم أو عنوان محظور، دون الحاجة إلى ACL.
- **الوصول إلى عنوان الـ Loopback لدى الـ Neighbor** في التصاميم الصغيرة دون تشغيل بروتوكول ديناميكي.

**كيف يعمل؟** لا شيء خاص في طريقة التثبيت: هو Static Route عادي مسافته الإدارية 1، والفرق الوحيد طوله. عند الـ Forwarding، أي Packet وجهتها هذا العنوان بالضبط تأخذ الـ Host Route، وكل العناوين المجاورة له تأخذ المسار الأقصر الذي يغطيها.

#### مثال عملي

يصل R1 إلى الشبكة `10.3.30.0/24` عبر OSPF من خلال R3. لكن الـ Server `10.3.30.10` يجب أن تمر حركته عبر R2 (`10.1.12.2`) لأن هناك جهاز فحص أمني على ذلك الطريق. وعنوان الـ Server نفسه في IPv6 هو `2001:db8:30::10`. ونريد أيضاً إسقاط كل حركة إلى العنوان `198.51.100.66`.

```text
R1(config)# ip route 10.3.30.10 255.255.255.255 10.1.12.2
R1(config)# ipv6 route 2001:db8:30::10/128 2001:db8:12::2
R1(config)# ip route 198.51.100.66 255.255.255.255 Null0
R1(config)# end
R1# show ip route 10.3.30.10
Routing entry for 10.3.30.10/32
  Known via "static", distance 1, metric 0
  Routing Descriptor Blocks:
  * 10.1.12.2
      Route metric is 0, traffic share count is 1
R1# show ip route 10.3.30.11
Routing entry for 10.3.30.0/24
  Known via "ospf 1", distance 110, metric 2, type intra area
  ...
R1# show ip route static | include /32
S        10.3.30.10/32 [1/0] via 10.1.12.2
S        198.51.100.66/32 is directly connected, Null0
```

(مخرجات تمثيلية.) العنوان `.10` أخذ الـ Host Route عبر R2، والعنوان المجاور `.11` بقي على مسار OSPF عبر R3. ولاحظ أن مسار OSPF والـ Static Route **كلاهما مثبت**، لأن الـ Prefix مختلف في كل منهما؛ ولم تحسم بينهما الـ Administrative Distance، بل أطول تطابق.

**مقارنة أنواع الـ Static Routes حسب طول الـ Prefix:**

| النوع | طول IPv4 | طول IPv6 | يغطي | مثال |
|---|---|---|---|---|
| افتراضي | `/0` | `::/0` | كل العناوين | `ip route 0.0.0.0 0.0.0.0 10.1.14.1` |
| شبكة | `/8` إلى `/31` عادة | `/64` عادة | شبكة أو ملخصاً | `ip route 192.168.50.0 255.255.255.0 10.1.14.2` |
| Host | `/32` | `/128` | عنواناً واحداً | `ip route 10.3.30.10 255.255.255.255 10.1.12.2` |

#### الأخطاء الشائعة

- **استخدام Mask `/24` بدل `/32`** فيُحوَّل طريق الشبكة كلها بدل الـ Server وحده.
- **نسيان مسار العودة:** إذا ذهبت الحركة عبر R2، فقد تعود عبر R3، والـ Firewalls التي تتبع الـ Sessions قد تُسقط الحركة غير المتماثلة.
- **ترك Host Route قديم** بعد نقل الـ Server إلى مكان آخر، فتصبح الحركة إليه وحده معطلة بينما تعمل بقية الشبكة، وهذا من أصعب الأعطال اكتشافاً.
- **الخلط بين الـ Static Host Route والمسار `L`.** المسار `L` لعناوين الـ Router نفسه ولا يُكتب يدوياً.

#### استكشاف الأعطال

1. إذا تعطل الوصول إلى جهاز واحد فقط في شبكة سليمة، فاعرض `show ip route <عنوانه الكامل>`: هل يظهر `/32`؟
2. ابحث عن كل الـ Host Routes: `show ip route | include /32` و`show ipv6 route | include /128`.
3. تحقق من قابلية الوصول للعنوان التالي في الـ Host Route.
4. استخدم `traceroute` إلى العنوان المحدد وإلى عنوان مجاور في الشبكة نفسها، وقارن الطريقين.

#### نقاط مهمة للامتحان

- الـ Host Route بطول `/32` (الـ Mask `255.255.255.255`) في IPv4، و`/128` في IPv6.
- هو الأطول، فيفوز في أطول تطابق للـ Prefix على أي ملخص أو شبكة أو Default Route يغطي العنوان.
- المسارات `L` هي Host Routes تلقائية لعناوين الـ Interfaces، وعناوين Loopback في OSPF تظهر أيضاً `/32`.
- Host Route إلى `Null0` يُسقط حركة عنوان واحد.
- الـ Static Host Route ومسار الشبكة المغطية له يُثبَّتان معاً لأن الـ Prefix مختلف في كل منهما.

#### أسئلة مراجعة

1. اكتب Static Host Route في IPv4 إلى `192.168.50.25` عبر `10.1.14.2`.
   <details><summary>الإجابة</summary>`ip route 192.168.50.25 255.255.255.255 10.1.14.2`.</details>
2. اكتب Host Route في IPv6 إلى `2001:db8:50::25` عبر `2001:db8:14::2`.
   <details><summary>الإجابة</summary>`ipv6 route 2001:db8:50::25/128 2001:db8:14::2`.</details>
3. في الجدول `O 10.3.30.0/24` و`S 10.3.30.10/32`. أي مسار تأخذه الـ Packet إلى `10.3.30.10`، وأيهما للعنوان `10.3.30.100`؟
   <details><summary>الإجابة</summary>`10.3.30.10` تأخذ الـ Static Host Route لأنه الأطول، و`10.3.30.100` تأخذ مسار OSPF.</details>
4. كيف تُسقط على الـ Router كل الحركة الموجهة إلى `203.0.113.99` دون ACL؟
   <details><summary>الإجابة</summary>`ip route 203.0.113.99 255.255.255.255 Null0`.</details>
5. لماذا تظهر عناوين Loopback الخاصة بـ OSPF Neighbors في جدولك بطول `/32`؟
   <details><summary>الإجابة</summary>لأن OSPF يعامل Loopback Interface افتراضياً كعنوان Host ويعلنها بطول `/32` مهما كان قناعها.</details>

#### اللابات وبنك الأسئلة

- [Lab 05-01: تصميم VLSM](../../../ccna/05-subnetting-and-vlsm/labs/ccna-lab-05-01-vlsm-design/README.md) — المستوى الأساسي.
- [Lab 09-01: الـ Static Routes والافتراضية والـ Host Routes والعائمة](../../../ccna/09-static-routing/labs/ccna-lab-09-01-static-floating-routes/README.md) — المستوى الأساسي.
- [Lab 04-02: خطة عناونة IPv6 مع DHCPv6 وStatic Routes](../../../ccna/04-ipv4-and-ipv6-addressing/labs/ccna-lab-04-02-ipv6-dhcpv6-static-routing/README.md) — المستوى المتوسط.
- [Lab 09-05: الـ Host Routes لتوجيه الحركة وإسقاطها](../../../ccna/09-static-routing/labs/ccna-lab-09-05-host-route-steering-and-blackholing/README.md) — المستوى المتقدم.
- [بنك أسئلة الموضوع 3.3.c](../../../questions/ccna-200-301-v1.1/3.3.c.yaml) — 20 سؤالاً، ويمكن حلها في [محاكي الامتحانات](../../../exam/index.html) من «اختبار موضوع».
- [وحدة CCNA 09: التوجيه الثابت](../../../ccna/09-static-routing/README.md) للشرح الكامل بالإنجليزية.

<a id="topic-3.3.d"></a>
### 3.3.d — المسار الثابت العائم (Floating static)

#### الشرح

**الـ Floating static route** هو Static Route احتياطي أُعطي عمداً **Administrative Distance أكبر** من المسار الرئيسي إلى الـ Prefix نفسه. ما دام المسار الرئيسي موجوداً، يخسر الـ Floating Static Route المقارنة فلا يظهر في الـ Routing Table، وكأنه «يطفو» فوق الجدول. وعندما يختفي المسار الرئيسي، يصير العائم المرشح الوحيد، فيثبته الـ Router تلقائياً خلال لحظات، دون تدخل من أحد. وعندما يعود الرئيسي، يعود العائم إلى الانتظار.

لكي يعمل، يجب أن يتحقق شرطان:

- **الـ Prefix نفسه بالطول نفسه.** الـ Administrative Distance لا تقارن بين Prefixes مختلفة، فلو كان المسار الرئيسي `/24` والاحتياطي `/16` لثُبت الاثنان معاً، ولعمل الاحتياطي على أجزاء الـ `/16` الأخرى طوال الوقت.
- **مسافة أكبر من الرئيسي.** إذا كان الرئيسي مساراً ثابتاً (1)، فأي قيمة أكبر من 1 تكفي. وإذا كان من بروتوكول ديناميكي، فيجب أن تكون المسافة أكبر من مسافة ذلك البروتوكول: أكبر من 110 لـ OSPF، وأكبر من 90 لـ Internal EIGRP، وأكبر من 120 لـ RIP.

**الصيغة:** الرقم في آخر الأمر هو الـ Administrative Distance:

- IPv4: `ip route 0.0.0.0 0.0.0.0 172.16.99.1 10`
- IPv6: `ipv6 route ::/0 2001:db8:99::1 10`

**الحالات النموذجية:**

| المسار الرئيسي | مسافته | مسافة العائم المقترحة | ملاحظة |
|---|---|---|---|
| ثابت | 1 | 5 أو 10 | Backup Link مثل 4G/LTE أو Internet Link ثانٍ |
| Internal EIGRP | 90 | 95 أو أكثر | يجب أن يبقى أقل من 170 إن أردت أن يتغلب على External EIGRP |
| OSPF | 110 | 115 أو أكثر (غالباً 120 أو 200) | احتياطي لـ OSPF |
| RIP | 120 | 125 أو أكثر | |

**متى يتحول الـ Router إلى الـ Floating Static Route؟** فقط عندما **يختفي** المسار الرئيسي من الجدول. والـ Static Route الرئيسي يختفي إذا سقطت الـ Exit Interface الخاصة به (`down`)، أو إذا لم يعد عنوانه التالي قابلاً للوصول عبر أي مسار. وهنا فخ مهم على Ethernet Links: إذا تعطل الـ Neighbor أو أي جهاز خلف الـ Switch، قد تبقى الـ Interface لديك `up/up` لأنها متصلة بالـ Switch، فيبقى المسار الرئيسي في الجدول ولا يتحول الـ Router إلى العائم، وتضيع الحركة. الحل في الشبكات الحقيقية هو ربط المسار الرئيسي بتتبع **IP SLA** يفحص الوصول فعلياً. أما إذا كان المسار الرئيسي من OSPF، فإن سقوط الـ Adjacency بعد انتهاء Dead interval يحذف المسار، فيعمل العائم تلقائياً.

#### مثال عملي

لدى BR1 اثنان من الـ Links: الرئيسي إلى المركز عبر `10.1.14.1`، والاحتياطي عبر 4G Link يصل إلى Router لدى مزود الخدمة عنوانه `172.16.99.1` على `GigabitEthernet0/2`.

```text
BR1(config)# ip route 0.0.0.0 0.0.0.0 10.1.14.1
BR1(config)# ip route 0.0.0.0 0.0.0.0 172.16.99.1 10
BR1(config)# ipv6 route ::/0 2001:db8:14::1
BR1(config)# ipv6 route ::/0 2001:db8:99::1 10
BR1(config)# end
BR1# show ip route static | include 0.0.0.0
S*    0.0.0.0/0 [1/0] via 10.1.14.1
BR1# show running-config | include ip route
ip route 0.0.0.0 0.0.0.0 10.1.14.1
ip route 0.0.0.0 0.0.0.0 172.16.99.1 10
```

الـ Floating Static Route موجود في الإعدادات وغائب عن الجدول. لنُسقط الـ Link الرئيسي:

```text
BR1(config)# interface GigabitEthernet0/0
BR1(config-if)# shutdown
BR1(config-if)# end
BR1# show ip route static | include 0.0.0.0
S*    0.0.0.0/0 [10/0] via 172.16.99.1
BR1# show ipv6 route static
S   ::/0 [10/0]
     via 2001:DB8:99::1
```

(مخرجات تمثيلية.) لاحظ المسافة `[10/0]`: هذا هو الـ Floating Static Route وقد صار نشطاً. بعد `no shutdown` يعود `[1/0]` ويختفي العائم.

```mermaid
flowchart LR
    LAN["شبكة الفرع 192.168.50.0/24"] --> BR1
    BR1 -- "رئيسي: AD 1 عبر 10.1.14.1" --> HQ["R1 في المركز"]
    BR1 -. "عائم: AD 10 عبر 172.16.99.1" .-> LTE["راوتر مزود 4G"]
```

#### الأخطاء الشائعة

- **مسافة العائم أقل من مسافة البروتوكول الرئيسي**، كأن تكون 100 مع OSPF، فيصير العائم هو الرئيسي ويُترك OSPF.
- **الـ Prefix في الـ Floating Static Route مختلف عن الـ Prefix في المسار الرئيسي**، فيعمل العائم طوال الوقت لجزء من الحركة.
- **توقع التحويل عند تعطل الـ Neighbor على Ethernet** بينما الـ Interface المحلية ما زالت `up`؛ المسار الرئيسي يبقى ولا يحدث التحويل دون تتبع.
- **البحث عن العائم بـ `show ip route`** والظن أنه لم يُضبط؛ هو في الإعدادات فقط حتى يُحتاج إليه.
- **نسيان مسار العودة على الطريق الاحتياطي**، فيعمل الذهاب عبر 4G وتعود الردود على الـ Link المعطل.

#### استكشاف الأعطال

1. تأكد من وجود العائم في `show running-config | include ip route` ومن رقم المسافة في آخره.
2. قارن مسافته بمسافة المسار الرئيسي في `show ip route <البادئة>`.
3. اختبر بإسقاط الـ Link الرئيسي في نافذة صيانة، وراقب تغير `[1/0]` إلى `[10/0]`.
4. إذا لم يحدث التحويل والـ Interface `up`، فافحص هل العنوان التالي للرئيسي ما زال يُعتبر قابلاً للوصول؛ الحل تتبع IP SLA.
5. تحقق من أن العنوان التالي للعائم نفسه قابل للوصول، وإلا فلن يُثبت حتى عند الحاجة.

#### نقاط مهمة للامتحان

- الـ Floating Static Route هو Static Route مسافته الإدارية أكبر من مسافة المسار الرئيسي للـ Prefix نفسه بالطول نفسه.
- يُكتب الرقم في آخر الأمر: `ip route <prefix> <mask> <next-hop> <AD>`، و`ipv6 route <prefix/len> <next-hop> <AD>`.
- لا يظهر في الـ Routing Table إلا عند اختفاء المسار الرئيسي، ويظهر عندها بمسافته مثل `[10/0]`.
- كاحتياطي لـ OSPF يجب أن تكون مسافته أكبر من 110، ولـ Internal EIGRP أكبر من 90.
- الـ Primary Static Route على Ethernet قد لا يختفي عند تعطل الـ Neighbor ما دامت الـ Interface `up`.

#### أسئلة مراجعة

1. ما أصغر Administrative Distance صحيحة لـ Floating Static Route يحمي مساراً تعلمه الـ Router من OSPF؟
   <details><summary>الإجابة</summary>111، فأي قيمة أكبر من 110 تكفي.</details>
2. ضُبط `ip route 10.8.0.0 255.255.0.0 172.16.99.1 5` احتياطياً لمسار OSPF إلى الـ Prefix نفسه. ما المشكلة؟
   <details><summary>الإجابة</summary>المسافة 5 أقل من 110، فيصير الـ Static Route رئيسياً ويُترك مسار OSPF.</details>
3. لماذا لا يظهر الـ Floating Static Route في `show ip route` أثناء عمل الـ Link الرئيسي؟
   <details><summary>الإجابة</summary>لأنه خسر المقارنة بالـ Administrative Distance، والجدول يعرض المسار الفائز فقط.</details>
4. اكتب مساراً افتراضياً عائماً في IPv6 عبر `2001:db8:99::1` بمسافة 200.
   <details><summary>الإجابة</summary>`ipv6 route ::/0 2001:db8:99::1 200`.</details>
5. تعطل الـ Router في المركز، لكن BR1 لم ينتقل إلى الـ Floating Static Route، والـ Interface الخاصة به نحو الـ Switch ما زالت `up/up`. لماذا؟
   <details><summary>الإجابة</summary>لأن الـ Static Route الرئيسي لا يختفي ما دامت الـ Exit Interface `up` والعنوان التالي يبدو على شبكة متصلة؛ يلزم تتبع فعلي مثل IP SLA ليُحذف المسار الرئيسي.</details>

#### اللابات وبنك الأسئلة

- [Lab 09-01: الـ Static Routes والافتراضية والـ Host Routes والعائمة](../../../ccna/09-static-routing/labs/ccna-lab-09-01-static-floating-routes/README.md) — المستوى الأساسي.
- [Lab 09-04: Floating Static Route احتياطي لمسار OSPF](../../../ccna/09-static-routing/labs/ccna-lab-09-04-floating-static-backup-for-ospf/README.md) — المستوى المتوسط.
- [Lab 09-03: استكشاف أعطال التوجيه الثابت وفشل التحويل الاحتياطي](../../../ccna/09-static-routing/labs/ccna-lab-09-03-static-failover-troubleshooting/README.md) — المستوى المتقدم.
- [بنك أسئلة الموضوع 3.3.d](../../../questions/ccna-200-301-v1.1/3.3.d.yaml) — 20 سؤالاً، ويمكن حلها في [محاكي الامتحانات](../../../exam/index.html) من «اختبار موضوع».
- [وحدة CCNA 09: التوجيه الثابت](../../../ccna/09-static-routing/README.md) للشرح الكامل بالإنجليزية.

<a id="topic-3.4.a"></a>
### 3.4.a — علاقات الجوار في OSPFv2 (Neighbor adjacencies)

#### الشرح

**OSPF (Open Shortest Path First)** هو Interior Gateway Protocol ‏(IGP) مفتوح المعيار من نوع **حالة الـ Links (Link-state)**. الإصدار الثاني **OSPFv2** خاص بـ IPv4، والإصدار الثالث OSPFv3 يُستخدم لـ IPv6. فكرته أن كل Router يصف الـ Links الخاصة به في رسائل تُسمى **إعلانات حالة الـ Links (LSA)**، وتنتشر هذه الإعلانات إلى كل الـ Routers داخل **الـ Area**، فيملك كل Router نسخة متطابقة من **قاعدة بيانات حالة الـ Links (LSDB)**، أي خريطة كاملة للشبكة. ثم يشغل كل Router خوارزمية **SPF** (خوارزمية Dijkstra) ليحسب أقصر طريق إلى كل شبكة. وفي CCNA المطلوب **Single area**، وهي عادة **الـ Area 0 (Backbone)**.

قبل أن يتبادل جهازا Router قواعد البيانات، يجب أن يصبحا **Neighbors** ثم **متجاورين بالكامل (Adjacent)**. يتم ذلك برسائل **Hello** التي تُرسل كل 10 ثوانٍ افتراضياً على Ethernet والـ Point-to-point Links، إلى العنوان المتعدد `224.0.0.5` (كل الـ OSPF Routers). ورسائل OSPF تُحمل مباشرة فوق IP برقم البروتوكول **89**، لا فوق TCP ولا UDP.

**أنواع رسائل OSPF الخمسة:**

| النوع | الاسم | الوظيفة |
|---|---|---|
| 1 | Hello | الـ Neighbor Discovery والحفاظ على العلاقة وانتخاب DR/BDR |
| 2 | Database Description (DBD) | ملخص لمحتوى LSDB لدى المرسل |
| 3 | Link-State Request (LSR) | طلب إعلانات ناقصة |
| 4 | Link-State Update (LSU) | يحمل الإعلانات نفسها |
| 5 | Link-State Acknowledgment (LSAck) | تأكيد الاستلام |

**حالات الـ Adjacency (Neighbor states)** بالترتيب:

1. **Down:** لم تصل رسالة Hello من الـ Neighbor خلال المدة المطلوبة.
2. **Init:** وصلت Hello من الـ Neighbor، لكن الـ Router المحلي لم يجد الـ Router ID الخاص به بعد في قائمة الـ Neighbors داخلها.
3. **2-Way:** رأى كل منهما نفسه في رسالة Hello من الآخر، فصار الاتصال ثنائي الاتجاه. وهنا يحدث انتخاب DR/BDR على الشبكات من نوع Broadcast. والعلاقة بين جهازي Router عاديين (DROTHER) على الشبكة نفسها **تتوقف هنا** وهذا طبيعي.
4. **ExStart:** يتفق الطرفان على من يبدأ تبادل قاعدة البيانات (الأعلى Router ID يصبح Master).
5. **Exchange:** تبادل رسائل DBD.
6. **Loading:** طلب الإعلانات الناقصة بـ LSR واستلامها بـ LSU.
7. **Full:** قاعدتا البيانات متطابقتان، والعلاقة متجاورة بالكامل.

**شروط تكوين الـ Adjacency:** يجب أن تتطابق هذه القيم في رسائل Hello على طرفي الـ Link، وإلا يرفض الـ Router رسائل Hello الواردة فلا يظهر الـ Neighbor في الـ Neighbor Table أصلاً:

- **رقم الـ Area (Area ID).**
- **الشبكة والـ Mask** على الشبكات من نوع Broadcast.
- **مؤقت Hello ومؤقت Dead** (افتراضياً 10 و40 ثانية على Ethernet).
- **نوع المصادقة ومفتاحها** إن وُجدت.
- **نوع الـ Area** (Stub مثلاً).
- ويجب أن يكون **Router ID مختلفاً**، وأن يتطابق **MTU** وإلا علق الـ Adjacency في ExStart أو Exchange.

أما **رقم العملية (Process ID)** في `router ospf 1` فهو محلي ولا يجب أن يتطابق. والـ **Passive Interface** لا ترسل Hello، فلا يتكون عليها Adjacency، لكن شبكتها تُعلن.

**تفعيل OSPF على الـ Interfaces** له طريقتان: الأمر `network <عنوان> <wildcard> area <n>` داخل `router ospf`، الذي يفعّل OSPF على كل Interface يقع عنوانها في المدى؛ أو الأمر `ip ospf <process> area <n>` مباشرة على الـ Interface.

#### مثال عملي

ثلاثة Routers R1 وR2 وR3 على شبكة Ethernet واحدة `10.1.123.0/24` (العناوين `.1` و`.2` و`.3`)، ولكل منها Loopback0 `10.0.0.n/32`. إعداد R1:

```text
R1(config)# router ospf 1
R1(config-router)# router-id 10.0.0.1
R1(config-router)# network 10.1.123.0 0.0.0.255 area 0
R1(config-router)# network 10.0.0.1 0.0.0.0 area 0
R1(config-router)# network 192.168.10.0 0.0.0.255 area 0
R1(config-router)# passive-interface GigabitEthernet0/2
R1(config-router)# end
%OSPF-5-ADJCHG: Process 1, Nbr 10.0.0.2 on GigabitEthernet0/0 from LOADING to FULL, Loading Done
%OSPF-5-ADJCHG: Process 1, Nbr 10.0.0.3 on GigabitEthernet0/0 from LOADING to FULL, Loading Done
```

التحقق (مخرجات تمثيلية):

```text
R1# show ip ospf neighbor

Neighbor ID     Pri   State           Dead Time   Address         Interface
10.0.0.2          1   FULL/BDR        00:00:38    10.1.123.2      GigabitEthernet0/0
10.0.0.3          1   FULL/DR         00:00:33    10.1.123.3      GigabitEthernet0/0
```

قراءة الأعمدة: `Neighbor ID` هو الـ Router ID للـ Neighbor وليس عنوان الـ Interface لديه، و`Pri` أولويته على هذا الـ Link، و`State` حالة العلاقة ثم دور الـ Neighbor (DR أو BDR أو DROTHER)، و`Dead Time` الوقت المتبقي قبل إعلان الـ Neighbor ميتاً إن لم تصل Hello (يبدأ من 40 ويتناقص ثم يعود عند كل Hello)، و`Address` عنوان الـ Interface لدى الـ Neighbor.

```text
R1# show ip ospf interface GigabitEthernet0/0
GigabitEthernet0/0 is up, line protocol is up
  Internet Address 10.1.123.1/24, Area 0, Attached via Network Statement
  Process ID 1, Router ID 10.0.0.1, Network Type BROADCAST, Cost: 1
  Transmit Delay is 1 sec, State DROTHER, Priority 1
  Designated Router (ID) 10.0.0.3, Interface address 10.1.123.3
  Backup Designated router (ID) 10.0.0.2, Interface address 10.1.123.2
  Timer intervals configured, Hello 10, Dead 40, Wait 40, Retransmit 5
    Hello due in 00:00:06
  Neighbor Count is 2, Adjacent neighbor count is 2
    Adjacent with neighbor 10.0.0.2  (Backup Designated Router)
    Adjacent with neighbor 10.0.0.3  (Designated Router)
```

#### الأخطاء الشائعة

- **عدم تطابق الـ Hello/Dead Timers** بعد تعديلها على طرف واحد.
- **رقم Area مختلف** على طرفي الـ Link، مثل `area 0` و`area 1`.
- **wildcard خاطئ في `network`** فلا يُفعّل OSPF على الـ Interface المقصودة؛ تذكر أن الـ wildcard معكوس الـ Mask (`0.0.0.255` لـ `/24`).
- **جعل الـ Interface التي تربط بين الـ Routers Passive** بالخطأ، فتختفي العلاقة.
- **الظن أن `2WAY/DROTHER` عطل.** هي الحالة الطبيعية بين جهازي Router ليس أي منهما DR أو BDR.
- **MTU مختلف** فيعلق الـ Adjacency في `EXSTART` أو `EXCHANGE`.

#### استكشاف الأعطال

1. `show ip ospf neighbor`: هل الـ Neighbor موجود؟ وما حالته؟ غياب تام يعني أن Hello لا تصل أو تُرفض؛ وتوقف عند `INIT` يعني أن الاتجاه واحد؛ وتوقف عند `EXSTART` يشير غالباً إلى MTU.
2. `show ip ospf interface <if>` على الطرفين: قارن الـ Area والـ Mask وHello/Dead ونوع الشبكة، وتأكد أن الـ Interface ليست Passive.
3. `show ip protocols`: تحقق من أسطر `Routing for Networks` ومن الـ Passive Interfaces.
4. `ping` لعنوان الـ Neighbor للتأكد من الطبقة الثالثة، وتحقق من عدم وجود ACL تمنع البروتوكول 89.
5. `debug ip ospf hello` و`debug ip ospf adj` في بيئة اختبار يُظهران سبب الرفض صراحة، مثل `Mismatched hello parameters`.

#### نقاط مهمة للامتحان

- Hello كل 10 ثوانٍ وDead كل 40 ثانية افتراضياً على Ethernet والـ Point-to-point Links، وتُرسل إلى `224.0.0.5`.
- حالات الـ Adjacency: Down ثم Init ثم 2-Way ثم ExStart ثم Exchange ثم Loading ثم Full.
- شروط الـ Adjacency: Area واحدة، شبكة وMask متطابقان، Hello/Dead متطابقان، مصادقة متطابقة، Router ID فريد، MTU متطابق.
- رقم العملية في `router ospf <id>` محلي ولا يجب أن يتطابق.
- `2WAY/DROTHER` حالة طبيعية بين جهازي Router عاديين على شبكة Broadcast.
- OSPF يعمل مباشرة فوق IP برقم البروتوكول 89.

#### أسئلة مراجعة

1. ما الحالة التي يتوقف عندها الـ Adjacency إذا وصلت Hello من الـ Neighbor لكنها لا تحتوي Router ID الخاص بالـ Router الذي استقبلها؟
   <details><summary>الإجابة</summary>`INIT`.</details>
2. جهازا Router، ضُبط الأول على `router ospf 1` والثاني على `router ospf 20`. هل يتكون الـ Adjacency؟
   <details><summary>الإجابة</summary>نعم، لأن رقم العملية محلي ولا يُحمل في رسائل Hello.</details>
3. لديك Neighbor عالق في حالة `EXSTART`. ما السبب الأكثر شيوعاً؟
   <details><summary>الإجابة</summary>عدم تطابق MTU على طرفي الـ Link.</details>
4. ما الـ wildcard المناسب في أمر `network` لتفعيل OSPF على الـ Interface `10.1.12.1/30` فقط؟
   <details><summary>الإجابة</summary>`network 10.1.12.1 0.0.0.0 area 0` لتفعيلها بعنوانها الدقيق، أو `network 10.1.12.0 0.0.0.3 area 0` لكل الشبكة `/30`.</details>
5. ما الذي يحدث عند جعل الـ Interface نحو المستخدمين `passive-interface`؟
   <details><summary>الإجابة</summary>تتوقف عن إرسال Hello فلا يتكون عليها Adjacency، لكن شبكتها تبقى معلنة في OSPF.</details>
6. ماذا يعني عمود `Dead Time` في `show ip ospf neighbor`؟
   <details><summary>الإجابة</summary>الوقت المتبقي قبل أن يعلن الـ Router الـ Neighbor ميتاً إذا لم تصل منه Hello جديدة؛ يعود إلى 40 ثانية مع كل Hello.</details>

#### اللابات وبنك الأسئلة

- [Lab 10-01: OSPFv2 في Area واحدة](../../../ccna/10-ospf/labs/ccna-lab-10-01-single-area-ospfv2/README.md) — المستوى الأساسي.
- [Lab 10-02: نوع الشبكة نقطة إلى نقطة وOSPFv3](../../../ccna/10-ospf/labs/ccna-lab-10-02-ospf-p2p-and-ospfv3/README.md) — المستوى المتوسط.
- [Lab 16-03: أدوات الاستكشاف وIP SLA وتوثيق التذاكر](../../../ccna/16-network-troubleshooting/labs/ccna-lab-16-03-tools-sla-ticketing/README.md) — المستوى المتوسط.
- [Lab 10-03: استكشاف أعطال OSPFv2 في الـ Area 0](../../../ccna/10-ospf/labs/ccna-lab-10-03-ospf-troubleshooting/README.md) — المستوى المتقدم.
- [Lab 10-04: قواعد اختيار Router ID وتكراره](../../../ccna/10-ospf/labs/ccna-lab-10-04-ospf-router-id-conflicts/README.md) — المستوى المتقدم.
- [Lab 13-03: البحث عن أعطال الـ ACLs](../../../ccna/13-access-control-lists/labs/ccna-lab-13-03-acl-fault-hunt/README.md) — المستوى المتقدم.
- [Lab 16-01: استكشاف أعطال متعددة بمنهجية](../../../ccna/16-network-troubleshooting/labs/ccna-lab-16-01-multi-fault-troubleshooting/README.md) — المستوى المتقدم.
- [بنك أسئلة الموضوع 3.4.a](../../../questions/ccna-200-301-v1.1/3.4.a.yaml) — 21 سؤالاً، ويمكن حلها في [محاكي الامتحانات](../../../exam/index.html) من «اختبار موضوع».
- [وحدة CCNA 10: OSPF](../../../ccna/10-ospf/README.md) للشرح الكامل بالإنجليزية.

<a id="topic-3.4.b"></a>
### 3.4.b — نوع الشبكة نقطة إلى نقطة في OSPF (Point-to-point)

#### الشرح

يتصرف OSPF بشكل مختلف بحسب **نوع الشبكة (Network type)** المضبوط على الـ Interface. نوع الشبكة يحدد: هل يُنتخب DR وBDR؟ وما القيم الافتراضية للـ Timers؟ وكيف يُكتشف الـ Neighbors؟ والنوعان المطلوبان في CCNA هما **Broadcast** (القسم 3.4.c) و**Point-to-point**.

**نوع نقطة إلى نقطة (Point-to-point)** يُستخدم عندما يوجد على الـ Link **جهازا Router فقط**. لأنه لا يوجد إلا Neighbor واحد، فلا معنى لانتخاب DR أو BDR، فيتكون الـ Adjacency مباشرة من 2-Way إلى Full دون انتخاب ودون انتظار. والنتيجة:

- **لا DR ولا BDR.** وفي `show ip ospf neighbor` تظهر الحالة `FULL/  -` بشرطة بدل الدور.
- **تقارب أسرع:** على Broadcast ينتظر الـ Router مؤقت **Wait** (يساوي Dead، أي 40 ثانية) قبل الانتخاب عند تشغيل الـ Interface؛ على نقطة إلى نقطة لا يوجد هذا الانتظار.
- **إعلانات أبسط:** لا يحتاج الـ Link إلى LSA من النوع 2 (Network LSA) الذي يولده DR، فتصغر قاعدة البيانات.
- **القيم الافتراضية نفسها للـ Timers:** Hello 10 ثوانٍ وDead 40 ثانية، والرسائل إلى `224.0.0.5`.

**متى يكون النوع نقطة إلى نقطة افتراضياً؟** على الـ Serial Interfaces بـ HDLC Encapsulation أو PPP، وعلى GRE Tunnels. أما Ethernet Interfaces فنوعها الافتراضي Broadcast حتى لو لم يكن عليها إلا جهازا Router. ولذلك من الممارسات الشائعة في الشبكات الحديثة ضبط Ethernet Links بين الـ Routers يدوياً على نقطة إلى نقطة بالأمر `ip ospf network point-to-point` على الـ Interface.

**الشرط الأهم: التطابق على الطرفين.** يجب ضبط النوع نفسه على الطرفين. إذا كان طرف Broadcast والآخر Point-to-point فإن الـ Timers متساوية (10/40)، لذلك قد يتكون الـ Adjacency ويصل إلى Full، لكن الطرفين يصفان الـ Link بطريقتين مختلفتين في قاعدة البيانات: أحدهما ينتظر DR والآخر لا يعترف به، فتفشل حسابات SPF ولا تُثبت المسارات عبر الـ Link. هذا من الأعطال الخادعة لأن `show ip ospf neighbor` يبدو سليماً.

**مقارنة الأنواع الأربعة الأساسية في OSPFv2:**

| نوع الشبكة | الافتراضي على | DR/BDR | Hello/Dead | الـ Neighbor Discovery |
|---|---|---|---|---|
| Broadcast | Ethernet | نعم | 10/40 | تلقائي بـ `224.0.0.5` |
| Point-to-point | Serial بـ HDLC/PPP، وGRE | لا | 10/40 | تلقائي بـ `224.0.0.5` |
| Non-broadcast (NBMA) | Frame Relay قديماً | نعم | 30/120 | Neighbors يُضبطون يدوياً |
| Point-to-multipoint | يدوي | لا | 30/120 | تلقائي |

النوعان الأخيران للاطلاع فقط في CCNA، والتركيز على الأولين.

ومن الآثار الجانبية الإيجابية: ضبط الـ **Loopback** Interface على `ip ospf network point-to-point` يجعل OSPF يعلنها بقناعها الحقيقي بدل `/32`.

#### مثال عملي

لدينا Ethernet Link بين R3 وR4: `10.1.34.0/30` (R3 هو `.1` وR4 هو `.2`). قبل التعديل كان النوع Broadcast، وكان أحد الطرفين DR والآخر BDR. نضبطه على الطرفين:

```text
R3(config)# interface GigabitEthernet0/3
R3(config-if)# ip ospf network point-to-point
R3(config-if)# ip ospf 1 area 0
R4(config)# interface GigabitEthernet0/0
R4(config-if)# ip ospf network point-to-point
R4(config-if)# ip ospf 1 area 0
```

التحقق (مخرجات تمثيلية):

```text
R3# show ip ospf neighbor GigabitEthernet0/3

Neighbor ID     Pri   State           Dead Time   Address         Interface
10.0.0.4          0   FULL/  -        00:00:35    10.1.34.2       GigabitEthernet0/3

R3# show ip ospf interface GigabitEthernet0/3
GigabitEthernet0/3 is up, line protocol is up
  Internet Address 10.1.34.1/30, Area 0, Attached via Interface Enable
  Process ID 1, Router ID 10.0.0.3, Network Type POINT_TO_POINT, Cost: 1
  Transmit Delay is 1 sec, State POINT_TO_POINT
  Timer intervals configured, Hello 10, Dead 40, Wait 40, Retransmit 5
    Hello due in 00:00:03
  Neighbor Count is 1, Adjacent neighbor count is 1
    Adjacent with neighbor 10.0.0.4

R3# show ip ospf interface brief
Interface    PID   Area            IP Address/Mask    Cost  State Nbrs F/C
Gi0/3        1     0               10.1.34.1/30       1     P2P   1/1
Gi0/0        1     0               10.1.123.3/24      1     DR    2/2
```

لاحظ: لا يوجد سطر `Designated Router` في مخرجات الـ Interface، والحالة `P2P`، والأولوية تظهر 0 عند الـ Neighbor لأنها لا تُستخدم. ولاحظ أيضاً `Attached via Interface Enable` لأننا فعّلنا OSPF بالأمر على الـ Interface لا بأمر `network`.

#### الأخطاء الشائعة

- **ضبط `ip ospf network point-to-point` على طرف واحد فقط**، فيصل الـ Adjacency إلى Full لكن المسارات عبر الـ Link لا تظهر.
- **استخدام نوع نقطة إلى نقطة على شبكة Ethernet بها أكثر من جهازي Router**؛ هذا النوع يفترض Neighbor واحداً.
- **الظن أن الشرطة في `FULL/  -` تعني خللاً.** هي الحالة الصحيحة على Point-to-point Link.
- **محاولة تعديل الأولوية للتأثير في الانتخاب** على Point-to-point Link، ولا يوجد انتخاب أصلاً.

#### استكشاف الأعطال

1. `show ip ospf interface <if> | include Network Type` على الطرفين: يجب أن يتطابق النوع.
2. إذا كان الـ Adjacency `FULL` والمسارات مفقودة، فشكّ فوراً في عدم تطابق نوع الشبكة.
3. `show ip ospf database` قد يظهر LSA من النوع 2 لـ Link يُفترض أنه نقطة إلى نقطة، وهذا دليل على أن أحد الطرفين ما زال Broadcast.
4. بعد التعديل، تابع `show ip ospf neighbor` حتى يعود الـ Adjacency إلى `FULL/  -`.

#### نقاط مهمة للامتحان

- نقطة إلى نقطة: لا DR ولا BDR، والحالة `FULL/  -`، والـ Timers 10/40.
- هو النوع الافتراضي على Serial بـ HDLC أو PPP، أما على Ethernet فالافتراضي Broadcast.
- الأمر على الـ Interface: `ip ospf network point-to-point`، ويجب ضبطه على الطرفين.
- عدم تطابق Broadcast مع Point-to-point قد يعطي Adjacency `FULL` بلا مسارات.
- فوائده: لا انتظار لمؤقت Wait، ولا LSA من النوع 2، وتقارب أسرع.

#### أسئلة مراجعة

1. ما الحالة التي تظهر في `show ip ospf neighbor` لـ Neighbor على Point-to-point Link سليم؟
   <details><summary>الإجابة</summary>`FULL/  -`، بلا دور DR أو BDR.</details>
2. ما نوع شبكة OSPF الافتراضي على GigabitEthernet Interface تربط جهازي Router فقط؟
   <details><summary>الإجابة</summary>Broadcast، لأن النوع يعتمد على تقنية الـ Interface لا على عدد الأجهزة.</details>
3. اذكر فائدتين لضبط Ethernet Link بين جهازي Router على نقطة إلى نقطة.
   <details><summary>الإجابة</summary>إلغاء انتخاب DR/BDR وانتظار مؤقت Wait فيتقارب الـ Adjacency أسرع، وعدم توليد LSA من النوع 2 فتصغر قاعدة البيانات.</details>
4. ضُبط طرف على Point-to-point وبقي الآخر Broadcast، والـ Adjacency `FULL`. ما العرض المتوقع؟
   <details><summary>الإجابة</summary>غياب المسارات التي يجب أن تمر عبر هذا الـ Link، رغم أن الـ Adjacency يبدو سليماً.</details>
5. ما مؤقتا Hello وDead على OSPF Point-to-point Link افتراضياً؟
   <details><summary>الإجابة</summary>10 ثوانٍ و40 ثانية.</details>

#### اللابات وبنك الأسئلة

- [Lab 10-01: OSPFv2 في Area واحدة](../../../ccna/10-ospf/labs/ccna-lab-10-01-single-area-ospfv2/README.md) — المستوى الأساسي.
- [Lab 10-02: نوع الشبكة نقطة إلى نقطة وOSPFv3](../../../ccna/10-ospf/labs/ccna-lab-10-02-ospf-p2p-and-ospfv3/README.md) — المستوى المتوسط.
- [Lab 10-03: استكشاف أعطال OSPFv2 في الـ Area 0](../../../ccna/10-ospf/labs/ccna-lab-10-03-ospf-troubleshooting/README.md) — المستوى المتقدم.
- [بنك أسئلة الموضوع 3.4.b](../../../questions/ccna-200-301-v1.1/3.4.b.yaml) — 20 سؤالاً، ويمكن حلها في [محاكي الامتحانات](../../../exam/index.html) من «اختبار موضوع».
- [وحدة CCNA 10: OSPF](../../../ccna/10-ospf/README.md) للشرح الكامل بالإنجليزية.

<a id="topic-3.4.c"></a>
### 3.4.c — شبكة البث وانتخاب DR/BDR في OSPF (Broadcast (DR/BDR selection))

#### الشرح

على شبكة **Broadcast** مثل Ethernet قد يتصل عدد كبير من الـ Routers بالـ Switch نفسه. لو كوّن كل Router علاقة كاملة (Full) مع كل Router آخر، لاحتجنا إلى n(n−1)/2 علاقة، ولأرسل كل Router كل تحديث إلى كل الآخرين، فيتكرر الـ Flooding. الحل في OSPF هو انتخاب:

- **الـ Designated Router (DR):** نقطة مركزية على الشبكة. كل الـ Routers تكوّن علاقة Full معه، وترسل إليه تحديثاتها على العنوان `224.0.0.6` (كل DR وBDR)، فيعيد هو إغراقها إلى الجميع على `224.0.0.5`. وهو أيضاً من يولد **LSA من النوع 2 (Network LSA)** الذي يصف الشبكة والـ Routers المتصلة بها.
- **الـ Backup Designated Router (BDR):** يكوّن علاقة Full مع الجميع أيضاً، ويستمع لكل شيء، ويحل محل DR فوراً إذا سقط.
- **باقي الـ Routers (DROTHER):** تكوّن Full مع DR وBDR فقط، وتبقى فيما بينها في حالة **2-Way**.

**قواعد الانتخاب:**

1. **أعلى أولوية على الـ Interface (OSPF priority)** تفوز. القيمة من 0 إلى 255، والافتراضية **1**، وتُضبط بـ `ip ospf priority <n>` على الـ Interface.
2. عند التعادل في الأولوية، يفوز **أعلى Router ID**.
3. الأولوية **0** تعني أن الـ Router **لا يشارك** في الانتخاب أبداً، فيبقى DROTHER دائماً.
4. يُنتخب BDR أولاً بالقواعد نفسها، ثم يُرقّى إلى DR إذا لم يوجد DR.
5. **الانتخاب غير استباقي (Non-preemptive):** إذا انضم لاحقاً Router بأولوية أعلى، فلن يأخذ دور DR الحالي. يتغير الدور فقط إذا سقط DR (فيترقى BDR ويُنتخب BDR جديد)، أو إذا أُعيد تشغيل عملية OSPF بـ `clear ip ospf process` على DR (ثم على BDR) الحاليين، فيفقدان دوريهما ويُعاد الانتخاب.

لاحظ أن الدور خاص **بالـ Interface** وليس بالـ Router كله؛ الـ Router نفسه قد يكون DR على شبكة وDROTHER على أخرى.

**توفير العلاقات:** مع DR وBDR يحتاج كل DROTHER إلى علاقتين كاملتين فقط، ويحتاج DR وBDR إلى علاقة فيما بينهما. فعدد العلاقات الكاملة = 2 × (n − 2) + 1:

| عدد الـ Routers n | علاقات كاملة دون DR | علاقات كاملة مع DR/BDR |
|---|---|---|
| 4 | 6 | 5 |
| 10 | 45 | 17 |

#### مثال عملي

أربعة Routers على `10.1.123.0/24`. نريد R1 أن يكون DR وR2 أن يكون BDR، وR4 ألا يشارك أبداً:

| الـ Router | Router ID | الأولوية المضبوطة | الدور الناتج |
|---|---|---|---|
| R1 | 10.0.0.1 | 255 | DR |
| R2 | 10.0.0.2 | 100 | BDR |
| R3 | 10.0.0.3 | 1 (افتراضية) | DROTHER |
| R4 | 10.0.0.4 | 0 | DROTHER، لا يشارك |

لو لم نغير الأولويات (كلها 1)، لفاز R4 بدور DR لأنه صاحب أعلى Router ID، ثم R3 بدور BDR، بشرط أن تبدأ كلها معاً.

```text
R1(config)# interface GigabitEthernet0/0
R1(config-if)# ip ospf priority 255
R2(config)# interface GigabitEthernet0/0
R2(config-if)# ip ospf priority 100
R4(config)# interface GigabitEthernet0/0
R4(config-if)# ip ospf priority 0
R1# clear ip ospf process
Reset ALL OSPF processes? [no]: yes
```

لأن الانتخاب غير استباقي، احتجنا إلى إعادة تشغيل العملية ليأخذ الترتيب الجديد أثره. الأمر أعلاه على R1 للتوضيح فقط؛ فإعادة تشغيله على R1 وحده لا تنزع الدور من DR وBDR الحاليين، لذلك يجب تنفيذه على DR وBDR الحاليين على الأقل، والأضمن على كل الـ Routers في الشبكة. النتيجة من وجهة نظر R3 (مخرجات تمثيلية):

```text
R3# show ip ospf neighbor

Neighbor ID     Pri   State           Dead Time   Address         Interface
10.0.0.1        255   FULL/DR         00:00:37    10.1.123.1      GigabitEthernet0/0
10.0.0.2        100   FULL/BDR        00:00:34    10.1.123.2      GigabitEthernet0/0
10.0.0.4          0   2WAY/DROTHER    00:00:31    10.1.123.4      GigabitEthernet0/0

R3# show ip ospf interface GigabitEthernet0/0 | include State|Designated|Backup
  Transmit Delay is 1 sec, State DROTHER, Priority 1
  Designated Router (ID) 10.0.0.1, Interface address 10.1.123.1
  Backup Designated router (ID) 10.0.0.2, Interface address 10.1.123.2
```

R3 في حالة Full مع DR وBDR، وفي `2WAY/DROTHER` مع R4، وهذا هو السلوك الصحيح تماماً.

```mermaid
flowchart TB
    subgraph SEG["الشبكة 10.1.123.0/24"]
        R1["R1 — DR<br/>أولوية 255"]
        R2["R2 — BDR<br/>أولوية 100"]
        R3["R3 — DROTHER<br/>أولوية 1"]
        R4["R4 — DROTHER<br/>أولوية 0"]
    end
    R3 -- "LSU إلى 224.0.0.6" --> R1
    R3 -- "LSU إلى 224.0.0.6" --> R2
    R1 -- "إعادة الإغراق إلى 224.0.0.5" --> R4
    R3 -. "2-Way فقط" .- R4
```

#### الأخطاء الشائعة

- **توقع أن يأخذ Router جديد بأولوية أعلى دور DR فوراً.** الانتخاب غير استباقي.
- **ضبط الأولوية على مستوى الـ Router.** الأمر `ip ospf priority` على الـ Interface.
- **ضبط الأولوية 0 على كل الـ Routers**، فلا يُنتخب DR ولا يتكون أي Adjacency كامل على الشبكة.
- **اعتبار `2WAY/DROTHER` عطلاً** ومحاولة إصلاحه.
- **نسيان أن Router ID هو الفاصل عند التعادل**، لا عنوان الـ Interface مباشرة.

#### استكشاف الأعطال

1. `show ip ospf interface <if>`: من DR ومن BDR؟ وما أولوية هذه الـ Interface؟
2. `show ip ospf neighbor`: الحالة مع DR وBDR يجب أن تكون `FULL`، ومع بقية DROTHER `2WAY`.
3. إذا لم يكن DR هو المتوقع، فتذكر أن الانتخاب غير استباقي: من بدأ أولاً قد فاز. استخدم `clear ip ospf process` في نافذة صيانة.
4. إذا لم يظهر DR إطلاقاً (`DR 0.0.0.0` أو `No designated router`)، فتحقق من أن أولوية الجميع ليست 0.
5. `show ip ospf database network` يعرض LSA من النوع 2 الذي يولده DR لكل شبكة.

#### نقاط مهمة للامتحان

- الأولوية الافتراضية 1، والمدى 0–255، والأعلى يفوز، ثم أعلى Router ID عند التعادل.
- الأولوية 0 تعني عدم المشاركة في الانتخاب.
- الانتخاب غير استباقي؛ يتغير الدور عند سقوط DR أو إعادة تشغيل العملية.
- DROTHER ترسل التحديثات إلى `224.0.0.6`، وDR يعيد إغراقها إلى `224.0.0.5`.
- DROTHER فيما بينها `2WAY/DROTHER`، ومع DR وBDR `FULL`.
- DR يولد LSA من النوع 2 للشبكة، والدور خاص بكل Interface.

#### أسئلة مراجعة

1. ثلاثة Routers بأولوية افتراضية وRouter IDs هي `10.0.0.5` و`10.0.0.9` و`10.0.0.7` بدأت معاً. من DR ومن BDR؟
   <details><summary>الإجابة</summary>DR هو `10.0.0.9` وBDR هو `10.0.0.7`، لأن الأولويات متساوية فيُحسم بأعلى Router ID.</details>
2. انضم Router جديد بأولوية 200 إلى شبكة فيها DR بأولوية 1. ماذا يحدث؟
   <details><summary>الإجابة</summary>لا يتغير DR لأن الانتخاب غير استباقي؛ يصبح الجديد DROTHER، وربما BDR فقط إن لم يكن هناك BDR.</details>
3. ما العنوان الذي ترسل إليه DROTHER تحديثاتها على شبكة Broadcast؟
   <details><summary>الإجابة</summary>`224.0.0.6`، الذي يستمع إليه DR وBDR فقط.</details>
4. كم علاقة Full تلزم على شبكة فيها 6 Routers مع DR/BDR؟
   <details><summary>الإجابة</summary>2 × (6 − 2) + 1 = 9 علاقات.</details>
5. ما الأمر الذي يمنع Router من أن يصبح DR أو BDR على Interface معينة؟
   <details><summary>الإجابة</summary>`ip ospf priority 0` على تلك الـ Interface.</details>
6. سقط DR. ماذا يحدث فوراً؟
   <details><summary>الإجابة</summary>يترقى BDR إلى DR، ويُنتخب BDR جديد من بين DROTHER المشاركين.</details>

#### اللابات وبنك الأسئلة

- [Lab 10-01: OSPFv2 في Area واحدة](../../../ccna/10-ospf/labs/ccna-lab-10-01-single-area-ospfv2/README.md) — المستوى الأساسي.
- [Lab 10-02: نوع الشبكة نقطة إلى نقطة وOSPFv3](../../../ccna/10-ospf/labs/ccna-lab-10-02-ospf-p2p-and-ospfv3/README.md) — المستوى المتوسط.
- [Lab 10-03: استكشاف أعطال OSPFv2 في الـ Area 0](../../../ccna/10-ospf/labs/ccna-lab-10-03-ospf-troubleshooting/README.md) — المستوى المتقدم.
- [بنك أسئلة الموضوع 3.4.c](../../../questions/ccna-200-301-v1.1/3.4.c.yaml) — 21 سؤالاً، ويمكن حلها في [محاكي الامتحانات](../../../exam/index.html) من «اختبار موضوع».
- [وحدة CCNA 10: OSPF](../../../ccna/10-ospf/README.md) للشرح الكامل بالإنجليزية.

<a id="topic-3.4.d"></a>
### 3.4.d — معرّف الراوتر في OSPF (Router ID)

#### الشرح

**معرّف الـ Router (Router ID, RID)** رقم بطول 32 بتاً يُكتب بصيغة عنوان IPv4، مثل `10.0.0.1`، ويعرّف الـ Router بشكل فريد داخل نطاق OSPF. هو «اسم» الـ Router في البروتوكول: يظهر في كل رسالة Hello، وفي كل LSA يولده الـ Router، وفي عمود `Neighbor ID` عند جيرانه، ويُستخدم لحسم التعادل في انتخاب DR/BDR وفي تحديد Master أثناء تبادل قاعدة البيانات. ورغم أنه بصيغة عنوان IP، فهو **ليس عنواناً يجب أن يكون قابلاً للوصول**؛ هو مجرد معرّف.

**ترتيب اختيار Router ID** عند بدء عملية OSPF:

1. القيمة المضبوطة يدوياً بالأمر **`router-id`** داخل `router ospf`.
2. إن لم توجد: **أعلى عنوان IPv4 على Loopback Interface** حالتها `up/up`.
3. إن لم توجد Loopback: **أعلى عنوان IPv4 على أي Physical Interface** حالتها `up/up`.

في الخطوتين 2 و3 لا يُشترط أن يكون OSPF مفعّلاً على الـ Interface التي يؤخذ منها العنوان.

إن لم يجد الـ Router أي عنوان IPv4 مناسب ولم يُضبط `router-id`، فلن تبدأ عملية OSPF. وهذا مهم في OSPFv3 على Router يعمل بـ IPv6 فقط، حيث يجب ضبط `router-id` يدوياً بصيغة عنوان IPv4.

**الاختيار يحدث مرة واحدة.** بعد أن يختار الـ Router معرّفه، لا يتغير تلقائياً حتى لو أُضيفت Loopback بعنوان أعلى أو سقطت الـ Interface التي أُخذ منها. وإذا غيرت `router-id` يدوياً، يطبع IOS تنبيهاً بأن التغيير يحتاج إلى إعادة تحميل أو إلى `clear ip ospf process`، وهذا الأمر **يعيد بناء كل الـ Adjacencies** فيسبب انقطاعاً قصيراً.

**لماذا Loopback؟** لأنها Interface منطقية لا تسقط ما دام الـ Router يعمل، فتعطي معرّفاً مستقراً. والممارسة الأفضل هي ضبط `router-id` يدوياً، وجعله مساوياً لعنوان Loopback0 حتى يسهل الربط بين المعرّف والجهاز.

**تكرار Router ID** من أخطر أخطاء OSPF:

- **بين جهازي Router متجاورين مباشرة (Neighbors):** لا يتكون الـ Adjacency، ويسجل الـ Router رسالة مثل `%OSPF-4-DUP_RTRID_NBR`.
- **بين جهازي Router غير متجاورين في الـ Area نفسها:** كل منهما يولد LSA بالمعرّف نفسه، فيستبدل كل منهما إعلانات الآخر باستمرار، وتظهر رسائل في السجل وتتأرجح المسارات (Flapping).

#### مثال عملي

**تتبع قاعدة الاختيار:** لا يحتوي الـ Router R5 على `router-id`، والـ Interfaces لديه:

| الـ Interface | العنوان | الحالة |
|---|---|---|
| GigabitEthernet0/0 | `192.168.1.1` | up/up |
| GigabitEthernet0/1 | `10.1.15.2` | up/up |
| Loopback0 | `10.0.0.5` | up/up |
| Loopback1 | `172.16.255.5` | administratively down |

النتيجة: Router ID هو `10.0.0.5`. لا يُختار `192.168.1.1` رغم أنه أعلى، لأن Loopback لها الأولوية على الـ Physical Interfaces، ولا يُختار `172.16.255.5` لأن Loopback1 ليست `up/up`.

**الضبط اليدوي والتحقق:**

```text
R5(config)# router ospf 1
R5(config-router)# router-id 10.0.0.55
% OSPF: Reload or use "clear ip ospf process" command, for this to take effect
R5(config-router)# end
R5# clear ip ospf process
Reset ALL OSPF processes? [no]: yes
R5# show ip ospf | include ID
 Routing Process "ospf 1" with ID 10.0.0.55
R5# show ip protocols | include Router ID
  Router ID 10.0.0.55
```

(مخرجات تمثيلية.) وعند الـ Neighbor يظهر المعرّف الجديد في `show ip ospf neighbor` تحت `Neighbor ID`.

**عرض رسالة التكرار (تمثيلية):**

```text
%OSPF-4-DUP_RTRID_NBR: OSPF detected duplicate router-id 10.0.0.55 from 10.1.15.1 on interface GigabitEthernet0/1
```

#### الأخطاء الشائعة

- **نسخ إعدادات Router إلى آخر دون تعديل `router-id`**، وهو أشهر سبب للتكرار.
- **تغيير `router-id` وتوقع أثره فوراً** دون `clear ip ospf process`.
- **الظن أن أعلى عنوان مطلقاً هو المعرّف** مع وجود Loopback؛ Loopback تتقدم على الـ Physical Interfaces.
- **الظن أن Router ID يجب أن يكون قابلاً للوصول** أو معلناً في OSPF.
- **تشغيل Router بـ IPv6 فقط دون `router-id`** في OSPFv3، فلا تبدأ العملية.

#### استكشاف الأعطال

1. `show ip ospf | include ID` أو `show ip protocols` لمعرفة المعرّف الحالي.
2. إذا لم يتكون Adjacency وظهرت رسالة `DUP_RTRID`، فقارن المعرّفات على الطرفين وعدّل أحدهما ثم أعد تشغيل العملية.
3. إذا تأرجحت المسارات، فابحث في `show ip ospf database` عن LSA من النوع 1 بمعرّف واحد يتغير محتواه باستمرار.
4. بعد تعديل المعرّف تحقق عند الـ Neighbors من `Neighbor ID` الجديد.

#### نقاط مهمة للامتحان

- ترتيب الاختيار: `router-id` اليدوي، ثم أعلى IPv4 على Loopback `up/up`، ثم أعلى IPv4 على Physical Interface `up/up`.
- المعرّف بطول 32 بتاً بصيغة IPv4، ولا يجب أن يكون قابلاً للوصول.
- تغيير المعرّف يحتاج `clear ip ospf process` أو إعادة تحميل، ويعيد بناء الـ Adjacencies.
- المعرّف يجب أن يكون فريداً؛ التكرار بين جهازين متجاورين مباشرة يمنع الـ Adjacency.
- `Neighbor ID` في `show ip ospf neighbor` هو الـ Router ID للـ Neighbor وليس عنوان الـ Interface لديه.
- المعرّف يحسم التعادل في انتخاب DR/BDR.

#### أسئلة مراجعة

1. لديك Router بلا `router-id`، وعناوين الـ Physical Interfaces لديه `192.168.9.1` و`10.9.9.1`، وLoopback0 `10.0.0.9`. ما Router ID؟
   <details><summary>الإجابة</summary>`10.0.0.9`، لأن Loopback تتقدم على الـ Physical Interfaces.</details>
2. أضفت Loopback جديدة بعنوان `10.0.0.99` بعد تشغيل OSPF. هل يتغير المعرّف؟
   <details><summary>الإجابة</summary>لا، المعرّف يُختار عند بدء العملية فقط، ولا يتغير إلا بإعادة تشغيلها.</details>
3. ما الرسالة المتوقعة إذا كان لجهازين متجاورين مباشرة المعرّف نفسه، وما أثرها؟
   <details><summary>الإجابة</summary>رسالة `%OSPF-4-DUP_RTRID_NBR`، ولا يتكون الـ Adjacency.</details>
4. لماذا يُفضل ضبط `router-id` يدوياً؟
   <details><summary>الإجابة</summary>ليبقى ثابتاً ومعروفاً مسبقاً، ولا يعتمد على حالة الـ Interfaces أو ترتيب تشغيلها، ويسهل ربطه بالجهاز.</details>
5. ما الأمر الذي يطبق Router ID جديداً بعد تغييره؟
   <details><summary>الإجابة</summary>`clear ip ospf process` ثم تأكيد `yes`، أو إعادة تحميل الـ Router.</details>

#### اللابات وبنك الأسئلة

- [Lab 10-01: OSPFv2 في Area واحدة](../../../ccna/10-ospf/labs/ccna-lab-10-01-single-area-ospfv2/README.md) — المستوى الأساسي.
- [Lab 10-02: نوع الشبكة نقطة إلى نقطة وOSPFv3](../../../ccna/10-ospf/labs/ccna-lab-10-02-ospf-p2p-and-ospfv3/README.md) — المستوى المتوسط.
- [Lab 10-04: قواعد اختيار Router ID وتكراره](../../../ccna/10-ospf/labs/ccna-lab-10-04-ospf-router-id-conflicts/README.md) — المستوى المتقدم.
- [بنك أسئلة الموضوع 3.4.d](../../../questions/ccna-200-301-v1.1/3.4.d.yaml) — 20 سؤالاً، ويمكن حلها في [محاكي الامتحانات](../../../exam/index.html) من «اختبار موضوع».
- [وحدة CCNA 10: OSPF](../../../ccna/10-ospf/README.md) للشرح الكامل بالإنجليزية.

<a id="topic-3.5"></a>
### 3.5 — الغرض من بروتوكولات التكرار في البوابة الأولى ووظائفها ومفاهيمها (Describe the purpose, functions, and concepts of first hop redundancy protocols)

#### الشرح

**الغرض:** كل جهاز مستخدم في شبكة IPv4 يُضبط عليه عنوان **Default gateway** واحد، يدوياً أو عبر DHCP. هذا الـ Gateway هو «الـ First Hop» لكل حركة تخرج من الـ LAN. إذا وضعنا جهازي Router للتكرار، فإن الأجهزة لا تزال تعرف عنوان Gateway واحداً فقط، فإذا سقط الـ Router صاحب هذا العنوان انقطعت الشبكة عن العالم، رغم وجود Router ثانٍ سليم على الشبكة نفسها. تغيير الـ Gateway على مئات الأجهزة يدوياً غير عملي، وانتظار تجديد DHCP بطيء جداً.

**بروتوكولات First Hop Redundancy ‏(FHRP)** تحل هذه المشكلة بفكرة واحدة: مجموعة من الـ Routers تتشارك **عنوان IP افتراضياً (Virtual IP, VIP)** و**عنوان MAC افتراضياً (Virtual MAC)**. الأجهزة تستخدم العنوان الافتراضي عنواناً للـ Gateway، وRouter واحد في المجموعة يرد على طلبات ARP لهذا العنوان ويمرر الحركة. إذا سقط، يتولى Router آخر العنوانين نفسيهما خلال ثوانٍ، والأجهزة لا تلاحظ شيئاً لأن عنوان الـ Gateway لديها وعنوان MAC الخاص به لم يتغيرا.

**الوظائف المشتركة:**

- **العنوان الافتراضي:** IP وMAC لا ينتميان إلى Router بعينه، بل إلى المجموعة.
- **الانتخاب بالأولوية (Priority):** الـ Router صاحب أعلى أولوية يصبح النشط. والأولوية الافتراضية **100** في البروتوكولات الثلاثة، وعند التعادل يفوز أعلى عنوان IP على الـ Interface.
- **رسائل Hello:** تُرسل دورياً إلى عنوان متعدد (Multicast): في HSRP يرسلها الـ Router Active والـ Router Standby، وفي VRRP يرسل الإعلانات الـ Router Master وحده. إذا انقطعت رسائل الـ Active Router طوال **مؤقت الانتظار (Hold time)** في HSRP (أو **Master Down interval** في VRRP)، يتولى الاحتياطي الدور.
- **الاستباق (Preemption):** هل يستعيد الـ Router صاحب الأولوية الأعلى الدور عندما يعود بعد عطل؟ هذا يُضبط، ويختلف افتراضياً بين البروتوكولات.
- **التتبع (Object tracking):** خفض أولوية الـ Router تلقائياً إذا سقط الـ Link الخاص به نحو الخارج، حتى يتولى Router آخر له مخرج سليم.
- **الـ Gratuitous ARP:** عند تغير الـ Active Router يرسل الـ Router الجديد رسالة Gratuitous ARP بالعنوان الافتراضي، فتحدّث الـ Switches جداول MAC الخاصة بها وتوجّه الـ Frames إلى الـ Port الجديد.

**البروتوكولات الثلاثة:**

- **HSRP (Hot Standby Router Protocol):** بروتوكول خاص بـ Cisco. Router **نشط (Active)** وآخر **احتياطي (Standby)**، والباقي في حالة استماع. الإصدار 1 يدعم المجموعات 0–255 والعنوان الافتراضي `0000.0c07.acXX` (حيث XX رقم المجموعة بالست عشري)، ويرسل إلى `224.0.0.2`. الإصدار 2 يدعم المجموعات 0–4095 وIPv6، والعنوان الافتراضي `0000.0c9f.fXXX`، ويرسل إلى `224.0.0.102`. الرسائل على UDP Port 1985، وHello كل 3 ثوانٍ وHold بعد 10 ثوانٍ. **الاستباق معطل افتراضياً.** وتمر HSRP Interface بالحالات Initial ثم Learn ثم Listen ثم Speak ثم Standby أو Active.
- **VRRP (Virtual Router Redundancy Protocol):** معيار مفتوح من IETF (الإصدار 3 في RFC 5798 يدعم IPv4 وIPv6). Router **رئيسي (Master)** وآخرون **احتياطيون (Backup)**. العنوان الافتراضي `0000.5e00.01XX`، والرسائل إلى `224.0.0.18` برقم بروتوكول IP 112، والإعلان كل ثانية افتراضياً. **الاستباق مفعّل افتراضياً.** ويسمح VRRP بأن يكون العنوان الافتراضي هو العنوان الحقيقي لأحد الـ Routers، ويُسمى عندها **المالك (Owner)** وأولويته 255.
- **GLBP (Gateway Load Balancing Protocol):** خاص بـ Cisco، ويضيف **الـ Load Balancing** داخل مجموعة واحدة. Router واحد هو **AVG (Active Virtual Gateway)** يرد على طلبات ARP للعنوان الافتراضي الواحد بعناوين MAC افتراضية مختلفة، كل منها يخص **AVF (Active Virtual Forwarder)**، حتى أربعة. فتتوزع الأجهزة على الـ Routers وكلها تستخدم الـ Gateway نفسه. العنوان الافتراضي `0007.b400.XXYY`، والرسائل إلى `224.0.0.102` على UDP 3222.

مع HSRP وVRRP يمكن الحصول على Load Balancing بطريقة أخرى: مجموعتان أو أكثر، لكل VLAN أو لكل نصف من الأجهزة Gateway مختلف، وكل Router نشط في مجموعة واحتياطي في الأخرى.

#### مثال عملي

يخدم R1 وR2 الشبكة `192.168.10.0/24` على الـ Interface `GigabitEthernet0/2` في كل منهما، والـ Link من R1 نحو الإنترنت على `GigabitEthernet0/3` (في هذا المثال صار عنوان `.1` هو العنوان الافتراضي، لا عنوان الـ Interface في R1). والعنوانان الحقيقيان للـ Interfaces هما `192.168.10.2` و`192.168.10.3`، والـ Default Gateway للمستخدمين `192.168.10.1`. نريد R1 نشطاً، ويستعيد الدور عند عودته، ويتخلى عنه إذا سقط الـ Link الخاص به نحو الإنترنت:

```text
R1(config)# track 1 interface GigabitEthernet0/3 line-protocol
R1(config)# interface GigabitEthernet0/2
R1(config-if)# ip address 192.168.10.2 255.255.255.0
R1(config-if)# standby version 2
R1(config-if)# standby 10 ip 192.168.10.1
R1(config-if)# standby 10 priority 110
R1(config-if)# standby 10 preempt
R1(config-if)# standby 10 track 1 decrement 20

R2(config)# interface GigabitEthernet0/2
R2(config-if)# ip address 192.168.10.3 255.255.255.0
R2(config-if)# standby version 2
R2(config-if)# standby 10 ip 192.168.10.1
```

التحقق (مخرجات تمثيلية):

```text
R1# show standby brief
                     P indicates configured to preempt.
                     |
Interface   Grp  Pri P State   Active          Standby         Virtual IP
Gi0/2       10   110 P Active  local           192.168.10.3    192.168.10.1

R1# show standby GigabitEthernet0/2
GigabitEthernet0/2 - Group 10 (version 2)
  State is Active
  Virtual IP address is 192.168.10.1
  Active virtual MAC address is 0000.0c9f.f00a (MAC In Use)
  Hello time 3 sec, hold time 10 sec
  Preemption enabled
  Active router is local
  Standby router is 192.168.10.3, priority 100
  Priority 110 (configured 110)
    Track object 1 state Up decrement 20
```

العنوان الافتراضي `0000.0c9f.f00a`: الإصدار 2 والمجموعة 10، و10 بالست عشري تساوي `a`. إذا سقط الـ Link من R1 نحو الإنترنت، تنخفض أولويته إلى 110 − 20 = 90، وهي أقل من 100 عند R2. ولأن R2 لم يُضبط عليه `preempt`، فلن يأخذ الدور بسبب الأولوية وحدها؛ يجب إضافة `standby 10 preempt` على R2 أيضاً حتى ينجح التحويل عند سقوط الـ Link الخارجي فقط.

**مقارنة البروتوكولات الثلاثة:**

| الخاصية | HSRP | VRRP | GLBP |
|---|---|---|---|
| المعيار | خاص بـ Cisco | مفتوح (IETF) | خاص بـ Cisco |
| أدوار الـ Routers | Active / Standby | Master / Backup | AVG / AVF |
| الـ Load Balancing في المجموعة نفسها | لا (مجموعات متعددة) | لا (مجموعات متعددة) | نعم |
| الأولوية الافتراضية | 100 | 100 | 100 |
| الاستباق افتراضياً | معطل | مفعّل | معطل لـ AVG |
| الـ Virtual MAC | v1 `0000.0c07.acXX`، v2 `0000.0c9f.fXXX` | `0000.5e00.01XX` | `0007.b400.XXYY` |
| عنوان الرسائل | v1 `224.0.0.2`، v2 `224.0.0.102` | `224.0.0.18` | `224.0.0.102` |
| النقل | UDP 1985 | بروتوكول IP 112 | UDP 3222 |

```mermaid
flowchart TB
    PC["الأجهزة: البوابة 192.168.10.1"] --> SW["سويتش الوصول"]
    SW --> R1["R1 — Active<br/>192.168.10.2، أولوية 110"]
    SW --> R2["R2 — Standby<br/>192.168.10.3، أولوية 100"]
    R1 -. "Hello كل 3 ثوانٍ" .- R2
    R1 --> WAN["الإنترنت"]
    R2 --> WAN
```

#### الأخطاء الشائعة

- **ضبط الـ Default Gateway على الأجهزة بعنوان أحد الـ Routers الحقيقي** بدل العنوان الافتراضي، فيضيع التكرار.
- **رقم مجموعة مختلف أو إصدار HSRP مختلف** على كلا الـ Routers، فيصبح كلاهما Active.
- **نسيان `preempt`** وتوقع أن يستعيد الـ Router صاحب الأولوية الأعلى دوره بعد عودته في HSRP.
- **تتبع دون استباق على الـ Router الآخر**؛ خفض الأولوية لا يكفي وحده لنقل الدور.
- **الظن أن FHRP يحمي من سقوط الـ Link الخارجي** دون تتبع؛ هو يكتشف سقوط الـ Router نفسه أو الـ Interface الخاصة به على الـ LAN فقط.
- **الخلط بين أسماء الأدوار:** Active/Standby في HSRP، وMaster/Backup في VRRP، وAVG/AVF في GLBP.

#### استكشاف الأعطال

1. `show standby brief` على كلا الـ Routers: يجب أن يكون واحد Active والآخر Standby، والعنوان الافتراضي متطابقاً. إذا ظهر الاثنان Active، فالرسائل لا تصل بينهما (VLAN خاطئة، أو ACL، أو رقم مجموعة أو إصدار مختلف).
2. في VRRP: `show vrrp brief`، وفي GLBP: `show glbp brief`.
3. على جهاز مستخدم تحقق من الـ Gateway (`ipconfig` أو `ip route`) ومن أن ARP للـ Gateway يعطي العنوان الافتراضي، مثل `0000.0c9f.f00a`.
4. إذا لم يحدث التحويل المتوقع، فراجع الأولويات الحالية وحالة الاستباق والتتبع في `show standby`.
5. لاختبار التحويل: شغّل `ping -t` من جهاز إلى خارج الشبكة وأسقط الـ Interface في الـ Active Router، ثم عدّ الرسائل الضائعة؛ مع القيم الافتراضية للـ Timers يجب أن يكون التحويل خلال نحو 10 ثوانٍ.

#### نقاط مهمة للامتحان

- الغرض: Default Gateway واحد (IP وMAC افتراضيان) يتشاركه عدة Routers حتى لا تنقطع الأجهزة عند سقوط الـ Gateway الخاص بها.
- HSRP وGLBP خاصان بـ Cisco، وVRRP معيار مفتوح.
- GLBP وحده يوزع الحمل داخل المجموعة نفسها (AVG وحتى أربعة AVF).
- الأولوية الافتراضية 100 والأعلى يفوز، ثم أعلى عنوان IP؛ الاستباق معطل افتراضياً في HSRP ومفعّل في VRRP.
- عناوين MAC: HSRPv1 `0000.0c07.acXX`، HSRPv2 `0000.0c9f.fXXX`، VRRP `0000.5e00.01XX`، GLBP `0007.b400.XXYY`.
- القيم الافتراضية للـ Timers في HSRP: Hello 3 ثوانٍ وHold 10 ثوانٍ؛ وVRRP يعلن كل ثانية.

#### أسئلة مراجعة

1. ما المشكلة التي تحلها بروتوكولات FHRP؟
   <details><summary>الإجابة</summary>أن الأجهزة تعرف Default Gateway واحداً؛ FHRP يجعل عدة Routers تتشارك عنواناً افتراضياً واحداً فتستمر الأجهزة في العمل إذا سقط أحدها دون تعديل إعداداتها.</details>
2. ما الـ Virtual MAC لمجموعة HSRP رقم 25 في الإصدار 1؟
   <details><summary>الإجابة</summary>25 بالست عشري `19`، فالعنوان `0000.0c07.ac19`.</details>
3. أي بروتوكول FHRP تختاره لشبكة فيها Routers من عدة مصنعين؟ ولماذا؟
   <details><summary>الإجابة</summary>VRRP، لأنه معيار مفتوح، بينما HSRP وGLBP خاصان بـ Cisco.</details>
4. عاد R1 صاحب الأولوية 110 بعد عطل، لكن R2 صاحب الأولوية 100 بقي Active في HSRP. لماذا؟
   <details><summary>الإجابة</summary>لأن الاستباق معطل افتراضياً في HSRP؛ يلزم `standby <group> preempt` على R1.</details>
5. كيف يوزع GLBP الحمل مع أن كل الأجهزة تستخدم الـ Gateway نفسه؟
   <details><summary>الإجابة</summary>يرد AVG على طلبات ARP للعنوان الافتراضي بعناوين MAC افتراضية مختلفة بالتناوب، كل منها يخص AVF مختلفاً، فتُرسل مجموعات من الأجهزة الـ Frames الخاصة بها إلى Routers مختلفة.</details>
6. لماذا يرسل الـ Router الجديد Gratuitous ARP بعد أن يتولى دور Active؟
   <details><summary>الإجابة</summary>لتحدّث الـ Switches جداول MAC فتوجّه الـ Frames الموجهة إلى الـ Virtual MAC نحو الـ Port المتصل بالـ Router الجديد.</details>

#### اللابات وبنك الأسئلة

- [Lab 18-01: HSRP بين Gateway نشط واحتياطي](../../../ccna/18-first-hop-redundancy/labs/ccna-lab-18-01-hsrp-active-standby/README.md) — المستوى الأساسي.
- [Lab 18-02: الـ Load Balancing في HSRP مع التتبع](../../../ccna/18-first-hop-redundancy/labs/ccna-lab-18-02-hsrp-load-sharing-tracking/README.md) — المستوى المتوسط.
- [Lab 18-03: VRRPv3 واستكشاف أعطال FHRP](../../../ccna/18-first-hop-redundancy/labs/ccna-lab-18-03-vrrpv3-fhrp-troubleshooting/README.md) — المستوى المتقدم.
- [بنك أسئلة الموضوع 3.5](../../../questions/ccna-200-301-v1.1/3.5.yaml) — 22 سؤالاً، ويمكن حلها في [محاكي الامتحانات](../../../exam/index.html) من «اختبار موضوع».
- [وحدة CCNA 18: بروتوكولات التكرار في الـ Gateway الأولى](../../../ccna/18-first-hop-redundancy/README.md) للشرح الكامل بالإنجليزية.
