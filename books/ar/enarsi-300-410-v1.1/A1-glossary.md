## الملحق A1 — قاموس المصطلحات (Glossary)

يجمع هذا القاموس المصطلحات التقنية التي تستخدمها فصول الكتاب الأربعة في شرح موضوعات امتحان 300-410 ENARSI: تقنيات الطبقة الثالثة، وتقنيات VPN، وأمان البنية التحتية، وخدماتها. رتّبنا المصطلحات أبجدياً بحسب اسمها الإنجليزي، لأن هذا ما ستراه في مخرجات الأجهزة ووثائق Cisco وأسئلة الامتحان. لكل مصطلح اسمه الإنجليزي واختصاره إن وُجد، ثم شرح عربي قصير يكفي للتذكر، ثم Link إلى القسم الذي يشرحه بالتفصيل في الكتاب.

**كيف تستخدم هذا الملحق؟**

- **أثناء القراءة:** إذا صادفت مصطلحاً غامضاً في قسم ما، فابحث عنه هنا (Ctrl+F في المتصفح أو في ملف PDF)، ثم عد إلى القسم المرتبط لتقرأ الشرح الكامل والمثال العملي.
- **في المراجعة:** غطِّ عمود «المعنى بالعربية» وحاول شرح المصطلح بكلماتك، ثم غطِّ عمود المصطلح واقرأ الشرح وحاول تسميته. أسئلة ENARSI كثيراً ما تصف سلوكاً وتطلب منك تسمية الآلية أو الحالة.
- **مع المخرجات:** كثير من المصطلحات هنا أسماء حالات وحقول تظهر في أوامر العرض، مثل EXSTART وQM_IDLE وRIB-failure وverification drops. إذا رأيتها في مخرجات Lab فارجع إلى هذا القاموس ثم إلى القسم المرتبط.
- **القيم الافتراضية:** الأرقام المذكورة (Timers، مسافات إدارية، Ports) هي القيم الشائعة في Cisco IOS وIOS XE، وقد تختلف بين المنصات والإصدارات؛ تحقق منها دائماً على جهازك. والأوامر نفسها مجمعة في [الملحق A2](A2-command-reference.md)، وخطة المذاكرة في [الملحق A3](A3-exam-guide.md).

الفهرس الحرفي: 0–9 · A · B · C · D · E · F · G · H · I · J · K · L · M · N · O · P · Q · R · S · T · U · V · W

عدد المصطلحات في هذا الإصدار: **446** مصطلحاً.



### 0–9

