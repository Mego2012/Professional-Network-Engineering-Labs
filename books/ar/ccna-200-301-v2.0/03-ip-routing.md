## الفصل 3 — توجيه IP (IP Routing)

يغطي هذا الفصل المجال الرسمي 3.0 بوزن 20% من الامتحان، وهو مجال عملي بالكامل: أن تقرأ الـ Routing Table فتعرف الـ Next Hop لأي Packet، وأن تستكشف أعطال الـ Static Routes في IPv4 وIPv6 بأنواعها الأربعة (الافتراضي، ومسار الشبكة، والـ Host Route، والـ Floating Static Route)، وأن تضبط OSPFv2 لـ IPv4 وOSPFv3 لـ IPv6 في Area واحدة، وأن تفسر الحالة التشغيلية لبروتوكولي HSRP وVRRP. لاحظ أفعال المخطط: «فسّر» (Interpret) و«استكشف الأعطال» (Troubleshoot) و«اضبط» (Configure). أي إن الامتحان لا يكتفي بتعريف المفهوم، بل يعرض عليك مخرجات أوامر حقيقية ويسألك عما يحدث ولماذا. والجديد مقارنة بالإصدار 1.1 هو دخول OSPFv3 صراحة، وتحول موضوع FHRP من «وصف المفهوم» إلى «تفسير الحالة التشغيلية» من مخرجات `show standby` و`show vrrp`، مع خروج GLBP من النص الرسمي.

نعتمد في أغلب أقسام الفصل مخططاً واحداً احفظه: الـ Router R1 هو الـ Router في الموقع الرئيسي، وهو متصل بالـ Router R2 عبر الـ Link `10.1.12.0/30` (و`2001:db8:12::/64`) على الـ Interface `GigabitEthernet0/0`، وبالـ Router R3 عبر `10.1.13.0/30` على `GigabitEthernet0/1`، وبشبكة المستخدمين `192.168.10.0/24` (و`2001:db8:10::/64`) على `GigabitEthernet0/2`، وبمزود الإنترنت عبر `203.0.113.0/30` (و`2001:db8:ffff:1::/64`) على `GigabitEthernet0/3`، حيث عنوان المزود `.1` وعنوان R1 `.2`. ولكل Router عنوان Loopback0 بالشكل `10.0.0.n/32`. وكل المخرجات في هذا الفصل مخرجات تمثيلية مكتوبة بصيغة IOS/IOS XE ما لم يُذكر غير ذلك.

<a id="topic-3.1"></a>
### 3.1 — تفسير جدول التوجيه لتحديد القفزة التالية للحزمة (Interpret a routing table to identify the next hop for a packet (routing protocol, prefix/mask, administrative distance, metric, and default route))

#### الشرح

**الـ Routing Table (أو RIB)** هو قائمة الشبكات التي يعرفها الـ Router، ولكل شبكة منها طريقة الوصول إليها. عندما تصل Packet، يقرأ الـ Router **عنوان الوجهة (Destination IP)** فقط، ويبحث في الجدول عن أفضل سطر يطابقه، ثم يرسلها إلى **الـ Next Hop** عبر **الـ Exit Interface** المذكورة في ذلك السطر. والمطلوب في هذا الموضوع أن تقرأ كل عنصر في السطر وتفهم دوره في القرار. يذكر النص الرسمي خمسة عناصر:

**1. الـ Routing protocol — الرمز في أول السطر.** يدل على مصدر المسار: `C` شبكة متصلة مباشرة (Connected)، و`L` عنوان الـ Interface نفسه (Local) بـ Mask `/32` في IPv4 أو `/128` في IPv6، و`S` Static Route، و`O` مسار OSPF داخل الـ Area، و`O IA` مسار OSPF بين الـ Areas، و`O E2` مسار خارجي أُدخل إلى OSPF، و`D` لـ EIGRP، و`R` لـ RIP، و`B` لـ BGP. والنجمة `*` بعد الرمز، كما في `S*`، تعني أن هذا السطر **مرشح ليكون الـ Default Route**.

**2. الـ Prefix والـ Mask (Prefix/Mask).** مثل `10.20.30.0/24`. الـ Prefix يحدد نطاق العناوين الذي يغطيه السطر، والـ Mask يحدد عدد البتات التي يجب أن تتطابق. وكلما طال الـ Mask كان السطر **أدق**. وهنا القاعدة الأولى والأهم في القرار: **أطول تطابق للـ Prefix (Longest prefix match)**. إذا طابقت الوجهة عدة سطور، يُختار السطر صاحب الـ Mask الأطول، مهما كان مصدره ومهما كانت مسافته الإدارية أو مقياسه. فالمسار `/32` يغلب `/24`، و`/24` يغلب `/16`، وكلها تغلب `/0`.

**3. الـ Administrative Distance (AD).** هي الرقم الأول بين القوسين المربعين في `[110/12]`، وتعبر عن **مدى ثقة الـ Router بمصدر المسار**. لا تُستخدم إلا للمفاضلة بين مصادر مختلفة تعلن **الـ Prefix نفسه بالـ Mask نفسه**. الأقل أفضل. القيم الافتراضية في IOS:

| المصدر | الـ Administrative Distance |
|---|---|
| شبكة متصلة مباشرة (Connected) | 0 |
| Static Route (Static) | 1 |
| eBGP | 20 |
| EIGRP داخلي | 90 |
| OSPF | 110 |
| IS-IS | 115 |
| RIP | 120 |
| EIGRP خارجي | 170 |
| iBGP | 200 |
| مصدر غير موثوق (Unknown) | 255 ولا يُثبت في الجدول |

**4. الـ Metric.** الرقم الثاني بين القوسين. يقارن به **البروتوكول نفسه** بين طرقه المختلفة إلى الـ Prefix نفسه، ولكل بروتوكول مقياسه: OSPF يستخدم **الـ Cost** المحسوب من الـ Bandwidth، وRIP يستخدم عدد الـ Hops، وEIGRP يستخدم Metric مركباً. والـ Static Route والمتصل مقياسهما 0. إذا تساوى الـ Metric لطريقين من البروتوكول نفسه، يثبت الـ Router الاثنين ويوزع الحمل بينهما (**ECMP**)، وOSPF في IOS يثبت حتى أربعة طرق متساوية افتراضياً.

**5. الـ Default route.** الـ Prefix `0.0.0.0/0` في IPv4 و`::/0` في IPv6. قناعه صفر، فهو يطابق كل عنوان لكن بأقصر تطابق ممكن، أي إنه **الملجأ الأخير** حين لا يطابق الوجهة أي سطر أدق. ويظهر في رأس الجدول السطر `Gateway of last resort is ...` إن وُجد Default Route، وإلا ظهر `Gateway of last resort is not set`، وعندها تُسقط كل Packet لا يطابقها سطر.

**ترتيب القرار إذن ثلاث مراحل:** أولاً أطول تطابق للـ Prefix، ثم الـ Administrative Distance بين المصادر لنفس الـ Prefix والـ Mask، ثم الـ Metric داخل البروتوكول الواحد. لاحظ أن المرحلتين الثانية والثالثة تحدثان في الحقيقة **عند بناء الجدول**: الـ Router لا يثبت إلا الفائز لكل Prefix، أما أطول تطابق فيحدث **عند تمرير كل Packet**.

```mermaid
flowchart TD
    A["حزمة إلى عنوان الوجهة"] --> B{"هل يطابقها أي سطر في الجدول؟"}
    B -- "لا ولا يوجد مسار افتراضي" --> X["إسقاط الحزمة وإرسال ICMP Unreachable"]
    B -- "نعم" --> C["اختر السطر ذا القناع الأطول"]
    C --> D{"السطر متصل مباشرة؟"}
    D -- "نعم" --> E["ARP/ND للوجهة نفسها على الواجهة"]
    D -- "لا" --> F["القفزة التالية في السطر، وبحث تكراري عن واجهتها"]
    F --> G["ARP/ND لعنوان القفزة التالية ثم الإرسال"]
```

**قراءة الـ Next Hop:** في السطر `O 10.20.30.0/24 [110/12] via 10.1.13.2, 00:05:10, GigabitEthernet0/1` الـ Next Hop هو `10.1.13.2` والـ Exit Interface هي `GigabitEthernet0/1`، والزمن `00:05:10` هو عمر المسار منذ تعلمه. وفي السطر المتصل `C ... is directly connected` لا يوجد Next Hop، فالـ Router يرسل الـ Packet إلى الجهاز الوجهة نفسه بعد أن يحل عنوانه بـ ARP. أما الـ Static Route المكتوب بعنوان الـ Next Hop فقط، مثل `S ... via 10.1.12.2`، فلا تظهر فيه الـ Interface، ويحتاج الـ Router **بحثاً تكرارياً (Recursive lookup)** في الجدول ليعرف أن `10.1.12.2` يقع على الشبكة المتصلة بـ `GigabitEthernet0/0`. وفي جدول IPv6 يكون الـ Next Hop لمسارات OSPFv3 عادةً **عنوان Link-local** للـ Neighbor مثل `FE80::2` مع اسم الـ Interface، لأن الـ Routers تتبادل رسائلها بهذه العناوين.

#### مثال عملي

جدول R1 (مخرجات تمثيلية، حُذفت أسطر الرموز الطويلة، وحُذف سطر Loopback0 الخاص بـ R1 للتبسيط):

```text
R1# show ip route
Codes: L - local, C - connected, S - static, R - RIP, M - mobile, B - BGP
       D - EIGRP, EX - EIGRP external, O - OSPF, IA - OSPF inter area
       E1 - OSPF external type 1, E2 - OSPF external type 2
       * - candidate default
Gateway of last resort is 203.0.113.1 to network 0.0.0.0

S*    0.0.0.0/0 [1/0] via 203.0.113.1
      10.0.0.0/8 is variably subnetted, 9 subnets, 4 masks
O        10.0.0.2/32 [110/2] via 10.1.12.2, 00:12:31, GigabitEthernet0/0
O        10.0.0.3/32 [110/2] via 10.1.13.2, 00:12:31, GigabitEthernet0/1
C        10.1.12.0/30 is directly connected, GigabitEthernet0/0
L        10.1.12.1/32 is directly connected, GigabitEthernet0/0
C        10.1.13.0/30 is directly connected, GigabitEthernet0/1
L        10.1.13.1/32 is directly connected, GigabitEthernet0/1
O        10.20.0.0/16 [110/3] via 10.1.12.2, 00:05:10, GigabitEthernet0/0
O        10.20.30.0/24 [110/12] via 10.1.13.2, 00:05:10, GigabitEthernet0/1
S        10.20.30.40/32 [1/0] via 10.1.12.2
      192.168.10.0/24 is variably subnetted, 2 subnets, 2 masks
C        192.168.10.0/24 is directly connected, GigabitEthernet0/2
L        192.168.10.2/32 is directly connected, GigabitEthernet0/2
      203.0.113.0/24 is variably subnetted, 2 subnets, 2 masks
C        203.0.113.0/30 is directly connected, GigabitEthernet0/3
L        203.0.113.2/32 is directly connected, GigabitEthernet0/3
```

نحدد الـ Next Hop لخمس وجهات:

| الوجهة | السطور المطابقة | الفائز ولماذا | الـ Next Hop / الـ Interface |
|---|---|---|---|
| `10.20.30.40` | `/0` و`/16` و`/24` و`/32` | `/32` الثابت، أطول تطابق | `10.1.12.2` عبر Gi0/0 (بحث تكراري) |
| `10.20.30.99` | `/0` و`/16` و`/24` | `/24` من OSPF رغم أن مقياسه 12 أكبر من 3 | `10.1.13.2` عبر Gi0/1 |
| `10.20.99.1` | `/0` و`/16` | `/16` من OSPF | `10.1.12.2` عبر Gi0/0 |
| `10.99.1.1` | `/0` فقط | الـ Default Route | `203.0.113.1` عبر Gi0/3 |
| `192.168.10.50` | `/0` و`/24` المتصل | `/24` المتصل | الجهاز نفسه عبر Gi0/2 بعد ARP |

لاحظ الدرس في السطر الثاني: الـ Metric 12 لا يُقارن بالـ Metric 3، لأن كلاً منهما يخص Prefix مختلفاً. والسطر الأخير يوضح أن الوجهة الموجودة على شبكة متصلة لا تحتاج إلى Next Hop. ويمكنك سؤال الـ Router مباشرة عن وجهة واحدة:

```text
R1# show ip route 10.20.30.99
Routing entry for 10.20.30.0/24
  Known via "ospf 1", distance 110, metric 12, type intra area
  Last update from 10.1.13.2 on GigabitEthernet0/1, 00:05:10 ago
  Routing Descriptor Blocks:
  * 10.1.13.2, from 10.0.0.3, 00:05:10 ago, via GigabitEthernet0/1
      Route metric is 12, traffic share count is 1
```

والقراءة نفسها في جداول IPv6، مع اختلاف الشكل: كل سطر على سطرين، والقوسان يظهران حتى للمتصل:

```text
R1# show ipv6 route
S   ::/0 [1/0]
     via 2001:DB8:FFFF:1::1
O   2001:DB8:20::/48 [110/2]
     via FE80::2, GigabitEthernet0/0
C   2001:DB8:10::/64 [0/0]
     via GigabitEthernet0/2, directly connected
L   2001:DB8:10::2/128 [0/0]
     via GigabitEthernet0/2, receive
```

#### الأخطاء الشائعة

- **اختيار السطر صاحب أقل AD أو أقل Metric قبل تطبيق أطول تطابق.** الـ Mask الأطول يفوز أولاً دائماً.
- **مقارنة الـ Metrics بين بروتوكولين مختلفين**، مثل الـ Cost في OSPF وعدد الـ Hops في RIP؛ المقارنة بين المصادر بالـ AD فقط.
- **قراءة عنوان `L` على أنه شبكة.** السطر `L` هو عنوان الـ Interface نفسها، وحزمه موجهة إلى الـ Router لا تُمرر.
- **الظن أن الـ Packet تُرسل إلى الوجهة نفسها دائماً.** إذا لم تكن الوجهة متصلة مباشرة، فالـ Frame يحمل عنوان MAC للـ Next Hop، بينما يبقى الـ Destination IP كما هو.
- **نسيان أن غياب الـ Default Route يعني الإسقاط**؛ عندها يظهر `Gateway of last resort is not set`.

#### استكشاف الأعطال

1. ابدأ بـ `show ip route <الوجهة>` أو `show ipv6 route <الوجهة>`: يعطيك السطر الفائز مباشرة، ومصدره ومسافته ومقياسه وقفزته التالية. وإن ردّ بـ `% Network not in table` أو `% Subnet not in table` فلا يطابقها إلا الـ Default Route إن وُجد (هذا الأمر لا يعرض الـ Default Route بديلاً).
2. إذا كان المسار المتوقع غائباً، فابحث عن سبب غيابه: هل خسر بالـ AD أمام مصدر آخر للـ Prefix نفسه؟ استخدم `show ip route <البادئة> <القناع> longer-prefixes` لترى كل السطور الأدق داخل نطاق ما.
3. تحقق من أن الـ Next Hop نفسه قابل للوصول (`ping`)، وأن سجل ARP الخاص به مكتمل (`show ip arp`).
4. استخدم `traceroute` لترى الـ Hops الفعلية، وقارنها بما توقعته من الجدول؛ الاختلاف يعني أن Router لاحقاً يتخذ قراراً مختلفاً.
5. الأمر `show ip cef <الوجهة>` يعرض ما في **الـ Forwarding Table (FIB)** فعلاً، وهو ما يُستخدم لتمرير الـ Packets.

#### نقاط مهمة للامتحان

- ترتيب القرار: أطول تطابق للـ Prefix، ثم أقل AD بين المصادر لنفس الـ Prefix والـ Mask، ثم أقل Metric داخل البروتوكول.
- في `[110/12]` الرقم الأول الـ Administrative Distance والثاني الـ Metric.
- قيم الـ AD الافتراضية: متصل 0، ثابت 1، eBGP 20، EIGRP 90، OSPF 110، RIP 120، iBGP 200.
- الرمز `S*` يعني Default Route ثابتاً، والسطر `Gateway of last resort` يعرض قفزته التالية.
- الرمز `L` عنوان الـ Interface بـ Mask `/32` أو `/128`، و`C` الشبكة المتصلة.
- في IPv6 يكون الـ Next Hop لمسارات البروتوكولات غالباً عنوان Link-local مع الـ Interface.

#### أسئلة مراجعة

1. في الجدول أعلاه، ما الـ Next Hop لـ Packet إلى `10.20.30.41`؟
   <details><summary>الإجابة</summary>`10.1.13.2` عبر Gi0/1. المسار `/32` يخص `10.20.30.40` فقط، فأطول تطابق للعنوان `.41` هو `10.20.30.0/24` من OSPF.</details>
2. تعلّم أحد الـ Routers الشبكة `172.16.5.0/24` من OSPF بالـ Metric 20 ومن RIP بالـ Metric 2. أيهما يُثبت في الجدول؟
   <details><summary>الإجابة</summary>مسار OSPF، لأن الـ Prefix والـ Mask متطابقان فتُستخدم الـ Administrative Distance: 110 أقل من 120. المقياسان لا يُقارنان لأنهما من بروتوكولين مختلفين.</details>
3. يحتوي الجدول `0.0.0.0/0` و`172.16.0.0/12`. إلى أين تُرسل Packet إلى `172.32.1.1`؟
   <details><summary>الإجابة</summary>إلى الـ Default Route. النطاق `172.16.0.0/12` يمتد من `172.16.0.0` إلى `172.31.255.255`، فلا يشمل `172.32.1.1`.</details>
4. ظهر في رأس الجدول `Gateway of last resort is not set`. ماذا يحدث لـ Packet إلى `198.51.100.7` إذا لم يطابقها أي سطر؟
   <details><summary>الإجابة</summary>يُسقطها الـ Router ويرسل إلى المصدر رسالة ICMP بأن الوجهة غير قابلة للوصول.</details>
5. لماذا لا تظهر الـ Interface في السطر `S 10.20.30.40/32 [1/0] via 10.1.12.2`؟ وكيف يعرفها الـ Router؟
   <details><summary>الإجابة</summary>لأن الـ Static Route كُتب بعنوان الـ Next Hop فقط. يعرف الـ Router الـ Interface ببحث تكراري: `10.1.12.2` يطابق الشبكة المتصلة `10.1.12.0/30` على Gi0/0.</details>
6. في جدول IPv6، ما معنى `via FE80::2, GigabitEthernet0/0`؟ ولماذا تُذكر الـ Interface؟
   <details><summary>الإجابة</summary>الـ Next Hop هو عنوان Link-local للـ Neighbor. ولأن عناوين Link-local تتكرر على كل Link ولا تُوجه، يجب ذكر الـ Interface لتحديد الـ Link المقصود.</details>

#### اللابات وبنك الأسئلة

