## الفصل 1 — تقنيات الطبقة الثالثة (Layer 3 Technologies)

الطبقة الثالثة هي قلب امتحان ENARSI، فهذا المجال وحده يحمل 35% من وزن الامتحان، وهو أكبر المجالات الأربعة. لا يسألك الامتحان هنا «ما هو EIGRP؟» كما في CCNA، بل يضعك أمام شبكة فيها عطل: مسار مفقود، أو مسار غير مثالي، أو حلقة توجيه، أو جار لا يتكون، ويطلب منك أن تجد السبب من مخرجات `show` و`debug` وأن تختار الإصلاح الصحيح. لذلك كُتب كل قسم في هذا الفصل بعقلية **استكشاف الأعطال (Troubleshooting)**: ما الذي يحدث داخل الراوتر، وما الأمر الذي يكشفه، وما الرسالة التي تدل عليه.

يبدأ الفصل بالأدوات المشتركة بين كل البروتوكولات: المسافة الإدارية (Administrative Distance)، وخرائط المسارات (Route maps) وقوائم البادئات (Prefix lists)، وآليات منع الحلقات، وإعادة التوزيع (Redistribution) بين البروتوكولات، والتلخيص (Summarization)، والتوجيه المعتمد على السياسة (PBR)، وVRF-Lite، وBFD. ثم ينتقل إلى EIGRP بتفصيل كامل (العائلات العنوانية، والجوار والمصادقة، وخوارزمية DUAL، والـ Stub، وتوزيع الحمل، والمقاييس)، ثم OSPF بإصداريه، ثم BGP. يغطي هذا الفصل الموضوعات: 1.1، 1.2، 1.3، 1.4، 1.5، 1.6، 1.7، 1.8، 1.9.a إلى 1.9.f، 1.10.a إلى 1.10.d، 1.11.a إلى 1.11.e. كل الأوامر بصيغة Cisco IOS وIOS XE، وكل المخرجات المعروضة تمثيلية ما لم يُذكر غير ذلك.

<a id="topic-1.1"></a>
### 1.1 — استكشاف أعطال المسافة الإدارية لكل بروتوكولات التوجيه (Troubleshoot administrative distance (all routing protocols))

#### الشرح

**المسافة الإدارية (Administrative Distance – AD)** رقم من 0 إلى 255 يعبّر عن **درجة ثقة** الراوتر بمصدر المعلومة. عندما يعرض مصدران مختلفان (بروتوكولان، أو بروتوكول ومسار ثابت) **البادئة نفسها بالطول نفسه**، يُثبّت في جدول التوجيه (RIB) المسار القادم من المصدر صاحب المسافة الأقل. الرقم 255 يعني «لا أثق أبداً»، فلا يُثبّت المسار إطلاقاً.

**ترتيب القرار داخل الراوتر** أهم من حفظ الأرقام، وهو مصدر كثير من أسئلة الاستكشاف:

1. **أطول تطابق (Longest prefix match)** يُطبَّق عند **التمرير** وليس عند التثبيت. البادئتان `10.1.0.0/16` و`10.1.1.0/24` ليستا متنافستين؛ كلتاهما تُثبّت، والحزمة تذهب إلى الأطول. لذلك لا تستطيع المسافة الإدارية أن «تغلب» بادئة أطول.
2. **المسافة الإدارية** تُقارَن فقط بين مصادر مختلفة تعرض البادئة والطول نفسيهما.
3. **المقياس (Metric)** يُقارَن فقط بين مسارات من **البروتوكول نفسه** (وعملية التوجيه نفسها). لا معنى لمقارنة مقياس OSPF بمقياس EIGRP.

**القيم الافتراضية في Cisco IOS/IOS XE:**

| المصدر | المسافة الافتراضية |
|---|---|
| واجهة متصلة (Connected) | 0 |
| مسار ثابت (Static) سواء إلى عنوان قفزة تالية أو إلى واجهة | 1 |
| مسار التلخيص في EIGRP (Summary → Null0) | 5 |
| eBGP | 20 |
| EIGRP داخلي (Internal) | 90 |
| OSPF (داخل المنطقة وبين المناطق والخارجي، افتراضياً كلها) | 110 |
| IS-IS | 115 |
| RIP | 120 |
| EIGRP خارجي (External – D EX) | 170 |
| iBGP والمسارات المحلية في BGP | 200 |
| مسار افتراضي مأخوذ من DHCP | 254 |
| غير موثوق (Unknown) | 255 |

لاحظ أن OSPF يعطي القيمة 110 لكل أنواع مساراته بينما يفرّق EIGRP بين الداخلي (90) والخارجي (170)، ويفرّق BGP بين eBGP (20) وiBGP (200). هذا الفرق هو سبب معظم مشكلات المسافة الإدارية عند إعادة التوزيع (القسم 1.4).

**أين يظهر الرقم؟** في `show ip route` يظهر بين القوسين المربعين `[AD/metric]`، مثل `[110/20]`. وفي `show ip route <prefix>` يظهر في السطر `Known via "ospf 1", distance 110`. وفي `show ip protocols` يظهر سطر `Distance:` لكل عملية توجيه.

**أوامر تغيير المسافة لكل بروتوكول:**

- **OSPF:** `distance ospf intra-area <n> inter-area <n> external <n>` لتغييرها حسب نوع المسار، و`distance <n>` لتغيير الكل.
- **EIGRP:** `distance eigrp <internal> <external>` في الوضع الكلاسيكي، أو داخل `topology base` في الوضع المسمى (Named mode).
- **BGP:** `distance bgp <external> <internal> <local>`.
- **RIP وبقية البروتوكولات:** `distance <n>`.
- **حسب المصدر (Per-source):** `distance <ad> <source-address> <wildcard> [acl]` يغيّر المسافة للمسارات القادمة من مصدر محدد، ويمكن تقييده بقائمة تحكم تحدد البادئات. في RIP وEIGRP يكون المصدر عنوان الجار المرسل، أما في OSPF فالمطابقة تتم على **Router ID** للراوتر الذي أنشأ الإعلان (LSA)، لا على عنوان واجهة الجار. وفي EIGRP الكلاسيكي ينطبق هذا الشكل على المسارات الداخلية.
- **المسار الثابت العائم (Floating static route):** يضاف رقم المسافة في آخر الأمر، مثل `ip route 0.0.0.0 0.0.0.0 198.51.100.1 250`، فيبقى المسار احتياطياً لا يظهر في الجدول إلا عند غياب المسار الديناميكي الأفضل.
- **BGP backdoor:** الأمر `network <prefix> backdoor` يجعل مسار eBGP لتلك البادئة بمسافة 200 فيتغلب عليه مسار IGP الداخلي.

**متى تصبح المسافة الإدارية عطلاً؟** حين تُفضّل معلومة أقل دقة على معلومة أدق، ومن أشهر الحالات:

- **مسار ثابت نسيه أحدهم** بمسافة 1 يغلب المسار الديناميكي الصحيح لأن الأرقام الثابتة أقل.
- **مسار ثابت عائم برقم غير كافٍ**: كتب المهندس `ip route ... 100` ليكون احتياطياً لـ OSPF، لكن 100 أقل من 110 فصار المسار الاحتياطي هو الأساسي.
- **إعادة توزيع عند نقطتين**: مسار خارجي من EIGRP بمسافة 170 يخسر أمام نسخته المعاد توزيعها في OSPF بمسافة 110 على الراوتر الحدودي الثاني، فيُوجَّه المرور في دائرة أو عبر مسار أطول.
- **eBGP مقابل IGP**: بادئة داخلية تصل بـ eBGP (20) من شريك فتتغلب على مسار OSPF الداخلي (110) وتُرسل الحركة عبر الشريك.

#### مثال عملي

الطوبولوجيا مستوحاة من لاب إعادة التوزيع: R1 في OSPF، والراوتران R2 وR3 حدوديان بين OSPF وEIGRP AS 100، وR4 داخل EIGRP ويعيد توزيع شبكة ثابتة `10.4.50.0/24` (تصل إلى بقية الشبكة كـ D EX).

```mermaid
flowchart LR
    R1["R1 (OSPF)"] --- R2["R2 حدودي"]
    R1 --- R3["R3 حدودي"]
    R2 --- R4["R4 (EIGRP 100)"]
    R3 --- R4
    R4 --- S["10.4.50.0/24 (static ثم redistribute)"]
```

R2 يعيد توزيع EIGRP في OSPF، فتصل `10.4.50.0/24` إلى R3 بطريقين: من R4 مباشرة كـ `D EX` بمسافة 170، ومن R1 كـ `O E2` بمسافة 110. يفوز OSPF، فيرسل R3 الحركة الموجهة إلى `10.4.50.0` عبر R1 ثم R2 ثم R4، بدلاً من R4 مباشرة (مخرجات تمثيلية):

```text
R3# show ip route 10.4.50.0
Routing entry for 10.4.50.0/24
  Known via "ospf 1", distance 110, metric 20, type extern 2, forward metric 2
  Redistributing via eigrp 100
  Last update from 10.255.13.1 on GigabitEthernet0/0, 00:02:11 ago
  Routing Descriptor Blocks:
  * 10.255.13.1, from 10.0.0.2, 00:02:11 ago, via GigabitEthernet0/0
      Route metric is 20, traffic share count is 1
```

السطر `from 10.0.0.2` يكشف أن المعلومة جاءت من R2 (المصدر الأصلي هو Router ID لـ R2)، وأن الراوتر R3 يتجاوز جاره المباشر R4. الإصلاح الأبسط: رفع مسافة OSPF الخارجية فوق 170 على الراوترين الحدوديين:

```text
R3(config)# router ospf 1
R3(config-router)# distance ospf external 175
R3(config-router)# end
R3# clear ip route 10.4.50.0
R3# show ip route 10.4.50.0 | include Known|from
  Known via "eigrp 100", distance 170, metric 3328, type external
  * 10.255.34.2, from 10.255.34.2, 00:00:04 ago, via GigabitEthernet0/1
```

الآن `D EX` (170) أفضل من `O E2` (175). وبما أن `distance ospf external` يغيّر مسافة **كل** مسارات OSPF الخارجية على هذا الراوتر، تأكد أن لا يوجد مسار خارجي آخر كان يجب أن يفوز عبر OSPF؛ أو استخدم الشكل الدقيق حسب المصدر مع قائمة تحكم:

```text
R3(config)# access-list 50 permit 10.4.50.0 0.0.0.255
R3(config)# router ospf 1
R3(config-router)# distance 175 10.0.0.2 0.0.0.0 50
```

هنا `10.0.0.2` هو Router ID لـ R2 الذي أنشأ إعلان النوع الخامس، فيصبح التعديل خاصاً بالبادئة المطابقة للقائمة 50 حين يكون مصدرها R2.

ومثال ثانٍ على المسار العائم: خط احتياطي إلى مزود ثانٍ لا يجب أن يُستخدم إلا إذا اختفى الافتراضي القادم من OSPF:

```text
R1(config)# ip route 0.0.0.0 0.0.0.0 198.51.100.1 250
R1# show ip route 0.0.0.0
Routing entry for 0.0.0.0/0, supernet
  Known via "ospf 1", distance 110, metric 1, candidate default path, type extern 2
```

المسار الثابت لا يظهر لأن 250 أكبر من 110، ويظهر فوراً حين يختفي مسار OSPF.

#### الأخطاء الشائعة

- **الخلط بين أطول تطابق والمسافة الإدارية:** محاولة إصلاح بادئة `/24` غير مرغوبة برفع مسافة بروتوكول يعرض `/16`. البادئتان مختلفتان ولا تتنافسان.
- **مقارنة مقاييس بروتوكولين:** «مقياس EIGRP 3328 أكبر من مقياس OSPF 20 لذلك فاز OSPF» تفسير خاطئ؛ الذي فاز هو الرقم 110 مقابل 170.
- **مسار ثابت عائم بمسافة أقل من البروتوكول** الذي يُفترض أن يكون احتياطياً له (مثل 100 مقابل OSPF، أو 85 مقابل EIGRP).
- **تغيير المسافة على راوتر واحد** في تصميم فيه نقطتا إعادة توزيع، فيبقى الراوتر الثاني يختار المسار الخاطئ.
- **نسيان أن `distance` في OSPF حسب المصدر يطابق Router ID** للمنشئ، فيُكتب عنوان واجهة الجار ولا يحدث شيء.
- **الظن أن تغيير المسافة يؤثر في الجيران:** المسافة الإدارية قيمة محلية لا تُعلن في أي بروتوكول.

#### استكشاف الأعطال

1. حدّد البادئة الدقيقة: `show ip route <address>` (بدون قناع) يعطيك أطول تطابق فعلي، ثم `show ip route <prefix> <mask> longer-prefixes` لرؤية البادئات المتداخلة.
2. اقرأ السطر `Known via ... distance ...` لتعرف المصدر الفائز ورقمه.
3. اسأل كل بروتوكول عن نسخته: `show ip eigrp topology <prefix>/<len>` و`show ip ospf database external <prefix>` و`show bgp ipv4 unicast <prefix>`. إن وُجد المسار في قاعدة بيانات البروتوكول ولم يدخل الجدول فالأرجح أن مصدراً بمسافة أقل يغلبه. في BGP يظهر ذلك بوسم `r` بمعنى **RIB-failure**، ويمكن رؤيته بـ `show bgp ipv4 unicast rib-failure`.
4. `show ip protocols` لكل عملية لمعرفة سطر `Distance:` وأي تعديلات حسب المصدر.
5. `show running-config | include ^ip route` لاكتشاف مسارات ثابتة منسية أو عائمة برقم خاطئ.
6. بعد التعديل استخدم `clear ip route <prefix>` لإعادة تقييم المسار، و`debug ip routing` في اللاب لرؤية إضافة المسار وحذفه لحظياً.

```mermaid
flowchart TD
    A["مسار غير متوقع لبادئة"] --> B{"هل البادئة نفسها بالطول نفسه؟"}
    B -- "لا" --> C["أطول تطابق: راجع البادئات المتداخلة"]
    B -- "نعم" --> D{"هل المصدران مختلفان؟"}
    D -- "نعم" --> E["قارن AD: show ip route prefix"]
    D -- "لا" --> F["قارن المقياس داخل البروتوكول"]
    E --> G["عدّل distance أو أزل المصدر الخاطئ"]
```

#### نقاط مهمة للامتحان

- القيم: Connected 0، Static 1، EIGRP summary 5، eBGP 20، EIGRP internal 90، OSPF 110، IS-IS 115، RIP 120، EIGRP external 170، iBGP 200، DHCP default 254، Unknown 255.
- الترتيب: أطول تطابق أولاً، ثم المسافة الإدارية بين المصادر، ثم المقياس داخل البروتوكول نفسه.
- `distance ospf external 175` أو قيمة مشابهة فوق 170 حل نموذجي لمشكلة D EX مقابل O E2 عند نقطتي إعادة توزيع.
- المسار الثابت العائم يحتاج مسافة أكبر من مسافة البروتوكول الأساسي؛ القيمة 255 تمنع التثبيت نهائياً.
- المسافة الإدارية محلية في الراوتر ولا تُعلن للجيران.
- `network ... backdoor` في BGP يجعل مسافة مسار eBGP 200 ليُفضّل IGP.

#### أسئلة مراجعة

1. راوتر يتعلم `172.16.10.0/24` من OSPF و`172.16.0.0/16` من مسار ثابت بمسافة 1. أين تذهب حزمة موجهة إلى `172.16.10.5`؟
   <details><summary>الإجابة</summary>عبر مسار OSPF، لأن `/24` أطول تطابق. المسافة الإدارية لا تقارن بين بادئتين مختلفتي الطول، وكلاهما مثبت في الجدول.</details>
2. أضاف مهندس `ip route 0.0.0.0 0.0.0.0 192.0.2.9 100` ليكون احتياطياً لمسار افتراضي يأتي من OSPF. ما المشكلة؟
   <details><summary>الإجابة</summary>100 أقل من 110 فيصبح المسار الثابت هو الأساسي دائماً. يجب أن تكون المسافة أكبر من 110، مثل 200 أو 250.</details>
3. على راوتر حدودي يظهر `10.4.50.0/24` كـ `O E2` عبر الراوتر الحدودي الآخر رغم وجود جار EIGRP مباشر يعرضه كـ D EX. لماذا، وما الحل؟
   <details><summary>الإجابة</summary>لأن OSPF الخارجي 110 أقل من EIGRP الخارجي 170. الحل رفع مسافة OSPF الخارجية فوق 170 (`distance ospf external 175`) أو منع عودة المسار بالوسوم (Tags) أو تعديل المسافة لهذه البادئة فقط حسب المصدر.</details>
4. كتب مهندس `distance 200 10.255.13.1 0.0.0.0 10` داخل `router ospf 1` حيث `10.255.13.1` عنوان واجهة الجار، ولم يتغير شيء. ما السبب المحتمل؟
   <details><summary>الإجابة</summary>في OSPF يطابق عنوان المصدر في `distance` قيمة Router ID للراوتر الذي أنشأ الإعلان، لا عنوان واجهة الجار. يجب استخدام Router ID الصحيح.</details>
5. بادئة داخلية للشركة تصل من شريك عبر eBGP وتغلب نسخة OSPF الداخلية. اذكر حلين.
   <details><summary>الإجابة</summary>`network <prefix> backdoor` تحت BGP لتصبح مسافة مسار eBGP 200، أو تصفية البادئة في الاتجاه الوارد من الشريك، أو تعديل `distance bgp` (مع الانتباه لأثره على كل مسارات eBGP).</details>
6. في `show ip bgp` ترى بادئة موسومة بـ `r>`. ماذا يعني ذلك من ناحية المسافة الإدارية؟
   <details><summary>الإجابة</summary>RIB-failure: BGP اختار أفضل مسار للبادئة لكنه لم يُثبَّت في جدول التوجيه لأن مصدراً آخر بمسافة أقل (مثل مسار ثابت أو OSPF) يملك البادئة نفسها.</details>

#### اللابات وبنك الأسئلة

