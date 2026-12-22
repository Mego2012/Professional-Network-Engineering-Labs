## الملحق A1 — قاموس المصطلحات (Glossary)

هذا القاموس يجمع المصطلحات التقنية الواردة في فصول الكتاب الستة وفي التمهيد التاريخي وأقسام المناهج السابقة، مرتبة أبجدياً حسب الاسم الإنجليزي لأن الامتحان والأجهزة والوثائق كلها بالإنجليزية. لكل مصطلح: اسمه الإنجليزي، واختصاره إن وُجد، ومعناه بعربية واضحة، ورابط إلى القسم الذي يشرحه بالتفصيل أو يستخدمه في سياق عملي.

**كيف تستخدم هذا الملحق؟**

- **أثناء القراءة:** إذا صادفت مصطلحاً لم تفهمه، ابحث عنه هنا (Ctrl+F في المتصفح أو ملف PDF)، ثم ارجع إلى القسم المرتبط به.
- **للمراجعة السريعة:** غطِّ عمود «المعنى بالعربية» واختبر نفسك: هل تستطيع شرح المصطلح بكلماتك؟ ثم غطِّ عمود المصطلح واقرأ التعريف وحاول تسمية المصطلح؛ هكذا يأتي كثير من أسئلة الامتحان.
- **الاختصارات:** الامتحان يستخدم الاختصارات كثيراً دون شرحها، فاحفظ عمود «الاختصار» جيداً، وانتبه للاختصارات المتشابهة مثل DR وBDR وDP وRP.
- **الأرقام:** القيم الافتراضية المذكورة هنا (الـ Timers والأولويات والـ Ports) هي قيم Cisco IOS/IOS XE الشائعة، وقد تختلف بين المنصات والإصدارات. الجداول المجمعة للحفظ موجودة في [الملحق A3](A3-exam-guide.md).

الفهرس الحرفي: 0–9 · A · B · C · D · E · F · G · H · I · J · K · L · M · N · O · P · Q · R · S · T · U · V · W · X · Y · Z

عدد المصطلحات في هذا الإصدار: **591** مصطلحاً، منها مصطلحات التمهيد التاريخي وموضوعات المناهج السابقة (L1–L3) مع روابطها.


### 0–9

