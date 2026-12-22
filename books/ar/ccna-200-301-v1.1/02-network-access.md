## الفصل 2 — الوصول إلى الشبكة (Network Access)

يغطي هذا الفصل المجال الرسمي 2.0، ووزنه 20% من الامتحان: شبكات VLAN والـ Trunk، وبروتوكولات الاكتشاف CDP وLLDP، وتجميع الـ Ports بتقنية EtherChannel، وبروتوكول Spanning Tree بنسخته Rapid PVST+، ومعماريات الـ Wireless، وطرق إدارة الأجهزة.

<a id="topic-2.1.a"></a>
### 2.1.a — منافذ الوصول للبيانات والصوت (Access ports (data and voice))

#### الشرح

**الـ VLAN** تقسيم منطقي لـ Switch واحد أو لعدة Switches إلى Broadcast domains منفصلة. الـ Frame الذي يدخل من Port في VLAN 10 لا يخرج إلا من Ports تنتمي إلى VLAN 10، حتى لو كانت كل الـ Ports على الجهاز نفسه. لذلك يحتاج جهازان في شبكتي VLAN مختلفتين إلى Router أو Switch طبقة ثالثة كي يتواصلا.

**الـ Access port** هو الـ Port الذي يتصل بجهاز طرفي مثل حاسوب أو طابعة. ينتمي هذا الـ Port إلى Data VLAN واحدة فقط، ويرسل الـ Frames ويستقبلها **Untagged**، فالجهاز الطرفي لا يعرف أصلاً أنه داخل VLAN. الـ Switch هو الذي يتذكر أن هذا الـ Port ينتمي إلى VLAN 10، ويضيف الـ Tag إذا احتاج إلى نقل الـ Frame عبر Trunk Link إلى Switch آخر.

نطاق VLAN **العادي (Normal range)** الذي يطلبه هذا الهدف هو من 1 إلى 1005. منها VLAN 1 الافتراضية، والأرقام من 1002 إلى 1005 محجوزة لتقنيات قديمة ولا يمكن حذفها أو استخدامها. أما **النطاق الممتد (Extended range)** فمن 1006 إلى 4094.

| النطاق | الأرقام | ملاحظات |
|---|---|---|
| الـ Default VLAN | 1 | موجودة دائماً ولا تُحذف |
| النطاق العادي | 2 – 1001 | للاستخدام العام، وهو مجال هذا الهدف |
| محجوزة | 1002 – 1005 | لتقنيات Token Ring وFDDI القديمة، لا تُحذف ولا تُستخدم |
| النطاق الممتد | 1006 – 4094 | لا ينشرها VTPv1/v2، وتشترط أجهزة كثيرة الوضع الشفاف (Transparent) أو VTPv3 لإنشائها |

يحفظ الـ Switch شبكات VLAN ذات النطاق العادي في ملف منفصل اسمه `vlan.dat` في الـ Flash، وليس في ملف الإعداد الجاري فقط، لذلك قد تبقى بعد مسح الإعداد بالأمر `erase startup-config` إذا لم يُحذف هذا الملف.

**شبكة الصوت (Voice VLAN)** حالة خاصة: الهاتف الشبكي (IP Phone) يحتوي في داخله على Switch صغير بثلاثة Ports، واحد نحو الـ Switch وواحد للحاسوب المتصل خلفه وواحد داخلي للهاتف نفسه. بذلك يحمل الـ Port الواحد على الـ Switch نوعين من الحركة:

- حركة الحاسوب، وتسير Untagged في **شبكة البيانات (Data VLAN)** المحددة بالأمر `switchport access vlan`.
- حركة الهاتف، وتسير Tagged بـ Tag 802.1Q في **الـ Voice VLAN** المحددة بالأمر `switchport voice vlan`، ويضع الهاتف عادةً قيمة الأولوية CoS 5 في الـ Tag حتى تعاملها الشبكة معاملة تفضيلية.

كيف يعرف الهاتف رقم الـ Voice VLAN؟ يخبره الـ Switch عبر بروتوكول **CDP** (أو LLDP-MED مع الهواتف غير التابعة لـ Cisco). ورغم وجود Tag على حركة الهاتف، يبقى الـ Port في نظر Cisco **Access Port** وليس Trunk، ويظهر في الأمر `show interfaces trunk` فقط إذا جعلته Trunk فعلاً.

خطوات الإعداد الصحيحة لأي Access Port: أنشئ الـ VLAN وسمّها، ثم ثبّت الـ Port في وضع الوصول بالأمر `switchport mode access` حتى يتوقف التفاوض الديناميكي على الـ Trunk (DTP)، ثم اربطه بالـ VLAN، وأضف الـ Voice VLAN إذا كان عليه هاتف. التثبيت مهم أمنياً: الـ Port المتروك في وضعه الديناميكي قد يتحول إلى Trunk إذا وصله شخص بجهاز يتفاوض.

#### مثال عملي

Switch في مكتب: VLAN 10 للبيانات باسم DATA، وVLAN 110 للصوت باسم VOICE، والـ Port `Gi1/0/5` عليه هاتف وخلفه حاسوب.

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

المخرجات تمثيلية مختصرة. لاحظ ثلاثة أسطر: `Operational Mode: static access` تعني أن الـ Port وصول فعلاً، و`Negotiation of Trunking: Off` تعني أن DTP متوقف، و`Voice VLAN: 110` تؤكد إعداد الصوت. وفي `show vlan brief` سيظهر الـ Port `Gi1/0/5` تحت VLAN 10 وتحت VLAN 110 كذلك.

#### الأخطاء الشائعة

- **ربط الـ Port بـ VLAN غير موجودة.** يُنشئ IOS الـ VLAN تلقائياً في هذه الحالة برسالة `% Access VLAN does not exist. Creating vlan 30`، فيبدو الإعداد صحيحاً، لكن الـ VLAN الجديدة لا تكون مسموحاً بها على كل الـ Trunk Links إذا كانت قوائم السماح محددة يدوياً.
- **ترك الـ Port دون `switchport mode access`.** يعمل الـ Port اليوم، لكنه قابل للتفاوض على Trunk غداً.
- **عكس الأمرين:** وضع رقم الصوت في `switchport access vlan` ورقم البيانات في `switchport voice vlan`، فيحصل الحاسوب على عنوان من شبكة الهواتف.
- **تعطيل CDP على الـ Port الموصول بالهاتف** دون بديل LLDP-MED، فلا يعرف الهاتف الـ Voice VLAN.
- **الظن أن الـ Access Port يمكنه حمل شبكتي VLAN للبيانات.** هذا غير ممكن، والمطلوب حينها Trunk Link.

#### استكشاف الأعطال

1. `show vlan brief`: هل الـ VLAN موجودة وحالتها `active`؟ وهل الـ Port مذكور تحتها؟ الـ Port الذي هو Trunk لا يظهر في هذا الجدول أصلاً.
2. `show interfaces <if> switchport`: قارن `Administrative Mode` بـ `Operational Mode`، وتأكد من رقم `Access Mode VLAN` و`Voice VLAN`.
3. `show interfaces status`: عمود Vlan يجب أن يطابق التصميم، وإذا ظهرت الحالة `err-disabled` فالمشكلة في ميزة أمنية وليست في الـ VLAN.
4. على الهاتف أو بالأمر `show cdp neighbors detail`: هل يرى الـ Switch الهاتف؟ وهل يحصل الهاتف على عنوان من شبكة الصوت؟
5. إذا كان الجهازان في الـ VLAN نفسها على جهازي Switch مختلفين ولا يتواصلان، انتقل إلى فحص الـ Trunk (الموضوع 2.2.a).

#### نقاط مهمة للامتحان

- الـ Access Port يحمل **Data VLAN واحدة** Untagged، ويمكن أن تضاف إليه **Voice VLAN واحدة** Tagged.
- النطاق العادي من 1 إلى 1005، والأرقام 1002 إلى 1005 محجوزة.
- `switchport mode access` يمنع التفاوض على الـ Trunk، ويظهر ذلك في `Negotiation of Trunking: Off`.
- الهاتف يعرف الـ Voice VLAN من CDP أو LLDP-MED، ويضع CoS 5 على حركته.
- `show vlan brief` لا يعرض الـ Trunk Ports، و`show interfaces switchport` هو المرجع لمعرفة الوضع التشغيلي.

#### أسئلة مراجعة

1. لديك Port عليه هاتف وحاسوب. أي الحركتين تكون Tagged على السلك بين الهاتف والـ Switch؟
   <details><summary>الإجابة</summary>حركة الهاتف فقط، وتحمل Tag برقم الـ Voice VLAN. حركة الحاسوب تمر Untagged وتنتمي إلى الـ Data VLAN.</details>
2. ما فائدة الأمر `switchport mode access` إذا كان الـ Port يعمل دونه؟
   <details><summary>الإجابة</summary>يثبّت الـ Port في وضع الوصول ويوقف تفاوض DTP، فلا يمكن لجهاز موصول أن يحوله إلى Trunk، ويظهر ذلك في السطر `Negotiation of Trunking: Off`.</details>
3. كتبت `switchport access vlan 40` ولم تكن VLAN 40 موجودة. ماذا يحدث؟
   <details><summary>الإجابة</summary>ينشئ IOS الـ VLAN 40 تلقائياً باسم افتراضي `VLAN0040` ويربط الـ Port بها، مع رسالة تنبيه بذلك.</details>
4. ما البروتوكول الذي يخبر هاتف Cisco برقم الـ Voice VLAN؟
   <details><summary>الإجابة</summary>CDP، ويمكن استخدام LLDP-MED مع هواتف الشركات الأخرى.</details>
5. في أي ملف يحفظ الـ Switch قاعدة بيانات شبكات VLAN ذات النطاق العادي؟
   <details><summary>الإجابة</summary>في الملف `vlan.dat` في الـ Flash، لذلك لا يكفي مسح `startup-config` لإزالة الـ VLANs.</details>

#### اللابات وبنك الأسئلة

- [Lab 06-01: VLANs, Access Ports and 802.1Q Trunking](../../../ccna/06-vlans-and-trunking/labs/ccna-lab-06-01-vlans-trunking/README.md) — المستوى الأساسي.
- [Lab 16-02: Structured troubleshooting basics: one fault per layer on a small routed network](../../../ccna/16-network-troubleshooting/labs/ccna-lab-16-02-layered-fault-isolation/README.md) — المستوى الأساسي.
- [Lab 03-02: Access-Port Standards, Storm Control and MAC Address Table Management](../../../ccna/03-ethernet-and-switching/labs/ccna-lab-03-02-interface-tuning-storm-control/README.md) — المستوى المتوسط.
- [Lab 06-02: VTP Domains, Voice VLAN and a Dedicated Management VLAN](../../../ccna/06-vlans-and-trunking/labs/ccna-lab-06-02-vtp-voice-management-vlan/README.md) — المستوى المتوسط.
- [Lab 02-03: End-to-End Path Failure Isolation, Layer by Layer](../../../ccna/02-osi-and-tcpip-models/labs/ccna-lab-02-03-layered-path-isolation/README.md) — المستوى المتقدم.
- [Lab 06-03: Multi-Switch VLAN and Trunk Fault Hunt](../../../ccna/06-vlans-and-trunking/labs/ccna-lab-06-03-multi-switch-vlan-fault-hunt/README.md) — المستوى المتقدم.
- [Lab 06-05: Finishing a Half-Done VLAN 1 Cutover - Audit, Fault Hunt and Runbook](../../../ccna/06-vlans-and-trunking/labs/ccna-lab-06-05-vlan1-cutover-fault-hunt/README.md) — المستوى المتقدم.
- [Lab 16-01: Structured multi-fault troubleshooting across Layers 1 to 4](../../../ccna/16-network-troubleshooting/labs/ccna-lab-16-01-multi-fault-troubleshooting/README.md) — المستوى المتقدم.
- [بنك أسئلة الموضوع 2.1.a](../../../questions/ccna-200-301-v1.1/2.1.a.yaml) — 20 سؤالاً، ويمكن حلها في [محاكي الامتحانات](../../../exam/index.html) من «اختبار موضوع».
- [وحدة CCNA 06: شبكات VLAN والـ Trunk](../../../ccna/06-vlans-and-trunking/README.md) للشرح الكامل بالإنجليزية.

<a id="topic-2.1.b"></a>
### 2.1.b — الـ VLAN الافتراضية VLAN 1 (Default VLAN)

#### الشرح

عند تشغيل Cisco Switch جديد بإعدادات المصنع، تكون كل منافذه في **VLAN 1**، وتسمى **الـ VLAN الافتراضية (Default VLAN)** واسمها `default`. هذا يعني أن الـ Switch يعمل «من العلبة» كـ Switch عادي بـ Broadcast Domain واحد، دون أي إعداد.

لـ VLAN 1 خصائص تميزها عن أي VLAN أخرى:

- **لا يمكن حذفها ولا تغيير اسمها.** محاولة `no vlan 1` ترجع رسالة خطأ.
- **هي الـ Native VLAN افتراضياً** على كل الـ Trunk Links، أي أن إطاراتها تمر Untagged 802.1Q ما لم تغيّر ذلك.
- **تستخدمها بروتوكولات التحكم في الطبقة الثانية** مثل CDP وVTP وDTP وPAgP في رسائلها على الـ Trunk، حتى لو لم يكن فيها أي مستخدم.
- **الـ Management Interface الافتراضية** على الـ Switch هي `interface Vlan1`، وهي في البداية بلا عنوان وفي حالة `shutdown` على كثير من الطرازات.

لماذا يهتم الامتحان بها؟ لأن ترك كل شيء في VLAN 1 خطر وفوضى: أي جهاز يوصل بأي Port فارغ يصبح في الشبكة نفسها مع أجهزة الإدارة، والـ Frames Untagged على الـ Trunk تفتح الباب لهجوم **الـ VLAN hopping بأسلوب الـ Double Tagging**. لذلك توصي الممارسات الجيدة بما يلي:

1. نقل كل الـ Ports الموصولة بالمستخدمين إلى Data VLANs مخصصة.
2. وضع الـ Ports غير المستخدمة في VLAN معزولة لا يوجد فيها شيء (تسمى أحياناً Parking أو Blackhole VLAN)، مع `shutdown`.
3. نقل الـ Management Interface إلى Management VLAN مستقلة، مثل VLAN 99، وإيقاف `interface Vlan1`.
4. تغيير الـ Native VLAN على الـ Trunk إلى رقم غير مستخدم، وعدم إرسال حركة مستخدمين فيها.
5. يمكن إزالة VLAN 1 من قائمة الـ VLANs المسموح بها على الـ Trunk لمنع حركة المستخدمين فيها، ويستمر الـ Switch مع ذلك في تبادل رسائل بروتوكولات التحكم.

| العنصر | الإعداد الافتراضي | الممارسة المستحسنة |
|---|---|---|
| الـ Ports الموصولة بالمستخدمين | كلها في VLAN 1 | Data VLANs حسب الوظيفة |
| الـ Ports غير المستخدمة | VLAN 1 ومفعّلة | VLAN معزولة مع `shutdown` |
| الـ Management Interface | `interface Vlan1` | `interface Vlan99` مثلاً، وإيقاف Vlan1 |
| الـ Native VLAN على الـ Trunk | 1 | رقم غير مستخدم، مثل 999 |
| قائمة السماح على الـ Trunk | 1 – 4094 | الـ VLANs المطلوبة فقط |

انتبه إلى أن «الـ Default VLAN» و«الـ Native VLAN» مفهومان مختلفان يتطابقان فقط في الإعداد الافتراضي: الأولى هي التي توضع فيها الـ Ports عند غياب الإعداد، والثانية هي التي تمر Untagged على الـ Trunk.

#### مثال عملي

Switch جديد قبل أي إعداد (مخرجات تمثيلية مختصرة):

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

بعد ذلك تُدار المنظومة من شبكة الإدارة `10.10.99.0/24`، ولا يبقى في VLAN 1 أي Port مستخدم. لاحظ أن الـ Switch في الطبقة الثانية يحتاج `ip default-gateway` كي يرد على من يديره من شبكة أخرى.

#### الأخطاء الشائعة

- **إيقاف `interface Vlan1` قبل تشغيل الـ Management Interface الجديدة** وأنت متصل عن بعد، فتنقطع جلستك.
- **نقل الـ Management Interface إلى VLAN 99 دون السماح بـ VLAN 99 على الـ Trunk** نحو الـ Router أو الـ Distribution Switch.
- **الخلط بين VLAN 1 والـ Native VLAN**: تغيير الـ Native VLAN لا ينقل الـ Ports الموجودة في VLAN 1، والعكس صحيح.
- **ترك الـ Ports الفارغة في VLAN 1 ومفعّلة**، فيدخل أي جهاز غريب إلى شبكة الأجهزة الحساسة.

#### استكشاف الأعطال

1. `show vlan brief`: ما الـ Ports التي ما زالت في VLAN 1؟ يجب أن تكون القائمة فارغة أو مقصودة.
2. `show interfaces trunk`: ما الـ Native VLAN على كل Trunk؟ وهل الـ Management VLAN في قائمة المسموح بها؟
3. `show ip interface brief | include Vlan`: هل الـ Management Interface الجديدة `up/up`؟ إذا كانت `down` فتحقق من وجود Port واحد على الأقل نشط في هذه الـ VLAN أو Trunk يحملها.
4. `show running-config | include default-gateway`: هل الـ Gateway الخاص بالإدارة مضبوط وفي الشبكة الصحيحة؟

#### نقاط مهمة للامتحان

- كل الـ Ports في VLAN 1 افتراضياً، واسمها `default`.
- VLAN 1 **لا تُحذف ولا يتغير اسمها**، وكذلك الـ VLANs من 1002 إلى 1005.
- VLAN 1 هي الـ Native VLAN الافتراضية، وتستخدمها بروتوكولات CDP وVTP وDTP وPAgP.
- الممارسة الصحيحة: لا مستخدمين ولا إدارة في VLAN 1، والـ Ports الفارغة في VLAN معزولة ومطفأة.
- الـ Switch في الطبقة الثانية يحتاج `ip default-gateway` لكي يُدار من شبكة أخرى.

#### أسئلة مراجعة

1. ما الفرق بين الـ Default VLAN والـ Native VLAN؟
   <details><summary>الإجابة</summary>الـ Default VLAN هي التي تنتمي إليها الـ Ports عند غياب أي إعداد (VLAN 1 دائماً). الـ Native VLAN هي التي تمر إطاراتها Untagged على الـ Trunk، وقيمتها الافتراضية 1 لكنها قابلة للتغيير لكل Trunk.</details>
2. لماذا لا يُنصح بإدارة الـ Switch عبر `interface Vlan1`؟
   <details><summary>الإجابة</summary>لأن VLAN 1 تحتوي افتراضياً كل الـ Ports وهي Native على الـ Trunk، فأي جهاز يوصل بـ Port غير مُعد يصل إلى شبكة الإدارة، وتزيد فرص الهجمات مثل الـ Double Tagging.</details>
3. أين يُستحسن وضع الـ Ports غير المستخدمة؟
   <details><summary>الإجابة</summary>في VLAN معزولة لا يوجد فيها أي جهاز ولا Interface للتوجيه، مع وضع الـ Ports في `shutdown`.</details>
4. ما الرسالة التي تظهر عند محاولة حذف VLAN 1؟
   <details><summary>الإجابة</summary>`%Default VLAN 1 may not be deleted.`، فهذه الـ VLAN دائمة.</details>
5. نقلت الإدارة إلى `interface Vlan99`، فصارت `up/up` لكنك لا تستطيع الوصول إليها من شبكة أخرى. ما الأمر الناقص غالباً على الـ Switch من الطبقة الثانية؟
   <details><summary>الإجابة</summary>`ip default-gateway` بعنوان الـ Router في شبكة الإدارة، لأن الـ Switch لا يوجّه ويحتاج Gateway للرد على الشبكات البعيدة.</details>

#### اللابات وبنك الأسئلة

