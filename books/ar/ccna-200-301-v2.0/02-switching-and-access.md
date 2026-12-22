## الفصل 2 — التبديل والوصول إلى الشبكة (Switching and Network Access)

يغطي هذا الفصل المجال الرسمي 2.0 في الإصدار 2.0 من امتحان CCNA، ووزنه **25%** من الامتحان، وهو مع المجال الأول أثقل مجالات المخطط. تغيّرت صياغته عن الإصدار 1.1 تغييراً واضحاً: لم يعد السؤال «ما هي الـ VLAN؟» بل «اربط سويتشاً بسويتش وبراوتر» (الهدف 2.1)، و«جهّز منفذ السويتش للجهاز الطرفي المناسب» سواء كان حاسوباً أو طابعة أو جهاز إنترنت الأشياء أو نقطة وصول أو هاتفاً أو خادماً افتراضياً أو جداراً نارياً (الهدف 2.2)، و«تحقق من صحة التوثيق بـ CDP وLLDP» (2.3)، و«استكشف الأعطال بأوامر show والسجلات وping وtraceroute والتقاط الحزم» (2.4)، ثم «اضبط Rapid PVST+» بعد أن كان المطلوب في الإصدار السابق تفسيره فقط (2.5).

لذلك يُكتب كل قسم هنا من زاوية المهندس الذي يقف أمام سويتش حقيقي: ماذا يكتب على المنفذ، ولماذا، وكيف يتحقق، وما الأعطال التي يراها عادةً. ستجد في كل قسم مثالاً عملياً بأوامر IOS/IOS XE ومخرجات تمثيلية، وروابط إلى اللابات المرتبطة في المستودع، وإلى الأقسام المقابلة في [كتاب الإصدار 1.1](../ccna-200-301-v1.1/README.md) لمن يريد التوسع في الأساس النظري. الموضوعان 2.2.d (الخوادم الافتراضية) و2.2.e (أجهزة الشبكة مثل الجدران النارية) جديدان كلياً في هذا الإصدار، فأعطهما عناية خاصة.

<a id="topic-2.1.a"></a>
### 2.1.a — الواجهات الفيزيائية في الطبقتين الثانية والثالثة (Layer 2/Layer 3 physical interfaces)

#### الشرح

يطلب الهدف 2.1 أن **تُعِدّ اتصال البنية التحتية بين سويتش وسويتش، وبين سويتش وراوتر** (switch-to-switch and switch-to-router). وأول قرار في أي وصلة من هذا النوع: هل الواجهة الفيزيائية ستعمل في **الطبقة الثانية** (Layer 2) أم في **الطبقة الثالثة** (Layer 3)؟ هذا القرار يحدد كل ما بعده: هل للواجهة رقم VLAN أم عنوان IP، وهل تشارك في الشجرة الممتدة (STP) أم لا، وهل تنقل الإطارات بالتبديل أم الحزم بالتوجيه.

**الواجهة في الطبقة الثانية (Switchport)** منفذ تبديل عادي. لا يحمل عنوان IP، وينتمي إلى VLAN واحدة إذا كان منفذ وصول (Access) أو إلى عدة VLANs إذا كان Trunk. يتعلم السويتش عناوين MAC من الإطارات الداخلة إليه، ويشارك المنفذ في STP لكل VLAN يحملها. هذا هو الوضع الافتراضي لمنافذ أغلب سويتشات Catalyst الخاصة بطبقة الوصول.

**الواجهة في الطبقة الثالثة (Routed port)** منفذ فيزيائي في سويتش متعدد الطبقات (Multilayer switch) نُزعت عنه خصائص التبديل بالأمر `no switchport`، فصار يتصرف كواجهة راوتر: يحمل عنوان IP مباشرة، ولا ينتمي إلى أي VLAN، ولا يرسل وحدات BPDU ولا يشارك في STP، ولا يتعلم عناوين MAC لأغراض التبديل. يُستخدم غالباً بين طبقة التوزيع (Distribution) وطبقة النواة (Core)، أو بين سويتش طبقة ثالثة وراوتر الحافة، لأن كل وصلة تصبح شبكة نقطة إلى نقطة مستقلة يتعامل معها بروتوكول التوجيه، فلا توجد حلقات في الطبقة الثانية ولا منافذ محجوبة.

**واجهة الراوتر** في الطبقة الثالثة بطبيعتها. وعلى أغلب راوترات Cisco تكون الواجهة مغلقة إدارياً في الإعداد الافتراضي (`administratively down`) حتى تكتب `no shutdown`، بينما منافذ السويتش تكون مفتوحة افتراضياً. وعند ربط سويتش براوتر لدينا خياران:

| تصميم الوصلة | طرف السويتش | طرف الراوتر | متى يُستخدم |
|---|---|---|---|
| شبكة واحدة فقط بين الجهازين | منفذ وصول في VLAN واحدة، أو منفذ موجّه بـ `no switchport` | واجهة فيزيائية بعنوان IP | وصلة إلى راوتر الحافة أو الـ WAN |
| عدة VLANs تُوجَّه على الراوتر | منفذ Trunk بمعيار 802.1Q | واجهات فرعية (Subinterfaces) لكل VLAN، وهو تصميم Router-on-a-stick | فرع صغير دون سويتش طبقة ثالثة |
| وصلة توجيه بين سويتش متعدد الطبقات والراوتر | منفذ موجّه `no switchport` | واجهة فيزيائية بعنوان IP | تصميم حديث يمنع امتداد الطبقة الثانية |

