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
| النطاق الممتد | 1006 – 4094 | لا ينشرها VTPv1/v2، وتشترط أجهزة كثيرة الوضع الشفاف (Transparent) أو VTPv3 لإنشائها |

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
- `switchport mode access` يمنع التفاوض على الـ Trunk، ويظهر ذلك في `Negotiation of Trunking: Off`.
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

المخرجات تمثيلية مختصرة (حُذفت منها أسطر المسارات المحلية `L` لعناوين الواجهات). ويجب أن يكون منفذ السويتش المقابل Trunk يسمح بـ VLAN 10 و20.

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
| `switchport mode access` | Access دائماً، ولا يتحول إلى Trunk مهما طلب الطرف الآخر |
| `switchport nonegotiate` | يوقف إرسال رسائل DTP كلياً (يُستخدم مع trunk أو access) |

النتيجة المهمة للامتحان: `auto` مع `auto` يعطي **Access**، لأن لا أحد يطلب. أما `desirable` مع `auto` أو مع `desirable` أو مع `trunk` فيعطي Trunk. الجدول الكامل لنتائج الوصل بين الأوضاع:

| الطرف الأول \ الطرف الثاني | `trunk` | `dynamic desirable` | `dynamic auto` | `access` |
|---|---|---|---|---|
| `trunk` | Trunk | Trunk | Trunk | عدم تطابق: اتصال محدود، لا تستخدمه |
| `dynamic desirable` | Trunk | Trunk | Trunk | Access |
| `dynamic auto` | Trunk | Trunk | Access | Access |
| `access` | عدم تطابق: اتصال محدود، لا تستخدمه | Access | Access | Access |

انتبه: إذا كان طرف `trunk` مع `switchport nonegotiate` فإنه لا يرسل رسائل DTP، فيبقى الطرف المقابل في `dynamic auto` أو `dynamic desirable` منفذ Access، ويحدث عدم تطابق. لذلك يُستخدم `nonegotiate` فقط حين يكون الطرفان مثبتين يدوياً على `trunk`. وأفضل الممارسات تثبيت الوضع يدوياً (`trunk` أو `access`) وإيقاف DTP بالأمر `switchport nonegotiate` على وصلات الـ Trunk.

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
- DTP خاص بـ Cisco؛ `switchport nonegotiate` يوقف إرسال رسائله، و`switchport mode access` يمنع تحوّل المنفذ إلى Trunk.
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

المخرجات تمثيلية مختصرة.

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
   <details><summary>الإجابة</summary>يرسل SW1 إطارات الـ Native موسومة ويُسقط الإطارات غير الموسومة التي تصله على الـ Trunk، بينما يرسل SW2 إطارات الـ Native دون وسم، فتتعطل حركة المستخدمين في الـ Native VLAN بين الطرفين (على الأقل في اتجاه SW2 نحو SW1). يجب تطبيق الأمر في الطرفين.</details>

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

<a id="topic-2.3"></a>
### 2.3 — إعداد بروتوكولات الاكتشاف في الطبقة الثانية والتحقق منها (Configure and verify Layer 2 discovery protocols (Cisco Discovery Protocol and LLDP))

#### الشرح

**بروتوكولات الاكتشاف في الطبقة الثانية (Layer 2 discovery protocols)** تجعل كل جهاز يعلن عن نفسه لجيرانه المتصلين به مباشرة: اسمه، وطرازه، والمنفذ الذي خرجت منه الرسالة، وعناوين الإدارة، وقدراته (راوتر أو سويتش أو هاتف أو نقطة وصول). فائدتها العملية كبيرة: ترسم بها خريطة الشبكة الفعلية دون أن تتبع الكابلات بيدك، وتتأكد أن الكابل موصول بالمنفذ الصحيح، وتعرف عنوان إدارة الجار كي تنتقل إليه.

الرسائل تعمل في الطبقة الثانية، فهي لا تحتاج أي عنوان IP على الواجهة، وتُرسل إلى عنوان MAC متعدد (Multicast) لا يمرره السويتش إلى منافذ أخرى، بل يستهلكه ويعالجه. لذلك يرى كل جهاز **جيرانه المباشرين فقط**، ولا يرى ما بعدهم.

**بروتوكول CDP (Cisco Discovery Protocol)** خاص بـ Cisco، ومفعّل افتراضياً على كل الواجهات تقريباً في أجهزتها، ونسخته الثانية (CDPv2) هي الافتراضية. يرسل رسالة كل **60 ثانية**، ويحتفظ الجار بالمعلومة **180 ثانية** (Holdtime) قبل أن يحذفها إذا توقفت الرسائل. ومن المعلومات التي يحملها: معرف الجهاز (Device ID)، وعنوان IP، ورقم المنفذ، والمنصة، والقدرات، ونسخة البرنامج، والـ Native VLAN، ووضع الـ Duplex، واسم نطاق VTP. ولهذا يُستخدم أيضاً لاكتشاف عدم تطابق الـ Native VLAN والـ Duplex، ولإبلاغ الهواتف برقم VLAN الصوت.

**بروتوكول LLDP (Link Layer Discovery Protocol)** معيار مفتوح من IEEE برقم **802.1AB**، يعمل بين أجهزة الشركات المختلفة. على أجهزة Cisco يكون **معطلاً افتراضياً** ويُفعَّل عاماً بالأمر `lldp run`. يرسل كل **30 ثانية**، ومدة الاحتفاظ **120 ثانية**، وينتظر ثانيتين (Reinit delay) قبل إعادة التهيئة على منفذ. ينقل معلوماته في وحدات تسمى **TLV (Type-Length-Value)**، منها أربع إلزامية: معرف الهيكل (Chassis ID)، ومعرف المنفذ (Port ID)، ومدة الصلاحية (TTL)، ونهاية الرسالة. وامتداده **LLDP-MED** يخدم الهواتف وأجهزة الوسائط، فيبلغها بـ VLAN الصوت وسياسة الشبكة.

| الخاصية | CDP | LLDP |
|---|---|---|
| المعيار | خاص بـ Cisco | IEEE 802.1AB مفتوح |
| الحالة الافتراضية على Cisco | مفعّل | معطّل |
| فترة الإرسال | 60 ثانية | 30 ثانية |
| مدة الاحتفاظ (Holdtime) | 180 ثانية | 120 ثانية |
| التفعيل العام | `cdp run` | `lldp run` |
| التحكم بالمنفذ | `cdp enable` / `no cdp enable` | `lldp transmit` و`lldp receive` (كل اتجاه منفصل) |
| عنوان الإرسال | `01:00:0C:CC:CC:CC` | `01:80:C2:00:00:0E` |

يُلاحظ أن LLDP يفصل بين الإرسال والاستقبال على المنفذ، فيمكن أن يستقبل المنفذ معلومات الجيران دون أن يعلن عن نفسه.

**الجانب الأمني:** هذه البروتوكولات تكشف معلومات ثمينة لأي مهاجم موصول بمنفذ: الطراز ونسخة البرنامج وعناوين الإدارة. لذلك تبقى مفعّلة على الوصلات الداخلية بين أجهزة الشبكة، وتُطفأ على المنافذ المواجهة للإنترنت أو للأطراف غير الموثوقة، مع مراعاة أن الهواتف تحتاجها.

#### مثال عملي

تفعيل LLDP على سويتش SW1، وإيقاف CDP على منفذ مواجه لمزود الخدمة، ثم التحقق (مخرجات تمثيلية):

```text
SW1(config)# lldp run
SW1(config)# interface GigabitEthernet1/0/48
SW1(config-if)# description TO-ISP
SW1(config-if)# no cdp enable
SW1(config-if)# no lldp transmit
SW1(config-if)# no lldp receive
SW1(config-if)# end

SW1# show cdp neighbors
Capability Codes: R - Router, T - Trans Bridge, B - Source Route Bridge
                  S - Switch, H - Host, I - IGMP, r - Repeater, P - Phone,
                  D - Remote, C - CVTA, M - Two-port Mac Relay

Device ID        Local Intrfce     Holdtme    Capability  Platform  Port ID
SW2              Gig 1/0/24        151             S I    C9200L-24 Gig 1/0/24
R1               Gig 1/0/1         163              R B   ISR4331   Gig 0/0/1

SW1# show lldp neighbors
Capability codes:
    (R) Router, (B) Bridge, (T) Telephone, (C) DOCSIS Cable Device
    (W) WLAN Access Point, (P) Repeater, (S) Station, (O) Other

Device ID           Local Intf     Hold-time  Capability      Port ID
SW2                 Gi1/0/24       120        B               Gi1/0/24
R1                  Gi1/0/1        120        R               Gi0/0/1

Total entries displayed: 2

SW1# show cdp neighbors GigabitEthernet1/0/1 detail
-------------------------
Device ID: R1
Entry address(es):
  IP address: 10.10.99.1
Platform: cisco ISR4331/K9,  Capabilities: Router Switch IGMP
Interface: GigabitEthernet1/0/1,  Port ID (outgoing port): GigabitEthernet0/0/1
Holdtime : 155 sec
...
Native VLAN: 99
Duplex: full
```

اقرأ الأعمدة بعناية: **Local Intrfce** هو منفذك أنت، و**Port ID** هو منفذ الجار. من السطر الثاني نعرف أن `Gi1/0/1` على SW1 موصول بالمنفذ `Gi0/0/1` على R1، وأن عنوان إدارته `10.10.99.1`.

#### الأخطاء الشائعة

- **الخلط بين عمودي المنفذ المحلي ومنفذ الجار**، فتوثق الكابل بالعكس.
- **انتظار ظهور جار من شركة أخرى في CDP.** الجهاز غير Cisco لا يتكلم CDP عادة، وتحتاج LLDP.
- **نسيان `lldp run`** والاكتفاء بالأوامر على المنفذ، لأن LLDP معطل عاماً افتراضياً.
- **توقع رؤية أجهزة بعيدة**: الجار في CDP وLLDP هو الموصول مباشرة فقط.
- **إيقاف CDP عاماً بـ `no cdp run`** في شبكة فيها هواتف Cisco، فتفقد الهواتف معرفة VLAN الصوت.

#### استكشاف الأعطال

1. `show cdp` و`show lldp`: هل البروتوكول مفعّل عاماً، وما المؤقتات؟
2. `show cdp interface <if>`: هل CDP مفعّل على المنفذ المطلوب؟ و`show lldp interface <if>` لحالة الإرسال والاستقبال.
3. إذا لم يظهر الجار: تأكد أن المنفذ `up/up`، وأن الجار يدعم البروتوكول نفسه، وانتظر مدة دورة إرسال على الأقل.
4. `show cdp traffic` و`show lldp traffic` تبين هل تُرسل وتستقبل الحزم فعلاً أم توجد أخطاء.
5. استخدم `show cdp entry *` أو `show lldp entry <name>` لجمع عناوين الإدارة والنسخ عند التوثيق.

#### نقاط مهمة للامتحان

- CDP: خاص بـ Cisco، **مفعّل افتراضياً**، كل 60 ثانية، Holdtime 180 ثانية.
- LLDP: IEEE 802.1AB، **معطّل افتراضياً** على Cisco، كل 30 ثانية، Holdtime 120 ثانية، Reinit ثانيتان.
- `cdp run` و`no cdp enable`؛ `lldp run` و`lldp transmit` و`lldp receive` على المنفذ.
- البروتوكولان يريان **الجيران المباشرين فقط** ولا يحتاجان عنوان IP على الواجهة.
- في `show cdp neighbors`: Local Intrfce منفذك، وPort ID منفذ الجار، ولا تظهر عناوين IP إلا في `detail` أو `show cdp entry`.

#### أسئلة مراجعة

1. ما الأمر الذي يعرض عنوان IP الخاص بالجيران في CDP؟
   <details><summary>الإجابة</summary>`show cdp neighbors detail` أو `show cdp entry *`. الأمر المختصر `show cdp neighbors` لا يعرض العناوين.</details>
2. تريد أن يستقبل منفذ معلومات LLDP من الجار دون أن يعلن عن السويتش. ما الأوامر؟
   <details><summary>الإجابة</summary>تفعيل `lldp run` عاماً، ثم على المنفذ `no lldp transmit` مع إبقاء `lldp receive`.</details>
3. لماذا لا يظهر الراوتر R3 في جدول CDP على SW1 رغم أنه متصل بـ SW2 الموصول بـ SW1؟
   <details><summary>الإجابة</summary>لأن رسائل CDP لا يمررها السويتش إلى منافذ أخرى؛ كل جهاز يرى جيرانه المباشرين فقط، وR3 جار لـ SW2 لا لـ SW1.</details>
4. توقفت رسائل CDP من جار. بعد كم ثانية كحد أقصى يُحذف من الجدول بالقيم الافتراضية؟
   <details><summary>الإجابة</summary>بعد 180 ثانية، وهي مدة الـ Holdtime الافتراضية.</details>
5. لماذا يُنصح بإيقاف CDP وLLDP على المنافذ المواجهة لمزود الخدمة؟
   <details><summary>الإجابة</summary>لأنهما يكشفان الطراز ونسخة البرنامج وعناوين الإدارة، وهي معلومات يستفيد منها المهاجم، ولا حاجة لها مع جهاز خارج إدارتك.</details>

#### اللابات وبنك الأسئلة

- [لاب 01-01: Small Office Network with CDP and LLDP Verification](../../../ccna/01-network-fundamentals/labs/ccna-lab-01-01-small-office-network/README.md) — المستوى الأساسي.
- [لاب 15-01: Management plane baseline: syslog, SNMPv3, NTP, CDP/LLDP and configuration backup](../../../ccna/15-device-management/labs/ccna-lab-15-01-syslog-snmpv3-backup/README.md) — المستوى الأساسي.
- [لاب 20-01: Initial router setup and verification: CLI, addressing, hardening, SSH and CDP/LLDP](../../../ccna/20-router-fundamentals/labs/ccna-lab-20-01-initial-router-setup/README.md) — المستوى الأساسي.
- [لاب 01-02: Branch Office with Two Subnets, Local DNS and Network Documentation](../../../ccna/01-network-fundamentals/labs/ccna-lab-01-02-branch-two-subnets-dns/README.md) — المستوى المتوسط.
- [لاب 06-02: VTP Domains, Voice VLAN and a Dedicated Management VLAN](../../../ccna/06-vlans-and-trunking/labs/ccna-lab-06-02-vtp-voice-management-vlan/README.md) — المستوى المتوسط.
- [لاب 01-03: Diagnosing a Mis-Cabled and Mis-Addressed Office Network](../../../ccna/01-network-fundamentals/labs/ccna-lab-01-03-office-fault-diagnosis/README.md) — المستوى المتقدم.
- [لاب 20-03: Router boot and recovery fault hunt: configuration register, lost startup-config, interface and SSH faults](../../../ccna/20-router-fundamentals/labs/ccna-lab-20-03-boot-and-recovery-faults/README.md) — المستوى المتقدم.
- [بنك أسئلة الموضوع 2.3](../../../questions/ccna-200-301-v1.1/2.3.yaml) — 21 سؤالاً، ويمكن حلها في [محاكي الامتحانات](../../../exam/index.html) من «اختبار موضوع».
- [وحدة CCNA 01: أساسيات الشبكات](../../../ccna/01-network-fundamentals/README.md) للشرح الكامل بالإنجليزية.
- [وحدة CCNA 15: إدارة الأجهزة](../../../ccna/15-device-management/README.md) للشرح الكامل بالإنجليزية.

