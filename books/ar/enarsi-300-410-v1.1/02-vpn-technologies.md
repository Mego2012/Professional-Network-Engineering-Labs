## الفصل 2 — تقنيات VPN (VPN Technologies)

يشكل هذا الفصل نحو 20% من امتحان ENARSI، ويجمع عالمين من الـ VPNs: عالم **مزودي الخدمة** حيث تنقل شبكة MPLS حركة Clients كثيرين بعناوين متداخلة عبر قلب واحد (الموضوعان 2.1 و2.2، ومطلوب فيهما **الوصف** لا الإعداد التفصيلي)، وعالم **المؤسسة** حيث تبني بنفسك شبكة فروع آمنة فوق الإنترنت بتقنية **DMVPN بمحور واحد (Single hub)**، وهو الجزء العملي الذي يُطلب فيه **الإعداد والتحقق** (الموضوعات 2.3.a إلى 2.3.e).

نبدأ بعمليات MPLS (التسميات وLDP ومسارات LSP)، ثم نبني عليها خدمة MPLS L3VPN مع VRF وRD وRT وMP-BGP. بعد ذلك ننتقل إلى مكونات DMVPN واحداً واحداً: GRE Tunnels وmGRE، ثم بروتوكول NHRP الذي يحل عناوين الـ Tunnel إلى عناوين حقيقية، ثم حماية الـ Tunnels بـ IPsec، ثم كيف يتعرف المحور على الفروع ديناميكياً، وأخيراً كيف تُبنى الـ Tunnels المباشرة بين الفروع في المرحلتين 2 و3. وفي كل قسم ستجد طريقة استكشاف أعطال طبقة بطبقة: الشبكة الأساسية (Underlay) أولاً، ثم الـ Tunnel، ثم NHRP، ثم IPsec، ثم الـ Routing Protocol فوق الـ Tunnel.

<a id="topic-2.1"></a>
### 2.1 — عمليات MPLS (Describe MPLS operations (LSR, LDP, label switching, LSP))

#### الشرح

**MPLS (Multiprotocol Label Switching)** تقنية تحويل للـ Packets تعتمد على **تسمية (Label)** قصيرة ثابتة الطول تُضاف أمام IP Header، بدل البحث عن عنوان الوجهة في الـ Routing Table عند كل Hop. سُميت «متعددة البروتوكولات» لأنها تستطيع حمل IPv4 وIPv6 وFrames الطبقة الثانية وغيرها. قيمتها اليوم ليست السرعة (فالـ Routers الحديثة تبحث في جداول IP بسرعة الأجهزة)، بل **الخدمات** التي تتيحها: شبكات L3VPN (الموضوع 2.2)، وقلب خالٍ من BGP (BGP-free core)، وهندسة الحركة (Traffic Engineering)، وخدمات L2VPN.

**Header MPLS (Shim header):** 32 بتاً توضع بين Header الطبقة الثانية وIP Header، لذلك تُسمى أحياناً «طبقة 2.5»:

| الحقل | الطول | الوظيفة |
|---|---|---|
| Label | 20 بت | قيمة التسمية (0–1048575)، والقيم 0–15 محجوزة |
| TC (EXP سابقاً) | 3 بت | فئة الحركة للـ QoS QoS |
| S (Bottom of stack) | 1 بت | 1 في آخر تسمية في المكدس |
| TTL | 8 بت | يُنقص عند كل Hop لمنع الـ Loops |

يمكن وضع أكثر من تسمية فوق بعضها (**مكدس التسميات — Label stack**)، وهذا أساس L3VPN (تسميتان). ويُعرَّف وجود MPLS في Ethernet Frame بـ EtherType `0x8847`. كل تسمية تضيف 4 بايت، فيجب الانتباه إلى MTU.

**الأدوار (LSR وLER):**

- **LSR (Label Switching Router):** أي Router يشغل MPLS ويحول الـ Packets بناءً على التسمية. في سياق مزود الخدمة يُسمى Router القلب **P (Provider)**.
- **LER (Label Edge Router)** أو **Edge LSR:** Router الحافة الذي تدخل منه الـ Packet إلى شبكة MPLS (Ingress) فيضيف التسمية، أو تخرج منه (Egress) فتُزال. في مزود الخدمة يُسمى **PE (Provider Edge)**، ويتصل بـ **CE (Customer Edge)** لدى الـ Client.

**FEC وLSP:** **FEC (Forwarding Equivalence Class)** مجموعة من الـ Packets تُعامل بالطريقة نفسها وتسلك المسار نفسه؛ في MPLS الأساسي FEC هي IP Prefix في الـ Routing Table (عادة Loopback الـ PE `/32`). و**LSP (Label Switched Path)** هو المسار الذي تسلكه FEC Packets معينة عبر سلسلة LSR من الدخول إلى الخروج. LSP **أحادي الاتجاه**، فالاتصال بين PE1 وPE2 يحتاج مسارين LSP، واحداً في كل اتجاه. ويتبع LSP المسار الذي يختاره IGP (OSPF أو IS-IS أو EIGRP) ما لم تُستخدم هندسة الحركة.

**عمليات التسمية (Label switching):**

- **Push (Impose):** إضافة تسمية، عند LER الدخول.
- **Swap:** استبدال التسمية الواردة بتسمية صادرة، عند كل LSR في القلب.
- **Pop (Dispose):** إزالة التسمية العليا.
- **PHP (Penultimate Hop Popping):** يُعلن LER الخروج لجيرانه التسمية المحجوزة **Implicit null (القيمة 3)**، فيزيل الـ Router قبل الأخير التسمية ويرسل الـ Packet IP عادية، فيوفر على LER الخروج بحثاً مزدوجاً. والبديل **Explicit null (0 لـ IPv4، و2 لـ IPv6)** يُبقي تسمية بقيمة صفر حتى يحافظ على قيمة TC للـ QoS.

**الجداول:** بعد أن يحسب IGP المسارات ويبنيها في **RIB** ثم **FIB** (CEF)، يربط كل LSR تسمية **محلية** لكل Prefix ويحفظ في **LIB (Label Information Base)** كل التسميات المحلية والمتعلمة من جيرانه. ثم يبني **LFIB (Label Forwarding Information Base)** من التسمية المتعلمة من **الـ Neighbor التالي في مسار IGP فقط**. التسميات **محلية الدلالة** لكل Router (افتراضياً مساحة تسميات على مستوى المنصة Per-platform)، فالتسمية 18 على P1 لا علاقة لها بالتسمية 18 على P2. وتحويل MPLS في IOS يتطلب **CEF**.

**LDP (Label Distribution Protocol — RFC 5036):** البروتوكول الذي يوزع ربط التسميات بين الـ Neighbors:

1. **الاكتشاف:** رسائل Hello عبر **UDP 646** إلى العنوان المتعدد `224.0.0.2` (كل الـ Routers) على الـ Interfaces التي فُعّل عليها `mpls ip`.
2. **الـ Session:** Session **TCP 646** بين **عناوين النقل (Transport address)**، وهي افتراضياً **LDP Router ID**؛ والطرف ذو العنوان الأعلى يبدأ الاتصال. لذلك يجب أن يكون LDP ID (عادة Loopback) **قابلاً للوصول** عبر IGP.
3. **LDP ID:** بصيغة `10.255.0.1:0`؛ الجزء الأول Router ID (أعلى Loopback افتراضياً أو `mpls ldp router-id Loopback0 force`)، و`:0` يعني مساحة تسميات على مستوى المنصة.
4. **التوزيع:** في IOS الافتراضي يعلن كل LSR تسمياته لكل الـ Neighbors دون طلب (**Downstream Unsolicited**) ويحتفظ بكل ما يتعلمه (**Liberal Label Retention**)، مع تحكم **مستقل (Independent)**، ما يسرع التقارب عند تغير المسار.

وتوجد طرق أخرى لتوزيع التسميات، مثل RSVP-TE لهندسة الحركة وBGP لتسميات VPN، لكن LDP هو المطلوب هنا. أما **TDP** فهو بروتوكول سيسكو القديم الذي سبق LDP.

**القلب الخالي من BGP:** لأن الـ Packets داخل القلب تُحوّل بالتسمية الموجهة إلى Loopback Router الخروج، لا تحتاج Routers P إلى معرفة مسارات الإنترنت أو الـ Clients؛ يكفيها IGP وLDP. وتبقى BGP فقط على PE Routers.

```mermaid
flowchart LR
    CE1["CE1"] -->|"IP"| PE1["PE1 (Ingress LER)<br/>Push 17"]
    PE1 -->|"Label 17"| P1["P1 (LSR)<br/>Swap 17→22"]
    P1 -->|"Label 22"| P2["P2 (LSR، قبل الأخير)<br/>Pop (PHP)"]
    P2 -->|"IP"| PE2["PE2 (Egress LER)<br/>أعلن Implicit null"]
    PE2 -->|"IP"| CE2["CE2"]
```

#### مثال عملي

قلب من PE1 وP1 وP2 وPE2، يعمل بـ OSPF، وLoopback0 لكل Router `10.255.0.n/32`. نفعّل LDP:

```text
PE1(config)# ip cef
PE1(config)# mpls label protocol ldp
PE1(config)# mpls ldp router-id Loopback0 force
PE1(config)# interface GigabitEthernet0/1
PE1(config-if)#  mpls ip
```

(يمكن بدلاً من ذلك `mpls ldp autoconfig` تحت `router ospf` لتفعيل LDP على كل OSPF Interfaces.)

التحقق على P1 (مخرجات تمثيلية):

```text
P1# show mpls ldp neighbor
    Peer LDP Ident: 10.255.0.1:0; Local LDP Ident 10.255.0.11:0
        TCP connection: 10.255.0.1.646 - 10.255.0.11.31002
        State: Oper; Msgs sent/rcvd: 45/44; Downstream
        Up time: 00:20:11
        LDP discovery sources:
          GigabitEthernet0/0, Src IP addr: 10.0.11.1
        Addresses bound to peer LDP Ident:
          10.0.11.1       10.255.0.1

P1# show mpls forwarding-table 10.255.0.2 32
Local      Outgoing   Prefix           Bytes Label   Outgoing   Next Hop
Label      Label      or Tunnel Id     Switched      interface
17         22         10.255.0.2/32    15420         Gi0/1      10.0.12.12

P2# show mpls forwarding-table 10.255.0.2 32
Local      Outgoing   Prefix           Bytes Label   Outgoing   Next Hop
Label      Label      or Tunnel Id     Switched      interface
22         Pop Label  10.255.0.2/32    15302         Gi0/1      10.0.22.2
```

قراءة المخرجات: P1 يستلم الـ Packets الموجهة إلى Loopback PE2 بالتسمية 17 ويستبدلها بـ 22 (التسمية التي أعلنها P2). وP2 هو الـ Router قبل الأخير، فعموده الصادر `Pop Label` لأن PE2 أعلن Implicit null. و`show mpls ldp bindings 10.255.0.2 32` يعرض LIB، أي كل التسميات من كل الـ Neighbors لهذه الـ Prefix، بينما LFIB يعرض الصادرة المختارة فقط.

```text
PE1# traceroute 10.255.0.2 source Loopback0
  1 10.0.11.11 [MPLS: Label 17 Exp 0] 2 msec
  2 10.0.12.12 [MPLS: Label 22 Exp 0] 2 msec
  3 10.0.22.2 2 msec
```

#### الأخطاء الشائعة

- **LDP Router ID غير قابل للوصول** (مثلاً Loopback غير معلن في IGP)، فيظهر الـ Neighbor في الاكتشاف ولا تتكون TCP Session.
- **تفعيل `mpls ip` على طرف واحد من الـ Link** فلا يوجد Hello مقابل.
- **ACL تمنع UDP/TCP 646**.
- **الـ Summarization في IGP لعناوين Loopback الـ PE**، فلا تتطابق FEC `/32` مع تسمية من الطرف الآخر وينقطع LSP (مشكلة شائعة في L3VPN).
- **عدم مراعاة MTU**: كل تسمية تضيف 4 بايت، فتسقط الـ Packets الكبيرة على Links لا تدعم الحجم الأكبر.
- **الظن أن LSP ثنائي الاتجاه**، أو أن التسمية لها معنى عام في الشبكة.
- **تعطيل CEF**؛ MPLS يحتاجه.

#### استكشاف الأعطال

1. `show mpls interfaces`: هل الـ Interface مفعّلة لـ MPLS ويعمل عليها LDP (`Operational`)؟
2. `show mpls ldp discovery`: هل تصل Hello؟ وما LDP ID للـ Neighbor وعنوان النقل؟
3. `show mpls ldp neighbor`: حالة الـ Session `Oper`، وعناوين الـ Neighbor المربوطة.
4. `ping <transport-address>` و`show ip route <peer-LDP-ID>`: قابلية الوصول بين عناوين النقل.
5. `show mpls ldp bindings <prefix> <len>` ثم `show mpls forwarding-table <prefix> <len>`: هل توجد تسمية محلية وصادرة؟ عبارة `No Label` أو `Untagged` تعني أن الـ Neighbor التالي لم يعلن تسمية فينكسر LSP.
6. `traceroute` لرؤية التسميات في كل Hop، و`show ip cef <prefix> detail` لرؤية التسمية المفروضة عند الدخول.

#### نقاط مهمة للامتحان

