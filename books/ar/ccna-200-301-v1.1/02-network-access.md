## الفصل 2 — الوصول إلى الشبكة (Network Access)

يغطي هذا الفصل المجال الرسمي 2.0، ووزنه 20% من الامتحان: شبكات VLAN والـ Trunk، وبروتوكولات الاكتشاف CDP وLLDP، وتجميع المنافذ EtherChannel، وبروتوكول الشجرة الممتدة Rapid PVST+، ومعمارية الوايرلس وإدارة الأجهزة.

<a id="topic-2.1.a"></a>
### 2.1.a — منافذ الوصول للبيانات والصوت (Access ports (data and voice))

#### الشرح

**الشبكة المحلية الافتراضية (VLAN)** تقسيم منطقي لسويتش واحد أو لعدة سويتشات إلى نطاقات بث (Broadcast domains) منفصلة. الإطار الذي يدخل من منفذ في VLAN 10 لا يخرج إلا من منافذ تنتمي إلى VLAN 10، حتى لو كانت كل المنافذ على الجهاز نفسه. لذلك يحتاج الجهازان في شبكتين افتراضيتين مختلفتين إلى راوتر أو سويتش طبقة ثالثة كي يتواصلا.

**منفذ الوصول (Access port)** هو المنفذ الذي يتصل بجهاز طرفي مثل حاسوب أو طابعة. يتبع هذا المنفذ VLAN بيانات واحدة فقط، ويرسل الإطارات ويستقبلها **دون وسم (Untagged)**، فالجهاز الطرفي لا يعرف أصلاً أنه داخل VLAN. السويتش هو الذي يتذكر أن هذا المنفذ يتبع VLAN 10، ويضيف الوسم إذا احتاج إلى نقل الإطار عبر وصلة Trunk إلى سويتش آخر.

نطاق VLAN **العادي (Normal range)** الذي يطلبه هذا الهدف هو من 1 إلى 1005. منها VLAN 1 الافتراضية، والأرقام من 1002 إلى 1005 محجوزة لتقنيات قديمة ولا يمكن حذفها أو استخدامها. أما **النطاق الممتد (Extended range)** فمن 1006 إلى 4094.

| النطاق | الأرقام | ملاحظات |
|---|---|---|
| VLAN الافتراضية | 1 | موجودة دائماً ولا تُحذف |
| النطاق العادي | 2 – 1001 | للاستخدام العام، وهو مجال هذا الهدف |
| محجوزة | 1002 – 1005 | لتقنيات Token Ring وFDDI القديمة، لا تُحذف ولا تُستخدم |
| النطاق الممتد | 1006 – 4094 | يحتاج VTP في الوضع الشفاف أو VTPv3 على الأجهزة القديمة |

يحفظ السويتش الـ VLANs العادية في ملف منفصل اسمه `vlan.dat` في ذاكرة الفلاش، وليس في ملف الإعداد الجاري فقط، لذلك قد تبقى بعد مسح الإعداد بالأمر `erase startup-config` إذا لم يُحذف هذا الملف.

**شبكة الصوت (Voice VLAN)** حالة خاصة: الهاتف الشبكي (IP Phone) يحتوي في داخله على سويتش صغير بثلاثة منافذ، واحد نحو السويتش وواحد للحاسوب المتصل خلفه وواحد داخلي للهاتف نفسه. بذلك يحمل منفذ السويتش الواحد نوعين من الحركة:

- حركة الحاسوب، وتسير دون وسم في **VLAN البيانات (Data VLAN)** المحددة بالأمر `switchport access vlan`.
- حركة الهاتف، وتسير موسومة بوسم 802.1Q في **VLAN الصوت** المحددة بالأمر `switchport voice vlan`، ويضع الهاتف عادةً قيمة الأولوية CoS 5 في الوسم حتى تعاملها الشبكة معاملة تفضيلية.

كيف يعرف الهاتف رقم VLAN الصوت؟ يخبره السويتش عبر بروتوكول **CDP** (أو LLDP-MED مع الهواتف غير التابعة لـ Cisco). ورغم وجود وسم على حركة الهاتف، يبقى المنفذ في نظر Cisco **منفذ وصول** وليس Trunk، ويظهر في الأمر `show interfaces trunk` فقط إذا جعلته Trunk فعلاً.

خطوات الإعداد الصحيحة لأي منفذ وصول: أنشئ الـ VLAN وسمّها، ثم ثبّت المنفذ في وضع الوصول بالأمر `switchport mode access` حتى يتوقف التفاوض الديناميكي على الـ Trunk (DTP)، ثم اربطه بالـ VLAN، وأضف VLAN الصوت إذا كان عليه هاتف. التثبيت مهم أمنياً: المنفذ المتروك في وضعه الديناميكي قد يتحول إلى Trunk إذا وصله شخص بجهاز يتفاوض.

#### مثال عملي

سويتش في مكتب: VLAN 10 للبيانات باسم DATA، وVLAN 110 للصوت باسم VOICE، والمنفذ `Gi1/0/5` عليه هاتف وخلفه حاسوب.

```text
SW1(config)# vlan 10
SW1(config-vlan)# name DATA
SW1(config-vlan)# vlan 110
SW1(config-vlan)# name VOICE
SW1(config-vlan)# exit
SW1(config)# interface GigabitEthernet1/0/5
SW1(config-if)# description PHONE-AND-PC
SW1(config-if)# switchport mode access
SW1(config-if)# switchport access vlan 10
SW1(config-if)# switchport voice vlan 110
SW1(config-if)# end
SW1# show interfaces GigabitEthernet1/0/5 switchport
Name: Gi1/0/5
Switchport: Enabled
Administrative Mode: static access
Operational Mode: static access
Administrative Trunking Encapsulation: dot1q
Operational Trunking Encapsulation: native
Negotiation of Trunking: Off
Access Mode VLAN: 10 (DATA)
Trunking Native Mode VLAN: 1 (default)
Administrative Native VLAN tagging: enabled
Voice VLAN: 110 (VOICE)
```

المخرجات تمثيلية مختصرة. لاحظ ثلاثة أسطر: `Operational Mode: static access` تعني أن المنفذ وصول فعلاً، و`Negotiation of Trunking: Off` تعني أن DTP متوقف، و`Voice VLAN: 110` تؤكد إعداد الصوت. وفي `show vlan brief` سيظهر المنفذ `Gi1/0/5` تحت VLAN 10 وتحت VLAN 110 كذلك.

#### الأخطاء الشائعة

- **ربط المنفذ بـ VLAN غير موجودة.** يُنشئ IOS الـ VLAN تلقائياً في هذه الحالة برسالة `% Access VLAN does not exist. Creating vlan 30`، فيبدو الإعداد صحيحاً، لكن الـ VLAN الجديدة لا تكون مسموحاً بها على كل وصلات الـ Trunk إذا كانت قوائم السماح محددة يدوياً.
- **ترك المنفذ دون `switchport mode access`.** يعمل المنفذ اليوم، لكنه قابل للتفاوض على Trunk غداً.
- **عكس الأمرين:** وضع رقم الصوت في `switchport access vlan` ورقم البيانات في `switchport voice vlan`، فيحصل الحاسوب على عنوان من شبكة الهواتف.
- **تعطيل CDP على منفذ الهاتف** دون بديل LLDP-MED، فلا يعرف الهاتف VLAN الصوت.
- **الظن أن منفذ الوصول يمكنه حمل VLANين للبيانات.** هذا غير ممكن، والمطلوب حينها وصلة Trunk.

#### استكشاف الأعطال

1. `show vlan brief`: هل الـ VLAN موجودة وحالتها `active`؟ وهل المنفذ مذكور تحتها؟ المنفذ الذي هو Trunk لا يظهر في هذا الجدول أصلاً.
2. `show interfaces <if> switchport`: قارن `Administrative Mode` بـ `Operational Mode`، وتأكد من رقم `Access Mode VLAN` و`Voice VLAN`.
3. `show interfaces status`: عمود Vlan يجب أن يطابق التصميم، وإذا ظهرت الحالة `err-disabled` فالمشكلة في ميزة أمنية وليست في الـ VLAN.
4. على الهاتف أو بالأمر `show cdp neighbors detail`: هل يرى السويتش الهاتف؟ وهل يحصل الهاتف على عنوان من شبكة الصوت؟
5. إذا كان الجهازان في الـ VLAN نفسها على سويتشين مختلفين ولا يتواصلان، انتقل إلى فحص الـ Trunk (الموضوع 2.2.a).