| المصطلح (English) | الاختصار | المعنى بالعربية | انظر القسم |
|---|---|---|---|
| 802.11 (Wi-Fi standards) | Wi-Fi | عائلة معايير IEEE للشبكات اللاسلكية المحلية، مثل 802.11n (Wi-Fi 4) و802.11ac (Wi-Fi 5) و802.11ax (Wi-Fi 6/6E). | [1.11.c](01-network-fundamentals.md#topic-1.11.c) |
| 802.1Q | dot1Q | معيار IEEE لوسم الإطارات على وصلات Trunk؛ يُدرج وسماً بطول 4 بايت بين الـ Source MAC وحقل EtherType، يحمل رقم VLAN في 12 بت وأولوية في 3 بت. | [2.2.b](02-network-access.md#topic-2.2.b) |
| 802.1X | — | معيار IEEE للتحكم في الوصول على مستوى المنفذ: لا يمرر السويتش أو نقطة الوصول حركة الجهاز حتى ينجح في المصادقة عبر خادم RADIUS. | [5.8](05-security-fundamentals.md#topic-5.8) |
| 802.3af | PoE | أول معيار لتغذية الطاقة عبر Ethernet، يقدم حتى 15.4 واط عند منفذ السويتش. | [1.1.h](01-network-fundamentals.md#topic-1.1.h) |
| 802.3at | PoE+ | معيار PoE المحسّن الذي يرفع القدرة إلى 30 واط عند منفذ السويتش، ويكفي معظم نقاط الوصول الحديثة. | [1.1.h](01-network-fundamentals.md#topic-1.1.h) |
| 802.3bt | PoE++ / 4PPoE | معيار يستخدم الأزواج الأربعة في الكابل ويقدم 60 واط (Type 3) أو 90 واط (Type 4) عند منفذ السويتش؛ وتسمي Cisco قدراتها المقابلة UPoE (60 واط) وUPoE+ (90 واط). | [1.1.h](01-network-fundamentals.md#topic-1.1.h) |

### A

| المصطلح (English) | الاختصار | المعنى بالعربية | انظر القسم |
|---|---|---|---|
| AAA server | — | خادم مركزي (RADIUS أو TACACS+) يتولى المصادقة والتفويض والمحاسبة لعدة أجهزة. | [2.8](02-network-access.md#topic-2.8) |
| Absorption / Reflection / Refraction / Scattering | — | تأثيرات المواد على الإشارة اللاسلكية: امتصاص (الماء والجدران)، انعكاس (المعادن)، انكسار، تبعثر. | [1.11.c](01-network-fundamentals.md#topic-1.11.c) |
| Access Control Entry | ACE | سطر واحد داخل قائمة التحكم بالوصول، يحدد شرط تطابق وإجراءً (permit أو deny). | [5.6](05-security-fundamentals.md#topic-5.6) |
| Access Control List | ACL | قائمة مرتبة من القواعد يقارن بها الجهاز الحزم من الأعلى إلى الأسفل ويتوقف عند أول تطابق، وتنتهي بمنع ضمني لكل شيء. | [5.6](05-security-fundamentals.md#topic-5.6) |
| Access Layer | — | الطبقة التي تتصل بها الأجهزة الطرفية مباشرة في التصميم الهرمي، وتُطبَّق عندها ميزات مثل VLAN وPort Security وPoE. | [1.2.b](01-network-fundamentals.md#topic-1.2.b) |
| Access Point | AP | جهاز يحوّل بين الوسط اللاسلكي 802.11 والشبكة السلكية Ethernet، ويبث شبكة لاسلكية واحدة أو أكثر. | [1.1.d](01-network-fundamentals.md#topic-1.1.d) |
| Access port | — | منفذ سويتش ينتمي إلى Data VLAN واحدة ويرسل الإطارات دون وسم، ويمكن أن يحمل معها Voice VLAN. | [2.1.a](02-network-access.md#topic-2.1.a) |
| Accounting | — | الجزء الثالث من AAA: تسجيل ما فعله المستخدم، ومتى بدأ الجلسة وأنهاها، والأوامر التي نفذها. | [5.8](05-security-fundamentals.md#topic-5.8) |
| ACL sequence number | — | رقم كل سطر في الـ ACL المسماة أو المرقمة، يتيح إدراج سطر أو حذفه دون إعادة كتابة القائمة. | [5.6](05-security-fundamentals.md#topic-5.6) |
| Active (HSRP state) | — | الراوتر الذي يمرر فعلياً الحركة الموجهة إلى عنوان البوابة الافتراضية في مجموعة HSRP. | [3.5](03-ip-connectivity.md#topic-3.5) |
| Active mode (LACP) | — | وضع LACP الذي يبادر بإرسال رسائل التفاوض؛ يتكون الربط إذا كان الطرف الآخر active أو passive. | [2.4](02-network-access.md#topic-2.4) |
| Address Resolution Protocol | ARP | بروتوكول يعرف به جهاز IPv4 عنوان MAC المقابل لعنوان IP في الشبكة المحلية نفسها، عبر طلب بث ورد أحادي. | [5.7](05-security-fundamentals.md#topic-5.7) |
| Ad hoc / Independent BSS | IBSS | شبكة لاسلكية بين أجهزة طرفية مباشرة دون نقطة وصول. | [1.11.b](01-network-fundamentals.md#topic-1.11.b) |
| Administrative Distance | AD | رقم من 0 إلى 255 يعبّر عن درجة الثقة بمصدر المسار؛ عند توفر المسار نفسه من مصدرين يُختار الأقل. القيمة 255 تعني عدم استخدام المسار. | [3.1.e](03-ip-connectivity.md#topic-3.1.e) |
| Advanced Encryption Standard | AES | خوارزمية تشفير متماثل قوية تُستخدم في WPA2 وWPA3 وIPsec وSNMPv3. | [1.11.d](01-network-fundamentals.md#topic-1.11.d) |
| Advanced Research Projects Agency | ARPA / DARPA | وكالة مشاريع الأبحاث المتقدمة التابعة لوزارة الدفاع الأمريكية، أُسست في 1958 بعد سبوتنيك وموّلت ARPANET؛ أُعيدت تسميتها DARPA في 1972. | [التمهيد](00-internet-history.md) |
| Advanced settings (WLAN) | — | إعدادات مثل مهلة الجلسة، وتحديد عدد العملاء، وFlexConnect، وتوجيه النطاق. | [2.9](02-network-access.md#topic-2.9) |
| Agentless | — | أداة إدارة لا تحتاج إلى برنامج مثبت على الجهاز المُدار، مثل Ansible الذي يتصل عبر SSH أو API. | [6.6](06-automation-and-programmability.md#topic-6.6) |
| Agent (SNMP) | — | البرنامج الذي يعمل على الجهاز المُدار ويرد على طلبات مدير SNMP ويرسل التنبيهات. | [4.4](04-ip-services.md#topic-4.4) |
| Aging time | — | المدة التي يبقى فيها عنوان MAC المتعلَّم ديناميكياً في الجدول دون أن تصل منه إطارات؛ الافتراضي 300 ثانية. | [1.13.a](01-network-fundamentals.md#topic-1.13.a) |
| All-nodes / All-routers multicast | ff02::1 / ff02::2 | عنوانا IPv6 Multicast لكل الأجهزة ولكل الراوترات على الرابط. | [1.9.c](01-network-fundamentals.md#topic-1.9.c) |
| Allowed VLAN list | — | قائمة الشبكات المسموح بمرورها على الـ Trunk، تضبط بالأمر switchport trunk allowed vlan. | [2.2.a](02-network-access.md#topic-2.2.a) |
| Alternate port | — | دور منفذ في RSTP: مسار بديل جاهز إلى الجسر الجذري، يبقى في حالة Discarding ويحل محل المنفذ الجذري فوراً عند فشله. | [2.5.b](02-network-access.md#topic-2.5.b) |
| Amplitude | — | ارتفاع الموجة الراديوية، ويعبّر عن قوة الإشارة. | [1.11.c](01-network-fundamentals.md#topic-1.11.c) |
| Anomaly detection | — | اكتشاف السلوك المختلف عن الخط الأساسي الطبيعي للشبكة بمساعدة تعلم الآلة. | [6.4](06-automation-and-programmability.md#topic-6.4) |
| Ansible | — | أداة إدارة إعدادات مفتوحة المصدر لا تحتاج إلى وكيل، تكتب مهامها في ملفات YAML تسمى Playbooks وتعمل بنمط الدفع (Push). | [6.6](06-automation-and-programmability.md#topic-6.6) |
| Antenna gain | dBi | مقدار تركيز الهوائي للطاقة في اتجاه معين مقارنة بهوائي نظري متساوي الإشعاع. | [1.11.c](01-network-fundamentals.md#topic-1.11.c) |
| Anycast address | — | عنوان IPv6 يُعطى لعدة واجهات على أجهزة مختلفة، وتصل الحزمة إلى أقربها حسب مقياس التوجيه. | [1.9.b](01-network-fundamentals.md#topic-1.9.b) |
| API key | — | مفتاح ثابت يعرّف العميل عند استدعاء واجهة برمجية، يرسل عادة في ترويسة. | [6.5](06-automation-and-programmability.md#topic-6.5) |
| Application Programming Interface | API | واجهة برمجية محددة يتبادل بها برنامجان البيانات والأوامر بطريقة منظمة. | [6.3.b](06-automation-and-programmability.md#topic-6.3.b) |
| Application-Specific Integrated Circuit | ASIC | شريحة إلكترونية مصممة لمهمة واحدة مثل تمرير الإطارات بسرعة الخط في السويتشات. | [1.1.b](01-network-fundamentals.md#topic-1.1.b) |
| Application Visibility and Control | AVC | قدرة الجدار الناري أو الراوتر على التعرف على التطبيق نفسه (لا المنفذ فقط) والتحكم فيه. | [1.1.c](01-network-fundamentals.md#topic-1.1.c) |
| Area (OSPF) | — | مجموعة من الراوترات والروابط تتشارك قاعدة بيانات حالة الروابط نفسها؛ منهج CCNA يركز على المنطقة الواحدة (Area 0). | [3.4.a](03-ip-connectivity.md#topic-3.4.a) |
| Area Border Router | ABR | راوتر OSPF له واجهات في Area 0 ومنطقة أخرى على الأقل، يحتفظ بقاعدة LSDB لكل منطقة ويولّد LSA من النوع 3 ويمكنه تلخيص المسارات بين المناطق. | [L2.4](L2-legacy-routing.md#legacy-ospf-multiarea) |
| ARP poisoning / ARP spoofing | — | هجوم يرسل فيه المهاجم ردود ARP مزيفة ليربط عنوان IP شرعياً (مثل البوابة) بعنوان MAC الخاص به. | [5.7](05-security-fundamentals.md#topic-5.7) |
| ARPANET | — | أول شبكة واسعة تعمل بتبديل الحزم، موّلتها ARPA وربطت أول أربع عقد في 1969 (UCLA وSRI وUCSB وجامعة يوتا)، وأُوقفت في 1990. | [التمهيد](00-internet-history.md) |
| Array (JSON) | — | قائمة مرتبة من القيم في JSON بين قوسين مربعين [ ] يفصل بينها فاصلة. | [6.7](06-automation-and-programmability.md#topic-6.7) |
| Association | — | الخطوة التي ينضم فيها العميل اللاسلكي رسمياً إلى نقطة وصول بعد المصادقة على مستوى 802.11. | [1.11.b](01-network-fundamentals.md#topic-1.11.b) |
| Assured Forwarding | AF | فئات DSCP بالشكل AFxy حيث x الفئة (1–4) وy احتمال الإسقاط (1–3)؛ القيمة = 8x + 2y. | [4.7](04-ip-services.md#topic-4.7) |
| Asymmetric routing | — | سلوك الذهاب في مسار والعودة في مسار آخر، يسبب مشكلات مع الجدران النارية ذات الحالة. | [3.2.c](03-ip-connectivity.md#topic-3.2.c) |
| Asynchronous Transfer Mode | ATM | تقنية WAN قديمة تنقل البيانات في خلايا ثابتة الطول 53 بايت (5 بايت ترويسة و48 بايت حمولة) عبر دوائر افتراضية. | [L3.5](L3-legacy-wan-management.md#legacy-frame-relay-legacy-wan) |
| Authentication | — | التحقق من هوية المستخدم أو الجهاز: من أنت؟ وهي الجزء الأول من AAA. | [5.8](05-security-fundamentals.md#topic-5.8) |
| Authentication Header | AH | بروتوكول في IPsec يوفر سلامة البيانات والتحقق من المصدر دون تشفير (رقم البروتوكول 51). | [5.5](05-security-fundamentals.md#topic-5.5) |
| Authenticator | — | الجهاز الوسيط في 802.1X (سويتش أو نقطة وصول أو WLC) الذي ينقل بيانات المصادقة بين العميل وخادم RADIUS. | [5.8](05-security-fundamentals.md#topic-5.8) |
| Authorization | — | تحديد ما يُسمح للمستخدم المصادَق عليه بفعله: ما الذي يمكنك عمله؟ وهي الجزء الثاني من AAA. | [5.8](05-security-fundamentals.md#topic-5.8) |
| Auto-summary | — | تلخيص المسارات تلقائياً عند حدود الشبكات الرئيسية (Classful)؛ مفعّل افتراضياً في RIP وكان مفعّلاً في EIGRP قبل IOS 15، ويُعطّل بالأمر no auto-summary. | [L2.1](L2-legacy-routing.md#legacy-ripv2) |
| Automatic Private IP Addressing | APIPA | عنوان 169.254.x.x يعطيه Windows لنفسه عند فشل DHCP، ولا يصل خارج الرابط. | [1.7](01-network-fundamentals.md#topic-1.7) |
| Auto-MDIX | — | ميزة تكتشف نوع الكابل وتعدل أطراف الإرسال والاستقبال تلقائياً. | [1.3.a](01-network-fundamentals.md#topic-1.3.a) |
| Autonegotiation | — | آلية يتفق بها طرفا رابط Ethernet النحاسي على السرعة ونمط الإرسال (Duplex) تلقائياً. | [1.4](01-network-fundamentals.md#topic-1.4) |
| Autonomous AP | — | نقطة وصول مستقلة تُعدّ وتُدار منفردة دون متحكم. | [2.6](02-network-access.md#topic-2.6) |
| Autonomous System / AS number | AS / ASN | مجموعة شبكات تحت إدارة واحدة وسياسة توجيه واحدة، تُعرّف في BGP برقم ASN؛ المدى الخاص بصيغة 16 بت هو 64512–65534. | [L2.6](L2-legacy-routing.md#legacy-ebgp-single-homed) |
| Autonomous System Boundary Router | ASBR | راوتر OSPF يُدخل مسارات خارجية (من إعادة التوزيع أو المسارات الثابتة) إلى OSPF على شكل LSA من النوع 5. | [L2.4](L2-legacy-routing.md#legacy-ospf-multiarea) |

### B

| المصطلح (English) | الاختصار | المعنى بالعربية | انظر القسم |
|---|---|---|---|
| Backbone area | Area 0 | المنطقة المركزية في OSPF التي يجب أن تتصل بها كل المناطق الأخرى. | [3.4.a](03-ip-connectivity.md#topic-3.4.a) |
| BackboneFast | — | ميزة Cisco قديمة لـ STP 802.1D تكتشف فشل رابط غير مباشر عند وصول BPDU أدنى فتختصر انتظار Max age (20 ثانية)؛ وظيفتها مدمجة في RSTP. | [L1.1](L1-legacy-switching.md#legacy-stp-8021d-pvst) |
| Backup Designated Router | BDR | الراوتر الاحتياطي للراوتر المعيّن في شبكة OSPF متعددة الوصول، ويتولى الدور فور فشل DR. | [3.4.c](03-ip-connectivity.md#topic-3.4.c) |
| Backup port | — | دور منفذ في RSTP: منفذ احتياطي لمنفذ معيّن على السويتش نفسه في المقطع المشترك نفسه، نادر في الشبكات الحديثة. | [2.5.b](02-network-access.md#topic-2.5.b) |
| Backup route | — | مسار احتياطي يدخل الجدول عند سقوط المسار الأساسي، مثل المسار الثابت العائم. | [3.3.d](03-ip-connectivity.md#topic-3.3.d) |
| Bandwidth command | — | قيمة منطقية على الواجهة تستخدمها البروتوكولات في الحساب، ولا تغير السرعة الفعلية. | [3.2.c](03-ip-connectivity.md#topic-3.2.c) |
| Banner | MOTD | رسالة تظهر عند الاتصال بالجهاز، وتستخدم للتحذير القانوني. | [5.2](05-security-fundamentals.md#topic-5.2) |
| Basic authentication | — | إرسال اسم المستخدم وكلمة المرور بترميز Base64 في ترويسة Authorization؛ يجب استخدامه فوق HTTPS فقط. | [6.5](06-automation-and-programmability.md#topic-6.5) |
| Basic Service Set | BSS | نقطة وصول واحدة مع العملاء المرتبطين بها؛ تُعرَّف بعنوان BSSID. | [1.11.b](01-network-fundamentals.md#topic-1.11.b) |
| Basic Service Set Identifier | BSSID | عنوان MAC لراديو نقطة الوصول الذي يميز كل BSS، حتى لو اشتركت عدة نقاط في SSID واحد. | [1.11.b](01-network-fundamentals.md#topic-1.11.b) |
| Beacon | — | إطار إدارة تبثه نقطة الوصول دورياً لتعلن عن وجود الشبكة وقدراتها. | [1.11.b](01-network-fundamentals.md#topic-1.11.b) |
| Bearer token | — | رمز وصول يرسله العميل في ترويسة Authorization في كل طلب REST بدلاً من اسم المستخدم وكلمة المرور. | [6.5](06-automation-and-programmability.md#topic-6.5) |
| Best Effort | BE / DF | معاملة الحركة الافتراضية في جودة الخدمة بلا أولوية ولا ضمانات؛ قيمة DSCP 0. | [4.7](04-ip-services.md#topic-4.7) |
| Biometrics | — | التحقق من الهوية بخاصية جسدية مثل البصمة أو الوجه، وهي من بدائل كلمات المرور (شيء أنت عليه). | [5.4](05-security-fundamentals.md#topic-5.4) |
| Black hole route | — | مسار يوجه حركة معينة إلى Null0 لإسقاطها عمداً. | [3.3.c](03-ip-connectivity.md#topic-3.3.c) |
| Blocking state | — | حالة منفذ في STP التقليدي لا يمرر فيها البيانات ولا يتعلم العناوين، ويستقبل BPDU فقط. | [2.5.b](02-network-access.md#topic-2.5.b) |
| Block size (magic number) | — | حجم كتلة الشبكة الفرعية في الخانة المهمة = 256 − قيمة القناع في تلك الخانة. | [1.6](01-network-fundamentals.md#topic-1.6) |
| Bolt Beranek and Newman | BBN | الشركة التي فازت في 1968 بعقد بناء أجهزة IMP لشبكة ARPANET. | [التمهيد](00-internet-history.md) |
| Boolean / Null (JSON) | — | أنواع قيم في JSON: true وfalse وnull، تكتب بأحرف صغيرة ودون علامات تنصيص. | [6.7](06-automation-and-programmability.md#topic-6.7) |
| Border Gateway Protocol | BGP | بروتوكول التوجيه بين الأنظمة المستقلة على الإنترنت، من نوع Path vector، يعمل فوق TCP 179؛ المسافة الإدارية 20 لـ eBGP و200 لـ iBGP. | [L2.6](L2-legacy-routing.md#legacy-ebgp-single-homed) |
| BPDU filter | — | ميزة توقف إرسال واستقبال BPDU على المنفذ؛ خطيرة إن فُعّلت على المنفذ مباشرة لأنها قد تسمح بالحلقات. | [2.5.d](02-network-access.md#topic-2.5.d) |
| BPDU guard | — | ميزة تضع منفذ الوصول في حالة err-disabled فور وصول أي BPDU إليه، لحماية الشبكة من سويتش غير مصرح به. | [2.5.d](02-network-access.md#topic-2.5.d) |
| Bridge (legacy device) | — | جهاز طبقة ثانية قديم يربط مقطعين ويقسم مجال التصادم بالاعتماد على عناوين MAC، وهو سلف السويتش. | [L1.5](L1-legacy-switching.md#legacy-legacy-lan-devices) |
| Bridge ID | BID | معرّف السويتش في STP: أولوية الجسر (مع رقم VLAN في Extended System ID) يليها عنوان MAC؛ الأقل يفوز بدور الجذر. | [2.5.a](02-network-access.md#topic-2.5.a) |
| Bridge priority | — | الجزء القابل للضبط من Bridge ID؛ الافتراضي 32768 ويُضبط بمضاعفات 4096. | [2.5.a](02-network-access.md#topic-2.5.a) |
| Bridge Protocol Data Unit | BPDU | رسالة يتبادلها السويتشات في STP لانتخاب الجسر الجذري وحساب أدوار المنافذ. | [2.5.a](02-network-access.md#topic-2.5.a) |
| Broadcast address | — | آخر عنوان في الشبكة الفرعية IPv4 (كل بتات المضيف 1)، وتُرسل إليه الحزمة لكل الأجهزة في الشبكة. | [1.6](01-network-fundamentals.md#topic-1.6) |
| Broadcast domain | — | مجموعة الأجهزة التي يصلها إطار البث؛ كل VLAN مجال بث مستقل، والراوتر يفصل مجالات البث. | [1.13.c](01-network-fundamentals.md#topic-1.13.c) |
| Broadcast storm | — | تكاثر إطارات البث بلا نهاية بسبب حلقة في الطبقة الثانية، مما يشل الشبكة. | [1.13.c](01-network-fundamentals.md#topic-1.13.c) |
| Brute-force attack | — | محاولة تخمين كلمة المرور بتجربة كل الاحتمالات الممكنة. | [5.1](05-security-fundamentals.md#topic-5.1) |

### C

| المصطلح (English) | الاختصار | المعنى بالعربية | انظر القسم |
|---|---|---|---|
| Cable modem / DSL modem | Modem | جهاز يحوّل الإشارة بين شبكة مزود الخدمة (كابل أو هاتف) وEthernet في المنزل أو المكتب الصغير. | [1.2.e](01-network-fundamentals.md#topic-1.2.e) |
| Campus network | — | شبكة مؤسسة في موقع واحد أو مبانٍ متقاربة، تُصمم عادة بطبقتين أو ثلاث. | [1.2.b](01-network-fundamentals.md#topic-1.2.b) |
| Candidate default | * | علامة النجمة في جدول التوجيه بجانب المسار المرشح ليكون افتراضياً. | [3.1.g](03-ip-connectivity.md#topic-3.1.g) |
| Carrier Sense Multiple Access with Collision Avoidance | CSMA/CA | طريقة الوصول إلى الوسط في الشبكات اللاسلكية: يستمع الجهاز ويتجنب التصادم لأنه لا يستطيع اكتشافه أثناء الإرسال. | [1.11.c](01-network-fundamentals.md#topic-1.11.c) |
| Carrier Sense Multiple Access with Collision Detection | CSMA/CD | طريقة الوصول إلى الوسط في Ethernet نصف المزدوج: الاستماع قبل الإرسال واكتشاف التصادم ثم الانتظار عشوائياً. | [1.3.b](01-network-fundamentals.md#topic-1.3.b) |
| Certificate Authority | CA | الجهة الموثوقة التي تصدر الشهادات الرقمية وتوقعها في البنية التحتية للمفاتيح العامة. | [5.4](05-security-fundamentals.md#topic-5.4) |
| Certificate (digital) | — | ملف إلكتروني موقّع من جهة إصدار موثوقة يربط هوية بمفتاح عام، ويستخدم بديلاً لكلمات المرور أو مكملاً لها. | [5.4](05-security-fundamentals.md#topic-5.4) |
| Challenge Handshake Authentication Protocol | CHAP | مصادقة PPP بمصافحة ثلاثية: يرسل المصادِق تحدياً، ويرد الطرف الآخر بقيمة MD5 محسوبة من المعرّف وكلمة المرور والتحدي، فلا تمر كلمة المرور نفسها على الرابط، ويمكن تكرار التحدي أثناء الجلسة. | [L3.1](L3-legacy-wan-management.md#legacy-serial-hdlc-ppp) |
| Channel bonding | — | دمج قنوات لاسلكية متجاورة لعرض 40 أو 80 أو 160 MHz لرفع السرعة على حساب عدد القنوات المتاحة. | [1.11.a](01-network-fundamentals.md#topic-1.11.a) |
| Channel (Wi-Fi) | — | نطاق ترددي محدد داخل حزمة 2.4 أو 5 أو 6 GHz تعمل عليه نقطة الوصول. | [1.11.a](01-network-fundamentals.md#topic-1.11.a) |
| Chassis ID / Port ID | — | حقول LLDP التي تعرف الجهاز الجار ومنفذه. | [2.3](02-network-access.md#topic-2.3) |
| Cisco Catalyst Center | DNA Center | متحكم Cisco للشبكات المؤسسية (الاسم السابق DNA Center)، يوفر الأتمتة والضمان عبر واجهات برمجية. | [6.2](06-automation-and-programmability.md#topic-6.2) |
| Cisco Discovery Protocol | CDP | بروتوكول خاص بـ Cisco في الطبقة الثانية يعلن به الجهاز عن اسمه وطرازه وعنوانه ومنفذه للجيران المتصلين مباشرة. | [2.3](02-network-access.md#topic-2.3) |
| Cisco Express Forwarding | CEF | آلية التمرير السريع في أجهزة Cisco، تبني جدول FIB وجدول المجاورات من جدول التوجيه. | [3.2.a](03-ip-connectivity.md#topic-3.2.a) |
| Cladding | — | الطبقة الزجاجية المحيطة بقلب الألياف الضوئية، وتعكس الضوء ليبقى داخل القلب. | [1.3.a](01-network-fundamentals.md#topic-1.3.a) |
| Class-Based Weighted Fair Queuing | CBWFQ | آلية طوابير تضمن لكل فئة حركة حداً أدنى من عرض النطاق عند الازدحام. | [4.7](04-ip-services.md#topic-4.7) |
| Classful routing protocol | — | بروتوكول لا يرسل القناع في تحديثاته ويفترض حدود الفئات A وB وC، مثل RIPv1، فلا يدعم VLSM ولا الشبكات غير المتصلة. | [L2.1](L2-legacy-routing.md#legacy-ripv2) |
| Classification | — | تحديد فئة الحزمة (صوت، فيديو، بيانات...) بناءً على حقولها، وهي أول خطوة في جودة الخدمة. | [4.7](04-ip-services.md#topic-4.7) |
| Classless Inter-Domain Routing | CIDR | كتابة القناع بعدد البتات بعد الشرطة المائلة (مثل /24) والتخلي عن الفئات A وB وC. | [1.6](01-network-fundamentals.md#topic-1.6) |
| Class-map / Policy-map / Service-policy | MQC | عناصر إعداد جودة الخدمة في IOS: class-map للتصنيف، وpolicy-map للإجراءات، وservice-policy لتطبيقها على الواجهة. | [4.7](04-ip-services.md#topic-4.7) |
| Class of Service | CoS | حقل أولوية من 3 بتات (PCP) داخل وسم 802.1Q، قيمه من 0 إلى 7. | [4.7](04-ip-services.md#topic-4.7) |
| Class Selector | CS | قيم DSCP المتوافقة مع قيم IP Precedence القديمة: CS0 إلى CS7 بقيم 0 و8 و16 حتى 56. | [4.7](04-ip-services.md#topic-4.7) |
| Client mode | — | تشغيل الجهاز كعميل لخدمة ما، مثل راوتر يأخذ الوقت من خادم NTP أو يأخذ عنوانه من DHCP. | [4.2](04-ip-services.md#topic-4.2) |
| Cloud computing | — | استهلاك الموارد الحاسوبية كخدمة عند الطلب عبر الشبكة، بخصائص مثل المرونة والقياس والوصول الواسع. | [1.2.f](01-network-fundamentals.md#topic-1.2.f) |
| Cloud-managed | — | أجهزة تُدار من لوحة تحكم سحابية بدل الإدارة المحلية لكل جهاز. | [2.8](02-network-access.md#topic-2.8) |
| Collapsed core | — | اسم آخر لتصميم الطبقتين، حيث تُدمج طبقتا التوزيع والنواة في طبقة واحدة. | [1.2.a](01-network-fundamentals.md#topic-1.2.a) |
| Collision | — | تداخل إرسالين على وسط مشترك في الوقت نفسه؛ طبيعي في نصف المزدوج، ومؤشر خطأ في الوصلات كاملة الازدواج. | [1.4](01-network-fundamentals.md#topic-1.4) |
| Collision domain | — | مجموعة الأجهزة التي قد تتصادم إشاراتها؛ كل منفذ سويتش مجال تصادم مستقل. | [1.3.b](01-network-fundamentals.md#topic-1.3.b) |
| Community string | — | كلمة نصية تستخدم كمصادقة بسيطة في SNMPv1 وSNMPv2c، وتُرسل دون تشفير. | [4.4](04-ip-services.md#topic-4.4) |
| Configuration drift | — | ابتعاد إعدادات الأجهزة تدريجياً عن المعيار المعتمد بسبب التعديلات اليدوية. | [6.1](06-automation-and-programmability.md#topic-6.1) |
| Configuration register | — | قيمة من 16 بت تتحكم في إقلاع الراوتر؛ 0x2102 للإقلاع العادي، و0x2142 لتجاهل startup-config عند استعادة كلمة المرور. | [L3.7](L3-legacy-wan-management.md#legacy-boot-password-recovery) |
| Congestion | — | ازدحام يحدث حين تصل حركة إلى واجهة أكثر مما تستطيع إرساله، فتمتلئ الطوابير. | [4.7](04-ip-services.md#topic-4.7) |
| Connected route | C | مسار لشبكة متصلة مباشرة بواجهة فعالة لها عنوان IP، ومسافته الإدارية 0. | [3.1.a](03-ip-connectivity.md#topic-3.1.a) |
| Connectionless | — | نقل دون إنشاء جلسة مسبقة ودون إقرار بالاستلام، مثل UDP. | [1.5](01-network-fundamentals.md#topic-1.5) |
| Connection-oriented | — | نقل يبدأ بإنشاء جلسة (مصافحة) ويضمن الترتيب والإقرار وإعادة الإرسال، مثل TCP. | [1.5](01-network-fundamentals.md#topic-1.5) |
| Console port | — | منفذ إدارة محلي يُتصل به بكابل مباشرة، ويعمل حتى دون إعداد IP. | [2.8](02-network-access.md#topic-2.8) |
| Container | — | حزمة تطبيق معزولة تشترك في نواة نظام التشغيل المضيف، أخف وأسرع تشغيلاً من الآلة الافتراضية. | [1.12](01-network-fundamentals.md#topic-1.12) |
| Control and Provisioning of Wireless Access Points | CAPWAP | بروتوكول نفق بين نقطة الوصول الخفيفة والمتحكم؛ التحكم على UDP 5246 والبيانات على UDP 5247. | [2.6](02-network-access.md#topic-2.6) |
| Controller-based networking | — | نموذج تُدار فيه الشبكة من متحكم مركزي يعرف الحالة الكاملة ويدفع السياسات عبر واجهات برمجية. | [6.2](06-automation-and-programmability.md#topic-6.2) |
| Controller (WLC) | WLC | جهاز أو برنامج يدير نقاط الوصول الخفيفة مركزياً: الإعدادات والترددات والأمان والتجوال. | [1.1.e](01-network-fundamentals.md#topic-1.1.e) |
| Control plane | — | الجزء الذي يتخذ القرارات في الجهاز: بروتوكولات التوجيه وSTP وARP، وبناء الجداول. | [6.3.a](06-automation-and-programmability.md#topic-6.3.a) |
| Core layer | — | الطبقة العليا في التصميم ثلاثي الطبقات، وظيفتها نقل الحركة بين كتل التوزيع بأقصى سرعة وموثوقية. | [1.2.b](01-network-fundamentals.md#topic-1.2.b) |
| Cost (OSPF) | — | مقياس OSPF لكل واجهة ويساوي عرض النطاق المرجعي مقسوماً على عرض نطاق الواجهة؛ المسار الأقل مجموعاً يفوز. | [3.2.c](03-ip-connectivity.md#topic-3.2.c) |
| Count to infinity | — | مشكلة في بروتوكولات Distance vector تتزايد فيها المقاييس ببطء بعد فشل شبكة؛ يحدها RIP باعتبار 16 قفزة «غير قابلة للوصول». | [L2.1](L2-legacy-routing.md#legacy-ripv2) |
| Counter Mode CBC-MAC Protocol | CCMP | آلية التشفير والسلامة في WPA2 المبنية على AES. | [5.9](05-security-fundamentals.md#topic-5.9) |
| Create, Read, Update, Delete | CRUD | العمليات الأربع على البيانات، وتقابلها أفعال REST: POST وGET وPUT/PATCH وDELETE. | [6.5](06-automation-and-programmability.md#topic-6.5) |
| Crosstalk | — | تداخل الإشارة بين أزواج الأسلاك في الكابل النحاسي. | [1.3.a](01-network-fundamentals.md#topic-1.3.a) |
| Cut-through switching | — | تمرير الإطار بمجرد قراءة عنوان الوجهة دون انتظار وصوله كاملاً، بزمن تأخير أقل ودون فحص FCS. | [1.13.b](01-network-fundamentals.md#topic-1.13.b) |
| Cyclic Redundancy Check | CRC | خطأ يظهر حين لا يطابق حقل FCS محتوى الإطار، وغالباً سببه كابل تالف أو تشويش أو عدم تطابق Duplex. | [1.4](01-network-fundamentals.md#topic-1.4) |

### D

| المصطلح (English) | الاختصار | المعنى بالعربية | انظر القسم |
|---|---|---|---|
| Data Link Connection Identifier | DLCI | رقم من 10 بتات له دلالة محلية فقط، يعرّف الدائرة الافتراضية في Frame Relay على الرابط بين الراوتر وسويتش المزود. | [L3.5](L3-legacy-wan-management.md#legacy-frame-relay-legacy-wan) |
| Datagram | — | وحدة البيانات في UDP، أو الحزمة المستقلة عموماً. | [1.5](01-network-fundamentals.md#topic-1.5) |
| Data plane | — | الجزء الذي يمرر الحزم فعلياً حسب الجداول التي بناها مستوى التحكم، ويسمى أيضاً مستوى التمرير. | [6.3.a](06-automation-and-programmability.md#topic-6.3.a) |
| Data serialization | — | تحويل البيانات إلى نص منظم مثل JSON أو XML أو YAML لنقلها بين الأنظمة. | [6.5](06-automation-and-programmability.md#topic-6.5) |
| Data VLAN | — | شبكة VLAN التي تحمل حركة الحاسوب على منفذ الوصول. | [2.1.a](02-network-access.md#topic-2.1.a) |
| Dead interval | — | المدة التي ينتظرها راوتر OSPF دون استقبال Hello قبل أن يعلن سقوط الجار؛ الافتراضي أربعة أضعاف Hello. | [3.4.a](03-ip-connectivity.md#topic-3.4.a) |
| Debugging | — | أوامر debug تعرض الأحداث الداخلية لحظياً، وتستهلك المعالج فيجب الحذر منها في الإنتاج. | [4.5](04-ip-services.md#topic-4.5) |
| Decibel-milliwatt | dBm | وحدة مطلقة للقدرة نسبة إلى 1 ملي واط؛ 0 dBm = 1 mW، وكل زيادة 3 dB تضاعف القدرة و10 dB تضربها في 10. | [1.11.c](01-network-fundamentals.md#topic-1.11.c) |
| Declarative | — | أسلوب تصف فيه الحالة النهائية المطلوبة وتترك للأداة كيفية الوصول إليها، كما في Terraform. | [6.6](06-automation-and-programmability.md#topic-6.6) |
| Default gateway | — | عنوان الراوتر في الشبكة المحلية الذي يرسل إليه المضيف كل حزمة وجهتها خارج شبكته. | [1.10](01-network-fundamentals.md#topic-1.10) |
| Default route | 0.0.0.0/0 · ::/0 | مسار يطابق أي وجهة لا يوجد لها مسار أدق، ويستخدم عادة نحو مزود الإنترنت. | [3.3.a](03-ip-connectivity.md#topic-3.3.a) |
| Default VLAN | VLAN 1 | الشبكة التي تنتمي إليها كل المنافذ افتراضياً في سويتشات Cisco، ولا يمكن حذفها أو تغيير اسمها. | [2.1.b](02-network-access.md#topic-2.1.b) |
| Defense in depth | — | استراتيجية أمنية تضع عدة طبقات حماية متتالية حتى لا يعتمد الأمان على عنصر واحد. | [5.1](05-security-fundamentals.md#topic-5.1) |
| Demarcation point | Demarc | النقطة التي تنتهي عندها مسؤولية مزود الخدمة وتبدأ مسؤولية العميل. | [1.2.d](01-network-fundamentals.md#topic-1.2.d) |
| Denial of Service / Distributed DoS | DoS / DDoS | هجوم يستهدف إيقاف الخدمة بإغراقها بالطلبات، ويكون موزعاً إذا جاء من أجهزة كثيرة. | [5.1](05-security-fundamentals.md#topic-5.1) |
| Designated port | — | المنفذ الذي يمرر الحركة نحو مقطع معين في STP؛ لكل مقطع منفذ معيّن واحد، وكل منافذ الجسر الجذري معيّنة. | [2.5.a](02-network-access.md#topic-2.5.a) |
| Designated Router | DR | الراوتر المنتخب في شبكة OSPF متعددة الوصول ليكون نقطة تبادل قاعدة البيانات مع البقية، بدلاً من علاقات كاملة بين الجميع. | [3.4.c](03-ip-connectivity.md#topic-3.4.c) |
| DHCP DORA | DORA | اختصار رسائل DHCP الأربع: Discover وOffer وRequest وAcknowledgment. | [4.3](04-ip-services.md#topic-4.3) |
| DHCP relay agent | — | واجهة راوتر تحوّل رسائل DHCP المبثوثة إلى رسائل أحادية نحو خادم في شبكة أخرى، وتُعدّ بالأمر ip helper-address. | [4.6](04-ip-services.md#topic-4.6) |
| DHCP snooping | — | ميزة في السويتش تسمح بردود خادم DHCP من المنافذ الموثوقة فقط، وتبني جدول ربط تعتمد عليه DAI. | [5.7](05-security-fundamentals.md#topic-5.7) |
| DHCP snooping binding table | — | جدول يربط MAC وIP وVLAN والمنفذ لكل عميل حصل على عنوان، تستخدمه DAI. | [5.7](05-security-fundamentals.md#topic-5.7) |
| DHCPv6 | — | نسخة DHCP لعناوين IPv6؛ قد تكون Stateful (تعطي العنوان) أو Stateless (تعطي معلومات إضافية مثل DNS فقط). | [1.8](01-network-fundamentals.md#topic-1.8) |
| Differentiated Services Code Point | DSCP | حقل من 6 بتات في ترويسة IP يحدد معاملة الحزمة في جودة الخدمة، قيمه من 0 إلى 63. | [4.7](04-ip-services.md#topic-4.7) |
| Diffie-Hellman | DH | طريقة رياضية يتفق بها طرفان على مفتاح سري مشترك عبر شبكة غير آمنة، وتستخدمها IKE. | [5.5](05-security-fundamentals.md#topic-5.5) |
| Diffusing Update Algorithm | DUAL | خوارزمية EIGRP التي تختار Successor وFeasible successor وتضمن مسارات خالية من الحلقات وتقارباً سريعاً. | [L2.2](L2-legacy-routing.md#legacy-eigrp-ipv4) |
| Directly attached static route | — | مسار ثابت يحدد واجهة الخروج فقط دون عنوان القفزة التالية. | [3.3.b](03-ip-connectivity.md#topic-3.3.b) |
| Discarding state | — | حالة المنفذ في RSTP التي لا يمرر فيها البيانات، وتجمع حالات Disabled وBlocking وListening من STP التقليدي. | [2.5.b](02-network-access.md#topic-2.5.b) |
| Distance vector | — | نوع بروتوكولات توجيه يعرف فيها الراوتر المسافة والاتجاه إلى كل شبكة كما يعلنها جيرانه فقط، دون خريطة كاملة، مثل RIP. | [L2.7](L2-legacy-routing.md#legacy-routing-protocols-compare) |
| Distribution layer | — | الطبقة الوسطى في التصميم الهرمي، تجمع سويتشات الوصول وتطبق السياسات والتوجيه بين VLANs. | [1.2.b](01-network-fundamentals.md#topic-1.2.b) |
| Distribution System port | DS port | منفذ بيانات المتحكم المتصل بالسويتش، يضبط عادة كـ Trunk ويجمع في LAG. | [2.7](02-network-access.md#topic-2.7) |
| DNS record types | A / AAAA / CNAME / MX / PTR | أنواع السجلات: A لعنوان IPv4، وAAAA لعنوان IPv6، وCNAME للاسم البديل، وMX للبريد، وPTR للبحث العكسي. | [4.3](04-ip-services.md#topic-4.3) |
| Domain Name System | DNS | نظام يحوّل الأسماء إلى عناوين IP؛ يستخدم UDP 53 للاستعلامات العادية وTCP 53 للردود الكبيرة ونقل المناطق. | [4.3](04-ip-services.md#topic-4.3) |
| Double tagging | — | هجوم VLAN hopping يضع فيه المهاجم وسمين، فيُزال الأول على Native VLAN ويمرر الثاني إلى الـ VLAN الضحية. | [2.2.c](02-network-access.md#topic-2.2.c) |
| DROTHER | — | راوتر OSPF في شبكة متعددة الوصول ليس DR ولا BDR، وتبقى علاقته بمثيله في حالة 2-Way. | [3.4.c](03-ip-connectivity.md#topic-3.4.c) |
| Dual stack | — | تشغيل IPv4 وIPv6 معاً على الواجهة نفسها والجهاز نفسه. | [1.8](01-network-fundamentals.md#topic-1.8) |
| Duplex mismatch | — | ضبط أحد طرفي الرابط على Full والآخر على Half؛ يسبب تصادمات متأخرة وأخطاء CRC وبطئاً شديداً. | [1.4](01-network-fundamentals.md#topic-1.4) |
| Duplicate Address Detection | DAD | فحص IPv6 يرسل فيه الجهاز رسالة Neighbor Solicitation للتأكد أن العنوان الجديد غير مستخدم قبل اعتماده. | [1.9.a](01-network-fundamentals.md#topic-1.9.a) |
| Dynamic ARP Inspection | DAI | ميزة تتحقق من رسائل ARP على المنافذ غير الموثوقة بمقارنتها بجدول DHCP snooping، وتسقط المزيف منها. | [5.7](05-security-fundamentals.md#topic-5.7) |
| Dynamic Frequency Selection | DFS | آلية إلزامية في بعض قنوات 5 GHz تجبر نقطة الوصول على ترك القناة إذا اكتشفت راداراً. | [1.11.a](01-network-fundamentals.md#topic-1.11.a) |
| Dynamic Host Configuration Protocol | DHCP | بروتوكول يوزع العنوان والقناع والبوابة وخوادم DNS تلقائياً بأربع رسائل: Discover وOffer وRequest وAcknowledgment. | [4.3](04-ip-services.md#topic-4.3) |
| Dynamic interface (WLC) | — | واجهة منطقية في متحكم AireOS تربط شبكة WLAN بشبكة VLAN سلكية. | [2.7](02-network-access.md#topic-2.7) |
| Dynamic Multipoint VPN | DMVPN | حل Cisco يجمع mGRE وNHRP وIPsec لبناء أنفاق ديناميكية بين الفروع (Spoke-to-spoke) دون إعداد كل نفق يدوياً. | [L3.5](L3-legacy-wan-management.md#legacy-frame-relay-legacy-wan) |
| Dynamic NAT | — | ترجمة عناوين داخلية إلى عناوين عامة من مجمّع (Pool) بعلاقة واحد إلى واحد مؤقتة. | [4.1](04-ip-services.md#topic-4.1) |
| Dynamic Trunking Protocol | DTP | بروتوكول Cisco للتفاوض على تحويل المنفذ إلى Trunk؛ يُفضل تعطيله بالأمر switchport nonegotiate. | [2.2.a](02-network-access.md#topic-2.2.a) |

### E

| المصطلح (English) | الاختصار | المعنى بالعربية | انظر القسم |
|---|---|---|---|
| East-West traffic | — | الحركة بين الخوادم داخل مركز البيانات نفسه، وهي سبب انتشار تصميم Spine-leaf. | [1.2.c](01-network-fundamentals.md#topic-1.2.c) |
| Edge port | — | منفذ في RSTP يتصل بجهاز طرفي، فينتقل فوراً إلى Forwarding؛ يقابل PortFast في Cisco. | [2.5.c](02-network-access.md#topic-2.5.c) |
| Effective Isotropic Radiated Power | EIRP | القدرة الفعلية المشعة من الهوائي = قدرة المرسل − فقد الكابل + كسب الهوائي. | [1.11.c](01-network-fundamentals.md#topic-1.11.c) |
| EIGRP for IPv6 | EIGRPv6 | نسخة EIGRP لـ IPv6؛ تُفعّل على الواجهات مباشرة، وتستخدم عناوين Link-local للجيران، وتحتاج Router ID من 32 بت. | [L2.3](L2-legacy-routing.md#legacy-eigrp-ipv6) |
| Electromagnetic Interference | EMI | تشويش كهرومغناطيسي من محركات أو أسلاك كهرباء يؤثر في الكابلات النحاسية، ولا يؤثر في الألياف. | [1.3.a](01-network-fundamentals.md#topic-1.3.a) |
| Embedded Wireless Controller | EWC | متحكم يعمل داخل نقطة وصول من فئة Catalyst 9100 لإدارة عدد محدود من النقاط. | [2.6](02-network-access.md#topic-2.6) |
| Enable secret | — | كلمة مرور الدخول إلى وضع Privileged EXEC، تُخزَّن مجزأة (Hash) ولها أولوية على enable password. | [5.3](05-security-fundamentals.md#topic-5.3) |
| Encapsulated Remote SPAN | ERSPAN | نسخ حركة منفذ إلى محلل بعيد عبر شبكة الطبقة الثالثة داخل نفق GRE. | [L1.4](L1-legacy-switching.md#legacy-span-rspan) |
| Encapsulating Security Payload | ESP | بروتوكول IPsec الذي يوفر التشفير والسلامة والتحقق من المصدر (رقم البروتوكول 50). | [5.5](05-security-fundamentals.md#topic-5.5) |
| Encryption | — | تحويل البيانات إلى صيغة غير مقروءة إلا لمن يملك المفتاح، لحماية السرية. | [1.11.d](01-network-fundamentals.md#topic-1.11.d) |
| Endpoint | — | أي جهاز طرفي يستخدم الشبكة: حاسوب، هاتف، طابعة، كاميرا، أو جهاز إنترنت الأشياء. | [1.1.f](01-network-fundamentals.md#topic-1.1.f) |
| Enhanced Interior Gateway Routing Protocol | EIGRP | بروتوكول توجيه متقدم من نوع Distance vector طورته Cisco (ونُشر في RFC 7868 بصفة إعلامية)، يستخدم DUAL ومقياساً مركباً من أدنى عرض نطاق والتأخير التراكمي؛ الـ AD للمسارات الداخلية 90 وللخارجية 170، رقم البروتوكول 88، والعنوان المتعدد 224.0.0.10 أو ff02::a. | [L2.2](L2-legacy-routing.md#legacy-eigrp-ipv4) |
| Ephemeral port | — | منفذ مؤقت يختاره العميل مصدراً للجلسة من المدى العالي. | [1.5](01-network-fundamentals.md#topic-1.5) |
| Equal-Cost Multi-Path | ECMP | تثبيت عدة مسارات بالتكلفة نفسها في جدول التوجيه وتوزيع الحركة عليها. | [3.2.c](03-ip-connectivity.md#topic-3.2.c) |
| Err-disabled | — | حالة يغلق فيها السويتش المنفذ تلقائياً بسبب مخالفة، مثل BPDU guard أو Port security؛ يعاد تشغيله يدوياً أو بالاستعادة التلقائية. | [2.5.d](02-network-access.md#topic-2.5.d) |
| EtherChannel | — | تجميع عدة روابط فيزيائية في رابط منطقي واحد يزيد عرض النطاق ويوفر التكرار دون أن يعطل STP أياً منها. | [2.4](02-network-access.md#topic-2.4) |
| EtherType | — | حقل في إطار Ethernet يحدد بروتوكول الحمولة، مثل 0x0800 لـ IPv4 و0x86DD لـ IPv6 و0x8100 لوسم 802.1Q. | [2.2.b](02-network-access.md#topic-2.2.b) |
| Exec timeout | — | مدة الخمول التي تُغلق بعدها جلسة الكونسول أو VTY تلقائياً؛ الافتراضي 10 دقائق. | [5.3](05-security-fundamentals.md#topic-5.3) |
| Exit interface | — | الواجهة التي يخرج منها الراوتر بالحزمة نحو الوجهة. | [3.1.d](03-ip-connectivity.md#topic-3.1.d) |
| Expedited Forwarding | EF | فئة DSCP بقيمة 46 مخصصة للصوت: زمن تأخير وتذبذب وفقد منخفض. | [4.7](04-ip-services.md#topic-4.7) |
| Exploit | — | طريقة أو أداة تستغل ثغرة محددة لتنفيذ الهجوم فعلياً. | [5.1](05-security-fundamentals.md#topic-5.1) |
| Extended ACL | — | قائمة تحكم تطابق المصدر والوجهة والبروتوكول والمنافذ؛ أرقامها 100–199 و2000–2699، وتوضع قرب المصدر. | [5.6](05-security-fundamentals.md#topic-5.6) |
| Extended Service Set | ESS | عدة نقاط وصول تبث SSID نفسه ومتصلة بشبكة توزيع واحدة، مما يسمح بالتجوال. | [1.11.b](01-network-fundamentals.md#topic-1.11.b) |
| Extended System ID | — | جزء من 12 بتاً في Bridge ID يحمل رقم VLAN، ولذلك تُضبط الأولوية بمضاعفات 4096. | [2.5.a](02-network-access.md#topic-2.5.a) |
| Extensible Markup Language | XML | صيغة بيانات تعتمد الوسوم المفتوحة والمغلقة، يستخدمها NETCONF. | [6.5](06-automation-and-programmability.md#topic-6.5) |
| External route (OSPF E1/E2) | O E1 / O E2 | مسار خارجي أدخله ASBR إلى OSPF؛ والنوع E2 (الافتراضي) يبقي المقياس الخارجي ثابتاً، وE1 يضيف إليه التكلفة الداخلية حتى ASBR. | [L2.4](L2-legacy-routing.md#legacy-ospf-multiarea) |

### F

| المصطلح (English) | الاختصار | المعنى بالعربية | انظر القسم |
|---|---|---|---|
| Fabric | — | شبكة Overlay يديرها متحكم، كما في SD-Access. | [6.3.a](06-automation-and-programmability.md#topic-6.3.a) |
| Facility (syslog) | — | حقل في رسالة syslog يصنف مصدرها (مثل local0 إلى local7) لتسهيل فرزها على الخادم. | [4.5](04-ip-services.md#topic-4.5) |
| Feasible distance | FD | في EIGRP: أفضل مقياس كلي من الراوتر نفسه إلى الوجهة. | [L2.2](L2-legacy-routing.md#legacy-eigrp-ipv4) |
| Feasible successor | FS | مسار احتياطي خالٍ من الحلقات في EIGRP جاهز للاستخدام فوراً، شرطه أن تكون المسافة التي يعلنها الجار (RD) أقل من الـ FD الحالية (Feasibility condition). | [L2.2](L2-legacy-routing.md#legacy-eigrp-ipv4) |
| Fiber Distributed Data Interface | FDDI | تقنية شبكات قديمة بسرعة 100 Mbps على حلقتين من الألياف باتجاهين متعاكسين، تعتمد تمرير الرمز (Token). | [L1.5](L1-legacy-switching.md#legacy-legacy-lan-devices) |
| Fiber optic | — | وسط نقل يحمل البيانات ضوئياً عبر زجاج، محصن ضد EMI ويصل لمسافات طويلة. | [1.3.a](01-network-fundamentals.md#topic-1.3.a) |
| File Transfer Protocol | FTP | بروتوكول نقل ملفات فوق TCP، يستخدم المنفذ 21 للتحكم و20 للبيانات في الوضع النشط، ويحتاج اسم مستخدم وكلمة مرور. | [4.9](04-ip-services.md#topic-4.9) |
| First Hop Redundancy Protocol | FHRP | عائلة بروتوكولات (HSRP وVRRP وGLBP) تجعل عدة راوترات تتشارك عنوان بوابة افتراضية واحداً لتجنب نقطة فشل وحيدة. | [3.5](03-ip-connectivity.md#topic-3.5) |
| Flag Day (1983) | — | 1 يناير 1983، اليوم الذي انتقلت فيه ARPANET كلها من بروتوكول NCP إلى TCP/IP. | [التمهيد](00-internet-history.md) |
| FlexConnect | — | وضع نقطة وصول في الفروع يسمح بتحويل حركة العملاء محلياً، والاستمرار في العمل إذا انقطع الاتصال بالمتحكم. | [2.6](02-network-access.md#topic-2.6) |
| Floating static route | — | مسار ثابت بمسافة إدارية أعلى من المسار الأساسي، يبقى خارج جدول التوجيه ولا يظهر إلا عند فشل الأساسي. | [3.3.d](03-ip-connectivity.md#topic-3.3.d) |
| Flooding | — | إرسال السويتش الإطار من كل المنافذ في VLAN نفسها عدا منفذ الاستقبال؛ يحدث مع البث والوجهة المجهولة والمتعدد. | [1.13.c](01-network-fundamentals.md#topic-1.13.c) |
| Flow control | — | تنظيم TCP لسرعة الإرسال بحيث لا يُغرق المرسلُ المستقبلَ، بواسطة حجم النافذة. | [1.5](01-network-fundamentals.md#topic-1.5) |
| Forward delay | — | المدة التي يقضيها المنفذ في كل من حالتي Listening وLearning في STP التقليدي؛ الافتراضي 15 ثانية. | [2.5.b](02-network-access.md#topic-2.5.b) |
| Forwarding Information Base | FIB | نسخة محسّنة من جدول التوجيه يستخدمها CEF لاتخاذ قرار التمرير بسرعة. | [6.3.a](06-automation-and-programmability.md#topic-6.3.a) |
| Forwarding state | — | حالة المنفذ في STP التي يمرر فيها البيانات ويتعلم العناوين. | [2.5.b](02-network-access.md#topic-2.5.b) |
| Four-way handshake | — | تبادل أربع رسائل بين العميل ونقطة الوصول لاشتقاق مفاتيح PTK وGTK بعد المصادقة. | [1.11.d](01-network-fundamentals.md#topic-1.11.d) |
| Fragment-free | — | طريقة تبديل تنتظر أول 64 بايت من الإطار قبل التمرير لتجنب أجزاء التصادم. | [1.13.b](01-network-fundamentals.md#topic-1.13.b) |
| Frame | — | وحدة البيانات في الطبقة الثانية، تحمل الـ Source MAC والـ Destination MAC وحقل FCS. | [1.13.b](01-network-fundamentals.md#topic-1.13.b) |
| Frame Check Sequence | FCS | حقل في نهاية إطار Ethernet يحمل قيمة تحقق لاكتشاف الأخطاء. | [1.4](01-network-fundamentals.md#topic-1.4) |
| Frame Relay | FR | تقنية WAN قديمة لتبديل الإطارات عبر دوائر افتراضية دائمة (PVC) تُعرّف بأرقام DLCI؛ حلت محلها MPLS وشبكات الإنترنت. | [L3.5](L3-legacy-wan-management.md#legacy-frame-relay-legacy-wan) |
| Free Space Path Loss | FSPL | ضعف الإشارة الراديوية بسبب انتشارها في الفضاء؛ يزداد مع المسافة ومع ارتفاع التردد. | [1.11.c](01-network-fundamentals.md#topic-1.11.c) |
| Frequency | Hz | عدد دورات الموجة في الثانية، ويقاس بالهرتز؛ الشبكات اللاسلكية تعمل في 2.4 و5 و6 GHz. | [1.11.c](01-network-fundamentals.md#topic-1.11.c) |
| Full duplex | — | إرسال واستقبال في الوقت نفسه دون تصادمات. | [1.4](01-network-fundamentals.md#topic-1.4) |
| Full mesh | — | ربط كل موقع بكل المواقع الأخرى مباشرة؛ أعلى تكراراً وأعلى تكلفة. | [1.2.d](01-network-fundamentals.md#topic-1.2.d) |
| Fully specified static route | — | مسار ثابت يحدد واجهة الخروج وعنوان القفزة التالية معاً. | [3.3.b](03-ip-connectivity.md#topic-3.3.b) |

### G

| المصطلح (English) | الاختصار | المعنى بالعربية | انظر القسم |
|---|---|---|---|
| Galois/Counter Mode Protocol | GCMP | آلية تشفير أقوى مبنية على AES، تستخدم GCMP-256 في وضع WPA3-Enterprise 192-bit. | [1.11.d](01-network-fundamentals.md#topic-1.11.d) |
| Gateway Load Balancing Protocol | GLBP | بروتوكول FHRP من Cisco يوزع الحركة على عدة راوترات بعنوان IP افتراضي واحد وعدة عناوين MAC افتراضية. | [3.5](03-ip-connectivity.md#topic-3.5) |
| Gateway of last resort | — | البوابة التي يستخدمها الراوتر لأي وجهة غير موجودة في جدوله، وتظهر عند وجود مسار افتراضي. | [3.1.g](03-ip-connectivity.md#topic-3.1.g) |
| Generative AI | GenAI | نماذج ذكاء اصطناعي تُنتج محتوى جديداً كالنصوص والإعدادات، وتحتاج مراجعة بشرية لاحتمال الهلوسة. | [6.4](06-automation-and-programmability.md#topic-6.4) |
| Generic Routing Encapsulation | GRE | بروتوكول أنفاق (رقم البروتوكول 47) يغلّف الحزمة داخل حزمة IP جديدة، ويحمل Multicast وبروتوكولات التوجيه لكنه لا يشفّر، لذلك يُدمج مع IPsec عند الحاجة إلى الحماية. | [L3.4](L3-legacy-wan-management.md#legacy-gre-tunnels) |
| Giant | — | إطار أكبر من الحد الأقصى المسموح (1518 بايت لإطار Ethernet العادي دون وسم). | [1.4](01-network-fundamentals.md#topic-1.4) |
| Global routing prefix / Subnet ID | — | تقسيم عنوان IPv6 العام: بادئة التوجيه من المزود (عادة /48)، ثم معرّف الشبكة الفرعية (16 بتاً)، ثم معرّف الواجهة. | [1.9.a](01-network-fundamentals.md#topic-1.9.a) |
| Global Unicast Address | GUA | عنوان IPv6 عام قابل للتوجيه على الإنترنت، يقع حالياً ضمن 2000::/3. | [1.9.a](01-network-fundamentals.md#topic-1.9.a) |
| Gratuitous ARP | — | رسالة ARP يرسلها الجهاز عن عنوانه دون طلب، لتحديث جداول الآخرين، كما يحدث عند تغيّر الراوتر النشط في FHRP. | [3.5](03-ip-connectivity.md#topic-3.5) |
| Group Temporal Key | GTK | المفتاح المشترك لتشفير حركة البث والمتعدد في الشبكة اللاسلكية. | [1.11.d](01-network-fundamentals.md#topic-1.11.d) |

### H

| المصطلح (English) | الاختصار | المعنى بالعربية | انظر القسم |
|---|---|---|---|
| Half duplex | — | إرسال أو استقبال في وقت واحد فقط، مع احتمال التصادم واستخدام CSMA/CD. | [1.4](01-network-fundamentals.md#topic-1.4) |
| Hallucination | — | إنتاج نموذج الذكاء الاصطناعي التوليدي معلومات أو أوامر تبدو صحيحة لكنها خاطئة. | [6.4](06-automation-and-programmability.md#topic-6.4) |
| Hash | — | قيمة ثابتة الطول تنتج من دالة باتجاه واحد؛ تستخدم لتخزين كلمات المرور وللتحقق من السلامة. | [5.3](05-security-fundamentals.md#topic-5.3) |
| Hello / Hold timers (HSRP) | — | مؤقتات HSRP الافتراضية: Hello كل 3 ثوانٍ وHold بعد 10 ثوانٍ. | [3.5](03-ip-connectivity.md#topic-3.5) |
| Hello interval (OSPF) | — | الفترة بين رسائل Hello في OSPF؛ 10 ثوانٍ على Broadcast وPoint-to-point، ويجب أن تتطابق بين الجيران. | [3.4.a](03-ip-connectivity.md#topic-3.4.a) |
| Hello time (STP) | — | الفترة بين رسائل BPDU التي يرسلها الجسر الجذري؛ الافتراضي ثانيتان. | [2.5.b](02-network-access.md#topic-2.5.b) |
| High-Level Data Link Control | HDLC | بروتوكول طبقة ثانية للروابط التسلسلية؛ نسخة Cisco تضيف حقلاً لنوع البروتوكول، وهي التغليف الافتراضي على الواجهات التسلسلية في Cisco. | [L3.1](L3-legacy-wan-management.md#legacy-serial-hdlc-ppp) |
| Holdtime (CDP/LLDP) | — | المدة التي يحتفظ فيها الجهاز بمعلومات الجار دون تحديث؛ الافتراضي 180 ثانية في CDP و120 في LLDP. | [2.3](02-network-access.md#topic-2.3) |
| Hop count | — | مقياس RIP: عدد الراوترات حتى الوجهة، حده الأقصى 15. | [3.1.f](03-ip-connectivity.md#topic-3.1.f) |
| Host route | /32 · /128 | مسار إلى عنوان مضيف واحد بقناع /32 في IPv4 أو /128 في IPv6. | [3.3.c](03-ip-connectivity.md#topic-3.3.c) |
| Hot Standby Router Protocol | HSRP | بروتوكول FHRP من Cisco: راوتر Active يمرر الحركة وآخر Standby ينتظر، ويتشاركان IP وMAC افتراضيين. | [3.5](03-ip-connectivity.md#topic-3.5) |
| HTTPS | — | HTTP مشفر بـ TLS على المنفذ 443، ويستخدم للإدارة عبر الواجهة الرسومية بأمان. | [2.8](02-network-access.md#topic-2.8) |
| HTTP status codes | — | أرقام في رد الخادم: 2xx نجاح (200 OK، 201 Created)، 4xx خطأ من العميل (401، 403، 404)، 5xx خطأ في الخادم. | [6.5](06-automation-and-programmability.md#topic-6.5) |
| HTTP verbs (methods) | — | أفعال HTTP في REST: GET للقراءة، POST للإنشاء، PUT للاستبدال، PATCH للتعديل الجزئي، DELETE للحذف. | [6.5](06-automation-and-programmability.md#topic-6.5) |
| Hub | — | جهاز طبقة أولى قديم يكرر الإشارة على كل منافذه، فتكون كل الأجهزة المتصلة به مجال تصادم واحداً بنمط نصف مزدوج. | [L1.5](L1-legacy-switching.md#legacy-legacy-lan-devices) |
| Hub-and-spoke | — | تصميم WAN تتصل فيه الفروع بموقع مركزي فقط. | [1.2.d](01-network-fundamentals.md#topic-1.2.d) |
| Hybrid cloud | — | الجمع بين بنية محلية وسحابة عامة مع ربط بينهما. | [1.2.f](01-network-fundamentals.md#topic-1.2.f) |
| Hypervisor | — | برنامج يشغّل عدة آلات افتراضية على عتاد واحد؛ النوع الأول يعمل على العتاد مباشرة والثاني فوق نظام تشغيل. | [1.12](01-network-fundamentals.md#topic-1.12) |

### I

| المصطلح (English) | الاختصار | المعنى بالعربية | انظر القسم |
|---|---|---|---|
| Idempotency | — | خاصية تعني أن تنفيذ المهمة مرات متعددة يعطي النتيجة نفسها دون تغييرات إضافية. | [6.6](06-automation-and-programmability.md#topic-6.6) |
| Implicit deny | — | القاعدة غير المكتوبة في نهاية كل ACL التي تمنع كل ما لم يُسمح به صراحة. | [5.6](05-security-fundamentals.md#topic-5.6) |
| Infrastructure as Code | IaC | إدارة البنية التحتية بملفات نصية قابلة للمراجعة والتحكم في الإصدارات بدلاً من الإعداد اليدوي. | [6.1](06-automation-and-programmability.md#topic-6.1) |
| Input errors / Output errors | — | عدادات في show interfaces تجمع أخطاء الاستقبال والإرسال، وارتفاعها يدل على مشكلة فيزيائية. | [1.4](01-network-fundamentals.md#topic-1.4) |
| Inside global address | — | في NAT: العنوان العام الذي يظهر به المضيف الداخلي للعالم الخارجي. | [4.1](04-ip-services.md#topic-4.1) |
| Inside local address | — | في NAT: العنوان الخاص الحقيقي للمضيف الداخلي. | [4.1](04-ip-services.md#topic-4.1) |
| Inside source NAT | — | ترجمة عنوان المصدر للحزم الخارجة من الواجهة الداخلية إلى الخارجية. | [4.1](04-ip-services.md#topic-4.1) |
| Integrated Services Digital Network | ISDN | خدمة هاتفية رقمية قديمة: BRI بقناتي B بسرعة 64 kbps وقناة D بسرعة 16 kbps، وPRI بـ 23B+D على T1 أو 30B+D على E1. | [L3.5](L3-legacy-wan-management.md#legacy-frame-relay-legacy-wan) |
| Intent-based networking | IBN | إدارة الشبكة بالتعبير عن النية أو الهدف المطلوب وترك المتحكم يترجمه إلى إعدادات ويتحقق منه. | [6.2](06-automation-and-programmability.md#topic-6.2) |
| Interface ID | — | آخر 64 بتاً في عنوان IPv6 العادي، تعرّف الواجهة داخل الشبكة الفرعية. | [1.8](01-network-fundamentals.md#topic-1.8) |
| Interface Message Processor | IMP | الحاسوب الصغير الذي بنته BBN لكل موقع في ARPANET لينقل الحزم بين المواقع، ويُعد جد الراوتر. | [التمهيد](00-internet-history.md) |
| Interface range | — | أمر يتيح إعداد عدة منافذ دفعة واحدة. | [2.1.b](02-network-access.md#topic-2.1.b) |
| Interior / Exterior Gateway Protocol | IGP / EGP | IGP يوجّه داخل نظام مستقل واحد (OSPF وEIGRP وRIP وIS-IS)، وEGP يوجّه بين الأنظمة المستقلة (BGP اليوم). | [L2.7](L2-legacy-routing.md#legacy-routing-protocols-compare) |
| Internet Engineering Task Force | IETF | الهيئة المفتوحة التي تضع بروتوكولات الإنترنت (IP وTCP وOSPF وغيرها) وتنشرها في وثائق RFC. | [التمهيد](00-internet-history.md) |
| Internet Key Exchange | IKE | بروتوكول يفاوض على معاملات الأمان ويتبادل المفاتيح لإنشاء أنفاق IPsec، يعمل على UDP 500. | [5.5](05-security-fundamentals.md#topic-5.5) |
| Internet Protocol Security | IPsec | إطار معايير لحماية حركة IP بالتشفير والسلامة والتحقق من المصدر، ويستخدم في VPN. | [5.5](05-security-fundamentals.md#topic-5.5) |
| Internet VPN / Broadband | — | ربط المواقع عبر الإنترنت مع نفق مشفر، بديلاً أرخص للخطوط المستأجرة. | [1.2.d](01-network-fundamentals.md#topic-1.2.d) |
| Inter-VLAN routing | — | توجيه الحركة بين شبكات VLAN المختلفة عبر راوتر أو سويتش متعدد الطبقات. | [2.1.c](02-network-access.md#topic-2.1.c) |
| Intrusion Detection System | IDS | نظام يراقب نسخة من الحركة وينبّه عند اكتشاف هجوم دون أن يمنعه. | [1.1.c](01-network-fundamentals.md#topic-1.1.c) |
| Intrusion Prevention System | IPS | نظام يقع في مسار الحركة (Inline) ويمنع الحزم الضارة فوراً بناءً على التواقيع والسلوك. | [1.1.c](01-network-fundamentals.md#topic-1.1.c) |
| Inventory (Ansible) | — | ملف يحدد الأجهزة التي تديرها Ansible ومجموعاتها ومتغيراتها. | [6.6](06-automation-and-programmability.md#topic-6.6) |
| IP SLA | — | ميزة Cisco ترسل حركة اختبار دورية (مثل ICMP echo) لقياس الوصول والأداء، وتُربط بكائن track لسحب مسار ثابت عند فشل الاختبار. | [L3.6](L3-legacy-wan-management.md#legacy-ip-sla) |
| ipconfig | — | أداة Windows لعرض إعدادات IP؛ مع /all تعرض MAC وDHCP وDNS. | [1.10](01-network-fundamentals.md#topic-1.10) |
| IP helper address | — | الأمر الذي يجعل واجهة الراوتر وكيل ترحيل DHCP نحو عنوان خادم محدد. | [4.6](04-ip-services.md#topic-4.6) |
| IPv4 | — | الإصدار الرابع من بروتوكول الإنترنت، بعناوين طولها 32 بتاً تكتب بأربع خانات عشرية. | [1.6](01-network-fundamentals.md#topic-1.6) |
| IPv6 | — | الإصدار السادس من بروتوكول الإنترنت، بعناوين طولها 128 بتاً تكتب بثماني مجموعات ست عشرية. | [1.8](01-network-fundamentals.md#topic-1.8) |
| IPv6 multicast scope | — | حقل في عنوان IPv6 Multicast يحدد نطاق الانتشار: 1 الواجهة، 2 الرابط، 5 الموقع، 8 المنظمة، E عالمي. | [1.9.c](01-network-fundamentals.md#topic-1.9.c) |

### J

| المصطلح (English) | الاختصار | المعنى بالعربية | انظر القسم |
|---|---|---|---|
| JavaScript Object Notation | JSON | صيغة نصية لترميز البيانات تتكون من كائنات { } ومصفوفات [ ] وأزواج مفتاح وقيمة. | [6.7](06-automation-and-programmability.md#topic-6.7) |
| Jitter | — | التفاوت في زمن وصول الحزم المتتالية، ويؤثر بشدة في الصوت والفيديو. | [4.7](04-ip-services.md#topic-4.7) |

### K

| المصطلح (English) | الاختصار | المعنى بالعربية | انظر القسم |
|---|---|---|---|
| Kernel | — | نواة نظام التشغيل التي تتشاركها الحاويات على المضيف الواحد. | [1.12](01-network-fundamentals.md#topic-1.12) |
| Key-value pair | — | وحدة البيانات الأساسية في JSON وYAML: مفتاح نصي بين علامتي تنصيص، ثم نقطتان، ثم القيمة. | [6.7](06-automation-and-programmability.md#topic-6.7) |

### L

| المصطلح (English) | الاختصار | المعنى بالعربية | انظر القسم |
|---|---|---|---|
| Large Language Model | LLM | نموذج ذكاء اصطناعي توليدي مدرَّب على نصوص ضخمة، يُستخدم لتلخيص السجلات واقتراح الإعدادات. | [6.4](06-automation-and-programmability.md#topic-6.4) |
| Late collision | — | تصادم بعد أول 64 بايت من الإطار؛ علامة شبه مؤكدة على عدم تطابق Duplex أو كابل طويل. | [1.4](01-network-fundamentals.md#topic-1.4) |
| Latency (delay) | — | الزمن الذي تستغرقه الحزمة من المصدر إلى الوجهة. | [4.7](04-ip-services.md#topic-4.7) |
| Layer 2 switch | — | سويتش يمرر الإطارات بناءً على عناوين MAC فقط داخل VLAN. | [1.1.b](01-network-fundamentals.md#topic-1.1.b) |
| Layer 3 switch (multilayer switch) | MLS | سويتش يستطيع التوجيه بين الشبكات بعتاد ASIC عبر واجهات SVI أو منافذ موجهة. | [1.1.b](01-network-fundamentals.md#topic-1.1.b) |
| Leaf | — | سويتش الورقة الذي تتصل به الخوادم في معمارية Spine-leaf. | [1.2.c](01-network-fundamentals.md#topic-1.2.c) |
| Learning state | — | حالة منفذ STP يتعلم فيها عناوين MAC دون أن يمرر البيانات بعد. | [2.5.b](02-network-access.md#topic-2.5.b) |
| Lease (DHCP) | — | مدة صلاحية العنوان الممنوح من DHCP، يجدده العميل قبل انتهائها. | [4.3](04-ip-services.md#topic-4.3) |
| Leased line | — | رابط WAN خاص مستأجر بين موقعين بسرعة ثابتة. | [1.2.d](01-network-fundamentals.md#topic-1.2.d) |
| Lightweight AP | LAP | نقطة وصول تعتمد على المتحكم في إعداداتها وإدارتها، وتتصل به عبر نفق CAPWAP. | [2.6](02-network-access.md#topic-2.6) |
| Link Aggregation Control Protocol | LACP | بروتوكول IEEE 802.3ad (نُقل لاحقاً إلى 802.1AX) للتفاوض على تكوين EtherChannel، بوضعي active وpassive. | [2.4](02-network-access.md#topic-2.4) |
| Link Aggregation Group | LAG | مجموعة روابط مجمعة منطقياً؛ تستخدم مثلاً بين متحكم WLC والسويتش. | [2.7](02-network-access.md#topic-2.7) |
| Link Control Protocol | LCP | جزء PPP الذي يؤسس الرابط ويختبره ويفاوض خياراته مثل المصادقة وMRU وMultilink. | [L3.1](L3-legacy-wan-management.md#legacy-serial-hdlc-ppp) |
| Link Layer Discovery Protocol | LLDP | بروتوكول اكتشاف مفتوح (IEEE 802.1AB) يشبه CDP ويعمل بين أجهزة مختلفة المصنعين. | [2.3](02-network-access.md#topic-2.3) |
| Link-local address | LLA | عنوان IPv6 يبدأ بـ fe80::/10 ويعمل على الرابط المحلي فقط، ويُنشأ تلقائياً على كل واجهة IPv6. | [1.9.a](01-network-fundamentals.md#topic-1.9.a) |
| Link-state | — | نوع بروتوكولات التوجيه التي يعرف فيها كل راوتر خريطة الشبكة كاملة ويحسب المسارات بخوارزمية SPF، مثل OSPF. | [3.4.a](03-ip-connectivity.md#topic-3.4.a) |
| Link-State Advertisement | LSA | إعلان حالة الرابط في OSPF، يحمل معلومات الروابط والشبكات وينتشر داخل المنطقة. | [3.4.a](03-ip-connectivity.md#topic-3.4.a) |
| Link-State Database | LSDB | قاعدة بيانات حالة الروابط في OSPF، ويجب أن تكون متطابقة لدى كل راوترات المنطقة. | [3.4.a](03-ip-connectivity.md#topic-3.4.a) |
| Listening state | — | حالة مؤقتة في STP التقليدي يشارك فيها المنفذ في الانتخاب دون تعلم أو تمرير. | [2.5.b](02-network-access.md#topic-2.5.b) |
| Load balancing (EtherChannel) | — | توزيع الإطارات على روابط القناة حسب دالة تجزئة على العناوين، لا حسب الحزمة. | [2.4](02-network-access.md#topic-2.4) |
| Local mode (AP) | — | الوضع الافتراضي لنقطة الوصول الخفيفة: تخدم العملاء وترسل حركتهم في نفق CAPWAP إلى المتحكم. | [2.6](02-network-access.md#topic-2.6) |
| Local route | L | مسار /32 (أو /128) لعنوان الواجهة نفسها يظهر في جدول التوجيه بالرمز L. | [3.1.a](03-ip-connectivity.md#topic-3.1.a) |
| Logging buffer | — | ذاكرة داخلية في الجهاز تحفظ رسائل السجل، تعرض بالأمر show logging. | [4.5](04-ip-services.md#topic-4.5) |
| Longest prefix match | — | قاعدة التمرير الأولى: عند تطابق عدة مسارات مع الوجهة يُختار صاحب أطول بادئة (القناع الأدق). | [3.2.a](03-ip-connectivity.md#topic-3.2.a) |
| Loopback interface | — | واجهة منطقية تبقى up دائماً ما دام الجهاز يعمل، وتستخدم لمعرّف الراوتر والإدارة. | [3.4.d](03-ip-connectivity.md#topic-3.4.d) |
| Loop guard | — | ميزة تمنع المنفذ غير المعيّن من الانتقال إلى Forwarding إذا توقفت عنه رسائل BPDU فجأة. | [2.5.d](02-network-access.md#topic-2.5.d) |
| Low Latency Queuing | LLQ | إضافة طابور أولوية صارمة إلى CBWFQ للصوت، مع حد أعلى يمنع تجويع بقية الحركة. | [4.7](04-ip-services.md#topic-4.7) |
| LSA types (OSPFv2) | — | أنواع إعلانات OSPFv2 الشائعة: 1 Router، و2 Network (يولّده DR)، و3 Summary (يولّده ABR)، و4 ASBR Summary، و5 External (يولّده ASBR)، و7 NSSA External. | [L2.4](L2-legacy-routing.md#legacy-ospf-multiarea) |

### M

| المصطلح (English) | الاختصار | المعنى بالعربية | انظر القسم |
|---|---|---|---|
| MAC address | — | عنوان فيزيائي طوله 48 بتاً، أول 24 بتاً منه معرّف الشركة المصنعة (OUI). | [1.13.a](01-network-fundamentals.md#topic-1.13.a) |
| MAC address table | CAM | جدول السويتش الذي يربط كل عنوان MAC بمنفذ وVLAN، ويُبنى من عناوين المصدر. | [1.13.d](01-network-fundamentals.md#topic-1.13.d) |
| MAC aging | — | حذف السويتش لعنوان MAC الذي لم يرسل إطارات خلال مدة التقادم. | [1.13.a](01-network-fundamentals.md#topic-1.13.a) |
| MAC flooding | — | هجوم يغرق جدول MAC بعناوين مزيفة حتى يمتلئ فيبدأ السويتش بغمر الحركة كأنه Hub؛ تحد منه Port security. | [1.13.c](01-network-fundamentals.md#topic-1.13.c) |
| Machine Learning | ML | فرع من الذكاء الاصطناعي يتعلم الأنماط من البيانات، مثل اكتشاف السلوك الشاذ في الشبكة. | [6.4](06-automation-and-programmability.md#topic-6.4) |
| Malware | — | برمجيات ضارة كالفيروسات وأحصنة طروادة وبرمجيات الفدية. | [5.1](05-security-fundamentals.md#topic-5.1) |
| Management Information Base | MIB | قاعدة منظمة شجرياً تصف المتغيرات التي يمكن قراءتها أو ضبطها عبر SNMP، وكل متغير له معرّف OID. | [4.4](04-ip-services.md#topic-4.4) |
| Management interface (WLC) | — | الواجهة التي تدار عبرها WLC وتنتهي عليها أنفاق CAPWAP. | [2.7](02-network-access.md#topic-2.7) |
| Management plane | — | الجزء الخاص بإدارة الجهاز: SSH وSNMP وsyslog وواجهات الإعداد. | [6.3.a](06-automation-and-programmability.md#topic-6.3.a) |
| Man-in-the-middle | MITM | هجوم يضع فيه المهاجم نفسه بين طرفين ليتنصت على الحركة أو يعدلها. | [5.1](05-security-fundamentals.md#topic-5.1) |
| Marking | — | كتابة قيمة أولوية (DSCP أو CoS) في الحزمة لتعاملها الأجهزة التالية دون إعادة التصنيف. | [4.7](04-ip-services.md#topic-4.7) |
| Max age | — | المدة التي يحتفظ فيها سويتش STP بآخر BPDU قبل اعتبارها منتهية؛ الافتراضي 20 ثانية. | [2.5.b](02-network-access.md#topic-2.5.b) |
| Maximum Transmission Unit | MTU | أكبر حجم لحمولة الإطار؛ 1500 بايت في Ethernet، ويجب أن يتطابق بين جيران OSPF. | [3.4.a](03-ip-connectivity.md#topic-3.4.a) |
| Metric | — | قيمة يحسبها بروتوكول التوجيه لتفضيل مسار على آخر داخل البروتوكول نفسه؛ في OSPF هي التكلفة. | [3.1.f](03-ip-connectivity.md#topic-3.1.f) |
| Mitigation | — | إجراء يقلل احتمال الهجوم أو أثره، مثل التحديث وتعطيل الخدمات غير المستخدمة. | [5.1](05-security-fundamentals.md#topic-5.1) |
| Modified EUI-64 | EUI-64 | طريقة لإنشاء معرّف الواجهة في IPv6 من عنوان MAC: إدراج FFFE في الوسط وقلب البت السابع. | [1.9.d](01-network-fundamentals.md#topic-1.9.d) |
| Monitor mode (AP) | — | وضع نقطة وصول لا تخدم العملاء بل تفحص القنوات لاكتشاف الأجهزة الدخيلة والتهديدات. | [2.6](02-network-access.md#topic-2.6) |
| Multicast | — | إرسال حزمة واحدة إلى مجموعة من المستقبلين المهتمين؛ في IPv4 224.0.0.0/4 وفي IPv6 ff00::/8. | [1.9.c](01-network-fundamentals.md#topic-1.9.c) |
| Multifactor Authentication | MFA | المصادقة بعاملين أو أكثر من فئات مختلفة: شيء تعرفه، شيء تملكه، شيء أنت عليه. | [5.4](05-security-fundamentals.md#topic-5.4) |
| Multilink PPP | MLPPP / MLP | دمج عدة روابط تسلسلية في رابط PPP منطقي واحد بتقسيم الحزم على الروابط وإعادة ترتيبها عند الطرف الآخر. | [L3.2](L3-legacy-wan-management.md#legacy-mlppp) |
| Multimode fiber | MMF | ألياف بقلب أعرض تحمل عدة أنماط ضوئية، أرخص لكنها لمسافات أقصر، وتستخدم داخل المباني. | [1.3.a](01-network-fundamentals.md#topic-1.3.a) |
| Multipath | — | وصول نسخ من الإشارة اللاسلكية من مسارات مختلفة بسبب الانعكاس. | [1.11.c](01-network-fundamentals.md#topic-1.11.c) |

### N

| المصطلح (English) | الاختصار | المعنى بالعربية | انظر القسم |
|---|---|---|---|
| Named ACL | — | قائمة تحكم تعرف باسم، وتدعم التعديل بالأرقام التسلسلية. | [5.6](05-security-fundamentals.md#topic-5.6) |
| Native VLAN | — | شبكة VLAN التي تمر إطاراتها دون وسم على وصلة 802.1Q؛ الافتراضي VLAN 1 ويجب أن تتطابق على الطرفين. | [2.2.c](02-network-access.md#topic-2.2.c) |
| NAT pool | — | مجموعة عناوين عامة متتالية تُعرَّف بالأمر ip nat pool وتستخدم في الـ Dynamic NAT. | [4.1](04-ip-services.md#topic-4.1) |
| Neighbor adjacency (OSPF) | — | علاقة جوار كاملة (FULL) بين راوترين في OSPF تبادلا فيها قاعدة البيانات. | [3.4.a](03-ip-connectivity.md#topic-3.4.a) |
| Neighbor Discovery Protocol | NDP | مجموعة رسائل ICMPv6 (RS وRA وNS وNA وRedirect) تحل محل ARP وتوفر اكتشاف الراوترات والعناوين. | [1.9.a](01-network-fundamentals.md#topic-1.9.a) |
| Neighbor Solicitation / Neighbor Advertisement | NS / NA | رسائل NDP لمعرفة عنوان MAC لجار IPv6 والرد عليه، وتستخدم أيضاً في DAD. | [1.9.c](01-network-fundamentals.md#topic-1.9.c) |
| NETCONF | — | بروتوكول إدارة يستخدم XML فوق SSH (المنفذ 830) لقراءة إعدادات الجهاز وتعديلها حسب نماذج YANG. | [6.3.b](06-automation-and-programmability.md#topic-6.3.b) |
| Network address | — | أول عنوان في الشبكة الفرعية IPv4 (كل بتات المضيف 0)، ويعرّف الشبكة نفسها. | [1.6](01-network-fundamentals.md#topic-1.6) |
| Network Address Translation | NAT | تغيير عناوين IP في ترويسة الحزمة عند مرورها بالراوتر، غالباً لترجمة عناوين خاصة إلى عامة. | [4.1](04-ip-services.md#topic-4.1) |
| Network Control Program (ARPANET) | NCP | بروتوكول المضيفات الأول في ARPANET قبل TCP/IP، واستُبدل في 1 يناير 1983؛ لا تخلطه مع Network Control Protocol في PPP. | [التمهيد](00-internet-history.md) |
| Network Control Protocol (PPP) | NCP | الجزء من PPP الذي يفاوض إعدادات بروتوكول الطبقة الثالثة بعد LCP، مثل IPCP لـ IPv4 وIPv6CP لـ IPv6. | [L3.1](L3-legacy-wan-management.md#legacy-serial-hdlc-ppp) |
| Network Management System | NMS | الخادم أو البرنامج الذي يجمع بيانات SNMP والتنبيهات من الأجهزة. | [4.4](04-ip-services.md#topic-4.4) |
| Network route | — | مسار إلى شبكة كاملة (بقناع أقصر من /32)، مقابل مسار المضيف. | [3.3.b](03-ip-connectivity.md#topic-3.3.b) |
| Network Time Protocol | NTP | بروتوكول مزامنة الساعات عبر UDP 123، ويعتمد على مستويات Stratum. | [4.2](04-ip-services.md#topic-4.2) |
| Next-Generation Firewall | NGFW | جدار ناري يجمع الفلترة الحالية مع التعرف على التطبيقات وIPS وفلترة URL ومعلومات التهديدات. | [1.1.c](01-network-fundamentals.md#topic-1.1.c) |
| Next hop | — | عنوان الراوتر التالي الذي تُرسل إليه الحزمة في طريقها إلى الوجهة. | [3.1.d](03-ip-connectivity.md#topic-3.1.d) |
| Nonoverlapping channels | — | قنوات لا تتداخل تردداتها؛ في 2.4 GHz هي 1 و6 و11 فقط. | [1.11.a](01-network-fundamentals.md#topic-1.11.a) |
| Northbound API | NBI | واجهة برمجية بين المتحكم والتطبيقات أو المسؤولين فوقه، وغالباً REST. | [6.3.b](06-automation-and-programmability.md#topic-6.3.b) |
| North-South traffic | — | الحركة الداخلة إلى مركز البيانات أو الخارجة منه. | [1.2.c](01-network-fundamentals.md#topic-1.2.c) |
| NSFNET | — | العمود الفقري الأكاديمي الذي موّلته مؤسسة العلوم الوطنية الأمريكية (NSF) من 1986، وأُوقف في 1995 لتبدأ الإنترنت التجارية بالكامل. | [التمهيد](00-internet-history.md) |
| Null0 | — | واجهة منطقية تُسقط كل ما يوجه إليها؛ تستخدم لمسارات التلخيص ومنع الحلقات. | [3.3.c](03-ip-connectivity.md#topic-3.3.c) |

### O

| المصطلح (English) | الاختصار | المعنى بالعربية | انظر القسم |
|---|---|---|---|
| OAuth | — | إطار تفويض يحصل فيه العميل على رمز وصول مؤقت بدل مشاركة كلمة المرور. | [6.5](06-automation-and-programmability.md#topic-6.5) |
| Object Identifier | OID | رقم بصيغة نقاط يعرّف متغيراً واحداً في شجرة MIB. | [4.4](04-ip-services.md#topic-4.4) |
| Object (JSON) | — | مجموعة غير مرتبة من أزواج مفتاح وقيمة بين قوسين معقوفين { }. | [6.7](06-automation-and-programmability.md#topic-6.7) |
| Object tracking | — | مراقبة حالة واجهة أو مسار وخفض أولوية FHRP تلقائياً عند الفشل. | [3.5](03-ip-connectivity.md#topic-3.5) |
| Octet | — | ثمانية بتات؛ عنوان IPv4 يتكون من أربع خانات (Octets). | [1.6](01-network-fundamentals.md#topic-1.6) |
| On-premises | On-prem | بنية تحتية يملكها العميل ويشغّلها في موقعه. | [1.2.f](01-network-fundamentals.md#topic-1.2.f) |
| Open Shortest Path First | OSPF | بروتوكول توجيه داخلي مفتوح من نوع حالة الروابط، مسافته الإدارية 110 ومقياسه التكلفة. | [3.4.a](03-ip-connectivity.md#topic-3.4.a) |
| Open Systems Interconnection model | OSI | نموذج مرجعي من سبع طبقات نشرته ISO في 1984؛ انتصر TCP/IP في التطبيق، وبقي OSI لغة الشرح وتشخيص الأعطال. | [التمهيد](00-internet-history.md) |
| Orchestration | — | تنسيق مهام أتمتة متعددة عبر أنظمة مختلفة في سير عمل واحد. | [1.12](01-network-fundamentals.md#topic-1.12) |
| Organizationally Unique Identifier | OUI | أول 24 بتاً في عنوان MAC، تحدد الشركة المصنعة. | [1.9.d](01-network-fundamentals.md#topic-1.9.d) |
| OSPF neighbor states | — | مراحل علاقة OSPF: Down ثم Init ثم 2-Way ثم ExStart ثم Exchange ثم Loading ثم Full. | [3.4.a](03-ip-connectivity.md#topic-3.4.a) |
| OSPF priority | — | قيمة من 0 إلى 255 تحدد الفوز في انتخاب DR/BDR؛ الافتراضي 1، والقيمة 0 تمنع المشاركة. | [3.4.c](03-ip-connectivity.md#topic-3.4.c) |
| OSPFv3 | — | نسخة OSPF لـ IPv6 (RFC 5340)، تُفعّل لكل رابط وتستخدم عناوين Link-local للجيران والعنوانين ff02::5 وff02::6، وتحتاج Router ID من 32 بت. | [L2.5](L2-legacy-routing.md#legacy-ospfv3) |
| Out-of-band management | OOB | إدارة الأجهزة عبر شبكة أو مسار منفصل عن شبكة البيانات، مثل الكونسول أو شبكة إدارة مستقلة. | [2.8](02-network-access.md#topic-2.8) |
| Outside global address | — | في NAT: العنوان الحقيقي العام للمضيف الخارجي. | [4.1](04-ip-services.md#topic-4.1) |
| Overlay / Underlay | — | الشبكة المنطقية المبنية بالأنفاق فوق الشبكة الفيزيائية (Underlay) التي توفر الاتصال الأساسي. | [6.3.a](06-automation-and-programmability.md#topic-6.3.a) |
| Oversubscription ratio | — | نسبة مجموع سرعات منافذ الوصول إلى سرعة الوصلات الصاعدة. | [1.2.c](01-network-fundamentals.md#topic-1.2.c) |

### P

| المصطلح (English) | الاختصار | المعنى بالعربية | انظر القسم |
|---|---|---|---|
| Packet | — | وحدة البيانات في الطبقة الثالثة، تحمل الـ Source IP والـ Destination IP. | [1.5](01-network-fundamentals.md#topic-1.5) |
| Packet switching | — | تقسيم البيانات إلى حزم مستقلة تتقاسم الوصلات وقد تسلك مسارات مختلفة، عكس تبديل الدارات؛ توصّل إليها باران وديفيز كلٌّ على حدة. | [التمهيد](00-internet-history.md) |
| Pairwise Master Key / Pairwise Transient Key | PMK / PTK | المفتاح الرئيسي الناتج عن المصادقة، والمفتاح المؤقت المشتق منه لكل عميل بعد المصافحة الرباعية. | [1.11.d](01-network-fundamentals.md#topic-1.11.d) |
| Passive interface | — | واجهة يعلن OSPF عن شبكتها لكنه لا يرسل منها Hello، فلا تتكون عليها علاقات جوار. | [3.4.a](03-ip-connectivity.md#topic-3.4.a) |
| Passive mode (LACP) | — | وضع LACP الذي ينتظر الطرف الآخر ليبدأ؛ passive مع passive لا يكوّنان قناة. | [2.4](02-network-access.md#topic-2.4) |
| Passphrase | — | عبارة مرور طويلة سهلة التذكر؛ في WPA2-PSK طولها من 8 إلى 63 حرفاً. | [5.10](05-security-fundamentals.md#topic-5.10) |
| Password Authentication Protocol | PAP | مصادقة PPP بمصافحة ثنائية يرسل فيها الطرف اسم المستخدم وكلمة المرور نصاً واضحاً؛ أضعف من CHAP. | [L3.1](L3-legacy-wan-management.md#legacy-serial-hdlc-ppp) |
| Password manager / vault | — | برنامج يخزن كلمات مرور قوية وفريدة لكل نظام بشكل مشفر. | [5.4](05-security-fundamentals.md#topic-5.4) |
| Password policy | — | قواعد المؤسسة لكلمات المرور: الطول والتعقيد والتغيير والقفل بعد المحاولات الفاشلة ومنع إعادة الاستخدام. | [5.4](05-security-fundamentals.md#topic-5.4) |
| Password type 9 (scrypt) | Type 9 | أقوى صيغ تخزين كلمات المرور في IOS، تستخدم scrypt؛ ويقابلها Type 8 بـ PBKDF2، بينما Type 7 قابل للعكس وType 5 بـ MD5. | [5.3](05-security-fundamentals.md#topic-5.3) |
| Per-Hop Behavior | PHB | المعاملة التي يطبقها كل جهاز على الحزمة حسب علامتها: تصنيف ووسم وطوابير وإسقاط وتشكيل. | [4.7](04-ip-services.md#topic-4.7) |
| Per-VLAN Spanning Tree Plus | PVST+ | نسخة Cisco من STP 802.1D تشغّل شجرة مستقلة لكل VLAN وتعمل على Trunk 802.1Q؛ ونسختها السريعة Rapid PVST+. | [L1.1](L1-legacy-switching.md#legacy-stp-8021d-pvst) |
| Personal / Enterprise mode | — | وضعا WPA: Personal بمفتاح مشترك (PSK أو SAE)، وEnterprise بمصادقة 802.1X لكل مستخدم. | [5.9](05-security-fundamentals.md#topic-5.9) |
| Phishing | — | هندسة اجتماعية عبر رسائل مزيفة تخدع المستخدم ليكشف بياناته أو يفتح رابطاً ضاراً. | [5.1](05-security-fundamentals.md#topic-5.1) |
| Physical access control | — | منع الوصول المادي غير المصرح به إلى الأجهزة بالأقفال والبطاقات والكاميرات والممرات المزدوجة. | [5.2](05-security-fundamentals.md#topic-5.2) |
| Playbook | — | ملف YAML في Ansible يحتوي مجموعة مهام تُنفذ على مجموعة أجهزة. | [6.6](06-automation-and-programmability.md#topic-6.6) |
| Point-to-point | P2P | رابط بين جهازين فقط؛ في OSPF لا يُنتخب عليه DR أو BDR. | [3.4.b](03-ip-connectivity.md#topic-3.4.b) |
| Point-to-Point Protocol | PPP | بروتوكول طبقة ثانية مفتوح للروابط التسلسلية وغيرها، يتكون من LCP وعدة NCPs، ويدعم المصادقة PAP وCHAP وMultilink. | [L3.1](L3-legacy-wan-management.md#legacy-serial-hdlc-ppp) |
| Policing | — | فرض حد أقصى للسرعة بإسقاط الحركة الزائدة أو إعادة وسمها فوراً، دون تخزين. | [4.7](04-ip-services.md#topic-4.7) |
| Port Address Translation | PAT | ترجمة عناوين داخلية كثيرة إلى عنوان عام واحد مع تمييز الجلسات بأرقام المنافذ؛ تسمى NAT Overload. | [4.1](04-ip-services.md#topic-4.1) |
| Port Aggregation Protocol | PAgP | البروتوكول الخاص بـ Cisco لتكوين EtherChannel، بوضعي desirable وauto. | [2.4](02-network-access.md#topic-2.4) |
| PortFast | — | ميزة Cisco تجعل منفذ الوصول ينتقل إلى Forwarding فوراً دون المرور بحالتي Listening وLearning. | [2.5.c](02-network-access.md#topic-2.5.c) |
| Port number | — | رقم من 16 بتاً في TCP وUDP يحدد التطبيق؛ المعروفة 0–1023، والمسجلة 1024–49151، والمؤقتة 49152–65535. | [1.5](01-network-fundamentals.md#topic-1.5) |
| Port security | — | ميزة تحدد عدد عناوين MAC المسموح بها على المنفذ أو هويتها، وتطبق إجراء protect أو restrict أو shutdown عند المخالفة. | [5.7](05-security-fundamentals.md#topic-5.7) |
| Powered Device | PD | الجهاز الذي يستقبل الطاقة عبر PoE. | [1.1.h](01-network-fundamentals.md#topic-1.1.h) |
| Power over Ethernet | PoE | تغذية الأجهزة بالكهرباء عبر كابل Ethernet نفسه، مثل الهواتف ونقاط الوصول والكاميرات. | [1.1.h](01-network-fundamentals.md#topic-1.1.h) |
| Power Sourcing Equipment | PSE | الجهاز الذي يقدم الطاقة في PoE، عادة السويتش أو حاقن الطاقة. | [1.1.h](01-network-fundamentals.md#topic-1.1.h) |
| PPP over Ethernet | PPPoE | تغليف جلسات PPP داخل إطارات Ethernet، شائع في اتصالات DSL؛ ترويسته 8 بايت فتصبح قيمة MTU على الواجهة 1492. | [L3.3](L3-legacy-wan-management.md#legacy-pppoe) |
| Predictive AI | — | نماذج تتنبأ بالأحداث المستقبلية من البيانات التاريخية، مثل توقع فشل رابط أو امتلاء سعة. | [6.4](06-automation-and-programmability.md#topic-6.4) |
| Preemption | — | السماح لراوتر FHRP ذي الأولوية الأعلى باستعادة الدور النشط عند عودته؛ معطل افتراضياً في HSRP ومفعّل في VRRP. | [3.5](03-ip-connectivity.md#topic-3.5) |
| Prefix | — | الجزء الذي يمثل الشبكة من العنوان، ويكتب مع طوله مثل 192.0.2.0/24. | [3.1.b](03-ip-connectivity.md#topic-3.1.b) |
| Prefix length | — | عدد البتات التي تمثل الشبكة في العنوان، يكتب بعد الشرطة المائلة. | [1.8](01-network-fundamentals.md#topic-1.8) |
| Pre-Shared Key | PSK | مفتاح سري يُضبط مسبقاً على الطرفين، كما في WPA2-Personal وVPN بين المواقع. | [5.9](05-security-fundamentals.md#topic-5.9) |
| Private IPv4 address | — | عناوين RFC 1918 غير القابلة للتوجيه على الإنترنت: 10.0.0.0/8 و172.16.0.0/12 و192.168.0.0/16. | [1.7](01-network-fundamentals.md#topic-1.7) |
| Privileged EXEC mode | — | وضع الأوامر الكاملة في IOS، يظهر فيه الموجه بعلامة #، ويُدخل بالأمر enable. | [5.3](05-security-fundamentals.md#topic-5.3) |
| Privilege level | — | مستوى صلاحية في IOS من 0 إلى 15؛ المستوى 1 للمستخدم العادي و15 للصلاحية الكاملة. | [5.3](05-security-fundamentals.md#topic-5.3) |
| Process ID (OSPF) | — | رقم محلي لعملية OSPF في الراوتر، ولا يلزم أن يتطابق بين الجيران. | [3.4.a](03-ip-connectivity.md#topic-3.4.a) |
| Protected Management Frames | PMF | حماية إطارات الإدارة اللاسلكية (802.11w) من التزوير مثل هجمات فصل الاتصال؛ إلزامية في WPA3. | [5.9](05-security-fundamentals.md#topic-5.9) |
| Public Key Infrastructure | PKI | منظومة الشهادات وجهات الإصدار والمفاتيح العامة والخاصة التي تتيح الثقة والمصادقة. | [5.4](05-security-fundamentals.md#topic-5.4) |

### Q

| المصطلح (English) | الاختصار | المعنى بالعربية | انظر القسم |
|---|---|---|---|
| QoS profile (WLC) | — | ملف في المتحكم يحدد أولوية حركة WLAN، مثل Platinum للصوت وGold للفيديو وSilver للعادي وBronze للخلفية. | [2.9](02-network-access.md#topic-2.9) |
| Quality of Service | QoS | مجموعة أدوات تعطي أنواع الحركة معاملة مختلفة في عرض النطاق والتأخير والفقد. | [4.7](04-ip-services.md#topic-4.7) |
| Queuing | — | تخزين الحزم مؤقتاً في طوابير عند الازدحام وتحديد ترتيب إرسالها. | [4.7](04-ip-services.md#topic-4.7) |

### R

| المصطلح (English) | الاختصار | المعنى بالعربية | انظر القسم |
|---|---|---|---|
| Radio Frequency | RF | الموجات الكهرومغناطيسية التي تنقل البيانات في الشبكات اللاسلكية. | [1.11.c](01-network-fundamentals.md#topic-1.11.c) |
| Radio Resource Management | RRM | وظيفة المتحكم التي تضبط القنوات وقدرة الإرسال لنقاط الوصول تلقائياً. | [1.1.e](01-network-fundamentals.md#topic-1.1.e) |
| RADIUS | RADIUS | بروتوكول AAA مفتوح يعمل على UDP 1812/1813، يجمع المصادقة والتفويض ويشفر كلمة المرور فقط. | [5.8](05-security-fundamentals.md#topic-5.8) |
| Rapid Spanning Tree Protocol | RSTP | معيار 802.1w الأسرع تقارباً من STP، بثلاث حالات للمنافذ وأدوار Alternate وBackup؛ ونسخة Cisco لكل VLAN هي Rapid PVST+. | [2.5.b](02-network-access.md#topic-2.5.b) |
| Received Signal Strength Indicator | RSSI | قوة الإشارة المستقبلة مقاسة بـ dBm، مثل -65 dBm (الأقرب إلى الصفر أقوى). | [1.11.c](01-network-fundamentals.md#topic-1.11.c) |
| Reconnaissance | — | مرحلة جمع المعلومات عن الهدف قبل الهجوم، مثل مسح المنافذ. | [5.1](05-security-fundamentals.md#topic-5.1) |
| Recursive DNS resolver | — | خادم DNS يتولى البحث كاملاً نيابة عن العميل حتى يصل إلى الإجابة. | [4.3](04-ip-services.md#topic-4.3) |
| Recursive lookup | — | حين يكون المسار مرتبطاً بعنوان القفزة التالية، فيبحث الراوتر مرة ثانية عن الواجهة التي توصل إليها. | [3.1.d](03-ip-connectivity.md#topic-3.1.d) |
| Redistribution | — | إدخال مسارات من مصدر توجيه (بروتوكول آخر أو مسارات ثابتة أو متصلة) إلى بروتوكول توجيه، ويحتاج غالباً مقياساً أولياً (Seed metric). | [L2.7](L2-legacy-routing.md#legacy-routing-protocols-compare) |
| Reference bandwidth | — | القيمة التي يُقسم عليها عرض نطاق الواجهة لحساب تكلفة OSPF؛ الافتراضي 100 Mbps. | [3.2.c](03-ip-connectivity.md#topic-3.2.c) |
| Remote access VPN | — | اتصال آمن من جهاز مستخدم واحد إلى شبكة المؤسسة عبر برنامج عميل أو المتصفح. | [5.5](05-security-fundamentals.md#topic-5.5) |
| Remote SPAN | RSPAN | نسخ حركة منافذ إلى محلل على سويتش آخر عبر VLAN مخصصة بالأمر remote-span تمر على الـ Trunk. | [L1.4](L1-legacy-switching.md#legacy-span-rspan) |
| Repeater | — | جهاز طبقة أولى يعيد توليد الإشارة لتمديد مسافة الكابل دون أن يفهم العناوين. | [L1.5](L1-legacy-switching.md#legacy-legacy-lan-devices) |
| Reported distance | RD | في EIGRP: المقياس الذي يعلنه الجار إلى الوجهة، ويسمى أيضاً Advertised distance. | [L2.2](L2-legacy-routing.md#legacy-eigrp-ipv4) |
| Representational State Transfer | REST | أسلوب لتصميم الواجهات البرمجية عبر HTTP، عديم الحالة، يتعامل مع الموارد عبر URI. | [6.5](06-automation-and-programmability.md#topic-6.5) |
| Request for Comments | RFC | سلسلة الوثائق التي تُنشر فيها مواصفات بروتوكولات الإنترنت ومعاييرها، بدأت بـ RFC 1 في أبريل 1969. | [التمهيد](00-internet-history.md) |
| RESTCONF | — | بروتوكول يتيح الوصول إلى بيانات الجهاز المنظمة بنماذج YANG عبر HTTPS بأسلوب REST. | [6.3.b](06-automation-and-programmability.md#topic-6.3.b) |
| Risk | — | احتمال استغلال ثغرة وأثر ذلك على الأصول. | [5.1](05-security-fundamentals.md#topic-5.1) |
| Roaming | — | انتقال العميل اللاسلكي من نقطة وصول إلى أخرى ضمن ESS دون انقطاع الاتصال. | [1.11.b](01-network-fundamentals.md#topic-1.11.b) |
| Rogue AP | — | نقطة وصول غير مصرح بها متصلة بالشبكة أو تنتحل الـ SSID الخاص بالمؤسسة. | [2.6](02-network-access.md#topic-2.6) |
| Rogue DHCP server | — | خادم DHCP غير مصرح به يوزع عناوين أو بوابة خاطئة؛ تمنعه ميزة DHCP snooping. | [5.7](05-security-fundamentals.md#topic-5.7) |
| Root bridge | — | السويتش صاحب أقل Bridge ID، ومنه تُحسب كل مسارات الشجرة في STP. | [2.5.a](02-network-access.md#topic-2.5.a) |
| Root guard | — | ميزة تمنع منفذاً من أن يصبح منفذاً جذرياً، فتضعه في حالة root-inconsistent إذا وصلته BPDU أفضل. | [2.5.d](02-network-access.md#topic-2.5.d) |
| Root-inconsistent | — | حالة يضعها Root guard للمنفذ عند وصول BPDU أفضل، وتزول تلقائياً عند توقفها. | [2.5.d](02-network-access.md#topic-2.5.d) |
| Root path cost | — | مجموع تكاليف المنافذ من السويتش إلى الجسر الجذري في STP. | [2.5.a](02-network-access.md#topic-2.5.a) |
| Root port | RP | المنفذ صاحب أقل تكلفة نحو الجسر الجذري في كل سويتش غير جذري؛ واحد فقط لكل سويتش. | [2.5.a](02-network-access.md#topic-2.5.a) |
| Routed port | — | منفذ في سويتش متعدد الطبقات حُوّل إلى منفذ طبقة ثالثة بالأمر no switchport. | [1.1.b](01-network-fundamentals.md#topic-1.1.b) |
| Router | — | جهاز الطبقة الثالثة الذي يمرر الحزم بين الشبكات حسب جدول التوجيه، ويفصل مجالات البث. | [1.1.a](01-network-fundamentals.md#topic-1.1.a) |
| Router Advertisement / Router Solicitation | RA / RS | رسائل NDP: يطلب المضيف معلومات الراوتر بـ RS، ويعلن الراوتر البادئة والبوابة بـ RA. | [1.8](01-network-fundamentals.md#topic-1.8) |
| Router ID | RID | معرّف من 32 بتاً لراوتر OSPF: يُضبط يدوياً، وإلا فأعلى عنوان Loopback، وإلا فأعلى عنوان واجهة فعالة. | [3.4.d](03-ip-connectivity.md#topic-3.4.d) |
| Router on a stick | ROAS | توجيه بين VLANs بواجهات فرعية على منفذ راوتر واحد متصل بـ Trunk. | [2.1.c](02-network-access.md#topic-2.1.c) |
| Route source | — | مصدر المسار: متصل أو ثابت أو بروتوكول توجيه، ويظهر برمز في جدول التوجيه. | [3.1.a](03-ip-connectivity.md#topic-3.1.a) |
| Routing Information Base | RIB | جدول التوجيه الذي يحتوي أفضل المسارات المختارة من كل المصادر. | [3.1.a](03-ip-connectivity.md#topic-3.1.a) |
| Routing Information Protocol | RIP | بروتوكول Distance vector مقياسه عدد القفزات (الحد الأقصى 15)، ومسافته الإدارية 120، ويعمل على UDP 520، أما RIPv2 فيرسل القناع إلى 224.0.0.9، وRIPng لـ IPv6 على ff02::9 وUDP 521. | [L2.1](L2-legacy-routing.md#legacy-ripv2) |
| Routing protocol code | — | الحرف في أول سطر المسار في جدول التوجيه الذي يبين مصدره، مثل C وL وS وO. | [3.1.a](03-ip-connectivity.md#topic-3.1.a) |
| Routing table | — | جدول الراوتر الذي يحتوي الشبكات المعروفة والقفزة التالية أو الواجهة لكل منها. | [3.1.a](03-ip-connectivity.md#topic-3.1.a) |
| Runt | — | إطار أصغر من 64 بايت، غالباً نتيجة تصادم. | [1.4](01-network-fundamentals.md#topic-1.4) |

### S

| المصطلح (English) | الاختصار | المعنى بالعربية | انظر القسم |
|---|---|---|---|
| Secure Copy Protocol | SCP | نقل ملفات مشفر فوق SSH، البديل الآمن لـ TFTP وFTP. | [4.9](04-ip-services.md#topic-4.9) |
| Secure Shell | SSH | بروتوكول إدارة عن بعد مشفر على TCP 22، البديل الآمن لـ Telnet. | [4.8](04-ip-services.md#topic-4.8) |
| Security Association | SA | اتفاق أحادي الاتجاه على معاملات الأمان بين طرفي IPsec. | [5.5](05-security-fundamentals.md#topic-5.5) |
| Security program | — | برنامج متكامل في المؤسسة يشمل السياسات والتوعية والتدريب والتحكم المادي. | [5.2](05-security-fundamentals.md#topic-5.2) |
| Segment (TCP) | — | وحدة البيانات في TCP بالطبقة الرابعة. | [1.5](01-network-fundamentals.md#topic-1.5) |
| Server | — | جهاز يقدم خدمات للعملاء، مثل الويب والبريد وDNS وDHCP. | [1.1.g](01-network-fundamentals.md#topic-1.1.g) |
| Server virtualization | — | تشغيل عدة خوادم افتراضية على خادم فيزيائي واحد بواسطة Hypervisor. | [1.12](01-network-fundamentals.md#topic-1.12) |
| service password-encryption | Type 7 | أمر يخفي كلمات المرور النصية بتشفير ضعيف قابل للعكس، لا يكفي وحده للأمان. | [5.3](05-security-fundamentals.md#topic-5.3) |
| Service port | — | منفذ إدارة خارج النطاق في متحكم WLC. | [2.7](02-network-access.md#topic-2.7) |
| Service Set Identifier | SSID | اسم الشبكة اللاسلكية الذي يراه المستخدم، حتى 32 بايتاً. | [1.11.b](01-network-fundamentals.md#topic-1.11.b) |
| Severity level (syslog) | — | مستوى خطورة رسالة syslog من 0 (Emergency) إلى 7 (Debugging)؛ الرقم الأقل أخطر. | [4.5](04-ip-services.md#topic-4.5) |
| Shaping | — | إبطاء الحركة الزائدة بتخزينها مؤقتاً وإرسالها لاحقاً لتلتزم بمعدل محدد؛ يُطبّق على الخروج. | [4.7](04-ip-services.md#topic-4.7) |
| Shared address space | 100.64.0.0/10 | مدى مخصص لمزودي الخدمة في NAT على مستوى الناقل (CGNAT)، ليس من RFC 1918. | [1.7](01-network-fundamentals.md#topic-1.7) |
| Shared media | — | وسط واحد تتشارك فيه عدة أجهزة في الإرسال، مثل Hub قديماً أو الوسط اللاسلكي. | [1.3.b](01-network-fundamentals.md#topic-1.3.b) |
| Signal-to-Noise Ratio | SNR | الفرق بين قوة الإشارة ومستوى الضوضاء بالديسيبل؛ كلما ارتفع كان الاتصال أفضل. | [1.11.c](01-network-fundamentals.md#topic-1.11.c) |
| Simple Network Management Protocol | SNMP | بروتوكول مراقبة وإدارة الأجهزة؛ الاستعلام على UDP 161 والتنبيهات على UDP 162. | [4.4](04-ip-services.md#topic-4.4) |
| Simultaneous Authentication of Equals | SAE | طريقة المصادقة في WPA3-Personal التي تحل محل PSK وتقاوم هجمات القاموس دون اتصال. | [5.9](05-security-fundamentals.md#topic-5.9) |
| Single-mode fiber | SMF | ألياف بقلب ضيق جداً تحمل نمطاً ضوئياً واحداً بالليزر لمسافات طويلة جداً. | [1.3.a](01-network-fundamentals.md#topic-1.3.a) |
| Single point of failure | SPOF | عنصر واحد إذا فشل توقفت الخدمة كلها. | [1.2.a](01-network-fundamentals.md#topic-1.2.a) |
| Site-to-site VPN | — | نفق دائم بين شبكتين عبر الإنترنت تنشئه أجهزة الطرفين، فلا يحتاج المستخدمون إلى برنامج. | [5.5](05-security-fundamentals.md#topic-5.5) |
| Sliding window | — | آلية TCP لإرسال عدة مقاطع قبل انتظار الإقرار، مع تكبير النافذة أو تصغيرها حسب الحالة. | [1.5](01-network-fundamentals.md#topic-1.5) |
| Small Office / Home Office | SOHO | شبكة صغيرة يكفيها غالباً جهاز واحد يجمع الراوتر والسويتش ونقطة الوصول والجدار الناري. | [1.2.e](01-network-fundamentals.md#topic-1.2.e) |
| Sniffer / SE-Connect / Bridge modes | — | أوضاع أخرى لنقطة الوصول: التقاط الحزم، وتحليل الطيف، والربط اللاسلكي بين المواقع (Mesh). | [2.6](02-network-access.md#topic-2.6) |
| SNMPv3 security levels | noAuthNoPriv / authNoPriv / authPriv | مستويات أمان SNMPv3: بلا مصادقة ولا تشفير، مصادقة فقط، مصادقة وتشفير. | [4.4](04-ip-services.md#topic-4.4) |
| Social engineering | — | خداع الناس للحصول على معلومات أو وصول، بدلاً من مهاجمة التقنية. | [5.1](05-security-fundamentals.md#topic-5.1) |
| Software as a Service / Platform / Infrastructure | SaaS / PaaS / IaaS | نماذج الخدمة السحابية: التطبيق جاهز، أو منصة التطوير، أو البنية الأساسية من خوادم وشبكات. | [1.2.f](01-network-fundamentals.md#topic-1.2.f) |
| Software-Defined Networking | SDN | نهج يفصل مستوى التحكم ويجمعه في متحكم مركزي قابل للبرمجة. | [6.2](06-automation-and-programmability.md#topic-6.2) |
| Solicited-node multicast | — | عنوان متعدد في IPv6 بالشكل ff02::1:ffXX:XXXX مشتق من آخر 24 بتاً في العنوان، تستخدمه رسائل NS بدل البث. | [1.9.c](01-network-fundamentals.md#topic-1.9.c) |
| Southbound API | SBI | الواجهة بين المتحكم والأجهزة، مثل NETCONF وRESTCONF وOpenFlow. | [6.3.b](06-automation-and-programmability.md#topic-6.3.b) |
| Spanning Tree Protocol | STP | بروتوكول 802.1D يمنع الحلقات في الطبقة الثانية بتعطيل المنافذ الزائدة منطقياً. | [2.5.a](02-network-access.md#topic-2.5.a) |
| Speed mismatch | — | اختلاف السرعة على طرفي الرابط، فيبقى الرابط down/down غالباً. | [1.4](01-network-fundamentals.md#topic-1.4) |
| SPF algorithm | SPF | خوارزمية Dijkstra التي يحسب بها OSPF أقصر مسار من قاعدة LSDB. | [3.4.a](03-ip-connectivity.md#topic-3.4.a) |
| Spine | — | سويتش العمود الفقري في معمارية Spine-leaf، يتصل بكل الأوراق ولا تتصل السويتشات Spine ببعضها. | [1.2.c](01-network-fundamentals.md#topic-1.2.c) |
| Spine-leaf | — | معمارية مركز بيانات يتصل فيها كل Leaf بكل Spine، فتكون المسافة بين أي خادمين ثابتة. | [1.2.c](01-network-fundamentals.md#topic-1.2.c) |
| Split horizon | — | قاعدة تمنع الراوتر من الإعلان عن مسار عبر الواجهة التي تعلّمه منها، لمنع الحلقات في بروتوكولات Distance vector؛ ويقابلها Poison reverse الذي يعلن المسار الفاشل بمقياس غير قابل للوصول. | [L2.1](L2-legacy-routing.md#legacy-ripv2) |
| Split-MAC | — | تقسيم وظائف طبقة MAC في 802.11 بين نقطة الوصول (الوظائف الآنية مثل الإرسال والإقرارات) والمتحكم (الإدارة والمصادقة والتجوال) في المعمارية المعتمدة على المتحكم. | [2.6](02-network-access.md#topic-2.6) |
| Spoofing | — | انتحال عنوان أو هوية (IP أو MAC أو ARP) لخداع الأجهزة. | [5.1](05-security-fundamentals.md#topic-5.1) |
| StackWise | — | تقنية Cisco تربط عدة سويتشات Catalyst بكابلات تكديس خاصة لتعمل جهازاً منطقياً واحداً بمستوى تحكم واحد (Active وStandby). | [L1.3](L1-legacy-switching.md#legacy-switch-stacking) |
| StackWise Virtual / VSS | SVL / VSS | دمج سويتشين في جهاز منطقي واحد عبر روابط Ethernet عادية (VSS في Catalyst 6500 قديماً وStackWise Virtual في Catalyst 9000)، فيمكن بناء EtherChannel موزع على الهيكلين. | [L1.3](L1-legacy-switching.md#legacy-switch-stacking) |
| Standard ACL | — | قائمة تحكم تطابق عنوان المصدر فقط؛ أرقامها 1–99 و1300–1999، وتوضع قرب الوجهة. | [5.6](05-security-fundamentals.md#topic-5.6) |
| Standby (HSRP state) | — | الراوتر الاحتياطي الجاهز ليصبح Active في مجموعة HSRP. | [3.5](03-ip-connectivity.md#topic-3.5) |
| Stateful | — | يحتفظ بحالة الجلسات، مثل الجدار الناري الذي يسمح تلقائياً بالرد على الاتصالات الخارجة. | [1.1.c](01-network-fundamentals.md#topic-1.1.c) |
| Stateless Address Autoconfiguration | SLAAC | الإعداد التلقائي عديم الحالة لعناوين IPv6: يأخذ المضيف البادئة من RA وينشئ معرّف الواجهة بنفسه. | [1.8](01-network-fundamentals.md#topic-1.8) |
| Stateless (REST) | — | كل طلب REST يحمل كل ما يلزم لفهمه، ولا يحتفظ الخادم بحالة الجلسة بين الطلبات. | [6.5](06-automation-and-programmability.md#topic-6.5) |
| Static MAC entry | — | عنوان MAC يضبط يدوياً على منفذ ولا يتقادم. | [1.13.d](01-network-fundamentals.md#topic-1.13.d) |
| Static NAT | — | ربط دائم واحد إلى واحد بين عنوان داخلي وعنوان عام، يسمح بالوصول إلى الخادم من الخارج. | [4.1](04-ip-services.md#topic-4.1) |
| Static route | S | مسار يضبطه المسؤول يدوياً؛ مسافته الإدارية الافتراضية 1. | [3.3.b](03-ip-connectivity.md#topic-3.3.b) |
| Sticky MAC | — | خيار في Port security يحوّل العناوين المتعلمة ديناميكياً إلى إدخالات في الإعداد الجاري. | [5.7](05-security-fundamentals.md#topic-5.7) |
| Store-and-forward | — | طريقة تبديل تستقبل الإطار كاملاً وتتحقق من FCS قبل تمريره؛ الافتراضية في معظم سويتشات Cisco. | [1.13.b](01-network-fundamentals.md#topic-1.13.b) |
| Straight-through / Crossover cable | — | الكابل المستقيم يربط أجهزة مختلفة الفئة والمتقاطع يربط المتماثلة؛ ميزة Auto-MDIX تلغي الحاجة إلى التمييز. | [1.3.a](01-network-fundamentals.md#topic-1.3.a) |
| Stratum | — | مستوى بعد ساعة NTP عن المصدر المرجعي؛ الأقل أدق، و16 يعني غير متزامن. | [4.2](04-ip-services.md#topic-4.2) |
| Subinterface | — | واجهة منطقية فوق واجهة فيزيائية، لكل منها VLAN وعنوان، كما في Router on a stick. | [2.1.c](02-network-access.md#topic-2.1.c) |
| Subnet mask | — | رقم 32 بتاً يحدد أي بتات العنوان للشبكة (1) وأيها للمضيف (0). | [1.6](01-network-fundamentals.md#topic-1.6) |
| Subnetting | — | تقسيم شبكة كبيرة إلى شبكات فرعية أصغر باقتراض بتات من جزء المضيف. | [1.6](01-network-fundamentals.md#topic-1.6) |
| Successor | — | في EIGRP: الجار صاحب أفضل مسار (أقل FD) إلى الوجهة، ويُثبّت مساره في جدول التوجيه. | [L2.2](L2-legacy-routing.md#legacy-eigrp-ipv4) |
| Summary route | — | مسار واحد يمثل عدة شبكات متتالية بقناع أقصر، لتصغير جداول التوجيه. | [3.1.b](03-ip-connectivity.md#topic-3.1.b) |
| Superior BPDU | — | BPDU تعلن جسراً جذرياً أفضل من الحالي، وهي ما يكتشفه Root guard. | [2.5.d](02-network-access.md#topic-2.5.d) |
| Supplicant | — | العميل الذي يطلب الوصول في 802.1X، وهو برنامج على الجهاز الطرفي. | [5.8](05-security-fundamentals.md#topic-5.8) |
| Switch Virtual Interface | SVI | واجهة طبقة ثالثة منطقية لـ VLAN على السويتش، تستخدم للإدارة أو بوابة للتوجيه بين VLANs. | [2.1.c](02-network-access.md#topic-2.1.c) |
| Switched Port Analyzer | SPAN | نسخ حركة منفذ أو VLAN إلى منفذ آخر على السويتش نفسه لتحليلها بجهاز مراقبة. | [L1.4](L1-legacy-switching.md#legacy-span-rspan) |
| Syslog | — | معيار لإرسال رسائل السجل من الأجهزة إلى خادم مركزي عبر UDP 514. | [4.5](04-ip-services.md#topic-4.5) |

### T

| المصطلح (English) | الاختصار | المعنى بالعربية | انظر القسم |
|---|---|---|---|
| TACACS+ | — | بروتوكول AAA من Cisco على TCP 49، يفصل المصادقة والتفويض والمحاسبة ويشفر الحمولة كاملة، ويناسب إدارة الأجهزة. | [5.8](05-security-fundamentals.md#topic-5.8) |
| Tag Protocol Identifier | TPID | أول 16 بتاً في وسم 802.1Q وقيمتها 0x8100. | [2.2.b](02-network-access.md#topic-2.2.b) |
| Tail drop | — | إسقاط كل الحزم الجديدة عند امتلاء الطابور، وقد يسبب التزامن الشامل لجلسات TCP. | [4.7](04-ip-services.md#topic-4.7) |
| Tailgating | — | دخول شخص غير مصرح له خلف موظف مصرح عبر باب مؤمن. | [5.2](05-security-fundamentals.md#topic-5.2) |
| Telemetry (streaming) | — | دفع الأجهزة بيانات حالتها باستمرار إلى نظام التحليل بدلاً من الاستعلام الدوري. | [6.1](06-automation-and-programmability.md#topic-6.1) |
| Telnet | — | بروتوكول إدارة عن بعد على TCP 23 ينقل كل شيء نصاً مكشوفاً، فلا يُستخدم في بيئة الإنتاج. | [2.8](02-network-access.md#topic-2.8) |
| Temporal Key Integrity Protocol | TKIP | طريقة تشفير WPA القديمة المبنية على RC4، لم تعد مقبولة. | [5.9](05-security-fundamentals.md#topic-5.9) |
| Terraform | — | أداة بنية تحتية كرمز تعتمد الأسلوب التصريحي وتحتفظ بملف حالة، وتستخدم كثيراً لموارد السحابة. | [6.6](06-automation-and-programmability.md#topic-6.6) |
| Threat | — | أي خطر محتمل قد يستغل ثغرة ويضر بالأصول، مثل مهاجم أو برمجية ضارة. | [5.1](05-security-fundamentals.md#topic-5.1) |
| Threat actor | — | الجهة أو الشخص الذي ينفذ الهجوم. | [5.1](05-security-fundamentals.md#topic-5.1) |
| Three-tier architecture | — | تصميم هرمي بطبقات الوصول والتوزيع والنواة، يناسب الشبكات الكبيرة. | [1.2.b](01-network-fundamentals.md#topic-1.2.b) |
| Three-way handshake | — | خطوات إنشاء جلسة TCP: SYN ثم SYN-ACK ثم ACK. | [1.5](01-network-fundamentals.md#topic-1.5) |
| Time to Live | TTL | حقل في ترويسة IPv4 ينقص 1 عند كل راوتر، وتُسقط الحزمة عند وصوله إلى صفر؛ يسمى Hop Limit في IPv6. | [1.1.a](01-network-fundamentals.md#topic-1.1.a) |
| Token Ring | — | تقنية LAN قديمة من IBM (IEEE 802.5) بسرعة 4 أو 16 Mbps، لا يرسل فيها إلا من يملك الرمز، فلا تصادم. | [L1.5](L1-legacy-switching.md#legacy-legacy-lan-devices) |
| Topology change | TC | حدث في STP يدل على تغير في الشبكة، ويجعل السويتشات تقصّر مدة تقادم عناوين MAC. | [2.5.b](02-network-access.md#topic-2.5.b) |
| Topology table (EIGRP) | — | جدول يحتفظ فيه EIGRP بكل المسارات المتعلمة من الجيران مع FD وRD، ومنه يختار Successor وFeasible successor. | [L2.2](L2-legacy-routing.md#legacy-eigrp-ipv4) |
| Transceiver (SFP) | SFP | وحدة قابلة للتبديل تحدد نوع الوسط (نحاس أو ألياف) وسرعة المنفذ. | [1.3.a](01-network-fundamentals.md#topic-1.3.a) |
| Transmission Control Protocol | TCP | بروتوكول نقل موجه بالاتصال يضمن الوصول والترتيب بالإقرارات وإعادة الإرسال والتحكم في التدفق بالنوافذ. | [1.5](01-network-fundamentals.md#topic-1.5) |
| Trap / Inform | — | تنبيهات SNMP يرسلها الوكيل من تلقاء نفسه؛ Trap دون تأكيد استلام، وInform تتطلب رداً من المدير. | [4.4](04-ip-services.md#topic-4.4) |
| Trivial File Transfer Protocol | TFTP | بروتوكول نقل ملفات بسيط على UDP 69 دون مصادقة ولا تشفير ولا عرض قوائم. | [4.9](04-ip-services.md#topic-4.9) |
| Trunk port | — | منفذ يحمل حركة عدة VLANs بين سويتشين أو سويتش وراوتر، مع وسم 802.1Q. | [2.2.a](02-network-access.md#topic-2.2.a) |
| Trust boundary | — | النقطة في الشبكة التي تبدأ عندها الثقة بعلامات QoS القادمة، غالباً عند الهاتف أو منفذ الوصول. | [4.7](04-ip-services.md#topic-4.7) |
| Trusted port (DHCP snooping) | — | منفذ يسمح عبره برسائل خادم DHCP، عادة الوصلات نحو الخادم أو السويتشات الأخرى. | [5.7](05-security-fundamentals.md#topic-5.7) |
| Tunnel interface | — | واجهة منطقية (مثل Tunnel0) تحدد مصدر النفق ووجهته وتحمل عنواناً من شبكة النفق، كما في GRE. | [L3.4](L3-legacy-wan-management.md#legacy-gre-tunnels) |
| Tunnel mode / Transport mode | — | وضعا IPsec: النفق يغلف الحزمة كلها بترويسة جديدة (بين المواقع)، والنقل يحمي الحمولة فقط. | [5.5](05-security-fundamentals.md#topic-5.5) |
| Two-tier architecture | — | تصميم بطبقة وصول وطبقة نواة مدمجة مع التوزيع، يناسب الشبكات المتوسطة. | [1.2.a](01-network-fundamentals.md#topic-1.2.a) |
| Type 1 hypervisor | — | Hypervisor يعمل مباشرة على العتاد (Bare-metal)، ويستخدم في مراكز البيانات. | [1.12](01-network-fundamentals.md#topic-1.12) |
| Type 2 hypervisor | — | Hypervisor يعمل كتطبيق فوق نظام تشغيل مضيف، ويستخدم غالباً للاختبار. | [1.12](01-network-fundamentals.md#topic-1.12) |

### U

| المصطلح (English) | الاختصار | المعنى بالعربية | انظر القسم |
|---|---|---|---|
| Unicast | — | إرسال من مصدر واحد إلى وجهة واحدة. | [1.9.a](01-network-fundamentals.md#topic-1.9.a) |
| Uniform Resource Identifier | URI | المسار الذي يعرّف مورداً في REST API، مثل /api/v1/devices. | [6.5](06-automation-and-programmability.md#topic-6.5) |
| Unique Local Address | ULA | عناوين IPv6 خاصة في المدى fc00::/7 (عملياً fd00::/8) لا تُوجّه على الإنترنت. | [1.9.a](01-network-fundamentals.md#topic-1.9.a) |
| Universal/Local bit | U/L | البت السابع في أول بايت من عنوان MAC، تقلبه طريقة EUI-64 المعدلة. | [1.9.d](01-network-fundamentals.md#topic-1.9.d) |
| Unknown unicast | — | إطار أحادي وجهته غير موجودة في جدول MAC، فيغمره السويتش في VLAN. | [1.13.c](01-network-fundamentals.md#topic-1.13.c) |
| Unshielded Twisted Pair | UTP | كابل نحاسي بأزواج مجدولة دون تدريع، يصل إلى 100 متر في Ethernet. | [1.3.a](01-network-fundamentals.md#topic-1.3.a) |
| Unspecified address | :: | عنوان IPv6 المكون من أصفار فقط، يستخدمه الجهاز مصدراً قبل أن يحصل على عنوان. | [1.9.a](01-network-fundamentals.md#topic-1.9.a) |
| UplinkFast | — | ميزة Cisco قديمة لـ 802.1D على سويتشات الوصول تنقل المنفذ البديل إلى Forwarding خلال ثوانٍ عند فشل المنفذ الجذري؛ وظيفتها مدمجة في RSTP. | [L1.1](L1-legacy-switching.md#legacy-stp-8021d-pvst) |
| User awareness | — | برامج تعريف الموظفين بالمخاطر الأمنية مثل التصيد وكلمات المرور الضعيفة. | [5.2](05-security-fundamentals.md#topic-5.2) |
| User Datagram Protocol | UDP | بروتوكول نقل عديم الاتصال بترويسة 8 بايت، سريع ولا يضمن الوصول، مناسب للصوت وDNS. | [1.5](01-network-fundamentals.md#topic-1.5) |

### V

| المصطلح (English) | الاختصار | المعنى بالعربية | انظر القسم |
|---|---|---|---|
| Variable Length Subnet Masking | VLSM | استخدام أقنعة مختلفة الطول داخل الشبكة نفسها لتوزيع العناوين حسب الحاجة. | [1.6](01-network-fundamentals.md#topic-1.6) |
| Variance (EIGRP) | — | أمر EIGRP لموازنة الحمل على مسارات غير متساوية التكلفة، بشرط أن يكون المسار Feasible successor وأن يكون مقياسه أقل من FD مضروباً في قيمة variance. | [L2.2](L2-legacy-routing.md#legacy-eigrp-ipv4) |
| Violation mode | protect / restrict / shutdown | إجراءات Port security عند المخالفة: إسقاط صامت، أو إسقاط مع تسجيل، أو إغلاق المنفذ (الافتراضي). | [5.7](05-security-fundamentals.md#topic-5.7) |
| Virtual IP address | VIP | العنوان المشترك الذي يستخدمه المضيفون بوابة افتراضية في FHRP. | [3.5](03-ip-connectivity.md#topic-3.5) |
| Virtual LAN | VLAN | تقسيم منطقي للسويتش إلى مجالات بث مستقلة؛ المدى العادي 1–1005 والممتد 1006–4094. | [2.1.a](02-network-access.md#topic-2.1.a) |
| Virtual MAC address | — | عنوان MAC مشترك في FHRP، مثل 0000.0c07.acXX في HSRPv1 و0000.5e00.01XX في VRRP. | [3.5](03-ip-connectivity.md#topic-3.5) |
| Virtual machine | VM | حاسوب افتراضي كامل بنظام تشغيله الخاص يعمل فوق Hypervisor. | [1.12](01-network-fundamentals.md#topic-1.12) |
| Virtual Private Network | VPN | نفق مشفر يمد شبكة خاصة عبر شبكة عامة كالإنترنت. | [5.5](05-security-fundamentals.md#topic-5.5) |
| Virtual Router Redundancy Protocol | VRRP | بروتوكول FHRP مفتوح (IETF) بدوري Master وBackup، والاستباق فيه مفعّل افتراضياً. | [3.5](03-ip-connectivity.md#topic-3.5) |
| Virtual Routing and Forwarding | VRF | تقسيم الراوتر إلى عدة جداول توجيه مستقلة، فتتداخل العناوين دون تعارض. | [1.12](01-network-fundamentals.md#topic-1.12) |
| Virtual Terminal lines | VTY | الخطوط المنطقية للدخول عن بعد عبر SSH أو Telnet. | [4.8](04-ip-services.md#topic-4.8) |
| VLAN hopping | — | هجوم للوصول إلى VLAN أخرى عبر استغلال DTP أو الوسم المزدوج على الـ Native VLAN. | [2.1.b](02-network-access.md#topic-2.1.b) |
| VLAN Trunking Protocol | VTP | بروتوكول Cisco ينشر قاعدة VLANs من سويتش Server إلى Clients في نطاق VTP واحد عبر الـ Trunk؛ أوضاعه Server وClient وTransparent (وOff)، والتحديث صاحب رقم المراجعة الأعلى يفوز. | [L1.2](L1-legacy-switching.md#legacy-vtp) |
| Voice VLAN | — | شبكة VLAN منفصلة لحركة الهاتف على منفذ الوصول نفسه، تحمل وسم 802.1Q. | [2.1.a](02-network-access.md#topic-2.1.a) |
| VTP pruning | — | ميزة VTP توقف غمر حركة VLAN على Trunk إذا لم يكن لدى السويتش في الطرف الآخر منافذ نشطة فيها. | [L1.2](L1-legacy-switching.md#legacy-vtp) |
| Vulnerability | — | نقطة ضعف في النظام أو الإعداد أو الإجراء يمكن استغلالها. | [5.1](05-security-fundamentals.md#topic-5.1) |

### W

| المصطلح (English) | الاختصار | المعنى بالعربية | انظر القسم |
|---|---|---|---|
| Wavelength | — | المسافة بين قمتين متتاليتين في الموجة؛ كلما ارتفع التردد قصر الطول الموجي. | [1.11.c](01-network-fundamentals.md#topic-1.11.c) |
| Weighted Random Early Detection | WRED | إسقاط عشوائي مبكر لبعض الحزم قبل امتلاء الطابور لتجنب الازدحام، مع تفضيل الحركة الأهم. | [4.7](04-ip-services.md#topic-4.7) |
| Well-known port | — | منفذ من 0 إلى 1023 مخصص لخدمة معروفة مثل 22 لـ SSH و443 لـ HTTPS. | [1.5](01-network-fundamentals.md#topic-1.5) |
| Wide Area Network | WAN | شبكة تربط مواقع متباعدة جغرافياً، غالباً عبر مزود خدمة. | [1.2.d](01-network-fundamentals.md#topic-1.2.d) |
| Wi-Fi 6E | — | امتداد 802.11ax إلى نطاق 6 GHz بقنوات إضافية كثيرة غير متداخلة. | [1.11.a](01-network-fundamentals.md#topic-1.11.a) |
| Wi-Fi Protected Access | WPA / WPA2 / WPA3 | أجيال أمان الشبكات اللاسلكية: WPA بـ TKIP، وWPA2 بـ AES-CCMP، وWPA3 بـ SAE وPMF الإلزامي. | [5.9](05-security-fundamentals.md#topic-5.9) |
| Wildcard mask | — | قناع معكوس تعني فيه البتات 0 «طابق» و1 «تجاهل»؛ يستخدم في ACL وأمر network في OSPF. | [5.6](05-security-fundamentals.md#topic-5.6) |
| Wired Equivalent Privacy | WEP | أول تشفير لاسلكي، يعتمد RC4 وكُسر منذ زمن طويل ولا يجوز استخدامه. | [5.9](05-security-fundamentals.md#topic-5.9) |
| Wireless LAN | WLAN | شبكة محلية لاسلكية؛ في المتحكم تعني أيضاً الكائن الذي يربط SSID بالأمان والسياسات. | [2.9](02-network-access.md#topic-2.9) |
| Wireless LAN Controller | WLC | المتحكم المركزي في نقاط الوصول الخفيفة، مثل Catalyst 9800. | [1.1.e](01-network-fundamentals.md#topic-1.1.e) |
| WLAN profile / Policy profile / Policy tag | — | عناصر الإعداد في Catalyst 9800: ملف WLAN للـ SSID والأمان، وملف السياسة للـ VLAN وQoS، والوسم يربطهما. | [2.9](02-network-access.md#topic-2.9) |
| World Wide Web | WWW | نظام مستندات مترابطة يعمل فوق الإنترنت بـ HTTP وHTML وURL، اقترحه تيم بيرنرز-لي في CERN عام 1989؛ الويب تطبيق وليس الإنترنت نفسه. | [التمهيد](00-internet-history.md) |
| WPA3 transition mode | — | وضع يسمح لعملاء WPA2 وWPA3 بالاتصال بالـ SSID نفسه خلال فترة الانتقال. | [5.9](05-security-fundamentals.md#topic-5.9) |

### X

| المصطلح (English) | الاختصار | المعنى بالعربية | انظر القسم |
|---|---|---|---|
| X.25 | — | معيار ITU-T قديم لشبكات تبديل الحزم العامة، يصحح الأخطاء عند كل قفزة، وسبق Frame Relay. | [L3.5](L3-legacy-wan-management.md#legacy-frame-relay-legacy-wan) |

### Y

| المصطلح (English) | الاختصار | المعنى بالعربية | انظر القسم |
|---|---|---|---|
| YAML | YAML | صيغة بيانات نصية تعتمد المسافات البادئة، تستخدمها Ansible في Playbooks. | [6.6](06-automation-and-programmability.md#topic-6.6) |
| YANG | — | لغة نمذجة تصف بنية بيانات الإعداد والحالة في الجهاز، يعتمد عليها NETCONF وRESTCONF. | [6.3.b](06-automation-and-programmability.md#topic-6.3.b) |

### Z

| المصطلح (English) | الاختصار | المعنى بالعربية | انظر القسم |
|---|---|---|---|
| Zero-day | — | ثغرة غير معروفة للمصنّع أو بلا تحديث متاح عند استغلالها. | [5.1](05-security-fundamentals.md#topic-5.1) |

---

**ملاحظة على المصطلحات العربية:** لا يوجد توحيد كامل للمصطلحات الشبكية في العربية؛ فقد تجد «الموجّه» و«الراوتر» للـ Router، و«المبدّل» و«السويتش» للـ Switch. هذا الكتاب يكتب في الشرح المصطلحات التي يتداولها المهندسون العرب بالإنجليزية كما هي (مثل Router وSwitch وTrunk)، ويضع معناها العربي في هذا القاموس، لأن ما يهمك في الامتحان وفي العمل هو أن تتعرف على المصطلح الإنجليزي فوراً.

