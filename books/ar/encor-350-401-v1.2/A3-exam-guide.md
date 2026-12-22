## الملحق A3 — دليل الامتحان وخطة المذاكرة (Exam Guide)

هذا الملحق خريطتك من أول يوم مذاكرة حتى يوم الامتحان. يجمع الحقائق الرسمية التي تنشرها Cisco عن امتحان 350-401 ENCOR كما هي محفوظة في بيانات هذا المستودع، ويفرّق بوضوح بين ما هو رسمي وما هو اختيار من المشروع، ثم يقترح خطة مذاكرة موزعة حسب أوزان المجالات الستة، ويشرح كيف تستخدم أجزاء الكتاب معاً، وينتهي بقائمة تقييم ذاتي لكل موضوع رسمي مرتبطة بقسمه في الكتاب وبالـ Labs التي تغطيه.

> **مبدأ هذا الملحق:** لا يحتوي أي سؤال حقيقي من الامتحان ولا أي «تسريبات» (Dumps). استخدام التسريبات يخالف اتفاقية Cisco للمرشحين وقد يؤدي إلى إلغاء الشهادة، ولا يبني مهندساً يستطيع تصميم شبكة مؤسسة أو إصلاحها. كل ما هنا مبني على قائمة الأهداف الرسمية المنشورة وعلى محتوى الكتاب والـ Labs.

---

### A3.1 حقائق الامتحان الرسمية