- [لاب ENCOR 02-01: CEF والمسافة الإدارية وPBR](../../../ccnp-enterprise/encor/02-advanced-layer3-routing/labs/encor-lab-02-01-cef-ad-pbr/README.md) — المستوى المتوسط (يتضمن مساراً ثابتاً عائماً).
- [لاب ENCOR 06-01: إعادة التوزيع المتبادلة بين OSPF وEIGRP بالوسوم](../../../ccnp-enterprise/encor/06-route-redistribution/labs/encor-lab-06-01-ospf-eigrp-mutual-redistribution/README.md) — المستوى المتقدم.
- [لاب ENARSI 05-01: إعادة التوزيع المتبادلة وضبط المسافة الإدارية ومنع الحلقات](../../../ccnp-enterprise/enarsi/05-route-redistribution/labs/enarsi-lab-05-01-mutual-redistribution/README.md) — مستوى الخبير.
- لا يوجد بعد بنك أسئلة خاص بهذا الموضوع؛ استخدم [محاكي الامتحانات](../../../exam/index.html) للأسئلة العامة.
- [وحدة ENARSI 05: إعادة توزيع المسارات](../../../ccnp-enterprise/enarsi/05-route-redistribution/README.md) و[وحدة ENCOR 02: التوجيه المتقدم في الطبقة الثالثة](../../../ccnp-enterprise/encor/02-advanced-layer3-routing/README.md) للشرح الكامل بالإنجليزية.
- للمراجعة الأساسية: [CCNA 3.1.e المسافة الإدارية في جدول التوجيه](../ccna-200-301-v1.1/03-ip-connectivity.md#topic-3.1.e) و[CCNA 3.2.b قرار التمرير بالمسافة الإدارية](../ccna-200-301-v1.1/03-ip-connectivity.md#topic-3.2.b).
- القسم التالي المرتبط: [1.4 إعادة التوزيع](#topic-1.4).

<a id="topic-1.2"></a>
### 1.2 — استكشاف أعطال خرائط المسارات لأي بروتوكول توجيه (Troubleshoot route map for any routing protocol (attributes, tagging, filtering))

#### الشرح

**خريطة المسارات (Route map)** أداة سياسة عامة في IOS تشبه جملة «إذا... فإن...». تتكون من **مقاطع (Sequences)** مرقمة، ولكل مقطع إجراء **permit** أو **deny**، وعبارات **match** تحدد ما يطابق، وعبارات **set** تحدد ما يُعدَّل. تُستخدم الخريطة نفسها في أماكن مختلفة، ويتغير معنى «permit» و«deny» بحسب المكان:

| مكان الاستخدام | permit تعني | deny تعني |
|---|---|---|
| إعادة التوزيع `redistribute ... route-map` | أعد توزيع المسار (وطبّق set) | لا تعد توزيعه |
| `distribute-list route-map` في OSPF وEIGRP | اقبل المسار/أعلنه | ارفضه |
| جار BGP `neighbor ... route-map in/out` | اقبل أو أعلن وطبّق السمات | ارفض البادئة |
| التوجيه بالسياسة PBR | وجّه الحزمة حسب set | استخدم جدول التوجيه العادي |

**قواعد التقييم (مصدر معظم الأعطال):**

1. تُفحص المقاطع **بترتيب رقمها** تصاعدياً (الافتراضي 10 إذا لم تكتب رقماً، وأي مقطع جديد بلا رقم يعدّل المقطع 10 نفسه بدل إنشاء مقطع جديد).
2. أول مقطع **يطابق** يُطبَّق ويتوقف التقييم (إلا مع `continue` في BGP).
3. داخل المقطع الواحد: عبارات `match` **من أنواع مختلفة** بينها **AND** (يجب تحققها كلها)، والقيم المتعددة داخل عبارة واحدة (مثل `match ip address prefix-list A B`) بينها **OR**.
4. المقطع الذي **لا يحتوي أي match** يطابق كل شيء. لذلك يُستعمل `route-map X permit 100` الفارغ في النهاية لـ«السماح بالباقي».
5. في آخر كل خريطة **رفض ضمني (Implicit deny)**: أي مسار لم يطابق أي مقطع يُرفض.
6. إذا استدعيت خريطة **غير موجودة** فالسلوك يختلف بحسب المكان؛ في إعادة التوزيع لا يُعاد توزيع شيء عادة. لا تبنِ عليه: أنشئ الخريطة قبل استدعائها دائماً.

**الفرق بين قائمة التحكم وقائمة البادئات داخل match:**

- `match ip address <acl>`: قائمة تحكم قياسية تطابق عنوان الشبكة فقط ولا تنظر إلى طول القناع، فـ `access-list 10 permit 10.1.0.0 0.0.255.255` تطابق `10.1.0.0/16` و`10.1.5.0/24` معاً. و**deny داخل قائمة التحكم** لا يعني رفض المسار، بل يعني «لم يطابق هذا المقطع» فيُنتقل إلى المقطع التالي.
- `match ip address prefix-list <name>`: **قائمة البادئات (Prefix list)** تطابق الشبكة **وطول القناع** معاً، وهي الأداة المفضلة. الصيغة: `ip prefix-list NAME seq 5 permit 10.0.0.0/8 ge 24 le 28`، والشرط `len < ge ≤ le ≤ 32`. بدون `ge` و`le` تطابق البادئة بطولها الدقيق فقط. `0.0.0.0/0` وحدها تطابق المسار الافتراضي فقط، و`0.0.0.0/0 le 32` تطابق كل شيء. وفي آخرها رفض ضمني أيضاً.

**أهم عبارات match:** `ip address` و`ip address prefix-list` و`ip next-hop` و`ip route-source` (مصدر الإعلان) و`interface` و`metric` و`route-type` (internal، external type-1، external type-2، nssa-external، local) و`tag` و`as-path` و`community` في BGP.

**أهم عبارات set (السمات – Attributes):** `metric` (للمقياس الأولي عند إعادة التوزيع؛ في EIGRP تُكتب خمس قيم: bandwidth delay reliability load MTU) و`metric-type type-1|type-2` و`tag` و`local-preference` و`weight` و`as-path prepend` و`community` و`origin` في BGP، و`ip next-hop` في PBR.

**الوسوم (Tagging):** الوسم رقم يُلصق بالمسار ويسافر معه داخل البروتوكول. في OSPF يُحمل في إعلانات النوع 5 و7، وفي EIGRP يُحمل في المسارات الخارجية. وظيفته أن «يتذكر» المسار من أين جاء، فيستطيع راوتر حدودي آخر أن يرفض إعادة توزيعه مرة ثانية (القسم 1.3). يُضبط بـ `set tag` ويُطابق بـ `match tag`، ويظهر في `show ip route <prefix>` كسطر `Tag 110`.

**الترشيح (Filtering)** بخرائط المسارات يتم في ثلاثة مواضع أساسية: عند إعادة التوزيع، وعبر `distribute-list route-map NAME in|out` في IGP، وعلى جيران BGP. تذكّر أن `distribute-list in` في OSPF يمنع المسار من دخول **جدول التوجيه** فقط ولا يمنع الإعلانات (LSA) من قاعدة البيانات، لأن OSPF يجب أن يحتفظ بقاعدة بيانات متطابقة داخل المنطقة.

#### مثال عملي

على الراوتر الحدودي R2 نريد إعادة توزيع EIGRP في OSPF مع: رفض أي مسار سبق أن جاء من OSPF (موسوم 110)، ومنع شبكة المختبر `10.4.99.0/24`، ووسم الباقي بالرقم 90، وجعله E1.

```text
R2(config)# ip prefix-list LAB-NET seq 5 permit 10.4.99.0/24
R2(config)# route-map EIGRP-TO-OSPF deny 10
R2(config-route-map)#  match tag 110
R2(config-route-map)# route-map EIGRP-TO-OSPF deny 20
R2(config-route-map)#  match ip address prefix-list LAB-NET
R2(config-route-map)# route-map EIGRP-TO-OSPF permit 30
R2(config-route-map)#  set tag 90
R2(config-route-map)#  set metric-type type-1
R2(config-route-map)# exit
R2(config)# router ospf 1
R2(config-router)#  redistribute eigrp 100 subnets route-map EIGRP-TO-OSPF
```

```mermaid
flowchart TD
    A["مسار من EIGRP"] --> B{"seq 10: tag 110؟"}
    B -- "نعم" --> X1["deny: لا يُعاد توزيعه"]
    B -- "لا" --> C{"seq 20: في LAB-NET؟"}
    C -- "نعم" --> X2["deny"]
    C -- "لا" --> D["seq 30 بلا match: permit"]
    D --> E["set tag 90 و metric-type type-1 ثم يُعلن LSA نوع 5"]
```

التحقق (مخرجات تمثيلية):

```text
R2# show route-map EIGRP-TO-OSPF
route-map EIGRP-TO-OSPF, deny, sequence 10
  Match clauses:
    tag 110
  Set clauses:
  Policy routing matches: 0 packets, 0 bytes
route-map EIGRP-TO-OSPF, deny, sequence 20
  Match clauses:
    ip address prefix-lists: LAB-NET
  Set clauses:
  Policy routing matches: 0 packets, 0 bytes
route-map EIGRP-TO-OSPF, permit, sequence 30
  Match clauses:
  Set clauses:
    tag 90
    metric-type type-1
  Policy routing matches: 0 packets, 0 bytes

R1# show ip route 10.4.10.0
Routing entry for 10.4.10.0/24
  Known via "ospf 1", distance 110, metric 22, type extern 1
  Tag 90, type extern 1
  ...
R1# show ip ospf database external 10.4.99.0
            OSPF Router with ID (10.0.0.1) (Process ID 1)
```

غياب `10.4.99.0` من قاعدة البيانات الخارجية يؤكد عمل المقطع 20. ولاحظ أن عداد `Policy routing matches` خاص بالتوجيه بالسياسة، فلا تعتمد عليه لمعرفة هل طابقت إعادة التوزيع. استخدم بدلاً منه `show ip prefix-list detail LAB-NET` الذي يعرض `hit count` لكل سطر.

#### الأخطاء الشائعة

- **نسيان المقطع الأخير الفارغ `permit`** بعد مقاطع deny، فيرفض الرفض الضمني كل ما تبقى ويختفي كل شيء من الطرف الآخر.
- **كتابة `route-map X permit` دون رقم مرتين** ظناً أنه يضيف مقطعاً جديداً، بينما يعدّل المقطع 10 نفسه.
- **استخدام deny داخل قائمة التحكم** وتوقع أن يرفض المسار؛ هو فقط يُخرج المسار من مطابقة هذا المقطع.
- **قائمة تحكم قياسية بدل قائمة بادئات** فتطابق شبكة أكبر أو أصغر من المقصودة.
- **أخطاء ge/le:** `10.0.0.0/8 le 24` تطابق `/8` حتى `/24`، أما `10.0.0.0/8 ge 24` فتطابق `/24` حتى `/32`؛ والخلط بينهما شائع.
- **وضع match مختلفة في مقطع واحد** وتوقع OR بينها، بينما هي AND.
- **نسيان `subnets`** عند إعادة التوزيع في OSPF على إصدارات IOS القديمة، فلا يُعاد إلا المسارات الكلاسفلية (في IOS XE الحديث تُضاف `subnets` تلقائياً حسب الإصدار).

#### استكشاف الأعطال

1. `show route-map [name]`: اقرأ المقاطع بالترتيب وتأكد من وجود الخريطة المستدعاة وأن الاسم مطابق تماماً (الأسماء حساسة لحالة الأحرف).
2. `show ip prefix-list detail [name]` و`show access-lists`: راقب `hit count` وعدادات الإصابة لمعرفة السطر الذي طابق.
3. `show ip protocols`: يعرض إعادة التوزيع والخرائط والـ distribute-list المطبقة لكل بروتوكول.
4. على الطرف المستقبل: `show ip route <prefix>` لرؤية `Tag` و`type extern 1/2` والمقياس، و`show ip ospf database external` أو `show ip eigrp topology <prefix>` لرؤية الوسم والمقياس الخارجي.
5. في BGP: بعد تعديل السياسة استخدم `clear ip bgp <neighbor> soft in|out`، ثم `show bgp ipv4 unicast neighbors <ip> routes` أو `advertised-routes`.
6. `debug ip routing` في اللاب لرؤية دخول المسارات وخروجها عند تعديل الخريطة.

#### نقاط مهمة للامتحان

- المقاطع تُقيَّم تصاعدياً، وأول مطابقة تنهي التقييم، وفي النهاية رفض ضمني.
- match من أنواع مختلفة = AND، وقيم متعددة في match واحدة = OR، ومقطع بلا match يطابق الكل.
- deny في قائمة التحكم داخل الخريطة يعني «لا مطابقة» فيُنتقل للمقطع التالي.
- قائمة البادئات تطابق الطول أيضاً، والشرط `len < ge ≤ le ≤ 32`، و`0.0.0.0/0 le 32` تطابق الكل.
- `set tag` عند إعادة التوزيع و`match tag` عند الحد الآخر هما أساس منع الحلقات.
- `distribute-list in` في OSPF يرشّح الدخول إلى RIB فقط، لا قاعدة LSDB.

#### أسئلة مراجعة

1. خريطة فيها `deny 10` يطابق `tag 110`، و`deny 20` يطابق قائمة بادئات، ولا شيء بعدها. ما الذي يُعاد توزيعه؟
   <details><summary>الإجابة</summary>لا شيء، لأن ما لم يطابق المقطعين يسقط في الرفض الضمني. يجب إضافة `permit 30` بلا match.</details>
2. قائمة البادئات `ip prefix-list P permit 172.16.0.0/16 ge 20 le 24`. أي من التالية تطابق: `172.16.0.0/16` و`172.16.32.0/20` و`172.16.5.0/24` و`172.16.5.128/25`؟
   <details><summary>الإجابة</summary>`172.16.32.0/20` و`172.16.5.0/24` فقط؛ الطول يجب أن يكون بين 20 و24 والبتات الأولى 16 مطابقة لـ `172.16`.</details>
3. مقطع يحتوي `match tag 90` و`match route-type external type-2`. متى يطابق؟
   <details><summary>الإجابة</summary>عندما يتحقق الشرطان معاً، لأن عبارات match المختلفة بينها AND.</details>
4. قائمة تحكم `access-list 5 deny 10.9.9.0 0.0.0.255` ثم `access-list 5 permit any` مستدعاة في `route-map RM deny 10`. ماذا يحدث لـ `10.9.9.0/24`؟
   <details><summary>الإجابة</summary>لا تطابق المقطع 10 (لأن القائمة ترفضها)، فتنتقل إلى المقطع التالي إن وجد. أما بقية المسارات فتطابق المقطع 10 فتُرفض. منطق مقلوب شائع في الامتحان.</details>
5. بعد تعديل route-map مطبقة على جار BGP لم تتغير المسارات المستقبلة. ما الخطوة الناقصة؟
   <details><summary>الإجابة</summary>BGP لا يعيد تقييم المسارات القديمة تلقائياً؛ يجب تنفيذ `clear ip bgp <neighbor> soft in` (أو الاعتماد على Route refresh) ليطبق السياسة الجديدة.</details>
6. لماذا لا يكفي `distribute-list route-map X in` على راوتر OSPF داخلي لمنع بقية راوترات المنطقة من رؤية بادئة؟
   <details><summary>الإجابة</summary>لأنه يرشح ما يدخل جدول التوجيه المحلي فقط، بينما تبقى إعلانات LSA في قاعدة البيانات وتُغرق إلى بقية الراوترات. المنع الحقيقي يكون عند ABR بـ `area ... filter-list` أو عند ASBR عند إعادة التوزيع.</details>

#### اللابات وبنك الأسئلة

- [لاب ENARSI 04-01: خرائط المسارات وقوائم البادئات وdistribute-list](../../../ccnp-enterprise/enarsi/04-route-maps-and-prefix-lists/labs/enarsi-lab-04-01-route-maps-prefix-lists/README.md) — المستوى المتوسط.
- [لاب ENCOR 06-01: إعادة التوزيع المتبادلة بالوسوم](../../../ccnp-enterprise/encor/06-route-redistribution/labs/encor-lab-06-01-ospf-eigrp-mutual-redistribution/README.md) — المستوى المتقدم.
- [لاب ENARSI 03-01: اختيار المسار في BGP](../../../ccnp-enterprise/enarsi/03-bgp-policy-and-path-selection/labs/enarsi-lab-03-01-bgp-path-selection/README.md) — المستوى المتقدم (خرائط مسارات تعدل سمات BGP).
- [لاب ENARSI 05-01: إعادة التوزيع المتبادلة والوسوم](../../../ccnp-enterprise/enarsi/05-route-redistribution/labs/enarsi-lab-05-01-mutual-redistribution/README.md) — مستوى الخبير.
- لا يوجد بعد بنك أسئلة خاص بهذا الموضوع؛ استخدم [محاكي الامتحانات](../../../exam/index.html).
- [وحدة ENARSI 04: خرائط المسارات وقوائم البادئات](../../../ccnp-enterprise/enarsi/04-route-maps-and-prefix-lists/README.md) و[وحدة ENARSI 05](../../../ccnp-enterprise/enarsi/05-route-redistribution/README.md).
- أقسام مرتبطة: [1.3 منع الحلقات](#topic-1.3) و[1.4 إعادة التوزيع](#topic-1.4) و[1.6 PBR](#topic-1.6).

<a id="topic-1.3"></a>
### 1.3 — استكشاف أعطال آليات منع الحلقات (Troubleshoot loop prevention mechanisms (filtering, tagging, split horizon, route poisoning))

#### الشرح

**حلقة التوجيه (Routing loop)** تحدث حين يرسل الراوتر A الحزمة إلى B لأنه يظن أن B هو الطريق، ويعيدها B إلى A للسبب نفسه، فتدور الحزمة حتى ينتهي عمرها (TTL) وتظهر في `traceroute` عناوين تتكرر بالتناوب. الحلقات نوعان من ناحية المصدر: حلقات **داخل بروتوكول واحد** (نادرة في البروتوكولات الحديثة لأنها مصممة لمنعها)، وحلقات **بين البروتوكولات** بسبب إعادة التوزيع عند أكثر من نقطة (وهي الأكثر شيوعاً في الشبكات الحقيقية وفي ENARSI). يذكر المخطط أربع آليات بالاسم، ونضيف إليها ما يكمّلها.

**1. تقسيم الأفق (Split horizon):** قاعدة في بروتوكولات متجه المسافة (Distance-vector) مثل RIP وEIGRP: **لا تُعلن مساراً من الواجهة نفسها التي تعلمته منها**. الفكرة أن الجار الذي أعطاك المسار لا يحتاج أن تخبره به، وإن أخبرته فقد يظن عند فقدانه المسار أنك طريق بديل. تقسيم الأفق **مفعّل افتراضياً** على معظم الواجهات. ويصبح عائقاً في طوبولوجيا **المحور والأطراف (Hub-and-spoke)** على واجهة متعددة النقاط مثل نفق DMVPN mGRE: المحور يتعلم شبكة الفرع الأول من واجهة النفق، ولا يعيد إعلانها من الواجهة نفسها إلى الفرع الثاني. الحل إما تعطيله على واجهة المحور (`no ip split-horizon eigrp <as>` في الوضع الكلاسيكي، أو `no split-horizon` تحت `af-interface` في الوضع المسمى)، أو إعلان ملخص أو مسار افتراضي من المحور.

**2. تسميم المسار (Route poisoning) والتسميم العكسي (Poison reverse):** بدلاً من السكوت عن مسار فُقد، يعلنه الراوتر **بمقياس لانهائي** ليعرف الجيران فوراً أنه غير صالح. في RIP المقياس اللانهائي هو **16 قفزة**، وفي EIGRP يكون المقياس لانهائياً (التأخير بقيمة كل البتات 1)، ويُستعمل ذلك في رسائل Update وQuery عند فقد المسار. **التسميم العكسي** استثناء مقصود لتقسيم الأفق: يعيد الراوتر إعلان المسار إلى مصدره لكن بمقياس لانهائي ليؤكد «لا تستخدمني طريقاً إليه». في RIP يوجد أيضاً **مؤقت التعليق (Holddown)** وقيمته الافتراضية 180 ثانية، وحد **15 قفزة** يمنع «العد إلى ما لا نهاية» (Count to infinity). وفي EIGRP يوجد حد أقصى للقفزات قيمته الافتراضية 100 (يُعدل بـ `metric maximum-hops`)، لكن الحماية الأساسية في EIGRP هي **شرط الجدوى (Feasibility condition)** في DUAL (القسم 1.9.c).

**3. الوسوم (Tagging):** عند إعادة التوزيع بين بروتوكولين في أكثر من نقطة، يمكن لمسار أن يخرج من OSPF إلى EIGRP عند R2، ثم يعود من EIGRP إلى OSPF عند R3، وقد يبدو للراوترات أفضل من الأصل. الحل أن يُلصق بكل مسار عند إعادة توزيعه **وسم** يدل على مصدره (مثلاً 110 لما جاء من OSPF، و90 لما جاء من EIGRP)، ويرفض كل راوتر حدودي إعادة مسار يحمل وسم البروتوكول الهدف. هذه الطريقة قابلة للتوسع لأنها لا تحتاج قوائم بادئات تتغير مع كل شبكة جديدة.

**4. الترشيح (Filtering):** منع بادئات محددة صراحة: `distribute-list` (بقائمة تحكم أو قائمة بادئات أو خريطة مسارات) على الواجهات أو على إعادة التوزيع، و`area <id> filter-list prefix` على ABR في OSPF، وقوائم البادئات وفلاتر AS-path في BGP. الترشيح دقيق، لكنه يحتاج صيانة، لذلك يُفضّل الوسم في التصاميم الكبيرة، ويُستعمل الترشيح للحالات الخاصة.

**آليات مدمجة في البروتوكولات يجب أن تعرفها:**

| البروتوكول | آلية منع الحلقات |
|---|---|
| RIP | تقسيم الأفق، التسميم، Holddown، حد 15 قفزة |
| EIGRP | DUAL وشرط الجدوى، تقسيم الأفق، Query بمقياس لانهائي، حد القفزات 100 افتراضياً |
| OSPF | SPF على خريطة كاملة؛ وبين المناطق كل الحركة عبر المنطقة 0، وABR لا يستخدم ملخصات النوع 3 القادمة من منطقة غير الـ Backbone |
| BGP (eBGP) | رفض أي تحديث يحتوي رقم AS المحلي في AS_PATH |
| BGP (iBGP) | تقسيم أفق iBGP: لا يُعاد إعلان مسار تعلمه من جار iBGP إلى جار iBGP آخر (ولذلك الشبكة الكاملة أو Route Reflector مع ORIGINATOR_ID وCLUSTER_LIST) |
| إعادة التوزيع | الوسوم، الترشيح، تعديل المسافة الإدارية |

#### مثال عملي

**أ) الوسوم عند نقطتي إعادة توزيع.** R2 وR3 حدوديان بين OSPF وEIGRP AS 100. الإعداد نفسه على كليهما (الوضع الكلاسيكي لـ EIGRP):

```text
route-map OSPF-TO-EIGRP deny 10
 match tag 90
route-map OSPF-TO-EIGRP permit 20
 set tag 110
!
route-map EIGRP-TO-OSPF deny 10
 match tag 110
route-map EIGRP-TO-OSPF permit 20
 set tag 90
!
router eigrp 100
 redistribute ospf 1 metric 1000000 10 255 1 1500 route-map OSPF-TO-EIGRP
!
router ospf 1
 redistribute eigrp 100 subnets route-map EIGRP-TO-OSPF
```

```mermaid
flowchart LR
    O["مسار OSPF أصلي"] -->|"R2: set tag 110"| E["داخل EIGRP كـ D EX tag 110"]
    E -->|"R3: match tag 110 = deny"| X["لا يعود إلى OSPF"]
    E2["مسار EIGRP أصلي"] -->|"R3: set tag 90"| O2["داخل OSPF كـ O E2 tag 90"]
    O2 -->|"R2: match tag 90 = deny"| X2["لا يعود إلى EIGRP"]
```

التحقق على R4 داخل EIGRP (مخرجات تمثيلية):

```text
R4# show ip eigrp topology 10.1.1.0/24
EIGRP-IPv4 Topology Entry for AS(100)/ID(10.0.0.4) for 10.1.1.0/24
  State is Passive, Query origin flag is 1, 2 Successor(s), FD is 5376
  Descriptor Blocks:
  10.255.24.1 (GigabitEthernet0/0), from 10.255.24.1, Send flag is 0x0
      ...
      External data:
        Originating router is 10.0.0.2
        AS number of route is 1
        External protocol is OSPF, external metric is 2
        Administrator tag is 110 (0x0000006E)
```

**ب) تقسيم الأفق على محور DMVPN.** الفرع BR1 لا يرى شبكة الفرع BR2 `10.20.2.0/24` (مخرجات تمثيلية):

```text
BR1# show ip route 10.20.2.0
% Network not in table
HUB# show ip eigrp interfaces detail Tunnel0 | include Split
  Split-horizon is enabled
HUB(config)# interface Tunnel0
HUB(config-if)# no ip split-horizon eigrp 100
%DUAL-5-NBRCHANGE: EIGRP-IPv4 100: Neighbor 172.16.0.11 (Tunnel0) is resync: split horizon changed
```

بعدها يظهر المسار على BR1 عبر المحور. وفي DMVPN Phase 2 يجب أيضاً الحفاظ على عنوان القفزة التالية الأصلي (`no ip next-hop-self eigrp 100`)، وهذا موضوع الفصل الثاني.

#### الأخطاء الشائعة

- **وسم المسارات دون رفضها:** `set tag` على الراوترين دون مقطع `deny ... match tag` يجعل الوسم بلا فائدة.
- **وسم مختلف على الراوترين الحدوديين** فلا يتعرف أحدهما على وسم الآخر.
- **إهمال الاتجاه العكسي:** منع عودة مسارات OSPF إلى OSPF دون منع عودة مسارات EIGRP إلى EIGRP.
- **تعطيل تقسيم الأفق على كل الواجهات** بدلاً من واجهة المحور متعددة النقاط فقط، فتزيد احتمالات الحلقات المؤقتة.
- **الظن أن Holddown أو 16 قفزة ينطبقان على EIGRP:** هذه آليات RIP؛ EIGRP يعتمد على DUAL.
- **إصلاح الحلقة بمسار ثابت** بدلاً من معالجة السبب في إعادة التوزيع، فتعود المشكلة مع أول تغيير في الطوبولوجيا.

#### استكشاف الأعطال

1. `traceroute <dest>`: تكرار عنوانين بالتناوب حتى انتهاء TTL علامة حلقة؛ وحدد الراوترين المتورطين.
2. على كل منهما `show ip route <prefix>`: من المصدر (`Known via`)، ومن أنشأ الإعلان (`from`)، وهل يحمل `Tag`؟
3. `show ip ospf database external <prefix>` للبحث عن `External Route Tag` و`Advertising Router`، و`show ip eigrp topology <prefix>` للبحث عن `Administrator tag` و`Originating router`.
4. `show route-map` و`show ip protocols` على الراوترين الحدوديين: هل خرائط إعادة التوزيع متطابقة ومتناظرة؟
5. لعطل تقسيم الأفق: `show ip eigrp interfaces detail <if>` يعرض حالة Split-horizon، و`show ip eigrp topology` على المحور مقارنة بالفرع.
6. في BGP: `show bgp ipv4 unicast <prefix>` لقراءة AS_PATH، و`debug bgp updates` في اللاب لرؤية رفض تحديث بسبب AS مكرر.

#### نقاط مهمة للامتحان

- تقسيم الأفق مفعل افتراضياً ويجب تعطيله لـ EIGRP على محور DMVPN أو واجهة متعددة النقاط إذا احتاجت الأطراف مسارات بعضها.
- التسميم = إعلان بمقياس لانهائي (16 في RIP)؛ والتسميم العكسي = إعادة الإعلان للمصدر بمقياس لانهائي.
- الوسوم تُضبط بـ `set tag` وتُرفض بـ `match tag` في مقطع deny، وتُحمل في OSPF E1/E2/N1/N2 وEIGRP الخارجي.
- منع الحلقات المزدوج عند نقطتي إعادة توزيع: الوسم في الاتجاهين، أو الترشيح، أو رفع المسافة الإدارية للمسارات الخارجية.
- eBGP يرفض AS_PATH الذي يحتوي AS المحلي، وiBGP لا يعيد إعلان مسارات iBGP لجار iBGP.

#### أسئلة مراجعة

1. `traceroute` إلى `10.4.50.1` يظهر `10.255.12.2` ثم `10.255.12.1` ثم `10.255.12.2` بالتناوب. ما الذي تستنتجه وما خطوتك التالية؟
   <details><summary>الإجابة</summary>حلقة بين الراوترين على الرابط `10.255.12.0/30`. افحص `show ip route 10.4.50.0` على كليهما لمعرفة مصدر كل منهما، وغالباً السبب إعادة توزيع متبادلة بلا وسوم أو بمسافة إدارية غير مناسبة.</details>
2. ضُبط `set tag 110` عند إعادة توزيع OSPF في EIGRP على R2 وR3، لكن المسارات ما زالت تعود إلى OSPF. ما الناقص؟
   <details><summary>الإجابة</summary>مقطع `deny` في خريطة `EIGRP-TO-OSPF` يطابق `tag 110` قبل مقطع permit، على الراوترين.</details>
3. في شبكة DMVPN مع EIGRP يرى كل فرع شبكات المحور فقط. ما السبب الأرجح؟
   <details><summary>الإجابة</summary>تقسيم الأفق مفعل على واجهة النفق في المحور، فلا يُعاد إعلان ما تعلمه من فرع إلى فرع آخر عبر الواجهة نفسها.</details>
4. ما الفرق بين التسميم والتسميم العكسي؟
   <details><summary>الإجابة</summary>التسميم: الراوتر الذي فقد المسار يعلنه بمقياس لانهائي لكل جيرانه. التسميم العكسي: راوتر يعيد إعلان مسار إلى الجار الذي تعلمه منه بمقياس لانهائي، كاستثناء من تقسيم الأفق، ليمنع الجار من استخدامه طريقاً بديلاً.</details>
5. فرع في AS 65010 متصل بموقعين للمزود، ولا تصله بادئات موقعه الآخر الذي يحمل AS 65010 نفسه. لماذا؟
   <details><summary>الإجابة</summary>آلية منع الحلقات في eBGP: يرفض الراوتر أي تحديث يحتوي رقم AS الخاص به في AS_PATH. الحلول: `allowas-in` على الفرع، أو `as-override` عند المزود، أو مسار افتراضي.</details>
6. لماذا يُفضّل الوسم على قوائم البادئات لمنع الحلقات في شبكة تضاف إليها شبكات باستمرار؟
   <details><summary>الإجابة</summary>لأن الوسم يصف مصدر المسار لا عنوانه، فيعمل تلقائياً على أي شبكة جديدة، بينما تحتاج قوائم البادئات تحديثاً يدوياً عند كل إضافة.</details>

#### اللابات وبنك الأسئلة

- [لاب ENARSI 04-01: خرائط المسارات وقوائم البادئات](../../../ccnp-enterprise/enarsi/04-route-maps-and-prefix-lists/labs/enarsi-lab-04-01-route-maps-prefix-lists/README.md) — المستوى المتوسط.
- [لاب ENCOR 06-01: إعادة التوزيع المتبادلة بالوسوم](../../../ccnp-enterprise/encor/06-route-redistribution/labs/encor-lab-06-01-ospf-eigrp-mutual-redistribution/README.md) — المستوى المتقدم.
- [لاب ENARSI 01-01: استكشاف أعطال OSPF متعدد المناطق](../../../ccnp-enterprise/enarsi/01-advanced-ospf/labs/enarsi-lab-01-01-ospf-troubleshooting/README.md) — المستوى المتقدم (ترشيح النوع 3).
- [لاب ENARSI 02-01: EIGRP بالوضع المسمى](../../../ccnp-enterprise/enarsi/02-advanced-eigrp/labs/enarsi-lab-02-01-eigrp-named-mode/README.md) — المستوى المتقدم (ترشيح وتقسيم أفق).
- [لاب ENARSI 05-01: إعادة التوزيع المتبادلة ومنع الحلقات](../../../ccnp-enterprise/enarsi/05-route-redistribution/labs/enarsi-lab-05-01-mutual-redistribution/README.md) — مستوى الخبير.
- لا يوجد بعد بنك أسئلة خاص بهذا الموضوع؛ استخدم [محاكي الامتحانات](../../../exam/index.html).
- [وحدة ENARSI 05](../../../ccnp-enterprise/enarsi/05-route-redistribution/README.md) و[وحدة ENARSI 04](../../../ccnp-enterprise/enarsi/04-route-maps-and-prefix-lists/README.md).
- مراجعة RIP وآلياته: [قسم RIPv2 في مناهج CCNA السابقة](../ccna-200-301-v1.1/L2-legacy-routing.md#legacy-ripv2).

<a id="topic-1.4"></a>
### 1.4 — استكشاف أعطال إعادة التوزيع بين أي بروتوكولات أو مصادر توجيه (Troubleshoot redistribution between any routing protocols or routing sources)

#### الشرح

**إعادة التوزيع (Redistribution)** هي أن يأخذ راوتر مسارات تعلّمها من **مصدر** (بروتوكول توجيه، أو مسارات ثابتة، أو شبكات متصلة) ويعلنها داخل **بروتوكول هدف**. الراوتر الذي يفعل ذلك يُسمى **الراوتر الحدودي (Boundary router)**، وفي OSPF يُسمى **ASBR**. نحتاجها عند دمج شركتين، أو الانتقال من بروتوكول إلى آخر، أو ربط فرع يعمل EIGRP بمركز يعمل OSPF، أو إدخال مسارات BGP أو مسارات ثابتة إلى IGP.

**القاعدة الذهبية: ما الذي يُعاد توزيعه فعلاً؟** الأمر `redistribute <source>` يأخذ:

1. المسارات الموجودة **في جدول التوجيه (RIB)** والمنسوبة إلى بروتوكول المصدر. مسار موجود في قاعدة بيانات OSPF لكنه خسر في جدول التوجيه أمام مسار ثابت **لن** يُعاد توزيعه من OSPF.
2. **الشبكات المتصلة** التي يعمل عليها بروتوكول المصدر (التي يغطيها أمر `network` أو المفعلة على الواجهة). أما بقية الواجهات المتصلة فتحتاج `redistribute connected`. (في IPv6 لا تُضمّن الشبكات المتصلة افتراضياً وتحتاج الكلمة `include-connected`.)

ومن نتائجها أن إعادة التوزيع **غير متعدية** داخل الراوتر الواحد: إذا أعاد راوتر توزيع RIP في EIGRP، وEIGRP في OSPF، فإن مسارات RIP لا تصل إلى OSPF؛ لأنها في جدول التوجيه منسوبة إلى RIP لا إلى EIGRP.

**المقياس الأولي (Seed metric):** البروتوكول الهدف لا يفهم مقياس المصدر، فيحتاج مقياساً ابتدائياً:

| الهدف | المقياس الافتراضي إن لم تحدده | ملاحظات |
|---|---|---|
| OSPF | 20 لأغلب المصادر، و1 للمسارات القادمة من BGP | النوع الافتراضي E2 (المقياس ثابت عبر المجال)، وE1 يضيف كلفة الطريق الداخلي |
| EIGRP | لانهائي، فلا يُعلن شيء | إلا من مسارات ثابتة ومتصلة، أو من عملية EIGRP أخرى (يُحفظ المقياس). المقياس يُكتب: bandwidth delay reliability load MTU |
| RIP | لانهائي | إلا مسارات ثابتة ومتصلة |
| BGP | يُنقل مقياس IGP إلى سمة MED | وBGP يُدخل المسارات المعاد توزيعها بأصل `?` (incomplete) |
| IS-IS | 0 | — |

لذلك أشهر عطل في ENARSI: `redistribute ospf 1` داخل `router eigrp 100` **دون** `metric` ودون `default-metric`، فلا يظهر أي مسار في EIGRP رغم أن الأمر مكتوب.

**كلمات مهمة في الأوامر:**

- `subnets` عند إعادة التوزيع في OSPF: بدونها لا يُعاد في إصدارات IOS الكلاسيكية إلا المسارات بحدودها الكلاسفلية (Classful). في IOS XE الحديث تُضاف تلقائياً، حسب الإصدار.
- `metric-type 1|2` و`tag` و`route-map` في OSPF.
- `match internal|external 1|external 2|nssa-external` عند إعادة توزيع OSPF في بروتوكول آخر. عند الإعادة إلى IGP مثل EIGRP أو RIP تُؤخذ افتراضياً المسارات الداخلية (داخل المنطقة وبين المناطق) والخارجية معاً، أما عند الإعادة إلى **BGP** فالافتراضي المسارات **الداخلية فقط**، فلا تصل مسارات `O E1/E2` إلى BGP إلا بـ `match internal external 1 external 2`. حدد `match` صراحة إن كان التصميم يحتاج، لأن معالجة NSSA قد تختلف حسب الإصدار.
- `default-metric` يضبط مقياساً افتراضياً لكل عمليات إعادة التوزيع في البروتوكول.
- BGP: لا يُعاد توزيع مسارات **iBGP** في IGP افتراضياً (لمنع الحلقات)، ويغير ذلك `bgp redistribute-internal` بحذر شديد. ولا يُعاد توزيع المسار الافتراضي في OSPF إلا بـ `default-information originate`.
- OSPF: لا يمكن إعادة التوزيع داخل **منطقة Stub أو Totally stubby** لأنها لا تقبل إعلانات النوع 5؛ نحتاج **NSSA** حيث تُولّد إعلانات النوع 7 ويحولها ABR إلى النوع 5.

**ما يحدث بعد إعادة التوزيع في كل هدف:** في OSPF تظهر المسارات `O E2` أو `O E1` (أو `O N2/N1` في NSSA)، وفي EIGRP تظهر `D EX` بمسافة 170، وفي BGP تظهر بأصل `?`. ومع **نقطتي إعادة توزيع** تظهر مشكلتان كلاسيكيتان: **التوجيه غير المثالي (Suboptimal routing)** و**الحلقات**، وسببهما المسافة الإدارية (القسم 1.1) وعودة المسارات إلى مصدرها (القسم 1.3). أدوات الحل: الوسوم، والترشيح، وتعديل المسافة، أو جعل نقطة واحدة فقط تعيد التوزيع في اتجاه معين.

```mermaid
flowchart LR
    subgraph OSPF["OSPF area 0"]
      R1["R1 ASBR لـ BGP"]
    end
    subgraph EIGRP["EIGRP AS 100"]
      R4["R4"]
    end
    R1 --- R2["R2 حدودي"] --- R4
    R1 --- R3["R3 حدودي"] --- R4
    R5["R5 شريك AS 65100"] -- "eBGP" --- R1
```

#### مثال عملي

على R2 نعيد توزيع OSPF في EIGRP ونسينا المقياس (مخرجات تمثيلية):

```text
R2(config)# router eigrp 100
R2(config-router)# redistribute ospf 1
R4# show ip route eigrp | include EX
R4#
```

لا شيء. نفحص على R2:

```text
R2# show ip protocols | section eigrp
Routing Protocol is "eigrp 100"
  Outgoing update filter list for all interfaces is not set
  Incoming update filter list for all interfaces is not set
  Default networks flagged in outgoing updates
  Redistributing: ospf 1
  EIGRP-IPv4 Protocol for AS(100)
    Metric weight K1=1, K2=0, K3=1, K4=0, K5=0
...
R2# show ip eigrp topology 10.1.1.0/24
% IP-EIGRP (AS 100): Route not in topology table
```

إعادة التوزيع مضبوطة، لكن المسار لم يدخل جدول الطوبولوجيا لأن مقياسه لانهائي (صياغة رسالة «غير موجود في جدول الطوبولوجيا» تختلف حسب الإصدار). الإصلاح:

```text
R2(config)# router eigrp 100
R2(config-router)# redistribute ospf 1 metric 1000000 10 255 1 1500
R4# show ip route 10.1.1.0
Routing entry for 10.1.1.0/24
  Known via "eigrp 100", distance 170, metric 5376, type external
  Redistributing via eigrp 100
  Last update from 10.255.24.1 on GigabitEthernet0/0
```

القيم الخمس: عرض نطاق 1000000 kbps (أي 1 Gbps)، وتأخير 10 (بوحدة عشرات الميكروثانية أي 100 ميكروثانية)، وموثوقية 255، وحمل 1، وMTU 1500.

ثم في الاتجاه الآخر، وفي R1 نعيد توزيع بادئة الشريك من BGP في OSPF:

```text
R2(config)# router ospf 1
R2(config-router)# redistribute eigrp 100 subnets metric-type 1 tag 90
R1(config)# ip prefix-list PARTNER seq 5 permit 192.0.2.0/24
R1(config)# route-map BGP-TO-OSPF permit 10
R1(config-route-map)#  match ip address prefix-list PARTNER
R1(config-route-map)#  set metric 50
R1(config)# router ospf 1
R1(config-router)# redistribute bgp 65001 subnets route-map BGP-TO-OSPF

R3# show ip ospf database external 192.0.2.0
  LS Type: AS External Link
  Link State ID: 192.0.2.0 (External Network Number )
  Advertising Router: 10.0.0.1
  Network Mask: /24
        Metric Type: 2 (Larger than any link state path)
        Metric: 50
        Forward Address: 0.0.0.0
        External Route Tag: ...
```

ثم نتحقق من أن الشبكة لا تعاني توجيهاً غير مثالي بين R2 وR3 (القسم 1.1) وأن الوسوم تمنع العودة (القسم 1.3).

#### الأخطاء الشائعة

- **غياب المقياس الأولي** عند إعادة التوزيع في EIGRP أو RIP.
- **نسيان `subnets`** في OSPF على إصدارات IOS القديمة، فتغيب كل الشبكات غير الكلاسفلية.
- **إعادة التوزيع في منطقة Stub** والتساؤل عن غياب المسارات؛ يجب أن تكون NSSA.
- **توقع أن تنتقل مسارات iBGP إلى IGP** عند `redistribute bgp`، بينما تُعاد مسارات eBGP فقط افتراضياً.
- **إعادة توزيع BGP كاملاً (جدول الإنترنت) في IGP**، فينهار IGP؛ رشّح دائماً بقائمة بادئات.
- **نسيان الشبكات المتصلة** غير المشمولة بأمر `network`، أو في IPv6 نسيان `include-connected`.
- **إعادة توزيع متبادلة عند نقطتين دون وسوم أو تعديل مسافة**.
- **عنوان التمرير (Forward Address)** في إعلانات النوع 5 يشير إلى شبكة غير معروفة داخل OSPF، فلا يُثبّت المسار.

#### استكشاف الأعطال

1. **على الراوتر الحدودي:** هل المسار في جدول التوجيه منسوباً للمصدر؟ `show ip route <prefix>`. إن لم يكن، فلن يُعاد توزيعه.
2. `show ip protocols`: تأكد من سطر `Redistributing:` ومن المقياس والخريطة.
3. **في قاعدة الهدف:** `show ip eigrp topology <prefix>` أو `show ip ospf database external <prefix>` أو `show bgp ipv4 unicast <prefix>`. وجود المسار في القاعدة وغيابه عن الجيران يعني مشكلة إعلان؛ غيابه من القاعدة على الراوتر الحدودي يعني مشكلة مقياس أو خريطة.
4. `show route-map` و`show ip prefix-list detail` لمعرفة ما يُرفض.
5. `show ip ospf` على الراوتر الحدودي يجب أن يحتوي `It is an autonomous system boundary router`، و`show ip ospf border-routers` على بقية الراوترات يجب أن يعرض ASBR.
6. `traceroute` من عدة نقاط للكشف عن التوجيه غير المثالي والحلقات.
7. `debug ip routing` لمراقبة تذبذب المسارات بين المصدرين، وهي علامة كلاسيكية لمشكلة نقطتي إعادة توزيع.

#### نقاط مهمة للامتحان

- إعادة التوزيع تأخذ من جدول التوجيه، لا من قاعدة بيانات البروتوكول؛ وهي غير متعدية داخل الراوتر.
- المقياس الافتراضي في OSPF هو 20 (و1 من BGP) والنوع E2؛ وفي EIGRP وRIP لانهائي عدا الثابت والمتصل.
- مقياس EIGRP عند إعادة التوزيع خمس قيم: bandwidth (kbps) وdelay (عشرات µs) وreliability وload وMTU.
- مسارات iBGP لا تُعاد توزيعها في IGP افتراضياً؛ والمسار الافتراضي في OSPF يحتاج `default-information originate`.
- OSPF الخارجي يظهر O E2/E1، وEIGRP الخارجي D EX بمسافة 170، وBGP بأصل `?`.
- لا إعادة توزيع داخل Stub؛ استخدم NSSA (النوع 7).

#### أسئلة مراجعة

1. ضُبط `redistribute static` داخل `router eigrp 100`، ودون مقياس. هل تظهر المسارات الثابتة؟
   <details><summary>الإجابة</summary>نعم؛ المسارات الثابتة والمتصلة استثناء يأخذ مقياساً مشتقاً من الواجهة. المقياس اللانهائي يخص المسارات القادمة من بروتوكولات توجيه أخرى.</details>
2. على راوتر حدودي توجد `10.30.0.0/24` في قاعدة بيانات OSPF، لكن جدول التوجيه يعرضها كمسار ثابت. هل تظهر في EIGRP بعد `redistribute ospf 1 metric ...`؟
   <details><summary>الإجابة</summary>لا، لأن المسار في جدول التوجيه منسوب إلى static وليس إلى OSPF. يجب إعادة توزيع static أو إزالة المسار الثابت.</details>
3. راوتر يعيد توزيع RIP في EIGRP، وEIGRP في OSPF. هل تظهر شبكات RIP في OSPF؟
   <details><summary>الإجابة</summary>لا، إعادة التوزيع غير متعدية داخل الراوتر. يجب إضافة `redistribute rip subnets` تحت OSPF مباشرة.</details>
4. أُعيد توزيع شبكة في OSPF على راوتر في منطقة Totally stubby، ولم يظهر أي مسار خارجي في المنطقة. لماذا؟
   <details><summary>الإجابة</summary>المناطق Stub وTotally stubby لا تقبل إعلانات النوع 5. يجب تحويل المنطقة إلى NSSA (أو Totally NSSA) لتُحمل المسارات كإعلانات النوع 7.</details>
5. ما الفرق بين E1 وE2 عند اختيار مخرج من بين ASBR اثنين يعلنان البادئة نفسها بالمقياس الأولي نفسه؟
   <details><summary>الإجابة</summary>في E2 يبقى المقياس ثابتاً فيُكسر التعادل بأقل كلفة إلى ASBR (Forward metric). في E1 يُضاف الطريق الداخلي إلى المقياس فيُختار الأقرب مباشرة. وإذا وُجد E1 وE2 للبادئة نفسها فـ E1 يُفضّل دائماً.</details>
6. بعد `redistribute bgp 65001 subnets` في OSPF ظهرت بادئات eBGP فقط، وغابت بادئات يتعلمها R1 من جاره iBGP. لماذا؟
   <details><summary>الإجابة</summary>IOS لا يعيد توزيع مسارات iBGP في IGP افتراضياً لمنع الحلقات؛ يحتاج ذلك `bgp redistribute-internal` وهو مقصود في حالات خاصة فقط.</details>

#### اللابات وبنك الأسئلة

- [لاب ENCOR 06-01: إعادة التوزيع المتبادلة بين OSPF وEIGRP](../../../ccnp-enterprise/encor/06-route-redistribution/labs/encor-lab-06-01-ospf-eigrp-mutual-redistribution/README.md) — المستوى المتقدم.
- [لاب ENARSI 05-01: إعادة التوزيع المتبادلة OSPF/EIGRP/BGP](../../../ccnp-enterprise/enarsi/05-route-redistribution/labs/enarsi-lab-05-01-mutual-redistribution/README.md) — مستوى الخبير.
- [لاب ENARSI 10-01: عشر تذاكر استكشاف أعطال متعددة البروتوكولات](../../../ccnp-enterprise/enarsi/10-advanced-troubleshooting/labs/enarsi-lab-10-01-capstone-troubleshooting/README.md) — مستوى الخبير.
- لا يوجد بعد بنك أسئلة خاص بهذا الموضوع؛ استخدم [محاكي الامتحانات](../../../exam/index.html).
- [وحدة ENARSI 05: إعادة توزيع المسارات](../../../ccnp-enterprise/enarsi/05-route-redistribution/README.md) و[وحدة ENCOR 06](../../../ccnp-enterprise/encor/06-route-redistribution/README.md).
- أقسام مرتبطة: [1.1 المسافة الإدارية](#topic-1.1) و[1.2 خرائط المسارات](#topic-1.2) و[1.3 منع الحلقات](#topic-1.3).

<a id="topic-1.5"></a>
### 1.5 — استكشاف أعطال التلخيص اليدوي والتلقائي في أي بروتوكول توجيه (Troubleshoot manual and auto-summarization with any routing protocol)

#### الشرح

**التلخيص (Summarization)** هو إعلان بادئة واحدة أقصر تغطي عدة بادئات أطول، مثل إعلان `10.4.0.0/21` بدلاً من ثماني شبكات `/24`. فوائده: جداول توجيه أصغر، وتحديثات أقل، و**عزل عدم الاستقرار**: إذا تذبذبت شبكة داخل الملخص لا يتغير الملخص، فلا تُعاد حسابات بقية الشبكة. وفي EIGRP يحدّ التلخيص من **نطاق الاستعلامات (Query scope)** فيقلل احتمال Stuck-in-Active. ثمنه أن الراوتر البعيد يفقد التفاصيل، فقد يختار مخرجاً غير مثالي، وقد يُرسل حركة إلى شبكة غير موجودة فتُسقط عند الملخِّص.

**نوعا التلخيص:**

- **التلقائي (Auto-summarization):** يلخص البروتوكول تلقائياً عند **الحدود الكلاسفلية (Classful boundary)** حين يعلن شبكة من فئة رئيسية عبر واجهة في فئة رئيسية أخرى. مثلاً `172.16.1.0/24` تُعلن كـ `172.16.0.0/16` عبر رابط `10.x`. يسبب ذلك مشكلة **الشبكات غير المتصلة (Discontiguous networks)**: موقعان يحملان شبكات فرعية من `172.16.0.0` ويفصل بينهما رابط `10.x`، فيعلن كل منهما `172.16.0.0/16`، ويتلقى راوتر الوسط ملخصين متساويين فيوزع الحمل بينهما أو يختار الخاطئ. في EIGRP صار التلخيص التلقائي **معطلاً افتراضياً منذ IOS 15.0**، ويبقى الأمر `auto-summary` متاحاً. في RIPv2 الأمر `auto-summary` موجود ويجب التحقق منه في `show ip protocols` لأن افتراضيه يختلف حسب الإصدار. OSPF **لا يدعم** التلخيص التلقائي إطلاقاً، وBGP يملك أمر `auto-summary` المعطل افتراضياً في الإصدارات الحديثة ولا يؤثر إلا على المسارات المعاد توزيعها.
- **اليدوي (Manual summarization):** يحدده المهندس بدقة، وفي المكان الذي يريده.

**التلخيص اليدوي في كل بروتوكول:**

| البروتوكول | أين | الأمر | ملاحظات |
|---|---|---|---|
| EIGRP كلاسيكي | أي واجهة خارجة | `ip summary-address eigrp 100 10.4.0.0 255.255.248.0` | على الواجهة |
| EIGRP مسمى | `af-interface` | `summary-address 10.4.0.0 255.255.248.0` | ويقبل `leak-map` |
| OSPF بين المناطق | **ABR** فقط | `area 1 range 10.4.0.0 255.255.248.0 [not-advertise] [cost n]` | يلخص LSA النوع 1 و2 للمنطقة المذكورة إلى النوع 3 |
| OSPF خارجي | **ASBR** (أو ABR يترجم NSSA) | `summary-address 192.0.2.0 255.255.255.0 [not-advertise] [tag n]` | يلخص LSA النوع 5 أو 7 |
| BGP | أي راوتر BGP | `aggregate-address 10.4.0.0 255.255.248.0 [summary-only] [as-set]` | يحتاج مكوّناً واحداً على الأقل في جدول BGP |
| RIP | الواجهة | `ip summary-address rip 10.4.0.0 255.255.248.0` | — |

**سلوك الملخص في EIGRP:** يُعلن الملخص ما دام **مكوّن واحد على الأقل** موجوداً في جدول الطوبولوجيا، ويأخذ **أقل مقياس** بين المكونات (أو قيمة ثابتة بـ `summary-metric` في الوضع المسمى، لمنع تذبذب المقياس). وتختفي المكونات الأطول من الإعلان على تلك الواجهة. ويثبّت الملخِّص محلياً **مسار تجاهل (Discard route)** إلى `Null0` بمسافة إدارية **5**، فأي حزمة لوجهة داخل الملخص لا يوجد لها مسار أدق تُسقط بدلاً من أن تتبع المسار الافتراضي وتسبب حلقة. والأداة **`leak-map`** تسمح بتسريب بادئات محددة أطول مع الملخص (مثلاً لجعل مسار معين مفضلاً عبر رابط بعينه).

**سلوك الملخص في OSPF:** الأمر `area X range` يُكتب على ABR وX هي **المنطقة التي توجد فيها المكونات** وليس المنطقة التي يُرسل إليها الملخص. والأمر `summary-address` يعمل على ASBR فقط. ويثبّت OSPF أيضاً مسار تجاهل إلى Null0 (يمكن تعطيله بـ `no discard-route internal|external`). والكلمة `not-advertise` تجعل الأمر أداة **ترشيح**: لا يُعلن الملخص ولا مكوناته.

**سلوك BGP:** بدون `summary-only` يُعلن الملخص **والمكونات** معاً، وهي مفاجأة شائعة. الكلمة `as-set` تحفظ أرقام AS من المكونات لمنع الحلقات، لكنها تجعل الملخص يتغير مع كل تغيّر في المكونات.

**IPv6:** المبادئ نفسها: في EIGRP بالوضع المسمى `summary-address 2001:db8:4::/48` تحت `af-interface` في عائلة IPv6، وفي OSPFv3 `area 1 range 2001:db8:4::/48` تحت عائلة العناوين.

```mermaid
flowchart LR
    subgraph A1["Area 1"]
      N["10.4.0.0/24 ... 10.4.7.0/24"]
    end
    N --> ABR["ABR: area 1 range 10.4.0.0 255.255.248.0"]
    ABR -->|"LSA نوع 3 واحد 10.4.0.0/21"| A0["Area 0"]
    ABR -.-> D["Null0 discard route محلياً"]
```

#### مثال عملي

**حساب الملخص:** الشبكات `10.4.0.0/24` حتى `10.4.7.0/24` ثماني شبكات متتالية تبدأ بحد قابل للقسمة على 8، فالملخص `10.4.0.0/21` والقناع `255.255.248.0` (والـ wildcard `0.0.7.255`). يتحقق ذلك لأن 8 شبكات `/24` = 2³ فنطرح 3 من 24.

**EIGRP بالوضع المسمى على R4** نحو R2:

```text
R4(config)# router eigrp ENT
R4(config-router)# address-family ipv4 unicast autonomous-system 100
R4(config-router-af)# af-interface GigabitEthernet0/0
R4(config-router-af-interface)# summary-address 10.4.0.0 255.255.248.0
%DUAL-5-NBRCHANGE: EIGRP-IPv4 100: Neighbor 10.255.24.1 (GigabitEthernet0/0) is resync: summary configured

R4# show ip route 10.4.0.0 255.255.248.0
Routing entry for 10.4.0.0/21
  Known via "eigrp 100", distance 5, metric 2816, type internal
  Routing Descriptor Blocks:
  * directly connected, via Null0

R2# show ip route eigrp | include 10.4.
D        10.4.0.0/21 [90/3072] via 10.255.24.2, 00:00:41, GigabitEthernet0/1
```

**OSPF على ABR:** المكونات في المنطقة 1، فالأمر:

```text
ABR(config)# router ospf 1
ABR(config-router)# area 1 range 10.4.0.0 255.255.248.0
ABR# show ip ospf | begin Area 1
    Area 1
        Number of interfaces in this area is 2
        ...
        Area ranges are
           10.4.0.0/21 Active(2) Advertise
```

الكلمة `Active` تعني أن مكوناً واحداً على الأقل موجود، فيُعلن الملخص. لو ظهرت `Passive` فلا توجد مكونات ولا يُعلن شيء.

#### الأخطاء الشائعة

- **`area range` بالمنطقة الخطأ:** كتابة `area 0 range` لمكونات تقع في المنطقة 1.
- **تلخيص OSPF على راوتر داخلي** ليس ABR ولا ASBR؛ الأمر يُقبل ولا يفعل شيئاً.
- **استخدام `area range` لتلخيص مسارات خارجية** أو `summary-address` لمسارات بين المناطق.
- **قناع خاطئ** فيغطي الملخص شبكات لا يملكها الراوتر، فيحدث «ثقب أسود» (Black hole) بسبب Null0، أو لا يغطي كل المكونات فتتسرب بادئات.
- **نسيان `summary-only` في BGP** فتُعلن المكونات مع الملخص.
- **التلخيص التلقائي مفعل** في شبكة غير متصلة كلاسفلياً.
- **ملخصان من موقعين** يغطيان الشبكات نفسها، فيُرسل الراوتر البعيد حركة إلى موقع لا يملك الشبكة الفعلية فتُسقط على Null0 هناك.

#### استكشاف الأعطال

1. `show ip protocols`: يعرض `Automatic Summarization: disabled` أو `enabled`، ويعرض في EIGRP عناوين التلخيص لكل واجهة.
2. على الملخِّص: `show ip route <summary> <mask>` يجب أن يعرض `via Null0` (AD 5 في EIGRP). غيابه يعني أن لا مكونات أو أن الأمر غير مطبق.
3. `show ip eigrp topology <summary>/<len>` يعرض الملخص ومقياسه، و`show ip ospf` يعرض `Area ranges` مع `Active` أو `Passive`.
4. على الجار: `show ip route longer-prefixes` لمعرفة ما يصل فعلاً: الملخص فقط أم المكونات أيضاً.
5. `show ip ospf database summary <prefix>` و`show ip ospf database external <prefix>` لرؤية الإعلانات المولدة.
6. في BGP: `show bgp ipv4 unicast <aggregate>` يعرض `atomic-aggregate` و`aggregated by`، وتحقق من وسم `s` (suppressed) على المكونات.
7. اختبر بـ `traceroute` لوجهة داخل الملخص غير موجودة: إن انتهت الحزمة عند الملخِّص فـ Null0 يعمل كما يجب.

#### نقاط مهمة للامتحان

- EIGRP: التلخيص التلقائي معطل افتراضياً منذ IOS 15.0؛ الملخص اليدوي على الواجهة، ومسار Null0 بمسافة 5، ومقياس الملخص = أقل مقياس بين المكونات.
- OSPF: لا تلخيص تلقائي؛ `area range` على ABR (المنطقة = منطقة المكونات)، و`summary-address` على ASBR.
- `not-advertise` يحوّل أمر التلخيص في OSPF إلى أداة ترشيح.
- BGP: `aggregate-address` يحتاج مكوناً في جدول BGP، و`summary-only` يكتم المكونات، و`as-set` يحفظ معلومات AS.
- يُعلن الملخص ما دام مكوّن واحد على الأقل موجوداً.
- `leak-map` في EIGRP يسرّب بادئات محددة مع الملخص.

#### أسئلة مراجعة

1. ما الملخص الأدق للشبكات `172.16.16.0/24` حتى `172.16.19.0/24`؟
   <details><summary>الإجابة</summary>`172.16.16.0/22` بقناع `255.255.252.0`؛ أربع شبكات `/24` متتالية تبدأ بـ 16 القابل للقسمة على 4.</details>
2. ABR بين المنطقة 0 والمنطقة 2 يحمل `area 0 range 10.20.0.0 255.255.0.0`، والشبكات `10.20.x.0/24` في المنطقة 2. لماذا لا يصل الملخص إلى المنطقة 0؟
   <details><summary>الإجابة</summary>لأن الأمر يجب أن يذكر المنطقة التي تقع فيها المكونات: `area 2 range 10.20.0.0 255.255.0.0`.</details>
3. بعد تلخيص EIGRP على R4 تفشل حركة إلى `10.4.6.0/24` التي أُزيلت مؤقتاً، وتنتهي `traceroute` عند R4. هل هذا عطل؟
   <details><summary>الإجابة</summary>لا، هذا سلوك مقصود: مسار Null0 يسقط الحركة إلى أجزاء الملخص غير الموجودة بدلاً من إرسالها عبر المسار الافتراضي وتكوين حلقة.</details>
4. ضُبط `aggregate-address 10.4.0.0 255.255.248.0` في BGP، فرأى الجار الملخص وثماني بادئات `/24`. ما الإصلاح؟
   <details><summary>الإجابة</summary>إضافة `summary-only` لكتم المكونات، أو ترشيحها بـ `suppress-map` أو بقائمة بادئات خارجة.</details>
5. شبكتان `172.16.1.0/24` و`172.16.2.0/24` في موقعين مفصولين برابط `10.1.1.0/30`، ويعمل بينهما EIGRP على راوتر قديم، ويرى راوتر الوسط `172.16.0.0/16` من الطرفين. ما السبب وما الحل؟
   <details><summary>الإجابة</summary>التلخيص التلقائي مفعل مع شبكة غير متصلة كلاسفلياً. الحل `no auto-summary` على الراوترات الطرفية.</details>
6. يظهر `10.4.0.0/21 Passive Advertise` في `show ip ospf` على ABR. ماذا يعني؟
   <details><summary>الإجابة</summary>لا يوجد أي مكون داخل المدى في المنطقة المعنية، فلا يُولّد ABR الملخص. تحقق من المنطقة المكتوبة ومن وجود الشبكات.</details>

#### اللابات وبنك الأسئلة

- [لاب ENCOR 03-01: OSPF متعدد المناطق مع Stub وNSSA وتلخيص](../../../ccnp-enterprise/encor/03-ospf-advanced/labs/encor-lab-03-01-multi-area-ospf-stub-nssa/README.md) — المستوى المتقدم.
- [لاب ENARSI 01-01: استكشاف أعطال OSPF متعدد المناطق والتلخيص](../../../ccnp-enterprise/enarsi/01-advanced-ospf/labs/enarsi-lab-01-01-ospf-troubleshooting/README.md) — المستوى المتقدم.
- [لاب ENCOR 04-01: EIGRP بالوضع المسمى مع Variance وStub وتلخيص](../../../ccnp-enterprise/encor/04-eigrp/labs/encor-lab-04-01-eigrp-named-mode-variance-stub/README.md) — المستوى المتوسط.
- لا يوجد بعد بنك أسئلة خاص بهذا الموضوع؛ استخدم [محاكي الامتحانات](../../../exam/index.html).
- [وحدة ENARSI 01: OSPF المتقدم](../../../ccnp-enterprise/enarsi/01-advanced-ospf/README.md) و[وحدة ENARSI 02: EIGRP المتقدم](../../../ccnp-enterprise/enarsi/02-advanced-eigrp/README.md).
- مراجعة: [OSPF متعدد المناطق في مناهج CCNA السابقة](../ccna-200-301-v1.1/L2-legacy-routing.md#legacy-ospf-multiarea).

<a id="topic-1.6"></a>
### 1.6 — إعداد التوجيه المعتمد على السياسة والتحقق منه (Configure and verify policy-based routing)

#### الشرح

التوجيه العادي يقرر بناءً على **عنوان الوجهة فقط**: يبحث عن أطول تطابق في جدول التوجيه. أما **التوجيه المعتمد على السياسة (Policy-Based Routing – PBR)** فيسمح بقرار مبني على خصائص أخرى في الحزمة: **عنوان المصدر**، أو البروتوكول والمنفذ (مثل HTTP أو VoIP)، أو طول الحزمة، فيتجاوز جدول التوجيه للحركة المطابقة. أمثلة الاستخدام: إرسال حركة الضيوف عبر خط إنترنت رخيص وحركة الموظفين عبر خط MPLS، أو إرسال حركة نسخ احتياطي كبيرة عبر رابط مخصص، أو تمرير حركة معينة إلى جهاز فحص (Firewall أو Proxy).

**مكونات PBR:**

1. **قائمة تحكم (ACL)** غالباً ممتدة (Extended) تصف الحركة: مصدر ووجهة وبروتوكول ومنفذ.
2. **خريطة مسارات (Route map)**: `match ip address <acl>` (ويمكن `match length <min> <max>`)، ثم إجراء `set`.
3. **تطبيق الخريطة على الواجهة الداخلة** للحركة: `ip policy route-map <name>`. PBR يعمل على الحزم **الواصلة** إلى الواجهة، وليس على الخارجة منها. والحركة التي يولدها الراوتر نفسه (مثل ping منه) لا تمر عبر واجهة داخلة، فتحتاج أمراً منفصلاً عاماً: `ip local policy route-map <name>`.

**معنى permit وdeny في PBR:** الحزمة التي تطابق مقطع **permit** تُوجَّه حسب `set`. والحزمة التي تطابق مقطع **deny**، أو لا تطابق أي مقطع، **تُوجَّه عادياً** حسب جدول التوجيه، ولا تُسقط. هذا يختلف عن استخدام الخريطة في الترشيح.

**إجراءات set وترتيب أولويتها:**

| الإجراء | المعنى |
|---|---|
| `set ip next-hop <ip>` | أرسل إلى هذه القفزة التالية (يجب أن تكون متصلة مباشرة)؛ يتقدم على جدول التوجيه |
| `set interface <if>` | أرسل عبر هذه الواجهة (مناسب للروابط نقطة إلى نقطة) |
| `set ip default next-hop <ip>` | استخدمها **فقط إذا لم يوجد** في جدول التوجيه مسار صريح للوجهة (المسار الافتراضي لا يُعد صريحاً) |
| `set default interface <if>` | مثلها ولكن بالواجهة |
| `set ip next-hop verify-availability <ip> <seq> track <n>` | استخدم القفزة فقط إذا كان كائن التتبع (Track) في حالة Up |
| `set ip next-hop recursive <ip>` | قفزة تالية غير متصلة مباشرة يُبحث عنها في جدول التوجيه |

الترتيب عند وجود أكثر من إجراء: `ip next-hop` ثم `interface`، ثم جدول التوجيه العادي، ثم `ip default next-hop` ثم `default interface`. والقاعدة المهمة: إن كانت القفزة التالية في `set ip next-hop` غير متاحة (الواجهة نحوها Down) تنتقل الحزمة إلى الخيار التالي أو إلى التوجيه العادي. لكن إن كانت الواجهة Up والجهاز البعيد معطلاً، فـ PBR لا يعرف، فيستمر في الإرسال إلى «ثقب أسود». الحل: ربط القفزة التالية بـ **IP SLA** وكائن تتبع عبر `verify-availability`.

**IPv6:** المبدأ نفسه: `ipv6 access-list` و`match ipv6 address` و`set ipv6 next-hop`، ثم `ipv6 policy route-map` على الواجهة.

**الأداء:** في IOS وIOS XE الحديثة يُنفذ PBR ضمن **CEF** (Fast/CEF-switched PBR)، فلا يُبطئ الراوتر كما كان قديماً، لكن قوائم التحكم الطويلة جداً قد تؤثر في المنصات البرمجية.

```mermaid
flowchart TD
    P["حزمة تصل إلى واجهة عليها ip policy"] --> M{"تطابق مقطع permit؟"}
    M -- "لا أو deny" --> N["توجيه عادي بجدول التوجيه"]
    M -- "نعم" --> S{"set ip next-hop متاحة؟"}
    S -- "نعم" --> F["أرسل إلى القفزة المحددة"]
    S -- "لا" --> N
```

#### مثال عملي

راوتر الفرع R1: شبكة الموظفين `10.10.10.0/24` على Gi0/1.10 وشبكة الضيوف `10.10.20.0/24` على Gi0/1.20. المسار الافتراضي عبر MPLS `192.0.2.1`. نريد أن تخرج حركة الضيوف عبر خط الإنترنت `198.51.100.1`، بشرط أن يكون الخط حياً، وإلا تعود إلى التوجيه العادي.

```text
R1(config)# ip sla 10
R1(config-ip-sla)#  icmp-echo 198.51.100.1 source-interface GigabitEthernet0/2
R1(config-ip-sla-echo)#  frequency 10
R1(config)# ip sla schedule 10 life forever start-time now
R1(config)# track 10 ip sla 10 reachability
!
R1(config)# ip access-list extended GUEST-TRAFFIC
R1(config-ext-nacl)#  deny   ip 10.10.20.0 0.0.0.255 10.0.0.0 0.255.255.255
R1(config-ext-nacl)#  permit ip 10.10.20.0 0.0.0.255 any
!
R1(config)# route-map PBR-GUEST permit 10
R1(config-route-map)#  match ip address GUEST-TRAFFIC
R1(config-route-map)#  set ip next-hop verify-availability 198.51.100.1 1 track 10
!
R1(config)# interface GigabitEthernet0/1.20
R1(config-subif)#  ip policy route-map PBR-GUEST
```

سطر `deny` في القائمة يجعل حركة الضيوف إلى الشبكات الداخلية `10.0.0.0/8` لا تطابق المقطع، فتُوجَّه عادياً.

التحقق (مخرجات تمثيلية):

```text
R1# show ip policy
Interface      Route map
Gi0/1.20       PBR-GUEST

R1# show route-map PBR-GUEST
route-map PBR-GUEST, permit, sequence 10
  Match clauses:
    ip address (access-lists): GUEST-TRAFFIC
  Set clauses:
    ip next-hop verify-availability 198.51.100.1 1 track 10  [up]
  Policy routing matches: 1532 packets, 211874 bytes

R1# show track 10
Track 10
  IP SLA 10 reachability
  Reachability is Up
```

اختبار مقصود من جهاز ضيف بـ `traceroute 203.0.113.10` يجب أن يظهر `198.51.100.1` قفزةً أولى بعد R1. وعند قطع خط الإنترنت تتحول حالة التتبع إلى Down وتظهر `[down]` بجانب القفزة، وتعود الحركة إلى MPLS عبر المسار الافتراضي.

ولاختبار PBR من الراوتر نفسه (مثلاً ping بمصدر شبكة الضيوف) لا يكفي `ip policy` على الواجهة، بل نحتاج `ip local policy route-map PBR-GUEST`.

#### الأخطاء الشائعة

- **تطبيق السياسة على الواجهة الخطأ:** وضعها على الواجهة الخارجة نحو الإنترنت بدلاً من الواجهة الداخلة من الضيوف.
- **اختبار PBR بـ ping من الراوتر نفسه** وتوقع أن يعمل دون `ip local policy`.
- **قفزة تالية غير متصلة مباشرة** في `set ip next-hop` دون `recursive`.
- **الخلط بين `set ip next-hop` و`set ip default next-hop`:** الثاني لا يُطبق إطلاقاً إذا وُجد مسار صريح للوجهة في الجدول، فيبدو PBR «لا يعمل».
- **ACL قياسية تطابق المصدر فقط** بينما المطلوب التفريق حسب المنفذ أو الوجهة.
- **غياب التتبع**، فعند تعطل الجهاز البعيد مع بقاء الواجهة Up تضيع حركة الضيوف.
- **نسيان أن الحركة العائدة** لا تمر بـ PBR إلا إن طُبقت سياسة على واجهة دخولها، فتظهر مسارات غير متناظرة قد يرفضها جدار ناري أو NAT.

#### استكشاف الأعطال

1. `show ip policy`: هل الخريطة مطبقة على الواجهة الصحيحة؟
2. `show route-map <name>`: عداد `Policy routing matches` يجب أن يزيد مع الحركة. ثبات العداد على صفر يعني أن الحركة لا تطابق القائمة أو لا تدخل من هذه الواجهة.
3. `show access-lists <name>`: عدادات الأسطر تكشف أي سطر طابق.
4. `show track` و`show ip sla statistics` إذا استُخدم `verify-availability`.
5. `debug ip policy` (بحذر، ومع قائمة تحكم في الشبكات الحية) يعرض لكل حزمة `policy match` و`policy routed` أو `policy rejected -- normal forwarding`.
6. `traceroute` من جهاز في الشبكة المصدر لا من الراوتر، ثم قارن بجهاز من شبكة أخرى.
7. تحقق من NAT: إن خرجت حركة عبر رابط إنترنت يحتاج NAT، يجب أن تشمل قاعدة NAT تلك الواجهة الخارجة.

#### نقاط مهمة للامتحان

- PBR يُطبَّق **على الواجهة الداخلة** بـ `ip policy route-map`، وللحركة المولدة محلياً `ip local policy route-map`.
- permit = توجيه حسب set؛ deny أو عدم المطابقة = توجيه عادي (لا إسقاط).
- `set ip next-hop` يتقدم على جدول التوجيه، و`set ip default next-hop` يُستخدم فقط عند غياب مسار صريح.
- `verify-availability` مع `track` وIP SLA يمنع إرسال الحركة إلى قفزة ميتة.
- التحقق: `show ip policy` و`show route-map` (عداد المطابقات) و`debug ip policy`.

#### أسئلة مراجعة

1. طُبقت `ip policy route-map PBR` على الواجهة نحو مزود الإنترنت، والعداد لا يزيد. لماذا؟
   <details><summary>الإجابة</summary>PBR يعالج الحزم الداخلة إلى الواجهة، والحركة الصادرة من المستخدمين تدخل من الواجهة الداخلية؛ يجب نقل الأمر إلى واجهة المستخدمين.</details>
2. خريطة فيها `set ip default next-hop 198.51.100.1`، والراوتر يملك مساراً تعلمه من OSPF للوجهة `203.0.113.0/24`. إلى أين تذهب الحركة المطابقة؟
   <details><summary>الإجابة</summary>حسب مسار OSPF، لأن `default next-hop` يُستخدم فقط إذا لم يوجد مسار صريح للوجهة.</details>
3. ماذا يحدث لحزمة تطابق مقطع `deny` في خريطة PBR؟
   <details><summary>الإجابة</summary>تُوجَّه بجدول التوجيه العادي ولا تُسقط.</details>
4. أوقف المزود الثاني جهازه لكن رابط Ethernet بقي Up، وضاعت حركة الضيوف. كيف تمنع ذلك؟
   <details><summary>الإجابة</summary>باستخدام IP SLA يختبر القفزة التالية وكائن تتبع، ثم `set ip next-hop verify-availability <ip> <seq> track <n>` لتتوقف السياسة عن استخدام القفزة عند فشل الاختبار.</details>
5. مهندس يختبر PBR بـ `ping 203.0.113.10 source 10.10.20.1` من الراوتر نفسه فيخرج عبر MPLS. هل السياسة معطلة؟
   <details><summary>الإجابة</summary>ليس بالضرورة؛ الحركة المولدة محلياً لا تمر بـ `ip policy` على الواجهة، وتحتاج `ip local policy route-map`. الاختبار الصحيح من جهاز في شبكة الضيوف.</details>
6. ما الأمر الذي يطبق PBR على حركة IPv6 الداخلة إلى واجهة؟
   <details><summary>الإجابة</summary>`ipv6 policy route-map <name>` مع خريطة تستخدم `match ipv6 address` و`set ipv6 next-hop`.</details>

#### اللابات وبنك الأسئلة

- [لاب ENCOR 02-01: CEF والمسافة الإدارية وPBR متتبع بـ IP SLA](../../../ccnp-enterprise/encor/02-advanced-layer3-routing/labs/encor-lab-02-01-cef-ad-pbr/README.md) — المستوى المتوسط.
- لا يوجد بعد بنك أسئلة خاص بهذا الموضوع؛ استخدم [محاكي الامتحانات](../../../exam/index.html).
- [وحدة ENARSI 04: خرائط المسارات](../../../ccnp-enterprise/enarsi/04-route-maps-and-prefix-lists/README.md) و[وحدة ENCOR 02: التوجيه المتقدم](../../../ccnp-enterprise/encor/02-advanced-layer3-routing/README.md).
- أقسام مرتبطة: [1.2 خرائط المسارات](#topic-1.2)، وقرار التمرير الأساسي في [CCNA 3.2.a أطول تطابق](../ccna-200-301-v1.1/03-ip-connectivity.md#topic-3.2.a).

<a id="topic-1.7"></a>
### 1.7 — إعداد VRF-Lite والتحقق منه (Configure and verify VRF-Lite)

#### الشرح

**VRF (Virtual Routing and Forwarding)** تقسم الراوتر الواحد إلى عدة راوترات منطقية. لكل VRF **جدول توجيه خاص (RIB)** و**جدول تمرير CEF خاص (FIB)** وواجهات خاصة به. الحزمة الداخلة من واجهة تنتمي إلى VRF معين لا تُبحث وجهتها إلا في جدول ذلك الـ VRF، ولا ترى جداول الـ VRF الأخرى. النتيجة:

- **عزل الحركة** بين الأقسام أو العملاء (مثلاً شبكة الضيوف وشبكة الإنتاج وشبكة الكاميرات) على البنية نفسها.
- **السماح بتداخل العناوين (Overlapping addresses):** يمكن أن يستخدم VRF RED وVRF BLUE الشبكة `10.1.1.0/24` نفسها على الراوتر نفسه دون تعارض.

**VRF-Lite** هو استخدام VRF **بدون MPLS**: يمر كل VRF عبر الروابط بين الراوترات على واجهة منفصلة، وغالباً **واجهة فرعية 802.1Q (Subinterface)** لكل VRF على الرابط المادي نفسه، أو نفق GRE لكل VRF. أما في MPLS L3VPN (الفصل الثاني) فتُحمل الـ VRFs عبر نواة MPLS بتسميات (Labels) وMP-BGP. لذلك يناسب VRF-Lite الشبكات الصغيرة والمتوسطة أو التقسيم داخل الحرم (Campus)، لكنه لا يتوسع جيداً لأن كل VRF يحتاج واجهة وعلاقة توجيه على **كل رابط** (hop-by-hop).

**الإعداد في IOS/IOS XE:**

1. **تعريف الـ VRF:** الصيغة الحديثة متعددة العائلات:
   - `vrf definition RED`
   - `rd 65000:1` (اختياري في VRF-Lite مع `vrf definition` في إصدارات IOS/IOS XE الحديثة، وإلزامي عند استخدام BGP لتبادل مسارات VPN؛ بعض إصدارات IOS القديمة مع `ip vrf` كانت تحتاجه لتفعيل الـ VRF)
   - `address-family ipv4` ثم `exit-address-family` (وكذلك `address-family ipv6` إن لزم). **بدون تفعيل العائلة لا يمكن وضع عنوان من تلك العائلة على الواجهة.**
   - الصيغة القديمة `ip vrf RED` تدعم IPv4 فقط، وتقابلها على الواجهة `ip vrf forwarding RED`.
2. **ربط الواجهة:** `vrf forwarding RED` تحت الواجهة. **تنبيه:** هذا الأمر يحذف عنوان IP الموجود على الواجهة، ويطبع الراوتر رسالة بذلك، فيجب إعادة كتابة العنوان بعده.
3. **التوجيه داخل الـ VRF:**
   - ثابت: `ip route vrf RED 0.0.0.0 0.0.0.0 10.255.1.2`.
   - OSPF: عملية مستقلة لكل VRF: `router ospf 10 vrf RED`. على راوتر متعدد الـ VRF يعمل كـ CE قد نحتاج `capability vrf-lite` لتعطيل فحوص PE (مثل Down bit) التي تمنع تثبيت بعض إعلانات النوع 3 و5.
   - EIGRP: عائلة عناوين داخل العملية: `address-family ipv4 vrf RED autonomous-system 100` (في الوضع المسمى `address-family ipv4 unicast vrf RED autonomous-system 100`).
   - BGP: `address-family ipv4 vrf RED` داخل `router bgp`.
4. **الأوامر الإدارية** تحتاج ذكر الـ VRF: `ping vrf RED 10.1.1.1` و`traceroute vrf RED ...` و`show ip route vrf RED` و`show ip arp vrf RED`. وأي أمر بدون `vrf` يعمل على **الجدول العام (Global)**.

**تسرب المسارات (Route leaking)** بين VRF والجدول العام أو بين VRF وآخر ممكن بمسار ثابت يشير إلى واجهة أو قفزة في جدول آخر (مثل الكلمة `global` في `ip route vrf RED 0.0.0.0 0.0.0.0 198.51.100.1 global`)، أو بالأداة الأقوى: MP-BGP مع **Route targets** للاستيراد والتصدير. كما يوجد في IOS XE **VRF إداري** على منفذ الإدارة: اسمه `Mgmt-intf` على راوترات مثل ISR 4000 وASR 1000، و`Mgmt-vrf` على محولات Catalyst 9000، وهو مثال على VRF يعزل حركة الإدارة.

**أسماء الـ VRF محلية:** لا تنتقل أسماء الـ VRF بين الراوترات في VRF-Lite. ما يربط RED على R1 بـ RED على R2 هو أن الواجهتين المتقابلتين (مثلاً الواجهة الفرعية بـ VLAN 10) مرتبطتان بالـ VRF الصحيح على كل طرف. لو ربط طرف VLAN 10 بـ RED وربطه الطرف الآخر بـ BLUE لاختلطت الشبكتان.

```mermaid
flowchart LR
    subgraph CE1
      R1R["VRF RED"]
      R1B["VRF BLUE"]
    end
    subgraph PE1
      P1R["VRF RED"]
      P1B["VRF BLUE"]
    end
    R1R -- "Gi0/0.10 VLAN 10 OSPF 10" --- P1R
    R1B -- "Gi0/0.20 VLAN 20 OSPF 20" --- P1B
```

#### مثال عملي

CE1 وPE1 بينهما رابط واحد يحمل VRF RED على VLAN 10 وVRF BLUE على VLAN 20. وكلا الـ VRF يستخدمان `10.1.1.0/24` على جهة المستخدمين، وهو تداخل مقصود. الإعداد على CE1:

```text
CE1(config)# vrf definition RED
CE1(config-vrf)#  rd 65000:10
CE1(config-vrf)#  address-family ipv4
CE1(config-vrf-af)#  exit-address-family
CE1(config)# vrf definition BLUE
CE1(config-vrf)#  rd 65000:20
CE1(config-vrf)#  address-family ipv4
CE1(config-vrf-af)#  exit-address-family
!
CE1(config)# interface GigabitEthernet0/0.10
CE1(config-subif)#  encapsulation dot1Q 10
CE1(config-subif)#  vrf forwarding RED
CE1(config-subif)#  ip address 10.255.10.1 255.255.255.252
CE1(config)# interface GigabitEthernet0/0.20
CE1(config-subif)#  encapsulation dot1Q 20
CE1(config-subif)#  vrf forwarding BLUE
CE1(config-subif)#  ip address 10.255.20.1 255.255.255.252
CE1(config)# interface GigabitEthernet0/1
CE1(config-if)#  vrf forwarding RED
% Interface GigabitEthernet0/1 IPv4 disabled and address(es) removed due to enabling VRF RED
CE1(config-if)#  ip address 10.1.1.1 255.255.255.0
CE1(config)# interface GigabitEthernet0/2
CE1(config-if)#  vrf forwarding BLUE
CE1(config-if)#  ip address 10.1.1.1 255.255.255.0
!
CE1(config)# router ospf 10 vrf RED
CE1(config-router)#  network 10.0.0.0 0.255.255.255 area 0
CE1(config)# router ospf 20 vrf BLUE
CE1(config-router)#  network 10.0.0.0 0.255.255.255 area 0
```

التحقق (مخرجات تمثيلية):

```text
CE1# show vrf
  Name                             Default RD            Protocols   Interfaces
  BLUE                             65000:20              ipv4        Gi0/0.20
                                                                     Gi0/2
  RED                              65000:10              ipv4        Gi0/0.10
                                                                     Gi0/1

CE1# show ip route vrf RED ospf
Routing Table: RED
      10.0.0.0/8 is variably subnetted, 5 subnets, 3 masks
O        10.2.2.0/24 [110/2] via 10.255.10.2, 00:03:12, GigabitEthernet0/0.10

CE1# show ip ospf 10 neighbor
Neighbor ID     Pri   State           Dead Time   Address         Interface
10.255.10.2       1   FULL/DR         00:00:36    10.255.10.2     GigabitEthernet0/0.10

CE1# ping vrf RED 10.2.2.1 source 10.1.1.1
!!!!!
CE1# ping 10.2.2.1
.....
```

فشل الـ ping الأخير طبيعي: هو يبحث في الجدول العام الذي لا يحتوي الشبكة.

#### الأخطاء الشائعة

- **نسيان إعادة عنوان IP** بعد `vrf forwarding` على الواجهة.
- **تعريف VRF بلا `address-family ipv4`** في الصيغة الحديثة، فيرفض الراوتر العنوان أو لا يُوجه.
- **تشغيل OSPF أو EIGRP في الجدول العام** بدلاً من داخل الـ VRF، فلا يتكون جوار على الواجهة الفرعية لأنها ليست في هذه العملية.
- **ربط VLAN بـ VRF مختلف على طرفي الرابط**، فتختلط حركة VRFين.
- **اختبار الاتصال بـ ping بدون `vrf`** واستنتاج أن الشبكة معطلة.
- **مسارات ثابتة بلا `vrf`** تُضاف إلى الجدول العام بدلاً من الـ VRF.
- **نسيان `capability vrf-lite`** حين لا تُثبت مسارات OSPF بين المناطق أو الخارجية على CE متعدد الـ VRF متصل بـ PE.

#### استكشاف الأعطال

1. `show vrf` أو `show vrf brief`: هل الواجهات في الـ VRF الصحيح، وهل العائلة `ipv4` مفعلة؟
2. `show ip interface brief` و`show ip vrf interfaces`: هل العنوان موجود على الواجهة بعد ربطها؟
3. `show ip route vrf <name>`: هل المسارات في الجدول الصحيح؟
4. `show ip protocols vrf <name>` و`show ip ospf <pid> neighbor` أو `show ip eigrp vrf <name> neighbors` للتحقق من الجوار داخل الـ VRF.
5. `ping vrf <name>` و`traceroute vrf <name>` مع تحديد المصدر.
6. `show ip arp vrf <name>` و`show cef vrf <name>` للتأكد من الطبقة الثانية والتمرير.
7. على المحول الوسيط: تأكد من أن الـ VLANs مسموح بها على الـ Trunk.

#### نقاط مهمة للامتحان

- VRF = جدول توجيه وتمرير مستقل لكل مستأجر، ويسمح بتداخل العناوين؛ VRF-Lite = VRF بدون MPLS، ويُحمل كل VRF على واجهة مستقلة (غالباً 802.1Q) في كل قفزة.
- `vrf forwarding` يحذف عنوان IP من الواجهة؛ أعد إدخاله.
- الصيغة الحديثة `vrf definition` تتطلب `address-family`؛ والقديمة `ip vrf` لـ IPv4 فقط.
- البروتوكولات: `router ospf <pid> vrf <name>`، و`address-family ipv4 vrf <name>` في EIGRP وBGP، و`ip route vrf <name>` للمسارات الثابتة.
- أوامر التحقق تحتاج `vrf`: `show ip route vrf` و`ping vrf` و`traceroute vrf`.
- RD اختياري في VRF-Lite البحت، لكنه ضروري عند استخدام BGP لـ VPN.

#### أسئلة مراجعة

1. بعد كتابة `vrf forwarding RED` على واجهة فقد الجيران الاتصال بها. لماذا؟
   <details><summary>الإجابة</summary>لأن الأمر يحذف عنوان IP من الواجهة؛ يجب إعادة `ip address` بعده.</details>
2. هل يمكن أن يحمل VRF RED وVRF BLUE الشبكة `10.1.1.0/24` نفسها على الراوتر نفسه؟
   <details><summary>الإجابة</summary>نعم، لأن لكل VRF جدول توجيه مستقل؛ هذا من أهم أسباب استخدام VRF.</details>
3. أضيف `network 10.255.10.0 0.0.0.3 area 0` تحت `router ospf 1` العام، والواجهة `Gi0/0.10` في VRF RED، ولا يتكون جوار. ما الخطأ؟
   <details><summary>الإجابة</summary>عملية OSPF العامة لا تشمل واجهات الـ VRFs. يجب إنشاء عملية خاصة: `router ospf 10 vrf RED` ووضع الأمر فيها.</details>
4. نجح `ping vrf RED 10.2.2.1` وفشل `ping 10.2.2.1`. هل هذا عطل؟
   <details><summary>الإجابة</summary>لا، الأمر الثاني يستخدم الجدول العام الذي لا يحتوي مسارات RED، وهذا العزل هو المطلوب.</details>
5. ما الفرق الجوهري بين VRF-Lite وMPLS L3VPN من ناحية التوسع؟
   <details><summary>الإجابة</summary>في VRF-Lite يحتاج كل VRF واجهة وعلاقة توجيه على كل رابط في المسار، فيتضاعف الإعداد مع عدد الـ VRFs. في MPLS L3VPN لا تعرف راوترات النواة الـ VRFs، وتنقل الـ PE المسارات بـ MP-BGP والحركة بالتسميات.</details>
6. على PE1 ارتبطت `Gi0/0.10` بـ BLUE بالخطأ، بينما ارتبطت على CE1 بـ RED. ما النتيجة؟
   <details><summary>الإجابة</summary>يتكون الجوار عادة لأن الرابط يعمل، لكن مسارات RED من CE1 تدخل جدول BLUE على PE1 فيختلط العميلان. الربط بين الـ VRFs في VRF-Lite يتم عبر الواجهة/VLAN وليس عبر الاسم.</details>

#### اللابات وبنك الأسئلة

- [لاب ENARSI 08-01: VRF-Lite مع عناوين متداخلة (و MPLS L3VPN إضافي)](../../../ccnp-enterprise/enarsi/08-vrf-and-mp-bgp/labs/enarsi-lab-08-01-vrf-lite-and-l3vpn/README.md) — المستوى المتقدم.
- [لاب ENCOR 08-01: VRF-Lite لعميلين مع GRE وIPsec](../../../ccnp-enterprise/encor/08-vrf-gre-and-ipsec/labs/encor-lab-08-01-vrf-lite-gre-ipsec-vti/README.md) — المستوى المتقدم.
- لا يوجد بعد بنك أسئلة خاص بهذا الموضوع؛ استخدم [محاكي الامتحانات](../../../exam/index.html).
- [وحدة ENARSI 08: VRF وMP-BGP](../../../ccnp-enterprise/enarsi/08-vrf-and-mp-bgp/README.md) و[وحدة ENCOR 08: VRF وGRE وIPsec](../../../ccnp-enterprise/encor/08-vrf-gre-and-ipsec/README.md).
- قسم مرتبط: [الفصل 2 — تقنيات VPN](02-vpn-technologies.md).

<a id="topic-1.8"></a>
### 1.8 — شرح اكتشاف التوجيه ثنائي الاتجاه (Describe Bidirectional Forwarding Detection)

#### الشرح

**المشكلة التي يحلها BFD:** حين يتعطل جار على رابط Ethernet يمر عبر محول أو مزوّد، قد تبقى واجهة الراوتر في حالة Up لأن الإشارة الكهربائية مع المحول ما زالت سليمة. عندئذ لا يعرف بروتوكول التوجيه بالعطل إلا بعد انتهاء مؤقت الانتظار الخاص به: **40 ثانية** في OSPF (Dead)، و**15 ثانية** في EIGRP (Hold)، و**180 ثانية** في BGP (Hold). طوال هذه المدة تُرسل الحركة إلى جار ميت. يمكن تقصير مؤقتات كل بروتوكول، لكن ذلك يرهق المعالج لأن كل بروتوكول يرسل رسائله الثقيلة بكثرة، ولا يصل إلى أجزاء من الثانية بسهولة.

**BFD (Bidirectional Forwarding Detection)** بروتوكول خفيف ومستقل عن بروتوكولات التوجيه، معرّف في **RFC 5880**، ووظيفته الوحيدة: **اكتشاف فشل مسار التمرير بين جارين بسرعة** (عادة خلال عشرات أو مئات الميلي ثانية)، ثم **إبلاغ البروتوكولات العميلة (Clients)** المسجلة لديه، فتُسقط الجوار فوراً وتبدأ التقارب. خصائصه:

- **لا يكتشف الجيران بنفسه:** البروتوكول العميل (OSPF أو EIGRP أو BGP أو مسار ثابت أو HSRP) هو الذي يطلب من BFD إنشاء جلسة مع جار يعرفه.
- **جلسة واحدة لكل جار** يمكن أن يستخدمها عدة بروتوكولات معاً، فيقل الحمل.
- **حزمه صغيرة** فوق UDP: المنفذ **3784** لحزم التحكم أحادية القفزة (Single-hop، RFC 5881)، و**3785** لحزم الصدى (Echo)، و**4784** للجلسات متعددة القفزات (Multihop، RFC 5883) مثل جلسات eBGP بين عناوين Loopback.
- **يمكن تنفيذه في العتاد أو في بطاقات الخط** على المنصات الكبيرة، فلا يعتمد على المعالج الرئيسي.

**أوضاع العمل:**

| الوضع | كيف يعمل |
|---|---|
| غير المتزامن (Asynchronous) | كل طرف يرسل حزم تحكم دورية؛ إذا لم تصل حزم من الجار خلال زمن الاكتشاف تُعلن الجلسة Down. هذا الوضع الأساسي في Cisco |
| وظيفة الصدى (Echo function) | يرسل الطرف حزم صدى عنوان وجهتها عنوانه هو، فيعيدها الجار عبر مستوى التمرير دون معالجة في المعالج. تختبر مسار التمرير الحقيقي، وعند تفعيلها تُبطأ حزم التحكم إلى قيمة `bfd slow-timers`. في IOS تكون مفعلة افتراضياً على الجلسات أحادية القفزة عندما يدعمها الطرفان، ويمكن تعطيلها بـ `no bfd echo` على الواجهة |
| وضع الطلب (Demand mode) | معرّف في RFC، ولا يُستخدم عادة في منصات Cisco |

**حالات الجلسة:** `AdminDown` و`Down` و`Init` و`Up`، وتُبنى بمصافحة ثلاثية بسيطة: يرسل كل طرف حالته ويرى حالة الآخر حتى يصلا إلى Up.

**المعاملات الثلاثة والتفاوض:** على الواجهة `bfd interval <ms> min_rx <ms> multiplier <n>`:

- `interval`: أقل فترة يرغب الطرف أن **يرسل** بها (Desired Min TX).
- `min_rx`: أقل فترة يقبل أن **يستقبل** بها (Required Min RX).
- `multiplier`: عدد الحزم المفقودة المتتالية قبل إعلان الفشل.

الفترة الفعلية لإرسال الطرف A = الأكبر بين `interval` لدى A و`min_rx` لدى B. وزمن الاكتشاف لدى B = `multiplier` لدى A × فترة إرسال A الفعلية. مثال شائع: `bfd interval 50 min_rx 50 multiplier 3` على الطرفين يعطي زمن اكتشاف **150 ميلي ثانية**.

**ربط BFD بالبروتوكولات (العملاء):**

| العميل | الأمر |
|---|---|
| OSPF | `bfd all-interfaces` تحت `router ospf`، أو `ip ospf bfd` على الواجهة |
| EIGRP كلاسيكي | `bfd all-interfaces` أو `bfd interface <if>` تحت العملية |
| EIGRP مسمى | `bfd` تحت `af-interface` |
| BGP | `neighbor <ip> fall-over bfd` (ولجلسات متعددة القفزات يحتاج دعماً وقالب multihop حسب الإصدار) |
| مسار ثابت | `ip route static bfd <interface> <next-hop>` ثم المسار الثابت عبر الواجهة والقفزة نفسيهما |
| HSRP | `standby bfd` (مفعّل افتراضياً في بعض الإصدارات) |

وفي IOS XE يمكن تجميع المعاملات في **قالب (Template)**: `bfd-template single-hop FAST` ثم `interval min-tx 50 min-rx 50 multiplier 3`، وتطبيقه بـ `bfd template FAST` على الواجهة.

**BFD لا يغني عن مؤقتات البروتوكول ولا يغيرها:** هو يضيف طريقة أسرع لإسقاط الجوار. ويجب تفعيله على **الطرفين**، وإلا لا تصل الجلسة إلى Up، ويستمر البروتوكول بمؤقتاته العادية.

```mermaid
sequenceDiagram
    participant R1
    participant R2
    R1->>R2: OSPF Hello (الجوار FULL)
    Note over R1,R2: OSPF يسجل الجار لدى BFD
    R1->>R2: BFD Control (Down ثم Init ثم Up)
    R2->>R1: BFD Control كل 50 ms
    Note over R2: تعطل مسار التمرير
    Note over R1: لا حزم لمدة 3 × 50 = 150 ms
    R1->>R1: BFD يبلغ OSPF: الجار Down
    Note over R1: تقارب فوري بدل انتظار Dead 40 ثانية
```

#### مثال عملي

R1 وR2 متصلان عبر محول مزود الخدمة ويعملان OSPF وBGP. نفعّل BFD:

```text
R1(config)# interface GigabitEthernet0/0
R1(config-if)#  bfd interval 50 min_rx 50 multiplier 3
R1(config-if)#  ip ospf bfd
R1(config)# router bgp 65001
R1(config-router)#  neighbor 10.255.12.2 fall-over bfd
```

الإعداد نفسه على R2. التحقق (مخرجات تمثيلية):

```text
R1# show bfd neighbors

IPv4 Sessions
NeighAddr                              LD/RD         RH/RS     State     Int
10.255.12.2                             1/1          Up        Up        Gi0/0

R1# show bfd neighbors details | include Registered|Echo|Multiplier
Session state is UP and using echo function with 50 ms interval.
Rx Count: ..., Tx Count: ...
MinTxInt: 1000000, MinRxInt: 1000000, Multiplier: 3
Registered protocols: OSPF BGP CEF
```

لاحظ أن الجلسة الواحدة مسجلة لعدة عملاء (OSPF وBGP). وعند فشل R2 تظهر رسائل مثل (تمثيلية؛ قد تختلف الصياغة حسب الإصدار):

```text
%OSPF-5-ADJCHG: Process 1, Nbr 10.0.0.2 on GigabitEthernet0/0 from FULL to DOWN, Neighbor Down: BFD node down
%BGP-5-NBR_RESET: Neighbor 10.255.12.2 reset (BFD adjacency down)
```

**حساب زمن الاكتشاف عند اختلاف القيم:** إذا ضُبط R1 على `interval 50 min_rx 50 multiplier 3` وR2 على `interval 100 min_rx 100 multiplier 5`:

| الاتجاه | فترة الإرسال الفعلية | زمن الاكتشاف |
|---|---|---|
| R1 يرسل إلى R2 | max(50، 100) = 100 ms | لدى R2: 3 × 100 = 300 ms |
| R2 يرسل إلى R1 | max(100، 50) = 100 ms | لدى R1: 5 × 100 = 500 ms |

#### الأخطاء الشائعة

- **تفعيل BFD على طرف واحد** فلا تصل الجلسة إلى Up ولا يستفيد البروتوكول.
- **نسيان ربط البروتوكول بـ BFD:** وجود `bfd interval` على الواجهة وحده لا يُنشئ جلسة؛ يجب `ip ospf bfd` أو `fall-over bfd` وما شابه.
- **قيم شديدة الصغر على راوتر برمجي مشغول**، فتسقط الجلسة كذباً عند ارتفاع حمل المعالج وتسبب تذبذب الجوار (Flapping).
- **قوائم تحكم أو uRPF** تمنع منافذ UDP 3784/3785 أو حزم الصدى التي يكون مصدرها ووجهتها عنوان المرسل نفسه.
- **الظن أن BFD يكتشف الجيران** أو يغني عن بروتوكول التوجيه.
- **جلسة BGP متعددة القفزات** مع إعداد BFD أحادي القفزة.

#### استكشاف الأعطال

1. `show bfd neighbors [details]`: هل الجلسة موجودة؟ ما حالتها؟ ما البروتوكولات المسجلة؟ ما القيم المتفاوض عليها؟
2. إذا غابت الجلسة تماماً: تأكد من أمر ربط العميل على الطرفين، ومن أن جوار البروتوكول نفسه قائم (BFD لا يبدأ قبل أن يعرف العميل الجار).
3. إذا بقيت `Down` أو `Init`: افحص قوائم التحكم على الواجهة، وuRPF، والمنافذ 3784/3785.
4. `show ip ospf interface <if>` يعرض إن كان BFD مفعلاً، و`show ip bgp neighbors <ip> | include BFD` يعرض حالته لجار BGP.
5. عند التذبذب: راجع `show processes cpu` وزد القيم أو فعّل وضع الصدى أو استخدم قالباً أبطأ.
6. `debug bfd event` في اللاب لرؤية انتقالات الحالة.

#### نقاط مهمة للامتحان

- BFD (RFC 5880) يكتشف فشل مسار التمرير بسرعة ويبلغ العملاء؛ لا يكتشف الجيران ولا يحمل مسارات.
- UDP 3784 للتحكم أحادي القفزة، و3785 للصدى، و4784 لمتعدد القفزات.
- زمن الاكتشاف = multiplier × فترة الإرسال الفعلية؛ `50/50/3` يعطي 150 ms.
- جلسة واحدة لكل جار تخدم عدة بروتوكولات (OSPF وEIGRP وBGP وstatic وHSRP).
- يجب تفعيله على الطرفين وربطه بالبروتوكول: `ip ospf bfd` أو `bfd all-interfaces` أو `neighbor ... fall-over bfd`.
- الوضع الأساسي غير المتزامن، ووظيفة الصدى تختبر مستوى التمرير وتخفف عبء حزم التحكم.

#### أسئلة مراجعة

1. لماذا يُفضّل BFD على ضبط مؤقتات OSPF إلى Hello 1 وDead 3؟
   <details><summary>الإجابة</summary>لأن BFD أخف بكثير، ويصل إلى أجزاء من الثانية، ويمكن تنفيذه في العتاد، وتستخدم جلسة واحدة منه عدة بروتوكولات، بينما تقصير مؤقتات كل بروتوكول يزيد الحمل على المعالج ولا يصل إلى هذه السرعة.</details>
2. ضُبط `bfd interval 50 min_rx 50 multiplier 3` على واجهة R1 وR2، ولا يظهر شيء في `show bfd neighbors`. ما السبب الأرجح؟
   <details><summary>الإجابة</summary>لم يُربط أي بروتوكول عميل بـ BFD (مثل `ip ospf bfd` أو `fall-over bfd`)، فلا يطلب أحد إنشاء الجلسة.</details>
3. R1 بقيم `100/100/3`، وR2 بقيم `300/300/3`. ما زمن الاكتشاف لدى R2 لفشل R1؟
   <details><summary>الإجابة</summary>فترة إرسال R1 الفعلية = max(100، 300) = 300 ms، فزمن الاكتشاف لدى R2 = 3 × 300 = 900 ms.</details>
4. ما وظيفة BFD Echo، ولماذا قد تفشل مع uRPF صارم؟
   <details><summary>الإجابة</summary>يرسل الراوتر حزماً عنوان وجهتها عنوانه هو، فيعيدها الجار عبر مستوى التمرير، فتختبر التمرير الفعلي. وقد يرفضها uRPF أو قائمة تحكم لأن مصدرها ووجهتها غير معتادين.</details>
5. ما الأمر الذي يجعل جلسة BGP تسقط فور فشل BFD؟
   <details><summary>الإجابة</summary>`neighbor <ip> fall-over bfd` تحت `router bgp`.</details>
6. هل يحل BFD محل رسائل Hello في EIGRP؟
   <details><summary>الإجابة</summary>لا؛ EIGRP يبقى يكتشف جيرانه ويحافظ عليهم برسائل Hello، وBFD يضيف آلية سريعة لإسقاط الجار عند فشل مسار التمرير.</details>

#### اللابات وبنك الأسئلة

- لا يوجد في المستودع لاب مخصص لـ BFD حتى الآن؛ أقرب مادة عملية هي جوارات OSPF وEIGRP وBGP في اللابات أدناه، ويمكن إضافة BFD إليها تجريبياً.
- [لاب ENARSI 02-01: EIGRP بالوضع المسمى وأعطال الجوار](../../../ccnp-enterprise/enarsi/02-advanced-eigrp/labs/enarsi-lab-02-01-eigrp-named-mode/README.md) — المستوى المتقدم.
- [لاب ENARSI 01-01: استكشاف أعطال OSPF](../../../ccnp-enterprise/enarsi/01-advanced-ospf/labs/enarsi-lab-01-01-ospf-troubleshooting/README.md) — المستوى المتقدم.
- لا يوجد بعد بنك أسئلة خاص بهذا الموضوع؛ استخدم [محاكي الامتحانات](../../../exam/index.html).
- الوحدات التي تذكر BFD عملياً: [وحدة ENCOR 05: BGP](../../../ccnp-enterprise/encor/05-bgp/README.md) و[وحدة ENCOR 07: بروتوكولات تكرار البوابة](../../../ccnp-enterprise/encor/07-first-hop-redundancy/README.md)، ومعها [وحدة ENARSI 01: OSPF المتقدم](../../../ccnp-enterprise/enarsi/01-advanced-ospf/README.md).

<a id="topic-1.9.a"></a>
### 1.9.a — عائلات العناوين في EIGRP لـ IPv4 وIPv6 (Address families (IPv4, IPv6))

#### الشرح

يندرج هذا الموضوع تحت الهدف 1.9 «استكشاف أعطال EIGRP بالوضعين الكلاسيكي والمسمى، داخل VRF وفي الجدول العام». **EIGRP (Enhanced Interior Gateway Routing Protocol)** بروتوكول متجه مسافة متقدم (Advanced distance-vector) طورته Cisco ونُشر لاحقاً كمعيار معلوماتي في **RFC 7868**. يعمل مباشرة فوق IP برقم البروتوكول **88**، ويرسل رسائله إلى العنوان المتعدد **`224.0.0.10`** في IPv4 و**`FF02::A`** في IPv6، ويستخدم بروتوكول نقل موثوق خاصاً به (RTP) لرسائل Update وQuery وReply.

**عائلة العناوين (Address family)** تعني أن عملية EIGRP واحدة يمكنها حمل مسارات أنواع مختلفة: IPv4 للجدول العام، وIPv6، وIPv4 داخل VRF معين. وطريقة إعداد ذلك تختلف كثيراً بين الوضعين:

**1. الوضع الكلاسيكي (Classic mode):**

- **IPv4:** `router eigrp 100` ثم `network` لتفعيل الواجهات. وإعدادات الواجهة (المؤقتات، المصادقة، التلخيص، تقسيم الأفق) تُكتب تحت الواجهات نفسها بصيغة `ip ... eigrp 100`.
- **IPv6:** عملية منفصلة كلياً `ipv6 router eigrp 100`، **لا يوجد فيها أمر `network`**، بل تُفعّل كل واجهة بـ `ipv6 eigrp 100`. وتحتاج **Router ID** بصيغة IPv4 من 32 بت؛ إن لم يوجد عنوان IPv4 على الراوتر يجب ضبطه يدوياً بـ `eigrp router-id`. وفي إصدارات IOS قديمة كانت عملية IPv6 تبدأ في حالة `shutdown` وتحتاج `no shutdown` داخلها.
- **VRF:** `address-family ipv4 vrf RED autonomous-system 100` داخل `router eigrp 100`.

**2. الوضع المسمى (Named mode):** يجمع كل شيء في مكان واحد:

```text
router eigrp ENT                          ! الاسم محلي ولا يجب أن يتطابق مع الجار
 address-family ipv4 unicast autonomous-system 100
 address-family ipv6 unicast autonomous-system 100
 address-family ipv4 unicast vrf RED autonomous-system 200
```

وداخل كل عائلة ثلاثة مستويات: مستوى العائلة (`network` و`eigrp router-id` و`eigrp stub` و`metric weights`)، ومستوى **`af-interface`** لإعدادات الواجهات (مع `af-interface default` للقيم المشتركة)، ومستوى **`topology base`** لما يخص جدول التوجيه (`variance` و`maximum-paths` و`redistribute` و`distribute-list` و`distance`). مزايا الوضع المسمى: **المقاييس الواسعة (Wide metrics)** بـ 64 بت، ومصادقة **HMAC-SHA-256**، وإعداد IPv4 وIPv6 بالأوامر نفسها. ويمكن تحويل إعداد كلاسيكي إلى مسمى دون إسقاط الجيران بالأمر `eigrp upgrade-cli <name>` داخل `router eigrp <as>`.

**الفروق الجوهرية بين IPv4 وIPv6 في EIGRP:**

| البند | IPv4 | IPv6 |
|---|---|---|
| العنوان المتعدد | `224.0.0.10` | `FF02::A` |
| عنوان الجار والقفزة التالية | العنوان الأساسي للواجهة | عنوان **Link-local** للجار |
| تفعيل الواجهات | `network` | كلاسيكي: `ipv6 eigrp <as>` على الواجهة؛ مسمى: **كل الواجهات التي عليها IPv6 تلقائياً**، وتُستثنى واجهة بـ `shutdown` تحت `af-interface` |
| شرط الشبكة المشتركة | الجار يجب أن يكون في الشبكة الفرعية نفسها | لا يُشترط تطابق البادئات العامة لأن الجوار يقوم على Link-local |
| Router ID | يؤخذ تلقائياً من IPv4 | يحتاج قيمة IPv4 الشكل؛ تُضبط يدوياً إن لم يوجد IPv4 |
| التلخيص التلقائي | معطل افتراضياً (IOS 15+) | غير موجود أصلاً |
| أوامر التحقق | `show ip eigrp ...` | `show ipv6 eigrp ...` |

وفي الوضع المسمى تعمل أوامر موحدة لكل العائلات: `show eigrp address-family ipv4|ipv6 [vrf <name>] neighbors|interfaces|topology`. ومتطلب أساسي لـ IPv6: الأمر العام **`ipv6 unicast-routing`**، فبدونه لا يوجه الراوتر IPv6 ولا تعمل بروتوكولات توجيهه.

```mermaid
flowchart TD
    P["router eigrp ENT"] --> A4["address-family ipv4 unicast AS 100 (Global)"]
    P --> A6["address-family ipv6 unicast AS 100"]
    P --> AV["address-family ipv4 unicast vrf RED AS 200"]
    A4 --> I4["af-interface / topology base"]
    A6 --> I6["af-interface / topology base"]
    AV --> IV["af-interface / topology base"]
```

#### مثال عملي

R1 وR2 بالوضع المسمى، بعنوانين IPv4 وIPv6 على الرابط Gi0/0 (`10.255.12.0/30` و`2001:db8:12::/64`)، وعلى R1 شبكة LAN `10.1.1.0/24` و`2001:db8:1::/64`:

```text
R1(config)# ipv6 unicast-routing
R1(config)# router eigrp ENT
R1(config-router)# address-family ipv4 unicast autonomous-system 100
R1(config-router-af)#  network 10.0.0.0
R1(config-router-af)#  eigrp router-id 10.0.0.1
R1(config-router-af)# exit-address-family
R1(config-router)# address-family ipv6 unicast autonomous-system 100
R1(config-router-af)#  eigrp router-id 10.0.0.1
R1(config-router-af)#  af-interface GigabitEthernet0/3
R1(config-router-af-interface)#   shutdown
R1(config-router-af-interface)#  exit-af-interface
R1(config-router-af)# exit-address-family
```

لاحظ: لم نكتب أي `network` في عائلة IPv6؛ انضمت كل الواجهات التي تحمل IPv6، واستثنينا Gi0/3 بـ `shutdown`.

التحقق (مخرجات تمثيلية):

```text
R1# show eigrp address-family ipv6 neighbors
EIGRP-IPv6 VR(ENT) Address-Family Neighbors for AS(100)
H   Address                 Interface              Hold Uptime   SRTT   RTO  Q  Seq
                                                   (sec)         (ms)       Cnt Num
0   Link-local address:     Gi0/0                    13 00:05:12    4   100  0  12
    FE80::2

R1# show ipv6 route eigrp
D   2001:DB8:2::/64 [90/15360]
     via FE80::2, GigabitEthernet0/0

R1# show eigrp protocols
EIGRP-IPv4 VR(ENT) Address-Family Protocol for AS(100)
  Metric weight K1=1, K2=0, K3=1, K4=0, K5=0 K6=0
  Metric rib-scale 128
  Metric version 64bit
  NSF-aware route hold timer is 240
  Router-ID: 10.0.0.1
  Topology : 0 (base)
    Active Timer: 3 min
    Distance: internal 90 external 170
    Maximum path: 4
    Maximum hopcount 100
    Maximum metric variance 1
EIGRP-IPv6 VR(ENT) Address-Family Protocol for AS(100)
  ...
```

القفزة التالية في IPv6 هي `FE80::2` (Link-local) وليست عنوان `2001:db8:12::2`. والسطر `Metric version 64bit` يؤكد المقاييس الواسعة في الوضع المسمى.

#### الأخطاء الشائعة

- **نسيان `ipv6 unicast-routing`**، فلا يعمل أي توجيه IPv6.
- **غياب Router ID** على راوتر IPv6 فقط (بلا أي عنوان IPv4)، فلا تبدأ العملية.
- **البحث عن أمر `network` في IPv6** أو محاولة استخدامه؛ في الكلاسيكي تُفعل الواجهات بـ `ipv6 eigrp <as>`، وفي المسمى تُضم تلقائياً.
- **انضمام واجهة غير مقصودة** في عائلة IPv6 بالوضع المسمى لأنها تحمل IPv6، ونسيان `shutdown` أو `passive-interface` عليها.
- **رقم AS مختلف** بين عائلتي الطرفين، أو الظن أن اسم العملية في الوضع المسمى يجب أن يتطابق.
- **إعداد عائلة VRF ثم البحث عن الجيران في الجدول العام** بأوامر بدون `vrf`.
- **خلط الصيغ:** كتابة أوامر الواجهة الكلاسيكية مثل `ip hello-interval eigrp 100` على راوتر يعمل بالوضع المسمى وتوقع أن تكون هي المرجع؛ في الوضع المسمى اضبط كل إعدادات الواجهة تحت `af-interface`، فهي التي تُطبق عند التعارض.

#### استكشاف الأعطال

1. `show running-config | section router eigrp`: هل الوضع كلاسيكي أم مسمى؟ وما العائلات ورقم AS في كل منها؟
2. `show eigrp protocols` (أو `show ip protocols` و`show ipv6 protocols`): AS وRouter ID وقيم K وإصدار المقياس.
3. `show eigrp address-family ipv6 interfaces` أو `show ipv6 eigrp interfaces`: هل الواجهة مشاركة؟
4. `show eigrp address-family ipv4 vrf RED neighbors` أو `show ip eigrp vrf RED neighbors` لعائلة الـ VRF.
5. `show ipv6 interface brief`: هل يوجد عنوان Link-local والواجهة Up؟
6. `debug eigrp packets hello` في اللاب لرؤية Hello مرسلة ومستقبلة لكل عائلة.

#### نقاط مهمة للامتحان

- EIGRP: بروتوكول IP رقم 88، و`224.0.0.10` لـ IPv4، و`FF02::A` لـ IPv6.
- في IPv6 يقوم الجوار والقفزة التالية على عناوين Link-local، وتطابق البادئة العامة غير مطلوب.
- الوضع المسمى: `address-family ipv4|ipv6 unicast [vrf <name>] autonomous-system <as>`، ومستويات `af-interface` و`topology base`.
- عائلة IPv6 في الوضع المسمى تضم كل الواجهات التي تحمل IPv6 تلقائياً؛ الاستثناء بـ `shutdown` تحت `af-interface`.
- Router ID ذو 32 بت إلزامي؛ اضبطه يدوياً إذا لم يوجد IPv4.
- `eigrp upgrade-cli` يحول الكلاسيكي إلى مسمى دون إسقاط الجيران.

#### أسئلة مراجعة

1. راوتر فرع يعمل IPv6 فقط، و`ipv6 router eigrp 100` لا يكوّن أي جوار ولا تظهر العملية بمعرف. ما الإصلاح؟
   <details><summary>الإجابة</summary>ضبط `eigrp router-id` بقيمة بصيغة IPv4 داخل العملية، لأن EIGRP يحتاج Router ID من 32 بت ولا يوجد عنوان IPv4 يُشتق منه (وفي الإصدارات القديمة التحقق من `no shutdown` داخل العملية).</details>
2. في عائلة IPv6 بالوضع المسمى تظهر واجهة الإنترنت ضمن واجهات EIGRP. كيف تستثنيها؟
   <details><summary>الإجابة</summary>`af-interface <if>` ثم `shutdown` داخل عائلة IPv6، أو جعلها `passive-interface` إن أردت إعلان شبكتها دون جوار.</details>
3. جاران في IPv6 يحملان بادئتين عامتين مختلفتين على الرابط نفسه. هل يتكون الجوار؟
   <details><summary>الإجابة</summary>نعم عادةً، لأن جوار EIGRP لـ IPv6 يقوم على عناوين Link-local، ولا يُفحص تطابق البادئات العامة كما في IPv4.</details>
4. راوتر R1 بالوضع المسمى `router eigrp CORE` وR2 بالوضع الكلاسيكي `router eigrp 100`، وكلاهما AS 100. هل يتكون الجوار؟
   <details><summary>الإجابة</summary>نعم؛ الوضع طريقة إعداد محلية، واسم العملية محلي. المهم تطابق AS وقيم K والمصادقة والشبكة (مع الانتباه إلى اختلاف المقاييس الواسعة والكلاسيكية الذي يعالجه EIGRP تلقائياً).</details>
5. ما الأمر الذي يعرض جيران EIGRP لعائلة IPv4 داخل VRF RED في الوضع المسمى؟
   <details><summary>الإجابة</summary>`show eigrp address-family ipv4 vrf RED neighbors` (أو `show ip eigrp vrf RED neighbors`).</details>
6. ما القفزة التالية التي تتوقع رؤيتها في `show ipv6 route eigrp`، ولماذا؟
   <details><summary>الإجابة</summary>عنوان Link-local للجار (`FE80::...`) مع الواجهة الخارجة، لأن EIGRP لـ IPv6 يرسل رسائله من عناوين Link-local.</details>

#### اللابات وبنك الأسئلة

- لا يوجد في المستودع لاب مخصص لعائلة IPv6 في EIGRP؛ أقرب لابين بالوضع المسمى (IPv4) يمكن توسيعهما بعائلة IPv6:
- [لاب ENCOR 04-01: EIGRP بالوضع المسمى مع Variance وStub](../../../ccnp-enterprise/encor/04-eigrp/labs/encor-lab-04-01-eigrp-named-mode-variance-stub/README.md) — المستوى المتوسط.
- [لاب ENARSI 02-01: EIGRP بالوضع المسمى وأعطال الجوار](../../../ccnp-enterprise/enarsi/02-advanced-eigrp/labs/enarsi-lab-02-01-eigrp-named-mode/README.md) — المستوى المتقدم.
- لا يوجد بعد بنك أسئلة خاص بهذا الموضوع؛ استخدم [محاكي الامتحانات](../../../exam/index.html).
- [وحدة ENARSI 02: EIGRP المتقدم](../../../ccnp-enterprise/enarsi/02-advanced-eigrp/README.md) (قسم EIGRP for IPv6) و[وحدة ENCOR 04: EIGRP](../../../ccnp-enterprise/encor/04-eigrp/README.md).
- مراجعة: [EIGRP لـ IPv4](../ccna-200-301-v1.1/L2-legacy-routing.md#legacy-eigrp-ipv4) و[EIGRP لـ IPv6](../ccna-200-301-v1.1/L2-legacy-routing.md#legacy-eigrp-ipv6) في مناهج CCNA السابقة، و[VRF-Lite في القسم 1.7](#topic-1.7).

<a id="topic-1.9.b"></a>
### 1.9.b — علاقات الجوار والمصادقة في EIGRP (Neighbor relationship and authentication)

#### الشرح

في إطار الهدف 1.9 (استكشاف أعطال EIGRP بالوضعين، داخل VRF وفي الجدول العام)، أول ما تفحصه في أي عطل EIGRP هو **الجوار**: بدون جار لا تبادل مسارات. يكتشف EIGRP جيرانه برسائل **Hello** متعددة البث إلى `224.0.0.10` (أو `FF02::A`)، ثم يتبادل الجاران جداول الطوبولوجيا كاملة برسائل Update موثوقة، وبعدها لا تُرسل إلا التغييرات (Partial, bounded updates).

**أنواع رسائل EIGRP:**

| الرسالة | الوظيفة | موثوقة؟ |
|---|---|---|
| Hello | اكتشاف الجيران والحفاظ عليهم | لا |
| Update | إعلان المسارات أو تغييرها | نعم |
| Query | سؤال الجيران عن بديل لمسار فُقد | نعم |
| Reply | الرد على Query | نعم |
| ACK | تأكيد استلام رسالة موثوقة (Hello بلا بيانات) | لا |
| SIA-Query / SIA-Reply | التحقق من جار تأخر في الرد على Query | نعم |

الموثوقية يوفرها **RTP (Reliable Transport Protocol)** الخاص بـ EIGRP: لكل رسالة موثوقة رقم تسلسل ويجب أن تُؤكد. إذا لم يصل التأكيد يعيد الراوتر الإرسال أحادياً (Unicast) حتى **16 مرة**، ثم يُسقط الجوار برسالة `retry limit exceeded`، وهذا مؤشر على رابط يمرر Multicast ولا يمرر Unicast أو العكس، أو على فقد حزم.

**المؤقتات:** Hello كل **5 ثوانٍ** وHold **15 ثانية** على الروابط السريعة وEthernet ونقطة إلى نقطة؛ و**60/180 ثانية** على الواجهات متعددة النقاط البطيئة (مثل NBMA بسرعة T1 أو أقل). **لا يجب أن تتطابق المؤقتات**، لأن كل راوتر يُعلن في Hello زمن Hold الخاص به ليستخدمه الجار. لكن إذا ضُبط Hold على طرف أقصر من Hello على الطرف الآخر سيتذبذب الجوار.

**شروط تكوين الجوار:**

| يجب أن يتطابق | لا يشترط تطابقه |
|---|---|
| رقم النظام الذاتي (AS) | مؤقتات Hello وHold |
| قيم K (`metric weights`) | MTU الواجهة |
| الشبكة الفرعية **الأساسية (Primary)** للواجهة (في IPv4) | اسم العملية في الوضع المسمى |
| المصادقة: النوع والمفتاح ورقم المفتاح | الوضع (كلاسيكي أو مسمى) |
| الواجهة غير Passive، والبروتوكول 88 والعنوان المتعدد غير محجوبين | — |

ويجب أن يكون **Router ID** مختلفاً؛ تكراره لا يمنع الجوار، لكنه يجعل الراوترات ترفض المسارات الخارجية التي «أنشأها» Router ID يساوي معرّفها.

**ماذا تقول الأعراض؟** عدم تطابق **AS** لا يطبع رسالة واضحة غالباً: الرسائل تُتجاهل بصمت. عدم تطابق **قيم K** يطبع رسالة `K-value mismatch`. الشبكة المختلفة تُظهر في `debug` العبارة `not on common subnet`. والمصادقة الخاطئة تُظهر `authentication mismatch` أو `missing authentication`.

**الجيران الثابتون (Static neighbors):** الأمر `neighbor <ip> <interface>` يجعل EIGRP يرسل رسائله أحادياً إلى ذلك الجار، وتتوقف معالجة Hello متعددة البث على تلك الواجهة، فيجب ضبط الأمر على الطرفين أو تختفي الجيرة.

**المصادقة (Authentication):** تحمي من حقن مسارات مزيفة ومن جوار غير مقصود. EIGRP لا يشفر المحتوى، بل يضيف **ملخص تجزئة (Hash)** يتحقق منه المستقبل.

- **الوضع الكلاسيكي:** يدعم **MD5** فقط، على الواجهة: `ip authentication mode eigrp 100 md5` و`ip authentication key-chain eigrp 100 <chain>`.
- **الوضع المسمى:** تحت `af-interface` (أو `af-interface default` لكل الواجهات): `authentication mode md5` مع `authentication key-chain <chain>`، أو **`authentication mode hmac-sha-256 <password>`** (أو مع سلسلة مفاتيح). HMAC-SHA-256 متاح في الوضع المسمى فقط.
- **سلسلة المفاتيح (Key chain):** `key chain NAME` ثم `key <id>` ثم `key-string`. عند MD5 يرسل الراوتر **أصغر مفتاح صالح للإرسال**، ويجب أن يملك المستقبل **رقم المفتاح نفسه بالنص نفسه** صالحاً للاستقبال. لذلك اختلاف رقم المفتاح وحده (key 1 مقابل key 2 بالنص نفسه) يفشل المصادقة في EIGRP.
- **صلاحية المفاتيح:** `send-lifetime` و`accept-lifetime` تسمح بتدوير المفاتيح، لكنها تعتمد على **ساعة الراوتر**. إن لم تكن الساعة متزامنة بـ NTP قد ينتهي مفتاح فجأة أو لا يبدأ، فيسقط الجوار في «وقت غامض».

```mermaid
flowchart TD
    A["لا جار EIGRP"] --> B{"show ip eigrp interfaces: الواجهة موجودة؟"}
    B -- "لا" --> C["network خاطئ أو passive-interface"]
    B -- "نعم" --> D{"show eigrp protocols: AS وقيم K متطابقة؟"}
    D -- "لا" --> E["صحح AS أو metric weights"]
    D -- "نعم" --> F{"debug eigrp packets: ماذا يظهر؟"}
    F --> G["not on common subnet: العنونة"]
    F --> H["authentication mismatch: المفتاح أو رقمه أو صلاحيته"]
    F --> I["لا شيء يصل: ACL أو الطبقة الثانية"]
```

#### مثال عملي

R1 وR2 بالوضع المسمى مع MD5، ولم يتكون الجوار بعد تدوير المفاتيح. إعداد R1:

```text
key chain EIGRP-KEYS
 key 1
  key-string CHANGE_ME_LAB_ONLY
!
router eigrp ENT
 address-family ipv4 unicast autonomous-system 100
  af-interface default
   authentication mode md5
   authentication key-chain EIGRP-KEYS
  exit-af-interface
```

على R2 السلسلة تحمل `key 2` بالنص نفسه. الأعراض (مخرجات تمثيلية):

```text
R1# show eigrp address-family ipv4 neighbors
EIGRP-IPv4 VR(ENT) Address-Family Neighbors for AS(100)
R1#
R1# debug eigrp packets
EIGRP: Gi0/0: ignored packet from 10.255.12.2, opcode = 5 (invalid authentication)
EIGRP: pkt key id = 2, authentication mismatch
```

`key id = 2` يكشف أن R2 يرسل المفتاح 2، وR1 لا يملك مفتاحاً بهذا الرقم. الإصلاح: توحيد أرقام المفاتيح ونصوصها على الطرفين. ثم نتحقق:

```text
R1# show key chain
Key-chain EIGRP-KEYS:
    key 1 -- text "CHANGE_ME_LAB_ONLY"
        accept lifetime (always valid) - (always valid) [valid now]
        send lifetime (always valid) - (always valid) [valid now]

R1# show eigrp address-family ipv4 interfaces detail GigabitEthernet0/0 | include Auth
  Authentication mode is md5,  key-chain is "EIGRP-KEYS"

R1# show eigrp address-family ipv4 neighbors
H   Address                 Interface              Hold Uptime   SRTT   RTO  Q  Seq
                                                   (sec)         (ms)       Cnt Num
0   10.255.12.2             Gi0/0                    12 00:00:41    3   100  0  27
```

قراءة الأعمدة: `Hold` العد التنازلي حتى إسقاط الجار (يعود إلى 15 عند كل Hello)، و`Uptime` عمر الجيرة (إذا كان صغيراً دائماً فالجوار يتذبذب)، و`SRTT` متوسط زمن الذهاب والإياب، و`RTO` مهلة إعادة الإرسال، و`Q Cnt` عدد الرسائل الموثوقة المنتظرة (قيمة غير صفرية ثابتة تعني مشكلة في التأكيدات)، و`Seq Num` آخر رقم تسلسل من الجار.

ولتفعيل HMAC-SHA-256 بدلاً من MD5:

```text
router eigrp ENT
 address-family ipv4 unicast autonomous-system 100
  af-interface GigabitEthernet0/0
   authentication mode hmac-sha-256 CHANGE_ME_LAB_ONLY
```

#### الأخطاء الشائعة

- **رقم AS مختلف**: الجوار لا يظهر ولا رسالة واضحة؛ افحص `show ip protocols` على الطرفين.
- **قيم K مختلفة** بعد تعديل `metric weights` على طرف واحد.
- **عنوان ثانوي (Secondary)** هو المشترك بين الطرفين بينما الأساسي مختلف.
- **رقم مفتاح مختلف** في سلسلة المفاتيح مع نص متطابق.
- **مسافة أو حرف زائد في `key-string`**، أو اختلاف حالة الأحرف.
- **صلاحية مفاتيح منتهية** أو ساعة غير متزامنة.
- **`passive-interface` تحت `af-interface default`** دون `no passive-interface` على الواجهات المطلوبة.
- **قائمة تحكم على الواجهة** لا تسمح بالبروتوكول 88 أو بالعنوان `224.0.0.10`.
- **جار ثابت على طرف واحد** فيتوقف Multicast على الواجهة.

#### استكشاف الأعطال

1. `show ip eigrp neighbors` أو `show eigrp address-family ipv4 neighbors`: هل الجار موجود؟ هل Uptime يتصفر باستمرار؟ هل Q Cnt عالق؟
2. `show ip eigrp interfaces [detail]`: هل الواجهة مشاركة؟ وما وضع المصادقة وسلسلة المفاتيح؟ وفي `detail` ترى `Hello-interval` و`Hold-time`.
3. `show ip protocols` أو `show eigrp protocols`: AS وقيم K وRouter ID والواجهات السلبية.
4. `show key chain`: الأرقام والنصوص وعبارة `[valid now]`، و`show clock` و`show ntp status`.
5. `show logging`: ابحث عن `%DUAL-5-NBRCHANGE` مع السبب: `K-value mismatch` أو `retry limit exceeded` أو `holding time expired` أو `Interface PEER-TERMINATION received`.
6. `debug eigrp packets hello` في اللاب لرؤية سبب رفض الحزم.
7. للـ VRF: الأوامر نفسها مع `vrf <name>`.

#### نقاط مهمة للامتحان

- يجب تطابق: AS وقيم K والشبكة الأساسية والمصادقة؛ ولا يجب تطابق المؤقتات وMTU واسم العملية.
- Hello 5 ثوانٍ وHold 15 ثانية افتراضياً على الروابط السريعة، و60/180 على الروابط البطيئة متعددة النقاط.
- الكلاسيكي: MD5 فقط على الواجهة؛ المسمى: MD5 أو HMAC-SHA-256 تحت `af-interface`.
- في MD5 يُرسل أصغر مفتاح صالح، ويجب أن يملك المستقبل رقم المفتاح ونصه نفسيهما.
- صلاحية المفاتيح تعتمد على الساعة؛ استخدم NTP.
- 16 إعادة إرسال دون تأكيد تُسقط الجار بـ `retry limit exceeded`.

#### أسئلة مراجعة

1. R1 بـ `hello-interval 5` وR2 بـ `hello-interval 10`. هل يتكون الجوار؟
   <details><summary>الإجابة</summary>نعم، المؤقتات لا يجب أن تتطابق؛ كل طرف يُبلغ زمن Hold الخاص به. المهم ألا يكون Hold لدى طرف أقصر من فترة Hello لدى الطرف الآخر.</details>
2. يظهر في السجل `Neighbor 10.255.13.2 (Gi0/1) is down: K-value mismatch`. ما الذي تفحصه؟
   <details><summary>الإجابة</summary>`metric weights` على الطرفين عبر `show ip protocols`؛ أحدهما غيّر قيم K عن الافتراضي.</details>
3. سلسلتا المفاتيح على الطرفين بالنص نفسه، لكن R1 يستخدم `key 1` وR2 `key 5`، والمصادقة MD5. هل تنجح؟
   <details><summary>الإجابة</summary>لا؛ رقم المفتاح جزء من التحقق في EIGRP MD5، ويجب أن يملك المستقبل المفتاح بالرقم المرسل نفسه.</details>
4. يسقط جوار EIGRP كل يوم في الساعة نفسها منذ أسبوع. ما السبب المرجح؟
   <details><summary>الإجابة</summary>مشكلة في صلاحية المفاتيح (`send-lifetime` أو `accept-lifetime`) مع ساعة غير متزامنة، أو جدول أعمال يغير الإعداد. ابدأ بـ `show key chain` و`show ntp status`.</details>
5. يعمل الجوار ثم يسقط كل دقيقة تقريباً مع `retry limit exceeded`، وعمود Q Cnt غير صفري. ماذا يعني ذلك؟
   <details><summary>الإجابة</summary>الجار يستقبل Hello (Multicast) لكن الرسائل الموثوقة الأحادية أو تأكيداتها لا تصل، فيعيد الراوتر الإرسال 16 مرة ثم يُسقطه. افحص قوائم التحكم والطبقة الثانية وMTU الفعلي للمسار وفقد الحزم.</details>
6. هل يمكن استخدام HMAC-SHA-256 في الوضع الكلاسيكي؟
   <details><summary>الإجابة</summary>لا، الوضع الكلاسيكي يدعم MD5 فقط؛ HMAC-SHA-256 يحتاج الوضع المسمى (ويمكن التحويل بـ `eigrp upgrade-cli`).</details>

#### اللابات وبنك الأسئلة

- [لاب ENCOR 04-01: EIGRP بالوضع المسمى](../../../ccnp-enterprise/encor/04-eigrp/labs/encor-lab-04-01-eigrp-named-mode-variance-stub/README.md) — المستوى المتوسط.
- [لاب ENARSI 02-01: EIGRP بالوضع المسمى مع المصادقة وأعطال الجوار](../../../ccnp-enterprise/enarsi/02-advanced-eigrp/labs/enarsi-lab-02-01-eigrp-named-mode/README.md) — المستوى المتقدم.
- [لاب ENARSI 10-01: عشر تذاكر استكشاف أعطال](../../../ccnp-enterprise/enarsi/10-advanced-troubleshooting/labs/enarsi-lab-10-01-capstone-troubleshooting/README.md) — مستوى الخبير.
- لا يوجد بعد بنك أسئلة خاص بهذا الموضوع؛ استخدم [محاكي الامتحانات](../../../exam/index.html).
- [وحدة ENARSI 02: EIGRP المتقدم](../../../ccnp-enterprise/enarsi/02-advanced-eigrp/README.md) و[وحدة ENCOR 04: EIGRP](../../../ccnp-enterprise/encor/04-eigrp/README.md).
- قسم مرتبط: [1.9.a عائلات العناوين](#topic-1.9.a).

<a id="topic-1.9.c"></a>
### 1.9.c — اختيار المسار الخالي من الحلقات في EIGRP (Loop-free path selections (RD, FD, FC, successor, feasible successor, stuck in active))

#### الشرح

ضمن الهدف 1.9 (استكشاف أعطال EIGRP)، هذا الموضوع هو قلب EIGRP: خوارزمية **DUAL (Diffusing Update Algorithm)** التي تضمن أن كل مسار يُثبَّت **خالٍ من الحلقات**، وأن البديل الجاهز يُستخدم فوراً دون أي حساب أو سؤال. يحتفظ كل راوتر في **جدول الطوبولوجيا (Topology table)** بكل المسارات التي أعلنها جيرانه لكل وجهة، ثم يطبق المصطلحات التالية:

| المصطلح | التعريف |
|---|---|
| **المسافة المعلنة (Reported Distance – RD)** وتسمى أيضاً Advertised Distance | المقياس من **الجار** إلى الوجهة، كما أعلنه الجار نفسه |
| **المقياس الكلي عبر الجار** | RD + كلفة الرابط من الراوتر إلى الجار (تُجمع مكونات التأخير وتُؤخذ أقل سعة، ثم يُحسب المقياس) |
| **المسافة المجدية (Feasible Distance – FD)** | أفضل (أقل) مقياس كلي إلى الوجهة، وبدقة: أقل مقياس عرفه الراوتر منذ آخر مرة انتقل فيها المسار من Active إلى Passive |
| **الخلف (Successor)** | الجار الذي يقدم المسار صاحب FD؛ مساره يُثبّت في جدول التوجيه |
| **شرط الجدوى (Feasibility Condition – FC)** | يكون جار بديل خالياً من الحلقات بالتأكيد إذا كانت **RD الخاصة به < FD الحالية** |
| **الخلف المجدي (Feasible Successor – FS)** | جار بديل يحقق شرط الجدوى؛ نسخة احتياطية جاهزة تُستخدم فوراً عند سقوط الخلف |

**لماذا يضمن شرط الجدوى غياب الحلقات؟** إذا كان الجار أقرب إلى الوجهة مني (RD أقل من أفضل مقياس لدي)، فمن المستحيل أن يمر مساره عبري؛ لأنه لو مر عبري لكان مقياسه أكبر من مقياسي. الشرط **متحفظ**: قد يرفض بديلاً سليماً لا يمر بالفعل عبري، لكنه لا يقبل أبداً بديلاً يسبب حلقة.

**المسار Passive والمسار Active:**

- **Passive (P):** الحالة الطبيعية المستقرة؛ للمسار خلف ولا حسابات جارية.
- عند سقوط الخلف: إذا وُجد **FS** ينتقل الراوتر إليه **محلياً وفوراً** (Local computation) ويبقى المسار Passive. هذا ما يجعل تقارب EIGRP فائق السرعة.
- إذا لم يوجد FS: يصبح المسار **Active (A)**، ويرسل الراوتر **Query** إلى كل جيرانه يسألهم عن مسار بديل، وينتظر **Reply** من كل واحد منهم. وكل جار لا يملك FS يرسل Query إلى جيرانه بدوره، فينتشر السؤال (Diffusing) في الشبكة.

**العالق في الحالة النشطة (Stuck In Active – SIA):** إذا تأخر جار في الرد على Query لأن السؤال ينتشر في شبكة كبيرة، أو لأن رابطاً يفقد الحزم، أو لأن جاراً معالجه مشغول، ينتظر الراوتر حتى **مؤقت Active** وقيمته الافتراضية **3 دقائق**. في تطبيق Cisco الحديث يرسل الراوتر عند منتصف المدة (**90 ثانية**) رسالة **SIA-Query** إلى الجار المتأخر؛ إن رد بـ **SIA-Reply** («ما زلت أبحث») يستمر الانتظار، وإن لم يرد يُعلن المسار عالقاً و**يُسقط الجوار** مع ذلك الجار، فتضيع معه كل المسارات الأخرى. لذلك SIA مشكلة كبيرة في الشبكات الكبيرة. ويُعدّل المؤقت بـ `timers active-time <min>` (في الوضع المسمى تحت `topology base`).

**الوقاية من SIA = تقليص نطاق الاستعلام (Query scope):**

1. **راوترات Stub** (القسم 1.9.d): لا يُرسل إليها Query.
2. **التلخيص** (القسم 1.5): الراوتر الذي يستقبل Query عن بادئة لا يعرفها بالتفصيل (لأنه يعرف الملخص فقط) يرد فوراً «لا أعرفها» دون نشر السؤال.
3. **إصلاح الروابط** الفاقدة للحزم وأحمال المعالجات.

```mermaid
flowchart TD
    F["سقط الخلف"] --> Q{"يوجد Feasible Successor؟"}
    Q -- "نعم" --> L["انتقال فوري محلي: المسار يبقى Passive"]
    Q -- "لا" --> A["المسار Active: Query إلى كل الجيران"]
    A --> R{"وصلت كل الردود قبل انتهاء Active timer؟"}
    R -- "نعم" --> P["اختيار خلف جديد: Passive"]
    R -- "لا (بعد SIA-Query بلا رد)" --> S["SIA: إسقاط الجوار مع الجار المتأخر"]
```

#### مثال عملي

R1 يصل إلى شبكة R4 `10.4.10.0/24` عبر R2 أو R3. كل الروابط GigabitEthernet (سعة 1 Gbps، تأخير افتراضي 10 µs أي 1 بوحدة عشرات الميكروثانية)، لكن رابط R1–R3 مضبوط بـ `delay 3`. المقياس الكلاسيكي = 256 × (10⁷ ÷ أقل سعة بالكيلوبت + مجموع التأخير بعشرات الميكروثانية):

| المسار | التأخير الكلي | المقياس الكلي | RD (من الجار) |
|---|---|---|---|
| عبر R2 | 1 + 1 + 1 = 3 | 256 × (10 + 3) = **3328** | 256 × (10 + 2) = 3072 |
| عبر R3 | 3 + 1 + 1 = 5 | 256 × (10 + 5) = 3840 | 256 × (10 + 2) = 3072 |

FD = 3328 عبر R2 (الخلف). وR3 يعلن RD = 3072 < 3328، فيحقق شرط الجدوى، وهو **FS**. (مخرجات تمثيلية):

```text
R1# show ip eigrp topology 10.4.10.0/24
EIGRP-IPv4 Topology Entry for AS(100)/ID(10.0.0.1) for 10.4.10.0/24
  State is Passive, Query origin flag is 1, 1 Successor(s), FD is 3328
  Descriptor Blocks:
  10.255.12.2 (GigabitEthernet0/0), from 10.255.12.2, Send flag is 0x0
      Composite metric is (3328/3072), route is Internal
      Vector metric:
        Minimum bandwidth is 1000000 Kbit
        Total delay is 30 microseconds
        ...
  10.255.13.2 (GigabitEthernet0/1), from 10.255.13.2, Send flag is 0x0
      Composite metric is (3840/3072), route is Internal
      ...

R1# show ip eigrp topology
P 10.4.10.0/24, 1 successors, FD is 3328
        via 10.255.12.2 (3328/3072), GigabitEthernet0/0
        via 10.255.13.2 (3840/3072), GigabitEthernet0/1
```

القيمتان بين القوسين هما (المقياس الكلي/RD). الآن نغير التأخير على رابط R3–R4 إلى 5: يصبح RD من R3 = 256 × (10 + 5 + 1) = 4096، وهو **أكبر** من FD 3328، فلا يحقق الشرط، ويختفي R3 من الأمر العادي، ولا يظهر إلا مع `all-links`:

```text
R1# show ip eigrp topology all-links
P 10.4.10.0/24, 1 successors, FD is 3328, serno 41
        via 10.255.12.2 (3328/3072), GigabitEthernet0/0
        via 10.255.13.2 (4864/4096), GigabitEthernet0/1
```

إذا سقط R2 الآن فلا FS، فيصبح المسار Active ويُرسل Query (يمكن رؤيته بـ `show ip eigrp topology active` لحظياً). وفي حالة SIA تظهر رسالة مثل (تمثيلية):

```text
%DUAL-3-SIA: Route 10.4.10.0/24 stuck-in-active state in IP-EIGRP(0) 100.  Cleaning up
%DUAL-5-NBRCHANGE: EIGRP-IPv4 100: Neighbor 10.255.13.2 (GigabitEthernet0/1) is down: stuck in active
```

#### الأخطاء الشائعة

- **مقارنة RD بالمقياس الكلي للبديل** بدلاً من مقارنتها بـ FD.
- **الظن أن المسار الثاني الأقل جودة يُستخدم دائماً احتياطياً:** إن لم يحقق شرط الجدوى فهو ليس FS، ويحتاج Query عند الفشل.
- **عدم استخدام `all-links`** فيبدو أن الجار البديل لا يعلن المسار أصلاً.
- **معالجة SIA برفع `timers active-time`** فقط بدلاً من تقليص نطاق الاستعلام.
- **نسيان أن FD تاريخية:** بعد تحسن مسار ثم سوئه تبقى FD أقل قيمة منذ آخر انتقال من Active إلى Passive.
- **إلقاء اللوم على الراوتر الذي أعلن SIA:** المشكلة الحقيقية غالباً عند جار في عمق الشبكة لم يرد.

#### استكشاف الأعطال

1. `show ip eigrp topology <prefix>/<len>`: FD والخلف والـ FS والمقاييس التفصيلية (أقل سعة، مجموع التأخير، عدد القفزات).
2. `show ip eigrp topology all-links`: كل المسارات بما فيها غير المجدية.
3. `show ip eigrp topology active`: المسارات النشطة الآن، والجيران الذين لم يردوا (يُعلَّمون بحرف `r` في المخرجات).
4. `show ip eigrp neighbors`: عمود `Q Cnt` غير الصفري يدل على رسائل عالقة.
5. `show logging | include DUAL`: رسائل `SIA` و`NBRCHANGE`.
6. `show eigrp address-family ipv4 events` (أو `show ip eigrp events`): سجل أحداث DUAL.
7. `debug eigrp fsm` في اللاب: يعرض حساب FC واختيار الخلف خطوة بخطوة.
8. لتتبع SIA: انتقل جاراً بعد جار باتجاه الجار الذي لم يرد وكرر `show ip eigrp topology active` حتى تجد الرابط أو الراوتر المسبب.

#### نقاط مهمة للامتحان

- FC: RD للبديل < FD الحالية ⇐ البديل FS خالٍ من الحلقات.
- في `show ip eigrp topology` الأرقام بين القوسين هي (المقياس الكلي/RD).
- وجود FS = تقارب محلي فوري دون Query؛ غيابه = المسار Active وQuery لكل الجيران.
- مؤقت Active الافتراضي 3 دقائق، وSIA-Query عند 90 ثانية، وعند عدم الرد يُسقط الجوار.
- الوقاية من SIA: Stub والتلخيص لتقليص نطاق الاستعلام.
- `all-links` يُظهر المسارات التي لا تحقق شرط الجدوى.

#### أسئلة مراجعة

1. FD لوجهة هي 2816. الجار A يعلن RD = 2560، والجار B يعلن RD = 2816. من منهما FS؟
   <details><summary>الإجابة</summary>A فقط، لأن 2560 < 2816. أما B فـ RD تساوي FD، والشرط يتطلب أن تكون أقل تماماً.</details>
2. لماذا يمكن أن يكون مسار سليم بلا حلقة غير مجدٍ في EIGRP؟
   <details><summary>الإجابة</summary>لأن شرط الجدوى متحفظ: يقبل البديل فقط إذا أثبت رياضياً أنه أقرب إلى الوجهة من الراوتر نفسه. قد يكون البديل سليماً لكن RD الخاصة به أكبر من FD، فلا يُقبل كـ FS.</details>
3. سقط الخلف ولا يوجد FS. ماذا يحدث بالترتيب؟
   <details><summary>الإجابة</summary>يصبح المسار Active، ويُرسل Query لكل الجيران، وينتظر Reply من كل منهم، ثم يختار الخلف الجديد بأقل مقياس ويعود Passive. إن لم يرد جار خلال المؤقت (بعد SIA-Query بلا رد) يُسقط الجوار معه.</details>
4. شبكة hub-and-spoke بها 300 فرع، وتظهر رسائل SIA عند سقوط أي رابط. ما الحلان الأهم؟
   <details><summary>الإجابة</summary>جعل الفروع `eigrp stub` لكي لا تُسأل، وتلخيص المسارات عند المحور نحو الفروع وعند حدود التوزيع، فيتقلص نطاق الاستعلام.</details>
5. في المثال أعلاه بعد تعديل تأخير R3–R4 إلى 5، هل يُستخدم المسار عبر R3 مع `variance 2`؟
   <details><summary>الإجابة</summary>لا؛ رغم أن 4864 ≤ 2 × 3328 = 6656، فإن المسار ليس FS (4096 > 3328)، وvariance لا يستخدم إلا الخلفاء المجديين.</details>
6. ما الأمر الذي يُظهر لك الجيران الذين لم يردوا بعد على Query لمسار نشط؟
   <details><summary>الإجابة</summary>`show ip eigrp topology active`، حيث يُعلَّم الجيران المنتظر ردهم.</details>

#### اللابات وبنك الأسئلة

- [لاب ENCOR 04-01: الخلفاء المجديون وVariance وStub](../../../ccnp-enterprise/encor/04-eigrp/labs/encor-lab-04-01-eigrp-named-mode-variance-stub/README.md) — المستوى المتوسط.
- [لاب ENARSI 02-01: EIGRP بالوضع المسمى (اختيار المسار وأعطاله)](../../../ccnp-enterprise/enarsi/02-advanced-eigrp/labs/enarsi-lab-02-01-eigrp-named-mode/README.md) — المستوى المتقدم.
- لا يوجد بعد بنك أسئلة خاص بهذا الموضوع؛ استخدم [محاكي الامتحانات](../../../exam/index.html).
- [وحدة ENARSI 02: EIGRP المتقدم](../../../ccnp-enterprise/enarsi/02-advanced-eigrp/README.md) و[وحدة ENCOR 04: EIGRP](../../../ccnp-enterprise/encor/04-eigrp/README.md).
- أقسام مرتبطة: [1.9.d Stub](#topic-1.9.d) و[1.9.e توزيع الحمل](#topic-1.9.e) و[1.9.f المقاييس](#topic-1.9.f).

<a id="topic-1.9.d"></a>
### 1.9.d — راوترات Stub في EIGRP (Stubs)

#### الشرح

ضمن الهدف 1.9، يعالج هذا الموضوع مشكلتين في تصاميم **المحور والأطراف (Hub-and-spoke)** والفروع: الأولى أن الفروع تُسأل في كل **Query** فيتسع نطاق الاستعلام ويزيد خطر **SIA** (القسم 1.9.c)، والثانية أن فرعاً متصلاً بمحورين قد يتحول إلى **طريق عبور (Transit)** بينهما إذا انقطع الرابط بين المحورين، فتمر حركة المركز عبر خطوط الفرع الضعيفة.

**ميزة Stub في EIGRP** تحل المشكلتين. عندما يُضبط الراوتر بـ `eigrp stub`، يُعلن ذلك لجيرانه في رسائل Hello، فيحدث ما يلي:

1. **الجيران لا يرسلون Query إلى الراوتر Stub** عن أي مسار. فإذا فقد المحور مساراً، لا ينتظر ردود عشرات الفروع.
2. **الراوتر Stub لا يعيد إعلان المسارات التي تعلمها من جيران EIGRP آخرين**، فلا يكون طريق عبور بين المحورين. هو يعلن فقط الأنواع التي يسمح بها الأمر.

**خيارات الأمر:** `eigrp stub [receive-only] | [connected] [summary] [static] [redistributed] [leak-map <name>]`

| الخيار | يعلن الراوتر Stub |
|---|---|
| (بدون خيارات) | الافتراضي: `connected summary` |
| `connected` | الشبكات المتصلة المشمولة بـ `network` (أو المعاد توزيعها كـ connected) |
| `summary` | الملخصات اليدوية والتلقائية المضبوطة عليه |
| `static` | المسارات الثابتة **المعاد توزيعها** في EIGRP |
| `redistributed` | كل المسارات المعاد توزيعها من بروتوكولات أخرى |
| `leak-map <name>` | يسمح بتسريب مسارات تعلمها من جيران EIGRP، حسب خريطة مسارات |
| `receive-only` | **لا يعلن شيئاً إطلاقاً**؛ يستقبل فقط. ولا يُجمع مع الخيارات الأخرى |

انتبه: الخياران `static` و`redistributed` **لا يعيدان التوزيع بأنفسهما**؛ هما يسمحان فقط بإعلان مسارات أُعيد توزيعها بالفعل بأمر `redistribute`. وكذلك `connected` لا يعلن إلا ما يشمله EIGRP.

**مكان الأمر:** في الوضع الكلاسيكي تحت `router eigrp <as>`، وفي الوضع المسمى على مستوى عائلة العناوين `address-family ipv4 unicast autonomous-system <as>` (وليس تحت `topology base`). وتغيير إعداد Stub **يعيد تكوين الجيران**، فتوقع انقطاعاً قصيراً عند تطبيقه.

**أين يُضبط؟** على **الراوترات الطرفية** فقط، لا على المحور. ضبطه على المحور يجعله لا يعيد إعلان مسارات الفروع لبقية الشبكة، فتنقطع الفروع عن المركز.

**الحالة الكلاسيكية التي يكسر فيها Stub الشبكة:** فرع فيه راوتران R-A وR-B، كل منهما متصل بخط WAN، وكلاهما Stub، وبينهما رابط LAN. إذا انقطع خط R-A، فشبكات R-A الخاصة (غير المشتركة) لا يعلنها R-B إلى المركز، لأنها شبكات تعلمها R-B من جار EIGRP، وهو Stub لا يعيد إعلانها. الحل `leak-map` على الراوترين للسماح بتسريب مسارات الجار المحلي، أو عدم جعل الرابط الداخلي جزءاً من التصميم بهذا الشكل.

```mermaid
flowchart LR
    H1["المحور HQ-A"] --- B["فرع R4 (eigrp stub connected summary)"]
    H2["المحور HQ-B"] --- B
    H1 -. "Query لا تُرسل إلى R4" .-> B
    H1 -- "عند سقوط رابط HQ-A–HQ-B: لا عبور عبر R4" --- H2
```

#### مثال عملي

الفرع R4 متصل بالراوترين R2 وR3، ويعلن شبكاته `10.4.0.0/16` بملخص. الإعداد بالوضع المسمى:

```text
R4(config)# router eigrp ENT
R4(config-router)# address-family ipv4 unicast autonomous-system 100
R4(config-router-af)#  eigrp stub connected summary
%DUAL-5-NBRCHANGE: EIGRP-IPv4 100: Neighbor 10.255.24.1 (GigabitEthernet0/0) is down: peer info changed
%DUAL-5-NBRCHANGE: EIGRP-IPv4 100: Neighbor 10.255.24.1 (GigabitEthernet0/0) is up: new adjacency
```

التحقق على المحور R2 (مخرجات تمثيلية):

```text
R2# show ip eigrp neighbors detail GigabitEthernet0/1
EIGRP-IPv4 Neighbors for AS(100)
H   Address                 Interface              Hold Uptime   SRTT   RTO  Q  Seq
                                                   (sec)         (ms)       Cnt Num
0   10.255.24.2             Gi0/1                    13 00:01:05    5   100  0  18
   Version 23.0/2.0, Retrans: 0, Retries: 0, Prefixes: 1
   Topology-ids from peer - 0
   Stub Peer Advertising (CONNECTED SUMMARY ) Routes
   Suppressing queries
```

السطران الأخيران يؤكدان أن R4 Stub وأن R2 لن يسأله. وعلى R4 نفسه:

```text
R4# show ip protocols | include Stub|stub
    Stub, connected, summary
```

**تذكرة عطل:** بعد تعديل أجراه زميل، ظهر أن المركز لا يرى شبكات R4، مع أن الجيرة قائمة:

```text
R2# show ip eigrp neighbors detail | include Stub
   Stub Peer Advertising (NONE) Routes
```

`NONE` تعني `eigrp stub receive-only`. الإصلاح: `eigrp stub connected summary`.

ولتجربة إثبات منع العبور: اقطع الرابط بين R2 وR3. بدون Stub كان R3 سيتعلم شبكات R2 عبر R4؛ ومع Stub لا يحدث ذلك، فتمر الحركة بين R2 وR3 عبر R1 فقط.

#### الأخطاء الشائعة

- **ضبط `receive-only`** على فرع يجب أن يعلن شبكاته.
- **ضبط Stub على المحور** فتختفي مسارات الفروع من المركز.
- **توقع أن `eigrp stub static` يعلن المسارات الثابتة** دون `redistribute static`.
- **فرع بمسارين داخليين (راوتران Stub)** دون `leak-map`، فتختفي شبكات أحدهما عند انقطاع خطه.
- **استخدام Stub في تصميم يحتاج الفرع طريقاً احتياطياً بين موقعين**، فيُفقد هذا الاحتياط.
- **كتابة الأمر تحت `topology base`** في الوضع المسمى بدلاً من مستوى العائلة.
- **نسيان أن تطبيق الأمر يعيد تكوين الجيران**، فيُنفذ في ساعات العمل.

#### استكشاف الأعطال

1. على الجار (المحور): `show ip eigrp neighbors detail` وابحث عن `Stub Peer Advertising (...)` و`Suppressing queries`. القيمة بين القوسين تكشف خيارات Stub.
2. على الفرع: `show ip protocols` أو `show eigrp protocols` لرؤية خيارات Stub.
3. `show ip eigrp topology` على المحور: ما الذي يصل من الفرع؟ وقارنه بما يُفترض أن يُعلن.
4. `show running-config | section router eigrp`: هل يوجد `redistribute static` حين يُستخدم الخيار `static`؟ وهل `leak-map` تشير إلى خريطة موجودة؟
5. إذا تكرر SIA: ابحث عن فروع ليست Stub بـ `show ip eigrp neighbors detail` على المحاور.
6. `show ip eigrp topology active` أثناء الحدث للتأكد أن الـ Queries لم تعد تُرسل للفروع.

#### نقاط مهمة للامتحان

- الافتراضي لـ `eigrp stub` هو `connected summary`.
- الجيران لا يرسلون Query إلى راوتر Stub، فيتقلص نطاق الاستعلام وتقل احتمالات SIA.
- الراوتر Stub لا يعيد إعلان مسارات تعلمها من جيران EIGRP (ليس Transit) إلا بـ `leak-map`.
- `receive-only` لا يعلن شيئاً ولا يُجمع مع خيارات أخرى.
- يُضبط على الفروع لا على المحور، ويُتحقق منه على الجار بـ `show ip eigrp neighbors detail`.
- `static` و`redistributed` يحتاجان إعادة توزيع فعلية.

#### أسئلة مراجعة

1. فرع ضُبط بـ `eigrp stub` فقط. ما الذي يعلنه؟
   <details><summary>الإجابة</summary>الشبكات المتصلة والملخصات، لأن الافتراضي `connected summary`.</details>
2. فرع ضُبط بـ `eigrp stub static`، وعليه مسار ثابت إلى شبكة كاميرات، والمركز لا يراه. لماذا؟
   <details><summary>الإجابة</summary>لأن الخيار يسمح بإعلان المسارات الثابتة المعاد توزيعها فقط، ولا يوجد `redistribute static`. كما أن الخيار وحده يلغي `connected summary` الافتراضيين، فالأفضل `eigrp stub connected summary static` مع `redistribute static`.</details>
3. يرى المحور `Stub Peer Advertising (NONE) Routes` لجار فرع. ما المعنى؟
   <details><summary>الإجابة</summary>الفرع مضبوط بـ `eigrp stub receive-only`، فلا يعلن أي مسار.</details>
4. كيف يساعد Stub على منع SIA؟
   <details><summary>الإجابة</summary>لا يُرسل المحور Query إلى الجيران Stub، فلا ينتظر ردودهم، ويبقى نطاق الاستعلام صغيراً، فتقل فرص انتظار جار بطيء حتى انتهاء مؤقت Active.</details>
5. فرع فيه راوتران Stub متصلان معاً بـ LAN، ولكل منهما خط WAN. انقطع خط الأول فاختفت شبكة خاصة متصلة به فقط. ما الحل؟
   <details><summary>الإجابة</summary>`leak-map` على الراوتر الثاني تسمح بتسريب مسارات تعلمها من جاره المحلي، لأن Stub لا يعيد إعلان مسارات EIGRP المتعلمة افتراضياً.</details>
6. هل يجب ضبط `eigrp stub` على المحور أيضاً لكي يعمل؟
   <details><summary>الإجابة</summary>لا؛ يُضبط على الفرع فقط ويُعلنه في Hello، والمحور يتعرف عليه تلقائياً. ضبطه على المحور خطأ يمنع إعلان مسارات الفروع لبقية الشبكة.</details>

#### اللابات وبنك الأسئلة

- [لاب ENCOR 04-01: فرع Stub بخيار connected/summary](../../../ccnp-enterprise/encor/04-eigrp/labs/encor-lab-04-01-eigrp-named-mode-variance-stub/README.md) — المستوى المتوسط.
- [لاب ENARSI 02-01: فرع Stub ثنائي الاتصال وأعطاله](../../../ccnp-enterprise/enarsi/02-advanced-eigrp/labs/enarsi-lab-02-01-eigrp-named-mode/README.md) — المستوى المتقدم.
- لا يوجد بعد بنك أسئلة خاص بهذا الموضوع؛ استخدم [محاكي الامتحانات](../../../exam/index.html).
- [وحدة ENARSI 02: EIGRP المتقدم](../../../ccnp-enterprise/enarsi/02-advanced-eigrp/README.md) (قسم Stub routing) و[وحدة ENCOR 04: EIGRP](../../../ccnp-enterprise/encor/04-eigrp/README.md).
- أقسام مرتبطة: [1.9.c DUAL وSIA](#topic-1.9.c) و[1.5 التلخيص](#topic-1.5).

<a id="topic-1.9.e"></a>
### 1.9.e — توزيع الحمل المتساوي وغير المتساوي في EIGRP (Load balancing (equal and unequal cost))

#### الشرح

ضمن الهدف 1.9، يتميز EIGRP عن OSPF بقدرته على **توزيع الحمل على مسارات غير متساوية الكلفة (Unequal-cost load balancing)**، وهي ميزة يسأل عنها الامتحان كثيراً. لكن القاعدة الأولى: **توزيع الحمل في EIGRP لا يتجاوز أبداً قاعدة الخلو من الحلقات**؛ أي مسار إضافي يجب أن يكون **Successor** أو **Feasible Successor** (القسم 1.9.c).

**1. التوزيع المتساوي (Equal-cost):** إذا وُجدت عدة مسارات بالمقياس نفسه تماماً، يُثبتها EIGRP كلها حتى حد `maximum-paths`. القيمة الافتراضية **4**، والحد الأعلى يعتمد على المنصة والإصدار (32 في كثير من إصدارات IOS 15 وIOS XE). والقيمة 1 تعطل التوزيع. لاحظ أن التساوي يعني تساوي **المقياس الكلي** بالضبط؛ فرق تأخير بسيط على رابط يكسر التساوي.

**2. التوزيع غير المتساوي (Unequal-cost) بالأمر `variance <n>`:** المعامل n عدد صحيح من 1 (الافتراضي، أي متساوي فقط) إلى 128. يُثبّت EIGRP كل مسار يحقق **الشروط الثلاثة معاً**:

1. المسار **خلف مجدٍ (FS)**: RD < FD.
2. مقياسه الكلي **≤ n × FD** (بعض وثائق Cisco تقول «أقل من»، فلا تبنِ إجابة على حالة التساوي الحدية).
3. عدد المسارات الكلي لا يتجاوز `maximum-paths`.

**3. نسبة التوزيع:** مع `traffic-share balanced` (الافتراضي) تُوزع الحركة **بنسبة عكسية للمقياس**: المسار الأفضل يحمل حصة أكبر. ويظهر ذلك في `show ip route <prefix>` كقيمة **`traffic share count`** لكل مسار. أما `traffic-share min across-interfaces` فيُثبت كل المسارات المقبولة في الجدول لكنه **يرسل الحركة عبر الأفضل فقط**؛ الفائدة أن البدائل جاهزة في جدول التوجيه للتحول السريع.

**4. ماذا يفعل مستوى التمرير؟** جدول التوجيه يحدد المسارات والحصص، لكن **CEF** هو من يوزع الحزم فعلياً، وافتراضياً يوزع **لكل تدفق (Per-destination / per-flow)** بتجزئة عنوان المصدر والوجهة، لا لكل حزمة. لذلك قد يبدو أن تدفقاً واحداً (مثل نقل ملف بين جهازين) يستخدم مساراً واحداً فقط، وهذا طبيعي. التوزيع لكل حزمة (`ip load-sharing per-packet` على الواجهة) ممكن لكنه يسبب وصول الحزم بغير ترتيبها، ولا يُنصح به.

**مكان الأوامر:** في الوضع الكلاسيكي `variance` و`maximum-paths` و`traffic-share` تحت `router eigrp <as>`؛ وفي الوضع المسمى تحت **`topology base`** داخل العائلة. وفي VRF تحت عائلة الـ VRF نفسها.

| الأمر | الافتراضي | الأثر |
|---|---|---|
| `maximum-paths <n>` | 4 | أقصى عدد للمسارات المثبتة لكل وجهة |
| `variance <n>` | 1 | يسمح بمسارات FS حتى n × FD |
| `traffic-share balanced` | مفعّل | توزيع عكسي حسب المقياس |
| `traffic-share min across-interfaces` | — | تثبيت الكل واستخدام الأفضل فقط |

**ضبط التصميم:** لجعل مسار احتياطي مرشحاً لـ variance، يجب أولاً أن تجعله FS، وذلك عادةً بتعديل **التأخير (`delay`)** على الروابط، لا بتعديل `bandwidth` الذي يؤثر في QoS وفي OSPF وغيرهما.

```mermaid
flowchart TD
    A["مسار بديل في جدول الطوبولوجيا"] --> B{"RD < FD؟ (FS)"}
    B -- "لا" --> X["لا يُستخدم مهما كانت variance"]
    B -- "نعم" --> C{"المقياس ≤ variance × FD؟"}
    C -- "لا" --> Y["يبقى FS احتياطياً فقط"]
    C -- "نعم" --> D{"العدد ضمن maximum-paths؟"}
    D -- "نعم" --> E["يُثبت ويحمل حصة عكسية حسب المقياس"]
    D -- "لا" --> Y
```

#### مثال عملي

نكمل مثال القسم 1.9.c: R1 يصل إلى `10.4.10.0/24` عبر R2 بمقياس **3328** (FD) وعبر R3 بمقياس **3840** وRD = 3072، فـ R3 خلف مجدٍ. بدون variance يُثبت مسار R2 فقط. الحساب: 2 × 3328 = 6656، و3840 ≤ 6656، إذن `variance 2` تكفي.

```text
R1(config)# router eigrp ENT
R1(config-router)# address-family ipv4 unicast autonomous-system 100
R1(config-router-af)# topology base
R1(config-router-af-topology)#  variance 2
R1(config-router-af-topology)# end

R1# show ip route 10.4.10.0
Routing entry for 10.4.10.0/24
  Known via "eigrp 100", distance 90, metric 3328, type internal
  Redistributing via eigrp 100
  Last update from 10.255.13.2 on GigabitEthernet0/1, 00:00:07 ago
  Routing Descriptor Blocks:
  * 10.255.12.2, from 10.255.12.2, 00:00:07 ago, via GigabitEthernet0/0
      Route metric is 3328, traffic share count is 240
      Total delay is 30 microseconds, minimum bandwidth is 1000000 Kbit
      ...
    10.255.13.2, from 10.255.13.2, 00:00:07 ago, via GigabitEthernet0/1
      Route metric is 3840, traffic share count is 208
      Total delay is 50 microseconds, minimum bandwidth is 1000000 Kbit
```

(مخرجات تمثيلية؛ قيم الحصص توضيحية.) النسبة 240 إلى 208 تساوي تقريباً 3840 إلى 3328، أي أن المسار الأفضل يأخذ حصة أكبر بنسبة عكسية للمقياس.

**تذكرة عطل:** بعد رفع تأخير رابط R3–R4 إلى 5 (القسم 1.9.c) صار مقياس R3 = 4864 وRD = 4096. ضبط المهندس `variance 3` ثم `variance 10` ولم يتغير شيء:

```text
R1# show ip eigrp topology all-links | section 10.4.10.0
P 10.4.10.0/24, 1 successors, FD is 3328, serno 52
        via 10.255.12.2 (3328/3072), GigabitEthernet0/0
        via 10.255.13.2 (4864/4096), GigabitEthernet0/1
```

السبب: RD 4096 > FD 3328، فالمسار ليس FS، وvariance لا تشمل إلا الخلفاء المجديين. الحل: إعادة التأخير على R3–R4 إلى 1 أو تقليله بحيث يصبح RD أقل من FD.

**مثال التوزيع المتساوي:** لو كان تأخير رابط R1–R3 مساوياً لرابط R1–R2 لصار المقياسان 3328، ولثُبتا معاً دون variance، بحصتين متساويتين، ضمن الحد الافتراضي 4 مسارات.

#### الأخطاء الشائعة

- **رفع variance لمسار ليس FS** وتوقع أن يُستخدم.
- **حساب variance على المقياس الخطأ:** المقارنة مع FD لا مع RD.
- **`maximum-paths 1`** مضبوط من قبل، فيلغي أي توزيع.
- **أحد المسارين D والآخر D EX** (داخلي وخارجي): يختلفان في المسافة الإدارية (90 مقابل 170)، فلا يُوزع بينهما.
- **تعديل `bandwidth` لجعل المسارات متساوية** فيتغير سلوك QoS وOSPF.
- **الحكم على التوزيع من تدفق واحد**، بينما CEF يوزع لكل تدفق.
- **كتابة `variance` في المكان الخطأ** في الوضع المسمى (ليس تحت `af-interface` بل تحت `topology base`).

#### استكشاف الأعطال

1. `show ip eigrp topology <prefix>/<len>` و`all-links`: هل البديل FS؟ وما مقياسه مقارنةً بـ n × FD؟
2. `show ip protocols` أو `show eigrp protocols`: قيم `Maximum path` و`Maximum metric variance`.
3. `show ip route <prefix>`: عدد المسارات المثبتة وقيم `traffic share count`.
4. `show ip cef <prefix> internal` أو `show ip cef exact-route <src> <dst>`: كيف يوزع CEF الحركة، وأي مسار يأخذه تدفق محدد.
5. `show interfaces` لمقارنة عدادات الحركة على الروابط بعد التطبيق.
6. تحقق من تساوي نوع المسار (داخلي/خارجي) ومن عدم وجود `offset-list` أو `distribute-list` يؤثر في المقياس.

#### نقاط مهمة للامتحان

- `maximum-paths` الافتراضي 4؛ `variance` الافتراضي 1 (متساوي فقط) وحدها الأعلى 128.
- شروط التوزيع غير المتساوي: FS (RD < FD) + المقياس ≤ variance × FD + ضمن maximum-paths.
- `traffic-share balanced` الافتراضي يوزع عكسياً حسب المقياس، ويظهر كـ `traffic share count`.
- `traffic-share min across-interfaces` يثبت المسارات ويستخدم الأفضل فقط.
- CEF يوزع لكل تدفق افتراضياً.
- في الوضع المسمى: `variance` و`maximum-paths` تحت `topology base`.
- OSPF لا يدعم التوزيع غير المتساوي، وEIGRP يدعمه.

#### أسئلة مراجعة

1. FD = 2816، ومسار بديل مقياسه 7680 وRD = 2560. ما أصغر قيمة variance لاستخدامه؟
   <details><summary>الإجابة</summary>البديل FS لأن 2560 < 2816. نحتاج n × 2816 ≥ 7680، أي n ≥ 2.73، فأصغر عدد صحيح هو 3 (3 × 2816 = 8448).</details>
2. ضُبطت `variance 128` ولا يزال مسار بديل غير مستخدم. ما الأسباب المحتملة؟
   <details><summary>الإجابة</summary>البديل لا يحقق شرط الجدوى (RD ≥ FD)، أو `maximum-paths` ممتلئ أو يساوي 1، أو أن البديل من نوع مختلف (خارجي مقابل داخلي).</details>
3. مساران بمقياسين 3328 و3840 مثبتان، والمستخدم يقول إن نقل ملف كبير لا يستخدم إلا رابطاً واحداً. هل هذا عطل؟
   <details><summary>الإجابة</summary>لا؛ CEF يوزع لكل تدفق، فالتدفق الواحد بين جهازين يسلك مساراً واحداً. التوزيع يظهر عند تعدد التدفقات.</details>
4. ما الفرق بين `traffic-share balanced` و`traffic-share min across-interfaces`؟
   <details><summary>الإجابة</summary>الأول يوزع الحركة على كل المسارات المثبتة بنسبة عكسية للمقياس؛ الثاني يثبت المسارات في الجدول لكنه يرسل الحركة عبر صاحب أقل مقياس فقط، ويبقي البقية جاهزة.</details>
5. أين يُكتب `variance` في EIGRP بالوضع المسمى داخل VRF RED؟
   <details><summary>الإجابة</summary>تحت `router eigrp <name>` ثم `address-family ipv4 unicast vrf RED autonomous-system <as>` ثم `topology base`.</details>
6. لجعل رابط احتياطي يشارك في الحمل، هل تعدل `bandwidth` أم `delay`؟ ولماذا؟
   <details><summary>الإجابة</summary>`delay`، لأنه يؤثر في مقياس EIGRP فقط، بينما `bandwidth` يؤثر في QoS وكلفة OSPF وحسابات أخرى. ويجب أن يجعل التعديل البديلَ FS أولاً.</details>

#### اللابات وبنك الأسئلة

- [لاب ENCOR 04-01: ضبط التأخير لإنشاء FS واستخدام variance 2](../../../ccnp-enterprise/encor/04-eigrp/labs/encor-lab-04-01-eigrp-named-mode-variance-stub/README.md) — المستوى المتوسط.
- [لاب ENARSI 02-01: توزيع الحمل غير المتساوي وأعطاله](../../../ccnp-enterprise/enarsi/02-advanced-eigrp/labs/enarsi-lab-02-01-eigrp-named-mode/README.md) — المستوى المتقدم.
- لا يوجد بعد بنك أسئلة خاص بهذا الموضوع؛ استخدم [محاكي الامتحانات](../../../exam/index.html).
- [وحدة ENARSI 02: EIGRP المتقدم](../../../ccnp-enterprise/enarsi/02-advanced-eigrp/README.md) و[وحدة ENCOR 04: EIGRP](../../../ccnp-enterprise/encor/04-eigrp/README.md).
- أقسام مرتبطة: [1.9.c اختيار المسار](#topic-1.9.c) و[1.9.f المقاييس](#topic-1.9.f).

<a id="topic-1.9.f"></a>
### 1.9.f — المقاييس في EIGRP (Metrics)

#### الشرح

ضمن الهدف 1.9، فهم المقياس هو ما يسمح لك بتوقع الخلف والخلف المجدي وتوزيع الحمل (1.9.c و1.9.e)، وبتفسير مسار «غريب» في تذكرة عطل. يحمل كل تحديث EIGRP **مقياساً متجهاً (Vector metric)** من عدة مكونات، ويحسب كل راوتر منها **مقياساً مركباً (Composite metric)** واحداً.

**مكونات المقياس المتجه:**

| المكون | كيف يتراكم على المسار | يدخل الحساب افتراضياً؟ |
|---|---|---|
| عرض النطاق (Bandwidth) | **أقل** قيمة على المسار (بالكيلوبت) | نعم (K1) |
| التأخير (Delay) | **مجموع** تأخيرات الواجهات الخارجة على المسار | نعم (K3) |
| الحمل (Load) | أسوأ قيمة (1 أفضل، 255 أسوأ) | لا (K2 = 0) |
| الموثوقية (Reliability) | أسوأ قيمة (255 أفضل) | لا (K4 = K5 = 0) |
| MTU | أقل قيمة | لا يدخل الحساب |
| عدد القفزات (Hop count) | يُحمل للحد من الحلقات (100 افتراضياً، حتى 255) | لا يدخل الحساب |

**المقياس الكلاسيكي (Classic metric – 32 بت):** المعادلة العامة:

`metric = 256 × [K1×BW + (K2×BW)/(256 − Load) + K3×Delay] × [K5/(Reliability + K4)]`

حيث BW = 10⁷ ÷ أقل عرض نطاق بالكيلوبت، وDelay = مجموع التأخيرات بوحدة **عشرات الميكروثانية**، والجزء الأخير يُهمل إذا كانت K5 = 0. وبالقيم الافتراضية **K1 = 1 وK3 = 1 والبقية 0** تصبح المعادلة:

`metric = 256 × (10⁷ / min-bandwidth-kbps + sum-of-delays / 10)`

(التأخير في `show interfaces` يُعرض بالميكروثانية، مثل `DLY 10 usec`، فنقسمه على 10.)

**القيم الافتراضية للواجهات (حسب المنصة والإصدار):**

| الواجهة | عرض النطاق | التأخير |
|---|---|---|
| GigabitEthernet | 1000000 Kbit | 10 µs |
| FastEthernet | 100000 Kbit | 100 µs |
| Ethernet 10 Mbps | 10000 Kbit | 1000 µs |
| Serial (T1) | 1544 Kbit | 20000 µs |
| Loopback | 8000000 Kbit | 5000 µs |

**قيم K (`metric weights`)** يجب أن تتطابق بين الجيران وإلا لا يتكون الجوار (القسم 1.9.b). الأمر `metric weights 0 1 0 1 0 0` (الصفر الأول هو TOS ويجب أن يكون 0)، وفي الوضع المسمى تُضاف K6: `metric weights 0 1 0 1 0 0 0`. **لا يُنصح أبداً بتفعيل Load أو Reliability**، لأنهما يتغيران باستمرار فيسببان تذبذب المسارات وإعادة الحسابات.

**قيد المقياس الكلاسيكي:** عند السرعات العالية يفقد المقياس قدرته على التمييز. الحد BW = 10⁷ ÷ السرعة يصبح 1 عند 10 Gbps، وأقل من 1 لما فوقها، والتأخير الافتراضي لكل الواجهات من 1 Gbps فما فوق هو 10 µs؛ فلا يفرق المقياس الكلاسيكي بين 10 و40 و100 Gbps.

**المقاييس الواسعة (Wide metrics – 64 بت)** في **الوضع المسمى**: تستخدم ثابت تحجيم 65536 وتقيس التأخير بـ**البيكوثانية**:

- Throughput = 65536 × 10⁷ ÷ عرض النطاق بالكيلوبت.
- Latency = 65536 × التأخير بالبيكوثانية ÷ 10⁶.
- المقياس = K1 × Throughput + K3 × Latency (بالقيم الافتراضية)، مع K6 للخصائص الممتدة (مثل Jitter وEnergy) معطلة افتراضياً.

ولأن جدول التوجيه (RIB) يقبل 32 بت فقط، يُقسم المقياس الواسع على **`metric rib-scale`** (افتراضياً **128**) قبل تثبيته؛ لذلك القيم في `show ip route` في الوضع المسمى أصغر من القيم في `show eigrp address-family ipv4 topology`. ويتعامل EIGRP تلقائياً مع جار كلاسيكي وجار مسمى في الشبكة نفسها.

**أدوات التحكم في المقياس:**

- **`delay <tens-of-µs>`** على الواجهة: الطريقة الموصى بها؛ `delay 3` تعني 30 µs. يؤثر في EIGRP فقط تقريباً.
- **`bandwidth <kbps>`**: يغير المقياس لكنه يؤثر أيضاً في كلفة OSPF وفي QoS وفي نسبة عرض النطاق المسموح لـ EIGRP نفسه (`bandwidth-percent`، افتراضياً 50%).
- **`offset-list <acl> in|out <offset> [interface]`**: يزيد مقياس المسارات المطابقة للقائمة بالقيمة المحددة، وهو أداة دقيقة لتفضيل مسار لبادئات معينة فقط.
- **عند إعادة التوزيع**: المقياس الأولي بخمس قيم (القسم 1.4).

```mermaid
flowchart LR
    U["Update من الجار: BW الأدنى + Delay المجمع + Load + Reliability + MTU + Hops"] --> A["أضف تأخير واجهتي الخارجة وخذ الأقل BW"]
    A --> K["طبق قيم K"]
    K --> C["المقياس المركب"]
    C --> R["كلاسيكي: يدخل RIB مباشرة / واسع: يقسم على rib-scale 128"]
```

#### مثال عملي

**أ) حساب ومقارنة مسارين (كلاسيكي):** من R1 إلى LAN على R4 (GigabitEthernet):

| المسار | أقل سعة | مجموع التأخير (عشرات µs) | المقياس |
|---|---|---|---|
| A: رابطا Gi ثم LAN Gi | 1000000 → 10 | 1 + 1 + 1 = 3 | 256 × (10 + 3) = **3328** |
| B: رابط FastEthernet ثم Gi ثم LAN | 100000 → 100 | 10 + 1 + 1 = 12 | 256 × (100 + 12) = **28672** |
| C: رابط T1 ثم LAN Gi | 1544 → 6476 | 2000 + 1 = 2001 | 256 × (6476 + 2001) = **2170112** |

ملاحظة: 10⁷ ÷ 1544 = 6476.68 ويُؤخذ الجزء الصحيح 6476.

**ب) قراءة المقياس على الراوتر** (مخرجات تمثيلية):

```text
R1# show interfaces GigabitEthernet0/1 | include BW|DLY
  MTU 1500 bytes, BW 1000000 Kbit/sec, DLY 30 usec,

R1# show ip eigrp topology 10.4.10.0/24 | begin 10.255.13.2
  10.255.13.2 (GigabitEthernet0/1), from 10.255.13.2, Send flag is 0x0
      Composite metric is (3840/3072), route is Internal
      Vector metric:
        Minimum bandwidth is 1000000 Kbit
        Total delay is 50 microseconds
        Reliability is 255/255
        Load is 1/255
        Minimum MTU is 1500
        Hop count is 2
        Originating router is 10.0.0.4
```

نتحقق: 256 × (10 + 50 ÷ 10) = 256 × 15 = 3840. والتأخير 50 = 30 (الرابط R1–R3 بعد `delay 3`) + 10 + 10.

**ج) الوضع المسمى:** رابط Gi واحد ثم LAN Gi: Throughput = 65536 × 10⁷ ÷ 10⁶ = 655360، وLatency لكل واجهة Gi = 65536 × 10⁷ ps ÷ 10⁶ = 655360، فالمجموع لواجهتين 1310720، والمقياس = 655360 + 1310720 = **1966080**، ويُثبت في RIB كـ 1966080 ÷ 128 = **15360**:

```text
R1# show eigrp address-family ipv4 topology 10.2.2.0/24 | include Composite
      Composite metric is (1966080/1310720), route is Internal
R1# show ip route 10.2.2.0 | include metric
  Known via "eigrp 100", distance 90, metric 15360, type internal
```

**د) offset-list** لجعل R1 يفضل R2 للبادئة `10.4.20.0/24` فقط:

```text
R1(config)# access-list 20 permit 10.4.20.0 0.0.0.255
R1(config)# router eigrp 100
R1(config-router)# offset-list 20 in 1000 GigabitEthernet0/1
```

#### الأخطاء الشائعة

- **نسيان أن التأخير يُجمع والسعة تُؤخذ الأقل**، فتُجمع السعات خطأً.
- **الخلط بين وحدات التأخير:** `show interfaces` بالميكروثانية، والأمر `delay` بعشرات الميكروثانية، والمعادلة بعشرات الميكروثانية.
- **تعديل K values** على راوتر واحد فيسقط الجوار.
- **تعديل `bandwidth`** لتوجيه EIGRP فيتأثر OSPF وQoS.
- **مقارنة قيم الوضع المسمى من `show eigrp ... topology` مع قيم RIB** دون القسمة على 128.
- **تجاهل تأخير الـ Loopback** (5000 µs) عند الحساب إذا أُعلنت شبكة Loopback.
- **الظن أن MTU أو عدد القفزات يدخلان الحساب**.
- **الظن أن المقياس يتأثر بواجهة الدخول:** يُضاف تأخير الواجهة التي يتعلم منها الراوتر المسار (أي الخارجة نحو الوجهة)، لذلك تغيير `delay` على الطرف البعيد لا يغير ما يحسبه الراوتر المحلي للرابط نفسه.

#### استكشاف الأعطال

1. `show ip eigrp topology <prefix>/<len>`: اقرأ `Vector metric` (أقل سعة، مجموع التأخير، الحمل، الموثوقية) واحسب المقياس يدوياً للتحقق.
2. `show interfaces <if> | include BW|DLY`: تأكد من القيم الفعلية على الواجهات، وابحث عن `bandwidth` أو `delay` معدلين.
3. `show ip protocols` أو `show eigrp protocols`: قيم K و`Metric version 64bit` و`Metric rib-scale`.
4. `show running-config | include offset-list|delay|bandwidth` لاكتشاف تعديلات مخفية.
5. قارن مخرجات الطرفين لتعرف أين اختلف التأخير المجمع، وتذكر أن كل راوتر يضيف تأخير واجهته هو.
6. `debug eigrp fsm` في اللاب لرؤية حساب FD عند تغيير قيمة.

#### نقاط مهمة للامتحان

- الكلاسيكي بالقيم الافتراضية: `256 × (10⁷/min BW kbps + sum delay/10)`، بـ K1 = K3 = 1.
- السعة = الأقل على المسار، والتأخير = المجموع؛ وLoad وReliability وMTU وHop count لا تدخل افتراضياً.
- تأخير Gi = 10 µs، وFastEthernet = 100 µs، وT1 = 20000 µs، وLoopback = 5000 µs.
- المقاييس الواسعة (64 بت) في الوضع المسمى، تُقسم على `metric rib-scale` = 128 عند التثبيت في RIB.
- عدّل `delay` لا `bandwidth` لتوجيه EIGRP؛ و`offset-list` لبادئات محددة.
- قيم K يجب أن تتطابق بين الجيران.

#### أسئلة مراجعة

1. احسب المقياس الكلاسيكي لمسار أقل سعة فيه 100000 Kbit ومجموع تأخيره 120 µs.
   <details><summary>الإجابة</summary>256 × (10⁷ ÷ 100000 + 120 ÷ 10) = 256 × (100 + 12) = 28672.</details>
2. مهندس أراد تفضيل مسار في EIGRP فرفع `bandwidth` على الواجهة، فتغيرت كلفة OSPF وسياسة QoS. ما الأداة الأنسب؟
   <details><summary>الإجابة</summary>تعديل `delay` على الواجهة، أو `offset-list` لبادئات محددة، لأنهما يؤثران في EIGRP دون بقية الخصائص.</details>
3. يظهر في `show eigrp address-family ipv4 topology` مقياس 1966080، وفي `show ip route` 15360. هل يوجد خطأ؟
   <details><summary>الإجابة</summary>لا؛ المقياس الواسع يُقسم على `metric rib-scale` (128 افتراضياً) قبل التثبيت: 1966080 ÷ 128 = 15360.</details>
4. لماذا يُعد تفعيل K2 (Load) فكرة سيئة؟
   <details><summary>الإجابة</summary>لأن الحمل يتغير باستمرار، فيتغير المقياس وتُرسل تحديثات وتُعاد حسابات DUAL ويتذبذب المسار، ولأن قيم K يجب أن تتطابق على كل الجيران.</details>
5. رابطان 10 Gbps و40 Gbps بالقيم الافتراضية في الوضع الكلاسيكي. لماذا قد لا يميز EIGRP بينهما؟
   <details><summary>الإجابة</summary>لأن حد السعة 10⁷ ÷ السعة يصبح 1 أو أقل لهذه السرعات، والتأخير الافتراضي 10 µs للجميع، فتقترب المقاييس أو تتساوى. الحل الوضع المسمى بالمقاييس الواسعة أو ضبط التأخير يدوياً.</details>
6. ما المكونات التي يُؤخذ منها الأقل، وما الذي يُجمع؟
   <details><summary>الإجابة</summary>يُؤخذ الأقل لعرض النطاق وMTU (والأسوأ للحمل والموثوقية)، ويُجمع التأخير، ويزيد عدد القفزات واحداً في كل قفزة.</details>

#### اللابات وبنك الأسئلة

- [لاب ENCOR 04-01: ضبط التأخير والمقاييس](../../../ccnp-enterprise/encor/04-eigrp/labs/encor-lab-04-01-eigrp-named-mode-variance-stub/README.md) — المستوى المتوسط.
- [لاب ENARSI 02-01: EIGRP بالوضع المسمى (المقاييس وتوزيع الحمل)](../../../ccnp-enterprise/enarsi/02-advanced-eigrp/labs/enarsi-lab-02-01-eigrp-named-mode/README.md) — المستوى المتقدم.
- لا يوجد بعد بنك أسئلة خاص بهذا الموضوع؛ استخدم [محاكي الامتحانات](../../../exam/index.html).
- [وحدة ENARSI 02: EIGRP المتقدم](../../../ccnp-enterprise/enarsi/02-advanced-eigrp/README.md) (قسم Metrics) و[وحدة ENCOR 04: EIGRP](../../../ccnp-enterprise/encor/04-eigrp/README.md).
- أقسام مرتبطة: [1.9.c اختيار المسار](#topic-1.9.c) و[1.9.e توزيع الحمل](#topic-1.9.e) و[1.4 المقياس الأولي عند إعادة التوزيع](#topic-1.4).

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
| قناع الشبكة | لا يُفحص على Point-to-point ولا على الرابط الافتراضي (Virtual link)؛ يُفحص على Broadcast وNBMA |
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
i 10.255.0.1 [2] via 10.1.23.2, GigabitEthernet0/0, ASBR, Area 0, SPF 6
```

الآن تحويل المنطقة 2 إلى Totally stubby لأنها فرع لا يحتاج تفاصيل:

```text
R3(config-router)#  area 2 stub no-summary      ! على ABR
R4(config-router)#  area 2 stub                 ! على الداخلي
R4# show ip route ospf | begin Gateway
Gateway of last resort is 10.2.34.3 to network 0.0.0.0
O*IA  0.0.0.0/0 [110/2] via 10.2.34.3, 00:00:12, GigabitEthernet0/0
```

لاحظ أن جعل المنطقة 2 Stub لا يؤثر في الرابط الافتراضي لأنها ليست المنطقة الانتقالية، أما المنطقة 1 (الانتقالية) فـ**لا يجوز** جعلها Stub أو NSSA ما دام الرابط الافتراضي يمر عبرها. ولاحظ في `show ip ospf border-routers` أن R1 يظهر بالرمز `i` (داخل المنطقة 0) لأن R3 صار عضواً في المنطقة 0 عبر الرابط الافتراضي.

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

**2) حساب التكلفة:** تكلفة الواجهة = **عرض النطاق المرجعي (Reference bandwidth) ÷ عرض نطاق الواجهة**، بحد أدنى 1، ويُحذف الكسر (تقريب إلى الأدنى، فواجهة 1544 Kbps بالمرجع 100 Mbps تكلفتها 64). المرجع الافتراضي في IOS هو **100 Mbps**، ولذلك كل واجهة بسرعة 100 Mbps أو أكثر تكلفتها 1، فلا يميز OSPF بين 1G و10G. الحل `auto-cost reference-bandwidth <Mbps>` داخل `router ospf`، ويجب ضبطه **بالقيمة نفسها على كل الراوترات** وإلا صارت التكاليف غير متسقة. ويمكن تجاوز الحساب كلياً بـ `ip ospf cost <n>` على الواجهة، أو التأثير فيه بتغيير `bandwidth` (وهذا يؤثر في بروتوكولات أخرى وQoS، فالأفضل `ip ospf cost`). تكلفة المسار = **مجموع تكاليف الواجهات الخارجة** من الراوتر نحو الهدف، بما فيها واجهة الشبكة الهدف، أي أن التكلفة تُحسب في اتجاه الخروج فقط.

**3) المسارات الخارجية:**

- **E2 (الافتراضي):** تبقى التكلفة كما حددها ASBR (القيمة الأولية Seed metric الافتراضية 20 لمعظم المصادر، و1 للمسارات القادمة من BGP)، ولا تُضاف إليها التكلفة الداخلية. عند تعادل مسارين E2 يكسر التعادل **التكلفة إلى ASBR (Forward metric)**.
- **E1:** التكلفة = القيمة الأولية + التكلفة الداخلية إلى ASBR، فيعكس المسار الحقيقي. يُستخدم عندما يوجد أكثر من ASBR يعلن البادئة نفسها وتريد أن يخرج كل راوتر من الأقرب.
- يُحدد النوع عند إعادة التوزيع: `redistribute static metric-type 1`.
- **عنوان التحويل (Forwarding address):** إذا كان غير صفري في LSA 5 يجب أن يكون معروفاً بمسار OSPF داخلي أو بين المناطق، وإلا لا يُثبَّت المسار الخارجي.

**4) القواعد بين المناطق:** ABR لا يستخدم Summary LSA الواردة من منطقة غير العمود الفقري لحساب مسارات بين المناطق، أي أن الحركة بين المناطق تمر دائماً عبر المنطقة 0. لذلك قد تمر الحركة بطريق أطول رغم وجود رابط مباشر في منطقة غير صفرية، وهذا سلوك مقصود لمنع الحلقات.

**5) موازنة الحمل:** يثبت OSPF حتى **4 مسارات** متساوية التكلفة افتراضياً (ECMP)، ويمكن رفعها بـ `maximum-paths <n>` (الحد الأقصى يعتمد على المنصة). ولا يدعم OSPF موازنة الحمل غير المتساوية.

**6) المسافة الإدارية:** القيمة الافتراضية **110** لكل أنواع OSPF، ويمكن تمييزها بـ `distance ospf intra-area <n> inter-area <n> external <n>`. تغيير AD لا يغير اختيار المسار داخل OSPF، بل يؤثر فقط في المقارنة مع بروتوكولات أخرى (مثلاً EIGRP بـ 90 يتقدم على OSPF).

**7) أدوات أخرى تؤثر على التفضيل:** التلخيص على ABR (`area <id> range`) وعلى ASBR (`summary-address`) يخفي البادئات التفصيلية خلف الملخص، فإن وصلت بادئة أكثر تحديداً من طريق آخر فهي التي تُستخدم وفق قاعدة **أطول تطابق (Longest match)** في جدول التوجيه قبل أي مقارنة تكلفة أو نوع؛ وفلترة النوع 3 (`area <id> filter-list prefix`) أو `distribute-list in` (يمنع التثبيت في الجدول لا انتشار LSA).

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

يندرج هذا الموضوع تحت الهدف 1.11 «استكشاف أعطال BGP الداخلي والخارجي، للبث الأحادي (Unicast) وVRF-Lite» (Troubleshoot BGP (Internal and External, unicast, and VRF-Lite)). BGP الأصلي (RFC 4271) صُمم لنقل بادئات IPv4 فقط. ثم جاءت **امتدادات BGP متعددة البروتوكولات (MP-BGP — RFC 4760)** فأضافت مفهوم **عائلة العناوين** حتى تحمل الجلسة الواحدة أنواعاً مختلفة من المعلومات: IPv4 Unicast، وIPv6 Unicast، وVPNv4 (لـ MPLS L3VPN، الموضوع 2.2)، وIPv4 Multicast وغيرها.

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

- **نسيان `neighbor activate`** داخل العائلة بعد `no bgp default ipv4-unicast`؛ إن لم تُفعَّل للجار أي عائلة فلا تقوم الجلسة أصلاً (تبقى Idle)، وإن فُعّلت له عائلة أخرى فقط فلا يظهر في ملخص العائلة المطلوبة ولا تُتبادل بادئاتها.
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

**المزامنة (Synchronization):** قاعدة قديمة تقول: لا تستخدم بادئة متعلمة من iBGP ولا تعلنها لجار eBGP حتى تتعلمها من IGP أيضاً، لتجنب الثقوب السوداء في AS لا يشغل BGP على كل راوتراته. هي **معطلة افتراضياً** منذ IOS 12.2(8)T، ولم يعد الأمر متاحاً أو مؤثراً في كثير من الإصدارات الحديثة (حسب الإصدار)، والتصميم الحديث يعتمد على شبكة iBGP كاملة أو عاكس مسارات أو MPLS. إن صادفتها مفعلة في إصدار قديم فسترى بادئات iBGP صالحة لكنها غير مثبتة بسبب عدم المزامنة.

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
 *>i 203.0.113.0      10.255.0.2               0    200      0 65020 65100 i
```

حُسم القرار في الخطوة 2 (LOCAL_PREF) قبل الوصول إلى تكلفة IGP. ولاحظ أن R3 لم يعد يرى المسار عبر R1 أصلاً: R1 نفسه صار يفضّل مسار iBGP القادم من R2 (LOCAL_PREF 200 أعلى من 100 لمساره الخارجي)، وBGP لا يعلن إلا أفضل مساره، وقاعدة أفق iBGP تمنعه من إعادة إعلان مسار iBGP، فيسحب مساره عن R3 ويبقى مسار ISP-A احتياطياً في جدول R1 وحده. ولو استخدمت `weight` على R2 فقط لتغير قرار R2 وحده، وبقي R3 يخرج عبر R1. أما للتأثير في الحركة **الداخلة** من الإنترنت فيُستخدم Prepend نحو ISP-A (الموضوع 1.11.e).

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

