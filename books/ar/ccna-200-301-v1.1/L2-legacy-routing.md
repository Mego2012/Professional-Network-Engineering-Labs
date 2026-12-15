## موضوعات من المناهج السابقة: بروتوكولات التوجيه (Legacy topics: routing protocols)

يجمع هذا الجزء بروتوكولات التوجيه التي كانت ضمن مناهج CCNA السابقة ثم خرجت من أهداف الامتحان الحالي **200-301 v1.1**. فالمنهج الحالي يكتفي في التوجيه الديناميكي بـ **OSPFv2 في منطقة واحدة**، بينما كان منهج **CCNA Routing and Switching 200-125** (الذي استمر من 2016 حتى 24 فبراير 2020، وانقسم أيضاً إلى ICND1 100-105 وICND2 200-105) يطلب من المتقدم إعداد RIPv2 وEIGRP لـ IPv4 وIPv6، وOSPF متعدد المناطق، وOSPFv3، وربط فرع بمزود خدمة عبر eBGP. **لا شيء في هذا الجزء مطلوب لامتحان 200-301**، فإن كان هدفك الوحيد هو النجاح فيه فاقرأه بعد إنهاء الفصول الستة الأساسية. لكنه يستحق وقتك لثلاثة أسباب: أولاً، أسئلة المقابلات الوظيفية ما زالت تبدأ كثيراً بـ «ما الفرق بين EIGRP وOSPF؟» و«ما الـ Feasible Successor؟»؛ ثانياً، الشبكات الحقيقية ما زالت تشغّل EIGRP في كثير من فروع الشركات، وBGP هو لغة الربط مع كل مزود إنترنت؛ ثالثاً، هذه الموضوعات لم تختفِ بل انتقلت إلى المستوى الأعلى: مقارنة EIGRP وOSPF وأساسيات BGP وOSPF متعدد المناطق موجودة في **ENCOR 350-401**، والإعداد العميق واستكشاف الأعطال لـ EIGRP وOSPF وBGP وإعادة التوزيع موجودة في **ENARSI 300-410**. ما استبدله المنهج الحالي هو التركيز على مفاهيم قرار التمرير (أطول تطابق، المسافة الإدارية، المقياس) في القسم 3.1 و3.2، ثم OSPFv2 بعمق في القسم 3.4.

<a id="legacy-ripv2"></a>
### L2.1 — إعداد RIPv1 وRIPv2 والتحقق منهما (RIPv1/RIPv2 configuration and verification)

#### الشرح

> **من المنهج السابق:** كان إعداد RIPv2 لـ IPv4 والتحقق منه هدفاً في ICND1 100-105 ومنهج 200-125، وكان RIPv1 جزءاً من مناهج CCNA الأقدم. خرج RIP كلياً من 200-301، وحل محله OSPFv2 بوصفه البروتوكول الديناميكي الوحيد المطلوب إعداده.

**RIP (Routing Information Protocol)** من أقدم بروتوكولات التوجيه الداخلية، وهو من عائلة **متجه المسافة (Distance vector)**. فكرته بسيطة: كل راوتر يرسل جدول توجيهه كاملاً إلى جيرانه المباشرين على فترات ثابتة، ويقول لهم «أستطيع الوصول إلى الشبكة X على بعد N قفزة». والجار يضيف قفزة واحدة ويضع المسار في جدوله إن كان أفضل مما لديه. فالراوتر هنا لا يرى خريطة الشبكة، بل يثق بما يرويه الجار، ولذلك يُشبَّه بـ «التوجيه بالإشاعة (Routing by rumor)».

**المقياس (Metric)** في RIP هو **عدد القفزات (Hop count)** فقط، دون أي اعتبار لعرض النطاق. الحد الأقصى المقبول 15 قفزة، والقيمة **16 تعني «غير قابل للوصول» (Infinity)**. هذا الحد يمنع الحلقات من الدوران إلى ما لا نهاية، لكنه يجعل RIP غير صالح للشبكات الكبيرة. **المسافة الإدارية (AD)** لـ RIP هي **120**، أي أنه أقل ثقة من OSPF (110) وEIGRP (90).

**الفرق بين الإصدارين:**

| الخاصية | RIPv1 | RIPv2 |
|---|---|---|
| النوع | Classful: لا يحمل قناع الشبكة | Classless: يحمل القناع مع كل مسار، فيدعم VLSM |
| الإرسال | بث عام `255.255.255.255` | متعدد إلى `224.0.0.9` |
| المصادقة | لا يدعمها | نص صريح أو MD5 |
| حقل Next hop وRoute tag | لا | نعم |
| النقل | UDP المنفذ 520 | UDP المنفذ 520 |

**المؤقتات الأربعة (Timers)** وقيمها الافتراضية في Cisco IOS:

- **Update = 30 ثانية:** فاصل إرسال الجدول كاملاً.
- **Invalid = 180 ثانية:** إن لم يُسمع عن مسار طوال هذه المدة يُعلَّم غير صالح ويُعلن بمقياس 16.
- **Holddown = 180 ثانية:** بعد أن يصبح المسار غير صالح، يرفض الراوتر أي تحديث أسوأ للمسار نفسه طوال هذه المدة كي لا يقبل معلومة قديمة تدور في الشبكة.
- **Flush = 240 ثانية:** بعدها يُحذف المسار من الجدول نهائياً (تُحسب من آخر تحديث صالح، فهي أكبر من Invalid).

**آليات منع الحلقات (Loop prevention):**

- **الأفق المنقسم (Split horizon):** لا يعلن الراوتر مساراً عبر الواجهة نفسها التي تعلّمه منها. مفعّل افتراضياً على واجهات Ethernet.
- **التسميم العكسي (Poison reverse):** صورة أقوى من السابقة: يعيد الراوتر إعلان المسار على الواجهة التي تعلّمه منها لكن بمقياس 16، فيقول صراحة «لا تمرّ عبري».
- **تسميم المسار (Route poisoning):** عند سقوط شبكة يعلنها الراوتر فوراً بمقياس 16 بدل انتظار انتهاء المؤقتات.
- **التحديثات المحفَّزة (Triggered updates):** يرسل التغيير فوراً دون انتظار الثلاثين ثانية.

**التلخيص التلقائي (Auto-summary):** عند حدود الشبكات الرئيسية (Classful boundary) يلخص RIP الشبكات الفرعية إلى الشبكة الكاملة من الفئة A أو B أو C. هذا يسبب مشكلة كبيرة مع **الشبكات المتقطعة (Discontiguous networks)**، أي حين تفصل شبكة أخرى بين جزأين من الشبكة الرئيسية نفسها، لذلك يُلغى في RIPv2 بالأمر `no auto-summary`. وسلوكه الافتراضي في RIP يختلف بين إصدارات IOS، فاكتب `no auto-summary` صراحة دائماً وتحقق من النتيجة في `show ip protocols`.

**الأمر `network`** في RIP يقبل **شبكة رئيسية كاملة (Classful)** ولا يقبل wildcard، فكتابة `network 10.1.12.0` تُحوَّل إلى `network 10.0.0.0` وتفعّل RIP على كل الواجهات التي تبدأ بـ 10. أما **`passive-interface`** فيوقف إرسال التحديثات على الواجهة لكنه يبقي شبكتها معلنة ويستمر في استقبال التحديثات عليها. والأمر **`default-information originate`** يجعل الراوتر يعلن مساراً افتراضياً `0.0.0.0/0` لجيرانه، ويُستخدم عادة على راوتر الحافة المتصل بالإنترنت.

**RIPng** هو النسخة الخاصة بـ IPv6 (RFC 2080): يعمل على UDP المنفذ **521**، ويرسل إلى العنوان المتعدد **`FF02::9`**، ويستخدم العنوان المحلي للرابط (Link-local) مصدراً وعنواناً تالياً، ويُفعَّل على الواجهة مباشرة لا بأمر `network`. ويحتفظ بالمقياس نفسه (القفزات وحد 15).

#### مثال عملي

ثلاثة راوترات في سلسلة: R1 (شبكة المستخدمين `192.168.10.0/24` ووصلة إنترنت) ثم R2 ثم R3 (شبكة `192.168.30.0/24`). الوصلات `10.1.12.0/30` و`10.1.23.0/30`.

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

قراءة `[120/2]`: الرقم الأول هو المسافة الإدارية والثاني عدد القفزات. والعمود `00:00:08` هو عمر آخر تحديث؛ إن تجاوز 30 ثانية بكثير فهناك تحديثات تضيع. وإعداد RIPng المقابل لـ IPv6:

```text
R1(config)# ipv6 unicast-routing
R1(config)# ipv6 router rip LAB
R1(config-rtr)# exit
R1(config)# interface GigabitEthernet0/0
R1(config-if)# ipv6 rip LAB enable
R1(config-if)# ipv6 rip LAB default-information originate
```

#### الأخطاء الشائعة

- **ترك Auto-summary مفعلاً** مع شبكات متقطعة فتصل مسارات ملخصة متضاربة من اتجاهين.
- **خلط الإصدارات:** راوتر يرسل v1 وآخر يستقبل v2 فقط، فتُتجاهل التحديثات.
- **كتابة wildcard أو قناع بعد `network`** كما في OSPF؛ RIP لا يقبلهما.
- **جعل واجهة الربط بين الراوترات Passive** فيتوقف الإعلان للجار.
- **الظن أن RIP يختار الطريق الأسرع:** هو يختار الأقل قفزات ولو كان عبر وصلة بطيئة.
- **نسيان `ipv6 unicast-routing`** قبل إعداد RIPng.

#### استكشاف الأعطال

1. `show ip protocols`: تحقق من الإصدار المرسل والمستقبل، ومن الشبكات، والواجهات السلبية، وحالة التلخيص التلقائي.
2. `show ip route rip`: هل تصل المسارات؟ وكم عمرها؟
3. `debug ip rip` في اللاب يُظهر كل تحديث مرسل ومستقبل، ورسائل مثل `ignored v1 packet` عند اختلاف الإصدار.
4. تأكد أن الشبكة ليست على بعد 16 قفزة أو أكثر.
5. إن وُجدت مصادقة فقارن سلسلة المفاتيح (Key chain) ورقم المفتاح ونوع المصادقة على الطرفين.