| البند | القيمة | المصدر |
|---|---|---|
| رمز الامتحان | 350-401 ENCOR | [قائمة الأهداف الرسمية (PDF)](https://learningcontent.cisco.com/documents/marketing/exam-topics/350-401-ENCORE-v1.2.pdf) |
| إصدار قائمة الأهداف التي يغطيها الكتاب | v1.2، وتاريخ سريانها المسجل في المستودع 2026-03-19، وسُجلت في المستودع بتاريخ 2026-12-09 | [سجل الشهادة في المستودع](../../../certifications/encor-350-401-v1.2.yaml) |
| مدة الامتحان | 120 دقيقة (قيمة رسمية) | وثيقة الأهداف الرسمية، كما في [بيانات الامتحان في المستودع](../../../questions/encor-350-401-v1.2/_exam.yaml) |
| موقعه في المسار | الامتحان الأساسي (Core) لشهادة CCNP Enterprise، ويُضاف إليه امتحان تركيز واحد مثل 300-410 ENARSI | [صفحة امتحانات CCNP Enterprise](https://cisco.com/site/us/en/learn/training-certifications/certifications/enterprise/ccnp-enterprise/exams-and-training.html) |
| عدد الأسئلة | **لا تنشر Cisco عدداً ثابتاً للأسئلة** | ملاحظة بيانات الامتحان في المستودع |
| درجة النجاح | **لا تنشر Cisco درجة نجاح ثابتة**، وقد تتغير بين نسخ الامتحان | ملاحظة بيانات الامتحان في المستودع |

**ما هو رسمي وما ليس رسمياً؟** في ملف [بيانات الامتحان](../../../questions/encor-350-401-v1.2/_exam.yaml) ثلاث قيم، ولكل منها مصدر مختلف:

- **المدة 120 دقيقة:** مصدرها `official`، أي منقولة من وثيقة Cisco.
- **عدد الأسئلة 100:** مصدره `project`، أي قيمة اختارها المشروع لضبط طول الاختبار التجريبي فقط. **ليست رقماً رسمياً**، ولا تعني أن امتحانك سيحتوي 100 سؤال.
- **عتبة التدريب 80%:** معيار داخلي للمشروع (Practice benchmark) نطلب منك الوصول إليه في أسئلة المراجعة قبل الحجز. **ليست درجة النجاح الرسمية**، فدرجة النجاح في الملف فارغة (`null`) لأن Cisco لا تنشرها.

**تنبيه مهم:** أي رقم تقرؤه على الإنترنت عن عدد الأسئلة أو درجة النجاح تقدير من تجارب أشخاص، وليس معلومة منشورة. قبل الحجز راجع [صفحة امتحانات CCNP Enterprise الرسمية](https://cisco.com/site/us/en/learn/training-certifications/certifications/enterprise/ccnp-enterprise/exams-and-training.html) وصفحة الامتحان نفسها لمعرفة اللغة والسعر وطريقة الحجز وPolicy إعادة المحاولة، فهذه كلها تتغير ولا يحفظها المستودع.

#### المجالات الستة وأوزانها

الأوزان التالية منقولة من وثيقة الأهداف الرسمية v1.2 كما في [سجل الشهادة](../../../certifications/encor-350-401-v1.2.yaml):

| المجال | الاسم | الوزن | الفصل في الكتاب | عدد الموضوعات |
|---|---|---|---|---|
| 1.0 | المعمارية (Architecture) | 15% | [الفصل 1](01-architecture.md) | 7 |
| 2.0 | الافتراضية (Virtualization) | 10% | [الفصل 2](02-virtualization.md) | 7 |
| 3.0 | البنية التحتية (Infrastructure) | 30% | [الفصل 3](03-infrastructure.md) | 11 |
| 4.0 | ضمان الشبكة (Network Assurance) | 10% | [الفصل 4](04-network-assurance.md) | 6 |
| 5.0 | الأمان (Security) | 20% | [الفصل 5](05-security.md) | 9 |
| 6.0 | الأتمتة والذكاء الاصطناعي (Automation and Artificial Intelligence) | 15% | [الفصل 6](06-automation-and-ai.md) | 7 |

**كيف تقرأ الأوزان؟** الوزن نسبة تقريبية من محتوى الامتحان وليس عدد أسئلة مضموناً. البنية التحتية وحدها نحو ثلث الامتحان، وهي أيضاً الأساس الذي تقوم عليه بقية المجالات: لا تفهم SD-Access دون فهم التوجيه والطبقة الثانية، ولا تفهم ضمان الشبكة دون أن تعرف كيف يبدو السلوك السليم. والأمان ثاني أكبر وزن، وأغلب موضوعاته عملية (AAA وACL وCoPP). أما المجالات ذات الوزن 10% فلا تتجاهلها: موضوعاتها قصيرة نسبياً، ونقاطها سهلة الكسب إذا ذاكرتها جيداً.

---

### A3.2 كيف تستخدم هذا الكتاب للامتحان

الكتاب مكوّن من أجزاء لكل منها دور مختلف، ولا يُقصد أن تقرأها بالترتيب نفسه وبالعمق نفسه:

1. **التمهيد** ([تطور شبكات المؤسسات](00-enterprise-network-evolution.md)): ليس من أهداف الامتحان، لكنه يعطيك الخريطة الذهنية التي تربط الموضوعات المتفرقة في المخطط: لماذا انتقلت الشبكات من التصميم الهرمي إلى الـ Fabric والشبكات المعرّفة برمجياً والأتمتة. اقرأه مرة واحدة في البداية، وارجع إليه حين تشعر أن موضوعاً ما معزول عن غيره.
2. **الفصول من 1 إلى 6:** قلب الكتاب، وكل قسم فيها يقابل موضوعاً رسمياً واحداً برقمه. في كل قسم: اقرأ الشرح والمثال العملي، ثم «الأخطاء الشائعة» و«استكشاف الأعطال»، ثم أجب عن أسئلة المراجعة **قبل** فتح الإجابات، وأخيراً راجع «نقاط مهمة للامتحان».
3. **جزء المناهج السابقة** ([موضوعات من CCNP R&S وإصدارات ENCOR السابقة](L1-legacy-ccnp-rs.md)): موضوعات حُذفت من الإصدار v1.2 مثل آليات الـ Forwarding CEF وTCAM، والشبكات اللاسلكية، وPrivate VLANs، وآليات الانتقال إلى IPv6. **لن تُسأل عنها مباشرة** في امتحان v1.2، لكنها تفيدك في العمل وفي فهم بعض الموضوعات الحالية. اقرأها بعد إنهاء الفصول الستة، أو عند الحاجة فقط إن كان وقتك ضيقاً.
4. **الملحق A1** ([قاموس المصطلحات](A1-glossary.md)): استخدمه أثناء القراءة كلما صادفت اختصاراً، وفي الأسبوع الأخير لمراجعة المصطلحات المتقاربة.
5. **الملحق A2** ([مرجع الأوامر والإعدادات](A2-command-reference.md)): مرجع سريع لأوامر الإعداد والعرض. في الأسابيع الأخيرة اقرأ كل أمر وحاول أن تتوقع مخرجاته قبل النظر إلى الشرح.
6. **هذا الملحق A3:** ارجع إليه أسبوعياً لتتابع الخطة وتحدّث قائمة التقييم الذاتي.

---

### A3.3 خطة مذاكرة موزعة حسب الأوزان (12 أسبوعاً)

الخطة لمن يعمل بدوام كامل ويملك 8 إلى 12 ساعة أسبوعياً، وقد أنهى CCNA أو ما يعادله. وزعنا الأسابيع الأحد عشر الأولى تقريباً بنسبة الأوزان: البنية التحتية ثلاثة أسابيع، والأمان أسبوعان، والمعمارية والأتمتة نحو أسبوعين لكل منهما، والافتراضية وضمان الشبكة نحو أسبوع لكل منهما، وخصصنا الأسبوع الأخير للمراجعة. إذا كانت لديك خبرة عملية في التوجيه والـ Switches فاختصر أسابيع البنية التحتية، وانقل الوقت إلى الأتمتة والأمان.

| الأسبوع | الأقسام | الـ Labs | هدف نهاية الأسبوع |
|---|---|---|---|
| 1 | [التمهيد](00-enterprise-network-evolution.md)، [1.1.a](01-architecture.md#topic-1.1.a)، [1.1.b](01-architecture.md#topic-1.1.b)، [1.4](01-architecture.md#topic-1.4) | [ENCOR 10-01](../../../ccnp-enterprise/encor/10-qos/labs/encor-lab-10-01-mqc-dscp-llq-policing-shaping/README.md) | قراءة أي Policy جودة خدمة وتفسير ما تفعله بكل صنف |
| 2 | [1.2.a](01-architecture.md#topic-1.2.a) إلى [1.3.b](01-architecture.md#topic-1.3.b)، و[2.3.a](02-virtualization.md#topic-2.3.a)، و[2.3.b](02-virtualization.md#topic-2.3.b) | [ENCOR 11-01](../../../ccnp-enterprise/encor/11-sd-wan-architecture/labs/encor-lab-11-01-sdwan-underlay-and-policy-design/README.md)، [ENCOR 12-01](../../../ccnp-enterprise/encor/12-sd-access/labs/encor-lab-12-01-lisp-fabric-isis-underlay/README.md) | رسم مستويي التحكم والبيانات في SD-WAN وSD-Access من الذاكرة |
| 3 | [2.1.a](02-virtualization.md#topic-2.1.a) إلى [2.2.b](02-virtualization.md#topic-2.2.b) | [ENCOR 08-01](../../../ccnp-enterprise/encor/08-vrf-gre-and-ipsec/labs/encor-lab-08-01-vrf-lite-gre-ipsec-vti/README.md) | بناء VRF وGRE Tunnel محمي بـ IPsec والتحقق منهما |
| 4 | [3.1.a](03-infrastructure.md#topic-3.1.a)، [3.1.b](03-infrastructure.md#topic-3.1.b)، [3.1.c](03-infrastructure.md#topic-3.1.c) | [ENCOR 01-01](../../../ccnp-enterprise/encor/01-advanced-layer2-switching/labs/encor-lab-01-01-mst-etherchannel-stp-guards/README.md) | إصلاح أعطال الـ Trunk والـ EtherChannel وتحديد الـ Root في MST |
| 5 | [3.2.a](03-infrastructure.md#topic-3.2.a) إلى [3.2.d](03-infrastructure.md#topic-3.2.d) | [ENCOR 03-01](../../../ccnp-enterprise/encor/03-ospf-advanced/labs/encor-lab-03-01-multi-area-ospf-stub-nssa/README.md)، [ENCOR 05-01](../../../ccnp-enterprise/encor/05-bgp/labs/encor-lab-05-01-ebgp-ibgp-path-selection/README.md)، [ENCOR 02-01](../../../ccnp-enterprise/encor/02-advanced-layer3-routing/labs/encor-lab-02-01-cef-ad-pbr/README.md) | شرح سبب اختيار كل مسار في OSPF وBGP |
| 6 | [3.3.a](03-infrastructure.md#topic-3.3.a) إلى [3.3.d](03-infrastructure.md#topic-3.3.d) | [ENCOR 07-01](../../../ccnp-enterprise/encor/07-first-hop-redundancy/labs/encor-lab-07-01-hsrp-vrrp-glbp/README.md)، [ENCOR 09-01](../../../ccnp-enterprise/encor/09-multicast/labs/encor-lab-09-01-pim-sm-static-rp-igmp/README.md) | إعداد HSRP وVRRP وNAT، وتتبع فحص RPF في الـ Multicast |
| 7 | [4.1](04-network-assurance.md#topic-4.1) إلى [4.6](04-network-assurance.md#topic-4.6) | [ENCOR 20-01](../../../ccnp-enterprise/encor/20-network-assurance/labs/encor-lab-20-01-assurance-netflow-sla-telemetry/README.md) | إعداد IP SLA وNetFlow وSPAN دون الرجوع إلى المرجع |
| 8 | [5.1.a](05-security.md#topic-5.1.a) إلى [5.2.b](05-security.md#topic-5.2.b) | [ENCOR 14-01](../../../ccnp-enterprise/encor/14-network-security/labs/encor-lab-14-01-infrastructure-security/README.md) | بناء AAA مع احتياطي محلي وCoPP دون أن تغلق على نفسك |
| 9 | [5.3](05-security.md#topic-5.3)، [5.4.a](05-security.md#topic-5.4.a) إلى [5.4.d](05-security.md#topic-5.4.d) | — (أعد أجزاء الأمان في ENCOR 14-01) | المقارنة بين حلول الدفاع والـ Firewall وTrustSec وMACsec |
| 10 | [6.1](06-automation-and-ai.md#topic-6.1) إلى [6.3](06-automation-and-ai.md#topic-6.3) | [ENCOR 16-01](../../../ccnp-enterprise/encor/16-python-for-network-engineers/labs/encor-lab-16-01-netmiko-paramiko-automation/README.md)، [ENCOR 19-01](../../../ccnp-enterprise/encor/19-yang-models/labs/encor-lab-19-01-yang-pyang-models-xpath/README.md) | قراءة Python Script وكتابة ملف JSON صالح دون أخطاء |
| 11 | [6.4](06-automation-and-ai.md#topic-6.4) إلى [6.7](06-automation-and-ai.md#topic-6.7) | [ENCOR 17-01](../../../ccnp-enterprise/encor/17-rest-apis/labs/encor-lab-17-01-restconf-requests-json/README.md)، [ENCOR 18-01](../../../ccnp-enterprise/encor/18-netconf-and-restconf/labs/encor-lab-18-01-netconf-ncclient-restconf/README.md)، [ENCOR 15-01](../../../ccnp-enterprise/encor/15-infrastructure-automation/labs/encor-lab-15-01-ansible-config-management/README.md) | تفسير رموز استجابة REST وبناء تطبيق EEM بسيط |
| 12 | مراجعة كل المجالات، و[الملحق A2](A2-command-reference.md)، و[جزء المناهج السابقة](L1-legacy-ccnp-rs.md) إن بقي وقت | أعد أضعف لابين في قائمة A3.5 | **إكمال قائمة A3.5 وقائمة الـ 48 ساعة الأخيرة** |

**الإيقاع المقترح:** خمس Sessions قصيرة (قراءة قسم واحد وأسئلة مراجعته) وSession طويلة في نهاية الأسبوع لـ Lab. لا تنتقل إلى الأسبوع التالي إذا لم تصل إلى 80% في أسئلة المراجعة لأقسام الأسبوع (وهي عتبة المشروع التدريبية، لا درجة النجاح الرسمية)؛ ارجع إلى «الأخطاء الشائعة» و«نقاط مهمة للامتحان» في الأقسام التي أخطأت فيها.

---

### A3.4 الاختبار التجريبي وبنك الأسئلة: ملاحظة صادقة

في المستودع [محاكي امتحانات](../../../exam/index.html) يعمل في المتصفح. لكن **بنك أسئلة ENCOR لم يُبنَ بعد**: مجلد [بيانات ENCOR](../../../questions/encor-350-401-v1.2/_exam.yaml) لا يحتوي الآن إلا ملف بيانات الامتحان، ولا توجد فيه ملفات أسئلة للموضوعات، ولذلك لا يعرض المحاكي اختباراً خاصاً بـ ENCOR حتى الآن. ستجد في كل قسم من الكتاب عبارة تقول إنه لا يوجد بعد بنك أسئلة خاص بهذا الموضوع، وهذا وصف دقيق للوضع الحالي.

إلى أن يُبنى البنك، استخدم البدائل التالية:

- **أسئلة المراجعة في الأقسام:** في كل قسم خمسة أسئلة على الأقل بإجاباتها، أي أكثر من 230 سؤالاً على الموضوعات الرسمية السبعة والأربعين. اجمعها في اختبار ذاتي بتغطية الأقسام عشوائياً.
- **الـ Labs بلا حلول:** افتح الـ Lab، وأخفِ ملفات الإعداد النهائية، وحاول الوصول إلى الحالة المطلوبة وحدك، ثم قارن.
- **المحاكي نفسه:** جرّب واجهته على البنوك المتاحة فيه الآن لتعتاد ضغط الوقت، وارجع إليه عند إضافة بنك ENCOR.

---

### A3.5 قائمة التقييم الذاتي (كل الموضوعات الرسمية)

ضع علامة ✔ بدل ☐ فقط عندما تستطيع، **دون النظر إلى الكتاب**: (1) شرح الموضوع بكلماتك، و(2) تنفيذ أوامره أو قراءة مخرجاته إن كان فيه أوامر، و(3) الإجابة عن 80% على الأقل من أسئلة المراجعة في قسمه، و(4) تنفيذ Lab واحد على الأقل من الـ Labs المرتبطة. الرابط الأول يفتح القسم في الكتاب، وبعده الـ Labs التي تغطي الموضوع بحسب حقل الأهداف (objectives) في ملفات `lab.yaml` في المستودع. الـ Lab الـ Tagged «تكميلي» يغطي الموضوع جزئياً أو يتجاوز نطاق v1.2. الموضوعات التي لا يغطيها Lab بعد تعتمد على «مثال عملي» في قسمها.

#### المجال 1.0 المعمارية (Architecture) — 15%

- ☐ **1.1.a** — التصميم عالي المستوى لشبكة المؤسسة: طبقتان وثلاث طبقات والنسيج والسحابة · [القسم](01-architecture.md#topic-1.1.a) · لا يوجد لاب مرتبط بعد؛ اعتمد على «مثال عملي» في القسم
- ☐ **1.1.b** — تقنيات التوافر العالي: التكرار وFHRP وSSO · [القسم](01-architecture.md#topic-1.1.b) · اللابات: [ENCOR 07-01](../../../ccnp-enterprise/encor/07-first-hop-redundancy/labs/encor-lab-07-01-hsrp-vrrp-glbp/README.md)
- ☐ **1.2.a** — عناصر مستويي التحكم والبيانات في SD-WAN · [القسم](01-architecture.md#topic-1.2.a) · اللابات: [ENCOR 11-01](../../../ccnp-enterprise/encor/11-sd-wan-architecture/labs/encor-lab-11-01-sdwan-underlay-and-policy-design/README.md)
- ☐ **1.2.b** — مزايا حل Catalyst SD-WAN وحدوده · [القسم](01-architecture.md#topic-1.2.b) · اللابات: [ENCOR 11-01](../../../ccnp-enterprise/encor/11-sd-wan-architecture/labs/encor-lab-11-01-sdwan-underlay-and-policy-design/README.md)
- ☐ **1.3.a** — عناصر مستويي التحكم والبيانات في SD-Access · [القسم](01-architecture.md#topic-1.3.a) · اللابات: [ENCOR 12-01](../../../ccnp-enterprise/encor/12-sd-access/labs/encor-lab-12-01-lisp-fabric-isis-underlay/README.md)
- ☐ **1.3.b** — تعايش الحرم التقليدي مع SD-Access · [القسم](01-architecture.md#topic-1.3.b) · لا يوجد لاب مرتبط بعد؛ اعتمد على «مثال عملي» في القسم
- ☐ **1.4** — قراءة إعدادات جودة الخدمة وتفسيرها · [القسم](01-architecture.md#topic-1.4) · اللابات: [ENCOR 10-01](../../../ccnp-enterprise/encor/10-qos/labs/encor-lab-10-01-mqc-dscp-llq-policing-shaping/README.md)

#### المجال 2.0 الافتراضية (Virtualization) — 10%

- ☐ **2.1.a** — المشرف الافتراضي من النوع الأول والنوع الثاني · [القسم](02-virtualization.md#topic-2.1.a) · لا يوجد لاب مرتبط بعد؛ اعتمد على «مثال عملي» في القسم
- ☐ **2.1.b** — الجهاز الافتراضي · [القسم](02-virtualization.md#topic-2.1.b) · لا يوجد لاب مرتبط بعد؛ اعتمد على «مثال عملي» في القسم
- ☐ **2.1.c** — التحويل الافتراضي · [القسم](02-virtualization.md#topic-2.1.c) · لا يوجد لاب مرتبط بعد؛ اعتمد على «مثال عملي» في القسم
- ☐ **2.2.a** — إعداد VRF والتحقق منه (VRF) · [القسم](02-virtualization.md#topic-2.2.a) · اللابات: [ENARSI 08-01](../../../ccnp-enterprise/enarsi/08-vrf-and-mp-bgp/labs/enarsi-lab-08-01-vrf-lite-and-l3vpn/README.md)، [ENCOR 08-01](../../../ccnp-enterprise/encor/08-vrf-gre-and-ipsec/labs/encor-lab-08-01-vrf-lite-gre-ipsec-vti/README.md)
- ☐ **2.2.b** — أنفاق GRE وIPsec · [القسم](02-virtualization.md#topic-2.2.b) · اللابات: [ENARSI 07-01](../../../ccnp-enterprise/enarsi/07-vpn-technologies/labs/enarsi-lab-07-01-dmvpn-phase3/README.md)، [ENCOR 08-01](../../../ccnp-enterprise/encor/08-vrf-gre-and-ipsec/labs/encor-lab-08-01-vrf-lite-gre-ipsec-vti/README.md)
- ☐ **2.3.a** — بروتوكول فصل الموقع عن الهوية (LISP) · [القسم](02-virtualization.md#topic-2.3.a) · اللابات: [ENCOR 12-01](../../../ccnp-enterprise/encor/12-sd-access/labs/encor-lab-12-01-lisp-fabric-isis-underlay/README.md)
- ☐ **2.3.b** — شبكات الطبقة الثانية الافتراضية الموسعة (VXLAN) · [القسم](02-virtualization.md#topic-2.3.b) · لا يوجد لاب مرتبط بعد؛ اعتمد على «مثال عملي» في القسم

#### المجال 3.0 البنية التحتية (Infrastructure) — 30%

- ☐ **3.1.a** — استكشاف أعطال الـ Trunk الثابت والديناميكي بمعيار 802.1Q · [القسم](03-infrastructure.md#topic-3.1.a) · اللابات: [ENCOR 01-01](../../../ccnp-enterprise/encor/01-advanced-layer2-switching/labs/encor-lab-01-01-mst-etherchannel-stp-guards/README.md)، [ENCOR 07-01](../../../ccnp-enterprise/encor/07-first-hop-redundancy/labs/encor-lab-07-01-hsrp-vrrp-glbp/README.md)، [ENCOR 13-01](../../../ccnp-enterprise/encor/13-enterprise-wireless/labs/encor-lab-13-01-c9800-wpa3-enterprise/README.md) (تكميلي)
- ☐ **3.1.b** — استكشاف أعطال قنوات EtherChannel الثابتة والديناميكية · [القسم](03-infrastructure.md#topic-3.1.b) · اللابات: [ENCOR 01-01](../../../ccnp-enterprise/encor/01-advanced-layer2-switching/labs/encor-lab-01-01-mst-etherchannel-stp-guards/README.md)
- ☐ **3.1.c** — إعداد RSTP وMST وميزات حماية الشجرة الممتدة والتحقق منها · [القسم](03-infrastructure.md#topic-3.1.c) · اللابات: [ENCOR 01-01](../../../ccnp-enterprise/encor/01-advanced-layer2-switching/labs/encor-lab-01-01-mst-etherchannel-stp-guards/README.md)
- ☐ **3.2.a** — مقارنة مفاهيم التوجيه في EIGRP وOSPF · [القسم](03-infrastructure.md#topic-3.2.a) · اللابات: [ENCOR 03-01](../../../ccnp-enterprise/encor/03-ospf-advanced/labs/encor-lab-03-01-multi-area-ospf-stub-nssa/README.md)، [ENCOR 04-01](../../../ccnp-enterprise/encor/04-eigrp/labs/encor-lab-04-01-eigrp-named-mode-variance-stub/README.md) (تكميلي)
- ☐ **3.2.b** — إعداد بيئات OSPFv2/v3 بسيطة: مناطق متعددة وتلخيص وتصفية · [القسم](03-infrastructure.md#topic-3.2.b) · اللابات: [ENCOR 03-01](../../../ccnp-enterprise/encor/03-ospf-advanced/labs/encor-lab-03-01-multi-area-ospf-stub-nssa/README.md)
- ☐ **3.2.c** — إعداد eBGP بين جارين متصلين مباشرة والتحقق منه · [القسم](03-infrastructure.md#topic-3.2.c) · اللابات: [ENARSI 03-01](../../../ccnp-enterprise/enarsi/03-bgp-policy-and-path-selection/labs/enarsi-lab-03-01-bgp-path-selection/README.md)، [ENCOR 05-01](../../../ccnp-enterprise/encor/05-bgp/labs/encor-lab-05-01-ebgp-ibgp-path-selection/README.md)
- ☐ **3.2.d** — وصف التوجيه المبني على السياسات · [القسم](03-infrastructure.md#topic-3.2.d) · اللابات: [ENCOR 02-01](../../../ccnp-enterprise/encor/02-advanced-layer3-routing/labs/encor-lab-02-01-cef-ad-pbr/README.md)
- ☐ **3.3.a** — قراءة إعدادات بروتوكولات الوقت مثل NTP وPTP · [القسم](03-infrastructure.md#topic-3.3.a) · اللابات: [ENCOR 20-01](../../../ccnp-enterprise/encor/20-network-assurance/labs/encor-lab-20-01-assurance-netflow-sla-telemetry/README.md)
- ☐ **3.3.b** — إعداد NAT وPAT · [القسم](03-infrastructure.md#topic-3.3.b) · اللابات: [ENCOR 11-01](../../../ccnp-enterprise/encor/11-sd-wan-architecture/labs/encor-lab-11-01-sdwan-underlay-and-policy-design/README.md)
- ☐ **3.3.c** — إعداد بروتوكولات التكرار في البوابة الأولى مثل HSRP وVRRP · [القسم](03-infrastructure.md#topic-3.3.c) · اللابات: [ENCOR 07-01](../../../ccnp-enterprise/encor/07-first-hop-redundancy/labs/encor-lab-07-01-hsrp-vrrp-glbp/README.md)
- ☐ **3.3.d** — وصف بروتوكولات البث المتعدد: فحص RPF وPIM SM وIGMP v2/v3 وSSM وbidir وMSDP · [القسم](03-infrastructure.md#topic-3.3.d) · اللابات: [ENCOR 09-01](../../../ccnp-enterprise/encor/09-multicast/labs/encor-lab-09-01-pim-sm-static-rp-igmp/README.md)

#### المجال 4.0 ضمان الشبكة (Network Assurance) — 10%

- ☐ **4.1** — تشخيص مشكلات الشبكة بـ debug الشرطي وtraceroute وping وSNMP وSyslog · [القسم](04-network-assurance.md#topic-4.1) · اللابات: [ENCOR 20-01](../../../ccnp-enterprise/encor/20-network-assurance/labs/encor-lab-20-01-assurance-netflow-sla-telemetry/README.md)
- ☐ **4.2** — إعداد Flexible NetFlow والتحقق منه · [القسم](04-network-assurance.md#topic-4.2) · اللابات: [ENCOR 20-01](../../../ccnp-enterprise/encor/20-network-assurance/labs/encor-lab-20-01-assurance-netflow-sla-telemetry/README.md)
- ☐ **4.3** — إعداد SPAN وRSPAN وERSPAN · [القسم](04-network-assurance.md#topic-4.3) · اللابات: [ENCOR 20-01](../../../ccnp-enterprise/encor/20-network-assurance/labs/encor-lab-20-01-assurance-netflow-sla-telemetry/README.md)
- ☐ **4.4** — إعداد IP SLA والتحقق منه · [القسم](04-network-assurance.md#topic-4.4) · اللابات: [ENCOR 02-01](../../../ccnp-enterprise/encor/02-advanced-layer3-routing/labs/encor-lab-02-01-cef-ad-pbr/README.md)، [ENCOR 20-01](../../../ccnp-enterprise/encor/20-network-assurance/labs/encor-lab-20-01-assurance-netflow-sla-telemetry/README.md)
- ☐ **4.5** — كيف يُستخدم Cisco Catalyst Center في الإعداد والمراقبة والإدارة بسير عمل تقليدي ومعتمد على الذكاء الاصطناعي · [القسم](04-network-assurance.md#topic-4.5) · لا يوجد لاب مرتبط بعد؛ اعتمد على «مثال عملي» في القسم
- ☐ **4.6** — إعداد NETCONF وRESTCONF والتحقق منهما · [القسم](04-network-assurance.md#topic-4.6) · اللابات: [ENCOR 17-01](../../../ccnp-enterprise/encor/17-rest-apis/labs/encor-lab-17-01-restconf-requests-json/README.md)، [ENCOR 18-01](../../../ccnp-enterprise/encor/18-netconf-and-restconf/labs/encor-lab-18-01-netconf-ncclient-restconf/README.md)، [ENCOR 19-01](../../../ccnp-enterprise/encor/19-yang-models/labs/encor-lab-19-01-yang-pyang-models-xpath/README.md)

#### المجال 5.0 الأمان (Security) — 20%

- ☐ **5.1.a** — الخطوط والمصادقة بالمستخدمين المحليين · [القسم](05-security.md#topic-5.1.a) · اللابات: [ENCOR 14-01](../../../ccnp-enterprise/encor/14-network-security/labs/encor-lab-14-01-infrastructure-security/README.md)
- ☐ **5.1.b** — المصادقة والتفويض باستخدام AAA · [القسم](05-security.md#topic-5.1.b) · اللابات: [ENCOR 14-01](../../../ccnp-enterprise/encor/14-network-security/labs/encor-lab-14-01-infrastructure-security/README.md)
- ☐ **5.2.a** — قوائم التحكم بالوصول (ACLs) · [القسم](05-security.md#topic-5.2.a) · اللابات: [ENCOR 14-01](../../../ccnp-enterprise/encor/14-network-security/labs/encor-lab-14-01-infrastructure-security/README.md)
- ☐ **5.2.b** — حماية مستوى التحكم (CoPP) · [القسم](05-security.md#topic-5.2.b) · اللابات: [ENCOR 14-01](../../../ccnp-enterprise/encor/14-network-security/labs/encor-lab-14-01-infrastructure-security/README.md)
- ☐ **5.3** — أمان الواجهات البرمجية REST · [القسم](05-security.md#topic-5.3) · اللابات: [ENCOR 17-01](../../../ccnp-enterprise/encor/17-rest-apis/labs/encor-lab-17-01-restconf-requests-json/README.md)
- ☐ **5.4.a** — الدفاع ضد التهديدات · [القسم](05-security.md#topic-5.4.a) · لا يوجد لاب مرتبط بعد؛ اعتمد على «مثال عملي» في القسم
- ☐ **5.4.b** — أمان الأجهزة الطرفية · [القسم](05-security.md#topic-5.4.b) · لا يوجد لاب مرتبط بعد؛ اعتمد على «مثال عملي» في القسم
- ☐ **5.4.c** — الجدار الناري من الجيل التالي · [القسم](05-security.md#topic-5.4.c) · لا يوجد لاب مرتبط بعد؛ اعتمد على «مثال عملي» في القسم
- ☐ **5.4.d** — TrustSec وMACsec · [القسم](05-security.md#topic-5.4.d) · لا يوجد لاب مرتبط بعد؛ اعتمد على «مثال عملي» في القسم

#### المجال 6.0 الأتمتة والذكاء الاصطناعي (Automation and Artificial Intelligence) — 15%

- ☐ **6.1** — تفسير مكونات Python الأساسية والسكربتات · [القسم](06-automation-and-ai.md#topic-6.1) · اللابات: [ENCOR 16-01](../../../ccnp-enterprise/encor/16-python-for-network-engineers/labs/encor-lab-16-01-netmiko-paramiko-automation/README.md)
- ☐ **6.2** — بناء ملفات JSON صالحة · [القسم](06-automation-and-ai.md#topic-6.2) · اللابات: [ENCOR 16-01](../../../ccnp-enterprise/encor/16-python-for-network-engineers/labs/encor-lab-16-01-netmiko-paramiko-automation/README.md)، [ENCOR 17-01](../../../ccnp-enterprise/encor/17-rest-apis/labs/encor-lab-17-01-restconf-requests-json/README.md)، [ENCOR 19-01](../../../ccnp-enterprise/encor/19-yang-models/labs/encor-lab-19-01-yang-pyang-models-xpath/README.md)
- ☐ **6.3** — مبادئ لغة نمذجة البيانات مثل YANG وفوائدها · [القسم](06-automation-and-ai.md#topic-6.3) · اللابات: [ENCOR 18-01](../../../ccnp-enterprise/encor/18-netconf-and-restconf/labs/encor-lab-18-01-netconf-ncclient-restconf/README.md)، [ENCOR 19-01](../../../ccnp-enterprise/encor/19-yang-models/labs/encor-lab-19-01-yang-pyang-models-xpath/README.md)
- ☐ **6.4** — واجهات Cisco Catalyst Center وSD-WAN Manager البرمجية · [القسم](06-automation-and-ai.md#topic-6.4) · اللابات: [ENCOR 17-01](../../../ccnp-enterprise/encor/17-rest-apis/labs/encor-lab-17-01-restconf-requests-json/README.md)
- ☐ **6.5** — تفسير رموز استجابة REST والنتائج في الحمولة مع Catalyst Center وRESTCONF · [القسم](06-automation-and-ai.md#topic-6.5) · اللابات: [ENCOR 17-01](../../../ccnp-enterprise/encor/17-rest-apis/labs/encor-lab-17-01-restconf-requests-json/README.md)
- ☐ **6.6** — بناء تطبيق EEM لأتمتة الإعداد أو استكشاف الأعطال أو جمع البيانات · [القسم](06-automation-and-ai.md#topic-6.6) · اللابات: [ENCOR 15-01](../../../ccnp-enterprise/encor/15-infrastructure-automation/labs/encor-lab-15-01-ansible-config-management/README.md)
- ☐ **6.7** — مقارنة أدوات التنسيق ذات الوكيل والخالية منه · [القسم](06-automation-and-ai.md#topic-6.7) · لا يوجد لاب مرتبط بعد؛ اعتمد على «مثال عملي» في القسم
---

### A3.6 قائمة الـ 48 ساعة الأخيرة

- ☐ راجعت «نقاط مهمة للامتحان» في كل الأقسام السبعة والأربعين، وليس الشرح كاملاً.
- ☐ أستطيع رسم مستويي التحكم والبيانات في SD-WAN وSD-Access، وأعرف دور LISP وVXLAN في كل منهما.
- ☐ أفرق بين المشرف الافتراضي من النوع الأول والثاني، وبين VRF وأنفاق GRE وIPsec، وأعرف متى أستخدم كلاً منها.
- ☐ أستطيع تحديد الجذر والمنافذ في RSTP وMST، وأعرف أوضاع EtherChannel التي تتفاوض والتي لا تتفاوض.
- ☐ أقارن بين EIGRP وOSPF في اختيار المسار وتوزيع الحمل، وأعرف خطوات اختيار أفضل مسار في BGP.
- ☐ أقرأ إعدادات QoS وNTP وNAT وHSRP وVRRP وأتوقع سلوكها، وأعرف دور فحص RPF في البث المتعدد.
- ☐ أعرف الفرق بين SPAN وRSPAN وERSPAN، وبين NETCONF وRESTCONF، وأعرف ما يقيسه IP SLA.
- ☐ أبني قائمة AAA صحيحة مع احتياطي محلي، وأعرف ترتيب تطبيق ACL وCoPP.
- ☐ أقرأ سكربت Python بسيطاً، وأكتشف الخطأ في ملف JSON، وأفسر رموز استجابة REST الشائعة.
- ☐ أفرق بين أدوات التنسيق ذات الوكيل والخالية منه، وأقرأ تطبيق EEM وأتوقع ما يفعله.
- ☐ نمت جيداً، وأعرف موعد الامتحان ومكانه أو متطلبات الامتحان عن بعد، وراجعت الهوية المطلوبة على صفحة Cisco.

---

### A3.7 يوم الامتحان وما بعده

**يوم الامتحان:** المدة الرسمية 120 دقيقة. لا نعرف العدد الرسمي للأسئلة، فلا تبنِ خطتك على رقم ثابت: قسّم الوقت على ثلاث مراحل تقريبية، وراقب الساعة عند نهاية كل ثلث. اقرأ السؤال كاملاً، وانتبه لكلمات مثل «الأفضل» و«الأول» و«اختر اثنين». وإذا ظهر سؤال لا تعرفه، فاستبعد الخيارات الخاطئة بوضوح ثم اختر أقرب خيار. راجع على صفحة Cisco ما إذا كان الرجوع إلى الأسئلة السابقة مسموحاً قبل أن تعتمد عليه.

**بعد الامتحان:** إذا نجحت، فقد اجتزت الامتحان الأساسي لشهادة CCNP Enterprise، وبقي امتحان تركيز واحد مثل 300-410 ENARSI الذي له كتاب مستقل في هذا المستودع؛ تابع على صفحة Cisco شروط الحصول على الشهادة وإعادة التصديق. وإذا لم تنجح، فتقرير النتيجة يبين أداءك في كل مجال: ارجع إلى قائمة A3.5، وأعد الأقسام الأضعف بلاباتها، وراجع [الملحق A2](A2-command-reference.md) لأوامر العرض، و[الملحق A1](A1-glossary.md) للمصطلحات التي التبست عليك، ثم أعد المحاولة وفق Policy الانتظار المنشورة على صفحة Cisco.