<a id="topic-2.4"></a>
### 2.4 — إعداد EtherChannel في الطبقتين الثانية والثالثة بـ LACP والتحقق منه (Configure and verify (Layer 2/Layer 3) EtherChannel (LACP))

#### الشرح

**تجميع المنافذ (EtherChannel)**، ويُسمى أيضاً **LAG (Link Aggregation Group)**، يجمع عدة وصلات فعلية متوازية بين جهازين في **واجهة منطقية واحدة** اسمها `Port-channel`. الفائدتان الأساسيتان:

1. **زيادة السعة:** أربع وصلات 1 جيجابت تعطي سعة إجمالية 4 جيجابت.
2. **التحمل:** إذا انقطعت وصلة، تستمر الحركة على الباقي خلال لحظات دون انتظار إعادة حساب Spanning Tree.

والأهم من ذلك أن **STP يرى الـ Port-channel وصلة واحدة**، فلا يحجب أياً من أعضائها. لو تركنا أربع وصلات منفصلة بين سويتشين لحجب STP ثلاثاً منها لمنع الحلقة.

**بروتوكولات التفاوض:**

- **LACP (Link Aggregation Control Protocol):** معيار مفتوح من IEEE (ظهر في 802.3ad ثم انتقل إلى 802.1AX)، وهو المطلوب في الامتحان. يسمح بتجميع حتى 16 منفذاً، 8 منها نشطة والباقي في وضع الاحتياط (Hot-standby).
- **PAgP (Port Aggregation Protocol):** خاص بـ Cisco، وما زال موجوداً في الأجهزة.
- **الوضع الثابت (`on`):** دون أي تفاوض، يجمع المنافذ بالقوة.

| الوضع | البروتوكول | يبدأ التفاوض؟ | يتكون الـ Channel مع |
|---|---|---|---|
| `active` | LACP | نعم | `active` أو `passive` |
| `passive` | LACP | لا، يرد فقط | `active` فقط |
| `desirable` | PAgP | نعم | `desirable` أو `auto` |
| `auto` | PAgP | لا، يرد فقط | `desirable` فقط |
| `on` | لا يوجد | لا | `on` فقط |

القاعدة المهمة: `passive` مع `passive` لا يعطي قناة، و`on` لا يتفاهم مع أي وضع تفاوضي.

**شروط التوافق.** لكي يدخل المنفذ في المجموعة، يجب أن تتطابق إعداداته مع زملائه: السرعة والـ Duplex، ووضع المنفذ (Access أو Trunk)، والـ VLAN في وضع Access، وقائمة الـ VLANs المسموح بها والـ Native VLAN في وضع Trunk، ونوع المنفذ (طبقة ثانية أو ثالثة). المنفذ المخالف يظهر بحالة `s` (معلّق Suspended) أو `I` (مستقل Stand-alone).

**EtherChannel في الطبقة الثالثة.** بدلاً من أن يكون الـ Port-channel منفذ سويتش، نجعله **واجهة موجّهة** تحمل عنوان IP، فنستخدم الأمر `no switchport` على المنافذ الأعضاء وعلى واجهة الـ Port-channel، ونضع العنوان على الـ Port-channel فقط. يُستخدم ذلك بين سويتشات التوزيع والنواة، وبين السويتش والراوتر.

**توزيع الحمل (Load balancing).** لا يقسم EtherChannel الإطار الواحد على عدة وصلات، بل يحسب **دالة تجزئة (Hash)** على حقول مثل عناوين MAC أو IP أو المنافذ، فتسلك كل محادثة (Flow) وصلة واحدة دائماً، وبذلك لا تصل الإطارات بترتيب خاطئ. معنى ذلك أن محادثة واحدة لن تتجاوز سرعة وصلة واحدة. تختار الطريقة بالأمر العام `port-channel load-balance` وتعرضها بـ `show etherchannel load-balance`، والقيمة الافتراضية تختلف بحسب المنصة (مثلاً `src-mac` على سويتشات Catalyst 2960 القديمة، و`src-dst-ip` على Catalyst 9000)، فتحقق منها دائماً بأمر العرض. ويجب أن يُضبط الأمر في كل طرف على حدة، لأن كل سويتش يوزع حركته الصادرة فقط.

#### مثال عملي

**EtherChannel طبقة ثانية** بين SW1 وSW2 على `Gi1/0/1-2`، بوضع Trunk:

```text
SW1(config)# interface range GigabitEthernet1/0/1 - 2
SW1(config-if-range)# switchport mode trunk
SW1(config-if-range)# channel-group 1 mode active
Creating a port-channel interface Port-channel 1
SW1(config-if-range)# interface Port-channel1
SW1(config-if)# switchport trunk allowed vlan 10,20,99
SW1(config-if)# end
SW1# show etherchannel summary
Flags:  D - down        P - bundled in port-channel
        I - stand-alone s - suspended
        H - Hot-standby (LACP only)
        R - Layer3      S - Layer2
        U - in use      f - failed to allocate aggregator
...
Number of channel-groups in use: 1
Number of aggregators:           1

Group  Port-channel  Protocol    Ports
------+-------------+-----------+-----------------------------------------------
1      Po1(SU)         LACP      Gi1/0/1(P)  Gi1/0/2(P)
```

المخرجات تمثيلية مختصرة. `SU` تعني طبقة ثانية (S) وقيد الاستخدام (U)، و`P` بجانب كل منفذ تعني أنه مجمّع. الإعداد اللاحق يوضع على `Port-channel1` فينتقل إلى الأعضاء.

**EtherChannel طبقة ثالثة** بين DSW1 والنواة CORE1:

```text
DSW1(config)# interface range GigabitEthernet1/0/47 - 48
DSW1(config-if-range)# no switchport
DSW1(config-if-range)# channel-group 2 mode active
DSW1(config-if-range)# interface Port-channel2
DSW1(config-if)# no switchport
DSW1(config-if)# ip address 10.0.0.1 255.255.255.252
DSW1(config-if)# end
DSW1# show etherchannel summary | include Po2
2      Po2(RU)         LACP      Gi1/0/47(P) Gi1/0/48(P)
```

المخرجات تمثيلية. `RU` تعني طبقة ثالثة وقيد الاستخدام.

**حساب توزيع الحمل:** تستخدم كثير من سويتشات Catalyst ناتج تجزئة من 3 بتات، أي 8 قيم (Buckets) توزعها على الأعضاء. مع 4 وصلات يأخذ كل منها قيمتين (25% لكل وصلة). أما مع 3 وصلات فيكون التوزيع 3 و3 و2، أي 37.5% و37.5% و25%. لذلك يُفضَّل عدد أعضاء من قوى العدد 2: 2 أو 4 أو 8.

#### الأخطاء الشائعة

- **`passive` في الطرفين**، فلا يبدأ أحد التفاوض ولا تتكون القناة.
- **خلط البروتوكولات:** LACP في طرف وPAgP أو `on` في الطرف الآخر.
- **اختلاف إعدادات الأعضاء** (قائمة VLANs أو سرعة)، فيُعلّق المنفذ المخالف بحالة `s`.
- **نسيان `no switchport` على الأعضاء** في EtherChannel الطبقة الثالثة، أو وضع عنوان IP على منفذ عضو بدلاً من الـ Port-channel.
- **توقع أن ملف تنزيل واحد سيستخدم كل السعة**، بينما المحادثة الواحدة تسلك وصلة واحدة.
- **استخدام `on` بين أجهزة مختلفة الإعداد**، فإذا أخطأ طرف تنشأ حلقة لا يكشفها أي تفاوض.

#### استكشاف الأعطال

1. `show etherchannel summary`: ابحث عن `SU` أو `RU` للمجموعة، و`P` لكل عضو. الحالات `I` و`s` و`D` تحتاج تحقيقاً.
2. `show lacp neighbor`: هل يرى المنفذ شريك LACP؟ إذا كان فارغاً فالطرف الآخر لا يتكلم LACP.
3. `show running-config interface <member>`: قارن إعدادات الأعضاء ببعضها وبالـ Port-channel.
4. `show interfaces port-channel 1`: تحقق من عرض النطاق (BW) الإجمالي وعدد الأعضاء النشطين.
5. `show etherchannel load-balance` إذا كانت وصلة مزدحمة والأخرى فارغة.
6. السجل قد يحوي رسائل مثل `%EC-5-CANNOT_BUNDLE2` توضح سبب رفض تجميع منفذ.

#### نقاط مهمة للامتحان

- LACP معيار مفتوح بوضعَي `active` و`passive`؛ PAgP خاص بـ Cisco بوضعَي `desirable` و`auto`؛ و`on` بلا تفاوض.
- `passive` + `passive` لا يعمل، و`auto` + `auto` لا يعمل.
- LACP: حتى 8 منافذ نشطة في المجموعة (16 مع الاحتياط).
- الأعضاء يجب أن تتطابق في السرعة والـ Duplex ووضع المنفذ والـ VLANs.
- الطبقة الثالثة: `no switchport` على الأعضاء والـ Port-channel، والعنوان على الـ Port-channel.
- في `show etherchannel summary`: `S` طبقة ثانية، `R` طبقة ثالثة، `U` قيد الاستخدام، `P` مجمّع، `s` معلّق، `I` مستقل.

#### أسئلة مراجعة

1. ضبطت SW1 بـ `channel-group 1 mode passive` وSW2 بـ `channel-group 1 mode passive`. هل تتكون القناة؟
   <details><summary>الإجابة</summary>لا، لأن الوضع `passive` لا يبدأ التفاوض، ويحتاج طرفاً في `active`.</details>
2. لماذا لا يحجب STP أعضاء الـ EtherChannel رغم أنها وصلات متوازية؟
   <details><summary>الإجابة</summary>لأن STP يتعامل مع الـ Port-channel كواجهة منطقية واحدة، فلا توجد حلقة في نظره.</details>
3. عضو في القناة يظهر بالحالة `s`. ما المعنى وما السبب المرجح؟
   <details><summary>الإجابة</summary>المنفذ معلّق (Suspended) لأن إعداده لا يتوافق مع باقي الأعضاء، مثل اختلاف قائمة الـ VLANs أو الوضع أو السرعة.</details>
4. أين يوضع عنوان IP في EtherChannel الطبقة الثالثة؟
   <details><summary>الإجابة</summary>على واجهة `Port-channel` بعد `no switchport`، وليس على المنافذ الأعضاء.</details>
5. قناة من 4 وصلات 1 جيجابت. ما أقصى سرعة يمكن أن تصلها محادثة TCP واحدة بين جهازين؟
   <details><summary>الإجابة</summary>1 جيجابت تقريباً، لأن دالة التجزئة ترسل المحادثة الواحدة على وصلة واحدة دائماً.</details>

#### اللابات وبنك الأسئلة

- [لاب 08-04: First LACP Bundles - Layer 2 Trunk and Layer 3 Routed EtherChannel from Scratch](../../../ccna/08-stp-and-etherchannel/labs/ccna-lab-08-04-first-lacp-bundles/README.md) — المستوى الأساسي.
- [لاب 08-02: LACP, PAgP and Static EtherChannel (Layer 2 and Layer 3)](../../../ccna/08-stp-and-etherchannel/labs/ccna-lab-08-02-lacp-etherchannel/README.md) — المستوى المتوسط.
- [لاب 08-03: Redundant Layer 2 Design - Failure Drills and Latent-Fault Analysis](../../../ccna/08-stp-and-etherchannel/labs/ccna-lab-08-03-l2-failure-analysis/README.md) — المستوى المتقدم.
- [بنك أسئلة الموضوع 2.4](../../../questions/ccna-200-301-v1.1/2.4.yaml) — 20 سؤالاً، ويمكن حلها في [محاكي الامتحانات](../../../exam/index.html) من «اختبار موضوع».
- [وحدة CCNA 08: STP وEtherChannel](../../../ccna/08-stp-and-etherchannel/README.md) للشرح الكامل بالإنجليزية.

<a id="topic-2.5.a"></a>
### 2.5.a — جسر الجذر والمنفذ الجذري وأسماء المنافذ الأخرى (Root port, root bridge (primary/secondary), and other port names)

#### الشرح

في شبكة سويتشات فيها وصلات احتياطية، يمكن أن يدور الإطار في حلقة إلى ما لا نهاية، لأن إطار الإيثرنت لا يحمل عداداً مثل TTL. **بروتوكول الشجرة الممتدة (Spanning Tree Protocol – STP)** يحل ذلك ببناء شجرة منطقية خالية من الحلقات، فيحجب بعض المنافذ ويُبقي الوصلات الاحتياطية جاهزة لوقت الحاجة. ونسخة Cisco المطلوبة في الامتحان هي **Rapid PVST+**، وهي نسخة من RSTP (المعيار 802.1w) تبني **شجرة مستقلة لكل VLAN**.

تتبادل السويتشات رسائل تسمى **BPDU (Bridge Protocol Data Unit)**، وتمر الخوارزمية بثلاث خطوات:

**1. انتخاب جسر الجذر (Root bridge).** يفوز السويتش صاحب **أصغر معرف جسر (Bridge ID – BID)**. يتكون المعرف من:

- **الأولوية (Priority):** 4 بتات، قيمتها الافتراضية 32768، وتُغيَّر بمضاعفات 4096 فقط (0، 4096، 8192 ... 61440).
- **معرف النظام الممتد (Extended System ID):** 12 بتاً تساوي رقم الـ VLAN، ولذلك تظهر أولوية السويتش في VLAN 10 بقيمة 32768 + 10 = 32778.
- **عنوان MAC** للسويتش، ويحسم التعادل إذا تساوت الأولوية.

