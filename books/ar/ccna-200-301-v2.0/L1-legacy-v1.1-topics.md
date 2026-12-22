## موضوعات من المناهج السابقة: ما خرج من CCNA v1.1 (Legacy topics: removed from CCNA 200-301 v1.1)

الموضوعات في هذا الجزء **ليست من أهداف امتحان CCNA 200-301 v2.0**، ولن تُسأل عنها مباشرة فيه. كلها كانت أهدافاً رسمية في الإصدار السابق **CCNA 200-301 v1.1**، المعتمد حتى 2 فبراير 2027، ثم حُذفت أو تقلصت بشدة في مخطط v2.0 الذي يبدأ في 3 فبراير 2027. اعتمدنا في تحديدها على مقارنة المخططين الرسميين بنداً بنداً، كما هما في سجلي الشهادتين في هذا المستودع، وعلى تحليل الفجوات الخاص بالإصدار 2.0. ولكل قسم هنا قسم مقابل مراجَع في [كتاب CCNA v1.1](../ccna-200-301-v1.1/README.md) نحيل إليه، لكن النص هنا مكتوب من جديد بنظرة من يعرف ما الذي بقي في v2.0 وما الذي حل محله.

**ما الذي حُذف بالضبط؟** تقلص المخطط من 97 موضوعاً نهائياً إلى 52، وكان الحذف في اتجاه واضح: خرجت الأهداف **الوصفية** التي تبدأ بـ Describe وExplain وCompare، وبقيت الأهداف **العملية** أو تحولت إليها. خرجت مكونات الشبكة ومعماريات الـ Topology (v1.1 1.1 و1.2)، ومقارنة TCP وUDP (1.5)، وعناوين Anycast وMulticast في IPv6 (1.9.b و1.9.c)، ومفاهيم التبديل والـ VLAN الافتراضية وBPDU filter (1.13 و2.1.b وجزء من 2.5.d)، وVRFs من هدف الافتراضية (1.12)، وصار هدف FHRP مقصوراً على HSRP وVRRP فلم يعد GLBP مذكوراً (3.5 القديم مقابل 3.4 الجديد)، وخرجت معماريات Cisco اللاسلكية وأوضاع الـ Access Points والـ GUI للـ Controller وإعداد WPA2-PSK منها وSSID كبند مستقل (2.6 و2.7 و2.9 و5.10 و1.11.b)، وNTP (4.2) وQoS (4.7) وTFTP/FTP (4.9) وأساليب الوصول الإداري (2.8) وSSH كهدف مستقل (4.8)، ومفاهيم الأمان وبرنامج الأمان وسياسة كلمات المرور (5.1 و5.2 و5.4)، وأخيراً أثر الأتمتة والـ Controllers وSDN وREST وJSON وTerraform والذكاء التنبؤي (6.1 إلى 6.7 عدا ما انتقل).

