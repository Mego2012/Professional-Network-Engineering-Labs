## الملحق A2 — مرجع الأوامر والإعدادات (Command Reference)

يجمع هذا الملحق أوامر Cisco IOS وIOS XE التي استخدمتها فصول الكتاب في الأمثلة العملية وفي أقسام استكشاف الأعطال، مرتبة حسب الموضوع بترتيب المخطط الرسمي لامتحان ENARSI. لكل أمر: صيغته، والوضع (Mode) الذي يُكتب فيه، ووظيفته بالعربية، وLink إلى القسم الذي يشرح متى تستخدمه ولماذا. الأمر وحده لا يكفي في امتحان يركز على استكشاف الأعطال؛ المطلوب أن تعرف أي أمر عرض يكشف أي خلل.

**قبل أن تبدأ:**

- الصيغ مكتوبة لـ IOS XE الحديث (Catalyst 8000 وISR 4000 وCSR/C8000v) ولـ IOSv 15.9 المستخدم في Labs المستودع، ما لم يُذكر غير ذلك. ما بين `< >` قيمة تضعها أنت، وما بين `[ ]` اختياري، و`{a / b}` يعني اختيار أحد الخيارات.
- العلامة **⚑ حسب الإصدار** تعني أن الأمر أو صيغته يختلفان بين الإصدارات أو المنصات: قد يكون أحدث من بعض الإصدارات، أو قديماً حلّ محله أمر آخر، أو غير متاح على كل المنصات. تحقق منه بعلامة الاستفهام `?` على جهازك وفي دليل الأوامر لإصدارك.
- كل العناوين في الأمثلة من نطاقات التوثيق (192.0.2.0/24 و198.51.100.0/24 و203.0.113.0/24 و2001:db8::/32) أو الخاصة (RFC 1918)، وكل كلمة مرور أو مفتاح أو مجتمع SNMP في المختبر هو `CHANGE_ME_LAB_ONLY`. لا تستخدم هذه القيمة في شبكة حقيقية.
- أوامر `show` و`debug` و`clear` تُكتب في Privileged EXEC؛ وإن كنت داخل وضع الإعداد فاسبقها بـ `do`. وقيّد أي `debug` بشرط أو قائمة قبل تشغيله على جهاز إنتاجي (انظر A2.21).

عدد الصفوف في هذا الإصدار: **526** صفاً تضم **582** أمراً وصيغة.

#### أوضاع الإعداد التي تظهر في الجداول

| الوضع | شكل الموجّه | كيف تدخله |
|---|---|---|
| Privileged EXEC | `R1#` | `enable` |
| global config | `R1(config)#` | `configure terminal` |
| interface config | `R1(config-if)#` | `interface GigabitEthernet0/1` أو `interface Tunnel0` |
| router config | `R1(config-router)#` | `router ospf 1` أو `router eigrp 100` أو `router bgp 65001` |
| af config (EIGRP المسمى) | `R1(config-router-af)#` | `address-family ipv4 unicast autonomous-system 100` داخل `router eigrp NAME` |
| af-interface config | `R1(config-router-af-interface)#` | `af-interface default` أو `af-interface GigabitEthernet0/0` |
| topology base | `R1(config-router-af-topology)#` | `topology base` داخل عائلة EIGRP |
| af config (BGP) | `R1(config-router-af)#` | `address-family ipv4 unicast` أو `address-family vpnv4` داخل `router bgp` |
| vrf config | `R1(config-vrf)#` | `vrf definition RED` |
| route-map config | `R1(config-route-map)#` | `route-map NAME permit 10` |
| key chain / key config | `R1(config-keychain)#` / `R1(config-keychain-key)#` | `key chain NAME` ثم `key 1` |
| line config | `R1(config-line)#` | `line vty 0 15` |
| control-plane config | `R1(config-cp)#` | `control-plane` |

---


### A2.1 المسافة الإدارية وجدول التوجيه العام