#### نقاط مهمة للامتحان

هذه النقاط للمقابلات ولفهم الأسئلة المقارنة في ENCOR وليست من أهداف 200-301:

- المسافة الإدارية 120، والمقياس عدد القفزات، والحد 15، و16 تعني غير قابل للوصول.
- المؤقتات: 30 / 180 / 180 / 240.
- RIPv2 يرسل إلى `224.0.0.9` وRIPng إلى `FF02::9`؛ النقل UDP 520 لـ IPv4 وUDP 521 لـ RIPng.
- RIPv1 لا يحمل القناع، وRIPv2 يحمله ويدعم المصادقة.
- `passive-interface` يوقف الإرسال فقط، و`default-information originate` يعلن المسار الافتراضي.

#### أسئلة مراجعة

1. ما الذي تعنيه القيمة 16 في مقياس RIP؟
   <details><summary>الإجابة</summary>أن الشبكة غير قابلة للوصول (Infinity)، فأقصى مسافة صالحة 15 قفزة.</details>
2. ما الفرق بين Split horizon وPoison reverse؟
   <details><summary>الإجابة</summary>الأول يمنع إعلان المسار على الواجهة التي تعلّمه منها، والثاني يعلنه عليها لكن بمقياس 16 ليصرّح بأنه غير صالح عبره.</details>
3. لماذا يسبب Auto-summary مشكلة مع الشبكات المتقطعة؟
   <details><summary>الإجابة</summary>لأن كل راوتر حدودي يعلن الشبكة الرئيسية الكاملة نفسها، فيستقبل الراوتر الوسيط الملخص من اتجاهين ولا يعرف أي جزء يقع في أي اتجاه.</details>
4. ما الذي يحدث لمسار لم يصل عنه تحديث لمدة 180 ثانية؟
   <details><summary>الإجابة</summary>يصبح غير صالح (Invalid) ويُعلن بمقياس 16 ويدخل فترة Holddown، ثم يُحذف عند انقضاء 240 ثانية من آخر تحديث.</details>
5. على أي منفذ وعنوان متعدد يعمل RIPng؟
   <details><summary>الإجابة</summary>UDP المنفذ 521 والعنوان `FF02::9`.</details>
6. هل يمنع `passive-interface` استقبال تحديثات RIP على الواجهة؟
   <details><summary>الإجابة</summary>لا، يمنع الإرسال فقط، وتبقى الواجهة تستقبل التحديثات وتبقى شبكتها معلنة.</details>

#### اللابات وبنك الأسئلة