أما بين سويتشين، فالخيار إما **Trunk** في الطبقة الثانية حين يجب أن تمتد VLANs بين الجهازين (الموضوع 2.1.b)، وإما **وصلة موجّهة** في الطبقة الثالثة حين يكون لكل سويتش شبكاته الخاصة ويتبادلان المسارات بـ OSPF أو بمسارات ثابتة. وكل من الخيارين يمكن تجميعه في EtherChannel (الموضوع 2.1.c).

**الخصائص الفيزيائية المشتركة** بين النوعين يجب أن تتطابق على طرفي الوصلة: السرعة (Speed) ونمط الاتجاه (Duplex) أو تركهما على التفاوض التلقائي (auto) في الطرفين معاً، ونوع الوحدة الضوئية (Transceiver/SFP) وطول الموجة في الألياف، و**MTU**. في السويتش يُضبط الحد الأقصى لحجم الإطار غالباً بأمر عام على مستوى النظام (مثل `system mtu` حسب المنصة)، أما في الواجهة الموجّهة فيمكن ضبط `ip mtu` لكل واجهة، وعدم تطابقه يظهر لاحقاً في مشكلات OSPF والتطبيقات وليس في حالة الواجهة. وتتولى ميزة **Auto-MDIX** على أغلب المنافذ النحاسية الحديثة تعديل الأزواج تلقائياً، فلم يعد الكابل المتقاطع (Crossover) شرطاً بين سويتشين، لكن الامتحان قد يسأل عنه في سياق تشخيص الكابلات (الهدف 1.1).

**التوجيه داخل السويتش** يحتاج إلى تفعيل `ip routing`. على بعض منصات Catalyst يكون مفعلاً افتراضياً وعلى بعضها لا، حسب المنصة والإصدار، لذلك تحقق دائماً بـ `show running-config | include ip routing` أو بوجود جدول توجيه فيه مسارات Connected للواجهات الموجّهة. وتذكّر أن الواجهة الموجّهة لا تظهر تحت أي VLAN في `show vlan brief`، وتظهر في `show interfaces status` بكلمة `routed` في عمود Vlan.

**أسماء الواجهات** تتبع صيغة النوع ثم الرقم: `GigabitEthernet1/0/1` تعني العضو 1 في الحزمة (Stack) ثم الوحدة 0 ثم المنفذ 1، و`TenGigabitEthernet1/1/1` منفذ ربط علوي في وحدة توسعة، ويمكن اختصارها عند الكتابة (`gi1/0/1`، `te1/1/1`). ولتهيئة مجموعة منافذ دفعة واحدة استخدم `interface range`.

#### مثال عملي

سويتش توزيع متعدد الطبقات DSW1 يتصل بسويتش وصول ASW1 عبر وصلة في الطبقة الثانية، وبراوتر الحافة R1 عبر وصلة موجّهة `/30`.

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

المخرجات تمثيلية. لاحظ أن `Gi1/0/48` يظهر بكلمة `routed` وله عنوان في `show ip interface brief`، بينما `Gi1/0/1` يظهر بكلمة `trunk` دون عنوان. والبادئة `a-` قبل `full` و`1000` تعني أن القيمتين ناتجتان عن التفاوض التلقائي. تحقق من الحساب: الشبكة `10.0.0.0/30` فيها عنوانان صالحان فقط هما `.1` و`.2`، والبث `.3`.

```mermaid
flowchart LR
    ASW1["ASW1 (L2 access)"] -- "Trunk 802.1Q<br/>Gi1/0/49 - Gi1/0/1" --- DSW1["DSW1 (multilayer)<br/>ip routing"]
    DSW1 -- "Routed port /30<br/>10.0.0.1 - 10.0.0.2" --- R1["R1 (edge router)"]
```

#### الأخطاء الشائعة

- **كتابة `ip address` على منفذ ما زال Switchport.** يرفض السويتش الأمر لأن المنفذ في الطبقة الثانية؛ يجب `no switchport` أولاً.
- **نسيان أن `no switchport` يمسح إعدادات الطبقة الثانية للمنفذ** (VLAN والـ Trunk)، والعكس: الأمر `switchport` يمسح عنوان IP.
- **إغلاق واجهة الراوتر:** الوصلة تبدو سليمة من جهة السويتش (`notconnect` أو `down`) والسبب أن واجهة الراوتر ما زالت `administratively down`.
- **ضبط السرعة أو Duplex يدوياً في طرف وتركه تلقائياً في الطرف الآخر**، فتنتج حالة Duplex mismatch مع أخطاء متأخرة (Late collisions) وبطء.
- **ربط منفذ موجّه بمنفذ Trunk** في الطرف الآخر: الطرف الموجّه يرى إطارات موسومة لا يفهمها، فلا يعمل شيء رغم أن الحالة `up/up`.
- **عدم تفعيل `ip routing`** على السويتش متعدد الطبقات، فيرد على ping لعناوينه لكنه لا يوجّه بين الشبكات.

#### استكشاف الأعطال

1. `show interfaces status`: الحالة (`connected`، `notconnect`، `err-disabled`، `disabled`) وعمود Vlan (`routed` أو `trunk` أو رقم) والسرعة وDuplex.
2. `show ip interface brief`: الحالة في الطبقتين، وهل للواجهة الموجّهة عنوان. الحالة `administratively down` تعني `shutdown`، و`down/down` تعني مشكلة فيزيائية، و`up/down` تعني مشكلة في الطبقة الثانية أو بروتوكول التغليف.
3. `show interfaces <if>`: عدادات الأخطاء `CRC` و`input errors` و`late collision` وسطر `Full-duplex, 1000Mb/s`.
4. `show interfaces <if> switchport`: السطر `Switchport: Disabled` يؤكد أن المنفذ موجّه.
5. `show running-config interface <if>` على الطرفين وقارن: هل أحدهما Trunk والآخر موجّه؟ هل الشبكة الفرعية واحدة؟
6. `show ip route connected`: هل ظهر مسار Connected للوصلة؟ وإذا لم يظهر فالواجهة ليست `up/up`.

