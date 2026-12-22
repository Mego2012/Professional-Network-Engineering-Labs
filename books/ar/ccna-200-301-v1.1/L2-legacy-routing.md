## موضوعات من المناهج السابقة: بروتوكولات التوجيه (Legacy topics: routing protocols)

يجمع هذا الجزء الـ Routing Protocols التي كانت ضمن مناهج CCNA السابقة ثم خرجت من أهداف الامتحان الحالي **200-301 v1.1**. فالمنهج الحالي يكتفي في التوجيه الديناميكي بـ **OSPFv2 في Area واحدة**، بينما كان منهج **CCNA Routing and Switching 200-125** (الإصدار 3.0 الذي استمر من 2016 حتى 23 فبراير 2020، وكان يمكن نيل الشهادة نفسها أيضاً بامتحانين: ICND1 100-105 ثم ICND2 200-105) يطلب من المتقدم إعداد RIPv2 وEIGRP لـ IPv4 وIPv6، وOSPF متعدد الـ Areas، وOSPFv3، وربط فرع بمزود خدمة عبر eBGP. **لا شيء في هذا الجزء مطلوب لامتحان 200-301**، فإن كان هدفك الوحيد هو النجاح فيه فاقرأه بعد إنهاء الفصول الستة الأساسية. لكنه يستحق وقتك لثلاثة أسباب: أولاً، أسئلة المقابلات الوظيفية ما زالت تبدأ كثيراً بـ «ما الفرق بين EIGRP وOSPF؟» و«ما الـ Feasible Successor؟»؛ ثانياً، الشبكات الحقيقية ما زالت تشغّل EIGRP في كثير من فروع الشركات، وBGP هو لغة الربط مع كل مزود إنترنت؛ ثالثاً، هذه الموضوعات لم تختفِ بل انتقلت إلى المستوى الأعلى: مقارنة EIGRP وOSPF وأساسيات BGP وOSPF متعدد الـ Areas موجودة في **ENCOR 350-401**، والإعداد العميق واستكشاف الأعطال لـ EIGRP وOSPF وBGP والـ Redistribution موجودة في **ENARSI 300-410**. ما استبدله المنهج الحالي هو التركيز على مفاهيم قرار الـ Forwarding (أطول تطابق، الـ Administrative Distance، الـ Metric) في القسم 3.1 و3.2، ثم OSPFv2 بعمق في القسم 3.4.

<a id="legacy-ripv2"></a>
### L2.1 — إعداد RIPv1 وRIPv2 والتحقق منهما (RIPv1/RIPv2 configuration and verification)

#### الشرح

> **من المنهج السابق:** كان إعداد RIPv2 لـ IPv4 والتحقق منه هدفاً في ICND1 100-105 ومنهج 200-125، وكان RIPv1 جزءاً من مناهج CCNA الأقدم. خرج RIP كلياً من 200-301، وحل محله OSPFv2 بوصفه البروتوكول الديناميكي الوحيد المطلوب إعداده.

**RIP (Routing Information Protocol)** من أقدم الـ Routing Protocols الداخلية، وهو من عائلة **متجه المسافة (Distance vector)**. فكرته بسيطة: كل Router يرسل جدول توجيهه كاملاً إلى جيرانه المباشرين على فترات ثابتة، ويقول لهم «أستطيع الوصول إلى الشبكة X على بعد N Hop». والـ Neighbor يضيف Hop واحداً ويضع المسار في جدوله إن كان أفضل مما لديه. فالـ Router هنا لا يرى خريطة الشبكة، بل يثق بما يرويه الـ Neighbor، ولذلك يُشبَّه بـ «التوجيه بالإشاعة (Routing by rumor)».

**الـ Metric** في RIP هو **عدد الـ Hops (Hop count)** فقط، دون أي اعتبار للـ Bandwidth. الحد الأقصى المقبول 15 Hop، والقيمة **16 تعني «غير قابل للوصول» (Infinity)**. هذا الحد يمنع الـ Loops من الدوران إلى ما لا نهاية، لكنه يجعل RIP غير صالح للشبكات الكبيرة. **الـ AD** لـ RIP هي **120**، أي أنه أقل ثقة من OSPF (110) وEIGRP (90).

**الفرق بين الإصدارين:**

| الخاصية | RIPv1 | RIPv2 |
|---|---|---|
| النوع | Classful: لا يحمل الـ Subnet Mask | Classless: يحمل الـ Mask مع كل مسار، فيدعم VLSM |
| الإرسال | Broadcast عام إلى `255.255.255.255` | Multicast إلى `224.0.0.9` |
| المصادقة | لا يدعمها | نص صريح أو MD5 |
| حقل Next hop وRoute tag | لا | نعم |
| النقل | UDP على الـ Port 520 | UDP على الـ Port 520 |

**الـ Timers الأربعة** وقيمها الافتراضية في Cisco IOS:

- **Update = 30 ثانية:** فاصل إرسال الجدول كاملاً.
- **Invalid = 180 ثانية:** إن لم يُسمع عن مسار طوال هذه المدة يُعلَّم غير صالح ويُعلن بـ Metric 16.
- **Holddown = 180 ثانية:** بعد أن يصبح المسار غير صالح، يرفض الـ Router أي تحديث أسوأ للمسار نفسه طوال هذه المدة كي لا يقبل معلومة قديمة تدور في الشبكة.
- **Flush = 240 ثانية:** بعدها يُحذف المسار من الجدول نهائياً (تُحسب من آخر تحديث صالح، فهي أكبر من Invalid).

**آليات منع الـ Loops (Loop prevention):**

- **الأفق المنقسم (Split horizon):** لا يعلن الـ Router مساراً عبر الـ Interface نفسها التي تعلّمه منها. وهو مفعّل افتراضياً على الـ Ethernet Interfaces.
- **التسميم العكسي (Poison reverse):** صورة أقوى من السابقة (وتطبيق RIP في Cisco IOS يكتفي افتراضياً بالأفق المنقسم): يعيد الـ Router إعلان المسار على الـ Interface التي تعلّمه منها لكن بـ Metric 16، فيقول صراحة «لا تمرّ عبري».
- **تسميم المسار (Route poisoning):** عند سقوط شبكة يعلنها الـ Router فوراً بـ Metric 16 بدل انتظار انتهاء الـ Timers.
- **التحديثات المحفَّزة (Triggered updates):** يرسل التغيير فوراً دون انتظار الثلاثين ثانية.

**الـ Summarization التلقائي (Auto-summary):** عند حدود الشبكات الرئيسية (Classful boundary) يلخص RIP الـ Subnets إلى الشبكة الكاملة من الفئة A أو B أو C. هذا يسبب مشكلة كبيرة مع **الشبكات المتقطعة (Discontiguous networks)**، أي حين تفصل شبكة أخرى بين جزأين من الشبكة الرئيسية نفسها، لذلك يُلغى في RIPv2 بالأمر `no auto-summary` (أما RIPv1 فيلخص عند الحدود دائماً لأنه لا يحمل الـ Mask أصلاً، فلا يغير الأمر شيئاً فيه). والـ Summarization التلقائي في RIPv2 كان مفعلاً افتراضياً في الإصدارات الكلاسيكية من IOS، وقد يختلف الافتراضي في بعض الإصدارات الأحدث، فاكتب `no auto-summary` صراحة دائماً وتحقق من النتيجة في `show ip protocols`.

**الأمر `network`** في RIP يقبل **شبكة رئيسية كاملة (Classful)** ولا يقبل wildcard، فكتابة `network 10.1.12.0` تُحوَّل إلى `network 10.0.0.0` وتفعّل RIP على كل الـ Interfaces التي تبدأ بـ 10. أما **`passive-interface`** فيوقف إرسال التحديثات على الـ Interface لكنه يبقي شبكتها معلنة ويستمر في استقبال التحديثات عليها. والأمر **`default-information originate`** يجعل الـ Router يعلن مساراً افتراضياً `0.0.0.0/0` لجيرانه، ويُستخدم عادة على الـ Router الواقع على حافة الشبكة والمتصل بالإنترنت.

**RIPng** هو النسخة الخاصة بـ IPv6 (RFC 2080): يعمل على UDP عبر الـ Port **521**، ويرسل إلى العنوان المتعدد **`FF02::9`**، ويستخدم العنوان المحلي للـ Link (Link-local) مصدراً وعنواناً تالياً، ويُفعَّل على الـ Interface مباشرة لا بأمر `network`. ويحتفظ بالـ Metric نفسه (عدد الـ Hops بحد أقصى 15).

#### مثال عملي

ثلاثة Routers في سلسلة: R1 (شبكة المستخدمين `192.168.10.0/24` وLink إلى الإنترنت) ثم R2 ثم R3 (شبكة `192.168.30.0/24`). الـ Links `10.1.12.0/30` و`10.1.23.0/30`.

```text
R1(config)# router rip
R1(config-router)# version 2
R1(config-router)# no auto-summary
R1(config-router)# network 10.0.0.0
R1(config-router)# network 192.168.10.0
R1(config-router)# passive-interface GigabitEthernet0/1
R1(config-router)# default-information originate
R1(config-router)# exit
R1(config)# ip route 0.0.0.0 0.0.0.0 203.0.113.1
```

التحقق على R3 (مخرجات تمثيلية):

```text
R3# show ip route rip
R*    0.0.0.0/0 [120/2] via 10.1.23.1, 00:00:08, GigabitEthernet0/0
      10.0.0.0/8 is variably subnetted, 3 subnets, 2 masks
R        10.1.12.0/30 [120/1] via 10.1.23.1, 00:00:08, GigabitEthernet0/0
R     192.168.10.0/24 [120/2] via 10.1.23.1, 00:00:08, GigabitEthernet0/0

R3# show ip protocols
Routing Protocol is "rip"
  Sending updates every 30 seconds, next due in 21 seconds
  Invalid after 180 seconds, hold down 180, flushed after 240
  Redistributing: rip
  Default version control: send version 2, receive version 2
    Interface             Send  Recv  Triggered RIP  Key-chain
    GigabitEthernet0/0    2     2
    GigabitEthernet0/1    2     2
  Automatic network summarization is not in effect
  Maximum path: 4
  Routing for Networks:
    10.0.0.0
    192.168.30.0
  Routing Information Sources:
    Gateway         Distance      Last Update
    10.1.23.1            120      00:00:08
  Distance: (default is 120)
```

قراءة `[120/2]`: الرقم الأول هو الـ Administrative Distance والثاني عدد الـ Hops. والعمود `00:00:08` هو عمر آخر تحديث؛ إن تجاوز 30 ثانية بكثير فهناك تحديثات تضيع. وإعداد RIPng المقابل لـ IPv6:

```text
R1(config)# ipv6 unicast-routing
R1(config)# ipv6 router rip LAB
R1(config-rtr)# exit
R1(config)# interface GigabitEthernet0/0
R1(config-if)# ipv6 rip LAB enable
R1(config-if)# ipv6 rip LAB default-information originate
```

#### الأخطاء الشائعة

- **ترك Auto-summary مفعلاً** مع شبكات متقطعة فتصل Summary Routes متضاربة من اتجاهين.
- **خلط الإصدارات:** أحد الـ Routers يرسل v1 والآخر يستقبل v2 فقط، فتُتجاهل التحديثات.
- **كتابة wildcard أو Mask بعد `network`** كما في OSPF؛ RIP لا يقبلهما.
- **جعل الـ Interface التي تربط بين الـ Routers من نوع Passive** فيتوقف الإعلان للـ Neighbor.
- **الظن أن RIP يختار الطريق الأسرع:** هو يختار الأقل Hops ولو كان عبر Link بطيء.
- **نسيان `ipv6 unicast-routing`** قبل إعداد RIPng.

#### استكشاف الأعطال

1. `show ip protocols`: تحقق من الإصدار المرسل والمستقبل، ومن الشبكات، والـ Interfaces السلبية، وحالة الـ Summarization التلقائي.
2. `show ip route rip`: هل تصل المسارات؟ وكم عمرها؟
3. `debug ip rip` في الـ Lab يُظهر كل تحديث مرسل ومستقبل، ورسائل مثل `ignored v1 packet` عند اختلاف الإصدار.
4. تأكد أن الشبكة ليست على بعد 16 Hop أو أكثر.
5. إن وُجدت مصادقة فقارن سلسلة المفاتيح (Key chain) ورقم المفتاح ونوع المصادقة على الطرفين.

#### نقاط مهمة للامتحان

هذه النقاط للمقابلات ولفهم الأسئلة المقارنة في ENCOR وليست من أهداف 200-301:

- الـ Administrative Distance 120، والـ Metric عدد الـ Hops، والحد 15، و16 تعني غير قابل للوصول.
- الـ Timers: 30 / 180 / 180 / 240.
- RIPv2 يرسل إلى `224.0.0.9` وRIPng إلى `FF02::9`؛ النقل UDP 520 لـ IPv4 وUDP 521 لـ RIPng.
- RIPv1 لا يحمل الـ Mask، وRIPv2 يحمله ويدعم المصادقة.
- `passive-interface` يوقف الإرسال فقط، و`default-information originate` يعلن الـ Default Route.