#### نقاط مهمة للامتحان

- منفذ الوصول يحمل **VLAN بيانات واحدة** دون وسم، ويمكن أن يضاف إليه **VLAN صوت واحدة** موسومة.
- النطاق العادي من 1 إلى 1005، والأرقام 1002 إلى 1005 محجوزة.
- `switchport mode access` يوقف DTP، ويظهر ذلك في `Negotiation of Trunking: Off`.
- الهاتف يعرف VLAN الصوت من CDP أو LLDP-MED، ويضع CoS 5 على حركته.
- `show vlan brief` لا يعرض منافذ الـ Trunk، و`show interfaces switchport` هو المرجع لمعرفة الوضع التشغيلي.

#### أسئلة مراجعة

1. منفذ عليه هاتف وحاسوب. أي الحركتين تكون موسومة على السلك بين الهاتف والسويتش؟
   <details><summary>الإجابة</summary>حركة الهاتف فقط، وتحمل وسم VLAN الصوت. حركة الحاسوب تمر دون وسم وتنتمي إلى VLAN البيانات.</details>
2. ما فائدة الأمر `switchport mode access` إذا كان المنفذ يعمل دونه؟
   <details><summary>الإجابة</summary>يثبّت المنفذ في وضع الوصول ويوقف تفاوض DTP، فلا يمكن لجهاز موصول أن يحوله إلى Trunk، ويظهر ذلك في السطر `Negotiation of Trunking: Off`.</details>
3. كتبت `switchport access vlan 40` ولم تكن VLAN 40 موجودة. ماذا يحدث؟
   <details><summary>الإجابة</summary>ينشئ IOS الـ VLAN 40 تلقائياً باسم افتراضي `VLAN0040` ويربط المنفذ بها، مع رسالة تنبيه بذلك.</details>
4. ما البروتوكول الذي يخبر هاتف Cisco برقم VLAN الصوت؟
   <details><summary>الإجابة</summary>CDP، ويمكن استخدام LLDP-MED مع هواتف الشركات الأخرى.</details>
5. في أي ملف يحفظ السويتش قاعدة بيانات الـ VLANs العادية؟
   <details><summary>الإجابة</summary>في الملف `vlan.dat` في ذاكرة الفلاش، لذلك لا يكفي مسح `startup-config` لإزالة الـ VLANs.</details>

#### اللابات وبنك الأسئلة

- [لاب 06-01: VLANs, Access Ports and 802.1Q Trunking](../../../ccna/06-vlans-and-trunking/labs/ccna-lab-06-01-vlans-trunking/README.md) — المستوى الأساسي.
- [لاب 16-02: Structured troubleshooting basics: one fault per layer on a small routed network](../../../ccna/16-network-troubleshooting/labs/ccna-lab-16-02-layered-fault-isolation/README.md) — المستوى الأساسي.
- [لاب 03-02: Access-Port Standards, Storm Control and MAC Address Table Management](../../../ccna/03-ethernet-and-switching/labs/ccna-lab-03-02-interface-tuning-storm-control/README.md) — المستوى المتوسط.
- [لاب 06-02: VTP Domains, Voice VLAN and a Dedicated Management VLAN](../../../ccna/06-vlans-and-trunking/labs/ccna-lab-06-02-vtp-voice-management-vlan/README.md) — المستوى المتوسط.
- [لاب 02-03: End-to-End Path Failure Isolation, Layer by Layer](../../../ccna/02-osi-and-tcpip-models/labs/ccna-lab-02-03-layered-path-isolation/README.md) — المستوى المتقدم.
- [لاب 06-03: Multi-Switch VLAN and Trunk Fault Hunt](../../../ccna/06-vlans-and-trunking/labs/ccna-lab-06-03-multi-switch-vlan-fault-hunt/README.md) — المستوى المتقدم.
- [لاب 06-05: Finishing a Half-Done VLAN 1 Cutover - Audit, Fault Hunt and Runbook](../../../ccna/06-vlans-and-trunking/labs/ccna-lab-06-05-vlan1-cutover-fault-hunt/README.md) — المستوى المتقدم.
- [لاب 16-01: Structured multi-fault troubleshooting across Layers 1 to 4](../../../ccna/16-network-troubleshooting/labs/ccna-lab-16-01-multi-fault-troubleshooting/README.md) — المستوى المتقدم.
- [بنك أسئلة الموضوع 2.1.a](../../../questions/ccna-200-301-v1.1/2.1.a.yaml) — 20 سؤالاً، ويمكن حلها في [محاكي الامتحانات](../../../exam/index.html) من «اختبار موضوع».
- [وحدة CCNA 06: شبكات VLAN والـ Trunk](../../../ccna/06-vlans-and-trunking/README.md) للشرح الكامل بالإنجليزية.

<a id="topic-2.1.b"></a>
### 2.1.b — الشبكة الافتراضية الافتراضية VLAN 1 (Default VLAN)

#### الشرح

عند تشغيل سويتش Cisco جديد بإعدادات المصنع، تكون كل منافذه في **VLAN 1**، وتسمى **الـ VLAN الافتراضية (Default VLAN)** واسمها `default`. هذا يعني أن السويتش يعمل «من العلبة» كسويتش عادي بنطاق بث واحد، دون أي إعداد.

لـ VLAN 1 خصائص تميزها عن أي VLAN أخرى:

- **لا يمكن حذفها ولا تغيير اسمها.** محاولة `no vlan 1` ترجع رسالة خطأ.
- **هي الـ VLAN الأصلية (Native VLAN) افتراضياً** على كل وصلات الـ Trunk، أي أن إطاراتها تمر دون وسم 802.1Q ما لم تغيّر ذلك.
- **تستخدمها بروتوكولات التحكم في الطبقة الثانية** مثل CDP وVTP وDTP وPAgP في رسائلها على الـ Trunk، حتى لو لم يكن فيها أي مستخدم.
- **واجهة الإدارة الافتراضية** على السويتش هي `interface Vlan1`، وهي في البداية بلا عنوان وفي حالة `shutdown` على كثير من الطرازات.

لماذا يهتم الامتحان بها؟ لأن ترك كل شيء في VLAN 1 خطر وفوضى: أي جهاز يوصل بأي منفذ فارغ يصبح في الشبكة نفسها مع أجهزة الإدارة، والإطارات دون وسم على الـ Trunk تفتح الباب لهجوم **القفز بين الـ VLANs بالوسم المزدوج (Double-tagging VLAN hopping)**. لذلك توصي الممارسات الجيدة بما يلي:

1. نقل كل منافذ المستخدمين إلى VLANs بيانات مخصصة.
2. وضع المنافذ غير المستخدمة في VLAN معزولة لا يوجد فيها شيء (تسمى أحياناً Parking أو Blackhole VLAN)، مع `shutdown`.
3. نقل واجهة الإدارة إلى VLAN إدارة مستقلة، مثل VLAN 99، وإيقاف `interface Vlan1`.
4. تغيير الـ Native VLAN على الـ Trunk إلى رقم غير مستخدم، وعدم إرسال حركة مستخدمين فيها.
5. يمكن إزالة VLAN 1 من قائمة الـ VLANs المسموح بها على الـ Trunk لمنع حركة المستخدمين فيها، ويستمر السويتش مع ذلك في تبادل رسائل بروتوكولات التحكم.

| العنصر | الإعداد الافتراضي | الممارسة المستحسنة |
|---|---|---|
| منافذ المستخدمين | كلها في VLAN 1 | VLANs بيانات حسب الوظيفة |
| المنافذ غير المستخدمة | VLAN 1 ومفعّلة | VLAN معزولة مع `shutdown` |
| واجهة الإدارة | `interface Vlan1` | `interface Vlan99` مثلاً، وإيقاف Vlan1 |
| الـ Native VLAN على الـ Trunk | 1 | رقم غير مستخدم، مثل 999 |
| قائمة السماح على الـ Trunk | 1 – 4094 | الـ VLANs المطلوبة فقط |

