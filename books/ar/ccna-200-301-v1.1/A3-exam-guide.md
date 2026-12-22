## الملحق A3 — دليل الامتحان وخطة المذاكرة (Exam Guide)

هذا الملحق هو خريطتك من أول يوم مذاكرة حتى لحظة الضغط على زر «إنهاء الامتحان». يجمع الحقائق الرسمية التي تنشرها Cisco عن امتحان 200-301، ويشرح طبيعة الأسئلة وإدارة الوقت، ويقدّم خطتين للمذاكرة (12 أسبوعاً و6 أسابيع) مرتبطتين بفصول الكتاب والـ Labs وبنوك الأسئلة ومحاكي الامتحانات في هذا المستودع. وفي آخره قائمة تقييم ذاتي بكل هدف رسمي، وجداول الأرقام التي يجب أن تحفظها.

> **مبدأ هذا الملحق:** لا يحتوي أي سؤال حقيقي من الامتحان ولا أي «تسريبات» (Dumps). الاعتماد على التسريبات يخالف اتفاقية Cisco للمرشحين وقد يؤدي إلى إلغاء الشهادة، والأهم أنه لا يبني مهندساً. كل ما هنا مبني على قائمة الأهداف الرسمية المنشورة.

---

### A3.1 حقائق الامتحان الرسمية