إذا تُرك كل شيء افتراضياً، فاز السويتش صاحب أصغر MAC، وهو غالباً أقدم جهاز في الشبكة، وهذا تصميم سيئ. لذلك نحدد الجذر يدوياً:

- `spanning-tree vlan 10 root primary` يجعل الأولوية 24576، أو أقل بـ 4096 من أولوية الجذر الحالي إذا كانت أصغر من ذلك.
- `spanning-tree vlan 10 root secondary` يجعل الأولوية 28672، فيصبح الجهاز **الجذر الاحتياطي (Secondary root)** إذا سقط الأساسي.
- أو نكتب الأولوية مباشرة: `spanning-tree vlan 10 priority 4096`.

**2. اختيار المنفذ الجذري (Root port).** كل سويتش غير الجذر يختار منفذاً واحداً هو أقصر طريق إلى الجذر. المعيار بالترتيب:

1. أقل **تكلفة مسار إلى الجذر (Root path cost)**، وهي مجموع تكاليف الوصلات على الطريق.
2. عند التعادل: أقل BID للجار المرسل.
3. ثم أقل أولوية منفذ للجار (Port priority، افتراضياً 128).
4. ثم أقل رقم منفذ للجار.

**3. اختيار المنفذ المعيَّن (Designated port).** على كل وصلة (Segment) منفذ واحد معيَّن هو الأقرب إلى الجذر، ويُرسل BPDUs على تلك الوصلة. كل منافذ جسر الجذر معيَّنة. وإذا تعادل طرفا الوصلة في التكلفة، فاز صاحب BID الأصغر.

**المنافذ الباقية** لا هي جذرية ولا معيَّنة، فتُحجب. في RSTP تسمى:

- **المنفذ البديل (Alternate port):** طريق احتياطي إلى الجذر عبر سويتش آخر، جاهز ليصبح منفذاً جذرياً فوراً.
- **المنفذ الاحتياطي (Backup port):** نسخة احتياطية لمنفذ معيَّن على الوصلة نفسها، ولا يظهر إلا مع وسط مشترك مثل Hub، وهو نادر.

| سرعة الوصلة | التكلفة القصيرة (Short) | التكلفة الطويلة (Long) |
|---|---|---|
| 10 ميجابت | 100 | 2,000,000 |
| 100 ميجابت | 19 | 200,000 |
| 1 جيجابت | 4 | 20,000 |
| 10 جيجابت | 2 | 2,000 |

الطريقة القصيرة هي المعتمدة في أسئلة الامتحان ما لم يُذكر غير ذلك. لكن انتبه في الأجهزة الحقيقية: الطريقة الافتراضية ليست واحدة في كل المنصات والإصدارات، فبعض سويتشات IOS XE الحديثة تستخدم الطريقة الطويلة افتراضياً، لذلك تحقق منها بالسطر `Pathcost method used` في `show spanning-tree summary`. ويمكن تغيير الطريقة بالأمر `spanning-tree pathcost method long` (أو `short`)، وتغيير تكلفة منفذ بعينه بالأمر `spanning-tree vlan <id> cost <n>`.

#### مثال عملي

ثلاثة سويتشات في مثلث، كل الوصلات 1 جيجابت (تكلفة 4)، في VLAN 10:

```mermaid
graph TD
  SW1["SW1 جذر أساسي<br/>24586"] ---|"Gi1/0/23 ↔ Gi1/0/23"| SW2["SW2 جذر احتياطي<br/>28682"]
  SW1 ---|"Gi1/0/24 ↔ Gi1/0/24"| SW3["SW3 افتراضي<br/>32778"]
  SW2 ---|"Gi1/0/22 ↔ Gi1/0/22"| SW3
```

- **الجذر:** SW1 لأن أولويته 24586 هي الأصغر (24576 + 10).
- **المنفذ الجذري على SW2:** الطريق المباشر تكلفته 4، والطريق عبر SW3 تكلفته 8، فيُختار `Gi1/0/23`. والأمر نفسه على SW3 حيث يُختار `Gi1/0/24`.
- **الوصلة SW2–SW3:** تكلفة الطرفين إلى الجذر متساوية (4)، فيفوز SW2 لأن BID الخاص به (28682) أصغر من 32778. منفذ SW2 معيَّن، ومنفذ SW3 **بديل** ومحجوب.

```text
SW3# show spanning-tree vlan 10
VLAN0010
  Spanning tree enabled protocol rstp
  Root ID    Priority    24586
             Address     0011.2233.4401
             Cost        4
             Port        24 (GigabitEthernet1/0/24)
             Hello Time   2 sec  Max Age 20 sec  Forward Delay 15 sec

  Bridge ID  Priority    32778  (priority 32768 sys-id-ext 10)
             Address     0011.2233.4403
             Hello Time   2 sec  Max Age 20 sec  Forward Delay 15 sec
             Aging Time  300 sec

Interface           Role Sts Cost      Prio.Nbr Type
------------------- ---- --- --------- -------- --------------------------------
Gi1/0/22            Altn BLK 4         128.22   P2p
Gi1/0/24            Root FWD 4         128.24   P2p
Gi1/0/5             Desg FWD 4         128.5    P2p Edge
```

المخرجات تمثيلية. على جسر الجذر نفسه تظهر العبارة `This bridge is the root` تحت Root ID.

#### الأخطاء الشائعة

- **كتابة أولوية ليست من مضاعفات 4096**، فيرفضها IOS ويعرض القيم المسموح بها.
- **نسيان أن الأولوية لكل VLAN**: جعل SW1 جذراً لـ VLAN 10 لا يجعله جذراً لـ VLAN 20.
- **الظن أن `root primary` دائم:** يحسب القيمة مرة واحدة وقت الإدخال، فإذا أُضيف لاحقاً سويتش بأولوية أصغر فقد يسرق الجذر.
- **مقارنة التكلفة المحلية للمنفذ بدلاً من التكلفة الكاملة إلى الجذر** عند تحديد المنفذ الجذري.
- **حسم التعادل بـ BID المحلي** بدلاً من BID الجار المرسل.

#### استكشاف الأعطال

1. `show spanning-tree root`: من الجذر في كل VLAN، وما تكلفة الطريق إليه من هذا السويتش؟
2. `show spanning-tree vlan <id>`: هل الجذر هو المتوقع في التصميم؟ إذا كان سويتش وصول، فالأولويات غير مضبوطة.
3. `show spanning-tree bridge`: أولوية السويتش في كل VLAN.
4. إذا كانت الحركة تسلك طريقاً طويلاً، فابحث عن منفذ جذري غير متوقع بسبب تكلفة معدلة يدوياً: `show running-config | include spanning-tree`.
5. `show spanning-tree detail | include ieee|from|occur` يكشف عدد تغيرات الطوبولوجيا ومصدرها.

#### نقاط مهمة للامتحان

- الجذر = أصغر BID = الأولوية + رقم الـ VLAN + MAC. الأولوية الافتراضية 32768 وتتغير بمضاعفات 4096.
- `root primary` يعطي 24576 (أو أقل بـ 4096 من الجذر الحالي)، و`root secondary` يعطي 28672.
- ترتيب اختيار المنفذ الجذري: أقل تكلفة إلى الجذر، ثم أقل BID للجار، ثم أقل أولوية منفذ للجار، ثم أقل رقم منفذ للجار.
- التكاليف القصيرة: 10M=100، 100M=19، 1G=4، 10G=2.
- كل منافذ الجذر معيَّنة، ولكل وصلة منفذ معيَّن واحد، والباقي Alternate أو Backup.

#### أسئلة مراجعة

1. ما أولوية سويتش بالإعداد الافتراضي كما تظهر في VLAN 30؟
   <details><summary>الإجابة</summary>32768 + 30 = 32798.</details>
2. سويتشان بالأولوية نفسها 32778 في VLAN 10. كيف يُحسم الجذر؟
   <details><summary>الإجابة</summary>بعنوان MAC، فيفوز السويتش صاحب العنوان الأصغر.</details>
3. سويتش لديه طريقان إلى الجذر: الأول وصلة 100 ميجابت مباشرة، والثاني وصلتان 1 جيجابت عبر سويتش آخر. أيهما المنفذ الجذري؟
   <details><summary>الإجابة</summary>الطريق الثاني، لأن تكلفته 4 + 4 = 8، وهي أقل من 19 للوصلة المباشرة.</details>
4. ما الفرق بين المنفذ البديل والمنفذ الاحتياطي في RSTP؟
   <details><summary>الإجابة</summary>البديل طريق احتياطي إلى الجذر يستقبل BPDU أفضل من سويتش آخر، والاحتياطي يحمي منفذاً معيَّناً على الوصلة المشتركة نفسها ويستقبل BPDU من السويتش نفسه.</details>
5. ما الأمر الذي يجعل SW2 جذراً احتياطياً لـ VLAN 10، وما الأولوية الناتجة؟
   <details><summary>الإجابة</summary>`spanning-tree vlan 10 root secondary`، وتصبح الأولوية 28672، أي 28682 بعد إضافة رقم الـ VLAN.</details>

#### اللابات وبنك الأسئلة

- [لاب 08-01: Rapid PVST+ Root Tuning, PortFast, BPDU Guard and Root Guard](../../../ccna/08-stp-and-etherchannel/labs/ccna-lab-08-01-rapid-pvst-tuning/README.md) — المستوى الأساسي.
- [لاب 08-02: LACP, PAgP and Static EtherChannel (Layer 2 and Layer 3)](../../../ccna/08-stp-and-etherchannel/labs/ccna-lab-08-02-lacp-etherchannel/README.md) — المستوى المتوسط.
- [لاب 08-03: Redundant Layer 2 Design - Failure Drills and Latent-Fault Analysis](../../../ccna/08-stp-and-etherchannel/labs/ccna-lab-08-03-l2-failure-analysis/README.md) — المستوى المتقدم.
- [بنك أسئلة الموضوع 2.5.a](../../../questions/ccna-200-301-v1.1/2.5.a.yaml) — 20 سؤالاً، ويمكن حلها في [محاكي الامتحانات](../../../exam/index.html) من «اختبار موضوع».
- [وحدة CCNA 08: STP وEtherChannel](../../../ccna/08-stp-and-etherchannel/README.md) للشرح الكامل بالإنجليزية.

<a id="topic-2.5.b"></a>
### 2.5.b — حالات المنافذ وأدوارها (Port states and roles)

#### الشرح

يفصل RSTP بين أمرين: **الدور (Role)**، أي وظيفة المنفذ في الشجرة، و**الحالة (State)**، أي ما يفعله المنفذ بالإطارات الآن. وقد بسّط RSTP حالات STP القديم (802.1D) فصارت ثلاثاً بدلاً من خمس:

| STP القديم 802.1D | RSTP و Rapid PVST+ | يمرر البيانات؟ | يتعلم عناوين MAC؟ |
|---|---|---|---|
| Disabled | Discarding | لا | لا |
| Blocking | Discarding | لا | لا |
| Listening | Discarding | لا | لا |
| Learning | Learning | لا | نعم |
| Forwarding | Forwarding | نعم | نعم |

في مخرجات Cisco تظهر الحالة Discarding بالاختصار `BLK`، وLearning بـ `LRN`، وForwarding بـ `FWD`.

**الأدوار في RSTP:**

- **Root:** المنفذ الأقرب إلى الجذر على كل سويتش غير الجذر، وحالته Forwarding.
- **Designated:** المنفذ الذي يخدم وصلة ما ويرسل عليها BPDUs، وحالته Forwarding.
- **Alternate:** طريق احتياطي إلى الجذر، في Discarding.
- **Backup:** احتياطي لمنفذ معيَّن على وسط مشترك، في Discarding.
- **Disabled:** منفذ مطفأ إدارياً أو بلا وصلة.

**أنواع الوصلات (Link types)** تحدد مدى سرعة التقارب:

- **Point-to-point (P2p):** وصلة بين سويتشين بـ Full duplex، وتسمح بالتقارب السريع.
- **Shared:** وصلة Half duplex (يفترض وجود Hub)، فيعود السلوك أبطأ.
- **Edge:** منفذ نحو جهاز طرفي، وهو منفذ PortFast (الموضوع 2.5.c).

**لماذا RSTP سريع؟** في STP القديم، كان المنفذ الجديد يمر بـ Listening ثم Learning، كل منهما 15 ثانية (Forward delay)، وكان اكتشاف فقدان الجذر ينتظر Max age البالغ 20 ثانية، فيصل التقارب إلى 30–50 ثانية. أما RSTP فيستخدم:

1. **آلية الاقتراح والموافقة (Proposal/Agreement):** على وصلة P2p، يرسل المنفذ المعيَّن اقتراحاً، فيحجب الجار منافذه غير الحافة مؤقتاً (Sync) ويرد بالموافقة، فينتقل المنفذ إلى Forwarding خلال جزء من الثانية.
2. **الانتقال الفوري إلى المنفذ البديل** عند فقدان المنفذ الجذري.
3. **اكتشاف فقدان الجار** بعد غياب 3 رسائل Hello (كل ثانيتين)، أي نحو 6 ثوانٍ، أو فوراً عند سقوط الوصلة فعلياً.

**تغير الطوبولوجيا (Topology change):** في RSTP، يُعد تغيراً فقط انتقال منفذ غير حافة إلى Forwarding. حينها يرسل السويتش BPDUs بعلامة TC، ويمسح عناوين MAC المتعلمة على منافذه غير الحافة لكي يعاد تعلمها على المسار الجديد.

**تفعيل الوضع:** `spanning-tree mode rapid-pvst`، وهو الوضع الافتراضي على كثير من سويتشات Catalyst الحديثة، وتظهر عبارة `protocol rstp` في المخرجات.

#### مثال عملي

تتبع ما يحدث على SW3 في طوبولوجيا الموضوع 2.5.a عند انقطاع وصلته المباشرة بالجذر SW1:

| الزمن | الحدث على SW3 |
|---|---|
| قبل العطل | `Gi1/0/24` Root FWD، و`Gi1/0/22` Altn BLK |
| لحظة سقوط الوصلة | يكتشف SW3 فقدان المنفذ الجذري فوراً من حالة الوصلة |
| بعد أجزاء من الثانية | يرقي المنفذ البديل `Gi1/0/22` ليصبح Root، وينتقل إلى FWD |
| بعدها | يرسل BPDUs بعلامة TC، فتمسح السويتشات جداول MAC على المنافذ غير الحافة |