- [Lab 06-04: The Default VLAN - Inventory, Behaviour and Migration off VLAN 1](../../../ccna/06-vlans-and-trunking/labs/ccna-lab-06-04-default-vlan-migration/README.md) — المستوى الأساسي.
- [Lab 06-02: VTP Domains, Voice VLAN and a Dedicated Management VLAN](../../../ccna/06-vlans-and-trunking/labs/ccna-lab-06-02-vtp-voice-management-vlan/README.md) — المستوى المتوسط.
- [Lab 06-05: Finishing a Half-Done VLAN 1 Cutover - Audit, Fault Hunt and Runbook](../../../ccna/06-vlans-and-trunking/labs/ccna-lab-06-05-vlan1-cutover-fault-hunt/README.md) — المستوى المتقدم.
- [بنك أسئلة الموضوع 2.1.b](../../../questions/ccna-200-301-v1.1/2.1.b.yaml) — 20 سؤالاً، ويمكن حلها في [محاكي الامتحانات](../../../exam/index.html) من «اختبار موضوع».
- [وحدة CCNA 06: شبكات VLAN والـ Trunk](../../../ccna/06-vlans-and-trunking/README.md) للشرح الكامل بالإنجليزية.

<a id="topic-2.1.c"></a>
### 2.1.c — الاتصال بين شبكات VLAN (InterVLAN connectivity)

#### الشرح

كل VLAN Broadcast Domain مستقل، ويُعطى عادةً شبكة IP فرعية مستقلة. لذلك لا يستطيع جهاز في VLAN 10 أن يرسل Frame مباشرة إلى جهاز في VLAN 20، بل يرسل الـ Packet إلى **الـ Default gateway** الخاص بشبكته، وهذا الـ Gateway هو جهاز طبقة ثالثة يقرر التوجيه. هناك ثلاث طرق شائعة لتوفير هذا الـ Gateway:

1. **Router بـ Interface مستقلة لكل VLAN.** بسيطة لكنها تستهلك Port على الـ Router وPort على الـ Switch لكل VLAN، فلا تصلح إلا لعدد صغير جداً.
2. **الـ Router على عصا (Router on a stick – ROAS).** Trunk Link واحد بين الـ Switch والـ Router، وعلى الـ Router **Subinterfaces**، لكل VLAN منها Subinterface بأمر `encapsulation dot1Q <vlan>` وعنوان IP يمثل الـ Gateway لتلك الشبكة. عيبها أن كل الحركة بين الـ VLANs تمر ذهاباً وإياباً على الـ Link الواحد.
3. **Switch من الطبقة الثالثة (Multilayer switch) مع SVI Interfaces.** لكل VLAN منها Virtual Interface ‏`interface Vlan<n>` تحمل عنوان الـ Gateway، مع تفعيل التوجيه بالأمر `ip routing`. التوجيه هنا يتم في الـ Hardware داخل الـ Switch بسرعة عالية، وهي الطريقة المعتادة في الشبكات المؤسسية. ويمكن أيضاً تحويل Port إلى **Routed port** بالأمر `no switchport` لربط الـ Switch بالـ Router مباشرة بعنوان IP.

| الطريقة | أين الـ Gateway | الإيجابيات | السلبيات |
|---|---|---|---|
| Interface على الـ Router لكل VLAN | Interface فعلية على الـ Router | بسيطة وواضحة | Port لكل VLAN، لا تتوسع |
| ROAS | Subinterfaces على Router | Port واحد، رخيصة للفروع الصغيرة | Link واحد يحمل الحركة ذهاباً وإياباً |
| Switch طبقة ثالثة (SVI) | `interface Vlan<n>` | سرعة عالية في الـ Hardware، تتوسع لعشرات الـ VLANs | تحتاج Switch يدعم التوجيه |

لكي تكون SVI Interface في حالة `up/up` يجب أن تتحقق شروط: أن تكون الـ VLAN موجودة في قاعدة بيانات الـ Switch، وأن يوجد Port واحد على الأقل نشط في تلك الـ VLAN (Access Port أو Trunk يحملها وفي حالة Forwarding)، وألا تكون الـ Interface نفسها في `shutdown`.

على الـ Router في طريقة ROAS، الـ Subinterface التي تخدم الـ Native VLAN تحتاج الكلمة `native` في أمر الـ Encapsulation (`encapsulation dot1Q 99 native`) حتى تقبل الـ Frames غير الـ Tagged، أو يوضع عنوانها على الـ Main Interface نفسها.

#### مثال عملي

**ROAS على الـ Router R1** مع VLAN 10 (`192.168.10.0/24`) وVLAN 20 (`192.168.20.0/24`):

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

المخرجات تمثيلية مختصرة (حُذفت منها أسطر المسارات المحلية `L` لعناوين الـ Interfaces). ويجب أن يكون الـ Port المقابل على الـ Switch في وضع Trunk يسمح بـ VLAN 10 و20.

**الطريقة نفسها على Switch طبقة ثالثة DSW1:**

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

**مسار الـ Packet:** الحاسوب `192.168.10.25` يريد `192.168.20.40`. يرى أن الوجهة خارج شبكته، فيرسل طلب ARP عن بوابته `192.168.10.1`، ثم يرسل الـ Frame إلى عنوان MAC الخاص بالـ SVI. يزيل الـ Switch الـ Layer 2 Header، ويبحث في الـ Routing Table فيجد `192.168.20.0/24` متصلة على Vlan20، فيحل عنوان MAC للوجهة بـ ARP في VLAN 20، ويبني Frame جديداً ويرسله، مع إنقاص قيمة TTL بواحد.

#### الأخطاء الشائعة

- **نسيان `ip routing`** على الـ Switch من الطبقة الثالثة: الـ Interfaces `up` لكن لا توجيه بين الشبكات.
- **رقم خطأ في `encapsulation dot1Q`** على الـ Subinterface، فتصل الـ Frames الـ Tagged بـ VLAN 20 إلى Interface تنتظر الـ Tag 30.
- **الـ Port على الـ Switch نحو الـ Router في وضع Access** بدلاً من Trunk، فلا تصل إلا VLAN واحدة.
- **Gateway خاطئة على الأجهزة** أو Mask مختلف، فيرسل الجهاز ARP مباشرة عن جهاز في شبكة أخرى.
- **SVI في حالة `down`** لأن الـ VLAN غير موجودة أو لا يوجد فيها Port نشط.

#### استكشاف الأعطال

1. من الجهاز: هل يصل `ping` إلى بوابته؟ إذا لم يصل فالمشكلة في الطبقة الثانية (VLAN أو Trunk) أو في العنوان.
2. على الـ Router: `show ip interface brief` و`show vlans` (يعرض الـ Subinterfaces وأرقام الـ VLAN المرتبطة بها).
3. على الـ Switch: `show interfaces trunk` للتأكد من أن الـ VLANs مسموح بها ونشطة على الـ Link نحو الـ Router.
4. على الـ Switch من الطبقة الثالثة: `show ip route` يجب أن يعرض كل الشبكات كـ `C`، و`show running-config | include ip routing`.
5. اختبر من الـ Gateway نفسه: `ping 192.168.20.40 source Vlan10` يفصل بين مشكلة التوجيه ومشكلة الجهاز.

#### نقاط مهمة للامتحان

- الأجهزة في VLANs مختلفة تحتاج **جهاز طبقة ثالثة**، وكل VLAN شبكة IP فرعية مستقلة.
- في ROAS: `encapsulation dot1Q <vlan>` على كل Subinterface، والكلمة `native` للـ Subinterface الخاصة بالـ Native VLAN.
- على الـ Switch من الطبقة الثالثة: `ip routing` ثم SVI Interfaces، و`no switchport` لتحويل Port إلى Routed Port.
- SVI تكون `up/up` فقط إذا وُجدت الـ VLAN ووُجد فيها Port نشط في حالة Forwarding ولم تكن مطفأة.
- `show vlans` على الـ Router و`show interfaces trunk` على الـ Switch أهم أداتي تحقق في ROAS.

#### أسئلة مراجعة

1. ما الأمر الذي يربط Subinterface على الـ Router بـ VLAN 30؟
   <details><summary>الإجابة</summary>`encapsulation dot1Q 30` داخل الـ Subinterface، ثم يُضاف عنوان IP لها.</details>
2. الـ Interface `Vlan40` على Switch طبقة ثالثة حالتها `up/down`. اذكر سببين محتملين.
   <details><summary>الإجابة</summary>الـ VLAN 40 غير موجودة في قاعدة البيانات، أو لا يوجد Access Port نشط فيها ولا Trunk يحملها في حالة Forwarding.</details>
3. لماذا يُفضَّل الـ Switch من الطبقة الثالثة على ROAS في شبكة كبيرة؟
   <details><summary>الإجابة</summary>لأن التوجيه يتم في الـ Hardware داخل الـ Switch دون المرور بـ Link واحد ذهاباً وإياباً، فيزول عنق الزجاجة على الـ Trunk نحو الـ Router.</details>
4. ما وظيفة الأمر `no switchport` على Switch طبقة ثالثة؟
   <details><summary>الإجابة</summary>يحول الـ Port من Port طبقة ثانية إلى Routed port يقبل عنوان IP مباشرة، مثل الـ Interface في الـ Router.</details>
5. في ROAS، الحاسوب يصل إلى بوابته `192.168.10.1` لكنه لا يصل إلى `192.168.20.1`. ما الفحص الأول؟
   <details><summary>الإجابة</summary>تأكد من وجود الـ Subinterface `.20` وأنها `up` وأن تغليفها `dot1Q 20`، ثم من أن VLAN 20 مسموح بها على الـ Trunk بين الـ Switch والـ Router.</details>

#### اللابات وبنك الأسئلة

- [Lab 07-01: Router-on-a-Stick Inter-VLAN Routing](../../../ccna/07-inter-vlan-routing/labs/ccna-lab-07-01-router-on-a-stick/README.md) — المستوى الأساسي.
- [Lab 07-02: Inter-VLAN Routing on a Multilayer Switch with SVIs and a Routed Uplink](../../../ccna/07-inter-vlan-routing/labs/ccna-lab-07-02-multilayer-switch-svi/README.md) — المستوى المتوسط.
- [Lab 07-03: Inter-VLAN Routing Fault Hunt - ROAS, SVIs and DHCP Relay](../../../ccna/07-inter-vlan-routing/labs/ccna-lab-07-03-inter-vlan-fault-hunt/README.md) — المستوى المتقدم.
- [بنك أسئلة الموضوع 2.1.c](../../../questions/ccna-200-301-v1.1/2.1.c.yaml) — 20 سؤالاً، ويمكن حلها في [محاكي الامتحانات](../../../exam/index.html) من «اختبار موضوع».
- [وحدة CCNA 07: التوجيه بين شبكات VLAN](../../../ccna/07-inter-vlan-routing/README.md) للشرح الكامل بالإنجليزية.

<a id="topic-2.2.a"></a>
### 2.2.a — منافذ الـ Trunk (Trunk ports)

#### الشرح

حين تمتد VLAN واحدة على أكثر من Switch، نحتاج Link يحمل حركة عدة VLANs في الوقت نفسه. هذا هو **الـ Trunk Link**: Port يرسل الـ Frames وعلى كل منها Tag يحدد الـ VLAN التي ينتمي إليها الـ Frame، فيعرف الـ Switch المستقبل أين يضعه. يُستخدم الـ Trunk بين الـ Switches، وبين الـ Switch والـ Router في ROAS، ونحو الـ Access Points في بعض الأوضاع، ونحو الـ Virtual Servers (Hypervisors).

**أوضاع الـ Port وبروتوكول DTP.** بروتوكول **التفاوض الديناميكي على الـ Trunk (Dynamic Trunking Protocol – DTP)** خاص بـ Cisco، ويسمح لطرفي الـ Link بالاتفاق على أن يكون Trunk أو Access:

| وضع الـ Port | السلوك |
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

انتبه: إذا كان طرف `trunk` مع `switchport nonegotiate` فإنه لا يرسل رسائل DTP، فيبقى الطرف المقابل في `dynamic auto` أو `dynamic desirable` Access Port، ويحدث عدم تطابق. لذلك يُستخدم `nonegotiate` فقط حين يكون الطرفان مثبتين يدوياً على `trunk`. وأفضل الممارسات تثبيت الوضع يدوياً (`trunk` أو `access`) وإيقاف DTP بالأمر `switchport nonegotiate` على الـ Trunk Links.

**قائمة الـ VLANs المسموح بها (Allowed VLAN list).** افتراضياً يحمل الـ Trunk كل الـ VLANs من 1 إلى 4094. يمكن تقييده بالأمر `switchport trunk allowed vlan 10,20,99`. والخطر الكبير هنا أن هذا الأمر **يستبدل** القائمة كاملة، فإذا أردت إضافة VLAN جديدة فاستخدم الكلمة `add`، وإلا حذفت كل ما كان مسموحاً.

على الـ Switches القديمة التي تدعم ISL و802.1Q معاً يجب اختيار الـ Encapsulation أولاً بالأمر `switchport trunk encapsulation dot1q` قبل `switchport mode trunk`. أما الـ Switches الحديثة من عائلة Catalyst فلا تدعم إلا 802.1Q ولا تحتاج هذا الأمر.

#### مثال عملي

Trunk Link بين SW1 وSW2 على `Gi1/0/24`، يحمل VLANs 10 و20 و110، والـ Native VLAN هي 99:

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

المخرجات تمثيلية. اقرأ الجداول الأربعة بالترتيب: الأول يؤكد أن الـ Port `trunking`. الثاني يعرض القائمة المسموح بها. الثالث يحذف منها كل VLAN غير موجودة على هذا الـ Switch. الرابع يحذف ما حجبه STP. إذا ظهرت VLAN في الثاني واختفت من الثالث، فهي غير مُنشأة على الـ Switch.

لإضافة VLAN 30 لاحقاً بشكل صحيح:

```text
SW1(config-if)# switchport trunk allowed vlan add 30
```

#### الأخطاء الشائعة

- **كتابة `switchport trunk allowed vlan 30` بدون `add`**، فتصبح VLAN 30 وحدها مسموحة وتنقطع كل الـ VLANs الأخرى.
- **ترك الطرفين في `dynamic auto`**، فلا يتكوّن الـ Trunk أبداً.
- **Trunk في طرف وAccess في الطرف الآخر**، فتصل الـ Frames الـ Tagged إلى Port لا يفهمها.
- **عدم تطابق الـ Native VLAN** بين الطرفين (الموضوع 2.2.c).
- **نسيان إنشاء الـ VLAN على الـ Switch الوسيط**، فهي مسموح بها على الـ Trunk لكنها غير نشطة ولا تمر.

#### استكشاف الأعطال

1. `show interfaces trunk` على الطرفين: هل يظهر الـ Port أصلاً؟ إذا لم يظهر فهو ليس Trunk.
2. `show interfaces <if> switchport`: قارن الوضع الإداري بالوضع التشغيلي، وابحث عن `Negotiation of Trunking`.
3. قارن قائمة المسموح بها في الطرفين، ثم الجدول الثالث للتأكد من أن كل VLAN موجودة.
4. `show vlan brief` على كل Switch في المسار، بما فيها الـ Switches الوسيطة.
5. انتبه لرسائل CDP عن عدم تطابق الـ Native VLAN في السجل (`show logging`).

#### نقاط مهمة للامتحان

- `auto` + `auto` = **Access**. أما `desirable` مع `auto` أو `desirable` أو `trunk` فيعطي Trunk.
- DTP خاص بـ Cisco؛ `switchport nonegotiate` يوقف إرسال رسائله، و`switchport mode access` يمنع تحوّل الـ Port إلى Trunk.
- `switchport trunk allowed vlan <list>` **يستبدل** القائمة، و`add` و`remove` يعدلانها.
- الجداول الأربعة في `show interfaces trunk`: الحالة، المسموح بها، المسموح بها والنشطة، ثم ما يمرره STP.
- على الـ Switches التي تدعم ISL يلزم `switchport trunk encapsulation dot1q` قبل `switchport mode trunk`.

#### أسئلة مراجعة

1. ما نتيجة وصل Port `dynamic auto` بـ Port `dynamic desirable`؟
   <details><summary>الإجابة</summary>Trunk، لأن الطرف `desirable` يطلب والطرف `auto` يقبل.</details>
2. قائمة الـ Trunk الحالية 10,20. ما الأمر الذي يضيف VLAN 50 دون حذف الموجود؟
   <details><summary>الإجابة</summary>`switchport trunk allowed vlan add 50`.</details>
3. ظهرت VLAN 70 في سطر «Vlans allowed on trunk» ولم تظهر في «allowed and active». ما التفسير الأرجح؟
   <details><summary>الإجابة</summary>أن VLAN 70 غير موجودة في قاعدة بيانات الـ VLAN على هذا الـ Switch، أو أنها في حالة إيقاف.</details>
4. Port في `dynamic auto` موصول بـ Port في `switchport mode access`. ما النتيجة؟
   <details><summary>الإجابة</summary>Access، لأن الطرف الثاني ثابت على الوصول ولا يطلب Trunk.</details>
5. لماذا يُنصح بالأمر `switchport nonegotiate` على الـ Trunk الثابت؟
   <details><summary>الإجابة</summary>لأنه يوقف إرسال رسائل DTP التي لا حاجة لها، فلا يستطيع جهاز موصول أن يتفاوض معه، ويصبح سلوك الـ Port متوقعاً تماماً.</details>

#### اللابات وبنك الأسئلة

- [Lab 06-01: VLANs, Access Ports and 802.1Q Trunking](../../../ccna/06-vlans-and-trunking/labs/ccna-lab-06-01-vlans-trunking/README.md) — المستوى الأساسي.
- [Lab 07-01: Router-on-a-Stick Inter-VLAN Routing](../../../ccna/07-inter-vlan-routing/labs/ccna-lab-07-01-router-on-a-stick/README.md) — المستوى الأساسي.
- [Lab 06-02: VTP Domains, Voice VLAN and a Dedicated Management VLAN](../../../ccna/06-vlans-and-trunking/labs/ccna-lab-06-02-vtp-voice-management-vlan/README.md) — المستوى المتوسط.
- [Lab 08-02: LACP, PAgP and Static EtherChannel (Layer 2 and Layer 3)](../../../ccna/08-stp-and-etherchannel/labs/ccna-lab-08-02-lacp-etherchannel/README.md) — المستوى المتوسط.
- [Lab 06-03: Multi-Switch VLAN and Trunk Fault Hunt](../../../ccna/06-vlans-and-trunking/labs/ccna-lab-06-03-multi-switch-vlan-fault-hunt/README.md) — المستوى المتقدم.
- [Lab 06-05: Finishing a Half-Done VLAN 1 Cutover - Audit, Fault Hunt and Runbook](../../../ccna/06-vlans-and-trunking/labs/ccna-lab-06-05-vlan1-cutover-fault-hunt/README.md) — المستوى المتقدم.
- [Lab 07-03: Inter-VLAN Routing Fault Hunt - ROAS, SVIs and DHCP Relay](../../../ccna/07-inter-vlan-routing/labs/ccna-lab-07-03-inter-vlan-fault-hunt/README.md) — المستوى المتقدم.
- [Lab 16-01: Structured multi-fault troubleshooting across Layers 1 to 4](../../../ccna/16-network-troubleshooting/labs/ccna-lab-16-01-multi-fault-troubleshooting/README.md) — المستوى المتقدم.
- [بنك أسئلة الموضوع 2.2.a](../../../questions/ccna-200-301-v1.1/2.2.a.yaml) — 20 سؤالاً، ويمكن حلها في [محاكي الامتحانات](../../../exam/index.html) من «اختبار موضوع».
- [وحدة CCNA 06: شبكات VLAN والـ Trunk](../../../ccna/06-vlans-and-trunking/README.md) للشرح الكامل بالإنجليزية.

<a id="topic-2.2.b"></a>
### 2.2.b — معيار الوسم 802.1Q (802.1Q)

#### الشرح

**IEEE 802.1Q** هو المعيار المفتوح لإضافة الـ Tag إلى الـ Frames على الـ Trunk Links، وقد حل محل بروتوكول ISL الخاص بـ Cisco الذي لم يعد مدعوماً في الأجهزة الحديثة. فكرته بسيطة: يُدرج الـ Switch **4 بايت** داخل الـ Ethernet Frame، بعد حقل الـ Source MAC مباشرة وقبل حقل النوع (EtherType). وبما أن محتوى الـ Frame تغير، يعيد الـ Switch حساب **حقل التحقق (FCS)** في آخر الـ Frame.

تتكون البايتات الأربعة من حقلين بطول 16 بتاً لكل منهما:

| الحقل | الطول | المعنى |
|---|---|---|
| TPID (Tag Protocol Identifier) | 16 بت | قيمته دائماً `0x8100`، ويخبر المستقبل أن ما يليه Tag وليس EtherType عادياً |
| PCP (Priority Code Point) | 3 بت | أولوية الطبقة الثانية، وتُعرف أيضاً بـ CoS، من 0 إلى 7 |
| DEI (Drop Eligible Indicator) | 1 بت | يشير إلى أن الـ Frame مرشح للإسقاط أولاً عند الازدحام |
| VID (VLAN Identifier) | 12 بت | رقم الـ VLAN |

الحقول الثلاثة الأخيرة معاً تسمى **TCI (Tag Control Information)**.

بما أن رقم الـ VLAN مكتوب في 12 بتاً، فعدد القيم الممكنة 2¹² = 4096، لكن القيمتين 0 و4095 محجوزتان، فيبقى **4094 VLAN** قابلة للاستخدام (من 1 إلى 4094). وبسبب البايتات الأربعة يرتفع الحد الأقصى للـ Ethernet Frame من 1518 بايتاً إلى **1522 بايتاً**، دون أن يتغير الحد الأقصى للـ Payload (MTU 1500).

نقطة مهمة: الـ Tag موجود **على السلك بين أجهزة الـ Trunk فقط**. الـ Switch يضيفه عند إرسال الـ Frame من Trunk Port، ويزيله عند إرساله من Access Port. ولا يُضاف Tag إلى الـ Frames الخاصة بالـ Native VLAN (الموضوع 2.2.c).

#### مثال عملي

**حساب قيمة الـ Tag** لـ Frame صوتي في VLAN 20 بأولوية CoS 5:

- PCP = 5، أي بالثنائي `101`.
- DEI = 0.
- VID = 20، أي بالثنائي `0000 0001 0100`.
- TCI بالثنائي = `101 0 000000010100` = `1010 0000 0001 0100` = `0xA014`.

إذن البايتات الأربعة المضافة على السلك هي `81 00 A0 14`.

**تتبع Frame عبر جهازي Switch:** الحاسوب PC-A في VLAN 20 على SW1 يرسل إلى PC-B في VLAN 20 على SW2.

1. يخرج الـ Frame من PC-A Untagged، ويدخل `Gi1/0/6` وهو Access Port في VLAN 20.
2. يتعلم SW1 الـ Source MAC في VLAN 20، ولا يجد الوجهة إلا خلف الـ Trunk `Gi1/0/24`.
3. يضيف SW1 الـ Tag `81 00 00 14` (أولوية 0 وVLAN 20) ويعيد حساب FCS ويرسل الـ Frame.
4. يقرأ SW2 الـ Tag، فيعرف أن الـ Frame يخص VLAN 20، ويبحث في جدول MAC الخاص بها.
5. يزيل SW2 الـ Tag ويعيد حساب FCS ويرسل الـ Frame من الـ Port الموصول بـ PC-B.

للتحقق من الطريقة التي يتعامل بها Port مع الـ Tag:

```text
SW1# show interfaces GigabitEthernet1/0/24 switchport | include Encapsulation|Native
Administrative Trunking Encapsulation: dot1q
Operational Trunking Encapsulation: dot1q
Trunking Native Mode VLAN: 99 (NATIVE)
```

المخرجات تمثيلية مختصرة.

#### الأخطاء الشائعة

- **الظن أن 802.1Q «يغلف» الـ Frame بـ Header كامل جديد.** هذا سلوك ISL القديم، أما 802.1Q فيُدرج 4 بايت فقط داخل الـ Frame.
- **الخلط بين CoS في Tag 802.1Q وDSCP في الـ IP Header.** الأول يضيع عند إزالة الـ Tag، والثاني يبقى مع الـ Packet عبر الـ Routers.
- **نسيان أن الحد الأقصى لرقم الـ VLAN 4094 وليس 4096.**
- **إرسال Frames Tagged إلى جهاز لا يفهم 802.1Q**، مثل حاسوب على Trunk Port بالخطأ.

#### استكشاف الأعطال

1. `show interfaces <if> switchport`: الـ Operational Encapsulation يجب أن يكون `dot1q` على الـ Trunk Links.
2. على الـ Switches القديمة، إذا رفض `switchport mode trunk` بسبب الـ Encapsulation `Auto`، فأضف `switchport trunk encapsulation dot1q` أولاً.
3. إذا كانت الـ Frames الكبيرة تسقط بين جهازين من شركات مختلفة، فتحقق من دعم الطرفين لحجم 1522 بايتاً (Baby giant).
4. التقاط الـ Packets على Trunk Port بأداة مثل Wireshark يظهر حقل `802.1Q Virtual LAN` وقيم PRI وID، وهذا أفضل دليل على ما يحدث فعلاً.

#### نقاط مهمة للامتحان

- الـ Tag **4 بايت**: TPID بقيمة `0x8100` ثم TCI (PCP 3 بت، DEI 1 بت، VID 12 بت).
- يُدرج بعد حقل الـ Source MAC، ويعاد حساب FCS.
- الـ VLANs القابلة للاستخدام **4094**، والقيمتان 0 و4095 محجوزتان.
- الحد الأقصى للـ Frame الـ Tagged 1522 بايتاً، والـ MTU يبقى 1500.
- الـ Native VLAN لا توسم افتراضياً، وISL قديم وخاص بـ Cisco ولم يعد مدعوماً.

#### أسئلة مراجعة

1. كم بايتاً يضيف Tag 802.1Q إلى الـ Frame، وأين يُدرج؟
   <details><summary>الإجابة</summary>4 بايت، بعد حقل الـ Source MAC وقبل حقل EtherType.</details>
2. احسب قيمة TCI لـ Frame في VLAN 100 بأولوية CoS 3.
   <details><summary>الإجابة</summary>(3 × 8192) + 100 = 24676، أي `0x6064`.</details>
3. لماذا يبلغ عدد الـ VLANs القابلة للاستخدام 4094 وليس 4096؟
   <details><summary>الإجابة</summary>لأن حقل VID طوله 12 بتاً يعطي 4096 قيمة، والقيمتان 0 و4095 محجوزتان.</details>
4. ما الحقل في Tag 802.1Q الذي يحمل أولوية الطبقة الثانية، وكم قيمة يمكن أن يأخذ؟
   <details><summary>الإجابة</summary>حقل PCP (ويسمى CoS)، طوله 3 بتات فيأخذ 8 قيم من 0 إلى 7.</details>
5. لديك Frame يخرج من Access Port نحو حاسوب. هل يحمل Tag 802.1Q؟
   <details><summary>الإجابة</summary>لا. الـ Switch يزيل الـ Tag قبل الإرسال من Access Port، والـ Tag يبقى فقط على الـ Trunk Links.</details>

#### اللابات وبنك الأسئلة

- [Lab 06-01: VLANs, Access Ports and 802.1Q Trunking](../../../ccna/06-vlans-and-trunking/labs/ccna-lab-06-01-vlans-trunking/README.md) — المستوى الأساسي.
- [Lab 07-01: Router-on-a-Stick Inter-VLAN Routing](../../../ccna/07-inter-vlan-routing/labs/ccna-lab-07-01-router-on-a-stick/README.md) — المستوى الأساسي.
- [Lab 06-02: VTP Domains, Voice VLAN and a Dedicated Management VLAN](../../../ccna/06-vlans-and-trunking/labs/ccna-lab-06-02-vtp-voice-management-vlan/README.md) — المستوى المتوسط.
- [Lab 06-03: Multi-Switch VLAN and Trunk Fault Hunt](../../../ccna/06-vlans-and-trunking/labs/ccna-lab-06-03-multi-switch-vlan-fault-hunt/README.md) — المستوى المتقدم.
- [Lab 07-03: Inter-VLAN Routing Fault Hunt - ROAS, SVIs and DHCP Relay](../../../ccna/07-inter-vlan-routing/labs/ccna-lab-07-03-inter-vlan-fault-hunt/README.md) — المستوى المتقدم.
- [بنك أسئلة الموضوع 2.2.b](../../../questions/ccna-200-301-v1.1/2.2.b.yaml) — 20 سؤالاً، ويمكن حلها في [محاكي الامتحانات](../../../exam/index.html) من «اختبار موضوع».
- [وحدة CCNA 06: شبكات VLAN والـ Trunk](../../../ccna/06-vlans-and-trunking/README.md) للشرح الكامل بالإنجليزية.

<a id="topic-2.2.c"></a>
### 2.2.c — الشبكة الأصلية على الـ Trunk (Native VLAN)

#### الشرح

**الـ Native VLAN** هي الـ VLAN الوحيدة على الـ 802.1Q Trunk Link التي تمر إطاراتها **Untagged**. وظيفتها الأصلية تاريخية: أن يتوافق الـ Trunk مع أجهزة قديمة لا تفهم الـ Tag. والقاعدة على جانب الاستقبال: أي Frame يصل إلى Trunk Port Untagged يُعامَل على أنه في الـ Native VLAN المضبوطة على ذلك الـ Port.

القيمة الافتراضية هي VLAN 1، وتُغيَّر لكل Trunk Port بالأمر `switchport trunk native vlan <id>`. ولأن الـ Native VLAN خاصية محلية لكل طرف، فيجب أن **تتطابق في الطرفين**. إذا اختلفت، فالـ Frame الذي يرسله SW1 Untagged من VLAN 99 يستقبله SW2 على أنه في VLAN 1، فتندمج الشبكتان دون أن يلاحظ أحد، وهذا يسمى «تسرب الـ VLAN» (VLAN leaking).

كيف تكتشف الأجهزة عدم التطابق؟

- **CDP** يحمل رقم الـ Native VLAN، فيسجل الـ Switch رسالة `%CDP-4-NATIVE_VLAN_MISMATCH`.
- **Rapid PVST+** يرسل وحدات BPDU تحمل رقم الـ VLAN، فإذا وصلت BPDU على VLAN غير متوقعة يضع الـ Port في حالة عدم اتساق (`*PVID_Inc`) ويحجب الـ VLANs المتأثرة حمايةً من الـ Loops.

| العرض | أين تراه | المعنى |
|---|---|---|
| رسالة `%CDP-4-NATIVE_VLAN_MISMATCH` | السجل `show logging` | CDP لاحظ رقمين مختلفين في الطرفين |
| حالة `*PVID_Inc` على الـ Port | `show spanning-tree` | STP حجب الـ VLANs المتأثرة احتياطاً |
| أجهزة تحصل على عناوين من شبكة غير شبكتها | الأجهزة الطرفية وDHCP Server | حركة Untagged تسربت بين شبكتي VLAN |
| عمود Native vlan مختلف | `show interfaces trunk` في الطرفين | الدليل المباشر على الخطأ |

**الجانب الأمني.** هجوم **الـ Double Tagging** يستغل الـ Native VLAN: يرسل المهاجم المتصل بـ Port في الـ Native VLAN Frame عليه وسمان، الخارجي برقم الـ Native والداخلي برقم الـ Target VLAN. يزيل الـ Switch الأول الـ Outer Tag لأنه Native ويرسل الـ Frame على الـ Trunk، فيقرأ الـ Switch الثاني الـ Inner Tag ويوصل الـ Frame إلى الـ Target VLAN. الهجوم في اتجاه واحد فقط، لكن الحماية منه سهلة:

1. اجعل الـ Native VLAN رقماً غير مستخدم، بحيث لا تضم أي Port مستخدم.
2. أو اطلب من الـ Switch أن يضيف الـ Tag إلى الـ Native VLAN أيضاً بالأمر العام `vlan dot1q tag native`، على أن يُطبَّق في الطرفين.

ملاحظة عن الـ Router: في ROAS، الـ Subinterface الخاصة بالـ Native VLAN تُكتب `encapsulation dot1Q 99 native`، وإلا فلن تستقبل الـ Frames غير الـ Tagged.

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

بعد التصحيح تختفي رسائل CDP، ويعود الـ Port إلى `FWD` في `show spanning-tree`.

#### الأخطاء الشائعة

- **تغيير الـ Native VLAN في طرف واحد** أثناء صيانة عن بعد، فتنقطع الإدارة إن كانت تمر في إحدى الـ VLANs المتأثرة.
- **استخدام الـ Native VLAN لحركة المستخدمين** أو للإدارة، فتصبح هدفاً سهلاً لهجوم الـ Double Tagging.
- **إيقاف CDP على الـ Trunk** ثم الاستغراب من عدم ظهور أي تحذير عند عدم التطابق.
- **تفعيل `vlan dot1q tag native` في طرف واحد**، فيستقبل الطرف الآخر Frames Tagged برقم يعتبره Native.
- **نسيان الكلمة `native` على الـ Subinterface في الـ Router.**

#### استكشاف الأعطال

1. `show interfaces trunk` في الطرفين، وقارن عمود Native vlan.
2. `show logging | include NATIVE` للبحث عن رسائل CDP.
3. `show spanning-tree inconsistentports` أو `show spanning-tree vlan <n>` للبحث عن `PVID_Inc`.
4. `show cdp neighbors <if> detail` يعرض الـ Native VLAN التي يعلنها الـ Neighbor.
5. بعد التصحيح، تحقق أن الأجهزة في الـ VLAN المتأثرة تحصل على عناوينها الصحيحة، لأن التسرب ربما وزّع عناوين DHCP من شبكة خاطئة.

#### نقاط مهمة للامتحان

- الـ Native VLAN هي الوحيدة التي تمر **Untagged** على 802.1Q Trunk، وقيمتها الافتراضية 1.
- تُضبط لكل Port بالأمر `switchport trunk native vlan <id>`، ويجب أن تتطابق في الطرفين.
- عدم التطابق يكتشفه CDP برسالة `NATIVE_VLAN_MISMATCH`، ويحجب STP الـ Port بحالة `PVID_Inc`.
- الحماية من هجوم الـ Double Tagging: Native VLAN غير مستخدمة، أو `vlan dot1q tag native`.
- على الـ Router: `encapsulation dot1Q <id> native` للـ Subinterface التي تخدم الـ Native VLAN.

#### أسئلة مراجعة

1. وصل Frame بشكل Untagged إلى Trunk Port ضُبطت عليه Native VLAN 77. إلى أي VLAN ينتمي؟
   <details><summary>الإجابة</summary>إلى VLAN 77، لأن الـ Frame غير الـ Tagged يُنسب إلى الـ Native VLAN المحلية للـ Port.</details>
2. اذكر طريقتين لاكتشاف عدم تطابق الـ Native VLAN.
   <details><summary>الإجابة</summary>رسالة CDP `NATIVE_VLAN_MISMATCH` في السجل، وحالة `PVID_Inc` في مخرجات Spanning Tree، إضافة إلى مقارنة `show interfaces trunk` في الطرفين.</details>
3. كيف تحمي الشبكة من هجوم الـ Double Tagging؟
   <details><summary>الإجابة</summary>بجعل الـ Native VLAN رقماً غير مستخدم لا تضم أي Ports مستخدمة، أو بإضافة الـ Tag إلى الـ Native VLAN بالأمر `vlan dot1q tag native` في الطرفين.</details>
4. لماذا لا يستطيع هجوم الـ Double Tagging أن يعطي المهاجم اتصالاً في الاتجاهين؟
   <details><summary>الإجابة</summary>لأن الرد من الجهاز الهدف يخرج موسوماً بشكل طبيعي في الـ Target VLAN ولا يحمل Tag مزدوجاً يعيده إلى المهاجم، فالهجوم يعمل في اتجاه واحد فقط.</details>
5. فعّلت `vlan dot1q tag native` على SW1 فقط. ما أثر ذلك على الـ Trunk Link مع SW2؟
   <details><summary>الإجابة</summary>يرسل SW1 الـ Frames الخاصة بالـ Native VLAN بشكل Tagged ويُسقط الـ Frames غير الـ Tagged التي تصله على الـ Trunk، بينما يرسل SW2 الـ Frames الخاصة بالـ Native VLAN بشكل Untagged، فتتعطل حركة المستخدمين في الـ Native VLAN بين الطرفين (على الأقل في اتجاه SW2 نحو SW1). يجب تطبيق الأمر في الطرفين.</details>

#### اللابات وبنك الأسئلة

- [Lab 06-01: VLANs, Access Ports and 802.1Q Trunking](../../../ccna/06-vlans-and-trunking/labs/ccna-lab-06-01-vlans-trunking/README.md) — المستوى الأساسي.
- [Lab 06-04: The Default VLAN - Inventory, Behaviour and Migration off VLAN 1](../../../ccna/06-vlans-and-trunking/labs/ccna-lab-06-04-default-vlan-migration/README.md) — المستوى الأساسي.
- [Lab 07-01: Router-on-a-Stick Inter-VLAN Routing](../../../ccna/07-inter-vlan-routing/labs/ccna-lab-07-01-router-on-a-stick/README.md) — المستوى الأساسي.
- [Lab 06-02: VTP Domains, Voice VLAN and a Dedicated Management VLAN](../../../ccna/06-vlans-and-trunking/labs/ccna-lab-06-02-vtp-voice-management-vlan/README.md) — المستوى المتوسط.
- [Lab 06-03: Multi-Switch VLAN and Trunk Fault Hunt](../../../ccna/06-vlans-and-trunking/labs/ccna-lab-06-03-multi-switch-vlan-fault-hunt/README.md) — المستوى المتقدم.
- [Lab 06-05: Finishing a Half-Done VLAN 1 Cutover - Audit, Fault Hunt and Runbook](../../../ccna/06-vlans-and-trunking/labs/ccna-lab-06-05-vlan1-cutover-fault-hunt/README.md) — المستوى المتقدم.
- [Lab 11-03: Wireless Troubleshooting - AP Join, VLAN Mapping, RADIUS/802.1X and Guest Isolation Faults](../../../ccna/11-wireless-networking/labs/ccna-lab-11-03-wireless-troubleshooting/README.md) — المستوى المتقدم.
- [بنك أسئلة الموضوع 2.2.c](../../../questions/ccna-200-301-v1.1/2.2.c.yaml) — 20 سؤالاً، ويمكن حلها في [محاكي الامتحانات](../../../exam/index.html) من «اختبار موضوع».
- [وحدة CCNA 06: شبكات VLAN والـ Trunk](../../../ccna/06-vlans-and-trunking/README.md) للشرح الكامل بالإنجليزية.

<a id="topic-2.3"></a>
### 2.3 — إعداد بروتوكولات الاكتشاف في الطبقة الثانية والتحقق منها (Configure and verify Layer 2 discovery protocols (Cisco Discovery Protocol and LLDP))

#### الشرح

**بروتوكولات الاكتشاف في الطبقة الثانية (Layer 2 discovery protocols)** تجعل كل جهاز يعلن عن نفسه لجيرانه المتصلين به مباشرة: اسمه، وطرازه، والـ Port الذي خرجت منه الرسالة، وعناوين الإدارة، وقدراته (Router أو Switch أو هاتف أو Access Point). فائدتها العملية كبيرة: ترسم بها خريطة الشبكة الفعلية دون أن تتبع الـ Cables بيدك، وتتأكد أن الـ Cable موصول بالـ Port الصحيح، وتعرف عنوان إدارة الـ Neighbor كي تنتقل إليه.

الرسائل تعمل في الطبقة الثانية، فهي لا تحتاج أي عنوان IP على الـ Interface، وتُرسل إلى عنوان MAC متعدد (Multicast) لا يمرره الـ Switch إلى Ports أخرى، بل يستهلكه ويعالجه. لذلك يرى كل جهاز **جيرانه المباشرين فقط**، ولا يرى ما بعدهم.

**بروتوكول CDP (Cisco Discovery Protocol)** خاص بـ Cisco، ومفعّل افتراضياً على كل الـ Interfaces تقريباً في أجهزتها، ونسخته الثانية (CDPv2) هي الافتراضية. يرسل رسالة كل **60 ثانية**، ويحتفظ الـ Neighbor بالمعلومة **180 ثانية** (Holdtime) قبل أن يحذفها إذا توقفت الرسائل. ومن المعلومات التي يحملها: معرف الجهاز (Device ID)، وعنوان IP، ورقم الـ Port، والمنصة، والقدرات، ونسخة البرنامج، والـ Native VLAN، ووضع الـ Duplex، واسم نطاق VTP. ولهذا يُستخدم أيضاً لاكتشاف عدم تطابق الـ Native VLAN والـ Duplex، ولإبلاغ الهواتف برقم الـ Voice VLAN.