| البند | القيمة | المصدر |
|---|---|---|
| رمز الامتحان | 200-301 CCNA | صفحة الامتحان الرسمية من Cisco |
| اسم الامتحان | Implementing and Administering Cisco Solutions (CCNA) | صفحة الامتحان |
| إصدار قائمة الأهداف التي يغطيها الكتاب | v1.1 | [قائمة الأهداف الرسمية (PDF)](https://learningcontent.cisco.com/documents/marketing/exam-topics/200-301-CCNA-v1.1.pdf) |
| مدة الامتحان | 120 دقيقة | صفحة الامتحان |
| الشهادة التي يمنحها | CCNA (امتحان واحد فقط، دون متطلبات مسبقة رسمية) | صفحة الشهادة |
| جهة التقديم | Pearson VUE (في مركز اختبار أو عن بعد بمراقبة عبر الإنترنت) | صفحة Cisco للتسجيل |
| عدد الأسئلة | **لا تنشر Cisco عدداً ثابتاً للأسئلة** | — |
| درجة النجاح | **لا تنشر Cisco درجة نجاح ثابتة**؛ قد تتغير حسب نسخة الامتحان | سياسة Cisco المعلنة |

**تنبيه مهم:** أي رقم تقرؤه على الإنترنت عن «عدد الأسئلة» أو «درجة النجاح» هو تقدير من تجارب أشخاص، وليس رقماً رسمياً. لا تبنِ استعدادك على نسبة نجاح متوقعة؛ استعد لتفهم كل هدف. وقبل الحجز راجع صفحة الامتحان على موقع Cisco لتتأكد من الإصدار الحالي لقائمة الأهداف ومن السياسات (السعر، واللغات، وإعادة الامتحان)، لأن هذه التفاصيل تتغير.

#### المجالات الستة وأوزانها

| المجال | الاسم | الوزن | الفصل في الكتاب |
|---|---|---|---|
| 1.0 | أساسيات الشبكات (Network Fundamentals) | 20% | [الفصل 1](01-network-fundamentals.md) |
| 2.0 | الوصول إلى الشبكة (Network Access) | 20% | [الفصل 2](02-network-access.md) |
| 3.0 | الاتصال عبر IP (IP Connectivity) | 25% | [الفصل 3](03-ip-connectivity.md) |
| 4.0 | خدمات IP (IP Services) | 10% | [الفصل 4](04-ip-services.md) |
| 5.0 | أساسيات الأمان (Security Fundamentals) | 15% | [الفصل 5](05-security-fundamentals.md) |
| 6.0 | الأتمتة والبرمجة (Automation and Programmability) | 10% | [الفصل 6](06-automation-and-programmability.md) |

**كيف تقرأ الأوزان؟** الوزن نسبة تقريبية من محتوى الامتحان، وليس عدد أسئلة مضموناً. المجالات 1 و2 و3 معاً تمثل 65%، وهي أيضاً الأساس الذي تُبنى عليه بقية المجالات: لا يمكنك فهم NAT دون التوجيه، ولا أمان الطبقة الثانية دون VLAN وDHCP. لذلك تخصص الخطتان أدناه أكثر من نصف الوقت لهذه المجالات الثلاثة. لكن لا تهمل المجال 6: وزنه 10% وهو من أسهل المجالات في جمع الدرجات إذا فهمت REST وJSON والفرق بين الشبكات التقليدية والمعتمدة على الـ Controller.

---

### A3.2 أنواع الأسئلة المتوقعة

تنشر Cisco وصفاً عاماً لأشكال الأسئلة التي قد تظهر في امتحاناتها. قد تواجه بعضها أو كلها:

| النوع | ما يطلبه منك | كيف تستعد |
|---|---|---|
| اختيار من متعدد بإجابة واحدة (Multiple choice, single answer) | اختيار أفضل إجابة | اقرأ كل الخيارات قبل الاختيار؛ كثيراً ما تكون هناك إجابة «صحيحة جزئياً» وأخرى «أدق» |
| اختيار من متعدد بعدة إجابات (Multiple choice, multiple answers) | اختيار عدد محدد من الإجابات («Choose two») | العدد المطلوب مكتوب في السؤال؛ التزم به تماماً |
| السحب والإفلات (Drag and drop) | مطابقة مصطلحات بتعريفاتها، أو ترتيب خطوات، أو تصنيف عناصر | جداول المقارنة في الكتاب (TCP/UDP، أدوار STP، أنواع الهجمات، RADIUS/TACACS+) هي أفضل تمرين |
| ملء الفراغ (Fill in the blank) | كتابة قيمة أو أمر | الدقة الحرفية مهمة؛ تدرب على الحساب الذهني للـ Subnets |
| مجموعة أسئلة على سيناريو واحد (Testlet) | عدة أسئلة اختيار من متعدد على مخطط أو مخرجات واحدة | اقرأ المخطط مرة واحدة بعناية ودوّن العناوين على اللوح |
| محاكاة جزئية (Simlet) | تتصل بجهاز وتنفذ أوامر `show` للإجابة عن أسئلة | تعوّد على قراءة مخرجات `show` بسرعة: هذا ما تدربك عليه أقسام «مثال عملي» و«استكشاف الأعطال» |
| محاكاة كاملة (Simulation / Lab) | إعداد أو إصلاح جهاز أو أكثر عبر الـ CLI | الـ Labs في المستودع؛ نفذها حتى تكتب الأوامر دون الرجوع إلى المرجع |

**ملاحظات عملية:**

- **لا تفترض أنك ستعود إلى سؤال سابق.** في امتحانات Cisco لا يُسمح عادةً بالرجوع إلى سؤال بعد تجاوزه؛ اقرأ التعليمات التي تظهر في بداية الامتحان. أجب عن كل سؤال وكأنه الأخير.
- **في المحاكاة:** قد لا تتوفر كل ميزات IOS مثل الإكمال بـ Tab أو `?` أو `do` أو بعض أوامر `show`. تعلّم الأوامر كاملة، وتحقق من عملك بـ `show` قبل الانتقال، واحفظ الإعداد بـ `copy running-config startup-config` إذا طُلب منك أو لم يُذكر خلاف ذلك.
- **اقرأ السؤال مرتين:** كلمات مثل «NOT» و«BEST» و«FIRST» و«MOST likely» و«Choose two» تغيّر الإجابة كلياً.
- **الأسئلة اللغوية:** الامتحان بالإنجليزية. استخدم [الملحق A1](A1-glossary.md) لتثبيت المصطلحات الإنجليزية، وتعوّد على قراءة الأسئلة في بنوك الأسئلة بالإنجليزية كما هي.

---

### A3.3 إدارة الوقت في الامتحان

120 دقيقة لعدد غير معلن من الأسئلة يعني أنك لا تستطيع حساب «دقيقة لكل سؤال» مسبقاً بدقة. اتبع هذه القواعد:

1. **في أول دقيقة:** انظر إلى عدد الأسئلة المعروض على الشاشة (يظهر عادةً عداد مثل «Question 1 of N») واحسب متوسط الوقت المتاح لكل سؤال بعد حجز وقت إضافي للمحاكاة.
2. **قاعدة الدقيقتين:** إذا تجاوزت دقيقتين في سؤال اختيار من متعدد ولم تصل إلى إجابة، استبعد الخيارات الخاطئة واختر الأرجح وانتقل. السؤال المتروك لا يمنحك أي درجة، فلا تترك سؤالاً دون إجابة.
3. **المحاكاة تستهلك الوقت:** قد تحتاج المحاكاة الواحدة 8 إلى 15 دقيقة. ادخل إليها بخطة: اقرأ المطلوب كاملاً، وارسم في ذهنك أو على اللوح ما ستفعله، ثم نفّذ، ثم تحقق.
4. **نقاط المراجعة الزمنية:** عند ربع الوقت (30 دقيقة) يجب أن تكون قد أنهيت ربع الأسئلة تقريباً، وعند المنتصف نصفها. إذا تأخرت، سرّع في الأسئلة النظرية لتوفّر وقتاً للمحاكاة.
5. **الحساب الذهني:** حسابات الـ Subnets يجب أن تأخذ أقل من 30 ثانية. إذا كانت تأخذ أكثر، فهذا أهم ما تتدرب عليه قبل الامتحان (انظر [1.6](01-network-fundamentals.md#topic-1.6)).
6. **اللوح والقلم:** استخدمهما لجدول الـ Subnets (/24 إلى /30) في بداية الامتحان إذا سمحت التعليمات بذلك، ولتدوين العناوين في المخططات.

---

### A3.4 خطة الـ 12 أسبوعاً (للمبتدئ أو للعامل بدوام كامل)

**الإيقاع المقترح:** 8 إلى 12 ساعة أسبوعياً: خمس جلسات قصيرة (قراءة القسم وأسئلة المراجعة) وجلسة طويلة في نهاية الأسبوع (لابان أو ثلاثة واختبار في المحاكي). كل أسبوع ينتهي باختبار مواضيع الأسبوع في [محاكي الامتحانات](../../../exam/index.html)؛ لا تنتقل إذا كانت نتيجتك أقل من 80%، بل راجع الأقسام الضعيفة.

| الأسبوع | أقسام الكتاب | الـ Labs | بنك الأسئلة | هدف الأسبوع |
|---|---|---|---|---|
| 1 | [1.1.a–1.1.h](01-network-fundamentals.md#topic-1.1.a)، [1.2.a–1.2.f](01-network-fundamentals.md#topic-1.2.a)، [1.3.a](01-network-fundamentals.md#topic-1.3.a)، [1.3.b](01-network-fundamentals.md#topic-1.3.b) | [01-01](../../../ccna/01-network-fundamentals/labs/ccna-lab-01-01-small-office-network/README.md)، [01-04](../../../ccna/01-network-fundamentals/labs/ccna-lab-01-04-soho-two-tier-campus-roles/README.md)، [01-06](../../../ccna/01-network-fundamentals/labs/ccna-lab-01-06-three-tier-wan-ngfw-ips-media/README.md) | [1.1.a](../../../questions/ccna-200-301-v1.1/1.1.a.yaml)، [1.2.b](../../../questions/ccna-200-301-v1.1/1.2.b.yaml)، [1.3.a](../../../questions/ccna-200-301-v1.1/1.3.a.yaml) | تسمية كل جهاز ووظيفته، والمعماريات، وأنواع الـ Cables |
| 2 | [1.4](01-network-fundamentals.md#topic-1.4)، [1.5](01-network-fundamentals.md#topic-1.5)، [1.6](01-network-fundamentals.md#topic-1.6)، [1.7](01-network-fundamentals.md#topic-1.7) | [02-02](../../../ccna/02-osi-and-tcpip-models/labs/ccna-lab-02-02-transport-ports-mtu/README.md)، [05-01](../../../ccna/05-subnetting-and-vlsm/labs/ccna-lab-05-01-vlsm-design/README.md)، [05-03](../../../ccna/05-subnetting-and-vlsm/labs/ccna-lab-05-03-readdressing-overlap/README.md) | [1.4](../../../questions/ccna-200-301-v1.1/1.4.yaml)، [1.5](../../../questions/ccna-200-301-v1.1/1.5.yaml)، [1.6](../../../questions/ccna-200-301-v1.1/1.6.yaml)، [1.7](../../../questions/ccna-200-301-v1.1/1.7.yaml) | حساب أي Subnet ذهنياً في أقل من 30 ثانية |
| 3 | [1.8](01-network-fundamentals.md#topic-1.8)، [1.9.a–1.9.d](01-network-fundamentals.md#topic-1.9.a)، [1.10](01-network-fundamentals.md#topic-1.10) | [04-01](../../../ccna/04-ipv4-and-ipv6-addressing/labs/ccna-lab-04-01-dual-stack-addressing/README.md)، [04-02](../../../ccna/04-ipv4-and-ipv6-addressing/labs/ccna-lab-04-02-ipv6-dhcpv6-static-routing/README.md)، [04-05](../../../ccna/04-ipv4-and-ipv6-addressing/labs/ccna-lab-04-05-eui64-derivation-anycast-ospfv3/README.md) | [1.8](../../../questions/ccna-200-301-v1.1/1.8.yaml)، [1.9.d](../../../questions/ccna-200-301-v1.1/1.9.d.yaml)، [1.10](../../../questions/ccna-200-301-v1.1/1.10.yaml) | اختصار عناوين IPv6، واشتقاق EUI-64، وقراءة ipconfig و`ip addr` |
| 4 | [1.11.a–1.11.d](01-network-fundamentals.md#topic-1.11.a)، [1.12](01-network-fundamentals.md#topic-1.12)، [1.13.a–1.13.d](01-network-fundamentals.md#topic-1.13.a) | [03-01](../../../ccna/03-ethernet-and-switching/labs/ccna-lab-03-01-mac-learning-port-security/README.md)، [03-04](../../../ccna/03-ethernet-and-switching/labs/ccna-lab-03-04-unknown-unicast-flooding-analysis/README.md)، [11-04](../../../ccna/11-wireless-networking/labs/ccna-lab-11-04-rf-math-24ghz-channel-plan/README.md)، [01-05](../../../ccna/01-network-fundamentals/labs/ccna-lab-01-05-linux-host-virtualization-architectures/README.md) | [1.11.a](../../../questions/ccna-200-301-v1.1/1.11.a.yaml)، [1.12](../../../questions/ccna-200-301-v1.1/1.12.yaml)، [1.13.d](../../../questions/ccna-200-301-v1.1/1.13.d.yaml) | **اختبار المجال 1 كاملاً في المحاكي** |
| 5 | [2.1.a–2.1.c](02-network-access.md#topic-2.1.a)، [2.2.a–2.2.c](02-network-access.md#topic-2.2.a)، [2.3](02-network-access.md#topic-2.3) | [06-01](../../../ccna/06-vlans-and-trunking/labs/ccna-lab-06-01-vlans-trunking/README.md)، [06-04](../../../ccna/06-vlans-and-trunking/labs/ccna-lab-06-04-default-vlan-migration/README.md)، [07-01](../../../ccna/07-inter-vlan-routing/labs/ccna-lab-07-01-router-on-a-stick/README.md)، [07-02](../../../ccna/07-inter-vlan-routing/labs/ccna-lab-07-02-multilayer-switch-svi/README.md) | [2.1.c](../../../questions/ccna-200-301-v1.1/2.1.c.yaml)، [2.2.c](../../../questions/ccna-200-301-v1.1/2.2.c.yaml)، [2.3](../../../questions/ccna-200-301-v1.1/2.3.yaml) | إعداد VLAN وTrunk وRouter on a stick وSVI من الذاكرة |
| 6 | [2.4](02-network-access.md#topic-2.4)، [2.5.a–2.5.d](02-network-access.md#topic-2.5.a) | [08-01](../../../ccna/08-stp-and-etherchannel/labs/ccna-lab-08-01-rapid-pvst-tuning/README.md)، [08-02](../../../ccna/08-stp-and-etherchannel/labs/ccna-lab-08-02-lacp-etherchannel/README.md)، [08-03](../../../ccna/08-stp-and-etherchannel/labs/ccna-lab-08-03-l2-failure-analysis/README.md) | [2.4](../../../questions/ccna-200-301-v1.1/2.4.yaml)، [2.5.a](../../../questions/ccna-200-301-v1.1/2.5.a.yaml)، [2.5.d](../../../questions/ccna-200-301-v1.1/2.5.d.yaml) | تحديد الـ Root وكل أدوار الـ Ports على مخطط ورقي |
| 7 | [2.6](02-network-access.md#topic-2.6)، [2.7](02-network-access.md#topic-2.7)، [2.8](02-network-access.md#topic-2.8)، [2.9](02-network-access.md#topic-2.9) | [11-01](../../../ccna/11-wireless-networking/labs/ccna-lab-11-01-wlc-wlan-wpa2-wpa3/README.md)، [11-02](../../../ccna/11-wireless-networking/labs/ccna-lab-11-02-campus-wlc-integration/README.md)، [20-01](../../../ccna/20-router-fundamentals/labs/ccna-lab-20-01-initial-router-setup/README.md) | [2.6](../../../questions/ccna-200-301-v1.1/2.6.yaml)، [2.8](../../../questions/ccna-200-301-v1.1/2.8.yaml)، [2.9](../../../questions/ccna-200-301-v1.1/2.9.yaml) | **اختبار المجال 2 كاملاً في المحاكي** |
| 8 | [3.1.a–3.1.g](03-ip-connectivity.md#topic-3.1.a)، [3.2.a–3.2.c](03-ip-connectivity.md#topic-3.2.a)، [3.3.a–3.3.d](03-ip-connectivity.md#topic-3.3.a) | [09-01](../../../ccna/09-static-routing/labs/ccna-lab-09-01-static-floating-routes/README.md)، [09-02](../../../ccna/09-static-routing/labs/ccna-lab-09-02-multisite-summary-routes/README.md)، [09-05](../../../ccna/09-static-routing/labs/ccna-lab-09-05-host-route-steering-and-blackholing/README.md) | [3.1.e](../../../questions/ccna-200-301-v1.1/3.1.e.yaml)، [3.2.a](../../../questions/ccna-200-301-v1.1/3.2.a.yaml)، [3.3.d](../../../questions/ccna-200-301-v1.1/3.3.d.yaml) | قراءة أي سطر في الـ Routing Table، وتطبيق أطول تطابق ثم AD ثم الـ Metric |
| 9 | [3.4.a–3.4.d](03-ip-connectivity.md#topic-3.4.a)، [3.5](03-ip-connectivity.md#topic-3.5) | [10-01](../../../ccna/10-ospf/labs/ccna-lab-10-01-single-area-ospfv2/README.md)، [10-02](../../../ccna/10-ospf/labs/ccna-lab-10-02-ospf-p2p-and-ospfv3/README.md)، [10-04](../../../ccna/10-ospf/labs/ccna-lab-10-04-ospf-router-id-conflicts/README.md)، [18-01](../../../ccna/18-first-hop-redundancy/labs/ccna-lab-18-01-hsrp-active-standby/README.md) | [3.4.a](../../../questions/ccna-200-301-v1.1/3.4.a.yaml)، [3.4.c](../../../questions/ccna-200-301-v1.1/3.4.c.yaml)، [3.5](../../../questions/ccna-200-301-v1.1/3.5.yaml) | **اختبار المجال 3 كاملاً في المحاكي** |
| 10 | [4.1](04-ip-services.md#topic-4.1) إلى [4.9](04-ip-services.md#topic-4.9) | [12-01](../../../ccna/12-ip-services-dhcp-dns-nat-ntp/labs/ccna-lab-12-01-dhcp-dns-nat-ntp/README.md)، [15-01](../../../ccna/15-device-management/labs/ccna-lab-15-01-syslog-snmpv3-backup/README.md)، [19-01](../../../ccna/19-qos-fundamentals/labs/ccna-lab-19-01-classification-marking/README.md)، [15-05](../../../ccna/15-device-management/labs/ccna-lab-15-05-tftp-ftp-transfer-analysis/README.md) | [4.1](../../../questions/ccna-200-301-v1.1/4.1.yaml)، [4.5](../../../questions/ccna-200-301-v1.1/4.5.yaml)، [4.7](../../../questions/ccna-200-301-v1.1/4.7.yaml) | **اختبار المجال 4 كاملاً في المحاكي** |
| 11 | [5.1](05-security-fundamentals.md#topic-5.1) إلى [5.10](05-security-fundamentals.md#topic-5.10)، ثم [6.1](06-automation-and-programmability.md#topic-6.1) إلى [6.7](06-automation-and-programmability.md#topic-6.7) | [13-01](../../../ccna/13-access-control-lists/labs/ccna-lab-13-01-standard-extended-ipv6-acls/README.md)، [14-01](../../../ccna/14-network-security-fundamentals/labs/ccna-lab-14-01-l2-security-device-hardening/README.md)، [14-07](../../../ccna/14-network-security-fundamentals/labs/ccna-lab-14-07-password-policy-aaa-tacacs-radius/README.md)، [17-02](../../../ccna/17-automation-and-programmability/labs/ccna-lab-17-02-json-yaml-data-models/README.md) | [5.6](../../../questions/ccna-200-301-v1.1/5.6.yaml)، [5.7](../../../questions/ccna-200-301-v1.1/5.7.yaml)، [6.5](../../../questions/ccna-200-301-v1.1/6.5.yaml)، [6.7](../../../questions/ccna-200-301-v1.1/6.7.yaml) | **اختبار المجالين 5 و6 في المحاكي** |
| 12 | مراجعة نقاط الامتحان في كل قسم، و[الملحق A2](A2-command-reference.md)، وجداول الحفظ أدناه | [16-01](../../../ccna/16-network-troubleshooting/labs/ccna-lab-16-01-multi-fault-troubleshooting/README.md)، [16-02](../../../ccna/16-network-troubleshooting/labs/ccna-lab-16-02-layered-fault-isolation/README.md)، [10-03](../../../ccna/10-ospf/labs/ccna-lab-10-03-ospf-troubleshooting/README.md)، [13-03](../../../ccna/13-access-control-lists/labs/ccna-lab-13-03-acl-fault-hunt/README.md) | [كل البنك](../../../questions/ccna-200-301-v1.1/_exam.yaml) | **امتحانان تجريبيان كاملان** بفاصل ثلاثة أيام، ثم مراجعة كل خطأ |

**التمهيد والمناهج السابقة:** [التمهيد التاريخي](00-internet-history.md) وأجزاء المناهج السابقة ([L1](L1-legacy-switching.md) و[L2](L2-legacy-routing.md) و[L3](L3-legacy-wan-management.md)) خارج أهداف 200-301 v1.1، فلا تحسبها ضمن ساعات الخطة. اقرأها إثراءً بعد إنهاء المجال المرتبط بها (L1 بعد الأسبوع 7، وL2 بعد الأسبوع 9، وL3 بعد الأسبوع 11) أو بعد الامتحان، وهي مفيدة لمن يعمل على شبكات قديمة أو يستعد لامتحانات أعلى.

**قاعدة المراجعة المتباعدة:** في بداية كل أسبوع من الأسبوع 3 فصاعداً، خصص 30 دقيقة لاختبار قصير في المحاكي على مواضيع الأسبوعين السابقين. النسيان يبدأ بعد أيام، والمراجعة القصيرة المتكررة أقوى من مراجعة طويلة واحدة في النهاية.

---

### A3.5 خطة الـ 6 أسابيع (لمن لديه خبرة عملية أو وقت يومي أطول)

**الإيقاع المقترح:** 15 إلى 20 ساعة أسبوعياً. هذه الخطة تفترض أنك تعرف أساسيات الشبكات (العنونة وVLAN والتوجيه البسيط) من العمل أو من دراسة سابقة. إذا فشلت في اختبار المجال 1 في نهاية الأسبوع الأول بأقل من 70%، فانتقل إلى خطة الـ 12 أسبوعاً.

| الأسبوع | المحتوى | الـ Labs الأساسية | نقطة التحقق |
|---|---|---|---|
| 1 | الفصل 1 كاملاً: [1.1.a](01-network-fundamentals.md#topic-1.1.a) إلى [1.13.d](01-network-fundamentals.md#topic-1.13.d)، مع التركيز على [1.6](01-network-fundamentals.md#topic-1.6) و[1.8](01-network-fundamentals.md#topic-1.8) و[1.9.a](01-network-fundamentals.md#topic-1.9.a) و[1.11.a](01-network-fundamentals.md#topic-1.11.a) | [05-01](../../../ccna/05-subnetting-and-vlsm/labs/ccna-lab-05-01-vlsm-design/README.md)، [04-01](../../../ccna/04-ipv4-and-ipv6-addressing/labs/ccna-lab-04-01-dual-stack-addressing/README.md)، [03-01](../../../ccna/03-ethernet-and-switching/labs/ccna-lab-03-01-mac-learning-port-security/README.md) | اختبار المجال 1 في [المحاكي](../../../exam/index.html) ≥ 80% |
| 2 | الفصل 2 كاملاً: [2.1.a](02-network-access.md#topic-2.1.a) إلى [2.9](02-network-access.md#topic-2.9) | [06-01](../../../ccna/06-vlans-and-trunking/labs/ccna-lab-06-01-vlans-trunking/README.md)، [07-01](../../../ccna/07-inter-vlan-routing/labs/ccna-lab-07-01-router-on-a-stick/README.md)، [08-01](../../../ccna/08-stp-and-etherchannel/labs/ccna-lab-08-01-rapid-pvst-tuning/README.md)، [08-02](../../../ccna/08-stp-and-etherchannel/labs/ccna-lab-08-02-lacp-etherchannel/README.md)، [11-01](../../../ccna/11-wireless-networking/labs/ccna-lab-11-01-wlc-wlan-wpa2-wpa3/README.md) | اختبار المجال 2 ≥ 80% |
| 3 | الفصل 3 كاملاً: [3.1.a](03-ip-connectivity.md#topic-3.1.a) إلى [3.5](03-ip-connectivity.md#topic-3.5) | [09-01](../../../ccna/09-static-routing/labs/ccna-lab-09-01-static-floating-routes/README.md)، [10-01](../../../ccna/10-ospf/labs/ccna-lab-10-01-single-area-ospfv2/README.md)، [10-03](../../../ccna/10-ospf/labs/ccna-lab-10-03-ospf-troubleshooting/README.md)، [18-02](../../../ccna/18-first-hop-redundancy/labs/ccna-lab-18-02-hsrp-load-sharing-tracking/README.md) | اختبار المجال 3 ≥ 80% |
| 4 | الفصل 4 كاملاً، ثم [5.1](05-security-fundamentals.md#topic-5.1) إلى [5.5](05-security-fundamentals.md#topic-5.5) | [12-01](../../../ccna/12-ip-services-dhcp-dns-nat-ntp/labs/ccna-lab-12-01-dhcp-dns-nat-ntp/README.md)، [12-03](../../../ccna/12-ip-services-dhcp-dns-nat-ntp/labs/ccna-lab-12-03-ip-services-troubleshooting/README.md)، [19-02](../../../ccna/19-qos-fundamentals/labs/ccna-lab-19-02-llq-cbwfq-wan-edge/README.md)، [14-05](../../../ccna/14-network-security-fundamentals/labs/ccna-lab-14-05-site-to-site-ipsec-crypto-map/README.md) | اختبار المجال 4 ≥ 80% |
| 5 | [5.6](05-security-fundamentals.md#topic-5.6) إلى [5.10](05-security-fundamentals.md#topic-5.10)، ثم الفصل 6 كاملاً | [13-01](../../../ccna/13-access-control-lists/labs/ccna-lab-13-01-standard-extended-ipv6-acls/README.md)، [14-01](../../../ccna/14-network-security-fundamentals/labs/ccna-lab-14-01-l2-security-device-hardening/README.md)، [17-01](../../../ccna/17-automation-and-programmability/labs/ccna-lab-17-01-restconf-python-ansible/README.md)، [17-02](../../../ccna/17-automation-and-programmability/labs/ccna-lab-17-02-json-yaml-data-models/README.md) | اختبارا المجالين 5 و6 ≥ 80% |
| 6 | مراجعة شاملة: جداول الحفظ، و[الملحق A2](A2-command-reference.md)، وقائمة التقييم الذاتي | [16-01](../../../ccna/16-network-troubleshooting/labs/ccna-lab-16-01-multi-fault-troubleshooting/README.md)، [16-02](../../../ccna/16-network-troubleshooting/labs/ccna-lab-16-02-layered-fault-isolation/README.md)، [07-03](../../../ccna/07-inter-vlan-routing/labs/ccna-lab-07-03-inter-vlan-fault-hunt/README.md) | امتحانان تجريبيان كاملان ≥ 85% مع مراجعة كل خطأ |

**كيف تراجع خطأ في الامتحان التجريبي؟** لا تكتفِ بمعرفة الإجابة الصحيحة. اسأل: لماذا اخترت الخطأ؟ هل هو نقص معلومة (ارجع إلى القسم)، أم سوء قراءة للسؤال (درّب نفسك على الكلمات المفتاحية)، أم خلط بين مفهومين (اكتب جدول مقارنة بخط يدك)؟ سجّل أخطاءك في دفتر واحد وراجعه قبل الامتحان.

---

### A3.6 قائمة الـ 48 ساعة الأخيرة

**قبل 48 ساعة:**

- ☐ امتحان تجريبي كامل أخير في [المحاكي](../../../exam/index.html) في ظروف حقيقية: 120 دقيقة متصلة، دون هاتف أو مراجع.
- ☐ مراجعة دفتر الأخطاء كاملاً، وليس الكتاب كله؛ هذا ليس وقت تعلم موضوع جديد.
- ☐ مراجعة جداول الحفظ في هذا الملحق (القسم A3.8) مرتين: مرة قراءة، ومرة كتابة من الذاكرة ثم مقارنة.
- ☐ كتابة جدول الشبكات الفرعية من /24 إلى /30 من الذاكرة في أقل من دقيقتين.
- ☐ تنفيذ لاب إعداد سريع من الصفر دون مرجع: VLAN وTrunk وOSPF وSSH وACL في 30 دقيقة.
- ☐ التأكد من موعد الامتحان ومكانه أو متطلبات الامتحان عن بعد (الكاميرا، والغرفة، واختبار النظام المسبق الذي تطلبه Pearson VUE).
- ☐ تجهيز وثيقة الهوية الرسمية المطلوبة بالاسم المطابق لحسابك في Cisco وPearson VUE.

**قبل 24 ساعة:**

- ☐ مراجعة خفيفة فقط: نقاط الامتحان («نقاط مهمة للامتحان») في أقسام المجال 3 والمجال 2.
- ☐ مراجعة [مقارنات الأوامر](A2-command-reference.md#a225-بطاقة-مراجعة-أوامر-يكثر-الخلط-بينها) في الملحق A2.
- ☐ توقف عن المذاكرة في المساء، ونم مبكراً؛ النوم يثبّت ما تعلمته أكثر من ساعة مذاكرة إضافية.

**يوم الامتحان:**

- ☐ الوصول قبل الموعد بوقت كافٍ (أو تجهيز الغرفة قبل الامتحان عن بعد بوقت كافٍ).
- ☐ وجبة خفيفة وماء قبل الدخول؛ 120 دقيقة تركيز متصل.
- ☐ في الدقيقة الأولى: قراءة التعليمات، ورؤية عدد الأسئلة، وحساب الإيقاع.
- ☐ في كل سؤال: قراءة السؤال مرتين، والانتباه لـ NOT وChoose two.
- ☐ في المحاكاة: التحقق بـ `show` قبل الانتقال.

---

### A3.7 قائمة التقييم الذاتي (كل الأهداف الرسمية)

ضع علامة ✔ بدل ☐ فقط عندما تستطيع، **دون النظر إلى الكتاب**: (1) شرح الهدف بكلماتك لزميل، و(2) تنفيذ أوامره أو قراءة مخرجاتها إن كان فيه أوامر، و(3) الحصول على 80% أو أكثر في أسئلته في بنك الأسئلة أو المحاكي. الرابط الأول يفتح القسم في الكتاب، والثاني بنك الأسئلة الخاص بالهدف.

#### المجال 1.0 أساسيات الشبكات (20%)

- ☐ **1.1.a** — الراوترات (Routers) · [القسم](01-network-fundamentals.md#topic-1.1.a) · [بنك الأسئلة](../../../questions/ccna-200-301-v1.1/1.1.a.yaml)
- ☐ **1.1.b** — سويتشات الطبقة الثانية والطبقة الثالثة (Layer 2 and Layer 3 switches) · [القسم](01-network-fundamentals.md#topic-1.1.b) · [بنك الأسئلة](../../../questions/ccna-200-301-v1.1/1.1.b.yaml)
- ☐ **1.1.c** — الجدران النارية من الجيل التالي وأنظمة منع التسلل (Next-generation firewalls and IPS) · [القسم](01-network-fundamentals.md#topic-1.1.c) · [بنك الأسئلة](../../../questions/ccna-200-301-v1.1/1.1.c.yaml)
- ☐ **1.1.d** — نقاط الوصول اللاسلكية (Access points) · [القسم](01-network-fundamentals.md#topic-1.1.d) · [بنك الأسئلة](../../../questions/ccna-200-301-v1.1/1.1.d.yaml)
- ☐ **1.1.e** — وحدات التحكم (Controllers) · [القسم](01-network-fundamentals.md#topic-1.1.e) · [بنك الأسئلة](../../../questions/ccna-200-301-v1.1/1.1.e.yaml)
- ☐ **1.1.f** — الأجهزة الطرفية (Endpoints) · [القسم](01-network-fundamentals.md#topic-1.1.f) · [بنك الأسئلة](../../../questions/ccna-200-301-v1.1/1.1.f.yaml)
- ☐ **1.1.g** — الخوادم (Servers) · [القسم](01-network-fundamentals.md#topic-1.1.g) · [بنك الأسئلة](../../../questions/ccna-200-301-v1.1/1.1.g.yaml)
- ☐ **1.1.h** — تغذية الطاقة عبر Ethernet (PoE) · [القسم](01-network-fundamentals.md#topic-1.1.h) · [بنك الأسئلة](../../../questions/ccna-200-301-v1.1/1.1.h.yaml)
- ☐ **1.2.a** — المعمارية ثنائية الطبقات (Two-tier) · [القسم](01-network-fundamentals.md#topic-1.2.a) · [بنك الأسئلة](../../../questions/ccna-200-301-v1.1/1.2.a.yaml)
- ☐ **1.2.b** — المعمارية ثلاثية الطبقات (Three-tier) · [القسم](01-network-fundamentals.md#topic-1.2.b) · [بنك الأسئلة](../../../questions/ccna-200-301-v1.1/1.2.b.yaml)
- ☐ **1.2.c** — معمارية العمود الفقري والأوراق (Spine-leaf) · [القسم](01-network-fundamentals.md#topic-1.2.c) · [بنك الأسئلة](../../../questions/ccna-200-301-v1.1/1.2.c.yaml)
- ☐ **1.2.d** — الشبكات الواسعة (WAN) · [القسم](01-network-fundamentals.md#topic-1.2.d) · [بنك الأسئلة](../../../questions/ccna-200-301-v1.1/1.2.d.yaml)
- ☐ **1.2.e** — شبكات المكاتب الصغيرة والمنزلية (Small office/home office (SOHO)) · [القسم](01-network-fundamentals.md#topic-1.2.e) · [بنك الأسئلة](../../../questions/ccna-200-301-v1.1/1.2.e.yaml)
- ☐ **1.2.f** — البنية المحلية والسحابة (On-premises and cloud) · [القسم](01-network-fundamentals.md#topic-1.2.f) · [بنك الأسئلة](../../../questions/ccna-200-301-v1.1/1.2.f.yaml)
- ☐ **1.3.a** — الألياف أحادية النمط ومتعددة الأنماط والنحاس (Single-mode fiber, multimode fiber, copper) · [القسم](01-network-fundamentals.md#topic-1.3.a) · [بنك الأسئلة](../../../questions/ccna-200-301-v1.1/1.3.a.yaml)
- ☐ **1.3.b** — الاتصالات: Ethernet ذو الوسط المشترك ونقطة إلى نقطة (Connections (Ethernet shared media and point-to-point)) · [القسم](01-network-fundamentals.md#topic-1.3.b) · [بنك الأسئلة](../../../questions/ccna-200-301-v1.1/1.3.b.yaml)
- ☐ **1.4** — تحديد مشكلات الواجهات والكابلات (Identify interface and cable issues (collisions, errors, mismatch duplex, and/or speed)) · [القسم](01-network-fundamentals.md#topic-1.4) · [بنك الأسئلة](../../../questions/ccna-200-301-v1.1/1.4.yaml)
- ☐ **1.5** — المقارنة بين TCP وUDP (Compare TCP to UDP) · [القسم](01-network-fundamentals.md#topic-1.5) · [بنك الأسئلة](../../../questions/ccna-200-301-v1.1/1.5.yaml)
- ☐ **1.6** — إعداد عناوين IPv4 وتقسيم الشبكات والتحقق منها (Configure and verify IPv4 addressing and subnetting) · [القسم](01-network-fundamentals.md#topic-1.6) · [بنك الأسئلة](../../../questions/ccna-200-301-v1.1/1.6.yaml)
- ☐ **1.7** — وصف العناوين الخاصة في IPv4 (Describe private IPv4 addressing) · [القسم](01-network-fundamentals.md#topic-1.7) · [بنك الأسئلة](../../../questions/ccna-200-301-v1.1/1.7.yaml)
- ☐ **1.8** — إعداد عناوين IPv6 والبادئة والتحقق منها (Configure and verify IPv6 addressing and prefix) · [القسم](01-network-fundamentals.md#topic-1.8) · [بنك الأسئلة](../../../questions/ccna-200-301-v1.1/1.8.yaml)
- ☐ **1.9.a** — عناوين البث الأحادي: العالمية والمحلية الفريدة والربط المحلي (Unicast (global, unique local, and link local)) · [القسم](01-network-fundamentals.md#topic-1.9.a) · [بنك الأسئلة](../../../questions/ccna-200-301-v1.1/1.9.a.yaml)
- ☐ **1.9.b** — عناوين البث لأي عضو (Anycast) · [القسم](01-network-fundamentals.md#topic-1.9.b) · [بنك الأسئلة](../../../questions/ccna-200-301-v1.1/1.9.b.yaml)
- ☐ **1.9.c** — عناوين البث المتعدد (Multicast) · [القسم](01-network-fundamentals.md#topic-1.9.c) · [بنك الأسئلة](../../../questions/ccna-200-301-v1.1/1.9.c.yaml)
- ☐ **1.9.d** — صيغة EUI-64 المعدّلة (Modified EUI 64) · [القسم](01-network-fundamentals.md#topic-1.9.d) · [بنك الأسئلة](../../../questions/ccna-200-301-v1.1/1.9.d.yaml)
- ☐ **1.10** — التحقق من إعدادات IP على أنظمة تشغيل العملاء (Verify IP parameters for Client OS (Windows, Mac OS, Linux)) · [القسم](01-network-fundamentals.md#topic-1.10) · [بنك الأسئلة](../../../questions/ccna-200-301-v1.1/1.10.yaml)
- ☐ **1.11.a** — قنوات Wi-Fi غير المتداخلة (Nonoverlapping Wi-Fi channels) · [القسم](01-network-fundamentals.md#topic-1.11.a) · [بنك الأسئلة](../../../questions/ccna-200-301-v1.1/1.11.a.yaml)
- ☐ **1.11.b** — معرّف مجموعة الخدمة (SSID) · [القسم](01-network-fundamentals.md#topic-1.11.b) · [بنك الأسئلة](../../../questions/ccna-200-301-v1.1/1.11.b.yaml)
- ☐ **1.11.c** — الترددات الراديوية (RF) · [القسم](01-network-fundamentals.md#topic-1.11.c) · [بنك الأسئلة](../../../questions/ccna-200-301-v1.1/1.11.c.yaml)
- ☐ **1.11.d** — التشفير في الشبكات اللاسلكية (Encryption) · [القسم](01-network-fundamentals.md#topic-1.11.d) · [بنك الأسئلة](../../../questions/ccna-200-301-v1.1/1.11.d.yaml)
- ☐ **1.12** — أساسيات الافتراضية: افتراضية الخوادم والحاويات وVRF (Explain virtualization fundamentals (server virtualization, containers, and VRFs)) · [القسم](01-network-fundamentals.md#topic-1.12) · [بنك الأسئلة](../../../questions/ccna-200-301-v1.1/1.12.yaml)
- ☐ **1.13.a** — تعلّم عناوين MAC وتقادمها (MAC learning and aging) · [القسم](01-network-fundamentals.md#topic-1.13.a) · [بنك الأسئلة](../../../questions/ccna-200-301-v1.1/1.13.a.yaml)
- ☐ **1.13.b** — تبديل الإطارات (Frame switching) · [القسم](01-network-fundamentals.md#topic-1.13.b) · [بنك الأسئلة](../../../questions/ccna-200-301-v1.1/1.13.b.yaml)
- ☐ **1.13.c** — غمر الإطارات (Frame flooding) · [القسم](01-network-fundamentals.md#topic-1.13.c) · [بنك الأسئلة](../../../questions/ccna-200-301-v1.1/1.13.c.yaml)
- ☐ **1.13.d** — جدول عناوين MAC (MAC address table) · [القسم](01-network-fundamentals.md#topic-1.13.d) · [بنك الأسئلة](../../../questions/ccna-200-301-v1.1/1.13.d.yaml)

#### المجال 2.0 الوصول إلى الشبكة (20%)

- ☐ **2.1.a** — منافذ الوصول للبيانات والصوت (Access ports (data and voice)) · [القسم](02-network-access.md#topic-2.1.a) · [بنك الأسئلة](../../../questions/ccna-200-301-v1.1/2.1.a.yaml)
- ☐ **2.1.b** — الشبكة الافتراضية VLAN 1 (Default VLAN) · [القسم](02-network-access.md#topic-2.1.b) · [بنك الأسئلة](../../../questions/ccna-200-301-v1.1/2.1.b.yaml)
- ☐ **2.1.c** — الاتصال بين شبكات VLAN (InterVLAN connectivity) · [القسم](02-network-access.md#topic-2.1.c) · [بنك الأسئلة](../../../questions/ccna-200-301-v1.1/2.1.c.yaml)
- ☐ **2.2.a** — منافذ الـ Trunk (Trunk ports) · [القسم](02-network-access.md#topic-2.2.a) · [بنك الأسئلة](../../../questions/ccna-200-301-v1.1/2.2.a.yaml)
- ☐ **2.2.b** — معيار الوسم 802.1Q (802.1Q) · [القسم](02-network-access.md#topic-2.2.b) · [بنك الأسئلة](../../../questions/ccna-200-301-v1.1/2.2.b.yaml)
- ☐ **2.2.c** — الشبكة الأصلية على الـ Trunk (Native VLAN) · [القسم](02-network-access.md#topic-2.2.c) · [بنك الأسئلة](../../../questions/ccna-200-301-v1.1/2.2.c.yaml)
- ☐ **2.3** — إعداد بروتوكولات الاكتشاف في الطبقة الثانية والتحقق منها (Configure and verify Layer 2 discovery protocols (Cisco Discovery Protocol and LLDP)) · [القسم](02-network-access.md#topic-2.3) · [بنك الأسئلة](../../../questions/ccna-200-301-v1.1/2.3.yaml)
- ☐ **2.4** — إعداد EtherChannel في الطبقتين الثانية والثالثة بـ LACP والتحقق منه (Configure and verify (Layer 2/Layer 3) EtherChannel (LACP)) · [القسم](02-network-access.md#topic-2.4) · [بنك الأسئلة](../../../questions/ccna-200-301-v1.1/2.4.yaml)
- ☐ **2.5.a** — جسر الجذر والمنفذ الجذري وأسماء المنافذ الأخرى (Root port, root bridge (primary/secondary), and other port names) · [القسم](02-network-access.md#topic-2.5.a) · [بنك الأسئلة](../../../questions/ccna-200-301-v1.1/2.5.a.yaml)
- ☐ **2.5.b** — حالات المنافذ وأدوارها (Port states and roles) · [القسم](02-network-access.md#topic-2.5.b) · [بنك الأسئلة](../../../questions/ccna-200-301-v1.1/2.5.b.yaml)
- ☐ **2.5.c** — ميزة PortFast (PortFast) · [القسم](02-network-access.md#topic-2.5.c) · [بنك الأسئلة](../../../questions/ccna-200-301-v1.1/2.5.c.yaml)
- ☐ **2.5.d** — ميزات حماية STP: Root guard وLoop guard وBPDU filter وBPDU guard (Root guard, loop guard, BPDU filter, and BPDU guard) · [القسم](02-network-access.md#topic-2.5.d) · [بنك الأسئلة](../../../questions/ccna-200-301-v1.1/2.5.d.yaml)
- ☐ **2.6** — معماريات Cisco اللاسلكية وأوضاع نقاط الوصول (Describe Cisco Wireless Architectures and AP modes) · [القسم](02-network-access.md#topic-2.6) · [بنك الأسئلة](../../../questions/ccna-200-301-v1.1/2.6.yaml)
- ☐ **2.7** — التوصيلات الفيزيائية لمكونات الشبكة اللاسلكية (Describe physical infrastructure connections of WLAN components (AP, WLC, access/trunk ports, and LAG)) · [القسم](02-network-access.md#topic-2.7) · [بنك الأسئلة](../../../questions/ccna-200-301-v1.1/2.7.yaml)
- ☐ **2.8** — طرق الوصول لإدارة أجهزة الشبكة (Describe network device management access (Telnet, SSH, HTTP, HTTPS, console, TACACS+/RADIUS, and cloud managed)) · [القسم](02-network-access.md#topic-2.8) · [بنك الأسئلة](../../../questions/ccna-200-301-v1.1/2.8.yaml)
- ☐ **2.9** — قراءة إعدادات الشبكة اللاسلكية في واجهة المتحكم الرسومية (Interpret the wireless LAN GUI configuration for client connectivity, such as WLAN creation, security settings, QoS profiles, and advanced settings) · [القسم](02-network-access.md#topic-2.9) · [بنك الأسئلة](../../../questions/ccna-200-301-v1.1/2.9.yaml)

#### المجال 3.0 الاتصال عبر IP (25%)

- ☐ **3.1.a** — رمز بروتوكول التوجيه في جدول التوجيه (Routing protocol code) · [القسم](03-ip-connectivity.md#topic-3.1.a) · [بنك الأسئلة](../../../questions/ccna-200-301-v1.1/3.1.a.yaml)
- ☐ **3.1.b** — البادئة في جدول التوجيه (Prefix) · [القسم](03-ip-connectivity.md#topic-3.1.b) · [بنك الأسئلة](../../../questions/ccna-200-301-v1.1/3.1.b.yaml)
- ☐ **3.1.c** — قناع الشبكة في جدول التوجيه (Network mask) · [القسم](03-ip-connectivity.md#topic-3.1.c) · [بنك الأسئلة](../../../questions/ccna-200-301-v1.1/3.1.c.yaml)
- ☐ **3.1.d** — العنوان التالي في جدول التوجيه (Next hop) · [القسم](03-ip-connectivity.md#topic-3.1.d) · [بنك الأسئلة](../../../questions/ccna-200-301-v1.1/3.1.d.yaml)
- ☐ **3.1.e** — المسافة الإدارية في جدول التوجيه (Administrative distance) · [القسم](03-ip-connectivity.md#topic-3.1.e) · [بنك الأسئلة](../../../questions/ccna-200-301-v1.1/3.1.e.yaml)
- ☐ **3.1.f** — المقياس في جدول التوجيه (Metric) · [القسم](03-ip-connectivity.md#topic-3.1.f) · [بنك الأسئلة](../../../questions/ccna-200-301-v1.1/3.1.f.yaml)
- ☐ **3.1.g** — بوابة الملاذ الأخير (Gateway of last resort) · [القسم](03-ip-connectivity.md#topic-3.1.g) · [بنك الأسئلة](../../../questions/ccna-200-301-v1.1/3.1.g.yaml)
- ☐ **3.2.a** — أطول تطابق للبادئة (Longest prefix match) · [القسم](03-ip-connectivity.md#topic-3.2.a) · [بنك الأسئلة](../../../questions/ccna-200-301-v1.1/3.2.a.yaml)
- ☐ **3.2.b** — المسافة الإدارية في قرار التمرير (Administrative distance) · [القسم](03-ip-connectivity.md#topic-3.2.b) · [بنك الأسئلة](../../../questions/ccna-200-301-v1.1/3.2.b.yaml)
- ☐ **3.2.c** — مقياس بروتوكول التوجيه في قرار التمرير (Routing protocol metric) · [القسم](03-ip-connectivity.md#topic-3.2.c) · [بنك الأسئلة](../../../questions/ccna-200-301-v1.1/3.2.c.yaml)
- ☐ **3.3.a** — المسار الافتراضي الثابت في IPv4 وIPv6 (Default route) · [القسم](03-ip-connectivity.md#topic-3.3.a) · [بنك الأسئلة](../../../questions/ccna-200-301-v1.1/3.3.a.yaml)
- ☐ **3.3.b** — مسار الشبكة الثابت في IPv4 وIPv6 (Network route) · [القسم](03-ip-connectivity.md#topic-3.3.b) · [بنك الأسئلة](../../../questions/ccna-200-301-v1.1/3.3.b.yaml)
- ☐ **3.3.c** — مسار المضيف الثابت في IPv4 وIPv6 (Host route) · [القسم](03-ip-connectivity.md#topic-3.3.c) · [بنك الأسئلة](../../../questions/ccna-200-301-v1.1/3.3.c.yaml)
- ☐ **3.3.d** — المسار الثابت العائم (Floating static) · [القسم](03-ip-connectivity.md#topic-3.3.d) · [بنك الأسئلة](../../../questions/ccna-200-301-v1.1/3.3.d.yaml)
- ☐ **3.4.a** — علاقات الجوار في OSPFv2 (Neighbor adjacencies) · [القسم](03-ip-connectivity.md#topic-3.4.a) · [بنك الأسئلة](../../../questions/ccna-200-301-v1.1/3.4.a.yaml)
- ☐ **3.4.b** — نوع الشبكة نقطة إلى نقطة في OSPF (Point-to-point) · [القسم](03-ip-connectivity.md#topic-3.4.b) · [بنك الأسئلة](../../../questions/ccna-200-301-v1.1/3.4.b.yaml)
- ☐ **3.4.c** — شبكة البث وانتخاب DR/BDR في OSPF (Broadcast (DR/BDR selection)) · [القسم](03-ip-connectivity.md#topic-3.4.c) · [بنك الأسئلة](../../../questions/ccna-200-301-v1.1/3.4.c.yaml)
- ☐ **3.4.d** — معرّف الراوتر في OSPF (Router ID) · [القسم](03-ip-connectivity.md#topic-3.4.d) · [بنك الأسئلة](../../../questions/ccna-200-301-v1.1/3.4.d.yaml)
- ☐ **3.5** — الغرض من بروتوكولات التكرار في البوابة الأولى ووظائفها ومفاهيمها (Describe the purpose, functions, and concepts of first hop redundancy protocols) · [القسم](03-ip-connectivity.md#topic-3.5) · [بنك الأسئلة](../../../questions/ccna-200-301-v1.1/3.5.yaml)

#### المجال 4.0 خدمات IP (10%)

- ☐ **4.1** — إعداد ترجمة عناوين المصدر الداخلية الثابتة وبالمجمّعات والتحقق منها (Configure and verify inside source NAT using static and pools) · [القسم](04-ip-services.md#topic-4.1) · [بنك الأسئلة](../../../questions/ccna-200-301-v1.1/4.1.yaml)
- ☐ **4.2** — إعداد NTP بوضعي العميل والخادم والتحقق منه (Configure and verify NTP operating in a client and server mode) · [القسم](04-ip-services.md#topic-4.2) · [بنك الأسئلة](../../../questions/ccna-200-301-v1.1/4.2.yaml)
- ☐ **4.3** — دور DHCP وDNS في الشبكة (Explain the role of DHCP and DNS within the network) · [القسم](04-ip-services.md#topic-4.3) · [بنك الأسئلة](../../../questions/ccna-200-301-v1.1/4.3.yaml)
- ☐ **4.4** — وظيفة SNMP في تشغيل الشبكة (Explain the function of SNMP in network operations) · [القسم](04-ip-services.md#topic-4.4) · [بنك الأسئلة](../../../questions/ccna-200-301-v1.1/4.4.yaml)
- ☐ **4.5** — ميزات Syslog: المنشآت ومستويات الخطورة (Describe the use of syslog features, including facilities and severity levels) · [القسم](04-ip-services.md#topic-4.5) · [بنك الأسئلة](../../../questions/ccna-200-301-v1.1/4.5.yaml)
- ☐ **4.6** — إعداد عميل DHCP ووكيل الترحيل والتحقق منهما (Configure and verify DHCP client and relay) · [القسم](04-ip-services.md#topic-4.6) · [بنك الأسئلة](../../../questions/ccna-200-301-v1.1/4.6.yaml)
- ☐ **4.7** — سلوك التمرير لكل قفزة في جودة الخدمة (Explain the forwarding per-hop behavior (PHB) for QoS such as classification, marking, queuing, congestion, policing, and shaping) · [القسم](04-ip-services.md#topic-4.7) · [بنك الأسئلة](../../../questions/ccna-200-301-v1.1/4.7.yaml)
- ☐ **4.8** — إعداد أجهزة الشبكة للوصول عن بعد بـ SSH (Configure network devices for remote access using SSH) · [القسم](04-ip-services.md#topic-4.8) · [بنك الأسئلة](../../../questions/ccna-200-301-v1.1/4.8.yaml)
- ☐ **4.9** — قدرات TFTP وFTP ووظائفهما في الشبكة (Describe the capabilities and functions of TFTP/FTP in the network) · [القسم](04-ip-services.md#topic-4.9) · [بنك الأسئلة](../../../questions/ccna-200-301-v1.1/4.9.yaml)

#### المجال 5.0 أساسيات الأمان (15%)

- ☐ **5.1** — مفاهيم الأمان الأساسية: التهديدات والثغرات والاستغلال وأساليب الحد من المخاطر (Define key security concepts (threats, vulnerabilities, exploits, and mitigation techniques)) · [القسم](05-security-fundamentals.md#topic-5.1) · [بنك الأسئلة](../../../questions/ccna-200-301-v1.1/5.1.yaml)
- ☐ **5.2** — عناصر برنامج الأمان: التوعية والتدريب والتحكم في الوصول المادي (Describe security program elements (user awareness, training, and physical access control)) · [القسم](05-security-fundamentals.md#topic-5.2) · [بنك الأسئلة](../../../questions/ccna-200-301-v1.1/5.2.yaml)
- ☐ **5.3** — إعداد التحكم في الوصول إلى الأجهزة بكلمات المرور المحلية والتحقق منه (Configure and verify device access control using local passwords) · [القسم](05-security-fundamentals.md#topic-5.3) · [بنك الأسئلة](../../../questions/ccna-200-301-v1.1/5.3.yaml)
- ☐ **5.4** — عناصر سياسة كلمات المرور: الإدارة والتعقيد وبدائل كلمات المرور (Describe security password policy elements, such as management, complexity, and password alternatives (multifactor authentication, certificates, and biometrics)) · [القسم](05-security-fundamentals.md#topic-5.4) · [بنك الأسئلة](../../../questions/ccna-200-301-v1.1/5.4.yaml)
- ☐ **5.5** — شبكات IPsec الافتراضية الخاصة للوصول عن بعد وبين المواقع (Describe IPsec remote access and site-to-site VPNs) · [القسم](05-security-fundamentals.md#topic-5.5) · [بنك الأسئلة](../../../questions/ccna-200-301-v1.1/5.5.yaml)
- ☐ **5.6** — إعداد قوائم التحكم بالوصول والتحقق منها (Configure and verify access control lists) · [القسم](05-security-fundamentals.md#topic-5.6) · [بنك الأسئلة](../../../questions/ccna-200-301-v1.1/5.6.yaml)
- ☐ **5.7** — إعداد ميزات أمان الطبقة الثانية والتحقق منها: DHCP Snooping وDAI وPort Security (Configure and verify Layer 2 security features (DHCP snooping, dynamic ARP inspection, and port security)) · [القسم](05-security-fundamentals.md#topic-5.7) · [بنك الأسئلة](../../../questions/ccna-200-301-v1.1/5.7.yaml)
- ☐ **5.8** — مقارنة مفاهيم المصادقة والتفويض والمحاسبة (Compare authentication, authorization, and accounting concepts) · [القسم](05-security-fundamentals.md#topic-5.8) · [بنك الأسئلة](../../../questions/ccna-200-301-v1.1/5.8.yaml)
- ☐ **5.9** — بروتوكولات أمان الشبكات اللاسلكية: WPA وWPA2 وWPA3 (Describe wireless security protocols (WPA, WPA2, and WPA3)) · [القسم](05-security-fundamentals.md#topic-5.9) · [بنك الأسئلة](../../../questions/ccna-200-301-v1.1/5.9.yaml)
- ☐ **5.10** — إعداد شبكة WLAN بأمان WPA2 PSK من الواجهة الرسومية والتحقق منها (Configure and verify WLAN within the GUI using WPA2 PSK) · [القسم](05-security-fundamentals.md#topic-5.10) · [بنك الأسئلة](../../../questions/ccna-200-301-v1.1/5.10.yaml)

#### المجال 6.0 الأتمتة والبرمجة (10%)

- ☐ **6.1** — أثر الأتمتة على إدارة الشبكات (Explain how automation impacts network management) · [القسم](06-automation-and-programmability.md#topic-6.1) · [بنك الأسئلة](../../../questions/ccna-200-301-v1.1/6.1.yaml)
- ☐ **6.2** — مقارنة الشبكات التقليدية بالشبكات المعتمدة على المتحكم (Compare traditional networks with controller-based networking) · [القسم](06-automation-and-programmability.md#topic-6.2) · [بنك الأسئلة](../../../questions/ccna-200-301-v1.1/6.2.yaml)
- ☐ **6.3.a** — فصل مستوى التحكم عن مستوى البيانات (Separation of control plane and data plane) · [القسم](06-automation-and-programmability.md#topic-6.3.a) · [بنك الأسئلة](../../../questions/ccna-200-301-v1.1/6.3.a.yaml)
- ☐ **6.3.b** — الواجهات البرمجية الشمالية والجنوبية (Northbound and Southbound APIs) · [القسم](06-automation-and-programmability.md#topic-6.3.b) · [بنك الأسئلة](../../../questions/ccna-200-301-v1.1/6.3.b.yaml)
- ☐ **6.4** — الذكاء الاصطناعي التوليدي والتنبؤي وتعلم الآلة في تشغيل الشبكات (Explain AI (generative and predictive) and machine learning in network operations) · [القسم](06-automation-and-programmability.md#topic-6.4) · [بنك الأسئلة](../../../questions/ccna-200-301-v1.1/6.4.yaml)
- ☐ **6.5** — خصائص واجهات REST: أنواع المصادقة وعمليات CRUD وأفعال HTTP وترميز البيانات (Describe characteristics of REST-based APIs (authentication types, CRUD, HTTP verbs, and data encoding)) · [القسم](06-automation-and-programmability.md#topic-6.5) · [بنك الأسئلة](../../../questions/ccna-200-301-v1.1/6.5.yaml)
- ☐ **6.6** — قدرات آليات إدارة الإعدادات مثل Ansible وTerraform (Recognize the capabilities of configuration management mechanisms such as Ansible and Terraform) · [القسم](06-automation-and-programmability.md#topic-6.6) · [بنك الأسئلة](../../../questions/ccna-200-301-v1.1/6.6.yaml)
- ☐ **6.7** — التعرف على مكونات البيانات المرمزة بصيغة JSON (Recognize components of JSON-encoded data) · [القسم](06-automation-and-programmability.md#topic-6.7) · [بنك الأسئلة](../../../questions/ccna-200-301-v1.1/6.7.yaml)

المجموع: **97** هدفاً رسمياً. إذا بقي أي هدف دون علامة قبل أسبوع من الامتحان، فهو أولويتك الأولى.

---

### A3.8 جداول الحفظ

هذه الأرقام تظهر في الامتحان مباشرة أو تحتاجها لحل سؤال. كل قيمة هنا مراجعة مقابل المعايير ووثائق Cisco؛ القيم الافتراضية هي قيم Cisco IOS/IOS XE الشائعة وقد تختلف قليلاً بين المنصات.

#### المسافة الإدارية (Administrative Distance)

انظر [3.1.e](03-ip-connectivity.md#topic-3.1.e) و[3.2.b](03-ip-connectivity.md#topic-3.2.b).

| مصدر المسار | AD |
|---|---|
| متصل مباشرة (Connected) | 0 |
| Static Route | 1 |
| ملخص EIGRP (EIGRP summary) | 5 |
| eBGP (External BGP) | 20 |
| EIGRP (المسارات الداخلية) | 90 |
| IGRP (قديم) | 100 |
| OSPF | 110 |
| IS-IS | 115 |
| RIP | 120 |
| EIGRP (المسارات الخارجية) | 170 |
| iBGP (Internal BGP) | 200 |
| Default Route من DHCP (على أجهزة Cisco) | 254 |
| غير معروف / غير موثوق (لا يُثبّت في الجدول) | 255 |

**تذكّر الترتيب:** القرار يبدأ بأطول تطابق للـ Prefix، ثم الأقل AD بين المصادر المختلفة للـ Prefix نفسه، ثم الأقل Metric داخل البروتوكول الواحد.

#### أرقام المنافذ والبروتوكولات

انظر [1.5](01-network-fundamentals.md#topic-1.5).

| الخدمة | البروتوكول والـ Port |
|---|---|
| FTP (بيانات / تحكم) | TCP 20 / TCP 21 |
| SSH وSCP وSFTP | TCP 22 |
| Telnet | TCP 23 |
| SMTP | TCP 25 |
| TACACS+ | TCP 49 |
| DNS | UDP 53 (والاستعلامات الكبيرة ونقل المناطق (Zone Transfer) على TCP 53) |
| DHCP (Server / Client) | UDP 67 / UDP 68 |
| TFTP | UDP 69 |
| HTTP | TCP 80 |
| POP3 | TCP 110 |
| NTP | UDP 123 |
| IMAP | TCP 143 |
| SNMP (استعلام / Traps وInforms) | UDP 161 / UDP 162 |
| BGP | TCP 179 |
| LDAP | TCP 389 |
| HTTPS | TCP 443 |
| IKE (ISAKMP) / IPsec NAT-T | UDP 500 / UDP 4500 |
| Syslog | UDP 514 |
| RIP / RIPng (من المناهج السابقة) | UDP 520 / UDP 521 |
| DHCPv6 (Client / Server) | UDP 546 / UDP 547 |
| NETCONF فوق SSH | TCP 830 |
| RADIUS (مصادقة / محاسبة) | UDP 1812 / UDP 1813 (والقديمة 1645 / 1646) |
| HSRP | UDP 1985 |
| RDP | TCP 3389 |
| CAPWAP (تحكم / بيانات) | UDP 5246 / UDP 5247 |
| الـ Ports المعروفة / المسجلة / المؤقتة | 0–1023 / 1024–49151 / 49152–65535 |

| بروتوكول فوق IP مباشرة | رقم البروتوكول |
|---|---|
| ICMP | 1 |
| TCP | 6 |
| UDP | 17 |
| GRE | 47 |
| ESP | 50 |
| AH | 51 |
| ICMPv6 | 58 |
| EIGRP (من المناهج السابقة) | 88 |
| OSPF | 89 |
| VRRP | 112 |

#### مستويات خطورة Syslog

انظر [4.5](04-ip-services.md#topic-4.5).

| المستوى | الاسم | الكلمة في IOS | مثال |
|---|---|---|---|
| 0 | Emergency | `emergencies` | النظام غير قابل للاستخدام |
| 1 | Alert | `alerts` | يتطلب إجراء فورياً |
| 2 | Critical | `critical` | حالة حرجة |
| 3 | Error | `errors` | خطأ |
| 4 | Warning | `warnings` | تحذير |
| 5 | Notice | `notifications` | حدث طبيعي لكنه مهم، مثل تغير حالة الـ Interface |
| 6 | Informational | `informational` | معلومات |
| 7 | Debug | `debugging` | مخرجات debug |

**جملة للحفظ (بالترتيب من 0 إلى 7):** «**E**very **A**wesome **C**isco **E**ngineer **W**ill **N**eed **I**ce-cream **D**aily». تحديد مستوى يشمل كل المستويات الأخطر منه (الأقل رقماً).

#### قيم DSCP الشائعة

انظر [4.7](04-ip-services.md#topic-4.7).

| الاسم | DSCP (عشري) | ثنائي | الاستخدام النموذجي |
|---|---|---|---|
| DF / BE / CS0 | 0 | 000000 | الحركة العادية |
| CS1 | 8 | 001000 | حركة أقل من العادي (Scavenger) |
| AF11 / AF12 / AF13 | 10 / 12 / 14 | 001010 / 001100 / 001110 | بيانات كبيرة |
| CS2 | 16 | 010000 | الإدارة (OAM) |
| AF21 / AF22 / AF23 | 18 / 20 / 22 | 010010 / 010100 / 010110 | بيانات تفاعلية |
| CS3 | 24 | 011000 | إشارات الصوت (Signaling) |
| AF31 / AF32 / AF33 | 26 / 28 / 30 | 011010 / 011100 / 011110 | بيانات حساسة |
| CS4 | 32 | 100000 | فيديو تفاعلي في الوقت الحقيقي |
| AF41 / AF42 / AF43 | 34 / 36 / 38 | 100010 / 100100 / 100110 | مؤتمرات الفيديو |
| CS5 | 40 | 101000 | إشارات (حسب التصميم) |
| EF | 46 | 101110 | الصوت |
| CS6 | 48 | 110000 | بروتوكولات التحكم في الشبكة (التوجيه) |
| CS7 | 56 | 111000 | محجوز |

**قواعد سريعة:** DSCP حقل من 6 بتات (0–63). AFxy = 8x + 2y، وكلما ارتفع y زاد احتمال الإسقاط داخل الفئة نفسها. CSn = 8n. وCoS في الـ Tag الخاص بـ 802.1Q من 3 بتات (0–7): الصوت 5، وإشارات الصوت 3.

#### STP وRSTP: التكاليف والمؤقتات والقيم

انظر [2.5.a](02-network-access.md#topic-2.5.a) و[2.5.b](02-network-access.md#topic-2.5.b).

| السرعة | الـ Short Cost (المعيار الأصلي 802.1D، 16 بت) | الـ Long Cost (32 بت) |
|---|---|---|
| 10 Mbps | 100 | 2,000,000 |
| 100 Mbps | 19 | 200,000 |
| 1 Gbps | 4 | 20,000 |
| 10 Gbps | 2 | 2,000 |
| 100 Gbps | — | 200 |

| البند | القيمة |
|---|---|
| Hello time | 2 ثانية |
| Max age | 20 ثانية |
| Forward delay | 15 ثانية (لكل من Listening وLearning) |
| زمن التقارب النموذجي في STP التقليدي | 30 إلى 50 ثانية |
| أولوية الـ Bridge الافتراضية | 32768 (وتظهر 32768 + رقم VLAN بسبب Extended System ID) |
| خطوة الأولوية | مضاعفات 4096 (من 0 إلى 61440) |
| أولوية الـ Port الافتراضية | 128 (مضاعفات 16) |
| `root primary` / `root secondary` | 24576 (أو أقل من الـ Root الحالي) / 28672 |
| حالات STP (802.1D) | Disabled وBlocking وListening وLearning وForwarding |
| حالات RSTP (802.1w) | Discarding وLearning وForwarding |
| أدوار RSTP | Root وDesignated وAlternate وBackup وDisabled |

**ترتيب انتخاب الـ Root Port:** أقل Cost إلى الـ Root، ثم أقل Bridge ID للـ Neighbor المرسل، ثم أقل أولوية للـ Port لدى الـ Neighbor، ثم أقل رقم Port لدى الـ Neighbor.

#### أنواع عناوين IPv6

انظر [1.9.a](01-network-fundamentals.md#topic-1.9.a) و[1.9.b](01-network-fundamentals.md#topic-1.9.b) و[1.9.c](01-network-fundamentals.md#topic-1.9.c).

| النوع | الـ Prefix / العنوان | ملاحظة |
|---|---|---|
| غير محدد (Unspecified) | `::/128` | مصدر قبل الحصول على عنوان |
| الاسترجاع (Loopback) | `::1/128` | يقابل 127.0.0.1 |
| أحادي عالمي (Global unicast) | `2000::/3` | يبدأ بـ 2 أو 3 |
| التوثيق (Documentation) | `2001:db8::/32` | للأمثلة فقط، لا يوجّه |
| محلي فريد (ULA) | `fc00::/7` (عملياً `fd00::/8`) | يقابل العناوين الخاصة |
| ربط محلي (Link-local) | `fe80::/10` | لكل IPv6 Interface، لا يعبر الـ Router |
| متعدد (Multicast) | `ff00::/8` | لا يوجد Broadcast في IPv6 |
| كل الأجهزة على الـ Link | `ff02::1` | |
| كل الـ Routers على الـ Link | `ff02::2` | |
| كل الـ OSPFv3 Routers / الـ DR والـ BDR | `ff02::5` / `ff02::6` | |
| كل الـ Routers العاملة بـ RIPng / EIGRP | `ff02::9` / `ff02::a` | |
| الـ Servers والـ Relay Agents في DHCPv6 | `ff02::1:2` | |
| Solicited-node | `ff02::1:ff00:0/104` + آخر 24 بتاً من العنوان | تستخدمه NS وDAD |
| IPv4-mapped | `::ffff:0:0/96` | |
| Anycast | من مدى Unicast نفسه | يُعرّف بالإعداد لا بالشكل |

#### العناوين الخاصة والخاصة الاستخدام في IPv4

انظر [1.7](01-network-fundamentals.md#topic-1.7).

| المدى | الاستخدام |
|---|---|
| `10.0.0.0/8` | خاص (RFC 1918) |
| `172.16.0.0/12` (172.16.0.0 – 172.31.255.255) | خاص (RFC 1918) |
| `192.168.0.0/16` | خاص (RFC 1918) |
| `100.64.0.0/10` | المساحة المشتركة لـ CGNAT (RFC 6598) |
| `127.0.0.0/8` | الاسترجاع (Loopback) |
| `169.254.0.0/16` | الربط المحلي (APIPA) |
| `192.0.2.0/24` و`198.51.100.0/24` و`203.0.113.0/24` | التوثيق (RFC 5737) |
| `224.0.0.0/4` | متعدد (Multicast)؛ ومنه 224.0.0.5 و224.0.0.6 لـ OSPF |
| `255.255.255.255` | Broadcast محدود |

#### جدول الشبكات الفرعية

انظر [1.6](01-network-fundamentals.md#topic-1.6).

| الـ Prefix | الـ Mask | حجم الكتلة | العناوين | الـ Hosts الصالحة | Wildcard |
|---|---|---|---|---|---|
| /24 | 255.255.255.0 | 256 | 256 | 254 | 0.0.0.255 |
| /25 | 255.255.255.128 | 128 | 128 | 126 | 0.0.0.127 |
| /26 | 255.255.255.192 | 64 | 64 | 62 | 0.0.0.63 |
| /27 | 255.255.255.224 | 32 | 32 | 30 | 0.0.0.31 |
| /28 | 255.255.255.240 | 16 | 16 | 14 | 0.0.0.15 |
| /29 | 255.255.255.248 | 8 | 8 | 6 | 0.0.0.7 |
| /30 | 255.255.255.252 | 4 | 4 | 2 | 0.0.0.3 |
| /31 | 255.255.255.254 | 2 | 2 | 2 (لـ Links نقطة إلى نقطة فقط حسب RFC 3021) | 0.0.0.1 |
| /32 | 255.255.255.255 | 1 | 1 | Host واحد (Host route أو Loopback) | 0.0.0.0 |

**القاعدة:** الـ Hosts = 2^(بتات الـ Host) − 2. وحجم الكتلة = 256 − قيمة الـ Mask في الخانة المهمة. والنمط نفسه يتكرر في الخانة الثالثة: /16 إلى /23.

#### معايير الشبكات اللاسلكية

انظر [1.11.a](01-network-fundamentals.md#topic-1.11.a) و[1.11.c](01-network-fundamentals.md#topic-1.11.c).

| المعيار | الاسم التجاري | النطاق | أقصى معدل نظري تقريباً |
|---|---|---|---|
| 802.11 (الأصلي) | — | 2.4 GHz | 2 Mbps |
| 802.11b | — | 2.4 GHz | 11 Mbps |
| 802.11a | — | 5 GHz | 54 Mbps |
| 802.11g | — | 2.4 GHz | 54 Mbps |
| 802.11n | Wi-Fi 4 | 2.4 و5 GHz | 600 Mbps |
| 802.11ac | Wi-Fi 5 | 5 GHz | نحو 6.9 Gbps |
| 802.11ax | Wi-Fi 6 / Wi-Fi 6E | 2.4 و5 GHz، و6 GHz في 6E | نحو 9.6 Gbps |
| 802.11be | Wi-Fi 7 | 2.4 و5 و6 GHz | نحو 46 Gbps |

| البند | القيمة |
|---|---|
| القنوات غير المتداخلة في 2.4 GHz | 1 و6 و11 (بعرض 20 MHz) |
| المسافة بين مراكز قنوات 2.4 GHz | 5 MHz |
| أمان WPA | TKIP (مبني على RC4) — قديم |
| أمان WPA2 | AES-CCMP، ووضع Personal بـ PSK، ووضع Enterprise بـ 802.1X |
| أمان WPA3 | SAE في Personal، وPMF إلزامي، وGCMP-256 في وضع Enterprise 192-bit |
| طول عبارة مرور WPA2-PSK | 8 إلى 63 حرفاً |
| ملفات QoS في WLC | Platinum للصوت، وGold للفيديو، وSilver للعادي، وBronze للخلفية |
| CAPWAP | UDP 5246 للتحكم (مشفر بـ DTLS)، وUDP 5247 للبيانات |

#### OSPF وFHRP في لمحة

انظر [3.4.a](03-ip-connectivity.md#topic-3.4.a) و[3.4.c](03-ip-connectivity.md#topic-3.4.c) و[3.5](03-ip-connectivity.md#topic-3.5).

| OSPFv2 | القيمة |
|---|---|
| AD / رقم البروتوكول | 110 / 89 |
| عناوين Multicast | 224.0.0.5 لكل الـ OSPF Routers، و224.0.0.6 للـ DR والـ BDR |
| Hello / Dead على Broadcast وPoint-to-point | 10 / 40 ثانية |
| الـ Reference Bandwidth الافتراضي | 100 Mbps (فكل Interface 100 Mbps أو أسرع تكلفتها 1) |
| أولوية الـ Interface الافتراضية | 1 (من 0 إلى 255؛ 0 = لا يترشح) |
| اختيار Router ID | يدوي ← أعلى Loopback ← أعلى عنوان على Interface فعالة |
| حالات الـ Adjacency | Down ← Init ← 2-Way ← ExStart ← Exchange ← Loading ← Full |

| البند | HSRP | VRRP | GLBP |
|---|---|---|---|
| المعيار | Cisco | مفتوح (IETF) | Cisco |
| الأدوار | Active / Standby | Master / Backup | AVG / AVF |
| الأولوية الافتراضية | 100 | 100 | 100 |
| الاستباق افتراضياً | معطل | مفعّل | معطل لدور AVG |
| الـ Virtual MAC | `0000.0c07.acXX` في v1، و`0000.0c9f.fXXX` في v2 | `0000.5e00.01XX` | `0007.b400.XXYY` |
| Multicast | 224.0.0.2 في v1، و224.0.0.102 في v2 | 224.0.0.18 | 224.0.0.102 |
| الـ Load Balancing | لكل مجموعة/VLAN | لكل مجموعة/VLAN | داخل المجموعة الواحدة |

#### الأمان في لمحة

انظر [5.3](05-security-fundamentals.md#topic-5.3) و[5.8](05-security-fundamentals.md#topic-5.8) و[4.4](04-ip-services.md#topic-4.4).

| البند | RADIUS | TACACS+ |
|---|---|---|
| المعيار | مفتوح (IETF) | Cisco (وأصبح موثقاً في RFC 8907) |
| النقل | UDP 1812/1813 | TCP 49 |
| التشفير | كلمة المرور فقط | الـ Payload كاملاً |
| فصل AAA | يجمع المصادقة والتفويض | يفصل الثلاثة |
| الاستخدام الأشيع | وصول المستخدمين إلى الشبكة (802.1X وVPN) | إدارة الأجهزة وتفويض الأوامر |

| نوع كلمة المرور في IOS | الخوارزمية | القوة |
|---|---|---|
| Type 0 | نص صريح | لا حماية |
| Type 7 | تشفير Cisco قابل للعكس (`service password-encryption`) | ضعيف جداً |
| Type 5 | MD5 مملح | ضعيف اليوم |
| Type 8 | PBKDF2-SHA-256 | قوي |
| Type 9 | scrypt | الأقوى |

| SNMP | المصادقة | التشفير |
|---|---|---|
| v1 / v2c | سلسلة مجتمع نصية | لا |
| v3 noAuthNoPriv | اسم مستخدم فقط | لا |
| v3 authNoPriv | HMAC (SHA أو MD5) | لا |
| v3 authPriv | HMAC | نعم (AES أو DES) |

| ACL | الأرقام | تطابق | موضعها المفضل |
|---|---|---|---|
| قياسية (Standard) | 1–99 و1300–1999 | المصدر فقط | قرب الوجهة |
| ممتدة (Extended) | 100–199 و2000–2699 | المصدر والوجهة والبروتوكول والـ Ports | قرب المصدر |

#### الأتمتة في لمحة

انظر [6.5](06-automation-and-programmability.md#topic-6.5) و[6.6](06-automation-and-programmability.md#topic-6.6) و[6.7](06-automation-and-programmability.md#topic-6.7).

| CRUD | فعل HTTP |
|---|---|
| Create | POST |
| Read | GET |
| Update | PUT (استبدال) / PATCH (تعديل جزئي) |
| Delete | DELETE |

| رمز HTTP | المعنى |
|---|---|
| 200 OK / 201 Created / 204 No Content | نجاح |
| 400 Bad Request | طلب غير صالح |
| 401 Unauthorized | مصادقة مفقودة أو خاطئة |
| 403 Forbidden | مصادَق لكن غير مخوّل |
| 404 Not Found | المورد غير موجود |
| 500 Internal Server Error | خطأ في الـ Server |

| الأداة | النموذج | الـ Agent | اللغة / الصيغة |
|---|---|---|---|
| Ansible | Push، إجرائي في الغالب | دون Agent (SSH/API) | YAML (Playbooks) |
| Terraform | تصريحي (Declarative) مع ملف حالة | دون Agent (عبر Providers وAPI) | HCL |

---

### A3.9 بعد الامتحان

- **إذا نجحت:** الشهادة صالحة ثلاث سنوات وفق سياسة إعادة الاعتماد المعلنة من Cisco، ويمكن تجديدها بامتحان أو بنقاط التعليم المستمر (Continuing Education). راجع الشروط الحالية على موقع Cisco. والأهم: استمر في تنفيذ الـ Labs المتقدمة في المستودع، فالشهادة بداية وليست نهاية.
- **إذا لم تنجح:** تقرير النتيجة يعرض أداءك في كل مجال. ارجع إلى قائمة التقييم الذاتي أعلاه، وأعد المجالات الأضعف بخطة مركزة من أسبوعين إلى أربعة، ثم أعد الامتحان بعد مراجعة سياسة الانتظار في صفحة Cisco. كثير من المهندسين الممتازين لم ينجحوا في المحاولة الأولى.
