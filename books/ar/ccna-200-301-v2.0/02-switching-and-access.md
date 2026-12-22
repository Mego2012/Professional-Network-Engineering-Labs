## الفصل 2 — التبديل والوصول إلى الشبكة (Switching and Network Access)

يغطي هذا الفصل المجال الرسمي 2.0 في الإصدار 2.0 من امتحان CCNA، ووزنه **25%** من الامتحان، وهو مع المجال الأول أثقل مجالات المخطط. تغيّرت صياغته عن الإصدار 1.1 تغييراً واضحاً: لم يعد السؤال «ما هي الـ VLAN؟» بل «اربط Switch بـ Switch وبـ Router» (الهدف 2.1)، و«جهّز Port الـ Switch للجهاز الطرفي المناسب» سواء كان حاسوباً أو طابعة أو جهاز إنترنت الأشياء أو Access Point أو هاتفاً أو Server افتراضياً أو جداراً نارياً (الهدف 2.2)، و«تحقق من صحة التوثيق بـ CDP وLLDP» (2.3)، و«استكشف الأعطال بأوامر show والسجلات وping وtraceroute والتقاط الـ Packets» (2.4)، ثم «اضبط Rapid PVST+» بعد أن كان المطلوب في الإصدار السابق تفسيره فقط (2.5).

لذلك يُكتب كل قسم هنا من زاوية المهندس الذي يقف أمام Switch حقيقي: ماذا يكتب على الـ Port، ولماذا، وكيف يتحقق، وما الأعطال التي يراها عادةً. ستجد في كل قسم مثالاً عملياً بأوامر IOS/IOS XE ومخرجات تمثيلية، وروابط إلى الـ Labs المرتبطة في المستودع، وإلى الأقسام المقابلة في [كتاب الإصدار 1.1](../ccna-200-301-v1.1/README.md) لمن يريد التوسع في الأساس النظري. الموضوعان 2.2.d (الـ Servers الافتراضية) و2.2.e (أجهزة الشبكة مثل الـ Firewalls) جديدان كلياً في هذا الإصدار، فأعطهما عناية خاصة.

<a id="topic-2.1.a"></a>
### 2.1.a — الواجهات الفيزيائية في الطبقتين الثانية والثالثة (Layer 2/Layer 3 physical interfaces)

#### الشرح

يطلب الهدف 2.1 أن **تُعِدّ اتصال البنية التحتية بين Switch وSwitch، وبين Switch وRouter** (switch-to-switch and switch-to-router). وأول قرار في أي Link من هذا النوع: هل الـ Interface الفيزيائية ستعمل في **الطبقة الثانية** (Layer 2) أم في **الطبقة الثالثة** (Layer 3)؟ هذا القرار يحدد كل ما بعده: هل للـ Interface رقم VLAN أم عنوان IP، وهل تشارك في الـ STP أم لا، وهل تنقل الـ Frames بالتبديل أم الـ Packets بالتوجيه.

**الـ Interface في الطبقة الثانية (Switchport)** Port تبديل عادي. لا يحمل عنوان IP، وينتمي إلى VLAN واحدة إذا كان Access Port (Access) أو إلى عدة VLANs إذا كان Trunk. يتعلم الـ Switch عناوين MAC من الـ Frames الداخلة إليه، ويشارك الـ Port في STP لكل VLAN يحملها. هذا هو الوضع الافتراضي لـ Ports أغلب Switches Catalyst الخاصة بالـ Access Layer.

**الـ Interface في الطبقة الثالثة (Routed port)** Port فيزيائي في Switch متعدد الطبقات (Multilayer switch) نُزعت عنه خصائص التبديل بالأمر `no switchport`، فصار يتصرف كـ Interface Router: يحمل عنوان IP مباشرة، ولا ينتمي إلى أي VLAN، ولا يرسل وحدات BPDU ولا يشارك في STP، ولا يتعلم عناوين MAC لأغراض التبديل. يُستخدم غالباً بين الـ Distribution Layer (Distribution) والـ Core Layer (Core)، أو بين Switch طبقة ثالثة وRouter الحافة، لأن كل Link تصبح شبكة نقطة إلى نقطة مستقلة يتعامل معها الـ Routing Protocol، فلا توجد Loops في الطبقة الثانية ولا Ports محجوبة.

**Interface الـ Router** في الطبقة الثالثة بطبيعتها. وعلى أغلب Cisco Routers تكون الـ Interface مغلقة إدارياً في الإعداد الافتراضي (`administratively down`) حتى تكتب `no shutdown`، بينما Ports الـ Switch تكون مفتوحة افتراضياً. وعند ربط Switch بـ Router لدينا خياران:

| تصميم الـ Link | طرف الـ Switch | طرف الـ Router | متى يُستخدم |
|---|---|---|---|
| شبكة واحدة فقط بين الجهازين | Access Port في VLAN واحدة، أو Port موجّه بـ `no switchport` | Interface فيزيائية بعنوان IP | Link إلى Router الحافة أو الـ WAN |
| عدة VLANs تُوجَّه على الـ Router | Trunk Port بمعيار 802.1Q | Interfaces فرعية (Subinterfaces) لكل VLAN، وهو تصميم Router-on-a-stick | فرع صغير دون Switch طبقة ثالثة |
| Link توجيه بين Switch متعدد الطبقات والـ Router | Port موجّه `no switchport` | Interface فيزيائية بعنوان IP | تصميم حديث يمنع امتداد الطبقة الثانية |

أما بين اثنين من الـ Switches، فالخيار إما **Trunk** في الطبقة الثانية حين يجب أن تمتد VLANs بين الجهازين (الموضوع 2.1.b)، وإما **Link موجّهة** في الطبقة الثالثة حين يكون لكل Switch شبكاته الخاصة ويتبادلان المسارات بـ OSPF أو بـ Static Routes. وكل من الخيارين يمكن تجميعه في EtherChannel (الموضوع 2.1.c).

**الخصائص الفيزيائية المشتركة** بين النوعين يجب أن تتطابق على طرفي الـ Link: السرعة (Speed) ونمط الاتجاه (Duplex) أو تركهما على التفاوض التلقائي (auto) في الطرفين معاً، ونوع الوحدة الضوئية (Transceiver/SFP) وطول الموجة في الألياف، و**MTU**. في الـ Switch يُضبط الحد الأقصى لحجم الـ Frame غالباً بأمر عام على مستوى النظام (مثل `system mtu` حسب المنصة)، أما في الـ Interface الموجّهة فيمكن ضبط `ip mtu` لكل Interface، وعدم تطابقه يظهر لاحقاً في مشكلات OSPF والتطبيقات وليس في حالة الـ Interface. وتتولى ميزة **Auto-MDIX** على أغلب الـ Ports النحاسية الحديثة تعديل الأزواج تلقائياً، فلم يعد الـ Cable المتقاطع (Crossover) شرطاً بين اثنين من الـ Switches، لكن الامتحان قد يسأل عنه في سياق تشخيص الـ Cables (الهدف 1.1).

**التوجيه داخل الـ Switch** يحتاج إلى تفعيل `ip routing`. على بعض منصات Catalyst يكون مفعلاً افتراضياً وعلى بعضها لا، حسب المنصة والإصدار، لذلك تحقق دائماً بـ `show running-config | include ip routing` أو بوجود Routing Table فيه مسارات Connected للـ Interfaces الموجّهة. وتذكّر أن الـ Interface الموجّهة لا تظهر تحت أي VLAN في `show vlan brief`، وتظهر في `show interfaces status` بكلمة `routed` في عمود Vlan.

**أسماء الـ Interfaces** تتبع صيغة النوع ثم الرقم: `GigabitEthernet1/0/1` تعني العضو 1 في الـ Packet (Stack) ثم الوحدة 0 ثم الـ Port 1، و`TenGigabitEthernet1/1/1` Port ربط علوي في وحدة توسعة، ويمكن اختصارها عند الكتابة (`gi1/0/1`، `te1/1/1`). ولتهيئة مجموعة Ports دفعة واحدة استخدم `interface range`.

#### مثال عملي

Switch توزيع متعدد الطبقات DSW1 يتصل بـ Switch وصول ASW1 عبر Link في الطبقة الثانية، وبـ Router الحافة R1 عبر Link موجّهة `/30`.

```text
DSW1(config)# ip routing
DSW1(config)# interface GigabitEthernet1/0/48
DSW1(config-if)# description TO-R1-Gi0/0/0 (routed /30)
DSW1(config-if)# no switchport
DSW1(config-if)# ip address 10.0.0.1 255.255.255.252
DSW1(config-if)# no shutdown
DSW1(config-if)# exit
DSW1(config)# interface GigabitEthernet1/0/1
DSW1(config-if)# description TO-ASW1-Gi1/0/49 (L2 trunk)
DSW1(config-if)# switchport mode trunk
DSW1(config-if)# end

R1(config)# interface GigabitEthernet0/0/0
R1(config-if)# description TO-DSW1-Gi1/0/48
R1(config-if)# ip address 10.0.0.2 255.255.255.252
R1(config-if)# no shutdown

DSW1# show interfaces status | include Gi1/0/1 |Gi1/0/48
Gi1/0/1   TO-ASW1-Gi1/0/49   connected    trunk      a-full a-1000 10/100/1000BaseTX
Gi1/0/48  TO-R1-Gi0/0/0 (rou connected    routed     a-full a-1000 10/100/1000BaseTX
DSW1# show ip interface brief | include 1/0/48
GigabitEthernet1/0/48  10.0.0.1        YES manual up                    up
DSW1# ping 10.0.0.2
!!!!!
Success rate is 100 percent (5/5), round-trip min/avg/max = 1/1/2 ms
```

المخرجات تمثيلية. لاحظ أن `Gi1/0/48` يظهر بكلمة `routed` وله عنوان في `show ip interface brief`، بينما `Gi1/0/1` يظهر بكلمة `trunk` دون عنوان. والـ Prefix `a-` قبل `full` و`1000` تعني أن القيمتين ناتجتان عن التفاوض التلقائي. تحقق من الحساب: الشبكة `10.0.0.0/30` فيها عنوانان صالحان فقط هما `.1` و`.2`، والـ Broadcast `.3`.

```mermaid
flowchart LR
    ASW1["ASW1 (L2 access)"] -- "Trunk 802.1Q<br/>Gi1/0/49 - Gi1/0/1" --- DSW1["DSW1 (multilayer)<br/>ip routing"]
    DSW1 -- "Routed port /30<br/>10.0.0.1 - 10.0.0.2" --- R1["R1 (edge router)"]
```

#### الأخطاء الشائعة

- **كتابة `ip address` على Port ما زال Switchport.** يرفض الـ Switch الأمر لأن الـ Port في الطبقة الثانية؛ يجب `no switchport` أولاً.
- **نسيان أن `no switchport` يمسح إعدادات الطبقة الثانية للـ Port** (VLAN والـ Trunk)، والعكس: الأمر `switchport` يمسح عنوان IP.
- **إغلاق Interface الـ Router:** الـ Cable سليم لكن Port الـ Switch يظهر `notconnect` (أو `down/down`)، والسبب أن Interface الـ Router ما زالت `administratively down`.
- **ضبط السرعة أو Duplex يدوياً في طرف وتركه تلقائياً في الطرف الآخر**، فتنتج حالة Duplex mismatch مع أخطاء متأخرة (Late collisions) وبطء.
- **ربط Port موجّه بـ Trunk Port** في الطرف الآخر: الطرف الموجّه يُسقط الـ Frames الـ Tagged لأنه لا يفهم الـ Tag، فلا تعمل إلا حركة الشبكة الأصلية غير الـ Tagged (إن تطابقت شبكتها مع عنوان الـ Port الموجّه)، رغم أن الحالة `up/up` في الطرفين.
- **عدم تفعيل `ip routing`** على الـ Switch متعدد الطبقات، فيرد على ping لعناوينه لكنه لا يوجّه بين الشبكات.

#### استكشاف الأعطال

1. `show interfaces status`: الحالة (`connected`، `notconnect`، `err-disabled`، `disabled`) وعمود Vlan (`routed` أو `trunk` أو رقم) والسرعة وDuplex.
2. `show ip interface brief`: الحالة في الطبقتين، وهل للـ Interface الموجّهة عنوان. الحالة `administratively down` تعني `shutdown`، و`down/down` تعني مشكلة فيزيائية، و`up/down` تعني مشكلة في الطبقة الثانية أو بروتوكول الـ Encapsulation.
3. `show interfaces <if>`: عدادات الأخطاء `CRC` و`input errors` و`late collision` وسطر `Full-duplex, 1000Mb/s`.
4. `show interfaces <if> switchport`: السطر `Switchport: Disabled` يؤكد أن الـ Port موجّه.
5. `show running-config interface <if>` على الطرفين وقارن: هل أحدهما Trunk والآخر موجّه؟ هل الـ Subnet واحدة؟
6. `show ip route connected`: هل ظهر مسار Connected للـ Link؟ وإذا لم يظهر فالـ Interface ليست `up/up`.

#### نقاط مهمة للامتحان

- `no switchport` يحوّل Port Switch متعدد الطبقات إلى **Port موجّه** يحمل عنوان IP ولا يشارك في STP ولا ينتمي إلى VLAN.
- Ports الـ Switch مفتوحة افتراضياً، وInterfaces الـ Router مغلقة افتراضياً وتحتاج `no shutdown`.
- التوجيه بين الـ Interfaces في الـ Switch يحتاج `ip routing` (افتراضيه يختلف حسب المنصة).
- `show interfaces status` يعرض `routed` للـ Port الموجّه و`trunk` لـ Port الـ Trunk.
- السرعة وDuplex يُتركان تلقائيين في الطرفين أو يُثبّتان في الطرفين؛ الخلط يسبب Duplex mismatch.

#### أسئلة مراجعة

1. تريد ربط Switch طبقة ثالثة بالـ Router بـ Link واحدة تمر عليها شبكة واحدة فقط، ولا تريد أي امتداد للطبقة الثانية. ماذا تكتب على Port الـ Switch؟
   <details><summary>الإجابة</summary>`no switchport` ثم `ip address` بعنوان من شبكة الـ Link (مثل `/30` أو `/31`) ثم `no shutdown`. يصبح الـ Port موجّهاً ولا يشارك في STP، ويرى الـ Router Neighbor في الطبقة الثالثة مباشرة.</details>
2. كتبت `ip address 10.0.0.1 255.255.255.252` على `Gi1/0/48` فظهرت رسالة خطأ. ما السبب الأرجح؟
   <details><summary>الإجابة</summary>الـ Port ما زال Port تبديل (Switchport). لا تقبل Ports الطبقة الثانية عنوان IP؛ يجب كتابة `no switchport` أولاً.</details>
3. الـ Link بين الـ Switch والـ Router حالتها في الـ Switch `notconnect`، والـ Cable سليم. ما أول ما تفحصه في الـ Router؟
   <details><summary>الإجابة</summary>هل الـ Interface `administratively down`. Interfaces الـ Router مغلقة افتراضياً، فتظهر من الطرف الآخر كأنها غير متصلة حتى يُكتب `no shutdown`.</details>
4. ما الفرق في سلوك STP بين Trunk Link وLink موجّهة بين اثنين من الـ Switches؟
   <details><summary>الإجابة</summary>الـ Trunk يشارك في STP لكل VLAN، وقد يُحجب أحد المسارات المتكررة. الـ Link الموجّهة لا تشارك في STP أصلاً، والتكرار فيها يديره الـ Routing Protocol بمسارات متساوية الـ Cost، فلا يوجد Port محجوب.</details>
5. يرد الـ Switch متعدد الطبقات على ping لعنوان كل Interface من واجهاته، لكن جهازاً في شبكة الـ Link لا يصل إلى شبكة أخرى خلف الـ Switch. ما الأمر الناقص على الأرجح؟
   <details><summary>الإجابة</summary>`ip routing`. دون التوجيه يتصرف الـ Switch كـ Host له عناوين، يرد على ما يخصه فقط ولا يمرر الـ Packets بين شبكاته.</details>
6. تظهر على Port الـ Link أخطاء `late collision` متزايدة وبطء شديد. ما الفرضية الأولى؟
   <details><summary>الإجابة</summary>عدم تطابق نمط الاتجاه (Duplex mismatch)، غالباً لأن أحد الطرفين مضبوط يدوياً على full والآخر تلقائي فاستقر على half. الحل: ضبط الطرفين بالطريقة نفسها.</details>

#### اللابات وبنك الأسئلة