- Header MPLS 32 بتاً: Label 20 بت، وTC 3 بت، وS 1 بت، وTTL 8 بت؛ والقيم 0–15 محجوزة.
- LSR يحول بالتسمية، وLER (PE) يضيف التسمية عند الدخول ويزيلها عند الخروج.
- عمليات التسمية: Push وSwap وPop، وPHP يعتمد على Implicit null (3).
- LDP: Hello عبر UDP 646 إلى `224.0.0.2`، وSession TCP 646 بين عناوين النقل (افتراضياً LDP Router ID).
- LSP أحادي الاتجاه ويتبع مسار IGP؛ التسميات محلية الدلالة.
- LIB تحفظ كل التسميات، وLFIB تستخدم تسمية الـ Neighbor التالي في IGP فقط.
- القلب الخالي من BGP ممكن لأن P لا يحتاج إلا IGP وLDP.

#### أسئلة مراجعة

1. في `show mpls forwarding-table` على P2 يظهر `Pop Label` لـ Prefix Loopback PE2. هل هذا عطل؟
   <details><summary>الإجابة</summary>لا. P2 هو الـ Router قبل الأخير، وPE2 أعلن Implicit null، فيزيل P2 التسمية وفق PHP.</details>
2. يظهر الـ Neighbor في `show mpls ldp discovery` لكنه غائب عن `show mpls ldp neighbor`. ما أرجح سبب؟
   <details><summary>الإجابة</summary>Session TCP 646 لا تتكون، غالباً لأن عنوان النقل (LDP Router ID) للـ Neighbor غير قابل للوصول في الـ Routing Table، أو ACL تمنع TCP 646.</details>
3. لماذا يحتاج الاتصال الثنائي بين PE1 وPE2 مسارين LSP؟
   <details><summary>الإجابة</summary>لأن LSP أحادي الاتجاه؛ كل اتجاه يُبنى من تسميات يعلنها الـ Router التالي في ذلك الاتجاه.</details>
4. Packet بتسمية واحدة على Link بـ MTU 1500. ما أكبر IP Packet يمكن نقلها دون تجزئة إذا كان MPLS MTU على الـ Link 1500؟
   <details><summary>الإجابة</summary>1496 بايت، لأن التسمية تضيف 4 بايت (وتسميتان في L3VPN تخفضان الحد إلى 1492).</details>
5. ما الفرق بين LIB وLFIB؟
   <details><summary>الإجابة</summary>LIB تحفظ التسمية المحلية وكل التسميات المتعلمة من كل LDP Neighbors لكل Prefix (Liberal retention). LFIB تحتوي فقط التسمية الصادرة من الـ Neighbor التالي الذي اختاره IGP، وهي المستخدمة في التحويل.</details>
6. ما الفائدة من القلب الخالي من BGP، ولماذا يحتاج MPLS؟
   <details><summary>الإجابة</summary>Routers P لا تحمل جداول BGP الكبيرة فتقل الذاكرة والتعقيد. ذلك ممكن لأن PE الدخول يضع تسمية LSP نحو Loopback PE الخروج، فيحوّل القلب بالتسمية دون الحاجة إلى معرفة عنوان الوجهة النهائي.</details>

#### اللابات وبنك الأسئلة