```text
SW3# show spanning-tree vlan 10 | begin Interface
Interface           Role Sts Cost      Prio.Nbr Type
------------------- ---- --- --------- -------- --------------------------------
Gi1/0/22            Root FWD 4         128.22   P2p
Gi1/0/5             Desg FWD 4         128.5    P2p Edge
```

المخرجات تمثيلية. لاحظ أن تكلفة SW3 إلى الجذر أصبحت 8 (4 إلى SW2 ثم 4 إلى SW1)، ويمكن رؤيتها في سطر `Cost` تحت Root ID.

#### الأخطاء الشائعة

- **الخلط بين الدور والحالة:** Alternate دور، وBLK حالة.
- **ذكر حالة Listening لـ RSTP**، وهي غير موجودة فيه.
- **الظن أن المنفذ في Learning يمرر البيانات**؛ هو يتعلم العناوين فقط.
- **ترك وصلات بين السويتشات في Half duplex**، فتُعامل كـ Shared ويضيع التقارب السريع.
- **خلط سويتشات بأوضاع STP مختلفة** دون فهم أن RSTP يتراجع إلى السلوك القديم على المنفذ المواجه لسويتش 802.1D.

#### استكشاف الأعطال

1. `show spanning-tree summary`: الوضع (`rapid-pvst`)، وأي ميزات حماية مفعّلة.
2. `show spanning-tree vlan <id>`: أعمدة Role وSts وType لكل منفذ. منفذ `Shr` يعني وصلة Shared.
3. `show spanning-tree interface <if> detail`: عدد الـ BPDUs المرسلة والمستقبلة على المنفذ.
4. إذا تكررت تغيرات الطوبولوجيا، فاستخدم `show spanning-tree detail` لمعرفة المنفذ الذي جاء منه آخر تغير، وتتبعه حتى تصل إلى المنفذ غير المستقر.
5. منفذ يتنقل بين الحالات باستمرار يشير غالباً إلى مشكلة في الطبقة الأولى أو إلى غياب PortFast على منافذ الأجهزة.

#### نقاط مهمة للامتحان

- حالات RSTP ثلاث: **Discarding وLearning وForwarding**.
- الأدوار: Root وDesignated وAlternate وBackup وDisabled؛ Root وDesignated فقط في Forwarding في الوضع المستقر.
- مؤقتات افتراضية: Hello ثانيتان، Max age 20 ثانية، Forward delay 15 ثانية.
- RSTP يعتبر الجار مفقوداً بعد 3 رسائل Hello مفقودة (نحو 6 ثوانٍ).
- أنواع الوصلات: P2p (Full duplex)، Shared (Half duplex)، Edge (PortFast).
- `spanning-tree mode rapid-pvst` يفعّل Rapid PVST+، شجرة RSTP مستقلة لكل VLAN.

#### أسئلة مراجعة

1. ما الحالات في STP القديم التي تقابلها حالة Discarding في RSTP؟
   <details><summary>الإجابة</summary>Disabled وBlocking وListening.</details>
2. ما الفرق بين حالتي Learning وForwarding؟
   <details><summary>الإجابة</summary>في Learning يتعلم المنفذ عناوين MAC لكنه لا يمرر البيانات، وفي Forwarding يتعلم ويمرر.</details>
3. لماذا يحتاج RSTP وصلات Point-to-point للتقارب السريع؟
   <details><summary>الإجابة</summary>لأن آلية Proposal/Agreement تعمل فقط حين يوجد جار واحد على الوصلة يمكنه الرد بالموافقة، وهذا مضمون في وصلة Full duplex بين جهازين.</details>
4. ما الحدث الذي يعده RSTP تغيراً في الطوبولوجيا؟
   <details><summary>الإجابة</summary>انتقال منفذ غير حافة (Non-edge) إلى حالة Forwarding.</details>
5. منفذ يظهر بالدور `Altn` والحالة `BLK`. ماذا يحدث له عند سقوط المنفذ الجذري؟
   <details><summary>الإجابة</summary>يصبح المنفذ الجذري الجديد وينتقل إلى Forwarding مباشرة تقريباً دون انتظار مؤقتات Listening وLearning.</details>

#### اللابات وبنك الأسئلة

- [لاب 08-01: Rapid PVST+ Root Tuning, PortFast, BPDU Guard and Root Guard](../../../ccna/08-stp-and-etherchannel/labs/ccna-lab-08-01-rapid-pvst-tuning/README.md) — المستوى الأساسي.
- [لاب 08-02: LACP, PAgP and Static EtherChannel (Layer 2 and Layer 3)](../../../ccna/08-stp-and-etherchannel/labs/ccna-lab-08-02-lacp-etherchannel/README.md) — المستوى المتوسط.
- [لاب 08-03: Redundant Layer 2 Design - Failure Drills and Latent-Fault Analysis](../../../ccna/08-stp-and-etherchannel/labs/ccna-lab-08-03-l2-failure-analysis/README.md) — المستوى المتقدم.
- [بنك أسئلة الموضوع 2.5.b](../../../questions/ccna-200-301-v1.1/2.5.b.yaml) — 20 سؤالاً، ويمكن حلها في [محاكي الامتحانات](../../../exam/index.html) من «اختبار موضوع».
- [وحدة CCNA 08: STP وEtherChannel](../../../ccna/08-stp-and-etherchannel/README.md) للشرح الكامل بالإنجليزية.

<a id="topic-2.5.c"></a>
### 2.5.c — ميزة PortFast (PortFast)

#### الشرح

حين يوصل جهاز طرفي مثل حاسوب أو طابعة بمنفذ سويتش، لا يعرف STP مسبقاً أن الطرف الآخر ليس سويتشاً، فيعامل المنفذ بحذر. في STP القديم كان المنفذ يمر بحالتي Listening وLearning مدة 15 ثانية لكل منهما، أي **30 ثانية** قبل أن يمرر أي بيانات. وفي RSTP، المنفذ المعيَّن الذي لا يتلقى موافقة (Agreement) من الطرف الآخر، وهذا حال الحاسوب الذي لا يتكلم STP أصلاً، يرجع إلى الانتقال البطيء بمؤقت Forward delay فيستغرق المدة نفسها تقريباً.

هذا التأخير يسبب مشكلات حقيقية: الحاسوب يقلع ويرسل طلب DHCP قبل أن يصبح المنفذ جاهزاً، فيفشل الطلب ويأخذ الجهاز عنواناً ذاتياً (APIPA) من `169.254.0.0/16`، أو تنتهي مهلة الإقلاع عبر الشبكة (PXE).

**PortFast** يحل ذلك بتعريف المنفذ على أنه **منفذ حافة (Edge port)**، فينتقل إلى **Forwarding فوراً** عند تشغيل الوصلة، متخطياً مرحلتي الانتظار. ويحقق فائدتين إضافيتين:

- **لا يولّد تغيرات في الطوبولوجيا (TC):** إطفاء الحاسوب وتشغيله لا يجعل السويتشات تمسح جداول MAC، وهذا مهم في شبكة فيها مئات الأجهزة التي تُطفأ وتُشغَّل يومياً.
- **لا يشارك في عملية Sync** في آلية Proposal/Agreement، فلا يُحجب مؤقتاً عند تقارب RSTP.

لكن PortFast **لا يوقف STP على المنفذ**: ما زال المنفذ يرسل BPDUs، وإذا استقبل BPDU فإنه **يفقد صفة الحافة فوراً** ويعود منفذاً عادياً يشارك في الحسابات. هذه حماية مدمجة، لكنها ليست كافية وحدها، ولذلك يقترن PortFast دائماً بـ BPDU guard (الموضوع 2.5.d).

**طرق التفعيل:**

| الأمر | المكان | الأثر |
|---|---|---|
| `spanning-tree portfast` | واجهة | يفعّل PortFast على منفذ Access |
| `spanning-tree portfast trunk` | واجهة | يفعّله على منفذ Trunk نحو خادم أو Hypervisor أو نقطة وصول |
| `spanning-tree portfast default` | عام | يفعّله على **كل منافذ Access** دفعة واحدة |
| `spanning-tree portfast disable` | واجهة | يستثني منفذاً من التفعيل العام |

ملاحظة: في إصدارات IOS الأحدث (مثل IOS 15.2(2)E وما بعده وبعض إصدارات IOS XE) تأخذ هذه الأوامر الكلمة `edge`: على الواجهة `spanning-tree portfast edge` و`spanning-tree portfast edge trunk`، وعاماً `spanning-tree portfast edge default` و`spanning-tree portfast edge bpduguard default`. والمعنى نفسه، وتختلف الصيغة المقبولة والصيغة التي تظهر في `show running-config` بحسب الإصدار، فاستخدم `?` للتأكد.

**أين لا تستخدمه؟** لا تفعّل PortFast أبداً على منفذ نحو سويتش أو Hub أو جسر، لأن المنفذ سيمرر فوراً قبل أن يكتشف STP الحلقة، فتنشأ عاصفة بث قصيرة على الأقل.

#### مثال عملي

تفعيل PortFast على منفذ الحاسوب `Gi1/0/5` (مخرجات تمثيلية للتحذير):

```text
SW1(config)# interface GigabitEthernet1/0/5
SW1(config-if)# spanning-tree portfast
%Warning: portfast should only be enabled on ports connected to a single
 host. Connecting hubs, concentrators, switches, bridges, etc... to this
 interface  when portfast is enabled, can cause temporary bridging loops.
 Use with CAUTION

%Portfast has been configured on GigabitEthernet1/0/5 but will only
 have effect when the interface is in a non-trunking mode.
SW1(config-if)# end
SW1# show spanning-tree interface GigabitEthernet1/0/5 portfast
VLAN0010            enabled
SW1# show spanning-tree vlan 10 | include Gi1/0/5
Gi1/0/5             Desg FWD 4         128.5    P2p Edge
```

كلمة `Edge` في عمود Type تؤكد أن المنفذ يعمل كمنفذ حافة.

**المقارنة الزمنية عند تشغيل الحاسوب:**

| السيناريو | الزمن حتى يمرر المنفذ البيانات |
|---|---|
| منفذ دون PortFast، والطرف لا يرد بـ Agreement | نحو 30 ثانية (15 + 15) |
| منفذ PortFast | فوراً بعد صعود الوصلة |

**التفعيل العام مع الاستثناء:** في سويتش وصول من 48 منفذاً، أسرع طريقة هي `spanning-tree portfast default` ثم `spanning-tree portfast disable` على منافذ الـ Uplink إن كانت في وضع Access، أما منافذ الـ Trunk فلا يشملها الأمر العام أصلاً.

#### الأخطاء الشائعة

- **تفعيل PortFast على منفذ نحو سويتش آخر**، فتنشأ حلقة مؤقتة عند التشغيل.
- **الظن أن PortFast يوقف STP على المنفذ.** المنفذ ما زال يرسل BPDUs ويفقد الصفة عند استقبالها.
- **تفعيل `spanning-tree portfast` على منفذ Trunk** وتوقع أن يعمل، بينما المطلوب `spanning-tree portfast trunk`.
- **ترك منافذ المستخدمين دون PortFast**، ثم الشكوى من فشل DHCP بعد الإقلاع.
- **تفعيل PortFast دون BPDU guard** على منافذ يستطيع المستخدمون الوصول إليها.

#### استكشاف الأعطال

1. جهاز يحصل على عنوان `169.254.x.x` بعد الإقلاع ثم يعمل لاحقاً: تحقق من PortFast بـ `show spanning-tree interface <if> portfast`.
2. `show spanning-tree vlan <id>`: هل يظهر `Edge` بجانب المنفذ؟ إذا اختفت، فربما استقبل المنفذ BPDU.
3. `show spanning-tree summary`: يبين هل `Portfast Default` مفعّل عاماً.
4. `show spanning-tree interface <if> detail`: عدد BPDUs المستقبلة على منفذ حافة يجب أن يكون صفراً.
5. تغيرات طوبولوجيا كثيرة في `show spanning-tree detail` مصدرها منافذ مستخدمين تعني غياب PortFast عنها.

#### نقاط مهمة للامتحان

- PortFast يجعل المنفذ **Edge** فينتقل إلى **Forwarding فوراً**، ولا يولّد تغيرات طوبولوجيا.
- يُستخدم فقط على منافذ نحو **جهاز طرفي واحد** (أو خادم/Hypervisor بـ `portfast trunk`).
- `spanning-tree portfast default` العام يشمل **منافذ Access فقط**.
- منفذ PortFast يستقبل BPDU **يفقد صفة الحافة** ويعود منفذاً عادياً.
- يظهر في المخرجات بكلمة `Edge` في عمود Type.

#### أسئلة مراجعة

1. ما المشكلة التي يحلها PortFast على منافذ الحواسيب؟
   <details><summary>الإجابة</summary>تأخير نحو 30 ثانية قبل أن يمرر المنفذ البيانات، وهو ما يسبب فشل طلبات DHCP أو الإقلاع عبر الشبكة.</details>
2. ماذا يحدث لمنفذ PortFast إذا استقبل BPDU، دون وجود ميزات حماية أخرى؟
   <details><summary>الإجابة</summary>يفقد صفة الحافة ويعود منفذاً عادياً يشارك في حسابات STP.</details>
3. هل يشمل الأمر `spanning-tree portfast default` منافذ الـ Trunk؟
   <details><summary>الإجابة</summary>لا، يشمل منافذ Access فقط. منافذ الـ Trunk تحتاج `spanning-tree portfast trunk` على كل واجهة.</details>
4. لماذا يقلل PortFast من مسح جداول MAC في الشبكة؟
   <details><summary>الإجابة</summary>لأن تغير حالة منفذ حافة لا يُعد تغيراً في الطوبولوجيا، فلا تُرسل BPDUs بعلامة TC عند تشغيل الأجهزة وإطفائها.</details>
5. منفذ متصل بخادم افتراضي يحمل عدة VLANs. كيف تجعله يمرر فوراً؟
   <details><summary>الإجابة</summary>بالأمر `spanning-tree portfast trunk` على الواجهة، مع التأكد من أن الخادم لا يقوم بجسر الإطارات بين منافذه.</details>

#### اللابات وبنك الأسئلة