**بروتوكول LLDP (Link Layer Discovery Protocol)** معيار مفتوح من IEEE برقم **802.1AB**، يعمل بين أجهزة الشركات المختلفة. على أجهزة Cisco يكون **معطلاً افتراضياً** ويُفعَّل عاماً بالأمر `lldp run`. يرسل كل **30 ثانية**، ومدة الاحتفاظ **120 ثانية**، وينتظر ثانيتين (Reinit delay) قبل إعادة التهيئة على Port. ينقل معلوماته في وحدات تسمى **TLV (Type-Length-Value)**، منها أربع إلزامية: معرف الهيكل (Chassis ID)، ومعرف الـ Port (Port ID)، ومدة الصلاحية (TTL)، ونهاية الرسالة. وامتداده **LLDP-MED** يخدم الهواتف وأجهزة الوسائط، فيبلغها بالـ Voice VLAN والـ Network Policy.

| الخاصية | CDP | LLDP |
|---|---|---|
| المعيار | خاص بـ Cisco | IEEE 802.1AB مفتوح |
| الحالة الافتراضية على Cisco | مفعّل | معطّل |
| فترة الإرسال | 60 ثانية | 30 ثانية |
| مدة الاحتفاظ (Holdtime) | 180 ثانية | 120 ثانية |
| التفعيل العام | `cdp run` | `lldp run` |
| التحكم بالـ Port | `cdp enable` / `no cdp enable` | `lldp transmit` و`lldp receive` (كل اتجاه منفصل) |
| عنوان الإرسال | `01:00:0C:CC:CC:CC` | `01:80:C2:00:00:0E` |

يُلاحظ أن LLDP يفصل بين الإرسال والاستقبال على الـ Port، فيمكن أن يستقبل الـ Port معلومات الـ Neighbors دون أن يعلن عن نفسه.

**الجانب الأمني:** هذه البروتوكولات تكشف معلومات ثمينة لأي مهاجم موصول بـ Port: الطراز ونسخة البرنامج وعناوين الإدارة. لذلك تبقى مفعّلة على الـ Links الداخلية بين أجهزة الشبكة، وتُطفأ على الـ Ports المواجهة للإنترنت أو للأطراف غير الموثوقة، مع مراعاة أن الهواتف تحتاجها.

#### مثال عملي

تفعيل LLDP على الـ Switch SW1، وإيقاف CDP على Port مواجه لمزود الخدمة، ثم التحقق (مخرجات تمثيلية):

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

اقرأ الأعمدة بعناية: **Local Intrfce** هو منفذك أنت، و**Port ID** هو الـ Port لدى الـ Neighbor. من السطر الثاني نعرف أن `Gi1/0/1` على SW1 موصول بالـ Port `Gi0/0/1` على R1، وأن عنوان إدارته `10.10.99.1`.

#### الأخطاء الشائعة

- **الخلط بين عمود الـ Local Port وعمود الـ Port لدى الـ Neighbor**، فتوثق الـ Cable بالعكس.
- **انتظار ظهور Neighbor من شركة أخرى في CDP.** الجهاز غير Cisco لا يتكلم CDP عادة، وتحتاج LLDP.
- **نسيان `lldp run`** والاكتفاء بالأوامر على الـ Port، لأن LLDP معطل عاماً افتراضياً.
- **توقع رؤية أجهزة بعيدة**: الـ Neighbor في CDP وLLDP هو الموصول مباشرة فقط.
- **إيقاف CDP عاماً بـ `no cdp run`** في شبكة فيها هواتف Cisco، فتفقد الهواتف معرفة الـ Voice VLAN.

#### استكشاف الأعطال

1. `show cdp` و`show lldp`: هل البروتوكول مفعّل عاماً، وما الـ Timers؟
2. `show cdp interface <if>`: هل CDP مفعّل على الـ Port المطلوب؟ و`show lldp interface <if>` لحالة الإرسال والاستقبال.
3. إذا لم يظهر الـ Neighbor: تأكد أن الـ Port `up/up`، وأن الـ Neighbor يدعم البروتوكول نفسه، وانتظر مدة دورة إرسال على الأقل.
4. `show cdp traffic` و`show lldp traffic` تبين هل تُرسل وتستقبل الـ Packets فعلاً أم توجد أخطاء.
5. استخدم `show cdp entry *` أو `show lldp entry <name>` لجمع عناوين الإدارة والنسخ عند التوثيق.

#### نقاط مهمة للامتحان

- CDP: خاص بـ Cisco، **مفعّل افتراضياً**، كل 60 ثانية، Holdtime 180 ثانية.
- LLDP: IEEE 802.1AB، **معطّل افتراضياً** على Cisco، كل 30 ثانية، Holdtime 120 ثانية، Reinit ثانيتان.
- `cdp run` و`no cdp enable`؛ `lldp run` و`lldp transmit` و`lldp receive` على الـ Port.
- البروتوكولان يريان **الـ Neighbors المباشرين فقط** ولا يحتاجان عنوان IP على الـ Interface.
- في `show cdp neighbors`: Local Intrfce منفذك، وPort ID هو الـ Port لدى الـ Neighbor، ولا تظهر عناوين IP إلا في `detail` أو `show cdp entry`.

#### أسئلة مراجعة

1. ما الأمر الذي يعرض عنوان IP الخاص بالـ Neighbors في CDP؟
   <details><summary>الإجابة</summary>`show cdp neighbors detail` أو `show cdp entry *`. الأمر المختصر `show cdp neighbors` لا يعرض العناوين.</details>
2. تريد أن يستقبل Port معلومات LLDP من الـ Neighbor دون أن يعلن عن الـ Switch. ما الأوامر؟
   <details><summary>الإجابة</summary>تفعيل `lldp run` عاماً، ثم على الـ Port `no lldp transmit` مع إبقاء `lldp receive`.</details>
3. لماذا لا يظهر الـ Router R3 في جدول CDP على SW1 رغم أنه متصل بـ SW2 الموصول بـ SW1؟
   <details><summary>الإجابة</summary>لأن رسائل CDP لا يمررها الـ Switch إلى Ports أخرى؛ كل جهاز يرى جيرانه المباشرين فقط، وR3 Neighbor لـ SW2 لا لـ SW1.</details>
4. توقفت رسائل CDP من Neighbor. بعد كم ثانية كحد أقصى يُحذف من الجدول بالقيم الافتراضية؟
   <details><summary>الإجابة</summary>بعد 180 ثانية، وهي مدة الـ Holdtime الافتراضية.</details>
5. لماذا يُنصح بإيقاف CDP وLLDP على الـ Ports المواجهة لمزود الخدمة؟
   <details><summary>الإجابة</summary>لأنهما يكشفان الطراز ونسخة البرنامج وعناوين الإدارة، وهي معلومات يستفيد منها المهاجم، ولا حاجة لها مع جهاز خارج إدارتك.</details>

#### اللابات وبنك الأسئلة

- [Lab 01-01: Small Office Network with CDP and LLDP Verification](../../../ccna/01-network-fundamentals/labs/ccna-lab-01-01-small-office-network/README.md) — المستوى الأساسي.
- [Lab 15-01: Management plane baseline: syslog, SNMPv3, NTP, CDP/LLDP and configuration backup](../../../ccna/15-device-management/labs/ccna-lab-15-01-syslog-snmpv3-backup/README.md) — المستوى الأساسي.
- [Lab 20-01: Initial router setup and verification: CLI, addressing, hardening, SSH and CDP/LLDP](../../../ccna/20-router-fundamentals/labs/ccna-lab-20-01-initial-router-setup/README.md) — المستوى الأساسي.
- [Lab 01-02: Branch Office with Two Subnets, Local DNS and Network Documentation](../../../ccna/01-network-fundamentals/labs/ccna-lab-01-02-branch-two-subnets-dns/README.md) — المستوى المتوسط.
- [Lab 06-02: VTP Domains, Voice VLAN and a Dedicated Management VLAN](../../../ccna/06-vlans-and-trunking/labs/ccna-lab-06-02-vtp-voice-management-vlan/README.md) — المستوى المتوسط.
- [Lab 01-03: Diagnosing a Mis-Cabled and Mis-Addressed Office Network](../../../ccna/01-network-fundamentals/labs/ccna-lab-01-03-office-fault-diagnosis/README.md) — المستوى المتقدم.
- [Lab 20-03: Router boot and recovery fault hunt: configuration register, lost startup-config, interface and SSH faults](../../../ccna/20-router-fundamentals/labs/ccna-lab-20-03-boot-and-recovery-faults/README.md) — المستوى المتقدم.
- [بنك أسئلة الموضوع 2.3](../../../questions/ccna-200-301-v1.1/2.3.yaml) — 21 سؤالاً، ويمكن حلها في [محاكي الامتحانات](../../../exam/index.html) من «اختبار موضوع».
- [وحدة CCNA 01: أساسيات الشبكات](../../../ccna/01-network-fundamentals/README.md) للشرح الكامل بالإنجليزية.
- [وحدة CCNA 15: إدارة الأجهزة](../../../ccna/15-device-management/README.md) للشرح الكامل بالإنجليزية.

<a id="topic-2.4"></a>
### 2.4 — إعداد EtherChannel في الطبقتين الثانية والثالثة بـ LACP والتحقق منه (Configure and verify (Layer 2/Layer 3) EtherChannel (LACP))

#### الشرح

**تجميع الـ Ports (EtherChannel)**، ويُسمى أيضاً **LAG (Link Aggregation Group)**، يجمع عدة Links فعلية متوازية بين جهازين في **Interface منطقية واحدة** اسمها `Port-channel`. الفائدتان الأساسيتان:

1. **زيادة السعة:** أربعة Links بسرعة 1 جيجابت تعطي سعة إجمالية 4 جيجابت.
2. **التحمل:** إذا انقطع أحد الـ Links، تستمر الحركة على الباقي خلال لحظات دون انتظار إعادة حساب Spanning Tree.

والأهم من ذلك أن **STP يرى الـ Port-channel Link واحداً**، فلا يحجب أياً من أعضائه. لو تركنا أربعة Links منفصلة بين جهازي Switch لحجب STP ثلاثةً منها لمنع الـ Loop.

**بروتوكولات التفاوض:**

- **LACP (Link Aggregation Control Protocol):** معيار مفتوح من IEEE (ظهر في 802.3ad ثم انتقل إلى 802.1AX)، وهو المطلوب في الامتحان. يسمح بتجميع حتى 16 Port، 8 منها نشطة والباقي في وضع الاحتياط (Hot-standby).
- **PAgP (Port Aggregation Protocol):** خاص بـ Cisco، وما زال موجوداً في الأجهزة.
- **الوضع الثابت (`on`):** دون أي تفاوض، يجمع الـ Ports بالقوة.

| الوضع | البروتوكول | يبدأ التفاوض؟ | يتكون الـ Channel مع |
|---|---|---|---|
| `active` | LACP | نعم | `active` أو `passive` |
| `passive` | LACP | لا، يرد فقط | `active` فقط |
| `desirable` | PAgP | نعم | `desirable` أو `auto` |
| `auto` | PAgP | لا، يرد فقط | `desirable` فقط |
| `on` | لا يوجد | لا | `on` فقط |

القاعدة المهمة: `passive` مع `passive` لا يعطي قناة، و`on` لا يتفاهم مع أي وضع تفاوضي.

**شروط التوافق.** لكي يدخل الـ Port في المجموعة، يجب أن تتطابق إعداداته مع زملائه: السرعة والـ Duplex، ووضع الـ Port (Access أو Trunk)، والـ VLAN في وضع Access، وقائمة الـ VLANs المسموح بها والـ Native VLAN في وضع Trunk، ونوع الـ Port (طبقة ثانية أو ثالثة). الـ Port المخالف يظهر بحالة `s` (معلّق Suspended) أو `I` (مستقل Stand-alone).

**EtherChannel في الطبقة الثالثة.** بدلاً من أن يكون الـ Port-channel مجرد Switchport عادي، نجعله **Routed Interface** تحمل عنوان IP، فنستخدم الأمر `no switchport` على الـ Ports الأعضاء وعلى الـ Port-channel Interface، ونضع العنوان على الـ Port-channel فقط. يُستخدم ذلك بين الـ Switches في طبقتي التوزيع والنواة، وبين الـ Switch والـ Router.

**الـ Load balancing.** لا يقسم EtherChannel الـ Frame الواحد على عدة Links، بل يحسب **دالة تجزئة (Hash)** على حقول مثل عناوين MAC أو IP أو الـ Ports، فتسلك كل محادثة (Flow) Link واحداً دائماً، وبذلك لا تصل الـ Frames بترتيب خاطئ. معنى ذلك أن محادثة واحدة لن تتجاوز سرعة Link واحد. تختار الطريقة بالأمر العام `port-channel load-balance` وتعرضها بـ `show etherchannel load-balance`، والقيمة الافتراضية تختلف بحسب المنصة (مثلاً `src-mac` على الـ Switches القديمة من طراز Catalyst 2960، و`src-dst-ip` على Catalyst 9000)، فتحقق منها دائماً بأمر العرض. ويجب أن يُضبط الأمر في كل طرف على حدة، لأن كل Switch يوزع حركته الصادرة فقط.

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

المخرجات تمثيلية مختصرة. `SU` تعني طبقة ثانية (S) وقيد الاستخدام (U)، و`P` بجانب كل Port تعني أنه مجمّع. الإعداد اللاحق يوضع على `Port-channel1` فينتقل إلى الأعضاء.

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

**حساب الـ Load Balancing:** تستخدم كثير من الـ Catalyst Switches ناتج تجزئة من 3 بتات، أي 8 قيم (Buckets) توزعها على الأعضاء. مع 4 Links يأخذ كل منها قيمتين (25% لكل Link). أما مع 3 Links فيكون التوزيع 3 و3 و2، أي 37.5% و37.5% و25%. لذلك يُفضَّل عدد أعضاء من قوى العدد 2: 2 أو 4 أو 8.

#### الأخطاء الشائعة

- **`passive` في الطرفين**، فلا يبدأ أحد التفاوض ولا تتكون القناة.
- **خلط البروتوكولات:** LACP في طرف وPAgP أو `on` في الطرف الآخر.
- **اختلاف إعدادات الأعضاء** (قائمة VLANs أو سرعة)، فيُعلّق الـ Port المخالف بحالة `s`.
- **نسيان `no switchport` على الأعضاء** في EtherChannel من الطبقة الثالثة، أو وضع عنوان IP على Port عضو بدلاً من الـ Port-channel.
- **توقع أن ملف تنزيل واحد سيستخدم كل السعة**، بينما المحادثة الواحدة تسلك Link واحداً.
- **استخدام `on` بين أجهزة مختلفة الإعداد**، فإذا أخطأ طرف تنشأ Loop لا يكشفها أي تفاوض.

#### استكشاف الأعطال

1. `show etherchannel summary`: ابحث عن `SU` أو `RU` للمجموعة، و`P` لكل عضو. الحالات `I` و`s` و`D` تحتاج تحقيقاً.
2. `show lacp neighbor`: هل يرى الـ Port شريك LACP؟ إذا كان فارغاً فالطرف الآخر لا يتكلم LACP.
3. `show running-config interface <member>`: قارن إعدادات الأعضاء ببعضها وبالـ Port-channel.
4. `show interfaces port-channel 1`: تحقق من إجمالي الـ Bandwidth (BW) وعدد الأعضاء النشطين.
5. `show etherchannel load-balance` إذا كان أحد الـ Links مزدحماً والآخر فارغاً.
6. السجل قد يحوي رسائل مثل `%EC-5-CANNOT_BUNDLE2` توضح سبب رفض تجميع Port.

#### نقاط مهمة للامتحان

- LACP معيار مفتوح بوضعَي `active` و`passive`؛ PAgP خاص بـ Cisco بوضعَي `desirable` و`auto`؛ و`on` بلا تفاوض.
- `passive` + `passive` لا يعمل، و`auto` + `auto` لا يعمل.
- LACP: حتى 8 Ports نشطة في المجموعة (16 مع الاحتياط).
- الأعضاء يجب أن تتطابق في السرعة والـ Duplex ووضع الـ Port والـ VLANs.
- الطبقة الثالثة: `no switchport` على الأعضاء والـ Port-channel، والعنوان على الـ Port-channel.
- في `show etherchannel summary`: `S` طبقة ثانية، `R` طبقة ثالثة، `U` قيد الاستخدام، `P` مجمّع، `s` معلّق، `I` مستقل.

#### أسئلة مراجعة

1. ضبطت SW1 بـ `channel-group 1 mode passive` وSW2 بـ `channel-group 1 mode passive`. هل تتكون القناة؟
   <details><summary>الإجابة</summary>لا، لأن الوضع `passive` لا يبدأ التفاوض، ويحتاج طرفاً في `active`.</details>
2. لماذا لا يحجب STP أعضاء الـ EtherChannel رغم أنها Links متوازية؟
   <details><summary>الإجابة</summary>لأن STP يتعامل مع الـ Port-channel كـ Interface منطقية واحدة، فلا توجد Loop في نظره.</details>
3. عضو في القناة يظهر بالحالة `s`. ما المعنى وما السبب المرجح؟
   <details><summary>الإجابة</summary>الـ Port معلّق (Suspended) لأن إعداده لا يتوافق مع باقي الأعضاء، مثل اختلاف قائمة الـ VLANs أو الوضع أو السرعة.</details>
4. أين يوضع عنوان IP في EtherChannel من الطبقة الثالثة؟
   <details><summary>الإجابة</summary>على Interface `Port-channel` بعد `no switchport`، وليس على الـ Ports الأعضاء.</details>
5. قناة من 4 Links بسرعة 1 جيجابت. ما أقصى سرعة يمكن أن تصلها محادثة TCP واحدة بين جهازين؟
   <details><summary>الإجابة</summary>1 جيجابت تقريباً، لأن دالة التجزئة ترسل المحادثة الواحدة على Link واحد دائماً.</details>

#### اللابات وبنك الأسئلة

- [Lab 08-04: First LACP Bundles - Layer 2 Trunk and Layer 3 Routed EtherChannel from Scratch](../../../ccna/08-stp-and-etherchannel/labs/ccna-lab-08-04-first-lacp-bundles/README.md) — المستوى الأساسي.
- [Lab 08-02: LACP, PAgP and Static EtherChannel (Layer 2 and Layer 3)](../../../ccna/08-stp-and-etherchannel/labs/ccna-lab-08-02-lacp-etherchannel/README.md) — المستوى المتوسط.
- [Lab 08-03: Redundant Layer 2 Design - Failure Drills and Latent-Fault Analysis](../../../ccna/08-stp-and-etherchannel/labs/ccna-lab-08-03-l2-failure-analysis/README.md) — المستوى المتقدم.
- [بنك أسئلة الموضوع 2.4](../../../questions/ccna-200-301-v1.1/2.4.yaml) — 20 سؤالاً، ويمكن حلها في [محاكي الامتحانات](../../../exam/index.html) من «اختبار موضوع».
- [وحدة CCNA 08: STP وEtherChannel](../../../ccna/08-stp-and-etherchannel/README.md) للشرح الكامل بالإنجليزية.

<a id="topic-2.5.a"></a>
### 2.5.a — جسر الجذر والمنفذ الجذري وأسماء المنافذ الأخرى (Root port, root bridge (primary/secondary), and other port names)

#### الشرح

في شبكة Switches فيها Links احتياطية، يمكن أن يدور الـ Frame في Loop إلى ما لا نهاية، لأن الـ Ethernet Frame لا يحمل عداداً مثل TTL. **بروتوكول الـ Spanning Tree (Spanning Tree Protocol – STP)** يحل ذلك ببناء شجرة منطقية خالية من الـ Loops، فيحجب بعض الـ Ports ويُبقي الـ Links الاحتياطية جاهزة لوقت الحاجة. ونسخة Cisco المطلوبة في الامتحان هي **Rapid PVST+**، وهي نسخة من RSTP (المعيار 802.1w) تبني **شجرة مستقلة لكل VLAN**.

تتبادل الـ Switches رسائل تسمى **BPDU (Bridge Protocol Data Unit)**، وتمر الخوارزمية بثلاث خطوات:

**1. انتخاب الـ Root bridge.** يفوز الـ Switch صاحب **أصغر معرف Bridge (Bridge ID – BID)**. يتكون المعرف من:

- **الأولوية (Priority):** 4 بتات، قيمتها الافتراضية 32768، وتُغيَّر بمضاعفات 4096 فقط (0، 4096، 8192 ... 61440).
- **معرف النظام الممتد (Extended System ID):** 12 بتاً تساوي رقم الـ VLAN، ولذلك تظهر أولوية الـ Switch في VLAN 10 بقيمة 32768 + 10 = 32778.
- **عنوان MAC** للـ Switch، ويحسم التعادل إذا تساوت الأولوية.

إذا تُرك كل شيء افتراضياً، فاز الـ Switch صاحب أصغر MAC، وهو غالباً أقدم جهاز في الشبكة، وهذا تصميم سيئ. لذلك نحدد الـ Root يدوياً:

- `spanning-tree vlan 10 root primary` يجعل الأولوية 24576، أو أقل بـ 4096 من أولوية الـ Root الحالي إذا كانت أصغر من ذلك.
- `spanning-tree vlan 10 root secondary` يجعل الأولوية 28672، فيصبح الجهاز **الـ Secondary root** إذا سقط الأساسي.
- أو نكتب الأولوية مباشرة: `spanning-tree vlan 10 priority 4096`.

**2. اختيار الـ Root port.** كل Switch غير الـ Root يختار Port واحداً هو أقصر طريق إلى الـ Root. المعيار بالترتيب:

1. أقل **Root path cost**، وهو مجموع تكاليف الـ Links على الطريق إلى الـ Root.
2. عند التعادل: أقل BID لدى الـ Neighbor المرسل.
3. ثم أقل **Port priority** لدى الـ Neighbor (افتراضياً 128).
4. ثم أقل **Port number** لدى الـ Neighbor.

**3. اختيار الـ Designated port.** على كل Link (Segment) Port واحد معيَّن هو الأقرب إلى الـ Root، ويُرسل BPDUs على ذلك الـ Link. كل الـ Ports في الـ Root Bridge معيَّنة. وإذا تعادل طرفا الـ Link في الـ Cost، فاز صاحب أصغر BID.

**الـ Ports الباقية** لا هي جذرية ولا معيَّنة، فتُحجب. في RSTP تسمى:

- **الـ Alternate port:** طريق احتياطي إلى الـ Root عبر Switch آخر، جاهز ليصبح Root Port فوراً.
- **الـ Backup port:** يعمل Backup لـ Designated Port على الـ Link نفسه، ولا يظهر إلا مع وسط مشترك مثل Hub، وهو نادر.

| سرعة الـ Link | الـ Cost بالطريقة القصيرة (Short) | الـ Cost بالطريقة الطويلة (Long) |
|---|---|---|
| 10 ميجابت | 100 | 2,000,000 |
| 100 ميجابت | 19 | 200,000 |
| 1 جيجابت | 4 | 20,000 |
| 10 جيجابت | 2 | 2,000 |

الطريقة القصيرة هي المعتمدة في أسئلة الامتحان ما لم يُذكر غير ذلك. لكن انتبه في الأجهزة الحقيقية: الطريقة الافتراضية ليست واحدة في كل المنصات والإصدارات، فبعض الـ Switches الحديثة العاملة بـ IOS XE تستخدم الطريقة الطويلة افتراضياً، لذلك تحقق منها بالسطر `Pathcost method used` في `show spanning-tree summary`. ويمكن تغيير الطريقة بالأمر `spanning-tree pathcost method long` (أو `short`)، وتغيير الـ Cost لـ Port بعينه بالأمر `spanning-tree vlan <id> cost <n>`.

#### مثال عملي

ثلاثة Switches في مثلث، كل الـ Links 1 جيجابت (Cost 4)، في VLAN 10:

```mermaid
graph TD
  SW1["SW1 جذر أساسي<br/>24586"] ---|"Gi1/0/23 ↔ Gi1/0/23"| SW2["SW2 جذر احتياطي<br/>28682"]
  SW1 ---|"Gi1/0/24 ↔ Gi1/0/24"| SW3["SW3 افتراضي<br/>32778"]
  SW2 ---|"Gi1/0/22 ↔ Gi1/0/22"| SW3
```

- **الـ Root:** SW1 لأن أولويته 24586 هي الأصغر (24576 + 10).
- **الـ Root Port على SW2:** الطريق المباشر تكلفته 4، والطريق عبر SW3 تكلفته 8، فيُختار `Gi1/0/23`. والأمر نفسه على SW3 حيث يُختار `Gi1/0/24`.
- **الـ Link SW2–SW3:** الـ Cost من الطرفين إلى الـ Root متساوٍ (4)، فيفوز SW2 لأن BID الخاص به (28682) أصغر من 32778. الـ Port على SW2 معيَّن، والـ Port على SW3 **Alternate** ومحجوب.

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

المخرجات تمثيلية. على الـ Root Bridge نفسه تظهر العبارة `This bridge is the root` تحت Root ID.

#### الأخطاء الشائعة

- **كتابة أولوية ليست من مضاعفات 4096**، فيرفضها IOS ويعرض القيم المسموح بها.
- **نسيان أن الأولوية لكل VLAN**: جعل SW1 Root لـ VLAN 10 لا يجعله Root لـ VLAN 20.
- **الظن أن `root primary` دائم:** يحسب القيمة مرة واحدة وقت الإدخال، فإذا أُضيف لاحقاً Switch بأولوية أصغر فقد يسرق الـ Root.
- **مقارنة الـ Port Cost المحلي بدلاً من الـ Root Path Cost الكامل** عند تحديد الـ Root Port.
- **حسم التعادل بـ BID المحلي** بدلاً من BID الخاص بالـ Neighbor المرسل.

#### استكشاف الأعطال

1. `show spanning-tree root`: من الـ Root في كل VLAN، وما الـ Cost للطريق إليه من هذا الـ Switch؟
2. `show spanning-tree vlan <id>`: هل الـ Root هو المتوقع في التصميم؟ إذا كان الـ Root أحد الـ Access Switches، فالأولويات غير مضبوطة.
3. `show spanning-tree bridge`: أولوية الـ Switch في كل VLAN.
4. إذا كانت الحركة تسلك طريقاً طويلاً، فابحث عن Root Port غير متوقع بسبب Cost معدَّل يدوياً: `show running-config | include spanning-tree`.
5. `show spanning-tree detail | include ieee|from|occur` يكشف عدد تغيرات الـ Topology ومصدرها.

#### نقاط مهمة للامتحان

- الـ Root = أصغر BID = الأولوية + رقم الـ VLAN + MAC. الأولوية الافتراضية 32768 وتتغير بمضاعفات 4096.
- `root primary` يعطي 24576 (أو أقل بـ 4096 من الـ Root الحالي)، و`root secondary` يعطي 28672.
- ترتيب اختيار الـ Root Port: أقل Root Path Cost، ثم أقل BID لدى الـ Neighbor، ثم أقل Port priority لدى الـ Neighbor، ثم أقل Port number لدى الـ Neighbor.
- التكاليف القصيرة: 10M=100، 100M=19، 1G=4، 10G=2.
- كل الـ Ports في الـ Root Bridge معيَّنة، ولكل Link Designated Port واحد، والباقي Alternate أو Backup.

#### أسئلة مراجعة

1. ما أولوية Switch بالإعداد الافتراضي كما تظهر في VLAN 30؟
   <details><summary>الإجابة</summary>32768 + 30 = 32798.</details>
2. جهازا Switch بالأولوية نفسها 32778 في VLAN 10. كيف يُحسم الـ Root؟
   <details><summary>الإجابة</summary>بعنوان MAC، فيفوز الـ Switch صاحب العنوان الأصغر.</details>
3. لدى أحد الـ Switches طريقان إلى الـ Root: الأول Link مباشر بسرعة 100 ميجابت، والثاني يمر عبر Switch آخر على اثنين من الـ Links بسرعة 1 جيجابت. أيهما الـ Root Port؟
   <details><summary>الإجابة</summary>الطريق الثاني، لأن تكلفته 4 + 4 = 8، وهي أقل من 19 للـ Link المباشر.</details>
4. ما الفرق بين الـ Alternate Port والـ Backup Port في RSTP؟
   <details><summary>الإجابة</summary>البديل طريق احتياطي إلى الـ Root يستقبل BPDU أفضل من Switch آخر، والاحتياطي يحمي Port معيَّناً على الـ Link المشترك نفسه ويستقبل BPDU من الـ Switch نفسه.</details>
5. ما الأمر الذي يجعل SW2 الـ Secondary Root في VLAN 10، وما الأولوية الناتجة؟
   <details><summary>الإجابة</summary>`spanning-tree vlan 10 root secondary`، وتصبح الأولوية 28672، أي 28682 بعد إضافة رقم الـ VLAN.</details>

#### اللابات وبنك الأسئلة

- [Lab 08-01: Rapid PVST+ Root Tuning, PortFast, BPDU Guard and Root Guard](../../../ccna/08-stp-and-etherchannel/labs/ccna-lab-08-01-rapid-pvst-tuning/README.md) — المستوى الأساسي.
- [Lab 08-02: LACP, PAgP and Static EtherChannel (Layer 2 and Layer 3)](../../../ccna/08-stp-and-etherchannel/labs/ccna-lab-08-02-lacp-etherchannel/README.md) — المستوى المتوسط.
- [Lab 08-03: Redundant Layer 2 Design - Failure Drills and Latent-Fault Analysis](../../../ccna/08-stp-and-etherchannel/labs/ccna-lab-08-03-l2-failure-analysis/README.md) — المستوى المتقدم.
- [بنك أسئلة الموضوع 2.5.a](../../../questions/ccna-200-301-v1.1/2.5.a.yaml) — 20 سؤالاً، ويمكن حلها في [محاكي الامتحانات](../../../exam/index.html) من «اختبار موضوع».
- [وحدة CCNA 08: STP وEtherChannel](../../../ccna/08-stp-and-etherchannel/README.md) للشرح الكامل بالإنجليزية.

<a id="topic-2.5.b"></a>
### 2.5.b — حالات المنافذ وأدوارها (Port states and roles)

#### الشرح

يفصل RSTP بين أمرين: **الدور (Role)**، أي وظيفة الـ Port في الشجرة، و**الحالة (State)**، أي ما يفعله الـ Port بالـ Frames الآن. وقد بسّط RSTP حالات النسخة القديمة من STP ‏(802.1D) فصارت ثلاثاً بدلاً من خمس:

| STP بنسخته القديمة 802.1D | RSTP و Rapid PVST+ | يمرر البيانات؟ | يتعلم عناوين MAC؟ |
|---|---|---|---|
| Disabled | Discarding | لا | لا |
| Blocking | Discarding | لا | لا |
| Listening | Discarding | لا | لا |
| Learning | Learning | لا | نعم |
| Forwarding | Forwarding | نعم | نعم |

في مخرجات Cisco تظهر الحالة Discarding بالاختصار `BLK`، وLearning بـ `LRN`، وForwarding بـ `FWD`.

**الأدوار في RSTP:**

- **Root:** الـ Port الأقرب إلى الـ Root على كل Switch غير الـ Root، وحالته Forwarding.
- **Designated:** الـ Port الذي يخدم Link ما ويرسل عليه BPDUs، وحالته Forwarding.
- **Alternate:** طريق احتياطي إلى الـ Root، في Discarding.
- **Backup:** احتياطي لـ Designated Port على وسط مشترك، في Discarding.
- **Disabled:** وهو Port مطفأ إدارياً أو بلا Link.

**أنواع الـ Links (Link types)** تحدد مدى سرعة التقارب:

- **Point-to-point (P2p):** هو Link بين جهازي Switch بوضع Full duplex، ويسمح بالتقارب السريع.
- **Shared:** هو Link بوضع Half duplex (يفترض وجود Hub)، فيعود السلوك أبطأ.
- **Edge:** هو Port نحو جهاز طرفي، أي Port مفعّل عليه PortFast (الموضوع 2.5.c).

**لماذا RSTP سريع؟** في النسخة القديمة من STP كان الـ Port الجديد يمر بـ Listening ثم Learning، كل منهما 15 ثانية (Forward delay)، وكان اكتشاف فقدان الـ Root ينتظر الـ Max age البالغ 20 ثانية، فيصل التقارب إلى 30–50 ثانية. أما RSTP فيستخدم:

1. **آلية الاقتراح والموافقة (Proposal/Agreement):** على Link P2p، يرسل الـ Designated Port اقتراحاً، فيحجب الـ Neighbor منافذه غير الحافة مؤقتاً (Sync) ويرد بالموافقة، فينتقل الـ Port إلى Forwarding خلال جزء من الثانية.
2. **الانتقال الفوري إلى الـ Alternate Port** عند فقدان الـ Root Port.
3. **اكتشاف فقدان الـ Neighbor** بعد غياب 3 رسائل Hello (كل ثانيتين)، أي نحو 6 ثوانٍ، أو فوراً عند سقوط الـ Link فعلياً.

**تغير الـ Topology (Topology change):** في RSTP، يُعد تغيراً فقط انتقال Port غير حافة إلى Forwarding. حينها يرسل الـ Switch BPDUs بعلامة TC، ويمسح عناوين MAC المتعلمة على منافذه غير الحافة لكي يعاد تعلمها على المسار الجديد.

**تفعيل الوضع:** `spanning-tree mode rapid-pvst`، وهو الوضع الافتراضي على كثير من الـ Catalyst Switches الحديثة، وتظهر عبارة `protocol rstp` في المخرجات.

#### مثال عملي

تتبع ما يحدث على SW3 في الـ Topology المستخدمة في الموضوع 2.5.a عند انقطاع وصلته المباشرة بالـ Root SW1:

| الزمن | الحدث على SW3 |
|---|---|
| قبل العطل | `Gi1/0/24` Root FWD، و`Gi1/0/22` Altn BLK |
| لحظة سقوط الـ Link | يكتشف SW3 فقدان الـ Root Port فوراً من حالة الـ Link |
| بعد أجزاء من الثانية | يرقي الـ Alternate Port `Gi1/0/22` ليصبح Root، وينتقل إلى FWD |
| بعدها | يرسل BPDUs بعلامة TC، فتمسح الـ Switches جداول MAC على الـ Ports غير الحافة |

```text
SW3# show spanning-tree vlan 10 | begin Interface
Interface           Role Sts Cost      Prio.Nbr Type
------------------- ---- --- --------- -------- --------------------------------
Gi1/0/22            Root FWD 4         128.22   P2p
Gi1/0/5             Desg FWD 4         128.5    P2p Edge
```

المخرجات تمثيلية. لاحظ أن الـ Cost من SW3 إلى الـ Root أصبح 8 (4 إلى SW2 ثم 4 إلى SW1)، ويمكن رؤيتها في سطر `Cost` تحت Root ID.

#### الأخطاء الشائعة

- **الخلط بين الدور والحالة:** Alternate دور، وBLK حالة.
- **ذكر حالة Listening لـ RSTP**، وهي غير موجودة فيه.
- **الظن أن الـ Port في Learning يمرر البيانات**؛ هو يتعلم العناوين فقط.
- **ترك Links بين الـ Switches في Half duplex**، فتُعامل كـ Shared ويضيع التقارب السريع.
- **خلط Switches بأوضاع STP مختلفة** دون فهم أن RSTP يتراجع إلى السلوك القديم على الـ Port المواجه لـ Switch 802.1D.

#### استكشاف الأعطال

1. `show spanning-tree summary`: الوضع (`rapid-pvst`)، وأي ميزات حماية مفعّلة.
2. `show spanning-tree vlan <id>`: أعمدة Role وSts وType لكل Port. ظهور `Shr` بجانب الـ Port يعني أن الـ Link من نوع Shared.
3. `show spanning-tree interface <if> detail`: عدد الـ BPDUs المرسلة والمستقبلة على الـ Port.
4. إذا تكررت تغيرات الـ Topology، فاستخدم `show spanning-tree detail` لمعرفة الـ Port الذي جاء منه آخر تغير، وتتبعه حتى تصل إلى الـ Port غير المستقر.
5. إذا ظل Port يتنقل بين الحالات باستمرار فهذا يشير غالباً إلى مشكلة في الطبقة الأولى أو إلى غياب PortFast على الـ Ports الموصولة بالأجهزة الطرفية.

#### نقاط مهمة للامتحان

- حالات RSTP ثلاث: **Discarding وLearning وForwarding**.
- الأدوار: Root وDesignated وAlternate وBackup وDisabled؛ Root وDesignated فقط في Forwarding في الوضع المستقر.
- القيم الافتراضية للـ Timers: Hello ثانيتان، Max age 20 ثانية، Forward delay 15 ثانية.
- RSTP يعتبر الـ Neighbor مفقوداً بعد 3 رسائل Hello مفقودة (نحو 6 ثوانٍ).
- أنواع الـ Links: P2p (Full duplex)، Shared (Half duplex)، Edge (PortFast).
- `spanning-tree mode rapid-pvst` يفعّل Rapid PVST+، شجرة RSTP مستقلة لكل VLAN.

#### أسئلة مراجعة

1. ما الحالات في النسخة القديمة من STP التي تقابلها حالة Discarding في RSTP؟
   <details><summary>الإجابة</summary>Disabled وBlocking وListening.</details>
2. ما الفرق بين حالتي Learning وForwarding؟
   <details><summary>الإجابة</summary>في Learning يتعلم الـ Port عناوين MAC لكنه لا يمرر البيانات، وفي Forwarding يتعلم ويمرر.</details>
3. لماذا يحتاج RSTP Point-to-point Links للتقارب السريع؟
   <details><summary>الإجابة</summary>لأن آلية Proposal/Agreement تعمل فقط حين يوجد Neighbor واحد على الـ Link يمكنه الرد بالموافقة، وهذا مضمون في Link بوضع Full duplex بين جهازين.</details>
4. ما الحدث الذي يعده RSTP تغيراً في الـ Topology؟
   <details><summary>الإجابة</summary>انتقال Port غير حافة (Non-edge) إلى حالة Forwarding.</details>
5. لديك Port يظهر بالدور `Altn` والحالة `BLK`. ماذا يحدث له عند سقوط الـ Root Port؟
   <details><summary>الإجابة</summary>يصبح الـ Root Port الجديد وينتقل إلى Forwarding مباشرة تقريباً دون انتظار الـ Timers الخاصة بمرحلتي Listening وLearning.</details>

#### اللابات وبنك الأسئلة

- [Lab 08-01: Rapid PVST+ Root Tuning, PortFast, BPDU Guard and Root Guard](../../../ccna/08-stp-and-etherchannel/labs/ccna-lab-08-01-rapid-pvst-tuning/README.md) — المستوى الأساسي.
- [Lab 08-02: LACP, PAgP and Static EtherChannel (Layer 2 and Layer 3)](../../../ccna/08-stp-and-etherchannel/labs/ccna-lab-08-02-lacp-etherchannel/README.md) — المستوى المتوسط.
- [Lab 08-03: Redundant Layer 2 Design - Failure Drills and Latent-Fault Analysis](../../../ccna/08-stp-and-etherchannel/labs/ccna-lab-08-03-l2-failure-analysis/README.md) — المستوى المتقدم.
- [بنك أسئلة الموضوع 2.5.b](../../../questions/ccna-200-301-v1.1/2.5.b.yaml) — 20 سؤالاً، ويمكن حلها في [محاكي الامتحانات](../../../exam/index.html) من «اختبار موضوع».
- [وحدة CCNA 08: STP وEtherChannel](../../../ccna/08-stp-and-etherchannel/README.md) للشرح الكامل بالإنجليزية.

<a id="topic-2.5.c"></a>
### 2.5.c — ميزة PortFast (PortFast)

#### الشرح

حين يوصل جهاز طرفي مثل حاسوب أو طابعة بـ Port على الـ Switch، لا يعرف STP مسبقاً أن الطرف الآخر ليس Switch، فيعامل الـ Port بحذر. في النسخة القديمة من STP كان الـ Port يمر بحالتي Listening وLearning مدة 15 ثانية لكل منهما، أي **30 ثانية** قبل أن يمرر أي بيانات. وفي RSTP، الـ Designated Port الذي لا يتلقى موافقة (Agreement) من الطرف الآخر، وهذا حال الحاسوب الذي لا يتكلم STP أصلاً، يرجع إلى الانتقال البطيء بمؤقت Forward delay فيستغرق المدة نفسها تقريباً.