#### نقاط مهمة للامتحان

- `no switchport` يحوّل منفذ سويتش متعدد الطبقات إلى **منفذ موجّه** يحمل عنوان IP ولا يشارك في STP ولا ينتمي إلى VLAN.
- منافذ السويتش مفتوحة افتراضياً، وواجهات الراوتر مغلقة افتراضياً وتحتاج `no shutdown`.
- التوجيه بين الواجهات في السويتش يحتاج `ip routing` (افتراضيه يختلف حسب المنصة).
- `show interfaces status` يعرض `routed` للمنفذ الموجّه و`trunk` لمنفذ الـ Trunk.
- السرعة وDuplex يُتركان تلقائيين في الطرفين أو يُثبّتان في الطرفين؛ الخلط يسبب Duplex mismatch.

#### أسئلة مراجعة

1. تريد ربط سويتش طبقة ثالثة بالراوتر بوصلة واحدة تمر عليها شبكة واحدة فقط، ولا تريد أي امتداد للطبقة الثانية. ماذا تكتب على منفذ السويتش؟
   <details><summary>الإجابة</summary>`no switchport` ثم `ip address` بعنوان من شبكة الوصلة (مثل `/30` أو `/31`) ثم `no shutdown`. يصبح المنفذ موجّهاً ولا يشارك في STP، ويرى الراوتر جاراً في الطبقة الثالثة مباشرة.</details>
2. كتبت `ip address 10.0.0.1 255.255.255.252` على `Gi1/0/48` فظهرت رسالة خطأ. ما السبب الأرجح؟
   <details><summary>الإجابة</summary>المنفذ ما زال منفذ تبديل (Switchport). لا تقبل منافذ الطبقة الثانية عنوان IP؛ يجب كتابة `no switchport` أولاً.</details>
3. الوصلة بين السويتش والراوتر حالتها في السويتش `notconnect`، والكابل سليم. ما أول ما تفحصه في الراوتر؟
   <details><summary>الإجابة</summary>هل الواجهة `administratively down`. واجهات الراوتر مغلقة افتراضياً، فتظهر من الطرف الآخر كأنها غير متصلة حتى يُكتب `no shutdown`.</details>
4. ما الفرق في سلوك STP بين وصلة Trunk ووصلة موجّهة بين سويتشين؟
   <details><summary>الإجابة</summary>الـ Trunk يشارك في STP لكل VLAN، وقد يُحجب أحد المسارات المتكررة. الوصلة الموجّهة لا تشارك في STP أصلاً، والتكرار فيها يديره بروتوكول التوجيه بمسارات متساوية التكلفة، فلا يوجد منفذ محجوب.</details>
5. يرد السويتش متعدد الطبقات على ping لعنوان كل واجهة من واجهاته، لكن جهازاً في شبكة الوصلة لا يصل إلى شبكة أخرى خلف السويتش. ما الأمر الناقص على الأرجح؟
   <details><summary>الإجابة</summary>`ip routing`. دون التوجيه يتصرف السويتش كمضيف له عناوين، يرد على ما يخصه فقط ولا يمرر الحزم بين شبكاته.</details>
6. تظهر على منفذ الوصلة أخطاء `late collision` متزايدة وبطء شديد. ما الفرضية الأولى؟
   <details><summary>الإجابة</summary>عدم تطابق نمط الاتجاه (Duplex mismatch)، غالباً لأن أحد الطرفين مضبوط يدوياً على full والآخر تلقائي فاستقر على half. الحل: ضبط الطرفين بالطريقة نفسها.</details>

#### اللابات وبنك الأسئلة