- [لاب 08-01: Rapid PVST+ Root Tuning, PortFast, BPDU Guard and Root Guard](../../../ccna/08-stp-and-etherchannel/labs/ccna-lab-08-01-rapid-pvst-tuning/README.md) — المستوى الأساسي.
- [لاب 03-02: Access-Port Standards, Storm Control and MAC Address Table Management](../../../ccna/03-ethernet-and-switching/labs/ccna-lab-03-02-interface-tuning-storm-control/README.md) — المستوى المتوسط.
- [لاب 03-03: Err-Disabled Ports, Violation Handling and MAC Flapping Investigation](../../../ccna/03-ethernet-and-switching/labs/ccna-lab-03-03-errdisable-mac-flapping/README.md) — المستوى المتقدم.
- [لاب 08-03: Redundant Layer 2 Design - Failure Drills and Latent-Fault Analysis](../../../ccna/08-stp-and-etherchannel/labs/ccna-lab-08-03-l2-failure-analysis/README.md) — المستوى المتقدم.
- [بنك أسئلة الموضوع 2.5.c](../../../questions/ccna-200-301-v1.1/2.5.c.yaml) — 20 سؤالاً، ويمكن حلها في [محاكي الامتحانات](../../../exam/index.html) من «اختبار موضوع».
- [وحدة CCNA 08: STP وEtherChannel](../../../ccna/08-stp-and-etherchannel/README.md) للشرح الكامل بالإنجليزية.

<a id="topic-2.5.d"></a>
### 2.5.d — ميزات حماية STP: Root guard وLoop guard وBPDU filter وBPDU guard (Root guard, loop guard, BPDU filter, and BPDU guard)

#### الشرح

STP يثق بأي BPDU تصله، وهذا يفتح الباب لمشكلات: سويتش جديد بأولوية منخفضة يسرق الجذر، أو مستخدم يوصل سويتشاً صغيراً بمنفذ مكتبه، أو وصلة ألياف تعطل اتجاه واحد منها فيتوقف وصول BPDUs ويظن السويتش أن الطريق خالٍ فيفتح حلقة. تقدم Cisco أربع ميزات للحماية، لكل منها مكانها:

**1. BPDU guard.** يُفعَّل على منافذ الحافة (PortFast). إذا استقبل المنفذ **أي BPDU**، يضعه السويتش فوراً في حالة **err-disabled** (مطفأ بسبب خطأ). المنطق: منفذ حاسوب لا يجب أن يسمع BPDU أبداً، فإن سمعها فهناك سويتش غير مصرح به. التفعيل على الواجهة بـ `spanning-tree bpduguard enable`، أو عاماً على كل منافذ PortFast بـ `spanning-tree portfast bpduguard default`. يعود المنفذ إما يدوياً بـ `shutdown` ثم `no shutdown`، أو تلقائياً إذا فُعّل `errdisable recovery cause bpduguard` مع مؤقت `errdisable recovery interval <ثوان>` (الافتراضي 300 ثانية).

**2. BPDU filter.** يمنع إرسال BPDUs واستقبالها، وله سلوكان مختلفان جداً:

- **على الواجهة** (`spanning-tree bpdufilter enable`): المنفذ لا يرسل ولا يعالج أي BPDU، أي أن **STP معطل فعلياً** عليه. خطير، لأن وصل سويتش به قد ينشئ حلقة دائمة.
- **عاماً** (`spanning-tree portfast bpdufilter default`): يطبق فقط على منافذ PortFast العاملة. المنفذ يرسل بضع BPDUs عند صعوده ثم يتوقف، وإذا استقبل BPDU **يفقد صفة PortFast والفلتر** ويعود منفذاً عادياً. أكثر أماناً من صيغة الواجهة.

**3. Root guard.** يُفعَّل على المنافذ **المعيَّنة** التي لا يجب أبداً أن يأتي منها الجذر، مثل منافذ سويتشات التوزيع المتجهة نحو سويتشات الوصول، أو المنافذ نحو شبكة عميل. إذا وصلت BPDU **أفضل (Superior)** من الجذر الحالي، يضع المنفذ في حالة **root-inconsistent** فيحجبه، ويعود **تلقائياً** عندما تتوقف تلك BPDUs. الأمر: `spanning-tree guard root`.

**4. Loop guard.** يُفعَّل على المنافذ **غير المعيَّنة** (Root وAlternate) بين السويتشات. المشكلة التي يعالجها: إذا توقفت BPDUs عن الوصول إلى منفذ Alternate بسبب عطل باتجاه واحد (Unidirectional link)، فإن STP العادي يظن أن الطريق صار حراً ويجعل المنفذ معيَّناً ويمرر، فتنشأ حلقة. مع Loop guard، يذهب المنفذ إلى حالة **loop-inconsistent** محجوباً بدلاً من ذلك، ويعود تلقائياً حين تعود BPDUs. الأمر على الواجهة `spanning-tree guard loop`، أو عاماً `spanning-tree loopguard default`. ولا يمكن تفعيل Root guard وLoop guard معاً على المنفذ نفسه.

| الميزة | أين تُفعَّل | المحفّز | ردة الفعل | العودة |
|---|---|---|---|---|
| BPDU guard | منافذ الحافة | استقبال أي BPDU | err-disabled | يدوية أو errdisable recovery |
| BPDU filter (واجهة) | منافذ مختارة بعناية | — | لا إرسال ولا استقبال BPDU | — |
| BPDU filter (عام) | منافذ PortFast | استقبال BPDU | يفقد PortFast والفلتر | تلقائية |
| Root guard | منافذ معيَّنة نحو الأطراف | BPDU أفضل | root-inconsistent (محجوب) | تلقائية عند توقف BPDU الأفضل |
| Loop guard | منافذ Root وAlternate | توقف وصول BPDUs | loop-inconsistent (محجوب) | تلقائية عند عودة BPDUs |

#### مثال عملي

مستخدم وصل سويتشاً منزلياً بمنفذ `Gi1/0/5` المحمي بـ BPDU guard (مخرجات تمثيلية):

```text
SW1(config)# interface GigabitEthernet1/0/5
SW1(config-if)# spanning-tree portfast
SW1(config-if)# spanning-tree bpduguard enable
...
%SPANTREE-2-BLOCK_BPDUGUARD: Received BPDU on port Gi1/0/5 with BPDU Guard enabled. Disabling port.
%PM-4-ERR_DISABLE: bpduguard error detected on Gi1/0/5, putting Gi1/0/5 in err-disable state
SW1# show interfaces status err-disabled
Port      Name               Status       Reason               Err-disabled Vlans
Gi1/0/5                      err-disabled bpduguard
```

بعد إزالة السويتش المخالف:

```text
SW1(config)# interface GigabitEthernet1/0/5
SW1(config-if)# shutdown
SW1(config-if)# no shutdown
```

أو الاسترداد التلقائي بعد 5 دقائق:

```text
SW1(config)# errdisable recovery cause bpduguard
SW1(config)# errdisable recovery interval 300
```

**Root guard على سويتش التوزيع** في المنفذ النازل نحو سويتش وصول أعلن نفسه جذراً بالخطأ:

```text
DSW1(config)# interface GigabitEthernet1/0/10
DSW1(config-if)# spanning-tree guard root
...
%SPANTREE-2-ROOTGUARD_BLOCK: Root guard blocking port GigabitEthernet1/0/10 on VLAN0010.
DSW1# show spanning-tree inconsistentports

Name                 Interface                Inconsistency
-------------------- ------------------------ ------------------
VLAN0010             GigabitEthernet1/0/10    Root Inconsistent

Number of inconsistent ports (segments) in the system : 1
```

بمجرد تصحيح أولوية سويتش الوصول، تتوقف BPDUs الأفضل ويعود المنفذ إلى العمل دون تدخل.

#### الأخطاء الشائعة

- **وضع Root guard على المنفذ الجذري** لسويتش الوصول، فيُحجب الطريق الشرعي إلى الجذر.
- **استخدام BPDU filter على الواجهة لـ «إسكات» التحذيرات**، فيتعطل STP وتنشأ حلقة عند أول خطأ توصيل.
- **انتظار عودة منفذ BPDU guard تلقائياً** دون تفعيل errdisable recovery.
- **إعادة تشغيل المنفذ قبل إزالة الجهاز المخالف**، فيعود err-disabled فوراً.
- **الخلط بين ردتي الفعل:** BPDU guard يطفئ المنفذ (err-disabled)، أما Root guard وLoop guard فيحجبانه مؤقتاً ويبقى `up`.

#### استكشاف الأعطال

1. `show interfaces status err-disabled`: يكشف المنافذ المطفأة وسبب ذلك (`bpduguard`).
2. `show errdisable recovery`: هل الاسترداد التلقائي مفعّل لهذا السبب، وكم بقي من المؤقت؟
3. `show spanning-tree inconsistentports`: يعرض المنافذ المحجوبة بسبب Root guard أو Loop guard أو عدم تطابق الـ Native VLAN.
4. `show spanning-tree summary`: يعرض الميزات المفعّلة عاماً (BPDU guard default، Loopguard default، BPDU filter default).
5. `show spanning-tree interface <if> detail`: يبين الميزات المفعّلة على منفذ معين وعدد BPDUs المرسلة والمستقبلة.

#### نقاط مهمة للامتحان

- **BPDU guard:** على منافذ PortFast، أي BPDU تعني **err-disabled**.
- **Root guard:** على المنافذ المعيَّنة، BPDU أفضل تعني **root-inconsistent** مع عودة تلقائية.
- **Loop guard:** على منافذ Root/Alternate، توقف BPDUs يعني **loop-inconsistent** بدلاً من فتح حلقة.
- **BPDU filter على الواجهة يعطل STP عملياً**، وصيغته العامة تطبق على منافذ PortFast وتلغى عند استقبال BPDU.
- الاسترداد من err-disabled: `shutdown`/`no shutdown` أو `errdisable recovery cause bpduguard` (المؤقت الافتراضي 300 ثانية).

#### أسئلة مراجعة

1. ما الفرق في ردة الفعل بين BPDU guard وRoot guard؟
   <details><summary>الإجابة</summary>BPDU guard يطفئ المنفذ في حالة err-disabled عند أي BPDU، ويحتاج استرداداً. Root guard يحجب المنفذ فقط في حالة root-inconsistent عند BPDU أفضل، ويعود تلقائياً.</details>
2. على أي منافذ يُفعَّل Loop guard، ولماذا؟
   <details><summary>الإجابة</summary>على منافذ Root وAlternate بين السويتشات، لأنها المنافذ التي قد تتحول خطأً إلى معيَّنة إذا توقفت BPDUs بسبب وصلة معطلة في اتجاه واحد.</details>
3. لماذا تعد صيغة BPDU filter على الواجهة خطيرة؟
   <details><summary>الإجابة</summary>لأنها توقف إرسال BPDUs ومعالجتها كلياً، فلا يكتشف STP الحلقة إذا وُصل سويتش بالمنفذ.</details>
4. منفذ في حالة err-disabled بسبب BPDU guard، ولم يُفعَّل أي استرداد. كيف تعيده؟
   <details><summary>الإجابة</summary>بإزالة الجهاز المخالف ثم `shutdown` و`no shutdown` على الواجهة.</details>
5. أين تضع Root guard في شبكة من طبقتين (توزيع ووصول) جذرها في سويتش التوزيع؟
   <details><summary>الإجابة</summary>على منافذ سويتش التوزيع النازلة نحو سويتشات الوصول، لأنه لا ينبغي أن يأتي منها جذر أفضل.</details>

#### اللابات وبنك الأسئلة

- [لاب 08-01: Rapid PVST+ Root Tuning, PortFast, BPDU Guard and Root Guard](../../../ccna/08-stp-and-etherchannel/labs/ccna-lab-08-01-rapid-pvst-tuning/README.md) — المستوى الأساسي.
- [لاب 03-02: Access-Port Standards, Storm Control and MAC Address Table Management](../../../ccna/03-ethernet-and-switching/labs/ccna-lab-03-02-interface-tuning-storm-control/README.md) — المستوى المتوسط.
- [لاب 03-03: Err-Disabled Ports, Violation Handling and MAC Flapping Investigation](../../../ccna/03-ethernet-and-switching/labs/ccna-lab-03-03-errdisable-mac-flapping/README.md) — المستوى المتقدم.
- [لاب 08-03: Redundant Layer 2 Design - Failure Drills and Latent-Fault Analysis](../../../ccna/08-stp-and-etherchannel/labs/ccna-lab-08-03-l2-failure-analysis/README.md) — المستوى المتقدم.
- [بنك أسئلة الموضوع 2.5.d](../../../questions/ccna-200-301-v1.1/2.5.d.yaml) — 20 سؤالاً، ويمكن حلها في [محاكي الامتحانات](../../../exam/index.html) من «اختبار موضوع».
- [وحدة CCNA 08: STP وEtherChannel](../../../ccna/08-stp-and-etherchannel/README.md) للشرح الكامل بالإنجليزية.

<a id="topic-2.6"></a>
### 2.6 — معماريات Cisco اللاسلكية وأوضاع نقاط الوصول (Describe Cisco Wireless Architectures and AP modes)

#### الشرح

**نقطة الوصول (Access Point – AP)** هي الجسر بين العملاء اللاسلكيين والشبكة السلكية. والسؤال المعماري هو: أين تعيش «العقلية» التي تدير الإعدادات والأمان والتجوال والترددات؟ تقدم Cisco عدة إجابات:

**1. المعمارية المستقلة (Autonomous).** كل AP جهاز قائم بذاته، يحمل إعداده الكامل (SSIDs وVLANs وكلمات المرور)، ويُدار منفرداً عبر CLI أو واجهة ويب. مناسبة لمكتب صغير فيه نقطة أو نقطتان، لكنها لا تتوسع: تغيير كلمة مرور الشبكة في 50 نقطة يعني 50 عملية إعداد، والتجوال بين النقاط وتنسيق القنوات يدويان. وعادة يوصل الـ AP المستقل بمنفذ Trunk إذا خدم أكثر من VLAN.

**2. المعمارية المركزية بالمتحكم (Controller-based / Split-MAC).** النقاط هنا **خفيفة (Lightweight AP – LAP)** لا تحمل إعداداً دائماً، وتعمل مع **متحكم الشبكة اللاسلكية (Wireless LAN Controller – WLC)**. تنقسم وظائف طبقة MAC في 802.11 بين الطرفين، ولهذا تسمى **Split-MAC**:

| يبقى على الـ AP (الوظائف الآنية) | ينتقل إلى الـ WLC (وظائف الإدارة) |
|---|---|
| إرسال إشارات Beacon والرد على Probe | المصادقة وربط العملاء (Association) |
| إرسال الإقرارات (ACK) وإعادة الإرسال | إدارة التجوال (Roaming) بين النقاط |
| التشفير وفك التشفير على الهواء | إدارة الترددات: القنوات والقدرة (RRM) |
| ترتيب الإطارات وأولوياتها في الوقت الحقيقي | سياسات الأمان والـ QoS وربط الـ SSID بالـ VLAN |

يتواصل الطرفان بنفق **CAPWAP (Control And Provisioning of Wireless Access Points)** عبر **UDP 5246 للتحكم** (مشفر بـ DTLS) و**UDP 5247 للبيانات**. تكتشف النقطة عنوان المتحكم بإحدى الطرق: بث محلي في شبكتها الفرعية، أو **خيار DHCP رقم 43**، أو استعلام DNS عن الاسم `CISCO-CAPWAP-CONTROLLER.<domain>`، أو من ذاكرتها لمتحكم انضمت إليه سابقاً. المتحكم قد يكون جهازاً مستقلاً (مثل Catalyst 9800 أو طرازات AireOS الأقدم)، أو مدمجاً في نقطة وصول بما يسمى **EWC (Embedded Wireless Controller)** للمواقع الصغيرة.

**3. المعمارية السحابية (Cloud-based).** مثل منصة Meraki: كل نقطة تتصل عبر الإنترنت بلوحة تحكم سحابية تُدار منها الإعدادات والمراقبة والتحديثات، بينما **حركة العملاء لا تمر بالسحابة** بل تخرج محلياً. مناسبة للمؤسسات الموزعة بلا فريق تقني في كل فرع.

**4. الفروع مع متحكم مركزي (FlexConnect).** إدارة مركزية من WLC في المقر الرئيسي، مع **تحويل محلي (Local switching)** لحركة العملاء في الفرع حتى لا تعبر الـ WAN. وإذا انقطع الاتصال بالمتحكم يستمر العملاء الحاليون في العمل.

**أوضاع نقاط الوصول الخفيفة (AP modes):**

| الوضع | ماذا يفعل | يخدم العملاء؟ |
|---|---|---|
| Local | الوضع الافتراضي؛ كل حركة العملاء داخل نفق CAPWAP إلى الـ WLC، ويقضي وقتاً قصيراً في مسح القنوات الأخرى | نعم |
| FlexConnect | تحويل محلي لحركة العملاء إلى VLANs في الفرع، ويتحمل انقطاع الـ WAN | نعم |
| Monitor | يمسح كل القنوات لكشف النقاط الدخيلة (Rogue) وأنظمة IDS وتحديد المواقع | لا |
| Sniffer | يلتقط إطارات 802.11 على قناة محددة ويرسلها إلى جهاز تحليل مثل Wireshark | لا |
| Rogue Detector | يراقب الشبكة السلكية لمطابقة عناوين النقاط الدخيلة المكتشفة لاسلكياً | لا |
| SE-Connect | يحول النقطة إلى محلل طيف (Spectrum analyzer) لاكتشاف التداخل غير الـ Wi-Fi | لا |
| Bridge / Mesh | يربط نقاطاً لاسلكياً ببعضها أو يربط مبنيين، ويمكن أن يخدم العملاء | حسب التصميم |
| Flex+Bridge | الجمع بين FlexConnect والشبكة المتداخلة (Mesh) | نعم |

#### مثال عملي

**تصميم لمؤسسة بمقر رئيسي وثلاثة فروع ومستودع:**

| الموقع | الحاجة | المعمارية / الوضع المختار | السبب |
|---|---|---|---|
| المقر (200 نقطة) | إدارة موحدة وتجوال سلس | WLC Catalyst 9800 + نقاط في وضع Local | الحركة محلية في الحرم أصلاً |
| الفروع الثلاثة | استمرار العمل إذا انقطعت الـ WAN | FlexConnect مع تحويل محلي | لا تعبر حركة العملاء الـ WAN |
| مستودع مفتوح دون كابلات | ربط مبنى بعيد | نقاط في وضع Bridge/Mesh | لا توجد بنية سلكية |
| نقطتان مخصصتان في المقر | كشف النقاط الدخيلة باستمرار | وضع Monitor | مسح كامل للقنوات دون خدمة عملاء |

**مسار انضمام نقطة خفيفة (Packet walk-through):**

1. تحصل النقطة على الطاقة عبر PoE وتقلع.
2. تطلب عنواناً بـ DHCP في VLAN الإدارة `10.10.50.0/24`، ويرد الخادم بخيار 43 يحمل عنوان المتحكم `10.10.99.10`.
3. ترسل طلب CAPWAP Discovery إلى المتحكم على UDP 5246، فيرد.
4. تبني النقطة جلسة DTLS مع المتحكم، ويتحقق الطرفان من الشهادات (ولذلك يجب أن يكون الوقت صحيحاً).
5. ترسل Join Request، فيرسل المتحكم الإعداد، وقد يطلب تحديث البرنامج.
6. تبدأ النقطة بث الـ SSIDs، وتمر حركة العملاء في نفق البيانات على UDP 5247.

#### الأخطاء الشائعة

- **الظن أن الحركة في المعمارية السحابية تمر بالسحابة.** الإدارة فقط هي السحابية.
- **حجب UDP 5246 و5247 بقائمة تحكم** بين النقاط والمتحكم، فلا تنضم النقاط.
- **وضع نقطة في Monitor ثم الاستغراب من عدم ظهور الـ SSID.**
- **الخلط بين FlexConnect والوضع Local** من ناحية مسار البيانات.
- **عكس توزيع وظائف Split-MAC**، مثل نسبة إدارة الترددات إلى النقطة.

#### استكشاف الأعطال

1. نقطة لا تنضم: هل تحصل على عنوان IP؟ تحقق من DHCP وخيار 43 أو سجل DNS.
2. هل يصل المتحكم من شبكة النقطة؟ اختبر التوجيه وقوائم التحكم على UDP 5246/5247.
3. على Catalyst 9800 استخدم `show ap summary` و`show wireless stats ap join summary` لمعرفة حالة الانضمام وسبب الفشل.
4. فشل DTLS غالباً سببه وقت خاطئ على المتحكم؛ تحقق من NTP.
5. عملاء الفرع ينقطعون مع انقطاع الـ WAN: تأكد أن النقطة في وضع FlexConnect وأن التحويل المحلي مفعّل على الـ WLAN.

#### نقاط مهمة للامتحان

- المعماريات: **Autonomous** وController-based (**Split-MAC**) و**Cloud-based** (مثل Meraki) وFlexConnect للفروع وEWC المدمج.
- CAPWAP: **UDP 5246 للتحكم (DTLS)** و**UDP 5247 للبيانات**.
- الوضع الافتراضي للنقطة الخفيفة **Local**، وكل حركة العملاء فيه تمر بالـ WLC.
- Monitor وSniffer وRogue Detector وSE-Connect **لا تخدم العملاء**.
- اكتشاف المتحكم: بث محلي، **DHCP option 43**، DNS `CISCO-CAPWAP-CONTROLLER`، أو متحكم معروف سابقاً.

#### أسئلة مراجعة

1. أي وظيفة تبقى على النقطة في معمارية Split-MAC: إرسال Beacon أم إدارة التجوال؟
   <details><summary>الإجابة</summary>إرسال Beacon، لأنه وظيفة آنية. أما التجوال فيديره المتحكم.</details>
2. فرع بعيد يجب أن يستمر عملاؤه في الوصول إلى الخادم المحلي إذا انقطعت الـ WAN. أي وضع تختار؟
   <details><summary>الإجابة</summary>FlexConnect مع التحويل المحلي.</details>
3. ما وظيفة الوضع Sniffer؟
   <details><summary>الإجابة</summary>التقاط إطارات 802.11 على قناة محددة وإرسالها إلى جهاز يشغّل أداة تحليل مثل Wireshark.</details>
4. ما المنفذان المستخدمان في CAPWAP، وأيهما مشفر افتراضياً؟
   <details><summary>الإجابة</summary>UDP 5246 للتحكم وهو مشفر بـ DTLS دائماً، وUDP 5247 للبيانات وتشفيره اختياري.</details>
5. ما الفرق الأساسي بين المعمارية المستقلة والسحابية من ناحية الإدارة؟
   <details><summary>الإجابة</summary>في المستقلة تُدار كل نقطة منفردة بإعدادها الخاص، وفي السحابية تُدار كل النقاط من لوحة تحكم مركزية على الإنترنت.</details>

#### اللابات وبنك الأسئلة

- [لاب 11-01: WLC-based WLAN with WPA2/WPA3-PSK and an 802.1X enterprise SSID](../../../ccna/11-wireless-networking/labs/ccna-lab-11-01-wlc-wlan-wpa2-wpa3/README.md) — المستوى الأساسي.
- [لاب 11-02: Campus WLC Integration - LAG, DHCP Relay, AP Groups, Guest Isolation and a FlexConnect Branch](../../../ccna/11-wireless-networking/labs/ccna-lab-11-02-campus-wlc-integration/README.md) — المستوى المتوسط.
- [لاب 11-03: Wireless Troubleshooting - AP Join, VLAN Mapping, RADIUS/802.1X and Guest Isolation Faults](../../../ccna/11-wireless-networking/labs/ccna-lab-11-03-wireless-troubleshooting/README.md) — المستوى المتقدم.
- [بنك أسئلة الموضوع 2.6](../../../questions/ccna-200-301-v1.1/2.6.yaml) — 20 سؤالاً، ويمكن حلها في [محاكي الامتحانات](../../../exam/index.html) من «اختبار موضوع».
- [وحدة CCNA 11: الشبكات اللاسلكية](../../../ccna/11-wireless-networking/README.md) للشرح الكامل بالإنجليزية.

<a id="topic-2.7"></a>
### 2.7 — التوصيلات الفيزيائية لمكونات الشبكة اللاسلكية (Describe physical infrastructure connections of WLAN components (AP, WLC, access/trunk ports, and LAG))

#### الشرح

الشبكة اللاسلكية تعتمد في النهاية على الشبكة السلكية. فكل نقطة وصول موصولة بمنفذ سويتش، وكل متحكم موصول بسويتش، وطريقة إعداد هذه المنافذ تعتمد على **مسار حركة العملاء**: هل تدخل الشبكة السلكية عند النقطة، أم عند المتحكم؟

**توصيل نقاط الوصول:**

- **نقطة خفيفة في وضع Local:** كل حركة العملاء مغلفة داخل CAPWAP ومتجهة إلى المتحكم، فلا ترى الشبكة السلكية إلا عنوان IP النقطة نفسها. لذلك يكفي **منفذ Access** في VLAN إدارة النقاط.
- **نقطة في وضع FlexConnect مع التحويل المحلي:** النقطة نفسها تضع حركة العملاء في VLANs مختلفة، فتحتاج **منفذ Trunk** تكون فيه الـ **Native VLAN هي VLAN إدارة النقطة** (لأن النقطة ترسل حركتها الخاصة دون وسم)، والـ VLANs المسموح بها هي VLANs العملاء.
- **نقطة مستقلة (Autonomous) بأكثر من SSID:** هي أيضاً تحول الحركة بنفسها، فتحتاج **Trunk**.

**الطاقة عبر الإيثرنت (PoE)** هي الطريقة المعتادة لتغذية النقاط، فلا حاجة لمقبس كهرباء في السقف:

| المعيار | الاسم | القدرة عند منفذ السويتش |
|---|---|---|
| 802.3af | PoE | 15.4 واط |
| 802.3at | PoE+ | 30 واط |
| 802.3bt Type 3 | UPOE / PoE++ | 60 واط |
| 802.3bt Type 4 | PoE++ | 90 واط |

النقاط الحديثة متعددة الراديوهات تحتاج غالباً PoE+ أو أكثر، وإلا عملت بقدرات منقوصة. ويجب حساب **ميزانية الطاقة (Power budget)** للسويتش كله، لا لكل منفذ فقط.

**توصيل المتحكم (WLC):** المتحكم يحمل حركة كل العملاء من كل الـ VLANs، إضافة إلى الإدارة، فيوصل دائماً بـ **منفذ Trunk**. للمتحكم أنواع من المنافذ الفعلية:

- **منافذ نظام التوزيع (Distribution System ports):** المنافذ الأساسية التي تحمل الإدارة وحركة العملاء والـ CAPWAP، وتوصل بـ Trunk.
- **منفذ الخدمة (Service port):** للإدارة خارج النطاق (Out-of-band) وللاسترداد، ولا يحمل حركة عملاء، ويوصل بمنفذ Access.
- **منفذ التكرار (Redundancy port):** لربط متحكمين في وضع التوفر العالي (HA SSO).
- **منفذ الـ Console:** للإعداد الأولي.

وعلى المستوى المنطقي، تربط وحدات AireOS كل WLAN بـ **واجهة ديناميكية (Dynamic interface)**، وهي VLAN وعنوان IP على المتحكم، وتوجد **واجهة الإدارة (Management interface)** التي تنضم إليها النقاط، و**الواجهة الافتراضية (Virtual interface)** المستخدمة في إعادة التوجيه لصفحات الويب وDHCP relay، وتُعطى عادة عنواناً غير قابل للتوجيه مثل `192.0.2.1`.

**تجميع الوصلات (LAG)** على المتحكم يجمع منافذ نظام التوزيع في وصلة منطقية واحدة للسعة والتحمل، تماماً مثل EtherChannel. النقطة الحاسمة للامتحان: متحكمات **AireOS لا تتفاوض بـ LACP ولا PAgP**، فيجب أن يكون الطرف المقابل على السويتش **`channel-group <n> mode on`**. أما متحكمات Catalyst 9800 (بنظام IOS XE) فتدعم LACP إلى جانب الوضع الثابت `on`. ومع LAG تمر كل الحركة على الوصلة المجمعة، فإذا سقط منفذ استمرت الخدمة على الباقي.

```mermaid
graph LR
  AP1["AP وضع Local"] -- "Access: VLAN 50 + PoE+" --> SW1["سويتش وصول"]
  AP2["AP وضع FlexConnect"] -- "Trunk: native 50, VLANs 10,20" --> SW2["سويتش الفرع"]
  SW1 -- Trunk --> DSW["سويتش التوزيع"]
  DSW -- "LAG mode on: Po10 Trunk" --> WLC["WLC AireOS"]
```

#### مثال عملي

**منفذ نقطة في وضع Local:**

