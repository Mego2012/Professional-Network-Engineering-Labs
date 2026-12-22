## الملحق A3 — دليل الامتحان وخطة المذاكرة (Exam Guide)

هذا الملحق خريطتك من أول يوم مذاكرة حتى يوم الامتحان. يجمع الحقائق الرسمية التي تنشرها Cisco عن امتحان 300-410 ENARSI كما هي محفوظة في بيانات هذا المستودع، ويقترح خطة مذاكرة موزعة حسب أوزان المجالات، ويشرح منهجية استكشاف الأعطال التي يقوم عليها الامتحان، ثم يقدم قائمة تقييم ذاتي لكل موضوع رسمي مرتبطة بقسمه في الكتاب وبالـ Labs التي تغطيه.

> **مبدأ هذا الملحق:** لا يحتوي أي سؤال حقيقي من الامتحان ولا أي «تسريبات» (Dumps). استخدام التسريبات يخالف اتفاقية Cisco للمرشحين وقد يؤدي إلى إلغاء الشهادة، ولا يبني مهندساً يستطيع حل عطل حقيقي. كل ما هنا مبني على قائمة الأهداف الرسمية المنشورة وعلى محتوى الكتاب والـ Labs.

---

### A3.1 حقائق الامتحان الرسمية

| البند | القيمة | المصدر |
|---|---|---|
| رمز الامتحان | 300-410 ENARSI | [قائمة الأهداف الرسمية (PDF)](https://learningcontent.cisco.com/documents/marketing/exam-topics/300-410-ENARSI-v1.1.pdf) |
| اسم الامتحان | Implementing Cisco Enterprise Advanced Routing and Services | صفحة الامتحان الرسمية |
| إصدار قائمة الأهداف التي يغطيها الكتاب | v1.1 (سُجلت في المستودع بتاريخ 2026-12-09) | [سجل الشهادة في المستودع](../../../certifications/enarsi-300-410-v1.1.yaml) |
| مدة الامتحان | 90 دقيقة | وثيقة الأهداف الرسمية، كما في [بيانات الامتحان في المستودع](../../../questions/enarsi-300-410-v1.1/_exam.yaml) |
| موقعه في المسار | امتحان تركيز (Concentration) في مسار CCNP Enterprise، يُضاف إلى الامتحان الأساسي 350-401 ENCOR | [صفحة امتحانات CCNP Enterprise](https://cisco.com/site/us/en/learn/training-certifications/certifications/enterprise/ccnp-enterprise/exams-and-training.html) |
| عدد الأسئلة | **لا تنشر Cisco عدداً ثابتاً للأسئلة** | — |
| درجة النجاح | **لا تنشر Cisco درجة نجاح ثابتة**، وقد تتغير بين نسخ الامتحان | Cisco Policy المعلنة |

**تنبيه مهم:** لا توجد في بيانات المستودع أرقام رسمية لعدد الأسئلة أو لدرجة النجاح، ولذلك لا يذكرها هذا الدليل. أي رقم تقرؤه على الإنترنت تقدير من تجارب أشخاص. قبل الحجز راجع [صفحة امتحانات CCNP Enterprise الرسمية](https://cisco.com/site/us/en/learn/training-certifications/certifications/enterprise/ccnp-enterprise/exams-and-training.html) لتتأكد من الإصدار الحالي لقائمة الأهداف ومن المدة والسعر واللغات وPolicy إعادة الامتحان، لأن هذه التفاصيل تتغير. المعيار الذي يستخدمه المستودع لنفسه في التدريب هو **80%** في الاختبارات التجريبية قبل الحجز، وهو معيار تدريب داخلي وليس درجة نجاح رسمية.

#### المجالات الأربعة وأوزانها

| المجال | الاسم | الوزن | الفصل في الكتاب | عدد الموضوعات |
|---|---|---|---|---|
| 1.0 | تقنيات الطبقة الثالثة (Layer 3 Technologies) | 35% | [الفصل 1](01-layer3-technologies.md) | 23 |
| 2.0 | تقنيات VPN (VPN Technologies) | 20% | [الفصل 2](02-vpn-technologies.md) | 7 |
| 3.0 | أمان البنية التحتية (Infrastructure Security) | 20% | [الفصل 3](03-infrastructure-security.md) | 6 |
| 4.0 | خدمات البنية التحتية (Infrastructure Services) | 25% | [الفصل 4](04-infrastructure-services.md) | 9 |

**كيف تقرأ الأوزان؟** الوزن نسبة تقريبية من محتوى الامتحان وليس عدد أسئلة مضموناً. المجال الأول وحده أكثر من ثلث الامتحان، وفيه 23 موضوعاً من أصل 45، وهو أيضاً الأساس الذي تقوم عليه بقية المجالات: لا تفهم L3VPN دون BGP وVRF، ولا DMVPN دون EIGRP وsplit horizon، ولا تتبع IP SLA دون الـ Floating Static Routes والـ Administrative Distance. لاحظ أيضاً أن أغلب أفعال المخطط «Troubleshoot»: الامتحان يعرض عليك مخرجات أو أعراضاً ويطلب السبب أو الإصلاح، لا مجرد كتابة الإعداد من الذاكرة.

---

### A3.2 خطة مذاكرة موزعة حسب الأوزان (12 أسبوعاً)

الخطة لمن يعمل بدوام كامل ويملك 8 إلى 12 ساعة أسبوعياً، وقد أنهى CCNA أو ما يعادله. وزعنا الأسابيع الأحد عشر الأولى على المجالات مع ترجيح المجال الأول لأنه الأثقل وزناً (35%) والأساس الذي تقوم عليه بقية المجالات: المجال الأول ستة أسابيع (آخرها للمراجعة)، والثاني أسبوعان، والثالث أسبوع، والرابع أسبوعان، ثم أسبوع أخير للدمج والمراجعة الشاملة. إن كانت خبرتك العملية في التوجيه قوية فاضغط كل أسبوعين في أسبوع واحد لتصبح الخطة ستة أسابيع.

| الأسبوع | الأقسام | الـ Labs | هدف نهاية الأسبوع |
|---|---|---|---|
| 1 | [1.1](01-layer3-technologies.md#topic-1.1)، [1.2](01-layer3-technologies.md#topic-1.2)، [1.3](01-layer3-technologies.md#topic-1.3) | [ENARSI 04-01](../../../ccnp-enterprise/enarsi/04-route-maps-and-prefix-lists/labs/enarsi-lab-04-01-route-maps-prefix-lists/README.md) | قراءة أي route-map وprefix-list والتنبؤ بما تطابقه |
| 2 | [1.4](01-layer3-technologies.md#topic-1.4)، [1.5](01-layer3-technologies.md#topic-1.5) | [ENARSI 05-01](../../../ccnp-enterprise/enarsi/05-route-redistribution/labs/enarsi-lab-05-01-mutual-redistribution/README.md)، [ENCOR 06-01](../../../ccnp-enterprise/encor/06-route-redistribution/labs/encor-lab-06-01-ospf-eigrp-mutual-redistribution/README.md) | إعادة توزيع متبادلة عند نقطتين دون Loops |
| 3 | [1.9.a–1.9.f](01-layer3-technologies.md#topic-1.9.a) | [ENARSI 02-01](../../../ccnp-enterprise/enarsi/02-advanced-eigrp/labs/enarsi-lab-02-01-eigrp-named-mode/README.md)، [ENCOR 04-01](../../../ccnp-enterprise/encor/04-eigrp/labs/encor-lab-04-01-eigrp-named-mode-variance-stub/README.md) | حساب FD وRD وFS وvariance من مخرجات الـ Topology |
| 4 | [1.10.a–1.10.d](01-layer3-technologies.md#topic-1.10.a) | [ENARSI 01-01](../../../ccnp-enterprise/enarsi/01-advanced-ospf/labs/enarsi-lab-01-01-ospf-troubleshooting/README.md)، [ENCOR 03-01](../../../ccnp-enterprise/encor/03-ospf-advanced/labs/encor-lab-03-01-multi-area-ospf-stub-nssa/README.md) | إصلاح الأعطال الثمانية في OSPF Lab دون حلول |
| 5 | [1.11.a–1.11.e](01-layer3-technologies.md#topic-1.11.a) | [ENARSI 03-01](../../../ccnp-enterprise/enarsi/03-bgp-policy-and-path-selection/labs/enarsi-lab-03-01-bgp-path-selection/README.md)، [ENCOR 05-01](../../../ccnp-enterprise/encor/05-bgp/labs/encor-lab-05-01-ebgp-ibgp-path-selection/README.md) | شرح سبب اختيار كل مسار في `show ip bgp <prefix>` |
| 6 | [1.6](01-layer3-technologies.md#topic-1.6)، [1.7](01-layer3-technologies.md#topic-1.7)، [1.8](01-layer3-technologies.md#topic-1.8) + مراجعة المجال 1 | [ENCOR 02-01](../../../ccnp-enterprise/encor/02-advanced-layer3-routing/labs/encor-lab-02-01-cef-ad-pbr/README.md)، [ENARSI 08-01 الجزء A](../../../ccnp-enterprise/enarsi/08-vrf-and-mp-bgp/labs/enarsi-lab-08-01-vrf-lite-and-l3vpn/README.md) | **مراجعة المجال 1 كاملاً بأسئلة المراجعة في نهاية كل قسم** |
| 7 | [2.1](02-vpn-technologies.md#topic-2.1)، [2.2](02-vpn-technologies.md#topic-2.2) | [ENARSI 06-01](../../../ccnp-enterprise/enarsi/06-mpls-fundamentals/labs/enarsi-lab-06-01-mpls-ldp-core/README.md)، [ENARSI 08-01 الجزء B](../../../ccnp-enterprise/enarsi/08-vrf-and-mp-bgp/labs/enarsi-lab-08-01-vrf-lite-and-l3vpn/README.md) | تتبع Packet من CE إلى CE مع كل ملصق |
| 8 | [2.3.a–2.3.e](02-vpn-technologies.md#topic-2.3.a) | [ENARSI 07-01](../../../ccnp-enterprise/enarsi/07-vpn-technologies/labs/enarsi-lab-07-01-dmvpn-phase3/README.md) | بناء DMVPN الطور الثالث مع IPsec من الذاكرة |
| 9 | [3.1](03-infrastructure-security.md#topic-3.1)، [3.2.a–3.2.c](03-infrastructure-security.md#topic-3.2.a)، [3.3](03-infrastructure-security.md#topic-3.3)، [3.4](03-infrastructure-security.md#topic-3.4) | [ENARSI 09-01](../../../ccnp-enterprise/enarsi/09-infrastructure-services-and-security/labs/enarsi-lab-09-01-infrastructure-services/README.md)، [ENCOR 14-01](../../../ccnp-enterprise/encor/14-network-security/labs/encor-lab-14-01-infrastructure-security/README.md) | التفريق بين ERROR وFAIL، وبين uRPF الصارم والمرن |
| 10 | [4.1.a–4.1.c](04-infrastructure-services.md#topic-4.1.a)، [4.2](04-infrastructure-services.md#topic-4.2)، [4.3](04-infrastructure-services.md#topic-4.3) | [ENARSI 09-01](../../../ccnp-enterprise/enarsi/09-infrastructure-services-and-security/labs/enarsi-lab-09-01-infrastructure-services/README.md) | إعداد SNMPv3 وSyslog وdebug المشروط دون أخطاء |
| 11 | [4.4](04-infrastructure-services.md#topic-4.4)، [4.5](04-infrastructure-services.md#topic-4.5)، [4.6](04-infrastructure-services.md#topic-4.6)، [4.7](04-infrastructure-services.md#topic-4.7) | [ENARSI 09-01](../../../ccnp-enterprise/enarsi/09-infrastructure-services-and-security/labs/enarsi-lab-09-01-infrastructure-services/README.md)، [ENCOR 02-01](../../../ccnp-enterprise/encor/02-advanced-layer3-routing/labs/encor-lab-02-01-cef-ad-pbr/README.md) | تتبع DHCP عبر المرحِّل، ومسار احتياطي بـ IP SLA، ومصدِّر FNF يعمل |
| 12 | دمج كل المجالات | [ENARSI 10-01 Capstone](../../../ccnp-enterprise/enarsi/10-advanced-troubleshooting/labs/enarsi-lab-10-01-capstone-troubleshooting/README.md) | **حل التذاكر العشر في Lab الختام ضمن الوقت، ثم قائمة A3.5** |

**الإيقاع المقترح:** خمس Sessions قصيرة (قراءة قسم واحد وأسئلة مراجعته) وSession طويلة في نهاية الأسبوع لـ Lab. لا تنتقل إلى الأسبوع التالي إذا لم تصل إلى 80% في أسئلة المراجعة لأقسام الأسبوع؛ ارجع إلى «الأخطاء الشائعة» و«نقاط مهمة للامتحان» في كل قسم. [محاكي الامتحانات](../../../exam/index.html) في المستودع يعمل الآن ببنك CCNA فقط؛ عندما يُضاف بنك ENARSI سيظهر في قائمة البنوك فيه، وحتى ذلك الحين اعتمد على أسئلة المراجعة في نهاية كل قسم وعلى تذاكر Lab الختام.

---

### A3.3 منهجية استكشاف الأعطال في ENARSI

أغلب أهداف المخطط تبدأ بكلمة Troubleshoot، فطريقة تفكيرك أهم من حفظ الأوامر. استخدم المنهجية نفسها في كل Lab حتى تصبح عادة:

1. **حدّد العَرَض بدقة:** ما الذي لا يعمل، ومن أين إلى أين، ومنذ متى، وما الذي تغير؟ «فرع لا يصل إلى الـ Server» يختلف عن «فرع لا يصل إلى أي شيء».
2. **اختر الطريقة:** من الأسفل إلى الأعلى عندما يكون الـ Adjacency نفسه غائباً، ومن الأعلى إلى الأسفل عندما يعمل الـ Adjacency والمسار ناقص، و«اتبع المسار» (Follow the path) Hop بعد Hop بـ `traceroute` و`show ip route` على كل Router عندما تكون الشبكة متعددة البروتوكولات.
3. **افصل المستويات:** هل المشكلة في الـ Control Plane (لا Adjacency، لا مسار، مسار من مصدر خاطئ) أم في الـ Forwarding Plane (المسار موجود والـ Packets تُسقط بقائمة أو uRPF أو MTU) أم في الـ Management Plane (لا دخول، لا SNMP، لا سجلات)؟
4. **قارن مع الأساس:** قارن مخرجات الجهاز المعطل بجهاز سليم أو بالتصميم المكتوب. الفروق الصغيرة تكشف الأعطال الكبيرة: قيمة K، ورقم key، ونوع شبكة OSPF، وRT، وtunnel key.
5. **ضع فرضية واحدة واختبرها:** غيّر شيئاً واحداً في كل مرة، وتحقق بأمر العرض نفسه قبل التغيير وبعده، ودوّن ما فعلت.
6. **تحقق من النهاية إلى النهاية:** لا تكتفِ بظهور الـ Neighbor؛ اختبر الحركة الفعلية بـ `ping` و`traceroute` مع `source` و`vrf` الصحيحين.
7. **وثّق وأغلق:** سجّل السبب الجذري لا العَرَض، وأزل أي `debug` أو تغيير مؤقت.

**ترتيب الأسئلة الذهبي للمسار المفقود:** هل الـ Prefix في جدول البروتوكول (topology أو LSDB أو BGP)؟ إن لم تكن فالمشكلة في الـ Adjacency أو الإعلان أو الفلترة. إن كانت ولم تدخل RIB، فقارن الـ Administrative Distance وابحث عن RIB-failure أو Hop تالية غير قابلة للوصول. إن دخلت RIB والـ Packets لا تصل، فانتقل إلى الـ Forwarding Plane: القوائم وuRPF وPBR وMTU وNAT.

**إدارة الوقت:** 90 دقيقة تمر بسرعة مع أسئلة المخرجات الطويلة. اقرأ السؤال أولاً لتعرف ما تبحث عنه، ثم اقرأ المخرجات. لا تتوقف طويلاً عند سؤال واحد؛ قرر بأفضل استنتاج وتابع، لأن الامتحان قد لا يسمح بالرجوع إلى الأسئلة السابقة.

---

### A3.4 قائمة التقييم الذاتي (كل الموضوعات الرسمية)

ضع علامة ✔ بدل ☐ فقط عندما تستطيع، **دون النظر إلى الكتاب**: (1) شرح الموضوع بكلماتك، و(2) تنفيذ أوامره وقراءة مخرجاتها، و(3) الإجابة عن 80% على الأقل من أسئلة المراجعة في قسمه، و(4) حل عطل واحد على الأقل منه في Lab. الرابط الأول يفتح القسم في الكتاب، وبعده الـ Labs التي تغطي الموضوع بحسب ملفات `lab.yaml` في المستودع. الموضوعات التي لا يغطيها Lab مخصص بعد مكتوب بجانبها «لا Lab مخصص»؛ مارسها بالمثال العملي في قسمها.


#### المجال 1.0 تقنيات الطبقة الثالثة (35%)

- ☐ **1.1** — استكشاف أعطال المسافة الإدارية لكل بروتوكولات التوجيه · [القسم](01-layer3-technologies.md#topic-1.1) · اللابات: [ENARSI 05-01](../../../ccnp-enterprise/enarsi/05-route-redistribution/labs/enarsi-lab-05-01-mutual-redistribution/README.md)، [ENCOR 02-01](../../../ccnp-enterprise/encor/02-advanced-layer3-routing/labs/encor-lab-02-01-cef-ad-pbr/README.md)، [ENCOR 06-01](../../../ccnp-enterprise/encor/06-route-redistribution/labs/encor-lab-06-01-ospf-eigrp-mutual-redistribution/README.md)
- ☐ **1.2** — استكشاف أعطال خرائط المسارات لأي بروتوكول توجيه · [القسم](01-layer3-technologies.md#topic-1.2) · اللابات: [ENARSI 03-01](../../../ccnp-enterprise/enarsi/03-bgp-policy-and-path-selection/labs/enarsi-lab-03-01-bgp-path-selection/README.md)، [ENARSI 04-01](../../../ccnp-enterprise/enarsi/04-route-maps-and-prefix-lists/labs/enarsi-lab-04-01-route-maps-prefix-lists/README.md)، [ENARSI 05-01](../../../ccnp-enterprise/enarsi/05-route-redistribution/labs/enarsi-lab-05-01-mutual-redistribution/README.md)، [ENCOR 06-01](../../../ccnp-enterprise/encor/06-route-redistribution/labs/encor-lab-06-01-ospf-eigrp-mutual-redistribution/README.md)
- ☐ **1.3** — استكشاف أعطال آليات منع الحلقات · [القسم](01-layer3-technologies.md#topic-1.3) · اللابات: [ENARSI 01-01](../../../ccnp-enterprise/enarsi/01-advanced-ospf/labs/enarsi-lab-01-01-ospf-troubleshooting/README.md)، [ENARSI 02-01](../../../ccnp-enterprise/enarsi/02-advanced-eigrp/labs/enarsi-lab-02-01-eigrp-named-mode/README.md)، [ENARSI 04-01](../../../ccnp-enterprise/enarsi/04-route-maps-and-prefix-lists/labs/enarsi-lab-04-01-route-maps-prefix-lists/README.md)، [ENARSI 05-01](../../../ccnp-enterprise/enarsi/05-route-redistribution/labs/enarsi-lab-05-01-mutual-redistribution/README.md)، [ENCOR 06-01](../../../ccnp-enterprise/encor/06-route-redistribution/labs/encor-lab-06-01-ospf-eigrp-mutual-redistribution/README.md)
- ☐ **1.4** — استكشاف أعطال إعادة التوزيع بين أي بروتوكولات أو مصادر توجيه · [القسم](01-layer3-technologies.md#topic-1.4) · اللابات: [ENARSI 05-01](../../../ccnp-enterprise/enarsi/05-route-redistribution/labs/enarsi-lab-05-01-mutual-redistribution/README.md)، [ENARSI 10-01](../../../ccnp-enterprise/enarsi/10-advanced-troubleshooting/labs/enarsi-lab-10-01-capstone-troubleshooting/README.md)، [ENCOR 06-01](../../../ccnp-enterprise/encor/06-route-redistribution/labs/encor-lab-06-01-ospf-eigrp-mutual-redistribution/README.md)
- ☐ **1.5** — استكشاف أعطال التلخيص اليدوي والتلقائي في أي بروتوكول توجيه · [القسم](01-layer3-technologies.md#topic-1.5) · اللابات: [ENARSI 01-01](../../../ccnp-enterprise/enarsi/01-advanced-ospf/labs/enarsi-lab-01-01-ospf-troubleshooting/README.md)، [ENCOR 03-01](../../../ccnp-enterprise/encor/03-ospf-advanced/labs/encor-lab-03-01-multi-area-ospf-stub-nssa/README.md)
- ☐ **1.6** — إعداد التوجيه المعتمد على السياسة والتحقق منه · [القسم](01-layer3-technologies.md#topic-1.6) · اللابات: [ENCOR 02-01](../../../ccnp-enterprise/encor/02-advanced-layer3-routing/labs/encor-lab-02-01-cef-ad-pbr/README.md)
- ☐ **1.7** — إعداد VRF-Lite والتحقق منه · [القسم](01-layer3-technologies.md#topic-1.7) · اللابات: [ENARSI 08-01](../../../ccnp-enterprise/enarsi/08-vrf-and-mp-bgp/labs/enarsi-lab-08-01-vrf-lite-and-l3vpn/README.md)، [ENCOR 08-01](../../../ccnp-enterprise/encor/08-vrf-gre-and-ipsec/labs/encor-lab-08-01-vrf-lite-gre-ipsec-vti/README.md)
- ☐ **1.8** — شرح اكتشاف التوجيه ثنائي الاتجاه · [القسم](01-layer3-technologies.md#topic-1.8) · اللابات: لا لاب مخصص
- ☐ **1.9.a** — عائلات العناوين في EIGRP لـ IPv4 وIPv6 · [القسم](01-layer3-technologies.md#topic-1.9.a) · اللابات: لا لاب مخصص
- ☐ **1.9.b** — علاقات الجوار والمصادقة في EIGRP · [القسم](01-layer3-technologies.md#topic-1.9.b) · اللابات: [ENARSI 02-01](../../../ccnp-enterprise/enarsi/02-advanced-eigrp/labs/enarsi-lab-02-01-eigrp-named-mode/README.md)، [ENARSI 10-01](../../../ccnp-enterprise/enarsi/10-advanced-troubleshooting/labs/enarsi-lab-10-01-capstone-troubleshooting/README.md)، [ENCOR 04-01](../../../ccnp-enterprise/encor/04-eigrp/labs/encor-lab-04-01-eigrp-named-mode-variance-stub/README.md)
- ☐ **1.9.c** — اختيار المسار الخالي من الحلقات في EIGRP · [القسم](01-layer3-technologies.md#topic-1.9.c) · اللابات: [ENARSI 02-01](../../../ccnp-enterprise/enarsi/02-advanced-eigrp/labs/enarsi-lab-02-01-eigrp-named-mode/README.md)، [ENCOR 04-01](../../../ccnp-enterprise/encor/04-eigrp/labs/encor-lab-04-01-eigrp-named-mode-variance-stub/README.md)
- ☐ **1.9.d** — راوترات Stub في EIGRP · [القسم](01-layer3-technologies.md#topic-1.9.d) · اللابات: [ENARSI 02-01](../../../ccnp-enterprise/enarsi/02-advanced-eigrp/labs/enarsi-lab-02-01-eigrp-named-mode/README.md)، [ENCOR 04-01](../../../ccnp-enterprise/encor/04-eigrp/labs/encor-lab-04-01-eigrp-named-mode-variance-stub/README.md)
- ☐ **1.9.e** — توزيع الحمل المتساوي وغير المتساوي في EIGRP · [القسم](01-layer3-technologies.md#topic-1.9.e) · اللابات: [ENARSI 02-01](../../../ccnp-enterprise/enarsi/02-advanced-eigrp/labs/enarsi-lab-02-01-eigrp-named-mode/README.md)، [ENCOR 04-01](../../../ccnp-enterprise/encor/04-eigrp/labs/encor-lab-04-01-eigrp-named-mode-variance-stub/README.md)
- ☐ **1.9.f** — المقاييس في EIGRP · [القسم](01-layer3-technologies.md#topic-1.9.f) · اللابات: [ENARSI 02-01](../../../ccnp-enterprise/enarsi/02-advanced-eigrp/labs/enarsi-lab-02-01-eigrp-named-mode/README.md)، [ENCOR 04-01](../../../ccnp-enterprise/encor/04-eigrp/labs/encor-lab-04-01-eigrp-named-mode-variance-stub/README.md)
- ☐ **1.10.a** — عائلات العناوين في OSPF · [القسم](01-layer3-technologies.md#topic-1.10.a) · اللابات: لا لاب مخصص
- ☐ **1.10.b** — علاقات الجوار والمصادقة في OSPF · [القسم](01-layer3-technologies.md#topic-1.10.b) · اللابات: [ENARSI 01-01](../../../ccnp-enterprise/enarsi/01-advanced-ospf/labs/enarsi-lab-01-01-ospf-troubleshooting/README.md)، [ENARSI 10-01](../../../ccnp-enterprise/enarsi/10-advanced-troubleshooting/labs/enarsi-lab-10-01-capstone-troubleshooting/README.md)
- ☐ **1.10.c** — أنواع الشبكات والمناطق والراوترات والرابط الافتراضي في OSPF · [القسم](01-layer3-technologies.md#topic-1.10.c) · اللابات: [ENARSI 01-01](../../../ccnp-enterprise/enarsi/01-advanced-ospf/labs/enarsi-lab-01-01-ospf-troubleshooting/README.md)، [ENCOR 03-01](../../../ccnp-enterprise/encor/03-ospf-advanced/labs/encor-lab-03-01-multi-area-ospf-stub-nssa/README.md)
- ☐ **1.10.d** — تفضيل المسارات في OSPF · [القسم](01-layer3-technologies.md#topic-1.10.d) · اللابات: لا لاب مخصص
- ☐ **1.11.a** — عائلات العناوين في BGP · [القسم](01-layer3-technologies.md#topic-1.11.a) · اللابات: لا لاب مخصص
- ☐ **1.11.b** — علاقات الجوار والمصادقة في BGP · [القسم](01-layer3-technologies.md#topic-1.11.b) · اللابات: [ENARSI 03-01](../../../ccnp-enterprise/enarsi/03-bgp-policy-and-path-selection/labs/enarsi-lab-03-01-bgp-path-selection/README.md)، [ENARSI 10-01](../../../ccnp-enterprise/enarsi/10-advanced-troubleshooting/labs/enarsi-lab-10-01-capstone-troubleshooting/README.md)، [ENCOR 05-01](../../../ccnp-enterprise/encor/05-bgp/labs/encor-lab-05-01-ebgp-ibgp-path-selection/README.md)
- ☐ **1.11.c** — تفضيل المسارات في BGP · [القسم](01-layer3-technologies.md#topic-1.11.c) · اللابات: [ENARSI 03-01](../../../ccnp-enterprise/enarsi/03-bgp-policy-and-path-selection/labs/enarsi-lab-03-01-bgp-path-selection/README.md)، [ENCOR 05-01](../../../ccnp-enterprise/encor/05-bgp/labs/encor-lab-05-01-ebgp-ibgp-path-selection/README.md)
- ☐ **1.11.d** — عاكس المسارات في BGP · [القسم](01-layer3-technologies.md#topic-1.11.d) · اللابات: لا لاب مخصص
- ☐ **1.11.e** — سياسات BGP: الفلترة الواردة والصادرة والتلاعب بالمسار · [القسم](01-layer3-technologies.md#topic-1.11.e) · اللابات: [ENARSI 03-01](../../../ccnp-enterprise/enarsi/03-bgp-policy-and-path-selection/labs/enarsi-lab-03-01-bgp-path-selection/README.md)، [ENARSI 04-01](../../../ccnp-enterprise/enarsi/04-route-maps-and-prefix-lists/labs/enarsi-lab-04-01-route-maps-prefix-lists/README.md)

#### المجال 2.0 تقنيات VPN (20%)

- ☐ **2.1** — عمليات MPLS · [القسم](02-vpn-technologies.md#topic-2.1) · اللابات: [ENARSI 06-01](../../../ccnp-enterprise/enarsi/06-mpls-fundamentals/labs/enarsi-lab-06-01-mpls-ldp-core/README.md)
- ☐ **2.2** — شبكات MPLS الافتراضية الخاصة على الطبقة الثالثة · [القسم](02-vpn-technologies.md#topic-2.2) · اللابات: [ENARSI 08-01](../../../ccnp-enterprise/enarsi/08-vrf-and-mp-bgp/labs/enarsi-lab-08-01-vrf-lite-and-l3vpn/README.md)
- ☐ **2.3.a** — أنفاق GRE وmGRE · [القسم](02-vpn-technologies.md#topic-2.3.a) · اللابات: [ENARSI 07-01](../../../ccnp-enterprise/enarsi/07-vpn-technologies/labs/enarsi-lab-07-01-dmvpn-phase3/README.md)
- ☐ **2.3.b** — بروتوكول NHRP · [القسم](02-vpn-technologies.md#topic-2.3.b) · اللابات: [ENARSI 07-01](../../../ccnp-enterprise/enarsi/07-vpn-technologies/labs/enarsi-lab-07-01-dmvpn-phase3/README.md)، [ENARSI 10-01](../../../ccnp-enterprise/enarsi/10-advanced-troubleshooting/labs/enarsi-lab-10-01-capstone-troubleshooting/README.md)
- ☐ **2.3.c** — حماية DMVPN بـ IPsec · [القسم](02-vpn-technologies.md#topic-2.3.c) · اللابات: [ENARSI 07-01](../../../ccnp-enterprise/enarsi/07-vpn-technologies/labs/enarsi-lab-07-01-dmvpn-phase3/README.md)
- ☐ **2.3.d** — الجيران الديناميكيون في DMVPN · [القسم](02-vpn-technologies.md#topic-2.3.d) · اللابات: [ENARSI 07-01](../../../ccnp-enterprise/enarsi/07-vpn-technologies/labs/enarsi-lab-07-01-dmvpn-phase3/README.md)
- ☐ **2.3.e** — الأنفاق المباشرة بين الفروع · [القسم](02-vpn-technologies.md#topic-2.3.e) · اللابات: [ENARSI 07-01](../../../ccnp-enterprise/enarsi/07-vpn-technologies/labs/enarsi-lab-07-01-dmvpn-phase3/README.md)، [ENARSI 10-01](../../../ccnp-enterprise/enarsi/10-advanced-troubleshooting/labs/enarsi-lab-10-01-capstone-troubleshooting/README.md)

#### المجال 3.0 أمان البنية التحتية (20%)

- ☐ **3.1** — استكشاف أعطال أمان الأجهزة باستخدام AAA في IOS: TACACS+ وRADIUS وقاعدة البيانات المحلية · [القسم](03-infrastructure-security.md#topic-3.1) · اللابات: [ENARSI 09-01](../../../ccnp-enterprise/enarsi/09-infrastructure-services-and-security/labs/enarsi-lab-09-01-infrastructure-services/README.md)، [ENCOR 14-01](../../../ccnp-enterprise/encor/14-network-security/labs/encor-lab-14-01-infrastructure-security/README.md)
- ☐ **3.2.a** — قوائم التحكم بالوصول في IPv4: القياسية والموسعة والمعتمدة على الوقت · [القسم](03-infrastructure-security.md#topic-3.2.a) · اللابات: [ENARSI 10-01](../../../ccnp-enterprise/enarsi/10-advanced-troubleshooting/labs/enarsi-lab-10-01-capstone-troubleshooting/README.md)، [ENCOR 14-01](../../../ccnp-enterprise/encor/14-network-security/labs/encor-lab-14-01-infrastructure-security/README.md)
- ☐ **3.2.b** — مرشح حركة IPv6 · [القسم](03-infrastructure-security.md#topic-3.2.b) · اللابات: لا لاب مخصص
- ☐ **3.2.c** — التحقق من المسار العكسي للحزم الأحادية · [القسم](03-infrastructure-security.md#topic-3.2.c) · اللابات: [ENARSI 09-01](../../../ccnp-enterprise/enarsi/09-infrastructure-services-and-security/labs/enarsi-lab-09-01-infrastructure-services/README.md)، [ENCOR 14-01](../../../ccnp-enterprise/encor/14-network-security/labs/encor-lab-14-01-infrastructure-security/README.md)
- ☐ **3.3** — استكشاف أعطال حماية مستوى التحكم بالتقييد · [القسم](03-infrastructure-security.md#topic-3.3) · اللابات: [ENARSI 09-01](../../../ccnp-enterprise/enarsi/09-infrastructure-services-and-security/labs/enarsi-lab-09-01-infrastructure-services/README.md)، [ENCOR 14-01](../../../ccnp-enterprise/encor/14-network-security/labs/encor-lab-14-01-infrastructure-security/README.md)
- ☐ **3.4** — ميزات أمان الحافة الأولى في IPv6 · [القسم](03-infrastructure-security.md#topic-3.4) · اللابات: [ENARSI 09-01](../../../ccnp-enterprise/enarsi/09-infrastructure-services-and-security/labs/enarsi-lab-09-01-infrastructure-services/README.md)

#### المجال 4.0 خدمات البنية التحتية (25%)

- ☐ **4.1.a** — الكونسول وخطوط VTY · [القسم](04-infrastructure-services.md#topic-4.1.a) · اللابات: [ENARSI 10-01](../../../ccnp-enterprise/enarsi/10-advanced-troubleshooting/labs/enarsi-lab-10-01-capstone-troubleshooting/README.md)
- ☐ **4.1.b** — بروتوكولات Telnet وHTTP وHTTPS وSSH وSCP · [القسم](04-infrastructure-services.md#topic-4.1.b) · اللابات: [ENARSI 09-01](../../../ccnp-enterprise/enarsi/09-infrastructure-services-and-security/labs/enarsi-lab-09-01-infrastructure-services/README.md)، [ENCOR 14-01](../../../ccnp-enterprise/encor/14-network-security/labs/encor-lab-14-01-infrastructure-security/README.md)
- ☐ **4.1.c** — نقل الملفات بـ FTP وTFTP · [القسم](04-infrastructure-services.md#topic-4.1.c) · اللابات: لا لاب مخصص
- ☐ **4.2** — استكشاف أعطال SNMP بالإصدارين v2c وv3 · [القسم](04-infrastructure-services.md#topic-4.2) · اللابات: [ENARSI 09-01](../../../ccnp-enterprise/enarsi/09-infrastructure-services-and-security/labs/enarsi-lab-09-01-infrastructure-services/README.md)، [ENCOR 20-01](../../../ccnp-enterprise/encor/20-network-assurance/labs/encor-lab-20-01-assurance-netflow-sla-telemetry/README.md)
- ☐ **4.3** — استكشاف أعطال الشبكة باستخدام السجلات: المحلية وSyslog وdebug والمشروطة والطوابع الزمنية · [القسم](04-infrastructure-services.md#topic-4.3) · اللابات: [ENARSI 09-01](../../../ccnp-enterprise/enarsi/09-infrastructure-services-and-security/labs/enarsi-lab-09-01-infrastructure-services/README.md)، [ENCOR 20-01](../../../ccnp-enterprise/encor/20-network-assurance/labs/encor-lab-20-01-assurance-netflow-sla-telemetry/README.md)
- ☐ **4.4** — استكشاف أعطال DHCP في IPv4 وIPv6: العميل والخادم في IOS والترحيل والخيارات · [القسم](04-infrastructure-services.md#topic-4.4) · اللابات: [ENARSI 09-01](../../../ccnp-enterprise/enarsi/09-infrastructure-services-and-security/labs/enarsi-lab-09-01-infrastructure-services/README.md)، [ENCOR 13-01](../../../ccnp-enterprise/encor/13-enterprise-wireless/labs/encor-lab-13-01-c9800-wpa3-enterprise/README.md)
- ☐ **4.5** — استكشاف أعطال أداء الشبكة باستخدام IP SLA: التذبذب وكائنات التتبع والتأخير والاتصال · [القسم](04-infrastructure-services.md#topic-4.5) · اللابات: [ENARSI 09-01](../../../ccnp-enterprise/enarsi/09-infrastructure-services-and-security/labs/enarsi-lab-09-01-infrastructure-services/README.md)، [ENCOR 02-01](../../../ccnp-enterprise/encor/02-advanced-layer3-routing/labs/encor-lab-02-01-cef-ad-pbr/README.md)، [ENCOR 20-01](../../../ccnp-enterprise/encor/20-network-assurance/labs/encor-lab-20-01-assurance-netflow-sla-telemetry/README.md)
- ☐ **4.6** — استكشاف أعطال NetFlow: الإصدار 5 والإصدار 9 وFlexible NetFlow · [القسم](04-infrastructure-services.md#topic-4.6) · اللابات: [ENARSI 09-01](../../../ccnp-enterprise/enarsi/09-infrastructure-services-and-security/labs/enarsi-lab-09-01-infrastructure-services/README.md)، [ENCOR 20-01](../../../ccnp-enterprise/encor/20-network-assurance/labs/encor-lab-20-01-assurance-netflow-sla-telemetry/README.md)
- ☐ **4.7** — استكشاف أعطال الشبكة باستخدام ضمان Cisco DNA Center: الاتصال والمراقبة وصحة الأجهزة وصحة الشبكة · [القسم](04-infrastructure-services.md#topic-4.7) · اللابات: لا لاب مخصص

المجموع: **45** موضوعاً رسمياً. إذا بقي أي موضوع دون علامة قبل أسبوع من الامتحان، فهو أولويتك الأولى.

---

### A3.5 قائمة الـ 48 ساعة الأخيرة

- ☐ راجعت «نقاط مهمة للامتحان» في كل الأقسام الخمسة والأربعين، وليس الشرح كاملاً.
- ☐ أستطيع كتابة ترتيب اختيار المسار في BGP من الذاكرة، وأعرف أي السمات تؤثر على الخروج وأيها على الدخول.
- ☐ أستطيع حساب FD وRD وتحديد FS وأثر variance من مخرجات `show ip eigrp topology`.
- ☐ أعرف حالات OSPF وما يعنيه التوقف في كل منها، وأي LSA تدخل كل نوع منطقة.
- ☐ أفرق بين RD وRT، وبين ملصق النقل وملصق VPN، وأعرف متى يحدث PHP.
- ☐ أعرف ما يُضبط على المحور وما يُضبط على الفرع في DMVPN الطور الثالث، وأقرأ أعلام `show dmvpn`.
- ☐ أفرق بين ERROR وFAIL في AAA، وبين `access-class` و`ip access-group` و`ipv6 traffic-filter`.
- ☐ أعرف مستويات Syslog من 0 إلى 7، ومستويات أمان SNMPv3 الثلاثة، والفرق بين reachability وstate في التتبع.
- ☐ نمت جيداً، وأعرف موعد الامتحان ومكانه أو متطلبات الامتحان عن بعد، وراجعت الهوية المطلوبة.

---

### A3.6 جداول الحفظ

القيم الافتراضية التالية هي القيم الشائعة في Cisco IOS وIOS XE، وكلها مشروحة في الأقسام المرتبطة. تحقق منها على منصتك لأن بعضها يختلف بين الإصدارات.

#### المسافة الإدارية

انظر [1.1](01-layer3-technologies.md#topic-1.1).

| المصدر | المسافة |
|---|---|
| متصل مباشرة | 0 |
| Static Route | 1 |
| ملخص EIGRP | 5 |
| eBGP | 20 |
| EIGRP داخلي | 90 |
| OSPF | 110 |
| IS-IS | 115 |
| RIP | 120 |
| EIGRP خارجي | 170 |
| iBGP ومسارات BGP المحلية | 200 |
| مسار NHRP | 250 |
| غير موثوق (لا يُثبت) | 255 |

#### منافذ وبروتوكولات

| الخدمة | البروتوكول والـ Port | القسم |
|---|---|---|
| BGP | TCP 179 | [1.11.b](01-layer3-technologies.md#topic-1.11.b) |
| OSPF / EIGRP | بروتوكول IP رقم 89 / رقم 88 | [1.10.b](01-layer3-technologies.md#topic-1.10.b) |
| LDP | UDP 646 للاكتشاف وTCP 646 للـ Session | [2.1](02-vpn-technologies.md#topic-2.1) |
| GRE / ESP / AH | بروتوكول IP رقم 47 / 50 / 51 | [2.3.a](02-vpn-technologies.md#topic-2.3.a)، [2.3.c](02-vpn-technologies.md#topic-2.3.c) |
| IKE / NAT-T | UDP 500 / UDP 4500 | [2.3.c](02-vpn-technologies.md#topic-2.3.c) |
| TACACS+ | TCP 49 | [3.1](03-infrastructure-security.md#topic-3.1) |
| RADIUS | UDP 1812 و1813 (قديماً 1645 و1646) | [3.1](03-infrastructure-security.md#topic-3.1) |
| SSH / SCP / Telnet | TCP 22 / TCP 22 / TCP 23 | [4.1.b](04-infrastructure-services.md#topic-4.1.b) |
| HTTP / HTTPS | TCP 80 / TCP 443 | [4.1.b](04-infrastructure-services.md#topic-4.1.b) |
| TFTP / FTP | UDP 69 / TCP 21 للتحكم | [4.1.c](04-infrastructure-services.md#topic-4.1.c) |
| SNMP | UDP 161 للطلبات وUDP 162 للإشعارات | [4.2](04-infrastructure-services.md#topic-4.2) |
| Syslog | UDP 514 | [4.3](04-infrastructure-services.md#topic-4.3) |
| DHCPv4 / DHCPv6 | UDP 67 و68 / UDP 546 و547 | [4.4](04-infrastructure-services.md#topic-4.4) |
| NetFlow | UDP Port يحدده المصدِّر (2055 شائع) | [4.6](04-infrastructure-services.md#topic-4.6) |

#### مؤقتات افتراضية شائعة

| البروتوكول | القيمة | القسم |
|---|---|---|
| EIGRP Hello / Hold | 5 / 15 ثانية (60 / 180 على NBMA البطيئة) | [1.9.b](01-layer3-technologies.md#topic-1.9.b) |
| EIGRP Active timer | 3 دقائق | [1.9.c](01-layer3-technologies.md#topic-1.9.c) |
| OSPF Hello / Dead | 10 / 40 ثانية على Broadcast وP2P، و30 / 120 على NBMA وP2MP | [1.10.b](01-layer3-technologies.md#topic-1.10.b) |
| BGP Keepalive / Hold | 60 / 180 ثانية | [1.11.b](01-layer3-technologies.md#topic-1.11.b) |
| OSPF reference bandwidth | 100 Mbps | [1.10.d](01-layer3-technologies.md#topic-1.10.d) |
| EIGRP maximum-paths / variance | 4 / 1 | [1.9.e](01-layer3-technologies.md#topic-1.9.e) |
| BGP Weight / LOCAL_PREF | 0 (32768 للمحلي) / 100 | [1.11.c](01-layer3-technologies.md#topic-1.11.c) |
| EIGRP rib-scale | 128 | [1.9.f](01-layer3-technologies.md#topic-1.9.f) |

#### مستويات خطورة Syslog

انظر [4.3](04-infrastructure-services.md#topic-4.3).

| الرقم | الاسم | الرقم | الاسم |
|---|---|---|---|
| 0 | emergencies | 4 | warnings |
| 1 | alerts | 5 | notifications |
| 2 | critical | 6 | informational |
| 3 | errors | 7 | debugging |

---

### A3.7 بعد الامتحان

إذا نجحت، فقد أكملت امتحان التركيز، ومع اجتياز 350-401 ENCOR تحصل على CCNP Enterprise؛ تابع على صفحة Cisco شروط إعادة التصديق. وإذا لم تنجح، فتقرير النتيجة يبين أداءك في كل مجال: ارجع إلى قائمة A3.4، وأعد الأقسام الأضعف بلاباتها، وراجع [الملحق A2](A2-command-reference.md) لأوامر العرض، و[الملحق A1](A1-glossary.md) للمصطلحات التي التبست عليك، ثم أعد المحاولة وفق Policy الانتظار المنشورة على صفحة Cisco.

