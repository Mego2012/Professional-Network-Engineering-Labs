## الملحق A1 — قاموس المصطلحات (Glossary)

يجمع هذا القاموس المصطلحات التقنية الواردة في فصول الكتاب الستة (من 1.1.a إلى 6.7)، مرتبة أبجدياً حسب الاسم الإنجليزي، لأن الامتحان وInterfaces الأجهزة والوثائق الرسمية كلها بالإنجليزية. لكل مصطلح: اسمه الإنجليزي، واختصاره إن وُجد، وشرح مختصر بعربية واضحة، وLink إلى القسم الذي يشرحه بالتفصيل أو يستخدمه في مثال عملي. الشرح هنا تذكير سريع وليس بديلاً عن القسم نفسه؛ فالسؤال في امتحان ENCOR نادراً ما يكون «ما تعريف كذا؟» وكثيراً ما يكون «ماذا يحدث لو...؟».

**كيف تستخدم هذا الملحق؟**

- **أثناء القراءة:** إذا صادفت مصطلحاً غير واضح، ابحث عنه هنا (Ctrl+F في المتصفح أو في ملف PDF)، ثم افتح الـ Link في العمود الأخير لترى المصطلح في سياقه.
- **للمراجعة الذاتية:** غطِّ عمود «المعنى بالعربية» وحاول شرح كل مصطلح بكلماتك، ثم غطِّ عمود المصطلح واقرأ الشرح وحاول تسميته؛ هكذا تُبنى أسئلة السحب والإفلات عادةً.
- **الاختصارات المتشابهة:** انتبه لاختصارات يكثر الخلط بينها: RD (Route Distinguisher في VRF) وRD (Reported Distance في EIGRP)، وTC (Transparent clock في PTP) وTC (Topology change في STP)، وSA (Security Association في IPsec) وSA (Source Active في MSDP).
- **الأسماء الجديدة والقديمة:** غيّرت Cisco أسماء منتجات كثيرة (DNA Center أصبح Catalyst Center، وvManage وvSmart وvBond أصبحت Manager وController وValidator). يستخدم المخطط الرسمي v1.2 الأسماء الجديدة، وستجد الأسماء القديمة هنا أيضاً لأنها ما زالت في الأوامر والمخرجات.
- **القيم الافتراضية:** الأرقام المذكورة (Ports، Timers، أولويات) هي القيم الشائعة في Cisco IOS XE، وقد تختلف بين المنصات والإصدارات. الأوامر نفسها مجمّعة في [الملحق A2](A2-command-reference.md)، وخطة المذاكرة في [الملحق A3](A3-exam-guide.md).

