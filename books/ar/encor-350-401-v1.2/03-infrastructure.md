## الفصل 3 — البنية التحتية (Infrastructure)

هذا الفصل هو قلب امتحان ENCOR وأثقل مجالاته وزناً (30%). يبدأ بالطبقة الثانية: الـ Trunk بمعيار 802.1Q وبروتوكول DTP، وقنوات EtherChannel الثابتة والديناميكية، وبروتوكولات الشجرة الممتدة الحديثة RSTP وMST مع ميزات الحماية. ثم ينتقل إلى الطبقة الثالثة: مقارنة EIGRP بـ OSPF، وإعداد OSPFv2/v3 في مناطق متعددة مع التلخيص والتصفية، وeBGP بين جارين مباشرين وخوارزمية اختيار أفضل مسار، والتوجيه المبني على السياسات (PBR). ويختم بخدمات IP: مزامنة الوقت بـ NTP وPTP، وترجمة العناوين NAT/PAT، وبروتوكولات التكرار في البوابة الأولى HSRP وVRRP، وبروتوكولات البث المتعدد من فحص RPF إلى MSDP.

المستوى المطلوب هنا أعلى من CCNA بوضوح: لا يكفي أن تعرف الأمر، بل يجب أن تفهم لماذا يتصرف البروتوكول كما يتصرف، وأن تقرأ مخرجات `show` وتستنتج منها العطل، وأن تختار بين البدائل لأسباب تصميمية. تستخدم أمثلة الطبقة الثانية مخطط حرم جامعي واحداً: سويتشا توزيع DSW1 وDSW2 مربوطان بقناة Po1، وسويتشا وصول ASW1 وASW2 كل منهما موصول بالسويتشين، والـ Trunks تحمل الشبكات 10 و20 و30 و40 و99 مع شبكة أصلية 999، وهو المخطط نفسه في لاب الوحدة الأولى. كل المخرجات في هذا الفصل تمثيلية بصيغة IOS XE ما لم يُذكر غير ذلك.

<a id="topic-3.1.a"></a>
### 3.1.a — استكشاف أعطال الـ Trunk الثابت والديناميكي بمعيار 802.1Q (Troubleshoot static and dynamic 802.1q trunking protocols)

#### الشرح

يندرج هذا الموضوع تحت الهدف 3.1 «الطبقة الثانية (Layer 2)»، والفعل المطلوب فيه هو **استكشاف الأعطال (Troubleshoot)**، أي أن الامتحان يفترض أنك تعرف الإعداد من CCNA، ويريد منك أن تقرأ حالة منفذ Trunk لا يعمل كما يجب وتحدد السبب بدقة.

**المنفذ الجذعي (Trunk)** منفذ يحمل إطارات أكثر من شبكة VLAN على رابط واحد، ويميز بينها بإضافة **وسم (Tag)** إلى الإطار. المعيار المستخدم اليوم هو **IEEE 802.1Q**، أما بروتوكول Cisco القديم **ISL** فقد أُلغي، ولا تدعمه سويتشات Catalyst 9000؛ ولهذا لا يلزم عليها الأمر `switchport trunk encapsulation` (ولا يقبله أغلب طرازاتها أصلاً)، بينما يلزم على بعض السويتشات الأقدم التي تدعم النوعين أن تكتب `switchport trunk encapsulation dot1q` قبل `switchport mode trunk`، وإلا رُفض الأمر.

**بنية وسم 802.1Q:** يُدرج السويتش 4 بايتات بين عنوان MAC المصدر وحقل النوع (EtherType)، فيزيد حجم الإطار الأقصى من 1518 إلى 1522 بايتاً، ويعيد حساب حقل FCS. والحقول:

| الحقل | الطول | المعنى |
|---|---|---|
| TPID | 16 بت | القيمة `0x8100` وتعني «هذا إطار موسوم» |
| PCP (أولوية 802.1p) | 3 بتات | أولوية من 0 إلى 7 تُستخدم في جودة الخدمة (CoS) |
| DEI | 1 بت | مؤشر قابلية الإسقاط عند الازدحام |
| VID | 12 بتاً | رقم VLAN، فيكون المدى 0–4095، والصالح للاستخدام 1–4094 |

**الشبكة الأصلية (Native VLAN):** الإطارات التابعة لها تُرسل على الـ Trunk **دون وسم**، وأي إطار غير موسوم يصل إلى المنفذ يُنسب إليها. افتراضياً هي VLAN 1، وتُغيَّر بـ `switchport trunk native vlan <id>`. يجب أن تتطابق على الطرفين، وإلا «تسربت» الإطارات بين شبكتين: ما يرسله طرف على VLAN 999 دون وسم يستقبله الآخر على VLAN 1. ويمكن إلزام السويتش بوسم الشبكة الأصلية أيضاً بالأمر العام `vlan dot1q tag native` على المنصات التي تدعمه، وهذا من وسائل الحد من هجوم **الوسم المزدوج (Double tagging)**.

**الـ Trunk الثابت والديناميكي:** «الثابت» يعني أنك فرضت الوضع بـ `switchport mode trunk`، و«الديناميكي» يعني أن المنفذ يتفاوض مع جاره ببروتوكول **DTP (Dynamic Trunking Protocol)**، وهو بروتوكول خاص بـ Cisco يرسل رسائله دورياً إلى عنوان MAC المتعدد `01-00-0C-CC-CC-CC`. أوضاع المنفذ:

- `switchport mode access`: منفذ وصول دائماً، ولا يصبح Trunk.
- `switchport mode trunk`: Trunk دائماً، ويرسل رسائل DTP ليدعو الطرف الآخر.
- `switchport mode dynamic desirable`: يبادر بطلب Trunk، ويصبح Trunk إذا كان الجار trunk أو desirable أو auto.
- `switchport mode dynamic auto`: لا يبادر، ويقبل Trunk فقط إذا بادر الجار. وهو الوضع الافتراضي على أغلب سويتشات Catalyst الحالية، وقد يختلف على المنصات الأقدم حسب الطراز.
- `switchport nonegotiate`: يوقف إرسال DTP، ويُستخدم مع `mode trunk` أو `mode access` فقط.

**نتيجة التفاوض بحسب وضعي الطرفين:**

| الطرف A \ الطرف B | access | dynamic auto | dynamic desirable | trunk | trunk + nonegotiate |
|---|---|---|---|---|---|
| access | Access | Access | Access | تعارض | تعارض |
| dynamic auto | Access | **Access** | Trunk | Trunk | تعارض |
| dynamic desirable | Access | Trunk | Trunk | Trunk | تعارض |
| trunk | تعارض | Trunk | Trunk | Trunk | Trunk |

الخانة الأشهر في الأسئلة: **auto مع auto = Access**، لأن أحداً لا يبادر. و«تعارض» تعني أن طرفاً يرسل إطارات موسومة والآخر يتوقعها غير موسومة، فلا يعمل إلا مرور الشبكة الأصلية/شبكة الوصول جزئياً، وهذا خطأ تصميمي. ولاحظ أن الطرف الذي ضُبط عليه `trunk` مع `nonegotiate` لا يرسل DTP، فلا يستطيع جار ديناميكي أن يتعلم منه شيئاً فيبقى الجار Access بينما يبقى هو Trunk: وهذا تعارض أيضاً.

**DTP وVTP:** تحمل رسائل DTP اسم **نطاق VTP (VTP domain)**. إذا كان للطرفين اسما نطاق مختلفان، فإن الطرف الذي يعتمد على التفاوض الديناميكي (auto أو desirable) لا يصبح Trunk، وتظهر رسالة `%DTP-5-DOMAINMISMATCH`. الحل إما توحيد اسم النطاق أو فرض `mode trunk` على الطرفين.

**قائمة الشبكات المسموح بها (Allowed VLAN list):** افتراضياً يسمح الـ Trunk بكل الشبكات 1–4094. لكي تمر شبكة VLAN فعلياً عبر Trunk يجب أن تتحقق أربعة شروط، وهي الأقسام الأربعة في مخرجات `show interfaces trunk`: أن تكون في القائمة المسموح بها، وأن تكون **موجودة ونشطة** في قاعدة VLAN على السويتش، وأن تكون في حالة **Forwarding** في الشجرة الممتدة على هذا المنفذ، وألا تكون **مقصوصة (Pruned)** بـ VTP pruning.

**توصية التصميم:** في الشبكات الإنتاجية اضبط روابط السويتشات بـ `switchport mode trunk` و`switchport nonegotiate`، واضبط منافذ المستخدمين بـ `switchport mode access`، وحدد قائمة الشبكات المسموح بها صراحة، واختر شبكة أصلية غير مستخدمة. هذا يغلق باب هجوم **انتحال السويتش (Switch spoofing)** الذي يستغل منفذاً متروكاً على dynamic ليشكل منه Trunk.

```mermaid
flowchart TD
    A["الـ Trunk لا يمرر VLAN معينة"] --> B{"show interfaces trunk<br/>هل المنفذ مدرج أصلاً؟"}
    B -- "لا" --> C["show interfaces switchport<br/>قارن Administrative وOperational Mode<br/>وأوضاع DTP على الطرفين"]
    B -- "نعم" --> D{"هل الـ VLAN في Vlans allowed؟"}
    D -- "لا" --> E["أضفها بـ switchport trunk allowed vlan add"]
    D -- "نعم" --> F{"هل هي في allowed and active؟"}
    F -- "لا" --> G["أنشئ الـ VLAN على السويتش أو فعّلها"]
    F -- "نعم" --> H{"هل هي في forwarding and not pruned؟"}
    H -- "لا" --> I["افحص STP: حجب أو PVID_Inc أو Root/Loop Inconsistent<br/>وافحص VTP pruning"]
    H -- "نعم" --> J["افحص الشبكة الأصلية وجدول MAC والطرف الآخر"]
```

#### مثال عملي

رابط بين DSW1 (`Gi1/0/3`) وASW1 (`Gi1/0/49`). المطلوب Trunk ثابت يحمل 10,20,30,40,99 بشبكة أصلية 999 دون تفاوض:

```text
DSW1(config)# vlan 999
DSW1(config-vlan)# name NATIVE-UNUSED
DSW1(config)# interface GigabitEthernet1/0/3
DSW1(config-if)# description TRUNK-TO-ASW1
DSW1(config-if)# switchport mode trunk
DSW1(config-if)# switchport nonegotiate
DSW1(config-if)# switchport trunk native vlan 999
DSW1(config-if)# switchport trunk allowed vlan 10,20,30,40,99
```

وعلى ASW1 الإعداد المقابل نفسه. التحقق (مخرجات تمثيلية):

```text
DSW1# show interfaces trunk

Port        Mode             Encapsulation  Status        Native vlan
Gi1/0/3     on               802.1q         trunking      999

Port        Vlans allowed on trunk
Gi1/0/3     10,20,30,40,99

Port        Vlans allowed and active in management domain
Gi1/0/3     10,20,30,40,99

Port        Vlans in spanning tree forwarding state and not pruned
Gi1/0/3     10,20,30,40,99
```

العمود `Mode` يعرض `on` للوضع الثابت، و`desirable` أو `auto` إذا تكوّن الـ Trunk بالتفاوض. والآن عطل تمثيلي: نسي المهندس إعداد ASW1 فبقي منفذه على الوضع الافتراضي `dynamic auto`، ثم ضبط DSW1 على `nonegotiate`:

```text
ASW1# show interfaces GigabitEthernet1/0/49 switchport
Name: Gi1/0/49
Switchport: Enabled
Administrative Mode: dynamic auto
Operational Mode: static access
Administrative Trunking Encapsulation: dot1q
Negotiation of Trunking: On
Access Mode VLAN: 1 (default)
Trunking Native Mode VLAN: 1 (default)
Trunking VLANs Enabled: ALL
```

`Operational Mode: static access` يكشف أن التفاوض لم ينجح: ASW1 ينتظر من يبادر، وDSW1 لا يرسل DTP. وفي الوقت نفسه DSW1 يرسل إطارات موسومة والطرف الآخر منفذ وصول على VLAN 1. وإذا صُحح الوضع لكن بقيت الشبكة الأصلية 1 على ASW1، فسيظهر في السجل (تمثيلياً):

```text
%CDP-4-NATIVE_VLAN_MISMATCH: Native VLAN mismatch discovered on GigabitEthernet1/0/3 (999), with ASW1 GigabitEthernet1/0/49 (1).
%SPANTREE-2-RECV_PVID_ERR: Received BPDU with inconsistent peer vlan id 1 on GigabitEthernet1/0/3 VLAN999.
```

رسالة CDP مجرد تنبيه، أما رسالة STP فتعني أن Rapid PVST+ وضع المنفذ في حالة حجب **PVID inconsistent** للشبكتين المعنيتين حماية من الحلقة؛ وتراها في `show spanning-tree inconsistentports`. يعود المرور تلقائياً بعد توحيد الشبكة الأصلية.

#### الأخطاء الشائعة

- **ترك الطرفين على `dynamic auto`** وتوقع Trunk؛ النتيجة منفذ وصول.
- **كتابة `switchport trunk allowed vlan 50`** لإضافة شبكة جديدة، فتُستبدل القائمة كلها ويسقط المرور على بقية الشبكات. الصحيح `switchport trunk allowed vlan add 50`.
- **إضافة VLAN إلى قائمة الـ Trunk دون إنشائها** على السويتش الوسيط، فلا تظهر في «allowed and active».
- **عدم تطابق الشبكة الأصلية**، فيتسرب المرور بين شبكتين وتُحجب المنافذ بحالة PVID inconsistent.
- **`nonegotiate` على طرف ووضع ديناميكي على الآخر.**
- **اختلاف اسم نطاق VTP** مع الاعتماد على DTP، فيفشل التفاوض.
- **نسيان `encapsulation dot1q`** على منصة تدعم ISL، فيُرفض `mode trunk`.

#### استكشاف الأعطال

1. `show interfaces trunk`: إذا لم يظهر المنفذ فهو ليس Trunk تشغيلياً؛ انتقل إلى الخطوة 2. إذا ظهر فاقرأ الأقسام الأربعة لتحديد أين «تختفي» الشبكة.
2. `show interfaces <if> switchport` على الطرفين: قارن `Administrative Mode` بـ `Operational Mode`، وتحقق من `Negotiation of Trunking` والشبكة الأصلية.
3. `show dtp interface <if>` لرؤية حالة DTP والرسائل المرسلة والمستقبلة، وابحث في السجل عن `DTP-5-DOMAINMISMATCH`.
4. `show vlan brief` للتأكد من وجود الشبكة، و`show vtp status` لاسم النطاق ووضع VTP.
5. `show spanning-tree vlan <id>` و`show spanning-tree inconsistentports` لمعرفة ما إذا كانت الشبكة محجوبة على هذا المنفذ.
6. `show cdp neighbors <if> detail` يعرض الشبكة الأصلية لدى الجار، وهو أسرع طريقة لكشف عدم التطابق.
7. `show interfaces <if> status`: تأكد أن المنفذ ليس `err-disabled` وأن السرعة والازدواجية سليمة.

#### نقاط مهمة للامتحان

- وسم 802.1Q طوله 4 بايتات: TPID `0x8100` ثم PCP بـ 3 بتات وDEI ببت واحد وVID بـ 12 بتاً.
- auto + auto = Access، وdesirable مع auto أو desirable أو trunk = Trunk.
- `switchport nonegotiate` يوقف DTP ولا يعمل مع الأوضاع الديناميكية.
- الشبكة الأصلية تُرسل دون وسم، ويجب تطابقها، وعدم التطابق يسبب رسائل CDP وحجب PVID inconsistent في STP.
- لتمر VLAN: مسموح بها، وموجودة ونشطة، وForwarding في STP، وغير مقصوصة.
- `allowed vlan` دون `add` يستبدل القائمة.
- أفضل ممارسة: Trunk ثابت مع `nonegotiate`، وتعطيل DTP على منافذ المستخدمين، وشبكة أصلية غير مستخدمة.

#### أسئلة مراجعة

1. سويتشان جديدان من Catalyst 9300 وُصلا ببعضهما دون أي إعداد على المنفذين. هل يتكون Trunk؟ ولماذا؟
   <details><summary>الإجابة</summary>لا في الغالب؛ الوضع الافتراضي `dynamic auto` على الطرفين، وكلاهما ينتظر الآخر أن يبادر، فيعمل الرابط منفذ وصول على VLAN 1.</details>
2. في `show interfaces trunk` تظهر VLAN 30 في «Vlans allowed on trunk» ولا تظهر في «allowed and active in management domain». ما السبب الأرجح؟
   <details><summary>الإجابة</summary>الشبكة 30 غير موجودة (أو موقوفة) في قاعدة VLAN على هذا السويتش؛ يجب إنشاؤها بـ `vlan 30`.</details>
3. أضاف مهندس `switchport trunk allowed vlan 50` على Trunk كان يحمل 10,20,30، فانقطع المستخدمون. لماذا؟
   <details><summary>الإجابة</summary>الأمر دون `add` يستبدل القائمة، فصار الـ Trunk يحمل 50 فقط. الصحيح `switchport trunk allowed vlan add 50`.</details>
4. ضُبط DSW1 على `mode trunk` مع `nonegotiate`، وASW1 على `dynamic desirable`. ما النتيجة؟
   <details><summary>الإجابة</summary>ASW1 لا يستقبل أي DTP فيبقى Access، بينما DSW1 يرسل إطارات موسومة: تعارض. يجب ضبط ASW1 على `mode trunk` صراحة.</details>
5. ظهرت رسالة `%SPANTREE-2-RECV_PVID_ERR` على منفذ Trunk. ما معناها وما أثرها؟
   <details><summary>الإجابة</summary>عدم تطابق الشبكة الأصلية بين الطرفين؛ يضع STP المنفذ في حالة PVID inconsistent للشبكتين المعنيتين فيحجب المرور عليهما حتى يُوحَّد الإعداد.</details>
6. لماذا يُنصح بوسم الشبكة الأصلية أو اختيار شبكة أصلية غير مستخدمة؟
   <details><summary>الإجابة</summary>للحد من هجوم الوسم المزدوج الذي يعتمد على أن السويتش ينزع الوسم الخارجي للشبكة الأصلية ويمرر الإطار بوسمه الداخلي إلى شبكة أخرى.</details>

#### اللابات وبنك الأسئلة

