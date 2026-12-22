## الملحق A1 — قاموس المصطلحات (Glossary)

يجمع هذا القاموس المصطلحات التقنية التي يستخدمها الكتاب في فصوله الخمسة، من الـ Cables والعناوين إلى الشبكات اللاسلكية بنطاق 6 GHz وWPA3، ومن التوجيه وOSPF إلى أمن الطبقة الثانية (DHCP Snooping وDAI وStorm control وRA Guard)، وصولاً إلى الموضوعات الجديدة في الإصدار 2.0: الذكاء الاصطناعي الوكيل (Agentic AI)، وكتابة الطلبات (Prompts) لأنظمة الذكاء الاصطناعي التوليدي، والبنية التحتية ككود (IaC)، وAnsible. المصطلحات مرتبة أبجدياً حسب الاسم الإنجليزي، لأن الامتحان وواجهات الأجهزة والوثائق الرسمية كلها بالإنجليزية. لكل مصطلح: اسمه الإنجليزي، واختصاره إن وُجد، ومعناه بعربية واضحة، ورابط إلى القسم الذي يشرحه بالتفصيل أو يستخدمه في مثال عملي.

**كيف تستخدم هذا الملحق؟**

- **أثناء القراءة:** إذا صادفت مصطلحاً غامضاً في أي قسم، ابحث عنه هنا (Ctrl+F في المتصفح أو في ملف PDF)، اقرأ التعريف القصير، ثم ارجع إلى القسم المرتبط لتفهمه في سياقه الكامل. التعريف هنا تذكير وليس بديلاً عن الشرح.
- **للمراجعة السريعة:** غطِّ عمود «المعنى بالعربية» وحاول أن تشرح المصطلح بكلماتك، ثم غطِّ عمود المصطلح واقرأ التعريف وحاول تسميته. كثير من أسئلة الامتحان تعطيك وصفاً وتطلب الاسم، أو تعطيك الاسم وتطلب الوظيفة.
- **الاختصارات:** الامتحان يستخدم الاختصارات دون شرحها، فاحفظ عمود «الاختصار»، وانتبه للمتشابه منها: DR وBDR، وRA وRS، وPSK وPMK وPTK، وSAE وOWE، وNBI وSBI، وTACACS+ وRADIUS.
- **الأرقام والقيم الافتراضية:** القيم المذكورة (الـ Timers، والأولويات، وأرقام الـ Ports) هي القيم الشائعة في Cisco IOS XE، وقد تختلف بين المنصات والإصدارات. تحقق دائماً بأوامر `show` على جهازك أو في الـ Lab.
- **الروابط:** رقم القسم في العمود الأخير يقودك إلى الموضوع نفسه في المخطط الرسمي. بعض المصطلحات تظهر في أكثر من قسم، والرابط يشير إلى المكان الذي يُشرح فيه المصطلح أوضح شرح.