| المصطلح (English) | الاختصار | المعنى بالعربية | انظر القسم |
|---|---|---|---|
| 2WAY state | 2-Way | حالة جوار في OSPF يرى فيها كل راوتر معرّفه في Hello الجار. هي الحالة النهائية الطبيعية بين راوترين من نوع DROTHER على شبكة Broadcast، ولا تعني عطلاً إلا إذا كان أحدهما يجب أن يكون DR أو BDR. | [1.10.b](01-layer3-technologies.md#topic-1.10.b) |
| 4-byte AS number (4-octet ASN) | — | رقم نظام مستقل بطول 32 بت يتسع لأكثر من أربعة مليارات قيمة؛ يعلن الراوتر دعمه كقدرة في رسالة Open، ويظهر للجار القديم الذي لا يدعمه بالقيمة البديلة AS_TRANS (23456). يمكن كتابته بصيغة عادية أو منقوطة مع الأمر bgp asnotation dot. | [1.11.b](01-layer3-technologies.md#topic-1.11.b) |
| 802.1Q subinterface | dot1Q | واجهة فرعية تحمل وسم VLAN معيناً على واجهة مادية واحدة؛ في VRF-Lite تُخصص لكل VRF واجهة فرعية مستقلة حتى تبقى جداول التوجيه منفصلة على الرابط نفسه بين راوترين. | [1.7](01-layer3-technologies.md#topic-1.7) |

### A

| المصطلح (English) | الاختصار | المعنى بالعربية | انظر القسم |
|---|---|---|---|
| AAA | Authentication, Authorization, Accounting | إطار IOS للتحكم في دخول الأجهزة: المصادقة تجيب عن «من أنت؟»، والتفويض عن «ماذا يحق لك؟»، والمحاسبة عن «ماذا فعلت؟». يُفعَّل بالأمر aaa new-model ويعمل بقوائم طرق تُربط بالخطوط. | [3.1](03-infrastructure-security.md#topic-3.1) |
| ABR | Area Border Router | راوتر OSPF له واجهات في المنطقة 0 وفي منطقة أخرى على الأقل؛ يحمل قاعدة LSDB لكل منطقة، ويولد LSA من النوع 3 بين المناطق، وهو المكان الوحيد الذي يُطبق فيه تلخيص area range وفلترة النوع 3. | [1.10.c](01-layer3-technologies.md#topic-1.10.c)، [1.5](01-layer3-technologies.md#topic-1.5) |
| Absolute time-range | — | نوع من نطاقات الوقت يحدد بداية ونهاية مطلقة بتاريخ وساعة، فتكون القاعدة المرتبطة به نشطة مرة واحدة فقط في تلك الفترة، مثل صلاحية مؤقتة لمقاول خلال ربع سنة. | [3.2.a](03-infrastructure-security.md#topic-3.2.a) |
| Access class | — | قائمة تحكم بالوصول تُطبق على خطوط VTY بالأمر access-class لتحديد عناوين المصدر المسموح لها بفتح جلسة إدارة؛ وفي IPv6 يُستخدم ipv6 access-class. لا تفلتر حركة العبور. | [4.1.a](04-infrastructure-services.md#topic-4.1.a)، [3.2.b](03-infrastructure-security.md#topic-3.2.b) |
| Accounting | — | الجزء الثالث من AAA: تسجيل بدء الجلسات ونهايتها والأوامر المنفذة وإرسالها إلى خادم TACACS+ أو RADIUS، وهو أساس تتبع التغييرات والتدقيق بعد الحوادث. | [3.1](03-infrastructure-security.md#topic-3.1) |
| ACL | Access Control List | قائمة قواعد مرتبة تُقرأ من الأعلى إلى الأسفل وتتوقف عند أول تطابق، وتنتهي برفض ضمني. تُستخدم للفلترة على الواجهات وللمطابقة داخل route-map وPBR وCoPP وuRPF وSNMP. | [3.2.a](03-infrastructure-security.md#topic-3.2.a) |
| Active (BGP state) | — | حالة في آلة حالات BGP يحاول فيها الراوتر فتح اتصال TCP إلى الجار ويفشل أو ينتظر. البقاء فيها يدل غالباً على عدم الوصول إلى عنوان الجار أو خطأ في update-source أو ACL تمنع المنفذ 179. | [1.11.b](01-layer3-technologies.md#topic-1.11.b) |
| Active/Passive FTP | — | نمطا فتح قناة البيانات في FTP: في النشط يفتح الخادم الاتصال إلى العميل، وفي غير النشط يفتحه العميل إلى الخادم، وهو الأنسب عند وجود جدار ناري أو NAT؛ يُفعَّل على IOS بالأمر ip ftp passive. | [4.1.c](04-infrastructure-services.md#topic-4.1.c) |
| Active route (EIGRP) | — | مسار فقد خلفه ولا يوجد له خلف ممكن، فبدأ الراوتر حساباً منتشراً وأرسل استعلامات Query إلى جيرانه وينتظر ردودهم. المسار السليم يكون Passive. | [1.9.c](01-layer3-technologies.md#topic-1.9.c) |
| Active timeout (NetFlow) | — | المدة القصوى التي يبقى فيها تدفق طويل نشط في ذاكرة NetFlow قبل تصدير سجل عنه وإن لم ينتهِ، حتى يرى المجمّع التدفقات الطويلة دورياً. | [4.6](04-infrastructure-services.md#topic-4.6) |
| Active timer | — | المؤقت الذي ينتظره راوتر EIGRP لردود الاستعلامات، وقيمته الافتراضية ثلاث دقائق، ويُغيَّر بالأمر timers active-time. عند منتصفه يرسل SIA-Query، وإذا انتهى دون رد يُعلن المسار عالقاً SIA. | [1.9.c](01-layer3-technologies.md#topic-1.9.c) |
| Address family | AF | مجموعة إعدادات داخل عملية التوجيه خاصة بنوع عناوين واحد مثل IPv4 أو IPv6 أو VPNv4 أو VRF معين. يعتمد عليها EIGRP بالوضع المسمى وOSPFv3 وBGP لفصل الجيران والسياسات لكل نوع. | [1.9.a](01-layer3-technologies.md#topic-1.9.a)، [1.10.a](01-layer3-technologies.md#topic-1.10.a)، [1.11.a](01-layer3-technologies.md#topic-1.11.a) |
| Adjacency (OSPF) | — | علاقة جوار مكتملة بين راوتري OSPF تبادلا فيها قواعد البيانات حتى الحالة FULL. على شبكات Broadcast لا يكوِّن كل راوتر جواراً كاملاً إلا مع DR وBDR. | [1.10.b](01-layer3-technologies.md#topic-1.10.b) |
| Adj-RIB-In | — | نسخة المسارات التي استلمها BGP من جار معين قبل تطبيق السياسة الواردة. يحتفظ بها IOS عند تفعيل soft-reconfiguration inbound لعرضها بـ received-routes دون طلب إعادة الإرسال. | [1.11.b](01-layer3-technologies.md#topic-1.11.b) |
| Administrative Distance | AD | رقم من 0 إلى 255 يحدد مدى ثقة الراوتر بمصدر المسار عند وجود البادئة نفسها بالطول نفسه من مصدرين؛ الأقل يفوز. أمثلة: متصل 0، ثابت 1، eBGP 20، EIGRP داخلي 90، OSPF 110، EIGRP خارجي 170، iBGP 200. | [1.1](01-layer3-technologies.md#topic-1.1) |
| Advertised Distance | AD / RD | في EIGRP: المسافة من الجار إلى الوجهة كما أعلنها الجار نفسه، وتسمى أيضاً Reported Distance. تُقارن بالمسافة الممكنة لتحديد شرط الإمكانية. | [1.9.c](01-layer3-technologies.md#topic-1.9.c) |
| AES | Advanced Encryption Standard | خوارزمية تشفير متماثل بمفاتيح 128 أو 192 أو 256 بت، تُستخدم في سياسة IKE وفي مجموعة التحويل esp-aes وفي خصوصية SNMPv3. | [2.3.c](02-vpn-technologies.md#topic-2.3.c)، [4.2](04-infrastructure-services.md#topic-4.2) |
| af-interface | — | وضع إعداد داخل EIGRP المسمى يضبط خصائص الواجهة مثل المصادقة ومؤقتات Hello وsplit horizon والتلخيص وpassive-interface؛ وaf-interface default يطبق الإعداد على كل الواجهات. | [1.9.a](01-layer3-technologies.md#topic-1.9.a)، [1.9.b](01-layer3-technologies.md#topic-1.9.b) |
| AFI/SAFI | Address Family Identifier / Subsequent AFI | رقمان في BGP متعدد البروتوكولات يحددان نوع العناوين المحمولة: AFI يحدد IPv4 أو IPv6، وSAFI يحدد Unicast أو Multicast أو VPN. يتفاوض الجاران عليهما في رسالة Open. | [1.11.a](01-layer3-technologies.md#topic-1.11.a) |
| Agent (SNMP) | — | البرنامج الذي يعمل على الجهاز المُدار ويرد على طلبات نظام الإدارة NMS من قاعدة MIB، ويرسل الإشعارات Trap أو Inform عند وقوع حدث. | [4.2](04-infrastructure-services.md#topic-4.2) |
| Aggregate address | — | ملخص BGP يُنشأ بالأمر aggregate-address عندما يوجد مسار أكثر تحديداً على الأقل في جدول BGP؛ مع summary-only تُكبت المسارات التفصيلية، ومع as-set تُحفظ أرقام AS لمنع الحلقات. | [1.5](01-layer3-technologies.md#topic-1.5) |
| AH | Authentication Header | بروتوكول IPsec رقمه 51 يوفر المصادقة وسلامة البيانات دون تشفير؛ يستخدمه OSPFv3 خياراً لمصادقة رسائله، بينما يفضل DMVPN عادةً ESP. | [1.10.b](01-layer3-technologies.md#topic-1.10.b)، [2.3.c](02-vpn-technologies.md#topic-2.3.c) |
| AI Network Analytics | — | ميزة في Catalyst Center تتعلم السلوك الطبيعي للشبكة سحابياً وتكتشف الانحرافات بدل الاعتماد على عتبات ثابتة. | [4.7](04-infrastructure-services.md#topic-4.7) |
| allow-default | — | خيار في uRPF يسمح باعتبار المسار الافتراضي دليلاً كافياً على صحة عنوان المصدر؛ دونه تفشل الحزم التي لا يوجد لمصدرها إلا المسار الافتراضي. | [3.2.c](03-infrastructure-security.md#topic-3.2.c) |
| Application 360 | — | صفحة في Catalyst Center تعرض صحة تطبيق معين وأداءه ومن يستخدمه ومشكلاته عبر الزمن. | [4.7](04-infrastructure-services.md#topic-4.7) |
| AS | Autonomous System | مجموعة شبكات تحت إدارة واحدة بسياسة توجيه واحدة، ولها رقم يميزها في BGP. الأرقام 64512–65534 والنطاق 4200000000–4294967294 خاصة لا تُعلن على الإنترنت. | [1.11.b](01-layer3-technologies.md#topic-1.11.b) |
| ASBR | Autonomous System Boundary Router | راوتر OSPF يُدخل مسارات خارجية بإعادة التوزيع فيولد LSA من النوع 5 (أو النوع 7 داخل NSSA)، ويولد ABR عنه LSA من النوع 4 في المناطق الأخرى ليعرف الراوترات كيف تصل إليه. | [1.10.c](01-layer3-technologies.md#topic-1.10.c)، [1.4](01-layer3-technologies.md#topic-1.4) |
| AS_PATH | — | سمة BGP إلزامية معروفة تسجل أرقام الأنظمة المستقلة التي عبرها المسار؛ يرفض الراوتر أي تحديث يحوي رقمه لمنع الحلقات، والمسار الأقصر مفضل في اختيار الأفضل. | [1.11.c](01-layer3-technologies.md#topic-1.11.c) |
| AS-path access list | — | قائمة تستخدم التعابير النمطية لمطابقة سمة AS_PATH، تُطبق بـ neighbor filter-list؛ والتعبير ^$ يطابق المسارات المنشأة محلياً فقط، وهو أساس منع تحول الشركة إلى نظام عبور. | [1.11.e](01-layer3-technologies.md#topic-1.11.e) |
| AS-path prepending | — | إضافة رقم النظام المستقل نفسه عدة مرات إلى AS_PATH عند الإعلان لجار معين لجعل المسار أطول فيُفضِّل الآخرون مدخلاً آخر؛ أداة تأثير على الحركة الواردة. | [1.11.e](01-layer3-technologies.md#topic-1.11.e)، [1.11.c](01-layer3-technologies.md#topic-1.11.c) |
| Assurance | — | وظيفة في Catalyst Center (DNA Center سابقاً) تجمع بيانات القياس من الأجهزة والعملاء والتطبيقات وتحولها إلى درجات صحة ومشكلات مع أسباب مقترحة. | [4.7](04-infrastructure-services.md#topic-4.7) |
| Asynchronous mode (BFD) | — | الوضع الأساسي في BFD يرسل فيه كل طرف حزم تحكم دورية، ويُعلن الجار متعطلاً إذا لم تصل حزم خلال الفاصل مضروباً في المضاعف. | [1.8](01-layer3-technologies.md#topic-1.8) |
| ATOMIC_AGGREGATE | — | سمة BGP تشير إلى أن المسار ملخص فقد بعض معلومات AS_PATH التفصيلية، وتظهر مع aggregate-address دون as-set. | [1.5](01-layer3-technologies.md#topic-1.5) |
| Authentication | — | التحقق من هوية المرسل؛ في بروتوكولات التوجيه تُحسب بصمة HMAC أو MD5 بمفتاح مشترك، وفي AAA تعني التحقق من اسم المستخدم وكلمة المرور. | [1.9.b](01-layer3-technologies.md#topic-1.9.b)، [1.10.b](01-layer3-technologies.md#topic-1.10.b)، [3.1](03-infrastructure-security.md#topic-3.1) |
| Authentication trailer | — | ذيل مصادقة في OSPFv3 وفق RFC 7166 يضيف بصمة HMAC إلى الرسائل بدل الاعتماد على IPsec. | [1.10.b](01-layer3-technologies.md#topic-1.10.b) |
| Authorization | — | تحديد ما يحق للمستخدم بعد مصادقته: تشغيل exec، ومستوى الصلاحية، والأوامر المسموحة؛ ويُضبط بـ aaa authorization exec وaaa authorization commands. | [3.1](03-infrastructure-security.md#topic-3.1) |
| Auto-summarization | — | تلخيص تلقائي على حدود الشبكات الصنفية؛ معطل افتراضياً في EIGRP الحديث وفي BGP، وتفعيله في شبكات غير متصلة يسبب مسارات خاطئة. | [1.5](01-layer3-technologies.md#topic-1.5) |

### B

| المصطلح (English) | الاختصار | المعنى بالعربية | انظر القسم |
|---|---|---|---|
| Backbone area | Area 0 | المنطقة صفر في OSPF، يجب أن تتصل بها كل المناطق الأخرى مباشرة أو برابط افتراضي، وتمر عبرها كل الحركة بين المناطق. | [1.10.c](01-layer3-technologies.md#topic-1.10.c) |
| Backbone router | — | أي راوتر OSPF له واجهة واحدة على الأقل في المنطقة 0، سواء كان داخلياً فيها أو ABR. | [1.10.c](01-layer3-technologies.md#topic-1.10.c) |
| Backdoor route | — | مسار يُعلن في BGP بالأمر network backdoor فيأخذ مسافة إدارية 200 بدل 20، فيُفضَّل عليه مسار IGP داخلي للبادئة نفسها. | [1.1](01-layer3-technologies.md#topic-1.1)، [1.11.c](01-layer3-technologies.md#topic-1.11.c) |
| Bandwidth (EIGRP) | BW | أقل عرض نطاق على طول المسار بالكيلوبت، وهو أحد مكونات المقياس المركب. يُغيَّر بأمر bandwidth على الواجهة، ويؤثر على المقياس لا على السرعة الفعلية. | [1.9.f](01-layer3-technologies.md#topic-1.9.f) |
| Bc | Committed burst | حجم الدفعة المسموح بها بالبايت في الشرطي policer فوق المعدل الملتزم؛ يظهر في show policy-map control-plane بجانب CIR. | [3.3](03-infrastructure-security.md#topic-3.3) |
| BDR | Backup Designated Router | الراوتر الاحتياطي لـ DR على شبكة OSPF من نوع Broadcast أو NBMA، يكوِّن جواراً كاملاً مع الجميع ليحل محل DR فوراً. | [1.10.c](01-layer3-technologies.md#topic-1.10.c) |
| Best path | — | المسار الواحد الذي يختاره BGP لكل بادئة بترتيب ثابت: Weight ثم LOCAL_PREF ثم المنشأ محلياً ثم AS_PATH الأقصر ثم ORIGIN ثم MED ثم eBGP قبل iBGP ثم أقل تكلفة IGP إلى NEXT_HOP ثم معايير كسر التعادل. | [1.11.c](01-layer3-technologies.md#topic-1.11.c) |
| BFD | Bidirectional Forwarding Detection | بروتوكول خفيف وفق RFC 5880 يكتشف تعطل مسار التمرير بين جارين خلال أجزاء من الثانية ويبلغ بروتوكولات العملاء مثل OSPF وEIGRP وBGP والمسارات الثابتة، فتتقارب دون انتظار مؤقتات Hold أو Dead. | [1.8](01-layer3-technologies.md#topic-1.8) |
| BFD echo function | — | وظيفة يرسل فيها الراوتر حزماً إلى نفسه عبر الجار فيعيدها الجار في مستوى التمرير دون معالجة، فيختبر المسار الفعلي ويخفف الحمل على المعالج. | [1.8](01-layer3-technologies.md#topic-1.8) |
| BFD template | — | قالب مسمى يجمع قيم الفواصل والمضاعف، يُربط بالواجهات أو بالجلسات متعددة القفزات بدل تكرار bfd interval. | [1.8](01-layer3-technologies.md#topic-1.8) |
| BGP | Border Gateway Protocol | بروتوكول توجيه بين الأنظمة المستقلة من نوع Path-vector يعمل فوق TCP 179، ويختار المسارات بالسمات والسياسات لا بمقياس واحد. | [1.11.a](01-layer3-technologies.md#topic-1.11.a)، [1.11.b](01-layer3-technologies.md#topic-1.11.b) |
| BGP-free core | — | قلب شبكة MPLS لا تشغل راوتراته P بروتوكول BGP لأنها تمرر بالملصقات إلى عناوين Loopback لراوترات PE دون الحاجة إلى معرفة بادئات العملاء. | [2.1](02-vpn-technologies.md#topic-2.1) |
| Binding table | — | جدول في ميزات أمان الحافة الأولى لـ IPv6 يربط كل عنوان IPv6 بعنوان MAC وVLAN والمنفذ والحالة، ويُبنى من رسائل ND وDHCPv6؛ تعتمد عليه ND Inspection وSource Guard. | [3.4](03-infrastructure-security.md#topic-3.4) |
| Black hole | — | حالة تُسقط فيها الحزم بصمت لأن الراوتر يملك مساراً إلى الوجهة لكنه لا يوصل فعلياً، مثل ملخص يشير إلى Null0 أو جار iBGP دون مسار إلى NEXT_HOP. | [1.5](01-layer3-technologies.md#topic-1.5) |
| Bottom of stack | S bit | بت في رأس ملصق MPLS قيمته 1 في الملصق الأخير من الكومة؛ في L3VPN يكون ملصق VPN هو الأسفل وملصق النقل فوقه. | [2.1](02-vpn-technologies.md#topic-2.1) |
| Boundary router | — | الراوتر الذي يشغل بروتوكولين ويعيد التوزيع بينهما؛ وجود أكثر من راوتر حدودي يفتح باب الحلقات والتوجيه غير الأمثل. | [1.4](01-layer3-technologies.md#topic-1.4) |
| Broadcast network type | — | نوع شبكة OSPF الافتراضي على Ethernet؛ يرسل Hello متعدد البث كل 10 ثوانٍ وينتخب DR وBDR. | [1.10.c](01-layer3-technologies.md#topic-1.10.c) |
| Buffered logging | — | حفظ رسائل السجل في ذاكرة الجهاز ليعرضها show logging؛ حجمه ومستواه يضبطان بالأمر logging buffered، وتضيع الرسائل عند إعادة التشغيل. | [4.3](04-infrastructure-services.md#topic-4.3) |

### C

| المصطلح (English) | الاختصار | المعنى بالعربية | انظر القسم |
|---|---|---|---|
| Capability (BGP) | — | ميزة يعلن الجار دعمها في رسالة Open، مثل عائلات العناوين وأرقام AS بأربعة بايت وRoute Refresh، ولا تُفعَّل إلا الميزات المشتركة بين الطرفين. | [1.11.a](01-layer3-technologies.md#topic-1.11.a) |
| Catalyst Center | DNA Center | منصة Cisco لإدارة الشبكات المؤسسية وأتمتتها، وكان اسمها DNA Center؛ قسم Assurance فيها يعرض صحة الشبكة والأجهزة والعملاء ويساعد في استكشاف الأعطال. | [4.7](04-infrastructure-services.md#topic-4.7) |
| CE | Customer Edge | راوتر العميل المتصل براوتر PE لدى مزود MPLS؛ لا يعرف شيئاً عن الملصقات ويتبادل التوجيه مع PE ببروتوكول عادي. | [2.1](02-vpn-technologies.md#topic-2.1)، [2.2](02-vpn-technologies.md#topic-2.2) |
| CEF | Cisco Express Forwarding | آلية التمرير الافتراضية في IOS، تبني جدول FIB وجدول الجوار مسبقاً من جدول التوجيه؛ يحتاجها MPLS وuRPF وPBR السريع. | [2.1](02-vpn-technologies.md#topic-2.1)، [3.2.c](03-infrastructure-security.md#topic-3.2.c) |
| CIR | Committed Information Rate | المعدل الملتزم بالبت في الثانية الذي يقيس الشرطي الحركة مقابله؛ ما ضمنه يخضع لـ conform-action وما يتجاوزه لـ exceed-action. | [3.3](03-infrastructure-security.md#topic-3.3) |
| class-default | — | الفئة الضمنية في نهاية كل policy-map تجمع كل ما لم يطابق فئة سابقة، ويجب ضبطها بعناية في CoPP حتى لا تُسقط حركة مهمة نُسيت. | [3.3](03-infrastructure-security.md#topic-3.3) |
| Classful boundary | — | حدود الشبكة وفق الأصناف القديمة A وB وC، ويحدث عندها التلخيص التلقائي إذا كان مفعلاً. | [1.5](01-layer3-technologies.md#topic-1.5) |
| Classic mode (EIGRP) | AS mode | الطريقة التقليدية لإعداد EIGRP بالأمر router eigrp ورقم AS مع أوامر على الواجهة؛ تعمل لـ IPv4 فقط ضمن العملية، ويحتاج IPv6 عملية مستقلة. | [1.9.a](01-layer3-technologies.md#topic-1.9.a) |
| Class map | — | تعريف فئة حركة في إطار MQC، يطابق الحزم بقائمة ACL أو معايير أخرى بمنطق match-all أو match-any؛ في CoPP تصنف حركة التوجيه والإدارة وغيرها. | [3.3](03-infrastructure-security.md#topic-3.3) |
| Client 360 | — | صفحة في Catalyst Center تتبع عميلاً واحداً: مكان اتصاله ودرجة صحته وخط الزمن لمشكلاته ومراحل انضمامه. | [4.7](04-infrastructure-services.md#topic-4.7) |
| Client health | — | درجة تجمع نسبة العملاء السلكيين واللاسلكيين ذوي الاتصال الجيد في Catalyst Center. | [4.7](04-infrastructure-services.md#topic-4.7) |
| Cluster ID | — | معرّف عاكس المسارات أو مجموعته، يضاف إلى CLUSTER_LIST عند العكس؛ افتراضياً يساوي Router ID ويُغيَّر بـ bgp cluster-id. | [1.11.d](01-layer3-technologies.md#topic-1.11.d) |
| CLUSTER_LIST | — | سمة BGP اختيارية تسجل معرّفات المجموعات التي عكست المسار، فيرفض العاكس أي مسار يحوي معرّفه لمنع الحلقات. | [1.11.d](01-layer3-technologies.md#topic-1.11.d) |
| Collector (NetFlow) | — | الخادم الذي يستقبل سجلات التدفق المصدَّرة من الأجهزة ويحللها ويعرض التقارير. | [4.6](04-infrastructure-services.md#topic-4.6) |
| Command Runner | — | أداة في Catalyst Center تنفذ أوامر العرض على عدة أجهزة دفعة واحدة وتجمع المخرجات دون الدخول إلى كل جهاز. | [4.7](04-infrastructure-services.md#topic-4.7) |
| Community (BGP) | — | سمة اختيارية عابرة بطول 32 بت توسم بها المسارات لتطبيق سياسة لاحقاً، مثل no-export وno-advertise أو قيمة متفق عليها مع المزود؛ لا تُرسل إلا مع send-community. | [1.11.e](01-layer3-technologies.md#topic-1.11.e) |
| Community string (SNMP) | — | كلمة نصية تُستخدم في SNMPv1 وv2c كأنها كلمة مرور للقراءة RO أو الكتابة RW، وتُرسل دون تشفير. | [4.2](04-infrastructure-services.md#topic-4.2) |
| Composite metric | — | المقياس النهائي في EIGRP المحسوب من عرض النطاق الأدنى والتأخير المجمع وقيم K. | [1.9.f](01-layer3-technologies.md#topic-1.9.f) |
| Conditional debugging | — | تقييد مخرجات debug بشرط مثل واجهة أو عنوان IP أو اسم مستخدم بالأمر debug condition، فتقل المخرجات ويقل خطر إثقال المعالج. | [4.3](04-infrastructure-services.md#topic-4.3) |
| Confederation | — | تقسيم نظام مستقل كبير إلى أنظمة فرعية تتبادل eBGP داخلياً لتجنب الربط الكامل؛ خارج نطاق ENARSI لكن يُذكر للمقارنة مع عاكس المسارات. | [1.11.d](01-layer3-technologies.md#topic-1.11.d) |
| conform-action / exceed-action | — | الإجراءان في الشرطي: ما يُفعل بالحزم الملتزمة بالمعدل وما يُفعل بالزائدة، عادةً transmit ثم drop. | [3.3](03-infrastructure-security.md#topic-3.3) |
| Connected route | C | مسار شبكة واجهة مفعلة على الراوتر، مسافته الإدارية 0، ويحتاج redistribute connected لإدخاله في بروتوكول آخر. | [1.1](01-layer3-technologies.md#topic-1.1)، [1.4](01-layer3-technologies.md#topic-1.4) |
| Connect state | — | حالة BGP ينتظر فيها الراوتر اكتمال اتصال TCP إلى الجار. | [1.11.b](01-layer3-technologies.md#topic-1.11.b) |
| Console line | con 0 | منفذ الإدارة المحلي الذي يعمل دون شبكة؛ يجب حمايته بـ login وexec-timeout مع طريقة بديلة محلية في AAA. | [4.1.a](04-infrastructure-services.md#topic-4.1.a) |
| Control plane | — | الجزء من الراوتر الذي يبني معلومات التوجيه: بروتوكولات التوجيه وARP وما يوجه إلى المعالج المركزي. | [3.3](03-infrastructure-security.md#topic-3.3) |
| CoPP | Control Plane Policing | تطبيق سياسة MQC على واجهة control-plane لتقييد معدل الحزم الموجهة إلى المعالج المركزي حسب الفئة، فيحمي الجهاز من الإغراق دون قطع التوجيه والإدارة. | [3.3](03-infrastructure-security.md#topic-3.3) |
| Count to infinity | — | مشكلة كلاسيكية في بروتوكولات Distance-vector تتزايد فيها المقاييس ببطء بين راوترين بعد سقوط شبكة حتى تبلغ الحد الأقصى. | [1.3](01-layer3-technologies.md#topic-1.3) |
| CPPr | Control Plane Protection | امتداد لـ CoPP يقسم مستوى التحكم إلى واجهات فرعية للمضيف والعبور والاستثناءات. | [3.3](03-infrastructure-security.md#topic-3.3) |
| Cryptographic authentication | — | مصادقة OSPF ببصمة MD5 أو HMAC-SHA بدل النص الواضح؛ النوع 2 في OSPFv2. | [1.10.b](01-layer3-technologies.md#topic-1.10.b) |
| Crypto map | — | الطريقة القديمة لربط IPsec بالواجهة الفيزيائية مع ACL لتحديد الحركة؛ في DMVPN يحل محلها IPsec profile على النفق. | [2.3.c](02-vpn-technologies.md#topic-2.3.c) |

### D

| المصطلح (English) | الاختصار | المعنى بالعربية | انظر القسم |
|---|---|---|---|
| Data plane | — | الجزء الذي يمرر حزم المستخدمين بين الواجهات بالاعتماد على FIB، مقابل مستوى التحكم ومستوى الإدارة. | [3.3](03-infrastructure-security.md#topic-3.3) |
| Dead interval | — | المدة التي ينتظرها OSPF دون Hello قبل إعلان الجار متعطلاً؛ افتراضياً 40 ثانية على Broadcast وP2P، ويجب أن تتطابق بين الجارين. | [1.10.b](01-layer3-technologies.md#topic-1.10.b)، [1.8](01-layer3-technologies.md#topic-1.8) |
| debug | — | أوامر عرض فوري لأحداث داخلية في IOS تفيد في استكشاف الأعطال، لكنها تستهلك المعالج، فتُقيَّد بالشروط وتُوقف بـ undebug all. | [4.3](04-infrastructure-services.md#topic-4.3) |
| Delay (EIGRP) | DLY | مجموع تأخير الواجهات على المسار بعشرات الميكروثانية، المكون الثاني في المقياس الافتراضي، ويغير بأمر delay على الواجهة دون أثر على الحركة. | [1.9.f](01-layer3-technologies.md#topic-1.9.f) |
| Delay up/down (tracking) | — | تأخير تغيير حالة كائن التتبع صعوداً أو هبوطاً لعدد ثوانٍ لمنع التذبذب. | [4.5](04-infrastructure-services.md#topic-4.5) |
| Demand mode (BFD) | — | نمط في BFD يتوقف فيه إرسال حزم التحكم الدورية ويُعتمد على وسائل أخرى للتحقق. | [1.8](01-layer3-technologies.md#topic-1.8) |
| Desired Min TX / Required Min RX | — | قيمتان في BFD: أقل فاصل يرغب الطرف أن يرسل به، وأقل فاصل يقبل أن يستقبل به؛ ويُستخدم الأبطأ بين الطرفين. | [1.8](01-layer3-technologies.md#topic-1.8) |
| Destination Guard | — | ميزة FHS تمنع حل العناوين لوجهات غير موجودة في جدول الربط، فتحد من هجمات استنزاف ذاكرة ND. | [3.4](03-infrastructure-security.md#topic-3.4) |
| Device 360 | — | صفحة في Catalyst Center تعرض صحة جهاز شبكة واحد: المعالج والذاكرة والواجهات والمشكلات عبر الزمن. | [4.7](04-infrastructure-services.md#topic-4.7) |
| Device health | — | درجة تجمع مؤشرات صحة أجهزة الشبكة في Catalyst Center. | [4.7](04-infrastructure-services.md#topic-4.7) |
| Device role | — | صفة في سياسة RA Guard أو DHCPv6 Guard تحدد هل المنفذ يواجه مضيفاً أو راوتراً أو خادماً، فتُرفض الرسائل التي لا تليق بالدور. | [3.4](03-infrastructure-security.md#topic-3.4) |
| Device tracking | SISF | إطار الأمان المدمج في سويتشات IOS XE الذي يبني جدول الربط لـ IPv4 وIPv6 وتعتمد عليه ميزات FHS. | [3.4](03-infrastructure-security.md#topic-3.4) |
| DHCP | Dynamic Host Configuration Protocol | بروتوكول يوزع العناوين والبوابة وDNS والخيارات تلقائياً عبر UDP 67 و68؛ يعمل IOS خادماً وعميلاً ومرحِّلاً. | [4.4](04-infrastructure-services.md#topic-4.4) |
| DHCP client | — | واجهة راوتر تأخذ عنوانها من خادم DHCP بالأمر ip address dhcp، ويُتحقق منها بـ show dhcp lease. | [4.4](04-infrastructure-services.md#topic-4.4) |
| DHCP options | — | حقول إضافية في DHCP، مثل الخيار 150 أو 66 لخادم TFTP للهواتف، والخيار 43 لمعلومات خاصة بالمصنع، والخيار 82 لمعلومات المرحِّل. | [4.4](04-infrastructure-services.md#topic-4.4) |
| DHCP relay | — | تحويل الراوتر بث DHCP إلى رسالة أحادية نحو خادم في شبكة أخرى بالأمر ip helper-address، مع وضع عنوان الواجهة في giaddr. | [4.4](04-infrastructure-services.md#topic-4.4) |
| DHCPv6 Guard | DHCP Guard | ميزة FHS ترفض رسائل خادم DHCPv6 القادمة من منافذ دورها عميل، فتمنع الخوادم المزيفة. | [3.4](03-infrastructure-security.md#topic-3.4) |
| DH group | Diffie-Hellman | مجموعة رياضية تُستخدم لتوليد مفتاح مشترك عبر قناة غير آمنة في IKE؛ المجموعة 14 (2048 بت) حد أدنى مقبول اليوم. | [2.3.c](02-vpn-technologies.md#topic-2.3.c) |
| Diffusing computation | — | العملية التي يبدأها EIGRP عند فقد المسار دون خلف ممكن: يرسل Query وينتظر Reply من كل الجيران قبل اختيار خلف جديد. | [1.9.c](01-layer3-technologies.md#topic-1.9.c) |
| Digest | — | البصمة الناتجة عن دالة تجزئة بمفتاح، تُلحق بالرسالة للتحقق من مصدرها وسلامتها. | [1.10.b](01-layer3-technologies.md#topic-1.10.b) |
| Discard route | — | مسار إلى Null0 يُنشئه الراوتر تلقائياً عند التلخيص، يمنع الحلقات لحزم الأجزاء غير الموجودة داخل الملخص. | [1.5](01-layer3-technologies.md#topic-1.5) |
| Discontiguous network | — | شبكة صنفية مقسمة إلى أجزاء تفصل بينها شبكة أخرى، ويكسرها التلخيص التلقائي. | [1.5](01-layer3-technologies.md#topic-1.5) |
| Distance-vector | — | عائلة بروتوكولات يعرف فيها الراوتر المسافة والاتجاه فقط كما أعلنها جيرانه؛ تحتاج آليات مثل split horizon وroute poisoning لمنع الحلقات. | [1.3](01-layer3-technologies.md#topic-1.3) |
| Distribute list | — | أداة فلترة مسارات تُطبق على تحديثات البروتوكول واردة أو صادرة باستخدام ACL أو prefix-list أو route-map. | [1.2](01-layer3-technologies.md#topic-1.2)، [1.3](01-layer3-technologies.md#topic-1.3) |
| DMVPN | Dynamic Multipoint VPN | حل Cisco لشبكة VPN بين محور وفروع يجمع mGRE وNHRP وIPsec وبروتوكول توجيه، ويسمح ببناء أنفاق مباشرة بين الفروع عند الحاجة. | [2.3.a](02-vpn-technologies.md#topic-2.3.a) |
| DMVPN phases | — | أطوار DMVPN: الطور الأول محور وفروع فقط، والثاني أنفاق مباشرة بين الفروع مع الحفاظ على العنوان التالي، والثالث أنفاق مباشرة عبر Redirect وShortcut مع إمكان التلخيص على المحور. | [2.3.a](02-vpn-technologies.md#topic-2.3.a)، [2.3.e](02-vpn-technologies.md#topic-2.3.e) |
| DoNotAge | DNA | بت في LSA يمنع تقادمها؛ يظهر على الروابط الافتراضية التي تعمل كدارة عند الطلب. | [1.10.c](01-layer3-technologies.md#topic-1.10.c) |
| DoS | Denial of Service | هجوم يحاول إيقاف خدمة بإغراقها، وغالباً بعناوين مصدر مزيفة يكافحها uRPF وCoPP. | [3.2.c](03-infrastructure-security.md#topic-3.2.c)، [3.3](03-infrastructure-security.md#topic-3.3) |
| DR | Designated Router | الراوتر المنتخب على شبكات OSPF متعددة الوصول لتمثيلها وتوليد LSA من النوع 2؛ يُنتخب بأعلى أولوية ثم أعلى Router ID، ولا يحدث استباق. | [1.10.c](01-layer3-technologies.md#topic-1.10.c) |
| DROTHER | — | راوتر OSPF على شبكة Broadcast ليس DR ولا BDR، ويبقى مع مثيله في الحالة 2WAY. | [1.10.b](01-layer3-technologies.md#topic-1.10.b) |
| DUAL | Diffusing Update Algorithm | خوارزمية EIGRP التي تضمن مسارات خالية من الحلقات بشرط الإمكانية، وتختار الخلف والخلف الممكن، وتبدأ الحساب المنتشر عند الحاجة. | [1.9.c](01-layer3-technologies.md#topic-1.9.c) |
| Dual-stack | — | تشغيل IPv4 وIPv6 معاً على الواجهات والبروتوكولات. | [1.10.a](01-layer3-technologies.md#topic-1.10.a) |
| DUID | DHCP Unique Identifier | معرف ثابت لعميل DHCPv6 يقابل عنوان MAC في DHCPv4 ويظهر في جدول الربط. | [4.4](04-infrastructure-services.md#topic-4.4) |
| Dynamic neighbor (BGP) | — | قبول جلسات BGP من أي عنوان ضمن نطاق محدد بالأمر bgp listen range دون تعريف كل جار، ويناسب محور DMVPN. | [2.3.d](02-vpn-technologies.md#topic-2.3.d) |
| Dynamic NHRP entry | — | إدخال في جدول NHRP تعلّمه المحور من تسجيل فرع أو تعلمه الفرع من رد حل؛ يقابله الإدخال الثابت. | [2.3.b](02-vpn-technologies.md#topic-2.3.b) |

### E

| المصطلح (English) | الاختصار | المعنى بالعربية | انظر القسم |
|---|---|---|---|
| E1 / E2 external route | O E1 / O E2 | نوعا المسارات الخارجية في OSPF: E2 مقياسه ثابت كما أدخله ASBR (الافتراضي)، وE1 يضاف إليه تكلفة الوصول الداخلية؛ وE1 يفضل على E2 دائماً. | [1.4](01-layer3-technologies.md#topic-1.4)، [1.10.d](01-layer3-technologies.md#topic-1.10.d) |
| eBGP | External BGP | جلسة BGP بين نظامين مستقلين مختلفين؛ مسافتها الإدارية 20، وTTL حزمها 1 افتراضياً. | [1.11.b](01-layer3-technologies.md#topic-1.11.b) |
| eBGP multihop | — | السماح لجلسة eBGP بأكثر من قفزة واحدة، مثل الجلسة بين عناوين Loopback، بالأمر ebgp-multihop. | [1.11.b](01-layer3-technologies.md#topic-1.11.b) |
| ECMP | Equal-Cost Multi-Path | تثبيت عدة مسارات متساوية التكلفة للوجهة وتوزيع الحمل عليها؛ العدد يضبطه maximum-paths. | [1.10.d](01-layer3-technologies.md#topic-1.10.d)، [1.9.e](01-layer3-technologies.md#topic-1.9.e) |
| Egress LER | — | راوتر الحافة الذي تخرج منه الحزمة من شبكة MPLS بعد إزالة الملصق. | [2.1](02-vpn-technologies.md#topic-2.1) |
| EIGRP | Enhanced Interior Gateway Routing Protocol | بروتوكول توجيه داخلي من Cisco من نوع Distance-vector متقدم يعتمد على DUAL وRTP، ومسافته الإدارية 90 للداخلي و170 للخارجي. | [1.9.a](01-layer3-technologies.md#topic-1.9.a) |
| EIGRP named mode | — | طريقة إعداد EIGRP الحديثة باسم عملية تحتوي عائلات عناوين IPv4 وIPv6 وVRF، وتجمع كل الإعدادات تحت router eigrp وتدعم المقاييس الواسعة. | [1.9.a](01-layer3-technologies.md#topic-1.9.a) |
| engineID | — | معرف فريد لمحرك SNMPv3 يدخل في توليد المفاتيح المحلية للمستخدم؛ تغييره يبطل كلمات مرور المستخدمين. | [4.2](04-infrastructure-services.md#topic-4.2) |
| Equal-cost load balancing | — | توزيع الحركة على مسارات متساوية المقياس؛ الافتراضي في EIGRP أربعة مسارات. | [1.9.e](01-layer3-technologies.md#topic-1.9.e) |
| ESP | Encapsulating Security Payload | بروتوكول IPsec رقمه 50 يوفر التشفير والسلامة، وهو المستخدم في حماية DMVPN. | [2.3.c](02-vpn-technologies.md#topic-2.3.c) |
| Established | — | الحالة النهائية السليمة لجلسة BGP، يتبادل فيها الجاران التحديثات؛ تظهر في الملخص بعدد البادئات المستلمة بدل اسم الحالة. | [1.11.b](01-layer3-technologies.md#topic-1.11.b) |
| EXEC authorization | — | تفويض بدء جلسة الأوامر وتحديد مستوى الصلاحية من الخادم؛ غيابه يجعل المستخدم يدخل بمستوى 1. | [3.1](03-infrastructure-security.md#topic-3.1) |
| exec-timeout | — | مدة الخمول قبل قطع جلسة الخط تلقائياً؛ القيمة 0 0 تعطله، وقد تبقى معها جلسات معلقة تشغل خطوط VTY. | [4.1.a](04-infrastructure-services.md#topic-4.1.a) |
| Export / Import RT | — | قيم Route Target التي يضيفها PE إلى مسارات VRF عند تصديرها إلى MP-BGP، والقيم التي يستورد بها المسارات إلى VRF. | [2.2](02-vpn-technologies.md#topic-2.2) |
| Export (NetFlow) | — | إرسال سجلات التدفق المنتهية من الذاكرة إلى المجمّع عبر UDP. | [4.6](04-infrastructure-services.md#topic-4.6) |
| EXSTART / EXCHANGE | — | حالتا OSPF لتبادل وصف قاعدة البيانات؛ التوقف فيهما يدل غالباً على عدم تطابق MTU أو تكرار Router ID. | [1.10.b](01-layer3-technologies.md#topic-1.10.b) |
| Extended ACL | — | قائمة بأرقام 100–199 و2000–2699 أو باسم، تطابق المصدر والوجهة والبروتوكول والمنافذ، وتوضع قرب المصدر. | [3.2.a](03-infrastructure-security.md#topic-3.2.a) |
| Extended community | — | سمة BGP بطول 64 بت تحمل Route Target وغيره في L3VPN؛ لا تُرسل إلا بـ send-community extended. | [2.2](02-vpn-technologies.md#topic-2.2) |
| External route (EIGRP) | D EX | مسار دخل EIGRP بإعادة التوزيع؛ مسافته 170 ويحمل بيانات المصدر الأصلي والوسم. | [1.4](01-layer3-technologies.md#topic-1.4)، [1.3](01-layer3-technologies.md#topic-1.3) |

### F

| المصطلح (English) | الاختصار | المعنى بالعربية | انظر القسم |
|---|---|---|---|
| Facility (syslog) | — | حقل في رسائل Syslog يحدد مصدرها العام، ويستخدمه الخادم لفرز الرسائل؛ الافتراضي في IOS local7. | [4.3](04-infrastructure-services.md#topic-4.3) |
| Fallback (AAA) | — | الانتقال إلى الطريقة التالية في قائمة الطرق عند خطأ ERROR فقط، أي عدم رد الخادم؛ أما رفض الخادم FAIL فنهائي. | [3.1](03-infrastructure-security.md#topic-3.1) |
| Feasibility Condition | FC | شرط EIGRP لقبول مسار بديل خالٍ من الحلقات: أن تكون المسافة المعلنة من الجار أقل تماماً من المسافة الممكنة الحالية. | [1.9.c](01-layer3-technologies.md#topic-1.9.c)، [1.3](01-layer3-technologies.md#topic-1.3) |
| Feasible Distance | FD | أقل مقياس كلي معروف إلى الوجهة عبر الخلف، ويُحسب بإضافة تكلفة الوصول إلى الجار إلى المسافة المعلنة. | [1.9.c](01-layer3-technologies.md#topic-1.9.c) |
| Feasible Successor | FS | جار يحقق شرط الإمكانية فيُحفظ كمسار احتياطي جاهز يُنتقل إليه فوراً دون استعلامات عند سقوط الخلف. | [1.9.c](01-layer3-technologies.md#topic-1.9.c) |
| FEC | Forwarding Equivalence Class | مجموعة الحزم التي تُعامل بالطريقة نفسها في MPLS وتأخذ الملصق نفسه، وغالباً تعني بادئة IP واحدة. | [2.1](02-vpn-technologies.md#topic-2.1) |
| FIB | Forwarding Information Base | جدول التمرير الذي يبنيه CEF من جدول التوجيه؛ لكل VRF جدول FIB مستقل، وعليه يعتمد uRPF في فحص المصدر. | [1.7](01-layer3-technologies.md#topic-1.7)، [3.2.c](03-infrastructure-security.md#topic-3.2.c) |
| Filter list (BGP) | — | تطبيق AS-path access list على جار BGP بالأمر neighbor filter-list. | [1.11.e](01-layer3-technologies.md#topic-1.11.e) |
| Filter list (OSPF area) | — | فلترة LSA من النوع 3 على ABR بالأمر area filter-list prefix. | [1.3](01-layer3-technologies.md#topic-1.3)، [1.10.d](01-layer3-technologies.md#topic-1.10.d) |
| First hop | — | الرابط الأول بين المضيف والشبكة، حيث تحدث هجمات انتحال RA وND وDHCPv6. | [3.4](03-infrastructure-security.md#topic-3.4) |
| Flapping | — | تذبذب حالة جار أو مسار أو كائن تتبع بين الصعود والهبوط بسرعة، يُعالج بالتأخير والتخميد. | [1.8](01-layer3-technologies.md#topic-1.8)، [4.5](04-infrastructure-services.md#topic-4.5) |
| Flexible NetFlow | FNF | الإطار الحديث لـ NetFlow في IOS XE، يعرّف المستخدم فيه حقول المفتاح والجمع بنفسه عبر flow record وflow exporter وflow monitor. | [4.6](04-infrastructure-services.md#topic-4.6) |
| Floating static route | — | مسار ثابت بمسافة إدارية أعلى من البروتوكول الديناميكي، يبقى مخفياً حتى يختفي المسار الأساسي. | [1.1](01-layer3-technologies.md#topic-1.1)، [4.5](04-infrastructure-services.md#topic-4.5) |
| Flow | — | مجموعة حزم تشترك في حقول المفتاح نفسها، مثل المصدر والوجهة والمنافذ والبروتوكول والواجهة الداخلة. | [4.6](04-infrastructure-services.md#topic-4.6) |
| Flow cache | — | ذاكرة الجهاز التي تُجمع فيها إحصاءات التدفقات النشطة قبل تصديرها. | [4.6](04-infrastructure-services.md#topic-4.6) |
| Flow exporter | — | كائن FNF يحدد وجهة التصدير ومصدره ومنفذ UDP وصيغة التصدير. | [4.6](04-infrastructure-services.md#topic-4.6) |
| Flow monitor | — | كائن FNF يربط سجل التدفق بالمصدِّر ومؤقتات الذاكرة، ويُطبق على الواجهة بالاتجاه. | [4.6](04-infrastructure-services.md#topic-4.6) |
| Flow record | — | كائن FNF يعرّف حقول المفتاح match وحقول الجمع collect. | [4.6](04-infrastructure-services.md#topic-4.6) |
| Forwarding address | FA | حقل في LSA الخارجية يحدد العنوان الذي تُرسل إليه الحركة إن لم يكن ASBR نفسه؛ القيمة 0.0.0.0 تعني ASBR. | [1.4](01-layer3-technologies.md#topic-1.4)، [1.10.d](01-layer3-technologies.md#topic-1.10.d) |
| Forward metric | — | تكلفة الوصول من الراوتر إلى ASBR، تُستخدم لكسر التعادل بين مسارات E2 متساوية المقياس. | [1.10.d](01-layer3-technologies.md#topic-1.10.d) |
| FTP | File Transfer Protocol | بروتوكول نقل ملفات فوق TCP 21 للتحكم مع قناة بيانات منفصلة، يدعم اسم المستخدم وكلمة المرور ويناسب الملفات الكبيرة أكثر من TFTP. | [4.1.c](04-infrastructure-services.md#topic-4.1.c) |
| Full mesh (iBGP) | — | اشتراط أن يكون كل راوتر iBGP جاراً لكل الآخرين لأن المسار المتعلم من iBGP لا يُعلن لجار iBGP آخر؛ يحل محله عاكس المسارات. | [1.11.b](01-layer3-technologies.md#topic-1.11.b)، [1.11.d](01-layer3-technologies.md#topic-1.11.d) |
| FULL state | — | الحالة النهائية لجوار OSPF بعد تزامن قاعدتي البيانات. | [1.10.b](01-layer3-technologies.md#topic-1.10.b) |

### G

| المصطلح (English) | الاختصار | المعنى بالعربية | انظر القسم |
|---|---|---|---|
| ge / le | — | معاملان في prefix-list يحددان أقل وأكبر طول بادئة مقبول ضمن النطاق، مثل 10.0.0.0/8 le 24. | [1.2](01-layer3-technologies.md#topic-1.2)، [1.11.e](01-layer3-technologies.md#topic-1.11.e) |
| giaddr | Gateway IP address | حقل في رسالة DHCP يضع فيه المرحِّل عنوان الواجهة المستقبِلة، فيختار الخادم المجمّع المطابق ويرد إليه. | [4.4](04-infrastructure-services.md#topic-4.4) |
| Global routing table | — | جدول التوجيه الافتراضي الذي لا ينتمي إلى أي VRF. | [1.7](01-layer3-technologies.md#topic-1.7) |
| GRE | Generic Routing Encapsulation | بروتوكول نفق رقمه 47 يغلف أي بروتوكول داخل IP، ويضيف 24 بايت على الأقل؛ يحمل البث المتعدد فيمكن تشغيل بروتوكولات التوجيه فوقه. | [2.3.a](02-vpn-technologies.md#topic-2.3.a) |
| Group (SNMPv3) | — | مجموعة تحدد مستوى الأمان والعروض المسموح بها للقراءة والكتابة والإشعار، ويرتبط بها المستخدمون. | [4.2](04-infrastructure-services.md#topic-4.2) |

### H

| المصطلح (English) | الاختصار | المعنى بالعربية | انظر القسم |
|---|---|---|---|
| Hair-pinning | — | مرور الحركة بين فرعين عبر المحور دخولاً وخروجاً من الواجهة نفسها قبل بناء النفق المباشر. | [2.3.e](02-vpn-technologies.md#topic-2.3.e) |
| Hard reset (BGP) | — | إسقاط جلسة BGP بالكامل وإعادة بنائها بالأمر clear ip bgp دون soft، مما يقطع الحركة. | [1.11.b](01-layer3-technologies.md#topic-1.11.b) |
| Health score | — | رقم من 1 إلى 10 يلخص حالة جهاز أو عميل أو الشبكة في Catalyst Center؛ يصنف جيد ومقبول وضعيف. | [4.7](04-infrastructure-services.md#topic-4.7) |
| Hello | — | رسالة دورية لاكتشاف الجيران والحفاظ على الجوار في EIGRP وOSPF وLDP. | [1.9.b](01-layer3-technologies.md#topic-1.9.b)، [1.10.b](01-layer3-technologies.md#topic-1.10.b) |
| HMAC-SHA-256 | — | دالة بصمة بمفتاح أقوى من MD5؛ يدعمها EIGRP بالوضع المسمى (authentication mode hmac-sha-256 بكلمة مرور تحت af-interface)، وOSPFv2 بسلسلة مفاتيح فيها cryptographic-algorithm hmac-sha-256. | [1.9.b](01-layer3-technologies.md#topic-1.9.b)، [1.10.b](01-layer3-technologies.md#topic-1.10.b) |
| Holddown | — | آلية تمنع قبول معلومات أسوأ عن مسار سقط حديثاً لفترة، لمنع الحلقات في بروتوكولات Distance-vector. | [1.3](01-layer3-technologies.md#topic-1.3) |
| Hold time (BGP) | — | المدة التي ينتظرها BGP دون Keepalive أو Update قبل إسقاط الجلسة؛ الافتراضي 180 ثانية مع Keepalive كل 60، ويُعتمد الأقل بين الطرفين. | [1.11.b](01-layer3-technologies.md#topic-1.11.b) |
| Hold time (EIGRP) | — | مدة انتظار Hello قبل إسقاط جار EIGRP؛ الافتراضي ثلاثة أضعاف Hello أي 15 ثانية على معظم الواجهات. | [1.9.b](01-layer3-technologies.md#topic-1.9.b) |
| Holdtime (NHRP) | — | مدة صلاحية إدخال NHRP المعلن؛ يجدد الفرع تسجيله كل ثلث هذه المدة. | [2.3.b](02-vpn-technologies.md#topic-2.3.b) |
| Hop count (EIGRP) | — | عدد القفزات المحمول في المقياس المتجه لـ EIGRP، وحده الأقصى الافتراضي 100. | [1.9.f](01-layer3-technologies.md#topic-1.9.f) |
| HTTP / HTTPS server | — | خادم الويب في IOS لإدارة الجهاز؛ HTTP غير مشفر ويُعطل، وHTTPS يعمل على TCP 443 بشهادة TLS. | [4.1.b](04-infrastructure-services.md#topic-4.1.b) |
| Hub-and-spoke | — | طوبولوجيا يتصل فيها كل فرع بالمحور فقط، وتظهر فيها مشكلات split horizon واستعلامات EIGRP. | [1.3](01-layer3-technologies.md#topic-1.3)، [1.9.d](01-layer3-technologies.md#topic-1.9.d)، [2.3.d](02-vpn-technologies.md#topic-2.3.d) |

### I

| المصطلح (English) | الاختصار | المعنى بالعربية | انظر القسم |
|---|---|---|---|
| iBGP | Internal BGP | جلسة BGP داخل النظام المستقل نفسه؛ مسافتها 200 ولا تغير NEXT_HOP افتراضياً. | [1.11.b](01-layer3-technologies.md#topic-1.11.b) |
| iBGP split horizon | — | قاعدة تمنع إعلان مسار تعلمه الراوتر من جار iBGP إلى جار iBGP آخر. | [1.11.b](01-layer3-technologies.md#topic-1.11.b)، [1.11.d](01-layer3-technologies.md#topic-1.11.d) |
| ICV | Integrity Check Value | قيمة التحقق من السلامة في نهاية حزمة ESP. | [2.3.c](02-vpn-technologies.md#topic-2.3.c) |
| Idle state | — | الحالة الأولى لـ BGP وحالة العودة بعد الأخطاء. | [1.11.b](01-layer3-technologies.md#topic-1.11.b) |
| IKE | Internet Key Exchange | بروتوكول تفاوض مفاتيح IPsec عبر UDP 500 (و4500 مع NAT-T)؛ الإصدار الأول يبني ISAKMP SA في المرحلة الأولى ثم IPsec SAs في Quick mode، والثاني IKEv2 أبسط وأحدث. | [2.3.c](02-vpn-technologies.md#topic-2.3.c) |
| Implicit deny | — | الرفض الضمني في نهاية كل ACL وroute-map وprefix-list لما لم يطابق أي قاعدة. | [1.2](01-layer3-technologies.md#topic-1.2)، [3.2.a](03-infrastructure-security.md#topic-3.2.a) |
| Implicit null | label 3 | الملصق الذي يعلنه راوتر الخروج ليطلب من الراوتر قبله إزالة الملصق. | [2.1](02-vpn-technologies.md#topic-2.1) |
| Incomplete (NHRP) | — | إدخال NHRP لم يكتمل حله بعد؛ بقاؤه يدل على فشل الحل أو IPsec. | [2.3.b](02-vpn-technologies.md#topic-2.3.b)، [2.3.e](02-vpn-technologies.md#topic-2.3.e) |
| Ingress LER | — | راوتر الحافة الذي يضيف الملصق عند دخول الحزمة شبكة MPLS. | [2.1](02-vpn-technologies.md#topic-2.1) |
| INIT state | — | حالة OSPF يصل فيها Hello الجار لكنه لا يرى معرّفنا؛ تدل غالباً على اتجاه واحد. | [1.10.b](01-layer3-technologies.md#topic-1.10.b) |
| Instance ID (OSPFv3) | — | رقم في رأس OSPFv3 يميز العمليات على الرابط نفسه؛ نطاق IPv6 من 0 إلى 31 وIPv4 من 64 إلى 95. | [1.10.a](01-layer3-technologies.md#topic-1.10.a) |
| Intelligent Capture | — | ميزة في Catalyst Center لالتقاط حزم العملاء اللاسلكيين وبيانات الترددات من نقاط الوصول. | [4.7](04-infrastructure-services.md#topic-4.7) |
| Inter-area route | O IA | مسار OSPF من منطقة أخرى تعلن عنه LSA من النوع 3، ويأتي بعد المسار الداخلي في التفضيل. | [1.10.d](01-layer3-technologies.md#topic-1.10.d) |
| Internal router | — | راوتر OSPF كل واجهاته في منطقة واحدة. | [1.10.c](01-layer3-technologies.md#topic-1.10.c) |
| Intra-area route | O | مسار OSPF داخل المنطقة نفسها، يُفضل دائماً على المسار بين المناطق والخارجي. | [1.10.d](01-layer3-technologies.md#topic-1.10.d) |
| Inventory | — | قائمة الأجهزة المُدارة في Catalyst Center وحالة إمكانية الوصول والجمع لكل جهاز. | [4.7](04-infrastructure-services.md#topic-4.7) |
| IPsec | — | مجموعة بروتوكولات لحماية حركة IP بالتشفير والمصادقة والسلامة؛ في DMVPN تحمي حزم GRE. | [2.3.c](02-vpn-technologies.md#topic-2.3.c) |
| IPsec profile | — | ملف يجمع مجموعة التحويل وخيارات IKE ويُربط بالنفق بالأمر tunnel protection ipsec profile. | [2.3.c](02-vpn-technologies.md#topic-2.3.c) |
| IP SLA | IP Service Level Agreement | ميزة IOS ترسل حزم اختبار مصطنعة لقياس الاتصال والتأخير والتذبذب والفقد، وترتبط بكائنات التتبع لتغيير التوجيه. | [4.5](04-infrastructure-services.md#topic-4.5) |
| IP SLA responder | — | مكوّن على الجهاز البعيد يرد على اختبارات مثل udp-jitter ويضيف الطوابع الزمنية لدقة القياس. | [4.5](04-infrastructure-services.md#topic-4.5) |
| IPv6 First Hop Security | FHS | مجموعة ميزات على السويتش تحمي الرابط الأول في IPv6: RA Guard وDHCPv6 Guard وجدول الربط وND Inspection وSource Guard. | [3.4](03-infrastructure-security.md#topic-3.4) |
| IPv6 traffic filter | — | قائمة IPv6 مطبقة على الواجهة بالأمر ipv6 traffic-filter، وتنتهي بقواعد ضمنية تسمح بـ NA وNS ثم ترفض الباقي. | [3.2.b](03-infrastructure-security.md#topic-3.2.b) |
| ISAKMP SA | — | ارتباط الأمان الناتج عن المرحلة الأولى من IKEv1، وحالته السليمة QM_IDLE. | [2.3.c](02-vpn-technologies.md#topic-2.3.c) |
| Issues | — | المشكلات التي يكتشفها Catalyst Center مع أولويتها وأثرها وخطوات الحل المقترحة. | [4.7](04-infrastructure-services.md#topic-4.7) |

### J

| المصطلح (English) | الاختصار | المعنى بالعربية | انظر القسم |
|---|---|---|---|
| Jitter | — | التباين في زمن وصول الحزم المتتالية، مهم للصوت والفيديو ويقاس بعملية udp-jitter. | [4.5](04-infrastructure-services.md#topic-4.5) |

### K

| المصطلح (English) | الاختصار | المعنى بالعربية | انظر القسم |
|---|---|---|---|
| Keepalive (BGP) | — | رسالة BGP تُرسل كل ثلث Hold time افتراضياً للإبقاء على الجلسة. | [1.11.b](01-layer3-technologies.md#topic-1.11.b) |
| Key chain | — | سلسلة مفاتيح مرقمة لها نصوص ومدد صلاحية للإرسال والقبول، تستخدمها مصادقة EIGRP وOSPF. | [1.9.b](01-layer3-technologies.md#topic-1.9.b)، [1.10.b](01-layer3-technologies.md#topic-1.10.b) |
| Key fields | — | حقول NetFlow التي تحدد هوية التدفق، فتغير أي منها يعني تدفقاً جديداً. | [4.6](04-infrastructure-services.md#topic-4.6) |
| Key ID | — | رقم المفتاح المرسل مع البصمة؛ يجب أن يتطابق رقم المفتاح ونصه بين الجيران. | [1.10.b](01-layer3-technologies.md#topic-1.10.b)، [1.9.b](01-layer3-technologies.md#topic-1.9.b) |
| K values | — | معاملات EIGRP التي تحدد وزن عرض النطاق والحمل والتأخير والموثوقية في المقياس؛ الافتراضي K1=K3=1 والباقي صفر، ويجب أن تتطابق بين الجيران. | [1.9.f](01-layer3-technologies.md#topic-1.9.f)، [1.9.b](01-layer3-technologies.md#topic-1.9.b) |

### L

| المصطلح (English) | الاختصار | المعنى بالعربية | انظر القسم |
|---|---|---|---|
| Label | — | رقم بطول 20 بت داخل رأس MPLS يُمرر الحزمة على أساسه بدل عنوان IP. | [2.1](02-vpn-technologies.md#topic-2.1) |
| LDP | Label Distribution Protocol | بروتوكول توزيع الملصقات بين راوترات MPLS؛ يكتشف الجيران عبر UDP 646 ويبني الجلسة عبر TCP 646. | [2.1](02-vpn-technologies.md#topic-2.1) |
| LDP router ID | — | معرف LDP المأخوذ غالباً من Loopback، ويجب أن يكون قابلاً للوصول لأنه عنوان النقل افتراضياً. | [2.1](02-vpn-technologies.md#topic-2.1) |
| Leak map | — | route-map تسمح لراوتر EIGRP من نوع Stub بإعلان مسارات معينة لا تسمح بها خيارات stub. | [1.9.d](01-layer3-technologies.md#topic-1.9.d) |
| LER | Label Edge Router | راوتر على حافة شبكة MPLS يضيف الملصقات أو يزيلها. | [2.1](02-vpn-technologies.md#topic-2.1) |
| LFIB | Label Forwarding Information Base | جدول تمرير الملصقات يحدد لكل ملصق داخل العملية والملصق الخارج والواجهة. | [2.1](02-vpn-technologies.md#topic-2.1) |
| LIB | Label Information Base | جدول كل الملصقات المحلية والمتعلمة من جيران LDP. | [2.1](02-vpn-technologies.md#topic-2.1) |
| Liberal retention | — | احتفاظ LDP بكل الملصقات المتعلمة حتى من غير القفزة التالية، لتقارب أسرع. | [2.1](02-vpn-technologies.md#topic-2.1) |
| Line | — | نقطة دخول للإدارة في IOS: الكونسول وAUX وخطوط VTY الافتراضية. | [4.1.a](04-infrastructure-services.md#topic-4.1.a) |
| Link-local address | — | عنوان IPv6 يبدأ بـ FE80::/10 صالح على الرابط فقط، وتستخدمه EIGRP لـ IPv6 وOSPFv3 مصدراً وعنواناً تالياً. | [1.9.a](01-layer3-technologies.md#topic-1.9.a)، [1.10.a](01-layer3-technologies.md#topic-1.10.a) |
| Load (EIGRP) | — | حمل الواجهة من 1 إلى 255، لا يدخل المقياس افتراضياً لأن K2 صفر. | [1.9.f](01-layer3-technologies.md#topic-1.9.f) |
| Local database (AAA) | — | حسابات المستخدمين المحفوظة على الجهاز، وتُستخدم طريقة احتياطية عند تعذر الخوادم. | [3.1](03-infrastructure-security.md#topic-3.1) |
| Local preference | LOCAL_PREF | سمة BGP تُتبادل داخل النظام المستقل فقط؛ الأعلى يفضل، والافتراضي 100، وهي الأداة الأساسية لاختيار نقطة الخروج. | [1.11.c](01-layer3-technologies.md#topic-1.11.c)، [1.11.e](01-layer3-technologies.md#topic-1.11.e) |
| Logging severity | — | مستويات رسائل Syslog من 0 الطوارئ إلى 7 التصحيح؛ اختيار مستوى يرسل الرسائل بذلك المستوى وما هو أخطر. | [4.3](04-infrastructure-services.md#topic-4.3) |
| Longest prefix match | — | قاعدة التمرير الأولى: البادئة الأطول المطابقة تفوز قبل المسافة الإدارية والمقياس. | [1.1](01-layer3-technologies.md#topic-1.1) |
| Loop prevention | — | مجموع الآليات التي تمنع الحلقات: الفلترة والوسوم وsplit horizon وتسميم المسارات وشرط الإمكانية وAS_PATH. | [1.3](01-layer3-technologies.md#topic-1.3) |
| Loose mode (uRPF) | — | نمط uRPF يكفي فيه وجود أي مسار إلى المصدر، ويناسب التوجيه غير المتماثل. | [3.2.c](03-infrastructure-security.md#topic-3.2.c) |
| LSA | Link-State Advertisement | وحدة المعلومات في OSPF؛ من أنواعها: 1 الراوتر، 2 الشبكة، 3 الملخص، 4 ملخص ASBR، 5 الخارجي، 7 الخارجي في NSSA. | [1.10.c](01-layer3-technologies.md#topic-1.10.c) |
| LSP | Label Switched Path | المسار أحادي الاتجاه الذي تسلكه الحزم الموسومة من LER الدخول إلى LER الخروج. | [2.1](02-vpn-technologies.md#topic-2.1) |
| LSR | Label Switching Router | أي راوتر يمرر الحزم بالملصقات في شبكة MPLS، ويسمى P في قلب المزود. | [2.1](02-vpn-technologies.md#topic-2.1) |

### M

| المصطلح (English) | الاختصار | المعنى بالعربية | انظر القسم |
|---|---|---|---|
| Management plane | — | الجزء الخاص بإدارة الجهاز: SSH وSNMP وSyslog وNTP وغيرها. | [3.3](03-infrastructure-security.md#topic-3.3) |
| Manual summarization | — | تلخيص يحدده المهندس على واجهة أو ABR أو ASBR لتقليل حجم الجداول ونطاق الاستعلامات. | [1.5](01-layer3-technologies.md#topic-1.5) |
| maximum-paths | — | العدد الأقصى للمسارات المتساوية أو المقبولة التي يثبتها البروتوكول في جدول التوجيه. | [1.9.e](01-layer3-technologies.md#topic-1.9.e)، [1.10.d](01-layer3-technologies.md#topic-1.10.d)، [1.11.c](01-layer3-technologies.md#topic-1.11.c) |
| maximum-prefix | — | حد أقصى لعدد البادئات المقبولة من جار BGP، يحمي الراوتر من تسرب جدول كامل. | [1.11.e](01-layer3-technologies.md#topic-1.11.e) |
| MD5 | — | دالة تجزئة قديمة ما زالت تستخدم في مصادقة EIGRP وOSPF وكلمة مرور TCP في BGP. | [1.9.b](01-layer3-technologies.md#topic-1.9.b)، [1.10.b](01-layer3-technologies.md#topic-1.10.b)، [1.11.b](01-layer3-technologies.md#topic-1.11.b) |
| MED | Multi-Exit Discriminator | سمة BGP اختيارية غير عابرة يقترح بها نظام على جاره مدخلاً مفضلاً؛ الأقل يفضل ولا تُقارن افتراضياً إلا من النظام المجاور نفسه. | [1.11.c](01-layer3-technologies.md#topic-1.11.c)، [1.11.e](01-layer3-technologies.md#topic-1.11.e) |
| Method list | — | قائمة طرق مرتبة في AAA مثل group TAC-GRP ثم local؛ تُسمى أو تكون default وتُربط بالخطوط. | [3.1](03-infrastructure-security.md#topic-3.1) |
| Metric | — | القيمة التي يقارن بها البروتوكول بين مسارات الوجهة نفسها؛ لا تقارن بين بروتوكولات مختلفة. | [1.1](01-layer3-technologies.md#topic-1.1)، [1.9.f](01-layer3-technologies.md#topic-1.9.f) |
| Metric type | — | في OSPF تحديد نوع المسار الخارجي E1 أو E2 عند إعادة التوزيع بـ metric-type. | [1.4](01-layer3-technologies.md#topic-1.4)، [1.2](01-layer3-technologies.md#topic-1.2) |
| mGRE | Multipoint GRE | واجهة نفق واحدة دون وجهة ثابتة تخدم عدة نهايات، وتعتمد على NHRP لمعرفة عنوان الشبكة الفعلي لكل نهاية. | [2.3.a](02-vpn-technologies.md#topic-2.3.a) |
| MIB | Management Information Base | قاعدة كائنات مرتبة شجرياً يقرأها SNMP ويكتبها. | [4.2](04-infrastructure-services.md#topic-4.2) |
| Mnemonic | — | الجزء الوصفي في رسالة IOS مثل ADJCHG في %OSPF-5-ADJCHG. | [4.3](04-infrastructure-services.md#topic-4.3) |
| Monitor logging | — | إرسال رسائل السجل إلى جلسات VTY، ويحتاج terminal monitor في كل جلسة. | [4.3](04-infrastructure-services.md#topic-4.3) |
| MOS | Mean Opinion Score | تقدير لجودة الصوت من 1 إلى 5 تحسبه عملية udp-jitter مع codec. | [4.5](04-infrastructure-services.md#topic-4.5) |
| MP-BGP | Multiprotocol BGP | امتداد BGP وفق RFC 4760 لحمل عائلات عناوين متعددة مثل IPv6 وVPNv4. | [2.2](02-vpn-technologies.md#topic-2.2)، [1.11.a](01-layer3-technologies.md#topic-1.11.a) |
| MPLS | Multiprotocol Label Switching | تقنية تمرير بالملصقات القصيرة بدل البحث عن IP في كل قفزة، تُستخدم لـ L3VPN وهندسة الحركة. | [2.1](02-vpn-technologies.md#topic-2.1) |
| MPLS L3VPN | — | خدمة يقدمها المزود لعزل شبكات العملاء على الطبقة الثالثة باستخدام VRF وRD وRT وMP-BGP وملصقين. | [2.2](02-vpn-technologies.md#topic-2.2) |
| MP_REACH_NLRI | — | سمة MP-BGP تحمل البادئات والعنوان التالي لعائلات غير IPv4 Unicast. | [1.11.a](01-layer3-technologies.md#topic-1.11.a) |
| MSS adjust | — | تعديل قيمة TCP MSS في حزم SYN العابرة للنفق بالأمر ip tcp adjust-mss لتجنب التجزئة. | [2.3.a](02-vpn-technologies.md#topic-2.3.a) |
| MTU mismatch | — | اختلاف MTU بين جاري OSPF يبقيهما في EXSTART أو EXCHANGE. | [1.10.b](01-layer3-technologies.md#topic-1.10.b) |
| Multicast mapping (NHRP) | — | تحديد النهايات التي تُنسخ إليها حزم البث المتعدد على mGRE؛ على المحور ديناميكياً. | [2.3.b](02-vpn-technologies.md#topic-2.3.b)، [2.3.d](02-vpn-technologies.md#topic-2.3.d) |

### N

| المصطلح (English) | الاختصار | المعنى بالعربية | انظر القسم |
|---|---|---|---|
| NA | Neighbor Advertisement | رسالة ICMPv6 ترد على NS أو تعلن تغير عنوان الطبقة الثانية. | [3.2.b](03-infrastructure-security.md#topic-3.2.b)، [3.4](03-infrastructure-security.md#topic-3.4) |
| Named ACL | — | قائمة تحكم باسم بدل رقم، تسمح بإدراج القواعد وحذفها بأرقام التسلسل. | [3.2.a](03-infrastructure-security.md#topic-3.2.a) |
| NAT-T | NAT Traversal | تغليف ESP داخل UDP 4500 عند اكتشاف NAT بين طرفي IPsec. | [2.3.c](02-vpn-technologies.md#topic-2.3.c) |
| NBMA | Non-Broadcast Multi-Access | شبكة متعددة الوصول لا تدعم البث؛ في DMVPN يعني عنوان NBMA العنوان الفعلي على الشبكة الحاملة. | [1.10.c](01-layer3-technologies.md#topic-1.10.c)، [2.3.b](02-vpn-technologies.md#topic-2.3.b) |
| ND Inspection | — | فحص رسائل NS وNA مقابل جدول الربط ورفض المنتحلة منها. | [3.4](03-infrastructure-security.md#topic-3.4) |
| NDP | Neighbor Discovery Protocol | بروتوكول IPv6 لاكتشاف الجيران والراوترات وحل العناوين عبر رسائل ICMPv6. | [3.2.b](03-infrastructure-security.md#topic-3.2.b)، [3.4](03-infrastructure-security.md#topic-3.4) |
| NetFlow | — | تقنية Cisco لجمع إحصاءات التدفقات وتصديرها لمعرفة من يتحدث مع من وبكم. | [4.6](04-infrastructure-services.md#topic-4.6) |
| NetFlow v5 | — | صيغة تصدير ثابتة الحقول لـ IPv4 فقط. | [4.6](04-infrastructure-services.md#topic-4.6) |
| NetFlow v9 | — | صيغة تصدير بالقوالب وفق RFC 3954، تدعم IPv6 وحقولاً مرنة. | [4.6](04-infrastructure-services.md#topic-4.6) |
| Network health | — | درجة صحة الشبكة الإجمالية في Catalyst Center. | [4.7](04-infrastructure-services.md#topic-4.7) |
| Network type (OSPF) | — | سلوك OSPF على الواجهة: Broadcast وPoint-to-point وNBMA وPoint-to-multipoint؛ عدم التطابق يمنع التوجيه. | [1.10.c](01-layer3-technologies.md#topic-1.10.c) |
| Next hop (BGP) | NEXT_HOP | سمة BGP إلزامية؛ يجب أن يكون لها مسار في جدول التوجيه وإلا كان المسار غير صالح. | [1.11.b](01-layer3-technologies.md#topic-1.11.b) |
| next-hop-self | — | جعل الراوتر يضع عنوانه كقفزة تالية عند الإعلان لجيران iBGP. | [1.11.b](01-layer3-technologies.md#topic-1.11.b) |
| NHC | Next Hop Client | الفرع في NHRP الذي يسجل عنوانه لدى الخادم. | [2.3.b](02-vpn-technologies.md#topic-2.3.b) |
| NHRP | Next Hop Resolution Protocol | بروتوكول يربط عنوان النفق بعنوان NBMA في DMVPN عبر التسجيل والحل. | [2.3.b](02-vpn-technologies.md#topic-2.3.b) |
| NHRP network-id | — | رقم محلي على واجهة النفق يحدد شبكة NHRP التي تنتمي إليها؛ لا يُرسل في الرسائل فلا يلزم تطابقه بين الأجهزة، لكن توحيده يسهل القراءة والتشخيص. | [2.3.b](02-vpn-technologies.md#topic-2.3.b) |
| NHRP redirect | — | رسالة يرسلها المحور إلى الفرع المرسل عند مرور حركة بين فرعين عبره. | [2.3.e](02-vpn-technologies.md#topic-2.3.e) |
| NHRP registration | — | طلب يرسله الفرع إلى المحور ليسجل عنوان نفقه وعنوانه الفعلي. | [2.3.b](02-vpn-technologies.md#topic-2.3.b) |
| NHRP resolution | — | طلب حل يرسله الفرع لمعرفة عنوان NBMA لوجهة أخرى. | [2.3.e](02-vpn-technologies.md#topic-2.3.e) |
| NHRP shortcut | — | تثبيت مسار NHRP المباشر في جدول التوجيه على الفرع. | [2.3.e](02-vpn-technologies.md#topic-2.3.e) |
| NHS | Next Hop Server | المحور الذي يخدم التسجيل والحل في NHRP. | [2.3.b](02-vpn-technologies.md#topic-2.3.b) |
| no-export | — | مجتمع BGP معروف يمنع إعلان المسار خارج النظام المستقل الذي استلمه. | [1.11.e](01-layer3-technologies.md#topic-1.11.e) |
| Nonbroadcast network type | NBMA | نوع شبكة OSPF يحتاج تعريف الجيران يدوياً وينتخب DR. | [1.10.c](01-layer3-technologies.md#topic-1.10.c) |
| Non-client | — | جار iBGP لعاكس المسارات ليس عميلاً له. | [1.11.d](01-layer3-technologies.md#topic-1.11.d) |
| Notification (BGP) | — | رسالة BGP تُرسل عند خطأ ثم تُغلق الجلسة. | [1.11.b](01-layer3-technologies.md#topic-1.11.b) |
| Notifications (SNMP) | Trap / Inform | رسائل يرسلها الوكيل إلى المدير؛ Trap دون تأكيد وInform بتأكيد. | [4.2](04-infrastructure-services.md#topic-4.2) |
| NS | Neighbor Solicitation | رسالة ICMPv6 لحل عنوان الطبقة الثانية وكشف تكرار العنوان. | [3.2.b](03-infrastructure-security.md#topic-3.2.b) |
| NSSA | Not-So-Stubby Area | منطقة OSPF تمنع LSA النوع 5 لكنها تسمح بإدخال خارجي محلي عبر LSA النوع 7. | [1.10.c](01-layer3-technologies.md#topic-1.10.c) |
| NTP | Network Time Protocol | مزامنة الوقت؛ ضرورية لقوائم الوقت وصلاحية المفاتيح والطوابع الزمنية. | [3.2.a](03-infrastructure-security.md#topic-3.2.a)، [4.3](04-infrastructure-services.md#topic-4.3) |
| Null0 | — | واجهة وهمية تسقط كل ما يُرسل إليها، تُستخدم لمسارات التلخيص والإسقاط. | [1.5](01-layer3-technologies.md#topic-1.5) |
| Null authentication | — | النوع 0 من مصادقة OSPFv2، أي عدم وجود مصادقة؛ إذا ضُبطت مصادقة على طرف واحد فقط رُفضت رسائل Hello وظهر في debug عدم تطابق نوع المصادقة. | [1.10.b](01-layer3-technologies.md#topic-1.10.b) |

### O

| المصطلح (English) | الاختصار | المعنى بالعربية | انظر القسم |
|---|---|---|---|
| Object tracking | — | كائن مرقم بالأمر track يتابع حالة شيء آخر، مثل إمكانية الوصول في عملية IP SLA أو حالة واجهة، ويعلنه Up أو Down؛ تعتمد عليه المسارات الثابتة وPBR وHSRP لتغيير السلوك تلقائياً. | [4.5](04-infrastructure-services.md#topic-4.5)، [1.6](01-layer3-technologies.md#topic-1.6) |
| Offset list | — | أداة تضيف قيمة ثابتة إلى مقياس المسارات المطابقة لقائمة ACL وارداً أو صادراً على واجهة معينة؛ تُستخدم في EIGRP لجعل مسار أقل تفضيلاً دون تغيير عرض النطاق أو التأخير. | [1.9.f](01-layer3-technologies.md#topic-1.9.f) |
| OID | Object Identifier | معرف رقمي منقط مثل 1.3.6.1.2.1.1.3.0 يحدد موضع كائن في شجرة MIB، ويطلبه مدير SNMP لقراءة قيمة معينة كمدة التشغيل. | [4.2](04-infrastructure-services.md#topic-4.2) |
| On-demand tunnel | — | نفق مباشر بين فرعين في DMVPN لا يُبنى إلا عند ظهور حركة بينهما، ويُزال بعد انتهاء صلاحية إدخال NHRP إذا توقفت الحركة. | [2.3.e](02-vpn-technologies.md#topic-2.3.e) |
| One-way delay | — | زمن انتقال الحزمة في اتجاه واحد؛ تقيسه عملية udp-jitter بدقة فقط إذا كانت ساعتا الطرفين متزامنتين عبر NTP. | [4.5](04-infrastructure-services.md#topic-4.5) |
| Open message | — | أول رسالة BGP بعد اكتمال TCP، تحمل رقم النظام المستقل وRouter ID وHold time والقدرات المدعومة؛ أي تعارض فيها يُرد عليه بـ Notification. | [1.11.a](01-layer3-technologies.md#topic-1.11.a)، [1.11.b](01-layer3-technologies.md#topic-1.11.b) |
| OpenSent / OpenConfirm | — | حالتا BGP بعد إرسال Open وانتظار Open الجار ثم انتظار أول Keepalive؛ التوقف بينهما مع رسالة خطأ يدل غالباً على رقم AS خاطئ أو مشكلة مصادقة. | [1.11.b](01-layer3-technologies.md#topic-1.11.b) |
| Optional transitive / non-transitive | — | تصنيف سمات BGP الاختيارية: العابرة مثل Community تُمرر حتى لو لم يفهمها الراوتر، وغير العابرة مثل MED لا تتجاوز النظام المجاور. | [1.11.c](01-layer3-technologies.md#topic-1.11.c) |
| ORIGIN | — | سمة BGP إلزامية تبين كيف دخل المسار: i من الأمر network، وe من EGP القديم، و? من إعادة التوزيع؛ وتُفضل بهذا الترتيب عند التعادل فيما قبلها. | [1.11.c](01-layer3-technologies.md#topic-1.11.c) |
| ORIGINATOR_ID | — | سمة يضيفها عاكس المسارات تحمل Router ID للراوتر الذي أدخل المسار إلى النظام، فيرفض ذلك الراوتر المسار إن عاد إليه. | [1.11.d](01-layer3-technologies.md#topic-1.11.d) |
| OSPF | Open Shortest Path First | بروتوكول توجيه داخلي من نوع حالة الوصلة يبني خريطة كاملة للمنطقة ويحسب أقصر المسارات بخوارزمية SPF، ومسافته الإدارية 110. | [1.10.a](01-layer3-technologies.md#topic-1.10.a)، [1.10.c](01-layer3-technologies.md#topic-1.10.c) |
| OSPFv3 | — | الإصدار الثالث من OSPF المصمم لـ IPv6 وفق RFC 5340، ويحمل IPv4 أيضاً بعائلات العناوين؛ يعمل فوق عناوين Link-local ويعتمد على IPsec أو ذيل المصادقة للحماية. | [1.10.a](01-layer3-technologies.md#topic-1.10.a) |
| Overlapping addresses | — | استخدام البادئات نفسها في أكثر من VRF على الراوتر نفسه دون تعارض، لأن لكل VRF جدول توجيه وFIB مستقلين. | [1.7](01-layer3-technologies.md#topic-1.7)، [2.2](02-vpn-technologies.md#topic-2.2) |
| Overlay | — | الشبكة المنطقية المبنية بالأنفاق، مثل شبكة 172.16.0.0/24 في DMVPN، فوق الشبكة الحاملة Underlay التي تنقل الحزم المغلفة. | [2.3.a](02-vpn-technologies.md#topic-2.3.a) |

### P

| المصطلح (English) | الاختصار | المعنى بالعربية | انظر القسم |
|---|---|---|---|
| Partial, bounded updates | — | سلوك EIGRP في إرسال التحديثات فقط عند التغيير، وفقط للمسارات المتأثرة، وفقط للجيران الذين يهمهم الأمر، بدل إرسال الجدول كاملاً دورياً. | [1.9.b](01-layer3-technologies.md#topic-1.9.b) |
| Passive interface | — | واجهة يعلن البروتوكول شبكتها لكنه لا يرسل عليها Hello، فلا يتكون عليها جوار؛ الخطأ الشائع جعل وصلة بين راوترين Passive. | [1.9.b](01-layer3-technologies.md#topic-1.9.b)، [1.10.a](01-layer3-technologies.md#topic-1.10.a) |
| Passive route | — | حالة المسار السليمة في جدول طوبولوجيا EIGRP، تعني أن الراوتر لا يحسب له شيئاً الآن. | [1.9.c](01-layer3-technologies.md#topic-1.9.c) |
| Path attributes | — | المعلومات المرافقة لكل بادئة في BGP، مثل AS_PATH وNEXT_HOP وLOCAL_PREF وMED وCommunity، وعليها يُبنى اختيار المسار والسياسة. | [1.11.c](01-layer3-technologies.md#topic-1.11.c) |
| Path manipulation | — | تغيير سمات BGP بالسياسة لتوجيه الحركة: Weight وLOCAL_PREF للخروج، وAS-path prepend وMED والمجتمعات للدخول. | [1.11.e](01-layer3-technologies.md#topic-1.11.e) |
| Path Trace | — | أداة في Catalyst Center ترسم المسار بين مصدر ووجهة عبر الأجهزة مع القوائم والواجهات على الطريق، لتحديد مكان الانقطاع. | [4.7](04-infrastructure-services.md#topic-4.7) |
| Path-vector | — | نوع بروتوكول BGP: يحمل لكل مسار قائمة الأنظمة المستقلة التي عبرها، ويستخدمها لمنع الحلقات بدل المقياس. | [1.11.b](01-layer3-technologies.md#topic-1.11.b) |
| PBR | Policy-Based Routing | توجيه الحزم بحسب معايير غير الوجهة، مثل المصدر أو البروتوكول أو الطول، باستخدام route-map مطبقة على الواجهة الداخلة؛ تتجاوز جدول التوجيه للحركة المطابقة. | [1.6](01-layer3-technologies.md#topic-1.6) |
| PE | Provider Edge | راوتر المزود المتصل بالعملاء، يحمل VRF لكل عميل ويتبادل مسارات VPNv4 مع الـ PE الآخرين عبر MP-BGP ويضيف ملصقين للحزم. | [2.1](02-vpn-technologies.md#topic-2.1)، [2.2](02-vpn-technologies.md#topic-2.2) |
| Peer group | — | مجموعة جيران BGP يشتركون في الإعدادات والسياسات الصادرة، تُعرَّف مرة واحدة ويُضم إليها الجيران؛ تختصر الإعداد وتسهل الجيران الديناميكيين. | [1.11.b](01-layer3-technologies.md#topic-1.11.b)، [2.3.d](02-vpn-technologies.md#topic-2.3.d) |
| Peer template | — | قوالب BGP أحدث وأكثر مرونة من مجموعات الجيران، تنقسم إلى قوالب جلسة وقوالب سياسة ويمكن توارثها. | [1.11.b](01-layer3-technologies.md#topic-1.11.b) |
| Per-destination load sharing | — | أسلوب CEF الافتراضي في توزيع الحمل: كل زوج مصدر ووجهة يسلك مساراً ثابتاً، فلا يحدث إعادة ترتيب للحزم. | [1.9.e](01-layer3-technologies.md#topic-1.9.e) |
| Periodic time-range | — | نطاق وقت يتكرر، مثل أيام العمل من 8:00 إلى 17:00، يجعل قاعدة ACL نشطة فقط في تلك الأوقات بحسب ساعة الجهاز. | [3.2.a](03-infrastructure-security.md#topic-3.2.a) |
| PHP | Penultimate Hop Popping | إزالة ملصق النقل في الراوتر قبل الأخير بناءً على إعلان implicit null، فيوفر على راوتر الخروج بحثين متتاليين. | [2.1](02-vpn-technologies.md#topic-2.1) |
| PKI | Public Key Infrastructure | بنية الشهادات الرقمية، بديل أكثر قابلية للتوسع من المفتاح المشترك في مصادقة IKE لشبكات DMVPN الكبيرة. | [2.3.c](02-vpn-technologies.md#topic-2.3.c) |
| Point-to-multipoint | P2MP | نوع شبكة OSPF يعامل الشبكة كمجموعة روابط نقطة إلى نقطة دون انتخاب DR، ويناسب المحور والفروع في DMVPN. | [1.10.c](01-layer3-technologies.md#topic-1.10.c)، [2.3.d](02-vpn-technologies.md#topic-2.3.d) |
| Point-to-point | P2P | نوع شبكة OSPF لا ينتخب DR ويكوّن جواراً مباشراً، ويستخدم غالباً على روابط Ethernet بين راوترين لتسريع التقارب. | [1.10.c](01-layer3-technologies.md#topic-1.10.c) |
| Poison reverse | — | إعادة إعلان المسار المتعلم من جار إلى الجار نفسه بمقياس لا نهائي، لتأكيد أنه لن يُستخدم عبر هذا الاتجاه. | [1.3](01-layer3-technologies.md#topic-1.3) |
| Policing | — | قياس معدل الحركة مقابل حد معين وإسقاط ما يزيد أو إعادة تعليمه، دون تأخير الحزم كما يفعل التشكيل. | [3.3](03-infrastructure-security.md#topic-3.3) |
| Policy map | — | سياسة MQC تربط كل فئة بإجراء، مثل police بمعدل محدد، وتُطبق بالأمر service-policy. | [3.3](03-infrastructure-security.md#topic-3.3) |
| Pop / Push / Swap | — | العمليات الثلاث على الملصقات: Push إضافة ملصق عند الدخول، وSwap استبداله في القلب، وPop إزالته قبل الخروج أو عنده. | [2.1](02-vpn-technologies.md#topic-2.1) |
| Prefix list | — | أداة مطابقة للبادئة وطولها معاً مع ge وle، أدق وأسهل قراءة من ACL في فلترة المسارات، وتنتهي برفض ضمني. | [1.2](01-layer3-technologies.md#topic-1.2)، [1.11.e](01-layer3-technologies.md#topic-1.11.e) |
| Private AS | — | أرقام أنظمة مستقلة محجوزة للاستخدام الداخلي، يجب إزالتها قبل الإعلان إلى الإنترنت بالأمر remove-private-as. | [1.11.b](01-layer3-technologies.md#topic-1.11.b) |
| Privilege level | — | مستوى صلاحية من 0 إلى 15 يحدد الأوامر المتاحة؛ 1 للعرض الأساسي و15 للصلاحية الكاملة، ويمكن أن يأتي من الخادم عبر تفويض exec. | [3.1](03-infrastructure-security.md#topic-3.1)، [4.1.a](04-infrastructure-services.md#topic-4.1.a) |
| Process switching | — | معالجة الحزمة بواسطة المعالج المركزي بدل CEF، وهو ما يحدث مع debug ip packet فلا يظهر فيه إلا ما يمر بالمعالج. | [4.3](04-infrastructure-services.md#topic-4.3) |
| P router | Provider | راوتر في قلب شبكة المزود يمرر الحزم بالملصقات فقط ولا يتصل بالعملاء ولا يحتاج إلى معرفة مساراتهم. | [2.1](02-vpn-technologies.md#topic-2.1)، [2.2](02-vpn-technologies.md#topic-2.2) |
| PSK | Pre-Shared Key | مفتاح مشترك يُضبط على الطرفين لمصادقة IKE؛ في DMVPN يُستخدم غالباً مع عنوان عام 0.0.0.0 لأن عناوين الفروع غير معروفة مسبقاً. | [2.3.c](02-vpn-technologies.md#topic-2.3.c) |
| Punt | — | تحويل الحزمة من مستوى التمرير إلى المعالج المركزي لأنها موجهة إلى الراوتر أو تحتاج معالجة خاصة؛ هذه الحزم هي ما يحميه CoPP. | [3.3](03-infrastructure-security.md#topic-3.3) |

### Q

| المصطلح (English) | الاختصار | المعنى بالعربية | انظر القسم |
|---|---|---|---|
| QM_IDLE | — | الحالة السليمة لارتباط ISAKMP في IKEv1، تعني اكتمال المرحلة الأولى واستعدادها للمرحلة الثانية. | [2.3.c](02-vpn-technologies.md#topic-2.3.c) |
| Query (EIGRP) | — | رسالة يسأل بها راوتر EIGRP جيرانه عن مسار بديل عندما يفقد خلفه دون خلف ممكن، وينتظر Reply من كل منهم. | [1.9.c](01-layer3-technologies.md#topic-1.9.c) |
| Query scope | — | المدى الذي تنتشر إليه استعلامات EIGRP؛ يحده التلخيص وراوترات Stub، فتقل احتمالات SIA. | [1.5](01-layer3-technologies.md#topic-1.5)، [1.9.d](01-layer3-technologies.md#topic-1.9.d) |
| Quick mode | — | المرحلة الثانية من IKEv1 التي تتفاوض على IPsec SAs ومجموعة التحويل، محمية بارتباط المرحلة الأولى. | [2.3.c](02-vpn-technologies.md#topic-2.3.c) |
| Quiet mode | — | فترة يرفض فيها الجهاز محاولات الدخول بعد عدد من المحاولات الفاشلة، تُضبط بـ login block-for ويُستثنى منها مضيفو الإدارة بـ login quiet-mode access-class. | [4.1.a](04-infrastructure-services.md#topic-4.1.a) |

### R

| المصطلح (English) | الاختصار | المعنى بالعربية | انظر القسم |
|---|---|---|---|
| RA | Router Advertisement | رسالة ICMPv6 يعلن بها الراوتر نفسه والبادئات والأعلام M وO، وعلى أساسها يختار المضيف البوابة وطريقة العنونة. | [3.4](03-infrastructure-security.md#topic-3.4)، [4.4](04-infrastructure-services.md#topic-4.4) |
| RADIUS | — | بروتوكول AAA مفتوح يعمل فوق UDP 1812 و1813، يجمع المصادقة والتفويض ويشفر كلمة المرور فقط؛ شائع لوصول الشبكة و802.1X. | [3.1](03-infrastructure-security.md#topic-3.1) |
| RA Guard | — | ميزة FHS على السويتش ترفض رسائل RA القادمة من منافذ دورها مضيف، فتمنع الراوترات المزيفة. | [3.4](03-infrastructure-security.md#topic-3.4) |
| Reachability (tracking) | — | نوع تتبع لعملية IP SLA يكون Up عند رمز OK أو Over threshold، بخلاف state الذي يحتاج OK فقط. | [4.5](04-infrastructure-services.md#topic-4.5) |
| Recursive routing | — | خطأ يحدث عندما يُتعلم مسار وجهة النفق عبر النفق نفسه فتسقط الواجهة وتتذبذب؛ تظهر رسالة temporarily disabled due to recursive routing. | [2.3.a](02-vpn-technologies.md#topic-2.3.a) |
| Redistribution | — | إدخال مسارات من بروتوكول أو مصدر إلى بروتوكول آخر على راوتر حدودي، ويحتاج مقياساً أولياً وفلترة ووسوماً لتجنب الحلقات. | [1.4](01-layer3-technologies.md#topic-1.4) |
| Reference bandwidth | — | عرض النطاق المرجعي الذي يقسم عليه OSPF عرض الواجهة لحساب التكلفة؛ الافتراضي 100 Mbps فتتساوى كل الواجهات الأسرع منه، ويجب توحيده على كل الراوترات. | [1.10.d](01-layer3-technologies.md#topic-1.10.d) |
| Regular expression | regex | نمط نصي يطابق AS_PATH في BGP، مثل ^$ للمسارات المحلية و_65001$ للمسارات المنشأة في AS 65001. | [1.11.e](01-layer3-technologies.md#topic-1.11.e) |
| Relay agent information | Option 82 | خيار DHCP يضيفه المرحِّل أو السويتش لوصف منفذ العميل؛ إذا أضافه سويتش بـ giaddr صفري قد يرفض خادم IOS الطلب. | [4.4](04-infrastructure-services.md#topic-4.4) |
| Reliability | — | موثوقية الواجهة من 1 إلى 255، لا تدخل مقياس EIGRP افتراضياً. | [1.9.f](01-layer3-technologies.md#topic-1.9.f) |
| Reliable Transport Protocol | RTP | آلية EIGRP لتسليم رسائل Update وQuery وReply بشكل موثوق بالترقيم والتأكيد فوق IP رقم 88. | [1.9.b](01-layer3-technologies.md#topic-1.9.b) |
| Replay protection | — | حماية من إعادة إرسال رسائل قديمة ملتقطة، تعتمد على أرقام تسلسل متزايدة في المصادقة التشفيرية. | [1.10.b](01-layer3-technologies.md#topic-1.10.b) |
| Reply (EIGRP) | — | رد الجار على Query بمسافته إلى الوجهة أو بأنه لا يملك مساراً. | [1.9.c](01-layer3-technologies.md#topic-1.9.c) |
| RIB | Routing Information Base | جدول التوجيه الذي يجمع أفضل المسارات من كل المصادر بعد المقارنة بالمسافة الإدارية، ومنه يُبنى FIB. | [1.1](01-layer3-technologies.md#topic-1.1)، [1.7](01-layer3-technologies.md#topic-1.7) |
| RIB-failure | — | مسار BGP صالح لم يُثبت في جدول التوجيه لأن مصدراً آخر بمسافة أقل يملك البادئة نفسها. | [1.11.c](01-layer3-technologies.md#topic-1.11.c)، [1.1](01-layer3-technologies.md#topic-1.1) |
| rib-scale | — | معامل يقسم عليه EIGRP المقياس الواسع بطول 64 بت ليتسع في جدول التوجيه؛ الافتراضي 128. | [1.9.f](01-layer3-technologies.md#topic-1.9.f) |
| Rogue RA | — | رسالة RA من جهاز غير مصرح له، تجعل المضيفين يستخدمونه بوابة؛ يمنعها RA Guard. | [3.4](03-infrastructure-security.md#topic-3.4) |
| Route Distinguisher | RD | قيمة 64 بت تُضاف أمام بادئة VRF لتصبح فريدة في MP-BGP؛ لا تحدد الاستيراد والتصدير. | [1.7](01-layer3-technologies.md#topic-1.7)، [2.2](02-vpn-technologies.md#topic-2.2) |
| Route leaking | — | تسريب مسارات بين VRF وآخر أو بين VRF والجدول العام بمسارات ثابتة أو بالاستيراد والتصدير. | [1.7](01-layer3-technologies.md#topic-1.7) |
| Route map | — | أداة سياسة من مقاطع مرقمة permit أو deny، لكل مقطع شروط match وإجراءات set، تُستخدم في إعادة التوزيع والفلترة وBGP وPBR. | [1.2](01-layer3-technologies.md#topic-1.2) |
| Route poisoning | — | إعلان المسار الساقط بمقياس لا نهائي بدل السكوت عنه، حتى يعرف الجيران فوراً أنه غير صالح. | [1.3](01-layer3-technologies.md#topic-1.3) |
| Route reflector | RR | راوتر iBGP مسموح له بإعادة إعلان مسارات iBGP لعملائه، فيلغي شرط الربط الكامل. | [1.11.d](01-layer3-technologies.md#topic-1.11.d) |
| Route reflector client | — | جار iBGP يعرّفه العاكس عميلاً بالأمر route-reflector-client، ولا يحتاج العميل أي إعداد خاص. | [1.11.d](01-layer3-technologies.md#topic-1.11.d) |
| Route refresh | — | قدرة BGP تسمح بطلب إعادة إرسال المسارات من الجار لتطبيق سياسة واردة جديدة دون إسقاط الجلسة. | [1.11.b](01-layer3-technologies.md#topic-1.11.b) |
| Router ID | RID | معرف بطول 32 بت بصيغة IPv4 يميز الراوتر في OSPF وEIGRP وBGP وLDP؛ تكراره يسبب أعطالاً غريبة. | [1.10.a](01-layer3-technologies.md#topic-1.10.a)، [1.11.a](01-layer3-technologies.md#topic-1.11.a) |
| Router types (OSPF) | — | أدوار الراوتر في OSPF: داخلي، وراوتر عمود فقري، وABR، وASBR؛ والراوتر قد يجمع أكثر من دور. | [1.10.c](01-layer3-technologies.md#topic-1.10.c) |
| Route Target | RT | مجتمع ممتد يحدد إلى أي VRF تُستورد المسارات؛ التطابق بين export وimport هو ما يبني VPN. | [2.2](02-vpn-technologies.md#topic-2.2) |
| RTBH | Remotely Triggered Black Hole | تقنية لإسقاط الحركة من مصدر أو إلى وجهة عبر توجيهها إلى Null0 بإعلان BGP، وتعمل مع uRPF للنسخة المعتمدة على المصدر. | [3.2.c](03-infrastructure-security.md#topic-3.2.c) |
| RTT | Round-Trip Time | زمن الذهاب والإياب الذي تقيسه عمليات IP SLA. | [4.5](04-infrastructure-services.md#topic-4.5) |

### S

| المصطلح (English) | الاختصار | المعنى بالعربية | انظر القسم |
|---|---|---|---|
| SCP | Secure Copy | نسخ الملفات فوق SSH؛ يعمل الراوتر خادماً له بالأمر ip scp server enable ويحتاج تفويض exec بمستوى 15. | [4.1.b](04-infrastructure-services.md#topic-4.1.b) |
| Security Association | SA | اتفاق أحادي الاتجاه بين طرفي IPsec على الخوارزميات والمفاتيح، يميزه رقم SPI. | [2.3.c](02-vpn-technologies.md#topic-2.3.c) |
| Security level (SNMPv3) | — | ثلاثة مستويات: noAuthNoPriv دون حماية، وauthNoPriv بالمصادقة فقط، وauthPriv بالمصادقة والتشفير. | [4.2](04-infrastructure-services.md#topic-4.2) |
| Seed metric | — | المقياس الأولي الذي تأخذه المسارات عند إعادة توزيعها؛ في EIGRP بلا مقياس تكون غير قابلة للوصول، وفي OSPF الافتراضي 20 لغير BGP. | [1.4](01-layer3-technologies.md#topic-1.4) |
| Sequence number | — | رقم ترتيب القاعدة في ACL أو مقطع route-map أو prefix-list، يسمح بالإدراج بين القواعد. | [1.2](01-layer3-technologies.md#topic-1.2)، [3.2.a](03-infrastructure-security.md#topic-3.2.a) |
| Service sequence-numbers | — | إضافة رقم تسلسلي إلى كل رسالة سجل لاكتشاف الرسائل المفقودة. | [4.3](04-infrastructure-services.md#topic-4.3) |
| Shim header | — | رأس MPLS بطول 32 بت بين رأس الطبقة الثانية ورأس IP: ملصق 20 بت و3 بتات للأولوية وبت القاع و8 بتات TTL. | [2.1](02-vpn-technologies.md#topic-2.1) |
| Shortcut route | H | مسار يثبته NHRP في جدول التوجيه على الفرع، يظهر بالرمز H ومسافة 250. | [2.3.e](02-vpn-technologies.md#topic-2.3.e) |
| SIA | Stuck In Active | حالة مسار EIGRP لم تصل ردود كل استعلاماته قبل انتهاء Active timer، فيُسقط الجوار مع الجار المتأخر. | [1.9.c](01-layer3-technologies.md#topic-1.9.c) |
| SIA-Query / SIA-Reply | — | رسائل يرسلها EIGRP في منتصف Active timer ليتأكد أن الجار ما زال يعمل على الاستعلام. | [1.9.c](01-layer3-technologies.md#topic-1.9.c) |
| SISF | Switch Integrated Security Features | الإطار الموحد في IOS XE لتتبع الأجهزة وحماية IPv4 وIPv6 على السويتش. | [3.4](03-infrastructure-security.md#topic-3.4) |
| SNMP | Simple Network Management Protocol | بروتوكول إدارة يقرأ العدادات ويستقبل الإشعارات عبر UDP 161 و162. | [4.2](04-infrastructure-services.md#topic-4.2) |
| SNMPv2c | — | إصدار SNMP الشائع الذي يعتمد على سلسلة مجتمع نصية تُرسل دون تشفير، ويضيف طلبات GetBulk وإشعارات Inform؛ يُقيَّد بقائمة ACL على المجتمع ويُفضل استبداله بالإصدار الثالث. | [4.2](04-infrastructure-services.md#topic-4.2) |
| SNMPv3 | — | إصدار SNMP الآمن الذي يضيف المستخدمين والمجموعات والمصادقة بـ SHA والتشفير بـ AES عبر نموذج USM، والتحكم بما يُقرأ ويُكتب عبر نموذج VACM والعروض. | [4.2](04-infrastructure-services.md#topic-4.2) |
| Soft reconfiguration | — | تطبيق سياسة BGP جديدة دون إسقاط الجلسة، إما بنسخة محلية من المسارات الواردة أو بطلب Route Refresh. | [1.11.b](01-layer3-technologies.md#topic-1.11.b) |
| Source Guard | — | ميزة FHS ترفض حزم IPv6 التي مصدرها غير مسجل في جدول الربط. | [3.4](03-infrastructure-security.md#topic-3.4) |
| SPI | Security Parameter Index | رقم في رأس ESP أو AH يحدد ارتباط الأمان المستخدم. | [2.3.c](02-vpn-technologies.md#topic-2.3.c)، [1.10.b](01-layer3-technologies.md#topic-1.10.b) |
| Split horizon | — | قاعدة تمنع إعلان المسار من الواجهة التي تعلم منها؛ يجب تعطيلها في EIGRP على محور DMVPN. | [1.3](01-layer3-technologies.md#topic-1.3)، [2.3.d](02-vpn-technologies.md#topic-2.3.d) |
| Spoke | — | فرع في DMVPN يتصل بالمحور ويسجل لديه عبر NHRP. | [2.3.b](02-vpn-technologies.md#topic-2.3.b) |
| Spoke-to-spoke | — | نفق مباشر بين فرعين في DMVPN يتجاوز المحور. | [2.3.e](02-vpn-technologies.md#topic-2.3.e) |
| SSH | Secure Shell | بروتوكول الإدارة المشفر على TCP 22؛ يحتاج على IOS اسم مضيف واسم مجال وزوج مفاتيح RSA، ويُفضَّل الإصدار 2 مع تقييد خطوط VTY بـ transport input ssh. | [4.1.b](04-infrastructure-services.md#topic-4.1.b) |
| Standard ACL | — | قائمة تحكم بأرقام 1–99 و1300–1999 أو باسم، تطابق عنوان المصدر فقط، فتُوضع قرب الوجهة أو تُستخدم لتحديد مضيفي الإدارة على VTY وSNMP. | [3.2.a](03-infrastructure-security.md#topic-3.2.a)، [4.1.a](04-infrastructure-services.md#topic-4.1.a) |
| Static neighbor (EIGRP) | — | جار EIGRP يُعرَّف يدوياً بعنوانه وواجهته فتُرسل إليه الرسائل أحادياً، ويتوقف بعدها استقبال Hello متعدد البث على تلك الواجهة، فيجب تعريفه على الطرفين. | [1.9.b](01-layer3-technologies.md#topic-1.9.b) |
| Streaming telemetry | — | أسلوب تدفع فيه الأجهزة بياناتها إلى منصة المراقبة دورياً أو عند التغير، بدل أن تستطلعها المنصة بـ SNMP، فتكون البيانات أحدث وأقل عبئاً. | [4.7](04-infrastructure-services.md#topic-4.7) |
| Strict mode (uRPF) | — | نمط uRPF يشترط أن يكون أفضل مسار إلى عنوان المصدر خارجاً من الواجهة نفسها التي دخلت منها الحزمة؛ دقيق على حافة الفروع لكنه يسقط الحركة المشروعة في التوجيه غير المتماثل. | [3.2.c](03-infrastructure-security.md#topic-3.2.c) |
| Stub area | — | منطقة OSPF لا تدخلها LSA النوعين 4 و5، ويحقن ABR فيها مساراً افتراضياً من النوع 3؛ يجب أن يتفق كل راوترات المنطقة على علم Stub وإلا لم يتكون الجوار. | [1.10.c](01-layer3-technologies.md#topic-1.10.c) |
| Stub router (EIGRP) | — | راوتر EIGRP يعلن لجيرانه أنه لا يصلح للعبور، فلا يرسلون إليه استعلامات Query، ويحدد ما يعلنه بخيارات connected وsummary وstatic وredistributed وreceive-only. | [1.9.d](01-layer3-technologies.md#topic-1.9.d) |
| Subinterface | — | واجهة منطقية فوق واجهة مادية برقم وسم VLAN مستقل وعنوان مستقل، ويمكن وضع كل واحدة منها في VRF مختلف. | [1.7](01-layer3-technologies.md#topic-1.7) |
| Suboptimal routing | — | سلوك الحركة طريقاً أطول من الأمثل، شائع بعد إعادة التوزيع المتبادلة عند نقطتين لأن المسار الخارجي العائد قد يفوز بمسافة إدارية أقل من المسار الأصلي. | [1.4](01-layer3-technologies.md#topic-1.4)، [1.1](01-layer3-technologies.md#topic-1.1) |
| Successor | — | الجار الذي يمر عبره أفضل مسار EIGRP إلى الوجهة، أي صاحب المسافة الممكنة، ويُثبت مساره في جدول التوجيه. | [1.9.c](01-layer3-technologies.md#topic-1.9.c) |
| Summarization | — | جمع بادئات متجاورة في بادئة واحدة أقصر لتصغير جداول التوجيه وتقليل أثر تذبذب الشبكات التفصيلية وحصر نطاق الاستعلامات. | [1.5](01-layer3-technologies.md#topic-1.5) |
| summary-only | — | خيار في aggregate-address لـ BGP يكبت المسارات التفصيلية فيعلن الملخص وحده، وتظهر التفاصيل بالرمز s في جدول BGP. | [1.5](01-layer3-technologies.md#topic-1.5) |
| Synchronization | — | قاعدة BGP قديمة تمنع استخدام مسار iBGP أو إعلانه حتى يعرفه بروتوكول IGP؛ معطلة افتراضياً في IOS الحديث، وتبقى مفهوماً في المخطط. | [1.11.b](01-layer3-technologies.md#topic-1.11.b) |
| Synthetic probes | — | حزم اختبار مصطنعة يولدها IP SLA بانتظام لقياس الأداء، فلا تحتاج إلى انتظار حركة المستخدمين لاكتشاف المشكلة. | [4.5](04-infrastructure-services.md#topic-4.5) |
| Syslog | — | بروتوكول نقل رسائل السجل إلى خادم مركزي عبر UDP 514 افتراضياً، ولكل رسالة منشأ ومستوى خطورة ونص. | [4.3](04-infrastructure-services.md#topic-4.3) |

### T

| المصطلح (English) | الاختصار | المعنى بالعربية | انظر القسم |
|---|---|---|---|
| TACACS+ | — | بروتوكول AAA من Cisco فوق TCP 49 يشفر جسم الرسالة كاملاً ويفصل المصادقة عن التفويض عن المحاسبة، فيسمح بتفويض كل أمر وتسجيله؛ الأنسب لإدارة الأجهزة. | [3.1](03-infrastructure-security.md#topic-3.1) |
| Tag (route tag) | — | رقم يُلصق بالمسار عند إعادة التوزيع بـ set tag ويُطابق لاحقاً بـ match tag على الراوتر الحدودي الآخر، فيُمنع المسار من العودة إلى البروتوكول الذي جاء منه. | [1.2](01-layer3-technologies.md#topic-1.2)، [1.3](01-layer3-technologies.md#topic-1.3) |
| TCP MSS | Maximum Segment Size | أكبر حجم بيانات في مقطع TCP يعلنه الطرفان في SYN؛ خفضه على النفق بالأمر ip tcp adjust-mss يمنع التجزئة الناتجة عن رؤوس GRE وIPsec. | [2.3.a](02-vpn-technologies.md#topic-2.3.a)، [2.3.c](02-vpn-technologies.md#topic-2.3.c) |
| Telnet | — | بروتوكول دخول عن بعد غير مشفر على TCP 23 يكشف كلمات المرور؛ يُمنع بـ transport input ssh، ويبقى مفيداً كعميل لاختبار فتح منفذ TCP مثل 49 أو 179. | [4.1.b](04-infrastructure-services.md#topic-4.1.b) |
| Template (NetFlow v9) | — | سجل يرسله المصدِّر دورياً يصف الحقول وترتيبها، فلا يستطيع المجمّع تفسير البيانات حتى يستلم القالب؛ يضبط تكراره template data timeout. | [4.6](04-infrastructure-services.md#topic-4.6) |
| Terminal monitor | — | أمر في الوضع المميز يجعل جلسة VTY الحالية تعرض رسائل السجل وdebug؛ يسري على الجلسة فقط ويُنسى عند الخروج. | [4.3](04-infrastructure-services.md#topic-4.3) |
| TFTP | Trivial File Transfer Protocol | بروتوكول نقل ملفات بسيط فوق UDP 69 دون مصادقة أو تشفير، يرسل الملف كتلاً بحجم 512 بايت افتراضياً مع تأكيد لكل كتلة، فيكون بطيئاً مع الملفات الكبيرة. | [4.1.c](04-infrastructure-services.md#topic-4.1.c) |
| Threshold (IP SLA) | — | حد زمني بالمللي ثانية إذا تجاوزه زمن الاستجابة عُدّت النتيجة Over threshold، وهي غير الفشل Timeout الذي يحدده timeout. | [4.5](04-infrastructure-services.md#topic-4.5) |
| Time-based ACL | — | قائمة تحكم ترتبط بعض قواعدها بنطاق وقت، فتُطبق فقط في الساعات المحددة؛ صحتها تعتمد على ساعة الجهاز ومنطقته الزمنية وNTP. | [3.2.a](03-infrastructure-security.md#topic-3.2.a) |
| Time-range | — | كائن مسمى يعرّف فترات مطلقة أو دورية، ويُشار إليه في قاعدة ACL؛ الأمر show time-range يبين هل هو نشط الآن. | [3.2.a](03-infrastructure-security.md#topic-3.2.a) |
| Timestamps | — | ختم التاريخ والوقت على رسائل السجل وdebug بالأمر service timestamps؛ مع msec وlocaltime وshow-timezone يسهل ربط الأحداث بين الأجهزة. | [4.3](04-infrastructure-services.md#topic-4.3) |
| TLS | Transport Layer Security | بروتوكول تشفير الجلسات الذي يحمي HTTPS، ويعتمد على شهادة الجهاز ونقطة ثقة مسماة. | [4.1.b](04-infrastructure-services.md#topic-4.1.b) |
| topology base | — | وضع داخل عائلة العناوين في EIGRP المسمى تُضبط فيه إعدادات جدول التوجيه مثل variance وmaximum-paths وإعادة التوزيع والمسافة وstub في بعض الإصدارات. | [1.9.a](01-layer3-technologies.md#topic-1.9.a)، [1.9.e](01-layer3-technologies.md#topic-1.9.e) |
| Topology table | — | جدول EIGRP الذي يحفظ كل المسارات المتعلمة من الجيران مع المسافة المعلنة والممكنة، ومنه يُختار الخلف والخلف الممكن. | [1.9.c](01-layer3-technologies.md#topic-1.9.c) |
| Totally stubby area | — | منطقة OSPF لا تدخلها LSA الأنواع 3 و4 و5 إلا مسار افتراضي من ABR؛ يُضبط no-summary على ABR فقط، وهي إضافة من Cisco. | [1.10.c](01-layer3-technologies.md#topic-1.10.c) |
| Traffic Engineering | TE | توجيه الحركة في شبكة MPLS عبر مسارات صريحة غير أقصر مسار لاستغلال السعة؛ خارج نطاق ENARSI ويُذكر للتمييز. | [2.1](02-vpn-technologies.md#topic-2.1) |
| Traffic Indication | — | اسم رسالة NHRP Redirect التي يرسلها المحور إلى الفرع المرسل ليبلغه بوجود طريق مباشر أفضل. | [2.3.e](02-vpn-technologies.md#topic-2.3.e) |
| Traffic share count | — | نسبة توزيع الحمل بين المسارات غير المتساوية في EIGRP، تتناسب عكسياً مع المقياس وتظهر في show ip route. | [1.9.e](01-layer3-technologies.md#topic-1.9.e) |
| Transform set | — | مجموعة خوارزميات IPsec للمرحلة الثانية، مثل esp-aes 256 مع esp-sha256-hmac، ونمطها نقل أو نفق. | [2.3.c](02-vpn-technologies.md#topic-2.3.c) |
| Transit area | — | منطقة OSPF يمر عبرها رابط افتراضي؛ لا يمكن أن تكون Stub أو NSSA. | [1.10.c](01-layer3-technologies.md#topic-1.10.c) |
| transport input | — | أمر في خطوط VTY يحدد البروتوكولات المسموح بها للدخول، مثل ssh فقط أو none. | [4.1.a](04-infrastructure-services.md#topic-4.1.a)، [4.1.b](04-infrastructure-services.md#topic-4.1.b) |
| Transport mode | — | نمط IPsec يحمي حمولة الحزمة ويُبقي رأس IP الأصلي، مناسب لـ DMVPN لأن GRE يضيف رأسه بالفعل فيوفر 20 بايت. | [2.3.c](02-vpn-technologies.md#topic-2.3.c) |
| Trap | — | إشعار SNMP غير مؤكد يرسله الوكيل إلى المدير على UDP 162 عند حدث مثل سقوط واجهة. | [4.2](04-infrastructure-services.md#topic-4.2) |
| TTL | Time To Live | حقل يُنقص في كل قفزة وتسقط الحزمة عند الصفر، فيحد من أثر حلقات التوجيه؛ وفي eBGP يُرسل بقيمة 1 افتراضياً. | [1.3](01-layer3-technologies.md#topic-1.3)، [1.11.b](01-layer3-technologies.md#topic-1.11.b) |
| TTL security | GTSM | حماية BGP تقبل الحزم فقط إذا وصل TTL بقيمة قريبة من 255، فيستحيل تزويرها من بعيد؛ لا تجتمع مع ebgp-multihop. | [1.11.b](01-layer3-technologies.md#topic-1.11.b) |
| Tunnel key | — | رقم في رأس GRE يميز الأنفاق التي تشترك في المصدر نفسه؛ يجب أن يتطابق بين النهايات. | [2.3.a](02-vpn-technologies.md#topic-2.3.a) |
| Tunnel mode (IPsec) | — | نمط IPsec يغلف الحزمة كاملة برأس IP جديد، وهو الافتراضي في مجموعة التحويل. | [2.3.c](02-vpn-technologies.md#topic-2.3.c) |

### U

| المصطلح (English) | الاختصار | المعنى بالعربية | انظر القسم |
|---|---|---|---|
| UDP jitter | — | عملية IP SLA ترسل سلسلة حزم UDP لقياس التأخير والتذبذب والفقد وMOS، وتحتاج مستجيباً على الطرف الآخر. | [4.5](04-infrastructure-services.md#topic-4.5) |
| Underlay | — | الشبكة الحاملة التي تنقل الحزم المغلفة بين عناوين NBMA، مثل الإنترنت أو MPLS للمزود. | [2.3.a](02-vpn-technologies.md#topic-2.3.a) |
| Unequal-cost load balancing | — | ميزة EIGRP لتوزيع الحمل على مسارات غير متساوية بشرط أن تكون خلفاء ممكنين وضمن variance مضروبة في المسافة الممكنة. | [1.9.e](01-layer3-technologies.md#topic-1.9.e) |
| Update (BGP) | — | رسالة BGP تعلن بادئات جديدة مع سماتها أو تسحب بادئات. | [1.11.a](01-layer3-technologies.md#topic-1.11.a) |
| Update group | — | تجميع IOS التلقائي للجيران الذين لهم السياسة الصادرة نفسها لحساب التحديث مرة واحدة. | [1.11.b](01-layer3-technologies.md#topic-1.11.b) |
| Update source | — | الواجهة التي يأخذ منها BGP عنوان المصدر لجلسة TCP، غالباً Loopback0 في iBGP، ويجب أن يطابق عنوانها العنوان الذي عرّفه الجار في أمر `neighbor <address> remote-as`، وإلا رفض الجار الاتصال. | [1.11.b](01-layer3-technologies.md#topic-1.11.b) |
| uRPF | Unicast Reverse Path Forwarding | فحص عنوان مصدر الحزمة في FIB لإسقاط المزيف منها؛ له نمطان صارم ومرن، ويحتاج CEF. | [3.2.c](03-infrastructure-security.md#topic-3.2.c) |
| USM | User-based Security Model | نموذج أمان SNMPv3 للمستخدمين والمصادقة والتشفير. | [4.2](04-infrastructure-services.md#topic-4.2) |

### V

| المصطلح (English) | الاختصار | المعنى بالعربية | انظر القسم |
|---|---|---|---|
| VACM | View-based Access Control Model | نموذج SNMPv3 للتحكم في الكائنات المسموح بقراءتها أو كتابتها عبر العروض. | [4.2](04-infrastructure-services.md#topic-4.2) |
| Variance | — | مضاعف في EIGRP يحدد إلى أي حد يُقبل مسار أسوأ من الأفضل لتوزيع الحمل غير المتساوي؛ القيمة 1 تعني المتساوي فقط. | [1.9.e](01-layer3-technologies.md#topic-1.9.e) |
| Vector metric | — | المكونات الخام التي يحملها تحديث EIGRP: أقل عرض نطاق والتأخير المجمع والحمل والموثوقية وMTU وعدد القفزات. | [1.9.f](01-layer3-technologies.md#topic-1.9.f) |
| Verification drops | — | عداد الحزم التي أسقطها uRPF على الواجهة، يظهر في show ip interface. | [3.2.c](03-infrastructure-security.md#topic-3.2.c) |
| View (SNMP) | — | مجموعة أشجار OID مضمنة أو مستثناة تحدد ما تراه مجموعة SNMPv3. | [4.2](04-infrastructure-services.md#topic-4.2) |
| Virtual link | — | رابط منطقي عبر منطقة عبور يصل منطقة بعيدة أو جزءاً منفصلاً بالمنطقة 0؛ يُضبط على ABR الطرفين بـ Router ID الآخر. | [1.10.c](01-layer3-technologies.md#topic-1.10.c) |
| VPN label | — | الملصق الداخلي في L3VPN الذي يعلنه PE الخروج عبر MP-BGP ويحدد VRF الوجهة. | [2.2](02-vpn-technologies.md#topic-2.2) |
| VPNv4 | — | عائلة عناوين MP-BGP بطول 96 بت تتكون من RD وبادئة IPv4. | [2.2](02-vpn-technologies.md#topic-2.2) |
| VRF | Virtual Routing and Forwarding | جدول توجيه وFIB مستقلان على الراوتر نفسه مع واجهاتهما، لفصل الشبكات حتى مع تداخل العناوين. | [1.7](01-layer3-technologies.md#topic-1.7) |
| VRF-Lite | — | استخدام VRF دون MPLS أو MP-BGP، بربط كل VRF بواجهة أو واجهة فرعية مستقلة بين الأجهزة. | [1.7](01-layer3-technologies.md#topic-1.7) |
| VTY | Virtual Terminal | خطوط الدخول عن بعد بـ SSH أو Telnet؛ عادةً 0 إلى 4 أو 0 إلى 15، ويجب تطبيق الإعدادات على كل الخطوط. | [4.1.a](04-infrastructure-services.md#topic-4.1.a) |

### W

| المصطلح (English) | الاختصار | المعنى بالعربية | انظر القسم |
|---|---|---|---|
| Weight | — | سمة Cisco محلية على الراوتر فقط؛ الأعلى يفضل، والافتراضي 0 للمسارات المتعلمة و32768 للمحلية، وهي أول معيار في اختيار المسار. | [1.11.c](01-layer3-technologies.md#topic-1.11.c)، [1.11.e](01-layer3-technologies.md#topic-1.11.e) |
| Well-known mandatory / discretionary | — | سمات BGP يجب أن يفهمها كل راوتر؛ الإلزامية مثل AS_PATH وNEXT_HOP وORIGIN تحضر في كل تحديث، والتقديرية مثل LOCAL_PREF قد لا تحضر. | [1.11.c](01-layer3-technologies.md#topic-1.11.c) |
| Wide metrics | — | مقاييس EIGRP بطول 64 بت في الوضع المسمى تميز الواجهات الأسرع من 1 Gbps، وتُقسم على rib-scale قبل التثبيت. | [1.9.a](01-layer3-technologies.md#topic-1.9.a)، [1.9.f](01-layer3-technologies.md#topic-1.9.f) |
| Wildcard mask | — | قناع بتات معكوس في ACL وأوامر network، الصفر يعني طابق والواحد يعني تجاهل. | [3.2.a](03-infrastructure-security.md#topic-3.2.a) |
| WRQ / RRQ | — | طلبا الكتابة والقراءة في TFTP، يُرسلان إلى المنفذ 69 ثم ينتقل النقل إلى منفذ جديد. | [4.1.c](04-infrastructure-services.md#topic-4.1.c) |

---

### ملاحظات على المصطلحات المتشابهة

- **AD في سياقين:** الاختصار AD يعني الـ Administrative Distance عند المقارنة بين المصادر، ويعني المسافة المعلنة (Advertised Distance) داخل EIGRP. اقرأ السياق قبل الإجابة، فالأولى تقارن بين بروتوكولات والثانية تقارن داخل بروتوكول واحد.
- **RD في سياقين:** RD في EIGRP هي المسافة المعلنة (Reported Distance)، وفي VRF وL3VPN هي مميز المسار (Route Distinguisher). الأولى رقم Metric، والثانية قيمة 64 بت تجعل الـ Prefix فريدة.
- **RD وRT:** مميز المسار يجعل الـ Prefix فريدة فقط، أما هدف المسار (Route Target) فهو الذي يقرر إلى أي VRF تُستورد. خطأ RT يمنع وصول المسار، وخطأ RD نادراً ما يكون السبب.
- **Stub في بروتوكولين:** Stub Area في OSPF تقرر أي أنواع LSA تدخل الـ Area، أما Stub Router في EIGRP فيقرر ما يعلنه الـ Router ويمنع الاستعلامات عنه. لا علاقة بين الإعدادين.
- **Split horizon في سياقين:** في EIGRP قاعدة على الـ Interface تُعطل على محور DMVPN، وفي iBGP قاعدة تمنع تمرير مسارات iBGP إلى Neighbor iBGP آخر ويحلها عاكس المسارات.
- **ERROR وFAIL في AAA:** عدم رد الـ Server ERROR ينقل إلى الطريقة التالية، أما رفضه FAIL فنهائي ولا تجرَّب بعده القاعدة المحلية.
- **reachability وstate في التتبع:** الأول يعد النتيجة Over threshold نجاحاً، والثاني لا يقبل إلا OK.

