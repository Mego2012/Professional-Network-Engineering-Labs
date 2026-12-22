## الملحق A2 — مرجع الأوامر والاستدعاءات (Command Reference)

يجمع هذا الملحق أوامر Cisco IOS XE وأوامر Linux واستدعاءات REST وPython وAnsible المستخدمة في فصول الكتاب، مرتبة حسب الموضوع لا حسب الفصل، لأنك عند العمل على جهاز تبحث عن «أوامر NAT» أو «أوامر IP SLA» لا عن «الفصل الثالث». لكل أمر: صيغته، والوضع الذي يُكتب فيه، ووظيفته بالعربية، وLink إلى القسم الذي يشرحه. عدد البنود في هذا الإصدار: **728** بنداً في **22** مجموعة.

**قبل أن تبدأ:**

- **المنصة:** الصيغ مكتوبة لـ IOS XE الحديث (Switches Catalyst 9000 وRouters Catalyst 8000 وISR 4000 والـ Router الافتراضي Catalyst 8000V) ما لم يُذكر غير ذلك. عند الشك استخدم `?` على جهازك فهو المرجع الأخير.
- **العلامة †:** تعني أن الصيغة أو الخيارات أو المخرجات تختلف حسب المنصة أو إصدار البرنامج أو الـ License (مثل PTP وERSPAN destination وأوامر SD-WAN في Controller mode وأوامر IBNS 2.0). تحقق منها في وثائق إصدارك قبل استخدامها في الإنتاج.
- **القيم في الأمثلة:** أسماء الـ Interfaces والأرقام مأخوذة من أمثلة الفصول. العناوين كلها من النطاقات الخاصة (RFC 1918) أو نطاقات التوثيق (192.0.2.0/24 و198.51.100.0/24 و203.0.113.0/24 و2001:db8::/32)، وكل كلمة مرور أو مفتاح هو `CHANGE_ME_LAB_ONLY`، وهي قيمة للمعامل فقط لا تُستخدم أبداً في شبكة حقيقية.
- **الأمر وحده لا يكفي:** امتحان ENCOR يطلب في موضوعات «Configure and verify» أن تكتب الإعداد وتقرأ مخرجات التحقق، وفي موضوعات «Interpret» أن تفهم إعداداً جاهزاً. لذلك اقرأ القسم المرتبط بكل مجموعة، ونفّذ الـ Lab الخاص بها، ولا تكتفِ بحفظ الأسطر.

#### أوضاع الإعداد المختصرة في عمود «الوضع»

| الاختصار | الموجّه | كيف تدخله |
|---|---|---|
| EXEC | `R1#` | `enable` من User EXEC |
| global | `R1(config)#` | `configure terminal` |
| if / subif / if-range | `R1(config-if)#` / `R1(config-subif)#` / `R1(config-if-range)#` | `interface ...` أو `interface range ...` |
| router / af | `R1(config-router)#` / `R1(config-router-af)#` | `router ospf 1` أو `router bgp 65001` ثم `address-family ...` |
| line | `R1(config-line)#` | `line con 0` أو `line vty 0 15` |
| config-xxx | مثل `config-ip-sla` و`config-flow-record` و`config-pmap-c` و`config-mst` | الأمر السابق له في الجدول نفسه |
| Linux / Windows | `$` أو `C:\>` | محطة الإدارة أو الـ Host أو Server الافتراضية |
| HTTP / Python / Task | — | استدعاء REST أو سطر في Python Script أو مهمة في Playbook |

**قاعدة ذهبية:** أوامر `show` و`debug` و`ping` و`clear` تُكتب في EXEC. وإذا كنت داخل وضع الإعداد فأضف قبلها `do`، مثل `do show ip interface brief`. وتذكر أن `debug` على جهاز إنتاجي يُقيَّد دائماً بشرط ويُوجَّه إلى الذاكرة لا إلى الـ Console، ثم يُوقف بـ `undebug all`.


### A2.1 التوافر العالي وFHRP (SSO وNSF وHSRP وVRRP وتتبع الكائنات)