- [لاب ENCOR 01-01: MST وLACP EtherChannel وتصميم حماية STP](../../../ccnp-enterprise/encor/01-advanced-layer2-switching/labs/encor-lab-01-01-mst-etherchannel-stp-guards/README.md) — المستوى المتوسط.
- [لاب ENCOR 07-01: HSRPv2 مع تتبع الكائنات ومقارنة VRRP وGLBP](../../../ccnp-enterprise/encor/07-first-hop-redundancy/labs/encor-lab-07-01-hsrp-vrrp-glbp/README.md) — المستوى المتوسط (Trunks نحو بوابات التوزيع).
- [لاب ENCOR 13-01: شبكات WPA3-Enterprise والضيوف على Catalyst 9800 مع ربط السويتش](../../../ccnp-enterprise/encor/13-enterprise-wireless/labs/encor-lab-13-01-c9800-wpa3-enterprise/README.md) — المستوى المتقدم (Trunk نحو المتحكم اللاسلكي).
- [لاب CCNA 06-03: البحث عن أعطال VLAN في عدة سويتشات](../../../ccna/06-vlans-and-trunking/labs/ccna-lab-06-03-multi-switch-vlan-fault-hunt/README.md) — للمراجعة التأسيسية.
- لا يوجد بعد بنك أسئلة مخصص لهذا الموضوع في `questions/encor-350-401-v1.2/`.
- [وحدة ENCOR 01: التحويل المتقدم في الطبقة الثانية](../../../ccnp-enterprise/encor/01-advanced-layer2-switching/README.md) للشرح الكامل بالإنجليزية.
- مراجعة CCNA: [منافذ الـ Trunk](../ccna-200-301-v1.1/02-network-access.md#topic-2.2.a) و[الشبكة الأصلية](../ccna-200-301-v1.1/02-network-access.md#topic-2.2.c).

<a id="topic-3.1.b"></a>
### 3.1.b — استكشاف أعطال قنوات EtherChannel الثابتة والديناميكية (Troubleshoot static and dynamic EtherChannels)

#### الشرح

**قناة EtherChannel** (وتسمى أيضاً **تجميع الروابط (Link Aggregation)** أو **Port-channel**) تجمع عدة روابط فيزيائية متوازية بين جهازين في رابط منطقي واحد. الفائدة مزدوجة: **عرض نطاق أكبر** لأن المرور يتوزع على الأعضاء، و**تكرار (Redundancy)** لأن سقوط عضو لا يسقط الرابط المنطقي. والفائدة الثالثة التي ينساها كثيرون: الشجرة الممتدة ترى القناة **منفذاً واحداً**، فلا تحجب أي عضو، وسقوط عضو لا يسبب إعادة حساب STP. ولهذا اختار لاب الوحدة القناة Po1 بين DSW1 وDSW2: انقطاع كابل واحد لا يحرك الشجرة.

الموضوع تحت الهدف 3.1 «الطبقة الثانية»، لكن القناة قد تكون أيضاً **قناة طبقة ثالثة (Layer 3 EtherChannel)** بعنوان IP على واجهة `Port-channel` بعد `no switchport` على الأعضاء. والمطلوب «استكشاف الأعطال» في الأنواع الثلاثة:

**1. القناة الثابتة (Static):** الوضع `on`. لا يوجد أي بروتوكول تفاوض؛ السويتش يضم المنافذ فوراً. ميزتها البساطة، وعيبها الخطير أنها لا تكتشف خطأ التوصيل: إذا وُصل أحد الكابلات إلى جهاز آخر، أو كان الطرف الآخر غير مضبوط، فقد تتكون حلقة أو يضيع المرور. لا تعمل `on` إلا مع `on`.

**2. بروتوكول PAgP (Port Aggregation Protocol):** بروتوكول خاص بـ Cisco، وضعاه `desirable` (يبادر) و`auto` (يستجيب فقط). يدعم حتى 8 منافذ نشطة في القناة.

**3. بروتوكول LACP (Link Aggregation Control Protocol):** معيار مفتوح عُرف أولاً بـ IEEE 802.3ad ثم انتقل إلى IEEE 802.1AX، وهو الخيار المفضل لأنه يعمل مع أي مصنع ومع الخوادم. وضعاه `active` (يرسل LACPDU ويبادر) و`passive` (يستجيب فقط). على سويتشات Catalyst يمكن ضبط حتى 16 منفذاً في القناة: 8 نشطة، و8 في **الاستعداد الساخن (Hot-standby)** تنضم تلقائياً عند سقوط نشط.

**مصفوفة الأوضاع:**

| الطرف A \ الطرف B | on | active | passive | desirable | auto |
|---|---|---|---|---|---|
| on | قناة | لا | لا | لا | لا |
| active | لا | **قناة** | **قناة** | لا | لا |
| passive | لا | قناة | **لا** | لا | لا |
| desirable | لا | لا | لا | قناة | قناة |
| auto | لا | لا | لا | قناة | **لا** |

القاعدة: لا يمكن خلط البروتوكولات، ولا يمكن خلط `on` مع أي بروتوكول، وطرفان سلبيان (passive/passive أو auto/auto) لا يكونان قناة لأن أحداً لا يبادر.

**معاملات LACP:** يختار LACP المنافذ النشطة عند تجاوز ثمانية منافذ بناءً على **أولوية النظام (System priority)** ثم **أولوية المنفذ (Port priority)**، وكلتاهما افتراضياً **32768**، والقيمة الأصغر أفضل. الطرف صاحب معرّف النظام الأفضل (الأولوية ثم MAC) هو الذي يقرر أي المنافذ تكون نشطة. وتُرسل LACPDU كل 30 ثانية في الوضع الافتراضي البطيء (`lacp rate normal`)، وكل ثانية في الوضع السريع (`lacp rate fast`) حيث تدعمه المنصة، فيُكتشف العضو الميت خلال 3 ثوانٍ بدل 90 ثانية.

**شروط التوافق بين الأعضاء:** يجب أن تتطابق على كل الأعضاء، وعلى الطرفين: السرعة والازدواجية؛ ووضع المنفذ (access أو trunk)؛ وشبكة الوصول أو الشبكة الأصلية وقائمة الشبكات المسموح بها في الـ Trunk؛ ونوع المنفذ (طبقة ثانية أو ثالثة)؛ وإعدادات STP مثل التكلفة والأولوية للمنفذ. المنفذ المختلف يُعلَّق (Suspended) فلا ينضم. وأفضل ممارسة: اضبط الخصائص على واجهة `Port-channel` بعد تكوينها، فينسخها IOS إلى الأعضاء.

**موازنة الحمل (Load balancing):** لا يقسم EtherChannel الإطار الواحد على الأعضاء، ولا يوزع الحزم «بالتناوب»؛ بل يحسب **دالة تجزئة (Hash)** على حقول الإطار (عناوين MAC أو IP أو منافذ الطبقة الرابعة حسب المنصة والإعداد)، فتذهب كل حزم التدفق نفسه دائماً إلى العضو نفسه، فلا يحدث إعادة ترتيب للحزم. لذلك يتلقى تدفق واحد كبير عرض نطاق عضو واحد فقط. الإعداد عام على السويتش: `port-channel load-balance src-dst-ip` مثلاً، والتحقق `show etherchannel load-balance`. يتحسن التوزيع عندما يكون عدد الأعضاء 2 أو 4 أو 8، وعندما تحتوي الطريقة المختارة على حقول متنوعة؛ فمثلاً `src-mac` بين راوترين لا يتغير أبداً فيذهب كل شيء إلى عضو واحد.

**حماية التوصيل الخاطئ:** ميزة `spanning-tree etherchannel guard misconfig` مفعّلة افتراضياً على Catalyst، وتكتشف أن طرفاً ضمّ المنافذ في قناة والطرف الآخر لم يفعل (الحالة الكلاسيكية `on` مقابل منافذ مستقلة)، فتضع القناة في حالة `err-disabled` بسبب `channel-misconfig` بدل أن تسمح بحلقة.

#### مثال عملي

قناة LACP من طبقة ثانية بين DSW1 وDSW2 على `Gi1/0/1-2` تعمل Trunk:

```text
DSW1(config)# interface range GigabitEthernet1/0/1 - 2
DSW1(config-if-range)# channel-group 1 mode active
Creating a port-channel interface Port-channel 1
DSW1(config-if-range)# exit
DSW1(config)# interface Port-channel1
DSW1(config-if)# switchport mode trunk
DSW1(config-if)# switchport nonegotiate
DSW1(config-if)# switchport trunk native vlan 999
DSW1(config-if)# switchport trunk allowed vlan 10,20,30,40,99
DSW1(config)# port-channel load-balance src-dst-ip
```

وعلى DSW2 الإعداد نفسه مع `mode active` أو `passive`. التحقق (مخرجات تمثيلية):

```text
DSW1# show etherchannel summary
Flags:  D - down        P - bundled in port-channel
        I - stand-alone s - suspended
        H - Hot-standby (LACP only)
        R - Layer3      S - Layer2
        U - in use      f - failed to allocate aggregator
        w - waiting to be aggregated
Number of channel-groups in use: 1
Number of aggregators:           1

Group  Port-channel  Protocol    Ports
------+-------------+-----------+-----------------------------------------------
1      Po1(SU)         LACP      Gi1/0/1(P)  Gi1/0/2(P)

DSW1# show lacp neighbor
Flags:  S - Device is requesting Slow LACPDUs
        F - Device is requesting Fast LACPDUs
        A - Device is in Active mode       P - Device is in Passive mode

Channel group 1 neighbors
                  LACP port                        Admin  Oper   Port    Port
Port      Flags   Priority  Dev ID          Age    key    Key    Number  State
Gi1/0/1   SA      32768     00a3.d1e2.8800  12s    0x0    0x1    0x102   0x3D
Gi1/0/2   SA      32768     00a3.d1e2.8800  14s    0x0    0x1    0x103   0x3D
```

قراءة الرموز: `SU` على القناة تعني طبقة ثانية وقيد الاستخدام، و`P` على العضو تعني مضموماً. وفي `show lacp neighbor` الحرفان `SA` يعنيان أن الجار يطلب LACPDU بطيئة وأنه في الوضع النشط.

**عطل تمثيلي:** بعد صيانة، غُيرت قائمة الشبكات على `Gi1/0/2` وحده عند DSW2. النتيجة:

```text
DSW2# show etherchannel summary | begin Group
Group  Port-channel  Protocol    Ports
------+-------------+-----------+-----------------------------------------------
1      Po1(SU)         LACP      Gi1/0/1(P)  Gi1/0/2(s)
```

`(s)` يعني معلَّقاً لعدم التوافق؛ القناة تعمل بعضو واحد بنصف السعة. الحل: احذف الإعداد المختلف من العضو واضبطه على `Port-channel1` فقط.

```mermaid
flowchart TD
    A["القناة لا تعمل أو تعمل ناقصة"] --> B["show etherchannel summary"]
    B --> C{"رمز العضو"}
    C -- "P" --> OK["مضموم: افحص موازنة الحمل والجار"]
    C -- "s" --> S["معلّق: قارن السرعة والازدواجية<br/>ووضع المنفذ والـ VLANs بين الأعضاء"]
    C -- "I" --> I["مستقل: الجار لا يرد ببروتوكول التجميع<br/>قارن الأوضاع وshow lacp neighbor"]
    C -- "D" --> D["متوقف فيزيائياً: الكابل أو الواجهة"]
    C -- "H" --> H["استعداد ساخن: أكثر من 8 أعضاء نشطين<br/>راجع lacp port-priority"]
    B --> E{"القناة err-disabled؟"}
    E -- "نعم" --> F["channel-misconfig: طرف on والآخر لا<br/>صحح ثم shutdown/no shutdown"]
```

#### الأخطاء الشائعة

- **`passive` على الطرفين أو `auto` على الطرفين**، فلا تتكون القناة.
- **خلط `on` مع `active`**، فيضم طرف المنافذ والآخر يبقيها مستقلة، وقد ينتهي الأمر بـ `channel-misconfig`.
- **ضبط الإعدادات على الأعضاء واحداً واحداً** بدل واجهة `Port-channel`، فيختلف عضو ويُعلّق.
- **في قناة الطبقة الثالثة نسيان `no switchport`** على الأعضاء قبل `channel-group`، أو وضع عنوان IP على عضو بدل `Port-channel`.
- **توقع أن تدفقاً واحداً يستخدم مجموع سعة الأعضاء.**
- **اختيار طريقة تجزئة لا تتغير قيمها** (مثل `src-mac` بين راوترين)، فيتركز المرور على عضو واحد.
- **وصل الأعضاء إلى سويتشين مختلفين** دون تقنية تجميع متعددة الهيكل مثل StackWise Virtual أو vPC.

#### استكشاف الأعطال

1. `show etherchannel summary`: ابدأ دائماً من رموز العضو والقناة.
2. `show etherchannel <n> detail` و`show interfaces <member> etherchannel`: سبب التعليق ورقم المجموعة والبروتوكول.
3. `show lacp neighbor` أو `show pagp neighbor`: هل يوجد جار؟ هل معرّف الجهاز واحد على كل الأعضاء؟ معرّفان مختلفان يعنيان أن الأعضاء موصولة بجهازين.
4. `show lacp sys-id` و`show lacp internal` لأولوية النظام والمنافذ ومفاتيحها.
5. `show interfaces status err-disabled` و`show errdisable recovery` إذا ظهرت `channel-misconfig`.
6. `show running-config interface <member>` على كل عضو ومقارنة الأسطر حرفياً.
7. `show etherchannel load-balance`، ثم `show interfaces <member> | include rate` لمعرفة توزيع المرور الفعلي.

#### نقاط مهمة للامتحان

- LACP: `active`/`passive` (IEEE 802.3ad/802.1AX)، وPAgP: `desirable`/`auto` (Cisco)، والثابت `on` بلا تفاوض.
- passive+passive وauto+auto لا يكونان قناة، و`on` لا يعمل إلا مع `on`.
- LACP: حتى 16 منفذاً في القناة على Catalyst، 8 نشطة و8 Hot-standby؛ الأولويات الافتراضية 32768 والأصغر أفضل.
- الأعضاء يجب أن تتطابق في السرعة والازدواجية والوضع والـ VLANs، والمختلف يظهر `s`.
- الموازنة بالتجزئة لكل تدفق لا لكل حزمة، وتُضبط عامّاً بـ `port-channel load-balance`.
- STP يرى القناة منفذاً واحداً، وسقوط عضو لا يغير الشجرة.
- رموز `show etherchannel summary`: P مضموم، s معلّق، I مستقل، H استعداد، D متوقف، S طبقة ثانية، R طبقة ثالثة، U قيد الاستخدام.

#### أسئلة مراجعة

1. ضُبط DSW1 على `channel-group 1 mode passive` وDSW2 على `channel-group 1 mode passive`. ما الذي يظهر في `show etherchannel summary`، ولماذا؟
   <details><summary>الإجابة</summary>لا تتكون القناة؛ الأعضاء تظهر غالباً مستقلة `I` أو غير مضمومة، لأن الطرفين ينتظران LACPDU من الآخر ولا يبادر أحد.</details>
2. قناة من أربعة أعضاء يظهر فيها عضو بالرمز `s`. ما أول ما تفحصه؟
   <details><summary>الإجابة</summary>توافق إعداد هذا العضو مع البقية: السرعة والازدواجية ووضع المنفذ والشبكة الأصلية وقائمة VLAN؛ لأن `s` يعني تعليقاً لعدم التوافق.</details>
3. يشكو فريق النسخ الاحتياطي أن نقلاً بين خادمين لا يتجاوز 1 Gbps رغم قناة من أربعة أعضاء بسعة 1 Gbps. هل هذا عطل؟
   <details><summary>الإجابة</summary>لا؛ التجزئة تضع كل حزم التدفق الواحد على عضو واحد، فلا يتجاوز التدفق سعة عضو. توزيع أفضل يحتاج إلى تدفقات متعددة أو طريقة تجزئة تشمل منافذ الطبقة الرابعة.</details>
4. قناة من 10 أعضاء بـ LACP. كم عضواً ينقل المرور، وكيف تتحكم في اختيارها؟
   <details><summary>الإجابة</summary>8 أعضاء نشطة و2 في Hot-standby. يُتحكم بـ `lacp port-priority` (الأصغر أفضل) على جهاز صاحب أفضل أولوية نظام `lacp system-priority`.</details>
5. بعد إعداد `on` على DSW1 فقط دخلت القناة حالة `err-disabled`. ما السبب وما الإصلاح؟
   <details><summary>الإجابة</summary>حماية `etherchannel guard misconfig` اكتشفت أن الطرف الآخر لا يعامل المنافذ قناة واحدة. يُضبط الطرفان بالوضع نفسه، ويفضل LACP، ثم `shutdown`/`no shutdown` للقناة أو انتظار الاسترداد التلقائي إن كان مفعّلاً.</details>
6. لماذا تضع `no switchport` على الأعضاء قبل `channel-group` في قناة الطبقة الثالثة؟
   <details><summary>الإجابة</summary>لأن الأعضاء يجب أن تكون من نوع الواجهة المنطقية نفسه؛ إن بقيت منافذ طبقة ثانية تكونت قناة طبقة ثانية ولا يمكن وضع عنوان IP عليها، أو تُرفض إضافة المنفذ لاختلاف النوع.</details>

#### اللابات وبنك الأسئلة

- [لاب ENCOR 01-01: MST وLACP EtherChannel وتصميم حماية STP](../../../ccnp-enterprise/encor/01-advanced-layer2-switching/labs/encor-lab-01-01-mst-etherchannel-stp-guards/README.md) — المستوى المتوسط.
- [لاب CCNA 08-02: قناة LACP EtherChannel](../../../ccna/08-stp-and-etherchannel/labs/ccna-lab-08-02-lacp-etherchannel/README.md) — للمراجعة التأسيسية.
- [لاب CCNA 08-03: تحليل أعطال الطبقة الثانية](../../../ccna/08-stp-and-etherchannel/labs/ccna-lab-08-03-l2-failure-analysis/README.md) — للتدرب على المنهجية.
- لا يوجد بعد بنك أسئلة مخصص لهذا الموضوع في `questions/encor-350-401-v1.2/`.
- [وحدة ENCOR 01: التحويل المتقدم في الطبقة الثانية](../../../ccnp-enterprise/encor/01-advanced-layer2-switching/README.md) للشرح الكامل بالإنجليزية.
- مراجعة CCNA: [EtherChannel في الطبقتين الثانية والثالثة](../ccna-200-301-v1.1/02-network-access.md#topic-2.4).

<a id="topic-3.1.c"></a>
### 3.1.c — إعداد RSTP وMST وميزات حماية الشجرة الممتدة والتحقق منها (Configure and verify common Spanning Tree Protocols (RSTP, MST) and Spanning Tree enhancements such as root guard and BPDU guard)

#### الشرح

**بروتوكول الشجرة الممتدة (Spanning Tree Protocol, STP)** يمنع الحلقات في الطبقة الثانية عندما توجد مسارات احتياطية بين السويتشات. ينتخب **الجسر الجذري (Root bridge)** صاحب أصغر **معرّف جسر (Bridge ID)**، والمعرّف = أولوية (افتراضياً 32768، وتُضبط بمضاعفات 4096) + **امتداد معرّف النظام (System ID extension)** وهو رقم VLAN أو رقم النسخة + عنوان MAC. ثم يختار كل سويتش **منفذاً جذرياً (Root port)** بأقل تكلفة إلى الجذر، ويختار كل مقطع **منفذاً معيّناً (Designated port)**، ويُحجب الباقي. هذا الأساس من CCNA؛ وما يطلبه ENCOR هو النسختان الحديثتان وميزات الحماية.

**تكلفة المسار (Path cost):** في الطريقة القصيرة (short): 100 Mbps = 19، و1 Gbps = 4، و10 Gbps = 2. وفي الطريقة الطويلة (long): 100 Mbps = 200000، و1 Gbps = 20000، و10 Gbps = 2000. تُختار بـ `spanning-tree pathcost method long`، ويجب أن تكون موحدة في الشبكة، والطويلة أفضل مع الروابط الأسرع من 10 Gbps. وتختلف الطريقة الافتراضية لـ Rapid PVST+ بحسب المنصة والإصدار، فتحقق منها بـ `show spanning-tree summary`؛ أما MST فيستخدم دائماً تكاليف الطريقة الطويلة (32 بتاً) وفق المعيار، ولهذا تظهر تكلفة 20000 للرابط 1 Gbps في مثال MST أدناه.

**أولاً: RSTP (IEEE 802.1w):** يحل مشكلة بطء 802.1D الذي كان يحتاج إلى 30–50 ثانية للتقارب. الفروق الجوهرية:

- **ثلاث حالات فقط:** Discarding (يجمع Blocking وListening وDisabled)، وLearning، وForwarding.
- **أدوار إضافية:** إلى جانب Root وDesignated يوجد **Alternate** (منفذ احتياطي يقدم مساراً بديلاً إلى الجذر، ويصبح Root فوراً عند سقوط الأصلي) و**Backup** (احتياطي لمنفذ معيّن على المقطع نفسه، ونادر لأنه يحتاج وسطاً مشتركاً).
- **أنواع الروابط:** **Point-to-point** (أي رابط Full-duplex)، و**Shared** (Half-duplex)، و**Edge** (منفذ PortFast نحو جهاز طرفي). التقارب السريع يحدث فقط على Point-to-point وEdge.
- **آلية الاقتراح والموافقة (Proposal/Agreement):** بدل انتظار المؤقتات، يرسل المنفذ المعيّن الجديد BPDU فيه بت Proposal، فيقوم الجار بـ **المزامنة (Sync)**: يحجب منافذه غير الطرفية مؤقتاً ثم يرد بـ Agreement، فينتقل المنفذ إلى Forwarding خلال أجزاء من الثانية، وتنتقل الموجة سويتشاً بعد سويتش.
- **كل سويتش يرسل BPDU كل Hello (ثانيتان)** لا الجذر وحده، وفقدان ثلاث رسائل متتالية (6 ثوانٍ) يعني فقدان الجار.
- **تغيير المخطط (Topology change):** يحدث فقط عندما ينتقل منفذ غير طرفي إلى Forwarding، فيرسل السويتش BPDU بعلم TC ويمسح عناوين MAC المتعلمة على المنافذ الأخرى؛ منافذ Edge لا تولد تغييراً.

نسخة Cisco المبنية عليه هي **Rapid PVST+**: نسخة RSTP مستقلة لكل VLAN، وتُفعّل بـ `spanning-tree mode rapid-pvst`. ميزتها المرونة، وعيبها أن 200 VLAN تعني 200 نسخة و200 تدفق BPDU تستهلك المعالج.

**ثانياً: MST (IEEE 802.1s، ومدمج اليوم في 802.1Q):** يربط مجموعات من VLANs بعدد صغير من **النسخ (MST instances, MSTI)**، فتعمل كل نسخة بخوارزمية RSTP. المفاهيم:

- **المنطقة (Region):** مجموعة سويتشات تتطابق فيها ثلاثة أشياء: **اسم المنطقة**، و**رقم المراجعة (Revision)**، و**جدول ربط VLAN بالنسخ**. يُقارن الجدول بملخص (Digest) يُحمل في BPDU؛ أي اختلاف ولو في VLAN واحدة يجعل السويتش منطقة مستقلة.
- **IST (Internal Spanning Tree) = النسخة 0:** موجودة دائماً، وتضم كل VLAN لم تُربط بنسخة أخرى، وهي **الوحيدة التي ترسل BPDU**؛ معلومات بقية النسخ تُحمل داخلها كسجلات M-records. فالسويتش يرسل BPDU واحدة مهما كان عدد النسخ.
- **CST/CIST:** خارج المنطقة تظهر المنطقة كلها كجسر واحد كبير، وتتفاعل مع المناطق الأخرى أو مع PVST+ عبر النسخة 0 على **حدود المنطقة (Boundary)**؛ لذلك يُفضَّل أن يكون جذر IST داخل المنطقة.
- **عدد القفزات (max-hops):** داخل المنطقة تُستخدم عدادات قفزات بدل عمر الرسالة، والافتراضي 20.
- يختلف الحد الأقصى لعدد النسخ بحسب المنصة والإصدار.

**تصميم توزيع الحمل:** في اللاب، الشبكتان 10 و20 في MSTI 1 وجذرها DSW1، و30 و40 في MSTI 2 وجذرها DSW2، فتُستخدم الوصلتان من كل سويتش وصول. ويجب أن يتوافق جذر كل نسخة مع البوابة النشطة في HSRP/VRRP لتلك الشبكات (الموضوع 3.3.c)، وإلا عبر المرور رابطاً إضافياً.

**ثالثاً: ميزات الحماية (Enhancements):**

| الميزة | أين تُضبط | ما الذي تمنعه | رد الفعل | الاسترداد |
|---|---|---|---|---|
| PortFast | منافذ المستخدمين | انتظار Listening/Learning | المنفذ Forwarding فوراً ولا يولد TC | — |
| BPDU guard | منافذ PortFast | توصيل سويتش بمنفذ مستخدم | `err-disabled` عند أول BPDU | يدوياً أو `errdisable recovery cause bpduguard` |
| BPDU filter | حالات خاصة | إرسال/استقبال BPDU | إيقاف BPDU (خطر حلقة) | — |
| Root guard | منافذ التوزيع نحو الوصول | سويتش يعلن نفسه جذراً | `root-inconsistent` (حجب) | تلقائي عند توقف BPDU الأفضل |
| Loop guard | المنافذ غير المعيّنة (Root/Alternate) | حلقة بسبب توقف BPDU في اتجاه واحد | `loop-inconsistent` (حجب) | تلقائي عند عودة BPDU |

الفرق الذي يُسأل عنه كثيراً: **BPDU guard يعطل المنفذ كلياً** (err-disabled) عند استقبال **أي** BPDU، بينما **Root guard يحجب المنفذ منطقياً** فقط عند استقبال BPDU **أفضل** من الجذر الحالي، ويعود المنفذ وحده بعد زوالها. ويمكن تفعيل الحماية عاماً: `spanning-tree portfast default` يجعل كل منافذ الوصول PortFast، و`spanning-tree portfast bpduguard default` يفعّل BPDU guard على كل منفذ PortFast.

```mermaid
flowchart TB
    DSW1["DSW1<br/>جذر IST وMSTI 1<br/>Root guard على Gi1/0/3-4"] === |"Po1 LACP"| DSW2["DSW2<br/>جذر MSTI 2<br/>Root guard على Gi1/0/3-4"]
    DSW1 --- ASW1["ASW1<br/>Loop guard على الوصلات"]
    DSW2 --- ASW1
    DSW1 --- ASW2["ASW2<br/>Loop guard على الوصلات"]
    DSW2 --- ASW2
    ASW1 --- PC1["PC1 — PortFast + BPDU guard"]
    ASW2 --- PC2["PC2 — PortFast + BPDU guard"]
```

#### مثال عملي

إعداد منطقة MST على DSW1 (وتُكرر الأسطر الأربعة الأولى حرفياً على كل السويتشات):

```text
DSW1(config)# spanning-tree mst configuration
DSW1(config-mst)# name CAMPUS
DSW1(config-mst)# revision 1
DSW1(config-mst)# instance 1 vlan 10,20
DSW1(config-mst)# instance 2 vlan 30,40
DSW1(config-mst)# exit
DSW1(config)# spanning-tree mode mst
DSW1(config)# spanning-tree mst 0-1 priority 24576
DSW1(config)# spanning-tree mst 2 priority 28672
DSW1(config)# interface range GigabitEthernet1/0/3 - 4
DSW1(config-if-range)# spanning-tree guard root
```

وعلى ASW1:

```text
ASW1(config)# spanning-tree mode mst
ASW1(config)# interface range GigabitEthernet1/0/49 - 50
ASW1(config-if-range)# spanning-tree guard loop
ASW1(config)# interface range GigabitEthernet1/0/1 - 48
ASW1(config-if-range)# switchport mode access
ASW1(config-if-range)# spanning-tree portfast
ASW1(config-if-range)# spanning-tree bpduguard enable
ASW1(config)# errdisable recovery cause bpduguard
ASW1(config)# errdisable recovery interval 300
```

التحقق (مخرجات تمثيلية):

```text
ASW1# show spanning-tree mst configuration
Name      [CAMPUS]
Revision  1     Instances configured 3

Instance  Vlans mapped
--------  ---------------------------------------------------------------------
0         1-9,11-19,21-29,31-39,41-4094
1         10,20
2         30,40
-------------------------------------------------------------------------------

ASW1# show spanning-tree mst 2

##### MST2    vlans mapped:   30,40
Bridge        address 00a3.d1e2.3300  priority      32770 (32768 sysid 2)
Root          address 00a3.d1e2.8800  priority      28674 (28672 sysid 2)
              port    Gi1/0/50        cost          20000     rem hops 19

Interface        Role Sts Cost      Prio.Nbr Type
---------------- ---- --- --------- -------- --------------------------------
Gi1/0/49         Altn BLK 20000     128.49   P2p
Gi1/0/50         Root FWD 20000     128.50   P2p
Gi1/0/1          Desg FWD 20000     128.1    P2p Edge
```

لاحظ أن الأولوية المعروضة 28674 = 28672 + رقم النسخة 2، وأن الوصلة نحو DSW2 هي Root في MSTI 2 بينما في MSTI 1 ستكون الوصلة نحو DSW1 هي Root، وهذا هو توزيع الحمل. والعمود `Type` يكشف نوع الرابط: `P2p` و`Edge`.

اختبار الحماية: وصل مستخدم سويتشاً منزلياً بالمنفذ `Gi1/0/10` (تمثيلي):

```text
%SPANTREE-2-BLOCK_BPDUGUARD: Received BPDU on port Gi1/0/10 with BPDU Guard enabled. Disabling port.
%PM-4-ERR_DISABLE: bpduguard error detected on Gi1/0/10, putting Gi1/0/10 in err-disable state
```

وإذا ضُبطت أولوية سويتش وصول خطأً على 0 فإن DSW1 يسجل:

```text
%SPANTREE-2-ROOTGUARD_BLOCK: Root guard blocking port GigabitEthernet1/0/3 on MST0.
DSW1# show spanning-tree inconsistentports
Name                 Interface                Inconsistency
-------------------- ------------------------ ------------------
MST0                 GigabitEthernet1/0/3     Root Inconsistent
```

#### الأخطاء الشائعة

- **اختلاف حرف واحد في اسم المنطقة أو المراجعة أو جدول الربط**، فيصبح كل سويتش منطقة منفصلة ويختفي توزيع الحمل.
- **ربط VLAN بنسخة قبل إنشائها أو نسيانها في الجدول على سويتش واحد.**
- **ضبط Root guard على منفذ الجذر الفعلي** (الوصلة الصاعدة من سويتش الوصول)، فيُحجب المسار الصحيح.
- **تفعيل BPDU filter عاماً مع منافذ موصولة بسويتشات**، فتُفتح حلقة.
- **عدم توافق جذر كل نسخة مع البوابة النشطة في FHRP.**
- **ترك أولويات الجذر افتراضية**، فيُنتخب أقدم سويتش (أصغر MAC) جذراً.
- **إدخال قيمة أولوية ليست من مضاعفات 4096**، فيرفضها IOS.

#### استكشاف الأعطال

1. `show spanning-tree summary`: الوضع (rapid-pvst أو mst)، وطريقة التكلفة، وحالة PortFast وBPDU guard العامة.
2. `show spanning-tree mst configuration` على كل سويتش، ومقارنة الملخص بـ `show spanning-tree mst configuration digest`.
3. `show spanning-tree mst <n>` أو `show spanning-tree vlan <id>`: من الجذر؟ وما دور كل منفذ؟ وهل الجذر هو المتوقع؟
4. `show spanning-tree inconsistentports` لحالات Root وLoop وPVID inconsistent.
5. `show interfaces status err-disabled` و`show errdisable recovery` للمنافذ المعطلة بـ BPDU guard.
6. `show spanning-tree detail | include occurr|from` لمعرفة عدد تغييرات المخطط ومن أي منفذ جاء آخرها؛ كثرتها تعني منفذاً طرفياً بلا PortFast أو رابطاً متأرجحاً.
7. `debug spanning-tree events` في لاب فقط.

#### نقاط مهمة للامتحان

- حالات RSTP: Discarding وLearning وForwarding؛ أدواره: Root وDesignated وAlternate وBackup.
- RSTP يتقارب بالاقتراح والموافقة على روابط Point-to-point وEdge، وكل سويتش يرسل BPDU كل ثانيتين.
- منطقة MST = اسم + مراجعة + جدول ربط متطابقة؛ IST هي النسخة 0 والوحيدة التي ترسل BPDU، وmax-hops الافتراضي 20.
- الأولوية بمضاعفات 4096، والافتراضية 32768، والمعروض = الأولوية + رقم VLAN أو النسخة.
- BPDU guard: أي BPDU على منفذ PortFast ← err-disabled. Root guard: BPDU أفضل ← root-inconsistent واسترداد تلقائي.
- Loop guard يحمي المنافذ غير المعيّنة من توقف BPDU في اتجاه واحد.
- تكاليف 1 Gbps: 4 في الطريقة القصيرة و20000 في الطويلة.

#### أسئلة مراجعة

1. سويتشا توزيع في MST بالاسم والمراجعة نفسيهما، لكن VLAN 40 مربوطة بالنسخة 2 على أحدهما فقط. ما النتيجة؟
   <details><summary>الإجابة</summary>يختلف ملخص جدول الربط فيعامل كل منهما الآخر منطقة مختلفة، ويتواصلان عبر IST/CIST فقط على الحدود، ويضيع تصميم توزيع الحمل.</details>
2. ما الفرق في رد الفعل بين BPDU guard وRoot guard عند استقبال BPDU؟
   <details><summary>الإجابة</summary>BPDU guard يعطل المنفذ `err-disabled` عند أي BPDU ويحتاج تدخلاً أو استرداداً تلقائياً مضبوطاً؛ Root guard يحجب المنفذ منطقياً `root-inconsistent` فقط إذا كانت BPDU أفضل من الجذر الحالي، ويعود المنفذ تلقائياً عند توقفها.</details>
3. في `show spanning-tree mst 1` ظهرت أولوية الجذر 24577. ما الأولوية المضبوطة؟
   <details><summary>الإجابة</summary>24576، لأن المعروض يضيف رقم النسخة 1 بوصفه امتداد معرّف النظام.</details>
4. لماذا لا يسبب تشغيل حاسوب على منفذ PortFast تغييراً في المخطط ولا مسحاً لجداول MAC؟
   <details><summary>الإجابة</summary>لأن المنفذ من نوع Edge، وفي RSTP لا يولد انتقال منفذ Edge إلى Forwarding إشعار TC.</details>
5. كم نسخة شجرة ممتدة تعمل على سويتش فيه 120 VLAN بـ Rapid PVST+، وكم تعمل في MST بنسختين مضبوطتين؟
   <details><summary>الإجابة</summary>120 نسخة في Rapid PVST+؛ وفي MST ثلاث نسخ (IST 0 والنسختان 1 و2) مع BPDU واحدة لكل منفذ.</details>
6. أين تضع Loop guard وأين تضع Root guard في مخطط توزيع/وصول؟
   <details><summary>الإجابة</summary>Root guard على منافذ التوزيع المتجهة نحو الوصول (حيث يجب ألا يظهر جذر)، وLoop guard على وصلات الوصول الصاعدة (Root/Alternate) التي يجب أن تستقبل BPDU دائماً.</details>

#### اللابات وبنك الأسئلة

- [لاب ENCOR 01-01: MST وLACP EtherChannel وتصميم حماية STP](../../../ccnp-enterprise/encor/01-advanced-layer2-switching/labs/encor-lab-01-01-mst-etherchannel-stp-guards/README.md) — المستوى المتوسط.
- [لاب CCNA 08-01: ضبط Rapid PVST+](../../../ccna/08-stp-and-etherchannel/labs/ccna-lab-08-01-rapid-pvst-tuning/README.md) — للمراجعة التأسيسية.
- [لاب CCNA 08-03: تحليل أعطال الطبقة الثانية](../../../ccna/08-stp-and-etherchannel/labs/ccna-lab-08-03-l2-failure-analysis/README.md).
- لا يوجد بعد بنك أسئلة مخصص لهذا الموضوع في `questions/encor-350-401-v1.2/`.
- [وحدة ENCOR 01: التحويل المتقدم في الطبقة الثانية](../../../ccnp-enterprise/encor/01-advanced-layer2-switching/README.md) للشرح الكامل بالإنجليزية.
- مراجعة CCNA: [أدوار المنافذ وحالاتها](../ccna-200-301-v1.1/02-network-access.md#topic-2.5.b) و[ميزات حماية STP](../ccna-200-301-v1.1/02-network-access.md#topic-2.5.d)، ومواءمة الجذر مع [بروتوكولات FHRP](#topic-3.3.c).

<a id="topic-3.2.a"></a>
### 3.2.a — مقارنة مفاهيم التوجيه في EIGRP وOSPF (Compare routing concepts of EIGRP and OSPF (advanced distance vector vs. link state, load balancing, path selection, path operations, metrics, and area types))

#### الشرح

يفتتح هذا الموضوع الهدف 3.2 «الطبقة الثالثة (Layer 3)»، وفعله **المقارنة (Compare)**: الامتحان لا يطلب هنا إعداداً بل فهماً لكيف «يفكر» كل بروتوكول. والبنود الستة في نص الموضوع هي محاور المقارنة التالية.

**1. متجه المسافة المتقدم مقابل حالة الروابط (Advanced distance vector vs. link state)**

**EIGRP (Enhanced Interior Gateway Routing Protocol)** بروتوكول **متجه مسافة متقدم**: كل راوتر لا يعرف من الشبكة إلا ما يخبره به جيرانه، أي «الشبكة X على مسافة كذا مني». لكنه «متقدم» لأنه لا يرسل جدوله كاملاً دورياً كـ RIP، بل يكوّن جواراً برسائل Hello، ويرسل **تحديثات جزئية ومحدودة (Partial, bounded updates)** عند التغيير فقط، ويستخدم خوارزمية **DUAL (Diffusing Update Algorithm)** التي تضمن مسارات خالية من الحلقات. يعمل مباشرة فوق IP برقم البروتوكول **88**، وينقل رسائله بموثوقية عبر **RTP (Reliable Transport Protocol)** إلى العنوان `224.0.0.10`. وقد نُشر وصفه الأساسي في RFC 7868 بوصفه وثيقة معلوماتية، لكنه عملياً يعمل على أجهزة Cisco.

**OSPF** بروتوكول **حالة روابط**: كل راوتر يصف روابطه في **LSA**، وتُغرق الإعلانات داخل المنطقة فيملك كل راوتر **LSDB** متطابقة، أي خريطة كاملة، ثم يحسب بنفسه أقصر مسار بخوارزمية **SPF (Dijkstra)**. رقم البروتوكول **89**، والعناوين `224.0.0.5` و`224.0.0.6`، وهو معيار مفتوح (OSPFv2 في RFC 2328 وOSPFv3 في RFC 5340).

النتيجة التصميمية: EIGRP أخف على المعالج والذاكرة وأسهل في الشبكات غير الهرمية، وOSPF يعطي كل راوتر رؤية كاملة داخل المنطقة ويفرض تصميماً هرمياً بالمناطق، ويعمل مع أي مصنع.

**2. المقاييس (Metrics)**

**EIGRP** يستخدم مقياساً مركباً بمعاملات K. القيم الافتراضية K1=1 وK2=0 وK3=1 وK4=0 وK5=0، فيبقى عرض النطاق والتأخير فقط. المقياس الكلاسيكي:

المقياس = 256 × (10^7 ÷ أصغر عرض نطاق على المسار بـ kbps + مجموع التأخير بالميكروثانية ÷ 10)

ولأن هذه الصيغة لا تميز بين الروابط الأسرع من 10 Gbps، أضاف **الوضع المسمى (Named mode)** **المقاييس العريضة (Wide metrics)** بطول 64 بتاً وبتأخير بالبيكوثانية، ثم تُصغَّر القيمة لجدول التوجيه بمعامل `metric rib-scale` (افتراضياً 128). ويجب أن تتطابق معاملات K على الجيران وإلا لا يتكون الجوار.

**OSPF** يستخدم **التكلفة (Cost)** = **عرض النطاق المرجعي (Reference bandwidth)** ÷ عرض نطاق الواجهة، والمرجعي الافتراضي **100 Mbps**، فتصبح تكلفة FastEthernet وGigabitEthernet و10G كلها **1**. لذلك يجب في الشبكات الحديثة رفعه بـ `auto-cost reference-bandwidth <Mbps>` وبالقيمة نفسها على **كل** الراوترات. والتكلفة الكلية هي مجموع تكاليف الواجهات الخارجة على المسار.

**3. اختيار المسار (Path selection)**

**في EIGRP** المصطلحات الأساسية:
- **المسافة المعلنة (Reported/Advertised Distance, RD):** مقياس الجار نفسه إلى الوجهة.
- **المسافة الممكنة (Feasible Distance, FD):** أفضل مقياس كلي من هذا الراوتر إلى الوجهة.
- **الخلف (Successor):** الجار صاحب أفضل مسار، ويُثبت في جدول التوجيه.
- **الخلف الممكن (Feasible Successor, FS):** جار احتياطي يحقق **شرط الإمكانية (Feasibility Condition)**: **RD الخاص به < FD الحالي**. هذا الشرط يضمن أن الجار لا يمر عبرنا، فلا حلقة.

**في OSPF** الترتيب حسب نوع المسار قبل التكلفة: **داخل المنطقة (O)** ثم **بين المناطق (O IA)** ثم الخارجي **E1/N1** ثم **E2/N2**. لا يُقارَن مسار داخلي بمسار بين المناطق بالتكلفة إطلاقاً. والمسافة الإدارية: EIGRP الداخلي **90**، والخارجي **170**، والملخص **5**؛ وOSPF **110** لكل الأنواع.

**4. موازنة الحمل (Load balancing)**

كلا البروتوكولين يدعم **تساوي التكلفة (ECMP)** حتى عدد يحدده `maximum-paths` (الافتراضي 4 في الغالب، والحد الأعلى بحسب المنصة). ويتفرد EIGRP بـ **موازنة الحمل غير المتساوية (Unequal-cost load balancing)** بالأمر `variance <n>`: يُقبل كل مسار مقياسه أصغر من n × FD **بشرط أن يكون خلفاً ممكناً**. OSPF لا يدعم ذلك.

**5. عمليات المسار (Path operations)**

ماذا يحدث عند سقوط المسار الأفضل؟
- **EIGRP:** إذا وُجد FS، يُرقّى فوراً دون أي رسائل؛ والمسار يبقى في حالة **Passive (P)**، وهذا أسرع تقارب ممكن. إن لم يوجد FS، يدخل المسار حالة **Active (A)** ويرسل الراوتر **Query** لكل جيرانه وينتظر **Reply** من الجميع. إذا تأخر الرد ثلاث دقائق (مؤقت Active الافتراضي) فالمسار **عالق في الحالة النشطة (Stuck-In-Active, SIA)** ويُعاد تشغيل الجوار مع الجار المتأخر. (في إصدارات IOS الحديثة يرسل الراوتر عند منتصف هذه المدة رسالة **SIA-Query** إلى الجار المتأخر، فإن ردّ بـ SIA-Reply أنه ما زال ينتظر غيره بقي الجوار قائماً.) والحد من انتشار الاستعلامات يكون بـ **التلخيص** و**الراوتر الطرفي (Stub)**. أنواع الرسائل: Hello وUpdate وQuery وReply وAck. مؤقتا Hello/Hold الافتراضيان 5/15 ثانية على الروابط السريعة، و60/180 على روابط NBMA البطيئة، ولا يلزم تطابقهما.
- **OSPF:** يولد الراوتر المتأثر LSA جديدة وتُغرق، فيعيد كل راوتر في المنطقة تشغيل SPF، ويخضع ذلك لمؤقتات الخنق (SPF/LSA throttling). وفي المناطق الأخرى يكفي تحديث LSA من النوع 3 دون SPF كامل.

**6. أنواع المناطق (Area types)** — مفهوم خاص بـ OSPF، ويقابله في EIGRP التلخيص اليدوي على أي واجهة والراوتر الطرفي:

| نوع المنطقة | LSA 3 (بين المناطق) | LSA 4/5 (خارجي) | LSA 7 | المسار الافتراضي |
|---|---|---|---|---|
| Backbone (0) وNormal | نعم | نعم | لا | لا يُولد تلقائياً |
| Stub | نعم | لا | لا | يُحقن بـ LSA 3 من ABR |
| Totally stubby (Cisco) | لا (إلا الافتراضي) | لا | لا | يُحقن بـ LSA 3 |
| NSSA | نعم | لا (يُسمح بـ ASBR محلي) | نعم | لا يُحقن تلقائياً (يُضاف بـ `area <id> nssa default-information-originate` على ABR فيُعلن LSA 7) |
| Totally NSSA | لا (إلا الافتراضي) | لا | نعم | يُحقن تلقائياً |

**ملخص المقارنة:**

| المحور | EIGRP | OSPF |
|---|---|---|
| النوع | متجه مسافة متقدم (DUAL) | حالة روابط (SPF) |
| المقياس | مركب: عرض النطاق + التأخير | تكلفة = مرجعي ÷ عرض النطاق |
| AD | 90 داخلي / 170 خارجي / 5 ملخص | 110 |
| ECMP | نعم | نعم |
| موازنة غير متساوية | نعم بـ `variance` | لا |
| مسار احتياطي جاهز | Feasible successor | يُحسب بـ SPF عند الحاجة |
| الهرمية | تلخيص على أي واجهة، Stub | مناطق، تلخيص على ABR/ASBR فقط |
| النقل | IP 88، RTP، `224.0.0.10` | IP 89، `224.0.0.5/6` |

#### مثال عملي

R1 يصل إلى الشبكة `10.3.3.0/24` المتصلة بواجهة GigabitEthernet على R3 عبر طريقين: **A** عبر R2 (R1–R2 رابط 100 Mbps بتأخير 100 ميكروثانية، ثم R2–R3 رابط 1 Gbps بتأخير 10)، و**B** عبر R4 (رابطا 1 Gbps بتأخير 10 لكل منهما). تأخير واجهة الوجهة 10 ميكروثانية.

**حساب EIGRP الكلاسيكي** (تحقق منه بـ Python):

| المسار | أصغر BW (kbps) | مجموع التأخير (µs) | المقياس الكلي (FD المرشح) | RD من الجار |
|---|---|---|---|---|
| A عبر R2 | 100000 | 120 | 256 × (100 + 12) = **28672** | 256 × (10 + 2) = 3072 |
| B عبر R4 | 1000000 | 30 | 256 × (10 + 3) = **3328** | 256 × (10 + 2) = 3072 |

الخلف R4 والـ FD = 3328. ولأن RD عبر R2 (3072) أصغر من FD (3328)، فإن R2 **خلف ممكن**. ونسبة المقياسين 28672 ÷ 3328 ≈ 8.6، فيلزم `variance 9` (لأن 9 × 3328 = 29952 ≥ 28672) لتثبيت المسارين معاً. مخرجات تمثيلية لـ EIGRP في الوضع الكلاسيكي برقم النظام 100:

```text
R1# show ip eigrp topology
P 10.3.3.0/24, 1 successors, FD is 3328
        via 10.1.14.4 (3328/3072), GigabitEthernet0/1
        via 10.1.12.2 (28672/3072), FastEthernet0/0

R1(config)# router eigrp 100
R1(config-router)# variance 9
R1# show ip route 10.3.3.0
Routing entry for 10.3.3.0/24
  Known via "eigrp 100", distance 90, metric 3328, type internal
  Routing Descriptor Blocks:
  * 10.1.14.4, from 10.1.14.4, via GigabitEthernet0/1
      Route metric is 3328, traffic share count is 120
    10.1.12.2, from 10.1.12.2, via FastEthernet0/0
      Route metric is 28672, traffic share count is 14
```

نسبة `traffic share count` تقريبية وتعكس نسبة المقياسين عكسياً، والقيم أعلاه توضيحية. (في الوضع المسمى تظهر أرقام أكبر لأنها مقاييس عريضة مُصغّرة، لكن المنطق نفسه.)

**الحالة نفسها في OSPF:** بالمرجعي الافتراضي 100 Mbps تكون تكلفة كل رابط 1، فالطريق A = 1 + 1 + 1 = 3 والطريق B = 3: يوازن OSPF الحمل بالتساوي على رابط 100 Mbps ورابط 1 Gbps، وهذا خطأ تصميمي. بعد `auto-cost reference-bandwidth 100000` على كل الراوترات: FastEthernet = 1000 وGigabit = 100، فيصبح A = 1200 وB = 300، ويُستخدم B وحده، ولا يمكن إضافة A إلا إذا ساوت تكلفته B تماماً.

```mermaid
flowchart LR
    R1 -- "100 Mbps<br/>تأخير 100" --> R2
    R2 -- "1 Gbps" --> R3
    R1 -- "1 Gbps" --> R4
    R4 -- "1 Gbps" --> R3
    R3 --- NET["10.3.3.0/24"]
```

#### الأخطاء الشائعة

- **الظن أن `variance` يضيف أي مسار** مقياسه في المدى؛ يجب أن يكون خلفاً ممكناً أولاً.
- **نسيان رفع عرض النطاق المرجعي في OSPF** أو رفعه على بعض الراوترات فقط، فتصبح المسارات غير متناسقة.
- **مقارنة مسار O IA بمسار O بالتكلفة**؛ النوع يُفضَّل قبل التكلفة.
- **تعديل `bandwidth` على الواجهة متوقعاً تغيير سرعتها**؛ هو قيمة حسابية فقط لـ EIGRP وOSPF وQoS.
- **تعديل معاملات K على راوتر واحد**، فيسقط الجوار.
- **توقع وجود LSA 5 في منطقة Stub** أو توقع مسار افتراضي تلقائي في NSSA العادية.

#### استكشاف الأعطال

1. `show ip route <prefix>`: المصدر والـ AD والمقياس وعدد المسارات.
2. EIGRP: `show ip eigrp topology` (Successor وFS والحالة P/A)، و`show ip eigrp topology all-links` لرؤية المسارات التي لا تحقق شرط الإمكانية، و`show ip eigrp neighbors` (عمود Q Cnt وSRTT)، و`show ip protocols` لمعاملات K وvariance وmaximum-paths.
3. OSPF: `show ip ospf database` حسب نوع LSA، و`show ip ospf interface brief` لتكاليف الواجهات، و`show ip ospf` لنوع كل منطقة والمرجعي.
4. رسائل `%DUAL-3-SIA` تعني استعلامات لم يرد عليها؛ ابحث عن رابط مزدحم أو جار بطيء، وقلل نطاق الاستعلام بالتلخيص أو Stub.
5. لمقارنة بروتوكولين يعلنان المسار نفسه، تذكر أن الأدنى AD يفوز مهما كان المقياس.

#### نقاط مهمة للامتحان

- EIGRP: متجه مسافة متقدم، DUAL، IP 88، `224.0.0.10`؛ OSPF: حالة روابط، SPF، IP 89، `224.0.0.5/6`.
- شرط الإمكانية: RD < FD، والخلف الممكن احتياطي جاهز لا يحتاج إلى Query.
- `variance` يتيح موازنة غير متساوية في EIGRP فقط، ولخلفاء ممكنين فقط.
- معاملات K الافتراضية: K1=K3=1 والباقي 0، أي عرض النطاق والتأخير.
- تكلفة OSPF = المرجعي (افتراضياً 100 Mbps) ÷ عرض الواجهة؛ ارفع المرجعي على الجميع.
- تفضيل OSPF: O ثم O IA ثم E1/N1 ثم E2/N2.
- Stub يمنع LSA 5، وTotally stubby يمنع LSA 3 و5، وNSSA يسمح بـ LSA 7، وTotally NSSA يمنع LSA 3 ويحقن مساراً افتراضياً.
- المسار في EIGRP بحالة A يعني بحثاً بالاستعلامات، وSIA بعد 3 دقائق افتراضياً.

#### أسئلة مراجعة

1. في EIGRP، FD الحالي 5120، والجار R5 يعلن RD قيمتها 5376 ومقياسه الكلي عبره 7680. هل R5 خلف ممكن؟ وهل يفيد `variance 2`؟
   <details><summary>الإجابة</summary>لا؛ RD (5376) ليست أصغر من FD (5120)، فلا يتحقق شرط الإمكانية، ولن يُستخدم المسار مع أي variance.</details>
2. شبكة كل روابطها 1 و10 Gbps وتعمل بـ OSPF بالإعداد الافتراضي. ما المشكلة؟
   <details><summary>الإجابة</summary>تكلفة الروابط كلها 1 لأن المرجعي 100 Mbps، فلا يميز OSPF بين 1 و10 Gbps ويختار بعدد القفزات. الحل `auto-cost reference-bandwidth` بقيمة كبيرة على كل الراوترات.</details>
3. راوتر يتعلم 10.9.0.0/16 من OSPF بنوع O IA وتكلفة 20، ومن OSPF أيضاً بنوع E1 وتكلفة 5. أيهما يُثبت؟
   <details><summary>الإجابة</summary>O IA، لأن المسار بين المناطق مفضل على الخارجي بغض النظر عن التكلفة.</details>
4. لماذا يتقارب EIGRP فوراً عند وجود خلف ممكن، ويحتاج إلى وقت أطول بدونه؟
   <details><summary>الإجابة</summary>مع FS يُرقّى البديل محلياً دون رسائل ويبقى المسار Passive؛ دونه يدخل المسار Active ويرسل Query ويجب انتظار Reply من كل الجيران.</details>
5. أي نوع منطقة تختار لفرع فيه راوتر يحقن مسارات خارجية من شبكة شريك، مع رغبتك في منع LSA من النوع 3 و5 القادمة من الـ Backbone؟
   <details><summary>الإجابة</summary>Totally NSSA: يسمح بـ ASBR محلي عبر LSA 7، ويمنع LSA 3 و5 القادمة، ويحقن ABR مساراً افتراضياً.</details>
6. ما AD لمسار EIGRP خارجي ولمسار ملخص EIGRP محلي؟
   <details><summary>الإجابة</summary>170 للخارجي، و5 للملخص (يشير إلى Null0 على الراوتر الملخِّص).</details>

#### اللابات وبنك الأسئلة

- [لاب ENCOR 04-01: EIGRP بالوضع المسمى والخلفاء الممكنون وvariance وStub والتلخيص](../../../ccnp-enterprise/encor/04-eigrp/labs/encor-lab-04-01-eigrp-named-mode-variance-stub/README.md) — المستوى المتوسط.
- [لاب ENCOR 03-01: OSPF متعدد المناطق مع Totally Stubby وNSSA](../../../ccnp-enterprise/encor/03-ospf-advanced/labs/encor-lab-03-01-multi-area-ospf-stub-nssa/README.md) — المستوى المتقدم.
- لا يوجد بعد بنك أسئلة مخصص لهذا الموضوع في `questions/encor-350-401-v1.2/`.
- [وحدة ENCOR 03: OSPF المتقدم](../../../ccnp-enterprise/encor/03-ospf-advanced/README.md) و[وحدة ENCOR 04: EIGRP](../../../ccnp-enterprise/encor/04-eigrp/README.md) للشرح الكامل بالإنجليزية.
- مراجعة CCNA: [المسافة الإدارية](../ccna-200-301-v1.1/03-ip-connectivity.md#topic-3.2.b) و[مقياس بروتوكول التوجيه](../ccna-200-301-v1.1/03-ip-connectivity.md#topic-3.2.c)، والقسم التالي [3.2.b](#topic-3.2.b) لإعداد OSPF.

<a id="topic-3.2.b"></a>
### 3.2.b — إعداد بيئات OSPFv2/v3 بسيطة: مناطق متعددة وتلخيص وتصفية (Configure simple OSPFv2/v3 environments, including multiple normal areas, summarization, and filtering (neighbor adjacency, point-to-point, and broadcast network types, and passive-interface))

#### الشرح

هذا الموضوع عملي تحت الهدف 3.2 «الطبقة الثالثة»: المطلوب أن تبني شبكة OSPF من **عدة مناطق عادية (Multiple normal areas)** لـ IPv4 وIPv6، وأن تلخص المسارات وتصفيها، وأن تضمن قيام الجوار على أنواع الشبكات الصحيحة مع الواجهات السلبية. لاحظ كلمة **«بسيطة»** و**«عادية»**: أنواع المناطق الخاصة للمقارنة فقط (الموضوع 3.2.a)، والإعداد هنا للمناطق العادية.

**لماذا مناطق متعددة؟** في منطقة واحدة يحمل كل راوتر كل LSA ويعيد SPF مع كل تغيير في أي مكان. تقسيم الشبكة إلى مناطق يحصر LSA من النوعين 1 و2 داخل منطقتها، ويجعل المناطق الأخرى ترى ملخصات فقط. القواعد:

- **المنطقة 0 (Backbone)** إلزامية، وكل منطقة أخرى يجب أن تتصل بها مباشرة (أو عبر **وصلة افتراضية (Virtual link)** كحل استثنائي). المرور بين منطقتين غير صفريتين يعبر دائماً المنطقة 0.
- **ABR (Area Border Router):** راوتر له واجهات في المنطقة 0 ومنطقة أخرى؛ يحمل LSDB لكل منطقة، ويولد **LSA من النوع 3 (Summary)** ليعلن شبكات منطقة في الأخرى، و**النوع 4** ليعلن مكان ASBR.
- **ASBR:** راوتر يحقن مسارات خارجية بإعادة التوزيع، فتظهر **LSA من النوع 5** (أو 7 في NSSA).
- **المسارات بين المناطق تعمل بمنطق متجه المسافة**: الراوتر في منطقة 1 لا يرى مخطط المنطقة 2، بل يرى «الشبكة X بتكلفة Y من ABR»، ولهذا تمنع قاعدة الـ Backbone الحلقات.

**أنواع LSA التي يجب أن تعرفها هنا:**

| النوع | الاسم | من يولده | نطاقه |
|---|---|---|---|
| 1 | Router | كل راوتر | داخل المنطقة |
| 2 | Network | DR على شبكة Broadcast | داخل المنطقة |
| 3 | Summary | ABR | بين المناطق |
| 4 | ASBR Summary | ABR | يعلن مكان ASBR |
| 5 | AS External | ASBR | كل المناطق العادية |
| 8 / 9 | Link / Intra-Area-Prefix | OSPFv3 فقط | الرابط / المنطقة |

**الجوار (Neighbor adjacency):** شروط تكوّنه هي ما يتحقق منه الامتحان دائماً: رقم المنطقة نفسه على الرابط، وشبكة وقناع متطابقان (على Broadcast)، ومؤقتا Hello/Dead متطابقان، ونوع المصادقة ومفتاحها، وعلامات نوع المنطقة (Stub/NSSA)، وRouter ID فريد، وMTU متطابق (وإلا يعلق الجوار في `EXSTART/EXCHANGE`).

**نوعا الشبكة المطلوبان:**
- **Broadcast:** الافتراضي على Ethernet؛ يُنتخب DR وBDR بالأولوية (افتراضياً 1، و0 تمنع المشاركة) ثم أعلى Router ID، والانتخاب غير استباقي. Hello 10 وDead 40.
- **Point-to-point:** الافتراضي على التسلسلي والأنفاق؛ لا DR ولا LSA 2، ويقوم الجوار دون انتظار مؤقت Wait. والممارسة الحديثة ضبطه يدوياً على روابط Ethernet بين راوترين: `ip ospf network point-to-point`. يجب أن يتطابق النوع على الطرفين؛ عدم التطابق قد يعطي جواراً `FULL` بلا مسارات صحيحة.

**الواجهة السلبية (passive-interface):** لا ترسل Hello ولا تقبلها فلا يتكون عليها جوار، لكن شبكتها **تبقى معلنة**. الأسلوب الآمن: `passive-interface default` ثم `no passive-interface` على روابط الراوترات فقط.

**التلخيص (Summarization):** في OSPF يمكن التلخيص على **الحدود فقط**:
- **بين المناطق على ABR:** `area <id> range <network> <mask>` — يجمع مسارات **داخل** المنطقة المذكورة في LSA 3 واحدة تُعلن للمناطق الأخرى. وتُشتق تكلفة الملخص من تكاليف المسارات المكونة له، ويمكن تحديدها يدوياً بالخيار `cost` في الأمر نفسه. ولا يُعلن الملخص إلا إذا وُجد في المنطقة مسار واحد على الأقل يقع ضمنه.
- **للمسارات الخارجية على ASBR:** `summary-address <network> <mask>`.
- في الحالتين يُنشئ الراوتر الملخِّص **مساراً إلى Null0 (Discard route)**، بمسافة إدارية افتراضية 110 للملخص بين المناطق و254 للملخص الخارجي (تُغيَّر بـ `discard-route`)، كي لا يُوجّه مرور الأجزاء غير الموجودة من الملخص إلى مسار افتراضي فتنشأ حلقة.

**التصفية (Filtering):** OSPF لا يسمح بحذف LSA 1/2 داخل المنطقة لأن كل الراوترات يجب أن تتطابق قواعد بياناتها. أدوات التصفية:
- `area <id> range <net> <mask> not-advertise` على ABR: يخفي النطاق كله عن المناطق الأخرى.
- `area <id> filter-list prefix <name> in|out` على ABR: يصفي LSA 3. `out` تعني ما يخرج **من** هذه المنطقة إلى غيرها، و`in` تعني ما يدخل **إليها**.
- `distribute-list prefix <name> in` داخل العملية: يمنع تثبيت المسار في **جدول التوجيه المحلي** فقط، ولا يمنع LSA من الانتشار؛ أي أنه تصفية محلية.
- `summary-address <net> <mask> not-advertise` على ASBR لمنع مسارات خارجية.

**OSPFv3:** نفس الخوارزمية والمناطق وأنواع الشبكات، مع فروق: يعمل **لكل رابط** لا لكل شبكة، ويتكوّن الجوار بعناوين **Link-local** (`FE80::/10`) وعلى `FF02::5` و`FF02::6`، ويُفعّل على الواجهة مباشرة لا بأمر `network`، ويحتاج **Router ID بصيغة IPv4** (يُضبط يدوياً إن لم يوجد عنوان IPv4)، وانتقلت معلومات العناوين من LSA 1/2 إلى LSA 9 الجديدة. على IOS XE يوجد أسلوبان: التقليدي `ipv6 router ospf` و`ipv6 ospf <pid> area <id>`، وأسلوب **عائلات العناوين (Address families)** `router ospfv3` مع `ospfv3 <pid> ipv6 area <id>` على الواجهة، وهو الأحدث ويدعم IPv4 أيضاً. ويجب تفعيل `ipv6 unicast-routing` أولاً.

#### مثال عملي

المخطط: R0 في المنطقة 0، وR1 هو ABR، وR2 في المنطقة 1 ومعه أربع شبكات مستخدمين `10.1.0.0/24` إلى `10.1.3.0/24` (ولـ IPv6 `2001:db8:1:0::/64` إلى `2001:db8:1:3::/64`)، وشبكة لاب `10.1.99.0/24` يجب ألا تخرج من المنطقة 1.

```mermaid
flowchart LR
    subgraph A0["Area 0"]
        R0["R0<br/>RID 10.255.0.0"]
    end
    subgraph A1["Area 1"]
        R2["R2<br/>RID 10.255.0.2<br/>10.1.0.0/24 – 10.1.3.0/24<br/>10.1.99.0/24 LAB"]
    end
    R0 -- "10.0.1.0/30 P2P<br/>Gi0/0 area 0" --- R1["R1 — ABR<br/>RID 10.255.0.1"]
    R1 -- "10.1.12.0/30 P2P<br/>Gi0/1 area 1" --- R2
```

الملخص: الشبكات الأربع تقع في `10.1.0.0/22` (من 10.1.0.0 إلى 10.1.3.255)، وفي IPv6 تقع في `2001:db8:1::/62`؛ وتحقق الحسابان بـ Python (`ipaddress.collapse_addresses`).

إعداد R1 (ABR):

```text
R1(config)# ipv6 unicast-routing
R1(config)# ip prefix-list NO-LAB seq 5 deny 10.1.99.0/24
R1(config)# ip prefix-list NO-LAB seq 10 permit 0.0.0.0/0 le 32
R1(config)# router ospf 1
R1(config-router)# router-id 10.255.0.1
R1(config-router)# auto-cost reference-bandwidth 100000
R1(config-router)# passive-interface default
R1(config-router)# no passive-interface GigabitEthernet0/0
R1(config-router)# no passive-interface GigabitEthernet0/1
R1(config-router)# area 1 range 10.1.0.0 255.255.252.0
R1(config-router)# area 1 filter-list prefix NO-LAB out
R1(config)# router ospfv3 1
R1(config-router)# router-id 10.255.0.1
R1(config-router)# address-family ipv6 unicast
R1(config-router-af)# area 1 range 2001:db8:1::/62
R1(config)# interface GigabitEthernet0/0
R1(config-if)# ip ospf network point-to-point
R1(config-if)# ip ospf 1 area 0
R1(config-if)# ospfv3 1 ipv6 area 0
R1(config-if)# ospfv3 network point-to-point
R1(config)# interface GigabitEthernet0/1
R1(config-if)# ip ospf network point-to-point
R1(config-if)# ip ospf 1 area 1
R1(config-if)# ospfv3 1 ipv6 area 1
R1(config-if)# ospfv3 network point-to-point
```

وعلى R2 تُفعّل الواجهات في المنطقة 1، وتبقى واجهات المستخدمين سلبية. التحقق (مخرجات تمثيلية):

```text
R1# show ip ospf interface brief
Interface    PID   Area            IP Address/Mask    Cost  State Nbrs F/C
Gi0/0        1     0               10.0.1.2/30        100   P2P   1/1
Gi0/1        1     1               10.1.12.1/30       100   P2P   1/1

R1# show ip route ospf | include 10.1
O        10.1.0.0/22 is a summary, 00:02:10, Null0
O        10.1.0.0/24 [110/200] via 10.1.12.2, 00:02:41, GigabitEthernet0/1
O        10.1.1.0/24 [110/200] via 10.1.12.2, 00:02:41, GigabitEthernet0/1
O        10.1.2.0/24 [110/200] via 10.1.12.2, 00:02:41, GigabitEthernet0/1
O        10.1.3.0/24 [110/200] via 10.1.12.2, 00:02:41, GigabitEthernet0/1
O        10.1.99.0/24 [110/200] via 10.1.12.2, 00:02:41, GigabitEthernet0/1

R0# show ip route ospf
      10.0.0.0/8 is variably subnetted, 4 subnets, 3 masks
O IA     10.1.0.0/22 [110/300] via 10.0.1.2, 00:02:05, GigabitEthernet0/0
O IA     10.1.12.0/30 [110/200] via 10.0.1.2, 00:02:05, GigabitEthernet0/0

R0# show ospfv3 route | include 2001:DB8:1
    Inter: 2001:DB8:1::/62
```

اقرأ النتيجة: R0 يرى ملخصاً واحداً `O IA` بدل أربعة مسارات، ولا يرى `10.1.99.0/24` إطلاقاً بسبب `filter-list`، بينما R1 نفسه يملك المسارات التفصيلية ومسار Null0 للملخص. ورابط `10.1.12.0/30` ظهر منفصلاً لأنه خارج مدى الملخص.

#### الأخطاء الشائعة

- **منطقة غير صفرية لا تتصل بالمنطقة 0**، فلا تصل مساراتها إلى بقية المناطق.
- **وضع `area range` على راوتر داخلي** لا على ABR، فلا أثر له.
- **استخدام `distribute-list in` متوقعاً منع المسار عن بقية الراوترات**؛ هو تصفية محلية فقط.
- **الخلط بين `in` و`out` في `filter-list`.**
- **نسيان `ipv6 unicast-routing`** أو Router ID لراوتر IPv6 فقط، فلا تبدأ OSPFv3.
- **`passive-interface default` دون استثناء روابط الراوترات**، فتسقط كل الجيران.
- **عدم تطابق نوع الشبكة** بعد ضبط `point-to-point` على طرف واحد.
- **ملخص يغطي شبكات غير موجودة في المنطقة** مع ملخص آخر في منطقة ثانية، فيُسقط Null0 المرور.

#### استكشاف الأعطال

1. `show ip ospf neighbor` و`show ospfv3 neighbor`: الحالة والدور، ثم `show ip ospf interface <if>` لمقارنة المنطقة والمؤقتات والنوع والسلبية.
2. `show ip ospf` و`show ospfv3`: هل الراوتر ABR؟ ما المناطق؟ وكم مرة شُغّل SPF؟
3. `show ip ospf database summary <prefix>`: هل يولد ABR الملخص؟ وهل يغيب المسار المصفى؟
4. `show ip ospf border-routers` لمعرفة ABR وASBR المعروفين.
5. `show ip protocols` لقوائم التوزيع والواجهات السلبية والمرجعي.
6. `debug ip ospf adj` في لاب: يكشف `Mismatched hello parameters` أو أخطاء المصادقة أو المنطقة.
7. `show ip prefix-list <name>` مع عدادات المطابقة (`hit count`).

#### نقاط مهمة للامتحان

- كل منطقة تتصل بالمنطقة 0؛ ABR يولد LSA 3، وASBR يولد LSA 5.
- `area X range` على ABR للتلخيص بين المناطق، و`summary-address` على ASBR للخارجي، ويُنشأ مسار Null0.
- `area X filter-list prefix NAME in|out` يصفي LSA 3 على ABR، و`distribute-list in` يمنع التثبيت محلياً فقط.
- OSPFv3: جوار بعناوين Link-local، `FF02::5/6`، يُفعّل على الواجهة، ويحتاج Router ID بصيغة IPv4.
- Broadcast فيه DR/BDR، وPoint-to-point بلا DR، والمؤقتان 10/40 على كليهما.
- الواجهة السلبية تعلن شبكتها ولا تكوّن جواراً.

#### أسئلة مراجعة

1. ضبطت `area 1 range 10.1.0.0 255.255.252.0` على R2 الداخلي في المنطقة 1. لماذا لم يتغير شيء في المنطقة 0؟
   <details><summary>الإجابة</summary>لأن التلخيص بين المناطق يتم على ABR الذي يولد LSA 3؛ R2 لا يولد LSA 3 فلا أثر للأمر عليه.</details>
2. تريد إخفاء `10.1.99.0/24` عن المنطقة 0 مع إبقائها داخل المنطقة 1. ما الأمر على ABR؟
   <details><summary>الإجابة</summary>`area 1 filter-list prefix <قائمة ترفضها> out`، أو `area 1 range 10.1.99.0 255.255.255.0 not-advertise`.</details>
3. بعد `distribute-list prefix X in` على R0 اختفى المسار من جدوله، لكنه ما زال في جدول راوتر خلف R0. لماذا؟
   <details><summary>الإجابة</summary>قائمة التوزيع الواردة في OSPF تمنع التثبيت في RIB المحلي فقط ولا تمنع LSA من الانتشار في LSDB.</details>
4. راوتر IPv6 فقط لا يبدأ OSPFv3. ما السبب الأرجح؟
   <details><summary>الإجابة</summary>عدم وجود Router ID؛ OSPFv3 يحتاج معرفاً بصيغة IPv4، فيجب ضبطه يدوياً بـ `router-id` عند غياب أي عنوان IPv4.</details>
5. ما فائدة مسار Null0 الذي يظهر على ABR بعد `area range`؟
   <details><summary>الإجابة</summary>يُسقط المرور الموجه إلى أجزاء من الملخص غير موجودة فعلياً، بدل إرساله عبر مسار افتراضي فيعود إلى ABR وتنشأ حلقة.</details>
6. احسب الملخص الأدق للشبكات 172.16.8.0/24 إلى 172.16.15.0/24.
   <details><summary>الإجابة</summary>`172.16.8.0/21` (القناع `255.255.248.0`) لأنها ثماني شبكات متتالية تبدأ من حد قابل للقسمة على 8.</details>

#### اللابات وبنك الأسئلة

- [لاب ENCOR 03-01: OSPF متعدد المناطق مع Totally Stubby وNSSA](../../../ccnp-enterprise/encor/03-ospf-advanced/labs/encor-lab-03-01-multi-area-ospf-stub-nssa/README.md) — المستوى المتقدم.
- [لاب CCNA 10-02: نوع الشبكة نقطة إلى نقطة وOSPFv3](../../../ccna/10-ospf/labs/ccna-lab-10-02-ospf-p2p-and-ospfv3/README.md) — للمراجعة التأسيسية.
- لا يوجد بعد بنك أسئلة مخصص لهذا الموضوع في `questions/encor-350-401-v1.2/`.
- [وحدة ENCOR 03: OSPF المتقدم](../../../ccnp-enterprise/encor/03-ospf-advanced/README.md) للشرح الكامل بالإنجليزية.
- مراجعة CCNA: [الجوار](../ccna-200-301-v1.1/03-ip-connectivity.md#topic-3.4.a) و[نقطة إلى نقطة](../ccna-200-301-v1.1/03-ip-connectivity.md#topic-3.4.b) و[انتخاب DR/BDR](../ccna-200-301-v1.1/03-ip-connectivity.md#topic-3.4.c)، والمقارنة في [3.2.a](#topic-3.2.a).

<a id="topic-3.2.c"></a>
### 3.2.c — إعداد eBGP بين جارين متصلين مباشرة والتحقق منه (Configure and verify eBGP between directly connected neighbors (best path selection algorithm and neighbor relationships))

#### الشرح

**BGP (Border Gateway Protocol)** في إصداره الرابع (BGP-4، RFC 4271) هو بروتوكول التوجيه بين **الأنظمة المستقلة (Autonomous Systems, AS)**، أي البروتوكول الذي يربط الإنترنت. نطاق ENCOR محدد بوضوح في نص الموضوع: **eBGP بين جارين متصلين مباشرة**، مع فهم **علاقات الجوار** و**خوارزمية اختيار أفضل مسار**. وهو السيناريو المعتاد لشركة تتصل بمزود خدمة أو بمزودين.

**بروتوكول متجه المسار (Path vector):** لا يعلن BGP مسافة فقط، بل يحمل مع كل بادئة قائمة الأنظمة المستقلة التي مر بها الإعلان في السمة **AS_PATH**. منع الحلقات بسيط: إذا رأى الراوتر رقم نظامه في AS_PATH لإعلان وارد فإنه يرفضه. ولا يختار BGP المسار بمقياس واحد، بل بسلسلة **سمات (Attributes)** تتيح تطبيق **سياسة** تجارية، وهذا ما يميزه عن بروتوكولات IGP.

**أرقام الأنظمة المستقلة:** كانت 16 بتاً (1–65535) ثم توسعت إلى 32 بتاً (RFC 6793). المدى الخاص للاستخدام الداخلي: **64512–65534** في الأرقام القصيرة، و**4200000000–4294967294** في الطويلة. وأمثلة هذا الكتاب تستخدم أرقاماً خاصة.

**eBGP مقابل iBGP:** الجار في نظام مختلف هو **eBGP**، وفي النظام نفسه **iBGP**. المسافة الإدارية: **eBGP = 20**، و**iBGP = 200**. وفي eBGP يغيّر الراوتر **NEXT_HOP** إلى عنوانه عند الإعلان للجار، ويضيف رقم نظامه إلى AS_PATH؛ بينما iBGP لا يفعل ذلك افتراضياً.

**علاقة الجوار (Neighbor relationship):** BGP لا يكتشف جيرانه تلقائياً؛ كل جار يُضبط يدوياً بـ `neighbor <ip> remote-as <asn>`. يعمل فوق **TCP المنفذ 179**، وأي طرف قد يبدأ الاتصال. وفي eBGP تُرسل الحزم افتراضياً بـ **TTL = 1**، لذلك يجب أن يكون الجار **متصلاً مباشرة** (وإلا يلزم `ebgp-multihop` أو `disable-connected-check` عند الجيرة بين واجهات Loopback، وهذا خارج نطاق الموضوع).

**الحالات (Finite state machine):**

| الحالة | المعنى | ما الذي تفحصه إذا علق فيها |
|---|---|---|
| Idle | لا يحاول، أو أُوقف إدارياً (`Idle (Admin)`)، أو لا يوجد مسار إلى الجار | `shutdown` على الجار، مسار إلى عنوانه |
| Connect | يحاول فتح TCP | — |
| Active | فشل TCP ويعيد المحاولة | عنوان الجار خطأ، ACL تمنع 179، المصدر غير متوقع |
| OpenSent | أرسل OPEN وينتظر رد الجار | — |
| OpenConfirm | استلم OPEN صالحة وينتظر KEEPALIVE | — |
| Established | الجيرة قائمة وتبادل التحديثات جارٍ | — |

**الرسائل:** **OPEN** (الإصدار ورقم AS ومؤقت Hold وBGP Identifier والقدرات)، و**UPDATE** (بادئات جديدة مع سماتها أو بادئات مسحوبة)، و**KEEPALIVE** (كل 60 ثانية افتراضياً في IOS، ومؤقت Hold الافتراضي 180؛ ويُعتمد الأصغر بين الطرفين)، و**NOTIFICATION** (خطأ يغلق الجلسة)، إضافة إلى **ROUTE-REFRESH**. عند استلام OPEN يتحقق الراوتر من أن رقم AS فيه يساوي `remote-as` المضبوط (وإلا أرسل NOTIFICATION بخطأ Bad Peer AS وأغلق الجلسة)، ومن معرّف BGP (**Router ID**): تساوي المعرّفين يمنع الجلسة دائماً في iBGP، أما في eBGP فيسمح به RFC 6286 ويختلف سلوك الإصدارات، فاجعل المعرّفات فريدة دائماً.

**إعلان البادئات:** الأمر `network <prefix> mask <mask>` داخل BGP لا يفعّل البروتوكول على واجهات كما في IGP؛ بل يقول «أعلن هذه البادئة **إذا وُجدت بالضبط** في جدول التوجيه». لذلك يُضاف عادةً مسار ثابت إلى `Null0` للبادئة المجمعة. والبديل إعادة التوزيع.

**خوارزمية اختيار أفضل مسار (Best path selection):** عندما يتعلم الراوتر البادئة نفسها من أكثر من جار، يقارن المسارات بالترتيب ويتوقف عند أول فرق. قبل ذلك يُستبعد أي مسار **NEXT_HOP** فيه غير قابل للوصول. الترتيب في IOS XE:

| الخطوة | السمة | الأفضل | ملاحظة |
|---|---|---|---|
| 1 | Weight | الأعلى | خاصة بـ Cisco ومحلية في الراوتر، الافتراضي 0، و32768 للمسارات التي يولدها الراوتر |
| 2 | LOCAL_PREF | الأعلى | تنتشر داخل النظام فقط، الافتراضي 100 |
| 3 | المنشأ المحلي | المولَّد محلياً | `network` أو `aggregate-address` أو إعادة التوزيع |
| 4 | AS_PATH | الأقصر | الوسيلة الأشهر للتأثير في المرور الوارد (AS-path prepending) |
| 5 | ORIGIN | IGP ثم EGP ثم Incomplete | `i` ثم `e` ثم `?` |
| 6 | MED | الأدنى | يُقارن افتراضياً فقط بين مسارات من النظام المجاور نفسه |
| 7 | نوع الجار | eBGP قبل iBGP | — |
| 8 | مقياس IGP إلى NEXT_HOP | الأدنى | — |
| 9 | عمر مسار eBGP | الأقدم | للاستقرار |
| 10 | Router ID للجار | الأدنى | — |
| 11 | طول Cluster list | الأقصر | عند Route reflectors |
| 12 | عنوان الجار | الأدنى | الفاصل الأخير |

وللدقة: يُدرج IOS XE خطوة مقارنة **AIGP** (إن وُجدت السمة) بين الخطوتين 3 و4، وخطوة تحديد **المسارات المتعددة (Multipath)** عند ضبط `maximum-paths` بين الخطوتين 8 و9، ولا أثر لهما في سيناريو eBGP البسيط هنا. وخطوة «الأقدم» لا تُطبق إلا بين مسارين خارجيين.

لاحظ اتجاه التأثير: Weight وLOCAL_PREF تتحكمان في **المرور الخارج** من شبكتك (أي مزود تستخدم لتصل إلى الإنترنت)، بينما AS_PATH prepending وMED تحاولان التأثير في **المرور الوارد** إليك (كيف يصل الآخرون إليك)، والقرار النهائي فيه للأنظمة الأخرى.

#### مثال عملي

الشركة في AS 65001، ولها البادئة `192.0.2.0/24`، وتتصل بمزودين: ISP-A في AS 65101 عبر `198.51.100.0/30`، وISP-B في AS 65102 عبر `198.51.100.4/30`. كلا المزودين يعلن البادئة البعيدة `203.0.113.0/24` الموجودة في AS 65110.

```mermaid
flowchart LR
    ISPA["ISP-A<br/>AS 65101<br/>198.51.100.1"] -- "eBGP<br/>TCP 179, TTL 1" --- R1["R1 — AS 65001<br/>192.0.2.0/24<br/>RID 192.0.2.1"]
    ISPB["ISP-B<br/>AS 65102<br/>198.51.100.5"] -- "eBGP" --- R1
    ISPA --- REM["203.0.113.0/24<br/>AS 65110"]
    ISPB --- MID["AS 65120"] --- REM
```

```text
R1(config)# ip route 192.0.2.0 255.255.255.0 Null0
R1(config)# router bgp 65001
R1(config-router)# bgp router-id 192.0.2.1
R1(config-router)# bgp log-neighbor-changes
R1(config-router)# neighbor 198.51.100.1 remote-as 65101
R1(config-router)# neighbor 198.51.100.1 description ISP-A
R1(config-router)# neighbor 198.51.100.1 password CHANGE_ME_LAB_ONLY
R1(config-router)# neighbor 198.51.100.5 remote-as 65102
R1(config-router)# neighbor 198.51.100.5 description ISP-B
R1(config-router)# address-family ipv4 unicast
R1(config-router-af)# network 192.0.2.0 mask 255.255.255.0
R1(config-router-af)# neighbor 198.51.100.1 activate
R1(config-router-af)# neighbor 198.51.100.5 activate
%BGP-5-ADJCHANGE: neighbor 198.51.100.1 Up
%BGP-5-ADJCHANGE: neighbor 198.51.100.5 Up
```

التحقق (مخرجات تمثيلية):

```text
R1# show ip bgp summary
BGP router identifier 192.0.2.1, local AS number 65001
Neighbor        V           AS MsgRcvd MsgSent   TblVer  InQ OutQ Up/Down  State/PfxRcd
198.51.100.1    4        65101      25      22        7    0    0 00:15:31        1
198.51.100.5    4        65102      24      22        7    0    0 00:15:02        1

R1# show ip bgp
     Network          Next Hop            Metric LocPrf Weight Path
 *>   192.0.2.0        0.0.0.0                  0         32768 i
 *    203.0.113.0      198.51.100.5                           0 65102 65120 65110 i
 *>                    198.51.100.1                           0 65101 65110 i
```

عمود `State/PfxRcd` يعرض **رقماً** عندما تكون الجلسة Established (عدد البادئات المستلمة)، ويعرض اسم الحالة (`Active` أو `Idle`) عندما لا تكون. وفي الجدول: `*` مسار صالح، و`>` أفضل مسار. اختير المسار عبر ISP-A في الخطوة 4 لأن AS_PATH أقصر (قفزتان مقابل ثلاث)؛ الخطوات 1–3 متساوية (Weight 0، ولا LOCAL_PREF معدلة، ولا منشأ محلي).

**تغيير القرار:** إذا أرادت الشركة الخروج عبر ISP-B لأنه أرخص، يمكن رفع Weight لكل ما يأتي منه (محلي في R1 فقط):

```text
R1(config-router-af)# neighbor 198.51.100.5 weight 200
R1# clear ip bgp 198.51.100.5 soft in
R1# show ip bgp 203.0.113.0
BGP routing table entry for 203.0.113.0/24, version 9
Paths: (2 available, best #1, table default)
  65102 65120 65110
    198.51.100.5 from 198.51.100.5 (198.51.100.5)
      Origin IGP, localpref 100, weight 200, valid, external, best
  65101 65110
    198.51.100.1 from 198.51.100.1 (198.51.100.1)
      Origin IGP, localpref 100, valid, external
```

الآن يفوز ISP-B في الخطوة 1 قبل الوصول إلى طول AS_PATH. وفي شبكة فيها أكثر من راوتر حدودي يُفضَّل LOCAL_PREF عبر `route-map` لأنها تنتشر داخل النظام بـ iBGP.

#### الأخطاء الشائعة

- **رقم `remote-as` خاطئ**، فيرسل الطرف الذي يكتشف عدم التطابق NOTIFICATION (Bad Peer AS) وتعود الجلسة إلى Idle/Active دورياً.
- **الجيرة على عنوان Loopback لجار eBGP** دون `ebgp-multihop` أو `disable-connected-check`، فتبقى Active بسبب TTL 1 وفحص الاتصال المباشر.
- **أمر `network` بقناع لا يطابق الجدول تماماً**، فلا تُعلن البادئة.
- **نسيان `activate`** تحت عائلة العناوين في الإعدادات التي عُطّل فيها التفعيل التلقائي لـ IPv4.
- **الظن أن Weight تنتقل إلى الجيران**؛ هي محلية.
- **تطبيق سياسة ثم انتظار أثرها** دون `clear ip bgp ... soft`.
- **عدم تطابق كلمة مرور MD5**، فتظهر في السجل رسائل TCP عن عدم صحة التوقيع وتبقى الجلسة غير قائمة.

#### استكشاف الأعطال

1. `show ip bgp summary`: الحالة والرقم في `State/PfxRcd`. `Active` = مشكلة TCP، و`Idle (Admin)` = `shutdown` مضبوط.
2. `ping <neighbor>` من المصدر الصحيح، وفحص قوائم ACL على المنفذ 179.
3. `show ip bgp neighbors <ip>`: الحالة، وسبب آخر إغلاق (`Last reset`)، والمؤقتات المتفاوض عليها، والمنافذ المحلية والبعيدة.
4. `show logging | include BGP`: رسائل `ADJCHANGE` وNOTIFICATION تكشف نوع الخطأ (رقم AS أو Router ID أو مؤقت Hold).
5. لبادئة لا تُعلن: `show ip route <prefix>` للتأكد من وجودها بالقناع نفسه، ثم `show ip bgp neighbors <ip> advertised-routes`.
6. لبادئة مستلمة لا تُستخدم: `show ip bgp <prefix>`، وابحث عن `inaccessible` في NEXT_HOP أو `RIB-failure`، ثم قارن السمات بالترتيب.
7. `debug ip bgp` في لاب فقط، لأن جدول BGP قد يكون ضخماً.

#### نقاط مهمة للامتحان

- BGP فوق TCP 179، والجيران يُضبطون يدوياً، وeBGP بـ TTL 1 افتراضياً.
- الحالات: Idle ثم Connect ثم Active ثم OpenSent ثم OpenConfirm ثم Established؛ العلوق في Active يعني فشل TCP.
- AD: eBGP 20 وiBGP 200، وKeepalive/Hold الافتراضيان في IOS 60/180.
- الترتيب: Weight (أعلى) ثم LOCAL_PREF (أعلى، 100) ثم المحلي ثم AS_PATH (أقصر) ثم ORIGIN ثم MED (أدنى) ثم eBGP قبل iBGP ثم أقرب NEXT_HOP ثم الأقدم ثم أدنى Router ID.
- Weight خاصة بـ Cisco ومحلية، والمسارات المولدة محلياً تأخذ 32768.
- `network` يعلن البادئة فقط إن وُجدت بالضبط في جدول التوجيه.
- الأرقام الخاصة للأنظمة: 64512–65534 و4200000000–4294967294.

#### أسئلة مراجعة

1. جلسة eBGP تتنقل بين `Active` و`Idle`، والـ ping إلى الجار ناجح. ما الذي تفحصه أولاً؟
   <details><summary>الإجابة</summary>تطابق `remote-as` مع رقم النظام الحقيقي للجار، وعنوان الجار والمصدر المستخدم، وقوائم ACL على TCP 179، وكلمة مرور MD5. رسائل السجل وNOTIFICATION تحدد السبب.</details>
2. مسار عبر ISP-A بـ AS_PATH من قفزتين وLOCAL_PREF 100، ومسار عبر ISP-B بـ AS_PATH من أربع قفزات وLOCAL_PREF 150. أيهما يُختار؟
   <details><summary>الإجابة</summary>ISP-B، لأن LOCAL_PREF تُقارن (الخطوة 2) قبل طول AS_PATH (الخطوة 4)، والأعلى يفوز.</details>
3. لماذا لا يعلن R1 البادئة `192.0.2.0/24` رغم أمر `network 192.0.2.0 mask 255.255.255.0`، مع وجود `192.0.2.0/25` و`192.0.2.128/25` في جدوله؟
   <details><summary>الإجابة</summary>لأن `network` يتطلب تطابقاً تاماً للبادئة والقناع في جدول التوجيه؛ الحل مسار ثابت `192.0.2.0/24` إلى `Null0` أو `aggregate-address`.</details>
4. ما الذي يظهر في عمود `State/PfxRcd` لجلسة قائمة لا تستقبل أي بادئة؟
   <details><summary>الإجابة</summary>الرقم `0`؛ ظهور رقم يعني Established، وظهور كلمة يعني أن الجلسة غير قائمة.</details>
5. ضبطت `neighbor X weight 300` على R1. هل يتأثر اختيار المسار في راوتر iBGP آخر داخل الشركة؟
   <details><summary>الإجابة</summary>لا، Weight محلية في R1 ولا تُرسل في التحديثات؛ للتأثير في كل الراوترات تُستخدم LOCAL_PREF.</details>
6. ما المسافة الإدارية لمسار تعلمه R1 من ISP عبر eBGP، ولماذا هي أقل من OSPF؟
   <details><summary>الإجابة</summary>20؛ لأن المسارات الخارجية من eBGP تأتي من مصدر خارجي موثوق يُفترض أنه لا يتكرر في IGP، بخلاف iBGP التي جُعلت 200 لتفضيل IGP داخلياً.</details>

#### اللابات وبنك الأسئلة

- [لاب ENCOR 05-01: تعدد اتصال eBGP وجيرة iBGP عبر Loopback واختيار المسار](../../../ccnp-enterprise/encor/05-bgp/labs/encor-lab-05-01-ebgp-ibgp-path-selection/README.md) — المستوى المتقدم.
- [لاب ENARSI 03-01: اختيار المسار في BGP لمؤسسة ثنائية الاتصال](../../../ccnp-enterprise/enarsi/03-bgp-policy-and-path-selection/labs/enarsi-lab-03-01-bgp-path-selection/README.md) — المستوى المتقدم (توسع في Weight وLOCAL_PREF وMED والمجتمعات).
- لا يوجد بعد بنك أسئلة مخصص لهذا الموضوع في `questions/encor-350-401-v1.2/`.
- [وحدة ENCOR 05: BGP](../../../ccnp-enterprise/encor/05-bgp/README.md) للشرح الكامل بالإنجليزية.
- مراجعة: [مقارنة EIGRP وOSPF](#topic-3.2.a) و[التوجيه المبني على السياسات](#topic-3.2.d).

<a id="topic-3.2.d"></a>
### 3.2.d — وصف التوجيه المبني على السياسات (Describe policy-based routing)

#### الشرح

يختم هذا الموضوع الهدف 3.2 «الطبقة الثالثة»، وفعله **الوصف (Describe)**: المطلوب أن تفهم ماذا يفعل PBR، وأين يُطبق، وبأي ترتيب يتخذ قراره، ومتى يكون الحل المناسب. ونعرض الإعداد لأن الفهم الحقيقي يأتي منه، لكن الامتحان يركز على السلوك.

**المشكلة التي يحلها:** التوجيه العادي يقرر بناءً على **عنوان الوجهة وحده**: أطول تطابق في جدول التوجيه، ثم المسافة الإدارية، ثم المقياس. لكن الشركات تحتاج أحياناً إلى قرارات أخرى: «مرور شبكة الضيوف يخرج عبر الإنترنت المحلي لا عبر MPLS»، أو «مرور النسخ الاحتياطي من خادم معين يسلك الرابط الأرخص»، أو «مرور بروتوكول معين يمر عبر جدار ناري». **التوجيه المبني على السياسات (Policy-Based Routing, PBR)** يتجاوز جدول التوجيه للحزم التي تطابق شروطاً تحددها أنت، مثل **عنوان المصدر** أو البروتوكول أو المنفذ أو طول الحزمة أو قيمة DSCP.

**مكوناته:**

- **خريطة مسار (Route map):** سلسلة **تسلسلات (Sequences)** مرقمة، لكل منها نوع `permit` أو `deny`، وشروط `match`، وأفعال `set`.
- **شروط المطابقة:** أشهرها `match ip address <ACL>` (قائمة وصول قياسية أو موسعة تحدد المرور)، و`match length <min> <max>` لطول الحزمة.
- **أفعال التعيين:**

| الأمر | السلوك |
|---|---|
| `set ip next-hop <ip>` | أرسل إلى هذا العنوان **قبل** النظر في جدول التوجيه، بشرط أن يكون متصلاً مباشرة |
| `set ip next-hop verify-availability <ip> <seq> track <n>` | استخدم العنوان فقط ما دام الكائن المتتبع `Up` (مثلاً IP SLA) |
| `set ip next-hop recursive <ip>` | العنوان قد لا يكون متصلاً مباشرة؛ يُحل عبر جدول التوجيه |
| `set ip default next-hop <ip>` | استخدمه **فقط** إذا لم يوجد في جدول التوجيه مسار صريح للوجهة (المسار الافتراضي لا يُحتسب مساراً صريحاً) |
| `set interface <if>` و`set default interface <if>` | المنطق نفسه لكن بواجهة خروج، ويُنصح بها فقط على الواجهات نقطة إلى نقطة |

**التطبيق:** يُطبق PBR على **الواجهة التي تدخل منها الحزم (Ingress)** بالأمر `ip policy route-map <name>`؛ لا يوجد اتجاه خارج. وهو يؤثر في **المرور العابر** فقط، أما المرور الذي يولده الراوتر نفسه (ping من الراوتر أو تحديثات بروتوكولات) فيحتاج إلى `ip local policy route-map <name>` في وضع الإعداد العام. ولـ IPv6 يوجد المقابل `ipv6 policy route-map` مع `match ipv6 address` و`set ipv6 next-hop`.

**منطق القرار:**

```mermaid
flowchart TD
    P["حزمة تدخل واجهة عليها ip policy route-map"] --> M{"تطابق تسلسلاً permit؟"}
    M -- "لا تطابق أي تسلسل" --> N["توجيه عادي بجدول التوجيه"]
    M -- "تطابق تسلسلاً deny" --> N
    M -- "تطابق permit" --> S{"set ip next-hop متاح؟<br/>متصل مباشرة والتتبع Up"}
    S -- "نعم" --> F["تُرسل إلى العنوان المحدد في السياسة"]
    S -- "لا" --> D{"هل يوجد set ip default next-hop<br/>ولا يوجد مسار صريح؟"}
    D -- "نعم" --> G["تُرسل إلى العنوان الافتراضي في السياسة"]
    D -- "لا" --> N
```

نقطتان حاسمتان: **PBR لا يُسقط المرور أبداً بنفسه**؛ عدم المطابقة أو تسلسل `deny` يعني «وجّه بالطريقة العادية»، لا «أسقط الحزمة». (يمكن الإسقاط صراحةً بـ `set interface Null0`.) والثانية: إذا لم يكن العنوان في `set ip next-hop` متاحاً، يعود الراوتر إلى التوجيه العادي، وهذا قد يخفي عطلاً.

**التنفيذ في العتاد:** في IOS XE يُنفذ PBR ضمن مسار CEF، وعلى سويتشات Catalyst يُبرمج في **TCAM** فيمرر بسرعة الخط، لكن ذلك يستهلك موارد TCAM بحسب قالب SDM.

**الربط بالتتبع:** أقوى استخدام عملي لـ PBR هو ربطه بـ **IP SLA** و**تتبع الكائنات (Object tracking)**: يقيس IP SLA الوصول إلى عنوان عبر الرابط (الموضوع 4.4)، فإذا فشل سقط الكائن المتتبع، فتتوقف السياسة عن استخدام ذلك العنوان تلقائياً ويعود المرور إلى المسار العادي.

**المزايا والعيوب التصميمية:** المزية مرونة كاملة في توجيه أنواع محددة من المرور. والعيوب: هو إعداد **ثابت ومحلي** على كل راوتر، فيصعب توسيعه وتوثيقه؛ ويكسر توقعات من يقرأ جدول التوجيه (المسار في `show ip route` ليس ما تسلكه الحزمة)؛ وقد يسبب **توجيهاً غير متماثل (Asymmetric routing)** يربك الجدران النارية ذات الحالة. لذلك تستبدل الشبكات الحديثة كثيراً من حالاته بتوجيه واعٍ بالتطبيقات في SD-WAN (Application-Aware Routing) الذي يطبق السياسة مركزياً بناءً على قياس جودة الروابط.

#### مثال عملي

راوتر فرع BR1 له رابطان: MPLS نحو `10.255.1.1` (المسار الافتراضي في جدول التوجيه)، وإنترنت محلي نحو `203.0.113.1`. المطلوب: مرور شبكة الضيوف `192.168.50.0/24` (الداخل على `Gi0/0.50`) يخرج عبر الإنترنت ما دام متاحاً، وكل ما عداه يتبع جدول التوجيه.

```text
BR1(config)# ip sla 1
BR1(config-ip-sla)# icmp-echo 203.0.113.1 source-interface GigabitEthernet0/2
BR1(config-ip-sla-echo)# frequency 10
BR1(config)# ip sla schedule 1 life forever start-time now
BR1(config)# track 1 ip sla 1 reachability
BR1(config)# ip access-list extended GUEST-SRC
BR1(config-ext-nacl)# permit ip 192.168.50.0 0.0.0.255 any
BR1(config)# route-map PBR-GUEST permit 10
BR1(config-route-map)# match ip address GUEST-SRC
BR1(config-route-map)# set ip next-hop verify-availability 203.0.113.1 1 track 1
BR1(config)# interface GigabitEthernet0/0.50
BR1(config-subif)# ip policy route-map PBR-GUEST
```

التحقق (مخرجات تمثيلية):

```text
BR1# show ip policy
Interface      Route map
Gi0/0.50       PBR-GUEST

BR1# show route-map PBR-GUEST
route-map PBR-GUEST, permit, sequence 10
  Match clauses:
    ip address (access-lists): GUEST-SRC
  Set clauses:
    ip next-hop verify-availability 203.0.113.1 1 track 1  [up]
  Policy routing matches: 1843 packets, 211904 bytes

BR1# show track 1
Track 1
  IP SLA 1 reachability
  Reachability is Up
```

عند انقطاع الإنترنت يصبح `track 1` بحالة `Down`، ويظهر `[down]` بجانب العنوان في `show route-map`، فيعود مرور الضيوف إلى MPLS. وإذا كانت السياسة الأمنية تمنع خروج الضيوف عبر MPLS، يضاف تسلسل يرسلهم إلى `Null0` عند السقوط، أو يُستخدم ACL على واجهة MPLS.

#### الأخطاء الشائعة

- **تطبيق `ip policy` على الواجهة الخارجة** بدل الداخلة، فتبقى العدادات صفراً.
- **اختبار PBR بـ ping من الراوتر نفسه** دون `ip local policy`.
- **الظن أن تسلسل `deny` يسقط المرور.**
- **استخدام `set ip default next-hop` متوقعاً أن يتغلب على مسار موجود**؛ لا يعمل إلا عند غياب مسار صريح.
- **عنوان `next-hop` غير متصل مباشرة** دون `recursive`، فتتجاهله السياسة بصمت.
- **ACL تطابق أكثر من المطلوب** (مثل مرور DHCP أو مرور موجه إلى شبكات داخلية)، فيُرسل مرور داخلي إلى الإنترنت.
- **نسيان أثر التوجيه غير المتماثل** على جدار ناري ذي حالة.

#### استكشاف الأعطال

1. `show ip policy`: هل السياسة على الواجهة الصحيحة؟
2. `show route-map <name>`: هل تزداد `Policy routing matches`؟ وما حالة التتبع بجانب العنوان؟
3. `show access-lists <name>`: هل تطابق القائمة المرور المقصود؟
4. `show track` و`show ip sla statistics` إذا ارتبطت السياسة بالتتبع.
5. `show ip cef <next-hop>` أو `show adjacency` للتأكد من أن العنوان قابل للحل.
6. `debug ip policy <ACL>` في لاب وبقائمة تقيد الحزم: تُظهر `policy match` و`policy routed` أو `policy rejected -- normal forwarding`.
7. `traceroute` من جهاز في الشبكة المصدر لا من الراوتر.

#### نقاط مهمة للامتحان

- PBR يوجه بناءً على معايير غير الوجهة (المصدر، البروتوكول، المنفذ، الطول)، باستخدام route-map.
- يُطبق على الواجهة الداخلة بـ `ip policy route-map`، والمرور المحلي يحتاج `ip local policy route-map`.
- عدم المطابقة أو `deny` = توجيه عادي؛ PBR لا يسقط المرور بنفسه.
- `set ip next-hop` يسبق جدول التوجيه، و`set ip default next-hop` يُستخدم فقط عند غياب مسار صريح.
- `verify-availability` مع `track` وIP SLA يوقف استخدام العنوان عند فشله.
- التحقق: `show ip policy` و`show route-map`، والتشخيص: `debug ip policy`.

#### أسئلة مراجعة

1. ضُبطت سياسة PBR على الواجهة المتجهة إلى ISP، لكن مرور المستخدمين لا يتبعها والعدادات صفر. ما الخطأ؟
   <details><summary>الإجابة</summary>PBR يُطبق على الواجهة التي يدخل منها المرور (واجهة المستخدمين)، لا على الواجهة الخارجة.</details>
2. ما مصير حزمة لا تطابق أي تسلسل في route-map مطبقة بـ `ip policy`؟
   <details><summary>الإجابة</summary>تُوجه بالطريقة العادية عبر جدول التوجيه، ولا تُسقط.</details>
3. يحتوي جدول التوجيه مساراً افتراضياً فقط. هل يُستخدم `set ip default next-hop 203.0.113.1` لحزمة موجهة إلى 192.0.2.77؟
   <details><summary>الإجابة</summary>نعم؛ لأن المسار الافتراضي لا يُعد مساراً صريحاً، فيُطبق `default next-hop`. لو وُجد مسار أدق للوجهة لتجاهله.</details>
4. لماذا يربط المهندسون PBR بـ IP SLA وتتبع الكائنات؟
   <details><summary>الإجابة</summary>لأن `set ip next-hop` العادي يبقى يرسل إلى عنوان متصل مباشرة حتى لو كان المسار بعده معطلاً؛ التتبع يوقف استخدامه تلقائياً عند فشل القياس.</details>
5. اذكر عيبين تصميميين لـ PBR مقارنة بالتوجيه الديناميكي.
   <details><summary>الإجابة</summary>إعداد ثابت محلي يصعب توسيعه وصيانته، ولا يظهر أثره في جدول التوجيه فيربك الاستكشاف، وقد يسبب توجيهاً غير متماثل.</details>

#### اللابات وبنك الأسئلة

- [لاب ENCOR 02-01: CEF والمسافة الإدارية والتوجيه المبني على السياسات](../../../ccnp-enterprise/encor/02-advanced-layer3-routing/labs/encor-lab-02-01-cef-ad-pbr/README.md) — المستوى المتوسط.
- لا يوجد بعد بنك أسئلة مخصص لهذا الموضوع في `questions/encor-350-401-v1.2/`.
- [وحدة ENCOR 02: التوجيه المتقدم في الطبقة الثالثة](../../../ccnp-enterprise/encor/02-advanced-layer3-routing/README.md) للشرح الكامل بالإنجليزية.
- مراجعة: [IP SLA](04-network-assurance.md#topic-4.4) وتتبع الكائنات في [3.3.c](#topic-3.3.c).

<a id="topic-3.3.a"></a>
### 3.3.a — قراءة إعدادات بروتوكولات الوقت مثل NTP وPTP (Interpret network time protocol configurations such as NTP and PTP)

#### الشرح

يبدأ هنا الهدف 3.3 «خدمات IP (IP Services)». والفعل في هذا الموضوع **القراءة والتفسير (Interpret)**: أن تنظر إلى إعداد أو مخرجات وتقول ماذا تعني، ومن مصدر الوقت، وهل الجهاز متزامن، ولماذا لا يتزامن.

**لماذا الوقت مهم؟** ربط رسائل Syslog من عشرات الأجهزة في تسلسل واحد، وصلاحية الشهادات الرقمية (جهاز بوقت خاطئ يرفض شهادة صالحة)، ومصادقة Kerberos، والمؤقتات المعتمدة على الوقت في ACL، وسجلات NetFlow، والتحليلات في Catalyst Center. وبعض التطبيقات الصناعية والمالية والصوتية والمرئية تحتاج دقة أعلى بكثير مما يقدمه NTP، وهنا يأتي PTP.

**أولاً: NTP (Network Time Protocol)**

الإصدار الحالي **NTPv4** (RFC 5905)، ويعمل فوق **UDP المنفذ 123**، ودقته النموذجية في حدود أجزاء من الألف من الثانية على الشبكات المحلية وعشرات الأجزاء عبر WAN.

- **الطبقة (Stratum):** بُعد الجهاز عن مصدر مرجعي. **Stratum 0** ساعة مرجعية (GPS أو ذرية) لا تُعنون على الشبكة؛ **Stratum 1** خادم موصول بها مباشرة؛ وكل قفزة تضيف 1. القيمة **16** تعني «غير متزامن». الجهاز يفضل المصدر الأدنى طبقة، لكنه يقيّم أيضاً التأخير والتشتت.
- **الأوضاع على IOS XE:**
  - `ntp server <ip>`: **وضع العميل**؛ الجهاز يأخذ الوقت من الخادم ولا يعطيه إياه. الكلمة `prefer` تفضّل مصدراً عند التساوي.
  - `ntp peer <ip>`: **الوضع المتناظر (Symmetric active)**؛ الجهازان يتزامنان مع بعضهما، ومفيد بين خادمين داخليين للتكرار.
  - `ntp master [stratum]`: يجعل الجهاز **مصدراً موثوقاً** من ساعته الداخلية، والطبقة الافتراضية 8. يُستخدم في اللابات أو كحل أخير، لأن ساعة الراوتر ليست دقيقة.
  - `ntp broadcast` و`ntp multicast`: أوضاع إرسال قديمة نادرة الاستخدام.
  - أي جهاز متزامن مع مصدر **يصبح تلقائياً خادماً** لمن يطلب منه، وهذا سبب أهمية التحكم بالوصول.
- **المصادقة:** `ntp authenticate` يفعّلها، و`ntp authentication-key <n> md5 <key>` يعرّف المفتاح (وتدعم إصدارات IOS XE الأحدث خوارزميات أقوى حسب الإصدار)، و`ntp trusted-key <n>` يعلن أن المفتاح موثوق، و`ntp server <ip> key <n>` يربط المفتاح بالمصدر. **الثلاثة مطلوبة معاً**: نسيان `trusted-key` أشهر سبب لعدم التزامن بعد تفعيل المصادقة.
- **التحكم بالوصول:** `ntp access-group {peer | serve | serve-only | query-only} <ACL>`. `peer` يسمح بالتزامن في الاتجاهين وبالاستعلام، و`serve` يسمح بتقديم الوقت والاستعلام دون أن يتزامن الجهاز منهم، و`serve-only` يقدم الوقت فقط، و`query-only` يسمح بالاستعلامات الإدارية فقط.
- **المصدر:** `ntp source Loopback0` يجعل الطلبات تخرج من عنوان ثابت يسهل السماح به في ACL الخادم.
- **ساعة العتاد:** `ntp update-calendar` يحدّث ساعة العتاد (Calendar) على المنصات التي تملكها.
- **المنطقة الزمنية والعرض:** NTP ينقل الوقت بالتوقيت العالمي UTC دائماً؛ المنطقة الزمنية إعداد محلي `clock timezone`، والطوابع في السجلات تُضبط بـ `service timestamps log datetime msec localtime show-timezone`.

**قراءة `show ntp associations`:** الرموز في أول السطر: `*` المصدر المتزامن معه حالياً (sys.peer)، و`+` مرشح مقبول، و`-` مستبعد إحصائياً (outlyer)، و`x` مصدر كاذب (falseticker)، و`~` مضبوط يدوياً، و`#` مختار لكنه ليس الأفضل. والعمود **reach** سجل بثماني بتات بالنظام الثماني لآخر ثماني محاولات: `377` تعني نجاح الثماني كلها، و`0` تعني عدم الوصول إطلاقاً، و`17` تعني أن آخر أربع فقط نجحت (بداية تشغيل). و**poll** فاصل الاستعلام بالثواني (يبدأ عادة 64 ويرتفع حتى 1024 عند الاستقرار).

**ثانياً: PTP (Precision Time Protocol)**

معيار **IEEE 1588**، والإصدار الشائع **PTPv2 (IEEE 1588-2008)**، وتحديثه 1588-2019. يحقق دقة **دون الميكروثانية** لأن الطوابع الزمنية تُسجل **في العتاد** عند خروج الحزمة ودخولها من المنفذ، لا في البرمجيات. الاستخدامات: الصوت والصورة الاحترافية (AES67 وSMPTE 2110)، والمحطات الكهربائية، والشبكات الصناعية، والاتصالات المتنقلة، والتداول المالي.

- **أنواع الساعات:**
  - **Grandmaster (GM):** المصدر الأعلى في المجال، عادة موصول بـ GPS.
  - **Ordinary clock:** جهاز طرفي بمنفذ PTP واحد (master أو slave).
  - **Boundary clock (BC):** سويتش ينهي PTP على منفذه الصاعد بوصفه slave، ويعيد توليده على منافذه الأخرى بوصفه master؛ يقسم الشبكة ويقلل الحمل على GM.
  - **Transparent clock (TC):** سويتش لا يتزامن بنفسه، بل يقيس **زمن مكوث (Residence time)** الحزمة داخله ويضيفه إلى حقل تصحيح فيها، فيُلغى أثر التأخير المتغير في الطوابير. نوعاه E2E وP2P.
- **خوارزمية BMCA (Best Master Clock Algorithm):** تنتخب أفضل مصدر بمقارنة حقول رسائل **Announce** بالترتيب: `priority1` ثم `clockClass` ثم `clockAccuracy` ثم التباين (`offsetScaledLogVariance`) ثم `priority2` ثم هوية الساعة (Clock identity). الأدنى أفضل، والقيمة الافتراضية لـ priority1 وpriority2 هي 128.
- **الرسائل وحساب الإزاحة:** يرسل master رسالة **Sync** في اللحظة t1 (وفي الوضع ثنائي الخطوة تتبعها **Follow_Up** تحمل t1 الدقيقة)، ويستقبلها slave في t2. ثم يرسل slave **Delay_Req** في t3 ويستقبلها master في t4 ويرد بـ **Delay_Resp** تحمل t4. فيكون:
  - التأخير في الاتجاه الواحد = ((t2 − t1) + (t4 − t3)) ÷ 2
  - الإزاحة = ((t2 − t1) − (t4 − t3)) ÷ 2
  - والافتراض الجوهري أن المسار **متماثل**؛ أي اختلاف بين الاتجاهين يظهر خطأً في الإزاحة.
- **آلية التأخير:** **E2E (Delay request-response)** كما سبق بين slave وmaster، و**P2P (Peer delay)** حيث يقيس كل رابط تأخيره مع جاره المباشر برسائل Pdelay.
- **النقل:** فوق UDP بالمنفذين **319** (رسائل الحدث التي تحمل طابعاً زمنياً) و**320** (الرسائل العامة)، أو مباشرة فوق Ethernet بالنوع `0x88F7`.
- **المجال (Domain):** رقم يفصل منظومات PTP المستقلة على الشبكة نفسها، والافتراضي 0.
- **الملفات الشخصية (Profiles):** مجموعات قيم مُعرّفة لصناعة معينة: الملف الافتراضي، وملف الطاقة، وملفات الاتصالات (ITU-T G.8275.x)، و**gPTP (IEEE 802.1AS)** لشبكات الصوت والصورة AVB/TSN.

| المقارنة | NTP | PTP |
|---|---|---|
| المعيار | RFC 5905 | IEEE 1588 |
| الدقة النموذجية | أجزاء من الألف من الثانية | دون الميكروثانية |
| الطوابع الزمنية | برمجية غالباً | في عتاد المنفذ |
| النقل | UDP 123 | UDP 319/320 أو Ethernet `0x88F7` |
| التسلسل | Stratum | BMCA وGrandmaster |
| دعم الشبكة الوسيطة | لا يلزم | Boundary/Transparent clocks مطلوبة للدقة |

#### مثال عملي

**قراءة إعداد NTP على سويتش توزيع:**

```text
ntp authentication-key 1 md5 CHANGE_ME_LAB_ONLY
ntp authenticate
ntp trusted-key 1
ntp source Loopback0
ntp server 10.0.99.1 key 1 prefer
ntp server 10.0.99.2 key 1
ntp access-group peer 10
ntp access-group serve-only 20
access-list 10 permit 10.0.99.1
access-list 10 permit 10.0.99.2
access-list 20 permit 10.0.0.0 0.0.255.255
clock timezone AST 3 0
service timestamps log datetime msec localtime show-timezone
```

التفسير: الجهاز عميل لخادمين داخليين بمصادقة، ويفضل الأول؛ يقبل التزامن فقط من الخادمين (ACL 10)، ويقدم الوقت لأجهزة `10.0.0.0/16` دون أن يتزامن منها (ACL 20)؛ يعرض الوقت محلياً بتوقيت UTC+3 لكن NTP نفسه يعمل بـ UTC.

مخرجات تمثيلية:

```text
DSW1# show ntp associations

  address         ref clock       st   when   poll reach  delay  offset   disp
*~10.0.99.1       192.0.2.123      2     45     64   377  1.214   0.352  0.188
+~10.0.99.2       192.0.2.124      2     12     64   377  1.502  -0.118  0.201
 * sys.peer, # selected, + candidate, - outlyer, x falseticker, ~ configured

DSW1# show ntp status
Clock is synchronized, stratum 3, reference is 10.0.99.1
...
clock offset is 0.3520 msec, root delay is 12.50 msec
```

الجهاز في الطبقة 3 لأن مصدره في الطبقة 2، والإزاحة أقل من نصف جزء من الألف من الثانية، و`377` تعني نجاح آخر ثماني محاولات.

**حساب PTP:** طوابع (بالميكروثانية من بداية مرجع واحد): t1 = 0، وt2 = 150، وt3 = 400، وt4 = 450. التأخير = (150 + 50) ÷ 2 = **100 µs**، والإزاحة = (150 − 50) ÷ 2 = **50 µs**، أي أن ساعة slave متقدمة بـ 50 µs فيصححها بإنقاصها (تحقق بـ Python).

**قراءة إعداد PTP على سويتش Catalyst** (الصيغة توضيحية وتختلف الأوامر والأوضاع المتاحة حسب المنصة والإصدار):

```text
ptp mode boundary delay-req
ptp priority1 100
ptp domain 0
```

التفسير: السويتش يعمل **Boundary clock** بآلية E2E، وأولويته 100 (أفضل من 128) فيُرشَّح ليكون master لأجهزة أسفله إن لم يوجد مصدر أفضل. وتعرض أوامر مثل `show ptp clock` و`show ptp parent` و`show ptp port` هوية الساعة والـ Grandmaster الحالي وحالة كل منفذ (MASTER أو SLAVE أو PASSIVE).

```mermaid
sequenceDiagram
    participant M as Master (GM أو BC)
    participant S as Slave
    M->>S: Sync (يُرسل في t1، ويُستقبل في t2)
    M->>S: Follow_Up (تحمل t1 الدقيقة)
    S->>M: Delay_Req (يُرسل في t3، ويُستقبل في t4)
    M->>S: Delay_Resp (تحمل t4)
    Note over S: delay = ((t2-t1)+(t4-t3))/2<br/>offset = ((t2-t1)-(t4-t3))/2
```

#### الأخطاء الشائعة

- **تفعيل المصادقة دون `ntp trusted-key`**، فيرفض الجهاز كل المصادر.
- **ACL في `ntp access-group peer` لا يشمل عنوان الخادم**، أو ACL على المسار تحجب UDP 123.
- **الظن أن `clock timezone` يغير الوقت الذي ينقله NTP.**
- **استخدام `ntp master` على أكثر من جهاز بطبقات مختلفة دون تخطيط**، فتتنافس المصادر.
- **توقع دقة PTP عبر سويتشات لا تدعمه** (لا BC ولا TC)، فتضيف الطوابير تأخيراً متغيراً.
- **مسار غير متماثل في PTP**، فتظهر إزاحة ثابتة خاطئة.
- **عدم تطابق رقم المجال أو الملف الشخصي** بين أجهزة PTP.

#### استكشاف الأعطال

1. `show ntp status`: `Clock is unsynchronized` وstratum 16 تعني عدم التزامن.
2. `show ntp associations` (و`detail`): عمود reach (`0` = لا ردود)، والرمز `x` = مصدر كاذب، وعدم وجود `*`.
3. `ping` المصدر من واجهة `ntp source`، ثم فحص ACL على UDP 123.
4. قارن رقم المفتاح والقيمة على الطرفين، وتأكد من `trusted-key`.
5. تذكر أن التزامن يحتاج دقائق بعد الإعداد؛ لا تحكم بالفشل فوراً.
6. `debug ntp packets` أو `debug ntp validity` في لاب.
7. لـ PTP: حالة المنافذ (هل يوجد منفذ SLAVE واحد نحو المصدر؟)، وهوية Grandmaster، والإزاحة ومتوسط تأخير المسار، والمجال والملف الشخصي.

#### نقاط مهمة للامتحان

- NTP فوق UDP 123، والطبقة 16 = غير متزامن، و`ntp master` الافتراضي stratum 8.
- `ntp server` وضع عميل، و`ntp peer` وضع متناظر، و`*` في associations = المصدر الحالي، وreach `377` = نجاح كامل.
- المصادقة تحتاج ثلاثة: `ntp authenticate` و`authentication-key` و`trusted-key`، ثم `key` على الخادم.
- PTP هو IEEE 1588، دقة دون الميكروثانية بطوابع عتادية، UDP 319/320 أو Ethernet `0x88F7`.
- أنواع ساعات PTP: Grandmaster وOrdinary وBoundary وTransparent؛ وBMCA تقارن priority1 ثم clockClass ثم الدقة ثم التباين ثم priority2 ثم الهوية.
- رسائل PTP: Sync وFollow_Up وDelay_Req وDelay_Resp وAnnounce، والإزاحة تفترض مساراً متماثلاً.

#### أسئلة مراجعة

1. في `show ntp associations` يظهر المصدر الوحيد بالرمز `~` فقط وreach `0`. ماذا تستنتج؟
   <details><summary>الإجابة</summary>المصدر مضبوط لكنه لم يرد على أي طلب: مشكلة وصول أو ACL تحجب UDP 123 أو مصادقة فاشلة؛ الجهاز غير متزامن.</details>
2. سويتش يتزامن من خادم في الطبقة 4. ما طبقته؟
   <details><summary>الإجابة</summary>الطبقة 5.</details>
3. ما الفرق العملي بين `ntp access-group peer` و`ntp access-group serve-only`؟
   <details><summary>الإجابة</summary>`peer` يسمح للعناوين المطابقة بأن يتزامن الجهاز منها ومعها؛ `serve-only` يسمح لها فقط بأخذ الوقت من الجهاز دون أن يتزامن هو منها.</details>
4. لماذا يحقق PTP دقة أعلى بكثير من NTP؟
   <details><summary>الإجابة</summary>لأن الطوابع الزمنية تُسجل في عتاد المنفذ لحظة الإرسال والاستقبال، وتُعوَّض تأخيرات السويتشات بـ Boundary/Transparent clocks، فيُلغى تذبذب البرمجيات والطوابير.</details>
5. في PTP: t2 − t1 = 300 µs وt4 − t3 = 100 µs. ما التأخير والإزاحة؟
   <details><summary>الإجابة</summary>التأخير = (300 + 100) ÷ 2 = 200 µs، والإزاحة = (300 − 100) ÷ 2 = 100 µs (ساعة slave متقدمة بـ 100 µs).</details>
6. ما دور Transparent clock مقارنة بـ Boundary clock؟
   <details><summary>الإجابة</summary>Transparent clock لا يتزامن ولا يصبح master، بل يضيف زمن مكوث الحزمة داخله إلى حقل التصحيح؛ أما Boundary clock فيتزامن على منفذه الصاعد ويصبح master لمنافذه الأخرى.</details>

#### اللابات وبنك الأسئلة

- [لاب ENCOR 20-01: ضمان الشبكة — IP SLA وFlexible NetFlow وSPAN/ERSPAN وSNMPv3 والقياس عن بعد](../../../ccnp-enterprise/encor/20-network-assurance/labs/encor-lab-20-01-assurance-netflow-sla-telemetry/README.md) — المستوى المتقدم (يتضمن NTP لطوابع السجلات).
- [لاب CCNA 12-02: NAT وNTP وSyslog في شبكات متعددة](../../../ccna/12-ip-services-dhcp-dns-nat-ntp/labs/ccna-lab-12-02-multi-subnet-nat-ntp-syslog/README.md) — للمراجعة التأسيسية.
- لا يوجد بعد بنك أسئلة مخصص لهذا الموضوع في `questions/encor-350-401-v1.2/`، ولا لاب PTP في المستودع؛ أقرب شرح هو [وحدة ENCOR 20: ضمان الشبكة](../../../ccnp-enterprise/encor/20-network-assurance/README.md).
- مراجعة CCNA: [NTP بوضعي العميل والخادم](../ccna-200-301-v1.1/04-ip-services.md#topic-4.2).

<a id="topic-3.3.b"></a>
### 3.3.b — إعداد NAT وPAT (Configure NAT/PAT)

#### الشرح

الموضوع الثاني في الهدف 3.3 «خدمات IP»، وفعله **الإعداد (Configure)**: يجب أن تكتب الإعداد الصحيح لكل نوع، وأن تفهم ترتيب العمليات، وأن تقرأ جدول الترجمات.

**ترجمة عناوين الشبكة (Network Address Translation, NAT)** تغيّر عناوين IP في ترويسة الحزمة أثناء عبورها راوتراً. سببها الأصلي نفاد عناوين IPv4 العامة: الشبكات الداخلية تستخدم العناوين الخاصة (RFC 1918: `10.0.0.0/8` و`172.16.0.0/12` و`192.168.0.0/16`)، ولا تُوجّه هذه العناوين على الإنترنت، فيترجمها راوتر الحافة إلى عناوين عامة. وتُستخدم أيضاً عند **دمج شبكتين متداخلتي العناوين** بعد اندماج شركتين.

**المصطلحات الأربعة** — أهم ما في الموضوع وأكثر ما يُسأل عنه:

| المصطلح | المعنى | مثال |
|---|---|---|
| Inside local | عنوان الجهاز الداخلي كما يراه الداخل (الحقيقي، غالباً خاص) | `10.0.10.11` |
| Inside global | عنوان الجهاز الداخلي كما يراه العالم الخارجي (بعد الترجمة) | `203.0.113.2` |
| Outside local | عنوان الجهاز الخارجي كما يراه الداخل | `192.0.2.80` |
| Outside global | عنوان الجهاز الخارجي الحقيقي في شبكته | `192.0.2.80` |

قاعدة الحفظ: **Inside/Outside** تصف **أين يوجد الجهاز**، و**Local/Global** تصف **من أي جهة ننظر إلى العنوان**. وفي الحالات المعتادة (ترجمة المصدر الداخلي فقط) يتساوى Outside local وOutside global.

**أنواع NAT في IOS XE:**

1. **NAT الثابت (Static NAT):** ربط دائم واحد لواحد بين Inside local وInside global، ويعمل في الاتجاهين، فيسمح للخارج ببدء الاتصال بالخادم الداخلي. `ip nat inside source static <local> <global>`.
2. **NAT الثابت للمنافذ (Static PAT / Port forwarding):** ربط عنوان ومنفذ داخليين بعنوان ومنفذ عامين، فيشترك عدة خوادم في عنوان عام واحد: `ip nat inside source static tcp <local-ip> <port> <global-ip|interface> <port>`.
3. **NAT الديناميكي بمجمّع (Dynamic NAT with pool):** كل جهاز داخلي يأخذ عنواناً عاماً من مجمّع **مؤقتاً** واحداً لواحد. إذا نفد المجمّع رُفضت الاتصالات الجديدة (تزيد عدادات `misses`). يحتاج قائمة ACL تحدد من يُترجم، و`ip nat pool`، و`ip nat inside source list <ACL> pool <name>`.
4. **PAT (Port Address Translation) أو NAT overload:** كثير إلى واحد؛ عدة أجهزة تشترك في عنوان عام واحد، ويُميَّز كل اتصال بـ **رقم المنفذ** في الطبقة الرابعة (ورقم المعرّف في ICMP). نظرياً نحو 64 ألف منفذ لكل عنوان لكل بروتوكول. `ip nat inside source list <ACL> interface <outside-if> overload` أو مع `pool ... overload`. وهو النوع الأكثر استخداماً.
5. **ترجمة الخارج (Outside source NAT):** `ip nat outside source static` تغيّر عنوان الجهاز الخارجي كما يراه الداخل؛ تُستخدم عند التداخل بين شبكتين.

**تحديد الواجهات:** يجب وضع `ip nat inside` على الواجهات الداخلية و`ip nat outside` على الخارجية؛ بدونهما لا تحدث أي ترجمة. وفي IOS التقليدي يوجد أيضاً أسلوب **NVI (NAT Virtual Interface)** بالأمر `ip nat enable` على الواجهات، وهو لا يفرّق بين داخل وخارج؛ لكن NVI غير مدعوم على منصات IOS XE (مثل ISR 4000 وCatalyst 8000)، فالأسلوب المطلوب هو `ip nat inside`/`ip nat outside`.

**ترتيب العمليات (Order of operations):** يحدد متى تُطبق ACL والتوجيه بالنسبة إلى الترجمة:
- **من الداخل إلى الخارج:** ACL الواردة على الواجهة الداخلية ← **التوجيه** ← **الترجمة** ← ACL الخارجة على الواجهة الخارجية. لذلك ACL الخارجة على الواجهة الخارجية ترى العنوان **المترجم** (Inside global).
- **من الخارج إلى الداخل:** ACL الواردة على الواجهة الخارجية (ترى العنوان العام) ← **الترجمة** ← **التوجيه** ← ACL الخارجة على الواجهة الداخلية. لذلك يجب أن يحتوي جدول التوجيه مساراً إلى العنوان **الداخلي** الحقيقي.

**مؤقتات الترجمة:** الترجمات الديناميكية تبقى حتى تنتهي مهلتها: المهلة العامة الافتراضية 24 ساعة، ومهل أقصر لـ UDP وDNS وICMP، وTCP يُحذف بسرعة بعد FIN أو RST. تُضبط بـ `ip nat translation <type>-timeout`. والترجمات الثابتة لا تنتهي.

**قيود NAT:** يكسر مبدأ الاتصال من طرف إلى طرف، ويعقّد البروتوكولات التي تحمل عناوين داخل الحمولة (مثل FTP النشط وSIP)، ولذلك توجد **بوابات مستوى التطبيق (ALG)** في IOS تعدل الحمولة لهذه البروتوكولات. ويتعارض مع IPsec AH، ويحتاج IPsec ESP إلى **NAT-T** (UDP 4500). وفي IPv6 لا حاجة إليه عادة، لكن توجد NPTv6 وNAT64 لحالات خاصة.

#### مثال عملي

راوتر الحافة R1: الداخل `Gi0/0` بالشبكة `10.0.10.0/24`، والخارج `Gi0/2` بالعنوان `203.0.113.2/28` (المزود `203.0.113.1`)، والمزود خصص الكتلة `203.0.113.0/28`. المطلوب:
- خادم الويب `10.0.10.10` يظهر دائماً بالعنوان `203.0.113.10`.
- خادم البريد `10.0.10.20` يُنشر على HTTPS لبريد الويب عبر المنفذ 443 للعنوان `203.0.113.11`.
- كل المستخدمين يخرجون بـ PAT على عنوان الواجهة.

```text
R1(config)# interface GigabitEthernet0/0
R1(config-if)# ip nat inside
R1(config)# interface GigabitEthernet0/2
R1(config-if)# ip nat outside
R1(config)# ip nat inside source static 10.0.10.10 203.0.113.10
R1(config)# ip nat inside source static tcp 10.0.10.20 443 203.0.113.11 443
R1(config)# ip access-list standard NAT-USERS
R1(config-std-nacl)# permit 10.0.10.0 0.0.0.255
R1(config)# ip nat inside source list NAT-USERS interface GigabitEthernet0/2 overload
R1(config)# ip route 0.0.0.0 0.0.0.0 203.0.113.1
```

ولو أردت مجمّعاً بدل عنوان الواجهة، فالعناوين الباقية المتاحة في الكتلة `/28` هي `.12` إلى `.14` (لأن `.15` عنوان البث):

```text
R1(config)# ip nat pool PUB 203.0.113.12 203.0.113.14 netmask 255.255.255.240
R1(config)# ip nat inside source list NAT-USERS pool PUB overload
```

التحقق بعد أن تصفح مستخدم `10.0.10.11` موقعاً على `192.0.2.80` (مخرجات تمثيلية):

```text
R1# show ip nat translations
Pro  Inside global         Inside local          Outside local         Outside global
tcp  203.0.113.2:51514     10.0.10.11:51514      192.0.2.80:443        192.0.2.80:443
icmp 203.0.113.2:7         10.0.10.11:7          192.0.2.80:7          192.0.2.80:7
tcp  203.0.113.11:443      10.0.10.20:443        ---                   ---
---  203.0.113.10          10.0.10.10            ---                   ---

R1# show ip nat statistics
Total active translations: 4 (2 static, 2 dynamic; 3 extended)
Outside interfaces:
  GigabitEthernet0/2
Inside interfaces:
  GigabitEthernet0/0
Hits: 1520  Misses: 12
Expired translations: 4
Dynamic mappings:
-- Inside Source
[Id: 1] access-list NAT-USERS interface GigabitEthernet0/2 refcount 2
```

قراءة الجدول: السطر الأول ترجمة PAT؛ احتفظ الراوتر بالمنفذ الأصلي لأنه غير مستخدم، وكان سيغيره لو تعارض. السطر الأخير ترجمة ثابتة كاملة دون بروتوكول أو منفذ، ولذلك عمودا Outside فارغان؛ والسطر الثالث ترجمة ثابتة للمنفذ.

```mermaid
sequenceDiagram
    participant PC as PC 10.0.10.11
    participant R1 as R1 (NAT/PAT)
    participant WEB as Web 192.0.2.80
    PC->>R1: SRC 10.0.10.11:51514 → DST 192.0.2.80:443
    Note over R1: توجيه ثم ترجمة<br/>Inside local → Inside global
    R1->>WEB: SRC 203.0.113.2:51514 → DST 192.0.2.80:443
    WEB->>R1: SRC 192.0.2.80:443 → DST 203.0.113.2:51514
    Note over R1: ترجمة ثم توجيه<br/>البحث في جدول الترجمات
    R1->>PC: SRC 192.0.2.80:443 → DST 10.0.10.11:51514
```

#### الأخطاء الشائعة

- **نسيان `ip nat inside` أو `ip nat outside`** أو عكسهما.
- **ACL الترجمة لا تطابق شبكة المستخدمين**، أو استخدام wildcard خاطئ.
- **نسيان `overload`**، فيتحول الإعداد إلى NAT ديناميكي يستهلك عنواناً لكل جهاز ويفشل سريعاً.
- **غياب مسار في جهة المزود إلى عناوين المجمّع** عندما لا تكون من شبكة الواجهة الخارجية.
- **ACL واردة على الواجهة الخارجية تسمح بالعنوان الداخلي** بدل العام؛ في ذلك الموضع تُرى العناوين العامة قبل الترجمة.
- **إدراج عنوان الشبكة أو البث في المجمّع.**
- **تداخل عنوان ثابت مع مجمّع ديناميكي**.

#### استكشاف الأعطال

1. `show ip nat statistics`: الواجهات الداخلية والخارجية، وعدادا `Hits` و`Misses`، والمجمّعات واستهلاكها.
2. `show ip nat translations` (و`verbose`): هل تُنشأ الترجمة أصلاً؟ إن لم تُنشأ فالمشكلة في ACL أو الواجهات أو التوجيه.
3. `show access-lists NAT-USERS`: هل تزيد المطابقات؟
4. `debug ip nat` (في لاب أو مع ACL): يعرض `NAT: s=10.0.10.11->203.0.113.2, d=192.0.2.80` لكل ترجمة.
5. إذا ظهرت الترجمة ولم يعد الرد: تحقق من مسار المزود إلى العنوان العام ومن ACL الخارجية.
6. `clear ip nat translation *` بعد تعديل الإعداد، لأن الترجمات القائمة تبقى بالإعداد القديم.
7. لاتصالات وارد إلى خادم: تحقق من الترجمة الثابتة ومن السماح بالعنوان العام في ACL الخارجية.

#### نقاط مهمة للامتحان

- Inside local = العنوان الداخلي الحقيقي، Inside global = العنوان الداخلي بعد الترجمة، Outside global = العنوان الحقيقي للجهاز الخارجي.
- ثابت: `ip nat inside source static`، ديناميكي: `list ... pool`، PAT: `list ... interface ... overload`.
- `ip nat inside`/`ip nat outside` على الواجهات إلزاميان.
- من الداخل إلى الخارج: التوجيه قبل الترجمة؛ من الخارج إلى الداخل: الترجمة قبل التوجيه.
- PAT يميز الاتصالات بأرقام المنافذ، والترجمة الثابتة تسمح ببدء الاتصال من الخارج.
- التحقق: `show ip nat translations` و`show ip nat statistics`، والمسح: `clear ip nat translation *`.

#### أسئلة مراجعة

1. في `show ip nat translations` السطر `tcp 203.0.113.2:1031 10.0.10.15:52000 192.0.2.80:443 192.0.2.80:443`. ما Inside local وما Inside global؟
   <details><summary>الإجابة</summary>Inside local هو `10.0.10.15:52000` (الجهاز الحقيقي)، وInside global هو `203.0.113.2:1031` (كما يُرى على الإنترنت)، وقد غيّر PAT المنفذ لتجنب التعارض.</details>
2. مجمّع ديناميكي من خمسة عناوين بلا `overload`، والجهاز السادس لا يصل إلى الإنترنت. لماذا، وأين يظهر ذلك؟
   <details><summary>الإجابة</summary>NAT الديناميكي واحد لواحد، فنفد المجمّع؛ يزيد عداد `Misses` في `show ip nat statistics`. الحل `overload` أو مجمّع أكبر.</details>
3. أنشأت ترجمة ثابتة لخادم، ويصل المستخدمون الداخليون إليه، لكن الخارج لا يصل. ما الذي تفحصه؟
   <details><summary>الإجابة</summary>ACL الواردة على الواجهة الخارجية (يجب أن تسمح بالعنوان العام)، ومسار المزود إلى العنوان العام، ووضع `ip nat outside` على الواجهة الصحيحة، والبوابة الافتراضية على الخادم.</details>
4. ما الفرق بين `ip nat inside source static 10.0.10.10 203.0.113.10` و`ip nat inside source static tcp 10.0.10.10 80 203.0.113.10 80`؟
   <details><summary>الإجابة</summary>الأول ترجمة كاملة لكل البروتوكولات والمنافذ؛ الثاني ينشر المنفذ TCP 80 فقط، فيمكن استخدام العنوان العام نفسه لمنافذ أخرى لخوادم أخرى.</details>
5. ACL خارجة على الواجهة الخارجية تمنع المصدر `10.0.10.0/24`. هل تمنع مرور المستخدمين المترجم؟
   <details><summary>الإجابة</summary>لا؛ في اتجاه الداخل إلى الخارج تحدث الترجمة قبل ACL الخارجة، فترى ACL العنوان العام لا الخاص.</details>
6. كم عنواناً قابلاً للاستخدام في `ip nat pool` للكتلة `203.0.113.8/29` إذا كان `.9` عنوان واجهة الراوتر؟
   <details><summary>الإجابة</summary>الكتلة فيها `.8` إلى `.15`؛ يُستبعد عنوانا الشبكة والبث، والعنوان `.9` للواجهة، فيبقى `.10` إلى `.14`، أي خمسة عناوين.</details>

#### اللابات وبنك الأسئلة

- [لاب ENCOR 11-01: البنية التحتية لـ SD-WAN والأنفاق لكل ناقل وتصميم السياسات](../../../ccnp-enterprise/encor/11-sd-wan-architecture/labs/encor-lab-11-01-sdwan-underlay-and-policy-design/README.md) — المستوى المتقدم (NAT على ناقل الإنترنت).
- [لاب CCNA 12-01: DHCP وDNS وNAT وNTP](../../../ccna/12-ip-services-dhcp-dns-nat-ntp/labs/ccna-lab-12-01-dhcp-dns-nat-ntp/README.md) و[لاب CCNA 12-03: استكشاف أعطال خدمات IP](../../../ccna/12-ip-services-dhcp-dns-nat-ntp/labs/ccna-lab-12-03-ip-services-troubleshooting/README.md) — للتدرب العملي على NAT/PAT.
- لا يوجد بعد بنك أسئلة مخصص لهذا الموضوع في `questions/encor-350-401-v1.2/`.
- [وحدة CCNA 12: خدمات IP](../../../ccna/12-ip-services-dhcp-dns-nat-ntp/README.md) للشرح الكامل بالإنجليزية.
- مراجعة CCNA: [NAT الثابت والمجمّعات](../ccna-200-301-v1.1/04-ip-services.md#topic-4.1).

<a id="topic-3.3.c"></a>
### 3.3.c — إعداد بروتوكولات التكرار في البوابة الأولى مثل HSRP وVRRP (Configure first hop redundancy protocols, such as HSRP, VRRP)

#### الشرح

ضمن الهدف 3.3 «خدمات IP»، الفعل هنا **الإعداد (Configure)**. في CCNA تعلمت الغرض من FHRP؛ في ENCOR يجب أن تبني HSRP وVRRP بالأولويات والاستباق والتتبع والمصادقة، وأن توزع الحمل، وأن تقرأ حالتهما.

**المشكلة:** الجهاز الطرفي يعرف **بوابة افتراضية واحدة (Default gateway)** مضبوطة يدوياً أو عبر DHCP. إذا كان في الشبكة راوتران (أو سويتشا توزيع من الطبقة الثالثة) وسقط الذي يستخدمه الجهاز، فلن ينتقل الجهاز وحده إلى الآخر. **بروتوكولات التكرار في البوابة الأولى (First Hop Redundancy Protocols, FHRP)** تحل ذلك بعنوان **IP افتراضي (Virtual IP, VIP)** وعنوان **MAC افتراضي** يشترك فيهما الراوتران، ويملكهما فعلياً واحد منهما فقط في كل لحظة. تُضبط الأجهزة على VIP، وعند السقوط ينقل الراوتر الاحتياطي VIP وMAC إليه ويرسل **Gratuitous ARP** لتحدّث السويتشات جداول MAC، دون أي تغيير على الأجهزة.

**HSRP (Hot Standby Router Protocol)** — خاص بـ Cisco:

| الخاصية | HSRPv1 | HSRPv2 |
|---|---|---|
| أرقام المجموعات | 0–255 | 0–4095 |
| عنوان الإرسال المتعدد | `224.0.0.2` | `224.0.0.102` |
| MAC الافتراضي | `0000.0C07.ACxx` (xx = المجموعة بالست عشري) | `0000.0C9F.Fxxx` |
| IPv6 | لا | نعم (`FF02::66`) |
| صيغة الرسالة | الصيغة الأصلية | صيغة TLV وتحمل معرّف المرسل (MAC بطول 6 بايتات) |

- النقل: **UDP المنفذ 1985**. والإصدار يُضبط بـ `standby version 2` ويجب أن يتطابق على الطرفين.
- **الأدوار والحالات:** **Active** يمرر المرور، و**Standby** جاهز للاستلام، والبقية في **Listen**. الحالات: Initial ثم Learn ثم Listen ثم Speak ثم Standby أو Active.
- **الانتخاب:** أعلى **أولوية (Priority)**، الافتراضية **100** والمدى 0–255، ثم **أعلى عنوان IP للواجهة** عند التعادل.
- **الاستباق (Preemption):** **معطّل افتراضياً** في HSRP؛ أي أن راوتراً بأولوية أعلى يعود بعد إعادة التشغيل لن يستعيد الدور Active إلا بـ `standby <grp> preempt`. ويُستحسن إضافة تأخير `preempt delay minimum <sec>` حتى تكتمل جداول التوجيه بعد الإقلاع.
- **المؤقتات:** Hello **3** ثوانٍ وHold **10** ثوانٍ افتراضياً، ويمكن ضبطهما بالميلي ثانية في الإصدارين بالأمر `standby <grp> timers msec <hello> msec <hold>` للتقارب الأسرع.
- **المصادقة:** نصية (قديمة) أو MD5 بالأمر `standby <grp> authentication md5 key-string <key>`.

**VRRP (Virtual Router Redundancy Protocol)** — معيار مفتوح:

- **VRRPv2** (RFC 3768) لـ IPv4 فقط، و**VRRPv3** (RFC 5798) لـ IPv4 وIPv6 ومؤقتات بأجزاء من المئة من الثانية. يعمل مباشرة فوق IP بـ **رقم البروتوكول 112**، إلى **`224.0.0.18`** (و`FF02::12` في IPv6).
- MAC الافتراضي: **`0000.5E00.01xx`** لـ IPv4 و`0000.5E00.02xx` لـ IPv6.
- الأدوار: **Master** وBackup فقط.
- الأولوية الافتراضية **100**، و**255** محجوزة لـ **مالك العنوان (Address owner)**، أي الراوتر الذي يكون VIP هو عنوان واجهته الحقيقي، فيصبح Master دائماً.
- **الاستباق مفعّل افتراضياً**، بعكس HSRP.
- فاصل الإعلان **ثانية واحدة**، وفاصل اعتبار Master ميتاً = 3 × فاصل الإعلان + **زمن الانحراف (Skew time)**، والانحراف = (256 − الأولوية) × الفاصل ÷ 256؛ فلأولوية 110 يكون نحو 3.57 ثانية. الأولوية الأعلى تعني انحرافاً أقصر فتتقدم في الاستلام.
- على IOS XE يُفعّل VRRPv3 بالأمر العام `fhrp version vrrp v3`، ثم يُضبط على الواجهة بأسلوب عائلات العناوين `vrrp <grp> address-family ipv4`. والأوامر القديمة `vrrp <grp> ip ...` هي أسلوب VRRPv2.

**تتبع الكائنات (Object tracking):** إذا سقط رابط الراوتر Active نحو الشبكة الأساسية وبقيت واجهته نحو المستخدمين سليمة، فسيظل Active ويجذب المرور ليرسله في طريق أطول أو إلى لا مكان. الحل: `track <n> interface <if> line-protocol` أو `track <n> ip sla <op> reachability`، ثم ربطه بالمجموعة مع **خصم (Decrement)** من الأولوية. يجب أن تهبط الأولوية **دون** أولوية الراوتر الآخر، **وأن يكون الاستباق مفعّلاً على الآخر**، وإلا لن ينتقل الدور.

**توزيع الحمل:** FHRP لا يوزع الحمل داخل المجموعة الواحدة (عدا GLBP). الأسلوب المعتاد: لكل VLAN مجموعة، ويكون DSW1 هو Active لبعض الشبكات وDSW2 لغيرها، **بالتوافق مع جذر الشجرة الممتدة لكل شبكة** (الموضوع 3.1.c) حتى لا يعبر المرور رابط Po1 بلا داعٍ. وللاطلاع: **GLBP** (Cisco) يوزع الحمل داخل مجموعة واحدة بـ **AVG** الذي يرد على ARP بعناوين MAC لحتى **أربعة AVF**.

| المقارنة | HSRP | VRRP |
|---|---|---|
| المعيار | Cisco | IETF (RFC 3768 / 5798) |
| النقل | UDP 1985 | بروتوكول IP 112 |
| الأدوار | Active / Standby | Master / Backup |
| الاستباق افتراضياً | معطّل | مفعّل |
| الأولوية الافتراضية | 100 | 100 (255 لمالك العنوان) |
| VIP = عنوان واجهة | غير مسموح | مسموح (مالك العنوان) |
| Hello الافتراضي | 3 ثوانٍ / Hold 10 | 1 ثانية |

#### مثال عملي

على DSW1 وDSW2 (المخطط في مقدمة الفصل): HSRPv2 للشبكة 10 والبوابة الفعالة DSW1، وVRRPv3 للشبكة 30 والبوابة الفعالة DSW2، مطابقةً لجذور MST. التتبع على الوصلة الصاعدة `Gi1/0/48` نحو النواة.

```text
DSW1(config)# track 1 interface GigabitEthernet1/0/48 line-protocol
DSW1(config)# interface Vlan10
DSW1(config-if)# ip address 10.0.10.2 255.255.255.0
DSW1(config-if)# standby version 2
DSW1(config-if)# standby 10 ip 10.0.10.254
DSW1(config-if)# standby 10 priority 110
DSW1(config-if)# standby 10 preempt delay minimum 60
DSW1(config-if)# standby 10 authentication md5 key-string CHANGE_ME_LAB_ONLY
DSW1(config-if)# standby 10 track 1 decrement 20

DSW2(config)# fhrp version vrrp v3
DSW2(config)# track 1 interface GigabitEthernet1/0/48 line-protocol
DSW2(config)# interface Vlan30
DSW2(config-if)# ip address 10.0.30.3 255.255.255.0
DSW2(config-if)# vrrp 30 address-family ipv4
DSW2(config-if-vrrp)# address 10.0.30.254 primary
DSW2(config-if-vrrp)# priority 110
DSW2(config-if-vrrp)# track 1 decrement 20
```

وعلى DSW2 للشبكة 10: النسخة والمجموعة وVIP والمصادقة نفسها، والأولوية الافتراضية 100 مع `preempt`. وعلى DSW1 للشبكة 30: VRRPv3 بالأولوية الافتراضية. التحقق (مخرجات تمثيلية):

```text
DSW1# show standby brief
                     P indicates configured to preempt.
                     |
Interface   Grp  Pri P State   Active          Standby         Virtual IP
Vl10        10   110 P Active  local           10.0.10.3       10.0.10.254

DSW1# show standby Vlan10 | include MAC|Hello|Track
  Virtual mac address is 0000.0c9f.f00a (MAC In Use)
  Hello time 3 sec, hold time 10 sec
    Track object 1 state Up decrement 20

DSW2# show vrrp brief
  Interface          Grp  A-F Pri  Time Own Pre State   Master addr/Group addr
  Vl30                30 IPv4 110     0  N   Y  MASTER  10.0.30.3(local) 10.0.30.254
```

لاحظ أن MAC الافتراضي للمجموعة 10 في HSRPv2 هو `0000.0c9f.f00a` (0x00A = 10)، وأن MAC لمجموعة VRRP رقم 30 سيكون `0000.5e00.011e` (0x1E = 30).

**اختبار التتبع:** عند `shutdown` على `Gi1/0/48` في DSW1 (تمثيلي):

```text
%TRACK-6-STATE: 1 interface Gi1/0/48 line-protocol Up -> Down
%HSRP-5-STATECHANGE: Vlan10 Grp 10 state Active -> Speak
```

تنخفض أولوية DSW1 إلى 90، وDSW2 بأولوية 100 ومعه `preempt` يصبح Active. وعند عودة الرابط ينتظر DSW1 ستين ثانية (تأخير الاستباق) ثم يستعيد الدور.

```mermaid
sequenceDiagram
    participant PC as PC1 (gw 10.0.10.254)
    participant D1 as DSW1 Active (110)
    participant D2 as DSW2 Standby (100)
    D1-->>D2: Hello كل 3 ثوانٍ إلى 224.0.0.102
    Note over D1: سقوط Gi1/0/48 ← track 1 Down<br/>الأولوية 110 − 20 = 90
    D1-->>D2: Hello بأولوية 90
    Note over D2: preempt: 100 أكبر من 90 ← Active
    D2->>PC: Gratuitous ARP: 10.0.10.254 = 0000.0c9f.f00a
    PC->>D2: المرور يتجه إلى DSW2 دون تغيير على الجهاز
```

#### الأخطاء الشائعة

- **عدم تطابق إصدار HSRP أو رقم المجموعة أو VIP** بين الطرفين، فيصبح كل منهما Active.
- **نسيان `preempt` على الراوتر الآخر في HSRP**، فلا ينتقل الدور رغم هبوط الأولوية بالتتبع.
- **خصم غير كافٍ**: 110 − 5 = 105 ما زالت أعلى من 100.
- **عدم تطابق المصادقة** فيتجاهل كل طرف رسائل الآخر ويصبح الاثنان Active (Split brain).
- **ACL أو سياسة CoPP تمنع `224.0.0.102` أو البروتوكول 112.**
- **البوابة Active على سويتش والجذر STP على الآخر**، فيعبر المرور رابط الربط.
- **ضبط VIP في VRRPv3 دون `fhrp version vrrp v3`** على IOS XE.

#### استكشاف الأعطال

1. `show standby brief` و`show vrrp brief`: من Active/Master؟ هل يرى كل طرف الآخر في عمود Standby؟ ظهور `unknown` يعني أن الرسائل لا تصل.
2. `show standby <if> <grp>` و`show vrrp <if> <grp>` (أو `detail`): المؤقتات والمصادقة وMAC والتتبع والإصدار.
3. `show track`: حالة الكائنات وأي مجموعات تستخدمها.
4. ابحث في السجل عن `%HSRP-5-STATECHANGE` و`%VRRP-6-STATE` لمعرفة تسلسل الانتقالات وتكرارها (تأرجح = مشكلة طبقة ثانية).
5. تحقق من الطبقة الثانية بين الراوترين: الـ VLAN على الـ Trunk، وSTP، و`show mac address-table address 0000.0c9f.f00a`.
6. `debug standby events` أو `debug vrrp` في لاب.
7. من الجهاز الطرفي: `arp -a` لرؤية MAC الافتراضي للبوابة.

#### نقاط مهمة للامتحان

- HSRP: Cisco، UDP 1985، v1 على `224.0.0.2` بـ MAC `0000.0C07.ACxx`، وv2 على `224.0.0.102` بـ MAC `0000.0C9F.Fxxx`.
- HSRP: أولوية 100، Hello 3 وHold 10، والاستباق **معطّل** افتراضياً، والتعادل لأعلى IP.
- VRRP: معيار، بروتوكول IP 112، `224.0.0.18`، MAC `0000.5E00.01xx`، والاستباق **مفعّل** افتراضياً، و255 لمالك العنوان.
- VRRPv3 يدعم IPv4 وIPv6؛ على IOS XE: `fhrp version vrrp v3` ثم `vrrp <grp> address-family ipv4`.
- التتبع يخصم من الأولوية؛ يجب أن تنخفض دون الطرف الآخر مع استباق مفعّل عليه.
- وزّع الحمل بمجموعات مختلفة لكل VLAN، وطابق البوابة الفعالة مع جذر STP.
- GLBP للاطلاع: AVG واحد وحتى أربعة AVF ويوزع الحمل داخل المجموعة.

#### أسئلة مراجعة

1. DSW1 بأولوية HSRP 120 عاد بعد إعادة تشغيل، لكن DSW2 بأولوية 100 بقي Active. لماذا؟
   <details><summary>الإجابة</summary>الاستباق معطّل افتراضياً في HSRP؛ يجب `standby <grp> preempt` على DSW1 ليستعيد الدور.</details>
2. ما MAC الافتراضي لمجموعة HSRPv1 رقم 25؟ ولمجموعة VRRP رقم 25 في IPv4؟
   <details><summary>الإجابة</summary>25 = 0x19، فيكون `0000.0C07.AC19` لـ HSRPv1، و`0000.5E00.0119` لـ VRRP.</details>
3. DSW1 بأولوية 110 مع `track 1 decrement 5`، وDSW2 بأولوية 108 مع `preempt`. سقط الرابط المتتبع. هل ينتقل الدور؟
   <details><summary>الإجابة</summary>نعم؛ 110 − 5 = 105، وهي أقل من 108، ومع الاستباق على DSW2 يصبح Active. ولو كان الخصم 1 لبقي DSW1 Active بأولوية 109.</details>
4. في VRRP، لماذا قد يصبح راوتر Master بأولوية 255 دون أي إعداد للأولوية؟
   <details><summary>الإجابة</summary>لأنه مالك العنوان: VIP هو نفسه عنوان واجهته الحقيقي، فيأخذ الأولوية 255 تلقائياً.</details>
5. يظهر الراوتران كلاهما Active في HSRP. اذكر ثلاثة أسباب محتملة.
   <details><summary>الإجابة</summary>عدم وصول Hello بسبب مشكلة طبقة ثانية (VLAN غير مسموحة على الـ Trunk أو STP)، أو عدم تطابق المصادقة أو الإصدار أو رقم المجموعة، أو ACL تمنع `224.0.0.102`/UDP 1985.</details>
6. ما الفرق في النقل بين HSRP وVRRP، ولماذا يهم ذلك في ACL؟
   <details><summary>الإجابة</summary>HSRP فوق UDP 1985، وVRRP بروتوكول IP رقم 112 مباشرة؛ فقاعدة ACL تسمح بأحدهما لا تكفي للآخر.</details>

#### اللابات وبنك الأسئلة

- [لاب ENCOR 07-01: HSRPv2 مع تتبع الكائنات ومقارنة VRRP وGLBP](../../../ccnp-enterprise/encor/07-first-hop-redundancy/labs/encor-lab-07-01-hsrp-vrrp-glbp/README.md) — المستوى المتوسط.
- [لاب CCNA 18-02: توزيع الحمل والتتبع في HSRP](../../../ccna/18-first-hop-redundancy/labs/ccna-lab-18-02-hsrp-load-sharing-tracking/README.md) و[لاب CCNA 18-03: VRRPv3 واستكشاف أعطال FHRP](../../../ccna/18-first-hop-redundancy/labs/ccna-lab-18-03-vrrpv3-fhrp-troubleshooting/README.md) — تدريب إضافي.
- لا يوجد بعد بنك أسئلة مخصص لهذا الموضوع في `questions/encor-350-401-v1.2/`.
- [وحدة ENCOR 07: التكرار في البوابة الأولى](../../../ccnp-enterprise/encor/07-first-hop-redundancy/README.md) للشرح الكامل بالإنجليزية.
- مراجعة: [غرض FHRP في CCNA](../ccna-200-301-v1.1/03-ip-connectivity.md#topic-3.5)، ومواءمة الجذر في [3.1.c](#topic-3.1.c).

<a id="topic-3.3.d"></a>
### 3.3.d — وصف بروتوكولات البث المتعدد: فحص RPF وPIM SM وIGMP v2/v3 وSSM وbidir وMSDP (Describe multicast protocols, such as RPF check, PIM SM, IGMP v2/v3, SSM, bidir, and MSDP)

#### الشرح

آخر موضوعات الهدف 3.3 «خدمات IP»، وفعله **الوصف (Describe)**. المطلوب أن تشرح كيف يصل تدفق واحد من مصدر إلى مستقبلين كثيرين، وما دور كل بروتوكول في السلسلة.

**لماذا البث المتعدد (Multicast)؟** مصدر فيديو يبث 5 Mbps إلى 200 مستقبل: بالبث الأحادي (Unicast) يرسل 200 نسخة = 1 Gbps من المصدر؛ وبالبث العام (Broadcast) يزعج كل الأجهزة في الشبكة ولا يعبر الراوترات. أما البث المتعدد فيرسل **نسخة واحدة** إلى **عنوان مجموعة (Group address)**، وتنسخها الشبكة فقط عند نقاط التفرع ونحو الشبكات التي فيها مهتمون. التطبيقات: البث المرئي الداخلي، ومنصات التداول، وتوزيع الصور على الأجهزة، والتحكم الصناعي.

**العناوين:** المدى `224.0.0.0/4` (من 224 إلى 239). أهم المجالات:

| المجال | الاستخدام |
|---|---|
| `224.0.0.0/24` | محلي على الرابط، لا يُوجّه (مثل `224.0.0.5` لـ OSPF و`224.0.0.13` لـ PIM) |
| `232.0.0.0/8` | مجال SSM |
| `239.0.0.0/8` | مجال إداري خاص داخل المؤسسة (يشبه RFC 1918) |

ويُنقل عنوان المجموعة إلى MAC بالبادئة `01:00:5E` ثم **أدنى 23 بتاً** من العنوان؛ ولأن 5 بتات تضيع، فكل 32 مجموعة تشترك في MAC واحد. مثال: `239.1.1.1` و`239.129.1.1` و`224.1.1.1` كلها تصبح `01:00:5e:01:01:01` (تحقق بـ Python).

**1. IGMP: بين المستقبل وأول راوتر**

**IGMP (Internet Group Management Protocol)** يعمل على الشبكة المحلية فقط: الجهاز يعلن رغبته في استقبال مجموعة، والراوتر يتتبع وجود مهتمين على كل واجهة.

- **IGMPv2 (RFC 2236):** رسائل **Membership Report** للانضمام، و**Leave Group** للمغادرة (إلى `224.0.0.2`)، ويرد الراوتر على المغادرة بـ **Group-Specific Query** ليتأكد ألا مهتم آخر باقٍ. يرسل **المستعلم (Querier)** — صاحب **أدنى عنوان IP** على الشبكة — استعلامات عامة دورية (60 ثانية افتراضياً في IOS). الجهاز يحدد **المجموعة فقط**، أي يقبل أي مصدر، وهذا هو نموذج **ASM (Any-Source Multicast)**.
- **IGMPv3 (RFC 3376):** يضيف **تصفية المصدر**: الجهاز يقول «أريد المجموعة G من المصدر S فقط» (وضع INCLUDE) أو «من الجميع عدا S» (وضع EXCLUDE). التقارير تُرسل إلى `224.0.0.22`. وهو **شرط أساسي لـ SSM**.
- **IGMP snooping:** على السويتشات، يتنصت السويتش على رسائل IGMP فيرسل المجموعة فقط إلى المنافذ التي طلبتها بدل إغراق كل منافذ الشبكة.

**2. PIM: بين الراوترات**

**PIM (Protocol Independent Multicast)** يبني **أشجار توزيع** بين الراوترات. «مستقل عن البروتوكول» لأنه لا يتبادل مسارات، بل يستخدم **جدول التوجيه الأحادي الموجود** (أياً كان مصدره) لفحص RPF. يعمل فوق IP بـ **رقم البروتوكول 103**، ويرسل Hello إلى `224.0.0.13` كل 30 ثانية، وينتخب على كل شبكة **DR** (أعلى أولوية ثم أعلى IP) ليتولى تسجيل المصادر المحلية وإرسال Joins.

**فحص RPF (Reverse Path Forwarding check):** القاعدة التي تمنع الحلقات في البث المتعدد: عندما تصل حزمة متعددة على واجهة، ينظر الراوتر في جدول التوجيه الأحادي: ما الواجهة التي **يستخدمها هو للوصول إلى المصدر** (أو إلى RP في الشجرة المشتركة)؟ إذا وصلت الحزمة على تلك الواجهة نفسها فهي **تجتاز الفحص** وتُنسخ إلى الواجهات الخارجة؛ وإلا **تُسقط**. ولهذا فإن أي اختلاف بين التوجيه الأحادي ومسار البث المتعدد (مثلاً رابط لم يُفعّل عليه PIM لكنه أفضل مسار أحادي) يكسر الاستقبال. والإصلاح بمسار متعدد ثابت `ip mroute` أو بتفعيل PIM على الرابط.

**PIM-SM (Sparse Mode، RFC 7761):** نموذج «لا ترسل إلا لمن طلب»:
- **نقطة الالتقاء (Rendezvous Point, RP):** راوتر يلتقي عنده المصدر والمستقبلون. يجب أن يعرف كل الراوترات عنوانه: إعداد ثابت (`ip pim rp-address`)، أو **Auto-RP** (Cisco)، أو **BSR** (معيار).
- **الشجرة المشتركة (Shared tree, RPT):** يرمز لها **(\*,G)**. عندما يطلب مستقبل المجموعة، يرسل **آخر راوتر (Last-Hop Router, LHR)** رسالة **PIM Join** خطوة خطوة نحو RP.
- **التسجيل (Register):** عندما يبدأ المصدر البث، يغلّف **أول راوتر (First-Hop Router, FHR)** الحزم في رسائل **Register** أحادية إلى RP، فيبني RP شجرة **(S,G)** نحو المصدر ثم يرسل **Register-Stop**.
- **التحول إلى أقصر مسار (SPT switchover):** بعد وصول أول حزمة إلى LHR عبر RP، يرسل LHR Join مباشرة نحو المصدر ليبني **شجرة المصدر (Source tree, SPT)** **(S,G)**، ثم يقطع الفرع عبر RP بـ Prune. وفي IOS يحدث ذلك افتراضياً فور أول حزمة (عتبة 0)، ويمكن منعه بـ `ip pim spt-threshold infinity`.
- (وللمقارنة: **PIM-DM** يغرق الشبكة كلها ثم يقلّم، وهو غير مناسب للشبكات الكبيرة.)

**3. SSM (Source-Specific Multicast، RFC 4607):** المستقبل يعرف المصدر مسبقاً ويطلب **(S,G)** بـ IGMPv3، فيرسل LHR Join مباشرة نحو المصدر: **لا RP، ولا Register، ولا شجرة مشتركة**. أبسط وأكثر أماناً (لا يستطيع مصدر غريب الدخول إلى المجموعة)، ومثالي للبث من مصدر معروف. المجال الافتراضي `232.0.0.0/8`، ويُفعّل بـ `ip pim ssm default`.

**4. PIM ثنائي الاتجاه (Bidirectional PIM, Bidir، RFC 5015):** لتطبيقات **كثير إلى كثير** حيث كل مشارك مصدر ومستقبل. يستخدم **الشجرة المشتركة فقط** ولا ينشئ حالات (S,G) أبداً، فتبقى الحالة على الراوترات صغيرة مهما كثرت المصادر. المرور يصعد نحو RP وينزل منه على الشجرة نفسها، ويُنتخب على كل رابط **Designated Forwarder (DF)** ليمنع الحلقات بدل فحص RPF التقليدي للمصدر. يُفعّل بـ `ip pim bidir-enable` ويُعلن RP بالخيار `bidir`.

**5. MSDP (Multicast Source Discovery Protocol، RFC 3618):** في PIM-SM يعرف كل RP المصادر في نطاقه فقط. MSDP يربط RPs في **نطاقات PIM مختلفة** (أو داخل النطاق نفسه في تصميم **Anycast RP** حيث تحمل عدة RPs العنوان نفسه): تتجاور RPs عبر **TCP المنفذ 639**، وعندما يسجل مصدر عند RP يرسل رسالة **Source-Active (SA)** إلى نظرائه، فإن كان لدى أحدهم مستقبلون بنى شجرة (S,G) عبر النطاقات نحو المصدر.

| النموذج | الشجرة | يحتاج RP | IGMP المطلوب | الحالة على الراوترات | الاستخدام |
|---|---|---|---|---|---|
| PIM-SM (ASM) | مشتركة ثم مصدر | نعم | v2 أو v3 | (\*,G) و(S,G) | عام |
| SSM | مصدر فقط | لا | v3 | (S,G) فقط | مصدر معروف |
| Bidir | مشتركة فقط | نعم | v2 أو v3 | (\*,G) فقط | كثير إلى كثير |
| MSDP | — | يربط RPs | — | رسائل SA | بين النطاقات وAnycast RP |

#### مثال عملي

مصدر `10.1.1.10` يبث `239.1.1.1` خلف R1 (FHR)، وRP هو Loopback R2 `10.255.255.2`، والمستقبلون خلف R3 (LHR). R1 وR3 متصلان أيضاً مباشرة.

```mermaid
flowchart LR
    SRC["المصدر 10.1.1.10"] --- R1["R1 — FHR/DR"]
    R1 -- "Register أحادي ثم (S,G)" --> R2["R2 — RP<br/>10.255.255.2"]
    R2 -- "(*,G) الشجرة المشتركة" --> R3["R3 — LHR"]
    R1 -. "SPT بعد التحول" .-> R3
    R3 --- RCV["المستقبلون<br/>IGMP Report لـ 239.1.1.1"]
```

إعداد مبسط على كل راوتر:

```text
R3(config)# ip multicast-routing
R3(config)# ip pim rp-address 10.255.255.2
R3(config)# interface range GigabitEthernet0/0 - 2
R3(config-if-range)# ip pim sparse-mode
```

(على راوترات IOS XE مثل ISR 4000 وASR 1000 وCatalyst 8000 يُكتب الأمر `ip multicast-routing distributed`، أما سويتشات Catalyst 9000 فتستخدم `ip multicast-routing` وحده.) التحقق على R3 (مخرجات تمثيلية):

```text
R3# show ip igmp groups
IGMP Connected Group Membership
Group Address    Interface                Uptime    Expires   Last Reporter
239.1.1.1        GigabitEthernet0/2       00:05:14  00:02:39  10.3.3.25

R3# show ip mroute 239.1.1.1
(*, 239.1.1.1), 00:05:12/stopped, RP 10.255.255.2, flags: SJC
  Incoming interface: GigabitEthernet0/0, RPF nbr 10.0.23.2
  Outgoing interface list:
    GigabitEthernet0/2, Forward/Sparse, 00:05:12/00:02:41

(10.1.1.10, 239.1.1.1), 00:04:58/00:02:57, flags: JT
  Incoming interface: GigabitEthernet0/1, RPF nbr 10.0.13.1
  Outgoing interface list:
    GigabitEthernet0/2, Forward/Sparse, 00:04:58/00:02:41

R3# show ip rpf 10.1.1.10
RPF information for ? (10.1.1.10)
  RPF interface: GigabitEthernet0/1
  RPF neighbor: ? (10.0.13.1)
  RPF route/mask: 10.1.1.0/24
  RPF type: unicast (ospf 1)
```

القراءة: الحالة (\*,G) واردة من جهة RP عبر `Gi0/0`، والحالة (S,G) بالعلَمين `J` و`T` تعني أن R3 تحول إلى شجرة المصدر عبر الرابط المباشر `Gi0/1`؛ و`show ip rpf` يؤكد أن التوجيه الأحادي إلى المصدر يمر بـ `Gi0/1`، فيجتاز المرور الوارد عليه فحص RPF. العلم `S` = Sparse، و`C` = مستقبل متصل مباشرة.

#### الأخطاء الشائعة

- **عدم تفعيل `ip multicast-routing`** أو تفعيل PIM على بعض الواجهات فقط، فيفشل فحص RPF على المسار الذي يفضله التوجيه الأحادي.
- **عنوان RP غير متطابق بين الراوترات** أو غير قابل للوصول.
- **استخدام SSM مع أجهزة لا تدعم إلا IGMPv2.**
- **الظن أن IGMP يعمل بين الراوترات**؛ هو بين المضيف وأول راوتر فقط.
- **غياب IGMP snooping** على السويتشات، فتُغرق المجموعات كل المنافذ.
- **ACL أو جدار ناري يمنع البروتوكول 103 أو رسائل Register** أحادية الاتجاه إلى RP.
- **الخلط بين دور MSDP ودور PIM**؛ MSDP لا يمرر بيانات، بل يعلن وجود المصادر.

#### استكشاف الأعطال

اتبع الترتيب من المستقبل إلى المصدر:

1. **المستقبل:** `show ip igmp groups` على LHR، و`show ip igmp snooping groups` على السويتش. لا مجموعة = مشكلة في التطبيق أو IGMP.
2. **PIM:** `show ip pim neighbor` و`show ip pim interface`: هل يوجد جار على كل رابط في المسار؟
3. **RP:** `show ip pim rp mapping`: هل يعرف كل راوتر RP نفسه؟
4. **الحالة:** `show ip mroute <group>`: هل توجد (\*,G) و(S,G)؟ وما الواجهة الواردة وقائمة الخارجة؟
5. **RPF:** `show ip rpf <source>` وقارنها بالواجهة الواردة؛ عدم التطابق يعني إسقاطاً. `show ip mroute count` يعرض عدادات الحزم الساقطة بفشل RPF.
6. **المصدر:** على FHR، هل وصلت الحزم؟ وهل أُرسلت Register وظهر (S,G) على RP؟
7. لـ MSDP: `show ip msdp peer` و`show ip msdp sa-cache`.

#### نقاط مهمة للامتحان

- فحص RPF: تُقبل الحزمة فقط إن وصلت على الواجهة التي يستخدمها التوجيه الأحادي نحو المصدر (أو RP).
- IGMPv2: Report وLeave وGroup-Specific Query، والمستعلم أدنى IP. IGMPv3: تصفية المصدر INCLUDE/EXCLUDE، وهو شرط SSM.
- PIM-SM: RP، و(\*,G) للشجرة المشتركة، وRegister/Register-Stop، والتحول إلى SPT (S,G)، وفي IOS فور أول حزمة.
- SSM: لا RP، والمجال `232.0.0.0/8`، و(S,G) مباشرة.
- Bidir: شجرة مشتركة فقط بلا (S,G)، وDF على كل رابط، للتطبيقات كثير إلى كثير.
- MSDP: TCP 639 بين RPs، ورسائل Source-Active، للنطاقات المتعددة وAnycast RP.
- PIM بروتوكول IP 103، وHello إلى `224.0.0.13`، وMAC المتعدد `01:00:5E` + أدنى 23 بتاً.

#### أسئلة مراجعة

1. حزم المجموعة تصل إلى R3 على `Gi0/0`، لكن `show ip rpf` للمصدر يشير إلى `Gi0/1` الذي لم يُفعّل عليه PIM. ما النتيجة والإصلاح؟
   <details><summary>الإجابة</summary>تفشل الحزم في فحص RPF فتُسقط. الإصلاح تفعيل PIM على `Gi0/1` أو إضافة `ip mroute` ثابت يجعل RPF نحو `Gi0/0`.</details>
2. لماذا لا يحتاج SSM إلى نقطة التقاء؟
   <details><summary>الإجابة</summary>لأن المستقبل يحدد المصدر بنفسه عبر IGMPv3، فيبني LHR شجرة (S,G) مباشرة نحو المصدر دون حاجة إلى اكتشاف المصادر عبر RP.</details>
3. منصة مؤتمرات يرسل فيها 500 مشارك ويستقبلون في الوقت نفسه. أي نموذج PIM أنسب ولماذا؟
   <details><summary>الإجابة</summary>Bidir-PIM، لأنه لا ينشئ حالة (S,G) لكل مصدر، فتبقى حالة الراوترات صغيرة مع شجرة مشتركة واحدة.</details>
4. ما وظيفة رسالة Register-Stop؟
   <details><summary>الإجابة</summary>يرسلها RP إلى FHR بعد أن يبني شجرة (S,G) أصلية نحو المصدر ويبدأ استقبال الحزم عليها، ليوقف FHR تغليف الحزم في Register أحادية.</details>
5. شركتان مندمجتان لكل منهما نطاق PIM-SM وRP خاص. كيف يتعرف مستقبل في الأولى على مصدر في الثانية؟
   <details><summary>الإجابة</summary>بجيرة MSDP بين RPs عبر TCP 639؛ يعلن RP الثاني المصدر برسالة SA، فيبني RP الأول (أو LHR) شجرة (S,G) نحو المصدر.</details>
6. لماذا يمكن أن يستقبل جهاز إطارات مجموعة لم ينضم إليها، رغم أن الإطارات موجهة إلى MAC متعدد؟
   <details><summary>الإجابة</summary>لأن 32 مجموعة IP تشترك في MAC واحد (تضيع 5 بتات)، فتمر إطارات مجموعة أخرى من بطاقة الشبكة ثم يسقطها نظام التشغيل في طبقة IP.</details>

#### اللابات وبنك الأسئلة

- [لاب ENCOR 09-01: PIM Sparse Mode مع RP ثابت وIGMP وRPF وSSM](../../../ccnp-enterprise/encor/09-multicast/labs/encor-lab-09-01-pim-sm-static-rp-igmp/README.md) — المستوى المتقدم.
- لا يوجد بعد بنك أسئلة مخصص لهذا الموضوع في `questions/encor-350-401-v1.2/`، ولا لاب خاص بـ Bidir أو MSDP؛ الشرح في الوحدة أدناه.
- [وحدة ENCOR 09: البث المتعدد](../../../ccnp-enterprise/encor/09-multicast/README.md) للشرح الكامل بالإنجليزية.
- مراجعة CCNA: [عناوين البث المتعدد في IPv6](../ccna-200-301-v1.1/01-network-fundamentals.md#topic-1.9.c).