#### أسئلة مراجعة

1. ما الذي تعنيه القيمة 16 في الـ Metric لدى RIP؟
   <details><summary>الإجابة</summary>أن الشبكة غير قابلة للوصول (Infinity)، فأقصى مسافة صالحة 15 Hop.</details>
2. ما الفرق بين Split horizon وPoison reverse؟
   <details><summary>الإجابة</summary>الأول يمنع إعلان المسار على الـ Interface التي تعلّمه منها، والثاني يعلنه عليها لكن بـ Metric 16 ليصرّح بأنه غير صالح عبره.</details>
3. لماذا يسبب Auto-summary مشكلة مع الشبكات المتقطعة؟
   <details><summary>الإجابة</summary>لأن كل Router حدودي يعلن الشبكة الرئيسية الكاملة نفسها، فيستقبل الـ Router الوسيط الملخص من اتجاهين ولا يعرف أي جزء يقع في أي اتجاه.</details>
4. ما الذي يحدث لمسار لم يصل عنه تحديث لمدة 180 ثانية؟
   <details><summary>الإجابة</summary>يصبح غير صالح (Invalid) ويُعلن بـ Metric 16 ويدخل فترة Holddown، ثم يُحذف عند انقضاء 240 ثانية من آخر تحديث.</details>
5. على أي Port وعنوان متعدد يعمل RIPng؟
   <details><summary>الإجابة</summary>على UDP عبر الـ Port 521، والعنوان `FF02::9`.</details>
6. هل يمنع `passive-interface` استقبال تحديثات RIP على الـ Interface؟
   <details><summary>الإجابة</summary>لا، يمنع الإرسال فقط، وتبقى الـ Interface تستقبل التحديثات وتبقى شبكتها معلنة.</details>

#### اللابات وبنك الأسئلة