```text
SW1(config)# interface GigabitEthernet1/0/10
SW1(config-if)# description AP-LOCAL-FLOOR2
SW1(config-if)# switchport mode access
SW1(config-if)# switchport access vlan 50
SW1(config-if)# spanning-tree portfast
SW1(config-if)# power inline auto
```

**منفذ نقطة FlexConnect في فرع:**

```text
BR-SW1(config)# interface GigabitEthernet1/0/10
BR-SW1(config-if)# description AP-FLEX
BR-SW1(config-if)# switchport mode trunk
BR-SW1(config-if)# switchport trunk native vlan 50
BR-SW1(config-if)# switchport trunk allowed vlan 10,20,50
BR-SW1(config-if)# spanning-tree portfast trunk
```

**LAG نحو متحكم AireOS على منفذين:**

```text
DSW1(config)# interface range GigabitEthernet1/0/1 - 2
DSW1(config-if-range)# description WLC-DS-PORTS
DSW1(config-if-range)# switchport mode trunk
DSW1(config-if-range)# switchport trunk allowed vlan 10,20,30,99
DSW1(config-if-range)# channel-group 10 mode on
DSW1(config-if-range)# end
DSW1# show etherchannel summary | include Po10
10     Po10(SU)         -        Gi1/0/1(P)  Gi1/0/2(P)
```

عمود البروتوكول `-` يعني أنه لا يوجد تفاوض، وهذا هو المطلوب مع AireOS.

**حساب ميزانية PoE:** سويتش وصول ميزانيته 370 واط، وكل نقطة تحتاج حتى 30 واط عند المنفذ (PoE+). أقصى عدد نقاط بالقدرة الكاملة = 370 ÷ 30 = 12 نقطة (360 واط)، والنقطة الثالثة عشرة قد لا تحصل على قدرتها الكاملة.

#### الأخطاء الشائعة

- **منفذ Access لنقطة FlexConnect بتحويل محلي**، فتصل حركة العملاء موسومة إلى منفذ لا يقبلها.
- **Native VLAN خاطئة على منفذ نقطة FlexConnect**، فلا تحصل النقطة على عنوان ولا تنضم.
- **`channel-group mode active` نحو متحكم AireOS**، فلا تتكون القناة لأن المتحكم لا يتكلم LACP.
- **نسيان VLANs العملاء في قائمة السماح** على الـ Trunk نحو المتحكم.
- **تجاهل ميزانية PoE**، فتعمل النقاط بنصف قدراتها أو لا تقلع.

#### استكشاف الأعطال

1. `show power inline`: هل تحصل النقطة على الطاقة؟ وكم بقي من ميزانية السويتش؟
2. `show interfaces <if> switchport`: هل منفذ النقطة Access أو Trunk حسب الوضع؟ وما الـ Native VLAN؟
3. `show cdp neighbors` أو `show lldp neighbors`: هل يرى السويتش النقطة؟ وكثير من النقاط تتفاوض على الطاقة عبرهما.
4. `show etherchannel summary`: هل قناة المتحكم `SU` والأعضاء `P`؟ إذا ظهرت `I` أو `s` فتحقق من الوضع `on`.
5. `show interfaces trunk` على وصلة المتحكم: VLANs الإدارة والعملاء مسموح بها ونشطة.

#### نقاط مهمة للامتحان

- نقطة **Local**: منفذ **Access**. نقطة **FlexConnect** بتحويل محلي أو **Autonomous** متعددة الـ SSIDs: منفذ **Trunk**.
- في Trunk النقطة، الـ **Native VLAN = VLAN إدارة النقطة**.
- المتحكم يوصل بـ **Trunk** عبر منافذ نظام التوزيع، ومنفذ الخدمة للإدارة خارج النطاق.
- **LAG على AireOS = `channel-group mode on`**، دون LACP أو PAgP.
- PoE: 802.3af 15.4 واط، 802.3at 30 واط، 802.3bt حتى 90 واط.

#### أسئلة مراجعة

1. لماذا يكفي منفذ Access لنقطة في وضع Local رغم أنها تخدم عدة SSIDs في VLANs مختلفة؟
   <details><summary>الإجابة</summary>لأن حركة كل العملاء مغلفة في نفق CAPWAP نحو المتحكم، والمتحكم هو الذي يضعها في الـ VLANs. السويتش لا يرى إلا حركة النقطة نفسها في VLAN واحدة.</details>
2. ما وضع EtherChannel المطلوب على السويتش نحو متحكم AireOS يستخدم LAG؟
   <details><summary>الإجابة</summary>`channel-group <n> mode on`، لأن AireOS لا يدعم LACP ولا PAgP.</details>
3. ما الـ Native VLAN التي يجب ضبطها على منفذ نقطة FlexConnect؟
   <details><summary>الإجابة</summary>VLAN إدارة النقطة، لأن النقطة ترسل حركتها الخاصة (ومنها CAPWAP) دون وسم.</details>
4. ما الفرق بين منفذ الخدمة ومنافذ نظام التوزيع على المتحكم؟
   <details><summary>الإجابة</summary>منفذ الخدمة للإدارة خارج النطاق ولا يحمل حركة عملاء، ومنافذ نظام التوزيع تحمل الإدارة وحركة العملاء وCAPWAP عبر Trunk.</details>
5. سويتش ميزانيته 740 واط. كم نقطة PoE+ بقدرة 30 واط يمكن تغذيتها بالكامل؟
   <details><summary>الإجابة</summary>740 ÷ 30 = 24 نقطة (720 واط)، ويبقى 20 واطاً غير كافية لنقطة إضافية بالقدرة الكاملة.</details>

#### اللابات وبنك الأسئلة

- [لاب 11-01: WLC-based WLAN with WPA2/WPA3-PSK and an 802.1X enterprise SSID](../../../ccna/11-wireless-networking/labs/ccna-lab-11-01-wlc-wlan-wpa2-wpa3/README.md) — المستوى الأساسي.
- [لاب 11-02: Campus WLC Integration - LAG, DHCP Relay, AP Groups, Guest Isolation and a FlexConnect Branch](../../../ccna/11-wireless-networking/labs/ccna-lab-11-02-campus-wlc-integration/README.md) — المستوى المتوسط.
- [لاب 11-03: Wireless Troubleshooting - AP Join, VLAN Mapping, RADIUS/802.1X and Guest Isolation Faults](../../../ccna/11-wireless-networking/labs/ccna-lab-11-03-wireless-troubleshooting/README.md) — المستوى المتقدم.
- [بنك أسئلة الموضوع 2.7](../../../questions/ccna-200-301-v1.1/2.7.yaml) — 20 سؤالاً، ويمكن حلها في [محاكي الامتحانات](../../../exam/index.html) من «اختبار موضوع».
- [وحدة CCNA 11: الشبكات اللاسلكية](../../../ccna/11-wireless-networking/README.md) للشرح الكامل بالإنجليزية.

<a id="topic-2.8"></a>
### 2.8 — طرق الوصول لإدارة أجهزة الشبكة (Describe network device management access (Telnet, SSH, HTTP, HTTPS, console, TACACS+/RADIUS, and cloud managed))

#### الشرح

إدارة الراوتر أو السويتش تتم بإحدى طريقتين كبيرتين: **داخل النطاق (In-band)**، أي عبر الشبكة نفسها التي يخدمها الجهاز، و**خارج النطاق (Out-of-band)**، أي عبر مسار منفصل لا يتأثر بأعطال الشبكة. ويغطي هذا الهدف سبع طرق:

**1. منفذ الـ Console.** اتصال فعلي مباشر بكابل Rollover أو USB من حاسوب ببرنامج طرفية. الإعداد المعتاد: **9600 bps، 8 بتات بيانات، دون Parity، بت توقف واحد، دون تحكم بالتدفق**. هو الطريق الوحيد قبل إعداد أي عنوان IP، وطريق الاسترداد عند فقدان الوصول الشبكي أو كلمة المرور. يُحمى بـ `line console 0` مع `login` وكلمة مرور أو `login local`. وتستخدم مزودات الـ Console (Terminal servers) لإدارة خارج النطاق عن بعد.

**2. Telnet.** وصول نصي عن بعد عبر **TCP 23** إلى خطوط **VTY** (Virtual Terminal). كل شيء فيه **نص صريح (Plaintext)**، بما في ذلك اسم المستخدم وكلمة المرور، فيمكن التقاطه بأي محلل حزم. لا يُستخدم في الشبكات الحقيقية إلا في المختبر.

**3. SSH (Secure Shell).** البديل الآمن لـ Telnet على **TCP 22**، يشفر الجلسة كاملة ويتحقق من هوية الجهاز. يحتاج اسم مضيف ونطاقاً ومفاتيح RSA ومستخدماً محلياً أو AAA، والنسخة المطلوبة هي **SSHv2** (التفاصيل في الموضوع 4.8). نحصر خطوط VTY عليه بالأمر `transport input ssh`.

**4. HTTP وHTTPS.** واجهة إدارة رسومية عبر المتصفح (WebUI في IOS XE). **HTTP على TCP 80** غير مشفر، و**HTTPS على TCP 443** مشفر بـ TLS. التفعيل بـ `ip http server` و`ip http secure-server`، والممارسة الجيدة إيقاف HTTP بـ `no ip http server` والإبقاء على HTTPS فقط إذا احتجت الواجهة. كما تعتمد واجهات البرمجة مثل RESTCONF على HTTPS.

**5 و6. TACACS+ وRADIUS.** بدلاً من حسابات محلية على كل جهاز، يستخدم إطار **AAA (Authentication, Authorization, Accounting)** خادماً مركزياً: **المصادقة** (من أنت؟)، **التفويض** (ماذا يحق لك؟)، **المحاسبة** (ماذا فعلت؟). يُفعَّل بالأمر `aaa new-model`.

| الخاصية | TACACS+ | RADIUS |
|---|---|---|
| المنشأ | Cisco (موثّق الآن في RFC 8907) | معيار مفتوح من IETF (RFC 2865) |
| النقل | TCP 49 | UDP 1812 (مصادقة وتفويض) و1813 (محاسبة)، وفي الأجهزة القديمة 1645 و1646 |
| التشفير | يشفر **جسم الرسالة كاملاً** | يشفر **كلمة المرور فقط** |
| فصل وظائف AAA | يفصل المصادقة عن التفويض عن المحاسبة | يجمع المصادقة والتفويض في رد واحد |
| تفويض الأوامر فرادى | نعم، أمر بأمر | محدود |
| الاستخدام الأشيع | إدارة أجهزة الشبكة (Device administration) | وصول المستخدمين إلى الشبكة: 802.1X وVPN والوايرلس |

ومن المهم إبقاء **طريقة احتياطية محلية** (`local`) في قائمة المصادقة، حتى تدخل الجهاز إذا تعطل الخادم.

**7. الإدارة السحابية (Cloud managed).** الجهاز يتصل بنفسه بشكل صادر (Outbound) بلوحة تحكم على الإنترنت، مثل Meraki، فتُدار منها الإعدادات والتحديثات والمراقبة لآلاف الأجهزة دون الدخول إلى كل جهاز. ميزتها البساطة وعدم الحاجة لفتح منافذ واردة، وعيبها الاعتماد على الاتصال بالإنترنت وعلى المزود.

#### مثال عملي

إدارة راوتر بـ SSH مع مصادقة عبر TACACS+، واحتياط محلي، وتأمين الـ Console، وتعطيل HTTP (يُفترض أن متطلبات SSH من اسم نطاق ومفاتيح RSA مضبوطة كما في الموضوع 4.8):

```text
R1(config)# username netadmin privilege 15 secret CHANGE_ME_LAB_ONLY
R1(config)# aaa new-model
R1(config)# tacacs server TAC1
R1(config-server-tacacs)# address ipv4 10.10.99.50
R1(config-server-tacacs)# key CHANGE_ME_LAB_ONLY
R1(config-server-tacacs)# exit
R1(config)# aaa authentication login VTY-AUTH group tacacs+ local
R1(config)# aaa authorization exec VTY-AUTH group tacacs+ local
R1(config)# line vty 0 4
R1(config-line)# login authentication VTY-AUTH
R1(config-line)# authorization exec VTY-AUTH
R1(config-line)# transport input ssh
R1(config-line)# line console 0
R1(config-line)# login authentication default
R1(config-line)# exec-timeout 10 0
R1(config-line)# exit
R1(config)# aaa authentication login default local
R1(config)# no ip http server
R1(config)# ip http secure-server
```

التحقق (مخرجات تمثيلية):

```text
R1# show users
    Line       User       Host(s)              Idle       Location
*  0 con 0                idle                 00:00:00
 866 vty 0     netadmin   idle                 00:00:12 10.10.99.25
R1# show tacacs | include Server address|Server Status
 Server address: 10.10.99.50
 Server Status: Alive
```

القائمة `group tacacs+ local` تعني: جرّب خادم TACACS+ أولاً، فإن **لم يرد** فاستخدم الحساب المحلي. أما إذا رد الخادم برفض، فلا تُجرب الطريقة المحلية.

#### الأخطاء الشائعة

- **ترك `transport input telnet ssh` أو `all`** على خطوط VTY، فيبقى Telnet مفتوحاً.
- **`aaa new-model` دون قوائم مصادقة ودون مستخدم محلي**، فتغلق على نفسك الوصول.
- **غياب الطريقة `local` الاحتياطية**، فيتعذر الدخول عند تعطل الخادم.
- **الاعتقاد أن RADIUS يشفر الجلسة كاملة**؛ هو يشفر كلمة المرور فقط.
- **تشغيل HTTP غير المشفر** للواجهة الرسومية.
- **إهمال تأمين الـ Console** لأنه «فعلي»؛ أي شخص يصل إلى الخزانة يصل إلى الجهاز.

#### استكشاف الأعطال

1. `show line` و`show running-config | section line vty`: ما البروتوكولات المسموح بها، وما طريقة المصادقة؟
2. `show ip ssh`: هل SSH مفعّل ونسخته 2؟
3. `show tacacs` أو `show aaa servers`: هل الخادم `Alive`؟ وهل يصله الراوتر بـ `ping`؟
4. `debug aaa authentication` في المختبر لمعرفة الطريقة التي جُربت والنتيجة.
5. تحقق من تطابق المفتاح المشترك (Key) بين الجهاز والخادم، فعدم تطابقه يظهر كفشل مصادقة رغم صحة كلمة المرور.
6. `show ip http server status`: هل HTTP وHTTPS مفعّلان كما تريد؟

#### نقاط مهمة للامتحان

