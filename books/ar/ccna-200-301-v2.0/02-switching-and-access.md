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
- **إغلاق واجهة الراوتر:** الكابل سليم لكن منفذ السويتش يظهر `notconnect` (أو `down/down`)، والسبب أن واجهة الراوتر ما زالت `administratively down`.
- **ضبط السرعة أو Duplex يدوياً في طرف وتركه تلقائياً في الطرف الآخر**، فتنتج حالة Duplex mismatch مع أخطاء متأخرة (Late collisions) وبطء.
- **ربط منفذ موجّه بمنفذ Trunk** في الطرف الآخر: الطرف الموجّه يُسقط الإطارات الموسومة لأنه لا يفهم الوسم، فلا تعمل إلا حركة الشبكة الأصلية غير الموسومة (إن تطابقت شبكتها مع عنوان المنفذ الموجّه)، رغم أن الحالة `up/up` في الطرفين.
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

<a id="topic-2.1.d"></a>
### 2.1.d — الواجهة الافتراضية للـ VLAN (Switch virtual interface (SVI))

#### الشرح

**الواجهة الافتراضية للسويتش (Switch Virtual Interface — SVI)** واجهة منطقية في الطبقة الثالثة تمثل VLAN كاملة داخل السويتش. تُنشأ بالأمر `interface vlan <id>`، ويوضع عليها عنوان IP، فتصبح «باب» السويتش إلى تلك الشبكة الافتراضية. وتظهر في سياق الهدف 2.1 بدورين:

1. **واجهة إدارة على سويتش الطبقة الثانية.** سويتش الوصول لا يوجّه، لكنه يحتاج عنواناً كي تدخل إليه بـ SSH وترسل منه سجلات Syslog وبيانات SNMP. يوضع هذا العنوان على SVI واحدة في VLAN الإدارة (مثل VLAN 99)، ويُضاف `ip default-gateway` كي يرد السويتش على أجهزة خارج تلك الشبكة. لا يحتاج السويتش هنا `ip routing`، بل إن `ip default-gateway` لا يُستخدم إذا كان التوجيه مفعلاً.
2. **بوابة افتراضية للأجهزة على سويتش متعدد الطبقات.** لكل VLAN مستخدمين SVI يحمل عنوان البوابة (مثل `10.10.10.1/24` لـ VLAN 10)، ومع `ip routing` يوجّه السويتش بين الشبكات الافتراضية بسرعة العتاد دون الحاجة إلى راوتر خارجي. هذا هو البديل الحديث لتصميم Router-on-a-stick.

**متى تكون SVI في حالة `up/up`؟** هذه القاعدة (وتسمى Autostate) من أكثر ما يُسأل عنه:

- يجب أن تكون الـ VLAN **موجودة ونشطة** في قاعدة VLAN على السويتش نفسه. إنشاء `interface vlan 30` لا ينشئ VLAN 30.
- يجب أن يكون في الـ VLAN **منفذ واحد على الأقل في الطبقة الثانية حالته up وفي حالة إرسال STP (Forwarding)**، سواء كان منفذ وصول أو Trunk يحمل تلك الـ VLAN.
- يجب ألا تكون الـ SVI نفسها مغلقة بـ `shutdown`. في بعض المنصات تُنشأ الـ SVI الجديدة مغلقة إدارياً، فاكتب `no shutdown` دائماً.

إذا اختفى آخر منفذ نشط في الـ VLAN تنتقل الـ SVI إلى `up/down` ويُسحب مسارها المتصل من جدول التوجيه. هذا سلوك مقصود يمنع السويتش من الإعلان عن شبكة لا يصل إليها أحد.

**مقارنة بين SVI والمنفذ الموجّه (Routed port):**

| المعيار | SVI | منفذ موجّه |
|---|---|---|
| ما يمثله | VLAN كاملة قد تمتد عبر عدة منافذ وسويتشات | وصلة فيزيائية واحدة |
| الإنشاء | `interface vlan 10` | `no switchport` على منفذ فيزيائي |
| شرط التشغيل | VLAN موجودة + منفذ نشط فيها | الكابل متصل والطرف الآخر يعمل |
| STP | الـ VLAN التي يمثلها تشارك في STP | لا يشارك في STP |
| الاستخدام المعتاد | بوابة للأجهزة، وعنوان إدارة | وصلة بين التوزيع والنواة أو نحو الراوتر |

**خدمات تُضبط على SVI عادةً:** `ip helper-address` لتمرير طلبات DHCP إلى خادم في شبكة أخرى (الهدف 1.7)، وقوائم التحكم بالوصول (ACL)، وبروتوكولات تكرار البوابة HSRP/VRRP (الهدف 3.4) حين يكون لدينا سويتشا توزيع. وتذكّر أن SVI VLAN 1 موجودة في الإعداد الافتراضي لكل سويتش، والممارسة الآمنة إغلاقها ونقل الإدارة إلى VLAN مخصصة.

#### مثال عملي

**سويتش وصول (طبقة ثانية) — عنوان إدارة:**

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

**سويتش توزيع (متعدد الطبقات) — بوابات VLANs 10 و20 و99:**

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

المخرجات تمثيلية مختصرة. كل SVI في حالة `up/up` لأن الـ VLAN موجودة وفيها منفذ نشط (Trunk نحو ASW1 يحملها). ولو أضفت `interface vlan 30` دون إنشاء VLAN 30 لظهرت `down/down`.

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
- **عدم وجود أي منفذ نشط في الـ VLAN** (مثلاً الـ VLAN غير مسموح بها على الـ Trunk)، فتبقى الـ SVI `up/down`.
- **نسيان `ip default-gateway`** على سويتش الطبقة الثانية: يمكن الوصول إليه من الشبكة نفسها فقط.
- **نسيان `ip routing`** على سويتش التوزيع: الأجهزة تصل إلى بوابتها لكن لا تعبر إلى VLAN أخرى.
- **ترك SVI VLAN 1 بعنوان مفتوحة** على كل السويتشات.

#### استكشاف الأعطال

1. `show ip interface brief | include Vlan`: الحالة في الطبقتين لكل SVI.
2. إذا كانت `down/down` أو `up/down`: `show vlan brief` (هل الـ VLAN موجودة و`active`؟)، ثم `show interfaces trunk` و`show spanning-tree vlan <id>` (هل يوجد منفذ في حالة FWD يحملها؟).
3. `show running-config | include ip routing|default-gateway`: الأمر الصحيح لنوع السويتش.
4. `show ip route`: هل تظهر الشبكات المتصلة لكل SVI؟
5. من جهاز المستخدم: ping إلى البوابة ثم إلى SVI في VLAN أخرى ثم إلى جهاز في VLAN أخرى، لتعرف أين يتوقف المسار.
6. مشكلات DHCP: `show running-config interface vlan 10` للتأكد من `ip helper-address`.

#### نقاط مهمة للامتحان

- SVI تُنشأ بـ `interface vlan <id>` وتمثل الـ VLAN كلها في الطبقة الثالثة.
- لتكون `up/up`: VLAN موجودة ونشطة، ومنفذ واحد على الأقل فيها up وفي حالة Forwarding، والـ SVI غير مغلقة.
- سويتش الطبقة الثانية: SVI إدارة + `ip default-gateway`. السويتش متعدد الطبقات: SVIs + `ip routing`.
- SVI هي الحل المعتاد للتوجيه بين VLANs على سويتش متعدد الطبقات، وRouter-on-a-stick هو البديل بالراوتر.
- `ip helper-address` على SVI يمرر طلبات DHCP إلى خادم في شبكة أخرى.

#### أسئلة مراجعة

1. أنشأت `interface vlan 50` وأعطيتها عنواناً و`no shutdown`، لكنها `down/down`. ما أول أمر تكتبه؟
   <details><summary>الإجابة</summary>`show vlan brief`: الأرجح أن VLAN 50 غير موجودة في قاعدة VLAN. إنشاء الـ SVI لا ينشئ الـ VLAN، فأنشئها بـ `vlan 50`.</details>
2. VLAN 40 موجودة وSVI 40 حالتها `up/down`. ما السبب المحتمل؟
   <details><summary>الإجابة</summary>لا يوجد أي منفذ في الطبقة الثانية نشط وفي حالة Forwarding ينتمي إلى VLAN 40: لا منفذ وصول متصل فيها، أو أنها غير مسموح بها على الـ Trunk.</details>
3. يمكنك فتح SSH إلى سويتش الوصول من حاسوب في VLAN الإدارة، ولا يمكنك ذلك من مكتب في فرع آخر. ما الأمر الناقص على الأرجح؟
   <details><summary>الإجابة</summary>`ip default-gateway` على سويتش الطبقة الثانية، فهو لا يعرف كيف يرسل الرد إلى شبكة خارج شبكته.</details>
4. ما الفرق بين وضع عنوان البوابة على SVI ووضعه على منفذ موجّه؟
   <details><summary>الإجابة</summary>الـ SVI تمثل VLAN قد تضم منافذ كثيرة على عدة سويتشات، فتصلح بوابة للأجهزة. المنفذ الموجّه يمثل وصلة فيزيائية واحدة لا تنتمي إلى VLAN، ويصلح لوصلات النقل بين أجهزة التوجيه.</details>
5. حاسوب في VLAN 10 يصل إلى بوابته `10.10.10.1` وإلى عنوان SVI 20 (`10.10.20.1`) على DSW1، لكنه لا يصل إلى خادم في VLAN 20 عنوانه `10.10.20.50`. ما الذي تفحصه أولاً على DSW1؟
   <details><summary>الإجابة</summary>تفعيل `ip routing`. وصول الحاسوب إلى عنوان SVI 20 لا يثبت التوجيه، لأن الحزمة موجهة إلى عنوان يملكه السويتش نفسه فيرد عليها كمضيف. أما تمرير الحزمة إلى جهاز آخر في VLAN 20 فيحتاج التوجيه. ثم تفحص حالة SVI 20، وبوابة الخادم، وأي ACL مطبقة.</details>

#### اللابات وبنك الأسئلة