- [وحدة CCNA 21: RIP وRIPv2 وRIPng](../../../ccna/21-rip-ripv2-ripng/README.md) للشرح الكامل بالإنجليزية.
- [Lab 21-01: أساسيات RIPv2](../../../ccna/21-rip-ripv2-ripng/labs/ccna-lab-21-01-ripv2-basics/README.md).
- [Lab 21-02: مصادقة RIPv2 والـ Default Route وRIPng](../../../ccna/21-rip-ripv2-ripng/labs/ccna-lab-21-02-ripv2-auth-default-ripng/README.md).
- [Lab 21-03: استكشاف أعطال RIP](../../../ccna/21-rip-ripv2-ripng/labs/ccna-lab-21-03-rip-troubleshooting/README.md).
- القسم المرتبط في المنهج الحالي: [3.2.b الـ Administrative Distance في قرار الـ Forwarding](03-ip-connectivity.md#topic-3.2.b) و[3.1.f الـ Metric](03-ip-connectivity.md#topic-3.1.f).

<a id="legacy-eigrp-ipv4"></a>
### L2.2 — EIGRP لـ IPv4: خوارزمية DUAL والمقياس والإعداد (EIGRP for IPv4)

#### الشرح

> **من المنهج السابق:** كان إعداد EIGRP لـ IPv4 والتحقق منه واستكشاف أعطاله هدفاً في ICND2 200-105 ومنهج 200-125. لم يعد مطلوباً في 200-301؛ ويقابله اليوم في ENCOR 350-401 هدف «مقارنة EIGRP وOSPF»، أما الإعداد المتقدم ففي ENARSI 300-410.

**EIGRP (Enhanced Interior Gateway Routing Protocol)** هو Routing Protocol داخلي طورته Cisco، ثم نشرت وصفه في RFC 7868 بصفة معلوماتية. يُصنَّف **متجه مسافة متقدماً (Advanced distance vector)**: فهو مثل متجه المسافة لا يرى خريطة الشبكة كاملة، لكنه يبني Adjacencies، ويرسل تحديثات جزئية عند التغيير فقط بدل الجدول كاملاً كل ثلاثين ثانية، ويضمن خلو المسارات من الـ Loops بخوارزمية **DUAL (Diffusing Update Algorithm)**.

**النقل:** يعمل مباشرة فوق IP برقم البروتوكول **88**، ويرسل إلى العنوان المتعدد **`224.0.0.10`**. ويستخدم بروتوكولاً خاصاً للنقل الموثوق اسمه **RTP (Reliable Transport Protocol)** يضمن وصول رسائل Update وQuery وReply بالتأكيد (Ack). أنواع الرسائل: **Hello** و**Update** و**Query** و**Reply** و**Ack**. مؤقت Hello الافتراضي **5 ثوانٍ** ومؤقت Hold **15 ثانية** على الـ Links السريعة، و60 و180 ثانية على الـ NBMA Links البطيئة (بسرعة T1 أو أقل).

**الجداول الثلاثة:**

1. **الـ Neighbor table:** كل Neighbor مع عنوانه والـ Interface التي يتصل عبرها ومؤقت Hold وقيم RTP.
2. **جدول الـ Topology (Topology table):** كل المسارات المتعلَّمة من كل الـ Neighbors مع مقاييسها، لا الأفضل فقط.
3. **الـ Routing table:** يدخله أفضل مسار (أو عدة مسارات للتوزيع).

**مصطلحات DUAL** (أهم ما يُسأل عنه في المقابلات):

- **المسافة المعلنة (Reported distance, RD):** الـ Metric لدى الـ Neighbor نفسه إلى الوجهة، كما يعلنه لنا. وتسمى أيضاً Advertised distance.
- **المسافة المُثلى (Feasible distance, FD):** أفضل Metric لدينا نحن إلى الوجهة، أي الـ RD لدى الـ Neighbor مضافاً إليها كلفة الـ Link الموصل إليه.
- **الخلَف (Successor):** الـ Neighbor الذي يعطي أقل FD؛ مساره هو الذي يدخل الـ Routing Table.
- **الخلَف الممكن (Feasible successor, FS):** Neighbor احتياطي جاهز، وهو الذي يحقق **شرط الإمكانية (Feasibility condition)**: أن تكون **الـ RD الخاصة به أقل تماماً من الـ FD الحالية** للخلَف. معنى الشرط أن الـ Neighbor أقرب إلى الوجهة منا، فمستحيل أن يمر طريقه عبرنا، وبالتالي لا Loop. وعند سقوط الخلَف ينتقل الـ Router إلى FS فوراً دون أي حساب أو استعلام.
- إذا سقط الخلَف ولا يوجد FS يدخل المسار حالة **Active** ويرسل الـ Router **Query** لجيرانه وينتظر **Reply**؛ والمسار المستقر حالته **Passive**. وإن تأخرت الردود كثيراً تظهر حالة **SIA (Stuck in active)**.

**الـ Administrative Distance:** **90** للمسارات الداخلية (`D`)، و**170** للخارجية المعاد توزيعها (`D EX`)، و**5** للملخصات المحلية نحو Null0.

**الـ Composite metric:** يعتمد على قيم K، والافتراضي `K1=1, K2=0, K3=1, K4=0, K5=0`، أي أن الحساب يستخدم **الـ Bandwidth والتأخير فقط**. الصيغة الكلاسيكية بعد التبسيط:

`metric = 256 × ( 10^7 / أقل عرض نطاق على الطريق بالكيلوبت + مجموع التأخير بالميكروثانية / 10 )`

مع أخذ الجزء الصحيح لكل قسمة. الـ Bandwidth هو **الأقل** على طول الطريق (عنق الزجاجة)، والتأخير **مجموع** تأخير الـ Interfaces الخارجة على طول الطريق حتى الشبكة الهدف. قيم K يجب أن **تتطابق** بين الـ Neighbors الاثنين وإلا لا تتكون العلاقة. وفي الوضع المسمى (Named mode) يُستخدم افتراضياً **الـ Wide metrics** بـ 64 بت ليميز الـ Links الأسرع من 10 جيجابت، فتظهر أرقام مختلفة عن الصيغة الكلاسيكية.

**شروط الـ Adjacency:** رقم **الـ AS** نفسه، وقيم K نفسها، والـ Subnet نفسه على الـ Link، ومصادقة متطابقة إن وُجدت، وأن تكون الـ Interface غير Passive. أما الـ Timers فلا يُشترط تطابقها (بخلاف OSPF).

**التوزيع على مسارات غير متساوية (Unequal-cost load balancing):** ميزة ينفرد بها EIGRP بين البروتوكولات الداخلية الشائعة. الأمر `variance N` يجعل الـ Router يستخدم أي مسار **هو FS** ومقياسه **أقل من N × FD** للخلَف، ويوزع الحركة بنسبة عكسية للـ Metric.

**الـ Router الطرفي (Stub):** الأمر `eigrp stub` على الـ Branch Router يخبر الـ Neighbors أنه ليس طريق عبور، فلا يرسلون إليه Query، وهذا يقلل مشكلة SIA. الافتراضي `eigrp stub connected summary`.

**الـ Summarization التلقائي:** معطل افتراضياً منذ IOS 15.0(1)M، ويُلخص يدوياً على الـ Interface بأمر `ip summary-address eigrp`.

#### مثال عملي

يصل R1 إلى الشبكة `192.168.50.0/24` على R4 بطريقين: عبر R2 (Links جيجابت كلها) وعبر R3 (الـ Link بين R1 وR3 ضُبط بـ `bandwidth 100000` و`delay 10`، أي 100 ميغابت و100 ميكروثانية). وكل الـ Gigabit Interfaces تأخيرها 10 ميكروثانٍ.

| الطريق | أقل BW (kbps) | مجموع التأخير (µs) | الـ Metric (FD) | الـ RD المعلنة من الـ Neighbor |
|---|---|---|---|---|
| عبر R2 | 1000000 | 10+10+10 = 30 | 3328 | 3072 |
| عبر R3 | 100000 | 100+10+10 = 120 | 28672 | 3072 |

التحقق من الحساب ببايثون:

```python
def eigrp_classic(min_bw_kbps, delays_us):
    return 256 * (10**7 // min_bw_kbps + sum(delays_us) // 10)

fd_r2 = eigrp_classic(1_000_000, [10, 10, 10])   # 256*(10+3)  = 3328
fd_r3 = eigrp_classic(100_000, [100, 10, 10])    # 256*(100+12) = 28672
rd_r3 = eigrp_classic(1_000_000, [10, 10])       # 256*(10+2)  = 3072
print(fd_r2, fd_r3, rd_r3 < fd_r2)               # 3328 28672 True
```

الـ RD لـ R3 (3072) أقل من الـ FD الحالية (3328)، فـ R3 **خلَف ممكن**. ونسبة 28672 إلى 3328 تساوي 8.6 تقريباً، فأقل `variance` يُدخل R3 في التوزيع هو **9** (لأن 8 × 3328 = 26624 وهو أقل من 28672).

الإعداد الكلاسيكي ثم المسمى على R1:

```text
R1(config)# router eigrp 100
R1(config-router)# eigrp router-id 10.0.0.1
R1(config-router)# network 10.1.0.0 0.0.255.255
R1(config-router)# passive-interface default
R1(config-router)# no passive-interface GigabitEthernet0/0
R1(config-router)# no passive-interface GigabitEthernet0/1
R1(config-router)# variance 9

! البديل بالوضع المسمى
R1(config)# router eigrp LAB
R1(config-router)# address-family ipv4 unicast autonomous-system 100
R1(config-router-af)# network 10.1.0.0 0.0.255.255
R1(config-router-af)# topology base
R1(config-router-af-topology)# variance 9
```

مخرجات تمثيلية (للوضع الكلاسيكي):

```text
R1# show ip eigrp neighbors
EIGRP-IPv4 Neighbors for AS(100)
H   Address        Interface   Hold Uptime   SRTT   RTO  Q  Seq
                               (sec)         (ms)       Cnt Num
1   10.1.13.3      Gi0/1         13 00:12:40    3   100  0  17
0   10.1.12.2      Gi0/0         12 00:12:44    2   100  0  23

R1# show ip eigrp topology 192.168.50.0/24
EIGRP-IPv4 Topology Entry for AS(100)/ID(10.0.0.1) for 192.168.50.0/24
  State is Passive, Query origin flag is 1, 1 Successor(s), FD is 3328
  Descriptor Blocks:
  10.1.12.2 (GigabitEthernet0/0), from 10.1.12.2, Send flag is 0x0
      Composite metric is (3328/3072), route is Internal
  10.1.13.3 (GigabitEthernet0/1), from 10.1.13.3, Send flag is 0x0
      Composite metric is (28672/3072), route is Internal

R1# show ip route eigrp | include 192.168.50
D     192.168.50.0/24 [90/3328] via 10.1.12.2, 00:12:40, GigabitEthernet0/0
                      [90/28672] via 10.1.13.3, 00:12:40, GigabitEthernet0/1
```

في `(28672/3072)` الرقم الأول هو الـ FD عبر هذا الـ Neighbor والثاني هو الـ RD الخاصة به.

#### الأخطاء الشائعة

- **رقم AS مختلف** على الـ Neighbors الاثنين، أو قيم K مختلفة، فلا يتكون الـ Adjacency (رسالة `K-value mismatch`).
- **الخلط بين FD وRD** عند تطبيق شرط الإمكانية؛ المقارنة دائماً: الـ RD التي يعلنها الـ Neighbor مقابل الـ FD الخاصة بالخلَف.
- **ظن أن `variance` يستخدم أي مسار:** المسار يجب أن يكون FS أولاً.
- **تغيير `bandwidth` لتعديل السرعة الفعلية:** الأمر يغير الـ Metric فقط ولا يغير سرعة الـ Port.
- **وحدة `delay`** في أمر الـ Interface بعشرات الميكروثانية، بينما يُعرض التأخير بالميكروثانية في `show interfaces`.

#### استكشاف الأعطال

1. `show ip eigrp neighbors`: غياب الـ Neighbor يعني مشكلة AS أو K أو Subnet أو Passive أو ACL تمنع البروتوكول 88.
2. `show ip eigrp interfaces`: هل الـ Interface مشاركة في العملية؟
3. `show ip protocols`: رقم AS، وقيم K، والشبكات، و`variance`، والـ Interfaces السلبية.
4. `show ip eigrp topology all-links` لرؤية كل المسارات حتى غير الممكنة منها.
5. رسائل السجل `%DUAL-5-NBRCHANGE` تذكر سبب سقوط الـ Neighbor، مثل `holding time expired`.

#### نقاط مهمة للامتحان

هذه النقاط للمقابلات ولـ ENCOR وENARSI:

- الـ AD: 90 للداخلي، و170 للخارجي، و5 للملخص. والبروتوكول IP 88 والعنوان `224.0.0.10`.
- شرط الإمكانية: الـ RD لدى الـ Neighbor أقل تماماً من الـ FD الخاصة بالخلَف.
- القيم الافتراضية `K1=1, K3=1` والبقية صفر: الـ Bandwidth الأدنى ومجموع التأخير فقط.
- مؤقت Hello 5 ثوانٍ وHold 15 ثانية على الـ Links السريعة، ولا يُشترط تطابقهما.
- `variance` يتيح التوزيع غير المتساوي بين مسارات FS فقط؛ و`eigrp stub` يمنع إرسال Query إلى الفرع.

#### أسئلة مراجعة

1. يعلن Neighbor أن الـ RD = 4000، والـ FD الحالية لدينا 3500. هل هو خلَف ممكن؟
   <details><summary>الإجابة</summary>لا، لأن 4000 ليست أقل من 3500، فلا يتحقق شرط الإمكانية.</details>
2. احسب الـ Metric الكلاسيكي لطريق أقل عرض نطاق فيه 10000 kbps ومجموع تأخيره 1010 µs.
   <details><summary>الإجابة</summary>256 × (10^7 ÷ 10000 + 1010 ÷ 10) = 256 × (1000 + 101) = 281856.</details>
3. ماذا يحدث عند سقوط الخلَف إذا وُجد FS؟ وإذا لم يوجد؟
   <details><summary>الإجابة</summary>مع FS ينتقل الـ Router إليه فوراً دون حساب. بدونه يصبح المسار Active ويرسل Query إلى الـ Neighbors وينتظر Reply.</details>
4. ما الفرق بين `D` و`D EX` في الـ Routing Table؟
   <details><summary>الإجابة</summary>`D` مسار EIGRP داخلي بـ Administrative Distance 90، و`D EX` مسار خارجي معاد توزيعه بمسافة 170.</details>
5. لماذا يُستخدم `eigrp stub` على الـ Routers في الفروع؟
   <details><summary>الإجابة</summary>ليعلن الفرع أنه ليس طريق عبور، فلا يرسل إليه الـ Neighbors Query، مما يقلل نطاق الاستعلامات وخطر SIA.</details>
6. هل يجب أن يتطابق مؤقت Hello بين جاري EIGRP؟
   <details><summary>الإجابة</summary>لا، يمكن أن يختلف، لكن قيم K ورقم AS يجب أن تتطابق.</details>

#### اللابات وبنك الأسئلة

- [وحدة ENCOR 04: EIGRP](../../../ccnp-enterprise/encor/04-eigrp/README.md).
- [Lab ENCOR 04-01: الوضع المسمى وFeasible successor وvariance وstub](../../../ccnp-enterprise/encor/04-eigrp/labs/encor-lab-04-01-eigrp-named-mode-variance-stub/README.md) — المستوى المتوسط.
- [Lab ENARSI 02-01: EIGRP بالوضع المسمى مع المصادقة والتصفية](../../../ccnp-enterprise/enarsi/02-advanced-eigrp/labs/enarsi-lab-02-01-eigrp-named-mode/README.md).
- القسم المرتبط في المنهج الحالي: [3.1.f الـ Metric](03-ip-connectivity.md#topic-3.1.f) و[3.2.c الـ Metric في قرار الـ Forwarding](03-ip-connectivity.md#topic-3.2.c).

<a id="legacy-eigrp-ipv6"></a>
### L2.3 — EIGRP لـ IPv6 (EIGRP for IPv6)

#### الشرح

> **من المنهج السابق:** كان إعداد EIGRP لـ IPv6 والتحقق منه جزءاً من ICND2 200-105 ومنهج 200-125. خرج من 200-301، وصار التوجيه الديناميكي لـ IPv6 في المنهج الحالي خارج نطاق الإعداد، ويُدرس EIGRP لـ IPv6 اليوم في ENARSI 300-410.

**EIGRP لـ IPv6** (يُكتب أحياناً EIGRPv6) هو البروتوكول نفسه بخوارزمية DUAL والـ Metric المركب ومفاهيم Successor وFeasible successor، لكنه يحمل IPv6 Prefixes. لم يتغير المنطق، بل تغيرت تفاصيل الإعداد والعناوين. الفروق الجوهرية:

| الخاصية | EIGRP لـ IPv4 | EIGRP لـ IPv6 |
|---|---|---|
| العنوان المتعدد | `224.0.0.10` | `FF02::A` |
| مصدر الرسائل والعنوان التالي | عنوان الـ Interface | العنوان المحلي للـ Link (Link-local) |
| تفعيل الـ Interfaces (كلاسيكي) | أمر `network` | أمر على الـ Interface `ipv6 eigrp <AS>` |
| معرّف الـ Router | يُختار تلقائياً من عناوين IPv4 | 32 بت أيضاً؛ يجب ضبطه يدوياً إن لم يوجد أي عنوان IPv4 |
| شرط الـ Subnet للـ Adjacency | نعم | لا، الـ Adjacency يتم عبر Link-local |
| الـ Administrative Distance | 90 / 170 | 90 / 170 |

**معرّف الـ Router (Router ID)** في EIGRP لـ IPv6 ما زال رقماً بطول 32 بت يُكتب بصيغة IPv4. فإن كان الـ Router في شبكة IPv6 خالصة دون أي عنوان IPv4 فعال، فلن تبدأ العملية حتى تضبطه بأمر `eigrp router-id`. وفي الوضع الكلاسيكي على الإصدارات الأقدم من IOS كانت العملية تُنشأ **في حالة إيقاف (shutdown)**، فيلزم أمر `no shutdown` داخلها؛ وهذا من أشهر أسباب «لا شيء يعمل» في الـ Labs القديمة.

**الوضعان:**

- **الكلاسيكي:** `ipv6 router eigrp <AS>` ثم على كل Interface `ipv6 eigrp <AS>`. لا يوجد أمر `network`.
- **المسمى (Named mode):** `router eigrp <NAME>` ثم `address-family ipv6 unicast autonomous-system <AS>`. في هذا الوضع **تُفعَّل كل الـ IPv6 Interfaces تلقائياً** فور إنشاء عائلة العناوين، ويُستبعد ما لا تريده بـ `af-interface <if>` ثم `shutdown` أو يُجعل سلبياً بـ `passive-interface`. والميزة الكبرى للوضع المسمى أن IPv4 وIPv6 يعيشان تحت عملية واحدة بإعداد منظم في مكان واحد.

ويبقى شرط تطابق رقم AS وقيم K كما هو. ويلزم قبل كل شيء تفعيل `ipv6 unicast-routing` وإلا فلن يوجه الـ Router أي IPv6 Packets أصلاً.

**ما الذي بقي كما هو وما الذي تغير في التفاصيل؟**

- **النقل:** رسائل EIGRP لـ IPv6 تُحمل مباشرة في IPv6 بقيمة **Next Header 88** (الرقم نفسه في IPv4)، والرسائل الخمس (Hello وUpdate وQuery وReply وAck) ونقل RTP الموثوق كما هي. فأي ACL لـ IPv6 على الـ Interface يجب أن تسمح بـ Next Header 88 من عناوين `FE80::/10` إلى `FF02::A`.
- **الـ Timers:** مؤقت Hello 5 ثوانٍ وHold 15 ثانية على الـ Links السريعة، وتُعدَّل في الوضع الكلاسيكي على الـ Interface بـ `ipv6 hello-interval eigrp <AS> <sec>` و`ipv6 hold-time eigrp <AS> <sec>`، ولا يُشترط تطابقها بين الـ Neighbors الاثنين.
- **الـ Metric:** الصيغة الكلاسيكية نفسها (الـ Bandwidth الأدنى ومجموع التأخير)، وفي الوضع المسمى يُستخدم الـ Wide Metric افتراضياً. و`variance` و`maximum-paths` يعملان كما في IPv4.
- **الـ Summarization:** لا يوجد في IPv6 مفهوم «الفئات»، فلا يوجد تلخيص تلقائي أصلاً. والـ Summarization اليدوي في الوضع الكلاسيكي على الـ Interface: `ipv6 summary-address eigrp <AS> 2001:db8:50::/48`، وفي الوضع المسمى تحت `af-interface` بأمر `summary-address`.
- **الـ Router الطرفي:** الأمر `eigrp stub` متاح في العمليتين ويؤدي الدور نفسه في تقليل نطاق Query.
- **المصادقة:** في الوضع الكلاسيكي MD5 فقط على الـ Interface (`ipv6 authentication mode eigrp <AS> md5` مع `ipv6 authentication key-chain eigrp <AS> <name>`)، وفي الوضع المسمى MD5 أو HMAC-SHA-256 تحت `af-interface`.
- **أوامر التحقق في الوضع المسمى:** إلى جانب `show ipv6 eigrp ...` توجد صيغة موحدة للعائلتين مثل `show eigrp address-family ipv6 neighbors` و`show eigrp address-family ipv6 topology`.

لماذا Link-local؟ لأن كل IPv6 Interface تملك عنواناً محلياً للـ Link تلقائياً، فيستطيع الـ Neighbors الاثنان التخاطب حتى لو كانت عناوينهما العامة (Global unicast) في Subnets مختلفة. ولهذا يظهر العنوان التالي في الـ Routing Table بصيغة `FE80::...`، ومن المفيد ضبط Link-local يدوياً بقيم سهلة مثل `FE80::1` و`FE80::2` لتسهيل قراءة المخرجات.

#### مثال عملي

يتصل R1 وR2 عبر `2001:db8:12::/64`، ولدى R2 شبكة `2001:db8:50::/64`. الـ Router R1 لا يملك أي عنوان IPv4.

الوضع الكلاسيكي على R1:

```text
R1(config)# ipv6 unicast-routing
R1(config)# interface GigabitEthernet0/0
R1(config-if)# ipv6 address 2001:db8:12::1/64
R1(config-if)# ipv6 address fe80::1 link-local
R1(config-if)# ipv6 eigrp 100
R1(config-if)# exit
R1(config)# ipv6 router eigrp 100
R1(config-rtr)# eigrp router-id 10.0.0.1
R1(config-rtr)# no shutdown
```

الوضع المسمى على R2:

```text
R2(config)# ipv6 unicast-routing
R2(config)# router eigrp LAB
R2(config-router)# address-family ipv6 unicast autonomous-system 100
R2(config-router-af)# eigrp router-id 10.0.0.2
R2(config-router-af)# af-interface GigabitEthernet0/2
R2(config-router-af-interface)# passive-interface
R2(config-router-af-interface)# exit-af-interface
```

الوضعان متوافقان على الـ Link لأن ما يُرسل هو رسائل EIGRP نفسها برقم AS نفسه. التحقق على R1 (مخرجات تمثيلية):

```text
R1# show ipv6 eigrp neighbors
EIGRP-IPv6 Neighbors for AS(100)
H   Address                 Interface   Hold Uptime   SRTT   RTO  Q  Seq
                                        (sec)         (ms)       Cnt Num
0   Link-local address:     Gi0/0         13 00:04:11    2   100  0  8
    FE80::2

R1# show ipv6 route eigrp
D   2001:DB8:50::/64 [90/3072]
     via FE80::2, GigabitEthernet0/0
```

الـ Metric 3072 هنا يتفق مع الصيغة الكلاسيكية: عرض نطاق جيجابت (10) ومجموع تأخير اثنتين من الـ Gigabit Interfaces يساوي 20 µs (أي 2)، فيكون 256 × 12 = 3072، وهو الرقم نفسه في مثال L2.2.

أوامر تحقق أخرى: `show ipv6 eigrp topology` و`show ipv6 eigrp interfaces` و`show ipv6 protocols`. ولو أضفنا تلخيصاً على R2 للشبكات `2001:db8:50::/64` حتى `2001:db8:53::/64` بالـ Prefix `2001:db8:50::/62` لظهر على R1 مسار واحد بدلاً من أربعة، ولظهر على R2 مسار الملخص نحو `Null0` بـ Administrative Distance 5 لمنع الـ Loops، تماماً كما في IPv4.

#### الأخطاء الشائعة

- **نسيان `ipv6 unicast-routing`.**
- **عدم ضبط Router ID** على Router بلا IPv4، فتبقى العملية متوقفة.
- **نسيان `no shutdown`** داخل العملية الكلاسيكية في الإصدارات التي تنشئها متوقفة.
- **البحث عن أمر `network`** في الوضع الكلاسيكي لـ IPv6؛ التفعيل على الـ Interface.
- **وجود ACL لـ IPv6 على الـ Interface** لا تسمح بـ Next Header 88 أو بالعنوان `FF02::A`، فلا تصل رسائل Hello.
- **الدهشة من تفعيل كل الـ Interfaces** في الوضع المسمى، ونسيان جعل الـ Interfaces المتجهة إلى المستخدمين سلبية.

#### استكشاف الأعطال

1. `show ipv6 protocols`: هل العملية تعمل؟ وما الـ Interfaces المشاركة؟
2. `show ipv6 eigrp interfaces`: الـ Interface غير موجودة تعني أن `ipv6 eigrp` لم يُضبط عليها أو أنها مستبعدة في الوضع المسمى.
3. `show ipv6 eigrp neighbors`: إن غاب الـ Neighbor فقارن رقم AS وقيم K، وتحقق من ACL لـ IPv6 تمنع `FF02::A`.
4. `show ipv6 interface brief`: هل للـ Interface عنوان Link-local وحالتها up/up؟
5. `debug eigrp packets hello` في الـ Lab لرؤية رسائل Hello المرسلة والمستقبلة.

#### نقاط مهمة للامتحان

للمقابلات ولـ ENARSI:

- العنوان المتعدد `FF02::A` والمصدر والعنوان التالي من نوع Link-local.
- الـ Router ID بطول 32 بت ويجب ضبطه إن لم يوجد عنوان IPv4.
- الكلاسيكي يُفعَّل على الـ Interface بـ `ipv6 eigrp <AS>`، والمسمى يفعّل كل الـ IPv6 Interfaces تلقائياً.
- الـ Administrative Distance والـ Metric وقواعد DUAL هي نفسها في IPv4.
- لا يوجد تلخيص تلقائي في IPv6، والـ Summarization اليدوي بـ `ipv6 summary-address eigrp`، والنقل Next Header 88.

#### أسئلة مراجعة

1. لماذا يظهر العنوان التالي في مسارات EIGRP لـ IPv6 بصيغة `FE80::`؟
   <details><summary>الإجابة</summary>لأن الـ Neighbors يتخاطبون بعناوين Link-local، فيصبح عنوان الـ Neighbor المحلي للـ Link هو العنوان التالي.</details>
2. لدينا Router يعمل بـ IPv6 فقط ضُبط عليه `ipv6 router eigrp 100` ولم يتكون أي Adjacency. ما أول ما تتحقق منه؟
   <details><summary>الإجابة</summary>وجود Router ID (يدوياً بـ `eigrp router-id`) وأن العملية ليست في حالة shutdown، ثم وجود `ipv6 eigrp 100` على الـ Interfaces.</details>
3. كيف تمنع Interface ما من المشاركة في الوضع المسمى لـ IPv6؟
   <details><summary>الإجابة</summary>تحت `af-interface <if>` بأمر `shutdown` لاستبعادها كلياً، أو `passive-interface` لإعلان شبكتها دون Adjacency.</details>
4. هل يجب أن يكون الـ Neighbors الاثنان في الـ Subnet العام نفسه؟
   <details><summary>الإجابة</summary>لا، لأن الـ Adjacency يقوم عبر Link-local، وإن كان من الممارسات الجيدة توحيد الشبكة على الـ Link.</details>
5. ما الـ Administrative Distance لمسار EIGRP داخلي في IPv6؟
   <details><summary>الإجابة</summary>90، مثل IPv4، و170 للخارجي.</details>
6. لماذا لا يوجد أمر `no auto-summary` في EIGRP لـ IPv6؟
   <details><summary>الإجابة</summary>لأن IPv6 لا يعرف فئات العناوين (Classful)، فلا توجد حدود رئيسية يُلخص عندها تلقائياً؛ والـ Summarization يدوي فقط.</details>

#### اللابات وبنك الأسئلة

- [وحدة ENARSI 02: EIGRP المتقدم](../../../ccnp-enterprise/enarsi/02-advanced-eigrp/README.md).
- [Lab ENARSI 02-01: EIGRP بالوضع المسمى](../../../ccnp-enterprise/enarsi/02-advanced-eigrp/labs/enarsi-lab-02-01-eigrp-named-mode/README.md).
- [Lab ENCOR 04-01: الوضع المسمى وvariance وstub](../../../ccnp-enterprise/encor/04-eigrp/labs/encor-lab-04-01-eigrp-named-mode-variance-stub/README.md).
- القسم المرتبط في المنهج الحالي: [3.3.b مسار الشبكة الثابت في IPv4 وIPv6](03-ip-connectivity.md#topic-3.3.b).

<a id="legacy-ospf-multiarea"></a>
### L2.4 — OSPFv2 متعدد المناطق (Multi-area OSPFv2)

#### الشرح

> **من المنهج السابق:** كان إعداد OSPFv2 متعدد الـ Areas لـ IPv4 والتحقق منه هدفاً في ICND2 200-105 ومنهج 200-125. المنهج الحالي 200-301 يقتصر على **Area واحدة** (القسم 3.4)، وانتقل إعداد البيئات متعددة الـ Areas البسيطة ومقارنة أنواع الـ Areas إلى ENCOR 350-401، والتعمق واستكشاف الأعطال إلى ENARSI 300-410.

في OSPF يملك كل Router داخل الـ Area نسخة كاملة من قاعدة بيانات حالة الـ Links (LSDB) ويشغّل خوارزمية SPF عليها. هذا ممتاز في الشبكات الصغيرة، لكن عندما يكبر عدد الـ Routers والـ Links تكبر القاعدة، ويزداد استهلاك الذاكرة والمعالج، وأي Link يتأرجح في طرف الشبكة يجبر كل الـ Routers على إعادة الحساب. الحل هو **التقسيم إلى Areas**: كل Area تحتفظ بتفاصيلها لنفسها، وتصل إلى الـ Areas الأخرى ملخصات فقط.

**القواعد الأساسية للتصميم:**

- **الـ Area 0 (Backbone)** هي الـ Backbone Area، و**كل Area أخرى يجب أن تتصل بها مباشرة**. والحركة بين منطقتين غير صفريتين تمر دائماً عبر الـ Area 0.
- **الـ Internal router:** تقع كل الـ Interfaces لديه في Area واحدة.
- **الـ Router الحدودي للـ Area (ABR — Area Border Router):** له Interfaces في الـ Area 0 وArea أخرى على الأقل، ويحمل قاعدة بيانات لكل Area، ويلخص بينها.
- **الـ Router الحدودي للـ Autonomous System (ASBR — Autonomous System Boundary Router):** يعيد توزيع مسارات من خارج OSPF، مثل Static Route أو بروتوكول آخر.
- **الـ Router في الـ Backbone Area (Backbone router):** له Interface واحدة على الأقل في الـ Area 0.

**أنواع إعلانات حالة الـ Links (LSA types):**

| النوع | الاسم | من ينشئه | مداه | رمزه في الجدول |
|---|---|---|---|---|
| 1 | Router LSA | كل Router | داخل الـ Area | `O` |
| 2 | Network LSA | الـ DR على شبكة Broadcast | داخل الـ Area | `O` |
| 3 | Summary LSA | الـ ABR | إلى الـ Areas الأخرى | `O IA` |
| 4 | ASBR Summary LSA | الـ ABR | يخبر الـ Areas الأخرى بمكان الـ ASBR | — |
| 5 | AS External LSA | الـ ASBR | كل الـ Areas العادية | `O E1` / `O E2` |
| 7 | NSSA External LSA | ASBR داخل NSSA | داخل NSSA فقط، ويحوّله الـ ABR إلى نوع 5 | `O N1` / `O N2` |

لاحظ أن الـ LSA من النوع 3 لا يصف الـ Topology داخل الـ Area الأخرى، بل يقول فقط «الشبكة X يمكن الوصول إليها عبري بكلفة Y»، فيتصرف OSPF بين الـ Areas تصرفاً قريباً من متجه المسافة. ولذلك تُعرف المسارات بين الـ Areas بـ `O IA` (Inter-area).

**المسارات الخارجية:** النوع **E2** (الافتراضي) يحمل كلفة ثابتة يحددها الـ ASBR، افتراضياً **20**، ولا تزيد مهما ابتعدت عن الـ ASBR. أما **E1** فيضيف الكلفة الداخلية حتى الـ ASBR، فيُفضَّل عندما يوجد أكثر من مخرج.

**أنواع الـ Areas الخاصة** (هدفها تصغير قاعدة البيانات في الأطراف):

| النوع | يمنع | ما يدخل بدلاً منه | الأمر |
|---|---|---|---|
| Stub | النوع 5 (ومعه 4) | Default Route من النوع 3 | `area 1 stub` على كل الـ Routers في الـ Area |
| Totally stubby (خاص بـ Cisco) | الأنواع 3 و4 و5 | Default Route واحد فقط | `area 1 stub no-summary` على الـ ABR |
| NSSA | النوع 5، لكنه يسمح بـ ASBR محلي ينشئ النوع 7 | يحوّل الـ ABR النوع 7 إلى 5 | `area 1 nssa` |
| Totally NSSA | الأنواع 3 و4 و5 | Default Route + النوع 7 المحلي | `area 1 nssa no-summary` على الـ ABR |

علم الـ Area (Stub flag) يُحمل في رسائل Hello، فإن لم تتفق كل الـ Routers في الـ Area على نوعها لا يتكون الـ Adjacency. والـ Area 0 لا يمكن أن تكون Stub.

**الـ Summarization بين الـ Areas:** يتم في نقطتين فقط: على الـ **ABR** بأمر `area <id> range` لتلخيص مسارات الـ Area قبل إعلانها للـ Areas الأخرى، وعلى الـ **ASBR** بأمر `summary-address` للـ Summarization الخارجي. ولا يمكن إجراء الـ Summarization على Router داخلي لأن كل الـ Routers في الـ Area يجب أن تملك قاعدة البيانات نفسها.

**الـ Virtual link:** حل مؤقت لـ Area لا تتصل بالـ Area 0 مباشرة، أو لـ Area 0 مقسومة. يُبنى Tunnel منطقي عبر **Transit area** بين ABR بعيد وABR متصل بالـ Backbone Area، بأمر `area <transit> virtual-link <router-id>` على الطرفين. والـ Transit area لا يمكن أن تكون Stub أو NSSA، والـ Link يُعتبر جزءاً من الـ Area 0. والتصميم الصحيح يتجنبه، فهو علاج لا تصميم.

#### مثال عملي

R1 هو Router داخلي في الـ Area 1 لديه أربع شبكات `10.1.0.0/24` حتى `10.1.3.0/24` (كلفة كل Interface 1)، وR2 هو الـ ABR بين الـ Area 1 والـ Area 0، أما R3 ففي الـ Area 0 وهو ASBR يعيد توزيع Static Route نحو `198.51.100.0/24`. كل الـ Links جيجابت؛ ومع الـ Reference Bandwidth الافتراضي 100 ميغابت تكون كلفة كل Interface 1 (القسمة تعطي 0.1 فتُرفع إلى الحد الأدنى 1).

```text
R2(config)# router ospf 1
R2(config-router)# router-id 10.0.0.2
R2(config-router)# network 10.1.12.0 0.0.0.3 area 1
R2(config-router)# network 10.0.23.0 0.0.0.3 area 0
R2(config-router)# area 1 range 10.1.0.0 255.255.252.0

R3(config)# ip route 198.51.100.0 255.255.255.0 203.0.113.1
R3(config)# router ospf 1
R3(config-router)# redistribute static subnets
```

الـ Routing Table في R3 قبل الـ Summarization ثم بعده (مخرجات تمثيلية):

```text
R3# show ip route ospf          ! قبل area range
O IA     10.1.0.0/24 [110/3] via 10.0.23.2, 00:03:10, GigabitEthernet0/0
O IA     10.1.1.0/24 [110/3] via 10.0.23.2, 00:03:10, GigabitEthernet0/0
O IA     10.1.2.0/24 [110/3] via 10.0.23.2, 00:03:10, GigabitEthernet0/0
O IA     10.1.3.0/24 [110/3] via 10.0.23.2, 00:03:10, GigabitEthernet0/0

R3# show ip route ospf          ! بعد area range
O IA     10.1.0.0/22 [110/3] via 10.0.23.2, 00:00:21, GigabitEthernet0/0

R1# show ip route ospf | include E2
O E2     198.51.100.0/24 [110/20] via 10.1.12.2, 00:02:05, GigabitEthernet0/0
```

حساب الكلفة 3: من R3 إلى R2 (1)، ثم من R2 إلى R1 (1)، ثم الـ Interface المتصلة بالشبكة على R1 (1). أما المسار الخارجي على R1 فكلفته 20 رغم أنه على بعد اثنين من الـ Hops من R3، لأنه من النوع E2. وعلى الـ ABR يُضاف تلقائياً مسار إلى `Null0` للملخص لمنع الـ Loops. وعرض قاعدة البيانات:

```text
R1# show ip ospf database
            OSPF Router with ID (10.0.0.1) (Process ID 1)
                Router Link States (Area 1)
Link ID         ADV Router      Age    Seq#       Checksum Link count
10.0.0.1        10.0.0.1        412    0x80000006 0x00A1B2 5
10.0.0.2        10.0.0.2        398    0x80000004 0x003C4D 1
                Net Link States (Area 1)
Link ID         ADV Router      Age    Seq#       Checksum
10.1.12.2       10.0.0.2        398    0x80000002 0x0091AC
                Summary Net Link States (Area 1)
Link ID         ADV Router      Age    Seq#       Checksum
10.0.23.0       10.0.0.2        398    0x80000002 0x00E5F6
                Summary ASB Link States (Area 1)
Link ID         ADV Router      Age    Seq#       Checksum
10.0.0.3        10.0.0.2        120    0x80000001 0x007A8B
                Type-5 AS External Link States
Link ID         ADV Router      Age    Seq#       Checksum Tag
198.51.100.0    10.0.0.3        125    0x80000001 0x00C3D4 0
```

لو جُعلت الـ Area 1 من نوع Totally stubby (`area 1 stub` على R1، و`area 1 stub no-summary` على R2) لاختفت من قاعدة R1 الـ Type-5 LSAs وكل الـ Type-3 وType-4 LSAs الخاصة بالشبكات المحددة، ولا يبقى في قسم Summary إلا Type-3 LSA واحد يحمل الـ Default Route، فيظهر في الـ Routing Table مسار واحد `O*IA 0.0.0.0/0`.

#### الأخطاء الشائعة

- **وجود Area غير متصلة بالـ Area 0**، فلا تصل مساراتها إلى بقية الشبكة.
- **اختلاف نوع الـ Area** بين اثنين من الـ Routers (أحدهما `stub` والآخر لا)، فلا يتكون الـ Adjacency.
- **محاولة `area range` على Router داخلي** أو بمعرّف Area خاطئ؛ يجب أن يكون على الـ ABR وبرقم الـ Area التي تقع فيها الشبكات.
- **نسيان `subnets`** في `redistribute` على الإصدارات الكلاسيكية من IOS، فتُعاد الشبكات الرئيسية فقط.
- **الظن أن E2 يعكس المسافة الحقيقية** إلى الوجهة.

#### استكشاف الأعطال

1. `show ip ospf`: هل يرى الـ Router نفسه ABR أو ASBR؟ وكم Area لديه، وما نوع كل منها؟
2. `show ip ospf interface brief`: هل كل Interface في الـ Area المقصودة؟
3. `show ip ospf neighbor`: الـ Adjacency المفقود بين منطقتين مختلفتين على الـ Link نفسه دليل على خطأ في رقم الـ Area.
4. `show ip ospf database summary` و`database external` لتتبع النوعين 3 و5.
5. `show ip ospf border-routers` لرؤية الـ ABR والـ ASBR المعروفين.

#### نقاط مهمة للامتحان

لـ ENCOR وENARSI وللمقابلات:

- كل Area يجب أن تتصل بالـ Area 0، والـ Summarization على الـ ABR والـ ASBR فقط.
- أنواع LSA: النوع 1 Router، والنوع 2 Network، والنوع 3 Summary، والنوع 4 ASBR Summary، والنوع 5 External، والنوع 7 NSSA External.
- الـ Stub يمنع النوع 5، والـ Totally stubby يمنع 3 و4 و5، والـ NSSA يسمح بالنوع 7 الذي يتحول إلى 5 عند الـ ABR.
- النوع E2 هو الافتراضي بكلفة 20 ثابتة، وE1 يضيف الكلفة الداخلية.
- الـ Virtual link يعبر Area عادية فقط، ولا يعبر Stub أو NSSA.

#### أسئلة مراجعة

1. أي نوع LSA يحمل المسارات بين الـ Areas؟ ومن ينشئه؟
   <details><summary>الإجابة</summary>النوع 3 (Summary LSA)، وينشئه الـ ABR.</details>
2. ما الفرق بين Stub وTotally stubby؟
   <details><summary>الإجابة</summary>الأول يمنع الإعلانات الخارجية (5 و4) ويقبل النوع 3 مع Default Route، والثاني يمنع 3 و4 و5 ولا يدخله إلا Default Route واحد.</details>
3. لديك Area فرعية تحتاج إلى ASBR محلي لكنك تريد منع النوع 5. ما النوع المناسب؟
   <details><summary>الإجابة</summary>NSSA، فيعلن الـ ASBR المحلي مساراته بالنوع 7 ويحولها الـ ABR إلى النوع 5 للـ Areas الأخرى.</details>
4. لماذا تبقى كلفة مسار O E2 ثابتة على كل الـ Routers؟
   <details><summary>الإجابة</summary>لأن E2 لا يضيف الكلفة الداخلية حتى الـ ASBR، فتبقى قيمة الـ ASBR (افتراضياً 20) كما هي.</details>
5. ما الأمر الذي يلخص الشبكات `10.1.0.0/24` حتى `10.1.3.0/24` من الـ Area 1 على الـ ABR؟
   <details><summary>الإجابة</summary>`area 1 range 10.1.0.0 255.255.252.0`.</details>
6. متى تحتاج إلى Virtual link؟
   <details><summary>الإجابة</summary>عندما توجد Area غير متصلة مباشرة بالـ Area 0، أو عندما تنقسم الـ Area 0، فيُبنى Link منطقي عبر Transit area عادية.</details>

#### اللابات وبنك الأسئلة

- [وحدة ENCOR 03: OSPF المتقدم](../../../ccnp-enterprise/encor/03-ospf-advanced/README.md).
- [Lab ENCOR 03-01: OSPF متعدد الـ Areas مع Totally stubby وNSSA](../../../ccnp-enterprise/encor/03-ospf-advanced/labs/encor-lab-03-01-multi-area-ospf-stub-nssa/README.md).
- [Lab ENARSI 01-01: استكشاف أعطال OSPF متعدد الـ Areas](../../../ccnp-enterprise/enarsi/01-advanced-ospf/labs/enarsi-lab-01-01-ospf-troubleshooting/README.md).
- [وحدة CCNA 10: OSPF](../../../ccna/10-ospf/README.md).
- القسم المرتبط في المنهج الحالي: [3.4.a الـ Adjacencies في OSPFv2](03-ip-connectivity.md#topic-3.4.a) و[3.4.d معرّف الـ Router](03-ip-connectivity.md#topic-3.4.d).

<a id="legacy-ospfv3"></a>
### L2.5 — OSPFv3 لـ IPv6 (OSPFv3 for IPv6)

#### الشرح

> **من المنهج السابق:** كان إعداد OSPFv3 لـ IPv6 (Area واحدة ومتعدد الـ Areas) والتحقق منه ضمن ICND2 200-105 ومنهج 200-125. لا يطلب 200-301 إعداد أي بروتوكول ديناميكي لـ IPv6، ويُدرس OSPFv3 اليوم في ENCOR 350-401 (بيئات OSPFv2/v3 بسيطة) وفي ENARSI 300-410 (التعمق واستكشاف الأعطال).

**OSPFv3** (RFC 5340) هو إعادة كتابة لـ OSPF ليعمل مع IPv6. المفاهيم نفسها لم تتغير: حالة الـ Links، والـ Areas، وDR/BDR، وخوارزمية SPF، والكلفة المبنية على الـ Reference Bandwidth، والـ Administrative Distance 110، وأنواع الرسائل الخمسة. التغيير الأهم أن **العناوين فُصلت عن الـ Topology**: في OSPFv2 يحمل الـ LSA من النوع 1 و2 عناوين الشبكات، أما في OSPFv3 فهذان النوعان يصفان الـ Links والـ Neighbors فقط، وانتقلت الـ Prefixes إلى أنواع جديدة.

**الفروق الرئيسية بين OSPFv2 وOSPFv3:**

| الخاصية | OSPFv2 | OSPFv3 |
|---|---|---|
| العائلة | IPv4 | IPv6 (وIPv4 أيضاً في وضع Address families) |
| النقل | بروتوكول IP رقم 89 | IPv6 Next Header 89 |
| العناوين المتعددة | `224.0.0.5` و`224.0.0.6` | `FF02::5` و`FF02::6` |
| مصدر الرسائل | عنوان الـ Interface | Link-local |
| التفعيل | `network` أو أمر الـ Interface | أمر على الـ Interface فقط |
| Router ID | 32 بت | 32 بت أيضاً، ويُضبط يدوياً إن لم يوجد IPv4 |
| المصادقة | داخل الـ OSPF Header (نص أو MD5، أو HMAC-SHA عبر Key chain) | لا حقل مصادقة في الـ Header؛ تقليدياً عبر IPsec (AH أو ESP وفق RFC 4552)، وأضاف RFC 7166 مقطورة مصادقة (Authentication trailer) تدعمها إصدارات IOS XE الحديثة |
| أكثر من عملية على الـ Link | لا | نعم، بحقل Instance ID |
| أنواع LSA الجديدة | — | النوع 8 Link LSA، والنوع 9 Intra-Area-Prefix LSA |

**Link LSA (النوع 8)** لا يخرج من الـ Link، ويخبر الـ Neighbors بعنوان Link-local الخاص بالـ Router وبالـ IPv6 Prefixes على هذا الـ Link. و**Intra-Area-Prefix LSA (النوع 9)** يحمل الـ Prefixes داخل الـ Area، وهو الذي حل محل جزء العناوين في النوعين 1 و2. أما النوع 3 فاسمه في OSPFv3 هو Inter-Area-Prefix، واسم النوع 4 هو Inter-Area-Router. والـ Adjacency يقوم عبر Link-local، فلا يُشترط أن تكون عناوين الطرفين العامة في الـ Subnet نفسها (بخلاف OSPFv2 على شبكات Broadcast).

**أنواع LSA في OSPFv3 بالتفصيل:**

| النوع | الاسم في OSPFv3 | من ينشئه | المدى | ما يحمله |
|---|---|---|---|---|
| 1 | Router LSA | كل Router | الـ Area | الـ Links والـ Neighbors وكلفها، بلا Prefixes |
| 2 | Network LSA | الـ DR | الـ Area | الـ Routers المتصلة بالشبكة متعددة الوصول، بلا Prefixes |
| 3 | Inter-Area-Prefix LSA | الـ ABR | الـ Area | Prefixes من Areas أخرى (يقابل Summary في v2) |
| 4 | Inter-Area-Router LSA | الـ ABR | الـ Area | مكان الـ ASBR (يقابل ASBR Summary) |
| 5 | AS-External LSA | الـ ASBR | النظام كله | المسارات الخارجية |
| 7 | NSSA LSA | ASBR في NSSA | الـ Area | المسارات الخارجية داخل NSSA |
| 8 | Link LSA | كل Router | الـ Link فقط | عنوان Link-local والـ Prefixes على الـ Link |
| 9 | Intra-Area-Prefix LSA | كل Router والـ DR | الـ Area | الـ Prefixes داخل الـ Area |

فائدة هذا الفصل عملية: تغيير عنوان IPv6 على Interface يولّد LSA من النوع 9 فقط، ولا يغير الـ Topology الخاصة بالـ Links (النوعان 1 و2)، فلا يلزم إعادة حساب شجرة SPF كاملة بل تحديث الـ Prefixes فقط. وأنواع الـ Areas (Stub وTotally stubby وNSSA) ومفاهيم ABR وASBR والـ Summarization (`area <id> range` بصيغة IPv6) كلها كما في OSPFv2.

**أمور أخرى تغيرت في الـ Header والتشغيل:** الـ Header في رسائل OSPFv3 أصغر (16 بايت بدل 24) لأن حقول المصادقة حُذفت منه وأضيف حقل Instance ID؛ ويمكن أن تحمل الـ Interface الواحدة عدة IPv6 Prefixes يُعلن عنها جميعاً؛ ويُعرَّف كل Neighbor في قاعدة البيانات بـ Router ID ومعرّف واجهته (Interface ID) لا بعنوان IP. أما الكلفة فتُحسب بالصيغة نفسها (الـ Reference Bandwidth ÷ عرض نطاق الـ Interface، افتراضياً 100 ميغابت) وتُعدَّل بـ `auto-cost reference-bandwidth` تحت العملية أو بـ `ipv6 ospf cost` على الـ Interface.

**طريقتا الإعداد:**

- **الطريقة التقليدية:** `ipv6 router ospf <pid>` للإعدادات العامة، ثم على الـ Interface `ipv6 ospf <pid> area <id>`.
- **طريقة عائلات العناوين (Address families):** `router ospfv3 <pid>` ثم `address-family ipv6 unicast`، وعلى الـ Interface `ospfv3 <pid> ipv6 area <id>`. وتتيح الطريقة نفسها تشغيل IPv4 فوق OSPFv3 بـ `address-family ipv4 unicast` وعلى الـ Interface `ospfv3 <pid> ipv4 area <id>`؛ وحتى في هذه الحالة تُرسل الرسائل عبر IPv6، فيجب أن يكون IPv6 مفعلاً على الـ Interface (عنوان Link-local على الأقل، مثلاً بـ `ipv6 enable`).

شروط الـ Adjacency هي نفسها تقريباً: رقم الـ Area، ومؤقتا Hello وDead (10 و40 على Ethernet)، ونوع الـ Area، وRouter ID مختلف، وMTU متطابق، وتطابق Instance ID.

#### مثال عملي

يقع R1 وR2 على الـ Link `2001:db8:12::/64`، ولدى R1 شبكة المستخدمين `2001:db8:10::/64`، ولأن R1 بلا IPv4 يلزم ضبط Router ID.

```text
R1(config)# ipv6 unicast-routing
R1(config)# ipv6 router ospf 1
R1(config-rtr)# router-id 10.0.0.1
R1(config-rtr)# passive-interface GigabitEthernet0/1
R1(config-rtr)# exit
R1(config)# interface GigabitEthernet0/0
R1(config-if)# ipv6 address 2001:db8:12::1/64
R1(config-if)# ipv6 address fe80::1 link-local
R1(config-if)# ipv6 ospf 1 area 0
R1(config-if)# interface GigabitEthernet0/1
R1(config-if)# ipv6 address 2001:db8:10::1/64
R1(config-if)# ipv6 ospf 1 area 0
```

التحقق على R2 (مخرجات تمثيلية):

```text
R2# show ipv6 ospf neighbor
            OSPFv3 Router with ID (10.0.0.2) (Process ID 1)
Neighbor ID     Pri   State           Dead Time   Interface ID    Interface
10.0.0.1          1   FULL/BDR        00:00:35    3               GigabitEthernet0/0

R2# show ipv6 route ospf
O   2001:DB8:10::/64 [110/2]
     via FE80::1, GigabitEthernet0/0

R2# show ipv6 ospf interface GigabitEthernet0/0
GigabitEthernet0/0 is up, line protocol is up
  Link Local Address FE80::2, Interface ID 3
  Area 0, Process ID 1, Instance ID 0, Router ID 10.0.0.2
  Network Type BROADCAST, Cost: 1
  Transmit Delay is 1 sec, State DR, Priority 1
  Timer intervals configured, Hello 10, Dead 40, Wait 40, Retransmit 5
```

والإعداد نفسه بطريقة عائلات العناوين (بديل لما سبق، لا يُخلط معه على الـ Router نفسه):

```text
R1(config)# router ospfv3 1
R1(config-router)# router-id 10.0.0.1
R1(config-router)# address-family ipv6 unicast
R1(config-router-af)# passive-interface GigabitEthernet0/1
R1(config-router-af)# exit-address-family
R1(config-router)# exit
R1(config)# interface GigabitEthernet0/0
R1(config-if)# ospfv3 1 ipv6 area 0
R1(config-if)# interface GigabitEthernet0/1
R1(config-if)# ospfv3 1 ipv6 area 0
```

ويتحقق منه بـ `show ospfv3 neighbor` و`show ospfv3 database`.

لاحظ أن عمود `Address` في OSPFv2 استُبدل هنا بعمود `Interface ID` (معرّف الـ Interface لدى الـ Neighbor)، وأن العنوان التالي Link-local. والكلفة 2 هي كلفة الـ Link من R2 نحو R1 (1) زائد كلفة الـ Interface المتصلة بالشبكة على R1 (1).

#### الأخطاء الشائعة

- **نسيان `ipv6 unicast-routing`**، أو عدم ضبط Router ID على Router يعمل بـ IPv6 فقط، فلا تبدأ العملية.
- **البحث عن أمر `network`** في OSPFv3؛ التفعيل يتم على الـ Interface.
- **الخلط بين `ipv6 ospf 1 area 0`** وأوامر الطريقة الحديثة `ospfv3 1 ipv6 area 0` على الـ Router نفسه.
- **اختلاف الـ Area أو الـ Timers** كما في OSPFv2.
- **توقع ظهور الـ Prefixes في Router LSA** عند قراءة قاعدة البيانات، بينما هي في النوع 9.

#### استكشاف الأعطال

1. `show ipv6 protocols` و`show ipv6 ospf`: هل العملية تعمل؟ وما الـ Router ID؟
2. `show ipv6 ospf interface brief`: هل الـ Interfaces في العملية والـ Area الصحيحتين؟
3. `show ipv6 ospf neighbor`: الحالة وتوقفها (ExStart يشير إلى MTU كما في OSPFv2).
4. `show ipv6 ospf database` لرؤية أنواع LSA ومنها Link وIntra-Area-Prefix.
5. تأكد من عدم وجود ACL لـ IPv6 تمنع `FF02::5` و`FF02::6` أو Next Header 89.

#### نقاط مهمة للامتحان

لـ ENARSI وللمقابلات:

- `FF02::5` لكل الـ OSPFv3 Routers و`FF02::6` للـ DR والـ BDR، والمصدر Link-local.
- الـ Router ID بطول 32 بت ويُضبط يدوياً عند غياب IPv4.
- التفعيل على الـ Interface بـ `ipv6 ospf <pid> area <id>`، ولا يوجد `network`.
- النوعان الجديدان: 8 (Link) و9 (Intra-Area-Prefix)، والنوعان 3 و4 أعيدت تسميتهما Inter-Area-Prefix وInter-Area-Router.
- لا حقل مصادقة في الـ OSPFv3 Header: المصادقة تقليدياً عبر IPsec (RFC 4552)، أو بمقطورة المصادقة (RFC 7166) في الإصدارات الحديثة.
- الـ Administrative Distance 110 والكلفة وحالات الـ Adjacency مثل OSPFv2.

#### أسئلة مراجعة

1. ما الذي تغير في محتوى Router LSA بين OSPFv2 وOSPFv3؟
   <details><summary>الإجابة</summary>في OSPFv3 لم يعد يحمل عناوين الشبكات، بل يصف الـ Links والـ Neighbors فقط، وانتقلت الـ Prefixes إلى Intra-Area-Prefix LSA (النوع 9).</details>
2. على أي عنوان متعدد يرسل الـ DROTHER تحديثاته إلى الـ DR في OSPFv3؟
   <details><summary>الإجابة</summary>`FF02::6`.</details>
3. لماذا لا تبدأ عملية OSPFv3 على Router لا يحمل أي عنوان IPv4؟
   <details><summary>الإجابة</summary>لأنها تحتاج إلى Router ID بطول 32 بت، ولا يوجد عنوان IPv4 تأخذه تلقائياً، فيجب ضبطه بـ `router-id`.</details>
4. ما فائدة حقل Instance ID؟
   <details><summary>الإجابة</summary>يسمح بتشغيل أكثر من نسخة OSPFv3 على الـ Link نفسه، ويجب أن يتطابق بين الـ Neighbors الاثنين.</details>
5. كيف تُفعّل OSPFv3 على Interface في الـ Area 0 بالطريقة التقليدية؟
   <details><summary>الإجابة</summary>بالأمر `ipv6 ospf 1 area 0` على الـ Interface.</details>
6. غيّرت عنوان IPv6 العام على Interface في OSPFv3. أي نوع LSA يتغير؟ ولماذا يُعد ذلك ميزة؟
   <details><summary>الإجابة</summary>Intra-Area-Prefix LSA (النوع 9) فقط، وربما Link LSA (النوع 8)؛ أما النوعان 1 و2 فلا يتغيران لأنهما لا يحملان عناوين، فلا تتغير الـ Topology التي يُحسب عليها SPF.</details>

#### اللابات وبنك الأسئلة

- [Lab CCNA 10-02: نوع الشبكة نقطة إلى نقطة وOSPFv3](../../../ccna/10-ospf/labs/ccna-lab-10-02-ospf-p2p-and-ospfv3/README.md).
- [وحدة ENARSI 01: OSPF المتقدم](../../../ccnp-enterprise/enarsi/01-advanced-ospf/README.md).
- [Lab ENCOR 03-01: OSPF متعدد الـ Areas](../../../ccnp-enterprise/encor/03-ospf-advanced/labs/encor-lab-03-01-multi-area-ospf-stub-nssa/README.md).
- القسم المرتبط في المنهج الحالي: [3.4.b نوع الشبكة نقطة إلى نقطة](03-ip-connectivity.md#topic-3.4.b) و[3.4.c انتخاب DR/BDR](03-ip-connectivity.md#topic-3.4.c).

<a id="legacy-ebgp-single-homed"></a>
### L2.6 — eBGP لاتصال فرع بمزود واحد (eBGP single-homed)

#### الشرح

> **من المنهج السابق:** كان هدف «إعداد اتصال فرع بمزود واحد عبر eBGP لـ IPv4 والتحقق منه واستكشاف أعطاله، مقتصراً على تكوين الـ Adjacency وإعلان المسارات بأمر `network`» ضمن ICND2 200-105 ومنهج 200-125. خرج من 200-301 تماماً، ويُدرس BGP اليوم في ENCOR 350-401 (إعداد eBGP بسيط بين نظامين ذاتيين) وفي ENARSI 300-410 (اختيار المسار والـ Policies والتصفية).

**BGP (Border Gateway Protocol)**، والإصدار المستخدم هو **BGP-4** (RFC 4271)، هو البروتوكول الذي يربط **الـ Autonomous Systems** على الإنترنت. الـ Autonomous System مجموعة شبكات تحت إدارة واحدة وRouting Policy واحدة، ويُعرَّف بـ **رقم Autonomous System (ASN)**. الأرقام العامة يوزعها سجل الإنترنت الإقليمي، والمدى **64512–65534** مخصص للاستخدام الخاص (وفي الأرقام ذات 32 بت المدى الخاص 4200000000–4294967294، بحسب RFC 6996). يُسمى BGP بين نظامين مختلفين **eBGP (External BGP)**، وداخل النظام نفسه **iBGP (Internal BGP)**.

**ما الذي يميز BGP عن الـ Routing Protocols الداخلية؟**

- **متجه المسار (Path vector):** لا يحسب «أقصر طريق» بـ Metric واحد، بل يحمل مع كل Prefix قائمة الـ Autonomous Systems التي عبرتها (**AS_PATH**)، ويختار بناءً على **سمات (Attributes)** وPolicies. ووجود رقم النظام نفسه داخل سمة AS_PATH الواردة يعني Loop فيُرفض المسار.
- **لا يكتشف جيرانه تلقائياً:** يُعرَّف كل Neighbor يدوياً بأمر `neighbor`.
- **يعمل فوق TCP على الـ Port 179**، فالموثوقية من TCP، والتحديثات تُرسل مرة واحدة ثم عند التغيير فقط، مع رسائل **Keepalive** كل 60 ثانية افتراضياً و**Hold time** 180 ثانية.
- **الـ Administrative Distance:** **20** لمسارات eBGP و**200** لمسارات iBGP.

**رسائل BGP:** هي Open (فتح الـ Session والتفاوض على ASN وHold time وRouter ID)، وUpdate (إعلان الـ Prefixes أو سحبها)، وKeepalive، وNotification (إغلاق الـ Session بسبب خطأ). **حالات الـ Session:** هي بالترتيب Idle ثم Connect ثم Active ثم OpenSent ثم OpenConfirm ثم **Established**. وحالة **Active** رغم اسمها تعني أن الـ Router يحاول ولا ينجح في إقامة اتصال TCP.

**الاتصال بمزود واحد (Single-homed):** للفرع أو الشركة Link واحد بمزود واحد. في أبسط صورة يكفي Default Route ثابت، لكن BGP يُستخدم عندما تملك الشركة كتلة عناوين تريد إعلانها للمزود ديناميكياً، أو عندما يشترط المزود ذلك، أو تحضيراً للانتقال لاحقاً إلى عدة مزودين. يرسل المزود للـ Client عادة مساراً افتراضياً فقط، ويعلن الـ Client الـ Prefixes الخاصة به.

**دلالة الأمر `network` في BGP** (وهي نقطة تخطئ فيها الأغلبية): في OSPF وEIGRP يعني الأمر «فعّل البروتوكول على الـ Interfaces المطابقة»، أما في BGP فيعني «**أعلن هذا الـ Prefix إن وُجد مطابقاً تماماً في الـ Routing Table**». فإذا كتبت `network 198.51.100.0 mask 255.255.255.0` ولم يكن في الـ Routing Table مسار `198.51.100.0/24` بالـ Mask نفسه تماماً (متصل أو ثابت أو من IGP)، فلن يُعلن شيء. ولذلك يُضاف عادة Static Route إلى `Null0` يضمن بقاء الـ Prefix. وإن حُذفت كلمة `mask` يُفترض الـ Mask الكامل للفئة (Classful).

**نظرة على السمات (Path attributes):**

| الفئة | أمثلة | المعنى |
|---|---|---|
| معروفة وإلزامية (Well-known mandatory) | `ORIGIN` و`AS_PATH` و`NEXT_HOP` | يجب أن تحملها كل تحديثات Update |
| معروفة واختيارية الإرسال (Well-known discretionary) | `LOCAL_PREF` و`ATOMIC_AGGREGATE` | يفهمها الجميع لكن لا يلزم إرسالها؛ `LOCAL_PREF` داخل النظام فقط |
| اختيارية عابرة (Optional transitive) | `COMMUNITY` و`AGGREGATOR` | تمرر حتى لو لم يفهمها الـ Router |
| اختيارية غير عابرة (Optional non-transitive) | `MULTI_EXIT_DISC` (MED) | لا تمرر إلى نظام ثالث |

و**Weight** قيمة خاصة بـ Cisco محلية على الـ Router وليست سمة تُرسل. في eBGP يكون `NEXT_HOP` هو عنوان الـ Neighbor، ويُضاف رقم الـ Autonomous System للمرسل إلى بداية AS_PATH. أما رمز **ORIGIN** فهو `i` للـ Prefixes التي دخلت بأمر `network`، و`?` (Incomplete) لما دخل بالـ Redistribution، و`e` من بروتوكول EGP القديم.

#### مثال عملي

الفرع R1 في AS 65010 يملك الـ Prefix `198.51.100.0/24`، والمزود ISP في AS 65020. والـ Link بينهما هو `203.0.113.0/30`، وعليه R1 بالعنوان `.1` وISP بالعنوان `.2`.

```text
R1(config)# ip route 198.51.100.0 255.255.255.0 Null0
R1(config)# router bgp 65010
R1(config-router)# bgp router-id 10.0.0.1
R1(config-router)# bgp log-neighbor-changes
R1(config-router)# neighbor 203.0.113.2 remote-as 65020
R1(config-router)# neighbor 203.0.113.2 description ISP-uplink
R1(config-router)# network 198.51.100.0 mask 255.255.255.0

ISP(config)# router bgp 65020
ISP(config-router)# neighbor 203.0.113.1 remote-as 65010
ISP(config-router)# neighbor 203.0.113.1 default-originate

! بعد إعداد الطرفين تظهر على R1 رسالة السجل:
%BGP-5-ADJCHANGE: neighbor 203.0.113.2 Up
```

التحقق على R1 (مخرجات تمثيلية):

```text
R1# show ip bgp summary
BGP router identifier 10.0.0.1, local AS number 65010
BGP table version is 3, main routing table version 3
2 network entries using 496 bytes of memory
2 path entries using 272 bytes of memory

Neighbor        V    AS MsgRcvd MsgSent   TblVer  InQ OutQ Up/Down  State/PfxRcd
203.0.113.2     4 65020      14      13        3    0    0 00:09:42        1

R1# show ip bgp
BGP table version is 3, local router ID is 10.0.0.1
Status codes: s suppressed, d damped, h history, * valid, > best, i - internal
Origin codes: i - IGP, e - EGP, ? - incomplete

     Network          Next Hop            Metric LocPrf Weight Path
 *>  0.0.0.0          203.0.113.2                            0 65020 i
 *>  198.51.100.0/24  0.0.0.0                  0         32768 i

R1# show ip route bgp
B*    0.0.0.0/0 [20/0] via 203.0.113.2, 00:09:40
```

**قراءة `show ip bgp summary`:** أهم عمود هو الأخير `State/PfxRcd`: إن ظهر **رقم** فالـ Session Established وهذا عدد الـ Prefixes المستلمة من الـ Neighbor (هنا 1، أي الـ Default Route). وإن ظهرت كلمة مثل `Active` أو `Idle` فالـ Session لم تقم. و`Up/Down` مدة بقاء الـ Session في حالتها الحالية، و`V` إصدار BGP، و`AS` رقم نظام الـ Neighbor كما ضبطناه.

**قراءة `show ip bgp`:** الرمز `*` يعني مساراً صالحاً و`>` أفضل مسار يُرسل إلى الـ Routing Table. `Next Hop` بقيمة `0.0.0.0` تعني أن الـ Prefix محلي نشأ على هذا الـ Router، ولذلك تكون الـ Weight الخاصة به 32768 (القيمة الافتراضية للمسارات المحلية على Cisco). عمود `Path` يعرض AS_PATH ثم رمز ORIGIN: الـ Default Route جاء من AS 65020 ومصدره `i`، والـ Prefix المحلي بلا أي AS لأنه نشأ هنا.

#### الأخطاء الشائعة

- **رقم `remote-as` خاطئ:** فتصل رسالة Open برقم غير متوقع ويغلق الـ Router الـ Session برسالة Notification (رمز الخطأ 2/2: Bad Peer AS، ويظهر في السجل بعبارة `peer in wrong AS`).
- **عنوان الـ Neighbor ليس عنوان الـ Interface المتصلة مباشرة:** الـ eBGP Session تحتاج افتراضياً إلى Neighbor على بعد Hop واحد (TTL = 1).
- **`network` دون مسار مطابق تماماً** في الـ Routing Table، أو بـ Mask مختلف، فلا يُعلن الـ Prefix.
- **قائمة ACL تمنع TCP 179** على الـ Interface نحو المزود.
- **فهم `Active` على أنها Session نشطة** وهي في الحقيقة فشل في الاتصال.

#### استكشاف الأعطال

1. `show ip bgp summary`: ما حالة الـ Session؟ رقم = تعمل، كلمة = لا تعمل.
2. `ping 203.0.113.2` للتحقق من الوصول على الطبقة الثالثة، ثم فحص ACL على TCP 179.
3. `show ip bgp neighbors 203.0.113.2`: الحالة، وسبب آخر إغلاق (`Last reset`)، وأرقام AS المتبادلة.
4. `show ip bgp neighbors 203.0.113.2 advertised-routes` لمعرفة ما نعلنه فعلاً، و`show ip route 198.51.100.0 255.255.255.0` للتأكد من وجود المطابقة الدقيقة.
5. `clear ip bgp 203.0.113.2 soft` بعد تعديل الـ Policies، لتطبيقها دون إسقاط الـ Session.

#### نقاط مهمة للامتحان

لـ ENCOR وENARSI وللمقابلات:

- BGP يعمل فوق TCP 179، وهو بروتوكول متجه مسار، والـ AD لـ eBGP هي 20 ولـ iBGP هي 200.
- الـ Neighbors يُعرّفون يدوياً بـ `neighbor <ip> remote-as <asn>`، والمدى الخاص 64512–65534.
- `network` في BGP يعلن Prefix موجوداً **بالضبط** في الـ Routing Table ولا يفعّل البروتوكول على الـ Interfaces.
- السمات الإلزامية: ORIGIN وAS_PATH وNEXT_HOP؛ وWeight محلية خاصة بـ Cisco.
- عمود `State/PfxRcd`: رقم يعني Established، و`Active` يعني فشل الاتصال.

#### أسئلة مراجعة

1. ما الذي يعنيه ظهور `Idle` في عمود `State/PfxRcd`؟
   <details><summary>الإجابة</summary>أن الـ Session غير قائمة، والـ Router لا يحاول حالياً الاتصال بالـ Neighbor (أو أن الـ Neighbor متوقف إدارياً).</details>
2. لماذا لا يُعلن الـ Prefix رغم كتابة `network 198.51.100.0 mask 255.255.255.0`؟
   <details><summary>الإجابة</summary>لأن الـ Routing Table لا يحتوي مساراً بالـ Prefix والـ Mask نفسيهما تماماً؛ والحل Static Route إلى Null0 أو وجود الشبكة متصلة.</details>
3. ما الـ Administrative Distance لمسار تعلّمه R1 من المزود عبر eBGP؟
   <details><summary>الإجابة</summary>20.</details>
4. لماذا تظهر القيمة 32768 في عمود Weight للـ Prefix المحلي؟
   <details><summary>الإجابة</summary>لأن Cisco تعطي المسارات التي ينشئها الـ Router محلياً Weight افتراضية قدرها 32768، ولما تعلّمه من الـ Neighbors 0.</details>
5. ماذا يعني الرمز `i` في نهاية عمود Path؟
   <details><summary>الإجابة</summary>أن ORIGIN هي IGP، أي أن الـ Prefix دخل BGP بأمر `network`.</details>
6. ما الذي يجعل BGP يكتشف الـ Loops بين الـ Autonomous Systems؟
   <details><summary>الإجابة</summary>سمة AS_PATH: إذا وجد الـ Router رقم نظامه داخلها رفض المسار.</details>

#### اللابات وبنك الأسئلة

- [وحدة ENCOR 05: BGP](../../../ccnp-enterprise/encor/05-bgp/README.md).
- [Lab ENCOR 05-01: eBGP متعدد المزودين وiBGP واختيار المسار](../../../ccnp-enterprise/encor/05-bgp/labs/encor-lab-05-01-ebgp-ibgp-path-selection/README.md) — يبدأ بالـ Session الأساسية ثم يتوسع.
- [Lab ENARSI 03-01: اختيار المسار في BGP](../../../ccnp-enterprise/enarsi/03-bgp-policy-and-path-selection/labs/enarsi-lab-03-01-bgp-path-selection/README.md).
- القسم المرتبط في المنهج الحالي: [3.3.a الـ Default Route الثابت](03-ip-connectivity.md#topic-3.3.a) و[3.1.e الـ Administrative Distance](03-ip-connectivity.md#topic-3.1.e).

<a id="legacy-routing-protocols-compare"></a>
### L2.7 — مقارنة بروتوكولات التوجيه ومفاهيم إعادة التوزيع (Routing protocol comparison and redistribution concepts)

#### الشرح

> **من المنهج السابق:** كانت مقارنة بروتوكولات متجه المسافة وحالة الـ Links، والداخلية والخارجية، ضمن مناهج CCNA السابقة (ومنها 200-125). لا يطلب 200-301 هذه المقارنة صراحة، لكنه يعتمد عليها ضمنياً في الـ Administrative Distance والـ Metric (القسمان 3.1 و3.2)؛ ومقارنة EIGRP وOSPF هدف صريح في ENCOR 350-401، والـ Redistribution في ENARSI 300-410.

**تصنيف حسب النطاق:** **بروتوكولات الـ Gateway الداخلي (IGP)** تعمل داخل Autonomous System واحد ويهمها الوصول السريع إلى أفضل مسار: RIP وEIGRP وOSPF وIS-IS. و**بروتوكول الـ Gateway الخارجي (EGP)** يعمل بين الـ Autonomous Systems ويهمه تطبيق الـ Policies والاستقرار: BGP هو الوحيد المستخدم اليوم.

**تصنيف حسب الخوارزمية:**

- **متجه المسافة (Distance vector):** الـ Router يعرف «المسافة» و«الاتجاه» (أي الـ Neighbor) فقط، ويثق بما يعلنه جيرانه. التقليدي منه (RIP) يرسل الجدول كله دورياً ويتقارب ببطء، ويحتاج آليات مثل Split horizon وHolddown لتجنب الـ Loops.
- **متجه المسافة المتقدم (Advanced distance vector):** EIGRP يحتفظ بطبيعة متجه المسافة لكنه يبني Adjacency ويرسل تحديثات جزئية ويضمن خلو المسارات من الـ Loops بـ DUAL، فيتقارب بسرعة كبيرة إن وُجد Feasible successor.
- **حالة الـ Links (Link state):** OSPF وIS-IS. كل Router يملك خريطة كاملة للـ Area ويحسب أقصر طريق بنفسه بخوارزمية Dijkstra. تقارب سريع واستهلاك أعلى للذاكرة والمعالج، ولذلك تُقسَّم الشبكات الكبيرة إلى Areas.
- **متجه المسار (Path vector):** BGP. يحمل المسار الكامل بالـ Autonomous Systems ويختار بالـ Policies، وتقاربه بطيء عمداً لصالح استقرار الإنترنت.

**Classful مقابل Classless:** البروتوكول **Classful** لا يحمل الـ Subnet Mask في تحديثاته، فيفترض الـ Mask من فئة العنوان أو من الـ Mask المضبوط على الـ Interface؛ لذلك لا يدعم VLSM ولا الشبكات المتقطعة. ومن أمثلته RIPv1 وIGRP (بروتوكول قديم من Cisco حل محله EIGRP). أما **Classless** فيحمل الـ Mask ويدعم VLSM وCIDR: RIPv2 وEIGRP وOSPF وIS-IS وBGP-4.

**التقارب (Convergence):** هو الزمن حتى تتفق كل الـ Routers على الـ Topology الجديدة بعد تغيير. وتختلف البروتوكولات كثيراً فيه، كما في الجدول.

| الخاصية | RIPv2 | EIGRP | OSPF | IS-IS | BGP |
|---|---|---|---|---|---|
| النوع | متجه مسافة | متجه مسافة متقدم | حالة Links | حالة Links | متجه مسار |
| داخلي/خارجي | IGP | IGP | IGP | IGP | EGP |
| المعيار | مفتوح | من Cisco، منشور في RFC 7868 | مفتوح | مفتوح (ISO ثم IETF) | مفتوح |
| الـ Metric | عدد الـ Hops | مركب: الـ Bandwidth والتأخير | كلفة من الـ Bandwidth | قيمة لكل Interface، افتراضياً 10 | سمات وPolicies |
| الـ Administrative Distance | 120 | 90 داخلي، 170 خارجي | 110 | 115 | 20 لـ eBGP، و200 لـ iBGP |
| النقل | UDP 520 | IP 88 | IP 89 | مباشرة فوق الطبقة الثانية | TCP 179 |
| التحديثات | الجدول كاملاً كل 30 ث | جزئية عند التغيير | LSA عند التغيير مع تحديث دوري كل 30 دقيقة | LSP عند التغيير مع تحديث دوري (افتراضياً كل 15 دقيقة في Cisco IOS) | تزايدية عند التغيير |
| التقارب | بطيء | سريع جداً مع FS | سريع | سريع | بطيء عمداً |
| الحجم المناسب | صغير (15 Hop) | متوسط إلى كبير | كبير بالـ Areas | كبير جداً (مزودو الخدمة) | الإنترنت |
| التوزيع على مسارات غير متساوية | لا | نعم (`variance`) | لا | لا | لا (افتراضياً) |

**الـ Redistribution:** حين تعمل في الشبكة نفسها عدة بروتوكولات (بعد اندماج شركتين مثلاً، أو مع Static Routes نحو الإنترنت)، يُستخدم الأمر `redistribute` على Router يعمل بالبروتوكولين لنقل المسارات من أحدهما إلى الآخر. أهم المفاهيم:

- **الـ Seed metric:** الـ Metrics غير قابلة للتحويل بين البروتوكولات (لا يمكن تحويل كلفة OSPF إلى عدد Hops)، فيُحدد Metric ابتدائي للمسارات الداخلة. **RIP وEIGRP** يعتبران المسار المستقبل من Routing Protocol آخر غير قابل للوصول إن لم يُحدد Metric صريح، لذلك يجب كتابة `metric` في الأمر أو `default-metric`. أما **OSPF** فيعطيها افتراضياً كلفة 20 بنوع E2 (باستثناء المسارات القادمة من BGP فتأخذ 1). وهناك استثناءات: عند توزيع المسارات المتصلة (`redistribute connected`) أو الثابتة يعطيها RIP عادة Metric قدره 1، ويشتق EIGRP الـ Metric من الـ Interface الخارجة، وعند التوزيع بين عمليتين من EIGRP يُحفظ الـ Metric الأصلي؛ لكن الممارسة الآمنة أن تحدد الـ Metric صراحة دائماً.
- **الـ Administrative Distance بعد التوزيع:** المسار المعاد توزيعه يحمل الـ AD التي يعطيها البروتوكول المستقبِل للمسارات الخارجية، مثل 170 لـ EIGRP External، أما في OSPF فالمسار الخارجي يبقى بمسافة 110 كالداخلي ما لم تُعدَّل بـ `distance ospf external`.
- **خطر الـ Loops وعدم المثالية:** في **الـ Mutual redistribution** على أكثر من نقطة، قد يعود المسار إلى البروتوكول الأصلي عبر النقطة الأخرى، فتنشأ Loops أو مسارات غير مثالية. الحلول: **إضافة Tags إلى المسارات (Route tags)** مع خرائط المسار (Route maps) لمنع إعادة ما خرج، أو تعديل الـ Administrative Distance، أو التصفية.

#### مثال عملي

R2 هو Router حدودي يعمل بـ EIGRP AS 100 نحو الفروع وOSPF 1 نحو المركز، ويعيد التوزيع في الاتجاهين:

```text
R2(config)# router ospf 1
R2(config-router)# redistribute eigrp 100 subnets
R2(config-router)# exit
R2(config)# router eigrp 100
R2(config-router)# redistribute ospf 1 metric 100000 10 255 1 1500
```

القيم الخمس بعد `metric` في EIGRP بالترتيب: الـ Bandwidth بالكيلوبت (100000)، والتأخير بعشرات الميكروثانية (10، أي 100 µs)، والموثوقية (255 من 255)، والحمل (1 من 255)، والـ MTU (1500). ومع قيم K الافتراضية لا يدخل الحساب إلا الـ Bandwidth والتأخير.

النتيجة على Router في أحد الفروع يعمل بـ EIGRP (مخرجات تمثيلية):

```text
Branch# show ip route | include EX
D EX     172.16.0.0/16 [170/28416] via 10.1.24.2, 00:01:12, GigabitEthernet0/0
```

التحقق من الـ Metric 28416 ببايثون: يعلن R2 المسار بالـ Seed Metric كما هو (عرض نطاق 100000 kbps وتأخير 100 µs)، والـ Router في الفرع يضيف تأخير الـ Gigabit Interface لديه نحو R2 (10 µs). أما الـ Bandwidth الأدنى فيبقى 100000 لأن الجيجابت أسرع:

```python
seed_bw_kbps, seed_delay_us, branch_if_delay_us = 100_000, 100, 10
print(256 * (10**7 // seed_bw_kbps + (seed_delay_us + branch_if_delay_us) // 10))
# 256 * (100 + 11) = 28416
```

هذا تمرين جيد على الدقة: لا تثق بأي رقم Metric في المخرجات قبل أن تعيد حسابه من الـ Bandwidth الأدنى ومجموع التأخير الفعليين على الطريق. وعلى Router في OSPF ستظهر مسارات EIGRP بصيغة `O E2 ... [110/20]`.

#### الأخطاء الشائعة

- **نسيان الـ Seed Metric** عند التوزيع إلى RIP أو EIGRP، فلا تظهر المسارات أبداً.
- **نسيان `subnets`** عند التوزيع إلى OSPF على الإصدارات الكلاسيكية من IOS.
- **إعادة توزيع متبادلة على نقطتين دون Tags أو تصفية**، فتنشأ Loops.
- **الخلط بين «الأسرع تقارباً» و«الأفضل»:** اختيار البروتوكول يعتمد على الحجم والمعايير والفريق والتصميم.
- **ظن أن الـ AD تقارن بين الـ Metrics في بروتوكولات مختلفة:** الـ AD تختار بين مصادر مختلفة للـ Prefix نفسه فقط، ولا معنى لمقارنة الـ Metric في EIGRP بكلفة OSPF.

#### استكشاف الأعطال

1. `show ip protocols` على الـ Router الذي يجري التوزيع: تأكد من أسطر `Redistributing` ومن الـ Metric الافتراضي.
2. `show ip route <prefix>` على الطرفين: ما مصدر المسار، وما الـ AD، ومن أين يأتي؟
3. `show ip eigrp topology <prefix>` أو `show ip ospf database external <prefix>` لرؤية المسار الخارجي في قاعدة البروتوكول.
4. عند تأرجح المسارات بين مصدرين، تحقق من الـ Administrative Distance ومن عودة المسار عبر نقطة التوزيع الأخرى.
5. `traceroute` لكشف الـ Loops (العناوين نفسها تتكرر).

#### نقاط مهمة للامتحان

لـ ENCOR وENARSI وللمقابلات:

- الـ AD: المتصل 0، والثابت 1، وeBGP 20، وEIGRP 90، وOSPF 110، وIS-IS 115، وRIP 120، وEIGRP External 170، وiBGP 200.
- البروتوكولان RIPv1 وIGRP من نوع Classful، والبقية Classless.
- OSPF وIS-IS بروتوكولا حالة Links، وEIGRP متجه مسافة متقدم، وBGP متجه مسار.
- الـ Seed Metric الافتراضي في OSPF هو 20 (E2)، بينما يحتاج RIP وEIGRP إلى Metric صريح للمسارات القادمة من بروتوكول آخر.
- EIGRP هو البروتوكول الداخلي الشائع الوحيد الذي يدعم التوزيع على مسارات غير متساوية الكلفة.

#### أسئلة مراجعة

1. لماذا يُوصف OSPF بأنه بروتوكول حالة Links بينما يوصف RIP بأنه متجه مسافة؟
   <details><summary>الإجابة</summary>لأن كل OSPF Router يملك خريطة كاملة للـ Area ويحسب المسارات بنفسه، أما RIP Router فيعرف فقط المسافة والـ Neighbor الذي أعلنها.</details>
2. يتعلم Router الـ Prefix نفسه من OSPF ومن EIGRP (مسار داخلي). أيهما يدخل الـ Routing Table ولماذا؟
   <details><summary>الإجابة</summary>مسار EIGRP، لأن مسافته الإدارية 90 أقل من 110.</details>
3. ما المقصود بالـ Seed Metric؟
   <details><summary>الإجابة</summary>الـ Metric الابتدائي الذي يُعطى للمسارات عند إدخالها بالـ Redistribution إلى بروتوكول آخر، لأن الـ Metrics في البروتوكولات المختلفة غير قابلة للتحويل.</details>
4. ما المشكلة الأساسية للبروتوكولات Classful؟
   <details><summary>الإجابة</summary>أنها لا تحمل الـ Mask، فلا تدعم VLSM ولا الشبكات المتقطعة.</details>
5. لماذا يُعد تقارب BGP البطيء مقصوداً؟
   <details><summary>الإجابة</summary>لأن تأرجح مسار واحد على الإنترنت قد ينتشر إلى عدد هائل من الـ Routers، فيفضّل BGP الاستقرار على السرعة.</details>
6. اذكر وسيلتين لمنع الـ Loops في الـ Redistribution المتبادلة.
   <details><summary>الإجابة</summary>إضافة Tags إلى المسارات مع خرائط المسار (Route maps) لمنع إعادة ما خرج، وتعديل الـ Administrative Distance أو التصفية بقوائم الـ Prefixes.</details>

#### اللابات وبنك الأسئلة

- [وحدة ENCOR 06: إعادة توزيع المسارات](../../../ccnp-enterprise/encor/06-route-redistribution/README.md).
- [Lab ENCOR 06-01: الـ Redistribution المتبادلة بين OSPF وEIGRP مع الـ Tags](../../../ccnp-enterprise/encor/06-route-redistribution/labs/encor-lab-06-01-ospf-eigrp-mutual-redistribution/README.md).
- [Lab ENARSI 05-01: الـ Redistribution المتبادلة بين OSPF وEIGRP وBGP](../../../ccnp-enterprise/enarsi/05-route-redistribution/labs/enarsi-lab-05-01-mutual-redistribution/README.md).
- [وحدة CCNA 22: IS-IS](../../../ccna/22-is-is/README.md) و[Lab 22-01: IS-IS في Area واحدة](../../../ccna/22-is-is/labs/ccna-lab-22-01-single-area-isis/README.md).
- [وحدة CCNA 21: RIP](../../../ccna/21-rip-ripv2-ripng/README.md).
- القسم المرتبط في المنهج الحالي: [3.2.b الـ Administrative Distance في قرار الـ Forwarding](03-ip-connectivity.md#topic-3.2.b) و[3.2.c الـ Metric في قرار الـ Forwarding](03-ip-connectivity.md#topic-3.2.c).