الأقسام المرتبطة: [1.1.b](01-architecture.md#topic-1.1.b)، [3.3.c](03-infrastructure.md#topic-3.3.c)

| الأمر أو الاستدعاء | الوضع | الوظيفة | القسم |
|---|---|---|---|
| `redundancy` | global | يدخل وضع إعداد تكرار المشرفين (config-red). | [1.1.b](01-architecture.md#topic-1.1.b) |
| `mode sso` | config-red | يضبط تكرار المشرفين على SSO ليبقى الاحتياطي في حالة STANDBY HOT. | [1.1.b](01-architecture.md#topic-1.1.b) |
| `nsf` | router | يفعّل Non-Stop Forwarding / Graceful Restart في OSPF (nsf cisco أو nsf ietf حسب النوع)؛ الصيغة تختلف بين البروتوكولات والإصدارات. † | [1.1.b](01-architecture.md#topic-1.1.b) |
| `show redundancy` | EXEC | يعرض وضع التكرار المُعدّ والتشغيلي وسبب آخر تحول. | [1.1.b](01-architecture.md#topic-1.1.b) |
| `show redundancy states` | EXEC | يعرض حالة المشرف المحلي والـ Peer (ACTIVE وSTANDBY HOT) ووضع Duplex. | [1.1.b](01-architecture.md#topic-1.1.b) |
| `show module` | EXEC | يعرض الوحدات والمشرفين وحالتها في الـ Switch المعياري. | [1.1.b](01-architecture.md#topic-1.1.b) |
| `show platform` | EXEC | يعرض مكونات المنصة وحالتها؛ المخرجات تختلف كثيراً بين المنصات. † | [1.1.b](01-architecture.md#topic-1.1.b) |
| `show ip ospf \| include NSF` | EXEC | يتحقق من تفعيل NSF أو قدرة NSF-aware في OSPF. | [1.1.b](01-architecture.md#topic-1.1.b) |
| `track 1 interface TenGigabitEthernet1/0/1 line-protocol` | global | ينشئ كائن تتبع يعكس حالة بروتوكول الخط على الـ Uplink. | [1.1.b](01-architecture.md#topic-1.1.b) |
| `track 1 ip sla 1 reachability` | global | ينشئ كائن تتبع يعكس نجاح عملية IP SLA أو فشلها. | [3.3.c](03-infrastructure.md#topic-3.3.c) |
| `standby version 2` | if | يفعّل HSRPv2 (مجموعات حتى 4095، العنوان 224.0.0.102، دعم IPv6). | [3.3.c](03-infrastructure.md#topic-3.3.c) |
| `standby 10 ip 10.0.10.254` | if | يحدد العنوان الافتراضي لمجموعة HSRP رقم 10. | [3.3.c](03-infrastructure.md#topic-3.3.c) |
| `standby 10 priority 110` | if | يرفع أولوية الـ Router في المجموعة (الافتراضي 100). | [3.3.c](03-infrastructure.md#topic-3.3.c) |
| `standby 10 preempt` | if | يسمح للـ Router الأعلى أولوية باستعادة دور Active (معطل افتراضياً في HSRP). | [3.3.c](03-infrastructure.md#topic-3.3.c) |
| `standby 10 preempt delay minimum 60` | if | يؤخر الاستعادة حتى تكتمل البروتوكولات بعد الإقلاع. | [3.3.c](03-infrastructure.md#topic-3.3.c) |
| `standby 10 authentication md5 key-string CHANGE_ME_LAB_ONLY` | if | يفعّل مصادقة MD5 لرسائل HSRP. | [3.3.c](03-infrastructure.md#topic-3.3.c) |
| `standby 10 track 1 decrement 20` | if | يخفض الأولوية بمقدار 20 عند سقوط كائن التتبع؛ يجب أن يتجاوز الفرق بين الأولويتين ليحدث التحول. | [3.3.c](03-infrastructure.md#topic-3.3.c) |
| `show standby brief` | EXEC | يعرض كل مجموعات HSRP: الأولوية والحالة والـ Router النشط والاحتياطي والعنوان الافتراضي. | [3.3.c](03-infrastructure.md#topic-3.3.c) |
| `show standby Vlan10 10` | EXEC | يعرض تفاصيل مجموعة واحدة: MAC الافتراضي والـ Timers وكائنات التتبع. | [3.3.c](03-infrastructure.md#topic-3.3.c) |
| `fhrp version vrrp v3` | global | يفعّل VRRPv3 بصيغة address-family على IOS XE. | [3.3.c](03-infrastructure.md#topic-3.3.c) |
| `vrrp 30 address-family ipv4` | if | ينشئ مجموعة VRRPv3 لعائلة IPv4 ويدخل config-if-vrrp. | [3.3.c](03-infrastructure.md#topic-3.3.c) |
| `address 10.0.30.254 primary` | config-if-vrrp | يحدد العنوان الافتراضي الأساسي للمجموعة. | [3.3.c](03-infrastructure.md#topic-3.3.c) |
| `priority 110` | config-if-vrrp | يضبط أولوية VRRP (الافتراضي 100، والمالك 255). | [3.3.c](03-infrastructure.md#topic-3.3.c) |
| `track 1 decrement 20` | config-if-vrrp | يخفض أولوية VRRP عند سقوط كائن التتبع. | [3.3.c](03-infrastructure.md#topic-3.3.c) |
| `vrrp 30 ip 10.0.30.254` | if | الصيغة القديمة لـ VRRPv2 قبل fhrp version vrrp v3. † | [3.3.c](03-infrastructure.md#topic-3.3.c) |
| `show vrrp brief` | EXEC | يعرض مجموعات VRRP وحالتها (MASTER أو BACKUP) والأولوية والمالك. | [3.3.c](03-infrastructure.md#topic-3.3.c) |
| `show vrrp Vlan30 30` | EXEC | يعرض تفاصيل مجموعة VRRP واحدة. | [3.3.c](03-infrastructure.md#topic-3.3.c) |
| `show track` | EXEC | يعرض كل كائنات التتبع وحالتها وعدد التغيرات ومن يستخدمها. | [1.1.b](01-architecture.md#topic-1.1.b) |
| `show mac address-table address 0000.0c9f.f00a` | EXEC | يتحقق من الـ Port الذي تعلّم عليه الـ Switch MAC الـ Default Gateway. | [3.3.c](03-infrastructure.md#topic-3.3.c) |
| `debug standby events` | EXEC | يعرض تغيرات حالة HSRP لحظياً؛ استخدمه في المعمل أو بشرط. | [3.3.c](03-infrastructure.md#topic-3.3.c) |
| `debug vrrp` | EXEC | يعرض أحداث VRRP لحظياً (الخيارات الفرعية تختلف حسب الإصدار). † | [3.3.c](03-infrastructure.md#topic-3.3.c) |
| `arp -a` | Windows/Linux | على الـ Host: يعرض عنوان MAC الذي تعلمه للـ Default Gateway (يجب أن يكون الافتراضي لا الحقيقي). | [3.3.c](03-infrastructure.md#topic-3.3.c) |

### A2.2 Catalyst SD-WAN (WAN Edge بنمط Controller mode)

الأقسام المرتبطة: [1.2.a](01-architecture.md#topic-1.2.a)، [1.2.b](01-architecture.md#topic-1.2.b)

| الأمر أو الاستدعاء | الوضع | الوظيفة | القسم |
|---|---|---|---|
| `controller-mode enable` | EXEC | يحوّل Router IOS XE إلى وضع Controller ليُدار من SD-WAN Manager؛ يمسح الإعداد ويعيد التشغيل. † | [1.2.a](01-architecture.md#topic-1.2.a) |
| `show sdwan control connections` | EXEC | يعرض اتصالات التحكم (DTLS أو TLS) إلى Validator وManager وController لكل لون. | [1.2.a](01-architecture.md#topic-1.2.a) |
| `show sdwan control connection-history` | EXEC | يعرض محاولات الاتصال الفاشلة مع رمز الخطأ (شهادة، اسم مؤسسة، ساعة). | [1.2.a](01-architecture.md#topic-1.2.a) |
| `show sdwan control local-properties` | EXEC | يعرض هوية الطرف: System IP وSite ID واسم المؤسسة وحالة الشهادة والألوان. | [1.2.a](01-architecture.md#topic-1.2.a) |
| `show sdwan omp peers` | EXEC | يعرض OMP Sessions مع الـ Controllers. | [1.2.a](01-architecture.md#topic-1.2.a) |
| `show sdwan omp routes` | EXEC | يعرض مسارات الخدمة التي تعلمها الطرف عبر OMP وحالتها. | [1.2.a](01-architecture.md#topic-1.2.a) |
| `show sdwan omp tlocs` | EXEC | يعرض TLOCs المحلية والبعيدة (System IP واللون والـ Encapsulation). | [1.2.a](01-architecture.md#topic-1.2.a) |
| `show sdwan bfd sessions` | EXEC | يعرض BFD Sessions داخل الـ Tunnels مع الحالة والفاصل والمضاعف. | [1.2.a](01-architecture.md#topic-1.2.a) |
| `show sdwan bfd summary` | EXEC | ملخص عدد BFD Sessions الصاعدة والكلية. | [1.2.b](01-architecture.md#topic-1.2.b) |
| `show sdwan app-route statistics` | EXEC | يعرض قياسات الفقد والتأخير والارتجاف لكل Tunnel التي يستخدمها AAR. | [1.2.a](01-architecture.md#topic-1.2.a) |
| `show sdwan policy from-vsmart` | EXEC | يعرض الـ Policy التي دفعها الـ Controller إلى الطرف (مثل app-route-policy). | [1.2.a](01-architecture.md#topic-1.2.a) |
| `sla-class VOICE-SLA` | policy (Manager/CLI template) | يعرّف صنف SLA بحدود loss وlatency وjitter؛ يُكتب عادة من Interface Manager. † | [1.2.b](01-architecture.md#topic-1.2.b) |
| `app-route-policy AAR-BRANCHES` | policy (Manager/CLI template) | AAR Policy تطابق حركة (مثل dscp 46) وتربطها بصنف SLA ولون مفضل. † | [1.2.b](01-architecture.md#topic-1.2.b) |
| `sla-class VOICE-SLA preferred-color mpls` | policy action | يفضل لون mpls ما دام يحقق SLA وإلا ينتقل إلى Tunnel آخر يحققه. | [1.2.b](01-architecture.md#topic-1.2.b) |

### A2.3 SD-Access وLISP وVXLAN وTrustSec في النسيج

الأقسام المرتبطة: [1.3.a](01-architecture.md#topic-1.3.a)، [1.3.b](01-architecture.md#topic-1.3.b)، [2.3.a](02-virtualization.md#topic-2.3.a)، [2.3.b](02-virtualization.md#topic-2.3.b)

| الأمر أو الاستدعاء | الوضع | الوظيفة | القسم |
|---|---|---|---|
| `router lisp` | global | يدخل إعداد LISP (config-router-lisp). | [2.3.a](02-virtualization.md#topic-2.3.a) |
| `locator-set RLOC` | router lisp | يعرّف مجموعة RLOCs المحلية بأولوية ووزن. | [2.3.a](02-virtualization.md#topic-2.3.a) |
| `IPv4-interface Loopback0 priority 10 weight 10` | locator-set | يضيف Loopback0 عنوان RLOC بأولوية 10 ووزن 10. | [2.3.a](02-virtualization.md#topic-2.3.a) |
| `service ipv4` | router lisp | يدخل إعداد خدمة IPv4 في LISP. | [2.3.a](02-virtualization.md#topic-2.3.a) |
| `itr map-resolver 10.0.0.1` | service ipv4 | يحدد Map-Resolver الذي يرسل إليه ITR طلبات Map-Request. | [2.3.a](02-virtualization.md#topic-2.3.a) |
| `etr map-server 10.0.0.1 key CHANGE_ME_LAB_ONLY` | service ipv4 | يحدد Map-Server الذي يسجل لديه ETR عناوينه مع مفتاح المصادقة. | [2.3.a](02-virtualization.md#topic-2.3.a) |
| `itr / etr` | service ipv4 | يفعّل دوري ITR وETR على الـ Router. | [2.3.a](02-virtualization.md#topic-2.3.a) |
| `map-server / map-resolver` | service ipv4 | يفعّل دوري MS وMR على Control-plane node. | [2.3.a](02-virtualization.md#topic-2.3.a) |
| `instance-id 4099` | router lisp | يعرّف نسخة LISP (IID) تقابل VN أو VRF. | [2.3.a](02-virtualization.md#topic-2.3.a) |
| `eid-table default` | instance-id service | يربط IID بالـ Routing Table العام أو بـ VRF (eid-table vrf NAME). | [2.3.a](02-virtualization.md#topic-2.3.a) |
| `database-mapping 10.0.10.0/24 locator-set RLOC` | instance-id service | يعلن EID Prefix المحلية مرتبطة بمجموعة RLOC. | [2.3.a](02-virtualization.md#topic-2.3.a) |
| `site FABRIC-SITE` | router lisp | يعرّف موقعاً على Map-Server يقبل تسجيلات ETRs. | [2.3.a](02-virtualization.md#topic-2.3.a) |
| `authentication-key CHANGE_ME_LAB_ONLY` | lisp site | مفتاح المصادقة الذي يجب أن يطابق مفتاح ETR. | [2.3.a](02-virtualization.md#topic-2.3.a) |
| `eid-record instance-id 4099 10.0.10.0/24 accept-more-specifics` | lisp site | يقبل تسجيل هذه الـ Prefix وما هو أدق منها (مثل /32 للـ Hosts). | [2.3.a](02-virtualization.md#topic-2.3.a) |
| `show lisp site` | EXEC | على MS: يعرض الـ Prefixes المسجلة ومن سجلها ومتى. | [1.3.a](01-architecture.md#topic-1.3.a) |
| `show lisp instance-id 4099 ipv4 map-cache` | EXEC | على ITR: يعرض EID Links إلى RLOC المتعلمة والمدة المتبقية والحالة. | [1.3.a](01-architecture.md#topic-1.3.a) |
| `show lisp instance-id 4099 ipv4 database` | EXEC | على ETR: يعرض الـ Prefixes المحلية التي يعلنها. | [2.3.a](02-virtualization.md#topic-2.3.a) |
| `show lisp session` | EXEC | يعرض LISP Sessions الموثوقة بين العقد. | [2.3.a](02-virtualization.md#topic-2.3.a) |
| `show isis neighbors` | EXEC | يتحقق من Adjacency IS-IS في الطبقة السفلية للـ Fabric. | [1.3.a](01-architecture.md#topic-1.3.a) |
| `ping 10.0.0.12 source Loopback0` | EXEC | يتحقق من الوصول بين RLOCs أو VTEPs في الطبقة السفلية. | [2.3.a](02-virtualization.md#topic-2.3.a) |
| `ping 10.0.0.12 source Loopback0 size 1500 df-bit` | EXEC | يتحقق من أن MTU الطبقة السفلية يتحمل VXLAN Header الإضافية. | [1.3.a](01-architecture.md#topic-1.3.a) |
| `show device-tracking database` | EXEC | يعرض الـ Hosts الذين اكتشفهم Edge node (IP وMAC والـ Port). | [1.3.a](01-architecture.md#topic-1.3.a) |
| `show cts role-based permissions` | EXEC | يعرض مصفوفة SGACL المنزلة من ISE (من SGT إلى SGT). | [1.3.a](01-architecture.md#topic-1.3.a) |
| `show cts role-based counters` | EXEC | يعرض عدادات السماح والرفض لكل زوج SGTs. | [1.3.a](01-architecture.md#topic-1.3.a) |
| `show cts sxp connections` | EXEC | يعرض SXP Sessions وحالتها. | [1.3.b](01-architecture.md#topic-1.3.b) |
| `show cts role-based sgt-map all` | EXEC | يعرض كل IP Links إلى SGT ومصدرها (محلي، SXP، ثابت). | [1.3.b](01-architecture.md#topic-1.3.b) |
| `interface nve1` | global | ينشئ NVE Interface التي تمثل VTEP. | [2.3.b](02-virtualization.md#topic-2.3.b) |
| `source-interface Loopback0` | interface nve | يحدد عنوان VTEP المصدر للـ Tunnels. | [2.3.b](02-virtualization.md#topic-2.3.b) |
| `member vni 5010` | interface nve | يضيف VNI إلى Interface NVE (يدخل وضعاً فرعياً لطريقة النسخ). | [2.3.b](02-virtualization.md#topic-2.3.b) |
| `ingress-replication 10.0.0.12` | nve vni | يحدد VTEP البعيد لنسخ حركة BUM أحادياً بدلاً من الـ Multicast. | [2.3.b](02-virtualization.md#topic-2.3.b) |
| `bridge-domain 10` | global | ينشئ نطاق Bridge يربط Interfaces الخدمة بـ VNI. | [2.3.b](02-virtualization.md#topic-2.3.b) |
| `member vni 5010` | bridge-domain | يربط نطاق الـ Bridge بـ VNI. † | [2.3.b](02-virtualization.md#topic-2.3.b) |
| `member GigabitEthernet2 service-instance 10` | bridge-domain | يربط Interface الخدمة بنطاق الـ Bridge. | [2.3.b](02-virtualization.md#topic-2.3.b) |
| `service instance 10 ethernet` | if | ينشئ Interface خدمة إيثرنت (EFP) على الـ Port. | [2.3.b](02-virtualization.md#topic-2.3.b) |
| `encapsulation dot1q 10` | service instance | يطابق الـ Frames الـ Tagged بـ VLAN 10. | [2.3.b](02-virtualization.md#topic-2.3.b) |
| `rewrite ingress tag pop 1 symmetric` | service instance | ينزع الـ Tag عند الدخول ويعيده عند الخروج. | [2.3.b](02-virtualization.md#topic-2.3.b) |
| `show nve vni` | EXEC | يعرض VNIs وحالتها ونطاق الـ Bridge وطريقة النسخ. | [2.3.b](02-virtualization.md#topic-2.3.b) |
| `show nve peers` | EXEC | يعرض VTEPs البعيدة المكتشفة وحالتها. | [2.3.b](02-virtualization.md#topic-2.3.b) |
| `show nve interface nve1` | EXEC | يعرض حالة NVE Interface والمصدر والـ Encapsulation. | [2.3.b](02-virtualization.md#topic-2.3.b) |
| `show bridge-domain 10` | EXEC | يعرض أعضاء نطاق الـ Bridge وعناوين MAC المتعلمة. | [2.3.b](02-virtualization.md#topic-2.3.b) |
| `show bgp l2vpn evpn` | EXEC | يعرض مسارات EVPN عند استخدام BGP Control Plane لـ VXLAN. | [2.3.b](02-virtualization.md#topic-2.3.b) |
| `vrf definition CAMPUS` | global | ينشئ VRF على Border أو Fusion router تقابل VN في الـ Fabric. | [1.3.b](01-architecture.md#topic-1.3.b) |
| `route-target import 65002:100` | config-vrf-af | يستورد مسارات VRF الخدمات المشتركة (تسريب على Fusion router). | [1.3.b](01-architecture.md#topic-1.3.b) |
| `encapsulation dot1Q 3001` | subif | يربط الـ Interface الفرعية لكل VN بـ VLAN الخاصة به في Layer 3 handoff. | [1.3.b](01-architecture.md#topic-1.3.b) |
| `address-family ipv4 vrf CAMPUS` | router bgp | يدخل إعداد BGP لـ VRF محددة لـ Session handoff. | [1.3.b](01-architecture.md#topic-1.3.b) |
| `show ip route vrf CAMPUS` | EXEC | يتحقق من مسارات VN على Border أو Fusion router. | [1.3.b](01-architecture.md#topic-1.3.b) |
| `show bgp vpnv4 unicast vrf CAMPUS summary` | EXEC | يعرض BGP Sessions داخل VRF (الصيغة الأقدم show ip bgp vpnv4 vrf CAMPUS summary). † | [1.3.b](01-architecture.md#topic-1.3.b) |

### A2.4 جودة الخدمة (MQC)

الأقسام المرتبطة: [1.4](01-architecture.md#topic-1.4)

| الأمر أو الاستدعاء | الوضع | الوظيفة | القسم |
|---|---|---|---|
| `class-map match-any CM-VOICE` | global | ينشئ صنفاً يكفي فيه تطابق شرط واحد (match-all يتطلب كل الشروط وهو الافتراضي). | [1.4](01-architecture.md#topic-1.4) |
| `match dscp ef` | config-cmap | يطابق الـ Packets المعلّمة بـ DSCP EF (46). | [1.4](01-architecture.md#topic-1.4) |
| `match dscp af41` | config-cmap | يطابق حركة الفيديو التفاعلي المعلّمة بـ AF41 (34). | [1.4](01-architecture.md#topic-1.4) |
| `match access-group name COPP-ACL-MGMT` | config-cmap | يطابق الحركة بـ ACL مسماة. | [5.2.b](05-security.md#topic-5.2.b) |
| `policy-map PM-WAN-QUEUING` | global | ينشئ Policy تحدد معاملة كل صنف. | [1.4](01-architecture.md#topic-1.4) |
| `class CM-VOICE` | config-pmap | يختار صنفاً داخل الـ Policy لتحديد فعله. | [1.4](01-architecture.md#topic-1.4) |
| `priority percent 20` | config-pmap-c | Queue أولوية صارمة (LLQ) بنسبة من السعة مع حد ضمني عند الازدحام. | [1.4](01-architecture.md#topic-1.4) |
| `bandwidth percent 30` | config-pmap-c | حد أدنى مضمون نسبة من سعة الـ Interface (CBWFQ). | [1.4](01-architecture.md#topic-1.4) |
| `bandwidth remaining percent 30` | config-pmap-c | حصة مما يتبقى بعد Queue الأولوية. | [1.4](01-architecture.md#topic-1.4) |
| `random-detect dscp-based` | config-pmap-c | يفعّل WRED بحسب DSCP في الصنف. | [1.4](01-architecture.md#topic-1.4) |
| `fair-queue` | config-pmap-c | Queues عادلة حسب التدفق داخل الصنف (غالباً class-default). | [1.4](01-architecture.md#topic-1.4) |
| `set dscp af21` | config-pmap-c | يعيد تعليم الـ Packets بقيمة DSCP جديدة (التعليم عند حد الثقة). | [1.4](01-architecture.md#topic-1.4) |
| `set cos 5` | config-pmap-c | يعلّم قيمة CoS في Tag 802.1Q عند الخروج على Trunk. | [1.4](01-architecture.md#topic-1.4) |
| `shape average 50000000` | config-pmap-c | يشكّل الحركة إلى 50 Mbps (بالبت في الثانية) في الـ Policy الأب. | [1.4](01-architecture.md#topic-1.4) |
| `service-policy PM-WAN-QUEUING` | config-pmap-c | يضع Policy ابن داخل صنف الـ Policy الأب (HQoS). | [1.4](01-architecture.md#topic-1.4) |
| `police cir 50000000 bc 1562500 be 1562500` | config-pmap-c | يحدد المعدل بـ CIR وحجمي الدلو؛ يدخل وضع أفعال الشرطي. | [1.4](01-architecture.md#topic-1.4) |
| `conform-action transmit` | police | يمرر الـ Packets الملتزمة بالمعدل. | [1.4](01-architecture.md#topic-1.4) |
| `exceed-action set-dscp-transmit cs1` | police | يعيد تعليم الزائد بـ CS1 بدلاً من إسقاطه. | [1.4](01-architecture.md#topic-1.4) |
| `violate-action drop` | police | يسقط الـ Packets المخالفة في الشرطي ثنائي الدلو. | [1.4](01-architecture.md#topic-1.4) |
| `service-policy output PM-WAN-SHAPE-50M` | if | يطبق الـ Policy على الـ Interface باتجاه الخروج (التشكيل والـ Queues خروج فقط). | [1.4](01-architecture.md#topic-1.4) |
| `service-policy input PM-POLICE-50M` | if | يطبق Policy تحديد أو تعليم على الحركة الداخلة. | [1.4](01-architecture.md#topic-1.4) |
| `show policy-map interface GigabitEthernet1 output` | EXEC | أهم أمر للتفسير: المعدل المعروض والإسقاط لكل صنف والـ Queues. | [1.4](01-architecture.md#topic-1.4) |
| `show class-map` | EXEC | يعرض الأصناف وشروط المطابقة. | [1.4](01-architecture.md#topic-1.4) |
| `show policy-map PM-WAN-QUEUING` | EXEC | يعرض إعداد الـ Policy دون العدادات. | [1.4](01-architecture.md#topic-1.4) |
| `mls qos` | global | يفعّل QoS على Switches Catalyst القديمة فقط؛ غير موجود في Catalyst 9000 حيث QoS مفعّل دائماً. † | [1.4](01-architecture.md#topic-1.4) |

### A2.5 الافتراضية وVRF وGRE وIPsec

الأقسام المرتبطة: [2.1.a](02-virtualization.md#topic-2.1.a)، [2.1.b](02-virtualization.md#topic-2.1.b)، [2.1.c](02-virtualization.md#topic-2.1.c)، [2.2.a](02-virtualization.md#topic-2.2.a)، [2.2.b](02-virtualization.md#topic-2.2.b)

| الأمر أو الاستدعاء | الوضع | الوظيفة | القسم |
|---|---|---|---|
| `grep -Ec '(vmx\|svm)' /proc/cpuinfo` | Linux | يعد أنوية المعالج التي تدعم الافتراضية العتادية (Intel VT-x أو AMD-V). | [2.1.a](02-virtualization.md#topic-2.1.a) |
| `lsmod \| grep kvm` | Linux | يتحقق من تحميل وحدات KVM في النواة. | [2.1.a](02-virtualization.md#topic-2.1.a) |
| `virsh list --all` | Linux | يعرض كل الـ VMs وحالتها في libvirt. | [2.1.a](02-virtualization.md#topic-2.1.a) |
| `virt-install --name c8kv-br1 --memory 8192 --vcpus 4 --import ...` | Linux | ينشئ VM من قرص موجود مع vNICs على Bridges br-wan وbr-lan بمحركات virtio. | [2.1.b](02-virtualization.md#topic-2.1.b) |
| `virsh snapshot-create-as c8kv-br1 pre-upgrade` | Linux | يأخذ Snapshot للـ VM قبل ترقية. | [2.1.b](02-virtualization.md#topic-2.1.b) |
| `esxtop / top` | ESXi / Linux | مراقبة استهلاك المعالج وCPU ready والذاكرة على الـ Host. | [2.1.a](02-virtualization.md#topic-2.1.a) |
| `ovs-vsctl add-br br-lan` | Linux | ينشئ Bridge في Open vSwitch. | [2.1.c](02-virtualization.md#topic-2.1.c) |
| `ovs-vsctl add-port br-lan ens1f0` | Linux | يضيف الـ Port الفيزيائي كـ Uplink (Trunk) للـ Bridge. | [2.1.c](02-virtualization.md#topic-2.1.c) |
| `ovs-vsctl add-port br-lan vnet0 tag=10` | Linux | يضيف vNIC لـ VM كـ Access Port في VLAN 10. | [2.1.c](02-virtualization.md#topic-2.1.c) |
| `ovs-vsctl show` | Linux | يعرض الـ Bridges والـ Ports والـ Tags في OVS. | [2.1.c](02-virtualization.md#topic-2.1.c) |
| `ovs-appctl fdb/show br-lan` | Linux | يعرض جدول MAC المتعلم في OVS Bridge. | [2.1.c](02-virtualization.md#topic-2.1.c) |
| `spanning-tree portfast edge trunk` | if | على Port الـ Switch المتصل بـ Host افتراضي بـ Trunk: تمرير فوري مع بقاء الحماية. | [2.1.c](02-virtualization.md#topic-2.1.c) |
| `show mac address-table interface Te1/0/10` | EXEC | يعرض عناوين VMs المتعلمة على Port الـ Host. | [2.1.c](02-virtualization.md#topic-2.1.c) |
| `vrf definition CUST-A` | global | ينشئ VRF متعددة العائلات (الأسلوب الحديث). | [2.2.a](02-virtualization.md#topic-2.2.a) |
| `ip vrf CUST-A` | global | الأسلوب القديم لإنشاء VRF لـ IPv4 فقط. † | [2.2.a](02-virtualization.md#topic-2.2.a) |
| `rd 65001:10` | config-vrf | يضبط Route Distinguisher؛ لازم لنقل مسارات VRF في MP-BGP، وغير مطلوب في VRF-Lite دون BGP لكنه لا يضر. | [2.2.a](02-virtualization.md#topic-2.2.a) |
| `address-family ipv4` | config-vrf | يفعّل عائلة IPv4 داخل VRF (ثم exit-address-family). | [2.2.a](02-virtualization.md#topic-2.2.a) |
| `route-target export 65001:10` | config-vrf-af | يصدر مسارات VRF بهذا الـ Tag في MP-BGP أو التسريب. | [2.2.a](02-virtualization.md#topic-2.2.a) |
| `vrf forwarding CUST-A` | if | يضع الـ Interface في VRF؛ يمسح عنوان IP فيجب إعادة كتابته بعده. | [2.2.a](02-virtualization.md#topic-2.2.a) |
| `ip vrf forwarding CUST-A` | if | المقابل في أسلوب ip vrf القديم. † | [2.2.a](02-virtualization.md#topic-2.2.a) |
| `router ospf 10 vrf CUST-A` | global | ينشئ عملية OSPF مستقلة داخل VRF. | [2.2.a](02-virtualization.md#topic-2.2.a) |
| `address-family ipv4 vrf CUST-A autonomous-system 100` | router eigrp | يشغل EIGRP (النمط الكلاسيكي) داخل VRF. | [2.2.a](02-virtualization.md#topic-2.2.a) |
| `ip route vrf CUST-A 0.0.0.0 0.0.0.0 203.0.113.2 global` | global | Static Route في VRF قفزته التالية في الجدول العام (تسريب نحو الإنترنت). | [2.2.a](02-virtualization.md#topic-2.2.a) |
| `show vrf` | EXEC | يعرض VRFs وRD والعائلات والـ Interfaces. | [2.2.a](02-virtualization.md#topic-2.2.a) |
| `show ip vrf interfaces` | EXEC | يعرض الـ Interfaces وعناوينها في كل VRF. | [2.2.a](02-virtualization.md#topic-2.2.a) |
| `show ip route vrf CUST-A` | EXEC | يعرض VRF Routing Table. | [2.2.a](02-virtualization.md#topic-2.2.a) |
| `show ip arp vrf CUST-A` | EXEC | يعرض جدول ARP في VRF. | [2.2.a](02-virtualization.md#topic-2.2.a) |
| `show ip cef vrf CUST-A 10.1.10.0` | EXEC | يعرض إدخال FIB لـ Prefix داخل VRF. | [2.2.a](02-virtualization.md#topic-2.2.a) |
| `show ip protocols vrf CUST-A` | EXEC | يعرض الـ Routing Protocols العاملة في VRF. | [2.2.a](02-virtualization.md#topic-2.2.a) |
| `show ip ospf vrf CUST-A` | EXEC | يعرض عملية OSPF الخاصة بـ VRF (المتاح يختلف حسب الإصدار). † | [2.2.a](02-virtualization.md#topic-2.2.a) |
| `ping vrf CUST-A 10.1.10.1 source 10.0.10.1` | EXEC | ping داخل VRF؛ بدون vrf يعمل في الجدول العام ويفشل. | [2.2.a](02-virtualization.md#topic-2.2.a) |
| `traceroute vrf CUST-A 10.1.10.1` | EXEC | تتبع المسار داخل VRF. | [2.2.a](02-virtualization.md#topic-2.2.a) |
| `interface Tunnel10` | global | ينشئ Interface Tunnel (الوضع الافتراضي GRE فوق IP). | [2.2.b](02-virtualization.md#topic-2.2.b) |
| `tunnel source GigabitEthernet0/0` | if (tunnel) | يحدد مصدر الـ Tunnel (Interface أو عنوان). | [2.2.b](02-virtualization.md#topic-2.2.b) |
| `tunnel destination 203.0.113.5` | if (tunnel) | يحدد عنوان الطرف البعيد للـ Tunnel. | [2.2.b](02-virtualization.md#topic-2.2.b) |
| `tunnel mode gre ip` | if (tunnel) | يضبط الـ Tunnel على GRE فوق IPv4 (الافتراضي). | [2.2.b](02-virtualization.md#topic-2.2.b) |
| `tunnel mode ipsec ipv4` | if (tunnel) | يحول الـ Tunnel إلى VTI أصلي بلا GRE Header. | [2.2.b](02-virtualization.md#topic-2.2.b) |
| `ip mtu 1400` | if (tunnel) | يخفض MTU الـ Tunnel لاستيعاب GRE Headers وESP. | [2.2.b](02-virtualization.md#topic-2.2.b) |
| `ip tcp adjust-mss 1360` | if | يعدل MSS في Packets TCP SYN لتجنب التجزئة. | [2.2.b](02-virtualization.md#topic-2.2.b) |
| `keepalive 10 3` | if (tunnel) | يفعّل keepalives في GRE ليسقط بروتوكول الـ Tunnel عند انقطاع الطرف البعيد. | [2.2.b](02-virtualization.md#topic-2.2.b) |
| `tunnel protection ipsec profile PROF-GRE` | if (tunnel) | يحمي الـ Tunnel بـ IPsec باستخدام الملف المحدد. | [2.2.b](02-virtualization.md#topic-2.2.b) |
| `crypto ikev2 proposal PROP-AES256` | global | يعرّف خوارزميات IKEv2: encryption aes-cbc-256 وintegrity sha256 وgroup 14. | [2.2.b](02-virtualization.md#topic-2.2.b) |
| `crypto ikev2 policy POL-1` | global | يربط المقترح بـ Policy IKEv2 (proposal PROP-AES256). | [2.2.b](02-virtualization.md#topic-2.2.b) |
| `crypto ikev2 keyring KR-BR1` | global | يعرّف Loop مفاتيح بالـ Peers (peer وaddress). | [2.2.b](02-virtualization.md#topic-2.2.b) |
| `pre-shared-key CHANGE_ME_LAB_ONLY` | ikev2 keyring peer | المفتاح المشترك للـ Peer. | [2.2.b](02-virtualization.md#topic-2.2.b) |
| `crypto ikev2 profile IKEV2-BR1` | global | يحدد هوية الـ Peer وطريقة المصادقة المحلية والبعيدة وLoop المفاتيح. | [2.2.b](02-virtualization.md#topic-2.2.b) |
| `match identity remote address 203.0.113.5 255.255.255.255` | ikev2 profile | يطابق الـ Peer بعنوانه. | [2.2.b](02-virtualization.md#topic-2.2.b) |
| `authentication remote pre-share` | ikev2 profile | مصادقة الـ Peer بمفتاح مشترك (وكذلك authentication local pre-share). | [2.2.b](02-virtualization.md#topic-2.2.b) |
| `crypto ipsec transform-set TS-GRE esp-aes 256 esp-sha256-hmac` | global | يعرّف خوارزميات ESP؛ mode transport داخله يوفر 20 بايت مع GRE. | [2.2.b](02-virtualization.md#topic-2.2.b) |
| `crypto ipsec profile PROF-GRE` | global | يربط transform set (set transform-set) وملف IKEv2 (set ikev2-profile). | [2.2.b](02-virtualization.md#topic-2.2.b) |
| `crypto isakmp policy 10` | global | IKEv1 Policy القديمة (للمقارنة والتعرّف في المخرجات). † | [2.2.b](02-virtualization.md#topic-2.2.b) |
| `show crypto ikev2 sa` | EXEC | يعرض IKE SAs وحالتها (READY) والخوارزميات. | [2.2.b](02-virtualization.md#topic-2.2.b) |
| `show crypto isakmp sa` | EXEC | يعرض SAs في IKEv1 (QM_IDLE نجاح، MM_NO_STATE فشل المرحلة الأولى). | [2.2.b](02-virtualization.md#topic-2.2.b) |
| `show crypto ipsec sa interface Tunnel10` | EXEC | يعرض SAs وعدادات encaps وdecaps؛ تزايد واحد دون الآخر يدل على مشكلة في اتجاه. | [2.2.b](02-virtualization.md#topic-2.2.b) |
| `show crypto session detail` | EXEC | ملخص Sessions التشفير وحالتها. | [2.2.b](02-virtualization.md#topic-2.2.b) |
| `show interfaces Tunnel10` | EXEC | يعرض حالة الـ Tunnel ونوعه (Tunnel protocol/transport) والمصدر والوجهة. | [2.2.b](02-virtualization.md#topic-2.2.b) |
| `debug crypto ikev2` | EXEC | يتابع تفاوض IKEv2 لحظياً (debug crypto isakmp لـ IKEv1). | [2.2.b](02-virtualization.md#topic-2.2.b) |

### A2.6 الطبقة الثانية: Trunk وDTP وEtherChannel وRSTP وMST وميزات الحماية

الأقسام المرتبطة: [3.1.a](03-infrastructure.md#topic-3.1.a)، [3.1.b](03-infrastructure.md#topic-3.1.b)، [3.1.c](03-infrastructure.md#topic-3.1.c)

| الأمر أو الاستدعاء | الوضع | الوظيفة | القسم |
|---|---|---|---|
| `switchport mode trunk` | if | يجعل الـ Port Trunk ثابتاً (يبقى يرسل DTP ما لم يُعطَّل). | [3.1.a](03-infrastructure.md#topic-3.1.a) |
| `switchport nonegotiate` | if | يوقف إرسال DTP Frames على Port ثابت. | [3.1.a](03-infrastructure.md#topic-3.1.a) |
| `switchport mode dynamic desirable` | if | يطلب تشكيل Trunk بنشاط عبر DTP. | [3.1.a](03-infrastructure.md#topic-3.1.a) |
| `switchport mode dynamic auto` | if | يقبل Trunk إذا طلبه الطرف الآخر فقط؛ auto مع auto ينتج Access. | [3.1.a](03-infrastructure.md#topic-3.1.a) |
| `switchport mode access` | if | يجعل الـ Port Access ثابتاً. | [3.1.a](03-infrastructure.md#topic-3.1.a) |
| `switchport trunk encapsulation dot1q` | if | يحدد الـ Encapsulation على المنصات التي تدعم ISL (لا يلزم في Catalyst 9000). † | [3.1.a](03-infrastructure.md#topic-3.1.a) |
| `switchport trunk native vlan 999` | if | يغير الـ Native VLAN إلى VLAN غير مستخدمة. | [3.1.a](03-infrastructure.md#topic-3.1.a) |
| `switchport trunk allowed vlan 10,20,30,40,99` | if | يستبدل قائمة الـ VLANs المسموحة بالكامل. | [3.1.a](03-infrastructure.md#topic-3.1.a) |
| `switchport trunk allowed vlan add 50` | if | يضيف VLAN إلى القائمة دون مسح الموجود. | [3.1.a](03-infrastructure.md#topic-3.1.a) |
| `vlan dot1q tag native` | global | يوسم الـ Native VLAN أيضاً لمنع هجوم الـ Tag المزدوج. | [3.1.a](03-infrastructure.md#topic-3.1.a) |
| `vlan 999` | global | ينشئ VLAN ويدخل config-vlan (ثم name NATIVE-UNUSED). | [3.1.a](03-infrastructure.md#topic-3.1.a) |
| `show interfaces trunk` | EXEC | يعرض Trunk Ports والوضع والـ Encapsulation والأصلية والقوائم الثلاث (المسموحة، النشطة، المُمررة غير المقلّمة). | [3.1.a](03-infrastructure.md#topic-3.1.a) |
| `show interfaces GigabitEthernet1/0/49 switchport` | EXEC | يقارن Administrative Mode بـ Operational Mode ويعرض التفاوض. | [3.1.a](03-infrastructure.md#topic-3.1.a) |
| `show dtp interface GigabitEthernet1/0/49` | EXEC | يعرض حالة DTP والـ Frames المرسلة والمستقبلة. | [3.1.a](03-infrastructure.md#topic-3.1.a) |
| `show vlan brief` | EXEC | يتحقق من وجود VLAN ونشاطها وAccess Ports فيها. | [3.1.a](03-infrastructure.md#topic-3.1.a) |
| `show vtp status` | EXEC | يعرض نطاق VTP ووضعه (اختلاف النطاق يمنع DTP). | [3.1.a](03-infrastructure.md#topic-3.1.a) |
| `show cdp neighbors GigabitEthernet1/0/2 detail` | EXEC | يتحقق من الـ Neighbor والـ Port المقابل والـ Native VLAN المعلنة. | [3.1.a](03-infrastructure.md#topic-3.1.a) |
| `show interfaces GigabitEthernet1/0/2 status` | EXEC | يعرض الحالة والسرعة والازدواجية (و err-disabled). | [3.1.a](03-infrastructure.md#topic-3.1.a) |
| `interface range GigabitEthernet1/0/1 - 2` | global | يختار عدة Ports لإعدادها معاً. | [3.1.b](03-infrastructure.md#topic-3.1.b) |
| `channel-group 1 mode active` | if-range | يضيف الـ Ports إلى القناة 1 بـ LACP نشط (passive ينتظر، on بلا بروتوكول، desirable/auto لـ PAgP). | [3.1.b](03-infrastructure.md#topic-3.1.b) |
| `interface Port-channel1` | global | يعدّل الـ Interface المنطقية؛ الإعداد هنا يُنسخ إلى الأعضاء. | [3.1.b](03-infrastructure.md#topic-3.1.b) |
| `no switchport` | if | يحول الـ Port أو Port-channel إلى Interface موجهة (Layer 3 EtherChannel). | [3.1.b](03-infrastructure.md#topic-3.1.b) |
| `port-channel load-balance src-dst-ip` | global | يضبط حقول الهاش للـ Load Balancing على كل القنوات في الـ Switch. | [3.1.b](03-infrastructure.md#topic-3.1.b) |
| `lacp rate fast` | if | يطلب LACPDUs كل ثانية بدلاً من 30 (lacp rate normal). | [3.1.b](03-infrastructure.md#topic-3.1.b) |
| `lacp port-priority 100` | if | يحدد الـ Ports المفضلة للنشاط عند تجاوز 8 أعضاء. | [3.1.b](03-infrastructure.md#topic-3.1.b) |
| `lacp system-priority 100` | global | يجعل هذا الـ Switch صاحب القرار في LACP. | [3.1.b](03-infrastructure.md#topic-3.1.b) |
| `spanning-tree etherchannel guard misconfig` | global | يكشف تعارض EtherChannel (طرف on والآخر لا) ويضع الـ Ports في err-disabled. | [3.1.b](03-infrastructure.md#topic-3.1.b) |
| `show etherchannel summary` | EXEC | أهم أمر: رموز القناة (SU، RU) والأعضاء (P، s، I، H، D). | [3.1.b](03-infrastructure.md#topic-3.1.b) |
| `show etherchannel load-balance` | EXEC | يعرض طريقة الهاش الحالية. | [3.1.b](03-infrastructure.md#topic-3.1.b) |
| `show etherchannel 1 detail` | EXEC | تفاصيل القناة وكل عضو. | [3.1.b](03-infrastructure.md#topic-3.1.b) |
| `show lacp neighbor` | EXEC | يعرض الـ Neighbor LACP ووضعه (A أو P) وسرعة LACPDUs. | [3.1.b](03-infrastructure.md#topic-3.1.b) |
| `show lacp sys-id` | EXEC | يعرض أولوية النظام وMAC في LACP. | [3.1.b](03-infrastructure.md#topic-3.1.b) |
| `show lacp internal` | EXEC | يعرض حالة LACP للـ Ports المحلية. | [3.1.b](03-infrastructure.md#topic-3.1.b) |
| `show pagp neighbor` | EXEC | يعرض Neighbors PAgP. | [3.1.b](03-infrastructure.md#topic-3.1.b) |
| `show interfaces status err-disabled` | EXEC | يعرض الـ Ports المغلقة بخطأ وسببها. | [3.1.b](03-infrastructure.md#topic-3.1.b) |
| `show errdisable recovery` | EXEC | يعرض أسباب الاستعادة التلقائية المفعلة والـ Timer. | [3.1.b](03-infrastructure.md#topic-3.1.b) |
| `spanning-tree mode rapid-pvst` | global | يشغل RSTP لكل VLAN. | [3.1.c](03-infrastructure.md#topic-3.1.c) |
| `spanning-tree mode mst` | global | يشغل MST. | [3.1.c](03-infrastructure.md#topic-3.1.c) |
| `spanning-tree mst configuration` | global | يدخل config-mst لتعريف الـ Area. | [3.1.c](03-infrastructure.md#topic-3.1.c) |
| `name CAMPUS` | config-mst | اسم Area MST (يجب أن يتطابق). | [3.1.c](03-infrastructure.md#topic-3.1.c) |
| `revision 1` | config-mst | رقم مراجعة الـ Area (يجب أن يتطابق). | [3.1.c](03-infrastructure.md#topic-3.1.c) |
| `instance 1 vlan 10,20` | config-mst | يربط VLANs بالنسخة 1 (يجب أن يتطابق الجدول). | [3.1.c](03-infrastructure.md#topic-3.1.c) |
| `spanning-tree mst 0-1 priority 24576` | global | يجعل الـ Switch Root للنسختين 0 و1. | [3.1.c](03-infrastructure.md#topic-3.1.c) |
| `spanning-tree mst max-hops 20` | global | يضبط أقصى عدد Hops داخل الـ Area. | [3.1.c](03-infrastructure.md#topic-3.1.c) |
| `spanning-tree pathcost method long` | global | يستخدم تكاليف 32 بت للسرعات العالية. | [3.1.c](03-infrastructure.md#topic-3.1.c) |
| `spanning-tree portfast` | if | يجعل الـ Port الطرفي Edge يمرر فوراً. | [3.1.c](03-infrastructure.md#topic-3.1.c) |
| `spanning-tree portfast default` | global | يفعّل PortFast على كل Access Ports. | [3.1.c](03-infrastructure.md#topic-3.1.c) |
| `spanning-tree bpduguard enable` | if | يغلق الـ Port عند استقبال BPDU. | [3.1.c](03-infrastructure.md#topic-3.1.c) |
| `spanning-tree portfast bpduguard default` | global | يفعّل BPDU guard على كل Ports PortFast. | [3.1.c](03-infrastructure.md#topic-3.1.c) |
| `spanning-tree guard root` | if | يمنع الـ Port من أن يصبح Port جذرياً (root-inconsistent). | [3.1.c](03-infrastructure.md#topic-3.1.c) |
| `spanning-tree guard loop` | if | يمنع انتقال Root/Alternate إلى الـ Forwarding عند توقف BPDUs (loop-inconsistent). | [3.1.c](03-infrastructure.md#topic-3.1.c) |
| `errdisable recovery cause bpduguard` | global | يستعيد الـ Ports المغلقة بسبب BPDU guard تلقائياً. | [3.1.c](03-infrastructure.md#topic-3.1.c) |
| `errdisable recovery interval 300` | global | مدة الانتظار قبل الاستعادة بالثواني. | [3.1.c](03-infrastructure.md#topic-3.1.c) |
| `show spanning-tree summary` | EXEC | يعرض الوضع والميزات المفعلة عامة وعدد الـ Ports لكل حالة. | [3.1.c](03-infrastructure.md#topic-3.1.c) |
| `show spanning-tree vlan 10` | EXEC | يعرض الـ Root وأدوار الـ Ports وحالاتها لـ VLAN. | [3.1.c](03-infrastructure.md#topic-3.1.c) |
| `show spanning-tree root` | EXEC | يعرض الـ Root لكل VLAN أو نسخة. | [1.1.a](01-architecture.md#topic-1.1.a) |
| `show spanning-tree mst configuration` | EXEC | يعرض الاسم والمراجعة وجدول ربط VLANs. | [3.1.c](03-infrastructure.md#topic-3.1.c) |
| `show spanning-tree mst configuration digest` | EXEC | يعرض خلاصة الإعداد للمقارنة بين الـ Switches. | [3.1.c](03-infrastructure.md#topic-3.1.c) |
| `show spanning-tree mst 2` | EXEC | يعرض الـ Root وأدوار الـ Ports للنسخة 2. | [3.1.c](03-infrastructure.md#topic-3.1.c) |
| `show spanning-tree inconsistentports` | EXEC | يعرض الـ Ports المحجوبة بـ Root guard أو Loop guard أو تعارض PVID. | [3.1.c](03-infrastructure.md#topic-3.1.c) |
| `show spanning-tree detail \| include occurr\|from` | EXEC | يكشف عدد تغيرات الـ Topology والـ Port الذي جاءت منه آخرها. | [3.1.c](03-infrastructure.md#topic-3.1.c) |
| `debug spanning-tree events` | EXEC | يتابع أحداث STP لحظياً. | [3.1.c](03-infrastructure.md#topic-3.1.c) |

### A2.7 التوجيه: EIGRP وOSPFv2/v3 وeBGP وPBR

الأقسام المرتبطة: [3.2.a](03-infrastructure.md#topic-3.2.a)، [3.2.b](03-infrastructure.md#topic-3.2.b)، [3.2.c](03-infrastructure.md#topic-3.2.c)، [3.2.d](03-infrastructure.md#topic-3.2.d)

| الأمر أو الاستدعاء | الوضع | الوظيفة | القسم |
|---|---|---|---|
| `router eigrp 100` | global | ينشئ EIGRP بالنمط الكلاسيكي برقم AS. | [3.2.a](03-infrastructure.md#topic-3.2.a) |
| `router eigrp CORP` | global | ينشئ EIGRP بالنمط المسمى (Named mode) ثم address-family ipv4 unicast autonomous-system 100. | [3.2.a](03-infrastructure.md#topic-3.2.a) |
| `variance 2` | router / af-topology | يسمح بالتحميل غير المتساوي على Feasible successors التي مقياسها أصغر من ضعف FD. | [3.2.a](03-infrastructure.md#topic-3.2.a) |
| `maximum-paths 4` | router | عدد المسارات المتساوية أو المقبولة المثبتة في الجدول. | [3.2.a](03-infrastructure.md#topic-3.2.a) |
| `metric rib-scale 128` | af (named EIGRP) | يقسم الـ Metric الواسع ليناسب حقل RIB ذي 32 بت. | [3.2.a](03-infrastructure.md#topic-3.2.a) |
| `eigrp stub connected summary` | router / af | يجعل الـ Router Stub فلا يُستعلم عبره. | [3.2.a](03-infrastructure.md#topic-3.2.a) |
| `show ip eigrp topology` | EXEC | يعرض Successors وFeasible successors مع FD/RD. | [3.2.a](03-infrastructure.md#topic-3.2.a) |
| `show ip eigrp topology all-links` | EXEC | يعرض كل المسارات بما فيها التي لا تحقق شرط الجدوى. | [3.2.a](03-infrastructure.md#topic-3.2.a) |
| `show ip eigrp neighbors` | EXEC | يعرض EIGRP Neighbors والـ Timers وعدد الإعادات. | [3.2.a](03-infrastructure.md#topic-3.2.a) |
| `show ip route 10.3.3.0` | EXEC | يعرض تفاصيل الـ Prefix ومصادرها وtraffic share count. | [3.2.a](03-infrastructure.md#topic-3.2.a) |
| `show ip protocols` | EXEC | يعرض الـ Routing Protocols والمرشحات والمسافات الإدارية وRouter ID. | [3.2.a](03-infrastructure.md#topic-3.2.a) |
| `router ospf 1` | global | ينشئ عملية OSPFv2. | [3.2.b](03-infrastructure.md#topic-3.2.b) |
| `router-id 10.255.0.1` | router | يثبت Router ID يدوياً (يحتاج clear ip ospf process ليطبق إن كانت العملية قائمة). | [3.2.b](03-infrastructure.md#topic-3.2.b) |
| `auto-cost reference-bandwidth 100000` | router | يرفع الـ Bandwidth المرجعي إلى 100 Gbps (بالميجابت)؛ يُضبط متطابقاً على كل الـ Routers. | [3.2.a](03-infrastructure.md#topic-3.2.a) |
| `passive-interface default` | router | يجعل كل الـ Interfaces خاملة افتراضياً. | [3.2.b](03-infrastructure.md#topic-3.2.b) |
| `no passive-interface GigabitEthernet0/0` | router | يعيد إرسال Hello على Link الـ Adjacency فقط. | [3.2.b](03-infrastructure.md#topic-3.2.b) |
| `network 10.0.10.0 0.0.0.255 area 0` | router | يفعّل OSPF على الـ Interfaces المطابقة بـ Mask البتات المعكوس. | [2.2.a](02-virtualization.md#topic-2.2.a) |
| `ip ospf 1 area 0` | if | يفعّل OSPF على الـ Interface مباشرة. | [3.2.b](03-infrastructure.md#topic-3.2.b) |
| `ip ospf network point-to-point` | if | يلغي انتخاب DR/BDR على Link إيثرنت بين اثنين من الـ Routers. | [3.2.b](03-infrastructure.md#topic-3.2.b) |
| `area 1 range 10.1.0.0 255.255.252.0` | router | يلخص مسارات الـ Area 1 على ABR. | [3.2.b](03-infrastructure.md#topic-3.2.b) |
| `area 1 range 10.1.99.0 255.255.255.0 not-advertise` | router | يخفي الـ Prefix عن بقية الـ Areas. | [3.2.b](03-infrastructure.md#topic-3.2.b) |
| `area 1 filter-list prefix NO-LAB out` | router | يصفي LSAs النوع 3 الخارجة من الـ Area 1 على ABR. | [3.2.b](03-infrastructure.md#topic-3.2.b) |
| `summary-address 172.16.8.0 255.255.248.0` | router | يلخص المسارات الخارجية على ASBR. | [3.2.b](03-infrastructure.md#topic-3.2.b) |
| `distribute-list prefix NO-LAB in` | router | يمنع المسارات من دخول الـ Routing Table المحلي فقط (LSDB لا تتأثر). | [3.2.b](03-infrastructure.md#topic-3.2.b) |
| `area 2 stub` | router | يجعل الـ Area Stub (يُكتب على كل Routers الـ Area). | [3.2.a](03-infrastructure.md#topic-3.2.a) |
| `area 2 stub no-summary` | router | على ABR: يجعل الـ Area Totally stubby. | [3.2.a](03-infrastructure.md#topic-3.2.a) |
| `area 3 nssa` | router | يجعل الـ Area NSSA. | [3.2.a](03-infrastructure.md#topic-3.2.a) |
| `ip prefix-list NO-LAB seq 5 deny 10.1.99.0/24` | global | قائمة Prefixes ترفض Prefix محددة. | [3.2.b](03-infrastructure.md#topic-3.2.b) |
| `ip prefix-list NO-LAB seq 10 permit 0.0.0.0/0 le 32` | global | يسمح بكل الـ Prefixes الأخرى (بدونها يرفض الرفض الضمني كل شيء). | [3.2.b](03-infrastructure.md#topic-3.2.b) |
| `ipv6 unicast-routing` | global | يفعّل توجيه IPv6 (لازم قبل OSPFv3). | [3.2.b](03-infrastructure.md#topic-3.2.b) |
| `router ospfv3 1` | global | ينشئ OSPFv3 بأسلوب العائلات (address-family ipv6 unicast). | [3.2.b](03-infrastructure.md#topic-3.2.b) |
| `area 1 range 2001:db8:1::/62` | config-router-af | يلخص IPv6 Prefixes في OSPFv3. | [3.2.b](03-infrastructure.md#topic-3.2.b) |
| `ospfv3 1 ipv6 area 0` | if | يفعّل OSPFv3 على الـ Interface. | [3.2.b](03-infrastructure.md#topic-3.2.b) |
| `ospfv3 network point-to-point` | if | نوع شبكة OSPFv3 على الـ Interface. | [3.2.b](03-infrastructure.md#topic-3.2.b) |
| `ipv6 router ospf 1` | global | الأسلوب القديم لـ OSPFv3 (مع ipv6 ospf 1 area 0 على الـ Interface). † | [3.2.b](03-infrastructure.md#topic-3.2.b) |
| `show ip ospf neighbor` | EXEC | يعرض الـ Neighbors والحالة (FULL، 2WAY، EXSTART). | [3.2.b](03-infrastructure.md#topic-3.2.b) |
| `show ip ospf interface brief` | EXEC | يعرض الـ Interfaces والـ Area والـ Cost والحالة (P2P، DR، BDR). | [3.2.b](03-infrastructure.md#topic-3.2.b) |
| `show ip ospf interface GigabitEthernet0/0` | EXEC | تفاصيل الـ Interface: الـ Timers والنوع والخمول. | [3.2.b](03-infrastructure.md#topic-3.2.b) |
| `show ip ospf` | EXEC | يعرض Router ID والـ Areas وأنواعها ودور ABR/ASBR. | [3.2.b](03-infrastructure.md#topic-3.2.b) |
| `show ip ospf database` | EXEC | يعرض LSDB بأنواع LSA. | [3.2.a](03-infrastructure.md#topic-3.2.a) |
| `show ip ospf database summary 10.1.0.0` | EXEC | يعرض LSA النوع 3 لـ Prefix. | [3.2.b](03-infrastructure.md#topic-3.2.b) |
| `show ip ospf border-routers` | EXEC | يعرض ABRs وASBRs المعروفة. | [3.2.b](03-infrastructure.md#topic-3.2.b) |
| `show ip route ospf` | EXEC | يعرض مسارات OSPF (O وO IA وO E2 وN2). | [3.2.b](03-infrastructure.md#topic-3.2.b) |
| `show ospfv3 neighbor` | EXEC | يعرض OSPFv3 Neighbors. | [3.2.b](03-infrastructure.md#topic-3.2.b) |
| `show ospfv3 route` | EXEC | يعرض مسارات OSPFv3. | [3.2.b](03-infrastructure.md#topic-3.2.b) |
| `show ip prefix-list NO-LAB` | EXEC | يعرض القائمة وعدد مرات المطابقة (hit count). | [3.2.b](03-infrastructure.md#topic-3.2.b) |
| `debug ip ospf adj` | EXEC | يتابع تكوين الـ Adjacency ويكشف أسباب مثل Mismatched hello parameters. | [3.2.b](03-infrastructure.md#topic-3.2.b) |
| `router bgp 65001` | global | ينشئ عملية BGP برقم الـ Autonomous System المحلي. | [3.2.c](03-infrastructure.md#topic-3.2.c) |
| `bgp router-id 192.0.2.1` | router | يثبت BGP Router ID. | [3.2.c](03-infrastructure.md#topic-3.2.c) |
| `bgp log-neighbor-changes` | router | يسجل تغيرات الـ Neighbors في Syslog (ADJCHANGE). | [3.2.c](03-infrastructure.md#topic-3.2.c) |
| `neighbor 198.51.100.1 remote-as 65101` | router | يعرّف Neighbor eBGP (رقم AS مختلف) أو iBGP (الرقم نفسه). | [3.2.c](03-infrastructure.md#topic-3.2.c) |
| `neighbor 198.51.100.1 description ISP-A` | router | وصف نصي للـ Neighbor. | [3.2.c](03-infrastructure.md#topic-3.2.c) |
| `neighbor 198.51.100.1 password CHANGE_ME_LAB_ONLY` | router | يفعّل مصادقة MD5 لـ TCP Session. | [3.2.c](03-infrastructure.md#topic-3.2.c) |
| `neighbor 198.51.100.1 shutdown` | router | يعطل الـ Session إدارياً فتظهر Idle (Admin). | [3.2.c](03-infrastructure.md#topic-3.2.c) |
| `neighbor 198.51.100.1 ebgp-multihop 2` | router | يسمح بـ Session eBGP غير متصلة مباشرة (TTL أكبر من 1). | [3.2.c](03-infrastructure.md#topic-3.2.c) |
| `neighbor 198.51.100.1 disable-connected-check` | router | يسمح بـ Session eBGP بين Loopbacks على اثنين من الـ Routers متجاورين دون رفع TTL. | [3.2.c](03-infrastructure.md#topic-3.2.c) |
| `address-family ipv4 unicast` | router | يدخل عائلة IPv4 في BGP. | [3.2.c](03-infrastructure.md#topic-3.2.c) |
| `neighbor 198.51.100.1 activate` | af | يفعّل الـ Neighbor لتبادل مسارات العائلة. | [3.2.c](03-infrastructure.md#topic-3.2.c) |
| `network 192.0.2.0 mask 255.255.255.0` | af | يعلن الـ Prefix بشرط وجودها بالضبط في الـ Routing Table. | [3.2.c](03-infrastructure.md#topic-3.2.c) |
| `ip route 192.0.2.0 255.255.255.0 Null0` | global | Static Route يضمن وجود الـ Prefix المعلنة في الجدول. | [3.2.c](03-infrastructure.md#topic-3.2.c) |
| `aggregate-address 192.0.2.0 255.255.255.0 summary-only` | af | يعلن ملخصاً ويخفي الـ Prefixes الأدق. | [3.2.c](03-infrastructure.md#topic-3.2.c) |
| `neighbor 198.51.100.5 weight 200` | af | يرفع Weight للمسارات من هذا الـ Neighbor (محلي على الـ Router). | [3.2.c](03-infrastructure.md#topic-3.2.c) |
| `neighbor 198.51.100.5 route-map RM-IN in` | af | يطبق Policy على المسارات المستقبلة. | [3.2.c](03-infrastructure.md#topic-3.2.c) |
| `clear ip bgp 198.51.100.5 soft in` | EXEC | يعيد تطبيق الـ Policies الداخلة دون هدم الـ Session. | [3.2.c](03-infrastructure.md#topic-3.2.c) |
| `show ip bgp summary` | EXEC | حالة الـ Neighbors والـ Prefixes المستقبلة (رقم في State/PfxRcd يعني Established). | [3.2.c](03-infrastructure.md#topic-3.2.c) |
| `show ip bgp` | EXEC | جدول BGP: * صالح، > أفضل، مع Next Hop وMetric وLocPrf وWeight وPath. | [3.2.c](03-infrastructure.md#topic-3.2.c) |
| `show ip bgp 203.0.113.0` | EXEC | كل المسارات لـ Prefix وسبب اختيار الأفضل. | [3.2.c](03-infrastructure.md#topic-3.2.c) |
| `show ip bgp neighbors 198.51.100.1` | EXEC | تفاصيل الـ Neighbor: الحالة وسبب آخر إعادة ضبط (Last reset) والـ Timers. | [3.2.c](03-infrastructure.md#topic-3.2.c) |
| `show ip bgp neighbors 198.51.100.1 advertised-routes` | EXEC | الـ Prefixes المعلنة إلى الـ Neighbor. | [3.2.c](03-infrastructure.md#topic-3.2.c) |
| `show logging \| include BGP` | EXEC | رسائل ADJCHANGE ورسائل أخطاء BGP. | [3.2.c](03-infrastructure.md#topic-3.2.c) |
| `debug ip bgp` | EXEC | يتابع أحداث BGP (استخدمه بحذر وبشرط). | [3.2.c](03-infrastructure.md#topic-3.2.c) |
| `ip access-list extended GUEST-SRC` | global | يطابق حركة PBR (المصدر هنا). | [3.2.d](03-infrastructure.md#topic-3.2.d) |
| `route-map PBR-GUEST permit 10` | global | ينشئ تسلسلاً في خريطة المسار. | [3.2.d](03-infrastructure.md#topic-3.2.d) |
| `match ip address GUEST-SRC` | config-route-map | يطابق بـ ACL. | [3.2.d](03-infrastructure.md#topic-3.2.d) |
| `match length 1000 1500` | config-route-map | يطابق بحجم الـ Packet. | [3.2.d](03-infrastructure.md#topic-3.2.d) |
| `set ip next-hop 203.0.113.1` | config-route-map | يوجه الـ Packets المطابقة إلى Hop تالية متصلة مباشرة. | [3.2.d](03-infrastructure.md#topic-3.2.d) |
| `set ip next-hop verify-availability 203.0.113.1 1 track 1` | config-route-map | يستخدم الـ Next Hop فقط ما دام كائن التتبع Up. | [3.2.d](03-infrastructure.md#topic-3.2.d) |
| `set ip next-hop recursive 10.255.1.1` | config-route-map | Hop تالية غير متصلة تُحل عبر الـ Routing Table. | [3.2.d](03-infrastructure.md#topic-3.2.d) |
| `set ip default next-hop 203.0.113.1` | config-route-map | يُستخدم فقط إذا لم يوجد مسار صريح للوجهة في الجدول. | [3.2.d](03-infrastructure.md#topic-3.2.d) |
| `set interface Null0` | config-route-map | يسقط الـ Packets المطابقة. | [3.2.d](03-infrastructure.md#topic-3.2.d) |
| `ip policy route-map PBR-GUEST` | if | يطبق PBR على الحركة الداخلة إلى الـ Interface. | [3.2.d](03-infrastructure.md#topic-3.2.d) |
| `ip local policy route-map PBR-LOCAL` | global | يطبق PBR على الحركة التي يولدها الـ Router نفسه. | [3.2.d](03-infrastructure.md#topic-3.2.d) |
| `ipv6 policy route-map PBR-V6` | if | PBR لـ IPv6 (مع match ipv6 address وset ipv6 next-hop). | [3.2.d](03-infrastructure.md#topic-3.2.d) |
| `show ip policy` | EXEC | يعرض الـ Interfaces وخرائط PBR المطبقة عليها. | [3.2.d](03-infrastructure.md#topic-3.2.d) |
| `show route-map PBR-GUEST` | EXEC | يعرض الشروط والأفعال وعداد Policy routing matches. | [3.2.d](03-infrastructure.md#topic-3.2.d) |
| `debug ip policy GUEST-SRC` | EXEC | يعرض قرار PBR لكل Packet (policy match أو rejected). | [3.2.d](03-infrastructure.md#topic-3.2.d) |
| `show ip cef 203.0.113.1` | EXEC | يتحقق من قابلية الوصول إلى الـ Next Hop في FIB. | [3.2.d](03-infrastructure.md#topic-3.2.d) |
| `show adjacency` | EXEC | يعرض جدول المجاورة (عناوين الطبقة الثانية للـ Hops). | [3.2.d](03-infrastructure.md#topic-3.2.d) |

### A2.8 الوقت: NTP وPTP

الأقسام المرتبطة: [3.3.a](03-infrastructure.md#topic-3.3.a)

| الأمر أو الاستدعاء | الوضع | الوظيفة | القسم |
|---|---|---|---|
| `ntp server 10.0.99.1 key 1 prefer` | global | يتزامن مع NTP Server بمفتاح مصادقة ويفضله على غيره. | [3.3.a](03-infrastructure.md#topic-3.3.a) |
| `ntp peer 10.0.99.3` | global | علاقة تماثلية مع Peer يتزامن كل منهما مع الآخر. | [3.3.a](03-infrastructure.md#topic-3.3.a) |
| `ntp master 5` | global | يجعل الجهاز مصدراً موثوقاً من ساعته المحلية بطبقة 5 (للمعامل). | [3.3.a](03-infrastructure.md#topic-3.3.a) |
| `ntp authentication-key 1 md5 CHANGE_ME_LAB_ONLY` | global | يعرّف مفتاح مصادقة NTP. | [3.3.a](03-infrastructure.md#topic-3.3.a) |
| `ntp authenticate` | global | يفعّل التحقق من مصادقة NTP. | [3.3.a](03-infrastructure.md#topic-3.3.a) |
| `ntp trusted-key 1` | global | يحدد المفاتيح الموثوقة؛ بدونه لا يتزامن الجهاز مع Server بمفتاح. | [3.3.a](03-infrastructure.md#topic-3.3.a) |
| `ntp source Loopback0` | global | يحدد مصدر NTP Packets. | [3.3.a](03-infrastructure.md#topic-3.3.a) |
| `ntp access-group peer 10` | global | يسمح للعناوين في ACL 10 بالتزامن معنا وبأن نتزامن معها. | [3.3.a](03-infrastructure.md#topic-3.3.a) |
| `ntp access-group serve-only 20` | global | يسمح للعناوين في ACL 20 بطلب الوقت فقط. | [3.3.a](03-infrastructure.md#topic-3.3.a) |
| `ntp update-calendar` | global | يحدث الساعة العتادية من NTP دورياً. | [3.3.a](03-infrastructure.md#topic-3.3.a) |
| `clock timezone AST 3 0` | global | يضبط المنطقة الزمنية وفارقها عن UTC. | [3.3.a](03-infrastructure.md#topic-3.3.a) |
| `service timestamps log datetime msec localtime show-timezone` | global | طوابع زمنية دقيقة مع الـ Area في رسائل السجل. | [3.3.a](03-infrastructure.md#topic-3.3.a) |
| `show ntp associations` | EXEC | يعرض المصادر والطبقة وreach والتأخير والإزاحة والرموز (* + - x ~). | [3.3.a](03-infrastructure.md#topic-3.3.a) |
| `show ntp associations detail` | EXEC | تفاصيل كل مصدر وسبب رفضه. | [3.3.a](03-infrastructure.md#topic-3.3.a) |
| `show ntp status` | EXEC | حالة التزامن والطبقة والمرجع والإزاحة. | [3.3.a](03-infrastructure.md#topic-3.3.a) |
| `debug ntp packets` | EXEC | يعرض NTP Packets المرسلة والمستقبلة (debug ntp validity للمصادقة والتحقق). | [3.3.a](03-infrastructure.md#topic-3.3.a) |
| `ptp mode boundary delay-req` | global | يجعل الـ Switch ساعة حدودية بآلية Delay request-response؛ الأوامر تختلف حسب المنصة. † | [3.3.a](03-infrastructure.md#topic-3.3.a) |
| `ptp priority1 100` | global | يضبط priority1 المستخدمة في BMCA (الأقل أفضل). † | [3.3.a](03-infrastructure.md#topic-3.3.a) |
| `ptp domain 0` | global | يحدد رقم نطاق PTP؛ الساعات في نطاقات مختلفة لا تتزامن. † | [3.3.a](03-infrastructure.md#topic-3.3.a) |
| `show ptp clock` | EXEC | يعرض هوية الساعة المحلية وخصائصها. | [3.3.a](03-infrastructure.md#topic-3.3.a) |
| `show ptp parent` | EXEC | يعرض الساعة الأم والساعة الرئيسية الكبرى. | [3.3.a](03-infrastructure.md#topic-3.3.a) |
| `show ptp port` | EXEC | يعرض حالة كل Port PTP (Master أو Slave أو Passive). | [3.3.a](03-infrastructure.md#topic-3.3.a) |

### A2.9 ترجمة العناوين (NAT وPAT)

الأقسام المرتبطة: [3.3.b](03-infrastructure.md#topic-3.3.b)

| الأمر أو الاستدعاء | الوضع | الوظيفة | القسم |
|---|---|---|---|
| `ip nat inside` | if | يحدد الـ Interface الداخلية. | [3.3.b](03-infrastructure.md#topic-3.3.b) |
| `ip nat outside` | if | يحدد الـ Interface الخارجية. | [3.3.b](03-infrastructure.md#topic-3.3.b) |
| `ip nat inside source static 10.0.10.10 203.0.113.10` | global | NAT ثابت واحد لواحد لنشر Server. | [3.3.b](03-infrastructure.md#topic-3.3.b) |
| `ip nat inside source static tcp 10.0.10.20 443 203.0.113.11 443` | global | PAT ثابت (Port forwarding) لـ Port واحد. | [3.3.b](03-infrastructure.md#topic-3.3.b) |
| `ip nat pool PUB 203.0.113.12 203.0.113.14 netmask 255.255.255.240` | global | يعرّف مجمع عناوين عامة. | [3.3.b](03-infrastructure.md#topic-3.3.b) |
| `ip nat inside source list NAT-USERS pool PUB` | global | NAT ديناميكي من المجمع واحد لواحد. | [3.3.b](03-infrastructure.md#topic-3.3.b) |
| `ip nat inside source list NAT-USERS pool PUB overload` | global | PAT على عناوين المجمع. | [3.3.b](03-infrastructure.md#topic-3.3.b) |
| `ip nat inside source list NAT-USERS interface GigabitEthernet0/2 overload` | global | PAT على عنوان الـ Interface الخارجية (الأكثر شيوعاً). | [3.3.b](03-infrastructure.md#topic-3.3.b) |
| `ip nat outside source static 192.0.2.80 10.99.0.80` | global | يترجم عنوان Host خارجي كما يراه الداخل. | [3.3.b](03-infrastructure.md#topic-3.3.b) |
| `ip nat enable` | if | NAT Virtual Interface (NVI) بلا inside/outside في IOS التقليدي؛ غير مدعوم على منصات IOS XE (ISR 4000 وCatalyst 8000)، فاستخدم ip nat inside/outside. † | [3.3.b](03-infrastructure.md#topic-3.3.b) |
| `ip nat translation tcp-timeout 3600` | global | يغير مدة بقاء ترجمات TCP. | [3.3.b](03-infrastructure.md#topic-3.3.b) |
| `show ip nat translations` | EXEC | جدول الترجمات بالعناوين الأربعة (verbose للتفاصيل). | [3.3.b](03-infrastructure.md#topic-3.3.b) |
| `show ip nat statistics` | EXEC | الـ Interfaces الداخلية والخارجية وHits وMisses والربط الديناميكي. | [3.3.b](03-infrastructure.md#topic-3.3.b) |
| `show access-lists NAT-USERS` | EXEC | يتحقق من مطابقة القائمة لحركة المستخدمين. | [3.3.b](03-infrastructure.md#topic-3.3.b) |
| `debug ip nat` | EXEC | يعرض كل ترجمة لحظياً. | [3.3.b](03-infrastructure.md#topic-3.3.b) |
| `clear ip nat translation *` | EXEC | يمسح الترجمات الديناميكية. | [3.3.b](03-infrastructure.md#topic-3.3.b) |

### A2.10 البث المتعدد (Multicast)

الأقسام المرتبطة: [3.3.d](03-infrastructure.md#topic-3.3.d)

| الأمر أو الاستدعاء | الوضع | الوظيفة | القسم |
|---|---|---|---|
| `ip multicast-routing` | global | يفعّل توجيه الـ Multicast (قد تُضاف distributed على بعض المنصات). † | [3.3.d](03-infrastructure.md#topic-3.3.d) |
| `ip pim sparse-mode` | if | يفعّل PIM-SM وIGMP على الـ Interface. | [3.3.d](03-infrastructure.md#topic-3.3.d) |
| `ip pim rp-address 10.255.255.2` | global | يحدد RP ثابتاً لكل المجموعات. | [3.3.d](03-infrastructure.md#topic-3.3.d) |
| `ip pim ssm default` | global | يفعّل SSM على النطاق 232.0.0.0/8. | [3.3.d](03-infrastructure.md#topic-3.3.d) |
| `ip pim spt-threshold infinity` | global | يمنع التحول إلى شجرة المصدر فتبقى الحركة على الشجرة المشتركة. | [3.3.d](03-infrastructure.md#topic-3.3.d) |
| `ip pim bidir-enable` | global | يفعّل دعم PIM-BIDIR (ثم ip pim rp-address ... bidir). † | [3.3.d](03-infrastructure.md#topic-3.3.d) |
| `ip igmp version 3` | if | يشغل IGMPv3 على الـ Interface (لازم لـ SSM). | [3.3.d](03-infrastructure.md#topic-3.3.d) |
| `ip mroute 10.1.1.0 255.255.255.0 10.0.13.1` | global | Static Route لفحص RPF فقط عند اختلاف المسار الأحادي. | [3.3.d](03-infrastructure.md#topic-3.3.d) |
| `show ip igmp groups` | EXEC | يعرض المجموعات المنضمة على كل Interface وآخر مبلغ. | [3.3.d](03-infrastructure.md#topic-3.3.d) |
| `show ip igmp snooping groups` | EXEC | على الـ Switch: الـ Ports المهتمة بكل مجموعة. | [3.3.d](03-infrastructure.md#topic-3.3.d) |
| `show ip pim neighbor` | EXEC | يعرض PIM Neighbors. | [3.3.d](03-infrastructure.md#topic-3.3.d) |
| `show ip pim interface` | EXEC | يعرض PIM Interfaces والـ DR. | [3.3.d](03-infrastructure.md#topic-3.3.d) |
| `show ip pim rp mapping` | EXEC | يعرض RP لكل نطاق مجموعات ومصدر المعلومة. | [3.3.d](03-infrastructure.md#topic-3.3.d) |
| `show ip mroute 239.1.1.1` | EXEC | يعرض إدخالات (*,G) و(S,G) والـ Interface الداخلة وقائمة الخارجة والأعلام. | [3.3.d](03-infrastructure.md#topic-3.3.d) |
| `show ip mroute count` | EXEC | عدادات الـ Packets لكل إدخال. | [3.3.d](03-infrastructure.md#topic-3.3.d) |
| `show ip rpf 10.1.1.10` | EXEC | يعرض RPF Interface وجارها والمسار الأحادي المستخدم للمصدر. | [3.3.d](03-infrastructure.md#topic-3.3.d) |
| `show ip msdp peer` | EXEC | يعرض MSDP Neighbors. | [3.3.d](03-infrastructure.md#topic-3.3.d) |
| `show ip msdp sa-cache` | EXEC | يعرض المصادر النشطة المتعلمة عبر MSDP. | [3.3.d](03-infrastructure.md#topic-3.3.d) |

### A2.11 التشخيص: ping وtraceroute وdebug الشرطي وSNMP وSyslog

الأقسام المرتبطة: [4.1](04-network-assurance.md#topic-4.1)

| الأمر أو الاستدعاء | الوضع | الوظيفة | القسم |
|---|---|---|---|
| `ping 10.20.0.1 source Loopback0 size 1500 df-bit repeat 3` | EXEC | ping موسع بمصدر وحجم وبت DF لكشف مشكلات MTU (M = تحتاج تجزئة). | [4.1](04-network-assurance.md#topic-4.1) |
| `ping 10.20.0.1 timeout 1` | EXEC | يغير Timeout الرد. | [4.1](04-network-assurance.md#topic-4.1) |
| `traceroute 10.20.0.1 source Loopback0` | EXEC | يكشف الـ Hops حتى الوجهة (!H و!N و!A و* تفسر السبب). | [4.1](04-network-assurance.md#topic-4.1) |
| `tracert 10.20.0.1` | Windows | المقابل على Windows (يستخدم ICMP). | [4.1](04-network-assurance.md#topic-4.1) |
| `logging buffered 128000 debugging` | global | يوجه السجلات والـ debug إلى الذاكرة بحجم كافٍ. | [4.1](04-network-assurance.md#topic-4.1) |
| `no logging console` | global | يوقف إرسال السجلات إلى الـ Console (يحمي المعالج أثناء debug). | [4.1](04-network-assurance.md#topic-4.1) |
| `logging host 10.0.99.50` | global | يرسل السجلات إلى Syslog Server. | [4.1](04-network-assurance.md#topic-4.1) |
| `logging trap notifications` | global | يرسل إلى الـ Server المستويات 0 حتى 5. | [4.1](04-network-assurance.md#topic-4.1) |
| `logging source-interface Loopback0` | global | مصدر ثابت لرسائل Syslog. | [4.1](04-network-assurance.md#topic-4.1) |
| `logging monitor debugging` | global | مستوى السجلات المرسلة إلى VTY Sessions التي فعّلت terminal monitor. | [4.1](04-network-assurance.md#topic-4.1) |
| `service timestamps debug datetime msec` | global | طوابع زمنية دقيقة لرسائل debug. | [4.1](04-network-assurance.md#topic-4.1) |
| `service sequence-numbers` | global | يرقم رسائل السجل. | [4.1](04-network-assurance.md#topic-4.1) |
| `terminal monitor` | EXEC | يعرض السجلات والـ debug في SSH Session الحالية. | [4.1](04-network-assurance.md#topic-4.1) |
| `show logging` | EXEC | يعرض إعداد السجل والذاكرة. | [4.1](04-network-assurance.md#topic-4.1) |
| `show debugging` | EXEC | يعرض أوامر debug المفعلة حالياً. | [4.1](04-network-assurance.md#topic-4.1) |
| `undebug all` | EXEC | يوقف كل debug (no debug all مثله). | [4.1](04-network-assurance.md#topic-4.1) |
| `debug condition interface GigabitEthernet2` | EXEC | يقيد مخرجات debug الداعمة للشروط بـ Interface. | [4.1](04-network-assurance.md#topic-4.1) |
| `debug condition ip 10.0.10.10` | EXEC | يقيد debug بعنوان IP. | [4.1](04-network-assurance.md#topic-4.1) |
| `debug condition username bob` | EXEC | يقيد debug باسم مستخدم (مفيد مع AAA و802.1X). | [4.1](04-network-assurance.md#topic-4.1) |
| `show debug condition` | EXEC | يعرض الشروط المفعلة. | [4.1](04-network-assurance.md#topic-4.1) |
| `debug ip packet 101 detail` | EXEC | يعرض الـ Packets المعالجة برمجياً المطابقة لـ ACL فقط (لا يرى الـ Packets الممررة عتادياً). | [4.1](04-network-assurance.md#topic-4.1) |
| `debug platform condition ipv4 access-list DBG both` | EXEC | شرط IOS XE لتتبع الـ Packets المطابقة لـ ACL في الاتجاهين. | [4.1](04-network-assurance.md#topic-4.1) |
| `debug platform packet-trace packet 64` | EXEC | يحجز تتبع 64 Packet مطابقة. | [4.1](04-network-assurance.md#topic-4.1) |
| `debug platform condition start` | EXEC | يبدأ التتبع الشرطي (debug platform condition stop يوقفه). | [4.1](04-network-assurance.md#topic-4.1) |
| `show platform packet-trace summary` | EXEC | يعرض مصير كل Packet (FWD أو DROP مع السبب مثل Ipv4Acl). | [4.1](04-network-assurance.md#topic-4.1) |
| `clear platform condition all` | EXEC | يمسح الشروط والتتبع بعد الانتهاء. | [4.1](04-network-assurance.md#topic-4.1) |
| `show processes cpu sorted` | EXEC | يعرض استهلاك المعالج لكل عملية (للتأكد من أثر debug). | [4.1](04-network-assurance.md#topic-4.1) |
| `snmp-server view V-ALL iso included` | global | يعرّف View تشمل شجرة MIB كلها. | [4.1](04-network-assurance.md#topic-4.1) |
| `snmp-server group NMS v3 priv read V-ALL access SNMP-NMS` | global | مجموعة SNMPv3 بمصادقة وتشفير ومقيدة بـ ACL. | [4.1](04-network-assurance.md#topic-4.1) |
| `snmp-server user nmsuser NMS v3 auth sha CHANGE_ME_LAB_ONLY priv aes 128 CHANGE_ME_LAB_ONLY` | global | مستخدم SNMPv3 (لا يظهر في running-config). | [4.1](04-network-assurance.md#topic-4.1) |
| `snmp-server enable traps snmp linkdown linkup` | global | يفعّل إشعارات سقوط الـ Link وعودتها. | [4.1](04-network-assurance.md#topic-4.1) |
| `snmp-server host 10.0.99.50 version 3 priv nmsuser` | global | يحدد مستقبل الإشعارات. | [4.1](04-network-assurance.md#topic-4.1) |
| `show snmp user` | EXEC | يعرض مستخدمي SNMPv3 وخوارزمياتهم. | [4.1](04-network-assurance.md#topic-4.1) |
| `show snmp group` | EXEC | يعرض المجموعات ومستوى الأمان والـ Views. | [4.1](04-network-assurance.md#topic-4.1) |
| `show snmp host` | EXEC | يعرض مستقبلي الإشعارات. | [4.1](04-network-assurance.md#topic-4.1) |

### A2.12 Flexible NetFlow

الأقسام المرتبطة: [4.2](04-network-assurance.md#topic-4.2)، [5.4.a](05-security.md#topic-5.4.a)

| الأمر أو الاستدعاء | الوضع | الوظيفة | القسم |
|---|---|---|---|
| `flow record FR-IPV4` | global | ينشئ سجل تدفق مخصص (config-flow-record). | [4.2](04-network-assurance.md#topic-4.2) |
| `match ipv4 source address` | config-flow-record | حقل مفتاحي (وكذلك destination address وprotocol وtos). | [4.2](04-network-assurance.md#topic-4.2) |
| `match transport source-port` | config-flow-record | Port المصدر كحقل مفتاحي (وdestination-port). | [4.2](04-network-assurance.md#topic-4.2) |
| `match interface input` | config-flow-record | Interface الدخول كحقل مفتاحي. | [4.2](04-network-assurance.md#topic-4.2) |
| `match application name` | config-flow-record | اسم التطبيق بـ NBAR2 كحقل مفتاحي؛ يتطلب دعم المنصة. † | [4.2](04-network-assurance.md#topic-4.2) |
| `collect interface output` | config-flow-record | حقل غير مفتاحي يُجمع فقط. | [4.2](04-network-assurance.md#topic-4.2) |
| `collect counter bytes long` | config-flow-record | عداد البايتات (وcounter packets long). | [4.2](04-network-assurance.md#topic-4.2) |
| `collect timestamp absolute first` | config-flow-record | وقت أول Packet (وabsolute last لآخر Packet). | [4.2](04-network-assurance.md#topic-4.2) |
| `flow exporter FE-COL` | global | ينشئ مصدِّراً (config-flow-exporter). | [4.2](04-network-assurance.md#topic-4.2) |
| `destination 10.0.99.50` | config-flow-exporter | عنوان المجمّع. | [4.2](04-network-assurance.md#topic-4.2) |
| `source Loopback0` | config-flow-exporter | مصدر Packets التصدير. | [4.2](04-network-assurance.md#topic-4.2) |
| `transport udp 2055` | config-flow-exporter | UDP Port على المجمّع. | [4.2](04-network-assurance.md#topic-4.2) |
| `export-protocol netflow-v9` | config-flow-exporter | صيغة التصدير (ipfix بديلاً). | [4.2](04-network-assurance.md#topic-4.2) |
| `template data timeout 60` | config-flow-exporter | تكرار إرسال الـ Templates بالثواني. | [4.2](04-network-assurance.md#topic-4.2) |
| `flow monitor FM-IPV4` | global | ينشئ مراقباً (config-flow-monitor). | [4.2](04-network-assurance.md#topic-4.2) |
| `record FR-IPV4` | config-flow-monitor | يربط السجل (أو سجلاً جاهزاً مثل netflow ipv4 original-input). | [4.2](04-network-assurance.md#topic-4.2) |
| `exporter FE-COL` | config-flow-monitor | يربط المصدِّر. | [4.2](04-network-assurance.md#topic-4.2) |
| `cache timeout active 60` | config-flow-monitor | مؤقت التصدير للتدفقات النشطة. | [4.2](04-network-assurance.md#topic-4.2) |
| `cache timeout inactive 15` | config-flow-monitor | مؤقت حذف التدفقات الخاملة. | [4.2](04-network-assurance.md#topic-4.2) |
| `ip flow monitor FM-IPV4 input` | if | يطبق المراقب على الحركة الداخلة (output للخارجة). | [4.2](04-network-assurance.md#topic-4.2) |
| `ipv6 flow monitor FM-IPV6 input` | if | المقابل لـ IPv6. | [4.2](04-network-assurance.md#topic-4.2) |
| `show flow interface GigabitEthernet3.10` | EXEC | يتحقق من المراقبات المطبقة على الـ Interface. | [4.2](04-network-assurance.md#topic-4.2) |
| `show flow monitor FM-IPV4 cache format table` | EXEC | يعرض التدفقات الحالية في جدول. | [4.2](04-network-assurance.md#topic-4.2) |
| `show flow monitor FM-IPV4 statistics` | EXEC | إحصاءات الذاكرة والتدفقات المضافة والمصدرة. | [4.2](04-network-assurance.md#topic-4.2) |
| `show flow exporter FE-COL statistics` | EXEC | الـ Packets المرسلة بنجاح أو الفاشلة إلى المجمّع. | [4.2](04-network-assurance.md#topic-4.2) |
| `show flow exporter FE-COL templates` | EXEC | الـ Templates المرسلة. | [4.2](04-network-assurance.md#topic-4.2) |
| `show flow record FR-IPV4` | EXEC | يعرض حقول السجل. | [4.2](04-network-assurance.md#topic-4.2) |

### A2.13 SPAN وRSPAN وERSPAN والالتقاط المدمج

الأقسام المرتبطة: [4.3](04-network-assurance.md#topic-4.3)

| الأمر أو الاستدعاء | الوضع | الوظيفة | القسم |
|---|---|---|---|
| `monitor session 1 source interface GigabitEthernet0/1 both` | global | مصدر SPAN محلي في الاتجاهين (rx أو tx لاتجاه واحد). | [4.3](04-network-assurance.md#topic-4.3) |
| `monitor session 1 source vlan 20 rx` | global | VLAN كاملة مصدراً (VSPAN). | [4.3](04-network-assurance.md#topic-4.3) |
| `monitor session 1 destination interface GigabitEthernet0/3` | global | Port الوجهة للمحلل (يتوقف عن العمل كـ Port عادي). | [4.3](04-network-assurance.md#topic-4.3) |
| `monitor session 1 destination interface GigabitEthernet0/3 encapsulation replicate` | global | ينسخ الـ Packets بوسومها الأصلية. | [4.3](04-network-assurance.md#topic-4.3) |
| `monitor session 1 filter vlan 10 - 20` | global | يقيد مصدر Trunk بـ VLANs محددة. | [4.3](04-network-assurance.md#topic-4.3) |
| `remote-span` | config-vlan | يجعل VLAN مخصصة لـ RSPAN (على كل Switches المسار). | [4.3](04-network-assurance.md#topic-4.3) |
| `monitor session 2 destination remote vlan 900` | global | على Switch المصدر: يرسل النسخ إلى VLAN الـ RSPAN. | [4.3](04-network-assurance.md#topic-4.3) |
| `monitor session 2 source remote vlan 900` | global | على Switch الوجهة: يستقبل من VLAN الـ RSPAN. | [4.3](04-network-assurance.md#topic-4.3) |
| `monitor session 3 type erspan-source` | global | ينشئ Session مصدر ERSPAN (config-mon-erspan-src). | [4.3](04-network-assurance.md#topic-4.3) |
| `source interface GigabitEthernet1 both` | config-mon-erspan-src | مصدر الـ Session. | [4.3](04-network-assurance.md#topic-4.3) |
| `no shutdown` | config-mon-erspan-src | ERSPAN Sessions معطلة افتراضياً حتى تُفعَّل. | [4.3](04-network-assurance.md#topic-4.3) |
| `destination` | config-mon-erspan-src | يدخل إعداد الوجهة (config-mon-erspan-src-dst). | [4.3](04-network-assurance.md#topic-4.3) |
| `erspan-id 10` | config-mon-erspan-src-dst | رقم الـ Session (يتطابق مع الوجهة). | [4.3](04-network-assurance.md#topic-4.3) |
| `ip address 10.0.99.50` | config-mon-erspan-src-dst | عنوان الوجهة التي تستقبل GRE. | [4.3](04-network-assurance.md#topic-4.3) |
| `origin ip address 10.0.0.1` | config-mon-erspan-src-dst | عنوان مصدر GRE Packets. | [4.3](04-network-assurance.md#topic-4.3) |
| `monitor session 4 type erspan-destination` | global | Session وجهة ERSPAN على جهاز Cisco يفك الـ Encapsulation. † | [4.3](04-network-assurance.md#topic-4.3) |
| `show monitor session 1` | EXEC | يعرض النوع والمصدر والوجهة والحالة (detail للتفاصيل). | [4.3](04-network-assurance.md#topic-4.3) |
| `show vlan remote-span` | EXEC | يعرض VLANs المعرفة لـ RSPAN. | [4.3](04-network-assurance.md#topic-4.3) |
| `monitor capture CAP interface GigabitEthernet1 both` | EXEC | يعرّف التقاطاً مدمجاً (EPC) على IOS XE؛ مع match وbuffer ثم start وstop. † | [4.3](04-network-assurance.md#topic-4.3) |

### A2.14 IP SLA وتتبع الكائنات

الأقسام المرتبطة: [4.4](04-network-assurance.md#topic-4.4)

| الأمر أو الاستدعاء | الوضع | الوظيفة | القسم |
|---|---|---|---|
| `ip sla responder` | global | يفعّل المستجيب على الجهاز البعيد (لازم لـ udp-jitter). | [4.4](04-network-assurance.md#topic-4.4) |
| `ip sla 10` | global | ينشئ عملية IP SLA (config-ip-sla). | [4.4](04-network-assurance.md#topic-4.4) |
| `icmp-echo 192.0.2.1 source-interface GigabitEthernet1` | config-ip-sla | عملية ping دورية من Interface محددة. | [4.4](04-network-assurance.md#topic-4.4) |
| `frequency 10` | config-ip-sla-echo | تكرار العملية بالثواني. | [4.4](04-network-assurance.md#topic-4.4) |
| `timeout 1000` | config-ip-sla-echo | Timeout انتظار الرد بالمللي ثانية. | [4.4](04-network-assurance.md#topic-4.4) |
| `threshold 500` | config-ip-sla-echo | عتبة RTT لتجاوز الحد (يجب ألا تتجاوز timeout). | [4.4](04-network-assurance.md#topic-4.4) |
| `udp-jitter 203.0.113.2 16384 codec g711alaw` | config-ip-sla | عملية ارتجاف تحاكي مكالمة صوتية. | [4.4](04-network-assurance.md#topic-4.4) |
| `tos 184` | config-ip-sla-jitter | يعلّم Packets الاختبار بـ ToS 184 (DSCP EF). | [4.4](04-network-assurance.md#topic-4.4) |
| `ip sla schedule 10 life forever start-time now` | global | يبدأ العملية الآن وإلى الأبد؛ بدونه لا تعمل. | [4.4](04-network-assurance.md#topic-4.4) |
| `track 10 ip sla 10 reachability` | global | كائن تتبع لنجاح العملية (state يتبع رمز العودة). | [4.4](04-network-assurance.md#topic-4.4) |
| `delay down 10 up 30` | config-track | يؤخر تغير الحالة لمنع التأرجح. | [4.4](04-network-assurance.md#topic-4.4) |
| `ip route 0.0.0.0 0.0.0.0 203.0.113.2 name ISP1-PRIMARY track 10` | global | Default Route يُسحب عند سقوط التتبع. | [4.4](04-network-assurance.md#topic-4.4) |
| `ip route 0.0.0.0 0.0.0.0 198.51.100.2 250 name ISP2-FLOATING` | global | مسار احتياطي عائم بـ Administrative Distance 250. | [4.4](04-network-assurance.md#topic-4.4) |
| `ip route 192.0.2.1 255.255.255.255 203.0.113.2 name PIN-SLA-PROBE` | global | Host Route يثبت هدف القياس على الـ Link الأساسية. | [4.4](04-network-assurance.md#topic-4.4) |
| `ip sla reaction-configuration 10 react timeout threshold-type immediate action-type trapOnly` | global | يرسل إشعاراً عند الـ Timeout. † | [4.4](04-network-assurance.md#topic-4.4) |
| `ip sla logging traps` | global | يفعّل رسائل Syslog لتغيرات IP SLA. | [4.4](04-network-assurance.md#topic-4.4) |
| `show ip sla statistics 10` | EXEC | آخر RTT ورمز العودة (OK أو Timeout) والنجاحات والإخفاقات. | [4.4](04-network-assurance.md#topic-4.4) |
| `show ip sla statistics 20 details` | EXEC | تفاصيل udp-jitter (الارتجاف والفقد لكل اتجاه وMOS). | [4.4](04-network-assurance.md#topic-4.4) |
| `show ip sla configuration 10` | EXEC | إعداد العملية والجدولة. | [4.4](04-network-assurance.md#topic-4.4) |
| `show ip sla summary` | EXEC | ملخص كل العمليات. | [4.4](04-network-assurance.md#topic-4.4) |
| `show ip sla responder` | EXEC | حالة المستجيب. | [4.4](04-network-assurance.md#topic-4.4) |
| `show track 10` | EXEC | حالة التتبع وعدد التغيرات والتأخير ومن يستخدمه. | [4.4](04-network-assurance.md#topic-4.4) |
| `show ip route static` | EXEC | يتحقق أي المسارين الافتراضيين في الجدول. | [4.4](04-network-assurance.md#topic-4.4) |
| `show ip static route` | EXEC | يعرض كل الـ Static Routes المعرفة وحالة تتبعها حتى غير المثبتة. | [4.4](04-network-assurance.md#topic-4.4) |
| `debug ip sla trace` | EXEC | يتابع تنفيذ العمليات (debug ip sla error للأخطاء). | [4.4](04-network-assurance.md#topic-4.4) |

### A2.15 Catalyst Center وNETCONF وRESTCONF وYANG

الأقسام المرتبطة: [4.5](04-network-assurance.md#topic-4.5)، [4.6](04-network-assurance.md#topic-4.6)، [6.3](06-automation-and-ai.md#topic-6.3)

| الأمر أو الاستدعاء | الوضع | الوظيفة | القسم |
|---|---|---|---|
| `netconf-yang` | global | يفعّل NETCONF على الـ Port 830 (يتطلب aaa new-model). | [4.6](04-network-assurance.md#topic-4.6) |
| `netconf-yang feature candidate-datastore` | global | يفعّل مخزن candidate. | [4.6](04-network-assurance.md#topic-4.6) |
| `ip http secure-server` | global | يفعّل HTTPS Server الذي يخدم RESTCONF. | [4.6](04-network-assurance.md#topic-4.6) |
| `no ip http server` | global | يعطل HTTP غير المشفر. | [4.6](04-network-assurance.md#topic-4.6) |
| `ip http authentication local` | global | مصادقة HTTPS بقاعدة المستخدمين المحلية (aaa لاستخدام AAA). | [4.6](04-network-assurance.md#topic-4.6) |
| `ip http access-class ipv4 name API-CLIENTS` | global | يقيد HTTPS Clients بـ ACL. | [4.6](04-network-assurance.md#topic-4.6) |
| `netconf-yang ssh ipv4 access-list name API-CLIENTS` | global | يقيد Clients NETCONF (الـ Port 830) بـ ACL. | [4.6](04-network-assurance.md#topic-4.6) |
| `restconf ipv4 access-list name API-CLIENTS` | global | يقيد RESTCONF Clients بـ ACL في الإصدارات الحديثة. † | [4.6](04-network-assurance.md#topic-4.6) |
| `restconf` | global | يفعّل RESTCONF. | [4.6](04-network-assurance.md#topic-4.6) |
| `show netconf-yang status` | EXEC | يعرض تفعيل NETCONF والـ Port والمخزن المرشح. | [4.6](04-network-assurance.md#topic-4.6) |
| `show netconf-yang sessions` | EXEC | الـ Sessions المفتوحة ومستخدموها والأقفال. | [4.6](04-network-assurance.md#topic-4.6) |
| `show netconf-yang datastores` | EXEC | المخازن المتاحة وأقفالها. | [4.6](04-network-assurance.md#topic-4.6) |
| `show netconf-yang statistics` | EXEC | عدادات rpc والأخطاء (مثل in-bad-rpcs وout-rpc-errors). | [4.6](04-network-assurance.md#topic-4.6) |
| `show platform software yang-management process` | EXEC | يتحقق من أن عمليات DMI تعمل (confd وnginx وncsshd وغيرها). | [4.6](04-network-assurance.md#topic-4.6) |
| `show ip http server secure status` | EXEC | حالة HTTPS Server والـ Trustpoint والشيفرات. | [4.6](04-network-assurance.md#topic-4.6) |
| `show running-config \| include restconf` | EXEC | تحقق سريع من التفعيل. | [4.6](04-network-assurance.md#topic-4.6) |
| `show logging \| include DMI` | EXEC | رسائل DMI عند فشل تطبيق إعداد نموذجي. | [4.6](04-network-assurance.md#topic-4.6) |
| `ssh -p 830 netadmin@10.0.99.1 -s netconf` | Linux | يفتح NETCONF Session يدوياً ويعرض رسالة hello والقدرات. | [4.6](04-network-assurance.md#topic-4.6) |
| `curl -s -u netadmin --cacert r1-ca.pem -H "Accept: application/yang-data+json" https://10.0.99.1/restconf/data/ietf-interfaces:interfaces/interface=Loopback0` | Linux | قراءة RESTCONF لـ Interface واحدة بصيغة JSON مع التحقق من الشهادة. | [4.6](04-network-assurance.md#topic-4.6) |
| `curl ... -X PATCH -H "Content-Type: application/yang-data+json" -d '{...}'` | Linux | تعديل جزئي عبر RESTCONF؛ النجاح يعيد 204. | [4.6](04-network-assurance.md#topic-4.6) |
| `curl -s -o /dev/null -w "%{http_code}\n" ...` | Linux | يطبع رمز الحالة فقط للتحقق السريع. | [4.6](04-network-assurance.md#topic-4.6) |
| `GET /.well-known/host-meta` | HTTP | يكشف RESTCONF Root على الجهاز. | [4.6](04-network-assurance.md#topic-4.6) |
| `GET /restconf/data/ietf-interfaces:interfaces` | HTTP | يقرأ الإعداد والحالة لنموذج كامل. | [4.6](04-network-assurance.md#topic-4.6) |
| `GET /restconf/data/ietf-interfaces:interfaces/interface=GigabitEthernet1%2F0%2F1` | HTTP | اسم Interface فيه / يجب ترميزه %2F في URI (مثلاً Port Switch Gi1/0/1). | [4.6](04-network-assurance.md#topic-4.6) |
| `GET /restconf/operations` | HTTP | يعرض عمليات RPC المتاحة. | [4.6](04-network-assurance.md#topic-4.6) |
| `PUT / PATCH / POST / DELETE /restconf/data/...` | HTTP | استبدال كامل، ودمج جزئي، وإنشاء جديد، وحذف. | [4.6](04-network-assurance.md#topic-4.6) |
| `<get> / <get-config> / <edit-config>` | NETCONF RPC | قراءة الإعداد والحالة، وقراءة الإعداد فقط، وتعديله بعمليات merge أو replace أو create أو delete أو remove. | [4.6](04-network-assurance.md#topic-4.6) |
| `<lock> / <unlock> / <commit> / <validate> / <discard-changes>` | NETCONF RPC | إدارة المعاملة على مخزن candidate. | [4.6](04-network-assurance.md#topic-4.6) |
| `<close-session> / <kill-session>` | NETCONF RPC | إغلاق الـ Session الحالية أو إنهاء Session أخرى عالقة. | [4.6](04-network-assurance.md#topic-4.6) |
| `manager.connect(host=..., port=830, username=..., password=..., hostkey_verify=True)` | Python (ncclient) | يفتح NETCONF Session من Python. | [4.6](04-network-assurance.md#topic-4.6) |
| `m.server_capabilities` | Python (ncclient) | يعرض القدرات التي أعلنها الجهاز. | [4.6](04-network-assurance.md#topic-4.6) |
| `pyang -f tree corp-ntp.yang` | Linux | يتحقق من نموذج YANG ويعرضه كشجرة (rw وro و? و* و[key]). | [6.3](06-automation-and-ai.md#topic-6.3) |
| `curl -s -u netops -X POST https://catalyst-center.corp.example.com/dna/system/api/v1/auth/token` | Linux | يطلب رمز Catalyst Center بمصادقة Basic. | [4.5](04-network-assurance.md#topic-4.5) |
| `curl -s -H "X-Auth-Token: $TOKEN" ".../dna/intent/api/v1/network-device?family=Switches and Hubs"` | Linux | يقرأ مخزون الأجهزة مع تصفية. | [4.5](04-network-assurance.md#topic-4.5) |

### A2.16 الوصول إلى الجهاز: الخطوط والمستخدمون وSSH وAAA

الأقسام المرتبطة: [5.1.a](05-security.md#topic-5.1.a)، [5.1.b](05-security.md#topic-5.1.b)

| الأمر أو الاستدعاء | الوضع | الوظيفة | القسم |
|---|---|---|---|
| `hostname R1` | global | اسم الجهاز (لازم لتوليد مفتاح SSH). | [5.1.a](05-security.md#topic-5.1.a) |
| `ip domain name corp.example.com` | global | اسم النطاق (لازم لتوليد مفتاح SSH). | [5.1.a](05-security.md#topic-5.1.a) |
| `crypto key generate rsa modulus 2048 label R1-SSH` | global | يولد زوج مفاتيح RSA لـ SSH. | [5.1.a](05-security.md#topic-5.1.a) |
| `ip ssh version 2` | global | يفرض SSHv2. | [5.1.a](05-security.md#topic-5.1.a) |
| `ip ssh rsa keypair-name R1-SSH` | global | يحدد المفتاح المستخدم لـ SSH. | [5.1.a](05-security.md#topic-5.1.a) |
| `security passwords min-length 12` | global | حد أدنى لطول كلمات المرور الجديدة. | [5.1.a](05-security.md#topic-5.1.a) |
| `enable algorithm-type scrypt secret CHANGE_ME_LAB_ONLY` | global | كلمة مرور enable بتجزئة scrypt (type 9). | [5.1.a](05-security.md#topic-5.1.a) |
| `username netadmin privilege 15 algorithm-type scrypt secret CHANGE_ME_LAB_ONLY` | global | مستخدم محلي بصلاحية 15 وتجزئة قوية. | [5.1.a](05-security.md#topic-5.1.a) |
| `username noc privilege 5 algorithm-type scrypt secret CHANGE_ME_LAB_ONLY` | global | مستخدم بمستوى صلاحية مخصص. | [5.1.a](05-security.md#topic-5.1.a) |
| `privilege exec level 5 show ip interface brief` | global | ينقل أمراً إلى المستوى 5 فيستطيع مستخدمو المستوى 5 تنفيذه. | [5.1.a](05-security.md#topic-5.1.a) |
| `service password-encryption` | global | يخفي كلمات المرور الصريحة بالنوع 7 الضعيف القابل للعكس. | [5.1.a](05-security.md#topic-5.1.a) |
| `login block-for 120 attempts 5 within 60` | global | يوقف الدخول 120 ثانية بعد 5 محاولات فاشلة خلال 60 ثانية. | [5.1.a](05-security.md#topic-5.1.a) |
| `login quiet-mode access-class MGMT-ONLY` | global | يسمح لعناوين الإدارة بالدخول أثناء فترة الإيقاف. | [5.1.a](05-security.md#topic-5.1.a) |
| `login on-failure log` | global | يسجل محاولات الدخول الفاشلة (on-success للناجحة). | [5.1.a](05-security.md#topic-5.1.a) |
| `line con 0` | global | يدخل إعداد خط الـ Console. | [5.1.a](05-security.md#topic-5.1.a) |
| `line vty 0 15` | global | يدخل إعداد خطوط VTY (عددها يختلف حسب المنصة). † | [5.1.a](05-security.md#topic-5.1.a) |
| `login local` | line | يصادق بقاعدة المستخدمين المحلية (بلا AAA). | [5.1.a](05-security.md#topic-5.1.a) |
| `exec-timeout 10 0` | line | يقطع الـ Session الخاملة بعد 10 دقائق. | [5.1.a](05-security.md#topic-5.1.a) |
| `access-class MGMT-ONLY in` | line | يقيد من يفتح VTY Session بـ ACL. | [5.1.a](05-security.md#topic-5.1.a) |
| `transport input ssh` | line | يسمح بـ SSH فقط على الخط. | [5.1.a](05-security.md#topic-5.1.a) |
| `no exec` | line | يمنع EXEC Session على الخط (مثل AUX). | [5.1.a](05-security.md#topic-5.1.a) |
| `show ip ssh` | EXEC | إصدار SSH والـ Timeout وعدد المحاولات. | [5.1.a](05-security.md#topic-5.1.a) |
| `show crypto key mypubkey rsa` | EXEC | يعرض المفاتيح العامة المولدة. | [5.1.a](05-security.md#topic-5.1.a) |
| `show users` | EXEC | الـ Sessions الحالية ومصادرها. | [5.1.a](05-security.md#topic-5.1.a) |
| `show login` | EXEC | حالة حماية الدخول (show login failures للمحاولات الفاشلة). | [5.1.a](05-security.md#topic-5.1.a) |
| `show privilege` | EXEC | مستوى صلاحية الـ Session الحالية. | [5.1.a](05-security.md#topic-5.1.a) |
| `show line` | EXEC | حالة الخطوط. | [5.1.a](05-security.md#topic-5.1.a) |
| `clear line vty 2` | EXEC | يقطع VTY Session عالقة. | [5.1.a](05-security.md#topic-5.1.a) |
| `aaa new-model` | global | يفعّل AAA؛ بعده تُطبق القوائم default فوراً على كل الخطوط. | [5.1.b](05-security.md#topic-5.1.b) |
| `tacacs server TAC1` | global | يعرّف Server TACACS+ (config-server-tacacs). | [5.1.b](05-security.md#topic-5.1.b) |
| `address ipv4 10.0.100.20` | config-server-tacacs | عنوان الـ Server. | [5.1.b](05-security.md#topic-5.1.b) |
| `key CHANGE_ME_LAB_ONLY` | config-server-tacacs | المفتاح المشترك مع الـ Server. | [5.1.b](05-security.md#topic-5.1.b) |
| `timeout 5` | config-server-tacacs | Timeout الرد بالثواني. | [5.1.b](05-security.md#topic-5.1.b) |
| `aaa group server tacacs+ TAC-GRP` | global | مجموعة Servers TACACS+ (server name TAC1). | [5.1.b](05-security.md#topic-5.1.b) |
| `ip tacacs source-interface Loopback0` | config-sg-tacacs+ | مصدر ثابت لـ Packets TACACS+ يطابق تعريف الجهاز على الـ Server. | [5.1.b](05-security.md#topic-5.1.b) |
| `aaa authentication login VTY-AUTH group TAC-GRP local` | global | قائمة مصادقة: الـ Server ثم المحلي إذا لم يرد. | [5.1.b](05-security.md#topic-5.1.b) |
| `aaa authentication login CONSOLE local` | global | قائمة للـ Console بالمحلي فقط (مسار نجاة). | [5.1.b](05-security.md#topic-5.1.b) |
| `aaa authorization exec VTY-AUTH group TAC-GRP local if-authenticated` | global | تفويض EXEC Session ومستوى الصلاحية من الـ Server. | [5.1.b](05-security.md#topic-5.1.b) |
| `aaa authorization commands 15 VTY-AUTH group TAC-GRP local if-authenticated` | global | تفويض كل أمر من المستوى 15. | [5.1.b](05-security.md#topic-5.1.b) |
| `aaa accounting exec VTY-ACCT start-stop group TAC-GRP` | global | محاسبة بداية الـ Sessions ونهايتها. | [5.1.b](05-security.md#topic-5.1.b) |
| `aaa accounting commands 15 VTY-ACCT start-stop group TAC-GRP` | global | تسجيل كل أمر من المستوى 15. | [5.1.b](05-security.md#topic-5.1.b) |
| `login authentication VTY-AUTH` | line | يربط الخط بقائمة مصادقة مسماة. | [5.1.b](05-security.md#topic-5.1.b) |
| `authorization exec VTY-AUTH` | line | يربط الخط بقائمة تفويض EXEC. | [5.1.b](05-security.md#topic-5.1.b) |
| `authorization commands 15 VTY-AUTH` | line | يربط الخط بقائمة تفويض الأوامر. | [5.1.b](05-security.md#topic-5.1.b) |
| `accounting commands 15 VTY-ACCT` | line | يربط الخط بقائمة محاسبة الأوامر (وaccounting exec). | [5.1.b](05-security.md#topic-5.1.b) |
| `ip radius source-interface Loopback0` | global | مصدر ثابت لـ RADIUS Packets. | [5.1.b](05-security.md#topic-5.1.b) |
| `show tacacs` | EXEC | إحصاءات Server TACACS+ والـ Packets المرسلة والمستقبلة. | [5.1.b](05-security.md#topic-5.1.b) |
| `show aaa servers` | EXEC | حالة الـ Servers (UP أو DEAD) والإحصاءات. | [5.1.b](05-security.md#topic-5.1.b) |
| `test aaa group TAC-GRP netadmin CHANGE_ME_LAB_ONLY legacy` | EXEC | يختبر المصادقة مع الـ Server دون تسجيل دخول. | [5.1.b](05-security.md#topic-5.1.b) |
| `debug aaa authentication` | EXEC | يتابع قرارات المصادقة (وdebug aaa authorization). | [5.1.b](05-security.md#topic-5.1.b) |
| `debug tacacs` | EXEC | يتابع حوار TACACS+ (debug radius لـ RADIUS). | [5.1.b](05-security.md#topic-5.1.b) |

### A2.17 قوائم التحكم بالوصول وحماية مستوى التحكم (ACL وCoPP)

الأقسام المرتبطة: [5.2.a](05-security.md#topic-5.2.a)، [5.2.b](05-security.md#topic-5.2.b)

| الأمر أو الاستدعاء | الوضع | الوظيفة | القسم |
|---|---|---|---|
| `ip access-list extended IACL-IN` | global | ينشئ ACL موسعة مسماة (config-ext-nacl). | [5.2.a](05-security.md#topic-5.2.a) |
| `ip access-list standard MGMT-ONLY` | global | ينشئ ACL قياسية مسماة بالمصدر فقط (config-std-nacl). | [5.1.a](05-security.md#topic-5.1.a) |
| `10 deny ip object-group BOGONS any log` | config-ext-nacl | قاعدة مرقمة تستخدم مجموعة عناوين وتسجل المطابقات. | [5.2.a](05-security.md#topic-5.2.a) |
| `20 permit tcp host 203.0.113.1 host 203.0.113.2 eq bgp` | config-ext-nacl | يسمح بـ BGP Session من الـ Neighbor (والقاعدة العكسية eq bgp على المصدر). | [5.2.a](05-security.md#topic-5.2.a) |
| `permit icmp any host 203.0.113.2 echo-reply` | config-ext-nacl | يسمح بأنواع ICMP محددة (unreachable وtime-exceeded وpacket-too-big ضرورية لـ PMTUD). | [5.2.a](05-security.md#topic-5.2.a) |
| `permit tcp any any established` | config-ext-nacl | يسمح بـ TCP Packets التي تحمل ACK أو RST فقط. | [5.2.a](05-security.md#topic-5.2.a) |
| `deny ip any any log-input` | config-ext-nacl | يرفض ويسجل مع Interface الدخول وMAC المصدر. | [5.2.a](05-security.md#topic-5.2.a) |
| `object-group network BOGONS` | global | مجموعة عناوين مسماة (config-network-group). | [5.2.a](05-security.md#topic-5.2.a) |
| `object-group service MGMT-PORTS` | global | مجموعة خدمات (Ports وبروتوكولات) مسماة. | [5.2.a](05-security.md#topic-5.2.a) |
| `time-range WORK-HOURS` | global | يعرّف فترة زمنية لاستخدامها في ACL. | [5.2.a](05-security.md#topic-5.2.a) |
| `ip access-group IACL-IN in` | if | يطبق ACL على الـ Interface باتجاه الدخول (RACL). | [5.2.a](05-security.md#topic-5.2.a) |
| `ipv6 traffic-filter V6-IN in` | if | يطبق ACL لـ IPv6 على الـ Interface. | [5.2.a](05-security.md#topic-5.2.a) |
| `ip access-list resequence IACL-IN 10 10` | global | يعيد ترقيم القواعد لإفساح مكان لقواعد جديدة. | [5.2.a](05-security.md#topic-5.2.a) |
| `ip access-list logging interval 10` | global | يحد معدل توليد رسائل السجل لقواعد log. | [5.2.a](05-security.md#topic-5.2.a) |
| `vlan access-map VLAN30-MAP 10` | global | ينشئ تسلسلاً في خريطة VACL (config-access-map). | [5.2.a](05-security.md#topic-5.2.a) |
| `match ip address CAM-TO-CAM` | config-access-map | يطابق بـ ACL. | [5.2.a](05-security.md#topic-5.2.a) |
| `action drop` | config-access-map | يسقط الحركة المطابقة (action forward للـ Forwarding). | [5.2.a](05-security.md#topic-5.2.a) |
| `vlan filter VLAN30-MAP vlan-list 30` | global | يطبق VACL على VLAN. | [5.2.a](05-security.md#topic-5.2.a) |
| `show ip access-lists IACL-IN` | EXEC | القواعد وعدد المطابقات لكل منها. | [5.2.a](05-security.md#topic-5.2.a) |
| `show ip interface GigabitEthernet0/0/0` | EXEC | يتحقق من ACL المطبقة في كل اتجاه. | [5.2.a](05-security.md#topic-5.2.a) |
| `show vlan access-map VLAN30-MAP` | EXEC | يعرض تسلسلات VACL. | [5.2.a](05-security.md#topic-5.2.a) |
| `show vlan filter` | EXEC | يعرض الـ VLANs التي تطبق عليها كل خريطة. | [5.2.a](05-security.md#topic-5.2.a) |
| `clear ip access-list counters` | EXEC | يصفر العدادات قبل الاختبار. | [5.2.a](05-security.md#topic-5.2.a) |
| `class-map match-all COPP-MGMT` | global | صنف CoPP يطابق ACL الإدارة. | [5.2.b](05-security.md#topic-5.2.b) |
| `police 256000 conform-action transmit exceed-action drop` | config-pmap-c | يحدد معدل الصنف إلى 256 kbps ويسقط الزائد. | [5.2.b](05-security.md#topic-5.2.b) |
| `drop` | config-pmap-c | يسقط كل حركة الصنف (للحركة غير المرغوبة مثل Telnet). | [5.2.b](05-security.md#topic-5.2.b) |
| `control-plane` | global | يدخل الـ Interface المنطقية للـ Control Plane (config-cp). | [5.2.b](05-security.md#topic-5.2.b) |
| `service-policy input COPP-POLICY` | config-cp | يطبق Policy CoPP على الحركة الموجهة إلى المعالج. | [5.2.b](05-security.md#topic-5.2.b) |
| `control-plane host` | global | Interface فرعية في CPPr للحركة الموجهة إلى الجهاز نفسه. † | [5.2.b](05-security.md#topic-5.2.b) |
| `show policy-map control-plane` | EXEC | عدادات المطابقة والإسقاط لكل صنف CoPP. | [5.2.b](05-security.md#topic-5.2.b) |
| `show policy-map control-plane input class COPP-ICMP` | EXEC | يعرض صنفاً واحداً. | [5.2.b](05-security.md#topic-5.2.b) |
| `show processes cpu history` | EXEC | رسم استهلاك المعالج للتحقق من أثر CoPP. | [5.2.b](05-security.md#topic-5.2.b) |
| `show platform hardware fed switch active qos queue stats internal cpu policer` | EXEC | على Catalyst 9000: عدادات المحددات العتادية للـ Policy system-cpp-policy. † | [5.2.b](05-security.md#topic-5.2.b) |

### A2.18 802.1X وMAB وTrustSec وMACsec

الأقسام المرتبطة: [5.4.a](05-security.md#topic-5.4.a)، [5.4.b](05-security.md#topic-5.4.b)، [5.4.d](05-security.md#topic-5.4.d)

| الأمر أو الاستدعاء | الوضع | الوظيفة | القسم |
|---|---|---|---|
| `radius server ISE1` | global | يعرّف Server RADIUS (config-radius-server). | [5.4.b](05-security.md#topic-5.4.b) |
| `address ipv4 10.0.100.30 auth-port 1812 acct-port 1813` | config-radius-server | عنوان الـ Server ومنافذه. | [5.4.b](05-security.md#topic-5.4.b) |
| `key CHANGE_ME_LAB_ONLY` | config-radius-server | المفتاح المشترك مع ISE. | [5.4.b](05-security.md#topic-5.4.b) |
| `aaa group server radius ISE-GRP` | global | مجموعة Servers RADIUS (server name ISE1). | [5.4.b](05-security.md#topic-5.4.b) |
| `aaa authentication dot1x default group ISE-GRP` | global | مصادقة 802.1X عبر المجموعة. | [5.4.b](05-security.md#topic-5.4.b) |
| `aaa authorization network default group ISE-GRP` | global | تفويض الشبكة (VLAN وdACL وSGT) من ISE. | [5.4.b](05-security.md#topic-5.4.b) |
| `aaa accounting dot1x default start-stop group ISE-GRP` | global | محاسبة Sessions 802.1X. | [5.4.b](05-security.md#topic-5.4.b) |
| `aaa server radius dynamic-author` | global | يقبل رسائل CoA من ISE (client ... server-key CHANGE_ME_LAB_ONLY). | [5.4.b](05-security.md#topic-5.4.b) |
| `dot1x system-auth-control` | global | يفعّل 802.1X عامة على الـ Switch. | [5.4.b](05-security.md#topic-5.4.b) |
| `authentication host-mode multi-auth` | if | يسمح بعدة أجهزة كل منها يصادق منفرداً (أو single-host أو multi-host أو multi-domain). | [5.4.b](05-security.md#topic-5.4.b) |
| `authentication order dot1x mab` | if | يجرب 802.1X ثم MAB. | [5.4.b](05-security.md#topic-5.4.b) |
| `authentication priority dot1x mab` | if | يفضل 802.1X إذا بدأ لاحقاً بعد نجاح MAB. | [5.4.b](05-security.md#topic-5.4.b) |
| `authentication port-control auto` | if | يفعّل التحكم بالـ Port (بدونه لا مصادقة). | [5.4.b](05-security.md#topic-5.4.b) |
| `authentication open` | if | وضع Monitor: يمرر الحركة حتى مع فشل المصادقة. | [5.4.b](05-security.md#topic-5.4.b) |
| `mab` | if | يفعّل MAC Authentication Bypass. | [5.4.b](05-security.md#topic-5.4.b) |
| `dot1x pae authenticator` | if | يجعل الـ Port Authenticator. | [5.4.b](05-security.md#topic-5.4.b) |
| `dot1x timeout tx-period 10` | if | فترة إعادة طلب الهوية (تؤثر في سرعة الانتقال إلى MAB). | [5.4.b](05-security.md#topic-5.4.b) |
| `authentication convert-to new-style` | EXEC | يحول الإعداد إلى نمط IBNS 2.0 (access-session وpolicy-map type control subscriber)؛ لا رجعة سهلة. † | [5.4.b](05-security.md#topic-5.4.b) |
| `show authentication sessions interface GigabitEthernet1/0/10 details` | EXEC | الـ Session: المستخدم والطريقة والحالة وVLAN وSGT وdACL. | [5.4.b](05-security.md#topic-5.4.b) |
| `show access-session` | EXEC | المقابل في النمط الجديد. | [5.4.b](05-security.md#topic-5.4.b) |
| `test aaa group ISE-GRP netadmin CHANGE_ME_LAB_ONLY new-code` | EXEC | اختبار مصادقة RADIUS من الـ Switch. | [5.4.b](05-security.md#topic-5.4.b) |
| `debug dot1x all` | EXEC | يتابع حوار 802.1X (debug radius authentication لجانب RADIUS). | [5.4.b](05-security.md#topic-5.4.b) |
| `key chain MKA-KC macsec` | global | سلسلة مفاتيح لـ MKA PSK (config-keychain-macsec). | [5.4.d](05-security.md#topic-5.4.d) |
| `key 01` | config-keychain-macsec | رقم المفتاح وهو CKN (أرقام سداسية عشرية). | [5.4.d](05-security.md#topic-5.4.d) |
| `cryptographic-algorithm aes-128-cmac` | config-keychain-macsec-key | خوارزمية المفتاح. | [5.4.d](05-security.md#topic-5.4.d) |
| `key-string CHANGE_ME_LAB_ONLY` | config-keychain-macsec-key | قيمة المفتاح (CAK)؛ في الإنتاج قيمة سداسية عشرية بطول الخوارزمية. | [5.4.d](05-security.md#topic-5.4.d) |
| `mka policy MKA-POL` | global | Policy MKA (config-mka-policy). | [5.4.d](05-security.md#topic-5.4.d) |
| `macsec-cipher-suite gcm-aes-128` | config-mka-policy | شيفرة MACsec. | [5.4.d](05-security.md#topic-5.4.d) |
| `macsec network-link` | if | يفعّل MACsec على Link بين اثنين من الـ Switches. | [5.4.d](05-security.md#topic-5.4.d) |
| `mka policy MKA-POL` | if | يربط MKA Policy بالـ Interface. | [5.4.d](05-security.md#topic-5.4.d) |
| `mka pre-shared-key key-chain MKA-KC` | if | يستخدم سلسلة المفاتيح لـ MKA PSK. | [5.4.d](05-security.md#topic-5.4.d) |
| `show mka sessions` | EXEC | MKA Sessions وحالتها (Secured) والـ CKN. | [5.4.d](05-security.md#topic-5.4.d) |
| `show mka sessions interface Te1/1/1 detail` | EXEC | تفاصيل Session واحدة. | [5.4.d](05-security.md#topic-5.4.d) |
| `show macsec summary` | EXEC | الـ Interfaces وقنوات الإرسال والاستقبال الآمنة. | [5.4.d](05-security.md#topic-5.4.d) |
| `show macsec interface Te1/1/1` | EXEC | تفاصيل MACsec وعدادات الـ Packets المشفرة. | [5.4.d](05-security.md#topic-5.4.d) |
| `cts role-based enforcement` | global | يفعّل فرض SGACL على الجهاز. | [5.4.d](05-security.md#topic-5.4.d) |
| `cts role-based sgt-map 10.50.0.10 sgt 20` | global | ربط ثابت لعنوان IP بـ SGT. | [5.4.d](05-security.md#topic-5.4.d) |
| `ip access-list role-based CONTRACTOR-TO-FIN` | global | ينشئ SGACL محلية (config-rb-acl). | [5.4.d](05-security.md#topic-5.4.d) |
| `cts role-based permissions from 15 to 20 CONTRACTOR-TO-FIN` | global | يطبق SGACL من SGT 15 إلى SGT 20. | [5.4.d](05-security.md#topic-5.4.d) |
| `cts sxp enable` | global | يفعّل SXP. | [5.4.d](05-security.md#topic-5.4.d) |
| `cts sxp default password CHANGE_ME_LAB_ONLY` | global | كلمة مرور SXP الافتراضية. | [5.4.d](05-security.md#topic-5.4.d) |
| `cts sxp connection peer 10.0.1.2 source 10.0.1.1 password default mode peer speaker` | global | SXP Session يكون فيها الـ Peer Speaker والجهاز المحلي Listener. | [5.4.d](05-security.md#topic-5.4.d) |
| `cts manual` | if | Tag مضمن بإعداد يدوي على الـ Link (cts dot1x للتفاوض عبر 802.1X). † | [5.4.d](05-security.md#topic-5.4.d) |
| `flow exporter EXP-SNA` | global | مصدِّر NetFlow نحو Secure Network Analytics (destination وsource وtransport udp 2055). | [5.4.a](05-security.md#topic-5.4.a) |
| `record netflow ipv4 original-input` | config-flow-monitor | سجل جاهز للتحليل السلوكي. | [5.4.a](05-security.md#topic-5.4.a) |

### A2.19 Embedded Event Manager

الأقسام المرتبطة: [6.6](06-automation-and-ai.md#topic-6.6)

| الأمر أو الاستدعاء | الوضع | الوظيفة | القسم |
|---|---|---|---|
| `event manager applet OSPF-DOWN-EVIDENCE` | global | ينشئ Applet (config-applet). | [6.6](06-automation-and-ai.md#topic-6.6) |
| `event syslog pattern "%OSPF-5-ADJCHG:.*FULL to DOWN" maxrun 60` | config-applet | يُطلق عند رسالة Syslog مطابقة للتعبير النمطي، مع زيادة maxrun. | [6.6](06-automation-and-ai.md#topic-6.6) |
| `event syslog pattern "<regex>" occurs 3 period 60` | config-applet | يُطلق عند تكرار الرسالة 3 مرات خلال 60 ثانية. | [6.6](06-automation-and-ai.md#topic-6.6) |
| `event timer cron cron-entry "30 1 * * *"` | config-applet | يُطلق يومياً 01:30 بصيغة cron. | [6.6](06-automation-and-ai.md#topic-6.6) |
| `event timer watchdog time 300` | config-applet | يُطلق كل 300 ثانية (countdown لمرة واحدة، absolute لوقت محدد). | [6.6](06-automation-and-ai.md#topic-6.6) |
| `event track 10 state down` | config-applet | يُطلق عند سقوط كائن التتبع (state up للعودة). | [6.6](06-automation-and-ai.md#topic-6.6) |
| `event cli pattern "^(write erase\|erase startup-config)" sync yes` | config-applet | يعترض أمر CLI قبل تنفيذه؛ مع sync yes يقرر _exit_status تنفيذه أو منعه. | [6.6](06-automation-and-ai.md#topic-6.6) |
| `event interface name GigabitEthernet1 parameter input_errors entry-op ge entry-val 100 entry-val-is-increment true poll-interval 60` | config-applet | يُطلق عندما يزداد عداد الـ Interface بمقدار 100 أو أكثر بين فحصين (entry-val-is-increment true). † | [6.6](06-automation-and-ai.md#topic-6.6) |
| `event snmp oid 1.3.6.1.4.1.9.9.109.1.1.1.1.5.1 get-type exact entry-op ge entry-val 80 poll-interval 60` | config-applet | يُطلق عند تجاوز قيمة OID (هنا حمل المعالج). † | [6.6](06-automation-and-ai.md#topic-6.6) |
| `event none` | config-applet | لا حدث تلقائي؛ يُشغَّل يدوياً بـ event manager run. | [6.6](06-automation-and-ai.md#topic-6.6) |
| `action 1.0 cli command "enable"` | config-applet | أول فعل لأي Applet ينفذ أوامر show أو إعداد. | [6.6](06-automation-and-ai.md#topic-6.6) |
| `action 2.0 cli command "show clock \| append flash:ospf-evidence.txt"` | config-applet | يلحق مخرجات أمر بملف في flash. | [6.6](06-automation-and-ai.md#topic-6.6) |
| `action 2.0 cli command "configure terminal"` | config-applet | يدخل وضع الإعداد لتنفيذ تغيير. | [6.6](06-automation-and-ai.md#topic-6.6) |
| `action 3.0 syslog priority critical msg "EEM: ISP1 lost"` | config-applet | يولد رسالة Syslog بمستوى محدد. | [6.6](06-automation-and-ai.md#topic-6.6) |
| `action 4.0 mail server 10.0.99.25 to noc@corp.example.com from r1@corp.example.com subject "EEM" body "$_syslog_msg"` | config-applet | يرسل بريداً بنتيجة الحدث. | [6.6](06-automation-and-ai.md#topic-6.6) |
| `action 2.0 set _exit_status "0"` | config-applet | مع sync yes: يمنع تنفيذ الأمر المعترَض (1 يسمح به). | [6.6](06-automation-and-ai.md#topic-6.6) |
| `action 5.0 wait 10` | config-applet | ينتظر 10 ثوانٍ قبل الفعل التالي. | [6.6](06-automation-and-ai.md#topic-6.6) |
| `action 6.0 if $_cli_result eq "..."` | config-applet | منطق شرطي داخل Applet (مع else وend وforeach وregexp). | [6.6](06-automation-and-ai.md#topic-6.6) |
| `event manager session cli username netadmin` | global | يحدد المستخدم الذي تُنفذ به أوامر CLI في EEM (مهم مع تفويض AAA للأوامر). | [6.6](06-automation-and-ai.md#topic-6.6) |
| `event manager run NIGHTLY-BACKUP` | EXEC | يشغل Applet يدوياً (خاصة مع event none). | [6.6](06-automation-and-ai.md#topic-6.6) |
| `show event manager policy registered` | EXEC | الـ Policies المسجلة ونوع حدثها. | [6.6](06-automation-and-ai.md#topic-6.6) |
| `show event manager history events` | EXEC | سجل التنفيذ ونتيجته. | [6.6](06-automation-and-ai.md#topic-6.6) |
| `show event manager version` | EXEC | إصدار EEM المدعوم. | [6.6](06-automation-and-ai.md#topic-6.6) |
| `debug event manager action cli` | EXEC | يعرض ما ينفذه Applet من أوامر وردودها. | [6.6](06-automation-and-ai.md#topic-6.6) |

### A2.20 واجهات REST: Catalyst Center وSD-WAN Manager وأكواد الحالة

الأقسام المرتبطة: [5.3](05-security.md#topic-5.3)، [6.4](06-automation-and-ai.md#topic-6.4)، [6.5](06-automation-and-ai.md#topic-6.5)

| الأمر أو الاستدعاء | الوضع | الوظيفة | القسم |
|---|---|---|---|
| `POST /dna/system/api/v1/auth/token` | HTTP (Catalyst Center) | يطلب رمزاً بمصادقة Basic؛ الرد {"Token": "..."}. | [6.4](06-automation-and-ai.md#topic-6.4) |
| `GET /dna/intent/api/v1/network-device?offset=1&limit=500` | HTTP (Catalyst Center) | قائمة الأجهزة مع Header X-Auth-Token وترقيم الصفحات. | [6.4](06-automation-and-ai.md#topic-6.4) |
| `GET /dna/intent/api/v1/task/{taskId}` | HTTP (Catalyst Center) | يستعلم عن مهمة غير متزامنة (isError وprogress وfailureReason). | [6.5](06-automation-and-ai.md#topic-6.5) |
| `GET /dna/intent/api/v1/file/{fileId}` | HTTP (Catalyst Center) | يجلب ملف نتيجة (مثل مخرجات Command runner). | [6.4](06-automation-and-ai.md#topic-6.4) |
| `POST /j_security_check` | HTTP (SD-WAN Manager) | تسجيل دخول بنموذج (j_username وj_password) يعيد كوكي JSESSIONID. | [6.4](06-automation-and-ai.md#topic-6.4) |
| `GET /dataservice/client/token` | HTTP (SD-WAN Manager) | يجلب رمز XSRF لعمليات الكتابة. | [6.4](06-automation-and-ai.md#topic-6.4) |
| `GET /dataservice/device` | HTTP (SD-WAN Manager) | قائمة الأجهزة؛ الرد {"header": ..., "data": [...]}. | [6.4](06-automation-and-ai.md#topic-6.4) |
| `/apidocs` | HTTP | توثيق الـ Interfaces التفاعلي على Manager أو Catalyst Center. † | [6.4](06-automation-and-ai.md#topic-6.4) |
| `requests.post(url, auth=(user, pw), verify=CA_BUNDLE, timeout=(5, 30))` | Python | طلب رمز مع التحقق من الشهادة وTimeout اتصال وقراءة. | [5.3](05-security.md#topic-5.3) |
| `requests.get(url, headers={"X-Auth-Token": token}, params={"offset": 1, "limit": 100})` | Python | طلب مع Header الرمز ومعاملات الصفحات. | [5.3](05-security.md#topic-5.3) |
| `resp.raise_for_status()` | Python | يرفع استثناء لأي رمز 4xx أو 5xx. | [5.3](05-security.md#topic-5.3) |
| `resp.status_code / resp.json() / resp.text / resp.headers.get("Retry-After")` | Python | قراءة رمز الحالة والجسم والـ Headers. | [6.5](06-automation-and-ai.md#topic-6.5) |
| `requests.Session()` | Python | Session تحفظ الكوكيز (JSESSIONID) والـ Headers بين الطلبات. | [6.4](06-automation-and-ai.md#topic-6.4) |
| `s.headers.update({"X-XSRF-TOKEN": token.text})` | Python | يضيف رمز XSRF إلى كل طلبات الـ Session. | [6.4](06-automation-and-ai.md#topic-6.4) |
| `os.environ["CC_PASSWORD"] / getpass.getpass()` | Python | قراءة الأسرار من البيئة أو بإدخال مخفي بدلاً من كتابتها في الكود. | [5.3](05-security.md#topic-5.3) |
| `ip http secure-trustpoint CORP-CA-TP` | global | يربط HTTPS Server على الجهاز بشهادة من جهة الإصدار الداخلية. | [5.3](05-security.md#topic-5.3) |
| `ip http authentication aaa` | global | مصادقة HTTPS/RESTCONF عبر AAA. | [5.3](05-security.md#topic-5.3) |
| `show ip http server status` | EXEC | حالة Server HTTP/HTTPS والإعدادات. | [5.3](05-security.md#topic-5.3) |

### A2.21 Python وJSON

الأقسام المرتبطة: [6.1](06-automation-and-ai.md#topic-6.1)، [6.2](06-automation-and-ai.md#topic-6.2)

| الأمر أو الاستدعاء | الوضع | الوظيفة | القسم |
|---|---|---|---|
| `python3 check_intf.py interfaces.json` | Linux | يشغل Script مع معامل يصل إليه عبر sys.argv[1]. | [6.1](06-automation-and-ai.md#topic-6.1) |
| `python3 -m venv .venv` | Linux | ينشئ بيئة Python معزولة. | [6.1](06-automation-and-ai.md#topic-6.1) |
| `pip install requests netmiko ncclient` | Linux | يثبت المكتبات داخل البيئة. | [6.1](06-automation-and-ai.md#topic-6.1) |
| `python3 -m py_compile script.py` | Linux | يتحقق من صحة الصياغة دون تشغيل. | [6.1](06-automation-and-ai.md#topic-6.1) |
| `import json / import sys` | Python | استيراد وحدات المكتبة القياسية. | [6.1](06-automation-and-ai.md#topic-6.1) |
| `from netmiko import ConnectHandler` | Python | استيراد اسم محدد من مكتبة. | [6.1](06-automation-and-ai.md#topic-6.1) |
| `with open(path, encoding="utf-8") as f:` | Python | يفتح ملفاً ويغلقه تلقائياً. | [6.1](06-automation-and-ai.md#topic-6.1) |
| `try: ... except FileNotFoundError: ...` | Python | يلتقط خطأ محدداً دون إيقاف الـ Script. | [6.1](06-automation-and-ai.md#topic-6.1) |
| `for intf in interfaces:` | Python | Loop على عناصر قائمة. | [6.1](06-automation-and-ai.md#topic-6.1) |
| `for key, value in d.items():` | Python | Loop على أزواج القاموس. | [6.1](06-automation-and-ai.md#topic-6.1) |
| `intf.get("description", "none")` | Python | قراءة مفتاح مع قيمة بديلة بدلاً من KeyError. | [6.1](06-automation-and-ai.md#topic-6.1) |
| `data["interfaces"][0]["name"]` | Python | الوصول المتداخل: قاموس ثم أول عنصر في قائمة ثم مفتاح. | [6.1](06-automation-and-ai.md#topic-6.1) |
| `if __name__ == "__main__":` | Python | ينفذ main فقط عند تشغيل الملف مباشرة لا عند استيراده. | [6.1](06-automation-and-ai.md#topic-6.1) |
| `sys.exit(main())` | Python | ينهي الـ Script برمز خروج (0 نجاح). | [6.1](06-automation-and-ai.md#topic-6.1) |
| `print(type(data)) / len(x)` | Python | يكشف نوع الكائن وطوله أثناء استكشاف الأخطاء. | [6.1](06-automation-and-ai.md#topic-6.1) |
| `json.load(f) / json.loads(text)` | Python | JSON إلى كائنات Python من ملف أو نص. | [6.2](06-automation-and-ai.md#topic-6.2) |
| `json.dump(obj, f) / json.dumps(obj, indent=2)` | Python | كائنات Python إلى JSON في ملف أو نص منسق. | [6.2](06-automation-and-ai.md#topic-6.2) |
| `python3 -m json.tool file.json` | Linux | يتحقق من صحة JSON ويعرض موضع الخطأ (line وcolumn وchar). | [6.2](06-automation-and-ai.md#topic-6.2) |
| `jq . file.json` | Linux | يتحقق من JSON ويعرضه منسقاً (أداة خارجية). | [6.2](06-automation-and-ai.md#topic-6.2) |

### A2.22 Ansible وأدوات الإعداد

الأقسام المرتبطة: [6.7](06-automation-and-ai.md#topic-6.7)

| الأمر أو الاستدعاء | الوضع | الوظيفة | القسم |
|---|---|---|---|
| `ansible-playbook -i inventory/hosts.yml ntp.yml --syntax-check` | Linux | يتحقق من صياغة Playbook دون الاتصال بالأجهزة. | [6.7](06-automation-and-ai.md#topic-6.7) |
| `ansible-playbook -i inventory/hosts.yml ntp.yml --check --diff` | Linux | تشغيل تجريبي يعرض ما سيتغير. | [6.7](06-automation-and-ai.md#topic-6.7) |
| `ansible-playbook -i inventory/hosts.yml ntp.yml` | Linux | التشغيل الفعلي؛ الملخص يبين changed وok وfailed. | [6.7](06-automation-and-ai.md#topic-6.7) |
| `ansible-playbook ... --limit r1` | Linux | يقيد التشغيل بجهاز أو مجموعة. | [6.7](06-automation-and-ai.md#topic-6.7) |
| `ansible-playbook ... -vvv` | Linux | تفاصيل الاتصال لاستكشاف الأخطاء. | [6.7](06-automation-and-ai.md#topic-6.7) |
| `ansible_connection: ansible.netcommon.network_cli` | Inventory var | الاتصال عبر SSH وCLI (netconf أو httpapi بدائل). | [6.7](06-automation-and-ai.md#topic-6.7) |
| `ansible_network_os: cisco.ios.ios` | Inventory var | نوع نظام الجهاز لاختيار المكونات الصحيحة. | [6.7](06-automation-and-ai.md#topic-6.7) |
| `ansible_become: true / ansible_become_method: enable` | Inventory var | الدخول إلى Privileged EXEC. | [6.7](06-automation-and-ai.md#topic-6.7) |
| `"{{ lookup('ansible.builtin.env', 'IOS_PASSWORD') }}"` | Inventory var | قراءة كلمة المرور من متغير بيئة لا من الملف. | [6.7](06-automation-and-ai.md#topic-6.7) |
| `cisco.ios.ios_config: lines: [...] save_when: modified` | Task | يطبق أسطر إعداد ويحفظ فقط عند التغيير. | [6.7](06-automation-and-ai.md#topic-6.7) |
| `cisco.ios.ios_command: commands: show ntp associations` | Task | ينفذ أمر عرض ويعيد المخرجات. | [6.7](06-automation-and-ai.md#topic-6.7) |
| `register: ntp_out` | Task | يحفظ نتيجة المهمة في متغير. | [6.7](06-automation-and-ai.md#topic-6.7) |
| `ansible.builtin.debug: var: ntp_out.stdout_lines[0]` | Task | يطبع المتغير. | [6.7](06-automation-and-ai.md#topic-6.7) |
| `gather_facts: false` | Play | يتخطى جمع الحقائق لتسريع العمل مع أجهزة الشبكة. | [6.7](06-automation-and-ai.md#topic-6.7) |
| `yamllint ntp.yml` | Linux | يفحص صياغة YAML والمسافات. | [6.7](06-automation-and-ai.md#topic-6.7) |
| `terraform plan / terraform apply` | Linux | يعرض خطة التغيير ثم يطبقها (أداة تصريحية للتوفير). | [6.7](06-automation-and-ai.md#topic-6.7) |
| `puppet device / knife / salt-ssh` | Linux | أوامر أدوات أخرى ذُكرت للمقارنة: Puppet لأجهزة الشبكة، وChef، وSalt بلا Agent. | [6.7](06-automation-and-ai.md#topic-6.7) |

---

### A2.23 بطاقة مراجعة: أوامر يكثر الخلط بينها

| الحالة | الأمر الصحيح | الخطأ الشائع |
|---|---|---|
| إضافة VLAN إلى Trunk قائم | `switchport trunk allowed vlan add 50` | `switchport trunk allowed vlan 50` يستبدل القائمة كلها ويقطع بقية الـ VLANs |
| وضع Interface في VRF | `vrf forwarding CUST-A` ثم إعادة `ip address` | كتابة العنوان أولاً ثم VRF، فيُمسح العنوان |
| تلخيص OSPF بين الـ Areas | `area 1 range ...` على ABR | `summary-address` الذي يلخص المسارات الخارجية فقط على ASBR |
| تصفية LSAs بين الـ Areas | `area 1 filter-list prefix NAME out` | `distribute-list prefix NAME in` الذي يؤثر في الـ Routing Table المحلي فقط |
| إعلان Prefix في BGP | `network 192.0.2.0 mask 255.255.255.0` مع وجودها في الجدول | نسيان `mask` أو غياب المسار المطابق تماماً في الـ Routing Table |
| PBR على حركة الـ Router نفسه | `ip local policy route-map NAME` | `ip policy route-map` على Interface، وهو للحركة الداخلة فقط |
| PAT على عنوان الـ Interface | `ip nat inside source list ACL interface Gi0/2 overload` | نسيان `ip nat inside` و`ip nat outside` على الـ Interfaces |
| تفعيل IP SLA | `ip sla schedule 10 life forever start-time now` | تعريف العملية دون جدولة فلا تعمل أبداً |
| اتجاه CoPP | `service-policy input` تحت `control-plane` | محاولة تطبيق التشكيل أو الاتجاه output |
| RESTCONF بصيغة JSON | `Accept/Content-Type: application/yang-data+json` | `application/json` الذي قد يعيد 415 (أو 406 حسب الإصدار) |
| NETCONF يدوياً | `ssh -p 830 user@host -s netconf` | الاتصال بالـ Port 22 دون النظام الفرعي netconf |
| Applet ينفذ أوامر | `action 1.0 cli command "enable"` أولاً | تنفيذ أوامر show أو الإعداد دون enable، أو ترقيم التسميات بحيث يأتي 10.0 قبل 2.0 أبجدياً |

### A2.24 كيف تحفظ هذه الأوامر دون أن تحفظها

1. **ابنِ كل ميزة من ثلاث طبقات:** تعريف (مثل `flow record` أو `class-map` أو `ip sla`)، ثم ربط (مثل `flow monitor` أو `policy-map` أو `track`)، ثم تطبيق (على الـ Interface أو `control-plane` أو Static Route). معظم ميزات IOS XE في هذا الملحق تتبع النمط نفسه، فإذا نسيت سطراً فاسأل نفسك: أين التعريف؟ أين الربط؟ أين التطبيق؟
2. **لكل أمر إعداد أمر تحقق:** لا تنتقل من مجموعة حتى تعرف أمر `show` الذي يثبت أن الإعداد يعمل، وما الحقل الذي تنظر إليه فيه (مثل `SU` و`P` في EtherChannel، و`*` في NTP، و`Latest operation return code` في IP SLA).
3. **نفّذ الـ Labs:** الروابط في كل قسم تقودك إلى Lab يستخدم هذه الأوامر في سيناريو كامل. التكرار العملي هو ما يجعل الصيغة تخرج من أصابعك تلقائياً، وخطة المذاكرة في [الملحق A3](A3-exam-guide.md) تحدد متى تنفذ كل Lab. والمصطلحات التي تحتاجها لفهم المخرجات تجدها في [الملحق A1](A1-glossary.md).