الفهرس الحرفي: [0–9](#gl-0-9) · [A](#gl-a) · [B](#gl-b) · [C](#gl-c) · [D](#gl-d) · [E](#gl-e) · [F](#gl-f) · [G](#gl-g) · [H](#gl-h) · [I](#gl-i) · [J](#gl-j) · [K](#gl-k) · [L](#gl-l) · [M](#gl-m) · [N](#gl-n) · [O](#gl-o) · [P](#gl-p) · [Q](#gl-q) · [R](#gl-r) · [S](#gl-s) · [T](#gl-t) · [U](#gl-u) · [V](#gl-v) · [W](#gl-w) · [X](#gl-x) · [Y](#gl-y) · [Z](#gl-z)

عدد المصطلحات في هذا الإصدار: **700** مصطلحاً، وكلها مرتبطة بأقسام المخطط الرسمي في الفصول من 1 إلى 6.


<a id="gl-0-9"></a>

### 0–9

| المصطلح (English) | الاختصار | المعنى بالعربية | انظر القسم |
|---|---|---|---|
| 2-tier (Collapsed core) | — | تصميم بطبقتين تُدمج فيه النواة والتوزيع في زوج واحد من السويتشات؛ مناسب للمبنى الواحد أو الحرم الصغير ويقلل التكلفة وعدد الأجهزة. | [1.1.a](01-architecture.md#topic-1.1.a) |
| 3-tier (Three-tier) | — | تصميم هرمي بثلاث طبقات: الوصول والتوزيع والنواة؛ يناسب الحرم الكبير متعدد المباني لأنه يعزل نطاقات الفشل ويسهّل التوسع. | [1.1.a](01-architecture.md#topic-1.1.a) |
| 802.1AS | gPTP | ملف PTP المعياري (generalized PTP) المستخدم في شبكات الصوت والصورة وTSN، ويعتمد آلية تأخير الأقران (Peer delay). | [3.3.a](03-infrastructure.md#topic-3.3.a) |
| 802.1Q | dot1Q | معيار IEEE لوسم الإطارات على وصلة Trunk؛ يضيف وسماً من 4 بايت (EtherType 0x8100) يحمل رقم VLAN في 12 بت وأولوية CoS في 3 بت. | [3.1.a](03-infrastructure.md#topic-3.1.a) |
| 802.1X | dot1x | معيار التحكم بالوصول على مستوى المنفذ: لا يمرر السويتش حركة الجهاز (عدا EAPoL) حتى ينجح في المصادقة عبر خادم RADIUS. | [5.4.b](05-security.md#topic-5.4.b) |
| 802.3ad / 802.1AX | — | معيار IEEE لتجميع الوصلات الذي يعرّف بروتوكول LACP؛ نُقل لاحقاً من 802.3ad إلى 802.1AX. | [3.1.b](03-infrastructure.md#topic-3.1.b) |

<a id="gl-a"></a>

### A

| المصطلح (English) | الاختصار | المعنى بالعربية | انظر القسم |
|---|---|---|---|
| AAA | AAA | إطار المصادقة والتفويض والمحاسبة (Authentication, Authorization, Accounting) في أجهزة Cisco، ويبدأ بالأمر aaa new-model. | [5.1.b](05-security.md#topic-5.1.b) |
| Access control policy | ACP | السياسة الرئيسية في الجدار الناري Secure Firewall التي تقرر لكل اتصال Allow أو Block أو Trust بناءً على المنطقة والتطبيق والمستخدم. | [5.4.c](05-security.md#topic-5.4.c) |
| Access layer | — | طبقة الوصول: يتصل بها المستخدمون والأجهزة الطرفية، وفيها حد الثقة (Trust boundary) وميزات أمان المنافذ وPoE. | [1.1.a](01-architecture.md#topic-1.1.a) |
| Access map (VLAN access-map) | — | بنية تطبق VACL على VLAN كاملة بتسلسلات match/action (forward أو drop) وتُربط بالأمر vlan filter. | [5.2.a](05-security.md#topic-5.2.a) |
| Accounting | — | المحاسبة: تسجيل ما فعله المستخدم (بداية الجلسة ونهايتها والأوامر المنفذة) على خادم AAA. | [5.1.b](05-security.md#topic-5.1.b) |
| Action (EEM) | — | أسطر action مرقمة بتسميات تنفذ أوامر CLI أو ترسل syslog أو بريداً أو تضبط متغيرات. | [6.6](06-automation-and-ai.md#topic-6.6) |
| Active (HSRP) | — | حالة الراوتر الذي يرد على العنوان الافتراضي ويمرر الحركة في مجموعة HSRP؛ يقابله Master في VRRP. | [3.3.c](03-infrastructure.md#topic-3.3.c) |
| Active timeout | — | مؤقت في Flexible NetFlow يُصدِّر سجل التدفق الطويل كل فترة حتى لو بقي نشطاً، حتى لا تتأخر البيانات عند المجمّع. | [4.2](04-network-assurance.md#topic-4.2) |
| Address family | AF | عائلة العناوين داخل البروتوكول (IPv4 أو IPv6 أو VPNv4) ولكل منها إعداداتها، مثل address-family ipv6 unicast في OSPFv3 وBGP. | [3.2.b](03-infrastructure.md#topic-3.2.b) |
| Address owner (VRRP) | — | راوتر VRRP الذي يكون العنوان الافتراضي هو عنوان واجهته الحقيقي، فتصبح أولويته 255 ويكون Master دائماً. | [3.3.c](03-infrastructure.md#topic-3.3.c) |
| Administrative distance | AD | درجة الثقة في مصدر المسار؛ الأقل يُفضَّل. تُرفع للمسار الاحتياطي الثابت (Floating static) مثل 250 كي لا يُستخدم إلا عند سقوط الأساسي. | [4.4](04-network-assurance.md#topic-4.4) |
| Advanced distance vector | — | وصف EIGRP: يعرف المسافة والاتجاه فقط مثل Distance vector لكنه يحتفظ بجدول طوبولوجيا ويرسل تحديثات جزئية محدودة. | [3.2.a](03-infrastructure.md#topic-3.2.a) |
| Agent-based | — | أدوات إدارة إعداد تحتاج برنامجاً وكيلاً على كل عقدة يسحب حالته المطلوبة من خادم دورياً، مثل Puppet وChef. | [6.7](06-automation-and-ai.md#topic-6.7) |
| Agentic AI | — | ذكاء اصطناعي يخطط وينفذ عدة خطوات عبر أدوات وواجهات برمجية (APIs) لتحقيق هدف، تحت ضوابط وموافقة بشرية. | [6.4](06-automation-and-ai.md#topic-6.4) |
| Agentless | — | أداة أتمتة تتصل بالأجهزة مباشرة عبر SSH أو NETCONF أو HTTPS دون تثبيت أي برنامج عليها، مثل Ansible. | [6.7](06-automation-and-ai.md#topic-6.7) |
| Agent (SNMP) | — | البرنامج الذي يعمل على الجهاز المُدار ويجيب عن طلبات SNMP ويرسل Traps/Informs إلى المدير (NMS). | [4.1](04-network-assurance.md#topic-4.1) |
| AI agent | — | وكيل برمجي مبني على نموذج لغوي يستدعي أدوات (مثل Ansible أو واجهات REST) لتنفيذ مهام تشغيلية؛ يحتاج حدود صلاحيات وسجلات تدقيق. | [6.7](06-automation-and-ai.md#topic-6.7) |
| AI Assistant | — | المساعد التحادثي في Catalyst Center: يجيب بلغة طبيعية عن حالة الشبكة ويلخص المشكلات ويقترح خطوات. | [4.5](04-network-assurance.md#topic-4.5) |
| AI Endpoint Analytics | — | تصنيف الأجهزة الطرفية (طابعة، كاميرا، هاتف) بالتعلم الآلي اعتماداً على بصماتها وسلوكها في الشبكة. | [4.5](04-network-assurance.md#topic-4.5) |
| AI Network Analytics | — | خدمة سحابية تتعلم خطوطاً أساسية ديناميكية لكل شبكة وتكشف الشذوذ بدلاً من العتبات الثابتة. | [4.5](04-network-assurance.md#topic-4.5) |
| Allowed VLAN list | — | قائمة الـ VLANs المسموح مرورها على Trunk؛ الكتابة بلا add تستبدل القائمة كلها، وهو خطأ شائع يقطع الخدمة. | [3.1.a](03-infrastructure.md#topic-3.1.a) |
| Alternate port | — | منفذ RSTP/MST محجوب يمثل مساراً بديلاً إلى الجذر، ويحل محل المنفذ الجذري فوراً عند فشله. | [3.1.c](03-infrastructure.md#topic-3.1.c) |
| Anomaly | — | سلوك يخرج عن خط الأساس المتعلَّم (مثل ارتفاع مفاجئ في زمن DHCP)، يكشفه Catalyst Center بالذكاء الاصطناعي. | [4.5](04-network-assurance.md#topic-4.5) |
| Ansible | — | أداة أتمتة مفتوحة المصدر بلا وكيل، تدفع الإعداد من عقدة تحكم عبر Playbooks مكتوبة بـ YAML وInventory للأجهزة. | [6.7](06-automation-and-ai.md#topic-6.7) |
| Anti-replay | — | ميزة IPsec ترفض الحزم المكررة أو القديمة بالاعتماد على أرقام التسلسل ونافذة الاستقبال. | [2.2.b](02-virtualization.md#topic-2.2.b) |
| Anti-spoofing | — | رفض الحزم الداخلة بعناوين مصدر لا يمكن أن تأتي من ذلك الاتجاه (عناوين خاصة أو عناوين شبكتك نفسها) عبر iACL أو uRPF. | [5.2.a](05-security.md#topic-5.2.a) |
| Antivirus / EPP | EPP | منصة حماية الجهاز الطرفي (Endpoint Protection Platform) التي تمنع البرمجيات الخبيثة المعروفة بالتواقيع والسلوك. | [5.4.b](05-security.md#topic-5.4.b) |
| Anycast gateway | — | بوابة افتراضية بالعنوان وعنوان MAC نفسيهما على كل Edge node في SD-Access، فيتنقل المضيف دون تغيير بوابته. | [1.3.a](01-architecture.md#topic-1.3.a) |
| Any-Source Multicast | ASM | نموذج البث المتعدد التقليدي: المستقبل ينضم إلى المجموعة (*,G) من أي مصدر، ويحتاج RP في PIM-SM. | [3.3.d](03-infrastructure.md#topic-3.3.d) |
| API | API | واجهة برمجة التطبيقات: عقد محدد يسمح لبرنامج بطلب بيانات أو تنفيذ عمليات على نظام آخر، غالباً REST فوق HTTPS. | [5.3](05-security.md#topic-5.3) |
| API key | — | مفتاح ثابت يعرّف التطبيق أمام الواجهة البرمجية؛ أضعف من الرمز قصير العمر ويجب حفظه خارج الكود. | [5.3](05-security.md#topic-5.3) |
| Applet (EEM) | — | سياسة EEM مكتوبة في الإعداد مباشرة: حدث واحد (event) وأفعال مرقمة بتسميات (action) تنفذ بالترتيب الأبجدي للتسميات. | [6.6](06-automation-and-ai.md#topic-6.6) |
| Application-Aware Routing | AAR | ميزة SD-WAN تختار النفق لكل تطبيق حسب قياسات BFD للفقد والتأخير والارتجاف مقابل SLA محدد. | [1.2.b](01-architecture.md#topic-1.2.b) |
| Application hosting / IOx | IOx | تشغيل حاويات أو تطبيقات طرف ثالث على راوترات وسويتشات IOS XE نفسها. | [2.1.a](02-virtualization.md#topic-2.1.a) |
| Application Visibility and Control | AVC | تعرّف التطبيق الحقيقي (لا المنفذ فقط) والتحكم فيه؛ ركن أساسي في الجدار الناري من الجيل التالي. | [5.4.c](05-security.md#topic-5.4.c) |
| Area Border Router | ABR | راوتر OSPF له واجهات في المنطقة 0 ومنطقة أخرى؛ ينشئ LSA النوع 3 وفيه يُطبق التلخيص (area range) والتصفية (filter-list). | [3.2.b](03-infrastructure.md#topic-3.2.b) |
| Area range | — | أمر التلخيص على ABR في OSPF؛ الخيار not-advertise يخفي البادئة بدلاً من تلخيصها. | [3.2.b](03-infrastructure.md#topic-3.2.b) |
| Area types | — | أنواع مناطق OSPF: عادية وStub وTotally stubby وNSSA وTotally NSSA؛ تختلف في أنواع LSA المسموح دخولها. | [3.2.a](03-infrastructure.md#topic-3.2.a) |
| Array (JSON) | — | قائمة مرتبة بين قوسين مربعين [ ] تفصل عناصرها فواصل، تقابل list في Python. | [6.2](06-automation-and-ai.md#topic-6.2) |
| AS path | — | سمة BGP إلزامية تسجل أرقام الأنظمة المستقلة التي عبرها المسار؛ المسار الأقصر مفضل وتمنع الحلقات. | [3.2.c](03-infrastructure.md#topic-3.2.c) |
| AS-path prepending | — | تكرار رقم AS الخاص في المسار المُعلَن لجعله يبدو أطول فيتجنبه الآخرون؛ أداة للتأثير على الحركة الداخلة. | [3.2.c](03-infrastructure.md#topic-3.2.c) |
| Assurance | — | وظيفة ضمان الشبكة في Catalyst Center: جمع القياسات وحساب مؤشرات الصحة وكشف المشكلات واقتراح الحلول. | [4.5](04-network-assurance.md#topic-4.5) |
| Asymmetric routing | — | ذهاب الحركة في مسار وعودتها في مسار آخر؛ قد تسببه PBR وتكسر الجدران النارية ذات الحالة وNAT. | [3.2.d](03-infrastructure.md#topic-3.2.d) |
| Asynchronous API | — | واجهة تعيد 202 ومعرّف مهمة فوراً ثم تنفذ العملية في الخلفية؛ يجب الاستعلام عن المهمة لمعرفة النتيجة. | [6.4](06-automation-and-ai.md#topic-6.4) |
| Attributes (BGP) | — | صفات المسار التي يقارنها BGP لاختيار الأفضل، مثل Weight وLocal Preference وAS path وOrigin وMED. | [3.2.c](03-infrastructure.md#topic-3.2.c) |
| Audit log | — | سجل تدقيق لكل استدعاء API (من، متى، ماذا غيّر)؛ ضروري لأمان الواجهات البرمجية والتحقيق. | [5.3](05-security.md#topic-5.3) |
| Augment (YANG) | — | إضافة عُقد إلى نموذج YANG آخر دون تعديله، مثل ietf-ip الذي يضيف عناوين IP إلى ietf-interfaces. | [6.3](06-automation-and-ai.md#topic-6.3) |
| Authentication | — | المصادقة: التحقق من هوية المستخدم أو الجهاز (من أنت؟) بكلمة مرور أو شهادة أو رمز. | [5.1.b](05-security.md#topic-5.1.b) |
| Authentication server | — | في 802.1X: خادم RADIUS (مثل ISE) الذي يتحقق من هوية الجهاز ويعيد قرار التفويض. | [5.4.b](05-security.md#topic-5.4.b) |
| Authenticator | — | في 802.1X: السويتش أو نقطة الوصول التي تتحكم بالمنفذ وتنقل رسائل EAP بين الجهاز وخادم RADIUS. | [5.4.b](05-security.md#topic-5.4.b) |
| Authorization | — | التفويض: تحديد ما يُسمح للمستخدم المُصادَق عليه بفعله، مثل مستوى الصلاحية أو الأوامر أو VLAN. | [5.1.b](05-security.md#topic-5.1.b) |
| Autonomous mode (SD-WAN) | — | وضع تشغيل راوتر IOS XE التقليدي بإعداد محلي من سطر الأوامر، مقابل Controller mode المُدار من SD-WAN Manager. | [1.2.a](01-architecture.md#topic-1.2.a) |
| Autonomous System | AS | مجموعة شبكات تحت إدارة واحدة وسياسة توجيه واحدة، يعرّفها رقم ASN من 16 أو 32 بت. | [3.2.c](03-infrastructure.md#topic-3.2.c) |

<a id="gl-b"></a>

### B

| المصطلح (English) | الاختصار | المعنى بالعربية | انظر القسم |
|---|---|---|---|
| Backbone area | Area 0 | المنطقة الفقرية في OSPF؛ يجب أن تتصل بها كل المناطق الأخرى مباشرة أو عبر Virtual link. | [3.2.b](03-infrastructure.md#topic-3.2.b) |
| Backhaul | — | نقل حركة الفرع إلى مركز البيانات أو المقر الرئيسي قبل خروجها للإنترنت أو السحابة، بدلاً من DIA. | [1.1.a](01-architecture.md#topic-1.1.a) |
| Baseline (CoPP) | — | قياس معدلات الحركة الطبيعية الموجهة إلى المعالج قبل وضع حدود CoPP، حتى لا تُسقط بروتوكولات التحكم المشروعة. | [5.2.b](05-security.md#topic-5.2.b) |
| Basic authentication | — | إرسال اسم المستخدم وكلمة المرور بترميز Base64 في ترويسة Authorization؛ مقبول فقط فوق TLS، ويُستخدم للحصول على رمز Catalyst Center. | [6.4](06-automation-and-ai.md#topic-6.4) |
| Best effort | BE | صنف الخدمة الافتراضي بلا أي ضمان (DSCP 0)؛ يحصل على ما يتبقى من عرض النطاق. | [1.4](01-architecture.md#topic-1.4) |
| Best Master Clock Algorithm | BMCA | خوارزمية PTP لاختيار الساعة الرئيسية بمقارنة priority1 ثم clockClass ثم الدقة (clockAccuracy) ثم التباين (offsetScaledLogVariance) ثم priority2 ثم هوية الساعة؛ الأدنى أفضل. | [3.3.a](03-infrastructure.md#topic-3.3.a) |
| Best path selection (BGP) | — | خطوات BGP المرتبة لاختيار أفضل مسار: Weight ثم Local Preference ثم المنشأ المحلي ثم AIGP (إن وُجدت) ثم AS path الأقصر ثم Origin ثم MED ثم eBGP قبل iBGP. | [3.2.c](03-infrastructure.md#topic-3.2.c) |
| BFD | BFD | بروتوكول كشف أعطال سريع؛ في SD-WAN يعمل داخل كل نفق IPsec لقياس الفقد والتأخير والارتجاف ولكشف سقوط النفق. | [1.2.a](01-architecture.md#topic-1.2.a) |
| BGP neighbor relationship | — | جلسة TCP 179 بين جارين يجب أن يتطابق فيها remote-as مع ASN الطرف الآخر وأن يكون الوصول متاحاً. | [3.2.c](03-infrastructure.md#topic-3.2.c) |
| Bidirectional PIM | PIM-BIDIR | نوع من PIM يبني شجرة مشتركة ثنائية الاتجاه فقط (بلا أشجار مصدر)، مناسب لكثرة المصادر والمستقبلين، ويعتمد على Designated Forwarder. | [3.3.d](03-infrastructure.md#topic-3.3.d) |
| Boolean (JSON) | — | القيمتان true وfalse بحروف صغيرة وبلا علامات تنصيص؛ تقابلان True وFalse في Python. | [6.2](06-automation-and-ai.md#topic-6.2) |
| Border Gateway Protocol | BGP | بروتوكول توجيه خارجي من نوع Path vector يعمل فوق TCP 179 لتبادل المسارات بين الأنظمة المستقلة. | [3.2.c](03-infrastructure.md#topic-3.2.c) |
| Border node | BN | عقدة حافة نسيج SD-Access التي تربطه بالشبكات الخارجية أو بشبكة تقليدية، وتنقل VN إلى VRF وSGT عند الخروج. | [1.3.a](01-architecture.md#topic-1.3.a) |
| Bottom-up / Top-down | — | منهجا استكشاف الأعطال حسب طبقات OSI: من الطبقة الفيزيائية صعوداً، أو من التطبيق نزولاً. | [4.1](04-network-assurance.md#topic-4.1) |
| Boundary clock | BC | ساعة PTP تستقبل الوقت من الرئيسية على منفذ (Slave) وتعيد توزيعه على منافذها الأخرى (Master)، فتنهي الرسائل وتولدها من جديد. | [3.3.a](03-infrastructure.md#topic-3.3.a) |
| Boundary (MST region) | — | منفذ يقع على حد منطقة MST ويتصل بسويتش في منطقة أخرى أو يشغل STP مختلفاً؛ عنده تُرى المنطقة كجسر واحد. | [3.1.c](03-infrastructure.md#topic-3.1.c) |
| BPDU | BPDU | رسالة بروتوكول الشجرة الممتدة التي تتبادلها السويتشات لانتخاب الجذر وتحديد أدوار المنافذ. | [3.1.c](03-infrastructure.md#topic-3.1.c) |
| BPDU guard | — | ميزة تضع منفذ PortFast في حالة err-disabled فور استقبال BPDU، لحماية المنافذ الطرفية من توصيل سويتش. | [3.1.c](03-infrastructure.md#topic-3.1.c) |
| Bridge domain | BD | نطاق طبقة ثانية في IOS XE يربط واجهات الخدمة (service instance) بـ VNI في VXLAN. | [2.3.b](02-virtualization.md#topic-2.3.b) |
| Bridge ID | BID | معرّف السويتش في STP: الأولوية (مع System ID extension) ثم عنوان MAC؛ الأقل يصبح الجذر. | [3.1.c](03-infrastructure.md#topic-3.1.c) |
| Brownout | — | تدهور جزئي في الوصلة (فقد أو تأخير مرتفع) دون انقطاع كامل؛ يكشفه SD-WAN عبر BFD ويتجنبه بـ AAR. | [1.2.b](01-architecture.md#topic-1.2.b) |
| Built-in variables (EEM) | — | متغيرات يملؤها EEM مثل $_syslog_msg و$_cli_msg و$_event_pub_sec. | [6.6](06-automation-and-ai.md#topic-6.6) |
| Bump in the wire | — | وصف للجدار الناري في الوضع الشفاف: يمرر الإطارات كجسر دون أن يكون قفزة توجيه، فلا تتغير عناوين الشبكة. | [5.4.c](05-security.md#topic-5.4.c) |

<a id="gl-c"></a>

### C

| المصطلح (English) | الاختصار | المعنى بالعربية | انظر القسم |
|---|---|---|---|
| Cache (Flexible NetFlow) | — | الجدول الذي يجمع فيه الجهاز سجلات التدفقات قبل تصديرها حسب المؤقتات. | [4.2](04-network-assurance.md#topic-4.2) |
| Calendar (hardware clock) | — | الساعة العتادية المدعومة ببطارية في الجهاز؛ يحدّثها الأمر ntp update-calendar من وقت NTP. | [3.3.a](03-infrastructure.md#topic-3.3.a) |
| Candidate datastore | — | مخزن إعداد NETCONF مؤقت تُعدَّل فيه التغييرات ثم تُعتمد كلها مرة واحدة بالعملية commit. | [4.6](04-network-assurance.md#topic-4.6) |
| Capabilities (NETCONF) | — | قائمة الميزات والنماذج التي يعلنها الطرفان في رسالة hello عند بدء جلسة NETCONF. | [4.6](04-network-assurance.md#topic-4.6) |
| Catalyst 8000V | — | راوتر IOS XE افتراضي يعمل VM على ESXi وKVM وفي السحابة العامة. | [2.1.b](02-virtualization.md#topic-2.1.b) |
| Catalyst Center | — | متحكم Cisco لشبكات المؤسسات (DNA Center سابقاً): تصميم وسياسات وتوفير وضمان مع واجهات Intent API وتحليلات بالذكاء الاصطناعي. | [4.5](04-network-assurance.md#topic-4.5) |
| Catalyst SD-WAN | — | حل Cisco للشبكة الواسعة المعرّفة بالبرمجيات (Viptela سابقاً) بمستويات إدارة وتحكم وبيانات منفصلة. | [1.2.a](01-architecture.md#topic-1.2.a) |
| Central WebAuth | CWA | مصادقة عبر صفحة ويب يستضيفها ISE: يُعاد توجيه المتصفح إليها ثم يرسل ISE تغيير تفويض (CoA). | [5.4.b](05-security.md#topic-5.4.b) |
| Certificate validation | — | تحقق العميل من شهادة الخادم (السلسلة والاسم والصلاحية) قبل إرسال بيانات الاعتماد؛ تعطيله بـ verify=False يفتح باب MITM. | [5.3](05-security.md#topic-5.3) |
| Change of Authorization | CoA | رسالة RADIUS (RFC 5176) يرسلها الخادم إلى السويتش لتغيير تفويض جلسة قائمة أو إنهائها، تتطلب aaa server radius dynamic-author. | [5.4.b](05-security.md#topic-5.4.b) |
| Check mode | — | تشغيل Ansible بـ --check --diff لمعرفة ما سيتغير دون تطبيقه فعلاً. | [6.7](06-automation-and-ai.md#topic-6.7) |
| Choice / case (YANG) | — | بنية تختار حالة واحدة فقط من عدة بدائل متنافية. | [6.3](06-automation-and-ai.md#topic-6.3) |
| Cisco Express Forwarding | CEF | آلية التمرير السريع في Cisco المبنية على FIB وجدول المجاورة؛ لكل VRF جدول FIB خاص. | [2.2.a](02-virtualization.md#topic-2.2.a) |
| Cisco Meta Data | CMD | ترويسة إيثرنت (EtherType 0x8909) تحمل SGT داخل الإطار في الوسم المضمن (Inline tagging) في TrustSec. | [5.4.d](05-security.md#topic-5.4.d) |
| CKN | CKN | اسم مفتاح الربط (Connectivity association Key Name) في MKA؛ يجب أن يتطابق بين الطرفين مع المفتاح نفسه. | [5.4.d](05-security.md#topic-5.4.d) |
| Class-Based Weighted Fair Queuing | CBWFQ | تخصيص حد أدنى مضمون من عرض النطاق لكل صنف عند الازدحام بالأمر bandwidth. | [1.4](01-architecture.md#topic-1.4) |
| class-default | — | الصنف الضمني في آخر كل Policy map يلتقط كل حركة لم تطابق صنفاً سابقاً. | [1.4](01-architecture.md#topic-1.4) |
| Classification (TrustSec) | — | إسناد SGT إلى المستخدم أو الجهاز ديناميكياً بعد 802.1X/MAB أو ثابتاً بربط IP أو VLAN أو منفذ. | [5.4.d](05-security.md#topic-5.4.d) |
| Class map | — | في MQC: يصنف الحركة بشروط match؛ match-any يكفيه شرط واحد وmatch-all يتطلب كل الشروط. | [1.4](01-architecture.md#topic-1.4) |
| Clock identity | — | معرّف فريد من 64 بت لكل ساعة PTP، يُستخدم كمعيار تعادل أخير في BMCA. | [3.3.a](03-infrastructure.md#topic-3.3.a) |
| Closed mode | — | أصرم أوضاع نشر 802.1X: لا حركة قبل المصادقة إطلاقاً عدا EAPoL. | [5.4.b](05-security.md#topic-5.4.b) |
| Cloud-managed | — | شبكة تُدار من لوحة سحابية (مثل Meraki) بدلاً من سطر الأوامر أو متحكم محلي. | [1.1.a](01-architecture.md#topic-1.1.a) |
| Cloud OnRamp | — | ميزات SD-WAN لتحسين الوصول إلى SaaS والسحابة العامة. | [1.2.b](01-architecture.md#topic-1.2.b) |
| Clustering (firewall) | — | تجميع عدة جدران نارية تعمل كجهاز منطقي واحد لتوزيع الحمل وزيادة الأداء، مقابل Active/Standby. | [5.4.c](05-security.md#topic-5.4.c) |
| Collector | — | الخادم الذي يستقبل سجلات NetFlow/IPFIX المُصدَّرة ويخزنها ويحللها. | [4.2](04-network-assurance.md#topic-4.2) |
| Color (SD-WAN) | — | وسم منطقي لنوع وصلة النقل في SD-WAN مثل mpls وbiz-internet وlte؛ جزء من هوية TLOC. | [1.2.a](01-architecture.md#topic-1.2.a) |
| Command and control | C2 | اتصال البرمجية الخبيثة بخادم المهاجم لتلقي الأوامر؛ يكشفه DNS security وتحليل التدفقات. | [5.4.a](05-security.md#topic-5.4.a) |
| Command authorization | — | تفويض كل أمر عبر TACACS+ قبل تنفيذه (aaa authorization commands)، مع مجموعات أوامر (Command sets) على الخادم. | [5.1.b](05-security.md#topic-5.1.b) |
| Community (SNMP) | — | سلسلة نصية تعمل ككلمة مرور مكشوفة في SNMPv1/v2c؛ لذلك يُفضَّل SNMPv3. | [4.1](04-network-assurance.md#topic-4.1) |
| Compliance (Catalyst Center) | — | مقارنة إعداد الأجهزة الفعلي بالمعتمد وبالصور الذهبية وكشف الانحراف. | [4.5](04-network-assurance.md#topic-4.5) |
| Conditional debug | — | تقييد مخرجات debug بشرط (واجهة أو عنوان أو مستخدم) حتى لا يُغرق المعالج؛ في IOS XE يوجد debug platform condition. | [4.1](04-network-assurance.md#topic-4.1) |
| Confidentiality | — | السرية: تشفير البيانات حتى لا يقرأها غير المصرح له؛ في IPsec يوفرها ESP بخوارزمية مثل AES. | [2.2.b](02-virtualization.md#topic-2.2.b) |
| config false | — | عقدة YANG للحالة التشغيلية للقراءة فقط (ro) لا تُكتب بالإعداد. | [6.3](06-automation-and-ai.md#topic-6.3) |
| Configuration drift | — | ابتعاد الإعداد الفعلي للأجهزة تدريجياً عن الإعداد المعتمد بسبب تعديلات يدوية؛ تعالجه أدوات إدارة الإعداد. | [6.7](06-automation-and-ai.md#topic-6.7) |
| Configuration management | — | إدارة الإعداد: فرض حالة مطلوبة ومتكررة على الأجهزة من مصدر واحد للحقيقة، مثل Ansible وPuppet وChef. | [6.7](06-automation-and-ai.md#topic-6.7) |
| Connection events | — | سجلات الجدار الناري لبداية الاتصالات ونهايتها مع القاعدة التي طابقتها؛ أول ما تفحصه عند استكشاف الأعطال. | [5.4.c](05-security.md#topic-5.4.c) |
| Consolidation | — | تجميع عدة خوادم أو وظائف شبكية على عتاد فيزيائي أقل بالافتراضية لتقليل التكلفة والطاقة. | [2.1.b](02-virtualization.md#topic-2.1.b) |
| Containers | — | حاويات تشارك نواة نظام المضيف وتعزل التطبيقات فقط؛ أخف من الأجهزة الافتراضية لكنها لا تشغل نظام تشغيل مختلفاً. | [2.1.a](02-virtualization.md#topic-2.1.a) |
| Container (YANG) | — | عقدة YANG تجمع عُقداً أخرى بلا قيمة خاصة بها، مثل interfaces. | [6.3](06-automation-and-ai.md#topic-6.3) |
| Content-Type / Accept | — | ترويستا HTTP: الأولى تصف صيغة جسم الطلب، والثانية الصيغة المطلوبة للرد؛ في RESTCONF القيمة application/yang-data+json. | [4.6](04-network-assurance.md#topic-4.6) |
| Control connections (SD-WAN) | — | اتصالات DTLS أو TLS دائمة بين WAN Edge وكل من Validator وManager وController. | [1.2.a](01-architecture.md#topic-1.2.a) |
| Controller mode | — | وضع راوتر IOS XE المُدار من SD-WAN Manager، يُفعَّل بالأمر controller-mode enable. | [1.2.a](01-architecture.md#topic-1.2.a) |
| Controller (SD-WAN) | — | عنصر مستوى التحكم في SD-WAN (vSmart سابقاً): يوزع مسارات OMP وTLOCs والمفاتيح والسياسات على الأطراف. | [1.2.a](01-architecture.md#topic-1.2.a) |
| Control node (Ansible) | — | الجهاز الذي يُثبَّت عليه Ansible وتُشغَّل منه Playbooks؛ الأجهزة المُدارة لا تحتاج شيئاً. | [6.7](06-automation-and-ai.md#topic-6.7) |
| Control plane | — | مستوى التحكم: البروتوكولات التي تبني الجداول وتتبادل المعلومات (OMP في SD-WAN، LISP في SD-Access، OSPF وBGP). | [1.3.a](01-architecture.md#topic-1.3.a) |
| Control-plane (IOS) | — | الواجهة المنطقية control-plane التي تُطبق عليها سياسة CoPP بـ service-policy input. | [5.2.b](05-security.md#topic-5.2.b) |
| Control-plane node | CP | عقدة SD-Access التي تعمل Map-Server/Map-Resolver لـ LISP وتحتفظ بقاعدة تتبع المضيفين. | [1.3.a](01-architecture.md#topic-1.3.a) |
| Control Plane Policing | CoPP | سياسة MQC تُطبق على control-plane لتحديد معدل الحركة الموجهة إلى المعالج وحمايته من الإغراق. | [5.2.b](05-security.md#topic-5.2.b) |
| Control Plane Protection | CPPr | امتداد لـ CoPP يقسم مستوى التحكم إلى واجهات فرعية (host وtransit وcef-exception) بسياسة لكل منها. | [5.2.b](05-security.md#topic-5.2.b) |
| Core layer | — | طبقة النواة: عمود فقري سريع من الطبقة الثالثة يربط كتل التوزيع، بلا سياسات ثقيلة. | [1.1.a](01-architecture.md#topic-1.1.a) |
| CoS | CoS | قيمة أولوية من 3 بت (0–7) في وسم 802.1Q، تُستخدم لـ QoS في الطبقة الثانية. | [1.4](01-architecture.md#topic-1.4) |
| Cost (OSPF) | — | مقياس OSPF = عرض النطاق المرجعي ÷ عرض نطاق الواجهة؛ المسار ذو مجموع التكلفة الأقل يُفضَّل. | [3.2.a](03-infrastructure.md#topic-3.2.a) |
| CPU pinning | — | ربط vCPU بنواة فيزيائية محددة لضمان أداء ثابت للأجهزة الافتراضية الحساسة مثل راوترات VNF. | [2.1.b](02-virtualization.md#topic-2.1.b) |
| CPU ready | — | الوقت الذي ينتظره vCPU جاهزاً للعمل دون نواة فيزيائية متاحة؛ ارتفاعه علامة على الإفراط في التخصيص. | [2.1.b](02-virtualization.md#topic-2.1.b) |
| Crypto map | — | أسلوب IPsec المبني على السياسة: ACL تحدد الحركة المهمة وتُربط الخريطة بالواجهة الخارجية. | [2.2.b](02-virtualization.md#topic-2.2.b) |
| CSRF / XSRF token | — | رمز مضاد لتزوير الطلبات يطلبه SD-WAN Manager في ترويسة X-XSRF-TOKEN لعمليات الكتابة. | [6.4](06-automation-and-ai.md#topic-6.4) |

<a id="gl-d"></a>

### D

| المصطلح (English) | الاختصار | المعنى بالعربية | انظر القسم |
|---|---|---|---|
| Data model | — | وصف منظم لبنية البيانات وأنواعها وقيودها (مثل YANG) يجعل الإعداد قابلاً للتحقق الآلي. | [6.3](06-automation-and-ai.md#topic-6.3) |
| Data plane | — | مستوى البيانات: تمرير حركة المستخدمين الفعلية (أنفاق IPsec في SD-WAN، VXLAN في SD-Access). | [1.3.a](01-architecture.md#topic-1.3.a) |
| Datastores (NETCONF) | — | مخازن الإعداد: running وcandidate وstartup؛ تحدد العملية أي مخزن تقرأ منه أو تكتب إليه. | [4.6](04-network-assurance.md#topic-4.6) |
| Debug | — | أوامر تعرض أحداث البروتوكول لحظياً؛ قوية لكنها تستهلك المعالج، فتُقيَّد بشرط وتُوجَّه إلى الذاكرة. | [4.1](04-network-assurance.md#topic-4.1) |
| Declarative vs procedural | — | التصريحي يصف الحالة النهائية المطلوبة (Puppet، Terraform)، والإجرائي يصف الخطوات بالترتيب (Playbook في Ansible). | [6.7](06-automation-and-ai.md#topic-6.7) |
| Decryption policy | — | سياسة فك تشفير TLS في الجدار الناري لفحص المحتوى المشفر، مع استثناءات للخصوصية والتطبيقات المثبتة الشهادات. | [5.4.c](05-security.md#topic-5.4.c) |
| Default gateway | — | عنوان الراوتر الذي يرسل إليه المضيف حركة الشبكات البعيدة؛ تجعله FHRP عنواناً افتراضياً متكرراً. | [3.3.c](03-infrastructure.md#topic-3.3.c) |
| Defense in depth | — | الدفاع بالعمق: طبقات حماية متعددة متداخلة (هوية، تقسيم، جدار ناري، IPS، حماية طرفية) فلا يكفي فشل طبقة واحدة للاختراق. | [5.4.a](05-security.md#topic-5.4.a) |
| Delay request-response | — | آلية PTP لقياس تأخير المسار من طرف إلى طرف بالرسائل Sync وDelay_Req وDelay_Resp. | [3.3.a](03-infrastructure.md#topic-3.3.a) |
| Deployment modes (802.1X) | — | أوضاع نشر 802.1X المرحلية: Monitor ثم Low-impact ثم Closed. | [5.4.b](05-security.md#topic-5.4.b) |
| Designated forwarder | DF | في PIM-BIDIR: الراوتر المنتخب على كل قطعة شبكة لتمرير الحركة نحو RP بدلاً من فحص RPF التقليدي. | [3.3.d](03-infrastructure.md#topic-3.3.d) |
| Designated port | — | المنفذ الذي يمرر الحركة على قطعة الشبكة في الاتجاه البعيد عن الجذر؛ لكل قطعة شبكة منفذ معيّن واحد. | [3.1.c](03-infrastructure.md#topic-3.1.c) |
| Deviation (YANG) | — | إعلان المصنّع أن جهازه لا يطبق جزءاً من نموذج معياري أو يطبقه بقيود مختلفة. | [6.3](06-automation-and-ai.md#topic-6.3) |
| Device administration | — | استخدام AAA للتحكم في دخول المسؤولين إلى الأجهزة نفسها، والبروتوكول المفضل له TACACS+. | [5.1.b](05-security.md#topic-5.1.b) |
| DF bit | — | بت Don't Fragment؛ ping بحجم كبير مع df-bit يكشف مشكلات MTU في الأنفاق. | [4.1](04-network-assurance.md#topic-4.1) |
| dict / list / tuple / set | — | أنواع بيانات Python: قاموس بمفاتيح، وقائمة مرتبة قابلة للتعديل، وصف غير قابل للتعديل، ومجموعة بلا تكرار. | [6.1](06-automation-and-ai.md#topic-6.1) |
| Diffusing Update Algorithm | DUAL | خوارزمية EIGRP التي تضمن مسارات خالية من الحلقات وتحسب Successor وFeasible successor. | [3.2.a](03-infrastructure.md#topic-3.2.a) |
| Digest (MST) | — | خلاصة حسابية لجدول ربط الـ VLANs بالنسخ؛ اختلافها يعني أن السويتشين في منطقتين مختلفتين. | [3.1.c](03-infrastructure.md#topic-3.1.c) |
| Direct Internet Access | DIA | خروج حركة الإنترنت والسحابة من الفرع مباشرة بدلاً من إرجاعها إلى المركز. | [1.2.b](01-architecture.md#topic-1.2.b) |
| Discard route | — | مسار إلى Null0 ينشئه الراوتر تلقائياً للعنوان الملخَّص لمنع الحلقات. | [3.2.b](03-infrastructure.md#topic-3.2.b) |
| Discard route (BGP network) | — | مسار ثابت إلى Null0 للبادئة المجمعة يجعلها موجودة بالضبط في جدول التوجيه، فيعلنها أمر network في BGP. | [3.2.c](03-infrastructure.md#topic-3.2.c) |
| Discovery (Catalyst Center) | — | اكتشاف الأجهزة القائمة وإضافتها إلى المخزون عبر CDP/LLDP أو نطاق عناوين، باستخدام SSH وSNMP. | [4.5](04-network-assurance.md#topic-4.5) |
| Distribution layer | — | طبقة التوزيع: تجمع سويتشات الوصول وتوفر البوابات والتلخيص والسياسات وحدود نطاقات الفشل. | [1.1.a](01-architecture.md#topic-1.1.a) |
| Divide and conquer | — | منهج استكشاف أعطال يبدأ من الطبقة الوسطى (مثل ping) ثم يتجه صعوداً أو نزولاً حسب النتيجة. | [4.1](04-network-assurance.md#topic-4.1) |
| DMI | DMI | واجهة نماذج البيانات (Data Model Interface) في IOS XE التي تخدم NETCONF وRESTCONF؛ عملياتها مثل confd وnginx وncsshd. | [4.6](04-network-assurance.md#topic-4.6) |
| DNA Center | — | الاسم السابق لـ Catalyst Center. | [4.5](04-network-assurance.md#topic-4.5) |
| Docstring | — | نص توثيقي بين ثلاث علامات تنصيص في بداية الملف أو الدالة في Python. | [6.1](06-automation-and-ai.md#topic-6.1) |
| Double tagging | — | هجوم قفز VLAN بإطار يحمل وسمين، يستغل تطابق VLAN الأصلية مع VLAN المهاجم؛ يُمنع بشبكة أصلية غير مستخدمة. | [3.1.a](03-infrastructure.md#topic-3.1.a) |
| Downloadable ACL | dACL | قائمة وصول يرسلها خادم RADIUS إلى السويتش بعد المصادقة لتطبق على جلسة الجهاز. | [5.4.b](05-security.md#topic-5.4.b) |
| DR / BDR | — | الراوتر المعيّن والاحتياطي على شبكات OSPF من نوع Broadcast؛ لا يُنتخبان على Point-to-point. | [3.2.b](03-infrastructure.md#topic-3.2.b) |
| DSCP | DSCP | حقل من 6 بت في ترويسة IP لتعليم الأولوية (مثل EF=46 للصوت، AF41=34 للفيديو، CS1=8 للحركة الدنيا). | [1.4](01-architecture.md#topic-1.4) |
| DTLS | DTLS | TLS فوق UDP؛ النقل الافتراضي لاتصالات التحكم في SD-WAN. | [1.2.a](01-architecture.md#topic-1.2.a) |
| Dual-active detection | DAD | آلية في StackWise Virtual أو VSS تكشف انفصال الرابط بين العضوين وتمنع بقاء نشطين معاً. | [2.1.c](02-virtualization.md#topic-2.1.c) |
| Dynamic baselines | — | خطوط أساس تتعلمها الخدمة لكل مقياس حسب الوقت والموقع بدلاً من عتبة ثابتة. | [4.5](04-network-assurance.md#topic-4.5) |
| Dynamic NAT | — | ترجمة العناوين الداخلية إلى عناوين من مجمع (pool) عند الطلب، واحد لواحد دون overload. | [3.3.b](03-infrastructure.md#topic-3.3.b) |
| Dynamic Trunking Protocol | DTP | بروتوكول Cisco للتفاوض على تشكيل Trunk؛ أوضاعه dynamic auto وdynamic desirable، ويُعطَّل بـ switchport nonegotiate. | [3.1.a](03-infrastructure.md#topic-3.1.a) |

<a id="gl-e"></a>

### E

| المصطلح (English) | الاختصار | المعنى بالعربية | انظر القسم |
|---|---|---|---|
| EAP | EAP | إطار المصادقة القابل للتوسيع الذي تنقل رسائله في 802.1X؛ له طرائق مثل EAP-TLS وPEAP. | [5.4.b](05-security.md#topic-5.4.b) |
| EAPoL | EAPoL | نقل رسائل EAP في إطارات إيثرنت بين الجهاز (Supplicant) والسويتش (Authenticator). | [5.4.b](05-security.md#topic-5.4.b) |
| EAP-TLS | — | طريقة EAP تعتمد شهادات من الطرفين؛ الأقوى لأنها لا تعتمد على كلمات مرور. | [5.4.b](05-security.md#topic-5.4.b) |
| East-West traffic | — | حركة بين الخوادم أو التطبيقات داخل مركز البيانات، مقابل North-South الداخلة والخارجة. | [1.1.a](01-architecture.md#topic-1.1.a) |
| ECMP | ECMP | موازنة الحمل على عدة مسارات متساوية التكلفة؛ أساس تصميم Spine-leaf والوصول الموجَّه. | [1.1.a](01-architecture.md#topic-1.1.a) |
| Edge node | — | سويتش الوصول في نسيج SD-Access: يصادق الأجهزة ويعمل ITR/ETR ويغلف الحركة في VXLAN ويطبق SGACL. | [1.3.a](01-architecture.md#topic-1.3.a) |
| edit-config / get-config / get | — | عمليات NETCONF: تعديل الإعداد، وقراءة الإعداد فقط، وقراءة الإعداد والحالة. | [4.6](04-network-assurance.md#topic-4.6) |
| EDR | EDR | كشف التهديدات على الأجهزة الطرفية والاستجابة لها بتسجيل السلوك والعزل والتحقيق. | [5.4.b](05-security.md#topic-5.4.b) |
| EEM server | — | المكوّن في IOS الذي يربط كاشفات الأحداث بالسياسات (Applets أو Tcl) ويشغلها. | [6.6](06-automation-and-ai.md#topic-6.6) |
| Egress Tunnel Router | ETR | في LISP: الراوتر الذي يسجل EIDs لدى Map-Server ويفك تغليف الحركة الواصلة إليها. | [2.3.a](02-virtualization.md#topic-2.3.a) |
| Embedded Event Manager | EEM | محرك أتمتة داخل IOS يراقب الأحداث (syslog، مؤقت، تتبع، أمر) وينفذ أفعالاً تلقائياً. | [6.6](06-automation-and-ai.md#topic-6.6) |
| Embedded Packet Capture | EPC | التقاط الحزم على الجهاز نفسه (monitor capture) دون حاسوب خارجي. | [4.3](04-network-assurance.md#topic-4.3) |
| Encapsulated Remote SPAN | ERSPAN | نسخ حركة منفذ وتغليفها في GRE لإرسالها عبر شبكة الطبقة الثالثة إلى محلل بعيد. | [4.3](04-network-assurance.md#topic-4.3) |
| Endpoint | — | الجهاز الطرفي: حاسوب أو هاتف أو طابعة أو كاميرا أو جهاز IoT يتصل بالشبكة. | [5.4.b](05-security.md#topic-5.4.b) |
| Endpoint Identifier | EID | في LISP: عنوان هوية المضيف الذي لا يتغير عند تنقله. | [2.3.a](02-virtualization.md#topic-2.3.a) |
| Enforcement (SGACL) | — | تطبيق قواعد SGACL عند الخروج (Egress) حسب SGT المصدر والوجهة. | [5.4.d](05-security.md#topic-5.4.d) |
| Enhanced Interior Gateway Routing Protocol | EIGRP | بروتوكول توجيه من نوع Advanced distance vector يستخدم DUAL ويدعم التحميل غير المتساوي. | [3.2.a](03-infrastructure.md#topic-3.2.a) |
| EoX | EoX | إعلانات نهاية البيع والدعم للأجهزة والبرمجيات، يعرضها Catalyst Center لكل جهاز في المخزون. | [4.5](04-network-assurance.md#topic-4.5) |
| err-disabled | — | حالة يغلق فيها السويتش المنفذ بسبب خطأ (BPDU guard، تعارض EtherChannel)؛ يحتاج shutdown/no shutdown أو errdisable recovery. | [3.1.c](03-infrastructure.md#topic-3.1.c) |
| ERSPAN ID | — | رقم الجلسة في ترويسة ERSPAN؛ يجب أن يتطابق بين المصدر والوجهة. | [4.3](04-network-assurance.md#topic-4.3) |
| ESP | ESP | بروتوكول IPsec (IP 50) الذي يوفر التشفير والسلامة؛ في وضع transport أو tunnel. | [2.2.b](02-virtualization.md#topic-2.2.b) |
| Established (BGP) | — | حالة جلسة BGP الناجحة؛ يظهر عندها عدد البادئات المستقبلة في عمود State/PfxRcd بدلاً من اسم الحالة. | [3.2.c](03-infrastructure.md#topic-3.2.c) |
| Established keyword | — | كلمة في ACL تسمح بحزم TCP التي تحمل ACK أو RST فقط، وهي تقليد بدائي للحالة. | [5.2.a](05-security.md#topic-5.2.a) |
| EtherChannel | — | تجميع عدة وصلات فيزيائية في وصلة منطقية واحدة (Port-channel) لزيادة السعة والتكرار. | [3.1.b](03-infrastructure.md#topic-3.1.b) |
| EtherType | — | حقل في إطار إيثرنت يحدد البروتوكول التالي، مثل 0x8100 لوسم 802.1Q و0x88F7 لـ PTP. | [3.1.a](03-infrastructure.md#topic-3.1.a) |
| Event detectors | — | مكونات EEM التي تراقب مصدر حدث معين (syslog، timer، cli، track، interface، snmp). | [6.6](06-automation-and-ai.md#topic-6.6) |
| Event (EEM) | — | سطر event في Applet يحدد المحفز: syslog pattern أو timer أو track أو cli أو interface أو none. | [6.6](06-automation-and-ai.md#topic-6.6) |
| Events / Webhooks | — | إشعارات يرسلها المتحكم إلى عنوان URL عند وقوع حدث بدلاً من أن يستعلم العميل دورياً. | [6.4](06-automation-and-ai.md#topic-6.4) |
| EVPN | EVPN | مستوى تحكم BGP لـ VXLAN يعلن عناوين MAC وIP بدلاً من الإغراق والتعلم. | [2.3.b](02-virtualization.md#topic-2.3.b) |
| Exceptions (Python) | — | أخطاء وقت التشغيل التي تُلتقط بـ try/except، مثل FileNotFoundError وKeyError. | [6.1](06-automation-and-ai.md#topic-6.1) |
| Exponential back-off | — | مضاعفة مدة الانتظار بين محاولات إعادة الطلب بعد 429 أو أخطاء مؤقتة. | [5.3](05-security.md#topic-5.3) |
| Extended node | — | سويتش صناعي أو مدمج يتصل بـ Edge node ويمد النسيج إلى أماكن لا تدعم الدور الكامل. | [1.3.a](01-architecture.md#topic-1.3.a) |
| Extended ping | — | ping بخيارات المصدر والحجم وبت DF والتكرار لاختبار MTU والتوجيه العائد. | [4.1](04-network-assurance.md#topic-4.1) |
| External Switch Tagging | EST | أسلوب وسم VLAN يقوم فيه السويتش الفيزيائي بكل الوسم والمنافذ نحو المضيف في وضع Access. | [2.1.c](02-virtualization.md#topic-2.1.c) |

<a id="gl-f"></a>

### F

| المصطلح (English) | الاختصار | المعنى بالعربية | انظر القسم |
|---|---|---|---|
| Fabric | — | النسيج: شبكة طبقة سفلية موجهة بسيطة تُبنى فوقها شبكة علوية منطقية (VXLAN/LISP) تتحكم فيها السياسات. | [1.1.a](01-architecture.md#topic-1.1.a) |
| Fabric roles | — | أدوار SD-Access: Control-plane node وBorder node وEdge node وIntermediate node وExtended node. | [1.3.a](01-architecture.md#topic-1.3.a) |
| Facility (syslog) | — | حقل في رسالة Syslog يحدد المصدر أو الفئة (مثل local7)، يُستخدم للفرز على الخادم. | [4.1](04-network-assurance.md#topic-4.1) |
| Facts (Ansible) | — | معلومات يجمعها Ansible عن الجهاز تلقائياً (الإصدار والواجهات)؛ تُعطّل بـ gather_facts: false للسرعة. | [6.7](06-automation-and-ai.md#topic-6.7) |
| Failure domain | — | نطاق الفشل: الجزء من الشبكة الذي يتأثر بعطل واحد؛ التصميم الجيد يصغّره. | [1.1.a](01-architecture.md#topic-1.1.a) |
| falseticker | — | مصدر NTP رفضته خوارزمية الاختيار لأن وقته لا يتفق مع الأغلبية، يُعلَّم بالرمز x. | [3.3.a](03-infrastructure.md#topic-3.3.a) |
| Fastpath (prefilter) | — | قاعدة Prefilter تمرر حركة موثوقة بلا فحص عميق لتوفير الأداء. | [5.4.c](05-security.md#topic-5.4.c) |
| Feasibility Condition | FC | شرط EIGRP: يكون الجار Feasible successor إذا كانت مسافته المُعلنة أقل من FD الحالية. | [3.2.a](03-infrastructure.md#topic-3.2.a) |
| Feasible Distance | FD | في EIGRP: أفضل مقياس كلي معروف من هذا الراوتر إلى الوجهة. | [3.2.a](03-infrastructure.md#topic-3.2.a) |
| Feasible Successor | FS | في EIGRP: مسار احتياطي خالٍ من الحلقات محسوب مسبقاً يُستخدم فوراً عند فشل Successor. | [3.2.a](03-infrastructure.md#topic-3.2.a) |
| Filtering (OSPF) | — | منع مسارات من الدخول إلى منطقة أو إلى جدول التوجيه عبر area filter-list أو distribute-list. | [3.2.b](03-infrastructure.md#topic-3.2.b) |
| Finite state machine (BGP) | FSM | حالات جلسة BGP: Idle ثم Connect ثم Active ثم OpenSent ثم OpenConfirm ثم Established. | [3.2.c](03-infrastructure.md#topic-3.2.c) |
| First Hop Redundancy Protocol | FHRP | بروتوكولات تجعل البوابة الافتراضية عنواناً افتراضياً يشترك فيه أكثر من راوتر، مثل HSRP وVRRP وGLBP. | [3.3.c](03-infrastructure.md#topic-3.3.c) |
| First-Hop Router | FHR | في البث المتعدد: الراوتر المتصل مباشرة بالمصدر، يسجّل المصدر لدى RP برسائل Register. | [3.3.d](03-infrastructure.md#topic-3.3.d) |
| Flapping | — | تأرجح حالة متكرر (مسار أو واجهة أو تتبع) بين Up وDown؛ يُخفَّف بمؤقتات delay في track. | [4.4](04-network-assurance.md#topic-4.4) |
| Flexible NetFlow | FNF | إصدار NetFlow المرن في IOS XE: تعريف السجل والمصدِّر والمراقب منفصلة ثم ربط المراقب بالواجهة. | [4.2](04-network-assurance.md#topic-4.2) |
| Floating static route | — | مسار ثابت احتياطي بمسافة إدارية أعلى من المسار الأساسي، يدخل الجدول فقط عند سقوطه. | [4.4](04-network-assurance.md#topic-4.4) |
| Flood and learn | — | أسلوب VXLAN الأصلي: إغراق حركة BUM وتعلم عناوين MAC من البيانات، دون مستوى تحكم مثل EVPN. | [2.3.b](02-virtualization.md#topic-2.3.b) |
| Flow | — | التدفق: مجموعة حزم تشترك في الحقول المفتاحية نفسها (المصدر والوجهة والمنافذ والبروتوكول والواجهة). | [4.2](04-network-assurance.md#topic-4.2) |
| Flow exporter | — | في FNF: يحدد وجهة التصدير والمصدر ومنفذ UDP والبروتوكول (NetFlow v9 أو IPFIX). | [4.2](04-network-assurance.md#topic-4.2) |
| Flow exporter statistics | — | عدادات الحزم المُرسلة والفاشلة إلى المجمّع، أول ما يُفحص إذا لم تصل البيانات. | [4.2](04-network-assurance.md#topic-4.2) |
| Flow monitor | — | في FNF: يربط السجل والمصدِّر وإعدادات الذاكرة، ويُطبق على الواجهة باتجاه input أو output. | [4.2](04-network-assurance.md#topic-4.2) |
| Flow record | — | في FNF: يحدد الحقول المفتاحية (match) والحقول غير المفتاحية (collect). | [4.2](04-network-assurance.md#topic-4.2) |
| Front-door VRF | FVRF | VRF تقع فيه الواجهة الخارجية للنفق، فيُفصل جدول توجيه النقل عن جدول الحركة الداخلية. | [2.2.b](02-virtualization.md#topic-2.2.b) |
| f-string | — | نص منسق في Python يبدأ بـ f ويضع المتغيرات بين { } مثل f"{name} is down". | [6.1](06-automation-and-ai.md#topic-6.1) |
| FTD / FMC / FDM | — | صورة Firewall Threat Defense، ومركز إدارتها Management Center، والمدير المحلي Device Manager. | [5.4.c](05-security.md#topic-5.4.c) |
| Full mesh | — | ربط كل عقدة بكل عقدة أخرى؛ مكلف ولا يتوسع، لذلك يُستبدل بالتصميم الهرمي أو Spine-leaf. | [1.1.a](01-architecture.md#topic-1.1.a) |
| Functions (Python) | — | كتل كود قابلة لإعادة الاستخدام تُعرَّف بـ def وتعيد قيمة بـ return. | [6.1](06-automation-and-ai.md#topic-6.1) |
| Fusion router | — | راوتر خارج النسيج يسرّب المسارات بين VNs والخدمات المشتركة (DHCP وDNS وISE) عبر VRF-lite وBGP. | [1.3.a](01-architecture.md#topic-1.3.a) |

<a id="gl-g"></a>

### G

| المصطلح (English) | الاختصار | المعنى بالعربية | انظر القسم |
|---|---|---|---|
| G.8275.x | — | ملفات PTP من ITU-T لشبكات الاتصالات (G.8275.1 بدعم كامل على كل قفزة وG.8275.2 بدعم جزئي). | [3.3.a](03-infrastructure.md#topic-3.3.a) |
| Generative AI | GenAI | نماذج تولد نصاً أو كوداً أو ملخصات؛ تُستخدم في المساعدات التشغيلية وتحتاج تحققاً بشرياً من مخرجاتها. | [6.4](06-automation-and-ai.md#topic-6.4) |
| Generic Routing Encapsulation | GRE | بروتوكول أنفاق (IP 47) يغلف أي بروتوكول بما فيه البث المتعدد والتوجيه الديناميكي، بلا تشفير. | [2.2.b](02-virtualization.md#topic-2.2.b) |
| GLBP | GLBP | بروتوكول Cisco لتكرار البوابة مع توزيع الحمل بعدة عناوين MAC افتراضية على عنوان IP واحد. | [1.1.b](01-architecture.md#topic-1.1.b) |
| Grandmaster clock | GM | مصدر الوقت الأعلى في نطاق PTP، تختاره خوارزمية BMCA. | [3.3.a](03-infrastructure.md#topic-3.3.a) |
| Group address (multicast) | — | عنوان مجموعة البث المتعدد من النطاق 224.0.0.0/4؛ النطاق 239.0.0.0/8 للاستخدام الخاص و232.0.0.0/8 لـ SSM. | [3.3.d](03-infrastructure.md#topic-3.3.d) |
| Grouping / uses (YANG) | — | تعريف مجموعة عقد قابلة لإعادة الاستخدام ثم إدراجها بـ uses. | [6.3](06-automation-and-ai.md#topic-6.3) |
| Group Policy ID | GPID | الحقل في ترويسة VXLAN-GPO الذي يحمل SGT في SD-Access. | [1.3.a](01-architecture.md#topic-1.3.a) |
| Group Policy Option | VXLAN-GPO | امتداد لترويسة VXLAN يضيف حقل مجموعة السياسة لنقل SGT مع كل حزمة. | [1.3.a](01-architecture.md#topic-1.3.a) |
| Group (SNMPv3) | — | مجموعة SNMPv3 تحدد مستوى الأمان (noauth أو auth أو priv) والـ Views المسموحة لأعضائها. | [4.1](04-network-assurance.md#topic-4.1) |
| Guest OS | — | نظام التشغيل الذي يعمل داخل الجهاز الافتراضي، مثل IOS XE في Catalyst 8000V. | [2.1.b](02-virtualization.md#topic-2.1.b) |
| Guest Shell | — | حاوية Linux داخل IOS XE لتشغيل سكربتات Python على الجهاز نفسه. | [6.1](06-automation-and-ai.md#topic-6.1) |

<a id="gl-h"></a>

### H

| المصطلح (English) | الاختصار | المعنى بالعربية | انظر القسم |
|---|---|---|---|
| Hash (EtherChannel) | — | دالة توزيع الحمل على أعضاء القناة حسب حقول مثل src-dst-ip؛ التدفق الواحد يبقى على عضو واحد. | [3.1.b](03-infrastructure.md#topic-3.1.b) |
| Head-end / Ingress replication | — | نسخ VTEP لحركة BUM ككتل أحادية إلى كل VTEP بعيد بدلاً من استخدام بث متعدد في الطبقة السفلية. | [2.3.b](02-virtualization.md#topic-2.3.b) |
| Health scores | — | مؤشرات صحة من 1 إلى 10 للأجهزة والعملاء والتطبيقات في Catalyst Center Assurance. | [4.5](04-network-assurance.md#topic-4.5) |
| Hello / Hold timers (HSRP) | — | مؤقتات HSRP الافتراضية 3 ثوانٍ للـ Hello و10 للانتظار. | [3.3.c](03-infrastructure.md#topic-3.3.c) |
| Hierarchical QoS | HQoS | سياسة أب تشكّل الحركة إلى سرعة الخط المتعاقد عليه، وسياسة ابن تقسم السعة بين الأصناف داخلها. | [1.4](01-architecture.md#topic-1.4) |
| Hierarchy | — | مبدأ تقسيم الشبكة إلى طبقات لكل منها وظيفة محددة؛ أساس التصميم الهرمي. | [1.1.a](01-architecture.md#topic-1.1.a) |
| High Availability | HA | قدرة الشبكة على الاستمرار رغم الأعطال عبر التكرار وFHRP وSSO وتقارب سريع. | [1.1.b](01-architecture.md#topic-1.1.b) |
| Hop-by-hop encryption | — | تشفير MACsec على كل وصلة على حدة؛ تُفك الحزمة وتُعاد في كل سويتش، بخلاف IPsec من طرف إلى طرف. | [5.4.d](05-security.md#topic-5.4.d) |
| Host modes | — | أوضاع منفذ 802.1X: single-host وmulti-host وmulti-domain (بيانات وصوت) وmulti-auth. | [5.4.b](05-security.md#topic-5.4.b) |
| Host Tracking Database | HTDB | قاعدة بيانات Control-plane node التي تربط EID (عنوان المضيف) بـ RLOC (العقدة التي خلفها). | [1.3.a](01-architecture.md#topic-1.3.a) |
| Hot-standby (LACP) | — | عضو LACP زائد على حد الأعضاء النشطين (8) ينتظر جاهزاً ليحل محل عضو يفشل، يظهر بالرمز H. | [3.1.b](03-infrastructure.md#topic-3.1.b) |
| Hot Standby Router Protocol | HSRP | بروتوكول Cisco لتكرار البوابة؛ Active وStandby، أولوية افتراضية 100، الإصدار 2 يستخدم 224.0.0.102. | [3.3.c](03-infrastructure.md#topic-3.3.c) |
| HTTP 200 OK | — | نجحت القراءة وفي جسم الرد بيانات؛ وفي Catalyst Center قد يكون الرد 200 بينما المهمة نفسها فشلت، فافحص isError. | [6.5](06-automation-and-ai.md#topic-6.5) |
| HTTP 201 Created | — | أُنشئ مورد جديد بنجاح (مثلاً POST في RESTCONF لإنشاء واجهة). | [6.5](06-automation-and-ai.md#topic-6.5) |
| HTTP 202 Accepted | — | قُبل الطلب وبدأت مهمة غير متزامنة؛ يعيد Catalyst Center معرّف taskId تستعلم عنه لاحقاً. | [6.5](06-automation-and-ai.md#topic-6.5) |
| HTTP 204 No Content | — | طُبّق التغيير ولا يوجد جسم في الرد؛ الرد المعتاد لعمليات PATCH وPUT وDELETE الناجحة في RESTCONF. | [6.5](06-automation-and-ai.md#topic-6.5) |
| HTTP 400 Bad Request | — | جسم الطلب غير صالح (JSON مكسور أو قيمة خارج النموذج)، مثل error-tag: malformed-message. | [6.5](06-automation-and-ai.md#topic-6.5) |
| HTTP 401 Unauthorized | — | بيانات الاعتماد أو الرمز (Token) مفقود أو خاطئ أو منتهي الصلاحية. | [6.5](06-automation-and-ai.md#topic-6.5) |
| HTTP 403 Forbidden | — | المستخدم مُصادَق عليه لكنه لا يملك صلاحية العملية المطلوبة (access-denied). | [6.5](06-automation-and-ai.md#topic-6.5) |
| HTTP 404 Not Found | — | المسار (URI) خاطئ أو المورد غير موجود، مثل واجهة غير موجودة أو اسم واجهة بشرطة مائلة غير مرمّزة. | [6.5](06-automation-and-ai.md#topic-6.5) |
| HTTP 409 Conflict | — | تعارض مع الحالة الحالية، مثل إنشاء مورد موجود أصلاً (error-tag: data-exists). | [6.5](06-automation-and-ai.md#topic-6.5) |
| HTTP 415 Unsupported Media Type | — | ترويسة Content-Type لا يقبلها الخادم، مثل إرسال application/json إلى RESTCONF بدلاً من application/yang-data+json (وقد يرد بعض الإصدارات بـ 406 لترويسة Accept خاطئة). | [6.5](06-automation-and-ai.md#topic-6.5) |
| HTTP 429 Too Many Requests | — | تجاوز العميل حد المعدل (Rate limit)؛ انتظر المدة في ترويسة Retry-After. | [5.3](05-security.md#topic-5.3) |
| HTTP 500 Internal Server Error | — | خطأ داخلي في الخادم أو الجهاز؛ ليس خطأ في صيغة طلبك بالضرورة. | [6.5](06-automation-and-ai.md#topic-6.5) |
| Hub-and-spoke | — | طوبولوجيا تمر فيها حركة الفروع عبر موقع مركزي؛ يمكن فرضها في SD-WAN بسياسة تحكم. | [1.2.a](01-architecture.md#topic-1.2.a) |
| Hybrid cloud | — | مزيج من مركز بيانات خاص وسحابة عامة متصلين ويعملان معاً. | [1.1.a](01-architecture.md#topic-1.1.a) |
| Hyper-V | — | المشرف الافتراضي من Microsoft من النوع الأول، يعمل فيه نظام Windows كقسم أب (Parent partition). | [2.1.a](02-virtualization.md#topic-2.1.a) |
| Hypervisor | — | المشرف الافتراضي: طبقة برمجية تقسم موارد العتاد بين أجهزة افتراضية معزولة. | [2.1.a](02-virtualization.md#topic-2.1.a) |
| Hypervisor overhead | — | الموارد التي يستهلكها المشرف نفسه، وتُطرح من المتاح للأجهزة الافتراضية. | [2.1.a](02-virtualization.md#topic-2.1.a) |

<a id="gl-i"></a>

### I

| المصطلح (English) | الاختصار | المعنى بالعربية | انظر القسم |
|---|---|---|---|
| icmp-echo | — | أبسط عمليات IP SLA: ping دوري يقيس الوصول وRTT. | [4.4](04-network-assurance.md#topic-4.4) |
| Idempotent | — | عملية تعطي النتيجة نفسها مهما تكررت، مثل GET وPUT وDELETE، بخلاف POST؛ مبدأ أساسي في الأتمتة. | [6.5](06-automation-and-ai.md#topic-6.5) |
| Identity-based firewall | — | قواعد جدار ناري مبنية على المستخدم أو المجموعة بدلاً من عنوان IP فقط. | [5.4.c](05-security.md#topic-5.4.c) |
| Identity Services Engine | ISE | خادم سياسات Cisco لـ 802.1X وMAB والضيوف والوضع والتصنيف وTrustSec. | [5.4.b](05-security.md#topic-5.4.b) |
| Idle / Active (BGP) | — | حالتان تعنيان أن الجلسة لم تنجح: Idle (Admin) معطلة يدوياً، وActive تحاول TCP بلا نجاح. | [3.2.c](03-infrastructure.md#topic-3.2.c) |
| IGMP snooping | — | تنصت السويتش على رسائل IGMP لإرسال البث المتعدد إلى المنافذ المهتمة فقط بدلاً من إغراق VLAN. | [3.3.d](03-infrastructure.md#topic-3.3.d) |
| IKEv2 | IKEv2 | بروتوكول تبادل المفاتيح لـ IPsec (RFC 7296) برسائل IKE_SA_INIT وIKE_AUTH على UDP 500، أو 4500 مع NAT. | [2.2.b](02-virtualization.md#topic-2.2.b) |
| Implicit deny | — | القاعدة الضمنية في آخر كل ACL التي ترفض كل ما لم يُسمح به صراحة. | [5.2.a](05-security.md#topic-5.2.a) |
| Inactive timeout | — | مؤقت في FNF يُصدِّر التدفق ويحذفه من الذاكرة إذا لم تصل له حزم خلال المدة. | [4.2](04-network-assurance.md#topic-4.2) |
| Incremental migration | — | هجرة إلى SD-Access بنقل سويتشات وشبكات تدريجياً مع Layer 2 handoff، مقابل البناء المتوازي. | [1.3.b](01-architecture.md#topic-1.3.b) |
| Indentation (Python) | — | المسافات البادئة التي تحدد الكتل في Python؛ الخطأ فيها يسبب IndentationError. | [6.1](06-automation-and-ai.md#topic-6.1) |
| Infrastructure ACL | iACL | قائمة وصول على حافة الشبكة تحمي عناوين البنية التحتية وتسمح فقط ببروتوكولات التحكم المطلوبة. | [5.2.a](05-security.md#topic-5.2.a) |
| Ingress Tunnel Router | ITR | في LISP: الراوتر الذي يستقبل حركة المضيف ويستعلم عن RLOC ويغلف الحزمة نحوه. | [2.3.a](02-virtualization.md#topic-2.3.a) |
| Inline sets | — | أزواج واجهات في الجدار الناري تعمل IPS بنمط مضمن دون توجيه أو جسر. | [5.4.c](05-security.md#topic-5.4.c) |
| Inline tagging | — | نقل SGT داخل كل إطار (CMD) بين أجهزة تدعم TrustSec عتادياً. | [1.3.b](01-architecture.md#topic-1.3.b) |
| Input validation | — | التحقق من صحة مدخلات الواجهة البرمجية ونوعها وحدودها قبل معالجتها. | [5.3](05-security.md#topic-5.3) |
| In-Service Software Upgrade | ISSU | ترقية نظام التشغيل على جهاز بمشرفين أو عضوين دون إيقاف التمرير. | [1.1.b](01-architecture.md#topic-1.1.b) |
| Inside local / Inside global | — | في NAT: العنوان الخاص الحقيقي للمضيف الداخلي، والعنوان العام الذي يظهر به للخارج. | [3.3.b](03-infrastructure.md#topic-3.3.b) |
| Instance ID (LISP) | IID | رقم يفصل جداول EID لكل VRF أو VN في LISP، مثل IID 4099. | [2.3.a](02-virtualization.md#topic-2.3.a) |
| Integrity | — | السلامة: التأكد من عدم تعديل الحزمة أثناء النقل بخوارزمية HMAC مثل SHA-256. | [2.2.b](02-virtualization.md#topic-2.2.b) |
| Intelligent Capture | — | التقاط حزم لاسلكية لحظي لعميل معين من نقاط الوصول في Catalyst Center. | [4.5](04-network-assurance.md#topic-4.5) |
| Intent API | — | واجهة Catalyst Center الشمالية بصيغة REST/JSON تحت /dna/intent/api/v1. | [6.4](06-automation-and-ai.md#topic-6.4) |
| Intent-Based Networking | IBN | الشبكة القائمة على النية: يعبّر المسؤول عن الهدف التجاري فيترجمه المتحكم إلى إعدادات ويتحقق منه باستمرار. | [4.5](04-network-assurance.md#topic-4.5) |
| Intermediate node | — | سويتش داخل النسيج يمرر حزم الطبقة السفلية فقط دون فهم VXLAN أو LISP. | [1.3.a](01-architecture.md#topic-1.3.a) |
| Internal segmentation | — | وضع جدار ناري داخل الشبكة بين المناطق (مثل OT وتقنية المعلومات) لا على حافتها فقط. | [5.4.c](05-security.md#topic-5.4.c) |
| Internal Spanning Tree | IST | النسخة 0 في MST التي تعمل داخل المنطقة وتتواصل مع خارجها. | [3.1.c](03-infrastructure.md#topic-3.1.c) |
| Internet Group Management Protocol | IGMP | بروتوكول بين المضيف والراوتر للانضمام إلى مجموعات البث المتعدد؛ v2 للانضمام إلى (*,G) وv3 يضيف تحديد المصدر. | [3.3.d](03-infrastructure.md#topic-3.3.d) |
| Intrusion events | — | سجلات IPS في الجدار الناري لكل توقيع طابق حركة، مع قرار الحظر أو التنبيه. | [5.4.c](05-security.md#topic-5.4.c) |
| Intrusion Prevention System | IPS | نظام يفحص الحركة مضمناً ويحظر الهجمات المطابقة للتواقيع، بخلاف IDS الذي ينبّه فقط. | [5.4.a](05-security.md#topic-5.4.a) |
| Inventory (Ansible) | — | ملف يحدد الأجهزة ومجموعاتها ومتغيرات الاتصال بها، بصيغة INI أو YAML. | [6.7](06-automation-and-ai.md#topic-6.7) |
| IOC | IOC | مؤشرات الاختراق: أدلة مثل هاش ملف أو نطاق أو عنوان خبيث معروف. | [5.4.a](05-security.md#topic-5.4.a) |
| IOMMU | IOMMU | وحدة إدارة ذاكرة الإدخال والإخراج التي تسمح بتمرير الأجهزة (PCI passthrough وSR-IOV) إلى VMs بأمان. | [2.1.a](02-virtualization.md#topic-2.1.a) |
| IOS XE | — | نظام تشغيل Cisco الحديث المبني على Linux لسويتشات Catalyst 9000 وراوترات Catalyst 8000 ومتحكمات 9800. | [1.1.a](01-architecture.md#topic-1.1.a) |
| IPFIX | IPFIX | المعيار المفتوح لتصدير التدفقات (RFC 7011) المشتق من NetFlow v9. | [4.2](04-network-assurance.md#topic-4.2) |
| IP pool (SD-Access) | — | شبكة فرعية تُخصص لـ VN في النسيج، ولها بوابة Anycast على كل Edge node. | [1.3.a](01-architecture.md#topic-1.3.a) |
| IPsec | IPsec | مجموعة بروتوكولات لحماية حركة IP بالسرية والسلامة والمصادقة ومنع الإعادة، عبر ESP. | [2.2.b](02-virtualization.md#topic-2.2.b) |
| IPsec profile | — | ملف يربط transform set وملف IKEv2 ويُطبَّق على واجهة النفق بـ tunnel protection. | [2.2.b](02-virtualization.md#topic-2.2.b) |
| IP SLA | IP SLA | عمليات قياس نشطة يولدها الراوتر (icmp-echo وudp-jitter وغيرها) لقياس التوفر والتأخير والارتجاف. | [4.4](04-network-assurance.md#topic-4.4) |
| IP SLA Responder | — | ميزة على الجهاز البعيد ترد على عمليات IP SLA وتضيف طوابع زمنية لدقة أعلى، تلزم لـ udp-jitter. | [4.4](04-network-assurance.md#topic-4.4) |
| IP-to-SGT | — | ربط ثابت بين عنوان IP وSGT، مثل cts role-based sgt-map، يُستخدم للخوادم. | [5.4.d](05-security.md#topic-5.4.d) |
| IS-IS underlay | — | بروتوكول IS-IS المستخدم عادة للطبقة السفلية في SD-Access عبر LAN Automation. | [1.3.a](01-architecture.md#topic-1.3.a) |

<a id="gl-j"></a>

### J

| المصطلح (English) | الاختصار | المعنى بالعربية | انظر القسم |
|---|---|---|---|
| Jitter | — | الارتجاف: التغير في التأخير بين الحزم المتتالية؛ يضر الصوت والفيديو، ويقيسه IP SLA udp-jitter. | [4.4](04-network-assurance.md#topic-4.4) |
| JSESSIONID | — | كوكي الجلسة الذي يعيده SD-WAN Manager بعد تسجيل الدخول في /j_security_check ويُرسل مع كل طلب لاحق. | [6.4](06-automation-and-ai.md#topic-6.4) |
| JSON | JSON | صيغة نصية لتبادل البيانات تتكون من كائنات { } ومصفوفات [ ] وقيم؛ المفاتيح والنصوص بعلامات تنصيص مزدوجة فقط. | [6.2](06-automation-and-ai.md#topic-6.2) |
| json.load / json.loads | — | تحويل JSON إلى كائنات Python من ملف أو من نص؛ وعكسهما json.dump وjson.dumps. | [6.2](06-automation-and-ai.md#topic-6.2) |
| Jump host | — | خادم وسيط محمي يدخل منه المسؤولون إلى الأجهزة، فتسمح ACL الإدارة بعنوانه فقط. | [5.2.a](05-security.md#topic-5.2.a) |

<a id="gl-k"></a>

### K

| المصطلح (English) | الاختصار | المعنى بالعربية | انظر القسم |
|---|---|---|---|
| Keepalives (GRE) | — | رسائل اختيارية تجعل حالة بروتوكول نفق GRE تسقط عند انقطاع الطرف البعيد. | [2.2.b](02-virtualization.md#topic-2.2.b) |
| Key fields / Non-key fields | — | في FNF: الحقول المفتاحية (match) تميز التدفقات عن بعضها، وغير المفتاحية (collect) تُجمع فقط كالعدادات. | [4.2](04-network-assurance.md#topic-4.2) |
| KVM | KVM | مشرف افتراضي مدمج في نواة Linux يصنفه معظم المراجع (ومنها مواد Cisco) من النوع الأول، ويصفه بعضهم بالهجين؛ يُدار عادة بـ libvirt وvirsh. | [2.1.a](02-virtualization.md#topic-2.1.a) |

<a id="gl-l"></a>

### L

| المصطلح (English) | الاختصار | المعنى بالعربية | انظر القسم |
|---|---|---|---|
| LAN Automation | — | ميزة Catalyst Center لبناء الطبقة السفلية لـ SD-Access تلقائياً (IS-IS والعناوين) عبر PnP. | [1.3.a](01-architecture.md#topic-1.3.a) |
| Last-Hop Router | LHR | الراوتر المتصل بالمستقبلين؛ يستقبل IGMP ويرسل PIM Join نحو RP ثم قد يتحول إلى شجرة المصدر. | [3.3.d](03-infrastructure.md#topic-3.3.d) |
| Layer 2 handoff | — | ربط VN في النسيج بـ VLAN تقليدية على Border node أثناء الهجرة، فيبقى المضيفون في الشبكة الفرعية نفسها. | [1.3.b](01-architecture.md#topic-1.3.b) |
| Layer 3 EtherChannel | — | قناة Port-channel موجهة (no switchport) لها عنوان IP، تُستخدم بين التوزيع والنواة. | [3.1.b](03-infrastructure.md#topic-3.1.b) |
| Layer 3 handoff | — | ربط كل VN بـ VRF على Border node عبر واجهة فرعية وجلسة BGP مع Fusion router. | [1.3.b](01-architecture.md#topic-1.3.b) |
| Leaf / leaf-list (YANG) | — | leaf عقدة لها قيمة واحدة من نوع محدد، وleaf-list قائمة قيم من النوع نفسه. | [6.3](06-automation-and-ai.md#topic-6.3) |
| Leaf / Spine | — | في تصميم Clos: Leaf تتصل بها الخوادم، وكل Leaf تتصل بكل Spine، فيكون المسار بين أي Leaf وأخرى قفزتين. | [1.1.a](01-architecture.md#topic-1.1.a) |
| Least privilege | — | مبدأ منح الحساب أو الرمز الحد الأدنى من الصلاحيات اللازمة فقط (مثل Observer للقراءة). | [5.3](05-security.md#topic-5.3) |
| libvirt / virsh | — | مكتبة إدارة الافتراضية في Linux وأداة سطر أوامرها لإنشاء الأجهزة الافتراضية وتشغيلها. | [2.1.a](02-virtualization.md#topic-2.1.a) |
| Limit / Reservation / Shares | — | ضوابط موارد VM: حد أعلى، وحد أدنى مضمون، ووزن نسبي عند التنافس. | [2.1.b](02-virtualization.md#topic-2.1.b) |
| Line (console / VTY / AUX) | — | خطوط الوصول الإداري: Console للمنفذ المحلي، VTY للجلسات الشبكية (SSH)، AUX للمودم. | [5.1.a](05-security.md#topic-5.1.a) |
| Line hardening | — | تقوية خطوط الوصول: SSH فقط، وaccess-class، وexec-timeout، وlogin local أو AAA. | [5.1.a](05-security.md#topic-5.1.a) |
| Link Aggregation Control Protocol | LACP | بروتوكول IEEE للتفاوض على EtherChannel؛ أوضاعه active وpassive، ويتطلب طرفاً active واحداً على الأقل. | [3.1.b](03-infrastructure.md#topic-3.1.b) |
| Link state | — | بروتوكول حالة الوصلة (مثل OSPF): كل راوتر يملك خريطة كاملة للمنطقة ويحسب المسارات بـ SPF. | [3.2.a](03-infrastructure.md#topic-3.2.a) |
| LISP Pub/Sub | — | نموذج نشر واشتراك في LISP يرسل فيه Map-Server التحديثات إلى المشتركين فوراً بدل انتظار انتهاء الذاكرة. | [1.3.a](01-architecture.md#topic-1.3.a) |
| List (YANG) | — | عقدة YANG متكررة لها مفتاح (key) يميز كل عنصر، مثل interface بالمفتاح name. | [6.3](06-automation-and-ai.md#topic-6.3) |
| Live migration | — | نقل VM يعمل من مضيف إلى آخر دون إيقافه، مثل vMotion. | [2.1.a](02-virtualization.md#topic-2.1.a) |
| Local Preference | — | سمة BGP داخل النظام المستقل (افتراضياً 100)؛ الأعلى يُفضَّل للحركة الخارجة. | [3.2.c](03-infrastructure.md#topic-3.2.c) |
| Local SPAN | — | نسخ حركة منافذ أو VLANs إلى منفذ وجهة على السويتش نفسه. | [4.3](04-network-assurance.md#topic-4.3) |
| Local user database | — | حسابات المستخدمين المعرفة على الجهاز نفسه بالأمر username، وتُستخدم احتياطاً عند تعذر خادم AAA. | [5.1.a](05-security.md#topic-5.1.a) |
| Locator/ID Separation Protocol | LISP | بروتوكول يفصل هوية المضيف (EID) عن موقعه (RLOC) ويستخدم نظام ربط عند الطلب؛ مستوى تحكم SD-Access. | [2.3.a](02-virtualization.md#topic-2.3.a) |
| Locator-Status-Bits | LSB | بتات في ترويسة LISP تخبر الطرف البعيد بحالة RLOCs الموقع المصدر. | [2.3.a](02-virtualization.md#topic-2.3.a) |
| lock / commit | — | عمليتا NETCONF لقفل المخزن أثناء التعديل واعتماد candidate إلى running. | [4.6](04-network-assurance.md#topic-4.6) |
| Login enhancements | — | ميزات حماية الدخول مثل login block-for وquiet-mode وتسجيل محاولات الفشل. | [5.1.a](05-security.md#topic-5.1.a) |
| Loop guard | — | ميزة تمنع منفذ Root أو Alternate من الانتقال إلى التمرير إذا توقفت BPDUs فجأة، وتضعه في loop-inconsistent. | [3.1.c](03-infrastructure.md#topic-3.1.c) |
| Low-impact mode | — | وضع 802.1X يسمح بحركة محدودة قبل المصادقة عبر ACL مفتوحة ثم يطبق dACL بعدها. | [5.4.b](05-security.md#topic-5.4.b) |
| Low Latency Queuing | LLQ | طابور أولوية صارمة للصوت داخل CBWFQ بالأمر priority، مع حد ضمني (Policer) عند الازدحام. | [1.4](01-architecture.md#topic-1.4) |
| LSA | LSA | إعلان حالة الوصلة في OSPF؛ النوع 1 و2 داخل المنطقة، و3 بين المناطق، و5 و7 خارجية. | [3.2.a](03-infrastructure.md#topic-3.2.a) |

<a id="gl-m"></a>

### M

| المصطلح (English) | الاختصار | المعنى بالعربية | انظر القسم |
|---|---|---|---|
| MAC Authentication Bypass | MAB | مصادقة الجهاز الذي لا يدعم 802.1X بعنوان MAC الخاص به لدى خادم RADIUS. | [5.4.b](05-security.md#topic-5.4.b) |
| Machine Reasoning Engine | MRE | محرك في Catalyst Center يطبق خبرة Cisco المنظمة لتحليل السبب الجذري خطوة بخطوة. | [4.5](04-network-assurance.md#topic-4.5) |
| Macro-segmentation | — | التقسيم الكبير: فصل الشبكات المنطقية بـ VN/VRF بحيث لا تتواصل إلا عبر جدار ناري. | [1.3.a](01-architecture.md#topic-1.3.a) |
| MACsec | MACsec | تشفير IEEE 802.1AE على مستوى الإطار بين جهازين متجاورين (قفزة بقفزة) بخوارزمية GCM-AES. | [5.4.d](05-security.md#topic-5.4.d) |
| MACsec Key Agreement | MKA | بروتوكول إدارة مفاتيح MACsec، بمفتاح مشترك مسبق (PSK) أو مشتق من 802.1X. | [5.4.d](05-security.md#topic-5.4.d) |
| Management plane | — | مستوى الإدارة: SSH وSNMP وNETCONF وغيرها من حركة إدارة الجهاز نفسه. | [5.2.b](05-security.md#topic-5.2.b) |
| Management Plane Protection | MPP | تحديد الواجهات الوحيدة التي يقبل منها الجهاز بروتوكولات الإدارة. | [5.2.b](05-security.md#topic-5.2.b) |
| Manager (SD-WAN) | — | لوحة الإدارة في SD-WAN (vManage سابقاً): القوالب والسياسات والمراقبة وواجهات REST. | [1.2.a](01-architecture.md#topic-1.2.a) |
| Man-in-the-middle | MITM | هجوم يعترض فيه المهاجم الاتصال بين طرفين؛ يمنعه التحقق من الشهادة في TLS. | [5.3](05-security.md#topic-5.3) |
| Map-cache | — | ذاكرة ITR المؤقتة لروابط EID→RLOC التي تعلمها من Map-Reply، ولكل إدخال TTL. | [1.3.a](01-architecture.md#topic-1.3.a) |
| Map-Register / Map-Request / Map-Reply | — | رسائل LISP: تسجيل ETR لعناوينه، وطلب ITR لموقع EID، والرد بالـ RLOC والأولوية والوزن. | [2.3.a](02-virtualization.md#topic-2.3.a) |
| Map-Resolver | MR | في LISP: يستقبل Map-Request من ITR ويوجهه إلى المكان الصحيح. | [2.3.a](02-virtualization.md#topic-2.3.a) |
| Map-Server | MS | في LISP: يستقبل تسجيلات ETRs ويحتفظ بقاعدة الربط ويمرر الطلبات إلى ETR المسؤول. | [2.3.a](02-virtualization.md#topic-2.3.a) |
| max-hops (MST) | — | عدد القفزات الأقصى داخل منطقة MST قبل إهمال BPDU، بدلاً من Message age. | [3.1.c](03-infrastructure.md#topic-3.1.c) |
| maxrun | — | أقصى مدة تشغيل لـ EEM Applet بالثواني (الافتراضي 20)، يُرفع للأفعال الطويلة. | [6.6](06-automation-and-ai.md#topic-6.6) |
| Method list | — | قائمة مرتبة بطرائق AAA (مثل group TAC-GRP ثم local) تُجرب بالتسلسل عند عدم رد السابقة. | [5.1.a](05-security.md#topic-5.1.a) |
| Metrics | — | المقياس الذي يقارن به البروتوكول المسارات: Cost في OSPF، وعرض النطاق والتأخير في EIGRP. | [3.2.a](03-infrastructure.md#topic-3.2.a) |
| mGig | mGig | منافذ Multigigabit (2.5 و5 جيجابت) على الكابلات النحاسية لنقاط الوصول Wi-Fi 6. | [1.1.a](01-architecture.md#topic-1.1.a) |
| Micro-segmentation | — | التقسيم الدقيق داخل VN واحدة بحسب SGT وSGACL، دون الحاجة إلى شبكات فرعية مختلفة. | [1.3.a](01-architecture.md#topic-1.3.a) |
| Migration approaches | — | أساليب الانتقال إلى SD-Access: متوازي (Parallel) ببنية جديدة، أو تدريجي (Incremental) على البنية القائمة. | [1.3.b](01-architecture.md#topic-1.3.b) |
| Model-driven programmability | — | إدارة الأجهزة ببيانات منظمة وفق نماذج YANG عبر NETCONF وRESTCONF بدلاً من تحليل نصوص CLI. | [4.6](04-network-assurance.md#topic-4.6) |
| Model-driven telemetry | MDT | دفع الجهاز لبيانات منظمة بنماذج YANG دورياً أو عند التغيير بدلاً من الاستطلاع بـ SNMP. | [6.3](06-automation-and-ai.md#topic-6.3) |
| Modularity | — | تقسيم الشبكة إلى كتل (Blocks) متكررة مستقلة كالمباني ومركز البيانات وحافة WAN. | [1.1.a](01-architecture.md#topic-1.1.a) |
| Modular QoS CLI | MQC | إطار إعداد QoS في Cisco بثلاث خطوات: class-map ثم policy-map ثم service-policy. | [1.4](01-architecture.md#topic-1.4) |
| Module (YANG) | — | وحدة YANG الأساسية: ملف يعرّف namespace وprefix والعقد والأنواع. | [6.3](06-automation-and-ai.md#topic-6.3) |
| Monitor mode | — | وضع 802.1X الأول للنشر: المصادقة تعمل وتُسجل لكن الحركة مسموحة حتى عند الفشل (authentication open). | [5.4.b](05-security.md#topic-5.4.b) |
| mroute entries (*,G) / (S,G) | — | إدخالات جدول mroute: الأولى للشجرة المشتركة من أي مصدر، والثانية لشجرة مصدر محدد. | [3.3.d](03-infrastructure.md#topic-3.3.d) |
| MST instance | MSTI | نسخة شجرة ممتدة مستقلة في MST لها جذر خاص، وتُربط بها مجموعة VLANs. | [3.1.c](03-infrastructure.md#topic-3.1.c) |
| mTLS | mTLS | TLS متبادل: يقدّم العميل والخادم كلاهما شهادات للمصادقة. | [5.3](05-security.md#topic-5.3) |
| MTU / TCP MSS | — | أكبر حجم حزمة على الوصلة، وأكبر حجم بيانات TCP؛ يُخفضان على الأنفاق بـ ip mtu وip tcp adjust-mss. | [2.2.b](02-virtualization.md#topic-2.2.b) |
| Multicast Source Discovery Protocol | MSDP | بروتوكول تتبادل به RPs معلومات المصادر النشطة (SA) بين النطاقات أو لتنفيذ Anycast RP. | [3.3.d](03-infrastructure.md#topic-3.3.d) |
| Multi-Chassis EtherChannel | MEC | قناة EtherChannel أعضاؤها موزعون على سويتشين يعملان كجهاز منطقي واحد (StackWise Virtual). | [1.1.b](01-architecture.md#topic-1.1.b) |
| Multicloud | — | استخدام أكثر من مزود سحابة عامة في الوقت نفسه. | [1.1.a](01-architecture.md#topic-1.1.a) |
| Multi-Exit Discriminator | MED | سمة BGP يقترح بها النظام المجاور مدخلاً مفضلاً؛ الأقل يُفضَّل. | [3.2.c](03-infrastructure.md#topic-3.2.c) |
| Multihoming (LISP) | — | موقع LISP بأكثر من RLOC، مع أولوية ووزن لكل منها للتكرار وتوزيع الحمل. | [2.3.a](02-virtualization.md#topic-2.3.a) |
| Multiple Spanning Tree | MST | معيار IEEE 802.1s يربط عدة VLANs بعدد قليل من نسخ الشجرة، ويعتمد على RSTP داخلياً. | [3.1.c](03-infrastructure.md#topic-3.1.c) |

<a id="gl-n"></a>

### N

| المصطلح (English) | الاختصار | المعنى بالعربية | انظر القسم |
|---|---|---|---|
| Named mode (EIGRP) | — | أسلوب إعداد EIGRP الحديث تحت router eigrp NAME مع address-family، ويفعّل Wide metrics. | [3.2.a](03-infrastructure.md#topic-3.2.a) |
| Namespace (YANG) | — | معرّف URI فريد لكل وحدة YANG يمنع تعارض الأسماء بين النماذج. | [6.3](06-automation-and-ai.md#topic-6.3) |
| NAS | NAS | جهاز الوصول إلى الشبكة: السويتش أو الراوتر أو المتحكم الذي يرسل طلبات AAA إلى الخادم. | [5.1.b](05-security.md#topic-5.1.b) |
| Native model | — | نموذج Cisco-IOS-XE-native الذي يغطي إعداد IOS XE كله، مقابل النماذج المعيارية ietf وopenconfig. | [6.3](06-automation-and-ai.md#topic-6.3) |
| Native VLAN | — | الـ VLAN التي تمر بلا وسم على Trunk 802.1Q؛ يجب أن تتطابق بين الطرفين وأن تكون غير مستخدمة. | [3.1.a](03-infrastructure.md#topic-3.1.a) |
| NAT Traversal | NAT-T | تغليف ESP داخل UDP 4500 حتى يعبر IPsec أجهزة NAT. | [2.2.b](02-virtualization.md#topic-2.2.b) |
| NAT Virtual Interface | NVI | أسلوب NAT في IOS التقليدي بلا تمييز inside وoutside (ip nat enable)؛ غير مدعوم على منصات IOS XE، فالمطلوب فيها ip nat inside/outside. | [3.3.b](03-infrastructure.md#topic-3.3.b) |
| ncclient | — | مكتبة Python لعميل NETCONF. | [4.6](04-network-assurance.md#topic-4.6) |
| Negative map-cache entry | — | إدخال LISP لبادئة غير مسجلة يوجّه حركتها إلى Proxy ETR أو يُسقطها. | [1.3.a](01-architecture.md#topic-1.3.a) |
| Neighbor adjacency (OSPF) | — | علاقة الجوار الكاملة؛ تتطلب تطابق المنطقة والشبكة الفرعية والمؤقتات والمصادقة وMTU ونوع المنطقة. | [3.2.b](03-infrastructure.md#topic-3.2.b) |
| Nested virtualization | — | تشغيل مشرف افتراضي داخل جهاز افتراضي، شائع في معامل EVE-NG وCML. | [2.1.a](02-virtualization.md#topic-2.1.a) |
| NETCONF | NETCONF | بروتوكول إدارة الشبكات (RFC 6241) فوق SSH على المنفذ 830، يرمّز البيانات بـ XML ويدعم المعاملات. | [4.6](04-network-assurance.md#topic-4.6) |
| NETCONF port 830 | — | منفذ SSH الفرعي المخصص لـ NETCONF؛ تُفتح الجلسة بـ ssh -p 830 ... -s netconf. | [4.6](04-network-assurance.md#topic-4.6) |
| Netmiko / Paramiko | — | مكتبتا Python للاتصال بالأجهزة عبر SSH؛ Netmiko مبنية على Paramiko ومخصصة للشبكات. | [6.1](06-automation-and-ai.md#topic-6.1) |
| Network Access Control | NAC | التحكم في من وماذا يدخل الشبكة وبأي صلاحية، عبر 802.1X وMAB والوضع (Posture). | [5.4.b](05-security.md#topic-5.4.b) |
| Network Address Translation | NAT | ترجمة العناوين الخاصة إلى عامة على الحافة؛ لها أنواع ثابتة وديناميكية وPAT. | [3.3.b](03-infrastructure.md#topic-3.3.b) |
| Network Function Virtualization | NFV | تشغيل وظائف الشبكة (راوتر، جدار ناري) كبرمجيات على خوادم عامة بدلاً من أجهزة مخصصة. | [2.1.b](02-virtualization.md#topic-2.1.b) |
| Network Time Protocol | NTP | بروتوكول مزامنة الوقت (RFC 5905) على UDP 123 بتسلسل هرمي من الطبقات (Stratum). | [3.3.a](03-infrastructure.md#topic-3.3.a) |
| Network type (OSPF) | — | نوع شبكة OSPF على الواجهة (broadcast أو point-to-point) يحدد انتخاب DR والمؤقتات. | [3.2.b](03-infrastructure.md#topic-3.2.b) |
| Network Virtualization Edge | NVE | الواجهة المنطقية nve في IOS XE التي تمثل VTEP. | [2.3.b](02-virtualization.md#topic-2.3.b) |
| Next-Generation Firewall | NGFW | جدار ناري ذو حالة يضيف تعرّف التطبيقات والمستخدمين وIPS وفلترة URL واستخبارات التهديدات. | [5.4.c](05-security.md#topic-5.4.c) |
| NIC teaming | — | تجميع عدة منافذ فيزيائية للمضيف كوصلات صاعدة للسويتش الافتراضي للتكرار وتوزيع الحمل. | [2.1.c](02-virtualization.md#topic-2.1.c) |
| Non-Stop Forwarding | NSF | استمرار التمرير ببيانات CEF أثناء تحول المشرف، مع إعادة بناء جداول التوجيه بمساعدة الجيران. | [1.1.b](01-architecture.md#topic-1.1.b) |
| Northbound / Southbound | — | الواجهة الشمالية تخدم التطبيقات والسكربتات (REST)، والجنوبية يتحدث بها المتحكم مع الأجهزة (SSH وNETCONF وSNMP). | [4.5](04-network-assurance.md#topic-4.5) |
| NSF-aware | — | جار يفهم Graceful restart فيحتفظ بمساراته نحو الجهاز المتحول بدلاً من هدم الجوار. | [1.1.b](01-architecture.md#topic-1.1.b) |
| NSSA | NSSA | منطقة Not-So-Stubby تمنع LSA الخارجية النوع 5 لكنها تسمح بإدخال مسارات خارجية محلية كنوع 7. | [3.2.b](03-infrastructure.md#topic-3.2.b) |
| Null (JSON) | — | القيمة null التي تعني لا قيمة، تقابل None في Python. | [6.2](06-automation-and-ai.md#topic-6.2) |

<a id="gl-o"></a>

### O

| المصطلح (English) | الاختصار | المعنى بالعربية | انظر القسم |
|---|---|---|---|
| Object groups | — | مجموعات عناوين أو خدمات بأسماء تُستخدم في ACLs لتبسيطها وتسهيل تعديلها. | [5.2.a](05-security.md#topic-5.2.a) |
| Object (JSON) | — | مجموعة أزواج مفتاح وقيمة بين أقواس { }، تقابل dict في Python. | [6.2](06-automation-and-ai.md#topic-6.2) |
| Object tracking | — | تتبع حالة كائن (واجهة أو عملية IP SLA) لتغيير سلوك آخر، مثل خفض أولوية HSRP أو سحب مسار ثابت. | [1.1.b](01-architecture.md#topic-1.1.b) |
| Observer role | — | دور قراءة فقط في Catalyst Center يكفي لسكربتات المراقبة؛ تطبيق عملي لمبدأ أقل صلاحية. | [5.3](05-security.md#topic-5.3) |
| OID | OID | معرّف الكائن في MIB بصيغة أرقام نقطية، يحدد قيمة SNMP بعينها. | [4.1](04-network-assurance.md#topic-4.1) |
| Onboarding | — | انضمام WAN Edge إلى SD-WAN: الاتصال بالمدقق والتحقق من الشهادة ثم الاتصال بالمدير والمتحكم. | [1.2.a](01-architecture.md#topic-1.2.a) |
| OpenConfig | — | نماذج YANG محايدة تجاه المصنّع يطورها مشغلو الشبكات، مثل openconfig-interfaces. | [6.3](06-automation-and-ai.md#topic-6.3) |
| Open vSwitch | OVS | سويتش افتراضي مفتوح المصدر على Linux يدعم VLAN وOpenFlow، ويُدار بـ ovs-vsctl. | [2.1.c](02-virtualization.md#topic-2.1.c) |
| Order of operations (NAT) | — | ترتيب المعالجة: الحركة من inside إلى outside تُوجَّه أولاً ثم تُترجم، والعكس يُترجم ثم يُوجَّه. | [3.3.b](03-infrastructure.md#topic-3.3.b) |
| Organization name | — | اسم المؤسسة في SD-WAN، يجب أن يطابق الشهادات وإعداد كل عنصر وإلا فشل الانضمام. | [1.2.a](01-architecture.md#topic-1.2.a) |
| Origin (BGP) | — | سمة منشأ المسار: i من network، وe من EGP، و? من إعادة التوزيع. | [3.2.c](03-infrastructure.md#topic-3.2.c) |
| Origin IP (ERSPAN) | — | عنوان مصدر حزم GRE في جلسة ERSPAN، عادة Loopback يمكن الوصول إليه من الوجهة. | [4.3](04-network-assurance.md#topic-4.3) |
| OSPF | OSPF | بروتوكول حالة الوصلة المفتوح، يستخدم SPF ومناطق هرمية، والعناوين 224.0.0.5 و224.0.0.6. | [3.2.a](03-infrastructure.md#topic-3.2.a) |
| OSPFv3 | — | إصدار OSPF لـ IPv6 (ويدعم IPv4 بعائلات العناوين)، يعمل على عناوين Link-local ويُفعَّل على الواجهة. | [3.2.b](03-infrastructure.md#topic-3.2.b) |
| Outlyer | — | مصدر NTP قريب من المقبول لكنه مستبعد إحصائياً، يُعلَّم بالرمز -. | [3.3.a](03-infrastructure.md#topic-3.3.a) |
| Outside local / Outside global | — | في NAT: عنوان المضيف الخارجي كما يراه الداخل، وعنوانه الحقيقي؛ يتطابقان إلا مع Outside source NAT. | [3.3.b](03-infrastructure.md#topic-3.3.b) |
| Outside source NAT | — | ترجمة عنوان المصدر للحركة الداخلة من الخارج، مثل حل تداخل العناوين بعد الاندماج. | [3.3.b](03-infrastructure.md#topic-3.3.b) |
| Overcommit | — | تخصيص موارد افتراضية (vCPU وذاكرة) أكثر من الموجود فعلياً اعتماداً على أن الأجهزة لا تستهلك كلها معاً. | [2.1.a](02-virtualization.md#topic-2.1.a) |
| Overlapping addresses | — | استخدام الشبكة الفرعية نفسها لعملاء مختلفين؛ ممكن بفصل الجداول في VRFs. | [2.2.a](02-virtualization.md#topic-2.2.a) |
| Overlay | — | الشبكة العلوية: أنفاق منطقية (VXLAN أو IPsec أو GRE) فوق الشبكة السفلية. | [1.1.a](01-architecture.md#topic-1.1.a) |
| Overlay Management Protocol | OMP | بروتوكول مستوى التحكم في SD-WAN بين WAN Edge والمتحكم، ينقل المسارات وTLOCs والمفاتيح والسياسات. | [1.2.a](01-architecture.md#topic-1.2.a) |
| Oversubscription | — | نسبة سعة المنافذ النازلة إلى سعة الوصلات الصاعدة، مثل 20:1 في طبقة الوصول. | [1.1.a](01-architecture.md#topic-1.1.a) |
| OVF | OVF | صيغة مفتوحة لتغليف VM وتعريف مواردها للاستيراد بين المشرفات (OVA ملف واحد منها). | [2.1.b](02-virtualization.md#topic-2.1.b) |

<a id="gl-p"></a>

### P

| المصطلح (English) | الاختصار | المعنى بالعربية | انظر القسم |
|---|---|---|---|
| Packet trace (IOS XE) | — | ميزة debug platform packet-trace التي تبيّن مصير كل حزمة (FWD أو DROP) وسبب الإسقاط. | [4.1](04-network-assurance.md#topic-4.1) |
| Pagination | — | تقسيم الردود الكبيرة إلى صفحات بمعاملات مثل offset وlimit. | [6.4](06-automation-and-ai.md#topic-6.4) |
| Parallel migration | — | بناء نسيج SD-Access جديد بجانب الشبكة القائمة ونقل المستخدمين إليه. | [1.3.b](01-architecture.md#topic-1.3.b) |
| Paravirtualized drivers | — | برامج تشغيل (مثل virtio) يعرف فيها الضيف أنه افتراضي فيتواصل مع المشرف بكفاءة أعلى. | [2.1.a](02-virtualization.md#topic-2.1.a) |
| Passive interface | — | واجهة يُعلَن عن شبكتها في OSPF دون إرسال Hello عليها؛ تحمي شبكات المستخدمين. | [3.2.b](03-infrastructure.md#topic-3.2.b) |
| Password types | — | أنواع تخزين كلمات المرور في IOS: 0 نص صريح، 7 قابل للعكس، 5 MD5، 8 PBKDF2، 9 scrypt. | [5.1.a](05-security.md#topic-5.1.a) |
| Path cost (STP) | — | تكلفة المنفذ حسب السرعة؛ الطريقة الطويلة (long) مطلوبة للسرعات العالية وفي MST. | [3.1.c](03-infrastructure.md#topic-3.1.c) |
| Path selection | — | اختيار المسار: أطول تطابق للبادئة أولاً، ثم المسافة الإدارية، ثم مقياس البروتوكول. | [3.2.a](03-infrastructure.md#topic-3.2.a) |
| Path Trace | — | أداة في Catalyst Center ترسم مسار الحركة بين نقطتين وتبين ACLs والواجهات على الطريق. | [4.5](04-network-assurance.md#topic-4.5) |
| Path vector | — | نوع BGP: يعلن المسار مع قائمة الأنظمة المستقلة التي عبرها، فيمنع الحلقات ويطبق السياسات. | [3.2.c](03-infrastructure.md#topic-3.2.c) |
| Payload | — | جسم الطلب أو الرد في واجهة REST، غالباً بصيغة JSON. | [6.2](06-automation-and-ai.md#topic-6.2) |
| Peer delay | — | آلية PTP لقياس التأخير على كل وصلة بين جارين، مستخدمة في 802.1AS. | [3.3.a](03-infrastructure.md#topic-3.3.a) |
| Per-Hop Behavior | PHB | معاملة الحزمة في كل قفزة حسب DSCP، مثل EF وAF وCS. | [1.4](01-architecture.md#topic-1.4) |
| Phishing | — | التصيد: رسائل خادعة لسرقة بيانات الاعتماد أو تثبيت برمجية خبيثة. | [5.4.a](05-security.md#topic-5.4.a) |
| PIM Sparse Mode | PIM-SM | بروتوكول بث متعدد يبني الشجرة عند الطلب فقط بدءاً بشجرة مشتركة عبر RP. | [3.3.d](03-infrastructure.md#topic-3.3.d) |
| PKI | PKI | البنية التحتية للمفاتيح العامة: الشهادات وجهات الإصدار للمصادقة القابلة للتوسع، بديل المفتاح المشترك. | [2.2.b](02-virtualization.md#topic-2.2.b) |
| Playbook | — | ملف YAML في Ansible يحتوي مهاماً مرتبة تُنفذ على مجموعة أجهزة من Inventory. | [6.7](06-automation-and-ai.md#topic-6.7) |
| Plug and Play | PnP | تجهيز الأجهزة الجديدة تلقائياً من Catalyst Center عند تشغيلها لأول مرة دون إعداد يدوي. | [4.5](04-network-assurance.md#topic-4.5) |
| Policing | — | تحديد المعدل بإسقاط الزائد أو إعادة تعليمه دون تخزين؛ يمكن تطبيقه داخلاً أو خارجاً. | [1.4](01-architecture.md#topic-1.4) |
| Policy-Based Routing | PBR | توجيه الحزم حسب معايير غير الوجهة (المصدر أو التطبيق) عبر route-map مطبقة على واجهة الدخول. | [3.2.d](03-infrastructure.md#topic-3.2.d) |
| Policy-based vs route-based VPN | — | الأول يحدد الحركة بـ ACL (crypto map)، والثاني يوجه الحركة إلى واجهة نفق (VTI) بالتوجيه العادي. | [2.2.b](02-virtualization.md#topic-2.2.b) |
| Policy extended node | — | Extended node يدعم فرض SGACL محلياً. | [1.3.a](01-architecture.md#topic-1.3.a) |
| Policy map | — | في MQC: يحدد ما يُفعل بكل صنف (priority أو bandwidth أو police أو shape أو set). | [1.4](01-architecture.md#topic-1.4) |
| Policy plane | — | مستوى السياسة في SD-Access: SGTs ومصفوفة SGACL من ISE. | [1.3.a](01-architecture.md#topic-1.3.a) |
| Polling | — | استعلام العميل دورياً عن حالة مورد أو مهمة؛ أبسط من Webhooks لكنه أثقل. | [6.4](06-automation-and-ai.md#topic-6.4) |
| Port ACL | PACL | قائمة وصول على منفذ طبقة ثانية (access أو trunk) في اتجاه الدخول أساساً؛ دعم الاتجاه الخارج يختلف حسب المنصة. | [5.2.a](05-security.md#topic-5.2.a) |
| Port Address Translation | PAT | ترجمة عدة عناوين داخلية إلى عنوان عام واحد مع تمييز الجلسات بأرقام المنافذ (overload). | [3.3.b](03-infrastructure.md#topic-3.3.b) |
| Port Aggregation Protocol | PAgP | بروتوكول Cisco للتفاوض على EtherChannel بالأوضاع desirable وauto. | [3.1.b](03-infrastructure.md#topic-3.1.b) |
| PortFast | — | ميزة تنقل المنفذ الطرفي إلى التمرير مباشرة وتعامله كمنفذ Edge في RSTP. | [3.1.c](03-infrastructure.md#topic-3.1.c) |
| Port group | — | قالب منافذ في السويتش الافتراضي يحدد VLAN وسياسات المنافذ المتصلة به. | [2.1.c](02-virtualization.md#topic-2.1.c) |
| Port mirroring | — | نسخ حركة منفذ أو VLAN إلى منفذ آخر لتحليلها؛ تسميه Cisco SPAN. | [4.3](04-network-assurance.md#topic-4.3) |
| Port priority (LACP) | — | أولوية المنفذ في LACP؛ الأقل يُفضَّل عندما يتجاوز عدد الأعضاء الحد النشط. | [3.1.b](03-infrastructure.md#topic-3.1.b) |
| Posture assessment | — | تقييم حالة الجهاز (التحديثات، مضاد الفيروسات) قبل منحه الوصول الكامل، مع Remediation للمخالف. | [5.4.b](05-security.md#topic-5.4.b) |
| Precision Time Protocol | PTP | بروتوكول IEEE 1588 لمزامنة دقيقة جداً (أجزاء من الميكروثانية) بالطوابع الزمنية العتادية. | [3.3.a](03-infrastructure.md#topic-3.3.a) |
| Preemption | — | سماح الراوتر ذي الأولوية الأعلى باستعادة الدور النشط؛ معطل افتراضياً في HSRP ومفعل في VRRP. | [3.3.c](03-infrastructure.md#topic-3.3.c) |
| Prefilter policy | — | سياسة أولى في الجدار الناري تقرر سريعاً بحسب L3/L4 قبل الفحص العميق، مثل Fastpath للأنفاق. | [5.4.c](05-security.md#topic-5.4.c) |
| Prefix list | — | قائمة لمطابقة البادئات وأطوالها بدقة (ge وle)، تُستخدم في تصفية OSPF وBGP. | [3.2.b](03-infrastructure.md#topic-3.2.b) |
| Prefix (YANG) | — | اختصار يُستخدم داخل النماذج للإشارة إلى namespace وحدة مستوردة. | [6.3](06-automation-and-ai.md#topic-6.3) |
| Pre-shared key | PSK | مفتاح مشترك مسبقاً لمصادقة IKE أو MKA؛ في هذا الكتاب قيمته دائماً CHANGE_ME_LAB_ONLY. | [2.2.b](02-virtualization.md#topic-2.2.b) |
| Privilege levels | — | مستويات صلاحية من 0 إلى 15: 1 لـ User EXEC و15 لـ Privileged EXEC، وما بينها قابل للتخصيص. | [5.1.a](05-security.md#topic-5.1.a) |
| Profiles (PTP) | — | مجموعات إعدادات PTP لقطاع معين، مثل Default وPower وTelecom و802.1AS. | [3.3.a](03-infrastructure.md#topic-3.3.a) |
| Profiling | — | تعرّف ISE على نوع الجهاز من بيانات مثل DHCP وCDP وRADIUS لتطبيق السياسة المناسبة. | [5.4.b](05-security.md#topic-5.4.b) |
| Propagation (SGT) | — | نقل SGT بين الأجهزة بالوسم المضمن أو بـ SXP أو داخل VXLAN-GPO. | [5.4.d](05-security.md#topic-5.4.d) |
| Proposal / Agreement | — | مصافحة RSTP على الوصلات نقطة لنقطة التي تنقل المنفذ إلى التمرير بسرعة دون انتظار المؤقتات. | [3.1.c](03-infrastructure.md#topic-3.1.c) |
| Protocol Independent Multicast | PIM | بروتوكول توجيه البث المتعدد بين الراوترات، يعتمد جدول التوجيه الأحادي لفحص RPF. | [3.3.d](03-infrastructure.md#topic-3.3.d) |
| Proxy ETR | PETR | راوتر LISP يستقبل الحركة نحو الوجهات غير المسجلة (مثل الإنترنت)؛ دور Border node الخارجي. | [1.3.a](01-architecture.md#topic-1.3.a) |
| Pull vs push | — | في السحب يطلب الوكيل حالته من الخادم دورياً، وفي الدفع ترسل عقدة التحكم التغييرات إلى الأجهزة. | [6.7](06-automation-and-ai.md#topic-6.7) |
| Punted packets | — | حزم لا تُمرر عتادياً فتُرفع إلى المعالج: موجهة للجهاز أو TTL منتهٍ أو خيارات IP. | [5.2.b](05-security.md#topic-5.2.b) |
| Puppet / Chef / SaltStack | — | أدوات إدارة إعداد تعتمد وكيلاً غالباً (Salt يدعم أيضاً salt-ssh بلا وكيل). | [6.7](06-automation-and-ai.md#topic-6.7) |
| pyang | — | أداة للتحقق من نماذج YANG وعرضها كشجرة (pyang -f tree). | [6.3](06-automation-and-ai.md#topic-6.3) |
| Python | — | لغة برمجة مفسَّرة شائعة في أتمتة الشبكات بمكتبات مثل requests وnetmiko وncclient. | [6.1](06-automation-and-ai.md#topic-6.1) |

<a id="gl-q"></a>

### Q

| المصطلح (English) | الاختصار | المعنى بالعربية | انظر القسم |
|---|---|---|---|
| QoS | QoS | جودة الخدمة: تصنيف الحركة وتعليمها وإدارة الطوابير والتشكيل والتحديد لضمان أداء التطبيقات الحساسة. | [1.4](01-architecture.md#topic-1.4) |
| Querier (IGMP) | — | الراوتر المنتخب على الشبكة الفرعية لإرسال استعلامات IGMP العامة؛ صاحب أقل عنوان IP. | [3.3.d](03-infrastructure.md#topic-3.3.d) |
| Quick mode | — | المرحلة الثانية في IKEv1 التي تنشئ IPsec SAs؛ حالة QM_IDLE تعني نجاح المرحلة الأولى. | [2.2.b](02-virtualization.md#topic-2.2.b) |

<a id="gl-r"></a>

### R

| المصطلح (English) | الاختصار | المعنى بالعربية | انظر القسم |
|---|---|---|---|
| RADIUS | RADIUS | بروتوكول AAA مفتوح على UDP 1812/1813، يدمج المصادقة والتفويض ويشفر كلمة المرور فقط؛ المفضل للوصول الشبكي. | [5.1.b](05-security.md#topic-5.1.b) |
| Rapid Spanning Tree Protocol | RSTP | معيار IEEE 802.1w لتقارب سريع بمصافحة Proposal/Agreement وأدوار Alternate وBackup. | [3.1.c](03-infrastructure.md#topic-3.1.c) |
| Rapid Threat Containment | RTC | عزل الجهاز المصاب تلقائياً بتغيير تفويضه عبر ISE عندما تكتشفه أداة أمنية أخرى. | [5.4.a](05-security.md#topic-5.4.a) |
| Rate limiting | — | حد عدد الطلبات المسموح به لكل عميل خلال فترة، ويرد الخادم عند تجاوزه بـ 429. | [5.3](05-security.md#topic-5.3) |
| RBAC | RBAC | التحكم بالوصول القائم على الأدوار: صلاحيات المستخدم تحددها أدواره، مثل Observer للقراءة فقط في Catalyst Center. | [5.3](05-security.md#topic-5.3) |
| Recursive routing | — | عطل نفق GRE حين يُتعلَّم الطريق إلى وجهة النفق عبر النفق نفسه، فيسقط برسالة TUN-5-RECURDOWN. | [2.2.b](02-virtualization.md#topic-2.2.b) |
| Redundancy | — | التكرار: مكونات احتياطية (وصلات، مصادر طاقة، مشرفون، بوابات) تحل محل الفاشلة. | [1.1.b](01-architecture.md#topic-1.1.b) |
| Reference bandwidth | — | القيمة التي يقسمها OSPF على عرض نطاق الواجهة لحساب التكلفة؛ الافتراضية 100 Mbps ويجب رفعها لتمييز السرعات العالية. | [3.2.a](03-infrastructure.md#topic-3.2.a) |
| Region (MST) | — | مجموعة سويتشات تتطابق في اسم MST ورقم المراجعة وجدول ربط VLANs. | [3.1.c](03-infrastructure.md#topic-3.1.c) |
| Register (PIM) | — | رسائل أحادية يغلف فيها FHR حزم المصدر ويرسلها إلى RP حتى تُبنى شجرة المصدر. | [3.3.d](03-infrastructure.md#topic-3.3.d) |
| Remote SPAN | RSPAN | نسخ الحركة عبر VLAN خاصة (remote-span) تمر على Trunks إلى سويتش آخر. | [4.3](04-network-assurance.md#topic-4.3) |
| Rendezvous Point | RP | نقطة الالتقاء في PIM-SM حيث تلتقي المصادر والمستقبلون؛ جذر الشجرة المشتركة. | [3.3.d](03-infrastructure.md#topic-3.3.d) |
| Reported Distance | RD | في EIGRP: مسافة الجار نفسه إلى الوجهة كما يعلنها (Advertised Distance). | [3.2.a](03-infrastructure.md#topic-3.2.a) |
| requests (Python) | — | مكتبة HTTP في Python لاستدعاء واجهات REST، مع verify للتحقق من الشهادة وtimeout. | [5.3](05-security.md#topic-5.3) |
| Residence time | — | زمن بقاء رسالة PTP داخل السويتش، تقيسه الساعة الشفافة وتضيفه إلى حقل التصحيح. | [3.3.a](03-infrastructure.md#topic-3.3.a) |
| Resiliency | — | المرونة: قدرة الشبكة على امتصاص الأعطال والتعافي منها سريعاً. | [1.1.a](01-architecture.md#topic-1.1.a) |
| REST | REST | أسلوب واجهات برمجية فوق HTTP بأفعال GET وPOST وPUT وPATCH وDELETE على موارد يحددها URI، بلا حالة بين الطلبات. | [5.3](05-security.md#topic-5.3) |
| RESTCONF | RESTCONF | بروتوكول (RFC 8040) يتيح الوصول إلى بيانات YANG بأفعال HTTP فوق HTTPS بصيغة JSON أو XML. | [4.6](04-network-assurance.md#topic-4.6) |
| Retrospective security | — | إعادة تقييم ملفات سُمح بها سابقاً عندما يتغير حكمها لاحقاً، وتتبع أين انتشرت. | [5.4.a](05-security.md#topic-5.4.a) |
| Revision (MST) | — | رقم مراجعة إعداد MST؛ يجب أن يتطابق بين سويتشات المنطقة الواحدة. | [3.1.c](03-infrastructure.md#topic-3.1.c) |
| RIB | RIB | جدول التوجيه (Routing Information Base) الذي تُختار منه المسارات قبل برمجتها في FIB. | [2.2.a](02-virtualization.md#topic-2.2.a) |
| Root bridge | — | الجسر الجذري في STP: صاحب أقل Bridge ID؛ كل المنافذ عليه Designated. | [3.1.c](03-infrastructure.md#topic-3.1.c) |
| Root guard | — | ميزة تمنع منفذاً من أن يصبح منفذاً جذرياً، فتضعه في root-inconsistent إذا وصلته BPDU أفضل. | [3.1.c](03-infrastructure.md#topic-3.1.c) |
| Root port | — | المنفذ ذو أقل تكلفة إلى الجذر على كل سويتش غير جذري. | [3.1.c](03-infrastructure.md#topic-3.1.c) |
| Routed access | — | تصميم يكون فيه الرابط بين الوصول والتوزيع موجهاً (طبقة ثالثة) فيلغي STP على الوصلات الصاعدة. | [1.1.a](01-architecture.md#topic-1.1.a) |
| Route Distinguisher | RD | قيمة من 64 بت تُضاف إلى البادئة لجعلها فريدة بين VRFs في BGP. | [2.2.a](02-virtualization.md#topic-2.2.a) |
| Routed mode (firewall) | — | وضع الجدار الناري كقفزة توجيه بعناوين IP على واجهاته. | [5.4.c](05-security.md#topic-5.4.c) |
| Route leaking | — | تسريب مسارات بين VRFs أو بين VRF والجدول العام بإعداد صريح. | [2.2.a](02-virtualization.md#topic-2.2.a) |
| Route map | — | أداة سياسة بتسلسلات permit/deny وشروط match وأفعال set؛ تُستخدم في PBR وBGP وإعادة التوزيع. | [3.2.d](03-infrastructure.md#topic-3.2.d) |
| Route Processor Redundancy | RPR | تكرار مشرف قديم يعيد فيه الاحتياطي التهيئة عند التحول فيتوقف التمرير مدة أطول من SSO. | [1.1.b](01-architecture.md#topic-1.1.b) |
| Router ACL | RACL | قائمة وصول على واجهة طبقة ثالثة (منفذ موجه أو SVI) في اتجاه in أو out. | [5.2.a](05-security.md#topic-5.2.a) |
| Router ID | RID | معرّف الراوتر من 32 بت في OSPF وBGP وEIGRP؛ يجب أن يكون فريداً في OSPF، ويُفضَّل ضبطه يدوياً بدلاً من اختياره تلقائياً من عناوين الواجهات. | [3.2.b](03-infrastructure.md#topic-3.2.b) |
| Route Target | RT | مجتمع BGP ممتد يحدد أي VRF تستورد المسار أو تصدّره. | [2.2.a](02-virtualization.md#topic-2.2.a) |
| Routing Locator | RLOC | في LISP: عنوان الراوتر (عادة Loopback) الذي يقع خلفه المضيف، وهو عنوان الطبقة السفلية. | [2.3.a](02-virtualization.md#topic-2.3.a) |
| RPC | RPC | استدعاء إجراء بعيد؛ كل عملية NETCONF هي رسالة rpc يرد عليها الجهاز بـ rpc-reply. | [4.6](04-network-assurance.md#topic-4.6) |
| RPF check | RPF | فحص المسار العكسي: تُقبل حزمة البث المتعدد فقط إذا وصلت من الواجهة التي يستخدمها جدول التوجيه للعودة إلى المصدر. | [3.3.d](03-infrastructure.md#topic-3.3.d) |
| RSPAN VLAN | — | VLAN مخصصة بالأمر remote-span لنقل الحركة المنسوخة، يجب السماح بها على كل Trunks في المسار. | [4.3](04-network-assurance.md#topic-4.3) |
| RTT | RTT | زمن الذهاب والإياب، المقياس الأساسي في ping وIP SLA icmp-echo. | [4.4](04-network-assurance.md#topic-4.4) |

<a id="gl-s"></a>

### S

| المصطلح (English) | الاختصار | المعنى بالعربية | انظر القسم |
|---|---|---|---|
| Salt | — | قيمة عشوائية تُضاف إلى كلمة المرور قبل التجزئة حتى لا تتطابق تجزئتان لكلمة واحدة. | [5.1.a](05-security.md#topic-5.1.a) |
| Sampler | — | في FNF: يأخذ عينة من الحزم (مثل 1 من 100) لتقليل الحمل على الأجهزة السريعة. | [4.2](04-network-assurance.md#topic-4.2) |
| Sandboxing | — | تشغيل الملف المشبوه في بيئة معزولة لمراقبة سلوكه وإصدار حكم. | [5.4.a](05-security.md#topic-5.4.a) |
| Scopes (token) | — | نطاقات صلاحيات الرمز التي تحدد ما يحق له فعله. | [5.3](05-security.md#topic-5.3) |
| Screen scraping | — | تحليل نص مخرجات CLI ببرامج؛ هش لأن الصيغة تتغير بين الإصدارات، ويستبدله الإدارة بالنماذج. | [4.6](04-network-assurance.md#topic-4.6) |
| scrypt (type 9) | — | خوارزمية تجزئة كلمات المرور الموصى بها في IOS XE، أقوى من MD5 (type 5)، وتُضبط بـ algorithm-type scrypt. | [5.1.a](05-security.md#topic-5.1.a) |
| SD-Access | SDA | حل Cisco لنسيج الحرم المعرّف بالبرمجيات: LISP للتحكم وVXLAN للبيانات وTrustSec للسياسة وCatalyst Center للإدارة. | [1.3.a](01-architecture.md#topic-1.3.a) |
| SD-WAN Analytics | — | خدمة سحابية لتحليل أداء التطبيقات والوصلات في SD-WAN على المدى الطويل. | [1.2.a](01-architecture.md#topic-1.2.a) |
| Secrets handling | — | حفظ كلمات المرور والرموز خارج الكود في متغيرات بيئة أو خزنة أسرار (Vault). | [5.3](05-security.md#topic-5.3) |
| Secure Network Analytics | — | تحليل سلوك الشبكة من NetFlow لكشف الشذوذ والتهديدات داخل الشبكة (Stealthwatch سابقاً). | [5.4.a](05-security.md#topic-5.4.a) |
| Secure Web Gateway | SWG | وكيل ويب يفحص حركة المستخدمين إلى الإنترنت ويطبق سياسات URL والبرمجيات الخبيثة. | [5.4.a](05-security.md#topic-5.4.a) |
| Security Association | SA | اتفاق أمني أحادي الاتجاه يحدد خوارزميات ومفاتيح IPsec، ويُعرَّف بـ SPI. | [2.2.b](02-virtualization.md#topic-2.2.b) |
| Security Association Protocol | SAP | بروتوكول Cisco القديم لتبادل مفاتيح MACsec بين السويتشات، ويُفضَّل عليه MKA. | [5.4.d](05-security.md#topic-5.4.d) |
| Security Group ACL | SGACL | قائمة وصول بين مجموعتين أمنيتين (SGT مصدر إلى SGT وجهة) تُفرض عند الخروج. | [1.3.a](01-architecture.md#topic-1.3.a) |
| Security Group Tag | SGT | رقم من 16 بت يمثل المجموعة الأمنية للمستخدم أو الجهاز في TrustSec. | [5.4.d](05-security.md#topic-5.4.d) |
| Security Intelligence | — | قوائم سمعة عناوين IP وURLs والنطاقات من Talos يحظرها الجدار الناري قبل أي فحص آخر. | [5.4.c](05-security.md#topic-5.4.c) |
| Security levels | — | قيم ثقة (0–100) لواجهات ASA تحدد السماح الافتراضي من الأعلى إلى الأدنى. | [5.4.c](05-security.md#topic-5.4.c) |
| Segmentation | — | تقسيم الشبكة إلى أجزاء معزولة منطقياً بـ VLANs أو VRFs أو SGTs. | [2.2.a](02-virtualization.md#topic-2.2.a) |
| Sensors | — | أجهزة أو نقاط وصول تعمل كعميل اختبار لاسلكي لقياس تجربة المستخدم في Catalyst Center. | [4.5](04-network-assurance.md#topic-4.5) |
| Service chaining | — | تمرير حركة SD-WAN عبر خدمة وسيطة (جدار ناري أو IPS) قبل وصولها إلى وجهتها. | [1.2.a](01-architecture.md#topic-1.2.a) |
| Service routes | — | مسارات شبكات LAN خلف WAN Edge التي يعلنها OMP. | [1.2.a](01-architecture.md#topic-1.2.a) |
| Session (SPAN) | — | جلسة مراقبة مرقمة تجمع مصدراً ووجهة في الأمر monitor session. | [4.3](04-network-assurance.md#topic-4.3) |
| Severity level (syslog) | — | مستوى خطورة الرسالة من 0 emergencies إلى 7 debugging؛ logging trap 5 يرسل المستويات 0 إلى 5. | [4.1](04-network-assurance.md#topic-4.1) |
| SGT Exchange Protocol | SXP | بروتوكول على TCP 64999 ينقل روابط IP إلى SGT بين جهاز متكلم (Speaker) ومستمع (Listener) لا يدعم الوسم العتادي. | [5.4.d](05-security.md#topic-5.4.d) |
| Shaping | — | التشكيل: تخزين الحركة الزائدة وتأخيرها لتلتزم بمعدل محدد؛ يُطبق خارجاً فقط. | [1.4](01-architecture.md#topic-1.4) |
| Shared secret | — | المفتاح المشترك بين NAS وخادم RADIUS أو TACACS+؛ اختلافه سبب شائع لفشل المصادقة. | [5.1.b](05-security.md#topic-5.1.b) |
| Shared tree | RPT | الشجرة المشتركة (*,G) في PIM-SM التي جذرها RP. | [3.3.d](03-infrastructure.md#topic-3.3.d) |
| SIEM | SIEM | نظام جمع السجلات والأحداث الأمنية وربطها وتحليلها. | [5.4.a](05-security.md#topic-5.4.a) |
| Signatures (IPS) | — | أنماط معروفة للهجمات يقارن بها IPS الحركة. | [5.4.a](05-security.md#topic-5.4.a) |
| Simple Network Management Protocol | SNMP | بروتوكول مراقبة على UDP 161 (و162 للـ Traps)؛ SNMPv3 يضيف المصادقة والتشفير. | [4.1](04-network-assurance.md#topic-4.1) |
| Single point of failure | SPOF | مكوّن يؤدي فشله وحده إلى توقف الخدمة. | [1.1.b](01-architecture.md#topic-1.1.b) |
| Skew time (VRRP) | — | زمن إضافي في VRRP يحسب من الأولوية، يجعل الراوتر الأعلى أولوية يتولى الدور أولاً. | [3.3.c](03-infrastructure.md#topic-3.3.c) |
| Snapshot | — | لقطة لحالة VM في لحظة معينة للعودة إليها؛ ليست بديلاً عن النسخ الاحتياطي. | [2.1.b](02-virtualization.md#topic-2.1.b) |
| SNMP trap / inform | — | إشعار يرسله الوكيل دون طلب؛ Inform يُؤكَّد استلامه بخلاف Trap. | [4.1](04-network-assurance.md#topic-4.1) |
| SOAR | SOAR | أتمتة الاستجابة للحوادث الأمنية وتنسيقها بين الأدوات. | [5.4.a](05-security.md#topic-5.4.a) |
| Solicit-Map-Request | SMR | رسالة LISP تطلب من ITR تحديث map-cache لأن موقع EID تغير (مثل تنقل مضيف). | [1.3.a](01-architecture.md#topic-1.3.a) |
| Source Active | SA | رسالة MSDP تعلن مصدراً نشطاً لمجموعة لدى RP آخر. | [3.3.d](03-infrastructure.md#topic-3.3.d) |
| Source-Specific Multicast | SSM | نموذج ينضم فيه المستقبل إلى (S,G) محدد عبر IGMPv3 دون الحاجة إلى RP؛ النطاق 232.0.0.0/8. | [3.3.d](03-infrastructure.md#topic-3.3.d) |
| Source tree | SPT | شجرة أقصر مسار (S,G) جذرها المصدر نفسه. | [3.3.d](03-infrastructure.md#topic-3.3.d) |
| SPAN | SPAN | نسخ حركة منفذ أو VLAN إلى منفذ وجهة على السويتش نفسه لتحليلها بأداة مثل Wireshark. | [4.3](04-network-assurance.md#topic-4.3) |
| Speaker / Listener (SXP) | — | في SXP: المتكلم يرسل روابط IP إلى SGT، والمستمع يستقبلها ليطبق السياسة. | [5.4.d](05-security.md#topic-5.4.d) |
| SPF | SPF | خوارزمية Dijkstra لأقصر مسار يحسبها OSPF على قاعدة بيانات حالة الوصلة. | [3.2.a](03-infrastructure.md#topic-3.2.a) |
| SPF / LSA throttling | — | مؤقتات تؤخر حساب SPF وتوليد LSAs عند كثرة التغيرات لحماية المعالج. | [3.2.a](03-infrastructure.md#topic-3.2.a) |
| Spine-leaf (Clos) | — | تصميم بطبقتين كل Leaf فيه متصل بكل Spine، يعطي مسارات متساوية وقابلية توسع لحركة شرق-غرب. | [1.1.a](01-architecture.md#topic-1.1.a) |
| Split brain | — | صيرورة الراوترين Active معاً في FHRP بسبب انقطاع Hello بينهما. | [3.3.c](03-infrastructure.md#topic-3.3.c) |
| SPT switchover | — | تحول LHR من الشجرة المشتركة إلى شجرة المصدر بعد وصول أول حزمة (الافتراضي في IOS). | [3.3.d](03-infrastructure.md#topic-3.3.d) |
| SR-IOV | SR-IOV | تقسيم بطاقة الشبكة الفيزيائية إلى وظائف افتراضية (VFs) تُمرَّر مباشرة إلى VMs لأداء أعلى. | [2.1.c](02-virtualization.md#topic-2.1.c) |
| SSE / SASE | — | حافة خدمات الأمان السحابية (SSE) ودمجها مع SD-WAN في نموذج SASE. | [1.2.b](01-architecture.md#topic-1.2.b) |
| SSH | SSH | بروتوكول الإدارة الآمنة المشفرة على TCP 22؛ يتطلب اسم مضيف ونطاقاً ومفتاح RSA وip ssh version 2. | [5.1.a](05-security.md#topic-5.1.a) |
| StackWise | — | تكديس عدة سويتشات Catalyst بكابلات خاصة لتعمل جهازاً منطقياً واحداً. | [1.1.b](01-architecture.md#topic-1.1.b) |
| StackWise Virtual | SV | دمج سويتشين عبر وصلات إيثرنت ليعملا جهازاً منطقياً واحداً بمستوى تحكم واحد (يقابل VSS قديماً). | [1.1.a](01-architecture.md#topic-1.1.a) |
| StackWise Virtual Link | SVL | الوصلة بين عضوي StackWise Virtual التي تنقل التحكم والبيانات. | [2.1.c](02-virtualization.md#topic-2.1.c) |
| Standby (HSRP) | — | الراوتر الاحتياطي الذي يراقب Active ويتولى عند فشله. | [3.3.c](03-infrastructure.md#topic-3.3.c) |
| Stateful inspection | — | فحص ذو حالة: يتتبع الجدار الناري الاتصالات في جدول ويسمح بالردود تلقائياً. | [5.4.c](05-security.md#topic-5.4.c) |
| Stateful Switchover | SSO | تكرار مشرف يحافظ فيه الاحتياطي على حالة متزامنة (STANDBY HOT) فيتولى دون فقد التمرير، ويعمل مع NSF. | [1.1.b](01-architecture.md#topic-1.1.b) |
| Stateless packet filtering | — | فلترة كل حزمة بمعزل عن غيرها حسب ترويساتها، مثل ACL العادية. | [5.4.c](05-security.md#topic-5.4.c) |
| Stateless vs stateful ACL | — | ACL العادية لا تتذكر الاتصالات فتحتاج قاعدة للرد، بخلاف الجدار الناري ذي الحالة. | [5.2.a](05-security.md#topic-5.2.a) |
| Static NAT | — | ربط دائم واحد لواحد بين عنوان داخلي وعنوان عام، لنشر خادم داخلي. | [3.3.b](03-infrastructure.md#topic-3.3.b) |
| Static PAT (Port forwarding) | — | ربط منفذ على عنوان عام بمنفذ على مضيف داخلي. | [3.3.b](03-infrastructure.md#topic-3.3.b) |
| Status code | — | رمز رد HTTP من ثلاثة أرقام: 2xx نجاح، 4xx خطأ العميل، 5xx خطأ الخادم. | [6.5](06-automation-and-ai.md#topic-6.5) |
| Stratum | — | بعد مصدر NTP عن الساعة المرجعية؛ 1 متصل بساعة ذرية أو GPS، و16 غير متزامن. | [3.3.a](03-infrastructure.md#topic-3.3.a) |
| String (JSON) | — | نص بين علامتي تنصيص مزدوجتين فقط؛ المفردة غير مسموحة في JSON. | [6.2](06-automation-and-ai.md#topic-6.2) |
| Stub area | — | منطقة OSPF تمنع LSA الخارجية وتستبدلها بمسار افتراضي؛ Totally stubby تمنع المسارات بين المناطق أيضاً. | [3.2.b](03-infrastructure.md#topic-3.2.b) |
| Stub (EIGRP) | — | راوتر EIGRP لا يُستعلم عبره عن مسارات بديلة، فيحد من نطاق الاستعلامات ويقلل SIA. | [3.2.a](03-infrastructure.md#topic-3.2.a) |
| Stuck-In-Active | SIA | حالة EIGRP حين لا يرد جار على استعلام خلال مؤقت Active (3 دقائق افتراضياً) فيُعاد تشغيل الجوار معه؛ وفي IOS الحديث تُرسل SIA-Query عند منتصف المدة لتجنب الهدم إن كان الجار ما زال ينتظر غيره. | [3.2.a](03-infrastructure.md#topic-3.2.a) |
| Successor | — | في EIGRP: الجار الذي يمثل أفضل مسار حالي، ويُثبَّت في جدول التوجيه. | [3.2.a](03-infrastructure.md#topic-3.2.a) |
| Summarization | — | التلخيص: الإعلان عن بادئة واحدة تغطي عدة شبكات؛ في OSPF على ABR بـ area range وعلى ASBR بـ summary-address. | [3.2.b](03-infrastructure.md#topic-3.2.b) |
| Supervisor | — | وحدة المعالجة والتحكم في السويتش المعياري؛ وجود اثنتين يتيح SSO. | [1.1.b](01-architecture.md#topic-1.1.b) |
| Supplicant | — | برنامج 802.1X على الجهاز الطرفي الذي يقدم الهوية والاعتماد. | [5.4.b](05-security.md#topic-5.4.b) |
| Suspended (EtherChannel) | — | عضو معلّق (s) لأن إعداده لا يطابق القناة (السرعة، الوضع، VLANs). | [3.1.b](03-infrastructure.md#topic-3.1.b) |
| SWIM | SWIM | إدارة صور البرمجيات في Catalyst Center: صور ذهبية وتوزيع وتفعيل مع فحوص قبلية وبعدية. | [4.5](04-network-assurance.md#topic-4.5) |
| Switch spoofing | — | هجوم ينتحل فيه جهاز دور سويتش ليفاوض DTP ويحصل على Trunk. | [3.1.a](03-infrastructure.md#topic-3.1.a) |
| Symmetric active (NTP peer) | — | علاقة NTP بين نظيرين يتزامن كل منهما مع الآخر (ntp peer). | [3.3.a](03-infrastructure.md#topic-3.3.a) |
| Symmetric NAT | — | نوع NAT يغير المنفذ لكل وجهة، فيمنع الاتصال المباشر بين فرعين في SD-WAN ويفرض المرور عبر المركز. | [1.2.a](01-architecture.md#topic-1.2.a) |
| sys.argv | — | قائمة معاملات سطر الأوامر في Python؛ العنصر 0 اسم السكربت. | [6.1](06-automation-and-ai.md#topic-6.1) |
| Syslog | — | رسائل السجل بصيغة %FACILITY-SEVERITY-MNEMONIC ومستويات من 0 (طوارئ) إلى 7 (تصحيح). | [4.1](04-network-assurance.md#topic-4.1) |
| sys.peer | — | مصدر NTP المختار فعلاً للمزامنة، يُعلَّم بالرمز * في show ntp associations. | [3.3.a](03-infrastructure.md#topic-3.3.a) |
| System ID extension | — | رقم VLAN أو نسخة MST المضاف إلى أولوية الجسر، لذلك تكون الأولوية مضاعفات 4096. | [3.1.c](03-infrastructure.md#topic-3.1.c) |
| System priority (LACP) | — | أولوية النظام في LACP؛ الأقل يقرر أي المنافذ تكون نشطة. | [3.1.b](03-infrastructure.md#topic-3.1.b) |

<a id="gl-t"></a>

### T

| المصطلح (English) | الاختصار | المعنى بالعربية | انظر القسم |
|---|---|---|---|
| TACACS+ | — | بروتوكول AAA من Cisco على TCP 49، يفصل المصادقة والتفويض والمحاسبة ويشفر الجسم كله؛ المفضل لإدارة الأجهزة. | [5.1.b](05-security.md#topic-5.1.b) |
| Tag (VLAN) | — | الوسم المضاف إلى الإطار على Trunk ليعرف المستقبل VLAN الخاصة به. | [3.1.a](03-infrastructure.md#topic-3.1.a) |
| Talos | — | فريق استخبارات التهديدات في Cisco الذي يغذي المنتجات بالتواقيع والسمعة. | [5.4.a](05-security.md#topic-5.4.a) |
| Telemetry | — | بيانات تشغيل يرسلها الجهاز إلى المتحكم أو المجمّع بالدفع بدلاً من الاستطلاع. | [4.5](04-network-assurance.md#topic-4.5) |
| Templates (NetFlow v9 / IPFIX) | — | وصف حقول السجلات يرسله المصدِّر دورياً حتى يفهم المجمّع البيانات. | [4.2](04-network-assurance.md#topic-4.2) |
| Template (VM) | — | صورة جهاز افتراضي معدة مسبقاً لإنشاء أجهزة متطابقة بسرعة. | [2.1.b](02-virtualization.md#topic-2.1.b) |
| Terraform | — | أداة بنية تحتية كرمز تصريحية تخطط التغييرات (plan) ثم تطبقها (apply)، ومخصصة للتوفير أكثر من الإعداد. | [6.7](06-automation-and-ai.md#topic-6.7) |
| Threat defense | — | الدفاع ضد التهديدات على امتداد الهجوم: قبله (منع) وأثناءه (كشف وحظر) وبعده (احتواء وتحقيق). | [5.4.a](05-security.md#topic-5.4.a) |
| Time-based ACL | — | قائمة وصول تُفعّل قواعدها في أوقات محددة عبر time-range. | [5.2.a](05-security.md#topic-5.2.a) |
| Token | — | رمز وصول مؤقت يُمنح بعد المصادقة ويُرسل مع الطلبات بدلاً من كلمة المرور، مثل X-Auth-Token. | [5.3](05-security.md#topic-5.3) |
| Token bucket | — | النموذج الرياضي للـ Policing والـ Shaping: CIR معدل الملء وBc حجم الدلو. | [1.4](01-architecture.md#topic-1.4) |
| Topology change | TC | حدث STP عند انتقال منفذ غير Edge إلى التمرير، يسبب تفريغ جداول MAC. | [3.1.c](03-infrastructure.md#topic-3.1.c) |
| Traceroute | — | أداة تكشف القفزات إلى الوجهة بزيادة TTL تدريجياً؛ رموز مثل !H و!A و* تدل على السبب. | [4.1](04-network-assurance.md#topic-4.1) |
| Track object | — | كائن تتبع مرقم (track) يعكس حالة واجهة أو عملية IP SLA ويُربط بمسار أو FHRP أو EEM. | [4.4](04-network-assurance.md#topic-4.4) |
| Trailing comma | — | فاصلة بعد آخر عنصر في كائن أو مصفوفة؛ غير مسموحة في JSON وتسبب خطأ تحليل. | [6.2](06-automation-and-ai.md#topic-6.2) |
| Transactions (NETCONF) | — | تطبيق مجموعة تغييرات ككل أو لا شيء، ميزة NETCONF الأساسية على CLI. | [4.6](04-network-assurance.md#topic-4.6) |
| Transform set | — | مجموعة خوارزميات ESP (تشفير وسلامة) ووضع النقل في IPsec. | [2.2.b](02-virtualization.md#topic-2.2.b) |
| Transit (SD-Access) | — | الربط بين مواقع نسيج متعددة: IP-based transit أو SD-Access transit. | [1.3.b](01-architecture.md#topic-1.3.b) |
| Transparent clock | TC | سويتش PTP يمرر الرسائل ويضيف إليها زمن بقائها داخله لتصحيحها. | [3.3.a](03-infrastructure.md#topic-3.3.a) |
| Transparent mode (firewall) | — | وضع الجدار الناري كجسر طبقة ثانية دون تغيير العناوين. | [5.4.c](05-security.md#topic-5.4.c) |
| Transport independence | — | ميزة SD-WAN: أي وصلة (MPLS أو إنترنت أو LTE) تعمل كنقل للأنفاق نفسها. | [1.2.b](01-architecture.md#topic-1.2.b) |
| Transport Locator | TLOC | نقطة نهاية النقل في SD-WAN: عنوان النظام واللون والتغليف. | [1.2.a](01-architecture.md#topic-1.2.a) |
| Trunk | — | وصلة تحمل عدة VLANs بوسم 802.1Q بين سويتشين أو سويتش وراوتر أو مضيف افتراضي. | [3.1.a](03-infrastructure.md#topic-3.1.a) |
| Trust boundary | — | حد الثقة: النقطة التي تُقبل عندها علامات QoS من الأجهزة أو يُعاد تعليمها. | [1.1.a](01-architecture.md#topic-1.1.a) |
| Trustpoint | — | إعداد PKI في IOS يربط الجهاز بجهة إصدار وشهادة، ويستخدمه خادم HTTPS. | [5.3](05-security.md#topic-5.3) |
| TrustSec | — | إطار Cisco للتقسيم بحسب الهوية: تصنيف بـ SGT ونقله وفرض SGACL. | [5.4.d](05-security.md#topic-5.4.d) |
| Tunnel | — | نفق: تغليف حزمة داخل أخرى لنقلها عبر شبكة وسيطة، مثل GRE وIPsec وVXLAN. | [2.2.b](02-virtualization.md#topic-2.2.b) |
| Type 1 hypervisor | — | مشرف يعمل مباشرة على العتاد (Bare-metal) مثل ESXi وHyper-V وKVM (في تصنيف معظم المراجع)؛ للخوادم والإنتاج. | [2.1.a](02-virtualization.md#topic-2.1.a) |
| Type 2 hypervisor | — | مشرف يعمل كتطبيق فوق نظام تشغيل مضيف (Hosted) مثل VMware Workstation وVirtualBox؛ للمعامل والتعلم. | [2.1.a](02-virtualization.md#topic-2.1.a) |
| Typedef (YANG) | — | تعريف نوع جديد في YANG مبني على نوع أساسي مع قيود مثل range وpattern. | [6.3](06-automation-and-ai.md#topic-6.3) |

<a id="gl-u"></a>

### U

| المصطلح (English) | الاختصار | المعنى بالعربية | انظر القسم |
|---|---|---|---|
| udp-jitter | — | عملية IP SLA ترسل حزم UDP متتابعة لقياس الارتجاف والفقد والتأخير في كل اتجاه، وتحتاج Responder. | [4.4](04-network-assurance.md#topic-4.4) |
| Umbrella / Secure Access | — | خدمات Cisco السحابية لأمان DNS وSWG وSSE. | [5.4.a](05-security.md#topic-5.4.a) |
| Underlay | — | الشبكة السفلية: البنية الموجهة الفعلية التي تنقل حزم الأنفاق. | [1.1.a](01-architecture.md#topic-1.1.a) |
| Unequal-cost load balancing | — | توزيع الحمل على مسارات بتكاليف مختلفة؛ يدعمه EIGRP بالأمر variance بشرط Feasibility Condition. | [3.2.a](03-infrastructure.md#topic-3.2.a) |
| Uplink / Downlink MACsec | — | MACsec بين السويتشات (غالباً بـ MKA PSK) أو بين السويتش والمضيف (مفتاح من 802.1X). | [5.4.d](05-security.md#topic-5.4.d) |
| URI | URI | معرّف المورد في REST، مثل /restconf/data/ietf-interfaces:interfaces/interface=GigabitEthernet1. | [4.6](04-network-assurance.md#topic-4.6) |
| URL filtering | — | حظر المواقع أو السماح بها حسب الفئة والسمعة. | [5.4.c](05-security.md#topic-5.4.c) |
| User EXEC / Privileged EXEC | — | وضعا CLI: الأول (>) للعرض المحدود بمستوى 1، والثاني (#) بمستوى 15 للعرض والإعداد. | [5.1.a](05-security.md#topic-5.1.a) |

<a id="gl-v"></a>

### V

| المصطلح (English) | الاختصار | المعنى بالعربية | انظر القسم |
|---|---|---|---|
| Validator (SD-WAN) | — | عنصر التنسيق في SD-WAN (vBond سابقاً): أول نقطة اتصال للأطراف، يصادقها ويخبرها بعناوين المدير والمتحكم ويكشف NAT. | [1.2.a](01-architecture.md#topic-1.2.a) |
| Variance | — | مضاعف في EIGRP يسمح باستخدام مسارات Feasible successor مقياسها أقل من variance × FD. | [3.2.a](03-infrastructure.md#topic-3.2.a) |
| Vault | — | خزنة أسرار مركزية تحفظ بيانات الاعتماد وتمنحها للسكربتات عند الحاجة. | [5.3](05-security.md#topic-5.3) |
| vCPU | vCPU | معالج افتراضي يخصصه المشرف للجهاز الافتراضي ويجدوله على الأنوية الفيزيائية. | [2.1.a](02-virtualization.md#topic-2.1.a) |
| Vendor lock-in | — | الارتباط بمصنّع واحد بحيث يصعب الانتقال إلى غيره؛ من حدود حلول SD-WAN. | [1.2.b](01-architecture.md#topic-1.2.b) |
| Verdict (sandbox) | — | حكم بيئة العزل على الملف: سليم أو خبيث أو مشبوه. | [5.4.a](05-security.md#topic-5.4.a) |
| View (SNMP) | — | تحديد أجزاء شجرة MIB التي يمكن لمجموعة SNMPv3 قراءتها أو كتابتها. | [4.1](04-network-assurance.md#topic-4.1) |
| Virtual environment (venv) | — | بيئة Python معزولة لكل مشروع تُنشأ بـ python3 -m venv وتُثبّت فيها المكتبات بـ pip. | [6.1](06-automation-and-ai.md#topic-6.1) |
| Virtual Guest Tagging | VGT | أسلوب يمرر فيه السويتش الافتراضي الإطارات موسومة إلى VM، والضيف نفسه يتعامل مع الوسم. | [2.1.c](02-virtualization.md#topic-2.1.c) |
| Virtual IP | VIP | العنوان الافتراضي المشترك في FHRP الذي يضعه المضيفون كبوابة افتراضية. | [3.3.c](03-infrastructure.md#topic-3.3.c) |
| Virtual link (OSPF) | — | وصلة منطقية عبر منطقة عادية تربط منطقة منفصلة بالمنطقة 0؛ حل مؤقت لا تصميم دائم. | [3.2.b](03-infrastructure.md#topic-3.2.b) |
| Virtual MAC address | — | عنوان MAC الافتراضي للبوابة: HSRPv1 0000.0c07.acXX وHSRPv2 0000.0c9f.fXXX وVRRP 0000.5e00.01XX. | [3.3.c](03-infrastructure.md#topic-3.3.c) |
| Virtual machine | VM | حاسوب افتراضي بموارد افتراضية (vCPU وذاكرة وأقراص وبطاقات) ونظام تشغيل ضيف. | [2.1.b](02-virtualization.md#topic-2.1.b) |
| Virtual Network | VN | شبكة افتراضية في SD-Access تقابل VRF؛ أساس التقسيم الكبير. | [1.3.a](01-architecture.md#topic-1.3.a) |
| Virtual Router Redundancy Protocol | VRRP | بروتوكول IETF مفتوح لتكرار البوابة (RFC 5798 للإصدار 3)؛ Master وBackup، العنوان 224.0.0.18. | [3.3.c](03-infrastructure.md#topic-3.3.c) |
| Virtual Routing and Forwarding | VRF | جداول توجيه وتمرير منفصلة داخل الراوتر الواحد، تسمح بتداخل العناوين والتقسيم. | [2.2.a](02-virtualization.md#topic-2.2.a) |
| Virtual switch | — | سويتش برمجي داخل المضيف يربط vNICs ببعضها وبالمنافذ الفيزيائية، مثل vSS وvDS وOVS. | [2.1.c](02-virtualization.md#topic-2.1.c) |
| Virtual Switch Tagging | VST | أسلوب يضيف فيه السويتش الافتراضي الوسم ويزيله حسب Port group، والوصلة الصاعدة Trunk. | [2.1.c](02-virtualization.md#topic-2.1.c) |
| VLAN ACL | VACL | تصفية كل الحركة داخل VLAN بما فيها الحركة بين مضيفين في الشبكة نفسها. | [5.2.a](05-security.md#topic-5.2.a) |
| VLAN-to-SGT | — | ربط كل أجهزة VLAN معينة بـ SGT واحد، مفيد أثناء الهجرة. | [5.4.d](05-security.md#topic-5.4.d) |
| vManage / vSmart / vBond | — | الأسماء السابقة لـ SD-WAN Manager وController وValidator. | [1.2.a](01-architecture.md#topic-1.2.a) |
| VMware ESXi | — | مشرف VMware من النوع الأول، يُدار بـ vCenter ويستخدم vSS وvDS. | [2.1.b](02-virtualization.md#topic-2.1.b) |
| VNF | VNF | وظيفة شبكة افتراضية تعمل كـ VM، مثل Catalyst 8000V أو جدار ناري افتراضي. | [2.1.b](02-virtualization.md#topic-2.1.b) |
| vNIC | vNIC | بطاقة شبكة افتراضية في الجهاز الافتراضي متصلة بسويتش افتراضي. | [2.1.b](02-virtualization.md#topic-2.1.b) |
| vRAM | — | الذاكرة الافتراضية المخصصة لـ VM. | [2.1.b](02-virtualization.md#topic-2.1.b) |
| VRF-aware | — | خدمة تفهم VRF مثل ping vrf وNAT وDHCP relay وSNMP؛ بدونها تعمل الخدمة في الجدول العام فقط. | [2.2.a](02-virtualization.md#topic-2.2.a) |
| VRF-lite | — | VRFs بلا MPLS، يُنقل الفصل بينها بواجهات فرعية لكل VRF من قفزة إلى قفزة. | [1.3.b](01-architecture.md#topic-1.3.b) |
| VSPAN | — | استخدام VLAN كاملة مصدراً لجلسة SPAN. | [4.3](04-network-assurance.md#topic-4.3) |
| vSS / vDS | — | السويتش القياسي في VMware لكل مضيف، والسويتش الموزع المُدار مركزياً من vCenter عبر عدة مضيفين. | [2.1.c](02-virtualization.md#topic-2.1.c) |
| VTI | VTI | واجهة نفق افتراضية مع tunnel mode ipsec ipv4، تجعل IPsec مبنياً على التوجيه. | [2.2.b](02-virtualization.md#topic-2.2.b) |
| VTP domain | VTP | اسم نطاق بروتوكول VTP تحمله رسائل DTP؛ اختلافه يمنع تشكيل Trunk بالتفاوض (auto/desirable) وتظهر DTP-5-DOMAINMISMATCH، أما mode trunk على الطرفين فلا يتأثر. | [3.1.a](03-infrastructure.md#topic-3.1.a) |
| VT-x / AMD-V | — | امتدادات المعالج للافتراضية العتادية التي تحتاجها المشرفات الحديثة. | [2.1.a](02-virtualization.md#topic-2.1.a) |
| VXLAN | VXLAN | تغليف إطارات الطبقة الثانية في UDP 4789 مع معرّف VNI من 24 بت (16 مليون شبكة)، وفق RFC 7348. | [2.3.b](02-virtualization.md#topic-2.3.b) |
| VXLAN Network Identifier | VNI | معرّف الشبكة في VXLAN من 24 بت، يقابل VLAN أو VRF. | [2.3.b](02-virtualization.md#topic-2.3.b) |
| VXLAN Tunnel Endpoint | VTEP | الجهاز الذي يغلف VXLAN ويفك تغليفها؛ عنوانه عادة Loopback. | [2.3.b](02-virtualization.md#topic-2.3.b) |

<a id="gl-w"></a>

### W

| المصطلح (English) | الاختصار | المعنى بالعربية | انظر القسم |
|---|---|---|---|
| WAN Edge | — | راوتر الفرع أو المركز في SD-WAN الذي يبني أنفاق البيانات ويطبق السياسات. | [1.2.a](01-architecture.md#topic-1.2.a) |
| WebAuth | — | مصادقة عبر صفحة ويب للضيوف أو الأجهزة بلا Supplicant. | [5.4.b](05-security.md#topic-5.4.b) |
| Weight (BGP) | — | سمة Cisco محلية على الراوتر فقط؛ الأعلى يُفضَّل، وهي أول معيار في اختيار المسار. | [3.2.c](03-infrastructure.md#topic-3.2.c) |
| Weighted Random Early Detection | WRED | إسقاط عشوائي مبكر قبل امتلاء الطابور حسب DSCP لتجنب التزامن العام لـ TCP. | [1.4](01-architecture.md#topic-1.4) |
| Well-known host-meta | — | المسار /.well-known/host-meta الذي يكشف جذر RESTCONF على الجهاز. | [4.6](04-network-assurance.md#topic-4.6) |
| Wide metrics | — | مقاييس EIGRP بـ 64 بت في Named mode لتمييز السرعات العالية (مع metric rib-scale). | [3.2.a](03-infrastructure.md#topic-3.2.a) |
| Wildcard mask | — | قناع البتات المعكوس في ACL وOSPF: 0 يجب أن يتطابق، 1 لا يهم. | [5.2.a](05-security.md#topic-5.2.a) |

<a id="gl-x"></a>

### X

| المصطلح (English) | الاختصار | المعنى بالعربية | انظر القسم |
|---|---|---|---|
| X-Auth-Token | — | ترويسة HTTP التي يحمل فيها العميل رمز Catalyst Center في كل طلب. | [5.3](05-security.md#topic-5.3) |
| XDR | XDR | الكشف والاستجابة الممتدة: ربط أحداث الشبكة والأجهزة الطرفية والبريد والسحابة في منصة واحدة. | [5.4.a](05-security.md#topic-5.4.a) |
| XPath / subtree filter | — | طريقتا تصفية في NETCONF لطلب جزء محدد من البيانات بدلاً من الإعداد كله. | [4.6](04-network-assurance.md#topic-4.6) |
| X-XSRF-TOKEN | — | ترويسة رمز منع التزوير التي يطلبها SD-WAN Manager مع POST وPUT وDELETE. | [6.4](06-automation-and-ai.md#topic-6.4) |

<a id="gl-y"></a>

### Y

| المصطلح (English) | الاختصار | المعنى بالعربية | انظر القسم |
|---|---|---|---|
| YAML | — | صيغة بيانات مقروءة تعتمد المسافات البادئة، تُكتب بها Playbooks وInventory في Ansible. | [6.7](06-automation-and-ai.md#topic-6.7) |
| YANG | YANG | لغة نمذجة البيانات (RFC 7950) لوصف الإعداد والحالة والعمليات بأنواع وقيود قابلة للتحقق. | [6.3](06-automation-and-ai.md#topic-6.3) |

<a id="gl-z"></a>

### Z

| المصطلح (English) | الاختصار | المعنى بالعربية | انظر القسم |
|---|---|---|---|
| Zero-Touch Provisioning | ZTP | تجهيز الجهاز الجديد تلقائياً عند توصيله دون تدخل يدوي (PnP في SD-WAN وCatalyst Center). | [1.2.b](01-architecture.md#topic-1.2.b) |
| Zero Trust | — | عدم الثقة بأي مستخدم أو جهاز افتراضياً حتى داخل الشبكة، والتحقق المستمر من الهوية والسياق. | [5.4.a](05-security.md#topic-5.4.a) |

---

### ملاحظات على استخدام المصطلحات في الامتحان

- **المخطط الرسمي هو المرجع:** إذا ورد مصطلح في نص الموضوع الرسمي (مثل «conditional debugs» في 4.1 أو «root guard and BPDU guard» في 3.1.c) فتوقع أن يُسأل عنه مباشرة. ستجد في بداية كل قسم من أقسام الكتاب نص الموضوع الرسمي بالإنجليزية كما نشرته Cisco.
- **الأفعال في المخطط تحدد العمق:** «Describe» يعني أن تعرف المفهوم ومكوناته، و«Interpret» يعني أن تقرأ إعداداً أو مخرجات جاهزة وتفهمها، و«Configure and verify» يعني أن تكتب الأوامر وتقرأ مخرجات التحقق. لذلك فإن مصطلحات موضوعات «Configure» تحتاج ربطها بالأوامر في [الملحق A2](A2-command-reference.md).
- **احفظ أزواج المقارنة:** كثير من الأسئلة تقارن بين مصطلحين: Type 1 وType 2، وRSTP وMST، وEIGRP وOSPF، وHSRP وVRRP، وPIM-SM وSSM، وSPAN وRSPAN وERSPAN، وRADIUS وTACACS+، وNETCONF وRESTCONF، وAgent وAgentless. ارجع إلى جداول المقارنة في الأقسام المرتبطة.
- **لا تحفظ التعريف وحده:** اربط كل مصطلح بسؤالين: «أين يُستخدم؟» و«ماذا يحدث إذا أخطأت في إعداده؟». قسم «الأخطاء الشائعة» في كل موضوع يجيب عن السؤال الثاني.