- Telnet **TCP 23 نص صريح**، SSH **TCP 22 مشفر**، HTTP **TCP 80**، HTTPS **TCP 443**.
- Console افتراضياً: **9600 baud، 8 بتات، دون Parity، بت توقف واحد**.
- TACACS+: **TCP 49**، يشفر الرسالة كاملة، يفصل وظائف AAA، مثالي لإدارة الأجهزة.
- RADIUS: **UDP 1812/1813**، يشفر كلمة المرور فقط، يجمع المصادقة والتفويض، مثالي لوصول المستخدمين.
- الإدارة السحابية: الجهاز يتصل صادراً بلوحة سحابية مثل Meraki.
- `transport input ssh` على خطوط VTY يمنع Telnet.

#### أسئلة مراجعة

1. لماذا يُفضَّل TACACS+ على RADIUS لإدارة أجهزة الشبكة؟
   <details><summary>الإجابة</summary>لأنه يشفر الرسالة كاملة، ويفصل التفويض عن المصادقة، ويسمح بتفويض كل أمر على حدة وتسجيله.</details>
2. ما إعدادات برنامج الطرفية الافتراضية للاتصال بمنفذ Console؟
   <details><summary>الإجابة</summary>9600 bps، 8 بتات بيانات، دون Parity، بت توقف واحد، دون تحكم بالتدفق.</details>
3. في القائمة `aaa authentication login VTY-AUTH group tacacs+ local`، متى تُستخدم الحسابات المحلية؟
   <details><summary>الإجابة</summary>فقط إذا لم يرد أي خادم TACACS+ (خطأ في الاتصال). إذا رد الخادم برفض، يُرفض الدخول.</details>
4. ما المنافذ التي يستخدمها RADIUS؟
   <details><summary>الإجابة</summary>UDP 1812 للمصادقة والتفويض وUDP 1813 للمحاسبة.</details>
5. ما الميزة الأمنية للإدارة السحابية من ناحية جدار الحماية؟
   <details><summary>الإجابة</summary>أن الجهاز يبدأ الاتصال صادراً نحو السحابة، فلا حاجة لفتح منافذ إدارة واردة من الإنترنت إليه.</details>

#### اللابات وبنك الأسئلة

- [لاب 20-01: Initial router setup and verification: CLI, addressing, hardening, SSH and CDP/LLDP](../../../ccna/20-router-fundamentals/labs/ccna-lab-20-01-initial-router-setup/README.md) — المستوى الأساسي.
- [لاب 14-02: Centralised AAA with RADIUS, local fallback, SSH hardening and 802.1X port authentication](../../../ccna/14-network-security-fundamentals/labs/ccna-lab-14-02-aaa-radius-8021x/README.md) — المستوى المتوسط.
- [لاب 15-03: Management-plane outage recovery: lost SSH, broken NTP, syslog and SNMP, config-register and password recovery](../../../ccna/15-device-management/labs/ccna-lab-15-03-mgmt-plane-outage-recovery/README.md) — المستوى المتقدم.
- [لاب 20-03: Router boot and recovery fault hunt: configuration register, lost startup-config, interface and SSH faults](../../../ccna/20-router-fundamentals/labs/ccna-lab-20-03-boot-and-recovery-faults/README.md) — المستوى المتقدم.
- [بنك أسئلة الموضوع 2.8](../../../questions/ccna-200-301-v1.1/2.8.yaml) — 20 سؤالاً، ويمكن حلها في [محاكي الامتحانات](../../../exam/index.html) من «اختبار موضوع».
- [وحدة CCNA 15: إدارة الأجهزة](../../../ccna/15-device-management/README.md) للشرح الكامل بالإنجليزية.

<a id="topic-2.9"></a>
### 2.9 — قراءة إعدادات الشبكة اللاسلكية في واجهة المتحكم الرسومية (Interpret the wireless LAN GUI configuration for client connectivity, such as WLAN creation, security settings, QoS profiles, and advanced settings)

#### الشرح

المطلوب في هذا الهدف أن تفهم شاشات المتحكم الرسومية (GUI) وتعرف أين يُضبط كل إعداد يؤثر في اتصال العميل. سنشرح تبويبات متحكم **AireOS** الشائعة في الأسئلة، ثم نربطها بنموذج **Catalyst 9800**.

**إنشاء الشبكة اللاسلكية (WLAN creation).** من قائمة WLANs نختار إنشاء شبكة جديدة ونحدد:

- **Profile Name:** اسم داخلي للإعداد على المتحكم.
- **SSID:** الاسم الذي يراه المستخدمون، وطوله حتى 32 حرفاً.
- **WLAN ID:** رقم تعريف الشبكة على المتحكم.

ثم تظهر تبويبات الإعداد:

**تبويب General:**

- **Status:** تفعيل الشبكة. الشبكة المنشأة حديثاً تكون معطلة حتى تُفعَّل.
- **Radio Policy:** النطاقات التي تُبث عليها (كل النطاقات، أو 2.4 جيجاهرتز فقط، أو 5 جيجاهرتز فقط...).
- **Interface/Interface Group:** الواجهة الديناميكية، أي **الـ VLAN التي يوضع فيها العملاء**. هذا هو ربط الـ SSID بالـ VLAN.
- **Broadcast SSID:** هل يظهر الاسم في إشارات Beacon.

**تبويب Security:**

- **Layer 2:** طريقة الأمان في طبقة الوصول. الخيارات الأساسية:
  - **WPA2 أو WPA3 مع PSK/SAE (Personal):** مفتاح مشترك واحد. في WPA2 تكون العبارة من 8 إلى 63 حرفاً، وفي WPA3-Personal تُستبدل آلية PSK بـ **SAE** المقاومة لهجمات التخمين دون اتصال.
  - **WPA2 أو WPA3 مع 802.1X (Enterprise):** لكل مستخدم هويته، والمصادقة على خادم RADIUS.
  - التشفير المعتمد **AES (CCMP)**، أما TKIP فقديم. وفي WPA3 تكون **حماية إطارات الإدارة (PMF)** إلزامية.
- **Layer 3:** مثل **Web authentication** لصفحة دخول الضيوف (Captive portal).
- **AAA Servers:** اختيار خوادم RADIUS للمصادقة والمحاسبة عند استخدام 802.1X.

**تبويب QoS:** يحدد **ملف جودة الخدمة (QoS profile)** للشبكة، أي السقف الأعلى لأولوية حركتها:

| الملف | الاستخدام |
|---|---|
| Platinum | الصوت |
| Gold | الفيديو |
| Silver | أفضل جهد (Best effort)، وهو **الافتراضي** |
| Bronze | الخلفية، مثل شبكة الضيوف |

ويضبط فيه أيضاً **WMM (Wi-Fi Multimedia)** بقيم Disabled أو Allowed أو Required، وهو ضروري لحركة الصوت.

**تبويب Advanced:** إعدادات تؤثر في سلوك العملاء، منها:

- **Allow AAA Override:** يسمح لخادم RADIUS بأن يحدد للمستخدم VLAN أو سياسة مختلفة عن إعداد الشبكة.
- **Session Timeout:** مدة الجلسة قبل إعادة المصادقة.
- **Client Exclusion:** حجب العميل مؤقتاً بعد محاولات مصادقة فاشلة متكررة.
- **DHCP Addr. Assignment Required:** إجبار العميل على الحصول على عنوانه من DHCP ومنع العناوين الثابتة.
- **Max Allowed Clients:** حد أقصى لعدد العملاء.
- **P2P Blocking:** منع العملاء من التواصل المباشر فيما بينهم، مفيد لشبكة الضيوف.
- **FlexConnect Local Switching:** تفعيل التحويل المحلي للشبكة على نقاط FlexConnect.

**المقابل في Catalyst 9800:** الإعداد موزع على **ملفات (Profiles)** و**وسوم (Tags)**: **WLAN profile** يحمل الـ SSID والأمان، و**Policy profile** يحمل الـ VLAN والـ QoS وقوائم التحكم ومدة الجلسة، و**Policy tag** يربط الاثنين، ثم يُسند الوسم إلى النقاط، مع **Site tag** و**RF tag** للخصائص الأخرى.

#### مثال عملي

اقرأ الإعداد التالي لشبكتين على متحكم واحد، واستنتج تجربة المستخدم:

| الإعداد | STAFF | GUEST |
|---|---|---|
| Profile Name / SSID / WLAN ID | STAFF / CORP-STAFF / 1 | GUEST / CORP-GUEST / 2 |
| General → Status | Enabled | Enabled |
| General → Interface | `staff` (VLAN 10، `10.10.10.0/24`) | `guest` (VLAN 30، `10.10.30.0/24`) |
| Security → Layer 2 | WPA2 + WPA3، AES، AKM: 802.1X | WPA2، AES، AKM: PSK `CHANGE_ME_LAB_ONLY` |
| Security → AAA Servers | RADIUS `10.10.99.60` | — |
| QoS → Profile | Gold، WMM Allowed | Bronze |
| Advanced → AAA Override | Enabled | Disabled |
| Advanced → P2P Blocking | Disabled | Drop |
| Advanced → DHCP Required | — | Enabled |

**القراءة:**

- الموظف يدخل باسمه وكلمة مروره عبر 802.1X، ويتحقق منه خادم RADIUS، ويوضع في VLAN 10. ولأن AAA Override مفعّل، يمكن للخادم وضع مستخدمي الإدارة المالية في VLAN أخرى.
- الضيف يدخل بمفتاح مشترك، ويوضع في VLAN 30 بأولوية منخفضة، ولا يرى أجهزة الضيوف الآخرين، ولا يستطيع استخدام عنوان ثابت.
- إذا اشتكى ضيف من أن الشبكة تظهر لكنه لا يتصل، فأول ما تفحصه هو الـ PSK في Security → Layer 2.

#### الأخطاء الشائعة

- **نسيان تفعيل Status** بعد إنشاء الشبكة، فلا يظهر الـ SSID.
- **ربط الشبكة بواجهة VLAN خاطئة**، فيحصل العملاء على عناوين من شبكة غير مقصودة أو لا يحصلون على أي عنوان.
- **اختيار 802.1X دون تحديد خادم RADIUS** أو مع عدم تطابق المفتاح المشترك.
- **وضع الصوت في ملف Silver أو تعطيل WMM**، فتتقطع المكالمات.
- **الخلط بين Profile Name والـ SSID.**
- **تفعيل DHCP Required** على شبكة فيها أجهزة بعناوين ثابتة مثل الماسحات اللاسلكية.

#### استكشاف الأعطال

1. الـ SSID لا يظهر: تحقق من Status، وRadio Policy، وBroadcast SSID، وأن النقاط منضمة ومسندة إليها الشبكة (في 9800: Policy tag).
2. العميل يتصل ولا يحصل على عنوان: تحقق من الواجهة/الـ VLAN في General، ومن أن الـ VLAN مسموح بها على الـ Trunk نحو المتحكم، ومن DHCP relay.
3. فشل المصادقة: راجع Layer 2 (PSK أو 802.1X)، ثم اتصال المتحكم بخادم RADIUS وتطابق المفتاح، ثم Client Exclusion.
4. ضعف جودة الصوت: راجع ملف QoS (Platinum) وإعداد WMM.
5. في المتحكم يمكن مراجعة صفحة تفاصيل العميل (Client details) لمعرفة الحالة: مرحلة المصادقة، والـ VLAN، والعنوان.

#### نقاط مهمة للامتحان

- **Interface في تبويب General = الـ VLAN التي يوضع فيها العملاء.**
- ملفات QoS: **Platinum صوت، Gold فيديو، Silver افتراضي، Bronze خلفية**.
- WPA2/WPA3 **Personal** = PSK/SAE، و**Enterprise** = 802.1X مع RADIUS؛ التشفير AES-CCMP، وWPA3 يفرض PMF.
- **AAA Override** يسمح لخادم RADIUS بتغيير الـ VLAN أو السياسة لكل مستخدم.
- في Catalyst 9800: WLAN profile + Policy profile + **Policy tag** يربطهما.

#### أسئلة مراجعة

1. أي تبويب في واجهة AireOS يحدد الـ VLAN التي يوضع فيها عملاء الشبكة؟
   <details><summary>الإجابة</summary>تبويب General، من حقل Interface/Interface Group.</details>
2. ما ملف QoS المناسب لشبكة هواتف لاسلكية؟
   <details><summary>الإجابة</summary>Platinum، مع تفعيل WMM.</details>
3. ما فائدة P2P Blocking في شبكة الضيوف؟
   <details><summary>الإجابة</summary>يمنع أجهزة الضيوف من التواصل المباشر فيما بينها، فيقلل خطر انتقال الهجمات بينهم.</details>
4. ما الفرق بين WPA3-Personal وWPA3-Enterprise من ناحية المصادقة؟
   <details><summary>الإجابة</summary>Personal يستخدم كلمة مرور مشتركة مع آلية SAE، وEnterprise يستخدم 802.1X بهوية مستقلة لكل مستخدم يتحقق منها خادم RADIUS.</details>
5. في Catalyst 9800، أي عنصر يربط WLAN profile بـ Policy profile؟
   <details><summary>الإجابة</summary>الـ Policy tag، ثم يُسند الوسم إلى نقاط الوصول.</details>

#### اللابات وبنك الأسئلة

- [لاب 11-01: WLC-based WLAN with WPA2/WPA3-PSK and an 802.1X enterprise SSID](../../../ccna/11-wireless-networking/labs/ccna-lab-11-01-wlc-wlan-wpa2-wpa3/README.md) — المستوى الأساسي.
- [لاب 11-02: Campus WLC Integration - LAG, DHCP Relay, AP Groups, Guest Isolation and a FlexConnect Branch](../../../ccna/11-wireless-networking/labs/ccna-lab-11-02-campus-wlc-integration/README.md) — المستوى المتوسط.
- [لاب 11-03: Wireless Troubleshooting - AP Join, VLAN Mapping, RADIUS/802.1X and Guest Isolation Faults](../../../ccna/11-wireless-networking/labs/ccna-lab-11-03-wireless-troubleshooting/README.md) — المستوى المتقدم.
- [بنك أسئلة الموضوع 2.9](../../../questions/ccna-200-301-v1.1/2.9.yaml) — 20 سؤالاً، ويمكن حلها في [محاكي الامتحانات](../../../exam/index.html) من «اختبار موضوع».
- [وحدة CCNA 11: الشبكات اللاسلكية](../../../ccna/11-wireless-networking/README.md) للشرح الكامل بالإنجليزية.