الفهرس الحرفي: [0–9](#a1-09) · [A](#a1-a) · [B](#a1-b) · [C](#a1-c) · [D](#a1-d) · [E](#a1-e) · [F](#a1-f) · [G](#a1-g) · [H](#a1-h) · [I](#a1-i) · [J](#a1-j) · [K](#a1-k) · [L](#a1-l) · [M](#a1-m) · [N](#a1-n) · [O](#a1-o) · [P](#a1-p) · [R](#a1-r) · [S](#a1-s) · [T](#a1-t) · [U](#a1-u) · [V](#a1-v) · [W](#a1-w) · [Y](#a1-y) · [Z](#a1-z)

عدد المصطلحات في هذا الإصدار: **633** مصطلحاً، كلها مأخوذة من فصول الكتاب الخمسة ومرتبطة بأقسامها. أوامر الأجهزة نفسها مجموعة في [الملحق A2](A2-command-reference.md)، وخطة المذاكرة وقائمة التحقق الذاتي في [الملحق A3](A3-exam-guide.md).


<a id="a1-09"></a>

### 0–9

| المصطلح (English) | الاختصار | المعنى بالعربية | انظر القسم |
|---|---|---|---|
| 2.4 GHz band | — | النطاق الترددي الأقدم في Wi-Fi؛ مداه أطول واختراقه للجدران أفضل، لكن فيه ثلاث قنوات غير متداخلة فقط (1 و6 و11) ويكثر فيه التداخل من الأجهزة غير اللاسلكية. | [1.5.a](01-infrastructure-and-connectivity.md#topic-1.5.a) |
| 2WAY (OSPF state) | 2-Way | حالة يرى فيها كل راوتر نفسه في رسالة Hello التي يرسلها الآخر؛ نهائية بين راوترين DROTHER، وما بعدها يتجه نحو FULL. | [3.3.a](03-ip-routing.md#topic-3.3.a) |
| 5 GHz band | — | نطاق فيه قنوات كثيرة غير متداخلة بعرض 20 MHz، ويسمح بربط القنوات إلى 40 و80 و160 MHz؛ مداه أقصر من 2.4 GHz وبعض قنواته تخضع لـ DFS. | [1.5.a](01-infrastructure-and-connectivity.md#topic-1.5.a) |
| 6 GHz band | — | النطاق الذي أضافه Wi-Fi 6E ويستخدمه Wi-Fi 7؛ قنوات واسعة كثيرة دون أجهزة قديمة، ويشترط WPA3 أو OWE، ومداه أقصر من 5 GHz. | [1.5.a](01-infrastructure-and-connectivity.md#topic-1.5.a) |
| 802.11ax | Wi-Fi 6/6E | معيار الجيل السادس لـ Wi-Fi؛ يرفع الكفاءة في الكثافة العالية، والإصدار 6E يضيف نطاق 6 GHz. | [1.5.a](01-infrastructure-and-connectivity.md#topic-1.5.a) |
| 802.11be | Wi-Fi 7 | معيار الجيل السابع؛ يضيف قنوات بعرض 320 MHz في 6 GHz والتشغيل متعدد الروابط MLO. | [1.5.a](01-infrastructure-and-connectivity.md#topic-1.5.a) |
| 802.1Q | dot1Q | معيار IEEE لوسم إطارات Ethernet برقم VLAN على وصلات Trunk؛ يضيف وسماً من 4 بايت فيه TPID قيمته 0x8100 وأولوية PCP وبت DEI ورقم VLAN في 12 بت. | [2.1.b](02-switching-and-access.md#topic-2.1.b) |
| 802.1w | RSTP | معيار IEEE لبروتوكول الشجرة الممتدة السريع الذي يقوم عليه Rapid PVST+؛ يتقارب في ثوانٍ عبر Proposal/Agreement بدل المؤقتات. | [2.5.a](02-switching-and-access.md#topic-2.5.a) |
| 802.1X | — | إطار المصادقة على مستوى المنفذ: العميل (Supplicant) يرسل EAP إلى المصادِق (السويتش أو نقطة الوصول) الذي يسأل خادم RADIUS؛ أساس الوضع WPA2/WPA3-Enterprise. | [1.5.c](01-infrastructure-and-connectivity.md#topic-1.5.c) |

<a id="a1-a"></a>

### A

| المصطلح (English) | الاختصار | المعنى بالعربية | انظر القسم |
|---|---|---|---|
| AAA | AAA | إطار المصادقة (من أنت؟) والتفويض (ماذا يحق لك؟) والمحاسبة (ماذا فعلت؟)؛ يُفعّل على IOS XE بالأمر aaa new-model. | [4.1](04-services-and-security.md#topic-4.1) |
| AAAA record | AAAA | سجل DNS يربط اسماً بعنوان IPv6؛ غيابه مع وجود A يعطي إجابة NOERROR فارغة لطلب AAAA. | [4.4](04-services-and-security.md#topic-4.4) |
| AAA client | — | جهاز الشبكة (الراوتر أو السويتش) الذي يرسل طلبات المصادقة والتفويض والمحاسبة إلى خادم TACACS+ أو RADIUS بدل الاعتماد على قاعدته المحلية وحدها. | [4.1](04-services-and-security.md#topic-4.1) |
| Absorption | — | امتصاص المواد (الماء والخرسانة والأجسام البشرية) لجزء من طاقة الموجة اللاسلكية فتضعف الإشارة بعدها. | [1.5.b](01-infrastructure-and-connectivity.md#topic-1.5.b) |
| Access port | — | منفذ سويتش ينتمي إلى VLAN واحدة للبيانات (وقد يحمل VLAN صوت) ويرسل الإطارات دون وسم 802.1Q. | [2.1.a](02-switching-and-access.md#topic-2.1.a) |
| Accounting | — | الجزء الثالث من AAA: تسجيل بدء الجلسات وانتهائها والأوامر المنفذة على خادم مركزي لأغراض التدقيق. | [4.1](04-services-and-security.md#topic-4.1) |
| ACE | ACE | مدخل واحد في قائمة التحكم بالوصول (Access Control Entry) فيه شرط مطابقة وإجراء permit أو deny ورقم تسلسل. | [4.6](04-services-and-security.md#topic-4.6) |
| ACK (DHCPACK) | — | الرسالة الأخيرة في DORA؛ يؤكد بها الخادم تأجير العنوان مع القناع والبوابة وDNS ومدة الإيجار. | [1.7](01-infrastructure-and-connectivity.md#topic-1.7) |
| ACK of SNMP Inform | — | إشعار الاستلام الذي يرسله NMS ردا على Inform، فيعيد الوكيل الإرسال إن لم يصل. | [5.4](05-ai-operations-management.md#topic-5.4) |
| ACL | ACL | قائمة تحكم بالوصول: مدخلات مرتبة تُفحص من الأعلى، وأول تطابق يقرر، وفي نهايتها رفض ضمني لكل شيء. | [4.6](04-services-and-security.md#topic-4.6) |
| Active (HSRP state) | — | حالة الراوتر الذي يرد على العنوان الافتراضي ويمرر حركة البوابة في مجموعة HSRP. | [3.4](03-ip-routing.md#topic-3.4) |
| Active/Passive (LACP modes) | — | وضعا LACP هما: active يبدأ التفاوض، وpassive ينتظر؛ تتشكل القناة إذا كان أحد الطرفين على الأقل active. | [2.1.c](02-switching-and-access.md#topic-2.1.c) |
| Active/Standby (appliance pair) | — | زوج أجهزة أمان أحدهما يعمل والآخر ينتظر ليأخذ مكانه عند الفشل، مع وصلة Failover بينهما. | [2.2.e](02-switching-and-access.md#topic-2.2.e) |
| Ad-hoc command (Ansible) | — | تنفيذ وحدة Ansible واحدة مباشرة من سطر الأوامر بالأمر ansible دون كتابة Playbook، مثل جمع show clock من مجموعة أجهزة. | [5.5](05-ai-operations-management.md#topic-5.5) |
| Adjacent-channel interference | ACI | تداخل من قناة مجاورة متراكبة جزئياً مع قناتك (مثل القناة 3 مع 1 و6 في 2.4 GHz)؛ يظهر ضجيجاً يرفع أرضية الضجيج. | [1.5.d](01-infrastructure-and-connectivity.md#topic-1.5.d) |
| Administrative distance | AD | رقم من 0 إلى 255 يعبر عن مدى ثقة الراوتر بمصدر المسار؛ الأقل يفوز عند تطابق طول البادئة: متصل 0، ثابت 1، OSPF 110، و255 يعني لا يُستخدم. | [3.1](03-ip-routing.md#topic-3.1) |
| Administratively down | — | حالة واجهة أُغلقت بالأمر shutdown؛ تُصلح بالأمر no shutdown. | [1.1](01-infrastructure-and-connectivity.md#topic-1.1) |
| Advertisement (VRRP) | — | رسالة يرسلها Master في VRRP دورياً إلى 224.0.0.18 ليعلن أنه حي؛ انقطاعها يجعل Backup يتولى بعد Master Down Interval. | [3.4](03-ip-routing.md#topic-3.4) |
| Advertising router | — | حقل في LSA يحمل معرف الراوتر (RID) الذي أنشأ الإعلان في قاعدة OSPF. | [3.3.d](03-ip-routing.md#topic-3.3.d) |
| AES | AES | خوارزمية التشفير المتماثل المعتمدة في WPA2/WPA3 (عبر CCMP أو GCMP) وفي IPsec وSNMPv3. | [1.5.c](01-infrastructure-and-connectivity.md#topic-1.5.c) |
| Agentic AI | — | ذكاء اصطناعي يعمل كوكيل: يأخذ هدفاً، ويخطط خطوات، ويستدعي أدوات (مثل أوامر show)، ويلاحظ النتائج ويكرر حتى يحقق الهدف، تحت ضوابط وموافقة بشرية للتغييرات. | [5.1](05-ai-operations-management.md#topic-5.1) |
| Agentless | — | صفة Ansible: لا يحتاج برنامجاً على الجهاز المُدار، بل يتصل عبر SSH أو عبر APIs موجودة أصلاً على الجهاز. | [5.5](05-ai-operations-management.md#topic-5.5) |
| Aging (port security) | — | مدة بقاء العنوان الآمن، مطلقة (absolute) أو بعد خمول (inactivity). | [4.7.e](04-services-and-security.md#topic-4.7.e) |
| AI agent | — | برنامج يجمع نموذجاً لغوياً مع أدوات وذاكرة وسياسات ليؤدي مهمة متعددة الخطوات بنفسه، بخلاف المساعد الذي يجيب فقط. | [5.1](05-ai-operations-management.md#topic-5.1) |
| Air Quality | AQ | مقياس تعرضه متحكمات Cisco لمدى نظافة الطيف من التداخل غير اللاسلكي (100 أفضل قيمة). | [1.5.d](01-infrastructure-and-connectivity.md#topic-1.5.d) |
| Alerting | — | إرسال تنبيه عند تجاوز حد أو وقوع حدث (Trap أو Syslog)، أحد استخدامات SNMP في التشغيل. | [5.4](05-ai-operations-management.md#topic-5.4) |
| Allowed VLAN list | — | قائمة الـ VLANs المسموح بمرورها على Trunk؛ تُعدل بالأمر switchport trunk allowed vlan مع add أو remove أو except، وكتابتها دون add تستبدل القائمة كلها. | [2.1.b](02-switching-and-access.md#topic-2.1.b) |
| Alternate port | Altn | دور منفذ في RSTP: مسار احتياطي إلى الجذر عبر سويتش آخر، يبقى في Discarding ويتحول فوراً إلى Root port عند فشل الأساسي. | [2.5.b](02-switching-and-access.md#topic-2.5.b) |
| Amplitude | — | ارتفاع الموجة أو قوتها؛ يرتبط بقدرة الإشارة. | [1.5.b](01-infrastructure-and-connectivity.md#topic-1.5.b) |
| Ansible | — | أداة مفتوحة المصدر لإدارة الإعدادات والأتمتة؛ بلا وكيل، تقرأ قائمة الأجهزة (Inventory) وتنفذ مهام Playbook بصيغة YAML عبر SSH. | [5.5](05-ai-operations-management.md#topic-5.5) |
| ansible_connection | — | متغير Inventory يحدد طريقة الاتصال؛ لأجهزة IOS يكون ansible.netcommon.network_cli. | [5.5](05-ai-operations-management.md#topic-5.5) |
| ansible_network_os | — | متغير Inventory يحدد نظام الجهاز ليعرف Ansible أي محلل يستخدم، مثل cisco.ios.ios. | [5.5](05-ai-operations-management.md#topic-5.5) |
| Anti-replay | — | حماية في IPsec ترفض الحزم المكررة أو القديمة اعتماداً على رقم التسلسل. | [4.5](04-services-and-security.md#topic-4.5) |
| AP (Access Point) | AP | نقطة الوصول اللاسلكية: تربط العملاء اللاسلكيين بالشبكة السلكية. | [2.2.b](02-switching-and-access.md#topic-2.2.b) |
| APIPA | APIPA | عنوان IPv4 ذاتي من 169.254.0.0/16 يضعه العميل عندما يفشل DHCP؛ رؤيته تعني «لم يصل رد DHCP». | [1.3](01-infrastructure-and-connectivity.md#topic-1.3) |
| Area ID | — | رقم المنطقة في رسائل Hello؛ يجب أن يتطابق على الرابط لتقوم علاقة الجوار. | [3.3.a](03-ip-routing.md#topic-3.3.a) |
| Area (OSPF) | — | مجموعة راوترات تتشارك قاعدة حالة الروابط نفسها؛ CCNA v2.0 يركز على منطقة واحدة هي المنطقة 0. | [3.3.a](03-ip-routing.md#topic-3.3.a) |
| A record | A | سجل DNS يربط اسماً بعنوان IPv4. | [4.4](04-services-and-security.md#topic-4.4) |
| ARP | ARP | بروتوكول يحول عنوان IPv4 معروفاً إلى عنوان MAC على الشبكة المحلية؛ Incomplete في جدوله تعني أن الرد لم يصل. | [2.4](02-switching-and-access.md#topic-2.4) |
| ARP ACL | — | قائمة arp access-list تسمح لأزواج IP/MAC ثابتة (لأجهزة بعناوين يدوية) بالمرور من فحص DAI. | [4.7.b](04-services-and-security.md#topic-4.7.b) |
| Assignment (IP) | — | طريقة حصول الجهاز على عنوانه: يدوياً (Static) أو عبر DHCP أو SLAAC أو ذاتياً (APIPA). | [1.3](01-infrastructure-and-connectivity.md#topic-1.3) |
| Associated | — | حالة العميل اللاسلكي بعد الاقتران بنقطة الوصول؛ لا تعني نجاح المصادقة أو الحصول على عنوان. | [1.6](01-infrastructure-and-connectivity.md#topic-1.6) |
| Assurance | — | وظيفة في المتحكم تجمع البيانات من الشبكة وتقارن الحالة الفعلية بالنية وتنبه إلى الانحراف. | [5.3](05-ai-operations-management.md#topic-5.3) |
| Asymmetric routing | — | ذهاب الحركة في مسار وعودتها في آخر؛ قد يكسر الجدران النارية ذات الحالة. | [3.2.c](03-ip-routing.md#topic-3.2.c) |
| Attenuator | — | قطعة توهين ضوئي تُركب على الألياف القصيرة لتخفيض الضوء الزائد عن حد المستقبل. | [1.1](01-infrastructure-and-connectivity.md#topic-1.1) |
| Audit trail | — | سجل غير قابل للتلاعب بكل ما طلبه الوكيل أو المهندس ونفذه، ضروري لمراجعة أفعال الذكاء الاصطناعي. | [5.1](05-ai-operations-management.md#topic-5.1) |
| Authentication | — | إثبات الهوية: كلمة مرور أو مفتاح أو شهادة؛ الجزء الأول من AAA وأول خطوة في أمن الشبكات اللاسلكية. | [4.1](04-services-and-security.md#topic-4.1) |
| Authentication Header | AH | بروتوكول IPsec رقم 51 يوفر السلامة والتحقق من المصدر دون تشفير، ولا يعبر NAT. | [4.5](04-services-and-security.md#topic-4.5) |
| Authenticator | — | في 802.1X: الجهاز الوسيط (السويتش أو AP أو WLC) الذي ينقل EAP بين العميل وخادم RADIUS. | [1.5.c](01-infrastructure-and-connectivity.md#topic-1.5.c) |
| Authoritative server | — | خادم DNS الذي يحمل المنطقة نفسها ويعطي الإجابة الرسمية لأسمائها. | [4.4](04-services-and-security.md#topic-4.4) |
| Authorization | — | الجزء الثاني من AAA: تحديد ما يسمح للمستخدم بفعله، مثل مستوى الصلاحية priv-lvl=15. | [4.1](04-services-and-security.md#topic-4.1) |
| Automation-based management | — | إدارة الشبكة بسكربتات أو أدوات مثل Ansible تطبق التغيير نفسه على أجهزة كثيرة بشكل متكرر وموثوق. | [5.3](05-ai-operations-management.md#topic-5.3) |
| Auto-MDIX | — | ميزة تكتشف نوع الكابل وتعكس الأزواج تلقائياً، فلا حاجة إلى كابل Crossover. | [1.1](01-infrastructure-and-connectivity.md#topic-1.1) |
| Autonegotiation | — | تفاوض طرفي الرابط النحاسي على السرعة والاتجاه؛ إذا تفاوض طرف وثُبت الآخر قد ينتج عدم تطابق الاتجاه. | [1.1](01-infrastructure-and-connectivity.md#topic-1.1) |
| Autonomous AP | — | نقطة وصول مستقلة تحمل إعدادها بنفسها دون متحكم؛ منفذها غالباً Trunk لأنها تضع كل SSID في VLAN. | [2.2.b](02-switching-and-access.md#topic-2.2.b) |
| Autonomy (AI) | — | مقدار ما يفعله الوكيل دون إذن بشري؛ في الشبكات يبدأ بالقراءة فقط ويتدرج بحذر. | [5.1](05-ai-operations-management.md#topic-5.1) |

<a id="a1-b"></a>

### B

| المصطلح (English) | الاختصار | المعنى بالعربية | انظر القسم |
|---|---|---|---|
| Backbone area | Area 0 | المنطقة 0 في OSPF التي تتصل بها كل المناطق الأخرى. | [3.3.a](03-ip-routing.md#topic-3.3.a) |
| Backup designated router | BDR | الراوتر الاحتياطي للـ DR على شبكة OSPF متعددة الوصول؛ يبني علاقة كاملة مع الجميع ويتولى فوراً إذا سقط DR. | [3.3.c](03-ip-routing.md#topic-3.3.c) |
| Backup port | Back | دور منفذ في RSTP: احتياطي لمنفذ معيّن على السويتش نفسه في مقطع مشترك؛ نادر في الشبكات الحديثة. | [2.5.b](02-switching-and-access.md#topic-2.5.b) |
| Backup (VRRP state) | — | حالة الراوتر الاحتياطي في VRRP الذي ينتظر انقطاع إعلانات Master. | [3.4](03-ip-routing.md#topic-3.4) |
| Band selection | — | اختيار النطاق (2.4 أو 5 أو 6 GHz) لكل خدمة حسب العملاء والمدى والسعة. | [1.5.a](01-infrastructure-and-connectivity.md#topic-1.5.a) |
| Band steering | Band Select | ميزة تدفع العملاء ثنائيي النطاق إلى 5 أو 6 GHz بتأخير الرد عليهم في 2.4 GHz. | [1.5.a](01-infrastructure-and-connectivity.md#topic-1.5.a) |
| Bare-metal | — | تشغيل نظام أو مشرف افتراضي مباشرة على العتاد دون نظام مضيف تحته. | [1.2](01-infrastructure-and-connectivity.md#topic-1.2) |
| Beacon | — | إطار إدارة ترسله نقطة الوصول دورياً لكل SSID يعلن وجودها وقدراتها؛ كثرة الـ SSIDs تستهلك وقت البث. | [1.5.d](01-infrastructure-and-connectivity.md#topic-1.5.d) |
| Binding table | — | جدول DHCP Snooping الذي يربط MAC وIP وVLAN والمنفذ ومدة الإيجار؛ تعتمد عليه DAI وIP Source Guard. | [4.7.a](04-services-and-security.md#topic-4.7.a) |
| Black-holing | — | إسقاط حركة وجهة ما عمداً بتوجيهها إلى Null0، مثل مسار مضيف لعنوان يتعرض لهجوم. | [3.2.c](03-ip-routing.md#topic-3.2.c) |
| Bluetooth | — | تقنية لاسلكية قصيرة المدى تعمل في 2.4 GHz ومصدر شائع للتداخل غير اللاسلكي فيه. | [1.5.a](01-infrastructure-and-connectivity.md#topic-1.5.a) |
| Bootflash | — | نظام الملفات الذي يحمل صور IOS XE وملفات الإعداد المنسوخة. | [4.2](04-services-and-security.md#topic-4.2) |
| Bottom-up / Top-down | — | طريقتا استكشاف الأعطال: من الطبقة الفيزيائية صعوداً، أو من التطبيق نزولاً. | [2.4](02-switching-and-access.md#topic-2.4) |
| BPDU | BPDU | رسالة STP بين السويتشات تحمل معرف الجذر والتكلفة؛ تُرسل كل ثانيتين (Hello). | [2.5.a](02-switching-and-access.md#topic-2.5.a) |
| BPDU guard | — | حماية على منافذ الأطراف: إذا وصلها BPDU تضع المنفذ في err-disabled فوراً. | [2.5.d](02-switching-and-access.md#topic-2.5.d) |
| Bridge (container networking) | — | سويتش برمجي داخل مضيف الحاويات (مثل docker0) تتصل به الحاويات وتخرج عبر NAT. | [1.2](01-infrastructure-and-connectivity.md#topic-1.2) |
| Bridge ID | BID | معرف السويتش في STP: أولوية (افتراضياً 32768) مضافاً إليها Extended System ID (رقم VLAN)، ثم عنوان MAC؛ الأقل يصبح الجذر. | [2.5.a](02-switching-and-access.md#topic-2.5.a) |
| Broadcast address | — | آخر عنوان في الشبكة الفرعية (كل بتات المضيف 1)؛ لا يُعطى لجهاز. | [1.3](01-infrastructure-and-connectivity.md#topic-1.3) |
| Broadcast network type | — | نوع شبكة OSPF الافتراضي على Ethernet؛ يجري فيه انتخاب DR/BDR وهلو كل 10 ثوانٍ. | [3.3.c](03-ip-routing.md#topic-3.3.c) |
| Broken (STP) | BKN | حالة منفذ معطل بسبب عدم اتساق، مثل *ROOT_Inc أو *LOOP_Inc. | [2.5.b](02-switching-and-access.md#topic-2.5.b) |
| BSSID | BSSID | عنوان MAC الذي تستخدمه نقطة الوصول لكل SSID على كل راديو؛ يظهر في مخرجات العميل. | [1.6](01-infrastructure-and-connectivity.md#topic-1.6) |
| Buffer (logging) | — | ذاكرة داخلية للسجلات تُعرض بالأمر show logging؛ حجمها ومستواها يضبطان بالأمر logging buffered. | [2.4](02-switching-and-access.md#topic-2.4) |
| Bundle mode | — | طريقة تشغيل IOS XE من ملف .bin واحد عبر boot system؛ أبطأ إقلاعاً من Install mode. | [4.2](04-services-and-security.md#topic-4.2) |

<a id="a1-c"></a>

### C

| المصطلح (English) | الاختصار | المعنى بالعربية | انظر القسم |
|---|---|---|---|
| Cable types | — | أنواع الكابلات: نحاس مزدوج مجدول (UTP/STP) بفئاته، وألياف أحادية النمط ومتعددة الأنماط، ولكل منها حد مسافة. | [1.1](01-infrastructure-and-connectivity.md#topic-1.1) |
| Cache (DNS) | — | احتفاظ الخادم التكراري أو العميل بالإجابات لمدة TTL؛ سبب شائع لرؤية عنوان قديم بعد تغيير سجل. | [4.4](04-services-and-security.md#topic-4.4) |
| Capability codes | — | رموز قدرات الجار في CDP وLLDP مثل R (راوتر) وS (سويتش) وP أو T (هاتف) وW (نقطة وصول). | [2.3](02-switching-and-access.md#topic-2.3) |
| Capacity planning | — | تخطيط السعة بناءً على اتجاهات الاستخدام المجمعة بالـ SNMP مثل عدادات الواجهات. | [5.4](05-ai-operations-management.md#topic-5.4) |
| Captive portal | — | صفحة ويب تعترض العميل على شبكة الضيوف قبل السماح له بالخروج؛ لا تشفر الهواء بنفسها. | [1.5.c](01-infrastructure-and-connectivity.md#topic-1.5.c) |
| CAPWAP | CAPWAP | النفق بين نقطة الوصول خفيفة الوزن والمتحكم: UDP 5246 للتحكم و5247 للبيانات. | [2.2.b](02-switching-and-access.md#topic-2.2.b) |
| Cat5e/Cat6/Cat6a | — | فئات كابلات UTP؛ Cat6a تدعم 10 Gbps حتى 100 متر. | [1.1](01-infrastructure-and-connectivity.md#topic-1.1) |
| Catalyst Center | — | متحكم Cisco للشبكة المؤسسية (DNA Center سابقاً) يقدم الأتمتة والضمان من نقطة مركزية. | [5.3](05-ai-operations-management.md#topic-5.3) |
| CCMP | CCMP | آلية التشفير والسلامة المبنية على AES في WPA2 وWPA3. | [1.5.c](01-infrastructure-and-connectivity.md#topic-1.5.c) |
| CDP | CDP | بروتوكول اكتشاف الجيران من Cisco في الطبقة الثانية؛ يرسل كل 60 ثانية ومدة الاحتفاظ 180 ثانية. | [2.3](02-switching-and-access.md#topic-2.3) |
| CGNAT (100.64.0.0/10) | CGNAT | نطاق العناوين المشتركة الذي يستخدمه المزود بين NAT الخاص به والعملاء؛ ليس من نطاقات RFC 1918. | [1.3](01-infrastructure-and-connectivity.md#topic-1.3) |
| Channel bonding | — | دمج قنوات 20 MHz متجاورة لتكوين قناة أعرض (40/80/160/320 MHz) فترتفع السرعة وتقل القنوات المتاحة. | [1.5.a](01-infrastructure-and-connectivity.md#topic-1.5.a) |
| Channel plan | — | توزيع القنوات على نقاط الوصول بحيث لا تتجاور نقطتان على القناة نفسها. | [1.5.a](01-infrastructure-and-connectivity.md#topic-1.5.a) |
| Channel utilization | — | نسبة الوقت الذي تكون فيه القناة مشغولة؛ ارتفاعها مع RSSI جيد يشير إلى تداخل القناة نفسها أو عملاء بطيئين. | [1.5.d](01-infrastructure-and-connectivity.md#topic-1.5.d) |
| Channel width | — | عرض القناة بالميغاهرتز؛ الأعرض أسرع لكنه يقلل عدد القنوات المستقلة ويزيد التداخل. | [1.5.a](01-infrastructure-and-connectivity.md#topic-1.5.a) |
| Chassis ID | — | معرف الجهاز في LLDP، وقد يكون عنوان MAC أو اسماً. | [2.3](02-switching-and-access.md#topic-2.3) |
| Child SA | — | في IKEv2: الاقتران الأمني الذي يحمل بيانات المستخدم المشفرة (المقابل لـ IPsec SA). | [4.5](04-services-and-security.md#topic-4.5) |
| CI/CD | CI/CD | خط آلي يختبر التغيير عند الدمج ثم يطبقه؛ يكمل IaC. | [5.3](05-ai-operations-management.md#topic-5.3) |
| Cipher | — | خوارزمية التشفير المتفق عليها، وتظهر في مخرجات العميل مثل CCMP أو GCMP. | [1.6](01-infrastructure-and-connectivity.md#topic-1.6) |
| Class (PoE) | — | فئة القدرة التي يعلنها الجهاز المغذى، مثل الفئة 3 حتى 15.4 W والفئة 4 حتى 30 W. | [2.2.a](02-switching-and-access.md#topic-2.2.a) |
| CleanAir | — | ميزة Cisco لتحليل الطيف في نقاط الوصول وتحديد مصادر التداخل. | [1.5.d](01-infrastructure-and-connectivity.md#topic-1.5.d) |
| Clone | — | نسخة من آلة افتراضية؛ إذا لم يُغير عنوان MAC تتكرر العناوين ويحدث MAC flapping. | [1.2](01-infrastructure-and-connectivity.md#topic-1.2) |
| Closed-loop remediation | — | دورة يكتشف فيها النظام المشكلة ويصلحها ويتحقق ذاتياً؛ تحتاج ضوابط صارمة. | [5.1](05-ai-operations-management.md#topic-5.1) |
| Cloud-based management | — | إدارة الأجهزة من لوحة سحابية يقدمها المورد؛ الأجهزة تتصل بالسحابة ولا تحتاج متحكماً محلياً. | [5.3](05-ai-operations-management.md#topic-5.3) |
| CNAME record | CNAME | سجل DNS يجعل الاسم اسماً مستعاراً لاسم آخر؛ لا يجوز وضعه في قمة المنطقة ولا بجانبه سجلات أخرى بالاسم نفسه. | [4.4](04-services-and-security.md#topic-4.4) |
| Co-channel interference | CCI | تداخل نقاط وصول على القناة نفسها تسمع بعضها فتتقاسم وقت البث. | [1.5.d](01-infrastructure-and-connectivity.md#topic-1.5.d) |
| Collection (Ansible) | — | حزمة تضم وحدات ومحللات لمنصة، مثل cisco.ios، تُثبت بالأمر ansible-galaxy collection install. | [5.5](05-ai-operations-management.md#topic-5.5) |
| Collisions | — | تصادم الإطارات في الاتجاه النصفي؛ على رابط Full-duplex يدل وجودها على مشكلة، والمتأخرة منها على عدم تطابق الاتجاه أو طول زائد. | [1.1](01-infrastructure-and-connectivity.md#topic-1.1) |
| Command authorization | — | تفويض كل أمر عبر TACACS+ قبل تنفيذه؛ أداة لحصر حساب الوكيل في أوامر show. | [5.1](05-ai-operations-management.md#topic-5.1) |
| Compliance | — | التحقق من مطابقة الإعدادات للمعايير والسياسة؛ استخدام شائع للوكلاء والأتمتة. | [5.1](05-ai-operations-management.md#topic-5.1) |
| Confidential (data class) | — | تصنيف بيانات حساسة لا تُرسل إلا لأداة ذكاء اصطناعي معتمدة لها وبعد إخفاء الأسرار. | [5.2](05-ai-operations-management.md#topic-5.2) |
| Confidentiality | — | منع غير المصرح لهم من قراءة البيانات بتشفيرها؛ ما ينقص TFTP وFTP ويوفره SCP وSFTP. | [4.2](04-services-and-security.md#topic-4.2) |
| Configuration drift | — | ابتعاد إعداد الجهاز الفعلي عن المصدر الموثوق بسبب تعديلات يدوية. | [5.3](05-ai-operations-management.md#topic-5.3) |
| Configuration management | — | إدارة إعدادات الأجهزة بشكل مركزي ومتكرر وموثق، وهو ما تقدمه أدوات مثل Ansible. | [5.5](05-ai-operations-management.md#topic-5.5) |
| Conflict (DHCP) | — | عنوان وجده الخادم مستخدماً (بـ ping أو gratuitous ARP)؛ يُستبعد من التوزيع حتى يُمسح بالأمر clear ip dhcp conflict. | [1.7](01-infrastructure-and-connectivity.md#topic-1.7) |
| Connected route | C | مسار الشبكة المتصلة بواجهة up/up بعنوان IP؛ قيمته الإدارية 0. | [3.1](03-ip-routing.md#topic-3.1) |
| Container | — | عملية معزولة تشارك نواة المضيف وتحمل تطبيقها ومكتباتها فقط؛ أخف وأسرع إقلاعاً من الآلة الافتراضية. | [1.2](01-infrastructure-and-connectivity.md#topic-1.2) |
| Container engine/runtime | — | البرنامج الذي يشغل الحاويات من صورها ويدير شبكتها وتخزينها، مثل Docker أو containerd. | [1.2](01-infrastructure-and-connectivity.md#topic-1.2) |
| Container image | — | قالب للقراءة فقط يضم التطبيق واعتمادياته، تُشغَّل منه الحاويات. | [1.2](01-infrastructure-and-connectivity.md#topic-1.2) |
| Contention | — | تنافس الأجهزة على وسط لاسلكي مشترك؛ يزداد مع كثرة العملاء والتداخل ويرفع إعادة الإرسال. | [1.5.d](01-infrastructure-and-connectivity.md#topic-1.5.d) |
| Context (prompt) | — | البيانات التي تعطيها للنموذج ليعمل عليها، مثل مخرجات أمر أو إعداد بعد حجب الأسرار. | [5.2](05-ai-operations-management.md#topic-5.2) |
| Controller | — | برنامج مركزي يحمل نية الشبكة ويترجمها إلى إعدادات الأجهزة، مثل Catalyst Center أو WLC. | [5.3](05-ai-operations-management.md#topic-5.3) |
| Controller-based AP | Lightweight AP | نقطة وصول خفيفة الوزن تأخذ إعدادها من WLC عبر CAPWAP؛ منفذها Access في الوضع المحلي. | [2.2.b](02-switching-and-access.md#topic-2.2.b) |
| Controller-based management | — | إدارة الشبكة عبر متحكم يكشف واجهة Northbound للمهندس ويتحدث مع الأجهزة عبر واجهات Southbound. | [5.3](05-ai-operations-management.md#topic-5.3) |
| Control node | — | الجهاز الذي يُثبت عليه Ansible ويُشغل منه الأوامر وPlaybooks. | [5.5](05-ai-operations-management.md#topic-5.5) |
| Core layer | — | طبقة النواة في الحرم: توصيل سريع بين طبقات التوزيع دون سياسات ثقيلة. | [2.1.a](02-switching-and-access.md#topic-2.1.a) |
| CoS | CoS | قيمة الأولوية (3 بت) في وسم 802.1Q؛ الهاتف يضع CoS 5 للصوت. | [2.2.c](02-switching-and-access.md#topic-2.2.c) |
| Cost (OSPF) | — | مقياس OSPF لكل واجهة؛ الافتراضي يحسب من النطاق المرجعي 100 Mbps مقسوماً على سرعة الواجهة، ومجموع التكاليف هو المقياس. | [3.1](03-ip-routing.md#topic-3.1) |
| CRC | CRC | خطأ في التحقق من سلامة الإطار؛ ازدياده يدل غالباً على مشكلة فيزيائية: كابل أو موصل أو تداخل أو ضوء ضعيف. | [1.1](01-infrastructure-and-connectivity.md#topic-1.1) |
| Crossover cable | — | كابل يعكس أزواج الإرسال والاستقبال؛ كان لازماً بين جهازين متشابهين قبل Auto-MDIX. | [1.1](01-infrastructure-and-connectivity.md#topic-1.1) |
| Cross-stack EtherChannel | — | قناة EtherChannel أعضاؤها موزعون على سويتشين في Stack واحد لتحمل سقوط أحدهما. | [2.1.c](02-switching-and-access.md#topic-2.1.c) |
| Crypto map | — | الطريقة التقليدية في IOS لربط سياسة IPsec بواجهة، وتحدد الحركة المهمة بقائمة ACL. | [4.5](04-services-and-security.md#topic-4.5) |

<a id="a1-d"></a>

### D

| المصطلح (English) | الاختصار | المعنى بالعربية | انظر القسم |
|---|---|---|---|
| DAD (Duplicate Address Detection) | DAD | فحص IPv6 يرسل فيه الجهاز Neighbor Solicitation لعنوانه قبل استخدامه؛ إذا رد أحد يظهر العنوان [DUP]. | [1.4](01-infrastructure-and-connectivity.md#topic-1.4) |
| Data classification | — | تصنيف البيانات (عام، داخلي، سري، مقيد) لتقرير ما يجوز إرساله إلى أداة ذكاء اصطناعي وأي أداة. | [5.2](05-ai-operations-management.md#topic-5.2) |
| Data plane | — | الجزء الذي يمرر الحزم فعلياً اعتماداً على الجداول التي يبنيها مستوى التحكم. | [5.3](05-ai-operations-management.md#topic-5.3) |
| DBD (Database Description) | DBD | رسائل OSPF في حالتي ExStart وExchange تلخص محتوى قاعدة البيانات. | [3.3.a](03-ip-routing.md#topic-3.3.a) |
| dBi | dBi | كسب الهوائي مقارنة بهوائي نظري متساوي الاتجاهات؛ يدخل في حساب EIRP. | [1.5.b](01-infrastructure-and-connectivity.md#topic-1.5.b) |
| dBm | dBm | وحدة قدرة لوغاريتمية نسبة إلى 1 mW: 0 dBm = 1 mW، وكل +3 dB تضاعف القدرة و+10 dB تضربها في 10. | [1.5.b](01-infrastructure-and-connectivity.md#topic-1.5.b) |
| DCA | DCA | تعيين القنوات الديناميكي في RRM: يختار المتحكم قنوات نقاط الوصول تلقائياً. | [1.5.a](01-infrastructure-and-connectivity.md#topic-1.5.a) |
| Dead interval | — | مدة انتظار OSPF قبل إعلان سقوط الجار (افتراضياً 40 ثانية على Ethernet)؛ يجب أن تتطابق مع الجار. | [3.3.a](03-ip-routing.md#topic-3.3.a) |
| Debugging (level 7) | — | أعلى رقم في مستويات Syslog (أقلها خطورة) وأكثرها تفصيلاً؛ استخدامه على الكونسول في الإنتاج قد يثقل المعالج. | [5.6](05-ai-operations-management.md#topic-5.6) |
| Declarative | — | أسلوب تصف فيه الحالة المطلوبة لا الخطوات، وتتكفل الأداة بالوصول إليها؛ أساس IaC. | [5.3](05-ai-operations-management.md#topic-5.3) |
| Default gateway | — | عنوان الراوتر الذي يرسل إليه المضيف كل حركة خارج شبكته؛ يجب أن يكون داخل شبكة المضيف. | [1.3](01-infrastructure-and-connectivity.md#topic-1.3) |
| Default route | — | المسار 0.0.0.0/0 أو ::/0 الذي يطابق كل الوجهات بأقصر بادئة، ويُستخدم عندما لا يوجد مسار أدق. | [3.2.a](03-ip-routing.md#topic-3.2.a) |
| Deprecated | — | مهمل: معيار لم يعد مقبولاً أمنياً مثل WEP وTKIP، ولا يُستخدم في تصميم جديد. | [1.5.c](01-infrastructure-and-connectivity.md#topic-1.5.c) |
| Designated port | Desg | دور منفذ STP: المنفذ الذي يرسل BPDUs ويمرر الحركة نحو مقطع ما؛ لكل مقطع منفذ معيّن واحد، وكل منافذ جسر الجذر معيّنة. | [2.5.a](02-switching-and-access.md#topic-2.5.a) |
| Designated router | DR | الراوتر المنتخب على شبكة OSPF متعددة الوصول؛ يبني علاقة كاملة مع الجميع ويصدر الـ Network LSA، والانتخاب غير استباقي. | [3.3.c](03-ip-routing.md#topic-3.3.c) |
| Desired state | — | الحالة المطلوبة المكتوبة في مستودع الكود، التي تسعى أداة الأتمتة لجعل الأجهزة تطابقها. | [5.3](05-ai-operations-management.md#topic-5.3) |
| Device-based management | — | الإدارة التقليدية: الدخول إلى كل جهاز على حدة بـ SSH أو الكونسول وإعداده يدوياً. | [5.3](05-ai-operations-management.md#topic-5.3) |
| Device role (RA guard) | — | إعداد في سياسة RA Guard له قيمتان: host تسقط إعلانات الراوتر الواصلة إلى المنفذ، وrouter تسمح بها. | [4.7.d](04-services-and-security.md#topic-4.7.d) |
| DFS | DFS | اختيار التردد الديناميكي في قنوات 5 GHz المشتركة مع الرادار: على نقطة الوصول أن تغادر القناة فوراً إذا رصدت رادار. | [1.5.a](01-infrastructure-and-connectivity.md#topic-1.5.a) |
| DHCP | DHCP | بروتوكول التوزيع التلقائي لعنوان IPv4 والقناع والبوابة وDNS؛ العميل على UDP 68 والخادم على UDP 67. | [1.7](01-infrastructure-and-connectivity.md#topic-1.7) |
| DHCP relay agent | — | واجهة راوتر أو SVI تحمل ip helper-address، تحول بث DHCP إلى رسالة Unicast نحو الخادم وتضع عنوانها في giaddr. | [1.7](01-infrastructure-and-connectivity.md#topic-1.7) |
| DHCP snooping | — | ميزة سويتش تقسم المنافذ إلى موثوقة وغير موثوقة، وتسقط رسائل الخادم (OFFER/ACK) الواصلة من منافذ غير موثوقة، وتبني جدول الربط. | [4.7.a](04-services-and-security.md#topic-4.7.a) |
| DHCP starvation | — | هجوم يستنزف عناوين النطاق بطلبات من عناوين MAC مزيفة؛ يُخفف بحد المعدل وPort Security. | [4.7.a](04-services-and-security.md#topic-4.7.a) |
| DHCPv6 Guard | — | ميزة من IPv6 First Hop Security تمنع رسائل خوادم DHCPv6 المزيفة على منافذ المستخدمين. | [4.7.d](04-services-and-security.md#topic-4.7.d) |
| Diffie-Hellman | DH | طريقة لتوليد مفتاح سري مشترك عبر شبكة غير آمنة؛ تستخدمها IKE. | [4.5](04-services-and-security.md#topic-4.5) |
| Diffraction | — | انحناء الموجة حول حواف العوائق، فتصل بعض الإشارة إلى ما خلفها. | [1.5.b](01-infrastructure-and-connectivity.md#topic-1.5.b) |
| Digital twin | — | نسخة افتراضية من الشبكة يُختبر فيها التغيير قبل تطبيقه على الإنتاج. | [5.1](05-ai-operations-management.md#topic-5.1) |
| Dijkstra (SPF) | SPF | الخوارزمية التي يحسب بها OSPF أقصر مسار إلى كل شبكة من قاعدة حالة الروابط. | [3.3.a](03-ip-routing.md#topic-3.3.a) |
| Directional antenna | — | هوائي يركز الطاقة في اتجاه واحد بكسب أعلى، للممرات أو الروابط بين المباني. | [1.5.b](01-infrastructure-and-connectivity.md#topic-1.5.b) |
| Disabled (STP role) | — | منفذ مغلق إدارياً أو لا يعمل، فلا يشارك في الشجرة. | [2.5.b](02-switching-and-access.md#topic-2.5.b) |
| Discarding (RSTP state) | — | حالة RSTP التي تجمع حالتي Blocking وListening القديمتين: المنفذ لا يمرر بيانات ولا يتعلم عناوين. | [2.5.b](02-switching-and-access.md#topic-2.5.b) |
| Discard route | Null0 | مسار ثابت نحو Null0 يسقط الحزم بصمت؛ يُستخدم مع التلخيص لمنع الحلقات. | [3.2.b](03-ip-routing.md#topic-3.2.b) |
| Distribution layer | — | طبقة التوزيع في الحرم: تجمع سويتشات الوصول وتحمل SVIs والسياسات وFHRP. | [2.1.a](02-switching-and-access.md#topic-2.1.a) |
| Divide and conquer | — | طريقة استكشاف أعطال تبدأ من الطبقة الوسطى (غالباً ping) ثم تتجه إلى أعلى أو أسفل حسب النتيجة. | [2.4](02-switching-and-access.md#topic-2.4) |
| DMVPN | DMVPN | تصميم Cisco لأنفاق ديناميكية بين الفروع فوق GRE وIPsec. | [4.5](04-services-and-security.md#topic-4.5) |
| DNS | DNS | نظام أسماء النطاقات: يحول الأسماء إلى عناوين وبالعكس؛ يستخدم UDP/TCP 53. | [4.4](04-services-and-security.md#topic-4.4) |
| Docker | — | منصة شائعة لبناء الحاويات وتشغيلها؛ تنشئ جسر docker0 افتراضياً. | [1.2](01-infrastructure-and-connectivity.md#topic-1.2) |
| DOM/DDM | DOM | مراقبة الوحدة الضوئية الرقمية: تعرض الحرارة والجهد وقدرة الإرسال والاستقبال بالـ dBm مع حدود الإنذار. | [1.1](01-infrastructure-and-connectivity.md#topic-1.1) |
| DORA | DORA | تسلسل رسائل DHCP بالترتيب: Discover ثم Offer ثم Request ثم Acknowledge. | [1.7](01-infrastructure-and-connectivity.md#topic-1.7) |
| Double tagging | — | هجوم قفز VLAN يضع وسمين 802.1Q مستغلاً تطابق الـ VLAN التي يتصل بها المهاجم مع الـ Native VLAN؛ يُمنع بجعل الـ Native VLAN غير مستخدمة. | [2.1.b](02-switching-and-access.md#topic-2.1.b) |
| DROTHER | — | راوتر OSPF على شبكة بث ليس DR ولا BDR؛ يبقى مع أمثاله في حالة 2WAY ويصل إلى FULL مع DR وBDR فقط. | [3.3.c](03-ip-routing.md#topic-3.3.c) |
| DSCP | DSCP | حقل 6 بت في رأس IP لتعليم الأولوية؛ الصوت يُعلَّم EF (46). | [2.2.c](02-switching-and-access.md#topic-2.2.c) |
| DTP | DTP | بروتوكول Cisco لتفاوض Trunk تلقائياً (dynamic auto/desirable)؛ يوصى بتعطيله بـ switchport nonegotiate. | [2.1.b](02-switching-and-access.md#topic-2.1.b) |
| Duplex mismatch | — | طرف Full وآخر Half على الرابط نفسه؛ يظهر بطئاً وتصادمات متأخرة على طرف Half وأخطاء CRC على الآخر. | [1.1](01-infrastructure-and-connectivity.md#topic-1.1) |
| Dynamic ARP Inspection | DAI | ميزة تفحص رسائل ARP على المنافذ غير الموثوقة وتقارنها بجدول DHCP Snooping أو ARP ACL، وتسقط المزيف منها لمنع تسميم ARP. | [4.7.b](04-services-and-security.md#topic-4.7.b) |
| Dynamic NAT | — | ترجمة عناوين داخلية إلى عناوين من مجموعة عامة واحداً لواحد حسب الطلب. | [4.3](04-services-and-security.md#topic-4.3) |
| Dynamic secure address | — | عنوان MAC آمن تعلمه Port Security ديناميكياً ولا يُحفظ في الإعداد. | [4.7.e](04-services-and-security.md#topic-4.7.e) |

<a id="a1-e"></a>

### E

| المصطلح (English) | الاختصار | المعنى بالعربية | انظر القسم |
|---|---|---|---|
| EAP | EAP | بروتوكول المصادقة القابل للتوسيع الذي يحمل حوار المصادقة في 802.1X بين العميل وخادم RADIUS. | [1.5.c](01-infrastructure-and-connectivity.md#topic-1.5.c) |
| EAP-TLS | — | طريقة EAP تعتمد على شهادة للعميل والخادم؛ الأقوى في 802.1X. | [1.5.c](01-infrastructure-and-connectivity.md#topic-1.5.c) |
| Edge port | — | منفذ طرفي في RSTP (PortFast) يدخل Forwarding فوراً ولا يولد تغيير طوبولوجيا؛ يفقد الصفة إذا وصله BPDU. | [2.5.b](02-switching-and-access.md#topic-2.5.b) |
| Edge trunk | — | منفذ Trunk نحو مضيف افتراضي أو جدار ناري يُعامل كطرف بـ spanning-tree portfast edge trunk. | [2.5.c](02-switching-and-access.md#topic-2.5.c) |
| EIRP | EIRP | القدرة المشعة الفعلية من الهوائي: قدرة المرسل − فقد الكابلات + كسب الهوائي. | [1.5.b](01-infrastructure-and-connectivity.md#topic-1.5.b) |
| Embedded Packet Capture | EPC | التقاط الحزم داخل جهاز IOS XE بالأوامر monitor capture دون جهاز خارجي. | [2.4](02-switching-and-access.md#topic-2.4) |
| Emergencies/Alerts/Critical (0–2) | — | أخطر مستويات Syslog: النظام غير صالح، ثم إجراء فوري، ثم حالة حرجة. | [5.6](05-ai-operations-management.md#topic-5.6) |
| EMI | EMI | تداخل كهرومغناطيسي من محركات أو كابلات كهرباء يفسد الإشارة في الكابل النحاسي فتظهر أخطاء CRC. | [1.1](01-infrastructure-and-connectivity.md#topic-1.1) |
| Encapsulating Security Payload | ESP | بروتوكول IPsec رقم 50 يوفر التشفير والسلامة والتحقق؛ هو المستخدم عملياً في كل VPN اليوم. | [4.5](04-services-and-security.md#topic-4.5) |
| Encryption | — | تحويل البيانات إلى صيغة لا يقرؤها إلا من يملك المفتاح. | [1.5.c](01-infrastructure-and-connectivity.md#topic-1.5.c) |
| Engine ID | — | معرف فريد لوكيل SNMPv3 تُربط به مفاتيح المستخدم. | [5.4](05-ai-operations-management.md#topic-5.4) |
| Enhanced Open | OWE | الاسم التجاري لـ OWE: تشفير الشبكات المفتوحة دون كلمة مرور. | [1.5.c](01-infrastructure-and-connectivity.md#topic-1.5.c) |
| Enterprise mode (WPA) | — | الوضع WPA2/WPA3-Enterprise: مصادقة كل مستخدم بـ 802.1X وRADIUS بدل كلمة مرور مشتركة. | [1.5.c](01-infrastructure-and-connectivity.md#topic-1.5.c) |
| err-disabled | — | حالة يغلق فيها السويتش المنفذ تلقائياً بسبب مخالفة (BPDU guard أو Port Security أو storm-control...)؛ يعود بـ shutdown/no shutdown أو errdisable recovery. | [2.5.d](02-switching-and-access.md#topic-2.5.d) |
| errdisable recovery | — | إعادة تشغيل المنافذ المعطلة تلقائياً بعد مدة لسبب محدد. | [2.5.d](02-switching-and-access.md#topic-2.5.d) |
| Errors/Warnings/Notifications (3–5) | — | المستويات الوسطى في Syslog؛ رسائل UPDOWN للرابط مستوى 3 ولبروتوكول الخط مستوى 5. | [5.6](05-ai-operations-management.md#topic-5.6) |
| ESXi | — | مشرف افتراضي من النوع الأول من VMware. | [1.2](01-infrastructure-and-connectivity.md#topic-1.2) |
| EtherChannel | — | تجميع عدة روابط فيزيائية في رابط منطقي واحد (Port-channel) يراه STP رابطاً واحداً. | [2.1.c](02-switching-and-access.md#topic-2.1.c) |
| EtherType | — | حقل في إطار Ethernet يحدد بروتوكول الطبقة الأعلى؛ في الإطار الموسوم تسبقه قيمة TPID 0x8100. | [2.1.b](02-switching-and-access.md#topic-2.1.b) |
| EUI-64 (modified) | EUI-64 | طريقة اشتقاق معرف الواجهة في IPv6 من MAC: يُقسم MAC نصفين ويُدرج FFFE بينهما ويُقلب البت السابع. | [1.4](01-infrastructure-and-connectivity.md#topic-1.4) |
| Examples / Few-shot | — | إعطاء النموذج مثالاً أو أكثر على المدخل والمخرج المطلوب ليقلد الصيغة. | [5.2](05-ai-operations-management.md#topic-5.2) |
| Excessive agency | — | خطر منح الوكيل صلاحيات أو أدوات أكثر مما يلزم فيستطيع ضرراً كبيراً عند خطأ أو تلاعب. | [5.1](05-ai-operations-management.md#topic-5.1) |
| Exec-timeout | — | مدة الخمول التي تُقطع بعدها جلسة الكونسول أو VTY. | [4.1](04-services-and-security.md#topic-4.1) |
| Exit interface | — | الواجهة التي تخرج منها الحزمة نحو القفزة التالية. | [3.1](03-ip-routing.md#topic-3.1) |
| ExStart/Exchange/Loading | — | حالات OSPF بين 2WAY وFULL: اختيار Master/Slave، ثم تبادل DBD، ثم طلب الـ LSAs الناقصة؛ التعلق في ExStart غالباً عدم تطابق MTU. | [3.3.a](03-ip-routing.md#topic-3.3.a) |
| Extended ACL | — | قائمة تطابق المصدر والوجهة والبروتوكول والمنافذ؛ أرقامها 100–199 و2000–2699، وتوضع قرب المصدر. | [4.6](04-services-and-security.md#topic-4.6) |
| Extended ping | — | أمر ping بخيارات إضافية: عنوان أو واجهة مصدر، وعدد الحزم، والحجم، وبت DF؛ مهم لاختبار طريق العودة. | [2.4](02-switching-and-access.md#topic-2.4) |
| Extended System ID | — | رقم VLAN المضاف إلى أولوية الجسر في PVST+، فتظهر الأولوية مثلاً 32778 = 32768 + 10. | [2.5.a](02-switching-and-access.md#topic-2.5.a) |
| Extension headers | — | رؤوس IPv6 إضافية قد يستغلها المهاجم لإخفاء RA عن الفحص البسيط في RA Guard. | [4.7.d](04-services-and-security.md#topic-4.7.d) |

<a id="a1-f"></a>

### F

| المصطلح (English) | الاختصار | المعنى بالعربية | انظر القسم |
|---|---|---|---|
| Facility (syslog) | — | في رسالة IOS: اسم المكون الذي أصدرها مثل LINK أو OSPF؛ وفي بروتوكول Syslog: قيمة مثل local0–local7 لفرز الرسائل على الخادم. | [5.6](05-ai-operations-management.md#topic-5.6) |
| Failover link | — | وصلة مخصصة بين زوج أجهزة الأمان لتبادل الحالة والنبض؛ توضع في VLAN خاصة بها. | [2.2.e](02-switching-and-access.md#topic-2.2.e) |
| FHRP | FHRP | بروتوكولات التكرار في البوابة الأولى (HSRP وVRRP) التي تقدم للمضيفين بوابة افتراضية لا تسقط بسقوط راوتر واحد. | [3.4](03-ip-routing.md#topic-3.4) |
| FIB | FIB | جدول التمرير المشتق من جدول التوجيه في CEF؛ يُعرض بالأمر show ip cef. | [3.1](03-ip-routing.md#topic-3.1) |
| Filtering (storm control) | — | إسقاط نوع الحركة على المنفذ حين يتجاوز الحد الأعلى، حتى تهبط دون الحد الأدنى. | [4.7.c](04-services-and-security.md#topic-4.7.c) |
| Firewall/NGFW | NGFW | جدار ناري من الجيل التالي يفحص التطبيقات والتهديدات؛ يتصل بالسويتش عادة عبر Port-channel Trunk. | [2.2.e](02-switching-and-access.md#topic-2.2.e) |
| Flapping | — | تذبذب الواجهة صعوداً وهبوطاً بشكل متكرر، غالباً بسبب كابل أو وحدة ضوئية سيئة. | [1.1](01-infrastructure-and-connectivity.md#topic-1.1) |
| Floating static route | — | مسار ثابت بمسافة إدارية أعلى من المسار الأساسي، يبقى خارج الجدول حتى يختفي الأساسي. | [3.2.d](03-ip-routing.md#topic-3.2.d) |
| Flooding | — | إرسال إطار من كل منافذ الـ VLAN عدا المنفذ الذي وصل منه؛ يحدث للبث وللعناوين غير المعروفة، وتغيير الطوبولوجيا يزيده. | [2.5.c](02-switching-and-access.md#topic-2.5.c) |
| Follow the path | — | تتبع مسار الحزمة جهازاً بجهاز من المصدر إلى الوجهة لإيجاد نقطة التوقف. | [2.4](02-switching-and-access.md#topic-2.4) |
| Forward Delay | — | مؤقت في STP بصيغته الكلاسيكية (15 ثانية) لكل من Listening وLearning؛ RSTP لا يعتمد عليه على الروابط نقطة إلى نقطة. | [2.5.b](02-switching-and-access.md#topic-2.5.b) |
| Forwarding (STP state) | FWD | حالة منفذ يمرر البيانات ويتعلم عناوين MAC. | [2.5.b](02-switching-and-access.md#topic-2.5.b) |
| Forward secrecy | — | خاصية تضمن أن كشف كلمة المرور لاحقاً لا يكشف الجلسات المسجلة سابقاً؛ يوفرها SAE في WPA3. | [1.5.c](01-infrastructure-and-connectivity.md#topic-1.5.c) |
| Free Space Path Loss | FSPL | ضعف الإشارة الطبيعي مع المسافة والتردد حتى دون عوائق؛ الترددات الأعلى تفقد أكثر. | [1.5.b](01-infrastructure-and-connectivity.md#topic-1.5.b) |
| Frequency | — | عدد دورات الموجة في الثانية بالهرتز؛ Wi-Fi يعمل في 2.4 و5 و6 GHz. | [1.5.b](01-infrastructure-and-connectivity.md#topic-1.5.b) |
| Full (OSPF state) | FULL | الحالة النهائية للجوار: قاعدتا البيانات متطابقتان. | [3.3.a](03-ip-routing.md#topic-3.3.a) |
| Fully specified static route | — | مسار ثابت يذكر واجهة الخروج والقفزة التالية معاً؛ ضروري مع IPv6 link-local. | [3.2.a](03-ip-routing.md#topic-3.2.a) |

<a id="a1-g"></a>

### G

| المصطلح (English) | الاختصار | المعنى بالعربية | انظر القسم |
|---|---|---|---|
| Gateway of last resort | — | السطر في show ip route الذي يبين المسار الافتراضي المختار، أو «is not set» عند غيابه. | [3.1](03-ip-routing.md#topic-3.1) |
| GCMP | GCMP | تشفير AES بوضع GCM؛ GCMP-256 هو تشفير وضع WPA3-Enterprise بقوة 192 بت، وتدعمه أجهزة Wi-Fi 6 وWi-Fi 7 كثيرة، بينما يبقى CCMP هو الأساس في WPA2 وWPA3-Personal. | [1.5.c](01-infrastructure-and-connectivity.md#topic-1.5.c) |
| GenAI assistant | — | مساعد محادثة يجيب ويقترح فقط ولا ينفذ شيئاً بنفسه، بخلاف الوكيل. | [5.1](05-ai-operations-management.md#topic-5.1) |
| Generative AI | GenAI | نماذج تنتج نصاً أو كوداً جديداً من الطلب، مثل شرح مخرجات أو مسودة إعداد؛ تحتاج مراجعة لأنها قد تخطئ بثقة. | [5.2](05-ai-operations-management.md#topic-5.2) |
| GetBulk | — | عملية SNMPv2c/v3 لجلب كمية كبيرة من الكائنات في طلب واحد. | [5.4](05-ai-operations-management.md#topic-5.4) |
| Get/Set (SNMP) | — | عمليتان في SNMP: تقرأ Get قيمة OID، وتغيرها Set (نادراً ما تُفعل في الإنتاج). | [5.4](05-ai-operations-management.md#topic-5.4) |
| giaddr | — | حقل في رسالة DHCP يضع فيه وكيل الترحيل عنوان واجهته، فيختار الخادم النطاق الذي يحتويه ويرسل الرد إليه. | [1.7](01-infrastructure-and-connectivity.md#topic-1.7) |
| Git | — | نظام التحكم بالإصدارات الموزع الذي يحفظ ملفات IaC بسجل كامل. | [5.3](05-ai-operations-management.md#topic-5.3) |
| Global routing prefix | — | الجزء الأول من عنوان IPv6 العام الذي يخصصه المزود أو السجل للمؤسسة (مثل /48). | [1.4](01-infrastructure-and-connectivity.md#topic-1.4) |
| Global unicast address | GUA | عنوان IPv6 عام قابل للتوجيه من 2000::/3. | [1.4](01-infrastructure-and-connectivity.md#topic-1.4) |
| Glue record | — | سجل A أو AAAA لخادم الأسماء داخل المنطقة الأم، لازم عندما يكون اسم خادم NS داخل المنطقة التي يخدمها. | [4.4](04-services-and-security.md#topic-4.4) |
| Gratuitous ARP | — | رسالة ARP غير مطلوبة يعلن بها جهاز عنوانه؛ يستخدمها الجدار الاحتياطي عند تولي الدور. | [2.2.e](02-switching-and-access.md#topic-2.2.e) |
| GRE | GRE | نفق تغليف عام يحمل المتعدد وبروتوكولات التوجيه؛ لا يشفر، فيُحمى بـ IPsec. | [4.5](04-services-and-security.md#topic-4.5) |
| GTK | GTK | مفتاح المجموعة لتشفير البث والمتعدد في الشبكة اللاسلكية، يُسلَّم في المصافحة الرباعية. | [1.5.c](01-infrastructure-and-connectivity.md#topic-1.5.c) |
| Guardrails | — | ضوابط تقيد الوكيل: أدوات مسموحة، وحدود خطوات وأجهزة، وموافقة بشرية للتغيير، وحجب الأسرار. | [5.1](05-ai-operations-management.md#topic-5.1) |
| Guest OS | — | نظام التشغيل الذي يعمل داخل الآلة الافتراضية. | [1.2](01-infrastructure-and-connectivity.md#topic-1.2) |

<a id="a1-h"></a>

### H

| المصطلح (English) | الاختصار | المعنى بالعربية | انظر القسم |
|---|---|---|---|
| Half duplex | — | إرسال أو استقبال في وقت واحد لا معاً؛ تحدث فيه التصادمات. | [1.1](01-infrastructure-and-connectivity.md#topic-1.1) |
| Hash (EtherChannel) | — | دالة تختار العضو الذي يحمل التدفق اعتماداً على حقول مثل src-dst-ip؛ التدفق الواحد يبقى على عضو واحد. | [2.1.c](02-switching-and-access.md#topic-2.1.c) |
| Headend | — | جهاز VPN المركزي الذي تنتهي إليه أنفاق الوصول عن بعد. | [4.5](04-services-and-security.md#topic-4.5) |
| Hello interval | — | فترة إرسال رسائل Hello (OSPF: 10 ثوانٍ على Ethernet؛ STP: ثانيتان)؛ عدم تطابقها في OSPF يمنع الجوار. | [3.3.a](03-ip-routing.md#topic-3.3.a) |
| Hextet | — | مجموعة من 16 بت (أربعة أرقام ست عشرية) في عنوان IPv6. | [1.4](01-infrastructure-and-connectivity.md#topic-1.4) |
| Hidden node | — | عميلان يسمعان نقطة الوصول ولا يسمعان بعضهما فيتصادمان. | [1.5.d](01-infrastructure-and-connectivity.md#topic-1.5.d) |
| Hidden SSID | — | إخفاء اسم الشبكة من Beacon؛ ليس أماناً لأن الاسم يظهر في طلبات العملاء. | [1.5.c](01-infrastructure-and-connectivity.md#topic-1.5.c) |
| High availability pair | HA | جهازان (مثل جدارين ناريين) يعملان كوحدة واحدة مع تولٍ تلقائي. | [2.2.e](02-switching-and-access.md#topic-2.2.e) |
| Hold time (CDP/LLDP) | Holdtime | المدة التي يحتفظ فيها الجهاز بمعلومات الجار دون تحديث (CDP 180 ثانية، LLDP 120 ثانية). | [2.3](02-switching-and-access.md#topic-2.3) |
| Host key | — | مفتاح الخادم في SSH يتحقق به العميل من أنه يتصل بالجهاز الصحيح. | [4.2](04-services-and-security.md#topic-4.2) |
| Host route | — | مسار لعنوان واحد (/32 في IPv4 أو /128 في IPv6)؛ أطول تطابق ممكن. | [3.2.c](03-ip-routing.md#topic-3.2.c) |
| Hot-standby (LACP) | H | عضو في القناة ينتظر احتياطياً لأن عدد الأعضاء تجاوز الحد النشط. | [2.1.c](02-switching-and-access.md#topic-2.1.c) |
| Hot Standby Router Protocol | HSRP | بروتوكول Cisco للبوابة الاحتياطية: راوتر Active وآخر Standby وعنوان IP وMAC افتراضيان؛ الاستباق معطل افتراضياً. | [3.4](03-ip-routing.md#topic-3.4) |
| Human-in-the-loop | — | يوافق إنسان على كل إجراء قبل تنفيذه؛ النمط الموصى به للتغييرات على الشبكة. | [5.1](05-ai-operations-management.md#topic-5.1) |
| Human-on-the-loop | — | يعمل النظام بنفسه ويراقبه إنسان يستطيع التدخل والإيقاف. | [5.1](05-ai-operations-management.md#topic-5.1) |
| Hyper-V | — | المشرف الافتراضي (Hypervisor) من Microsoft. | [1.2](01-infrastructure-and-connectivity.md#topic-1.2) |
| Hypervisor | — | المشرف الافتراضي: برنامج يقسم العتاد بين آلات افتراضية؛ النوع الأول على العتاد مباشرة، والثاني فوق نظام مضيف. | [1.2](01-infrastructure-and-connectivity.md#topic-1.2) |

<a id="a1-i"></a>

### I

| المصطلح (English) | الاختصار | المعنى بالعربية | انظر القسم |
|---|---|---|---|
| ICMP | ICMP | بروتوكول رسائل التحكم والأخطاء الذي يستخدمه ping وtraceroute. | [2.4](02-switching-and-access.md#topic-2.4) |
| ICMP Time Exceeded | — | رسالة يرسلها الراوتر عند انتهاء TTL؛ عليها يقوم traceroute. | [2.4](02-switching-and-access.md#topic-2.4) |
| ICV | ICV | قيمة فحص السلامة في نهاية حزمة ESP. | [4.5](04-services-and-security.md#topic-4.5) |
| Idempotency | — | تشغيل المهمة مرة أو مرات يعطي النتيجة نفسها؛ التشغيل الثاني لـ Ansible يعطي changed=0. | [5.5](05-ai-operations-management.md#topic-5.5) |
| IDS/NDR sensor | IDS | مستشعر يحلل نسخة من الحركة لكشف التهديدات؛ يتصل عادة بمنفذ SPAN. | [2.2.e](02-switching-and-access.md#topic-2.2.e) |
| IEEE 802.3af/at/bt | PoE | معايير تغذية الأجهزة بالكهرباء عبر Ethernet بقدرات متزايدة (15.4 W ثم 30 W ثم حتى 90 W). | [2.2.a](02-switching-and-access.md#topic-2.2.a) |
| ifHCInOctets | — | عداد 64 بت لبايتات الواجهة الواردة؛ الفرق بين قراءتين مقسوماً على الزمن يعطي معدل الاستخدام. | [5.4](05-ai-operations-management.md#topic-5.4) |
| IKE_SA_INIT / IKE_AUTH | — | زوجا الرسائل في IKEv2: الأول يتفق على الخوارزميات ويجري DH، والثاني يتحقق من الهوية وينشئ أول Child SA. | [4.5](04-services-and-security.md#topic-4.5) |
| IKEv1 / IKEv2 | — | إصدارا IKE؛ IKEv2 أبسط وأسرع وأمتن، وهو المعتمد في التصاميم الجديدة. | [4.5](04-services-and-security.md#topic-4.5) |
| Image (software) | — | ملف نظام التشغيل (.bin) على bootflash الذي يُقلع منه الجهاز. | [4.2](04-services-and-security.md#topic-4.2) |
| Implicit deny | — | رفض ضمني غير مرئي في نهاية كل ACL يسقط كل ما لم يطابق. | [4.6](04-services-and-security.md#topic-4.6) |
| in-addr.arpa / ip6.arpa | — | النطاقان المستخدمان للبحث العكسي؛ العنوان يُكتب معكوساً (وفي IPv6 بالـ nibble). | [4.4](04-services-and-security.md#topic-4.4) |
| Inconsistent port | — | منفذ أوقفه STP لعدم اتساق (Root أو Loop)؛ يعود تلقائياً عند زوال السبب. | [2.5.b](02-switching-and-access.md#topic-2.5.b) |
| Informational (level 6) | — | مستوى Syslog للرسائل الإعلامية. | [5.6](05-ai-operations-management.md#topic-5.6) |
| Infrastructure as Code | IaC | وصف الشبكة في ملفات نصية تحت التحكم بالإصدارات، وتطبيقها بخط آلي بعد المراجعة والاختبار. | [5.3](05-ai-operations-management.md#topic-5.3) |
| Initial/Learn/Listen/Speak (HSRP states) | — | حالات HSRP التي يمر بها الراوتر قبل الوصول إلى Standby أو Active. | [3.4](03-ip-routing.md#topic-3.4) |
| INIT (OSPF state) | — | وصل Hello من الجار لكنه لا يحتوي معرفك بعد. | [3.3.a](03-ip-routing.md#topic-3.3.a) |
| Inside global | — | العنوان العام الذي يمثل المضيف الداخلي أمام العالم بعد NAT. | [4.3](04-services-and-security.md#topic-4.3) |
| Inside local | — | العنوان الخاص الحقيقي للمضيف الداخلي قبل الترجمة. | [4.3](04-services-and-security.md#topic-4.3) |
| Install mode | — | طريقة تشغيل IOS XE من حزم مستخرجة وملف packages.conf، تُدار بأوامر install add/activate/commit. | [4.2](04-services-and-security.md#topic-4.2) |
| Instructions (prompt) | — | الجزء من الطلب الذي يحدد المهمة والخطوات والقيود بوضوح. | [5.2](05-ai-operations-management.md#topic-5.2) |
| Integrity | — | ضمان عدم تعديل البيانات في الطريق، بقيمة MIC أو ICV. | [1.5.c](01-infrastructure-and-connectivity.md#topic-1.5.c) |
| Intent | — | ما تريده من الشبكة بلغة الأعمال (هذه المجموعة تصل لهذا التطبيق)، ويترجمه المتحكم إلى إعدادات. | [5.3](05-ai-operations-management.md#topic-5.3) |
| Interface ID | — | آخر 64 بت من عنوان IPv6 على شبكة /64، تُضبط يدوياً أو بـ EUI-64 أو عشوائياً. | [1.4](01-infrastructure-and-connectivity.md#topic-1.4) |
| Internal (data class) | — | تصنيف بيانات داخلية غير عامة؛ تحتاج أداة معتمدة من المؤسسة. | [5.2](05-ai-operations-management.md#topic-5.2) |
| Internet Key Exchange | IKE | بروتوكول تفاوض المفاتيح وإنشاء الاقترانات الأمنية في IPsec على UDP 500 (و4500 عند NAT)؛ IKEv2 هو الحديث. | [4.5](04-services-and-security.md#topic-4.5) |
| Inventory (Ansible) | — | ملف يسرد الأجهزة المدارة ومجموعاتها ومتغيرات الاتصال. | [5.5](05-ai-operations-management.md#topic-5.5) |
| IoT | IoT | أجهزة إنترنت الأشياء مثل الكاميرات والحساسات؛ توضع في VLAN خاصة ومنافذ مقيدة. | [2.2.a](02-switching-and-access.md#topic-2.2.a) |
| IPsec | IPsec | إطار لحماية حزم IP بالتشفير والسلامة والتحقق من المصدر، باستخدام IKE وESP/AH. | [4.5](04-services-and-security.md#topic-4.5) |
| IP SLA | IP SLA | ميزة IOS ترسل اختبارات دورية (مثل ping) وتقيس النتائج؛ تُربط بالتتبع. | [2.4](02-switching-and-access.md#topic-2.4) |
| IPv6 First Hop Security | FHS | مجموعة ميزات تحمي القفزة الأولى في IPv6، منها RA Guard وDHCPv6 Guard. | [4.7.d](04-services-and-security.md#topic-4.7.d) |

<a id="a1-j"></a>

### J

| المصطلح (English) | الاختصار | المعنى بالعربية | انظر القسم |
|---|---|---|---|
| Jammer | — | جهاز يبث ضجيجاً لتعطيل الشبكة اللاسلكية عمداً؛ يظهر في تحليل الطيف. | [1.5.d](01-infrastructure-and-connectivity.md#topic-1.5.d) |
| Jumbo frames | — | إطارات أكبر من 1500 بايت (حتى نحو 9000)؛ يجب أن يتطابق MTU على كل المسار. | [2.2.d](02-switching-and-access.md#topic-2.2.d) |

<a id="a1-k"></a>

### K

| المصطلح (English) | الاختصار | المعنى بالعربية | انظر القسم |
|---|---|---|---|
| Key expansion module | KEM | وحدة أزرار إضافية تُركب على الهاتف وتزيد استهلاك PoE. | [2.2.c](02-switching-and-access.md#topic-2.2.c) |
| Kill switch | — | وسيلة لإيقاف الوكيل فوراً وسحب صلاحياته عند سلوك غير متوقع. | [5.1](05-ai-operations-management.md#topic-5.1) |
| Kubernetes | K8s | منصة تنسيق الحاويات الأشهر. | [1.2](01-infrastructure-and-connectivity.md#topic-1.2) |
| KVM | KVM | مشرف افتراضي مدمج في نواة Linux. | [1.2](01-infrastructure-and-connectivity.md#topic-1.2) |

<a id="a1-l"></a>

### L

| المصطلح (English) | الاختصار | المعنى بالعربية | انظر القسم |
|---|---|---|---|
| LACP | LACP | بروتوكول IEEE 802.3ad لتفاوض EtherChannel بوضعي active وpassive. | [2.1.c](02-switching-and-access.md#topic-2.1.c) |
| LAG | LAG | مجموعة تجميع الروابط، الاسم العام لـ EtherChannel. | [2.2.b](02-switching-and-access.md#topic-2.2.b) |
| Lame delegation | — | تفويض NS يشير إلى خادم لا يحمل المنطقة فعلاً، فيعطي SERVFAIL. | [4.4](04-services-and-security.md#topic-4.4) |
| Late collision | — | تصادم بعد أول 64 بايت من الإطار؛ علامة على عدم تطابق الاتجاه أو كابل أطول من الحد. | [1.1](01-infrastructure-and-connectivity.md#topic-1.1) |
| Layer 2 loop | — | حلقة في الطبقة الثانية تدور فيها إطارات البث بلا نهاية؛ ينتج عنها عاصفة بث. | [4.7.c](04-services-and-security.md#topic-4.7.c) |
| Layer 3 switch | Multilayer switch | سويتش يوجه بين VLANs بـ SVIs ومنافذ موجهة بعد تفعيل ip routing. | [2.1.a](02-switching-and-access.md#topic-2.1.a) |
| Learning (STP state) | LRN | حالة يتعلم فيها المنفذ عناوين MAC دون تمرير بيانات. | [2.5.b](02-switching-and-access.md#topic-2.5.b) |
| Lease | — | مدة إيجار عنوان DHCP؛ يجدد العميل عند نصفها (T1) ويعيد الربط عند 87.5% (T2). | [1.7](01-infrastructure-and-connectivity.md#topic-1.7) |
| Least privilege | — | إعطاء المستخدم أو الوكيل أقل صلاحية تكفي لعمله فقط. | [5.1](05-ai-operations-management.md#topic-5.1) |
| Link-local address | LLA | عنوان IPv6 من fe80::/10 يُنشأ تلقائياً على كل واجهة ولا يُوجَّه؛ يُستخدم للجيران والبوابة وOSPFv3. | [1.4](01-infrastructure-and-connectivity.md#topic-1.4) |
| Link-local multicast (OSPF) | 224.0.0.5 / 224.0.0.6 | عنوانا OSPF هما: AllSPFRouters (FF02::5 في IPv6) وAllDRouters (FF02::6). | [3.3.c](03-ip-routing.md#topic-3.3.c) |
| Link-state | — | نوع بروتوكول توجيه يبني فيه كل راوتر خريطة كاملة للشبكة من LSAs ويحسب المسارات بـ SPF، مثل OSPF. | [3.3.a](03-ip-routing.md#topic-3.3.a) |
| Link type (STP) | — | نوع الرابط في RSTP، وهو P2p للرابط Full-duplex حيث يعمل Proposal/Agreement، وShr للمقطع المشترك Half-duplex. | [2.5.b](02-switching-and-access.md#topic-2.5.b) |
| LLDP | LLDP | بروتوكول اكتشاف الجيران القياسي IEEE 802.1AB؛ يرسل كل 30 ثانية ومدة الاحتفاظ 120 ثانية، ومعطل افتراضياً على كثير من أجهزة Cisco. | [2.3](02-switching-and-access.md#topic-2.3) |
| LLDP-MED | — | امتداد LLDP للأجهزة الطرفية؛ يعلن للهاتف Voice VLAN وسياسة الشبكة. | [2.2.c](02-switching-and-access.md#topic-2.2.c) |
| LLM | LLM | نموذج لغوي كبير يولد النص ويخطط في أنظمة الذكاء الاصطناعي التوليدي والوكلاء. | [5.1](05-ai-operations-management.md#topic-5.1) |
| Load balancing (EtherChannel) | — | توزيع التدفقات على أعضاء القناة حسب الدالة المضبوطة بالأمر port-channel load-balance. | [2.1.c](02-switching-and-access.md#topic-2.1.c) |
| local0–local7 | — | المنشآت المحلية في Syslog التي يختار منها الجهاز (الافتراضي local7) لفرز الرسائل على الخادم. | [5.6](05-ai-operations-management.md#topic-5.6) |
| Local mode (AP) | — | الوضع الافتراضي لنقطة الوصول المعتمدة على المتحكم: كل حركة العملاء تمر في نفق CAPWAP إلى WLC. | [2.2.b](02-switching-and-access.md#topic-2.2.b) |
| Local route | L | مسار /32 أو /128 لعنوان الواجهة نفسها في جدول التوجيه. | [3.1](03-ip-routing.md#topic-3.1) |
| Local switching (FlexConnect) | — | وضع تضع فيه نقطة الوصول حركة العملاء على VLAN محلية مباشرة دون نفقها إلى المتحكم؛ منفذها Trunk. | [2.2.b](02-switching-and-access.md#topic-2.2.b) |
| Local usernames | — | حسابات معرفة على الجهاز نفسه بالأمر username؛ تبقى ضرورية احتياطاً عند تعذر الوصول إلى خادم AAA. | [4.1](04-services-and-security.md#topic-4.1) |
| Longest prefix match | — | القاعدة الأولى في اختيار المسار: الأطول بادئة (الأدق) يفوز قبل النظر في AD أو المقياس. | [3.1](03-ip-routing.md#topic-3.1) |
| Loopback interface | — | واجهة منطقية لا تسقط إلا إدارياً؛ تُستخدم معرفاً للراوتر ومصدراً لحركة الإدارة. | [3.3.d](03-ip-routing.md#topic-3.3.d) |
| Loop guard | — | حماية تمنع منفذاً غير معيّن (Root أو Alternate) من التحول إلى Forwarding إذا توقفت BPDUs فجأة، كما في رابط ألياف أحادي الاتجاه. | [2.5.d](02-switching-and-access.md#topic-2.5.d) |
| LSA | LSA | إعلان حالة الرابط في OSPF يصف الراوتر وروابطه، ويُخزن في LSDB. | [3.3.a](03-ip-routing.md#topic-3.3.a) |
| LSDB | LSDB | قاعدة بيانات حالة الروابط؛ متطابقة عند كل راوترات المنطقة. | [3.3.a](03-ip-routing.md#topic-3.3.a) |
| LSU/LSR/LSAck | — | رسائل في OSPF: يطلب LSR الـ LSA، ويحملها LSU، ويؤكد LSAck استلامها. | [3.3.a](03-ip-routing.md#topic-3.3.a) |

<a id="a1-m"></a>

### M

| المصطلح (English) | الاختصار | المعنى بالعربية | انظر القسم |
|---|---|---|---|
| MAC address table | CAM | جدول السويتش الذي يربط عناوين MAC بالمنافذ وVLANs ليمرر الإطارات؛ يُعرض بالأمر show mac address-table. | [2.4](02-switching-and-access.md#topic-2.4) |
| MAC flapping | — | تعلّم عنوان MAC نفسه على منفذين بالتناوب؛ علامة على حلقة أو آلة مستنسخة أو Teaming خاطئ، ويظهر برسالة MACFLAP_NOTIF. | [1.2](01-infrastructure-and-connectivity.md#topic-1.2) |
| MAC flooding | — | هجوم يملأ جدول MAC بعناوين مزيفة فيغمر السويتش الحركة كالموزع؛ تمنعه Port Security. | [4.7.e](04-services-and-security.md#topic-4.7.e) |
| Main mode | — | وضع المرحلة الأولى في IKEv1 بست رسائل؛ يظهر في show crypto isakmp sa. | [4.5](04-services-and-security.md#topic-4.5) |
| Managed nodes | — | الأجهزة التي يديرها Ansible (الراوترات والسويتشات). | [5.5](05-ai-operations-management.md#topic-5.5) |
| Management Information Base | MIB | قاعدة معلومات الإدارة: بنية شجرية تعرف الكائنات التي يقرؤها SNMP أو يغيرها. | [5.4](05-ai-operations-management.md#topic-5.4) |
| Management plane | — | وظائف إدارة الجهاز: SSH وSNMP وSyslog وAPI. | [5.3](05-ai-operations-management.md#topic-5.3) |
| Man-in-the-Middle | MITM | وضع المهاجم نفسه بين طرفين ليقرأ الحركة أو يعدلها، مثل تسميم ARP أو RA مزيفة. | [4.7.b](04-services-and-security.md#topic-4.7.b) |
| Master Down Interval | — | المدة التي ينتظرها Backup في VRRP دون إعلانات قبل أن يصبح Master (نحو ثلاث فترات إعلان مع انحراف). | [3.4](03-ip-routing.md#topic-3.4) |
| Master (VRRP state) | — | الراوتر الذي يمرر حركة البوابة في VRRP؛ مالك العنوان (أولوية 255) يكون Master دائماً، والاستباق مفعل افتراضياً. | [3.4](03-ip-routing.md#topic-3.4) |
| MCP | MCP | بروتوكول سياق النموذج: طريقة قياسية يصل بها الوكيل إلى أدوات ومصادر بيانات خارجية. | [5.1](05-ai-operations-management.md#topic-5.1) |
| MCS | MCS | مؤشر التعديل والترميز؛ يختار العميل منه معدل البيانات حسب جودة الإشارة (SNR). | [1.5.b](01-infrastructure-and-connectivity.md#topic-1.5.b) |
| MD5 verification | — | حساب بصمة الملف بالأمر verify /md5 ومقارنتها بما نشره المورد قبل الإقلاع منه. | [4.2](04-services-and-security.md#topic-4.2) |
| Memory/Context (AI) | — | ما يحتفظ به الوكيل من معلومات المهمة والخطوات السابقة ليقرر الخطوة التالية. | [5.1](05-ai-operations-management.md#topic-5.1) |
| Meraki | — | عائلة أجهزة Cisco المدارة من السحابة، مثال على الإدارة السحابية. | [5.3](05-ai-operations-management.md#topic-5.3) |
| Method list | — | قائمة مرتبة لطرق AAA مثل group TAC-GRP local؛ تنتقل إلى الطريقة التالية عند خطأ (ERROR) لا عند رفض (FAIL). | [4.1](04-services-and-security.md#topic-4.1) |
| Metric | — | قيمة يحسبها البروتوكول للمفاضلة بين مساراته؛ لا تُقارن بين بروتوكولات مختلفة. | [3.1](03-ip-routing.md#topic-3.1) |
| MIC | MIC | رمز سلامة الرسالة في الشبكات اللاسلكية يكشف التعديل. | [1.5.c](01-infrastructure-and-connectivity.md#topic-1.5.c) |
| Microservices | — | تقسيم التطبيق إلى خدمات صغيرة مستقلة، غالباً في حاويات. | [1.2](01-infrastructure-and-connectivity.md#topic-1.2) |
| MLO (Multi-Link Operation) | MLO | ميزة في Wi-Fi 7 تسمح للعميل باستخدام أكثر من نطاق في الوقت نفسه. | [1.5.a](01-infrastructure-and-connectivity.md#topic-1.5.a) |
| MMF/SMF | — | ألياف متعددة الأنماط (مسافات قصيرة، مصدر LED/VCSEL) وأحادية النمط (مسافات طويلة، ليزر). | [1.1](01-infrastructure-and-connectivity.md#topic-1.1) |
| Mnemonic | — | الكلمة المختصرة في رسالة Syslog التي تصف الحدث، مثل UPDOWN أو ADJCHG. | [5.6](05-ai-operations-management.md#topic-5.6) |
| Model (AI) | — | النموذج الذي يفكر ويولد الخطة داخل الوكيل، ويجب أن يكون من جهة معتمدة. | [5.1](05-ai-operations-management.md#topic-5.1) |
| Module (Ansible) | — | وحدة تنفذ عملاً محدداً، مثل cisco.ios.ios_command لأوامر show وcisco.ios.ios_config لأسطر الإعداد. | [5.5](05-ai-operations-management.md#topic-5.5) |
| Monitoring | — | متابعة حالة الشبكة وأدائها باستمرار، الاستخدام الأول لـ SNMP. | [5.4](05-ai-operations-management.md#topic-5.4) |
| MTU | MTU | أكبر حجم حزمة يمر على الرابط دون تجزئة؛ اختبره بـ ping بحجم كبير مع df-bit. | [2.4](02-switching-and-access.md#topic-2.4) |
| Multi-access network | — | شبكة يتصل بها أكثر من راوترين، مثل Ethernet؛ يحتاج فيها OSPF إلى DR وBDR. | [3.3.c](03-ip-routing.md#topic-3.3.c) |
| Multi-agent system | — | عدة وكلاء متخصصين يتعاونون، مثل وكيل فرز وآخر تحليل. | [5.1](05-ai-operations-management.md#topic-5.1) |
| Multipath | — | وصول الإشارة من أكثر من مسار بسبب الانعكاس؛ يضر الأنظمة القديمة ويستفيد منه MIMO. | [1.5.b](01-infrastructure-and-connectivity.md#topic-1.5.b) |
| MU-MIMO | MU-MIMO | إرسال نقطة الوصول إلى عدة عملاء في الوقت نفسه بتدفقات مكانية مختلفة. | [1.5.a](01-infrastructure-and-connectivity.md#topic-1.5.a) |
| MX record | MX | سجل DNS يحدد خوادم البريد للنطاق بأولوية (الأقل أولاً)، ويشير إلى اسم لا إلى عنوان. | [4.4](04-services-and-security.md#topic-4.4) |

<a id="a1-n"></a>

### N

| المصطلح (English) | الاختصار | المعنى بالعربية | انظر القسم |
|---|---|---|---|
| NAS | NAS | جهاز تخزين متصل بالشبكة؛ قد يحتاج منفذاً بـ EtherChannel. | [2.2.a](02-switching-and-access.md#topic-2.2.a) |
| NAT | NAT | ترجمة عناوين الشبكة: تغيير عناوين IP عند عبور الراوتر، غالباً من خاصة إلى عامة. | [4.3](04-services-and-security.md#topic-4.3) |
| NAT inside/outside | — | تحديد الواجهات الداخلية والخارجية بالأمرين ip nat inside وip nat outside؛ نسيان أحدهما يمنع الترجمة. | [4.3](04-services-and-security.md#topic-4.3) |
| Native VLAN | — | الـ VLAN التي تُرسل إطاراتها على Trunk دون وسم؛ يجب أن تتطابق على الطرفين، ويوصى بجعلها VLAN غير مستخدمة. | [2.1.b](02-switching-and-access.md#topic-2.1.b) |
| NAT-T | NAT-T | تغليف ESP داخل UDP 4500 ليعبر أجهزة NAT. | [4.5](04-services-and-security.md#topic-4.5) |
| NDP | NDP | بروتوكول اكتشاف الجيران في IPv6 (RS وRA وNS وNA)؛ يحل محل ARP ويقدم SLAAC وDAD. | [1.4](01-infrastructure-and-connectivity.md#topic-1.4) |
| Neighbor (OSPF) | — | راوتر على الرابط نفسه تبادل معه Hello بقيم متوافقة؛ قد يصل إلى FULL أو يبقى 2WAY. | [3.3.a](03-ip-routing.md#topic-3.3.a) |
| Neighbor Solicitation/Advertisement | NS/NA | رسالتا NDP لحل عنوان الجار وكشف التكرار، بديل ARP في IPv6. | [1.4](01-infrastructure-and-connectivity.md#topic-1.4) |
| NETCONF | NETCONF | بروتوكول إدارة يعتمد على نماذج YANG ورسائل XML فوق SSH (المنفذ 830). | [5.3](05-ai-operations-management.md#topic-5.3) |
| Netmiko | — | مكتبة Python للاتصال بالأجهزة عبر SSH وتنفيذ الأوامر. | [5.3](05-ai-operations-management.md#topic-5.3) |
| Network appliance | — | جهاز شبكة متخصص كالجدار الناري أو موازن الأحمال أو المستشعر، يتصل بالسويتش بمتطلبات خاصة. | [2.2.e](02-switching-and-access.md#topic-2.2.e) |
| Network LSA | Type 2 | إعلان يصدره DR يصف شبكة البث ومن عليها. | [3.3.c](03-ip-routing.md#topic-3.3.c) |
| Network Policy TLV | — | حقل في LLDP-MED يعلن للهاتف الـ Voice VLAN وأولوية CoS/DSCP. | [2.2.c](02-switching-and-access.md#topic-2.2.c) |
| Network route | — | مسار ثابت لشبكة فرعية كاملة بقناعها. | [3.2.b](03-ip-routing.md#topic-3.2.b) |
| Network type (OSPF) | — | نوع الشبكة على الواجهة (Broadcast أو Point-to-point)، يحدد الانتخاب والمؤقتات. | [3.3.a](03-ip-routing.md#topic-3.3.a) |
| Next hop | — | عنوان الراوتر التالي الذي تُسلم إليه الحزمة. | [3.1](03-ip-routing.md#topic-3.1) |
| Nibble | — | أربع بتات (رقم ست عشري واحد)؛ وحدة كتابة عناوين IPv6 في ip6.arpa. | [4.4](04-services-and-security.md#topic-4.4) |
| NIC teaming | — | ربط عدة بطاقات في المضيف الافتراضي للتكرار والتوزيع؛ نوعه يحدد إعداد منفذ السويتش. | [2.2.d](02-switching-and-access.md#topic-2.2.d) |
| NMS | NMS | نظام إدارة الشبكة (مدير SNMP) الذي يستطلع الأجهزة ويستقبل Traps. | [5.4](05-ai-operations-management.md#topic-5.4) |
| NOERROR | — | رد DNS ناجح؛ قد يكون دون إجابة إذا كان الاسم موجوداً ونوع السجل غير موجود. | [4.4](04-services-and-security.md#topic-4.4) |
| Noise floor | — | مستوى الضجيج الخلفي في القناة (مثل -90 dBm)؛ ارتفاعه يخفض SNR. | [1.5.b](01-infrastructure-and-connectivity.md#topic-1.5.b) |
| Non-802.11 interference | — | تداخل من أجهزة ليست Wi-Fi كالميكروويف والكاميرات اللاسلكية؛ لا يظهر في مسح الشبكات بل في تحليل الطيف. | [1.5.d](01-infrastructure-and-connectivity.md#topic-1.5.d) |
| Northbound API | NBI | الواجهة التي يكشفها المتحكم للتطبيقات والمهندسين، غالباً REST. | [5.3](05-ai-operations-management.md#topic-5.3) |
| NS record | NS | سجل DNS يحدد الخوادم الموثوقة للمنطقة أو يفوض منطقة فرعية. | [4.4](04-services-and-security.md#topic-4.4) |
| NTP | NTP | بروتوكول مزامنة الوقت على UDP 123؛ ضروري لتوقيت السجلات وصلاحية الشهادات. | [5.6](05-ai-operations-management.md#topic-5.6) |
| Null0 | — | واجهة منطقية تسقط كل ما يُرسل إليها، تُستخدم لمسارات الإسقاط. | [3.2.b](03-ip-routing.md#topic-3.2.b) |
| NXDOMAIN | — | رد DNS يعني أن الاسم غير موجود أصلاً. | [4.4](04-services-and-security.md#topic-4.4) |

<a id="a1-o"></a>

### O

| المصطلح (English) | الاختصار | المعنى بالعربية | انظر القسم |
|---|---|---|---|
| Object tracking | — | متابعة حالة كائن (واجهة أو مسار أو SLA) لتغيير أولوية FHRP أو سحب مسار ثابت. | [3.2.d](03-ip-routing.md#topic-3.2.d) |
| Octet | — | مجموعة 8 بتات؛ عنوان IPv4 أربع منها. | [1.3](01-infrastructure-and-connectivity.md#topic-1.3) |
| OFDMA | OFDMA | تقسيم القناة إلى وحدات موارد صغيرة لخدمة عدة عملاء في إرسال واحد (Wi-Fi 6). | [1.5.a](01-infrastructure-and-connectivity.md#topic-1.5.a) |
| OFFER (DHCPOFFER) | — | رد الخادم على Discover بعرض عنوان؛ وصوله من منفذ غير موثوق يجعل DHCP Snooping يسقطه. | [4.7.a](04-services-and-security.md#topic-4.7.a) |
| OID | OID | معرف الكائن: سلسلة أرقام منقطة تحدد قيمة في MIB، مثل 1.3.6.1.2.1.1.5.0 لاسم الجهاز. | [5.4](05-ai-operations-management.md#topic-5.4) |
| Omnidirectional antenna | — | هوائي يشع في كل الاتجاهات أفقياً؛ الشائع في نقاط الوصول الداخلية. | [1.5.b](01-infrastructure-and-connectivity.md#topic-1.5.b) |
| One-arm / Two-arm | — | ربط الجهاز المتخصص بوصلة واحدة تحمل الداخل والخارج (Trunk) أو بوصلتين منفصلتين. | [2.2.e](02-switching-and-access.md#topic-2.2.e) |
| Open authentication | — | شبكة لاسلكية بلا كلمة مرور ولا تشفير؛ يحسنها OWE. | [1.5.c](01-infrastructure-and-connectivity.md#topic-1.5.c) |
| Opportunistic Wireless Encryption | OWE | تشفير الشبكات المفتوحة بتبادل مفاتيح دون كلمة مرور. | [1.5.c](01-infrastructure-and-connectivity.md#topic-1.5.c) |
| Orchestration | — | إدارة الحاويات الكثيرة تلقائياً (التوزيع والتوسع والاستعادة)، مثل Kubernetes. | [1.2](01-infrastructure-and-connectivity.md#topic-1.2) |
| OSPF | OSPF | بروتوكول توجيه داخلي من نوع حالة الروابط، قيمته الإدارية 110 ومقياسه التكلفة؛ يعمل على IP بروتوكول رقم 89. | [3.3.a](03-ip-routing.md#topic-3.3.a) |
| OSPF priority | — | رقم 0–255 (افتراضياً 1) يحدد الفائز بانتخاب DR؛ الصفر يمنع الراوتر من الترشح. | [3.3.c](03-ip-routing.md#topic-3.3.c) |
| OSPFv2 | — | إصدار OSPF لـ IPv4؛ يُفعَّل بأوامر network أو ip ospf على الواجهة. | [3.3.a](03-ip-routing.md#topic-3.3.a) |
| OSPFv3 | — | إصدار OSPF لـ IPv6؛ يُفعَّل على الواجهة بـ ipv6 ospf، ويستخدم link-local للجوار ويحتاج RID بصيغة IPv4. | [3.3.a](03-ip-routing.md#topic-3.3.a) |
| Output format | — | مكون الطلب الذي يحدد شكل الإجابة (جدول، JSON، أوامر فقط) لتسهل مراجعتها واستخدامها. | [5.2](05-ai-operations-management.md#topic-5.2) |
| Outside global/local | — | عنوان الطرف الخارجي كما يراه العالم وكما يراه الداخل؛ عادة متساويان. | [4.3](04-services-and-security.md#topic-4.3) |
| Overhead | — | البايتات الإضافية التي يضيفها التغليف مثل ESP؛ تقلل قيمة MTU الفعلية. | [4.5](04-services-and-security.md#topic-4.5) |
| Overload (PAT) | PAT | ترجمة عناوين داخلية كثيرة إلى عنوان عام واحد بتمييز المنافذ؛ الكلمة overload في الأمر. | [4.3](04-services-and-security.md#topic-4.3) |

<a id="a1-p"></a>

### P

| المصطلح (English) | الاختصار | المعنى بالعربية | انظر القسم |
|---|---|---|---|
| Packet capture | — | التقاط الحزم لتحليلها، على الجهاز (EPC) أو عبر SPAN وWireshark. | [2.4](02-switching-and-access.md#topic-2.4) |
| Packet storm | — | فيض مفاجئ من البث أو المتعدد أو Unicast مجهول يستهلك الروابط والمعالجات. | [4.7.c](04-services-and-security.md#topic-4.7.c) |
| PAgP | PAgP | بروتوكول Cisco الخاص لتفاوض EtherChannel بوضعي desirable وauto. | [2.1.c](02-switching-and-access.md#topic-2.1.c) |
| Passive interface | — | واجهة يعلن OSPF شبكتها لكنه لا يرسل منها Hello فلا يقيم جواراً. | [3.3.a](03-ip-routing.md#topic-3.3.a) |
| PC port | — | المنفذ الخلفي في الهاتف الذي يوصل الحاسوب، فتمر حركته بلا وسم في الـ Data VLAN. | [2.2.c](02-switching-and-access.md#topic-2.2.c) |
| PEAP | — | طريقة EAP تبني نفق TLS بشهادة الخادم ثم تتحقق من اسم المستخدم وكلمة المرور داخله. | [1.5.c](01-infrastructure-and-connectivity.md#topic-1.5.c) |
| Personal mode (WPA) | — | وضع كلمة المرور المشتركة: PSK في WPA2 وSAE في WPA3. | [1.5.c](01-infrastructure-and-connectivity.md#topic-1.5.c) |
| Persona / Role | — | مكون في الطلب يحدد الدور الذي يتقمصه النموذج، مثل «مهندس أمن شبكات أول». | [5.2](05-ai-operations-management.md#topic-5.2) |
| Phase 1 (IKE) | — | المرحلة التي تبني قناة إدارة آمنة بين البوابتين قبل اتفاق مفاتيح البيانات. | [4.5](04-services-and-security.md#topic-4.5) |
| Phase (RF) | — | موضع الموجة في دورتها؛ اختلاف الطور بين المسارات يسبب تقوية أو إلغاء. | [1.5.b](01-infrastructure-and-connectivity.md#topic-1.5.b) |
| Pin out | — | ترتيب الأسلاك على الموصل (T568A/T568B)؛ خطؤه يسبب عدم عمل الرابط أو انخفاض سرعته. | [1.1](01-infrastructure-and-connectivity.md#topic-1.1) |
| Playbook | — | ملف YAML في Ansible يضم Play أو أكثر، كل منها يحدد الأجهزة والمهام. | [5.5](05-ai-operations-management.md#topic-5.5) |
| PMF (802.11w) | PMF | حماية إطارات الإدارة من التزوير (مثل فك الارتباط المزيف)؛ إلزامية في WPA3. | [1.5.c](01-infrastructure-and-connectivity.md#topic-1.5.c) |
| PMK | PMK | المفتاح الرئيسي الناتج من 802.1X أو PSK أو SAE، ومنه تشتق المصافحة الرباعية PTK. | [1.5.c](01-infrastructure-and-connectivity.md#topic-1.5.c) |
| PoE | PoE | تغذية الجهاز بالكهرباء عبر كابل Ethernet نفسه؛ لكل سويتش ميزانية قدرة إجمالية. | [2.2.a](02-switching-and-access.md#topic-2.2.a) |
| PoE+ / UPOE | — | المعيار PoE+ (802.3at) يعطي حتى 30 W للمنفذ؛ وUPOE من Cisco حتى 60 W، و802.3bt (Type 3 وType 4) وUPOE+ حتى 60 أو 90 W لنقاط الوصول الحديثة. | [2.2.b](02-switching-and-access.md#topic-2.2.b) |
| Point-to-point network type | — | نوع شبكة OSPF بين راوترين فقط: لا انتخاب DR/BDR وتظهر الحالة FULL/ -. | [3.3.b](03-ip-routing.md#topic-3.3.b) |
| Polarization | — | اتجاه المجال الكهربائي للموجة؛ عدم تطابقه بين الهوائيين يضعف الإشارة. | [1.5.b](01-infrastructure-and-connectivity.md#topic-1.5.b) |
| Policy (RA guard) | — | سياسة تحدد دور الجهاز على المنفذ وتُربط بالأمر ipv6 nd raguard attach-policy. | [4.7.d](04-services-and-security.md#topic-4.7.d) |
| Polling | — | سؤال الـ NMS للجهاز دورياً بـ Get على UDP 161. | [5.4](05-ai-operations-management.md#topic-5.4) |
| Pool (DHCP) | — | نطاق العناوين وخياراته على خادم DHCP في IOS. | [1.7](01-infrastructure-and-connectivity.md#topic-1.7) |
| Port channel | Po | الواجهة المنطقية لقناة EtherChannel؛ إعدادات Trunk توضع عليها. | [2.1.c](02-switching-and-access.md#topic-2.1.c) |
| PortFast | — | ميزة تجعل منفذ الطرف يدخل Forwarding فوراً دون انتظار؛ للأطراف فقط، وتُقرن بـ BPDU guard. | [2.5.c](02-switching-and-access.md#topic-2.5.c) |
| Port group | — | مجموعة منافذ في السويتش الافتراضي بإعداد مشترك، مثل رقم VLAN. | [1.2](01-infrastructure-and-connectivity.md#topic-1.2) |
| Port ID | — | في CDP/LLDP: منفذ الجار البعيد، لا منفذك المحلي. | [2.3](02-switching-and-access.md#topic-2.3) |
| Port publishing | — | ربط منفذ على المضيف بمنفذ داخل الحاوية (مثل -p 8080:80) ليصل إليها الخارج. | [1.2](01-infrastructure-and-connectivity.md#topic-1.2) |
| Port security | — | تقييد عدد عناوين MAC وهويتها على منفذ الوصول، مع إجراء عند المخالفة (protect أو restrict أو shutdown). | [4.7.e](04-services-and-security.md#topic-4.7.e) |
| Power budget | — | إجمالي القدرة المتاحة للـ PoE على السويتش؛ تجاوزها يجعل بعض المنافذ power-deny. | [2.2.a](02-switching-and-access.md#topic-2.2.a) |
| Preemption | — | سماح الراوتر ذي الأولوية الأعلى باستعادة الدور النشط؛ معطل افتراضياً في HSRP ومفعل في VRRP. | [3.4](03-ip-routing.md#topic-3.4) |
| Preferred Scanning Channels | PSC | قنوات في 6 GHz كل 80 MHz يبحث فيها العملاء أولاً لتسريع الاكتشاف. | [1.5.a](01-infrastructure-and-connectivity.md#topic-1.5.a) |
| Prefix length | — | عدد بتات الشبكة في العنوان بصيغة /n. | [1.3](01-infrastructure-and-connectivity.md#topic-1.3) |
| Prefix sizing | — | اختيار طول البادئة في IPv6: /64 للشبكات العادية، و/127 للروابط بين الراوترات، و/48 أو /56 للموقع. | [1.4](01-infrastructure-and-connectivity.md#topic-1.4) |
| Pre-shared key | PSK | مفتاح سري مشترك معد مسبقاً على الطرفين، في الوضع WPA2-Personal أو في مصادقة IKE. | [4.5](04-services-and-security.md#topic-4.5) |
| PRI | PRI | القيمة في رأس رسالة Syslog = المنشأة × 8 + الخطورة. | [5.6](05-ai-operations-management.md#topic-5.6) |
| Priority (HSRP/VRRP) | — | رقم يحدد أي الراوترات يصبح Active/Master (افتراضياً 100). | [3.4](03-ip-routing.md#topic-3.4) |
| Priority (STP) | — | الجزء الأول من Bridge ID (افتراضياً 32768)، يُغير بمضاعفات 4096. | [2.5.a](02-switching-and-access.md#topic-2.5.a) |
| Private IPv4 addresses | RFC 1918 | النطاقات 10.0.0.0/8 و172.16.0.0/12 و192.168.0.0/16؛ لا تُوجه على الإنترنت وتحتاج NAT. | [1.3](01-infrastructure-and-connectivity.md#topic-1.3) |
| Private/Random MAC | — | عنوان MAC عشوائي يستخدمه العميل لكل شبكة لحماية الخصوصية؛ يربك القوائم المبنية على MAC. | [1.6](01-infrastructure-and-connectivity.md#topic-1.6) |
| Privilege level | — | مستوى صلاحية من 0 إلى 15 في IOS؛ 1 هو User EXEC و15 كامل الصلاحيات. | [4.1](04-services-and-security.md#topic-4.1) |
| Process ID (OSPF) | — | رقم محلي لعملية OSPF على الراوتر؛ لا يجب أن يتطابق مع الجار. | [3.3.a](03-ip-routing.md#topic-3.3.a) |
| Prompt | — | الطلب المرسل إلى نظام الذكاء الاصطناعي التوليدي؛ جودته تحددها مكوناته: الشخصية والتعليمات والسياق والصيغة مع مراعاة تصنيف البيانات. | [5.2](05-ai-operations-management.md#topic-5.2) |
| Prompt injection | — | نص خبيث داخل البيانات (مثل وصف واجهة) يحاول تغيير تعليمات الوكيل؛ يُعامل كل محتوى الأجهزة كبيانات لا أوامر. | [5.1](05-ai-operations-management.md#topic-5.1) |
| Proposal/Agreement | — | آلية RSTP للانتقال السريع على روابط P2p: يقترح المنفذ المعيّن، ويزامن الطرف الآخر ويوافق. | [2.5.b](02-switching-and-access.md#topic-2.5.b) |
| Proxy IDs | — | الشبكات المحمية على طرفي IPsec؛ عدم تطابقها يمنع بناء Child SA. | [4.5](04-services-and-security.md#topic-4.5) |
| Psecure-violation | — | سبب err-disabled الناتج عن مخالفة Port Security في وضع shutdown. | [4.7.e](04-services-and-security.md#topic-4.7.e) |
| PTK | PTK | المفتاح المؤقت الخاص بكل عميل، يُشتق في المصافحة الرباعية لتشفير حركته. | [1.5.c](01-infrastructure-and-connectivity.md#topic-1.5.c) |
| PTR record | PTR | سجل البحث العكسي: من العنوان إلى الاسم في in-addr.arpa أو ip6.arpa. | [4.4](04-services-and-security.md#topic-4.4) |
| Public IPv4 addresses | — | عناوين قابلة للتوجيه على الإنترنت توزعها السجلات الإقليمية (RIRs). | [1.3](01-infrastructure-and-connectivity.md#topic-1.3) |
| Pull request | PR | طلب دمج تغيير في المستودع يمر بالمراجعة والاختبارات قبل التطبيق؛ قلب IaC. | [5.3](05-ai-operations-management.md#topic-5.3) |
| Push model | — | نموذج Ansible: العقدة المتحكمة تدفع التغيير إلى الأجهزة عند التشغيل. | [5.5](05-ai-operations-management.md#topic-5.5) |
| PXE | PXE | إقلاع الجهاز من الشبكة؛ يحتاج منفذاً يصل إلى Forwarding سريعاً (PortFast). | [2.2.a](02-switching-and-access.md#topic-2.2.a) |
| Python | — | لغة البرمجة الأشيع في أتمتة الشبكات. | [5.3](05-ai-operations-management.md#topic-5.3) |

<a id="a1-r"></a>

### R

| المصطلح (English) | الاختصار | المعنى بالعربية | انظر القسم |
|---|---|---|---|
| RADIUS | RADIUS | بروتوكول AAA قياسي على UDP 1812/1813؛ يشفر كلمة المرور فقط ويجمع المصادقة والتفويض، شائع لـ 802.1X. | [4.1](04-services-and-security.md#topic-4.1) |
| RA guard | — | ميزة سويتش تسقط رسائل Router Advertisement الواصلة من منافذ المضيفين، فتمنع جهازاً من انتحال دور راوتر IPv6. | [4.7.d](04-services-and-security.md#topic-4.7.d) |
| Rapid PVST+ | — | تطبيق Cisco لـ RSTP بنسخة شجرة مستقلة لكل VLAN؛ يُفعَّل بالأمر spanning-tree mode rapid-pvst. | [2.5.a](02-switching-and-access.md#topic-2.5.a) |
| Rate limiting (DHCP snooping) | — | حد لعدد رسائل DHCP في الثانية على المنفذ غير الموثوق؛ تجاوزه يضع المنفذ في err-disabled. | [4.7.a](04-services-and-security.md#topic-4.7.a) |
| Receiver sensitivity | — | أضعف إشارة يستطيع المستقبل فك ترميزها بمعدل معين. | [1.5.b](01-infrastructure-and-connectivity.md#topic-1.5.b) |
| Recursive lookup | — | بحث الراوتر في جدوله مرة أخرى عن طريق الوصول إلى عنوان القفزة التالية. | [3.1](03-ip-routing.md#topic-3.1) |
| Recursive resolver | — | خادم DNS الذي يسأله العميل، فيتتبع السلسلة من الجذر حتى الخادم الموثوق ويخزن الإجابة. | [4.4](04-services-and-security.md#topic-4.4) |
| Redaction/Masking | — | حجب الأسرار والعناوين والأسماء الحساسة أو استبدالها قبل إرسال البيانات إلى أداة ذكاء اصطناعي. | [5.2](05-ai-operations-management.md#topic-5.2) |
| Reflection | — | ارتداد الموجة عن سطح أملس كالمعدن والزجاج؛ يسبب تعدد المسارات. | [1.5.b](01-infrastructure-and-connectivity.md#topic-1.5.b) |
| Refraction | — | انكسار الموجة عند عبورها بين وسطين مختلفي الكثافة. | [1.5.b](01-infrastructure-and-connectivity.md#topic-1.5.b) |
| Relay Agent Information (Option 82) | Option 82 | خيار يضيفه السويتش إلى رسائل DHCP يصف المنفذ؛ قد يجعل الراوتر يرفض الطلب إن لم يُضبط الثقة به. | [4.7.a](04-services-and-security.md#topic-4.7.a) |
| Remote access VPN | — | نفق VPN من جهاز مستخدم واحد إلى بوابة المؤسسة، عبر IPsec/IKEv2 أو TLS. | [4.5](04-services-and-security.md#topic-4.5) |
| Repeatability | — | قدرة الأتمتة على تكرار التغيير نفسه بالنتيجة نفسها على أجهزة كثيرة. | [5.3](05-ai-operations-management.md#topic-5.3) |
| REST API | REST | واجهة برمجية فوق HTTP(S) بأفعال GET وPOST وPUT وDELETE، تستخدمها المتحكمات واللوحات السحابية. | [5.3](05-ai-operations-management.md#topic-5.3) |
| RESTCONF | RESTCONF | واجهة REST فوق HTTPS لنماذج YANG، ببيانات JSON أو XML. | [5.3](05-ai-operations-management.md#topic-5.3) |
| Restricted (data class) | — | أعلى تصنيف (كلمات مرور، مفاتيح، بيانات شخصية)؛ لا يُرسل إلى نموذج ذكاء اصطناعي أصلاً. | [5.2](05-ai-operations-management.md#topic-5.2) |
| Retries | — | إعادة إرسال الإطارات اللاسلكية؛ نسبتها العالية علامة على التداخل أو ضعف الإشارة. | [1.5.d](01-infrastructure-and-connectivity.md#topic-1.5.d) |
| RF (Radio Frequency) | RF | الموجات الراديوية التي تحمل Wi-Fi؛ خصائصها تحدد المدى والسعة. | [1.5.b](01-infrastructure-and-connectivity.md#topic-1.5.b) |
| RIR | RIR | السجلات الإقليمية للإنترنت التي توزع العناوين العامة. | [1.3](01-infrastructure-and-connectivity.md#topic-1.3) |
| Rising/Falling threshold | — | الحد الأعلى الذي يبدأ عنده storm control بالإسقاط، والحد الأدنى الذي يعود عنده التمرير. | [4.7.c](04-services-and-security.md#topic-4.7.c) |
| Roaming | — | انتقال العميل من نقطة وصول إلى أخرى أثناء الحركة؛ يقرره العميل غالباً. | [1.5.a](01-infrastructure-and-connectivity.md#topic-1.5.a) |
| Rogue DHCP server | — | خادم DHCP غير مصرح به يوزع بوابة أو DNS خاطئة؛ يوقفه DHCP Snooping. | [4.7.a](04-services-and-security.md#topic-4.7.a) |
| Rollover cable | — | كابل الكونسول الأزرق الذي يعكس الأسلاك كلها، لإدارة الجهاز من الحاسوب. | [1.1](01-infrastructure-and-connectivity.md#topic-1.1) |
| Root bridge | — | السويتش ذو أقل Bridge ID في VLAN؛ كل منافذه معيّنة ومنه تبدأ الشجرة؛ يُحدد بـ root primary/secondary. | [2.5.a](02-switching-and-access.md#topic-2.5.a) |
| Root guard | — | حماية على المنافذ النازلة تمنع سويتشاً أدنى من أن يصبح الجذر؛ عند وصول BPDU أفضل يصبح المنفذ Root Inconsistent. | [2.5.d](02-switching-and-access.md#topic-2.5.d) |
| Root Inconsistent / Loop Inconsistent | *ROOT_Inc / *LOOP_Inc | حالتا منفذ أوقفه Root guard أو Loop guard؛ يظهر BKN* في show spanning-tree. | [2.5.d](02-switching-and-access.md#topic-2.5.d) |
| Root path cost | — | مجموع تكاليف المنافذ من السويتش حتى الجذر؛ أقلها يحدد Root port. | [2.5.a](02-switching-and-access.md#topic-2.5.a) |
| Root port | — | منفذ السويتش غير الجذر صاحب أقل تكلفة إلى الجذر؛ واحد فقط لكل سويتش لكل VLAN. | [2.5.a](02-switching-and-access.md#topic-2.5.a) |
| Routed port | — | منفذ سويتش أُخرج من الطبقة الثانية بـ no switchport وأُعطي عنوان IP. | [2.1.a](02-switching-and-access.md#topic-2.1.a) |
| Router Advertisement | RA | رسالة ICMPv6 يعلن بها الراوتر البادئة والبوابة والأعلام؛ يرسلها لـ ff02::1 دورياً أو رداً على RS. | [4.7.d](04-services-and-security.md#topic-4.7.d) |
| Router ID | RID | معرف OSPF بصيغة IPv4 من 32 بت: يدوي أولاً، ثم أعلى عنوان Loopback، ثم أعلى عنوان واجهة فعلية؛ يجب أن يكون فريداً. | [3.3.d](03-ip-routing.md#topic-3.3.d) |
| Router lifetime | — | حقل في RA يحدد كم ثانية يعتبر المضيف المرسل بوابة افتراضية؛ الصفر يعني لست بوابة. | [4.7.d](04-services-and-security.md#topic-4.7.d) |
| Router-on-a-stick | ROAS | التوجيه بين VLANs على راوتر بواجهات فرعية فوق رابط Trunk واحد. | [2.1.b](02-switching-and-access.md#topic-2.1.b) |
| Router Solicitation | RS | رسالة ICMPv6 يرسلها المضيف إلى ff02::2 طالباً RA فورية. | [1.4](01-infrastructure-and-connectivity.md#topic-1.4) |
| Routing protocol | — | مصدر المسار الظاهر بحرف في أول سطر الجدول، مثل C وS وO. | [3.1](03-ip-routing.md#topic-3.1) |
| Routing table | — | جدول الراوتر الذي يضم لكل وجهة البادئة وAD والمقياس والقفزة التالية والواجهة. | [3.1](03-ip-routing.md#topic-3.1) |
| RRM | RRM | إدارة موارد الراديو في المتحكم: تعيين القنوات (DCA) والقدرة (TPC) تلقائياً. | [1.5.a](01-infrastructure-and-connectivity.md#topic-1.5.a) |
| RSSI | RSSI | قوة الإشارة المستقبلة بالـ dBm (مثل -65 dBm)؛ كلما اقتربت من الصفر كانت أقوى. | [1.5.b](01-infrastructure-and-connectivity.md#topic-1.5.b) |
| RSTP | RSTP | بروتوكول الشجرة الممتدة السريع (802.1w) بأدوار Root وDesignated وAlternate وBackup وحالات Discarding وLearning وForwarding. | [2.5.b](02-switching-and-access.md#topic-2.5.b) |
| Run (client state) | — | حالة العميل في Catalyst 9800 بعد نجاح الاقتران والمصادقة وحصوله على عنوان. | [1.5.c](01-infrastructure-and-connectivity.md#topic-1.5.c) |
| running-config / startup-config | — | الإعداد الحالي في الذاكرة، والإعداد المحفوظ في NVRAM الذي يُحمَّل عند الإقلاع. | [4.2](04-services-and-security.md#topic-4.2) |

<a id="a1-s"></a>

### S

| المصطلح (English) | الاختصار | المعنى بالعربية | انظر القسم |
|---|---|---|---|
| SAE | SAE | مصادقة متزامنة بين أنداد في الوضع WPA3-Personal؛ تقاوم تخمين كلمة المرور دون اتصال وتوفر Forward secrecy. | [1.5.c](01-infrastructure-and-connectivity.md#topic-1.5.c) |
| Scattering | — | تشتت الموجة في اتجاهات كثيرة عند سطح خشن أو جزيئات صغيرة. | [1.5.b](01-infrastructure-and-connectivity.md#topic-1.5.b) |
| SCP | SCP | نسخ الملفات الآمن فوق SSH (TCP 22)؛ على IOS XE يعمل خادماً بالأمر ip scp server enable مع AAA. | [4.2](04-services-and-security.md#topic-4.2) |
| Scripted automation | — | أتمتة بسكربت يتبع خطوات ثابتة كتبها الإنسان، بخلاف الوكيل الذي يقرر خطواته. | [5.1](05-ai-operations-management.md#topic-5.1) |
| SD-WAN | SD-WAN | شبكة واسعة معرفة بالبرمجيات تدار من متحكم مركزي. | [5.3](05-ai-operations-management.md#topic-5.3) |
| Secret (enable/username) | — | كلمة مرور مخزنة بتجزئة أحادية الاتجاه؛ scrypt (النوع 9) هو المفضل. | [4.1](04-services-and-security.md#topic-4.1) |
| Secure Client (remote access) | — | برنامج VPN على جهاز المستخدم يبني نفق IPsec/IKEv2 أو TLS إلى البوابة. | [4.5](04-services-and-security.md#topic-4.5) |
| Security Association | SA | اتفاق أحادي الاتجاه على الخوارزميات والمفاتيح بين طرفي IPsec، يعرف بـ SPI. | [4.5](04-services-and-security.md#topic-4.5) |
| Sequence numbers (ACL) | — | أرقام الأسطر في الـ Named ACL (10، 20...)؛ تسمح بإدراج سطر في المنتصف أو حذفه. | [4.6](04-services-and-security.md#topic-4.6) |
| Sequence numbers (syslog) | — | ترقيم رسائل السجل بالأمر service sequence-numbers لكشف المفقود منها. | [5.6](05-ai-operations-management.md#topic-5.6) |
| SERVFAIL | — | رد DNS يعني فشل الخادم في الحصول على إجابة، مثل تفويض أعرج. | [4.4](04-services-and-security.md#topic-4.4) |
| SET (Switch Embedded Teaming) | SET | تجميع بطاقات في Hyper-V مستقل عن السويتش. | [2.2.d](02-switching-and-access.md#topic-2.2.d) |
| Severity level | — | مستوى خطورة Syslog من 0 (Emergencies) إلى 7 (Debugging)؛ ضبط وجهة على مستوى يرسل ذلك المستوى وما هو أخطر منه. | [5.6](05-ai-operations-management.md#topic-5.6) |
| SFP / Transceiver | SFP | وحدة إرسال واستقبال قابلة للتبديل تحدد نوع الوسط والمسافة، مثل 1000BASE-SX أو 10GBASE-LR؛ يجب أن تتطابق على الطرفين. | [1.1](01-infrastructure-and-connectivity.md#topic-1.1) |
| SFTP | SFTP | بروتوكول نقل الملفات الآمن كنظام فرعي في SSH؛ يستخدمه الجهاز عميلاً لجلب الصور ونسخ الإعدادات. | [4.2](04-services-and-security.md#topic-4.2) |
| Shared kernel | — | الحاويات على المضيف الواحد تشترك في نواة نظام التشغيل نفسها. | [1.2](01-infrastructure-and-connectivity.md#topic-1.2) |
| Signaling (voice) | — | حركة إنشاء المكالمة وإنهائها (مثل SIP) مقابل حركة الصوت نفسها. | [2.2.c](02-switching-and-access.md#topic-2.2.c) |
| Signal levels | — | مستويات الإشارة: في الألياف قدرة الإرسال والاستقبال بالـ dBm، وفي اللاسلكي RSSI وSNR. | [1.1](01-infrastructure-and-connectivity.md#topic-1.1) |
| Site survey | — | مسح ميداني للموقع لقياس التغطية والتداخل قبل التركيب أو بعده. | [1.5.b](01-infrastructure-and-connectivity.md#topic-1.5.b) |
| Site-to-site VPN | — | نفق IPsec دائم بين بوابتين يربط شبكتي موقعين بشفافية للمضيفين. | [4.5](04-services-and-security.md#topic-4.5) |
| SLAAC | SLAAC | الإعداد التلقائي عديم الحالة في IPv6: يبني المضيف عنوانه من البادئة في RA ومعرف واجهته. | [1.4](01-infrastructure-and-connectivity.md#topic-1.4) |
| SLA (Service Level Agreement) | SLA | اتفاق مستوى الخدمة الذي يحدد زمن الاستجابة والإصلاح؛ وIP SLA ميزة القياس في IOS. | [2.4](02-switching-and-access.md#topic-2.4) |
| SNMP | SNMP | بروتوكول إدارة الشبكة البسيط: المدير يستطلع الوكلاء على UDP 161 ويستقبل Traps/Informs على UDP 162؛ SNMPv3 يضيف المصادقة والتشفير. | [5.4](05-ai-operations-management.md#topic-5.4) |
| SNMP agent | — | البرنامج على الجهاز المدار الذي يجيب على طلبات SNMP ويرسل التنبيهات. | [5.4](05-ai-operations-management.md#topic-5.4) |
| SNMPv2c | — | إصدار SNMP الذي يعتمد على Community نصية دون تشفير؛ للقراءة فقط إن اضطررت. | [5.4](05-ai-operations-management.md#topic-5.4) |
| SNMPv3 security levels | noAuthNoPriv / authNoPriv / authPriv | مستويات أمان SNMPv3؛ authPriv يجمع المصادقة (SHA) والتشفير (AES) وهو الموصى به. | [5.4](05-ai-operations-management.md#topic-5.4) |
| SNR | SNR | نسبة الإشارة إلى الضجيج: RSSI ناقص أرضية الضجيج بالـ dB؛ كلما ارتفعت أمكن معدل أعلى. | [1.5.b](01-infrastructure-and-connectivity.md#topic-1.5.b) |
| SOA record | SOA | سجل بداية السلطة في قمة المنطقة: الخادم الأساسي والرقم التسلسلي والمؤقتات. | [4.4](04-services-and-security.md#topic-4.4) |
| Software files | — | صور نظام التشغيل والحزم التي تُنقل وتُتحقق منها قبل الترقية. | [4.2](04-services-and-security.md#topic-4.2) |
| Source of truth | SoT | المرجع الموثوق الوحيد لحالة الشبكة المطلوبة، مثل مستودع Git أو IPAM؛ تُقارن به الأجهزة. | [5.3](05-ai-operations-management.md#topic-5.3) |
| Southbound API | SBI | الواجهات التي يتحدث بها المتحكم مع الأجهزة، مثل NETCONF وRESTCONF وSSH وSNMP. | [5.3](05-ai-operations-management.md#topic-5.3) |
| SPAN | SPAN | نسخ حركة منفذ أو VLAN إلى منفذ آخر لجهاز تحليل؛ يُعد بالأمر monitor session. | [2.2.e](02-switching-and-access.md#topic-2.2.e) |
| Spatial streams | — | تدفقات بيانات متوازية عبر هوائيات متعددة (MIMO) تضاعف السرعة. | [1.5.b](01-infrastructure-and-connectivity.md#topic-1.5.b) |
| Spectrum analysis | — | تحليل الطيف الراديوي لاكتشاف مصادر التداخل غير اللاسلكية. | [1.5.d](01-infrastructure-and-connectivity.md#topic-1.5.d) |
| Speed mismatch | — | اختلاف السرعة على طرفي الرابط؛ يجعل الرابط down/down، بخلاف عدم تطابق الاتجاه. | [1.1](01-infrastructure-and-connectivity.md#topic-1.1) |
| SPI | SPI | رقم 32 بت في رأس ESP يحدد الـ SA التي تفك بها الحزمة. | [4.5](04-services-and-security.md#topic-4.5) |
| Spine-leaf | — | معمارية مراكز البيانات: كل Leaf يتصل بكل Spine بمسافة ثابتة. | [1.2](01-infrastructure-and-connectivity.md#topic-1.2) |
| Split brain | — | فقدان زوج HA للاتصال بينهما فيظن كل منهما أنه النشط. | [2.2.e](02-switching-and-access.md#topic-2.2.e) |
| SSH | SSH | بروتوكول الإدارة الآمنة على TCP 22؛ يحتاج اسم مضيف واسم نطاق ومفتاح RSA، والإصدار 2. | [4.2](04-services-and-security.md#topic-4.2) |
| SSID | SSID | اسم الشبكة اللاسلكية الذي يختاره العميل. | [1.6](01-infrastructure-and-connectivity.md#topic-1.6) |
| StackWise | — | تقنية Cisco لتكديس سويتشات Catalyst كجهاز واحد. | [2.1.c](02-switching-and-access.md#topic-2.1.c) |
| Standard ACL | — | قائمة تطابق عنوان المصدر فقط؛ أرقامها 1–99 و1300–1999، وتوضع قرب الوجهة. | [4.6](04-services-and-security.md#topic-4.6) |
| Standby (HSRP state) | — | حالة الراوتر الاحتياطي الجاهز ليصبح Active. | [3.4](03-ip-routing.md#topic-3.4) |
| Stateful DHCPv6 | — | خادم DHCPv6 يوزع العناوين ويتتبعها (العلم M في RA). | [1.4](01-infrastructure-and-connectivity.md#topic-1.4) |
| Stateless DHCPv6 | — | يبني العميل عنوانه بـ SLAAC ويأخذ من DHCPv6 معلومات إضافية مثل DNS (العلم O). | [1.4](01-infrastructure-and-connectivity.md#topic-1.4) |
| Static NAT | — | ترجمة ثابتة واحد لواحد بين عنوان داخلي وعام، لخادم يجب الوصول إليه من الخارج. | [4.3](04-services-and-security.md#topic-4.3) |
| Static route | S | مسار مكتوب يدوياً بالأمر ip route أو ipv6 route؛ قيمته الإدارية 1 افتراضياً. | [3.2.a](03-ip-routing.md#topic-3.2.a) |
| Sticky client | — | عميل يبقى متصلاً بنقطة وصول بعيدة رغم وجود أقرب، فيضعف أداؤه. | [1.5.b](01-infrastructure-and-connectivity.md#topic-1.5.b) |
| Sticky MAC | — | في Port Security: تعلّم العناوين ديناميكياً وكتابتها في running-config؛ تحتاج حفظاً لتبقى بعد إعادة التشغيل. | [4.7.e](04-services-and-security.md#topic-4.7.e) |
| Storm control | — | حد لحركة البث أو المتعدد أو الـ Unknown Unicast على المنفذ كنسبة أو bps أو pps؛ عند التجاوز تُسقط الحركة مع Trap أو إغلاق اختياري. | [4.7.c](04-services-and-security.md#topic-4.7.c) |
| Straight-through cable | — | كابل بنفس الترتيب على الطرفين، بين أجهزة مختلفة كالحاسوب والسويتش. | [1.1](01-infrastructure-and-connectivity.md#topic-1.1) |
| Streaming telemetry | — | دفع الجهاز للبيانات باستمرار إلى المجمع بدل استطلاعه؛ أدق وأسرع من SNMP. | [5.4](05-ai-operations-management.md#topic-5.4) |
| Subinterface | — | واجهة منطقية على واجهة فيزيائية، تُربط بـ VLAN بالأمر encapsulation dot1Q. | [2.1.b](02-switching-and-access.md#topic-2.1.b) |
| Subnet ID | — | البتات بين بادئة التوجيه العامة ومعرف الواجهة في IPv6 (16 بت في /48 إلى /64). | [1.4](01-infrastructure-and-connectivity.md#topic-1.4) |
| Subnet mask | — | القناع الذي يفصل جزء الشبكة عن جزء المضيف في عنوان IPv4. | [1.3](01-infrastructure-and-connectivity.md#topic-1.3) |
| Subnetting | — | تقسيم شبكة إلى شبكات أصغر باستعارة بتات من جزء المضيف: عدد المضيفين 2^h − 2. | [1.3](01-infrastructure-and-connectivity.md#topic-1.3) |
| Summary route | — | مسار واحد يغطي عدة شبكات متجاورة، يُعلن بقناع أقصر. | [3.2.b](03-ip-routing.md#topic-3.2.b) |
| Superior BPDU | — | رسالة BPDU تعلن جذراً أفضل (Bridge ID أقل) من الجذر الحالي. | [2.5.d](02-switching-and-access.md#topic-2.5.d) |
| Supplicant | — | برنامج العميل في 802.1X الذي يقدم الهوية والاعتماد. | [1.5.c](01-infrastructure-and-connectivity.md#topic-1.5.c) |
| SVI | SVI | واجهة VLAN الافتراضية (interface vlan) في السويتش؛ تحمل عنوان الإدارة أو بوابة VLAN على سويتش الطبقة الثالثة. | [2.1.d](02-switching-and-access.md#topic-2.1.d) |
| Switch-dependent teaming | — | أسلوب Teaming يتطلب إعداد السويتش (EtherChannel static أو LACP)، مثل IP hash أو LACP mode 4. | [2.2.d](02-switching-and-access.md#topic-2.2.d) |
| Switch-independent teaming | — | أسلوب Teaming لا يتطلب إعداداً خاصاً في السويتش: كل منفذ Trunk مستقل ولا EtherChannel. | [2.2.d](02-switching-and-access.md#topic-2.2.d) |
| Switchport | — | منفذ في الطبقة الثانية (Access أو Trunk)؛ الأمر no switchport يحوله إلى منفذ موجه. | [2.1.a](02-switching-and-access.md#topic-2.1.a) |
| Switch stack | — | عدة سويتشات موصولة بكابلات خاصة تعمل كجهاز واحد بإعداد واحد. | [2.1.a](02-switching-and-access.md#topic-2.1.a) |
| Syslog | — | معيار رسائل السجل المرسلة إلى خادم على UDP 514؛ وصيغة الرسالة في IOS هي: %FACILITY-SEVERITY-MNEMONIC: description. | [5.6](05-ai-operations-management.md#topic-5.6) |

<a id="a1-t"></a>

### T

| المصطلح (English) | الاختصار | المعنى بالعربية | انظر القسم |
|---|---|---|---|
| TACACS+ | TACACS+ | بروتوكول AAA من Cisco على TCP 49؛ يشفر الحزمة كلها ويفصل المصادقة عن التفويض، فيناسب إدارة الأجهزة وتفويض الأوامر. | [4.1](04-services-and-security.md#topic-4.1) |
| Tag (802.1Q) | — | الحقل المضاف إلى الإطار على Trunk يحمل رقم VLAN والأولوية. | [2.1.b](02-switching-and-access.md#topic-2.1.b) |
| Task (Ansible) | — | خطوة واحدة في Play تستدعي وحدة بمعاملات. | [5.5](05-ai-operations-management.md#topic-5.5) |
| TDR (Time Domain Reflectometer) | TDR | اختبار كابل مدمج في السويتش يرسل نبضة ويقيس الانعكاس ليحدد طول كل زوج وحالته (Open أو Short). | [1.1](01-infrastructure-and-connectivity.md#topic-1.1) |
| Telnet | — | إدارة عن بعد على TCP 23 بنص واضح؛ تُمنع بالأمر transport input ssh. | [4.1](04-services-and-security.md#topic-4.1) |
| Temporary (privacy) address | — | عنوان IPv6 عشوائي مؤقت يستخدمه المضيف للخروج بدل EUI-64 حمايةً للخصوصية. | [1.4](01-infrastructure-and-connectivity.md#topic-1.4) |
| Terraform | — | أداة IaC تصريحية تعرض الخطة (plan) قبل التطبيق (apply). | [5.3](05-ai-operations-management.md#topic-5.3) |
| TFTP/FTP | — | بروتوكولا نقل ملفات قديمان بلا تشفير (TFTP على UDP 69 دون مصادقة)؛ يحل محلهما SCP/SFTP. | [4.2](04-services-and-security.md#topic-4.2) |
| Timestamps (service timestamps) | — | إضافة التاريخ والوقت (واختيارياً بالمللي ثانية مع الكلمة msec) إلى كل رسالة سجل؛ بدونه لا يمكن ترتيب الأحداث. | [5.6](05-ai-operations-management.md#topic-5.6) |
| TKIP | TKIP | آلية تشفير قديمة من الإصدار الأول من WPA؛ مهملة ولا تُستخدم. | [1.5.c](01-infrastructure-and-connectivity.md#topic-1.5.c) |
| TLS VPN | — | شبكة VPN للوصول عن بعد تعتمد على TLS (وتسمى أحياناً SSL VPN)، وهي بديل IPsec للمستخدمين. | [4.5](04-services-and-security.md#topic-4.5) |
| Tool allow-list | — | قائمة صريحة بالأدوات والأوامر المسموح للوكيل باستدعائها، وكل ما عداها مرفوض. | [5.1](05-ai-operations-management.md#topic-5.1) |
| Tools/Actions (AI agent) | — | الوظائف التي يستطيع الوكيل استدعاءها، مثل تشغيل show أو قراءة تذكرة أو اقتراح تغيير. | [5.1](05-ai-operations-management.md#topic-5.1) |
| Topology change | TC | حدث STP عند تحول منفذ غير طرفي إلى Forwarding، يجعل السويتشات تمسح جداول MAC بسرعة؛ PortFast يمنعه على الأطراف. | [2.5.b](02-switching-and-access.md#topic-2.5.b) |
| Topology diagram | — | مخطط الشبكة الذي تُتحقق دقته بمقارنته مع مخرجات CDP وLLDP. | [2.3](02-switching-and-access.md#topic-2.3) |
| TPC | TPC | التحكم في قدرة الإرسال في RRM لتقليل التداخل بين نقاط الوصول. | [1.5.a](01-infrastructure-and-connectivity.md#topic-1.5.a) |
| Traceroute | — | أداة تكشف مسار الحزمة قفزة بقفزة بزيادة TTL؛ tracert في Windows. | [2.4](02-switching-and-access.md#topic-2.4) |
| Traffic steering | — | توجيه حركة وجهة معينة في مسار مختلف عن البقية، مثلاً بمسار مضيف. | [3.2.c](03-ip-routing.md#topic-3.2.c) |
| Transition mode (WPA3) | — | وضع يقبل WPA2 وWPA3 معاً على SSID واحد لدعم الأجهزة القديمة. | [1.5.c](01-infrastructure-and-connectivity.md#topic-1.5.c) |
| Transparent mode | — | وضع جدار ناري يعمل كجسر في الطبقة الثانية دون أن يكون قفزة توجيه. | [2.2.e](02-switching-and-access.md#topic-2.2.e) |
| Transport mode | — | وضع IPsec الذي يحمي حمولة الحزمة ويبقي رأس IP الأصلي؛ للحماية بين مضيفين أو مع GRE. | [4.5](04-services-and-security.md#topic-4.5) |
| Trap/Inform | — | رسائل يرسلها الوكيل من تلقاء نفسه إلى NMS على UDP 162؛ Inform يتطلب إشعار استلام وTrap لا. | [5.4](05-ai-operations-management.md#topic-5.4) |
| Triage/Correlation | — | فرز التنبيهات وربط المتشابه منها لإيجاد السبب الجذري؛ استخدام قوي للوكلاء. | [5.1](05-ai-operations-management.md#topic-5.1) |
| Trunk port | — | منفذ يحمل عدة VLANs بوسم 802.1Q، مع Native VLAN بلا وسم. | [2.1.b](02-switching-and-access.md#topic-2.1.b) |
| Trust boundary | — | النقطة التي يبدأ عندها الوثوق بعلامات QoS؛ يمدها السويتش إلى الهاتف عند اكتشافه. | [2.2.c](02-switching-and-access.md#topic-2.2.c) |
| Trusted port | — | منفذ يثق به DHCP Snooping أو DAI (نحو الخادم أو الوصلة الصاعدة) فلا يفحص رسائله. | [4.7.a](04-services-and-security.md#topic-4.7.a) |
| TTL (LLDP/DNS) | TTL | مدة صلاحية المعلومة: في LLDP مدة الاحتفاظ، وفي DNS مدة تخزين الإجابة. | [2.3](02-switching-and-access.md#topic-2.3) |
| Tunnel mode | — | وضع IPsec الذي يغلف الحزمة الأصلية كلها داخل رأس IP جديد بين البوابتين؛ الافتراضي في VPN بين المواقع. | [4.5](04-services-and-security.md#topic-4.5) |
| Two-port MAC relay | — | السويتش الصغير المدمج في هاتف IP الذي يصل الحاسوب. | [2.2.c](02-switching-and-access.md#topic-2.2.c) |

<a id="a1-u"></a>

### U

| المصطلح (English) | الاختصار | المعنى بالعربية | انظر القسم |
|---|---|---|---|
| UDP | UDP | بروتوكول نقل بلا اتصال، يستخدمه DHCP وDNS وSNMP وSyslog. | [5.4](05-ai-operations-management.md#topic-5.4) |
| Unicast | — | عنوان أو حركة من جهاز إلى جهاز واحد. | [1.4](01-infrastructure-and-connectivity.md#topic-1.4) |
| Unidirectional link | — | رابط يعمل في اتجاه واحد فقط (غالباً ليف تالف)؛ يحميه Loop guard. | [2.5.d](02-switching-and-access.md#topic-2.5.d) |
| U-NII | U-NII | تقسيمات نطاقي 5 و6 GHz (U-NII-1 حتى U-NII-8)؛ بعضها يتطلب DFS. | [1.5.a](01-infrastructure-and-connectivity.md#topic-1.5.a) |
| Unique local address | ULA | عنوان IPv6 خاص من fc00::/7 (عملياً fd00::/8)، لا يُوجه على الإنترنت. | [1.4](01-infrastructure-and-connectivity.md#topic-1.4) |
| Unknown unicast | — | إطار لعنوان MAC غير موجود في الجدول فيُغمر؛ أحد أنواع الحركة التي يحدها storm control. | [4.7.c](04-services-and-security.md#topic-4.7.c) |
| Unreachable (ping U) | — | الرمز U في ping يعني أن راوتراً أرسل ICMP Destination Unreachable. | [2.4](02-switching-and-access.md#topic-2.4) |
| Untrusted port | — | منفذ يفحص عليه DHCP Snooping وDAI الرسائل؛ الافتراضي لكل المنافذ عند تفعيل الميزة. | [4.7.a](04-services-and-security.md#topic-4.7.a) |
| UTP | UTP | كابل نحاسي مزدوج مجدول غير مدرع بفئات (Cat5e وCat6...) حتى 100 متر. | [1.1](01-infrastructure-and-connectivity.md#topic-1.1) |

<a id="a1-v"></a>

### V

| المصطلح (English) | الاختصار | المعنى بالعربية | انظر القسم |
|---|---|---|---|
| vDS / vSS | — | السويتش الافتراضي الموزع (يدار مركزياً ويدعم LACP) والقياسي (لكل مضيف). | [2.2.d](02-switching-and-access.md#topic-2.2.d) |
| Version control | — | حفظ الملفات بسجل تغييرات كامل (Git) يسمح بالمراجعة والتراجع. | [5.3](05-ai-operations-management.md#topic-5.3) |
| Violation mode | — | إجراء Port Security عند المخالفة: protect يسقط بصمت، restrict يسقط ويسجل ويعد، shutdown (الافتراضي) يعطل المنفذ. | [4.7.e](04-services-and-security.md#topic-4.7.e) |
| Virtual IP | VIP | عنوان البوابة الافتراضي الذي يضبطه المضيفون، ويحمله الراوتر النشط في FHRP. | [3.4](03-ip-routing.md#topic-3.4) |
| Virtualization | — | تجريد العتاد لتشغيل عدة أنظمة أو تطبيقات معزولة على خادم واحد. | [1.2](01-infrastructure-and-connectivity.md#topic-1.2) |
| Virtual MAC | — | عنوان MAC الافتراضي لمجموعة FHRP، وهو 0000.0c07.acXX في HSRPv1، و0000.0c9f.fXXX في HSRPv2، و0000.5e00.01XX في VRRP. | [3.4](03-ip-routing.md#topic-3.4) |
| Virtual machine | VM | حاسوب افتراضي كامل بنظام ضيف وعتاد افتراضي (vCPU وvNIC) يعمل فوق مشرف افتراضي. | [1.2](01-infrastructure-and-connectivity.md#topic-1.2) |
| Virtual switch | vSwitch | سويتش برمجي داخل المضيف الافتراضي يربط vNICs بالمنافذ الفيزيائية (vSS أو vDS). | [2.2.d](02-switching-and-access.md#topic-2.2.d) |
| VLAN | VLAN | شبكة محلية منطقية تفصل نطاقات البث على السويتش نفسه؛ رقمها 12 بت (1–4094). | [2.1.b](02-switching-and-access.md#topic-2.1.b) |
| vMotion | — | نقل آلة افتراضية حية بين مضيفين؛ له VLAN خاصة عادة. | [2.2.d](02-switching-and-access.md#topic-2.2.d) |
| vNIC | vNIC | بطاقة الشبكة الافتراضية في الآلة الافتراضية، لها عنوان MAC خاص. | [1.2](01-infrastructure-and-connectivity.md#topic-1.2) |
| Voice VLAN | — | شبكة VLAN منفصلة لحركة الهاتف الموسومة على منفذ الوصول نفسه، تُعلن للهاتف عبر CDP أو LLDP-MED. | [2.2.c](02-switching-and-access.md#topic-2.2.c) |
| VoIP phone | — | هاتف IP يحتاج PoE وVLAN صوت وجودة خدمة، وفيه سويتش صغير للحاسوب خلفه. | [2.2.c](02-switching-and-access.md#topic-2.2.c) |
| VRF | VRF | جدول توجيه مستقل داخل الجهاز يفصل الشبكات المنطقية. | [1.2](01-infrastructure-and-connectivity.md#topic-1.2) |
| VRRP | VRRP | بروتوكول التكرار القياسي (RFC 5798 للإصدار 3)؛ Master وBackup، والاستباق مفعل افتراضياً، والإعلانات إلى 224.0.0.18. | [3.4](03-ip-routing.md#topic-3.4) |
| VST (Virtual Switch Tagging) | VST | وسم VLAN في السويتش الافتراضي لكل Port group، فيكون منفذ السويتش الفيزيائي Trunk. | [2.2.d](02-switching-and-access.md#topic-2.2.d) |
| VTI | VTI | واجهة نفق افتراضية تحمل IPsec، فيُوجَّه إليها كأي واجهة بدل Crypto map. | [4.5](04-services-and-security.md#topic-4.5) |

<a id="a1-w"></a>

### W

| المصطلح (English) | الاختصار | المعنى بالعربية | انظر القسم |
|---|---|---|---|
| Wait timer | — | مؤقت OSPF على شبكات البث (يساوي Dead) ينتظر فيه الراوتر قبل انتخاب DR. | [3.3.c](03-ip-routing.md#topic-3.3.c) |
| Wavelength | — | المسافة بين قمتين في الموجة؛ تقصر كلما ارتفع التردد. | [1.5.b](01-infrastructure-and-connectivity.md#topic-1.5.b) |
| Wi-Fi 6E | — | هو Wi-Fi 6 مع إضافة نطاق 6 GHz. | [1.5.a](01-infrastructure-and-connectivity.md#topic-1.5.a) |
| Wildcard mask | — | قناع عكسي في ACL وOSPF: 0 يجب أن يطابق و1 لا يهم؛ يساوي 255.255.255.255 ناقص القناع. | [4.6](04-services-and-security.md#topic-4.6) |
| Wireshark | — | أداة تحليل الحزم المفتوحة المصدر لقراءة ملفات الالتقاط. | [2.4](02-switching-and-access.md#topic-2.4) |
| WLC | WLC | متحكم الشبكة اللاسلكية الذي يدير نقاط الوصول خفيفة الوزن، مثل Catalyst 9800. | [2.2.b](02-switching-and-access.md#topic-2.2.b) |
| WPA2 | WPA2 | معيار أمن Wi-Fi بتشفير AES-CCMP؛ الشخصي بـ PSK وعرضة لتخمين كلمة المرور دون اتصال بعد التقاط المصافحة. | [1.5.c](01-infrastructure-and-connectivity.md#topic-1.5.c) |
| WPA3 | WPA3 | الجيل الحالي من أمن Wi-Fi، يستخدم SAE للوضع الشخصي، و802.1X للوضع المؤسسي مع وضع 192-bit اختياري، وPMF إلزامي؛ شرط لنطاق 6 GHz. | [1.5.c](01-infrastructure-and-connectivity.md#topic-1.5.c) |

<a id="a1-y"></a>

### Y

| المصطلح (English) | الاختصار | المعنى بالعربية | انظر القسم |
|---|---|---|---|
| YAML | YAML | صيغة بيانات نصية قائمة على المسافات البادئة، تُكتب بها Playbooks وInventory في Ansible وملفات IaC. | [5.3](05-ai-operations-management.md#topic-5.3) |

<a id="a1-z"></a>

### Z

| المصطلح (English) | الاختصار | المعنى بالعربية | انظر القسم |
|---|---|---|---|
| Zigbee | — | بروتوكول لاسلكي منخفض الطاقة لإنترنت الأشياء في 2.4 GHz، مصدر تداخل محتمل. | [1.5.d](01-infrastructure-and-connectivity.md#topic-1.5.d) |
| Zone apex | — | قمة المنطقة (مثل corp.example.com نفسه) حيث سجلا SOA وNS، ولا يجوز فيها CNAME. | [4.4](04-services-and-security.md#topic-4.4) |
| Zone (DNS) | — | جزء من شجرة DNS يديره خادم موثوق ويضم سجلاته. | [4.4](04-services-and-security.md#topic-4.4) |
| Zone transfer | AXFR | نسخ المنطقة كاملة من الخادم الأساسي إلى الثانوي عبر TCP 53. | [4.4](04-services-and-security.md#topic-4.4) |

---

### مصطلحات يكثر الخلط بينها

هذه أزواج من المصطلحات تتشابه في الاسم أو الوظيفة، ويأتي عليها كثير من الأسئلة التي تختبر الفهم الدقيق لا الحفظ. اقرأ كل سطر وحاول أن تشرح الفرق بصوت عالٍ قبل أن تنتقل إلى التالي.

| الزوج | الفرق باختصار | القسم |
|---|---|---|
| Duplex mismatch / Speed mismatch | عدم تطابق الاتجاه يبقي الرابط up مع تصادمات متأخرة وأخطاء CRC؛ أما عدم تطابق السرعة فيُسقط الرابط إلى down/down. | [1.1](01-infrastructure-and-connectivity.md#topic-1.1) |
| VM / Container | الآلة الافتراضية تحمل نظام تشغيل ضيفاً كاملاً فوق مشرف افتراضي؛ الحاوية تشارك نواة المضيف وتحمل التطبيق ومكتباته فقط. | [1.2](01-infrastructure-and-connectivity.md#topic-1.2) |
| APIPA / Link-local IPv6 | 169.254.0.0/16 علامة فشل DHCP في IPv4؛ أما fe80::/10 فموجود دائماً على كل واجهة IPv6 وهو طبيعي. | [1.3](01-infrastructure-and-connectivity.md#topic-1.3) |
| SLAAC / Stateful DHCPv6 | في SLAAC يبني المضيف عنوانه من البادئة في RA؛ في DHCPv6 ذي الحالة يوزع الخادم العنوان ويتتبعه. | [1.4](01-infrastructure-and-connectivity.md#topic-1.4) |
| RSSI / SNR | الأول قوة الإشارة وحدها؛ والثاني الفرق بينها وبين أرضية الضجيج، وهو الذي يحدد معدل البيانات الممكن. | [1.5.b](01-infrastructure-and-connectivity.md#topic-1.5.b) |
| WPA2-Personal / WPA3-Personal | الأول بـ PSK ويمكن تخمين كلمة مروره دون اتصال؛ الثاني بـ SAE مع PMF إلزامي وForward secrecy. | [1.5.c](01-infrastructure-and-connectivity.md#topic-1.5.c) |
| CCI / ACI | التداخل على القناة نفسها يقسم وقت البث؛ التداخل من قناة مجاورة متراكبة يرفع الضجيج. | [1.5.d](01-infrastructure-and-connectivity.md#topic-1.5.d) |
| Local mode / FlexConnect local switching | في الأول كل حركة العملاء داخل نفق CAPWAP ومنفذ AP هو Access؛ في الثاني تضع الـ AP الحركة على VLAN محلية ومنفذها Trunk. | [2.2.b](02-switching-and-access.md#topic-2.2.b) |
| CDP / LLDP | الأول خاص بـ Cisco ويعمل افتراضياً؛ الثاني قياسي (802.1AB) وغالباً يحتاج lldp run. | [2.3](02-switching-and-access.md#topic-2.3) |
| Root port / Designated port | منفذ الجذر يتجه نحو الجذر (واحد لكل سويتش)؛ المنفذ المعيّن يخدم المقطع بعيداً عن الجذر (واحد لكل مقطع). | [2.5.a](02-switching-and-access.md#topic-2.5.a) |
| BPDU guard / Root guard / Loop guard | الأول يعطل منفذ الطرف إذا وصله أي BPDU؛ الثاني يوقف المنفذ النازل إذا وصله BPDU أفضل؛ الثالث يوقف المنفذ غير المعيّن إذا انقطعت عنه BPDUs. | [2.5.d](02-switching-and-access.md#topic-2.5.d) |
| AD / Metric | المسافة الإدارية تفاضل بين مصادر مختلفة؛ المقياس يفاضل بين مسارات البروتوكول نفسه؛ وكلاهما بعد أطول تطابق. | [3.1](03-ip-routing.md#topic-3.1) |
| Host route / Network route | الأول /32 أو /128 لعنوان واحد؛ الثاني لشبكة كاملة بقناعها. | [3.2.c](03-ip-routing.md#topic-3.2.c) |
| DR / BDR / DROTHER | يبني DR وBDR حالة FULL مع الجميع؛ ويبقى DROTHER في 2WAY مع أمثاله؛ والانتخاب غير استباقي. | [3.3.c](03-ip-routing.md#topic-3.3.c) |
| HSRP / VRRP | الأول من Cisco بدوري Active/Standby والاستباق فيه معطل افتراضياً؛ والثاني قياسي بدوري Master/Backup والاستباق فيه مفعل افتراضياً. | [3.4](03-ip-routing.md#topic-3.4) |
| TACACS+ / RADIUS | الأول على TCP 49 ويشفر الحزمة كلها ويفصل التفويض؛ الثاني على UDP 1812/1813 ويشفر كلمة المرور فقط. | [4.1](04-services-and-security.md#topic-4.1) |
| SCP / SFTP | كلاهما فوق SSH؛ SCP نسخ مباشر، وSFTP نظام فرعي يدعم التصفح والعمليات على الملفات. | [4.2](04-services-and-security.md#topic-4.2) |
| Inside local / Inside global | العنوان الخاص الحقيقي للمضيف الداخلي، والعنوان العام الذي يمثله بعد الترجمة. | [4.3](04-services-and-security.md#topic-4.3) |
| NXDOMAIN / NOERROR بلا إجابة | الأول: الاسم غير موجود؛ الثاني: الاسم موجود لكن نوع السجل المطلوب غير موجود. | [4.4](04-services-and-security.md#topic-4.4) |
| Tunnel mode / Transport mode | الأول يغلف الحزمة الأصلية كلها برأس جديد (بين البوابات)؛ الثاني يحمي الحمولة ويبقي الرأس الأصلي. | [4.5](04-services-and-security.md#topic-4.5) |
| Standard ACL / Extended ACL | الأولى تطابق المصدر فقط وتوضع قرب الوجهة؛ الثانية تطابق المصدر والوجهة والبروتوكول والمنفذ وتوضع قرب المصدر. | [4.6](04-services-and-security.md#topic-4.6) |
| DHCP snooping / DAI | الأول يمنع خوادم DHCP المزيفة ويبني جدول الربط؛ الثاني يستخدم ذلك الجدول ليمنع تسميم ARP. | [4.7.b](04-services-and-security.md#topic-4.7.b) |
| Storm control / Port security | الأول يحد حجم البث والمتعدد؛ الثاني يحد عدد عناوين MAC وهويتها على المنفذ. | [4.7.c](04-services-and-security.md#topic-4.7.c) |
| RA guard / DHCPv6 Guard | الأول يسقط إعلانات الراوتر المزيفة؛ الثاني يسقط رسائل خوادم DHCPv6 المزيفة. | [4.7.d](04-services-and-security.md#topic-4.7.d) |
| protect / restrict / shutdown | أوضاع مخالفة Port Security: إسقاط صامت، إسقاط مع سجل وعداد، تعطيل المنفذ (الافتراضي). | [4.7.e](04-services-and-security.md#topic-4.7.e) |
| GenAI assistant / AI agent | المساعد يقترح ويجيب فقط؛ الوكيل يخطط ويستدعي أدوات وينفذ خطوات بنفسه تحت ضوابط. | [5.1](05-ai-operations-management.md#topic-5.1) |
| Human-in-the-loop / Human-on-the-loop | في الأول يوافق الإنسان قبل كل إجراء؛ في الثاني يعمل النظام ويراقبه الإنسان ويستطيع الإيقاف. | [5.1](05-ai-operations-management.md#topic-5.1) |
| Persona / Instructions / Output format | الدور الذي يتقمصه النموذج، والمهمة وقيودها، وشكل الإجابة المطلوب؛ ثلاثة مكونات مستقلة في الطلب الجيد. | [5.2](05-ai-operations-management.md#topic-5.2) |
| Automation-based / Infrastructure as Code | الأول سكربتات وأدوات تنفذ التغيير؛ الثاني يجعل الملفات في Git مصدر الحقيقة وتمر كل التغييرات بالمراجعة والاختبار. | [5.3](05-ai-operations-management.md#topic-5.3) |
| NBI / SBI | الواجهة الشمالية بين المتحكم والتطبيقات (REST غالباً)؛ الجنوبية بين المتحكم والأجهزة (NETCONF وSSH وSNMP). | [5.3](05-ai-operations-management.md#topic-5.3) |
| Trap / Inform | كلاهما رسالة من الوكيل إلى المدير على UDP 162؛ Inform يُؤكد استلامه ويُعاد إرساله، وTrap لا. | [5.4](05-ai-operations-management.md#topic-5.4) |
| ios_command / ios_config | الأولى لتنفيذ أوامر show وقراءة المخرجات؛ الثانية لإضافة أسطر إعداد بشكل متكرر الأثر (Idempotent). | [5.5](05-ai-operations-management.md#topic-5.5) |
| Facility / Severity | المنشأة تحدد مصدر الرسالة أو تصنيفها على الخادم؛ الخطورة رقم من 0 (الأخطر) إلى 7 (الأقل). | [5.6](05-ai-operations-management.md#topic-5.6) |

**تذكير أخير:** الحفظ وحده لا يكفي. كل مصطلح في هذا القاموس مرتبط بقسم فيه مثال عملي وأخطاء شائعة واستكشاف أعطال، وبـ Labs تستطيع فيها أن ترى المصطلح يعمل على جهاز حقيقي أو محاكٍ. المصطلح الذي رأيته في مخرجات `show` بنفسك لن تنساه في الامتحان.