- [لاب 07-02: Inter-VLAN Routing on a Multilayer Switch with SVIs and a Routed Uplink](../../../ccna/07-inter-vlan-routing/labs/ccna-lab-07-02-multilayer-switch-svi/README.md) — المستوى المتوسط، وفيه منفذ موجّه نحو الراوتر.
- لا يوجد في المستودع بعد لاب أساسي ولا متقدم مخصص لهذا الموضوع في الإصدار 2.0؛ يغطي [لاب 08-04: First LACP Bundles - Layer 2 Trunk and Layer 3 Routed EtherChannel from Scratch](../../../ccna/08-stp-and-etherchannel/labs/ccna-lab-08-04-first-lacp-bundles/README.md) (المستوى الأساسي) الفرق بين الوصلة في الطبقة الثانية والوصلة الموجّهة عملياً.
- لا يوجد بنك أسئلة خاص بالإصدار 2.0 لهذا الموضوع بعد. الأقرب [بنك أسئلة الموضوع 1.4 في الإصدار 1.1](../../../questions/ccna-200-301-v1.1/1.4.yaml) عن مشكلات الواجهات والكابلات، و[بنك 2.1.c في الإصدار 1.1](../../../questions/ccna-200-301-v1.1/2.1.c.yaml) عن الاتصال بين الشبكات الافتراضية.
- [وحدة CCNA 07: Inter-VLAN Routing](../../../ccna/07-inter-vlan-routing/README.md) و[وحدة CCNA 03: Ethernet and Switching](../../../ccna/03-ethernet-and-switching/README.md) للشرح الكامل بالإنجليزية.
- أقسام مرتبطة في كتاب الإصدار 1.1: [1.1.b سويتشات الطبقة الثانية والثالثة](../ccna-200-301-v1.1/01-network-fundamentals.md#topic-1.1.b)، و[1.4 مشكلات الواجهات والكابلات](../ccna-200-301-v1.1/01-network-fundamentals.md#topic-1.4)، و[2.1.c الاتصال بين شبكات VLAN](../ccna-200-301-v1.1/02-network-access.md#topic-2.1.c).

<a id="topic-2.1.b"></a>
### 2.1.b — واجهات الـ Trunk بمعيار 802.1Q في الطبقة الثانية (Layer 2 802.1Q trunk interfaces)

#### الشرح

**الـ Trunk** وصلة في الطبقة الثانية تحمل إطارات **عدة VLANs** على كابل واحد (أو على EtherChannel واحد). في سياق الهدف 2.1 هو الوصلة المعتادة بين سويتش وسويتش حين يجب أن تمتد الشبكات الافتراضية بينهما، وبين سويتش وراوتر في تصميم **Router-on-a-stick** حيث يوجّه الراوتر بين VLANs عبر واجهات فرعية، وبين السويتش وأي جهاز يحتاج أكثر من VLAN على منفذ واحد مثل الخادم الافتراضي أو متحكم الشبكة اللاسلكية.

كيف يعرف السويتش المستقبِل إلى أي VLAN ينتمي الإطار؟ بـ **الوسم (Tag)** الذي يضيفه معيار **IEEE 802.1Q**. يُدخل السويتش المرسِل أربعة بايتات بين حقل عنوان المصدر (Source MAC) وحقل النوع (EtherType)، ثم يعيد حساب حقل التحقق FCS لأن الإطار تغير:

| الحقل | الطول | المحتوى |
|---|---|---|
| TPID (Tag Protocol Identifier) | 16 بت | القيمة `0x8100` وتعني «هذا إطار موسوم» |
| PCP (Priority Code Point) | 3 بت | أولوية الطبقة الثانية CoS من 0 إلى 7، والصوت عادةً 5 |
| DEI (Drop Eligible Indicator) | 1 بت | علامة «قابل للإسقاط عند الازدحام» |
| VID (VLAN Identifier) | 12 بت | رقم VLAN، ومن 1 إلى 4094 صالحة (0 و4095 محجوزان) |

12 بتاً تعطي 4096 قيمة، يُحجز منها اثنتان، فيبقى 4094 رقماً صالحاً. وبما أن الوسم يضيف أربعة بايتات، يصل الإطار الموسوم إلى 1522 بايتاً بدلاً من 1518، وتدعم السويتشات ذلك تلقائياً.

**الشبكة الأصلية (Native VLAN)** هي الـ VLAN الوحيدة التي تُرسَل إطاراتها على الـ Trunk **دون وسم**، والإطار غير الموسوم الذي يصل إلى منفذ Trunk يُنسب إليها. القيمة الافتراضية VLAN 1. يجب أن تتطابق في الطرفين، وإلا تسربت حركة VLAN إلى أخرى، ويكشف CDP هذا الخطأ برسالة `%CDP-4-NATIVE_VLAN_MISMATCH`. الممارسة الآمنة: اجعلها VLAN غير مستخدمة لأي جهاز (مثل 999)، أو اطلب وسم الأصلية أيضاً بالأمر العام `vlan dot1q tag native` على المنصات التي تدعمه، لتقليل خطر هجوم القفز بين الشبكات الافتراضية بالوسم المزدوج (Double tagging).

**قائمة الشبكات المسموح بها (Allowed VLAN list)** تحدد أي VLANs يحملها الـ Trunk. الافتراضي كل الأرقام من 1 إلى 4094. والأوامر:

- `switchport trunk allowed vlan 10,20,99` يستبدل القائمة كاملة بهذه الأرقام.
- `switchport trunk allowed vlan add 30` يضيف دون مسح.
- `switchport trunk allowed vlan remove 20` يحذف رقماً.
- `switchport trunk allowed vlan except 1-9` و`all` و`none` للحالات الخاصة.

**التفاوض الديناميكي DTP (Dynamic Trunking Protocol)** بروتوكول خاص بـ Cisco يتفاوض به منفذان على أن يصبحا Trunk. أوضاع المنفذ:

| وضع المنفذ | السلوك |
|---|---|
| `switchport mode access` | وصول دائماً |
| `switchport mode trunk` | Trunk دائماً، ويرسل رسائل DTP ما لم يُضف `switchport nonegotiate` |
| `switchport mode dynamic desirable` | يبادر بطلب الـ Trunk |
| `switchport mode dynamic auto` | يقبل الـ Trunk إذا طلبه الطرف الآخر فقط |

النتيجة: `auto` مع `auto` = وصول (لا أحد يبادر)، و`desirable` مع `auto` أو `desirable` أو `trunk` = Trunk، و`trunk` مع `auto` = Trunk، و`trunk` مع `access` = وصلة معطوبة غير متسقة. الوضع الافتراضي في كثير من سويتشات Catalyst هو `dynamic auto`، ويختلف حسب المنصة. التوصية المهنية: ثبّت كل منفذ يدوياً (`trunk` أو `access`) وأوقف DTP بـ `switchport nonegotiate` على الـ Trunk.

**التغليف (Encapsulation).** المنصات القديمة التي تدعم ISL أيضاً تطلب `switchport trunk encapsulation dot1q` قبل `switchport mode trunk`، وإلا ظهر خطأ يقول إن الوضع التلقائي للتغليف لا يمكن أن يكون Trunk. أما السويتشات الحديثة مثل Catalyst 9000 فتدعم 802.1Q فقط، ولا تحتاج الأمر.

**مع الراوتر** يكون الطرف المقابل واجهات فرعية: `interface Gi0/0/1.10` ثم `encapsulation dot1Q 10` ثم العنوان. وللشبكة الأصلية على الراوتر `encapsulation dot1Q 99 native`، أو يوضع عنوانها على الواجهة الفيزيائية نفسها.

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

المخرجات تمثيلية. اقرأ الأقسام الأربعة بالترتيب: الأول يؤكد الوضع `on` (ثابت) والحالة `trunking` والأصلية 999. الثاني القائمة المسموح بها كما كتبتها. الثالث يحذف منها كل VLAN غير موجودة في قاعدة بيانات السويتش؛ فإذا كتبت 30 في القائمة ولم تُنشئ VLAN 30 لن تظهر هنا. الرابع يحذف ما حجبته STP أو ما قلّمته (Pruning) VTP. الـ VLAN التي تختفي بين قسم وآخر تخبرك بمكان المشكلة.

إذا كان الطرف الآخر راوتراً (Router-on-a-stick):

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
- **عدم تطابق الأصلية** بين الطرفين: رسائل CDP المتكررة، وتسرب حركة بين VLANين، وأحياناً حجب STP للمنفذ بحالة عدم اتساق في PVST+.
- **ترك المنفذين على `dynamic auto`**: لا يتشكل Trunk ويبقيان منفذي وصول في VLAN 1.
- **`trunk` في طرف و`access` في الآخر**: كل طرف يفسر الإطارات بطريقة مختلفة.
- **نسيان إنشاء الـ VLAN على السويتش الوسيط**: تظهر في «allowed» ولا تظهر في «allowed and active».
- **رقم خاطئ في `encapsulation dot1Q`** على الواجهة الفرعية للراوتر، فلا تصل الحركة رغم صحة العنوان.

#### استكشاف الأعطال

1. `show interfaces trunk` على الطرفين: هل المنفذ موجود أصلاً؟ إن غاب فهو ليس Trunk. ثم قارن الأصلية والقوائم الأربع.
2. `show interfaces <if> switchport`: `Administrative Mode` و`Operational Mode` و`Negotiation of Trunking` و`Trunking Native Mode VLAN`.
3. `show vlan brief`: هل الـ VLAN موجودة على كل سويتش في المسار؟ (منافذ الـ Trunk لا تظهر في هذا الجدول، وهذا طبيعي.)
4. `show cdp neighbors detail` أو `show logging | include NATIVE`: رسائل عدم تطابق الأصلية.
5. `show spanning-tree vlan <id>`: هل المنفذ في حالة `FWD` لهذه الـ VLAN أم محجوب؟
6. على الراوتر: `show running-config interface Gi0/0/1.10` و`show ip interface brief` للتأكد من أن الواجهة الأم `up`.

#### نقاط مهمة للامتحان

- وسم 802.1Q طوله **4 بايتات**: TPID = `0x8100`، وPCP ثلاث بتات، وDEI بت واحد، وVID اثنتا عشرة بتاً.
- الأصلية **غير موسومة** وافتراضيها VLAN 1، ويجب أن تتطابق في الطرفين.
- `dynamic auto` + `dynamic auto` لا يكوّن Trunk؛ أي طرف `desirable` أو `trunk` مع `auto` يكوّنه.
- `switchport trunk allowed vlan add` يضيف، والصيغة دون `add` تستبدل القائمة.
- `show interfaces trunk` يعرض أربعة أقسام؛ المنفذ الذي لا يظهر فيه ليس Trunk.
- على الراوتر: `encapsulation dot1Q <vlan>` لكل واجهة فرعية، و`native` للأصلية.

#### أسئلة مراجعة

1. المنفذان بين سويتشين جديدين على الإعداد الافتراضي `dynamic auto`. ما حالة الوصلة؟ وما أقل تعديل لتصبح Trunk؟
   <details><summary>الإجابة</summary>تبقى وصلة وصول في VLAN 1 لأن أياً من الطرفين لا يبادر. يكفي جعل أحدهما `switchport mode trunk` أو `dynamic desirable`، والأفضل تثبيت الطرفين على `trunk` مع `nonegotiate`.</details>
2. على Trunk قائم يحمل 10 و20 كتب زميلك `switchport trunk allowed vlan 30`. ماذا حدث؟
   <details><summary>الإجابة</summary>استُبدلت القائمة فصار الـ Trunk يحمل VLAN 30 فقط، وانقطعت 10 و20. كان الصحيح `switchport trunk allowed vlan add 30`.</details>
3. يظهر VLAN 40 في قسم «Vlans allowed on trunk» ولا يظهر في «allowed and active in management domain». ما السبب؟
   <details><summary>الإجابة</summary>VLAN 40 غير موجودة (أو غير نشطة) في قاعدة VLAN على هذا السويتش. الحل إنشاؤها بالأمر `vlan 40`.</details>
4. لماذا يُنصح بجعل الشبكة الأصلية VLAN غير مستخدمة؟
   <details><summary>الإجابة</summary>لأن إطاراتها تمر دون وسم، فلو كانت هي شبكة المستخدمين يمكن لمهاجم إرسال إطار بوسمين يُنزع الخارجي منهما فيصل الداخلي إلى VLAN أخرى (Double tagging). جعلها VLAN لا يستخدمها أي جهاز يعطّل هذا الأسلوب ويمنع التسرب العرضي.</details>
5. كم بايتاً يضيف وسم 802.1Q إلى الإطار، وأين يوضع؟
   <details><summary>الإجابة</summary>أربعة بايتات بعد عنوان المصدر وقبل حقل النوع EtherType، ويُعاد حساب FCS.</details>
6. في Router-on-a-stick يصل جهاز VLAN 20 إلى بوابته ولا يصل جهاز VLAN 10، والواجهة الفرعية `.10` عنوانها صحيح. ما الذي تفحصه؟
   <details><summary>الإجابة</summary>رقم `encapsulation dot1Q` على الواجهة الفرعية `.10` (قد يكون 100 مثلاً)، ووجود VLAN 10 في قائمة السماح على Trunk السويتش المواجه للراوتر.</details>

#### اللابات وبنك الأسئلة

- [لاب 06-01: VLANs, Access Ports and 802.1Q Trunking](../../../ccna/06-vlans-and-trunking/labs/ccna-lab-06-01-vlans-trunking/README.md) — المستوى الأساسي.
- [لاب 06-04: The Default VLAN - Inventory, Behaviour and Migration off VLAN 1](../../../ccna/06-vlans-and-trunking/labs/ccna-lab-06-04-default-vlan-migration/README.md) — المستوى الأساسي.
- [لاب 07-01: Router-on-a-Stick Inter-VLAN Routing](../../../ccna/07-inter-vlan-routing/labs/ccna-lab-07-01-router-on-a-stick/README.md) — المستوى الأساسي.
- [لاب 06-02: VTP Domains, Voice VLAN and a Dedicated Management VLAN](../../../ccna/06-vlans-and-trunking/labs/ccna-lab-06-02-vtp-voice-management-vlan/README.md) — المستوى المتوسط.
- [لاب 07-02: Inter-VLAN Routing on a Multilayer Switch with SVIs and a Routed Uplink](../../../ccna/07-inter-vlan-routing/labs/ccna-lab-07-02-multilayer-switch-svi/README.md) — المستوى المتوسط.
- [لاب 08-02: LACP, PAgP and Static EtherChannel (Layer 2 and Layer 3)](../../../ccna/08-stp-and-etherchannel/labs/ccna-lab-08-02-lacp-etherchannel/README.md) — المستوى المتوسط.
- [لاب 06-03: Multi-Switch VLAN and Trunk Fault Hunt](../../../ccna/06-vlans-and-trunking/labs/ccna-lab-06-03-multi-switch-vlan-fault-hunt/README.md) — المستوى المتقدم.
- [لاب 06-05: Finishing a Half-Done VLAN 1 Cutover - Audit, Fault Hunt and Runbook](../../../ccna/06-vlans-and-trunking/labs/ccna-lab-06-05-vlan1-cutover-fault-hunt/README.md) — المستوى المتقدم.
- [لاب 07-03: Inter-VLAN Routing Fault Hunt - ROAS, SVIs and DHCP Relay](../../../ccna/07-inter-vlan-routing/labs/ccna-lab-07-03-inter-vlan-fault-hunt/README.md) — المستوى المتقدم.
- [لاب 16-01: Structured multi-fault troubleshooting across Layers 1 to 4](../../../ccna/16-network-troubleshooting/labs/ccna-lab-16-01-multi-fault-troubleshooting/README.md) — المستوى المتقدم.
- لا يوجد بنك أسئلة خاص بالإصدار 2.0 بعد؛ استخدم بنوك الإصدار 1.1: [2.2.a منافذ الـ Trunk](../../../questions/ccna-200-301-v1.1/2.2.a.yaml) و[2.2.b معيار 802.1Q](../../../questions/ccna-200-301-v1.1/2.2.b.yaml) و[2.2.c الشبكة الأصلية](../../../questions/ccna-200-301-v1.1/2.2.c.yaml)، ويمكن حلها في [محاكي الامتحانات](../../../exam/index.html).
- [وحدة CCNA 06: VLANs and Trunking](../../../ccna/06-vlans-and-trunking/README.md) و[وحدة CCNA 07: Inter-VLAN Routing](../../../ccna/07-inter-vlan-routing/README.md).
- أقسام مرتبطة: [2.2.a](../ccna-200-301-v1.1/02-network-access.md#topic-2.2.a) و[2.2.b](../ccna-200-301-v1.1/02-network-access.md#topic-2.2.b) و[2.2.c](../ccna-200-301-v1.1/02-network-access.md#topic-2.2.c) في كتاب الإصدار 1.1، و[استكشاف أعطال الـ Trunk في كتاب ENCOR 3.1.a](../encor-350-401-v1.2/03-infrastructure.md#topic-3.1.a).

<a id="topic-2.1.c"></a>
### 2.1.c — قنوات EtherChannel بـ LACP في الطبقتين الثانية والثالثة (Layer 2/Layer 3 LACP port-channel/EtherChannel)

#### الشرح

حين تربط سويتشين بكابلين أو أكثر لزيادة السعة والتكرار، تحجب STP كل الوصلات إلا واحدة كي تمنع الحلقة، فتضيع السعة الإضافية. **EtherChannel** (وتسميه المعايير **تجميع الوصلات Link Aggregation** في IEEE 802.3ad ثم 802.1AX) يجمع عدة منافذ فيزيائية في واجهة منطقية واحدة اسمها **Port-channel**. ترى STP وبروتوكولات التوجيه واجهة واحدة، فلا يُحجب شيء، وإذا تعطل عضو تنتقل حركته إلى بقية الأعضاء دون إعادة حساب الشجرة.

**بروتوكولات التفاوض:**

| الطريقة | الأوضاع | متى تتكون القناة |
|---|---|---|
| **LACP** (معيار IEEE، مطلوب في هذا الهدف) | `active` يرسل رسائل LACPDU ويبادر، `passive` يرد فقط | active مع active، أو active مع passive. أما passive مع passive فلا تتكون |
| PAgP (خاص بـ Cisco) | `desirable` يبادر، `auto` يرد | desirable مع desirable أو auto. auto مع auto لا تتكون |
| ثابت (Static) | `on` | on مع on فقط، دون أي تفاوض |

يُفضَّل LACP لأنه معيار تفهمه أجهزة كل الشركات (خوادم وجدران نارية وسويتشات أخرى)، ولأنه يكتشف الأخطاء: إذا وُصل كابل بسويتش خاطئ أو اختلف إعداد عضو، لا يدخل العضو في القناة. الوضع `on` لا يتحقق من شيء، فالخطأ فيه قد ينتج حلقة.

**حدود LACP:** يمكن أن يتفاوض حتى 16 منفذاً، منها 8 نشطة كحد أقصى في أغلب سويتشات Catalyst، والباقي في حالة احتياط ساخن (Hot-standby) تنتقل إلى النشاط إذا تعطل عضو. لكل نظام **أولوية نظام LACP** (System priority، افتراضيها 32768) ولكل منفذ **أولوية منفذ** (Port priority، افتراضيها 32768)؛ القيمة الأقل أفضل، وتحدد أي المنافذ تكون نشطة حين يزيد العدد على الحد. وتُرسل رسائل LACPDU كل 30 ثانية في الوضع البطيء الافتراضي، أو كل ثانية مع `lacp rate fast` على المنصات التي تدعمه.

**شروط التطابق بين الأعضاء:** يجب أن تكون كل المنافذ الأعضاء في القناة متطابقة في السرعة وDuplex، وفي نوع المنفذ (وصول أو Trunk أو موجّه)، وفي VLAN الوصول، أو في الشبكة الأصلية وقائمة السماح إن كانت Trunk. العضو المختلف يظهر بحالة **معلّق (suspended)** ولا يحمل حركة.

**الطبقة الثانية مقابل الطبقة الثالثة:**

- **EtherChannel في الطبقة الثانية:** المنافذ الأعضاء Switchports، وتصبح الواجهة `Port-channel` منفذ Trunk أو منفذ وصول. هو الشائع بين سويتش الوصول وسويتش التوزيع، ونحو الخوادم.
- **EtherChannel في الطبقة الثالثة:** الأعضاء والواجهة المنطقية كلها `no switchport`، والعنوان يوضع على `interface Port-channel` فقط. هو الشائع بين التوزيع والنواة، ونحو الراوتر أو الجدار الناري. ترتيب الإعداد مهم: اجعل المنافذ الفيزيائية موجّهة (`no switchport`) **قبل** `channel-group`، كي تُنشأ الواجهة المنطقية موجّهة كذلك، ثم ضع العنوان على `Port-channel`.

**توزيع الحمل (Load balancing):** لا يقسم EtherChannel الحزمة الواحدة على عدة كابلات، بل يحسب **دالة تجزئة (Hash)** من حقول مثل عناوين MAC أو IP أو المنافذ، ويرسل كل تدفق (Flow) على عضو واحد. لذلك لا يتجاوز تدفق واحد سرعة كابل واحد، وقد يكون التوزيع غير متساوٍ إذا كانت الحركة كلها بين عنوانين فقط. تختار الطريقة بالأمر العام `port-channel load-balance` (مثل `src-dst-ip`) وتراها بـ `show etherchannel load-balance`. الطريقة الافتراضية تختلف حسب المنصة.

**قيود التصميم:** يجب أن تنتهي الأعضاء كلها على جهاز منطقي واحد في الطرف الآخر. يمكن توزيعها على أعضاء حزمة سويتشات واحدة (Cross-stack EtherChannel) أو على سويتشين يعملان كجهاز منطقي واحد بتقنيات مثل StackWise Virtual، أما سويتشان مستقلان تماماً فلا يكوّنان مع طرف ثالث قناة واحدة.

#### مثال عملي

EtherChannel في الطبقة الثانية (Trunk) بين ASW1 وDSW1 بمنفذين، وEtherChannel في الطبقة الثالثة بين DSW1 والنواة CORE1.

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

- **`passive` في الطرفين**: لا يبادر أحد، فلا تتكون القناة وتعمل المنافذ منفردة `(I)`.
- **وضع LACP في طرف وPAgP أو `on` في الآخر**: البروتوكولان لا يتفاهمان.
- **تعديل إعداد Trunk على منفذ عضو واحد** بدلاً من `Port-channel`، فيختلف عن بقية الأعضاء ويُعلَّق.
- **`channel-group` قبل `no switchport`** في القناة الموجّهة، فتُنشأ `Port-channel` في الطبقة الثانية وتختلف عن الأعضاء.
- **توقع أن تدفقاً واحداً يستخدم سرعة القناة كلها.**
- **توصيل الأعضاء بسويتشين مستقلين** في الطرف الآخر دون تقنية تجعلهما جهازاً واحداً.

#### استكشاف الأعطال

1. `show etherchannel summary`: حالة القناة (`SU`/`RU`/`SD`) وحالة كل عضو (`P`/`I`/`s`/`D`/`H`).
2. `show etherchannel <n> detail` أو `show lacp neighbor`: هل يرى السويتش جار LACP على كل عضو؟ وما وضعه (Active/Passive)؟
3. `show interfaces <member> switchport` و`show running-config interface <member>` لكل عضو: هل الإعداد متطابق؟
4. `show interfaces status`: سرعة كل عضو وDuplex.
5. `show logging`: رسائل مثل تعليق العضو لعدم التوافق.
6. `show spanning-tree vlan <id>`: يجب أن يظهر `Po1` وحده وليس المنافذ الفيزيائية.

#### نقاط مهمة للامتحان

- LACP معيار IEEE 802.3ad/802.1AX بوضعين: `active` و`passive`؛ passive + passive لا تكوّن قناة.
- PAgP خاص بـ Cisco: `desirable` و`auto`؛ والوضع `on` بلا تفاوض ويعمل مع `on` فقط.
- حتى 8 أعضاء نشطة في القناة، ويمكن لـ LACP إضافة أعضاء احتياط ساخن.
- القناة الموجّهة: `no switchport` على الأعضاء أولاً، والعنوان على `interface Port-channel`.
- في `show etherchannel summary`: `S` طبقة ثانية، و`R` طبقة ثالثة، و`U` قيد الاستخدام، و`P` عضو مجمّع، و`I` منفرد، و`s` معلّق.
- التوزيع بالتجزئة لكل تدفق، ويُضبط بـ `port-channel load-balance`.

#### أسئلة مراجعة

1. ضبطت ASW1 على `mode passive`، وزميلك ضبط DSW1 على `mode passive` أيضاً. ما النتيجة، وكيف تصلحها بأقل تغيير؟
   <details><summary>الإجابة</summary>لا تتكون القناة لأن أياً منهما لا يرسل LACPDU ليبدأ التفاوض، ويعمل كل منفذ منفرداً وتحجب STP أحدهما. يكفي جعل أحد الطرفين `active`.</details>
2. في `show etherchannel summary` ظهر `Gi1/0/2(s)` بينما `Gi1/0/1(P)`. ماذا تفحص؟
   <details><summary>الإجابة</summary>عدم تطابق إعداد `Gi1/0/2` مع بقية الأعضاء: السرعة أو Duplex أو وضع المنفذ أو الأصلية أو قائمة السماح. قارن `show running-config interface` للعضوين واجعل الإعداد على `Port-channel` فقط.</details>
3. لماذا تضع العنوان على `Port-channel2` وليس على المنافذ الفيزيائية في القناة الموجّهة؟
   <details><summary>الإجابة</summary>لأن الواجهة المنطقية هي التي تمثل الوصلة كلها في الطبقة الثالثة. المنافذ الأعضاء مجرد ناقلات فيزيائية لها، ووضع عنوان عليها يجعلها واجهات مستقلة خارج القناة.</details>
4. قناة من أربعة كابلات 1 جيجابت، ونسخ احتياطي واحد بين خادمين يبلغ نحو 1 جيجابت فقط. لماذا؟
   <details><summary>الإجابة</summary>لأن EtherChannel يوزع لكل تدفق بالتجزئة؛ التدفق الواحد بين عنوانين ثابتين يمر دائماً على عضو واحد، فحده سرعة كابل واحد.</details>
5. لماذا يُفضَّل LACP على الوضع `on` حتى لو كان الطرفان من Cisco؟
   <details><summary>الإجابة</summary>لأن LACP يتحقق من أن كل الأعضاء متصلة بالجهاز نفسه بإعداد متوافق، ويستبعد العضو الخاطئ، بينما `on` يجمّع دون تحقق فقد يُحدث حلقة أو فقداً للحركة عند خطأ التوصيل.</details>
6. حزمة تحتاج إلى 10 كابلات بين سويتشين بـ LACP. كم كابلاً يحمل الحركة فعلاً على أغلب سويتشات Catalyst؟ وماذا يحدث للباقي؟
   <details><summary>الإجابة</summary>8 نشطة كحد أقصى، واثنان في حالة احتياط ساخن (`H`) ينتقل أحدهما إلى النشاط عند تعطل عضو نشط. أولوية المنفذ والنظام تحدد أيها نشط.</details>

#### اللابات وبنك الأسئلة

- [لاب 08-04: First LACP Bundles - Layer 2 Trunk and Layer 3 Routed EtherChannel from Scratch](../../../ccna/08-stp-and-etherchannel/labs/ccna-lab-08-04-first-lacp-bundles/README.md) — المستوى الأساسي.
- [لاب 08-02: LACP, PAgP and Static EtherChannel (Layer 2 and Layer 3)](../../../ccna/08-stp-and-etherchannel/labs/ccna-lab-08-02-lacp-etherchannel/README.md) — المستوى المتوسط.
- [لاب 08-03: Redundant Layer 2 Design - Failure Drills and Latent-Fault Analysis](../../../ccna/08-stp-and-etherchannel/labs/ccna-lab-08-03-l2-failure-analysis/README.md) — المستوى المتقدم.
- لا يوجد بنك أسئلة خاص بالإصدار 2.0 بعد؛ استخدم [بنك أسئلة الموضوع 2.4 في الإصدار 1.1](../../../questions/ccna-200-301-v1.1/2.4.yaml) (EtherChannel وLACP) في [محاكي الامتحانات](../../../exam/index.html).
- [وحدة CCNA 08: STP and EtherChannel](../../../ccna/08-stp-and-etherchannel/README.md).
- أقسام مرتبطة: [2.4 في كتاب الإصدار 1.1](../ccna-200-301-v1.1/02-network-access.md#topic-2.4)، و[استكشاف أعطال EtherChannel في كتاب ENCOR 3.1.b](../encor-350-401-v1.2/03-infrastructure.md#topic-3.1.b).