هذا التأخير يسبب مشكلات حقيقية: الحاسوب يقلع ويرسل طلب DHCP قبل أن يصبح الـ Port جاهزاً، فيفشل الطلب ويأخذ الجهاز عنواناً ذاتياً (APIPA) من `169.254.0.0/16`، أو ينتهي الـ Timeout المحدد للإقلاع عبر الشبكة (PXE).

**PortFast** يحل ذلك بتعريف الـ Port على أنه **Edge port**، فينتقل إلى **Forwarding فوراً** عند تشغيل الـ Link، متخطياً مرحلتي الانتظار. ويحقق فائدتين إضافيتين:

- **لا يولّد تغيرات في الـ Topology (TC):** إطفاء الحاسوب وتشغيله لا يجعل الـ Switches تمسح جداول MAC، وهذا مهم في شبكة فيها مئات الأجهزة التي تُطفأ وتُشغَّل يومياً.
- **لا يشارك في عملية Sync** في آلية Proposal/Agreement، فلا يُحجب مؤقتاً عند تقارب RSTP.

لكن PortFast **لا يوقف STP على الـ Port**: ما زال الـ Port يرسل BPDUs، وإذا استقبل BPDU فإنه **يفقد صفة الحافة فوراً** ويعود Port عادياً يشارك في الحسابات. هذه حماية مدمجة، لكنها ليست كافية وحدها، ولذلك يقترن PortFast دائماً بـ BPDU guard (الموضوع 2.5.d).

**طرق التفعيل:**

| الأمر | المكان | الأثر |
|---|---|---|
| `spanning-tree portfast` | Interface | يفعّل PortFast على Access Port |
| `spanning-tree portfast trunk` | Interface | يفعّله على Trunk Port نحو Server أو Hypervisor أو Access Point |
| `spanning-tree portfast default` | عام | يفعّله على **كل الـ Access Ports** دفعة واحدة |
| `spanning-tree portfast disable` | Interface | يستثني Port من التفعيل العام |

ملاحظة: في إصدارات IOS الأحدث (مثل IOS 15.2(2)E وما بعده وبعض إصدارات IOS XE) تأخذ هذه الأوامر الكلمة `edge`: على الـ Interface `spanning-tree portfast edge` و`spanning-tree portfast edge trunk`، وعاماً `spanning-tree portfast edge default` و`spanning-tree portfast edge bpduguard default`. والمعنى نفسه، وتختلف الصيغة المقبولة والصيغة التي تظهر في `show running-config` بحسب الإصدار، فاستخدم `?` للتأكد.

**أين لا تستخدمه؟** لا تفعّل PortFast أبداً على Port نحو Switch أو Hub أو Bridge، لأن الـ Port سيمرر فوراً قبل أن يكتشف STP الـ Loop، فتنشأ عاصفة Broadcast قصيرة على الأقل.

#### مثال عملي

تفعيل PortFast على الـ Port الموصول بالحاسوب `Gi1/0/5` (مخرجات تمثيلية للتحذير):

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

كلمة `Edge` في عمود Type تؤكد أن الـ Port يعمل كـ Edge Port.

**المقارنة الزمنية عند تشغيل الحاسوب:**

| السيناريو | الزمن حتى يمرر الـ Port البيانات |
|---|---|
| Port دون PortFast، والطرف لا يرد بـ Agreement | نحو 30 ثانية (15 + 15) |
| Port مفعّل عليه PortFast | فوراً بعد صعود الـ Link |

**التفعيل العام مع الاستثناء:** في Access Switch من 48 Port، أسرع طريقة هي `spanning-tree portfast default` ثم `spanning-tree portfast disable` على الـ Uplink Ports إن كانت في وضع Access، أما الـ Trunk Ports فلا يشملها الأمر العام أصلاً.

#### الأخطاء الشائعة

- **تفعيل PortFast على Port نحو Switch آخر**، فتنشأ Loop مؤقتة عند التشغيل.
- **الظن أن PortFast يوقف STP على الـ Port.** الـ Port ما زال يرسل BPDUs ويفقد الصفة عند استقبالها.
- **تفعيل `spanning-tree portfast` على Trunk Port** وتوقع أن يعمل، بينما المطلوب `spanning-tree portfast trunk`.
- **ترك الـ Ports الموصولة بالمستخدمين دون PortFast**، ثم الشكوى من فشل DHCP بعد الإقلاع.
- **تفعيل PortFast دون BPDU guard** على Ports يستطيع المستخدمون الوصول إليها.

#### استكشاف الأعطال

1. جهاز يحصل على عنوان `169.254.x.x` بعد الإقلاع ثم يعمل لاحقاً: تحقق من PortFast بـ `show spanning-tree interface <if> portfast`.
2. `show spanning-tree vlan <id>`: هل تظهر كلمة `Edge` بجانب الـ Port؟ إذا اختفت، فربما استقبل الـ Port BPDU.
3. `show spanning-tree summary`: يبين هل `Portfast Default` مفعّل عاماً.
4. `show spanning-tree interface <if> detail`: عدد BPDUs المستقبلة على Edge Port يجب أن يكون صفراً.
5. إذا كثرت تغيرات الـ Topology في `show spanning-tree detail` وكان مصدرها Ports موصولة بالمستخدمين، فهذا يعني غياب PortFast عنها.

#### نقاط مهمة للامتحان

- PortFast يجعل الـ Port **Edge** فينتقل إلى **Forwarding فوراً**، ولا يولّد تغيرات Topology.
- يُستخدم فقط على Ports نحو **جهاز طرفي واحد** (أو Server/Hypervisor بـ `portfast trunk`).
- `spanning-tree portfast default` العام يشمل **Access Ports فقط**.
- الـ Port المفعّل عليه PortFast إذا استقبل BPDU **يفقد صفة الحافة** ويعود Port عادياً.
- يظهر في المخرجات بكلمة `Edge` في عمود Type.

#### أسئلة مراجعة

1. ما المشكلة التي يحلها PortFast على الـ Ports الموصولة بالحواسيب؟
   <details><summary>الإجابة</summary>تأخير نحو 30 ثانية قبل أن يمرر الـ Port البيانات، وهو ما يسبب فشل طلبات DHCP أو الإقلاع عبر الشبكة.</details>
2. ماذا يحدث لـ Port مفعّل عليه PortFast إذا استقبل BPDU، دون وجود ميزات حماية أخرى؟
   <details><summary>الإجابة</summary>يفقد صفة الحافة ويعود Port عادياً يشارك في حسابات STP.</details>
3. هل يشمل الأمر `spanning-tree portfast default` الـ Trunk Ports؟
   <details><summary>الإجابة</summary>لا، يشمل الـ Access Ports فقط. الـ Trunk Ports تحتاج `spanning-tree portfast trunk` على كل Interface.</details>
4. لماذا يقلل PortFast من مسح جداول MAC في الشبكة؟
   <details><summary>الإجابة</summary>لأن تغير حالة Edge Port لا يُعد تغيراً في الـ Topology، فلا تُرسل BPDUs بعلامة TC عند تشغيل الأجهزة وإطفائها.</details>
5. لديك Port متصل بـ Virtual Server يحمل عدة VLANs. كيف تجعله يمرر فوراً؟
   <details><summary>الإجابة</summary>بالأمر `spanning-tree portfast trunk` على الـ Interface، مع التأكد من أن الـ Server لا يقوم بعمل Bridge للـ Frames بين منافذه.</details>

#### اللابات وبنك الأسئلة

- [Lab 08-01: Rapid PVST+ Root Tuning, PortFast, BPDU Guard and Root Guard](../../../ccna/08-stp-and-etherchannel/labs/ccna-lab-08-01-rapid-pvst-tuning/README.md) — المستوى الأساسي.
- [Lab 03-02: Access-Port Standards, Storm Control and MAC Address Table Management](../../../ccna/03-ethernet-and-switching/labs/ccna-lab-03-02-interface-tuning-storm-control/README.md) — المستوى المتوسط.
- [Lab 03-03: Err-Disabled Ports, Violation Handling and MAC Flapping Investigation](../../../ccna/03-ethernet-and-switching/labs/ccna-lab-03-03-errdisable-mac-flapping/README.md) — المستوى المتقدم.
- [Lab 08-03: Redundant Layer 2 Design - Failure Drills and Latent-Fault Analysis](../../../ccna/08-stp-and-etherchannel/labs/ccna-lab-08-03-l2-failure-analysis/README.md) — المستوى المتقدم.
- [بنك أسئلة الموضوع 2.5.c](../../../questions/ccna-200-301-v1.1/2.5.c.yaml) — 20 سؤالاً، ويمكن حلها في [محاكي الامتحانات](../../../exam/index.html) من «اختبار موضوع».
- [وحدة CCNA 08: STP وEtherChannel](../../../ccna/08-stp-and-etherchannel/README.md) للشرح الكامل بالإنجليزية.

<a id="topic-2.5.d"></a>
### 2.5.d — ميزات حماية STP: Root guard وLoop guard وBPDU filter وBPDU guard (Root guard, loop guard, BPDU filter, and BPDU guard)

#### الشرح

STP يثق بأي BPDU تصله، وهذا يفتح الباب لمشكلات: Switch جديد بأولوية منخفضة يسرق الـ Root، أو مستخدم يوصل Switch صغيراً بالـ Port في مكتبه، أو Link من الألياف يتعطل أحد اتجاهيه فيتوقف وصول BPDUs ويظن الـ Switch أن الطريق خالٍ فيفتح Loop. تقدم Cisco أربع ميزات للحماية، لكل منها مكانها:

**1. BPDU guard.** يُفعَّل على الـ Edge Ports (PortFast). إذا استقبل الـ Port **أي BPDU**، يضعه الـ Switch فوراً في حالة **err-disabled** (مطفأ بسبب خطأ). المنطق: الـ Port الموصول بحاسوب لا يجب أن يسمع BPDU أبداً، فإن سمعها فهناك Switch غير مصرح به. التفعيل على الـ Interface بـ `spanning-tree bpduguard enable`، أو عاماً على كل الـ Ports المفعّل عليها PortFast بـ `spanning-tree portfast bpduguard default`. يعود الـ Port إما يدوياً بـ `shutdown` ثم `no shutdown`، أو تلقائياً إذا فُعّل `errdisable recovery cause bpduguard` مع مؤقت `errdisable recovery interval <ثوان>` (الافتراضي 300 ثانية).

**2. BPDU filter.** يمنع إرسال BPDUs واستقبالها، وله سلوكان مختلفان جداً:

- **على الـ Interface** (`spanning-tree bpdufilter enable`): الـ Port لا يرسل ولا يعالج أي BPDU، أي أن **STP معطل فعلياً** عليه. خطير، لأن وصل Switch به قد ينشئ Loop دائمة.
- **عاماً** (`spanning-tree portfast bpdufilter default`): يطبق فقط على الـ Ports العاملة بـ PortFast. الـ Port يرسل بضع BPDUs عند صعوده ثم يتوقف، وإذا استقبل BPDU **يفقد صفة PortFast والفلتر** ويعود Port عادياً. أكثر أماناً من صيغة الـ Interface.

**3. Root guard.** يُفعَّل على الـ Ports **المعيَّنة** التي لا يجب أبداً أن يأتي منها الـ Root، مثل الـ Ports في الـ Distribution Switches المتجهة نحو الـ Access Switches، أو الـ Ports المتجهة نحو شبكة عميل. إذا وصلت BPDU **أفضل (Superior)** من الـ Root الحالي، يضع الـ Port في حالة **root-inconsistent** فيحجبه، ويعود **تلقائياً** عندما تتوقف تلك BPDUs. الأمر: `spanning-tree guard root`.

**4. Loop guard.** يُفعَّل على الـ Ports **غير المعيَّنة** (Root وAlternate) بين الـ Switches. المشكلة التي يعالجها: إذا توقفت BPDUs عن الوصول إلى Alternate Port بسبب عطل باتجاه واحد (Unidirectional link)، فإن STP دون هذه الميزة يظن أن الطريق صار حراً ويجعل الـ Port معيَّناً ويمرر، فتنشأ Loop. مع Loop guard، يذهب الـ Port إلى حالة **loop-inconsistent** محجوباً بدلاً من ذلك، ويعود تلقائياً حين تعود BPDUs. الأمر على الـ Interface `spanning-tree guard loop`، أو عاماً `spanning-tree loopguard default`. ولا يمكن تفعيل Root guard وLoop guard معاً على الـ Port نفسه.

| الميزة | أين تُفعَّل | المحفّز | ردة الفعل | العودة |
|---|---|---|---|---|
| BPDU guard | الـ Edge Ports | استقبال أي BPDU | err-disabled | يدوية أو errdisable recovery |
| BPDU filter (Interface) | Ports مختارة بعناية | — | لا إرسال ولا استقبال BPDU | — |
| BPDU filter (عام) | الـ Ports المفعّل عليها PortFast | استقبال BPDU | يفقد PortFast والفلتر | تلقائية |
| Root guard | Designated Ports نحو الأطراف | BPDU أفضل | root-inconsistent (محجوب) | تلقائية عند توقف BPDU الأفضل |
| Loop guard | الـ Root Ports والـ Alternate Ports | توقف وصول BPDUs | loop-inconsistent (محجوب) | تلقائية عند عودة BPDUs |

#### مثال عملي

مستخدم وصل Switch منزلياً بـ Port `Gi1/0/5` المحمي بـ BPDU guard (مخرجات تمثيلية):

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

بعد إزالة الـ Switch المخالف:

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

**Root guard على الـ Distribution Switch** في الـ Downlink Port نحو Access Switch أعلن نفسه Root بالخطأ:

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

بمجرد تصحيح أولوية الـ Access Switch، تتوقف BPDUs الأفضل ويعود الـ Port إلى العمل دون تدخل.

#### الأخطاء الشائعة

- **وضع Root guard على الـ Root Port** في الـ Access Switch، فيُحجب الطريق الشرعي إلى الـ Root.
- **استخدام BPDU filter على الـ Interface لـ «إسكات» التحذيرات**، فيتعطل STP وتنشأ Loop عند أول خطأ توصيل.
- **انتظار عودة الـ Port الذي أطفأه BPDU guard تلقائياً** دون تفعيل errdisable recovery.
- **إعادة تشغيل الـ Port قبل إزالة الجهاز المخالف**، فيعود err-disabled فوراً.
- **الخلط بين ردتي الفعل:** BPDU guard يطفئ الـ Port (err-disabled)، أما Root guard وLoop guard فيحجبانه مؤقتاً ويبقى `up`.

#### استكشاف الأعطال

1. `show interfaces status err-disabled`: يكشف الـ Ports المطفأة وسبب ذلك (`bpduguard`).
2. `show errdisable recovery`: هل الاسترداد التلقائي مفعّل لهذا السبب، وكم بقي من الـ Timer؟
3. `show spanning-tree inconsistentports`: يعرض الـ Ports المحجوبة بسبب Root guard أو Loop guard أو عدم تطابق الـ Native VLAN.
4. `show spanning-tree summary`: يعرض الميزات المفعّلة عاماً (BPDU guard default، Loopguard default، BPDU filter default).
5. `show spanning-tree interface <if> detail`: يبين الميزات المفعّلة على Designated Port وعدد BPDUs المرسلة والمستقبلة.

#### نقاط مهمة للامتحان

- **BPDU guard:** على الـ Ports المفعّل عليها PortFast، أي BPDU تعني **err-disabled**.
- **Root guard:** على الـ Designated Ports، BPDU أفضل تعني **root-inconsistent** مع عودة تلقائية.
- **Loop guard:** على الـ Root/Alternate Ports، توقف BPDUs يعني **loop-inconsistent** بدلاً من فتح Loop.
- **BPDU filter على الـ Interface يعطل STP عملياً**، وصيغته العامة تطبق على الـ Ports المفعّل عليها PortFast وتلغى عند استقبال BPDU.
- الاسترداد من err-disabled: `shutdown`/`no shutdown` أو `errdisable recovery cause bpduguard` (الـ Timer الافتراضي 300 ثانية).

#### أسئلة مراجعة

1. ما الفرق في ردة الفعل بين BPDU guard وRoot guard؟
   <details><summary>الإجابة</summary>BPDU guard يطفئ الـ Port في حالة err-disabled عند أي BPDU، ويحتاج استرداداً. Root guard يحجب الـ Port فقط في حالة root-inconsistent عند BPDU أفضل، ويعود تلقائياً.</details>
2. على أي Ports يُفعَّل Loop guard، ولماذا؟
   <details><summary>الإجابة</summary>على الـ Root Ports والـ Alternate Ports بين الـ Switches، لأنها الـ Ports التي قد تتحول خطأً إلى معيَّنة إذا توقفت BPDUs بسبب Link معطل في اتجاه واحد.</details>
3. لماذا تعد صيغة BPDU filter على الـ Interface خطيرة؟
   <details><summary>الإجابة</summary>لأنها توقف إرسال BPDUs ومعالجتها كلياً، فلا يكتشف STP الـ Loop إذا وُصل Switch بالـ Port.</details>
4. لديك Port في حالة err-disabled بسبب BPDU guard، ولم يُفعَّل أي استرداد. كيف تعيده؟
   <details><summary>الإجابة</summary>بإزالة الجهاز المخالف ثم `shutdown` و`no shutdown` على الـ Interface.</details>
5. أين تضع Root guard في شبكة من طبقتين (توزيع ووصول) جذرها في الـ Distribution Switch؟
   <details><summary>الإجابة</summary>على الـ Downlink Ports في الـ Distribution Switch المتجهة نحو الـ Access Switches، لأنه لا ينبغي أن يأتي منها Root أفضل.</details>

#### اللابات وبنك الأسئلة

- [Lab 08-01: Rapid PVST+ Root Tuning, PortFast, BPDU Guard and Root Guard](../../../ccna/08-stp-and-etherchannel/labs/ccna-lab-08-01-rapid-pvst-tuning/README.md) — المستوى الأساسي.
- [Lab 03-02: Access-Port Standards, Storm Control and MAC Address Table Management](../../../ccna/03-ethernet-and-switching/labs/ccna-lab-03-02-interface-tuning-storm-control/README.md) — المستوى المتوسط.
- [Lab 03-03: Err-Disabled Ports, Violation Handling and MAC Flapping Investigation](../../../ccna/03-ethernet-and-switching/labs/ccna-lab-03-03-errdisable-mac-flapping/README.md) — المستوى المتقدم.
- [Lab 08-03: Redundant Layer 2 Design - Failure Drills and Latent-Fault Analysis](../../../ccna/08-stp-and-etherchannel/labs/ccna-lab-08-03-l2-failure-analysis/README.md) — المستوى المتقدم.
- [بنك أسئلة الموضوع 2.5.d](../../../questions/ccna-200-301-v1.1/2.5.d.yaml) — 20 سؤالاً، ويمكن حلها في [محاكي الامتحانات](../../../exam/index.html) من «اختبار موضوع».
- [وحدة CCNA 08: STP وEtherChannel](../../../ccna/08-stp-and-etherchannel/README.md) للشرح الكامل بالإنجليزية.

<a id="topic-2.6"></a>
### 2.6 — معماريات Cisco اللاسلكية وأوضاع نقاط الوصول (Describe Cisco Wireless Architectures and AP modes)

#### الشرح

**الـ Access Point (AP)** هو الـ Bridge بين الـ Wireless Clients والشبكة السلكية. والسؤال المعماري هو: أين تعيش «العقلية» التي تدير الإعدادات والأمان والتجوال والترددات؟ تقدم Cisco عدة إجابات:

**1. المعمارية المستقلة (Autonomous).** كل AP جهاز قائم بذاته، يحمل إعداده الكامل (SSIDs وVLANs وكلمات المرور)، ويُدار منفرداً عبر CLI أو Web UI. مناسبة لمكتب صغير فيه نقطة أو نقطتان، لكنها لا تتوسع: تغيير كلمة مرور الشبكة في 50 نقطة يعني 50 عملية إعداد، والتجوال بين النقاط وتنسيق القنوات يدويان. وعادة يوصل الـ Autonomous AP بـ Trunk Port إذا خدم أكثر من VLAN.