انتبه إلى أن «الـ VLAN الافتراضية» و«الـ Native VLAN» مفهومان مختلفان يتطابقان فقط في الإعداد الافتراضي: الأولى هي التي توضع فيها المنافذ عند غياب الإعداد، والثانية هي التي تمر دون وسم على الـ Trunk.

#### مثال عملي

سويتش جديد قبل أي إعداد (مخرجات تمثيلية مختصرة):

```text
SW1# show vlan brief
VLAN Name                             Status    Ports
---- -------------------------------- --------- -------------------------------
1    default                          active    Gi1/0/1, Gi1/0/2, Gi1/0/3, Gi1/0/4
                                                Gi1/0/5, Gi1/0/6, Gi1/0/7, Gi1/0/8
1002 fddi-default                     act/unsup
1003 token-ring-default               act/unsup
1004 fddinet-default                  act/unsup
1005 trnet-default                    act/unsup
SW1# configure terminal
SW1(config)# no vlan 1
%Default VLAN 1 may not be deleted.
```

خطة الترحيل بعيداً عن VLAN 1:

```text
SW1(config)# vlan 99
SW1(config-vlan)# name MGMT
SW1(config-vlan)# vlan 999
SW1(config-vlan)# name PARKING
SW1(config-vlan)# exit
SW1(config)# interface range GigabitEthernet1/0/7 - 8
SW1(config-if-range)# switchport mode access
SW1(config-if-range)# switchport access vlan 999
SW1(config-if-range)# shutdown
SW1(config-if-range)# exit
SW1(config)# interface Vlan99
SW1(config-if)# ip address 10.10.99.11 255.255.255.0
SW1(config-if)# no shutdown
SW1(config-if)# interface Vlan1
SW1(config-if)# shutdown
SW1(config-if)# exit
SW1(config)# ip default-gateway 10.10.99.1
```

بعد ذلك تُدار المنظومة من شبكة الإدارة `10.10.99.0/24`، ولا يبقى في VLAN 1 أي منفذ مستخدم. لاحظ أن السويتش في الطبقة الثانية يحتاج `ip default-gateway` كي يرد على من يديره من شبكة أخرى.

#### الأخطاء الشائعة

- **إيقاف `interface Vlan1` قبل تشغيل واجهة الإدارة الجديدة** وأنت متصل عن بعد، فتنقطع جلستك.
- **نقل واجهة الإدارة إلى VLAN 99 دون السماح بـ VLAN 99 على الـ Trunk** نحو الراوتر أو السويتش الموزّع.
- **الخلط بين VLAN 1 والـ Native VLAN**: تغيير الـ Native VLAN لا ينقل المنافذ الموجودة في VLAN 1، والعكس صحيح.
- **ترك المنافذ الفارغة في VLAN 1 ومفعّلة**، فيدخل أي جهاز غريب إلى شبكة الأجهزة الحساسة.

#### استكشاف الأعطال

1. `show vlan brief`: ما المنافذ التي ما زالت في VLAN 1؟ يجب أن تكون القائمة فارغة أو مقصودة.
2. `show interfaces trunk`: ما الـ Native VLAN على كل Trunk؟ وهل VLAN الإدارة في قائمة المسموح بها؟
3. `show ip interface brief | include Vlan`: هل واجهة الإدارة الجديدة `up/up`؟ إذا كانت `down` فتحقق من وجود منفذ واحد على الأقل نشط في هذه الـ VLAN أو Trunk يحملها.
4. `show running-config | include default-gateway`: بوابة الإدارة مضبوطة وفي الشبكة الصحيحة؟

#### نقاط مهمة للامتحان

- كل المنافذ في VLAN 1 افتراضياً، واسمها `default`.
- VLAN 1 **لا تُحذف ولا يتغير اسمها**، وكذلك الـ VLANs من 1002 إلى 1005.
- VLAN 1 هي الـ Native VLAN الافتراضية، وتستخدمها بروتوكولات CDP وVTP وDTP وPAgP.
- الممارسة الصحيحة: لا مستخدمين ولا إدارة في VLAN 1، والمنافذ الفارغة في VLAN معزولة ومطفأة.
- السويتش في الطبقة الثانية يحتاج `ip default-gateway` لكي يُدار من شبكة أخرى.

#### أسئلة مراجعة

1. ما الفرق بين الـ Default VLAN والـ Native VLAN؟
   <details><summary>الإجابة</summary>الـ Default VLAN هي التي تنتمي إليها المنافذ عند غياب أي إعداد (VLAN 1 دائماً). الـ Native VLAN هي التي تمر إطاراتها دون وسم على الـ Trunk، وقيمتها الافتراضية 1 لكنها قابلة للتغيير لكل Trunk.</details>
2. لماذا لا يُنصح بإدارة السويتش عبر `interface Vlan1`؟
   <details><summary>الإجابة</summary>لأن VLAN 1 تحتوي افتراضياً كل المنافذ وهي Native على الـ Trunk، فأي جهاز يوصل بمنفذ غير مُعد يصل إلى شبكة الإدارة، وتزيد فرص الهجمات مثل الوسم المزدوج.</details>
3. أين يُستحسن وضع المنافذ غير المستخدمة؟
   <details><summary>الإجابة</summary>في VLAN معزولة لا يوجد فيها أي جهاز ولا واجهة توجيه، مع وضع المنافذ في `shutdown`.</details>
4. ما الرسالة التي تظهر عند محاولة حذف VLAN 1؟
   <details><summary>الإجابة</summary>`%Default VLAN 1 may not be deleted.`، فهذه الـ VLAN دائمة.</details>
5. نقلت الإدارة إلى `interface Vlan99`، فصارت `up/up` لكنك لا تستطيع الوصول إليها من شبكة أخرى. ما الأمر الناقص غالباً على سويتش الطبقة الثانية؟
   <details><summary>الإجابة</summary>`ip default-gateway` بعنوان الراوتر في شبكة الإدارة، لأن السويتش لا يوجّه ويحتاج بوابة للرد على الشبكات البعيدة.</details>

#### اللابات وبنك الأسئلة

- [لاب 06-04: The Default VLAN - Inventory, Behaviour and Migration off VLAN 1](../../../ccna/06-vlans-and-trunking/labs/ccna-lab-06-04-default-vlan-migration/README.md) — المستوى الأساسي.
- [لاب 06-02: VTP Domains, Voice VLAN and a Dedicated Management VLAN](../../../ccna/06-vlans-and-trunking/labs/ccna-lab-06-02-vtp-voice-management-vlan/README.md) — المستوى المتوسط.
- [لاب 06-05: Finishing a Half-Done VLAN 1 Cutover - Audit, Fault Hunt and Runbook](../../../ccna/06-vlans-and-trunking/labs/ccna-lab-06-05-vlan1-cutover-fault-hunt/README.md) — المستوى المتقدم.
- [بنك أسئلة الموضوع 2.1.b](../../../questions/ccna-200-301-v1.1/2.1.b.yaml) — 20 سؤالاً، ويمكن حلها في [محاكي الامتحانات](../../../exam/index.html) من «اختبار موضوع».
- [وحدة CCNA 06: شبكات VLAN والـ Trunk](../../../ccna/06-vlans-and-trunking/README.md) للشرح الكامل بالإنجليزية.

<a id="topic-2.1.c"></a>
### 2.1.c — الاتصال بين شبكات VLAN (InterVLAN connectivity)

#### الشرح

كل VLAN نطاق بث مستقل، ويُعطى عادةً شبكة IP فرعية مستقلة. لذلك لا يستطيع جهاز في VLAN 10 أن يرسل إطاراً مباشرة إلى جهاز في VLAN 20، بل يرسل الحزمة إلى **البوابة الافتراضية (Default gateway)** الخاصة بشبكته، وهذه البوابة هي جهاز طبقة ثالثة يقرر التوجيه. هناك ثلاث طرق شائعة لتوفير هذه البوابة:

1. **راوتر بواجهة مستقلة لكل VLAN.** بسيطة لكنها تستهلك منفذاً على الراوتر ومنفذاً على السويتش لكل VLAN، فلا تصلح إلا لعدد صغير جداً.
2. **الراوتر على عصا (Router on a stick – ROAS).** وصلة Trunk واحدة بين السويتش والراوتر، وعلى الراوتر **واجهات فرعية (Subinterfaces)**، لكل VLAN واجهة فرعية بأمر `encapsulation dot1Q <vlan>` وعنوان IP هو بوابة تلك الشبكة. عيبها أن كل الحركة بين الـ VLANs تمر ذهاباً وإياباً على الوصلة الواحدة.
3. **سويتش طبقة ثالثة (Multilayer switch) بواجهات SVI.** لكل VLAN واجهة افتراضية `interface Vlan<n>` تحمل عنوان البوابة، مع تفعيل التوجيه بالأمر `ip routing`. التوجيه هنا يتم في عتاد السويتش بسرعة عالية، وهي الطريقة المعتادة في الشبكات المؤسسية. ويمكن أيضاً تحويل منفذ إلى **منفذ موجَّه (Routed port)** بالأمر `no switchport` لربط السويتش بالراوتر مباشرة بعنوان IP.

| الطريقة | أين البوابة | الإيجابيات | السلبيات |
|---|---|---|---|
| واجهة راوتر لكل VLAN | واجهة فعلية على الراوتر | بسيطة وواضحة | منفذ لكل VLAN، لا تتوسع |
| ROAS | واجهات فرعية على راوتر | منفذ واحد، رخيصة للفروع الصغيرة | وصلة واحدة تحمل الحركة ذهاباً وإياباً |
| سويتش طبقة ثالثة (SVI) | `interface Vlan<n>` | سرعة عالية في العتاد، تتوسع لعشرات الـ VLANs | تحتاج سويتشاً يدعم التوجيه |

لكي تكون واجهة SVI في حالة `up/up` يجب أن تتحقق شروط: أن تكون الـ VLAN موجودة في قاعدة بيانات السويتش، وأن يوجد منفذ واحد على الأقل نشط في تلك الـ VLAN (منفذ وصول أو Trunk يحملها وفي حالة Forwarding)، وألا تكون الواجهة نفسها في `shutdown`.

على الراوتر في طريقة ROAS، الواجهة الفرعية التي تخدم الـ Native VLAN تحتاج الكلمة `native` في أمر التغليف (`encapsulation dot1Q 99 native`) حتى تقبل الإطارات غير الموسومة، أو يوضع عنوانها على الواجهة الرئيسية نفسها.

#### مثال عملي

**ROAS على الراوتر R1** مع VLAN 10 (`192.168.10.0/24`) وVLAN 20 (`192.168.20.0/24`):

```text
R1(config)# interface GigabitEthernet0/0/1
R1(config-if)# no shutdown
R1(config-if)# interface GigabitEthernet0/0/1.10
R1(config-subif)# encapsulation dot1Q 10
R1(config-subif)# ip address 192.168.10.1 255.255.255.0
R1(config-subif)# interface GigabitEthernet0/0/1.20
R1(config-subif)# encapsulation dot1Q 20
R1(config-subif)# ip address 192.168.20.1 255.255.255.0
R1(config-subif)# end
R1# show ip route connected
C        192.168.10.0/24 is directly connected, GigabitEthernet0/0/1.10
C        192.168.20.0/24 is directly connected, GigabitEthernet0/0/1.20
```

ويجب أن يكون منفذ السويتش المقابل Trunk يسمح بـ VLAN 10 و20.

**الطريقة نفسها على سويتش طبقة ثالثة DSW1:**

```text
DSW1(config)# ip routing
DSW1(config)# interface Vlan10
DSW1(config-if)# ip address 192.168.10.1 255.255.255.0
DSW1(config-if)# no shutdown
DSW1(config-if)# interface Vlan20
DSW1(config-if)# ip address 192.168.20.1 255.255.255.0
DSW1(config-if)# no shutdown
DSW1(config-if)# end
DSW1# show ip interface brief | include Vlan
Vlan10                 192.168.10.1    YES manual up                    up
Vlan20                 192.168.20.1    YES manual up                    up
```

**مسار الحزمة:** الحاسوب `192.168.10.25` يريد `192.168.20.40`. يرى أن الوجهة خارج شبكته، فيرسل طلب ARP عن بوابته `192.168.10.1`، ثم يرسل الإطار إلى عنوان MAC الخاص بالـ SVI. يزيل السويتش ترويسة الطبقة الثانية، ويبحث في جدول التوجيه فيجد `192.168.20.0/24` متصلة على Vlan20، فيحل عنوان MAC للوجهة بـ ARP في VLAN 20، ويبني إطاراً جديداً ويرسله، مع إنقاص قيمة TTL بواحد.

#### الأخطاء الشائعة

- **نسيان `ip routing`** على سويتش الطبقة الثالثة: الواجهات `up` لكن لا توجيه بين الشبكات.
- **رقم خطأ في `encapsulation dot1Q`** على الواجهة الفرعية، فتصل الإطارات الموسومة بـ VLAN 20 إلى واجهة تنتظر 30.
- **منفذ السويتش نحو الراوتر في وضع Access** بدلاً من Trunk، فلا تصل إلا VLAN واحدة.
- **بوابة خاطئة على الأجهزة** أو قناع مختلف، فيرسل الجهاز ARP مباشرة عن جهاز في شبكة أخرى.
- **SVI في حالة `down`** لأن الـ VLAN غير موجودة أو لا يوجد فيها منفذ نشط.

#### استكشاف الأعطال

1. من الجهاز: هل يصل `ping` إلى بوابته؟ إذا لم يصل فالمشكلة في الطبقة الثانية (VLAN أو Trunk) أو في العنوان.
2. على الراوتر: `show ip interface brief` و`show vlans` (يعرض الواجهات الفرعية وأرقام الـ VLAN المرتبطة بها).
3. على السويتش: `show interfaces trunk` للتأكد من أن الـ VLANs مسموح بها ونشطة على الوصلة نحو الراوتر.
4. على سويتش الطبقة الثالثة: `show ip route` يجب أن يعرض كل الشبكات كـ `C`، و`show running-config | include ip routing`.
5. اختبر من البوابة نفسها: `ping 192.168.20.40 source Vlan10` يفصل بين مشكلة التوجيه ومشكلة الجهاز.

#### نقاط مهمة للامتحان

- الأجهزة في VLANs مختلفة تحتاج **جهاز طبقة ثالثة**، وكل VLAN شبكة IP فرعية مستقلة.
- في ROAS: `encapsulation dot1Q <vlan>` على كل واجهة فرعية، والكلمة `native` لواجهة الـ Native VLAN.
- على سويتش الطبقة الثالثة: `ip routing` ثم واجهات SVI، و`no switchport` لتحويل منفذ إلى منفذ موجَّه.
- SVI تكون `up/up` فقط إذا وُجدت الـ VLAN ووُجد فيها منفذ نشط في حالة Forwarding ولم تكن مطفأة.
- `show vlans` على الراوتر و`show interfaces trunk` على السويتش أهم أداتي تحقق في ROAS.

#### أسئلة مراجعة

1. ما الأمر الذي يربط واجهة فرعية على الراوتر بـ VLAN 30؟
   <details><summary>الإجابة</summary>`encapsulation dot1Q 30` داخل الواجهة الفرعية، ثم يُضاف عنوان IP لها.</details>
2. واجهة `Vlan40` على سويتش طبقة ثالثة حالتها `up/down`. اذكر سببين محتملين.
   <details><summary>الإجابة</summary>الـ VLAN 40 غير موجودة في قاعدة البيانات، أو لا يوجد منفذ وصول نشط فيها ولا Trunk يحملها في حالة Forwarding.</details>
