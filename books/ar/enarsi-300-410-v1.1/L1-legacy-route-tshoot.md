## موضوعات من المناهج السابقة: من ROUTE وTSHOOT إلى ENARSI (Legacy topics: ROUTE and TSHOOT)

يجمع هذا الجزء موضوعات كانت ضمن مناهج التوجيه المتقدم السابقة في Cisco، ثم خرجت من أهداف الامتحان الحالي **300-410 ENARSI v1.1**، ولا تظهر كذلك في أهداف **350-401 ENCOR v1.2**. مصدرها الأساسي جيل **CCNP Routing and Switching**، وبالتحديد امتحان **ROUTE 300-101** (ومن قبله ROUTE 642-902) الذي ركز على الإعداد، وامتحان **TSHOOT 300-135** (ومن قبله TSHOOT 642-832) الذي ركز على منهجية استكشاف الأعطال. وحين لا نستطيع الجزم بالإصدار الدقيق الذي تضمّن موضوعاً ما، نقول «إصدارات سابقة من المنهج» بدلاً من أن نخمّن.

**لا شيء في هذا الجزء مطلوب لامتحان 300-410 v1.1.** فإن كان هدفك الوحيد هو النجاح، فاقرأه بعد إنهاء الفصول الأربعة الأساسية. لكنه يستحق وقتك لثلاثة أسباب: أولاً، أسئلة المقابلات لوظائف مهندس الشبكات المتقدم ما زالت تسأل عن MSS وتجزئة الـ Packets وIPv6 Tunnels وNAT64؛ ثانياً، الشبكات الحقيقية ما زالت تحمل بقايا هذه التقنيات، فقد تجد Tunnel 6to4 منسياً أو هيكل NBMA قديماً تحوّل إلى DMVPN بنفس مشكلاته؛ ثالثاً، كثير منها لم يختفِ بل تغيّر شكله: مشكلات Frame Relay صارت مشكلات DMVPN، وEVN حل محله VRF-Lite التقليدي، ومنهجية TSHOOT ذابت في كل بند يبدأ بكلمة Troubleshoot. أما موضوعات الـ WANs الأساسية مثل HDLC وPPP وPPPoE وGRE ومفاهيم Frame Relay فمشروحة في الجزء الختامي من كتاب CCNA، فلن نكررها هنا بل نحيل إليها: [موضوعات CCNA السابقة في الـ WANs](../ccna-200-301-v1.1/L3-legacy-wan-management.md).

<a id="legacy-ip-tcp-udp-operations"></a>
### L1.1 — سلوك IP وTCP وUDP عبر الشبكة: ICMP والتجزئة وMSS والنوافذ والتجويع (IP, TCP and UDP operations: ICMP, fragmentation, MSS, windowing, starvation)

#### الشرح

> **من المنهج السابق:** كان منهج ROUTE 300-101 يبدأ بمجال «مبادئ الشبكات (Network Principles)» الذي طلب شرح عمليات IP (رسائل ICMP غير القابلة للوصول وإعادة التوجيه، والتجزئة في IPv4 وIPv6، وTTL)، وعمليات TCP (MSS والتأخير والنوافذ وحاصل ضرب الـ Bandwidth في التأخير والتزامن الشامل)، وعمليات UDP (التجويع والتأخير وRTP/RTCP)، ومشكلات عامة مثل التوجيه غير المتماثل والـ Flooding الـ Unicast. خرج هذا المجال من ENARSI، لكنه ما زال أساس فهم مشكلات الـ Tunnels في DMVPN.

**أولاً: ICMP ورسائل التحكم.** بروتوكول **ICMP** هو قناة الـ Router ليخبر المصدر بما حدث لحزمته. أهم الرسائل لمهندس التوجيه:

- **الوجهة غير قابلة للوصول (Destination Unreachable، النوع 3)**، وله رموز منها: الشبكة غير قابلة للوصول (الرمز 0)، والـ Host (1)، والـ Port (3)، و**التجزئة مطلوبة والعلم DF مرفوع (Fragmentation needed and DF set، الرمز 4)**. هذا الرمز الأخير هو أساس آلية **اكتشاف MTU المسار (Path MTU Discovery — PMTUD)**.
- **إعادة التوجيه (Redirect، النوع 5)**: يرسلها الـ Router حين يستقبل Packet على Interface ثم يعيد إرسالها من الـ Interface نفسها، فيخبر الـ Host بأن هناك Gateway أفضل في الشبكة نفسها.
- **انتهاء الوقت (Time Exceeded، النوع 11)**: حين يصل **TTL** إلى صفر. على هذه الرسالة يعتمد `traceroute`، وهي أيضاً العلامة الأولى لـ Routing Loop.

يتحكم IOS في هذه الرسائل بأوامر على الـ Interface مثل `no ip unreachables` و`no ip redirects`، وكثيراً ما تُطفأ على الـ Interfaces المواجهة للإنترنت لأسباب أمنية. لكن حجب رسائل «التجزئة مطلوبة» يكسر PMTUD، وهذا ما يقودنا إلى أشهر مشكلات الـ Tunnels.