- [Lab 07-02: Inter-VLAN Routing on a Multilayer Switch with SVIs and a Routed Uplink](../../../ccna/07-inter-vlan-routing/labs/ccna-lab-07-02-multilayer-switch-svi/README.md) — المستوى المتوسط، وفيه Port موجّه نحو الـ Router.
- لا يوجد في المستودع بعد Lab أساسي ولا متقدم مخصص لهذا الموضوع في الإصدار 2.0؛ يغطي [Lab 08-04: First LACP Bundles - Layer 2 Trunk and Layer 3 Routed EtherChannel from Scratch](../../../ccna/08-stp-and-etherchannel/labs/ccna-lab-08-04-first-lacp-bundles/README.md) (المستوى الأساسي) الفرق بين الـ Link في الطبقة الثانية والـ Link الموجّهة عملياً.
- [بنك أسئلة الموضوع 2.1.a في الإصدار 2.0](../../../questions/ccna-200-301-v2.0/2.1.a.yaml) (20 سؤالاً أصلياً، وتجده أيضاً في [محاكي الامتحان](../../../exam/index.html)). وللتدريب الإضافي من الإصدار 1.1: لهذا الموضوع بعد. الأقرب [بنك أسئلة الموضوع 1.4 في الإصدار 1.1](../../../questions/ccna-200-301-v1.1/1.4.yaml) عن مشكلات الـ Interfaces والـ Cables، و[بنك 2.1.c في الإصدار 1.1](../../../questions/ccna-200-301-v1.1/2.1.c.yaml) عن الاتصال بين الـ VLANs.
- [وحدة CCNA 07: Inter-VLAN Routing](../../../ccna/07-inter-vlan-routing/README.md) و[وحدة CCNA 03: Ethernet and Switching](../../../ccna/03-ethernet-and-switching/README.md) للشرح الكامل بالإنجليزية.
- أقسام مرتبطة في كتاب الإصدار 1.1: [1.1.b Switches الطبقة الثانية والثالثة](../ccna-200-301-v1.1/01-network-fundamentals.md#topic-1.1.b)، و[1.4 مشكلات الـ Interfaces والـ Cables](../ccna-200-301-v1.1/01-network-fundamentals.md#topic-1.4)، و[2.1.c الاتصال بين شبكات VLAN](../ccna-200-301-v1.1/02-network-access.md#topic-2.1.c).

<a id="topic-2.1.b"></a>
### 2.1.b — واجهات الـ Trunk بمعيار 802.1Q في الطبقة الثانية (Layer 2 802.1Q trunk interfaces)

#### الشرح

**الـ Trunk** Link في الطبقة الثانية تحمل Frames **عدة VLANs** على Cable واحد (أو على EtherChannel واحد). في سياق الهدف 2.1 هو الـ Link المعتادة بين Switch وSwitch حين يجب أن تمتد الـ VLANs بينهما، وبين Switch وRouter في تصميم **Router-on-a-stick** حيث يوجّه الـ Router بين VLANs عبر Interfaces فرعية، وبين الـ Switch وأي جهاز يحتاج أكثر من VLAN على Port واحد مثل الـ Server الافتراضي أو الـ Wireless LAN Controller.

كيف يعرف الـ Switch المستقبِل إلى أي VLAN ينتمي الـ Frame؟ بـ **الـ Tag** الذي يضيفه معيار **IEEE 802.1Q**. يُدخل الـ Switch المرسِل أربعة بايتات بين حقل عنوان المصدر (Source MAC) وحقل النوع (EtherType)، ثم يعيد حساب حقل التحقق FCS لأن الـ Frame تغير:

| الحقل | الطول | المحتوى |
|---|---|---|
| TPID (Tag Protocol Identifier) | 16 بت | القيمة `0x8100` وتعني «هذا Frame Tagged» |
| PCP (Priority Code Point) | 3 بت | أولوية الطبقة الثانية CoS من 0 إلى 7، والصوت عادةً 5 |
| DEI (Drop Eligible Indicator) | 1 بت | علامة «قابل للإسقاط عند الازدحام» |
| VID (VLAN Identifier) | 12 بت | رقم VLAN، ومن 1 إلى 4094 صالحة (0 و4095 محجوزان) |

12 بتاً تعطي 4096 قيمة، يُحجز منها اثنتان، فيبقى 4094 رقماً صالحاً. وبما أن الـ Tag يضيف أربعة بايتات، يصل الـ Frame الـ Tagged إلى 1522 بايتاً بدلاً من 1518، وتدعم الـ Switches ذلك تلقائياً.

**الشبكة الأصلية (Native VLAN)** هي الـ VLAN الوحيدة التي تُرسَل إطاراتها على الـ Trunk **Untagged**، والـ Frame غير الـ Tagged الذي يصل إلى Trunk Port يُنسب إليها. القيمة الافتراضية VLAN 1. يجب أن تتطابق في الطرفين، وإلا تسربت حركة VLAN إلى أخرى، ويكشف CDP هذا الخطأ برسالة `%CDP-4-NATIVE_VLAN_MISMATCH`. الممارسة الآمنة: اجعلها VLAN غير مستخدمة لأي جهاز (مثل 999)، أو اطلب Tag الأصلية أيضاً بالأمر العام `vlan dot1q tag native` على المنصات التي تدعمه، لتقليل خطر هجوم القفز بين الـ VLANs بالـ Tag المزدوج (Double tagging).

**قائمة الشبكات المسموح بها (Allowed VLAN list)** تحدد أي VLANs يحملها الـ Trunk. الافتراضي كل الأرقام من 1 إلى 4094. والأوامر:

- `switchport trunk allowed vlan 10,20,99` يستبدل القائمة كاملة بهذه الأرقام.
- `switchport trunk allowed vlan add 30` يضيف دون مسح.
- `switchport trunk allowed vlan remove 20` يحذف رقماً.
- `switchport trunk allowed vlan except 1-9` و`all` و`none` للحالات الخاصة.

**التفاوض الديناميكي DTP (Dynamic Trunking Protocol)** بروتوكول خاص بـ Cisco يتفاوض به اثنان من الـ Ports على أن يصبحا Trunk. أوضاع الـ Port:

| وضع الـ Port | السلوك |
|---|---|
| `switchport mode access` | وصول دائماً |
| `switchport mode trunk` | Trunk دائماً، ويرسل رسائل DTP ما لم يُضف `switchport nonegotiate` |
| `switchport mode dynamic desirable` | يبادر بطلب الـ Trunk |
| `switchport mode dynamic auto` | يقبل الـ Trunk إذا طلبه الطرف الآخر فقط |

النتيجة: `auto` مع `auto` = وصول (لا أحد يبادر)، و`desirable` مع `auto` أو `desirable` أو `trunk` = Trunk، و`trunk` مع `auto` = Trunk، و`trunk` مع `access` = Link معطوبة غير متسقة. الوضع الافتراضي في كثير من Switches Catalyst هو `dynamic auto`، ويختلف حسب المنصة. التوصية المهنية: ثبّت كل Port يدوياً (`trunk` أو `access`) وأوقف DTP بـ `switchport nonegotiate` على الـ Trunk.

**الـ Encapsulation.** المنصات القديمة التي تدعم ISL أيضاً تطلب `switchport trunk encapsulation dot1q` قبل `switchport mode trunk`، وإلا ظهر خطأ يقول إن الوضع التلقائي للـ Encapsulation لا يمكن أن يكون Trunk. أما الـ Switches الحديثة مثل Catalyst 9000 فتدعم 802.1Q فقط، ولا تحتاج الأمر.

**مع الـ Router** يكون الطرف المقابل Interfaces فرعية: `interface Gi0/0/1.10` ثم `encapsulation dot1Q 10` ثم العنوان. وللشبكة الأصلية على الـ Router `encapsulation dot1Q 99 native`، أو يوضع عنوانها على الـ Interface الفيزيائية نفسها.

#### مثال عملي

Trunk بين ASW1 وDSW1 يحمل VLANs 10 و20 و99 (إدارة)، والأصلية 999 غير مستخدمة.

```text
ASW1(config)# vlan 999
ASW1(config-vlan)# name NATIVE-UNUSED
ASW1(config-vlan)# exit
ASW1(config)# interface GigabitEthernet1/0/49
ASW1(config-if)# description TO-DSW1-Gi1/0/1
ASW1(config-if)# switchport mode trunk
ASW1(config-if)# switchport nonegotiate
ASW1(config-if)# switchport trunk native vlan 999
ASW1(config-if)# switchport trunk allowed vlan 10,20,99
ASW1(config-if)# end
! (الإعداد نفسه على DSW1 Gi1/0/1)

ASW1# show interfaces trunk

Port        Mode         Encapsulation  Status        Native vlan
Gi1/0/49    on           802.1q         trunking      999

Port        Vlans allowed on trunk
Gi1/0/49    10,20,99

Port        Vlans allowed and active in management domain
Gi1/0/49    10,20,99

Port        Vlans in spanning tree forwarding state and not pruned
Gi1/0/49    10,20,99
```

المخرجات تمثيلية. اقرأ الأقسام الأربعة بالترتيب: الأول يؤكد الوضع `on` (ثابت) والحالة `trunking` والأصلية 999. الثاني القائمة المسموح بها كما كتبتها. الثالث يحذف منها كل VLAN غير موجودة في قاعدة بيانات الـ Switch؛ فإذا كتبت 30 في القائمة ولم تُنشئ VLAN 30 لن تظهر هنا. الرابع يحذف ما حجبته STP أو ما قلّمته (Pruning) VTP. الـ VLAN التي تختفي بين قسم وآخر تخبرك بمكان المشكلة.

إذا كان الطرف الآخر Router (Router-on-a-stick):

```text
R1(config)# interface GigabitEthernet0/0/1.10
R1(config-subif)# encapsulation dot1Q 10
R1(config-subif)# ip address 10.10.10.1 255.255.255.0
R1(config-subif)# interface GigabitEthernet0/0/1.999
R1(config-subif)# encapsulation dot1Q 999 native
R1(config-subif)# interface GigabitEthernet0/0/1
R1(config-if)# no shutdown
```

```mermaid
flowchart LR
    PC10["PC VLAN 10"] --- ASW1
    ASW1["ASW1"] -- "802.1Q trunk<br/>allowed 10,20,99 - native 999" --- DSW1["DSW1"]
    DSW1 -- "Trunk to subinterfaces<br/>Gi0/0/1.10 / .20 / .99" --- R1["R1 (ROAS)"]
```

#### الأخطاء الشائعة

- **`allowed vlan` بدلاً من `allowed vlan add`**: إضافة VLAN جديدة تمسح القائمة القديمة فتنقطع كل الشبكات الأخرى فوراً.
- **عدم تطابق الأصلية** بين الطرفين: رسائل CDP المتكررة، وتسرب حركة بين VLANين، وأحياناً حجب STP للـ Port بحالة عدم اتساق في PVST+.
- **ترك الـ Ports الاثنين على `dynamic auto`**: لا يتشكل Trunk ويبقيان منفذي وصول في VLAN 1.
- **`trunk` في طرف و`access` في الآخر**: كل طرف يفسر الـ Frames بطريقة مختلفة.
- **نسيان إنشاء الـ VLAN على الـ Switch الوسيط**: تظهر في «allowed» ولا تظهر في «allowed and active».
- **رقم خاطئ في `encapsulation dot1Q`** على الـ Interface الفرعية للـ Router، فلا تصل الحركة رغم صحة العنوان.

#### استكشاف الأعطال

1. `show interfaces trunk` على الطرفين: هل الـ Port موجود أصلاً؟ إن غاب فهو ليس Trunk. ثم قارن الأصلية والقوائم الأربع.
2. `show interfaces <if> switchport`: `Administrative Mode` و`Operational Mode` و`Negotiation of Trunking` و`Trunking Native Mode VLAN`.
3. `show vlan brief`: هل الـ VLAN موجودة على كل Switch في المسار؟ (Ports الـ Trunk لا تظهر في هذا الجدول، وهذا طبيعي.)
4. `show cdp neighbors detail` أو `show logging | include NATIVE`: رسائل عدم تطابق الأصلية.
5. `show spanning-tree vlan <id>`: هل الـ Port في حالة `FWD` لهذه الـ VLAN أم محجوب؟
6. على الـ Router: `show running-config interface Gi0/0/1.10` و`show ip interface brief` للتأكد من أن الـ Interface الأم `up`.

#### نقاط مهمة للامتحان

- Tag 802.1Q طوله **4 بايتات**: TPID = `0x8100`، وPCP ثلاث بتات، وDEI بت واحد، وVID اثنتا عشرة بتاً.
- الأصلية **Untagged** وافتراضيها VLAN 1، ويجب أن تتطابق في الطرفين.
- `dynamic auto` + `dynamic auto` لا يكوّن Trunk؛ أي طرف `desirable` أو `trunk` مع `auto` يكوّنه.
- `switchport trunk allowed vlan add` يضيف، والصيغة دون `add` تستبدل القائمة.
- `show interfaces trunk` يعرض أربعة أقسام؛ الـ Port الذي لا يظهر فيه ليس Trunk.
- على الـ Router: `encapsulation dot1Q <vlan>` لكل Interface فرعية، و`native` للأصلية.

#### أسئلة مراجعة

1. الـ Ports الاثنان بين اثنين من الـ Switches جديدين على الإعداد الافتراضي `dynamic auto`. ما حالة الـ Link؟ وما أقل تعديل لتصبح Trunk؟
   <details><summary>الإجابة</summary>تبقى Link وصول في VLAN 1 لأن أياً من الطرفين لا يبادر. يكفي جعل أحدهما `switchport mode trunk` أو `dynamic desirable`، والأفضل تثبيت الطرفين على `trunk` مع `nonegotiate`.</details>
2. على Trunk قائم يحمل 10 و20 كتب زميلك `switchport trunk allowed vlan 30`. ماذا حدث؟
   <details><summary>الإجابة</summary>استُبدلت القائمة فصار الـ Trunk يحمل VLAN 30 فقط، وانقطعت 10 و20. كان الصحيح `switchport trunk allowed vlan add 30`.</details>
3. يظهر VLAN 40 في قسم «Vlans allowed on trunk» ولا يظهر في «allowed and active in management domain». ما السبب؟
   <details><summary>الإجابة</summary>VLAN 40 غير موجودة (أو غير نشطة) في قاعدة VLAN على هذا الـ Switch. الحل إنشاؤها بالأمر `vlan 40`.</details>
4. لماذا يُنصح بجعل الشبكة الأصلية VLAN غير مستخدمة؟
   <details><summary>الإجابة</summary>لأن إطاراتها تمر Untagged، فلو كانت هي شبكة المستخدمين يمكن لمهاجم إرسال Frame بوسمين يُنزع الخارجي منهما فيصل الداخلي إلى VLAN أخرى (Double tagging). جعلها VLAN لا يستخدمها أي جهاز يعطّل هذا الأسلوب ويمنع التسرب العرضي.</details>
5. كم بايتاً يضيف Tag 802.1Q إلى الـ Frame، وأين يوضع؟
   <details><summary>الإجابة</summary>أربعة بايتات بعد عنوان المصدر وقبل حقل النوع EtherType، ويُعاد حساب FCS.</details>
6. في Router-on-a-stick يصل جهاز VLAN 20 إلى بوابته ولا يصل جهاز VLAN 10، والـ Interface الفرعية `.10` عنوانها صحيح. ما الذي تفحصه؟
   <details><summary>الإجابة</summary>رقم `encapsulation dot1Q` على الـ Interface الفرعية `.10` (قد يكون 100 مثلاً)، ووجود VLAN 10 في قائمة السماح على Trunk الـ Switch المواجه للـ Router.</details>

#### اللابات وبنك الأسئلة

- [Lab 06-01: VLANs, Access Ports and 802.1Q Trunking](../../../ccna/06-vlans-and-trunking/labs/ccna-lab-06-01-vlans-trunking/README.md) — المستوى الأساسي.
- [Lab 06-04: The Default VLAN - Inventory, Behaviour and Migration off VLAN 1](../../../ccna/06-vlans-and-trunking/labs/ccna-lab-06-04-default-vlan-migration/README.md) — المستوى الأساسي.
- [Lab 07-01: Router-on-a-Stick Inter-VLAN Routing](../../../ccna/07-inter-vlan-routing/labs/ccna-lab-07-01-router-on-a-stick/README.md) — المستوى الأساسي.
- [Lab 06-02: VTP Domains, Voice VLAN and a Dedicated Management VLAN](../../../ccna/06-vlans-and-trunking/labs/ccna-lab-06-02-vtp-voice-management-vlan/README.md) — المستوى المتوسط.
- [Lab 07-02: Inter-VLAN Routing on a Multilayer Switch with SVIs and a Routed Uplink](../../../ccna/07-inter-vlan-routing/labs/ccna-lab-07-02-multilayer-switch-svi/README.md) — المستوى المتوسط.
- [Lab 08-02: LACP, PAgP and Static EtherChannel (Layer 2 and Layer 3)](../../../ccna/08-stp-and-etherchannel/labs/ccna-lab-08-02-lacp-etherchannel/README.md) — المستوى المتوسط.
- [Lab 06-03: Multi-Switch VLAN and Trunk Fault Hunt](../../../ccna/06-vlans-and-trunking/labs/ccna-lab-06-03-multi-switch-vlan-fault-hunt/README.md) — المستوى المتقدم.
- [Lab 06-05: Finishing a Half-Done VLAN 1 Cutover - Audit, Fault Hunt and Runbook](../../../ccna/06-vlans-and-trunking/labs/ccna-lab-06-05-vlan1-cutover-fault-hunt/README.md) — المستوى المتقدم.
- [Lab 07-03: Inter-VLAN Routing Fault Hunt - ROAS, SVIs and DHCP Relay](../../../ccna/07-inter-vlan-routing/labs/ccna-lab-07-03-inter-vlan-fault-hunt/README.md) — المستوى المتقدم.
- [Lab 16-01: Structured multi-fault troubleshooting across Layers 1 to 4](../../../ccna/16-network-troubleshooting/labs/ccna-lab-16-01-multi-fault-troubleshooting/README.md) — المستوى المتقدم.
- [بنك أسئلة الموضوع 2.1.b في الإصدار 2.0](../../../questions/ccna-200-301-v2.0/2.1.b.yaml) (20 سؤالاً أصلياً، وتجده أيضاً في [محاكي الامتحان](../../../exam/index.html)). وللتدريب الإضافي من الإصدار 1.1: بنوك الإصدار 1.1: [2.2.a Ports الـ Trunk](../../../questions/ccna-200-301-v1.1/2.2.a.yaml) و[2.2.b معيار 802.1Q](../../../questions/ccna-200-301-v1.1/2.2.b.yaml) و[2.2.c الشبكة الأصلية](../../../questions/ccna-200-301-v1.1/2.2.c.yaml)، ويمكن حلها في [محاكي الامتحانات](../../../exam/index.html).
- [وحدة CCNA 06: VLANs and Trunking](../../../ccna/06-vlans-and-trunking/README.md) و[وحدة CCNA 07: Inter-VLAN Routing](../../../ccna/07-inter-vlan-routing/README.md).
- أقسام مرتبطة: [2.2.a](../ccna-200-301-v1.1/02-network-access.md#topic-2.2.a) و[2.2.b](../ccna-200-301-v1.1/02-network-access.md#topic-2.2.b) و[2.2.c](../ccna-200-301-v1.1/02-network-access.md#topic-2.2.c) في كتاب الإصدار 1.1، و[استكشاف أعطال الـ Trunk في كتاب ENCOR 3.1.a](../encor-350-401-v1.2/03-infrastructure.md#topic-3.1.a).

<a id="topic-2.1.c"></a>
### 2.1.c — قنوات EtherChannel بـ LACP في الطبقتين الثانية والثالثة (Layer 2/Layer 3 LACP port-channel/EtherChannel)

#### الشرح

حين تربط اثنين من الـ Switches بكابلين أو أكثر لزيادة السعة والتكرار، تحجب STP كل الـ Links إلا واحدة كي تمنع الـ Loop، فتضيع السعة الإضافية. **EtherChannel** (وتسميه المعايير **تجميع الـ Links Link Aggregation** في IEEE 802.3ad ثم 802.1AX) يجمع عدة Ports فيزيائية في Interface منطقية واحدة اسمها **Port-channel**. ترى STP والـ Routing Protocols Interface واحدة، فلا يُحجب شيء، وإذا تعطل عضو تنتقل حركته إلى بقية الأعضاء دون إعادة حساب الشجرة.

**بروتوكولات التفاوض:**

| الطريقة | الأوضاع | متى تتكون القناة |
|---|---|---|
| **LACP** (معيار IEEE، مطلوب في هذا الهدف) | `active` يرسل رسائل LACPDU ويبادر، `passive` يرد فقط | active مع active، أو active مع passive. أما passive مع passive فلا تتكون |
| PAgP (خاص بـ Cisco) | `desirable` يبادر، `auto` يرد | desirable مع desirable أو auto. auto مع auto لا تتكون |
| ثابت (Static) | `on` | on مع on فقط، دون أي تفاوض |

يُفضَّل LACP لأنه معيار تفهمه أجهزة كل الشركات (Servers وFirewalls وSwitches أخرى)، ولأنه يكتشف الأخطاء: إذا وُصل Cable بـ Switch خاطئ أو اختلف إعداد عضو، لا يدخل العضو في القناة. الوضع `on` لا يتحقق من شيء، فالخطأ فيه قد ينتج Loop.

**حدود LACP:** يمكن أن يتفاوض حتى 16 Port، منها 8 نشطة كحد أقصى في أغلب Switches Catalyst، والباقي في حالة احتياط ساخن (Hot-standby) تنتقل إلى النشاط إذا تعطل عضو. لكل نظام **أولوية نظام LACP** (System priority، افتراضيها 32768) ولكل Port **أولوية Port** (Port priority، افتراضيها 32768)؛ القيمة الأقل أفضل، وتحدد أي الـ Ports تكون نشطة حين يزيد العدد على الحد. وتُرسل رسائل LACPDU كل 30 ثانية في الوضع البطيء الافتراضي، أو كل ثانية مع `lacp rate fast` على المنصات التي تدعمه.

**شروط التطابق بين الأعضاء:** يجب أن تكون كل الـ Ports الأعضاء في القناة متطابقة في السرعة وDuplex، وفي نوع الـ Port (وصول أو Trunk أو موجّه)، وفي VLAN الوصول، أو في الشبكة الأصلية وقائمة السماح إن كانت Trunk. العضو المختلف يظهر بحالة **معلّق (suspended)** ولا يحمل حركة.

**الطبقة الثانية مقابل الطبقة الثالثة:**

- **EtherChannel في الطبقة الثانية:** الـ Ports الأعضاء Switchports، وتصبح الـ Interface `Port-channel` Trunk Port أو Access Port. هو الشائع بين Switch الوصول وSwitch التوزيع، ونحو الـ Servers.
- **EtherChannel في الطبقة الثالثة:** الأعضاء والـ Interface المنطقية كلها `no switchport`، والعنوان يوضع على `interface Port-channel` فقط. هو الشائع بين التوزيع والنواة، ونحو الـ Router أو الـ Firewall. ترتيب الإعداد مهم: اجعل الـ Ports الفيزيائية موجّهة (`no switchport`) **قبل** `channel-group`، كي تُنشأ الـ Interface المنطقية موجّهة كذلك، ثم ضع العنوان على `Port-channel`.

**الـ Load balancing:** لا يقسم EtherChannel الـ Packet الواحدة على عدة Cables، بل يحسب **دالة تجزئة (Hash)** من حقول مثل عناوين MAC أو IP أو الـ Ports، ويرسل كل تدفق (Flow) على عضو واحد. لذلك لا يتجاوز تدفق واحد سرعة Cable واحد، وقد يكون التوزيع غير متساوٍ إذا كانت الحركة كلها بين عنوانين فقط. تختار الطريقة بالأمر العام `port-channel load-balance` (مثل `src-dst-ip`) وتراها بـ `show etherchannel load-balance`. الطريقة الافتراضية تختلف حسب المنصة.

**قيود التصميم:** يجب أن تنتهي الأعضاء كلها على جهاز منطقي واحد في الطرف الآخر. يمكن توزيعها على أعضاء Packet Switches واحدة (Cross-stack EtherChannel) أو على اثنين من الـ Switches يعملان كجهاز منطقي واحد بتقنيات مثل StackWise Virtual، أما اثنان من الـ Switches مستقلان تماماً فلا يكوّنان مع طرف ثالث قناة واحدة.

#### مثال عملي

EtherChannel في الطبقة الثانية (Trunk) بين ASW1 وDSW1 باثنين من الـ Ports، وEtherChannel في الطبقة الثالثة بين DSW1 والنواة CORE1.

```text
! Layer 2 LACP على ASW1 (والإعداد المقابل على DSW1)
ASW1(config)# interface range GigabitEthernet1/0/49 - 50
ASW1(config-if-range)# channel-group 1 mode active
Creating a port-channel interface Port-channel 1
ASW1(config-if-range)# exit
ASW1(config)# interface Port-channel1
ASW1(config-if)# switchport mode trunk
ASW1(config-if)# switchport trunk native vlan 999
ASW1(config-if)# switchport trunk allowed vlan 10,20,99

! Layer 3 LACP على DSW1 (والإعداد المقابل على CORE1 بالعنوان 10.0.1.2)
DSW1(config)# interface range TenGigabitEthernet1/1/1 - 2
DSW1(config-if-range)# no switchport
DSW1(config-if-range)# channel-group 2 mode active
DSW1(config-if-range)# exit
DSW1(config)# interface Port-channel2
DSW1(config-if)# ip address 10.0.1.1 255.255.255.252

DSW1# show etherchannel summary
Flags:  D - down        P - bundled in port-channel
        I - stand-alone s - suspended
        H - Hot-standby (LACP only)
        R - Layer3      S - Layer2
        U - in use      f - failed to allocate aggregator
...
Group  Port-channel  Protocol    Ports
------+-------------+-----------+-----------------------------------------------
1      Po1(SU)         LACP      Gi1/0/1(P)      Gi1/0/2(P)
2      Po2(RU)         LACP      Te1/1/1(P)      Te1/1/2(P)
```

المخرجات تمثيلية مختصرة. `SU` تعني قناة في الطبقة الثانية قيد الاستخدام، و`RU` قناة موجّهة قيد الاستخدام، و`(P)` بجانب كل عضو تعني أنه مجمّع فعلاً. لو رأيت `(I)` فالعضو يعمل منفرداً لأن الطرف الآخر لا يتفاوض، ولو رأيت `(s)` فهو معلّق لعدم تطابق إعداده، و`(SD)` تعني أن القناة نفسها متوقفة.

```mermaid
flowchart LR
    ASW1["ASW1"] == "Po1 L2 trunk (LACP)<br/>2 x 1G" === DSW1["DSW1"]
    DSW1 == "Po2 L3 routed (LACP)<br/>2 x 10G - 10.0.1.0/30" === CORE1["CORE1"]
```

#### الأخطاء الشائعة

- **`passive` في الطرفين**: لا يبادر أحد، فلا تتكون القناة وتعمل الـ Ports منفردة `(I)`.
- **وضع LACP في طرف وPAgP أو `on` في الآخر**: البروتوكولان لا يتفاهمان.
- **تعديل إعداد Trunk على Port عضو واحد** بدلاً من `Port-channel`، فيختلف عن بقية الأعضاء ويُعلَّق.
- **`channel-group` قبل `no switchport`** في القناة الموجّهة، فتُنشأ `Port-channel` في الطبقة الثانية وتختلف عن الأعضاء.
- **توقع أن تدفقاً واحداً يستخدم سرعة القناة كلها.**
- **توصيل الأعضاء باثنين من الـ Switches مستقلين** في الطرف الآخر دون تقنية تجعلهما جهازاً واحداً.

#### استكشاف الأعطال

1. `show etherchannel summary`: حالة القناة (`SU`/`RU`/`SD`) وحالة كل عضو (`P`/`I`/`s`/`D`/`H`).
2. `show etherchannel <n> detail` أو `show lacp neighbor`: هل يرى الـ Switch LACP Neighbor على كل عضو؟ وما وضعه (Active/Passive)؟
3. `show interfaces <member> switchport` و`show running-config interface <member>` لكل عضو: هل الإعداد متطابق؟
4. `show interfaces status`: سرعة كل عضو وDuplex.
5. `show logging`: رسائل مثل تعليق العضو لعدم التوافق.
6. `show spanning-tree vlan <id>`: يجب أن يظهر `Po1` وحده وليس الـ Ports الفيزيائية.

#### نقاط مهمة للامتحان

- LACP معيار IEEE 802.3ad/802.1AX بوضعين: `active` و`passive`؛ passive + passive لا تكوّن قناة.
- PAgP خاص بـ Cisco: `desirable` و`auto`؛ والوضع `on` بلا تفاوض ويعمل مع `on` فقط.
- حتى 8 أعضاء نشطة في القناة، ويمكن لـ LACP إضافة أعضاء احتياط ساخن.
- القناة الموجّهة: `no switchport` على الأعضاء أولاً، والعنوان على `interface Port-channel`.
- في `show etherchannel summary`: `S` طبقة ثانية، و`R` طبقة ثالثة، و`U` قيد الاستخدام، و`P` عضو مجمّع، و`I` منفرد، و`s` معلّق.
- التوزيع بالتجزئة لكل تدفق، ويُضبط بـ `port-channel load-balance`.

#### أسئلة مراجعة

1. ضبطت ASW1 على `mode passive`، وزميلك ضبط DSW1 على `mode passive` أيضاً. ما النتيجة، وكيف تصلحها بأقل تغيير؟
   <details><summary>الإجابة</summary>لا تتكون القناة لأن أياً منهما لا يرسل LACPDU ليبدأ التفاوض، ويعمل كل Port منفرداً وتحجب STP أحدهما. يكفي جعل أحد الطرفين `active`.</details>
2. في `show etherchannel summary` ظهر `Gi1/0/2(s)` بينما `Gi1/0/1(P)`. ماذا تفحص؟
   <details><summary>الإجابة</summary>عدم تطابق إعداد `Gi1/0/2` مع بقية الأعضاء: السرعة أو Duplex أو وضع الـ Port أو الأصلية أو قائمة السماح. قارن `show running-config interface` للعضوين واجعل الإعداد على `Port-channel` فقط.</details>
3. لماذا تضع العنوان على `Port-channel2` وليس على الـ Ports الفيزيائية في القناة الموجّهة؟
   <details><summary>الإجابة</summary>لأن الـ Interface المنطقية هي التي تمثل الـ Link كلها في الطبقة الثالثة. الـ Ports الأعضاء مجرد ناقلات فيزيائية لها، ووضع عنوان عليها يجعلها Interfaces مستقلة خارج القناة.</details>
4. قناة من أربعة Cables 1 جيجابت، وBackup واحد بين اثنين من الـ Servers يبلغ نحو 1 جيجابت فقط. لماذا؟
   <details><summary>الإجابة</summary>لأن EtherChannel يوزع لكل تدفق بالتجزئة؛ التدفق الواحد بين عنوانين ثابتين يمر دائماً على عضو واحد، فحده سرعة Cable واحد.</details>
5. لماذا يُفضَّل LACP على الوضع `on` حتى لو كان الطرفان من Cisco؟
   <details><summary>الإجابة</summary>لأن LACP يتحقق من أن كل الأعضاء متصلة بالجهاز نفسه بإعداد متوافق، ويستبعد العضو الخاطئ، بينما `on` يجمّع دون تحقق فقد يُحدث Loop أو فقداً للحركة عند خطأ التوصيل.</details>
6. Packet تحتاج إلى 10 Cables بين اثنين من الـ Switches بـ LACP. كم Cable يحمل الحركة فعلاً على أغلب Switches Catalyst؟ وماذا يحدث للباقي؟
   <details><summary>الإجابة</summary>8 نشطة كحد أقصى، واثنان في حالة احتياط ساخن (`H`) ينتقل أحدهما إلى النشاط عند تعطل عضو نشط. أولوية الـ Port والنظام تحدد أيها نشط.</details>

#### اللابات وبنك الأسئلة

- [Lab 08-04: First LACP Bundles - Layer 2 Trunk and Layer 3 Routed EtherChannel from Scratch](../../../ccna/08-stp-and-etherchannel/labs/ccna-lab-08-04-first-lacp-bundles/README.md) — المستوى الأساسي.
- [Lab 08-02: LACP, PAgP and Static EtherChannel (Layer 2 and Layer 3)](../../../ccna/08-stp-and-etherchannel/labs/ccna-lab-08-02-lacp-etherchannel/README.md) — المستوى المتوسط.
- [Lab 08-03: Redundant Layer 2 Design - Failure Drills and Latent-Fault Analysis](../../../ccna/08-stp-and-etherchannel/labs/ccna-lab-08-03-l2-failure-analysis/README.md) — المستوى المتقدم.
- [بنك أسئلة الموضوع 2.1.c في الإصدار 2.0](../../../questions/ccna-200-301-v2.0/2.1.c.yaml) (20 سؤالاً أصلياً، وتجده أيضاً في [محاكي الامتحان](../../../exam/index.html)). وللتدريب الإضافي من الإصدار 1.1: [بنك أسئلة الموضوع 2.4 في الإصدار 1.1](../../../questions/ccna-200-301-v1.1/2.4.yaml) (EtherChannel وLACP) في [محاكي الامتحانات](../../../exam/index.html).
- [وحدة CCNA 08: STP and EtherChannel](../../../ccna/08-stp-and-etherchannel/README.md).
- أقسام مرتبطة: [2.4 في كتاب الإصدار 1.1](../ccna-200-301-v1.1/02-network-access.md#topic-2.4)، و[استكشاف أعطال EtherChannel في كتاب ENCOR 3.1.b](../encor-350-401-v1.2/03-infrastructure.md#topic-3.1.b).

<a id="topic-2.1.d"></a>
### 2.1.d — الواجهة الافتراضية للـ VLAN (Switch virtual interface (SVI))

#### الشرح

**الـ Interface الافتراضية للـ Switch (Switch Virtual Interface — SVI)** Interface منطقية في الطبقة الثالثة تمثل VLAN كاملة داخل الـ Switch. تُنشأ بالأمر `interface vlan <id>`، ويوضع عليها عنوان IP، فتصبح «باب» الـ Switch إلى تلك الـ VLAN. وتظهر في سياق الهدف 2.1 بدورين:

1. **Interface إدارة على Switch الطبقة الثانية.** Switch الوصول لا يوجّه، لكنه يحتاج عنواناً كي تدخل إليه بـ SSH وترسل منه سجلات Syslog وبيانات SNMP. يوضع هذا العنوان على SVI واحدة في VLAN الإدارة (مثل VLAN 99)، ويُضاف `ip default-gateway` كي يرد الـ Switch على أجهزة خارج تلك الشبكة. لا يحتاج الـ Switch هنا `ip routing`، بل إن `ip default-gateway` لا يُستخدم إذا كان التوجيه مفعلاً.
2. **Default Gateway للأجهزة على Switch متعدد الطبقات.** لكل VLAN مستخدمين SVI يحمل عنوان الـ Gateway (مثل `10.10.10.1/24` لـ VLAN 10)، ومع `ip routing` يوجّه الـ Switch بين الـ VLANs بسرعة الـ Hardware دون الحاجة إلى Router خارجي. هذا هو البديل الحديث لتصميم Router-on-a-stick.

**متى تكون SVI في حالة `up/up`؟** هذه القاعدة (وتسمى Autostate) من أكثر ما يُسأل عنه:

- يجب أن تكون الـ VLAN **موجودة ونشطة** في قاعدة VLAN على الـ Switch نفسه. إنشاء `interface vlan 30` لا ينشئ VLAN 30.
- يجب أن يكون في الـ VLAN **Port واحد على الأقل في الطبقة الثانية حالته up وفي حالة إرسال STP (Forwarding)**، سواء كان Access Port أو Trunk يحمل تلك الـ VLAN.
- يجب ألا تكون الـ SVI نفسها مغلقة بـ `shutdown`. في بعض المنصات تُنشأ الـ SVI الجديدة مغلقة إدارياً، فاكتب `no shutdown` دائماً.

إذا اختفى آخر Port نشط في الـ VLAN تنتقل الـ SVI إلى `up/down` ويُسحب مسارها المتصل من الـ Routing Table. هذا سلوك مقصود يمنع الـ Switch من الإعلان عن شبكة لا يصل إليها أحد.

**مقارنة بين SVI والـ Routed port:**

| المعيار | SVI | Port موجّه |
|---|---|---|
| ما يمثله | VLAN كاملة قد تمتد عبر عدة Ports وSwitches | Link فيزيائية واحدة |
| الإنشاء | `interface vlan 10` | `no switchport` على Port فيزيائي |
| شرط التشغيل | VLAN موجودة + Port نشط فيها | الـ Cable متصل والطرف الآخر يعمل |
| STP | الـ VLAN التي يمثلها تشارك في STP | لا يشارك في STP |
| الاستخدام المعتاد | Gateway للأجهزة، وعنوان إدارة | Link بين التوزيع والنواة أو نحو الـ Router |

**خدمات تُضبط على SVI عادةً:** `ip helper-address` لتمرير طلبات DHCP إلى Server في شبكة أخرى (الهدف 1.7)، والـ ACL، وبروتوكولات تكرار الـ Gateway HSRP/VRRP (الهدف 3.4) حين يكون لدينا Switch توزيع. وتذكّر أن SVI VLAN 1 موجودة في الإعداد الافتراضي لكل Switch، والممارسة الآمنة إغلاقها ونقل الإدارة إلى VLAN مخصصة.

#### مثال عملي

**Switch وصول (طبقة ثانية) — عنوان إدارة:**

```text
ASW1(config)# vlan 99
ASW1(config-vlan)# name MGMT
ASW1(config-vlan)# exit
ASW1(config)# interface vlan 99
ASW1(config-if)# ip address 10.99.0.11 255.255.255.0
ASW1(config-if)# no shutdown
ASW1(config-if)# exit
ASW1(config)# ip default-gateway 10.99.0.1
ASW1(config)# interface vlan 1
ASW1(config-if)# shutdown
```

**Switch توزيع (متعدد الطبقات) — Gateways VLANs 10 و20 و99:**

```text
DSW1(config)# ip routing
DSW1(config)# interface vlan 10
DSW1(config-if)# ip address 10.10.10.1 255.255.255.0
DSW1(config-if)# ip helper-address 10.200.0.10
DSW1(config-if)# no shutdown
DSW1(config-if)# interface vlan 20
DSW1(config-if)# ip address 10.10.20.1 255.255.255.0
DSW1(config-if)# no shutdown
DSW1(config-if)# interface vlan 99
DSW1(config-if)# ip address 10.99.0.1 255.255.255.0
DSW1(config-if)# no shutdown
DSW1(config-if)# end
DSW1# show ip interface brief | include Vlan
Vlan10                 10.10.10.1      YES manual up                    up
Vlan20                 10.10.20.1      YES manual up                    up
Vlan99                 10.99.0.1       YES manual up                    up
DSW1# show ip route connected
C        10.10.10.0/24 is directly connected, Vlan10
C        10.10.20.0/24 is directly connected, Vlan20
C        10.99.0.0/24 is directly connected, Vlan99
```

المخرجات تمثيلية مختصرة. كل SVI في حالة `up/up` لأن الـ VLAN موجودة وفيها Port نشط (Trunk نحو ASW1 يحملها). ولو أضفت `interface vlan 30` دون إنشاء VLAN 30 لظهرت `down/down`.

```mermaid
flowchart TB
    subgraph DSW1["DSW1 - ip routing"]
        S10["SVI Vlan10<br/>10.10.10.1/24"]
        S20["SVI Vlan20<br/>10.10.20.1/24"]
        S99["SVI Vlan99<br/>10.99.0.1/24"]
    end
    DSW1 -- "Trunk 10,20,99" --- ASW1["ASW1<br/>SVI Vlan99 10.99.0.11<br/>ip default-gateway 10.99.0.1"]
    ASW1 --- PC10["PC VLAN 10<br/>GW 10.10.10.1"]
    ASW1 --- PC20["PC VLAN 20<br/>GW 10.10.20.1"]
```

#### الأخطاء الشائعة

- **إنشاء SVI دون إنشاء الـ VLAN**، فتبقى `down/down`.
- **نسيان `no shutdown`** على الـ SVI في المنصات التي تنشئها مغلقة.
- **عدم وجود أي Port نشط في الـ VLAN** (مثلاً الـ VLAN غير مسموح بها على الـ Trunk)، فتبقى الـ SVI `up/down`.
- **نسيان `ip default-gateway`** على Switch الطبقة الثانية: يمكن الوصول إليه من الشبكة نفسها فقط.
- **نسيان `ip routing`** على Switch التوزيع: الأجهزة تصل إلى بوابتها لكن لا تعبر إلى VLAN أخرى.
- **ترك SVI VLAN 1 بعنوان مفتوحة** على كل الـ Switches.

#### استكشاف الأعطال

1. `show ip interface brief | include Vlan`: الحالة في الطبقتين لكل SVI.
2. إذا كانت `down/down` أو `up/down`: `show vlan brief` (هل الـ VLAN موجودة و`active`؟)، ثم `show interfaces trunk` و`show spanning-tree vlan <id>` (هل يوجد Port في حالة FWD يحملها؟).
3. `show running-config | include ip routing|default-gateway`: الأمر الصحيح لنوع الـ Switch.
4. `show ip route`: هل تظهر الشبكات المتصلة لكل SVI؟
5. من جهاز المستخدم: ping إلى الـ Gateway ثم إلى SVI في VLAN أخرى ثم إلى جهاز في VLAN أخرى، لتعرف أين يتوقف المسار.
6. مشكلات DHCP: `show running-config interface vlan 10` للتأكد من `ip helper-address`.

#### نقاط مهمة للامتحان

- SVI تُنشأ بـ `interface vlan <id>` وتمثل الـ VLAN كلها في الطبقة الثالثة.
- لتكون `up/up`: VLAN موجودة ونشطة، وPort واحد على الأقل فيها up وفي حالة Forwarding، والـ SVI غير مغلقة.
- Switch الطبقة الثانية: SVI إدارة + `ip default-gateway`. الـ Switch متعدد الطبقات: SVIs + `ip routing`.
- SVI هي الحل المعتاد للتوجيه بين VLANs على Switch متعدد الطبقات، وRouter-on-a-stick هو البديل بالـ Router.
- `ip helper-address` على SVI يمرر طلبات DHCP إلى Server في شبكة أخرى.

#### أسئلة مراجعة

1. أنشأت `interface vlan 50` وأعطيتها عنواناً و`no shutdown`، لكنها `down/down`. ما أول أمر تكتبه؟
   <details><summary>الإجابة</summary>`show vlan brief`: الأرجح أن VLAN 50 غير موجودة في قاعدة VLAN. إنشاء الـ SVI لا ينشئ الـ VLAN، فأنشئها بـ `vlan 50`.</details>
2. VLAN 40 موجودة وSVI 40 حالتها `up/down`. ما السبب المحتمل؟
   <details><summary>الإجابة</summary>لا يوجد أي Port في الطبقة الثانية نشط وفي حالة Forwarding ينتمي إلى VLAN 40: لا Access Port متصل فيها، أو أنها غير مسموح بها على الـ Trunk.</details>
3. يمكنك فتح SSH إلى Switch الوصول من حاسوب في VLAN الإدارة، ولا يمكنك ذلك من مكتب في فرع آخر. ما الأمر الناقص على الأرجح؟
   <details><summary>الإجابة</summary>`ip default-gateway` على Switch الطبقة الثانية، فهو لا يعرف كيف يرسل الرد إلى شبكة خارج شبكته.</details>
4. ما الفرق بين وضع عنوان الـ Gateway على SVI ووضعه على Port موجّه؟
   <details><summary>الإجابة</summary>الـ SVI تمثل VLAN قد تضم Ports كثيرة على عدة Switches، فتصلح Gateway للأجهزة. الـ Port الموجّه يمثل Link فيزيائية واحدة لا تنتمي إلى VLAN، ويصلح لـ Links النقل بين أجهزة التوجيه.</details>
5. حاسوب في VLAN 10 يصل إلى بوابته `10.10.10.1` وإلى عنوان SVI 20 (`10.10.20.1`) على DSW1، لكنه لا يصل إلى Server في VLAN 20 عنوانه `10.10.20.50`. ما الذي تفحصه أولاً على DSW1؟
   <details><summary>الإجابة</summary>تفعيل `ip routing`. وصول الحاسوب إلى عنوان SVI 20 لا يثبت التوجيه، لأن الـ Packet موجهة إلى عنوان يملكه الـ Switch نفسه فيرد عليها كـ Host. أما تمرير الـ Packet إلى جهاز آخر في VLAN 20 فيحتاج التوجيه. ثم تفحص حالة SVI 20، وGateway الـ Server، وأي ACL مطبقة.</details>

#### اللابات وبنك الأسئلة

- [Lab 06-01: VLANs, Access Ports and 802.1Q Trunking](../../../ccna/06-vlans-and-trunking/labs/ccna-lab-06-01-vlans-trunking/README.md) — المستوى الأساسي (SVI الإدارة).
- [Lab 06-02: VTP Domains, Voice VLAN and a Dedicated Management VLAN](../../../ccna/06-vlans-and-trunking/labs/ccna-lab-06-02-vtp-voice-management-vlan/README.md) — المستوى المتوسط.
- [Lab 07-02: Inter-VLAN Routing on a Multilayer Switch with SVIs and a Routed Uplink](../../../ccna/07-inter-vlan-routing/labs/ccna-lab-07-02-multilayer-switch-svi/README.md) — المستوى المتوسط.
- [Lab 07-03: Inter-VLAN Routing Fault Hunt - ROAS, SVIs and DHCP Relay](../../../ccna/07-inter-vlan-routing/labs/ccna-lab-07-03-inter-vlan-fault-hunt/README.md) — المستوى المتقدم.
- [بنك أسئلة الموضوع 2.1.d في الإصدار 2.0](../../../questions/ccna-200-301-v2.0/2.1.d.yaml) (20 سؤالاً أصلياً، وتجده أيضاً في [محاكي الامتحان](../../../exam/index.html)). وللتدريب الإضافي من الإصدار 1.1: الأقرب [بنك أسئلة الموضوع 2.1.c في الإصدار 1.1](../../../questions/ccna-200-301-v1.1/2.1.c.yaml) عن الاتصال بين شبكات VLAN.
- [وحدة CCNA 07: Inter-VLAN Routing](../../../ccna/07-inter-vlan-routing/README.md).
- أقسام مرتبطة: [2.1.c الاتصال بين شبكات VLAN](../ccna-200-301-v1.1/02-network-access.md#topic-2.1.c) و[2.1.b الـ VLAN VLAN 1](../ccna-200-301-v1.1/02-network-access.md#topic-2.1.b) في كتاب الإصدار 1.1.

<a id="topic-2.2.a"></a>
### 2.2.a — منافذ الحواسيب المكتبية والطابعات وأجهزة إنترنت الأشياء (Desktop, printer, and IOT appliances)

#### الشرح

الهدف 2.2 كله عن **ضبط خصائص Port الـ Switch في الطبقة الثانية لاتصال الأجهزة الطرفية** (edge-host connectivity)، ويذكر نصه أربع خصائص صراحة: **الـ VLAN**، و**تغذية الطاقة PoE**، و**قناة الـ Ports (Port channel)**، و**LACP**. والفكرة أن كل نوع من الأجهزة يحتاج «ملف Port» (Port profile) مختلفاً، والمهندس يختار من هذه الخصائص ما يناسبه. يبدأ الموضوع الفرعي 2.2.a بأبسط الأنواع: الحاسوب المكتبي والطابعة وأجهزة إنترنت الأشياء (IoT) مثل الكاميرات والحساسات وقارئات البطاقات وأنظمة التحكم في المباني.

**1. الـ VLAN.** هذه الأجهزة تحمل حركة شبكة واحدة Untagged، فمنفذها **Access port** بـ `switchport mode access` و`switchport access vlan <id>`. والقرار المهم هو **أي VLAN**. التصميم الجيد يفصل الفئات:

| الفئة | VLAN مقترحة | السبب |
|---|---|---|
| حواسيب الموظفين | VLAN بيانات المستخدمين | وصول كامل إلى خدمات المؤسسة |
| الطابعات | VLAN طابعات مستقلة | تقليل الـ Broadcast وعزل أجهزة نادراً ما تُحدَّث برمجياتها، وتطبيق ACL تسمح بـ Ports الطباعة فقط |
| أجهزة IoT والكاميرات | VLAN خاصة بـ IoT أو أكثر | أجهزة محدودة الأمان، يجب ألا تصل إلى شبكة المستخدمين، وتُقيَّد بـ ACL أو Firewall على الـ Gateway |

الفصل في VLANs منفصلة هو أول خط دفاع: الكاميرا المخترقة لا ترى حواسيب الموظفين في الطبقة الثانية، وأي اتصال بينها يمر بالـ Gateway حيث تطبق الـ Policy.

**2. تغذية الطاقة PoE.** الحاسوب والطابعة لهما مصدر طاقة خاص، أما كثير من أجهزة IoT (الكاميرات، ونقاط التحكم في الأبواب، والحساسات، وبعض الشاشات الصغيرة) فتُغذّى من Port الـ Switch. الأوامر على Port Catalyst:

- `power inline auto` (الافتراضي على Ports PoE): يكتشف الـ Switch الجهاز ويصنفه ثم يغذيه إذا سمحت الميزانية. ويمكن تحديد سقف: `power inline auto max 15400` (بالملّي واط).
- `power inline static [max <mW>]`: يحجز الطاقة مسبقاً للـ Port حتى قبل اتصال الجهاز، فيضمن له الأولوية.
- `power inline never`: يمنع الطاقة نهائياً، وهو مناسب لـ Ports الحواسيب كي لا تُحجز ميزانية دون حاجة.

يحجز الـ Switch لكل جهاز حسب **فئته (Class)**، والمجموع لا يتجاوز **ميزانية الطاقة (Power budget)** الخاصة بمزود الطاقة. ويعرض `show power inline` المتاح والمستخدم والمتبقي، وحالة كل Port (`on` أو `off` أو `faulty` أو `power-deny`). تفاصيل المعايير (802.3af حتى 15.4 واط عند الـ Port، و802.3at حتى 30 واط، و802.3bt حتى 60 أو 90 واط) في [قسم PoE من كتاب الإصدار 1.1](../ccna-200-301-v1.1/01-network-fundamentals.md#topic-1.1.h).

**3. قناة الـ Ports وLACP.** نادراً ما تحتاج الحواسيب والطابعات وأجهزة IoT إلى EtherChannel، فلكل منها بطاقة شبكة واحدة. لكن الهدف يذكرها لأن بعض الأجهزة الطرفية مثل أجهزة التخزين الشبكي الصغيرة (NAS) أو محطات العمل ذات البطاقتين قد تدعم تجميع الـ Links بـ LACP؛ وحينها يُضبط الـ Ports الاثنان بـ `channel-group <n> mode active` وتوضع إعدادات الـ VLAN على `Port-channel`، تماماً كما في 2.1.c. القاعدة: لا تضبط قناة إلا إذا ضُبط الجهاز الطرفي لها، وإلا اكتفِ بـ Access Port عادي.

**4. خصائص الحماية المعتادة على Ports الأجهزة** (وتتداخل مع أهداف أخرى في المخطط):

- `spanning-tree portfast` لتنتقل الـ Ports إلى الإرسال فوراً فيحصل الجهاز على عنوان DHCP دون تأخير (2.5.c)، و`spanning-tree bpduguard enable` لإغلاق الـ Port إذا وُصل به Switch (2.5.d).
- `switchport port-security` لتقييد عدد عناوين MAC؛ مفيدة جداً لـ Ports الطابعات وأجهزة IoT الثابتة مع `mac-address sticky` (الهدف 4.7).
- `storm-control broadcast level` لحماية الشبكة من جهاز معطوب يغرقها بالـ Broadcast (الهدف 4.7).
- `description` واضح يذكر الجهاز ومكانه، و`switchport nonegotiate` أو مجرد `switchport mode access` لإيقاف DTP.

#### مثال عملي

Switch وصول بثمانية وأربعين Port وميزانية PoE قدرها 370 واطاً. الـ Ports 1–12 لحواسيب (VLAN 10، دون PoE)، والـ Ports 13–32 لعشرين كاميرا من الفئة 3 (VLAN 50 الخاصة بـ IoT)، والـ Ports 33–42 لعشرة حساسات من الفئة 2، والـ Ports 43–46 لأربعة قارئات بطاقات من الفئة 1، والـ Ports الاثنان 47–48 للربط العلوي. لنحسب الحجز أولاً:

| الأجهزة | العدد | الحجز لكل جهاز | المجموع |
|---|---|---|---|
| كاميرات الفئة 3 | 20 | 15.4 واط | 308 واط |
| حساسات الفئة 2 | 10 | 7 واط | 70 واط |
| قارئات الفئة 1 | 4 | 4 واط | 16 واط |
| **الإجمالي** | | | **394 واط** |

الإجمالي يتجاوز الميزانية بـ 24 واطاً، فستُرفض بعض الأجهزة (`power-deny`). إما أن ننقل 4 كاميرات (الـ Ports 29–32) إلى Switch آخر (فيصبح الحجز 16 × 15.4 + 70 + 16 = 332.4 واط ويبقى 37.6 واط)، وإما أن نضيف مزود طاقة أكبر. الإعداد:

```text
ASW2(config)# interface range GigabitEthernet1/0/1 - 12
ASW2(config-if-range)# description USER-DESKTOPS
ASW2(config-if-range)# switchport mode access
ASW2(config-if-range)# switchport access vlan 10
ASW2(config-if-range)# power inline never
ASW2(config-if-range)# spanning-tree portfast
ASW2(config-if-range)# spanning-tree bpduguard enable
ASW2(config-if-range)# exit
ASW2(config)# interface range GigabitEthernet1/0/13 - 28
ASW2(config-if-range)# description IOT-CAMERAS
ASW2(config-if-range)# switchport mode access
ASW2(config-if-range)# switchport access vlan 50
ASW2(config-if-range)# power inline auto max 15400
ASW2(config-if-range)# switchport port-security
ASW2(config-if-range)# switchport port-security mac-address sticky
ASW2(config-if-range)# spanning-tree portfast
ASW2(config-if-range)# spanning-tree bpduguard enable
ASW2(config-if-range)# end
ASW2# show power inline
Module   Available     Used     Remaining
          (Watts)     (Watts)    (Watts)
------   ---------   --------   ---------
1          370.0       332.4       37.6
Interface Admin  Oper       Power   Device              Class Max
                            (Watts)
--------- ------ ---------- ------- ------------------- ----- ----
Gi1/0/1   off    off        0.0     n/a                 n/a   30.0
Gi1/0/13  auto   on         15.4    IP Camera           3     15.4
...
```

المخرجات تمثيلية مختصرة؛ أسماء الأعمدة وطريقة احتساب «Used» تختلف قليلاً حسب المنصة، وقد يقل الحجز الفعلي إذا تفاوض الجهاز على قيمة أدق عبر CDP أو LLDP. تحقق من الحسابات: 20 × 15.4 = 308، و10 × 7 = 70، و4 × 4 = 16.

```mermaid
flowchart LR
    PC["Desktop - VLAN 10<br/>no PoE"] --- ASW2["ASW2<br/>PoE budget 370 W"]
    PR["Printer - VLAN 30<br/>port-security sticky"] --- ASW2
    CAM["IoT camera - VLAN 50<br/>PoE class 3"] --- ASW2
    ASW2 -- "Trunk 10,30,50" --- DSW1["DSW1 - SVIs + ACLs"]
```

#### الأخطاء الشائعة

- **وضع أجهزة IoT في VLAN المستخدمين** «لأنها تعمل»، فتصبح الكاميرا نقطة دخول إلى كل الحواسيب.
- **تجاهل ميزانية PoE**: الأجهزة الأخيرة لا تعمل والـ Ports سليمة، والسجل يذكر نقص الطاقة.
- **نسيان PortFast على Ports الحواسيب**، فيتأخر تشغيل الـ Port ويفشل طلب DHCP الأول أو إقلاع الشبكة PXE.
- **تفعيل port-security بحد أقصى واحد** على Port خلفه هاتف وحاسوب، أو على Port لجهاز يغير عنوان MAC.
- **تكوين EtherChannel نحو جهاز طرفي لم يُضبط للتجميع**، فتعمل الـ Ports منفردة أو تتعلق.

#### استكشاف الأعطال

1. `show interfaces status`: هل الـ Port `connected` وفي VLAN الصحيحة؟ أم `err-disabled`؟
2. `show interfaces status err-disabled`: سبب الإغلاق (`psecure-violation` أو `bpduguard` أو غيرها).
3. `show power inline` و`show power inline <if> detail`: هل الجهاز `on`؟ وكم يستهلك؟ وهل الميزانية نفدت؟
4. `show port-security interface <if>`: عدد العناوين المتعلمة والمخالفات.
5. `show mac address-table interface <if>`: هل تعلّم الـ Switch عنوان الجهاز في الـ VLAN المتوقعة؟
6. من جهة الجهاز: هل حصل على عنوان من الشبكة الصحيحة؟ إن حصل على عنوان من شبكة أخرى فالـ VLAN خاطئة.

#### نقاط مهمة للامتحان

- الأجهزة الطرفية البسيطة على **Access Port** في VLAN واحدة Untagged، مع فصل IoT والطابعات في VLANs مستقلة.
- `power inline auto` هو الافتراضي، و`never` يمنع الطاقة، و`static` يحجزها مسبقاً.
- مجموع حجوزات PoE لا يتجاوز ميزانية مزود الطاقة، وما يزيد يُرفض (`power-deny`).
- Ports الأجهزة تأخذ عادةً PortFast وBPDU guard، وكثيراً port-security.
- Port channel وLACP نحو جهاز طرفي فقط إذا كان الجهاز يدعمه ومضبوطاً له.

#### أسئلة مراجعة

1. مبنى فيه 30 كاميرا IP و200 حاسوب. لماذا لا تضعهم في VLAN واحدة رغم أن الـ Switch يحتمل ذلك؟
   <details><summary>الإجابة</summary>لأن أجهزة IoT أضعف أمنياً وتحتاج Policy مختلفة. فصلها في VLAN خاصة يمنع التواصل المباشر في الطبقة الثانية مع الحواسيب، ويجعل كل اتصال بينهما يمر بالـ Gateway حيث تطبق ACL أو Firewall، ويقلل الـ Broadcast Domain.</details>
2. كاميرا جديدة لا تعمل، والـ Cable مجرب، وفي `show power inline` الـ Port حالته `power-deny`. ما المعنى والحل؟
   <details><summary>الإجابة</summary>نفدت ميزانية PoE فلم يمنح الـ Switch الـ Port طاقة. الحل نقل أجهزة إلى Switch آخر، أو إيقاف PoE على الـ Ports التي لا تحتاجه، أو مزود طاقة أكبر، أو تحديد أولوية بـ `power inline static` للأجهزة المهمة.</details>
3. لماذا يُستحسن `power inline never` على Ports الحواسيب المكتبية؟
   <details><summary>الإجابة</summary>الحواسيب لا تحتاج طاقة من الـ Port؛ إيقافها يمنع أي حجز غير مقصود من الميزانية ويُبقي الطاقة لأجهزة تحتاجها فعلاً.</details>
4. حاسوب يقلع بالشبكة (PXE) ويفشل أحياناً لأنه لا يحصل على عنوان في الوقت. أي خاصية Port تفحص؟
   <details><summary>الإجابة</summary>PortFast. دونها يمر الـ Port بمراحل STP قبل الإرسال (نحو 30 ثانية في Port لا يتلقى اتفاق RSTP)، فتنتهي Timeout طلب DHCP الأول.</details>
5. جهاز تخزين شبكي ببطاقتين يدعم LACP. كيف تضبط منفذيه في الـ Switch؟
   <details><summary>الإجابة</summary>تضع الـ Ports الاثنين في `channel-group <n> mode active` (أو passive إذا كان الجهاز active)، وتضبط `Port-channel <n>` Access Port في الـ VLAN المطلوبة، وتتحقق بـ `show etherchannel summary` أن العضوين `(P)`.</details>

#### اللابات وبنك الأسئلة

- [Lab 01-04: SOHO Router and Two-Tier Campus - Build, Identify and Verify Every Component](../../../ccna/01-network-fundamentals/labs/ccna-lab-01-04-soho-two-tier-campus-roles/README.md) — المستوى الأساسي.
- [Lab 06-01: VLANs, Access Ports and 802.1Q Trunking](../../../ccna/06-vlans-and-trunking/labs/ccna-lab-06-01-vlans-trunking/README.md) — المستوى الأساسي.
- [Lab 03-02: Access-Port Standards, Storm Control and MAC Address Table Management](../../../ccna/03-ethernet-and-switching/labs/ccna-lab-03-02-interface-tuning-storm-control/README.md) — المستوى المتوسط.
- [Lab 01-08: Enterprise Architecture Troubleshooting - Twelve Tickets across Campus, Edge, Fabric, Virtual Hosts, SOHO and Cloud](../../../ccna/01-network-fundamentals/labs/ccna-lab-01-08-architecture-ticket-set/README.md) — المستوى المتقدم.
- [Lab 06-03: Multi-Switch VLAN and Trunk Fault Hunt](../../../ccna/06-vlans-and-trunking/labs/ccna-lab-06-03-multi-switch-vlan-fault-hunt/README.md) — المستوى المتقدم.
- [بنك أسئلة الموضوع 2.2.a في الإصدار 2.0](../../../questions/ccna-200-301-v2.0/2.2.a.yaml) (20 سؤالاً أصلياً، وتجده أيضاً في [محاكي الامتحان](../../../exam/index.html)). وللتدريب الإضافي من الإصدار 1.1: بنوك الإصدار 1.1: [2.1.a الـ Access Ports](../../../questions/ccna-200-301-v1.1/2.1.a.yaml) و[1.1.h تغذية الطاقة PoE](../../../questions/ccna-200-301-v1.1/1.1.h.yaml).
- [وحدة CCNA 06: VLANs and Trunking](../../../ccna/06-vlans-and-trunking/README.md) و[وحدة CCNA 03: Ethernet and Switching](../../../ccna/03-ethernet-and-switching/README.md).
- أقسام مرتبطة في كتاب الإصدار 1.1: [2.1.a الـ Access Ports](../ccna-200-301-v1.1/02-network-access.md#topic-2.1.a)، و[1.1.h PoE](../ccna-200-301-v1.1/01-network-fundamentals.md#topic-1.1.h)، و[1.1.f الأجهزة الطرفية](../ccna-200-301-v1.1/01-network-fundamentals.md#topic-1.1.f)، و[5.7 أمن الطبقة الثانية](../ccna-200-301-v1.1/05-security-fundamentals.md#topic-5.7).

<a id="topic-2.2.b"></a>
### 2.2.b — منافذ نقاط الوصول اللاسلكية المستقلة والمعتمدة على المتحكم (Wireless access points (standalone and controller based))

#### الشرح

في الإصدار 1.1 كان على الطالب أن يشرح معماريات الشبكات اللاسلكية وأوضاع الـ Access Points وInterface الـ Controller الرسومية. أما الإصدار 2.0 فحذف ذلك كله وأبقى سؤالاً عملياً واحداً في هذا المجال: **كيف تضبط Port الـ Switch الذي تتصل به الـ AP؟** والإجابة تتوقف على سؤال آخر: **أين تُوضع حركة المستخدمين اللاسلكيين على الشبكة السلكية؟** هل يضعها الـ AP نفسه على VLANs، أم يغلفها في Tunnel ويرسلها إلى الـ Controller؟

**الـ Standalone / Autonomous AP.** تعمل وحدها دون Controller: يُضبط عليها كل شيء (الشبكات اللاسلكية SSIDs، والأمان، والقنوات)، وتربط كل SSID بـ VLAN، وتضع Frames المستخدمين مباشرة على تلك الـ VLAN. لذلك يرى الـ Switch Frames Tagged لعدة VLANs من Port الـ AP، فيجب أن يكون الـ Port **Trunk** بمعيار 802.1Q، وتكون **الشبكة الأصلية عادةً VLAN إدارة الـ AP** لأن الـ AP يرسل حركة إدارته Untagged، وقائمة السماح تضم VLANs الشبكات اللاسلكية فقط. ويشبهها في سلوك الـ Port كثير من الـ Access Points المُدارة سحابياً، لأنها تضع حركة المستخدمين على VLANs محلياً أيضاً.

**الـ Access Point المعتمدة على الـ Controller (Controller-based / Lightweight AP).** تتلقى إعدادها من **الـ WLC**، وتبني معه Tunnel **CAPWAP** على UDP 5246 (التحكم) وUDP 5247 (البيانات). وهنا نميز بين وضعين:

- **الوضع المحلي (Local mode)**، وهو الافتراضي: كل حركة المستخدمين تُغلَّف داخل CAPWAP وتذهب إلى الـ Controller، والـ Controller يضعها على VLANs. الـ Switch لا يرى من الـ AP إلا IP Packets من عنوانه هو، في VLAN واحدة. لذلك الـ Port **Access Port (Access)** في VLAN الـ Access Points.
- **وضع FlexConnect مع التبديل المحلي (Local switching)**: في الفروع البعيدة يبقى التحكم عبر الـ Tunnel، لكن الـ AP يضع حركة المستخدمين على VLANs محلية بنفسه. فيعود الـ Port **Trunk** والأصلية VLAN إدارة الـ AP، كما في المستقلة.

| نوع الـ AP | وضع الـ Port | الشبكة الأصلية | ما يراه الـ Switch |
|---|---|---|---|
| مستقل (Autonomous) أو سحابي يبدّل محلياً | Trunk | VLAN إدارة الـ AP | Frames Tagged لكل SSID |
| معتمد على الـ Controller — Local mode | Access في VLAN الـ APs | لا ينطبق | CAPWAP Packets من عنوان الـ AP فقط |
| معتمد على الـ Controller — FlexConnect local switching | Trunk | VLAN إدارة الـ AP | CAPWAP Packets + Frames Tagged للمستخدمين |

**الطاقة PoE.** تقريباً كل الـ Access Points المؤسسية تُغذّى من الـ Port. الـ Access Points الحديثة (Wi-Fi 6 وWi-Fi 6E وWi-Fi 7) تحتاج غالباً PoE+ (802.3at) على الأقل، وبعضها يحتاج 802.3bt أو UPOE لتشغيل كل الراديوهات والـ Ports. وإذا حصلت على طاقة أقل فقد تعمل بقدرات منقوصة (تعطيل راديو أو تقليل عدد الهوائيات)، حسب الطراز. لذلك راجع جدول الطاقة في وثيقة الطراز، وتحقق بـ `show power inline`، واستخدم Ports **mGig** (2.5 أو 5 جيجابت) إن كانت الـ AP تدعمها.

**قناة الـ Ports وLACP.** بعض الـ Access Points عالية الأداء لها اثنان من الـ Ports سلكيان، ويمكن حسب الطراز والبرمجيات تجميعهما بـ LACP نحو الـ Switch لزيادة السعة والتكرار. الأكثر شيوعاً في هذا الهدف هو تجميع Ports **الـ Controller** نفسه (LAG) نحو الـ Switch، وتفاصيله في 2.2.e. وتذكّر قاعدة قديمة مهمة: Controllers AireOS تدعم LAG ثابتاً فقط (`channel-group <n> mode on` في الـ Switch) ولا تتفاوض بـ LACP، أما الـ Controllers الأحدث من عائلة Catalyst 9800 فتدعم أنماطاً أخرى حسب الإصدار.

**خصائص إضافية:** Port الـ AP في وضع الوصول يأخذ `spanning-tree portfast`؛ وPort الـ Trunk نحو AP مستقل أو FlexConnect يأخذ `spanning-tree portfast trunk` (أو صيغته الأحدث `spanning-tree portfast edge trunk`) لأن الـ AP جهاز طرفي لا يرسل BPDU. ويجب أن تحصل الـ Access Points المعتمدة على الـ Controller على عنوان من DHCP في VLANها، ومعه طريقة لاكتشاف الـ Controller، مثل **الخيار 43 في DHCP** أو اسم DNS `CISCO-CAPWAP-CONTROLLER` في نطاقها، إذا لم يكن الـ Controller في الشبكة نفسها.

#### مثال عملي

ثلاثة Ports على Switch وصول: AP في الوضع المحلي، وAP في FlexConnect، وAP مستقلة. VLAN 100 للـ APs، والشبكات اللاسلكية على VLANs 10 (موظفون) و30 (ضيوف).

```text
! AP معتمدة على المتحكم - Local mode
ASW1(config)# interface GigabitEthernet1/0/20
ASW1(config-if)# description AP-FLOOR2-01 (local mode, CAPWAP)
ASW1(config-if)# switchport mode access
ASW1(config-if)# switchport access vlan 100
ASW1(config-if)# power inline auto
ASW1(config-if)# spanning-tree portfast

! AP في FlexConnect مع تبديل محلي، أو AP مستقلة
ASW1(config)# interface GigabitEthernet1/0/21
ASW1(config-if)# description AP-BRANCH-01 (FlexConnect local switching)
ASW1(config-if)# switchport mode trunk
ASW1(config-if)# switchport nonegotiate
ASW1(config-if)# switchport trunk native vlan 100
ASW1(config-if)# switchport trunk allowed vlan 10,30,100
ASW1(config-if)# power inline auto
ASW1(config-if)# spanning-tree portfast trunk
ASW1(config-if)# end

ASW1# show cdp neighbors GigabitEthernet1/0/20
Device ID        Local Intrfce     Holdtme    Capability  Platform  Port ID
AP-FLOOR2-01     Gig 1/0/20        143            R T     C9120AXI- Gig 0
ASW1# show power inline GigabitEthernet1/0/20
Interface Admin  Oper       Power   Device              Class Max
                            (Watts)
--------- ------ ---------- ------- ------------------- ----- ----
Gi1/0/20  auto   on         30.0    C9120AXI-E          4     30.0
```

المخرجات تمثيلية؛ الطراز وفئة الطاقة ورموز القدرات (Capability) أمثلة تختلف حسب طراز الـ AP وإصدار برمجياتها. على الـ AP في الوضع المحلي يكفي أن ترى في `show mac address-table interface Gi1/0/20` عنوان MAC واحداً في VLAN 100، أما على Port FlexConnect فسترى عناوين المستخدمين في VLAN 10 و30 أيضاً.

```mermaid
flowchart LR
    C1["Wireless client"] -.-> APL["AP local mode"]
    APL -- "Access VLAN 100<br/>CAPWAP UDP 5246/5247" --> SW["Access switch"]
    SW -- "Trunk" --> WLC["WLC<br/>puts client traffic on VLAN 10/30"]
    C2["Wireless client"] -.-> APF["AP FlexConnect / autonomous"]
    APF -- "Trunk native 100<br/>VLAN 10,30 tagged" --> SW
```

#### الأخطاء الشائعة

- **Trunk Port لـ AP في الوضع المحلي** دون ضبط الأصلية على VLAN الـ APs: الـ AP يرسل Untagged فيقع في VLAN 1 ولا يحصل على عنوان صحيح.
- **Access Port لـ AP مستقلة أو FlexConnect**: الشبكة اللاسلكية الأولى تعمل والباقي لا يعمل لأن إطاراتها Tagged.
- **عدم السماح بـ VLANs المستخدمين** على الـ Trunk نحو الـ AP أو نحو الـ Controller.
- **طاقة غير كافية**: الـ AP تعمل لكن براديو واحد أو بقدرات منقوصة، أو تعيد التشغيل باستمرار.
- **LACP نحو Controller AireOS**: لا تتكون القناة لأنه يدعم الوضع الثابت فقط.
- **غياب الخيار 43 أو سجل DNS** في شبكة APs بعيدة عن الـ Controller، فلا تنضم الـ AP إليه.

#### استكشاف الأعطال

1. `show cdp neighbors` أو `show lldp neighbors`: هل يرى الـ Switch الـ AP على الـ Port المتوقع؟
2. `show power inline <if>`: الحالة `on` والقدرة والفئة، وهل الطاقة كافية لطراز الـ AP.
3. `show interfaces <if> switchport`: الوضع (Access أو Trunk) والأصلية وقائمة السماح، ومطابقتها لوضع الـ AP.
4. `show mac address-table interface <if>`: عناوين في أي VLANs؟
5. حصول الـ AP على عنوان: `show ip dhcp binding` على IOS Server أو سجلات DHCP Server، ووجود `ip helper-address` على SVI الـ APs إذا كان الـ Server بعيداً.
6. من جهة الـ Controller: هل انضمت الـ AP؟ وإن لم تنضم فافحص الوصول إلى UDP 5246/5247 وطريقة الاكتشاف.

#### نقاط مهمة للامتحان

- AP في **الوضع المحلي (Local mode)** = Port **وصول**؛ حركة المستخدمين داخل CAPWAP Tunnel إلى الـ Controller.
- AP **مستقلة** أو **FlexConnect بتبديل محلي** = Port **Trunk** والأصلية VLAN إدارة الـ AP.
- CAPWAP يستخدم UDP 5246 للتحكم وUDP 5247 للبيانات.
- الـ Controller يتصل بالـ Switch بـ Trunk، وLAG في AireOS ثابت (`mode on`) دون LACP.
- الـ Access Points الحديثة تحتاج غالباً PoE+ أو أعلى؛ الطاقة الأقل قد تقلل قدراتها.
- الـ AP جهاز طرفي: PortFast على الـ Access Port، و`portfast trunk` على Port الـ Trunk.

#### أسئلة مراجعة

1. نقلت AP من الوضع المحلي إلى FlexConnect مع تبديل محلي، فتوقف المستخدمون عن الحصول على عناوين. ما التغيير المطلوب في Port الـ Switch؟
   <details><summary>الإجابة</summary>تحويله من Access Port إلى Trunk، أصليته VLAN إدارة الـ AP، ويسمح بـ VLANs الشبكات اللاسلكية، لأن الـ AP صار يضع حركة المستخدمين Tagged على تلك الـ VLANs بنفسه.</details>
2. لماذا يكفي Access Port لـ AP في الوضع المحلي رغم أنها تخدم ثلاث شبكات لاسلكية على ثلاث VLANs؟
   <details><summary>الإجابة</summary>لأن الـ AP تغلّف كل حركة المستخدمين داخل CAPWAP وترسلها إلى الـ Controller من عنوانها الوحيد؛ الـ Controller هو الذي يضعها على الـ VLANs، فلا يرى الـ Switch إلا VLAN واحدة.</details>
3. AP جديدة من الجيل السادس تعمل لكن أحد راديوهاتها معطل، والسجل يشير إلى طاقة محدودة. والـ Port من نوع 802.3af. ما الحل؟
   <details><summary>الإجابة</summary>Port يقدم طاقة أعلى (PoE+ أو 802.3bt/UPOE حسب متطلبات الطراز)، أو حاقن طاقة مناسب. 802.3af يقدم حتى 15.4 واط عند الـ Port فقط.</details>
4. Controller AireOS باثنين من الـ Ports إلى Switch واحد. ما وضع `channel-group` الصحيح؟ ولماذا؟
   <details><summary>الإجابة</summary>`mode on` (ثابت)، لأن LAG في AireOS لا يتفاوض بـ LACP ولا PAgP؛ أي وضع تفاوض في الـ Switch لن يكوّن القناة.</details>
5. ما الـ Ports التي يجب أن تمر بين شبكة الـ Access Points والـ Controller إذا كان بينهما Firewall؟
   <details><summary>الإجابة</summary>UDP 5246 (تحكم CAPWAP) وUDP 5247 (بيانات CAPWAP)، إضافة إلى ما يلزم لاكتشاف الـ Controller والحصول على العنوان مثل DHCP وDNS.</details>

#### اللابات وبنك الأسئلة

- [Lab 11-01: WLC-based WLAN with WPA2/WPA3-PSK and an 802.1X enterprise SSID](../../../ccna/11-wireless-networking/labs/ccna-lab-11-01-wlc-wlan-wpa2-wpa3/README.md) — المستوى الأساسي.
- [Lab 11-02: Campus WLC Integration - LAG, DHCP Relay, AP Groups, Guest Isolation and a FlexConnect Branch](../../../ccna/11-wireless-networking/labs/ccna-lab-11-02-campus-wlc-integration/README.md) — المستوى المتوسط.
- [Lab 11-03: Wireless Troubleshooting - AP Join, VLAN Mapping, RADIUS/802.1X and Guest Isolation Faults](../../../ccna/11-wireless-networking/labs/ccna-lab-11-03-wireless-troubleshooting/README.md) — المستوى المتقدم.
- [بنك أسئلة الموضوع 2.2.b في الإصدار 2.0](../../../questions/ccna-200-301-v2.0/2.2.b.yaml) (21 سؤالاً أصلياً، وتجده أيضاً في [محاكي الامتحان](../../../exam/index.html)). وللتدريب الإضافي من الإصدار 1.1: بنوك الإصدار 1.1: [2.7 توصيلات مكونات الشبكة اللاسلكية](../../../questions/ccna-200-301-v1.1/2.7.yaml) و[2.6 المعماريات وأوضاع الـ AP](../../../questions/ccna-200-301-v1.1/2.6.yaml).
- [وحدة CCNA 11: Wireless Networking](../../../ccna/11-wireless-networking/README.md).
- أقسام مرتبطة في كتاب الإصدار 1.1: [2.6 معماريات Cisco اللاسلكية وأوضاع الـ AP](../ccna-200-301-v1.1/02-network-access.md#topic-2.6)، و[2.7 التوصيلات الفيزيائية لمكونات الشبكة اللاسلكية](../ccna-200-301-v1.1/02-network-access.md#topic-2.7)، و[1.1.d الـ Access Points](../ccna-200-301-v1.1/01-network-fundamentals.md#topic-1.1.d).

<a id="topic-2.2.c"></a>
### 2.2.c — منفذ هاتف الصوت عبر IP (Voice over IP phone)

#### الشرح

هاتف الصوت عبر IP (VoIP phone) حالة خاصة بين الأجهزة الطرفية، لأنه يجمع في Port واحد ثلاث خصائص من الخصائص الأربع في نص الهدف 2.2: **VLANان** على الـ Port نفسه، و**طاقة PoE** تشغّل الهاتف، و**بروتوكول اكتشاف** يخبره بإعداداته. أما قناة الـ Ports وLACP فلا تنطبق على الهاتف لأن له Port علوياً واحداً، وهذا بحد ذاته معلومة يُختبر فيها الفهم.

**لماذا VLANان؟** داخل الهاتف Switch صغير بثلاثة Ports: Port نحو Switch الشبكة، وPort للحاسوب المتصل خلف الهاتف (PC port)، وPort داخلي للهاتف نفسه. فيحمل الـ Cable الواحد نوعين من الحركة:

- **حركة الحاسوب** تمر **Untagged** في **VLAN البيانات**: `switchport access vlan 10`.
- **حركة الهاتف** تمر **Tagged بـ 802.1Q** في **VLAN الصوت**: `switchport voice vlan 110`. ويضع الهاتف في حقل الأولوية من الـ Tag قيمة **CoS 5**، وفي IP Header قيمة **DSCP EF (46)** لـ Packets الصوت، وقيمة CS3 عادةً لـ Packets الإشارة (Signaling).

فصل الصوت في VLAN خاصة يسهّل إعطاءه أولوية، ويحميه من Broadcast شبكة البيانات، ويسمح بنطاق عناوين وDHCP Server وخيارات خاصة بالهواتف (مثل عنوان Server الاتصال). ورغم وجود Tag، يبقى الـ Port في نظر IOS **Access Port بـ VLAN صوت** (يُسمى أحياناً Multi-VLAN access port) وليس Trunk، فلا يظهر في `show interfaces trunk`.

**كيف يعرف الهاتف رقم VLAN الصوت؟** يرسله الـ Switch في رسائل **CDP** إلى هواتف Cisco، أو في رسائل **LLDP-MED** (امتداد LLDP لأجهزة الوسائط) إلى هواتف الشركات الأخرى، ضمن معلومات **Policy الشبكة (Network Policy)** التي تحمل رقم VLAN وقيم الأولوية. يبدأ الهاتف Untagged، يتعلم الرقم، ثم يطلب عنوان DHCP من جديد داخل VLAN الصوت. وتذكّر أن LLDP متوقف افتراضياً في IOS، فيجب `lldp run` إذا كانت الهواتف تعتمد عليه، وأن تعطيل CDP على Port هاتف Cisco يحرمه من معرفة VLAN الصوت.

**صيغ أخرى لأمر `switchport voice vlan`:**

| الصيغة | معناها |
|---|---|
| `switchport voice vlan <id>` | الهاتف يرسل موسوماً في VLAN الصوت المحددة (الشائع) |
| `switchport voice vlan dot1p` | الهاتف يضع Tag رقم VLAN فيه 0 مع قيمة الأولوية، فتُحمل حركته في VLAN البيانات مع الحفاظ على CoS |
| `switchport voice vlan untagged` | الهاتف يرسل Untagged |
| `switchport voice vlan none` | لا يُرسل إلى الهاتف أي توجيه بشأن الـ VLAN (الافتراضي) |

**الطاقة PoE.** أغلب الهواتف المكتبية تحتاج طاقة 802.3af (فئة 1 إلى 3)، وبعض الهواتف الكبيرة ذات الشاشات أو وحدات المفاتيح الإضافية (Key expansion modules) تحتاج أكثر، وقد يتفاوض الهاتف على قيمة أدق عبر CDP أو LLDP بعد التشغيل. الهاتف الذي يعيد التشغيل حين تُوصل به وحدة إضافية علامة على نقص الطاقة.

**الأولوية والثقة (Trust).** حذف الإصدار 2.0 هدف الـ QoS المستقل، لكن يبقى أن يعرف المهندس أن علامات الهاتف تُحترم فقط إذا كان الـ Port يثق بها. سلوك الثقة الافتراضي يختلف حسب المنصة: Switches Catalyst 9000 تحترم العلامات الواردة افتراضياً (ومنها علامات الحاسوب خلف الهاتف، ما لم تُطبَّق Policy دخول تعيد وسمها)، أما المنصات القديمة التي فُعّل فيها `mls qos` فتمسحها ما لم يُضبط الـ Port للثقة. والأمر `mls qos trust device cisco-phone` (أو `auto qos voip cisco-phone`) على تلك المنصات يجعل الثقة مشروطة بوجود هاتف Cisco يكتشفه الـ Switch عبر CDP، فلا يستفيد حاسوب موصول مباشرة بالـ Port من الثقة.

**خصائص الـ Port الأخرى:** `spanning-tree portfast` (وفي بعض المنصات يُفعَّل تلقائياً مع `switchport voice vlan`)، و`spanning-tree bpduguard enable`، و`switchport port-security maximum 2` أو 3 إذا فُعل أمن الـ Ports، لأن على الـ Port عنوانين على الأقل: عنوان الهاتف في VLAN الصوت وعنوان الحاسوب في VLAN البيانات.

#### مثال عملي

شبكة الصوت VLAN 110 `10.110.0.0/24`، والبيانات VLAN 10. الـ Port `Gi1/0/5` عليه هاتف وخلفه حاسوب.

```text
ASW1(config)# vlan 110
ASW1(config-vlan)# name VOICE
ASW1(config-vlan)# exit
ASW1(config)# lldp run
ASW1(config)# interface GigabitEthernet1/0/5
ASW1(config-if)# description DESK-2-14 PHONE+PC
ASW1(config-if)# switchport mode access
ASW1(config-if)# switchport access vlan 10
ASW1(config-if)# switchport voice vlan 110
ASW1(config-if)# power inline auto
ASW1(config-if)# switchport port-security maximum 3
ASW1(config-if)# switchport port-security
ASW1(config-if)# spanning-tree portfast
ASW1(config-if)# spanning-tree bpduguard enable
ASW1(config-if)# end
ASW1# show interfaces GigabitEthernet1/0/5 switchport | include Mode|VLAN
Administrative Mode: static access
Operational Mode: static access
Access Mode VLAN: 10 (DATA)
Voice VLAN: 110 (VOICE)
ASW1# show mac address-table interface GigabitEthernet1/0/5
          Mac Address Table
-------------------------------------------
Vlan    Mac Address       Type        Ports
----    -----------       --------    -----
  10    0050.56aa.0101    STATIC      Gi1/0/5
 110    00ae.f4bb.0202    STATIC      Gi1/0/5
```

المخرجات تمثيلية مختصرة؛ يظهر النوع `STATIC` لأن أمن الـ Ports يثبّت العناوين المؤمّنة، وقد يظهر `DYNAMIC` على Port دونه. عنوان الحاسوب في VLAN 10 وعنوان الهاتف في VLAN 110 على الـ Port نفسه، وهذا هو الدليل على أن الهاتف تعلّم VLAN الصوت ويرسل موسوماً. ثم تحقق من جهة الاكتشاف:

```text
ASW1# show cdp neighbors GigabitEthernet1/0/5 detail | include Device|Platform|Port
Device ID: SEP00AEF4BB0202
Platform: Cisco IP Phone 8865,  Capabilities: Host Phone Two-port Mac Relay
Interface: GigabitEthernet1/0/5,  Port ID (outgoing port): Port 1
```

```mermaid
sequenceDiagram
    participant P as IP phone
    participant S as Access switch Gi1/0/5
    participant D as DHCP server (voice scope)
    S->>P: PoE detection, classification, power
    S->>P: CDP / LLDP-MED: voice VLAN 110
    P->>S: DHCP Discover tagged VLAN 110, CoS 5
    S->>D: forwarded in VLAN 110 (relay on SVI 110)
    D-->>P: Offer 10.110.0.x + call-server option
    Note over P,S: PC behind the phone stays untagged in VLAN 10
```

#### الأخطاء الشائعة

- **عكس الرقمين**: رقم الصوت في `access vlan` ورقم البيانات في `voice vlan`، فيأخذ الحاسوب عنواناً من شبكة الهواتف.
- **تعطيل CDP دون تفعيل LLDP** على Ports الهواتف، فيبقى الهاتف في VLAN البيانات.
- **`port-security maximum 1`** على Port هاتف وحاسوب، فيُغلق الـ Port عند أول اتصال للحاسوب.
- **تحويل الـ Port إلى Trunk** «ليحمل VLANين»، وهو غير لازم ويفتح الـ Port لكل VLANs.
- **غياب VLAN الصوت عن قائمة السماح** في الـ Trunks العلوية، أو غياب `ip helper-address` على SVI الصوت.
- **نقص ميزانية PoE** بعد إضافة هواتف بوحدات مفاتيح إضافية.

#### استكشاف الأعطال

1. `show interfaces <if> switchport`: `Access Mode VLAN` و`Voice VLAN` صحيحان؟
2. `show cdp neighbors <if> detail` أو `show lldp neighbors <if> detail`: هل يُرى الهاتف؟ وهل البروتوكول المناسب مفعل؟
3. `show mac address-table interface <if>`: عنوان الهاتف في VLAN الصوت؟ إن ظهر في VLAN البيانات فالهاتف لم يتعلم VLAN الصوت.
4. `show power inline <if>`: الحالة والاستهلاك.
5. `show port-security interface <if>` و`show interfaces status err-disabled`: هل أُغلق الـ Port بسبب عدد العناوين؟
6. `show interfaces trunk` على الـ Links العلوية و`show ip interface brief | include Vlan110`: VLAN الصوت مسموح بها وبوابتها تعمل.

#### نقاط مهمة للامتحان

- Port الهاتف Port **وصول** بـ **VLAN بيانات Untagged** و**VLAN صوت Tagged**؛ لا حاجة إلى Trunk.
- الهاتف يتعلم VLAN الصوت من **CDP** أو **LLDP-MED**؛ وLLDP يحتاج `lldp run` في IOS.
- علامات الصوت المعتادة: **CoS 5** و**DSCP EF (46)**.
- مع أمن الـ Ports اسمح بعنوانين على الأقل (غالباً 2 أو 3).
- Port channel وLACP لا تنطبق على الهاتف، أما PoE فأساسية له.

#### أسئلة مراجعة

1. هاتف من شركة غير Cisco يحصل على عنوان من شبكة البيانات بدلاً من شبكة الصوت، والـ Port مضبوط بـ `switchport voice vlan 110`. ما السبب الأرجح؟
   <details><summary>الإجابة</summary>LLDP غير مفعل (أو لا يرسل LLDP-MED)، والهاتف لا يفهم CDP، فلا يعرف رقم VLAN الصوت فيرسل Untagged في VLAN البيانات. الحل `lldp run` والتأكد من إرسال Policy الشبكة.</details>
2. لماذا لا يظهر Port الهاتف في `show interfaces trunk` رغم أن عليه حركة Tagged؟
   <details><summary>الإجابة</summary>لأن IOS يعامله كـ Access Port له VLAN صوت إضافية، وليس Trunk Port. يظهر في `show interfaces switchport` بوضع `static access` مع سطر `Voice VLAN`.</details>
3. فُعّل `switchport port-security` بالقيمة الافتراضية على Port هاتف وحاسوب. ماذا يحدث؟
   <details><summary>الإجابة</summary>الحد الافتراضي عنوان واحد، فحين يظهر العنوان الثاني تقع مخالفة، والإجراء الافتراضي `shutdown` يضع الـ Port في `err-disabled` فيتوقف الهاتف والحاسوب معاً.</details>
4. ما قيمة CoS التي يضعها الهاتف عادةً على حركة الصوت، وأين توجد في الـ Frame؟
   <details><summary>الإجابة</summary>CoS 5، في حقل PCP المكون من ثلاث بتات داخل Tag 802.1Q. لذلك لا توجد قيمة CoS في Frame Untagged.</details>
5. يعيد الهاتف التشغيل كلما وُصلت به وحدة مفاتيح إضافية. ماذا تفحص على الـ Switch؟
   <details><summary>الإجابة</summary>`show power inline` للـ Port والميزانية: الأرجح أن الطاقة المخصصة لا تكفي الهاتف مع الوحدة، أو أن الميزانية الكلية نفدت.</details>

#### اللابات وبنك الأسئلة

- [Lab 06-02: VTP Domains, Voice VLAN and a Dedicated Management VLAN](../../../ccna/06-vlans-and-trunking/labs/ccna-lab-06-02-vtp-voice-management-vlan/README.md) — المستوى المتوسط.
- لا يوجد في المستودع بعد Lab أساسي ولا متقدم مخصص لـ Ports الهواتف في الإصدار 2.0؛ أقرب تدريب أساسي على الـ Access Ports هو [Lab 06-01: VLANs, Access Ports and 802.1Q Trunking](../../../ccna/06-vlans-and-trunking/labs/ccna-lab-06-01-vlans-trunking/README.md).
- [بنك أسئلة الموضوع 2.2.c في الإصدار 2.0](../../../questions/ccna-200-301-v2.0/2.2.c.yaml) (20 سؤالاً أصلياً، وتجده أيضاً في [محاكي الامتحان](../../../exam/index.html)). وللتدريب الإضافي من الإصدار 1.1: [بنك أسئلة الموضوع 2.1.a في الإصدار 1.1](../../../questions/ccna-200-301-v1.1/2.1.a.yaml) (Ports البيانات والصوت) و[بنك 2.3](../../../questions/ccna-200-301-v1.1/2.3.yaml) (CDP وLLDP).
- [وحدة CCNA 06: VLANs and Trunking](../../../ccna/06-vlans-and-trunking/README.md).
- أقسام مرتبطة في كتاب الإصدار 1.1: [2.1.a الـ Access Ports للبيانات والصوت](../ccna-200-301-v1.1/02-network-access.md#topic-2.1.a)، و[1.1.h PoE](../ccna-200-301-v1.1/01-network-fundamentals.md#topic-1.1.h)، و[4.7 الـ QoS](../ccna-200-301-v1.1/04-ip-services.md#topic-4.7).

<a id="topic-2.2.d"></a>
### 2.2.d — منافذ المضيفات الافتراضية (Virtualized hosts)

#### الشرح

هذا موضوع **جديد** في الإصدار 2.0. الـ Virtualized host Server فيزيائي يشغّل **مشرفاً افتراضياً (Hypervisor)** مثل VMware ESXi أو Microsoft Hyper-V أو KVM على Linux، وفوقه عشرات الـ VMs أو الـ Containers في شبكات مختلفة. شرح الـ Hypervisor والـ VMs نفسها في الهدف 1.2؛ أما هنا فالسؤال: **كيف تضبط Port الـ Switch الفيزيائي الذي يتصل به هذا الـ Server؟** وخصائص الهدف 2.2 الأربع كلها حاضرة بقوة هنا، عدا PoE.

**الـ Virtual switch.** داخل الـ Host Switch برمجي يربط بطاقات الـ VMs ببطاقات الـ Server الفيزيائية التي تُسمى **الـ Uplinks**. أمثلته: vSphere Standard Switch (vSS) وvSphere Distributed Switch (vDS) في VMware، وHyper-V Virtual Switch، وLinux bridge أو Open vSwitch في KVM. يتعلم هذا الـ Switch عناوين MAC للـ VMs ويبدّل بينها داخلياً، ويرسل ما يخرج عبر الـ Uplinks إلى سويتشك. ومعظم الـ Virtual Switches **لا تشارك في STP ولا ترسل BPDU**، وتمنع الـ Loops بطريقتها الخاصة (فلا تمرر Frame دخل من Uplink إلى Uplink أخرى).

**1. الـ VLAN — أين يوضع الـ Tag؟** ثلاثة نماذج:

| النموذج | من يضع الـ Tag | Port الـ Switch الفيزيائي |
|---|---|---|
| Tag في الـ Virtual Switch (VST — Virtual Switch Tagging)، وهو الشائع | الـ Virtual Switch حسب مجموعة الـ Ports (Port group) التي ينتمي إليها كل جهاز | **Trunk** يسمح بـ VLANs الـ VMs وشبكات إدارة الـ Host |
| Tag في الـ Switch الخارجي (EST — External Switch Tagging) | لا أحد داخل الـ Host | **Access Port** في VLAN واحدة؛ كل الأجهزة على هذا الـ Port في الشبكة نفسها |
| Tag داخل الـ VM (VGT — Virtual Guest Tagging) | نظام الـ VM نفسه (مثل جهاز توجيه أو Firewall افتراضي) | **Trunk**، ويمرر الـ Virtual Switch الـ Frames الـ Tagged دون تعديل |

النموذج الأول هو المعتاد: Trunk بقائمة سماح **محددة** بالـ VLANs التي يحتاجها الـ Host فقط (VMs، وإدارة الـ Host، والترحيل الحي مثل vMotion، والتخزين الشبكي)، وشبكة أصلية غير مستخدمة أو شبكة إدارة الـ Host إذا صُمم هكذا. ويجب أن يكون **رقم VLAN في مجموعة الـ Ports على الـ Host** مطابقاً لرقم مسموح به على الـ Trunk، وهذا أكثر أسباب «الـ VM الجديد لا يصل إلى الشبكة».

**2. قناة الـ Ports وLACP — يجب أن تتطابق Policy التجميع على الـ Host مع إعداد الـ Switch.** للـ Host عادةً اثنان من الـ Uplinks أو أكثر، ويسمى توزيعهما **تجميع البطاقات (NIC teaming)**. القاعدة الأهم في هذا الموضوع:

- **Policies مستقلة عن الـ Switch (Switch-independent)**: مثل «التوجيه حسب الـ Port الافتراضي الأصلي» (Route based on originating virtual port) في VMware، وهي الافتراضية، وSwitch Embedded Teaming (SET) في Hyper-V. يثبّت الـ Host كل VM على Link واحدة، فيظهر عنوان MAC الجهاز على Port واحد فقط. هنا **يجب ألا تضبط EtherChannel** على الـ Switch؛ يكفي Trunk Port مستقلان بالإعداد نفسه.
- **Policies تعتمد على الـ Switch (Switch-dependent)**: «التوجيه حسب تجزئة IP» (Route based on IP hash) في vSS تحتاج **EtherChannel ثابتاً** (`mode on`) لأن vSS لا يدعم LACP، أما **vDS** فيدعم LACP بإنشاء مجموعة تجميع (LAG). وفي Linux يقابل ذلك وضع الربط **802.3ad** (mode 4) في bonding، وهو LACP.

الخلط بين الاثنين يسبب أعطالاً متقطعة يصعب تتبعها. إذا وزّع الـ Host حركة الـ VM الواحد على الـ Links الاثنين (تجزئة IP) والـ Switch يرى اثنين من الـ Ports مستقلين، ظهر **تذبذب عناوين MAC (MAC flapping)**: الـ Switch يرى عنوان الجهاز يقفز بين الـ Ports الاثنين، فتظهر رسائل تنقّل العنوان وتضيع Packets. وإذا كانت القناة على الـ Switch والـ Host يعمل بـ Policy مستقلة، اختلف الطرفان على الـ Link التي يجب أن تصل عليها حركة كل جهاز، فيحدث فقد متقطع. وإذا كانت قناة LACP في الـ Switch والـ Host لا يتفاوض، عملت الـ Ports منفردة `(I)` أو عُلّقت حسب المنصة.

**3. STP وPortFast.** الـ Host جهاز طرفي لا يرسل BPDU، فاجعل الـ Port **حافة (Edge)** كي ينتقل إلى الإرسال فوراً بعد إعادة تشغيل الـ Server: `spanning-tree portfast trunk` في الإصدارات الأقدم، أو `spanning-tree portfast edge trunk` في IOS XE الحديث. وأضف **BPDU guard** ليُغلق الـ Port إذا ظهر عليه BPDU (مثلاً VM يعمل Bridge بين بطاقتين).

**4. خصائص أخرى:** الـ VMs تتنقل بين الـ Hosts (vMotion أو Live Migration)، فيرسل الـ Host الجديد عادةً Frames إعلام (مثل RARP أو ARP غير مطلوب) ليُحدّث الـ Switch جدول MAC فوراً؛ لذلك **لا تفعّل أمن الـ Ports بحد منخفض** على Ports الـ Hosts، فعلى الـ Port الواحد عشرات العناوين المتغيرة. وشبكات التخزين والترحيل كثيراً ما تستخدم **الـ Jumbo frames**، فيجب أن يُضبط MTU متطابقاً في الـ Host والـ Switch (على Catalyst بأمر MTU على مستوى النظام، حتى 9198 بايتاً على كثير من منصات Catalyst 9000 حسب المنصة). أما **PoE** فلا ينطبق على الـ Servers، فأوقفه بـ `power inline never` إن كانت الـ Ports تدعمه.

#### مثال عملي

Host ESXi اسمه ESX01 ببطاقتين 10 جيجابت إلى Switch واحد (أو إلى عضوين في Packet Switches). الشبكات: 10 و20 لـ VMs، و98 لإدارة الـ Host، و97 لـ vMotion.

**الحالة أ — vSS بالـ Policy الافتراضية (مستقلة عن الـ Switch): اثنان من الـ Ports مستقلان، دون EtherChannel.**

```text
DC-SW1(config)# interface range TenGigabitEthernet1/0/1 - 2
DC-SW1(config-if-range)# description ESX01 vmnic0/vmnic1 (switch-independent teaming)
DC-SW1(config-if-range)# switchport mode trunk
DC-SW1(config-if-range)# switchport nonegotiate
DC-SW1(config-if-range)# switchport trunk native vlan 999
DC-SW1(config-if-range)# switchport trunk allowed vlan 10,20,97,98
DC-SW1(config-if-range)# spanning-tree portfast edge trunk
DC-SW1(config-if-range)# spanning-tree bpduguard enable
```

**الحالة ب — vDS بمجموعة LAG تعمل بـ LACP: قناة LACP على الـ Switch.**

```text
DC-SW1(config)# interface range TenGigabitEthernet1/0/3 - 4
DC-SW1(config-if-range)# description ESX02 LAG (vDS LACP)
DC-SW1(config-if-range)# channel-group 10 mode active
DC-SW1(config-if-range)# exit
DC-SW1(config)# interface Port-channel10
DC-SW1(config-if)# switchport mode trunk
DC-SW1(config-if)# switchport trunk native vlan 999
DC-SW1(config-if)# switchport trunk allowed vlan 10,20,97,98
DC-SW1(config-if)# spanning-tree portfast edge trunk
DC-SW1(config-if)# end
DC-SW1# show etherchannel 10 summary | include Po10
10     Po10(SU)        LACP      Te1/0/3(P)      Te1/0/4(P)
DC-SW1# show mac address-table vlan 10 | include Te1/0/1|Te1/0/2
  10    0050.56aa.1001    DYNAMIC     Te1/0/1
  10    0050.56aa.1002    DYNAMIC     Te1/0/2
```

المخرجات تمثيلية؛ صيغة `portfast edge trunk` لـ IOS XE، وفي الإصدارات الأقدم `spanning-tree portfast trunk`. في الحالة أ يظهر كل VM على Port واحد ثابت، وهذا هو السلوك الصحيح لـ Policy الـ Port الأصلي.

```mermaid
flowchart LR
    subgraph ESX01["ESX01 - vSwitch (VST)"]
        VM1["VM web - port group VLAN 10"]
        VM2["VM db - port group VLAN 20"]
        VMK["vmk mgmt VLAN 98 / vMotion VLAN 97"]
    end
    ESX01 -- "vmnic0 - Trunk 10,20,97,98" --- SW["DC-SW1"]
    ESX01 -- "vmnic1 - Trunk 10,20,97,98" --- SW
```

#### الأخطاء الشائعة

- **EtherChannel على الـ Switch مع Policy مستقلة على الـ Host** (أو العكس): تذبذب MAC وفقد متقطع.
- **LACP مع vSS**: لا يتفاوض؛ LACP في VMware يحتاج vDS.
- **رقم VLAN في مجموعة الـ Ports غير موجود في قائمة السماح** على الـ Trunk.
- **Access Port لـ Host يحتاج عدة VLANs**: تعمل شبكة واحدة فقط.
- **أمن الـ Ports بحد صغير** على Port Host، فيُغلق عند ترحيل الأجهزة.
- **نسيان PortFast**: بعد إعادة تشغيل الـ Host تتأخر الشبكة، وقد تفشل خدمات تعتمد على الاتصال المبكر.
- **عدم تطابق MTU** في شبكة التخزين: اتصال يعمل بـ Packets صغيرة ويفشل في نقل البيانات الكبيرة.

#### استكشاف الأعطال

1. `show interfaces <if> switchport` و`show interfaces trunk`: الوضع والأصلية وقائمة السماح.
2. `show mac address-table address <vm-mac>`: على أي Port وأي VLAN يظهر الـ VM؟ وهل يتنقل؟
3. `show logging | include MACFLAP`: رسائل تذبذب العنوان بين اثنين من الـ Ports (`%SW_MATM-4-MACFLAP_NOTIF`، وقد تحتاج بعض المنصات تفعيل إشعارات تنقل العناوين)، وهي علامة عدم تطابق Policy التجميع.
4. `show etherchannel summary` و`show lacp neighbor`: إن وُجدت قناة، هل الـ Host يتفاوض؟
5. على الـ Host: رقم VLAN في مجموعة الـ Ports، وPolicy التجميع، وحالة كل Uplink.
6. ping بحجم كبير مع منع التجزئة من جهاز في الشبكة نفسها لاختبار الـ Frames الضخمة.

#### نقاط مهمة للامتحان

- Port الـ Host الافتراضي غالباً **Trunk 802.1Q** بقائمة سماح محددة، لأن الـ Virtual Switch يضع الـ Tag (VST).
- **Policy التجميع على الـ Host يجب أن تطابق الـ Switch**: مستقلة = Ports مستقلة دون EtherChannel؛ تجزئة IP = EtherChannel ثابت؛ LACP = vDS أو bonding 802.3ad.
- الـ Host جهاز طرفي: `spanning-tree portfast trunk` (أو `portfast edge trunk`) مع BPDU guard.
- الـ Virtual Switches لا تشارك في STP عادةً.
- عدم التطابق يظهر كتذبذب MAC في السجلات.

#### أسئلة مراجعة

1. Host ESXi على vSS بالـ Policy الافتراضية، وزميلك جمع منفذيه في `channel-group 5 mode on`. ما العرض المتوقع؟
   <details><summary>الإجابة</summary>اتصال غير مستقر وفقد متقطع للحركة، لأن الطرفين لا يتفقان: الـ Switch يعامل الـ Ports الاثنين Link منطقية واحدة ويوزع الحركة عليهما بالتجزئة، بينما الـ Host يعامل كل Link مستقلة ويثبّت كل VM على واحدة منهما. الحل أن يتطابق الطرفان: إلغاء القناة مع بقاء الـ Policy الافتراضية، أو تغيير Policy الـ Host إلى تجزئة IP مع قناة `mode on`.</details>
2. تريد LACP بين Host VMware وSwitch Catalyst. ما الشرط على الـ Host؟
   <details><summary>الإجابة</summary>أن يستخدم vSphere Distributed Switch مع مجموعة LAG بوضع LACP؛ الـ Standard vSwitch لا يدعم LACP.</details>
3. VM جديد في مجموعة Ports VLAN 30 لا يصل إلى بوابته، وكل الأجهزة الأخرى تعمل. ما أول ما تفحصه في الـ Switch؟
   <details><summary>الإجابة</summary>قائمة السماح على Trunk الـ Host (`show interfaces trunk`)، فالأرجح أن VLAN 30 غير مسموح بها أو غير موجودة على الـ Switch.</details>
4. لماذا لا يُستحسن `switchport port-security maximum 2` على Port Host افتراضي؟
   <details><summary>الإجابة</summary>لأن عشرات الـ VMs تظهر بعناوينها على الـ Port نفسه، وتتغير مع الترحيل الحي، فيتجاوز العدد الحد فوراً ويُغلق الـ Port.</details>
5. لماذا تضع `spanning-tree portfast edge trunk` على Trunk Port هنا رغم أن PortFast لا يوضع عادةً على Trunks؟
   <details><summary>الإجابة</summary>لأن الطرف الآخر جهاز طرفي (Host) لا يشارك في STP، فلا خطر Loop من جهته، والتأخير حتى الإرسال يضر بالخدمات بعد كل إعادة تشغيل. الـ Trunks بين الـ Switches هي الممنوعة من PortFast.</details>

#### اللابات وبنك الأسئلة

- [Lab 01-07: Spine-Leaf Pod with Containerized Workloads, a SOHO Teleworker and a Cloud VPC](../../../ccna/01-network-fundamentals/labs/ccna-lab-01-07-spine-leaf-containers-hybrid-cloud/README.md) — المستوى المتوسط.
- [Lab 01-08: Enterprise Architecture Troubleshooting - Twelve Tickets across Campus, Edge, Fabric, Virtual Hosts, SOHO and Cloud](../../../ccna/01-network-fundamentals/labs/ccna-lab-01-08-architecture-ticket-set/README.md) — المستوى المتقدم.
- لا يوجد في المستودع بعد Lab أساسي مخصص لـ Port الـ Host الافتراضي؛ أقرب تدريب على قنوات LACP من الصفر هو [Lab 08-04: First LACP Bundles - Layer 2 Trunk and Layer 3 Routed EtherChannel from Scratch](../../../ccna/08-stp-and-etherchannel/labs/ccna-lab-08-04-first-lacp-bundles/README.md) (المستوى الأساسي)، وتحقيق تذبذب MAC في [Lab 03-03: Err-Disabled Ports, Violation Handling and MAC Flapping Investigation](../../../ccna/03-ethernet-and-switching/labs/ccna-lab-03-03-errdisable-mac-flapping/README.md) (المستوى المتقدم).
- [بنك أسئلة الموضوع 2.2.d في الإصدار 2.0](../../../questions/ccna-200-301-v2.0/2.2.d.yaml) (20 سؤالاً أصلياً، وتجده أيضاً في [محاكي الامتحان](../../../exam/index.html)). وللتدريب الإضافي من الإصدار 1.1: الأقرب [بنك أسئلة الموضوع 1.12 في الإصدار 1.1](../../../questions/ccna-200-301-v1.1/1.12.yaml) (أساسيات الافتراضية).
- [وحدة CCNA 06: VLANs and Trunking](../../../ccna/06-vlans-and-trunking/README.md) و[وحدة CCNA 01: Network Fundamentals](../../../ccna/01-network-fundamentals/README.md) (الـ Hypervisor والـ Containers).
- أقسام مرتبطة: [1.12 أساسيات الافتراضية في كتاب الإصدار 1.1](../ccna-200-301-v1.1/01-network-fundamentals.md#topic-1.12)، و[2.1.c التحويل الافتراضي في كتاب ENCOR](../encor-350-401-v1.2/02-virtualization.md#topic-2.1.c).

<a id="topic-2.2.e"></a>
### 2.2.e — منافذ أجهزة الشبكة المتخصصة (Network appliances)

#### الشرح

هذا موضوع **جديد** في الإصدار 2.0. **جهاز الشبكة المتخصص (Network appliance)** جهاز مخصص لوظيفة شبكية يتصل بالـ Switch كما يتصل الجهاز الطرفي، لكنه يحمل عادةً حركة شبكات كثيرة وحركة حرجة: **الـ Firewall** (Firewall/NGFW)، و**الـ Load Balancer** (Load balancer أو ADC)، و**الـ WLC**، و**مستشعر كشف التسلل أو مراقبة الشبكة** (IDS/NDR sensor)، و**أجهزة تحسين الـ WAN** وأجهزة التحكم في الوصول وغيرها. والهدف 2.2 يطلب أن تختار لمنفذها خصائص **VLAN** و**PoE** و**Port channel** و**LACP** المناسبة. الفرق عن الأجهزة الطرفية البسيطة ثلاثة أمور: الجهاز غالباً يحتاج **عدة VLANs**، ويحتاج **سعة وتكراراً** فيُجمع بـ LACP، ويعمل غالباً **زوجاً للتوافر العالي** (High availability pair).

**1. الـ VLAN — Trunk أم Access Ports؟**

- **Trunk مع Interfaces فرعية على الجهاز:** الـ Firewall في الوضع الموجّه (Routed mode) يأخذ Trunk واحداً (أو قناة واحدة) يحمل VLANs كل المناطق الأمنية الداخلية (مستخدمون، Servers، ضيوف)، ويُنشئ لكل VLAN Interface فرعية تكون Gateway تلك الشبكة ومنطقة أمنية. التصميم مرن ويوفر الـ Ports.
- **Access Port لكل Area:** بعض التصاميم تفضل Port فيزيائياً لكل Area، خاصة للـ Area الخارجية (Outside) نحو مزود الإنترنت، لفصل فيزيائي واضح.
- **WLC:** Trunk يحمل VLAN الإدارة وكل VLANs المستخدمين اللاسلكيين.
- **الـ Load Balancer:** في تصميم الذراع الواحدة (One-arm) يكفيه Trunk أو Port واحد، وفي تصميم الذراعين (Two-arm) يحتاج شبكتين، غالباً على Trunk.
- **مستشعر سلبي (IDS/NDR):** لا يحتاج VLAN بالمعنى المعتاد؛ منفذه **وجهة نسخ للـ Ports (SPAN destination)** يتلقى نسخة من حركة Ports أو VLANs أخرى، ولا يرسل إلى الشبكة من هذا الـ Port.

**2. قناة الـ Ports وLACP.** أغلب الـ Firewalls والـ Load Balancers والـ Controllers الحديثة تدعم تجميع الـ Ports، وأغلبها يدعم **LACP** (تسميها بعض الشركات «Aggregate interface» أو «802.3ad» أو «EtherChannel»)، وبعضها يدعم الوضع الثابت فقط، مثل Controllers AireOS القديمة. اضبط القناة على الـ Switch بالوضع المطابق، وضع إعدادات الـ Trunk على `Port-channel`. وللتكرار الحقيقي وزّع أعضاء القناة على **عضوين في Packet Switches** (Cross-stack EtherChannel) أو على اثنين من الـ Switches يعملان جهازاً منطقياً واحداً، فلا يقطع تعطل Switch واحد الجهاز.

**3. زوج التوافر العالي.** في زوج نشط/احتياطي (Active/Standby)، يتصل كل جهاز بـ Interfaces البيانات نفسها في الـ VLANs نفسها، وبينهما **Link مراقبة وتزامن** (Failover/HA link) تُخصَّص لها VLAN معزولة أو Cable مباشر. عند الانتقال يستلم الجهاز الاحتياطي عناوين IP (وغالباً عناوين MAC الافتراضية) ويرسل **ARP غير مطلوب (Gratuitous ARP)** فيُحدّث الـ Switch جدول MAC، فتنتقل الحركة إليه. لذلك يجب أن تكون كل VLANs البيانات **مسموحاً بها على Ports الجهازين كليهما**، وإلا ينجح الانتقال على الجهاز ويفشل على الشبكة.

**4. STP.** الجهاز في الوضع الموجّه لا يشارك في STP، فاجعل منفذه حافة: `spanning-tree portfast trunk` أو `spanning-tree portfast edge trunk` حسب الإصدار، ليعود إلى الإرسال فوراً بعد الانتقال أو إعادة التشغيل. لكن انتبه: بعض الـ Firewalls في **الوضع الشفاف (Transparent mode)** تعمل كـ Bridge وقد تمرر BPDU بين واجهتيها حسب الطراز والإعداد؛ حينها يجب أن يعرف المصمم كيف يتعامل STP مع الجهاز قبل تفعيل BPDU guard.

**5. PoE وخصائص أخرى.** معظم هذه الأجهزة لها مزودات طاقة خاصة، فلا تحتاج PoE، والأفضل `power inline never` على منافذها. ولا يُستحسن أمن الـ Ports على Ports الأجهزة ذات العناوين الافتراضية المتنقلة. ويُكتب وصف دقيق (`description`) يذكر اسم الجهاز ومنفذه ودوره، لأن هذه الـ Ports أكثر ما يُراجع عند الأعطال.

| الجهاز | وضع الـ Port المعتاد | التجميع | STP |
|---|---|---|---|
| Firewall موجّه بـ Interfaces فرعية | Trunk بقائمة سماح محددة | LACP غالباً | Edge trunk + BPDU guard |
| زوج Firewall نشط/احتياطي | Trunk متطابق على الجهازين + VLAN مستقلة لـ Link المراقبة | LACP لكل جهاز | Edge trunk |
| WLC | Trunk (إدارة + VLANs المستخدمين) | LAG: ثابت في AireOS، وحسب الإصدار في 9800 | Edge trunk |
| Load Balancer One-arm | Trunk أو Access Port | LACP اختياري | Edge |
| مستشعر IDS سلبي | وجهة SPAN | لا | لا ينطبق |

#### مثال عملي

زوج Firewall FW-A وFW-B (نشط/احتياطي) يتصل كل منهما بقناة LACP من اثنين من الـ Ports موزعين على عضوين في Packet الـ Switches CORE-STK، ويحمل الـ Trunk الـ VLANs 10 و20 و30. Link المراقبة على VLAN 900 بـ Access Port لكل جهاز. وأخيراً مستشعر IDS يتلقى نسخة من حركة قناة FW-A.

```text
CORE-STK(config)# vlan 900
CORE-STK(config-vlan)# name FW-FAILOVER
CORE-STK(config-vlan)# exit
CORE-STK(config)# interface range GigabitEthernet1/0/10 , GigabitEthernet2/0/10
CORE-STK(config-if-range)# description FW-A data (cross-stack LACP)
CORE-STK(config-if-range)# channel-group 21 mode active
CORE-STK(config-if-range)# exit
CORE-STK(config)# interface Port-channel21
CORE-STK(config-if)# description FW-A inside trunk
CORE-STK(config-if)# switchport mode trunk
CORE-STK(config-if)# switchport nonegotiate
CORE-STK(config-if)# switchport trunk native vlan 999
CORE-STK(config-if)# switchport trunk allowed vlan 10,20,30
CORE-STK(config-if)# spanning-tree portfast edge trunk
CORE-STK(config-if)# exit
! Port-channel22 للجهاز FW-B بالإعداد نفسه على Gi1/0/11 وGi2/0/11
CORE-STK(config)# interface GigabitEthernet1/0/12
CORE-STK(config-if)# description FW-A failover link
CORE-STK(config-if)# switchport mode access
CORE-STK(config-if)# switchport access vlan 900
CORE-STK(config-if)# spanning-tree portfast
CORE-STK(config-if)# exit
CORE-STK(config)# monitor session 1 source interface Port-channel21 both
CORE-STK(config)# monitor session 1 destination interface GigabitEthernet1/0/48
CORE-STK(config)# end
CORE-STK# show etherchannel summary | include Po21|Po22
21     Po21(SU)        LACP      Gi1/0/10(P)     Gi2/0/10(P)
22     Po22(SU)        LACP      Gi1/0/11(P)     Gi2/0/11(P)
CORE-STK# show monitor session 1
Session 1
---------
Type                     : Local Session
Source Ports             :
    Both                 : Po21
Destination Ports        : Gi1/0/48
```

المخرجات تمثيلية مختصرة. لاحظ أن أعضاء كل قناة على العضوين 1 و2 في الـ Packet، فتعطل Switch واحد لا يقطع أياً من الجهازين. وأن القائمة المسموح بها على Po21 وPo22 متطابقة. وأن Port وجهة SPAN لا يُستخدم لأي حركة أخرى.

```mermaid
flowchart TB
    subgraph STK["CORE-STK (switch stack)"]
        M1["Member 1"]
        M2["Member 2"]
    end
    FWA["FW-A (active)"] == "Po21 LACP - Trunk 10,20,30" === M1
    FWA == "Po21" === M2
    FWB["FW-B (standby)"] == "Po22 LACP - Trunk 10,20,30" === M1
    FWB == "Po22" === M2
    FWA -. "failover VLAN 900" .- FWB
    M1 -- "SPAN Po21 to Gi1/0/48" --> IDS["IDS sensor"]
```

#### الأخطاء الشائعة

- **قائمة سماح مختلفة** على Ports الجهاز النشط والاحتياطي، فينجح الانتقال وتنقطع شبكة معينة.
- **وضع تجميع غير متطابق**: LACP على الـ Switch وجهاز يدعم الثابت فقط، أو العكس.
- **توزيع القناة على اثنين من الـ Switches مستقلين** لا يعملان جهازاً منطقياً واحداً، فلا تتكون القناة.
- **وضع Link المراقبة في VLAN مشتركة** مع حركة أخرى أو تمريرها على مسار غير موثوق، فيظن كل جهاز أن الآخر تعطل فيصبح الاثنان نشطين (Split brain).
- **غياب PortFast**، فيتأخر رجوع Port الجهاز إلى الإرسال نحو 30 ثانية بعد كل إعادة تشغيل له أو تذبذب في وصلته، فيطول انقطاع الانتقال.
- **استخدام Port وجهة SPAN لحركة عادية**: الـ Port في هذا الدور لا يعمل Access Port طبيعياً.

#### استكشاف الأعطال

1. `show etherchannel summary` و`show lacp neighbor`: هل الجهاز يتفاوض؟ وهل الأعضاء `(P)`؟
2. `show interfaces trunk`: قارن القوائم والأصلية بين Ports الجهازين في الزوج.
3. `show mac address-table address <vMAC>` بعد الانتقال: هل انتقل عنوان MAC إلى قناة الجهاز الجديد؟
4. `show logging`: رسائل انتقال MAC، أو تعليق أعضاء القناة، أو تعطل Ports.
5. `show spanning-tree interface <if> portfast` أو `detail`: هل الـ Port حافة؟
6. `show monitor session all`: المصدر والوجهة لمستشعر IDS، والتأكد من الاتجاه `both` إن لزم.
7. من الجهاز نفسه: حالة الزوج، وحالة كل Interface، وهل تصله Frames Link المراقبة.

#### نقاط مهمة للامتحان

- الـ Firewall الموجّه يأخذ عادةً **Trunk** يحمل VLANs الـ Areas، مع **Interface فرعية** لكل VLAN على الجهاز.
- التجميع نحو الأجهزة بـ **LACP** في الغالب، مع **وضع مطابق** لما يدعمه الجهاز (بعضها ثابت فقط).
- للتكرار: وزّع أعضاء القناة على عضوين في Packet أو على زوج Switches منطقي واحد.
- زوج HA: الـ VLANs نفسها على Ports الجهازين، وLink مراقبة معزولة، وARP غير مطلوب عند الانتقال.
- المستشعر السلبي يتصل بـ Port **وجهة SPAN**: `monitor session <n> source ...` و`destination ...`.
- PoE غير مطلوب لهذه الأجهزة عادةً.

#### أسئلة مراجعة

1. Firewall في الوضع الموجّه يحمي أربع شبكات داخلية، وله اثنان من الـ Ports فقط. كيف تصمم توصيله بالـ Switch؟
   <details><summary>الإجابة</summary>تجمع الـ Ports الاثنين في قناة LACP (`channel-group <n> mode active`)، وتجعل `Port-channel` Trunk Port يحمل VLANs الشبكات الأربع فقط، وعلى الـ Firewall Interface فرعية لكل VLAN تكون بوابتها. يمكن بدلاً من ذلك تخصيص Port للـ Area الخارجية إن لزم فصلها فيزيائياً.</details>
2. بعد انتقال الـ Firewall من FW-A إلى FW-B انقطعت شبكة الضيوف وحدها. ما أول ما تفحصه؟
   <details><summary>الإجابة</summary>قائمة السماح على قناة FW-B: الأرجح أن VLAN الضيوف مسموح بها على Ports FW-A فقط. Ports الزوج يجب أن تكون متطابقة.</details>
3. لماذا توزع عضوي قناة الـ Firewall على عضوين مختلفين في Packet الـ Switches؟
   <details><summary>الإجابة</summary>كي يبقى الـ Firewall متصلاً إذا تعطل أحد أعضاء الـ Packet. الـ Packet تظهر جهازاً منطقياً واحداً، فتقبل قناة واحدة موزعة على عضوين (Cross-stack EtherChannel).</details>
4. تريد أن يرى مستشعر IDS كل حركة قناة الـ Firewall دون أن يكون في مسارها. ماذا تضبط؟
   <details><summary>الإجابة</summary>SPAN Session: `monitor session 1 source interface Port-channel21 both` و`monitor session 1 destination interface <منفذ المستشعر>`، والتحقق بـ `show monitor session 1`.</details>
5. Controller لاسلكي قديم يعمل بـ AireOS، وضبطت قناته على الـ Switch بـ `mode active`. لماذا لم تتكون؟
   <details><summary>الإجابة</summary>لأن LAG في AireOS ثابت لا يرسل رسائل LACP، فالـ Switch في وضع active لا يجد شريكاً يتفاوض معه. يجب `channel-group <n> mode on`.</details>
6. ما خطر وضع Link المراقبة بين جداري الزوج في VLAN المستخدمين؟
   <details><summary>الإجابة</summary>ازدحام أو عطل في شبكة المستخدمين قد يقطع رسائل المراقبة، فيظن كل جهاز أن الآخر تعطل ويصبح الاثنان نشطين، فتتعارض عناوين IP وMAC. لذلك تُعزل في VLAN أو Cable خاص.</details>

#### اللابات وبنك الأسئلة

- لا يوجد في المستودع بعد Lab مربوط بهذا الموضوع في الإصدار 2.0 (أساسي أو متوسط أو متقدم). الأقرب عملياً: [Lab 11-02: Campus WLC Integration - LAG, DHCP Relay, AP Groups, Guest Isolation and a FlexConnect Branch](../../../ccna/11-wireless-networking/labs/ccna-lab-11-02-campus-wlc-integration/README.md) (المستوى المتوسط) لتوصيل Controller بقناة LAG، و[Lab 08-02: LACP, PAgP and Static EtherChannel (Layer 2 and Layer 3)](../../../ccna/08-stp-and-etherchannel/labs/ccna-lab-08-02-lacp-etherchannel/README.md) (المستوى المتوسط) لأوضاع التجميع.
- [بنك أسئلة الموضوع 2.2.e في الإصدار 2.0](../../../questions/ccna-200-301-v2.0/2.2.e.yaml) (20 سؤالاً أصلياً، وتجده أيضاً في [محاكي الامتحان](../../../exam/index.html)). وللتدريب الإضافي من الإصدار 1.1: الأقرب [بنك أسئلة الموضوع 1.1.c في الإصدار 1.1](../../../questions/ccna-200-301-v1.1/1.1.c.yaml) (الـ Firewalls وIPS) و[بنك 2.4](../../../questions/ccna-200-301-v1.1/2.4.yaml) (EtherChannel).
- [وحدة CCNA 08: STP and EtherChannel](../../../ccna/08-stp-and-etherchannel/README.md) و[وحدة CCNA 06: VLANs and Trunking](../../../ccna/06-vlans-and-trunking/README.md) و[وحدة CCNA 11: Wireless Networking](../../../ccna/11-wireless-networking/README.md).
- أقسام مرتبطة في كتاب الإصدار 1.1: [1.1.c الـ Firewalls وIPS](../ccna-200-301-v1.1/01-network-fundamentals.md#topic-1.1.c)، و[1.1.e الـ Controllers](../ccna-200-301-v1.1/01-network-fundamentals.md#topic-1.1.e)، و[2.4 EtherChannel](../ccna-200-301-v1.1/02-network-access.md#topic-2.4)، و[2.7 توصيلات مكونات الشبكة اللاسلكية](../ccna-200-301-v1.1/02-network-access.md#topic-2.7).

<a id="topic-2.3"></a>
### 2.3 — التحقق من دقة توثيق الشبكة بـ CDP وLLDP (Validate the accuracy of network documentation using CDP and LLDP)

#### الشرح

صياغة هذا الهدف تغيرت عن الإصدار 1.1. كان المطلوب «إعداد بروتوكولات الاكتشاف والتحقق منها»، وصار المطلوب **استخدامها للتحقق من أن توثيق الشبكة صحيح**. التوثيق، أي مخطط الشبكة (Topology diagram) وجداول الـ Ports وقوائم الأجهزة، يتقادم بسرعة: يُنقل Cable في غرفة الاتصالات، أو يُستبدل جهاز، أو يُضاف Switch مؤقت ولا يُحدَّث المخطط. وبروتوكولات الاكتشاف في الطبقة الثانية تخبرك بالحقيقة الحالية: **من الـ Neighbor المتصل فعلاً بكل Port، وعلى أي Port عنده.**

**بروتوكول اكتشاف Cisco (Cisco Discovery Protocol — CDP)** خاص بـ Cisco، يعمل في الطبقة الثانية مباشرة فوق Ethernet دون حاجة إلى IP، ويرسل إلى عنوان الـ Multicast `01:00:0C:CC:CC:CC`. مفعل افتراضياً على أجهزة Cisco، وإصداره الافتراضي CDPv2، ويرسل كل **60 ثانية**، ويحتفظ الـ Neighbor بالمعلومة **180 ثانية** (Holdtime) إن لم يتلق تحديثاً.

**بروتوكول اكتشاف الطبقة الثانية (Link Layer Discovery Protocol — LLDP)** معيار IEEE 802.1AB تفهمه أجهزة كل الشركات، ويرسل إلى `01:80:C2:00:00:0E`. في IOS هو **متوقف افتراضياً** ويُفعَّل بـ `lldp run`، والقيم الافتراضية: إرسال كل **30 ثانية**، ومدة احتفاظ **120 ثانية**، وتأخير إعادة التهيئة ثانيتان. يحمل معلوماته في وحدات **TLV** (نوع وطول وقيمة)، منها إلزامية: معرف الهيكل (Chassis ID) ومعرف الـ Port (Port ID) ومدة الصلاحية (TTL)، ومنها اختيارية مثل اسم النظام ووصفه وقدراته وعنوان الإدارة. وامتداده **LLDP-MED** يضيف معلومات لأجهزة الوسائط مثل الهواتف.

| الخاصية | CDP | LLDP |
|---|---|---|
| المعيار | Cisco فقط | IEEE 802.1AB |
| الحالة الافتراضية في IOS | مفعل | متوقف (`lldp run`) |
| فترة الإرسال الافتراضية | 60 ثانية | 30 ثانية |
| مدة الاحتفاظ الافتراضية | 180 ثانية | 120 ثانية |
| التفعيل العام | `cdp run` | `lldp run` |
| التحكم على الـ Port | `cdp enable` / `no cdp enable` | `lldp transmit` و`lldp receive` (كل اتجاه منفصل) |
| ضبط الـ Timers | `cdp timer` و`cdp holdtime` | `lldp timer` و`lldp holdtime` |

**ماذا تقارن بالتوثيق؟** من `show cdp neighbors` و`show lldp neighbors` تحصل لكل Port محلي على: **اسم الـ Neighbor** (Device ID)، و**منفذه** (Port ID)، و**قدراته** (Capability: Router أو Switch أو هاتف أو Access Point...)، و**الطراز** (Platform في CDP). ومن صيغة `detail` تحصل أيضاً على **عنوان الإدارة** و**إصدار البرمجيات**، وفي CDP على **الشبكة الأصلية** و**Duplex** واسم نطاق VTP. هذه هي الحقول التي تقارنها بجدول التوصيلات: هل `Gi1/0/49` في ASW1 متصل فعلاً بـ `Gi1/0/1` في DSW1 كما في المخطط؟ هل الطراز والإصدار المذكوران في سجل الأصول صحيحان؟ هل عنوان الإدارة في التوثيق هو العنوان الفعلي؟

**رموز القدرات (Capability codes)** الأكثر ظهوراً: في CDP `R` Router، و`S` Switch، و`I` جهاز IGMP، و`H` Host، و`P` هاتف، و`T` Bridge شفاف، و`B` Bridge توجيه المصدر، و`r` مكرر. وفي LLDP `(R)` Router، و`(B)` Bridge أي Switch، و`(T)` هاتف، و`(W)` Access Point لاسلكية، و`(S)` محطة، و`(P)` مكرر، و`(C)` جهاز DOCSIS، و`(O)` أخرى.

**تنبيه في القراءة:** عمود `Local Intrfce` (أو `Local Intf`) هو منفذك أنت، وعمود `Port ID` هو Port **الـ Neighbor**. الخلط بينهما أشهر خطأ في أسئلة هذا الموضوع.

**الاعتبارات الأمنية:** هذه البروتوكولات ترسل معلومات حساسة (الطراز والإصدار والعناوين) بنص واضح. الممارسة المعتادة: إبقاؤها على الـ Links الداخلية بين أجهزة البنية التحتية ونحو الهواتف والـ Access Points، وتعطيلها على الـ Ports المواجهة للإنترنت أو للأطراف غير الموثوقة بـ `no cdp enable` و`no lldp transmit` و`no lldp receive`.

#### مثال عملي

التوثيق يقول: ASW1 `Gi1/0/49` ← DSW1 `Gi1/0/1`، وASW1 `Gi1/0/50` ← DSW2 `Gi1/0/1`، وASW1 `Gi1/0/24` ← طابعة. نتحقق:

```text
ASW1# show cdp neighbors
Capability Codes: R - Router, T - Trans Bridge, B - Source Route Bridge
                  S - Switch, H - Host, I - IGMP, r - Repeater, P - Phone
Device ID        Local Intrfce     Holdtme    Capability  Platform  Port ID
DSW1             Gig 1/0/49        151             R S I  C9300-48P Gig 1/0/1
DSW1             Gig 1/0/50        146             R S I  C9300-48P Gig 1/0/2
SEP00AEF4BB0202  Gig 1/0/5         170            H P     IP Phone  Port 1

ASW1# show lldp neighbors
Capability codes:
    (R) Router, (B) Bridge, (T) Telephone, (C) DOCSIS Cable Device
    (W) WLAN Access Point, (P) Repeater, (S) Station, (O) Other
Device ID           Local Intf     Hold-time  Capability      Port ID
DSW1                Gi1/0/49       112        B,R             Gi1/0/1
DSW1                Gi1/0/50       108        B,R             Gi1/0/2
PRN-2F-01           Gi1/0/23       98         S               001122334455
```

المخرجات تمثيلية. النتائج مقابل التوثيق:

| الـ Port المحلي | التوثيق | الواقع من CDP/LLDP | النتيجة |
|---|---|---|---|
| Gi1/0/49 | DSW1 Gi1/0/1 | DSW1 Gi1/0/1 | صحيح |
| Gi1/0/50 | DSW2 Gi1/0/1 | **DSW1** Gi1/0/2 | خطأ: الـ Link الثانية إلى DSW1 وليس DSW2، فلا تكرار حقيقي بين سويتشي التوزيع |
| Gi1/0/24 | طابعة | لا Neighbor؛ الطابعة على **Gi1/0/23** | التوثيق يحتاج تحديثاً (أو الـ Cable نُقل) |

الطابعة لا تدعم CDP لكنها ترسل LLDP، لذلك ظهرت في جدول LLDP فقط، وPort ID عندها عنوان MAC لأن بعض الأجهزة تعرّف منفذها هكذا. وللوصول إلى عنوان الإدارة والإصدار:

```text
ASW1# show cdp neighbors GigabitEthernet1/0/50 detail
Device ID: DSW1
Entry address(es):
  IP address: 10.99.0.1
Platform: cisco C9300-48P,  Capabilities: Router Switch IGMP
Interface: GigabitEthernet1/0/50,  Port ID (outgoing port): GigabitEthernet1/0/2
Holdtime : 139 sec
Version :
Cisco IOS Software [...], Version 17.x [...]
Native VLAN: 999
Duplex: full
```

```mermaid
flowchart LR
    A["Documentation<br/>diagram + port table"] --> C{"Compare per local port"}
    B["show cdp/lldp neighbors (detail)"] --> C
    C -- "match" --> D["Mark verified"]
    C -- "mismatch" --> E["Physical check or update docs<br/>then re-verify"]
```

#### الأخطاء الشائعة

- **قراءة `Port ID` على أنه الـ Port المحلي**، فيُستنتج توصيل معكوس.
- **افتراض أن غياب الـ Neighbor يعني عدم وجود جهاز**: الجهاز قد لا يدعم CDP، أو LLDP متوقف، أو البروتوكول معطل على الـ Port.
- **نسيان `lldp run`** ثم القول إن الأجهزة غير التابعة لـ Cisco «لا تظهر».
- **الوثوق بمعلومة قديمة**: الـ Neighbor يبقى في الجدول حتى انتهاء Holdtime (حتى 180 ثانية في CDP) بعد فصل الـ Cable.
- **ترك CDP وLLDP مفعلين نحو الإنترنت** فيكشفان الطراز والإصدار.

#### استكشاف الأعطال

1. `show cdp` و`show lldp`: هل البروتوكول مفعل عموماً؟ وما الـ Timers؟
2. `show cdp interface <if>` و`show lldp interface <if>`: هل هو مفعل على هذا الـ Port بالذات (إرسالاً واستقبالاً)؟
3. `show cdp neighbors` و`show lldp neighbors`: الـ Neighbors الحاليون؛ ثم `detail` أو `show cdp entry <name>` للتفاصيل.
4. `show cdp traffic` و`show lldp traffic`: هل تُرسل الـ Packets وتُستقبل؟ عداد الاستقبال الصفري يعني أن الـ Neighbor لا يرسل.
5. `clear cdp table` أو `clear lldp table` لمسح المعلومات القديمة، ثم الانتظار فترة إرسال واحدة.
6. عند عدم تطابق الأصلية أو Duplex تظهر رسائل CDP في السجل: `show logging | include CDP`.

#### نقاط مهمة للامتحان

- CDP: خاص بـ Cisco، مفعل افتراضياً، إرسال كل 60 ثانية واحتفاظ 180 ثانية، CDPv2 افتراضياً.
- LLDP: IEEE 802.1AB، متوقف افتراضياً في IOS (`lldp run`)، إرسال كل 30 ثانية واحتفاظ 120 ثانية.
- `Local Intrfce` منفذك، و`Port ID` Port الـ Neighbor.
- `detail` يعرض عنوان الإدارة والإصدار، وفي CDP أيضاً الشبكة الأصلية وDuplex.
- على الـ Port: `no cdp enable`، و`no lldp transmit`/`no lldp receive` كل اتجاه منفصل.
- البروتوكولان يعملان في الطبقة الثانية ولا يحتاجان عنوان IP.

#### أسئلة مراجعة

1. التوثيق يقول إن `Gi1/0/50` في ASW1 متصل بـ DSW2، و`show cdp neighbors` يظهر عليه `DSW1` بـ `Port ID Gig 1/0/2`. ماذا تستنتج وما أثره؟
   <details><summary>الإجابة</summary>الـ Link متصلة فعلياً بـ DSW1 على منفذه `Gi1/0/2`، فالتوثيق أو التوصيل خاطئ. الأثر أن ASW1 لا يملك مساراً إلى DSW2، فتعطل DSW1 يعزله كلياً رغم أن المخطط يوحي بالتكرار.</details>
2. Linux Server يرسل LLDP، ولا يظهر في `show lldp neighbors` على Cisco Switch، بينما الهواتف تظهر في CDP. ما أول أمر تفحصه؟
   <details><summary>الإجابة</summary>`show lldp`: الأرجح أن LLDP غير مفعل عموماً على الـ Switch لأنه متوقف افتراضياً في IOS؛ الحل `lldp run`، ثم التحقق من أن الـ Port لم يُعطل عليه `lldp receive`.</details>
3. فصلت Cable بين اثنين من الـ Switches وما زال الـ Neighbor يظهر في `show cdp neighbors`. لماذا؟ ومتى يختفي؟
   <details><summary>الإجابة</summary>لأن المعلومة تبقى حتى ينتهي Holdtime الذي بدأ عند آخر تحديث، وأقصاه 180 ثانية افتراضياً. يمكن مسحها فوراً بـ `clear cdp table`.</details>
4. أي أمر يعطيك عنوان IP لإدارة Cisco Neighbor وإصدار برمجياته دون الدخول إليه؟
   <details><summary>الإجابة</summary>`show cdp neighbors <if> detail` أو `show cdp entry <name>`، وفي LLDP `show lldp neighbors detail` (إذا أعلن الـ Neighbor عنوان الإدارة).</details>
5. Port في الـ Router يواجه مزود الإنترنت. ماذا تفعل بـ CDP وLLDP عليه ولماذا؟
   <details><summary>الإجابة</summary>تعطلهما على الـ Port: `no cdp enable` و`no lldp transmit` و`no lldp receive`، لأنهما يكشفان الطراز والإصدار والعناوين لطرف غير موثوق، ولا فائدة تشغيلية منهما هناك.</details>
6. في LLDP ظهر Neighbor قدرته `(W)`. ما نوع الجهاز؟ وما الذي تتوقعه في التوثيق لهذا الـ Port؟
   <details><summary>الإجابة</summary>Access Point لاسلكية. تتوقع في التوثيق أن الـ Port AP Port، بوضع وصول أو Trunk حسب نوعها (الموضوع 2.2.b) ومع PoE.</details>

#### اللابات وبنك الأسئلة

- [Lab 01-01: Small Office Network with CDP and LLDP Verification](../../../ccna/01-network-fundamentals/labs/ccna-lab-01-01-small-office-network/README.md) — المستوى الأساسي.
- [Lab 15-01: Management plane baseline: syslog, SNMPv3, NTP, CDP/LLDP and configuration backup](../../../ccna/15-device-management/labs/ccna-lab-15-01-syslog-snmpv3-backup/README.md) — المستوى الأساسي.
- [Lab 20-01: Initial router setup and verification: CLI, addressing, hardening, SSH and CDP/LLDP](../../../ccna/20-router-fundamentals/labs/ccna-lab-20-01-initial-router-setup/README.md) — المستوى الأساسي.
- [Lab 01-02: Branch Office with Two Subnets, Local DNS and Network Documentation](../../../ccna/01-network-fundamentals/labs/ccna-lab-01-02-branch-two-subnets-dns/README.md) — المستوى المتوسط.
- [Lab 06-02: VTP Domains, Voice VLAN and a Dedicated Management VLAN](../../../ccna/06-vlans-and-trunking/labs/ccna-lab-06-02-vtp-voice-management-vlan/README.md) — المستوى المتوسط.
- [Lab 01-03: Diagnosing a Mis-Cabled and Mis-Addressed Office Network](../../../ccna/01-network-fundamentals/labs/ccna-lab-01-03-office-fault-diagnosis/README.md) — المستوى المتقدم.
- [Lab 20-03: Router boot and recovery fault hunt: configuration register, lost startup-config, interface and SSH faults](../../../ccna/20-router-fundamentals/labs/ccna-lab-20-03-boot-and-recovery-faults/README.md) — المستوى المتقدم.
- [بنك أسئلة الموضوع 2.3 في الإصدار 2.0](../../../questions/ccna-200-301-v2.0/2.3.yaml) (20 سؤالاً أصلياً، وتجده أيضاً في [محاكي الامتحان](../../../exam/index.html)). وللتدريب الإضافي من الإصدار 1.1: [بنك أسئلة الموضوع 2.3 في الإصدار 1.1](../../../questions/ccna-200-301-v1.1/2.3.yaml) في [محاكي الامتحانات](../../../exam/index.html).
- [وحدة CCNA 01: Network Fundamentals](../../../ccna/01-network-fundamentals/README.md) و[وحدة CCNA 15: Device Management](../../../ccna/15-device-management/README.md).
- قسم مرتبط: [2.3 بروتوكولات الاكتشاف في كتاب الإصدار 1.1](../ccna-200-301-v1.1/02-network-access.md#topic-2.3).

<a id="topic-2.4"></a>
### 2.4 — استكشاف أعطال الاتصال وتشغيل الأجهزة بأوامر show والسجلات وping وtraceroute والتقاط الحزم (Troubleshoot basic Layer 2/Layer 3 connectivity and device operations using show commands (including show logs), ping, extended ping, trace route, and packet capture output)

#### الشرح

هذا الهدف جديد بصيغته في الإصدار 2.0، وهو هدف «أدوات»: يطلب أن تستكشف أعطال **الاتصال في الطبقتين الثانية والثالثة** وأعطال **تشغيل الأجهزة نفسها** بخمس أدوات محددة: أوامر **show** (ومنها **السجلات**)، و**ping**، و**ping الممتد**، و**traceroute**، و**مخرجات التقاط الـ Packets**. المطلوب ليس حفظ الأوامر فقط، بل قراءة مخرجاتها واستنتاج مكان العطل.

**المنهج قبل الأدوات.** استكشاف الأعطال المنظم يمر بخطوات: تحديد المشكلة بدقة (من؟ إلى أين؟ منذ متى؟ ما الذي تغير؟)، ثم جمع المعلومات، ثم وضع فرضية واختبارها، ثم تطبيق الحل والتحقق منه، ثم التوثيق. وأشهر الأساليب: **من الأسفل إلى الأعلى** (Bottom-up) بدءاً من الطبقة الفيزيائية، و**من الأعلى إلى الأسفل** (Top-down) بدءاً من التطبيق، و**التقسيم** (Divide and conquer) بالبدء من الطبقة الثالثة بـ ping ثم النزول أو الصعود حسب النتيجة، و**تتبع المسار** (Follow the path) جهازاً جهازاً، و**المقارنة** مع جهاز سليم أو مع إعداد معروف.

**1. أوامر show في الطبقة الثانية:** `show interfaces status` (الحالة والـ VLAN والسرعة)، و`show interfaces <if>` (العدادات والأخطاء)، و`show vlan brief`، و`show interfaces trunk`، و`show mac address-table` (هل تعلّم الـ Switch عنوان الجهاز وعلى أي Port؟)، و`show spanning-tree vlan <id>`، و`show etherchannel summary`، و`show cdp neighbors`، و`show interfaces status err-disabled`.

**في الطبقة الثالثة:** `show ip interface brief`، و`show ip route` (هل يوجد مسار؟ وما الـ Next Hop؟)، و`show ip arp` (هل حُل عنوان الـ Next Hop إلى MAC؟)، و`show ipv6 interface brief` و`show ipv6 route` و`show ipv6 neighbors`، و`show ip protocols` و`show ip ospf neighbor` للـ Routing Protocols، و`show access-lists` (عدادات المطابقة).

**لتشغيل الجهاز (Device operations):** `show version` (البرمجيات ومدة التشغيل وسبب آخر إعادة تشغيل وسجل الإعداد Config register)، و`show processes cpu sorted` (هل المعالج مرهق؟)، و`show processes memory sorted`، و`show environment` (المراوح والحرارة ومزودات الطاقة، والصيغة حسب المنصة)، و`show inventory`، و`show running-config` ومقارنته بالمعتمد.

**2. السجلات (show logging).** يعرض `show logging` إعدادات التسجيل ثم محتوى **الـ Buffer**. كل رسالة بالصيغة `%FACILITY-SEVERITY-MNEMONIC: text`، مثل `%LINEPROTO-5-UPDOWN` أو `%SPANTREE-2-BLOCK_BPDUGUARD`. الرقم في الوسط مستوى الخطورة:

| المستوى | الاسم | مثال |
|---|---|---|
| 0 | Emergencies | النظام غير صالح للعمل |
| 1 | Alerts | يلزم تدخل فوري |
| 2 | Critical | حالة حرجة (مثل إغلاق Port بحماية STP) |
| 3 | Errors | أخطاء (مثل `%LINK-3-UPDOWN`) |
| 4 | Warnings | تحذيرات (مثل تذبذب MAC أو عدم تطابق الأصلية) |
| 5 | Notifications | حدث طبيعي مهم (مثل `%LINEPROTO-5-UPDOWN`) |
| 6 | Informational | معلومات |
| 7 | Debugging | رسائل التصحيح |

ضبط مستوى يعني تسجيل هذا المستوى **وكل ما هو أخطر منه** (رقم أصغر). ولتكون السجلات مفيدة: `logging buffered <size> <level>`، و`service timestamps log datetime msec` مع ساعة مضبوطة بـ NTP كي تربط الأحداث بين الأجهزة، ويمكن تصفية العرض بـ `show logging | include <كلمة>`.

**3. ping.** يرسل ICMP Echo Request وينتظر Echo Reply. رموز النتيجة في IOS:

| الرمز | المعنى |
|---|---|
| `!` | وصل الرد |
| `.` | انتهت الـ Timeout دون رد |
| `U` | وصلت رسالة «الوجهة غير قابلة للوصول» (Unreachable) من جهاز في الطريق |
| `Q` | طلب إبطاء المصدر (Source quench) |
| `M` | تعذر التجزئة (يلزمها ping بعلامة منع التجزئة DF) |
| `?` | نوع Packet غير معروف |
| `&` | انتهى عمر الـ Packet (TTL) |

النقطة الأولى في `.!!!!` أمر طبيعي غالباً: الـ Router احتاج ARP لحل عنوان الـ Next Hop فأسقط الـ Packet الأولى.

**4. ping الممتد (Extended ping).** اكتب `ping` وحدها في الوضع المميز فيسألك عن الحقول: عدد التكرار، وحجم الـ Packet، والـ Timeout، وعنوان أو **Interface المصدر**، وعلامة **DF**، ونوع الخدمة، ونمط البيانات، و**مدى أحجام متدرج** (Sweep). أهم استخداماته: **اختيار المصدر** لاختبار مسار العودة (الوجهة قد تعرف طريقها إلى شبكة الـ Interface الخارجة ولا تعرف طريقها إلى شبكة المستخدمين)، و**اختبار MTU** بحجم كبير مع DF، و**تكرار مرتفع** لكشف الفقد المتقطع. ويمكن كتابة كثير من ذلك في سطر واحد: `ping 10.20.20.10 source vlan 10 repeat 100 size 1500 df-bit`.

**5. traceroute.** يرسل حزماً بقيم TTL متزايدة (1 ثم 2 ثم 3...)، فيرد كل Router في الطريق برسالة «انتهى العمر» (ICMP Time Exceeded)، فتعرف الـ Hops واحدة واحدة. في IOS يرسل UDP Packets إلى Ports عالية (تبدأ عادةً من 33434)، وفي Windows يرسل الأمر `tracert` Packets ICMP Echo. في المخرجات: `*` لا رد خلال الـ Timeout، و`!H` الجهاز غير قابل للوصول، و`!N` الشبكة غير قابلة للوصول، و`!A` ممنوع إدارياً (غالباً ACL)، و`!P` البروتوكول غير قابل للوصول. وتوقف التتبع عند Hop معينة مع نجوم متتالية يدل غالباً على أن العطل بعد آخر Hop ردت: مسار مفقود، أو ACL، أو مشكلة في مسار العودة. وصيغته الممتدة تسمح أيضاً باختيار المصدر.

**6. التقاط الـ Packages (Packet capture).** حين لا تكفي الأوامر، ترى الـ Packages نفسها. الوسائل: **Wireshark** على حاسوب، أو **SPAN** (نسخ حركة Port أو VLAN إلى Port عليه جهاز التقاط)، أو **الالتقاط المضمن (Embedded Packet Capture)** في IOS XE بالأمر `monitor capture`. والمطلوب في الامتحان «مخرجات» الالتقاط: أن تقرأ عناوين المصدر والوجهة في الطبقتين الثانية والثالثة، والبروتوكول، وعلامات TCP (SYN ثم SYN-ACK ثم ACK للـ Handshake، وRST للرفض)، وطلبات ARP بلا ردود، وطلبات DHCP بلا عروض، وإعادة الإرسال المتكررة. مثلاً: SYN يتكرر دون SYN-ACK يعني أن الـ Package لا تصل أو أن الرد لا يعود، أما SYN يليه RST فيعني أن الـ Server وصل ورفض لأن الخدمة غير مستمعة على الـ Port.

#### مثال عملي

الشكوى: الحاسوب `10.10.10.50` في VLAN 10 لا يفتح Server الويب `10.20.20.10` في VLAN 20، وكلاهما خلف DSW1. نتبع المسار:

```text
DSW1# ping 10.20.20.10 source vlan 10 repeat 20
Type escape sequence to abort.
Sending 20, 100-byte ICMP Echos to 10.20.20.10, timeout is 2 seconds:
Packet sent with a source address of 10.10.10.1
....................
Success rate is 0 percent (0/20)

DSW1# show ip arp 10.20.20.10
Protocol  Address          Age (min)  Hardware Addr   Type   Interface
Internet  10.20.20.10              0   Incomplete      ARPA

DSW1# show mac address-table vlan 20
          Mac Address Table
-------------------------------------------
Vlan    Mac Address       Type        Ports
----    -----------       --------    -----
(لا يوجد أي عنوان على منفذ الخادم)

DSW1# show logging | include 1/0/15
*Mar  3 09:14:22.418: %SPANTREE-2-BLOCK_BPDUGUARD: Received BPDU on port GigabitEthernet1/0/15 with BPDU Guard enabled. Disabling port.
*Mar  3 09:14:22.420: %PM-4-ERR_DISABLE: bpduguard error detected on Gi1/0/15, putting Gi1/0/15 in err-disable state

DSW1# show interfaces status err-disabled
Port      Name           Status       Reason
Gi1/0/15  WEB-SRV-01     err-disabled bpduguard
```

المخرجات تمثيلية. السلسلة: ping فاشل بالنقاط → ARP غير مكتمل (`Incomplete`) أي لا يرد أحد في الطبقة الثانية → جدول MAC فارغ لـ Port الـ Server → السجل يذكر السبب: وُصل على Port الـ Server جهاز يرسل BPDU (Switch صغير أضافه أحدهم) فأغلقت BPDU guard الـ Port. الحل إزالة الجهاز الدخيل ثم `shutdown` و`no shutdown` على الـ Port، ثم التحقق:

```text
DSW1# ping 10.20.20.10 source vlan 10
.!!!!
Success rate is 80 percent (4/5), round-trip min/avg/max = 1/1/2 ms
DSW1# traceroute 10.20.20.10 source vlan 10 numeric
  1 10.20.20.10 1 msec 1 msec 1 msec
```

النقطة الأولى سببها ARP. والآن اختبار MTU بالـ ping الممتد لأن المستخدم يشكو بطء تحميل الملفات الكبيرة من مكتب فرعي عبر Tunnel:

```text
R1# ping 10.20.20.10 source GigabitEthernet0/0/1 size 1500 df-bit repeat 5
Sending 5, 1500-byte ICMP Echos to 10.20.20.10, timeout is 2 seconds:
Packet sent with the DF bit set
M.M.M
Success rate is 0 percent (0/5)
R1# ping 10.20.20.10 source GigabitEthernet0/0/1 size 1400 df-bit repeat 5
!!!!!
```

الرمز `M` يعني أن جهازاً في الطريق لا يستطيع تمرير 1500 بايت دون تجزئة، والعلامة DF تمنعه، فهناك Link بـ MTU أصغر (الـ Tunnel مثلاً). نجاح 1400 يحدد المدى.

وأخيراً التقاط على DSW1 لرؤية ما يحدث فعلاً لحركة الويب:

```text
DSW1# monitor capture CAP interface GigabitEthernet1/0/15 both
DSW1# monitor capture CAP match ipv4 any any
DSW1# monitor capture CAP start
DSW1# monitor capture CAP stop
DSW1# show monitor capture CAP buffer brief
 #   size   timestamp     source             destination      dscp    protocol
   0   74    0.000000   10.10.10.50      ->  10.20.20.10      0  BE   TCP
   1   60    0.000812   10.20.20.10      ->  10.10.10.50      0  BE   TCP
```

صيغة `monitor capture` وأعمدة العرض تختلف قليلاً حسب المنصة والإصدار. استخدمنا مرشحاً واسعاً (`any any`) لأن مرشح `match` بعنوانين محددين يصف اتجاهاً واحداً، فلرؤية الطلب والرد معاً بمرشح ضيق استخدم ACL تسمح بالاتجاهين؛ ويمكن تصدير الالتقاط إلى ملف pcap لفتحه في Wireshark. وفي التفاصيل ستعرف هل الـ Package الثانية SYN-ACK (الخدمة تعمل) أم RST (الخدمة متوقفة).

```mermaid
flowchart TD
    A["Define the problem: who, what, since when"] --> B["ping from the host / extended ping with source"]
    B -- "fails" --> C["L2/L3 show: ip int brief, arp, mac table, route"]
    B -- "works" --> F["Application layer: ports, ACL, packet capture"]
    C --> D["show logging: err-disable, link flaps, STP, MACFLAP"]
    D --> E["traceroute: where does the path stop?"]
    E --> G["Fix, re-test, document"]
    F --> G
```

#### الأخطاء الشائعة

- **ping من الـ Router دون تحديد المصدر**، فينجح لأن عنوان الـ Interface الخارجة معروف، بينما شبكة المستخدمين لا مسار عودة لها.
- **تفسير النقطة الأولى في `.!!!!` على أنها مشكلة**؛ هي غالباً ARP.
- **الاعتماد على traceroute وحده** مع أن بعض الأجهزة لا ترد على TTL أو تُقيَّد رسائل ICMP عندها، فتظهر `*` دون عطل حقيقي.
- **سجلات بلا طوابع زمنية دقيقة أو بلا NTP**، فيستحيل ربط الأحداث بين جهازين.
- **التقاط على الـ Port الخطأ أو باتجاه واحد**، فيُستنتج أن الرد لا يعود.
- **القفز إلى الحل دون تحقق** ثم عدم التوثيق.

#### استكشاف الأعطال

هذا القسم نفسه دليل للاستكشاف، والخلاصة كخطوات عملية لأي عطل اتصال:

1. ping الـ Gateway من الجهاز، ثم ping من الـ Gateway إلى الوجهة **بمصدر شبكة المستخدم**.
2. إذا فشل: `show ip interface brief` و`show ip route <dest>` و`show ip arp` على كل جهاز في المسار.
3. في الطبقة الثانية: `show mac address-table address <mac>` و`show interfaces status` و`show interfaces trunk` و`show spanning-tree vlan <id>`.
4. `show logging` بحثاً عن: `UPDOWN` و`ERR_DISABLE` و`BPDUGUARD` و`MACFLAP` و`NATIVE_VLAN_MISMATCH` وتغيرات OSPF Neighbors.
5. traceroute بالمصدر نفسه لتحديد آخر Hop سليمة، ثم ping الممتد بحجم كبير وDF إذا كانت الشكوى في الملفات الكبيرة فقط.
6. إذا كان الاتصال في الطبقة الثالثة سليماً والتطبيق لا يعمل: التقاط الـ Packets لرؤية الـ Handshake وأي RST أو إعادة إرسال، ومراجعة `show access-lists`.
7. لتشغيل الجهاز: `show version` (هل أعيد التشغيل؟ ولماذا؟) و`show processes cpu sorted` و`show environment`.

#### نقاط مهمة للامتحان

- رموز ping: `!` نجاح، و`.` الـ Timeout، و`U` غير قابل للوصول، و`M` تعذر التجزئة.
- ping الممتد يحدد **المصدر** والحجم والتكرار وعلامة **DF**؛ واختيار المصدر يختبر مسار العودة.
- traceroute في IOS بـ UDP Packets وTTL متزايد، وفي Windows (`tracert`) بـ ICMP Packets؛ `*` لا رد، و`!A` ممنوع إدارياً.
- مستويات Syslog من 0 (Emergencies) إلى 7 (Debugging)، وضبط مستوى يشمل كل ما هو أخطر منه؛ الصيغة `%FACILITY-SEVERITY-MNEMONIC`.
- `show interfaces status err-disabled` يعطي سبب الإغلاق، و`show ip arp` بقيمة `Incomplete` يعني أن الطبقة الثانية لا ترد.
- في الالتقاط: SYN متكرر بلا رد = الـ Packet لا تصل أو الرد لا يعود؛ SYN ثم RST = الـ Server وصل ورفض.

#### أسئلة مراجعة

1. من R1 ينجح `ping 10.20.20.10`، ومن حاسوب في `10.10.10.0/24` خلف R1 يفشل. أي اختبار على R1 يحاكي الحاسوب؟
   <details><summary>الإجابة</summary>ping الممتد بعنوان مصدر من شبكة الحاسوب، مثل `ping 10.20.20.10 source vlan 10` أو بعنوان Interface الـ Gateway. إن فشل فالأرجح أن الطرف البعيد أو جهازاً في الطريق لا يملك مسار عودة إلى `10.10.10.0/24`، أو أن ACL تمنعه.</details>
2. ظهرت النتيجة `U.U.U` عند ping. ماذا تعني؟
   <details><summary>الإجابة</summary>جهاز في الطريق يرد برسالة «غير قابل للوصول» (مثلاً لا يملك مساراً للوجهة)، و`.` بين الرموز سببها غالباً تحديد معدل إرسال رسائل ICMP Unreachable على ذلك الجهاز. ابحث بـ traceroute عن الجهاز الذي يرسلها وافحص جدول توجيهه.</details>
3. سجل الـ Switch مضبوط بـ `logging buffered 4096 warnings`. هل تُحفظ رسالة `%LINEPROTO-5-UPDOWN`؟
   <details><summary>الإجابة</summary>لا. المستوى warnings هو 4، فيُحفظ من 0 إلى 4 فقط، والرسالة مستواها 5 (Notifications). يجب رفع المستوى إلى notifications أو informational.</details>
4. traceroute يُظهر الـ Hops الاثنين 1 و2 ثم نجوماً حتى النهاية، وping إلى الوجهة يفشل. أين تبحث؟
   <details><summary>الإجابة</summary>في الجهاز الثاني وما بعده: هل يملك مساراً إلى الوجهة؟ وهل الـ Hop الثالثة تعمل؟ وهل يوجد مسار عودة من الـ Hop الثالثة إلى المصدر؟ وهل توجد ACL أو Firewall يمنع الحركة بعد الـ Hop الثانية؟</details>
5. التقاط على Port الـ Server يظهر SYN من الـ Client يليه RST من الـ Server. ما المعنى؟
   <details><summary>الإجابة</summary>الاتصال في الطبقتين الثانية والثالثة سليم، فالـ Packet وصلت والـ Server رد، لكن لا خدمة تستمع على الـ Port المطلوب أو أن الـ Server يرفض الاتصال. المشكلة في التطبيق أو الـ Port، لا في الشبكة.</details>
6. Server لا يصل إليه أحد، و`show ip arp` على بوابته يُظهر عنوانه `Incomplete`. ما الخطوة التالية؟
   <details><summary>الإجابة</summary>النزول إلى الطبقة الثانية: `show mac address-table` (هل تعلّم الـ Switch عنوان الـ Server؟)، و`show interfaces status` لمنفذه (`err-disabled`؟ VLAN خاطئة؟)، و`show logging` لمعرفة سبب أي إغلاق، و`show interfaces trunk` إن كان الـ Server على Switch آخر.</details>

#### اللابات وبنك الأسئلة

- [Lab 02-01: Encapsulation and Packet Walk Analysis across a Routed Path](../../../ccna/02-osi-and-tcpip-models/labs/ccna-lab-02-01-encapsulation-analysis/README.md) — المستوى الأساسي.
- [Lab 16-02: Structured troubleshooting basics: one fault per layer on a small routed network](../../../ccna/16-network-troubleshooting/labs/ccna-lab-16-02-layered-fault-isolation/README.md) — المستوى الأساسي.
- [Lab 02-02: TCP and UDP Behaviour, Ports, ARP and ICMP with Packet Captures](../../../ccna/02-osi-and-tcpip-models/labs/ccna-lab-02-02-transport-ports-mtu/README.md) — المستوى المتوسط.
- [Lab 16-03: Troubleshooting toolkit: extended ping, traceroute, conditional debug, IP SLA and ticket documentation](../../../ccna/16-network-troubleshooting/labs/ccna-lab-16-03-tools-sla-ticketing/README.md) — المستوى المتوسط.
- [Lab 01-03: Diagnosing a Mis-Cabled and Mis-Addressed Office Network](../../../ccna/01-network-fundamentals/labs/ccna-lab-01-03-office-fault-diagnosis/README.md) — المستوى المتقدم.
- [Lab 02-03: End-to-End Path Failure Isolation, Layer by Layer](../../../ccna/02-osi-and-tcpip-models/labs/ccna-lab-02-03-layered-path-isolation/README.md) — المستوى المتقدم.
- [Lab 02-04: TCP versus UDP under Loss, Delay and Reordering, with a Stateful-Filter Fault](../../../ccna/02-osi-and-tcpip-models/labs/ccna-lab-02-04-tcp-udp-impairment-analysis/README.md) — المستوى المتقدم.
- [Lab 03-03: Err-Disabled Ports, Violation Handling and MAC Flapping Investigation](../../../ccna/03-ethernet-and-switching/labs/ccna-lab-03-03-errdisable-mac-flapping/README.md) — المستوى المتقدم.
- [Lab 03-04: Frame Forwarding Prediction and Unknown-Unicast Flooding Investigation](../../../ccna/03-ethernet-and-switching/labs/ccna-lab-03-04-unknown-unicast-flooding-analysis/README.md) — المستوى المتقدم.
- [Lab 04-03: Dual-Stack Troubleshooting — Prefix, Gateway and Router Advertisement Faults](../../../ccna/04-ipv4-and-ipv6-addressing/labs/ccna-lab-04-03-dual-stack-troubleshooting/README.md) — المستوى المتقدم.
- [Lab 06-03: Multi-Switch VLAN and Trunk Fault Hunt](../../../ccna/06-vlans-and-trunking/labs/ccna-lab-06-03-multi-switch-vlan-fault-hunt/README.md) — المستوى المتقدم.
- [Lab 06-05: Finishing a Half-Done VLAN 1 Cutover - Audit, Fault Hunt and Runbook](../../../ccna/06-vlans-and-trunking/labs/ccna-lab-06-05-vlan1-cutover-fault-hunt/README.md) — المستوى المتقدم.
- [Lab 07-03: Inter-VLAN Routing Fault Hunt - ROAS, SVIs and DHCP Relay](../../../ccna/07-inter-vlan-routing/labs/ccna-lab-07-03-inter-vlan-fault-hunt/README.md) — المستوى المتقدم.
- [Lab 09-03: Static Routing Troubleshooting - Next-Hop Faults and Floating-Static Failover Failure](../../../ccna/09-static-routing/labs/ccna-lab-09-03-static-failover-troubleshooting/README.md) — المستوى المتقدم.
- [Lab 10-03: OSPFv2 Area 0 Troubleshooting - Neighbours, DR/BDR, Cost and Default Route](../../../ccna/10-ospf/labs/ccna-lab-10-03-ospf-troubleshooting/README.md) — المستوى المتقدم.
- [Lab 10-04: OSPF Router ID - Selection Rules, Duplicate IDs and an IPv6-Only Router](../../../ccna/10-ospf/labs/ccna-lab-10-04-ospf-router-id-conflicts/README.md) — المستوى المتقدم.
- [Lab 14-03: Layer 2 security incident: detect, collect evidence and contain a rogue DHCP server and ARP spoofing](../../../ccna/14-network-security-fundamentals/labs/ccna-lab-14-03-l2-attack-incident-response/README.md) — المستوى المتقدم.
- [Lab 15-03: Management-plane outage recovery: lost SSH, broken NTP, syslog and SNMP, config-register and password recovery](../../../ccna/15-device-management/labs/ccna-lab-15-03-mgmt-plane-outage-recovery/README.md) — المستوى المتقدم.
- [Lab 16-01: Structured multi-fault troubleshooting across Layers 1 to 4](../../../ccna/16-network-troubleshooting/labs/ccna-lab-16-01-multi-fault-troubleshooting/README.md) — المستوى المتقدم.
- [Lab 18-03: VRRPv3 gateways and FHRP troubleshooting - group, VIP, version, tracking and preemption faults](../../../ccna/18-first-hop-redundancy/labs/ccna-lab-18-03-vrrpv3-fhrp-troubleshooting/README.md) — المستوى المتقدم.
- [بنك أسئلة الموضوع 2.4 في الإصدار 2.0](../../../questions/ccna-200-301-v2.0/2.4.yaml) (21 سؤالاً أصلياً، وتجده أيضاً في [محاكي الامتحان](../../../exam/index.html)). وللتدريب الإضافي من الإصدار 1.1: الأقرب من الإصدار 1.1: [1.4 مشكلات الـ Interfaces](../../../questions/ccna-200-301-v1.1/1.4.yaml) و[4.5 Syslog](../../../questions/ccna-200-301-v1.1/4.5.yaml).
- [وحدة CCNA 16: Network Troubleshooting](../../../ccna/16-network-troubleshooting/README.md) و[وحدة CCNA 15: Device Management](../../../ccna/15-device-management/README.md).
- أقسام مرتبطة في كتاب الإصدار 1.1: [1.4 مشكلات الـ Interfaces والـ Cables](../ccna-200-301-v1.1/01-network-fundamentals.md#topic-1.4)، و[4.5 Syslog](../ccna-200-301-v1.1/04-ip-services.md#topic-4.5)، و[3.1.a مكونات الـ Routing Table](../ccna-200-301-v1.1/03-ip-connectivity.md#topic-3.1.a).

<a id="topic-2.5.a"></a>
### 2.5.a — المنفذ الجذري وجسر الجذر الأساسي والثانوي وأسماء المنافذ الأخرى (Root port, root bridge (primary/secondary), and other port names)

#### الشرح

الهدف 2.5 تغير فعله من «فسّر» (Interpret) في الإصدار 1.1 إلى **«اضبط» (Configure) عمليات Rapid PVST+**. أي أن المطلوب الآن أن تختار أنت أين يكون الـ Root، وأن تكتب الأوامر، ثم تتنبأ بأدوار الـ Ports وتتحقق منها.

**لماذا الـ Spanning Tree؟** الـ Links المتكررة بين الـ Switches ضرورية للتوافر، لكنها تصنع Loops في الطبقة الثانية. وEthernet Frame ليس فيه عمر (TTL)، فـ Frame الـ Broadcast يدور في الـ Loop إلى ما لا نهاية (عاصفة Broadcast Broadcast storm)، وتتذبذب جداول MAC. بروتوكول الـ STP يبني من الشبكة شجرة بلا Loops بحجب بعض الـ Ports، ويعيد فتحها إذا تعطل المسار الأساسي. و**Rapid PVST+** هو تطبيق Cisco الذي يشغّل نسخة مستقلة من **RSTP (IEEE 802.1w)** لكل VLAN، فيمكن أن يكون لكل VLAN Root مختلف ومسار مختلف. يُفعَّل بالأمر `spanning-tree mode rapid-pvst`، وهو الوضع الافتراضي في كثير من Switches Catalyst الحديثة، بينما كان PVST+ الكلاسيكي هو الافتراضي في المنصات الأقدم؛ تحقق بـ `show spanning-tree summary`.

**معرف الـ Bridge (Bridge ID — BID)** ثمانية بايتات: **أولوية** (Priority) طولها 16 بتاً ثم **عنوان MAC** للـ Switch. ومع **معرف النظام الممتد (Extended System ID)** المفعل افتراضياً، تنقسم الأولوية إلى 4 بتات للأولوية الفعلية و12 بتاً لرقم الـ VLAN. لذلك:

- الأولوية التي تضبطها يجب أن تكون **مضاعفاً لـ 4096** بين 0 و61440، والافتراضية **32768**.
- الأولوية المعروضة = الأولوية المضبوطة + رقم الـ VLAN. Switch بالافتراضي في VLAN 10 يعرض **32778**.

**الخطوة 1 — انتخاب الـ Root bridge.** الـ Switch ذو **أقل BID** يصبح الـ Root: أقل أولوية أولاً، وعند التساوي أقل عنوان MAC. وترك الانتخاب للصدفة يعني أن أقدم Switch (أقل MAC غالباً) قد يصبح Root، وهو غالباً أبطأها وفي مكان سيئ. لذلك تختار أنت الـ Root في الـ Distribution Layer أو النواة:

- `spanning-tree vlan 10 priority 24576` قيمة صريحة.
- `spanning-tree vlan 10 root primary`: **أمر ماكرو** يحسب القيمة مرة واحدة ويكتبها في الإعداد: 24576، أو إذا كان الـ Root الحالي أولويته أقل من ذلك، قيمة أقل منه بـ 4096. وليس «ضماناً دائماً»: لو أُضيف لاحقاً Switch بأولوية أقل لأصبح هو الـ Root.
- `spanning-tree vlan 10 root secondary`: يكتب **28672**، فيصبح هذا الـ Switch **الـ Root الثانوي** الذي يتولى إذا تعطل الأساسي، لأن قيمته أقل من 32768 الافتراضية في بقية الـ Switches.

**الخطوة 2 — الـ Root port.** كل Switch غير جذري يختار Port **واحداً** هو أقرب منافذه إلى الـ Root بمعيار **Cost المسار إلى الـ Root (Root path cost)**، وهي مجموع تكاليف الـ Ports **الداخلة** على الطريق. وعند التساوي: أقل BID للـ Neighbor المرسِل، ثم أقل **معرف Port** (Port ID) للمرسِل، وهو أولوية الـ Port (افتراضيها 128، وتُضبط بمضاعفات 16 بالأمر `spanning-tree vlan <id> port-priority`) مع رقم الـ Port.

| السرعة | الـ Cost بالطريقة القصيرة (short) | الـ Cost بالطريقة الطويلة (long) |
|---|---|---|
| 10 Mbps | 100 | 2,000,000 |
| 100 Mbps | 19 | 200,000 |
| 1 Gbps | 4 | 20,000 |
| 10 Gbps | 2 | 2,000 |

الطريقة الافتراضية تختلف حسب المنصة والإصدار، وتُغيَّر بـ `spanning-tree pathcost method long`، ويجب توحيدها في كل الـ Switches. ويمكن تعديل Cost Port يدوياً بـ `spanning-tree vlan <id> cost <value>`.

**الخطوة 3 — الـ Designated port.** لكل **مقطع** (Segment، أي Link) Designated Port واحد يرسل نحو ذلك المقطع: الـ Port الذي يعلن أقل Cost إلى الـ Root، ثم أقل BID. **كل الـ Root Ports معيّنة** دائماً.

**الخطوة 4 — بقية الـ Ports.** الـ Port الذي ليس جذرياً ولا معيّناً يصبح في RSTP **بديلاً (Alternate)** إذا كان يتلقى BPDU أفضل من Switch آخر (مسار احتياطي إلى الـ Root جاهز للتحول فوراً)، أو **احتياطياً (Backup)** إذا كان يتلقى BPDU من Port آخر على الـ Switch نفسه (وسط مشترك، نادر اليوم). وPort **الحافة (Edge)** هو الـ Port نحو جهاز طرفي (PortFast). و**Disabled** Port مغلق. هذه هي «أسماء الـ Ports الأخرى» في نص الموضوع، وتفاصيل الأدوار والحالات في 2.5.b.

**تصميم مهم:** ضع الـ Root الأساسي لكل VLAN على Switch التوزيع الذي يحمل **الـ Gateway النشطة** في HSRP/VRRP لتلك الـ VLAN (الهدف 3.4)، والـ Root الثانوي على الآخر، فيسلك المسار في الطبقتين الطريق نفسه. ومع Rapid PVST+ يمكنك **الـ Load Balancing**: DSW1 Root لـ VLAN 10 وثانوي لـ 20، وDSW2 العكس.

#### مثال عملي

ثلاثة Switches: DSW1 وDSW2 للتوزيع، وASW1 للوصول. الـ Links: ASW1–DSW1 بسرعة 1 جيجابت (الـ Cost 4)، وASW1–DSW2 بسرعة 1 جيجابت (4)، وDSW1–DSW2 بسرعة 10 جيجابت (2). نريد DSW1 Root أساسياً لـ VLAN 10 وDSW2 ثانوياً، والعكس لـ VLAN 20.

```text
DSW1(config)# spanning-tree mode rapid-pvst
DSW1(config)# spanning-tree vlan 10 root primary
DSW1(config)# spanning-tree vlan 20 root secondary
DSW2(config)# spanning-tree mode rapid-pvst
DSW2(config)# spanning-tree vlan 10 root secondary
DSW2(config)# spanning-tree vlan 20 root primary
ASW1(config)# spanning-tree mode rapid-pvst
```

**الحساب لـ VLAN 10:** الأولويات المعروضة: DSW1 = 24576 + 10 = **24586**، وDSW2 = 28672 + 10 = **28682**، وASW1 = 32768 + 10 = **32778**. أقلها DSW1 فهو الـ Root.

| الـ Switch | المسارات إلى الـ Root | الـ Cost | الـ Root Port |
|---|---|---|---|
| ASW1 | مباشرة إلى DSW1 | 4 | Gi1/0/49 نحو DSW1 |
| ASW1 | عبر DSW2 | 4 + 2 = 6 | — |
| DSW2 | مباشرة إلى DSW1 | 2 | الـ Port نحو DSW1 |
| DSW2 | عبر ASW1 | 4 + 4 = 8 | — |

على المقطع ASW1–DSW2: DSW2 يعلن Cost 2 وASW1 يعلن 4، فـ DSW2 Port **معيّن**، وASW1 Port `Gi1/0/50` **بديل** (محجوب). وبالطريقة الطويلة تبقى النتيجة نفسها: ASW1 Cost إلى الـ Root 20,000 مباشرة مقابل 22,000 عبر DSW2، وعلى المقطع ASW1–DSW2 يعلن DSW2 Cost 2,000 مقابل 20,000 من ASW1.

```text
ASW1# show spanning-tree vlan 10

VLAN0010
  Spanning tree enabled protocol rstp
  Root ID    Priority    24586
             Address     0011.2233.4401
             Cost        4
             Port        49 (GigabitEthernet1/0/49)
             Hello Time   2 sec  Max Age 20 sec  Forward Delay 15 sec

  Bridge ID  Priority    32778  (priority 32768 sys-id-ext 10)
             Address     0011.2233.4403
             Hello Time   2 sec  Max Age 20 sec  Forward Delay 15 sec

Interface           Role Sts Cost      Prio.Nbr Type
------------------- ---- --- --------- -------- --------------------------------
Gi1/0/5             Desg FWD 4         128.5    P2p Edge
Gi1/0/49            Root FWD 4         128.49   P2p
Gi1/0/50            Altn BLK 4         128.50   P2p
```

المخرجات تمثيلية. `protocol rstp` يؤكد Rapid PVST+، و`sys-id-ext 10` هو رقم الـ VLAN المضاف إلى الأولوية. في VLAN 20 تنقلب الأدوار فيصبح `Gi1/0/50` جذرياً و`Gi1/0/49` بديلاً، فتعمل الـ Links الاثنان معاً كل في VLAN.

```mermaid
flowchart TB
    DSW1["DSW1 - ROOT VLAN 10<br/>24586"] -- "10G cost 2<br/>Desg - Root" --- DSW2["DSW2 - secondary VLAN 10<br/>28682"]
    DSW1 -- "1G cost 4<br/>Desg - Root (Gi1/0/49)" --- ASW1["ASW1<br/>32778"]
    DSW2 -- "1G cost 4<br/>Desg - Altn BLK (Gi1/0/50)" --- ASW1
```

#### الأخطاء الشائعة

- **كتابة أولوية ليست مضاعفاً لـ 4096** (مثل 10000)؛ يرفضها IOS ويعرض القيم المسموح بها.
- **الظن أن `root primary` يضمن الـ Root دائماً**؛ هو يكتب رقماً مرة واحدة.
- **حساب الـ Cost على الـ Ports الخارجة** بدلاً من الداخلة باتجاه الـ Root.
- **نسيان أن الـ Root لا يملك Port جذرياً**، وكل منافذه معيّنة.
- **خلط طريقتي الـ Cost** بين الـ Switches، فتنتج مسارات غير متوقعة.
- **ترك الـ Root على Switch وصول** لأنه أقدم جهاز بأقل MAC.

#### استكشاف الأعطال

1. `show spanning-tree root`: الـ Root لكل VLAN وتكلفته والـ Root Port، بنظرة واحدة.
2. `show spanning-tree vlan <id>`: هل `This bridge is the root` على الـ Switch المقصود؟ وما أدوار الـ Ports؟
3. `show spanning-tree bridge`: أولوية هذا الـ Switch لكل VLAN.
4. `show running-config | include spanning-tree`: هل الأوامر موجودة؟ وهل `root primary` كتب الرقم المتوقع؟
5. `show spanning-tree summary`: الوضع (`rapid-pvst`) وطريقة الـ Cost.
6. إذا تغير الـ Root فجأة: `show spanning-tree detail | include rstp|ieee|occurr|from` لمعرفة عدد تغييرات الـ Topology ومصدرها، وابحث عن Switch جديد بأولوية منخفضة (وفكر في Root guard، الموضوع 2.5.d).

#### نقاط مهمة للامتحان

- الـ Root = **أقل BID** (أولوية ثم MAC). الأولوية الافتراضية 32768، ومضاعفات 4096 فقط.
- الأولوية المعروضة = المضبوطة + رقم VLAN (مثل 32778 لـ VLAN 10).
- `root primary` يكتب 24576 (أو أقل من الـ Root الحالي بـ 4096)، و`root secondary` يكتب 28672.
- الـ Root Port: أقل Cost إلى الـ Root، ثم أقل BID للـ Neighbor، ثم أقل Port ID للـ Neighbor.
- الـ Cost القصيرة: 10M = 100، و100M = 19، و1G = 4، و10G = 2.
- كل الـ Root Ports معيّنة، ولكل مقطع Designated Port واحد، والباقي Alternate أو Backup.

#### أسئلة مراجعة

1. ثلاثة Switches بالأولوية الافتراضية في VLAN 30، وعناوينها: `0011.1111.0003` و`0011.1111.0001` و`0011.1111.0002`. من الـ Root؟ وما أولويته المعروضة؟
   <details><summary>الإجابة</summary>صاحب العنوان `0011.1111.0001` لأن الأولويات متساوية (32768 + 30 = 32798) فيُحسم بأقل MAC. الأولوية المعروضة 32798.</details>
2. ضبطت `spanning-tree vlan 10 root primary` على DSW1 والـ Root الحالي أولويته 32778. ماذا يكتب الأمر؟ وماذا يحدث لو أُضيف لاحقاً Switch بأولوية 4096؟
   <details><summary>الإجابة</summary>يكتب `priority 24576`. والـ Switch الجديد بأولوية 4096 (المعروضة 4106) يصبح الـ Root لأن الماكرو لا يعيد الحساب. الحماية من ذلك بأولوية صريحة منخفضة وبـ Root guard.</details>
3. Switch غير جذري له مساران إلى الـ Root: الأول بـ Link 1 جيجابت مباشرة، والثاني عبر اثنين من الـ Links 10 جيجابت. أيهما يختار بالطريقة القصيرة؟
   <details><summary>الإجابة</summary>بالطريقة القصيرة تتعادل التكلفتان: المسار المباشر 4، والمسار عبر وصلتي 10 جيجابت 2 + 2 = 4. فيُحسم التعادل بأقل BID للـ Neighbor المرسِل، والـ Neighbor في المسار المباشر هو الـ Root نفسه، وهو صاحب أقل BID في الشبكة، فيُختار **المسار المباشر** رغم أنه أبطأ. أما بالطريقة الطويلة فالتكلفتان 20,000 مقابل 2,000 + 2,000 = 4,000، فيُختار المسار عبر 10 جيجابت. وهذا مثال على فائدة الطريقة الطويلة مع السرعات العالية.</details>
4. لماذا يُستحسن أن يكون Root VLAN 10 هو نفسه الـ Switch النشط في HSRP لـ VLAN 10؟
   <details><summary>الإجابة</summary>كي تسلك الحركة من الوصول إلى الـ Gateway النشطة أقصر مسار في الطبقة الثانية مباشرة، بدلاً من أن تذهب إلى الـ Switch الآخر ثم تعبر الـ Link بين سويتشي التوزيع.</details>
5. ما الفرق بين Alternate Port وPort Backup؟
   <details><summary>الإجابة</summary>Alternate يتلقى BPDU أفضل من Switch **آخر**، فهو مسار بديل إلى الـ Root. Backup يتلقى BPDU من Port آخر على **الـ Switch نفسه** عبر وسط مشترك، فهو احتياط لـ Designated Port، ونادر في الشبكات الحديثة.</details>
6. تريد أن يصبح DSW2 Root لـ VLAN 20 وثانوياً لـ VLAN 10. اكتب الأمرين.
   <details><summary>الإجابة</summary>`spanning-tree vlan 20 root primary` و`spanning-tree vlan 10 root secondary` (أو أولويات صريحة: `spanning-tree vlan 20 priority 24576` و`spanning-tree vlan 10 priority 28672`).</details>

#### اللابات وبنك الأسئلة

- [Lab 08-01: Rapid PVST+ Root Tuning, PortFast, BPDU Guard and Root Guard](../../../ccna/08-stp-and-etherchannel/labs/ccna-lab-08-01-rapid-pvst-tuning/README.md) — المستوى الأساسي.
- [Lab 08-02: LACP, PAgP and Static EtherChannel (Layer 2 and Layer 3)](../../../ccna/08-stp-and-etherchannel/labs/ccna-lab-08-02-lacp-etherchannel/README.md) — المستوى المتوسط.
- [Lab 08-03: Redundant Layer 2 Design - Failure Drills and Latent-Fault Analysis](../../../ccna/08-stp-and-etherchannel/labs/ccna-lab-08-03-l2-failure-analysis/README.md) — المستوى المتقدم.
- [بنك أسئلة الموضوع 2.5.a في الإصدار 2.0](../../../questions/ccna-200-301-v2.0/2.5.a.yaml) (21 سؤالاً أصلياً، وتجده أيضاً في [محاكي الامتحان](../../../exam/index.html)). وللتدريب الإضافي من الإصدار 1.1: [بنك أسئلة الموضوع 2.5.a في الإصدار 1.1](../../../questions/ccna-200-301-v1.1/2.5.a.yaml) في [محاكي الامتحانات](../../../exam/index.html).
- [وحدة CCNA 08: STP and EtherChannel](../../../ccna/08-stp-and-etherchannel/README.md).
- أقسام مرتبطة: [2.5.a في كتاب الإصدار 1.1](../ccna-200-301-v1.1/02-network-access.md#topic-2.5.a)، و[3.1.c في كتاب ENCOR (RSTP وMST)](../encor-350-401-v1.2/03-infrastructure.md#topic-3.1.c).

<a id="topic-2.5.b"></a>
### 2.5.b — حالات المنافذ وأدوارها (Port states and roles)

#### الشرح

في Rapid PVST+ يُوصف كل Port في كل VLAN بصفتين منفصلتين: **الدور (Role)**، أي وظيفته في الشجرة، و**الحالة (State)**، أي ما يفعله بالـ Frames الآن. الفصل بينهما هو أحد أهم تحسينات RSTP على STP الكلاسيكي (802.1D).

**الأدوار:**

| الدور | الاختصار في IOS | المعنى | الحالة المعتادة |
|---|---|---|---|
| جذري (Root) | `Root` | أفضل Port نحو الـ Root على Switch غير جذري | Forwarding |
| معيّن (Designated) | `Desg` | الـ Port المرسِل على مقطعه | Forwarding |
| بديل (Alternate) | `Altn` | مسار احتياطي إلى الـ Root عبر Switch آخر | Discarding |
| احتياطي (Backup) | `Back` | احتياط لـ Designated Port على الـ Switch نفسه (وسط مشترك) | Discarding |
| معطّل (Disabled) | — | Port مغلق إدارياً أو غير متصل | لا يشارك |

ويُضاف إلى ذلك مفهوم **Port الحافة (Edge port)**: ليس دوراً مستقلاً بل خاصية، فـ Port الحافة يكون عادةً معيّناً، ويظهر في عمود Type بكلمة `Edge`.

**الحالات:** اختصر RSTP حالات 802.1D الخمس إلى ثلاث:

| حالة 802.1D | حالة RSTP | يمرر بيانات؟ | يتعلم MAC؟ |
|---|---|---|---|
| Disabled | Discarding | لا | لا |
| Blocking | Discarding | لا | لا |
| Listening | Discarding | لا | لا |
| Learning | Learning | لا | نعم |
| Forwarding | Forwarding | نعم | نعم |

في مخرجات IOS يظهر **Discarding** بالاختصار `BLK`، و**Learning** بـ `LRN`، و**Forwarding** بـ `FWD`. ويظهر `BKN` (Broken) مع سبب بين علامتين حين تحجب ميزة حماية الـ Port، مثل `*ROOT_Inc` أو `*LOOP_Inc` (الموضوع 2.5.d).

**لماذا RSTP سريع؟** في 802.1D كان الـ Port ينتظر Max Age (20 ثانية) ثم Listening (15) ثم Learning (15)، أي حتى 50 ثانية. أما RSTP فيتجنب الانتظار بثلاث آليات:

1. **الـ Port البديل جاهز مسبقاً.** إذا تعطل الـ Root Port، يتحول الـ Port البديل إلى جذري وإلى Forwarding فوراً تقريباً، دون Timers.
2. **الـ Handshake (Proposal/Agreement)** على الـ Links **من نقطة إلى نقطة** (Point-to-point): الـ Designated Port الجديد يرسل BPDU فيه علامة «اقتراح»، فيحجب الـ Switch المجاور منافذه غير الحافة مؤقتاً (Sync) ويرد «موافقة»، فينتقل الـ Port إلى Forwarding خلال جزء من الثانية، ثم تنتقل الـ Handshake إلى الأسفل خطوة خطوة.
3. **Ports الحافة** تنتقل إلى Forwarding مباشرة (الموضوع 2.5.c).

**نوع الـ Link (Link type)** يحدد إمكان الـ Handshake: `P2p` تُستنتج تلقائياً من Full duplex، و`Shr` (Shared) من Half duplex، وفي الـ Link المشتركة يرجع الـ Port إلى الـ Timers البطيئة. يمكن فرض النوع بـ `spanning-tree link-type point-to-point`.

**الـ Timers ورسائل BPDU:** في RSTP يرسل **كل Switch** BPDU كل **Hello time (2 ثانية)** على منافذه المعيّنة، وليس الـ Root وحده كما في 802.1D، ويُعتبر الـ Neighbor مفقوداً بعد **ثلاث** رسائل Hello فائتة (نحو 6 ثوانٍ) بدلاً من انتظار Max Age. وتبقى الـ Timers Max Age = 20 وForward Delay = 15 موجودة للتوافق ولحالات الـ Links المشتركة أو الـ Neighbors من 802.1D.

**تغير الـ Topology (Topology change).** في RSTP لا يُعد تغييراً إلا انتقال **Port غير حافة** إلى Forwarding. حينها يرسل الـ Switch BPDU بعلامة TC على منافذه، ويمسح عناوين MAC المتعلمة على الـ Ports الأخرى غير الحافة، كي يُعاد تعلمها على المسار الجديد. أما Ports الحافة التي تتذبذب (حاسوب يُطفأ ويُشغَّل) فلا تُسبب أي تغيير، وهذا سبب إضافي لتفعيل PortFast.

#### مثال عملي

استمراراً لمثال 2.5.a (DSW1 Root VLAN 10). على ASW1: `Gi1/0/49` جذري نحو DSW1، و`Gi1/0/50` بديل نحو DSW2. نقطع `Gi1/0/49`:

```text
ASW1# show spanning-tree vlan 10 | begin Interface
Interface           Role Sts Cost      Prio.Nbr Type
------------------- ---- --- --------- -------- --------------------------------
Gi1/0/5             Desg FWD 4         128.5    P2p Edge
Gi1/0/49            Root FWD 4         128.49   P2p
Gi1/0/50            Altn BLK 4         128.50   P2p

! انقطاع الكابل على Gi1/0/49
*Mar  3 10:02:11.104: %LINK-3-UPDOWN: Interface GigabitEthernet1/0/49, changed state to down

ASW1# show spanning-tree vlan 10 | begin Interface
Interface           Role Sts Cost      Prio.Nbr Type
------------------- ---- --- --------- -------- --------------------------------
Gi1/0/5             Desg FWD 4         128.5    P2p Edge
Gi1/0/50            Root FWD 4         128.50   P2p

ASW1# show spanning-tree vlan 10 | include Cost
             Cost        6
```

المخرجات تمثيلية. تحوّل `Gi1/0/50` من `Altn BLK` إلى `Root FWD` مباشرة، وارتفعت Cost المسار إلى الـ Root من 4 إلى 6 (4 للـ Link إلى DSW2 + 2 للـ Link DSW2–DSW1). الـ Port `Gi1/0/5` نحو الحاسوب بقي `Desg FWD` لأنه حافة لا يتأثر بالمزامنة.

وعند تشغيل Link جديدة بين اثنين من الـ Switches تجري الـ Handshake:

```mermaid
sequenceDiagram
    participant U as DSW1 (designated, upstream)
    participant D as ASW1 (downstream)
    U->>D: BPDU Proposal (port designated, Discarding)
    Note over D: Sync - block non-edge designated ports
    D->>U: BPDU Agreement (on new root port)
    Note over U: Port goes straight to Forwarding
    Note over D: Root port Forwarding, proposal continues downstream
```

#### الأخطاء الشائعة

- **خلط الدور بالحالة**: «الـ Port Alternate» دور، و«Discarding» حالة؛ والـ Designated Port قد يكون مؤقتاً في Discarding أثناء الـ Handshake.
- **الظن أن Discarding يتعلم عناوين MAC**؛ التعلم يبدأ في Learning.
- **توقع تقارب سريع على Link Half duplex**؛ نوعها `Shr` فتعود الـ Timers البطيئة.
- **قراءة `BLK` في RSTP على أنها Blocking الكلاسيكية**؛ هي Discarding.
- **نسيان أن Ports الحافة لا تولد تغيير Topology**، فيُبحث عن سبب TC في Ports الحواسيب بدلاً من الـ Links بين الـ Switches.

#### استكشاف الأعطال

1. `show spanning-tree vlan <id>`: عمودا Role وSts لكل Port، وعمود Type (`P2p`/`Shr`/`Edge`).
2. `show spanning-tree interface <if> detail`: عدد BPDU المرسلة والمستقبلة؛ Port لا يستقبل BPDU وهو ليس حافة قد يكون مشكلة Link أحادية الاتجاه.
3. `show spanning-tree detail | include occurr|from`: عدد تغييرات الـ Topology وآخر Port تسبب بها؛ التغييرات المتكررة تعني Link تتذبذب.
4. `show interfaces <if>`: Duplex؛ إن كان Half فنوع الـ Link مشترك.
5. `show spanning-tree summary`: الوضع `rapid-pvst` وعدد الـ Ports في كل حالة لكل VLAN.
6. `show spanning-tree inconsistentports`: الـ Ports المحجوبة بحماية مثل Root guard أو Loop guard.

#### نقاط مهمة للامتحان

- أدوار RSTP: **Root** و**Designated** و**Alternate** و**Backup** و**Disabled**؛ والحافة خاصية.
- حالات RSTP ثلاث: **Discarding** و**Learning** و**Forwarding**؛ والتعلم يبدأ من Learning.
- Alternate مسار بديل عبر Switch آخر، وBackup احتياط على الـ Switch نفسه في وسط مشترك.
- Hello = 2 ثانية، والـ Neighbor مفقود بعد 3 Hellos، وكل Switch يرسل BPDU في RSTP.
- الـ Handshake Proposal/Agreement تعمل على Links `P2p` (Full duplex) فقط.
- تغيير الـ Topology في RSTP = انتقال Port غير حافة إلى Forwarding.

#### أسئلة مراجعة

1. ما الفرق بين حالتي Discarding وLearning في RSTP؟
   <details><summary>الإجابة</summary>كلتاهما لا تمرر Frames البيانات، لكن Learning يتعلم عناوين MAC من الـ Frames الواردة تمهيداً للإرسال، بينما Discarding لا يتعلم ولا يمرر.</details>
2. Port يظهر `Altn BLK`. ماذا يحدث له إذا تعطل الـ Root Port على الـ Switch نفسه؟
   <details><summary>الإجابة</summary>يتحول فوراً تقريباً إلى Root Port في حالة Forwarding، لأن RSTP أعده مسبقاً بديلاً، دون انتظار Timers Max Age أو Forward Delay.</details>
3. Link بين اثنين من الـ Switches تعمل Half duplex بسبب خطأ في التفاوض. كيف يؤثر ذلك على تقارب RSTP؟
   <details><summary>الإجابة</summary>يصبح نوع الـ Link `Shr` (مشتركة)، فلا تجري الـ Handshake السريعة Proposal/Agreement، ويعود الـ Port إلى الانتقال بالـ Timers (Forward Delay)، فيبطؤ التقارب. والحل إصلاح Duplex أو فرض `link-type point-to-point` إن كانت الـ Link فعلاً نقطة إلى نقطة.</details>
4. لماذا لا يسبب إطفاء حاسوب على Port PortFast تغيير Topology في RSTP؟
   <details><summary>الإجابة</summary>لأن RSTP لا يعد تغييراً إلا انتقال Port غير حافة إلى Forwarding؛ Ports الحافة مستثناة، فلا تُرسل علامة TC ولا تُمسح جداول MAC.</details>
5. كل كم ثانية يرسل Switch غير جذري BPDU في Rapid PVST+؟ وبعد كم يُعد الـ Neighbor مفقوداً؟
   <details><summary>الإجابة</summary>كل 2 ثانية (Hello time) على منافذه المعيّنة، ويُعد الـ Neighbor مفقوداً بعد ثلاث رسائل فائتة، أي نحو 6 ثوانٍ.</details>
6. ما الذي يعنيه `BKN*` في عمود الحالة؟
   <details><summary>الإجابة</summary>أن الـ Port محجوب بسبب حالة عدم اتساق (Inconsistent)، ويُذكر السبب في عمود Type، مثل `ROOT_Inc` لـ Root guard أو `LOOP_Inc` لـ Loop guard.</details>

#### اللابات وبنك الأسئلة

- [Lab 08-01: Rapid PVST+ Root Tuning, PortFast, BPDU Guard and Root Guard](../../../ccna/08-stp-and-etherchannel/labs/ccna-lab-08-01-rapid-pvst-tuning/README.md) — المستوى الأساسي.
- [Lab 08-02: LACP, PAgP and Static EtherChannel (Layer 2 and Layer 3)](../../../ccna/08-stp-and-etherchannel/labs/ccna-lab-08-02-lacp-etherchannel/README.md) — المستوى المتوسط.
- [Lab 08-03: Redundant Layer 2 Design - Failure Drills and Latent-Fault Analysis](../../../ccna/08-stp-and-etherchannel/labs/ccna-lab-08-03-l2-failure-analysis/README.md) — المستوى المتقدم.
- [بنك أسئلة الموضوع 2.5.b في الإصدار 2.0](../../../questions/ccna-200-301-v2.0/2.5.b.yaml) (20 سؤالاً أصلياً، وتجده أيضاً في [محاكي الامتحان](../../../exam/index.html)). وللتدريب الإضافي من الإصدار 1.1: [بنك أسئلة الموضوع 2.5.b في الإصدار 1.1](../../../questions/ccna-200-301-v1.1/2.5.b.yaml).
- [وحدة CCNA 08: STP and EtherChannel](../../../ccna/08-stp-and-etherchannel/README.md).
- أقسام مرتبطة: [2.5.b في كتاب الإصدار 1.1](../ccna-200-301-v1.1/02-network-access.md#topic-2.5.b)، و[3.1.c في كتاب ENCOR](../encor-350-401-v1.2/03-infrastructure.md#topic-3.1.c).

<a id="topic-2.5.c"></a>
### 2.5.c — ميزة PortFast (PortFast)

#### الشرح

**PortFast** يجعل الـ Port **Edge port** في Rapid PVST+: ينتقل إلى **Forwarding فوراً** حين يصبح الـ Link up، دون المرور بمراحل Discarding وLearning، ولا يُرسل **تغيير Topology (TC)** حين يتذبذب. وهو مصمم للـ Ports المتصلة **بجهاز طرفي واحد** لا يمكن أن يصنع Loop: حاسوب، أو طابعة، أو هاتف، أو Access Point، أو Server.

**لماذا نحتاجه؟** الـ Port نحو حاسوب لا يتلقى BPDU، فلا تجري معه Handshake Proposal/Agreement. دون PortFast يبقى الـ Port في Discarding ثم Learning بطول Forward Delay لكل منهما (15 + 15 = **30 ثانية**). خلال هذه المدة يرسل الحاسوب طلب DHCP فلا يصل، فيأخذ عنواناً من نطاق `169.254.0.0/16` (APIPA) أو يتأخر دخوله إلى النطاق، وتفشل إقلاعات الشبكة PXE. كما أن كل إطفاء وتشغيل لحاسوب على Port غير حافة يُرسل TC يمسح جداول MAC في الشبكة فيزيد الغمر (Flooding).

**الأوامر** (الصيغ تختلف قليلاً بين إصدارات IOS، فالحديثة تضيف الكلمة `edge`):

| النطاق | الأمر | ينطبق على |
|---|---|---|
| Port واحد | `spanning-tree portfast` (ويظهر في بعض الإصدارات `spanning-tree portfast edge`) | Port في وضع الوصول |
| Trunk Port نحو جهاز طرفي | `spanning-tree portfast trunk` أو `spanning-tree portfast edge trunk` | Trunk نحو Server افتراضي أو Firewall أو AP بوضع Trunk |
| كل الـ Ports | `spanning-tree portfast default` أو `spanning-tree portfast edge default` (أمر عام) | **الـ Access Ports فقط**، لا الـ Trunks |
| استثناء Port | `spanning-tree portfast disable` | Access Port لا تريد أن يكون حافة رغم الأمر العام |

عند كتابة الأمر على Port يعرض IOS تحذيراً بأن PortFast يجب أن يُفعَّل فقط على Ports متصلة بجهاز طرفي واحد، وأن توصيل Switch أو موزع أو Bridge به قد يسبب Loops مؤقتة.

**ماذا لو وصلت BPDU إلى Port PortFast؟** في RSTP يفقد الـ Port صفة الحافة فوراً (يصبح Port عادياً) ويشارك في STP بشكل طبيعي. هذا يحمي من الـ Loop الدائمة، لكن خلال اللحظات الأولى قد تمر Loop قصيرة، ولا يُغلق الـ Port. لذلك يُقرن PortFast دائماً بـ **BPDU guard** (الموضوع 2.5.d) الذي يغلق الـ Port عند أول BPDU. والأمر العام `spanning-tree portfast bpduguard default` (أو `portfast edge bpduguard default`) يفعّل BPDU guard على كل Port يعمل حافة.

**أين لا تستخدمه؟** على الـ Ports بين الـ Switches (وصول–توزيع، توزيع–نواة)، وعلى أي Port قد يتصل بـ Switch صغير أو Bridge. PortFast على Link بين اثنين من الـ Switches قد يجعلها تمرر قبل أن يكتمل حساب الشجرة، فتتكون Loop مؤقتة.

#### مثال عملي

Switch وصول: كل Ports الحواسيب حافة بأمر عام مع BPDU guard، وTrunk Port نحو Server افتراضي حافة صراحة، والـ Links العلوية بلا PortFast.

```text
ASW1(config)# spanning-tree mode rapid-pvst
ASW1(config)# spanning-tree portfast default
%Warning: this command enables portfast by default on all interfaces. You
 should now disable portfast explicitly on switched ports leading to hubs,
 switches and bridges as they may create temporary bridging loops.
ASW1(config)# spanning-tree portfast bpduguard default
ASW1(config)# interface GigabitEthernet1/0/40
ASW1(config-if)# description ESX-LAB trunk
ASW1(config-if)# switchport mode trunk
ASW1(config-if)# spanning-tree portfast trunk
ASW1(config-if)# end

ASW1# show spanning-tree interface GigabitEthernet1/0/5 portfast
VLAN0010            enabled

ASW1# show spanning-tree vlan 10 | begin Interface
Interface           Role Sts Cost      Prio.Nbr Type
------------------- ---- --- --------- -------- --------------------------------
Gi1/0/5             Desg FWD 4         128.5    P2p Edge
Gi1/0/40            Desg FWD 4         128.40   P2p Edge
Gi1/0/49            Root FWD 4         128.49   P2p
Gi1/0/50            Altn BLK 4         128.50   P2p
```

المخرجات تمثيلية، ونص التحذير يختلف حسب الإصدار. لاحظ `Edge` في عمود Type للـ Port `Gi1/0/5` (حاسوب) و`Gi1/0/40` (Trunk نحو Server)، وغيابها عن الـ Links الاثنين العلويتين لأنهما Trunks لم نطبق عليهما `portfast trunk`، والأمر العام لا يشمل الـ Trunks.

**مقارنة زمنية** لحاسوب يُشغَّل على Access Port:

| الحالة | الوقت حتى إرسال البيانات تقريباً |
|---|---|
| Port بلا PortFast (لا Handshake مع حاسوب) | Discarding ثم Learning = 15 + 15 = 30 ثانية بعد الـ Link |
| Port PortFast | فور أن يصبح الـ Link up |

```mermaid
flowchart LR
    U["Link up on access port"] --> Q{"PortFast (edge)?"}
    Q -- "yes" --> F["Forwarding immediately<br/>no TC on flap"]
    Q -- "no" --> D["Discarding 15 s"] --> L["Learning 15 s"] --> F2["Forwarding (about 30 s)"]
    F --> B{"BPDU received?"}
    B -- "BPDU guard on" --> E["err-disabled"]
    B -- "no guard" --> N["Loses edge status, normal STP port"]
```

#### الأخطاء الشائعة

- **PortFast على Link بين اثنين من الـ Switches** لتسريع الإقلاع، فتتكون Loop مؤقتة أو دائمة إذا اقترن بإعدادات أخرى خاطئة.
- **توقع أن `spanning-tree portfast default` يشمل Ports الـ Trunk** نحو الـ Servers؛ يجب `portfast trunk` صراحة.
- **PortFast دون BPDU guard** على Ports المستخدمين، فيمكن لـ Switch صغير أن يدخل في الشجرة ويغير الـ Root أو المسارات.
- **الظن أن PortFast يتجاوز الأمن أو يغير الـ VLAN**؛ هو يغير توقيت STP فقط.
- **البحث عن مشكلة DHCP في الـ Server** بينما السبب Port بلا PortFast يتأخر 30 ثانية.

#### استكشاف الأعطال

1. `show spanning-tree interface <if> portfast`: هل PortFast مفعل لكل VLAN على الـ Port؟
2. `show spanning-tree interface <if> detail`: سطر يذكر أن الـ Port في وضع portfast edge، وعدد BPDU المستقبلة (يجب أن يكون صفراً على Port حافة سليم).
3. `show spanning-tree vlan <id>`: كلمة `Edge` في عمود Type.
4. `show running-config | include portfast`: الأوامر العامة الموجودة.
5. جهاز يأخذ عنوان APIPA بعد الإقلاع ثم يحصل على عنوان صحيح لاحقاً: علامة كلاسيكية على غياب PortFast.
6. Port PortFast يفقد صفة Edge: يستقبل BPDU، فابحث عن جهاز يعمل Bridge خلفه.

#### نقاط مهمة للامتحان

- PortFast = Port **Edge**: Forwarding فوراً، ولا يولد TC عند التذبذب.
- مخصص لـ Ports الأجهزة الطرفية فقط، وليس للـ Links بين الـ Switches.
- `spanning-tree portfast default` يشمل **الـ Access Ports فقط**؛ للـ Trunk نحو Server: `spanning-tree portfast trunk` (أو `edge trunk`).
- Port PortFast يستقبل BPDU يفقد صفة الحافة؛ ومع BPDU guard يُغلق `err-disabled`.
- دون PortFast ينتظر Port الحاسوب نحو 30 ثانية (Forward Delay مرتين).

#### أسئلة مراجعة

1. مستخدمون يشكون من أن حواسيبهم تحصل على عنوان `169.254.x.x` عند الإقلاع ثم تعمل بعد دقيقة. ما أول ما تفحصه في الـ Switch؟
   <details><summary>الإجابة</summary>هل PortFast مفعل على منافذهم (`show spanning-tree interface <if> portfast`). دونه يبقى الـ Port نحو 30 ثانية لا يمرر، فتنتهي Timeout طلب DHCP ويلجأ النظام إلى APIPA.</details>
2. ضبطت `spanning-tree portfast default`، لكن Port الـ Trunk نحو Host ESXi لا يظهر Edge. لماذا؟ وما الحل؟
   <details><summary>الإجابة</summary>لأن الأمر العام يطبَّق على الـ Access Ports فقط. الحل على الـ Port نفسه: `spanning-tree portfast trunk` (أو `spanning-tree portfast edge trunk` حسب الإصدار).</details>
3. ماذا يحدث في RSTP إذا وصلت BPDU إلى Port PortFast لا يعمل عليه BPDU guard؟
   <details><summary>الإجابة</summary>يفقد الـ Port صفة الحافة ويصبح Port عادياً يشارك في حساب الشجرة، فقد يُحجب أو يبقى مرسِلاً حسب دوره. لا يُغلق الـ Port.</details>
4. لماذا لا تضع PortFast على الـ Link بين Switch الوصول وSwitch التوزيع لتسريع التقارب؟
   <details><summary>الإجابة</summary>لأن الـ Port سيرسل فوراً قبل أن تتحقق الشجرة من عدم وجود Loop، فقد تتكون Loop مؤقتة. والـ Links بين الـ Switches تتقارب أصلاً بسرعة بـ Handshake Proposal/Agreement دون حاجة إلى PortFast.</details>
5. لماذا يقلل PortFast الغمر (Flooding) في الشبكة؟
   <details><summary>الإجابة</summary>لأن تذبذب Ports الحافة لا يُرسل إشعار تغيير Topology، فلا تُمسح جداول MAC في الـ Switches الأخرى، فلا تضطر إلى غمر الـ Frames حتى تعيد التعلم.</details>

#### اللابات وبنك الأسئلة

- [Lab 08-01: Rapid PVST+ Root Tuning, PortFast, BPDU Guard and Root Guard](../../../ccna/08-stp-and-etherchannel/labs/ccna-lab-08-01-rapid-pvst-tuning/README.md) — المستوى الأساسي.
- [Lab 03-02: Access-Port Standards, Storm Control and MAC Address Table Management](../../../ccna/03-ethernet-and-switching/labs/ccna-lab-03-02-interface-tuning-storm-control/README.md) — المستوى المتوسط.
- [Lab 03-03: Err-Disabled Ports, Violation Handling and MAC Flapping Investigation](../../../ccna/03-ethernet-and-switching/labs/ccna-lab-03-03-errdisable-mac-flapping/README.md) — المستوى المتقدم.
- [Lab 08-03: Redundant Layer 2 Design - Failure Drills and Latent-Fault Analysis](../../../ccna/08-stp-and-etherchannel/labs/ccna-lab-08-03-l2-failure-analysis/README.md) — المستوى المتقدم.
- [بنك أسئلة الموضوع 2.5.c في الإصدار 2.0](../../../questions/ccna-200-301-v2.0/2.5.c.yaml) (20 سؤالاً أصلياً، وتجده أيضاً في [محاكي الامتحان](../../../exam/index.html)). وللتدريب الإضافي من الإصدار 1.1: [بنك أسئلة الموضوع 2.5.c في الإصدار 1.1](../../../questions/ccna-200-301-v1.1/2.5.c.yaml).
- [وحدة CCNA 08: STP and EtherChannel](../../../ccna/08-stp-and-etherchannel/README.md).
- أقسام مرتبطة: [2.5.c في كتاب الإصدار 1.1](../ccna-200-301-v1.1/02-network-access.md#topic-2.5.c).

<a id="topic-2.5.d"></a>
### 2.5.d — حماية الجذر وحماية الحلقة وحماية BPDU (Root guard, loop guard, and BPDU guard)

#### الشرح

الـ Spanning Tree تثق بكل BPDU تصلها. هذه الثقة تصنع ثلاثة أخطار: جهاز جديد بأولوية منخفضة يسرق دور الـ Root، وجهاز غير مُدار يُوصل بـ Port مستخدم فيصنع Loop، وLink تفقد اتجاهاً واحداً فيتوقف وصول BPDU فيظن الـ Switch أن الطريق آمن فيفتح Port محجوباً. لكل خطر ميزة حماية. لاحظ أن الإصدار 2.0 **أسقط BPDU filter** من قائمة هذا الموضوع وأبقى الثلاث التالية.

**1. حماية BPDU (BPDU guard).** تُفعَّل على **Ports الحافة** (Ports الأجهزة الطرفية). إذا استقبل الـ Port **أي** BPDU، يُغلقه الـ Switch فوراً ويضعه في حالة **err-disabled**. الفكرة: Port الحاسوب لا يجب أن يرى BPDU أبداً، فوصولها يعني أن أحدهم وصل Switch أو Bridge.

- على الـ Port: `spanning-tree bpduguard enable` (يعمل حتى دون PortFast).
- عاماً: `spanning-tree portfast bpduguard default` (أو `portfast edge bpduguard default`)، ويطبَّق على الـ Ports التي تعمل حافة فعلياً.
- الاسترجاع: يدوياً بـ `shutdown` ثم `no shutdown` بعد إزالة السبب، أو تلقائياً بـ `errdisable recovery cause bpduguard` مع `errdisable recovery interval <ثوانٍ>` (الافتراضي 300 ثانية). الاسترجاع التلقائي دون إزالة السبب يعني أن الـ Port سيُغلق مجدداً.

**2. حماية الـ Root (Root guard).** تُفعَّل على **الـ Designated Ports** التي يجب ألا يأتي منها الـ Root أبداً، أي Ports Switches التوزيع النازلة نحو Switches الوصول، أو الـ Ports نحو شبكة شريك أو Client. إذا استقبل الـ Port **BPDU أفضل (Superior)**، أي BPDU تعلن Root أفضل من الـ Root الحالي، لا يقبله الـ Switch، بل يضع الـ Port في حالة **root-inconsistent** (محجوب، لا يمرر) لتلك الـ VLAN. وعندما تتوقف الـ BPDU الأفضل يعود الـ Port **تلقائياً** إلى عمله دون تدخل.

- على الـ Port: `spanning-tree guard root`.
- تحمي **مكان الـ Root** الذي صممته في 2.5.a.

**3. حماية الـ Loop (Loop guard).** تُفعَّل على الـ Ports **غير المعيّنة**، أي الـ Ports **الجذرية والبديلة** على الـ Links من نقطة إلى نقطة بين الـ Switches. المشكلة التي تعالجها: Link ألياف تفقد اتجاه الاستقبال (Unidirectional link)، فيتوقف وصول BPDU إلى Port بديل محجوب، فيظن الـ Switch أن الـ Neighbor اختفى ويحوّل الـ Port إلى معيّن مرسِل، فتتكون Loop. مع Loop guard، إذا توقفت BPDU عن Port غير معيّن، يوضع في حالة **loop-inconsistent** (محجوب) بدلاً من أن يرسل. وحين تعود BPDU يعود **تلقائياً**.

- على الـ Port: `spanning-tree guard loop`، أو عاماً: `spanning-tree loopguard default`.
- Root guard وLoop guard **لا يُجمعان على الـ Port نفسه**: الأول لـ Designated Ports والثاني لـ Root Ports وبديلة.
- يكمّلها بروتوكول **UDLD** الذي يكتشف الـ Links أحادية الاتجاه مباشرة، لكنه خارج نص هذا الموضوع.

| الميزة | أين | ما يطلقها | النتيجة | الاسترجاع |
|---|---|---|---|---|
| BPDU guard | Ports الحافة (أجهزة طرفية) | استقبال **أي** BPDU | **err-disabled** (الـ Port مغلق) | يدوي، أو `errdisable recovery` |
| Root guard | الـ Designated Ports نحو الأسفل | BPDU **أفضل** | **root-inconsistent** (محجوب) | تلقائي عند توقف BPDU الأفضل |
| Loop guard | الـ Root Ports والبديلة | **توقف** BPDU | **loop-inconsistent** (محجوب) | تلقائي عند عودة BPDU |

**رسائل السجل** المرتبطة (الصيغة حسب الإصدار): `%SPANTREE-2-BLOCK_BPDUGUARD` ثم `%PM-4-ERR_DISABLE` لحماية BPDU، و`%SPANTREE-2-ROOTGUARD_BLOCK` لحماية الـ Root، و`%SPANTREE-2-LOOPGUARD_BLOCK` لحماية الـ Loop.

#### مثال عملي

التصميم: DSW1 Root، وASW1 تحته. الـ Ports الطرفية على ASW1 محمية بـ BPDU guard، وDSW1 Port النازل نحو ASW1 بـ Root guard، والحماية من الـ Loop عامة على ASW1.

```text
ASW1(config)# spanning-tree portfast default
ASW1(config)# spanning-tree portfast bpduguard default
ASW1(config)# spanning-tree loopguard default
ASW1(config)# errdisable recovery cause bpduguard
ASW1(config)# errdisable recovery interval 600

DSW1(config)# interface GigabitEthernet1/0/1
DSW1(config-if)# description TO-ASW1 (downlink)
DSW1(config-if)# spanning-tree guard root
! والأمر نفسه على منفذ DSW2 النازل نحو ASW1، وعلى كل منفذ نازل في التوزيع
```

**حدث 1 — مستخدم وصل Switch منزلياً في `Gi1/0/7` على ASW1:**

```text
%SPANTREE-2-BLOCK_BPDUGUARD: Received BPDU on port GigabitEthernet1/0/7 with BPDU Guard enabled. Disabling port.
%PM-4-ERR_DISABLE: bpduguard error detected on Gi1/0/7, putting Gi1/0/7 in err-disable state
ASW1# show interfaces status err-disabled
Port      Name           Status       Reason
Gi1/0/7   DESK-2-21      err-disabled bpduguard
```

**حدث 2 — فني ضبط ASW1 بأولوية 0 لـ VLAN 10 بالخطأ:**

```text
DSW1# show spanning-tree inconsistentports
Name                 Interface                Inconsistency
-------------------- ------------------------ ------------------
VLAN0010             GigabitEthernet1/0/1     Root Inconsistent

DSW1# show spanning-tree vlan 10 | include Gi1/0/1
Gi1/0/1             Desg BKN*4         128.1    P2p *ROOT_Inc
```

المخرجات تمثيلية. بقي DSW1 Root، وحُجب الـ Port نحو ASW1 في VLAN 10 وحدها. ولأن Root guard مفعل أيضاً على DSW2 Port النازل، يُحجب ذلك الـ Port كذلك، فتنعزل VLAN 10 على ASW1 عن التوزيع حتى يُصحَّح الخطأ، بينما تبقى بقية الشبكة سليمة. لو كان Root guard على DSW1 وحده لدخلت BPDU الأفضل عبر DSW2 وأصبح ASW1 Root للشبكة كلها، ولهذا يُفعَّل على كل الـ Ports النازلة في التوزيع. عند إرجاع الأولوية الصحيحة تتوقف الـ BPDU الأفضل ويعود الـ Port تلقائياً.

**حدث 3 — Link ألياف ASW1–DSW2 فقدت اتجاه الاستقبال نحو ASW1:** الـ Port البديل `Gi1/0/50` توقف عن تلقي BPDU، فبدلاً من التحول إلى معيّن مرسِل يظهر `BKN*` مع `*LOOP_Inc`، ويمنع Loop guard الـ Loop.

```mermaid
flowchart TB
    DSW1["DSW1 - root<br/>root guard on Gi1/0/1"] -- "Gi1/0/1 (designated)" --- ASW1["ASW1<br/>loopguard default"]
    DSW2["DSW2"] -- "fiber - Gi1/0/50 Altn<br/>loop guard: BPDUs stop = LOOP_Inc" --- ASW1
    DSW1 --- DSW2
    ASW1 -- "Gi1/0/7 edge + BPDU guard" --- RG["Rogue switch<br/>sends BPDU = err-disabled"]
```

#### الأخطاء الشائعة

- **Root guard على الـ Root Port** لـ Switch الوصول (نحو التوزيع): يحجب المسار الشرعي إلى الـ Root نفسه.
- **BPDU guard على Link بين اثنين من الـ Switches**: تُغلق الـ Link فوراً.
- **الخلط بين النتائج**: BPDU guard يُغلق الـ Port (err-disabled، يحتاج استرجاعاً)، بينما Root guard وLoop guard يحجبان الـ Port ويعود وحده.
- **تفعيل الاسترجاع التلقائي ونسيان السبب**: الـ Port يعود كل بضع دقائق ثم يُغلق، مع اضطراب متكرر.
- **Loop guard وRoot guard على الـ Port نفسه**؛ الدوران متعارضان.
- **البحث عن BPDU filter في الإصدار 2.0**؛ لم يعد ضمن قائمة الموضوع (لكنه ما زال ميزة موجودة في IOS).

#### استكشاف الأعطال

1. `show interfaces status err-disabled`: الـ Ports المغلقة وسبب كل منها (`bpduguard`).
2. `show spanning-tree inconsistentports`: الـ Ports المحجوبة بـ Root guard أو Loop guard ولأي VLAN.
3. `show spanning-tree vlan <id>`: `BKN*` مع `*ROOT_Inc` أو `*LOOP_Inc`.
4. `show spanning-tree interface <if> detail`: هل الحماية مفعلة على الـ Port؟ وما عدد BPDU المستقبلة؟
5. `show spanning-tree summary`: هل BPDU guard وLoop guard العامان مفعلان؟
6. `show errdisable recovery`: الأسباب المفعل استرجاعها والمدة المتبقية لكل Port.
7. `show logging | include SPANTREE|ERR_DISABLE`: تسلسل الأحداث ووقتها.

#### نقاط مهمة للامتحان

- **BPDU guard**: Ports الحافة؛ أي BPDU ← **err-disabled**؛ استرجاع يدوي أو `errdisable recovery` (افتراضي 300 ثانية).
- **Root guard**: Designated Ports؛ BPDU **أفضل** ← **root-inconsistent**؛ يعود تلقائياً. الأمر `spanning-tree guard root`.
- **Loop guard**: Root Ports وبديلة؛ **توقف** BPDU ← **loop-inconsistent**؛ يعود تلقائياً. الأمر `spanning-tree guard loop` أو `spanning-tree loopguard default`.
- عاماً: `spanning-tree portfast bpduguard default` يطبق BPDU guard على Ports الحافة.
- `show spanning-tree inconsistentports` و`show interfaces status err-disabled` هما أمرا التحقق الرئيسيان.
- BPDU filter لم يعد ضمن نص الموضوع في الإصدار 2.0.

#### أسئلة مراجعة

1. وصل موظف Switch صغيراً في Port مكتبه فتوقف الـ Port تماماً. ما الميزة التي فعلت ذلك؟ وكيف تعيده؟
   <details><summary>الإجابة</summary>BPDU guard: استقبل الـ Port BPDU فوُضع في `err-disabled`. يُزال الـ Switch ثم `shutdown` و`no shutdown` على الـ Port، أو ينتظر الاسترجاع التلقائي إن كان `errdisable recovery cause bpduguard` مفعلاً.</details>
2. أين تضع Root guard في تصميم من طبقتين: التوزيع (الـ Root) والوصول؟ ولماذا ليس على الـ Access Ports العلوية؟
   <details><summary>الإجابة</summary>على Ports Switches التوزيع النازلة نحو Switches الوصول، لأنها Designated Ports يجب ألا يأتي منها Root. أما الـ Ports العلوية على Switches الوصول فهي جذرية أو بديلة، ومن خلالها تصل BPDU الـ Root الشرعي، فوضع Root guard عليها يحجب المسار الصحيح.</details>
3. Port ظهر `BKN*` مع `*ROOT_Inc`، ثم عاد إلى `FWD` بعد دقيقة دون أن يلمسه أحد. ماذا حدث؟
   <details><summary>الإجابة</summary>وصلت إلى الـ Port BPDU أفضل فحجبه Root guard، ثم توقفت تلك الـ BPDU (صُحح الإعداد أو فُصل الجهاز) فعاد الـ Port تلقائياً؛ Root guard لا يحتاج استرجاعاً يدوياً.</details>
4. ما المشكلة التي يمنعها Loop guard تحديداً؟
   <details><summary>الإجابة</summary>تحول Port بديل أو جذري إلى معيّن مرسِل لأن BPDU توقفت عن الوصول إليه بسبب عطل أحادي الاتجاه أو مشكلة برمجية، مع أن الـ Neighbor ما زال يرسل بيانات، فتتكون Loop. Loop guard يضعه في `loop-inconsistent` بدلاً من ذلك.</details>
5. لماذا لا تجمع Root guard وLoop guard على الـ Port نفسه؟
   <details><summary>الإجابة</summary>لأن Root guard مصمم للـ Designated Ports التي يجب ألا تصبح جذرية، وLoop guard للـ Root Ports والبديلة التي يجب ألا تصبح معيّنة عند انقطاع BPDU؛ الدوران متعاكسان، وIOS لا يسمح بالاثنين معاً على Port.</details>
6. فعّلت `errdisable recovery cause bpduguard` ولاحظت أن Port يعود ثم يُغلق كل 5 دقائق. ماذا يعني ذلك؟
   <details><summary>الإجابة</summary>أن مصدر BPDU ما زال متصلاً بالـ Port؛ الاسترجاع التلقائي يعيد الـ Port بعد الـ Timeout (300 ثانية افتراضياً)، فيستقبل BPDU مجدداً ويُغلق. يجب إزالة الجهاز المسبب.</details>

#### اللابات وبنك الأسئلة

- [Lab 08-01: Rapid PVST+ Root Tuning, PortFast, BPDU Guard and Root Guard](../../../ccna/08-stp-and-etherchannel/labs/ccna-lab-08-01-rapid-pvst-tuning/README.md) — المستوى الأساسي.
- [Lab 03-02: Access-Port Standards, Storm Control and MAC Address Table Management](../../../ccna/03-ethernet-and-switching/labs/ccna-lab-03-02-interface-tuning-storm-control/README.md) — المستوى المتوسط.
- [Lab 03-03: Err-Disabled Ports, Violation Handling and MAC Flapping Investigation](../../../ccna/03-ethernet-and-switching/labs/ccna-lab-03-03-errdisable-mac-flapping/README.md) — المستوى المتقدم.
- [Lab 08-03: Redundant Layer 2 Design - Failure Drills and Latent-Fault Analysis](../../../ccna/08-stp-and-etherchannel/labs/ccna-lab-08-03-l2-failure-analysis/README.md) — المستوى المتقدم.
- [بنك أسئلة الموضوع 2.5.d في الإصدار 2.0](../../../questions/ccna-200-301-v2.0/2.5.d.yaml) (20 سؤالاً أصلياً، وتجده أيضاً في [محاكي الامتحان](../../../exam/index.html)). وللتدريب الإضافي من الإصدار 1.1: [بنك أسئلة الموضوع 2.5.d في الإصدار 1.1](../../../questions/ccna-200-301-v1.1/2.5.d.yaml) (يشمل BPDU filter أيضاً، وهو خارج الإصدار 2.0).
- [وحدة CCNA 08: STP and EtherChannel](../../../ccna/08-stp-and-etherchannel/README.md).
- أقسام مرتبطة: [2.5.d في كتاب الإصدار 1.1](../ccna-200-301-v1.1/02-network-access.md#topic-2.5.d)، و[3.1.c في كتاب ENCOR](../encor-350-401-v1.2/03-infrastructure.md#topic-3.1.c).
