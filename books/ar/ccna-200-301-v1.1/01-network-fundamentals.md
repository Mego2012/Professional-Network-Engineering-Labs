## الفصل 1 — أساسيات الشبكات (Network Fundamentals)

يغطي هذا الفصل المجال الرسمي 1.0، ووزنه 20% من الامتحان. يبدأ بمكونات الشبكة ومعمارياتها، ثم الـ Cables، ثم بروتوكولات النقل، ثم العناونة بـ IPv4 وIPv6، وينتهي بأساسيات الـ Wireless والافتراضية والـ Switches.

<a id="topic-1.1.a"></a>
### 1.1.a — الراوترات (Routers)

#### الشرح

**الـ Router** جهاز يعمل في الطبقة الثالثة (Network Layer) من نموذج OSI، ووظيفته الأساسية ربط شبكات IP مختلفة ببعضها ونقل الـ Packets بينها. كل Interface في الـ Router تنتمي إلى شبكة مختلفة، ولذلك يُقال إن الـ Router «يفصل الـ Broadcast Domains»: رسالة الـ Broadcast التي يرسلها جهاز في شبكة ما لا يمررها الـ Router إلى الشبكات الأخرى.

يتخذ الـ Router قراره بناءً على **الـ Routing Table**. عندما تصل Packet، يقرأ الـ Router عنوان الوجهة (Destination IP) ويبحث في الجدول عن المسار الذي يطابقه. إذا طابق أكثر من مسار، يختار المسار ذا الـ Prefix الأطول، وهي قاعدة **أطول تطابق للـ Prefix (Longest Prefix Match)**. بعد ذلك يغلّف الـ Packet في Frame جديد مناسب للـ Exit Interface، فيضع عنوان MAC الخاص بالـ Next Hop عنواناً للوجهة في الـ Frame، بينما يبقى الـ Source IP والـ Destination IP كما هما (ما لم تُستخدم الـ NAT). ويُنقص الـ Router قيمة **TTL** بواحد في كل Hop، فإذا وصلت إلى الصفر أسقط الـ Packet وأرسل رسالة ICMP إلى المصدر.

يتعلم الـ Router المسارات من ثلاثة مصادر: **الشبكات المتصلة مباشرة (Connected)** التي تظهر تلقائياً عند إعطاء الـ Interface عنواناً وتشغيلها، و**الـ Static Routes** التي يكتبها المهندس يدوياً، و**الـ Dynamic Routing Protocols** مثل OSPF التي تتبادل المعلومات مع الـ Routers المجاورة.

إلى جانب التوجيه، يؤدي الـ Router في الشبكات الحقيقية وظائف أخرى كثيرة: فهو غالباً **الـ Default Gateway** للأجهزة، ويقدّم خدمة **DHCP** لتوزيع العناوين، ويطبّق **الـ NAT** على حافة الإنترنت، ويُنهي Tunnels **VPN** بين الفروع، ويطبّق قوائم التحكم في الوصول (ACLs) وQoS Policies. في الامتحان يكفي أن تعرف أن الـ Router هو الحد الفاصل بين الشبكات، وأنه نقطة الخروج الطبيعية من الـ LAN إلى الـ WAN أو الإنترنت.

ومن الفروق المهمة أن الـ Router يقرر بناءً على **عنوان IP**، أما الـ Switch التقليدي فيقرر بناءً على **عنوان MAC**. لذلك عندما يحتاج جهازان في شبكتين مختلفتين إلى التواصل، لا بد من جهاز يعمل في الطبقة الثالثة بينهما، سواء كان Router أو Switch من الطبقة الثالثة.

#### مثال عملي

R1 هو Router في فرع صغير، له Interface نحو الـ LAN وأخرى نحو مزود الخدمة، وDefault Route نحو الإنترنت:

```text
R1(config)# interface GigabitEthernet0/0/1
R1(config-if)# ip address 192.168.10.1 255.255.255.0
R1(config-if)# no shutdown
R1(config-if)# interface GigabitEthernet0/0/0
R1(config-if)# ip address 203.0.113.2 255.255.255.252
R1(config-if)# no shutdown
R1(config-if)# exit
R1(config)# ip route 0.0.0.0 0.0.0.0 203.0.113.1
R1(config)# end
R1# show ip route
Gateway of last resort is 203.0.113.1 to network 0.0.0.0

S*    0.0.0.0/0 [1/0] via 203.0.113.1
      192.168.10.0/24 is variably subnetted, 2 subnets, 2 masks
C        192.168.10.0/24 is directly connected, GigabitEthernet0/0/1
L        192.168.10.1/32 is directly connected, GigabitEthernet0/0/1
      203.0.113.0/24 is variably subnetted, 2 subnets, 2 masks
C        203.0.113.0/30 is directly connected, GigabitEthernet0/0/0
L        203.0.113.2/32 is directly connected, GigabitEthernet0/0/0
```

(المخرجات تمثيلية، وقد حُذفت منها سطور الرموز في أعلى الجدول.)

تتبّع Packet من الجهاز `192.168.10.25` إلى الـ Server `198.51.100.80`: لا يوجد مسار أكثر تحديداً من `0.0.0.0/0`، فيختار الـ Router الـ Default Route ويرسل الـ Packet عبر `Gi0/0/0` إلى `203.0.113.1`. أما Packet متجهة إلى `192.168.10.40` فتطابق `192.168.10.0/24` المتصلة مباشرة، فيسلّمها الـ Router على الـ Interface المحلية. لاحظ أن الرمز `C` يعني شبكة متصلة، و`L` يعني عنوان الـ Interface نفسها، و`S*` Static Route مرشح ليكون افتراضياً.

#### الأخطاء الشائعة

- **الظن أن الـ Router يمرر الـ Broadcast.** الـ Router لا يمرر الـ Broadcast من شبكة إلى أخرى افتراضياً، ولذلك تحتاج خدمة مثل DHCP إلى Relay Agent (`ip helper-address`) إذا كان الـ Server في شبكة أخرى.
- **نسيان أن الـ Interfaces في الـ Router مغلقة افتراضياً.** على كثير من Cisco Routers تكون الـ Interface `administratively down` حتى تكتب `no shutdown`.
- **الخلط بين عنوان MAC وعنوان IP في الـ Forwarding.** الـ Destination IP لا يتغير عبر المسار، أما عناوين MAC فتتغير في كل Hop.
- **وضع اثنتين من الـ Interfaces في الـ Subnet نفسه.** يرفض IOS ذلك برسالة تفيد بتداخل الشبكة مع Interface أخرى.
- **الاعتقاد أن المسار ذا الـ Metric الأقل يغلب دائماً.** أطول تطابق للـ Prefix يُفحص أولاً، ثم الـ Administrative Distance، ثم الـ Metric.

#### استكشاف الأعطال

1. تحقق من حالة الـ Interfaces بـ `show ip interface brief`: يجب أن تكون `up/up`. حالة `administratively down` تعني أنها مغلقة يدوياً، و`down/down` تعني غالباً مشكلة Cable أو أن الطرف الآخر مغلق.
2. افحص الـ Routing Table بـ `show ip route` وابحث عن مسار يطابق الوجهة. إذا لم يوجد مسار ولا Default Route، فالـ Router يُسقط الـ Packet.
3. تأكد أن الأجهزة تستخدم عنوان الـ Router الصحيح بوصفه Default Gateway، وأنها في الـ Subnet نفسه.
4. استخدم `ping` و`traceroute` من الـ Router نفسه لتحديد الـ Hop الذي يتوقف عنده المسار.
5. تذكّر أن الاتصال يحتاج مساراً في الاتجاهين: الـ Router البعيد يجب أن يعرف طريق العودة إلى شبكتك.

| العَرَض | السبب المرجح | الأمر الذي يكشفه |
|---|---|---|
| الـ Interface `administratively down` | لم يُكتب `no shutdown` | `show ip interface brief` |
| لا يوجد مسار للوجهة | Static Route أو Default Route ناقص | `show ip route <dest>` |
| يصل الطلب ولا يعود الرد | الـ Router البعيد لا يعرف طريق العودة | `traceroute` من الطرفين |

#### نقاط مهمة للامتحان

- الـ Router جهاز طبقة ثالثة يقرر بالـ Destination IP، وكل Interface فيه تمثل Subnet مستقلاً وBroadcast Domain مستقلاً.
- قاعدة الاختيار: أطول تطابق للـ Prefix أولاً، ثم الـ Administrative Distance، ثم الـ Metric.
- رموز الـ Routing Table هي `C` شبكة متصلة، و`L` عنوان الـ Interface `/32`، و`S` Static Route، و`O` مسار OSPF، والنجمة تعني مرشحاً افتراضياً.
- عناوين IP ثابتة من المصدر إلى الوجهة، وعناوين MAC تتغير في كل Hop، وTTL ينقص بواحد عند كل Router.
- الـ Router هو الموضع المعتاد لخدمات الحافة: NAT وVPN وDHCP وWAN Interfaces.

#### أسئلة مراجعة

1. ما الحقل الذي يقرأه الـ Router ليقرر الـ Exit Interface، وما الحقلان اللذان يتغيران في الـ Frame عند كل Hop؟
   <details><summary>الإجابة</summary>يقرأ الـ Destination IP ويطابقه مع الـ Routing Table. أما الـ Source MAC والـ Destination MAC في الـ Frame فيتغيران في كل Hop، ويُنقص TTL في الـ IP Header.</details>
2. في الـ Routing Table مساران: `10.0.0.0/8` و`10.1.2.0/24`. أيهما يُستخدم لـ Packet متجهة إلى `10.1.2.9`؟
   <details><summary>الإجابة</summary>`10.1.2.0/24`، لأنه أطول تطابق للـ Prefix.</details>
3. لماذا يُقال إن كل Interface في الـ Router تمثل Broadcast Domain مستقلاً؟
   <details><summary>الإجابة</summary>لأن الـ Router لا يمرر الـ Broadcast Frames من Interface إلى أخرى، فكل شبكة متصلة به تبقى رسائل الـ Broadcast فيها محصورة داخلها.</details>
4. ذكرنا ثلاثة مصادر يتعلم منها الـ Router المسارات. ما هي؟
   <details><summary>الإجابة</summary>الشبكات المتصلة مباشرة، والـ Static Routes، والـ Routing Protocols الديناميكية.</details>
5. وصلت إلى Router Packet قيمة TTL فيها 1. ماذا يفعل الـ Router بها؟
   <details><summary>الإجابة</summary>يُنقص TTL إلى صفر فيُسقط الـ Packet ولا يمررها، ويرسل إلى المصدر رسالة ICMP من نوع Time Exceeded. وعلى هذا السلوك يعتمد الأمر `traceroute`.</details>

#### اللابات وبنك الأسئلة

- [Lab 01-04: SOHO Router وحرم ثنائي الطبقات — بناء كل مكوّن والتعرف عليه](../../../ccna/01-network-fundamentals/labs/ccna-lab-01-04-soho-two-tier-campus-roles/README.md) — المستوى الأساسي.
- [Lab 20-01: الإعداد الأولي للـ Router والتحقق منه](../../../ccna/20-router-fundamentals/labs/ccna-lab-20-01-initial-router-setup/README.md) — المستوى الأساسي.
- [Lab 01-06: مقر ثلاثي الطبقات وفرع ثنائي الطبقات عبر WAN](../../../ccna/01-network-fundamentals/labs/ccna-lab-01-06-three-tier-wan-ngfw-ips-media/README.md) — المستوى المتوسط.
- [Lab 20-03: أعطال الإقلاع والاستعادة في الـ Router](../../../ccna/20-router-fundamentals/labs/ccna-lab-20-03-boot-and-recovery-faults/README.md) — المستوى المتقدم.
- [بنك أسئلة الموضوع 1.1.a](../../../questions/ccna-200-301-v1.1/1.1.a.yaml) — 21 سؤالاً، ويمكن حلها في [محاكي الامتحانات](../../../exam/index.html) من «اختبار موضوع».
- [وحدة CCNA 01: أساسيات الشبكات](../../../ccna/01-network-fundamentals/README.md) للشرح الكامل بالإنجليزية.

<a id="topic-1.1.b"></a>
### 1.1.b — سويتشات الطبقة الثانية والطبقة الثالثة (Layer 2 and Layer 3 switches)

#### الشرح

**الـ Switch من الطبقة الثانية (Layer 2 Switch)** يربط الأجهزة داخل الـ LAN نفسها، ويتخذ قراراته بناءً على **عنوان MAC**. عندما يصله Frame، يسجل الـ Source MAC مع رقم الـ Port في **جدول عناوين MAC (MAC Address Table)**، ثم يبحث عن عنوان الوجهة: إذا وجده أرسل الـ Frame من ذلك الـ Port فقط، وإذا لم يجده أو كان الـ Frame بثاً (Broadcast) أرسله من كل الـ Ports في الـ VLAN نفسها ما عدا الـ Port الذي دخل منه، وهذا ما يسمى **الـ Flooding**.

كل Port في الـ Switch يمثل **Collision Domain** مستقلاً، لأن كل Port يتصل بجهاز واحد ويعمل عادةً بنظام **الاتجاهين الكاملين (Full Duplex)**. لكن كل الـ Ports في الـ VLAN نفسها تبقى **Broadcast Domain واحداً**. وهنا يأتي دور الـ VLANs: كل VLAN تمثل Broadcast Domain منفصلاً، ولا يستطيع جهاز في VLAN 10 الوصول إلى جهاز في VLAN 20 دون جهاز يعمل في الطبقة الثالثة.

**الـ Switch من الطبقة الثالثة (Layer 3 Switch)**، ويسمى أيضاً **الـ Switch متعدد الطبقات (Multilayer Switch)**، يجمع الوظيفتين في جهاز واحد: يُحوّل الـ Frames داخل كل VLAN كأي Switch، ويوجّه الـ Packets بين الـ VLANs كأي Router، لكن بسرعة عالية لأن التوجيه يتم في Hardware مخصص (ASIC) لا في المعالج العام. يُفعّل التوجيه بالأمر `ip routing`، ثم تُنشأ Interfaces منطقية تسمى **SVI (Switched Virtual Interface)**، واحدة لكل VLAN، تكون Default Gateway لأجهزة تلك الـ VLAN. ويمكن أيضاً تحويل Port فعلي إلى **Routed Port** بالأمر `no switchport` ليتصرف تماماً كـ Interface في Router، وهو الشائع في الـ Links بين الـ Distribution Layer والنواة.

متى نستخدم كلاً منهما؟ الـ Layer 2 Switch رخيص ومناسب للـ Access Layer حيث تتصل أجهزة المستخدمين. أما الـ Layer 3 Switch فمكانه الطبيعي الـ Distribution Layer والنواة (Core)، حيث يُطلب توجيه سريع بين شبكات كثيرة. والـ Router يبقى الخيار الأنسب على حافة WAN والإنترنت لأنه يدعم الـ WAN Interfaces المتنوعة وخدمات مثل NAT وVPN بمرونة أكبر.

#### مثال عملي

لدينا Layer 3 Switch يوجّه بين VLAN 10 للموظفين وVLAN 20 للطابعات، مع Port موجّه نحو الـ Router:

```text
DSW1(config)# ip routing
DSW1(config)# vlan 10
DSW1(config-vlan)# vlan 20
DSW1(config-vlan)# exit
DSW1(config)# interface Vlan10
DSW1(config-if)# ip address 10.10.10.1 255.255.255.0
DSW1(config-if)# no shutdown
DSW1(config-if)# interface Vlan20
DSW1(config-if)# ip address 10.10.20.1 255.255.255.0
DSW1(config-if)# no shutdown
DSW1(config-if)# interface GigabitEthernet1/0/48
DSW1(config-if)# no switchport
DSW1(config-if)# ip address 10.10.255.1 255.255.255.252
DSW1(config-if)# end
DSW1# show ip route connected
C        10.10.10.0/24 is directly connected, Vlan10
C        10.10.20.0/24 is directly connected, Vlan20
C        10.10.255.0/30 is directly connected, GigabitEthernet1/0/48
```

(المخرجات مختصرة وتمثيلية.) وعلى الـ Access Switch نرى أثر التعلّم في جدول MAC:

```text
ASW1# show mac address-table dynamic vlan 10
          Mac Address Table
-------------------------------------------
Vlan    Mac Address       Type        Ports
----    -----------       --------    -----
  10    0050.7966.6801    DYNAMIC     Gi1/0/5
  10    0050.7966.6802    DYNAMIC     Gi1/0/6
  10    5254.0012.a1b0    DYNAMIC     Gi1/0/24
```

(المخرجات تمثيلية.) العنوان الظاهر على `Gi1/0/24` هو عنوان الـ SVI على DSW1 كما يراه الـ Access Switch عبر الـ Uplink.

#### الأخطاء الشائعة

- **نسيان `ip routing`.** دون هذا الأمر تبقى الـ SVIs قابلة للوصول من أجهزتها، لكن الـ Switch لا يوجّه بين الـ VLANs. والقيمة الافتراضية تختلف بين المنصات والإصدارات، فتحقق دائماً بـ `show running-config | include ip routing` ولا تفترض أنه مفعّل.
- **SVI في حالة `down`.** تبقى الـ Interface `Vlan10` معطلة إذا لم تكن الـ VLAN موجودة في قاعدة بيانات الـ VLANs أو لم يكن فيها أي Port نشط (Access Port أو Trunk يحملها).
- **الخلط بين الـ Collision Domain والـ Broadcast Domain.** الـ Switch يقسم الـ Collision Domains، أما الـ Broadcast Domains فتقسمها الـ VLANs والـ Routers.
- **إعطاء Port عنوان IP دون `no switchport`.** الـ Port في وضع الطبقة الثانية لا يقبل عنوان IP.

#### استكشاف الأعطال

1. إذا لم يتواصل جهازان في الـ VLAN نفسها: تحقق أن الـ Port الخاص بكل منهما في الـ VLAN الصحيحة بـ `show vlan brief` و`show interfaces status`.
2. افحص `show mac address-table` لترى هل تعلّم الـ Switch عنوان الجهاز وعلى أي Port.
3. إذا فشل الاتصال بين VLANs: تحقق من `show ip interface brief` أن الـ SVIs في حالة `up/up`، ومن `show ip route` أن الشبكات ظاهرة بالرمز `C`.
4. تأكد أن الـ Default Gateway على كل جهاز هو عنوان الـ SVI الخاصة بالـ VLAN التي ينتمي إليها ذلك الجهاز.
5. على الـ Uplink، تحقق أن الـ Trunk يحمل الـ VLANs المطلوبة بـ `show interfaces trunk`.

#### نقاط مهمة للامتحان

| الخاصية | الـ Layer 2 Switch | الـ Layer 3 Switch | الـ Router |
|---|---|---|---|
| أساس القرار | عنوان MAC | MAC داخل الـ VLAN وIP بين الـ VLANs | عنوان IP |
| الـ Broadcast Domains | واحد لكل VLAN | واحد لكل VLAN أو Port موجّه | واحد لكل Interface |
| الموقع المعتاد | الـ Access Layer | التوزيع والنواة | حافة WAN والإنترنت |

- الـ Switch يتعلم من عنوان MAC **المصدر** ويقرر الـ Forwarding بعنوان MAC **الوجهة**.
- الـ Broadcast والعناوين المجهولة (Unknown Unicast) تُغرق داخل الـ VLAN فقط.
- التوجيه على الـ Layer 3 Switch يحتاج `ip routing` وSVI أو Port موجّهاً.
- كل Port في الـ Switch يمثل Collision Domain مستقلاً، وكل VLAN تمثل Broadcast Domain مستقلاً.

#### أسئلة مراجعة

1. لديك Layer 2 Switch فيه 24 Port متصلاً، كلها في VLAN واحدة. كم Collision Domain وكم Broadcast Domain فيه؟
   <details><summary>الإجابة</summary>24 Collision Domain (واحد لكل Port) وBroadcast Domain واحد.</details>
2. ماذا يفعل الـ Switch بـ Frame عنوان وجهته غير موجود في جدول MAC؟
   <details><summary>الإجابة</summary>يُغرقه من كل الـ Ports في الـ VLAN نفسها ما عدا الـ Port الذي وصل منه.</details>
3. ما الفرق بين SVI والـ Port الموجّه على الـ Layer 3 Switch؟
   <details><summary>الإجابة</summary>الـ SVI هي Interface منطقية تمثل VLAN كاملة وتخدم كل الـ Ports فيها، أما الـ Port الموجّه فهو Port فعلي حُوّل بـ `no switchport` إلى Interface من الطبقة الثالثة لا تنتمي إلى أي VLAN.</details>
4. لماذا يُفضّل الـ Layer 3 Switch على الـ Router للتوجيه بين VLANs داخل الحرم؟
   <details><summary>الإجابة</summary>لأنه يوجّه في الـ Hardware بسرعة الخط وبكثافة Ports عالية، بينما الـ Router أنسب لحافة WAN وخدماتها.</details>
5. أعطيت الـ Interface `Vlan30` عنواناً لكنها بقيت `down/down`. ما سببان محتملان؟
   <details><summary>الإجابة</summary>أن VLAN 30 غير منشأة على الـ Switch، أو أنه لا يوجد أي Access Port أو Trunk نشط يحمل VLAN 30.</details>

#### اللابات وبنك الأسئلة

- [Lab 03-01: تعلّم عناوين MAC وعدادات الـ Interfaces وPort Security](../../../ccna/03-ethernet-and-switching/labs/ccna-lab-03-01-mac-learning-port-security/README.md) — المستوى الأساسي.
- [Lab 07-02: التوجيه بين VLANs على Switch متعدد الطبقات بـ SVI Interfaces](../../../ccna/07-inter-vlan-routing/labs/ccna-lab-07-02-multilayer-switch-svi/README.md) — المستوى المتوسط.
- [Lab 07-03: البحث عن أعطال التوجيه بين VLANs](../../../ccna/07-inter-vlan-routing/labs/ccna-lab-07-03-inter-vlan-fault-hunt/README.md) — المستوى المتقدم.
- [بنك أسئلة الموضوع 1.1.b](../../../questions/ccna-200-301-v1.1/1.1.b.yaml) — 21 سؤالاً، ويمكن حلها في [محاكي الامتحانات](../../../exam/index.html) من «اختبار موضوع».
- [وحدة CCNA 01: أساسيات الشبكات](../../../ccna/01-network-fundamentals/README.md) للشرح الكامل بالإنجليزية.

<a id="topic-1.1.c"></a>
### 1.1.c — الجدران النارية من الجيل التالي وأنظمة منع التسلل (Next-generation firewalls and IPS)

#### الشرح

**الـ Firewall** جهاز أمني يقف بين مناطق ذات مستويات ثقة مختلفة، مثل الشبكة الداخلية والإنترنت، ويقرر أي حركة مرور يُسمح لها بالعبور. الـ Firewall التقليدي **ذو الحالة (Stateful)** يتذكر الـ Sessions التي بدأت من الداخل في **جدول الاتصالات (Connection Table)**، فيسمح تلقائياً بالردود العائدة لها، ويرفض أي اتصال يبدأ من الخارج ما لم تسمح به قاعدة صريحة. وهذا أقوى من قائمة التحكم في الوصول البسيطة على الـ Router، التي تفحص كل Packet منفردة دون أن تعرف إن كانت جزءاً من Session قائمة.

يعتمد التصميم على **المناطق (Zones)**: منطقة داخلية (Inside) عالية الثقة، ومنطقة خارجية (Outside) منخفضة الثقة، وغالباً **منطقة منزوعة السلاح (DMZ)** توضع فيها الـ Servers التي يجب أن يصل إليها الجمهور، مثل الـ Web Server، حتى إذا اختُرقت لا يصل المهاجم مباشرة إلى الشبكة الداخلية.

**الـ Firewall من الجيل التالي (Next-Generation Firewall - NGFW)** يضيف إلى الفحص ذي الحالة قدرات أعمق، أهمها:

- **التعرف على التطبيقات والتحكم فيها (Application Visibility and Control - AVC):** يميز التطبيق الحقيقي حتى لو استخدم Port غير معتاد، فيستطيع مثلاً منع تطبيق مشاركة ملفات يتنكر على الـ Port 443.
- **فلترة عناوين الويب (URL Filtering)** حسب الفئة والسمعة.
- **الحماية من الـ Malware المتقدمة (Advanced Malware Protection - AMP)** بفحص الملفات العابرة.
- **ربط الـ Policies بهوية المستخدم** وليس بعنوان IP فقط.
- **نظام منع تسلل مدمج (IPS).**

**نظام منع التسلل (Intrusion Prevention System - IPS)** يفحص الحركة المارة عبره **في المسار (Inline)**، ويقارنها بتواقيع (Signatures) لهجمات معروفة أو بأنماط سلوك شاذة، فإذا وجد تطابقاً أسقط الـ Packets فوراً. أما **نظام كشف التسلل (IDS)** فيستقبل **نسخة** من الحركة، عبر Port مرآة (SPAN) مثلاً، ولذلك يستطيع التنبيه فقط ولا يستطيع منع الـ Packet الأصلية. الفرق الجوهري: الـ IPS يمنع ويضيف تأخيراً بسيطاً، والـ IDS يراقب دون أن يؤثر في الحركة.

في منتجات Cisco الحالية تُجمع هذه القدرات في **Cisco Secure Firewall** (المعروف سابقاً باسم Firepower)، ومحرك الـ IPS فيه مبني على **Snort**. وللامتحان يكفيك فهم الدور والموقع، لا تفاصيل إعداد المنتج.

#### مثال عملي

**تتبّع ثلاثة اتصالات عبر NGFW على حافة شبكة شركة:**

| الاتصال | ما يفعله الـ Firewall | النتيجة |
|---|---|---|
| موظف `10.1.1.50` يفتح موقعاً عبر HTTPS | يسجل الـ Session في جدول الاتصالات، ويطابق فئة الموقع مع الـ URL Policy، ويسمح بالردود العائدة تلقائياً | مسموح |
| جهاز من الإنترنت يحاول الاتصال بـ `10.1.1.50` على الـ Port 3389 | لا توجد Session مسجلة ولا قاعدة تسمح من Outside إلى Inside | مرفوض |
| زائر من الإنترنت يفتح الـ Web Server في الـ DMZ `192.0.2.10` على الـ Port 443 | قاعدة تسمح Outside ← DMZ على 443، ثم يفحص محرك الـ IPS المحتوى فيجد طلباً يطابق توقيع هجوم حقن معروف | تُسقط الـ Packets ويُسجَّل حدث تسلل |

**موقع الأجهزة في التصميم:**

```text
Internet ── [Edge Router] ── [NGFW + IPS] ──┬── Inside: campus switches (10.1.0.0/16)
                                             └── DMZ: web server 192.0.2.10
                       SPAN copy ──► [IDS sensor]   (يراقب فقط)
```

لاحظ أن الـ IPS في المسار فيستطيع الإسقاط، أما مستشعر الـ IDS فيستقبل نسخة فقط.

#### الأخطاء الشائعة

- **الخلط بين IDS وIPS.** الـ IDS لا يقع في مسار الحركة ولا يمنعها، والـ IPS يقع في المسار ويمنع.
- **الظن أن قائمة ACL على الـ Router تعادل جداراً نارياً ذا حالة.** قائمة ACL القياسية والموسعة لا تتذكر الـ Sessions.
- **وضع Server عام داخل الشبكة الداخلية** بدلاً من الـ DMZ، فيصبح اختراقه بوابة إلى كل الشبكة.
- **الاعتماد على رقم الـ Port وحده لمعرفة التطبيق.** هذا ما يتجاوزه الـ NGFW بالتعرف على التطبيقات.

#### استكشاف الأعطال

1. إذا انقطع تطبيق بعد تركيب Firewall، حدد المناطق (Zones) التي يعبرها الاتصال (مثل Inside ← Outside) ثم ابحث عن القاعدة التي تطابقه.
2. افحص سجلات الاتصال: هل ظهرت الـ Session ثم رُفضت، أم لم تصل إلى الجدار أصلاً؟ في الحالة الثانية المشكلة في التوجيه قبله.
3. إذا كانت الـ Session مسموحة ثم انقطعت، راجع أحداث الـ IPS: قد يكون توقيع ما أسقطها خطأً (False Positive).
4. تأكد أن الحركة متماثلة المسار: إذا خرجت الـ Session من Firewall وعادت عبر آخر، يرفض الثاني الرد لأنه لا يعرف الـ Session.

#### نقاط مهمة للامتحان

- الـ Firewall ذو الحالة يتذكر الـ Sessions ويسمح بالردود تلقائياً، والـ ACL التقليدية لا تتذكر شيئاً.
- الـ NGFW = فحص ذو حالة + تعرّف على التطبيقات + فلترة URL + حماية من الـ Malware + IPS.
- الـ IPS في المسار (Inline) ويمنع، والـ IDS خارج المسار (نسخة عبر SPAN) وينبّه فقط.
- الـ Servers المكشوفة للإنترنت مكانها الـ DMZ، والحركة من الخارج إلى الداخل مرفوضة افتراضياً.
- كشف الهجمات يتم بالتواقيع (Signatures) أو برصد السلوك الشاذ (Anomaly).

#### أسئلة مراجعة

1. ما الذي يجعل الـ Firewall «ذا حالة»؟
   <details><summary>الإجابة</summary>أنه يحتفظ بجدول للـ Sessions القائمة ويسمح بالردود العائدة لها تلقائياً، بدلاً من فحص كل Packet منفردة.</details>
2. شركة تريد أن تراقب الهجمات دون أي خطر على الـ Latency أو توفر الخدمة إذا تعطل الجهاز. هل تختار IDS أم IPS؟
   <details><summary>الإجابة</summary>IDS، لأنه يستقبل نسخة من الحركة ولا يقع في مسارها، فتعطله لا يقطع الخدمة. لكنه لا يمنع الهجمات.</details>
3. اذكر قدرتين يضيفهما الـ NGFW إلى الـ Firewall ذي الحالة.
   <details><summary>الإجابة</summary>من بينها: التعرف على التطبيقات والتحكم فيها، وفلترة عناوين الويب، والحماية من الـ Malware، ونظام IPS مدمج، وربط الـ Policy بهوية المستخدم.</details>
4. أين يوضع الـ Web Server العام في تصميم من ثلاث مناطق، ولماذا؟
   <details><summary>الإجابة</summary>في الـ DMZ، حتى يصل إليه الجمهور دون أن يُفتح أي طريق مباشر من الإنترنت إلى الشبكة الداخلية.</details>
5. تطبيق غير مسموح به يستخدم الـ Port TCP 443 ليتخفى في حركة HTTPS. أي قدرة في الـ NGFW تكشفه؟
   <details><summary>الإجابة</summary>التعرف على التطبيقات والتحكم فيها (AVC)، لأنها تميز التطبيق من سلوكه ومحتواه لا من رقم الـ Port.</details>

#### اللابات وبنك الأسئلة

- [Lab 01-04: SOHO Router وحرم ثنائي الطبقات — بناء كل مكوّن والتعرف عليه](../../../ccna/01-network-fundamentals/labs/ccna-lab-01-04-soho-two-tier-campus-roles/README.md) — المستوى الأساسي.
- [Lab 01-06: مقر ثلاثي الطبقات وفرع ثنائي الطبقات عبر WAN — موضع الـ Firewall وIPS](../../../ccna/01-network-fundamentals/labs/ccna-lab-01-06-three-tier-wan-ngfw-ips-media/README.md) — المستوى المتوسط.
- [Lab 01-08: اثنتا عشرة تذكرة أعطال عبر المعماريات](../../../ccna/01-network-fundamentals/labs/ccna-lab-01-08-architecture-ticket-set/README.md) — المستوى المتقدم.
- [بنك أسئلة الموضوع 1.1.c](../../../questions/ccna-200-301-v1.1/1.1.c.yaml) — 20 سؤالاً، ويمكن حلها في [محاكي الامتحانات](../../../exam/index.html) من «اختبار موضوع».
- [وحدة CCNA 01: أساسيات الشبكات](../../../ccna/01-network-fundamentals/README.md) للشرح الكامل بالإنجليزية.

<a id="topic-1.1.d"></a>
### 1.1.d — نقاط الوصول اللاسلكية (Access points)

#### الشرح

**الـ Access Point (AP)** هو الجهاز الذي يربط الأجهزة اللاسلكية بالشبكة السلكية. يتحدث الـ Access Point مع الـ Clients بمعايير **IEEE 802.11** عبر موجات الراديو، ثم ينقل إطاراتهم إلى شبكة Ethernet عبر Port سلكي يتصل غالباً بـ Access Switch. يمكن تشبيهه بـ Bridge بين وسطين: الهواء والـ Cable. ولأن الوسط اللاسلكي مشترك بين كل الـ Clients على القناة نفسها، تعمل الشبكة اللاسلكية بنظام **الاتجاه النصفي (Half Duplex)**: جهاز واحد فقط يرسل في اللحظة الواحدة على القناة، ويُستخدم أسلوب **CSMA/CA** لتجنب التصادم بدلاً من اكتشافه.

يعلن الـ Access Point عن شبكة لاسلكية أو أكثر، لكل منها اسم يسمى **SSID**، وترتبط كل شبكة لاسلكية عادةً بـ VLAN على الجانب السلكي. لذلك إذا كان الـ Access Point يخدم أكثر من SSID، يكون الـ Port المتصل به على الـ Switch **Trunk** في الغالب. أما منطقة التغطية التي تخدمها نقطة واحدة فتسمى **BSS**، ويُعرَّف كل BSS بعنوان MAC لراديو الـ Access Point ويسمى **BSSID**.

توجد ثلاثة أنماط رئيسية لنشر الـ Access Points:

- **Autonomous AP:** يُدار كل واحد منفرداً ويحمل إعداده الكامل. هذا النمط مناسب لعدد قليل جداً من النقاط، لكن إدارته تصعب كلما زاد العدد.
- **Lightweight AP:** يعمل تحت إدارة **Controller لاسلكي (WLC)**. تتولى النقطة الوظائف الآنية مثل إرسال الإشارات واستقبالها والتشفير، بينما يتولى الـ Controller الإدارة والمصادقة والتنقل. هذا التقسيم يسمى **Split-MAC**. تتواصل النقطة مع الـ Controller عبر Tunnel **CAPWAP** الذي يستخدم الـ Port UDP 5246 للتحكم والـ Port UDP 5247 للبيانات، وقناة التحكم فيه مشفرة.
- **Access Points مُدارة من السحابة (Cloud-based):** مثل Cisco Meraki، حيث تأتي الإدارة من منصة سحابية عبر الإنترنت.

وللـ Access Point الخفيف **أوضاع تشغيل (AP Modes)**، أشهرها للامتحان: **Local** (الوضع الافتراضي) وفيه تمر كل حركة الـ Clients داخل CAPWAP Tunnel إلى الـ Controller، و**FlexConnect** وفيه تستطيع النقطة في فرع بعيد تحويل حركة الـ Clients محلياً إلى الشبكة السلكية في الفرع دون إرسالها إلى الـ Controller في المقر الرئيسي. وتوجد أوضاع أخرى لا تخدم الـ Clients أو تخدم أغراضاً خاصة، مثل **Monitor** (رصد الترددات والـ Access Points الدخيلة)، و**Sniffer** (التقاط الـ Frames اللاسلكية لتحليلها)، و**Bridge/Mesh** (ربط النقاط لاسلكياً ببعضها)، وتفاصيلها في المجال 2.

تحصل معظم الـ Access Points الحديثة على الطاقة من الـ Port في الـ Switch نفسه عبر **PoE**، وهذا يسهّل تركيبها في السقف بعيداً عن مآخذ الكهرباء.

#### مثال عملي

**تخطيط الـ Port على الـ Switch لـ Access Point بنمطين مختلفين:**

| النمط | الـ Port على الـ Switch | السبب |
|---|---|---|
| خفيف في وضع Local | Access Port في الـ Management VLAN | كل حركة الـ Clients داخل CAPWAP Tunnel، فالـ Switch لا يرى إلا عنوان الـ Access Point |
| خفيف في وضع FlexConnect مع شبكتين لاسلكيتين | Trunk يحمل الـ Management VLAN والـ VLANs الخاصة بالـ Clients | النقطة تضع حركة كل SSID على الـ VLAN الخاصة به محلياً |

إعداد الـ Port في الحالة الأولى، مع التحقق من الطاقة واكتشاف النقطة:

```text
ASW1(config)# interface GigabitEthernet1/0/10
ASW1(config-if)# description AP-FLOOR2
ASW1(config-if)# switchport mode access
ASW1(config-if)# switchport access vlan 50
ASW1(config-if)# spanning-tree portfast
ASW1(config-if)# end
ASW1# show cdp neighbors Gi1/0/10
Device ID        Local Intrfce     Holdtme    Capability  Platform  Port ID
AP-FLOOR2        Gig 1/0/10        142          T B I     C9120AXI- Gig 0
```

(المخرجات تمثيلية.) تحصل النقطة على عنوان من VLAN 50 عبر DHCP، ثم تبحث عن الـ Controller، ثم تبني CAPWAP Tunnel إليه وتنزّل إعدادها منه.

#### الأخطاء الشائعة

- **وضع Access Point في وضع FlexConnect على Access Port** بينما يحتاج إلى عدة VLANs محلية، فتتعطل الشبكات اللاسلكية التي ترتبط بـ VLANs غير موجودة على الـ Port.
- **الظن أن الـ Access Point يعمل كـ Router.** الـ Access Point في الشبكات المؤسسية يعمل كـ Bridge في الطبقة الثانية، أما الـ Router اللاسلكي المنزلي فيجمع عدة أجهزة في جهاز واحد.
- **حجب الـ CAPWAP Ports** بقائمة ACL أو Firewall بين النقطة والـ Controller، فلا تنضم النقطة إليه.
- **ميزانية PoE غير كافية**، فتعمل النقطة بطاقة منخفضة وتُعطّل بعض أجهزة الراديو أو لا تقلع أصلاً.

#### استكشاف الأعطال

1. تحقق من الطبقة الأولى: هل الـ Port `connected`؟ وهل تحصل النقطة على طاقة كافية (`show power inline`)؟
2. تحقق من اكتشاف النقطة بـ `show cdp neighbors` أو `show lldp neighbors`.
3. تأكد أن النقطة حصلت على عنوان IP من الـ VLAN الصحيحة، وأنها تستطيع الوصول إلى الـ Controller.
4. على الـ Controller، تحقق أن النقطة ظاهرة ومنضمة، وأن وضعها (Local أو FlexConnect) يطابق التصميم.
5. إذا اتصل الـ Client ولم يحصل على عنوان، تحقق من ربط الـ SSID بالـ VLAN ومن وجود تلك الـ VLAN على الـ Trunk.

#### نقاط مهمة للامتحان

- الـ Access Point هو Bridge من الطبقة الثانية بين 802.11 وEthernet، والوسط اللاسلكي نصف اتجاه ويستخدم CSMA/CA.
- الـ Access Point المستقل يُدار منفرداً، والخفيف يُدار من WLC بنموذج Split-MAC عبر CAPWAP.
- CAPWAP: الـ Port UDP 5246 للتحكم (مشفر) والـ Port UDP 5247 للبيانات.
- وضع Local يرسل حركة الـ Clients إلى الـ Controller، ووضع FlexConnect يحوّلها محلياً في الفرع.
- كل SSID يرتبط بـ VLAN، فالـ Port المتصل بنقطة تحوّل محلياً عدة SSIDs يكون Trunk.

#### أسئلة مراجعة

1. لماذا تعمل الشبكة اللاسلكية بنظام الاتجاه النصفي؟
   <details><summary>الإجابة</summary>لأن كل الـ Clients على القناة نفسها يتشاركون وسط الراديو، ولا يستطيع إلا جهاز واحد الإرسال في اللحظة نفسها دون تداخل.</details>
2. ما البروتوكول الذي يربط الـ Access Point الخفيف بالـ Controller، وما رقما الـ Port اللذان يستخدمهما؟
   <details><summary>الإجابة</summary>CAPWAP، ويستخدم UDP 5246 للتحكم وUDP 5247 للبيانات.</details>
3. في أي وضع يستطيع Access Point في فرع بعيد تحويل حركة الـ Clients محلياً؟
   <details><summary>الإجابة</summary>وضع FlexConnect.</details>
4. ما الفرق بين SSID وBSSID؟
   <details><summary>الإجابة</summary>الـ SSID اسم الشبكة اللاسلكية الذي يراه المستخدم، أما الـ BSSID فهو عنوان MAC لراديو الـ Access Point الذي يميز منطقة الخدمة.</details>
5. شركة لديها 3 Access Points فقط في مكتب صغير ولا تريد شراء Controller. أي نمط نشر يناسبها، وما عيبه إذا كبرت الشركة؟
   <details><summary>الإجابة</summary>Access Points مستقلة (أو مُدارة من السحابة). عيب النقاط المستقلة أن كل واحدة تُعدّ منفردة، فيصعب الحفاظ على إعداد موحد عندما يزداد عددها.</details>

#### اللابات وبنك الأسئلة

- [Lab 11-01: شبكة لاسلكية عبر WLC بتشفير WPA2/WPA3 و802.1X](../../../ccna/11-wireless-networking/labs/ccna-lab-11-01-wlc-wlan-wpa2-wpa3/README.md) — المستوى الأساسي.
- [Lab 11-02: دمج WLC في شبكة الحرم مع LAG وفرع FlexConnect](../../../ccna/11-wireless-networking/labs/ccna-lab-11-02-campus-wlc-integration/README.md) — المستوى المتوسط.
- [Lab 11-03: استكشاف أعطال الشبكة اللاسلكية](../../../ccna/11-wireless-networking/labs/ccna-lab-11-03-wireless-troubleshooting/README.md) — المستوى المتقدم.
- [بنك أسئلة الموضوع 1.1.d](../../../questions/ccna-200-301-v1.1/1.1.d.yaml) — 20 سؤالاً، ويمكن حلها في [محاكي الامتحانات](../../../exam/index.html) من «اختبار موضوع».
- [وحدة CCNA 01: أساسيات الشبكات](../../../ccna/01-network-fundamentals/README.md) و[وحدة CCNA 11: الشبكات اللاسلكية](../../../ccna/11-wireless-networking/README.md) للشرح الكامل بالإنجليزية.

<a id="topic-1.1.e"></a>
### 1.1.e — وحدات التحكم (Controllers)

#### الشرح

كلمة **الـ Controller** في الشبكات تعني جهازاً أو برنامجاً يدير مجموعة من الأجهزة الأخرى مركزياً بدلاً من إدارة كل جهاز منفرداً. في نطاق CCNA يظهر نوعان رئيسيان: **الـ Controller في الشبكة اللاسلكية (Wireless LAN Controller - WLC)**، و**الـ Controller في الشبكات المعرّفة بالبرمجيات (SDN Controller)** مثل Cisco Catalyst Center المعروف سابقاً باسم DNA Center.

**الـ Controller اللاسلكي** يدير الـ Lightweight APs. كل Access Point يبني مع الـ Controller Tunnel من نوع **CAPWAP**، وتُقسَّم الوظائف بينهما وفق نموذج **Split-MAC**: الـ Access Point يتولى الأعمال الآنية القريبة من الراديو، مثل إرسال الإشارات (Beacons) والرد على طلبات البحث وتشفير الـ Frames وإرسال الإقرارات، أما الـ Controller فيتولى:

- **إدارة الترددات (Radio Resource Management - RRM):** اختيار القنوات وقدرة الإرسال لكل نقطة تلقائياً لتقليل التداخل.
- **مصادقة الـ Clients وربطهم:** بالتعاون مع RADIUS Server عند استخدام 802.1X.
- **التنقل (Roaming):** نقل الـ Client من نقطة إلى أخرى دون انقطاع، حتى بين Controllers مختلفة.
- **الـ Policies المركزية:** الـ SSIDs وربطها بالـ VLANs والـ QoS واكتشاف الـ Rogue APs.
- **إدارة البرمجيات:** تنزيل النسخة الصحيحة من نظام التشغيل إلى كل Access Point عند انضمامه.

يأتي الـ Controller اللاسلكي بعدة أشكال: جهاز مستقل في مركز البيانات، أو برنامج مدمج في Switch أو في أحد الـ Access Points، أو نسخة افتراضية تعمل في السحابة أو على Server افتراضي. ومنتج Cisco الحالي هو عائلة **Catalyst 9800**. ويتصل الـ Controller بالـ Switch عادةً بـ Trunk Link أو بمجموعة Links مجمّعة (LAG) لأنه يحمل حركة عدة VLANs.

أما **SDN Controller** فيدير الشبكة السلكية واللاسلكية كلها من نقطة مركزية. وهو لا يمرر حركة المستخدمين، بل يتعامل مع **الـ Control Plane والإدارة**: يتواصل نزولاً مع الأجهزة عبر **Southbound APIs** مثل NETCONF وRESTCONF وSSH وSNMP، ويعرض صعوداً **Northbound APIs** من نوع REST تستخدمها التطبيقات وأدوات الأتمتة. التفاصيل الكاملة لهذا النوع تأتي في المجال 6 من الامتحان، والمطلوب هنا معرفة دوره العام.

#### مثال عملي

**مسار انضمام Access Point خفيف إلى الـ Controller خطوة بخطوة:**

| الخطوة | ما يحدث |
|---|---|
| 1 | يحصل الـ Access Point على الطاقة من الـ Switch عبر PoE ويُقلع |
| 2 | يطلب عنوان IP من الـ DHCP Server في الـ Management VLAN |
| 3 | يجمع عناوين الـ Controllers المرشحة بعدة طرق: إرسال طلب اكتشاف CAPWAP بالـ Broadcast في شبكته المحلية (ينجح فقط إذا كان الـ Controller في الـ Subnet نفسه أو مُرِّر الـ Broadcast بـ `ip helper-address`)، وعناوين مخزنة في ذاكرته من انضمام سابق أو مضبوطة يدوياً (Primary/Secondary/Tertiary)، والخيار 43 في رد DHCP، واستعلام DNS عن الاسم `CISCO-CAPWAP-CONTROLLER.<domain>` حيث `<domain>` هو النطاق الذي أعطاه DHCP. ويمكن أيضاً تزويده بالعنوان عبر خدمة Plug and Play (PnP) |
| 4 | يرسل طلب اكتشاف ثم طلب انضمام عبر CAPWAP (UDP 5246) |
| 5 | إذا اختلفت نسخة البرنامج، ينزّل النسخة المطابقة للـ Controller ويعيد التشغيل |
| 6 | ينزّل إعداد الـ SSIDs والقنوات ويبدأ خدمة الـ Clients |

التحقق على Controller من طراز Catalyst 9800:

```text
WLC1# show ap summary
Number of APs: 2

AP Name          Slots  AP Model        Ethernet MAC    Radio MAC       Location   Country  IP Address   State
-----------------------------------------------------------------------------------------------------------------
AP-FLOOR1        2      C9120AXI-B      a0f8.4912.3a10  a0f8.4913.c2e0  default    US       10.50.0.21   Registered
AP-FLOOR2        2      C9120AXI-B      a0f8.4912.4b20  a0f8.4913.d3f0  default    US       10.50.0.22   Registered
```

(المخرجات تمثيلية ومختصرة، وترتيب الأعمدة وأسماؤها يختلفان بين إصدارات IOS XE؛ فالإصدارات الأحدث مثلاً تعرض رمز الدولة `CC` والنطاق التنظيمي `RD` في عمودين. اللاحقة `-B` في اسم الطراز تشير إلى النطاق التنظيمي الأمريكي بما يتوافق مع الدولة `US`.) الحالة `Registered` تعني أن النقطة أكملت الانضمام، فإذا غابت نقطة من القائمة فالمشكلة في خطوة من الخطوات السابقة.

#### الأخطاء الشائعة

- **الظن أن كل حركة الـ Clients تمر دائماً عبر الـ Controller.** هذا صحيح في وضع Local، لكن في وضع FlexConnect تُحوّل الحركة محلياً في الفرع.
- **الخلط بين الـ Controller اللاسلكي وSDN Controller.** الأول يدير الـ Access Points ويقع في مسار بيانات الـ Wireless في الوضع المركزي، والثاني يدير الشبكة كلها ولا يمرر بيانات المستخدمين.
- **حجب الـ CAPWAP Ports** في Firewall بين الفرع والمقر، فتفشل النقاط في الانضمام.
- **نسيان الخيار 43 أو سجل DNS** عندما يكون الـ Controller في Subnet مختلف عن الـ Access Points، فلا يصل إليه الـ Discovery Broadcast.

#### استكشاف الأعطال

1. إذا لم يظهر Access Point في `show ap summary`، تأكد أولاً أنه حصل على طاقة وعنوان IP.
2. اختبر الاتصال من شبكة الـ Access Points إلى عنوان إدارة الـ Controller بـ `ping`.
3. تحقق من آلية الاكتشاف: هل يرسل الـ DHCP Server الخيار 43 بالعنوان الصحيح؟ هل سجل DNS موجود؟
4. تحقق أن UDP Port 5246 وUDP Port 5247 غير محجوبين في المسار.
5. تحقق من تطابق إعدادات الدولة (Country Code) ومن أن نسخة البرنامج تدعم طراز الـ Access Point.

#### نقاط مهمة للامتحان

- الـ Controller اللاسلكي يدير الـ Access Points الخفيفة مركزياً عبر CAPWAP بنموذج Split-MAC.
- وظائف الـ Controller: إدارة الترددات (RRM) والمصادقة والتنقل والـ Policies وإدارة البرمجيات.
- الـ Access Point يجد الـ Controller بـ Broadcast محلي (الـ Subnet نفسه)، أو من عناوين مخزنة أو مضبوطة يدوياً، أو عبر الخيار 43 في DHCP، أو عبر DNS (`CISCO-CAPWAP-CONTROLLER.<domain>`).
- الـ SDN Controller يستخدم الـ Southbound APIs (NETCONF وRESTCONF وSNMP وSSH) نحو الأجهزة والـ Northbound APIs (REST) نحو التطبيقات.
- الـ Controller قد يكون جهازاً مستقلاً أو مدمجاً في Switch أو Access Point أو افتراضياً في السحابة.

#### أسئلة مراجعة

1. اذكر ثلاث وظائف تنتقل من الـ Access Point إلى الـ Controller في نموذج Split-MAC.
   <details><summary>الإجابة</summary>من بينها: إدارة الترددات (RRM)، ومصادقة الـ Clients، والتنقل بين النقاط، وتطبيق الـ Policies، وإدارة برمجيات النقاط.</details>
2. الـ Access Points في شبكة 10.50.0.0/24 والـ Controller في شبكة أخرى. لماذا لا يكفي الـ Discovery Broadcast، وما الحلان المعتادان؟
   <details><summary>الإجابة</summary>لأن الـ Router لا يمرر الـ Broadcast إلى شبكة أخرى. الحلان: الخيار 43 في DHCP، أو سجل DNS باسم `CISCO-CAPWAP-CONTROLLER`.</details>
3. ما الفرق بين الـ Northbound API والـ Southbound API في SDN Controller؟
   <details><summary>الإجابة</summary>الشمالية تتواصل مع التطبيقات والأدوات فوق الـ Controller (غالباً REST)، والجنوبية تتواصل مع أجهزة الشبكة تحتها (مثل NETCONF وRESTCONF وSNMP).</details>
4. ماذا يعني ظهور Access Point بحالة `Registered` على الـ Controller؟
   <details><summary>الإجابة</summary>أنه أكمل الاكتشاف والانضمام عبر CAPWAP وأصبح تحت إدارة الـ Controller.</details>
5. لماذا يتصل الـ Controller اللاسلكي بالـ Switch غالباً عبر Trunk أو LAG؟
   <details><summary>الإجابة</summary>لأنه يحمل حركة عدة VLANs (الإدارة وشبكات الـ Clients المختلفة)، ويحتاج إلى سعة وLink احتياطي.</details>

#### اللابات وبنك الأسئلة

- [Lab 11-01: شبكة لاسلكية عبر WLC بتشفير WPA2/WPA3 و802.1X](../../../ccna/11-wireless-networking/labs/ccna-lab-11-01-wlc-wlan-wpa2-wpa3/README.md) — المستوى الأساسي.
- [Lab 11-02: دمج WLC في شبكة الحرم مع LAG وفرع FlexConnect](../../../ccna/11-wireless-networking/labs/ccna-lab-11-02-campus-wlc-integration/README.md) — المستوى المتوسط.
- [Lab 11-03: استكشاف أعطال الشبكة اللاسلكية](../../../ccna/11-wireless-networking/labs/ccna-lab-11-03-wireless-troubleshooting/README.md) — المستوى المتقدم.
- [بنك أسئلة الموضوع 1.1.e](../../../questions/ccna-200-301-v1.1/1.1.e.yaml) — 20 سؤالاً، ويمكن حلها في [محاكي الامتحانات](../../../exam/index.html) من «اختبار موضوع».
- [وحدة CCNA 01: أساسيات الشبكات](../../../ccna/01-network-fundamentals/README.md) و[وحدة CCNA 11: الشبكات اللاسلكية](../../../ccna/11-wireless-networking/README.md) للشرح الكامل بالإنجليزية.

<a id="topic-1.1.f"></a>
### 1.1.f — الأجهزة الطرفية (Endpoints)

#### الشرح

**الجهاز الطرفي (Endpoint)**، ويسمى أيضاً **الـ Host**، هو أي جهاز يُنتج البيانات أو يستهلكها على أطراف الشبكة، بعكس أجهزة البنية التحتية كالـ Switches والـ Routers التي تنقل البيانات دون أن تكون مصدرها أو وجهتها النهائية. من أمثلته: الحواسيب المكتبية والمحمولة، والهواتف الذكية، وهواتف IP، والطابعات، وكاميرات المراقبة، وأجهزة إنترنت الأشياء (IoT) مثل الحساسات وأقفال الأبواب الذكية، ونقاط البيع.

لكي يتواصل أي جهاز طرفي عبر شبكة IP يحتاج إلى أربعة إعدادات: **عنوان IP**، و**الـ Subnet Mask**، و**الـ Default Gateway**، وعنوان **DNS Server**. يحصل عليها إما يدوياً (Static) أو تلقائياً من **DHCP Server**، وهو الأسلوب الشائع لأجهزة المستخدمين. ولكل جهاز أيضاً **بطاقة شبكة (NIC)** تحمل عنوان MAC فريداً طوله 48 بتاً.

أهم قرار يتخذه الجهاز الطرفي قبل الإرسال: **هل الوجهة في شبكتي المحلية أم في شبكة بعيدة؟** يطبّق الجهاز عملية AND بين عنوانه والـ Mask، ثم بين عنوان الوجهة والـ Mask نفسه. إذا تساوت النتيجتان فالوجهة محلية، فيسأل عن عنوان MAC الخاص بها مباشرة عبر **ARP**. وإذا اختلفتا فالوجهة بعيدة، فيسأل عن عنوان MAC الخاص بالـ Default Gateway ويرسل الـ Frame إليه، مع إبقاء الـ Destination IP الأصلي في الـ Packet.

تختلف الأجهزة الطرفية في احتياجاتها من الشبكة:

- **هاتف IP** يحتاج إلى زمن استجابة منخفض وجودة خدمة، وغالباً طاقة عبر PoE، ويوضع في **VLAN صوتية (Voice VLAN)** منفصلة. وكثير من هواتف Cisco تحتوي Switch صغيراً يتصل به الحاسوب خلف الهاتف.
- **أجهزة IoT** كثيرة العدد، محدودة القدرات، وغالباً لا تدعم Agents أمان، فتُعزل في VLAN أو شبكة لاسلكية خاصة.
- **الأجهزة المحمولة** تتنقل بين الـ Access Points وتحتاج إلى تنقل سلس.

ومن زاوية الأمان، الأجهزة الطرفية هي الهدف الأكثر تعرضاً للهجمات، ولهذا ظهر مفهوم **حماية الأجهزة الطرفية (Endpoint Security)** ومنتجات تتحقق من حالة الجهاز قبل السماح له بدخول الشبكة.

#### مثال عملي

**قرار الإرسال على جهاز طرفي بالحساب:** الحاسوب `192.168.20.37/26` وبوابته `192.168.20.1`.

| الوجهة | الوجهة AND الـ Mask | شبكة الجهاز | القرار |
|---|---|---|---|
| `192.168.20.50` | `192.168.20.0` | `192.168.20.0` | محلية: ARP عن `192.168.20.50` مباشرة |
| `192.168.20.70` | `192.168.20.64` | `192.168.20.0` | بعيدة رغم تشابه الأرقام: ARP عن الـ Gateway `192.168.20.1` |
| `198.51.100.9` | `198.51.100.0` | `192.168.20.0` | بعيدة: ARP عن الـ Gateway |

لاحظ الصف الثاني: الـ Mask `/26` يجعل حدود الشبكة عند 0 و64 و128 و192، فالعنوان `.70` في شبكة أخرى.

التحقق على حاسوب Linux:

```text
$ ip -4 addr show dev eth0
2: eth0: <BROADCAST,MULTICAST,UP,LOWER_UP> mtu 1500 qdisc fq_codel state UP
    inet 192.168.20.37/26 brd 192.168.20.63 scope global dynamic eth0
$ ip route
default via 192.168.20.1 dev eth0 proto dhcp
192.168.20.0/26 dev eth0 proto kernel scope link src 192.168.20.37
$ ip neigh
192.168.20.1 dev eth0 lladdr 00:1b:54:aa:10:01 REACHABLE
```

(المخرجات تمثيلية ومختصرة.) السطر الأخير يثبت أن الجهاز حلّ عنوان MAC الخاص بالـ Gateway عبر ARP.

#### الأخطاء الشائعة

- **نسيان الـ Default Gateway أو إدخاله خطأً.** يتواصل الجهاز مع جيرانه في الشبكة نفسها فقط، ويفشل في الوصول إلى أي شبكة بعيدة.
- **Mask خاطئ على الجهاز.** قد يظن الجهاز أن وجهة بعيدة محلية فيرسل ARP لا يجيب عليه أحد.
- **عنوان APIPA.** إذا ظهر عنوان من النطاق `169.254.0.0/16` على جهاز Windows فمعناه أن الجهاز لم يصل إلى DHCP Server.
- **عناوين مكررة** تسبب انقطاعاً متقطعاً يصعب تشخيصه.
- **وضع أجهزة IoT مع أجهزة الموظفين** في الشبكة نفسها دون عزل.

#### استكشاف الأعطال

1. اعرض إعداد IP على الجهاز (`ipconfig /all` على Windows، أو `ip addr` و`ip route` على Linux، أو `ifconfig` و`netstat -rn` على macOS).
2. احسب شبكة الجهاز من العنوان والـ Mask، وتأكد أن الـ Gateway داخل الشبكة نفسها.
3. اختبر بالترتيب: `ping` إلى عنوان الجهاز نفسه، ثم الـ Gateway، ثم عنوان بعيد بالرقم، ثم اسم نطاق. فشل الخطوة الأخيرة وحدها يشير إلى DNS.
4. افحص جدول ARP على الجهاز (`arp -a`) لترى هل حلّ عنوان الـ Gateway.
5. على الـ Switch، تحقق أن الـ Port المتصل بالجهاز في الـ VLAN الصحيحة وأن عنوان MAC الخاص به ظاهر في جدول MAC.

#### نقاط مهمة للامتحان

- الجهاز الطرفي يحتاج إلى أربعة إعدادات: العنوان والـ Mask والـ Default Gateway وDNS Server.
- الجهاز يقرر «محلي أم بعيد» بمقارنة نتيجة AND مع الـ Mask، ولا يتصل بالـ Router إلا للوجهات البعيدة.
- عند الإرسال لوجهة بعيدة يكون الـ Destination MAC هو عنوان الـ Gateway، والـ Destination IP هو الوجهة الحقيقية.
- العنوان `169.254.x.x` يعني فشل DHCP على الجهاز.
- هواتف IP تُفصل في Voice VLAN وتعتمد غالباً على PoE، وأجهزة IoT تُعزل أمنياً.

#### أسئلة مراجعة

1. حاسوب عنوانه `10.4.4.10/24` وبوابته `10.4.5.1`. هل يستطيع الوصول إلى الإنترنت؟ ولماذا؟
   <details><summary>الإجابة</summary>لا، لأن الـ Gateway `10.4.5.1` ليس في شبكة الجهاز `10.4.4.0/24`، فلا يستطيع الجهاز حل عنوان MAC الخاص به عبر ARP.</details>
2. جهاز `172.16.8.200/25` يريد الإرسال إلى `172.16.8.100`. هل يرسل ARP عن الوجهة أم عن الـ Gateway؟
   <details><summary>الإجابة</summary>عن الـ Gateway: شبكة الجهاز `172.16.8.128/25` وشبكة الوجهة `172.16.8.0/25`، فهما مختلفتان.</details>
3. ما الذي يعنيه ظهور العنوان `169.254.31.7` على حاسوب Windows؟
   <details><summary>الإجابة</summary>أن الجهاز لم يتلقَّ رداً من DHCP Server فأعطى نفسه عنواناً تلقائياً من نطاق APIPA.</details>
4. لماذا تُعزل أجهزة إنترنت الأشياء غالباً في VLAN مستقلة؟
   <details><summary>الإجابة</summary>لأنها كثيرة ومحدودة القدرات الأمنية وصعبة التحديث، فعزلها يحد من أثر اختراق أي منها على بقية الشبكة.</details>
5. يصل الجهاز إلى `198.51.100.9` بـ `ping` لكنه لا يفتح الموقع باسمه. أين المشكلة على الأرجح؟
   <details><summary>الإجابة</summary>في DNS: الاتصال بعنوان IP يعمل، فالعنوان والـ Gateway سليمان، لكن ترجمة الاسم إلى عنوان تفشل.</details>

#### اللابات وبنك الأسئلة

- [Lab 01-04: SOHO Router وحرم ثنائي الطبقات — بناء كل مكوّن والتعرف عليه](../../../ccna/01-network-fundamentals/labs/ccna-lab-01-04-soho-two-tier-campus-roles/README.md) — المستوى الأساسي.
- [Lab 01-06: مقر ثلاثي الطبقات وفرع ثنائي الطبقات عبر WAN](../../../ccna/01-network-fundamentals/labs/ccna-lab-01-06-three-tier-wan-ngfw-ips-media/README.md) — المستوى المتوسط.
- [Lab 01-08: اثنتا عشرة تذكرة أعطال عبر المعماريات](../../../ccna/01-network-fundamentals/labs/ccna-lab-01-08-architecture-ticket-set/README.md) — المستوى المتقدم.
- [بنك أسئلة الموضوع 1.1.f](../../../questions/ccna-200-301-v1.1/1.1.f.yaml) — 20 سؤالاً، ويمكن حلها في [محاكي الامتحانات](../../../exam/index.html) من «اختبار موضوع».
- [وحدة CCNA 01: أساسيات الشبكات](../../../ccna/01-network-fundamentals/README.md) للشرح الكامل بالإنجليزية.

<a id="topic-1.1.g"></a>
### 1.1.g — الخوادم (Servers)

#### الشرح

**الـ Server** جهاز طرفي من نوع خاص: وظيفته تقديم خدمة لعدد كبير من الأجهزة الأخرى التي تسمى **الـ Clients**. تقوم معظم تطبيقات الشبكات على **نموذج الـ Client والـ Server (Client-Server)**: الـ Client يبدأ الاتصال ويرسل طلباً، والـ Server ينتظر الطلبات على **Port** معروف ويرد عليها. وبهذا يختلف عن **نموذج الند للند (Peer-to-Peer)** الذي يكون فيه كل جهاز Client وServer في الوقت نفسه، كما في مشاركة الملفات بين حاسوبين.

كلمة «Server» تصف **الدور** لا شكل الجهاز. قد يكون الـ Server جهازاً مادياً مخصصاً في رف داخل مركز البيانات، أو **Virtual Machine** تعمل مع غيرها على الجهاز المادي نفسه فوق **برنامج المراقبة الافتراضي (Hypervisor)**، أو **Container**، أو خدمة في السحابة. واليوم أغلب الـ Servers في المؤسسات افتراضية.

من أشهر الخدمات التي تقدمها الـ Servers ويجب أن تعرف منافذها:

| الخدمة | الوظيفة | البروتوكول والـ Port |
|---|---|---|
| DHCP | توزيع إعدادات IP على الأجهزة | UDP 67 للـ Server و68 للـ Client |
| DNS | ترجمة الأسماء إلى عناوين | UDP 53 غالباً، وTCP 53 للردود الكبيرة ونقل المناطق (Zones) |
| الويب | صفحات وتطبيقات | TCP 80 لـ HTTP وTCP 443 لـ HTTPS |
| البريد | إرسال البريد بين الـ Servers | TCP 25 لـ SMTP |
| نقل الملفات | رفع الملفات وتنزيلها | TCP 20 و21 لـ FTP، وUDP 69 لـ TFTP |
| المصادقة | التحقق من هوية المستخدمين والأجهزة | RADIUS على UDP 1812 و1813، وTACACS+ على TCP 49 |
| السجلات والوقت | جمع السجلات ومزامنة الساعات | Syslog على UDP 514، وNTP على UDP 123 |

ولأن الـ Server يخدم كثيرين، فهو يحتاج إلى **توفر عالٍ (High Availability)**: بطاقتي شبكة أو أكثر متصلتين بجهازي Switch مختلفين (NIC Teaming)، ومزودي طاقة، وأحياناً عدة Servers خلف **موازن أحمال (Load Balancer)**. ويُعطى الـ Server عادةً **عنواناً ثابتاً** أو حجزاً في DHCP، لأن الـ Clients يجب أن يجدوه في مكان ثابت. وموقعه في التصميم يحدده جمهوره: الـ Servers الخاصة بالموظفين في مركز البيانات الداخلي، والـ Servers الموجهة للجمهور في الـ DMZ خلف الـ Firewall، وكثير من الخدمات انتقلت إلى السحابة.

#### مثال عملي

لدينا Linux Server يقدم خدمتي الويب وDNS. نعرض الـ Ports التي يستمع عليها:

```text
$ ss -tuln
Netid  State   Recv-Q  Send-Q   Local Address:Port    Peer Address:Port
udp    UNCONN  0       0        192.0.2.53:53         0.0.0.0:*
tcp    LISTEN  0       128      192.0.2.53:53         0.0.0.0:*
tcp    LISTEN  0       511      0.0.0.0:443           0.0.0.0:*
tcp    LISTEN  0       128      0.0.0.0:22            0.0.0.0:*
```

(المخرجات تمثيلية.) الـ Server يستمع على DNS بالبروتوكولين، وعلى HTTPS وSSH. وعندما يتصل Client، يستخدم رقم Port مصدر عشوائياً مؤقتاً (Ephemeral Port) مثل 51544، ورقم الـ Destination Port هو 443. والـ Session كلها تُعرّف بخمسة عناصر: عنوانا المصدر والوجهة، ورقما الـ Source Port والـ Destination Port، والبروتوكول.

وعلى الـ Client نتحقق من خدمة DNS:

```text
C:\> nslookup www.example.com 192.0.2.53
Server:  ns1.example.com
Address:  192.0.2.53

Name:    www.example.com
Address:  192.0.2.80
```

(المخرجات تمثيلية.)

#### الأخطاء الشائعة

- **ربط الـ Server بعنوان يتغير من DHCP** دون حجز، فيفقد الـ Clients الوصول إليه بعد تجديد العنوان.
- **الظن أن DNS يعمل على UDP فقط.** الردود الكبيرة ونقل المناطق (Zone Transfer) تستخدم TCP 53.
- **الخلط بين الـ Port على الـ Server والـ Port على الـ Client.** الـ Server يستمع على Port معروف، والـ Client يرسل من Port مؤقت عالٍ.
- **تشغيل خدمة لا تُستخدم** على Server مكشوف، فتزيد مساحة الهجوم.
- **وصل بطاقتي الـ Server بـ Switch واحد**، فيبقى الـ Switch نقطة فشل وحيدة.

#### استكشاف الأعطال

1. تأكد أن الخدمة تعمل وتستمع على الـ Port الصحيح (`ss -tuln` على Linux أو `netstat -an` على Windows).
2. اختبر الاتصال بالشبكة أولاً بـ `ping`، ثم اختبر الـ Port نفسه (مثلاً بمحاولة فتح الصفحة أو `Test-NetConnection` على Windows).
3. افحص الـ Firewall على الـ Server نفسه وفي المسار: قد تعمل الخدمة لكن الـ Port محجوب.
4. إذا كان الـ Server يستمع على `127.0.0.1` فقط فلن يصل إليه أحد من الشبكة.
5. إذا كان الوصول بالاسم يفشل وبالعنوان ينجح، فالعلة في سجلات DNS.

#### نقاط مهمة للامتحان

- الـ Server دور وليس شكلاً: قد يكون مادياً أو افتراضياً أو Container أو خدمة سحابية.
- في نموذج الـ Client والـ Server، الـ Server يستمع على Port معروف والـ Client يبدأ الاتصال من Port مؤقت.
- احفظ أرقام الـ Ports جيداً: DHCP على 67/68، وDNS على 53، وHTTP على 80، وHTTPS على 443، وSSH على 22، وSMTP على 25، وTFTP على 69، وNTP على 123، وSyslog على 514.
- الـ Servers تحتاج عنواناً ثابتاً وتوفراً عالياً (عدة بطاقات وموازنة أحمال).
- الـ Servers المكشوفة للجمهور توضع في الـ DMZ.

#### أسئلة مراجعة

1. ما الفرق بين نموذج الـ Client والـ Server ونموذج الند للند؟
   <details><summary>الإجابة</summary>في الأول جهاز مخصص يقدم الخدمة لكثير من الـ Clients الذين يبدؤون الطلبات، وفي الثاني كل جهاز يقدم الخدمة ويطلبها في الوقت نفسه.</details>
2. جهاز Client يتصل بـ Web Server آمن (HTTPS). ما الـ Destination Port المرجح، وما نوع الـ Source Port؟
   <details><summary>الإجابة</summary>الـ Destination Port هو TCP 443، والـ Source Port هو Port مؤقت عالٍ يختاره نظام تشغيل الـ Client.</details>
3. لماذا يُعطى الـ Server عادةً عنواناً ثابتاً؟
   <details><summary>الإجابة</summary>لأن الـ Clients وسجلات DNS والقواعد الأمنية تشير إليه بعنوانه، وتغيّر العنوان يقطع الوصول إليه.</details>
4. لديك Web Server يعمل والخدمة مفعّلة، لكن الـ Clients من الشبكة لا يصلون إليه بينما يعمل من داخل الـ Server نفسه. ما سببان محتملان؟
   <details><summary>الإجابة</summary>أن الخدمة تستمع على `127.0.0.1` فقط، أو أن جداراً نارياً على الـ Server أو في المسار يحجب الـ Port.</details>
5. ما الذي يميز الـ Server الافتراضي عن الـ Server المادي من جهة الـ Hardware؟
   <details><summary>الإجابة</summary>الـ Server الافتراضي يتشارك الـ Hardware المادي مع آلات أخرى عبر الـ Hypervisor، أما المادي فيستخدم جهازاً كاملاً مخصصاً له.</details>

#### اللابات وبنك الأسئلة

- [Lab 01-04: SOHO Router وحرم ثنائي الطبقات — بناء كل مكوّن والتعرف عليه](../../../ccna/01-network-fundamentals/labs/ccna-lab-01-04-soho-two-tier-campus-roles/README.md) — المستوى الأساسي.
- [Lab 01-06: مقر ثلاثي الطبقات وفرع ثنائي الطبقات عبر WAN](../../../ccna/01-network-fundamentals/labs/ccna-lab-01-06-three-tier-wan-ngfw-ips-media/README.md) — المستوى المتوسط.
- [Lab 01-07: Spine-leaf مع Containers وموظف عن بُعد وسحابة VPC](../../../ccna/01-network-fundamentals/labs/ccna-lab-01-07-spine-leaf-containers-hybrid-cloud/README.md) — المستوى المتوسط.
- [Lab 01-08: اثنتا عشرة تذكرة أعطال عبر المعماريات](../../../ccna/01-network-fundamentals/labs/ccna-lab-01-08-architecture-ticket-set/README.md) — المستوى المتقدم.
- [بنك أسئلة الموضوع 1.1.g](../../../questions/ccna-200-301-v1.1/1.1.g.yaml) — 20 سؤالاً، ويمكن حلها في [محاكي الامتحانات](../../../exam/index.html) من «اختبار موضوع».
- [وحدة CCNA 01: أساسيات الشبكات](../../../ccna/01-network-fundamentals/README.md) للشرح الكامل بالإنجليزية.

<a id="topic-1.1.h"></a>
### 1.1.h — تغذية الطاقة عبر Ethernet (PoE)

#### الشرح

**تغذية الطاقة عبر Ethernet (Power over Ethernet - PoE)** تقنية تنقل التيار الكهربائي المستمر عبر الـ Cable النحاسي نفسه للشبكة الذي ينقل البيانات. الفائدة واضحة: الـ Access Point المثبت في السقف، أو الكاميرا في الممر، أو هاتف IP على المكتب، لا تحتاج إلى مأخذ كهرباء ولا محول طاقة. ويصبح الـ Switch، ومعه مزود طاقة احتياطي (UPS) في غرفة الاتصالات، مصدر الطاقة المركزي لكل هذه الأجهزة، فيسهل التركيب وتصبح إعادة تشغيل الجهاز عن بعد ممكنة بإغلاق الـ Port وفتحه.

يوجد طرفان في كل PoE Link:

- **مصدر الطاقة (Power Sourcing Equipment - PSE):** غالباً Switch يدعم PoE، أو جهاز حقن طاقة (Power Injector) يوضع بين Switch عادي والجهاز.
- **الجهاز المُغذّى (Powered Device - PD):** مثل الـ Access Point أو الهاتف أو الكاميرا.

لا يرسل الـ Switch الطاقة عشوائياً، بل يمر بمراحل تحمي الأجهزة التي لا تدعم PoE:

1. **الاكتشاف (Detection):** يرسل جهداً منخفضاً جداً ويقيس مقاومة مميزة لا توجد إلا في جهاز يدعم PoE. إذا لم يجدها لا يرسل طاقة، فلا يتضرر حاسوب عادي.
2. **التصنيف (Classification):** يعرف فئة الطاقة (Power Class) التي يحتاجها الجهاز، ليحجز له القدر المناسب من الميزانية.
3. **التغذية:** يرسل نحو 48 فولت تيار مستمر (بين 44 و57 فولت حسب المعيار). ويمكن ضبط الطاقة بدقة أكبر بعد التشغيل بالتفاوض عبر CDP أو LLDP.

المعايير التي يجب أن تعرفها:

| المعيار | الاسم الشائع | الطاقة عند الـ Port في الـ Switch | الطاقة المتاحة للجهاز | أزواج الأسلاك المستخدمة |
|---|---|---|---|---|
| IEEE 802.3af (Type 1) | PoE | 15.4 واط | 12.95 واط | زوجان |
| IEEE 802.3at (Type 2) | PoE+ | 30 واط | 25.5 واط | زوجان |
| IEEE 802.3bt (Type 3) | PoE++ | 60 واط | 51 واط | زوجان أو أربعة (أربعة إلزامياً فوق 30 واط، أي الفئتان 5 و6) |
| IEEE 802.3bt (Type 4) | PoE++ | 90 واط | 71.3 واط | أربعة أزواج |

الفرق بين الرقمين في كل صف هو ما يُفقد حرارةً في الـ Cable على مسافة حتى 100 متر.

**فئات الطاقة (Power Classes)** التي يحجز الـ Switch على أساسها عند الـ Port: الفئة 0 = 15.4 واط (الافتراضية لجهاز لا يعلن فئته)، والفئة 1 = 4 واط، والفئة 2 = 7 واط، والفئة 3 = 15.4 واط (هذه الأربع من 802.3af)، والفئة 4 = 30 واط (802.3at)، والفئتان 5 و6 = 45 و60 واط (802.3bt Type 3)، والفئتان 7 و8 = 75 و90 واط (802.3bt Type 4). ولدى Cisco تقنيات خاصة قديمة وحديثة مثل **UPOE** (60 واط) و**UPOE+** (90 واط).

أهم مفهوم تشغيلي هو **ميزانية الطاقة (Power Budget)**: مزود طاقة الـ Switch له قدرة إجمالية محدودة مخصصة لـ PoE. كل جهاز يُشغّل يحجز جزءاً منها، وعندما تنفد لا يحصل الجهاز التالي على طاقة حتى لو كان الـ Port الخاص به سليماً.

#### مثال عملي

**حساب ميزانية:** Access Switch بميزانية PoE قدرها 370 واط. نريد تشغيل 8 Access Points من فئة PoE+ (يحجز لكل منها 30 واط عند الـ Port)، و16 هاتف IP من الفئة 2 (يحجز لكل منها 7 واط)، وكاميرا من الفئة 3 (15.4 واط).

| الأجهزة | العدد | الحجز لكل جهاز | المجموع |
|---|---|---|---|
| PoE+ Access Points | 8 | 30 واط | 240 واط |
| هواتف الفئة 2 | 16 | 7 واط | 112 واط |
| كاميرا الفئة 3 | 1 | 15.4 واط | 15.4 واط |
| **الإجمالي** | | | **367.4 واط** |

يتبقى 2.6 واط فقط، فأي جهاز إضافي سيُرفض. ولو أضفنا كاميرا ثانية لاحتجنا إلى مزود طاقة أكبر أو Switch آخر.

التحقق على الـ Switch:

```text
ASW1# show power inline
Module   Available     Used     Remaining
          (Watts)     (Watts)    (Watts)
------   ---------   --------   ---------
1           370.0      367.4         2.6
Interface Admin  Oper       Power   Device              Class Max
                            (Watts)
--------- ------ ---------- ------- ------------------- ----- ----
Gi1/0/1   auto   on         30.0    C9120AXI-B          4     30.0
Gi1/0/9   auto   on         7.0     IP Phone 8845       2     30.0
Gi1/0/24  auto   on         15.4    Camera-Lobby        3     30.0
Gi1/0/30  auto   off        0.0     n/a                 n/a   30.0
```

(المخرجات تمثيلية ومختصرة.) ويمكن منع الطاقة عن Port لا يحتاج إليها بالأمر `power inline never` داخل الـ Interface، وإعادتها إلى الوضع التلقائي بـ `power inline auto`.

#### الأخطاء الشائعة

- **حساب الميزانية بطاقة الجهاز لا بحجز الـ Port.** الـ Switch يحجز حسب الفئة عند الـ Port (مثلاً 30 واط لـ PoE+) لا حسب ما يستهلكه الجهاز فعلاً، ما لم تُضبط الطاقة بالتفاوض.
- **الظن أن PoE يضر بالأجهزة العادية.** مرحلة الاكتشاف تمنع إرسال الطاقة إلى جهاز لا يدعمها.
- **توصيل Access Point حديث يحتاج إلى PoE+ بـ Port من نوع 802.3af**، فيعمل بقدرات منقوصة أو لا يعمل.
- **نسيان أن الطاقة تمر في الـ Cable نفسه**: الـ Cables الرديئة أو الطويلة جداً تسبب سخونة وانخفاضاً في الجهد.

#### استكشاف الأعطال

1. إذا لم يعمل جهاز PoE، افحص `show power inline <interface>`: حالة `off` مع ميزانية منخفضة تعني نفاد الطاقة.
2. حالة `faulty` أو رسائل `ILPOWER` في السجل تشير إلى مشكلة في الـ Cable أو الجهاز أو تجاوز الحد.
3. تأكد أن الـ Port غير مضبوط على `power inline never`.
4. قارن فئة الجهاز المطلوبة بما يدعمه الـ Switch (PoE أو PoE+ أو أعلى).
5. جرّب Port آخر وCable آخر لتفصل بين عطل الـ Port وعطل الـ Cable.

#### نقاط مهمة للامتحان

- الـ PSE هو مصدر الطاقة (الـ Switch أو الحاقن)، والـ PD هو الجهاز المُغذّى.
- مراحل التشغيل: اكتشاف ثم تصنيف ثم تغذية بنحو 48 فولت تيار مستمر.
- الأرقام: 802.3af = 15.4 واط، و802.3at (PoE+) = 30 واط، و802.3bt = 60 أو 90 واط عند الـ Port.
- ميزانية الطاقة محدودة، وعند نفادها لا تُغذّى أجهزة جديدة.
- `show power inline` يعرض الميزانية والاستهلاك لكل Port.

#### أسئلة مراجعة

1. لماذا لا يتضرر حاسوب عادي عند توصيله بـ PoE Port؟
   <details><summary>الإجابة</summary>لأن الـ Switch يرسل الطاقة فقط بعد أن يكتشف توقيع المقاومة المميز للأجهزة الداعمة لـ PoE.</details>
2. ما الطاقة المتاحة للجهاز في معيار 802.3at، ولماذا هي أقل من طاقة الـ Port؟
   <details><summary>الإجابة</summary>25.5 واط، والفرق عن 30 واط يُفقد حرارةً في الـ Cable على المسافة القصوى.</details>
3. لديك Switch بميزانية 740 واط. كم PoE+ Access Point يمكن تشغيله إذا حُجز لكل واحد منها 30 واط؟
   <details><summary>الإجابة</summary>740 ÷ 30 = 24.67، أي 24 Access Point.</details>
4. أي معيار يستخدم الأزواج الأربعة في الـ Cable لنقل الطاقة؟
   <details><summary>الإجابة</summary>IEEE 802.3bt: النوع Type 4 (حتى 90 واط) يستخدم الأزواج الأربعة دائماً، والنوع Type 3 يستخدمها إلزامياً في الفئتين 5 و6 (فوق 30 واط) ويمكنه في الفئات الأدنى العمل على زوجين. أما 802.3af و802.3at فيستخدمان زوجين فقط. (وتقنيتا Cisco UPOE وUPOE+ تستخدمان الأزواج الأربعة أيضاً.)</details>
5. هناك Port يظهر بحالة `off` في `show power inline` مع أن عليه Access Point، والمتبقي من الميزانية 3 واط. ما السبب وما الحل؟
   <details><summary>الإجابة</summary>نفدت ميزانية الطاقة. الحل: إيقاف الطاقة عن Ports لا تحتاجها، أو تقليل الحجز بالتفاوض، أو مزود طاقة أكبر، أو نقل الجهاز إلى Switch آخر.</details>

#### اللابات وبنك الأسئلة

- [Lab 11-01: شبكة لاسلكية عبر WLC بتشفير WPA2/WPA3 و802.1X](../../../ccna/11-wireless-networking/labs/ccna-lab-11-01-wlc-wlan-wpa2-wpa3/README.md) — المستوى الأساسي.
- [Lab 01-06: مقر ثلاثي الطبقات وفرع ثنائي الطبقات عبر WAN — خطة الوسائط وPoE](../../../ccna/01-network-fundamentals/labs/ccna-lab-01-06-three-tier-wan-ngfw-ips-media/README.md) — المستوى المتوسط.
- [Lab 01-08: اثنتا عشرة تذكرة أعطال عبر المعماريات](../../../ccna/01-network-fundamentals/labs/ccna-lab-01-08-architecture-ticket-set/README.md) — المستوى المتقدم.
- [Lab 11-03: استكشاف أعطال الشبكة اللاسلكية](../../../ccna/11-wireless-networking/labs/ccna-lab-11-03-wireless-troubleshooting/README.md) — المستوى المتقدم.
- [بنك أسئلة الموضوع 1.1.h](../../../questions/ccna-200-301-v1.1/1.1.h.yaml) — 20 سؤالاً، ويمكن حلها في [محاكي الامتحانات](../../../exam/index.html) من «اختبار موضوع».
- [وحدة CCNA 01: أساسيات الشبكات](../../../ccna/01-network-fundamentals/README.md) للشرح الكامل بالإنجليزية.

<a id="topic-1.2.a"></a>
### 1.2.a — المعمارية ثنائية الطبقات (Two-tier)

#### الشرح

تصمم Cisco شبكات الحرم (Campus) بأسلوب **هرمي (Hierarchical)**: تُقسّم الشبكة إلى طبقات، لكل طبقة وظيفة محددة، فيسهل التوسع واستكشاف الأعطال وتطبيق الـ Policies. في النموذج الكامل ثلاث طبقات: الوصول (Access) والتوزيع (Distribution) والنواة (Core). أما **المعمارية ثنائية الطبقات (Two-tier)** فتدمج طبقتي التوزيع والنواة في طبقة واحدة، ولذلك تسمى أيضاً **النواة المدمجة (Collapsed Core)**.

**الـ Access Layer** هي المكان الذي تتصل فيه الأجهزة الطرفية: الحواسيب والهواتف والـ Access Points والطابعات. وظائفها: توفير Ports كثيرة، وتوفير الطاقة عبر PoE، وتطبيق أمان الـ Ports (Port Security) وفحص DHCP (DHCP Snooping) ووسم حركة الـ QoS (QoS Marking)، وربط كل Port بالـ VLAN المناسبة. والـ Switches في هذه الطبقة غالباً من الطبقة الثانية.

**الـ Core Layer المدمجة (Collapsed Core)** تؤدي وظيفتي التوزيع والنواة معاً. فهي تجمع الـ Uplinks من كل الـ Access Switches، وتوجّه بين الـ VLANs باستخدام SVIs، وتكون الـ Default Gateway للأجهزة، وتطبّق الـ Policies مثل قوائم ACL، وتتصل بالحافة نحو WAN والإنترنت. تتكون عادةً من جهازي Switch من الطبقة الثالثة للتكرار (Redundancy)، يعملان معاً ببروتوكول Gateway احتياطي (First Hop Redundancy Protocol - FHRP) مثل HSRP، أو بتقنيات تجمع الجهازين في جهاز منطقي واحد.

لماذا نختار التصميم الثنائي؟ لأنه يوفّر طبقة كاملة من الأجهزة والـ Cables والإدارة، وهو كافٍ للشبكات الصغيرة والمتوسطة، مثل مبنى واحد أو حرم صغير من بضعة مبانٍ متقاربة. ويصبح غير مناسب عندما يزداد عدد كتل التوزيع: إذا كان لدينا عدة مبانٍ، لكل منها زوج من الـ Distribution Switches، فإن ربطها كلها ببعضها مباشرة يحتاج إلى عدد كبير من الـ Links، وهنا تأتي الحاجة إلى طبقة نواة مستقلة.

ومن قواعد التصميم المهمة أن كل Access Switch يتصل بجهازي النواة المدمجة كليهما، حتى لا يكون أي منهما نقطة فشل وحيدة (Single Point of Failure). ولا تتصل الـ Access Switches ببعضها مباشرة في التصميم النظيف.

#### مثال عملي

**تصميم مبنى من ثلاثة طوابق بمعمارية ثنائية الطبقات:**

```mermaid
flowchart TB
    WAN["Edge router / Internet"] --- CC1["Collapsed core 1 (L3)"]
    WAN --- CC2["Collapsed core 2 (L3)"]
    CC1 === CC2
    CC1 --- A1["Access SW floor 1"]
    CC1 --- A2["Access SW floor 2"]
    CC1 --- A3["Access SW floor 3"]
    CC2 --- A1
    CC2 --- A2
    CC2 --- A3
```

| الطبقة | الأجهزة | الوظائف في هذا المثال |
|---|---|---|
| الوصول | 3 Switches من الطبقة الثانية، واحد لكل طابق | الـ Ports الخاصة بالمستخدمين، وPoE للهواتف والـ Access Points، وPort Security، والـ VLANs 10 و20 و30 |
| النواة المدمجة | جهازا Switch من الطبقة الثالثة | SVIs بعناوين `10.10.10.1` وما شابه، وHSRP للـ Gateway، والتوجيه بين الـ VLANs، والـ Links نحو الـ Edge Router |

حساب الـ Links: لكل Access Switch اثنان من الـ Uplinks (واحد لكل Core Switch)، فمجموع الـ Access Links هو 3 × 2 = 6، يُضاف إليها Link بين جهازي النواة، واثنان من الـ Links نحو الحافة. لو فشل الـ Core Switch الأول، يبقى كل طابق متصلاً عبر الثاني، وينتقل دور الـ Default Gateway إليه بـ HSRP دون تغيير إعداد الأجهزة.

#### الأخطاء الشائعة

- **ربط الـ Access Switch بـ Core Switch واحد فقط**، فيصبح ذلك الـ Switch نقطة فشل وحيدة للطابق كله.
- **الظن أن «ثنائي الطبقات» يعني جهازين فقط.** المقصود طبقتان وظيفيتان، وكل طبقة قد تضم أجهزة كثيرة.
- **وضع التوجيه بين الـ VLANs في الـ Access Switches** دون تخطيط، فتتشتت الـ Policies.
- **الاستمرار في التصميم الثنائي بعد نمو الحرم إلى مبانٍ كثيرة**، فيتضخم عدد الـ Links بين كتل التوزيع.

#### استكشاف الأعطال

1. إذا فقد طابق كامل الاتصال، افحص الـ Uplinks الصاعدة من الـ Access Switch (وعددها اثنان) بـ `show interfaces status` و`show cdp neighbors`.
2. تحقق من حالة Spanning Tree على الـ Uplinks: في التصميم الذي يعمل بالطبقة الثانية يُحجب أحدهما عادةً، وهذا طبيعي.
3. إذا عمل الاتصال داخل الـ VLAN وفشل بينها، افحص الـ SVIs وHSRP على جهازي النواة بـ `show standby brief`.
4. إذا تعطل أحد الـ Core Switches، تأكد أن الآخر أصبح Active في HSRP وأن الـ Routing Table فيه كامل.

#### نقاط مهمة للامتحان

- ثنائي الطبقات = وصول + نواة مدمجة (Collapsed Core) تجمع التوزيع والنواة.
- يناسب المبنى الواحد أو الحرم الصغير، ويوفّر طبقة من الأجهزة والتكلفة.
- الـ Access Layer: الـ Ports الخاصة بالمستخدمين وPoE وأمان الـ Ports والـ VLANs.
- النواة المدمجة: التوجيه بين الـ VLANs والـ Default Gateway وFHRP والـ Policies والاتصال بالحافة.
- كل Access Switch يتصل بجهازي النواة المدمجة للتكرار.

#### أسئلة مراجعة

1. ما الطبقتان اللتان تُدمجان في المعمارية ثنائية الطبقات؟
   <details><summary>الإجابة</summary>الـ Distribution Layer والـ Core Layer، وتسميان معاً النواة المدمجة (Collapsed Core).</details>
2. شركة في مبنى واحد بـ 200 مستخدم. هل تحتاج إلى طبقة نواة مستقلة؟
   <details><summary>الإجابة</summary>غالباً لا، فالتصميم ثنائي الطبقات يكفي ويوفّر التكلفة.</details>
3. اذكر ثلاث وظائف تؤديها الـ Access Layer.
   <details><summary>الإجابة</summary>توفير الـ Ports الخاصة بالأجهزة الطرفية، وتغذية PoE، وتطبيق أمان الـ Ports وDHCP Snooping، وربط الـ Ports بالـ VLANs، ووسم حركة الـ QoS (QoS Marking).</details>
4. لماذا يتصل كل Access Switch بجهازي النواة المدمجة لا بواحد فقط؟
   <details><summary>الإجابة</summary>لتجنب نقطة الفشل الوحيدة، فإذا تعطل أحدهما يبقى الطابق متصلاً عبر الآخر.</details>
5. ما الدور الذي يؤديه HSRP على سويتشي النواة المدمجة؟
   <details><summary>الإجابة</summary>يقدم عنوان Default Gateway واحداً يتشاركه جهازا الـ Switch، فإذا تعطل النشط منهما تولى الآخر دور الـ Gateway دون تغيير إعداد الأجهزة.</details>

#### اللابات وبنك الأسئلة

- [Lab 01-04: SOHO Router وحرم ثنائي الطبقات — بناء كل مكوّن والتعرف عليه](../../../ccna/01-network-fundamentals/labs/ccna-lab-01-04-soho-two-tier-campus-roles/README.md) — المستوى الأساسي.
- [Lab 01-06: مقر ثلاثي الطبقات وفرع ثنائي الطبقات عبر WAN](../../../ccna/01-network-fundamentals/labs/ccna-lab-01-06-three-tier-wan-ngfw-ips-media/README.md) — المستوى المتوسط.
- [Lab 01-08: اثنتا عشرة تذكرة أعطال عبر المعماريات](../../../ccna/01-network-fundamentals/labs/ccna-lab-01-08-architecture-ticket-set/README.md) — المستوى المتقدم.
- [بنك أسئلة الموضوع 1.2.a](../../../questions/ccna-200-301-v1.1/1.2.a.yaml) — 20 سؤالاً، ويمكن حلها في [محاكي الامتحانات](../../../exam/index.html) من «اختبار موضوع».
- [وحدة CCNA 01: أساسيات الشبكات](../../../ccna/01-network-fundamentals/README.md) للشرح الكامل بالإنجليزية.

<a id="topic-1.2.b"></a>
### 1.2.b — المعمارية ثلاثية الطبقات (Three-tier)

#### الشرح

**المعمارية ثلاثية الطبقات (Three-tier)** هي النموذج الهرمي الكامل لشبكات الحرم الكبيرة. تُفصل فيها ثلاث طبقات، لكل منها مسؤولية واضحة:

- **الـ Access Layer:** تتصل بها الأجهزة الطرفية، وتوفر PoE وأمان الـ Ports وتعيين الـ VLANs ووسم حركة الـ QoS (QoS Marking). هي حدود الثقة الأولى في الشبكة.
- **الـ Distribution Layer:** تجمع الـ Access Switches في مبنى أو منطقة، وتكون غالباً الحد بين الطبقة الثانية والطبقة الثالثة. فيها التوجيه بين الـ VLANs، والـ Default Gateways مع FHRP، وتطبيق الـ Policies مثل ACL، والـ Route Summarization قبل إرسالها إلى النواة.
- **الـ Core Layer:** الـ Backbone الذي يربط كتل التوزيع ببعضها وبمركز البيانات والحافة. مبدؤها: **السرعة والبساطة والتوفر العالي**. لا تُطبّق فيها Policies معقدة ولا تتصل بها أجهزة طرفية، لأن أي معالجة إضافية تبطئها وأي خطأ فيها يؤثر على الشبكة كلها.

المفهوم الأساسي هنا **كتلة التوزيع (Distribution Block)**: زوج من الـ Distribution Switches مع الـ Access Switches التابعة لهما. كل مبنى يمثل كتلة مستقلة، والنواة تربط الكتل. بهذا تبقى مشكلة في مبنى ما محصورة داخل كتلته، ويمكن إضافة مبنى جديد بإضافة كتلة جديدة ووصلها بالنواة فقط.

لماذا نحتاج إلى النواة؟ لنفترض أن لدينا 6 مبانٍ، في كل منها زوج من الـ Distribution Switches (أي 12 Switch). لو أردنا ربط كل الـ Distribution Switches ببعضها في شبكة كاملة الترابط (Full Mesh) لاحتجنا إلى 12 × 11 ÷ 2 = 66 Link. أما مع نواة من جهازي Switch، فكل Distribution Switch يتصل بالنواة باثنين من الـ Links فقط، أي 24 Link، وإضافة مبنى جديد تضيف 4 Links فقط.

وفي التصميمات الحديثة تكون الـ Links بين التوزيع والنواة **Links موجّهة من الطبقة الثالثة (Routed Links)** يعمل عليها بروتوكول مثل OSPF، فلا يمتد Spanning Tree عبر النواة، ويتوزع الحمل على المسارات المتساوية (ECMP)، ويكون التعافي من الأعطال سريعاً.

#### مثال عملي

**حرم من مبنيين بنواة مستقلة:**

```mermaid
flowchart TB
    C1["Core 1"] === C2["Core 2"]
    C1 --- D1["Dist 1 (Bldg A)"]
    C1 --- D2["Dist 2 (Bldg A)"]
    C2 --- D1
    C2 --- D2
    C1 --- D3["Dist 3 (Bldg B)"]
    C1 --- D4["Dist 4 (Bldg B)"]
    C2 --- D3
    C2 --- D4
    D1 --- AA1["Access A1"]
    D2 --- AA1
    D3 --- AB1["Access B1"]
    D4 --- AB1
```

| الطبقة | نوع الـ Link | البروتوكولات والـ Policies |
|---|---|---|
| الوصول ← التوزيع | Trunk في الطبقة الثانية | VLANs وSTP وHSRP على الـ Distribution Switches |
| التوزيع ← النواة | Links موجّهة `/30` أو `/31` | OSPF وتلخيص شبكات المبنى، مثلاً `10.1.0.0/16` للمبنى A |
| النواة ← النواة | Link موجّه | OSPF، دون أي ACL أو Policies |

حساب الـ Summarization: إذا استخدم المبنى A الشبكات من `10.1.0.0/24` إلى `10.1.255.0/24`، يعلن الـ Distribution Switch إلى النواة مساراً واحداً `10.1.0.0/16` بدلاً من 256 مساراً، فيبقى الـ Routing Table في النواة صغيراً ومستقراً.

#### الأخطاء الشائعة

- **وضع Policies وفلترة في النواة.** هذا مكانه التوزيع، والنواة للـ Forwarding السريع.
- **توصيل أجهزة طرفية أو Servers مباشرة بالنواة.**
- **مدّ الـ VLANs من مبنى إلى آخر عبر النواة**، فتتسع الـ Broadcast Domains ويمتد STP على الحرم كله.
- **الخلط بين وظائف التوزيع والوصول**: التوجيه بين الـ VLANs وFHRP في التوزيع، وأمان الـ Ports في الوصول.

#### استكشاف الأعطال

1. حدد الطبقة التي يقع فيها العطل: مستخدم واحد ← غالباً الوصول، مبنى كامل ← التوزيع، عدة مبانٍ ← النواة.
2. على الـ Links بين التوزيع والنواة، تحقق من OSPF Adjacency بـ `show ip ospf neighbor` ومن الـ Summary Routes بـ `show ip route`.
3. إذا فقد مبنى الاتصال بمبنى آخر فقط، تحقق من أن الـ Summarization صحيح ولا يتداخل مع مبنى آخر.
4. افحص وجود مسارات متساوية متعددة نحو كل مبنى للتأكد من التكرار.

#### نقاط مهمة للامتحان

- الطبقات الثلاث: الوصول (الأجهزة والـ Ports)، والتوزيع (الـ Policies والتوجيه بين الـ VLANs والتجميع)، والنواة (النقل السريع البسيط).
- النواة تفصل كتل التوزيع وتقلل الـ Links اللازمة عند النمو.
- عدد الـ Links في الترابط الكامل بين n من الأجهزة = n × (n − 1) ÷ 2.
- حدود الطبقة الثانية والثالثة عادةً في الـ Distribution Layer، والـ Summarization يُطبّق في التوزيع نحو النواة.
- المعمارية الثلاثية تناسب الحرم الكبير متعدد المباني.

#### أسئلة مراجعة

1. ما المبدأ الذي يحكم تصميم الـ Core Layer؟
   <details><summary>الإجابة</summary>السرعة والبساطة والتوفر العالي، دون Policies معقدة ودون أجهزة طرفية.</details>
2. أين يتم التوجيه بين الـ VLANs في التصميم الثلاثي النموذجي؟
   <details><summary>الإجابة</summary>في الـ Distribution Layer.</details>
3. حرم فيه 8 Distribution Switches. كم Link يلزم لربطها في شبكة كاملة الترابط، وكم Link يلزم مع نواة من جهازي Switch؟
   <details><summary>الإجابة</summary>الترابط الكامل: 8 × 7 ÷ 2 = 28 Link. مع النواة: 8 × 2 = 16 Link (إضافة إلى Link بين جهازي النواة).</details>
4. ما فائدة الـ Summarization في الـ Distribution Layer؟
   <details><summary>الإجابة</summary>يقلل حجم الـ Routing Tables في النواة، ويحصر أثر تغيرات الشبكات داخل كتلة المبنى.</details>
5. ما «كتلة التوزيع»؟
   <details><summary>الإجابة</summary>زوج من الـ Distribution Switches مع الـ Access Switches المتصلة بهما، وتمثل عادةً مبنى أو منطقة، وتتصل بالنواة كوحدة مستقلة.</details>

#### اللابات وبنك الأسئلة

- [Lab 01-05: بيئة تجريبية للافتراضية والمعماريات على Linux Host](../../../ccna/01-network-fundamentals/labs/ccna-lab-01-05-linux-host-virtualization-architectures/README.md) — المستوى الأساسي.
- [Lab 01-06: مقر ثلاثي الطبقات وفرع ثنائي الطبقات عبر WAN](../../../ccna/01-network-fundamentals/labs/ccna-lab-01-06-three-tier-wan-ngfw-ips-media/README.md) — المستوى المتوسط.
- [Lab 01-08: اثنتا عشرة تذكرة أعطال عبر المعماريات](../../../ccna/01-network-fundamentals/labs/ccna-lab-01-08-architecture-ticket-set/README.md) — المستوى المتقدم.
- [بنك أسئلة الموضوع 1.2.b](../../../questions/ccna-200-301-v1.1/1.2.b.yaml) — 20 سؤالاً، ويمكن حلها في [محاكي الامتحانات](../../../exam/index.html) من «اختبار موضوع».
- [وحدة CCNA 01: أساسيات الشبكات](../../../ccna/01-network-fundamentals/README.md) للشرح الكامل بالإنجليزية.

<a id="topic-1.2.c"></a>
### 1.2.c — معمارية العمود الفقري والأوراق (Spine-leaf)

#### الشرح

صُممت المعماريات الهرمية التقليدية لحركة مرور تتجه غالباً من المستخدمين إلى الـ Servers والإنترنت، أي حركة **شمال-جنوب (North-South)**. لكن مراكز البيانات الحديثة تغيّرت: التطبيقات مقسمة إلى خدمات كثيرة، وقواعد البيانات موزعة، والـ VMs تنتقل بين الـ Servers، فصار معظم الحركة بين الـ Servers نفسها داخل مركز البيانات، وهي حركة **شرق-غرب (East-West)**. في التصميم الثلاثي قد تمر هذه الحركة بعدد متفاوت من الـ Hops، ويحجب Spanning Tree جزءاً من الـ Links، فيصبح الأداء غير متوقع.

الحل هو **معمارية العمود الفقري والأوراق (Spine-leaf)**، المبنية على مبدأ شبكة Clos. فيها نوعان فقط من الـ Switches:

- **الـ Leaf Switches (الأوراق):** تتصل بها الـ Servers والأجهزة الأخرى مثل الـ Firewalls وموازنات الأحمال والـ Edge Routers. كل Leaf Switch يتصل **بكل** الـ Spine Switches.
- **الـ Spine Switches (العمود الفقري):** تربط الأوراق ببعضها فقط. لا يتصل بها أي جهاز طرفي.

والقواعد صارمة: **الورقة لا تتصل بورقة أخرى، والعمود الفقري لا يتصل بعمود فقري آخر.** النتيجة أن المسار بين أي جهازي Server على ورقتين مختلفتين هو دائماً: ورقة ← عمود فقري ← ورقة، أي عدد ثابت من الـ Hops، فيصبح الـ Latency متوقعاً ومتساوياً.

ولأن كل ورقة لها مسار عبر كل عمود فقري، توجد مسارات متعددة متساوية الكلفة، وتُستخدم كلها معاً عبر **ECMP (Equal-Cost Multi-Path)**، وغالباً على Links موجّهة من الطبقة الثالثة، فلا يحجب STP أي Link. وعند الحاجة إلى إبقاء الـ VLANs ممتدة بين الأوراق، تُستخدم تقنيات Encapsulation (Overlay) مثل VXLAN، وتفاصيلها خارج نطاق CCNA.

التوسع سهل في الاتجاهين:

- **لزيادة عدد الـ Ports:** أضف ورقة جديدة واربطها بكل الأعمدة الفقرية.
- **لزيادة السعة بين الأوراق:** أضف عموداً فقرياً جديداً واربطه بكل الأوراق.

ومن المقاييس المهمة **نسبة زيادة الاشتراك (Oversubscription Ratio)**: مجموع سعة الـ Ports النازلة نحو الـ Servers على الورقة مقسوماً على مجموع سعة الـ Uplinks نحو الأعمدة الفقرية.

#### مثال عملي

```mermaid
flowchart TB
    S1["Spine 1"] --- L1["Leaf 1"]
    S1 --- L2["Leaf 2"]
    S1 --- L3["Leaf 3"]
    S1 --- L4["Leaf 4"]
    S2["Spine 2"] --- L1
    S2 --- L2
    S2 --- L3
    S2 --- L4
    L1 --- SRV1["Servers rack 1"]
    L4 --- SRV4["Servers rack 4"]
```

**حسابات التصميم:** مركز بيانات بـ 4 أعمدة فقرية و16 ورقة. كل ورقة فيها 48 Port بسرعة 25 جيجابت نحو الـ Servers، و4 Ports صاعدة بسرعة 100 جيجابت (واحد لكل عمود فقري).

| البند | الحساب | النتيجة |
|---|---|---|
| عدد الـ Links بين الأوراق والأعمدة | 4 × 16 | 64 Link |
| السعة النازلة لكل ورقة | 48 × 25 | 1200 جيجابت |
| السعة الصاعدة لكل ورقة | 4 × 100 | 400 جيجابت |
| نسبة زيادة الاشتراك | 1200 ÷ 400 | 3:1 |
| عدد الـ Hops بين جهازي Server على ورقتين مختلفتين | ورقة ← عمود ← ورقة | ثابت دائماً |
| المسارات المتساوية بين أي ورقتين | عدد الأعمدة الفقرية | 4 مسارات |

إذا تعطل عمود فقري واحد، تفقد كل ورقة ربع سعتها الصاعدة فقط (من 400 إلى 300 جيجابت)، ويستمر العمل عبر الأعمدة الثلاثة الأخرى.

#### الأخطاء الشائعة

- **ربط ورقتين ببعضهما مباشرة** أو ربط عمودين فقريين، وهذا يكسر تماثل المسارات.
- **توصيل Server أو Firewall بـ Spine Switch.** كل الأجهزة تتصل بالأوراق، بما فيها أجهزة الحافة (وتسمى حينها Border Leaf).
- **ورقة غير متصلة بكل الأعمدة الفقرية**، فتقل مساراتها المتساوية وقد تُحمّل بعض الـ Links أكثر من غيرها.
- **الظن أن Spine-leaf مخصصة للحرم.** هي معمارية مراكز البيانات أساساً.

#### استكشاف الأعطال

1. إذا ضعف أداء ورقة ما، تحقق أن لها Link نشطاً إلى كل عمود فقري بـ `show cdp neighbors` أو `show lldp neighbors`.
2. افحص الـ Routing Table على الورقة: يجب أن يظهر لكل ورقة بعيدة عدد من المسارات المتساوية يساوي عدد الأعمدة الفقرية.
3. ابحث عن Links مخالفة للتصميم (ورقة بورقة) في مخرجات الـ Neighbors.
4. راقب استخدام الـ Uplinks: عدم توازن واضح قد يشير إلى مسار ناقص أو إعداد ECMP خاطئ.

#### نقاط مهمة للامتحان

- كل ورقة تتصل بكل عمود فقري، ولا ورقة بورقة ولا عمود بعمود.
- الأجهزة الطرفية والخدمات تتصل بالأوراق فقط.
- المسار بين أي ورقتين ثابت الـ Hops، فالزمن متوقع، والحمل موزع عبر ECMP.
- مصممة لحركة شرق-غرب في مراكز البيانات.
- التوسع: أضف أوراقاً لزيادة الـ Ports، وأضف أعمدة فقرية لزيادة السعة.

#### أسئلة مراجعة

1. لماذا تناسب معمارية Spine-leaf الحركة شرق-غرب أكثر من المعمارية الثلاثية؟
   <details><summary>الإجابة</summary>لأن المسار بين أي جهازي Server ثابت الـ Hops، وكل الـ Links تعمل معاً بـ ECMP دون حجب من STP، فيكون الأداء متوقعاً ومتساوياً.</details>
2. تصميم فيه 3 أعمدة فقرية و10 أوراق. كم Link بينها؟
   <details><summary>الإجابة</summary>3 × 10 = 30 Link.</details>
3. ورقة فيها 32 Port بسرعة 10 جيجابت واثنان من الـ Uplinks بسرعة 40 جيجابت. ما نسبة زيادة الاشتراك؟
   <details><summary>الإجابة</summary>320 ÷ 80 = 4:1.</details>
4. أين يتصل الـ Edge Router في معمارية Spine-leaf؟
   <details><summary>الإجابة</summary>بـ Leaf Switch (يسمى Border Leaf)، لا بالعمود الفقري (Spine).</details>
5. ماذا تضيف لزيادة السعة بين الأوراق دون زيادة عدد الـ Ports؟
   <details><summary>الإجابة</summary>عموداً فقرياً جديداً يتصل بكل الأوراق.</details>

#### اللابات وبنك الأسئلة

- [Lab 01-05: بيئة تجريبية للافتراضية والمعماريات على Linux Host](../../../ccna/01-network-fundamentals/labs/ccna-lab-01-05-linux-host-virtualization-architectures/README.md) — المستوى الأساسي.
- [Lab 01-07: Spine-leaf مع Containers وموظف عن بُعد وسحابة VPC](../../../ccna/01-network-fundamentals/labs/ccna-lab-01-07-spine-leaf-containers-hybrid-cloud/README.md) — المستوى المتوسط.
- [Lab 01-08: اثنتا عشرة تذكرة أعطال عبر المعماريات](../../../ccna/01-network-fundamentals/labs/ccna-lab-01-08-architecture-ticket-set/README.md) — المستوى المتقدم.
- [بنك أسئلة الموضوع 1.2.c](../../../questions/ccna-200-301-v1.1/1.2.c.yaml) — 20 سؤالاً، ويمكن حلها في [محاكي الامتحانات](../../../exam/index.html) من «اختبار موضوع».
- [وحدة CCNA 01: أساسيات الشبكات](../../../ccna/01-network-fundamentals/README.md) للشرح الكامل بالإنجليزية.

<a id="topic-1.2.d"></a>
### 1.2.d — الشبكات الواسعة (WAN)

#### الشرح

**الـ WAN (Wide Area Network)** تربط مواقع متباعدة جغرافياً: المقر الرئيسي بالفروع، والفروع ببعضها، والمؤسسة بمراكز البيانات والسحابة. الفرق الجوهري بينها وبين الـ LAN أن المؤسسة لا تملك عادةً الـ Cables والبنية بين المواقع، بل تستأجر الخدمة من **مزود خدمة (Service Provider)**. ونقطة الالتقاء بين شبكة الـ Client وشبكة المزود تسمى **نقطة الفصل (Demarcation Point)**، وما بعدها مسؤولية المزود.

**خدمات WAN الشائعة:**

- **الخطوط المؤجرة (Leased Lines):** Link نقطة إلى نقطة (Point-to-Point) مخصص بين موقعين، يستخدم تاريخياً بروتوكولات من الطبقة الثانية مثل HDLC وPPP على Interfaces تسلسلية (Serial). هذه الخطوط ثابتة وآمنة لكنها مكلفة ولا تتوسع جيداً.
- **MPLS VPN من الطبقة الثالثة:** يتصل كل موقع بـ Edge Router لدى المزود، ويتبادل معه المسارات، والمزود يوصل الـ Packets بين المواقع داخل شبكته مع عزل كل Client عن غيره. يعطي ترابطاً كاملاً بين كل المواقع ويدعم الـ QoS.
- **Metro Ethernet (Carrier Ethernet):** يقدم المزود خدمة Ethernet بين المواقع داخل مدينة أو منطقة، فيرى الـ Client الـ Link كأنه Ethernet Cable طويل. وأنواعها: نقطة إلى نقطة، أو متعددة النقاط تشبه Switch كبيراً يربط كل المواقع.
- **الإنترنت مع VPN:** يُستخدم Internet Link عادي (ألياف أو DSL أو Cable أو شبكات خلوية 4G/5G) يُبنى فوقه Tunnel مشفر **IPsec** بين المواقع. رخيص ومتوفر في كل مكان، لكنه بلا ضمانات للأداء.
- **SD-WAN:** يدير عدة Links (MPLS وإنترنت وخلوي) من Controller مركزي، ويختار أفضل Link لكل تطبيق حسب جودته الحالية.

**طوبولوجيات WAN:**

| الـ Topology | الوصف | الميزة | العيب |
|---|---|---|---|
| نقطة إلى نقطة (Point-to-Point) | Link بين موقعين فقط | بسيطة | لا تتوسع |
| المحور والأطراف (Hub-and-Spoke) | كل الفروع تتصل بالمقر فقط | أقل عدد من الـ Links وإدارة مركزية | المقر نقطة فشل، والحركة بين الفروع تمر به |
| الترابط الكامل (Full Mesh) | كل موقع متصل بكل موقع | أقصر مسار وتكرار عالٍ | عدد الـ Links n × (n − 1) ÷ 2 |
| الترابط الجزئي (Partial Mesh) | بعض المواقع مترابطة كلياً | توازن بين الكلفة والتكرار | تصميم أعقد |

**خيارات الاتصال بالإنترنت أو بالمزود من حيث التكرار:**

| النوع | عدد الـ Links | عدد المزودين |
|---|---|---|
| Single-homed | Link واحد | مزود واحد |
| Dual-homed | اثنان من الـ Links | مزود واحد |
| Multihomed | Link لكل مزود | مزودان أو أكثر |
| Dual-multihomed | اثنان من الـ Links لكل مزود | مزودان أو أكثر |

#### مثال عملي

شركة بمقر رئيسي و9 فروع (10 مواقع). نقارن الطوبولوجيات بالحساب:

- **الترابط الكامل:** 10 × 9 ÷ 2 = 45 Tunnel أو دائرة.
- **المحور والأطراف:** 10 − 1 = 9 دوائر فقط، لكن الحركة من الفرع 3 إلى الفرع 7 تمر بالمقر.

```mermaid
flowchart LR
    HQ["HQ hub"] --- B1["Branch 1"]
    HQ --- B2["Branch 2"]
    HQ --- B3["Branch 3"]
    HQ -. "Internet VPN backup" .- B1
```

على الـ Branch Router يوجد MPLS Link أساسي وTunnel احتياطي عبر الإنترنت، ونرى أيضاً الـ Serial Link القديم إن وُجد:

```text
BR1# show interfaces Serial0/1/0 | include line protocol|Encapsulation
Serial0/1/0 is up, line protocol is up
  Encapsulation HDLC, loopback not set
BR1# show ip route 0.0.0.0
Routing entry for 0.0.0.0/0, supernet
  Known via "static", distance 1, metric 0, candidate default path
```

(المخرجات تمثيلية ومختصرة.) لاحظ أن HDLC هو الـ Encapsulation الافتراضي على الـ Serial Interfaces في أجهزة Cisco.

#### الأخطاء الشائعة

- **الظن أن الحركة بين فرعين تذهب مباشرة في الـ Hub-and-Spoke Topology.** هي تمر بالمحور ما لم تُبنَ Tunnels مباشرة.
- **الخلط بين Dual-homed وMultihomed.** الأول مزود واحد باثنين من الـ Links، والثاني أكثر من مزود.
- **افتراض أن الإنترنت يقدم ضمانات أداء** مثل MPLS. الإنترنت بلا اتفاقية مستوى خدمة شاملة بين المواقع.
- **اختلاف الـ Encapsulation بين طرفي Serial Link** (HDLC في طرف وPPP في الآخر)، فتبقى الـ Interface `up/down`.

#### استكشاف الأعطال

1. حدد نقطة الفصل: هل العطل قبلها (أجهزتك) أم بعدها (المزود)؟ اختبر الاتصال حتى الـ Router المجاور لدى المزود.
2. على الـ Links التسلسلية، حالة `up/down` تعني غالباً اختلاف الـ Encapsulation أو مشكلة في دائرة المزود.
3. في الـ VPN Tunnels، تحقق أن الـ Internet Link الأساسي سليم قبل فحص الـ Tunnel.
4. في المحور والأطراف، إذا فشل الاتصال بين فرعين فقط، افحص التوجيه في المحور.
5. في التصميم الاحتياطي، تحقق أن المسار البديل يظهر في الـ Routing Table عند سقوط الأساسي.

#### نقاط مهمة للامتحان

- الـ WAN تربط مواقع متباعدة عبر خدمات مزود، ونقطة الفصل تحدد المسؤولية.
- الخيارات: خطوط مؤجرة (HDLC/PPP)، وMPLS، وMetro Ethernet، وإنترنت مع IPsec VPN، وخلوي 4G/5G، وSD-WAN.
- المحور والأطراف يحتاج n − 1 Link، والترابط الكامل n × (n − 1) ÷ 2.
- Single-homed وDual-homed (مزود واحد) مقابل Multihomed وDual-multihomed (أكثر من مزود).
- الـ Encapsulation الافتراضي على الـ Interface التسلسلية في Cisco هو HDLC.

#### أسئلة مراجعة

1. ما «نقطة الفصل» في WAN Link؟
   <details><summary>الإجابة</summary>النقطة التي تنتهي عندها مسؤولية المزود وتبدأ مسؤولية الـ Client.</details>
2. شركة بـ 6 مواقع تريد ترابطاً كاملاً بـ VPN Tunnels. كم Tunnel تحتاج؟
   <details><summary>الإجابة</summary>6 × 5 ÷ 2 = 15 Tunnel.</details>
3. فرع متصل بمزودَين، بـ Link واحد لكل منهما. ما اسم هذا التصميم؟
   <details><summary>الإجابة</summary>Multihomed.</details>
4. ما الميزة الأساسية لـ MPLS على الإنترنت مع VPN، وما ميزة الثاني على الأول؟
   <details><summary>الإجابة</summary>MPLS يقدم ضمانات أداء وجودة خدمة من المزود، أما الإنترنت مع VPN فأرخص ومتوفر في كل مكان تقريباً.</details>
5. لديك Interface تسلسلية بحالة `up/down` وطرفها الآخر مضبوط على PPP. ما السبب المرجح؟
   <details><summary>الإجابة</summary>أن الطرف المحلي يستخدم الـ Encapsulation الافتراضي HDLC، فلا يتفق بروتوكول الطبقة الثانية على الطرفين.</details>

#### اللابات وبنك الأسئلة

- [Lab 01-05: بيئة تجريبية للافتراضية والمعماريات على Linux Host](../../../ccna/01-network-fundamentals/labs/ccna-lab-01-05-linux-host-virtualization-architectures/README.md) — المستوى الأساسي.
- [Lab 01-06: مقر ثلاثي الطبقات وفرع ثنائي الطبقات عبر WAN](../../../ccna/01-network-fundamentals/labs/ccna-lab-01-06-three-tier-wan-ngfw-ips-media/README.md) — المستوى المتوسط.
- [Lab 01-08: اثنتا عشرة تذكرة أعطال عبر المعماريات](../../../ccna/01-network-fundamentals/labs/ccna-lab-01-08-architecture-ticket-set/README.md) — المستوى المتقدم.
- [بنك أسئلة الموضوع 1.2.d](../../../questions/ccna-200-301-v1.1/1.2.d.yaml) — 20 سؤالاً، ويمكن حلها في [محاكي الامتحانات](../../../exam/index.html) من «اختبار موضوع».
- [وحدة CCNA 01: أساسيات الشبكات](../../../ccna/01-network-fundamentals/README.md) للشرح الكامل بالإنجليزية.

<a id="topic-1.2.e"></a>
### 1.2.e — شبكات المكاتب الصغيرة والمنزلية (Small office/home office (SOHO))

#### الشرح

**شبكة SOHO (Small Office/Home Office)** هي شبكة مكتب صغير أو منزل أو موظف يعمل عن بُعد، تخدم عدداً قليلاً من المستخدمين، عادةً أقل من عشرة. السمة المميزة لها أن وظائف كثيرة كانت تحتاج إلى أجهزة منفصلة في المؤسسات الكبيرة **تُجمع في جهاز واحد** يسمى غالباً «الـ Router المنزلي» أو «SOHO Router». هذا الجهاز الواحد يؤدي عادةً الوظائف التالية:

- **Router:** يربط الـ LAN بشبكة مزود الإنترنت، ويكون الـ Default Gateway لكل الأجهزة.
- **Switch:** فيه عدة Ethernet Ports محلية (غالباً أربعة) تعمل في VLAN واحدة.
- **Access Point لاسلكي:** يقدم شبكة Wi-Fi بتشفير WPA2 أو WPA3.
- **DHCP Server:** يوزّع على الأجهزة عناوين خاصة مثل `192.168.1.0/24`.
- **الـ NAT بالـ Ports (PAT / NAT Overload):** تجعل كل الأجهزة تخرج إلى الإنترنت بعنوان عام واحد.
- **Firewall بسيط:** يسمح بالردود على الـ Sessions التي بدأت من الداخل ويرفض الاتصالات الواردة غير المطلوبة.
- **مودم (Modem)** أحياناً، إذا كان الـ Link من نوع DSL أو Cable، أو Port للألياف أو بطاقة SIM للشبكة الخلوية.

ويحصل الـ Router على عنوانه العام من المزود غالباً عبر DHCP، وقد يتغير هذا العنوان من وقت لآخر.

مزايا هذا التصميم: تكلفة منخفضة، وإعداد بسيط عبر Web UI، ومساحة صغيرة. وعيوبه: الجهاز الواحد **نقطة فشل وحيدة** لكل الخدمات، وقدراته محدودة في الأداء والأمان والإدارة، ولا يتوسع لعدد كبير من المستخدمين. ويمكن توسيعه بإضافة Switch صغير لمزيد من الـ Ports، أو Access Points إضافية لتغطية أوسع.

وفي سياق المؤسسات، يتصل **الموظف عن بُعد (Teleworker)** من شبكة SOHO بشبكة الشركة عبر **VPN**: إما ببرنامج على الحاسوب يبني Tunnel إلى الشركة (Remote Access VPN)، أو بـ Router صغير من الشركة يبني Tunnel دائماً من المنزل إلى المقر (Site-to-Site VPN).

#### مثال عملي

**إعداد Cisco Router صغير ليعمل كـ SOHO Router** (الـ Ports في الـ Switch المدمج تنتمي إلى `Vlan1`):

```text
R-SOHO(config)# ip dhcp excluded-address 192.168.1.1 192.168.1.9
R-SOHO(config)# ip dhcp pool HOME-LAN
R-SOHO(dhcp-config)# network 192.168.1.0 255.255.255.0
R-SOHO(dhcp-config)# default-router 192.168.1.1
R-SOHO(dhcp-config)# dns-server 198.51.100.53
R-SOHO(dhcp-config)# exit
R-SOHO(config)# interface Vlan1
R-SOHO(config-if)# ip address 192.168.1.1 255.255.255.0
R-SOHO(config-if)# ip nat inside
R-SOHO(config-if)# interface GigabitEthernet0/0/0
R-SOHO(config-if)# ip address dhcp
R-SOHO(config-if)# ip nat outside
R-SOHO(config-if)# exit
R-SOHO(config)# access-list 1 permit 192.168.1.0 0.0.0.255
R-SOHO(config)# ip nat inside source list 1 interface GigabitEthernet0/0/0 overload
```

| الوظيفة | الجزء من الإعداد الذي يؤديها |
|---|---|
| DHCP Server | `ip dhcp pool HOME-LAN` |
| الـ Default Gateway | عنوان `Vlan1` الذي يوزعه DHCP في `default-router` |
| عنوان عام من المزود | `ip address dhcp` على الـ Interface المتجهة إلى الإنترنت |
| PAT | `overload` على عنوان الـ Interface الخارجية |

التحقق بعد تصفح جهازين:

```text
R-SOHO# show ip nat translations
Pro Inside global        Inside local         Outside local       Outside global
tcp 203.0.113.45:51544   192.168.1.10:51544   198.51.100.80:443   198.51.100.80:443
tcp 203.0.113.45:1024    192.168.1.11:51544   198.51.100.80:443   198.51.100.80:443
```

(المخرجات تمثيلية.) الجهازان استخدما الـ Source Port نفسه 51544. يحاول IOS عادةً الإبقاء على الـ Port الأصلي، فاحتفظ به الجهاز الأول، أما الثاني فأعطاه الـ Router رقم Port عاماً مختلفاً ليميّز بين الـ Session الأولى والثانية، وهذه فكرة PAT.

#### الأخطاء الشائعة

- **الظن أن SOHO Router مجرد Router.** هو جهاز متعدد الوظائف، وعطله يقطع كل الخدمات معاً.
- **ترك كلمة المرور الافتراضية للإدارة** أو تشفير لاسلكي ضعيف.
- **تشغيل جهازي DHCP Server في الشبكة نفسها** (مثلاً الـ Router الخاص بالمزود وRouter آخر)، فتحصل الأجهزة على Gateways مختلفة.
- **تكرار النطاق الخاص نفسه في المنزل والشركة** (مثل `192.168.1.0/24`)، فتتعارض المسارات عند الاتصال بـ VPN.

#### استكشاف الأعطال

1. تحقق أن الجهاز حصل على عنوان من نطاق الـ Router وبوابته عنوان الـ Router.
2. اختبر `ping` إلى الـ Router، ثم إلى عنوان عام بالرقم، ثم إلى اسم.
3. على الـ Router، تحقق أن الـ Interface الخارجية حصلت على عنوان من المزود (`show ip interface brief`).
4. تحقق من وجود ترجمات NAT (`show ip nat translations`): غيابها مع وجود حركة يعني خطأ في `ip nat inside/outside` أو في قائمة ACL.
5. إذا عمل السلكي وفشل اللاسلكي، فالمشكلة في إعداد الـ SSID أو التشفير لا في الإنترنت.

#### نقاط مهمة للامتحان

- SOHO = جهاز واحد يجمع الـ Router والـ Switch والـ Access Point وDHCP وNAT/PAT والـ Firewall، وأحياناً المودم.
- يستخدم عناوين خاصة داخلياً وعنواناً عاماً واحداً عبر PAT.
- الميزة: كلفة وبساطة. العيب: نقطة فشل وحيدة وقدرات محدودة.
- الموظف عن بُعد يصل إلى الشركة عبر Remote Access VPN أو Site-to-Site VPN.
- في Cisco IOS يُفعّل PAT بالكلمة `overload` في أمر `ip nat inside source`.

#### أسئلة مراجعة

1. اذكر خمس وظائف يجمعها الـ SOHO Router النموذجي.
   <details><summary>الإجابة</summary>التوجيه، والتحويل في الـ Switch المدمج، والـ Access Point اللاسلكي، وDHCP Server، وNAT/PAT، والـ Firewall البسيط.</details>
2. كيف تخرج عشرة أجهزة إلى الإنترنت بعنوان عام واحد؟
   <details><summary>الإجابة</summary>عبر PAT: يترجم الـ Router كل Session إلى العنوان العام نفسه مع Port مصدر مختلف، ويتذكر الربط ليعيد الردود إلى الجهاز الصحيح.</details>
3. ما العيب الأساسي لجمع كل الوظائف في جهاز واحد؟
   <details><summary>الإجابة</summary>أنه نقطة فشل وحيدة: تعطله يوقف الإنترنت والـ LAN واللاسلكي معاً.</details>
4. موظف في منزله يحتاج إلى الوصول إلى الـ Servers الخاصة بالشركة بأمان. ما الحل؟
   <details><summary>الإجابة</summary>VPN Tunnel مشفر، إما ببرنامج على الحاسوب (Remote Access) أو بـ Router يبني Tunnel دائماً إلى المقر (Site-to-Site).</details>
5. لماذا يُعد استخدام النطاق `192.168.1.0/24` في المنزل والشركة معاً مشكلة عند الاتصال بـ VPN؟
   <details><summary>الإجابة</summary>لأن الحاسوب يرى الشبكة نفسها محلية وبعيدة في الوقت ذاته، فيرسل الحركة محلياً بدلاً من الـ Tunnel.</details>

#### اللابات وبنك الأسئلة

- [Lab 01-04: SOHO Router وحرم ثنائي الطبقات — بناء كل مكوّن والتعرف عليه](../../../ccna/01-network-fundamentals/labs/ccna-lab-01-04-soho-two-tier-campus-roles/README.md) — المستوى الأساسي.
- [Lab 01-07: Spine-leaf مع Containers وموظف عن بُعد وسحابة VPC](../../../ccna/01-network-fundamentals/labs/ccna-lab-01-07-spine-leaf-containers-hybrid-cloud/README.md) — المستوى المتوسط.
- [Lab 01-08: اثنتا عشرة تذكرة أعطال عبر المعماريات](../../../ccna/01-network-fundamentals/labs/ccna-lab-01-08-architecture-ticket-set/README.md) — المستوى المتقدم.
- [بنك أسئلة الموضوع 1.2.e](../../../questions/ccna-200-301-v1.1/1.2.e.yaml) — 20 سؤالاً، ويمكن حلها في [محاكي الامتحانات](../../../exam/index.html) من «اختبار موضوع».
- [وحدة CCNA 01: أساسيات الشبكات](../../../ccna/01-network-fundamentals/README.md) للشرح الكامل بالإنجليزية.

<a id="topic-1.2.f"></a>
### 1.2.f — البنية المحلية والسحابة (On-premises and cloud)

#### الشرح

عندما تقرر مؤسسة أين تشغّل خوادمها وتطبيقاتها، أمامها نموذجان أساسيان وما بينهما:

**البنية المحلية (On-premises):** تشتري المؤسسة الأجهزة وتضعها في مركز بياناتها أو غرفة خوادمها، وتتولى بنفسها الكهرباء والتبريد والصيانة والترقيات والأمان. تحصل على تحكم كامل ومعرفة دقيقة بمكان بياناتها، وزمن استجابة منخفض للمستخدمين في المبنى. لكنها تدفع **إنفاقاً رأسمالياً (CapEx)** كبيراً مقدماً، وتحتاج إلى وقت لشراء أجهزة جديدة عند النمو، وقد تبقى الأجهزة غير مستغلة في أوقات الهدوء.

**السحابة (Cloud):** تستهلك المؤسسة موارد الحوسبة والتخزين والشبكة كخدمة من مزود، وتدفع حسب الاستخدام، أي **إنفاقاً تشغيلياً (OpEx)**. ويعرّف المعهد الأمريكي للمعايير (NIST) الحوسبة السحابية بخمس خصائص:

1. **الخدمة الذاتية عند الطلب (On-demand Self-service):** يطلب المستخدم الموارد بنفسه عبر بوابة (Portal) أو API دون انتظار موظف.
2. **الوصول الواسع عبر الشبكة (Broad Network Access):** الخدمات متاحة عبر الشبكة من أجهزة متنوعة.
3. **تجميع الموارد (Resource Pooling):** موارد المزود مشتركة بين Clients كثيرين، ويُخصص منها لكل Client ما يحتاجه.
4. **المرونة السريعة (Rapid Elasticity):** زيادة الموارد أو تقليلها بسرعة حسب الحمل.
5. **الخدمة المقيسة (Measured Service):** يُقاس الاستخدام ويُحاسب عليه.

**نماذج الخدمة:**

| النموذج | ما يقدمه المزود | ما تديره أنت | مثال |
|---|---|---|---|
| IaaS (البنية كخدمة) | الـ Hardware والشبكة والافتراضية | نظام التشغيل والتطبيقات والبيانات | VM في السحابة |
| PaaS (المنصة كخدمة) | كل ما سبق مع نظام التشغيل وبيئة التشغيل | التطبيق والبيانات | منصة لنشر تطبيق ويب |
| SaaS (البرنامج كخدمة) | التطبيق كاملاً | الاستخدام والإعدادات | بريد إلكتروني أو برنامج مكتبي عبر الويب |

**نماذج النشر:** **السحابة العامة (Public)** يملكها مزود ويستخدمها Clients كثيرون؛ و**السحابة الخاصة (Private)** مخصصة لمؤسسة واحدة وقد تكون في مركز بياناتها بخصائص السحابة؛ و**المجتمعية (Community)** يتشاركها عدد من المؤسسات ذات احتياجات مشتركة؛ و**الهجينة (Hybrid)** تجمع بين المحلي أو الخاص والعام.

**الاتصال بالسحابة** مسألة شبكية مهمة: عبر الإنترنت مباشرة، أو عبر **VPN Tunnel** فوق الإنترنت، أو عبر **اتصال خاص مباشر (Private/Direct Interconnect)** من مركز البيانات أو من شبكة MPLS إلى المزود، وهو أعلى كلفة لكنه أكثر ثباتاً في الأداء. وفي السحابة العامة تعيش الـ Servers داخل **شبكة سحابية افتراضية خاصة (VPC/VNet)** لها نطاق عناوين خاص يجب ألا يتداخل مع عناوين الـ LAN إذا رُبطت بها.

#### مثال عملي

**قرار تصميم لشركة متوسطة:**

```mermaid
flowchart LR
    ONP["On-prem DC 10.0.0.0/16"] -- "IPsec VPN over Internet" --- VPC["Cloud VPC 10.50.0.0/16"]
    USERS["Branch users"] --- ONP
    USERS -- "HTTPS" --- SAAS["SaaS email"]
```

| التطبيق | القرار | السبب |
|---|---|---|
| نظام التصنيع المرتبط بالآلات في المصنع | محلي | يحتاج زمن استجابة منخفضاً جداً ويعمل حتى لو انقطع الإنترنت |
| موقع المبيعات الموسمي | IaaS في سحابة عامة | الحمل يتضاعف في المواسم، والمرونة تجنّب شراء أجهزة لا تُستخدم بقية العام |
| البريد الإلكتروني | SaaS | لا ميزة في تشغيله محلياً |
| ربط المحلي بالسحابة | VPN ثم اتصال مباشر إذا زاد الحجم | الـ VPN سريع البدء ورخيص |

تحقق من عدم التداخل: `10.0.0.0/16` يغطي `10.0.0.0`–`10.0.255.255`، و`10.50.0.0/16` يغطي `10.50.0.0`–`10.50.255.255`، فلا تداخل ويمكن التوجيه بينهما عبر الـ Tunnel.

#### الأخطاء الشائعة

- **الخلط بين IaaS وPaaS وSaaS.** اسأل: من يدير نظام التشغيل؟ أنت في IaaS، والمزود في PaaS وSaaS.
- **الظن أن السحابة الخاصة تعني دائماً موقعاً في مركز بيانات المؤسسة.** قد تكون مستضافة لدى طرف آخر لكنها مخصصة لمؤسسة واحدة.
- **تداخل نطاق عناوين الـ VPC مع الـ LAN**، فيستحيل التوجيه بينهما دون ترجمة.
- **إهمال كلفة نقل البيانات الخارجة من السحابة** والـ Latency عند نقل تطبيق حساس.

#### استكشاف الأعطال

1. إذا لم يصل المستخدمون المحليون إلى Server سحابي، تحقق أولاً من حالة VPN Tunnel أو الاتصال المباشر.
2. تحقق من الـ Routing Tables في الطرفين: المحلي يجب أن يعرف نطاق الـ VPC، والـ Routing Table في الـ VPC يجب أن يعرف النطاق المحلي.
3. افحص قواعد الأمان في السحابة (الـ Security Groups أو الـ Network ACLs)، فهي تحجب كل شيء ما لم يُسمح به.
4. ابحث عن تداخل العناوين بين المواقع.
5. لمشكلات الأداء، قِس الـ Latency إلى المنطقة السحابية (Region) وقارن بين الإنترنت والاتصال المباشر.

#### نقاط مهمة للامتحان

- المحلي: CapEx وتحكم كامل ومسؤولية كاملة. السحابة: OpEx ومرونة ودفع حسب الاستخدام.
- خصائص NIST الخمس: خدمة ذاتية، ووصول واسع، وتجميع موارد، ومرونة سريعة، وخدمة مقيسة.
- IaaS (أنت تدير نظام التشغيل)، وPaaS (أنت تدير التطبيق)، وSaaS (أنت تستخدم فقط).
- نماذج النشر: عامة وخاصة ومجتمعية وهجينة.
- الاتصال بالسحابة: إنترنت، أو VPN، أو اتصال خاص مباشر، مع نطاقات عناوين غير متداخلة.

#### أسئلة مراجعة

1. شركة تريد VM في السحابة وتدير نظام تشغيلها بنفسها. أي نموذج خدمة هذا؟
   <details><summary>الإجابة</summary>IaaS.</details>
2. أي خاصية من خصائص NIST تصف زيادة الـ Servers تلقائياً عند ارتفاع الحمل؟
   <details><summary>الإجابة</summary>المرونة السريعة (Rapid Elasticity).</details>
3. ما الفرق بين CapEx وOpEx في سياق هذا الموضوع؟
   <details><summary>الإجابة</summary>CapEx إنفاق رأسمالي مقدم لشراء الأجهزة (المحلي)، وOpEx إنفاق تشغيلي مستمر حسب الاستخدام (السحابة).</details>
4. مؤسسة تشغّل بعض الأنظمة محلياً وأخرى في سحابة عامة وتربط بينهما. ما اسم هذا النموذج؟
   <details><summary>الإجابة</summary>السحابة الهجينة (Hybrid Cloud).</details>
5. لماذا يجب اختيار نطاق عناوين الـ VPC بعناية عند ربطه بالـ LAN؟
   <details><summary>الإجابة</summary>لأن تداخله مع نطاقات الـ LAN يمنع التوجيه الصحيح بينهما ويحتاج إلى حلول معقدة مثل NAT.</details>

#### اللابات وبنك الأسئلة

- [Lab 01-05: بيئة تجريبية للافتراضية والمعماريات على Linux Host](../../../ccna/01-network-fundamentals/labs/ccna-lab-01-05-linux-host-virtualization-architectures/README.md) — المستوى الأساسي.
- [Lab 01-07: Spine-leaf مع Containers وموظف عن بُعد وسحابة VPC](../../../ccna/01-network-fundamentals/labs/ccna-lab-01-07-spine-leaf-containers-hybrid-cloud/README.md) — المستوى المتوسط.
- [Lab 01-08: اثنتا عشرة تذكرة أعطال عبر المعماريات](../../../ccna/01-network-fundamentals/labs/ccna-lab-01-08-architecture-ticket-set/README.md) — المستوى المتقدم.
- [بنك أسئلة الموضوع 1.2.f](../../../questions/ccna-200-301-v1.1/1.2.f.yaml) — 20 سؤالاً، ويمكن حلها في [محاكي الامتحانات](../../../exam/index.html) من «اختبار موضوع».
- [وحدة CCNA 01: أساسيات الشبكات](../../../ccna/01-network-fundamentals/README.md) للشرح الكامل بالإنجليزية.

<a id="topic-1.3.a"></a>
### 1.3.a — الألياف أحادية النمط ومتعددة الأنماط والنحاس (Single-mode fiber, multimode fiber, copper)

#### الشرح

الطبقة الأولى (Physical Layer) تنقل البتات على وسط مادي: إشارات كهربائية في النحاس، أو نبضات ضوئية في الألياف، أو موجات راديو في الهواء. اختيار الوسط يحدد السرعة الممكنة، والمسافة القصوى، والكلفة، ومقاومة التداخل.

**الـ Cables النحاسية (Copper):** أشهرها **الزوج الملتوي غير المحمي (Unshielded Twisted Pair - UTP)**، وفيه أربعة أزواج من الأسلاك الملتوية حول بعضها، والالتواء يقلل التداخل الكهرومغناطيسي (EMI) والتداخل بين الأزواج (Crosstalk). يُركّب عليه موصل **RJ-45**، وأقصى طول لقطعة واحدة في معايير Ethernet النحاسية الشائعة **100 متر**. ويوجد أيضاً **الزوج الملتوي المحمي (STP)** الذي يضيف غلافاً معدنياً للبيئات ذات التداخل العالي. وتصنّف الـ Cables بفئات (Categories):

| الفئة | الاستخدام الشائع | المسافة |
|---|---|---|
| Cat 5e | حتى 1 جيجابت (1000BASE-T) | 100 م |
| Cat 6 | 1 جيجابت، و10 جيجابت لمسافة أقصر (نحو 55 م) | 100 م للجيجابت |
| Cat 6a | 10 جيجابت (10GBASE-T) | 100 م |
| Cat 8 | 25 و40 جيجابت داخل رفوف مراكز البيانات | 30 م |

معيارا 10BASE-T و100BASE-TX يستخدمان زوجين فقط: الحاسوب يرسل على الطرفين 1 و2 ويستقبل على 3 و6، والـ Switch بالعكس. ولهذا يُستخدم **الـ Cable المستقيم (Straight-through)** بين جهازين مختلفين مثل حاسوب وSwitch، و**الـ Cable المتقاطع (Crossover)** بين جهازين متشابهين مثل Switch وSwitch. أما 1000BASE-T فيستخدم الأزواج الأربعة في الاتجاهين. واليوم تدعم معظم الـ Ports **Auto-MDIX** الذي يكتشف نوع الـ Cable ويصحح الأطراف تلقائياً.

**الألياف الضوئية (Fiber):** تنقل الضوء داخل **قلب (Core)** زجاجي محاط بـ **غلاف (Cladding)** معامل انكساره أقل، فينعكس الضوء داخل القلب. مزاياها: مسافات أطول، وسرعات أعلى، ومناعة كاملة من التداخل الكهرومغناطيسي، ولا تنقل فروق الجهد الكهربائي بين المباني، وهي أصعب في التنصت. ونوعاها:

| الخاصية | متعددة الأنماط (Multimode - MMF) | أحادية النمط (Single-mode - SMF) |
|---|---|---|
| قطر القلب | 50 أو 62.5 ميكرون | نحو 9 ميكرون |
| مصدر الضوء | LED أو VCSEL، طول موجة 850 نانومتر | ليزر، 1310 أو 1550 نانومتر |
| سلوك الضوء | يسلك مسارات (أنماطاً) متعددة فيتشتت | يسلك مساراً واحداً تقريباً |
| المسافة النموذجية | مئات الأمتار (10GBASE-SR نحو 300 م على OM3 و400 م على OM4) | كيلومترات (10GBASE-LR نحو 10 كم وER نحو 40 كم) |
| الكلفة | وحدات إرسال أرخص | وحدات إرسال أغلى |
| الاستخدام | داخل المبنى ومراكز البيانات | بين المباني والحرم والمزودين |

وللجيجابت: **1000BASE-SX** على متعددة الأنماط حتى نحو 550 م (على ألياف 50 ميكرون، وأقل على 62.5 ميكرون)، و**1000BASE-LX** حتى نحو 5 كم على أحادية النمط (وتصل كثير من وحدات LX/LH إلى 10 كم). وهذه الأرقام تقريبية تختلف حسب فئة الألياف (OM1 إلى OM4) ووحدة الإرسال.

سبب قصر مسافة متعددة الأنماط هو **التشتت النمطي (Modal Dispersion)**: الأشعة تسلك مسارات بأطوال مختلفة فتصل في أوقات متفاوتة، فتتداخل النبضات على المسافات الطويلة.

تتصل الألياف بالـ Switch عبر **وحدة إرسال واستقبال (Transceiver)** قابلة للتبديل: SFP للجيجابت، وSFP+ لعشرة جيجابت، وSFP28 لخمسة وعشرين، وQSFP+ وQSFP28 لأربعين ومئة. والموصلات الشائعة **LC** الصغير و**SC**. ويجب أن تطابق وحدة الإرسال نوع الألياف: وحدة SR لمتعددة الأنماط ووحدة LR لأحادية النمط.

#### مثال عملي

**اختيار الوسط لكل Link في حرم:**

| الـ Link | المسافة | الاختيار | السبب |
|---|---|---|---|
| حاسوب ← الـ Switch في الطابق | 40 م | UTP Cat 6 | قصيرة ورخيصة وتدعم PoE |
| الـ Switch في الطابق ← التوزيع في المبنى نفسه | 120 م | ألياف متعددة الأنماط OM4 مع 10GBASE-SR | تتجاوز 100 م المسموحة للنحاس |
| التوزيع ← النواة في مبنى آخر | 2 كم | ألياف أحادية النمط مع 10GBASE-LR | مسافة طويلة، وعزل كهربائي بين المباني |
| Server ← Leaf Switch في الرف نفسه | 3 م | Cable نحاسي مباشر (DAC) أو ألياف قصيرة | أرخص حل للمسافات القصيرة جداً |

التحقق من نوع الوسائط على الـ Switch:

```text
DSW1# show interfaces status
Port         Name               Status       Vlan       Duplex  Speed Type
Gi1/0/1      PC-Floor1          connected    10         a-full a-1000 10/100/1000BaseTX
Te1/1/1      to-Core-BldgB      connected    trunk        full    10G SFP-10GBase-LR
Te1/1/2      to-Access-F3       connected    trunk        full    10G SFP-10GBase-SR
```

(المخرجات تمثيلية.) العمود `Type` يكشف أن `Te1/1/1` يستخدم وحدة LR لأحادية النمط و`Te1/1/2` وحدة SR لمتعددة الأنماط.

#### الأخطاء الشائعة

- **مد UTP Cable لأكثر من 100 متر**، فتظهر أخطاء CRC أو لا يرتفع الـ Link.
- **تركيب وحدة SR على ألياف أحادية النمط أو العكس**، أو وحدتين مختلفتين على طرفي الـ Link نفسه.
- **عكس خيطي الإرسال والاستقبال** في الألياف (Tx إلى Tx)، فيبقى الـ Link `down`.
- **الظن أن الألياف متعددة الأنماط للمسافات الأطول** لأن اسمها يوحي بالقوة. أحادية النمط هي الأطول مسافة.
- **استخدام النحاس بين مبنيين**، فيتعرض لفروق الجهد الأرضي والتداخل.

#### استكشاف الأعطال

1. افحص `show interfaces status`: حالة `notconnect` تعني غياب الإشارة (Cable أو وحدة أو طرف مغلق).
2. تحقق من نوع وحدة الإرسال في عمود `Type` ومن تطابقها مع الطرف الآخر ونوع الألياف.
3. على الـ Fiber Ports، اعرض مستويات الضوء بـ `show interfaces transceiver detail` لترى قوة الاستقبال.
4. على النحاس، ارتفاع CRC مع ثبات الـ Link يشير إلى Cable تالف أو طويل جداً أو مصدر تداخل.
5. بدّل الـ Cable أو الوحدة بأخرى معروفة السلامة لتفصل بين الأسباب.

#### نقاط مهمة للامتحان

- UTP مع RJ-45: أقصى طول 100 متر، والالتواء يقلل التداخل.
- الـ Cable المستقيم بين أجهزة مختلفة، والمتقاطع بين أجهزة متشابهة، وAuto-MDIX يلغي الحاجة إلى التمييز.
- متعددة الأنماط: قلب 50/62.5 ميكرون، و850 نانومتر، ومسافات قصيرة، وكلفة أقل.
- أحادية النمط: قلب نحو 9 ميكرون، وليزر 1310/1550 نانومتر، ومسافات بالكيلومترات.
- الألياف محصنة ضد EMI ومناسبة بين المباني، وتحتاج وحدة SFP مطابقة للنوع (SR لمتعددة الأنماط وLR لأحادية النمط).

#### أسئلة مراجعة

1. ما سبب قصر المسافة في الألياف متعددة الأنماط مقارنة بأحادية النمط؟
   <details><summary>الإجابة</summary>التشتت النمطي: الضوء يسلك مسارات متعددة بأطوال مختلفة فتتباعد أزمنة الوصول وتتداخل النبضات.</details>
2. تحتاج إلى Link 10 جيجابت بطول 8 كم بين مبنيين. ما الوسط ونوع الوحدة؟
   <details><summary>الإجابة</summary>ألياف أحادية النمط مع وحدة 10GBASE-LR (حتى نحو 10 كم).</details>
3. أي فئة UTP تدعم 10 جيجابت على 100 متر كاملة؟
   <details><summary>الإجابة</summary>Cat 6a.</details>
4. ما الـ Cable التقليدي المطلوب بين جهازي Switch دون Auto-MDIX، ولماذا؟
   <details><summary>الإجابة</summary>Cable متقاطع، لأن الجهازين يرسلان على الأطراف نفسها، فيجب أن يُوصل إرسال كل منهما باستقبال الآخر.</details>
5. اذكر ميزتين للألياف تجعلانها الخيار المفضل بين المباني.
   <details><summary>الإجابة</summary>المسافة الطويلة، والمناعة من التداخل الكهرومغناطيسي، وعدم نقل فروق الجهد الكهربائي بين المباني.</details>

#### اللابات وبنك الأسئلة

- [Lab 01-01: شبكة مكتب صغير والتحقق بـ CDP وLLDP](../../../ccna/01-network-fundamentals/labs/ccna-lab-01-01-small-office-network/README.md) — المستوى الأساسي.
- [Lab 01-06: مقر ثلاثي الطبقات وفرع ثنائي الطبقات عبر WAN — خطة الوسائط وPoE](../../../ccna/01-network-fundamentals/labs/ccna-lab-01-06-three-tier-wan-ngfw-ips-media/README.md) — المستوى المتوسط.
- [Lab 01-08: اثنتا عشرة تذكرة أعطال عبر المعماريات](../../../ccna/01-network-fundamentals/labs/ccna-lab-01-08-architecture-ticket-set/README.md) — المستوى المتقدم.
- [بنك أسئلة الموضوع 1.3.a](../../../questions/ccna-200-301-v1.1/1.3.a.yaml) — 20 سؤالاً، ويمكن حلها في [محاكي الامتحانات](../../../exam/index.html) من «اختبار موضوع».
- [وحدة CCNA 01: أساسيات الشبكات](../../../ccna/01-network-fundamentals/README.md) و[وحدة CCNA 03: Ethernet والـ Switches](../../../ccna/03-ethernet-and-switching/README.md) للشرح الكامل بالإنجليزية.

<a id="topic-1.3.b"></a>
### 1.3.b — الاتصالات: Ethernet ذو الوسط المشترك ونقطة إلى نقطة (Connections (Ethernet shared media and point-to-point))

#### الشرح

يمكن تصنيف أي Link شبكي حسب عدد الأجهزة التي تتشارك الوسط نفسه:

**الوسط المشترك (Shared Media):** عدة أجهزة متصلة بالوسط نفسه، وإذا أرسل جهازان في الوقت نفسه تتداخل إشارتاهما ويحدث **تصادم (Collision)**. هذا كان حال Ethernet الأول: Cable محوري (Coaxial) واحد تتصل به كل الأجهزة في **الـ Bus Topology (الناقل)** في معياري 10BASE5 و10BASE2، ثم **الموزّع (Hub)** الذي يبدو شكله نجمياً لكنه يعيد كل إشارة تصله إلى كل منافذه، فيبقى الوسط مشتركاً منطقياً. كل الأجهزة على وسط مشترك تقع في **Collision Domain** واحد، وتعمل بنظام **الاتجاه النصفي (Half Duplex)**: إرسال أو استقبال، لا الاثنين معاً.

لتنظيم الوسط المشترك يستخدم Ethernet آلية **CSMA/CD (Carrier Sense Multiple Access with Collision Detection)**:

1. **الاستماع (Carrier Sense):** قبل الإرسال يتحقق الجهاز أن الوسط هادئ.
2. **الإرسال المتعدد (Multiple Access):** أي جهاز يجد الوسط هادئاً يحق له الإرسال.
3. **اكتشاف التصادم (Collision Detection):** إذا اكتشف الجهاز تصادماً أثناء الإرسال يتوقف ويرسل إشارة تشويش (Jam Signal) ليعلم الجميع.
4. **الانتظار العشوائي (Backoff):** ينتظر كل جهاز مدة عشوائية قبل إعادة المحاولة، حتى لا يتصادما مرة أخرى.

كلما زاد عدد الأجهزة في الـ Collision Domain زادت التصادمات وقلّ الأداء الفعلي.

**نقطة إلى نقطة (Point-to-Point):** في Ethernet الحديث كل Cable يربط جهازين فقط: حاسوباً بـ Port في Switch، أو Switch بـ Switch، أو Router بـ Switch. ولأن لكل اتجاه أسلاكه الخاصة ولا يوجد طرف ثالث، يمكن الإرسال والاستقبال في الوقت نفسه بنظام **الاتجاهين الكاملين (Full Duplex)**، فتُعطّل آلية CSMA/CD ولا يجب أن يحدث أي تصادم، ويتضاعف الأداء الفعلي نظرياً. وكل Port في الـ Switch يمثل Collision Domain مستقلاً. ويظهر مفهوم نقطة إلى نقطة أيضاً في WAN، مثل الـ Links التسلسلية (HDLC وPPP) والخطوط المؤجرة، وفي عناوين IP نستخدم لها شبكات صغيرة مثل `/30` أو `/31`.

ومن المهم أن تميز بين **الشكل المادي** و**السلوك المنطقي**: شبكة بموزّع تبدو نجمية لكنها منطقياً وسط مشترك، وشبكة بـ Switch تبدو نجمية أيضاً لكنها مجموعة من الـ Links نقطة إلى نقطة. والشبكة اللاسلكية وسط مشترك كذلك، لكنها تستخدم CSMA/CA لتجنب التصادم لأن الجهاز اللاسلكي لا يستطيع اكتشافه أثناء الإرسال.

#### مثال عملي

**عدّ الـ Collision Domains والـ Broadcast Domains:**

```mermaid
flowchart LR
    R1["Router R1"] -- "Gi0/0" --- SW1["Switch SW1 (one VLAN)"]
    R1 -- "Gi0/1" --- SW2["Switch SW2 (one VLAN)"]
    SW1 --- PC1["PC1"]
    SW1 --- PC2["PC2"]
    SW1 --- PC3["PC3"]
    SW1 --- PC4["PC4"]
    SW1 --- HUB["Hub H1"]
    HUB --- PC5["PC5"]
    HUB --- PC6["PC6"]
    HUB --- PC7["PC7"]
    SW2 --- PC8["PC8"]
    SW2 --- PC9["PC9"]
```

| الجزء | الـ Collision Domains | السبب |
|---|---|---|
| الـ Ports في SW1 (الـ Router و4 حواسيب والموزّع) | 6 | كل Port في الـ Switch نطاق مستقل، والموزّع مع حواسيبه الثلاثة نطاق واحد |
| الـ Ports في SW2 (الـ Router وحاسوبان) | 3 | كل Port نطاق مستقل |
| **المجموع** | **9** | |
| الـ Broadcast Domains | 2 | كل Interface في الـ Router تفصل Broadcast Domain مستقلاً |

داخل الموزّع H1 تعمل الحواسيب الثلاثة بنظام الاتجاه النصفي، والتصادم بينها طبيعي. أما بقية الـ Links فنقطة إلى نقطة بالاتجاهين الكاملين.

```text
SW1# show interfaces status
Port      Name     Status       Vlan  Duplex  Speed Type
Gi0/1     PC1      connected    1     a-full a-1000 10/100/1000BaseTX
Gi0/5     HUB-H1   connected    1     a-half   a-10 10/100/1000BaseTX
```

(المخرجات تمثيلية.) الـ Port المتصل بالموزّع تفاوَض على الاتجاه النصفي وسرعة 10 ميجابت.

#### الأخطاء الشائعة

- **الظن أن الشكل النجمي يعني عدم وجود وسط مشترك.** الموزّع نجمي الشكل لكنه وسط مشترك.
- **عدّ كل حاسوب خلف الموزّع Collision Domain مستقلاً.** الموزّع وكل ما يتصل به Collision Domain واحد.
- **اعتبار التصادمات على Full Duplex Link أمراً طبيعياً.** وجودها يدل على مشكلة، غالباً عدم تطابق الاتجاه.
- **نسيان أن الـ Switch لا يقسم الـ Broadcast Domains** إلا باستخدام VLANs.

#### استكشاف الأعطال

1. افحص عمود `Duplex` في `show interfaces status`: القيمة `half` على Port يتصل بجهاز حديث علامة تحذير.
2. على Port يعمل بـ Full Duplex، يجب أن تكون عدادات `collisions` و`late collision` صفراً في `show interfaces`.
3. إذا وُجد موزّع قديم في الشبكة، فتوقع تصادمات عادية خلفه، والحل استبداله بـ Switch.
4. على الـ Serial WAN Links، تحقق من تطابق الـ Encapsulation على الطرفين (HDLC أو PPP).

#### نقاط مهمة للامتحان

- الوسط المشترك (ناقل محوري أو موزّع): Collision Domain واحد، واتجاه نصفي، وCSMA/CD.
- نقطة إلى نقطة (Port مستقل في الـ Switch لكل جهاز): اتجاهان كاملان، وCSMA/CD معطلة، ولا تصادمات.
- الموزّع يعيد الإشارة لكل الـ Ports (طبقة أولى)، والـ Switch يقسم الـ Collision Domains، والـ Router يقسم الـ Broadcast Domains.
- خطوات CSMA/CD: استماع، ثم إرسال، ثم اكتشاف التصادم وإشارة تشويش، ثم انتظار عشوائي.
- الـ Wireless وسط مشترك يستخدم CSMA/CA.

#### أسئلة مراجعة

1. ما الفرق بين CSMA/CD وCSMA/CA؟
   <details><summary>الإجابة</summary>الأول يكتشف التصادم بعد حدوثه ويعالجه، ويستخدم في Ethernet ذي الوسط المشترك. الثاني يحاول تجنب التصادم قبل حدوثه ويستخدم في الشبكات اللاسلكية.</details>
2. موزّع عليه 8 حواسيب متصل بـ Port في Switch. كم Collision Domain يمثل هذا الجزء؟
   <details><summary>الإجابة</summary>نطاقاً واحداً.</details>
3. لماذا تُعطّل CSMA/CD على Full Duplex Link؟
   <details><summary>الإجابة</summary>لأن الـ Link بين جهازين فقط ولكل اتجاه مساره المستقل، فلا يمكن أن يحدث تصادم.</details>
4. لديك Switch بـ 3 VLANs و12 Port متصلاً. كم Collision Domain وكم Broadcast Domain؟
   <details><summary>الإجابة</summary>12 Collision Domain و3 Broadcast Domains.</details>
5. ماذا يفعل الجهاز عند اكتشاف تصادم في CSMA/CD؟
   <details><summary>الإجابة</summary>يتوقف عن الإرسال، ويرسل إشارة تشويش، ثم ينتظر مدة عشوائية قبل إعادة المحاولة.</details>

#### اللابات وبنك الأسئلة

- [Lab 01-04: SOHO Router وحرم ثنائي الطبقات — بناء كل مكوّن والتعرف عليه](../../../ccna/01-network-fundamentals/labs/ccna-lab-01-04-soho-two-tier-campus-roles/README.md) — المستوى الأساسي.
- [Lab 01-06: مقر ثلاثي الطبقات وفرع ثنائي الطبقات عبر WAN](../../../ccna/01-network-fundamentals/labs/ccna-lab-01-06-three-tier-wan-ngfw-ips-media/README.md) — المستوى المتوسط.
- [Lab 01-08: اثنتا عشرة تذكرة أعطال عبر المعماريات](../../../ccna/01-network-fundamentals/labs/ccna-lab-01-08-architecture-ticket-set/README.md) — المستوى المتقدم.
- [بنك أسئلة الموضوع 1.3.b](../../../questions/ccna-200-301-v1.1/1.3.b.yaml) — 20 سؤالاً، ويمكن حلها في [محاكي الامتحانات](../../../exam/index.html) من «اختبار موضوع».
- [وحدة CCNA 01: أساسيات الشبكات](../../../ccna/01-network-fundamentals/README.md) و[وحدة CCNA 03: Ethernet والـ Switches](../../../ccna/03-ethernet-and-switching/README.md) للشرح الكامل بالإنجليزية.

<a id="topic-1.4"></a>
### 1.4 — تحديد مشكلات الواجهات والكابلات (Identify interface and cable issues (collisions, errors, mismatch duplex, and/or speed))

#### الشرح

كثير من أعطال الشبكة يبدأ من الطبقة الأولى والثانية: Cable تالف، أو وحدة إرسال معطوبة، أو إعداد سرعة واتجاه غير متطابق بين طرفين. المطلوب في هذا الهدف أن تقرأ حالة الـ Interface وعداداتها وتستنتج السبب.

**حالة الـ Interface:** في `show interfaces` و`show ip interface brief` يظهر عمودان: الأول حالة الطبقة الأولى (Status) والثاني حالة بروتوكول الطبقة الثانية (Protocol).

| الحالة | المعنى الغالب |
|---|---|
| `up / up` | الـ Interface تعمل |
| `administratively down / down` | مغلقة بـ `shutdown` |
| `down / down` | لا إشارة: Cable مفصول أو تالف، أو الطرف الآخر مغلق، أو اختلاف في السرعة |
| `up / down` | الإشارة موجودة لكن الطبقة الثانية فشلت، مثل اختلاف الـ Encapsulation على Serial Link |
| `down / down (err-disabled)` | أغلقتها ميزة حماية مثل Port Security أو BPDU Guard |

**عدادات الأخطاء المهمة:**

- **runts:** هي Frames أقصر من 64 بايت، الحد الأدنى في Ethernet. سببها غالباً تصادمات أو بطاقة شبكة معطوبة.
- **giants:** هي Frames أطول من الحد الأقصى المسموح (1518 بايت للـ Frame العادي). سببها اختلاف إعداد MTU أو بطاقة معطوبة.
- **CRC:** الـ Frame وصل لكن قيمة التحقق (FCS) لا تطابق محتواه، أي تغيّرت البتات في الطريق. أسبابها: Cable تالف أو طويل جداً، تداخل كهرومغناطيسي، موصل سيئ، أو عدم تطابق الاتجاه.
- **input errors:** مجموع أخطاء الاستقبال، ويشمل runts وgiants وCRC وغيرها.
- **output errors** و**output drops:** أخطاء الإرسال، والإسقاط بسبب امتلاء ذاكرة الانتظار عند الازدحام.
- **collisions:** تصادمات، طبيعية فقط في الاتجاه النصفي.
- **late collisions:** تصادم يُكتشف بعد إرسال أول 64 بايت من الـ Frame. هذا لا يحدث في شبكة سليمة، وسببه الأشهر عدم تطابق الاتجاه أو Cable أطول من المسموح.

**التفاوض التلقائي (Autonegotiation)** يسمح للطرفين بالاتفاق على أعلى سرعة واتجاه مشتركين. القاعدة المهمة: إذا ضُبط طرف يدوياً وترك الآخر على التلقائي، يفشل التفاوض، فيحاول الطرف التلقائي:

- **السرعة:** يستنتجها من شكل الإشارة الكهربائية، فتنجح غالباً.
- **الاتجاه:** لا يستطيع استنتاجه، فيختار **Half Duplex** إذا كانت السرعة 10 أو 100 ميجابت، و**Full Duplex** إذا كانت 1000 ميجابت.

**عدم تطابق الاتجاه (Duplex Mismatch):** طرف Full وطرف Half. الـ Link يرتفع ويعمل، لكن ببطء شديد مع أخطاء. الطرف ذو الاتجاه النصفي يرى أن الآخر يرسل أثناء إرساله فيسجّل **collisions** و**late collisions**، والطرف ذو الاتجاهين الكاملين يستقبل Frames مقطوعة فيسجّل **runts** و**CRC**. وتنبهك CDP برسالة `%CDP-4-DUPLEX_MISMATCH`.

**عدم تطابق السرعة (Speed Mismatch):** إذا ضُبط الطرفان يدوياً على سرعتين مختلفتين، لا يفهم أي منهما إشارة الآخر فيبقى الـ Link **`down/down`** على النحاس.

#### مثال عملي

مستخدم يشكو بطئاً شديداً. حاسوبه مضبوط يدوياً على 100 ميجابت Full Duplex، والـ Port في الـ Switch على التلقائي:

```text
SW1# show interfaces GigabitEthernet1/0/10
GigabitEthernet1/0/10 is up, line protocol is up (connected)
  Half-duplex, 100Mb/s, media type is 10/100/1000BaseTX
     214022 packets input, 20113456 bytes, 0 no buffer
     0 runts, 0 giants, 0 throttles
     0 input errors, 0 CRC, 0 frame, 0 overrun, 0 ignored
     188311 packets output, 17920344 bytes, 0 underruns
     0 output errors, 6873 collisions, 2 interface resets
     0 babbles, 1406 late collision, 0 deferred
```

(المخرجات تمثيلية ومختصرة.) التحليل خطوة بخطوة:

| الملاحظة | الاستنتاج |
|---|---|
| `Half-duplex, 100Mb/s` على الـ Switch | التفاوض فشل، فاستنتج السرعة واختار Half لأنها 100 |
| `collisions` و`late collision` مرتفعة | الـ Switch (الطرف النصفي) يرى الحاسوب يرسل أثناء إرساله |
| على الحاسوب (الطرف الكامل) ستظهر CRC وrunts | الـ Frames المقطوعة بسبب توقف الـ Switch عند التصادم |

**الحل:** إعادة الطرفين إلى التلقائي، أو ضبطهما معاً على القيم نفسها:

```text
SW1(config)# interface GigabitEthernet1/0/10
SW1(config-if)# speed auto
SW1(config-if)# duplex auto
SW1(config-if)# end
SW1# clear counters GigabitEthernet1/0/10
SW1# show interfaces GigabitEthernet1/0/10 | include duplex
  Full-duplex, 1000Mb/s, media type is 10/100/1000BaseTX
```

(بعد إعادة الحاسوب إلى التلقائي أيضاً.) مسح العدادات ضروري لنرى هل تظهر أخطاء جديدة بعد الإصلاح.

#### الأخطاء الشائعة

- **ضبط طرف واحد يدوياً.** هذا السبب الأشهر لعدم تطابق الاتجاه.
- **الظن أن عدم تطابق الاتجاه يُسقط الـ Link.** الـ Link يبقى `up/up` لكن الأداء ينهار، أما عدم تطابق السرعة فيُسقطه.
- **قراءة العدادات دون مسحها.** العدادات تراكمية منذ آخر إعادة تشغيل أو آخر `clear counters`، فقد تكون الأخطاء قديمة.
- **تجاهل CRC قليلة متزايدة.** زيادتها المستمرة تعني غالباً Cable تالفاً أو تداخلاً.
- **الخلط بين late collisions وcollisions.** الأولى غير طبيعية أبداً، والثانية طبيعية في الاتجاه النصفي فقط.

#### استكشاف الأعطال

1. ابدأ بـ `show interfaces status` لترى الحالة والسرعة والاتجاه بسرعة. البادئة `a-` تعني أن القيمة جاءت من التفاوض التلقائي.
2. افحص `show interfaces <if>` وركّز على: الاتجاه والسرعة، وrunts وgiants وCRC وinput errors، وcollisions وlate collisions.
3. استخدم `show interfaces counters errors` لمقارنة الأخطاء على كل الـ Ports دفعة واحدة.
4. امسح العدادات بـ `clear counters` وراقب: هل تزداد الآن؟
5. إذا كانت CRC مرتفعة والاتجاه متطابق: بدّل الـ Cable، ثم الـ Port، ثم وحدة الإرسال.
6. إذا كان الـ Link `down/down`: تحقق من الـ Cable والطرف الآخر، ومن تطابق السرعة إذا كانت مضبوطة يدوياً.
7. إذا كانت `err-disabled`: اعرف السبب بـ `show interfaces status err-disabled`، وعالجه، ثم نفّذ `shutdown` و`no shutdown`.

#### نقاط مهمة للامتحان

- عدم تطابق الاتجاه: الـ Link `up/up` لكنه بطيء، وlate collisions على الطرف النصفي، وCRC وrunts على الطرف الكامل.
- عدم تطابق السرعة على النحاس: الـ Link `down/down`.
- عند فشل التفاوض: الاتجاه Half في 10/100 وFull في 1000.
- runts أقل من 64 بايت، وgiants أكبر من 1518 بايت (MTU 1500)، وCRC تعني تلف البتات.
- late collisions لا تكون طبيعية أبداً، والتصادمات على Full Duplex Link علامة عطل.

#### أسئلة مراجعة

1. لديك Port في Switch مضبوط على التلقائي ومتصل بـ Server مضبوط يدوياً على 100/Full. ما الاتجاه الذي سيختاره الـ Switch، وما النتيجة؟
   <details><summary>الإجابة</summary>يختار Half Duplex لأن السرعة 100 والتفاوض فشل، فيحدث عدم تطابق في الاتجاه وأداء ضعيف مع late collisions على الـ Switch.</details>
2. لديك Link نحاسي أحد طرفيه مضبوط على 100 والآخر على 1000 يدوياً. ما حالة الـ Interface؟
   <details><summary>الإجابة</summary>`down/down`، لأن الطرفين لا يفهمان إشارة بعضهما.</details>
3. لديك Interface تعمل بـ Full Duplex وتظهر عليها CRC مرتفعة دون تصادمات، والطرف الآخر Full أيضاً. ما السبب الأرجح؟
   <details><summary>الإجابة</summary>مشكلة فيزيائية: Cable تالف أو طويل جداً أو موصل سيئ أو تداخل كهرومغناطيسي.</details>
4. ما الفرق بين runts وgiants؟
   <details><summary>الإجابة</summary>runts Frames أقصر من 64 بايت، وgiants Frames أطول من الحد الأقصى المسموح.</details>
5. لماذا تمسح العدادات قبل اختبار الإصلاح؟
   <details><summary>الإجابة</summary>لأن العدادات تراكمية، ومسحها يجعلك ترى فقط الأخطاء التي تحدث بعد الإصلاح.</details>

#### اللابات وبنك الأسئلة

- [Lab 03-01: تعلّم عناوين MAC وعدادات الـ Interfaces وPort Security](../../../ccna/03-ethernet-and-switching/labs/ccna-lab-03-01-mac-learning-port-security/README.md) — المستوى الأساسي.
- [Lab 03-02: معايير الـ Access Ports وStorm Control وإدارة جدول MAC](../../../ccna/03-ethernet-and-switching/labs/ccna-lab-03-02-interface-tuning-storm-control/README.md) — المستوى المتوسط.
- [Lab 01-03: تشخيص شبكة مكتب بـ Cables وعناوين خاطئة](../../../ccna/01-network-fundamentals/labs/ccna-lab-01-03-office-fault-diagnosis/README.md) — المستوى المتقدم.
- [بنك أسئلة الموضوع 1.4](../../../questions/ccna-200-301-v1.1/1.4.yaml) — 22 سؤالاً، ويمكن حلها في [محاكي الامتحانات](../../../exam/index.html) من «اختبار موضوع».
- [وحدة CCNA 03: Ethernet والـ Switches](../../../ccna/03-ethernet-and-switching/README.md) و[وحدة CCNA 01: أساسيات الشبكات](../../../ccna/01-network-fundamentals/README.md) للشرح الكامل بالإنجليزية.

<a id="topic-1.5"></a>
### 1.5 — المقارنة بين TCP وUDP (Compare TCP to UDP)

#### الشرح

في طبقة النقل (Transport Layer) بروتوكولان أساسيان: **TCP (Transmission Control Protocol)** و**UDP (User Datagram Protocol)**. كلاهما يستخدم **أرقام الـ Ports (Port Numbers)** لتوصيل البيانات إلى التطبيق الصحيح على الجهاز، وهذا ما يسمى **تعدد الإرسال (Multiplexing)**. لكنهما يختلفان جذرياً في الضمانات التي يقدمانها.

**TCP بروتوكول موجّه بالاتصال (Connection-oriented) وموثوق (Reliable):**

- **إنشاء الاتصال بالـ Three-way Handshake:** يرسل الـ Client مقطعاً عليه علامة **SYN** ورقم تسلسل ابتدائي، فيرد الـ Server بـ **SYN-ACK**، ثم يرسل الـ Client **ACK**. بعدها تبدأ البيانات.
- **أرقام التسلسل والإقرار (Sequence and Acknowledgment Numbers):** كل بايت مرقم، والمستقبل يقرّ بما وصل بأن يرسل رقم البايت التالي الذي يتوقعه.
- **إعادة الإرسال (Retransmission):** إذا لم يصل إقرار خلال Timeout، يعيد المرسل إرسال البيانات المفقودة.
- **الترتيب:** يعيد المستقبل ترتيب المقاطع حسب أرقام التسلسل قبل تسليمها للتطبيق.
- **التحكم في التدفق (Flow Control) بالنوافذ المنزلقة (Sliding Windows):** يعلن المستقبل في حقل **Window** كم بايتاً يستطيع استقباله قبل أن يقرّ، فلا يغرقه المرسل.
- **التحكم في الازدحام (Congestion Control):** يقلل المرسل معدله عند اكتشاف فقد.
- **إنهاء الاتصال:** بتبادل **FIN** و**ACK** في الاتجاهين (أربع رسائل عادةً)، أو إنهاء فوري بـ **RST**.
- الـ TCP Header لا يقل عن **20 بايت**.

**UDP بروتوكول غير موجّه بالاتصال (Connectionless) وبأفضل جهد (Best Effort):** لا Handshake، ولا إقرارات، ولا إعادة إرسال، ولا ترتيب، ولا تحكم في التدفق. يرسل البيانات فوراً. رأسه **8 بايت** فقط، وفيه أربعة حقول: الـ Source Port، والـ Destination Port، والطول، والتحقق (Checksum). هذه البساطة ميزة لتطبيقات تفضّل السرعة على الكمال، مثل الصوت والفيديو المباشر: إعادة إرسال كلمة فاتت قبل ثانية لا فائدة منها. ويناسب أيضاً الاستعلامات القصيرة مثل DNS، حيث يعيد التطبيق السؤال بنفسه إذا لم يأتِ رد.

| الخاصية | TCP | UDP |
|---|---|---|
| الاتصال | موجّه بالاتصال (Handshake ثلاثية) | غير موجّه بالاتصال |
| الموثوقية | إقرارات وإعادة إرسال | لا يوجد |
| الترتيب | يعيد ترتيب المقاطع | لا يضمن الترتيب |
| التحكم في التدفق | نوافذ منزلقة | لا يوجد |
| حجم الـ Header | 20 بايت على الأقل | 8 بايت |
| وحدة البيانات | مقطع (Segment) | مخطط بيانات (Datagram) |
| السرعة والحمل الإضافي | أبطأ وحمل أكبر | أسرع وحمل أقل |
| أمثلة | HTTP 80، وHTTPS 443، وSSH 22، وTelnet 23، وFTP 20/21، وSMTP 25، وBGP 179 | DHCP 67/68، وTFTP 69، وSNMP 161/162، وSyslog 514، وNTP 123، وRTP للصوت |

بعض الخدمات تستخدم الاثنين: **DNS** يستخدم UDP 53 للاستعلامات العادية وTCP 53 للردود الكبيرة ونقل المناطق (Zone Transfer).

**نطاقات الـ Ports:** المعروفة (Well-known) من 0 إلى 1023، والمسجلة (Registered) من 1024 إلى 49151، والديناميكية أو المؤقتة (Dynamic/Ephemeral) من 49152 إلى 65535 حسب IANA. ويختار الـ Client رقم الـ Source Port من نطاق مؤقت يحدده نظام تشغيله، وقد لا يطابق نطاق IANA تماماً (يستخدم Linux مثلاً 32768–60999 افتراضياً).

#### مثال عملي

**تتبع SSH Session من Client إلى Router:**

```mermaid
sequenceDiagram
    participant C as Client 192.0.2.50:51544
    participant R as R1 192.0.2.1:22
    C->>R: SYN, Seq=1000
    R->>C: SYN-ACK, Seq=5000, Ack=1001
    C->>R: ACK, Seq=1001, Ack=5001
    C->>R: Data 100 bytes, Seq=1001
    R->>C: ACK, Ack=1101
```

| المقطع | الشرح |
|---|---|
| SYN برقم 1000 | الـ Client يقترح فتح اتصال ويعلن رقم تسلسله الابتدائي |
| SYN-ACK برقم 5000 وإقرار 1001 | الـ Server يقبل ويعلن رقمه، ويقرّ بأنه ينتظر البايت 1001 |
| ACK بإقرار 5001 | اكتمل الاتصال |
| بيانات 100 بايت من 1001 | تغطي البايتات 1001 إلى 1100 |
| ACK بإقرار 1101 | وصلت كلها، والمتوقع التالي 1101 |

```text
R1# show tcp brief
TCB       Local Address               Foreign Address             (state)
7F3A1C20  192.0.2.1.22                192.0.2.50.51544            ESTAB
```

(المخرجات تمثيلية.) الحالة `ESTAB` تعني أن الـ Handshake اكتملت.

**حساب أثر النافذة:** إذا كانت نافذة الاستقبال 65,535 بايت وزمن الذهاب والإياب (RTT) 50 ملي ثانية، فأقصى ما يرسله المرسل هو نافذة واحدة كل RTT: 65,535 × 8 ÷ 0.05 ≈ 10.5 ميجابت في الثانية، مهما كانت سرعة الـ Link. ولهذا يدعم TCP توسيع النافذة (Window Scaling) على الـ Links السريعة البعيدة.

#### الأخطاء الشائعة

- **الظن أن UDP «غير موثوق» يعني أنه سيئ.** هو مصمم للتطبيقات التي تتولى الموثوقية بنفسها أو لا تحتاجها.
- **نسيان أن DNS يستخدم TCP أيضاً.**
- **الخلط بين حجمي الرأسين:** TCP 20 بايت على الأقل، وUDP 8 بايت.
- **الظن أن الإقرار يحمل رقم آخر بايت وصل.** هو يحمل رقم البايت **التالي** المتوقع.
- **حجب TCP فقط في الـ Firewall لخدمة تحتاج UDP** (أو العكس)، مثل السماح بـ TCP 53 ونسيان UDP 53.

#### استكشاف الأعطال

1. حدد بروتوكول النقل والـ Port الذي تحتاجه الخدمة قبل فحص أي قاعدة.
2. لخدمات TCP: إذا ظهر SYN دون SYN-ACK، فالـ Server لا يستمع أو أن Firewall يحجب الاتصال. إذا ظهر RST، فالـ Port مغلق على الـ Server.
3. لخدمات UDP: لا توجد Handshake، فاختبر الخدمة نفسها (مثل استعلام DNS) أو التقط الـ Packets لترى هل يصل الطلب.
4. على الـ Router يعرض الأمر `show tcp brief` الـ Sessions الخاصة بالإدارة (مثل SSH) وحالتها.
5. لمشكلات البطء في TCP: ابحث عن إعادة الإرسال في التقاط الـ Packets، وعن فقد في المسار، وعن نافذة صغيرة مع RTT كبير.

#### نقاط مهمة للامتحان

- TCP: موجّه بالاتصال، وHandshake ثلاثية SYN ثم SYN-ACK ثم ACK، وإقرارات، وإعادة إرسال، وترتيب، ونوافذ منزلقة.
- UDP: غير موجّه بالاتصال، وبأفضل جهد، وHeader 8 بايت، ومناسب للصوت والفيديو والاستعلامات القصيرة.
- أرقام TCP Ports هي 20/21 و22 و23 و25 و80 و443.
- أرقام UDP Ports هي 67/68 و69 و123 و161/162 و514، ويعمل DNS على 53 بالبروتوكولين.
- الإقرار يحمل رقم البايت التالي المتوقع، والنافذة تحدد كم يُرسل قبل انتظار الإقرار.
- الـ Ports المعروفة 0–1023، والمؤقتة 49152–65535.

#### أسئلة مراجعة

1. ما المقاطع الثلاثة في الـ Handshake بالترتيب؟
   <details><summary>الإجابة</summary>SYN من الـ Client، ثم SYN-ACK من الـ Server، ثم ACK من الـ Client.</details>
2. مرسل أرسل مقطعاً رقم تسلسله 3000 يحمل 500 بايت. ما رقم الإقرار المتوقع إذا وصل سليماً؟
   <details><summary>الإجابة</summary>3500.</details>
3. لماذا يستخدم الصوت عبر IP بروتوكول UDP لا TCP؟
   <details><summary>الإجابة</summary>لأن التأخير أسوأ من الفقد البسيط في الصوت المباشر، وإعادة إرسال جزء فات وقته لا فائدة منها، بينما يضيف TCP تأخيراً بالإقرارات وإعادة الإرسال.</details>
4. أي البروتوكولات الآتية تعمل فوق UDP: SSH أم TFTP أم SNMP أم SMTP؟
   <details><summary>الإجابة</summary>TFTP (69) وSNMP (161/162). أما SSH وSMTP فيعملان فوق TCP.</details>
5. ما وظيفة حقل Window في الـ TCP Header؟
   <details><summary>الإجابة</summary>يعلن به المستقبل عدد البايتات التي يستطيع استقبالها قبل أن يرسل إقراراً، فيتحكم في معدل إرسال الطرف الآخر (التحكم في التدفق).</details>

#### اللابات وبنك الأسئلة

- [Lab 02-01: تحليل الـ Encapsulation ومسار الـ Packet عبر شبكة موجّهة](../../../ccna/02-osi-and-tcpip-models/labs/ccna-lab-02-01-encapsulation-analysis/README.md) — المستوى الأساسي.
- [Lab 02-02: سلوك TCP وUDP والـ Ports وARP وICMP مع التقاط الـ Packets](../../../ccna/02-osi-and-tcpip-models/labs/ccna-lab-02-02-transport-ports-mtu/README.md) — المستوى المتوسط.
- [Lab 02-04: TCP مقابل UDP تحت الفقد والتأخير وإعادة الترتيب](../../../ccna/02-osi-and-tcpip-models/labs/ccna-lab-02-04-tcp-udp-impairment-analysis/README.md) — المستوى المتقدم.
- [بنك أسئلة الموضوع 1.5](../../../questions/ccna-200-301-v1.1/1.5.yaml) — 22 سؤالاً، ويمكن حلها في [محاكي الامتحانات](../../../exam/index.html) من «اختبار موضوع».
- [وحدة CCNA 02: نموذجا OSI وTCP/IP](../../../ccna/02-osi-and-tcpip-models/README.md) للشرح الكامل بالإنجليزية.

<a id="topic-1.6"></a>
### 1.6 — إعداد عناوين IPv4 وتقسيم الشبكات والتحقق منها (Configure and verify IPv4 addressing and subnetting)

#### الشرح

عنوان IPv4 رقم طوله 32 بت، يُكتب على شكل أربعة أرقام عشرية بينها نقاط، كل رقم منها يمثل 8 بتات (Octet). ينقسم العنوان إلى جزأين: **جزء الشبكة (Network portion)** الذي يحدد الشبكة التي ينتمي إليها الجهاز، و**جزء الـ Host (Host portion)** الذي يميز الجهاز داخل تلك الشبكة. الذي يحدد أين ينتهي الجزء الأول ويبدأ الثاني هو **الـ Subnet Mask**، ويُكتب إما بالشكل العشري مثل `255.255.255.192` أو بصيغة **الـ Prefix (Prefix length)** مثل `/26`، والمعنى واحد: أول 26 بتاً للشبكة والباقي للـ Hosts.

من الـ Mask نحسب كل ما نحتاجه عن أي Subnet:

- **عدد بتات الـ Host** = 32 − طول الـ Prefix. في `/26` يبقى 6 بتات.
- **عدد العناوين الكلي** = 2 مرفوعة لعدد بتات الـ Host، أي 64 عنواناً في `/26`.
- **عدد الـ Hosts القابلة للاستخدام** = العدد الكلي − 2، لأن أول عنوان هو **عنوان الشبكة (Network address)** وآخر عنوان هو **عنوان الـ Broadcast (Broadcast address)**، ولا يُعطى أي منهما لجهاز. في `/26` يبقى 62 Host.
- **حجم القفزة (Block size)** = 256 − قيمة الـ Mask في الـ Octet «المهم»، وهو أول Octet لا يساوي 255. في `255.255.255.192` القفزة 64، فتبدأ الـ Subnets عند 0 و64 و128 و192.

**تقسيم الشبكة (Subnetting)** هو استعارة بتات من جزء الـ Host لصنع عدة شبكات أصغر. كل بت نستعيره يضاعف عدد الشبكات ويقسم عدد الـ Hosts في كل منها على اثنين. مثلاً تقسيم `192.168.10.0/24` إلى `/26` يعطي أربع شبكات: `192.168.10.0/26` و`.64/26` و`.128/26` و`.192/26`، في كل منها 62 Host.

**التقسيم بأطوال Masks متغيرة (VLSM)** يعني ألا نستخدم الـ Mask نفسه لكل الشبكات، بل نعطي كل شبكة أصغر حجم يكفيها. القاعدة الذهبية: رتّب الاحتياجات من الأكبر إلى الأصغر، وخصص الأكبر أولاً من بداية النطاق، حتى تبقى الشبكات متراصة بلا تداخل ولا فراغات مهدرة.

**طريقة الحساب بالنظام الثنائي (Binary AND).** الـ Router لا يستخدم «القفزة»، بل يجري عملية AND منطقية بين العنوان والـ Mask بتاً ببت. خذ الـ Octet الثالث من `172.16.40.77/20`: الرقم 40 بالثنائي `00101000`، والـ Mask 240 بالثنائي `11110000`. ناتج AND هو `00100000` أي 32، وهي نفس النتيجة التي تعطيها طريقة القفزة. فهم هذه العملية يساعدك على التحقق من إجابتك عندما تشك فيها، وعلى فهم سبب ظهور الشبكة لا العنوان في الـ Routing Table.

**جدول مرجعي للـ Masks في الـ Octet الأخير** (احفظه، فهو يختصر وقتك في الامتحان):

| الـ Prefix | الـ Mask | العناوين الكلية | الـ Hosts القابلة للاستخدام | الاستخدام النموذجي |
|---|---|---|---|---|
| `/24` | `255.255.255.0` | 256 | 254 | شبكة مستخدمين كبيرة |
| `/25` | `255.255.255.128` | 128 | 126 | شبكة مستخدمين |
| `/26` | `255.255.255.192` | 64 | 62 | شبكة قسم |
| `/27` | `255.255.255.224` | 32 | 30 | شبكة صغيرة |
| `/28` | `255.255.255.240` | 16 | 14 | Servers أو أجهزة إدارة |
| `/29` | `255.255.255.248` | 8 | 6 | مجموعة أجهزة صغيرة |
| `/30` | `255.255.255.252` | 4 | 2 | Link نقطة إلى نقطة تقليدي |
| `/31` | `255.255.255.254` | 2 | 2 (حالة خاصة) | Link نقطة إلى نقطة (RFC 3021) |
| `/32` | `255.255.255.255` | 1 | 1 | Loopback Interface أو Host Route |

الحالة `/31` استثناء من قاعدة «طرح اثنين»: على الـ Links من نقطة إلى نقطة لا حاجة لعنوان شبكة أو Broadcast، فيستخدم الطرفان العنوانين كليهما. ويقبلها IOS على الـ Interfaces التسلسلية وعلى Ethernet، وقد يعرض على Ethernet تحذيراً بأن الـ Interface ليست نقطة إلى نقطة بطبيعتها. أما `/32` فتُستخدم لعناوين Loopback لأنها تمثل جهازاً واحداً لا شبكة.

**إعطاء عنوان ثانوي (Secondary address).** يمكن لـ Interface واحدة أن تحمل أكثر من شبكة باستخدام `ip address <ip> <mask> secondary`، وهي طريقة مؤقتة تُستخدم أثناء إعادة الترقيم، لكنها ليست بديلاً عن تصميم صحيح يعتمد على شبكات VLAN منفصلة.

ولكي «تتحقق» من الإعداد على جهاز Cisco، فالمطلوب في الامتحان أن تقرأ مخرجات مثل `show ip interface brief` و`show ip interface` و`show ip route connected` وتستنتج منها العنوان والـ Mask والشبكة المتصلة، وأن تكتشف أن جهازين على الـ Link نفسه لا يقعان في الـ Subnet نفسه.

#### مثال عملي

**مثال حسابي:** ما الشبكة التي ينتمي إليها العنوان `172.16.40.77/20`؟

- الـ Prefix `/20` يعني أن الـ Octet المهم هو الثالث، وقيمة الـ Mask فيه 240، فحجم القفزة 256 − 240 = 16.
- مضاعفات 16 في الـ Octet الثالث: 0، 16، 32، 48... والرقم 40 يقع بين 32 و48.
- إذن الشبكة `172.16.32.0/20`، وعنوان الـ Broadcast `172.16.47.255`، والـ Hosts من `172.16.32.1` إلى `172.16.47.254`، وعددهم 2¹² − 2 = 4094.

**مثال VLSM:** لدينا `10.20.0.0/24` ونحتاج شبكات لـ 100 Host و50 Host و25 Host وLink نقطة إلى نقطة بين جهازي Router:

| الاحتياج | أصغر Prefix يكفي | الشبكة المخصصة | الـ Hosts المتاحة |
|---|---|---|---|
| 100 Host | `/25` | `10.20.0.0/25` | 126 |
| 50 Host | `/26` | `10.20.0.128/26` | 62 |
| 25 Host | `/27` | `10.20.0.192/27` | 30 |
| Link بين جهازي Router | `/30` | `10.20.0.224/30` | 2 |

**الإعداد والتحقق على الـ Router:**

```text
R1(config)# interface GigabitEthernet0/1
R1(config-if)# ip address 10.20.0.1 255.255.255.128
R1(config-if)# no shutdown
R1(config-if)# end
R1# show ip interface brief | include 0/1
GigabitEthernet0/1     10.20.0.1       YES manual up                    up
R1# show ip route connected
C        10.20.0.0/25 is directly connected, GigabitEthernet0/1
```

(المخرجات تمثيلية ومختصرة؛ الجهاز الحقيقي يعرض أيضاً سطر `L` لعنوان الـ Interface `/32`.) لاحظ أن الـ Routing Table يعرض الشبكة `10.20.0.0/25` وليس العنوان `10.20.0.1`. الـ Router يحسب الشبكة من العنوان والـ Mask، وهذا بالضبط ما تحسبه أنت يدوياً.

#### الأخطاء الشائعة

- **إعطاء عنوان الشبكة أو عنوان الـ Broadcast لجهاز.** في `198.51.100.64/27` لا يصلح `198.51.100.64` ولا `198.51.100.95`. يرفض IOS عادةً إعطاء عنوان الشبكة لـ Interface برسالة `Bad mask`، لكن الأخطاء في أجهزة المستخدمين لا يكتشفها أحد إلا عند انقطاع الاتصال.
- **حساب القفزة من الـ Octet الخطأ.** في `/20` الـ Octet المهم هو الثالث، وليس الرابع. الخطأ هنا يعطي شبكة غير موجودة.
- **نسيان طرح العنوانين** عند حساب الـ Hosts: فالـ `/27` تعطي 30 Host وليس 32.
- **تخصيص VLSM من الأصغر إلى الأكبر**، فتتبعثر الشبكات وتتداخل أو تُهدر مساحة لا يمكن استعادتها دون إعادة ترقيم.
- **عدم تطابق الـ Mask بين طرفي الـ Link.** فوجود Router بـ `/30` وآخر بـ `/29` قد يتواصلان أحياناً، لكن الـ Routing Tables تختلف وتظهر مشكلات يصعب تفسيرها.

#### استكشاف الأعطال

عند انقطاع الاتصال بين جهازين على الشبكة نفسها، اتبع هذا الترتيب:

1. اعرض العنوان والـ Mask على كل طرف: `show ip interface brief` و`show running-config interface <if>` على الـ Router، و`ipconfig` على Windows أو `ip -4 addr` على Linux.
2. احسب الشبكة لكل طرف يدوياً. إذا اختلفت الشبكتان، فالمشكلة في العنونة وليست في الـ Cable أو البروتوكول.
3. تأكد أن العنوان ليس عنوان شبكة أو Broadcast، وأنه غير مكرر. الـ Router يسجل التكرار برسالة مثل `%IP-4-DUPADDR`.
4. افحص `show ip route connected`: إذا لم تظهر الشبكة، فالـ Interface غالباً `down` أو العنوان على Interface غير الـ Interface المقصودة.
5. اختبر بـ `ping` إلى عنوان الطرف الآخر، ثم إلى الـ Default Gateway، ثم إلى شبكة بعيدة، حتى تحدد أين ينكسر المسار.

#### نقاط مهمة للامتحان

- الـ Hosts القابلة للاستخدام = 2^(32 − الـ Prefix) − 2، والاستثناءان `/31` على Links نقطة إلى نقطة و`/32` لعنوان Host واحد.
- حجم القفزة = 256 − قيمة الـ Mask في أول Octet لا يساوي 255؛ ابدأ دائماً بتحديد هذا الـ Octet قبل أي حساب.
- عنوان الشبكة هو أول عنوان في الكتلة وعنوان الـ Broadcast هو آخرها، ولا يُعطى أي منهما لجهاز.
- في VLSM خصص الاحتياجات من الأكبر إلى الأصغر واختر أصغر Prefix يكفي العدد المطلوب مع العنوانين المحجوزين.
- `show ip interface brief` يعرض العنوان دون الـ Mask، أما `show ip interface` و`show running-config interface` فيعرضان الـ Mask، و`show ip route connected` يعرض الشبكة المحسوبة.
- إذا اختلفت الشبكتان المحسوبتان لطرفي Link، فالعطل في العنونة مهما كانت حالة الـ Interface `up/up`.

#### أسئلة مراجعة

1. كم Host قابلاً للاستخدام في الشبكة `/28`؟
   <details><summary>الإجابة</summary>2⁴ − 2 = 14 Host.</details>
2. إلى أي شبكة ينتمي العنوان `198.51.100.70/27`، وما عنوان الـ Broadcast فيها؟
   <details><summary>الإجابة</summary>القفزة 32، والرقم 70 يقع بين 64 و96، فالشبكة `198.51.100.64/27` والـ Broadcast `198.51.100.95`.</details>
3. تحتاج شبكة لـ 60 Host. ما أصغر Prefix يكفي، ولماذا لا يكفي `/27`؟
   <details><summary>الإجابة</summary>`/26` (62 Host). أما `/27` فيعطي 30 Host فقط.</details>
4. لماذا نبدأ VLSM بأكبر احتياج؟
   <details><summary>الإجابة</summary>لأن الشبكات الكبيرة تحتاج حدوداً متوافقة مع حجمها، والبدء بها من بداية النطاق يضمن أن تأتي الشبكات الأصغر بعدها متراصة دون تداخل أو فراغات.</details>
5. عنوان جهاز هو `192.0.2.200/29`. ما عنوان الشبكة وعنوان الـ Broadcast وأول وآخر Host؟
   <details><summary>الإجابة</summary>القفزة 8، و200 من مضاعفات 8، فالشبكة `192.0.2.200/29` والـ Broadcast `192.0.2.207`، والـ Hosts من `.201` إلى `.206` (6 Hosts).</details>
6. على أي شبكة يقع العنوان `10.1.130.5/23`؟
   <details><summary>الإجابة</summary>الـ Octet المهم هو الثالث وقيمة الـ Mask 254، فالقفزة 2، والرقم 130 من مضاعفات 2، فالشبكة `10.1.130.0/23` والـ Broadcast `10.1.131.255`.</details>
7. لماذا يمكن استخدام `/31` على Link بين جهازي Router رغم أن قاعدة «العدد − 2» تعطي صفراً؟
   <details><summary>الإجابة</summary>لأن RFC 3021 يسمح على Links نقطة إلى نقطة باستخدام العنوانين كليهما، إذ لا حاجة لعنوان Broadcast على Link بين جهازين فقط، فيوفّر ذلك عنوانين لكل Link مقارنة بـ `/30`.</details>

#### اللابات وبنك الأسئلة

- [Lab 05-01: تصميم VLSM](../../../ccna/05-subnetting-and-vlsm/labs/ccna-lab-05-01-vlsm-design/README.md) — المستوى الأساسي.
- [Lab 05-02: الـ Summarization](../../../ccna/05-subnetting-and-vlsm/labs/ccna-lab-05-02-route-summarization/README.md) — المستوى المتوسط.
- [Lab 05-03: إعادة الترقيم وحل التداخل](../../../ccna/05-subnetting-and-vlsm/labs/ccna-lab-05-03-readdressing-overlap/README.md) — المستوى المتقدم.
- [بنك أسئلة الموضوع 1.6](../../../questions/ccna-200-301-v1.1/1.6.yaml) — 22 سؤالاً، ويمكن حلها في [محاكي الامتحانات](../../../exam/index.html) من «اختبار موضوع».
- [وحدة CCNA 05: التقسيم وVLSM](../../../ccna/05-subnetting-and-vlsm/README.md) للشرح الكامل بالإنجليزية.

<a id="topic-1.7"></a>
### 1.7 — وصف العناوين الخاصة في IPv4 (Describe private IPv4 addressing)

#### الشرح

مساحة عناوين IPv4 كلها حوالي 4.3 مليار عنوان فقط، وهذا رقم صغير جداً أمام عدد الأجهزة المتصلة اليوم. لذلك خُصصت ثلاثة نطاقات في الوثيقة RFC 1918 باسم **العناوين الخاصة (Private addresses)**: يحق لأي مؤسسة أو منزل استخدامها داخلياً دون استئذان أحد، وتتكرر بالأرقام نفسها في ملايين الشبكات حول العالم دون أي تعارض، لأنها لا تظهر أبداً على الإنترنت.

| النطاق | بصيغة الـ Prefix | من … إلى | عدد العناوين |
|---|---|---|---|
| الكتلة الكبيرة | `10.0.0.0/8` | `10.0.0.0` – `10.255.255.255` | 16,777,216 |
| الكتلة المتوسطة | `172.16.0.0/12` | `172.16.0.0` – `172.31.255.255` | 1,048,576 |
| الكتلة الصغيرة | `192.168.0.0/16` | `192.168.0.0` – `192.168.255.255` | 65,536 |

الفكرة الأساسية أن **مزودي الخدمة (ISP)** لا يوجّهون هذه العناوين على الإنترنت العام، بل يُسقطون عادةً أي Packet عنوان مصدرها عنوان خاص. فإذا أراد جهاز داخلي بعنوان `10.0.10.11` تصفّح موقع خارجي، فلا بد أن يستبدل الـ Router الطرفي عنوانه الخاص بعنوان عام قبل خروج الـ Packet. هذه العملية هي **الـ NAT**، وأشهر أشكالها **PAT** أو NAT Overload، حيث يشترك عدد كبير من الأجهزة الداخلية في عنوان عام واحد ويُميَّز كل اتصال برقم الـ Port. تفاصيل إعداد NAT تأتي في الفصل الرابع، والمطلوب هنا أن تفهم لماذا هي ضرورية.

فوائد العناوين الخاصة:

- **توفير العناوين العامة**: مؤسسة فيها آلاف الأجهزة قد تكفيها بضعة عناوين عامة.
- **حرية التصميم**: النطاق `10.0.0.0/8` وحده يسمح بخطة تقسيم واسعة لكل فرع ومبنى وVLAN.
- **الاستقلال عن المزود**: تغيير مزود الإنترنت يغيّر العنوان العام على الـ Router الطرفي فقط، ولا يمس عناوين الأجهزة الداخلية.
- **إخفاء البنية الداخلية**: من الخارج لا تُرى إلا العناوين المترجمة. هذا ليس بديلاً عن الـ Firewall، لكنه يقلل ما ينكشف من الشبكة.

وهناك نطاقات خاصة الاستخدام يخلط بينها الطلاب وبين RFC 1918، ويجب أن تعرف أنها **ليست** من العناوين الخاصة الثلاثة: نطاق **الربط المحلي التلقائي (APIPA / Link-local)** وهو `169.254.0.0/16` الذي يأخذه جهاز Windows عندما يفشل في الحصول على عنوان من DHCP، ونطاق **العناوين المشتركة لدى المزودين (Shared Address Space)** وهو `100.64.0.0/10` المستخدم في NAT على مستوى المزود (CGNAT)، ونطاق **الحلقة الداخلية (Loopback)** وهو `127.0.0.0/8`، ونطاقات التوثيق في RFC 5737 مثل `203.0.113.0/24`.

وانتبه إلى حدود الكتلة المتوسطة تحديداً: الـ Prefix `/12` يعني أن الـ Octet الثاني يمتد من 16 إلى 31 فقط. العنوان `172.31.0.9` خاص، أما `172.32.0.1` و`172.15.255.1` فليسا كذلك.

#### مثال عملي

**تصنيف عناوين:** طُبّقت حدود النطاقات أعلاه على مجموعة عناوين (تحقق منها برنامج Python بالمكتبة `ipaddress`):

| العنوان | خاص حسب RFC 1918؟ | السبب |
|---|---|---|
| `10.200.1.1` | نعم | أي عنوان يبدأ بـ 10 |
| `172.31.0.9` | نعم | الـ Octet الثاني بين 16 و31 |
| `172.32.0.1` | لا | خارج حدود `/12` |
| `192.168.255.254` | نعم | داخل `192.168.0.0/16` |
| `169.254.10.20` | لا | ربط محلي تلقائي (APIPA) |
| `100.64.1.1` | لا | مساحة CGNAT المشتركة |

**إخراج الأجهزة الخاصة إلى الإنترنت بـ PAT:** لدينا Router في مكتب، شبكته الداخلية `10.0.10.0/24` وعنوانه العام على الـ Interface المتجهة إلى المزود `203.0.113.2`:

```text
R1(config)# access-list 1 permit 10.0.10.0 0.0.0.255
R1(config)# interface GigabitEthernet0/0/0
R1(config-if)# ip nat inside
R1(config-if)# interface GigabitEthernet0/0/1
R1(config-if)# ip nat outside
R1(config-if)# exit
R1(config)# ip nat inside source list 1 interface GigabitEthernet0/0/1 overload
R1# show ip nat translations
Pro  Inside global         Inside local          Outside local         Outside global
tcp  203.0.113.2:51514     10.0.10.11:51514      198.51.100.10:443     198.51.100.10:443
tcp  203.0.113.2:51522     10.0.10.12:51522      198.51.100.10:443     198.51.100.10:443
```

المخرجات تمثيلية. لاحظ أن الجهازين الخاصين `10.0.10.11` و`10.0.10.12` ظهرا للـ Server الخارجي بالعنوان العام نفسه `203.0.113.2`، وأن الـ Port هو الذي يميّز الاتصالين.

#### الأخطاء الشائعة

- **اعتبار النطاق `172.16.0.0/16` هو النطاق الخاص كاملاً.** النطاق الصحيح `/12` ويضم ست عشرة شبكة من `172.16` إلى `172.31`.
- **عدّ `169.254.x.x` عنواناً خاصاً عادياً.** ظهوره على جهاز يعني غالباً أن DHCP فشل، وليس أن الإعداد سليم.
- **الظن أن العناوين الخاصة تحمي الشبكة.** NAT يخفي العناوين لكنه لا يفحص المحتوى ولا يطبّق Policy أمنية.
- **نسيان NAT** ثم التساؤل لماذا يعمل `ping` داخلياً ويفشل نحو الإنترنت: الرد لا يعرف طريق العودة إلى عنوان خاص.
- **اختيار النطاق نفسه في موقعين سيُربطان لاحقاً**، مثل `192.168.1.0/24` في كل فرع، فتظهر مشكلة تداخل (Overlap) عند بناء VPN أو اندماج شركتين.

#### استكشاف الأعطال

1. تحقق من عنوان الجهاز: إذا كان `169.254.x.x` فابدأ بفحص DHCP، لا بفحص الإنترنت.
2. إذا وصل الجهاز إلى بوابته ولم يصل إلى الإنترنت، فاعرض `show ip nat translations` على الـ Router الطرفي. غياب أي ترجمة لعنوان الجهاز يعني أن قائمة ACL الخاصة بـ NAT لا تطابقه، أو أن `ip nat inside` و`ip nat outside` موضوعان على الـ Interfaces الخطأ.
3. استخدم `show ip nat statistics` لمعرفة عدد الترجمات النشطة والـ Interfaces المعرّفة داخلية وخارجية.
4. إذا تعذّر الاتصال بين موقعين عبر VPN، فقارن نطاقاتهما الخاصة؛ التداخل يجعل الـ Router يعتبر الشبكة البعيدة شبكة متصلة به مباشرة.
5. تذكّر أن مزود الخدمة قد يُسقط الـ Packets ذات المصدر الخاص؛ لذلك فإن ظهور مصدر خاص على الـ Interface المتجهة إلى المزود دليل على أن NAT لم يُطبَّق.

#### نقاط مهمة للامتحان

- النطاقات الخاصة الثلاثة في RFC 1918 هي `10.0.0.0/8` و`172.16.0.0/12` (من `172.16` إلى `172.31`) و`192.168.0.0/16`. احفظ الحدود بدقة.
- العناوين الخاصة لا تُوجَّه على الإنترنت، فالخروج إليها يتطلب NAT، وأشهر أشكاله PAT (NAT Overload).
- `169.254.0.0/16` (APIPA) و`100.64.0.0/10` (CGNAT) و`127.0.0.0/8` (Loopback) ليست من نطاقات RFC 1918.
- في جدول NAT يكون Inside local هو العنوان الخاص للجهاز، وInside global هو العنوان العام الذي يظهر به خارجياً.
- سبب وجود العناوين الخاصة هو نفاد عناوين IPv4 العامة، والحل الطويل الأمد هو IPv6.

#### أسئلة مراجعة

1. هل العنوان `172.20.5.9` خاص؟ وما النطاق الذي ينتمي إليه؟
   <details><summary>الإجابة</summary>نعم، لأن الـ Octet الثاني (20) يقع بين 16 و31، فهو ضمن `172.16.0.0/12`.</details>
2. لماذا لا يستطيع جهاز بعنوان `192.168.1.10` تصفح الإنترنت دون NAT حتى لو كان الـ Router يملك مساراً افتراضياً؟
   <details><summary>الإجابة</summary>لأن الـ Packet قد تُسقط عند المزود بسبب مصدرها الخاص، وحتى لو وصلت فلن يجد الرد طريقاً للعودة، إذ لا يوجد مسار على الإنترنت نحو عنوان خاص.</details>
3. جهاز Windows حصل على `169.254.33.7`. ماذا تستنتج؟
   <details><summary>الإجابة</summary>أن الجهاز لم يتلق رداً من DHCP Server فأعطى نفسه عنوان ربط محلي تلقائي (APIPA). هذا ليس من نطاقات RFC 1918.</details>
4. ما الفائدة من العناوين الخاصة عند تغيير مزود الإنترنت؟
   <details><summary>الإجابة</summary>لا يتغير إلا العنوان العام على الـ Router الطرفي وإعداد NAT، بينما تبقى عناوين جميع الأجهزة الداخلية كما هي.</details>
5. أي النطاقات التالية ليس خاصاً: `10.1.1.1`، `172.30.1.1`، `192.169.1.1`؟
   <details><summary>الإجابة</summary>`192.169.1.1`، لأن النطاق الخاص هو `192.168.0.0/16` فقط.</details>
6. كم شبكة `/16` يضم النطاق `172.16.0.0/12`؟
   <details><summary>الإجابة</summary>2⁴ = 16 شبكة، من `172.16.0.0/16` إلى `172.31.0.0/16`.</details>

#### اللابات وبنك الأسئلة

- [Lab 04-04: تخطيط العناوين الخاصة وAnycast في IPv6](../../../ccna/04-ipv4-and-ipv6-addressing/labs/ccna-lab-04-04-private-ipv4-and-ipv6-anycast/README.md) — المستوى الأساسي.
- [Lab 13-02: حماية الحافة والـ DMZ والـ Management Plane بقوائم ACL](../../../ccna/13-access-control-lists/labs/ccna-lab-13-02-mgmt-plane-dmz-acls/README.md) — المستوى المتوسط.
- [Lab 05-03: إعادة الترقيم وحل التداخل](../../../ccna/05-subnetting-and-vlsm/labs/ccna-lab-05-03-readdressing-overlap/README.md) — المستوى المتقدم.
- [بنك أسئلة الموضوع 1.7](../../../questions/ccna-200-301-v1.1/1.7.yaml) — 21 سؤالاً، ويمكن حلها في [محاكي الامتحانات](../../../exam/index.html) من «اختبار موضوع».
- [وحدة CCNA 04: عناوين IPv4 وIPv6](../../../ccna/04-ipv4-and-ipv6-addressing/README.md) للشرح الكامل بالإنجليزية.

<a id="topic-1.8"></a>
### 1.8 — إعداد عناوين IPv6 والبادئة والتحقق منها (Configure and verify IPv6 addressing and prefix)

#### الشرح

عنوان IPv6 طوله 128 بتاً، ويُكتب على شكل ثماني مجموعات، كل مجموعة 16 بتاً بأربعة أرقام ست عشرية (Hexadecimal)، وتُسمى المجموعة أحياناً **Hextet**. مثال كامل:
`2001:0db8:acad:0010:0000:0000:0000:0001`. كتابة العنوان بهذا الطول متعبة، لذلك توجد قاعدتان للاختصار:

1. **حذف الأصفار البادئة (Leading Zeros)** في كل مجموعة: `0db8` تصبح `db8`، و`0010` تصبح `10`، و`0000` تصبح `0`. لا يجوز حذف الأصفار من آخر المجموعة، فـ `0010` لا تصبح `1`.
2. **استبدال أطول سلسلة متتالية من المجموعات الصفرية** برمز `::` **مرة واحدة فقط** في العنوان. فيصبح المثال السابق `2001:db8:acad:10::1`. إذا تساوت سلسلتان في الطول، يُختصر أول سلسلة من اليسار حسب التوصية RFC 5952. واستخدام `::` مرتين ممنوع لأن الجهاز لن يعرف كم صفراً في كل موضع.

**الـ Prefix** في IPv6 يُكتب دائماً بصيغة الشرطة المائلة، ولا يوجد Mask عشري. القاعدة العملية التي يبني عليها كل شيء تقريباً: **الـ LAN تأخذ `/64`**، أي 64 بتاً للشبكة و64 بتاً لـ **معرّف الـ Interface (Interface ID)**. هذا الطول شرط لعمل الإعداد التلقائي SLAAC. أما المؤسسة فتحصل عادة من مزودها على `/48`، فيبقى بين `/48` و`/64` ستة عشر بتاً هي **معرّف الـ Subnet (Subnet ID)**، وهذا يعطي 65,536 شبكة `/64`. ولا حاجة لطرح عنوانين كما في IPv4، فلا يوجد في IPv6 عنوان Broadcast أصلاً.

لإعداد IPv6 على Cisco Router:

- `ipv6 unicast-routing` في الوضع العام: بدونه يقبل الـ Router العناوين ويستطيع الرد عليها، لكنه لا يمرر IPv6 Packets بين الـ Interfaces ولا يرسل **إعلانات الـ Router (Router Advertisement)** التي تحتاجها الأجهزة.
- `ipv6 address <عنوان>/<بادئة>` على الـ Interface لعنوان ثابت.
- `ipv6 address <بادئة>/64 eui-64` ليولّد الـ Router معرّف الـ Interface من عنوان MAC (القسم 1.9.d).
- `ipv6 address fe80::1 link-local` لتثبيت عنوان الربط المحلي بقيمة سهلة الحفظ.
- `ipv6 enable` لتفعيل IPv6 بعنوان ربط محلي فقط دون عنوان عالمي.
- `ipv6 address autoconfig` لتأخذ الـ Interface عنوانها بـ SLAAC من إعلانات Router آخر، و`ipv6 address dhcp` لتأخذه من DHCPv6 Server (كلاهما يُستخدم عادةً على الـ Interface المتجهة إلى المزود).

بمجرد وضع أي عنوان IPv6 على الـ Interface، يُنشئ IOS تلقائياً عنوان **ربط محلي (Link-local)** يبدأ بـ `fe80`، وينضم إلى مجموعات الـ Multicast اللازمة. وفي الـ Routing Table يظهر لكل عنوان سطران: `C` للشبكة المتصلة `/64`، و`L` للعنوان نفسه بطول `/128`.

#### مثال عملي

**تقسيم الـ Prefix:** حصلت شركة على `2001:db8:acad::/48`. معرّف الـ Subnet هو المجموعة الرابعة، فالشبكات هي `2001:db8:acad:0::/64` إلى `2001:db8:acad:ffff::/64`، أي 65,536 شبكة. إذا اخترنا للـ VLAN رقم 10 الشبكة `2001:db8:acad:10::/64`، فتذكّر أن `10` هنا رقم ست عشري قيمته 16 بالعشري، وهذا مقبول تماماً لأنه مجرد تسمية مريحة.

**الإعداد والتحقق:**

```text
R1(config)# ipv6 unicast-routing
R1(config)# interface GigabitEthernet0/0/0
R1(config-if)# ipv6 address 2001:db8:acad:10::1/64
R1(config-if)# ipv6 address fe80::1 link-local
R1(config-if)# no shutdown
R1(config-if)# end
R1# show ipv6 interface brief
GigabitEthernet0/0/0   [up/up]
    FE80::1
    2001:DB8:ACAD:10::1
R1# show ipv6 route connected
C   2001:DB8:ACAD:10::/64 [0/0]
     via GigabitEthernet0/0/0, directly connected
R1# show ipv6 route | include ^L
L   2001:DB8:ACAD:10::1/128 [0/0]
L   FF00::/8 [0/0]
```

المخرجات تمثيلية ومختصرة. IOS يعرض العناوين بأحرف كبيرة، والمعنى واحد. والسطر `FF00::/8` مسار محلي ثابت لنطاق Multicast يضيفه IOS دائماً. وفي `show ipv6 interface GigabitEthernet0/0/0` تظهر عبارة `IPv6 is enabled` وعنوان الربط المحلي والعنوان العالمي مع شبكته، والمجموعات التي انضمت إليها الـ Interface.

**تمرين اختصار** (تحقق منه بـ Python):

| العنوان الكامل | المختصر الصحيح |
|---|---|
| `2001:0db8:0000:0000:00a0:0000:0000:0001` | `2001:db8::a0:0:0:1` |
| `2001:0db8:00ff:0000:0000:0000:0bad:0001` | `2001:db8:ff::bad:1` |

في السطر الأول سلسلتان صفريتان بالطول نفسه، فاختُصرت الأولى فقط.

#### الأخطاء الشائعة

- **استخدام `::` مرتين** مثل `2001:db8::a0::1`؛ يرفضه IOS لأنه غامض.
- **حذف الأصفار من نهاية المجموعة**، فيُكتب `2001:db8:acad:1::1` بدلاً من `2001:db8:acad:10::1`، وهذا عنوان مختلف تماماً.
- **نسيان `ipv6 unicast-routing`**: الـ Interfaces تعمل والـ ping المباشر ينجح، لكن الأجهزة لا تحصل على عناوين SLAAC ولا يمر IPv6 بين الشبكات.
- **استخدام Prefix غير `/64` على شبكة مستخدمين**، فيتوقف SLAAC.
- **تطبيق عادات IPv4** مثل البحث عن عنوان الـ Broadcast أو طرح عنوانين من عدد الـ Hosts.

#### استكشاف الأعطال

1. `show ipv6 interface brief`: هل الـ Interface `[up/up]`، وهل يظهر العنوان العالمي؟ ظهور `[DUP]` بجانبه يعني أن جهازاً آخر يستخدم العنوان نفسه.
2. `show running-config | include ipv6 unicast-routing` للتأكد من تفعيل التوجيه.
3. `show ipv6 route connected` للتأكد من أن الـ Prefix صحيح الطول وأن الشبكة هي المقصودة.
4. `show ipv6 interface <if>`: إذا لم تظهر عبارة تفيد بأن الأجهزة تستخدم الإعداد التلقائي (stateless autoconfig)، فالـ Router لا يرسل RA على هذه الـ Interface.
5. اختبر بـ `ping` إلى العنوان العالمي للـ Neighbor، ثم إلى عنوان الربط المحلي مع تحديد الـ Interface الخارجة.

#### نقاط مهمة للامتحان

- عنوان IPv6 طوله 128 بتاً في ثماني مجموعات ست عشرية، كل مجموعة 16 بتاً.
- قاعدتا الاختصار: حذف الأصفار البادئة في كل مجموعة، و`::` مرة واحدة فقط لأطول سلسلة صفرية (الأولى من اليسار عند التساوي).
- الـ LAN `/64`، وتخصيص `/48` يعطي 65,536 شبكة `/64`، ولا يوجد عنوان Broadcast في IPv6.
- `ipv6 unicast-routing` شرط لتمرير IPv6 وإرسال RA؛ بدونه لا يعمل SLAAC للأجهزة.
- الـ Routing Table يعرض `C` للشبكة المتصلة و`L` للعنوان المحلي بطول `/128`.

#### أسئلة مراجعة

1. اختصر العنوان `2001:0db8:0000:0001:0000:0000:0000:0001`.
   <details><summary>الإجابة</summary>`2001:db8:0:1::1`. السلسلة الصفرية الأطول هي آخر ثلاث مجموعات قبل `0001`، أما الصفر المنفرد في المجموعة الثالثة فيُكتب `0`.</details>
2. كم شبكة `/64` يمكن صنعها من Prefix `/56`؟
   <details><summary>الإجابة</summary>2⁸ = 256 شبكة، لأن الفرق بين 56 و64 هو 8 بتات.</details>
3. أضفت عنوان IPv6 على Interface في الـ Router، لكن أجهزة الشبكة لا تحصل على عنوان عالمي. ما أول أمر تتحقق منه؟
   <details><summary>الإجابة</summary>وجود `ipv6 unicast-routing`، لأن الـ Router بدونه لا يرسل إعلانات RA التي يعتمد عليها SLAAC. ثم تحقق أن الـ Prefix `/64`.</details>
4. لماذا يظهر في الـ Routing Table سطر `L` بطول `/128`؟
   <details><summary>الإجابة</summary>لأنه يمثل عنوان الـ Interface نفسها، فالـ Packets الموجهة إليه تُسلَّم إلى الـ Router ولا تُمرَّر.</details>
5. ما الأمر الذي يُنشئ عنوان IPv6 من Prefix `/64` وعنوان MAC الخاص بالـ Interface؟
   <details><summary>الإجابة</summary>`ipv6 address 2001:db8:acad:10::/64 eui-64` (مع الـ Prefix المطلوب).</details>

#### اللابات وبنك الأسئلة

- [Lab 04-01: العناونة المزدوجة IPv4/IPv6 مع SLAAC وEUI-64](../../../ccna/04-ipv4-and-ipv6-addressing/labs/ccna-lab-04-01-dual-stack-addressing/README.md) — المستوى الأساسي.
- [Lab 07-01: التوجيه بين الـ VLANs بأسلوب Router-on-a-Stick](../../../ccna/07-inter-vlan-routing/labs/ccna-lab-07-01-router-on-a-stick/README.md) — المستوى الأساسي.
- [Lab 04-02: خطة IPv6 مع DHCPv6 والـ Static Routes](../../../ccna/04-ipv4-and-ipv6-addressing/labs/ccna-lab-04-02-ipv6-dhcpv6-static-routing/README.md) — المستوى المتوسط.
- [Lab 04-05: اشتقاق EUI-64 وخدمة Anycast موجهة](../../../ccna/04-ipv4-and-ipv6-addressing/labs/ccna-lab-04-05-eui64-derivation-anycast-ospfv3/README.md) — المستوى المتوسط.
- [Lab 04-03: استكشاف أعطال المكدس المزدوج](../../../ccna/04-ipv4-and-ipv6-addressing/labs/ccna-lab-04-03-dual-stack-troubleshooting/README.md) — المستوى المتقدم.
- [Lab 04-06: تحليل أنواع عناوين IPv6 وأعطالها](../../../ccna/04-ipv4-and-ipv6-addressing/labs/ccna-lab-04-06-ipv6-multicast-anycast-eui64-faults/README.md) — المستوى المتقدم.
- [بنك أسئلة الموضوع 1.8](../../../questions/ccna-200-301-v1.1/1.8.yaml) — 22 سؤالاً، ويمكن حلها في [محاكي الامتحانات](../../../exam/index.html) من «اختبار موضوع».
- [وحدة CCNA 04: عناوين IPv4 وIPv6](../../../ccna/04-ipv4-and-ipv6-addressing/README.md) و[وحدة CCNA 05: التقسيم وVLSM](../../../ccna/05-subnetting-and-vlsm/README.md) للشرح الكامل بالإنجليزية.

<a id="topic-1.9.a"></a>
### 1.9.a — عناوين البث الأحادي: العالمية والمحلية الفريدة والربط المحلي (Unicast (global, unique local, and link local))

#### الشرح

**الـ Unicast** يعني أن العنوان يخص Interface واحدة، والـ Packet الموجهة إليه تصل إلى تلك الـ Interface وحدها. وفي IPv6 لكل Interface عادةً أكثر من عنوان Unicast في الوقت نفسه، ولكل واحد منها نطاق عمل مختلف. يطلب الامتحان ثلاثة أنواع:

**1. العنوان العالمي (Global Unicast Address – GUA):** يقابل العنوان العام في IPv4، وهو قابل للتوجيه على الإنترنت وفريد عالمياً. تُوزَّع هذه العناوين حالياً من النطاق `2000::/3`، أي أن أول ثلاثة بتات `001`، فيبدأ العنوان العالمي بالرقم 2 أو 3. البنية المعتادة لعنوان على LAN:

| الجزء | الطول | مثال على `2001:db8:acad:10::1` |
|---|---|---|
| الـ Global Routing Prefix | 48 بتاً | `2001:db8:acad` |
| معرّف الـ Subnet (Subnet ID) | 16 بتاً | `10` |
| معرّف الـ Interface (Interface ID) | 64 بتاً | `::1` |

**2. العنوان المحلي الفريد (Unique Local Address – ULA):** يقابل العناوين الخاصة في IPv4. نطاقه `fc00::/7`، لكن المستخدم فعلياً هو النصف `fd00::/8`، حيث يُختار بعد `fd` معرّف عالمي (Global ID) عشوائي طوله 40 بتاً لتقليل احتمال التداخل إذا رُبطت شبكتان لاحقاً. لا يُوجَّه على الإنترنت، ويصلح للاتصال الداخلي الذي يجب أن يبقى ثابتاً حتى لو تغيّر المزود. شكله العام `fdXX:XXXX:XXXX:<Subnet ID>::/64`.

**3. عنوان الربط المحلي (Link-Local Address – LLA):** من النطاق `fe80::/10`، ويُستخدم عملياً بالشكل `fe80::/64`. أهم ما يميزه:

- يُنشأ **تلقائياً** على كل Interface يعمل عليها IPv6، حتى دون أي عنوان عالمي.
- صالح على **الـ Link الواحد فقط**؛ الـ Router لا يمرر أبداً Packet مصدرها أو وجهتها عنوان ربط محلي إلى Link آخر.
- يمكن أن يتكرر العنوان نفسه على Interfaces مختلفة للجهاز نفسه، لأن كل Interface تمثل Link مستقلاً. لهذا يطلب IOS تحديد الـ Interface عند استخدامه.
- هو العنوان الذي تستخدمه الـ Routing Protocols مثل OSPFv3 كعنوان **الـ Next hop**، وهو الـ Default Gateway الذي تتعلمه الأجهزة من إعلانات الـ Router (RA)، وتستخدمه رسائل **الـ NDP**.

وهناك عنوانان خاصان يجب أن تعرفهما: `::1` هو **الحلقة الداخلية (Loopback)**، و`::` هو **العنوان غير المحدد (Unspecified)** الذي يستخدمه جهاز لم يحصل بعد على عنوان، مثلاً أثناء فحص تكرار العنوان (DAD).

#### مثال عملي

**قراءة عناوين الـ Interfaces في Router:**

```text
R1# show ipv6 interface brief
GigabitEthernet0/0/0   [up/up]
    FE80::1
    2001:DB8:ACAD:10::1
GigabitEthernet0/0/1   [up/up]
    FE80::E1A:2BFF:FE3C:4D5E
    2001:DB8:ACAD:1::1
GigabitEthernet0/0/2   [up/up]
    FE80::E1A:2BFF:FE3C:4D5F
```

المخرجات تمثيلية. الـ Interface الأولى عليها عنوان ربط محلي ثابت `FE80::1` أعدّه المسؤول، وعنوان عالمي. الثانية عنوان ربطها المحلي مولَّد تلقائياً من عنوان MAC. والثالثة مفعّل عليها IPv6 بالأمر `ipv6 enable` فقط، فلها عنوان ربط محلي بلا عنوان عالمي، وهذا كافٍ تماماً لـ Link بين جهازي Router يتبادلان OSPFv3.

**Static Route عبر عنوان ربط محلي:**

```text
R1(config)# ipv6 route 2001:db8:acad:20::/64 GigabitEthernet0/0/2 fe80::2
R1(config)# ipv6 route 2001:db8:acad:30::/64 fe80::2
% Interface has to be specified for a link-local nexthop
```

المخرجات تمثيلية. السطر الثاني رُفض لأن `fe80::2` قد يوجد على أي Link، فلا بد من تحديد الـ Interface.

**تصنيف سريع:** `2001:db8:acad:10::1` عالمي، `fd` متبوعة بمعرّف عشوائي عنوان محلي فريد، `fe80::1` ربط محلي، `ff02::1` ليس Unicast أصلاً بل Multicast.

#### الأخطاء الشائعة

- **الخلط بين `fe80::/10` و`fec0::/10`.** الثاني كان «محلي الموقع» (Site-local) وقد أُلغي، والبديل عنه هو ULA.
- **الظن أن ULA تبدأ بـ `fc`** في الاستخدام الفعلي؛ النطاق المعرّف `fc00::/7` لكن العناوين المستخدمة تبدأ بـ `fd`.
- **محاولة الوصول إلى عنوان ربط محلي في شبكة أخرى.** لن ينجح أبداً لأنه لا يتجاوز الـ Router.
- **نسيان تحديد الـ Interface** عند `ping` أو Static Route نحو عنوان `fe80`.
- **الاعتقاد أن الـ Interface بلا عنوان عالمي لا تعمل بـ IPv6**؛ عنوان الربط المحلي يكفي لـ NDP والـ Routing Protocols.

#### استكشاف الأعطال

1. اعرض `show ipv6 interface brief`؛ إذا لم يظهر حتى عنوان `FE80` فـ IPv6 غير مفعّل على الـ Interface أصلاً.
2. على الجهاز الطرفي، تحقق أن الـ Default Gateway هو عنوان ربط محلي للـ Router، مثل `default via fe80::1` في Linux.
3. إذا فشل Static Route فاعرض `show ipv6 route static` وتأكد من وجود الـ Interface الخارجة مع عنوان الـ Next Hop المحلي.
4. عند `ping fe80::2` على IOS سيطلب منك الجهاز اسم الـ Interface الخارجة؛ ادخل الـ Interface الصحيحة وإلا فشل الاختبار رغم سلامة الـ Link.
5. إذا ظهر عنوان عالمي بعلامة `[DUP]`، فهناك تكرار؛ غيّر أحد العنوانين ثم أعد تشغيل الـ Interface ليُعاد فحص التكرار.

#### نقاط مهمة للامتحان

- العنوان العالمي GUA من `2000::/3` ويُوجَّه على الإنترنت، وبنيته المعتادة 48 + 16 + 64 بتاً.
- ULA من `fc00::/7`، والمستخدم فعلياً `fd00::/8`، وهو المقابل للعناوين الخاصة ولا يُوجَّه على الإنترنت.
- عنوان الربط المحلي من `fe80::/10`، يُنشأ تلقائياً، ولا يعبر الـ Router، ويُستخدم بوصفه Default Gateway وNext Hop.
- `::1` هو Loopback و`::` هو العنوان غير المحدد.
- الـ Static Route أو `ping` نحو عنوان `fe80` يتطلب تحديد الـ Interface.

#### أسئلة مراجعة

1. ما نوع العنوان `fe80::a8b3:d6ff:fec2:7e09`، وهل يمكن الوصول إليه من شبكة أخرى؟
   <details><summary>الإجابة</summary>عنوان ربط محلي (Link-local)، ولا يمكن الوصول إليه إلا من الـ Link نفسه لأن الـ Routers لا تمرره.</details>
2. أي نوع من عناوين IPv6 يقابل العناوين الخاصة في RFC 1918؟
   <details><summary>الإجابة</summary>العنوان المحلي الفريد (ULA) من `fc00::/7`، ويُستخدم عملياً بالـ Prefix `fd00::/8`.</details>
3. لماذا يطلب IOS تحديد الـ Interface في Static Route يكون الـ Next Hop فيه `fe80::2`؟
   <details><summary>الإجابة</summary>لأن عناوين الربط المحلي ليست فريدة إلا على Link واحد، وقد يوجد العنوان نفسه خلف أكثر من Interface.</details>
4. في العنوان `2001:db8:acad:25::9/64` ضمن تخصيص `/48`، ما معرّف الـ Subnet؟
   <details><summary>الإجابة</summary>`25` (بالست عشري)، وهو المجموعة الرابعة التي تقع بين البت 49 والبت 64.</details>
5. ما العنوان الذي تستخدمه الأجهزة الطرفية بوصفه Default Gateway عند تعلّمه من RA؟
   <details><summary>الإجابة</summary>عنوان الربط المحلي (Link-local) للـ Interface في الـ Router، مثل `fe80::1`.</details>

#### اللابات وبنك الأسئلة

- [Lab 04-01: العناونة المزدوجة IPv4/IPv6 مع SLAAC وEUI-64](../../../ccna/04-ipv4-and-ipv6-addressing/labs/ccna-lab-04-01-dual-stack-addressing/README.md) — المستوى الأساسي.
- [Lab 04-02: خطة IPv6 مع DHCPv6 والـ Static Routes](../../../ccna/04-ipv4-and-ipv6-addressing/labs/ccna-lab-04-02-ipv6-dhcpv6-static-routing/README.md) — المستوى المتوسط.
- [Lab 04-03: استكشاف أعطال المكدس المزدوج](../../../ccna/04-ipv4-and-ipv6-addressing/labs/ccna-lab-04-03-dual-stack-troubleshooting/README.md) — المستوى المتقدم.
- [بنك أسئلة الموضوع 1.9.a](../../../questions/ccna-200-301-v1.1/1.9.a.yaml) — 21 سؤالاً، ويمكن حلها في [محاكي الامتحانات](../../../exam/index.html) من «اختبار موضوع».
- [وحدة CCNA 04: عناوين IPv4 وIPv6](../../../ccna/04-ipv4-and-ipv6-addressing/README.md) للشرح الكامل بالإنجليزية.

<a id="topic-1.9.b"></a>
### 1.9.b — عناوين البث لأي عضو (Anycast)

#### الشرح

**Anycast** فكرة بسيطة لكنها قوية: نضع **العنوان نفسه** على أكثر من جهاز في أماكن مختلفة من الشبكة، وعندما يرسل جهاز Packet إلى هذا العنوان، يوصلها التوجيه إلى **أقرب نسخة** منه، أي النسخة التي يرى الـ Routing Protocol أن الـ Cost للوصول إليها هو الأقل. الـ Packet لا تصل إلى كل النسخ كما في Multicast، بل إلى نسخة واحدة فقط.

ليس لعناوين Anycast نطاق خاص بها. هي **عناوين Unicast عادية** من الناحية الشكلية، ولا يمكن تمييزها بالنظر إلى العنوان وحده. ما يجعلها Anycast هو أنها معرّفة على أكثر من جهاز، وأنها مُعلَمة بذلك في الإعداد. وفي Cisco IOS تضيف الكلمة `anycast` في آخر أمر العنوان:

```text
ipv6 address 2001:db8:acad:99::53/128 anycast
```

لماذا نحتاج الكلمة `anycast`؟ لأن IPv6 يُجري **فحص تكرار العنوان (Duplicate Address Detection – DAD)** على كل عنوان Unicast قبل استخدامه. لو وضعنا العنوان نفسه على جهازين في الـ Link نفسه دون هذه الكلمة، لاعتُبر مكرراً وعُلّم بـ `[DUP]` وتوقف استخدامه. أما العنوان المعلَّم Anycast فلا يُجرى عليه DAD، ويظهر في مخرجات IOS بالعلامة `[ANY]`.

الاستخدامات الشائعة:

- **DNS Servers** المنتشرة عالمياً: نفس العنوان في عشرات المدن، وكل مستخدم يصل إلى أقرب Server.
- **التكرار والـ Load Balancing:** إذا تعطلت نسخة واختفى مسارها من الـ Routing Table، يتحول التوجيه تلقائياً إلى النسخة التالية دون أي تغيير على الأجهزة الطرفية.
- **عنوان Subnet-Router anycast:** معرّف في RFC 4291، وهو عنوان الشبكة نفسها بمعرّف Interface كله أصفار، مثل `2001:db8:acad:10::`، ويخص أي Router متصل بتلك الشبكة.

الاعتماد على «الأقرب» يعني أن Anycast يعمل أفضل مع الاتصالات القصيرة مثل استعلامات DNS عبر UDP. وفي IPv4 يُطبَّق المفهوم نفسه عملياً بالإعلان عن الـ Prefix نفسه من عدة مواقع، لكن الامتحان يركز عليه ضمن أنواع عناوين IPv6.

مقارنة سريعة بين أنواع العناوين الثلاثة من حيث من يستقبل الـ Packet:

| النوع | عدد المستقبلين | النطاق المميز | مثال |
|---|---|---|---|
| Unicast | Interface واحدة | `2000::/3` و`fc00::/7` و`fe80::/10` | `2001:db8:acad:10::1` |
| Anycast | أقرب Interface من عدة Interfaces تحمل العنوان | لا يوجد؛ يُؤخذ من نطاق Unicast | `2001:db8:acad:99::53` |
| Multicast | كل أعضاء المجموعة | `ff00::/8` | `ff02::1` |

#### مثال عملي

**تصميم:** الـ Router R2 في المقر والـ Router R3 في موقع احتياطي، وكلاهما يقدّم خدمة DNS داخلية على العنوان `2001:db8:acad:99::53`. الـ Router R1 يصل إلى R2 بـ OSPFv3 Cost أقل.

```text
R2(config)# interface Loopback53
R2(config-if)# ipv6 address 2001:db8:acad:99::53/128 anycast
R3(config)# interface Loopback53
R3(config-if)# ipv6 address 2001:db8:acad:99::53/128 anycast
R2# show ipv6 interface Loopback53 | include ANY
    2001:DB8:ACAD:99::53, subnet is 2001:DB8:ACAD:99::53/128 [ANY]
R1# show ipv6 route 2001:db8:acad:99::53
Routing entry for 2001:DB8:ACAD:99::53/128
  Known via "ospf 1", distance 110, metric 2, type intra area
  Route count is 1/1, share count 0
  Routing paths:
    FE80::2, GigabitEthernet0/0/1
```

المخرجات تمثيلية. **مسار الـ Packet:** يرسل جهاز في شبكة R1 استعلاماً إلى `2001:db8:acad:99::53`، فيختار R1 المسار ذا الـ Cost الأقل نحو R2. إذا أُطفئت الـ Interface Loopback53 على R2، يسحب OSPFv3 المسار خلال ثوانٍ، ويصبح المسار الوحيد عبر R3، فتصل الاستعلامات التالية إلى R3 دون أي تعديل على الأجهزة الطرفية.

#### الأخطاء الشائعة

- **البحث عن «نطاق Anycast»** كما نبحث عن `ff00::/8` للـ Multicast. لا يوجد؛ أي عنوان Unicast قد يكون Anycast.
- **نسيان الكلمة `anycast`** عند وضع العنوان على جهازين في الـ Link نفسه، فيفشل فحص التكرار ويُعلَّم العنوان `[DUP]`.
- **الخلط بين Anycast وMulticast:** الأول يوصل الـ Packet إلى نسخة واحدة، والثاني إلى كل أعضاء المجموعة.
- **ظن أن Anycast يوزّع الحمل بالتساوي.** التوزيع يتبع التوجيه؛ إذا تساوى الـ Cost فقد يتوزع، وإلا فالأقرب يأخذ كل الحركة.
- **عدم الإعلان عن المسار في الـ Routing Protocol**، فلا تعرف بقية الشبكة طريقاً إلى أي نسخة.

#### استكشاف الأعطال

1. `show ipv6 interface <if>` على كل نسخة: تأكد من ظهور `[ANY]` لا `[DUP]`.
2. على الـ Router الذي يرسل الحركة: `show ipv6 route <العنوان>` يبيّن أي نسخة يُعدّها الأقرب الآن.
3. إذا كانت كل الحركة تذهب إلى النسخة الأبعد، فقارن تكاليف المسارات في `show ipv6 ospf interface` أو ما يقابلها.
4. بعد تعطيل نسخة عمداً، راقب `show ipv6 route` حتى يختفي مسارها، ثم اختبر بـ `ping` و`traceroute` للتأكد من الوصول إلى النسخة الأخرى.
5. إذا لم يظهر المسار إطلاقاً، فتحقق من إدراج الـ Interface التي تحمل الخدمة في الـ Routing Protocol.

#### نقاط مهمة للامتحان

- الـ Anycast هو عنوان Unicast موضوع على أكثر من جهاز، والـ Packet تصل إلى الأقرب حسب الـ Routing Table.
- لا يوجد نطاق خاص بـ Anycast؛ يُعرف من الإعداد فقط.
- صيغة الأمر في IOS هي `ipv6 address <عنوان>/<بادئة> anycast`، وتظهر العلامة `[ANY]`، ولا يُجرى DAD على العنوان.
- أشهر استخدام: خدمات DNS الموزعة والتكرار التلقائي عند تعطل نسخة.
- عنوان Subnet-Router anycast هو الـ Prefix بمعرّف Interface كله أصفار، ويخص الـ Routers على تلك الشبكة.

#### أسئلة مراجعة

1. كيف تميّز عنوان Anycast من عنوان Unicast عادي بالنظر إليه؟
   <details><summary>الإجابة</summary>لا يمكن؛ له شكل عنوان Unicast نفسه. يُعرف فقط من الإعداد، ومن العلامة `[ANY]` في مخرجات IOS.</details>
2. لماذا لا يُجري IPv6 فحص تكرار العنوان على عنوان Anycast؟
   <details><summary>الإجابة</summary>لأن وجوده على أكثر من جهاز مقصود، ولو فُحص لاعتُبر مكرراً وتوقف استخدامه.</details>
3. جهازا Server يحملان العنوان نفسه كـ Anycast، والـ Router يصل إلى الأول بـ Cost 20 وإلى الثاني بـ Cost 5. أين تذهب الـ Packets؟
   <details><summary>الإجابة</summary>إلى الثاني، لأن المسار إليه أقل Cost، أي أنه «الأقرب» من منظور التوجيه.</details>
4. ما العلامة التي يعرضها IOS بجانب عنوان Anycast، وما العلامة التي تظهر إذا وُضع العنوان نفسه دون الكلمة `anycast` على جهازين في الـ Link نفسه؟
   <details><summary>الإجابة</summary>`[ANY]` للعنوان المعلَّم Anycast، و`[DUP]` عندما يكتشف فحص التكرار العنوانَ المكرر.</details>
5. ما عنوان Subnet-Router anycast للشبكة `2001:db8:acad:10::/64`؟
   <details><summary>الإجابة</summary>`2001:db8:acad:10::`، أي الـ Prefix بمعرّف Interface كله أصفار.</details>

#### اللابات وبنك الأسئلة

- [Lab 04-04: تخطيط العناوين الخاصة وAnycast في IPv6](../../../ccna/04-ipv4-and-ipv6-addressing/labs/ccna-lab-04-04-private-ipv4-and-ipv6-anycast/README.md) — المستوى الأساسي.
- [Lab 04-05: اشتقاق EUI-64 وخدمة Anycast موجهة](../../../ccna/04-ipv4-and-ipv6-addressing/labs/ccna-lab-04-05-eui64-derivation-anycast-ospfv3/README.md) — المستوى المتوسط.
- [Lab 04-06: تحليل أنواع عناوين IPv6 وأعطالها](../../../ccna/04-ipv4-and-ipv6-addressing/labs/ccna-lab-04-06-ipv6-multicast-anycast-eui64-faults/README.md) — المستوى المتقدم.
- [بنك أسئلة الموضوع 1.9.b](../../../questions/ccna-200-301-v1.1/1.9.b.yaml) — 20 سؤالاً، ويمكن حلها في [محاكي الامتحانات](../../../exam/index.html) من «اختبار موضوع».
- [وحدة CCNA 04: عناوين IPv4 وIPv6](../../../ccna/04-ipv4-and-ipv6-addressing/README.md) للشرح الكامل بالإنجليزية.

<a id="topic-1.9.c"></a>
### 1.9.c — عناوين البث المتعدد (Multicast)

#### الشرح

**الـ Multicast** يعني إرسال Packet واحدة إلى **مجموعة** من الأجهزة التي اشتركت فيها. في IPv6 تحديداً للموضوع أهمية خاصة، لأن **IPv6 لا يحتوي على Broadcast** إطلاقاً، وكل ما كان يتم بالـ Broadcast في IPv4، مثل ARP وطلبات DHCP، أصبح يتم بعناوين Multicast مخصصة.

نطاق Multicast في IPv6 هو `ff00::/8`، أي أن كل عنوان يبدأ بـ `ff`. بعد هذين الرقمين يأتي حقلان كل منهما 4 بتات: **الأعلام (Flags)** ثم **النطاق (Scope)**. النطاق يحدد إلى أي مدى تنتقل الـ Packet:

| القيمة | النطاق | مثال |
|---|---|---|
| `1` | الـ Interface نفسها (Interface-local) | `ff01::1` |
| `2` | الـ Link (Link-local) | `ff02::1` |
| `5` | الموقع (Site-local) | `ff05::1:3` |
| `8` | المؤسسة (Organization-local) | `ff08::…` |
| `e` | عالمي (Global) | `ff0e::…` |

أهم العناوين المعروفة التي يجب حفظها، وكلها بنطاق الـ Link:

| العنوان | المجموعة |
|---|---|
| `ff02::1` | كل أجهزة IPv6 على الـ Link (All-nodes)، وهو أقرب شيء إلى الـ Broadcast |
| `ff02::2` | كل الـ Routers على الـ Link (All-routers) |
| `ff02::5` | كل الـ OSPFv3 Routers (All SPF routers) |
| `ff02::6` | الـ Router المعيّن (DR) والاحتياطي (BDR) في OSPFv3 |
| `ff02::9` | الـ RIPng Routers |
| `ff02::a` | EIGRP Routers لـ IPv6 |
| `ff02::1:2` | DHCPv6 Servers والوسطاء (Relay agents) |

**عنوان العقدة المطلوبة (Solicited-node multicast)** هو الأهم في الامتحان. لكل عنوان Unicast أو Anycast على الـ Interface، تنضم الـ Interface تلقائياً إلى مجموعة صيغتها `ff02::1:ff` متبوعة بآخر 24 بتاً من العنوان. عندما يريد جهاز معرفة عنوان MAC لـ Neighbor ما، لا يرسل بثاً يزعج الجميع كما يفعل ARP، بل يرسل **طلب Neighbor (Neighbor Solicitation)** إلى مجموعة العقدة المطلوبة الخاصة بالعنوان الهدف، فلا يعالجه إلا الأجهزة التي تتطابق آخر 24 بتاً من عناوينها، وهي في الغالب جهاز واحد.

وعلى مستوى Ethernet، يتحول عنوان Multicast في IPv6 إلى عنوان MAC يبدأ بـ `33:33` متبوعاً بآخر 32 بتاً من عنوان IPv6. لذلك تستطيع بطاقة الشبكة أن تتجاهل في الـ Hardware معظم الـ Packets التي لا تخصها.

#### مثال عملي

**حساب عنوان العقدة المطلوبة وعنوان MAC المقابل** (تحقق منه بـ Python):

| عنوان Unicast | آخر 24 بتاً | مجموعة العقدة المطلوبة | الـ Destination MAC |
|---|---|---|---|
| `2001:db8:acad:10::1` | `00:0001` | `ff02::1:ff00:1` | `3333.ff00.0001` |
| `2001:db8:acad:10:a8b3:d6ff:fec2:7e09` | `c2:7e09` | `ff02::1:ffc2:7e09` | `3333.ffc2.7e09` |

**المجموعات التي انضمت إليها Interface في Router:**

```text
R1# show ipv6 interface GigabitEthernet0/0/0
GigabitEthernet0/0/0 is up, line protocol is up
  IPv6 is enabled, link-local address is FE80::1
  Global unicast address(es):
    2001:DB8:ACAD:10::1, subnet is 2001:DB8:ACAD:10::/64
  Joined group address(es):
    FF02::1
    FF02::2
    FF02::1:FF00:1
```

المخرجات تمثيلية ومختصرة. الـ Interface في `FF02::2` لأن `ipv6 unicast-routing` مفعّل، وفي `FF02::1:FF00:1` بسبب العنوانين `FE80::1` و`2001:DB8:ACAD:10::1` اللذين تشترك آخر 24 بتاً منهما (`00:0001`)، فتكفيهما مجموعة واحدة.

**مسار الـ Packet:** جهاز يريد إرسال Packet إلى `2001:db8:acad:10::1` ولا يعرف عنوان MAC الخاص به. يرسل NS إلى `ff02::1:ff00:1` في Frame وجهته `3333.ff00.0001`. يستقبله الـ Router لأنه منضم إلى المجموعة، فيرد بـ **إعلان Neighbor (Neighbor Advertisement)** يحمل عنوان MAC الخاص به مباشرة إلى الجهاز السائل.

#### الأخطاء الشائعة

- **البحث عن عنوان Broadcast في IPv6**؛ لا يوجد، وأقرب بديل هو `ff02::1`.
- **الخلط بين `ff02::1` و`ff02::2`:** الأول لكل الأجهزة والثاني للـ Routers فقط. طلب الـ Router (RS) يُرسل إلى `ff02::2`، وإعلان الـ Router (RA) الدوري يُرسل إلى `ff02::1`.
- **أخذ آخر 24 بتاً خطأ** عند حساب عنوان العقدة المطلوبة، مثل أخذ آخر مجموعة كاملة فقط.
- **الظن أن الـ Packets الموجهة إلى `ff02::` تعبر الـ Router.** نطاق 2 يعني أنها تبقى على الـ Link.
- **الخلط بين Multicast وAnycast**؛ راجع القسم السابق.

#### استكشاف الأعطال

1. `show ipv6 interface <if>` وانظر قسم `Joined group address(es)`: غياب `FF02::2` يعني غالباً أن `ipv6 unicast-routing` غير مفعّل.
2. إذا لم يكتمل الـ Neighbor Table (`show ipv6 neighbors` يعرض `INCMP`)، فتحقق أن الطرف الآخر منضم إلى مجموعة العقدة المطلوبة الصحيحة، وأن الـ Switch لا يرشّح الـ Frames ذات الوجهة `33:33`.
3. إذا فشل تجاور OSPFv3، فتأكد أن الـ Interface منضمة إلى `FF02::5`.
4. على Linux يعرض الأمر `ip -6 maddr show dev eth0` المجموعات التي انضمت إليها البطاقة.
5. عند التحليل بـ Wireshark، المرشح `icmpv6.type == 135` يُظهر طلبات الـ Neighbor ووجهاتها.

#### نقاط مهمة للامتحان

- نطاق Multicast في IPv6 هو `ff00::/8`، والرقم الرابع يحدد النطاق: 1 للـ Interface، 2 للـ Link، 5 للموقع، 8 للمؤسسة، e عالمي.
- `ff02::1` لكل الأجهزة، و`ff02::2` لكل الـ Routers، و`ff02::5` لكل OSPFv3 Routers، و`ff02::6` لـ DR/BDR، و`ff02::9` لـ RIPng، و`ff02::a` لـ EIGRP، و`ff02::1:2` لـ DHCPv6.
- Solicited-node = `ff02::1:ff` + آخر 24 بتاً من العنوان، ويحل محل ARP Broadcast.
- عنوان MAC لأي Multicast في IPv6 يبدأ بـ `33:33` ثم آخر 32 بتاً.
- IPv6 لا يحتوي على Broadcast.

#### أسئلة مراجعة

1. ما مجموعة العقدة المطلوبة للعنوان `2001:db8:acad:10:0:5eff:fe10:1`؟
   <details><summary>الإجابة</summary>آخر 24 بتاً هي `10:0001`، فالمجموعة `ff02::1:ff10:1`.</details>
2. ماذا يعني الرقم 2 في `ff02::1`؟
   <details><summary>الإجابة</summary>نطاق الـ Link المحلي (Link-local scope)، أي أن الـ Packet لا تتجاوز الـ Link الواحد.</details>
3. إلى أي عنوان MAC يُرسل Frame وجهته `ff02::1`؟
   <details><summary>الإجابة</summary>`3333.0000.0001`، أي البادئة `33:33` ثم آخر 32 بتاً من العنوان.</details>
4. ما الفائدة من استخدام Solicited-node multicast بدلاً من الـ Broadcast في حل العناوين؟
   <details><summary>الإجابة</summary>لا تُعالج الرسالة إلا الأجهزة التي تتطابق آخر 24 بتاً من عناوينها، بدلاً من أن يقاطع الـ Broadcast كل الأجهزة على الشبكة.</details>
5. إلى أي عنوان يرسل جهاز طلب الـ Router (Router Solicitation)؟
   <details><summary>الإجابة</summary>إلى `ff02::2`، مجموعة كل الـ Routers على الـ Link.</details>

#### اللابات وبنك الأسئلة

- [Lab 04-01: العناونة المزدوجة IPv4/IPv6 مع SLAAC وEUI-64](../../../ccna/04-ipv4-and-ipv6-addressing/labs/ccna-lab-04-01-dual-stack-addressing/README.md) — المستوى الأساسي.
- [Lab 21-02: مصادقة RIPv2 والـ Default Route وRIPng](../../../ccna/21-rip-ripv2-ripng/labs/ccna-lab-21-02-ripv2-auth-default-ripng/README.md) — المستوى المتوسط.
- [Lab 04-06: تحليل أنواع عناوين IPv6 وأعطالها](../../../ccna/04-ipv4-and-ipv6-addressing/labs/ccna-lab-04-06-ipv6-multicast-anycast-eui64-faults/README.md) — المستوى المتقدم.
- [بنك أسئلة الموضوع 1.9.c](../../../questions/ccna-200-301-v1.1/1.9.c.yaml) — 21 سؤالاً، ويمكن حلها في [محاكي الامتحانات](../../../exam/index.html) من «اختبار موضوع».
- [وحدة CCNA 04: عناوين IPv4 وIPv6](../../../ccna/04-ipv4-and-ipv6-addressing/README.md) للشرح الكامل بالإنجليزية.

<a id="topic-1.9.d"></a>
### 1.9.d — صيغة EUI-64 المعدّلة (Modified EUI 64)

#### الشرح

في شبكة IPv6 بطول `/64`، يتكون العنوان من 64 بتاً للـ Prefix و64 بتاً لمعرّف الـ Interface (Interface ID). أحد طرق توليد معرّف الـ Interface تلقائياً هو صيغة **EUI-64 المعدّلة (Modified EUI-64)**، وفيها يُبنى المعرّف من عنوان MAC الخاص بالـ Interface. المشكلة أن عنوان MAC طوله 48 بتاً فقط، بينما نحتاج 64 بتاً، والحل ثلاث خطوات:

1. **قسّم عنوان MAC نصفين**: الثلاثة بايتات الأولى (معرّف المصنّع OUI) والثلاثة الأخيرة.
2. **أدخل `FFFE` في المنتصف**، فيصبح الطول 64 بتاً.
3. **اقلب البت السابع** من البايت الأول، وهو بت **عالمي/محلي (Universal/Local – U/L bit)**. إذا كان 0 يصبح 1، وإذا كان 1 يصبح 0. عملياً، تغيير هذا البت يعني إضافة 2 إلى البايت الأول أو طرح 2 منه (بالنظام الست عشري).

لماذا نقلب البت؟ في عنوان MAC، القيمة 0 في هذا البت تعني أن العنوان «عالمي» أعطاه المصنّع. وفي معرّف الـ Interface بصيغة EUI-64 المعدّلة عُكس المعنى عمداً، حتى تصبح المعرّفات اليدوية البسيطة مثل `::1` و`::2` ذات قيمة 0 في هذا البت، فتُعدّ «محلية» دون الحاجة إلى كتابة أرقام طويلة.

أين تُستخدم EUI-64؟

- على Cisco Router بالأمر `ipv6 address <بادئة>/64 eui-64`.
- في **عنوان الربط المحلي التلقائي** على الـ Interfaces في IOS: معرّف الـ Interface فيه يُشتق بالطريقة نفسها.
- في **SLAAC** على بعض الأجهزة والأنظمة القديمة. أما Windows وmacOS وتوزيعات Linux الحديثة فتستخدم غالباً معرّفات عشوائية أو «مستقرة خاصة» بدلاً من EUI-64، لأن EUI-64 يكشف عنوان MAC ويسمح بتتبع الجهاز وهو يتنقل بين الشبكات.

#### مثال عملي

**الاشتقاق يدوياً** لـ Interface عنوان MAC الخاص بها `0c1a.2b3c.4d5e` والـ Prefix `2001:db8:acad:10::/64` (النتيجة تحقق منها برنامج Python):

| الخطوة | النتيجة |
|---|---|
| عنوان MAC | `0c1a.2b3c.4d5e` |
| تقسيم وإدخال `FFFE` | `0c1a:2bff:fe3c:4d5e` |
| البايت الأول `0c` = `0000 1100`، قلب البت السابع | `0000 1110` = `0e` |
| معرّف الـ Interface | `0e1a:2bff:fe3c:4d5e` |
| العنوان الكامل مختصراً | `2001:db8:acad:10:e1a:2bff:fe3c:4d5e` |
| عنوان الربط المحلي | `fe80::e1a:2bff:fe3c:4d5e` |

**على الـ Router:**

```text
R1(config)# interface GigabitEthernet0/0/1
R1(config-if)# ipv6 address 2001:db8:acad:10::/64 eui-64
R1(config-if)# end
R1# show interfaces GigabitEthernet0/0/1 | include address
  Hardware is ISR4331-3x1GE, address is 0c1a.2b3c.4d5e (bia 0c1a.2b3c.4d5e)
R1# show ipv6 interface GigabitEthernet0/0/1 | include EUI|link-local
  IPv6 is enabled, link-local address is FE80::E1A:2BFF:FE3C:4D5E
    2001:DB8:ACAD:10:E1A:2BFF:FE3C:4D5E, subnet is 2001:DB8:ACAD:10::/64 [EUI]
```

المخرجات تمثيلية. لاحظ العلامة `[EUI]`، ولاحظ أن الصفر البادئ في `0e1a` اختفى عند الاختصار فصار `e1a`.

**حالة عكسية:** عنوان MAC `0200.5e10.0001` بايته الأول `02` = `0000 0010`، والبت السابع فيه 1، فيصبح 0 ويكون البايت `00`. معرّف الـ Interface `0000:5eff:fe10:0001`، والعنوان مع الـ Prefix `2001:db8:acad:20::/64` هو `2001:db8:acad:20:0:5eff:fe10:1`.

#### الأخطاء الشائعة

- **قلب البت الأول أو الأخير بدلاً من السابع.** العد يبدأ من اليسار في البايت الأول: البت السابع قيمته 2.
- **إدخال `FFFE` في المكان الخطأ** أو كتابة `FFEE`.
- **نسيان قلب البت أصلاً**، فيُكتب `0c1a:2bff:...` بدلاً من `0e1a:2bff:...`.
- **ظن أن EUI-64 تعمل مع أي Prefix.** الطريقة مصممة لـ Prefix `/64` لأنها تولد 64 بتاً كاملة.
- **توقع رؤية عنوان EUI-64 على كل حاسوب حديث.** الأنظمة الحديثة تستخدم في الغالب معرّفات خاصة لا تكشف MAC.

#### استكشاف الأعطال

1. خذ عنوان MAC من `show interfaces <if>` وليس من ملصق الجهاز؛ بعض الـ Interfaces الفرعية أو الافتراضية تستخدم عنواناً مختلفاً.
2. احسب المعرّف يدوياً وقارنه بما يظهر في `show ipv6 interface <if>`؛ اختلافهما يعني أن العنوان أُعدّ يدوياً أو بطريقة أخرى.
3. إذا ظهر عنوان EUI-64 مكرراً `[DUP]`، فابحث عن جهازين يحملان عنوان MAC نفسه، مثل آلتين افتراضيتين مستنسختين.
4. إذا كانت سياسة المؤسسة تمنع كشف MAC، فاستبدل EUI-64 بعنوان ثابت، وتحقق على الأجهزة الطرفية من إعدادات الخصوصية.
5. تذكّر أن تغيير بطاقة الشبكة يغيّر عنوان EUI-64، فيجب تحديث أي سجل DNS أو قاعدة ACL تعتمد عليه.

#### نقاط مهمة للامتحان

- خطوات EUI-64 المعدّلة: تقسيم MAC، إدخال `FFFE` في المنتصف، قلب البت السابع (U/L) من البايت الأول.
- قلب البت السابع يعني إضافة 2 إلى البايت الأول أو طرح 2 منه: `00`↔`02`، و`0c`↔`0e`، و`a8`↔`aa`.
- الأمر في IOS هو `ipv6 address <بادئة>/64 eui-64`، والعلامة في المخرجات `[EUI]`.
- عنوان الربط المحلي التلقائي على IOS يستخدم معرّف EUI-64 نفسه.
- الأنظمة الحديثة تفضّل معرّفات عشوائية للخصوصية بدلاً من EUI-64.

#### أسئلة مراجعة

1. ما معرّف الـ Interface بصيغة EUI-64 المعدّلة لعنوان MAC `a8b1.d4c2.7e09`؟
   <details><summary>الإجابة</summary>`a8` = `1010 1000`، وقلب البت السابع يعطي `1010 1010` = `aa`، فالمعرّف `aab1:d4ff:fec2:7e09`.</details>
2. لماذا تتجنب أنظمة التشغيل الحديثة EUI-64 في SLAAC؟
   <details><summary>الإجابة</summary>لأن المعرّف يحمل عنوان MAC الثابت، فيمكن تتبع الجهاز عبر الشبكات المختلفة، لذلك تستخدم معرّفات عشوائية أو خاصة.</details>
3. ما القيمة التي تُدرج في منتصف عنوان MAC، وما طول الناتج؟
   <details><summary>الإجابة</summary>`FFFE`، والناتج 64 بتاً.</details>
4. لديك عنوان MAC هو `0050.7966.6801` والـ Prefix `2001:db8:acad:10::/64`. ما العنوان الناتج بـ EUI-64؟
   <details><summary>الإجابة</summary>`00` يصبح `02`، فالمعرّف `0250:79ff:fe66:6801` والعنوان `2001:db8:acad:10:250:79ff:fe66:6801`.</details>
5. ما معنى أن يكون البت السابع في البايت الأول من MAC يساوي 1؟
   <details><summary>الإجابة</summary>أن العنوان مُدار محلياً (Locally administered) وليس العنوان العالمي الذي أعطاه المصنّع.</details>

#### اللابات وبنك الأسئلة

- [Lab 04-01: العناونة المزدوجة IPv4/IPv6 مع SLAAC وEUI-64](../../../ccna/04-ipv4-and-ipv6-addressing/labs/ccna-lab-04-01-dual-stack-addressing/README.md) — المستوى الأساسي.
- [Lab 04-05: اشتقاق EUI-64 وخدمة Anycast موجهة](../../../ccna/04-ipv4-and-ipv6-addressing/labs/ccna-lab-04-05-eui64-derivation-anycast-ospfv3/README.md) — المستوى المتوسط.
- [Lab 04-06: تحليل أنواع عناوين IPv6 وأعطالها](../../../ccna/04-ipv4-and-ipv6-addressing/labs/ccna-lab-04-06-ipv6-multicast-anycast-eui64-faults/README.md) — المستوى المتقدم.
- [بنك أسئلة الموضوع 1.9.d](../../../questions/ccna-200-301-v1.1/1.9.d.yaml) — 20 سؤالاً، ويمكن حلها في [محاكي الامتحانات](../../../exam/index.html) من «اختبار موضوع».
- [وحدة CCNA 04: عناوين IPv4 وIPv6](../../../ccna/04-ipv4-and-ipv6-addressing/README.md) للشرح الكامل بالإنجليزية.

<a id="topic-1.10"></a>
### 1.10 — التحقق من إعدادات IP على أنظمة تشغيل العملاء (Verify IP parameters for Client OS (Windows, Mac OS, Linux))

#### الشرح

كثير من أعطال الشبكة تبدأ وتنتهي عند الجهاز الطرفي: عنوان خاطئ، أو Mask مختلف عن الـ Mask المضبوط على الـ Router، أو Default Gateway غير صحيح، أو DNS Server لا يرد. لذلك يطلب الامتحان أن تعرف كيف تقرأ إعدادات IP على أنظمة التشغيل الثلاثة الشائعة: **Windows** و**macOS** و**Linux**. المطلوب ليس حفظ كل الأوامر، بل معرفة **المعاملات الأربعة الأساسية** وأين تجدها في كل نظام:

| المعامل | معناه | ما الذي يتعطل إذا كان خاطئاً |
|---|---|---|
| عنوان IP | هوية الجهاز على الشبكة | لا يصل الجهاز إلى أي شيء، أو يتعارض مع جهاز آخر |
| الـ Subnet Mask أو الـ Prefix | يحدد أي العناوين محلية | يظن الجهاز أن جهازاً بعيداً محلي أو العكس |
| الـ Default gateway | الـ Router الذي يُرسل إليه كل ما ليس محلياً | يعمل الاتصال داخل الشبكة فقط ويفشل نحو الخارج |
| DNS Servers | تترجم الأسماء إلى عناوين | يعمل `ping` بالعنوان ويفشل بالاسم |

وإلى جانبها معلومات مساعدة مهمة: **عنوان MAC** (العنوان الفيزيائي)، وهل الإعداد **يدوي (Static)** أم من **DHCP**، وعنوان DHCP Server ومدة الإيجار (Lease)، وعناوين IPv6 بأنواعها: عنوان الربط المحلي، والعنوان العالمي، وربما عنوان مؤقت (Temporary) للخصوصية.

**في Windows** الأداة الأساسية هي `ipconfig`. بدون خيارات تعرض العنوان والـ Mask والـ Gateway فقط، ومع `/all` تعرض كل شيء بما فيه MAC وDHCP وDNS. ومن الأوامر المفيدة: `ipconfig /release` و`ipconfig /renew` لتجديد عنوان DHCP، و`ipconfig /flushdns` لمسح ذاكرة DNS المؤقتة، و`route print` للـ Routing Table، و`arp -a` لجدول ARP. وفي PowerShell يعرض `Get-NetIPConfiguration` ملخصاً مرتباً.

**في macOS** يعرض `ifconfig en0` العنوان والـ Mask، لكن الـ Mask يظهر بالصيغة الست عشرية مثل `0xffffff00` التي تساوي `255.255.255.0`. ويعرض `networksetup -getinfo Wi-Fi` ملخصاً يشمل العنوان والـ Mask والـ Router، و`netstat -rn` الـ Routing Table وفيه سطر `default`، و`scutil --dns` يعرض الـ DNS Servers. كما يتوفر الإعداد الرسومي في System Settings ثم Network ثم Details.

**في Linux** الأداة الحديثة هي `ip` من حزمة iproute2، ومنها `ip address` (أو `ip -br address` للعرض المختصر) للعناوين، و`ip route` للمسارات والـ Default Gateway، و`ip -6 route` لمسارات IPv6، و`ip neigh` للـ Neighbor Table. أما DNS فيظهر في `resolvectl status` على الأنظمة التي تستخدم systemd-resolved، أو في الملف `/etc/resolv.conf`. الأمر القديم `ifconfig` قد لا يكون مثبتاً على التوزيعات الحديثة.

ومهما كان النظام، فالأوامر العامة واحدة تقريباً: `ping` لاختبار الوصول، و`nslookup` لاختبار DNS، وأداة تتبع المسار التي تسمى `tracert` في Windows و`traceroute` في macOS وLinux.

#### مثال عملي

ثلاثة أجهزة على الشبكة نفسها `10.0.10.0/24` وبوابتها `10.0.10.1` والـ DNS Server الداخلي `10.0.10.5`. المخرجات التالية تمثيلية ومختصرة.

**Windows:**

```text
C:\> ipconfig /all
Ethernet adapter Ethernet:
   Physical Address. . . . . . . . . : 0C-1A-2B-3C-4D-60
   DHCP Enabled. . . . . . . . . . . : Yes
   IPv6 Address. . . . . . . . . . . : 2001:db8:acad:10::a1(Preferred)
   Link-local IPv6 Address . . . . . : fe80::5d2c:1a7b:93e4:2f10%12(Preferred)
   IPv4 Address. . . . . . . . . . . : 10.0.10.21(Preferred)
   Subnet Mask . . . . . . . . . . . : 255.255.255.0
   Default Gateway . . . . . . . . . : fe80::1%12
                                       10.0.10.1
   DHCP Server . . . . . . . . . . . : 10.0.10.1
   DNS Servers . . . . . . . . . . . : 10.0.10.5
```

**macOS:**

```text
% ifconfig en0 | grep inet
	inet6 fe80::1c8a:93d2:5b47:e061%en0 prefixlen 64 secured scopeid 0x6
	inet 10.0.10.23 netmask 0xffffff00 broadcast 10.0.10.255
% netstat -rn -f inet | grep default
default            10.0.10.1          UGScg                 en0
% scutil --dns | grep nameserver
  nameserver[0] : 10.0.10.5
```

**Linux:**

```text
$ ip -br address show eth0
eth0             UP             10.0.10.22/24 2001:db8:acad:10::b2/64 fe80::4a5b:6cff:fe7d:8e9f/64
$ ip route
default via 10.0.10.1 dev eth0 proto dhcp src 10.0.10.22 metric 100
10.0.10.0/24 dev eth0 proto kernel scope link src 10.0.10.22
$ ip -6 route show default
default via fe80::1 dev eth0 proto ra metric 100
```

**القراءة:** الأجهزة الثلاثة في الشبكة نفسها لأن `10.0.10.21` و`.22` و`.23` كلها ضمن `10.0.10.0/24`، والـ Mask `0xffffff00` في macOS هو نفسه `/24`. الـ Gateway لـ IPv4 هو `10.0.10.1`، ولـ IPv6 هو عنوان الربط المحلي `fe80::1` الذي تعلمته الأجهزة من إعلانات الـ Router. ولاحظ الرمز `%12` في Windows و`%en0` في macOS: هو **معرّف النطاق (Zone ID)** الذي يحدد الـ Interface لعنوان الربط المحلي.

#### الأخطاء الشائعة

- **قراءة `ipconfig` بدون `/all` والحكم على DNS**؛ DNS Servers لا تظهر إلا مع `/all`.
- **سوء فهم الـ Mask الست عشري في macOS**؛ `0xffffff00` = `/24` و`0xffffff80` = `/25`.
- **تجاهل عنوان `169.254.x.x`** في Windows أو macOS؛ يعني أن DHCP فشل.
- **إغفال IPv6**: قد يكون الجهاز يستخدم IPv6 فعلاً، ويكون العطل في IPv6 Gateway لا في IPv4.
- **الاعتماد على `ifconfig` في Linux الحديث** بينما الأداة المعتمدة `ip`.
- **الخلط بين مشكلة DNS ومشكلة اتصال**: إذا نجح `ping 10.0.10.5` وفشل `ping server.lab.local` فالخلل في الأسماء لا في الشبكة.

#### استكشاف الأعطال

1. اعرض الإعدادات كاملة: `ipconfig /all` أو `ifconfig` مع `networksetup` أو `ip address` و`ip route`.
2. تحقق من العنوان: هل هو في الشبكة الصحيحة؟ هل هو `169.254.x.x`؟
3. قارن الـ Mask مع الـ Mask المضبوط على الـ Interface في الـ Router؛ الاختلاف يسبب وصولاً جزئياً محيراً.
4. اختبر الـ Gateway بـ `ping`؛ إن فشل فالمشكلة محلية: Cable أو VLAN أو عنوان.
5. اختبر عنواناً بعيداً بالرقم ثم بالاسم، ثم `nslookup` لعزل DNS.
6. استخدم `tracert` أو `traceroute` لتحديد آخر Hop تصل إليه الـ Packets.
7. إذا كان الإعداد من DHCP فجرّب `ipconfig /release` ثم `/renew` في Windows، وراقب هل يصل رد من الـ Server.

#### نقاط مهمة للامتحان

- المعاملات الأساسية للـ Client: العنوان، والـ Mask، والـ Default Gateway، وDNS Servers.
- في Windows الأمر `ipconfig /all` (MAC وDHCP وDNS)، و`/release` و`/renew` و`/flushdns`.
- في macOS الأمر `ifconfig` ويعرض الـ Mask بالست عشري، و`networksetup -getinfo`، و`netstat -rn`، و`scutil --dns`.
- في Linux الأوامر `ip address` و`ip route` و`ip -6 route`، وDNS في `resolvectl` أو `/etc/resolv.conf`.
- الـ IPv6 Gateway على الـ Client هو عادةً عنوان ربط محلي للـ Router، ويظهر معه معرّف الـ Interface بعد `%`.
- تتبع المسار: `tracert` في Windows و`traceroute` في macOS وLinux.

#### أسئلة مراجعة

1. ما الأمر الذي يعرض DNS Servers وعنوان MAC في Windows؟
   <details><summary>الإجابة</summary>`ipconfig /all`.</details>
2. في macOS ظهر `netmask 0xffffffe0`. ما الـ Prefix المقابل؟
   <details><summary>الإجابة</summary>`0xe0` = 224، فالـ Mask `255.255.255.224` والـ Prefix `/27`.</details>
3. أين تجد الـ Default Gateway في Linux؟
   <details><summary>الإجابة</summary>في مخرجات `ip route`، في السطر الذي يبدأ بـ `default via`.</details>
4. جهاز يصل إلى الـ Servers في الشبكة بالعنوان ولا يصل إليها بالاسم. ما الذي تفحصه أولاً؟
   <details><summary>الإجابة</summary>إعدادات DNS على الجهاز (`ipconfig /all` أو `scutil --dns` أو `resolvectl`) ثم اختبار `nslookup`.</details>
5. ماذا يعني `%12` في `fe80::1%12`؟
   <details><summary>الإجابة</summary>معرّف النطاق (Zone ID)، أي رقم الـ Interface التي يقع عليها عنوان الربط المحلي هذا.</details>
6. جهاز Windows عنوانه `10.0.10.30` وقناعه `255.255.0.0` بينما الـ Router يستخدم `/24`. ما الأثر؟
   <details><summary>الإجابة</summary>يظن الجهاز أن عناوين `10.0.x.x` كلها محلية، فيرسل طلبات ARP مباشرة نحوها بدلاً من إرسالها إلى الـ Gateway. إذا كان Proxy ARP معطلاً على الـ Interface في الـ Router فيفشل الوصول إلى الشبكات الأخرى ضمن هذا المدى؛ أما إذا كان مفعّلاً (وهو الافتراضي على الـ Interfaces في IOS) فقد يرد الـ Router نيابةً عنها فيعمل الاتصال رغم الخطأ، فيبقى الخلل مخفياً. في الحالتين يجب تصحيح الـ Mask إلى `/24`.</details>

#### اللابات وبنك الأسئلة

- [Lab 01-01: شبكة مكتب صغير مع CDP وLLDP](../../../ccna/01-network-fundamentals/labs/ccna-lab-01-01-small-office-network/README.md) — المستوى الأساسي.
- [Lab 02-01: تحليل الـ Encapsulation ومسار الـ Packet](../../../ccna/02-osi-and-tcpip-models/labs/ccna-lab-02-01-encapsulation-analysis/README.md) — المستوى الأساسي.
- [Lab 04-01: العناونة المزدوجة IPv4/IPv6 مع SLAAC وEUI-64](../../../ccna/04-ipv4-and-ipv6-addressing/labs/ccna-lab-04-01-dual-stack-addressing/README.md) — المستوى الأساسي.
- [Lab 12-01: DHCP Server والوسيط وDNS وNAT وNTP](../../../ccna/12-ip-services-dhcp-dns-nat-ntp/labs/ccna-lab-12-01-dhcp-dns-nat-ntp/README.md) — المستوى الأساسي.
- [Lab 01-02: فرع بشبكتين وDNS محلي](../../../ccna/01-network-fundamentals/labs/ccna-lab-01-02-branch-two-subnets-dns/README.md) — المستوى المتوسط.
- [Lab 04-02: خطة IPv6 مع DHCPv6 والـ Static Routes](../../../ccna/04-ipv4-and-ipv6-addressing/labs/ccna-lab-04-02-ipv6-dhcpv6-static-routing/README.md) — المستوى المتوسط.
- [Lab 01-03: تشخيص مكتب سيئ التوصيل والعناونة](../../../ccna/01-network-fundamentals/labs/ccna-lab-01-03-office-fault-diagnosis/README.md) — المستوى المتقدم.
- [Lab 04-03: استكشاف أعطال المكدس المزدوج](../../../ccna/04-ipv4-and-ipv6-addressing/labs/ccna-lab-04-03-dual-stack-troubleshooting/README.md) — المستوى المتقدم.
- [Lab 12-03: البحث عن أعطال خدمات IP](../../../ccna/12-ip-services-dhcp-dns-nat-ntp/labs/ccna-lab-12-03-ip-services-troubleshooting/README.md) — المستوى المتقدم.
- [بنك أسئلة الموضوع 1.10](../../../questions/ccna-200-301-v1.1/1.10.yaml) — 21 سؤالاً، ويمكن حلها في [محاكي الامتحانات](../../../exam/index.html) من «اختبار موضوع».
- [وحدة CCNA 01: أساسيات الشبكات](../../../ccna/01-network-fundamentals/README.md) و[وحدة CCNA 04: عناوين IPv4 وIPv6](../../../ccna/04-ipv4-and-ipv6-addressing/README.md) للشرح الكامل بالإنجليزية.

<a id="topic-1.11.a"></a>
### 1.11.a — قنوات Wi-Fi غير المتداخلة (Nonoverlapping Wi-Fi channels)

#### الشرح

الشبكة اللاسلكية تستخدم وسطاً مشتركاً هو الهواء. كل الأجهزة التي تعمل على **القناة (Channel)** نفسها في المكان نفسه تتشارك الوقت: لا يرسل إلا جهاز واحد في كل لحظة، ويستخدم Wi-Fi لذلك آلية **تجنب التصادم (CSMA/CA)**. لذلك فإن اختيار القنوات هو أهم قرار في تصميم الشبكة اللاسلكية، والهدف أن تعمل الـ Access Points المتجاورة على قنوات **لا تتداخل** تردداتها.

نميّز نوعين من التداخل:

- **تداخل القناة المشتركة (Co-Channel Interference – CCI):** نقطتا وصول متجاورتان على القناة نفسها. هما «تتأدبان» وتنتظر كل منهما الأخرى، فتنقسم السعة بينهما.
- **تداخل القنوات المتجاورة (Adjacent-Channel Interference – ACI):** نقطتان على قناتين متداخلتين جزئياً مثل 1 و3. هذا أسوأ، لأن كل واحدة ترى إشارة الأخرى ضوضاءً تفسد الـ Frames ولا تستطيع التنسيق معها.

**نطاق 2.4 GHz:** يمتد تقريباً من 2.400 إلى 2.4835 GHz، وقنواته مرقمة من 1 إلى 13 في معظم الدول (ومن 1 إلى 11 في الولايات المتحدة)، والقناة 14 خاصة باليابان ومعيار 802.11b فقط. المسافة بين مراكز القنوات **5 MHz** فقط، بينما عرض الإشارة حوالي **22 MHz** في 802.11b و**20 MHz** في المعايير الأحدث. معنى ذلك أن كل قناة تتداخل مع جاراتها، ولكي تحصل على قنوات مستقلة يجب أن تبتعد بخمس قنوات على الأقل (25 MHz). لذلك فالجواب المعتمد في الامتحان: **القنوات غير المتداخلة في 2.4 GHz هي 1 و6 و11**، وهي ثلاث قنوات فقط.

**نطاق 5 GHz:** القنوات فيه مرقمة بحيث تكون القنوات المستخدمة (36، 40، 44…) بعرض 20 MHz دون تداخل أصلاً. يحتوي على عدد كبير من القنوات، حوالي 25 قناة غير متداخلة بعرض 20 MHz في الولايات المتحدة (36–48 و52–64 و100–144 و149–165)، ويختلف العدد حسب البلد وحسب ما يسمح به التنظيم وما يدعمه الجهاز من قنوات DFS، لذلك تجد في المراجع أرقاماً مثل 23 أو 24 أو 25. بعض هذه القنوات تتطلب **اختيار التردد الديناميكي (DFS)**: يجب على الـ Access Point أن يراقب وجود رادار، وإذا اكتشفه يترك القناة فوراً.

**نطاق 6 GHz** (Wi-Fi 6E وWi-Fi 7): يضيف حتى 59 قناة بعرض 20 MHz حيث يسمح التنظيم بذلك، ولا تعمل عليه إلا الأجهزة الحديثة.

**دمج القنوات (Channel bonding):** المعايير 802.11n وما بعدها تسمح بدمج قنوات متجاورة لعرض 40 أو 80 أو 160 MHz. هذا يرفع السرعة القصوى لكنه يقلل عدد القنوات غير المتداخلة. في 2.4 GHz لا يُنصح أبداً بعرض 40 MHz لأنه يستهلك معظم النطاق.

| عرض القناة في 5 GHz | عدد القنوات غير المتداخلة تقريباً (الولايات المتحدة) |
|---|---|
| 20 MHz | 25 |
| 40 MHz | 12 |
| 80 MHz | 6 |
| 160 MHz | 2 |

#### مثال عملي

**حساب الترددات:** مركز القناة n في نطاق 2.4 GHz (للقنوات 1 إلى 13) = 2407 + 5 × n ميغاهرتز. تحقق منها برنامج Python:

| القناة | مركز التردد | المدى التقريبي بعرض 22 MHz |
|---|---|---|
| 1 | 2412 MHz | 2401 – 2423 |
| 6 | 2437 MHz | 2426 – 2448 |
| 11 | 2462 MHz | 2451 – 2473 |

المسافة بين كل مركزين 25 MHz، فلا تتلاقى الحواف. أما القناتان 1 و3 فبينهما 10 MHz فقط، فتتداخلان بشدة.

**خطة قنوات لطابق فيه ستة Access Points** مرتبة في صفين، بحيث لا تجاور نقطةٌ أخرى على القناة نفسها:

```mermaid
flowchart LR
    A1["AP1 - ch 1"] --- A2["AP2 - ch 6"] --- A3["AP3 - ch 11"]
    B1["AP4 - ch 11"] --- B2["AP5 - ch 1"] --- B3["AP6 - ch 6"]
    A1 --- B1
    A2 --- B2
    A3 --- B3
```

وفي 5 GHz تأخذ النقاط نفسها قنوات مثل 36 و52 و100 و149 بعرض 20 أو 40 MHz، مع ترك الإدارة التلقائية للترددات (RRM) في الـ Controller تتولى التعديل عند ظهور رادار أو تداخل.

#### الأخطاء الشائعة

- **استخدام القنوات 1 و3 و5** ظناً أنها «متباعدة»؛ كلها متداخلة.
- **تفعيل 40 MHz في 2.4 GHz** في مبنى فيه أكثر من Access Point.
- **ترك كل النقاط على القناة نفسها** بالإعداد الافتراضي، فيتحول المبنى كله إلى Collision Domain واحد.
- **رفع قدرة الإرسال إلى الحد الأقصى** لحل ضعف التغطية، فيزيد تداخل القناة المشتركة.
- **نسيان DFS**: عند اكتشاف رادار تنتقل النقطة إلى قناة أخرى، وقد يلاحظ المستخدم انقطاعاً قصيراً.

#### استكشاف الأعطال

1. إذا كانت السرعة ضعيفة رغم قوة الإشارة، فاشتبه في التداخل وافحص قنوات النقاط المجاورة.
2. استخدم أداة مسح (Site survey) أو أداة على الحاسوب مثل `netsh wlan show networks mode=bssid` في Windows لرؤية القنوات المستخدمة حولك.
3. ابحث عن Access Points تعمل على القنوات 2 أو 3 أو 4 أو 7 أو 8 أو 9 أو 10 في 2.4 GHz؛ هذه علامة تداخل جزئي.
4. على الـ Controller افحص سجلات DFS إذا كانت النقاط تغيّر قنواتها فجأة في 5 GHz.
5. قلّل عرض القناة في 5 GHz إذا كانت النقاط كثيرة ومتقاربة.

#### نقاط مهمة للامتحان

- القنوات غير المتداخلة في 2.4 GHz: **1 و6 و11**.
- المسافة بين مراكز قنوات 2.4 GHz هي 5 MHz، وعرض الإشارة 20 إلى 22 MHz.
- 5 GHz فيه قنوات غير متداخلة أكثر بكثير (حوالي 25 بعرض 20 MHz)، وبعضها يتطلب DFS بسبب الرادار.
- دمج القنوات يزيد السرعة ويقلل عدد القنوات المستقلة.
- تداخل القناة المشتركة يقسم السعة، وتداخل القنوات المتجاورة يفسد الـ Frames.

#### أسئلة مراجعة

1. لماذا لا تكون القناتان 1 و2 غير متداخلتين في 2.4 GHz؟
   <details><summary>الإجابة</summary>لأن بين مركزيهما 5 MHz فقط، بينما عرض كل قناة حوالي 20 إلى 22 MHz، فتتداخل تردداتهما بشدة.</details>
2. ما مركز التردد للقناة 6؟
   <details><summary>الإجابة</summary>2407 + 5 × 6 = 2437 MHz.</details>
3. ماذا يفعل Access Point يعمل على قناة DFS عند اكتشاف رادار؟
   <details><summary>الإجابة</summary>يترك القناة وينتقل إلى قناة أخرى، ولا يعود إليها إلا بعد مدة يحددها التنظيم.</details>
4. ما الفرق بين CCI وACI؟
   <details><summary>الإجابة</summary>CCI بين نقاط على القناة نفسها فتتقاسم الوقت، وACI بين نقاط على قنوات متداخلة جزئياً فتسبب ضوضاء وأخطاء.</details>
5. لماذا لا يُنصح بعرض 40 MHz في 2.4 GHz؟
   <details><summary>الإجابة</summary>لأن القناة الواحدة تستهلك معظم النطاق، فلا تبقى قنوات مستقلة للنقاط المجاورة.</details>
6. كم قناة غير متداخلة بعرض 80 MHz تقريباً في 5 GHz في الولايات المتحدة؟
   <details><summary>الإجابة</summary>ست قنوات تقريباً.</details>

#### اللابات وبنك الأسئلة

- [Lab 11-04: حسابات RF وخطة قنوات 2.4 GHz](../../../ccna/11-wireless-networking/labs/ccna-lab-11-04-rf-math-24ghz-channel-plan/README.md) — المستوى الأساسي.
- [Lab 11-05: خطة قنوات 5 GHz مع DFS ومسح RF](../../../ccna/11-wireless-networking/labs/ccna-lab-11-05-5ghz-channel-plan-rf-survey/README.md) — المستوى المتوسط.
- [Lab 11-06: استكشاف أعطال RF وWPA2-PSK](../../../ccna/11-wireless-networking/labs/ccna-lab-11-06-rf-wlan-troubleshooting-wpa2-psk/README.md) — المستوى المتقدم.
- [بنك أسئلة الموضوع 1.11.a](../../../questions/ccna-200-301-v1.1/1.11.a.yaml) — 20 سؤالاً، ويمكن حلها في [محاكي الامتحانات](../../../exam/index.html) من «اختبار موضوع».
- [وحدة CCNA 11: الشبكات اللاسلكية](../../../ccna/11-wireless-networking/README.md) للشرح الكامل بالإنجليزية.

<a id="topic-1.11.b"></a>
### 1.11.b — معرّف مجموعة الخدمة (SSID)

#### الشرح

**معرّف مجموعة الخدمة (Service Set Identifier – SSID)** هو اسم الشبكة اللاسلكية الذي يراه المستخدم في قائمة الشبكات، مثل `CORP` أو `GUEST`. طوله يصل إلى **32 بايتاً**، وهو حساس لحالة الأحرف. لكن لفهمه جيداً يجب أن نعرف المصطلحات المرتبطة به، لأن الامتحان يخلط بينها عمداً:

| المصطلح | المعنى |
|---|---|
| **BSS** (Basic Service Set) | Access Point واحد مع الـ Clients المرتبطين به، وتُسمى منطقة تغطيته BSA |
| **BSSID** | معرّف الـ BSS، وهو عنوان MAC لراديو الـ Access Point لكل SSID، فيختلف من نقطة لأخرى حتى لو كان الاسم واحداً |
| **ESS** (Extended Service Set) | عدة BSS تحمل الـ SSID نفسه ومتصلة بالشبكة السلكية، فيتنقل الـ Client بينها (Roaming) دون تغيير الاسم |
| **IBSS** (Independent BSS) | شبكة مؤقتة (Ad hoc) بين أجهزة دون Access Point |
| **نظام التوزيع (Distribution System – DS)** | الشبكة السلكية التي تربط الـ Access Points ببعضها وببقية الشبكة |

**كيف يُعلَن الـ SSID؟** يرسل الـ Access Point **Beacon frames** دورياً، عادةً كل 102.4 ملي ثانية تقريباً، تحمل الـ SSID والسرعات المدعومة ونوع الأمان. ويستطيع الـ Client أيضاً أن يرسل **طلب استكشاف (Probe request)** فتجيبه النقاط بـ **رد استكشاف (Probe response)**. بعد ذلك تمر عملية الانضمام بخطوات: المصادقة المفتوحة على مستوى 802.11، ثم **الارتباط (Association)**، ثم مرحلة الأمان (مثل الـ Handshake الرباعية في WPA2)، ثم الحصول على عنوان من DHCP.

**الـ Access Point الواحد يمكن أن يبث عدة SSID**، وكل SSID يرتبط عادةً بـ VLAN مختلفة وPolicy أمان مختلفة. في الـ Controller من Cisco، تُعرَّف الشبكة اللاسلكية (WLAN) باسم ملف تعريف ورقم WLAN ID والـ SSID، ثم تُربط بـ Interface أو VLAN. ولكل SSID إضافي كلفة: Frames منارة أكثر على كل قناة، فتقل السعة المتاحة للبيانات. لذلك يوصى بعدد قليل من الشبكات، أربع أو أقل لكل راديو.

**إخفاء الـ SSID** (إيقاف إعلانه في الـ Beacon Frames) **ليس وسيلة أمان**؛ الاسم يظهر في طلبات الاستكشاف وطلبات الارتباط التي يرسلها الـ Clients، ويمكن لأي أداة التقاط أن تراه. الأمان الحقيقي يأتي من التشفير والمصادقة (القسم 1.11.d).

#### مثال عملي

**تصميم شبكات لمكتب:**

| الـ SSID | الأمان | الـ VLAN | الغرض |
|---|---|---|---|
| `CORP` | WPA2/WPA3-Enterprise (802.1X) | 10 | أجهزة الموظفين |
| `IOT` | WPA2-PSK | 40 | الطابعات والأجهزة التي لا تدعم 802.1X |
| `GUEST` | WPA2-PSK أو بوابة ويب (Web Portal) | 30 | الزوار، إنترنت فقط |

**ما يراه الـ Client في Windows** (مخرجات تمثيلية ومختصرة):

```text
C:\> netsh wlan show interfaces
    Name                   : Wi-Fi
    State                  : connected
    SSID                   : CORP
    BSSID                  : 0c:1a:2b:3c:4d:a1
    Radio type             : 802.11ax
    Authentication         : WPA2-Enterprise
    Cipher                 : CCMP
    Channel                : 36
    Signal                 : 88%
```

إذا تنقل الحاسوب إلى غرفة أخرى ستتغير قيمة `BSSID` والقناة، بينما يبقى `SSID` كما هو. هذا هو معنى الـ ESS: اسم واحد، وAccess Points متعددة.

#### الأخطاء الشائعة

- **الخلط بين SSID وBSSID**: الأول اسم الشبكة، والثاني عنوان MAC لراديو الـ Access Point.
- **اعتبار إخفاء الـ SSID حماية.**
- **إنشاء SSID لكل قسم في الشركة**، فتمتلئ القنوات بـ Frames المنارة.
- **ربط الـ SSID بـ VLAN خاطئة**، فيحصل المستخدم على عنوان من شبكة غير شبكته.
- **إعطاء النقاط المتجاورة SSID مختلفاً** للخدمة نفسها، فيضطر المستخدم إلى إعادة الاتصال يدوياً عند التنقل.

#### استكشاف الأعطال

1. إذا لم يظهر الـ SSID، فتحقق أن الـ WLAN مفعّلة على الـ Controller وأن إعلان الاسم مفعّل وأن النقاط مرتبطة بها.
2. إذا ظهر الاسم ولم يتصل الـ Client، فانظر نوع الأمان: هل الـ Client يدعم WPA3 مثلاً؟
3. إذا اتصل ولم يحصل على عنوان، فالمشكلة غالباً في ربط الـ SSID بالـ VLAN أو في DHCP لتلك الـ VLAN.
4. استخدم `netsh wlan show interfaces` في Windows لمعرفة الـ BSSID والقناة التي يرتبط بها الـ Client فعلاً.
5. إذا كان التنقل يقطع الاتصال، فتحقق أن الـ SSID وإعدادات الأمان متطابقة على كل النقاط.

#### نقاط مهمة للامتحان

- الـ SSID اسم الشبكة اللاسلكية وطوله حتى 32 بايتاً.
- BSS = Access Point وعملاؤه، وBSSID = عنوان MAC لراديو النقطة، وESS = عدة BSS بالـ SSID نفسه تسمح بالتنقل، وIBSS = شبكة Ad hoc.
- الـ Access Point الواحد يدعم عدة SSID، وكل SSID يرتبط عادة بـ VLAN.
- إخفاء الـ SSID ليس إجراءً أمنياً.
- الـ Beacon Frames تعلن الـ SSID، وكثرة الشبكات تزيد الحمل على القناة.

#### أسئلة مراجعة

1. ما الفرق بين SSID وBSSID؟
   <details><summary>الإجابة</summary>SSID هو اسم الشبكة الذي قد يتكرر على نقاط كثيرة، وBSSID هو عنوان MAC لراديو الـ Access Point الذي يميز كل BSS.</details>
2. ما المصطلح الذي يصف عدة Access Points تحمل SSID واحداً وتسمح بالتنقل؟
   <details><summary>الإجابة</summary>مجموعة الخدمة الممتدة (ESS).</details>
3. لماذا لا يحمي إخفاء الـ SSID الشبكة؟
   <details><summary>الإجابة</summary>لأن الاسم يُرسل بوضوح في طلبات الاستكشاف والارتباط من الـ Clients، فيمكن التقاطه بسهولة.</details>
4. ما أقصى طول للـ SSID؟
   <details><summary>الإجابة</summary>32 بايتاً.</details>
5. ما السلبية الرئيسية لإنشاء عدد كبير من الـ SSID على Access Point واحد؟
   <details><summary>الإجابة</summary>كل SSID يرسل Frames منارة خاصة به، فيستهلك جزءاً من وقت القناة وتقل السعة المتاحة للبيانات.</details>
6. ما الـ Frame الذي يرسله الـ Access Point دورياً لتعلن عن الشبكة؟
   <details><summary>الإجابة</summary>الـ Beacon Frame.</details>

#### اللابات وبنك الأسئلة

- [Lab 11-01: شبكة لاسلكية بـ Controller مع WPA2/WPA3 و802.1X](../../../ccna/11-wireless-networking/labs/ccna-lab-11-01-wlc-wlan-wpa2-wpa3/README.md) — المستوى الأساسي.
- [Lab 11-02: دمج الـ Controller في شبكة الحرم](../../../ccna/11-wireless-networking/labs/ccna-lab-11-02-campus-wlc-integration/README.md) — المستوى المتوسط.
- [Lab 11-03: استكشاف أعطال الشبكة اللاسلكية](../../../ccna/11-wireless-networking/labs/ccna-lab-11-03-wireless-troubleshooting/README.md) — المستوى المتقدم.
- [بنك أسئلة الموضوع 1.11.b](../../../questions/ccna-200-301-v1.1/1.11.b.yaml) — 20 سؤالاً، ويمكن حلها في [محاكي الامتحانات](../../../exam/index.html) من «اختبار موضوع».
- [وحدة CCNA 11: الشبكات اللاسلكية](../../../ccna/11-wireless-networking/README.md) للشرح الكامل بالإنجليزية.

<a id="topic-1.11.c"></a>
### 1.11.c — الترددات الراديوية (RF)

#### الشرح

Wi-Fi ينقل البيانات بـ **موجات التردد الراديوي (Radio Frequency – RF)**، وفهم سلوكها يفسر معظم مشكلات التغطية والسرعة. الموجة لها ثلاث خصائص أساسية:

- **التردد (Frequency):** عدد الدورات في الثانية ويقاس بالهرتز (Hz). يعمل Wi-Fi في 2.4 GHz و5 GHz و6 GHz.
- **الطول الموجي (Wavelength):** المسافة التي تقطعها الموجة في دورة واحدة، ويساوي سرعة الضوء مقسومة على التردد. في 2.4 GHz حوالي 12.5 سم، وفي 5.5 GHz حوالي 5.5 سم. كلما ارتفع التردد قصر الطول الموجي وضعفت قدرة الموجة على اختراق العوائق.
- **السعة (Amplitude):** قوة الموجة، وتمثل شدة الإشارة.

**وحدات القدرة:** القدرة تقاس بالمللي واط (mW)، لكننا نستخدم في الواقع وحدة لوغاريتمية هي **الديسيبل (dB)**، لأن الإشارة قد تبدأ بـ 100 mW وتصل إلى الـ Client بجزء من مليار من المللي واط. القواعد التي يكفي حفظها:

| التغير | المعنى في القدرة |
|---|---|
| +3 dB | ضعف القدرة تقريباً |
| −3 dB | نصف القدرة تقريباً |
| +10 dB | عشرة أضعاف |
| −10 dB | عُشر القدرة |

- **dBm:** قدرة مطلقة نسبةً إلى 1 mW. إذن 0 dBm = 1 mW، و10 dBm = 10 mW، و20 dBm = 100 mW، و30 dBm = 1 W. والقيم السالبة أقل من 1 mW، وهي ما يستقبله الـ Clients عادة.
- **dBi:** كسب الهوائي (Antenna gain) مقارنة بهوائي نظري يشع بالتساوي في كل الاتجاهات. الهوائي لا يضيف طاقة، بل يركّزها في اتجاه معين.
- **EIRP** (Effective Isotropic Radiated Power): القدرة الفعلية الخارجة من الهوائي = قدرة المرسل − فقد الـ Cable + كسب الهوائي. والجهات التنظيمية تحدد حداً أقصى لهذه القيمة.

**عند الاستقبال** نتحدث عن:

- **RSSI** أو قوة الإشارة المستقبلة بالـ dBm، مثل −65 dBm. القيمة الأقرب إلى الصفر أقوى. للتطبيقات الصوتية يوصى عادة بـ −67 dBm أو أفضل.
- **أرضية الضوضاء (Noise floor):** مستوى الطاقة العشوائية في البيئة، مثل −92 dBm.
- **نسبة الإشارة إلى الضوضاء (SNR)** = RSSI − الضوضاء بالـ dB. كلما ارتفعت، أمكن استخدام تعديل أعلى وسرعة أكبر.

**سلوك الموجة مع العوائق:**

| الظاهرة | ما يحدث | مثال |
|---|---|---|
| الامتصاص (Absorption) | تتحول الطاقة إلى حرارة فتضعف الإشارة | الماء والأجسام البشرية والجدران السميكة |
| الانعكاس (Reflection) | ترتد الموجة عن سطح أملس | المعادن والزجاج المعالج |
| الانكسار (Refraction) | تنحرف الموجة عند عبور وسط مختلف الكثافة | طبقات هواء مختلفة الحرارة |
| التشتت (Scattering) | تتفرق في اتجاهات كثيرة | سطح خشن أو غبار أو أغصان |
| الحيود (Diffraction) | تنحني حول حافة العائق | زاوية مبنى، تاركةً «ظل RF» خلفه |

إضافة إلى ذلك، تفقد الإشارة قوتها بمجرد انتشارها في الفضاء، وهو **فقد المسار في الفضاء الحر (Free Space Path Loss)**: مضاعفة المسافة تزيد الفقد بحوالي 6 dB. والانعكاسات تسبب **تعدد المسارات (Multipath)** حين تصل نسخ من الإشارة في أوقات مختلفة، وقد استفادت منها تقنية MIMO في 802.11n وما بعدها.

#### مثال عملي

**حساب EIRP وSNR** (تحقق منه برنامج Python):

| البند | القيمة |
|---|---|
| قدرة المرسل | 20 dBm (100 mW) |
| فقد الـ Cable | −2 dB |
| كسب الهوائي | +6 dBi |
| **EIRP** | 20 − 2 + 6 = **24 dBm** ≈ 251 mW |
| RSSI عند الـ Client | −65 dBm |
| أرضية الضوضاء | −92 dBm |
| **SNR** | −65 − (−92) = **27 dB** |

لاحظ أن 24 dBm أعلى من 20 dBm بـ 4 dB، أي أكثر من ضعف القدرة بقليل، وهذا يتفق مع قاعدة الـ 3 dB.

**مقارنة نطاقين:** Access Point يخدم القاعة نفسها على 2.4 GHz و5 GHz. سيرى الـ Client البعيد خلف جدار إشارة 5 GHz أضعف، لأن الفقد في الفضاء الحر أعلى عند التردد الأعلى، ولأن الامتصاص أشد. لكن 5 GHz يعطي قنوات أكثر وتداخلاً أقل، لذلك يُصمم عادة لتكون التغطية كافية عليه ويُترك 2.4 GHz للأجهزة القديمة.

#### الأخطاء الشائعة

- **اعتبار −80 dBm أقوى من −60 dBm** لأن الرقم أكبر؛ العكس صحيح.
- **جمع الـ mW بقواعد الـ dB** أو العكس؛ الـ dB تُجمع وتُطرح، والـ mW تُضرب وتُقسم.
- **الظن أن الهوائي يضيف طاقة**؛ هو يعيد توزيعها فقط.
- **تجاهل الضوضاء**: إشارة قوية مع ضوضاء عالية قد تعطي SNR سيئاً.
- **وضع الـ Access Points فوق أسقف معدنية أو خلف خزائن**، فيحدث انعكاس وامتصاص كبيران.

#### استكشاف الأعطال

1. قِس RSSI في مكان الشكوى؛ إن كان أضعف من −70 dBm تقريباً فالمشكلة تغطية.
2. قِس أرضية الضوضاء واحسب SNR؛ إن كان منخفضاً فابحث عن مصادر تداخل مثل أفران الميكروويف أو أجهزة Bluetooth في 2.4 GHz.
3. إن كانت الإشارة قوية والسرعة ضعيفة، فافحص تداخل القنوات (القسم 1.11.a).
4. تحقق من عوائق جديدة: خزائن معدنية أو زجاج عازل أو تغيير في المكان.
5. لا ترفع القدرة إلا بعد التأكد أن الـ Client نفسه يستطيع الرد بقدرة كافية؛ الاتصال يحتاج الاتجاهين.

#### نقاط مهمة للامتحان

- +3 dB ضعف القدرة، و+10 dB عشرة أضعاف، والعكس للقيم السالبة.
- 0 dBm = 1 mW، و20 dBm = 100 mW، و30 dBm = 1 W.
- EIRP = قدرة المرسل − فقد الـ Cable + كسب الهوائي (dBi).
- SNR = RSSI − الضوضاء، وقيمة RSSI الأقرب إلى الصفر أقوى.
- الامتصاص، والانعكاس، والانكسار، والتشتت، والحيود: اعرف مثالاً لكل منها.
- الترددات الأعلى (5 و6 GHz) مداها أقصر واختراقها أضعف، لكن قنواتها أكثر.

#### أسئلة مراجعة

1. مرسل بقدرة 17 dBm. كم مللي واط تقريباً؟
   <details><summary>الإجابة</summary>حوالي 50 mW، لأن 20 dBm = 100 mW، وطرح 3 dB يعني النصف.</details>
2. مرسل 15 dBm، وفقد الـ Cable 3 dB، وكسب الهوائي 5 dBi. ما EIRP؟
   <details><summary>الإجابة</summary>15 − 3 + 5 = 17 dBm.</details>
3. قيمة RSSI تساوي −72 dBm والضوضاء −90 dBm. ما SNR؟
   <details><summary>الإجابة</summary>18 dB.</details>
4. ما الظاهرة التي تحدث عندما يمتص جسم الإنسان جزءاً من الإشارة؟
   <details><summary>الإجابة</summary>الامتصاص (Absorption).</details>
5. أيهما أقوى: −55 dBm أم −75 dBm؟ وبكم مرة تقريباً؟
   <details><summary>الإجابة</summary>−55 dBm أقوى، والفرق 20 dB أي حوالي 100 ضعف.</details>
6. لماذا تكون تغطية 5 GHz أقصر من 2.4 GHz بالقدرة نفسها؟
   <details><summary>الإجابة</summary>لأن فقد المسار يزيد مع ارتفاع التردد، ولأن الموجات الأقصر تُمتص بالعوائق أكثر.</details>

#### اللابات وبنك الأسئلة

- [Lab 11-04: حسابات RF وخطة قنوات 2.4 GHz](../../../ccna/11-wireless-networking/labs/ccna-lab-11-04-rf-math-24ghz-channel-plan/README.md) — المستوى الأساسي.
- [Lab 11-05: خطة قنوات 5 GHz مع DFS ومسح RF](../../../ccna/11-wireless-networking/labs/ccna-lab-11-05-5ghz-channel-plan-rf-survey/README.md) — المستوى المتوسط.
- [Lab 11-06: استكشاف أعطال RF وWPA2-PSK](../../../ccna/11-wireless-networking/labs/ccna-lab-11-06-rf-wlan-troubleshooting-wpa2-psk/README.md) — المستوى المتقدم.
- [بنك أسئلة الموضوع 1.11.c](../../../questions/ccna-200-301-v1.1/1.11.c.yaml) — 20 سؤالاً، ويمكن حلها في [محاكي الامتحانات](../../../exam/index.html) من «اختبار موضوع».
- [وحدة CCNA 11: الشبكات اللاسلكية](../../../ccna/11-wireless-networking/README.md) للشرح الكامل بالإنجليزية.

<a id="topic-1.11.d"></a>
### 1.11.d — التشفير في الشبكات اللاسلكية (Encryption)

#### الشرح

الإشارة اللاسلكية تصل إلى كل من في المدى، داخل المبنى وخارجه، لذلك لا بد من **تشفير (Encryption)** الـ Frames حتى لا يقرأها أحد، ومن **مصادقة (Authentication)** حتى لا ينضم إلى الشبكة إلا المصرّح لهم، ومن **فحص السلامة (Integrity)** حتى لا تُعدَّل الـ Frames. تطورت معايير الأمان عبر أربعة أجيال:

| المعيار | التشفير | فحص السلامة | الحالة |
|---|---|---|---|
| **WEP** | RC4 بمفتاح ثابت 40 أو 104 بت | CRC ضعيف | مكسور تماماً، لا يُستخدم |
| **WPA** | TKIP (مبني على RC4) | MIC | حل مؤقت، مهمل |
| **WPA2** | **AES-CCMP** بمفتاح 128 بت | CBC-MAC ضمن CCMP | الأكثر انتشاراً |
| **WPA3** | AES-GCMP-256 أو AES-CCMP-128 | ضمن GCMP أو CCMP | المعيار الحالي |

**الوضعان: الشخصي والمؤسسي**

- **الوضع الشخصي (Personal):** كل المستخدمين يعرفون **مفتاحاً مشتركاً مسبقاً (Pre-Shared Key – PSK)**. في WPA2-Personal يُشتق المفتاح الرئيسي من كلمة المرور مباشرة، فإذا التقط مهاجم الـ Handshake استطاع تجربة كلمات مرور كثيرة دون اتصال (Offline dictionary attack). أما WPA3-Personal فيستخدم **SAE** (Simultaneous Authentication of Equals) الذي يمنع هذا الهجوم ويوفر **السرية التامة للأمام (Forward secrecy)**، أي أن معرفة كلمة المرور لاحقاً لا تفك الـ Sessions السابقة المسجلة.
- **الوضع المؤسسي (Enterprise):** كل مستخدم يصادق بهويته عبر **802.1X** مع **RADIUS Server**، باستخدام أحد أنواع **EAP** مثل PEAP أو EAP-TLS. الأطراف الثلاثة: **المتقدم (Supplicant)** وهو جهاز الـ Client، و**المصادِق (Authenticator)** وهو الـ Access Point أو الـ Controller، و**الـ Authentication Server** مثل Cisco ISE. ميزته أن لكل مستخدم مفتاحاً مختلفاً، وأن إلغاء حساب موظف لا يتطلب تغيير كلمة مرور الجميع.

**الـ 4-way handshake:** بعد المصادقة، سواء بالمفتاح المشترك أو بـ 802.1X، يملك الـ Client والـ Access Point المفتاح الرئيسي نفسه (PMK) دون أن يُرسل عبر الهواء. تتبادل الأجهزة أربع رسائل EAPoL فيها أرقام عشوائية (Nonces)، ويشتق كل طرف منها **مفتاح الـ Session (PTK)** الذي تُشفَّر به حركة الـ Unicast، ويسلّم الـ Access Point **مفتاح المجموعة (GTK)** للـ Multicast والـ Broadcast.

**حماية الـ Management Frames (PMF – 802.11w):** إلزامية في WPA3، وتمنع هجمات إرسال Frames فك الارتباط (Deauthentication) المزورة.

**وضع الانتقال (Transition mode):** يسمح لشبكة واحدة بقبول WPA2-PSK للأجهزة القديمة وWPA3-SAE للأحدث خلال فترة الترحيل.

#### مثال عملي

**مسار الانضمام إلى شبكة WPA2-Personal:**

```mermaid
sequenceDiagram
    participant C as العميل
    participant AP as نقطة الوصول
    AP->>C: Beacon (SSID، RSN: WPA2، AES-CCMP، PSK)
    C->>AP: Authentication (Open) ثم Association Request
    AP->>C: Association Response
    Note over C,AP: الطرفان يشتقان PMK من كلمة المرور والـ SSID
    AP->>C: EAPoL 1/4 (ANonce)
    C->>AP: EAPoL 2/4 (SNonce + MIC)
    AP->>C: EAPoL 3/4 (GTK مشفر + MIC)
    C->>AP: EAPoL 4/4 (تأكيد)
    Note over C,AP: تبدأ البيانات المشفرة بـ AES-CCMP ثم DHCP
```

**إعداد شبكة WPA2-PSK على Controller من طراز Catalyst 9800** (صيغة IOS XE، تمثيلية):

```text
WLC(config)# wlan IOT 2 IOT
WLC(config-wlan)# no security wpa akm dot1x
WLC(config-wlan)# security wpa akm psk
WLC(config-wlan)# security wpa psk set-key ascii 0 CHANGE_ME_LAB_ONLY
WLC(config-wlan)# no shutdown
```

الشبكة الجديدة على 9800 تبدأ افتراضياً بـ WPA2 وتشفير AES ومصادقة 802.1X، لذلك أُزيلت `dot1x` واستُبدلت بـ `psk`.

#### الأخطاء الشائعة

- **الخلط بين التشفير والمصادقة**: AES وTKIP تشفير، وPSK و802.1X وSAE مصادقة.
- **اختيار WPA2 مع TKIP** ظناً أنه آمن؛ المطلوب AES-CCMP.
- **استخدام كلمة مرور قصيرة مع WPA2-PSK**؛ تُكسر بالقاموس بعد التقاط الـ Handshake.
- **الظن أن 802.1X يعني أن الشبكة بلا تشفير**؛ بل يعطي كل مستخدم مفاتيح مستقلة ويُشفَّر بـ AES كذلك.
- **تفعيل WPA3 فقط** في بيئة فيها أجهزة قديمة لا تدعمه، فلا تتصل.

#### استكشاف الأعطال

1. إذا ظهر الـ SSID وفشل الاتصال فوراً، فتأكد من تطابق نوع الأمان مع قدرات الـ Client.
2. فشل الـ Handshake الرباعية عند الرسالة الثانية غالباً يعني كلمة مرور خاطئة.
3. في الوضع المؤسسي، راجع سجلات RADIUS: هل وصل الطلب؟ هل رُفض بسبب الشهادة أو الحساب؟
4. تحقق أن الـ Controller يستطيع الوصول إلى RADIUS Server وأن السر المشترك متطابق.
5. إذا انقطع عملاء قدامى بعد تفعيل الـ PMF الإلزامي، فاستخدم وضع الانتقال أو الـ PMF الاختياري مؤقتاً.

#### نقاط مهمة للامتحان

- يعتمد WEP على RC4 وهو مكسور.
- يعتمد WPA على TKIP.
- يعتمد WPA2 على AES-CCMP.
- يعتمد WPA3 على SAE للوضع الشخصي، وPMF إلزامي، وAES (CCMP-128 أساساً، وGCMP-256 في وضع Enterprise 192-bit).
- Personal يعني PSK (أو SAE في WPA3)، وEnterprise يعني 802.1X مع RADIUS وEAP.
- أطراف 802.1X هي Supplicant وAuthenticator وAuthentication server.
- الـ Handshake الرباعية تشتق مفتاح الـ Session PTK وتسلّم مفتاح المجموعة GTK.
- WPA3-SAE يقاوم هجمات القاموس دون اتصال ويوفر السرية للأمام.

#### أسئلة مراجعة

1. ما خوارزمية التشفير في WPA2؟
   <details><summary>الإجابة</summary>AES ضمن بروتوكول CCMP.</details>
2. ما الذي يميز SAE في WPA3-Personal عن PSK في WPA2؟
   <details><summary>الإجابة</summary>يقاوم تجربة كلمات المرور دون اتصال بعد التقاط الـ Handshake، ويوفر السرية للأمام.</details>
3. من هو الـ Authenticator في شبكة لاسلكية بـ Controller؟
   <details><summary>الإجابة</summary>الـ Access Point أو الـ Controller، الذي يمرر رسائل EAP بين الـ Client وRADIUS Server.</details>
4. لماذا يُفضّل الوضع المؤسسي في الشركات؟
   <details><summary>الإجابة</summary>لأن لكل مستخدم هوية ومفاتيح مستقلة، ويمكن إلغاء مستخدم دون تغيير مفتاح مشترك للجميع، مع سجلات تبيّن من اتصل.</details>
5. ما وظيفة PMF؟
   <details><summary>الإجابة</summary>حماية الـ Management Frames مثل فك الارتباط من التزوير، وهي إلزامية في WPA3.</details>
6. ما عدد رسائل EAPoL في الـ WPA2 Handshake، وما المفتاح الذي يُستخدم للـ Multicast؟
   <details><summary>الإجابة</summary>أربع رسائل، ومفتاح المجموعة GTK.</details>

#### اللابات وبنك الأسئلة

- [Lab 11-01: شبكة لاسلكية بـ Controller مع WPA2/WPA3 و802.1X](../../../ccna/11-wireless-networking/labs/ccna-lab-11-01-wlc-wlan-wpa2-wpa3/README.md) — المستوى الأساسي.
- [Lab 11-02: دمج الـ Controller في شبكة الحرم](../../../ccna/11-wireless-networking/labs/ccna-lab-11-02-campus-wlc-integration/README.md) — المستوى المتوسط.
- [Lab 11-03: استكشاف أعطال الشبكة اللاسلكية](../../../ccna/11-wireless-networking/labs/ccna-lab-11-03-wireless-troubleshooting/README.md) — المستوى المتقدم.
- [بنك أسئلة الموضوع 1.11.d](../../../questions/ccna-200-301-v1.1/1.11.d.yaml) — 20 سؤالاً، ويمكن حلها في [محاكي الامتحانات](../../../exam/index.html) من «اختبار موضوع».
- [وحدة CCNA 11: الشبكات اللاسلكية](../../../ccna/11-wireless-networking/README.md) للشرح الكامل بالإنجليزية.

<a id="topic-1.12"></a>
### 1.12 — أساسيات الافتراضية: افتراضية الخوادم والحاويات وVRF (Explain virtualization fundamentals (server virtualization, containers, and VRFs))

#### الشرح

**الافتراضية (Virtualization)** هي فصل الخدمة عن الـ Hardware الذي يحملها، بحيث يشترك عدة «أجهزة منطقية» في جهاز مادي واحد وكل منها يظن أنه مستقل. يطلب الامتحان ثلاثة أشكال منها:

**1. افتراضية الـ Servers (Server virtualization):** برنامج اسمه **الـ Hypervisor** يقسم موارد الـ Server المادي (المعالج والذاكرة والتخزين والشبكة) بين عدة **VMs (Virtual Machines)**. كل VM فيها نظام تشغيل كامل خاص بها (Guest OS)، فيمكن أن تعمل آلة Windows بجانب آلة Linux على الـ Server نفسه. للمشرف نوعان:

- **النوع الأول (Type 1 / Bare-metal):** يعمل مباشرة على الـ Hardware، وهو المستخدم في مراكز البيانات، مثل VMware ESXi وMicrosoft Hyper-V وKVM.
- **النوع الثاني (Type 2 / Hosted):** يعمل كبرنامج فوق نظام تشغيل عادي، مثل VirtualBox وVMware Workstation، ويناسب الحواسيب الشخصية والتجارب.

وكيف تتصل الـ VMs بالشبكة؟ داخل المشرف يوجد **Virtual Switch (vSwitch)**. لكل آلة **بطاقة شبكة افتراضية (vNIC)** بعنوان MAC خاص بها، متصلة بـ Port في الـ Virtual Switch، والـ Virtual Switch يتصل بالشبكة المادية عبر بطاقات الـ Server الحقيقية. وبما أن الآلات قد تنتمي إلى VLANs مختلفة، فإن الـ Port في الـ Switch المادي المتصل بالـ Server يُعدّ عادةً **Trunk Port**. ومن مزايا هذا النموذج: استغلال أفضل للـ Hardware، ونقل آلة تعمل من Server إلى آخر، وSnapshots للاسترجاع، وتشغيل آلة جديدة خلال دقائق.

**2. الـ Containers:** الـ Container يحزم التطبيق مع مكتباته وإعداداته فقط، **ويشترك مع غيره في نواة (Kernel) نظام التشغيل على الـ Host**. لا يوجد نظام تشغيل كامل داخل كل Container، لذلك هو أخف بكثير من الـ VM، ويبدأ في ثوانٍ أو أقل، ويمكن تشغيل عدد كبير من الـ Containers على Host واحد. تُشغَّل الـ Containers بـ **محرك Containers (Container engine)** مثل Docker أو containerd، وتُدار على نطاق واسع بمنصات **تنسيق (Orchestration)** مثل Kubernetes. وفي الشبكة، يحصل الـ Container عادة على Interface افتراضية متصلة بـ Bridge داخل الـ Host، ويُترجم عنوانه أو تُنشر الـ Ports الخاصة به للخارج، وتوجد أوضاع أخرى تضعه مباشرة على VLAN. القيد الأساسي: كل الـ Containers على الـ Host يجب أن تتوافق مع نواته، فلا يعمل Container مبني لـ Windows على Linux Host.

**3. التوجيه والـ Forwarding الافتراضي (Virtual Routing and Forwarding – VRF):** هنا الافتراضية داخل الـ Router نفسه. VRF ينشئ **Routing Tables مستقلة تماماً** على جهاز واحد، وكل Interface تُوضع في VRF واحد. الـ Interfaces الموجودة في جداول VRF مختلفة لا ترى بعضها افتراضياً، ويمكن أن **تتكرر العناوين نفسها** في جداول VRF مختلفة دون تعارض. استخدامه دون MPLS يسمى **VRF-Lite**، ويُستخدم لفصل الزبائن عند مزود الخدمة، أو فصل شبكة الإدارة أو الضيوف عن شبكة الإنتاج على الـ Router نفسه.

| المعيار | VM | Container | VRF |
|---|---|---|---|
| ما الذي يُقسَّم | Server كامل | نظام تشغيل واحد | الـ Routing Table في الـ Router |
| نظام تشغيل مستقل | نعم | لا، نواة مشتركة | لا ينطبق |
| الحجم والإقلاع | جيجابايتات، دقائق | ميغابايتات، ثوانٍ | لحظي |
| العزل | قوي، على مستوى الـ Hardware الافتراضي | على مستوى العمليات في النواة | على مستوى التوجيه |
| مثال | ESXi وعليه DNS Servers وWeb Servers | Docker وعليه خدمات ويب صغيرة | زبونان بالعناوين نفسها على Router واحد |

#### مثال عملي

**VRF-Lite لزبونين يستخدمان الشبكة نفسها `10.1.1.0/24`** على Router يعمل بنظام IOS XE:

```text
R1(config)# vrf definition CUST-A
R1(config-vrf)# address-family ipv4
R1(config-vrf-af)# exit-address-family
R1(config-vrf)# exit
R1(config)# vrf definition CUST-B
R1(config-vrf)# address-family ipv4
R1(config-vrf-af)# exit-address-family
R1(config-vrf)# exit
R1(config)# interface GigabitEthernet0/0/1
R1(config-if)# vrf forwarding CUST-A
R1(config-if)# ip address 10.1.1.1 255.255.255.0
R1(config-if)# interface GigabitEthernet0/0/2
R1(config-if)# vrf forwarding CUST-B
R1(config-if)# ip address 10.1.1.1 255.255.255.0
R1(config-if)# end
R1# show ip route vrf CUST-A | begin Gateway
Gateway of last resort is not set

      10.0.0.0/8 is variably subnetted, 2 subnets, 2 masks
C        10.1.1.0/24 is directly connected, GigabitEthernet0/0/1
L        10.1.1.1/32 is directly connected, GigabitEthernet0/0/1
R1# ping vrf CUST-A 10.1.1.10
```

المخرجات تمثيلية. العنوان نفسه `10.1.1.1` موجود على اثنتين من الـ Interfaces دون رسالة تداخل، لأن كل Interface في Routing Table مختلف. والجدول العام `show ip route` لا يعرض أياً من الشبكتين. تنبيه مهم: الأمر `vrf forwarding` **يحذف عنوان الـ IP الموجود على الـ Interface**، فيظهر تنبيه بذلك ويجب إعادة كتابة العنوان بعده.

**مسار Packet داخل Server افتراضي:**

```mermaid
flowchart LR
    VM1["VM1 - vNIC - VLAN 10"] --> VS["vSwitch في المشرف الافتراضي"]
    VM2["VM2 - vNIC - VLAN 20"] --> VS
    VS -- "بطاقة الخادم المادية: Trunk 802.1Q" --> SW["السويتش المادي"]
    SW --> GW["الراوتر أو سويتش الطبقة الثالثة"]
```

إذا أرسلت VM1 إلى VM2، فالـ Packet تخرج إلى الـ Switch المادي ثم إلى الـ Gateway لأن الآلتين في شبكتين مختلفتين، رغم أنهما على الـ Server نفسه.

#### الأخطاء الشائعة

- **الخلط بين الـ VM والـ Container**: الـ Container لا يحتوي نظام تشغيل كاملاً.
- **عكس نوعي المشرف**: Type 1 يعمل على الـ Hardware مباشرة، وType 2 فوق نظام تشغيل.
- **جعل الـ Port المتصل بالـ Server المادي Access Port** بينما الآلات في VLANs متعددة، فتنعزل كل الآلات عدا شبكة واحدة.
- **نسيان إعادة إدخال العنوان** بعد `vrf forwarding`.
- **اختبار `ping` من الجدول العام** نحو عنوان داخل VRF؛ يجب استخدام `ping vrf <اسم>`.
- **الظن أن VRF يفصل حركة الطبقة الثانية**؛ هو يفصل الـ Routing Tables، أما فصل الطبقة الثانية فهو عمل الـ VLAN.

#### استكشاف الأعطال

1. إذا لم تصل VM إلى الشبكة، فتحقق من مجموعة الـ Ports (Port group) والـ VLAN في الـ Virtual Switch، ثم من أن الـ Port المادي يعمل Trunk ويسمح بتلك الـ VLAN.
2. إذا ظهر عنوان MAC لآلة على اثنين من الـ Ports المادية، فقد تكون الآلة نُقلت للتو بين جهازي Server؛ هذا طبيعي مرة واحدة، ومتكرراً يدل على مشكلة.
3. في الـ Containers، تحقق من وضع الشبكة ومن نشر الـ Port (Port publishing) إذا تعذّر الوصول إلى الخدمة من الخارج.
4. على الـ Router يبيّن الأمر `show vrf` أسماء VRF والـ Interfaces المنتمية لكل منها.
5. استخدم `show ip route vrf <اسم>` و`ping vrf <اسم>` و`traceroute vrf <اسم>` للتشخيص داخل كل VRF.

#### نقاط مهمة للامتحان

- الـ Hypervisor Type 1 (ESXi وHyper-V وKVM) على الـ Hardware، وType 2 (VirtualBox وWorkstation) فوق نظام تشغيل.
- الـ VM فيها نظام تشغيل كامل، والـ Container يشترك في نواة الـ Host فهو أخف وأسرع.
- الآلات تتصل عبر vNIC بـ Virtual Switch، والـ Port المادي نحو الـ Server عادة Trunk.
- VRF = Routing Tables مستقلة على جهاز واحد، ويسمح بتكرار العناوين، وVRF-Lite يعني دون MPLS.
- أوامر VRF الأساسية: `vrf definition` و`vrf forwarding` و`show ip route vrf` و`ping vrf`.

#### أسئلة مراجعة

1. ما الفرق الأساسي بين الـ VM والـ Container؟
   <details><summary>الإجابة</summary>الـ VM تحمل نظام تشغيل كاملاً فوق الـ Hypervisor، بينما الـ Container يحمل التطبيق ومكتباته فقط ويشترك في نواة الـ Host.</details>
2. أي نوع من المشرفات يُستخدم عادة في مراكز البيانات، ولماذا؟
   <details><summary>الإجابة</summary>النوع الأول (Bare-metal)، لأنه يعمل مباشرة على الـ Hardware بأداء أعلى وطبقات أقل.</details>
3. لماذا يمكن أن يحمل Router العنوان `10.1.1.1/24` على اثنتين من الـ Interfaces في الوقت نفسه؟
   <details><summary>الإجابة</summary>إذا كانت كل Interface في VRF مختلف، فلكل منهما Routing Table مستقل ولا يحدث تعارض.</details>
4. ما الذي يحدث لعنوان الـ IP الموجود على الـ Interface عند تنفيذ `vrf forwarding` عليها؟
   <details><summary>الإجابة</summary>يُحذف العنوان، ويجب إعادة إعداده بعد وضع الـ Interface في الـ VRF.</details>
5. لديك ESXi Server عليه آلات في VLAN 10 وVLAN 20. كيف يجب إعداد الـ Port في الـ Switch المادي المتصل به؟
   <details><summary>الإجابة</summary>Trunk Port بـ 802.1Q يسمح بالشبكتين 10 و20.</details>
6. ما الأداة التي تدير آلاف الـ Containers على عدة Hosts؟
   <details><summary>الإجابة</summary>منصة تنسيق (Orchestration) مثل Kubernetes.</details>

#### اللابات وبنك الأسئلة

- [Lab 01-05: بيئة افتراضية على Linux Host: Switches افتراضية ونطاقات أسماء وVRF](../../../ccna/01-network-fundamentals/labs/ccna-lab-01-05-linux-host-virtualization-architectures/README.md) — المستوى الأساسي.
- [Lab 01-07: Fabric Spine-Leaf مع Containers وسحابة هجينة](../../../ccna/01-network-fundamentals/labs/ccna-lab-01-07-spine-leaf-containers-hybrid-cloud/README.md) — المستوى المتوسط.
- [Lab 01-08: مجموعة تذاكر أعطال في معمارية المؤسسة](../../../ccna/01-network-fundamentals/labs/ccna-lab-01-08-architecture-ticket-set/README.md) — المستوى المتقدم.
- [بنك أسئلة الموضوع 1.12](../../../questions/ccna-200-301-v1.1/1.12.yaml) — 21 سؤالاً، ويمكن حلها في [محاكي الامتحانات](../../../exam/index.html) من «اختبار موضوع».
- [وحدة CCNA 01: أساسيات الشبكات](../../../ccna/01-network-fundamentals/README.md) للشرح الكامل بالإنجليزية.

<a id="topic-1.13.a"></a>
### 1.13.a — تعلّم عناوين MAC وتقادمها (MAC learning and aging)

#### الشرح

الـ Switch جهاز من الطبقة الثانية يقرر أين يرسل كل Frame بالاعتماد على **جدول عناوين MAC (MAC address table)**، ويسمى أيضاً جدول CAM. لكن الـ Switch لا يأتي وهذا الجدول جاهز، ولا يحتاج إلى أن يكتبه المسؤول؛ إنه **يتعلم (Learn)** العناوين بنفسه، ويحذف القديم منها **بالتقادم (Aging)**.

**التعلم:** عند وصول أي Frame سليم إلى Port، ينظر الـ Switch إلى **عنوان المصدر (Source MAC)** في الـ Frame، لا إلى عنوان الوجهة. المنطق بسيط: إذا جاء Frame من الجهاز `0050.7966.6801` عبر الـ Port Gi1/0/1، فهذا الجهاز يمكن الوصول إليه عبر هذا الـ Port. فيسجل الـ Switch سطراً فيه: الـ VLAN، وعنوان MAC، والـ Port، والنوع `DYNAMIC`. ويحدث هذا لكل Frame، سواء كانت وجهته معروفة أم لا، وسواء كان بثاً عاماً أم لا.

**التحديث والانتقال:** كل Frame جديد من الجهاز نفسه **يعيد ضبط مؤقت التقادم** للسطر. وإذا ظهر العنوان نفسه فجأة على Port آخر في الـ VLAN نفسها، كأن نقل المستخدم حاسوبه إلى مكتب آخر، يحدّث الـ Switch السطر إلى الـ Port الجديد. أما إذا تكرر التنقل بين اثنين من الـ Ports بسرعة، فهذا يسمى **تذبذب عنوان MAC (MAC flapping)**، ويدل غالباً على Loop في الطبقة الثانية أو جهاز متصل باثنين من الـ Ports بطريقة خاطئة، ويسجل IOS رسالة تنبيه.

**التقادم:** لو بقيت كل العناوين في الجدول إلى الأبد لامتلأ الجدول بأجهزة غادرت الشبكة، ولبقيت معلومات قديمة غير صحيحة. لذلك لكل سطر ديناميكي مؤقت، وإذا لم يصل من ذلك العنوان أي Frame خلال **مدة التقادم (Aging time)**، يُحذف السطر. **القيمة الافتراضية في Cisco Catalyst Switches هي 300 ثانية (5 دقائق)**. ويمكن تغييرها عاماً أو لكل VLAN:

| البند | القيمة أو الأمر |
|---|---|
| مدة التقادم الافتراضية | 300 ثانية |
| تغيير المدة | `mac address-table aging-time <ثوان>` أو لـ VLAN معينة بإضافة `vlan <رقم>` |
| عرض المدة | `show mac address-table aging-time` |
| العناوين الثابتة (Static) | لا تتقادم أبداً |
| حذف العناوين الديناميكية يدوياً | `clear mac address-table dynamic` |

لاحظ أن الجهاز الصامت، كطابعة لا ترسل شيئاً لفترة طويلة، سيُحذف عنوانه بعد انتهاء المدة. هذا ليس عطلاً: عند أول Frame موجه إليه سيغمره الـ Switch (القسم 1.13.c)، وعندما يرد الجهاز سيتعلمه الـ Switch من جديد.

#### مثال عملي

**تتبع التعلم خطوة بخطوة:** Switch فارغ الجدول، وثلاثة أجهزة في VLAN 10 هي PC1 على Gi1/0/1، وPC2 على Gi1/0/2، وPC3 على Gi1/0/3.

| الحدث | ما يتعلمه الـ Switch | محتوى الجدول بعده |
|---|---|---|
| PC1 يرسل طلب ARP (Broadcast) | PC1 على Gi1/0/1 | PC1 |
| PC2 يرد على PC1 (أحادي) | PC2 على Gi1/0/2 | PC1 وPC2 |
| PC1 يرسل إلى PC2 | تحديث مؤقت PC1 فقط | PC1 وPC2 |
| PC3 صامت 10 دقائق | لا شيء | PC3 غير موجود |
| PC2 صامت أكثر من 300 ثانية | يُحذف سطر PC2 | PC1 |

**على الـ Switch** (مخرجات تمثيلية):

```text
SW1# show mac address-table dynamic vlan 10
          Mac Address Table
-------------------------------------------

Vlan    Mac Address       Type        Ports
----    -----------       --------    -----
  10    0050.7966.6801    DYNAMIC     Gi1/0/1
  10    0050.7966.6802    DYNAMIC     Gi1/0/2
Total Mac Addresses for this criterion: 2
SW1# show mac address-table aging-time
Global Aging Time:  300
SW1(config)# mac address-table aging-time 600
```

وعند حدوث تذبذب يظهر في السجل سطر مثل:
`%SW_MATM-4-MACFLAP_NOTIF: Host 0050.7966.6801 in vlan 10 is flapping between port Gi1/0/1 and port Gi1/0/24`

#### الأخطاء الشائعة

- **الظن أن الـ Switch يتعلم من عنوان الوجهة**؛ التعلم دائماً من عنوان المصدر.
- **الظن أن الـ Frames الموجهة إلى جهاز تُحدّث مؤقته**؛ الذي يحدّثه هو Frame **يرسله** الجهاز.
- **تقليل مدة التقادم كثيراً**، فيكثر الغمر لأن العناوين تُحذف قبل أن تتكرر حركتها.
- **تجاهل رسائل MAC flapping**؛ غالباً هي أول إشارة إلى Loop.
- **نسيان أن الجدول لكل VLAN**؛ العنوان نفسه قد يظهر في VLAN 10 وVLAN 20 في سطرين مختلفين.

#### استكشاف الأعطال

1. `show mac address-table address <MAC>` لمعرفة الـ Port الذي تعلّم الـ Switch العنوان منه.
2. إذا لم يظهر عنوان جهاز، فاجعله يرسل شيئاً (مثل `ping`) ثم أعد الفحص؛ ربما انتهت مدته فحسب.
3. إذا ظهر عنوان على Trunk Port بدلاً من الـ Port المتوقع، فالجهاز متصل بـ Switch آخر؛ تابع الأثر بـ CDP أو LLDP.
4. راقب رسائل `MACFLAP_NOTIF` وحدد الـ Ports التي يتنقل العنوان بينها، ثم ابحث عن Loop أو عن STP معطّل.
5. استخدم `clear mac address-table dynamic interface <if>` لتنظيف Port بعد نقل الأجهزة، ولاحظ إعادة التعلم.

#### نقاط مهمة للامتحان

- الـ Switch يتعلم من **عنوان المصدر** لكل Frame يصل، ويسجل الـ VLAN والعنوان والـ Port.
- مدة التقادم الافتراضية **300 ثانية**، ويُعاد ضبط الـ Timer مع كل Frame جديد من الجهاز.
- العناوين الثابتة لا تتقادم.
- ظهور العنوان نفسه على اثنين من الـ Ports بالتناوب (MAC flapping) يدل غالباً على Loop.
- الجدول منفصل لكل VLAN.

#### أسئلة مراجعة

1. من أي حقل في الـ Frame يتعلم الـ Switch؟
   <details><summary>الإجابة</summary>من حقل الـ Source MAC.</details>
2. ما مدة التقادم الافتراضية في Cisco Catalyst Switches؟
   <details><summary>الإجابة</summary>300 ثانية.</details>
3. طابعة لم ترسل شيئاً منذ 20 دقيقة، وأرسل حاسوب Frame إليها. ماذا يفعل الـ Switch؟
   <details><summary>الإجابة</summary>عنوانها حُذف بالتقادم، فالوجهة مجهولة ويغمر الـ Switch الـ Frame في الـ VLAN، ثم يتعلم عنوانها عندما ترد.</details>
4. ماذا تعني رسالة `MACFLAP_NOTIF`؟
   <details><summary>الإجابة</summary>أن عنوان MAC يظهر بالتناوب على اثنين مختلفين من الـ Ports، وهو مؤشر شائع على Loop في الطبقة الثانية.</details>
5. كيف تغيّر مدة التقادم إلى 10 دقائق؟
   <details><summary>الإجابة</summary>`mac address-table aging-time 600` في وضع الإعداد العام.</details>
6. نُقل حاسوب من Gi1/0/5 إلى Gi1/0/9 في الـ VLAN نفسها. كيف يتحدث الجدول؟
   <details><summary>الإجابة</summary>عند أول Frame يرسله من Gi1/0/9 يُحدّث الـ Switch السطر إلى الـ Port الجديد.</details>

#### اللابات وبنك الأسئلة

- [Lab 03-01: تعلم عناوين MAC وعدادات الـ Interfaces وأمن الـ Ports](../../../ccna/03-ethernet-and-switching/labs/ccna-lab-03-01-mac-learning-port-security/README.md) — المستوى الأساسي.
- [Lab 03-02: معايير الـ Access Ports والتحكم في العواصف وإدارة جدول MAC](../../../ccna/03-ethernet-and-switching/labs/ccna-lab-03-02-interface-tuning-storm-control/README.md) — المستوى المتوسط.
- [Lab 03-03: الـ Ports المعطلة بالخطأ وتذبذب عناوين MAC](../../../ccna/03-ethernet-and-switching/labs/ccna-lab-03-03-errdisable-mac-flapping/README.md) — المستوى المتقدم.
- [Lab 03-04: توقع تمرير الـ Frames وتحليل غمر الوجهات المجهولة](../../../ccna/03-ethernet-and-switching/labs/ccna-lab-03-04-unknown-unicast-flooding-analysis/README.md) — المستوى المتقدم.
- [بنك أسئلة الموضوع 1.13.a](../../../questions/ccna-200-301-v1.1/1.13.a.yaml) — 20 سؤالاً، ويمكن حلها في [محاكي الامتحانات](../../../exam/index.html) من «اختبار موضوع».
- [وحدة CCNA 03: الإيثرنت والـ Switches](../../../ccna/03-ethernet-and-switching/README.md) للشرح الكامل بالإنجليزية.

<a id="topic-1.13.b"></a>
### 1.13.b — تبديل الإطارات (Frame switching)

#### الشرح

**تبديل الـ Frames (Frame switching)** هو القرار الذي يتخذه الـ Switch لكل Frame يصل إليه: إلى أي Port يرسله؟ يعتمد القرار على **عنوان الوجهة (Destination MAC)** وعلى جدول عناوين MAC في الـ VLAN التي دخل منها الـ Frame. والنتيجة واحدة من ثلاث:

| الحالة | الإجراء |
|---|---|
| الوجهة عنوان أحادي **معروف** على Port آخر في الـ VLAN نفسها | **تمرير (Forward)** من ذلك الـ Port وحده |
| الوجهة معروفة على **الـ Port نفسه** الذي دخل منه الـ Frame | **ترشيح (Filter)**: يُسقط الـ Frame لأن الوجهة وصلها الـ Frame بالفعل |
| الوجهة Broadcast عام، أو أحادي **مجهول**، أو Multicast دون معلومات عنه | **غمر (Flood)** من كل الـ Ports في الـ VLAN عدا الـ Port الذي دخل منه (القسم 1.13.c) |

وقبل اتخاذ القرار يكون الـ Switch قد **تعلّم** عنوان المصدر (القسم 1.13.a). وهذا هو جوهر عمل الـ Switch مقارنة بالموزع القديم (Hub): الموزع يكرر كل إشارة على كل الـ Ports، فكل الأجهزة في **Collision domain** واحد، أما الـ Switch فيرسل الـ Frame إلى حيث يجب فقط، و**كل Port يمثل Collision Domain مستقلاً**، ويعمل بالاتجاهين معاً (Full duplex). لكن كل الـ Ports في الـ VLAN تبقى في **مجال Broadcast (Broadcast domain)** واحد.

**طرق التبديل الداخلية (Switching methods):**

| الطريقة | متى يبدأ الإرسال | ميزتها | عيبها |
|---|---|---|---|
| **الاستقبال الكامل ثم الإرسال (Store-and-forward)** | بعد استقبال الـ Frame كاملاً وفحص **FCS** | يسقط الـ Frames التالفة، ويسمح بالانتقال بين سرعات مختلفة | تأخير يزيد مع حجم الـ Frame |
| **العبور المباشر (Cut-through)** | بعد قراءة عنوان الوجهة، أول 6 بايتات بعد بداية الـ Frame | أقل تأخير ثابت | يمرر الـ Frames التالفة |
| **الخالي من الشظايا (Fragment-free)** | بعد أول 64 بايتاً | يتجنب شظايا التصادمات | طريقة قديمة متوسطة |

الـ Catalyst Switches المخصصة للمكاتب تعمل افتراضياً بطريقة Store-and-forward، أما بعض الـ Switches في مراكز البيانات فتستخدم Cut-through لتقليل التأخير.

**حقول الـ Ethernet Frame** التي يحتاجها القرار: المقدمة (Preamble) وبداية الـ Frame (SFD)، ثم **عنوان الوجهة** (6 بايتات)، ثم **عنوان المصدر** (6 بايتات)، ثم Tag 802.1Q اختيارياً، ثم **النوع (EtherType)** مثل `0x0800` لـ IPv4 و`0x86DD` لـ IPv6، ثم البيانات، ثم **FCS** (4 بايتات). لاحظ أن عنوان الوجهة يأتي أولاً، ولهذا يستطيع Cut-through أن يبدأ مبكراً جداً.

والـ Switch **لا يغيّر** عناوين MAC في الـ Frame عند تمريره؛ هذا يختلف عن الـ Router الذي يبني Frame جديداً بعناوين جديدة في كل Hop.

#### مثال عملي

**مسار Frame بين جهازين على جهازي Switch:** الجهاز PC1 (`0050.7966.6801`) على SW1 Gi1/0/1، وPC4 (`0050.7966.6804`) على SW2 Gi1/0/4، وجهازا الـ Switch متصلان بـ Trunk عبر Gi1/0/24 في كل منهما. الجداول ممتلئة مسبقاً.

```mermaid
flowchart LR
    PC1["PC1 0050.7966.6801"] -- "Gi1/0/1" --> SW1["SW1"]
    SW1 -- "Gi1/0/24 Trunk وسم VLAN 10" --> SW2["SW2"]
    SW2 -- "Gi1/0/4" --> PC4["PC4 0050.7966.6804"]
```

1. يصل الـ Frame إلى SW1 على Gi1/0/1 في VLAN 10. يحدّث SW1 سطر PC1.
2. يبحث SW1 عن `0050.7966.6804` في VLAN 10 فيجده على Gi1/0/24، فيمرره من هذا الـ Port وحده مع Tag للـ VLAN 10.
3. يصل إلى SW2 على Gi1/0/24؛ يتعلم أو يحدّث أن PC1 خلف Gi1/0/24، ويجد PC4 على Gi1/0/4 فيمرره إليه دون Tag (Untagged).
4. الـ Source MAC والـ Destination MAC لم يتغيرا في أي مرحلة.

```text
SW1# show mac address-table address 0050.7966.6804
          Mac Address Table
-------------------------------------------

Vlan    Mac Address       Type        Ports
----    -----------       --------    -----
  10    0050.7966.6804    DYNAMIC     Gi1/0/24
Total Mac Addresses for this criterion: 1
```

المخرجات تمثيلية. ومثال على **الترشيح**: لو كان PC1 وPC5 متصلين بموزع قديم يتصل بالـ Port Gi1/0/1، وأرسل PC1 إلى PC5، فسيرى الـ Switch أن الوجهة على الـ Port نفسه فيُسقط الـ Frame.

#### الأخطاء الشائعة

- **القول إن الـ Switch يمرر حسب عنوان IP**؛ فالـ Layer 2 Switch يعمل بعناوين MAC فقط.
- **الظن أن الـ Switch يقسم الـ Broadcast Domain**؛ يقسم الـ Collision Domains فقط، والـ VLAN أو الـ Router يقسم الـ Broadcast Domains.
- **الخلط بين Cut-through وStore-and-forward**: الثاني وحده يفحص FCS قبل الإرسال.
- **توقع تغير عناوين MAC عبر الـ Switches.**
- **نسيان أن القرار داخل الـ VLAN فقط**؛ عنوان معروف في VLAN 20 لا يفيد Frame في VLAN 10.

#### استكشاف الأعطال

1. حدّد الـ VLAN الخاصة بالـ Port الذي دخل منه الـ Frame (`show interfaces status` أو `show vlan brief`).
2. ابحث عن الوجهة بـ `show mac address-table address <MAC>`: هل هي معروفة؟ وعلى أي Port؟
3. إذا كانت على Trunk، فانتقل إلى الـ Switch التالي وكرر.
4. إذا لم تكن معروفة، فالـ Frame يُغمر؛ تحقق أن الـ VLAN مسموحة على الـ Trunks في المسار.
5. ارتفاع عداد أخطاء FCS (`CRC`) على Port يعني أن Store-and-forward يُسقط Frames تالفة؛ افحص الـ Cable والـ Duplex.

#### نقاط مهمة للامتحان

- القرارات الثلاثة: تمرير (Forward) أو ترشيح (Filter) أو غمر (Flood)، وكلها حسب عنوان الوجهة داخل الـ VLAN.
- كل Port في الـ Switch يمثل Collision Domain مستقلاً، والـ VLAN كلها مجال Broadcast واحد.
- Store-and-forward يفحص FCS ويسقط التالف، وCut-through يبدأ بعد عنوان الوجهة، وFragment-free بعد 64 بايتاً.
- الـ Switch لا يغيّر عناوين MAC في الـ Frame.
- EtherType: `0x0800` لـ IPv4، `0x86DD` لـ IPv6، `0x0806` لـ ARP.

#### أسئلة مراجعة

1. ما الذي يفعله الـ Switch بـ Frame وجهته معروفة على الـ Port نفسه الذي دخل منه؟
   <details><summary>الإجابة</summary>يرشحه أي يسقطه، لأن الوجهة استلمته بالفعل على ذلك المقطع.</details>
2. أي طريقة تبديل تمنع تمرير الـ Frames التالفة؟
   <details><summary>الإجابة</summary>Store-and-forward، لأنها تفحص FCS قبل الإرسال.</details>
3. لديك Switch بـ 24 Port كلها في VLAN واحدة. كم Collision Domain ومجال Broadcast؟
   <details><summary>الإجابة</summary>24 Collision Domain، ومجال Broadcast واحد.</details>
4. لماذا تستطيع طريقة Cut-through أن تبدأ الإرسال مبكراً؟
   <details><summary>الإجابة</summary>لأن عنوان الوجهة هو أول حقل بعد المقدمة، فيكفي قراءته لاتخاذ القرار.</details>
5. هل يتغير الـ Source MAC عندما يمر الـ Frame عبر ثلاثة Switches في الـ VLAN نفسها؟
   <details><summary>الإجابة</summary>لا، الـ Switches تمرر الـ Frame كما هو، باستثناء إضافة Tag 802.1Q أو إزالته على الـ Trunks.</details>
6. ما القيمة التي يحملها حقل EtherType لـ Frame يحمل IPv6؟
   <details><summary>الإجابة</summary>`0x86DD`.</details>

#### اللابات وبنك الأسئلة

- [Lab 02-01: تحليل الـ Encapsulation ومسار الـ Packet](../../../ccna/02-osi-and-tcpip-models/labs/ccna-lab-02-01-encapsulation-analysis/README.md) — المستوى الأساسي.
- [Lab 03-01: تعلم عناوين MAC وعدادات الـ Interfaces وأمن الـ Ports](../../../ccna/03-ethernet-and-switching/labs/ccna-lab-03-01-mac-learning-port-security/README.md) — المستوى الأساسي.
- [Lab 03-02: معايير الـ Access Ports والتحكم في العواصف وإدارة جدول MAC](../../../ccna/03-ethernet-and-switching/labs/ccna-lab-03-02-interface-tuning-storm-control/README.md) — المستوى المتوسط.
- [Lab 03-04: توقع تمرير الـ Frames وتحليل غمر الوجهات المجهولة](../../../ccna/03-ethernet-and-switching/labs/ccna-lab-03-04-unknown-unicast-flooding-analysis/README.md) — المستوى المتقدم.
- [بنك أسئلة الموضوع 1.13.b](../../../questions/ccna-200-301-v1.1/1.13.b.yaml) — 20 سؤالاً، ويمكن حلها في [محاكي الامتحانات](../../../exam/index.html) من «اختبار موضوع».
- [وحدة CCNA 03: الإيثرنت والـ Switches](../../../ccna/03-ethernet-and-switching/README.md) للشرح الكامل بالإنجليزية.

<a id="topic-1.13.c"></a>
### 1.13.c — غمر الإطارات (Frame flooding)

#### الشرح

**الغمر (Flooding)** يعني أن يرسل الـ Switch نسخة من الـ Frame من **كل الـ Ports في الـ VLAN التي دخل منها الـ Frame، ما عدا الـ Port الذي دخل منه**. هذا ليس خللاً، بل سلوك مقصود يضمن وصول الـ Frame إلى وجهته حين لا يعرف الـ Switch مكانها، أو حين تكون الوجهة كل الأجهزة. تُغمر ثلاثة أنواع من الـ Frames:

| نوع الـ Frame | عنوان الوجهة | لماذا يُغمر | مثال |
|---|---|---|---|
| **الـ Broadcast** | `FFFF.FFFF.FFFF` | مقصود لكل الأجهزة | طلب ARP، رسالة DHCP Discover |
| **الأحادي المجهول (Unknown unicast)** | عنوان أحادي غير موجود في الجدول | الـ Switch لا يعرف الـ Port | أول Frame إلى جهاز انتهت مدة عنوانه |
| **الـ Multicast** | يبدأ مثلاً بـ `0100.5E` لـ IPv4 أو `3333` لـ IPv6 | دون IGMP Snooping لا يعرف الـ Switch المشتركين | بث فيديو داخلي |

قواعد الغمر الأساسية:

- **يبقى داخل الـ VLAN.** الـ Broadcast Frame في VLAN 10 لا يصل أبداً إلى VLAN 20؛ لهذا تقسم الـ VLANs الـ Broadcast Domains.
- **يعبر الـ Trunks** التي تسمح بتلك الـ VLAN، فيصل الغمر إلى كل الـ Switches التي فيها الـ VLAN.
- **لا يعود من الـ Port الذي دخل منه.**
- **الـ Router يوقف الـ Broadcast العام**؛ لا يمرره إلى شبكات أخرى.

**الغمر المؤقت مقابل الغمر المستمر:** الغمر الأحادي يتوقف عادةً بسرعة، لأن الوجهة ترد فيتعلم الـ Switch مكانها. لكن هناك حالات يصبح فيها الغمر مستمراً ومؤذياً:

- **Loop في الطبقة الثانية** دون STP: الـ Broadcast Frame يدور إلى ما لا نهاية ويتضاعف، فتحدث **عاصفة Broadcast (Broadcast storm)** تستهلك الـ Bandwidth ومعالج الـ Switches، لأن الـ Ethernet Frame ليس فيه حقل TTL يوقفه.
- **امتلاء جدول MAC**: هجوم الـ Flooding على الجدول (MAC flooding / CAM overflow) يرسل آلاف العناوين المزيفة، فيمتلئ الجدول ويضطر الـ Switch إلى غمر الحركة الأحادية، فيستطيع المهاجم التقاطها. الحماية هي **أمن الـ Ports (Port security)** بتحديد عدد العناوين.
- **التوجيه غير المتماثل (Asymmetric routing)**: إذا كانت مدة ARP في الـ Router (4 ساعات افتراضياً في IOS) أطول من مدة التقادم في الـ Switch (5 دقائق)، وكانت الحركة تذهب في اتجاه وتعود في اتجاه آخر، قد يبقى عنوان الوجهة مجهولاً للـ Switch فيُغمر باستمرار.

**التحكم في العواصف (Storm control)** على Catalyst يضع حداً لحركة الـ Broadcast العام أو المتعدد أو الأحادي المجهول على الـ Port، ويُسقط الزائد أو يغلق الـ Port.

#### مثال عملي

**مسار طلب ARP:** الجهاز PC1 (`10.0.10.11`) يريد الاتصال بـ PC3 (`10.0.10.13`) ولا يعرف عنوان MAC الخاص به. على الـ Switch أربعة Ports في VLAN 10 (Gi1/0/1 إلى Gi1/0/3، وTrunk Gi1/0/24) وPort Gi1/0/5 في VLAN 20.

```mermaid
flowchart TB
    PC1["PC1 Gi1/0/1 VLAN 10: ARP Broadcast"] --> SW["SW1"]
    SW --> P2["Gi1/0/2 VLAN 10: نسخة"]
    SW --> P3["Gi1/0/3 VLAN 10: نسخة، يرد PC3"]
    SW --> T["Gi1/0/24 Trunk: نسخة موسومة VLAN 10"]
    SW -. "لا يُرسل" .-> P5["Gi1/0/5 VLAN 20"]
```

1. يدخل الـ Frame بوجهة `FFFF.FFFF.FFFF`؛ يتعلم الـ Switch PC1 على Gi1/0/1.
2. يغمره من Gi1/0/2 وGi1/0/3 وGi1/0/24 فقط. لا يرسله من Gi1/0/1 (الـ Port الذي دخل منه) ولا من Gi1/0/5 (VLAN أخرى).
3. يرد PC3 برد ARP أحادي إلى PC1؛ يتعلم الـ Switch PC3 على Gi1/0/3، ويعرف PC1 مسبقاً، فيمرر الرد من Gi1/0/1 وحده دون غمر.

**ضبط التحكم في العواصف** (صيغة Catalyst، تمثيلية):

```text
SW1(config)# interface GigabitEthernet1/0/2
SW1(config-if)# storm-control broadcast level 1.00
SW1(config-if)# storm-control action trap
SW1(config-if)# end
SW1# show storm-control GigabitEthernet1/0/2 broadcast
```

القيمة 1.00 تعني أن الـ Broadcast العام يجب ألا يتجاوز 1% من سرعة الـ Port، وما زاد يُسقط ويُرسل تنبيه SNMP.

#### الأخطاء الشائعة

- **الظن أن الغمر يشمل الـ Port الذي دخل منه الـ Frame.**
- **الظن أن الـ Broadcast يعبر من VLAN إلى أخرى** أو يمر عبر الـ Router.
- **تجاهل الغمر الأحادي المستمر** وعدّه طبيعياً؛ إن استمر طويلاً فله سبب يجب البحث عنه.
- **تعطيل STP** لتسريع الشبكة، فتتحول أي Loop إلى عاصفة Broadcast.
- **ضبط Storm control بقيمة منخفضة جداً** فتُسقط حركة شرعية مثل DHCP أو ARP.

#### استكشاف الأعطال

1. إذا لاحظت ارتفاعاً مفاجئاً في استخدام كل الـ Ports ومعالج الـ Switch، فاشتبه بعاصفة Broadcast وابحث عن Loop؛ راقب أضواء الـ Ports ورسائل MAC flapping.
2. `show interfaces <if>` وراقب عدادات `broadcasts` و`multicast` في جزء المدخلات.
3. `show mac address-table count` للتأكد أن الجدول لم يمتلئ.
4. إذا رأى جهاز حركة أحادية ليست موجهة إليه، فابحث عن عنوان الوجهة في الجدول؛ غيابه يعني غمراً أحادياً مستمراً.
5. استخدم `show storm-control` لمعرفة هل يُسقط الـ Switch حركة على Port معين.

#### نقاط مهمة للامتحان

- تُغمر ثلاثة أنواع: الـ Broadcast العام، والأحادي المجهول، والمتعدد بلا معلومات اشتراك.
- الغمر يكون من كل الـ Ports في الـ VLAN **عدا الـ Port الذي دخل منه الـ Frame**، ويعبر الـ Trunks التي تسمح بتلك الـ VLAN.
- الـ VLAN تحد الغمر، والـ Router لا يمرر الـ Broadcast العام.
- عاصفة الـ Broadcast تنتج عن Loop بلا STP، لأن الـ Ethernet Frame ليس فيه TTL.
- امتلاء جدول MAC يجعل الـ Switch يغمر كل الحركة الأحادية، وأمن الـ Ports يحمي من ذلك.

#### أسئلة مراجعة

1. لديك Switch فيه 8 Ports في VLAN 10، وصل Broadcast Frame على أحدها. من كم Port يخرج؟
   <details><summary>الإجابة</summary>من 7 Ports، أي كل الـ Ports في الـ VLAN عدا الـ Port الذي دخل منه.</details>
2. ما الفرق بين غمر الـ Broadcast العام وغمر الأحادي المجهول؟
   <details><summary>الإجابة</summary>الـ Broadcast العام مقصود لكل الأجهزة دائماً، أما الأحادي المجهول فمقصود لجهاز واحد لكن الـ Switch لا يعرف مكانه بعد، فيتوقف الغمر عندما يتعلمه.</details>
3. لماذا تستمر عاصفة الـ Broadcast في Loop دون توقف؟
   <details><summary>الإجابة</summary>لأن الـ Ethernet Frame لا يحتوي على حقل TTL، والـ Switches تغمر كل نسخة من جديد.</details>
4. كيف يستغل المهاجم امتلاء جدول MAC؟
   <details><summary>الإجابة</summary>يرسل عدداً هائلاً من عناوين المصدر المزيفة حتى يمتلئ الجدول، فيغمر الـ Switch الحركة الأحادية فيلتقطها المهاجم.</details>
5. هل يصل Broadcast Frame من VLAN 10 إلى جهاز في VLAN 20 على الـ Switch نفسه؟
   <details><summary>الإجابة</summary>لا، الغمر محصور في الـ VLAN التي دخل منها الـ Frame.</details>
6. ما وظيفة `storm-control broadcast level 1.00`؟
   <details><summary>الإجابة</summary>تحديد حركة الـ Broadcast العام على الـ Port بـ 1% من سرعته، وإسقاط ما يزيد.</details>

#### اللابات وبنك الأسئلة

- [Lab 03-01: تعلم عناوين MAC وعدادات الـ Interfaces وأمن الـ Ports](../../../ccna/03-ethernet-and-switching/labs/ccna-lab-03-01-mac-learning-port-security/README.md) — المستوى الأساسي.
- [Lab 03-02: معايير الـ Access Ports والتحكم في العواصف وإدارة جدول MAC](../../../ccna/03-ethernet-and-switching/labs/ccna-lab-03-02-interface-tuning-storm-control/README.md) — المستوى المتوسط.
- [Lab 03-04: توقع تمرير الـ Frames وتحليل غمر الوجهات المجهولة](../../../ccna/03-ethernet-and-switching/labs/ccna-lab-03-04-unknown-unicast-flooding-analysis/README.md) — المستوى المتقدم.
- [بنك أسئلة الموضوع 1.13.c](../../../questions/ccna-200-301-v1.1/1.13.c.yaml) — 20 سؤالاً، ويمكن حلها في [محاكي الامتحانات](../../../exam/index.html) من «اختبار موضوع».
- [وحدة CCNA 03: الإيثرنت والـ Switches](../../../ccna/03-ethernet-and-switching/README.md) للشرح الكامل بالإنجليزية.

<a id="topic-1.13.d"></a>
### 1.13.d — جدول عناوين MAC (MAC address table)

#### الشرح

**جدول عناوين MAC (MAC address table)** هو قاعدة البيانات التي يبني عليها الـ Switch كل قرارات الـ Forwarding. يسمى في وثائق Cisco أيضاً **جدول CAM** نسبة إلى نوع الذاكرة **(Content Addressable Memory)** التي تخزنه في الـ Hardware، وهي ذاكرة تُبحث بالمحتوى لا بالموقع، فيُعثر على أي عنوان في زمن ثابت قصير مهما كبر الجدول.

كل سطر في الجدول يحتوي أربعة حقول:

| الحقل | المعنى |
|---|---|
| Vlan | الـ VLAN التي تعلّم فيها العنوان؛ الجدول منفصل منطقياً لكل VLAN |
| Mac Address | عنوان الجهاز بصيغة Cisco مثل `0050.7966.6801` |
| Type | `DYNAMIC` (متعلَّم ويتقادم) أو `STATIC` (مُعدّ يدوياً أو من النظام أو من أمن الـ Ports اللاصق) |
| Ports | الـ Port الذي يُوصل إلى العنوان، أو `CPU` للعناوين التي تخص الـ Switch نفسه |

**أنواع السطور:**

- **ديناميكية (Dynamic):** يتعلمها الـ Switch من عناوين المصدر وتُحذف بعد مدة التقادم (300 ثانية افتراضياً). هي الغالبية.
- **ثابتة (Static):** يضيفها المسؤول بالأمر `mac address-table static <MAC> vlan <رقم> interface <if>`، ولا تتقادم، ولا يحل محلها تعلّم ديناميكي على Port آخر. تفيد لأجهزة حساسة أو صامتة.
- **سطور النظام:** عناوين مثل `0100.0ccc.cccc` (الخاص بـ CDP وVTP) تظهر بنوع `STATIC` والـ Port `CPU`، لأن الـ Switch يعالج هذه الـ Frames بنفسه.
- **عناوين أمن الـ Ports اللاصقة (Sticky):** يتعلمها أمن الـ Ports ثم يكتبها في الإعداد، وتظهر في الجدول بنوع `STATIC`.

**سعة الجدول** محدودة وتختلف حسب الطراز، من بضعة آلاف في الـ Access Switches الصغيرة إلى عشرات الآلاف في الأكبر. وعند امتلائه لا يستطيع الـ Switch تعلّم عناوين جديدة، فيغمر الحركة الموجهة إليها.

**الأوامر الأساسية:**

| الأمر | الغرض |
|---|---|
| `show mac address-table` | كل السطور |
| `show mac address-table dynamic` | السطور الديناميكية فقط |
| `show mac address-table address <MAC>` | أين يوجد جهاز معين |
| `show mac address-table interface <if>` | ما خلف Port معين |
| `show mac address-table vlan <رقم>` | سطور VLAN واحدة |
| `show mac address-table count` | عدد السطور لكل VLAN والمساحة |
| `clear mac address-table dynamic` | حذف السطور الديناميكية (يمكن تقييده بعنوان أو Port أو VLAN) |

لاحظ أن في بعض إصدارات IOS القديمة جداً كان الأمر يُكتب `show mac-address-table` بشرطة، أما IOS XE الحالي فيستخدم `show mac address-table`.

#### مثال عملي

**قراءة الجدول وتحديد مكان جهاز:**

```text
SW1# show mac address-table
          Mac Address Table
-------------------------------------------

Vlan    Mac Address       Type        Ports
----    -----------       --------    -----
 All    0100.0ccc.cccc    STATIC      CPU
  10    0050.7966.6801    DYNAMIC     Gi1/0/1
  10    0050.7966.6802    DYNAMIC     Gi1/0/2
  10    0050.7966.6804    DYNAMIC     Gi1/0/24
  10    0050.7966.6810    STATIC      Gi1/0/10
  20    0050.7966.6821    DYNAMIC     Gi1/0/24
  20    0050.7966.6822    DYNAMIC     Gi1/0/24
Total Mac Addresses for this criterion: 7
```

المخرجات تمثيلية ومختصرة. **التحليل:**

- `0050.7966.6801` و`.6802` متصلان مباشرة باثنين من الـ Access Ports.
- `.6804` و`.6821` و`.6822` على Gi1/0/24 ومن شبكتين مختلفتين: هذا Trunk Port يقود إلى Switch آخر؛ لمعرفة الـ Port الحقيقي يجب متابعة البحث على الـ Switch المجاور.
- `.6810` ثابت أضافه المسؤول:

```text
SW1(config)# mac address-table static 0050.7966.6810 vlan 10 interface GigabitEthernet1/0/10
SW1# show mac address-table count vlan 10
Mac Entries for Vlan 10:
---------------------------
Dynamic Address Count  : 3
Static  Address Count  : 1
Total Mac Addresses    : 4
```

**تحديد جهاز من عنوان IP:** لديك عنوان `10.0.10.13` وتريد معرفة الـ Port المتصل به. اعرض ARP على الـ Gateway `show ip arp 10.0.10.13` للحصول على MAC، ثم ابحث عنه بـ `show mac address-table address <MAC>` في كل Switch على الطريق حتى تصل إلى Access Port.

#### الأخطاء الشائعة

- **الحكم على مكان الجهاز من Trunk Port**؛ الـ Port الذي يظهر عليه عدة عناوين من عدة VLANs غالباً يقود إلى Switch آخر.
- **الظن أن العناوين الثابتة تختفي بالتقادم أو بـ `clear ... dynamic`**؛ لا تختفي.
- **إضافة عنوان ثابت على Port خاطئ**، فيُرسل كل ما يوجه إلى الجهاز إلى ذلك الـ Port حتى لو انتقل الجهاز.
- **قراءة عنوان من VLAN خاطئة**؛ الجدول منفصل لكل VLAN.
- **عدّ `CPU` Port مادياً.**

#### استكشاف الأعطال

1. إذا لم يصل جهاز، فابحث عن عنوانه في الجدول؛ غيابه يعني أن الـ Switch لم يسمع منه، فافحص الـ Port والـ VLAN.
2. إذا ظهر العنوان على Port غير متوقع، فتحقق من عنوان ثابت قديم أو من نقل الجهاز أو من Loop.
3. `show mac address-table count` لمراقبة الامتلاء؛ الاقتراب من الحد يعني احتمال هجوم أو عدداً كبيراً من الـ VMs.
4. `clear mac address-table dynamic address <MAC>` ثم راقب أين يُعاد تعلم العنوان.
5. استخدم CDP أو LLDP (`show cdp neighbors`) لمعرفة الـ Switch الذي خلف Trunk Port ومتابعة البحث عليه.

#### نقاط مهمة للامتحان

- حقول الجدول: VLAN وعنوان MAC والنوع والـ Port، والجدول منفصل لكل VLAN.
- الأنواع: `DYNAMIC` يتقادم بعد 300 ثانية افتراضياً، و`STATIC` لا يتقادم.
- إضافة عنوان ثابت: `mac address-table static <MAC> vlan <رقم> interface <if>`.
- `show mac address-table address` لتحديد الـ Port المتصل بجهاز ما، و`count` لمعرفة العدد والمساحة.
- عند امتلاء الجدول يغمر الـ Switch الحركة الموجهة إلى العناوين غير المتعلمة.

#### أسئلة مراجعة

1. ما الحقول الأربعة لسطر في جدول MAC؟
   <details><summary>الإجابة</summary>الـ VLAN، وعنوان MAC، والنوع (Dynamic/Static)، والـ Port.</details>
2. ماذا يعني ظهور عدة عناوين من عدة VLANs على الـ Port نفسه؟
   <details><summary>الإجابة</summary>أن الـ Port غالباً Trunk متصل بـ Switch آخر تقع خلفه هذه الأجهزة.</details>
3. اكتب الأمر الذي يثبّت العنوان `0050.7966.6815` في VLAN 10 على الـ Port Gi1/0/15.
   <details><summary>الإجابة</summary>`mac address-table static 0050.7966.6815 vlan 10 interface GigabitEthernet1/0/15`.</details>
4. هل يحذف `clear mac address-table dynamic` السطور الثابتة؟
   <details><summary>الإجابة</summary>لا، يحذف السطور الديناميكية فقط.</details>
5. لماذا يُسمى الجدول أيضاً جدول CAM؟
   <details><summary>الإجابة</summary>لأنه مخزن في ذاكرة Content Addressable Memory التي تبحث بالمحتوى فتعطي النتيجة بسرعة ثابتة.</details>
6. كيف تجد الـ Port على الـ Switch الذي يتصل به الجهاز `10.0.10.13`؟
   <details><summary>الإجابة</summary>احصل على عنوان MAC الخاص به من جدول ARP في الـ Gateway، ثم ابحث عنه بـ `show mac address-table address` في الـ Switches حتى تصل إلى Access Port.</details>

#### اللابات وبنك الأسئلة

- [Lab 02-01: تحليل الـ Encapsulation ومسار الـ Packet](../../../ccna/02-osi-and-tcpip-models/labs/ccna-lab-02-01-encapsulation-analysis/README.md) — المستوى الأساسي.
- [Lab 03-01: تعلم عناوين MAC وعدادات الـ Interfaces وأمن الـ Ports](../../../ccna/03-ethernet-and-switching/labs/ccna-lab-03-01-mac-learning-port-security/README.md) — المستوى الأساسي.
- [Lab 03-02: معايير الـ Access Ports والتحكم في العواصف وإدارة جدول MAC](../../../ccna/03-ethernet-and-switching/labs/ccna-lab-03-02-interface-tuning-storm-control/README.md) — المستوى المتوسط.
- [Lab 03-03: الـ Ports المعطلة بالخطأ وتذبذب عناوين MAC](../../../ccna/03-ethernet-and-switching/labs/ccna-lab-03-03-errdisable-mac-flapping/README.md) — المستوى المتقدم.
- [Lab 03-04: توقع تمرير الـ Frames وتحليل غمر الوجهات المجهولة](../../../ccna/03-ethernet-and-switching/labs/ccna-lab-03-04-unknown-unicast-flooding-analysis/README.md) — المستوى المتقدم.
- [بنك أسئلة الموضوع 1.13.d](../../../questions/ccna-200-301-v1.1/1.13.d.yaml) — 20 سؤالاً، ويمكن حلها في [محاكي الامتحانات](../../../exam/index.html) من «اختبار موضوع».
- [وحدة CCNA 03: الإيثرنت والـ Switches](../../../ccna/03-ethernet-and-switching/README.md) للشرح الكامل بالإنجليزية.