- [Lab 09-01: الـ Static Routes والافتراضية والـ Host والعائمة](../../../ccna/09-static-routing/labs/ccna-lab-09-01-static-floating-routes/README.md) — المستوى الأساسي.
- [Lab 10-01: OSPFv2 في Area واحدة](../../../ccna/10-ospf/labs/ccna-lab-10-01-single-area-ospfv2/README.md) — المستوى الأساسي.
- [Lab 05-01: تصميم خطة عناوين VLSM](../../../ccna/05-subnetting-and-vlsm/labs/ccna-lab-05-01-vlsm-design/README.md) — المستوى الأساسي.
- [Lab 21-01: أساسيات RIPv2](../../../ccna/21-rip-ripv2-ripng/labs/ccna-lab-21-01-ripv2-basics/README.md) — المستوى الأساسي.
- [Lab 22-01: IS-IS في Area واحدة](../../../ccna/22-is-is/labs/ccna-lab-22-01-single-area-isis/README.md) — المستوى الأساسي.
- [Lab 09-02: توجيه ثابت متعدد المواقع بمسارات تجميع](../../../ccna/09-static-routing/labs/ccna-lab-09-02-multisite-summary-routes/README.md) — المستوى المتوسط.
- [Lab 10-02: نقطة إلى نقطة وOSPFv3](../../../ccna/10-ospf/labs/ccna-lab-10-02-ospf-p2p-and-ospfv3/README.md) — المستوى المتوسط.
- [Lab 05-02: تجميع المسارات](../../../ccna/05-subnetting-and-vlsm/labs/ccna-lab-05-02-route-summarization/README.md) — المستوى المتوسط.
- [Lab 07-02: التوجيه بين الشبكات على Switch متعدد الطبقات](../../../ccna/07-inter-vlan-routing/labs/ccna-lab-07-02-multilayer-switch-svi/README.md) — المستوى المتوسط.
- [Lab 16-03: أدوات الاستكشاف وIP SLA](../../../ccna/16-network-troubleshooting/labs/ccna-lab-16-03-tools-sla-ticketing/README.md) — المستوى المتوسط.
- [Lab 21-02: مصادقة RIPv2 والـ Default Route وRIPng](../../../ccna/21-rip-ripv2-ripng/labs/ccna-lab-21-02-ripv2-auth-default-ripng/README.md) — المستوى المتوسط.
- [Lab 22-02: IS-IS متعدد الـ Areas وIPv6](../../../ccna/22-is-is/labs/ccna-lab-22-02-multi-area-isis-ipv6/README.md) — المستوى المتوسط.
- [Lab 10-03: استكشاف أعطال OSPFv2](../../../ccna/10-ospf/labs/ccna-lab-10-03-ospf-troubleshooting/README.md) — المستوى المتقدم.
- [Lab 09-03: أعطال الـ Static Routes وفشل التحويل](../../../ccna/09-static-routing/labs/ccna-lab-09-03-static-failover-troubleshooting/README.md) — المستوى المتقدم.
- [Lab 05-03: إعادة الترقيم والشبكات المتداخلة](../../../ccna/05-subnetting-and-vlsm/labs/ccna-lab-05-03-readdressing-overlap/README.md) — المستوى المتقدم.
- [Lab 07-03: البحث عن أعطال التوجيه بين الشبكات](../../../ccna/07-inter-vlan-routing/labs/ccna-lab-07-03-inter-vlan-fault-hunt/README.md) — المستوى المتقدم.
- [Lab 21-03: استكشاف أعطال RIP](../../../ccna/21-rip-ripv2-ripng/labs/ccna-lab-21-03-rip-troubleshooting/README.md) — المستوى المتقدم.
- [Lab 22-03: استكشاف أعطال IS-IS](../../../ccna/22-is-is/labs/ccna-lab-22-03-isis-troubleshooting/README.md) — المستوى المتقدم.
- [بنك أسئلة الموضوع 3.1 في الإصدار 2.0](../../../questions/ccna-200-301-v2.0/3.1.yaml) (21 سؤالاً أصلياً، وتجده أيضاً في [محاكي الامتحان](../../../exam/index.html)). وللتدريب الإضافي استخدم بنوك الإصدار 1.1 المقابلة لهذا الموضوع: [رمز البروتوكول](../../../questions/ccna-200-301-v1.1/3.1.a.yaml) و[الـ Prefix](../../../questions/ccna-200-301-v1.1/3.1.b.yaml) و[الـ Administrative Distance](../../../questions/ccna-200-301-v1.1/3.1.e.yaml) و[الـ Metric](../../../questions/ccna-200-301-v1.1/3.1.f.yaml) و[الـ Gateway of last resort](../../../questions/ccna-200-301-v1.1/3.1.g.yaml) و[أطول تطابق](../../../questions/ccna-200-301-v1.1/3.2.a.yaml).
- أقسام مرتبطة في كتاب الإصدار 1.1: [رمز البروتوكول](../ccna-200-301-v1.1/03-ip-connectivity.md#topic-3.1.a) و[الـ Next Hop](../ccna-200-301-v1.1/03-ip-connectivity.md#topic-3.1.d) و[أطول تطابق للـ Prefix](../ccna-200-301-v1.1/03-ip-connectivity.md#topic-3.2.a) و[الـ Administrative Distance في القرار](../ccna-200-301-v1.1/03-ip-connectivity.md#topic-3.2.b).
- [وحدة CCNA 09: التوجيه الثابت](../../../ccna/09-static-routing/README.md) و[وحدة CCNA 10: OSPF](../../../ccna/10-ospf/README.md) للشرح الكامل بالإنجليزية.

<a id="topic-3.2.a"></a>
### 3.2.a — استكشاف أعطال المسار الافتراضي الثابت في IPv4 وIPv6 (Default route)

#### الشرح

يندرج هذا الموضوع تحت الهدف 3.2 «استكشاف أعطال التوجيه الثابت في IPv4 وIPv6» (Troubleshoot IPv4 and IPv6 static routing). أي إن المطلوب ليس كتابة الأمر فقط، بل معرفة لماذا لا يعمل الـ Default Route، ومن أين تبدأ البحث.

**الـ Static route** مسار يكتبه المهندس يدوياً، فلا يتغير ولا يتكيف مع الأعطال من تلقاء نفسه، ومسافته الإدارية 1 افتراضياً. و**الـ Default route** حالة خاصة منه، وجهته «كل شيء»: `0.0.0.0/0` في IPv4 و`::/0` في IPv6. يُستخدم حين يكون للـ Router **مخرج واحد** نحو بقية العالم، كالـ Router في الفرع الذي يتصل بالموقع الرئيسي فقط، أو الـ Router على الحافة المتصل بمزود الإنترنت. بدلاً من تعليم الـ Router آلاف الشبكات، نقول له: كل ما لا تعرفه أرسله إلى هنا.

**صيغة الأوامر:**

- IPv4: `ip route 0.0.0.0 0.0.0.0 <القفزة التالية | واجهة الخروج> [AD]`.
- IPv6: `ipv6 route ::/0 <القفزة التالية | واجهة الخروج> [AD]`، ويجب قبلها تفعيل توجيه IPv6 على الـ Router بالأمر `ipv6 unicast-routing`، وإلا فلن يمرر الـ Router أي IPv6 Packets أصلاً.

**ثلاث طرق لتحديد الوجهة التالية:**

1. **عنوان الـ Next Hop (Next-hop IP):** `ip route 0.0.0.0 0.0.0.0 203.0.113.1`. الأكثر شيوعاً. يحتاج الـ Router بحثاً تكرارياً ليجد الـ Interface. ولا يُثبت المسار في الجدول إلا إذا كان عنوان الـ Next Hop نفسه قابلاً للوصول عبر سطر آخر في الجدول.
2. **الـ Exit Interface فقط (Directly attached):** `ip route 0.0.0.0 0.0.0.0 GigabitEthernet0/3`. مناسب على الـ Links من نوع نقطة إلى نقطة. أما على Ethernet فيعامل الـ Router كل وجهة كأنها متصلة مباشرة، فيرسل ARP لكل عنوان وجهة في الإنترنت، ويعتمد على أن الـ Router المقابل يرد بـ **Proxy ARP**. إن كان Proxy ARP معطلاً عند المزود فشل المرور، وإن كان مفعلاً امتلأ جدول ARP. لذلك لا يُنصح به على Ethernet.
3. **محدد بالكامل (Fully specified):** `ip route 0.0.0.0 0.0.0.0 GigabitEthernet0/3 203.0.113.1`. يجمع الـ Interface والـ Next Hop. وفي IPv6 يصبح **إلزامياً** إذا كان الـ Next Hop عنوان Link-local: `ipv6 route ::/0 GigabitEthernet0/3 FE80::1`، لأن عنوان Link-local وحده لا يحدد الـ Link.

**كيف يظهر في الجدول:** السطر `S* 0.0.0.0/0 [1/0] via 203.0.113.1`، ورأس الجدول `Gateway of last resort is 203.0.113.1 to network 0.0.0.0`. وفي جدول IPv6 يظهر السطر `S ::/0 [1/0] via 2001:DB8:FFFF:1::1`، ولا يوجد سطر «Gateway of last resort» في جدول IPv6.

**الـ Default Route والـ Switch:** الـ Switch من الطبقة الثانية الذي لا يوجه (`no ip routing`) لا يستخدم `ip route`، بل يحتاج `ip default-gateway <عنوان>` ليصل إليه المدير من شبكات أخرى. أما الـ Switch متعدد الطبقات مع `ip routing` فيستخدم `ip route 0.0.0.0 0.0.0.0` مثل الـ Router، ويتجاهل `ip default-gateway`.

**نشر الـ Default Route:** في شبكة تعمل بـ OSPF يكتب الـ Router الموجود على الحافة الـ Default Route الثابت، ثم ينشره إلى بقية الـ Routers بالأمر `default-information originate` داخل `router ospf`، فيظهر عندها بالرمز `O*E2`. هذا ليس من صلب الموضوع، لكنه سبب شائع لسؤال «لماذا الـ Routers الداخلية لا تصل إلى الإنترنت؟».

**منهجية الاستكشاف:** الـ Default Route يعمل فقط إذا تحققت أربعة شروط: (1) موجود في الجدول، (2) قفزته التالية صحيحة وقابلة للوصول، (3) الـ Router يوجه أصلاً (`ip routing` و`ipv6 unicast-routing`)، (4) **طريق العودة** موجود؛ أي إن الطرف الآخر يعرف كيف يعيد الرد إلى شبكات المستخدمين، سواء بمسار عنده أو بترجمة NAT على R1.

```mermaid
flowchart TD
    A["المستخدم لا يصل إلى الإنترنت"] --> B{"show ip route 0.0.0.0 — موجود؟"}
    B -- "لا" --> C["تحقق من الأمر في running-config، ومن أن القفزة التالية قابلة للوصول والواجهة up"]
    B -- "نعم" --> D{"ping للقفزة التالية ينجح؟"}
    D -- "لا" --> E["عطل في الطبقة 1/2/3 على الرابط أو عنوان خاطئ"]
    D -- "نعم" --> F{"traceroute من المستخدم يتوقف بعد R1؟"}
    F -- "نعم" --> G["طريق العودة: NAT أو مسار عند المزود أو ACL"]
    F -- "لا" --> H["المشكلة بعد المزود أو DNS"]
```

#### مثال عملي

**الإعداد الصحيح على R1** نحو المزود، للنسختين:

```text
R1(config)# ip route 0.0.0.0 0.0.0.0 203.0.113.1
R1(config)# ipv6 unicast-routing
R1(config)# ipv6 route ::/0 2001:db8:ffff:1::1
```

**تذكرة عطل:** «مستخدمو الفرع لا يصلون إلى الإنترنت بعد أعمال صيانة». ننفذ (مخرجات تمثيلية):

```text
R1# show ip route | include Gateway|0.0.0.0
Gateway of last resort is not set

R1# show running-config | include ip route
ip route 0.0.0.0 0.0.0.0 203.0.113.5

R1# show ip interface brief | include 0/3
GigabitEthernet0/3     203.0.113.2     YES manual up                    up
```

التحليل: الأمر موجود في الإعداد، لكن قفزته التالية `203.0.113.5` لا تقع داخل الشبكة المتصلة `203.0.113.0/30` (عناوينها الصالحة `.1` و`.2` فقط)، ولا يوجد أي سطر آخر يوصل إليها. لذلك لم يُثبت الـ Router المسار، فصار الجدول بلا مخرج. الإصلاح:

```text
R1(config)# no ip route 0.0.0.0 0.0.0.0 203.0.113.5
R1(config)# ip route 0.0.0.0 0.0.0.0 203.0.113.1
R1# show ip route static
S*    0.0.0.0/0 [1/0] via 203.0.113.1
```

**وجه IPv6 من التذكرة نفسها:** المسار `::/0` ظاهر، لكن المستخدمين لا يصلون. فحص سريع:

```text
R1# show ipv6 route ::/0
Routing entry for ::/0
  Known via "static", distance 1, metric 0
  Route count is 1/1, share count 0
  Routing paths:
    2001:DB8:FFFF:1::1
R1# show running-config | include unicast-routing
R1#
```

لا يظهر `ipv6 unicast-routing`؛ فقد حُذف أثناء الصيانة. يقبل IOS الـ Static Route ويعرضه في جدول IPv6 حتى دون هذا الأمر، فوجود السطر في الجدول لا يثبت أن الـ Router يمرر. بدونه يعمل R1 كجهاز طرفي لـ IPv6 ولا يمرر الـ Packets القادمة من المستخدمين، ولا يرسل إعلانات الـ Router (RA). الإصلاح: `ipv6 unicast-routing`.

| العَرَض | السبب المرجح | الأمر الكاشف |
|---|---|---|
| `Gateway of last resort is not set` مع وجود الأمر في الإعداد | الـ Next Hop غير قابل للوصول أو الـ Interface في حالة down | `show ip route 203.0.113.1`، `show ip interface brief` |
| المسار موجود وping للمزود ينجح، والمستخدمون لا يصلون | لا NAT أو لا طريق عودة | `show ip nat translations`، `traceroute` من المستخدم |
| IPv6 لا يمرر رغم وجود `::/0` | `ipv6 unicast-routing` غير مفعل | `show running-config \| include unicast` |
| مسار `::/0` عبر `FE80::1` مرفوض | Link-local دون Interface | أعد كتابته محدداً بالكامل |
| تعذّر إدارة Switch L2 من شبكة أخرى | لا `ip default-gateway` | `show running-config \| include default-gateway` |

#### الأخطاء الشائعة

- **عنوان Next Hop خارج الشبكة المتصلة** أو عنوان المزود مكتوب خطأ، فلا يُثبت المسار.
- **استخدام الـ Exit Interface وحدها على Ethernet** والاعتماد على Proxy ARP.
- **نسيان `ipv6 unicast-routing`** أو كتابة Next Hop من نوع Link-local دون اسم الـ Interface.
- **وضع `ip default-gateway` على Router يوجه** وتوقع أن يعمل كـ Default Route؛ مع `ip routing` يُتجاهل.
- **إصلاح المسار ونسيان طريق العودة**، أي NAT للعناوين الخاصة نحو الإنترنت.
- **ضبط Default Route نحو مزودين بالمسافة نفسها** دون قصد، فيوزع الـ Router الحركة بينهما ويحدث خلل مع NAT.

#### استكشاف الأعطال

1. افحص `show ip route 0.0.0.0` و`show ipv6 route ::/0`: هل المسار مثبت؟ وما قفزته التالية؟
2. إن لم يكن مثبتاً: `show running-config | include ip route` لترى الأمر، ثم `show ip route <القفزة التالية>` لترى إن كانت قابلة للوصول، و`show ip interface brief` لحالة الـ Interface.
3. نفّذ `ping` للـ Next Hop، ثم `ping` لعنوان خارجي بمصدر شبكة المستخدمين: `ping 198.51.100.10 source GigabitEthernet0/2`. نجاح الأول وفشل الثاني يشير إلى طريق العودة أو NAT.
4. نفّذ `traceroute` من جهاز مستخدم: أين يتوقف؟ عند R1 يعني أن R1 لا يجد مخرجاً، وبعده يعني أن المشكلة لاحقة.
5. لـ IPv6: تحقق من `ipv6 unicast-routing`، ومن أن الأجهزة استلمت Default Gateway عبر RA، ومن صيغة الـ Next Hop.

#### نقاط مهمة للامتحان

- الـ Default Route `0.0.0.0 0.0.0.0` في IPv4 و`::/0` في IPv6، والـ AD للـ Static Route هي 1 افتراضياً.
- يظهر بالرمز `S*`، ورأس الجدول يعرض `Gateway of last resort is <القفزة التالية> to network 0.0.0.0`.
- الـ Static Route المكتوب بعنوان Next Hop لا يُثبت في الجدول إذا كان الـ Next Hop غير قابل للوصول.
- الـ Next Hop من نوع Link-local في IPv6 يتطلب ذكر الـ Exit Interface.
- الأمر `ipv6 unicast-routing` شرط لتمرير IPv6، و`ip default-gateway` للـ Switch الذي لا يوجه فقط.

#### أسئلة مراجعة

1. كُتب على R1 الأمر `ip route 0.0.0.0 0.0.0.0 10.1.12.6`، والشبكة المتصلة `10.1.12.0/30`. لماذا لا يظهر المسار في الجدول؟
   <details><summary>الإجابة</summary>لأن `10.1.12.6` يقع في الشبكة `10.1.12.4/30` لا في `10.1.12.0/30`، ولا يوجد سطر يوصل إليه، فالـ Next Hop غير قابل للوصول ولا يُثبت المسار.</details>
2. رفض IOS الأمر `ipv6 route ::/0 FE80::1` برسالة تطلب تحديد الـ Interface. ما الصيغة الصحيحة؟
   <details><summary>الإجابة</summary>`ipv6 route ::/0 GigabitEthernet0/3 FE80::1`، لأن عنوان Link-local يتكرر على كل الروابط فيجب ربطه بـ Interface.</details>
3. لا يرد Switch Catalyst من الطبقة الثانية فقط على SSH من شبكة الإدارة البعيدة، مع أن عنوان SVI صحيح. ما الذي ينقصه غالباً؟
   <details><summary>الإجابة</summary>`ip default-gateway <عنوان الراوتر>`، لأن الـ Switch الذي لا يوجه لا يستخدم Routing Table للرد على الشبكات الأخرى.</details>
4. الـ Default Route على R1 سليم، وping من R1 إلى `198.51.100.10` ينجح، لكن المستخدمين على `192.168.10.0/24` لا يصلون إليه. ما أول ما تشك فيه؟
   <details><summary>الإجابة</summary>طريق العودة: العناوين الخاصة لا تُوجه في الإنترنت، فيلزم NAT/PAT على R1 (أو مسار عودة عند الطرف الآخر في شبكة خاصة). ping من R1 نجح لأن مصدره عنوان الـ Interface العام.</details>
5. لماذا لا يُنصح بالأمر `ip route 0.0.0.0 0.0.0.0 GigabitEthernet0/3` على Ethernet Link نحو المزود؟
   <details><summary>الإجابة</summary>لأن الـ Router يعامل كل وجهة كأنها متصلة، فيرسل ARP لكل عنوان في الإنترنت ويعتمد على Proxy ARP عند المزود، فإما أن يفشل المرور أو يمتلئ جدول ARP.</details>

#### اللابات وبنك الأسئلة

- [Lab 09-01: الـ Static Routes والافتراضية والـ Host والعائمة](../../../ccna/09-static-routing/labs/ccna-lab-09-01-static-floating-routes/README.md) — المستوى الأساسي.
- [Lab 09-02: توجيه ثابت متعدد المواقع بـ Default Routes وتجميع](../../../ccna/09-static-routing/labs/ccna-lab-09-02-multisite-summary-routes/README.md) — المستوى المتوسط.
- [Lab 04-02: خطة IPv6 مع DHCPv6 وStatic Routes](../../../ccna/04-ipv4-and-ipv6-addressing/labs/ccna-lab-04-02-ipv6-dhcpv6-static-routing/README.md) — المستوى المتوسط.
- [Lab 05-02: تجميع المسارات](../../../ccna/05-subnetting-and-vlsm/labs/ccna-lab-05-02-route-summarization/README.md) — المستوى المتوسط.
- [Lab 07-02: Switch متعدد الطبقات مع Link موجَّه](../../../ccna/07-inter-vlan-routing/labs/ccna-lab-07-02-multilayer-switch-svi/README.md) — المستوى المتوسط.
- [Lab 04-03: استكشاف أعطال الشبكة المزدوجة](../../../ccna/04-ipv4-and-ipv6-addressing/labs/ccna-lab-04-03-dual-stack-troubleshooting/README.md) — المستوى المتقدم.
- [Lab 01-03: تشخيص شبكة مكتب سيئة التوصيل والعنونة](../../../ccna/01-network-fundamentals/labs/ccna-lab-01-03-office-fault-diagnosis/README.md) — المستوى المتقدم.
- [بنك أسئلة الموضوع 3.2.a في الإصدار 2.0](../../../questions/ccna-200-301-v2.0/3.2.a.yaml) (20 سؤالاً أصلياً، وتجده أيضاً في [محاكي الامتحان](../../../exam/index.html)). وللتدريب الإضافي من الإصدار 1.1 لهذا الموضوع استخدم [بنك الإصدار 1.1 للموضوع 3.3.a](../../../questions/ccna-200-301-v1.1/3.3.a.yaml) و[بنك الـ Gateway of last resort 3.1.g](../../../questions/ccna-200-301-v1.1/3.1.g.yaml).
- أقسام مرتبطة: [الـ Default Route في كتاب v1.1](../ccna-200-301-v1.1/03-ip-connectivity.md#topic-3.3.a) و[الـ Gateway of last resort](../ccna-200-301-v1.1/03-ip-connectivity.md#topic-3.1.g)، و[تفسير الـ Routing Table 3.1](#topic-3.1) في هذا الفصل.
- [وحدة CCNA 09: التوجيه الثابت](../../../ccna/09-static-routing/README.md) للشرح الكامل بالإنجليزية.

<a id="topic-3.2.b"></a>
### 3.2.b — استكشاف أعطال مسار الشبكة الثابت في IPv4 وIPv6 (Network route)

#### الشرح

**مسار الشبكة الثابت (Static network route)** مسار يدوي نحو Subnet محدد بقناعه، مثل `10.30.0.0/24` أو `2001:db8:30::/64`. يقع بين طرفين: الـ Default Route الذي يطابق كل شيء، والـ Host Route الذي يطابق عنواناً واحداً. ويُستخدم في الشبكات الصغيرة، وفي ربط فرع بالموقع الرئيسي، وفي الإشارة إلى شبكات خلف Firewall أو جهاز لا يشغّل Routing Protocol، وفي **مسارات التجميع (Summary routes)** التي تغطي عدة شبكات بسطر واحد.

**الصيغة:**

- IPv4: `ip route <الشبكة> <القناع العشري> {<القفزة التالية> | <واجهة الخروج> [<القفزة التالية>]} [AD]`. الـ Mask يُكتب بالصيغة العشرية `255.255.255.0` لا بـ `/24`.
- IPv6: `ipv6 route <البادئة>/<الطول> {<القفزة التالية> | <واجهة الخروج> [<القفزة التالية>]} [AD]`.

**كيف يقرر الـ Router تثبيت المسار في الجدول:** يقبل IOS الأمر ويحفظه في الإعداد، لكنه لا يضعه في الـ Routing Table إلا إذا تحقق شرطان: أن تكون الـ Exit Interface (إن ذُكرت) في حالة up/up، وأن يكون الـ Next Hop (إن ذُكر) قابلاً للوصول عبر سطر آخر في الجدول. إذا سقطت الـ Interface أو اختفى طريق الـ Next Hop، يُحذف المسار من الجدول تلقائياً ويعود عند عودتها. لهذا قد ترى الأمر في `show running-config` ولا تراه في `show ip route`.

**المسار يحتاج اتجاهين.** أكثر أعطال التوجيه الثابت شيوعاً أن المهندس يضيف المسار في اتجاه الذهاب وينسى اتجاه العودة. إذا كان R1 يعرف الطريق إلى `10.30.0.0/24` خلف R3، فيجب أن يعرف R3 أيضاً الطريق إلى `192.168.10.0/24` خلف R1، وإلا تصل الـ Packet ولا يعود الرد. وأداة `ping` تفشل في الحالتين، فلا تخبرك أي اتجاه هو المعطل؛ هنا تنفع `traceroute` وفحص الجدول على كل Router في الطريق.

**أعطال الصيغة الشائعة:**

- **الشبكة لا تتوافق مع الـ Mask**، مثل `ip route 10.30.0.5 255.255.255.0 ...`. يرد IOS برسالة الخطأ `%Inconsistent address and mask` ولا يقبل الأمر، لأن عنوان الشبكة يجب أن تكون بتات الـ Host فيه أصفاراً.
- **كتابة Mask خاطئ لكنه مقبول**، مثل `10.30.0.0 255.255.0.0` بدل `255.255.255.0`. يُقبل الأمر لأن `10.30.0.0` عنوان شبكة صالح لـ `/16` أيضاً، لكنه يغطي نطاقاً أوسع من المقصود، فقد يسحب حركة شبكات أخرى إلى الاتجاه الخطأ، أو يُغلب بمسار أدق.
- **عنوان Next Hop خاطئ** يشير إلى جهاز ليس على الـ Link، أو إلى عنوان الـ Router نفسه.
- **قيمة Administrative Distance خاطئة مكتوبة صراحة**؛ كتابة رقم في آخر الأمر يغير AD، فإن كان أكبر من الـ AD الخاصة بـ Routing Protocol يعلن الـ Prefix نفسه صار المسار عائماً لا يظهر.

**الـ Static Route عبر شبكات متعددة الوصول:** عند ذكر Ethernet Interface وحدها يصبح المسار «متصلاً مباشرة» في نظر الـ Router، ويعتمد على Proxy ARP كما شرحنا في [3.2.a](#topic-3.2.a). والأسلوب الآمن هو استخدام الـ Next Hop أو الصيغة المحددة بالكامل.

**مسار التجميع ومسار التصريف (Discard route):** يمكن للـ Router الموجود على الحافة أن يعلن لموقع بعيد سطراً واحداً مثل `10.20.0.0/16` بدل عشرات الشبكات `/24`. وإذا جمع الـ Router شبكات بعضها غير موجود فعلاً، تتولد Loop: الـ Packet لشبكة غير موجودة داخل النطاق تذهب إليه، فيعيدها عبر مساره الافتراضي. الحل هو Static Route للتجميع نحو `Null0`: `ip route 10.20.0.0 255.255.0.0 Null0`، فتُسقط الـ Packets الموجهة إلى أجزاء غير مستخدمة من النطاق، بينما تفوز الشبكات الموجودة فعلاً بأطول تطابق.

```mermaid
flowchart LR
    U["المستخدمون 192.168.10.0/24"] --- R1
    R1 -- "10.1.13.0/30" --- R3
    R3 --- S["الخوادم 10.30.0.0/24"]
    R1 -. "ip route 10.30.0.0 255.255.255.0 10.1.13.2" .-> R3
    R3 -. "ip route 192.168.10.0 255.255.255.0 10.1.13.1" .-> R1
```

#### مثال عملي

نفترض في هذا المثال أن R3 لا يشغل OSPF، وخلفه شبكة الـ Servers `10.30.0.0/24` و`2001:db8:30::/64`. الإعداد الصحيح للاتجاهين:

```text
R1(config)# ip route 10.30.0.0 255.255.255.0 10.1.13.2
R1(config)# ipv6 route 2001:db8:30::/64 2001:db8:13::2

R3(config)# ip route 192.168.10.0 255.255.255.0 10.1.13.1
R3(config)# ipv6 route 2001:db8:10::/64 2001:db8:13::1
```

**تذكرة عطل:** «المستخدمون لا يصلون إلى الـ Server `10.30.0.20`». على جهاز مستخدم:

```text
C:\> tracert -d 10.30.0.20
  1    <1 ms    <1 ms    <1 ms  192.168.10.2
  2     *        *        *     Request timed out.
  3     *        *        *     Request timed out.
```

ردّ R1 (الـ Hop 1)، ولا رد بعده. لاحظ أن عدم ظهور R3 لا يعني أن الـ Packet لم تصله: رسالة ICMP Time Exceeded التي يولدها R3 موجهة إلى عنوان المستخدم، فإن لم يعرف R3 طريق العودة ضاعت هي أيضاً. نتحقق من الذهاب على R1 ثم نفحص R3 (مخرجات تمثيلية):

```text
R1# show ip route 10.30.0.20
Routing entry for 10.30.0.0/24
  Known via "static", distance 1, metric 0
  Routing Descriptor Blocks:
  * 10.1.13.2
      Route metric is 0, traffic share count is 1
R1# ping 10.30.0.20
!!!!!
```

نجح ping من R1 لأن مصدره `10.1.13.1` على شبكة يعرفها R3 مباشرة، أما المستخدمون فلا. فالذهاب سليم والمشكلة في العودة:

```text
R3# show ip route 192.168.10.5
% Network not in table

R3# show running-config | include ip route
ip route 192.168.1.0 255.255.255.0 10.1.13.1
```

مسار العودة مكتوب نحو `192.168.1.0` بدل `192.168.10.0`، فالـ Server يرد ويضيع الرد عند R3، وكذلك رسائل traceroute من R3. الإصلاح:

```text
R3(config)# no ip route 192.168.1.0 255.255.255.0 10.1.13.1
R3(config)# ip route 192.168.10.0 255.255.255.0 10.1.13.1
R3# show ip route static
S        192.168.10.0/24 [1/0] via 10.1.13.1
```

**حالة ثانية — المسار لا يظهر:** على R3 (ولا Default Route عليه) أُضيف `ip route 10.40.0.0 255.255.255.0 10.1.34.2`، ولا يظهر في الجدول. والأمر `show ip route 10.1.34.2` يرد بأن الشبكة غير موجودة، لأن الـ Link `10.1.34.0/30` لم يُعنون بعد على الـ Interface. المسار سيُثبت تلقائياً حين تُضبط الـ Interface وتصبح up/up. وانتبه: لو احتوى جدول الـ Router على Default Route، فقد يحل IOS الـ Next Hop عبره ويثبت المسار نحو وجهة خاطئة، لذلك تحقق دائماً من السطر الذي يُحل به الـ Next Hop.

| الأمر | ما يكشفه |
|---|---|
| `show ip route static` / `show ipv6 route static` | الـ Static Routes المثبتة فعلاً في الجدول |
| `show running-config \| include ip route` | كل المسارات المكتوبة، المثبتة وغير المثبتة |
| `show ip route <القفزة التالية>` | هل الـ Next Hop قابل للوصول |
| `traceroute` من الطرفين | أين ينقطع الذهاب أو العودة |

#### الأخطاء الشائعة

- **نسيان مسار العودة** على الـ Router البعيد.
- **خطأ في رقم الشبكة أو الـ Mask**، وخصوصاً Mask أوسع من المقصود يُقبل دون اعتراض.
- **عنوان Next Hop ليس على شبكة متصلة** أو هو عنوان الـ Router نفسه.
- **استخدام `/24` في أمر IPv4** بدل الـ Mask العشري، أو الـ Mask العشري في أمر IPv6.
- **تجميع نطاق دون مسار Null0** فتنشأ Loop للـ Packets الموجهة إلى الأجزاء غير المستخدمة.
- **الحكم بأن المسار غير موجود** من `show ip route` وحده، مع أنه مكتوب ولكنه غير مثبت بسبب الـ Next Hop.

#### استكشاف الأعطال

1. حدد الاتجاه المعطل: `traceroute` من المصدر إلى الوجهة ثم من الوجهة (أو آخر Router قبلها) إلى المصدر.
2. على كل Router في الطريق: `show ip route <الوجهة>` لترى أي سطر يطابق فعلاً. قد يكون سطر أدق أو Default Route هو الفائز لا المسار الذي كتبته.
3. قارن `show running-config | include ip route` بـ `show ip route static`؛ أي مسار في الأول وغائب في الثاني له Next Hop غير صالح أو Interface غير صالحة.
4. افحص الـ Mask والشبكة رقمياً: هل الوجهة تقع فعلاً داخل الـ Prefix المكتوب؟
5. لـ IPv6: نفس الخطوات بـ `show ipv6 route`، مع التحقق من `ipv6 unicast-routing` على كل Router في الطريق.

#### نقاط مهمة للامتحان

- صيغة IPv4: `ip route <شبكة> <قناع عشري> <قفزة تالية | واجهة> [AD]`، وIPv6: `ipv6 route <بادئة/طول> <قفزة تالية | واجهة> [AD]`.
- الـ Static Route لا يُثبت في الجدول إذا كانت واجهته down أو قفزته التالية غير قابلة للوصول، ويعود تلقائياً.
- كل Static Route يحتاج مساراً معاكساً على الطرف الآخر لتعمل الاتصالات.
- مسار التجميع نحو `Null0` يمنع الـ Loops لأجزاء النطاق غير المستخدمة.
- أطول تطابق يغلب دائماً، فمسار شبكة `/24` يتقدم على Default Route أو مسار تجميع `/16`.

#### أسئلة مراجعة

1. يفشل ping من المستخدم إلى الـ Server، ويُظهر traceroute ردّ R1 ثم نجوماً فقط، بينما ينجح ping من R1 إلى الـ Server. الـ Server سليم ويصل إلى R3. ما الاحتمال الأقوى؟
   <details><summary>الإجابة</summary>مسار العودة من R3 (أو من الـ Server) إلى شبكة المستخدمين مفقود أو خاطئ، فالطلب يصل ويضيع الرد، وتضيع معه رسائل traceroute من R3. نجح ping من R1 لأن مصدره عنوان على الـ Link الذي يعرفه R3.</details>
2. كتب مهندس `ip route 10.30.0.0 255.255.0.0 10.1.13.2` وهو يقصد `10.30.0.0/24`. ما أثر ذلك؟
   <details><summary>الإجابة</summary>يُقبل الأمر لكنه يغطي `10.30.0.0/16` كاملاً، فيرسل إلى R3 حركة شبكات `10.30.x.0` أخرى قد تكون في مكان آخر، ما لم توجد لها مسارات أدق.</details>
3. لماذا يظهر Static Route في `show running-config` ولا يظهر في `show ip route`؟
   <details><summary>الإجابة</summary>لأن قفزته التالية غير قابلة للوصول أو الـ Exit Interface في حالة down، فيحتفظ به IOS في الإعداد ولا يثبته في الجدول حتى تُحل المشكلة.</details>
4. يجمع R1 الشبكات `10.20.0.0/24` إلى `10.20.3.0/24` ويعلن `10.20.0.0/16`، وله Default Route نحو المزود. ماذا يحدث لـ Packet إلى `10.20.50.1` إذا لم يوجد مسار Null0؟ وما الحل؟
   <details><summary>الإجابة</summary>تصل إلى R1 بسبب التجميع، فلا يجد سطراً أدق، فيرسلها عبر الـ Default Route، وقد تعود في Loop أو تتسرب نحو المزود. الحل `ip route 10.20.0.0 255.255.0.0 Null0`.</details>
5. ما الصيغة الصحيحة لمسار IPv6 إلى `2001:db8:30::/64` عبر الـ Neighbor `2001:db8:13::2`؟
   <details><summary>الإجابة</summary>`ipv6 route 2001:db8:30::/64 2001:db8:13::2`، مع تفعيل `ipv6 unicast-routing`.</details>

#### اللابات وبنك الأسئلة

- [Lab 09-01: الـ Static Routes والافتراضية والـ Host والعائمة](../../../ccna/09-static-routing/labs/ccna-lab-09-01-static-floating-routes/README.md) — المستوى الأساسي.
- [Lab 16-02: أساسيات الاستكشاف المنظم طبقة بطبقة](../../../ccna/16-network-troubleshooting/labs/ccna-lab-16-02-layered-fault-isolation/README.md) — المستوى الأساسي.
- [Lab 05-01: تصميم خطة عناوين VLSM](../../../ccna/05-subnetting-and-vlsm/labs/ccna-lab-05-01-vlsm-design/README.md) — المستوى الأساسي.
- [Lab 09-02: توجيه ثابت متعدد المواقع بمسارات تجميع وتصريف](../../../ccna/09-static-routing/labs/ccna-lab-09-02-multisite-summary-routes/README.md) — المستوى المتوسط.
- [Lab 04-02: خطة IPv6 مع DHCPv6 وStatic Routes](../../../ccna/04-ipv4-and-ipv6-addressing/labs/ccna-lab-04-02-ipv6-dhcpv6-static-routing/README.md) — المستوى المتوسط.
- [Lab 05-02: تجميع المسارات](../../../ccna/05-subnetting-and-vlsm/labs/ccna-lab-05-02-route-summarization/README.md) — المستوى المتوسط.
- [Lab 09-03: أعطال الـ Next Hop وفشل التحويل](../../../ccna/09-static-routing/labs/ccna-lab-09-03-static-failover-troubleshooting/README.md) — المستوى المتقدم.
- [Lab 09-05: الـ Host Routes لتوجيه الحركة والإسقاط](../../../ccna/09-static-routing/labs/ccna-lab-09-05-host-route-steering-and-blackholing/README.md) — المستوى المتقدم.
- [Lab 07-03: البحث عن أعطال التوجيه بين الشبكات](../../../ccna/07-inter-vlan-routing/labs/ccna-lab-07-03-inter-vlan-fault-hunt/README.md) — المستوى المتقدم.
- [Lab 02-03: عزل عطل المسار طبقة بطبقة](../../../ccna/02-osi-and-tcpip-models/labs/ccna-lab-02-03-layered-path-isolation/README.md) — المستوى المتقدم.
- [Lab 05-03: إعادة الترقيم والشبكات المتداخلة](../../../ccna/05-subnetting-and-vlsm/labs/ccna-lab-05-03-readdressing-overlap/README.md) — المستوى المتقدم.
- [بنك أسئلة الموضوع 3.2.b في الإصدار 2.0](../../../questions/ccna-200-301-v2.0/3.2.b.yaml) (20 سؤالاً أصلياً، وتجده أيضاً في [محاكي الامتحان](../../../exam/index.html)). وللتدريب الإضافي من الإصدار 1.1: [بنك الإصدار 1.1 للموضوع 3.3.b](../../../questions/ccna-200-301-v1.1/3.3.b.yaml).
- أقسام مرتبطة: [مسار الشبكة في كتاب v1.1](../ccna-200-301-v1.1/03-ip-connectivity.md#topic-3.3.b)، و[3.1](#topic-3.1) و[3.2.c](#topic-3.2.c) في هذا الفصل.
- [وحدة CCNA 09: التوجيه الثابت](../../../ccna/09-static-routing/README.md) للشرح الكامل بالإنجليزية.

<a id="topic-3.2.c"></a>
### 3.2.c — استكشاف أعطال مسار المضيف الثابت في IPv4 وIPv6 (Host route)

#### الشرح

**الـ Host route** مسار وجهته عنوان واحد بالضبط: Mask `/32` (`255.255.255.255`) في IPv4، وطول Prefix `/128` في IPv6. هو أدق سطر يمكن أن يوجد في الجدول، ولذلك **يغلب كل سطر آخر يطابق العنوان نفسه** بقاعدة أطول تطابق، سواء أكان مسار شبكة من OSPF أم تجميعاً أم مساراً افتراضياً.

**مصادر الـ Host Routes في الجدول:**

1. **المسارات المحلية `L`:** ينشئها IOS تلقائياً لكل عنوان مضبوط على Interface، مثل `L 10.1.12.1/32`. وظيفتها أن يعرف الـ Router أن الـ Packet موجهة إليه هو فيعالجها بدل تمريرها.
2. **عناوين Loopback المعلنة في OSPF:** يعلن OSPF عنوان Loopback افتراضياً بـ Mask `/32` مهما كان الـ Mask المضبوط، لأن نوع الشبكة على Loopback هو `LOOPBACK`. لذلك ترى `O 10.0.0.2/32`.
3. **الـ Host Route الثابت:** يكتبه المهندس، وهو موضوعنا.

**استخدامات الـ Host Route الثابت:**

- **توجيه حركة Server واحد عبر مسار مختلف (Traffic steering):** كل شبكة `10.20.30.0/24` تمر عبر R3، لكن الـ Backup Server `10.20.30.40` يجب أن يمر عبر R2 لأن الـ Link عبره أسرع أو لأن Firewall معيناً موجود هناك.
- **ضمان الوصول إلى جهاز إدارة أو Server للمراقبة** عبر طريق ثابت لا يتأثر بتقلبات الـ Routing Protocol.
- **الوصول إلى الـ Loopback الخاص بالـ Neighbor** في شبكة صغيرة دون Routing Protocol، مثلاً لـ Sessions الإدارة التي تعتمد على عنوان Loopback.
- **الإسقاط المتعمد (Black-holing):** `ip route 198.51.100.66 255.255.255.255 Null0` يسقط كل حركة إلى عنوان ضار معروف، دون قائمة تحكم.

**الصيغة:**

```text
ip route 10.20.30.40 255.255.255.255 10.1.12.2
ipv6 route 2001:db8:20:30::40/128 2001:db8:12::2
```

**لماذا هو موضوع استكشاف أعطال؟** لأن الـ Host Route يعمل بصمت: إذا كُتب خطأ أو نُسي بعد انتهاء الحاجة إليه، فإنه يسحب حركة عنوان واحد إلى طريق غير متوقع، بينما تعمل بقية الشبكة بشكل طبيعي. فتظهر أعراض غريبة: «كل شيء يعمل إلا هذا الـ Server»، أو «هذا الـ Server وحده بطيء»، أو «الـ Firewall يرفض الـ Sessions الخاصة بهذا الـ Server لأن الرد يعود من طريق آخر». والحالة الأخيرة اسمها **التوجيه غير المتماثل (Asymmetric routing)**: الذهاب من طريق والعودة من آخر، وهي مشكلة حقيقية مع الأجهزة التي تتبع الـ Sessions (Stateful) كالـ Firewalls وNAT.

```mermaid
flowchart LR
    U["المستخدمون"] --- R1
    R1 -- "مسار /24 من OSPF" --> R3
    R1 -- "مسار المضيف /32" --> R2
    R3 --- LAN["الشبكة 10.20.30.0/24"]
    R2 --- LAN
    LAN --- SRV["الخادم 10.20.30.40"]
```

#### مثال عملي

**الهدف:** حركة الـ Server `10.20.30.40` (و`2001:db8:20:30::40`) عبر R2، وبقية الشبكة عبر R3 كما يقرر OSPF.

```text
R1(config)# ip route 10.20.30.40 255.255.255.255 10.1.12.2
R1(config)# ipv6 route 2001:db8:20:30::40/128 2001:db8:12::2
```

التحقق (مخرجات تمثيلية):

```text
R1# show ip route 10.20.30.40
Routing entry for 10.20.30.40/32
  Known via "static", distance 1, metric 0
  Routing Descriptor Blocks:
  * 10.1.12.2
      Route metric is 0, traffic share count is 1

R1# show ip route 10.20.30.41
Routing entry for 10.20.30.0/24
  Known via "ospf 1", distance 110, metric 12, type intra area
  * 10.1.13.2, from 10.0.0.3, 00:15:40 ago, via GigabitEthernet0/1
```

العنوان `.40` يذهب عبر R2 بالـ Host Route، والعنوان المجاور `.41` عبر R3 بمسار OSPF. هذا بالضبط ما نريده.

**تذكرة عطل:** بعد التغيير صار نسخ البيانات من الـ Server ينقطع بعد ثوانٍ، والـ Firewall خلف R2 يسجل حزماً مرفوضة لأنها «ليست جزءاً من Session قائمة». traceroute من الـ Server نحو المستخدم:

```text
srv$ traceroute -n 192.168.10.50
 1  10.20.30.1   0.5 ms
 2  10.1.13.1    1.1 ms
 3  192.168.10.50  1.4 ms
```

الذهاب من R1 إلى الـ Server عبر R2، والعودة من الـ Server عبر بوابته `10.20.30.1` (وهي R3) ثم R1. الـ Firewall خلف R2 يرى نصف الـ Session فقط. الحلان الممكنان: إما توجيه العودة أيضاً عبر R2 (Host Route أو مسار شبكة على الطرف الآخر نحو `192.168.10.0/24` عبر R2، أو تغيير الـ Gateway على الـ Server)، وإما حذف الـ Host Route إن لم يعد مطلوباً.

**عطل صيغة شائع:** كتب مهندس `ip route 10.20.30.40 255.255.255.0 10.1.12.2` قاصداً Host Route. يرفض IOS الأمر لأن `10.20.30.40` ليس عنوان شبكة لـ Mask `/24`. وإن كتب `ip route 10.20.30.0 255.255.255.0 10.1.12.2` ظناً أنه يصلح الأمر، فقد نقل كل الشبكة إلى R2 بمسافة 1 تغلب OSPF، وهذا ليس المقصود.

| السطر | الـ Mask | المصدر | يطابق `10.20.30.40`؟ | الترتيب |
|---|---|---|---|---|
| `10.20.30.40/32` | 32 | ثابت | نعم | الأول (الأطول) |
| `10.20.30.0/24` | 24 | OSPF | نعم | الثاني |
| `10.20.0.0/16` | 16 | OSPF | نعم | الثالث |
| `0.0.0.0/0` | 0 | ثابت | نعم | الأخير |

#### الأخطاء الشائعة

- **كتابة Mask `/24` بدل `/32`** فيتحول الـ Host Route إلى مسار شبكة كامل، أو يُرفض الأمر.
- **التوجيه غير المتماثل** بعد إضافة Host Route في اتجاه واحد عبر Firewall أو NAT.
- **نسيان Host Route قديم** يسحب حركة Server نُقل إلى مكان آخر.
- **ظن أن OSPF «أفضل» لأنه ديناميكي**؛ القرار هنا بأطول تطابق قبل أي شيء.
- **في IPv6 كتابة `/64` بدل `/128`**.
- **إسقاط عنوان بـ Null0 ونسيانه** فيصبح Server مشروع لاحقاً على العنوان نفسه غير قابل للوصول.

#### استكشاف الأعطال

1. عند شكوى تخص عنواناً واحداً: `show ip route <العنوان>` يكشف فوراً إن كان Host Route هو الفائز.
2. استخدم `show ip route static | include /32` و`show ipv6 route static` لجرد الـ Host Routes.
3. نفّذ traceroute من الطرفين لكشف عدم التماثل، ومقارنة مسار الذهاب بالعودة.
4. إذا كانت الوجهة Null0، فكل الـ Packets تُسقط عمداً. يرد الـ Router افتراضياً برسائل ICMP Unreachable محدودة المعدل، وكثير من الشبكات تعطلها بـ `no ip unreachables` على الـ Interface Null0 فيصبح الإسقاط صامتاً؛ فلا تخلط بين ذلك وعطل في الطبقة الأولى، وابحث دائماً عن `Null0` في `show ip route <العنوان>`.
5. بعد التعديل تحقق بـ `show ip cef <العنوان>` أن الـ Forwarding Table قد تحدّث.

#### نقاط مهمة للامتحان

- الـ Host Route قناعه `/32` (`255.255.255.255`) في IPv4 و`/128` في IPv6.
- هو أدق سطر ممكن، فيغلب أي مسار شبكة أو تجميع أو افتراضي يطابق العنوان نفسه.
- المسارات `L` في الجدول Host Routes ينشئها IOS لعناوين الـ Interfaces في الـ Router.
- يعلن OSPF عناوين Loopback بـ Mask `/32` افتراضياً.
- الـ Host Route نحو `Null0` يسقط حركة عنوان واحد بعينه.

#### أسئلة مراجعة

1. على R1 مسار OSPF `10.50.0.0/24` عبر R3، وStatic Route `10.50.0.9/32` عبر R2 بمسافة 1. إلى أين تذهب Packet إلى `10.50.0.9`؟ وإلى `10.50.0.10`؟
   <details><summary>الإجابة</summary>`10.50.0.9` عبر R2 بالـ Host Route لأنه الأطول تطابقاً، و`10.50.0.10` عبر R3 بمسار OSPF.</details>
2. ما الـ Mask العشري لـ Host Route في IPv4، وما طول الـ Prefix في IPv6؟
   <details><summary>الإجابة</summary>`255.255.255.255` و`/128`.</details>
3. أضاف مهندس Host Route لـ Server عبر Firewall، فصارت الـ Sessions تنقطع. ما السبب المرجح؟
   <details><summary>الإجابة</summary>توجيه غير متماثل: الذهاب يمر عبر الـ Firewall والعودة من طريق آخر، فيرفض الـ Firewall حزماً لا تنتمي إلى Session يعرفها.</details>
4. لماذا يظهر عنوان Loopback0 للـ Neighbor في جدولك بـ Mask `/32` مع أنه مضبوط عنده بـ Mask `/24`؟
   <details><summary>الإجابة</summary>لأن OSPF يعامل Loopback Interface بنوع الشبكة `LOOPBACK` ويعلنها Host Route `/32` افتراضياً.</details>
5. كيف تسقط كل الحركة إلى العنوان `198.51.100.66` على R1 دون قائمة تحكم؟
   <details><summary>الإجابة</summary>`ip route 198.51.100.66 255.255.255.255 Null0`.</details>

#### اللابات وبنك الأسئلة

- [Lab 09-01: الـ Static Routes والافتراضية والـ Host والعائمة](../../../ccna/09-static-routing/labs/ccna-lab-09-01-static-floating-routes/README.md) — المستوى الأساسي.
- [Lab 05-01: تصميم خطة عناوين VLSM](../../../ccna/05-subnetting-and-vlsm/labs/ccna-lab-05-01-vlsm-design/README.md) — المستوى الأساسي.
- [Lab 04-02: خطة IPv6 مع DHCPv6 وStatic Routes](../../../ccna/04-ipv4-and-ipv6-addressing/labs/ccna-lab-04-02-ipv6-dhcpv6-static-routing/README.md) — المستوى المتوسط.
- [Lab 09-05: الـ Host Routes لتوجيه الحركة والوصول للإدارة والإسقاط](../../../ccna/09-static-routing/labs/ccna-lab-09-05-host-route-steering-and-blackholing/README.md) — المستوى المتقدم.
- [بنك أسئلة الموضوع 3.2.c في الإصدار 2.0](../../../questions/ccna-200-301-v2.0/3.2.c.yaml) (20 سؤالاً أصلياً، وتجده أيضاً في [محاكي الامتحان](../../../exam/index.html)). وللتدريب الإضافي من الإصدار 1.1: [بنك الإصدار 1.1 للموضوع 3.3.c](../../../questions/ccna-200-301-v1.1/3.3.c.yaml).
- أقسام مرتبطة: [الـ Host Route في كتاب v1.1](../ccna-200-301-v1.1/03-ip-connectivity.md#topic-3.3.c) و[أطول تطابق للـ Prefix](../ccna-200-301-v1.1/03-ip-connectivity.md#topic-3.2.a).
- [وحدة CCNA 09: التوجيه الثابت](../../../ccna/09-static-routing/README.md) للشرح الكامل بالإنجليزية.

<a id="topic-3.2.d"></a>
### 3.2.d — استكشاف أعطال المسار الثابت العائم في IPv4 وIPv6 (Floating static)

#### الشرح

**الـ Floating static route** هو Static Route احتياطي، تُرفع مسافته الإدارية عمداً فوق الـ Administrative Distance للمسار الأساسي نحو الـ Prefix نفسه. ما دام المسار الأساسي موجوداً في الجدول، يخسر العائم في مقارنة AD فلا يُثبت، أي إنه «يطفو» تحت السطح. وحين يختفي المسار الأساسي من الجدول، يصعد العائم ويُثبت تلقائياً، وحين يعود الأساسي يختفي العائم من جديد.

**الصيغة:** رقم AD في آخر الأمر، من 1 إلى 255:

```text
ip route 0.0.0.0 0.0.0.0 198.51.100.1 130
ipv6 route ::/0 2001:db8:fffe:1::1 130
```

**القاعدة الذهبية:** يجب أن تكون الـ AD للـ Floating Static Route **أكبر** من الـ AD للمسار الذي يحميه. إن كان الأساسي مساراً ثابتاً (AD 1)، فأي قيمة أكبر من 1 تكفي، مثل 5 أو 10. وإن كان الأساسي من OSPF (AD 110)، فيجب أن يكون العائم أكبر من 110، مثل 120 أو 130 أو 200. أما القيمة 255 فتعني «غير موثوق» ولا يُثبت المسار أبداً، فلا فائدة منها.

**متى يختفي المسار الأساسي؟ هنا قلب الاستكشاف:**

- **أساسي من Routing Protocol (OSPF مثلاً):** إذا سقط الـ Neighbor أو الـ Link، يُحذف المسار من الجدول بعد انتهاء مؤقت Dead (40 ثانية افتراضياً على Ethernet)، أو أسرع إن سقطت الـ Interface نفسها. عندها يُثبت العائم. هذا التصميم موثوق.
- **أساسي ثابت نحو Interface نقطة إلى نقطة:** إذا سقطت الـ Interface (down/down) حُذف المسار وصعد العائم.
- **أساسي ثابت بـ Next Hop على Ethernet:** هنا الفخ الشهير. إذا تعطل الـ Router لدى المزود أو انقطع الطريق بعده، **تبقى الـ Interface على R1 في حالة up/up** لأنها متصلة بـ Switch أو بجهاز إنهاء الخدمة، فيبقى الـ Next Hop «قابلاً للوصول» في نظر الجدول، فيبقى المسار الأساسي مثبتاً، ولا يصعد العائم أبداً، وتضيع الحركة. الحل خارج نطاق CCNA بالتفصيل لكن يجب معرفته: ربط المسار الأساسي بـ **IP SLA** و**التتبع (Object tracking)** بإضافة `track <رقم>` إلى أمر المسار، فيُحذف حين يفشل اختبار ping دوري إلى هدف بعيد.

**كيف ترى الـ Floating Static Route؟** وهو «طافٍ» لا يظهر في `show ip route`. تراه في `show running-config`. وبعد التحويل يظهر بمسافته المرفوعة، مثل `S* 0.0.0.0/0 [130/0] via 198.51.100.1`، فالرقم 130 دليل مباشر على أن الشبكة تعمل على المسار الاحتياطي.

**تجنب عدم التماثل بعد التحويل:** إذا تحول R1 إلى مزود احتياطي وكان NAT مضبوطاً على الـ Interface الأساسية فقط، فلن يعمل الإنترنت رغم ظهور المسار. وفي الشبكات الداخلية، إذا تحول R1 إلى طريق احتياطي فيجب أن يتحول الطرف الآخر أيضاً، وإلا ذهبت الحركة من طريق وعادت من آخر مقطوع.

```mermaid
sequenceDiagram
    participant RT as جدول التوجيه في R1
    participant P as المسار الأساسي (OSPF AD 110)
    participant F as المسار العائم (AD 130)
    Note over RT: الوضع الطبيعي: الأساسي مثبت والعائم طافٍ
    P->>RT: سقوط جار OSPF بعد Dead 40 ثانية
    RT->>RT: حذف المسار O
    F->>RT: تثبيت S بالقيمة [130/0]
    P->>RT: عودة الجار ووصول المسار من جديد
    RT->>RT: 110 أقل من 130 فيُثبت O ويعود العائم للطفو
```

#### مثال عملي

يتعلم R1 شبكة الموقع البعيد `10.20.0.0/16` عبر OSPF من R2 (الـ Link الأساسي)، ونريد Link احتياطياً ثابتاً عبر R3:

```text
R1(config)# ip route 10.20.0.0 255.255.0.0 10.1.13.2 130
R1(config)# ipv6 route 2001:db8:20::/48 2001:db8:13::2 130
```

الوضع الطبيعي (مخرجات تمثيلية):

```text
R1# show ip route 10.20.0.0
Routing entry for 10.20.0.0/16
  Known via "ospf 1", distance 110, metric 3, type intra area
  * 10.1.12.2, from 10.0.0.2, 00:20:11 ago, via GigabitEthernet0/0
```

نسقط الـ Link نحو R2:

```text
%OSPF-5-ADJCHG: Process 1, Nbr 10.0.0.2 on GigabitEthernet0/0 from FULL to DOWN, Neighbor Down: Interface down or detached
R1# show ip route static
S        10.20.0.0/16 [130/0] via 10.1.13.2
```

**تذكرة عطل:** مهندس آخر ضبط العائم بالقيمة `100` ظناً أنها «أعلى من 1». النتيجة (مخرجات تمثيلية):

```text
R1# show ip route 10.20.0.0
Routing entry for 10.20.0.0/16
  Known via "static", distance 100, metric 0
  * 10.1.13.2
```

المسار «الاحتياطي» صار هو الأساسي دائماً، لأن 100 أقل من 110، والـ Link عبر R3 يحمل الحركة كلها. الإصلاح: `no ip route 10.20.0.0 255.255.0.0 10.1.13.2 100` ثم إعادة كتابته بالقيمة 130.

| المسار الأساسي | الـ AD للأساسي | الـ AD المناسبة للعائم | ملاحظة |
|---|---|---|---|
| ثابت | 1 | 5 أو 10 | يحتاج تتبعاً إن كان على Ethernet |
| EIGRP داخلي | 90 | 95 أو أكثر | — |
| OSPF | 110 | 120 أو 130 أو أكثر | التحويل بعد Dead أو سقوط الـ Interface |
| RIP | 120 | 130 أو أكثر | — |

#### الأخطاء الشائعة

- **الـ AD للعائم أقل من الـ AD للأساسي أو مساوية لها**، فيصبح أساسياً، أو يتقاسم الحركة معه إن كان الأساسي مساراً ثابتاً بالمسافة نفسها.
- **الاعتماد على العائم خلف Ethernet Link دون تتبع**، فلا يحدث التحويل عند سقوط ما بعد المزود.
- **التحقق بـ `show ip route` قبل العطل** والاستنتاج أن العائم غير موجود.
- **تحويل في اتجاه واحد فقط** دون مسار احتياطي مقابل على الطرف الآخر.
- **نسيان NAT على الـ Interface الاحتياطية** عند استخدام العائم لمزود إنترنت ثانٍ.
- **استخدام 255** فلا يُثبت المسار أبداً.

#### استكشاف الأعطال

1. استخدم `show running-config | include route` لترى العائم ورقم الـ AD المكتوب في آخره.
2. افحص `show ip route <البادئة>` في الوضع الطبيعي: يجب أن يظهر الأساسي. إن ظهر الثابت بالمسافة المرفوعة، فالأساسي غائب أو الـ AD للعائم أقل من اللازم.
3. محاكاة العطل (في نافذة صيانة): أسقط الـ Link الأساسي، وراقب `show ip route` وسجل `ADJCHG`، وقِس زمن التحويل بـ ping مستمر.
4. إن لم يحدث التحويل: هل المسار الأساسي ما زال مثبتاً لأن الـ Interface بقيت up؟ هنا يلزم التتبع.
5. بعد التحويل: `traceroute` من الطرفين للتأكد من أن العودة تمر من الطريق الاحتياطي أيضاً.

#### نقاط مهمة للامتحان

- العائم هو Static Route بـ Administrative Distance أكبر من مسافة المسار الأساسي للـ Prefix نفسه.
- لا يظهر في `show ip route` إلا بعد اختفاء الأساسي، ويظهر بالقيمة المرفوعة مثل `[130/0]`.
- لحماية مسار OSPF يجب أن تكون الـ AD للعائم أكبر من 110، ولحماية Static Route أكبر من 1.
- الـ Static Route عبر Ethernet لا يُحذف عند عطل بعيد ما دامت الـ Interface up، فلا يتحول إلى العائم دون تتبع.
- الصيغة نفسها في IPv6 مع رقم AD في آخر الأمر.

#### أسئلة مراجعة

1. ما الـ AD المناسبة لـ Static Route احتياطي لمسار يتعلمه الـ Router من OSPF؟ وماذا يحدث لو اخترت 90؟
   <details><summary>الإجابة</summary>أي قيمة أكبر من 110 وأقل من 255، مثل 130. لو اخترت 90 لغلب الثابت OSPF دائماً وصار هو المسار الأساسي.</details>
2. ظهر في الجدول `S* 0.0.0.0/0 [5/0] via 198.51.100.1`. ماذا تستنتج؟
   <details><summary>الإجابة</summary>أن الشبكة تعمل على الـ Floating Static Route الاحتياطي (AD 5)، وأن المسار الأساسي (غالباً ثابت بمسافة 1) غير موجود في الجدول حالياً.</details>
3. على R1 مسار Default Route أساسي `ip route 0.0.0.0 0.0.0.0 203.0.113.1` وآخر عائم بمسافة 10 نحو مزود ثانٍ. تعطل الـ Router لدى المزود الأول ولم يتحول R1. لماذا؟
   <details><summary>الإجابة</summary>لأن الـ Interface على R1 بقيت up والـ Next Hop ما زال على شبكة متصلة، فالمسار الأساسي لم يُحذف. يلزم IP SLA مع التتبع لحذفه عند فشل الوصول.</details>
4. كيف تعرف أن مساراً عائماً مضبوط على الـ Router إذا لم يظهر في `show ip route`؟
   <details><summary>الإجابة</summary>من `show running-config | include ip route`، حيث يظهر رقم AD في آخر الأمر.</details>
5. اكتب مساراً عائماً لـ IPv6 نحو `2001:db8:20::/48` عبر `2001:db8:13::2` يحمي مساراً من OSPFv3.
   <details><summary>الإجابة</summary>`ipv6 route 2001:db8:20::/48 2001:db8:13::2 130`، والمسافة 130 أكبر من 110 لـ OSPFv3.</details>

#### اللابات وبنك الأسئلة

- [Lab 09-01: الـ Static Routes والافتراضية والـ Host والعائمة](../../../ccna/09-static-routing/labs/ccna-lab-09-01-static-floating-routes/README.md) — المستوى الأساسي.
- [Lab 09-04: Floating Static Routes احتياطية لمسار OSPF في IPv4 وIPv6](../../../ccna/09-static-routing/labs/ccna-lab-09-04-floating-static-backup-for-ospf/README.md) — المستوى المتوسط.
- [Lab 09-03: أعطال الـ Next Hop وفشل تحويل الـ Floating Static Route](../../../ccna/09-static-routing/labs/ccna-lab-09-03-static-failover-troubleshooting/README.md) — المستوى المتقدم.
- [بنك أسئلة الموضوع 3.2.d في الإصدار 2.0](../../../questions/ccna-200-301-v2.0/3.2.d.yaml) (20 سؤالاً أصلياً، وتجده أيضاً في [محاكي الامتحان](../../../exam/index.html)). وللتدريب الإضافي من الإصدار 1.1: [بنك الإصدار 1.1 للموضوع 3.3.d](../../../questions/ccna-200-301-v1.1/3.3.d.yaml).
- أقسام مرتبطة: [الـ Floating Static Route في كتاب v1.1](../ccna-200-301-v1.1/03-ip-connectivity.md#topic-3.3.d) و[الـ Administrative Distance في القرار](../ccna-200-301-v1.1/03-ip-connectivity.md#topic-3.2.b)، و[IP SLA في كتاب ENCOR](../encor-350-401-v1.2/04-network-assurance.md#topic-4.4).
- [وحدة CCNA 09: التوجيه الثابت](../../../ccna/09-static-routing/README.md) للشرح الكامل بالإنجليزية.

<a id="topic-3.3.a"></a>
### 3.3.a — علاقات الجوار في OSPFv2 وOSPFv3 دون المصادقة (Neighbor adjacencies (excluding authentication))

#### الشرح

يقع هذا الموضوع تحت الهدف 3.3 «اضبط OSPFv2 لـ IPv4 وOSPFv3 لـ IPv6 في Area واحدة» (Configure single area OSPFv2 for IPv4 and OSPFv3 for IPv6). والجديد في الإصدار 2.0 أن **OSPFv3** صار جزءاً صريحاً من الهدف، وأن المصادقة مستثناة نصاً من موضوع الـ Adjacency.

**OSPF (Open Shortest Path First)** هو Routing Protocol داخلي مفتوح من نوع **حالة الـ Links (Link-state)**. كل Router يصف روابطه في **إعلانات حالة الـ Links (LSA)**، وتنتشر الإعلانات داخل **الـ Area** حتى يملك كل Router نسخة متطابقة من **قاعدة بيانات حالة الـ Links (LSDB)**، ثم يحسب كل Router أقصر طريق بخوارزمية **SPF** (Dijkstra). و«Area واحدة» في CCNA تعني عادة **الـ Area 0 (Backbone)**. لكن لا يتبادل جهازا Router أي إعلان قبل أن يصبحا **Neighbors** ثم **متجاورين بالكامل (Fully adjacent)**.

**رسائل OSPF الخمس:** Hello (النوع 1) للـ Neighbor Discovery وإبقاء العلاقة، وDatabase Description أو DBD (النوع 2) لملخص القاعدة، وLink-State Request أو LSR (النوع 3) لطلب إعلانات ناقصة، وLink-State Update أو LSU (النوع 4) لحمل الإعلانات، وLink-State Acknowledgment أو LSAck (النوع 5) للتأكيد. تُحمل كلها مباشرة فوق IP برقم البروتوكول **89** (وفي IPv6 قيمة Next Header هي 89 أيضاً).

**حالات الـ Adjacency بالترتيب:** Down (لا Hello) ← Init (وصلت Hello من الـ Neighbor لكنه لم يذكرنا فيها) ← 2-Way (كل منا يرى الآخر في Hello؛ هنا يُنتخب DR/BDR على شبكات Broadcast، وتتوقف عندها العلاقة بين جهازي Router من نوع DROTHER وهذا طبيعي) ← ExStart (تحديد Master وSlave لتبادل القاعدة؛ صاحب أعلى Router ID يصبح Master) ← Exchange (تبادل DBD) ← Loading (طلب الناقص بـ LSR واستلامه بـ LSU) ← Full (القاعدتان متطابقتان).

**ما يجب أن يتطابق في Hello على طرفي الـ Link حتى يتكون الـ Adjacency:**

| البند | ماذا يحدث عند عدم التطابق |
|---|---|
| رقم الـ Area (Area ID) | تُرفض Hello، ولا يظهر الـ Neighbor إطلاقاً |
| مؤقتا Hello وDead (افتراضياً 10 و40 ثانية على Ethernet وP2P) | تُرفض Hello |
| الـ Subnet والـ Mask (في OSPFv2 على الـ Links غير P2P) | تُرفض Hello |
| علامة نوع الـ Area (Stub flag) | تُرفض Hello |
| Router ID | يجب أن يكون **مختلفاً**؛ التكرار يمنع الـ Adjacency أو يخرب القاعدة |
| MTU | الـ Adjacency يعلق في ExStart/Exchange |
| نوع الشبكة (Network type) | قد يتكون الـ Adjacency لكن المسارات لا تُحسب بشكل صحيح |

ولا يلزم تطابق **رقم العملية (Process ID)**، فهو محلي. والـ Interface **السلبية (Passive interface)** لا ترسل Hello ولا تكوّن Adjacency، لكن شبكتها تُعلن.

**تفعيل OSPFv2:** إما `network <عنوان> <wildcard> area <n>` داخل `router ospf <id>`، وإما مباشرة على الـ Interface: `ip ospf <id> area <n>`.

**OSPFv3 لـ IPv6 — الفروق التي تمس الـ Adjacency:**

- يُفعّل **على الـ Interface فقط** (`ipv6 ospf <id> area <n>`)، ولا يوجد أمر `network`.
- يحتاج `ipv6 unicast-routing` على الـ Router.
- يرسل Hello من **عنوان Link-local** للـ Interface إلى `FF02::5` (كل الـ OSPF Routers)، ويستخدم `FF02::6` للـ DR/BDR، مقابل `224.0.0.5` و`224.0.0.6` في OSPFv2. لذلك تظهر الـ Neighbors والـ Next Hops بعناوين `FE80::`.
- **لا يشترط تطابق الـ Prefix** على الـ Link لتكوين الـ Adjacency، لأنه يعمل على مستوى الـ Link لا الـ Subnet؛ بينما تبقى الـ Area والـ Timers والـ MTU ونوع الشبكة كلها شروطاً.
- **الـ Router ID ما زال رقماً بطول 32 بت بصيغة IPv4**، وإن لم يجد الـ Router عنوان IPv4 يأخذه منه وجب ضبطه يدوياً.
- عملية OSPFv3 مستقلة تماماً عن OSPFv2: لها واجهاتها السلبية ومؤقتاتها وتكاليفها.

```mermaid
sequenceDiagram
    participant R1 as R1 (RID 10.0.0.1)
    participant R2 as R2 (RID 10.0.0.2)
    R1->>R2: Hello إلى 224.0.0.5 / FF02::5
    Note over R2: Init
    R2->>R1: Hello تحتوي 10.0.0.1 في قائمة الجيران
    Note over R1,R2: 2-Way
    R1->>R2: DBD — ExStart: الأعلى RID يصبح Master
    R2->>R1: DBD — Exchange
    R1->>R2: LSR — Loading
    R2->>R1: LSU
    R1->>R2: LSAck
    Note over R1,R2: Full
```

#### مثال عملي

يقع R1 وR2 على الـ Link `10.1.12.0/30` و`2001:db8:12::/64`، وكلاهما يشغل OSPFv2 وOSPFv3 في الـ Area 0:

```text
R1(config)# ipv6 unicast-routing
R1(config)# router ospf 1
R1(config-router)# router-id 10.0.0.1
R1(config-router)# passive-interface GigabitEthernet0/2
R1(config)# ipv6 router ospf 1
R1(config-rtr)# router-id 10.0.0.1
R1(config-rtr)# passive-interface GigabitEthernet0/2
R1(config)# interface GigabitEthernet0/0
R1(config-if)# ip ospf 1 area 0
R1(config-if)# ipv6 ospf 1 area 0
R1(config)# interface GigabitEthernet0/2
R1(config-if)# ip ospf 1 area 0
R1(config-if)# ipv6 ospf 1 area 0
```

التحقق للنسختين (مخرجات تمثيلية):

```text
R1# show ip ospf neighbor
Neighbor ID     Pri   State           Dead Time   Address         Interface
10.0.0.2          1   FULL/DR         00:00:35    10.1.12.2       GigabitEthernet0/0

R1# show ipv6 ospf neighbor
            OSPFv3 Router with ID (10.0.0.1) (Process ID 1)
Neighbor ID     Pri   State           Dead Time   Interface ID    Interface
10.0.0.2          1   FULL/DR         00:00:33    4               GigabitEthernet0/0
```

لاحظ أن جدول OSPFv3 لا يحتوي عمود عنوان IPv4، بل **Interface ID** للـ Neighbor، وأن `Neighbor ID` في الحالتين هو Router ID بصيغة IPv4.

**تذكرة عطل:** OSPFv2 بين R1 وR2 سليم، لكن `show ipv6 ospf neighbor` فارغ على R1. الفحص:

```text
R1# show ipv6 ospf interface GigabitEthernet0/0
GigabitEthernet0/0 is up, line protocol is up
  Link Local Address FE80::1, Interface ID 3
  Area 0, Process ID 1, Instance ID 0, Router ID 10.0.0.1
  Network Type BROADCAST, Cost: 1
  Timer intervals configured, Hello 10, Dead 40, Wait 40, Retransmit 5

R2# show ipv6 ospf interface GigabitEthernet0/0
  Area 0, Process ID 1, Instance ID 0, Router ID 10.0.0.2
  Network Type BROADCAST, Cost: 1
  Timer intervals configured, Hello 5, Dead 20, Wait 20, Retransmit 5
```

الـ Timers مختلفة على R2 (5/20). وفي OSPFv3 تُضبط بأمر مستقل عن OSPFv2 (`ipv6 ospf hello-interval`)، لذلك بقي OSPFv2 سليماً. الإصلاح على R2: `no ipv6 ospf hello-interval` و`no ipv6 ospf dead-interval` للعودة إلى الافتراضي.

#### الأخطاء الشائعة

- **رقم Area مختلف** أو **Timers مختلفة** على طرف واحد.
- **كتابة Wildcard Mask خاطئ** في أمر `network` فلا يُفعّل OSPFv2 على الـ Interface المقصودة.
- **جعل Interface تصل بين جهازي Router سلبيةً**، أو نسيان أن قائمة الـ Interfaces السلبية مستقلة في OSPFv3.
- **نسيان `ipv6 unicast-routing`** أو تفعيل OSPFv2 فقط على الـ Interface وتوقع ظهور OSPFv3 Neighbors.
- **عدم ضبط Router ID لـ OSPFv3** على Router بلا أي عنوان IPv4، فلا تبدأ العملية.
- **اختلاف الـ MTU** فيعلق الـ Adjacency في ExStart، و**الظن أن `2WAY/DROTHER` عطل**.

#### استكشاف الأعطال

1. افحص `show ip ospf neighbor` و`show ipv6 ospf neighbor`: غياب الـ Neighbor يعني أن Hello لا تصل أو تُرفض؛ التوقف في `INIT` يعني اتجاهاً واحداً؛ التوقف في `EXSTART/EXCHANGE` يشير إلى MTU.
2. افحص `show ip ospf interface <if>` و`show ipv6 ospf interface <if>` على الطرفين: قارن الـ Area والـ Timers ونوع الشبكة وحالة Passive.
3. استخدم `show ip protocols` و`show ipv6 protocols` لمراجعة الـ Interfaces والشبكات المفعلة والـ Interfaces السلبية.
4. نفّذ `ping` لعنوان الـ Neighbor (وفي IPv6 لعنوان Link-local مع الـ Interface)، وتأكد من أن قائمة تحكم لا تمنع البروتوكول 89 أو عناوين `224.0.0.5` و`FF02::5`.
5. في بيئة Lab: `debug ip ospf hello` و`debug ip ospf adj` (و`debug ipv6 ospf hello`) تُظهر سبب الرفض مثل عدم تطابق المعاملات.

#### نقاط مهمة للامتحان

- حالات الـ Adjacency: Down ← Init ← 2-Way ← ExStart ← Exchange ← Loading ← Full.
- شروط الـ Adjacency: تطابق الـ Area ومؤقتي Hello/Dead، وتطابق الشبكة والـ Mask في OSPFv2، وتفرّد الـ Router ID، وتطابق الـ MTU، وتوافق نوع الشبكة.
- تُرسل Hello كل 10 ثوانٍ ومؤقت Dead هو 40 ثانية على Ethernet وP2P، إلى `224.0.0.5` في OSPFv2 و`FF02::5` في OSPFv3.
- يُفعّل OSPFv3 على الـ Interface، ويستخدم عناوين Link-local للـ Neighbors والـ Next Hops، ويحتاج Router ID بطول 32 بت.
- رقم العملية محلي، والـ Interface السلبية تعلن شبكتها دون تكوين Adjacency.

#### أسئلة مراجعة

1. يظهر R2 في الـ Neighbor Table على R1 في الحالة `INIT` فقط. ما المعنى؟
   <details><summary>الإجابة</summary>يستقبل R1 رسائل Hello من R2، لكن R2 لا يذكر معرّف R1 فيها، أي إن Hello التي يرسلها R1 لا تصل إلى R2 أو تُرفض هناك. الاتصال في اتجاه واحد فعلياً (قائمة تحكم أو مشكلة في الطبقة الثانية في اتجاه واحد).</details>
2. على Link واحد عنوان R1 `10.1.12.1/30` وعنوان R2 `10.1.12.2/29`. هل يتكون Adjacency في OSPFv2؟ وماذا لو كان طرفا الـ Link في OSPFv3 يحملان IPv6 Prefixes مختلفة؟
   <details><summary>الإجابة</summary>في OSPFv2 لا، لأن الـ Mask في Hello مختلف على شبكة Broadcast. في OSPFv3 يتكون الـ Adjacency لأنه يعتمد على عناوين Link-local ولا يتحقق من تطابق الـ Prefix.</details>
3. فُعّل `ipv6 router ospf 1` على Router ليس عليه أي عنوان IPv4. ما المشكلة المتوقعة؟ وما الحل؟
   <details><summary>الإجابة</summary>لا يستطيع اختيار Router ID فلا تعمل العملية. الحل ضبط `router-id` يدوياً بصيغة IPv4 داخل `ipv6 router ospf 1`.</details>
4. علِق Neighbor بين `EXSTART` و`EXCHANGE`. ما أول ما تفحصه؟
   <details><summary>الإجابة</summary>الـ MTU على الـ Interface في الطرفين بـ `show interfaces` أو `show ip ospf interface`.</details>
5. لماذا يظهر الـ Neighbor في `show ipv6 ospf neighbor` بمعرّف مثل `10.0.0.2` مع أن البروتوكول لـ IPv6؟
   <details><summary>الإجابة</summary>لأن عمود Neighbor ID يعرض Router ID، وهو في OSPFv3 أيضاً رقم 32 بت يُكتب بصيغة IPv4، ولا علاقة له بعناوين IPv6.</details>
6. هل يجب أن يكون `router ospf 1` على R1 و`router ospf 1` على R2 بالرقم نفسه؟
   <details><summary>الإجابة</summary>لا، رقم العملية محلي ولا يُرسل في Hello.</details>

#### اللابات وبنك الأسئلة

- [Lab 10-01: OSPFv2 في Area واحدة](../../../ccna/10-ospf/labs/ccna-lab-10-01-single-area-ospfv2/README.md) — المستوى الأساسي.
- [Lab 10-02: نقطة إلى نقطة وOSPFv2 وOSPFv3 على الـ Interfaces](../../../ccna/10-ospf/labs/ccna-lab-10-02-ospf-p2p-and-ospfv3/README.md) — المستوى المتوسط.
- [Lab 16-03: أدوات الاستكشاف وIP SLA](../../../ccna/16-network-troubleshooting/labs/ccna-lab-16-03-tools-sla-ticketing/README.md) — المستوى المتوسط.
- [Lab 10-03: استكشاف أعطال OSPFv2 في الـ Area 0](../../../ccna/10-ospf/labs/ccna-lab-10-03-ospf-troubleshooting/README.md) — المستوى المتقدم.
- [Lab 10-04: قواعد Router ID وتكراره](../../../ccna/10-ospf/labs/ccna-lab-10-04-ospf-router-id-conflicts/README.md) — المستوى المتقدم.
- [Lab 13-03: البحث عن أعطال قوائم التحكم](../../../ccna/13-access-control-lists/labs/ccna-lab-13-03-acl-fault-hunt/README.md) — المستوى المتقدم.
- [Lab 16-01: استكشاف أعطال متعددة بمنهجية](../../../ccna/16-network-troubleshooting/labs/ccna-lab-16-01-multi-fault-troubleshooting/README.md) — المستوى المتقدم.
- [بنك أسئلة الموضوع 3.3.a في الإصدار 2.0](../../../questions/ccna-200-301-v2.0/3.3.a.yaml) (20 سؤالاً أصلياً، وتجده أيضاً في [محاكي الامتحان](../../../exam/index.html)). وللتدريب الإضافي من الإصدار 1.1: [بنك الإصدار 1.1 للموضوع 3.4.a](../../../questions/ccna-200-301-v1.1/3.4.a.yaml).
- أقسام مرتبطة: [الـ Adjacencies في كتاب v1.1](../ccna-200-301-v1.1/03-ip-connectivity.md#topic-3.4.a)، و[OSPF في كتاب ENCOR](../encor-350-401-v1.2/03-infrastructure.md#topic-3.2.b) للعمق الأكبر.
- [وحدة CCNA 10: OSPF](../../../ccna/10-ospf/README.md) للشرح الكامل بالإنجليزية.

<a id="topic-3.3.b"></a>
### 3.3.b — نوع الشبكة نقطة إلى نقطة في OSPFv2 وOSPFv3 (Point-to-point)

#### الشرح

لكل OSPF Interface **نوع شبكة (Network type)** يحدد كيف يتصرف البروتوكول عليها: هل ينتخب DR وBDR؟ وكيف يرسل Hello؟ وكم ينتظر قبل تكوين الـ Adjacency؟ النوعان المطلوبان في CCNA هما **Broadcast** (الموضوع التالي) و**Point-to-point**.

**النوع الافتراضي حسب الـ Interface:** الـ Ethernet Interfaces نوعها **BROADCAST** افتراضياً، لأن Ethernet وسط متعدد الوصول قد يضم عدة Routers. والـ Interfaces التسلسلية بـ HDLC Encapsulation أو PPP نوعها **POINT_TO_POINT** افتراضياً. والـ Loopback Interfaces نوعها **LOOPBACK**.

**خصائص نوع نقطة إلى نقطة:**

- **لا انتخاب لـ DR ولا BDR**، لأن الـ Link لا يربط إلا بين Neighbor واحد في كل طرف، فلا فائدة من Router مركزي.
- **لا مؤقت انتظار (Wait timer)**: على شبكة Broadcast ينتظر الـ Router حتى 40 ثانية (قيمة Dead) قبل الانتخاب، أما على P2P فينتقل الـ Adjacency إلى Full مباشرة، فيتقارب الـ Link أسرع.
- **لا LSA من النوع 2 (Network LSA)** لهذا الـ Link، فتصبح قاعدة البيانات أصغر وأبسط.
- تُرسل Hello إلى `224.0.0.5` (أو `FF02::5`) كل 10 ثوانٍ، ومؤقت Dead هو 40 ثانية افتراضياً، مثل Broadcast.
- في `show ip ospf neighbor` يظهر الدور شرطة: `FULL/  -`.

**لماذا نغير Ethernet إلى P2P؟** أغلب الـ Links بين الـ Routers اليوم من نوع Ethernet، وكثير منها Link بين جهازي Router فقط، مثل `10.1.12.0/30` بين R1 وR2. تركه على Broadcast يعني انتخاباً بلا فائدة، وتأخيراً في التقارب، وLSA إضافية. فيُضبط على الـ Interface في الطرفين:

- OSPFv2: `ip ospf network point-to-point`.
- OSPFv3: `ipv6 ospf network point-to-point`.

**عدم التطابق في نوع الشبكة:** إذا ضُبط طرف على P2P والآخر بقي Broadcast، فالـ Timers الافتراضية متساوية (10/40) فقد يتكون الـ Adjacency ويظهر Full، لكن الطرفين يصفان الـ Link في LSDB بطريقتين مختلفتين: أحدهما يتوقع DR ونوع LSA 2، والآخر لا. النتيجة أن SPF لا يجد الـ Link ثنائي الاتجاه، فتغيب مسارات أو تظهر ناقصة رغم أن الـ Adjacency يبدو سليماً. لذلك القاعدة: **غيّر نوع الشبكة على الطرفين معاً دائماً**. وهناك أنواع أخرى (NBMA وPoint-to-multipoint) خارج نطاق CCNA، ولها Timers افتراضية مختلفة (30/120) فتمنع الـ Adjacency عند خلطها مع P2P.

| الخاصية | Broadcast | Point-to-point |
|---|---|---|
| الافتراضي على | Ethernet | Serial (HDLC/PPP) |
| DR/BDR | نعم | لا |
| مؤقت Wait قبل Full | نعم (40 ثانية) | لا |
| Network LSA (النوع 2) | يولدها الـ DR | لا توجد |
| حالة الـ Neighbor في الجدول | `FULL/DR` أو `FULL/BDR` أو `2WAY/DROTHER` | `FULL/  -` |
| Hello / Dead | 10 / 40 | 10 / 40 |

```mermaid
flowchart LR
    R1["R1 Gi0/0<br/>10.1.12.1/30"] -- "رابط Ethernet بين راوترين فقط<br/>ip ospf network point-to-point على الطرفين" --- R2["R2 Gi0/0<br/>10.1.12.2/30"]
```

#### مثال عملي

قبل التغيير، الـ Link R1–R2 من نوع Broadcast (مخرجات تمثيلية):

```text
R1# show ip ospf interface GigabitEthernet0/0 | include Network Type|State
  Process ID 1, Router ID 10.0.0.1, Network Type BROADCAST, Cost: 1
  Transmit Delay is 1 sec, State BDR, Priority 1
R1# show ip ospf neighbor
Neighbor ID     Pri   State           Dead Time   Address         Interface
10.0.0.2          1   FULL/DR         00:00:37    10.1.12.2       GigabitEthernet0/0
```

التغيير على الطرفين لـ OSPFv2 وOSPFv3:

```text
R1(config)# interface GigabitEthernet0/0
R1(config-if)# ip ospf network point-to-point
R1(config-if)# ipv6 ospf network point-to-point
R2(config)# interface GigabitEthernet0/0
R2(config-if)# ip ospf network point-to-point
R2(config-if)# ipv6 ospf network point-to-point
```

بعد التغيير:

```text
R1# show ip ospf interface GigabitEthernet0/0 | include Network Type|State
  Process ID 1, Router ID 10.0.0.1, Network Type POINT_TO_POINT, Cost: 1
  Transmit Delay is 1 sec, State POINT_TO_POINT
R1# show ip ospf neighbor
Neighbor ID     Pri   State           Dead Time   Address         Interface
10.0.0.2          0   FULL/  -        00:00:39    10.1.12.2       GigabitEthernet0/0
R1# show ipv6 ospf neighbor
Neighbor ID     Pri   State           Dead Time   Interface ID    Interface
10.0.0.2          0   FULL/  -        00:00:34    3               GigabitEthernet0/0
```

لاحظ اختفاء DR/BDR، وظهور الأولوية 0 في عمود `Pri` لأنها لا تُستخدم على هذا النوع. وتغيير نوع الشبكة يعيد تكوين الـ Adjacency، فنفذه في نافذة صيانة.

**تذكرة عطل:** بعد أن غيّر مهندس R1 وحده إلى P2P، صار الـ Adjacency Full لكن شبكات R2 غابت عن جدول R1. وعند فحص `show ip ospf interface` على الطرفين ظهر `POINT_TO_POINT` على R1 و`BROADCAST` على R2. الإصلاح: الأمر نفسه على R2.

#### الأخطاء الشائعة

- **تغيير نوع الشبكة على طرف واحد** فيظهر Full مع مسارات مفقودة.
- **ضبط `ip ospf network point-to-point` ونسيان OSPFv3** أو العكس؛ لكل منهما أمره.
- **محاولة ضبط الأولوية للتحكم بالانتخاب على Link P2P**؛ لا انتخاب أصلاً.
- **استخدام P2P على شبكة Ethernet فيها أكثر من جهازي Router** (مثل VLAN تجمع ثلاثة Routers)، وهو غير صالح لأن P2P يفترض Neighbor واحداً.
- **الظن أن الشرطة في `FULL/  -` عطل**.

#### استكشاف الأعطال

1. قارن `Network Type` في `show ip ospf interface <if>` و`show ipv6 ospf interface <if>` على الطرفين.
2. إذا كان الـ Adjacency Full والمسارات ناقصة: اشتبه بعدم تطابق نوع الشبكة، وافحص `show ip ospf database` بحثاً عن Network LSA غير متوقعة.
3. إذا لم يتكون الـ Adjacency بعد تغيير النوع: قارن الـ Timers، فقد يكون النوع الآخر (مثل NBMA) بـ Timers مختلفة.
4. افحص `show ip ospf neighbor`: على P2P يجب ألا ترى DR أو BDR.

#### نقاط مهمة للامتحان

- نوع Ethernet هو Broadcast افتراضياً، ونوع التسلسلي بـ HDLC/PPP هو Point-to-point.
- نوع P2P لا ينتخب DR/BDR، ولا ينتظر Wait timer، ولا يولد LSA من النوع 2.
- الأمر `ip ospf network point-to-point` لـ OSPFv2 و`ipv6 ospf network point-to-point` لـ OSPFv3، على الطرفين.
- الحالة الطبيعية للـ Neighbor على P2P هي `FULL/  -`.
- عدم تطابق Broadcast وP2P قد يعطي Adjacency Full مع مسارات مفقودة.

#### أسئلة مراجعة

1. ما فائدتان لتغيير نوع Ethernet Link يصل بين جهازي Router فقط إلى Point-to-point؟
   <details><summary>الإجابة</summary>تقارب أسرع لأنه لا يوجد انتظار للانتخاب، وقاعدة بيانات أبسط لأنه لا يوجد DR ولا LSA من النوع 2.</details>
2. ما النوع الافتراضي لـ Serial Interface بـ Encapsulation HDLC؟
   <details><summary>الإجابة</summary>POINT_TO_POINT.</details>
3. الـ Adjacency بين R1 وR2 في الحالة Full، لكن شبكات R2 لا تظهر في جدول R1. على R1 `POINT_TO_POINT` وعلى R2 `BROADCAST`. ما الحل؟
   <details><summary>الإجابة</summary>توحيد نوع الشبكة على الطرفين، غالباً بضبط `ip ospf network point-to-point` على R2.</details>
4. ما الذي يظهر في عمود State لـ Neighbor على Link P2P سليم؟
   <details><summary>الإجابة</summary>`FULL/  -`، والشرطة تعني عدم وجود دور DR أو BDR.</details>
5. ضُبط `ip ospf network point-to-point` على R1 وR2، لكن الـ Adjacency في OSPFv3 ما زال يظهر `FULL/DR`. لماذا؟
   <details><summary>الإجابة</summary>لأن أمر OSPFv2 لا يؤثر في OSPFv3؛ يلزم `ipv6 ospf network point-to-point` على الـ Interface في الطرفين.</details>

#### اللابات وبنك الأسئلة

- [Lab 10-01: OSPFv2 في Area واحدة](../../../ccna/10-ospf/labs/ccna-lab-10-01-single-area-ospfv2/README.md) — المستوى الأساسي.
- [Lab 10-02: نوع الشبكة نقطة إلى نقطة مع OSPFv2 وOSPFv3](../../../ccna/10-ospf/labs/ccna-lab-10-02-ospf-p2p-and-ospfv3/README.md) — المستوى المتوسط.
- [Lab 10-03: استكشاف أعطال OSPFv2](../../../ccna/10-ospf/labs/ccna-lab-10-03-ospf-troubleshooting/README.md) — المستوى المتقدم.
- [بنك أسئلة الموضوع 3.3.b في الإصدار 2.0](../../../questions/ccna-200-301-v2.0/3.3.b.yaml) (20 سؤالاً أصلياً، وتجده أيضاً في [محاكي الامتحان](../../../exam/index.html)). وللتدريب الإضافي من الإصدار 1.1: [بنك الإصدار 1.1 للموضوع 3.4.b](../../../questions/ccna-200-301-v1.1/3.4.b.yaml).
- أقسام مرتبطة: [نقطة إلى نقطة في كتاب v1.1](../ccna-200-301-v1.1/03-ip-connectivity.md#topic-3.4.b) و[الـ Adjacency 3.3.a](#topic-3.3.a).
- [وحدة CCNA 10: OSPF](../../../ccna/10-ospf/README.md) للشرح الكامل بالإنجليزية.

<a id="topic-3.3.c"></a>
### 3.3.c — شبكة البث وانتخاب DR/BDR في OSPFv2 وOSPFv3 (Broadcast (DR/BDR selection))

#### الشرح

على شبكة **متعددة الوصول (Multi-access)** مثل Ethernet قد يجتمع عدة Routers في VLAN واحدة. لو كوّن كل Router Adjacency كاملاً مع كل الآخرين، لاحتجنا n(n−1)/2 علاقة Full، ولأغرق كل تغيير الشبكة بنسخ متكررة من الإعلان نفسه. لذلك يعرّف OSPF على النوع **Broadcast** دورين:

- **الموجّه المعيّن (Designated Router - DR):** نقطة مركزية. كل الـ Routers تكوّن Full معه، وهو يولّد **الـ LSA من النوع 2 (Network LSA)** التي تصف الشبكة المشتركة وأعضاءها.
- **الموجّه المعيّن الاحتياطي (Backup DR - BDR):** يكوّن Full مع الجميع أيضاً، ويراقب الـ DR بصمت، فإن سقط حل محله فور اكتشاف سقوطه (بانتهاء Dead أو سقوط الـ Interface) دون إعادة بناء العلاقات من الصفر.
- **البقية DROTHER:** تكوّن علاقات Full مع الـ DR والـ BDR فقط، وتبقى علاقاتها ببعضها في **2-Way**، وهذا طبيعي تماماً.

**عناوين الإرسال:** يرسل DROTHER تحديثاته إلى **AllDRouters** (`224.0.0.6` في OSPFv2 و`FF02::6` في OSPFv3)، فيستقبلها DR وBDR فقط. ثم يعيد الـ DR نشرها إلى **AllSPFRouters** (`224.0.0.5` و`FF02::5`)، أي إلى الجميع.

**قواعد الانتخاب:**

1. **أعلى أولوية (OSPF priority)** على الـ Interface تفوز. المدى 0–255، والافتراضي **1**.
2. عند التعادل يفوز **أعلى Router ID**.
3. الأولوية **0** تعني أن الـ Router لا يترشح إطلاقاً (DROTHER دائماً).
4. **الانتخاب غير استباقي (Non-preemptive):** إذا انضم لاحقاً Router بأولوية أعلى، لا يأخذ الدور. يبقى DR وBDR الحاليان حتى يسقط أحدهما. إذا سقط الـ DR يصعد الـ BDR إلى DR ويُنتخب BDR جديد، وإذا سقط الـ BDR يُنتخب BDR جديد فقط.
5. الانتخاب **لكل شبكة (لكل Interface)** لا لكل Router؛ قد يكون الـ Router نفسه DR على VLAN وDROTHER على أخرى.
6. عند الإقلاع ينتظر الـ Router **Wait timer** (يساوي Dead، أي 40 ثانية افتراضياً) ليسمع الـ Neighbors قبل أن يعلن نتيجة الانتخاب. لهذا يحدد **ترتيب الإقلاع** في الواقع من يفوز، لا الأولوية وحدها.

**الأوامر:** `ip ospf priority <0-255>` لـ OSPFv2 و`ipv6 ospf priority <0-255>` لـ OSPFv3 على الـ Interface. وتغيير الأولوية لا يُسقط الـ DR الحالي؛ لفرض انتخاب جديد يلزم إعادة تشغيل عملية OSPF (`clear ip ospf process`) على الـ Routers المعنية أو إعادة تكوين الـ Adjacency، وذلك في نافذة صيانة.

**مثال حسابي:** خمسة Routers على VLAN واحدة. دون DR: 5×4/2 = 10 علاقات Full. مع DR وBDR: كل DROTHER من الثلاثة له علاقتان (مع DR وBDR)، إضافة إلى علاقة DR–BDR، أي 3×2+1 = 7 علاقات Full، و3 علاقات 2-Way بين الـ DROTHERs. القاعدة العامة 2n−3 علاقة Full. والفرق يكبر مع زيادة n.

```mermaid
flowchart TB
    SW["VLAN 123 — 10.1.123.0/24"]
    R1["R1 — أولوية 1، RID 10.0.0.1<br/>DROTHER"] --- SW
    R2["R2 — أولوية 0، RID 10.0.0.2<br/>DROTHER دائماً"] --- SW
    R3["R3 — أولوية 50، RID 10.0.0.3<br/>BDR"] --- SW
    R4["R4 — أولوية 100، RID 10.0.0.4<br/>DR"] --- SW
```

#### مثال عملي

أربعة Routers على `10.1.123.0/24` و`2001:db8:123::/64`. نريد R4 هو الـ DR وR3 هو الـ BDR، وR2 لا يترشح أبداً لأنه Router صغير:

```text
R4(config-if)# ip ospf priority 100
R4(config-if)# ipv6 ospf priority 100
R3(config-if)# ip ospf priority 50
R3(config-if)# ipv6 ospf priority 50
R2(config-if)# ip ospf priority 0
R2(config-if)# ipv6 ospf priority 0
```

على R1 (أولوية 1 افتراضياً) بعد الانتخاب (مخرجات تمثيلية):

```text
R1# show ip ospf neighbor
Neighbor ID     Pri   State           Dead Time   Address         Interface
10.0.0.2          0   2WAY/DROTHER    00:00:34    10.1.123.2      GigabitEthernet0/0
10.0.0.3         50   FULL/BDR        00:00:31    10.1.123.3      GigabitEthernet0/0
10.0.0.4        100   FULL/DR         00:00:38    10.1.123.4      GigabitEthernet0/0

R1# show ip ospf interface GigabitEthernet0/0 | include State|Designated|Backup
  Transmit Delay is 1 sec, State DROTHER, Priority 1
  Designated Router (ID) 10.0.0.4, Interface address 10.1.123.4
  Backup Designated router (ID) 10.0.0.3, Interface address 10.1.123.3
```

القراءة: R1 في Full مع DR وBDR، وفي 2WAY مع R2 لأن كليهما DROTHER. وفي OSPFv3 تظهر النتيجة نفسها بـ `show ipv6 ospf neighbor`، لأن الأولويات ضُبطت لكل بروتوكول على حدة.

**سيناريو تفسير:** أُعيد تشغيل R4 (الـ DR). ماذا يحدث؟

| الخطوة | النتيجة |
|---|---|
| سقوط R4 | يصبح R3 (الـ BDR) هو الـ DR فوراً |
| انتخاب BDR جديد بين R1 (أولوية 1) وR2 (أولوية 0) | يصبح R1 هو الـ BDR، ولا يترشح R2 |
| عودة R4 بأولوية 100 | يبقى DROTHER؛ الانتخاب غير استباقي |
| لاستعادة التصميم | `clear ip ospf process` على R3 ثم R1 في نافذة صيانة |

#### الأخطاء الشائعة

- **توقع أن الـ Router صاحب الأولوية الأعلى يأخذ الدور فور ضبطها**؛ الانتخاب غير استباقي.
- **اعتبار `2WAY/DROTHER` عطلاً** ومحاولة إصلاحه.
- **ضبط الأولوية 0 على كل الـ Routers** فلا يُنتخب DR، فلا تتكون علاقات Full ولا تُتبادل المسارات على تلك الشبكة.
- **ضبط الأولوية لـ OSPFv2 فقط** وتوقع النتيجة نفسها في OSPFv3.
- **الخلط بين أولوية الـ Interface وRouter ID**؛ الأولوية أولاً، وRID عند التعادل فقط.
- **نسيان أن DR يُنتخب لكل شبكة** لا لكل Router.

#### استكشاف الأعطال

1. افحص `show ip ospf neighbor` و`show ipv6 ospf neighbor`: من DR ومن BDR؟ وهل علاقاتك معهما Full؟
2. افحص `show ip ospf interface <if>`: أولوية الـ Interface وحالتها وعناوين DR وBDR.
3. إذا كانت كل العلاقات `2WAY`: هل الأولوية 0 على كل الـ Routers؟ عندها لا DR، فلا Full.
4. إذا لم يكن DR هو المتوقع: راجع ترتيب الإقلاع والطبيعة غير الاستباقية قبل الشك في الإعداد.
5. استخدم `show ip ospf database network` لرؤية Network LSA التي يولدها الـ DR وأعضاء الشبكة فيها.

#### نقاط مهمة للامتحان

- الأولوية الافتراضية 1، والمدى 0–255، والأعلى يفوز، ثم أعلى Router ID.
- الأولوية 0 تمنع الترشح، والانتخاب غير استباقي.
- الـ DROTHERs تبقى في 2-Way فيما بينها، وفي Full مع الـ DR والـ BDR فقط.
- عنوان AllSPFRouters هو `224.0.0.5` / `FF02::5`، وعنوان AllDRouters هو `224.0.0.6` / `FF02::6`.
- الـ DR يولد الـ LSA من النوع 2، ونوع Broadcast هو الافتراضي على Ethernet.

#### أسئلة مراجعة

1. ثلاثة Routers بالأولوية الافتراضية وRouter IDs هي `10.0.0.1` و`10.0.0.2` و`10.0.0.3` أقلعت معاً. من DR ومن BDR؟
   <details><summary>الإجابة</summary>عند تعادل الأولويات يفوز أعلى RID: `10.0.0.3` هو DR و`10.0.0.2` هو BDR.</details>
2. أُضيف Router رابع بأولوية 200 إلى الشبكة السابقة. ما دوره؟
   <details><summary>الإجابة</summary>يبقى DROTHER، لأن الانتخاب غير استباقي؛ لا يصبح DR إلا إذا سقط DR وBDR أو أُعيد الانتخاب.</details>
3. كم علاقة Full تتكون على شبكة Broadcast فيها ستة Routers، مع DR وBDR؟
   <details><summary>الإجابة</summary>2×6−3 = 9: أربعة DROTHERs لكل منها علاقتان (8) إضافة إلى علاقة DR–BDR.</details>
4. كل الـ Neighbors على شبكة Ethernet عالقة في `2WAY/DROTHER` ولا تُتبادل أي مسارات. ما السبب المرجح؟
   <details><summary>الإجابة</summary>الأولوية 0 مضبوطة على كل الـ Interfaces، فلا يوجد DR ولا BDR، فلا تتكون أي علاقة Full.</details>
5. إلى أي عنوان يرسل DROTHER Router تحديث LSU في OSPFv3؟
   <details><summary>الإجابة</summary>إلى `FF02::6` (AllDRouters)، فيستقبله DR وBDR، ثم يعيد DR نشره إلى `FF02::5`.</details>

#### اللابات وبنك الأسئلة

- [Lab 10-01: OSPFv2 في Area واحدة مع انتخاب DR/BDR](../../../ccna/10-ospf/labs/ccna-lab-10-01-single-area-ospfv2/README.md) — المستوى الأساسي.
- [Lab 10-02: نقطة إلى نقطة وOSPFv3](../../../ccna/10-ospf/labs/ccna-lab-10-02-ospf-p2p-and-ospfv3/README.md) — المستوى المتوسط.
- [Lab 10-03: استكشاف أعطال OSPFv2 والـ Neighbors وDR/BDR](../../../ccna/10-ospf/labs/ccna-lab-10-03-ospf-troubleshooting/README.md) — المستوى المتقدم.
- [بنك أسئلة الموضوع 3.3.c في الإصدار 2.0](../../../questions/ccna-200-301-v2.0/3.3.c.yaml) (20 سؤالاً أصلياً، وتجده أيضاً في [محاكي الامتحان](../../../exam/index.html)). وللتدريب الإضافي من الإصدار 1.1: [بنك الإصدار 1.1 للموضوع 3.4.c](../../../questions/ccna-200-301-v1.1/3.4.c.yaml).
- أقسام مرتبطة: [انتخاب DR/BDR في كتاب v1.1](../ccna-200-301-v1.1/03-ip-connectivity.md#topic-3.4.c) و[نوع P2P 3.3.b](#topic-3.3.b).
- [وحدة CCNA 10: OSPF](../../../ccna/10-ospf/README.md) للشرح الكامل بالإنجليزية.

<a id="topic-3.3.d"></a>
### 3.3.d — معرّف الراوتر في OSPFv2 وOSPFv3 (Router ID)

#### الشرح

**معرّف الـ Router (Router ID - RID)** رقم بطول **32 بت** يُكتب بصيغة عنوان IPv4 العشرية، ويعرّف الـ Router داخل نطاق OSPF بشكل فريد. يظهر في كل رسالة Hello، وفي عمود `Neighbor ID`، وفي كل LSA يولدها الـ Router بوصفه **المعلن (Advertising Router)**، ويُستخدم لكسر التعادل في انتخاب DR/BDR وفي تحديد Master في ExStart. المهم أنه **معرّف وليس عنواناً**: لا يلزم أن يكون قابلاً للوصول أو أن يكون معلناً، وإن كان الأفضل عملياً أن يطابق عنوان Loopback0.

**ترتيب اختيار RID في IOS (عند بدء العملية):**

1. القيمة المضبوطة يدوياً بالأمر `router-id` داخل `router ospf` (أو `ipv6 router ospf`).
2. وإلا: **أعلى عنوان IPv4 على Loopback Interface** في حالة up.
3. وإلا: **أعلى عنوان IPv4 على Interface فعلية** في حالة up.

**الثبات:** يُختار RID عند بدء العملية ولا يتغير تلقائياً بعد ذلك، حتى لو أُضيف Loopback بعنوان أعلى أو حُذف العنوان الذي أُخذ منه. لتطبيق RID جديد يجب إعادة تشغيل العملية: `clear ip ospf process` (يسأل تأكيداً)، أو `clear ipv6 ospf process` لـ OSPFv3، أو إعادة تشغيل الـ Router. وإعادة تشغيل العملية تُسقط كل الـ Neighbors مؤقتاً، فتُنفذ في نافذة صيانة.

**OSPFv3 والـ RID:** رغم أن OSPFv3 يوجه IPv6، فإن RID فيه ما زال 32 بت بصيغة IPv4، ويُختار بالقواعد نفسها من **عناوين IPv4** على الـ Router. فإذا كان الـ Router يعمل بـ IPv6 فقط ولا يملك أي عنوان IPv4، لا يجد ما يختاره، فترفض العملية العمل وتُسجل رسالة تطلب ضبط RID يدوياً، مثل `%OSPFv3-4-NORTRID: ... could not pick a router-id, please configure manually`. والحل `router-id 10.0.0.x` داخل `ipv6 router ospf`.

**تكرار الـ RID:** إذا حمل جهازا Router الـ RID نفسه:

- **على Link مباشر بينهما:** لا يتكون الـ Adjacency، ويسجل الـ Router رسالة تفيد اكتشاف Router ID مكرر من الـ Neighbor على Interface معينة.
- **في الـ Area نفسها دون Adjacency مباشر:** كل منهما يولد LSA من النوع 1 بالمعرّف نفسه، فيعتبر الآخرون أن LSA الأحدث تستبدل الأقدم، فتتقلب قاعدة البيانات وتتأرجح المسارات وتختفي شبكات أحد الجهازين، مع رسائل سجل متكررة.

**الممارسة الجيدة:** ضبط RID يدوياً دائماً، بقيمة تساوي عنوان Loopback0، ووفق معيار موثق، وللعمليتين OSPFv2 وOSPFv3 بالقيمة نفسها. هكذا يسهل قراءة الجداول ومطابقة الـ LSDB بالـ Routers.

```mermaid
flowchart TD
    A["بدء عملية OSPF"] --> B{"router-id مضبوط يدوياً؟"}
    B -- "نعم" --> R1["استخدمه"]
    B -- "لا" --> C{"يوجد Loopback بعنوان IPv4 وهو up؟"}
    C -- "نعم" --> R2["أعلى عنوان Loopback"]
    C -- "لا" --> D{"يوجد واجهة فعلية بعنوان IPv4 وهي up؟"}
    D -- "نعم" --> R3["أعلى عنوان واجهة فعلية"]
    D -- "لا" --> X["لا RID: العملية لا تعمل حتى يُضبط يدوياً"]
```

#### مثال عملي

**التنبؤ بالـ RID:** الـ Router R5 عليه الـ Interfaces التالية، ولم يُضبط `router-id`:

| الـ Interface | العنوان | الحالة |
|---|---|---|
| Loopback0 | `10.0.0.5` | up |
| Loopback1 | `10.255.0.5` | administratively down |
| GigabitEthernet0/0 | `192.168.50.1` | up |
| GigabitEthernet0/1 | `10.1.25.2` | up |

الـ RID هو `10.0.0.5`: القاعدة الثانية تسبق الثالثة، فالـ Loopback يفوز رغم أن `192.168.50.1` أعلى، وLoopback1 مستبعد لأنه down.

**تذكرة عطل — تكرار الـ RID:** بعد نسخ إعداد R3 إلى Router جديد R6 ونسيان تعديله، ظهر في سجل R2 (مخرجات تمثيلية):

```text
%OSPF-4-DUP_RTRID_NBR: OSPF detected duplicate router-id 10.0.0.3 from 10.1.26.6 on interface GigabitEthernet0/2
R2# show ip ospf neighbor
Neighbor ID     Pri   State           Dead Time   Address         Interface
10.0.0.3          0   FULL/  -        00:00:36    10.1.23.3       GigabitEthernet0/1
```

لا يظهر R6 كـ Neighbor لدى R2. الإصلاح على R6:

```text
R6(config)# router ospf 1
R6(config-router)# router-id 10.0.0.6
% OSPF: Reload or use "clear ip ospf process" command, for this to take effect
R6# clear ip ospf process
Reset ALL OSPF processes? [no]: yes
R6# show ip protocols | include Router ID
  Router ID 10.0.0.6
```

لاحظ الرسالة التي تذكّر بأن الـ RID الجديد لا يُطبق دون إعادة تشغيل العملية. والتحقق لـ OSPFv3 بـ `show ipv6 ospf | include ID` أو `show ipv6 protocols`.

#### الأخطاء الشائعة

- **تغيير `router-id` دون `clear ip ospf process`** والظن أنه طُبق.
- **نسخ إعداد Router إلى آخر** مع سطر `router-id` نفسه.
- **تشغيل Router بـ IPv6 فقط دون RID يدوي لـ OSPFv3**.
- **الظن أن RID يجب أن يكون قابلاً للوصول** أو أنه عنوان الـ Interface التي تكوّن الـ Adjacency.
- **توقع تغير RID تلقائياً** بعد إضافة Loopback أعلى.
- **نسيان أن Loopback في حالة down لا يُحتسب**.

#### استكشاف الأعطال

1. افحص `show ip protocols` و`show ip ospf` (والمقابلَين لـ IPv6): ما الـ RID الحالي لكل عملية؟
2. ابحث في السجل عن رسائل تكرار الـ RID: `show logging | include DUP_RTRID`.
3. استخدم `show ip ospf database router` لرؤية الـ LSAs من النوع 1 والمعلن لكل منها؛ وجود LSA تتغير باستمرار لمعرّف واحد علامة تكرار في الـ Area.
4. بعد أي تعديل: `clear ip ospf process` و`clear ipv6 ospf process` في نافذة صيانة، ثم تحقق من الـ Neighbors.

#### نقاط مهمة للامتحان

- ترتيب الاختيار: `router-id` يدوي، ثم أعلى IPv4 على Loopback في حالة up، ثم أعلى IPv4 على Interface فعلية في حالة up.
- الـ RID بطول 32 بت بصيغة IPv4 في OSPFv2 وOSPFv3 معاً.
- الـ RID الجديد لا يُطبق إلا بعد `clear ip ospf process` أو إعادة التشغيل.
- يجب أن يكون الـ RID فريداً؛ التكرار على Link مباشر يمنع الـ Adjacency.
- يحتاج الـ Router الذي لا يملك أي عنوان IPv4 إلى RID يدوي ليعمل OSPFv3.

#### أسئلة مراجعة

1. على Router عنوان Loopback0 هو `172.16.0.1`، وعنوان الـ Interface Gi0/0 هو `192.168.1.1`، وكلاهما up، ولا يوجد `router-id`. ما الـ RID؟
   <details><summary>الإجابة</summary>`172.16.0.1`، لأن الـ Loopback يسبق الـ Interfaces الفعلية مهما كان عنوانها أعلى.</details>
2. أُضيف Loopback1 بعنوان `10.255.255.1` إلى Router يعمل منذ شهر بـ RID `10.0.0.1` مأخوذ من Loopback0. هل يتغير RID؟
   <details><summary>الإجابة</summary>لا، ما دام لم يُعد تشغيل العملية. وعند إعادة تشغيلها يصبح `10.255.255.1` لأنه أعلى عنوان Loopback، ما لم يُضبط `router-id` يدوياً.</details>
3. ما الذي تراه إذا حمل جهازا Router متجاوران الـ RID نفسه؟
   <details><summary>الإجابة</summary>لا يتكون الـ Adjacency بينهما، ويسجل الـ Router رسالة تفيد اكتشاف Router ID مكرر من الـ Neighbor على الـ Interface.</details>
4. ما الأمر الذي يطبق RID جديداً دون إعادة تشغيل الـ Router؟ ولماذا يُنفذ في نافذة صيانة؟
   <details><summary>الإجابة</summary>`clear ip ospf process` (و`clear ipv6 ospf process` لـ OSPFv3). لأنه يُسقط كل علاقات الـ Neighbors ويعيد بناءها، فتنقطع الحركة لحظياً.</details>
5. لماذا يُنصح بأن يساوي الـ RID عنوان Loopback0؟
   <details><summary>الإجابة</summary>لأنه ثابت لا يسقط مع الـ Interfaces الفعلية، ولأنه يسهل مطابقة Neighbor ID والمعلن في LSDB بالـ Router الحقيقي عند الاستكشاف.</details>

#### اللابات وبنك الأسئلة

- [Lab 10-01: OSPFv2 في Area واحدة](../../../ccna/10-ospf/labs/ccna-lab-10-01-single-area-ospfv2/README.md) — المستوى الأساسي.
- [Lab 10-02: نقطة إلى نقطة وOSPFv3 مع RID يدوي](../../../ccna/10-ospf/labs/ccna-lab-10-02-ospf-p2p-and-ospfv3/README.md) — المستوى المتوسط.
- [Lab 10-04: قواعد اختيار Router ID وتكراره وRouter يعمل بـ IPv6 فقط](../../../ccna/10-ospf/labs/ccna-lab-10-04-ospf-router-id-conflicts/README.md) — المستوى المتقدم.
- [بنك أسئلة الموضوع 3.3.d في الإصدار 2.0](../../../questions/ccna-200-301-v2.0/3.3.d.yaml) (20 سؤالاً أصلياً، وتجده أيضاً في [محاكي الامتحان](../../../exam/index.html)). وللتدريب الإضافي من الإصدار 1.1: [بنك الإصدار 1.1 للموضوع 3.4.d](../../../questions/ccna-200-301-v1.1/3.4.d.yaml).
- أقسام مرتبطة: [معرّف الـ Router في كتاب v1.1](../ccna-200-301-v1.1/03-ip-connectivity.md#topic-3.4.d) و[الـ Adjacency 3.3.a](#topic-3.3.a).
- [وحدة CCNA 10: OSPF](../../../ccna/10-ospf/README.md) للشرح الكامل بالإنجليزية.

<a id="topic-3.4"></a>
### 3.4 — تفسير الحالة التشغيلية لبروتوكولات التكرار في البوابة الأولى HSRP وVRRP (Interpret the operational status of First Hop Redundancy Protocols (HSRP and VRRP))

#### الشرح

في الإصدار 1.1 كان المطلوب «وصف» بروتوكولات FHRP. أما في الإصدار 2.0 فالمطلوب **تفسير الحالة التشغيلية (Interpret the operational status)** لاثنين منها فقط: **HSRP** و**VRRP**، وخرج GLBP من النص. أي إنك ستُعطى مخرجات `show standby` أو `show vrrp` أو رسائل سجل، ويُطلب منك أن تقول: من هو الـ Gateway الفعلي الآن؟ لماذا لم يتحول الدور؟ لماذا يوجد جهازا Router نشطان؟ ماذا سيحدث لو سقط Link ما؟

**الفكرة باختصار:** كل جهاز مستخدم يعرف **Default Gateway** واحداً. نضع جهازي Router أو أكثر على الشبكة، ونجعلها تتشارك **عنوان IP افتراضياً (Virtual IP - VIP)** و**عنوان MAC افتراضياً (Virtual MAC)**. تستخدم الأجهزة الـ VIP بوصفه Gateway، وRouter واحد فقط يرد على طلبات ARP الخاصة به ويمرر الحركة. إذا سقط، يتولى Router آخر العنوانين نفسيهما خلال ثوانٍ، ويرسل **ARP مجانياً (Gratuitous ARP)** لتحدّث الـ Switches جداول MAC لديها، فلا تشعر الأجهزة بشيء.

**HSRP (Hot Standby Router Protocol)** — خاص بـ Cisco:

- الأدوار: **Active** يمرر، و**Standby** جاهز ليحل محله، والبقية في **Listen**.
- **الحالات (States):** `Initial` (Init: البروتوكول لم يبدأ بعد، مثل Interface down أو إعداد ناقص) ← `Learn` (لا يعرف الـ VIP لأنه لم يُضبط محلياً ولم يسمع Hello من Active) ← `Listen` (يعرف الـ VIP ويستمع، وليس Active ولا Standby) ← `Speak` (يرسل Hello ويشارك في الانتخاب) ← `Standby` ← `Active`. الحالتان المستقرتان الطبيعيتان هما Active وStandby (وListen للـ Router الثالث فأكثر)؛ أما Init وLearn وSpeak فإن طالت فهي علامة مشكلة.
- **الانتخاب:** أعلى **أولوية (Priority)** تفوز، والافتراضي **100** (المدى 0–255)، وعند التعادل أعلى عنوان IP على الـ Interface.
- **الاستباق (Preemption) معطل افتراضياً:** الـ Router صاحب الأولوية الأعلى لا يستعيد دور Active بعد عودته إلا مع `standby <group> preempt`.
- **الـ Timers:** Hello كل **3 ثوانٍ**، وHold **10 ثوانٍ**؛ إذا لم يسمع الـ Standby من الـ Active طوال مدة Hold يتولى الدور.
- **الإصداران:** v1 للمجموعات 0–255، يرسل إلى `224.0.0.2`، وعنوانه الافتراضي `0000.0c07.acXX`. وv2 للمجموعات 0–4095، يرسل إلى `224.0.0.102`، وعنوانه الافتراضي `0000.0c9f.fXXX`، ويدعم IPv6. وكلاهما على **UDP 1985**. الإصداران **غير متوافقين**: إذا اختلف الإصدار بين جهازي Router فلن يسمع أحدهما الآخر.

**VRRP (Virtual Router Redundancy Protocol)** — معيار مفتوح من IETF، والإصدار 3 (RFC 5798) يدعم IPv4 وIPv6:

- الأدوار: **Master** يمرر، و**Backup** للبقية.
- **الحالات:** `Initialize` ← `Backup` ← `Master`.
- الأولوية الافتراضية **100**، والمالك الحقيقي للعنوان (**Owner**، حين يكون الـ VIP هو عنوان واجهته نفسها) أولويته **255** ويصبح Master دائماً.
- **الاستباق مفعّل افتراضياً.**
- الـ Master وحده يرسل **إعلانات (Advertisements)** كل **ثانية** افتراضياً، إلى `224.0.0.18` في IPv4، برقم بروتوكول IP **112** (لا UDP).
- العنوان الافتراضي `0000.5e00.01XX` لـ IPv4، حيث XX رقم المجموعة بالست عشري.
- **Master Down Interval:** المدة التي ينتظرها الـ Backup قبل أن يتولى الدور، وتساوي 3 × فترة الإعلان + **Skew time**، والـ Skew يقل كلما زادت الأولوية حتى يتولى صاحب الأولوية الأعلى أولاً. مع فترة ثانية وأولوية 100: 3 + (256−100)/256 ≈ **3.609 ثانية**.

**التتبع (Object tracking):** في البروتوكولين يمكن ربط المجموعة بكائن تتبع، مثل حالة الـ Link نحو الإنترنت، فإذا سقط **تنخفض الأولوية** بمقدار `decrement`. لكن خفض الأولوية وحده لا ينقل الدور؛ يجب أن يكون **الاستباق مفعلاً على الـ Router الآخر** حتى يأخذ الدور حين تصبح أولويته أعلى. وهذا افتراضي في VRRP ويحتاج إعداداً في HSRP.

| البند | HSRP | VRRP |
|---|---|---|
| المعيار | خاص بـ Cisco | مفتوح (IETF) |
| الأدوار | Active / Standby / Listen | Master / Backup |
| الحالات | Init، Learn، Listen، Speak، Standby، Active | Initialize، Backup، Master |
| الأولوية الافتراضية | 100 | 100 (والمالك 255) |
| الاستباق افتراضياً | معطل | مفعّل |
| الـ Timers الافتراضية | Hello 3 ث، Hold 10 ث | إعلان كل 1 ث، Master Down نحو 3.6 ث |
| العنوان المتعدد | v1 `224.0.0.2`، v2 `224.0.0.102` | `224.0.0.18` |
| النقل | UDP 1985 | بروتوكول IP 112 |
| الـ Virtual MAC | v1 `0000.0c07.acXX`، v2 `0000.0c9f.fXXX` | `0000.5e00.01XX` |
| أمر العرض | `show standby [brief]` | `show vrrp [brief]` |

```mermaid
flowchart TD
    A["مخرجات show standby / show vrrp"] --> B{"كم راوتراً Active/Master في المجموعة؟"}
    B -- "اثنان" --> C["لا يسمع أحدهما الآخر: VLAN أو رقم مجموعة أو إصدار أو ACL"]
    B -- "واحد" --> D{"هو الراوتر المقصود في التصميم؟"}
    D -- "نعم" --> E["سليم؛ تحقق من وجود Standby/Backup"]
    D -- "لا" --> F{"أولوية المقصود الحالية أعلى؟"}
    F -- "لا" --> G["التتبع خفّضها: Priority X (configured Y)"]
    F -- "نعم" --> H["الاستباق غير مفعل على المقصود (HSRP غالباً)"]
```

#### مثال عملي

**التصميم:** R1 (`192.168.10.2`) وR2 (`192.168.10.3`) بوابتان للشبكة `192.168.10.0/24`، والـ VIP هو `192.168.10.1`، بـ HSRPv2 المجموعة 10. وأولوية R1 هي 110 مع الاستباق، ويتتبع رابطه نحو الإنترنت بخفض 20.

```text
R1(config)# track 1 interface GigabitEthernet0/3 line-protocol
R1(config)# interface GigabitEthernet0/2
R1(config-if)# standby version 2
R1(config-if)# standby 10 ip 192.168.10.1
R1(config-if)# standby 10 priority 110
R1(config-if)# standby 10 preempt
R1(config-if)# standby 10 track 1 decrement 20
```

**المشهد 1 — الوضع الطبيعي (مخرجات تمثيلية):**

```text
R1# show standby brief
                     P indicates configured to preempt.
                     |
Interface   Grp  Pri P State   Active          Standby         Virtual IP
Gi0/2       10   110 P Active  local           192.168.10.3    192.168.10.1
```

القراءة: `Pri 110` أولوية R1 الحالية، و`P` الاستباق مفعل، و`Active local` أي R1 نفسه هو الـ Gateway، والاحتياطي `192.168.10.3`. والعنوان الافتراضي في v2 للمجموعة 10 هو `0000.0c9f.f00a` لأن 10 بالست عشري `a`.

**المشهد 2 — سقط الـ Link من R1 نحو الإنترنت:**

```text
R1# show standby GigabitEthernet0/2 10
GigabitEthernet0/2 - Group 10 (version 2)
  State is Active
    3 state changes, last state change 00:41:07
  Virtual IP address is 192.168.10.1
  Active virtual MAC address is 0000.0c9f.f00a (MAC In Use)
  Hello time 3 sec, hold time 10 sec
  Preemption enabled
  Active router is local
  Standby router is 192.168.10.3, priority 100 (expires in 9.104 sec)
  Priority 90 (configured 110)
    Track object 1 state Down decrement 20
```

التفسير: الأولوية الحالية 90 (110 − 20) أقل من 100 عند R2، ومع ذلك **R1 ما زال Active**. السبب أن R2 لم يُضبط عليه `standby 10 preempt`، فلا يأخذ الدور بسبب الأولوية وحدها. والنتيجة أن المستخدمين يرسلون حركتهم إلى R1 الذي فقد مخرجه. الإصلاح: `standby 10 preempt` على R2، فيصبح Active فوراً.

**المشهد 3 — جهازا Router في حالة Active:**

```text
R1# show standby brief
Interface   Grp  Pri P State   Active          Standby         Virtual IP
Gi0/2       10   110 P Active  local           unknown         192.168.10.1
R2# show standby brief
Interface   Grp  Pri P State   Active          Standby         Virtual IP
Gi0/2       10   100   Active  local           unknown         192.168.10.1
```

ظهور `Standby unknown` على الاثنين يعني أن أحدهما لا يسمع Hello الآخر. افحص `show standby` على الاثنين: إن ظهر `(version 2)` على أحدهما و`(version 1)` على الآخر فهذا هو السبب، لأن رسائل v1 تذهب إلى `224.0.0.2` ورسائل v2 إلى `224.0.0.102`. أسباب أخرى: VLAN مختلفة على الـ Ports في الـ Switch، أو رقم مجموعة مختلف، أو قائمة تحكم تمنع UDP 1985.

**المشهد 4 — VRRPv3 على IOS XE** للشبكة `10.0.20.0/24`:

```text
R1(config)# fhrp version vrrp v3
R1(config)# interface GigabitEthernet0/0.20
R1(config-if)# vrrp 20 address-family ipv4
R1(config-if-vrrp)# address 10.0.20.1 primary
R1(config-if-vrrp)# priority 120

R2# show vrrp brief
  Interface          Grp  A-F Pri  Time Own Pre State   Master addr/Group addr
  Gi0/0.20            20 IPv4 100  3609  N   Y  BACKUP  10.0.20.2 10.0.20.1
```

القراءة: R2 في حالة `BACKUP`، أولويته 100، و`Pre Y` أي الاستباق مفعل (افتراضي في VRRP)، و`Own N` أي ليس مالك العنوان، والـ Master هو `10.0.20.2` (R1)، والـ VIP `10.0.20.1`. والعمود `Time` هنا 3609 ميلي ثانية: Master Down Interval لأولوية 100 مع إعلان كل ثانية. والـ Virtual MAC للمجموعة 20 هو `0000.5e00.0114` لأن 20 بالست عشري `14`.

**رسائل السجل** تخبرك بالتسلسل: في HSRP رسالة مثل `%HSRP-5-STATECHANGE: GigabitEthernet0/2 Grp 10 state Standby -> Active`، وفي VRRP رسالة تغير حالة مماثلة من Backup إلى Master.

#### الأخطاء الشائعة

- **ضبط الـ Gateway على الأجهزة بالعنوان الحقيقي لأحد الـ Routers** بدل الـ VIP، فيضيع التكرار.
- **إصدار HSRP أو رقم مجموعة مختلف** على الجهازين، فيصبح كلاهما Active.
- **نسيان `preempt` في HSRP** وتوقع عودة الـ Router الأقوى إلى دوره.
- **التتبع على Router والاستباق غائب على الآخر**، فلا يحدث التحويل رغم خفض الأولوية.
- **الخلط بين الأسماء:** Active/Standby في HSRP وMaster/Backup في VRRP.
- **الظن أن FHRP يكتشف سقوط الـ Link الخارجي تلقائياً**؛ يكتشف سقوط الـ Router أو الـ Interface المحلية لديه فقط، والباقي بالتتبع.
- **اعتبار حالة Listen عطلاً** على Router ثالث في مجموعة HSRP.

#### استكشاف الأعطال

1. نفّذ `show standby brief` أو `show vrrp brief` على **كل** الـ Routers في المجموعة: هل يوجد Active/Master واحد فقط؟ وهل الـ VIP متطابق؟
2. افحص `show standby` أو `show vrrp` بالتفصيل: الإصدار، والأولوية الحالية مقابل المضبوطة (`Priority X (configured Y)`)، وحالة الاستباق، وحالة كائن التتبع.
3. استخدم `show track` لمعرفة حالة الكائنات المتتبعة.
4. على جهاز مستخدم: الـ Gateway (`ipconfig` أو `ip route`) وARP للـ Gateway؛ يجب أن يعطي العنوان الافتراضي مثل `0000.0c9f.f00a` أو `0000.5e00.0114`.
5. على الـ Switch: `show mac address-table address <MAC الافتراضي>` يجب أن يُظهر الـ Port المتصل بالـ Router النشط فقط.
6. اختبار تحويل في نافذة صيانة: ping مستمر من جهاز مستخدم وإسقاط الـ Interface في الـ Router النشط. مع الـ Timers الافتراضية، إذا اختفى الـ Router النشط فجأة دون إنذار فأقصى انقطاع متوقع قرابة 10 ثوانٍ في HSRP (Hold) ونحو 3.6 ثانية في VRRP (Master Down Interval). وقد يكون أقصر إذا أعلن الـ Router النشط تخليه قبل سقوطه، كإيقاف المجموعة إدارياً.

#### نقاط مهمة للامتحان

- HSRP: Active/Standby، الحالات Init ثم Learn ثم Listen ثم Speak ثم Standby ثم Active؛ الاستباق معطل افتراضياً؛ Hello 3 وHold 10.
- VRRP: Master/Backup، الحالات Initialize وBackup وMaster؛ الاستباق مفعّل افتراضياً؛ إعلان كل ثانية؛ المالك أولويته 255.
- الأولوية الافتراضية 100 في الاثنين، والأعلى يفوز، ثم أعلى عنوان IP.
- الـ Virtual MAC: في HSRPv1 `0000.0c07.acXX`، وفي HSRPv2 `0000.0c9f.fXXX`، وفي VRRP `0000.5e00.01XX`.
- السطر `Priority 90 (configured 110)` يعني أن التتبع خفض الأولوية؛ والتحويل يحتاج استباقاً على الـ Router الآخر.
- وجود جهازي Router في حالة Active مع `Standby unknown` يعني أنهما لا يسمعان بعضهما.

#### أسئلة مراجعة

1. في `show standby brief` يظهر R1 بأولوية 120 في حالة `Standby`، وR2 بأولوية 100 في حالة `Active`، ولا يوجد حرف `P` على R1. ما التفسير؟
   <details><summary>الإجابة</summary>الاستباق غير مفعل على R1، وR2 أصبح Active سابقاً (مثلاً أثناء عطل R1 أو لأنه أقلع أولاً)، فلا يستعيد R1 الدور بأولويته وحدها. الحل `standby <group> preempt` على R1.</details>
2. ما الـ Virtual MAC لمجموعة VRRP رقم 30؟ ولمجموعة HSRPv1 رقم 30؟
   <details><summary>الإجابة</summary>30 بالست عشري `1e`: في VRRP `0000.5e00.011e`، وفي HSRPv1 `0000.0c07.ac1e`.</details>
3. يظهر Router في مجموعة HSRP تضم ثلاثة Routers في حالة `Listen`. هل هذا عطل؟
   <details><summary>الإجابة</summary>لا. في HSRP يكون Router واحد Active وآخر Standby، والبقية في Listen تستمع وتتدخل إذا سقط أحد الدورين.</details>
4. في VRRP، الـ Master هو R1 بأولوية 120 مع تتبع بخفض 30، والـ Backup هو R2 بأولوية 100. سقط الكائن المتتبع على R1. ماذا يحدث؟ ولماذا يختلف عن HSRP بالإعداد الافتراضي؟
   <details><summary>الإجابة</summary>تصبح أولوية R1 = 90 < 100، فيصبح R2 Master لأن الاستباق مفعّل افتراضياً في VRRP. في HSRP لا يحدث ذلك إلا إذا ضُبط `preempt` على R2.</details>
5. على R1 وR2 يظهر `Active` و`Standby unknown`. اذكر ثلاثة أسباب محتملة.
   <details><summary>الإجابة</summary>اختلاف إصدار HSRP، أو اختلاف رقم المجموعة، أو وجود الجهازين في VLANs مختلفة، أو قائمة تحكم تمنع رسائل HSRP على UDP 1985.</details>
6. في `show vrrp brief` يظهر في العمود `Own` القيمة `Y` لأحد الـ Routers. ما معناها؟
   <details><summary>الإجابة</summary>أن الـ VIP هو العنوان الحقيقي للـ Interface في هذا الـ Router، فهو المالك وأولويته 255 ويكون Master ما دام يعمل.</details>

#### اللابات وبنك الأسئلة

- [Lab 18-01: HSRP بين Gateway نشط وآخر احتياطي](../../../ccna/18-first-hop-redundancy/labs/ccna-lab-18-01-hsrp-active-standby/README.md) — المستوى الأساسي.
- [Lab 18-02: الـ Load Balancing في HSRP مع تأخير الاستباق والتتبع](../../../ccna/18-first-hop-redundancy/labs/ccna-lab-18-02-hsrp-load-sharing-tracking/README.md) — المستوى المتوسط.
- [Lab 18-03: VRRPv3 واستكشاف أعطال FHRP](../../../ccna/18-first-hop-redundancy/labs/ccna-lab-18-03-vrrpv3-fhrp-troubleshooting/README.md) — المستوى المتقدم.
- [بنك أسئلة الموضوع 3.4 في الإصدار 2.0](../../../questions/ccna-200-301-v2.0/3.4.yaml) (22 سؤالاً أصلياً، وتجده أيضاً في [محاكي الامتحان](../../../exam/index.html)). وللتدريب الإضافي من الإصدار 1.1: [بنك الإصدار 1.1 للموضوع 3.5](../../../questions/ccna-200-301-v1.1/3.5.yaml).
- أقسام مرتبطة: [مفاهيم FHRP في كتاب v1.1](../ccna-200-301-v1.1/03-ip-connectivity.md#topic-3.5)، و[FHRP في كتاب ENCOR](../encor-350-401-v1.2/03-infrastructure.md#topic-3.3.c) للعمق الأكبر.
- [وحدة CCNA 18: بروتوكولات التكرار في الـ First Hop](../../../ccna/18-first-hop-redundancy/README.md) للشرح الكامل بالإنجليزية.