**لماذا ما زالت مهمة؟** لأربعة أسباب. الأول أن **الامتحان الجديد يفترضها ضمناً**: لا يمكنك أن «تستكشف أعطال» الطبقة الثانية في الموضوع [2.4](02-switching-and-access.md#topic-2.4) دون أن تفهم تعلم عناوين MAC والغمر، ولا أن تفسر حالة HSRP في [3.4](03-ip-routing.md#topic-3.4) دون أن تعرف لماذا وُجدت بروتوكولات FHRP، ولا أن تقرأ الطوابع الزمنية لرسائل Syslog في [5.6](05-ai-operations-management.md#topic-5.6) دون NTP. الثاني أن **الشبكات الحقيقية لا تتغير مع المنهج**: ستجد في كل شركة تقريباً QoS للصوت، وVRF لعزل شبكة الإدارة، وController لاسلكياً بـ GUI، وTFTP Server قديماً. الثالث أن **مقابلات العمل** تسأل عنها بكثرة. الرابع أن بعضها **صعد إلى مستوى أعلى**: VRF وQoS وNETCONF وRESTCONF وREST وJSON مواضيع صريحة في امتحان ENCOR 350-401 (الإصدار 1.2) لمسار CCNP Enterprise، ومعها SD-Access وSD-WAN (أما GLBP فلا يذكره ENCOR 1.2 بالاسم، إذ يكتفي بـ HSRP وVRRP)، ومفاهيم الأمان أساس مسار CyberOps وSecurity+.

اقرأ هذا الجزء بعد الفصول الخمسة، وتعامل معه مرجعاً لسد الفجوات وللعمل والمقابلات، لا مادة للحفظ قبل امتحان v2.0.

<a id="legacy-network-components-topologies"></a>
### L1.1 — مكونات الشبكة ومعماريات الطوبولوجيا (Network components and topology architectures)

#### الشرح

> **من المنهج السابق:** كان هذا الموضوع هدفين كاملين في CCNA 200-301 v1.1: الهدف 1.1 «شرح دور مكونات الشبكة ووظيفتها» ببنوده الثمانية (الـ Routers، والـ Switches من الطبقتين الثانية والثالثة، والـ Firewalls من الجيل التالي وأنظمة منع التسلل، والـ Access Points، والـ Controllers، والأجهزة الطرفية، والـ Servers، وPoE)، والهدف 1.2 «وصف خصائص معماريات الـ Topology» ببنوده الستة (طبقتان، وثلاث طبقات، وSpine-leaf، وWAN، وSOHO، والمحلي والسحابي). في v2.0 حُذف الهدفان، وبقي PoE ضمن إعداد الـ Ports المتصلة بالأطراف في 2.2، وبقي أثرهما ضمنياً في كل سؤال عن تصميم أو عطل.

**المكونات وأدوارها.** **الـ Router** جهاز طبقة ثالثة يربط شبكات IP مختلفة، ويختار المسار حسب الـ Routing Table، ويفصل الـ Broadcast Domains، وغالباً يقدم خدمات الحافة مثل NAT وDHCP وVPN. **الـ Switch من الطبقة الثانية (Layer 2 switch)** يمرر الـ Frames داخل الـ LAN حسب عناوين MAC، وكل Port فيه Collision Domain منفصل، وكل منافذه في الـ VLAN نفسها Broadcast Domain واحد. **الـ Switch من الطبقة الثالثة (Layer 3 / multilayer switch)** يضيف التوجيه بين الـ VLANs عبر SVI Interfaces أو Ports موجهة بسرعة الـ Hardware، ولهذا يحل محل الـ Router داخل الحرم. **الـ Firewall من الجيل التالي (Next-Generation Firewall — NGFW)** يتجاوز فحص الحالة (Stateful inspection) إلى التعرف على التطبيقات والمستخدمين وفحص المحتوى، وغالباً يدمج **نظام منع التسلل (Intrusion Prevention System — IPS)** الذي يفحص الحركة في مسارها (Inline) ويقارنها بتواقيع الهجمات أو بالسلوك الشاذ فيُسقطها، بخلاف IDS الذي يراقب نسخة من الحركة وينبه فقط. **الـ Access Point (AP)** يجسر بين الوسط اللاسلكي 802.11 والشبكة السلكية. **الـ Controller** يدير أجهزة كثيرة مركزياً، مثل الـ WLC أو Catalyst Center. **الأجهزة الطرفية (Endpoints)** هي مصدر الحركة ووجهتها: حواسيب وهواتف وطابعات وكاميرات وأجهزة إنترنت الأشياء. **الـ Servers** تقدم الخدمات: ويب وDNS وDHCP وملفات وقواعد بيانات، فعلية أو افتراضية. **الطاقة عبر Ethernet (Power over Ethernet — PoE)** تمد الأجهزة بالكهرباء عبر الـ Cable نفسه الذي ينقل البيانات، فالـ Switch هو **مصدر الطاقة (PSE)** والهاتف أو الـ Access Point هو **الجهاز المستهلك (PD)**.

| المعيار | الاسم الشائع | القدرة عند الـ Port في الـ Switch (PSE) | القدرة المضمونة عند الجهاز (PD) |
|---|---|---|---|
| IEEE 802.3af | PoE | 15.4 واط | 12.95 واط |
| IEEE 802.3at | PoE+ | 30 واط | 25.5 واط |
| IEEE 802.3bt Type 3 | PoE++ | 60 واط | 51 واط |
| IEEE 802.3bt Type 4 | PoE++ | 90 واط | 71.3 واط |

الفرق بين العمودين هو ما يُفقد في الـ Cable عند أقصى طول (100 متر). وفي التخطيط يهمك أيضاً **ميزانية الطاقة (Power budget)** للـ Switch كله، لا قدرة الـ Port الواحد فقط.

**معماريات الـ Topology.** **ثلاث طبقات (Three-tier)**: طبقة **وصول (Access)** تتصل بها الأطراف، وطبقة **توزيع (Distribution)** تجمع الـ Access Switches وتطبق الـ Policies وتكون غالباً حدود التوجيه، وطبقة **نواة (Core)** سريعة جداً تربط كتل التوزيع ببعضها وبمركز البيانات والإنترنت دون Policies ثقيلة. **طبقتان (Two-tier) أو النواة المنهارة (Collapsed core)**: تُدمج النواة والتوزيع في زوج واحد من الـ Switches، وهذا يناسب حرماً متوسطاً أو مبنى واحداً ويوفر الكلفة. **Spine-leaf** معمارية مراكز البيانات: كل Switch **Leaf** (تتصل به الـ Servers) يتصل بكل Switch **Spine**، ولا تتصل Leaf بـ Leaf ولا Spine بـ Spine، فيكون بين أي اثنين من الـ Servers موصولين بـ Leaf Switches مختلفة عددٌ ثابت من الـ Hops (Leaf ثم Spine ثم Leaf)، وتتوزع الحركة على كل المسارات المتساوية (ECMP). وتلائم هذه المعمارية الحركة **الشرقية الغربية (East-West)** بين الـ Servers التي صارت أكبر من الحركة **الشمالية الجنوبية (North-South)** نحو المستخدمين. **WAN** تربط المواقع المتباعدة جغرافياً عبر مزودين: خطوط خاصة، وMPLS، وإنترنت مع VPN، وSD-WAN، بطوبولوجيات نجمية (Hub-and-spoke) أو شبكية كاملة أو جزئية، وبمواقع وحيدة الاتصال (Single-homed) أو مزدوجة (Dual-homed). أما **SOHO** فشبكة مكتب صغير أو منزل: جهاز واحد غالباً يجمع الـ Router والـ Switch والـ Access Point والـ Firewall وDHCP Server. **المحلي مقابل السحابي (On-premises vs cloud)**: في المحلي تملك المؤسسة الـ Hardware وتديره في مبناها، وفي السحابة تستأجر الموارد من مزود بنماذج خدمة **IaaS** و**PaaS** و**SaaS**، وبنماذج نشر عامة أو خاصة أو هجينة أو مجتمعية كما يعرّفها NIST في SP 800-145.

```mermaid
flowchart TB
    subgraph T3["Three-tier campus"]
        C1["Core 1"] --- C2["Core 2"]
        C1 --- D1["Dist 1"]
        C2 --- D2["Dist 2"]
        D1 --- A1["Access 1"]
        D2 --- A1
    end
    subgraph SL["Spine-leaf data center"]
        S1["Spine 1"] --- L1["Leaf 1"]
        S1 --- L2["Leaf 2"]
        S2["Spine 2"] --- L1
        S2 --- L2
    end
```

#### مثال عملي

**حساب نسبة الاشتراك الزائد (Oversubscription) في Spine-leaf.** لدينا Leaf Switch فيه 48 Port بسرعة 25 جيجابت نحو الـ Servers، و6 Ports صاعدة بسرعة 100 جيجابت نحو ستة Spine Switches:

- السعة نحو الـ Servers: 48 × 25 = 1200 جيجابت.
- السعة الصاعدة: 6 × 100 = 600 جيجابت.
- النسبة: 1200 ÷ 600 = **2:1**، أي لو أرسلت كل الـ Servers بأقصى سرعة نحو Servers في Leaf آخر في اللحظة نفسها فلن يتسع لها إلا نصف الطلب. هذه نسبة مقبولة في كثير من مراكز البيانات، أما لتطبيقات التخزين الحساسة فيُصمم أحياناً بنسبة 1:1.

ولأن كل Leaf متصل بكل Spine، فإضافة Spine سابع ترفع السعة الصاعدة لكل Leaf بمقدار 100 جيجابت دون إعادة تصميم، وإضافة Leaf جديد تحتاج إلى Port واحد في كل Spine. أي إن **عدد الـ Ports في الـ Spine يحدد أقصى عدد من الـ Leaf Switches** في هذا التصميم البسيط.

**اختيار المعمارية لثلاثة عملاء:**

| العميل | المعطيات | التصميم الأنسب | السبب |
|---|---|---|---|
| عيادة فيها 8 موظفين | خط إنترنت واحد، لا Servers محلية | SOHO | جهاز واحد يكفي ويسهل إدارته |
| شركة في مبنى من 4 طوابق | 400 مستخدم، غرفة Servers صغيرة | طبقتان (نواة منهارة) | لا حاجة لنواة مستقلة، وزوج التوزيع يوفر التكرار |
| Campus من 12 مبنى | آلاف المستخدمين ومركز بيانات | ثلاث طبقات للحرم وSpine-leaf لمركز البيانات | النواة المستقلة تربط كتل المباني وتسهل التوسع |

#### الأخطاء الشائعة

- **وصل Leaf بـ Leaf أو Spine بـ Spine** «لزيادة التكرار»، فتنكسر قاعدة الـ Hops الثابتة وتظهر مسارات غير متساوية.
- **وضع Policies ثقيلة في النواة** مثل قوائم تحكم طويلة أو فحص عميق، والنواة يجب أن تبقى سريعة وبسيطة.
- **الخلط بين IDS وIPS**: الأول يراقب نسخة وينبه، والثاني يقف في المسار ويمنع.
- **حساب ميزانية PoE بقدرة الـ Port فقط**: وجود 48 Port في الـ Switch لا يعني أنه يغذي 48 جهازاً بـ 30 واط إذا كانت ميزانيته الكلية أصغر.
- **افتراض أن «السحابة» تعني نقل كل المسؤولية**: في IaaS يبقى نظام التشغيل والتطبيقات وإعدادات الـ VLAN مسؤولية العميل.

#### استكشاف الأعطال

- **هاتف IP أو Access Point لا يعمل وأضواؤه مطفأة:** افحص `show power inline` على الـ Switch، فقد تكون الميزانية نفدت أو الجهاز يحتاج فئة أعلى من المتاح.
- **بطء بين Servers في مركز البيانات:** قارن الاستخدام على الـ Links الصاعدة لكل Leaf. إن كان Link واحد مزدحماً والباقي فارغاً فتحقق من توزيع ECMP.
- **عطل في الـ Distribution Layer يعزل مبنى كاملاً:** هذا علامة على تصميم بلا تكرار، فكل Access Switch يجب أن يتصل باثنين من الـ Distribution Switches.
- **جهاز لا يحصل على خدمة رغم صحة الشبكة:** حدد دوره أولاً: هل الخلل في الطرف أم في الـ Server أم في الـ Firewall الذي يقف بينهما؟ معرفة الأدوار تختصر عزل العطل.

#### نقاط مهمة للامتحان

هذه النقاط مهمة **لمقابلات العمل وللتصميم**، لا لامتحان v2.0 مباشرة:

- PoE: 802.3af = 15.4 واط عند الـ Switch، و802.3at = 30 واط، و802.3bt حتى 60 و90 واط.
- ثلاث طبقات: وصول وتوزيع ونواة، وطبقتان تدمج النواة والتوزيع (Collapsed core).
- Spine-leaf: كل Leaf بكل Spine، ولا Links أفقية، وعدد Hops ثابت، ومناسبة للحركة الشرقية الغربية.
- يقف IPS في المسار ويمنع، ويبقى IDS خارج المسار وينبه، ويضيف NGFW وعي التطبيقات والمستخدمين.
- نماذج الخدمة السحابية: IaaS وPaaS وSaaS، ونماذج النشر: عامة وخاصة وهجينة ومجتمعية.

#### أسئلة مراجعة

1. شركة لها مبنى واحد فيه 300 مستخدم، وتريد تكراراً في التوزيع دون شراء Core Switches مستقلة. أي معمارية تختار؟
   <details><summary>الإجابة</summary>معمارية الطبقتين (النواة المنهارة): زوج Switches يجمع دور النواة والتوزيع، وتتصل به الـ Access Switches بـ Links مزدوجة، فيتحقق التكرار دون طبقة ثالثة لا يحتاجها مبنى واحد.</details>
2. لدينا Leaf Switch فيه 32 Port بسرعة 10 جيجابت و4 Ports صاعدة بسرعة 40 جيجابت. ما نسبة الاشتراك الزائد؟
   <details><summary>الإجابة</summary>السعة نحو الـ Servers 320 جيجابت، والسعة الصاعدة 160 جيجابت، فالنسبة 2:1.</details>
3. لديك Access Point يتطلب 25 واط عند الجهاز. هل يكفيه Port 802.3af؟
   <details><summary>الإجابة</summary>لا. 802.3af يضمن 12.95 واط فقط عند الجهاز. تحتاج إلى 802.3at (PoE+) الذي يضمن 25.5 واط، أو أعلى.</details>
4. ما الفرق في موقع الجهاز وسلوكه بين IDS وIPS؟
   <details><summary>الإجابة</summary>IDS يستقبل نسخة من الحركة (مثلاً عبر SPAN) فلا يؤثر في مرورها، ويكتفي بالتنبيه. IPS يقف في مسار الحركة نفسه فيستطيع إسقاط الـ Packets الضارة، لكنه يصبح نقطة يجب أن تكون سريعة وموثوقة لأن تعطله يؤثر في الحركة.</details>
5. لماذا لا تُوصل الـ Spine Switches ببعضها في تصميم Spine-leaf التقليدي؟
   <details><summary>الإجابة</summary>لأن كل حركة بين اثنين من الـ Servers تمر بـ Leaf ثم Spine ثم Leaf، فلا حاجة إلى Link بين الـ Spines. إضافته تكسر تماثل المسارات وتعقد التوجيه دون فائدة، والتكرار يتحقق أصلاً بوجود عدة Spines متصلة بكل Leaf.</details>
6. مؤسسة تستأجر VMs من مزود وتثبت عليها نظام التشغيل وتطبيقاتها. ما نموذج الخدمة، وما الذي يبقى مسؤوليتها؟
   <details><summary>الإجابة</summary>IaaS. يتولى المزود الـ Hardware والمشرف (Hypervisor) والشبكة الفيزيائية، وتبقى على المؤسسة أنظمة التشغيل وتحديثاتها والتطبيقات والبيانات وقواعد الـ VLAN والـ Firewalls الافتراضية.</details>

#### اللابات وبنك الأسئلة

الأقسام المقابلة المراجَعة في كتاب v1.1: [1.1.a](../ccna-200-301-v1.1/01-network-fundamentals.md#topic-1.1.a) و[1.1.c](../ccna-200-301-v1.1/01-network-fundamentals.md#topic-1.1.c) و[1.1.h](../ccna-200-301-v1.1/01-network-fundamentals.md#topic-1.1.h) و[1.2.a](../ccna-200-301-v1.1/01-network-fundamentals.md#topic-1.2.a) و[1.2.c](../ccna-200-301-v1.1/01-network-fundamentals.md#topic-1.2.c) و[1.2.f](../ccna-200-301-v1.1/01-network-fundamentals.md#topic-1.2.f).

- [Lab 01-04: SOHO and two-tier campus roles](../../../ccna/01-network-fundamentals/labs/ccna-lab-01-04-soho-two-tier-campus-roles/README.md) — المستوى الأساسي.
- [Lab 01-06: Three-tier WAN, NGFW, IPS and media](../../../ccna/01-network-fundamentals/labs/ccna-lab-01-06-three-tier-wan-ngfw-ips-media/README.md) — المستوى المتوسط.
- [Lab 01-07: Spine-leaf, containers and hybrid cloud](../../../ccna/01-network-fundamentals/labs/ccna-lab-01-07-spine-leaf-containers-hybrid-cloud/README.md) — المستوى المتوسط.
- [Lab 01-08: Architecture ticket set](../../../ccna/01-network-fundamentals/labs/ccna-lab-01-08-architecture-ticket-set/README.md) — المستوى المتقدم.
- بنك أسئلة v1.1: [1.1.a](../../../questions/ccna-200-301-v1.1/1.1.a.yaml) و[1.2.c](../../../questions/ccna-200-301-v1.1/1.2.c.yaml). والوحدة النظرية: [أساسيات الشبكات](../../../ccna/01-network-fundamentals/README.md).
- في هذا الكتاب: [1.2 المشرفات والـ Containers](01-infrastructure-and-connectivity.md#topic-1.2) و[2.2.a الـ Ports المتصلة بالأطراف وPoE](02-switching-and-access.md#topic-2.2.a) و[2.2.e الأجهزة الشبكية](02-switching-and-access.md#topic-2.2.e).

<a id="legacy-tcp-udp-ipv6-address-types"></a>
### L1.2 — مقارنة TCP وUDP وعناوين IPv6 من نوعي Anycast وMulticast (TCP vs UDP, IPv6 anycast and multicast)

#### الشرح

> **من المنهج السابق:** في CCNA 200-301 v1.1 كان الهدف 1.5 «مقارنة TCP وUDP» هدفاً مستقلاً، وكان الهدف 1.9 «وصف أنواع عناوين IPv6» يضم Anycast (1.9.b) وMulticast (1.9.c). في v2.0 حُذف الهدف 1.5، ونص الهدف 1.4 الجديد يحصر الأنواع في Unicast وModified EUI-64، فلم يعد Anycast ولا Multicast مذكورين.

**TCP وUDP.** كلاهما بروتوكول في **طبقة النقل (Transport layer)** يضيف **أرقام الـ Ports** ليحدد أي تطبيق على الجهاز يستقبل البيانات. الفرق في الضمانات. **TCP (Transmission Control Protocol)** **موجه بالاتصال (Connection-oriented)**: يبدأ بـ Handshake ثلاثية (SYN ثم SYN-ACK ثم ACK)، ويرقم البايتات **بأرقام تسلسل (Sequence numbers)**، ويؤكد الاستلام **بالإقرارات (Acknowledgments)**، ويعيد إرسال ما فُقد، ويرتب ما وصل بغير ترتيبه، ويتحكم في التدفق **بالنافذة المنزلقة (Sliding window)** فلا يُغرق المستقبل، ويتحكم في الازدحام فيبطئ حين يرى فقداً. ترويسته 20 بايتاً على الأقل وقد تصل إلى 60 مع الخيارات. ويُنهي الاتصال بتبادل FIN. أما **UDP (User Datagram Protocol)** فهو **بلا اتصال (Connectionless)**: يرسل كل وحدة بيانات مستقلة دون Handshake ولا إقرار ولا إعادة إرسال ولا ترتيب، وترويسته 8 بايتات فقط (الـ Source Port، والـ Destination Port، والطول، والمجموع التحققي). لذلك يناسب ما يفضل السرعة على الكمال، مثل الصوت والفيديو الحي، أو ما هو استعلام قصير بطلب واحد ورد واحد، مثل DNS وDHCP وSNMP، أو ما يعالج الموثوقية بنفسه في طبقة التطبيق.

| الخاصية | TCP | UDP |
|---|---|---|
| الاتصال | Handshake ثلاثية قبل البيانات | لا يوجد |
| الموثوقية | إقرارات وإعادة إرسال | لا يوجد |
| الترتيب | أرقام تسلسل | لا يوجد |
| التحكم في التدفق | نافذة منزلقة | لا يوجد |
| حجم الـ Header | 20–60 بايتاً | 8 بايتات |
| أمثلة | HTTP/HTTPS 80/443، SSH 22، Telnet 23، FTP 20/21، SMTP 25، BGP 179 | DHCP 67/68، TFTP 69، NTP 123، SNMP 161/162، Syslog 514 |
| يستخدم الاثنين | DNS 53 (UDP للاستعلامات العادية، وTCP للردود الكبيرة ونقل المناطق أو Zone transfer) | |

ونطاقات الـ Ports: **المعروفة (Well-known)** من 0 إلى 1023، و**المسجلة (Registered)** من 1024 إلى 49151، و**الديناميكية أو المؤقتة (Dynamic/Ephemeral)** من 49152 إلى 65535 حسب IANA، وإن كانت أنظمة التشغيل تستخدم نطاقات مؤقتة مختلفة أحياناً.

**عنوان Anycast في IPv6.** عنوان **Unicast** عادي يُعيَّن على **أكثر من Interface** في أجهزة مختلفة، فتُوجَّه الـ Packet إلى **أقرب** واحدة منها حسب الـ Metric في التوجيه. لا يوجد Prefix خاص بـ Anycast، فهو يُؤخذ من فضاء Unicast ولا يمكن تمييزه بالنظر إليه. يُستخدم لتوزيع الخدمات وتقليل زمن الوصول، وأشهر مثال الـ Root DNS Servers التي تعمل بعناوين Anycast من مواقع كثيرة حول العالم. وعلى IOS يُعلَن العنوان بكلمة `anycast` في نهاية الأمر حتى لا يدخل في **كشف العناوين المكررة (DAD)**. ويعرّف RFC 4291 عنوان **Subnet-Router anycast**: الـ Prefix وبعده Interface ID كله أصفار، ويجب أن يستجيب له كل Router على تلك الشبكة.

**عناوين Multicast في IPv6.** عنوان يمثل **مجموعة** من الـ Interfaces، والـ Packet المرسلة إليه تصل إلى كل أعضاء المجموعة. يبدأ كل عنوان Multicast بالـ Prefix **ff00::/8**، والخانة الرابعة (Scope) تحدد النطاق: 1 للـ Interface، و2 للـ Link المحلي، و5 للموقع، و8 للمؤسسة، وe للنطاق العالمي. ولا يوجد **Broadcast** في IPv6 أصلاً، فكل ما كان بثاً في IPv4 صار Multicast.

| العنوان | المعنى |
|---|---|
| ff02::1 | كل العقد على الـ Link |
| ff02::2 | كل الـ Routers على الـ Link |
| ff02::5 و ff02::6 | كل OSPFv3 Routers، والـ Routers المعيّنة DR/BDR |
| ff02::9 | كل RIPng Routers |
| ff02::a | كل EIGRP Routers في IPv6 |
| ff02::1:2 | كل DHCPv6 Relay Agents والـ DHCPv6 Servers على الـ Link |
| ff02::1:ffXX:XXXX | عنوان **العقدة الملتمسة (Solicited-node)**: الـ Prefix ff02::1:ff00:0/104 وبعده آخر 24 بتاً من العنوان |

عنوان العقدة الملتمسة هو ما يحل محل ARP في IPv6: حين يريد جهاز معرفة عنوان MAC لـ Neighbor، يرسل **التماس Neighbor (Neighbor Solicitation)** إلى عنوان العقدة الملتمسة للهدف، فلا يزعج إلا الأجهزة التي تشترك في آخر 24 بتاً. وعلى Ethernet يُشتق الـ Multicast MAC Address من الـ Prefix **33:33** وبعده آخر 32 بتاً من الـ IPv6 Multicast Address.

#### مثال عملي

**اشتقاق عنوان العقدة الملتمسة.** للعنوان `2001:db8:acad:1::1:2a3b`:

1. آخر 24 بتاً هي آخر ست خانات ست عشرية: `01:2a3b` (أي `1:2a3b` مع صفر بادئ).
2. نضعها بعد `ff02::1:ff`: النتيجة **`ff02::1:ff01:2a3b`**.
3. الـ Multicast MAC Address هو `33:33` ثم آخر 32 بتاً من `ff02::1:ff01:2a3b` وهي `ff01:2a3b`، أي **`33:33:ff:01:2a:3b`**.

**إعداد Anycast على جهازي Router.** جهازا Router في موقعين يقدمان خدمة على العنوان نفسه:

```text
R1(config)# ipv6 unicast-routing
R1(config)# interface Loopback10
R1(config-if)# ipv6 address 2001:db8:ffff::53/128 anycast

R2(config)# ipv6 unicast-routing
R2(config)# interface Loopback10
R2(config-if)# ipv6 address 2001:db8:ffff::53/128 anycast
```

بعد إعلان `2001:db8:ffff::53/128` في OSPFv3 من جهازي الـ Router، يصل كل Client إلى الأقرب منهما بحسب الكلفة، وإن سقط أحدهما يختفي إعلانه فتذهب الـ Clients تلقائياً إلى الآخر.

**التحقق من مجموعات Multicast على Interface** (مخرجات تمثيلية مختصرة):

```text
R1# show ipv6 interface GigabitEthernet0/0
GigabitEthernet0/0 is up, line protocol is up
  IPv6 is enabled, link-local address is FE80::1
  Global unicast address(es):
    2001:DB8:ACAD:1::1, subnet is 2001:DB8:ACAD:1::/64
  Joined group address(es):
    FF02::1
    FF02::2
    FF02::5
    FF02::1:FF00:1
```

لاحظ انضمام الـ Router إلى ff02::2 لأنه Router، وإلى ff02::5 لأنه يشغل OSPFv3، وإلى عنوان عقدة ملتمسة واحد يغطي `::1` و`fe80::1` لأنهما يشتركان في آخر 24 بتاً.

#### الأخطاء الشائعة

- **الظن أن UDP «غير موثوق» يعني أنه سيئ**: هو اختيار مقصود لتطبيقات لا تحتمل تأخير إعادة الإرسال.
- **حجب TCP 53 كلياً** بحجة أن DNS يعمل على UDP، فتفشل الردود الكبيرة ونقل المناطق (Zone transfer).
- **البحث عن Prefix خاص بـ Anycast** في IPv6، ولا وجود له.
- **نسيان كلمة `anycast`** فيكتشف DAD أن العنوان مكرر ويضع أحد العنوانين في حالة DUPLICATE.
- **القول إن IPv6 فيه Broadcast**: لا يوجد، وكل وظيفة Broadcast صارت Multicast.

#### استكشاف الأعطال

- **اتصال TCP لا يبدأ:** التقط الـ Packets. وجود SYN بلا رد يعني أن الـ Packet لا تصل أو أن ردها لا يعود (Firewall أو توجيه)، ووجود SYN يقابله RST يعني أن الـ Host وصل لكن لا خدمة تستمع على الـ Port.
- **بطء في نقل ملف كبير عبر TCP:** ابحث عن إعادة إرسال كثيرة في الالتقاط، فهي علامة فقد Packets على الطريق أو مشكلة MTU.
- **IPv6 Neighbor لا يُكتشف:** تحقق من أن الـ Interface منضمة إلى عنوان العقدة الملتمسة المطلوب، ومن أن قوائم التحكم لا تحجب رسائل ICMPv6 من نوع NS وNA.
- **OSPFv3 لا يكوّن Adjacency:** تحقق من انضمام الـ Interface إلى ff02::5 بـ `show ipv6 interface`.

#### نقاط مهمة للامتحان

هذه النقاط مهمة **للمقابلات ولامتحانات المستوى الأعلى**، لا لامتحان v2.0 مباشرة:

- الـ TCP Header من 20 إلى 60 بايتاً، والـ UDP Header 8 بايتات، وTCP يبدأ بـ Handshake من SYN وSYN-ACK وACK.
- يعمل DNS على UDP 53 للاستعلامات وعلى TCP 53 للردود الكبيرة ونقل المناطق (Zone transfer)، وDHCP على UDP 67/68، وTFTP على UDP 69.
- عنوان Anycast في IPv6 هو عنوان Unicast على عدة Interfaces بلا Prefix خاص، ويوجَّه إلى الأقرب.
- عناوين Multicast في IPv6 تبدأ بـ ff00::/8: العنوان ff02::1 لكل العقد، والعنوان ff02::2 لكل الـ Routers، والعنوان ff02::1:ffXX:XXXX هو عنوان العقدة الملتمسة.
- الـ Multicast MAC Address في IPv6 يبدأ بـ 33:33 وبعده آخر 32 بتاً من العنوان.

#### أسئلة مراجعة

1. تطبيق اتصالات صوتية يفقد 0.5% من الـ Packets. لماذا لا يُنصح بتحويله إلى TCP لحل المشكلة؟
   <details><summary>الإجابة</summary>لأن TCP سيعيد إرسال الـ Packets المفقودة وينتظر ترتيبها، فيزيد التأخير والتذبذب، والـ Packet الصوتية التي تصل متأخرة لا قيمة لها. الأفضل معالجة سبب الفقد أو استخدام QoS، مع بقاء الصوت على UDP.</details>
2. ما عنوان العقدة الملتمسة للعنوان `2001:db8::abcd:12:3456`؟
   <details><summary>الإجابة</summary>آخر 24 بتاً هي `12:3456`، فالعنوان `ff02::1:ff12:3456`، والـ Multicast MAC Address المقابل له `33:33:ff:12:34:56`.</details>
3. مهندس أعطى عنوان IPv6 نفسه لـ Interface في كل من جهازي Router دون كلمة `anycast`. ماذا تتوقع؟
   <details><summary>الإجابة</summary>إذا كانت الـ Interfaces الاثنتان على الـ Link نفسه، فسيكتشف DAD أن العنوان مكرر وتبقى إحداهما بحالة DUPLICATE فلا تستخدم العنوان. وإن كانتا في موقعين مختلفين فقد يعمل التوجيه، لكن الطريقة الصحيحة إعلانه Anycast صراحة.</details>
4. ما وظيفة العنوان ff02::2، ومتى ترسل إليه الأجهزة؟
   <details><summary>الإجابة</summary>هو عنوان كل الـ Routers على الـ Link. ترسل إليه الأجهزة رسالة التماس الـ Router (Router Solicitation) عند تشغيلها لتطلب إعلان الـ Router (RA) فوراً دون انتظار الإعلان الدوري.</details>
5. جهاز يرسل SYN إلى Server على الـ Port 443 ويتلقى RST فوراً. ماذا تستنتج؟
   <details><summary>الإجابة</summary>الـ Packet وصلت إلى الـ Server والمسار يعمل، لكن لا خدمة تستمع على الـ Port 443، أو أن جهازاً في الطريق يرد بـ RST نيابة عنه. المشكلة في الخدمة لا في التوجيه.</details>
6. لماذا تعد عناوين العقدة الملتمسة أكفأ من ARP Broadcast؟
   <details><summary>الإجابة</summary>لأن ARP Broadcast يصل إلى كل أجهزة الشبكة ويجبرها كلها على معالجته، أما رسالة NS إلى عنوان العقدة الملتمسة فلا تعالجها إلا الأجهزة المنضمة إلى تلك المجموعة، أي التي تشترك في آخر 24 بتاً، وتستطيع بطاقات الشبكة والـ Switches التي تدعم MLD snooping ترشيحها مبكراً.</details>

#### اللابات وبنك الأسئلة

الأقسام المقابلة المراجَعة في كتاب v1.1: [1.5](../ccna-200-301-v1.1/01-network-fundamentals.md#topic-1.5) و[1.9.b](../ccna-200-301-v1.1/01-network-fundamentals.md#topic-1.9.b) و[1.9.c](../ccna-200-301-v1.1/01-network-fundamentals.md#topic-1.9.c).

- [Lab 02-01: Encapsulation analysis](../../../ccna/02-osi-and-tcpip-models/labs/ccna-lab-02-01-encapsulation-analysis/README.md) — المستوى الأساسي، و[Lab 02-02: Transport ports and MTU](../../../ccna/02-osi-and-tcpip-models/labs/ccna-lab-02-02-transport-ports-mtu/README.md) — المتوسط، و[Lab 02-04: TCP/UDP impairment analysis](../../../ccna/02-osi-and-tcpip-models/labs/ccna-lab-02-04-tcp-udp-impairment-analysis/README.md) — المتقدم.
- [Lab 04-04: Private IPv4 and IPv6 anycast](../../../ccna/04-ipv4-and-ipv6-addressing/labs/ccna-lab-04-04-private-ipv4-and-ipv6-anycast/README.md) — الأساسي، و[Lab 04-05: EUI-64, anycast and OSPFv3](../../../ccna/04-ipv4-and-ipv6-addressing/labs/ccna-lab-04-05-eui64-derivation-anycast-ospfv3/README.md) — المتوسط، و[Lab 04-06: IPv6 multicast, anycast and EUI-64 faults](../../../ccna/04-ipv4-and-ipv6-addressing/labs/ccna-lab-04-06-ipv6-multicast-anycast-eui64-faults/README.md) — المتقدم.
- بنك أسئلة v1.1: [1.5](../../../questions/ccna-200-301-v1.1/1.5.yaml) و[1.9.b](../../../questions/ccna-200-301-v1.1/1.9.b.yaml) و[1.9.c](../../../questions/ccna-200-301-v1.1/1.9.c.yaml). والوحدتان: [نموذجا OSI وTCP/IP](../../../ccna/02-osi-and-tcpip-models/README.md) و[عنونة IPv4 وIPv6](../../../ccna/04-ipv4-and-ipv6-addressing/README.md).
- في هذا الكتاب: [1.4 عنونة IPv6](01-infrastructure-and-connectivity.md#topic-1.4) و[3.3.a OSPFv3 Adjacency](03-ip-routing.md#topic-3.3.a) و[4.7.d RA guard](04-services-and-security.md#topic-4.7.d).

<a id="legacy-switching-concepts-default-vlan-bpdu-filter"></a>
### L1.3 — مفاهيم التبديل والـ VLAN الافتراضية وBPDU filter (Switching concepts, default VLAN and BPDU filter)

#### الشرح

> **من المنهج السابق:** في CCNA 200-301 v1.1 كان الهدف 1.13 «وصف مفاهيم التبديل» يضم تعلم MAC وتقادمه (1.13.a)، وتمرير الـ Frames (1.13.b)، وغمر الـ Frames (1.13.c)، وجدول عناوين MAC (1.13.d)، وكان الهدف 2.1 يضم «الـ VLAN الافتراضية» (Default VLAN، البند 2.1.b)، وكان البند 2.5.d يذكر «BPDU filter» مع Root guard وLoop guard وBPDU guard. في v2.0 حُذف 1.13 و2.1.b كبندين، وحُذفت عبارة BPDU filter من 2.5.d.

**كيف يتعلم الـ Switch.** حين يصل Frame إلى Port، يقرأ الـ Switch **الـ Source MAC Address** ويسجله في **جدول عناوين MAC (MAC address table)**، ويسمى أيضاً جدول CAM، مع رقم الـ Port والـ VLAN. هذا هو **التعلم (Learning)**. وكل مدخل ديناميكي له **عمر (Aging)**: إن لم يُرَ Frame من هذا العنوان خلال **300 ثانية** افتراضياً يُحذف المدخل، حتى لا يبقى الجدول ممتلئاً بأجهزة غادرت أو انتقلت. وإن ظهر العنوان نفسه على Port آخر يُحدَّث المدخل فوراً إلى الـ Port الجديد.

**كيف يقرر.** بعد التعلم يقرأ الـ Switch **الـ Destination MAC Address** ويبحث عنه في الجدول ضمن الـ VLAN نفسها:

- إن وُجد على Port آخر: **يمرر (Forward)** الـ Frame إلى ذلك الـ Port وحده. هذا **تمرير الـ Frames (Frame switching)**.
- إن وُجد على **الـ Port نفسه** الذي جاء منه: **يرشحه (Filter)** أي يُسقطه، لأن الوجهة وصلها الـ Frame أصلاً.
- إن لم يُوجد (**Unknown unicast**)، أو كانت الوجهة بثاً `ffff.ffff.ffff`، أو Multicast لا يعرف الـ Switch أعضاءه: **يغمر (Flood)** الـ Frame إلى كل الـ Ports في الـ VLAN نفسها عدا الـ Port الذي جاء منه.

والغمر طبيعي في البداية، فحين يرد الجهاز الوجهة يتعلم الـ Switch عنوانه ويتوقف الغمر. لكنه يصبح مشكلة حين يستمر: جدول ممتلئ بهجوم MAC Flooding، أو **توجيه غير متماثل (Asymmetric routing)** يجعل الـ Switch يرى الحركة في اتجاه واحد فقط فلا يتعلم العنوان أبداً، أو عمر ARP في الـ Router (4 ساعات افتراضياً في IOS) أطول بكثير من عمر MAC (5 دقائق).

**طرق الـ Forwarding الداخلية.** **التخزين ثم الـ Forwarding (Store-and-forward)** يستقبل الـ Frame كاملاً ويتحقق من FCS ثم يمرره، وهو الشائع في الـ Catalyst Switches الحالية. **القطع المباشر (Cut-through)** يبدأ الـ Forwarding بعد قراءة عنوان الوجهة فيقل التأخير لكنه يمرر الـ Frames التالفة، ويُستخدم في الـ Switches الخاصة بمراكز البيانات منخفضة التأخير.

**الـ Default VLAN.** على Cisco Switch جديد كل الـ Ports أعضاء في **VLAN 1**. لا يمكن حذفها ولا إعادة تسميتها، وهي افتراضياً **الشبكة الأصلية (Native VLAN)** على Trunk Links، وتُرسل عليها بروتوكولات التحكم مثل CDP وVTP وPAgP وDTP. ولهذا تنصح ممارسات الأمان بعدم استخدام VLAN 1 للمستخدمين ولا للإدارة، وبتغيير الشبكة الأصلية إلى شبكة غير مستخدمة، ووضع الـ Ports غير المستخدمة في VLAN معزولة وإغلاقها. وفي النطاق العادي (1–1005) هناك أيضاً الشبكات 1002 إلى 1005 المحجوزة تاريخياً لـ FDDI وToken Ring، ولا يمكن حذفها.

**BPDU filter.** ميزة تمنع إرسال **وحدات BPDU** على الـ Port، ولها سلوكان مختلفان تماماً حسب طريقة تفعيلها، وهذا ما كان يُسأل عنه:

| طريقة التفعيل | الأمر | السلوك |
|---|---|---|
| عامة (Global) | `spanning-tree portfast bpdufilter default` | تنطبق على الـ Ports التي تعمل بـ PortFast فقط. يرسل الـ Port بضع BPDU عند صعوده ثم يتوقف. **إن استقبل BPDU** يفقد حالة PortFast وBPDU filter ويعود Port عادياً في STP |
| على الـ Interface | `spanning-tree bpdufilter enable` | لا يرسل الـ Port BPDU **ولا يعالج** ما يستقبله، أي كأن STP معطل على الـ Port. خطير: إن وُصل Switch أو تكونت Loop فلن يكتشفها STP |

وقارنها بـ **BPDU guard** الباقي في v2.0: هذا لا يمنع BPDU بل **يعطّل الـ Port** بحالة err-disabled فور استقبال أي BPDU. لذلك BPDU guard أداة حماية، وBPDU filter أداة تقليل حركة تحتاج إلى حذر شديد.

```mermaid
flowchart TD
    F["Frame arrives on port"] --> L["Learn source MAC and port"]
    L --> D{"Destination MAC?"}
    D -->|"Broadcast or unknown"| FL["Flood to all ports in VLAN except ingress"]
    D -->|"Known, other port"| FW["Forward to that port only"]
    D -->|"Known, same port"| FI["Filter: drop"]
```

#### مثال عملي

**قراءة جدول MAC وضبط العمر** (مخرجات تمثيلية مختصرة):

```text
SW1# show mac address-table dynamic vlan 10
          Mac Address Table
-------------------------------------------
Vlan    Mac Address       Type        Ports
----    -----------       --------    -----
  10    0050.7966.6801    DYNAMIC     Gi0/1
  10    0050.7966.6802    DYNAMIC     Gi0/2
  10    5254.0012.3456    DYNAMIC     Gi0/24
Total Mac Addresses for this criterion: 3

SW1# show mac address-table aging-time
Global Aging Time:  300
SW1# show mac address-table count vlan 10
```

العنوان `5254.0012.3456` يظهر على Gi0/24، وهو الـ Uplink، فهو جهاز خلف Switch آخر أو الـ Router. وإن رأيت عشرات العناوين على Port واحد يُفترض أنه لحاسوب واحد، فهناك Switch غير مُدار أو مشرف (Hypervisor) أو هجوم.

**تجهيز الـ Switch بعيداً عن VLAN 1:**

```text
SW1(config)# vlan 999
SW1(config-vlan)# name UNUSED
SW1(config)# interface range GigabitEthernet0/10 - 20
SW1(config-if-range)# switchport mode access
SW1(config-if-range)# switchport access vlan 999
SW1(config-if-range)# shutdown
SW1(config)# interface GigabitEthernet0/24
SW1(config-if)# switchport mode trunk
SW1(config-if)# switchport trunk native vlan 998
SW1(config-if)# switchport trunk allowed vlan 10,20,30,998
```

**BPDU filter عام مع PortFast** على الـ Ports المتصلة بالأطراف، مع BPDU guard للحماية:

```text
SW1(config)# spanning-tree portfast default
SW1(config)# spanning-tree portfast bpdufilter default
SW1(config)# spanning-tree portfast bpduguard default
SW1# show spanning-tree summary | include filter|guard
```

في الإصدارات الأحدث من IOS وIOS XE تُكتب هذه الأوامر بكلمة `edge` أيضاً، مثل `spanning-tree portfast edge default` و`spanning-tree portfast edge bpdufilter default`، حسب الإصدار. مع الصيغة العامة، إن استقبل Port مفعّل عليه PortFast وحدة BPDU لأن أحدهم وصل Switch، فإن BPDU guard يعطّله أو يعود الـ Port إلى العمل كـ Port عادي في STP، فلا تنشأ Loop. أما `spanning-tree bpdufilter enable` على الـ Interface فيُخفي الـ Switch المتصل عن STP تماماً.

#### الأخطاء الشائعة

- **ظن أن الغمر يعني عطلاً** في كل الأحوال، وهو طبيعي للـ Broadcast وللعناوين المجهولة لأول مرة.
- **ترك المستخدمين والإدارة في VLAN 1**، فيصل أي جهاز متصل بـ Port افتراضي إلى شبكة الإدارة.
- **تغيير الشبكة الأصلية على طرف واحد من الـ Trunk**، فيظهر تحذير CDP بعدم تطابقها وتتسرب الحركة بين الشبكتين.
- **تفعيل `bpdufilter enable` على Interface** «لإسكات» رسائل STP، فتُفتح Loop لاحقاً حين يُوصل Switch.
- **الخلط بين BPDU filter وBPDU guard**: الأول يمنع الإرسال، والثاني يعطّل الـ Port.

#### استكشاف الأعطال

- **حركة مغمورة باستمرار:** قارن `show mac address-table count` بالسعة القصوى، وابحث عن عنوان الوجهة في الجدول. إن لم يظهر أبداً فابحث عن توجيه غير متماثل أو عمر ARP أطول من عمر MAC.
- **رسالة MAC flapping في السجل** (`%SW_MATM-4-MACFLAP_NOTIF` على كثير من المنصات): عنوان يتنقل بين اثنين من الـ Ports، وهذا علامة Loop أو جهاز باثنين من الـ Interfaces في الشبكة نفسها.
- **عاصفة Broadcast بعد توصيل Switch صغير:** افحص `show running-config | include bpdufilter`، وPort عليه BPDU filter على الـ Interface هو المشتبه الأول.
- **جهاز في VLAN خاطئة:** `show interfaces status` و`show vlan brief` يبينان أن الـ Port ما زال في VLAN 1 الافتراضية.

#### نقاط مهمة للامتحان

هذه النقاط مهمة **للمقابلات ولامتحان ENCOR**، وأساس ضمني لـ 2.4 و2.5 و4.7 في v2.0:

- الـ Switch يتعلم من **الـ Source MAC** ويقرر حسب **الـ Destination MAC**، والعمر الافتراضي 300 ثانية.
- الغمر للـ Broadcast والعناوين المجهولة والـ Multicast غير المعروف، إلى كل الـ Ports في الـ VLAN عدا الـ Port الذي دخل منه.
- لا يمكن حذف VLAN 1، وهي الافتراضية لكل الـ Ports والشبكة الأصلية افتراضياً.
- الـ Global BPDU filter ينطبق على الـ PortFast Ports ويُلغى عند استقبال BPDU، أما على الـ Interface فيتجاهل BPDU كلياً.
- يعطّل BPDU guard الـ Port (err-disabled) عند استقبال BPDU.

#### أسئلة مراجعة

1. حاسوب A يرسل Frame إلى حاسوب B لأول مرة، وجدول الـ Switch فارغ. ماذا يفعل الـ Switch؟ وماذا يحدث حين يرد B؟
   <details><summary>الإجابة</summary>يتعلم عنوان A ومنفذه، ولا يجد B فيغمر الـ Frame إلى كل الـ Ports في الـ VLAN عدا الـ Port المتصل بـ A. حين يرد B يتعلم عنوانه ومنفذه، ويجد A في الجدول فيمرر الرد إلى الـ Port المتصل بـ A وحده.</details>
2. لماذا قد يستمر غمر الحركة نحو Server معين رغم أنه يعمل ويرد؟
   <details><summary>الإجابة</summary>لأن ردوده قد تعود من مسار آخر لا يمر بهذا الـ Switch (توجيه غير متماثل)، فلا يتعلم الـ Switch عنوانه أبداً أو ينتهي عمره بعد 300 ثانية بينما يحتفظ الـ Router بمدخل ARP لمدة أطول، فيستمر الإرسال إلى عنوان مجهول.</details>
3. وُصل Switch آخر باثنين من الـ Links إلى Port عليه `spanning-tree bpdufilter enable`. ماذا يحدث؟
   <details><summary>الإجابة</summary>لا يرسل الـ Port BPDU ولا يعالج ما يصله، فلا يكتشف STP أي Loop ولا يحجب أي Port، فتنشأ Loop وعاصفة Broadcast. لو كان BPDU filter عاماً لعاد الـ Port إلى العمل العادي في STP، ولو كان BPDU guard مفعلاً لتعطل الـ Port.</details>
4. لماذا يُنصح بتغيير الشبكة الأصلية على Trunk Links بعيداً عن VLAN 1؟
   <details><summary>الإجابة</summary>لأن VLAN 1 هي الافتراضية لكل الـ Ports وعليها بروتوكولات التحكم، وتركها شبكة أصلية Untagged يسهل هجمات القفز بين الـ VLANs بالـ Tag المزدوج. استخدام شبكة أصلية غير مستخدمة يقلل هذا الخطر.</details>
5. ما الفرق بين الترشيح (Filtering) والغمر (Flooding) في قرار الـ Switch؟
   <details><summary>الإجابة</summary>الترشيح إسقاط الـ Frame لأن الوجهة معروفة على الـ Port نفسه الذي جاء منه. الغمر إرسال الـ Frame إلى كل الـ Ports في الـ VLAN عدا الـ Port الذي دخل منه لأن الوجهة Broadcast أو مجهولة.</details>
6. مهندس يريد تقليل BPDU على الـ Ports المتصلة بالحواسيب دون أن يخسر الحماية من توصيل Switch. ما الإعداد المناسب؟
   <details><summary>الإجابة</summary>`spanning-tree portfast default` مع `spanning-tree portfast bpdufilter default` ومعهما `spanning-tree portfast bpduguard default`. الصيغة العامة تتوقف عن الإرسال بعد الصعود، وإن وصلت BPDU لأن أحدهم وصل Switch فلا تنشأ Loop: إما يعطّل BPDU guard الـ Port، أو يعود الـ Port إلى العمل كـ Port عادي في STP. ولا تجمع على **الـ Interface نفسها** بين `spanning-tree bpdufilter enable` وBPDU guard، لأن الفلتر على الـ Interface يتقدم فلا يرى BPDU guard أي BPDU.</details>

#### اللابات وبنك الأسئلة

الأقسام المقابلة المراجَعة في كتاب v1.1: [1.13.a](../ccna-200-301-v1.1/01-network-fundamentals.md#topic-1.13.a) و[1.13.b](../ccna-200-301-v1.1/01-network-fundamentals.md#topic-1.13.b) و[1.13.c](../ccna-200-301-v1.1/01-network-fundamentals.md#topic-1.13.c) و[1.13.d](../ccna-200-301-v1.1/01-network-fundamentals.md#topic-1.13.d) و[2.1.b](../ccna-200-301-v1.1/02-network-access.md#topic-2.1.b) و[2.5.d](../ccna-200-301-v1.1/02-network-access.md#topic-2.5.d).

- [Lab 03-01: MAC learning and port security](../../../ccna/03-ethernet-and-switching/labs/ccna-lab-03-01-mac-learning-port-security/README.md) — الأساسي، و[Lab 03-02: Interface tuning and storm control](../../../ccna/03-ethernet-and-switching/labs/ccna-lab-03-02-interface-tuning-storm-control/README.md) — المتوسط، و[Lab 03-04: Unknown unicast flooding analysis](../../../ccna/03-ethernet-and-switching/labs/ccna-lab-03-04-unknown-unicast-flooding-analysis/README.md) — المتقدم.
- [Lab 06-04: Default VLAN migration](../../../ccna/06-vlans-and-trunking/labs/ccna-lab-06-04-default-vlan-migration/README.md) — الأساسي، و[Lab 06-05: VLAN 1 cutover fault hunt](../../../ccna/06-vlans-and-trunking/labs/ccna-lab-06-05-vlan1-cutover-fault-hunt/README.md) — المتقدم.
- [حالة عطل TS-NET-004: Loop بسبب BPDU filter](../../../troubleshooting/network/TS-NET-004-stp-loop-bpdufilter/README.md).
- بنك أسئلة v1.1: [1.13.a](../../../questions/ccna-200-301-v1.1/1.13.a.yaml) و[1.13.c](../../../questions/ccna-200-301-v1.1/1.13.c.yaml) و[2.1.b](../../../questions/ccna-200-301-v1.1/2.1.b.yaml) و[2.5.d](../../../questions/ccna-200-301-v1.1/2.5.d.yaml). والوحدة: [Ethernet والتبديل](../../../ccna/03-ethernet-and-switching/README.md).
- في هذا الكتاب: [2.4 استكشاف الأعطال](02-switching-and-access.md#topic-2.4) و[2.5.d الحمايات الباقية](02-switching-and-access.md#topic-2.5.d) و[4.7.c Storm control](04-services-and-security.md#topic-4.7.c) و[4.7.e Port security](04-services-and-security.md#topic-4.7.e).

<a id="legacy-vrf-lite-glbp"></a>
### L1.4 — افتراضية الطبقة الثالثة: VRF-lite وبروتوكول GLBP (Layer 3 virtualization: VRF-lite and GLBP)

#### الشرح

> **من المنهج السابق:** في CCNA 200-301 v1.1 كان الهدف 1.12 «شرح أساسيات الافتراضية (افتراضية الـ Servers، والـ Containers، وVRFs)»، وكان الهدف 3.5 «وصف غرض بروتوكولات التكرار في الـ Hop الأولى ووظائفها ومفاهيمها» عاماً لكل بروتوكولات FHRP. في v2.0 بقي الهدف 1.2 عن المشرفات والـ VMs والـ Containers **وحُذفت VRFs** منه، وصار الهدف 3.4 «تفسير الحالة التشغيلية لـ HSRP وVRRP» بالاسم، فلم يعد **GLBP** مذكوراً. يجمع هذا القسم الموضوعين لأنهما وجهان لفكرة واحدة: جعل Router فعلي واحد يبدو كعدة Routers منطقية، أو جعل عدة Routers تبدو كـ Gateway واحد.

**ما هو VRF؟** **توجيه وتمرير افتراضي (Virtual Routing and Forwarding — VRF)** يقسم الـ Router الواحد إلى عدة **Routing Tables مستقلة**. كل Interface (أو Interface فرعية أو SVI) تنتمي إلى VRF واحد بالضبط، والـ Packet التي تدخل من Interface في VRF معين لا تبحث إلا في جدول ذلك الـ VRF ولا تخرج إلا من الـ Interfaces التابعة له. النتيجة عزل كامل في الطبقة الثالثة، كما تعزل الـ VLANs في الطبقة الثانية. وهناك فائدتان أساسيتان: **العزل** (شبكة الإدارة منفصلة عن شبكة الإنتاج، أو شبكة الضيوف منفصلة عن الشبكة الداخلية، على الجهاز نفسه)، و**تداخل العناوين (Overlapping addresses)**، إذ يمكن لعميلين أن يستخدما 10.1.1.0/24 نفسه على Router واحد لأن كل واحد منهما في جدول مختلف. والجدول الذي لا ينتمي إلى أي VRF يسمى **الجدول العام (Global routing table)**.

**VRF-lite مقابل MPLS L3VPN.** **VRF-lite** هو استخدام VRFs على Router أو Layer 3 Switch دون MPLS، ويُنقل العزل بين الأجهزة بـ Links أو Interfaces فرعية منفصلة لكل VRF (Link لكل VRF، أو VLAN لكل VRF على Trunk). أما عند مزودي الخدمة فتُستخدم VRFs مع **MPLS** وMP-BGP لبناء **شبكات VPN من الطبقة الثالثة**، ويظهر مفهوما **مميز المسار (Route Distinguisher — RD)** الذي يجعل الـ Prefixes المتداخلة فريدة داخل BGP، و**هدف المسار (Route Target — RT)** الذي يحدد أي VRF يستورد أي مسارات. هذا الجزء من مستوى CCNP وما فوقه.

**ما هو GLBP؟** في HSRP وVRRP يمرر Router واحد فقط حركة المجموعة، والآخر ينتظر. **بروتوكول الـ Load Balancing على الـ Gateway (Gateway Load Balancing Protocol — GLBP)** من Cisco يحافظ على **عنوان IP افتراضي واحد** للـ Gateway لكنه يوزع الحركة على عدة Routers معاً. ينتخب أعضاء المجموعة Router واحداً ليكون **الـ Gateway الافتراضي النشط (Active Virtual Gateway — AVG)** بأعلى أولوية (ثم أعلى عنوان IP)، ويتولى الرد على طلبات ARP للعنوان الافتراضي. يعطي الـ AVG كل عضو، حتى أربعة أعضاء، **عنوان MAC افتراضياً** خاصاً به، فيصبح كل منهم **موجِّهاً افتراضياً نشطاً (Active Virtual Forwarder — AVF)**. وحين يسأل جهاز عن عنوان MAC للـ Gateway، يرد الـ AVG بعنوان MAC لأحد الـ AVFs حسب طريقة التوزيع، فتذهب حركة أجهزة مختلفة إلى Routers مختلفة مع أن كلها تستخدم الـ Gateway نفسه.

| الخاصية | HSRP | VRRP | GLBP |
|---|---|---|---|
| المالك | Cisco | معيار مفتوح (VRRPv3 في RFC 5798، وحدّثه RFC 9568 عام 2024) | Cisco |
| الأدوار | Active / Standby | Master / Backup | AVG واحد، وحتى 4 AVF |
| الـ Load Balancing داخل المجموعة | لا (يُوزع بمجموعات متعددة) | لا (بمجموعات متعددة) | نعم، داخل المجموعة الواحدة |
| عنوان Multicast | 224.0.0.2 (v1) أو 224.0.0.102 (v2)، UDP 1985 | 224.0.0.18، بروتوكول IP رقم 112 | 224.0.0.102، UDP 3222 |
| عنوان MAC الافتراضي | 0000.0c07.acXX (v1) أو 0000.0c9f.fXXX (v2) | 0000.5e00.01XX | 0007.b400.XXYY (المجموعة ثم رقم AVF) |
| الأولوية الافتراضية | 100 | 100 | 100 |
| الاستباق (Preemption) افتراضياً | معطل | مفعل | معطل لـ AVG، ومفعل لـ AVF |

**طرق التوزيع في GLBP:** **Round-robin** (الافتراضية) تعطي الـ AVF التالي بالدور لكل طلب ARP. أما **Weighted** فتعطي كل AVF نسبة من الطلبات حسب **وزنه (Weighting)**، مثلاً حسب سرعة الـ Uplink فيه. **Host-dependent** تعطي الجهاز نفسه دائماً الـ AVF نفسه، وهذا مفيد للتطبيقات التي تحتاج إلى ثبات المسار. والوزن يمكن ربطه **بتتبع كائن (Object tracking)**: إن سقط الـ Uplink في أحد الـ Routers ينخفض وزنه تحت حد أدنى فيتوقف عن العمل كـ AVF ويتولى عضو آخر عنوان MAC الخاص به.

#### مثال عملي

**VRF-lite لعزل شبكة الإدارة.** لدينا Router فرع فيه Interface للمستخدمين وInterface لشبكة الإدارة، والمطلوب ألا تُرى إحداهما من الأخرى (صيغة IOS XE الحديثة، والرسالة التي تظهر تمثيلية):

```text
R1(config)# vrf definition MGMT
R1(config-vrf)# address-family ipv4
R1(config-vrf-af)# exit-address-family
R1(config)# interface GigabitEthernet0/0/2
R1(config-if)# vrf forwarding MGMT
% Interface GigabitEthernet0/0/2 IPv4 disabled and address(es) removed due to enabling VRF MGMT
R1(config-if)# ip address 192.168.99.1 255.255.255.0
R1(config)# ip route vrf MGMT 0.0.0.0 0.0.0.0 192.168.99.254
```

التحقق (مخرجات تمثيلية مختصرة):

```text
R1# show vrf
  Name          Default RD     Protocols   Interfaces
  MGMT          <not set>      ipv4        Gi0/0/2

R1# show ip route vrf MGMT | begin Gateway
Gateway of last resort is 192.168.99.254 to network 0.0.0.0
S*    0.0.0.0/0 [1/0] via 192.168.99.254
C     192.168.99.0/24 is directly connected, GigabitEthernet0/0/2
L     192.168.99.1/32 is directly connected, GigabitEthernet0/0/2

R1# ping vrf MGMT 192.168.99.10
```

لاحظ رسالة حذف العنوان بعد `vrf forwarding`، والـ Default Route المستقل للـ VRF، و`ping vrf` لأن `ping` العادي يبحث في الجدول العام فقط. وفي الإصدارات الأقدم من IOS تُستخدم صيغة `ip vrf MGMT` و`ip vrf forwarding MGMT` لـ IPv4 فقط.

**GLBP على جهازي Router للشبكة 192.168.10.0/24:**

```text
R1(config)# interface GigabitEthernet0/1
R1(config-if)# ip address 192.168.10.2 255.255.255.0
R1(config-if)# glbp 10 ip 192.168.10.1
R1(config-if)# glbp 10 priority 110
R1(config-if)# glbp 10 preempt
R1(config-if)# glbp 10 load-balancing round-robin

R2(config)# interface GigabitEthernet0/1
R2(config-if)# ip address 192.168.10.3 255.255.255.0
R2(config-if)# glbp 10 ip 192.168.10.1
```

```text
R1# show glbp brief
Interface   Grp  Fwd Pri State    Address         Active router   Standby router
Gi0/1       10   -   110 Active   192.168.10.1    local           192.168.10.3
Gi0/1       10   1   -   Active   0007.b400.0a01  local           -
Gi0/1       10   2   -   Listen   0007.b400.0a02  192.168.10.3    -
```

(مخرجات تمثيلية.) السطر الأول دور R1 كـ AVG، والسطران التاليان AVF رقم 1 الذي يملكه R1 وAVF رقم 2 الذي يملكه R2. لاحظ أن `0a` هو رقم المجموعة 10 بالست عشري.

#### الأخطاء الشائعة

- **نسيان إعادة إدخال عنوان IP** بعد `vrf forwarding`، فتبقى الـ Interface بلا عنوان.
- **الاختبار بـ `ping` عادي** نحو عنوان داخل VRF، والصحيح `ping vrf <الاسم>`.
- **وضع Static Route في الجدول العام** وتوقع أن يستخدمه VRF.
- **ظن أن GLBP يوزع الـ Packets واحدة بواحدة**: هو يوزع **الأجهزة** عبر ردود ARP، فكل جهاز يبقى على AVF واحد حتى ينتهي مدخل ARP عنده.
- **نسيان أن استباق AVG معطل افتراضياً** فيبقى الـ Router الأضعف AVG بعد عودة الأقوى.

#### استكشاف الأعطال

- **Client في VRF لا يصل إلى Server:** افحص `show ip vrf interfaces` أو `show vrf` لتعرف أن الـ Interfaces الاثنتين في الـ VRF نفسه، ثم `show ip route vrf <الاسم>`.
- **عناوين متداخلة تسبب سلوكاً غريباً:** تأكد أن الـ Interfaces الاثنتين المتداخلتين في VRFs مختلفة، لا إحداهما في الجدول العام.
- **GLBP لا يوزع الحمل:** `show glbp` يبين طريقة التوزيع وعدد الـ AVFs. إن كانت كل الأجهزة على AVF واحد فقد تكون الطريقة host-dependent أو أن الأجهزة تأخذ عنوان MAC للـ Gateway بطريقة أخرى.
- **حالة Active على جهازي Router في GLBP أو HSRP:** غالباً رسائل Hello لا تصل بينهما بسبب VLAN خاطئة أو قائمة تحكم، كما في حالة العطل TS-NET-017 لـ HSRP.

#### نقاط مهمة للامتحان

هذه النقاط مهمة **للمقابلات وللشبكات القائمة**، وVRF منها موضوع صريح في ENCOR 350-401، أما GLBP فلم يعد مذكوراً بالاسم في ENCOR 1.2 ولا في v2.0 الذي يطلب HSRP وVRRP فقط:

- يعني VRF وجود Routing Table مستقل لكل VRF، ويسمح بتداخل العناوين، وVRF-lite بلا MPLS.
- `vrf forwarding` يحذف عنوان IP من الـ Interface، والتحقق بـ `show ip route vrf` و`ping vrf`.
- في GLBP يرد AVG واحد على ARP، ويوجد حتى 4 AVFs، ويبدأ الـ Virtual MAC بـ 0007.b400، وتُرسل الرسائل على UDP 3222 إلى 224.0.0.102.
- طرق التوزيع: round-robin (الافتراضية) وweighted وhost-dependent.
- البروتوكولان HSRP وGLBP من Cisco، أما VRRP فمعيار مفتوح باستباق مفعل افتراضياً.

#### أسئلة مراجعة

1. مزود خدمة مُدارة يريد أن يخدم عميلين يستخدم كل منهما 10.10.0.0/16 من Router واحد. ما الحل، ولماذا لا تحدث مشكلة تداخل؟
   <details><summary>الإجابة</summary>يضع كل عميل في VRF مستقل. لكل VRF Routing Table خاص، فالـ Prefix نفسه يظهر في جدولين مختلفين ولا يراه الـ Router متداخلاً، والـ Packet القادمة من الـ Interface الخاصة بعميل لا تبحث إلا في جدوله.</details>
2. بعد `vrf forwarding MGMT` على Interface، توقف الوصول الإداري إلى الـ Router عبرها. ما السبب الأرجح؟
   <details><summary>الإجابة</summary>الأمر حذف عنوان IP من الـ Interface. يجب إعادة إدخاله بعد ربط الـ Interface بالـ VRF، ثم إضافة Default Route داخل الـ VRF إن لزم.</details>
3. ثلاثة Routers في مجموعة GLBP. كم منها يرد على ARP، وكم منها يمرر الحركة؟
   <details><summary>الإجابة</summary>واحد فقط هو AVG يرد على طلبات ARP للعنوان الافتراضي، والثلاثة يمكن أن يكونوا AVFs يمررون الحركة، كل واحد بعنوان MAC افتراضي خاص به.</details>
4. ما الفرق في الـ Load Balancing بين GLBP وتشغيل مجموعتي HSRP على اثنتين من الـ VLANs؟
   <details><summary>الإجابة</summary>مع HSRP يكون التوزيع لكل VLAN، أي Router نشط للشبكة 10 وآخر للشبكة 20، فإن كانت الحركة غير متوازنة بين الشبكتين يبقى الحمل غير متوازن. مع GLBP تتوزع أجهزة الشبكة الواحدة نفسها على عدة Routers بـ Gateway واحد.</details>
5. لماذا قد لا تتوزع الحركة بالتساوي حتى مع round-robin في GLBP؟
   <details><summary>الإجابة</summary>لأن التوزيع يحدث عند طلبات ARP لا عند كل Packet. جهاز واحد كثيف الحركة يبقى على AVF واحد طوال عمر مدخل ARP عنده، فقد يتحمل AVF حركة أكبر بكثير من غيره.</details>
6. ما عنوان MAC الافتراضي في GLBP للمجموعة 1 والـ AVF رقم 2؟
   <details><summary>الإجابة</summary>`0007.b400.0102`: الـ Prefix 0007.b400 ثم رقم المجموعة 01 ثم رقم AVF هو 02.</details>

#### اللابات وبنك الأسئلة

الأقسام المقابلة المراجَعة في كتاب v1.1: [1.12 الافتراضية وVRFs](../ccna-200-301-v1.1/01-network-fundamentals.md#topic-1.12) و[3.5 بروتوكولات FHRP](../ccna-200-301-v1.1/03-ip-connectivity.md#topic-3.5).

- [Lab 01-05: Linux host virtualization architectures](../../../ccna/01-network-fundamentals/labs/ccna-lab-01-05-linux-host-virtualization-architectures/README.md) — الأساسي، و[Lab 01-07: Spine-leaf, containers and hybrid cloud](../../../ccna/01-network-fundamentals/labs/ccna-lab-01-07-spine-leaf-containers-hybrid-cloud/README.md) — المتوسط، و[Lab 01-08: Architecture ticket set](../../../ccna/01-network-fundamentals/labs/ccna-lab-01-08-architecture-ticket-set/README.md) — المتقدم (تشمل VRF ضمن هدف 1.12 القديم).
- [Lab 18-01: HSRP active/standby](../../../ccna/18-first-hop-redundancy/labs/ccna-lab-18-01-hsrp-active-standby/README.md) — الأساسي، و[Lab 18-02: HSRP load sharing and tracking](../../../ccna/18-first-hop-redundancy/labs/ccna-lab-18-02-hsrp-load-sharing-tracking/README.md) — المتوسط، و[Lab 18-03: VRRPv3 and FHRP troubleshooting](../../../ccna/18-first-hop-redundancy/labs/ccna-lab-18-03-vrrpv3-fhrp-troubleshooting/README.md) — المتقدم. لا يوجد في المستودع Lab مخصص لـ GLBP.
- [حالة عطل TS-NET-017: HSRP both active](../../../troubleshooting/network/TS-NET-017-hsrp-both-active/README.md).
- بنك أسئلة v1.1: [1.12](../../../questions/ccna-200-301-v1.1/1.12.yaml) و[3.5](../../../questions/ccna-200-301-v1.1/3.5.yaml). والوحدات: [FHRP](../../../ccna/18-first-hop-redundancy/README.md) و[ENCOR: FHRP](../../../ccnp-enterprise/encor/07-first-hop-redundancy/README.md) و[ENCOR: VRF وGRE وIPsec](../../../ccnp-enterprise/encor/08-vrf-gre-and-ipsec/README.md).
- في هذا الكتاب: [1.2 الافتراضية](01-infrastructure-and-connectivity.md#topic-1.2) و[3.4 تفسير حالة HSRP وVRRP](03-ip-routing.md#topic-3.4).

<a id="legacy-wireless-architectures-wlc"></a>
### L1.5 — معماريات Cisco اللاسلكية وأوضاع نقاط الوصول وتوصيلاتها وواجهة المتحكم الرسومية (Cisco wireless architectures, AP modes, WLAN connections and WLC GUI)

#### الشرح

> **من المنهج السابق:** في CCNA 200-301 v1.1 كانت هناك أربعة أهداف لاسلكية حُذفت كلها في v2.0: 2.6 «وصف معماريات Cisco اللاسلكية وأوضاع AP»، و2.7 «وصف التوصيلات الفيزيائية لمكونات WLAN (AP وWLC والـ Access Ports وTrunk وLAG)»، و2.9 «تفسير إعداد WLAN في الـ GUI لاتصال الـ Clients (إنشاء WLAN وإعدادات الأمان وملفات QoS والإعدادات المتقدمة)»، و5.10 «إعداد WLAN في الـ GUI بـ WPA2 PSK والتحقق منه»، ومعها البند 1.11.b «SSID». في v2.0 بقيت مبادئ RF والقنوات وبروتوكولات الأمان (1.5)، وبقي إعداد **الـ Port في الـ Switch** لـ Access Point مستقل أو مُدار بـ Controller (2.2.b).

**المعماريات.** **الـ Autonomous AP** يحمل كل الإعداد ويعمل وحده، ويُدار كل جهاز على حدة، ويناسب موقعاً صغيراً بعدد قليل من النقاط. **المعمارية المركزية (Centralized / split-MAC)** تقسم العمل: **الـ Lightweight Access Point (LAP)** يتولى الوظائف الآنية في الهواء (الإرسال والاستقبال والإقرارات والتشفير)، و**الـ Wireless LAN Controller (WLC)** يتولى الإدارة والمصادقة والتجوال وإدارة الترددات. تتصل النقطة بالـ Controller بـ Tunnel **CAPWAP** على **UDP 5246 للتحكم** (مشفر بـ DTLS) و**UDP 5247 للبيانات**. **FlexConnect** مخصصة للفروع: التحكم من Controller بعيد في المقر، لكن حركة المستخدمين يمكن أن تُمرر **محلياً (Local switching)** إلى الـ Switch في الفرع بدل أن تعود عبر WAN، وتستمر الخدمة إن انقطع الاتصال بالـ Controller. **الإدارة السحابية (Cloud-managed)** كما في Meraki: لوحة على الإنترنت للإدارة، وحركة البيانات تبقى محلية. و**الـ Embedded Wireless Controller** يشغل وظيفة الـ Controller داخل Access Point من نوع معين لشبكة صغيرة، وتختلف تسمياته حسب الجيل.

**أوضاع الـ Access Point (AP modes)** في المعمارية المركزية:

| الوضع | الوظيفة |
|---|---|
| Local | الوضع الافتراضي: تخدم الـ Clients وكل حركتهم تُنقل في CAPWAP إلى الـ Controller، وتفحص القنوات الأخرى في فترات قصيرة |
| FlexConnect | تخدم الـ Clients ويمكنها تمرير الحركة محلياً، وتستمر عند فقد الـ Controller |
| Monitor | لا تخدم Clients، وتراقب الترددات لاكتشاف النقاط الدخيلة وتحديد المواقع |
| Sniffer | تلتقط الـ Frames على قناة وترسلها إلى حاسوب يشغل محلل Packets مثل Wireshark |
| Rogue detector | تراقب الشبكة السلكية لربط النقاط الدخيلة بمنافذها |
| Bridge / Mesh | تبني Links لاسلكية بين النقاط لتوصيل مواقع بلا Cable |
| SE-Connect | تحلل الطيف لاكتشاف مصادر التداخل غير Wi-Fi |

**التوصيلات الفيزيائية.** يتصل الـ Access Point في وضع **Local** بـ Port **Access** في الـ Management VLAN الخاصة بالنقاط، لأن كل حركة الـ Clients داخل CAPWAP Tunnel. نقطة في وضع **FlexConnect** مع تمرير محلي تتصل بـ Port **Trunk** يحمل الـ Management VLAN (وهي عادة الـ Native VLAN) وشبكات الـ Clients الافتراضية. **نقطة مستقلة** تخدم عدة SSIDs تتصل بـ Trunk Port كذلك. **الـ Controller** يتصل بـ Port أو Ports **Trunk** لأنه يحمل شبكات المستخدمين كلها، ويُجمع عادة في **LAG**. والنقطة الحاسمة: على الـ Controllers القديمة من نوع **AireOS** لا يُدعم LACP ولا PAgP، فيجب أن يكون الطرف المقابل `channel-group X mode on`. وعلى الـ Catalyst 9800 Controllers تختلف الخيارات حسب الإصدار والمنصة. وللـ Controller Ports مختلفة: **Port للخدمة (Service port)** لإدارة خارج النطاق، و**Ports لنظام التوزيع (Distribution system ports)** للحركة، و**Port للتكرار (Redundancy port)** للتوافر العالي، وConsole Port.

**SSID وBSSID.** المقصود بـ **SSID** اسم الشبكة اللاسلكية الذي يراه المستخدم، وطوله حتى 32 بايتاً. **BSSID** هو عنوان MAC لراديو الـ Access Point الذي يخدم ذلك الـ SSID، ولكل SSID على كل راديو BSSID مختلف. و**ESS** مجموعة نقاط تبث SSID نفسه فيتجول الـ Client بينها.

**الـ GUI لإنشاء WLAN.** المفاهيم متشابهة في كل الـ Controllers: **ملف WLAN** باسم ومعرف SSID ورقم WLAN، وتبويب **الأمان** للطبقة الثانية (WPA2 أو WPA3، و**PSK** أو **802.1X** مع RADIUS Server، و**PMF**)، وتبويب **QoS** بالملفات الأربعة التي تعرّفها Cisco، وهي: **Platinum** للصوت، و**Gold** للفيديو، و**Silver** لأفضل جهد (الافتراضي)، و**Bronze** للخلفية، وتبويب **متقدم** فيه الـ Session Timeout، وتجاوز AAA (AAA override) الذي يسمح لـ RADIUS Server بتحديد الـ VLAN الخاصة بالـ Client، واستبعاد الـ Clients (Client exclusion) بعد محاولات فاشلة، واشتراط DHCP.

#### مثال عملي

**إنشاء WLAN بـ WPA2-PSK** على Catalyst 9800 Controller بالـ GUI (المسار حسب الإصدار):

1. **Configuration > Tags & Profiles > WLANs** ثم **+ Add**.
2. في تبويب **General** اكتب Profile Name `CORP-STAFF`، وSSID `CORP-STAFF`، وWLAN ID مثلاً 2، والحالة Enabled.
3. في **Security > Layer2**: اختر WPA2 (أو WPA2+WPA3 في وضع الانتقال)، والتشفير AES (CCMP128)، وإدارة المفاتيح **PSK**، ونوع المفتاح ASCII، والقيمة `CHANGE_ME_LAB_ONLY`.
4. في **Advanced**: اضبط الـ Timeout وحدد أن الـ Client يجب أن يحصل على عنوان من DHCP إن أردت.
5. اربط WLAN بملف Policy (Policy Profile) يحدد الـ VLAN الخاصة بالـ Clients، ثم بعلامة Policy (Policy Tag) تُطبق على الـ Access Points.

أما على الـ AireOS Controllers القديمة فالمسار المقابل هو **WLANs > Create New > Go**، ثم التبويبات General وSecurity وQoS وAdvanced.

**الـ Ports المقابلة في الـ Switch:**

```text
! نقطة وصول في وضع Local
SW1(config)# interface GigabitEthernet1/0/10
SW1(config-if)# description AP-FLOOR2 local mode
SW1(config-if)# switchport mode access
SW1(config-if)# switchport access vlan 50
SW1(config-if)# spanning-tree portfast

! متحكم AireOS بمنفذين في LAG
SW1(config)# interface range GigabitEthernet1/0/47 - 48
SW1(config-if-range)# switchport mode trunk
SW1(config-if-range)# switchport trunk allowed vlan 50,60,70
SW1(config-if-range)# channel-group 10 mode on
```

**مخطط التوصيل:**

```mermaid
flowchart LR
    AP1["AP local mode"] -- "Access VLAN 50 / CAPWAP" --> SW["Access switch"]
    AP2["AP FlexConnect"] -- "Trunk: native 50, clients 60,70" --> SW
    SW -- "Trunk" --> DSW["Distribution"]
    DSW -- "LAG mode on: Po10 trunk" --> WLC["WLC AireOS"]
```

#### الأخطاء الشائعة

- **وصل نقطة Local بـ Trunk Port** دون الحاجة، أو وصل نقطة FlexConnect بـ Access Port فلا تصل شبكات الـ Clients المحلية.
- **LACP نحو AireOS Controller**، فلا يتكون التجميع لأن الـ Controller لا يتفاوض.
- **حجب UDP 5246/5247** بين شبكة النقاط والـ Controller فلا تنضم النقاط.
- **WLAN مفعل لكنه غير مربوط بعلامة Policy** على الـ 9800 Controller، فلا تبثه أي نقطة.
- **عدم تطابق الـ VLAN الخاصة بالـ Clients** بين ملف الـ Policy والـ Trunk المتصل بالـ Controller، فيتصل الـ Client ولا يحصل على عنوان.

#### استكشاف الأعطال

- **النقطة لا تنضم:** على الـ Switch تحقق من PoE والـ Port وVLAN، ثم هل حصلت النقطة على عنوان وهل تعرف الـ Controller (DHCP option 43 أو DNS أو Broadcast محلي)، ثم هل يصل UDP 5246.
- **SSID لا يظهر:** تحقق أن WLAN مفعل ومربوط بالنقاط الصحيحة، وأن الراديو في النطاق المطلوب مفعل.
- **الـ Client يتصل ثم ينقطع:** افحص المفتاح وطريقة الأمان، وتوافق WPA3 أو PMF مع الأجهزة القديمة.
- **الـ Client متصل بلا عنوان:** الـ VLAN الخاصة بالـ Clients غير مسموح بها على الـ Trunk أو لا يوجد DHCP relay عليها، وهذا ما يغطيه الموضوع 1.7 في v2.0.

#### نقاط مهمة للامتحان

هذه النقاط مهمة **للعمل ولامتحانات اللاسلكي والـ ENCOR**، أما في v2.0 فيبقى منها إعداد الـ Port في الـ Switch وبروتوكولات الأمان:

- يعمل CAPWAP على UDP 5246 للتحكم بـ DTLS، وعلى UDP 5247 للبيانات.
- توصل نقطة Local بـ Access Port، وتوصل نقطة FlexConnect والنقطة المستقلة والـ Controller بـ Trunk.
- يُضبط LAG نحو AireOS بوضع `mode on` فقط، بلا LACP ولا PAgP.
- ملفات QoS هي: Platinum للصوت، وGold للفيديو، وSilver افتراضي، وBronze للخلفية.
- طول SSID حتى 32 بايتاً، وBSSID هو عنوان MAC الخاص بالراديو لكل SSID.

#### أسئلة مراجعة

1. فرع بعيد يتصل بالمقر عبر WAN ضعيف، والمطلوب أن تبقى الشبكة اللاسلكية تعمل إن انقطع WAN. أي وضع AP تختار، وكيف تضبط الـ Port في الـ Switch؟
   <details><summary>الإجابة</summary>وضع FlexConnect مع تمرير محلي، وTrunk Port يحمل الـ Management VLAN الخاصة بالنقطة وشبكات الـ Clients، فتُمرر حركة الـ Clients محلياً وتستمر الخدمة دون الـ Controller.</details>
2. مهندس ضبط `channel-group 5 mode active` نحو AireOS Controller باثنين من الـ Ports، ولم يتكون Port-channel. لماذا؟
   <details><summary>الإجابة</summary>لأن AireOS لا يدعم LACP، فلا يرد على مفاوضة الطرف الآخر. يجب استخدام `mode on` على الـ Switch مع تفعيل LAG على الـ Controller.</details>
3. ما الفرق بين SSID وBSSID؟
   <details><summary>الإجابة</summary>SSID اسم الشبكة الذي يختاره المستخدم ويمكن أن تبثه نقاط كثيرة. BSSID عنوان MAC الذي يمثل SSID على راديو نقطة معينة، فيختلف من نقطة إلى أخرى ومن SSID إلى آخر.</details>
4. أي ملف QoS في الـ Controller يناسب شبكة لاسلكية مخصصة لهواتف الصوت؟
   <details><summary>الإجابة</summary>Platinum، لأنه مخصص للصوت ويعطيه أعلى أولوية. الافتراضي Silver لأفضل جهد.</details>
5. لماذا لا يحتاج الـ Access Point في وضع Local إلى Trunk Port مع أنه يخدم ثلاثة SSIDs في ثلاث VLANs؟
   <details><summary>الإجابة</summary>لأن كل حركة الـ Clients تُغلف داخل CAPWAP Tunnel وتُرسل من عنوان النقطة في الـ Management VLAN إلى الـ Controller، والـ Controller هو من يضعها في الـ VLANs على الـ Trunk الخاص به.</details>
6. أي وضع AP تستخدم لالتقاط الـ Frames اللاسلكية وتحليلها في Wireshark؟
   <details><summary>الإجابة</summary>وضع Sniffer، إذ تلتقط النقطة الـ Frames على قناة محددة وترسلها إلى حاسوب يشغل المحلل.</details>

#### اللابات وبنك الأسئلة

الأقسام المقابلة المراجَعة في كتاب v1.1: [2.6](../ccna-200-301-v1.1/02-network-access.md#topic-2.6) و[2.7](../ccna-200-301-v1.1/02-network-access.md#topic-2.7) و[2.9](../ccna-200-301-v1.1/02-network-access.md#topic-2.9) و[5.10](../ccna-200-301-v1.1/05-security-fundamentals.md#topic-5.10) و[1.11.b](../ccna-200-301-v1.1/01-network-fundamentals.md#topic-1.11.b).

- [Lab 11-01: WLC WLAN WPA2/WPA3](../../../ccna/11-wireless-networking/labs/ccna-lab-11-01-wlc-wlan-wpa2-wpa3/README.md) — الأساسي.
- [Lab 11-02: Campus WLC integration](../../../ccna/11-wireless-networking/labs/ccna-lab-11-02-campus-wlc-integration/README.md) — المتوسط.
- [Lab 11-03: Wireless troubleshooting](../../../ccna/11-wireless-networking/labs/ccna-lab-11-03-wireless-troubleshooting/README.md) — المتقدم، و[Lab 11-06: RF and WLAN troubleshooting with WPA2-PSK](../../../ccna/11-wireless-networking/labs/ccna-lab-11-06-rf-wlan-troubleshooting-wpa2-psk/README.md) — المتقدم.
- بنك أسئلة v1.1: [2.6](../../../questions/ccna-200-301-v1.1/2.6.yaml) و[2.7](../../../questions/ccna-200-301-v1.1/2.7.yaml) و[2.9](../../../questions/ccna-200-301-v1.1/2.9.yaml) و[5.10](../../../questions/ccna-200-301-v1.1/5.10.yaml). والوحدات: [الشبكات اللاسلكية](../../../ccna/11-wireless-networking/README.md) و[ENCOR: اللاسلكي في المؤسسات](../../../ccnp-enterprise/encor/13-enterprise-wireless/README.md).
- في هذا الكتاب: [1.5.c بروتوكولات الأمان اللاسلكي](01-infrastructure-and-connectivity.md#topic-1.5.c) و[2.2.b الـ Ports المتصلة بالـ Access Points](02-switching-and-access.md#topic-2.2.b) و[1.6 أعطال الـ Clients](01-infrastructure-and-connectivity.md#topic-1.6).

<a id="legacy-qos-phb"></a>
### L1.6 — جودة الخدمة وسلوك كل قفزة (QoS per-hop behavior: classification, marking, queuing, congestion, policing, shaping)

#### الشرح

> **من المنهج السابق:** في CCNA 200-301 v1.1 كان الهدف 4.7 «شرح سلوك الـ Forwarding لكل Hop (PHB) في QoS، مثل التصنيف والوسم والـ Queues والازدحام والتحديد (Policing) والتشكيل (Shaping)». في v2.0 **حُذف الهدف كلياً** ولم يحل محله شيء، ويبقى QoS موضوعاً صريحاً في ENCOR 350-401.

**لماذا QoS؟** حين يكون الـ Link غير مزدحم لا حاجة إلى QoS، فكل Packet تخرج فور وصولها. لكن حين تصل حركة أكثر مما يتسع له الـ Link، كما في WAN Link بسرعة 50 ميجابت خلف LAN بسرعة 1 جيجابت، تتكدس الـ Packets في **Queue** وتتأخر أو تُسقط. QoS لا يزيد السعة، بل يقرر **من ينتظر ومن يُسقط**. وأهم أربعة Metrics: **الـ Bandwidth**، و**التأخير (Delay)**، و**التذبذب (Jitter)** أي تغير التأخير، و**الفقد (Loss)**. والصوت أكثرها حساسية: التوصيات الشائعة تأخير في اتجاه واحد لا يتجاوز **150 ملي ثانية**، وتذبذب لا يتجاوز **30 ملي ثانية**، وفقد لا يتجاوز **1%**.

**سلوك كل Hop (Per-Hop Behavior — PHB).** في نموذج **الخدمات المتمايزة (DiffServ)** لا يحجز أحد مساراً من طرف إلى طرف، بل يقرر كل جهاز على الطريق كيف يعامل الـ Packet حسب **وسمها**. والأدوات بالترتيب:

1. **التصنيف (Classification):** التعرف على نوع الحركة بقائمة تحكم، أو بعنوان أو Port، أو بالتعرف على التطبيقات بـ **NBAR**، أو بقراءة وسم موجود.
2. **الوسم (Marking):** كتابة قيمة في الـ Packet حتى لا تحتاج الأجهزة التالية إلى إعادة التصنيف. في الطبقة الثانية حقل **CoS** (ويسمى PCP) بثلاث بتات في Tag 802.1Q، أي القيم من 0 إلى 7. وفي الطبقة الثالثة حقل **DSCP** بست بتات في بايت ToS لـ IPv4 أو Traffic Class لـ IPv6، أي القيم من 0 إلى 63.
3. **حد الثقة (Trust boundary):** النقطة التي تبدأ الشبكة عندها بالثقة في الوسم. عادة الـ Port في الـ Switch الذي يتصل به هاتف IP، فيُثق بوسم الهاتف ولا يُثق بوسم الحاسوب خلفه.
4. **الـ Queues (Queuing):** حين يزدحم الـ Port تُوزع الـ Packets على Queues، حيث يضمن **CBWFQ** لكل فئة حداً أدنى من الـ Bandwidth، و**LLQ** يضيف **Queue أولوية صارمة (Priority queue)** للصوت يُخدم دائماً أولاً لكن بحد أعلى حتى لا يجوّع الباقي.
5. **تجنب الازدحام (Congestion avoidance):** حين يمتلئ الـ Queue يُسقط الجهاز ما يصل (**Tail drop**)، فتبطئ كل اتصالات TCP معاً ثم تسرع معاً (**التزامن العام — TCP global synchronization**). أما **WRED** فيُسقط Packets عشوائية مبكراً قبل أن يمتلئ الـ Queue، ويفضل إسقاط الـ Packets ذات أولوية الإسقاط الأعلى.
6. **التحديد (Policing):** يقيس الحركة ويُسقط أو يعيد وسم ما يتجاوز المعدل فوراً، فلا يضيف تأخيراً لكنه يُسقط. يُستخدم على الدخول والخروج، ويستخدمه المزودون لفرض معدل العقد.
7. **التشكيل (Shaping):** يؤخر ما يتجاوز المعدل في Buffer ويرسله لاحقاً، فلا يُسقط (حتى يمتلئ المخزن) لكنه يضيف تأخيراً. يُستخدم على **الخروج فقط**، عادة على حافة العميل ليتوافق مع معدل المزود قبل أن يُسقط المزود الزائد.

**قيم DSCP الأساسية.** **EF (Expedited Forwarding) = 46** للصوت. **AF (Assured Forwarding)** أربع فئات بثلاث أولويات إسقاط، وقيمة AFxy بالعشري = 8x + 2y. وتأخذ **CS (Class Selector)** القيم 8 و16 و... و56 للتوافق مع حقل IP Precedence القديم. و**Default (BE) = 0**.

| الاسم | DSCP عشري | الاستخدام الشائع |
|---|---|---|
| EF | 46 | الصوت |
| AF41 / AF42 / AF43 | 34 / 36 / 38 | الفيديو التفاعلي |
| AF31 / AF32 / AF33 | 26 / 28 / 30 | بيانات مهمة |
| AF21 / AF22 / AF23 | 18 / 20 / 22 | بيانات المعاملات |
| AF11 / AF12 / AF13 | 10 / 12 / 14 | بيانات كبيرة الحجم |
| CS3 | 24 | إشارات الصوت (Signaling) |
| CS6 | 48 | الـ Routing Protocols |
| Default | 0 | أفضل جهد |

في AF كلما **كبر الرقم الثاني** زادت **أولوية الإسقاط**، أي AF13 يُسقط قبل AF11 داخل الفئة نفسها.

#### مثال عملي

لدينا Router فرع بـ WAN Link بمعدل عقد 50 ميجابت على Interface بسرعة جيجابت. المطلوب: أولوية للصوت، وضمان للتطبيق المهم، وتشكيل إلى معدل العقد. الإعداد بـ **MQC (Modular QoS CLI)**:

```text
R1(config)# class-map match-any VOICE
R1(config-cmap)# match dscp ef
R1(config)# class-map match-any CRITICAL
R1(config-cmap)# match dscp af31
R1(config)# policy-map WAN-CHILD
R1(config-pmap)# class VOICE
R1(config-pmap-c)# priority percent 20
R1(config-pmap)# class CRITICAL
R1(config-pmap-c)# bandwidth percent 30
R1(config-pmap)# class class-default
R1(config-pmap-c)# fair-queue
R1(config)# policy-map WAN-PARENT
R1(config-pmap)# class class-default
R1(config-pmap-c)# shape average 50000000
R1(config-pmap-c)# service-policy WAN-CHILD
R1(config)# interface GigabitEthernet0/0/0
R1(config-if)# service-policy output WAN-PARENT
```

**لماذا الـ Hierarchical Policy؟** الـ Queues لا تعمل إلا حين يشعر الجهاز بالازدحام. الـ Interface بسرعة جيجابت فلن تزدحم أبداً عند 50 ميجابت، فيُسقط المزود الزائد دون تمييز. التشكيل إلى 50 ميجابت في الـ Parent Policy يخلق «ازدحاماً صناعياً» داخل الـ Router، فتعمل الـ Queues في الـ Child Policy (LLQ وCBWFQ). والحسابات: الصوت حتى 20% من 50 = **10 ميجابت** في الـ Priority Queue، والتطبيق المهم مضمون له 30% = **15 ميجابت** عند الازدحام.

التحقق: `show policy-map interface GigabitEthernet0/0/0 output` يعرض لكل فئة عدد الـ Packets المطابقة والمُسقطة وحالة الـ Queues.

```mermaid
flowchart LR
    IN["Packets in"] --> CL["Classify: ACL / NBAR / DSCP"]
    CL --> MK["Mark: CoS / DSCP"]
    MK --> PO["Police: drop or remark excess"]
    PO --> Q{"Congested?"}
    Q -->|"No"| OUT["Transmit"]
    Q -->|"Yes"| LLQ["LLQ priority for EF"]
    Q -->|"Yes"| CB["CBWFQ classes + WRED"]
    LLQ --> SH["Shape to contract rate"]
    CB --> SH
    SH --> OUT
```

#### الأخطاء الشائعة

- **تطبيق الـ Queues على Interface لا تزدحم** دون تشكيل، فلا يحدث شيء.
- **الثقة بوسم الحاسوب** بدل الهاتف، فيستطيع أي مستخدم وسم حركته بـ EF.
- **Priority Queue بلا حد** أو بحد كبير جداً، فيجوّع باقي الفئات.
- **التشكيل على الدخول**: التشكيل للخروج فقط.
- **الخلط بين Policing وShaping**: الأول يُسقط فوراً، والثاني يؤخر.

#### استكشاف الأعطال

- **صوت متقطع في الذروة:** `show policy-map interface` يبين هل الصوت يطابق فئة VOICE أصلاً. إن كان العداد صفراً فالوسم لا يصل، فابحث عن حد الثقة على الـ Switch.
- **إسقاط في فئة الأولوية:** الحد صغير على عدد المكالمات. احسب: المكالمة بـ G.711 تحتاج نحو 80 إلى 90 كيلوبت في الثانية مع الـ Headers حسب الطبقة الثانية.
- **التطبيق المهم بطيء رغم الضمان:** تحقق أن التصنيف يطابقه فعلاً، وأن المزود لا يعيد وسم الحركة أو يحددها.
- **إسقاط كثير بلا ازدحام ظاهر:** ابحث عن Policer عند المزود بمعدل أقل مما تشكّل إليه.

#### نقاط مهمة للامتحان

هذه النقاط مهمة **لامتحان ENCOR 350-401 ولمقابلات العمل**، لا لامتحان v2.0:

- حقل CoS ثلاث بتات (0–7) في Tag 802.1Q، وحقل DSCP ست بتات (0–63) في الـ IP Header.
- EF = 46 للصوت، وAFxy = 8x + 2y، وكلما كبر y زادت أولوية الإسقاط.
- LLQ = CBWFQ + Strict Priority Queue بحد أعلى، والصوت فيه.
- يُسقط Policing الزائد أو يعيد وسمه ولا يؤخر، أما Shaping فيؤخر ويُطبق على الخروج فقط.
- يتجنب WRED التزامن العام لـ TCP بإسقاط مبكر عشوائي.
- أهداف الصوت الشائعة: تأخير ≤ 150 ملي ثانية، وتذبذب ≤ 30 ملي ثانية، وفقد ≤ 1%.

#### أسئلة مراجعة

1. ما القيمة العشرية لـ AF32، وهل تُسقط قبل AF31 أم بعدها؟
   <details><summary>الإجابة</summary>8×3 + 2×2 = 28. وتُسقط قبل AF31 (القيمة 26) لأن أولوية الإسقاط فيها 2 أعلى من 1، والفئة نفسها 3.</details>
2. مزود يبيع 100 ميجابت على Port جيجابت، ويُسقط الزائد. ماذا تضع على الـ Router لديك، ولماذا؟
   <details><summary>الإجابة</summary>تشكيل (Shaping) على الخروج إلى 100 ميجابت، مع Policy للـ Queues بداخله. التشكيل يؤخر الزائد بدل أن يُسقطه المزود دون تمييز، ويخلق الازدحام الذي تحتاجه الـ Queues لتعطي الصوت أولويته.</details>
3. لماذا يوضع حد الثقة عند الـ Port المتصل بالهاتف لا عند الـ Router؟
   <details><summary>الإجابة</summary>لأن الوسم يجب أن يكون صحيحاً أقرب ما يمكن إلى المصدر، حتى تعامل كل الأجهزة على الطريق الـ Packet بالشكل الصحيح. وإن وُضع الحد عند الـ Router تكون الـ Packet قد عبرت Switches عاملتها بوسم غير موثوق.</details>
4. ما المشكلة التي يحلها WRED، وكيف؟
   <details><summary>الإجابة</summary>يحل التزامن العام لـ TCP: حين يمتلئ الـ Queue ويُسقط كل ما يصل، تبطئ كل الاتصالات معاً ثم تسرع معاً، فيتذبذب استخدام الـ Link. أما WRED فيُسقط Packets عشوائية قبل امتلاء الـ Queue، فتبطئ اتصالات قليلة في كل مرة ويبقى الـ Link مستخدماً بكفاءة.</details>
5. في Policy على Link بسرعة 20 ميجابت، الصوت `priority percent 25`. كم ميجابت يحصل عليها الصوت كحد أعلى عند الازدحام؟
   <details><summary>الإجابة</summary>25% من 20 = 5 ميجابت. الـ Priority Queue مقيد بهذا الحد عند الازدحام حتى لا يجوّع الفئات الأخرى.</details>
6. ما الفرق في أثر Policing وShaping على حركة TCP؟
   <details><summary>الإجابة</summary>Policing يُسقط الزائد فوراً، فيكتشف TCP أن هناك فقداً ويخفض نافذته ويعيد الإرسال، فيقل الأداء. Shaping يؤخر الزائد في مخزن، فيزيد التأخير قليلاً لكن الفقد أقل، وهذا أنسب لـ TCP.</details>

#### اللابات وبنك الأسئلة

القسم المقابل المراجَع في كتاب v1.1: [4.7 سلوك QoS لكل Hop](../ccna-200-301-v1.1/04-ip-services.md#topic-4.7).

- [Lab 19-01: Classification and marking](../../../ccna/19-qos-fundamentals/labs/ccna-lab-19-01-classification-marking/README.md) — الأساسي.
- [Lab 19-02: LLQ and CBWFQ at the WAN edge](../../../ccna/19-qos-fundamentals/labs/ccna-lab-19-02-llq-cbwfq-wan-edge/README.md) — المتوسط.
- [Lab 19-03: Policing and shaping troubleshooting](../../../ccna/19-qos-fundamentals/labs/ccna-lab-19-03-policing-shaping-troubleshooting/README.md) — المتقدم.
- بنك أسئلة v1.1: [4.7](../../../questions/ccna-200-301-v1.1/4.7.yaml). والوحدتان: [أساسيات QoS](../../../ccna/19-qos-fundamentals/README.md) و[ENCOR: QoS](../../../ccnp-enterprise/encor/10-qos/README.md).
- في هذا الكتاب: [2.2.c الـ Ports المتصلة بهواتف IP](02-switching-and-access.md#topic-2.2.c) حيث يظهر حد الثقة مع الـ Voice VLAN.

<a id="legacy-ntp-tftp-ftp-mgmt-access"></a>
### L1.7 — NTP ونقل الملفات بـ TFTP وFTP وأساليب الوصول الإداري (NTP, TFTP/FTP and management access methods)

#### الشرح

> **من المنهج السابق:** في CCNA 200-301 v1.1 كان الهدف 4.2 «إعداد NTP بوضعي الـ Client والـ Server والتحقق منه»، والهدف 4.9 «وصف قدرات TFTP وFTP ووظائفهما»، والهدف 2.8 «وصف الوصول الإداري إلى الأجهزة (Telnet وSSH وHTTP وHTTPS وConsole وTACACS+/RADIUS والإدارة السحابية)»، والهدف 4.8 «إعداد الأجهزة للوصول عن بُعد بـ SSH». في v2.0 **حُذف NTP**، وحل SFTP وSCP (4.2 الجديد) محل TFTP وFTP، وحل 4.1 (المستخدمون المحليون وAAA Client) و5.3 (أساليب الإدارة) محل 2.8، ولم يعد SSH هدفاً مستقلاً مع أنه أساس 4.1 و4.2.

**NTP: لماذا الوقت مهم؟** بدون وقت متزامن لا يمكن ترتيب رسائل Syslog من أجهزة مختلفة لمعرفة أي حدث سبق الآخر، وتفشل **الشهادات الرقمية** التي لها تاريخ بداية ونهاية، وتفشل مصادقة **Kerberos** في بيئات Windows، ويصبح تحليل أي حادثة أمنية تخميناً. **بروتوكول وقت الشبكة (Network Time Protocol — NTP)** يعمل على **UDP 123**، ويرتب المصادر في **طبقات (Stratum)**: الطبقة **Stratum 0** هي الساعات المرجعية نفسها (ذرية أو GPS) ولا تتصل بالشبكة مباشرة، و**Stratum 1** تعني Server متصلاً مباشرة بمرجع، وكل Server يأخذ وقته من Server في الطبقة n يصبح في الطبقة n+1. القيمة **16** تعني «غير متزامن». والطبقة الأقل أدق نظرياً، ويختار الـ Client أفضل مصدر من عدة مصادر بخوارزميات تستبعد الساعات الشاذة.

على IOS يصبح الجهاز **Client** بالأمر `ntp server <عنوان>`، ويستطيع أن يخدم غيره تلقائياً بعد أن يتزامن. والأمر `ntp master [stratum]` يجعله **مصدراً مرجعياً** معتمداً على ساعته الداخلية، بالطبقة 8 افتراضياً، وهذا للمختبرات أو للشبكات المعزولة فقط. وهناك وضع **الند (Peer)** بالأمر `ntp peer` حيث يتزامن جهازان مع بعضهما. ولحماية الوقت من مصادر مزيفة تُستخدم **مصادقة NTP** بمفتاح مشترك.

**TFTP وFTP.** يعمل **TFTP (Trivial File Transfer Protocol)** على **UDP 69**: بلا مصادقة ولا تشفير ولا سرد للملفات، ويرسل البيانات **كتلة بعد كتلة** (512 بايتاً في الأصل) وينتظر إقرار كل كتلة قبل التالية (Lock-step)، فهو بطيء على الـ Links ذات التأخير الكبير. ميزته البساطة، لذلك استُخدم لنسخ الإعدادات والصور ولإقلاع الأجهزة عبر الشبكة، وما زالت هواتف IP تأخذ ملفاتها منه في كثير من البيئات. **FTP (File Transfer Protocol)** على **TCP**: قناة **تحكم** على الـ Port **21**، وقناة **بيانات** منفصلة. في **الوضع النشط (Active)** يفتح الـ Server اتصال البيانات من منفذه **20** نحو الـ Client، وفي **الوضع السلبي (Passive)** يفتح الـ Client اتصال البيانات نحو Port يحدده الـ Server، وهذا أنسب للـ Clients خلف NAT والـ Firewalls. ويدعم FTP المصادقة باسم مستخدم وكلمة مرور، لكنها **نص واضح**. لذلك كلاهما غير آمن خارج المختبر، وحل محلهما **SCP** و**SFTP** فوق SSH.

**أساليب الوصول الإداري.** **Console**: هو Port تسلسلي محلي، لا يحتاج إلى شبكة، وهو طريق الإنقاذ الأخير. **AUX**: هو Port تسلسلي قديم كان يُوصل بمودم. **Telnet** (TCP 23): نص واضح، لا يُستخدم. **SSH** (TCP 22): مشفر، ويحتاج إلى Hostname واسم نطاق ومفاتيح RSA ومستخدم محلي أو AAA. أما **HTTP** (TCP 80) و**HTTPS** (TCP 443) فيوفران GUI على الجهاز، والآمن منهما HTTPS فقط. **TACACS+** (TCP 49) و**RADIUS** (UDP 1812/1813): مصادقة مركزية للمديرين، وهذا باقٍ في v2.0 ضمن 4.1. **الإدارة السحابية**: الجهاز يتصل بلوحة على الإنترنت، وهي من أساليب 5.3 في v2.0.

| الطريقة | الـ Port | مشفر؟ | الحالة في v2.0 |
|---|---|---|---|
| Console | تسلسلي محلي | لا حاجة | مهارة أساسية ضمنية |
| Telnet | TCP 23 | لا | غير مذكور |
| SSH | TCP 22 | نعم | أساس 4.1 و4.2 |
| HTTP / HTTPS | TCP 80 / 443 | لا / نعم | غير مذكور |
| TFTP | UDP 69 | لا | حل محله SFTP/SCP |
| FTP | TCP 21 (و20 للبيانات في النشط) | لا | حل محله SFTP/SCP |
| NTP | UDP 123 | مصادقة اختيارية | حُذف |

#### مثال عملي

**NTP مع مصادقة:** يتزامن R1 مع الـ NTP Server الخاص بالمؤسسة 192.0.2.123 ويخدم الـ Switches في الفرع.

```text
R1(config)# ntp authentication-key 1 md5 CHANGE_ME_LAB_ONLY
R1(config)# ntp trusted-key 1
R1(config)# ntp authenticate
R1(config)# ntp server 192.0.2.123 key 1
R1(config)# clock timezone AST 3 0
R1(config)# service timestamps log datetime msec localtime show-timezone

SW1(config)# ntp server 10.0.0.1
```

التحقق (مخرجات تمثيلية مختصرة):

```text
R1# show ntp associations
  address         ref clock       st   when   poll reach  delay  offset   disp
*~192.0.2.123     .GPS.            1     45     64   377  1.204  -0.311  0.952
 * sys.peer, # selected, + candidate, - outlyer, x falseticker, ~ configured

R1# show ntp status
Clock is synchronized, stratum 2, reference is 192.0.2.123
```

العلامة `*` تعني أن هذا المصدر هو المعتمد (sys.peer)، والقيمة `377` في عمود reach تعني نجاح آخر ثماني محاولات (بالثماني). وR1 صار في الطبقة 2 لأن مصدره في الطبقة 1.

**نسخ الإعداد بـ TFTP ثم بالطريقة الآمنة** (حوار تمثيلي مختصر):

```text
R1# copy running-config tftp:
Address or name of remote host []? 192.0.2.50
Destination filename [r1-confg]? r1-backup.cfg
!!
R1# copy running-config scp://netadmin@192.0.2.50/r1-backup.cfg
```

في نسخ SCP يُطلب من المستخدم كلمة المرور تفاعلياً ولا تُكتب في الأمر. وتفعيل SCP Server على الـ Router نفسه يكون بالأمر `ip scp server enable` مع AAA مفعل.

**إغلاق طرق الإدارة غير الآمنة:**

```text
R1(config)# no ip http server
R1(config)# ip http secure-server
R1(config)# line vty 0 4
R1(config-line)# transport input ssh
R1(config-line)# login local
```

#### الأخطاء الشائعة

- **`ntp master` على Router في شبكة متصلة بمصادر حقيقية**، فيعلن وقته الداخلي غير الدقيق للجميع.
- **نسيان `ntp trusted-key`** مع `ntp authenticate`، فلا يقبل الجهاز أي مصدر.
- **حجب UDP 123** بقائمة تحكم على الطريق، فيبقى الجهاز غير متزامن دون رسالة واضحة.
- **نسخ ملفات حساسة بـ TFTP** عبر شبكة غير موثوقة، والملف يمر نصاً واضحاً.
- **ترك `transport input telnet ssh`** على خطوط VTY فيبقى Telnet متاحاً.

#### استكشاف الأعطال

- **NTP غير متزامن:** `show ntp associations` بلا `*` وعمود reach صفر يعني أن الردود لا تصل، فاختبر الوصول وقوائم التحكم. وإن وصلت الردود ولم يتزامن فتحقق من المفتاح ورقمه.
- **السجلات بأوقات خاطئة:** تأكد من `service timestamps log datetime` ومن المنطقة الزمنية، فقد يكون التزامن صحيحاً والعرض خاطئاً.
- **فشل نسخ TFTP:** تحقق من وصول الـ Server، ومن أن الـ Server يسمح بإنشاء ملفات جديدة (بعض TFTP Servers لا تكتب إلا على ملف موجود)، ومن مساحة flash عند النسخ إلى الجهاز.
- **FTP يتصل ولا ينقل:** غالباً قناة البيانات محجوبة بـ Firewall أو NAT، فجرّب الوضع السلبي.

#### نقاط مهمة للامتحان

هذه النقاط مهمة **للعمل والمقابلات**، ومنها ما يدعم v2.0 ضمنياً (الطوابع الزمنية لرسائل Syslog في 5.6، وSSH في 4.1 و4.2):

- يعمل NTP على UDP 123، والطبقة 16 تعني غير متزامن، و`ntp master` بطبقة 8 افتراضياً.
- العلامة `*` في `show ntp associations` تعني المصدر المعتمد، والقيمة 377 في عمود reach تعني نجاح آخر ثماني محاولات.
- يعمل TFTP على UDP 69 بلا مصادقة، وFTP على TCP 21 للتحكم و20 للبيانات في الوضع النشط.
- أرقام الـ Ports: Telnet على TCP 23، وSSH على TCP 22، وHTTPS على TCP 443، وTACACS+ على TCP 49، وRADIUS على UDP 1812/1813.
- يعمل SCP وSFTP فوق SSH وهما البديل الآمن في v2.0.

#### أسئلة مراجعة

1. تحقيق في حادثة أمنية يحتاج إلى ترتيب أحداث من Firewall واثنين من الـ Routers وServer، لكن الأوقات تختلف بدقائق. ما الذي كان يجب ضبطه، ولماذا؟
   <details><summary>الإجابة</summary>NTP على كل الأجهزة من مصدر موثوق واحد أو مجموعة مصادر، مع منطقة زمنية وطوابع زمنية موحدة في السجلات. بدون ذلك لا يمكن معرفة تسلسل الأحداث ولا ربطها.</details>
2. يتزامن Router مع Server في الطبقة 3. في أي طبقة يصبح؟
   <details><summary>الإجابة</summary>في الطبقة 4، لأن كل جهاز يأخذ وقته من Server في الطبقة n يصبح في الطبقة n+1.</details>
3. لماذا يعمل FTP في الوضع السلبي غالباً خلف NAT بينما يفشل الوضع النشط؟
   <details><summary>الإجابة</summary>في الوضع النشط يفتح الـ Server اتصال البيانات نحو الـ Client، والـ Client خلف NAT أو Firewall لا يقبل اتصالات واردة. في الوضع السلبي يفتح الـ Client الاتصالين معاً نحو الـ Server، فيمران كاتصالات صادرة.</details>
4. ما الفرق بين `ntp server` و`ntp master`؟
   <details><summary>الإجابة</summary>`ntp server` يجعل الجهاز يعمل كـ Client يأخذ وقته من مصدر خارجي. `ntp master` يجعله مصدراً مرجعياً يعتمد على ساعته الداخلية ويعلن نفسه بطبقة (8 افتراضياً)، ويُستخدم فقط حين لا يتوفر مصدر خارجي.</details>
5. مدقق أمني طلب إغلاق كل طرق الإدارة غير المشفرة على Router. ما الأوامر الأساسية؟
   <details><summary>الإجابة</summary>`no ip http server` مع `ip http secure-server` إن احتجت الـ GUI، و`transport input ssh` على خطوط VTY، واستخدام SCP أو SFTP بدل TFTP وFTP لنقل الملفات، وتفعيل SSH بمفاتيح مناسبة.</details>
6. لماذا يكون TFTP بطيئاً على Link بتأخير 200 ملي ثانية ذهاباً وإياباً؟
   <details><summary>الإجابة</summary>لأنه يرسل كتلة واحدة ثم ينتظر إقرارها قبل الكتلة التالية. مع كتل 512 بايتاً و200 ملي ثانية لكل دورة يكون المعدل نحو 2.5 كيلوبايت في الثانية تقريباً مهما كانت سرعة الـ Link.</details>

#### اللابات وبنك الأسئلة

الأقسام المقابلة المراجَعة في كتاب v1.1: [4.2 NTP](../ccna-200-301-v1.1/04-ip-services.md#topic-4.2) و[4.8 SSH](../ccna-200-301-v1.1/04-ip-services.md#topic-4.8) و[4.9 TFTP/FTP](../ccna-200-301-v1.1/04-ip-services.md#topic-4.9) و[2.8 الوصول الإداري](../ccna-200-301-v1.1/02-network-access.md#topic-2.8).

- [Lab 12-01: DHCP, DNS, NAT and NTP](../../../ccna/12-ip-services-dhcp-dns-nat-ntp/labs/ccna-lab-12-01-dhcp-dns-nat-ntp/README.md) — الأساسي، و[Lab 12-02: Multi-subnet NAT, NTP and syslog](../../../ccna/12-ip-services-dhcp-dns-nat-ntp/labs/ccna-lab-12-02-multi-subnet-nat-ntp-syslog/README.md) — المتوسط، و[Lab 12-03: IP services troubleshooting](../../../ccna/12-ip-services-dhcp-dns-nat-ntp/labs/ccna-lab-12-03-ip-services-troubleshooting/README.md) — المتقدم.
- [Lab 15-05: TFTP/FTP transfer analysis](../../../ccna/15-device-management/labs/ccna-lab-15-05-tftp-ftp-transfer-analysis/README.md) — المتقدم، و[Lab 15-02: Config archive and image lifecycle](../../../ccna/15-device-management/labs/ccna-lab-15-02-config-archive-image-lifecycle/README.md) — المتوسط.
- [Lab 20-01: Initial router setup](../../../ccna/20-router-fundamentals/labs/ccna-lab-20-01-initial-router-setup/README.md) — الأساسي، و[Lab 15-03: Management plane outage recovery](../../../ccna/15-device-management/labs/ccna-lab-15-03-mgmt-plane-outage-recovery/README.md) — المتقدم.
- بنك أسئلة v1.1: [4.2](../../../questions/ccna-200-301-v1.1/4.2.yaml) و[4.9](../../../questions/ccna-200-301-v1.1/4.9.yaml) و[2.8](../../../questions/ccna-200-301-v1.1/2.8.yaml). والوحدتان: [خدمات IP](../../../ccna/12-ip-services-dhcp-dns-nat-ntp/README.md) و[إدارة الأجهزة](../../../ccna/15-device-management/README.md).
- في هذا الكتاب: [4.1 المستخدمون المحليون وAAA](04-services-and-security.md#topic-4.1) و[4.2 SFTP وSCP](04-services-and-security.md#topic-4.2) و[5.6 Syslog](05-ai-operations-management.md#topic-5.6).

<a id="legacy-security-concepts-programs-passwords"></a>
### L1.8 — مفاهيم الأمان وعناصر برنامج الأمان وسياسة كلمات المرور (Security concepts, security program elements and password policy)

#### الشرح

> **من المنهج السابق:** في CCNA 200-301 v1.1 كان الهدف 5.1 «تعريف مفاهيم الأمان الأساسية (التهديدات، والثغرات، والاستغلال، وتقنيات التخفيف)»، والهدف 5.2 «وصف عناصر برنامج الأمان (توعية المستخدمين، والتدريب، والتحكم في الوصول المادي)»، والهدف 5.4 «وصف عناصر سياسة كلمات المرور مثل الإدارة والتعقيد وبدائل كلمات المرور (المصادقة متعددة العوامل، والشهادات، والقياسات الحيوية)». في v2.0 **حُذفت الثلاثة**، وبقيت أدوات الأمان العملية: المستخدمون المحليون وAAA (4.1)، وIPsec (4.5)، وقوائم التحكم (4.6)، وأمان الطبقة الثانية (4.7).

**المفاهيم الأربعة وعلاقتها.** **الأصل (Asset)** هو ما تحميه: بيانات، أو جهاز، أو خدمة. **الثغرة (Vulnerability)** ضعف في الأصل أو في طريقة استخدامه: برنامج غير محدث، أو كلمة مرور افتراضية، أو Port مفتوح بلا حاجة، أو موظف غير مدرب. **التهديد (Threat)** أي شيء قد يستغل الثغرة ويضر بالأصل: مهاجم، أو برنامج خبيث، أو حتى خطأ بشري أو كارثة طبيعية. **الاستغلال (Exploit)** الطريقة أو الأداة أو الكود الذي يستفيد من ثغرة معينة فعلاً. و**التخفيف (Mitigation)** الإجراء الذي يقلل احتمال الاستغلال أو أثره: تحديث، أو إعداد، أو ضابط تقني، أو تدريب. ويُعبَّر عن **الخطر (Risk)** عادة بأنه احتمال وقوع التهديد مضروباً في أثره. والهدف العام حماية **السرية (Confidentiality)** و**السلامة (Integrity)** و**التوافر (Availability)**، أي ثلاثي **CIA**.

**أنواع الهجمات التي كان يغطيها المنهج:** **حجب الخدمة (DoS)** وصورته الموزعة **DDoS** تستهدف التوافر. **الانتحال (Spoofing)** لعنوان IP أو MAC أو DHCP Server. **الانعكاس والتضخيم (Reflection/Amplification)**: يرسل المهاجم طلبات صغيرة بعنوان الضحية المنتحل إلى Servers تعيد ردوداً أكبر بكثير نحو الضحية، كما يحدث مع الـ Open DNS Resolvers والـ Open NTP Servers. **الرجل في المنتصف (Man-in-the-middle)** مثل تسميم ARP. **الاستطلاع (Reconnaissance)** لجمع المعلومات قبل الهجوم. **الـ Malware**: الفيروسات التي تحتاج إلى ملف تلتصق به، والديدان التي تنتشر وحدها، وأحصنة طروادة التي تتنكر في برنامج مفيد، وبرامج الفدية. **الهندسة الاجتماعية (Social engineering)** وأشهرها **الـ Phishing** بالبريد، وصوره الموجهة (Spear phishing) والموجهة للمديرين (Whaling) وبالهاتف (Vishing) وبالرسائل القصيرة (Smishing). **هجمات كلمات المرور**: التخمين، والقوة الغاشمة (Brute force)، والقاموس.

**عناصر برنامج الأمان.** التقنية وحدها لا تكفي، فأكثر الحوادث تبدأ بإنسان. **توعية المستخدمين (User awareness)** رسائل وحملات مستمرة تذكّر الجميع بالمخاطر، مثل حملات الـ Phishing التجريبية. **التدريب (Training)** تعليم رسمي أعمق لأدوار محددة: المطورون على البرمجة الآمنة، والمهندسون على تقوية الأجهزة. **التحكم في الوصول المادي (Physical access control)**: بطاقات الدخول، والأقفال، والكاميرات، وسجلات الزوار، و**المصيدة (Mantrap)** التي لا تفتح بابها الثاني حتى يُغلق الأول، لأن من يقف أمام الـ Console Port يستطيع استعادة كلمة المرور خلال دقائق.

**سياسة كلمات المرور.** **الإدارة (Management)**: من يملك كلمة المرور، وكيف تُخزن (مدير كلمات مرور لا ملف نصي)، وكيف تُغيّر عند مغادرة الموظف. **التعقيد (Complexity)**: الطول أهم عامل في مقاومة التخمين. والتوجهات الحديثة، مثل إرشادات NIST SP 800-63B، تفضل **الطول** والتحقق من كلمات المرور المسربة على قواعد التركيب المعقدة والتغيير الدوري الإجباري، لأن هذه تدفع المستخدمين إلى أنماط متوقعة. **البدائل**: **المصادقة متعددة العوامل (MFA)** تجمع عاملين من فئات مختلفة: **شيء تعرفه** (كلمة مرور)، و**شيء تملكه** (هاتف أو مفتاح أمان أو بطاقة ذكية)، و**شيء أنت عليه** (بصمة أو وجه). كلمتا مرور ليستا MFA لأنهما من الفئة نفسها. و**الشهادات الرقمية** تثبت الهوية بمفتاح خاص لا يغادر الجهاز، و**القياسات الحيوية (Biometrics)** مريحة لكنها لا تُغيّر إن سُربت.

| المفهوم | مثال في شبكة فرع |
|---|---|
| الأصل | الـ Router في الفرع وإعداده |
| الثغرة | Telnet مفعل وكلمة مرور ضعيفة |
| التهديد | مهاجم داخل الشبكة يلتقط الـ Packets |
| الاستغلال | التقاط كلمة مرور Telnet وتسجيل الدخول بها |
| التخفيف | SSH فقط، وكلمات مرور طويلة مخزنة بخوارزمية قوية، وAAA مع MFA |

#### مثال عملي

**تطبيق سياسة كلمات المرور على IOS:**

```text
R1(config)# security passwords min-length 12
R1(config)# enable algorithm-type scrypt secret CHANGE_ME_LAB_ONLY
R1(config)# username netadmin privilege 15 algorithm-type scrypt secret CHANGE_ME_LAB_ONLY
R1(config)# login block-for 120 attempts 3 within 60
R1(config)# login on-failure log
R1(config)# service password-encryption
R1(config)# line console 0
R1(config-line)# login local
R1(config-line)# exec-timeout 5 0
```

الشرح: `security passwords min-length` يرفض كلمات المرور الأقصر من 12 حرفاً. `algorithm-type scrypt` يخزن كلمة المرور بالنوع 9 (scrypt)، وهو أقوى بكثير من النوع 5 (MD5) ومن النوع 7 الذي يُفك بسهولة. `login block-for` يوقف قبول تسجيل الدخول 120 ثانية إن فشلت 3 محاولات خلال 60 ثانية، فيبطئ القوة الغاشمة. `service password-encryption` يخفي كلمات المرور القديمة من النوع 7 عن النظرة العابرة فقط ولا يُعد حماية حقيقية. و`exec-timeout` يغلق الـ Session المتروكة.

التحقق: `show running-config | include secret|username` يجب أن يظهر `secret 9` لا `password 7`، و`show login` يعرض حالة الحظر وعدد المحاولات.

**تمرين تحليل المخاطر:** موظف استقبال يترك حاسوبه مفتوحاً، وغرفة الشبكة بلا قفل، والـ Switches بكلمة المرور الافتراضية. رتّب المخاطر: غرفة الشبكة المفتوحة أخطرها، لأن الوصول المادي يتيح استعادة كلمات المرور عبر Console أو سرقة الجهاز. التخفيف: قفل وبطاقات وسجل دخول، ثم تغيير كلمات المرور الافتراضية بكلمات طويلة وAAA، ثم قفل الشاشة تلقائياً وتوعية الموظفين.

#### الأخطاء الشائعة

- **الخلط بين الثغرة والتهديد والاستغلال**: الثغرة ضعف، والتهديد من قد يستغله، والاستغلال الطريقة الفعلية.
- **اعتبار كلمة مرور ورمز PIN مصادقة متعددة العوامل**، وهما من فئة «شيء تعرفه».
- **الاعتماد على `service password-encryption`** كأنه تشفير قوي.
- **فرض تغيير كلمة المرور كل 30 يوماً** مع قواعد تركيب معقدة، فيكتبها المستخدمون على ورقة.
- **إهمال الأمان المادي** لأن «الـ Firewall قوي».

#### استكشاف الأعطال

- **مستخدم محظور من الدخول:** `show login` و`show login failures` تبين الحظر النشط ومصدر المحاولات الفاشلة. إن كانت المحاولات من عنوان غريب فهي هجوم تخمين.
- **قبول كلمة مرور قصيرة رغم السياسة:** `security passwords min-length` يطبق على كلمات المرور الجديدة فقط، فراجع الموجودة.
- **تسرب كلمات مرور من نسخة إعداد:** ابحث عن `password 7` في النسخ، واستبدلها بـ `secret` بخوارزمية قوية، وغيّر كلمات المرور نفسها لأنها صارت مكشوفة.
- **حملة تصيد ناجحة:** افحص سجلات الدخول لحسابات الضحايا، وأعد تعيين كلمات المرور، وفعّل MFA إن لم يكن مفعلاً.

#### نقاط مهمة للامتحان

هذه النقاط مهمة **لامتحانات الأمان مثل CyberOps وSecurity+** وللمقابلات، لا لامتحان v2.0:

- الثغرة ضعف، والتهديد ما قد يستغله، والاستغلال الأداة أو الطريقة، والتخفيف ما يقلل الخطر.
- ثلاثي CIA: السرية والسلامة والتوافر، وDoS يستهدف التوافر.
- تحتاج MFA إلى عاملين من فئتين مختلفتين: ما تعرفه، وما تملكه، وما أنت عليه.
- عناصر برنامج الأمان: توعية المستخدمين، والتدريب، والتحكم في الوصول المادي.
- على IOS: النوع 9 (scrypt) أقوى من 5 (MD5)، والنوع 7 ضعيف جداً.

#### أسئلة مراجعة

1. شركة تستخدم إصداراً قديماً من نظام تشغيل الـ Router فيه خلل معروف، ونُشر على الإنترنت Script يستغله. حدد الثغرة والاستغلال والتخفيف.
   <details><summary>الإجابة</summary>الثغرة هي الخلل في الإصدار القديم. الاستغلال هو الـ Script المنشور. التخفيف تحديث النظام إلى إصدار مصحح، ومؤقتاً تقييد الوصول إلى الخدمة المتأثرة بقوائم تحكم.</details>
2. موظف يدخل بكلمة مرور ثم برمز يصله في تطبيق على هاتفه. هل هذه MFA؟ ولماذا؟
   <details><summary>الإجابة</summary>نعم، لأن كلمة المرور شيء يعرفه، والهاتف الذي يستقبل الرمز شيء يملكه، فهما عاملان من فئتين مختلفتين.</details>
3. لماذا يُعد هجوم التضخيم عبر الـ Open DNS Resolvers خطيراً رغم أن المهاجم يرسل حركة قليلة؟
   <details><summary>الإجابة</summary>لأن المهاجم ينتحل عنوان الضحية ويرسل طلبات صغيرة تولد ردوداً أكبر بعشرات المرات، فتصل إلى الضحية حركة ضخمة من آلاف الـ Servers البريئة، فيُستنزف رابطها ويتأثر التوافر.</details>
4. مدير يقول: «لدينا Firewall ممتاز، فلا حاجة لأقفال على غرفة الشبكة». كيف ترد؟
   <details><summary>الإجابة</summary>الـ Firewall يحمي من الهجمات عبر الشبكة، لكن من يصل مادياً إلى الجهاز يستطيع وصل Console واستعادة كلمة المرور، أو سرقة الجهاز، أو وصل جهاز تجسس. التحكم في الوصول المادي عنصر أساسي في برنامج الأمان.</details>
5. ما أثر `login block-for 120 attempts 3 within 60`؟
   <details><summary>الإجابة</summary>إذا فشلت 3 محاولات تسجيل دخول خلال 60 ثانية، يتوقف الجهاز عن قبول محاولات الدخول لمدة 120 ثانية، فيصبح التخمين بالقوة الغاشمة بطيئاً جداً.</details>
6. لماذا تنصح الإرشادات الحديثة بكلمات مرور طويلة بدل التغيير الإجباري المتكرر؟
   <details><summary>الإجابة</summary>لأن الطول يزيد صعوبة التخمين أكثر من أي قاعدة تركيب، أما التغيير المتكرر فيدفع المستخدمين إلى تغييرات متوقعة مثل إضافة رقم في النهاية أو كتابة كلمة المرور على ورقة. يُفضل التغيير عند الاشتباه في التسرب، مع فحص كلمات المرور ضد القوائم المسربة.</details>

#### اللابات وبنك الأسئلة

الأقسام المقابلة المراجَعة في كتاب v1.1: [5.1](../ccna-200-301-v1.1/05-security-fundamentals.md#topic-5.1) و[5.2](../ccna-200-301-v1.1/05-security-fundamentals.md#topic-5.2) و[5.4](../ccna-200-301-v1.1/05-security-fundamentals.md#topic-5.4).

- [Lab 14-01: L2 security and device hardening](../../../ccna/14-network-security-fundamentals/labs/ccna-lab-14-01-l2-security-device-hardening/README.md) — الأساسي.
- [Lab 14-04: Security program and physical access](../../../ccna/14-network-security-fundamentals/labs/ccna-lab-14-04-security-program-physical-access/README.md) — الأساسي.
- [Lab 14-06: Branch threat model, VTI and L2 security](../../../ccna/14-network-security-fundamentals/labs/ccna-lab-14-06-branch-threat-model-vti-l2-security/README.md) — المتوسط.
- [Lab 14-03: L2 attack incident response](../../../ccna/14-network-security-fundamentals/labs/ccna-lab-14-03-l2-attack-incident-response/README.md) — المتقدم، و[Lab 14-07: Password policy, AAA, TACACS+ and RADIUS](../../../ccna/14-network-security-fundamentals/labs/ccna-lab-14-07-password-policy-aaa-tacacs-radius/README.md) — المتقدم.
- بنك أسئلة v1.1: [5.1](../../../questions/ccna-200-301-v1.1/5.1.yaml) و[5.2](../../../questions/ccna-200-301-v1.1/5.2.yaml) و[5.4](../../../questions/ccna-200-301-v1.1/5.4.yaml). والوحدة: [أساسيات أمن الشبكات](../../../ccna/14-network-security-fundamentals/README.md).
- في هذا الكتاب: [4.1 المستخدمون المحليون وAAA](04-services-and-security.md#topic-4.1) و[4.6 قوائم التحكم](04-services-and-security.md#topic-4.6) و[4.7.b فحص ARP الديناميكي](04-services-and-security.md#topic-4.7.b).

<a id="legacy-sdn-rest-json"></a>
### L1.9 — المتحكمات وSDN وواجهات REST وJSON وTerraform والذكاء التنبؤي (Controller-based networking, SDN, REST APIs, JSON, Terraform and predictive AI)

#### الشرح

> **من المنهج السابق:** كان المجال السادس في CCNA 200-301 v1.1 «الأتمتة وقابلية البرمجة» يضم: 6.1 أثر الأتمتة في إدارة الشبكة، و6.2 مقارنة الشبكات التقليدية بالشبكات القائمة على الـ Controller، و6.3 معمارية SDN (الطبقة العلوية والسفلية والـ Fabric، وفصل الـ Control Plane عن الـ Data Plane، والـ Northbound APIs والـ Southbound APIs)، و6.4 الذكاء الاصطناعي التوليدي والتنبؤي والتعلم الآلي، و6.5 خصائص الـ REST APIs (أنواع المصادقة، وCRUD، وأفعال HTTP، وترميز البيانات)، و6.6 التعرف على Ansible وTerraform، و6.7 مكونات بيانات JSON. في v2.0 حل الهدف 5.3 (أساليب الإدارة) محل 6.1 إلى 6.3، وحل 5.1 و5.2 (الذكاء الوكيلي واختيار التعليمة) محل 6.4، وصار 6.6 الهدف 5.5 «استخدام» Ansible، و**حُذف REST وJSON كلياً**، ولم يعد Terraform ولا الذكاء التنبؤي مذكورين.

**المستويات الثلاثة والـ Controller.** **الـ Data plane** يمرر الـ Packets والـ Frames: البحث في الـ Forwarding Table، وتغيير الـ Headers، وتطبيق قوائم التحكم. **الـ Control plane** يقرر: الـ Routing Protocols، وSTP، وARP، وبناء الجداول. **الـ Management plane** طريق المهندس: SSH وSNMP وSyslog. في الشبكة **التقليدية** يحمل كل جهاز Control Plane خاصاً به ويُدار وحده. في الشبكة **القائمة على الـ Controller** يُجمع جزء من التحكم أو كله في **Controller** مركزي يرى الشبكة كلها. للـ Controller **Northbound API** نحو التطبيقات والمهندسين، غالباً REST، و**Southbound APIs** نحو الأجهزة مثل OpenFlow وNETCONF وRESTCONF وOpFlex وSSH وSNMP. وفي معماريات الـ Fabric مثل SD-Access: **الطبقة السفلية (Underlay)** هي الشبكة الفيزيائية الموجهة التي توفر الوصول بين الأجهزة، و**الطبقة العلوية (Overlay)** هي Tunnels منطقية فوقها (VXLAN للـ Data Plane وLISP للـ Control Plane في SD-Access)، و**الـ Fabric** هو الكل معاً.

**REST.** الـ **REST API** تعمل فوق HTTP/HTTPS، وتتعامل مع **موارد (Resources)** لكل منها عنوان URI، وهي **عديمة الحالة (Stateless)**: كل طلب يحمل كل ما يحتاجه الـ Server بما فيه المصادقة. وتُطابق عمليات **CRUD** أفعال HTTP:

| CRUD | فعل HTTP | مثال |
|---|---|---|
| Create | POST | إنشاء VLAN جديدة |
| Read | GET | قراءة إعداد الـ Interfaces |
| Update | PUT (استبدال كامل) أو PATCH (تعديل جزئي) | تغيير وصف Interface |
| Delete | DELETE | حذف Static Route |

ورموز الاستجابة: **2xx نجاح** (200 OK، و201 Created، و204 No Content)، و**4xx خطأ من الـ Client** (400 Bad Request، و401 Unauthorized أي لم تثبت هويتك، و403 Forbidden أي هويتك معروفة لكن لا صلاحية، و404 Not Found)، و**5xx خطأ في الـ Server** (500). وأنواع المصادقة: **Basic** (اسم وكلمة مرور بترميز Base64، وهو ترميز لا تشفير، فلا يُستخدم إلا فوق HTTPS)، و**رمز الوصول (Bearer token)** يحصل عليه الـ Client مرة ويرسله في كل طلب، و**مفتاح API**، و**OAuth** للتفويض. وترميز البيانات يُحدد بترويستي `Content-Type` و`Accept`، وأشهره **JSON** ثم XML.

**JSON.** صيغة نصية لتبادل البيانات. **الكائن (Object)** بين قوسين معقوفين `{}` ويحتوي أزواج **مفتاح: قيمة** مفصولة بفواصل. **المفتاح** نص بين **علامتي تنصيص مزدوجتين** دائماً. **القيمة** واحدة من: نص بين علامتي تنصيص، أو رقم، أو `true`/`false`، أو `null`، أو كائن، أو **مصفوفة (Array)** بين قوسين مربعين `[]`. ولا تُسمح التعليقات ولا الفاصلة بعد آخر عنصر ولا علامات التنصيص المفردة.

**Terraform مقابل Ansible.** يعمل **Terraform** بأسلوب إعلاني (Declarative): تكتب الحالة المطلوبة بلغة **HCL**، فيقارنها بملف **الحالة (State)** ويعرض **خطة (`terraform plan`)** ثم **يطبقها (`terraform apply`)** عبر **مزودين (Providers)** يتحدثون مع الـ APIs الخاصة بالـ Controllers والسحابة. أما **Ansible** فيعمل بلا Agent ويدفع (Push) المهام عبر SSH أو الـ APIs بملفات YAML، وهو ما يطلبه v2.0 عملياً في 5.5.

**الذكاء التنبؤي والتعلم الآلي.** **التعلم الآلي (ML)** يتعلم الأنماط من البيانات بدل القواعد المكتوبة يدوياً: **الموجَّه (Supervised)** يتعلم من أمثلة معنونة (هذا عطل، وهذا طبيعي)، و**غير الموجَّه (Unsupervised)** يكتشف المجموعات والشذوذ دون عناوين. **الذكاء التنبؤي (Predictive AI)** يستخدم ذلك ليتوقع: امتلاء السعة، أو فشل مكون، أو تدهور تجربة المستخدم. أما **التوليدي (Generative AI)** فينتج محتوى جديداً، وهو ما بقي في v2.0 مع التطور إلى الوكيلي.

#### مثال عملي

**قراءة إعداد الـ Interfaces عبر RESTCONF** من Router يعمل بـ IOS XE بعد تفعيل `restconf` و`ip http secure-server` ومستخدم بصلاحية 15، مع إعداد AAA محلياً (`aaa new-model` ومصادقة وتفويض محليين)، وهو ما تشترطه أغلب الإصدارات. كلمة المرور تُطلب تفاعلياً لأن `-u` يأتي باسم المستخدم فقط:

```text
$ curl -k -u netadmin -H "Accept: application/yang-data+json" \
  https://198.51.100.10/restconf/data/ietf-interfaces:interfaces/interface=Loopback0
Enter host password for user 'netadmin':
```

الرد (مخرجات تمثيلية، رمز 200 OK):

```json
{
  "ietf-interfaces:interface": {
    "name": "Loopback0",
    "description": "Router ID",
    "type": "iana-if-type:softwareLoopback",
    "enabled": true,
    "ietf-ip:ipv4": {
      "address": [
        { "ip": "10.255.255.1", "netmask": "255.255.255.255" }
      ]
    }
  }
}
```

**تحليل البنية:** الكائن الخارجي له مفتاح واحد `ietf-interfaces:interface` (اسم نموذج YANG ثم اسم العقدة). قيمته كائن فيه `name` و`description` و`type` نصوص، و`enabled` قيمة منطقية `true` بلا علامات تنصيص، و`ietf-ip:ipv4` كائن فيه `address` وهي **مصفوفة** لأن الـ Interface قد تحمل أكثر من عنوان، وكل عنصر فيها كائن. لتغيير الوصف تُرسل `PATCH` إلى العنوان نفسه بجسم JSON فيه المفتاح الجديد فقط، والرد الناجح غالباً `204 No Content`.

```mermaid
flowchart TB
    APP["Apps, scripts, Ansible, Terraform"] -- "Northbound REST API" --> CTRL["Controller"]
    CTRL -- "Southbound: NETCONF, RESTCONF, SSH, SNMP, OpenFlow" --> DEV["Switches and routers"]
    subgraph FAB["Fabric"]
        OV["Overlay: VXLAN tunnels, LISP control"]
        UN["Underlay: routed physical network"]
    end
    DEV --> FAB
```

#### الأخطاء الشائعة

- **ظن أن Basic auth تشفير**: هي ترميز Base64 يُفك فوراً، ولا تُستخدم إلا فوق HTTPS.
- **الخلط بين 401 و403**: الأول لا هوية صحيحة، والثاني هوية بلا صلاحية.
- **كتابة JSON بعلامات تنصيص مفردة** أو بفاصلة بعد آخر عنصر، فيُرفض الجسم برمز 400.
- **استخدام PUT لتعديل حقل واحد**، فيُستبدل المورد كله وتضيع الحقول غير المذكورة. لتعديل جزئي استخدم PATCH.
- **الخلط بين الطبقة العلوية والسفلية**: السفلية الفيزيائية الموجهة، والعلوية الـ Tunnels فوقها.

#### استكشاف الأعطال

- **رمز 401:** تحقق من اسم المستخدم وكلمة المرور أو صلاحية الرمز، ومن أن الطلب يحمل الـ Authorization Header أصلاً.
- **رمز 404:** المسار في URI خاطئ، أو اسم النموذج أو الـ Interface غير صحيح (انتبه لحالة الأحرف وترميز `/` في أسماء الـ Interfaces مثل `GigabitEthernet1%2F0%2F1` حسب الـ Client).
- **رمز 415 أو 400:** الـ Header `Content-Type` غير صحيح أو JSON غير صالح. افحصه بمدقق JSON قبل الإرسال.
- **رفض الاتصال:** RESTCONF غير مفعل، أو HTTPS Server معطل، أو قائمة تحكم تمنع TCP 443.
- **الـ Controller يُظهر حالة تختلف عن الجهاز:** هذا انحراف إعداد بسبب تغيير يدوي من CLI، ويُحل بالمزامنة أو بإعادة تطبيق الحالة المطلوبة.

#### نقاط مهمة للامتحان

هذه النقاط مهمة **لامتحانات ENCOR وDevNet Associate** وللمقابلات، لا لامتحان v2.0 الذي يركز على أساليب الإدارة وAnsible والذكاء الوكيلي:

- عمليات CRUD: الإنشاء بـ POST، والقراءة بـ GET، والتحديث بـ PUT/PATCH، والحذف بـ DELETE.
- رموز الاستجابة: 200 OK، و201 Created، و204 No Content، و401 مصادقة، و403 صلاحية، و404 غير موجود.
- JSON: كائن `{}` ومصفوفة `[]`، والمفاتيح نصوص بعلامات مزدوجة، والقيم نص أو رقم أو true/false أو null أو كائن أو مصفوفة.
- الـ Northbound API نحو التطبيقات (REST)، والـ Southbound API نحو الأجهزة (NETCONF وRESTCONF وOpenFlow وغيرها).
- يعمل Terraform إعلانياً بملف حالة وplan/apply، ويعمل Ansible بلا Agent بملفات YAML.
- في SD-Access يُستخدم VXLAN للـ Data Plane في الطبقة العلوية، وLISP للـ Control Plane.

#### أسئلة مراجعة

1. يرسل Script طلباً إلى Controller ويتلقى 403. ما الذي تستنتجه، وما الذي لا تحتاج إلى فحصه؟
   <details><summary>الإجابة</summary>الـ Controller تعرّف على الهوية (المصادقة نجحت)، لكن هذا المستخدم أو الرمز لا يملك صلاحية العملية المطلوبة. لا داعي لفحص كلمة المرور، بل افحص الدور والصلاحيات.</details>
2. ما الخطأ في النص `{'name': 'Gi1', 'enabled': True,}` بوصفه JSON؟
   <details><summary>الإجابة</summary>ثلاثة أخطاء: علامات التنصيص المفردة بدل المزدوجة حول المفاتيح والنصوص، و`True` بحرف كبير والصحيح `true`، والفاصلة بعد آخر عنصر. الصحيح: `{"name": "Gi1", "enabled": true}`.</details>
3. تريد تعديل وصف Interface فقط عبر RESTCONF دون المساس بعناوينها. أي فعل تستخدم؟
   <details><summary>الإجابة</summary>PATCH، لأنه يدمج الحقول المرسلة مع المورد الموجود. PUT يستبدل المورد كاملاً، فقد يحذف العناوين إن لم تُرسل.</details>
4. في معمارية Controller، أداة Ansible تطلب من الـ Controller إنشاء VLAN، والـ Controller يطبقها على الـ Switches عبر NETCONF. حدد نوعي الـ API المستخدمين.
   <details><summary>الإجابة</summary>طلب Ansible إلى الـ Controller عبر الـ Northbound API (غالباً REST)، وتطبيق الـ Controller على الـ Switches عبر الـ Southbound API (NETCONF هنا).</details>
5. ما الفرق بين الذكاء التنبؤي والتوليدي في عمليات الشبكة؟ أعط مثالاً لكل منهما.
   <details><summary>الإجابة</summary>التنبؤي يتعلم من البيانات التاريخية ليتوقع حدثاً أو قيمة، مثل توقع امتلاء WAN Link بعد شهرين أو فشل وحدة بصرية تتدهور إشارتها. التوليدي ينتج محتوى جديداً، مثل تلخيص سجلات الحادثة أو كتابة مسودة Playbook.</details>
6. لماذا يحتاج Terraform إلى ملف حالة بينما لا يحتاج Ansible إليه عادة؟
   <details><summary>الإجابة</summary>لأن Terraform يقارن الحالة المطلوبة بما يعرف أنه أنشأه سابقاً ليحسب الفرق ويعرضه في الخطة ويعرف ما يجب حذفه. Ansible ينفذ مهام على الأجهزة ويتحقق من حالتها الحالية في كل تشغيل، فلا يحتفظ بسجل مركزي لما أنشأه.</details>

#### اللابات وبنك الأسئلة

الأقسام المقابلة المراجَعة في كتاب v1.1: [6.1](../ccna-200-301-v1.1/06-automation-and-programmability.md#topic-6.1) و[6.2](../ccna-200-301-v1.1/06-automation-and-programmability.md#topic-6.2) و[6.3.a](../ccna-200-301-v1.1/06-automation-and-programmability.md#topic-6.3.a) و[6.3.b](../ccna-200-301-v1.1/06-automation-and-programmability.md#topic-6.3.b) و[6.4](../ccna-200-301-v1.1/06-automation-and-programmability.md#topic-6.4) و[6.5](../ccna-200-301-v1.1/06-automation-and-programmability.md#topic-6.5) و[6.6](../ccna-200-301-v1.1/06-automation-and-programmability.md#topic-6.6) و[6.7](../ccna-200-301-v1.1/06-automation-and-programmability.md#topic-6.7).

- [Lab 17-02: JSON and YAML data models](../../../ccna/17-automation-and-programmability/labs/ccna-lab-17-02-json-yaml-data-models/README.md) — الأساسي، و[Lab 17-01: RESTCONF, Python and Ansible](../../../ccna/17-automation-and-programmability/labs/ccna-lab-17-01-restconf-python-ansible/README.md) — المتوسط، و[Lab 17-03: Config pipeline and rollback](../../../ccna/17-automation-and-programmability/labs/ccna-lab-17-03-config-pipeline-rollback/README.md) — المتقدم.
- [Lab 17-05: Controller NBI/SBI and planes](../../../ccna/17-automation-and-programmability/labs/ccna-lab-17-05-controller-nbi-sbi-planes/README.md) — الأساسي، و[Lab 17-06: Model-driven controller with RESTCONF/NETCONF](../../../ccna/17-automation-and-programmability/labs/ccna-lab-17-06-model-driven-controller-restconf-netconf/README.md) — المتوسط، و[Lab 17-07: SDN failure modes](../../../ccna/17-automation-and-programmability/labs/ccna-lab-17-07-sdn-failure-modes-copp-reconcile/README.md) — المتقدم.
- [Lab 17-08: AI/ML anomaly and GenAI review](../../../ccna/17-automation-and-programmability/labs/ccna-lab-17-08-ai-ml-anomaly-and-genai-review/README.md) — الأساسي، و[Lab 17-09: Predictive failure and capacity model](../../../ccna/17-automation-and-programmability/labs/ccna-lab-17-09-predictive-failure-and-capacity-model/README.md) — المتوسط.
- بنك أسئلة v1.1: [6.2](../../../questions/ccna-200-301-v1.1/6.2.yaml) و[6.3.b](../../../questions/ccna-200-301-v1.1/6.3.b.yaml) و[6.4](../../../questions/ccna-200-301-v1.1/6.4.yaml) و[6.5](../../../questions/ccna-200-301-v1.1/6.5.yaml) و[6.7](../../../questions/ccna-200-301-v1.1/6.7.yaml). والوحدات: [الأتمتة وقابلية البرمجة](../../../ccna/17-automation-and-programmability/README.md) و[ENCOR: REST APIs](../../../ccnp-enterprise/encor/17-rest-apis/README.md) و[ENCOR: NETCONF وRESTCONF](../../../ccnp-enterprise/encor/18-netconf-and-restconf/README.md).
- في هذا الكتاب: [5.3 أساليب الإدارة](05-ai-operations-management.md#topic-5.3) و[5.5 Ansible](05-ai-operations-management.md#topic-5.5) و[5.1 الذكاء الوكيلي](05-ai-operations-management.md#topic-5.1) و[5.2 اختيار التعليمة](05-ai-operations-management.md#topic-5.2).