**2. المعمارية المركزية بالـ Controller (Controller-based / Split-MAC).** النقاط هنا **خفيفة (Lightweight AP – LAP)** لا تحمل إعداداً دائماً، وتعمل مع **الـ Wireless LAN Controller (WLC)**. تنقسم وظائف طبقة MAC في 802.11 بين الطرفين، ولهذا تسمى **Split-MAC**:

| يبقى على الـ AP (الوظائف الآنية) | ينتقل إلى الـ WLC (وظائف الإدارة) |
|---|---|
| إرسال إشارات Beacon والرد على Probe | المصادقة وربط الـ Clients (Association) |
| إرسال الإقرارات (ACK) وإعادة الإرسال | إدارة التجوال (Roaming) بين النقاط |
| التشفير وفك التشفير على الهواء | إدارة الترددات: القنوات والقدرة (RRM) |
| ترتيب الـ Frames وأولوياتها في الوقت الحقيقي | الـ Security Policies والـ QoS وربط الـ SSID بالـ VLAN |

يتواصل الطرفان بـ Tunnel **CAPWAP (Control And Provisioning of Wireless Access Points)** عبر **UDP 5246 للتحكم** (مشفر بـ DTLS) و**UDP 5247 للبيانات**. تكتشف النقطة عنوان الـ Controller بإحدى الطرق: Broadcast محلي في شبكتها الفرعية، أو **خيار DHCP رقم 43**، أو استعلام DNS عن الاسم `CISCO-CAPWAP-CONTROLLER.<domain>`، أو من ذاكرتها لـ Controller انضمت إليه سابقاً. الـ Controller قد يكون جهازاً مستقلاً (مثل Catalyst 9800 أو طرازات AireOS الأقدم)، أو مدمجاً في Access Point بما يسمى **EWC (Embedded Wireless Controller)** للمواقع الصغيرة.

**3. المعمارية السحابية (Cloud-based).** مثل منصة Meraki: كل نقطة تتصل عبر الإنترنت بلوحة تحكم سحابية تُدار منها الإعدادات والمراقبة والتحديثات، بينما **حركة الـ Clients لا تمر بالسحابة** بل تخرج محلياً. مناسبة للمؤسسات الموزعة بلا فريق تقني في كل فرع.

**4. الفروع مع Controller مركزي (FlexConnect).** إدارة مركزية من WLC في المقر الرئيسي، مع **تحويل محلي (Local switching)** لحركة الـ Clients في الفرع حتى لا تعبر الـ WAN. وإذا انقطع الاتصال بالـ Controller يستمر الـ Clients المتصلون حالياً في العمل.

**أوضاع الـ Lightweight APs ‏(AP modes):**

| الوضع | ماذا يفعل | يخدم الـ Clients؟ |
|---|---|---|
| Local | الوضع الافتراضي؛ كل حركة الـ Clients داخل CAPWAP Tunnel إلى الـ WLC، ويقضي وقتاً قصيراً في مسح القنوات الأخرى | نعم |
| FlexConnect | تحويل محلي لحركة الـ Clients إلى VLANs في الفرع، ويتحمل انقطاع الـ WAN | نعم |
| Monitor | يمسح كل القنوات لكشف النقاط الدخيلة (Rogue) وأنظمة IDS وتحديد المواقع | لا |
| Sniffer | يلتقط Frames 802.11 على قناة محددة ويرسلها إلى جهاز تحليل مثل Wireshark | لا |
| Rogue Detector | يراقب الشبكة السلكية لمطابقة عناوين النقاط الدخيلة المكتشفة لاسلكياً | لا |
| SE-Connect | يحول النقطة إلى محلل طيف (Spectrum analyzer) لاكتشاف التداخل الصادر عن مصادر غير Wi-Fi | لا |
| Bridge / Mesh | يربط نقاطاً لاسلكياً ببعضها أو يربط مبنيين، ويمكن أن يخدم الـ Clients | حسب التصميم |
| Flex+Bridge | الجمع بين FlexConnect والشبكة المتداخلة (Mesh) | نعم |

#### مثال عملي

**تصميم لمؤسسة بمقر رئيسي وثلاثة فروع ومستودع:**

| الموقع | الحاجة | المعمارية / الوضع المختار | السبب |
|---|---|---|---|
| المقر (200 نقطة) | إدارة موحدة وتجوال سلس | WLC Catalyst 9800 + نقاط في وضع Local | الحركة محلية في الحرم أصلاً |
| الفروع الثلاثة | استمرار العمل إذا انقطعت الـ WAN | FlexConnect مع تحويل محلي | لا تعبر حركة الـ Clients الـ WAN |
| مستودع مفتوح دون Cables | ربط مبنى بعيد | نقاط في وضع Bridge/Mesh | لا توجد بنية سلكية |
| نقطتان مخصصتان في المقر | كشف النقاط الدخيلة باستمرار | وضع Monitor | مسح كامل للقنوات دون خدمة Clients |

**مسار انضمام نقطة خفيفة (Packet walk-through):**

1. تحصل النقطة على الطاقة عبر PoE وتقلع.
2. تطلب عنواناً بـ DHCP في الـ Management VLAN ‏`10.10.50.0/24`، ويرد الـ Server بخيار 43 يحمل عنوان الـ Controller `10.10.99.10`.
3. ترسل طلب CAPWAP Discovery إلى الـ Controller على UDP 5246، فيرد.
4. تبني النقطة DTLS Session مع الـ Controller، ويتحقق الطرفان من الشهادات (ولذلك يجب أن يكون الوقت صحيحاً).
5. ترسل Join Request، فيرسل الـ Controller الإعداد، وقد يطلب تحديث البرنامج.
6. تبدأ النقطة ببث الـ SSIDs، وتمر حركة الـ Clients في الـ Data Tunnel على UDP 5247.

#### الأخطاء الشائعة

- **الظن أن الحركة في المعمارية السحابية تمر بالسحابة.** الإدارة فقط هي السحابية.
- **حجب UDP 5246 و5247 بقائمة تحكم** بين النقاط والـ Controller، فلا تنضم النقاط.
- **وضع نقطة في Monitor ثم الاستغراب من عدم ظهور الـ SSID.**
- **الخلط بين FlexConnect والوضع Local** من ناحية مسار البيانات.
- **عكس توزيع وظائف Split-MAC**، مثل نسبة إدارة الترددات إلى النقطة.

#### استكشاف الأعطال

1. نقطة لا تنضم: هل تحصل على عنوان IP؟ تحقق من DHCP وخيار 43 أو سجل DNS.
2. هل يصل الـ Controller من شبكة النقطة؟ اختبر التوجيه وقوائم التحكم على UDP 5246/5247.
3. على Catalyst 9800 استخدم `show ap summary` و`show wireless stats ap join summary` لمعرفة حالة الانضمام وسبب الفشل.
4. فشل DTLS غالباً سببه وقت خاطئ على الـ Controller؛ تحقق من NTP.
5. الـ Clients في الفرع ينقطعون مع انقطاع الـ WAN: تأكد أن النقطة في وضع FlexConnect وأن التحويل المحلي مفعّل على الـ WLAN.

#### نقاط مهمة للامتحان

- المعماريات: **Autonomous** وController-based (**Split-MAC**) و**Cloud-based** (مثل Meraki) وFlexConnect للفروع وEWC.
- CAPWAP: **UDP 5246 للتحكم (DTLS)** و**UDP 5247 للبيانات**.
- الوضع الافتراضي للنقطة الخفيفة **Local**، وكل حركة الـ Clients فيه تمر بالـ WLC.
- Monitor وSniffer وRogue Detector وSE-Connect **لا تخدم الـ Clients**.
- اكتشاف الـ Controller: Broadcast محلي، **DHCP option 43**، DNS `CISCO-CAPWAP-CONTROLLER`، أو Controller معروف سابقاً.

#### أسئلة مراجعة

1. أي وظيفة تبقى على النقطة في معمارية Split-MAC: إرسال Beacon أم إدارة التجوال؟
   <details><summary>الإجابة</summary>إرسال Beacon، لأنه وظيفة آنية. أما التجوال فيديره الـ Controller.</details>
2. فرع بعيد يجب أن يستمر عملاؤه في الوصول إلى الـ Server المحلي إذا انقطعت الـ WAN. أي وضع تختار؟
   <details><summary>الإجابة</summary>FlexConnect مع التحويل المحلي.</details>
3. ما وظيفة الوضع Sniffer؟
   <details><summary>الإجابة</summary>التقاط Frames 802.11 على قناة محددة وإرسالها إلى جهاز يشغّل أداة تحليل مثل Wireshark.</details>
4. ما رقما الـ Port المستخدمان في CAPWAP، وأيهما مشفر افتراضياً؟
   <details><summary>الإجابة</summary>UDP 5246 للتحكم وهو مشفر بـ DTLS دائماً، وUDP 5247 للبيانات وتشفيره اختياري.</details>
5. ما الفرق الأساسي بين المعمارية المستقلة والسحابية من ناحية الإدارة؟
   <details><summary>الإجابة</summary>في المستقلة تُدار كل نقطة منفردة بإعدادها الخاص، وفي السحابية تُدار كل النقاط من لوحة تحكم مركزية على الإنترنت.</details>

#### اللابات وبنك الأسئلة

- [Lab 11-01: WLC-based WLAN with WPA2/WPA3-PSK and an 802.1X enterprise SSID](../../../ccna/11-wireless-networking/labs/ccna-lab-11-01-wlc-wlan-wpa2-wpa3/README.md) — المستوى الأساسي.
- [Lab 11-02: Campus WLC Integration - LAG, DHCP Relay, AP Groups, Guest Isolation and a FlexConnect Branch](../../../ccna/11-wireless-networking/labs/ccna-lab-11-02-campus-wlc-integration/README.md) — المستوى المتوسط.
- [Lab 11-03: Wireless Troubleshooting - AP Join, VLAN Mapping, RADIUS/802.1X and Guest Isolation Faults](../../../ccna/11-wireless-networking/labs/ccna-lab-11-03-wireless-troubleshooting/README.md) — المستوى المتقدم.
- [بنك أسئلة الموضوع 2.6](../../../questions/ccna-200-301-v1.1/2.6.yaml) — 20 سؤالاً، ويمكن حلها في [محاكي الامتحانات](../../../exam/index.html) من «اختبار موضوع».
- [وحدة CCNA 11: الشبكات اللاسلكية](../../../ccna/11-wireless-networking/README.md) للشرح الكامل بالإنجليزية.

<a id="topic-2.7"></a>
### 2.7 — التوصيلات الفيزيائية لمكونات الشبكة اللاسلكية (Describe physical infrastructure connections of WLAN components (AP, WLC, access/trunk ports, and LAG))

#### الشرح

الشبكة اللاسلكية تعتمد في النهاية على الشبكة السلكية. فكل Access Point موصول بـ Port على Switch، وكل Controller موصول بـ Switch، وطريقة إعداد هذه الـ Ports تعتمد على **مسار حركة الـ Clients**: هل تدخل الشبكة السلكية عند النقطة، أم عند الـ Controller؟

**توصيل الـ Access Points:**

- **نقطة خفيفة في وضع Local:** كل حركة الـ Clients مغلفة داخل CAPWAP ومتجهة إلى الـ Controller، فلا ترى الشبكة السلكية إلا عنوان IP الخاص بالنقطة نفسها. لذلك يكفي **Access Port** في الـ Management VLAN الخاصة بالنقاط.
- **نقطة في وضع FlexConnect مع التحويل المحلي:** النقطة نفسها تضع حركة الـ Clients في VLANs مختلفة، فتحتاج **Trunk Port** يكون فيه الـ **Native VLAN هي الـ Management VLAN الخاصة بالنقطة** (لأن النقطة ترسل حركتها الخاصة Untagged)، والـ VLANs المسموح بها هي الـ VLANs الخاصة بالـ Clients.
- **نقطة مستقلة (Autonomous) بأكثر من SSID:** هي أيضاً تحول الحركة بنفسها، فتحتاج **Trunk**.

**الطاقة عبر الإيثرنت (PoE)** هي الطريقة المعتادة لتغذية النقاط، فلا حاجة لمقبس كهرباء في السقف:

| المعيار | الاسم | القدرة عند الـ Port في الـ Switch |
|---|---|---|
| 802.3af | PoE | 15.4 واط |
| 802.3at | PoE+ | 30 واط |
| 802.3bt Type 3 | UPOE / PoE++ | 60 واط |
| 802.3bt Type 4 | PoE++ | 90 واط |

النقاط الحديثة متعددة الراديوهات تحتاج غالباً PoE+ أو أكثر، وإلا عملت بقدرات منقوصة. ويجب حساب **ميزانية الطاقة (Power budget)** للـ Switch كله، لا لكل Port فقط.

**توصيل الـ WLC:** الـ Controller يحمل حركة كل الـ Clients من كل الـ VLANs، إضافة إلى الإدارة، فيوصل دائماً بـ **Trunk Port**. للـ Controller أنواع من الـ Physical Ports:

- **الـ Ports الخاصة بنظام التوزيع (Distribution System ports):** الـ Ports الأساسية التي تحمل الإدارة وحركة الـ Clients والـ CAPWAP، وتوصل بـ Trunk.
- **الـ Port الخاص بالخدمة (Service port):** للإدارة خارج النطاق (Out-of-band) وللاسترداد، ولا يحمل حركة Clients، ويوصل بـ Access Port.
- **الـ Port الخاص بالتكرار (Redundancy port):** لربط متحكمين في وضع التوفر العالي (HA SSO).
- **الـ Console Port:** للإعداد الأولي.

وعلى المستوى المنطقي، تربط وحدات AireOS كل WLAN بـ **Dynamic interface**، وهي VLAN وعنوان IP على الـ Controller، وتوجد **الـ Interface الخاصة بالإدارة (Management interface)** التي تنضم إليها النقاط، و**الـ Virtual interface** المستخدمة في إعادة التوجيه لصفحات الويب وDHCP relay، وتُعطى عادة عنواناً غير قابل للتوجيه مثل `192.0.2.1`.

**تجميع الـ Links (LAG)** على الـ Controller يجمع الـ Distribution System Ports في Link منطقي واحد للسعة والتحمل، تماماً مثل EtherChannel. النقطة الحاسمة للامتحان: الـ Controllers العاملة بنظام **AireOS لا تتفاوض بـ LACP ولا PAgP**، فيجب أن يكون الطرف المقابل على الـ Switch **`channel-group <n> mode on`**. أما الـ Controllers من طراز Catalyst 9800 (بنظام IOS XE) فتدعم LACP إلى جانب الوضع الثابت `on`. ومع LAG تمر كل الحركة على الـ Link المجمَّع، فإذا سقط Port استمرت الخدمة على الباقي.

```mermaid
graph LR
  AP1["AP وضع Local"] -- "Access: VLAN 50 + PoE+" --> SW1["سويتش وصول"]
  AP2["AP وضع FlexConnect"] -- "Trunk: native 50, VLANs 10,20" --> SW2["سويتش الفرع"]
  SW1 -- Trunk --> DSW["سويتش التوزيع"]
  DSW -- "LAG mode on: Po10 Trunk" --> WLC["WLC AireOS"]
```

#### مثال عملي

**الـ Port الموصول بنقطة في وضع Local:**

```text
SW1(config)# interface GigabitEthernet1/0/10
SW1(config-if)# description AP-LOCAL-FLOOR2
SW1(config-if)# switchport mode access
SW1(config-if)# switchport access vlan 50
SW1(config-if)# spanning-tree portfast
SW1(config-if)# power inline auto
```

**الـ Port الموصول بنقطة FlexConnect في فرع:**

```text
BR-SW1(config)# interface GigabitEthernet1/0/10
BR-SW1(config-if)# description AP-FLEX
BR-SW1(config-if)# switchport mode trunk
BR-SW1(config-if)# switchport trunk native vlan 50
BR-SW1(config-if)# switchport trunk allowed vlan 10,20,50
BR-SW1(config-if)# spanning-tree portfast trunk
```

**LAG نحو Controller بنظام AireOS على اثنين من الـ Ports:**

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

**حساب ميزانية PoE:** لدينا Access Switch ميزانيته 370 واط، وكل نقطة تحتاج حتى 30 واط عند الـ Port (PoE+). أقصى عدد نقاط بالقدرة الكاملة = 370 ÷ 30 = 12 نقطة (360 واط)، والنقطة الثالثة عشرة قد لا تحصل على قدرتها الكاملة.

#### الأخطاء الشائعة

- **Access Port لنقطة FlexConnect بتحويل محلي**، فتصل حركة الـ Clients Tagged إلى Port لا يقبلها.
- **ضبط Native VLAN خاطئة على الـ Port الموصول بنقطة FlexConnect**، فلا تحصل النقطة على عنوان ولا تنضم.
- **`channel-group mode active` نحو Controller AireOS**، فلا تتكون القناة لأن الـ Controller لا يتكلم LACP.
- **نسيان الـ VLANs الخاصة بالـ Clients في قائمة السماح** على الـ Trunk نحو الـ Controller.
- **تجاهل ميزانية PoE**، فتعمل النقاط بنصف قدراتها أو لا تقلع.

#### استكشاف الأعطال

1. `show power inline`: هل تحصل النقطة على الطاقة؟ وكم بقي من ميزانية الـ Switch؟
2. `show interfaces <if> switchport`: هل الـ Port الموصول بالنقطة في وضع Access أم Trunk بحسب وضع النقطة؟ وما الـ Native VLAN؟
3. `show cdp neighbors` أو `show lldp neighbors`: هل يرى الـ Switch النقطة؟ وكثير من النقاط تتفاوض على الطاقة عبرهما.
4. `show etherchannel summary`: هل قناة الـ Controller `SU` والأعضاء `P`؟ إذا ظهرت `I` أو `s` فتحقق من الوضع `on`.
5. `show interfaces trunk` على الـ Link المتجه إلى الـ Controller: هل الـ VLANs الخاصة بالإدارة والـ Clients مسموح بها ونشطة؟

#### نقاط مهمة للامتحان

- نقطة **Local**: Port **Access**. نقطة **FlexConnect** بتحويل محلي أو **Autonomous** متعددة الـ SSIDs: Port **Trunk**.
- في الـ Trunk الموصول بالنقطة، الـ **Native VLAN = الـ Management VLAN الخاصة بالنقطة**.
- الـ Controller يوصل بـ **Trunk** عبر الـ Distribution System Ports، والـ Service Port للإدارة خارج النطاق.
- **LAG على AireOS = `channel-group mode on`**، دون LACP أو PAgP.
- PoE: 802.3af 15.4 واط، 802.3at 30 واط، 802.3bt حتى 90 واط.

#### أسئلة مراجعة

1. لماذا يكفي Access Port لنقطة في وضع Local رغم أنها تخدم عدة SSIDs في VLANs مختلفة؟
   <details><summary>الإجابة</summary>لأن حركة كل الـ Clients مغلفة في CAPWAP Tunnel نحو الـ Controller، والـ Controller هو الذي يضعها في الـ VLANs. الـ Switch لا يرى إلا حركة النقطة نفسها في VLAN واحدة.</details>
2. ما وضع EtherChannel المطلوب على الـ Switch نحو Controller AireOS يستخدم LAG؟
   <details><summary>الإجابة</summary>`channel-group <n> mode on`، لأن AireOS لا يدعم LACP ولا PAgP.</details>
3. ما الـ Native VLAN التي يجب ضبطها على الـ Port الموصول بنقطة FlexConnect؟
   <details><summary>الإجابة</summary>الـ Management VLAN الخاصة بالنقطة، لأن النقطة ترسل حركتها الخاصة (ومنها CAPWAP) Untagged.</details>
4. ما الفرق بين الـ Service Port والـ Distribution System Ports على الـ Controller؟
   <details><summary>الإجابة</summary>الـ Service Port للإدارة خارج النطاق ولا يحمل حركة Clients، والـ Distribution System Ports تحمل الإدارة وحركة الـ Clients وCAPWAP عبر Trunk.</details>
5. لديك Switch ميزانيته 740 واط. كم نقطة PoE+ بقدرة 30 واط يمكن تغذيتها بالكامل؟
   <details><summary>الإجابة</summary>740 ÷ 30 = 24 نقطة (720 واط)، ويبقى 20 واطاً لا تكفي لنقطة إضافية بالقدرة الكاملة.</details>