انظر: [1.1](01-layer3-technologies.md#topic-1.1).

| الأمر | الوضع (mode) | الوظيفة | القسم |
|---|---|---|---|
| `show ip route` | Privileged EXEC | عرض الـ Routing Table العام بكل مصادره ورموزها | [1.1](01-layer3-technologies.md#topic-1.1) |
| `show ip route <prefix> [<mask>]` | Privileged EXEC | تفاصيل مسار واحد: المصدر والـ Administrative Distance والـ Metric والـ Next Hop ومن أعلنه | [1.1](01-layer3-technologies.md#topic-1.1) |
| `show ip route <prefix> <mask> longer-prefixes` | Privileged EXEC | عرض كل الـ Prefixes الأطول داخل نطاق معين، مفيد بعد الـ Summarization | [1.1](01-layer3-technologies.md#topic-1.1)، [1.5](01-layer3-technologies.md#topic-1.5) |
| `show ip protocols` | Privileged EXEC | البروتوكولات العاملة ومسافاتها وفلاترها والـ Redistribution والـ Neighbors ومصادر المعلومات | [1.1](01-layer3-technologies.md#topic-1.1)، [1.4](01-layer3-technologies.md#topic-1.4) |
| `clear ip route <prefix>` | Privileged EXEC | إعادة حساب مسار معين في الـ Routing Table بعد تعديل المسافة | [1.1](01-layer3-technologies.md#topic-1.1) |
| `debug ip routing` | Privileged EXEC | عرض إضافة المسارات وحذفها من RIB لحظياً؛ استخدمه بحذر | [1.1](01-layer3-technologies.md#topic-1.1)، [1.4](01-layer3-technologies.md#topic-1.4) |
| `distance <ad> [<source-ip> <wildcard> [<acl>]]` | router config | تغيير الـ Administrative Distance لكل المسارات أو لمسارات من مصدر معين تطابق ACL | [1.1](01-layer3-technologies.md#topic-1.1) |
| `distance ospf intra-area <n> inter-area <n> external <n>` | router config (OSPF) | مسافات مختلفة لأنواع مسارات OSPF؛ يكثر استخدام external وحده | [1.1](01-layer3-technologies.md#topic-1.1)، [1.10.d](01-layer3-technologies.md#topic-1.10.d) |
| `distance eigrp <internal> <external>` | router config / topology base | مسافتا EIGRP الداخلية والخارجية (الافتراضي 90 و170) | [1.1](01-layer3-technologies.md#topic-1.1) |
| `distance bgp <external> <internal> <local>` | router config / af config (BGP) | مسافات BGP (الافتراضي 20 و200 و200) | [1.1](01-layer3-technologies.md#topic-1.1) |
| `ip route <prefix> <mask> <next-hop> <ad>` | global config | Floating Static Route بمسافة أعلى من البروتوكول الديناميكي | [1.1](01-layer3-technologies.md#topic-1.1)، [4.5](04-infrastructure-services.md#topic-4.5) |
| `network <prefix> mask <mask> backdoor` | af config (BGP) | جعل Prefix eBGP بمسافة 200 حتى يُفضَّل مسار IGP | [1.1](01-layer3-technologies.md#topic-1.1)، [1.11.c](01-layer3-technologies.md#topic-1.11.c) |
| `show bgp ipv4 unicast rib-failure` | Privileged EXEC | مسارات BGP التي لم تدخل RIB لأن مصدراً بمسافة أقل يملكها | [1.1](01-layer3-technologies.md#topic-1.1)، [1.11.c](01-layer3-technologies.md#topic-1.11.c) |

### A2.2 خرائط المسارات وقوائم البادئات والوسوم

انظر: [1.2](01-layer3-technologies.md#topic-1.2)، [1.3](01-layer3-technologies.md#topic-1.3).

| الأمر | الوضع (mode) | الوظيفة | القسم |
|---|---|---|---|
| `ip prefix-list <name> [seq <n>] {permit / deny} <prefix>/<len> [ge <n>] [le <n>]` | global config | إنشاء قاعدة قائمة Prefixes تطابق الـ Prefix وطولها | [1.2](01-layer3-technologies.md#topic-1.2)، [1.11.e](01-layer3-technologies.md#topic-1.11.e) |
| `route-map <name> {permit / deny} <seq>` | global config | إنشاء مقطع في خريطة مسارات؛ المقطع دون match يطابق كل شيء | [1.2](01-layer3-technologies.md#topic-1.2) |
| `match ip address <acl>` | route-map config | مطابقة بقائمة ACL (في الـ Redistribution: الـ Prefix، وفي PBR: الـ Packet) | [1.2](01-layer3-technologies.md#topic-1.2)، [1.6](01-layer3-technologies.md#topic-1.6) |
| `match ip address prefix-list <name> [<name>]` | route-map config | مطابقة بقائمة Prefixes؛ عدة أسماء في السطر نفسه منطق OR | [1.2](01-layer3-technologies.md#topic-1.2) |
| `match ip next-hop` / `match ip route-source` | route-map config | مطابقة الـ Next Hop أو الـ Router الذي أعلن المسار | [1.2](01-layer3-technologies.md#topic-1.2) |
| `match tag <n>` | route-map config | مطابقة Tag المسار؛ أساس منع الـ Loops في الـ Redistribution | [1.2](01-layer3-technologies.md#topic-1.2)، [1.3](01-layer3-technologies.md#topic-1.3) |
| `match route-type {internal / external [type-1 / type-2] / nssa-external}` | route-map config | مطابقة نوع المسار عند إعادة توزيع OSPF | [1.2](01-layer3-technologies.md#topic-1.2)، [1.4](01-layer3-technologies.md#topic-1.4) |
| `match interface <if>` | route-map config | مطابقة المسارات التي تخرج من Interface معينة | [1.2](01-layer3-technologies.md#topic-1.2) |
| `match length <min> <max>` | route-map config | مطابقة طول الـ Packet في PBR | [1.6](01-layer3-technologies.md#topic-1.6) |
| `set tag <n>` | route-map config | Tag المسار عند الـ Redistribution | [1.2](01-layer3-technologies.md#topic-1.2)، [1.3](01-layer3-technologies.md#topic-1.3) |
| `set metric <n>` / `set metric <bw> <delay> <rel> <load> <mtu>` | route-map config | تعيين الـ Metric (رقم واحد لـ OSPF وBGP وخمس قيم لـ EIGRP) | [1.2](01-layer3-technologies.md#topic-1.2)، [1.4](01-layer3-technologies.md#topic-1.4) |
| `set metric-type {type-1 / type-2}` | route-map config | جعل المسار الخارجي في OSPF من النوع E1 أو E2 | [1.2](01-layer3-technologies.md#topic-1.2)، [1.4](01-layer3-technologies.md#topic-1.4) |
| `show route-map [<name>]` | Privileged EXEC | عرض المقاطع وشروطها وعدادات المطابقة (عدادات PBR فقط) | [1.2](01-layer3-technologies.md#topic-1.2)، [1.6](01-layer3-technologies.md#topic-1.6) |
| `show ip prefix-list [detail] [<name>]` | Privileged EXEC | عرض القائمة مع hit count لكل سطر | [1.2](01-layer3-technologies.md#topic-1.2) |
| `show access-lists [<name>]` | Privileged EXEC | عرض قوائم ACL مع عدد المطابقات | [1.2](01-layer3-technologies.md#topic-1.2)، [3.2.a](03-infrastructure-security.md#topic-3.2.a) |
| `distribute-list {<acl> / prefix <name> / route-map <name>} {in / out} [<if>]` | router config | فلترة التحديثات الواردة أو الصادرة في البروتوكول | [1.2](01-layer3-technologies.md#topic-1.2)، [1.3](01-layer3-technologies.md#topic-1.3) |
| `distribute-list route-map <name> in` | router config (OSPF) | منع مسارات OSPF من دخول RIB المحلي دون التأثير على LSDB | [1.2](01-layer3-technologies.md#topic-1.2)، [1.3](01-layer3-technologies.md#topic-1.3) |
| `area <id> filter-list prefix <name> {in / out}` | router config (OSPF على ABR) | فلترة LSA من النوع 3 الداخلة إلى Area أو الخارجة منها | [1.3](01-layer3-technologies.md#topic-1.3)، [1.10.d](01-layer3-technologies.md#topic-1.10.d) |

### A2.3 منع الحلقات وإعادة التوزيع

انظر: [1.3](01-layer3-technologies.md#topic-1.3)، [1.4](01-layer3-technologies.md#topic-1.4).

| الأمر | الوضع (mode) | الوظيفة | القسم |
|---|---|---|---|
| `redistribute connected [subnets] [route-map <name>]` | router config | إعادة توزيع الشبكات المتصلة | [1.4](01-layer3-technologies.md#topic-1.4) |
| `redistribute static [metric <...>] [route-map <name>]` | router config | إعادة توزيع الـ Static Routes | [1.4](01-layer3-technologies.md#topic-1.4) |
| `redistribute ospf <pid> [match <type>] metric <bw> <delay> <rel> <load> <mtu> [route-map <name>]` | router config (EIGRP classic) | إدخال OSPF في EIGRP؛ بلا Metric أولي لا تُعلن المسارات | [1.4](01-layer3-technologies.md#topic-1.4)، [1.3](01-layer3-technologies.md#topic-1.3) |
| `redistribute eigrp <as> subnets [metric-type {1 / 2}] [tag <n>] [route-map <name>]` | router config (OSPF) | إدخال EIGRP في OSPF؛ subnets تلقائية في IOS XE الحديث وضرورية في الأقدم | [1.4](01-layer3-technologies.md#topic-1.4) |
| `redistribute bgp <asn> subnets [route-map <name>]` | router config (OSPF) | إدخال مسارات eBGP في OSPF مع فلترة ضرورية | [1.4](01-layer3-technologies.md#topic-1.4) |
| `bgp redistribute-internal` | router config (BGP) | السماح بإعادة توزيع مسارات iBGP في IGP (معطل افتراضياً) | [1.4](01-layer3-technologies.md#topic-1.4) |
| `default-information originate [always] [metric-type 1]` | router config (OSPF) | إعلان Default Route في OSPF؛ دون always يحتاج مساراً افتراضياً في RIB | [1.4](01-layer3-technologies.md#topic-1.4)، [1.10.d](01-layer3-technologies.md#topic-1.10.d) |
| `default-metric <...>` | router config | Metric أولي افتراضي لكل ما يُعاد توزيعه في البروتوكول | [1.4](01-layer3-technologies.md#topic-1.4) |
| `no ip split-horizon eigrp <as>` | interface config (classic) | تعطيل split horizon على Interface، مثل Tunnel محور DMVPN | [1.3](01-layer3-technologies.md#topic-1.3)، [2.3.d](02-vpn-technologies.md#topic-2.3.d) |
| `no split-horizon` | af-interface config | المقابل في EIGRP المسمى | [1.3](01-layer3-technologies.md#topic-1.3)، [2.3.d](02-vpn-technologies.md#topic-2.3.d) |
| `show ip eigrp interfaces detail <if>` | Privileged EXEC | حالة split horizon والمصادقة وTimers الـ Interface | [1.3](01-layer3-technologies.md#topic-1.3)، [1.9.b](01-layer3-technologies.md#topic-1.9.b) |
| `debug bgp ipv4 unicast updates` | Privileged EXEC | عرض تحديثات BGP المرسلة والمستلمة ورفضها (الصيغة الأقدم debug ip bgp updates) | [1.3](01-layer3-technologies.md#topic-1.3)، [1.11.e](01-layer3-technologies.md#topic-1.11.e) |
| `traceroute <dest> [source <if/ip>]` | Privileged EXEC | اكتشاف الـ Loop بتكرار الـ Hops نفسها | [1.3](01-layer3-technologies.md#topic-1.3) |

### A2.4 التلخيص

انظر: [1.5](01-layer3-technologies.md#topic-1.5).

| الأمر | الوضع (mode) | الوظيفة | القسم |
|---|---|---|---|
| `summary-address <prefix> <mask>` | af-interface config | ملخص EIGRP المسمى على Interface؛ يُنشئ مسار Null0 بمسافة 5 | [1.5](01-layer3-technologies.md#topic-1.5) |
| `ip summary-address eigrp <as> <prefix> <mask>` | interface config (classic) | ملخص EIGRP الكلاسيكي على الـ Interface | [1.5](01-layer3-technologies.md#topic-1.5)، [2.3.d](02-vpn-technologies.md#topic-2.3.d) |
| `area <id> range <prefix> <mask> [not-advertise] [cost <n>]` | router config (OSPF على ABR) | تلخيص مسارات Area في LSA نوع 3 واحدة | [1.5](01-layer3-technologies.md#topic-1.5)، [1.10.c](01-layer3-technologies.md#topic-1.10.c) |
| `summary-address <prefix> <mask> [not-advertise] [tag <n>]` | router config (OSPF على ASBR) | الـ Summarization الخارجية | [1.5](01-layer3-technologies.md#topic-1.5) |
| `aggregate-address <prefix> <mask> [summary-only] [as-set]` | router config / af config (BGP) | إنشاء ملخص BGP عند وجود مسار تفصيلي واحد على الأقل | [1.5](01-layer3-technologies.md#topic-1.5) |
| `no discard-route {internal / external}` | router config (OSPF) | منع إنشاء مسار Null0 للـ Summarization (استخدم بحذر) | [1.5](01-layer3-technologies.md#topic-1.5) |
| `no auto-summary` | router config (EIGRP classic) | تعطيل الـ Summarization التلقائي (الافتراضي في IOS الحديث) | [1.5](01-layer3-technologies.md#topic-1.5) |
| `show ip ospf database summary <prefix>` | Privileged EXEC | عرض LSA الملخص من النوع 3 | [1.5](01-layer3-technologies.md#topic-1.5) |

### A2.5 التوجيه المعتمد على السياسة (PBR)

انظر: [1.6](01-layer3-technologies.md#topic-1.6).

| الأمر | الوضع (mode) | الوظيفة | القسم |
|---|---|---|---|
| `ip policy route-map <name>` | interface config | تطبيق PBR على الـ Packets الداخلة إلى الـ Interface | [1.6](01-layer3-technologies.md#topic-1.6) |
| `ip local policy route-map <name>` | global config | تطبيق PBR على الـ Packets التي يولدها الـ Router نفسه | [1.6](01-layer3-technologies.md#topic-1.6) |
| `set ip next-hop <ip> [<ip>]` | route-map config | Hop تالية للحركة المطابقة، تُستخدم إذا كانت متصلة ومتاحة | [1.6](01-layer3-technologies.md#topic-1.6) |
| `set ip next-hop verify-availability <ip> <seq> track <n>` | route-map config | Hop تالية مشروطة بحالة كائن تتبع | [1.6](01-layer3-technologies.md#topic-1.6)، [4.5](04-infrastructure-services.md#topic-4.5) |
| `set ip next-hop recursive <ip>` | route-map config | Hop تالية غير متصلة تُحل عبر الـ Routing Table | [1.6](01-layer3-technologies.md#topic-1.6) |
| `set ip default next-hop <ip>` | route-map config | تُستخدم فقط إذا لم يوجد مسار صريح في الجدول | [1.6](01-layer3-technologies.md#topic-1.6) |
| `set interface <if>` / `set default interface <if>` | route-map config | Interface خروج (يناسب الـ Links نقطة إلى نقطة) | [1.6](01-layer3-technologies.md#topic-1.6) |
| `match ipv6 address <acl>` / `set ipv6 next-hop <ip>` | route-map config | المقابل لـ IPv6 | [1.6](01-layer3-technologies.md#topic-1.6) |
| `ipv6 policy route-map <name>` | interface config | تطبيق PBR لـ IPv6 | [1.6](01-layer3-technologies.md#topic-1.6) |
| `show ip policy` | Privileged EXEC | الـ Interfaces التي عليها PBR وخرائطها | [1.6](01-layer3-technologies.md#topic-1.6) |
| `debug ip policy` | Privileged EXEC | عرض قرارات PBR لكل Packet: policy match أو rejected | [1.6](01-layer3-technologies.md#topic-1.6) |

### A2.6 VRF-Lite

انظر: [1.7](01-layer3-technologies.md#topic-1.7).

| الأمر | الوضع (mode) | الوظيفة | القسم |
|---|---|---|---|
| `vrf definition <name>` | global config | إنشاء VRF متعدد العائلات | [1.7](01-layer3-technologies.md#topic-1.7)، [2.2](02-vpn-technologies.md#topic-2.2) |
| `rd <asn:nn>` | vrf config | مميز المسار (اختياري في VRF-Lite وضروري مع BGP) | [1.7](01-layer3-technologies.md#topic-1.7)، [2.2](02-vpn-technologies.md#topic-2.2) |
| `address-family {ipv4 / ipv6}` | vrf config | تفعيل العائلة داخل VRF؛ لازم مع vrf definition | [1.7](01-layer3-technologies.md#topic-1.7) |
| `ip vrf <name>` | global config | الصيغة القديمة لـ IPv4 فقط **⚑ حسب الإصدار** | [1.7](01-layer3-technologies.md#topic-1.7) |
| `vrf forwarding <name>` | interface config | ربط الـ Interface بـ VRF؛ يحذف عنوان IP فأعد كتابته | [1.7](01-layer3-technologies.md#topic-1.7) |
| `ip vrf forwarding <name>` | interface config | الصيغة القديمة المقابلة لـ ip vrf **⚑ حسب الإصدار** | [1.7](01-layer3-technologies.md#topic-1.7) |
| `ip route vrf <name> <prefix> <mask> <next-hop> [global]` | global config | Static Route داخل VRF، مع global للتسريب إلى الجدول العام | [1.7](01-layer3-technologies.md#topic-1.7) |
| `router ospf <pid> vrf <name>` | global config | عملية OSPF خاصة بـ VRF | [1.7](01-layer3-technologies.md#topic-1.7) |
| `capability vrf-lite` | router config (OSPF VRF) | تعطيل فحوص PE (بت DN) عند استخدام VRF-Lite على Router غير PE | [1.7](01-layer3-technologies.md#topic-1.7) |
| `address-family ipv4 vrf <name>` | router config (BGP) | عائلة BGP خاصة بـ VRF | [1.7](01-layer3-technologies.md#topic-1.7)، [1.11.a](01-layer3-technologies.md#topic-1.11.a)، [2.2](02-vpn-technologies.md#topic-2.2) |
| `show vrf [brief / detail]` | Privileged EXEC | قائمة VRF وRD والـ Interfaces | [1.7](01-layer3-technologies.md#topic-1.7)، [2.2](02-vpn-technologies.md#topic-2.2) |
| `show ip vrf interfaces` | Privileged EXEC | الـ Interfaces وعناوينها لكل VRF | [1.7](01-layer3-technologies.md#topic-1.7) |
| `show ip route vrf <name>` | Privileged EXEC | VRF Routing Table | [1.7](01-layer3-technologies.md#topic-1.7)، [2.2](02-vpn-technologies.md#topic-2.2) |
| `show ip protocols vrf <name>` | Privileged EXEC | البروتوكولات العاملة داخل VRF | [1.7](01-layer3-technologies.md#topic-1.7) |
| `show ip arp vrf <name>` / `show cef vrf <name>` | Privileged EXEC | جدول ARP وFIB الخاصان بـ VRF | [1.7](01-layer3-technologies.md#topic-1.7) |
| `ping vrf <name> <ip> [source <ip/if>]` | Privileged EXEC | اختبار الوصول داخل VRF؛ بدون vrf يُستخدم الجدول العام | [1.7](01-layer3-technologies.md#topic-1.7) |
| `traceroute vrf <name> <ip>` | Privileged EXEC | تتبع المسار داخل VRF | [1.7](01-layer3-technologies.md#topic-1.7) |

### A2.7 BFD

انظر: [1.8](01-layer3-technologies.md#topic-1.8).

| الأمر | الوضع (mode) | الوظيفة | القسم |
|---|---|---|---|
| `bfd interval <ms> min_rx <ms> multiplier <n>` | interface config | فواصل BFD على الـ Interface | [1.8](01-layer3-technologies.md#topic-1.8) |
| `bfd-template single-hop <name>` | global config | BFD Template مسمى **⚑ حسب الإصدار** | [1.8](01-layer3-technologies.md#topic-1.8) |
| `interval min-tx <ms> min-rx <ms> multiplier <n>` | bfd-template config | الفواصل داخل الـ Template | [1.8](01-layer3-technologies.md#topic-1.8) |
| `bfd template <name>` | interface config | ربط الـ Template بالـ Interface **⚑ حسب الإصدار** | [1.8](01-layer3-technologies.md#topic-1.8) |
| `no bfd echo` | interface config | تعطيل وظيفة الصدى (لازم مع uRPF أحياناً أو عند عدم الدعم) | [1.8](01-layer3-technologies.md#topic-1.8) |
| `bfd slow-timers <ms>` | global config | فاصل Packets التحكم البطيئة عند تفعيل الصدى | [1.8](01-layer3-technologies.md#topic-1.8) |
| `ip ospf bfd` | interface config | تسجيل OSPF Client لـ BFD على الـ Interface | [1.8](01-layer3-technologies.md#topic-1.8) |
| `bfd all-interfaces` | router config (OSPF / EIGRP classic) | تفعيل BFD لكل Interfaces البروتوكول | [1.8](01-layer3-technologies.md#topic-1.8) |
| `bfd interface <if>` | router config (EIGRP classic) | تفعيل BFD لـ EIGRP على Interface؛ والمقابل في الوضع المسمى الأمر `bfd` تحت af-interface | [1.8](01-layer3-technologies.md#topic-1.8) |
| `neighbor <ip> fall-over bfd` | router config (BGP) | إسقاط BGP Session فور إعلان BFD سقوط الـ Neighbor | [1.8](01-layer3-technologies.md#topic-1.8)، [1.11.b](01-layer3-technologies.md#topic-1.11.b) |
| `ip route static bfd <if> <next-hop>` | global config | ربط Static Routes بـ BFD Session | [1.8](01-layer3-technologies.md#topic-1.8) |
| `standby bfd` | interface config | استخدام BFD مع HSRP **⚑ حسب الإصدار** | [1.8](01-layer3-technologies.md#topic-1.8) |
| `show bfd neighbors [details]` | Privileged EXEC | الـ Sessions وحالتها والفواصل المتفاوض عليها والبروتوكولات المسجلة | [1.8](01-layer3-technologies.md#topic-1.8) |
| `debug bfd event` | Privileged EXEC | أحداث تغير حالة BFD | [1.8](01-layer3-technologies.md#topic-1.8) |

### A2.8 EIGRP (الوضع الكلاسيكي والمسمى، IPv4 وIPv6 وVRF)

انظر: [1.9.a](01-layer3-technologies.md#topic-1.9.a)، [1.9.b](01-layer3-technologies.md#topic-1.9.b)، [1.9.c](01-layer3-technologies.md#topic-1.9.c)، [1.9.d](01-layer3-technologies.md#topic-1.9.d)، [1.9.e](01-layer3-technologies.md#topic-1.9.e)، [1.9.f](01-layer3-technologies.md#topic-1.9.f).

| الأمر | الوضع (mode) | الوظيفة | القسم |
|---|---|---|---|
| `router eigrp <as>` | global config | عملية EIGRP الكلاسيكية برقم AS | [1.9.a](01-layer3-technologies.md#topic-1.9.a) |
| `router eigrp <name>` | global config | عملية EIGRP المسماة؛ الاسم محلي | [1.9.a](01-layer3-technologies.md#topic-1.9.a) |
| `address-family ipv4 unicast [vrf <name>] autonomous-system <as>` | router config (named) | عائلة IPv4 عامة أو داخل VRF | [1.9.a](01-layer3-technologies.md#topic-1.9.a)، [1.7](01-layer3-technologies.md#topic-1.7) |
| `address-family ipv6 unicast autonomous-system <as>` | router config (named) | عائلة IPv6؛ تُفعَّل تلقائياً على كل IPv6 Interfaces | [1.9.a](01-layer3-technologies.md#topic-1.9.a) |
| `address-family ipv4 vrf <name> autonomous-system <as>` | router config (classic) | EIGRP الكلاسيكي داخل VRF | [1.9.a](01-layer3-technologies.md#topic-1.9.a)، [1.7](01-layer3-technologies.md#topic-1.7) |
| `network <ip> [<wildcard>]` | router / af config | تفعيل EIGRP على الـ Interfaces المطابقة | [1.9.a](01-layer3-technologies.md#topic-1.9.a)، [2.3.d](02-vpn-technologies.md#topic-2.3.d) |
| `eigrp router-id <a.b.c.d>` | router / af config | معرّف الـ Router في EIGRP | [1.9.a](01-layer3-technologies.md#topic-1.9.a) |
| `af-interface {default / <if>}` | af config | إعدادات الـ Interface في الوضع المسمى | [1.9.a](01-layer3-technologies.md#topic-1.9.a)، [1.9.b](01-layer3-technologies.md#topic-1.9.b) |
| `exit-af-interface` | af-interface config | الخروج من إعداد الـ Interface | [1.9.a](01-layer3-technologies.md#topic-1.9.a) |
| `shutdown` | af-interface config | إيقاف EIGRP على Interface في عائلة IPv6 أو IPv4 | [1.9.a](01-layer3-technologies.md#topic-1.9.a) |
| `topology base` | af config | إعدادات الجدول: variance وmaximum-paths والـ Redistribution والمسافة | [1.9.a](01-layer3-technologies.md#topic-1.9.a)، [1.9.e](01-layer3-technologies.md#topic-1.9.e) |
| `exit-address-family` | af config | الخروج من عائلة العناوين | [1.9.a](01-layer3-technologies.md#topic-1.9.a) |
| `eigrp upgrade-cli <name>` | router config (classic) | تحويل الإعداد الكلاسيكي إلى المسمى دون قطع الـ Adjacency **⚑ حسب الإصدار** | [1.9.a](01-layer3-technologies.md#topic-1.9.a) |
| `ipv6 router eigrp <as>` | global config | EIGRP لـ IPv6 بالصيغة الكلاسيكية **⚑ حسب الإصدار** | [1.9.a](01-layer3-technologies.md#topic-1.9.a) |
| `ipv6 eigrp <as>` | interface config | تفعيل EIGRP لـ IPv6 الكلاسيكي على الـ Interface | [1.9.a](01-layer3-technologies.md#topic-1.9.a) |
| `passive-interface {default / <if>}` | router config (classic) | منع Hello على الـ Interface مع إعلان شبكتها | [1.9.b](01-layer3-technologies.md#topic-1.9.b) |
| `passive-interface` | af-interface config | المقابل في الوضع المسمى | [1.9.b](01-layer3-technologies.md#topic-1.9.b) |
| `neighbor <ip> <if>` | router / af config | Neighbor ثابت الـ Unicast | [1.9.b](01-layer3-technologies.md#topic-1.9.b) |
| `hello-interval <s>` / `hold-time <s>` | af-interface config | Hello Timers وHold في الوضع المسمى | [1.9.b](01-layer3-technologies.md#topic-1.9.b) |
| `ip hello-interval eigrp <as> <s>` / `ip hold-time eigrp <as> <s>` | interface config (classic) | الـ Timers في الوضع الكلاسيكي | [1.9.a](01-layer3-technologies.md#topic-1.9.a)، [1.9.b](01-layer3-technologies.md#topic-1.9.b) |
| `metric weights 0 <k1> <k2> <k3> <k4> <k5> [<k6>]` | router / af config | قيم K؛ يجب تطابقها بين الـ Neighbors | [1.9.f](01-layer3-technologies.md#topic-1.9.f)، [1.9.b](01-layer3-technologies.md#topic-1.9.b) |
| `metric rib-scale <n>` | af config | معامل تحويل الـ Metric الواسع إلى RIB (الافتراضي 128) | [1.9.f](01-layer3-technologies.md#topic-1.9.f) |
| `key chain <name>` | global config | إنشاء سلسلة مفاتيح | [1.9.b](01-layer3-technologies.md#topic-1.9.b) |
| `key <id>` | key chain config | مفتاح برقم | [1.9.b](01-layer3-technologies.md#topic-1.9.b) |
| `key-string <text>` | key config | نص المفتاح (في المختبر CHANGE_ME_LAB_ONLY) | [1.9.b](01-layer3-technologies.md#topic-1.9.b) |
| `accept-lifetime / send-lifetime <start> {infinite / <end>}` | key config | مدد صلاحية المفتاح؛ تعتمد على صحة الساعة | [1.9.b](01-layer3-technologies.md#topic-1.9.b) |
| `authentication mode md5` | af-interface config | مصادقة MD5 في الوضع المسمى | [1.9.b](01-layer3-technologies.md#topic-1.9.b) |
| `authentication mode hmac-sha-256 <password>` | af-interface config | مصادقة HMAC-SHA-256 (الوضع المسمى فقط) **⚑ حسب الإصدار** | [1.9.b](01-layer3-technologies.md#topic-1.9.b) |
| `authentication key-chain <name>` | af-interface config | ربط سلسلة المفاتيح | [1.9.b](01-layer3-technologies.md#topic-1.9.b) |
| `ip authentication mode eigrp <as> md5` | interface config (classic) | مصادقة MD5 كلاسيكية | [1.9.b](01-layer3-technologies.md#topic-1.9.b) |
| `ip authentication key-chain eigrp <as> <name>` | interface config (classic) | سلسلة المفاتيح الكلاسيكية | [1.9.b](01-layer3-technologies.md#topic-1.9.b) |
| `timers active-time {<min> / disabled}` | router / topology config | مدة Active timer (الافتراضي 3 دقائق) | [1.9.c](01-layer3-technologies.md#topic-1.9.c) |
| `eigrp stub [receive-only / connected / summary / static / redistributed / leak-map <name>]` | router / af config | جعل الـ Router Stub وتحديد ما يعلنه | [1.9.d](01-layer3-technologies.md#topic-1.9.d)، [2.3.d](02-vpn-technologies.md#topic-2.3.d) |
| `variance <1-128>` | router config / topology base | الـ Load Balancing غير المتساوي | [1.9.e](01-layer3-technologies.md#topic-1.9.e) |
| `maximum-paths <n>` | router config / topology base | عدد المسارات المثبتة (الافتراضي 4) | [1.9.e](01-layer3-technologies.md#topic-1.9.e) |
| `traffic-share {balanced / min across-interfaces}` | router config / topology base | أسلوب الـ Load Balancing بين المسارات | [1.9.e](01-layer3-technologies.md#topic-1.9.e) |
| `offset-list <acl> {in / out} <offset> [<if>]` | router config / topology base | إضافة قيمة إلى Metric مسارات مطابقة | [1.9.f](01-layer3-technologies.md#topic-1.9.f) |
| `delay <tens-of-usec>` | interface config | تأخير الواجهة المستخدم في الـ Metric | [1.9.f](01-layer3-technologies.md#topic-1.9.f)، [1.9.c](01-layer3-technologies.md#topic-1.9.c) |
| `bandwidth <kbps>` | interface config | الـ Bandwidth المستخدم في الـ Metric | [1.9.f](01-layer3-technologies.md#topic-1.9.f) |
| `no ip next-hop-self eigrp <as>` | interface config (classic) | الإبقاء على الـ Next Hop الأصلية (DMVPN الطور الثاني) | [2.3.d](02-vpn-technologies.md#topic-2.3.d)، [2.3.e](02-vpn-technologies.md#topic-2.3.e) |
| `no next-hop-self` | af-interface config | المقابل في الوضع المسمى | [2.3.d](02-vpn-technologies.md#topic-2.3.d) |
| `show ip eigrp neighbors [detail] [<if>]` | Privileged EXEC | الـ Neighbors ومؤقتاتهم وQ Cnt وحالة Stub | [1.9.b](01-layer3-technologies.md#topic-1.9.b)، [1.9.d](01-layer3-technologies.md#topic-1.9.d) |
| `show ip eigrp interfaces [detail]` | Privileged EXEC | الـ Interfaces المفعلة وعدد الـ Neighbors والمصادقة | [1.9.b](01-layer3-technologies.md#topic-1.9.b) |
| `show ip eigrp topology [<prefix>/<len>]` | Privileged EXEC | الخلفاء والخلفاء الممكنون مع FD/RD | [1.9.c](01-layer3-technologies.md#topic-1.9.c) |
| `show ip eigrp topology all-links` | Privileged EXEC | كل المسارات حتى غير المحققة لشرط الإمكانية | [1.9.c](01-layer3-technologies.md#topic-1.9.c)، [1.9.e](01-layer3-technologies.md#topic-1.9.e) |
| `show ip eigrp topology active` | Privileged EXEC | المسارات النشطة والـ Neighbors الذين لم يردوا | [1.9.c](01-layer3-technologies.md#topic-1.9.c) |
| `show ip eigrp events` / `show eigrp address-family ipv4 events` | Privileged EXEC | سجل أحداث DUAL | [1.9.c](01-layer3-technologies.md#topic-1.9.c) |
| `show ip eigrp vrf <name> neighbors` | Privileged EXEC | EIGRP Neighbors داخل VRF | [1.7](01-layer3-technologies.md#topic-1.7)، [1.9.a](01-layer3-technologies.md#topic-1.9.a) |
| `show eigrp address-family {ipv4 / ipv6} [vrf <name>] {neighbors / interfaces / topology}` | Privileged EXEC | أوامر العرض الموحدة للوضع المسمى | [1.9.a](01-layer3-technologies.md#topic-1.9.a) |
| `show eigrp protocols` | Privileged EXEC | قيم K وrib-scale وRouter ID والمسافة وvariance لكل عائلة | [1.9.a](01-layer3-technologies.md#topic-1.9.a)، [1.9.f](01-layer3-technologies.md#topic-1.9.f) |
| `show ipv6 eigrp neighbors` / `show ipv6 eigrp interfaces` | Privileged EXEC | أوامر IPv6 الكلاسيكية | [1.9.a](01-layer3-technologies.md#topic-1.9.a) |
| `show ipv6 route eigrp` | Privileged EXEC | مسارات EIGRP لـ IPv6 (الـ Next Hop Link-local) | [1.9.a](01-layer3-technologies.md#topic-1.9.a) |
| `show key chain` | Privileged EXEC | المفاتيح وصلاحيتها الآن | [1.9.b](01-layer3-technologies.md#topic-1.9.b) |
| `debug eigrp packets [hello]` | Privileged EXEC | الـ Packets المرسلة والمستقبلة وأسباب رفضها | [1.9.b](01-layer3-technologies.md#topic-1.9.b) |
| `debug eigrp fsm` | Privileged EXEC | قرارات DUAL واختيار الخلفاء | [1.9.c](01-layer3-technologies.md#topic-1.9.c)، [1.9.f](01-layer3-technologies.md#topic-1.9.f) |

### A2.9 OSPFv2 وOSPFv3

انظر: [1.10.a](01-layer3-technologies.md#topic-1.10.a)، [1.10.b](01-layer3-technologies.md#topic-1.10.b)، [1.10.c](01-layer3-technologies.md#topic-1.10.c)، [1.10.d](01-layer3-technologies.md#topic-1.10.d).

| الأمر | الوضع (mode) | الوظيفة | القسم |
|---|---|---|---|
| `router ospf <pid> [vrf <name>]` | global config | عملية OSPFv2 | [1.10.c](01-layer3-technologies.md#topic-1.10.c)، [1.7](01-layer3-technologies.md#topic-1.7) |
| `router-id <a.b.c.d>` | router config | معرّف الـ Router؛ يسري بعد clear ip ospf process | [1.10.a](01-layer3-technologies.md#topic-1.10.a) |
| `network <ip> <wildcard> area <id>` | router config | تفعيل OSPF على الـ Interfaces المطابقة | [1.7](01-layer3-technologies.md#topic-1.7) |
| `ip ospf <pid> area <id>` | interface config | تفعيل OSPF على الـ Interface مباشرة | [1.10.c](01-layer3-technologies.md#topic-1.10.c) |
| `ip ospf network {broadcast / point-to-point / non-broadcast / point-to-multipoint}` | interface config | نوع شبكة OSPF | [1.10.c](01-layer3-technologies.md#topic-1.10.c) |
| `ip ospf priority <0-255>` | interface config | أولوية DR (0 لا يترشح) | [1.10.c](01-layer3-technologies.md#topic-1.10.c)، [2.3.d](02-vpn-technologies.md#topic-2.3.d) |
| `ip ospf cost <n>` | interface config | Cost يدوية | [1.10.d](01-layer3-technologies.md#topic-1.10.d) |
| `ip ospf hello-interval <s>` / `ip ospf dead-interval <s>` | interface config | الـ Timers؛ يجب أن تتطابق | [1.10.b](01-layer3-technologies.md#topic-1.10.b) |
| `ip ospf mtu-ignore` | interface config | تجاهل فحص MTU (حل مؤقت؛ الأصح توحيد MTU) | [1.10.b](01-layer3-technologies.md#topic-1.10.b) |
| `ip ospf authentication [message-digest / key-chain <name> / null]` | interface config | نوع المصادقة على الـ Interface | [1.10.b](01-layer3-technologies.md#topic-1.10.b) |
| `ip ospf authentication-key <key>` | interface config | مفتاح النص الواضح (النوع 1) | [1.10.b](01-layer3-technologies.md#topic-1.10.b) |
| `ip ospf message-digest-key <id> md5 <key>` | interface config | مفتاح MD5 | [1.10.b](01-layer3-technologies.md#topic-1.10.b) |
| `cryptographic-algorithm hmac-sha-256` | key config | خوارزمية المفتاح لـ OSPFv2 بسلاسل المفاتيح **⚑ حسب الإصدار** | [1.10.b](01-layer3-technologies.md#topic-1.10.b) |
| `area <id> authentication [message-digest]` | router config | المصادقة لكل Interfaces الـ Area | [1.10.b](01-layer3-technologies.md#topic-1.10.b) |
| `ip ospf bfd` | interface config | تسجيل OSPF في BFD | [1.8](01-layer3-technologies.md#topic-1.8) |
| `passive-interface {default / <if>}` | router config | منع Hello على الـ Interfaces | [1.10.a](01-layer3-technologies.md#topic-1.10.a) |
| `area <id> stub [no-summary]` | router config | Stub Area أو Totally stubby (no-summary على ABR) | [1.10.c](01-layer3-technologies.md#topic-1.10.c) |
| `area <id> nssa [no-summary] [default-information-originate]` | router config | NSSA Area أو Totally NSSA | [1.10.c](01-layer3-technologies.md#topic-1.10.c) |
| `area <transit> virtual-link <peer-rid> [message-digest-key <id> md5 <key>]` | router config | Link افتراضي عبر Area عبور | [1.10.c](01-layer3-technologies.md#topic-1.10.c)، [1.10.b](01-layer3-technologies.md#topic-1.10.b) |
| `auto-cost reference-bandwidth <Mbps>` | router config | الـ Bandwidth المرجعي؛ وحِّده على كل الـ Routers | [1.10.d](01-layer3-technologies.md#topic-1.10.d) |
| `maximum-paths <n>` | router config | عدد مسارات ECMP | [1.10.d](01-layer3-technologies.md#topic-1.10.d) |
| `clear ip ospf process` | Privileged EXEC | إعادة تشغيل OSPF (يقطع الـ Adjacency) | [1.10.a](01-layer3-technologies.md#topic-1.10.a) |
| `show ip ospf [<pid>]` | Privileged EXEC | ملخص العملية: RID والـ Areas وأنواعها والـ Summarization والـ Bandwidth المرجعي | [1.10.c](01-layer3-technologies.md#topic-1.10.c)، [1.5](01-layer3-technologies.md#topic-1.5) |
| `show ip ospf neighbor [detail]` | Privileged EXEC | الـ Neighbors وحالتهم | [1.10.b](01-layer3-technologies.md#topic-1.10.b) |
| `show ip ospf interface [brief] [<if>]` | Privileged EXEC | الـ Area والـ Cost والنوع والـ Timers والمصادقة | [1.10.b](01-layer3-technologies.md#topic-1.10.b)، [1.10.c](01-layer3-technologies.md#topic-1.10.c) |
| `show ip ospf database [router / network / summary / external / nssa-external] [<id>]` | Privileged EXEC | محتوى LSDB حسب نوع LSA | [1.10.c](01-layer3-technologies.md#topic-1.10.c)، [1.4](01-layer3-technologies.md#topic-1.4) |
| `show ip ospf border-routers` | Privileged EXEC | مسارات الوصول إلى ABR وASBR | [1.10.c](01-layer3-technologies.md#topic-1.10.c)، [1.4](01-layer3-technologies.md#topic-1.4) |
| `show ip ospf virtual-links` | Privileged EXEC | حالة الـ Links الافتراضية | [1.10.c](01-layer3-technologies.md#topic-1.10.c) |
| `debug ip ospf adj` | Privileged EXEC | أحداث بناء الـ Adjacency وأسباب فشله | [1.10.b](01-layer3-technologies.md#topic-1.10.b) |
| `debug ip ospf hello` | Privileged EXEC | عدم تطابق الـ Timers والـ Masks في Hello | [1.10.b](01-layer3-technologies.md#topic-1.10.b) |
| `router ospfv3 <pid>` | global config | عملية OSPFv3 بعائلات العناوين **⚑ حسب الإصدار** | [1.10.a](01-layer3-technologies.md#topic-1.10.a) |
| `address-family {ipv4 / ipv6} unicast` | router config (OSPFv3) | عائلة IPv4 أو IPv6 داخل OSPFv3 | [1.10.a](01-layer3-technologies.md#topic-1.10.a) |
| `ospfv3 <pid> {ipv4 / ipv6} area <id>` | interface config | تفعيل OSPFv3 على الـ Interface لكل عائلة | [1.10.a](01-layer3-technologies.md#topic-1.10.a) |
| `ospfv3 network point-to-point` | interface config | نوع شبكة OSPFv3 | [1.10.a](01-layer3-technologies.md#topic-1.10.a) |
| `ospfv3 authentication ipsec spi <spi> sha1 <key>` | interface config | مصادقة OSPFv3 بـ IPsec AH | [1.10.b](01-layer3-technologies.md#topic-1.10.b) |
| `ipv6 router ospf <pid>` / `ipv6 ospf <pid> area <id>` | global / interface config | صيغة OSPFv3 القديمة لـ IPv6 فقط | [1.10.a](01-layer3-technologies.md#topic-1.10.a) |
| `show ospfv3 [<pid>] [ipv4 / ipv6]` | Privileged EXEC | ملخص OSPFv3 لكل عائلة | [1.10.a](01-layer3-technologies.md#topic-1.10.a) |
| `show ospfv3 neighbor` / `show ospfv3 interface brief` / `show ospfv3 database` | Privileged EXEC | الـ Neighbors والـ Interfaces وLSDB في OSPFv3 | [1.10.a](01-layer3-technologies.md#topic-1.10.a) |
| `show ipv6 route ospf` | Privileged EXEC | مسارات OSPFv3 لـ IPv6 | [1.10.a](01-layer3-technologies.md#topic-1.10.a) |
| `debug ospfv3 hello` | Privileged EXEC | مشكلات Hello في OSPFv3 | [1.10.a](01-layer3-technologies.md#topic-1.10.a) |

### A2.10 BGP

انظر: [1.11.a](01-layer3-technologies.md#topic-1.11.a)، [1.11.b](01-layer3-technologies.md#topic-1.11.b)، [1.11.c](01-layer3-technologies.md#topic-1.11.c)، [1.11.d](01-layer3-technologies.md#topic-1.11.d)، [1.11.e](01-layer3-technologies.md#topic-1.11.e).

| الأمر | الوضع (mode) | الوظيفة | القسم |
|---|---|---|---|
| `router bgp <asn>` | global config | عملية BGP (واحدة فقط على الـ Router) | [1.11.a](01-layer3-technologies.md#topic-1.11.a) |
| `bgp router-id <a.b.c.d>` | router config | معرّف BGP | [1.11.a](01-layer3-technologies.md#topic-1.11.a) |
| `no bgp default ipv4-unicast` | router config | عدم تفعيل الـ Neighbors تلقائياً في IPv4؛ يُفعَّل كل Neighbor في عائلته | [1.11.a](01-layer3-technologies.md#topic-1.11.a) |
| `neighbor <ip> remote-as <asn>` | router config | تعريف Neighbor ونوعه (eBGP أو iBGP) | [1.11.a](01-layer3-technologies.md#topic-1.11.a)، [1.11.b](01-layer3-technologies.md#topic-1.11.b) |
| `address-family {ipv4 / ipv6} unicast` | router config | عائلة عناوين BGP | [1.11.a](01-layer3-technologies.md#topic-1.11.a) |
| `neighbor <ip> activate` | af config | تفعيل الـ Neighbor في العائلة | [1.11.a](01-layer3-technologies.md#topic-1.11.a) |
| `network <prefix> [mask <mask>]` | af config | إعلان Prefix موجودة بالطول نفسه في RIB | [1.11.a](01-layer3-technologies.md#topic-1.11.a) |
| `neighbor <ip> update-source <if>` | router config | مصدر Session TCP (Loopback غالباً) | [1.11.b](01-layer3-technologies.md#topic-1.11.b) |
| `neighbor <ip> ebgp-multihop [<ttl>]` | router config | السماح بـ Session eBGP لأكثر من Hop | [1.11.b](01-layer3-technologies.md#topic-1.11.b) |
| `neighbor <ip> disable-connected-check` | router config | Session eBGP بين Loopback مباشرة دون رفع TTL | [1.11.b](01-layer3-technologies.md#topic-1.11.b) |
| `neighbor <ip> ttl-security hops <n>` | router config | حماية GTSM؛ لا تجتمع مع ebgp-multihop | [1.11.b](01-layer3-technologies.md#topic-1.11.b) |
| `neighbor <ip> password <key>` | router config | مصادقة TCP MD5 | [1.11.b](01-layer3-technologies.md#topic-1.11.b) |
| `neighbor <ip> timers <keepalive> <hold>` | router config | Timers Neighbor واحد | [1.11.b](01-layer3-technologies.md#topic-1.11.b) |
| `timers bgp <keepalive> <hold>` | router config | Timers لكل الـ Neighbors (الافتراضي 60 و180) | [1.11.b](01-layer3-technologies.md#topic-1.11.b) |
| `neighbor <ip> next-hop-self` | af config | وضع عنوان الـ Router Hop تالية لـ Neighbors iBGP | [1.11.b](01-layer3-technologies.md#topic-1.11.b) |
| `neighbor <ip> remove-private-as` | af config | حذف الأرقام الخاصة من AS_PATH عند الإعلان | [1.11.b](01-layer3-technologies.md#topic-1.11.b) |
| `bgp asnotation dot` | router config | عرض أرقام AS ذات 4 بايت بالصيغة المنقوطة | [1.11.b](01-layer3-technologies.md#topic-1.11.b) |
| `neighbor <name> peer-group` | router config | إنشاء مجموعة Neighbors | [1.11.b](01-layer3-technologies.md#topic-1.11.b) |
| `neighbor <ip> peer-group <name>` | router config | ضم Neighbor إلى المجموعة | [1.11.b](01-layer3-technologies.md#topic-1.11.b)، [1.11.d](01-layer3-technologies.md#topic-1.11.d) |
| `neighbor <ip> soft-reconfiguration inbound` | af config | حفظ نسخة المسارات الواردة قبل الـ Policy | [1.11.b](01-layer3-technologies.md#topic-1.11.b) |
| `neighbor <ip> route-reflector-client` | af config | جعل الـ Neighbor Client لعاكس المسارات | [1.11.d](01-layer3-technologies.md#topic-1.11.d)، [2.3.d](02-vpn-technologies.md#topic-2.3.d) |
| `bgp cluster-id <id>` | router config | معرّف المجموعة للعاكس | [1.11.d](01-layer3-technologies.md#topic-1.11.d) |
| `neighbor <ip> prefix-list <name> {in / out}` | af config | فلترة بالـ Prefixes | [1.11.e](01-layer3-technologies.md#topic-1.11.e) |
| `neighbor <ip> distribute-list <acl> {in / out}` | af config | فلترة بـ ACL | [1.11.e](01-layer3-technologies.md#topic-1.11.e) |
| `neighbor <ip> filter-list <n> {in / out}` | af config | فلترة بـ AS-path access list | [1.11.e](01-layer3-technologies.md#topic-1.11.e) |
| `neighbor <ip> route-map <name> {in / out}` | af config | تطبيق Policy على الـ Neighbor | [1.11.c](01-layer3-technologies.md#topic-1.11.c)، [1.11.e](01-layer3-technologies.md#topic-1.11.e) |
| `neighbor <ip> maximum-prefix <n>` | af config | حد أقصى للـ Prefixes المقبولة | [1.11.e](01-layer3-technologies.md#topic-1.11.e) |
| `neighbor <ip> weight <n>` | af config | Weight لكل مسارات Neighbor | [1.11.e](01-layer3-technologies.md#topic-1.11.e) |
| `neighbor <ip> send-community [both / extended]` | af config | إرسال المجتمعات العادية أو الممتدة | [1.11.e](01-layer3-technologies.md#topic-1.11.e)، [2.2](02-vpn-technologies.md#topic-2.2) |
| `ip as-path access-list <n> {permit / deny} <regex>` | global config | مطابقة AS_PATH بتعبير نمطي | [1.11.e](01-layer3-technologies.md#topic-1.11.e) |
| `ip community-list <n/name> {permit / deny} <value>` | global config | مطابقة المجتمعات | [1.11.e](01-layer3-technologies.md#topic-1.11.e) |
| `ip bgp-community new-format` | global config | عرض المجتمعات بصيغة AS:NN | [1.11.e](01-layer3-technologies.md#topic-1.11.e) |
| `set local-preference <n>` | route-map config | تغيير LOCAL_PREF (الافتراضي 100) | [1.11.c](01-layer3-technologies.md#topic-1.11.c)، [1.11.e](01-layer3-technologies.md#topic-1.11.e) |
| `set weight <n>` | route-map config | تغيير Weight محلياً | [1.11.e](01-layer3-technologies.md#topic-1.11.e) |
| `set as-path prepend <asn> [<asn>...]` | route-map config | إطالة AS_PATH للتأثير على الحركة الواردة | [1.11.e](01-layer3-technologies.md#topic-1.11.e) |
| `set community {<aa:nn> / no-export / no-advertise} [additive]` | route-map config | Tag المسار بمجتمع | [1.11.e](01-layer3-technologies.md#topic-1.11.e) |
| `set ipv6 next-hop <global-ip>` | route-map config | تعيين IPv6 Hop عامة | [1.11.a](01-layer3-technologies.md#topic-1.11.a) |
| `bgp default local-preference <n>` | router config | تغيير LOCAL_PREF الافتراضية | [1.11.e](01-layer3-technologies.md#topic-1.11.e) |
| `bgp always-compare-med` | router config | مقارنة MED بين أنظمة مختلفة | [1.11.c](01-layer3-technologies.md#topic-1.11.c) |
| `bgp bestpath med missing-as-worst` | router config | اعتبار غياب MED أسوأ قيمة | [1.11.c](01-layer3-technologies.md#topic-1.11.c) |
| `bgp bestpath as-path ignore` | router config | تجاهل طول AS_PATH (أمر مخفي، للمختبر فقط) **⚑ حسب الإصدار** | [1.11.c](01-layer3-technologies.md#topic-1.11.c) |
| `bgp bestpath compare-routerid` | router config | كسر تعادل eBGP بأقل Router ID بدل الأقدم | [1.11.c](01-layer3-technologies.md#topic-1.11.c) |
| `maximum-paths [ibgp] <n>` | af config | الـ Load Balancing على عدة مسارات BGP | [1.11.c](01-layer3-technologies.md#topic-1.11.c) |
| `bgp listen range <prefix>/<len> peer-group <name>` | router config | قبول Neighbors ديناميكيين من نطاق | [2.3.d](02-vpn-technologies.md#topic-2.3.d) |
| `bgp listen limit <n>` | router config | الحد الأقصى للـ Neighbors الديناميكيين | [2.3.d](02-vpn-technologies.md#topic-2.3.d) |
| `clear ip bgp {* / <ip>}` | Privileged EXEC | إعادة ضبط صلبة تُسقط الـ Session | [1.11.b](01-layer3-technologies.md#topic-1.11.b) |
| `clear ip bgp {* / <ip>} soft [in / out]` | Privileged EXEC | تطبيق الـ Policy دون إسقاط الـ Session | [1.11.c](01-layer3-technologies.md#topic-1.11.c)، [1.11.e](01-layer3-technologies.md#topic-1.11.e) |
| `show ip bgp summary / show bgp {ipv4 / ipv6} unicast summary` | Privileged EXEC | الـ Neighbors وحالتهم وعدد الـ Prefixes | [1.11.a](01-layer3-technologies.md#topic-1.11.a)، [1.11.b](01-layer3-technologies.md#topic-1.11.b) |
| `show ip bgp [<prefix>] / show bgp ipv6 unicast [<prefix>]` | Privileged EXEC | جدول BGP أو كل المسارات لـ Prefix مع السمات وسبب الأفضلية | [1.11.c](01-layer3-technologies.md#topic-1.11.c) |
| `show ip bgp neighbors <ip>` | Privileged EXEC | الحالة والـ Timers والقدرات والـ Policies وسبب آخر سقوط | [1.11.b](01-layer3-technologies.md#topic-1.11.b) |
| `show ip bgp neighbors <ip> {received-routes / routes / advertised-routes}` | Privileged EXEC | ما استُلم قبل الـ Policy وما قُبل بعدها وما أُعلن | [1.11.b](01-layer3-technologies.md#topic-1.11.b)، [1.11.e](01-layer3-technologies.md#topic-1.11.e) |
| `show ip bgp regexp <regex>` | Privileged EXEC | اختبار تعبير نمطي على جدول BGP | [1.11.e](01-layer3-technologies.md#topic-1.11.e) |
| `show ip bgp community <value>` | Privileged EXEC | المسارات التي تحمل مجتمعاً | [1.11.e](01-layer3-technologies.md#topic-1.11.e) |
| `show ip bgp peer-group <name>` | Privileged EXEC | إعدادات المجموعة وأعضاؤها | [2.3.d](02-vpn-technologies.md#topic-2.3.d) |
| `debug ip bgp [<ip>]` | Privileged EXEC | أحداث الـ Session والأخطاء | [1.11.b](01-layer3-technologies.md#topic-1.11.b) |

### A2.11 MPLS وL3VPN

انظر: [2.1](02-vpn-technologies.md#topic-2.1)، [2.2](02-vpn-technologies.md#topic-2.2).

| الأمر | الوضع (mode) | الوظيفة | القسم |
|---|---|---|---|
| `ip cef` | global config | تفعيل CEF (افتراضي) ؛ شرط لـ MPLS وuRPF | [2.1](02-vpn-technologies.md#topic-2.1)، [3.2.c](03-infrastructure-security.md#topic-3.2.c) |
| `mpls label protocol ldp` | global / interface config | اختيار LDP (الافتراضي في IOS الحديث) | [2.1](02-vpn-technologies.md#topic-2.1) |
| `mpls ldp router-id <if> [force]` | global config | معرّف LDP من Loopback | [2.1](02-vpn-technologies.md#topic-2.1) |
| `mpls ip` | interface config | تفعيل MPLS وLDP على الـ Interface | [2.1](02-vpn-technologies.md#topic-2.1) |
| `mpls ldp autoconfig [area <id>]` | router config (OSPF) | تفعيل LDP على كل OSPF Interfaces | [2.1](02-vpn-technologies.md#topic-2.1) |
| `show mpls interfaces` | Privileged EXEC | الـ Interfaces المفعّل عليها MPLS | [2.1](02-vpn-technologies.md#topic-2.1) |
| `show mpls ldp discovery` | Privileged EXEC | الـ Neighbor Discovery بـ Hello | [2.1](02-vpn-technologies.md#topic-2.1) |
| `show mpls ldp neighbor` | Privileged EXEC | LDP Sessions وعناوين النقل | [2.1](02-vpn-technologies.md#topic-2.1) |
| `show mpls ldp bindings [<prefix> <len>]` | Privileged EXEC | جدول LIB | [2.1](02-vpn-technologies.md#topic-2.1) |
| `show mpls forwarding-table [<prefix> <len>]` | Privileged EXEC | جدول LFIB: الملصق الداخل والخارج وPop Label | [2.1](02-vpn-technologies.md#topic-2.1)، [2.2](02-vpn-technologies.md#topic-2.2) |
| `show ip cef <prefix> detail` | Privileged EXEC | إدخال FIB مع الملصقات المفروضة | [2.1](02-vpn-technologies.md#topic-2.1) |
| `route-target {import / export / both} <asn:nn>` | vrf af config | قيم RT للاستيراد والتصدير | [2.2](02-vpn-technologies.md#topic-2.2) |
| `address-family vpnv4` | router config (BGP) | عائلة VPNv4 بين PE | [2.2](02-vpn-technologies.md#topic-2.2) |
| `neighbor <ip> send-community extended` | af config (vpnv4) | إرسال RT؛ دونه لا تُستورد المسارات | [2.2](02-vpn-technologies.md#topic-2.2) |
| `redistribute <protocol>` | af config (ipv4 vrf) | إدخال مسارات PE-CE في MP-BGP | [2.2](02-vpn-technologies.md#topic-2.2) |
| `show bgp vpnv4 unicast {all / vrf <name>} [summary / <prefix>]` | Privileged EXEC | مسارات VPNv4 وRT وملصق VPN | [2.2](02-vpn-technologies.md#topic-2.2)، [1.11.a](01-layer3-technologies.md#topic-1.11.a) |
| `show ip bgp vpnv4 vrf <name>` | Privileged EXEC | الصيغة الأقدم للعرض نفسه | [1.11.a](01-layer3-technologies.md#topic-1.11.a) |

### A2.12 DMVPN: GRE وmGRE وNHRP

انظر: [2.3.a](02-vpn-technologies.md#topic-2.3.a)، [2.3.b](02-vpn-technologies.md#topic-2.3.b)، [2.3.d](02-vpn-technologies.md#topic-2.3.d)، [2.3.e](02-vpn-technologies.md#topic-2.3.e).

| الأمر | الوضع (mode) | الوظيفة | القسم |
|---|---|---|---|
| `interface Tunnel<n>` | global config | إنشاء Interface Tunnel | [2.3.a](02-vpn-technologies.md#topic-2.3.a) |
| `tunnel source <if/ip>` | interface config (tunnel) | مصدر الـ Tunnel على الشبكة الحاملة | [2.3.a](02-vpn-technologies.md#topic-2.3.a) |
| `tunnel destination <ip>` | interface config (tunnel) | وجهة GRE Tunnel نقطة إلى نقطة | [2.3.a](02-vpn-technologies.md#topic-2.3.a) |
| `tunnel mode gre ip` | interface config (tunnel) | GRE نقطة إلى نقطة (الافتراضي) | [2.3.a](02-vpn-technologies.md#topic-2.3.a) |
| `tunnel mode gre multipoint` | interface config (tunnel) | mGRE دون وجهة ثابتة | [2.3.a](02-vpn-technologies.md#topic-2.3.a) |
| `tunnel key <n>` | interface config (tunnel) | مفتاح GRE؛ يجب تطابقه | [2.3.a](02-vpn-technologies.md#topic-2.3.a) |
| `tunnel vrf <name>` | interface config (tunnel) | جعل الشبكة الحاملة داخل VRF | [2.3.a](02-vpn-technologies.md#topic-2.3.a) |
| `keepalive <s> <retries>` | interface config (tunnel) | Keepalive لـ GRE Tunnel نقطة إلى نقطة | [2.3.a](02-vpn-technologies.md#topic-2.3.a) |
| `ip mtu 1400` | interface config (tunnel) | MTU مناسب بعد GRE Headers وIPsec | [2.3.a](02-vpn-technologies.md#topic-2.3.a)، [2.3.c](02-vpn-technologies.md#topic-2.3.c) |
| `ip tcp adjust-mss 1360` | interface config | خفض MSS لمنع التجزئة | [2.3.a](02-vpn-technologies.md#topic-2.3.a)، [2.3.c](02-vpn-technologies.md#topic-2.3.c) |
| `ip nhrp network-id <n>` | interface config (tunnel) | تفعيل NHRP على الـ Tunnel | [2.3.a](02-vpn-technologies.md#topic-2.3.a)، [2.3.b](02-vpn-technologies.md#topic-2.3.b) |
| `ip nhrp authentication <string>` | interface config (tunnel) | نص مصادقة NHRP (حتى 8 أحرف، غير مشفر) | [2.3.b](02-vpn-technologies.md#topic-2.3.b) |
| `ip nhrp holdtime <s>` | interface config (tunnel) | صلاحية الإدخالات المعلنة | [2.3.b](02-vpn-technologies.md#topic-2.3.b) |
| `ip nhrp map multicast dynamic` | interface config (المحور) | نسخ الـ Multicast إلى كل فرع مسجل | [2.3.b](02-vpn-technologies.md#topic-2.3.b)، [2.3.d](02-vpn-technologies.md#topic-2.3.d) |
| `ip nhrp nhs <hub-tunnel-ip> nbma <hub-nbma-ip> [multicast]` | interface config (الفرع) | تعريف المحور بسطر واحد **⚑ حسب الإصدار** | [2.3.a](02-vpn-technologies.md#topic-2.3.a)، [2.3.b](02-vpn-technologies.md#topic-2.3.b) |
| `ip nhrp map <tunnel-ip> <nbma-ip>` | interface config (الفرع) | ربط ثابت (الصيغة القديمة) | [2.3.b](02-vpn-technologies.md#topic-2.3.b) |
| `ip nhrp map multicast <nbma-ip>` | interface config (الفرع) | إرسال الـ Multicast إلى المحور (الصيغة القديمة) | [2.3.b](02-vpn-technologies.md#topic-2.3.b) |
| `ip nhrp nhs <hub-tunnel-ip>` | interface config (الفرع) | تعريف الـ Server (الصيغة القديمة) | [2.3.b](02-vpn-technologies.md#topic-2.3.b) |
| `ip nhrp registration no-unique` | interface config (الفرع) | قبول تغير عنوان NBMA للفرع (DHCP) | [2.3.b](02-vpn-technologies.md#topic-2.3.b) |
| `ip nhrp registration timeout <s>` | interface config (الفرع) | فاصل إعادة التسجيل | [2.3.b](02-vpn-technologies.md#topic-2.3.b) |
| `ip nhrp redirect` | interface config (المحور) | إرسال Traffic Indication (الطور الثالث) | [2.3.e](02-vpn-technologies.md#topic-2.3.e) |
| `ip nhrp shortcut` | interface config (الفرع) | تثبيت مسارات NHRP المختصرة (الطور الثالث) | [2.3.e](02-vpn-technologies.md#topic-2.3.e) |
| `show dmvpn [detail]` | Privileged EXEC | الـ Peers وعناوين NBMA والـ Tunnel والحالة والسمات | [2.3.b](02-vpn-technologies.md#topic-2.3.b)، [2.3.e](02-vpn-technologies.md#topic-2.3.e) |
| `show ip nhrp [<prefix>]` | Privileged EXEC | جدول NHRP وأعلامه | [2.3.b](02-vpn-technologies.md#topic-2.3.b)، [2.3.e](02-vpn-technologies.md#topic-2.3.e) |
| `show ip nhrp nhs detail` | Privileged EXEC | حالة الـ Server كما يراها الفرع | [2.3.b](02-vpn-technologies.md#topic-2.3.b) |
| `show ip nhrp multicast` | Privileged EXEC | قائمة النسخ للـ Multicast | [2.3.d](02-vpn-technologies.md#topic-2.3.d) |
| `show ip nhrp traffic` | Privileged EXEC | عدادات رسائل NHRP ومنها Redirect وResolution | [2.3.b](02-vpn-technologies.md#topic-2.3.b)، [2.3.e](02-vpn-technologies.md#topic-2.3.e) |
| `show ip route nhrp` | Privileged EXEC | المسارات H التي ثبتها NHRP | [2.3.e](02-vpn-technologies.md#topic-2.3.e) |
| `clear ip nhrp` | Privileged EXEC | حذف الإدخالات الديناميكية | [2.3.b](02-vpn-technologies.md#topic-2.3.b) |
| `debug nhrp [packet]` | Privileged EXEC | رسائل التسجيل والحل | [2.3.b](02-vpn-technologies.md#topic-2.3.b)، [2.3.e](02-vpn-technologies.md#topic-2.3.e) |

### A2.13 IPsec لحماية DMVPN

انظر: [2.3.c](02-vpn-technologies.md#topic-2.3.c).

| الأمر | الوضع (mode) | الوظيفة | القسم |
|---|---|---|---|
| `crypto isakmp policy <priority>` | global config | IKEv1 Policy للمرحلة الأولى | [2.3.c](02-vpn-technologies.md#topic-2.3.c) |
| `encryption aes 256` | isakmp policy config | خوارزمية التشفير | [2.3.c](02-vpn-technologies.md#topic-2.3.c) |
| `hash sha256` | isakmp policy config | خوارزمية السلامة | [2.3.c](02-vpn-technologies.md#topic-2.3.c) |
| `authentication pre-share` | isakmp policy config | المصادقة بمفتاح مشترك | [2.3.c](02-vpn-technologies.md#topic-2.3.c) |
| `group 14` | isakmp policy config | مجموعة Diffie-Hellman | [2.3.c](02-vpn-technologies.md#topic-2.3.c) |
| `crypto isakmp key <key> address 0.0.0.0 0.0.0.0` | global config | مفتاح عام لكل الـ Peers (في المختبر CHANGE_ME_LAB_ONLY) | [2.3.c](02-vpn-technologies.md#topic-2.3.c) |
| `crypto isakmp keepalive <s> <retry> [periodic]` | global config | كشف الـ Peer الميت DPD | [2.3.c](02-vpn-technologies.md#topic-2.3.c) |
| `crypto ipsec transform-set <name> esp-aes 256 esp-sha256-hmac` | global config | خوارزميات المرحلة الثانية | [2.3.c](02-vpn-technologies.md#topic-2.3.c) |
| `mode transport` | transform-set config | نمط النقل لتوفير الـ Header | [2.3.c](02-vpn-technologies.md#topic-2.3.c) |
| `crypto ipsec profile <name>` | global config | ملف IPsec للـ Tunnel | [2.3.c](02-vpn-technologies.md#topic-2.3.c) |
| `set transform-set <name>` | ipsec profile config | ربط مجموعة التحويل | [2.3.c](02-vpn-technologies.md#topic-2.3.c) |
| `set ikev2-profile <name>` | ipsec profile config | استخدام IKEv2 بدل IKEv1 | [2.3.c](02-vpn-technologies.md#topic-2.3.c) |
| `tunnel protection ipsec profile <name> [shared]` | interface config (tunnel) | حماية الـ Tunnel؛ shared عند تعدد الـ Tunnels على المصدر نفسه | [2.3.c](02-vpn-technologies.md#topic-2.3.c) |
| `show crypto isakmp sa` | Privileged EXEC | ارتباطات المرحلة الأولى (QM_IDLE سليمة) | [2.3.c](02-vpn-technologies.md#topic-2.3.c) |
| `show crypto ipsec sa` | Privileged EXEC | ارتباطات المرحلة الثانية وعدادات encaps/decaps | [2.3.c](02-vpn-technologies.md#topic-2.3.c)، [1.10.b](01-layer3-technologies.md#topic-1.10.b) |
| `show crypto session [detail]` | Privileged EXEC | ملخص الـ Sessions لكل Peer | [2.3.c](02-vpn-technologies.md#topic-2.3.c) |
| `show crypto socket` | Privileged EXEC | ربط الـ Tunnel بمقابس IPsec | [2.3.c](02-vpn-technologies.md#topic-2.3.c) |
| `show crypto isakmp policy` / `show crypto ipsec transform-set` | Privileged EXEC | الـ Policies المضبوطة | [2.3.c](02-vpn-technologies.md#topic-2.3.c) |
| `debug crypto isakmp` / `debug crypto ipsec` | Privileged EXEC | أسباب فشل التفاوض | [2.3.c](02-vpn-technologies.md#topic-2.3.c) |
| `clear crypto session` | Privileged EXEC | إعادة بناء الـ Sessions | [2.3.c](02-vpn-technologies.md#topic-2.3.c) |

### A2.14 AAA

انظر: [3.1](03-infrastructure-security.md#topic-3.1).

| الأمر | الوضع (mode) | الوظيفة | القسم |
|---|---|---|---|
| `aaa new-model` | global config | تفعيل AAA؛ يغير سلوك الخطوط فوراً فاضبط حساباً محلياً أولاً | [3.1](03-infrastructure-security.md#topic-3.1)، [4.1.a](04-infrastructure-services.md#topic-4.1.a) |
| `username <user> privilege 15 algorithm-type scrypt secret <pass>` | global config | حساب محلي بتجزئة قوية **⚑ حسب الإصدار** | [3.1](03-infrastructure-security.md#topic-3.1)، [4.1.a](04-infrastructure-services.md#topic-4.1.a) |
| `tacacs server <name>` | global config | تعريف Server TACACS+ | [3.1](03-infrastructure-security.md#topic-3.1) |
| `radius server <name>` | global config | تعريف RADIUS Server | [3.1](03-infrastructure-security.md#topic-3.1) |
| `address ipv4 <ip> [auth-port 1812 acct-port 1813]` | server config | عنوان الـ Server (وRADIUS Ports) | [3.1](03-infrastructure-security.md#topic-3.1) |
| `key <key>` | server config | المفتاح المشترك مع الـ Server (في المختبر CHANGE_ME_LAB_ONLY) | [3.1](03-infrastructure-security.md#topic-3.1) |
| `aaa group server {tacacs+ / radius} <name>` | global config | مجموعة Servers | [3.1](03-infrastructure-security.md#topic-3.1) |
| `server name <name>` | server-group config | ضم Server إلى المجموعة | [3.1](03-infrastructure-security.md#topic-3.1) |
| `ip tacacs source-interface <if>` / `ip radius source-interface <if>` | global / server-group config | عنوان المصدر الذي يعرفه الـ Server | [3.1](03-infrastructure-security.md#topic-3.1) |
| `aaa authentication login {default / <list>} <methods>` | global config | قائمة طرق المصادقة، مثل group TAC-GRP local | [3.1](03-infrastructure-security.md#topic-3.1)، [4.1.b](04-infrastructure-services.md#topic-4.1.b) |
| `aaa authentication enable default <methods>` | global config | مصادقة أمر enable | [3.1](03-infrastructure-security.md#topic-3.1) |
| `aaa authorization exec {default / <list>} <methods> [if-authenticated]` | global config | تفويض exec ومستوى الصلاحية | [3.1](03-infrastructure-security.md#topic-3.1)، [4.1.b](04-infrastructure-services.md#topic-4.1.b) |
| `aaa authorization commands <level> {default / <list>} <methods>` | global config | تفويض كل أمر بمستوى معين | [3.1](03-infrastructure-security.md#topic-3.1) |
| `aaa authorization console` | global config | تطبيق التفويض على الـ Console أيضاً | [3.1](03-infrastructure-security.md#topic-3.1) |
| `aaa authorization config-commands` | global config | تفويض أوامر الإعداد | [3.1](03-infrastructure-security.md#topic-3.1) |
| `aaa accounting {exec / commands <level>} <list> start-stop <methods>` | global config | محاسبة الـ Sessions والأوامر | [3.1](03-infrastructure-security.md#topic-3.1) |
| `login authentication <list>` | line config | ربط قائمة المصادقة بالخط | [3.1](03-infrastructure-security.md#topic-3.1)، [4.1.a](04-infrastructure-services.md#topic-4.1.a) |
| `authorization {exec / commands <level>} <list>` | line config | ربط قوائم التفويض بالخط | [3.1](03-infrastructure-security.md#topic-3.1) |
| `accounting {exec / commands <level>} <list>` | line config | ربط قوائم المحاسبة بالخط | [3.1](03-infrastructure-security.md#topic-3.1) |
| `test aaa group <group> <user> <pass> legacy` | Privileged EXEC | اختبار المصادقة مع الـ Server مباشرة | [3.1](03-infrastructure-security.md#topic-3.1) |
| `show tacacs` | Privileged EXEC | إحصاءات اتصال Servers TACACS+ | [3.1](03-infrastructure-security.md#topic-3.1) |
| `show aaa servers` | Privileged EXEC | حالة كل Server وعدادات الطلبات والأخطاء | [3.1](03-infrastructure-security.md#topic-3.1) |
| `debug aaa authentication` / `debug aaa authorization` | Privileged EXEC | نتيجة كل طريقة PASS وFAIL وERROR | [3.1](03-infrastructure-security.md#topic-3.1)، [4.1.b](04-infrastructure-services.md#topic-4.1.b) |
| `debug tacacs` / `debug radius` | Privileged EXEC | الحوار مع الـ Server | [3.1](03-infrastructure-security.md#topic-3.1) |

### A2.15 قوائم التحكم بالوصول في IPv4 وIPv6 وuRPF

انظر: [3.2.a](03-infrastructure-security.md#topic-3.2.a)، [3.2.b](03-infrastructure-security.md#topic-3.2.b)، [3.2.c](03-infrastructure-security.md#topic-3.2.c).

| الأمر | الوضع (mode) | الوظيفة | القسم |
|---|---|---|---|
| `ip access-list {standard / extended} <name>` | global config | قائمة مسماة | [3.2.a](03-infrastructure-security.md#topic-3.2.a) |
| `access-list <n> {permit / deny} <...>` | global config | قائمة مرقمة | [1.1](01-layer3-technologies.md#topic-1.1)، [3.2.a](03-infrastructure-security.md#topic-3.2.a) |
| `[<seq>] {permit / deny} <proto> <src> <dst> [eq <port>] [time-range <name>] [log]` | acl config | قاعدة موسعة؛ الرقم الاختياري لإدراجها في مكان معين | [3.2.a](03-infrastructure-security.md#topic-3.2.a) |
| `remark <text>` | acl config | تعليق داخل القائمة | [3.2.a](03-infrastructure-security.md#topic-3.2.a) |
| `ip access-list resequence <name> <start> <step>` | global config | إعادة ترقيم القواعد | [3.2.a](03-infrastructure-security.md#topic-3.2.a) |
| `ip access-group <acl> {in / out}` | interface config | تطبيق القائمة على الـ Interface | [3.2.a](03-infrastructure-security.md#topic-3.2.a) |
| `time-range <name>` | global config | إنشاء نطاق وقت | [3.2.a](03-infrastructure-security.md#topic-3.2.a) |
| `periodic {weekdays / weekend / daily / <day>} <hh:mm> to <hh:mm>` | time-range config | فترة متكررة | [3.2.a](03-infrastructure-security.md#topic-3.2.a) |
| `absolute [start <time> <date>] [end <time> <date>]` | time-range config | فترة مطلقة | [3.2.a](03-infrastructure-security.md#topic-3.2.a) |
| `clock timezone <name> <hours> <minutes>` | global config | المنطقة الزمنية للجهاز | [3.2.a](03-infrastructure-security.md#topic-3.2.a)، [4.3](04-infrastructure-services.md#topic-4.3) |
| `ntp server <ip>` | global config | مزامنة الوقت | [3.2.a](03-infrastructure-security.md#topic-3.2.a)، [4.3](04-infrastructure-services.md#topic-4.3) |
| `show ip access-lists [<name>]` | Privileged EXEC | القواعد وعدادات المطابقة وحالة الوقت | [3.2.a](03-infrastructure-security.md#topic-3.2.a) |
| `show time-range` | Privileged EXEC | النطاقات وهل هي نشطة الآن | [3.2.a](03-infrastructure-security.md#topic-3.2.a) |
| `show clock detail` / `show ntp status` / `show ntp associations` | Privileged EXEC | صحة الوقت ومصدره | [3.2.a](03-infrastructure-security.md#topic-3.2.a)، [4.3](04-infrastructure-services.md#topic-4.3) |
| `show ip interface <if>` | Privileged EXEC | القوائم المطبقة وuRPF وعنوان المساعد | [3.2.a](03-infrastructure-security.md#topic-3.2.a)، [3.2.c](03-infrastructure-security.md#topic-3.2.c)، [4.4](04-infrastructure-services.md#topic-4.4) |
| `clear ip access-list counters [<name>]` | Privileged EXEC | تصفير العدادات قبل الاختبار | [3.2.a](03-infrastructure-security.md#topic-3.2.a) |
| `ipv6 access-list <name>` | global config | قائمة IPv6 (مسماة دائماً) | [3.2.b](03-infrastructure-security.md#topic-3.2.b) |
| `[sequence <n>] {permit / deny} <proto> <src/len> <dst/len> [<icmp-type>]` | ipv6 acl config | قاعدة IPv6 مثل permit icmp any any nd-na | [3.2.b](03-infrastructure-security.md#topic-3.2.b) |
| `ipv6 traffic-filter <name> {in / out}` | interface config | تطبيق القائمة على الـ Interface | [3.2.b](03-infrastructure-security.md#topic-3.2.b) |
| `ipv6 access-class <name> in` | line config | تقييد دخول VTY عبر IPv6 | [3.2.b](03-infrastructure-security.md#topic-3.2.b)، [4.1.a](04-infrastructure-services.md#topic-4.1.a) |
| `show ipv6 access-list [<name>]` | Privileged EXEC | القواعد والعدادات وأرقام التسلسل | [3.2.b](03-infrastructure-security.md#topic-3.2.b) |
| `show ipv6 interface <if>` | Privileged EXEC | القوائم المطبقة وعناوين الـ Interface | [3.2.b](03-infrastructure-security.md#topic-3.2.b) |
| `clear ipv6 access-list [<name>]` | Privileged EXEC | تصفير العدادات | [3.2.b](03-infrastructure-security.md#topic-3.2.b) |
| `ip verify unicast source reachable-via rx [allow-default] [<acl>]` | interface config | uRPF الصارم | [3.2.c](03-infrastructure-security.md#topic-3.2.c) |
| `ip verify unicast source reachable-via any [allow-default] [<acl>]` | interface config | uRPF المرن | [3.2.c](03-infrastructure-security.md#topic-3.2.c) |
| `ip verify unicast reverse-path` | interface config | الصيغة القديمة للنمط الصارم **⚑ حسب الإصدار** | [3.2.c](03-infrastructure-security.md#topic-3.2.c) |
| `ipv6 verify unicast source reachable-via {rx / any}` | interface config | uRPF لـ IPv6 | [3.2.c](03-infrastructure-security.md#topic-3.2.c) |
| `show ip traffic` | Privileged EXEC | عداد unicast RPF وأسباب الإسقاط العامة | [3.2.c](03-infrastructure-security.md#topic-3.2.c) |
| `show ip cef <source-ip>` | Privileged EXEC | ما يراه uRPF في FIB لعنوان المصدر | [3.2.c](03-infrastructure-security.md#topic-3.2.c) |

### A2.16 CoPP

انظر: [3.3](03-infrastructure-security.md#topic-3.3).

| الأمر | الوضع (mode) | الوظيفة | القسم |
|---|---|---|---|
| `class-map [match-all / match-any] <name>` | global config | فئة حركة | [3.3](03-infrastructure-security.md#topic-3.3) |
| `match access-group name <acl>` | class-map config | مطابقة بقائمة ACL مسماة | [3.3](03-infrastructure-security.md#topic-3.3) |
| `policy-map <name>` | global config | Policy | [3.3](03-infrastructure-security.md#topic-3.3) |
| `class {<name> / class-default}` | policy-map config | اختيار فئة داخل الـ Policy | [3.3](03-infrastructure-security.md#topic-3.3) |
| `police <bps> conform-action <action> exceed-action <action>` | policy-map class config | تقييد المعدل | [3.3](03-infrastructure-security.md#topic-3.3) |
| `control-plane` | global config | الدخول إلى Interface الـ Control Plane | [3.3](03-infrastructure-security.md#topic-3.3) |
| `service-policy input <policy>` | control-plane config | تطبيق CoPP | [3.3](03-infrastructure-security.md#topic-3.3) |
| `show policy-map control-plane` | Privileged EXEC | عدادات كل فئة: الملتزم والزائد والمسقط | [3.3](03-infrastructure-security.md#topic-3.3) |
| `clear control-plane *` | Privileged EXEC | تصفير عدادات CoPP **⚑ حسب الإصدار** | [3.3](03-infrastructure-security.md#topic-3.3) |
| `show processes cpu sorted` / `show processes cpu history` | Privileged EXEC | حمل المعالج قبل CoPP وبعده | [3.3](03-infrastructure-security.md#topic-3.3)، [1.8](01-layer3-technologies.md#topic-1.8) |

### A2.17 أمان الحافة الأولى في IPv6

انظر: [3.4](03-infrastructure-security.md#topic-3.4).

| الأمر | الوضع (mode) | الوظيفة | القسم |
|---|---|---|---|
| `device-tracking policy <name>` | global config | Policy تتبع الأجهزة (SISF) **⚑ حسب الإصدار** | [3.4](03-infrastructure-security.md#topic-3.4) |
| `security-level {glean / guard / inspect}` | device-tracking config | مستوى الحماية | [3.4](03-infrastructure-security.md#topic-3.4) |
| `tracking enable` | device-tracking config | تفعيل تتبع حياة الإدخالات | [3.4](03-infrastructure-security.md#topic-3.4) |
| `device-tracking attach-policy <name>` | interface / vlan config | ربط الـ Policy | [3.4](03-infrastructure-security.md#topic-3.4) |
| `ipv6 nd raguard policy <name>` | global config | Policy RA Guard | [3.4](03-infrastructure-security.md#topic-3.4) |
| `device-role {host / router}` | raguard policy config | دور الـ Port | [3.4](03-infrastructure-security.md#topic-3.4) |
| `router-preference maximum {high / medium / low}` | raguard policy config | الحد الأقصى لأولوية الـ Router المقبولة | [3.4](03-infrastructure-security.md#topic-3.4) |
| `ipv6 nd raguard attach-policy <name>` | interface config | ربط RA Guard | [3.4](03-infrastructure-security.md#topic-3.4) |
| `ipv6 dhcp guard policy <name>` | global config | Policy DHCPv6 Guard | [3.4](03-infrastructure-security.md#topic-3.4) |
| `device-role {client / server}` | dhcp guard policy config | دور الـ Port | [3.4](03-infrastructure-security.md#topic-3.4) |
| `ipv6 dhcp guard attach-policy <name>` | interface config | ربط DHCPv6 Guard | [3.4](03-infrastructure-security.md#topic-3.4) |
| `show device-tracking database` | Privileged EXEC | جدول الربط | [3.4](03-infrastructure-security.md#topic-3.4) |
| `show device-tracking policies` | Privileged EXEC | الـ Policies وأين طُبقت | [3.4](03-infrastructure-security.md#topic-3.4) |
| `show device-tracking counters [interface <if>]` | Privileged EXEC | عدادات الرسائل المسقطة **⚑ حسب الإصدار** | [3.4](03-infrastructure-security.md#topic-3.4) |
| `show ipv6 nd raguard policy <name>` / `show ipv6 dhcp guard policy <name>` | Privileged EXEC | تفاصيل الـ Policy | [3.4](03-infrastructure-security.md#topic-3.4) |
| `show ipv6 neighbor binding` | Privileged EXEC | جدول الربط بالصيغة الأقدم **⚑ حسب الإصدار** | [3.4](03-infrastructure-security.md#topic-3.4) |

### A2.18 الوصول الإداري: الكونسول وVTY وSSH وHTTP(S) وSCP

انظر: [4.1.a](04-infrastructure-services.md#topic-4.1.a)، [4.1.b](04-infrastructure-services.md#topic-4.1.b).

| الأمر | الوضع (mode) | الوظيفة | القسم |
|---|---|---|---|
| `line con 0` / `line aux 0` / `line vty 0 15` | global config | الدخول إلى إعدادات الخطوط | [4.1.a](04-infrastructure-services.md#topic-4.1.a) |
| `login local` | line config | المصادقة بالحسابات المحلية (دون AAA) | [4.1.a](04-infrastructure-services.md#topic-4.1.a) |
| `exec-timeout <min> <sec>` | line config | قطع الـ Session الخاملة؛ 0 0 يعطله | [4.1.a](04-infrastructure-services.md#topic-4.1.a) |
| `logging synchronous` | line config | منع رسائل السجل من مقاطعة ما تكتبه | [4.1.a](04-infrastructure-services.md#topic-4.1.a) |
| `no exec` | line config | منع بدء Session على الخط (AUX مثلاً) | [4.1.a](04-infrastructure-services.md#topic-4.1.a) |
| `transport input {ssh / telnet / none / all}` | line config | البروتوكولات المسموح بها للدخول | [4.1.a](04-infrastructure-services.md#topic-4.1.a)، [4.1.b](04-infrastructure-services.md#topic-4.1.b) |
| `transport output` / `transport preferred none` | line config | بروتوكولات الخروج وعدم محاولة Telnet عند كتابة اسم خاطئ | [4.1.a](04-infrastructure-services.md#topic-4.1.a) |
| `access-class <acl> {in / out}` | line config | تقييد عناوين المصدر للدخول أو الوجهة للخروج | [4.1.a](04-infrastructure-services.md#topic-4.1.a) |
| `privilege level <0-15>` | line config | مستوى الصلاحية الافتراضي على الخط | [4.1.a](04-infrastructure-services.md#topic-4.1.a) |
| `login block-for <s> attempts <n> within <s>` | global config | تفعيل Quiet mode بعد محاولات فاشلة | [4.1.a](04-infrastructure-services.md#topic-4.1.a) |
| `login quiet-mode access-class <acl>` | global config | استثناء مضيفي الإدارة أثناء Quiet mode | [4.1.a](04-infrastructure-services.md#topic-4.1.a) |
| `no service password-recovery` | global config | تعطيل استعادة كلمة المرور من ROMMON (خطير) | [4.1.a](04-infrastructure-services.md#topic-4.1.a) |
| `show users` / `show line` | Privileged EXEC | الـ Sessions الحالية وحالة الخطوط | [4.1.a](04-infrastructure-services.md#topic-4.1.a) |
| `clear line <n>` | Privileged EXEC | قطع Session عالقة | [4.1.a](04-infrastructure-services.md#topic-4.1.a) |
| `show login [failures]` | Privileged EXEC | حالة Quiet mode والمحاولات الفاشلة | [4.1.a](04-infrastructure-services.md#topic-4.1.a) |
| `hostname <name>` | global config | اسم الجهاز (لازم لمفاتيح RSA) | [4.1.b](04-infrastructure-services.md#topic-4.1.b) |
| `ip domain name <domain>` | global config | اسم المجال (لازم لمفاتيح RSA) | [4.1.b](04-infrastructure-services.md#topic-4.1.b) |
| `crypto key generate rsa modulus 2048 [label <name>]` | global config | توليد مفاتيح SSH | [4.1.b](04-infrastructure-services.md#topic-4.1.b) |
| `ip ssh version 2` | global config | فرض الإصدار 2 | [4.1.b](04-infrastructure-services.md#topic-4.1.b) |
| `ip ssh rsa keypair-name <label>` | global config | اختيار زوج المفاتيح المسمى | [4.1.b](04-infrastructure-services.md#topic-4.1.b) |
| `ip ssh time-out <s>` / `ip ssh authentication-retries <n>` | global config | Timeout التفاوض وعدد المحاولات | [4.1.b](04-infrastructure-services.md#topic-4.1.b) |
| `ip ssh source-interface <if>` | global config | مصدر SSH Sessions الخارجة | [4.1.b](04-infrastructure-services.md#topic-4.1.b) |
| `ssh -l <user> <ip>` | Privileged EXEC | SSH Client من الـ Router | [4.1.b](04-infrastructure-services.md#topic-4.1.b) |
| `ip scp server enable` | global config | تفعيل Server SCP (يحتاج AAA وتفويض exec) | [4.1.b](04-infrastructure-services.md#topic-4.1.b) |
| `copy scp://<user>@<ip>/<path> flash:<file>` | Privileged EXEC | نسخ ملف إلى الـ Router عبر SCP | [4.1.b](04-infrastructure-services.md#topic-4.1.b) |
| `no ip http server` | global config | تعطيل HTTP غير المشفر | [4.1.b](04-infrastructure-services.md#topic-4.1.b) |
| `ip http secure-server` | global config | تفعيل HTTPS | [4.1.b](04-infrastructure-services.md#topic-4.1.b) |
| `ip http secure-trustpoint <name>` | global config | اختيار شهادة HTTPS | [4.1.b](04-infrastructure-services.md#topic-4.1.b) |
| `ip http authentication {local / aaa / enable}` | global config | طريقة مصادقة الويب | [4.1.b](04-infrastructure-services.md#topic-4.1.b) |
| `ip http access-class [ipv4] <acl>` | global config | تقييد مصادر الوصول إلى الويب **⚑ حسب الإصدار** | [4.1.b](04-infrastructure-services.md#topic-4.1.b) |
| `show ip ssh` / `show ssh` | Privileged EXEC | إعداد SSH والـ Sessions الحالية | [4.1.b](04-infrastructure-services.md#topic-4.1.b) |
| `show crypto key mypubkey rsa` | Privileged EXEC | مفاتيح RSA الموجودة | [4.1.b](04-infrastructure-services.md#topic-4.1.b) |
| `show ip http server status` | Privileged EXEC | حالة HTTP وHTTPS ومنافذهما | [4.1.b](04-infrastructure-services.md#topic-4.1.b) |
| `debug ip ssh` / `debug ip scp` | Privileged EXEC | أسباب فشل التفاوض أو النسخ | [4.1.b](04-infrastructure-services.md#topic-4.1.b) |

### A2.19 نقل الملفات بـ TFTP وFTP والأرشيف

انظر: [4.1.c](04-infrastructure-services.md#topic-4.1.c).

| الأمر | الوضع (mode) | الوظيفة | القسم |
|---|---|---|---|
| `ip tftp source-interface <if>` / `ip ftp source-interface <if>` | global config | عنوان المصدر لنقل الملفات | [4.1.c](04-infrastructure-services.md#topic-4.1.c) |
| `ip tftp blocksize <bytes>` | global config | حجم كتلة TFTP لتسريع النقل | [4.1.c](04-infrastructure-services.md#topic-4.1.c) |
| `ip ftp username <user>` / `ip ftp password <pass>` | global config | بيانات دخول FTP الافتراضية | [4.1.c](04-infrastructure-services.md#topic-4.1.c) |
| `ip ftp passive` | global config | نمط FTP غير النشط | [4.1.c](04-infrastructure-services.md#topic-4.1.c) |
| `tftp-server flash:<file>` | global config | جعل الـ Router TFTP Server لملف | [4.1.c](04-infrastructure-services.md#topic-4.1.c) |
| `copy running-config tftp://<ip>/<path>` | Privileged EXEC | Backup للإعداد | [4.1.c](04-infrastructure-services.md#topic-4.1.c) |
| `copy ftp://<ip>/<path> flash:<file>` | Privileged EXEC | نسخ صورة عبر FTP | [4.1.c](04-infrastructure-services.md#topic-4.1.c) |
| `verify /md5 flash:<file>` | Privileged EXEC | التحقق من سلامة الصورة | [4.1.c](04-infrastructure-services.md#topic-4.1.c) |
| `dir flash:` / `show flash:` / `show file systems` | Privileged EXEC | المساحة والملفات | [4.1.c](04-infrastructure-services.md#topic-4.1.c) |
| `archive` | global config | إعداد الأرشفة التلقائية | [4.1.c](04-infrastructure-services.md#topic-4.1.c) |
| `path {tftp / ftp / scp}://<ip>/<path>$h-$t` | archive config | وجهة النسخ | [4.1.c](04-infrastructure-services.md#topic-4.1.c) |
| `write-memory` / `time-period <min>` | archive config | النسخ عند الحفظ ودورياً | [4.1.c](04-infrastructure-services.md#topic-4.1.c) |
| `show archive` | Privileged EXEC | النسخ المحفوظة | [4.1.c](04-infrastructure-services.md#topic-4.1.c) |
| `debug tftp events` / `debug tftp packets` / `debug ip ftp` | Privileged EXEC | أسباب فشل النقل | [4.1.c](04-infrastructure-services.md#topic-4.1.c) |

### A2.20 SNMP

انظر: [4.2](04-infrastructure-services.md#topic-4.2).

| الأمر | الوضع (mode) | الوظيفة | القسم |
|---|---|---|---|
| `snmp-server community <string> {RO / RW} [<acl>]` | global config | مجتمع v2c مقيد بقائمة (في المختبر CHANGE_ME_LAB_ONLY) | [4.2](04-infrastructure-services.md#topic-4.2) |
| `snmp-server view <name> <oid-tree> {included / excluded}` | global config | عرض SNMPv3 | [4.2](04-infrastructure-services.md#topic-4.2) |
| `snmp-server group <name> v3 {noauth / auth / priv} [read <view>] [write <view>] [notify <view>] [access <acl>]` | global config | مجموعة SNMPv3 | [4.2](04-infrastructure-services.md#topic-4.2) |
| `snmp-server user <user> <group> v3 auth sha <pass> priv aes 128 <pass>` | global config | مستخدم v3 (لا يظهر في running-config) | [4.2](04-infrastructure-services.md#topic-4.2) |
| `snmp-server engineID local <id>` | global config | تغيير engineID المحلي (يبطل كلمات المستخدمين) | [4.2](04-infrastructure-services.md#topic-4.2) |
| `snmp-server host <ip> [traps / informs] version {2c / 3 {noauth / auth / priv}} <community-or-user>` | global config | وجهة الإشعارات | [4.2](04-infrastructure-services.md#topic-4.2) |
| `snmp-server enable traps [<type>]` | global config | تفعيل أنواع الإشعارات | [4.2](04-infrastructure-services.md#topic-4.2) |
| `snmp-server trap-source <if>` | global config | مصدر الإشعارات | [4.2](04-infrastructure-services.md#topic-4.2) |
| `show snmp` / `show snmp user` / `show snmp group` / `show snmp view` | Privileged EXEC | الإحصاءات والمستخدمون والمجموعات والعروض | [4.2](04-infrastructure-services.md#topic-4.2) |
| `show snmp engineID` / `show snmp host` | Privileged EXEC | المحرك ووجهات الإشعارات | [4.2](04-infrastructure-services.md#topic-4.2) |
| `debug snmp packets` | Privileged EXEC | الطلبات والردود والأخطاء | [4.2](04-infrastructure-services.md#topic-4.2) |

### A2.21 السجلات وdebug

انظر: [4.3](04-infrastructure-services.md#topic-4.3).

| الأمر | الوضع (mode) | الوظيفة | القسم |
|---|---|---|---|
| `service timestamps {log / debug} datetime msec localtime show-timezone [year]` | global config | ختم الوقت الدقيق | [4.3](04-infrastructure-services.md#topic-4.3) |
| `service sequence-numbers` | global config | ترقيم الرسائل | [4.3](04-infrastructure-services.md#topic-4.3) |
| `logging buffered <size> <level>` | global config | ذاكرة السجل ومستواها | [4.3](04-infrastructure-services.md#topic-4.3) |
| `logging console <level>` | global config | مستوى الـ Console | [4.3](04-infrastructure-services.md#topic-4.3) |
| `logging monitor <level>` | global config | مستوى VTY Sessions | [4.3](04-infrastructure-services.md#topic-4.3) |
| `terminal monitor` | Privileged EXEC | عرض السجل في الـ Session الحالية | [4.3](04-infrastructure-services.md#topic-4.3) |
| `logging host <ip>` | global config | Syslog Server | [4.3](04-infrastructure-services.md#topic-4.3) |
| `logging trap <level>` | global config | مستوى ما يُرسل إلى الـ Server (الافتراضي informational) | [4.3](04-infrastructure-services.md#topic-4.3) |
| `logging facility <name>` | global config | منشأ الرسائل | [4.3](04-infrastructure-services.md#topic-4.3) |
| `logging source-interface <if>` | global config | مصدر رسائل Syslog | [4.3](04-infrastructure-services.md#topic-4.3) |
| `show logging` | Privileged EXEC | الإعداد والذاكرة والعدادات | [4.3](04-infrastructure-services.md#topic-4.3) |
| `clear logging` | Privileged EXEC | مسح الذاكرة | [4.3](04-infrastructure-services.md#topic-4.3) |
| `debug condition {interface <if> / ip <ip> / username <user>}` | Privileged EXEC | شرط على مخرجات debug | [4.3](04-infrastructure-services.md#topic-4.3) |
| `show debugging` / `show debug condition` | Privileged EXEC | ما هو مفعل من debug وشروطه | [4.3](04-infrastructure-services.md#topic-4.3) |
| `undebug all` / `no debug all` | Privileged EXEC | إيقاف كل debug | [4.3](04-infrastructure-services.md#topic-4.3) |
| `undebug condition {<id> / all}` | Privileged EXEC | حذف الشروط | [4.3](04-infrastructure-services.md#topic-4.3) |
| `debug ip packet [<acl>] [detail]` | Privileged EXEC | الـ Packets المعالجة بالمعالج فقط؛ قيده بـ ACL دائماً | [4.3](04-infrastructure-services.md#topic-4.3) |

### A2.22 DHCP لـ IPv4 وIPv6

انظر: [4.4](04-infrastructure-services.md#topic-4.4).

| الأمر | الوضع (mode) | الوظيفة | القسم |
|---|---|---|---|
| `service dhcp` | global config | خدمة DHCP والترحيل (مفعلة افتراضياً) | [4.4](04-infrastructure-services.md#topic-4.4) |
| `ip dhcp excluded-address <first> [<last>]` | global config | عناوين لا توزع | [4.4](04-infrastructure-services.md#topic-4.4) |
| `ip dhcp pool <name>` | global config | مجمع عناوين | [4.4](04-infrastructure-services.md#topic-4.4) |
| `network <ip> <mask>` | dhcp config | شبكة المجمع؛ تطابق giaddr | [4.4](04-infrastructure-services.md#topic-4.4) |
| `default-router <ip>` / `dns-server <ip>` / `domain-name <name>` | dhcp config | الـ Gateway وDNS والمجال | [4.4](04-infrastructure-services.md#topic-4.4) |
| `lease <days> [<hours> <min>]` | dhcp config | مدة الإيجار | [4.4](04-infrastructure-services.md#topic-4.4) |
| `option <code> {ip / ascii / hex} <value>` | dhcp config | خيارات إضافية مثل 150 و66 و43 | [4.4](04-infrastructure-services.md#topic-4.4) |
| `ip helper-address <server>` | interface config | ترحيل DHCP إلى Server بعيد | [4.4](04-infrastructure-services.md#topic-4.4) |
| `ip forward-protocol udp <port>` | global config | الـ Ports التي يمررها helper-address | [4.4](04-infrastructure-services.md#topic-4.4) |
| `ip dhcp relay information trusted` / `ip dhcp relay information trust-all` | interface / global config | قبول الخيار 82 بـ giaddr صفري | [4.4](04-infrastructure-services.md#topic-4.4) |
| `ip address dhcp` | interface config | الـ Interface DHCP Client | [4.4](04-infrastructure-services.md#topic-4.4) |
| `show dhcp lease` | Privileged EXEC | إيجار الـ Client | [4.4](04-infrastructure-services.md#topic-4.4) |
| `show ip dhcp binding / show ip dhcp pool [<name>] / show ip dhcp conflict / show ip dhcp server statistics` | Privileged EXEC | الربط والمجمعات والتعارضات والإحصاءات | [4.4](04-infrastructure-services.md#topic-4.4) |
| `debug ip dhcp server {packet / events}` | Privileged EXEC | رسائل DORA على الـ Server | [4.4](04-infrastructure-services.md#topic-4.4)، [4.3](04-infrastructure-services.md#topic-4.3) |
| `ipv6 dhcp pool <name>` | global config | مجمع DHCPv6 | [4.4](04-infrastructure-services.md#topic-4.4) |
| `address prefix <prefix>/<len> [lifetime <valid> <preferred>]` | dhcpv6 config | توزيع العناوين بالحالة | [4.4](04-infrastructure-services.md#topic-4.4) |
| `dns-server <ipv6>` | dhcpv6 config | DNS Server | [4.4](04-infrastructure-services.md#topic-4.4) |
| `ipv6 dhcp server <pool>` | interface config | تشغيل DHCPv6 Server على الـ Interface | [4.4](04-infrastructure-services.md#topic-4.4) |
| `ipv6 dhcp relay destination <ipv6> [<out-if>]` | interface config | ترحيل DHCPv6 | [4.4](04-infrastructure-services.md#topic-4.4) |
| `ipv6 nd managed-config-flag` / `ipv6 nd other-config-flag` | interface config | العلمان M وO في RA | [4.4](04-infrastructure-services.md#topic-4.4) |
| `ipv6 nd prefix <prefix>/<len> no-autoconfig` | interface config | منع SLAAC للـ Prefix | [4.4](04-infrastructure-services.md#topic-4.4) |
| `ipv6 address {dhcp / autoconfig}` | interface config | الـ Interface DHCPv6 Client أو SLAAC | [4.4](04-infrastructure-services.md#topic-4.4) |
| `show ipv6 dhcp pool` / `show ipv6 dhcp binding` / `show ipv6 dhcp interface` | Privileged EXEC | حالة DHCPv6 Server والمرحل | [4.4](04-infrastructure-services.md#topic-4.4) |
| `debug ipv6 dhcp` | Privileged EXEC | رسائل DHCPv6 | [4.4](04-infrastructure-services.md#topic-4.4) |

### A2.23 IP SLA وتتبع الكائنات

انظر: [4.5](04-infrastructure-services.md#topic-4.5).

| الأمر | الوضع (mode) | الوظيفة | القسم |
|---|---|---|---|
| `ip sla <n>` | global config | إنشاء عملية | [4.5](04-infrastructure-services.md#topic-4.5)، [1.6](01-layer3-technologies.md#topic-1.6) |
| `icmp-echo <ip> [source-interface <if>]` | ip sla config | اختبار الوصول والتأخير بـ ICMP | [4.5](04-infrastructure-services.md#topic-4.5) |
| `udp-jitter <ip> <port> [codec g711ulaw]` | ip sla config | قياس التذبذب والفقد وMOS | [4.5](04-infrastructure-services.md#topic-4.5) |
| `frequency <s>` / `timeout <ms>` / `threshold <ms>` | ip sla operation config | التكرار وTimeout الفشل وحد التجاوز | [4.5](04-infrastructure-services.md#topic-4.5) |
| `ip sla schedule <n> life forever start-time now` | global config | بدء العملية (لا تعدَّل بعده دون حذفها) | [4.5](04-infrastructure-services.md#topic-4.5) |
| `ip sla responder` | global config | المستجيب على الطرف البعيد | [4.5](04-infrastructure-services.md#topic-4.5) |
| `track <n> ip sla <op> {reachability / state}` | global config | كائن تتبع للعملية | [4.5](04-infrastructure-services.md#topic-4.5) |
| `delay down <s> up <s>` | track config | منع التذبذب | [4.5](04-infrastructure-services.md#topic-4.5) |
| `track <n> list boolean {and / or}` | global config | كائن مركب من عدة كائنات | [4.5](04-infrastructure-services.md#topic-4.5) |
| `ip route <prefix> <mask> <next-hop> track <n>` | global config | Static Route مشروط بالتتبع | [4.5](04-infrastructure-services.md#topic-4.5) |
| `standby <grp> track <n> decrement <value>` | interface config | خفض أولوية HSRP عند سقوط الكائن | [4.5](04-infrastructure-services.md#topic-4.5) |
| `show ip sla configuration / summary / statistics [<n>] [details]` | Privileged EXEC | الإعداد والنتائج ورموز العودة | [4.5](04-infrastructure-services.md#topic-4.5) |
| `show ip sla responder` | Privileged EXEC | حالة المستجيب | [4.5](04-infrastructure-services.md#topic-4.5) |
| `show track [<n>]` | Privileged EXEC | حالة الكائن ومن يستخدمه | [4.5](04-infrastructure-services.md#topic-4.5)، [1.6](01-layer3-technologies.md#topic-1.6) |
| `show ip route static` | Privileged EXEC | هل ثُبت المسار المتتبع أم العائم | [4.5](04-infrastructure-services.md#topic-4.5) |
| `debug ip sla trace <n>` / `debug ip sla error <n>` | Privileged EXEC | تفاصيل تنفيذ العملية وأخطائها | [4.5](04-infrastructure-services.md#topic-4.5) |

### A2.24 NetFlow وFlexible NetFlow

انظر: [4.6](04-infrastructure-services.md#topic-4.6).

| الأمر | الوضع (mode) | الوظيفة | القسم |
|---|---|---|---|
| `ip flow ingress` | interface config | NetFlow التقليدي على الـ Interface **⚑ حسب الإصدار** | [4.6](04-infrastructure-services.md#topic-4.6) |
| `ip flow-export destination <ip> <port>` | global config | وجهة التصدير التقليدي **⚑ حسب الإصدار** | [4.6](04-infrastructure-services.md#topic-4.6) |
| `ip flow-export version {5 / 9} / ip flow-export source <if>` | global config | صيغة ومصدر التصدير التقليدي **⚑ حسب الإصدار** | [4.6](04-infrastructure-services.md#topic-4.6) |
| `show ip cache flow` / `show ip flow export` / `show ip flow interface` | Privileged EXEC | ذاكرة التدفق والتصدير والـ Interfaces في NetFlow التقليدي **⚑ حسب الإصدار** | [4.6](04-infrastructure-services.md#topic-4.6) |
| `flow record <name>` | global config | سجل تدفق FNF | [4.6](04-infrastructure-services.md#topic-4.6) |
| `match ipv4 {source / destination} address / match ipv4 protocol` | flow record config | حقول المفتاح للعناوين والبروتوكول | [4.6](04-infrastructure-services.md#topic-4.6) |
| `match transport {source-port / destination-port} / match interface input` | flow record config | حقول المفتاح للـ Ports والـ Interface | [4.6](04-infrastructure-services.md#topic-4.6) |
| `collect counter {bytes / packets} / collect timestamp sys-uptime {first / last} / collect transport tcp flags` | flow record config | حقول الجمع | [4.6](04-infrastructure-services.md#topic-4.6) |
| `flow exporter <name>` | global config | مصدِّر FNF | [4.6](04-infrastructure-services.md#topic-4.6) |
| `destination <ip>` / `source <if>` / `transport udp <port>` | flow exporter config | وجهة التصدير ومصدره ومنفذه | [4.6](04-infrastructure-services.md#topic-4.6) |
| `export-protocol {netflow-v5 / netflow-v9 / ipfix}` | flow exporter config | صيغة التصدير | [4.6](04-infrastructure-services.md#topic-4.6) |
| `template data timeout <s>` | flow exporter config | تكرار إرسال الـ Template | [4.6](04-infrastructure-services.md#topic-4.6) |
| `flow monitor <name>` | global config | مراقب FNF | [4.6](04-infrastructure-services.md#topic-4.6) |
| `record <name>` / `exporter <name>` | flow monitor config | ربط السجل والمصدِّر | [4.6](04-infrastructure-services.md#topic-4.6) |
| `cache timeout {active / inactive} <s>` | flow monitor config | Timers ذاكرة التدفق | [4.6](04-infrastructure-services.md#topic-4.6) |
| `ip flow monitor <name> {input / output}` | interface config | تطبيق المراقب على IPv4 | [4.6](04-infrastructure-services.md#topic-4.6) |
| `ipv6 flow monitor <name> {input / output}` | interface config | تطبيق المراقب على IPv6 | [4.6](04-infrastructure-services.md#topic-4.6) |
| `show flow monitor <name> [cache [format table] / statistics]` | Privileged EXEC | الذاكرة والإحصاءات | [4.6](04-infrastructure-services.md#topic-4.6) |
| `show flow exporter <name> [statistics / templates]` | Privileged EXEC | ما أُرسل من سجلات وTemplates | [4.6](04-infrastructure-services.md#topic-4.6) |
| `show flow interface <if>` | Privileged EXEC | المراقبون المطبقون على الـ Interface | [4.6](04-infrastructure-services.md#topic-4.6) |

---

### A2.25 بطاقة استكشاف سريعة: أي أمر يكشف أي عطل؟

| العرض | الأمر الأول | ماذا تبحث عنه | القسم |
|---|---|---|---|
| مسار يأتي من مصدر غير متوقع | `show ip route <prefix>` | `Known via` والمسافة و`from` | [1.1](01-layer3-technologies.md#topic-1.1) |
| مسار لم يُعَد توزيعه | `show ip protocols` ثم `show route-map` | الـ Metric الأولي و`subnets` ومقطع deny | [1.4](01-layer3-technologies.md#topic-1.4) |
| EIGRP Neighbor لا يظهر | `show ip eigrp interfaces` ثم `debug eigrp packets` | الـ Interface passive أو قيم K أو المصادقة | [1.9.b](01-layer3-technologies.md#topic-1.9.b) |
| OSPF Neighbor عالق | `show ip ospf neighbor` | EXSTART يعني MTU، وINIT يعني اتجاهاً واحداً | [1.10.b](01-layer3-technologies.md#topic-1.10.b) |
| BGP Session في Active أو Idle | `show ip bgp neighbors <ip>` | update-source وmultihop والوصول إلى العنوان | [1.11.b](01-layer3-technologies.md#topic-1.11.b) |
| مسار BGP لا يُختار | `show ip bgp <prefix>` | NEXT_HOP غير قابل للوصول أو ترتيب السمات | [1.11.c](01-layer3-technologies.md#topic-1.11.c) |
| لا تمرير عبر MPLS | `show mpls forwarding-table` | ملصق خارج مفقود أو `No Label` | [2.1](02-vpn-technologies.md#topic-2.1) |
| مسار VPN لا يصل إلى VRF | `show bgp vpnv4 unicast vrf <name>` | RT غير مطابق أو `send-community extended` مفقود | [2.2](02-vpn-technologies.md#topic-2.2) |
| فرع DMVPN لا يسجل | `show dmvpn` ثم `show crypto isakmp sa` | IKE أو NHRP أو مفتاح الـ Tunnel | [2.3.b](02-vpn-technologies.md#topic-2.3.b) |
| لا Tunnel مباشر بين الفروع | `show ip nhrp traffic` و`show ip route nhrp` | `redirect` على المحور و`shortcut` على الفروع | [2.3.e](02-vpn-technologies.md#topic-2.3.e) |
| دخول يُرفض مع أن الـ Server يعمل | `debug aaa authentication` | FAIL من الـ Server أم ERROR | [3.1](03-infrastructure-security.md#topic-3.1) |
| حركة مشروعة تُسقط على الحافة | `show ip interface <if>` و`show ip traffic` | uRPF صارم مع توجيه غير متماثل | [3.2.c](03-infrastructure-security.md#topic-3.2.c) |
| Adjacency يسقط تحت الحمل | `show policy-map control-plane` | فئة التوجيه تُسقط أو class-default ضيقة | [3.3](03-infrastructure-security.md#topic-3.3) |
| مدير SNMP لا يحصل على رد | `show snmp user` و`debug snmp packets` | المستوى والقائمة والعرض | [4.2](04-infrastructure-services.md#topic-4.2) |
| Client لا يأخذ عنواناً عبر المرحِّل | `debug ip dhcp server packet` | giaddr ومسار العودة والخيار 82 | [4.4](04-infrastructure-services.md#topic-4.4) |
| المسار الاحتياطي لا يعمل | `show track` و`show ip sla statistics` | رمز العودة والتأخير وحالة الكائن | [4.5](04-infrastructure-services.md#topic-4.5) |
| المجمّع لا يرى تدفقات | `show flow exporter <name> statistics` | الإرسال والـ Templates والمصدر | [4.6](04-infrastructure-services.md#topic-4.6) |