**ثانياً: التجزئة في IPv4 وIPv6.** في **IPv4** يحق لأي Router في الطريق أن يجزّئ الـ Packet إذا كانت أكبر من MTU الـ Link التالية، ما لم يكن العلم **DF (Don't Fragment)** مرفوعاً، وعندها يُسقطها ويرسل رسالة ICMP النوع 3 الرمز 4. أما في **IPv6** فلا يجزّئ الـ Router أبداً؛ المصدر وحده يجزّئ باستخدام Header امتداد التجزئة، والـ Router يُسقط الـ Packet الكبيرة ويرسل **ICMPv6 Packet Too Big (النوع 2)**. والحد الأدنى لـ MTU في IPv6 هو **1280 بايت**. لهذا فإن حجب ICMPv6 بلا تمييز يكسر IPv6 فعلياً.

**ثالثاً: TCP وMSS.** **الحد الأقصى لحجم المقطع (Maximum Segment Size — MSS)** هو أكبر TCP Payload يقبلها الطرف، ويُعلن في SYN Packets. على Ethernet بـ MTU يساوي 1500 تكون MSS عادة **1460** بايت في IPv4 (1500 ناقص 20 لـ IP Header و20 لـ TCP Header) و**1440** في IPv6 (لأن IPv6 Header تبلغ 40 بايتاً). حين تمر الحركة في GRE Tunnel أو IPsec تُضاف Headers جديدة، فتصبح الـ Packet الكاملة أكبر من 1500، وإن كان PMTUD مكسوراً ظهرت الظاهرة الكلاسيكية: **الاتصال يبدأ ثم يتجمد**؛ صفحة الويب تفتح جزئياً، وSSH يعمل لكن نقل الملفات يتوقف. الحل المعتاد على Interface الـ Tunnel: خفض `ip mtu` ووضع `ip tcp adjust-mss` حتى يعدّل الـ Router قيمة MSS في SYN Packets العابرة.

**رابعاً: النوافذ وBDP.** يرسل TCP كمية من البيانات بقدر **نافذة الاستقبال (Receive window)** ثم ينتظر الإقرار. الحد الأقصى لحقل النافذة في الـ Header الأصلية 65,535 بايتاً. أما **حاصل ضرب الـ Bandwidth في التأخير (Bandwidth-Delay Product — BDP)** فهو كمية البيانات التي «تملأ الأنبوب» أثناء رحلة الذهاب والعودة. إذا كانت النافذة أصغر من BDP فلن يستغل TCP الـ Link مهما كانت سريعة. لذلك أضيف خيار **تحجيم النافذة (Window scaling)**، الموصوف حالياً في RFC 7323.

**خامساً: التزامن الشامل والتجويع.** حين يمتلئ Queue الـ Interface ويُسقط الـ Router كل ما يصل (**Tail drop**)، تفقد تدفقات TCP كثيرة حزماً في اللحظة نفسها، فتخفّض نوافذها معاً ثم ترفعها معاً، فيتذبذب الاستخدام بين ازدحام وفراغ. هذا هو **التزامن الشامل (TCP global synchronization)**، وعلاجه التقليدي **WRED** الذي يُسقط حزماً عشوائية مبكراً قبل امتلاء الـ Queue. أما **التجويع (Starvation)** فيحدث حين يتشارك TCP وUDP Queue مزدحماً: TCP يتراجع عند الفقد، وUDP لا يتراجع، فيستولي UDP تدريجياً على الـ Bandwidth ويُجوَّع TCP. والحل فصل الحركة في Queues مختلفة بـ Policy QoS.

**سادساً: UDP والوسائط الحية.** UDP بلا إقرارات ولا إعادة إرسال، فهو مناسب للصوت والفيديو حيث الـ Packet المتأخرة بلا قيمة. يحمل **RTP** الوسائط على Port زوجي عادةً، ويحمل **RTCP** تقارير الجودة على الـ Port الفردي التالي. وما يهم هنا هو **التأخير (Latency)** و**التذبذب (Jitter)** لا الموثوقية.

**سابعاً: مشكلات عامة.** **التوجيه غير المتماثل (Asymmetric routing)** يعني أن الذهاب والعودة يسلكان طريقين مختلفين؛ هذا مقبول للـ Routers لكنه يكسر الـ Firewalls ذات الحالة وNAT. ومن آثاره **الـ Flooding الـ Unicast (Unicast flooding)**: إذا لم يرَ Switch حركة عائدة من Host، تنتهي مدة عنوانه في جدول MAC (الافتراضي 300 ثانية) بينما يبقى سجل ARP على الـ Router (الافتراضي 4 ساعات)، فيُغرق الـ Switch الـ Frames إلى كل الـ Ports. و**الـ Packets خارج الترتيب (Out-of-order packets)** تظهر عند الـ Load Balancing Packet بـ Packet، فيظنها TCP فقداً ويعيد الإرسال.

| الظاهرة | السبب | العرَض الذي تراه | العلاج المعتاد |
|---|---|---|---|
| تجمد الاتصال عبر الـ Tunnel | Packets كبيرة مع DF وPMTUD مكسور | الـ Session تبدأ ثم تتوقف | `ip mtu` و`ip tcp adjust-mss` والسماح بـ ICMP النوع 3 الرمز 4 |
| ضعف الإنتاجية على Link بعيدة | النافذة أصغر من BDP | الـ Link غير مستغلة رغم غياب الازدحام | تحجيم النافذة على الأطراف |
| تذبذب الاستخدام | Tail drop وتزامن شامل | منحنى استخدام على شكل أسنان منشار | WRED |
| تراجع TCP أمام UDP | Queue مشترك مزدحم | تطبيقات TCP بطيئة | فصل الـ Queues بـ QoS |
| Flooding الـ Unicast | توجيه غير متماثل مع اختلاف مؤقتي MAC وARP | حركة غير متوقعة على كل الـ Ports | توحيد الـ Timers أو تصحيح التماثل |

#### مثال عملي

**حساب BDP:** Link 100 Mbps بتأخير ذهاب وعودة 50 ms:

- BDP = 100,000,000 × 0.05 ÷ 8 = **625,000 بايت**، أي أكبر كثيراً من 65,535.
- أقصى إنتاجية بنافذة 65,535 بايت دون تحجيم = 65,535 × 8 ÷ 0.05 ≈ **10.49 Mbps** فقط، أي نحو عُشر سرعة الـ Link.

**ضبط MSS على GRE Tunnel فوق IPsec** (مخرجات تمثيلية؛ حُذف أمر `tunnel protection ipsec profile` للاختصار):

```
interface Tunnel0
 ip address 10.255.0.1 255.255.255.0
 ip mtu 1400
 ip tcp adjust-mss 1360
 tunnel source GigabitEthernet0/0
 tunnel destination 198.51.100.2

R1# ping 10.255.0.2 size 1400 df-bit
!!!!!
R1# ping 10.255.0.2 size 1450 df-bit
.....
Success rate is 0 percent (0/5)
```

القيمة 1360 = 1400 − 20 (IP) − 20 (TCP). ونجاح 1400 مع DF وفشل 1450 يؤكد أن MTU الفعلي للـ Tunnel بين القيمتين، فتضيّق المجال بتجارب إضافية حتى تصل إلى القيمة الدقيقة.

#### الأخطاء الشائعة

- **حجب ICMP كله** على الـ Firewall، فيتعطل PMTUD وتتجمد الـ Sessions الكبيرة.
- **ضبط `ip mtu` دون `ip tcp adjust-mss`**، فتبقى الـ Hosts ترسل مقاطع كبيرة إن لم يعمل PMTUD.
- **الظن أن الـ Router يجزّئ IPv6 Packets** كما يفعل مع IPv4.
- **تفسير ضعف الإنتاجية على Link بعيدة بأنه ازدحام** والسبب الحقيقي نافذة TCP صغيرة.
- **ترك Redirects مفعّلة** على Interface يمر عليها توجيه مقصود يعود من الـ Interface نفسها، فيمتلئ المعالج والسجل بها، أو إطفاؤها دون فهم أثرها على الـ Hosts.

#### استكشاف الأعطال

1. اختبر MTU المسار بـ `ping` مع `size` و`df-bit`، وقلّص الحجم حتى تجد أكبر قيمة تنجح.
2. افحص `show interfaces tunnel 0` لترى قيمة MTU الفعلية للـ Tunnel.
3. تحقق من عدّادات ICMP المرسلة والمستقبلة في `show ip traffic`، وابحث عن رسائل Unreachable وفشل التجزئة.
4. للإنتاجية الضعيفة: احسب BDP وقارنه بنافذة TCP في التقاط الـ Packets.
5. للـ Flooding الـ Unicast: قارن مسار الذهاب والعودة بـ `traceroute` من الطرفين، وقارن مؤقت جدول MAC بمؤقت ARP.

#### نقاط مهمة للامتحان

هذه النقاط للمقابلات وللامتحانات المتقدمة، وليست من أهداف 300-410 v1.1:

- MSS على Ethernet = 1460 في IPv4 و1440 في IPv6؛ و`ip tcp adjust-mss` يعدّل SYN Packets العابرة.
- الـ Router لا يجزّئ IPv6؛ يرسل ICMPv6 Packet Too Big، والحد الأدنى لـ MTU هو 1280.
- ICMP النوع 3 الرمز 4 أساس PMTUD، والنوع 5 إعادة توجيه، والنوع 11 انتهاء TTL.
- BDP = الـ Bandwidth × زمن الذهاب والعودة؛ إن تجاوز النافذة احتجت تحجيم النافذة.
- التزامن الشامل سببه Tail drop وعلاجه WRED؛ والتجويع سببه اشتراك TCP وUDP في Queue مزدحم.

#### أسئلة مراجعة

1. مستخدمو فرع على DMVPN يفتحون صفحات الويب الصغيرة لكن تحميل الملفات يتوقف. ما أول ما تفحصه؟
   <details><summary>الإجابة</summary>MTU وMSS على الـ Tunnel. الـ Packets الكبيرة مع DF تتجاوز MTU الـ Tunnel بعد إضافة GRE Headers وIPsec، وإن كانت رسائل ICMP النوع 3 الرمز 4 محجوبة فلا يعرف المصدر أن عليه تصغير الـ Packets. الحل `ip mtu` و`ip tcp adjust-mss` على Interface الـ Tunnel.</details>
2. Link 1 Gbps بتأخير ذهاب وعودة 20 ms. ما BDP، وما أقصى إنتاجية بنافذة 65,535 بايت دون تحجيم؟
   <details><summary>الإجابة</summary>BDP = 1,000,000,000 × 0.02 ÷ 8 = 2,500,000 بايت. أقصى إنتاجية = 65,535 × 8 ÷ 0.02 ≈ 26.2 Mbps فقط، فتحجيم النافذة ضروري.</details>
3. لماذا يُعد حجب ICMPv6 بلا تمييز أخطر من حجب ICMP في IPv4؟
   <details><summary>الإجابة</summary>لأن الـ Routers لا تجزّئ IPv6، فإن حُجبت رسالة Packet Too Big لن يعرف المصدر أن عليه تصغير الـ Packets وستُسقط الـ Packets الكبيرة بصمت، فضلاً عن أن الـ Neighbor Discovery في IPv6 يعتمد على ICMPv6.</details>
4. ما الفرق بين التزامن الشامل والتجويع؟
   <details><summary>الإجابة</summary>التزامن الشامل يصيب تدفقات TCP كثيرة تفقد حزماً معاً بسبب Tail drop فتتراجع وتتقدم معاً. التجويع يحدث حين يتراجع TCP عند الفقد ولا يتراجع UDP في الـ Queue نفسه، فيستولي UDP على الـ Bandwidth.</details>
5. كيف يسبب التوجيه غير المتماثل إغراقاً الـ Unicast في الـ LAN؟
   <details><summary>الإجابة</summary>إذا كانت الحركة العائدة من الـ Host لا تمر بالـ Switch نفسه، تنتهي مدة عنوان MAC الخاص به في جدول الـ Switch (300 ثانية افتراضياً) بينما يبقى سجل ARP على الـ Router (4 ساعات)، فيرسل الـ Router Frames إلى MAC غير معروف لدى الـ Switch فيُغرقها إلى كل الـ Ports.</details>
6. لماذا قد يرسل الـ Router رسالة ICMP Redirect؟
   <details><summary>الإجابة</summary>لأنه استقبل Packet على Interface ثم قرر إعادة إرسالها من الـ Interface نفسها إلى Gateway أخرى في الشبكة نفسها، فيخبر الـ Host بأن تلك الـ Gateway طريق أفضل.</details>

#### اللابات وبنك الأسئلة

- [Lab CCNA 02-02: Ports النقل وMTU](../../../ccna/02-osi-and-tcpip-models/labs/ccna-lab-02-02-transport-ports-mtu/README.md) (intermediate).
- [Lab CCNA 02-04: تحليل اضطرابات TCP وUDP](../../../ccna/02-osi-and-tcpip-models/labs/ccna-lab-02-04-tcp-udp-impairment-analysis/README.md) (advanced).
- [Lab ENARSI 07-01: DMVPN المرحلة 3](../../../ccnp-enterprise/enarsi/07-vpn-technologies/labs/enarsi-lab-07-01-dmvpn-phase3/README.md) لتطبيق ضبط MTU وMSS على الـ Tunnels.
- وحدة [نماذج OSI وTCP/IP](../../../ccna/02-osi-and-tcpip-models/README.md) ووحدة [تقنيات VPN في ENARSI](../../../ccnp-enterprise/enarsi/07-vpn-technologies/README.md).
- الأقسام المرتبطة: [2.3.a GRE وmGRE](02-vpn-technologies.md#topic-2.3.a) و[2.3.c IPsec](02-vpn-technologies.md#topic-2.3.c) و[1.6 التوجيه بالـ Policies](01-layer3-technologies.md#topic-1.6).

<a id="legacy-ipv6-transition-tunnels"></a>
### L1.2 — أنفاق الانتقال إلى IPv6: اليدوي وGRE و6to4 وISATAP (IPv6 transition tunnels: manual, GRE, 6to4, ISATAP)

#### الشرح

> **من المنهج السابق:** شرح آليات الانتقال إلى IPv6 وإعداد أنفاقها كان ضمن مناهج ROUTE السابقة، ولا سيما ROUTE 642-902؛ ولا نجزم بمدى تغطيتها في 300-101. لا يذكرها ENARSI v1.1 ولا ENCOR v1.2؛ فالمنهج الحالي يفترض بيئة **مكدس مزدوج (Dual stack)** ويختبرك في توجيه IPv6 الأصلي عبر OSPFv3 وEIGRP وMP-BGP.

حين بدأ نشر IPv6 كانت معظم الشبكات الوسيطة، ومنها شبكات المزودين، تحمل IPv4 فقط. فظهرت ثلاث استراتيجيات للتعايش: **المكدس المزدوج** حيث يشغّل كل جهاز البروتوكولين معاً وهو الحل المفضل، و**الـ Tunnels (Tunneling)** حيث تُغلَّف IPv6 Packets داخل IPv4 لعبور جزر IPv4، و**الترجمة (Translation)** حيث تتحول الـ Packet من بروتوكول إلى آخر، وهي موضوع القسم التالي.

**أنواع الـ Tunnels في IOS:**

- **الـ Tunnel اليدوي (Manual / 6in4)**: Tunnel نقطة إلى نقطة تُعدّ فيه عناوين الطرفين يدوياً، وتُغلّف IPv6 Packet مباشرة داخل IPv4 برقم البروتوكول **41**. الوضع في IOS: `tunnel mode ipv6ip`. بسيط ومستقر، لكنه لا يحمل إلا IPv6.
- **GRE Tunnel**: الوضع الافتراضي `tunnel mode gre ip` يحمل IPv6 أيضاً إلى جانب بروتوكولات أخرى، ويضيف GRE Header فوق Header IPv4 (البروتوكول 47). يُفضّل حين تحمل أكثر من بروتوكول عبر الـ Tunnel نفسه.
- **Tunnel 6to4**: Tunnel **تلقائي** متعدد النقاط. تُشتق منه IPv6 Prefix من عنوان IPv4 العام للـ Router: الـ Prefix **`2002::/16`** يليها عنوان IPv4 مكتوباً بالست عشري (32 بتاً)، فيحصل كل موقع على Prefix **/48**. حين يريد الـ Router إرسال Packet إلى عنوان يبدأ بـ `2002:` يستخرج عنوان IPv4 للوجهة من البتات 17 إلى 48 ويبني الـ Tunnel آلياً. الوضع: `tunnel mode ipv6ip 6to4`، ويحتاج مساراً ساكناً يوجّه `2002::/16` إلى Interface الـ Tunnel. للوصول إلى IPv6 العادي احتاج 6to4 إلى **Routers وسيطة (Relays)**، وقد أُوقف استخدام عنوان الوسيط العام المشترك (Anycast) في **RFC 7526** عام **2015** بسبب مشكلات الأداء والموثوقية، وتُعد 6to4 اليوم تقنية متقادمة.
- **ISATAP Tunnel** (Intra-Site Automatic Tunnel Addressing Protocol): Tunnel تلقائي **داخل الموقع**، يجعل شبكة IPv4 المؤسسية كلها NBMA Link افتراضية لـ IPv6. معرّف الـ Interface يُبنى من `0000:5EFE` يليه عنوان IPv4 للـ Host. الوضع: `tunnel mode ipv6ip isatap`. ولأن IOS يكتم إعلانات الـ Router (RA) على Interfaces الـ Tunnels افتراضياً، يجب السماح بها بـ `no ipv6 nd ra suppress` حتى تحصل الـ Hosts على الـ Prefix.
- **Teredo**: يغلّف IPv6 داخل **UDP** (الـ Port 3544) ليعبر NAT، ويستخدم الـ Prefix `2001::/32`. كان يعمل أساساً على أنظمة الـ Hosts لا على الـ Routers، فنذكره للمعرفة فقط.

| الـ Tunnel | نقطة إلى نقطة أم تلقائي | الـ Encapsulation | الـ Prefix | الاستخدام النموذجي |
|---|---|---|---|---|
| يدوي 6in4 | نقطة إلى نقطة | IPv4 بروتوكول 41 | أي Prefix | ربط موقعين ثابتين |
| GRE | نقطة إلى نقطة | IPv4 + GRE (47) | أي Prefix | حمل بروتوكولات متعددة وRouting Protocols |
| 6to4 | تلقائي متعدد النقاط | IPv4 بروتوكول 41 | `2002::/16` | مواقع متفرقة بعناوين IPv4 عامة (متقادم) |
| ISATAP | تلقائي داخل الموقع | IPv4 بروتوكول 41 | أي /64 مع معرّف `0:5EFE:w.x.y.z` | IPv6 Hosts داخل شبكة IPv4 مؤسسية |
| Teredo | تلقائي عبر NAT | IPv4 + UDP 3544 | `2001::/32` | Hosts خلف NAT (من جهة الـ Host) |

```mermaid
flowchart LR
    A["IPv6 island A"] --> R1["R1 dual stack"]
    R1 -->|"IPv6 inside IPv4 protocol 41"| N["IPv4-only core"]
    N --> R2["R2 dual stack"]
    R2 --> B["IPv6 island B"]
```

#### مثال عملي

**Tunnel 6to4 بين موقعين** (العناوين من نطاقات التوثيق لأغراض الـ Lab فقط؛ في الواقع يحتاج 6to4 عناوين IPv4 عامة قابلة للتوجيه). R1 عنوانه الخارجي `192.0.2.1` = `C000:0201` بالست عشري، فبادئته `2002:C000:0201::/48`. وR2 عنوانه `198.51.100.1` = `C633:6401`، فبادئته `2002:C633:6401::/48`.

```
! R1
ipv6 unicast-routing
interface GigabitEthernet0/0
 ip address 192.0.2.1 255.255.255.0
interface GigabitEthernet0/1
 ipv6 address 2002:C000:201:1::1/64
interface Tunnel0
 no ip address
 ipv6 address 2002:C000:201::1/64
 tunnel source GigabitEthernet0/0
 tunnel mode ipv6ip 6to4
ipv6 route 2002::/16 Tunnel0

R1# ping 2002:C633:6401:1::1 source GigabitEthernet0/1
!!!!!
```

مخرجات تمثيلية. لاحظ أن الـ Tunnel لا يحتوي `tunnel destination`؛ الوجهة تُستخرج من عنوان IPv6 نفسه. ولو كان الـ Tunnel يدوياً لكتبنا `tunnel mode ipv6ip` مع `tunnel destination 198.51.100.1` وأي IPv6 Prefix نختارها للـ Tunnel، مثل Prefix من `2001:db8::/32`.

#### الأخطاء الشائعة

- **وضع `tunnel destination` على Tunnel 6to4** أو نسيان المسار الساكن `2002::/16` نحو الـ Tunnel.
- **خطأ في تحويل IPv4 إلى ست عشري**، فلا تطابق الـ Prefix عنوان الـ Router الحقيقي.
- **نسيان `no ipv6 nd ra suppress` في ISATAP** فلا تحصل الـ Hosts على Prefix.
- **اختلاف وضع الـ Tunnel بين الطرفين**، كأن يكون أحدهما `gre ip` والآخر `ipv6ip`، فيبقى الـ Tunnel `up` ولا تعبر الحركة.
- **حجب بروتوكول IP رقم 41** في Firewall أو ACL على الطريق فيسقط كل شيء رغم أن ping بين عنواني IPv4 ينجح.

#### استكشاف الأعطال

1. `show interfaces tunnel 0`: هل الـ Interface `up/up`؟ وما وضع الـ Tunnel والمصدر؟
2. `show ipv6 interface tunnel 0`: هل العنوان صحيح؟ وفي ISATAP هل RA مكتومة؟
3. `ping` بين عنواني IPv4 للطرفين لإثبات أن الشبكة الحاملة سليمة.
4. افحص ACLs على الطريق بحثاً عن حجب البروتوكول 41 أو 47.
5. `show ipv6 route` للتحقق من وجود `2002::/16` نحو الـ Tunnel، ثم `debug tunnel` في الـ Lab فقط.

#### نقاط مهمة للامتحان

هذه نقاط معرفية للمقابلات، وليست من أهداف 300-410 v1.1:

- الاستراتيجيات ثلاث: المكدس المزدوج (المفضل)، والـ Tunnels، والترجمة.
- 6in4 و6to4 وISATAP تستخدم IPv4 بروتوكول **41**، وGRE يستخدم **47**، وTeredo يستخدم UDP **3544**.
- 6to4 يستخدم `2002::/16` + عنوان IPv4 العام = Prefix /48 للموقع، ويحتاج مساراً ساكناً نحو الـ Tunnel.
- ISATAP يبني معرّف الـ Interface من `0:5EFE` + عنوان IPv4، ويحتاج `no ipv6 nd ra suppress`.
- الـ Tunnels التلقائية لا تحتوي `tunnel destination`.

#### أسئلة مراجعة

1. ما Prefix 6to4 لـ Router عنوانه العام `203.0.113.2`؟
   <details><summary>الإجابة</summary>`203.0.113.2` = `CB00:7102` بالست عشري، فالـ Prefix `2002:CB00:7102::/48`.</details>
2. Tunnel 6in4 حالته `up/up` لكن ping عبره يفشل، بينما ping بين عنواني IPv4 للطرفين ينجح. ما السبب المرجح؟
   <details><summary>الإجابة</summary>جهاز على الطريق يحجب البروتوكول 41، أو نقص مسار IPv6 نحو الـ Tunnel، أو عدم تطابق وضع الـ Tunnel على الطرفين. ping بين عنواني IPv4 يستخدم ICMP لا البروتوكول 41، فلا يُثبت أن الـ Tunnel يعبر.</details>
3. لماذا تحتاج ISATAP إلى `no ipv6 nd ra suppress`؟
   <details><summary>الإجابة</summary>لأن IOS يكتم إعلانات الـ Router على Interfaces الـ Tunnels افتراضياً، والـ Hosts في ISATAP تحتاج إلى RA لتعرف الـ Prefix وتكوّن عناوينها.</details>
4. متى تختار GRE Tunnel بدلاً من 6in4 لحمل IPv6؟
   <details><summary>الإجابة</summary>حين تحتاج إلى حمل أكثر من بروتوكول عبر الـ Tunnel نفسه (مثل IPv4 وIPv6 معاً)، مع قبول GRE Header الإضافية التي تقلل MTU المتاح قليلاً.</details>
5. لماذا يُعد 6to4 تقنية متقادمة اليوم؟
   <details><summary>الإجابة</summary>لأنه يعتمد على عناوين IPv4 عامة وعلى Routers وسيطة عامة لا يتحكم فيها المشغّل، وقد سبب ذلك مشكلات أداء وموثوقية أدت إلى إيقاف استخدام عنوان الوسيط المشترك، بينما صار المكدس المزدوج والنقل الأصلي لـ IPv6 متاحين على نطاق واسع.</details>

#### اللابات وبنك الأسئلة

- لا يوجد في المستودع Lab مخصص لـ Tunnels الانتقال؛ أقرب الـ Labs: [Lab CCNA 04-01: عنونة المكدس المزدوج](../../../ccna/04-ipv4-and-ipv6-addressing/labs/ccna-lab-04-01-dual-stack-addressing/README.md) (fundamentals) و[Lab CCNA 04-03: استكشاف أعطال المكدس المزدوج](../../../ccna/04-ipv4-and-ipv6-addressing/labs/ccna-lab-04-03-dual-stack-troubleshooting/README.md) (advanced).
- [Lab ENCOR 08-01: VRF-Lite وGRE وIPsec VTI](../../../ccnp-enterprise/encor/08-vrf-gre-and-ipsec/labs/encor-lab-08-01-vrf-lite-gre-ipsec-vti/README.md) لممارسة إعداد الـ Tunnels.
- وحدة [عنونة IPv4 وIPv6](../../../ccna/04-ipv4-and-ipv6-addressing/README.md).
- الأقسام المرتبطة: [1.10.a عائلات عناوين OSPF](01-layer3-technologies.md#topic-1.10.a) و[1.11.a عائلات عناوين BGP](01-layer3-technologies.md#topic-1.11.a) و[2.3.a GRE وmGRE](02-vpn-technologies.md#topic-2.3.a) و[GRE Tunnels في كتاب CCNA](../ccna-200-301-v1.1/L3-legacy-wan-management.md#legacy-gre-tunnels).

<a id="legacy-nat64-nptv6"></a>
### L1.3 — ترجمة IPv6 إلى IPv4 وترجمة بادئات IPv6: NAT64 وDNS64 وNPTv6 (NAT64, DNS64 and NPTv6)

#### الشرح

> **من المنهج السابق:** كان منهج ROUTE 300-101 يطلب وصف الـ NAT لـ IPv6، وتحديداً **NAT64** و**NPTv6**، ضمن موضوعات الانتقال إلى IPv6 وخدمات الشبكة. لا يذكرهما ENARSI v1.1، ويقتصر ENCOR v1.2 على إعداد NAT/PAT لـ IPv4.

الـ Tunnels تربط جزر IPv6 عبر IPv4، لكنها لا تحل مشكلة أخرى: **Host يملك IPv6 فقط يريد الوصول إلى Server يملك IPv4 فقط**. هنا نحتاج إلى **الترجمة**، أي تحويل IPv6 Header إلى IPv4 Header والعكس.

**المحاولة الأولى: NAT-PT.** عُرّف **NAT-PT** في RFC 2766 ليترجم بين البروتوكولين، لكنه عانى من مشكلات كثيرة مع DNS والتطبيقات، فنقلته IETF إلى الحالة **التاريخية (Historic)** في RFC 4966. إن رأيته في إعداد قديم فاعلم أنه لا يُستخدم في التصاميم الجديدة.

**NAT64 بنوعيه:** حل محله **NAT64** الذي يترجم الـ Headers وفق قواعد ترجمة IP/ICMP، ويمثل كل عنوان IPv4 داخل عالم IPv6 بتضمينه في **NAT64 Prefix**. الـ Prefix المعروفة عالمياً هي **`64:ff9b::/96`**، ويمكن استخدام Prefix خاصة بالمؤسسة من نطاقها. مثال: الـ Server `198.51.100.10` يظهر للـ Host بالعنوان `2001:db8:64::c633:640a` إذا كانت الـ Prefix `2001:db8:64::/96`.

- **NAT64 عديم الحالة (Stateless)**: ترجمة واحد إلى واحد بين عنوان IPv6 وعنوان IPv4، بلا جدول Sessions. يحتاج كل IPv6 Host مترجَم عنواناً خاصاً به من IPv4، فلا يوفّر عناوين IPv4، لكنه قابل للتوسع ويسمح ببدء الاتصال من الاتجاهين.
- **NAT64 ذو الحالة (Stateful)**: يحتفظ الـ Router بجدول Sessions، ويُخفي كثيراً من IPv6 Hosts خلف مجموعة صغيرة من عناوين IPv4 مع **التحميل الزائد (Overload)**، كما يفعل PAT. هذا هو الشائع لتمكين شبكة IPv6 فقط من الوصول إلى خدمات IPv4، ويبدأ الاتصال عادة من جهة IPv6.

**DNS64:** الـ Host الذي يملك IPv6 فقط يسأل عن سجل AAAA، والـ Server البعيد ليس لديه إلا سجل A. فيأتي **DNS64**: DNS Server يصطنع سجل AAAA بدمج NAT64 Prefix مع عنوان IPv4 من سجل A. فيرسل الـ Host إلى هذا العنوان المصطنع، ويوجّهه المسار إلى NAT64 Router الذي يترجمه. لذلك يعمل NAT64 ذو الحالة وDNS64 معاً في العادة.

**NPTv6:** شيء مختلف تماماً. **ترجمة IPv6 Prefixes إلى IPv6 (IPv6-to-IPv6 Network Prefix Translation — NPTv6)** موصوفة في **RFC 6296** بوصفها وثيقة **تجريبية (Experimental)**. تستبدل Prefix داخلية بـ Prefix خارجية **بنفس الطول** بطريقة عديمة الحالة وواحد إلى واحد، وتعدّل جزءاً من العنوان بحيث **يبقى مجموع التحقق (Checksum) لـ TCP Headers وUDP صحيحاً** دون إعادة حسابه (Checksum-neutral). لا ترجمة للـ Ports ولا جدول Sessions. استخدامها النموذجي: موقع متعدد المزودين يريد عناوين داخلية ثابتة لا تتغير حين يغيّر مزوده.

| الآلية | من → إلى | حالة | يوفّر عناوين؟ | ملاحظة |
|---|---|---|---|---|
| NAT-PT | IPv6 ↔ IPv4 | ذو حالة | نعم | تاريخي (RFC 4966)، لا يُستخدم |
| NAT64 عديم الحالة | IPv6 ↔ IPv4 | بلا حالة | لا | واحد إلى واحد، اتصال في الاتجاهين |
| NAT64 ذو الحالة | IPv6 → IPv4 | ذو حالة | نعم (Overload) | يعمل مع DNS64 |
| NPTv6 | IPv6 ↔ IPv6 | بلا حالة | لا | Prefix بنفس الطول، تجريبي (RFC 6296) |

```mermaid
sequenceDiagram
    participant H as "IPv6-only host"
    participant D as "DNS64"
    participant N as "NAT64 router"
    participant S as "IPv4 server 198.51.100.10"
    H->>D: AAAA query for app.example.com
    D-->>H: synthesized 2001:db8:64::c633:640a
    H->>N: IPv6 packet to 2001:db8:64::c633:640a
    N->>S: IPv4 packet from pool to 198.51.100.10
    S-->>N: IPv4 reply
    N-->>H: IPv6 reply
```

#### مثال عملي

**NAT64 ذو الحالة على IOS XE** (الصياغة قد تختلف حسب الإصدار والمنصة؛ مخرجات تمثيلية):

```
ipv6 unicast-routing
interface GigabitEthernet0/0
 description IPv6-only LAN
 ipv6 address 2001:db8:10::1/64
 nat64 enable
interface GigabitEthernet0/1
 description IPv4 side
 ip address 203.0.113.1 255.255.255.0
 nat64 enable
!
ipv6 access-list NAT64-SRC
 permit ipv6 2001:db8:10::/64 any
nat64 prefix stateful 2001:db8:64::/96
nat64 v4 pool POOL64 203.0.113.10 203.0.113.20
nat64 v6v4 list NAT64-SRC pool POOL64 overload

R1# show nat64 translations
Proto  Original IPv4         Translated IPv4
       Translated IPv6       Original IPv6
tcp    198.51.100.10:443     [2001:db8:64::c633:640a]:443
       203.0.113.10:1024     [2001:db8:10::25]:51544
```

نتأكد من التحويل: `198.51.100.10` = `C633:640A`، فالعنوان المضمّن `2001:db8:64::c633:640a`. ونلاحظ أن الـ Host `2001:db8:10::25` ظهر للـ Server بالعنوان `203.0.113.10` من المجموعة مع Port مترجم، تماماً كما في PAT.

#### الأخطاء الشائعة

- **الخلط بين NAT64 وNPTv6**: الأول يغير البروتوكول، والثاني يبقى في IPv6 ويغير الـ Prefix فقط.
- **تشغيل NAT64 ذي الحالة دون DNS64**، فلا يعرف الـ Host أي عنوان IPv6 يستخدم للوصول إلى IPv4 Server.
- **نسيان توجيه NAT64 Prefix** نحو Router الترجمة داخل شبكة IPv6.
- **اختيار اثنين من الـ Prefixes بطولين مختلفين في NPTv6**؛ الترجمة تتطلب الطول نفسه.
- **ظن أن NPTv6 أداة أمان** مثل PAT؛ هي ترجمة واحد إلى واحد لا تخفي الـ Hosts ولا تحتفظ بحالة.

#### استكشاف الأعطال

1. من الـ Host: هل يعود DNS64 بسجل AAAA مصطنع يبدأ بـ NAT64 Prefix الصحيحة؟
2. `show ipv6 route` على IPv6 Routers: هل الـ Prefix `/96` موجهة نحو Router NAT64؟
3. `show nat64 translations` و`show nat64 statistics`: هل تُنشأ الـ Sessions؟ وهل نفدت عناوين المجموعة؟
4. تحقق من وجود `nat64 enable` على الـ Interfaces الاثنين، ومن أن الـ ACL تطابق عناوين المصدر.
5. في NPTv6: قارن طولي الـ Prefixes الاثنين، وتحقق من أن الحركة العائدة تصل إلى الـ Interface الخارجية نفسها.

#### نقاط مهمة للامتحان

هذه نقاط للمقابلات وللمعرفة العامة، وليست من أهداف 300-410 v1.1:

- الـ Prefix المعروفة لـ NAT64 هي `64:ff9b::/96`، ويُضمَّن عنوان IPv4 في آخر 32 بتاً.
- NAT64 عديم الحالة واحد إلى واحد، وذو الحالة يستخدم Overload ويعمل مع DNS64.
- NAT-PT نُقل إلى Historic في RFC 4966 ولا يُستخدم.
- NPTv6 (RFC 6296، تجريبي) ترجمة Prefix إلى Prefix بنفس الطول، عديمة الحالة، محايدة لمجموع التحقق.

#### أسئلة مراجعة

1. شبكة IPv6 فقط تريد الوصول إلى مواقع ويب IPv4. ما المكونان اللازمان؟
   <details><summary>الإجابة</summary>NAT64 ذو الحالة على Router الحافة لترجمة الـ Packets مع Overload على مجموعة IPv4، وDNS64 لاصطناع سجلات AAAA من سجلات A باستخدام NAT64 Prefix.</details>
2. ما العنوان المضمّن للـ Server `192.0.2.20` مع الـ Prefix `64:ff9b::/96`؟
   <details><summary>الإجابة</summary>`192.0.2.20` = `C000:0214`، فالعنوان `64:ff9b::c000:214`.</details>
3. مؤسسة متعددة المزودين تريد عناوين IPv6 داخلية ثابتة مستقلة عن المزود. أي تقنية تناسب، ولماذا ليست NAT64؟
   <details><summary>الإجابة</summary>NPTv6، لأنها تترجم الـ Prefix الداخلية إلى Prefix المزود بنفس الطول وتبقى الحركة IPv6. NAT64 يترجم إلى IPv4 وهذا ليس المطلوب.</details>
4. لماذا لا يوفّر NAT64 عديم الحالة عناوين IPv4؟
   <details><summary>الإجابة</summary>لأنه يربط كل عنوان IPv6 بعنوان IPv4 واحد إلى واحد دون مشاركة أو ترجمة Ports، فيحتاج عدد عناوين IPv4 بقدر الـ Hosts المترجمة.</details>
5. ما معنى أن NPTv6 «محايد لمجموع التحقق»؟
   <details><summary>الإجابة</summary>أنه يعدّل بتات في العنوان المترجم بحيث يبقى مجموع التحقق لـ Headers الطبقة الرابعة (TCP وUDP) صحيحاً دون إعادة حسابه، فلا يحتاج الـ Router إلى تعديل Header النقل.</details>

#### اللابات وبنك الأسئلة

- لا يوجد في المستودع Lab مخصص لـ NAT64 أو NPTv6؛ أقرب الـ Labs: [Lab CCNA 12-01: DHCP وDNS وNAT وNTP](../../../ccna/12-ip-services-dhcp-dns-nat-ntp/labs/ccna-lab-12-01-dhcp-dns-nat-ntp/README.md) (fundamentals) و[Lab CCNA 12-03: استكشاف أعطال خدمات IP](../../../ccna/12-ip-services-dhcp-dns-nat-ntp/labs/ccna-lab-12-03-ip-services-troubleshooting/README.md) (advanced).
- وحدة [خدمات IP: DHCP وDNS وNAT وNTP](../../../ccna/12-ip-services-dhcp-dns-nat-ntp/README.md).
- الأقسام المرتبطة: [4.4 DHCP لـ IPv4 وIPv6](04-infrastructure-services.md#topic-4.4) و[3.2.b مرشح حركة IPv6](03-infrastructure-security.md#topic-3.2.b) و[NAT/PAT في كتاب ENCOR](../encor-350-401-v1.2/03-infrastructure.md#topic-3.3.b).

<a id="legacy-frame-relay-nbma-routing"></a>
### L1.4 — التوجيه فوق Frame Relay وشبكات NBMA: الأفق المنقسم والـ DR والخرائط (Routing over Frame Relay and NBMA: split horizon, DR placement, mappings)

#### الشرح

> **من المنهج السابق:** كان منهج ROUTE 300-101 يطلب شرح Frame Relay (عملياته، والـ Interfaces نقطة إلى نقطة ومتعددة النقاط)، وكانت مناهج ROUTE الأقدم تتعمق في إعداد OSPF وEIGRP فوقه. خرج Frame Relay من كل المناهج الحالية، وبقيت في ENARSI v1.1 أنواع شبكات OSPF غير البثية ومتعددة النقاط (1.10.c) والأفق المنقسم (1.3) لأن DMVPN يعيد إنتاج المشكلات نفسها. مفاهيم Frame Relay الأساسية (DLCI وLMI وPVC) مشروحة في [القسم L3.5 من كتاب CCNA](../ccna-200-301-v1.1/L3-legacy-wan-management.md#legacy-frame-relay-legacy-wan)، ونركز هنا على مشكلات التوجيه فوقه.

**ما المقصود بـ NBMA؟** الشبكة **متعددة الوصول غير البثية (Non-Broadcast Multi-Access — NBMA)** شبكة يمكن فيها لجهاز واحد أن يصل إلى عدة أجهزة عبر Interface واحدة، لكنها لا تدعم الـ Broadcast بطبيعتها. في Frame Relay كل اتصال افتراضي دائم (PVC) يُعرَّف محلياً برقم **DLCI**، وإن أرسل الـ Router Packet Broadcast أو Multicast فلا توجد «وسيلة» واحدة تصل إلى الجميع؛ يجب أن **ينسخها** الـ Router على كل PVC. وهذا أصل كل المشكلات.

**تحويل العناوين:** يحتاج الـ Router إلى ربط عنوان IP التالي بـ DLCI المحلي. يتم ذلك ديناميكياً عبر **Inverse ARP**، أو يدوياً بالأمر `frame-relay map ip <address> <dlci> broadcast`. الكلمة **`broadcast`** هنا حاسمة: بدونها لا يرسل الـ Router Packets الـ Multicast على هذا الـ PVC، فلا تصل تحية OSPF أو EIGRP، ولا تتكون الجوارات. (المقابل في DMVPN هو `ip nhrp map multicast`.)

**Topology المحور والأطراف (Hub-and-spoke):** التصميم الأشيع كان موقعاً رئيسياً (Hub) له PVC إلى كل فرع (Spoke)، دون PVC بين الفروع. على المحور Interface واحدة **متعددة النقاط (Multipoint)** تصل إلى كل الفروع. هنا تظهر ثلاث مشكلات كلاسيكية:

1. **الأفق المنقسم في EIGRP**: المحور يتعلم مسار الفرع A على الـ Interface المتعددة، ثم يمنعه الأفق المنقسم من إعلانه على الـ Interface نفسها، فلا يصل إلى الفرع B. الحل: `no ip split-horizon eigrp <AS>` على Interface المحور، أو تقسيم الـ Interface إلى **Interfaces فرعية نقطة إلى نقطة (Point-to-point subinterfaces)** لكل منها PVC واحد، فيصبح كل فرع على «Interface» مختلفة ولا يتدخل الأفق المنقسم. (أما RIP فالأفق المنقسم يُطفأ افتراضياً على الـ Interfaces الفيزيائية المغلفة بـ Frame Relay في كثير من إصدارات IOS، لكن لا تعتمد على ذلك دون تحقق.)
2. **انتخاب الـ DR في OSPF**: النوع الافتراضي لشبكة OSPF على Interface Frame Relay الفيزيائية أو المتعددة هو **غير البثي (Non-broadcast)**؛ لا يرسل التحية إلى `224.0.0.5` بل يحتاج إلى تعريف الـ Neighbors يدوياً بالأمر `neighbor`، وينتخب DR وBDR. وإن فاز فرع بدور DR وهو لا يرى بقية الفروع مباشرة، تنهار قاعدة البيانات. لذلك يجب أن يكون **المحور هو الـ DR**، وتُضبط أولوية الفروع على صفر بـ `ip ospf priority 0`.
3. **الـ Next Hop**: في شبكة non-broadcast أو broadcast تبقى الـ Next Hop لمسار الفرع A عند الفرع B هي عنوان الفرع A نفسه، فيحتاج B إلى خريطة نحو عنوان A عبر DLCI المحور، وإلا لم يعرف كيف يرسل.

**أنواع شبكات OSPF على Frame Relay:**

| النوع | كيف يُكتشف الـ Neighbor | DR/BDR | مؤقتا التحية والوفاة | ملاحظة |
|---|---|---|---|---|
| Non-broadcast (افتراضي على الفيزيائية والمتعددة) | يدوياً بـ `neighbor` | نعم | 30 / 120 | المحور يجب أن يكون DR |
| Broadcast | Multicast (يحتاج `broadcast` في الخرائط) | نعم | 10 / 40 | يتطلب شبكة كاملة أو ضبط الأولويات |
| Point-to-multipoint | Multicast | لا | 30 / 120 | يعلن Host Routes /32 ويحل مشكلة الـ Next Hop |
| Point-to-multipoint non-broadcast | يدوياً | لا | 30 / 120 | للحالات التي لا يتوفر فيها Broadcast |
| Point-to-point (افتراضي على الـ Interfaces الفرعية p2p) | Multicast | لا | 10 / 40 | أبسط الحلول، بـ Subnet لكل PVC |

**الـ Bandwidth في EIGRP:** يحدد EIGRP افتراضياً سقف ما يستهلكه من عرض نطاق الـ Interface لرسائله بـ **50%** من قيمة `bandwidth`. على Interface متعددة النقاط يُقسم الـ Bandwidth المضبوط على عدد الـ Neighbors، فإن كانت PVCs بسرعات مختلفة احتجت إلى ضبط `bandwidth` بعناية أو استخدام Interfaces فرعية لكل منها قيمته.

**لماذا يهمك هذا اليوم؟** Interface **mGRE** على محور DMVPN هي حرفياً NBMA Interface متعددة النقاط: الأفق المنقسم في EIGRP، ونوع شبكة OSPF وأولوية الـ DR، والحاجة إلى خرائط الـ Multicast، كلها تتكرر بأسماء جديدة. من فهم Frame Relay فهم نصف مشكلات DMVPN.

```mermaid
flowchart TB
    HUB["Hub multipoint interface"] -->|"PVC DLCI 102"| A["Spoke A"]
    HUB -->|"PVC DLCI 103"| B["Spoke B"]
    A -.->|"no direct PVC"| B
```

#### مثال عملي

**محور Frame Relay مع OSPF non-broadcast وEIGRP** (إعداد تاريخي للفهم، مخرجات تمثيلية):

```
! Hub
interface Serial0/0
 encapsulation frame-relay
 ip address 10.0.0.1 255.255.255.0
 frame-relay map ip 10.0.0.2 102 broadcast
 frame-relay map ip 10.0.0.3 103 broadcast
 no ip split-horizon eigrp 100
router ospf 1
 network 10.0.0.0 0.0.0.255 area 0
 neighbor 10.0.0.2
 neighbor 10.0.0.3
! Each spoke
interface Serial0/0
 ip ospf priority 0
 frame-relay map ip 10.0.0.1 201 broadcast
 frame-relay map ip 10.0.0.3 201 broadcast

Hub# show ip ospf neighbor
Neighbor ID   Pri  State        Dead Time  Address    Interface
10.255.0.2      0  FULL/DROTHER  00:01:52  10.0.0.2   Serial0/0
10.255.0.3      0  FULL/DROTHER  00:01:47  10.0.0.3   Serial0/0
```

لاحظ أن الفرع A يضع خريطة نحو المحور (`10.0.0.1`) وأخرى نحو عنوان الفرع B (`10.0.0.3`)، كلتاهما عبر DLCI المحور المحلي لديه (201)، لأن الـ Next Hop لمسارات B ستكون عنوان B نفسه.

#### الأخطاء الشائعة

- **نسيان كلمة `broadcast`** في الخرائط اليدوية، فلا تتكون جوارات OSPF أو EIGRP.
- **ترك أولوية الفروع افتراضية**، فيفوز فرع بدور DR في شبكة لا يرى فيها الآخرين.
- **ترك الأفق المنقسم مفعلاً في EIGRP** على Interface المحور المتعددة، فلا يرى الفرع مسارات الفروع الأخرى.
- **اختلاف نوع شبكة OSPF بين المحور والفرع**: مع broadcast مقابل non-broadcast تختلف الـ Timers (10/40 مقابل 30/120) فلا يتكون الـ Adjacency؛ ومع point-to-multipoint مقابل non-broadcast تتطابق الـ Timers (30/120) فيتكون الـ Adjacency، لكن أحد الطرفين ينتظر DR والآخر لا، فتفشل حسابات المسارات.
- **غياب خريطة من فرع إلى فرع** فتظهر المسارات في الجدول ولا تصل الـ Packets.

#### استكشاف الأعطال

1. `show frame-relay pvc` و`show frame-relay map`: هل الـ PVC نشط؟ وهل الخرائط تحمل `broadcast`؟
2. `show ip ospf interface`: ما نوع الشبكة والـ Timers ومن هو الـ DR؟
3. `show ip ospf neighbor`: هل الحالة FULL مع المحور؟ وهل الفروع DROTHER؟
4. `show ip eigrp interfaces detail` للتحقق من حالة الأفق المنقسم، ثم `show ip route` على فرع للبحث عن مسارات الفروع الأخرى.
5. اختبر الوصول بين الفروع بـ `ping` وتابع الـ Next Hop في الـ Routing Table.

#### نقاط مهمة للامتحان

هذه نقاط للمقابلات ولفهم DMVPN، وليست أهدافاً مستقلة في 300-410 v1.1:

- النوع الافتراضي لـ OSPF على Interface Frame Relay فيزيائية أو متعددة النقاط هو non-broadcast بمؤقتي 30/120 ويتطلب `neighbor`.
- في المحور والأطراف يجب أن يكون المحور DR، وأولوية الفروع صفر.
- الأفق المنقسم في EIGRP على Interface المحور المتعددة يمنع إعلان مسار فرع لفرع آخر.
- الـ Interfaces الفرعية نقطة إلى نقطة تحل مشكلتي الأفق المنقسم والـ DR معاً على حساب Subnet لكل PVC.
- Interface mGRE في DMVPN تعيد إنتاج مشكلات NBMA نفسها.

#### أسئلة مراجعة

1. فرعان في Frame Relay hub-and-spoke يشغّلان EIGRP، وكل منهما يرى مسارات المحور ولا يرى مسارات الآخر. ما السبب والحل؟
   <details><summary>الإجابة</summary>الأفق المنقسم على Interface المحور المتعددة يمنع إعادة إعلان المسار على الـ Interface التي تعلّمه منها. الحل `no ip split-horizon eigrp <AS>` على المحور، أو استخدام Interfaces فرعية نقطة إلى نقطة.</details>
2. لماذا يجب أن يكون المحور هو الـ DR في OSPF non-broadcast على hub-and-spoke؟
   <details><summary>الإجابة</summary>لأن الـ DR يجب أن يتجاور مع كل الـ Routers على الشبكة. المحور وحده يملك PVC إلى الجميع، أما الفرع فلا يرى بقية الفروع، فإن صار DR فشلت الجوارات وانقطع تبادل الإعلانات.</details>
3. خريطة Frame Relay صحيحة لكن الـ Adjacency لا يتكون، رغم أن ping بين العنوانين ينجح. ما أول ما تبحث عنه؟
   <details><summary>الإجابة</summary>غياب كلمة `broadcast` في الخريطة، فالـ ping الـ Unicast ينجح بينما لا تُرسل تحيات OSPF أو EIGRP متعددة الـ Broadcast على الـ PVC.</details>
4. ما ميزة نوع point-to-multipoint في OSPF على شبكة NBMA؟
   <details><summary>الإجابة</summary>لا ينتخب DR، ويعامل الشبكة كمجموعة Links نقطة إلى نقطة، ويعلن Host Routes للـ Neighbors فتُحل مشكلة الـ Next Hop بين الفروع عبر المحور.</details>
5. ما الصلة بين هذا الموضوع وDMVPN؟
   <details><summary>الإجابة</summary>Interface mGRE على المحور NBMA Interface متعددة النقاط، فتظهر المشكلات نفسها: الأفق المنقسم في EIGRP، ونوع شبكة OSPF وانتخاب DR، والحاجة إلى نسخ الـ Multicast عبر `ip nhrp map multicast`.</details>

#### اللابات وبنك الأسئلة

- لا يوجد في المستودع Lab Frame Relay؛ المكافئ الحديث: [Lab ENARSI 07-01: DMVPN المرحلة 3](../../../ccnp-enterprise/enarsi/07-vpn-technologies/labs/enarsi-lab-07-01-dmvpn-phase3/README.md) و[Lab ENARSI 01-01: استكشاف أعطال OSPF](../../../ccnp-enterprise/enarsi/01-advanced-ospf/labs/enarsi-lab-01-01-ospf-troubleshooting/README.md).
- وحدتا [OSPF المتقدم](../../../ccnp-enterprise/enarsi/01-advanced-ospf/README.md) و[EIGRP المتقدم](../../../ccnp-enterprise/enarsi/02-advanced-eigrp/README.md).
- الأقسام المرتبطة: [1.10.c أنواع الشبكات والـ Areas](01-layer3-technologies.md#topic-1.10.c) و[1.3 آليات منع الـ Loops](01-layer3-technologies.md#topic-1.3) و[2.3.b NHRP](02-vpn-technologies.md#topic-2.3.b) و[Frame Relay في كتاب CCNA](../ccna-200-301-v1.1/L3-legacy-wan-management.md#legacy-frame-relay-legacy-wan).

<a id="legacy-easy-virtual-network"></a>
### L1.5 — الشبكة الافتراضية السهلة EVN (Cisco Easy Virtual Network)

#### الشرح

> **من المنهج السابق:** كان منهج ROUTE 300-101 يطلب **وصف** الشبكة الافتراضية السهلة (Easy Virtual Networking — EVN) ضمن مجال تقنيات VPN، إلى جانب GRE وDMVPN. لا يذكرها ENARSI v1.1 ولا ENCOR v1.2، وحل محلها في المنهج الحالي **VRF-Lite** التقليدي (1.7 هنا، و2.2.a في ENCOR) وحلول المؤسسات الأحدث مثل SD-Access.

**المشكلة التي جاءت EVN لحلها:** حين تبني **VRF-Lite** لفصل عدة شبكات منطقية (مثلاً موظفون وضيوف وكاميرات) عبر شبكة مؤسسية من عشرات الـ Routers والـ Switches الطبقة الثالثة، يجب على كل Link بين جهازين أن تحمل كل الـ VRFs. الطريقة التقليدية: **Interface فرعية (Subinterface)** لكل VRF على كل Link، بـ Tag 802.1Q مختلف وعنوان IP مختلف وإعداد Routing Protocol مختلف. مع خمسة VRFs وعشرين Link تصبح لديك مئة Interface فرعية تُعدّ يدوياً، وكل خطأ في رقم Tag أو عنوان يقطع شبكة كاملة. هذا العبء هو ما سمّته Cisco مشكلة التوسع في VRF-Lite.

**فكرة EVN:** طرحت Cisco EVN على منصات مؤسسية مختارة تعمل بـ IOS أو IOS XE (مثل Catalyst 6500 وCatalyst 4500 بمشرفات معينة وASR 1000، حسب الإصدار) لتبسيط ذلك، عبر ثلاثة مفاهيم:

- **Tag الشبكة الافتراضية (VNET tag)**: يُعطى كل VRF رقم Tag عالمياً على مستوى الشبكة كلها بالأمر `vnet tag` داخل تعريف الـ VRF. هذا الرقم يُستخدم Tag لـ 802.1Q على الـ Links بين الأجهزة، فيجب أن يكون **متطابقاً على كل الأجهزة** لنفس الـ VRF.
- **جذع الشبكة الافتراضية (VNET trunk)**: بدلاً من إنشاء Interfaces فرعية يدوياً، تكتب `vnet trunk` على الـ Interface الفيزيائية الرابطة بين جهازين، فينشئ الجهاز آلياً Interface فرعية مخفية لكل VRF له Tag، بالـ Tag نفسه، **وتورث هذه الـ Interfaces عنوان IP الـ Interface الرئيسية نفسه**. أي أنك تعطي الـ Link عنواناً واحداً، ويعمل هذا العنوان داخل كل VRF على حدة (وهو ممكن لأن كل VRF Routing Table مستقل). ويمكن حصر الـ VRFs المسموح بها على جذع بعينه بقائمة.
- **سياق التوجيه (Routing context)**: لتسهيل التشغيل، يتيح EVN الدخول إلى «سياق» VRF معين في الـ CLI، فتصبح أوامر `show` و`ping` تعمل داخل ذلك الـ VRF دون كتابة كلمة `vrf` في كل أمر.

أما الـ Routing Protocol فيظل يعمل **عملية أو عائلة عناوين مستقلة لكل VRF**، كما في VRF-Lite، ويمكن تعديل خصائص VRF بعينه على جذع معين (مثل كلفة OSPF) عبر نمط إعداد فرعي على الـ Interface. ولتشارك الخدمات المشتركة (مثل DHCP أو الإنترنت) بين الـ VRFs قدمت EVN آلية **تكرار المسارات (Route replication)** بين جداول الـ VRFs بدلاً من الـ Redistribution عبر BGP.

**الحدود:** دعمت EVN عدداً محدوداً من الشبكات الافتراضية (وثائق Cisco ذكرت حداً أقصى قدره **32** شبكة في الإصدارات التي تناولناها)، وتطلبت منصات وإصدارات معينة، ولم تكن معياراً مفتوحاً، ولم تصبح شائعة الاستخدام. لذلك اختفت من المناهج، وبقي VRF-Lite الصريح هو ما يُدرَّس، بينما اتجهت الشبكات الكبيرة إلى MPLS L3VPN أو إلى أقمشة SD-Access وVXLAN.

| الجانب | VRF-Lite التقليدي | EVN |
|---|---|---|
| الـ Link بين جهازين | Interface فرعية يدوية لكل VRF | `vnet trunk` واحد على الـ Interface الفيزيائية |
| عنوان IP للـ Link | عنوان مختلف لكل Interface فرعية | عنوان واحد موروث في كل الـ VRFs |
| Tag 802.1Q | يُختار يدوياً لكل Link | `vnet tag` عالمي لكل VRF |
| تشغيل الأوامر | `vrf` في كل أمر | سياق توجيه (Routing context) |
| تشارك الخدمات | تسريب بـ BGP أو مسارات ساكنة | تكرار المسارات |
| الحالة اليوم | ضمن ENARSI وENCOR | خارج المناهج الحالية |

```mermaid
flowchart LR
    SW1["Switch A"] -->|"vnet trunk: tag 101 RED, tag 102 BLUE"| SW2["Switch B"]
    SW2 -->|"vnet trunk"| SW3["Switch C"]
    SW1 --- R["VRF RED"]
    SW1 --- B["VRF BLUE"]
```

#### مثال عملي

**إعداد EVN مبسط بين جهازين** (صياغة تمثيلية تختلف حسب المنصة والإصدار؛ للفهم المقارن مع VRF-Lite):

```
vrf definition RED
 vnet tag 101
 address-family ipv4
 exit-address-family
vrf definition BLUE
 vnet tag 102
 address-family ipv4
 exit-address-family
!
interface GigabitEthernet1/1
 vnet trunk
 ip address 10.10.12.1 255.255.255.252
!
router ospf 101 vrf RED
 network 10.10.12.0 0.0.0.3 area 0
router ospf 102 vrf BLUE
 network 10.10.12.0 0.0.0.3 area 0
```

ولو أردنا الشيء نفسه بـ VRF-Lite لكتبنا لكل VRF Interface فرعية مثل `interface GigabitEthernet1/1.101` مع `encapsulation dot1Q 101` و`vrf forwarding RED` وعنوان خاص بها، ثم نكرر ذلك على الطرف الآخر وعلى كل Link. الفرق في حجم الإعداد هو جوهر EVN.

#### الأخطاء الشائعة

- **اختلاف `vnet tag` للـ VRF نفسه بين جهازين**، فتصل حركة VRF إلى VRF آخر أو لا تصل أصلاً.
- **نسيان أن العنوان الموروث يعمل في كل VRF**، فيُظن أن تداخل العناوين خطأ بينما هو مقصود.
- **عدم إنشاء عملية توجيه لكل VRF**، فلا تُتبادل مسارات الـ VRF رغم أن الجذع يعمل.
- **الخلط بين vnet trunk وجذع 802.1Q على الطبقة الثانية** في الـ Switches؛ الأول Interface موجّهة بـ Interfaces فرعية مخفية.
- **افتراض توفر EVN على أي جهاز**، وهي مقيدة بمنصات وإصدارات محددة.

#### استكشاف الأعطال

1. `show vnet tag` أو ما يقابله في الإصدار للتأكد من أرقام الـ Tags على الطرفين.
2. `show vnet trunk` للتحقق من الـ Interfaces التي تعمل جذوعاً والـ VRFs المسموح بها عليها.
3. `show ip route vrf RED` للتحقق من وصول المسارات في كل VRF.
4. `show ip ospf neighbor` داخل سياق الـ VRF، أو مع ذكر العملية الخاصة به.
5. عند الانتقال إلى VRF-Lite، قارن الـ Tags والعناوين بين الطرفين على كل Interface فرعية.

#### نقاط مهمة للامتحان

هذه نقاط للمعرفة وللمقابلات، وليست من أهداف 300-410 v1.1:

- EVN حل من Cisco يبسط VRF-Lite عبر `vnet tag` و`vnet trunk` وسياق التوجيه.
- `vnet tag` رقم عالمي لكل VRF ويُستخدم Tag 802.1Q، ويجب أن يتطابق على كل الأجهزة.
- الـ Interfaces الفرعية في vnet trunk آلية ومخفية وتورث عنوان الـ Interface الرئيسية.
- يبقى لكل VRF عملية أو عائلة توجيه مستقلة، وتشارك الخدمات يتم بتكرار المسارات.
- البديل في المنهج الحالي هو VRF-Lite الصريح وMPLS L3VPN.

#### أسئلة مراجعة

1. ما المشكلة التشغيلية في VRF-Lite التي استهدفتها EVN؟
   <details><summary>الإجابة</summary>الحاجة إلى Interface فرعية يدوية بـ Tag وعنوان وإعداد توجيه مستقل لكل VRF على كل Link، وهو عدد يتضاعف مع عدد الـ VRFs والـ Links ويكثر معه الخطأ.</details>
2. على جهازين بـ EVN، الـ VRF RED له `vnet tag 101` على الأول و`vnet tag 110` على الثاني. ماذا يحدث؟
   <details><summary>الإجابة</summary>تُرسل حركة RED من الأول بـ Tag 101، والثاني لا يربط الـ Tag 101 بـ RED، فلا تتكون جوارات RED ولا تمر حركتها بين الجهازين، وقد تُربط بـ VRF آخر إن كان يحمل ذلك الـ Tag.</details>
3. لماذا لا يسبب استخدام عنوان IP واحد للجذع في كل الـ VRFs تعارضاً؟
   <details><summary>الإجابة</summary>لأن كل VRF Routing Table وتمرير مستقل، فالعنوان نفسه يمكن أن يوجد في عدة جداول دون تعارض، والـ Tag يحدد أي VRF تنتمي إليه الـ Packet.</details>
4. ما البديل الذي يدرّسه ENARSI v1.1 بدلاً من EVN؟
   <details><summary>الإجابة</summary>VRF-Lite بإعداد صريح للـ Interfaces الفرعية و`vrf forwarding` وعمليات التوجيه لكل VRF، إضافة إلى مفاهيم MPLS L3VPN.</details>
5. كيف كانت EVN تتيح الوصول إلى خدمة مشتركة مثل DHCP لكل الـ VRFs؟
   <details><summary>الإجابة</summary>عبر تكرار المسارات (Route replication) من جدول VRF الخدمات إلى جداول الـ VRFs الأخرى، بدلاً من تسريب المسارات عبر BGP أو مسارات ساكنة كما في VRF-Lite.</details>

#### اللابات وبنك الأسئلة

- لا يوجد في المستودع EVN Lab؛ المكافئ الحالي: [Lab ENARSI 08-01: VRF-Lite وL3VPN](../../../ccnp-enterprise/enarsi/08-vrf-and-mp-bgp/labs/enarsi-lab-08-01-vrf-lite-and-l3vpn/README.md) و[Lab ENCOR 08-01: VRF-Lite وGRE وIPsec VTI](../../../ccnp-enterprise/encor/08-vrf-gre-and-ipsec/labs/encor-lab-08-01-vrf-lite-gre-ipsec-vti/README.md).
- وحدة [VRF وMP-BGP](../../../ccnp-enterprise/enarsi/08-vrf-and-mp-bgp/README.md).
- الأقسام المرتبطة: [1.7 VRF-Lite](01-layer3-technologies.md#topic-1.7) و[2.2 MPLS L3VPN](02-vpn-technologies.md#topic-2.2) و[2.2.a VRF في كتاب ENCOR](../encor-350-401-v1.2/02-virtualization.md#topic-2.2.a).

<a id="legacy-tshoot-methodology"></a>
### L1.6 — منهجية استكشاف الأعطال المنظمة من TSHOOT (Structured troubleshooting methodology from TSHOOT)

#### الشرح

> **من المنهج السابق:** كان امتحان **TSHOOT** (642-832 ثم 300-135) امتحاناً كاملاً قائماً على «تذاكر أعطال (Trouble tickets)» في شبكة محاكاة، وكانت مناهجه تطلب أيضاً تطبيق **منهجيات استكشاف الأعطال**، وتناولت مواد الإعداد له **عمليات الصيانة** (مثل التوثيق وخطوط الأساس وإدارة التغيير). دُمج TSHOOT مع ROUTE في ENARSI، فبقيت كلمة Troubleshoot في معظم البنود، لكن **المنهجية نفسها لم تعد بنداً مستقلاً**.

**لماذا منهجية؟** المهندس المبتدئ يقفز إلى أول تخمين: «أكيد الـ ACL»، فيغيّر شيئاً، ثم آخر، حتى تعمل الشبكة أو تزداد سوءاً، دون أن يعرف ما الذي أصلحها. **استكشاف الأعطال المنظم (Structured troubleshooting)** يعني أن تتبع عملية ثابتة تضمن أن كل خطوة مبررة بدليل، وأن يكون الإصلاح قابلاً للتكرار والتوثيق.

**مراحل العملية المنظمة** (صيغة شائعة في أدبيات Cisco، قد تختلف تسمياتها قليلاً):

1. **تعريف المشكلة (Define the problem)**: ما العرَض بالضبط؟ من المتأثر؟ منذ متى؟ هل تغير شيء؟ «الإنترنت لا يعمل» ليس تعريفاً؛ «مستخدمو VLAN 20 في الفرع 2 لا يصلون إلى الـ Server 10.1.1.10 منذ صيانة الأمس، والباقون يعملون» تعريف.
2. **جمع المعلومات (Gather information)**: أوامر `show` والسجلات والتوثيق وأقوال المستخدمين.
3. **تحليل المعلومات (Analyze)**: مقارنة ما تراه بخط الأساس (Baseline) وبالسلوك المتوقع.
4. **استبعاد الأسباب (Eliminate)**: كل دليل يستبعد مجموعة أسباب.
5. **اقتراح فرضية (Propose hypothesis)**: السبب الأرجح مما بقي.
6. **اختبار الفرضية والتحقق (Test and verify)**: تغيير واحد في كل مرة، مع خطة للتراجع.
7. **الحل والتوثيق (Solve and document)**: تحديث التوثيق وإغلاق التذكرة بسبب جذري واضح.

**مقاربات العزل (Troubleshooting approaches):**

| المقاربة | الفكرة | متى تستخدمها |
|---|---|---|
| من الأعلى إلى الأسفل (Top-down) | تبدأ من التطبيق نزولاً في طبقات OSI | المشكلة تخص تطبيقاً بعينه والشبكة تبدو سليمة |
| من الأسفل إلى الأعلى (Bottom-up) | تبدأ من الـ Cable والـ Interface صعوداً | أعراض فيزيائية أو مشكلات واسعة |
| فرّق تسد (Divide and conquer) | تبدأ من طبقة وسطى (مثل `ping`) ثم تتجه أعلى أو أسفل حسب النتيجة | لديك خبرة وفكرة أولية عن موضع العطل |
| تتبع المسار (Follow the path) | تتبع الـ Packet Hop بـ Hop من المصدر إلى الوجهة | مشكلات التوجيه والفلترة على الطريق |
| مقارنة الإعدادات (Compare configurations) | تقارن الجهاز المعطوب بجهاز سليم مماثل | أجهزة متشابهة أحدها لا يعمل |
| تبديل المكونات (Swap components) | تستبدل قطعة أو Cable مشكوكاً فيه | Hardware مشكوك فيه ولا دليل برمجي |
| الحدس (Shoot from the hip) | تختبر أكثر الأسباب احتمالاً مباشرة | مشكلة مألوفة جداً، مع الاستعداد للعودة إلى المنهجية |

**عمليات الصيانة التي تجعل الاستكشاف ممكناً:** لا يمكن مقارنة الحاضر بالطبيعي دون **خط أساس (Baseline)** للأداء والاستخدام، ولا معرفة «ما الذي تغير» دون **إدارة تغيير (Change management)** وسجل تغييرات، ولا العودة السريعة دون **Backups للإعدادات**. وأطر مثل **ITIL** و**FCAPS** (الأعطال، والإعداد، والمحاسبة، والأداء، والأمان) كانت تُذكر في مواد الإعداد لامتحان TSHOOT أطراً لتنظيم هذه العمليات.

**أدوات الاستكشاف على IOS:** أوامر `show` بفلاتر مثل `| include` و`| section`، و`ping` و`traceroute` الممتدان بمصدر وحجم وعلم DF، و`debug` مع **الشروط (Conditional debugging)** لتقليل الحمل، والسجلات مع **الطوابع الزمنية**، والتقاط الـ Packages بـ SPAN أو Embedded Packet Capture، وIP SLA وNetFlow. كلها بنود في الفصل الرابع من هذا الكتاب، والمنهجية هي ما يربطها في عملية واحدة.

```mermaid
flowchart TB
    A["Define the problem"] --> B["Gather information"]
    B --> C["Analyze against baseline"]
    C --> D["Eliminate causes"]
    D --> E["Propose hypothesis"]
    E --> F["Test one change"]
    F -->|"not solved: roll back"| B
    F -->|"solved"| G["Document and close ticket"]
```

#### مثال عملي

**تذكرة نموذجية:** «فرع BR1 على DMVPN لا يصل إلى الـ Server `10.10.10.10` في المقر، بينما BR2 يصل».

1. **التعريف:** المتأثر BR1 فقط، والـ Server يعمل لأن BR2 يصل إليه. إذاً المشكلة في مسار BR1.
2. **فرّق تسد:** من BR1 نجرب `ping 10.10.10.10 source Loopback0` فيفشل، و`ping` إلى عنوان Tunnel المحور ينجح، فالطبقات السفلى والـ Tunnel سليمة.
3. **تتبع المسار:** `show ip route 10.10.10.10` على BR1 لا يُظهر المسار. إذاً المشكلة في التوجيه لا في الفلترة.
4. **مقارنة الإعدادات:** نقارن BR1 بـ BR2 (سيناريو افتراضي للتوضيح): إعداد الـ stub متطابق، لكن BR1 وحده عليه `distribute-list` واردة تحت عملية EIGRP تُسقط الـ Prefix `10.10.10.0/24`، أُضيفت في تغيير الأمس.
5. **الفرضية والاختبار:** نصحح قائمة الفلترة على BR1 لتسمح بالـ Prefix، ونتحقق بـ `show ip route` على BR1 ثم `ping`.
6. **التوثيق:** السبب الجذري: قائمة فلترة واردة خاطئة على BR1 بعد تغيير الأمس، مع تصحيح الـ Template لمنع التكرار.

لاحظ أن كل خطوة استبعدت طبقة كاملة من الأسباب قبل أن نلمس أي إعداد.

#### الأخطاء الشائعة

- **تغيير عدة أشياء دفعة واحدة**، فلا تعرف أيها أصلح المشكلة، أو أيها أحدث مشكلة جديدة.
- **القفز إلى الحل قبل تعريف المشكلة**، فتصلح عرَضاً لا السبب.
- **تشغيل `debug` واسع على Router إنتاج** دون شروط، فيرتفع حمل المعالج.
- **إهمال التوثيق وخط الأساس**، فلا تعرف ما هو «الطبيعي» لتقارن به.
- **إغلاق التذكرة دون تحقق من جهة المستخدم** ودون تسجيل السبب الجذري.

#### استكشاف الأعطال

1. ابدأ بسؤال: ما الذي تغير؟ وراجع سجل التغييرات والسجلات المؤرخة.
2. حدد نطاق المشكلة: مستخدم واحد، VLAN، موقع، أم الشبكة كلها؟
3. اختر المقاربة المناسبة: فرّق تسد بـ `ping` المصدري غالباً هو أسرع بداية.
4. اجمع الأدلة بأوامر `show` قبل `debug`، واستخدم الشروط عند الحاجة إلى `debug`.
5. غيّر شيئاً واحداً، وتحقق، ووثّق، وجهّز خطة تراجع قبل كل تغيير.

#### نقاط مهمة للامتحان

المنهجية ليست بنداً مستقلاً في 300-410 v1.1، لكنها الطريقة الصحيحة لحل أسئلة Troubleshoot فيه ولإجابة أسئلة المقابلات:

- المراحل: التعريف، جمع المعلومات، التحليل، الاستبعاد، الفرضية، الاختبار، الحل والتوثيق.
- مقاربة فرّق تسد تبدأ عادة من الطبقة الثالثة بـ `ping`، ثم تصعد أو تنزل حسب النتيجة.
- تتبع المسار ومقارنة الإعدادات أقوى المقاربات في مشكلات التوجيه والفلترة.
- خط الأساس وإدارة التغيير والـ Backups شروط مسبقة لاستكشاف فعال.
- غيّر شيئاً واحداً في كل مرة مع خطة تراجع.

#### أسئلة مراجعة

1. مستخدم يقول «الشبكة بطيئة». ما أول خطوة منظمة قبل أي أمر؟
   <details><summary>الإجابة</summary>تعريف المشكلة: ما التطبيق؟ من المتأثر؟ منذ متى؟ هل البطء دائم أم في أوقات معينة؟ هل تغير شيء؟ دون هذا لا تعرف أين تبحث.</details>
2. `ping` من الفرع إلى الـ Server ينجح، لكن تطبيق الويب لا يعمل. أي مقاربة تختار ولماذا؟
   <details><summary>الإجابة</summary>من الأعلى إلى الأسفل، أو الصعود من الطبقة الثالثة في فرّق تسد، لأن نجاح ping يثبت سلامة الطبقات حتى الثالثة، فيتجه البحث إلى الطبقة الرابعة وما فوقها: ACL تحجب الـ Port، أو MTU مع TCP، أو الخدمة نفسها.</details>
3. لماذا تُعد مقارنة الإعدادات قوية في شبكة فروع متشابهة؟
   <details><summary>الإجابة</summary>لأن الفروع تُبنى غالباً من Template واحد، فأي فرق بين فرع معطوب وفرع سليم مرشح قوي لأن يكون السبب، وهذا يختصر البحث كثيراً.</details>
4. ما خطر تغيير عدة إعدادات معاً أثناء الاستكشاف؟
   <details><summary>الإجابة</summary>لا تعرف أي تغيير أصلح المشكلة فلا يمكن توثيق السبب الجذري، وقد يُدخل أحد التغييرات عطلاً جديداً يظهر لاحقاً دون أن تربطه به.</details>
5. ما فائدة خط الأساس في استكشاف أعطال الأداء؟
   <details><summary>الإجابة</summary>يتيح مقارنة القياسات الحالية (الاستخدام والتأخير والأخطاء وحمل المعالج) بالقيم الطبيعية، فتعرف إن كان الرقم الذي تراه غير طبيعي فعلاً ومتى بدأ الانحراف.</details>
6. ما الاحتياط اللازم قبل تشغيل `debug` على Router إنتاج؟
   <details><summary>الإجابة</summary>تضييق نطاقه بشروط (Conditional debug) أو بـ ACLs، والتأكد من حمل المعالج، وتوجيه المخرجات إلى الـ Buffer بدل الطرفية، وإطفاؤه فور الانتهاء.</details>

#### اللابات وبنك الأسئلة

- [Lab ENARSI 10-01: عشر تذاكر أعطال متعددة البروتوكولات](../../../ccnp-enterprise/enarsi/10-advanced-troubleshooting/labs/enarsi-lab-10-01-capstone-troubleshooting/README.md) (expert) — أقرب تجربة لروح TSHOOT.
- [Lab CCNA 16-03: الأدوات وIP SLA والتذاكر](../../../ccna/16-network-troubleshooting/labs/ccna-lab-16-03-tools-sla-ticketing/README.md) (intermediate) و[Lab CCNA 16-01: أعطال متعددة](../../../ccna/16-network-troubleshooting/labs/ccna-lab-16-01-multi-fault-troubleshooting/README.md) (advanced).
- سيناريوهات الأعطال: [فهرس استكشاف الأعطال](../../../TROUBLESHOOTING-INDEX.md)، ومنها [BGP Session عالقة في Active](../../../troubleshooting/network/TS-NET-011-bgp-peering-stuck-active/README.md).
- وحدة [استكشاف الأعطال المتقدم في ENARSI](../../../ccnp-enterprise/enarsi/10-advanced-troubleshooting/README.md).
- الأقسام المرتبطة: [4.3 السجلات والـ debug المشروط](04-infrastructure-services.md#topic-4.3) و[4.5 IP SLA](04-infrastructure-services.md#topic-4.5) و[4.6 NetFlow](04-infrastructure-services.md#topic-4.6) و[4.1 تشخيص المشكلات في كتاب ENCOR](../encor-350-401-v1.2/04-network-assurance.md#topic-4.1).