- [وحدة CCNA 21: RIP وRIPv2 وRIPng](../../../ccna/21-rip-ripv2-ripng/README.md) للشرح الكامل بالإنجليزية.
- [لاب 21-01: أساسيات RIPv2](../../../ccna/21-rip-ripv2-ripng/labs/ccna-lab-21-01-ripv2-basics/README.md).
- [لاب 21-02: مصادقة RIPv2 والمسار الافتراضي وRIPng](../../../ccna/21-rip-ripv2-ripng/labs/ccna-lab-21-02-ripv2-auth-default-ripng/README.md).
- [لاب 21-03: استكشاف أعطال RIP](../../../ccna/21-rip-ripv2-ripng/labs/ccna-lab-21-03-rip-troubleshooting/README.md).
- القسم المرتبط في المنهج الحالي: [3.2.b المسافة الإدارية في قرار التمرير](03-ip-connectivity.md#topic-3.2.b) و[3.1.f المقياس](03-ip-connectivity.md#topic-3.1.f).

<a id="legacy-eigrp-ipv4"></a>
### L2.2 — EIGRP لـ IPv4: خوارزمية DUAL والمقياس والإعداد (EIGRP for IPv4)

#### الشرح

> **من المنهج السابق:** كان إعداد EIGRP لـ IPv4 والتحقق منه واستكشاف أعطاله هدفاً في ICND2 200-105 ومنهج 200-125. لم يعد مطلوباً في 200-301؛ ويقابله اليوم في ENCOR 350-401 هدف «مقارنة EIGRP وOSPF»، أما الإعداد المتقدم ففي ENARSI 300-410.

**EIGRP (Enhanced Interior Gateway Routing Protocol)** بروتوكول توجيه داخلي طورته Cisco، ثم نشرت وصفه في RFC 7868 بصفة معلوماتية. يُصنَّف **متجه مسافة متقدماً (Advanced distance vector)**: فهو مثل متجه المسافة لا يرى خريطة الشبكة كاملة، لكنه يبني علاقات جوار، ويرسل تحديثات جزئية عند التغيير فقط بدل الجدول كاملاً كل ثلاثين ثانية، ويضمن خلو المسارات من الحلقات بخوارزمية **DUAL (Diffusing Update Algorithm)**.

**النقل:** يعمل مباشرة فوق IP برقم البروتوكول **88**، ويرسل إلى العنوان المتعدد **`224.0.0.10`**. ويستخدم بروتوكولاً خاصاً للنقل الموثوق اسمه **RTP (Reliable Transport Protocol)** يضمن وصول رسائل Update وQuery وReply بالتأكيد (Ack). أنواع الرسائل: **Hello** و**Update** و**Query** و**Reply** و**Ack**. مؤقت Hello الافتراضي **5 ثوانٍ** ومؤقت Hold **15 ثانية** على الروابط السريعة، و60 و180 ثانية على روابط NBMA البطيئة (بسرعة T1 أو أقل).

**الجداول الثلاثة:**

1. **جدول الجيران (Neighbor table):** كل جار مع عنوانه وواجهته ومؤقت Hold وقيم RTP.
2. **جدول الطوبولوجيا (Topology table):** كل المسارات المتعلَّمة من كل الجيران مع مقاييسها، لا الأفضل فقط.
3. **جدول التوجيه (Routing table):** يدخله أفضل مسار (أو عدة مسارات للتوزيع).

**مصطلحات DUAL** (أهم ما يُسأل عنه في المقابلات):

- **المسافة المعلنة (Reported distance, RD):** مقياس الجار نفسه إلى الوجهة، كما يعلنه لنا. وتسمى أيضاً Advertised distance.
- **المسافة المُثلى (Feasible distance, FD):** أفضل مقياس لدينا نحن إلى الوجهة، أي RD الجار مضافاً إليه كلفة الرابط إليه.
- **الخلَف (Successor):** الجار الذي يعطي أقل FD؛ مساره هو الذي يدخل جدول التوجيه.
- **الخلَف الممكن (Feasible successor, FS):** جار احتياطي جاهز، وهو الذي يحقق **شرط الإمكانية (Feasibility condition)**: أن تكون **RD الخاصة به أقل تماماً من FD الحالية** للخلَف. معنى الشرط أن الجار أقرب إلى الوجهة منا، فمستحيل أن يمر طريقه عبرنا، وبالتالي لا حلقة. وعند سقوط الخلَف ينتقل الراوتر إلى FS فوراً دون أي حساب أو استعلام.
- إذا سقط الخلَف ولا يوجد FS يدخل المسار حالة **Active** ويرسل الراوتر **Query** لجيرانه وينتظر **Reply**؛ والمسار المستقر حالته **Passive**. وإن تأخرت الردود كثيراً تظهر حالة **SIA (Stuck in active)**.

**المسافة الإدارية:** **90** للمسارات الداخلية (`D`)، و**170** للخارجية المعاد توزيعها (`D EX`)، و**5** للملخصات المحلية نحو Null0.

**المقياس المركب (Composite metric):** يعتمد على قيم K، والافتراضي `K1=1, K2=0, K3=1, K4=0, K5=0`، أي أن الحساب يستخدم **عرض النطاق والتأخير فقط**. الصيغة الكلاسيكية بعد التبسيط:

`metric = 256 × ( 10^7 / أقل عرض نطاق على الطريق بالكيلوبت + مجموع التأخير بالميكروثانية / 10 )`

مع أخذ الجزء الصحيح لكل قسمة. عرض النطاق هو **الأقل** على طول الطريق (عنق الزجاجة)، والتأخير **مجموع** تأخير الواجهات الخارجة على طول الطريق حتى الشبكة الهدف. قيم K يجب أن **تتطابق** بين الجارين وإلا لا تتكون العلاقة. وفي الوضع المسمى (Named mode) يُستخدم افتراضياً **المقياس الواسع (Wide metrics)** بـ 64 بت ليميز الروابط الأسرع من 10 جيجابت، فتظهر أرقام مختلفة عن الصيغة الكلاسيكية.

**شروط الجوار:** رقم **النظام الذاتي (AS)** نفسه، وقيم K نفسها، والشبكة الفرعية نفسها على الرابط، ومصادقة متطابقة إن وُجدت، وأن تكون الواجهة غير Passive. أما المؤقتات فلا يُشترط تطابقها (بخلاف OSPF).

**التوزيع على مسارات غير متساوية (Unequal-cost load balancing):** ميزة ينفرد بها EIGRP بين البروتوكولات الداخلية الشائعة. الأمر `variance N` يجعل الراوتر يستخدم أي مسار **هو FS** ومقياسه **أقل من N × FD** للخلَف، ويوزع الحركة بنسبة عكسية للمقياس.

**الراوتر الطرفي (Stub):** الأمر `eigrp stub` على راوتر الفرع يخبر الجيران أنه ليس طريق عبور، فلا يرسلون إليه Query، وهذا يقلل مشكلة SIA. الافتراضي `eigrp stub connected summary`.

**التلخيص التلقائي:** معطل افتراضياً منذ IOS 15.0(1)M، ويُلخص يدوياً على الواجهة بأمر `ip summary-address eigrp`.

#### مثال عملي

R1 يصل إلى الشبكة `192.168.50.0/24` على R4 بطريقين: عبر R2 (روابط جيجابت كلها) وعبر R3 (الوصلة R1–R3 ضبطت بـ `bandwidth 100000` و`delay 10`، أي 100 ميغابت و100 ميكروثانية). كل واجهات الجيجابت تأخيرها 10 ميكروثانٍ.

| الطريق | أقل BW (kbps) | مجموع التأخير (µs) | المقياس (FD) | RD المعلنة من الجار |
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

RD لـ R3 (3072) أقل من FD الحالية (3328)، فـ R3 **خلَف ممكن**. ونسبة 28672 إلى 3328 تساوي 8.6 تقريباً، فأقل `variance` يُدخل R3 في التوزيع هو **9** (لأن 8 × 3328 = 26624 وهو أقل من 28672).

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

في `(28672/3072)` الرقم الأول FD عبر هذا الجار والثاني RD الخاصة به.

#### الأخطاء الشائعة

- **رقم AS مختلف** على الجارين، أو قيم K مختلفة، فلا يتكون الجوار (رسالة `K-value mismatch`).
- **الخلط بين FD وRD** عند تطبيق شرط الإمكانية؛ المقارنة دائماً: RD الجار مقابل FD الخلَف.
- **ظن أن `variance` يستخدم أي مسار:** المسار يجب أن يكون FS أولاً.
- **تغيير `bandwidth` لتعديل السرعة الفعلية:** الأمر يغير المقياس فقط ولا يغير سرعة المنفذ.
- **وحدة `delay`** في أمر الواجهة بعشرات الميكروثانية، بينما يُعرض التأخير بالميكروثانية في `show interfaces`.

#### استكشاف الأعطال

1. `show ip eigrp neighbors`: غياب الجار يعني مشكلة AS أو K أو شبكة فرعية أو Passive أو ACL تمنع البروتوكول 88.
2. `show ip eigrp interfaces`: هل الواجهة مشاركة في العملية؟
3. `show ip protocols`: رقم AS، وقيم K، والشبكات، و`variance`، والواجهات السلبية.
4. `show ip eigrp topology all-links` لرؤية كل المسارات حتى غير الممكنة منها.
5. رسائل السجل `%DUAL-5-NBRCHANGE` تذكر سبب سقوط الجار، مثل `holding time expired`.

#### نقاط مهمة للامتحان

هذه النقاط للمقابلات ولـ ENCOR وENARSI:

- AD: 90 داخلي، 170 خارجي، 5 ملخص. البروتوكول IP 88 والعنوان `224.0.0.10`.
- شرط الإمكانية: RD للجار أقل تماماً من FD الخلَف.
- القيم الافتراضية `K1=1, K3=1` والبقية صفر: عرض النطاق الأدنى ومجموع التأخير فقط.
- Hello 5 وHold 15 على الروابط السريعة، ولا يُشترط تطابقها.
- `variance` يتيح التوزيع غير المتساوي بين مسارات FS فقط؛ و`eigrp stub` يمنع إرسال Query إلى الفرع.

#### أسئلة مراجعة

1. جار يعلن RD = 4000، وFD الحالية لدينا 3500. هل هو خلَف ممكن؟
   <details><summary>الإجابة</summary>لا، لأن 4000 ليست أقل من 3500، فلا يتحقق شرط الإمكانية.</details>
2. احسب المقياس الكلاسيكي لطريق أقل عرض نطاق فيه 10000 kbps ومجموع تأخيره 1010 µs.
   <details><summary>الإجابة</summary>256 × (10^7 ÷ 10000 + 1010 ÷ 10) = 256 × (1000 + 101) = 281856.</details>
3. ماذا يحدث عند سقوط الخلَف إذا وُجد FS؟ وإذا لم يوجد؟
   <details><summary>الإجابة</summary>مع FS ينتقل الراوتر إليه فوراً دون حساب. بدونه يصبح المسار Active ويرسل Query إلى الجيران وينتظر Reply.</details>
4. ما الفرق بين `D` و`D EX` في جدول التوجيه؟
   <details><summary>الإجابة</summary>`D` مسار EIGRP داخلي بمسافة إدارية 90، و`D EX` مسار خارجي معاد توزيعه بمسافة 170.</details>
5. لماذا يُستخدم `eigrp stub` على راوترات الفروع؟
   <details><summary>الإجابة</summary>ليعلن الفرع أنه ليس طريق عبور، فلا يرسل إليه الجيران Query، مما يقلل نطاق الاستعلامات وخطر SIA.</details>
6. هل يجب أن يتطابق مؤقت Hello بين جاري EIGRP؟
   <details><summary>الإجابة</summary>لا، يمكن أن يختلف، لكن قيم K ورقم AS يجب أن تتطابق.</details>

#### اللابات وبنك الأسئلة

- [وحدة ENCOR 04: EIGRP](../../../ccnp-enterprise/encor/04-eigrp/README.md).
- [لاب ENCOR 04-01: الوضع المسمى وFeasible successor وvariance وstub](../../../ccnp-enterprise/encor/04-eigrp/labs/encor-lab-04-01-eigrp-named-mode-variance-stub/README.md) — المستوى المتوسط.
- [لاب ENARSI 02-01: EIGRP بالوضع المسمى مع المصادقة والتصفية](../../../ccnp-enterprise/enarsi/02-advanced-eigrp/labs/enarsi-lab-02-01-eigrp-named-mode/README.md).
- القسم المرتبط في المنهج الحالي: [3.1.f المقياس](03-ip-connectivity.md#topic-3.1.f) و[3.2.c المقياس في قرار التمرير](03-ip-connectivity.md#topic-3.2.c).

<a id="legacy-eigrp-ipv6"></a>
### L2.3 — EIGRP لـ IPv6 (EIGRP for IPv6)

#### الشرح

> **من المنهج السابق:** كان إعداد EIGRP لـ IPv6 والتحقق منه جزءاً من ICND2 200-105 ومنهج 200-125. خرج من 200-301، وصار التوجيه الديناميكي لـ IPv6 في المنهج الحالي خارج نطاق الإعداد، ويُدرس EIGRP لـ IPv6 اليوم في ENARSI 300-410.

**EIGRP لـ IPv6** (يُكتب أحياناً EIGRPv6) هو البروتوكول نفسه بخوارزمية DUAL والمقياس المركب ومفاهيم Successor وFeasible successor، لكنه يحمل بادئات IPv6. لم يتغير المنطق، بل تغيرت تفاصيل الإعداد والعناوين. الفروق الجوهرية:

| الخاصية | EIGRP لـ IPv4 | EIGRP لـ IPv6 |
|---|---|---|
| العنوان المتعدد | `224.0.0.10` | `FF02::A` |
| مصدر الرسائل والعنوان التالي | عنوان الواجهة | العنوان المحلي للرابط (Link-local) |
| تفعيل الواجهات (كلاسيكي) | أمر `network` | أمر على الواجهة `ipv6 eigrp <AS>` |
| معرّف الراوتر | يُختار تلقائياً من عناوين IPv4 | 32 بت أيضاً؛ يجب ضبطه يدوياً إن لم يوجد أي عنوان IPv4 |
| شرط الشبكة الفرعية للجوار | نعم | لا، الجوار يتم عبر Link-local |
| المسافة الإدارية | 90 / 170 | 90 / 170 |

**معرّف الراوتر (Router ID)** في EIGRP لـ IPv6 ما زال رقماً بطول 32 بت يُكتب بصيغة IPv4. فإن كان الراوتر في شبكة IPv6 خالصة دون أي عنوان IPv4 فعال، فلن تبدأ العملية حتى تضبطه بأمر `eigrp router-id`. وفي الوضع الكلاسيكي على إصدارات IOS الأقدم كانت العملية تُنشأ **في حالة إيقاف (shutdown)**، فيلزم أمر `no shutdown` داخلها؛ وهذا من أشهر أسباب «لا شيء يعمل» في اللابات القديمة.

**الوضعان:**

- **الكلاسيكي:** `ipv6 router eigrp <AS>` ثم على كل واجهة `ipv6 eigrp <AS>`. لا يوجد أمر `network`.
- **المسمى (Named mode):** `router eigrp <NAME>` ثم `address-family ipv6 unicast autonomous-system <AS>`. في هذا الوضع **تُفعَّل كل واجهات IPv6 تلقائياً** فور إنشاء عائلة العناوين، ويُستبعد ما لا تريده بـ `af-interface <if>` ثم `shutdown` أو يُجعل سلبياً بـ `passive-interface`. والميزة الكبرى للوضع المسمى أن IPv4 وIPv6 يعيشان تحت عملية واحدة بإعداد منظم في مكان واحد.

ويبقى شرط تطابق رقم AS وقيم K كما هو. ويلزم قبل كل شيء تفعيل `ipv6 unicast-routing` وإلا لن يوجه الراوتر حزم IPv6 أصلاً.

لماذا Link-local؟ لأن كل واجهة IPv6 تملك عنواناً محلياً للرابط تلقائياً، فيستطيع الجاران التخاطب حتى لو كانت عناوينهما العامة (Global unicast) في شبكات فرعية مختلفة. ولهذا يظهر العنوان التالي في جدول التوجيه بصيغة `FE80::...`، ومن المفيد ضبط Link-local يدوياً بقيم سهلة مثل `FE80::1` و`FE80::2` لتسهيل قراءة المخرجات.

#### مثال عملي

R1 وR2 متصلان عبر `2001:db8:12::/64`، ولدى R2 شبكة `2001:db8:50::/64`. الراوتر R1 لا يملك أي عنوان IPv4.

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

الوضعان متوافقان على الرابط لأن ما يُرسل هو رسائل EIGRP نفسها برقم AS نفسه. التحقق على R1 (مخرجات تمثيلية):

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

المقياس 3072 هنا يتفق مع الصيغة الكلاسيكية: عرض نطاق جيجابت (10) ومجموع تأخير واجهتين جيجابت 20 µs (أي 2)، فيكون 256 × 12 = 3072، وهو الرقم نفسه في مثال L2.2.

أوامر تحقق أخرى: `show ipv6 eigrp topology` و`show ipv6 eigrp interfaces` و`show ipv6 protocols`.

#### الأخطاء الشائعة

- **نسيان `ipv6 unicast-routing`.**
- **عدم ضبط Router ID** على راوتر بلا IPv4، فتبقى العملية متوقفة.
- **نسيان `no shutdown`** داخل العملية الكلاسيكية في الإصدارات التي تنشئها متوقفة.
- **البحث عن أمر `network`** في الوضع الكلاسيكي لـ IPv6؛ التفعيل على الواجهة.
- **الدهشة من تفعيل كل الواجهات** في الوضع المسمى، ونسيان جعل واجهات المستخدمين سلبية.

#### استكشاف الأعطال

1. `show ipv6 protocols`: هل العملية تعمل؟ وما الواجهات المشاركة؟
2. `show ipv6 eigrp interfaces`: الواجهة غير موجودة تعني أن `ipv6 eigrp` لم يُضبط عليها أو أنها مستبعدة في الوضع المسمى.
3. `show ipv6 eigrp neighbors`: إن غاب الجار فقارن رقم AS وقيم K، وتحقق من ACL لـ IPv6 تمنع `FF02::A`.
4. `show ipv6 interface brief`: هل للواجهة عنوان Link-local وحالتها up/up؟
5. `debug eigrp packets hello` في اللاب لرؤية رسائل Hello المرسلة والمستقبلة.

#### نقاط مهمة للامتحان

للمقابلات ولـ ENARSI:

- العنوان المتعدد `FF02::A` والمصدر والعنوان التالي من نوع Link-local.
- Router ID بطول 32 بت ويجب ضبطه إن لم يوجد عنوان IPv4.
- الكلاسيكي يُفعَّل على الواجهة بـ `ipv6 eigrp <AS>`، والمسمى يفعّل كل واجهات IPv6 تلقائياً.
- المسافة الإدارية والمقياس وقواعد DUAL هي نفسها في IPv4.

#### أسئلة مراجعة

1. لماذا يظهر العنوان التالي في مسارات EIGRP لـ IPv6 بصيغة `FE80::`؟
   <details><summary>الإجابة</summary>لأن الجيران يتخاطبون بعناوين Link-local، فيصبح عنوان الجار المحلي للرابط هو العنوان التالي.</details>
2. راوتر IPv6 خالص ضُبط عليه `ipv6 router eigrp 100` ولم يتكون أي جوار. ما أول ما تتحقق منه؟
   <details><summary>الإجابة</summary>وجود Router ID (يدوياً بـ `eigrp router-id`) وأن العملية ليست في حالة shutdown، ثم وجود `ipv6 eigrp 100` على الواجهات.</details>
3. كيف تمنع واجهة من المشاركة في الوضع المسمى لـ IPv6؟
   <details><summary>الإجابة</summary>تحت `af-interface <if>` بأمر `shutdown` لاستبعادها كلياً، أو `passive-interface` لإعلان شبكتها دون جوار.</details>
4. هل يجب أن يكون الجاران في الشبكة الفرعية العامة نفسها؟
   <details><summary>الإجابة</summary>لا، لأن الجوار يقوم عبر Link-local، وإن كان من الممارسات الجيدة توحيد الشبكة على الرابط.</details>
5. ما المسافة الإدارية لمسار EIGRP داخلي في IPv6؟
   <details><summary>الإجابة</summary>90، مثل IPv4، و170 للخارجي.</details>

#### اللابات وبنك الأسئلة

- [وحدة ENARSI 02: EIGRP المتقدم](../../../ccnp-enterprise/enarsi/02-advanced-eigrp/README.md).
- [لاب ENARSI 02-01: EIGRP بالوضع المسمى](../../../ccnp-enterprise/enarsi/02-advanced-eigrp/labs/enarsi-lab-02-01-eigrp-named-mode/README.md).
- [لاب ENCOR 04-01: الوضع المسمى وvariance وstub](../../../ccnp-enterprise/encor/04-eigrp/labs/encor-lab-04-01-eigrp-named-mode-variance-stub/README.md).
- القسم المرتبط في المنهج الحالي: [3.3.b مسار الشبكة الثابت في IPv4 وIPv6](03-ip-connectivity.md#topic-3.3.b).

<a id="legacy-ospf-multiarea"></a>
### L2.4 — OSPFv2 متعدد المناطق (Multi-area OSPFv2)

#### الشرح

> **من المنهج السابق:** كان إعداد OSPFv2 متعدد المناطق لـ IPv4 والتحقق منه هدفاً في ICND2 200-105 ومنهج 200-125. المنهج الحالي 200-301 يقتصر على **منطقة واحدة** (القسم 3.4)، وانتقل التصميم متعدد المناطق وأنواع المناطق إلى ENCOR 350-401 وENARSI 300-410.

في OSPF يملك كل راوتر داخل المنطقة نسخة كاملة من قاعدة بيانات حالة الروابط (LSDB) ويشغّل خوارزمية SPF عليها. هذا ممتاز في الشبكات الصغيرة، لكن عندما يكبر عدد الراوترات والروابط تكبر القاعدة، ويزداد استهلاك الذاكرة والمعالج، وأي رابط يتأرجح في طرف الشبكة يجبر كل الراوترات على إعادة الحساب. الحل هو **التقسيم إلى مناطق (Areas)**: كل منطقة تحتفظ بتفاصيلها لنفسها، وتصل إلى المناطق الأخرى ملخصات فقط.

**القواعد الأساسية للتصميم:**

- **المنطقة 0 (Backbone)** هي العمود الفقري، و**كل منطقة أخرى يجب أن تتصل بها مباشرة**. والحركة بين منطقتين غير صفريتين تمر دائماً عبر المنطقة 0.
- **الراوتر الداخلي (Internal router):** كل واجهاته في منطقة واحدة.
- **راوتر حدود المنطقة (ABR — Area Border Router):** له واجهات في المنطقة 0 ومنطقة أخرى على الأقل، ويحمل قاعدة بيانات لكل منطقة، ويلخص بينها.
- **راوتر حدود النظام الذاتي (ASBR — Autonomous System Boundary Router):** يعيد توزيع مسارات من خارج OSPF، مثل مسار ثابت أو بروتوكول آخر.
- **راوتر العمود الفقري (Backbone router):** له واجهة واحدة على الأقل في المنطقة 0.

**أنواع إعلانات حالة الروابط (LSA types):**

| النوع | الاسم | من ينشئه | مداه | رمزه في الجدول |
|---|---|---|---|---|
| 1 | Router LSA | كل راوتر | داخل المنطقة | `O` |
| 2 | Network LSA | الـ DR على شبكة Broadcast | داخل المنطقة | `O` |
| 3 | Summary LSA | الـ ABR | إلى المناطق الأخرى | `O IA` |
| 4 | ASBR Summary LSA | الـ ABR | يخبر المناطق الأخرى بمكان الـ ASBR | — |
| 5 | AS External LSA | الـ ASBR | كل المناطق العادية | `O E1` / `O E2` |
| 7 | NSSA External LSA | ASBR داخل NSSA | داخل NSSA فقط، ويحوّله الـ ABR إلى نوع 5 | `O N1` / `O N2` |

لاحظ أن الـ LSA من النوع 3 لا يصف طوبولوجيا المنطقة الأخرى، بل يقول فقط «الشبكة X يمكن الوصول إليها عبري بكلفة Y»، فيتصرف OSPF بين المناطق تصرفاً قريباً من متجه المسافة. ولذلك تُعرف المسارات بين المناطق بـ `O IA` (Inter-area).

**المسارات الخارجية:** النوع **E2** (الافتراضي) يحمل كلفة ثابتة يحددها الـ ASBR، افتراضياً **20**، ولا تزيد مهما ابتعدت عن الـ ASBR. أما **E1** فيضيف الكلفة الداخلية حتى الـ ASBR، فيُفضَّل عندما يوجد أكثر من مخرج.

**أنواع المناطق الخاصة** (هدفها تصغير قاعدة البيانات في الأطراف):

| النوع | يمنع | ما يدخل بدلاً منه | الأمر |
|---|---|---|---|
| Stub | النوع 5 (ومعه 4) | مسار افتراضي من النوع 3 | `area 1 stub` على كل راوترات المنطقة |
| Totally stubby (خاص بـ Cisco) | الأنواع 3 و4 و5 | مسار افتراضي واحد فقط | `area 1 stub no-summary` على الـ ABR |
| NSSA | النوع 5، لكنه يسمح بـ ASBR محلي ينشئ النوع 7 | يحوّل الـ ABR النوع 7 إلى 5 | `area 1 nssa` |
| Totally NSSA | الأنواع 3 و4 و5 | مسار افتراضي + النوع 7 المحلي | `area 1 nssa no-summary` على الـ ABR |

علم المنطقة (Stub flag) يُحمل في رسائل Hello، فإن لم تتفق كل راوترات المنطقة على نوعها لا يتكون الجوار. والمنطقة 0 لا يمكن أن تكون Stub.

**التلخيص بين المناطق:** يتم في نقطتين فقط: على الـ **ABR** بأمر `area <id> range` لتلخيص مسارات المنطقة قبل إعلانها للمناطق الأخرى، وعلى الـ **ASBR** بأمر `summary-address` لتلخيص المسارات الخارجية. ولا يمكن التلخيص على راوتر داخلي لأن كل راوترات المنطقة يجب أن تملك قاعدة البيانات نفسها.

**الرابط الافتراضي (Virtual link):** حل مؤقت لمنطقة لا تتصل بالمنطقة 0 مباشرة، أو لمنطقة 0 مقسومة. يُبنى نفق منطقي عبر **منطقة عبور (Transit area)** بين ABR بعيد وABR متصل بالعمود الفقري، بأمر `area <transit> virtual-link <router-id>` على الطرفين. منطقة العبور لا يمكن أن تكون Stub أو NSSA، والرابط يُعتبر جزءاً من المنطقة 0. والتصميم الصحيح يتجنبه، فهو علاج لا تصميم.

#### مثال عملي

R1 راوتر داخلي في المنطقة 1 لديه أربع شبكات `10.1.0.0/24` حتى `10.1.3.0/24` (كلفة كل واجهة 1). R2 هو الـ ABR بين المنطقة 1 والمنطقة 0. R3 في المنطقة 0 وهو ASBR يعيد توزيع مسار ثابت نحو `198.51.100.0/24`. كل الروابط جيجابت؛ ومع عرض النطاق المرجعي الافتراضي 100 ميغابت تكون كلفة كل واجهة 1 (القسمة تعطي 0.1 فتُرفع إلى الحد الأدنى 1).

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

جدول التوجيه في R3 قبل التلخيص ثم بعده (مخرجات تمثيلية):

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

حساب الكلفة 3: من R3 إلى R2 (1)، ثم من R2 إلى R1 (1)، ثم واجهة الشبكة على R1 (1). أما المسار الخارجي على R1 فكلفته 20 رغم أنه على بعد قفزتين من R3، لأنه من النوع E2. وعلى الـ ABR يُضاف تلقائياً مسار إلى `Null0` للملخص لمنع الحلقات. وعرض قاعدة البيانات:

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

لو جُعلت المنطقة 1 من نوع Totally stubby (`area 1 stub` على R1، و`area 1 stub no-summary` على R2) لاختفت أقسام Summary وType-5 من قاعدة R1، ولحل محلها مسار واحد `O*IA 0.0.0.0/0`.

#### الأخطاء الشائعة

- **منطقة غير متصلة بالمنطقة 0**، فلا تصل مساراتها إلى بقية الشبكة.
- **اختلاف نوع المنطقة** بين راوترين (أحدهما `stub` والآخر لا)، فلا يتكون الجوار.
- **محاولة `area range` على راوتر داخلي** أو بمعرّف منطقة خاطئ؛ يجب أن يكون على الـ ABR وبرقم المنطقة التي تقع فيها الشبكات.
- **نسيان `subnets`** في `redistribute` على إصدارات IOS الكلاسيكية، فتُعاد الشبكات الرئيسية فقط.
- **الظن أن E2 يعكس المسافة الحقيقية** إلى الوجهة.

#### استكشاف الأعطال

1. `show ip ospf`: هل يرى الراوتر نفسه ABR أو ASBR؟ وكم منطقة لديه، وما نوع كل منها؟
2. `show ip ospf interface brief`: هل كل واجهة في المنطقة المقصودة؟
3. `show ip ospf neighbor`: الجوار المفقود بين منطقتين مختلفتين على الرابط نفسه دليل على خطأ في رقم المنطقة.
4. `show ip ospf database summary` و`database external` لتتبع النوعين 3 و5.
5. `show ip ospf border-routers` لرؤية الـ ABR والـ ASBR المعروفين.

#### نقاط مهمة للامتحان

لـ ENCOR وENARSI وللمقابلات:

- كل منطقة يجب أن تتصل بالمنطقة 0، والتلخيص على الـ ABR والـ ASBR فقط.
- LSA: 1 Router، 2 Network، 3 Summary، 4 ASBR Summary، 5 External، 7 NSSA External.
- Stub يمنع 5، وTotally stubby يمنع 3 و4 و5، وNSSA يسمح بالنوع 7 الذي يتحول إلى 5 عند الـ ABR.
- E2 هو الافتراضي بكلفة 20 ثابتة، وE1 يضيف الكلفة الداخلية.
- الرابط الافتراضي يعبر منطقة عادية فقط، ولا يعبر Stub أو NSSA.

#### أسئلة مراجعة

1. أي نوع LSA يحمل المسارات بين المناطق؟ ومن ينشئه؟
   <details><summary>الإجابة</summary>النوع 3 (Summary LSA)، وينشئه الـ ABR.</details>
2. ما الفرق بين Stub وTotally stubby؟
   <details><summary>الإجابة</summary>الأول يمنع الإعلانات الخارجية (5 و4) ويقبل النوع 3 مع مسار افتراضي، والثاني يمنع 3 و4 و5 ولا يدخله إلا مسار افتراضي واحد.</details>
3. منطقة فرعية تحتاج إلى ASBR محلي لكنك تريد منع النوع 5. ما النوع المناسب؟
   <details><summary>الإجابة</summary>NSSA، فيعلن الـ ASBR المحلي مساراته بالنوع 7 ويحولها الـ ABR إلى النوع 5 للمناطق الأخرى.</details>
4. لماذا تبقى كلفة مسار O E2 ثابتة على كل الراوترات؟
   <details><summary>الإجابة</summary>لأن E2 لا يضيف الكلفة الداخلية حتى الـ ASBR، فتبقى قيمة الـ ASBR (افتراضياً 20) كما هي.</details>
5. ما الأمر الذي يلخص الشبكات `10.1.0.0/24` حتى `10.1.3.0/24` من المنطقة 1 على الـ ABR؟
   <details><summary>الإجابة</summary>`area 1 range 10.1.0.0 255.255.252.0`.</details>
6. متى تحتاج إلى Virtual link؟
   <details><summary>الإجابة</summary>عندما توجد منطقة غير متصلة مباشرة بالمنطقة 0، أو عندما تنقسم المنطقة 0، فيُبنى رابط منطقي عبر منطقة عبور عادية.</details>

#### اللابات وبنك الأسئلة

- [وحدة ENCOR 03: OSPF المتقدم](../../../ccnp-enterprise/encor/03-ospf-advanced/README.md).
- [لاب ENCOR 03-01: OSPF متعدد المناطق مع Totally stubby وNSSA](../../../ccnp-enterprise/encor/03-ospf-advanced/labs/encor-lab-03-01-multi-area-ospf-stub-nssa/README.md).
- [لاب ENARSI 01-01: استكشاف أعطال OSPF متعدد المناطق](../../../ccnp-enterprise/enarsi/01-advanced-ospf/labs/enarsi-lab-01-01-ospf-troubleshooting/README.md).
- [وحدة CCNA 10: OSPF](../../../ccna/10-ospf/README.md).
- القسم المرتبط في المنهج الحالي: [3.4.a علاقات الجوار في OSPFv2](03-ip-connectivity.md#topic-3.4.a) و[3.4.d معرّف الراوتر](03-ip-connectivity.md#topic-3.4.d).

<a id="legacy-ospfv3"></a>
### L2.5 — OSPFv3 لـ IPv6 (OSPFv3 for IPv6)

#### الشرح

> **من المنهج السابق:** كان إعداد OSPFv3 لـ IPv6 (منطقة واحدة ومتعدد المناطق) والتحقق منه ضمن ICND2 200-105 ومنهج 200-125. لا يطلب 200-301 إعداد أي بروتوكول ديناميكي لـ IPv6، ويُدرس OSPFv3 اليوم في ENARSI 300-410.

**OSPFv3** (RFC 5340) هو إعادة كتابة لـ OSPF ليعمل مع IPv6. المفاهيم نفسها لم تتغير: حالة الروابط، والمناطق، وDR/BDR، وخوارزمية SPF، والكلفة المبنية على عرض النطاق المرجعي، والمسافة الإدارية 110، وأنواع الرسائل الخمسة. التغيير الأهم أن **العناوين فُصلت عن الطوبولوجيا**: في OSPFv2 يحمل الـ LSA من النوع 1 و2 عناوين الشبكات، أما في OSPFv3 فهذان النوعان يصفان الروابط والجيران فقط، وانتقلت البادئات إلى أنواع جديدة.

**الفروق الرئيسية بين OSPFv2 وOSPFv3:**

| الخاصية | OSPFv2 | OSPFv3 |
|---|---|---|
| العائلة | IPv4 | IPv6 (وIPv4 أيضاً في وضع Address families) |
| النقل | IP البروتوكول 89 | IPv6 Next Header 89 |
| العناوين المتعددة | `224.0.0.5` و`224.0.0.6` | `FF02::5` و`FF02::6` |
| مصدر الرسائل | عنوان الواجهة | Link-local |
| التفعيل | `network` أو أمر الواجهة | أمر على الواجهة فقط |
| Router ID | 32 بت | 32 بت أيضاً، ويُضبط يدوياً إن لم يوجد IPv4 |
| المصادقة | داخل OSPF (نص أو MD5 أو SHA) | عبر IPsec (AH أو ESP) |
| أكثر من عملية على الرابط | لا | نعم، بحقل Instance ID |
| أنواع LSA الجديدة | — | النوع 8 Link LSA، والنوع 9 Intra-Area-Prefix LSA |

**Link LSA (النوع 8)** لا يخرج من الرابط، ويخبر الجيران بعنوان Link-local الخاص بالراوتر وبادئات IPv6 على هذا الرابط. و**Intra-Area-Prefix LSA (النوع 9)** يحمل البادئات داخل المنطقة، وهو الذي حل محل جزء العناوين في النوعين 1 و2. أما النوع 3 فاسمه في OSPFv3 Inter-Area-Prefix، والنوع 4 Inter-Area-Router. والجوار يقوم عبر Link-local، فلا يُشترط أن تكون عناوين الطرفين العامة في الشبكة الفرعية نفسها (بخلاف OSPFv2 على شبكات Broadcast).

**طريقتا الإعداد:**

- **الطريقة التقليدية:** `ipv6 router ospf <pid>` للإعدادات العامة، ثم على الواجهة `ipv6 ospf <pid> area <id>`.
- **طريقة عائلات العناوين (Address families):** `router ospfv3 <pid>` ثم `address-family ipv6 unicast`، وعلى الواجهة `ospfv3 <pid> ipv6 area <id>`. وتتيح الطريقة نفسها تشغيل IPv4 فوق OSPFv3.

شروط الجوار هي نفسها تقريباً: رقم المنطقة، ومؤقتا Hello وDead (10 و40 على Ethernet)، ونوع المنطقة، وRouter ID مختلف، وMTU متطابق، وتطابق Instance ID.

#### مثال عملي

R1 وR2 على الرابط `2001:db8:12::/64`، وR1 لديه شبكة المستخدمين `2001:db8:10::/64`. R1 بلا IPv4، فيلزم ضبط Router ID.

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

لاحظ أن عمود `Address` في OSPFv2 استُبدل هنا بعمود `Interface ID` (معرّف الواجهة لدى الجار)، وأن العنوان التالي Link-local. والكلفة 2 هي كلفة رابط R2 نحو R1 (1) زائد كلفة واجهة الشبكة على R1 (1).

#### الأخطاء الشائعة

- **نسيان `ipv6 unicast-routing`**، أو عدم ضبط Router ID على راوتر IPv6 خالص فلا تبدأ العملية.
- **البحث عن أمر `network`** في OSPFv3؛ التفعيل يتم على الواجهة.
- **الخلط بين `ipv6 ospf 1 area 0`** وأوامر الطريقة الحديثة `ospfv3 1 ipv6 area 0` على الراوتر نفسه.
- **اختلاف المنطقة أو المؤقتات** كما في OSPFv2.
- **توقع ظهور البادئات في Router LSA** عند قراءة قاعدة البيانات، بينما هي في النوع 9.

#### استكشاف الأعطال

1. `show ipv6 protocols` و`show ipv6 ospf`: هل العملية تعمل؟ وما Router ID؟
2. `show ipv6 ospf interface brief`: هل الواجهات في العملية والمنطقة الصحيحتين؟
3. `show ipv6 ospf neighbor`: الحالة وتوقفها (ExStart يشير إلى MTU كما في OSPFv2).
4. `show ipv6 ospf database` لرؤية أنواع LSA ومنها Link وIntra-Area-Prefix.
5. تأكد من عدم وجود ACL لـ IPv6 تمنع `FF02::5` و`FF02::6` أو Next Header 89.

#### نقاط مهمة للامتحان

لـ ENARSI وللمقابلات:

- `FF02::5` لكل راوترات OSPFv3 و`FF02::6` للـ DR والـ BDR، والمصدر Link-local.
- Router ID بطول 32 بت ويُضبط يدوياً عند غياب IPv4.
- التفعيل على الواجهة بـ `ipv6 ospf <pid> area <id>`، ولا يوجد `network`.
- النوعان الجديدان: 8 (Link) و9 (Intra-Area-Prefix)، والمصادقة عبر IPsec.
- المسافة الإدارية 110 والكلفة وحالات الجوار مثل OSPFv2.

#### أسئلة مراجعة

1. ما الذي تغير في محتوى Router LSA بين OSPFv2 وOSPFv3؟
   <details><summary>الإجابة</summary>في OSPFv3 لم يعد يحمل عناوين الشبكات، بل يصف الروابط والجيران فقط، وانتقلت البادئات إلى Intra-Area-Prefix LSA (النوع 9).</details>
2. على أي عنوان متعدد يرسل الـ DROTHER تحديثاته إلى الـ DR في OSPFv3؟
   <details><summary>الإجابة</summary>`FF02::6`.</details>
3. لماذا لا تبدأ عملية OSPFv3 على راوتر لا يحمل أي عنوان IPv4؟
   <details><summary>الإجابة</summary>لأنها تحتاج إلى Router ID بطول 32 بت، ولا يوجد عنوان IPv4 تأخذه تلقائياً، فيجب ضبطه بـ `router-id`.</details>
4. ما فائدة حقل Instance ID؟
   <details><summary>الإجابة</summary>يسمح بتشغيل أكثر من نسخة OSPFv3 على الرابط نفسه، ويجب أن يتطابق بين الجارين.</details>
5. كيف تُفعّل OSPFv3 على واجهة في المنطقة 0 بالطريقة التقليدية؟
   <details><summary>الإجابة</summary>بالأمر `ipv6 ospf 1 area 0` على الواجهة.</details>

#### اللابات وبنك الأسئلة

- [لاب CCNA 10-02: نوع الشبكة نقطة إلى نقطة وOSPFv3](../../../ccna/10-ospf/labs/ccna-lab-10-02-ospf-p2p-and-ospfv3/README.md).
- [وحدة ENARSI 01: OSPF المتقدم](../../../ccnp-enterprise/enarsi/01-advanced-ospf/README.md).
- [لاب ENCOR 03-01: OSPF متعدد المناطق](../../../ccnp-enterprise/encor/03-ospf-advanced/labs/encor-lab-03-01-multi-area-ospf-stub-nssa/README.md).
- القسم المرتبط في المنهج الحالي: [3.4.b نوع الشبكة نقطة إلى نقطة](03-ip-connectivity.md#topic-3.4.b) و[3.4.c انتخاب DR/BDR](03-ip-connectivity.md#topic-3.4.c).

<a id="legacy-ebgp-single-homed"></a>
### L2.6 — eBGP لاتصال فرع بمزود واحد (eBGP single-homed)

#### الشرح

> **من المنهج السابق:** كان هدف «إعداد اتصال فرع بمزود واحد عبر eBGP لـ IPv4 والتحقق منه واستكشاف أعطاله، مقتصراً على تكوين الجوار وإعلان المسارات بأمر `network`» ضمن ICND2 200-105 ومنهج 200-125. خرج من 200-301 تماماً، ويُدرس BGP اليوم في ENCOR 350-401 (eBGP وأساسيات اختيار المسار) وفي ENARSI 300-410 (السياسات والتصفية).

**BGP (Border Gateway Protocol)**، والإصدار المستخدم هو **BGP-4** (RFC 4271)، هو البروتوكول الذي يربط **الأنظمة الذاتية (Autonomous Systems)** على الإنترنت. النظام الذاتي مجموعة شبكات تحت إدارة واحدة وسياسة توجيه واحدة، ويُعرَّف بـ **رقم نظام ذاتي (ASN)**. الأرقام العامة يوزعها سجل الإنترنت الإقليمي، والمدى **64512–65534** مخصص للاستخدام الخاص (وهناك مدى خاص أيضاً في الأرقام ذات 32 بت). يُسمى BGP بين نظامين مختلفين **eBGP (External BGP)**، وداخل النظام نفسه **iBGP (Internal BGP)**.

**ما الذي يميز BGP عن بروتوكولات التوجيه الداخلية؟**

- **متجه المسار (Path vector):** لا يحسب «أقصر طريق» بمقياس واحد، بل يحمل مع كل بادئة قائمة الأنظمة الذاتية التي عبرتها (**AS_PATH**)، ويختار بناءً على **سمات (Attributes)** وسياسات. ووجود رقم النظام نفسه داخل AS_PATH الواردة يعني حلقة فيُرفض المسار.
- **لا يكتشف جيرانه تلقائياً:** يُعرَّف كل جار يدوياً بأمر `neighbor`.
- **يعمل فوق TCP المنفذ 179**، فالموثوقية من TCP، والتحديثات تُرسل مرة واحدة ثم عند التغيير فقط، مع رسائل **Keepalive** كل 60 ثانية افتراضياً و**Hold time** 180 ثانية.
- **المسافة الإدارية:** **20** لمسارات eBGP و**200** لمسارات iBGP.

**رسائل BGP:** Open (فتح الجلسة والتفاوض على ASN وHold time وRouter ID)، وUpdate (إعلان البادئات أو سحبها)، وKeepalive، وNotification (إغلاق الجلسة بسبب خطأ). **حالات الجلسة:** Idle ثم Connect ثم Active ثم OpenSent ثم OpenConfirm ثم **Established**. وحالة **Active** رغم اسمها تعني أن الراوتر يحاول ولا ينجح في إقامة اتصال TCP.

**الاتصال بمزود واحد (Single-homed):** للفرع أو الشركة وصلة واحدة بمزود واحد. في أبسط صورة يكفي مسار افتراضي ثابت، لكن BGP يُستخدم عندما تملك الشركة كتلة عناوين تريد إعلانها للمزود ديناميكياً، أو عندما يشترط المزود ذلك، أو تحضيراً للانتقال لاحقاً إلى عدة مزودين. يرسل المزود للعميل عادة مساراً افتراضياً فقط، ويعلن العميل بادئاته.

**دلالة الأمر `network` في BGP** (وهي نقطة تخطئ فيها الأغلبية): في OSPF وEIGRP يعني الأمر «فعّل البروتوكول على الواجهات المطابقة»، أما في BGP فيعني «**أعلن هذه البادئة إن وُجدت مطابقة تماماً في جدول التوجيه**». فإذا كتبت `network 198.51.100.0 mask 255.255.255.0` ولم يكن في جدول التوجيه مسار `198.51.100.0/24` بالقناع نفسه تماماً (متصل أو ثابت أو من IGP)، فلن يُعلن شيء. ولذلك يُضاف عادة مسار ثابت إلى `Null0` يضمن بقاء البادئة. وإن حُذفت كلمة `mask` يُفترض القناع الكامل للفئة (Classful).

**نظرة على السمات (Path attributes):**

| الفئة | أمثلة | المعنى |
|---|---|---|
| معروفة وإلزامية (Well-known mandatory) | `ORIGIN`، `AS_PATH`، `NEXT_HOP` | يجب أن تحملها كل تحديثات Update |
| معروفة واختيارية الإرسال (Well-known discretionary) | `LOCAL_PREF`، `ATOMIC_AGGREGATE` | يفهمها الجميع لكن لا يلزم إرسالها؛ `LOCAL_PREF` داخل النظام فقط |
| اختيارية عابرة (Optional transitive) | `COMMUNITY`، `AGGREGATOR` | تمرر حتى لو لم يفهمها الراوتر |
| اختيارية غير عابرة (Optional non-transitive) | `MULTI_EXIT_DISC` (MED) | لا تمرر إلى نظام ثالث |

و**Weight** قيمة خاصة بـ Cisco محلية على الراوتر وليست سمة تُرسل. في eBGP يكون `NEXT_HOP` هو عنوان الجار، وتُضاف رقم النظام الذاتي للمرسل إلى بداية AS_PATH. ورمز **ORIGIN**: `i` للبادئات التي دخلت بأمر `network`، و`?` (Incomplete) لما دخل بإعادة التوزيع، و`e` من بروتوكول EGP القديم.

#### مثال عملي

الفرع R1 في AS 65010 يملك البادئة `198.51.100.0/24`، والمزود ISP في AS 65020. الوصلة `203.0.113.0/30`: R1 على `.1` وISP على `.2`.

```text
R1(config)# ip route 198.51.100.0 255.255.255.0 Null0
R1(config)# router bgp 65010
R1(config-router)# bgp router-id 10.0.0.1
R1(config-router)# bgp log-neighbor-changes
R1(config-router)# neighbor 203.0.113.2 remote-as 65020
R1(config-router)# neighbor 203.0.113.2 description ISP-uplink
R1(config-router)# network 198.51.100.0 mask 255.255.255.0
%BGP-5-ADJCHANGE: neighbor 203.0.113.2 Up

ISP(config)# router bgp 65020
ISP(config-router)# neighbor 203.0.113.1 remote-as 65010
ISP(config-router)# neighbor 203.0.113.1 default-originate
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

**قراءة `show ip bgp summary`:** أهم عمود هو الأخير `State/PfxRcd`: إن ظهر **رقم** فالجلسة Established وهذا عدد البادئات المستلمة من الجار (هنا 1، أي المسار الافتراضي). وإن ظهرت كلمة مثل `Active` أو `Idle` فالجلسة لم تقم. و`Up/Down` مدة بقاء الجلسة في حالتها الحالية، و`V` إصدار BGP، و`AS` رقم نظام الجار كما ضبطناه.

**قراءة `show ip bgp`:** الرمز `*` يعني مساراً صالحاً و`>` أفضل مسار يُرسل إلى جدول التوجيه. `Next Hop` بقيمة `0.0.0.0` تعني أن البادئة محلية من هذا الراوتر، ولذلك Weight لها 32768 (القيمة الافتراضية للمسارات المحلية على Cisco). عمود `Path` يعرض AS_PATH ثم رمز ORIGIN: المسار الافتراضي جاء من AS 65020 ومصدره `i`، والبادئة المحلية بلا أي AS لأنها نشأت هنا.

#### الأخطاء الشائعة

- **رقم `remote-as` خاطئ:** فتصل رسالة Open برقم غير متوقع ويغلق الراوتر الجلسة برسالة Notification (`bad remote-as`).
- **عنوان الجار ليس عنوان الواجهة المباشرة:** جلسة eBGP افتراضياً تحتاج جاراً على بعد قفزة واحدة (TTL = 1).
- **`network` دون مسار مطابق تماماً** في جدول التوجيه، أو بقناع مختلف، فلا تُعلن البادئة.
- **قائمة ACL تمنع TCP 179** على الواجهة نحو المزود.
- **فهم `Active` على أنها جلسة نشطة** وهي في الحقيقة فشل في الاتصال.

#### استكشاف الأعطال

1. `show ip bgp summary`: ما حالة الجلسة؟ رقم = تعمل، كلمة = لا تعمل.
2. `ping 203.0.113.2` للتحقق من الوصول على الطبقة الثالثة، ثم فحص ACL على TCP 179.
3. `show ip bgp neighbors 203.0.113.2`: الحالة، وسبب آخر إغلاق (`Last reset`)، وأرقام AS المتبادلة.
4. `show ip bgp neighbors 203.0.113.2 advertised-routes` لمعرفة ما نعلنه فعلاً، و`show ip route 198.51.100.0 255.255.255.0` للتأكد من وجود المطابقة الدقيقة.
5. `clear ip bgp 203.0.113.2 soft` بعد تعديل السياسات، لتطبيقها دون إسقاط الجلسة.

#### نقاط مهمة للامتحان

لـ ENCOR وENARSI وللمقابلات:

- BGP يعمل فوق TCP 179، وهو بروتوكول متجه مسار، وAD لـ eBGP 20 ولـ iBGP 200.
- الجيران يُعرّفون يدوياً بـ `neighbor <ip> remote-as <asn>`، والمدى الخاص 64512–65534.
- `network` في BGP يعلن بادئة موجودة **بالضبط** في جدول التوجيه ولا يفعّل البروتوكول على الواجهات.
- السمات الإلزامية: ORIGIN وAS_PATH وNEXT_HOP؛ وWeight محلية خاصة بـ Cisco.
- عمود `State/PfxRcd`: رقم يعني Established، و`Active` يعني فشل الاتصال.

#### أسئلة مراجعة

1. ما الذي يعنيه ظهور `Idle` في عمود `State/PfxRcd`؟
   <details><summary>الإجابة</summary>أن الجلسة غير قائمة، والراوتر لا يحاول حالياً الاتصال بالجار (أو أن الجار متوقف إدارياً).</details>
2. لماذا لا تُعلن البادئة رغم كتابة `network 198.51.100.0 mask 255.255.255.0`؟
   <details><summary>الإجابة</summary>لأن جدول التوجيه لا يحتوي مساراً بالبادئة والقناع نفسيهما تماماً؛ والحل مسار ثابت إلى Null0 أو وجود الشبكة متصلة.</details>
3. ما المسافة الإدارية لمسار تعلّمه R1 من المزود عبر eBGP؟
   <details><summary>الإجابة</summary>20.</details>
4. لماذا تظهر القيمة 32768 في عمود Weight للبادئة المحلية؟
   <details><summary>الإجابة</summary>لأن Cisco تعطي المسارات التي ينشئها الراوتر محلياً Weight افتراضية قدرها 32768، ولما تعلّمه من الجيران 0.</details>
5. ماذا يعني الرمز `i` في نهاية عمود Path؟
   <details><summary>الإجابة</summary>أن ORIGIN هي IGP، أي أن البادئة دخلت BGP بأمر `network`.</details>
6. ما الذي يجعل BGP يكتشف الحلقات بين الأنظمة الذاتية؟
   <details><summary>الإجابة</summary>سمة AS_PATH: إذا وجد الراوتر رقم نظامه داخلها رفض المسار.</details>

#### اللابات وبنك الأسئلة

- [وحدة ENCOR 05: BGP](../../../ccnp-enterprise/encor/05-bgp/README.md).
- [لاب ENCOR 05-01: eBGP متعدد المزودين وiBGP واختيار المسار](../../../ccnp-enterprise/encor/05-bgp/labs/encor-lab-05-01-ebgp-ibgp-path-selection/README.md) — يبدأ بالجلسة الأساسية ثم يتوسع.
- [لاب ENARSI 03-01: اختيار المسار في BGP](../../../ccnp-enterprise/enarsi/03-bgp-policy-and-path-selection/labs/enarsi-lab-03-01-bgp-path-selection/README.md).
- القسم المرتبط في المنهج الحالي: [3.3.a المسار الافتراضي الثابت](03-ip-connectivity.md#topic-3.3.a) و[3.1.e المسافة الإدارية](03-ip-connectivity.md#topic-3.1.e).

<a id="legacy-routing-protocols-compare"></a>
### L2.7 — مقارنة بروتوكولات التوجيه ومفاهيم إعادة التوزيع (Routing protocol comparison and redistribution concepts)

#### الشرح

> **من المنهج السابق:** كانت مقارنة بروتوكولات متجه المسافة وحالة الروابط، والداخلية والخارجية، ضمن مناهج CCNA السابقة (ومنها 200-125). لا يطلب 200-301 هذه المقارنة صراحة، لكنه يعتمد عليها ضمنياً في المسافة الإدارية والمقياس (القسمان 3.1 و3.2)؛ ومقارنة EIGRP وOSPF هدف صريح في ENCOR 350-401، وإعادة التوزيع في ENARSI 300-410.

**تصنيف حسب النطاق:** **بروتوكولات البوابة الداخلية (IGP)** تعمل داخل نظام ذاتي واحد ويهمها الوصول السريع إلى أفضل مسار: RIP وEIGRP وOSPF وIS-IS. و**بروتوكول البوابة الخارجية (EGP)** يعمل بين الأنظمة الذاتية ويهمه تطبيق السياسات والاستقرار: BGP هو الوحيد المستخدم اليوم.

**تصنيف حسب الخوارزمية:**

- **متجه المسافة (Distance vector):** الراوتر يعرف «المسافة» و«الاتجاه» (أي الجار) فقط، ويثق بما يعلنه جيرانه. التقليدي منه (RIP) يرسل الجدول كله دورياً ويتقارب ببطء، ويحتاج آليات مثل Split horizon وHolddown لتجنب الحلقات.
- **متجه المسافة المتقدم (Advanced distance vector):** EIGRP يحتفظ بطبيعة متجه المسافة لكنه يبني جواراً ويرسل تحديثات جزئية ويضمن خلو الحلقات بـ DUAL، فيتقارب بسرعة كبيرة إن وُجد Feasible successor.
- **حالة الروابط (Link state):** OSPF وIS-IS. كل راوتر يملك خريطة كاملة للمنطقة ويحسب أقصر طريق بنفسه بخوارزمية Dijkstra. تقارب سريع واستهلاك أعلى للذاكرة والمعالج، ولذلك تُقسَّم الشبكات الكبيرة إلى مناطق.
- **متجه المسار (Path vector):** BGP. يحمل المسار الكامل بالأنظمة الذاتية ويختار بالسياسات، وتقاربه بطيء عمداً لصالح استقرار الإنترنت.

**Classful مقابل Classless:** البروتوكول **Classful** لا يحمل قناع الشبكة في تحديثاته، فيفترض القناع من فئة العنوان أو من قناع الواجهة؛ لذلك لا يدعم VLSM ولا الشبكات المتقطعة. ومن أمثلته RIPv1 وIGRP (بروتوكول قديم من Cisco حل محله EIGRP). أما **Classless** فيحمل القناع ويدعم VLSM وCIDR: RIPv2 وEIGRP وOSPF وIS-IS وBGP-4.

**التقارب (Convergence):** هو الزمن حتى تتفق كل الراوترات على الطوبولوجيا الجديدة بعد تغيير. وتختلف البروتوكولات كثيراً فيه، كما في الجدول.

| الخاصية | RIPv2 | EIGRP | OSPF | IS-IS | BGP |
|---|---|---|---|---|---|
| النوع | متجه مسافة | متجه مسافة متقدم | حالة روابط | حالة روابط | متجه مسار |
| داخلي/خارجي | IGP | IGP | IGP | IGP | EGP |
| المعيار | مفتوح | من Cisco، منشور في RFC 7868 | مفتوح | مفتوح (ISO ثم IETF) | مفتوح |
| المقياس | عدد القفزات | مركب: عرض النطاق والتأخير | كلفة من عرض النطاق | قيمة لكل واجهة، افتراضياً 10 | سمات وسياسات |
| المسافة الإدارية | 120 | 90 داخلي، 170 خارجي | 110 | 115 | 20 eBGP، 200 iBGP |
| النقل | UDP 520 | IP 88 | IP 89 | مباشرة فوق الطبقة الثانية | TCP 179 |
| التحديثات | الجدول كاملاً كل 30 ث | جزئية عند التغيير | LSA عند التغيير مع تحديث دوري كل 30 دقيقة | LSP عند التغيير | تزايدية عند التغيير |
| التقارب | بطيء | سريع جداً مع FS | سريع | سريع | بطيء عمداً |
| الحجم المناسب | صغير (15 قفزة) | متوسط إلى كبير | كبير بالمناطق | كبير جداً (مزودو الخدمة) | الإنترنت |
| التوزيع على مسارات غير متساوية | لا | نعم (`variance`) | لا | لا | لا (افتراضياً) |

**إعادة التوزيع (Redistribution):** حين تعمل في الشبكة نفسها عدة بروتوكولات (بعد اندماج شركتين مثلاً، أو مع مسارات ثابتة نحو الإنترنت)، يُستخدم الأمر `redistribute` على راوتر يعمل بالبروتوكولين لنقل المسارات من أحدهما إلى الآخر. أهم المفاهيم:

- **المقياس البذري (Seed metric):** المقاييس غير قابلة للتحويل بين البروتوكولات (لا يمكن تحويل كلفة OSPF إلى عدد قفزات)، فيُحدد مقياس ابتدائي للمسارات الداخلة. **RIP وEIGRP** يعتبران المسار المستقبل من بروتوكول توجيه آخر غير قابل للوصول إن لم يُحدد مقياس صريح، لذلك يجب كتابة `metric` في الأمر أو `default-metric`. أما **OSPF** فيعطيها افتراضياً كلفة 20 بنوع E2.
- **المسافة الإدارية بعد التوزيع:** المسار المعاد توزيعه يحمل AD البروتوكول المستقبل للخارجي، مثل 170 لـ EIGRP External.
- **خطر الحلقات وعدم المثالية:** في **إعادة التوزيع المتبادلة (Mutual redistribution)** على أكثر من نقطة، قد يعود المسار إلى البروتوكول الأصلي عبر النقطة الأخرى، فتنشأ حلقات أو مسارات غير مثالية. الحلول: **وسوم المسارات (Route tags)** مع خرائط المسار (Route maps) لمنع إعادة ما خرج، أو تعديل المسافة الإدارية، أو التصفية.

#### مثال عملي

راوتر حدودي R2 يعمل بـ EIGRP AS 100 نحو الفروع وOSPF 1 نحو المركز، ويعيد التوزيع في الاتجاهين:

```text
R2(config)# router ospf 1
R2(config-router)# redistribute eigrp 100 subnets
R2(config-router)# exit
R2(config)# router eigrp 100
R2(config-router)# redistribute ospf 1 metric 100000 10 255 1 1500
```

القيم الخمس بعد `metric` في EIGRP بالترتيب: عرض النطاق بالكيلوبت (100000)، والتأخير بعشرات الميكروثانية (10، أي 100 µs)، والموثوقية (255 من 255)، والحمل (1 من 255)، والـ MTU (1500). ومع قيم K الافتراضية لا يدخل الحساب إلا عرض النطاق والتأخير.

النتيجة على راوتر فرع في EIGRP (مخرجات تمثيلية):

```text
Branch# show ip route | include EX
D EX     172.16.0.0/16 [170/28416] via 10.1.24.2, 00:01:12, GigabitEthernet0/0
```

التحقق من المقياس 28416 ببايثون: R2 يعلن المسار بالمقياس البذري كما هو (عرض نطاق 100000 kbps وتأخير 100 µs)، وراوتر الفرع يضيف تأخير واجهته الجيجابت نحو R2 (10 µs). أما عرض النطاق الأدنى فيبقى 100000 لأن الجيجابت أسرع:

```python
seed_bw_kbps, seed_delay_us, branch_if_delay_us = 100_000, 100, 10
print(256 * (10**7 // seed_bw_kbps + (seed_delay_us + branch_if_delay_us) // 10))
# 256 * (100 + 11) = 28416
```

هذا تمرين جيد على الدقة: لا تثق بأي رقم مقياس في المخرجات قبل أن تعيد حسابه من عرض النطاق الأدنى ومجموع التأخير الفعليين على الطريق. وعلى راوتر في OSPF ستظهر مسارات EIGRP بصيغة `O E2 ... [110/20]`.

#### الأخطاء الشائعة

- **نسيان المقياس البذري** عند التوزيع إلى RIP أو EIGRP، فلا تظهر المسارات أبداً.
- **نسيان `subnets`** عند التوزيع إلى OSPF على IOS الكلاسيكي.
- **إعادة توزيع متبادلة على نقطتين دون وسوم أو تصفية**، فتنشأ حلقات.
- **الخلط بين «الأسرع تقارباً» و«الأفضل»:** اختيار البروتوكول يعتمد على الحجم والمعايير والفريق والتصميم.
- **ظن أن AD تقارن مقاييس بروتوكولات مختلفة:** AD تختار بين مصادر مختلفة للبادئة نفسها فقط، ولا معنى لمقارنة مقياس EIGRP بكلفة OSPF.

#### استكشاف الأعطال

1. `show ip protocols` على راوتر التوزيع: تأكد من أسطر `Redistributing` ومن المقياس الافتراضي.
2. `show ip route <prefix>` على الطرفين: ما مصدر المسار، وما AD، ومن أين يأتي؟
3. `show ip eigrp topology <prefix>` أو `show ip ospf database external <prefix>` لرؤية المسار الخارجي في قاعدة البروتوكول.
4. عند تأرجح المسارات بين مصدرين، تحقق من المسافة الإدارية ومن عودة المسار عبر نقطة التوزيع الأخرى.
5. `traceroute` لكشف الحلقات (العناوين نفسها تتكرر).

#### نقاط مهمة للامتحان

لـ ENCOR وENARSI وللمقابلات:

- AD: متصل 0، ثابت 1، eBGP 20، EIGRP 90، OSPF 110، IS-IS 115، RIP 120، EIGRP External 170، iBGP 200.
- RIPv1 وIGRP Classful، والبقية Classless.
- OSPF وIS-IS حالة روابط، وEIGRP متجه مسافة متقدم، وBGP متجه مسار.
- المقياس البذري الافتراضي في OSPF هو 20 (E2)، بينما RIP وEIGRP يحتاجان مقياساً صريحاً للمسارات القادمة من بروتوكول آخر.
- EIGRP هو البروتوكول الداخلي الشائع الوحيد الذي يدعم التوزيع على مسارات غير متساوية الكلفة.

#### أسئلة مراجعة

1. لماذا يُوصف OSPF بأنه بروتوكول حالة روابط بينما يوصف RIP بأنه متجه مسافة؟
   <details><summary>الإجابة</summary>لأن كل راوتر OSPF يملك خريطة كاملة للمنطقة ويحسب المسارات بنفسه، أما راوتر RIP فيعرف فقط المسافة والجار الذي أعلنها.</details>
2. راوتر يتعلم البادئة نفسها من OSPF ومن EIGRP الداخلي. أيهما يدخل جدول التوجيه ولماذا؟
   <details><summary>الإجابة</summary>مسار EIGRP، لأن مسافته الإدارية 90 أقل من 110.</details>
3. ما المقصود بالمقياس البذري؟
   <details><summary>الإجابة</summary>المقياس الابتدائي الذي يُعطى للمسارات عند إدخالها بإعادة التوزيع إلى بروتوكول آخر، لأن مقاييس البروتوكولات غير قابلة للتحويل.</details>
4. ما المشكلة الأساسية للبروتوكولات Classful؟
   <details><summary>الإجابة</summary>أنها لا تحمل القناع، فلا تدعم VLSM ولا الشبكات المتقطعة.</details>
5. لماذا يُعد تقارب BGP البطيء مقصوداً؟
   <details><summary>الإجابة</summary>لأن تأرجح مسار واحد على الإنترنت قد ينتشر إلى عدد هائل من الراوترات، فيفضّل BGP الاستقرار على السرعة.</details>
6. اذكر وسيلتين لمنع الحلقات في إعادة التوزيع المتبادلة.
   <details><summary>الإجابة</summary>وسوم المسارات مع خرائط المسار لمنع إعادة ما خرج، وتعديل المسافة الإدارية أو التصفية بقوائم البادئات.</details>

#### اللابات وبنك الأسئلة

- [وحدة ENCOR 06: إعادة توزيع المسارات](../../../ccnp-enterprise/encor/06-route-redistribution/README.md).
- [لاب ENCOR 06-01: إعادة التوزيع المتبادلة بين OSPF وEIGRP مع الوسوم](../../../ccnp-enterprise/encor/06-route-redistribution/labs/encor-lab-06-01-ospf-eigrp-mutual-redistribution/README.md).
- [لاب ENARSI 05-01: إعادة التوزيع المتبادلة بين OSPF وEIGRP وBGP](../../../ccnp-enterprise/enarsi/05-route-redistribution/labs/enarsi-lab-05-01-mutual-redistribution/README.md).
- [وحدة CCNA 22: IS-IS](../../../ccna/22-is-is/README.md) و[لاب 22-01: IS-IS في منطقة واحدة](../../../ccna/22-is-is/labs/ccna-lab-22-01-single-area-isis/README.md).
- [وحدة CCNA 21: RIP](../../../ccna/21-rip-ripv2-ripng/README.md).
- القسم المرتبط في المنهج الحالي: [3.2.b المسافة الإدارية في قرار التمرير](03-ip-connectivity.md#topic-3.2.b) و[3.2.c المقياس في قرار التمرير](03-ip-connectivity.md#topic-3.2.c).