3. لماذا يُفضَّل سويتش الطبقة الثالثة على ROAS في شبكة كبيرة؟
   <details><summary>الإجابة</summary>لأن التوجيه يتم في عتاد السويتش دون المرور بوصلة واحدة ذهاباً وإياباً، فتزول عنق الزجاجة على الـ Trunk نحو الراوتر.</details>
4. ما وظيفة الأمر `no switchport` على سويتش طبقة ثالثة؟
   <details><summary>الإجابة</summary>يحول المنفذ من منفذ طبقة ثانية إلى منفذ موجَّه (Routed port) يقبل عنوان IP مباشرة، مثل واجهة الراوتر.</details>
5. في ROAS، الحاسوب يصل إلى بوابته `192.168.10.1` لكنه لا يصل إلى `192.168.20.1`. ما الفحص الأول؟
   <details><summary>الإجابة</summary>تأكد من وجود الواجهة الفرعية `.20` وأنها `up` وأن تغليفها `dot1Q 20`، ثم من أن VLAN 20 مسموح بها على الـ Trunk بين السويتش والراوتر.</details>

#### اللابات وبنك الأسئلة

- [لاب 07-01: Router-on-a-Stick Inter-VLAN Routing](../../../ccna/07-inter-vlan-routing/labs/ccna-lab-07-01-router-on-a-stick/README.md) — المستوى الأساسي.
- [لاب 07-02: Inter-VLAN Routing on a Multilayer Switch with SVIs and a Routed Uplink](../../../ccna/07-inter-vlan-routing/labs/ccna-lab-07-02-multilayer-switch-svi/README.md) — المستوى المتوسط.
- [لاب 07-03: Inter-VLAN Routing Fault Hunt - ROAS, SVIs and DHCP Relay](../../../ccna/07-inter-vlan-routing/labs/ccna-lab-07-03-inter-vlan-fault-hunt/README.md) — المستوى المتقدم.
- [بنك أسئلة الموضوع 2.1.c](../../../questions/ccna-200-301-v1.1/2.1.c.yaml) — 20 سؤالاً، ويمكن حلها في [محاكي الامتحانات](../../../exam/index.html) من «اختبار موضوع».
- [وحدة CCNA 07: التوجيه بين شبكات VLAN](../../../ccna/07-inter-vlan-routing/README.md) للشرح الكامل بالإنجليزية.

<a id="topic-2.2.a"></a>
### 2.2.a — منافذ الـ Trunk (Trunk ports)

#### الشرح

حين تمتد VLAN واحدة على أكثر من سويتش، نحتاج وصلة تحمل حركة عدة VLANs في الوقت نفسه. هذه هي **وصلة الـ Trunk**: منفذ يرسل الإطارات وعليها وسم يحدد الـ VLAN التي ينتمي إليها كل إطار، فيعرف السويتش المستقبل أين يضعه. تُستخدم الـ Trunk بين السويتشات، وبين السويتش والراوتر في ROAS، ونحو نقاط الوصول اللاسلكية في بعض الأوضاع، ونحو الخوادم الافتراضية (Hypervisors).

**أوضاع المنفذ وبروتوكول DTP.** بروتوكول **التفاوض الديناميكي على الـ Trunk (Dynamic Trunking Protocol – DTP)** خاص بـ Cisco، ويسمح لطرفي الوصلة بالاتفاق على أن تكون Trunk أو Access:

| وضع المنفذ | السلوك |
|---|---|
| `switchport mode trunk` | Trunk دائماً، ويرسل رسائل DTP |
| `switchport mode dynamic desirable` | يطلب التحول إلى Trunk بنشاط |
| `switchport mode dynamic auto` | يقبل Trunk إذا طلبه الطرف الآخر فقط |
| `switchport mode access` | Access دائماً |
| `switchport nonegotiate` | يوقف رسائل DTP (مع trunk أو access) |

النتيجة المهمة للامتحان: `auto` مع `auto` يعطي **Access**، لأن لا أحد يطلب. أما `desirable` مع `auto` أو مع `desirable` أو مع `trunk` فيعطي Trunk. وأفضل الممارسات تثبيت الوضع يدوياً (`trunk` أو `access`) وإيقاف DTP بالأمر `switchport nonegotiate` على وصلات الـ Trunk.

**قائمة الـ VLANs المسموح بها (Allowed VLAN list).** افتراضياً يحمل الـ Trunk كل الـ VLANs من 1 إلى 4094. يمكن تقييده بالأمر `switchport trunk allowed vlan 10,20,99`. والخطر الكبير هنا أن هذا الأمر **يستبدل** القائمة كاملة، فإذا أردت إضافة VLAN جديدة فاستخدم الكلمة `add`، وإلا حذفت كل ما كان مسموحاً.

على السويتشات القديمة التي تدعم ISL و802.1Q معاً يجب اختيار التغليف أولاً بالأمر `switchport trunk encapsulation dot1q` قبل `switchport mode trunk`. أما سويتشات Catalyst الحديثة فلا تدعم إلا 802.1Q ولا تحتاج هذا الأمر.

#### مثال عملي

وصلة Trunk بين SW1 وSW2 على `Gi1/0/24`، تحمل VLANs 10 و20 و110، والـ Native VLAN هي 99:

```text
SW1(config)# interface GigabitEthernet1/0/24
SW1(config-if)# switchport mode trunk
SW1(config-if)# switchport nonegotiate
SW1(config-if)# switchport trunk native vlan 99
SW1(config-if)# switchport trunk allowed vlan 10,20,99,110
SW1(config-if)# end
SW1# show interfaces trunk

Port        Mode             Encapsulation  Status        Native vlan
Gi1/0/24    on               802.1q         trunking      99

Port        Vlans allowed on trunk
Gi1/0/24    10,20,99,110

Port        Vlans allowed and active in management domain
Gi1/0/24    10,20,99,110

Port        Vlans in spanning tree forwarding state and not pruned
Gi1/0/24    10,20,99,110
```

المخرجات تمثيلية. اقرأ الجداول الأربعة بالترتيب: الأول يؤكد أن المنفذ `trunking`. الثاني يعرض القائمة المسموح بها. الثالث يحذف منها كل VLAN غير موجودة على هذا السويتش. الرابع يحذف ما حجبه STP. إذا ظهرت VLAN في الثاني واختفت من الثالث، فهي غير مُنشأة على السويتش.

لإضافة VLAN 30 لاحقاً بشكل صحيح:

```text
SW1(config-if)# switchport trunk allowed vlan add 30
```

#### الأخطاء الشائعة

- **كتابة `switchport trunk allowed vlan 30` بدون `add`**، فتصبح VLAN 30 وحدها مسموحة وتنقطع كل الـ VLANs الأخرى.
- **ترك الطرفين في `dynamic auto`**، فلا تتكوّن الـ Trunk أبداً.
- **Trunk في طرف وAccess في الطرف الآخر**، فتصل الإطارات الموسومة إلى منفذ لا يفهمها.
- **عدم تطابق الـ Native VLAN** بين الطرفين (الموضوع 2.2.c).
- **نسيان إنشاء الـ VLAN على السويتش الوسيط**، فهي مسموح بها على الـ Trunk لكنها غير نشطة ولا تمر.

#### استكشاف الأعطال

1. `show interfaces trunk` على الطرفين: هل يظهر المنفذ أصلاً؟ إذا لم يظهر فهو ليس Trunk.
2. `show interfaces <if> switchport`: قارن الوضع الإداري بالوضع التشغيلي، وابحث عن `Negotiation of Trunking`.
3. قارن قائمة المسموح بها في الطرفين، ثم الجدول الثالث للتأكد من أن كل VLAN موجودة.
4. `show vlan brief` على كل سويتش في المسار، بما فيها السويتشات الوسيطة.
5. انتبه لرسائل CDP عن عدم تطابق الـ Native VLAN في السجل (`show logging`).

#### نقاط مهمة للامتحان