#### اللابات وبنك الأسئلة

- [Lab 11-01: WLC-based WLAN with WPA2/WPA3-PSK and an 802.1X enterprise SSID](../../../ccna/11-wireless-networking/labs/ccna-lab-11-01-wlc-wlan-wpa2-wpa3/README.md) — المستوى الأساسي.
- [Lab 11-02: Campus WLC Integration - LAG, DHCP Relay, AP Groups, Guest Isolation and a FlexConnect Branch](../../../ccna/11-wireless-networking/labs/ccna-lab-11-02-campus-wlc-integration/README.md) — المستوى المتوسط.
- [Lab 11-03: Wireless Troubleshooting - AP Join, VLAN Mapping, RADIUS/802.1X and Guest Isolation Faults](../../../ccna/11-wireless-networking/labs/ccna-lab-11-03-wireless-troubleshooting/README.md) — المستوى المتقدم.
- [بنك أسئلة الموضوع 2.7](../../../questions/ccna-200-301-v1.1/2.7.yaml) — 20 سؤالاً، ويمكن حلها في [محاكي الامتحانات](../../../exam/index.html) من «اختبار موضوع».
- [وحدة CCNA 11: الشبكات اللاسلكية](../../../ccna/11-wireless-networking/README.md) للشرح الكامل بالإنجليزية.

<a id="topic-2.8"></a>
### 2.8 — طرق الوصول لإدارة أجهزة الشبكة (Describe network device management access (Telnet, SSH, HTTP, HTTPS, console, TACACS+/RADIUS, and cloud managed))

#### الشرح

إدارة الـ Router أو الـ Switch تتم بإحدى طريقتين كبيرتين: **داخل النطاق (In-band)**، أي عبر الشبكة نفسها التي يخدمها الجهاز، و**خارج النطاق (Out-of-band)**، أي عبر مسار منفصل لا يتأثر بأعطال الشبكة. ويغطي هذا الهدف سبع طرق:

**1. الـ Console Port.** اتصال فعلي مباشر بـ Rollover Cable أو USB من حاسوب ببرنامج طرفية. الإعداد المعتاد: **9600 bps، 8 بتات بيانات، دون Parity، بت توقف واحد، دون تحكم بالتدفق**. هو الطريق الوحيد قبل إعداد أي عنوان IP، وطريق الاسترداد عند فقدان الوصول الشبكي أو كلمة المرور. يُحمى بـ `line console 0` مع `login` وكلمة مرور أو `login local`. وتستخدم مزودات الـ Console (Terminal servers) لإدارة خارج النطاق عن بعد.

**2. Telnet.** وصول نصي عن بعد عبر **TCP 23** إلى خطوط **VTY** (Virtual Terminal). كل شيء فيه **نص صريح (Plaintext)**، بما في ذلك اسم المستخدم وكلمة المرور، فيمكن التقاطه بأي محلل Packets. لا يُستخدم في الشبكات الحقيقية إلا في المختبر.

**3. SSH (Secure Shell).** البديل الآمن لـ Telnet على **TCP 22**، يشفر الـ Session كاملة ويتحقق من هوية الجهاز. يحتاج اسم Host ونطاقاً ومفاتيح RSA ومستخدماً محلياً أو AAA، والنسخة المطلوبة هي **SSHv2** (التفاصيل في الموضوع 4.8). نحصر خطوط VTY عليه بالأمر `transport input ssh`.

**4. HTTP وHTTPS.** واجهة إدارة رسومية عبر المتصفح (WebUI في IOS XE). **HTTP على TCP 80** غير مشفر، و**HTTPS على TCP 443** مشفر بـ TLS. التفعيل بـ `ip http server` و`ip http secure-server`، والممارسة الجيدة إيقاف HTTP بـ `no ip http server` والإبقاء على HTTPS فقط إذا احتجت الـ GUI. كما تعتمد واجهات البرمجة مثل RESTCONF على HTTPS.

**5 و6. TACACS+ وRADIUS.** بدلاً من حسابات محلية على كل جهاز، يعتمد نموذج **AAA (Authentication, Authorization, Accounting)** على Server مركزي يتولى: **المصادقة** (من أنت؟)، **التفويض** (ماذا يحق لك؟)، **المحاسبة** (ماذا فعلت؟). يُفعَّل بالأمر `aaa new-model`.

| الخاصية | TACACS+ | RADIUS |
|---|---|---|
| المنشأ | Cisco (موثّق الآن في RFC 8907) | معيار مفتوح من IETF (RFC 2865) |
| النقل | TCP 49 | UDP 1812 (مصادقة وتفويض) و1813 (محاسبة)، وفي الأجهزة القديمة 1645 و1646 |
| التشفير | يشفر **جسم الرسالة كاملاً** | يشفر **كلمة المرور فقط** |
| فصل وظائف AAA | يفصل المصادقة عن التفويض عن المحاسبة | يجمع المصادقة والتفويض في رد واحد |
| تفويض الأوامر فرادى | نعم، أمر بأمر | محدود |
| الاستخدام الأشيع | إدارة أجهزة الشبكة (Device administration) | وصول المستخدمين إلى الشبكة: 802.1X وVPN والـ Wireless |

ومن المهم إبقاء **طريقة احتياطية محلية** (`local`) في قائمة المصادقة، حتى تدخل الجهاز إذا تعطل الـ Server.

**7. الإدارة السحابية (Cloud managed).** الجهاز يتصل بنفسه بشكل صادر (Outbound) بلوحة تحكم على الإنترنت، مثل Meraki، فتُدار منها الإعدادات والتحديثات والمراقبة لآلاف الأجهزة دون الدخول إلى كل جهاز. ميزتها البساطة وعدم الحاجة لفتح Ports واردة، وعيبها الاعتماد على الاتصال بالإنترنت وعلى المزود.

#### مثال عملي

إدارة Router بـ SSH مع مصادقة عبر TACACS+، واحتياط محلي، وتأمين الـ Console، وتعطيل HTTP (يُفترض أن متطلبات SSH من اسم نطاق ومفاتيح RSA مضبوطة كما في الموضوع 4.8):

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

القائمة `group tacacs+ local` تعني: جرّب الـ TACACS+ Server أولاً، فإن **لم يرد** فاستخدم الحساب المحلي. أما إذا رد الـ Server برفض، فلا تُجرب الطريقة المحلية.

#### الأخطاء الشائعة

- **ترك `transport input telnet ssh` أو `all`** على خطوط VTY، فيبقى Telnet مفتوحاً.
- **`aaa new-model` دون قوائم مصادقة ودون مستخدم محلي**، فتغلق على نفسك الوصول.
- **غياب الطريقة `local` الاحتياطية**، فيتعذر الدخول عند تعطل الـ Server.
- **الاعتقاد أن RADIUS يشفر الـ Session كاملة**؛ هو يشفر كلمة المرور فقط.
- **تشغيل HTTP غير المشفر** للـ GUI.
- **إهمال تأمين الـ Console** لأنه «فعلي»؛ أي شخص يصل إلى الخزانة يصل إلى الجهاز.

#### استكشاف الأعطال

1. `show line` و`show running-config | section line vty`: ما البروتوكولات المسموح بها، وما طريقة المصادقة؟
2. `show ip ssh`: هل SSH مفعّل ونسخته 2؟
3. `show tacacs` أو `show aaa servers`: هل الـ Server `Alive`؟ وهل يصله الـ Router بـ `ping`؟
4. `debug aaa authentication` في المختبر لمعرفة الطريقة التي جُربت والنتيجة.
5. تحقق من تطابق المفتاح المشترك (Key) بين الجهاز والـ Server، فعدم تطابقه يظهر كفشل مصادقة رغم صحة كلمة المرور.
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
2. ما إعدادات برنامج الطرفية الافتراضية للاتصال بالـ Console Port؟
   <details><summary>الإجابة</summary>9600 bps، 8 بتات بيانات، دون Parity، بت توقف واحد، دون تحكم بالتدفق.</details>
3. في القائمة `aaa authentication login VTY-AUTH group tacacs+ local`، متى تُستخدم الحسابات المحلية؟
   <details><summary>الإجابة</summary>فقط إذا لم يرد أي TACACS+ Server (خطأ في الاتصال). إذا رد الـ Server برفض، يُرفض الدخول.</details>
4. ما الـ Ports التي يستخدمها RADIUS؟
   <details><summary>الإجابة</summary>UDP 1812 للمصادقة والتفويض وUDP 1813 للمحاسبة.</details>
5. ما الميزة الأمنية للإدارة السحابية من ناحية الـ Firewall؟
   <details><summary>الإجابة</summary>أن الجهاز يبدأ الاتصال صادراً نحو السحابة، فلا حاجة لفتح Ports واردة للإدارة من الإنترنت إليه.</details>

#### اللابات وبنك الأسئلة

- [Lab 20-01: Initial router setup and verification: CLI, addressing, hardening, SSH and CDP/LLDP](../../../ccna/20-router-fundamentals/labs/ccna-lab-20-01-initial-router-setup/README.md) — المستوى الأساسي.
- [Lab 14-02: Centralised AAA with RADIUS, local fallback, SSH hardening and 802.1X port authentication](../../../ccna/14-network-security-fundamentals/labs/ccna-lab-14-02-aaa-radius-8021x/README.md) — المستوى المتوسط.
- [Lab 15-03: Management-plane outage recovery: lost SSH, broken NTP, syslog and SNMP, config-register and password recovery](../../../ccna/15-device-management/labs/ccna-lab-15-03-mgmt-plane-outage-recovery/README.md) — المستوى المتقدم.
- [Lab 20-03: Router boot and recovery fault hunt: configuration register, lost startup-config, interface and SSH faults](../../../ccna/20-router-fundamentals/labs/ccna-lab-20-03-boot-and-recovery-faults/README.md) — المستوى المتقدم.
- [بنك أسئلة الموضوع 2.8](../../../questions/ccna-200-301-v1.1/2.8.yaml) — 20 سؤالاً، ويمكن حلها في [محاكي الامتحانات](../../../exam/index.html) من «اختبار موضوع».
- [وحدة CCNA 15: إدارة الأجهزة](../../../ccna/15-device-management/README.md) للشرح الكامل بالإنجليزية.

<a id="topic-2.9"></a>
### 2.9 — قراءة إعدادات الشبكة اللاسلكية في واجهة المتحكم الرسومية (Interpret the wireless LAN GUI configuration for client connectivity, such as WLAN creation, security settings, QoS profiles, and advanced settings)

#### الشرح

المطلوب في هذا الهدف أن تفهم شاشات الـ GUI في الـ Controller وتعرف أين يُضبط كل إعداد يؤثر في اتصال الـ Client. سنشرح تبويبات الـ Controller العامل بنظام **AireOS**، وهي الشائعة في الأسئلة، ثم نربطها بنموذج **Catalyst 9800**.

**إنشاء الشبكة اللاسلكية (WLAN creation).** من قائمة WLANs نختار إنشاء شبكة جديدة ونحدد:

- **Profile Name:** اسم داخلي للإعداد على الـ Controller.
- **SSID:** الاسم الذي يراه المستخدمون، وطوله حتى 32 حرفاً.
- **WLAN ID:** رقم تعريف الشبكة على الـ Controller.

ثم تظهر تبويبات الإعداد:

**تبويب General:**

- **Status:** تفعيل الشبكة. الشبكة المنشأة حديثاً تكون معطلة حتى تُفعَّل.
- **Radio Policy:** النطاقات التي تُبث عليها (كل النطاقات، أو 2.4 جيجاهرتز فقط، أو 5 جيجاهرتز فقط...).
- **Interface/Interface Group:** الـ Dynamic Interface، أي **الـ VLAN التي يوضع فيها الـ Clients**. هذا هو ربط الـ SSID بالـ VLAN.
- **Broadcast SSID:** هل يظهر الاسم في إشارات Beacon.

**تبويب Security:**

- **Layer 2:** طريقة الأمان في الطبقة الثانية (Layer 2). الخيارات الأساسية:
  - **WPA2 أو WPA3 مع PSK/SAE (Personal):** مفتاح مشترك واحد. في WPA2 تكون العبارة من 8 إلى 63 حرفاً، وفي WPA3-Personal تُستبدل آلية PSK بـ **SAE** المقاومة لهجمات التخمين دون اتصال.
  - **WPA2 أو WPA3 مع 802.1X (Enterprise):** لكل مستخدم هويته، والمصادقة على RADIUS Server.
  - التشفير المعتمد **AES (CCMP)**، أما TKIP فقديم. وفي WPA3 تكون **حماية الـ Management Frames (PMF)** إلزامية.
- **Layer 3:** مثل **Web authentication** لصفحة دخول الضيوف (Captive portal).
- **AAA Servers:** اختيار RADIUS Servers للمصادقة والمحاسبة عند استخدام 802.1X.

**تبويب QoS:** يحدد **ملف الـ QoS (QoS profile)** للشبكة، أي السقف الأعلى لأولوية حركتها:

| الملف | الاستخدام |
|---|---|
| Platinum | الصوت |
| Gold | الفيديو |
| Silver | أفضل جهد (Best effort)، وهو **الافتراضي** |
| Bronze | الخلفية، مثل شبكة الضيوف |

ويضبط فيه أيضاً **WMM (Wi-Fi Multimedia)** بقيم Disabled أو Allowed أو Required، وهو ضروري لحركة الصوت.

**تبويب Advanced:** إعدادات تؤثر في سلوك الـ Clients، منها:

- **Allow AAA Override:** يسمح لـ RADIUS Server بأن يحدد للمستخدم VLAN أو Policy مختلفة عن إعداد الشبكة.
- **Session Timeout:** مدة الـ Session قبل إعادة المصادقة.
- **Client Exclusion:** حجب الـ Client مؤقتاً بعد محاولات مصادقة فاشلة متكررة.
- **DHCP Addr. Assignment Required:** إجبار الـ Client على الحصول على عنوانه من DHCP ومنع العناوين الثابتة.
- **Max Allowed Clients:** حد أقصى لعدد الـ Clients.
- **P2P Blocking:** منع الـ Clients من التواصل المباشر فيما بينهم، مفيد لشبكة الضيوف.
- **FlexConnect Local Switching:** تفعيل التحويل المحلي للشبكة على نقاط FlexConnect.

**المقابل في Catalyst 9800:** الإعداد موزع على **ملفات (Profiles)** و**Tags**: **WLAN profile** يحمل الـ SSID والأمان، و**Policy profile** يحمل الـ VLAN والـ QoS وقوائم التحكم ومدة الـ Session، و**Policy tag** يربط الاثنين، ثم يُسند الـ Tag إلى النقاط، مع **Site tag** و**RF tag** للخصائص الأخرى.

#### مثال عملي

اقرأ الإعداد التالي لشبكتين على Controller واحد، واستنتج تجربة المستخدم:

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

- الموظف يدخل باسمه وكلمة مروره عبر 802.1X، ويتحقق منه RADIUS Server، ويوضع في VLAN 10. ولأن AAA Override مفعّل، يمكن للـ Server وضع مستخدمي الإدارة المالية في VLAN أخرى.
- الضيف يدخل بمفتاح مشترك، ويوضع في VLAN 30 بأولوية منخفضة، ولا يرى أجهزة الضيوف الآخرين، ولا يستطيع استخدام عنوان ثابت.
- إذا اشتكى ضيف من أن الشبكة تظهر لكنه لا يتصل، فأول ما تفحصه هو الـ PSK في Security → Layer 2.

#### الأخطاء الشائعة

- **نسيان تفعيل Status** بعد إنشاء الشبكة، فلا يظهر الـ SSID.
- **ربط الشبكة بـ Interface (VLAN) خاطئة**، فيحصل الـ Clients على عناوين من شبكة غير مقصودة أو لا يحصلون على أي عنوان.
- **اختيار 802.1X دون تحديد RADIUS Server** أو مع عدم تطابق المفتاح المشترك.
- **وضع الصوت في ملف Silver أو تعطيل WMM**، فتتقطع المكالمات.
- **الخلط بين Profile Name والـ SSID.**
- **تفعيل DHCP Required** على شبكة فيها أجهزة بعناوين ثابتة مثل الماسحات اللاسلكية.

#### استكشاف الأعطال

1. الـ SSID لا يظهر: تحقق من Status، وRadio Policy، وBroadcast SSID، وأن النقاط منضمة ومسندة إليها الشبكة (في 9800: Policy tag).
2. الـ Client يتصل ولا يحصل على عنوان: تحقق من الـ Interface/الـ VLAN في General، ومن أن الـ VLAN مسموح بها على الـ Trunk نحو الـ Controller، ومن DHCP relay.
3. فشل المصادقة: راجع Layer 2 (PSK أو 802.1X)، ثم اتصال الـ Controller بـ RADIUS Server وتطابق المفتاح، ثم Client Exclusion.
4. ضعف جودة الصوت: راجع ملف QoS (Platinum) وإعداد WMM.
5. في الـ Controller يمكن مراجعة صفحة تفاصيل الـ Client (Client details) لمعرفة الحالة: مرحلة المصادقة، والـ VLAN، والعنوان.

#### نقاط مهمة للامتحان

- **Interface في تبويب General = الـ VLAN التي يوضع فيها الـ Clients.**
- ملفات QoS: **Platinum صوت، Gold فيديو، Silver افتراضي، Bronze خلفية**.
- WPA2/WPA3 **Personal** = PSK/SAE، و**Enterprise** = 802.1X مع RADIUS؛ التشفير AES-CCMP، وWPA3 يفرض PMF.
- **AAA Override** يسمح لـ RADIUS Server بتغيير الـ VLAN أو الـ Policy لكل مستخدم.
- في Catalyst 9800: WLAN profile + Policy profile + **Policy tag** يربطهما.

#### أسئلة مراجعة

1. أي تبويب في الـ GUI الخاصة بـ AireOS يحدد الـ VLAN التي يوضع فيها الـ Clients في الشبكة؟
   <details><summary>الإجابة</summary>تبويب General، من حقل Interface/Interface Group.</details>
2. ما ملف QoS المناسب لشبكة هواتف لاسلكية؟
   <details><summary>الإجابة</summary>Platinum، مع تفعيل WMM.</details>
3. ما فائدة P2P Blocking في شبكة الضيوف؟
   <details><summary>الإجابة</summary>يمنع أجهزة الضيوف من التواصل المباشر فيما بينها، فيقلل خطر انتقال الهجمات بينهم.</details>
4. ما الفرق بين WPA3-Personal وWPA3-Enterprise من ناحية المصادقة؟
   <details><summary>الإجابة</summary>Personal يستخدم كلمة مرور مشتركة مع آلية SAE، وEnterprise يستخدم 802.1X بهوية مستقلة لكل مستخدم يتحقق منها RADIUS Server.</details>
5. في Catalyst 9800، أي عنصر يربط WLAN profile بـ Policy profile؟
   <details><summary>الإجابة</summary>الـ Policy tag، ثم يُسند الـ Tag إلى الـ Access Points.</details>

#### اللابات وبنك الأسئلة

- [Lab 11-01: WLC-based WLAN with WPA2/WPA3-PSK and an 802.1X enterprise SSID](../../../ccna/11-wireless-networking/labs/ccna-lab-11-01-wlc-wlan-wpa2-wpa3/README.md) — المستوى الأساسي.
- [Lab 11-02: Campus WLC Integration - LAG, DHCP Relay, AP Groups, Guest Isolation and a FlexConnect Branch](../../../ccna/11-wireless-networking/labs/ccna-lab-11-02-campus-wlc-integration/README.md) — المستوى المتوسط.
- [Lab 11-03: Wireless Troubleshooting - AP Join, VLAN Mapping, RADIUS/802.1X and Guest Isolation Faults](../../../ccna/11-wireless-networking/labs/ccna-lab-11-03-wireless-troubleshooting/README.md) — المستوى المتقدم.
- [بنك أسئلة الموضوع 2.9](../../../questions/ccna-200-301-v1.1/2.9.yaml) — 20 سؤالاً، ويمكن حلها في [محاكي الامتحانات](../../../exam/index.html) من «اختبار موضوع».
- [وحدة CCNA 11: الشبكات اللاسلكية](../../../ccna/11-wireless-networking/README.md) للشرح الكامل بالإنجليزية.