- [Lab ENARSI 06-01: قلب MPLS مع LDP فوق OSPF والتحقق من التسميات وقلب خالٍ من BGP](../../../ccnp-enterprise/enarsi/06-mpls-fundamentals/labs/enarsi-lab-06-01-mpls-ldp-core/README.md) — المستوى المتوسط (intermediate).
- [وحدة ENARSI 06: أساسيات MPLS](../../../ccnp-enterprise/enarsi/06-mpls-fundamentals/README.md) للشرح الكامل بالإنجليزية.
- [الموضوع 2.2 في هذا الفصل](#topic-2.2) لخدمة L3VPN فوق MPLS.
- بنك الأسئلة: [23 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/enarsi-300-410-v1.1/2.1.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).

<a id="topic-2.2"></a>
### 2.2 — شبكات MPLS الافتراضية الخاصة على الطبقة الثالثة (Describe MPLS Layer 3 VPN)

#### الشرح

**MPLS L3VPN** (المعرّفة في RFC 4364، وتُعرف قديماً بـ RFC 2547bis) هي الخدمة التي يبيعها المزودون للمؤسسات لربط فروعها: يرى الـ Client شبكة المزود كأنها **Router واحد كبير** يتبادل معه المسارات، بينما يعزل المزود عملاءه عن بعضهم حتى لو استخدموا العناوين الخاصة نفسها. الامتحان يطلب **وصف** الخدمة، لكن فهم آليتها خطوة خطوة ضروري لتفسير أي سؤال سيناريو، وهي أيضاً تفسر لماذا تعمل VRF-Lite (الموضوع 1.7) كما تعمل.

**المكونات:**

- **CE (Customer Edge):** Router الـ Client، لا يعرف شيئاً عن MPLS، ويتبادل المسارات مع PE بـ Routing Protocol عادي (**PE-CE protocol**): Static Routes، أو OSPF، أو EIGRP، أو eBGP (الأكثر شيوعاً)، أو RIP.
- **PE (Provider Edge):** الـ Router الذي يحمل **VRF** لكل Client، ويتعلم مسارات الـ Client، ويوزعها على بقية PE عبر MP-BGP، ويضيف التسميات.
- **P (Provider):** Router القلب، يشغل IGP وLDP فقط، ولا يعرف أي مسار للـ Clients (قلب خالٍ من BGP — الموضوع 2.1).

**VRF (Virtual Routing and Forwarding):** Routing Table وجدول CEF مستقلان داخل PE لكل Client. الـ Interface نحو CE تُربط بالـ VRF بـ `vrf forwarding <name>`، فيصبح كل ما يصل منها يُبحث له في جدول ذلك الـ Client فقط. هذا يحل التداخل **محلياً**، لكن عند تبادل المسارات بين PE عبر BGP تظهر مشكلة: Prefix `10.1.1.0/24` للـ Client A ومثلها للـ Client B ستتصادمان في جدول BGP واحد.

**RD (Route Distinguisher):** قيمة **64 بتاً** تُلصق أمام Prefix IPv4 (32 بتاً) فتصنع Prefix **VPNv4 بطول 96 بتاً** فريدة. صيغتها `ASN:nn` أو `IP:nn` (مثل `65000:10`). وظيفتها **التمييز فقط** وليس لها أي دور في تحديد من يستورد المسار. يُضبط RD واحد لكل VRF على PE (وغالباً تُستخدم القيمة نفسها للـ Client في كل PE، أو قيمة مختلفة لكل PE في تصاميم الربط المزدوج).

**RT (Route Target):** **مجتمع BGP موسع (Extended community)** يُرفق بمسارات VPNv4. لكل VRF قيم **تصدير (export)** تُلصق بالمسارات الخارجة منه، وقيم **استيراد (import)** تحدد أي مسارات VPNv4 تدخل إليه. ولأن الاستيراد والتصدير مستقلان، يمكن بناء طوبولوجيات مرنة: شبكة كاملة لـ Client واحد (import = export)، أو **Hub-and-spoke**، أو **Extranet** يشارك فيه عميلان خدمة مشتركة. **RD يجعل المسار فريداً، وRT يحدد من يستورده.**

**MP-BGP بين PE:** Sessions iBGP (عادة بين Loopbacks، أو عبر عاكس مسارات) مع عائلة `address-family vpnv4`، ويجب تفعيل `send-community extended` (أو `both`) حتى تُنقل قيم RT. (يضيف IOS هذا الأمر تلقائياً في الغالب عند `neighbor activate` تحت `address-family vpnv4`، لكنه قد يُحذف يدوياً فيجب التحقق منه.) كل PE يعلن الـ Prefixes بعنوان تالٍ هو **Loopback الخاص به**، ومعها **تسمية VPN** يخصصها لهذه الـ Prefix أو لهذا الـ VRF.

**مكدس التسميتين في مسار البيانات:**

1. CE1 يرسل IP Packet عادية إلى PE1.
2. PE1 يبحث في جدول VRF الخاص بالـ Client، فيجد أن العنوان التالي هو PE2 (Loopback) مع **تسمية VPN** (الداخلية، تعلّمها من MP-BGP)، وتسمية **النقل (Transport)** الخارجية نحو Loopback PE2 (تعلّمها من LDP).
3. P يحوّل بالتسمية الخارجية فقط (Swap)، ولا يرى التسمية الداخلية.
4. الـ Router قبل الأخير يزيل التسمية الخارجية (PHP).
5. PE2 يستلم الـ Packet بالتسمية الداخلية وحدها، فيعرف منها أي VRF (أو أي CE Interface) تنتمي إليه، ويرسلها IP عادية إلى CE2.

**دورة المسار في الـ Control Plane:** CE2 يعلن `10.2.2.0/24` إلى PE2 ← PE2 يضعه في VRF الـ Client ← يُعاد توزيعه إلى BGP VPNv4 مع RD وRT التصدير وتسمية VPN (إذا كان PE-CE بروتوكولاً غير BGP يلزم `redistribute` داخل `address-family ipv4 vrf`) ← MP-BGP ينقله إلى PE1 ← PE1 يستورده إلى كل VRF تتطابق قيم استيراده مع RT ← يُعاد توزيعه إلى بروتوكول PE-CE نحو CE1.

**مقارنة سريعة:**

| البند | VRF-Lite | MPLS L3VPN |
|---|---|---|
| القلب | Interface أو Interface فرعية لكل VRF على كل Link | قلب MPLS مشترك واحد |
| تبادل المسارات | بروتوكول لكل VRF على كل Hop | MP-BGP VPNv4 بين PE فقط |
| RD/RT | RD اختياري محلياً | إلزاميان |
| قابلية التوسع | ضعيفة (لكل VRF إعداد في كل مكان) | عالية (آلاف الـ Clients) |

```mermaid
sequenceDiagram
    participant CE1
    participant PE1
    participant P
    participant PE2
    participant CE2
    CE2->>PE2: "eBGP/OSPF: 10.2.2.0/24"
    PE2->>PE1: "MP-BGP VPNv4: 65000:10:10.2.2.0/24، RT 65000:10، VPN label 30، NH 10.0.0.3"
    Note over PE1: "يستورد إلى VRF RED لأن import RT 65000:10"
    CE1->>PE1: "IP إلى 10.2.2.1"
    PE1->>P: "[LDP 18 | VPN 30 | IP]"
    P->>PE2: "PHP: [VPN 30 | IP]"
    PE2->>CE2: "IP عبر VRF RED"
```

#### مثال عملي

PE1 (AS 65000، Loopback `10.0.0.1`) وPE2 (Loopback `10.0.0.3`) يخدمان الـ Client RED. الإعداد على PE1 (للتوضيح؛ الامتحان يطلب الوصف):

```text
PE1(config)# vrf definition RED
PE1(config-vrf)#  rd 65000:10
PE1(config-vrf)#  address-family ipv4
PE1(config-vrf-af)#   route-target export 65000:10
PE1(config-vrf-af)#   route-target import 65000:10
PE1(config)# interface GigabitEthernet0/0.10
PE1(config-subif)#  encapsulation dot1Q 10
PE1(config-subif)#  vrf forwarding RED
PE1(config-subif)#  ip address 10.255.101.2 255.255.255.252
PE1(config)# router bgp 65000
PE1(config-router)#  neighbor 10.0.0.3 remote-as 65000
PE1(config-router)#  neighbor 10.0.0.3 update-source Loopback0
PE1(config-router)#  address-family vpnv4
PE1(config-router-af)#   neighbor 10.0.0.3 activate
PE1(config-router-af)#   neighbor 10.0.0.3 send-community extended
PE1(config-router)#  address-family ipv4 vrf RED
PE1(config-router-af)#   redistribute ospf 10
```

التحقق (مخرجات تمثيلية):

```text
PE1# show bgp vpnv4 unicast vrf RED 10.2.2.0
BGP routing table entry for 65000:10:10.2.2.0/24, version 21
Paths: (1 available, best #1, table RED)
  65002
    10.0.0.3 (metric 3) (via default) from 10.0.0.3 (10.0.0.3)
      Origin IGP, metric 0, localpref 100, valid, internal, best
      Extended Community: RT:65000:10
      mpls labels in/out nolabel/30

PE1# show ip route vrf RED 10.2.2.0
Routing entry for 10.2.2.0/24
  Known via "bgp 65000", distance 200, metric 0
  Last update from 10.0.0.3 00:05:12 ago
  Routing Descriptor Blocks:
  * 10.0.0.3 (default), from 10.0.0.3, 00:05:12 ago
      MPLS label: 30
```

لاحظ العنوان التالي `10.0.0.3 (default)`: أي أن Loopback PE2 يُحل في الجدول العام (عبر LSP)، بينما المسار نفسه في VRF RED، والتسمية الداخلية 30.

#### الأخطاء الشائعة

- **الخلط بين RD وRT**: تطابق RD لا يعني الاستيراد؛ RT هو الذي يحدد.
- **نسيان `send-community extended`** فتصل المسارات دون RT ولا يستوردها أي VRF.
- **نسيان الـ Redistribution** بين بروتوكول PE-CE وBGP داخل `address-family ipv4 vrf` (في الاتجاهين).
- **تلخيص Loopback الـ PE في IGP**، فلا يوجد LSP كامل `/32` نحو العنوان التالي فتفشل الحركة رغم ظهور المسارات.
- **إضافة `vrf forwarding` على Interface عليها عنوان** فيُحذف العنوان ويجب إعادة كتابته.
- **توقع أن P يحتاج إعداد VRF أو BGP**؛ لا يحتاج.

#### استكشاف الأعطال

1. `show vrf` و`show ip vrf interfaces`: الـ Interfaces المربوطة بالـ VRF وقيمة RD.
2. `show ip route vrf <name>`: هل مسارات CE المحلي موجودة؟ ثم `ping vrf <name> <CE>`.
3. `show bgp vpnv4 unicast all summary`: VPNv4 Session بين PE قائمة؟
4. `show bgp vpnv4 unicast vrf <name> <prefix>`: هل وصل المسار؟ وهل يحمل RT الصحيح وتسمية؟
5. `show mpls forwarding-table <PE-loopback> 32` و`traceroute` بين Loopbacks الـ PE: هل LSP سليم؟
6. على CE البعيد: هل وصلته المسارات عبر بروتوكول PE-CE؟ (الـ Redistribution في الاتجاه المعاكس).

#### نقاط مهمة للامتحان

- CE لا يعرف MPLS، وPE يحمل VRF وMP-BGP، وP يشغل IGP وLDP فقط.
- RD قيمة 64 بتاً تجعل الـ Prefix VPNv4 فريدة (96 بتاً)، ولا تحدد الاستيراد.
- RT مجتمع موسع يحدد التصدير والاستيراد بين VRF، ويحتاج `send-community extended`.
- مسار البيانات يستخدم تسميتين: خارجية للنقل (LDP) وداخلية لـ VPN (MP-BGP).
- العنوان التالي لمسارات VPNv4 هو Loopback الـ PE ويجب أن يكون له LSP كامل.
- VRF-Lite يعزل الجداول دون MPLS أو MP-BGP، لكنه يحتاج إعداداً لكل VRF على كل Hop.

#### أسئلة مراجعة

1. عميلان يستخدمان `10.1.1.0/24` على PE واحد. ما الذي يمنع تصادمهما في جدول BGP؟
   <details><summary>الإجابة</summary>RD مختلف لكل VRF، فتصبح الـ Prefixes الاثنان `65000:10:10.1.1.0/24` و`65000:20:10.1.1.0/24` مختلفتين في جدول VPNv4.</details>
2. المسارات تصل إلى PE1 في جدول VPNv4 لكنها لا تظهر في `show ip route vrf RED`. ما أول ما تفحصه؟
   <details><summary>الإجابة</summary>قيم RT: هل RT المرفقة بالمسار تطابق `route-target import` في VRF RED؟ وهل أُرسلت المجتمعات الموسعة أصلاً (`send-community extended`)؟</details>
3. لماذا لا يحتاج Router P إلى أي معلومات عن مسارات الـ Clients؟
   <details><summary>الإجابة</summary>لأنه يحوّل بالتسمية الخارجية الموجهة إلى Loopback PE الخروج فقط، والتسمية الداخلية ومسارات الـ Client يعرفها PE فقط.</details>
4. ما دور التسمية الداخلية عند وصول الـ Packet إلى PE2؟
   <details><summary>الإجابة</summary>تخبر PE2 بأي VRF (أو أي CE) تنتمي الـ Packet، لأن عنوان IP وحده قد يتكرر بين الـ Clients.</details>
5. تريد أن يصل فرعا الـ Client إلى المقر فقط ولا يصلا إلى بعضهما. كيف تستخدم RT؟
   <details><summary>الإجابة</summary>تصميم Hub-and-spoke: VRF المقر يصدّر RT-HUB ويستورد RT-SPOKE، وVRF الفروع يصدّر RT-SPOKE ويستورد RT-HUB فقط، فلا تستورد الفروع مسارات بعضها.</details>
6. ما الـ Administrative Distance لمسار VPNv4 مستورد من PE آخر عبر iBGP، ولماذا يهم ذلك؟
   <details><summary>الإجابة</summary>200 (iBGP)، وقد يهم عندما يتعلم PE الـ Prefix نفسها من CE ببروتوكول آخر، مثلاً في موقع متصل بالمزود والإنترنت معاً، فتتغير الأولوية.</details>

#### اللابات وبنك الأسئلة

- [Lab ENARSI 08-01: VRF-Lite مع عناوين متداخلة و(إضافياً) MPLS L3VPN مع MP-BGP VPNv4](../../../ccnp-enterprise/enarsi/08-vrf-and-mp-bgp/labs/enarsi-lab-08-01-vrf-lite-and-l3vpn/README.md) — المستوى المتقدم (advanced).
- [Lab ENARSI 06-01: قلب MPLS مع LDP فوق OSPF](../../../ccnp-enterprise/enarsi/06-mpls-fundamentals/labs/enarsi-lab-06-01-mpls-ldp-core/README.md) — المستوى المتوسط (intermediate)، أساس القلب.
- [وحدة ENARSI 08: VRF وMP-BGP](../../../ccnp-enterprise/enarsi/08-vrf-and-mp-bgp/README.md) و[وحدة ENARSI 06: أساسيات MPLS](../../../ccnp-enterprise/enarsi/06-mpls-fundamentals/README.md).
- [الموضوع 2.1 في هذا الفصل](#topic-2.1) لعمليات MPLS.

<a id="topic-2.3.a"></a>
### 2.3.a — أنفاق GRE وmGRE (GRE/mGRE)

#### الشرح

يبدأ الهدف 2.3 «إعداد DMVPN بمحور واحد والتحقق منها» (Configure and verify DMVPN (single hub)) من الطبقة الأولى في DMVPN: الـ Tunnel نفسه. **DMVPN (Dynamic Multipoint VPN)** حل من سيسكو يجمع أربع تقنيات معيارية: **mGRE** لبناء Tunnel واحد متعدد النقاط، و**NHRP** لحل عناوين الـ Tunnel إلى عناوين حقيقية (2.3.b)، و**IPsec** للحماية (2.3.c)، و**Routing Protocol** فوق الـ Tunnel. الهدف: شبكة فروع فوق الإنترنت يُضاف إليها فرع جديد دون تعديل المحور، وتُبنى فيها Tunnels مباشرة بين الفروع عند الحاجة.

**GRE (Generic Routing Encapsulation — RFC 2784):** يغلف أي Packet (IPv4 أو IPv6 أو Multicast أو حتى بروتوكولات غير IP) داخل IP Packet جديدة **برقم البروتوكول 47**. الـ Header الخارجية تحمل عنواني **المصدر والوجهة للـ Tunnel** (عناوين الشبكة الأساسية — Underlay أو **NBMA** بلغة NHRP)، ثم GRE Header بطول **4 بايت** أساسية، ثم الـ Packet الأصلية (Overlay). **الحمل الإضافي 24 بايت** (20 لـ IP Header الخارجية و4 لـ GRE)، ويصبح 28 مع حقل **المفتاح (Tunnel key)** الاختياري. GRE **لا يشفر** شيئاً؛ هو مجرد Encapsulation، ولذلك يُدمج مع IPsec. ومزيته الكبرى على Tunnels IPsec الخالصة أنه **يحمل Multicast**، فتعمل فوقه الـ Routing Protocols (OSPF وEIGRP) كأن الـ Tunnel Link عادي.

**GRE Tunnel من نقطة إلى نقطة:** يحتاج `tunnel source` (Interface أو عنوان محلي) و`tunnel destination` (عنوان الطرف الآخر) وعنواناً على الـ Interface النفقية. النمط الافتراضي `tunnel mode gre ip`. وتصبح الـ Interface `up/up` عندما يوجد مسار إلى الوجهة ويكون المصدر `up`، حتى لو كان الطرف الآخر غير موجود؛ لكشف ذلك تُستخدم **GRE keepalives** (`keepalive 10 3`) على الـ Tunnels نقطة إلى نقطة فقط. هذا هو أساس **DMVPN المرحلة 1** في الفروع.

**mGRE (Multipoint GRE):** `tunnel mode gre multipoint` يلغي `tunnel destination`؛ الـ Interface النفقية واحدة وتمثل **شبكة متعددة الوصول غير بثية (NBMA)** كأنها Subnet واحدة (مثلاً `172.16.0.0/24`) يتصل بها كل المشاركين. لكن من أين يعرف الـ Router العنوان الحقيقي الذي يغلف إليه Packet موجهة إلى `172.16.0.12`؟ من **NHRP**، وهذا ما يجعل mGRE وNHRP متلازمين. ولأن mGRE لا يعرف جيرانه مسبقاً، يجب تعريف من تُنسخ إليهم Packets Multicast (مثل Hello للـ Routing Protocols) بـ `ip nhrp map multicast`.

**مراحل DMVPN (Phases):**

| المرحلة | Interface المحور | Interface الفرع | فرع إلى فرع | الـ Summarization على المحور |
|---|---|---|---|---|
| 1 | mGRE | GRE نقطة إلى نقطة | لا، كل الحركة عبر المحور | مسموح (أو افتراضي فقط) |
| 2 | mGRE | mGRE | نعم، بشرط أن يبقى العنوان التالي هو الفرع البعيد | ممنوع (يكسر الـ Tunnels المباشرة) |
| 3 | mGRE + `ip nhrp redirect` | mGRE + `ip nhrp shortcut` | نعم، عبر إعادة توجيه NHRP | مسموح ومستحسن |

المرحلة 3 هي التصميم الحديث الموصى به، وتفاصيل الـ Tunnels المباشرة في الموضوع 2.3.e.

**الإعدادات المشتركة لـ Interface الـ Tunnel:**

- `tunnel source GigabitEthernet0/0`: الـ Interface المتجهة إلى الإنترنت.
- `tunnel key <n>`: معرّف يفصل بين عدة Tunnels mGRE بالمصدر نفسه؛ يجب أن **يتطابق** على كل المشاركين. (قد يمنع المفتاح التحويل المسرّع بالأجهزة على بعض المنصات، حسب المنصة.)
- `ip mtu 1400` و`ip tcp adjust-mss 1360`: لأن الحمل الإضافي لـ GRE وIPsec قد يتجاوز 70 بايتاً، فيُخفض MTU الـ Tunnel إلى 1400 لترك هامش، ويُخفض MSS لـ TCP إلى 1400 ناقص 40 (ترويستا IP وTCP) = 1360، فلا تتجزأ TCP Sessions.
- `bandwidth` و`delay` (اختياري) لأن الـ Routing Protocols تحسب قيمها منها، والقيم الافتراضية للـ Tunnel منخفضة جداً.

**التوجيه التكراري (Recursive routing):** إذا تعلّم الـ Router مسار **عنوان وجهة الـ Tunnel** عبر الـ Tunnel نفسه (مثلاً لأن الـ Routing Protocol فوق الـ Tunnel أعلن شبكة الإنترنت)، يصبح الـ Tunnel معتمداً على نفسه، فيسقطه IOS برسالة `%TUN-5-RECURDOWN` ثم يعيد المحاولة فيتأرجح. الحل: لا تعلن شبكات Underlay داخل بروتوكول Overlay، واستخدم مساراً افتراضياً ثابتاً نحو مزود الإنترنت، أو افصل الـ Underlay في **Front-door VRF** (`tunnel vrf <name>`).

```mermaid
flowchart LR
    subgraph PKT["حزمة GRE على السلك"]
        direction LR
        A["IP خارجي 20B<br/>src 198.51.100.2<br/>dst 203.0.113.2<br/>proto 47"] --> B["GRE 4B<br/>(+4 key)"] --> C["IP داخلي<br/>src 10.1.10.5<br/>dst 10.0.10.5"] --> D["البيانات"]
    end
```

#### مثال عملي

المحور HUB (`203.0.113.2`) والفرع SPOKE1 (`198.51.100.2`) بشبكة Tunnel `172.16.0.0/24`. إعداد الـ Tunnel متعدد النقاط على المحور (NHRP مختصر هنا ويُفصّل في 2.3.b):

```text
HUB(config)# interface Tunnel0
HUB(config-if)#  ip address 172.16.0.1 255.255.255.0
HUB(config-if)#  ip mtu 1400
HUB(config-if)#  ip tcp adjust-mss 1360
HUB(config-if)#  ip nhrp network-id 100
HUB(config-if)#  ip nhrp map multicast dynamic
HUB(config-if)#  tunnel source GigabitEthernet0/0
HUB(config-if)#  tunnel mode gre multipoint
HUB(config-if)#  tunnel key 100
```

وعلى الفرع (mGRE أيضاً لدعم المرحلتين 2 و3):

```text
SPOKE1(config)# interface Tunnel0
SPOKE1(config-if)#  ip address 172.16.0.11 255.255.255.0
SPOKE1(config-if)#  ip mtu 1400
SPOKE1(config-if)#  ip tcp adjust-mss 1360
SPOKE1(config-if)#  ip nhrp network-id 100
SPOKE1(config-if)#  ip nhrp nhs 172.16.0.1 nbma 203.0.113.2 multicast
SPOKE1(config-if)#  tunnel source GigabitEthernet0/0
SPOKE1(config-if)#  tunnel mode gre multipoint
SPOKE1(config-if)#  tunnel key 100
```

التحقق (مخرجات تمثيلية):

```text
SPOKE1# show interfaces Tunnel0 | include line protocol|Tunnel source|protocol/transport|key
Tunnel0 is up, line protocol is up
  Tunnel source 198.51.100.2 (GigabitEthernet0/0)
  Tunnel protocol/transport multi-GRE/IP
    Key 0x64, sequencing disabled

SPOKE1# ping 172.16.0.1 source Tunnel0
!!!!!
```

القيمة `0x64` هي 100 بالست عشري. وحساب الحمل: IP Packet بحجم 1400 داخل GRE مع مفتاح تصبح 1400 + 28 = 1428 بايتاً قبل IPsec، وهذا ما يترك هامشاً لـ ESP Headers تحت 1500.

#### الأخطاء الشائعة

- **`tunnel key` غير متطابق** بين المحور والفرع، فتُسقط الـ Packets بصمت رغم أن الـ Interfaces الاثنين `up`.
- **ترك `tunnel destination`** مع `tunnel mode gre multipoint`؛ الوجهة الثابتة تتعارض مع فكرة mGRE، فاحذفها ودع NHRP يحدد الوجهات.
- **عدم خفض MTU وMSS**، فتعمل ping الصغيرة وتفشل صفحات الويب ونقل الملفات.
- **إعلان شبكة Underlay في الـ Routing Protocol فوق الـ Tunnel** فيحدث التوجيه التكراري.
- **عدم وجود مسار إلى عنوان الوجهة الحقيقي** (Default Route نحو الإنترنت مفقود).
- **ACL على Interface الإنترنت تمنع البروتوكول 47** (أو ESP وUDP 500/4500 عند استخدام IPsec).
- **الظن أن `up/up` في الـ Tunnels يعني أن الطرف الآخر حي**؛ ليس بالضرورة.

#### استكشاف الأعطال

1. **Underlay أولاً:** `ping <remote-NBMA> source <tunnel-source>`؛ إن فشل فالمشكلة ليست في DMVPN.
2. `show interfaces Tunnel0`: الحالة، والمصدر، والنمط (`multi-GRE/IP`)، والمفتاح، وMTU.
3. `show ip interface Tunnel0 | include MTU|TCP` للتحقق من MTU وMSS.
4. `show logging | include TUN`: رسائل التوجيه التكراري.
5. `ping 172.16.0.1 size 1400 df-bit` لاختبار MTU عبر الـ Tunnel.
6. `show ip route <remote-NBMA>`: يجب أن يكون المسار عبر الـ Interface الفيزيائية لا عبر Tunnel0.
7. ثم انتقل إلى NHRP (`show dmvpn`) كما في 2.3.b.

#### نقاط مهمة للامتحان

- GRE رقم البروتوكول 47، وحمله الإضافي 24 بايتاً (28 مع المفتاح)، ولا يشفر.
- GRE يحمل Multicast فتعمل فوقه الـ Routing Protocols، بخلاف IPsec الخالص.
- mGRE: `tunnel mode gre multipoint` بلا `tunnel destination`، ويعتمد على NHRP لحل العناوين.
- `tunnel key` يجب أن يتطابق على كل أعضاء DMVPN.
- القيم الموصى بها: `ip mtu 1400` و`ip tcp adjust-mss 1360`.
- المراحل: 1 (فروع GRE نقطة إلى نقطة)، 2 (فروع mGRE وبلا تلخيص)، 3 (redirect/shortcut ومع تلخيص).
- التوجيه التكراري يسقط الـ Tunnel برسالة `%TUN-5-RECURDOWN`.

#### أسئلة مراجعة

1. لماذا لا تستطيع Interface mGRE إرسال Hello لبروتوكول EIGRP إلى الفروع دون إعداد إضافي؟
   <details><summary>الإجابة</summary>لأن mGRE شبكة NBMA لا تعرف وجهات Multicast. يلزم `ip nhrp map multicast dynamic` على المحور (ينسخ Multicast إلى كل فرع مسجل) و`multicast` مع NHS على الفروع.</details>
2. الـ Tunnel بين المحور وفرع جديد `up/up`، وping عبر الـ Tunnel يفشل، وping بين عناوين الإنترنت ينجح. ما الذي تقارنه أولاً؟
   <details><summary>الإجابة</summary>`tunnel key` و`ip nhrp network-id`/NHS وعنوان الـ Subnet للـ Tunnel، ثم ACL على البروتوكول 47.</details>
3. ما حجم الـ Packet على السلك لـ Packet داخلية 1400 بايت عبر GRE بمفتاح ودون IPsec؟
   <details><summary>الإجابة</summary>1400 + 20 (IP خارجي) + 4 (GRE) + 4 (المفتاح) = 1428 بايتاً.</details>
4. ما الفرق الجوهري بين المرحلة 1 والمرحلة 2 من DMVPN في إعداد الفرع؟
   <details><summary>الإجابة</summary>في المرحلة 1 Interface الفرع GRE نقطة إلى نقطة بوجهة هي المحور، فلا يمكن بناء Tunnels مباشرة. في المرحلة 2 Interface الفرع mGRE، فيمكنه حل عناوين الفروع الأخرى وبناء Tunnels مباشرة.</details>
5. الـ Tunnel يتأرجح كل دقيقة تقريباً مع رسالة `%TUN-5-RECURDOWN`. ما السبب والحل؟
   <details><summary>الإجابة</summary>عنوان وجهة الـ Tunnel (أو شبكته) يُتعلم عبر الـ Tunnel نفسه من الـ Routing Protocol. الحل منع إعلان شبكات الإنترنت داخل البروتوكول فوق الـ Tunnel، والاعتماد على Static Route نحو الإنترنت، أو Front-door VRF.</details>
6. لماذا تُضبط `ip tcp adjust-mss 1360` بالتحديد مع `ip mtu 1400`؟
   <details><summary>الإجابة</summary>MSS هو حجم بيانات TCP، ويساوي MTU ناقص 20 لـ IP Header و20 لـ TCP Header: 1400 − 40 = 1360.</details>

#### اللابات وبنك الأسئلة

- [Lab ENARSI 07-01: DMVPN بمحور واحد في المرحلة 3 مع NHRP وحماية IPsec وEIGRP فوق الـ Tunnel](../../../ccnp-enterprise/enarsi/07-vpn-technologies/labs/enarsi-lab-07-01-dmvpn-phase3/README.md) — المستوى المتقدم (advanced).
- [وحدة ENARSI 07: تقنيات VPN](../../../ccnp-enterprise/enarsi/07-vpn-technologies/README.md) للشرح الكامل بالإنجليزية.
- [GRE Tunnels في كتاب CCNA (الجزء القديم)](../ccna-200-301-v1.1/L3-legacy-wan-management.md#legacy-gre-tunnels) و[مفهوم DMVPN وتقنيات WAN القديمة](../ccna-200-301-v1.1/L3-legacy-wan-management.md#legacy-frame-relay-legacy-wan).
- [وحدة ENCOR 08: VRF وGRE وIPsec](../../../ccnp-enterprise/encor/08-vrf-gre-and-ipsec/README.md).

<a id="topic-2.3.b"></a>
### 2.3.b — بروتوكول NHRP (NHRP)

#### الشرح

ضمن الهدف 2.3 «إعداد DMVPN بمحور واحد والتحقق منها»، يُعد **NHRP (Next Hop Resolution Protocol — RFC 2332)** «عقل» DMVPN. على Interface mGRE يعرف الـ Router **عنوان الـ Tunnel (Tunnel/Overlay address)** للجهة التي يريد الوصول إليها، لكنه يحتاج **العنوان الحقيقي (NBMA/Underlay address)** ليضعه وجهةً في GRE Header الخارجية. NHRP يؤدي هذه المهمة، ويشبه في فكرته **ARP**: ARP يربط IP بعنوان MAC، وNHRP يربط عنوان الـ Tunnel بعنوان NBMA.

**الأدوار:**

- **NHS (Next Hop Server):** المحور (Hub). يحتفظ بقاعدة بيانات بكل الفروع المسجلة: عنوان الـ Tunnel ← عنوان NBMA.
- **NHC (Next Hop Client):** الفرع (Spoke). يُضبط بعنوان NHS (عنوان الـ Tunnel وعنوان NBMA للمحور) لأنه لا يستطيع اكتشافه.

**رسائل NHRP الأساسية:**

| الرسالة | الاتجاه | الغرض |
|---|---|---|
| Registration Request/Reply | الطلب من NHC إلى NHS، والرد من NHS إلى NHC | الفرع يسجل ربط عنوانيه لدى المحور، ويجدد التسجيل دورياً |
| Resolution Request/Reply | الطلب من NHC عبر NHS إلى الفرع الهدف، والرد من الفرع الهدف مباشرة | طلب عنوان NBMA لعنوان Tunnel فرع آخر (المرحلتان 2 و3) |
| Redirect (Traffic Indication) | من NHS (المحور) إلى NHC الذي أرسل الحركة | في المرحلة 3: المحور ينبه الفرع إلى وجود طريق أقصر |
| Purge Request/Reply | من أي طرف | حذف ربط لم يعد صالحاً |
| Error Indication | من أي طرف | الإبلاغ عن خطأ في رسالة NHRP |

رسائل NHRP تُغلف داخل GRE نفسه، لذلك يجب أن يعمل الـ Tunnel (المفتاح والمصدر) قبل أن يعمل NHRP.

**التسجيل (Registration):** عند تشغيل الفرع يرسل Registration Request إلى NHS يحمل عنوان نفقه وعنوان NBMA (كما يراه هو، وإذا كان خلف NAT يرى المحور العنوان بعد الترجمة ويعتمده بفضل امتداد NAT في NHRP)، و**مدة الصلاحية (Holdtime)**. المحور ينشئ إدخالاً **ديناميكياً (Dynamic)** ويرد. ويعيد الفرع التسجيل دورياً، افتراضياً كل **ثلث** مدة الصلاحية، ويمكن تغييرها بـ `ip nhrp registration timeout <s>`. والقيمة الافتراضية لـ `ip nhrp holdtime` هي **7200 ثانية** في IOS، ويُنصح عادة بقيم أقصر (مثل 300–600) حتى تُزال الإدخالات القديمة بسرعة.

**علم «فريد» (Unique):** يسجل الفرع افتراضياً بعلم Unique، فإذا تغيّر عنوان NBMA للفرع (مثلاً عنوان DHCP جديد من المزود) قبل انتهاء الإدخال القديم، يرفض المحور التسجيل الجديد. الحل `ip nhrp registration no-unique` على الفروع ذات العناوين المتغيرة.

**الأوامر الأساسية على الـ Interface النفقية:**

- `ip nhrp network-id <n>`: **يفعّل NHRP** على الـ Interface. القيمة **محلية الدلالة** (لا تُرسل في الرسائل) لكن الممارسة الجيدة توحيدها.
- `ip nhrp authentication <string>`: كلمة حتى **8 أحرف** تُرسل **نصاً واضحاً**، ويجب أن تتطابق على الجميع. هي تمييز لا أمن حقيقي؛ الأمن من IPsec.
- `ip nhrp map multicast dynamic` (المحور): انسخ Multicast Packets إلى كل فرع يسجل ديناميكياً، فتصل Hello للـ Routing Protocols.
- على الفرع بالصيغة الحديثة: `ip nhrp nhs <hub-tunnel-ip> nbma <hub-nbma-ip> multicast` في سطر واحد. وبالصيغة التقليدية ثلاثة أسطر: `ip nhrp map <hub-tunnel> <hub-nbma>` (ربط ثابت)، و`ip nhrp map multicast <hub-nbma>`، و`ip nhrp nhs <hub-tunnel>`. الصيغتان تؤديان الغرض نفسه، والحديثة متاحة في الإصدارات الأحدث من IOS (حسب الإصدار).
- `ip nhrp redirect` (المحور) و`ip nhrp shortcut` (الفروع) للمرحلة 3 (الموضوع 2.3.e).

**قراءة `show dmvpn`:** أهم أمر في DMVPN. يعرض لكل Peer: عدد الإدخالات، وعنوان NBMA، وعنوان الـ Tunnel، والحالة (`UP` أو `NHRP` أو `IKE` أو `IPSEC`...)، ومدة الحالة، والسمات: **S** ثابت (Static)، و**D** ديناميكي، و**I** غير مكتمل (Incomplete: طلب حل لم يُرد عليه)، و**N** خلف NAT، و**T1/T2** لمسارات NHRP المثبتة واستبدال العنوان التالي في المرحلة 3. حالة غير `UP` تدل على الطبقة المتعطلة: `IKE` مثلاً يعني أن المرحلة الأولى لـ IPsec لم تكتمل.

```mermaid
sequenceDiagram
    participant S1 as "SPOKE1 (NHC)<br/>Tu 172.16.0.11 / NBMA 198.51.100.2"
    participant H as "HUB (NHS)<br/>Tu 172.16.0.1 / NBMA 203.0.113.2"
    S1->>H: "Registration Request: 172.16.0.11 = 198.51.100.2، holdtime 300"
    H-->>S1: "Registration Reply: Success"
    Note over H: "إدخال Dynamic + إضافة 198.51.100.2 لقائمة Multicast"
    H->>S1: "EIGRP Hello (Multicast منسوخ Unicast داخل GRE)"
    S1->>H: "EIGRP Hello"
    Note over S1,H: "تجديد التسجيل كل 100 ثانية (ثلث 300)"
```

#### مثال عملي

استكمالاً لإعداد 2.3.a، نضيف المصادقة ومدة الصلاحية على المحور والفروع:

```text
HUB(config)# interface Tunnel0
HUB(config-if)#  ip nhrp authentication CHANGE_M
HUB(config-if)#  ip nhrp holdtime 300
HUB(config-if)#  ip nhrp map multicast dynamic
SPOKE1(config)# interface Tunnel0
SPOKE1(config-if)#  ip nhrp authentication CHANGE_M
SPOKE1(config-if)#  ip nhrp holdtime 300
SPOKE1(config-if)#  ip nhrp nhs 172.16.0.1 nbma 203.0.113.2 multicast
SPOKE1(config-if)#  ip nhrp registration no-unique
```

(الكلمة `CHANGE_M` ليست كلمة حقيقية، بل هي أول 8 أحرف من القيمة النائبة لـ Lab `CHANGE_ME_LAB_ONLY` المستخدمة في كل الكتاب، اقتُطعت لأن حد `ip nhrp authentication` هو 8 أحرف. استبدلها في شبكتك بقيمة خاصة بك، وتذكر أنها تُرسل نصاً واضحاً.)

التحقق على المحور (مخرجات تمثيلية):

```text
HUB# show dmvpn
Legend: Attrb --> S - Static, D - Dynamic, I - Incomplete
        N - NATed, L - Local, X - No Socket
        T1 - Route Installed, T2 - Nexthop-override
==========================================================================
Interface: Tunnel0, IPv4 NHRP Details
Type:Hub, NHRP Peers:2,

 # Ent  Peer NBMA Addr Peer Tunnel Add State  UpDn Tm Attrb
 ----- --------------- --------------- ----- -------- -----
     1 198.51.100.2        172.16.0.11    UP 00:10:11     D
     1 192.0.2.2           172.16.0.12    UP 00:10:05     D

HUB# show ip nhrp
172.16.0.11/32 via 172.16.0.11
   Tunnel0 created 00:10:11, expire 00:04:48
   Type: dynamic, Flags: registered used nhop
   NBMA address: 198.51.100.2
172.16.0.12/32 via 172.16.0.12
   Tunnel0 created 00:10:05, expire 00:04:52
   Type: dynamic, Flags: registered used nhop
   NBMA address: 192.0.2.2
```

وعلى الفرع يظهر المحور بسمة **S** (ثابت) لأنه مضبوط يدوياً، و`show ip nhrp nhs detail` يبين أن NHS يستجيب (`RE` أو `R` بحسب الإصدار).

#### الأخطاء الشائعة

- **غياب `ip nhrp network-id`** على Interface: NHRP غير مفعّل أصلاً.
- **كلمة مصادقة NHRP غير متطابقة** فيُرفض التسجيل. وإذا أُدخلت كلمة أطول من 8 أحرف فقد يرفضها الإصدار أو يقتطعها (حسب الإصدار)، فالتزم بـ 8 أحرف أو أقل على كل الأطراف.
- **عكس عنواني الـ Tunnel وNBMA** في `ip nhrp map` أو `ip nhrp nhs ... nbma`.
- **نسيان `ip nhrp map multicast dynamic` على المحور** أو `multicast` على الفرع، فيتكون NHRP لكن لا يتكون Adjacency الـ Routing Protocol.
- **عنوان NBMA للفرع تغيّر** والمحور يرفض التسجيل بسبب علم Unique؛ الحل `no-unique` أو انتظار انتهاء الإدخال أو `clear ip nhrp`.
- **مدة صلاحية طويلة جداً** فتبقى إدخالات قديمة وتُرسل الحركة إلى عناوين لم تعد صالحة.
- **عنوان NHS خارج شبكة الـ Tunnel الفرعية** أو غير مطابق لعنوان المحور الفعلي.

#### استكشاف الأعطال

1. **Underlay:** `ping 203.0.113.2 source GigabitEthernet0/0` من الفرع.
2. **الـ Tunnel:** `show interfaces Tunnel0` (المفتاح والنمط والمصدر)، انظر 2.3.a.
3. **NHRP على الفرع:** `show ip nhrp nhs detail` و`show dmvpn`: هل المحور ظاهر وحالته `UP`؟ حالة `NHRP` تعني أن التسجيل لم يكتمل.
4. **NHRP على المحور:** `show ip nhrp` و`show dmvpn`: هل سُجل الفرع بعنوان NBMA الصحيح (بعد NAT إن وُجد)؟
5. `show ip nhrp traffic`: عدادات الطلبات والردود المرسلة والمستلمة؛ طلبات بلا ردود تشير إلى رفض أو فقدان.
6. `debug nhrp packet` و`debug nhrp` في الـ Lab: سبب رفض التسجيل (مصادقة، Unique، network-id).
7. إذا كانت الحالة `IKE` أو `IPSEC` فانتقل إلى 2.3.c.
8. `clear ip nhrp` لإعادة بناء الإدخالات بعد التصحيح.

#### نقاط مهمة للامتحان

- NHRP يربط عنوان الـ Tunnel بعنوان NBMA؛ المحور NHS والفروع NHC.
- `ip nhrp network-id` يفعّل NHRP وقيمته محلية الدلالة؛ `ip nhrp authentication` حتى 8 أحرف نصاً واضحاً ويجب أن يتطابق.
- المحور: `ip nhrp map multicast dynamic`؛ الفرع: `ip nhrp nhs <tunnel> nbma <nbma> multicast` (أو الصيغة التقليدية بثلاثة أسطر).
- `ip nhrp holdtime` الافتراضي 7200 ثانية، والتسجيل يتجدد كل ثلث المدة افتراضياً.
- في `show dmvpn`: S ثابت، وD ديناميكي، وI غير مكتمل، وN خلف NAT، والحالة UP تعني اكتمال كل الطبقات.
- `ip nhrp redirect` على المحور و`ip nhrp shortcut` على الفروع للمرحلة 3.

#### أسئلة مراجعة

1. فرع جديد يظهر في `show dmvpn` على نفسه بحالة `NHRP` تجاه المحور، والمحور لا يرى الفرع. ما ثلاثة أشياء تفحصها؟
   <details><summary>الإجابة</summary>تطابق `ip nhrp authentication` و`tunnel key`، وصحة `ip nhrp nhs ... nbma` (عنوان NBMA للمحور)، ووصول Underlay وعدم منع GRE بقائمة تحكم.</details>
2. فرع بعنوان DHCP من مزوده تغير عنوانه، ومنذ ذلك الحين يرفض المحور تسجيله لعدة ساعات. لماذا وما الحل؟
   <details><summary>الإجابة</summary>الإدخال القديم ما زال صالحاً بعلم Unique، فيرفض المحور عنواناً جديداً لعنوان الـ Tunnel نفسه. الحل `ip nhrp registration no-unique` على الفرع، وخفض `holdtime`، أو `clear ip nhrp` على المحور.</details>
3. NHRP سليم و`show dmvpn` يعرض UP، لكن EIGRP Adjacency بين المحور والفرع لا يتكون. ما الأمر الناقص الأرجح على المحور؟
   <details><summary>الإجابة</summary>`ip nhrp map multicast dynamic`، فلا تُنسخ Packets Multicast (Hello) إلى الفروع.</details>
4. ما معنى السمة `I` في `show dmvpn` على فرع؟
   <details><summary>الإجابة</summary>إدخال غير مكتمل (Incomplete): أرسل الفرع طلب حل لعنوان Tunnel ولم يصله الرد بعد، وغالباً تُسقط الحركة نحو تلك الوجهة حتى يكتمل.</details>
5. إذا كانت `ip nhrp holdtime 600` ولم يُضبط موعد التسجيل، فكل كم يعيد الفرع التسجيل؟
   <details><summary>الإجابة</summary>كل 200 ثانية، أي ثلث مدة الصلاحية.</details>
6. هل يجب أن تتطابق قيمة `ip nhrp network-id` بين المحور والفروع؟
   <details><summary>الإجابة</summary>تقنياً لا، لأنها محلية الدلالة ولا تُرسل في الرسائل، لكنها مطلوبة لتفعيل NHRP، والممارسة الجيدة توحيدها لتسهيل الإدارة.</details>

#### اللابات وبنك الأسئلة

- [Lab ENARSI 07-01: DMVPN بمحور واحد في المرحلة 3 مع NHRP وحماية IPsec وEIGRP فوق الـ Tunnel](../../../ccnp-enterprise/enarsi/07-vpn-technologies/labs/enarsi-lab-07-01-dmvpn-phase3/README.md) — المستوى المتقدم (advanced).
- [Lab ENARSI 10-01: عشر تذاكر استكشاف أعطال متعددة البروتوكولات (منها DMVPN)](../../../ccnp-enterprise/enarsi/10-advanced-troubleshooting/labs/enarsi-lab-10-01-capstone-troubleshooting/README.md) — مستوى الخبراء (expert).
- [وحدة ENARSI 07: تقنيات VPN](../../../ccnp-enterprise/enarsi/07-vpn-technologies/README.md) للشرح الكامل بالإنجليزية.
- [الموضوع 2.3.a في هذا الفصل](#topic-2.3.a) للـ Tunnels وmGRE.

<a id="topic-2.3.c"></a>
### 2.3.c — حماية DMVPN بـ IPsec (IPsec)

#### الشرح

ضمن الهدف 2.3 «إعداد DMVPN بمحور واحد والتحقق منها»، تمثل IPsec طبقة الأمان: GRE وNHRP لا يشفران شيئاً، والحركة تعبر الإنترنت، فتُحمى كل GRE Packets بين أعضاء DMVPN بـ IPsec. والميزة في DMVPN أن الحماية تُطبق بسطر واحد على الـ Interface النفقية عبر **ملف IPsec (IPsec profile)**، بدلاً من خرائط التشفير (Crypto maps) وقوائم الحركة المهمة لكل Peer، فتُبنى الاتصالات الآمنة تلقائياً مع كل Tunnel جديد، بما فيها Tunnels الفروع المباشرة.

**مكونات IPsec:**

- **IKE (Internet Key Exchange):** يتفاوض الطرفان به على الخوارزميات ويتحققان من هوية بعضهما ويولدان المفاتيح. يعمل على **UDP 500**، وعلى **UDP 4500** عند وجود NAT (**NAT-Traversal**، يُكتشف تلقائياً).
  - **IKEv1:** على **مرحلتين**. **المرحلة 1** تبني قناة إدارة آمنة (ISAKMP SA) بـ **Main mode** (ست رسائل) أو Aggressive mode (ثلاث رسائل وأقل أماناً)، وتتفق على التشفير (AES)، والتحقق من السلامة (SHA)، وطريقة المصادقة (**مفتاح مشترك Pre-shared key** أو شهادات RSA)، و**مجموعة Diffie-Hellman**، والعمر. **المرحلة 2 (Quick mode)** تبني **IPsec SA** لحماية البيانات.
  - **IKEv2 (RFC 7296):** أبسط وأكثر موثوقية؛ تبادل أولي من **أربع رسائل** يبني IKE SA وأول Child SA معاً، ويدعم المصادقة غير المتناظرة وEAP وكشف الأطراف الميتة مدمجاً. في IOS يُبنى من `crypto ikev2 proposal` و`policy` و`keyring` و`profile`.
- **ESP (Encapsulating Security Payload):** **رقم البروتوكول 50**، يوفر **التشفير** والسلامة والمصادقة ومنع الإعادة. هو المستخدم عملياً.
- **AH (Authentication Header):** **رقم البروتوكول 51**، سلامة ومصادقة **دون تشفير**، ولا يعمل مع NAT لأنه يحمي الـ Header الخارجية. نادر الاستخدام.
- **SA (Security Association):** اتفاق أحادي الاتجاه، فكل اتصال IPsec له SA واردة وأخرى صادرة، يُميّز كل منها بـ **SPI**.

**نمطا الـ Encapsulation:**

| النمط | ما يُحمى | الـ Header الخارجية | الاستخدام في DMVPN |
|---|---|---|---|
| Tunnel mode | الـ Packet الأصلية كاملة مع ترويستها | IP Header جديدة | يعمل، لكنه يضيف 20 بايتاً زائدة |
| Transport mode | Payload الـ Packet فقط (هنا: GRE وما بداخله) | الـ Header الأصلية (عناوين NBMA) | **الموصى به**، لأن GRE أضاف Header خارجية أصلاً |

في DMVPN تكون الـ Packet الأصلية هي GRE Packet بين عنواني NBMA، فلا حاجة لـ Header جديدة؛ لذلك **Transport mode** يوفر 20 بايتاً لكل Packet. ويعمل Transport mode مع NAT بفضل NAT-T، مع قيود في بعض التصاميم (حسب الإصدار والتصميم).

**بنية الإعداد (IKEv1):**

1. `crypto isakmp policy <n>`: Policy المرحلة 1 (`encryption aes 256`، `hash sha256`، `authentication pre-share`، `group 14`). يجب وجود Policy متطابقة لدى الطرفين، ويُجرب الطرف المستجيب سياساته بالترتيب.
2. `crypto isakmp key <key> address 0.0.0.0 0.0.0.0`: **مفتاح عام (Wildcard)** لأن المحور لا يعرف عناوين الفروع، والفروع لا تعرف عناوين بعضها. في الإنتاج يُفضل الشهادات (PKI) لأن تسرب المفتاح العام يكشف الشبكة كلها.
3. `crypto ipsec transform-set <name> esp-aes 256 esp-sha256-hmac` ثم `mode transport`.
4. `crypto ipsec profile <name>` و`set transform-set <name>` (ولـ IKEv2: `set ikev2-profile`).
5. على الـ Interface النفقية: `tunnel protection ipsec profile <name>`. وإذا كان على الـ Router **أكثر من Tunnel بالمصدر نفسه** (مثلاً محوران) يُضاف `shared`.

**ترتيب العمل:** حين يحتاج NHRP أو الـ Routing Protocol إرسال أول GRE Packet إلى Peer جديد، يُطلق ذلك تفاوض IKE؛ ولا تمر الحركة حتى تكتمل SA. لذلك يظهر الـ Peer في `show dmvpn` بحالة `IKE` ثم `IPSEC` ثم `UP`، ويُعد هذا التتابع أداة تشخيص ممتازة.

**الحمل الإضافي و MTU:** ESP يضيف Header (8 بايت) ومتجه تهيئة (IV، 16 بايت لـ AES-CBC) وحشواً (Padding) ومقطورة وبصمة سلامة (ICV)، فيضيف ESP في Transport mode نحو 35 إلى 57 بايتاً بحسب الخوارزميات والحشو، أي نحو 60 إلى 85 بايتاً مع Header GRE (24 أو 28 بايتاً)، وتزيد 20 بايتاً أخرى في Tunnel mode. لهذا تُعتمد قيم `ip mtu 1400` و`ip tcp adjust-mss 1360` على الـ Tunnel.

```mermaid
sequenceDiagram
    participant S as "SPOKE1 198.51.100.2"
    participant H as "HUB 203.0.113.2"
    S->>H: "IKE Phase 1 (UDP 500): Main mode، AES-256/SHA-256/PSK/DH14"
    H-->>S: "ISAKMP SA = QM_IDLE"
    S->>H: "IKE Phase 2 Quick mode: ESP AES-256 SHA-256، transport"
    H-->>S: "IPsec SAs (SPI وارد + SPI صادر)"
    S->>H: "ESP (proto 50): [NHRP Registration داخل GRE]"
    Note over S,H: "show dmvpn: IKE ثم IPSEC ثم UP"
```

#### مثال عملي

الإعداد نفسه على المحور وكل الفروع (من الـ Lab 07-01):

```text
crypto isakmp policy 10
 encryption aes 256
 hash sha256
 authentication pre-share
 group 14
crypto isakmp key CHANGE_ME_LAB_ONLY address 0.0.0.0 0.0.0.0
crypto isakmp keepalive 10 3 periodic
!
crypto ipsec transform-set TS-DMVPN esp-aes 256 esp-sha256-hmac
 mode transport
!
crypto ipsec profile DMVPN-PROF
 set transform-set TS-DMVPN
!
interface Tunnel0
 tunnel protection ipsec profile DMVPN-PROF
```

التحقق على الفرع (مخرجات تمثيلية):

```text
SPOKE1# show crypto isakmp sa
IPv4 Crypto ISAKMP SA
dst             src             state          conn-id status
203.0.113.2     198.51.100.2    QM_IDLE           1001 ACTIVE

SPOKE1# show crypto ipsec sa | include local ident|remote ident|pkts encaps|pkts decaps|in use settings
    local  ident (addr/mask/prot/port): (198.51.100.2/255.255.255.255/47/0)
    remote ident (addr/mask/prot/port): (203.0.113.2/255.255.255.255/47/0)
    #pkts encaps: 1530, #pkts encrypt: 1530, #pkts digest: 1530
    #pkts decaps: 1512, #pkts decrypt: 1512, #pkts verify: 1512
        in use settings ={Transport, }

SPOKE1# show dmvpn | begin Ent
 # Ent  Peer NBMA Addr Peer Tunnel Add State  UpDn Tm Attrb
 ----- --------------- --------------- ----- -------- -----
     1 203.0.113.2          172.16.0.1    UP 00:22:41     S
```

قراءة المخرجات: `QM_IDLE` تعني أن المرحلة 1 مكتملة وجاهزة. الهوية المحمية هي البروتوكول **47** (GRE) بين عنواني NBMA، أي أن ملف IPsec بنى قائمة الحركة تلقائياً. وعدادات `encaps` و`decaps` المتزايدة في الاتجاهين تعني أن التشفير يعمل في الاتجاهين؛ زيادة `encaps` وثبات `decaps` يعني أن الطرف الآخر لا يرد أو أن شيئاً يسقط ESP في الطريق.

#### الأخطاء الشائعة

- **IKE Policy لا تتطابق** (خوارزمية أو مجموعة DH أو طريقة مصادقة)، فلا تتكون المرحلة 1 ويبقى الـ Peer في `MM_NO_STATE`.
- **مفتاح مشترك مختلف** أو مقيد بعنوان معين بدلاً من `0.0.0.0 0.0.0.0` فتفشل الـ Tunnels المباشرة بين الفروع.
- **Transform set غير متطابق** (مثلاً tunnel مقابل transport مع خوارزميات مختلفة)، فتكتمل المرحلة 1 وتفشل المرحلة 2.
- **ACL على حافة الإنترنت تمنع UDP 500 أو UDP 4500 أو ESP (50)**.
- **نسيان `shared`** عند وجود أكثر من Tunnel بالمصدر نفسه، فتتضارب SA.
- **حماية على طرف واحد فقط**، فيرسل أحدهما ESP والآخر ينتظر GRE صريحاً.
- **تجاهل MTU** فتتجزأ الـ Packets بعد التشفير ويتدهور الأداء.

#### استكشاف الأعطال

1. `show dmvpn`: حالة `IKE` تعني أن المرحلة 1 لم تكتمل، و`IPSEC` تعني أن المرحلة 2 لم تكتمل، و`NHRP` تعني أن IPsec اكتمل والمشكلة في NHRP.
2. `show crypto isakmp sa`: `QM_IDLE` سليم؛ `MM_NO_STATE` يشير غالباً إلى عدم تطابق الـ Policy أو انعدام الوصول؛ `MM_KEY_EXCH` يشير غالباً إلى مفتاح مشترك خاطئ.
3. `show crypto ipsec sa`: وجود SA وعدادات encaps/decaps وأي أخطاء (`#send errors`، `#recv errors`).
4. `show crypto session detail` و`show crypto socket`: صورة مجمّعة للـ Sessions ولربط الملف بالـ Interface.
5. `show crypto isakmp policy` و`show crypto ipsec transform-set` على الطرفين للمقارنة.
6. `debug crypto isakmp` و`debug crypto ipsec` في الـ Lab لرؤية سبب الرفض.
7. `clear crypto session` لإعادة التفاوض بعد التصحيح.

#### نقاط مهمة للامتحان

- IKE على UDP 500 (و4500 مع NAT-T)، وESP رقم البروتوكول 50، وAH رقم 51.
- IKEv1: المرحلة 1 (Main mode 6 رسائل أو Aggressive 3) ثم المرحلة 2 Quick mode؛ IKEv2: تبادل أولي من 4 رسائل.
- DMVPN يستخدم `crypto ipsec profile` و`tunnel protection ipsec profile` بدل Crypto maps.
- Transport mode موصى به في DMVPN لأنه يوفر 20 بايتاً، والـ Packet المحمية هي GRE (البروتوكول 47).
- مفتاح مشترك عام `address 0.0.0.0 0.0.0.0` لأن العناوين غير معروفة مسبقاً.
- `show crypto isakmp sa` يجب أن يعرض `QM_IDLE`، و`show crypto ipsec sa` يعرض عدادات encaps/decaps في الاتجاهين.
- `shared` مطلوب عند تعدد الـ Tunnels بالمصدر نفسه.

#### أسئلة مراجعة

1. `show dmvpn` على الفرع يعرض الحالة `IKE` تجاه المحور، و`show crypto isakmp sa` يعرض `MM_NO_STATE`. ما احتمالان رئيسيان؟
   <details><summary>الإجابة</summary>عدم تطابق Policy المرحلة 1 (التشفير أو التجزئة أو مجموعة DH أو طريقة المصادقة)، أو أن Packets UDP 500 لا تصل (ACL أو مشكلة في Underlay).</details>
2. لماذا يُفضل Transport mode على Tunnel mode في DMVPN؟
   <details><summary>الإجابة</summary>لأن GRE أضاف IP Header خارجية بعناوين NBMA، فلا حاجة لـ Header ثالثة. Transport mode يحمي GRE Payload ويوفر 20 بايتاً لكل Packet.</details>
3. عدادات `#pkts encaps` تتزايد على SPOKE1 لكن `#pkts decaps` ثابتة عند الصفر. ما التفسير؟
   <details><summary>الإجابة</summary>SPOKE1 يشفر ويرسل، لكن لا يصله شيء مشفر من الطرف الآخر: الطرف الآخر لا يملك SA مطابقة، أو لا يرسل، أو جهاز في الطريق يسقط ESP في الاتجاه العائد.</details>
4. لماذا يُضبط المفتاح المشترك على `address 0.0.0.0 0.0.0.0` في DMVPN، وما مخاطرته؟
   <details><summary>الإجابة</summary>لأن المحور لا يعرف عناوين الفروع مسبقاً والفروع تبني أنفاقاً مباشرة بينها. المخاطرة أن تسرب المفتاح من فرع واحد يسمح لأي جهاز بالانضمام؛ لذلك تُفضل الشهادات في الإنتاج.</details>
5. فرعان خلف NAT. على أي Port تجري المفاوضات والبيانات بعد اكتشاف NAT؟
   <details><summary>الإجابة</summary>تنتقل IKE إلى UDP 4500، ويُغلف ESP داخل UDP 4500 (NAT-T) حتى يمر عبر أجهزة NAT.</details>
6. اكتملت المرحلة 1 (`QM_IDLE`) لكن لا توجد IPsec SA. ما الذي تقارنه؟
   <details><summary>الإجابة</summary>Transform set (الخوارزميات والنمط) على الطرفين، والملف المربوط بالـ Interface، ووجود `tunnel protection` على الطرفين.</details>

#### اللابات وبنك الأسئلة

- [Lab ENARSI 07-01: DMVPN بمحور واحد في المرحلة 3 مع NHRP وحماية IPsec وEIGRP فوق الـ Tunnel](../../../ccnp-enterprise/enarsi/07-vpn-technologies/labs/enarsi-lab-07-01-dmvpn-phase3/README.md) — المستوى المتقدم (advanced).
- [وحدة ENARSI 07: تقنيات VPN](../../../ccnp-enterprise/enarsi/07-vpn-technologies/README.md) و[وحدة ENCOR 08: VRF وGRE وIPsec](../../../ccnp-enterprise/encor/08-vrf-gre-and-ipsec/README.md).
- [شبكات IPsec الافتراضية الخاصة في كتاب CCNA](../ccna-200-301-v1.1/05-security-fundamentals.md#topic-5.5) لمراجعة الأساسيات.

<a id="topic-2.3.d"></a>
### 2.3.d — الجيران الديناميكيون في DMVPN (Dynamic neighbor)

#### الشرح

ضمن الهدف 2.3 «إعداد DMVPN بمحور واحد والتحقق منها»، تعني «الـ Neighbors الديناميكيون» الوعد الأساسي لـ DMVPN: **إضافة فرع جديد دون لمس إعداد المحور**. المحور لا يحتوي أي سطر خاص بفرع معين؛ لا عنوان وجهة، ولا مفتاح لـ Peer محدد، ولا تعريف Neighbor في الـ Routing Protocol. كل شيء يُتعلم عند تسجيل الفرع. ويتحقق ذلك على ثلاث طبقات:

**1) طبقة NHRP والـ Tunnel:** الفرع يسجل لدى NHS، فينشئ المحور إدخال NHRP **ديناميكياً** (السمة `D` في `show dmvpn`)، ويضيف عنوان NBMA للفرع إلى قائمة نسخ Multicast بفضل `ip nhrp map multicast dynamic`. وعندما تنتهي مدة الصلاحية دون تجديد يُحذف الإدخال تلقائياً.

**2) طبقة IPsec:** مفتاح عام (`address 0.0.0.0 0.0.0.0`) أو شهادات، وملف IPsec على الـ Interface، فتُبنى SA لكل Peer جديد دون إعداد له.

**3) طبقة الـ Routing Protocol:** هنا تكمن معظم الأعطال، لأن كل بروتوكول يتعامل مع شبكة NBMA بطريقة مختلفة:

**EIGRP فوق DMVPN:** يكتشف الـ Neighbors بالـ Multicast، فيتكون الـ Adjacency مع كل فرع تلقائياً ما دامت Hello تُنسخ إليه. لكن على المحور يجب الانتباه إلى:

- **الأفق المنقسم (Split horizon):** المحور يتعلم مسارات الفروع من Tunnel0 ولن يعيد إعلانها من الـ Interface نفسها إلى الفروع الأخرى. إذا أردت أن ترى الفروع شبكات بعضها (المرحلة 2 مثلاً) فاستخدم `no ip split-horizon eigrp <asn>` على Tunnel المحور (أو `no split-horizon` تحت `af-interface` في الوضع المسمى). في المرحلة 3 الأبسط أن يعلن المحور **ملخصاً** أو مساراً افتراضياً فلا يحتاج تعطيل الأفق المنقسم.
- **العنوان التالي:** المحور يضع نفسه عنواناً تالياً افتراضياً. في **المرحلة 2** يجب `no ip next-hop-self eigrp <asn>` حتى يبقى العنوان التالي هو الفرع الأصلي وتُبنى الـ Tunnels المباشرة. أما المرحلة 3 فلا تحتاجه.
- **الفروع Stub:** `eigrp stub connected summary` على الفروع يمنع الاستعلامات (Queries) عنها ويحمي من مشكلة Stuck-in-Active.

**OSPF فوق DMVPN:** OSPF يتطلب انتباهاً لنوع الشبكة. **نوع الشبكة الافتراضي لـ Tunnel Interface هو Point-to-point**، وهو يقبل Neighbor واحداً فقط، فإذا سجل فرعان سيتأرجح الـ Adjacency على المحور. الخيارات:

| نوع الشبكة | المرحلة المناسبة | ملاحظات |
|---|---|---|
| Point-to-multipoint | 1 و3 | بلا DR، والعنوان التالي هو المحور دائماً؛ المرحلة 3 تصحح الطريق |
| Broadcast | 2 | المحور DR إلزامياً و`ip ospf priority 0` على الفروع، والعنوان التالي يبقى الفرع الأصلي |
| Non-broadcast | 2 | مثل Broadcast مع `neighbor` يدوي على المحور، فيفقد ميزة الديناميكية |

ويجب أن تتطابق الـ Timers (Point-to-multipoint بـ 30/120 مقابل Broadcast بـ 10/40). وقيد مهم: OSPF **لا يلخص داخل الـ Area**؛ الـ Summarization ممكن فقط على ABR، فإن كان المحور ABR بين Area الـ Tunnel والـ Area 0 يمكن تلخيص مسارات المقر.

**BGP فوق DMVPN والـ Neighbors الديناميكيون:** BGP لا يكتشف جيرانه، فكان يلزم تعريف كل فرع على المحور. الحل **الـ Neighbors الديناميكيون في BGP**: `bgp listen range <prefix> peer-group <name>` يجعل المحور **يقبل** TCP Session من أي عنوان ضمن المدى ويبنيها بإعدادات مجموعة الـ Neighbors، مع `bgp listen limit <n>` لحد أقصى. المحور **سلبي**؛ الفرع هو من يبدأ الاتصال بتعريف المحور Neighbor عادياً. وتصميمان شائعان:

- **iBGP:** كل المواقع في AS واحد، والمحور **عاكس مسارات** لمجموعة الفروع (`route-reflector-client`)، لأن قاعدة أفق iBGP تمنع المحور من إعادة الإعلان بين الفروع (الموضوع 1.11.d).
- **eBGP:** رقم AS لكل فرع، ويستخدم المحور `neighbor <peer-group> remote-as <asn>` مع `alternate-as <asn-list>` (حسب الإصدار) لقبول عدة أرقام.

```mermaid
flowchart TD
    N["فرع جديد يُشغَّل"] --> A["IKE/IPsec مع المحور (مفتاح عام)"]
    A --> B["NHRP Registration → إدخال Dynamic على المحور"]
    B --> C["ip nhrp map multicast dynamic → Hello تصل للفرع"]
    C --> D{"بروتوكول التوجيه"}
    D -- "EIGRP" --> E["جوار تلقائي بالـ Multicast"]
    D -- "OSPF" --> F["جوار تلقائي إذا كان النوع P2MP أو Broadcast (لا P2P)"]
    D -- "BGP" --> G["الفرع يبدأ TCP 179 → المحور يقبل عبر bgp listen range"]
```

#### مثال عملي

**EIGRP (من الـ Lab 07-01، الوضع الكلاسيكي):** المحور يعلن ملخصاً للفروع، والفروع Stub.

```text
HUB(config)# router eigrp 100
HUB(config-router)#  network 172.16.0.0 0.0.0.255
HUB(config-router)#  network 10.0.10.0 0.0.0.255
HUB(config)# interface Tunnel0
HUB(config-if)#  ip summary-address eigrp 100 10.0.0.0 255.0.0.0
SPOKE1(config)# router eigrp 100
SPOKE1(config-router)#  network 172.16.0.0 0.0.0.255
SPOKE1(config-router)#  network 10.1.10.0 0.0.0.255
SPOKE1(config-router)#  eigrp stub connected summary
```

```text
HUB# show ip eigrp neighbors
EIGRP-IPv4 Neighbors for AS(100)
H   Address                 Interface              Hold Uptime   SRTT   RTO  Q  Seq
                                                   (sec)         (ms)       Cnt Num
1   172.16.0.12             Tu0                      13 00:41:07   15  1398  0  9
0   172.16.0.11             Tu0                      12 00:41:13   12  1398  0  11
```

(مخرجات تمثيلية.) لم يُكتب على المحور أي سطر خاص بـ `172.16.0.11` أو `172.16.0.12`.

**بديل BGP بالـ Neighbors الديناميكيين:**

```text
HUB(config)# router bgp 65000
HUB(config-router)#  neighbor SPOKES peer-group
HUB(config-router)#  neighbor SPOKES remote-as 65000
HUB(config-router)#  bgp listen range 172.16.0.0/24 peer-group SPOKES
HUB(config-router)#  bgp listen limit 50
HUB(config-router)#  address-family ipv4 unicast
HUB(config-router-af)#   neighbor SPOKES activate
HUB(config-router-af)#   neighbor SPOKES route-reflector-client
SPOKE1(config)# router bgp 65000
SPOKE1(config-router)#  neighbor 172.16.0.1 remote-as 65000

HUB# show ip bgp summary | begin Neighbor
Neighbor        V           AS MsgRcvd MsgSent   TblVer  InQ OutQ Up/Down  State/PfxRcd
*172.16.0.11    4        65000      12      14        6    0    0 00:08:02        1
*172.16.0.12    4        65000      11      14        6    0    0 00:07:55        1
* Dynamically created based on a listen range command
```

(مخرجات تمثيلية.) النجمة تميز الـ Neighbors المنشأين ديناميكياً.

#### الأخطاء الشائعة

- **ترك OSPF على نوع Point-to-point الافتراضي للـ Tunnel** مع أكثر من فرع، فيتأرجح الـ Adjacency على المحور.
- **فرع يصبح DR** في OSPF Broadcast لأن أولويته لم تُضبط 0.
- **نسيان `no ip next-hop-self eigrp`** في المرحلة 2 فتمر كل الحركة عبر المحور.
- **تعطيل الأفق المنقسم وإعلان ملخص معاً دون حاجة**، أو العكس: عدم تعطيله مع عدم وجود ملخص فلا ترى الفروع بعضها.
- **انتظار أن يبدأ المحور BGP Session** مع `bgp listen range`؛ المحور سلبي والفرع يجب أن يعرّفه.
- **مدى `listen range` لا يغطي عنوان Tunnel الفرع** أو تجاوز `listen limit`.
- **غياب `ip nhrp map multicast dynamic`** فلا يتكون EIGRP Adjacency أو OSPF رغم أن NHRP سليم.

#### استكشاف الأعطال

1. ابدأ من الطبقات السفلى: `show dmvpn` يجب أن يعرض الفرع `UP` بسمة `D` على المحور.
2. `show ip nhrp multicast` (حسب الإصدار) أو `show running-config interface Tunnel0`: هل نسخ Multicast ديناميكي؟
3. EIGRP: `show ip eigrp neighbors` و`show ip eigrp interfaces detail Tunnel0` (الأفق المنقسم والملخصات)، و`show ip eigrp topology`.
4. OSPF: `show ip ospf interface Tunnel0` (نوع الشبكة والـ Timers والأولوية والـ DR)، و`show ip ospf neighbor`.
5. BGP: `show ip bgp summary` على المحور (الـ Neighbors بنجمة) و`show ip bgp peer-group SPOKES`، وعلى الفرع حالة الـ Session نحو المحور.
6. `show ip route` على الفرع: هل العنوان التالي لشبكات الفروع الأخرى هو المحور أم الفرع البعيد؟ (يحدد سلوك المرحلة، انظر 2.3.e.)

#### نقاط مهمة للامتحان

- الديناميكية في DMVPN: تسجيل NHRP ديناميكي، و`ip nhrp map multicast dynamic`، ومفتاح IPsec عام، فلا إعداد خاص بكل فرع على المحور.
- EIGRP: `no ip split-horizon eigrp` على المحور عند عدم الـ Summarization، و`no ip next-hop-self eigrp` للمرحلة 2، و`eigrp stub` على الفروع.
- OSPF: نوع الـ Tunnel الافتراضي Point-to-point لا يصلح لعدة فروع؛ Broadcast مع المحور DR (المرحلة 2) أو Point-to-multipoint (المرحلتان 1 و3).
- BGP: `bgp listen range <prefix> peer-group <name>` لقبول الفروع تلقائياً، والمحور سلبي.
- مع iBGP يجب أن يكون المحور عاكس مسارات للفروع.

#### أسئلة مراجعة

1. شغلت OSPF على DMVPN دون تغيير نوع الشبكة، فصار Adjacency المحور يتأرجح بين SPOKE1 وSPOKE2. لماذا؟
   <details><summary>الإجابة</summary>نوع الشبكة الافتراضي لـ Tunnel Interface في OSPF هو Point-to-point ويقبل Neighbor واحداً. غيّره إلى Point-to-multipoint أو Broadcast (مع المحور DR والفروع بأولوية 0).</details>
2. في المرحلة 2 مع EIGRP، الفروع ترى شبكات بعضها لكن traceroute يمر دائماً عبر المحور. ما الأمر الناقص؟
   <details><summary>الإجابة</summary>`no ip next-hop-self eigrp 100` على Tunnel المحور، حتى يبقى العنوان التالي هو الفرع البعيد فيُطلب حله عبر NHRP ويُبنى Tunnel مباشر.</details>
3. ضبطت `bgp listen range 172.16.0.0/24 peer-group SPOKES` على المحور، ولا يظهر أي Neighbor. ما أول ما تتحقق منه على الفروع؟
   <details><summary>الإجابة</summary>أن كل فرع عرّف المحور Neighbor (`neighbor 172.16.0.1 remote-as ...`) بالـ AS الصحيح، لأن المحور لا يبدأ الاتصال بالـ Neighbors الديناميكيين بل ينتظرهم.</details>
4. لماذا يكفي في المرحلة 3 أن يعلن المحور ملخصاً دون تعطيل الأفق المنقسم في EIGRP؟
   <details><summary>الإجابة</summary>لأن الفروع لا تحتاج المسارات التفصيلية لبعضها؛ الحركة تتبع الملخص إلى المحور أولاً، ثم يرسل المحور NHRP Redirect فيبني الفرع Tunnel مباشراً ومساراً مختصراً.</details>
5. مع iBGP ديناميكي، الفرع 1 لا يتعلم شبكة الفرع 2 رغم أن الـ Sessions الاثنين قائمتان مع المحور. لماذا؟
   <details><summary>الإجابة</summary>قاعدة أفق iBGP المنقسم تمنع المحور من إعادة إعلان مسار تعلمه من Neighbor iBGP إلى Neighbor iBGP آخر. الحل `neighbor SPOKES route-reflector-client` على المحور.</details>

#### اللابات وبنك الأسئلة

- [Lab ENARSI 07-01: DMVPN بمحور واحد في المرحلة 3 مع NHRP وحماية IPsec وEIGRP فوق الـ Tunnel (وبديل OSPF Point-to-multipoint)](../../../ccnp-enterprise/enarsi/07-vpn-technologies/labs/enarsi-lab-07-01-dmvpn-phase3/README.md) — المستوى المتقدم (advanced).
- [وحدة ENARSI 07: تقنيات VPN](../../../ccnp-enterprise/enarsi/07-vpn-technologies/README.md) و[وحدة ENARSI 02: EIGRP المتقدم](../../../ccnp-enterprise/enarsi/02-advanced-eigrp/README.md).
- [الموضوع 2.3.b في هذا الفصل](#topic-2.3.b) لتسجيل NHRP.

<a id="topic-2.3.e"></a>
### 2.3.e — الأنفاق المباشرة بين الفروع (Spoke-to-spoke)

#### الشرح

ضمن الهدف 2.3 «إعداد DMVPN بمحور واحد والتحقق منها»، يصل هذا الموضوع إلى أهم ميزة في DMVPN: **Tunnels مباشرة بين الفروع تُبنى عند الطلب (On-demand)** وتُهدم عند انتهاء الحاجة. بدونها تمر حركة الفرع 1 إلى الفرع 2 عبر المحور مرتين (Hair-pinning): تُفك وتُشفر من جديد على المحور، فيتضاعف التأخير ويُستهلك عرض نطاق المحور ومعالجه، وهذا سيئ للصوت والفيديو بين الفروع.

**الشروط العامة:** Interfaces الفروع **mGRE** (لا GRE نقطة إلى نقطة)، ومفتاح IPsec يسمح بأي Peer، ووصول Underlay مباشر بين الفروع (عبر الإنترنت، ومع NAT يجب أن يدعمه التصميم). وتختلف آلية الاكتشاف بين المرحلتين:

**المرحلة 2 (Phase 2): الحل بالعنوان التالي.**

1. الـ Routing Protocol يعلن مسارات الفروع **بعنوان تالٍ هو الفرع الأصلي** (EIGRP مع `no ip next-hop-self`، أو OSPF Broadcast مع المحور DR)، ولا يُسمح بالـ Summarization على المحور لأن الملخص يجعل العنوان التالي هو المحور.
2. SPOKE1 يريد الوصول إلى `10.2.10.0/24` وعنوانه التالي `172.16.0.12`، فيبحث في NHRP؛ لا يوجد إدخال، فيرسل **Resolution Request** إلى NHS (وترسل الـ Packets الأولى عبر المحور خلال ذلك).
3. المحور يمرر الطلب إلى SPOKE2، فيرد SPOKE2 **مباشرة** إلى SPOKE1 (بعد بناء IPsec بينهما) بعنوان NBMA الخاص به.
4. يُنشأ إدخال NHRP وتنتقل الحركة إلى الـ Tunnel المباشر. ويقوم SPOKE2 بالعملية نفسها في الاتجاه المعاكس.

عيوبها: لا تلخيص على المحور، فكل فرع يحمل مسارات كل الفروع، ويصعب التوسع إلى مئات الفروع، كما أن تصاميم المحاور المتعددة الهرمية تصبح معقدة.

**المرحلة 3 (Phase 3): الحل بإعادة التوجيه (Redirect) والاختصار (Shortcut).**

1. المحور يعلن **ملخصاً أو مساراً افتراضياً** للفروع، فيرى SPOKE1 أن `10.2.10.0/24` (ضمن `10.0.0.0/8`) يُصل إليه عبر المحور `172.16.0.1`.
2. الـ Packet الأولى تصل إلى المحور، فيرى المحور أنها **دخلت وخرجت من Interface الـ Tunnel نفسها**، فيمررها إلى SPOKE2 ويرسل إلى SPOKE1 رسالة **NHRP Redirect (Traffic Indication)** بفضل `ip nhrp redirect`.
3. SPOKE1 (بفضل `ip nhrp shortcut`) يرسل **Resolution Request** عن عنوان الوجهة الفعلي (`10.2.10.5`) عبر المحور، فيصل إلى SPOKE2.
4. SPOKE2 يرد مباشرة إلى SPOKE1 بالـ Prefix الكاملة التي يملكها (`10.2.10.0/24`) وعنوان NBMA الخاص به.
5. SPOKE1 يثبت **مسار NHRP مختصراً (Shortcut route)** يظهر في الـ Routing Table بالرمز **`H`** (NHRP)، أو يُعدّل العنوان التالي لمسار موجود بالـ Prefix نفسها (**Next-hop override**، يُشار إليه بـ `%` في الجدول والسمة `T2` في `show dmvpn`). وتُستخدم قاعدة أطول تطابق، فيتقدم مسار `/24` المختصر على الملخص `/8`.
6. عند انتهاء مدة الصلاحية دون حركة يُحذف الإدخال والمسار، وتُهدم SA الخاصة بالـ Tunnel المباشر.

مزايا المرحلة 3: تلخيص على المحور (جداول أصغر بكثير في الفروع)، وعدم الاعتماد على حيل العنوان التالي، وعملها مع أي Routing Protocol، بما فيه OSPF Point-to-multipoint (حيث العنوان التالي هو المحور دائماً).

| المقارنة | المرحلة 2 | المرحلة 3 |
|---|---|---|
| إعداد المحور | `no ip next-hop-self` أو المحور DR | `ip nhrp redirect` |
| إعداد الفروع | mGRE فقط | mGRE + `ip nhrp shortcut` |
| الـ Summarization على المحور | ممنوع | مسموح ومستحسن |
| ما يطلق الحل | العنوان التالي في الـ Routing Table | رسالة Redirect من المحور |
| أثر في جدول الفرع | لا جديد (المسار موجود مسبقاً) | مسار `H` جديد أو `%` تعديل العنوان التالي |

```mermaid
sequenceDiagram
    participant S1 as "SPOKE1 172.16.0.11"
    participant H as "HUB 172.16.0.1"
    participant S2 as "SPOKE2 172.16.0.12"
    S1->>H: "حزمة إلى 10.2.10.5 (عبر الملخص)"
    H->>S2: "تمرير الحزمة (Hair-pin)"
    H-->>S1: "NHRP Redirect (Traffic Indication)"
    S1->>H: "Resolution Request: 10.2.10.5"
    H->>S2: "تمرير الطلب"
    S2-->>S1: "IKE/IPsec مباشرة ثم Resolution Reply: 10.2.10.0/24 = 192.0.2.2"
    Note over S1: "تثبيت H 10.2.10.0/24 via 172.16.0.12"
    S1->>S2: "الحركة التالية مباشرة"
```

#### مثال عملي

إضافات المرحلة 3 على الـ Lab 07-01 (فوق ما سبق في 2.3.a إلى 2.3.d):

```text
HUB(config)# interface Tunnel0
HUB(config-if)#  ip nhrp redirect
SPOKE1(config)# interface Tunnel0
SPOKE1(config-if)#  ip nhrp shortcut
SPOKE2(config)# interface Tunnel0
SPOKE2(config-if)#  ip nhrp shortcut
```

الاختبار من SPOKE1 (مخرجات تمثيلية):

```text
SPOKE1# traceroute 10.2.10.1 source GigabitEthernet0/1
  1 172.16.0.1 4 msec
  2 172.16.0.12 6 msec
SPOKE1# traceroute 10.2.10.1 source GigabitEthernet0/1
  1 172.16.0.12 3 msec

SPOKE1# show dmvpn | begin Ent
 # Ent  Peer NBMA Addr Peer Tunnel Add State  UpDn Tm Attrb
 ----- --------------- --------------- ----- -------- -----
     1 203.0.113.2          172.16.0.1    UP 01:02:11     S
     2 192.0.2.2           172.16.0.12    UP 00:00:41   DT1
                           172.16.0.12    UP 00:00:41   DT1

SPOKE1# show ip route | include ^H|^D
D     10.0.0.0/8 [90/27008000] via 172.16.0.1, 01:02:05, Tunnel0
H     10.2.10.0/24 [250/1] via 172.16.0.12, 00:00:41, Tunnel0

SPOKE1# show ip nhrp 10.2.10.0
10.2.10.0/24 via 172.16.0.12
   Tunnel0 created 00:00:41, expire 00:04:18
   Type: dynamic, Flags: router rib nho
   NBMA address: 192.0.2.2
```

قراءة النتيجة: أول traceroute مر بالمحور (الـ Hop 1 هي `172.16.0.1`)، فأطلق المحور Redirect. الثاني مباشر إلى SPOKE2. في `show dmvpn` ظهر SPOKE2 بإدخالين ديناميكيين (عنوان الـ Tunnel والـ Prefix) مع `T1` (مسار مثبت). وفي الـ Routing Table بقي ملخص EIGRP `10.0.0.0/8` عبر المحور، وظهر المسار الأدق `H` عبر SPOKE2. (قيم المسافة والقياس والأعلام في المخرجات تمثيلية وقد تختلف بحسب الإصدار.)

#### الأخطاء الشائعة

- **تلخيص على المحور في المرحلة 2**؛ العنوان التالي يصبح المحور فلا تُبنى Tunnels مباشرة.
- **`ip nhrp redirect` على الفروع و`shortcut` على المحور** (عكس الأدوار)، أو نسيان أحدهما.
- **مفتاح IPsec مقيد بعنوان المحور فقط** على الفروع، فتفشل SA بين الفروع ويبقى الـ Peer بحالة `IKE`.
- **Firewall أو NAT بين الفروع** يمنع UDP 500/4500 أو ESP، فيعمل كل فرع مع المحور ولا يعمل مع الفروع الأخرى.
- **Interface فرع GRE نقطة إلى نقطة** (المرحلة 1) فلا يمكن بناء أي Tunnel مباشر.
- **الحكم من أول traceroute**: الـ Packets الأولى تمر بالمحور دائماً، والـ Tunnel المباشر يظهر بعد الحل.
- **ACL على المحور تُسقط رسائل NHRP** أو فلترة تمنع إعادة الـ Forwarding على الـ Interface نفسها.

#### استكشاف الأعطال

1. أكد أن العلاقة فرع—محور سليمة أولاً: `show dmvpn` بحالة `UP`.
2. أطلق حركة من شبكة الفرع (لا من الـ Tunnel نفسه) ثم كرر `traceroute`.
3. `show dmvpn` على SPOKE1: هل ظهر SPOKE2؟ وما حالته؟ `IKE` يعني فشل IPsec بين الفرعين (مفتاح أو Firewall)، و`I` (Incomplete) في السمات يعني أن طلب الحل لم يُجب.
4. `show ip nhrp` و`show ip route nhrp` أو `show ip route | include ^H` (المرحلة 3)؛ وفي المرحلة 2: `show ip route` للتحقق من أن العنوان التالي هو الفرع البعيد لا المحور.
5. على المحور: `show running-config interface Tunnel0 | include redirect` و`show ip nhrp traffic` (عداد رسائل Redirect المرسلة).
6. على الفروع: `show running-config interface Tunnel0 | include shortcut`.
7. `debug nhrp packet` في الـ Lab لرؤية Redirect وResolution Request/Reply.
8. `show crypto isakmp sa` على SPOKE1: يجب أن تظهر SA ثانية نحو `192.0.2.2` بحالة `QM_IDLE`.

#### نقاط مهمة للامتحان

- المرحلة 1 لا Tunnels مباشرة؛ المرحلة 2 Tunnels مباشرة بشرط أن يبقى العنوان التالي هو الفرع وبلا تلخيص؛ المرحلة 3 Tunnels مباشرة مع الـ Summarization.
- المرحلة 3: `ip nhrp redirect` على المحور، و`ip nhrp shortcut` على الفروع.
- Redirect يُطلق عندما تدخل الـ Packet وتخرج من Interface الـ Tunnel نفسها على المحور.
- مسار NHRP المختصر يظهر بالرمز `H`، وتعديل العنوان التالي بالرمز `%` (السمة T2)، وT1 تعني مساراً مثبتاً.
- الـ Packets الأولى تمر بالمحور، والـ Tunnels المباشرة تُهدم بعد انتهاء صلاحية إدخال NHRP دون حركة.
- الـ Tunnels المباشرة تحتاج IPsec بين الفروع، لذلك يجب أن يسمح المفتاح والـ Firewall بذلك.

#### أسئلة مراجعة

1. في المرحلة 3، traceroute من SPOKE1 إلى شبكة SPOKE2 يمر دائماً عبر المحور حتى بعد تكراره. المحور مضبوط بـ `ip nhrp redirect`. ما الذي تفحصه على الفروع؟
   <details><summary>الإجابة</summary>وجود `ip nhrp shortcut` على Interface Tunnel0 لدى SPOKE1 (وSPOKE2)، ثم حالة SA بين الفرعين في `show dmvpn` و`show crypto isakmp sa`.</details>
2. تحولت من المرحلة 3 إلى المرحلة 2 بإزالة `redirect` و`shortcut`، مع إبقاء ملخص EIGRP على المحور. ماذا يحدث للحركة بين الفروع؟
   <details><summary>الإجابة</summary>تمر كلها عبر المحور، لأن الملخص يجعل العنوان التالي هو المحور، والمرحلة 2 تعتمد على أن يكون العنوان التالي هو الفرع البعيد. يجب إزالة الـ Summarization و`no ip next-hop-self eigrp`.</details>
3. يظهر SPOKE2 في `show dmvpn` على SPOKE1 بحالة `IKE` دائماً، بينما يعمل كل فرع مع المحور. ما الاحتمالات؟
   <details><summary>الإجابة</summary>IPsec بين الفرعين يفشل: مفتاح مشترك مقيد بعنوان المحور بدل `0.0.0.0`، أو Firewall/NAT يمنع UDP 500 أو 4500 أو ESP بين عنواني الفرعين.</details>
4. لماذا يظهر في جدول SPOKE1 المساران `D 10.0.0.0/8` و`H 10.2.10.0/24` معاً، وأيهما يُستخدم لحركة `10.2.10.5`؟
   <details><summary>الإجابة</summary>الملخص من EIGRP يبقى، ومسار NHRP المختصر أُضيف بعد الحل. يُستخدم `H 10.2.10.0/24` لأنه الأطول تطابقاً؛ وحركة الفروع الأخرى تبقى على الملخص حتى تُحل.</details>
5. ما الذي يجعل المحور يرسل NHRP Redirect تحديداً؟
   <details><summary>الإجابة</summary>عندما يستلم Packet على Interface الـ Tunnel ويحولها خارجاً من الـ Interface النفقية نفسها (في الشبكة نفسها لـ NHRP)، فيعرف أن هناك طريقاً أقصر بين الفرعين.</details>
6. اذكر ميزتين للمرحلة 3 على المرحلة 2 في شبكة من 300 فرع.
   <details><summary>الإجابة</summary>الـ Summarization على المحور يجعل جداول الفروع صغيرة (ملخص واحد بدل 300 Prefix)، وعدم الحاجة إلى حيل العنوان التالي مما يسمح باستخدام أي بروتوكول ونوع شبكة (مثل OSPF Point-to-multipoint) وتسهيل التوسع.</details>

#### اللابات وبنك الأسئلة

- [Lab ENARSI 07-01: DMVPN بمحور واحد في المرحلة 3 مع NHRP وحماية IPsec وEIGRP فوق الـ Tunnel](../../../ccnp-enterprise/enarsi/07-vpn-technologies/labs/enarsi-lab-07-01-dmvpn-phase3/README.md) — المستوى المتقدم (advanced).
- [Lab ENARSI 10-01: عشر تذاكر استكشاف أعطال متعددة البروتوكولات (منها DMVPN)](../../../ccnp-enterprise/enarsi/10-advanced-troubleshooting/labs/enarsi-lab-10-01-capstone-troubleshooting/README.md) — مستوى الخبراء (expert).
- [وحدة ENARSI 07: تقنيات VPN](../../../ccnp-enterprise/enarsi/07-vpn-technologies/README.md) للشرح الكامل بالإنجليزية.
- [الموضوع 2.3.d في هذا الفصل](#topic-2.3.d) للـ Routing Protocols فوق DMVPN.