- [لاب 06-01: VLANs, Access Ports and 802.1Q Trunking](../../../ccna/06-vlans-and-trunking/labs/ccna-lab-06-01-vlans-trunking/README.md) — المستوى الأساسي (SVI الإدارة).
- [لاب 06-02: VTP Domains, Voice VLAN and a Dedicated Management VLAN](../../../ccna/06-vlans-and-trunking/labs/ccna-lab-06-02-vtp-voice-management-vlan/README.md) — المستوى المتوسط.
- [لاب 07-02: Inter-VLAN Routing on a Multilayer Switch with SVIs and a Routed Uplink](../../../ccna/07-inter-vlan-routing/labs/ccna-lab-07-02-multilayer-switch-svi/README.md) — المستوى المتوسط.
- [لاب 07-03: Inter-VLAN Routing Fault Hunt - ROAS, SVIs and DHCP Relay](../../../ccna/07-inter-vlan-routing/labs/ccna-lab-07-03-inter-vlan-fault-hunt/README.md) — المستوى المتقدم.
- لا يوجد بنك أسئلة خاص بالإصدار 2.0 بعد؛ الأقرب [بنك أسئلة الموضوع 2.1.c في الإصدار 1.1](../../../questions/ccna-200-301-v1.1/2.1.c.yaml) عن الاتصال بين شبكات VLAN.
- [وحدة CCNA 07: Inter-VLAN Routing](../../../ccna/07-inter-vlan-routing/README.md).
- أقسام مرتبطة: [2.1.c الاتصال بين شبكات VLAN](../ccna-200-301-v1.1/02-network-access.md#topic-2.1.c) و[2.1.b الشبكة الافتراضية VLAN 1](../ccna-200-301-v1.1/02-network-access.md#topic-2.1.b) في كتاب الإصدار 1.1.

<a id="topic-2.2.a"></a>
### 2.2.a — منافذ الحواسيب المكتبية والطابعات وأجهزة إنترنت الأشياء (Desktop, printer, and IOT appliances)

#### الشرح

الهدف 2.2 كله عن **ضبط خصائص منفذ السويتش في الطبقة الثانية لاتصال الأجهزة الطرفية** (edge-host connectivity)، ويذكر نصه أربع خصائص صراحة: **الـ VLAN**، و**تغذية الطاقة PoE**، و**قناة المنافذ (Port channel)**، و**LACP**. والفكرة أن كل نوع من الأجهزة يحتاج «ملف منفذ» (Port profile) مختلفاً، والمهندس يختار من هذه الخصائص ما يناسبه. يبدأ الموضوع الفرعي 2.2.a بأبسط الأنواع: الحاسوب المكتبي والطابعة وأجهزة إنترنت الأشياء (IoT) مثل الكاميرات والحساسات وقارئات البطاقات وأنظمة التحكم في المباني.

**1. الـ VLAN.** هذه الأجهزة تحمل حركة شبكة واحدة غير موسومة، فمنفذها **منفذ وصول (Access port)** بـ `switchport mode access` و`switchport access vlan <id>`. والقرار المهم هو **أي VLAN**. التصميم الجيد يفصل الفئات:

| الفئة | VLAN مقترحة | السبب |
|---|---|---|
| حواسيب الموظفين | VLAN بيانات المستخدمين | وصول كامل إلى خدمات المؤسسة |
| الطابعات | VLAN طابعات مستقلة | تقليل البث وعزل أجهزة نادراً ما تُحدَّث برمجياتها، وتطبيق ACL تسمح بمنافذ الطباعة فقط |
| أجهزة IoT والكاميرات | VLAN خاصة بـ IoT أو أكثر | أجهزة محدودة الأمان، يجب ألا تصل إلى شبكة المستخدمين، وتُقيَّد بـ ACL أو جدار ناري على البوابة |

الفصل في VLANs منفصلة هو أول خط دفاع: الكاميرا المخترقة لا ترى حواسيب الموظفين في الطبقة الثانية، وأي اتصال بينها يمر بالبوابة حيث تطبق السياسة.

**2. تغذية الطاقة PoE.** الحاسوب والطابعة لهما مصدر طاقة خاص، أما كثير من أجهزة IoT (الكاميرات، ونقاط التحكم في الأبواب، والحساسات، وبعض الشاشات الصغيرة) فتُغذّى من منفذ السويتش. الأوامر على منفذ Catalyst:

- `power inline auto` (الافتراضي على منافذ PoE): يكتشف السويتش الجهاز ويصنفه ثم يغذيه إذا سمحت الميزانية. ويمكن تحديد سقف: `power inline auto max 15400` (بالملّي واط).
- `power inline static [max <mW>]`: يحجز الطاقة مسبقاً للمنفذ حتى قبل اتصال الجهاز، فيضمن له الأولوية.
- `power inline never`: يمنع الطاقة نهائياً، وهو مناسب لمنافذ الحواسيب كي لا تُحجز ميزانية دون حاجة.

يحجز السويتش لكل جهاز حسب **فئته (Class)**، والمجموع لا يتجاوز **ميزانية الطاقة (Power budget)** الخاصة بمزود الطاقة. ويعرض `show power inline` المتاح والمستخدم والمتبقي، وحالة كل منفذ (`on` أو `off` أو `faulty` أو `power-deny`). تفاصيل المعايير (802.3af حتى 15.4 واط عند المنفذ، و802.3at حتى 30 واط، و802.3bt حتى 60 أو 90 واط) في [قسم PoE من كتاب الإصدار 1.1](../ccna-200-301-v1.1/01-network-fundamentals.md#topic-1.1.h).

**3. قناة المنافذ وLACP.** نادراً ما تحتاج الحواسيب والطابعات وأجهزة IoT إلى EtherChannel، فلكل منها بطاقة شبكة واحدة. لكن الهدف يذكرها لأن بعض الأجهزة الطرفية مثل أجهزة التخزين الشبكي الصغيرة (NAS) أو محطات العمل ذات البطاقتين قد تدعم تجميع الوصلات بـ LACP؛ وحينها يُضبط المنفذان بـ `channel-group <n> mode active` وتوضع إعدادات الـ VLAN على `Port-channel`، تماماً كما في 2.1.c. القاعدة: لا تضبط قناة إلا إذا ضُبط الجهاز الطرفي لها، وإلا اكتفِ بمنفذ وصول عادي.

**4. خصائص الحماية المعتادة على منافذ الأجهزة** (وتتداخل مع أهداف أخرى في المخطط):

- `spanning-tree portfast` لتنتقل المنافذ إلى الإرسال فوراً فيحصل الجهاز على عنوان DHCP دون تأخير (2.5.c)، و`spanning-tree bpduguard enable` لإغلاق المنفذ إذا وُصل به سويتش (2.5.d).
- `switchport port-security` لتقييد عدد عناوين MAC؛ مفيدة جداً لمنافذ الطابعات وأجهزة IoT الثابتة مع `mac-address sticky` (الهدف 4.7).
- `storm-control broadcast level` لحماية الشبكة من جهاز معطوب يغرقها بالبث (الهدف 4.7).
- `description` واضح يذكر الجهاز ومكانه، و`switchport nonegotiate` أو مجرد `switchport mode access` لإيقاف DTP.

#### مثال عملي

سويتش وصول بثمانية وأربعين منفذاً وميزانية PoE قدرها 370 واطاً. المنافذ 1–12 لحواسيب (VLAN 10، دون PoE)، والمنافذ 13–32 لعشرين كاميرا من الفئة 3 (VLAN 50 الخاصة بـ IoT)، والمنافذ 33–42 لعشرة حساسات من الفئة 2، والمنافذ 43–46 لأربعة قارئات بطاقات من الفئة 1، والمنفذان 47–48 للربط العلوي. لنحسب الحجز أولاً:

| الأجهزة | العدد | الحجز لكل جهاز | المجموع |
|---|---|---|---|
| كاميرات الفئة 3 | 20 | 15.4 واط | 308 واط |
| حساسات الفئة 2 | 10 | 7 واط | 70 واط |
| قارئات الفئة 1 | 4 | 4 واط | 16 واط |
| **الإجمالي** | | | **394 واط** |

الإجمالي يتجاوز الميزانية بـ 24 واطاً، فستُرفض بعض الأجهزة (`power-deny`). إما أن ننقل 4 كاميرات (المنافذ 29–32) إلى سويتش آخر (فيصبح الحجز 16 × 15.4 + 70 + 16 = 332.4 واط ويبقى 37.6 واط)، وإما أن نضيف مزود طاقة أكبر. الإعداد:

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
- **تجاهل ميزانية PoE**: الأجهزة الأخيرة لا تعمل والمنافذ سليمة، والسجل يذكر نقص الطاقة.
- **نسيان PortFast على منافذ الحواسيب**، فيتأخر تشغيل المنفذ ويفشل طلب DHCP الأول أو إقلاع الشبكة PXE.
- **تفعيل port-security بحد أقصى واحد** على منفذ خلفه هاتف وحاسوب، أو على منفذ لجهاز يغير عنوان MAC.
- **تكوين EtherChannel نحو جهاز طرفي لم يُضبط للتجميع**، فتعمل المنافذ منفردة أو تتعلق.

#### استكشاف الأعطال

1. `show interfaces status`: هل المنفذ `connected` وفي VLAN الصحيحة؟ أم `err-disabled`؟
2. `show interfaces status err-disabled`: سبب الإغلاق (`psecure-violation` أو `bpduguard` أو غيرها).
3. `show power inline` و`show power inline <if> detail`: هل الجهاز `on`؟ وكم يستهلك؟ وهل الميزانية نفدت؟
4. `show port-security interface <if>`: عدد العناوين المتعلمة والمخالفات.
5. `show mac address-table interface <if>`: هل تعلّم السويتش عنوان الجهاز في الـ VLAN المتوقعة؟
6. من جهة الجهاز: هل حصل على عنوان من الشبكة الصحيحة؟ إن حصل على عنوان من شبكة أخرى فالـ VLAN خاطئة.

#### نقاط مهمة للامتحان

- الأجهزة الطرفية البسيطة على **منفذ وصول** في VLAN واحدة غير موسومة، مع فصل IoT والطابعات في VLANs مستقلة.
- `power inline auto` هو الافتراضي، و`never` يمنع الطاقة، و`static` يحجزها مسبقاً.
- مجموع حجوزات PoE لا يتجاوز ميزانية مزود الطاقة، وما يزيد يُرفض (`power-deny`).
- منافذ الأجهزة تأخذ عادةً PortFast وBPDU guard، وكثيراً port-security.
- Port channel وLACP نحو جهاز طرفي فقط إذا كان الجهاز يدعمه ومضبوطاً له.

#### أسئلة مراجعة

1. مبنى فيه 30 كاميرا IP و200 حاسوب. لماذا لا تضعهم في VLAN واحدة رغم أن السويتش يحتمل ذلك؟
   <details><summary>الإجابة</summary>لأن أجهزة IoT أضعف أمنياً وتحتاج سياسة مختلفة. فصلها في VLAN خاصة يمنع التواصل المباشر في الطبقة الثانية مع الحواسيب، ويجعل كل اتصال بينهما يمر بالبوابة حيث تطبق ACL أو جدار ناري، ويقلل نطاق البث.</details>
2. كاميرا جديدة لا تعمل، والكابل مجرب، وفي `show power inline` المنفذ حالته `power-deny`. ما المعنى والحل؟
   <details><summary>الإجابة</summary>نفدت ميزانية PoE فلم يمنح السويتش المنفذ طاقة. الحل نقل أجهزة إلى سويتش آخر، أو إيقاف PoE على المنافذ التي لا تحتاجه، أو مزود طاقة أكبر، أو تحديد أولوية بـ `power inline static` للأجهزة المهمة.</details>
3. لماذا يُستحسن `power inline never` على منافذ الحواسيب المكتبية؟
   <details><summary>الإجابة</summary>الحواسيب لا تحتاج طاقة من المنفذ؛ إيقافها يمنع أي حجز غير مقصود من الميزانية ويُبقي الطاقة لأجهزة تحتاجها فعلاً.</details>
4. حاسوب يقلع بالشبكة (PXE) ويفشل أحياناً لأنه لا يحصل على عنوان في الوقت. أي خاصية منفذ تفحص؟
   <details><summary>الإجابة</summary>PortFast. دونها يمر المنفذ بمراحل STP قبل الإرسال (نحو 30 ثانية في منفذ لا يتلقى اتفاق RSTP)، فتنتهي مهلة طلب DHCP الأول.</details>
5. جهاز تخزين شبكي ببطاقتين يدعم LACP. كيف تضبط منفذيه في السويتش؟
   <details><summary>الإجابة</summary>تضع المنفذين في `channel-group <n> mode active` (أو passive إذا كان الجهاز active)، وتضبط `Port-channel <n>` منفذ وصول في الـ VLAN المطلوبة، وتتحقق بـ `show etherchannel summary` أن العضوين `(P)`.</details>

#### اللابات وبنك الأسئلة

- [لاب 01-04: SOHO Router and Two-Tier Campus - Build, Identify and Verify Every Component](../../../ccna/01-network-fundamentals/labs/ccna-lab-01-04-soho-two-tier-campus-roles/README.md) — المستوى الأساسي.
- [لاب 06-01: VLANs, Access Ports and 802.1Q Trunking](../../../ccna/06-vlans-and-trunking/labs/ccna-lab-06-01-vlans-trunking/README.md) — المستوى الأساسي.
- [لاب 03-02: Access-Port Standards, Storm Control and MAC Address Table Management](../../../ccna/03-ethernet-and-switching/labs/ccna-lab-03-02-interface-tuning-storm-control/README.md) — المستوى المتوسط.
- [لاب 01-08: Enterprise Architecture Troubleshooting - Twelve Tickets across Campus, Edge, Fabric, Virtual Hosts, SOHO and Cloud](../../../ccna/01-network-fundamentals/labs/ccna-lab-01-08-architecture-ticket-set/README.md) — المستوى المتقدم.
- [لاب 06-03: Multi-Switch VLAN and Trunk Fault Hunt](../../../ccna/06-vlans-and-trunking/labs/ccna-lab-06-03-multi-switch-vlan-fault-hunt/README.md) — المستوى المتقدم.
- لا يوجد بنك أسئلة خاص بالإصدار 2.0 بعد؛ استخدم بنوك الإصدار 1.1: [2.1.a منافذ الوصول](../../../questions/ccna-200-301-v1.1/2.1.a.yaml) و[1.1.h تغذية الطاقة PoE](../../../questions/ccna-200-301-v1.1/1.1.h.yaml).
- [وحدة CCNA 06: VLANs and Trunking](../../../ccna/06-vlans-and-trunking/README.md) و[وحدة CCNA 03: Ethernet and Switching](../../../ccna/03-ethernet-and-switching/README.md).
- أقسام مرتبطة في كتاب الإصدار 1.1: [2.1.a منافذ الوصول](../ccna-200-301-v1.1/02-network-access.md#topic-2.1.a)، و[1.1.h PoE](../ccna-200-301-v1.1/01-network-fundamentals.md#topic-1.1.h)، و[1.1.f الأجهزة الطرفية](../ccna-200-301-v1.1/01-network-fundamentals.md#topic-1.1.f)، و[5.7 أمن الطبقة الثانية](../ccna-200-301-v1.1/05-security-fundamentals.md#topic-5.7).

<a id="topic-2.2.b"></a>
### 2.2.b — منافذ نقاط الوصول اللاسلكية المستقلة والمعتمدة على المتحكم (Wireless access points (standalone and controller based))

#### الشرح

في الإصدار 1.1 كان على الطالب أن يشرح معماريات الشبكات اللاسلكية وأوضاع نقاط الوصول وواجهة المتحكم الرسومية. أما الإصدار 2.0 فحذف ذلك كله وأبقى سؤالاً عملياً واحداً في هذا المجال: **كيف تضبط منفذ السويتش الذي تتصل به نقطة الوصول (AP)؟** والإجابة تتوقف على سؤال آخر: **أين تُوضع حركة المستخدمين اللاسلكيين على الشبكة السلكية؟** هل يضعها الـ AP نفسه على VLANs، أم يغلفها في نفق ويرسلها إلى المتحكم؟

**نقطة الوصول المستقلة (Standalone / Autonomous AP).** تعمل وحدها دون متحكم: يُضبط عليها كل شيء (الشبكات اللاسلكية SSIDs، والأمان، والقنوات)، وتربط كل SSID بـ VLAN، وتضع إطارات المستخدمين مباشرة على تلك الـ VLAN. لذلك يرى السويتش إطارات موسومة لعدة VLANs من منفذ الـ AP، فيجب أن يكون المنفذ **Trunk** بمعيار 802.1Q، وتكون **الشبكة الأصلية عادةً VLAN إدارة الـ AP** لأن الـ AP يرسل حركة إدارته دون وسم، وقائمة السماح تضم VLANs الشبكات اللاسلكية فقط. ويشبهها في سلوك المنفذ كثير من نقاط الوصول المُدارة سحابياً، لأنها تضع حركة المستخدمين على VLANs محلياً أيضاً.

**نقطة الوصول المعتمدة على المتحكم (Controller-based / Lightweight AP).** تتلقى إعدادها من **متحكم الشبكة اللاسلكية (WLC)**، وتبني معه نفق **CAPWAP** على UDP 5246 (التحكم) وUDP 5247 (البيانات). وهنا نميز بين وضعين:

- **الوضع المحلي (Local mode)**، وهو الافتراضي: كل حركة المستخدمين تُغلَّف داخل CAPWAP وتذهب إلى المتحكم، والمتحكم يضعها على VLANs. السويتش لا يرى من الـ AP إلا حزم IP من عنوانه هو، في VLAN واحدة. لذلك المنفذ **منفذ وصول (Access)** في VLAN نقاط الوصول.
- **وضع FlexConnect مع التبديل المحلي (Local switching)**: في الفروع البعيدة يبقى التحكم عبر النفق، لكن الـ AP يضع حركة المستخدمين على VLANs محلية بنفسه. فيعود المنفذ **Trunk** والأصلية VLAN إدارة الـ AP، كما في المستقلة.

| نوع الـ AP | وضع المنفذ | الشبكة الأصلية | ما يراه السويتش |
|---|---|---|---|
| مستقل (Autonomous) أو سحابي يبدّل محلياً | Trunk | VLAN إدارة الـ AP | إطارات موسومة لكل SSID |
| معتمد على المتحكم — Local mode | Access في VLAN الـ APs | لا ينطبق | حزم CAPWAP من عنوان الـ AP فقط |
| معتمد على المتحكم — FlexConnect local switching | Trunk | VLAN إدارة الـ AP | حزم CAPWAP + إطارات موسومة للمستخدمين |

**الطاقة PoE.** تقريباً كل نقاط الوصول المؤسسية تُغذّى من المنفذ. نقاط الوصول الحديثة (Wi-Fi 6 وWi-Fi 6E وWi-Fi 7) تحتاج غالباً PoE+ (802.3at) على الأقل، وبعضها يحتاج 802.3bt أو UPOE لتشغيل كل الراديوهات والمنافذ. وإذا حصلت على طاقة أقل فقد تعمل بقدرات منقوصة (تعطيل راديو أو تقليل عدد الهوائيات)، حسب الطراز. لذلك راجع جدول الطاقة في وثيقة الطراز، وتحقق بـ `show power inline`، واستخدم منافذ **mGig** (2.5 أو 5 جيجابت) إن كانت الـ AP تدعمها.

**قناة المنافذ وLACP.** بعض نقاط الوصول عالية الأداء لها منفذان سلكيان، ويمكن حسب الطراز والبرمجيات تجميعهما بـ LACP نحو السويتش لزيادة السعة والتكرار. الأكثر شيوعاً في هذا الهدف هو تجميع منافذ **المتحكم** نفسه (LAG) نحو السويتش، وتفاصيله في 2.2.e. وتذكّر قاعدة قديمة مهمة: متحكمات AireOS تدعم LAG ثابتاً فقط (`channel-group <n> mode on` في السويتش) ولا تتفاوض بـ LACP، أما المتحكمات الأحدث من عائلة Catalyst 9800 فتدعم أنماطاً أخرى حسب الإصدار.

**خصائص إضافية:** منفذ الـ AP في وضع الوصول يأخذ `spanning-tree portfast`؛ ومنفذ الـ Trunk نحو AP مستقل أو FlexConnect يأخذ `spanning-tree portfast trunk` (أو صيغته الأحدث `spanning-tree portfast edge trunk`) لأن الـ AP جهاز طرفي لا يرسل BPDU. ويجب أن تحصل نقاط الوصول المعتمدة على المتحكم على عنوان من DHCP في VLANها، ومعه طريقة لاكتشاف المتحكم، مثل **الخيار 43 في DHCP** أو اسم DNS `CISCO-CAPWAP-CONTROLLER` في نطاقها، إذا لم يكن المتحكم في الشبكة نفسها.

#### مثال عملي

ثلاثة منافذ على سويتش وصول: AP في الوضع المحلي، وAP في FlexConnect، وAP مستقلة. VLAN 100 للـ APs، والشبكات اللاسلكية على VLANs 10 (موظفون) و30 (ضيوف).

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

المخرجات تمثيلية؛ الطراز وفئة الطاقة ورموز القدرات (Capability) أمثلة تختلف حسب طراز الـ AP وإصدار برمجياتها. على الـ AP في الوضع المحلي يكفي أن ترى في `show mac address-table interface Gi1/0/20` عنوان MAC واحداً في VLAN 100، أما على منفذ FlexConnect فسترى عناوين المستخدمين في VLAN 10 و30 أيضاً.

```mermaid
flowchart LR
    C1["Wireless client"] -.-> APL["AP local mode"]
    APL -- "Access VLAN 100<br/>CAPWAP UDP 5246/5247" --> SW["Access switch"]
    SW -- "Trunk" --> WLC["WLC<br/>puts client traffic on VLAN 10/30"]
    C2["Wireless client"] -.-> APF["AP FlexConnect / autonomous"]
    APF -- "Trunk native 100<br/>VLAN 10,30 tagged" --> SW
```

#### الأخطاء الشائعة

- **منفذ Trunk لـ AP في الوضع المحلي** دون ضبط الأصلية على VLAN الـ APs: الـ AP يرسل دون وسم فيقع في VLAN 1 ولا يحصل على عنوان صحيح.
- **منفذ وصول لـ AP مستقلة أو FlexConnect**: الشبكة اللاسلكية الأولى تعمل والباقي لا يعمل لأن إطاراتها موسومة.
- **عدم السماح بـ VLANs المستخدمين** على الـ Trunk نحو الـ AP أو نحو المتحكم.
- **طاقة غير كافية**: الـ AP تعمل لكن براديو واحد أو بقدرات منقوصة، أو تعيد التشغيل باستمرار.
- **LACP نحو متحكم AireOS**: لا تتكون القناة لأنه يدعم الوضع الثابت فقط.
- **غياب الخيار 43 أو سجل DNS** في شبكة APs بعيدة عن المتحكم، فلا تنضم الـ AP إليه.

#### استكشاف الأعطال

1. `show cdp neighbors` أو `show lldp neighbors`: هل يرى السويتش الـ AP على المنفذ المتوقع؟
2. `show power inline <if>`: الحالة `on` والقدرة والفئة، وهل الطاقة كافية لطراز الـ AP.
3. `show interfaces <if> switchport`: الوضع (Access أو Trunk) والأصلية وقائمة السماح، ومطابقتها لوضع الـ AP.
4. `show mac address-table interface <if>`: عناوين في أي VLANs؟
5. حصول الـ AP على عنوان: `show ip dhcp binding` على خادم IOS أو سجلات خادم DHCP، ووجود `ip helper-address` على SVI الـ APs إذا كان الخادم بعيداً.
6. من جهة المتحكم: هل انضمت الـ AP؟ وإن لم تنضم فافحص الوصول إلى UDP 5246/5247 وطريقة الاكتشاف.

#### نقاط مهمة للامتحان

- AP في **الوضع المحلي (Local mode)** = منفذ **وصول**؛ حركة المستخدمين داخل نفق CAPWAP إلى المتحكم.
- AP **مستقلة** أو **FlexConnect بتبديل محلي** = منفذ **Trunk** والأصلية VLAN إدارة الـ AP.
- CAPWAP يستخدم UDP 5246 للتحكم وUDP 5247 للبيانات.
- المتحكم يتصل بالسويتش بـ Trunk، وLAG في AireOS ثابت (`mode on`) دون LACP.
- نقاط الوصول الحديثة تحتاج غالباً PoE+ أو أعلى؛ الطاقة الأقل قد تقلل قدراتها.
- الـ AP جهاز طرفي: PortFast على منفذ الوصول، و`portfast trunk` على منفذ الـ Trunk.

#### أسئلة مراجعة

1. نقلت AP من الوضع المحلي إلى FlexConnect مع تبديل محلي، فتوقف المستخدمون عن الحصول على عناوين. ما التغيير المطلوب في منفذ السويتش؟
   <details><summary>الإجابة</summary>تحويله من منفذ وصول إلى Trunk، أصليته VLAN إدارة الـ AP، ويسمح بـ VLANs الشبكات اللاسلكية، لأن الـ AP صار يضع حركة المستخدمين موسومة على تلك الـ VLANs بنفسه.</details>
2. لماذا يكفي منفذ وصول لـ AP في الوضع المحلي رغم أنها تخدم ثلاث شبكات لاسلكية على ثلاث VLANs؟
   <details><summary>الإجابة</summary>لأن الـ AP تغلّف كل حركة المستخدمين داخل CAPWAP وترسلها إلى المتحكم من عنوانها الوحيد؛ المتحكم هو الذي يضعها على الـ VLANs، فلا يرى السويتش إلا VLAN واحدة.</details>
3. AP جديدة من الجيل السادس تعمل لكن أحد راديوهاتها معطل، والسجل يشير إلى طاقة محدودة. والمنفذ من نوع 802.3af. ما الحل؟
   <details><summary>الإجابة</summary>منفذ يقدم طاقة أعلى (PoE+ أو 802.3bt/UPOE حسب متطلبات الطراز)، أو حاقن طاقة مناسب. 802.3af يقدم حتى 15.4 واط عند المنفذ فقط.</details>
4. متحكم AireOS بمنفذين إلى سويتش واحد. ما وضع `channel-group` الصحيح؟ ولماذا؟
   <details><summary>الإجابة</summary>`mode on` (ثابت)، لأن LAG في AireOS لا يتفاوض بـ LACP ولا PAgP؛ أي وضع تفاوض في السويتش لن يكوّن القناة.</details>
5. ما المنافذ التي يجب أن تمر بين شبكة نقاط الوصول والمتحكم إذا كان بينهما جدار ناري؟
   <details><summary>الإجابة</summary>UDP 5246 (تحكم CAPWAP) وUDP 5247 (بيانات CAPWAP)، إضافة إلى ما يلزم لاكتشاف المتحكم والحصول على العنوان مثل DHCP وDNS.</details>

#### اللابات وبنك الأسئلة

- [لاب 11-01: WLC-based WLAN with WPA2/WPA3-PSK and an 802.1X enterprise SSID](../../../ccna/11-wireless-networking/labs/ccna-lab-11-01-wlc-wlan-wpa2-wpa3/README.md) — المستوى الأساسي.
- [لاب 11-02: Campus WLC Integration - LAG, DHCP Relay, AP Groups, Guest Isolation and a FlexConnect Branch](../../../ccna/11-wireless-networking/labs/ccna-lab-11-02-campus-wlc-integration/README.md) — المستوى المتوسط.
- [لاب 11-03: Wireless Troubleshooting - AP Join, VLAN Mapping, RADIUS/802.1X and Guest Isolation Faults](../../../ccna/11-wireless-networking/labs/ccna-lab-11-03-wireless-troubleshooting/README.md) — المستوى المتقدم.
- لا يوجد بنك أسئلة خاص بالإصدار 2.0 بعد؛ استخدم بنوك الإصدار 1.1: [2.7 توصيلات مكونات الشبكة اللاسلكية](../../../questions/ccna-200-301-v1.1/2.7.yaml) و[2.6 المعماريات وأوضاع الـ AP](../../../questions/ccna-200-301-v1.1/2.6.yaml).
- [وحدة CCNA 11: Wireless Networking](../../../ccna/11-wireless-networking/README.md).
- أقسام مرتبطة في كتاب الإصدار 1.1: [2.6 معماريات Cisco اللاسلكية وأوضاع الـ AP](../ccna-200-301-v1.1/02-network-access.md#topic-2.6)، و[2.7 التوصيلات الفيزيائية لمكونات الشبكة اللاسلكية](../ccna-200-301-v1.1/02-network-access.md#topic-2.7)، و[1.1.d نقاط الوصول](../ccna-200-301-v1.1/01-network-fundamentals.md#topic-1.1.d).

<a id="topic-2.2.c"></a>
### 2.2.c — منفذ هاتف الصوت عبر IP (Voice over IP phone)

#### الشرح

هاتف الصوت عبر IP (VoIP phone) حالة خاصة بين الأجهزة الطرفية، لأنه يجمع في منفذ واحد ثلاث خصائص من الخصائص الأربع في نص الهدف 2.2: **VLANان** على المنفذ نفسه، و**طاقة PoE** تشغّل الهاتف، و**بروتوكول اكتشاف** يخبره بإعداداته. أما قناة المنافذ وLACP فلا تنطبق على الهاتف لأن له منفذاً علوياً واحداً، وهذا بحد ذاته معلومة يُختبر فيها الفهم.

**لماذا VLANان؟** داخل الهاتف سويتش صغير بثلاثة منافذ: منفذ نحو سويتش الشبكة، ومنفذ للحاسوب المتصل خلف الهاتف (PC port)، ومنفذ داخلي للهاتف نفسه. فيحمل الكابل الواحد نوعين من الحركة:

- **حركة الحاسوب** تمر **دون وسم** في **VLAN البيانات**: `switchport access vlan 10`.
- **حركة الهاتف** تمر **موسومة بـ 802.1Q** في **VLAN الصوت**: `switchport voice vlan 110`. ويضع الهاتف في حقل الأولوية من الوسم قيمة **CoS 5**، وفي رأس IP قيمة **DSCP EF (46)** لحزم الصوت، وقيمة CS3 عادةً لحزم الإشارة (Signaling).

فصل الصوت في VLAN خاصة يسهّل إعطاءه أولوية، ويحميه من بث شبكة البيانات، ويسمح بنطاق عناوين وخادم DHCP وخيارات خاصة بالهواتف (مثل عنوان خادم الاتصال). ورغم وجود وسم، يبقى المنفذ في نظر IOS **منفذ وصول بـ VLAN صوت** (يُسمى أحياناً Multi-VLAN access port) وليس Trunk، فلا يظهر في `show interfaces trunk`.

**كيف يعرف الهاتف رقم VLAN الصوت؟** يرسله السويتش في رسائل **CDP** إلى هواتف Cisco، أو في رسائل **LLDP-MED** (امتداد LLDP لأجهزة الوسائط) إلى هواتف الشركات الأخرى، ضمن معلومات **سياسة الشبكة (Network Policy)** التي تحمل رقم VLAN وقيم الأولوية. يبدأ الهاتف بلا وسم، يتعلم الرقم، ثم يطلب عنوان DHCP من جديد داخل VLAN الصوت. وتذكّر أن LLDP متوقف افتراضياً في IOS، فيجب `lldp run` إذا كانت الهواتف تعتمد عليه، وأن تعطيل CDP على منفذ هاتف Cisco يحرمه من معرفة VLAN الصوت.

**صيغ أخرى لأمر `switchport voice vlan`:**

| الصيغة | معناها |
|---|---|
| `switchport voice vlan <id>` | الهاتف يرسل موسوماً في VLAN الصوت المحددة (الشائع) |
| `switchport voice vlan dot1p` | الهاتف يضع وسماً رقم VLAN فيه 0 مع قيمة الأولوية، فتُحمل حركته في VLAN البيانات مع الحفاظ على CoS |
| `switchport voice vlan untagged` | الهاتف يرسل دون وسم |
| `switchport voice vlan none` | لا يُرسل إلى الهاتف أي توجيه بشأن الـ VLAN (الافتراضي) |

**الطاقة PoE.** أغلب الهواتف المكتبية تحتاج طاقة 802.3af (فئة 1 إلى 3)، وبعض الهواتف الكبيرة ذات الشاشات أو وحدات المفاتيح الإضافية (Key expansion modules) تحتاج أكثر، وقد يتفاوض الهاتف على قيمة أدق عبر CDP أو LLDP بعد التشغيل. الهاتف الذي يعيد التشغيل حين تُوصل به وحدة إضافية علامة على نقص الطاقة.

**الأولوية والثقة (Trust).** حذف الإصدار 2.0 هدف جودة الخدمة المستقل، لكن يبقى أن يعرف المهندس أن علامات الهاتف تُحترم فقط إذا كان المنفذ يثق بها. سلوك الثقة الافتراضي يختلف حسب المنصة: سويتشات Catalyst 9000 تحترم العلامات الواردة افتراضياً (ومنها علامات الحاسوب خلف الهاتف، ما لم تُطبَّق سياسة دخول تعيد وسمها)، أما المنصات القديمة التي فُعّل فيها `mls qos` فتمسحها ما لم يُضبط المنفذ للثقة. والأمر `mls qos trust device cisco-phone` (أو `auto qos voip cisco-phone`) على تلك المنصات يجعل الثقة مشروطة بوجود هاتف Cisco يكتشفه السويتش عبر CDP، فلا يستفيد حاسوب موصول مباشرة بالمنفذ من الثقة.

**خصائص المنفذ الأخرى:** `spanning-tree portfast` (وفي بعض المنصات يُفعَّل تلقائياً مع `switchport voice vlan`)، و`spanning-tree bpduguard enable`، و`switchport port-security maximum 2` أو 3 إذا فُعل أمن المنافذ، لأن على المنفذ عنوانين على الأقل: عنوان الهاتف في VLAN الصوت وعنوان الحاسوب في VLAN البيانات.

#### مثال عملي

شبكة الصوت VLAN 110 `10.110.0.0/24`، والبيانات VLAN 10. المنفذ `Gi1/0/5` عليه هاتف وخلفه حاسوب.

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

المخرجات تمثيلية مختصرة؛ يظهر النوع `STATIC` لأن أمن المنافذ يثبّت العناوين المؤمّنة، وقد يظهر `DYNAMIC` على منفذ دونه. عنوان الحاسوب في VLAN 10 وعنوان الهاتف في VLAN 110 على المنفذ نفسه، وهذا هو الدليل على أن الهاتف تعلّم VLAN الصوت ويرسل موسوماً. ثم تحقق من جهة الاكتشاف:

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
- **تعطيل CDP دون تفعيل LLDP** على منافذ الهواتف، فيبقى الهاتف في VLAN البيانات.
- **`port-security maximum 1`** على منفذ هاتف وحاسوب، فيُغلق المنفذ عند أول اتصال للحاسوب.
- **تحويل المنفذ إلى Trunk** «ليحمل VLANين»، وهو غير لازم ويفتح المنفذ لكل VLANs.
- **غياب VLAN الصوت عن قائمة السماح** في الـ Trunks العلوية، أو غياب `ip helper-address` على SVI الصوت.
- **نقص ميزانية PoE** بعد إضافة هواتف بوحدات مفاتيح إضافية.

#### استكشاف الأعطال

1. `show interfaces <if> switchport`: `Access Mode VLAN` و`Voice VLAN` صحيحان؟
2. `show cdp neighbors <if> detail` أو `show lldp neighbors <if> detail`: هل يُرى الهاتف؟ وهل البروتوكول المناسب مفعل؟
3. `show mac address-table interface <if>`: عنوان الهاتف في VLAN الصوت؟ إن ظهر في VLAN البيانات فالهاتف لم يتعلم VLAN الصوت.
4. `show power inline <if>`: الحالة والاستهلاك.
5. `show port-security interface <if>` و`show interfaces status err-disabled`: هل أُغلق المنفذ بسبب عدد العناوين؟
6. `show interfaces trunk` على الوصلات العلوية و`show ip interface brief | include Vlan110`: VLAN الصوت مسموح بها وبوابتها تعمل.

#### نقاط مهمة للامتحان

- منفذ الهاتف منفذ **وصول** بـ **VLAN بيانات غير موسومة** و**VLAN صوت موسومة**؛ لا حاجة إلى Trunk.
- الهاتف يتعلم VLAN الصوت من **CDP** أو **LLDP-MED**؛ وLLDP يحتاج `lldp run` في IOS.
- علامات الصوت المعتادة: **CoS 5** و**DSCP EF (46)**.
- مع أمن المنافذ اسمح بعنوانين على الأقل (غالباً 2 أو 3).
- Port channel وLACP لا تنطبق على الهاتف، أما PoE فأساسية له.

#### أسئلة مراجعة

1. هاتف من شركة غير Cisco يحصل على عنوان من شبكة البيانات بدلاً من شبكة الصوت، والمنفذ مضبوط بـ `switchport voice vlan 110`. ما السبب الأرجح؟
   <details><summary>الإجابة</summary>LLDP غير مفعل (أو لا يرسل LLDP-MED)، والهاتف لا يفهم CDP، فلا يعرف رقم VLAN الصوت فيرسل دون وسم في VLAN البيانات. الحل `lldp run` والتأكد من إرسال سياسة الشبكة.</details>
2. لماذا لا يظهر منفذ الهاتف في `show interfaces trunk` رغم أن عليه حركة موسومة؟
   <details><summary>الإجابة</summary>لأن IOS يعامله كمنفذ وصول له VLAN صوت إضافية، وليس منفذ Trunk. يظهر في `show interfaces switchport` بوضع `static access` مع سطر `Voice VLAN`.</details>
3. فُعّل `switchport port-security` بالقيمة الافتراضية على منفذ هاتف وحاسوب. ماذا يحدث؟
   <details><summary>الإجابة</summary>الحد الافتراضي عنوان واحد، فحين يظهر العنوان الثاني تقع مخالفة، والإجراء الافتراضي `shutdown` يضع المنفذ في `err-disabled` فيتوقف الهاتف والحاسوب معاً.</details>
4. ما قيمة CoS التي يضعها الهاتف عادةً على حركة الصوت، وأين توجد في الإطار؟
   <details><summary>الإجابة</summary>CoS 5، في حقل PCP المكون من ثلاث بتات داخل وسم 802.1Q. لذلك لا توجد قيمة CoS في إطار غير موسوم.</details>
5. يعيد الهاتف التشغيل كلما وُصلت به وحدة مفاتيح إضافية. ماذا تفحص على السويتش؟
   <details><summary>الإجابة</summary>`show power inline` للمنفذ والميزانية: الأرجح أن الطاقة المخصصة لا تكفي الهاتف مع الوحدة، أو أن الميزانية الكلية نفدت.</details>

#### اللابات وبنك الأسئلة

- [لاب 06-02: VTP Domains, Voice VLAN and a Dedicated Management VLAN](../../../ccna/06-vlans-and-trunking/labs/ccna-lab-06-02-vtp-voice-management-vlan/README.md) — المستوى المتوسط.
- لا يوجد في المستودع بعد لاب أساسي ولا متقدم مخصص لمنافذ الهواتف في الإصدار 2.0؛ أقرب تدريب أساسي على منافذ الوصول هو [لاب 06-01: VLANs, Access Ports and 802.1Q Trunking](../../../ccna/06-vlans-and-trunking/labs/ccna-lab-06-01-vlans-trunking/README.md).
- لا يوجد بنك أسئلة خاص بالإصدار 2.0 بعد؛ استخدم [بنك أسئلة الموضوع 2.1.a في الإصدار 1.1](../../../questions/ccna-200-301-v1.1/2.1.a.yaml) (منافذ البيانات والصوت) و[بنك 2.3](../../../questions/ccna-200-301-v1.1/2.3.yaml) (CDP وLLDP).
- [وحدة CCNA 06: VLANs and Trunking](../../../ccna/06-vlans-and-trunking/README.md).
- أقسام مرتبطة في كتاب الإصدار 1.1: [2.1.a منافذ الوصول للبيانات والصوت](../ccna-200-301-v1.1/02-network-access.md#topic-2.1.a)، و[1.1.h PoE](../ccna-200-301-v1.1/01-network-fundamentals.md#topic-1.1.h)، و[4.7 جودة الخدمة](../ccna-200-301-v1.1/04-ip-services.md#topic-4.7).

<a id="topic-2.2.d"></a>
### 2.2.d — منافذ المضيفات الافتراضية (Virtualized hosts)

#### الشرح

هذا موضوع **جديد** في الإصدار 2.0. المضيف الافتراضي (Virtualized host) خادم فيزيائي يشغّل **مشرفاً افتراضياً (Hypervisor)** مثل VMware ESXi أو Microsoft Hyper-V أو KVM على Linux، وفوقه عشرات الأجهزة الافتراضية (VMs) أو الحاويات (Containers) في شبكات مختلفة. شرح المشرف الافتراضي والأجهزة الافتراضية نفسها في الهدف 1.2؛ أما هنا فالسؤال: **كيف تضبط منفذ السويتش الفيزيائي الذي يتصل به هذا الخادم؟** وخصائص الهدف 2.2 الأربع كلها حاضرة بقوة هنا، عدا PoE.

**السويتش الافتراضي (Virtual switch).** داخل المضيف سويتش برمجي يربط بطاقات الأجهزة الافتراضية ببطاقات الخادم الفيزيائية التي تُسمى **الوصلات الصاعدة (Uplinks)**. أمثلته: vSphere Standard Switch (vSS) وvSphere Distributed Switch (vDS) في VMware، وHyper-V Virtual Switch، وLinux bridge أو Open vSwitch في KVM. يتعلم هذا السويتش عناوين MAC للأجهزة الافتراضية ويبدّل بينها داخلياً، ويرسل ما يخرج عبر الوصلات الصاعدة إلى سويتشك. ومعظم السويتشات الافتراضية **لا تشارك في STP ولا ترسل BPDU**، وتمنع الحلقات بطريقتها الخاصة (فلا تمرر إطاراً دخل من وصلة صاعدة إلى وصلة صاعدة أخرى).

**1. الـ VLAN — أين يوضع الوسم؟** ثلاثة نماذج:

| النموذج | من يضع الوسم | منفذ السويتش الفيزيائي |
|---|---|---|
| وسم في السويتش الافتراضي (VST — Virtual Switch Tagging)، وهو الشائع | السويتش الافتراضي حسب مجموعة المنافذ (Port group) التي ينتمي إليها كل جهاز | **Trunk** يسمح بـ VLANs الأجهزة الافتراضية وشبكات إدارة المضيف |
| وسم في السويتش الخارجي (EST — External Switch Tagging) | لا أحد داخل المضيف | **منفذ وصول** في VLAN واحدة؛ كل الأجهزة على هذا المنفذ في الشبكة نفسها |
| وسم داخل الجهاز الافتراضي (VGT — Virtual Guest Tagging) | نظام الجهاز الافتراضي نفسه (مثل جهاز توجيه أو جدار ناري افتراضي) | **Trunk**، ويمرر السويتش الافتراضي الإطارات الموسومة دون تعديل |

النموذج الأول هو المعتاد: Trunk بقائمة سماح **محددة** بالـ VLANs التي يحتاجها المضيف فقط (أجهزة افتراضية، وإدارة المضيف، والترحيل الحي مثل vMotion، والتخزين الشبكي)، وشبكة أصلية غير مستخدمة أو شبكة إدارة المضيف إذا صُمم هكذا. ويجب أن يكون **رقم VLAN في مجموعة المنافذ على المضيف** مطابقاً لرقم مسموح به على الـ Trunk، وهذا أكثر أسباب «الجهاز الافتراضي الجديد لا يصل إلى الشبكة».

**2. قناة المنافذ وLACP — يجب أن تتطابق سياسة التجميع على المضيف مع إعداد السويتش.** للمضيف عادةً وصلتان صاعدتان أو أكثر، ويسمى توزيعهما **تجميع البطاقات (NIC teaming)**. القاعدة الأهم في هذا الموضوع:

- **سياسات مستقلة عن السويتش (Switch-independent)**: مثل «التوجيه حسب المنفذ الافتراضي الأصلي» (Route based on originating virtual port) في VMware، وهي الافتراضية، وSwitch Embedded Teaming (SET) في Hyper-V. يثبّت المضيف كل جهاز افتراضي على وصلة واحدة، فيظهر عنوان MAC الجهاز على منفذ واحد فقط. هنا **يجب ألا تضبط EtherChannel** على السويتش؛ يكفي منفذا Trunk مستقلان بالإعداد نفسه.
- **سياسات تعتمد على السويتش (Switch-dependent)**: «التوجيه حسب تجزئة IP» (Route based on IP hash) في vSS تحتاج **EtherChannel ثابتاً** (`mode on`) لأن vSS لا يدعم LACP، أما **vDS** فيدعم LACP بإنشاء مجموعة تجميع (LAG). وفي Linux يقابل ذلك وضع الربط **802.3ad** (mode 4) في bonding، وهو LACP.

الخلط بين الاثنين يسبب أعطالاً متقطعة يصعب تتبعها. إذا وزّع المضيف حركة الجهاز الافتراضي الواحد على الوصلتين (تجزئة IP) والسويتش يرى منفذين مستقلين، ظهر **تذبذب عناوين MAC (MAC flapping)**: السويتش يرى عنوان الجهاز يقفز بين المنفذين، فتظهر رسائل تنقّل العنوان وتضيع حزم. وإذا كانت القناة على السويتش والمضيف يعمل بسياسة مستقلة، اختلف الطرفان على الوصلة التي يجب أن تصل عليها حركة كل جهاز، فيحدث فقد متقطع. وإذا كانت قناة LACP في السويتش والمضيف لا يتفاوض، عملت المنافذ منفردة `(I)` أو عُلّقت حسب المنصة.

**3. STP وPortFast.** المضيف جهاز طرفي لا يرسل BPDU، فاجعل المنفذ **حافة (Edge)** كي ينتقل إلى الإرسال فوراً بعد إعادة تشغيل الخادم: `spanning-tree portfast trunk` في الإصدارات الأقدم، أو `spanning-tree portfast edge trunk` في IOS XE الحديث. وأضف **BPDU guard** ليُغلق المنفذ إذا ظهر عليه BPDU (مثلاً جهاز افتراضي يعمل جسراً بين بطاقتين).

**4. خصائص أخرى:** الأجهزة الافتراضية تتنقل بين المضيفات (vMotion أو Live Migration)، فيرسل المضيف الجديد عادةً إطارات إعلام (مثل RARP أو ARP غير مطلوب) ليُحدّث السويتش جدول MAC فوراً؛ لذلك **لا تفعّل أمن المنافذ بحد منخفض** على منافذ المضيفات، فعلى المنفذ الواحد عشرات العناوين المتغيرة. وشبكات التخزين والترحيل كثيراً ما تستخدم **الإطارات الضخمة (Jumbo frames)**، فيجب أن يُضبط MTU متطابقاً في المضيف والسويتش (على Catalyst بأمر MTU على مستوى النظام، حتى 9198 بايتاً على كثير من منصات Catalyst 9000 حسب المنصة). أما **PoE** فلا ينطبق على الخوادم، فأوقفه بـ `power inline never` إن كانت المنافذ تدعمه.

#### مثال عملي

مضيف ESXi اسمه ESX01 ببطاقتين 10 جيجابت إلى سويتش واحد (أو إلى عضوين في حزمة سويتشات). الشبكات: 10 و20 لأجهزة افتراضية، و98 لإدارة المضيف، و97 لـ vMotion.

**الحالة أ — vSS بالسياسة الافتراضية (مستقلة عن السويتش): منفذان مستقلان، دون EtherChannel.**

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

**الحالة ب — vDS بمجموعة LAG تعمل بـ LACP: قناة LACP على السويتش.**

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

المخرجات تمثيلية؛ صيغة `portfast edge trunk` لـ IOS XE، وفي الإصدارات الأقدم `spanning-tree portfast trunk`. في الحالة أ يظهر كل جهاز افتراضي على منفذ واحد ثابت، وهذا هو السلوك الصحيح لسياسة المنفذ الأصلي.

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

- **EtherChannel على السويتش مع سياسة مستقلة على المضيف** (أو العكس): تذبذب MAC وفقد متقطع.
- **LACP مع vSS**: لا يتفاوض؛ LACP في VMware يحتاج vDS.
- **رقم VLAN في مجموعة المنافذ غير موجود في قائمة السماح** على الـ Trunk.
- **منفذ وصول لمضيف يحتاج عدة VLANs**: تعمل شبكة واحدة فقط.
- **أمن المنافذ بحد صغير** على منفذ مضيف، فيُغلق عند ترحيل الأجهزة.
- **نسيان PortFast**: بعد إعادة تشغيل المضيف تتأخر الشبكة، وقد تفشل خدمات تعتمد على الاتصال المبكر.
- **عدم تطابق MTU** في شبكة التخزين: اتصال يعمل بحزم صغيرة ويفشل في نقل البيانات الكبيرة.

#### استكشاف الأعطال

1. `show interfaces <if> switchport` و`show interfaces trunk`: الوضع والأصلية وقائمة السماح.
2. `show mac address-table address <vm-mac>`: على أي منفذ وأي VLAN يظهر الجهاز الافتراضي؟ وهل يتنقل؟
3. `show logging | include MACFLAP`: رسائل تذبذب العنوان بين منفذين (`%SW_MATM-4-MACFLAP_NOTIF`، وقد تحتاج بعض المنصات تفعيل إشعارات تنقل العناوين)، وهي علامة عدم تطابق سياسة التجميع.
4. `show etherchannel summary` و`show lacp neighbor`: إن وُجدت قناة، هل المضيف يتفاوض؟
5. على المضيف: رقم VLAN في مجموعة المنافذ، وسياسة التجميع، وحالة كل وصلة صاعدة.
6. ping بحجم كبير مع منع التجزئة من جهاز في الشبكة نفسها لاختبار الإطارات الضخمة.

#### نقاط مهمة للامتحان

- منفذ المضيف الافتراضي غالباً **Trunk 802.1Q** بقائمة سماح محددة، لأن السويتش الافتراضي يضع الوسم (VST).
- **سياسة التجميع على المضيف يجب أن تطابق السويتش**: مستقلة = منافذ مستقلة دون EtherChannel؛ تجزئة IP = EtherChannel ثابت؛ LACP = vDS أو bonding 802.3ad.
- المضيف جهاز طرفي: `spanning-tree portfast trunk` (أو `portfast edge trunk`) مع BPDU guard.
- السويتشات الافتراضية لا تشارك في STP عادةً.
- عدم التطابق يظهر كتذبذب MAC في السجلات.

#### أسئلة مراجعة

1. مضيف ESXi على vSS بالسياسة الافتراضية، وزميلك جمع منفذيه في `channel-group 5 mode on`. ما العرض المتوقع؟
   <details><summary>الإجابة</summary>اتصال غير مستقر وفقد متقطع للحركة، لأن الطرفين لا يتفقان: السويتش يعامل المنفذين وصلة منطقية واحدة ويوزع الحركة عليهما بالتجزئة، بينما المضيف يعامل كل وصلة مستقلة ويثبّت كل جهاز افتراضي على واحدة منهما. الحل أن يتطابق الطرفان: إلغاء القناة مع بقاء السياسة الافتراضية، أو تغيير سياسة المضيف إلى تجزئة IP مع قناة `mode on`.</details>
2. تريد LACP بين مضيف VMware وسويتش Catalyst. ما الشرط على المضيف؟
   <details><summary>الإجابة</summary>أن يستخدم vSphere Distributed Switch مع مجموعة LAG بوضع LACP؛ الـ Standard vSwitch لا يدعم LACP.</details>
3. جهاز افتراضي جديد في مجموعة منافذ VLAN 30 لا يصل إلى بوابته، وكل الأجهزة الأخرى تعمل. ما أول ما تفحصه في السويتش؟
   <details><summary>الإجابة</summary>قائمة السماح على Trunk المضيف (`show interfaces trunk`)، فالأرجح أن VLAN 30 غير مسموح بها أو غير موجودة على السويتش.</details>
4. لماذا لا يُستحسن `switchport port-security maximum 2` على منفذ مضيف افتراضي؟
   <details><summary>الإجابة</summary>لأن عشرات الأجهزة الافتراضية تظهر بعناوينها على المنفذ نفسه، وتتغير مع الترحيل الحي، فيتجاوز العدد الحد فوراً ويُغلق المنفذ.</details>
5. لماذا تضع `spanning-tree portfast edge trunk` على منفذ Trunk هنا رغم أن PortFast لا يوضع عادةً على Trunks؟
   <details><summary>الإجابة</summary>لأن الطرف الآخر جهاز طرفي (مضيف) لا يشارك في STP، فلا خطر حلقة من جهته، والتأخير حتى الإرسال يضر بالخدمات بعد كل إعادة تشغيل. الـ Trunks بين السويتشات هي الممنوعة من PortFast.</details>

#### اللابات وبنك الأسئلة

- [لاب 01-07: Spine-Leaf Pod with Containerized Workloads, a SOHO Teleworker and a Cloud VPC](../../../ccna/01-network-fundamentals/labs/ccna-lab-01-07-spine-leaf-containers-hybrid-cloud/README.md) — المستوى المتوسط.
- [لاب 01-08: Enterprise Architecture Troubleshooting - Twelve Tickets across Campus, Edge, Fabric, Virtual Hosts, SOHO and Cloud](../../../ccna/01-network-fundamentals/labs/ccna-lab-01-08-architecture-ticket-set/README.md) — المستوى المتقدم.
- لا يوجد في المستودع بعد لاب أساسي مخصص لمنفذ المضيف الافتراضي؛ أقرب تدريب على قنوات LACP من الصفر هو [لاب 08-04: First LACP Bundles - Layer 2 Trunk and Layer 3 Routed EtherChannel from Scratch](../../../ccna/08-stp-and-etherchannel/labs/ccna-lab-08-04-first-lacp-bundles/README.md) (المستوى الأساسي)، وتحقيق تذبذب MAC في [لاب 03-03: Err-Disabled Ports, Violation Handling and MAC Flapping Investigation](../../../ccna/03-ethernet-and-switching/labs/ccna-lab-03-03-errdisable-mac-flapping/README.md) (المستوى المتقدم).
- لا يوجد بنك أسئلة خاص بالإصدار 2.0 بعد؛ الأقرب [بنك أسئلة الموضوع 1.12 في الإصدار 1.1](../../../questions/ccna-200-301-v1.1/1.12.yaml) (أساسيات الافتراضية).
- [وحدة CCNA 06: VLANs and Trunking](../../../ccna/06-vlans-and-trunking/README.md) و[وحدة CCNA 01: Network Fundamentals](../../../ccna/01-network-fundamentals/README.md) (المشرف الافتراضي والحاويات).
- أقسام مرتبطة: [1.12 أساسيات الافتراضية في كتاب الإصدار 1.1](../ccna-200-301-v1.1/01-network-fundamentals.md#topic-1.12)، و[2.1.c التحويل الافتراضي في كتاب ENCOR](../encor-350-401-v1.2/02-virtualization.md#topic-2.1.c).

<a id="topic-2.2.e"></a>
### 2.2.e — منافذ أجهزة الشبكة المتخصصة (Network appliances)

#### الشرح

هذا موضوع **جديد** في الإصدار 2.0. **جهاز الشبكة المتخصص (Network appliance)** جهاز مخصص لوظيفة شبكية يتصل بالسويتش كما يتصل الجهاز الطرفي، لكنه يحمل عادةً حركة شبكات كثيرة وحركة حرجة: **الجدار الناري** (Firewall/NGFW)، و**موازن الحمل** (Load balancer أو ADC)، و**متحكم الشبكة اللاسلكية** (WLC)، و**مستشعر كشف التسلل أو مراقبة الشبكة** (IDS/NDR sensor)، و**أجهزة تحسين الشبكة الواسعة** وأجهزة التحكم في الوصول وغيرها. والهدف 2.2 يطلب أن تختار لمنفذها خصائص **VLAN** و**PoE** و**Port channel** و**LACP** المناسبة. الفرق عن الأجهزة الطرفية البسيطة ثلاثة أمور: الجهاز غالباً يحتاج **عدة VLANs**، ويحتاج **سعة وتكراراً** فيُجمع بـ LACP، ويعمل غالباً **زوجاً للتوافر العالي** (High availability pair).

**1. الـ VLAN — Trunk أم منافذ وصول؟**

- **Trunk مع واجهات فرعية على الجهاز:** الجدار الناري في الوضع الموجّه (Routed mode) يأخذ Trunk واحداً (أو قناة واحدة) يحمل VLANs كل المناطق الأمنية الداخلية (مستخدمون، خوادم، ضيوف)، ويُنشئ لكل VLAN واجهة فرعية تكون بوابة تلك الشبكة ومنطقة أمنية. التصميم مرن ويوفر المنافذ.
- **منفذ وصول لكل منطقة:** بعض التصاميم تفضل منفذاً فيزيائياً لكل منطقة، خاصة للمنطقة الخارجية (Outside) نحو مزود الإنترنت، لفصل فيزيائي واضح.
- **WLC:** Trunk يحمل VLAN الإدارة وكل VLANs المستخدمين اللاسلكيين.
- **موازن الحمل:** في تصميم الذراع الواحدة (One-arm) يكفيه Trunk أو منفذ واحد، وفي تصميم الذراعين (Two-arm) يحتاج شبكتين، غالباً على Trunk.
- **مستشعر سلبي (IDS/NDR):** لا يحتاج VLAN بالمعنى المعتاد؛ منفذه **وجهة نسخ للمنافذ (SPAN destination)** يتلقى نسخة من حركة منافذ أو VLANs أخرى، ولا يرسل إلى الشبكة من هذا المنفذ.

**2. قناة المنافذ وLACP.** أغلب الجدران النارية وموازنات الحمل والمتحكمات الحديثة تدعم تجميع المنافذ، وأغلبها يدعم **LACP** (تسميها بعض الشركات «Aggregate interface» أو «802.3ad» أو «EtherChannel»)، وبعضها يدعم الوضع الثابت فقط، مثل متحكمات AireOS القديمة. اضبط القناة على السويتش بالوضع المطابق، وضع إعدادات الـ Trunk على `Port-channel`. وللتكرار الحقيقي وزّع أعضاء القناة على **عضوين في حزمة سويتشات** (Cross-stack EtherChannel) أو على سويتشين يعملان جهازاً منطقياً واحداً، فلا يقطع تعطل سويتش واحد الجهاز.

**3. زوج التوافر العالي.** في زوج نشط/احتياطي (Active/Standby)، يتصل كل جهاز بواجهات البيانات نفسها في الـ VLANs نفسها، وبينهما **وصلة مراقبة وتزامن** (Failover/HA link) تُخصَّص لها VLAN معزولة أو كابل مباشر. عند الانتقال يستلم الجهاز الاحتياطي عناوين IP (وغالباً عناوين MAC الافتراضية) ويرسل **ARP غير مطلوب (Gratuitous ARP)** فيُحدّث السويتش جدول MAC، فتنتقل الحركة إليه. لذلك يجب أن تكون كل VLANs البيانات **مسموحاً بها على منافذ الجهازين كليهما**، وإلا ينجح الانتقال على الجهاز ويفشل على الشبكة.

**4. STP.** الجهاز في الوضع الموجّه لا يشارك في STP، فاجعل منفذه حافة: `spanning-tree portfast trunk` أو `spanning-tree portfast edge trunk` حسب الإصدار، ليعود إلى الإرسال فوراً بعد الانتقال أو إعادة التشغيل. لكن انتبه: بعض الجدران النارية في **الوضع الشفاف (Transparent mode)** تعمل كجسر وقد تمرر BPDU بين واجهتيها حسب الطراز والإعداد؛ حينها يجب أن يعرف المصمم كيف يتعامل STP مع الجهاز قبل تفعيل BPDU guard.

**5. PoE وخصائص أخرى.** معظم هذه الأجهزة لها مزودات طاقة خاصة، فلا تحتاج PoE، والأفضل `power inline never` على منافذها. ولا يُستحسن أمن المنافذ على منافذ الأجهزة ذات العناوين الافتراضية المتنقلة. ويُكتب وصف دقيق (`description`) يذكر اسم الجهاز ومنفذه ودوره، لأن هذه المنافذ أكثر ما يُراجع عند الأعطال.

| الجهاز | وضع المنفذ المعتاد | التجميع | STP |
|---|---|---|---|
| جدار ناري موجّه بواجهات فرعية | Trunk بقائمة سماح محددة | LACP غالباً | Edge trunk + BPDU guard |
| زوج جدار ناري نشط/احتياطي | Trunk متطابق على الجهازين + VLAN مستقلة لوصلة المراقبة | LACP لكل جهاز | Edge trunk |
| WLC | Trunk (إدارة + VLANs المستخدمين) | LAG: ثابت في AireOS، وحسب الإصدار في 9800 | Edge trunk |
| موازن حمل One-arm | Trunk أو منفذ وصول | LACP اختياري | Edge |
| مستشعر IDS سلبي | وجهة SPAN | لا | لا ينطبق |

#### مثال عملي

زوج جدار ناري FW-A وFW-B (نشط/احتياطي) يتصل كل منهما بقناة LACP من منفذين موزعين على عضوين في حزمة السويتشات CORE-STK، ويحمل الـ Trunk الـ VLANs 10 و20 و30. وصلة المراقبة على VLAN 900 بمنفذ وصول لكل جهاز. وأخيراً مستشعر IDS يتلقى نسخة من حركة قناة FW-A.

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

المخرجات تمثيلية مختصرة. لاحظ أن أعضاء كل قناة على العضوين 1 و2 في الحزمة، فتعطل سويتش واحد لا يقطع أياً من الجهازين. وأن القائمة المسموح بها على Po21 وPo22 متطابقة. وأن منفذ وجهة SPAN لا يُستخدم لأي حركة أخرى.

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

- **قائمة سماح مختلفة** على منافذ الجهاز النشط والاحتياطي، فينجح الانتقال وتنقطع شبكة معينة.
- **وضع تجميع غير متطابق**: LACP على السويتش وجهاز يدعم الثابت فقط، أو العكس.
- **توزيع القناة على سويتشين مستقلين** لا يعملان جهازاً منطقياً واحداً، فلا تتكون القناة.
- **وضع وصلة المراقبة في VLAN مشتركة** مع حركة أخرى أو تمريرها على مسار غير موثوق، فيظن كل جهاز أن الآخر تعطل فيصبح الاثنان نشطين (Split brain).
- **غياب PortFast**، فيتأخر رجوع منفذ الجهاز إلى الإرسال نحو 30 ثانية بعد كل إعادة تشغيل له أو تذبذب في وصلته، فيطول انقطاع الانتقال.
- **استخدام منفذ وجهة SPAN لحركة عادية**: المنفذ في هذا الدور لا يعمل منفذَ وصول طبيعياً.

#### استكشاف الأعطال

1. `show etherchannel summary` و`show lacp neighbor`: هل الجهاز يتفاوض؟ وهل الأعضاء `(P)`؟
2. `show interfaces trunk`: قارن القوائم والأصلية بين منافذ الجهازين في الزوج.
3. `show mac address-table address <vMAC>` بعد الانتقال: هل انتقل عنوان MAC إلى قناة الجهاز الجديد؟
4. `show logging`: رسائل انتقال MAC، أو تعليق أعضاء القناة، أو تعطل منافذ.
5. `show spanning-tree interface <if> portfast` أو `detail`: هل المنفذ حافة؟
6. `show monitor session all`: المصدر والوجهة لمستشعر IDS، والتأكد من الاتجاه `both` إن لزم.
7. من الجهاز نفسه: حالة الزوج، وحالة كل واجهة، وهل تصله إطارات وصلة المراقبة.

#### نقاط مهمة للامتحان

- الجدار الناري الموجّه يأخذ عادةً **Trunk** يحمل VLANs المناطق، مع **واجهة فرعية** لكل VLAN على الجهاز.
- التجميع نحو الأجهزة بـ **LACP** في الغالب، مع **وضع مطابق** لما يدعمه الجهاز (بعضها ثابت فقط).
- للتكرار: وزّع أعضاء القناة على عضوين في حزمة أو على زوج سويتشات منطقي واحد.
- زوج HA: الـ VLANs نفسها على منافذ الجهازين، ووصلة مراقبة معزولة، وARP غير مطلوب عند الانتقال.
- المستشعر السلبي يتصل بمنفذ **وجهة SPAN**: `monitor session <n> source ...` و`destination ...`.
- PoE غير مطلوب لهذه الأجهزة عادةً.

#### أسئلة مراجعة

1. جدار ناري في الوضع الموجّه يحمي أربع شبكات داخلية، وله منفذان فقط. كيف تصمم توصيله بالسويتش؟
   <details><summary>الإجابة</summary>تجمع المنفذين في قناة LACP (`channel-group <n> mode active`)، وتجعل `Port-channel` منفذ Trunk يحمل VLANs الشبكات الأربع فقط، وعلى الجدار الناري واجهة فرعية لكل VLAN تكون بوابتها. يمكن بدلاً من ذلك تخصيص منفذ للمنطقة الخارجية إن لزم فصلها فيزيائياً.</details>
2. بعد انتقال الجدار الناري من FW-A إلى FW-B انقطعت شبكة الضيوف وحدها. ما أول ما تفحصه؟
   <details><summary>الإجابة</summary>قائمة السماح على قناة FW-B: الأرجح أن VLAN الضيوف مسموح بها على منافذ FW-A فقط. منافذ الزوج يجب أن تكون متطابقة.</details>
3. لماذا توزع عضوي قناة الجدار الناري على عضوين مختلفين في حزمة السويتشات؟
   <details><summary>الإجابة</summary>كي يبقى الجدار الناري متصلاً إذا تعطل أحد أعضاء الحزمة. الحزمة تظهر جهازاً منطقياً واحداً، فتقبل قناة واحدة موزعة على عضوين (Cross-stack EtherChannel).</details>
4. تريد أن يرى مستشعر IDS كل حركة قناة الجدار الناري دون أن يكون في مسارها. ماذا تضبط؟
   <details><summary>الإجابة</summary>جلسة SPAN: `monitor session 1 source interface Port-channel21 both` و`monitor session 1 destination interface <منفذ المستشعر>`، والتحقق بـ `show monitor session 1`.</details>
5. متحكم لاسلكي قديم يعمل بـ AireOS، وضبطت قناته على السويتش بـ `mode active`. لماذا لم تتكون؟
   <details><summary>الإجابة</summary>لأن LAG في AireOS ثابت لا يرسل رسائل LACP، فالسويتش في وضع active لا يجد شريكاً يتفاوض معه. يجب `channel-group <n> mode on`.</details>
6. ما خطر وضع وصلة المراقبة بين جداري الزوج في VLAN المستخدمين؟
   <details><summary>الإجابة</summary>ازدحام أو عطل في شبكة المستخدمين قد يقطع رسائل المراقبة، فيظن كل جهاز أن الآخر تعطل ويصبح الاثنان نشطين، فتتعارض عناوين IP وMAC. لذلك تُعزل في VLAN أو كابل خاص.</details>

#### اللابات وبنك الأسئلة

- لا يوجد في المستودع بعد لاب مربوط بهذا الموضوع في الإصدار 2.0 (أساسي أو متوسط أو متقدم). الأقرب عملياً: [لاب 11-02: Campus WLC Integration - LAG, DHCP Relay, AP Groups, Guest Isolation and a FlexConnect Branch](../../../ccna/11-wireless-networking/labs/ccna-lab-11-02-campus-wlc-integration/README.md) (المستوى المتوسط) لتوصيل متحكم بقناة LAG، و[لاب 08-02: LACP, PAgP and Static EtherChannel (Layer 2 and Layer 3)](../../../ccna/08-stp-and-etherchannel/labs/ccna-lab-08-02-lacp-etherchannel/README.md) (المستوى المتوسط) لأوضاع التجميع.
- لا يوجد بنك أسئلة خاص بالإصدار 2.0 بعد؛ الأقرب [بنك أسئلة الموضوع 1.1.c في الإصدار 1.1](../../../questions/ccna-200-301-v1.1/1.1.c.yaml) (الجدران النارية وIPS) و[بنك 2.4](../../../questions/ccna-200-301-v1.1/2.4.yaml) (EtherChannel).
- [وحدة CCNA 08: STP and EtherChannel](../../../ccna/08-stp-and-etherchannel/README.md) و[وحدة CCNA 06: VLANs and Trunking](../../../ccna/06-vlans-and-trunking/README.md) و[وحدة CCNA 11: Wireless Networking](../../../ccna/11-wireless-networking/README.md).
- أقسام مرتبطة في كتاب الإصدار 1.1: [1.1.c الجدران النارية وIPS](../ccna-200-301-v1.1/01-network-fundamentals.md#topic-1.1.c)، و[1.1.e وحدات التحكم](../ccna-200-301-v1.1/01-network-fundamentals.md#topic-1.1.e)، و[2.4 EtherChannel](../ccna-200-301-v1.1/02-network-access.md#topic-2.4)، و[2.7 توصيلات مكونات الشبكة اللاسلكية](../ccna-200-301-v1.1/02-network-access.md#topic-2.7).

<a id="topic-2.3"></a>
### 2.3 — التحقق من دقة توثيق الشبكة بـ CDP وLLDP (Validate the accuracy of network documentation using CDP and LLDP)

#### الشرح

صياغة هذا الهدف تغيرت عن الإصدار 1.1. كان المطلوب «إعداد بروتوكولات الاكتشاف والتحقق منها»، وصار المطلوب **استخدامها للتحقق من أن توثيق الشبكة صحيح**. التوثيق، أي مخطط الشبكة (Topology diagram) وجداول المنافذ وقوائم الأجهزة، يتقادم بسرعة: يُنقل كابل في غرفة الاتصالات، أو يُستبدل جهاز، أو يُضاف سويتش مؤقت ولا يُحدَّث المخطط. وبروتوكولات الاكتشاف في الطبقة الثانية تخبرك بالحقيقة الحالية: **من الجار المتصل فعلاً بكل منفذ، وعلى أي منفذ عنده.**

**بروتوكول اكتشاف Cisco (Cisco Discovery Protocol — CDP)** خاص بـ Cisco، يعمل في الطبقة الثانية مباشرة فوق Ethernet دون حاجة إلى IP، ويرسل إلى عنوان البث المتعدد `01:00:0C:CC:CC:CC`. مفعل افتراضياً على أجهزة Cisco، وإصداره الافتراضي CDPv2، ويرسل كل **60 ثانية**، ويحتفظ الجار بالمعلومة **180 ثانية** (Holdtime) إن لم يتلق تحديثاً.

**بروتوكول اكتشاف الطبقة الثانية (Link Layer Discovery Protocol — LLDP)** معيار IEEE 802.1AB تفهمه أجهزة كل الشركات، ويرسل إلى `01:80:C2:00:00:0E`. في IOS هو **متوقف افتراضياً** ويُفعَّل بـ `lldp run`، والقيم الافتراضية: إرسال كل **30 ثانية**، ومدة احتفاظ **120 ثانية**، وتأخير إعادة التهيئة ثانيتان. يحمل معلوماته في وحدات **TLV** (نوع وطول وقيمة)، منها إلزامية: معرف الهيكل (Chassis ID) ومعرف المنفذ (Port ID) ومدة الصلاحية (TTL)، ومنها اختيارية مثل اسم النظام ووصفه وقدراته وعنوان الإدارة. وامتداده **LLDP-MED** يضيف معلومات لأجهزة الوسائط مثل الهواتف.

| الخاصية | CDP | LLDP |
|---|---|---|
| المعيار | Cisco فقط | IEEE 802.1AB |
| الحالة الافتراضية في IOS | مفعل | متوقف (`lldp run`) |
| فترة الإرسال الافتراضية | 60 ثانية | 30 ثانية |
| مدة الاحتفاظ الافتراضية | 180 ثانية | 120 ثانية |
| التفعيل العام | `cdp run` | `lldp run` |
| التحكم على المنفذ | `cdp enable` / `no cdp enable` | `lldp transmit` و`lldp receive` (كل اتجاه منفصل) |
| ضبط المؤقتات | `cdp timer` و`cdp holdtime` | `lldp timer` و`lldp holdtime` |

**ماذا تقارن بالتوثيق؟** من `show cdp neighbors` و`show lldp neighbors` تحصل لكل منفذ محلي على: **اسم الجار** (Device ID)، و**منفذه** (Port ID)، و**قدراته** (Capability: راوتر أو سويتش أو هاتف أو نقطة وصول...)، و**الطراز** (Platform في CDP). ومن صيغة `detail` تحصل أيضاً على **عنوان الإدارة** و**إصدار البرمجيات**، وفي CDP على **الشبكة الأصلية** و**Duplex** واسم نطاق VTP. هذه هي الحقول التي تقارنها بجدول التوصيلات: هل `Gi1/0/49` في ASW1 متصل فعلاً بـ `Gi1/0/1` في DSW1 كما في المخطط؟ هل الطراز والإصدار المذكوران في سجل الأصول صحيحان؟ هل عنوان الإدارة في التوثيق هو العنوان الفعلي؟

**رموز القدرات (Capability codes)** الأكثر ظهوراً: في CDP `R` راوتر، و`S` سويتش، و`I` جهاز IGMP، و`H` مضيف، و`P` هاتف، و`T` جسر شفاف، و`B` جسر توجيه المصدر، و`r` مكرر. وفي LLDP `(R)` راوتر، و`(B)` جسر أي سويتش، و`(T)` هاتف، و`(W)` نقطة وصول لاسلكية، و`(S)` محطة، و`(P)` مكرر، و`(C)` جهاز DOCSIS، و`(O)` أخرى.

**تنبيه في القراءة:** عمود `Local Intrfce` (أو `Local Intf`) هو منفذك أنت، وعمود `Port ID` هو منفذ **الجار**. الخلط بينهما أشهر خطأ في أسئلة هذا الموضوع.

**الاعتبارات الأمنية:** هذه البروتوكولات ترسل معلومات حساسة (الطراز والإصدار والعناوين) بنص واضح. الممارسة المعتادة: إبقاؤها على الوصلات الداخلية بين أجهزة البنية التحتية ونحو الهواتف ونقاط الوصول، وتعطيلها على المنافذ المواجهة للإنترنت أو للأطراف غير الموثوقة بـ `no cdp enable` و`no lldp transmit` و`no lldp receive`.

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

| المنفذ المحلي | التوثيق | الواقع من CDP/LLDP | النتيجة |
|---|---|---|---|
| Gi1/0/49 | DSW1 Gi1/0/1 | DSW1 Gi1/0/1 | صحيح |
| Gi1/0/50 | DSW2 Gi1/0/1 | **DSW1** Gi1/0/2 | خطأ: الوصلة الثانية إلى DSW1 وليس DSW2، فلا تكرار حقيقي بين سويتشي التوزيع |
| Gi1/0/24 | طابعة | لا جار؛ الطابعة على **Gi1/0/23** | التوثيق يحتاج تحديثاً (أو الكابل نُقل) |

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

- **قراءة `Port ID` على أنه المنفذ المحلي**، فيُستنتج توصيل معكوس.
- **افتراض أن غياب الجار يعني عدم وجود جهاز**: الجهاز قد لا يدعم CDP، أو LLDP متوقف، أو البروتوكول معطل على المنفذ.
- **نسيان `lldp run`** ثم القول إن الأجهزة غير التابعة لـ Cisco «لا تظهر».
- **الوثوق بمعلومة قديمة**: الجار يبقى في الجدول حتى انتهاء Holdtime (حتى 180 ثانية في CDP) بعد فصل الكابل.
- **ترك CDP وLLDP مفعلين نحو الإنترنت** فيكشفان الطراز والإصدار.

#### استكشاف الأعطال

1. `show cdp` و`show lldp`: هل البروتوكول مفعل عموماً؟ وما المؤقتات؟
2. `show cdp interface <if>` و`show lldp interface <if>`: هل هو مفعل على هذا المنفذ بالذات (إرسالاً واستقبالاً)؟
3. `show cdp neighbors` و`show lldp neighbors`: الجيران الحاليون؛ ثم `detail` أو `show cdp entry <name>` للتفاصيل.
4. `show cdp traffic` و`show lldp traffic`: هل تُرسل الحزم وتُستقبل؟ عداد الاستقبال الصفري يعني أن الجار لا يرسل.
5. `clear cdp table` أو `clear lldp table` لمسح المعلومات القديمة، ثم الانتظار فترة إرسال واحدة.
6. عند عدم تطابق الأصلية أو Duplex تظهر رسائل CDP في السجل: `show logging | include CDP`.

#### نقاط مهمة للامتحان

- CDP: خاص بـ Cisco، مفعل افتراضياً، إرسال كل 60 ثانية واحتفاظ 180 ثانية، CDPv2 افتراضياً.
- LLDP: IEEE 802.1AB، متوقف افتراضياً في IOS (`lldp run`)، إرسال كل 30 ثانية واحتفاظ 120 ثانية.
- `Local Intrfce` منفذك، و`Port ID` منفذ الجار.
- `detail` يعرض عنوان الإدارة والإصدار، وفي CDP أيضاً الشبكة الأصلية وDuplex.
- على المنفذ: `no cdp enable`، و`no lldp transmit`/`no lldp receive` كل اتجاه منفصل.
- البروتوكولان يعملان في الطبقة الثانية ولا يحتاجان عنوان IP.

#### أسئلة مراجعة

1. التوثيق يقول إن `Gi1/0/50` في ASW1 متصل بـ DSW2، و`show cdp neighbors` يظهر عليه `DSW1` بـ `Port ID Gig 1/0/2`. ماذا تستنتج وما أثره؟
   <details><summary>الإجابة</summary>الوصلة متصلة فعلياً بـ DSW1 على منفذه `Gi1/0/2`، فالتوثيق أو التوصيل خاطئ. الأثر أن ASW1 لا يملك مساراً إلى DSW2، فتعطل DSW1 يعزله كلياً رغم أن المخطط يوحي بالتكرار.</details>
2. خادم Linux يرسل LLDP، ولا يظهر في `show lldp neighbors` على سويتش Cisco، بينما الهواتف تظهر في CDP. ما أول أمر تفحصه؟
   <details><summary>الإجابة</summary>`show lldp`: الأرجح أن LLDP غير مفعل عموماً على السويتش لأنه متوقف افتراضياً في IOS؛ الحل `lldp run`، ثم التحقق من أن المنفذ لم يُعطل عليه `lldp receive`.</details>
3. فصلت كابلاً بين سويتشين وما زال الجار يظهر في `show cdp neighbors`. لماذا؟ ومتى يختفي؟
   <details><summary>الإجابة</summary>لأن المعلومة تبقى حتى ينتهي Holdtime الذي بدأ عند آخر تحديث، وأقصاه 180 ثانية افتراضياً. يمكن مسحها فوراً بـ `clear cdp table`.</details>
4. أي أمر يعطيك عنوان IP لإدارة جار Cisco وإصدار برمجياته دون الدخول إليه؟
   <details><summary>الإجابة</summary>`show cdp neighbors <if> detail` أو `show cdp entry <name>`، وفي LLDP `show lldp neighbors detail` (إذا أعلن الجار عنوان الإدارة).</details>
5. منفذ في الراوتر يواجه مزود الإنترنت. ماذا تفعل بـ CDP وLLDP عليه ولماذا؟
   <details><summary>الإجابة</summary>تعطلهما على المنفذ: `no cdp enable` و`no lldp transmit` و`no lldp receive`، لأنهما يكشفان الطراز والإصدار والعناوين لطرف غير موثوق، ولا فائدة تشغيلية منهما هناك.</details>
6. في LLDP ظهر جار قدرته `(W)`. ما نوع الجهاز؟ وما الذي تتوقعه في التوثيق لهذا المنفذ؟
   <details><summary>الإجابة</summary>نقطة وصول لاسلكية. تتوقع في التوثيق أن المنفذ منفذ AP، بوضع وصول أو Trunk حسب نوعها (الموضوع 2.2.b) ومع PoE.</details>

#### اللابات وبنك الأسئلة

- [لاب 01-01: Small Office Network with CDP and LLDP Verification](../../../ccna/01-network-fundamentals/labs/ccna-lab-01-01-small-office-network/README.md) — المستوى الأساسي.
- [لاب 15-01: Management plane baseline: syslog, SNMPv3, NTP, CDP/LLDP and configuration backup](../../../ccna/15-device-management/labs/ccna-lab-15-01-syslog-snmpv3-backup/README.md) — المستوى الأساسي.
- [لاب 20-01: Initial router setup and verification: CLI, addressing, hardening, SSH and CDP/LLDP](../../../ccna/20-router-fundamentals/labs/ccna-lab-20-01-initial-router-setup/README.md) — المستوى الأساسي.
- [لاب 01-02: Branch Office with Two Subnets, Local DNS and Network Documentation](../../../ccna/01-network-fundamentals/labs/ccna-lab-01-02-branch-two-subnets-dns/README.md) — المستوى المتوسط.
- [لاب 06-02: VTP Domains, Voice VLAN and a Dedicated Management VLAN](../../../ccna/06-vlans-and-trunking/labs/ccna-lab-06-02-vtp-voice-management-vlan/README.md) — المستوى المتوسط.
- [لاب 01-03: Diagnosing a Mis-Cabled and Mis-Addressed Office Network](../../../ccna/01-network-fundamentals/labs/ccna-lab-01-03-office-fault-diagnosis/README.md) — المستوى المتقدم.
- [لاب 20-03: Router boot and recovery fault hunt: configuration register, lost startup-config, interface and SSH faults](../../../ccna/20-router-fundamentals/labs/ccna-lab-20-03-boot-and-recovery-faults/README.md) — المستوى المتقدم.
- لا يوجد بنك أسئلة خاص بالإصدار 2.0 بعد؛ استخدم [بنك أسئلة الموضوع 2.3 في الإصدار 1.1](../../../questions/ccna-200-301-v1.1/2.3.yaml) في [محاكي الامتحانات](../../../exam/index.html).
- [وحدة CCNA 01: Network Fundamentals](../../../ccna/01-network-fundamentals/README.md) و[وحدة CCNA 15: Device Management](../../../ccna/15-device-management/README.md).
- قسم مرتبط: [2.3 بروتوكولات الاكتشاف في كتاب الإصدار 1.1](../ccna-200-301-v1.1/02-network-access.md#topic-2.3).

<a id="topic-2.4"></a>
### 2.4 — استكشاف أعطال الاتصال وتشغيل الأجهزة بأوامر show والسجلات وping وtraceroute والتقاط الحزم (Troubleshoot basic Layer 2/Layer 3 connectivity and device operations using show commands (including show logs), ping, extended ping, trace route, and packet capture output)

#### الشرح

هذا الهدف جديد بصيغته في الإصدار 2.0، وهو هدف «أدوات»: يطلب أن تستكشف أعطال **الاتصال في الطبقتين الثانية والثالثة** وأعطال **تشغيل الأجهزة نفسها** بخمس أدوات محددة: أوامر **show** (ومنها **السجلات**)، و**ping**، و**ping الممتد**، و**traceroute**، و**مخرجات التقاط الحزم**. المطلوب ليس حفظ الأوامر فقط، بل قراءة مخرجاتها واستنتاج مكان العطل.

**المنهج قبل الأدوات.** استكشاف الأعطال المنظم يمر بخطوات: تحديد المشكلة بدقة (من؟ إلى أين؟ منذ متى؟ ما الذي تغير؟)، ثم جمع المعلومات، ثم وضع فرضية واختبارها، ثم تطبيق الحل والتحقق منه، ثم التوثيق. وأشهر الأساليب: **من الأسفل إلى الأعلى** (Bottom-up) بدءاً من الطبقة الفيزيائية، و**من الأعلى إلى الأسفل** (Top-down) بدءاً من التطبيق، و**التقسيم** (Divide and conquer) بالبدء من الطبقة الثالثة بـ ping ثم النزول أو الصعود حسب النتيجة، و**تتبع المسار** (Follow the path) جهازاً جهازاً، و**المقارنة** مع جهاز سليم أو مع إعداد معروف.

**1. أوامر show في الطبقة الثانية:** `show interfaces status` (الحالة والـ VLAN والسرعة)، و`show interfaces <if>` (العدادات والأخطاء)، و`show vlan brief`، و`show interfaces trunk`، و`show mac address-table` (هل تعلّم السويتش عنوان الجهاز وعلى أي منفذ؟)، و`show spanning-tree vlan <id>`، و`show etherchannel summary`، و`show cdp neighbors`، و`show interfaces status err-disabled`.

**في الطبقة الثالثة:** `show ip interface brief`، و`show ip route` (هل يوجد مسار؟ وما القفزة التالية؟)، و`show ip arp` (هل حُل عنوان القفزة التالية إلى MAC؟)، و`show ipv6 interface brief` و`show ipv6 route` و`show ipv6 neighbors`، و`show ip protocols` و`show ip ospf neighbor` لبروتوكولات التوجيه، و`show access-lists` (عدادات المطابقة).

**لتشغيل الجهاز (Device operations):** `show version` (البرمجيات ومدة التشغيل وسبب آخر إعادة تشغيل وسجل الإعداد Config register)، و`show processes cpu sorted` (هل المعالج مرهق؟)، و`show processes memory sorted`، و`show environment` (المراوح والحرارة ومزودات الطاقة، والصيغة حسب المنصة)، و`show inventory`، و`show running-config` ومقارنته بالمعتمد.

**2. السجلات (show logging).** يعرض `show logging` إعدادات التسجيل ثم محتوى **المخزن المؤقت (Buffer)**. كل رسالة بالصيغة `%FACILITY-SEVERITY-MNEMONIC: text`، مثل `%LINEPROTO-5-UPDOWN` أو `%SPANTREE-2-BLOCK_BPDUGUARD`. الرقم في الوسط مستوى الخطورة:

| المستوى | الاسم | مثال |
|---|---|---|
| 0 | Emergencies | النظام غير صالح للعمل |
| 1 | Alerts | يلزم تدخل فوري |
| 2 | Critical | حالة حرجة (مثل إغلاق منفذ بحماية STP) |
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
| `.` | انتهت المهلة دون رد |
| `U` | وصلت رسالة «الوجهة غير قابلة للوصول» (Unreachable) من جهاز في الطريق |
| `Q` | طلب إبطاء المصدر (Source quench) |
| `M` | تعذر التجزئة (يلزمها ping بعلامة منع التجزئة DF) |
| `?` | نوع حزمة غير معروف |
| `&` | انتهى عمر الحزمة (TTL) |

النقطة الأولى في `.!!!!` أمر طبيعي غالباً: الراوتر احتاج ARP لحل عنوان القفزة التالية فأسقط الحزمة الأولى.

**4. ping الممتد (Extended ping).** اكتب `ping` وحدها في الوضع المميز فيسألك عن الحقول: عدد التكرار، وحجم الحزمة، والمهلة، وعنوان أو **واجهة المصدر**، وعلامة **DF**، ونوع الخدمة، ونمط البيانات، و**مدى أحجام متدرج** (Sweep). أهم استخداماته: **اختيار المصدر** لاختبار مسار العودة (الوجهة قد تعرف طريقها إلى شبكة الواجهة الخارجة ولا تعرف طريقها إلى شبكة المستخدمين)، و**اختبار MTU** بحجم كبير مع DF، و**تكرار مرتفع** لكشف الفقد المتقطع. ويمكن كتابة كثير من ذلك في سطر واحد: `ping 10.20.20.10 source vlan 10 repeat 100 size 1500 df-bit`.

**5. traceroute.** يرسل حزماً بقيم TTL متزايدة (1 ثم 2 ثم 3...)، فيرد كل راوتر في الطريق برسالة «انتهى العمر» (ICMP Time Exceeded)، فتعرف القفزات واحدة واحدة. في IOS يرسل حزم UDP إلى منافذ عالية (تبدأ عادةً من 33434)، وفي Windows يرسل الأمر `tracert` حزم ICMP Echo. في المخرجات: `*` لا رد خلال المهلة، و`!H` الجهاز غير قابل للوصول، و`!N` الشبكة غير قابلة للوصول، و`!A` ممنوع إدارياً (غالباً ACL)، و`!P` البروتوكول غير قابل للوصول. وتوقف التتبع عند قفزة معينة مع نجوم متتالية يدل غالباً على أن العطل بعد آخر قفزة ردت: مسار مفقود، أو ACL، أو مشكلة في مسار العودة. وصيغته الممتدة تسمح أيضاً باختيار المصدر.

**6. التقاط الحزم (Packet capture).** حين لا تكفي الأوامر، ترى الحزم نفسها. الوسائل: **Wireshark** على حاسوب، أو **SPAN** (نسخ حركة منفذ أو VLAN إلى منفذ عليه جهاز التقاط)، أو **الالتقاط المضمن (Embedded Packet Capture)** في IOS XE بالأمر `monitor capture`. والمطلوب في الامتحان «مخرجات» الالتقاط: أن تقرأ عناوين المصدر والوجهة في الطبقتين الثانية والثالثة، والبروتوكول، وعلامات TCP (SYN ثم SYN-ACK ثم ACK للمصافحة، وRST للرفض)، وطلبات ARP بلا ردود، وطلبات DHCP بلا عروض، وإعادة الإرسال المتكررة. مثلاً: SYN يتكرر دون SYN-ACK يعني أن الحزمة لا تصل أو أن الرد لا يعود، أما SYN يليه RST فيعني أن الخادم وصل ورفض لأن الخدمة غير مستمعة على المنفذ.

#### مثال عملي

الشكوى: الحاسوب `10.10.10.50` في VLAN 10 لا يفتح خادم الويب `10.20.20.10` في VLAN 20، وكلاهما خلف DSW1. نتبع المسار:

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

المخرجات تمثيلية. السلسلة: ping فاشل بالنقاط → ARP غير مكتمل (`Incomplete`) أي لا يرد أحد في الطبقة الثانية → جدول MAC فارغ لمنفذ الخادم → السجل يذكر السبب: وُصل على منفذ الخادم جهاز يرسل BPDU (سويتش صغير أضافه أحدهم) فأغلقت BPDU guard المنفذ. الحل إزالة الجهاز الدخيل ثم `shutdown` و`no shutdown` على المنفذ، ثم التحقق:

```text
DSW1# ping 10.20.20.10 source vlan 10
.!!!!
Success rate is 80 percent (4/5), round-trip min/avg/max = 1/1/2 ms
DSW1# traceroute 10.20.20.10 source vlan 10 numeric
  1 10.20.20.10 1 msec 1 msec 1 msec
```

النقطة الأولى سببها ARP. والآن اختبار MTU بالـ ping الممتد لأن المستخدم يشكو بطء تحميل الملفات الكبيرة من مكتب فرعي عبر نفق:

```text
R1# ping 10.20.20.10 source GigabitEthernet0/0/1 size 1500 df-bit repeat 5
Sending 5, 1500-byte ICMP Echos to 10.20.20.10, timeout is 2 seconds:
Packet sent with the DF bit set
M.M.M
Success rate is 0 percent (0/5)
R1# ping 10.20.20.10 source GigabitEthernet0/0/1 size 1400 df-bit repeat 5
!!!!!
```

الرمز `M` يعني أن جهازاً في الطريق لا يستطيع تمرير 1500 بايت دون تجزئة، والعلامة DF تمنعه، فهناك وصلة بـ MTU أصغر (النفق مثلاً). نجاح 1400 يحدد المدى.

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

صيغة `monitor capture` وأعمدة العرض تختلف قليلاً حسب المنصة والإصدار. استخدمنا مرشحاً واسعاً (`any any`) لأن مرشح `match` بعنوانين محددين يصف اتجاهاً واحداً، فلرؤية الطلب والرد معاً بمرشح ضيق استخدم قائمة وصول (ACL) تسمح بالاتجاهين؛ ويمكن تصدير الالتقاط إلى ملف pcap لفتحه في Wireshark. وفي التفاصيل ستعرف هل الحزمة الثانية SYN-ACK (الخدمة تعمل) أم RST (الخدمة متوقفة).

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

- **ping من الراوتر دون تحديد المصدر**، فينجح لأن عنوان الواجهة الخارجة معروف، بينما شبكة المستخدمين لا مسار عودة لها.
- **تفسير النقطة الأولى في `.!!!!` على أنها مشكلة**؛ هي غالباً ARP.
- **الاعتماد على traceroute وحده** مع أن بعض الأجهزة لا ترد على TTL أو تُقيَّد رسائل ICMP عندها، فتظهر `*` دون عطل حقيقي.
- **سجلات بلا طوابع زمنية دقيقة أو بلا NTP**، فيستحيل ربط الأحداث بين جهازين.
- **التقاط على المنفذ الخطأ أو باتجاه واحد**، فيُستنتج أن الرد لا يعود.
- **القفز إلى الحل دون تحقق** ثم عدم التوثيق.

#### استكشاف الأعطال

هذا القسم نفسه دليل للاستكشاف، والخلاصة كخطوات عملية لأي عطل اتصال:

1. ping البوابة من الجهاز، ثم ping من البوابة إلى الوجهة **بمصدر شبكة المستخدم**.
2. إذا فشل: `show ip interface brief` و`show ip route <dest>` و`show ip arp` على كل جهاز في المسار.
3. في الطبقة الثانية: `show mac address-table address <mac>` و`show interfaces status` و`show interfaces trunk` و`show spanning-tree vlan <id>`.
4. `show logging` بحثاً عن: `UPDOWN` و`ERR_DISABLE` و`BPDUGUARD` و`MACFLAP` و`NATIVE_VLAN_MISMATCH` وتغيرات جيران OSPF.
5. traceroute بالمصدر نفسه لتحديد آخر قفزة سليمة، ثم ping الممتد بحجم كبير وDF إذا كانت الشكوى في الملفات الكبيرة فقط.
6. إذا كان الاتصال في الطبقة الثالثة سليماً والتطبيق لا يعمل: التقاط الحزم لرؤية المصافحة وأي RST أو إعادة إرسال، ومراجعة `show access-lists`.
7. لتشغيل الجهاز: `show version` (هل أعيد التشغيل؟ ولماذا؟) و`show processes cpu sorted` و`show environment`.

#### نقاط مهمة للامتحان

- رموز ping: `!` نجاح، و`.` انتهاء المهلة، و`U` غير قابل للوصول، و`M` تعذر التجزئة.
- ping الممتد يحدد **المصدر** والحجم والتكرار وعلامة **DF**؛ واختيار المصدر يختبر مسار العودة.
- traceroute في IOS بحزم UDP وTTL متزايد، وفي Windows (`tracert`) بحزم ICMP؛ `*` لا رد، و`!A` ممنوع إدارياً.
- مستويات Syslog من 0 (Emergencies) إلى 7 (Debugging)، وضبط مستوى يشمل كل ما هو أخطر منه؛ الصيغة `%FACILITY-SEVERITY-MNEMONIC`.
- `show interfaces status err-disabled` يعطي سبب الإغلاق، و`show ip arp` بقيمة `Incomplete` يعني أن الطبقة الثانية لا ترد.
- في الالتقاط: SYN متكرر بلا رد = الحزمة لا تصل أو الرد لا يعود؛ SYN ثم RST = الخادم وصل ورفض.

#### أسئلة مراجعة

1. من R1 ينجح `ping 10.20.20.10`، ومن حاسوب في `10.10.10.0/24` خلف R1 يفشل. أي اختبار على R1 يحاكي الحاسوب؟
   <details><summary>الإجابة</summary>ping الممتد بعنوان مصدر من شبكة الحاسوب، مثل `ping 10.20.20.10 source vlan 10` أو بعنوان واجهة البوابة. إن فشل فالأرجح أن الطرف البعيد أو جهازاً في الطريق لا يملك مسار عودة إلى `10.10.10.0/24`، أو أن ACL تمنعه.</details>
2. ظهرت النتيجة `U.U.U` عند ping. ماذا تعني؟
   <details><summary>الإجابة</summary>جهاز في الطريق يرد برسالة «غير قابل للوصول» (مثلاً لا يملك مساراً للوجهة)، و`.` بين الرموز سببها غالباً تحديد معدل إرسال رسائل ICMP Unreachable على ذلك الجهاز. ابحث بـ traceroute عن الجهاز الذي يرسلها وافحص جدول توجيهه.</details>
3. سجل السويتش مضبوط بـ `logging buffered 4096 warnings`. هل تُحفظ رسالة `%LINEPROTO-5-UPDOWN`؟
   <details><summary>الإجابة</summary>لا. المستوى warnings هو 4، فيُحفظ من 0 إلى 4 فقط، والرسالة مستواها 5 (Notifications). يجب رفع المستوى إلى notifications أو informational.</details>
4. traceroute يُظهر القفزتين 1 و2 ثم نجوماً حتى النهاية، وping إلى الوجهة يفشل. أين تبحث؟
   <details><summary>الإجابة</summary>في الجهاز الثاني وما بعده: هل يملك مساراً إلى الوجهة؟ وهل القفزة الثالثة تعمل؟ وهل يوجد مسار عودة من القفزة الثالثة إلى المصدر؟ وهل توجد ACL أو جدار ناري يمنع الحركة بعد القفزة الثانية؟</details>
5. التقاط على منفذ الخادم يظهر SYN من العميل يليه RST من الخادم. ما المعنى؟
   <details><summary>الإجابة</summary>الاتصال في الطبقتين الثانية والثالثة سليم، فالحزمة وصلت والخادم رد، لكن لا خدمة تستمع على المنفذ المطلوب أو أن الخادم يرفض الاتصال. المشكلة في التطبيق أو المنفذ، لا في الشبكة.</details>
6. خادم لا يصل إليه أحد، و`show ip arp` على بوابته يُظهر عنوانه `Incomplete`. ما الخطوة التالية؟
   <details><summary>الإجابة</summary>النزول إلى الطبقة الثانية: `show mac address-table` (هل تعلّم السويتش عنوان الخادم؟)، و`show interfaces status` لمنفذه (`err-disabled`؟ VLAN خاطئة؟)، و`show logging` لمعرفة سبب أي إغلاق، و`show interfaces trunk` إن كان الخادم على سويتش آخر.</details>

#### اللابات وبنك الأسئلة

- [لاب 02-01: Encapsulation and Packet Walk Analysis across a Routed Path](../../../ccna/02-osi-and-tcpip-models/labs/ccna-lab-02-01-encapsulation-analysis/README.md) — المستوى الأساسي.
- [لاب 16-02: Structured troubleshooting basics: one fault per layer on a small routed network](../../../ccna/16-network-troubleshooting/labs/ccna-lab-16-02-layered-fault-isolation/README.md) — المستوى الأساسي.
- [لاب 02-02: TCP and UDP Behaviour, Ports, ARP and ICMP with Packet Captures](../../../ccna/02-osi-and-tcpip-models/labs/ccna-lab-02-02-transport-ports-mtu/README.md) — المستوى المتوسط.
- [لاب 16-03: Troubleshooting toolkit: extended ping, traceroute, conditional debug, IP SLA and ticket documentation](../../../ccna/16-network-troubleshooting/labs/ccna-lab-16-03-tools-sla-ticketing/README.md) — المستوى المتوسط.
- [لاب 01-03: Diagnosing a Mis-Cabled and Mis-Addressed Office Network](../../../ccna/01-network-fundamentals/labs/ccna-lab-01-03-office-fault-diagnosis/README.md) — المستوى المتقدم.
- [لاب 02-03: End-to-End Path Failure Isolation, Layer by Layer](../../../ccna/02-osi-and-tcpip-models/labs/ccna-lab-02-03-layered-path-isolation/README.md) — المستوى المتقدم.
- [لاب 02-04: TCP versus UDP under Loss, Delay and Reordering, with a Stateful-Filter Fault](../../../ccna/02-osi-and-tcpip-models/labs/ccna-lab-02-04-tcp-udp-impairment-analysis/README.md) — المستوى المتقدم.
- [لاب 03-03: Err-Disabled Ports, Violation Handling and MAC Flapping Investigation](../../../ccna/03-ethernet-and-switching/labs/ccna-lab-03-03-errdisable-mac-flapping/README.md) — المستوى المتقدم.
- [لاب 03-04: Frame Forwarding Prediction and Unknown-Unicast Flooding Investigation](../../../ccna/03-ethernet-and-switching/labs/ccna-lab-03-04-unknown-unicast-flooding-analysis/README.md) — المستوى المتقدم.
- [لاب 04-03: Dual-Stack Troubleshooting — Prefix, Gateway and Router Advertisement Faults](../../../ccna/04-ipv4-and-ipv6-addressing/labs/ccna-lab-04-03-dual-stack-troubleshooting/README.md) — المستوى المتقدم.
- [لاب 06-03: Multi-Switch VLAN and Trunk Fault Hunt](../../../ccna/06-vlans-and-trunking/labs/ccna-lab-06-03-multi-switch-vlan-fault-hunt/README.md) — المستوى المتقدم.
- [لاب 06-05: Finishing a Half-Done VLAN 1 Cutover - Audit, Fault Hunt and Runbook](../../../ccna/06-vlans-and-trunking/labs/ccna-lab-06-05-vlan1-cutover-fault-hunt/README.md) — المستوى المتقدم.
- [لاب 07-03: Inter-VLAN Routing Fault Hunt - ROAS, SVIs and DHCP Relay](../../../ccna/07-inter-vlan-routing/labs/ccna-lab-07-03-inter-vlan-fault-hunt/README.md) — المستوى المتقدم.
- [لاب 09-03: Static Routing Troubleshooting - Next-Hop Faults and Floating-Static Failover Failure](../../../ccna/09-static-routing/labs/ccna-lab-09-03-static-failover-troubleshooting/README.md) — المستوى المتقدم.
- [لاب 10-03: OSPFv2 Area 0 Troubleshooting - Neighbours, DR/BDR, Cost and Default Route](../../../ccna/10-ospf/labs/ccna-lab-10-03-ospf-troubleshooting/README.md) — المستوى المتقدم.
- [لاب 10-04: OSPF Router ID - Selection Rules, Duplicate IDs and an IPv6-Only Router](../../../ccna/10-ospf/labs/ccna-lab-10-04-ospf-router-id-conflicts/README.md) — المستوى المتقدم.
- [لاب 14-03: Layer 2 security incident: detect, collect evidence and contain a rogue DHCP server and ARP spoofing](../../../ccna/14-network-security-fundamentals/labs/ccna-lab-14-03-l2-attack-incident-response/README.md) — المستوى المتقدم.
- [لاب 15-03: Management-plane outage recovery: lost SSH, broken NTP, syslog and SNMP, config-register and password recovery](../../../ccna/15-device-management/labs/ccna-lab-15-03-mgmt-plane-outage-recovery/README.md) — المستوى المتقدم.
- [لاب 16-01: Structured multi-fault troubleshooting across Layers 1 to 4](../../../ccna/16-network-troubleshooting/labs/ccna-lab-16-01-multi-fault-troubleshooting/README.md) — المستوى المتقدم.
- [لاب 18-03: VRRPv3 gateways and FHRP troubleshooting - group, VIP, version, tracking and preemption faults](../../../ccna/18-first-hop-redundancy/labs/ccna-lab-18-03-vrrpv3-fhrp-troubleshooting/README.md) — المستوى المتقدم.
- لا يوجد بنك أسئلة خاص بالإصدار 2.0 بعد؛ الأقرب من الإصدار 1.1: [1.4 مشكلات الواجهات](../../../questions/ccna-200-301-v1.1/1.4.yaml) و[4.5 Syslog](../../../questions/ccna-200-301-v1.1/4.5.yaml).
- [وحدة CCNA 16: Network Troubleshooting](../../../ccna/16-network-troubleshooting/README.md) و[وحدة CCNA 15: Device Management](../../../ccna/15-device-management/README.md).
- أقسام مرتبطة في كتاب الإصدار 1.1: [1.4 مشكلات الواجهات والكابلات](../ccna-200-301-v1.1/01-network-fundamentals.md#topic-1.4)، و[4.5 Syslog](../ccna-200-301-v1.1/04-ip-services.md#topic-4.5)، و[3.1.a مكونات جدول التوجيه](../ccna-200-301-v1.1/03-ip-connectivity.md#topic-3.1.a).

<a id="topic-2.5.a"></a>
### 2.5.a — المنفذ الجذري وجسر الجذر الأساسي والثانوي وأسماء المنافذ الأخرى (Root port, root bridge (primary/secondary), and other port names)

#### الشرح

الهدف 2.5 تغير فعله من «فسّر» (Interpret) في الإصدار 1.1 إلى **«اضبط» (Configure) عمليات Rapid PVST+**. أي أن المطلوب الآن أن تختار أنت أين يكون الجذر، وأن تكتب الأوامر، ثم تتنبأ بأدوار المنافذ وتتحقق منها.

**لماذا الشجرة الممتدة؟** الوصلات المتكررة بين السويتشات ضرورية للتوافر، لكنها تصنع حلقات في الطبقة الثانية. وإطار Ethernet ليس فيه عمر (TTL)، فإطار البث يدور في الحلقة إلى ما لا نهاية (عاصفة بث Broadcast storm)، وتتذبذب جداول MAC. بروتوكول الشجرة الممتدة (STP) يبني من الشبكة شجرة بلا حلقات بحجب بعض المنافذ، ويعيد فتحها إذا تعطل المسار الأساسي. و**Rapid PVST+** هو تطبيق Cisco الذي يشغّل نسخة مستقلة من **RSTP (IEEE 802.1w)** لكل VLAN، فيمكن أن يكون لكل VLAN جذر مختلف ومسار مختلف. يُفعَّل بالأمر `spanning-tree mode rapid-pvst`، وهو الوضع الافتراضي في كثير من سويتشات Catalyst الحديثة، بينما كان PVST+ الكلاسيكي هو الافتراضي في المنصات الأقدم؛ تحقق بـ `show spanning-tree summary`.

**معرف الجسر (Bridge ID — BID)** ثمانية بايتات: **أولوية** (Priority) طولها 16 بتاً ثم **عنوان MAC** للسويتش. ومع **معرف النظام الممتد (Extended System ID)** المفعل افتراضياً، تنقسم الأولوية إلى 4 بتات للأولوية الفعلية و12 بتاً لرقم الـ VLAN. لذلك:

- الأولوية التي تضبطها يجب أن تكون **مضاعفاً لـ 4096** بين 0 و61440، والافتراضية **32768**.
- الأولوية المعروضة = الأولوية المضبوطة + رقم الـ VLAN. سويتش بالافتراضي في VLAN 10 يعرض **32778**.

**الخطوة 1 — انتخاب جسر الجذر (Root bridge).** السويتش ذو **أقل BID** يصبح الجذر: أقل أولوية أولاً، وعند التساوي أقل عنوان MAC. وترك الانتخاب للصدفة يعني أن أقدم سويتش (أقل MAC غالباً) قد يصبح جذراً، وهو غالباً أبطأها وفي مكان سيئ. لذلك تختار أنت الجذر في طبقة التوزيع أو النواة:

- `spanning-tree vlan 10 priority 24576` قيمة صريحة.
- `spanning-tree vlan 10 root primary`: **أمر ماكرو** يحسب القيمة مرة واحدة ويكتبها في الإعداد: 24576، أو إذا كان الجذر الحالي أولويته أقل من ذلك، قيمة أقل منه بـ 4096. وليس «ضماناً دائماً»: لو أُضيف لاحقاً سويتش بأولوية أقل لأصبح هو الجذر.
- `spanning-tree vlan 10 root secondary`: يكتب **28672**، فيصبح هذا السويتش **الجذر الثانوي** الذي يتولى إذا تعطل الأساسي، لأن قيمته أقل من 32768 الافتراضية في بقية السويتشات.

**الخطوة 2 — المنفذ الجذري (Root port).** كل سويتش غير جذري يختار منفذاً **واحداً** هو أقرب منافذه إلى الجذر بمعيار **تكلفة المسار إلى الجذر (Root path cost)**، وهي مجموع تكاليف المنافذ **الداخلة** على الطريق. وعند التساوي: أقل BID للجار المرسِل، ثم أقل **معرف منفذ** (Port ID) للمرسِل، وهو أولوية المنفذ (افتراضيها 128، وتُضبط بمضاعفات 16 بالأمر `spanning-tree vlan <id> port-priority`) مع رقم المنفذ.

| السرعة | التكلفة بالطريقة القصيرة (short) | التكلفة بالطريقة الطويلة (long) |
|---|---|---|
| 10 Mbps | 100 | 2,000,000 |
| 100 Mbps | 19 | 200,000 |
| 1 Gbps | 4 | 20,000 |
| 10 Gbps | 2 | 2,000 |

الطريقة الافتراضية تختلف حسب المنصة والإصدار، وتُغيَّر بـ `spanning-tree pathcost method long`، ويجب توحيدها في كل السويتشات. ويمكن تعديل تكلفة منفذ يدوياً بـ `spanning-tree vlan <id> cost <value>`.

**الخطوة 3 — المنفذ المعيّن (Designated port).** لكل **مقطع** (Segment، أي وصلة) منفذ معيّن واحد يرسل نحو ذلك المقطع: المنفذ الذي يعلن أقل تكلفة إلى الجذر، ثم أقل BID. **كل منافذ الجذر معيّنة** دائماً.

**الخطوة 4 — بقية المنافذ.** المنفذ الذي ليس جذرياً ولا معيّناً يصبح في RSTP **بديلاً (Alternate)** إذا كان يتلقى BPDU أفضل من سويتش آخر (مسار احتياطي إلى الجذر جاهز للتحول فوراً)، أو **احتياطياً (Backup)** إذا كان يتلقى BPDU من منفذ آخر على السويتش نفسه (وسط مشترك، نادر اليوم). ومنفذ **الحافة (Edge)** هو المنفذ نحو جهاز طرفي (PortFast). و**Disabled** منفذ مغلق. هذه هي «أسماء المنافذ الأخرى» في نص الموضوع، وتفاصيل الأدوار والحالات في 2.5.b.

**تصميم مهم:** ضع الجذر الأساسي لكل VLAN على سويتش التوزيع الذي يحمل **البوابة النشطة** في HSRP/VRRP لتلك الـ VLAN (الهدف 3.4)، والجذر الثانوي على الآخر، فيسلك المسار في الطبقتين الطريق نفسه. ومع Rapid PVST+ يمكنك **توزيع الحمل**: DSW1 جذر لـ VLAN 10 وثانوي لـ 20، وDSW2 العكس.

#### مثال عملي

ثلاثة سويتشات: DSW1 وDSW2 للتوزيع، وASW1 للوصول. الوصلات: ASW1–DSW1 بسرعة 1 جيجابت (التكلفة 4)، وASW1–DSW2 بسرعة 1 جيجابت (4)، وDSW1–DSW2 بسرعة 10 جيجابت (2). نريد DSW1 جذراً أساسياً لـ VLAN 10 وDSW2 ثانوياً، والعكس لـ VLAN 20.

```text
DSW1(config)# spanning-tree mode rapid-pvst
DSW1(config)# spanning-tree vlan 10 root primary
DSW1(config)# spanning-tree vlan 20 root secondary
DSW2(config)# spanning-tree mode rapid-pvst
DSW2(config)# spanning-tree vlan 10 root secondary
DSW2(config)# spanning-tree vlan 20 root primary
ASW1(config)# spanning-tree mode rapid-pvst
```

**الحساب لـ VLAN 10:** الأولويات المعروضة: DSW1 = 24576 + 10 = **24586**، وDSW2 = 28672 + 10 = **28682**، وASW1 = 32768 + 10 = **32778**. أقلها DSW1 فهو الجذر.

| السويتش | المسارات إلى الجذر | التكلفة | المنفذ الجذري |
|---|---|---|---|
| ASW1 | مباشرة إلى DSW1 | 4 | Gi1/0/49 نحو DSW1 |
| ASW1 | عبر DSW2 | 4 + 2 = 6 | — |
| DSW2 | مباشرة إلى DSW1 | 2 | المنفذ نحو DSW1 |
| DSW2 | عبر ASW1 | 4 + 4 = 8 | — |

على المقطع ASW1–DSW2: DSW2 يعلن تكلفة 2 وASW1 يعلن 4، فمنفذ DSW2 **معيّن**، ومنفذ ASW1 `Gi1/0/50` **بديل** (محجوب). وبالطريقة الطويلة تبقى النتيجة نفسها: تكلفة ASW1 إلى الجذر 20,000 مباشرة مقابل 22,000 عبر DSW2، وعلى المقطع ASW1–DSW2 يعلن DSW2 تكلفة 2,000 مقابل 20,000 من ASW1.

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

المخرجات تمثيلية. `protocol rstp` يؤكد Rapid PVST+، و`sys-id-ext 10` هو رقم الـ VLAN المضاف إلى الأولوية. في VLAN 20 تنقلب الأدوار فيصبح `Gi1/0/50` جذرياً و`Gi1/0/49` بديلاً، فتعمل الوصلتان معاً كل في VLAN.

```mermaid
flowchart TB
    DSW1["DSW1 - ROOT VLAN 10<br/>24586"] -- "10G cost 2<br/>Desg - Root" --- DSW2["DSW2 - secondary VLAN 10<br/>28682"]
    DSW1 -- "1G cost 4<br/>Desg - Root (Gi1/0/49)" --- ASW1["ASW1<br/>32778"]
    DSW2 -- "1G cost 4<br/>Desg - Altn BLK (Gi1/0/50)" --- ASW1
```

#### الأخطاء الشائعة

- **كتابة أولوية ليست مضاعفاً لـ 4096** (مثل 10000)؛ يرفضها IOS ويعرض القيم المسموح بها.
- **الظن أن `root primary` يضمن الجذر دائماً**؛ هو يكتب رقماً مرة واحدة.
- **حساب التكلفة على المنافذ الخارجة** بدلاً من الداخلة باتجاه الجذر.
- **نسيان أن الجذر لا يملك منفذاً جذرياً**، وكل منافذه معيّنة.
- **خلط طريقتي التكلفة** بين السويتشات، فتنتج مسارات غير متوقعة.
- **ترك الجذر على سويتش وصول** لأنه أقدم جهاز بأقل MAC.

#### استكشاف الأعطال

1. `show spanning-tree root`: الجذر لكل VLAN وتكلفته والمنفذ الجذري، بنظرة واحدة.
2. `show spanning-tree vlan <id>`: هل `This bridge is the root` على السويتش المقصود؟ وما أدوار المنافذ؟
3. `show spanning-tree bridge`: أولوية هذا السويتش لكل VLAN.
4. `show running-config | include spanning-tree`: هل الأوامر موجودة؟ وهل `root primary` كتب الرقم المتوقع؟
5. `show spanning-tree summary`: الوضع (`rapid-pvst`) وطريقة التكلفة.
6. إذا تغير الجذر فجأة: `show spanning-tree detail | include rstp|ieee|occurr|from` لمعرفة عدد تغييرات الطوبولوجيا ومصدرها، وابحث عن سويتش جديد بأولوية منخفضة (وفكر في Root guard، الموضوع 2.5.d).

#### نقاط مهمة للامتحان

- الجذر = **أقل BID** (أولوية ثم MAC). الأولوية الافتراضية 32768، ومضاعفات 4096 فقط.
- الأولوية المعروضة = المضبوطة + رقم VLAN (مثل 32778 لـ VLAN 10).
- `root primary` يكتب 24576 (أو أقل من الجذر الحالي بـ 4096)، و`root secondary` يكتب 28672.
- المنفذ الجذري: أقل تكلفة إلى الجذر، ثم أقل BID للجار، ثم أقل Port ID للجار.
- التكلفة القصيرة: 10M = 100، و100M = 19، و1G = 4، و10G = 2.
- كل منافذ الجذر معيّنة، ولكل مقطع منفذ معيّن واحد، والباقي Alternate أو Backup.

#### أسئلة مراجعة

1. ثلاثة سويتشات بالأولوية الافتراضية في VLAN 30، وعناوينها: `0011.1111.0003` و`0011.1111.0001` و`0011.1111.0002`. من الجذر؟ وما أولويته المعروضة؟
   <details><summary>الإجابة</summary>صاحب العنوان `0011.1111.0001` لأن الأولويات متساوية (32768 + 30 = 32798) فيُحسم بأقل MAC. الأولوية المعروضة 32798.</details>
2. ضبطت `spanning-tree vlan 10 root primary` على DSW1 والجذر الحالي أولويته 32778. ماذا يكتب الأمر؟ وماذا يحدث لو أُضيف لاحقاً سويتش بأولوية 4096؟
   <details><summary>الإجابة</summary>يكتب `priority 24576`. والسويتش الجديد بأولوية 4096 (المعروضة 4106) يصبح الجذر لأن الماكرو لا يعيد الحساب. الحماية من ذلك بأولوية صريحة منخفضة وبـ Root guard.</details>
3. سويتش غير جذري له مساران إلى الجذر: الأول بوصلة 1 جيجابت مباشرة، والثاني عبر وصلتين 10 جيجابت. أيهما يختار بالطريقة القصيرة؟
   <details><summary>الإجابة</summary>بالطريقة القصيرة تتعادل التكلفتان: المسار المباشر 4، والمسار عبر وصلتي 10 جيجابت 2 + 2 = 4. فيُحسم التعادل بأقل BID للجار المرسِل، والجار في المسار المباشر هو الجذر نفسه، وهو صاحب أقل BID في الشبكة، فيُختار **المسار المباشر** رغم أنه أبطأ. أما بالطريقة الطويلة فالتكلفتان 20,000 مقابل 2,000 + 2,000 = 4,000، فيُختار المسار عبر 10 جيجابت. وهذا مثال على فائدة الطريقة الطويلة مع السرعات العالية.</details>
4. لماذا يُستحسن أن يكون جذر VLAN 10 هو نفسه السويتش النشط في HSRP لـ VLAN 10؟
   <details><summary>الإجابة</summary>كي تسلك الحركة من الوصول إلى البوابة النشطة أقصر مسار في الطبقة الثانية مباشرة، بدلاً من أن تذهب إلى السويتش الآخر ثم تعبر الوصلة بين سويتشي التوزيع.</details>
5. ما الفرق بين منفذ Alternate ومنفذ Backup؟
   <details><summary>الإجابة</summary>Alternate يتلقى BPDU أفضل من سويتش **آخر**، فهو مسار بديل إلى الجذر. Backup يتلقى BPDU من منفذ آخر على **السويتش نفسه** عبر وسط مشترك، فهو احتياط لمنفذ معيّن، ونادر في الشبكات الحديثة.</details>
6. تريد أن يصبح DSW2 جذراً لـ VLAN 20 وثانوياً لـ VLAN 10. اكتب الأمرين.
   <details><summary>الإجابة</summary>`spanning-tree vlan 20 root primary` و`spanning-tree vlan 10 root secondary` (أو أولويات صريحة: `spanning-tree vlan 20 priority 24576` و`spanning-tree vlan 10 priority 28672`).</details>

#### اللابات وبنك الأسئلة

- [لاب 08-01: Rapid PVST+ Root Tuning, PortFast, BPDU Guard and Root Guard](../../../ccna/08-stp-and-etherchannel/labs/ccna-lab-08-01-rapid-pvst-tuning/README.md) — المستوى الأساسي.
- [لاب 08-02: LACP, PAgP and Static EtherChannel (Layer 2 and Layer 3)](../../../ccna/08-stp-and-etherchannel/labs/ccna-lab-08-02-lacp-etherchannel/README.md) — المستوى المتوسط.
- [لاب 08-03: Redundant Layer 2 Design - Failure Drills and Latent-Fault Analysis](../../../ccna/08-stp-and-etherchannel/labs/ccna-lab-08-03-l2-failure-analysis/README.md) — المستوى المتقدم.
- لا يوجد بنك أسئلة خاص بالإصدار 2.0 بعد؛ استخدم [بنك أسئلة الموضوع 2.5.a في الإصدار 1.1](../../../questions/ccna-200-301-v1.1/2.5.a.yaml) في [محاكي الامتحانات](../../../exam/index.html).
- [وحدة CCNA 08: STP and EtherChannel](../../../ccna/08-stp-and-etherchannel/README.md).
- أقسام مرتبطة: [2.5.a في كتاب الإصدار 1.1](../ccna-200-301-v1.1/02-network-access.md#topic-2.5.a)، و[3.1.c في كتاب ENCOR (RSTP وMST)](../encor-350-401-v1.2/03-infrastructure.md#topic-3.1.c).

<a id="topic-2.5.b"></a>
### 2.5.b — حالات المنافذ وأدوارها (Port states and roles)

#### الشرح

في Rapid PVST+ يُوصف كل منفذ في كل VLAN بصفتين منفصلتين: **الدور (Role)**، أي وظيفته في الشجرة، و**الحالة (State)**، أي ما يفعله بالإطارات الآن. الفصل بينهما هو أحد أهم تحسينات RSTP على STP الكلاسيكي (802.1D).

**الأدوار:**

| الدور | الاختصار في IOS | المعنى | الحالة المعتادة |
|---|---|---|---|
| جذري (Root) | `Root` | أفضل منفذ نحو الجذر على سويتش غير جذري | Forwarding |
| معيّن (Designated) | `Desg` | المنفذ المرسِل على مقطعه | Forwarding |
| بديل (Alternate) | `Altn` | مسار احتياطي إلى الجذر عبر سويتش آخر | Discarding |
| احتياطي (Backup) | `Back` | احتياط لمنفذ معيّن على السويتش نفسه (وسط مشترك) | Discarding |
| معطّل (Disabled) | — | منفذ مغلق إدارياً أو غير متصل | لا يشارك |

ويُضاف إلى ذلك مفهوم **منفذ الحافة (Edge port)**: ليس دوراً مستقلاً بل خاصية، فمنفذ الحافة يكون عادةً معيّناً، ويظهر في عمود Type بكلمة `Edge`.

**الحالات:** اختصر RSTP حالات 802.1D الخمس إلى ثلاث:

| حالة 802.1D | حالة RSTP | يمرر بيانات؟ | يتعلم MAC؟ |
|---|---|---|---|
| Disabled | Discarding | لا | لا |
| Blocking | Discarding | لا | لا |
| Listening | Discarding | لا | لا |
| Learning | Learning | لا | نعم |
| Forwarding | Forwarding | نعم | نعم |

في مخرجات IOS يظهر **Discarding** بالاختصار `BLK`، و**Learning** بـ `LRN`، و**Forwarding** بـ `FWD`. ويظهر `BKN` (Broken) مع سبب بين علامتين حين تحجب ميزة حماية المنفذ، مثل `*ROOT_Inc` أو `*LOOP_Inc` (الموضوع 2.5.d).

**لماذا RSTP سريع؟** في 802.1D كان المنفذ ينتظر Max Age (20 ثانية) ثم Listening (15) ثم Learning (15)، أي حتى 50 ثانية. أما RSTP فيتجنب الانتظار بثلاث آليات:

1. **المنفذ البديل جاهز مسبقاً.** إذا تعطل المنفذ الجذري، يتحول المنفذ البديل إلى جذري وإلى Forwarding فوراً تقريباً، دون مؤقتات.
2. **المصافحة (Proposal/Agreement)** على الوصلات **من نقطة إلى نقطة** (Point-to-point): المنفذ المعيّن الجديد يرسل BPDU فيه علامة «اقتراح»، فيحجب السويتش المجاور منافذه غير الحافة مؤقتاً (Sync) ويرد «موافقة»، فينتقل المنفذ إلى Forwarding خلال جزء من الثانية، ثم تنتقل المصافحة إلى الأسفل خطوة خطوة.
3. **منافذ الحافة** تنتقل إلى Forwarding مباشرة (الموضوع 2.5.c).

**نوع الوصلة (Link type)** يحدد إمكان المصافحة: `P2p` تُستنتج تلقائياً من Full duplex، و`Shr` (Shared) من Half duplex، وفي الوصلة المشتركة يرجع المنفذ إلى المؤقتات البطيئة. يمكن فرض النوع بـ `spanning-tree link-type point-to-point`.

**المؤقتات ورسائل BPDU:** في RSTP يرسل **كل سويتش** BPDU كل **Hello time (2 ثانية)** على منافذه المعيّنة، وليس الجذر وحده كما في 802.1D، ويُعتبر الجار مفقوداً بعد **ثلاث** رسائل Hello فائتة (نحو 6 ثوانٍ) بدلاً من انتظار Max Age. وتبقى المؤقتات Max Age = 20 وForward Delay = 15 موجودة للتوافق ولحالات الوصلات المشتركة أو الجيران من 802.1D.

**تغير الطوبولوجيا (Topology change).** في RSTP لا يُعد تغييراً إلا انتقال **منفذ غير حافة** إلى Forwarding. حينها يرسل السويتش BPDU بعلامة TC على منافذه، ويمسح عناوين MAC المتعلمة على المنافذ الأخرى غير الحافة، كي يُعاد تعلمها على المسار الجديد. أما منافذ الحافة التي تتذبذب (حاسوب يُطفأ ويُشغَّل) فلا تُسبب أي تغيير، وهذا سبب إضافي لتفعيل PortFast.

#### مثال عملي

استمراراً لمثال 2.5.a (DSW1 جذر VLAN 10). على ASW1: `Gi1/0/49` جذري نحو DSW1، و`Gi1/0/50` بديل نحو DSW2. نقطع `Gi1/0/49`:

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

المخرجات تمثيلية. تحوّل `Gi1/0/50` من `Altn BLK` إلى `Root FWD` مباشرة، وارتفعت تكلفة المسار إلى الجذر من 4 إلى 6 (4 للوصلة إلى DSW2 + 2 للوصلة DSW2–DSW1). المنفذ `Gi1/0/5` نحو الحاسوب بقي `Desg FWD` لأنه حافة لا يتأثر بالمزامنة.

وعند تشغيل وصلة جديدة بين سويتشين تجري المصافحة:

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

- **خلط الدور بالحالة**: «المنفذ Alternate» دور، و«Discarding» حالة؛ والمنفذ المعيّن قد يكون مؤقتاً في Discarding أثناء المصافحة.
- **الظن أن Discarding يتعلم عناوين MAC**؛ التعلم يبدأ في Learning.
- **توقع تقارب سريع على وصلة Half duplex**؛ نوعها `Shr` فتعود المؤقتات البطيئة.
- **قراءة `BLK` في RSTP على أنها Blocking الكلاسيكية**؛ هي Discarding.
- **نسيان أن منافذ الحافة لا تولد تغيير طوبولوجيا**، فيُبحث عن سبب TC في منافذ الحواسيب بدلاً من الوصلات بين السويتشات.

#### استكشاف الأعطال

1. `show spanning-tree vlan <id>`: عمودا Role وSts لكل منفذ، وعمود Type (`P2p`/`Shr`/`Edge`).
2. `show spanning-tree interface <if> detail`: عدد BPDU المرسلة والمستقبلة؛ منفذ لا يستقبل BPDU وهو ليس حافة قد يكون مشكلة وصلة أحادية الاتجاه.
3. `show spanning-tree detail | include occurr|from`: عدد تغييرات الطوبولوجيا وآخر منفذ تسبب بها؛ التغييرات المتكررة تعني وصلة تتذبذب.
4. `show interfaces <if>`: Duplex؛ إن كان Half فنوع الوصلة مشترك.
5. `show spanning-tree summary`: الوضع `rapid-pvst` وعدد المنافذ في كل حالة لكل VLAN.
6. `show spanning-tree inconsistentports`: المنافذ المحجوبة بحماية مثل Root guard أو Loop guard.

#### نقاط مهمة للامتحان

- أدوار RSTP: **Root** و**Designated** و**Alternate** و**Backup** و**Disabled**؛ والحافة خاصية.
- حالات RSTP ثلاث: **Discarding** و**Learning** و**Forwarding**؛ والتعلم يبدأ من Learning.
- Alternate مسار بديل عبر سويتش آخر، وBackup احتياط على السويتش نفسه في وسط مشترك.
- Hello = 2 ثانية، والجار مفقود بعد 3 Hellos، وكل سويتش يرسل BPDU في RSTP.
- المصافحة Proposal/Agreement تعمل على وصلات `P2p` (Full duplex) فقط.
- تغيير الطوبولوجيا في RSTP = انتقال منفذ غير حافة إلى Forwarding.

#### أسئلة مراجعة

1. ما الفرق بين حالتي Discarding وLearning في RSTP؟
   <details><summary>الإجابة</summary>كلتاهما لا تمرر إطارات البيانات، لكن Learning يتعلم عناوين MAC من الإطارات الواردة تمهيداً للإرسال، بينما Discarding لا يتعلم ولا يمرر.</details>
2. منفذ يظهر `Altn BLK`. ماذا يحدث له إذا تعطل المنفذ الجذري على السويتش نفسه؟
   <details><summary>الإجابة</summary>يتحول فوراً تقريباً إلى منفذ جذري في حالة Forwarding، لأن RSTP أعده مسبقاً بديلاً، دون انتظار مؤقتات Max Age أو Forward Delay.</details>
3. وصلة بين سويتشين تعمل Half duplex بسبب خطأ في التفاوض. كيف يؤثر ذلك على تقارب RSTP؟
   <details><summary>الإجابة</summary>يصبح نوع الوصلة `Shr` (مشتركة)، فلا تجري المصافحة السريعة Proposal/Agreement، ويعود المنفذ إلى الانتقال بالمؤقتات (Forward Delay)، فيبطؤ التقارب. والحل إصلاح Duplex أو فرض `link-type point-to-point` إن كانت الوصلة فعلاً نقطة إلى نقطة.</details>
4. لماذا لا يسبب إطفاء حاسوب على منفذ PortFast تغيير طوبولوجيا في RSTP؟
   <details><summary>الإجابة</summary>لأن RSTP لا يعد تغييراً إلا انتقال منفذ غير حافة إلى Forwarding؛ منافذ الحافة مستثناة، فلا تُرسل علامة TC ولا تُمسح جداول MAC.</details>
5. كل كم ثانية يرسل سويتش غير جذري BPDU في Rapid PVST+؟ وبعد كم يُعد الجار مفقوداً؟
   <details><summary>الإجابة</summary>كل 2 ثانية (Hello time) على منافذه المعيّنة، ويُعد الجار مفقوداً بعد ثلاث رسائل فائتة، أي نحو 6 ثوانٍ.</details>
6. ما الذي يعنيه `BKN*` في عمود الحالة؟
   <details><summary>الإجابة</summary>أن المنفذ محجوب بسبب حالة عدم اتساق (Inconsistent)، ويُذكر السبب في عمود Type، مثل `ROOT_Inc` لـ Root guard أو `LOOP_Inc` لـ Loop guard.</details>

#### اللابات وبنك الأسئلة

- [لاب 08-01: Rapid PVST+ Root Tuning, PortFast, BPDU Guard and Root Guard](../../../ccna/08-stp-and-etherchannel/labs/ccna-lab-08-01-rapid-pvst-tuning/README.md) — المستوى الأساسي.
- [لاب 08-02: LACP, PAgP and Static EtherChannel (Layer 2 and Layer 3)](../../../ccna/08-stp-and-etherchannel/labs/ccna-lab-08-02-lacp-etherchannel/README.md) — المستوى المتوسط.
- [لاب 08-03: Redundant Layer 2 Design - Failure Drills and Latent-Fault Analysis](../../../ccna/08-stp-and-etherchannel/labs/ccna-lab-08-03-l2-failure-analysis/README.md) — المستوى المتقدم.
- لا يوجد بنك أسئلة خاص بالإصدار 2.0 بعد؛ استخدم [بنك أسئلة الموضوع 2.5.b في الإصدار 1.1](../../../questions/ccna-200-301-v1.1/2.5.b.yaml).
- [وحدة CCNA 08: STP and EtherChannel](../../../ccna/08-stp-and-etherchannel/README.md).
- أقسام مرتبطة: [2.5.b في كتاب الإصدار 1.1](../ccna-200-301-v1.1/02-network-access.md#topic-2.5.b)، و[3.1.c في كتاب ENCOR](../encor-350-401-v1.2/03-infrastructure.md#topic-3.1.c).

<a id="topic-2.5.c"></a>
### 2.5.c — ميزة PortFast (PortFast)

#### الشرح

**PortFast** يجعل المنفذ **منفذ حافة (Edge port)** في Rapid PVST+: ينتقل إلى **Forwarding فوراً** حين يصبح الرابط up، دون المرور بمراحل Discarding وLearning، ولا يُرسل **تغيير طوبولوجيا (TC)** حين يتذبذب. وهو مصمم للمنافذ المتصلة **بجهاز طرفي واحد** لا يمكن أن يصنع حلقة: حاسوب، أو طابعة، أو هاتف، أو نقطة وصول، أو خادم.

**لماذا نحتاجه؟** المنفذ نحو حاسوب لا يتلقى BPDU، فلا تجري معه مصافحة Proposal/Agreement. دون PortFast يبقى المنفذ في Discarding ثم Learning بطول Forward Delay لكل منهما (15 + 15 = **30 ثانية**). خلال هذه المدة يرسل الحاسوب طلب DHCP فلا يصل، فيأخذ عنواناً من نطاق `169.254.0.0/16` (APIPA) أو يتأخر دخوله إلى النطاق، وتفشل إقلاعات الشبكة PXE. كما أن كل إطفاء وتشغيل لحاسوب على منفذ غير حافة يُرسل TC يمسح جداول MAC في الشبكة فيزيد الغمر (Flooding).

**الأوامر** (الصيغ تختلف قليلاً بين إصدارات IOS، فالحديثة تضيف الكلمة `edge`):

| النطاق | الأمر | ينطبق على |
|---|---|---|
| منفذ واحد | `spanning-tree portfast` (ويظهر في بعض الإصدارات `spanning-tree portfast edge`) | منفذ في وضع الوصول |
| منفذ Trunk نحو جهاز طرفي | `spanning-tree portfast trunk` أو `spanning-tree portfast edge trunk` | Trunk نحو خادم افتراضي أو جدار ناري أو AP بوضع Trunk |
| كل المنافذ | `spanning-tree portfast default` أو `spanning-tree portfast edge default` (أمر عام) | **منافذ الوصول فقط**، لا الـ Trunks |
| استثناء منفذ | `spanning-tree portfast disable` | منفذ وصول لا تريد أن يكون حافة رغم الأمر العام |

عند كتابة الأمر على منفذ يعرض IOS تحذيراً بأن PortFast يجب أن يُفعَّل فقط على منافذ متصلة بجهاز طرفي واحد، وأن توصيل سويتش أو موزع أو جسر به قد يسبب حلقات مؤقتة.

**ماذا لو وصلت BPDU إلى منفذ PortFast؟** في RSTP يفقد المنفذ صفة الحافة فوراً (يصبح منفذاً عادياً) ويشارك في STP بشكل طبيعي. هذا يحمي من الحلقة الدائمة، لكن خلال اللحظات الأولى قد تمر حلقة قصيرة، ولا يُغلق المنفذ. لذلك يُقرن PortFast دائماً بـ **BPDU guard** (الموضوع 2.5.d) الذي يغلق المنفذ عند أول BPDU. والأمر العام `spanning-tree portfast bpduguard default` (أو `portfast edge bpduguard default`) يفعّل BPDU guard على كل منفذ يعمل حافة.

**أين لا تستخدمه؟** على المنافذ بين السويتشات (وصول–توزيع، توزيع–نواة)، وعلى أي منفذ قد يتصل بسويتش صغير أو جسر. PortFast على وصلة بين سويتشين قد يجعلها تمرر قبل أن يكتمل حساب الشجرة، فتتكون حلقة مؤقتة.

#### مثال عملي

سويتش وصول: كل منافذ الحواسيب حافة بأمر عام مع BPDU guard، ومنفذ Trunk نحو خادم افتراضي حافة صراحة، والوصلات العلوية بلا PortFast.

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

المخرجات تمثيلية، ونص التحذير يختلف حسب الإصدار. لاحظ `Edge` في عمود Type للمنفذ `Gi1/0/5` (حاسوب) و`Gi1/0/40` (Trunk نحو خادم)، وغيابها عن الوصلتين العلويتين لأنهما Trunks لم نطبق عليهما `portfast trunk`، والأمر العام لا يشمل الـ Trunks.

**مقارنة زمنية** لحاسوب يُشغَّل على منفذ وصول:

| الحالة | الوقت حتى إرسال البيانات تقريباً |
|---|---|
| منفذ بلا PortFast (لا مصافحة مع حاسوب) | Discarding ثم Learning = 15 + 15 = 30 ثانية بعد الرابط |
| منفذ PortFast | فور أن يصبح الرابط up |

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

- **PortFast على وصلة بين سويتشين** لتسريع الإقلاع، فتتكون حلقة مؤقتة أو دائمة إذا اقترن بإعدادات أخرى خاطئة.
- **توقع أن `spanning-tree portfast default` يشمل منافذ الـ Trunk** نحو الخوادم؛ يجب `portfast trunk` صراحة.
- **PortFast دون BPDU guard** على منافذ المستخدمين، فيمكن لسويتش صغير أن يدخل في الشجرة ويغير الجذر أو المسارات.
- **الظن أن PortFast يتجاوز الأمن أو يغير الـ VLAN**؛ هو يغير توقيت STP فقط.
- **البحث عن مشكلة DHCP في الخادم** بينما السبب منفذ بلا PortFast يتأخر 30 ثانية.

#### استكشاف الأعطال

1. `show spanning-tree interface <if> portfast`: هل PortFast مفعل لكل VLAN على المنفذ؟
2. `show spanning-tree interface <if> detail`: سطر يذكر أن المنفذ في وضع portfast edge، وعدد BPDU المستقبلة (يجب أن يكون صفراً على منفذ حافة سليم).
3. `show spanning-tree vlan <id>`: كلمة `Edge` في عمود Type.
4. `show running-config | include portfast`: الأوامر العامة الموجودة.
5. جهاز يأخذ عنوان APIPA بعد الإقلاع ثم يحصل على عنوان صحيح لاحقاً: علامة كلاسيكية على غياب PortFast.
6. منفذ PortFast يفقد صفة Edge: يستقبل BPDU، فابحث عن جهاز يعمل جسراً خلفه.

#### نقاط مهمة للامتحان

- PortFast = منفذ **Edge**: Forwarding فوراً، ولا يولد TC عند التذبذب.
- مخصص لمنافذ الأجهزة الطرفية فقط، وليس للوصلات بين السويتشات.
- `spanning-tree portfast default` يشمل **منافذ الوصول فقط**؛ للـ Trunk نحو خادم: `spanning-tree portfast trunk` (أو `edge trunk`).
- منفذ PortFast يستقبل BPDU يفقد صفة الحافة؛ ومع BPDU guard يُغلق `err-disabled`.
- دون PortFast ينتظر منفذ الحاسوب نحو 30 ثانية (Forward Delay مرتين).

#### أسئلة مراجعة

1. مستخدمون يشكون من أن حواسيبهم تحصل على عنوان `169.254.x.x` عند الإقلاع ثم تعمل بعد دقيقة. ما أول ما تفحصه في السويتش؟
   <details><summary>الإجابة</summary>هل PortFast مفعل على منافذهم (`show spanning-tree interface <if> portfast`). دونه يبقى المنفذ نحو 30 ثانية لا يمرر، فتنتهي مهلة طلب DHCP ويلجأ النظام إلى APIPA.</details>
2. ضبطت `spanning-tree portfast default`، لكن منفذ الـ Trunk نحو مضيف ESXi لا يظهر Edge. لماذا؟ وما الحل؟
   <details><summary>الإجابة</summary>لأن الأمر العام يطبَّق على منافذ الوصول فقط. الحل على المنفذ نفسه: `spanning-tree portfast trunk` (أو `spanning-tree portfast edge trunk` حسب الإصدار).</details>
3. ماذا يحدث في RSTP إذا وصلت BPDU إلى منفذ PortFast لا يعمل عليه BPDU guard؟
   <details><summary>الإجابة</summary>يفقد المنفذ صفة الحافة ويصبح منفذاً عادياً يشارك في حساب الشجرة، فقد يُحجب أو يبقى مرسِلاً حسب دوره. لا يُغلق المنفذ.</details>
4. لماذا لا تضع PortFast على الوصلة بين سويتش الوصول وسويتش التوزيع لتسريع التقارب؟
   <details><summary>الإجابة</summary>لأن المنفذ سيرسل فوراً قبل أن تتحقق الشجرة من عدم وجود حلقة، فقد تتكون حلقة مؤقتة. والوصلات بين السويتشات تتقارب أصلاً بسرعة بمصافحة Proposal/Agreement دون حاجة إلى PortFast.</details>
5. لماذا يقلل PortFast الغمر (Flooding) في الشبكة؟
   <details><summary>الإجابة</summary>لأن تذبذب منافذ الحافة لا يُرسل إشعار تغيير طوبولوجيا، فلا تُمسح جداول MAC في السويتشات الأخرى، فلا تضطر إلى غمر الإطارات حتى تعيد التعلم.</details>

#### اللابات وبنك الأسئلة

- [لاب 08-01: Rapid PVST+ Root Tuning, PortFast, BPDU Guard and Root Guard](../../../ccna/08-stp-and-etherchannel/labs/ccna-lab-08-01-rapid-pvst-tuning/README.md) — المستوى الأساسي.
- [لاب 03-02: Access-Port Standards, Storm Control and MAC Address Table Management](../../../ccna/03-ethernet-and-switching/labs/ccna-lab-03-02-interface-tuning-storm-control/README.md) — المستوى المتوسط.
- [لاب 03-03: Err-Disabled Ports, Violation Handling and MAC Flapping Investigation](../../../ccna/03-ethernet-and-switching/labs/ccna-lab-03-03-errdisable-mac-flapping/README.md) — المستوى المتقدم.
- [لاب 08-03: Redundant Layer 2 Design - Failure Drills and Latent-Fault Analysis](../../../ccna/08-stp-and-etherchannel/labs/ccna-lab-08-03-l2-failure-analysis/README.md) — المستوى المتقدم.
- لا يوجد بنك أسئلة خاص بالإصدار 2.0 بعد؛ استخدم [بنك أسئلة الموضوع 2.5.c في الإصدار 1.1](../../../questions/ccna-200-301-v1.1/2.5.c.yaml).
- [وحدة CCNA 08: STP and EtherChannel](../../../ccna/08-stp-and-etherchannel/README.md).
- أقسام مرتبطة: [2.5.c في كتاب الإصدار 1.1](../ccna-200-301-v1.1/02-network-access.md#topic-2.5.c).

<a id="topic-2.5.d"></a>
### 2.5.d — حماية الجذر وحماية الحلقة وحماية BPDU (Root guard, loop guard, and BPDU guard)

#### الشرح

الشجرة الممتدة تثق بكل BPDU تصلها. هذه الثقة تصنع ثلاثة أخطار: جهاز جديد بأولوية منخفضة يسرق دور الجذر، وجهاز غير مُدار يُوصل بمنفذ مستخدم فيصنع حلقة، ووصلة تفقد اتجاهاً واحداً فيتوقف وصول BPDU فيظن السويتش أن الطريق آمن فيفتح منفذاً محجوباً. لكل خطر ميزة حماية. لاحظ أن الإصدار 2.0 **أسقط BPDU filter** من قائمة هذا الموضوع وأبقى الثلاث التالية.

**1. حماية BPDU (BPDU guard).** تُفعَّل على **منافذ الحافة** (منافذ الأجهزة الطرفية). إذا استقبل المنفذ **أي** BPDU، يُغلقه السويتش فوراً ويضعه في حالة **err-disabled**. الفكرة: منفذ الحاسوب لا يجب أن يرى BPDU أبداً، فوصولها يعني أن أحدهم وصل سويتشاً أو جسراً.

- على المنفذ: `spanning-tree bpduguard enable` (يعمل حتى دون PortFast).
- عاماً: `spanning-tree portfast bpduguard default` (أو `portfast edge bpduguard default`)، ويطبَّق على المنافذ التي تعمل حافة فعلياً.
- الاسترجاع: يدوياً بـ `shutdown` ثم `no shutdown` بعد إزالة السبب، أو تلقائياً بـ `errdisable recovery cause bpduguard` مع `errdisable recovery interval <ثوانٍ>` (الافتراضي 300 ثانية). الاسترجاع التلقائي دون إزالة السبب يعني أن المنفذ سيُغلق مجدداً.

**2. حماية الجذر (Root guard).** تُفعَّل على **المنافذ المعيّنة** التي يجب ألا يأتي منها الجذر أبداً، أي منافذ سويتشات التوزيع النازلة نحو سويتشات الوصول، أو المنافذ نحو شبكة شريك أو عميل. إذا استقبل المنفذ **BPDU أفضل (Superior)**، أي BPDU تعلن جذراً أفضل من الجذر الحالي، لا يقبله السويتش، بل يضع المنفذ في حالة **root-inconsistent** (محجوب، لا يمرر) لتلك الـ VLAN. وعندما تتوقف الـ BPDU الأفضل يعود المنفذ **تلقائياً** إلى عمله دون تدخل.

- على المنفذ: `spanning-tree guard root`.
- تحمي **مكان الجذر** الذي صممته في 2.5.a.

**3. حماية الحلقة (Loop guard).** تُفعَّل على المنافذ **غير المعيّنة**، أي المنافذ **الجذرية والبديلة** على الوصلات من نقطة إلى نقطة بين السويتشات. المشكلة التي تعالجها: وصلة ألياف تفقد اتجاه الاستقبال (Unidirectional link)، فيتوقف وصول BPDU إلى منفذ بديل محجوب، فيظن السويتش أن الجار اختفى ويحوّل المنفذ إلى معيّن مرسِل، فتتكون حلقة. مع Loop guard، إذا توقفت BPDU عن منفذ غير معيّن، يوضع في حالة **loop-inconsistent** (محجوب) بدلاً من أن يرسل. وحين تعود BPDU يعود **تلقائياً**.

- على المنفذ: `spanning-tree guard loop`، أو عاماً: `spanning-tree loopguard default`.
- Root guard وLoop guard **لا يُجمعان على المنفذ نفسه**: الأول لمنافذ معيّنة والثاني لمنافذ جذرية وبديلة.
- يكمّلها بروتوكول **UDLD** الذي يكتشف الوصلات أحادية الاتجاه مباشرة، لكنه خارج نص هذا الموضوع.

| الميزة | أين | ما يطلقها | النتيجة | الاسترجاع |
|---|---|---|---|---|
| BPDU guard | منافذ الحافة (أجهزة طرفية) | استقبال **أي** BPDU | **err-disabled** (المنفذ مغلق) | يدوي، أو `errdisable recovery` |
| Root guard | المنافذ المعيّنة نحو الأسفل | BPDU **أفضل** | **root-inconsistent** (محجوب) | تلقائي عند توقف BPDU الأفضل |
| Loop guard | المنافذ الجذرية والبديلة | **توقف** BPDU | **loop-inconsistent** (محجوب) | تلقائي عند عودة BPDU |

**رسائل السجل** المرتبطة (الصيغة حسب الإصدار): `%SPANTREE-2-BLOCK_BPDUGUARD` ثم `%PM-4-ERR_DISABLE` لحماية BPDU، و`%SPANTREE-2-ROOTGUARD_BLOCK` لحماية الجذر، و`%SPANTREE-2-LOOPGUARD_BLOCK` لحماية الحلقة.

#### مثال عملي

التصميم: DSW1 جذر، وASW1 تحته. المنافذ الطرفية على ASW1 محمية بـ BPDU guard، ومنفذ DSW1 النازل نحو ASW1 بـ Root guard، والحماية من الحلقة عامة على ASW1.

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

**حدث 1 — مستخدم وصل سويتشاً منزلياً في `Gi1/0/7` على ASW1:**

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

المخرجات تمثيلية. بقي DSW1 جذراً، وحُجب المنفذ نحو ASW1 في VLAN 10 وحدها. ولأن Root guard مفعل أيضاً على منفذ DSW2 النازل، يُحجب ذلك المنفذ كذلك، فتنعزل VLAN 10 على ASW1 عن التوزيع حتى يُصحَّح الخطأ، بينما تبقى بقية الشبكة سليمة. لو كان Root guard على DSW1 وحده لدخلت BPDU الأفضل عبر DSW2 وأصبح ASW1 جذراً للشبكة كلها، ولهذا يُفعَّل على كل المنافذ النازلة في التوزيع. عند إرجاع الأولوية الصحيحة تتوقف الـ BPDU الأفضل ويعود المنفذ تلقائياً.

**حدث 3 — وصلة ألياف ASW1–DSW2 فقدت اتجاه الاستقبال نحو ASW1:** المنفذ البديل `Gi1/0/50` توقف عن تلقي BPDU، فبدلاً من التحول إلى معيّن مرسِل يظهر `BKN*` مع `*LOOP_Inc`، ويمنع Loop guard الحلقة.

```mermaid
flowchart TB
    DSW1["DSW1 - root<br/>root guard on Gi1/0/1"] -- "Gi1/0/1 (designated)" --- ASW1["ASW1<br/>loopguard default"]
    DSW2["DSW2"] -- "fiber - Gi1/0/50 Altn<br/>loop guard: BPDUs stop = LOOP_Inc" --- ASW1
    DSW1 --- DSW2
    ASW1 -- "Gi1/0/7 edge + BPDU guard" --- RG["Rogue switch<br/>sends BPDU = err-disabled"]
```

#### الأخطاء الشائعة

- **Root guard على المنفذ الجذري** لسويتش الوصول (نحو التوزيع): يحجب المسار الشرعي إلى الجذر نفسه.
- **BPDU guard على وصلة بين سويتشين**: تُغلق الوصلة فوراً.
- **الخلط بين النتائج**: BPDU guard يُغلق المنفذ (err-disabled، يحتاج استرجاعاً)، بينما Root guard وLoop guard يحجبان المنفذ ويعود وحده.
- **تفعيل الاسترجاع التلقائي ونسيان السبب**: المنفذ يعود كل بضع دقائق ثم يُغلق، مع اضطراب متكرر.
- **Loop guard وRoot guard على المنفذ نفسه**؛ الدوران متعارضان.
- **البحث عن BPDU filter في الإصدار 2.0**؛ لم يعد ضمن قائمة الموضوع (لكنه ما زال ميزة موجودة في IOS).

#### استكشاف الأعطال

1. `show interfaces status err-disabled`: المنافذ المغلقة وسبب كل منها (`bpduguard`).
2. `show spanning-tree inconsistentports`: المنافذ المحجوبة بـ Root guard أو Loop guard ولأي VLAN.
3. `show spanning-tree vlan <id>`: `BKN*` مع `*ROOT_Inc` أو `*LOOP_Inc`.
4. `show spanning-tree interface <if> detail`: هل الحماية مفعلة على المنفذ؟ وما عدد BPDU المستقبلة؟
5. `show spanning-tree summary`: هل BPDU guard وLoop guard العامان مفعلان؟
6. `show errdisable recovery`: الأسباب المفعل استرجاعها والمدة المتبقية لكل منفذ.
7. `show logging | include SPANTREE|ERR_DISABLE`: تسلسل الأحداث ووقتها.

#### نقاط مهمة للامتحان

- **BPDU guard**: منافذ الحافة؛ أي BPDU ← **err-disabled**؛ استرجاع يدوي أو `errdisable recovery` (افتراضي 300 ثانية).
- **Root guard**: منافذ معيّنة؛ BPDU **أفضل** ← **root-inconsistent**؛ يعود تلقائياً. الأمر `spanning-tree guard root`.
- **Loop guard**: منافذ جذرية وبديلة؛ **توقف** BPDU ← **loop-inconsistent**؛ يعود تلقائياً. الأمر `spanning-tree guard loop` أو `spanning-tree loopguard default`.
- عاماً: `spanning-tree portfast bpduguard default` يطبق BPDU guard على منافذ الحافة.
- `show spanning-tree inconsistentports` و`show interfaces status err-disabled` هما أمرا التحقق الرئيسيان.
- BPDU filter لم يعد ضمن نص الموضوع في الإصدار 2.0.

#### أسئلة مراجعة

1. وصل موظف سويتشاً صغيراً في منفذ مكتبه فتوقف المنفذ تماماً. ما الميزة التي فعلت ذلك؟ وكيف تعيده؟
   <details><summary>الإجابة</summary>BPDU guard: استقبل المنفذ BPDU فوُضع في `err-disabled`. يُزال السويتش ثم `shutdown` و`no shutdown` على المنفذ، أو ينتظر الاسترجاع التلقائي إن كان `errdisable recovery cause bpduguard` مفعلاً.</details>
2. أين تضع Root guard في تصميم من طبقتين: التوزيع (الجذر) والوصول؟ ولماذا ليس على منافذ الوصول العلوية؟
   <details><summary>الإجابة</summary>على منافذ سويتشات التوزيع النازلة نحو سويتشات الوصول، لأنها منافذ معيّنة يجب ألا يأتي منها جذر. أما المنافذ العلوية على سويتشات الوصول فهي جذرية أو بديلة، ومن خلالها تصل BPDU الجذر الشرعي، فوضع Root guard عليها يحجب المسار الصحيح.</details>
3. منفذ ظهر `BKN*` مع `*ROOT_Inc`، ثم عاد إلى `FWD` بعد دقيقة دون أن يلمسه أحد. ماذا حدث؟
   <details><summary>الإجابة</summary>وصلت إلى المنفذ BPDU أفضل فحجبه Root guard، ثم توقفت تلك الـ BPDU (صُحح الإعداد أو فُصل الجهاز) فعاد المنفذ تلقائياً؛ Root guard لا يحتاج استرجاعاً يدوياً.</details>
4. ما المشكلة التي يمنعها Loop guard تحديداً؟
   <details><summary>الإجابة</summary>تحول منفذ بديل أو جذري إلى معيّن مرسِل لأن BPDU توقفت عن الوصول إليه بسبب عطل أحادي الاتجاه أو مشكلة برمجية، مع أن الجار ما زال يرسل بيانات، فتتكون حلقة. Loop guard يضعه في `loop-inconsistent` بدلاً من ذلك.</details>
5. لماذا لا تجمع Root guard وLoop guard على المنفذ نفسه؟
   <details><summary>الإجابة</summary>لأن Root guard مصمم للمنافذ المعيّنة التي يجب ألا تصبح جذرية، وLoop guard للمنافذ الجذرية والبديلة التي يجب ألا تصبح معيّنة عند انقطاع BPDU؛ الدوران متعاكسان، وIOS لا يسمح بالاثنين معاً على منفذ.</details>
6. فعّلت `errdisable recovery cause bpduguard` ولاحظت أن منفذاً يعود ثم يُغلق كل 5 دقائق. ماذا يعني ذلك؟
   <details><summary>الإجابة</summary>أن مصدر BPDU ما زال متصلاً بالمنفذ؛ الاسترجاع التلقائي يعيد المنفذ بعد المهلة (300 ثانية افتراضياً)، فيستقبل BPDU مجدداً ويُغلق. يجب إزالة الجهاز المسبب.</details>

#### اللابات وبنك الأسئلة

- [لاب 08-01: Rapid PVST+ Root Tuning, PortFast, BPDU Guard and Root Guard](../../../ccna/08-stp-and-etherchannel/labs/ccna-lab-08-01-rapid-pvst-tuning/README.md) — المستوى الأساسي.
- [لاب 03-02: Access-Port Standards, Storm Control and MAC Address Table Management](../../../ccna/03-ethernet-and-switching/labs/ccna-lab-03-02-interface-tuning-storm-control/README.md) — المستوى المتوسط.
- [لاب 03-03: Err-Disabled Ports, Violation Handling and MAC Flapping Investigation](../../../ccna/03-ethernet-and-switching/labs/ccna-lab-03-03-errdisable-mac-flapping/README.md) — المستوى المتقدم.
- [لاب 08-03: Redundant Layer 2 Design - Failure Drills and Latent-Fault Analysis](../../../ccna/08-stp-and-etherchannel/labs/ccna-lab-08-03-l2-failure-analysis/README.md) — المستوى المتقدم.
- لا يوجد بنك أسئلة خاص بالإصدار 2.0 بعد؛ استخدم [بنك أسئلة الموضوع 2.5.d في الإصدار 1.1](../../../questions/ccna-200-301-v1.1/2.5.d.yaml) (يشمل BPDU filter أيضاً، وهو خارج الإصدار 2.0).
- [وحدة CCNA 08: STP and EtherChannel](../../../ccna/08-stp-and-etherchannel/README.md).
- أقسام مرتبطة: [2.5.d في كتاب الإصدار 1.1](../ccna-200-301-v1.1/02-network-access.md#topic-2.5.d)، و[3.1.c في كتاب ENCOR](../encor-350-401-v1.2/03-infrastructure.md#topic-3.1.c).