- `auto` + `auto` = **Access**. أما `desirable` مع `auto` أو `desirable` أو `trunk` فيعطي Trunk.
- DTP خاص بـ Cisco، ويوقفه `switchport nonegotiate` أو `switchport mode access`.
- `switchport trunk allowed vlan <list>` **يستبدل** القائمة، و`add` و`remove` يعدلانها.
- الجداول الأربعة في `show interfaces trunk`: الحالة، المسموح بها، المسموح بها والنشطة، ثم ما يمرره STP.
- على السويتشات التي تدعم ISL يلزم `switchport trunk encapsulation dot1q` قبل `switchport mode trunk`.

#### أسئلة مراجعة

1. ما نتيجة وصل منفذ `dynamic auto` بمنفذ `dynamic desirable`؟
   <details><summary>الإجابة</summary>Trunk، لأن الطرف `desirable` يطلب والطرف `auto` يقبل.</details>
2. قائمة الـ Trunk الحالية 10,20. ما الأمر الذي يضيف VLAN 50 دون حذف الموجود؟
   <details><summary>الإجابة</summary>`switchport trunk allowed vlan add 50`.</details>
3. ظهرت VLAN 70 في سطر «Vlans allowed on trunk» ولم تظهر في «allowed and active». ما التفسير الأرجح؟
   <details><summary>الإجابة</summary>أن VLAN 70 غير موجودة في قاعدة بيانات الـ VLAN على هذا السويتش، أو أنها في حالة إيقاف.</details>
4. منفذ في `dynamic auto` موصول بمنفذ في `switchport mode access`. ما النتيجة؟
   <details><summary>الإجابة</summary>Access، لأن الطرف الثاني ثابت على الوصول ولا يطلب Trunk.</details>
5. لماذا يُنصح بالأمر `switchport nonegotiate` على الـ Trunk الثابت؟
   <details><summary>الإجابة</summary>لأنه يوقف إرسال رسائل DTP التي لا حاجة لها، فلا يستطيع جهاز موصول أن يتفاوض معها، ويصبح سلوك المنفذ متوقعاً تماماً.</details>

#### اللابات وبنك الأسئلة

- [لاب 06-01: VLANs, Access Ports and 802.1Q Trunking](../../../ccna/06-vlans-and-trunking/labs/ccna-lab-06-01-vlans-trunking/README.md) — المستوى الأساسي.
- [لاب 07-01: Router-on-a-Stick Inter-VLAN Routing](../../../ccna/07-inter-vlan-routing/labs/ccna-lab-07-01-router-on-a-stick/README.md) — المستوى الأساسي.
- [لاب 06-02: VTP Domains, Voice VLAN and a Dedicated Management VLAN](../../../ccna/06-vlans-and-trunking/labs/ccna-lab-06-02-vtp-voice-management-vlan/README.md) — المستوى المتوسط.
- [لاب 08-02: LACP, PAgP and Static EtherChannel (Layer 2 and Layer 3)](../../../ccna/08-stp-and-etherchannel/labs/ccna-lab-08-02-lacp-etherchannel/README.md) — المستوى المتوسط.
- [لاب 06-03: Multi-Switch VLAN and Trunk Fault Hunt](../../../ccna/06-vlans-and-trunking/labs/ccna-lab-06-03-multi-switch-vlan-fault-hunt/README.md) — المستوى المتقدم.
- [لاب 06-05: Finishing a Half-Done VLAN 1 Cutover - Audit, Fault Hunt and Runbook](../../../ccna/06-vlans-and-trunking/labs/ccna-lab-06-05-vlan1-cutover-fault-hunt/README.md) — المستوى المتقدم.
- [لاب 07-03: Inter-VLAN Routing Fault Hunt - ROAS, SVIs and DHCP Relay](../../../ccna/07-inter-vlan-routing/labs/ccna-lab-07-03-inter-vlan-fault-hunt/README.md) — المستوى المتقدم.
- [لاب 16-01: Structured multi-fault troubleshooting across Layers 1 to 4](../../../ccna/16-network-troubleshooting/labs/ccna-lab-16-01-multi-fault-troubleshooting/README.md) — المستوى المتقدم.
- [بنك أسئلة الموضوع 2.2.a](../../../questions/ccna-200-301-v1.1/2.2.a.yaml) — 20 سؤالاً، ويمكن حلها في [محاكي الامتحانات](../../../exam/index.html) من «اختبار موضوع».
- [وحدة CCNA 06: شبكات VLAN والـ Trunk](../../../ccna/06-vlans-and-trunking/README.md) للشرح الكامل بالإنجليزية.

<a id="topic-2.2.b"></a>
### 2.2.b — معيار الوسم 802.1Q (802.1Q)

#### الشرح

**IEEE 802.1Q** هو المعيار المفتوح لوسم الإطارات على وصلات الـ Trunk، وقد حل محل بروتوكول ISL الخاص بـ Cisco الذي لم يعد مدعوماً في الأجهزة الحديثة. فكرته بسيطة: يُدرج السويتش **4 بايت** داخل إطار الإيثرنت، بعد عنوان MAC المصدر مباشرة وقبل حقل النوع (EtherType). وبما أن محتوى الإطار تغير، يعيد السويتش حساب **حقل التحقق (FCS)** في آخر الإطار.

تتكون البايتات الأربعة من حقلين بطول 16 بتاً لكل منهما:

| الحقل | الطول | المعنى |
|---|---|---|
| TPID (Tag Protocol Identifier) | 16 بت | قيمته دائماً `0x8100`، ويخبر المستقبل أن ما يليه وسم وليس EtherType عادياً |
| PCP (Priority Code Point) | 3 بت | أولوية الطبقة الثانية، وتُعرف أيضاً بـ CoS، من 0 إلى 7 |
| DEI (Drop Eligible Indicator) | 1 بت | يشير إلى أن الإطار مرشح للإسقاط أولاً عند الازدحام |
| VID (VLAN Identifier) | 12 بت | رقم الـ VLAN |

الحقول الثلاثة الأخيرة معاً تسمى **TCI (Tag Control Information)**.

بما أن رقم الـ VLAN مكتوب في 12 بتاً، فعدد القيم الممكنة 2¹² = 4096، لكن القيمتين 0 و4095 محجوزتان، فيبقى **4094 VLAN** قابلة للاستخدام (من 1 إلى 4094). وبسبب البايتات الأربعة يرتفع الحد الأقصى لإطار الإيثرنت من 1518 بايتاً إلى **1522 بايتاً**، دون أن يتغير الحد الأقصى للحمولة (MTU 1500).

نقطة مهمة: الوسم موجود **على السلك بين أجهزة الـ Trunk فقط**. السويتش يضيفه عند إرسال الإطار من منفذ Trunk، ويزيله عند إرساله من منفذ Access. ولا يُضاف وسم لإطارات الـ Native VLAN (الموضوع 2.2.c).

#### مثال عملي

**حساب قيمة الوسم** لإطار صوتي في VLAN 20 بأولوية CoS 5:

- PCP = 5، أي بالثنائي `101`.
- DEI = 0.
- VID = 20، أي بالثنائي `0000 0001 0100`.
- TCI بالثنائي = `101 0 000000010100` = `1010 0000 0001 0100` = `0xA014`.

إذن البايتات الأربعة المضافة على السلك هي `81 00 A0 14`.

**تتبع إطار عبر سويتشين:** الحاسوب PC-A في VLAN 20 على SW1 يرسل إلى PC-B في VLAN 20 على SW2.

1. يخرج الإطار من PC-A دون وسم، ويدخل `Gi1/0/6` وهو منفذ Access في VLAN 20.
2. يتعلم SW1 عنوان MAC المصدر في VLAN 20، ولا يجد الوجهة إلا خلف الـ Trunk `Gi1/0/24`.
3. يضيف SW1 الوسم `81 00 00 14` (أولوية 0 وVLAN 20) ويعيد حساب FCS ويرسل الإطار.
4. يقرأ SW2 الوسم، فيعرف أن الإطار يخص VLAN 20، ويبحث في جدول MAC الخاص بها.
5. يزيل SW2 الوسم ويعيد حساب FCS ويرسل الإطار من منفذ PC-B.

للتحقق من الطريقة التي يتعامل بها منفذ مع الوسم:

```text
SW1# show interfaces GigabitEthernet1/0/24 switchport | include Encapsulation|Native
Administrative Trunking Encapsulation: dot1q
Operational Trunking Encapsulation: dot1q
Trunking Native Mode VLAN: 99 (NATIVE)
```

#### الأخطاء الشائعة

- **الظن أن 802.1Q «يغلف» الإطار بترويسة كاملة جديدة.** هذا سلوك ISL القديم. 802.1Q يُدرج 4 بايت فقط داخل الإطار.
- **الخلط بين CoS في وسم 802.1Q وDSCP في ترويسة IP.** الأول يضيع عند إزالة الوسم، والثاني يبقى مع الحزمة عبر الراوترات.
- **نسيان أن الحد الأقصى لرقم الـ VLAN 4094 وليس 4096.**
- **إرسال إطارات موسومة إلى جهاز لا يفهم 802.1Q**، مثل حاسوب على منفذ Trunk بالخطأ.

#### استكشاف الأعطال

1. `show interfaces <if> switchport`: التغليف التشغيلي يجب أن يكون `dot1q` على وصلات الـ Trunk.
2. على السويتشات القديمة، إذا رفض `switchport mode trunk` بسبب التغليف `Auto`، فأضف `switchport trunk encapsulation dot1q` أولاً.
3. إذا كانت الإطارات الكبيرة تسقط بين جهازين من شركات مختلفة، فتحقق من دعم الطرفين لحجم 1522 بايتاً (Baby giant).
4. التقاط الحزم على منفذ Trunk بأداة مثل Wireshark يظهر حقل `802.1Q Virtual LAN` وقيم PRI وID، وهذا أفضل دليل على ما يحدث فعلاً.

#### نقاط مهمة للامتحان

- الوسم **4 بايت**: TPID بقيمة `0x8100` ثم TCI (PCP 3 بت، DEI 1 بت، VID 12 بت).
- يُدرج بعد عنوان MAC المصدر، ويعاد حساب FCS.
- الـ VLANs القابلة للاستخدام **4094**، والقيمتان 0 و4095 محجوزتان.
- الحد الأقصى للإطار الموسوم 1522 بايتاً، والـ MTU يبقى 1500.
- الـ Native VLAN لا توسم افتراضياً، وISL قديم وخاص بـ Cisco ولم يعد مدعوماً.

#### أسئلة مراجعة

1. كم بايتاً يضيف وسم 802.1Q إلى الإطار، وأين يُدرج؟
   <details><summary>الإجابة</summary>4 بايت، بعد عنوان MAC المصدر وقبل حقل EtherType.</details>
2. احسب قيمة TCI لإطار في VLAN 100 بأولوية CoS 3.
   <details><summary>الإجابة</summary>(3 × 8192) + 100 = 24676، أي `0x6064`.</details>
3. لماذا يبلغ عدد الـ VLANs القابلة للاستخدام 4094 وليس 4096؟
   <details><summary>الإجابة</summary>لأن حقل VID طوله 12 بتاً يعطي 4096 قيمة، والقيمتان 0 و4095 محجوزتان.</details>
4. ما الحقل في وسم 802.1Q الذي يحمل أولوية الطبقة الثانية، وكم قيمة يمكن أن يأخذ؟
   <details><summary>الإجابة</summary>حقل PCP (ويسمى CoS)، طوله 3 بتات فيأخذ 8 قيم من 0 إلى 7.</details>
5. إطار يخرج من منفذ Access نحو حاسوب. هل يحمل وسم 802.1Q؟
   <details><summary>الإجابة</summary>لا. السويتش يزيل الوسم قبل الإرسال من منفذ Access، والوسم يبقى فقط على وصلات الـ Trunk.</details>

#### اللابات وبنك الأسئلة

- [لاب 06-01: VLANs, Access Ports and 802.1Q Trunking](../../../ccna/06-vlans-and-trunking/labs/ccna-lab-06-01-vlans-trunking/README.md) — المستوى الأساسي.
- [لاب 07-01: Router-on-a-Stick Inter-VLAN Routing](../../../ccna/07-inter-vlan-routing/labs/ccna-lab-07-01-router-on-a-stick/README.md) — المستوى الأساسي.
- [لاب 06-02: VTP Domains, Voice VLAN and a Dedicated Management VLAN](../../../ccna/06-vlans-and-trunking/labs/ccna-lab-06-02-vtp-voice-management-vlan/README.md) — المستوى المتوسط.
- [لاب 06-03: Multi-Switch VLAN and Trunk Fault Hunt](../../../ccna/06-vlans-and-trunking/labs/ccna-lab-06-03-multi-switch-vlan-fault-hunt/README.md) — المستوى المتقدم.
- [لاب 07-03: Inter-VLAN Routing Fault Hunt - ROAS, SVIs and DHCP Relay](../../../ccna/07-inter-vlan-routing/labs/ccna-lab-07-03-inter-vlan-fault-hunt/README.md) — المستوى المتقدم.
- [بنك أسئلة الموضوع 2.2.b](../../../questions/ccna-200-301-v1.1/2.2.b.yaml) — 20 سؤالاً، ويمكن حلها في [محاكي الامتحانات](../../../exam/index.html) من «اختبار موضوع».
- [وحدة CCNA 06: شبكات VLAN والـ Trunk](../../../ccna/06-vlans-and-trunking/README.md) للشرح الكامل بالإنجليزية.

<a id="topic-2.2.c"></a>
### 2.2.c — الشبكة الأصلية على الـ Trunk (Native VLAN)

#### الشرح

**الـ Native VLAN** هي الـ VLAN الوحيدة على وصلة 802.1Q Trunk التي تمر إطاراتها **دون وسم**. وظيفتها الأصلية تاريخية: أن تتوافق الـ Trunk مع أجهزة قديمة لا تفهم الوسم. والقاعدة على جانب الاستقبال: أي إطار يصل إلى منفذ Trunk بلا وسم يُعامَل على أنه في الـ Native VLAN المضبوطة على ذلك المنفذ.

القيمة الافتراضية هي VLAN 1، وتُغيَّر لكل منفذ Trunk بالأمر `switchport trunk native vlan <id>`. ولأن الـ Native VLAN خاصية محلية لكل طرف، فيجب أن **تتطابق في الطرفين**. إذا اختلفت، فالإطار الذي يرسله SW1 دون وسم من VLAN 99 يستقبله SW2 على أنه في VLAN 1، فتندمج الشبكتان دون أن يلاحظ أحد، وهذا يسمى «تسرب الـ VLAN» (VLAN leaking).

كيف تكتشف الأجهزة عدم التطابق؟

- **CDP** يحمل رقم الـ Native VLAN، فيسجل السويتش رسالة `%CDP-4-NATIVE_VLAN_MISMATCH`.
- **Rapid PVST+** يرسل وحدات BPDU تحمل رقم الـ VLAN، فإذا وصلت BPDU على VLAN غير متوقعة يضع المنفذ في حالة عدم اتساق (`*PVID_Inc`) ويحجب الـ VLANs المتأثرة حمايةً من الحلقات.

| العرض | أين تراه | المعنى |
|---|---|---|
| رسالة `%CDP-4-NATIVE_VLAN_MISMATCH` | السجل `show logging` | CDP لاحظ رقمين مختلفين في الطرفين |
| حالة `*PVID_Inc` على المنفذ | `show spanning-tree` | STP حجب الـ VLANs المتأثرة احتياطاً |
| أجهزة تحصل على عناوين من شبكة غير شبكتها | الأجهزة الطرفية وخادم DHCP | حركة غير موسومة تسربت بين VLANين |
| عمود Native vlan مختلف | `show interfaces trunk` في الطرفين | الدليل المباشر على الخطأ |

**الجانب الأمني.** هجوم **الوسم المزدوج (Double tagging)** يستغل الـ Native VLAN: يرسل المهاجم المتصل بمنفذ في الـ Native VLAN إطاراً عليه وسمان، الخارجي برقم الـ Native والداخلي برقم الـ VLAN الهدف. يزيل السويتش الأول الوسم الخارجي لأنه Native ويرسل الإطار على الـ Trunk، فيقرأ السويتش الثاني الوسم الداخلي ويوصل الإطار إلى الـ VLAN الهدف. الهجوم في اتجاه واحد فقط، لكن الحماية منه سهلة:

1. اجعل الـ Native VLAN رقماً غير مستخدم لا يحتوي أي منفذ مستخدم.
2. أو اطلب من السويتش وسم الـ Native أيضاً بالأمر العام `vlan dot1q tag native`، على أن يُطبَّق في الطرفين.

ملاحظة عن الراوتر: في ROAS، الواجهة الفرعية للـ Native VLAN تُكتب `encapsulation dot1Q 99 native`، وإلا فلن تستقبل الإطارات غير الموسومة.

#### مثال عملي

SW1 ضُبط على Native VLAN 99، وSW2 بقي على القيمة الافتراضية 1. ماذا نرى؟ (مخرجات تمثيلية)

```text
SW1#
%CDP-4-NATIVE_VLAN_MISMATCH: Native VLAN mismatch discovered on GigabitEthernet1/0/24 (99), with SW2 GigabitEthernet1/0/24 (1).

SW1# show interfaces trunk | begin Native
Port        Mode             Encapsulation  Status        Native vlan
Gi1/0/24    on               802.1q         trunking      99

SW2# show interfaces trunk | begin Native
Port        Mode             Encapsulation  Status        Native vlan
Gi1/0/24    on               802.1q         trunking      1

SW1# show spanning-tree vlan 99 | begin Interface
Interface           Role Sts Cost      Prio.Nbr Type
------------------- ---- --- --------- -------- --------------------------------
Gi1/0/24            Desg BKN*4         128.24   P2p *PVID_Inc
```

الحل في الطرف الذي خالف التصميم:

```text
SW2(config)# interface GigabitEthernet1/0/24
SW2(config-if)# switchport trunk native vlan 99
```

بعد التصحيح تختفي رسائل CDP، ويعود المنفذ إلى `FWD` في `show spanning-tree`.

#### الأخطاء الشائعة

- **تغيير الـ Native VLAN في طرف واحد** أثناء صيانة عن بعد، فتنقطع الإدارة إن كانت تمر في إحدى الـ VLANs المتأثرة.
- **استخدام الـ Native VLAN لحركة المستخدمين** أو للإدارة، فتصبح هدفاً سهلاً للوسم المزدوج.
- **إيقاف CDP على الـ Trunk** ثم الاستغراب من عدم ظهور أي تحذير عند عدم التطابق.
- **تفعيل `vlan dot1q tag native` في طرف واحد**، فيستقبل الطرف الآخر إطارات موسومة برقم يعتبره Native.
- **نسيان الكلمة `native` على الواجهة الفرعية للراوتر.**

#### استكشاف الأعطال

1. `show interfaces trunk` في الطرفين، وقارن عمود Native vlan.
2. `show logging | include NATIVE` للبحث عن رسائل CDP.
3. `show spanning-tree inconsistentports` أو `show spanning-tree vlan <n>` للبحث عن `PVID_Inc`.
4. `show cdp neighbors <if> detail` يعرض الـ Native VLAN التي يعلنها الجار.
5. بعد التصحيح، تحقق أن الأجهزة في الـ VLAN المتأثرة تحصل على عناوينها الصحيحة، لأن التسرب ربما وزّع عناوين DHCP من شبكة خاطئة.

#### نقاط مهمة للامتحان

- الـ Native VLAN هي الوحيدة التي تمر **دون وسم** على 802.1Q Trunk، وقيمتها الافتراضية 1.
- تُضبط لكل منفذ بالأمر `switchport trunk native vlan <id>`، ويجب أن تتطابق في الطرفين.
- عدم التطابق يكتشفه CDP برسالة `NATIVE_VLAN_MISMATCH`، ويحجب STP المنفذ بحالة `PVID_Inc`.
- الحماية من الوسم المزدوج: Native VLAN غير مستخدمة، أو `vlan dot1q tag native`.
- على الراوتر: `encapsulation dot1Q <id> native` للواجهة الفرعية التي تخدم الـ Native VLAN.

#### أسئلة مراجعة

1. إطار وصل دون وسم إلى منفذ Trunk ضُبطت عليه Native VLAN 77. إلى أي VLAN ينتمي؟
   <details><summary>الإجابة</summary>إلى VLAN 77، لأن الإطار غير الموسوم يُنسب إلى الـ Native VLAN المحلية للمنفذ.</details>
2. اذكر طريقتين لاكتشاف عدم تطابق الـ Native VLAN.
   <details><summary>الإجابة</summary>رسالة CDP `NATIVE_VLAN_MISMATCH` في السجل، وحالة `PVID_Inc` في مخرجات Spanning Tree، إضافة إلى مقارنة `show interfaces trunk` في الطرفين.</details>
3. كيف تحمي الشبكة من هجوم الوسم المزدوج؟
   <details><summary>الإجابة</summary>بجعل الـ Native VLAN رقماً غير مستخدم لا يحتوي منافذ مستخدمين، أو بوسم الـ Native VLAN بالأمر `vlan dot1q tag native` في الطرفين.</details>
4. لماذا لا يستطيع هجوم الوسم المزدوج أن يعطي المهاجم اتصالاً في الاتجاهين؟
   <details><summary>الإجابة</summary>لأن الرد من الجهاز الهدف يخرج موسوماً بشكل طبيعي في VLAN الهدف ولا يحمل وسماً مزدوجاً يعيده إلى المهاجم، فالهجوم يعمل في اتجاه واحد فقط.</details>
5. فعّلت `vlan dot1q tag native` على SW1 فقط. ما أثر ذلك على وصلة الـ Trunk مع SW2؟
   <details><summary>الإجابة</summary>يرسل SW1 إطارات الـ Native موسومة، ويرسل SW2 إطاراتها دون وسم، فيتعطل تبادل حركة الـ Native بين الطرفين. يجب تطبيق الأمر في الطرفين.</details>

#### اللابات وبنك الأسئلة

- [لاب 06-01: VLANs, Access Ports and 802.1Q Trunking](../../../ccna/06-vlans-and-trunking/labs/ccna-lab-06-01-vlans-trunking/README.md) — المستوى الأساسي.
- [لاب 06-04: The Default VLAN - Inventory, Behaviour and Migration off VLAN 1](../../../ccna/06-vlans-and-trunking/labs/ccna-lab-06-04-default-vlan-migration/README.md) — المستوى الأساسي.
- [لاب 07-01: Router-on-a-Stick Inter-VLAN Routing](../../../ccna/07-inter-vlan-routing/labs/ccna-lab-07-01-router-on-a-stick/README.md) — المستوى الأساسي.
- [لاب 06-02: VTP Domains, Voice VLAN and a Dedicated Management VLAN](../../../ccna/06-vlans-and-trunking/labs/ccna-lab-06-02-vtp-voice-management-vlan/README.md) — المستوى المتوسط.
- [لاب 06-03: Multi-Switch VLAN and Trunk Fault Hunt](../../../ccna/06-vlans-and-trunking/labs/ccna-lab-06-03-multi-switch-vlan-fault-hunt/README.md) — المستوى المتقدم.
- [لاب 06-05: Finishing a Half-Done VLAN 1 Cutover - Audit, Fault Hunt and Runbook](../../../ccna/06-vlans-and-trunking/labs/ccna-lab-06-05-vlan1-cutover-fault-hunt/README.md) — المستوى المتقدم.
- [لاب 11-03: Wireless Troubleshooting - AP Join, VLAN Mapping, RADIUS/802.1X and Guest Isolation Faults](../../../ccna/11-wireless-networking/labs/ccna-lab-11-03-wireless-troubleshooting/README.md) — المستوى المتقدم.
- [بنك أسئلة الموضوع 2.2.c](../../../questions/ccna-200-301-v1.1/2.2.c.yaml) — 20 سؤالاً، ويمكن حلها في [محاكي الامتحانات](../../../exam/index.html) من «اختبار موضوع».
- [وحدة CCNA 06: شبكات VLAN والـ Trunk](../../../ccna/06-vlans-and-trunking/README.md) للشرح الكامل بالإنجليزية.
