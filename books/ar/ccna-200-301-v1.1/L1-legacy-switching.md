## موضوعات من المناهج السابقة: السويتشات وطبقة الوصول (Legacy topics: switching)

الموضوعات في هذا الجزء **ليست من أهداف امتحان 200-301 v1.1 الحالي**، ولن تُسأل عنها مباشرة فيه. لكنها كانت جزءاً من مناهج CCNA السابقة، مثل CCNA Routing and Switching 200-125 الذي استمر من 2016 حتى 23 فبراير 2020، ثم حل محله في 24 فبراير 2020 الامتحان الموحد 200-301، ومثل امتحاني ICND1 100-105 وICND2 200-105. لماذا نشرحها إذن؟ لثلاثة أسباب عملية. الأول أن **الشبكات الحقيقية لا تُستبدل مع تغير المنهج**: ستجد في كثير من الشركات Switches قديمة تعمل بالنسخة الكلاسيكية من STP وتوزع الـ VLANs بـ VTP، وستحتاج إلى فهمها حين تستلم شبكة موروثة. الثاني أن **مقابلات العمل** ما زالت تسأل عن هذه المفاهيم، لأنها تكشف هل يفهم المتقدم «لماذا» صُممت البروتوكولات الحديثة بهذا الشكل. الثالث أن بعضها **انتقل إلى مستوى أعلى** ولم يختفِ: فمرآة الـ Ports (Port mirroring) بأنواعها SPAN وRSPAN وERSPAN، وتفاصيل STP وMST، صارت اليوم أهدافاً صريحة في امتحان ENCOR 350-401 في مسار CCNP Enterprise، وتقنيات الإتاحة العالية التي يقوم عليها التكديس وStackWise Virtual (مثل SSO) تُدرس في المستوى نفسه.

وما الذي حل محل ماذا؟ معيار STP الكلاسيكي 802.1D ومعه PVST+ وإضافات Cisco (UplinkFast وBackboneFast) استُبدلت عملياً بـ **RSTP 802.1w** و**Rapid PVST+** التي يغطيها الموضوع [2.5](02-network-access.md#topic-2.5.a) من هذا الكتاب. وVTP خرج من المنهج، وصارت الـ VLANs تُدار يدوياً أو بالأتمتة والـ Controllers. والموزعات (Hubs) وCSMA/CD صارت تاريخاً، لكن أثرها باقٍ في عدادات الـ Interfaces التي يغطيها الموضوع [1.4](01-network-fundamentals.md#topic-1.4). اقرأ هذا الجزء بعد إتقان الفصل الثاني، وتعامل معه مرجعاً للعمل والمقابلات لا مادة للحفظ قبل الامتحان.

<a id="legacy-stp-8021d-pvst"></a>
### L1.1 — بروتوكول الشجرة الممتدة الكلاسيكي 802.1D وPVST+ وإضافات Cisco القديمة (Classic STP 802.1D, PVST+, PortFast/UplinkFast/BackboneFast)

#### الشرح

> **من المنهج السابق:** كان STP بمعيار 802.1D مع PVST+ ومؤقتاته وحالاته الخمس جزءاً أساسياً من ICND2 200-105 ومن CCNA 200-125، أما UplinkFast وBackboneFast فكانت من موضوعات مستوى CCNP السابق (امتحانات SWITCH) أكثر منها موضوعات CCNA. في 200-301 حل محلها RSTP وRapid PVST+ (الموضوع 2.5)، وبقي PortFast ضمن المنهج.

**المشكلة التي يحلها STP:** حين نربط الـ Switches بـ Links متكررة للحصول على التكرار (Redundancy)، تنشأ Loops في الطبقة الثانية. الـ Broadcast Frame يدور في الـ Loop إلى الأبد لأن الـ Ethernet Header لا يحتوي حقل عمر مثل TTL في IP، فتنشأ **عاصفة Broadcast (Broadcast storm)**، وتتقلب جداول MAC بين الـ Ports، وتصل نسخ مكررة من الـ Frame نفسه إلى المستقبل. بروتوكول الـ Spanning Tree (Spanning Tree Protocol, STP) الذي وضعه IEEE في المعيار **802.1D** يحل ذلك بأن يختار شجرة منطقية خالية من الـ Loops ويحجب الـ Ports الزائدة، ثم يفتحها تلقائياً إذا سقط مسار.

**الانتخاب باختصار:** يُنتخب **الـ Root bridge** صاحب أقل معرّف Bridge (Bridge ID). ثم يختار كل Switch آخر **Root port** واحداً هو أقصر طريق إلى الـ Root حسب كلفة المسار. ثم يُختار على كل Link **Designated port** واحد، وكل Port لم يصبح جذرياً ولا معيّناً يُحجب. عند التعادل في الكلفة يُفضَّل أقل Bridge ID للمرسل، ثم أقل Port ID. ومعرّف الـ Bridge 8 بايتات: أولوية 4 بتات بمضاعفات 4096، ثم **معرّف النظام الموسّع (Extended System ID)** 12 بتاً يساوي رقم الـ VLAN، ثم عنوان MAC للـ Switch. لذلك الأولوية الافتراضية 32768 تظهر للـ VLAN 10 بالقيمة 32778. والكلفة في المعيار القديم (Short): 100 لـ 10 ميغابت، و19 لـ 100 ميغابت، و4 لـ 1 غيغابت، و2 لـ 10 غيغابت.

**حقول رسالة BPDU:** تتبادل الـ Switches **وحدات بيانات بروتوكول الـ Bridge (Bridge Protocol Data Units, BPDU)** إلى العنوان المتعدد `01:80:C2:00:00:00`. وهناك نوعان: **الـ Configuration BPDU** وطوله 35 بايتاً، و**الـ TCN BPDU (Topology Change Notification)** الذي يُرسل للإشعار بتغير البنية وطوله 4 بايتات فقط.

| الحقل | الطول (بايت) | المعنى |
|---|---|---|
| Protocol ID | 2 | دائماً 0 |
| Version | 1 | 0 لـ 802.1D (و2 لـ RSTP) |
| BPDU Type | 1 | `0x00` إعداد، `0x80` TCN |
| Flags | 1 | بت TC (تغير البنية) وبت TCA (إقرار التغير) |
| Root ID | 8 | معرّف الـ Root الذي يعرفه المرسل |
| Root Path Cost | 4 | كلفة المرسل حتى الـ Root |
| Bridge ID | 8 | معرّف الـ Switch المرسل |
| Port ID | 2 | أولوية الـ Port (افتراضياً 128) ورقمه |
| Message Age | 2 | عمر المعلومة منذ خرجت من الـ Root |
| Max Age / Hello / Forward Delay | 2 لكل منها | الـ Timers كما أعلنها الـ Root |

الـ Timers تُحمل بوحدة 1/256 من الثانية، والمهم أن **الـ Root وحده** يحدد قيمها، والباقون يأخذونها منه حتى لو ضُبطت عليهم قيم أخرى.

**الـ Timers الثلاثة:** **Hello = 2 ثانية**، وهو الفاصل بين رسائل BPDU التي يولدها الـ Root. **Forward Delay = 15 ثانية**، وهو مدة كل من حالتي الاستماع والتعلم. **Max Age = 20 ثانية**، وهي المدة التي يحتفظ فيها الـ Switch بآخر BPDU جيدة على الـ Port قبل أن يعتبرها منتهية. وقد حُسبت هذه القيم لشبكة قطرها (Diameter) سبعة Switches.

**الحالات الخمس للـ Port:**

| الحالة | يمرر البيانات؟ | يتعلم MAC؟ | يعالج BPDU؟ | المدة الافتراضية |
|---|---|---|---|---|
| معطل (Disabled) | لا | لا | لا | مغلق إدارياً |
| محجوب (Blocking) | لا | لا | يستقبل فقط | حتى 20 ثانية (Max Age) |
| استماع (Listening) | لا | لا | يرسل ويستقبل | 15 ثانية |
| تعلم (Learning) | لا | نعم | يرسل ويستقبل | 15 ثانية |
| تمرير (Forwarding) | نعم | نعم | يرسل ويستقبل | مستقر |

**زمن التقارب:** حين يصعد Port جديد يمر بالاستماع ثم التعلم، أي **30 ثانية** قبل أن يمرر أي Frame. وإذا كان العطل **غير مباشر** (سقط Link في مكان آخر فتوقفت رسائل BPDU الجيدة)، ينتظر الـ Port المحجوب انتهاء Max Age أولاً، فيصبح المجموع 20 + 15 + 15 = **50 ثانية**. هذا هو مصدر الرقم الشهير «من 30 إلى 50 ثانية».

**عملية TCN:** حين يكتشف Switch غير جذري تغيراً في البنية، مثل Port انتقل إلى الـ Forwarding أو سقط، يرسل BPDU من نوع TCN عبر الـ Root Port لديه، ويكررها كل Hello حتى يرد عليه الـ Switch المعيّن في الأعلى بـ Configuration BPDU فيها بت **TCA**. ويمرر هذا بدوره الإشعار نحو الـ Root حتى يصله. عندها يرسل الـ Root رسائل Configuration BPDU وفيها بت **TC** مرفوعاً لمدة Max Age + Forward Delay = **35 ثانية**. وكل Switch يرى بت TC يخفض **عمر جدول MAC (Aging time)** من 300 ثانية إلى قيمة Forward Delay أي 15 ثانية، حتى تُنسى العناوين القديمة بسرعة وتُتعلم من مساراتها الجديدة. لذلك فإن أجهزة المستخدمين التي تُطفأ وتُشغل طوال اليوم كانت تسبب TCN متكررة ومسح جداول وغمر (Flooding) مزعج، وهذا أحد أسباب استخدام PortFast.

**PVST+:** المعيار الأصلي يبني **شجرة واحدة لكل الـ VLANs** وتسمى CST (Common Spanning Tree). أما **PVST+ (Per-VLAN Spanning Tree Plus)** الخاص بـ Cisco فيشغّل نسخة 802.1D مستقلة لكل VLAN، فيمكن جعل Switch معين هو الـ Root لبعض الـ VLANs وآخر هو الـ Root لغيرها للـ Load Balancing على الـ Links. ويتفاعل مع الـ Switches المعيارية عبر VLAN 1 التي ترسل BPDU معيارية، بينما ترسل باقي الـ VLANs على Trunk Links إلى العنوان `01:00:0C:CC:CC:CD`. كان PVST+ الوضع الافتراضي في كثير من الـ Catalyst Switches بنظام IOS الكلاسيكي، ويظهر في المخرجات باسم البروتوكول `ieee`.

**إضافات Cisco القديمة:**

- **PortFast:** ينقل الـ Port مباشرة من المحجوب إلى الـ Forwarding دون استماع وتعلم، ولا يولد TCN حين يصعد أو يسقط. يُستخدم على الـ Ports الموصولة بالأجهزة الطرفية فقط. هذه الميزة باقية في المنهج الحالي، وفي RSTP صار اسم مفهومها «الـ Edge port».
- **UplinkFast:** يُستخدم على الـ Access Switch الذي يملك اثنين من الـ Uplinks، أحدهما محجوب. إذا سقط الـ Root Port ينقل الـ Port البديل إلى الـ Forwarding **فوراً تقريباً** متجاوزاً الثلاثين ثانية. ولكي تتعلم الـ Switches العليا المسار الجديد بسرعة، يرسل Multicast Frames وهمية تحمل عناوين MAC من جدوله. وحين يُفعّل يرفع أولوية الـ Bridge إلى 49152 ويضيف 3000 إلى كلفة منافذه، حتى لا يصبح هذا الـ Switch هو الـ Root ولا مساراً عابراً. يُفعّل على مستوى الجهاز كله (Global) بالأمر `spanning-tree uplinkfast`.
- **BackboneFast:** يعالج الأعطال **غير المباشرة**. حين يستقبل الـ Switch من جاره رسالة BPDU أدنى (Inferior BPDU)، وهي علامة أن الـ Neighbor فقد طريقه إلى الـ Root، يرسل **استعلام الـ Root Link (Root Link Query, RLQ)** ليتحقق هل ما زال طريقه هو سليماً، فإن كان كذلك ألغى انتظار Max Age ووفّر 20 ثانية، فيصبح التقارب نحو 30 ثانية بدل 50. ويجب تفعيله على **كل** الـ Switches بالأمر `spanning-tree backbonefast`.

**المقارنة مع RSTP:** صمم RSTP (802.1w) هذه الأفكار في المعيار نفسه: الـ Port الطرفي يقابل PortFast، و**الـ Port البديل (Alternate)** يقابل UplinkFast، وقبول الـ Inferior BPDU والرد عليه فوراً يقابل BackboneFast. ويضيف آلية **اقتراح واتفاق (Proposal/Agreement)** على الـ Links من نقطة إلى نقطة تجعل التقارب في حدود ثانية أو أقل، ويدمج الحالات الثلاث الأولى في حالة **التجاهل (Discarding)**. لذلك يمكن إدخال أمري UplinkFast وBackboneFast في وضع Rapid PVST+، لكن وثائق Cisco تذكر أن الميزتين تبقيان غير فعالتين (Inactive) فيه حتى يُعاد الوضع إلى PVST+، لأن RSTP يتضمن مكافئهما أصلاً.

#### مثال عملي

ثلاثة Switches تعمل بـ PVST+، هي DSW1 وDSW2 في الـ Distribution Layer، وASW1 في الـ Access Layer متصل بهما. نريد أن يكون DSW1 هو الـ Root لـ VLAN 10 وDSW2 هو الـ Root لـ VLAN 20، ونفعّل UplinkFast على الـ Access Switch وBackboneFast على الجميع:

```text
DSW1(config)# spanning-tree mode pvst
DSW1(config)# spanning-tree vlan 10 root primary
DSW1(config)# spanning-tree vlan 20 root secondary
DSW1(config)# spanning-tree backbonefast

DSW2(config)# spanning-tree mode pvst
DSW2(config)# spanning-tree vlan 20 root primary
DSW2(config)# spanning-tree vlan 10 root secondary
DSW2(config)# spanning-tree backbonefast

ASW1(config)# spanning-tree mode pvst
ASW1(config)# spanning-tree uplinkfast
ASW1(config)# spanning-tree backbonefast
ASW1(config)# interface range GigabitEthernet0/3 - 10
ASW1(config-if-range)# spanning-tree portfast
```

التحقق على ASW1 (مخرجات تمثيلية مختصرة):

```text
ASW1# show spanning-tree vlan 10

VLAN0010
  Spanning tree enabled protocol ieee
  Root ID    Priority    24586
             Address     0011.1111.1100
             Cost        3004
             Port        1 (GigabitEthernet0/1)
             Hello Time   2 sec  Max Age 20 sec  Forward Delay 15 sec

  Bridge ID  Priority    49162  (priority 49152 sys-id-ext 10)
             Address     0011.3333.3300
             Hello Time   2 sec  Max Age 20 sec  Forward Delay 15 sec
             Aging Time  300 sec
  Uplinkfast enabled

Interface           Role Sts Cost      Prio.Nbr Type
------------------- ---- --- --------- -------- ----------------
Gi0/1               Root FWD 3004      128.1    P2p
Gi0/2               Altn BLK 3004      128.2    P2p
Gi0/3               Desg FWD 3019      128.3    P2p Edge
```

لاحظ ثلاثة أمور: أولوية ASW1 صارت 49162 (49152 + 10) بسبب UplinkFast، وكلفة الـ Root Port 3004 أي 4 للـ Gigabit Link + 3000، والـ Root DSW1 بأولوية 24586 لأن `root primary` جعلها 24576 + 10. وتظهر حالة الـ Port المحجوب `BLK` بأسماء 802.1D. أما في RSTP فتظهر كلمة `BLK` أيضاً في هذا العمود لكن البروتوكول يُكتب `rstp`.

#### الأخطاء الشائعة

- **ترك 802.1D الكلاسيكي على شبكة حديثة** ثم الاستغراب من انقطاع 30–50 ثانية عند كل عطل. الحل الصحيح غالباً `spanning-tree mode rapid-pvst` لا ضبط الـ Timers يدوياً.
- **تعديل Hello أو Forward Delay على Switch غير جذري** وتوقع أثر. الـ Timers تأتي من الـ Root فقط.
- **تفعيل UplinkFast على الـ Distribution Switches أو الـ Core Switches**، فترتفع أولويتها وكلفتها وتصبح مسارات أسوأ. مكانه الـ Access Switches الطرفية فقط.
- **تفعيل BackboneFast على بعض الـ Switches دون غيرها**، فلا تعمل آلية RLQ كما يجب.
- **تفعيل PortFast على Port متصل بـ Switch أو موزع**، فتُفتح Loop فوراً دون مرور بالاستماع. لذلك يُقرن عادة بـ BPDU guard الذي يعطّل الـ Port إن وصلته BPDU.
- **الخلط بين أعداد الحالات:** في 802.1D خمس حالات، وفي RSTP ثلاث (Discarding وLearning وForwarding).

#### استكشاف الأعطال

- **انقطاع متكرر قصير وغمر في الشبكة:** افحص `show spanning-tree detail | include ieee|occurr|from|is exec`، فهي تُظهر عدد تغيرات البنية (Topology changes) ومتى حدث آخرها ومن أي Port. مصدر TCN المتكرر غالباً Port طرفي بلا PortFast أو Link يتأرجح (Flapping).
- **الـ Root ليس الـ Switch المتوقع:** قارن `Root ID` في `show spanning-tree vlan X` على كل Switch، فأي Switch جديد بأولوية مخفضة أو عنوان MAC أصغر قد يستولي على الـ Root.
- **بقاء Port عالقاً في Listening أو Learning:** هذا طبيعي لمدة 30 ثانية بعد صعوده. إن استمر أطول فابحث عن تأرجح الـ Link في `show logging`.
- **التحقق من الإضافات:** `show spanning-tree summary` يبين الوضع (pvst أو rapid-pvst) وحالة UplinkFast وBackboneFast وPortFast الافتراضي، و`show spanning-tree uplinkfast` و`show spanning-tree backbonefast` يعرضان إحصاءاتهما.
- **عاصفة Broadcast:** علاماتها ارتفاع حمل المعالج وأضواء الـ Ports الوامضة بلا توقف وتقلب جداول MAC. افصل الـ Links المتكررة أولاً ثم ابحث عن Port عليه `bpdufilter` أو Switch لا يشغل STP.

#### نقاط مهمة للامتحان

هذه النقاط مهمة **لمقابلات العمل ولامتحان ENCOR 350-401** الذي يتناول STP بعمق أكبر، لا لامتحان 200-301 الحالي:

- قيم الـ Timers في 802.1D هي Hello 2، وForward Delay 15، وMax Age 20 ثانية، والتقارب 30 ثانية للعطل المباشر و50 ثانية لغير المباشر.
- الحالات الخمس: Disabled وBlocking وListening وLearning وForwarding، والتعلم يبدأ في Learning والـ Forwarding في Forwarding فقط.
- طول الـ Configuration BPDU هو 35 بايتاً وطول الـ TCN BPDU أربعة بايتات، وتصعد رسائل TCN نحو الـ Root والـ Root يرفع بت TC لمدة 35 ثانية، فيقصر عمر MAC إلى 15 ثانية.
- يشغّل PVST+ نسخة 802.1D لكل VLAN، والأولوية يُضاف إليها رقم الـ VLAN (Extended System ID).
- UplinkFast يُفعّل على الـ Access Switches ويرفع الأولوية إلى 49152 ويضيف 3000 للكلفة، وBackboneFast على كل الـ Switches ويستخدم RLQ لتوفير 20 ثانية.
- RSTP يدمج هذه الميزات: Edge يقابل PortFast، وAlternate يقابل UplinkFast، والرد على الـ Inferior BPDU يقابل BackboneFast.

#### أسئلة مراجعة

1. لماذا يحتاج Port يعمل بـ 802.1D إلى 50 ثانية عند العطل غير المباشر، بينما يكفيه 30 ثانية عند صعوده لأول مرة؟
   <details><summary>الإجابة</summary>عند الصعود يمر الـ Port بالاستماع (15) ثم التعلم (15) أي 30 ثانية. أما في العطل غير المباشر فالـ Port المحجوب لا يعرف بالعطل إلا بعد أن تنتهي صلاحية آخر BPDU جيدة لديه، أي بعد Max Age (20 ثانية)، ثم يمر بالاستماع والتعلم، فيصبح المجموع 50 ثانية.</details>
2. ضبط مهندس `spanning-tree vlan 10 hello-time 1` على Access Switch، لكن `show spanning-tree` ما زال يعرض Hello 2 ثانية في سطر Root ID. لماذا؟
   <details><summary>الإجابة</summary>لأن الـ Switch يستخدم الـ Timers التي يعلنها الـ Root داخل BPDU. القيمة المضبوطة محلياً لا أثر لها إلا إذا صار هذا الـ Switch هو الـ Root.</details>
3. ما الفرق بين بت TC وبت TCA، ومن يرسل كلاً منهما؟
   <details><summary>الإجابة</summary>بت TCA (إقرار تغير البنية) يرفعه الـ Switch المعيّن في الـ Configuration BPDU ليؤكد استلام TCN من الـ Switch الأدنى. وبت TC يرفعه الـ Root في الـ Configuration BPDU لمدة 35 ثانية ليخبر كل الـ Switches بأن البنية تغيرت فتقصّر عمر جداول MAC.</details>
4. لدينا Access Switch أولويته الأصلية 32768 فُعّل عليه UplinkFast. كم ستكون أولويته في VLAN 30، وما هدف ذلك؟
   <details><summary>الإجابة</summary>تصبح 49152 + 30 = 49182. الهدف ألا يصبح هذا الـ Switch هو الـ Root أبداً، ومع إضافة 3000 إلى كلفة منافذه لا يصبح مساراً عابراً للـ Switches الأخرى.</details>
5. في وضع Rapid PVST+، هل يفيد تفعيل BackboneFast؟ ولماذا؟
   <details><summary>الإجابة</summary>لا. RSTP يتعامل مع الـ Inferior BPDU بنفسه ويرد فوراً بمعلوماته، ويقارب عبر Proposal/Agreement، فالميزة مدمجة في المعيار، والأمر يُقبل لكنه لا يعمل في هذا الوضع.</details>
6. لماذا يقل الغمر (Flooding) في الشبكة عند تفعيل PortFast على الـ Ports الموصولة بالحواسيب في شبكة 802.1D؟
   <details><summary>الإجابة</summary>لأن الـ Port المفعّل عليه PortFast لا يولد TCN عند صعوده أو سقوطه، فلا يرفع الـ Root بت TC، ولا تُقصّر جداول MAC إلى 15 ثانية، فتبقى العناوين معروفة ولا تُغمر الـ Frames إلى كل الـ Ports.</details>

#### اللابات وبنك الأسئلة

لا يوجد بنك أسئلة لموضوعات المناهج السابقة. الأقرب للتطبيق:

- [Lab 08-01: Rapid PVST+ tuning](../../../ccna/08-stp-and-etherchannel/labs/ccna-lab-08-01-rapid-pvst-tuning/README.md) — جرّب فيه `spanning-tree mode pvst` وقارن زمن التقارب مع Rapid PVST+.
- [Lab 08-03: L2 failure analysis](../../../ccna/08-stp-and-etherchannel/labs/ccna-lab-08-03-l2-failure-analysis/README.md) — تحليل أعطال الطبقة الثانية.
- [حالة عطل TS-NET-004: Loop بسبب BPDU filter](../../../troubleshooting/network/TS-NET-004-stp-loop-bpdufilter/README.md) — عاصفة Broadcast حقيقية.
- [وحدة STP وEtherChannel النظرية](../../../ccna/08-stp-and-etherchannel/README.md) و[وحدة ENCOR للتبديل المتقدم (MST وحمايات STP)](../../../ccnp-enterprise/encor/01-advanced-layer2-switching/README.md).
- الأقسام الحالية في هذا الكتاب: [2.5.a](02-network-access.md#topic-2.5.a) و[2.5.b](02-network-access.md#topic-2.5.b) و[2.5.c](02-network-access.md#topic-2.5.c) و[2.5.d](02-network-access.md#topic-2.5.d).

<a id="legacy-vtp"></a>
### L1.2 — بروتوكول توزيع الشبكات الافتراضية VTP بإصداراته الثلاثة (VLAN Trunking Protocol v1/v2/v3)

#### الشرح

> **من المنهج السابق:** كان VTP بأوضاعه ورقم المراجعة والتقليم (Pruning) ضمن ICND2 200-105 وCCNA 200-125 (وفي مناهج CCNA أقدم منهما). لم يعد من أهداف 200-301، ولم يحل محله بروتوكول آخر: صار المطلوب إدارة الـ VLANs يدوياً أو بالأتمتة والـ Controllers (الفصل السادس).

**الفكرة:** في شبكة فيها عشرات الـ Switches، إنشاء VLAN جديدة يعني الدخول إلى كل Switch وكتابة الأمر نفسه. **بروتوكول توزيع الـ VLANs (VLAN Trunking Protocol, VTP)** الخاص بـ Cisco يجعلك تنشئ الـ VLAN أو تحذفها أو تعيد تسميتها على Switch واحد، فتنتشر التغييرات إلى باقي الـ Switches في **المجال (VTP domain)** نفسه عبر Trunk Links فقط. انتبه: VTP يوزع **قاعدة بيانات الـ VLANs** (الرقم والاسم والحالة)، ولا يوزع إسناد الـ Ports إلى الـ VLANs؛ هذا يبقى إعداداً محلياً على كل Port.

**المجال:** اسم حساس لحالة الأحرف حتى 32 حرفاً. الـ Switches تتبادل التحديثات فقط إذا تطابق اسم المجال (وكلمة المرور إن وُجدت). وفي الإصدارين 1 و2 يكون اسم المجال الافتراضي فارغاً (Null)، والـ Switch ذو المجال الفارغ **يتبنى تلقائياً** اسم أول مجال يصله في إعلان عبر Trunk. ومن الآثار الجانبية المعروفة أن رسائل DTP تحمل اسم مجال VTP، فلا يفاوض DTP على إنشاء Trunk ديناميكي (dynamic auto/desirable) بين جهازي Switch لكل منهما اسم مجال غير فارغ ومختلف عن الآخر، ويظهر عندها خطأ عدم تطابق المجال في السجل. أما الـ Trunk المضبوط يدوياً بـ `switchport mode trunk` على الطرفين فيصعد رغم الاختلاف.

**الأوضاع (Modes):**

| الوضع | ينشئ/يحذف VLAN؟ | يتزامن مع الإعلانات؟ | يمرر الإعلانات؟ | ملاحظات |
|---|---|---|---|---|
| Server | نعم | نعم | نعم | **الوضع الافتراضي**، يحفظ القاعدة في `vlan.dat` |
| Client | لا | نعم | نعم | يرفض إنشاء VLAN محلياً |
| شفاف (Transparent) | نعم، محلياً فقط | لا | نعم (انظر الإصدارات) | رقم مراجعته دائماً 0، ويحفظ الـ VLAN في الإعداد الجاري |
| معطل (Off) | نعم، محلياً فقط | لا | لا | متاح في VTPv3 وفي الإصدارات الأحدث من IOS |

**الإعلانات (Advertisements):** ثلاثة أنواع تُرسل إلى العنوان المتعدد `01:00:0C:CC:CC:CC`. **إعلان الملخص (Summary)** يرسله الـ Server كل 300 ثانية (خمس دقائق) وفور أي تغيير، ويحمل اسم المجال و**رقم المراجعة** وبصمة MD5. **إعلان الجزء (Subset)** يحمل تفاصيل الـ VLANs نفسها ويتبع الملخص عند التغيير. **طلب الإعلان (Advertisement request)** يرسله Switch يحتاج إلى القاعدة كاملة، مثل Client بعد إعادة التشغيل.

**رقم المراجعة (Configuration revision) وخطره:** رقم من 32 بتاً يزيد بواحد مع كل تغيير في قاعدة الـ VLANs على الـ Server. والـ Switch الذي يستقبل ملخصاً برقم **أعلى** من رقمه، وفي المجال نفسه، يستبدل قاعدته بالكامل بالقاعدة الجديدة. هنا يقع الحادث الشهير: يأتي مهندس بـ Switch من المختبر كان Server في مجال باسم مطابق ورقم مراجعة 50، بينما رقم الشبكة الحقيقية 12، فيوصله بـ Trunk. كل الـ Switches تقبل قاعدته لأن رقمه أعلى، فتُحذف الـ VLANs غير الموجودة لديه من كل المؤسسة، وتصبح منافذها **غير نشطة (Inactive)**، وينقطع المستخدمون. والأخطر أن هذا يحدث في الإصدارين 1 و2 حتى لو كان الـ Switch الدخيل في وضع **الـ Client**، لأن الـ Client أيضاً يعلن رقمه. **العلاج الوقائي:** قبل إدخال أي Switch إلى الشبكة صفّر رقم مراجعته، إما بتغيير اسم المجال إلى اسم مؤقت ثم إعادته، وإما بنقله إلى الوضع الشفاف ثم إعادته؛ فكلاهما يجعل الرقم 0.

**الإصدارات:**

- **VTPv1:** الإصدار الأصلي، يوزع الـ VLANs في **المدى العادي (Normal range) من 1 إلى 1005**. الـ Switch الشفاف فيه يمرر الإعلانات فقط إذا طابق اسم المجال والإصدار.
- **VTPv2:** يضيف دعم Token Ring، وفحوص اتساق (Consistency checks) للبيانات المدخلة، وتمرير أنواع البيانات غير المعروفة (Unrecognized TLV)، وأهم من ذلك أن **الشفاف يمرر الإعلانات بغض النظر عن اسم المجال**. وتغيير الإصدار على الـ Server ينتشر إلى المجال.
- **VTPv3:** يعالج عيوب سابقيه: يوزع **المدى الموسع (1006–4094)** والـ Private VLANs وحتى نسخ MST. ويقدم مفهوم **الـ Primary server**: لا يستطيع تعديل القاعدة إلا Switch واحد رُقّي إلى «أساسي» بأمر تنفيذي صريح `vtp primary`، والـ Servers الأخرى **ثانوية (Secondary)** تحفظ نسخة فقط. هذا يمنع حادث رقم المراجعة العشوائي إلى حد كبير. ويدعم كلمة مرور **مخفية (Hidden)** لا تظهر في الإعداد، ووضع Off لكل Trunk Port.

> في الإصدارين 1 و2، الـ VLANs الموسعة (1006–4094) لا تُنشأ إلا في الوضع الشفاف (أو Off). ولذلك كانت شبكات كثيرة تجعل كل الـ Switches شفافة وتعامل VTP كأنه غير موجود.

**كلمة المرور:** تُضبط بـ `vtp password`، وتدخل في حساب بصمة MD5 لإعلان الملخص. إن اختلفت كلمة المرور يرفض المستقبل التحديث ويزيد عداد «أخطاء البصمة» في `show vtp counters`. هي حماية من الخطأ والدخيل البسيط، لا تشفير للبيانات.

**التقليم (VTP Pruning):** افتراضياً يُغمر الـ Broadcast والـ Frames المجهولة لكل VLAN على كل Trunk مسموحة عليه، حتى إلى Switches ليس فيها Port واحد في تلك الـ VLAN. مع التقليم يرسل كل Switch رسائل **انضمام (Join)** تخبر الـ Neighbor بالـ VLANs النشطة لديه، فيتوقف الـ Neighbor عن إرسال حركة الغمر للشبكات غير المطلوبة على ذلك الـ Link. يُفعّل بـ `vtp pruning` على الـ Server فينتشر إلى المجال. وVLAN 1 والشبكات 1002–1005 **غير قابلة للتقليم**. ويمكن تحديد القائمة المؤهلة على الـ Port بالأمر `switchport trunk pruning vlan`. البديل اليدوي الأدق اليوم هو قائمة `switchport trunk allowed vlan`.

#### مثال عملي

مجال باسم `CAMPUS` بالإصدار 2، فيه DSW1 بوضع Server، وASW1 بوضع Client، وASW2 بالوضع الشفاف. والـ Links بينها من نوع Trunk.

```text
DSW1(config)# vtp domain CAMPUS
DSW1(config)# vtp version 2
DSW1(config)# vtp mode server
DSW1(config)# vtp password CHANGE_ME_LAB_ONLY
DSW1(config)# vtp pruning
DSW1(config)# vlan 10
DSW1(config-vlan)# name USERS
DSW1(config-vlan)# vlan 20
DSW1(config-vlan)# name VOICE

ASW1(config)# vtp domain CAMPUS
ASW1(config)# vtp mode client
ASW1(config)# vtp password CHANGE_ME_LAB_ONLY

ASW2(config)# vtp mode transparent
```

التحقق على ASW1 (مخرجات تمثيلية بصيغة IOS 15):

```text
ASW1# show vtp status
VTP Version capable             : 1 to 3
VTP version running             : 2
VTP Domain Name                 : CAMPUS
VTP Pruning Mode                : Enabled
VTP Traps Generation            : Disabled
Device ID                       : 0011.3333.3300
Configuration last modified by 10.10.99.1 at 3-1-93 00:14:52

Feature VLAN:
--------------
VTP Operating Mode                : Client
Maximum VLANs supported locally   : 255
Number of existing VLANs          : 7
Configuration Revision            : 2
MD5 digest                        : 0x3A 0x1F 0x7C 0x92 0x44 0x0B 0xE1 0x5D
                                    0x88 0x2E 0x61 0xC0 0x19 0xA7 0x53 0x0D

ASW1(config)# vlan 30
VTP VLAN configuration not allowed when device is in CLIENT mode.
```

عدد الـ VLANs 7 = الخمس الافتراضية (1 و1002 حتى 1005) + 10 + 20. ورقم المراجعة 2 لأن الـ Server أجرى تغييرين: إنشاء 10 ثم إنشاء 20 (إعادة التسمية داخل Session إعداد واحدة قد تُحسب تغييرات إضافية حسب الإصدار، لذا لا تعتمد على رقم محدد بل على تطابقه بين الـ Switches). ولاحظ رفض الـ Client إنشاء VLAN 30.

ولتصفير رقم مراجعة Switch جديد قبل توصيله:

```text
NEWSW(config)# vtp mode transparent
NEWSW(config)# vtp mode client
NEWSW# show vtp status | include Revision
Configuration Revision            : 0
```

#### الأخطاء الشائعة

- **توصيل Switch مستعمل دون تصفير رقم المراجعة**، فيمسح الـ VLANs من المؤسسة كلها. هذا أشهر سبب لخوف المهندسين من VTP.
- **اختلاف حالة الأحرف في اسم المجال** (`Campus` و`CAMPUS`)، فلا يتزامن جهازا الـ Switch.
- **نسيان أن VTP لا يعمل إلا عبر Trunk**؛ فأي Switch متصل بـ Access Port لن يتعلم شيئاً.
- **توقع أن VTP ينقل إسناد الـ Ports**؛ هو ينقل تعريف الـ VLAN فقط.
- **محاولة إنشاء VLAN 2000 على VTPv2 Server** ثم الاستغراب من رفض الأمر؛ المدى الموسع يحتاج الوضع الشفاف أو VTPv3.
- **الاعتقاد أن الوضع الشفاف «يوقف» VTP كلياً**؛ هو لا يتزامن لكنه يمرر الإعلانات بين جيرانه، ولإيقافها تماماً يُستخدم الوضع Off.

#### استكشاف الأعطال

1. `show vtp status` على جهازي الـ Switch: قارن اسم المجال حرفاً بحرف، والإصدار، والوضع، ورقم المراجعة، وبصمة MD5.
2. `show vtp password` للتأكد من كلمة المرور، و`show vtp counters` لرؤية عدادات الإعلانات المستلمة والمرسلة وأخطاء البصمة (Digest errors).
3. `show interfaces trunk` للتأكد من أن الـ Link يعمل Trunk فعلاً وأن الـ VLANs مسموحة، و`show interfaces trunk` يعرض أيضاً عموداً للشبكات **المقلمة** (Pruned) فلا تخلط بين التقليم وقائمة السماح.
4. وجود Ports في حالة **Inactive** في `show interfaces switchport` يعني أن الـ VLAN المسندة إليها لم تعد موجودة في القاعدة، وغالباً حدث استبدال بالمراجعة.
5. في VTPv3، إن رُفض التعديل على Server فتحقق هل هو `Primary` في `show vtp status`، ونفّذ `vtp primary vlan` عند الحاجة.

#### نقاط مهمة للامتحان

هذه النقاط مفيدة **لمقابلات العمل ولشبكات الحرم الموروثة**، وVTPv3 يرد أحياناً في مستوى CCNP:

- الوضع الافتراضي Server، والمجال الافتراضي فارغ، والإعلانات تمر عبر Trunk فقط.
- رقم المراجعة الأعلى يفوز ويستبدل القاعدة كاملة، حتى من Switch في وضع Client في v1/v2، ويُصفَّر بتغيير اسم المجال أو بالمرور على الوضع الشفاف.
- الإصداران v1/v2 يوزعان المدى 1–1005 فقط، وv3 يوزع المدى الموسع وPVLAN ويضيف الـ Server الأساسي وكلمة المرور المخفية.
- الشفاف في v2 يمرر الإعلانات بغض النظر عن المجال، ولا يتزامن، ورقم مراجعته صفر.
- التقليم يقلل الغمر غير الضروري، وVLAN 1 و1002–1005 غير قابلة للتقليم.
- إعلان الملخص كل 5 دقائق وعند كل تغيير.

#### أسئلة مراجعة

1. لدينا Switch في وضع Client ضمن VTPv2 رقم مراجعته 40، وُصل بشبكة رقم مراجعتها 15 والمجال نفسه. ماذا يحدث؟
   <details><summary>الإجابة</summary>يعلن الـ Client رقمه الأعلى، فتقبل الـ Servers والـ Clients قاعدته بدلاً من قاعدتهم، وتُحذف الـ VLANs غير الموجودة فيها من كل المجال، فتصبح الـ Ports المسندة إليها غير نشطة.</details>
2. ما طريقتان لتصفير رقم المراجعة؟
   <details><summary>الإجابة</summary>نقل الـ Switch إلى الوضع الشفاف ثم إعادته إلى وضعه، أو تغيير اسم المجال إلى اسم آخر ثم إعادته. في الحالتين يصبح الرقم 0.</details>
3. لماذا لا يستطيع VTPv2 Server إنشاء VLAN رقم 1500، وما الحلان؟
   <details><summary>الإجابة</summary>لأن v1/v2 لا يدعمان المدى الموسع 1006–4094 إلا في الوضع الشفاف. الحلان: جعل الـ Switch شفافاً (فتبقى الـ VLAN محلية)، أو الترقية إلى VTPv3 الذي يوزع المدى الموسع.</details>
4. ما الفرق بين التقليم (Pruning) وقائمة `switchport trunk allowed vlan`؟
   <details><summary>الإجابة</summary>التقليم ديناميكي: يتوقف إرسال الغمر لـ VLAN على Link معين حين لا يعلن الـ Neighbor حاجته إليها برسائل Join. أما قائمة السماح فيدوية وثابتة، وتمنع كل حركة الـ VLAN على الـ Link سواء احتاجها الـ Neighbor أم لا.</details>
5. كيف يقلل VTPv3 خطر حادث رقم المراجعة؟
   <details><summary>الإجابة</summary>بمفهوم الـ Server الأساسي: لا تُقبل التعديلات إلا من Switch واحد رُقي صراحة بالأمر `vtp primary`، والـ Servers الثانوية لا تستطيع فرض قاعدتها، فإدخال Switch برقم أعلى لا يكفي وحده للاستبدال كما في v1/v2.</details>
6. وُصل Switch جديد، اسم مجاله فارغ، بـ Trunk إلى Server في المجال `CAMPUS`. ما الذي سيحدث لاسم مجاله؟
   <details><summary>الإجابة</summary>في v1/v2 يتبنى الـ Switch ذو المجال الفارغ تلقائياً اسم `CAMPUS` من أول إعلان يصله عبر Trunk.</details>

#### اللابات وبنك الأسئلة

لا يوجد بنك أسئلة لموضوعات المناهج السابقة. الأقرب للتطبيق:

- [Lab 06-02: VTP Domains, Voice VLAN and a Dedicated Management VLAN](../../../ccna/06-vlans-and-trunking/labs/ccna-lab-06-02-vtp-voice-management-vlan/README.md) — يبني مجالاً بثلاثة أوضاع ويعيد إنتاج حادث رقم المراجعة بأمان.
- [Lab 06-03: Multi-Switch VLAN and Trunk Fault Hunt](../../../ccna/06-vlans-and-trunking/labs/ccna-lab-06-03-multi-switch-vlan-fault-hunt/README.md) — أعطال الـ VLANs والـ Trunk.
- [وحدة VLANs وTrunking النظرية](../../../ccna/06-vlans-and-trunking/README.md).
- الأقسام الحالية في هذا الكتاب: [2.1.a](02-network-access.md#topic-2.1.a) و[2.2.a](02-network-access.md#topic-2.2.a) و[2.2.c](02-network-access.md#topic-2.2.c).

<a id="legacy-switch-stacking"></a>
### L1.3 — تكديس السويتشات وتجميع الهياكل (Switch stacking and chassis aggregation: StackWise, VSS, StackWise Virtual)

#### الشرح

> **من المنهج السابق:** ورد في أهداف CCNA 200-125 هدف يطلب وصف فوائد تكديس الـ Switches (Switch stacking) وتجميع الهياكل (Chassis aggregation). لم يعد هدفاً في 200-301، وتقنيات الإتاحة العالية المرتبطة به مثل SSO تُدرس اليوم في مستوى CCNP (ENCOR 350-401).

**المشكلة:** في الطبقة الثانية التقليدية، الـ Access Switch المتصل باثنين من الـ Distribution Switches عبر اثنين من الـ Links يكوّن Loop، فيحجب STP أحدهما، ونستخدم نصف السعة فقط، وننتظر STP عند الأعطال، ونحتاج FHRP على الـ Distribution Switches. وفي غرفة الأجهزة التي فيها خمسة Access Switches متجاورة، ندير خمسة أجهزة منفصلة بخمسة عناوين وخمسة ملفات إعداد. التكديس والتجميع يحلان المشكلتين بفكرة واحدة: **عدة أجهزة فيزيائية تعمل جهازاً منطقياً واحداً**.

**التكديس (StackWise):** تُربط Switches من العائلة نفسها، مثل Catalyst 3750 قديماً ثم 3850 و9300 و9200، من الخلف بكوابل تكديس خاصة في **Loop** مغلقة. تسمى أجيال التقنية بسعتها: StackWise ثم StackWise Plus في عائلة 3750، وStackWise-480 في 3850 و9300، وStackWise-160 في 9200. وأهم خصائصه:

- **Control Plane واحد وإدارة واحدة:** عنوان IP إداري واحد، وملف إعداد واحد، وSSH Session واحدة. في عائلات IOS XE يوجد Switch **نشط (Active)** يدير المكدس وآخر **احتياطي (Standby)** جاهز للتولي (مع SSO)، والباقي **أعضاء (Members)**. وفي 3750 القديم كان اسمه **الرئيسي (Master)**.
- **الانتخاب:** يبقى الـ Switch النشط الحالي نشطاً إن وُجد، وإلا يفوز صاحب أعلى **أولوية (Priority)** من 1 إلى 15 (الافتراضية 1)، ثم معايير أخرى مثل مدة التشغيل وأصغر عنوان MAC. تُضبط في IOS XE من الوضع التنفيذي المميز بالأمر `switch <n> priority <1-15>` (وكان في 3750 بنظام IOS الكلاسيكي أمراً في وضع الإعداد العام).
- **ترقيم الـ Interfaces:** يصبح رقم الـ Switch في المكدس أول جزء من اسم الـ Interface، فالـ Port 5 في الـ Switch الثالث هو `GigabitEthernet3/0/5`. ويمكن تغيير الرقم بـ `switch <n> renumber <m>` (من الوضع التنفيذي المميز في IOS XE) مع إعادة تشغيل العضو.
- **الـ Loop في المكدس:** إن انقطع Cable واحد يبقى المكدس عاملاً بنصف عرض الـ Loop، لأن المسار يلتف من الجهة الأخرى.
- **الحد الأقصى:** ثمانية Switches في مكدس Catalyst 9200 و9300، وتسعة في عائلتي 3750 و3850. راجع ورقة بيانات الطراز دائماً لأن بعض الطرز الفرعية أقل.
- **تقاسم الطاقة (StackPower)** في بعض الطرز: يتشارك أعضاء المكدس مصادر الطاقة بـ Cables منفصلة.

**تجميع الهياكل (VSS وStackWise Virtual):** التكديس يناسب الـ Access Layer. أما في التوزيع والنواة فنحتاج إلى جمع **جهازي Switch كبيرين** فقط، في موقعين قد يكونان في غرفتين مختلفتين، عبر Ethernet Links عادية.

- **VSS (Virtual Switching System):** على Catalyst 6500 و4500-E قديماً. جهازا Switch يرتبطان بـ **الـ Virtual Switch Link (VSL)**، وهو EtherChannel خاص يحمل حركة التحكم وما يلزم من البيانات. يعمل الـ Control Plane على Switch واحد **نشط** بينما يمرر الاثنان البيانات معاً.
- **StackWise Virtual (SVL):** الخليفة الحديث على Catalyst 9000 (مثل 9400 و9500 و9600). الفكرة نفسها: جهازا Switch، وبينهما StackWise Virtual Link، وControl Plane واحد نشط وآخر احتياطي.
- **كشف التشغيل الثنائي (Dual-active detection):** إن انقطع الـ VSL أو الـ SVL كاملاً يظن كل Switch أن الآخر مات فيصبح الاثنان نشطين بالعناوين نفسها، وهذه كارثة. لذلك يُضاف Link منفصل للكشف أو آلية عبر PAgP المحسّن، فيعرف أحدهما ما حدث ويعطّل منافذه.

**الفائدة الكبرى: EtherChannel متعدد الهياكل (Multichassis EtherChannel, MEC):** لأن جهازي الـ Switch يظهران جهازاً واحداً، يستطيع الـ Access Switch أن يمد Link إلى كل منهما ويجمعهما في **EtherChannel واحد** بـ LACP. فيمرر كل من الـ Links الحركة معاً، ولا يرى STP أي Loop لأن القناة Port منطقي واحد، وسقوط أحد الـ Links لا يغير بنية STP أصلاً. وفي المكدس يسمى الشيء نفسه **EtherChannel عبر المكدس (Cross-stack EtherChannel)**، وفيه تجتمع Ports من Switches مختلفة في المكدس ضمن قناة واحدة.

```mermaid
flowchart TB
  subgraph LOGICAL["سويتش منطقي واحد (StackWise Virtual)"]
    C1["DSW1 - Active"] ---|"SVL"| C2["DSW2 - Standby"]
  end
  A1["ASW1"] -->|"Po1 عضو 1"| C1
  A1 -->|"Po1 عضو 2"| C2
  A2["ASW2"] -->|"Po2 عضو 1"| C1
  A2 -->|"Po2 عضو 2"| C2
```

| المعيار | طبقة ثانية تقليدية | تكديس أو StackWise Virtual |
|---|---|---|
| الـ Links الصاعدة | واحد يمرر وواحد محجوب | الاثنان يمرران في EtherChannel |
| زمن التحويل عند سقوط Link | زمن تقارب STP | إعادة توزيع داخل القناة، جزء من الثانية عادة |
| الـ Default Gateway | تحتاج HSRP أو VRRP | عنوان SVI واحد على الجهاز المنطقي |
| الإدارة | جهاز لكل Switch | جهاز منطقي واحد |
| نقطة الضعف | تعقيد STP وFHRP | Control Plane مشترك، وترقية البرمجيات تمس الجميع |

**مقارنة مع vPC:** في Cisco Nexus توجد تقنية vPC التي تعطي النتيجة نفسها للـ Access Switch (قناة واحدة إلى جهازين)، لكن كل Switch منهما يبقى بـ Control Plane مستقل وإدارة منفصلة. هذا فرق جوهري يُسأل عنه في المقابلات.

#### مثال عملي

مكدس من ثلاثة Catalyst 9300 Switches. نريد الـ Switch 1 نشطاً والـ Switch 2 احتياطياً، ثم ننشئ EtherChannel عبر المكدس إلى الـ Distribution Switch، عضو في الـ Switch 1 وعضو في الـ Switch 3 (أوامر الأولوية في IOS XE تنفيذية وتطلب تأكيداً، ونص رسالة التأكيد أدناه تمثيلي):

```text
STACK# switch 1 priority 15
WARNING: Changing the switch priority may result in a configuration change for that switch.
Do you want to continue?[y/n]? [yes]: y
STACK# switch 2 priority 14
Do you want to continue?[y/n]? [yes]: y
STACK# configure terminal
STACK(config)# interface range GigabitEthernet1/0/48 , GigabitEthernet3/0/48
STACK(config-if-range)# switchport mode trunk
STACK(config-if-range)# channel-group 1 mode active
```

التحقق (مخرجات تمثيلية):

```text
STACK# show switch
Switch/Stack Mac Address : 0011.4444.0100 - Local Mac Address
Mac persistency wait time: Indefinite
                                             H/W   Current
Switch#   Role    Mac Address     Priority Version  State
-------------------------------------------------------------
*1       Active   0011.4444.0100     15     V01     Ready
 2       Standby  0011.4444.0200     14     V01     Ready
 3       Member   0011.4444.0300     1      V01     Ready

STACK# show switch stack-ports
  Switch#    Port1       Port2
  -------    -----       -----
    1         OK          OK
    2         OK          OK
    3         OK          OK

STACK# show etherchannel summary | begin Group
Group  Port-channel  Protocol    Ports
------+-------------+-----------+-------------------------------
1      Po1(SU)         LACP      Gi1/0/48(P)  Gi3/0/48(P)
```

النجمة تشير إلى الـ Switch الذي نفذنا عليه الأمر. وظهور `OK` لكل الـ Stack Ports يعني أن الـ Loop مغلقة. لو ظهر `DOWN` في أحد الـ Ports لعمل المكدس بنصف عرض الـ Loop. وتغيير الأولوية لا ينقل الدور النشط فوراً؛ الانتخاب يحدث عند إعادة تشغيل المكدس أو سقوط النشط، وهذا يمنع التقلب.

#### الأخطاء الشائعة

- **الظن أن رفع الأولوية ينقل الدور النشط فوراً**؛ لا يوجد استباق في انتخاب المكدس.
- **خلط Switches بإصدارات برمجيات مختلفة**؛ العضو المختلف قد يبقى في حالة عدم توافق (Version mismatch) ولا يدخل المكدس حتى يُحدّث.
- **عدم إغلاق Loop التكديس** (Cable ناقص)، فيعمل المكدس بنصف السعة، وسقوط Cable آخر يقسمه إلى مكدسين.
- **نسيان كشف التشغيل الثنائي** في VSS أو StackWise Virtual.
- **وضع كل أعضاء القناة في Switch واحد من المكدس**، فتضيع فائدة التكرار إن سقط ذلك الـ Switch.
- **الخلط بين vPC وVSS/SVL** من حيث عدد مستويات التحكم.

#### استكشاف الأعطال

- `show switch` و`show switch detail`: الأدوار والأولويات والحالة (`Ready` أو `Version Mismatch` أو `Provisioned` لعضو معرّف غير موجود).
- `show switch stack-ports` و`show switch stack-ports summary`: حالة كوابل الـ Loop.
- `show redundancy` لمعرفة حالة SSO بين النشط والاحتياطي.
- `show etherchannel summary`: هل كل الأعضاء في الحالة `P`؟ عضو بحالة `I` أو `s` يعني مشكلة في التفاوض أو عدم تطابق الإعداد.
- في StackWise Virtual: `show stackwise-virtual` و`show stackwise-virtual link` و`show stackwise-virtual dual-active-detection`.

#### نقاط مهمة للامتحان

هذه النقاط مهمة **للمقابلات ولمستوى CCNP** حيث تُدرس الإتاحة العالية وSSO بعمق أكبر:

- التكديس والتجميع يجعلان عدة أجهزة جهازاً منطقياً واحداً: إدارة واحدة وControl Plane واحد.
- المكدس الحديث فيه Active وStandby وMembers، والانتخاب بأعلى أولوية (1–15، الافتراضية 1) دون استباق.
- تقنيتا VSS على 6500/4500-E وStackWise Virtual على Catalyst 9000 تجمعان جهازي Switch عبر VSL/SVL وتحتاجان كشف التشغيل الثنائي.
- الـ MEC أو الـ Cross-stack EtherChannel يلغي الـ Links المحجوبة بـ STP ويغني عن FHRP.
- تقنية vPC في Nexus تعطي قناة إلى جهازين لكن بمستويي تحكم مستقلين.

#### أسئلة مراجعة

1. ما ميزتان يحصل عليهما Access Switch متصل بجهازي Distribution Switch في StackWise Virtual مقارنة بتصميم STP التقليدي؟
   <details><summary>الإجابة</summary>يمرر كل من الـ Uplinks الحركة معاً في EtherChannel واحد بدل حجب أحدهما، وسقوط Link لا يتطلب تقارب STP. إضافة إلى Gateway واحد دون حاجة إلى HSRP أو VRRP.</details>
2. في مكدس من أربعة Switches، ما اسم الـ Port 12 في الـ Switch الرابع؟
   <details><summary>الإجابة</summary>`GigabitEthernet4/0/12` (مع النوع الفعلي للـ Port)، لأن رقم العضو هو أول جزء من اسم الـ Interface.</details>
3. رفع مهندس أولوية الـ Switch 3 إلى 15 بينما الـ Switch 1 نشط بأولوية 10. هل يصبح الـ Switch 3 نشطاً فوراً؟
   <details><summary>الإجابة</summary>لا. انتخاب المكدس لا يستبق؛ يبقى الـ Switch 1 نشطاً حتى إعادة تشغيل المكدس أو سقوط النشط، وعندها يفوز صاحب الأولوية الأعلى.</details>
4. ما خطر التشغيل الثنائي (Dual-active) وكيف يُعالج؟
   <details><summary>الإجابة</summary>إن انقطع الـ VSL أو الـ SVL كاملاً يصبح جهازا الـ Switch نشطين بالعناوين والإعداد نفسه، فتتضارب العناوين وتضطرب الشبكة. يُعالج بآلية كشف مستقلة (Link مخصص للكشف أو PAgP المحسّن) تجعل أحدهما يعطّل منافذه.</details>
5. ما الفرق الجوهري بين vPC وStackWise Virtual؟
   <details><summary>الإجابة</summary>في StackWise Virtual يكون لجهازي الـ Switch معاً Control Plane واحد وإعداد واحد، أما في vPC فيبقى كل Switch جهازاً مستقلاً بـ Control Plane وإعداد خاص، مع تنسيق بينهما عبر الـ Peer Link، بينما يرى الـ Access Switch قناة واحدة في الحالتين.</details>

#### اللابات وبنك الأسئلة

لا يوجد بنك أسئلة لموضوعات المناهج السابقة ولا Lab مخصص للتكديس في المستودع لأن المحاكيات لا تدعمه عادة. الأقرب:

- [Lab 08-02: LACP EtherChannel](../../../ccna/08-stp-and-etherchannel/labs/ccna-lab-08-02-lacp-etherchannel/README.md) و[Lab 08-04: First LACP bundles](../../../ccna/08-stp-and-etherchannel/labs/ccna-lab-08-04-first-lacp-bundles/README.md) — أساس MEC.
- [Lab 01-04: SOHO and two-tier campus roles](../../../ccna/01-network-fundamentals/labs/ccna-lab-01-04-soho-two-tier-campus-roles/README.md) — أدوار طبقات الحرم.
- [وحدة ENCOR للتبديل المتقدم](../../../ccnp-enterprise/encor/01-advanced-layer2-switching/README.md).
- الأقسام الحالية في هذا الكتاب: [2.4](02-network-access.md#topic-2.4) و[1.2.a](01-network-fundamentals.md#topic-1.2.a) و[3.5](03-ip-connectivity.md#topic-3.5).

<a id="legacy-span-rspan"></a>
### L1.4 — مرآة المنافذ SPAN وRSPAN وERSPAN (Port mirroring: SPAN, RSPAN, ERSPAN)

#### الشرح

> **من المنهج السابق:** ورد الـ Local SPAN ضمن أدوات IOS لاستكشاف الأعطال في CCNA 200-125. لم يعد هدفاً في 200-301، وانتقل SPAN وRSPAN وERSPAN إلى مجال «ضمان الشبكة (Network Assurance)» في ENCOR 350-401.

**المشكلة:** الـ Switch، بخلاف الموزع القديم، لا يرسل الـ Frame إلا إلى الـ Port المقصود. لذلك إن وصلت حاسوباً عليه محلل Packets مثل Wireshark بـ Port عادي، فلن ترى إلا الـ Broadcast وحركته الخاصة، لا حركة الـ Server الذي تريد فحصه. **مرآة الـ Ports (Port mirroring)**، واسمها في Cisco **SPAN (Switched Port Analyzer)**، تجعل الـ Switch ينسخ الـ Frames المارة بـ Ports أو VLANs معينة ويرسل النسخ إلى Port مخصص للتحليل.

**المكونات:**

- **المصدر (Source):** Port أو أكثر، أو قناة EtherChannel، أو VLAN كاملة (ويسمى عندها VSPAN). ولكل مصدر **اتجاه**: الاستقبال `rx`، أو الإرسال `tx`، أو الاثنان `both` وهو الافتراضي.
- **الوجهة (Destination):** الـ Port الذي يتصل به جهاز التحليل. الـ Destination Port **لا يعمل كـ Port عادي** أثناء الـ Session: لا يستقبل حركة من الجهاز المتصل به افتراضياً، ولا يشارك في STP، ويظهر في `show interfaces status` بالحالة `monitoring`.
- **الـ Session:** ربط مصادر بوجهة تحت رقم، وعدد الـ Sessions المسموح به محدود ويختلف حسب المنصة.

**الأنواع الثلاثة:**

| النوع | مكان المصدر والوجهة | كيف تنتقل النسخ | المتطلب |
|---|---|---|---|
| Local SPAN | على الـ Switch نفسه | داخل الـ Switch | لا شيء إضافي |
| RSPAN (Remote SPAN) | جهازا Switch مختلفان في الطبقة الثانية | **VLAN مخصصة** بخاصية `remote-span` عبر Trunk Links | الـ VLAN مسموحة على كل Trunk في الطريق |
| ERSPAN (Encapsulated Remote SPAN) | أي جهازين بينهما اتصال IP | مغلفة في **GRE** (نوع البروتوكول `0x88BE` في الإصدار الشائع) | منصة تدعمه، مثل Catalyst 9000 والـ Routers العاملة بنظام IOS XE |

**RSPAN بالتفصيل:** على الـ Source Switch تُرسل النسخ إلى VLAN خاصة تُعرّف بأمر `remote-span` تحت الـ VLAN. هذه الـ VLAN لا يتصل بها أي جهاز ولا تحمل حركة عادية، و**يتوقف فيها تعلم عناوين MAC**، فتغمر النسخ عبر الـ Trunk حتى تصل إلى الـ Destination Switch، وهناك Session ثانية مصدرها الـ VLAN البعيدة ووجهتها الـ Port الموصول بالمحلل. ولأن النسخ تمر بكل Trunk مسموحة عليه، يجب ضبط الطريق بعناية حتى لا تُغرق Links لا علاقة لها بالمراقبة.

**ERSPAN بالتفصيل:** يحل مشكلة RSPAN الأساسية، وهي أنه محصور في نطاق طبقة ثانية واحد. يغلف ERSPAN النسخ في GRE مع ERSPAN Header فيه **معرّف الـ Session (ERSPAN ID)**، ويرسلها إلى عنوان IP بعيد، قد يكون جهاز تحليل في مركز بيانات آخر أو Router يفك الـ Encapsulation ويرسل النسخ إلى Port محلي. فتمر النسخ عبر شبكة موجّهة عادية.

**تنبيهات جوهرية:**

- **الإفراط في الاشتراك (Oversubscription):** يحمل الـ Gigabit Port العامل بالازدواج الكامل حتى 1 غيغابت في كل اتجاه. مراقبة الاتجاهين `both` تنتج حتى 2 غيغابت، وإن كانت الوجهة غيغابت واحدة فستضيع نسخ. ومراقبة VLAN كاملة أسوأ.
- **النسخ ليست مضمونة:** الـ Switch يعطي الأولوية للحركة الحقيقية، فلا تعتمد على SPAN في إثبات قانوني بأن «الـ Packet لم تمر».
- **أخطاء الطبقة الأولى لا تُنسخ:** الـ Frames التالفة (CRC) تُسقط قبل النسخ عادة، فلا تبحث عنها في SPAN.
- **الـ Tags:** افتراضياً تخرج النسخ من الوجهة دون 802.1Q Tag (Untagged). وإن أردت رؤية رقم الـ VLAN فاستخدم `encapsulation replicate` على الوجهة.
- **قيود:** لا يكون الـ Port مصدراً ووجهة في الوقت نفسه، ولا تكون قناة EtherChannel وجهة، ولا يكون الـ Destination Port مصدراً لـ Session أخرى.

#### مثال عملي

**Local SPAN:** لدينا Server على `Gi1/0/10` ومحلل على `Gi1/0/24`، ونريد رؤية حركة الـ Server في الاتجاهين مع الـ Tags:

```text
SW1(config)# monitor session 1 source interface GigabitEthernet1/0/10 both
SW1(config)# monitor session 1 destination interface GigabitEthernet1/0/24 encapsulation replicate
```

**RSPAN:** الـ Server على SW1، والمحلل على SW3، والطريق SW1 ثم SW2 ثم SW3 عبر Trunk. نعرّف VLAN 900 للمراقبة على الـ Switches الثلاثة (أو بـ VTP إن كان يوزعها):

```text
SW1(config)# vlan 900
SW1(config-vlan)# name RSPAN
SW1(config-vlan)# remote-span
SW1(config-vlan)# exit
SW1(config)# monitor session 2 source interface GigabitEthernet1/0/10 both
SW1(config)# monitor session 2 destination remote vlan 900

SW2(config)# vlan 900
SW2(config-vlan)# remote-span

SW3(config)# vlan 900
SW3(config-vlan)# remote-span
SW3(config-vlan)# exit
SW3(config)# monitor session 2 source remote vlan 900
SW3(config)# monitor session 2 destination interface GigabitEthernet1/0/24
```

**ERSPAN** على Catalyst 9000 (صيغة IOS XE، والمحلل على `192.0.2.50`):

```text
SW1(config)# monitor session 10 type erspan-source
SW1(config-mon-erspan-src)# source interface GigabitEthernet1/0/10 both
SW1(config-mon-erspan-src)# destination
SW1(config-mon-erspan-src-dst)# erspan-id 100
SW1(config-mon-erspan-src-dst)# ip address 192.0.2.50
SW1(config-mon-erspan-src-dst)# origin ip address 10.10.99.11
SW1(config-mon-erspan-src-dst)# exit
SW1(config-mon-erspan-src)# no shutdown
```

التحقق من الـ Session المحلية (مخرجات تمثيلية):

```text
SW1# show monitor session 1
Session 1
---------
Type                     : Local Session
Source Ports             :
    Both                 : Gi1/0/10
Destination Ports        : Gi1/0/24
    Encapsulation        : Replicate
          Ingress        : Disabled

SW1# show interfaces GigabitEthernet1/0/24 status
Port         Name               Status       Vlan       Duplex  Speed Type
Gi1/0/24                        monitoring   1          a-full a-1000 10/100/1000BaseTX
```

#### الأخطاء الشائعة

- **المحلل لا يرى شيئاً** لأن ERSPAN Session لم تُفعّل بـ `no shutdown` (فهذه الـ Sessions تبدأ معطلة).
- **استخدام الـ Destination Port للإدارة** ثم الاستغراب من فقد الاتصال بالمحلل؛ الوجهة لا تقبل حركة واردة إلا بخيار `ingress`.
- **نسيان `remote-span` على Switch وسيط** أو منع VLAN 900 في قائمة السماح على أحد الـ Trunks، فتنقطع النسخ في منتصف الطريق.
- **مراقبة VLAN كاملة أو عدة Gigabit Ports** إلى وجهة واحدة، فيضيع جزء كبير من النسخ دون أي تحذير.
- **ترك SPAN Sessions قديمة** بعد انتهاء التحقيق، فتبقى Ports معطلة عن العمل العادي، وتبقى حركة إضافية على الـ Trunk.
- **توقع رؤية أخطاء CRC** في الالتقاط؛ هذه تظهر في عدادات الـ Interface لا في SPAN.

#### استكشاف الأعطال

1. `show monitor session all` أو `show monitor session <n> detail`: تأكد من المصادر والاتجاه والوجهة ونوع الـ Session وأنها ليست في حالة معطلة.
2. `show interfaces <dest> status`: يجب أن يظهر `monitoring`. وإن ظهر `connected` فالـ Session ليست مرتبطة بالـ Port.
3. في RSPAN: `show vlan remote-span` يعرض الشبكات المعرّفة للمراقبة البعيدة، و`show interfaces trunk` للتأكد أن الـ VLAN مسموحة وتمرر على كل Link.
4. في ERSPAN: اختبر الوصول بـ `ping 192.0.2.50 source 10.10.99.11`، وتحقق من أن أي Firewall في الطريق يسمح بـ GRE (بروتوكول IP رقم 47).
5. على المحلل: فلتر الالتقاط لا يستبعد الحركة، وبطاقة الشبكة في وضع الاستماع الشامل (Promiscuous). ولاحظ أن بعض المحاكيات الافتراضية لا تنفذ نسخ SPAN أصلاً.

#### نقاط مهمة للامتحان

هذه النقاط مهمة **لامتحان ENCOR 350-401** (مجال Network Assurance) **ولمقابلات العمل**:

- الـ Local SPAN على Switch واحد، وRSPAN عبر VLAN بخاصية `remote-span` في الطبقة الثانية، وERSPAN عبر GRE فوق شبكة IP.
- الاتجاه الافتراضي للمصدر `both`، والمصدر قد يكون Port أو VLAN، والوجهة Port فيزيائي واحد لا قناة.
- الـ Destination Port لا يمرر حركة عادية ولا يشارك في STP ويظهر بالحالة `monitoring`.
- مراقبة الاتجاهين قد تتجاوز سعة الوجهة فتضيع نسخ، والـ Frames التالفة لا تُنسخ.
- تحتاج ERSPAN Session إلى `no shutdown` ومعرّف Session وعنوان أصل وعنوان وجهة.

#### أسئلة مراجعة

1. لماذا لا يكفي توصيل محلل Packets بـ Port عادي في الـ Switch لرؤية حركة Server معين؟
   <details><summary>الإجابة</summary>لأن الـ Switch يرسل الـ Frames أحادية الوجهة إلى الـ Port الموصول بالمستقبل فقط بعد تعلم عنوانه، فلا يرى المحلل إلا الـ Broadcast والغمر وحركته الخاصة. SPAN ينسخ حركة الـ Server إلى الـ Port الموصول بالمحلل صراحة.</details>
2. لدينا Server على Gigabit Port يعمل بازدواج كامل بنحو 800 ميغابت في كل اتجاه، ونراقبه بـ `both` إلى وجهة غيغابت. ماذا تتوقع؟
   <details><summary>الإجابة</summary>مجموع النسخ نحو 1.6 غيغابت في الثانية، أكبر من سعة الوجهة البالغة 1 غيغابت، فستضيع نسخ كثيرة. الحل وجهة أسرع، أو مراقبة اتجاه واحد، أو تصفية الحركة.</details>
3. ما الذي يجعل VLAN صالحة لـ RSPAN، ولماذا يتوقف فيها تعلم عناوين MAC؟
   <details><summary>الإجابة</summary>تعريفها بالأمر `remote-span` تحت إعداد الـ VLAN على كل Switch في الطريق. يتوقف التعلم حتى تُغمر النسخ دائماً عبر الـ Trunk إلى الـ Destination Switch، ولا تُوجّه بحسب عناوين المصدر الأصلية التي لا علاقة لها بمسار المراقبة.</details>
4. متى تختار ERSPAN بدلاً من RSPAN؟
   <details><summary>الإجابة</summary>حين يكون المحلل خارج نطاق الطبقة الثانية للمصدر، مثل موقع آخر أو مركز بيانات بعيد بينهما Routers، لأن ERSPAN يغلف النسخ في GRE ويوجهها كـ IP Packets.</details>
5. تحتاج إلى أن تظهر أرقام الـ VLAN في الالتقاط من Trunk Port مُراقَب. ماذا تضيف؟
   <details><summary>الإجابة</summary>الخيار `encapsulation replicate` على الـ Destination Port حتى تخرج النسخ بالـ Tags الأصلية، لأن السلوك الافتراضي يزيل الـ Tag.</details>

#### اللابات وبنك الأسئلة

لا يوجد بنك أسئلة لموضوعات المناهج السابقة. الأقرب للتطبيق:

- [Lab 14-03: L2 attack incident response](../../../ccna/14-network-security-fundamentals/labs/ccna-lab-14-03-l2-attack-incident-response/README.md) — يستخدم SPAN Session لجمع الأدلة.
- [Lab 03-04: Unknown unicast flooding analysis](../../../ccna/03-ethernet-and-switching/labs/ccna-lab-03-04-unknown-unicast-flooding-analysis/README.md) — فهم متى يرى المحلل الحركة دون SPAN.
- [وحدة ENCOR لضمان الشبكة (SPAN وRSPAN وERSPAN)](../../../ccnp-enterprise/encor/20-network-assurance/README.md) و[لابها](../../../ccnp-enterprise/encor/20-network-assurance/labs/encor-lab-20-01-assurance-netflow-sla-telemetry/README.md).
- الأقسام الحالية في هذا الكتاب: [1.4](01-network-fundamentals.md#topic-1.4) و[2.2.a](02-network-access.md#topic-2.2.a).

<a id="legacy-legacy-lan-devices"></a>
### L1.5 — أجهزة ووسائط الشبكات المحلية القديمة: الموزع والجسر والمكرر وCSMA/CD وToken Ring وFDDI (Legacy LAN devices and media)

#### الشرح

> **من المنهج السابق:** كانت الموزعات والـ Bridges والـ Collision Domains وCSMA/CD تُدرس صراحة في مناهج CCNA السابقة، وبقيت أعطال التصادم والازدواج ضمن CCNA 200-125، وكانت Token Ring وFDDI تُذكر في مناهج أقدم منها. في 200-301 لم يبق منها إلا ما يخدم فهم الوسائط المشتركة ومشكلات الازدواج والتصادم (الموضوعان 1.3.b و1.4).

**لماذا ندرس التاريخ؟** لأن كثيراً من سلوك Ethernet اليوم لا يُفهم إلا به: لماذا أقل طول للـ Frame 64 بايتاً؟ ولماذا يدل «التصادم المتأخر» على عدم تطابق الازدواج؟ ولماذا توجد الـ VLANs 1002 إلى 1005 في كل Cisco Switch ولا يمكن حذفها؟

**الوسائط المشتركة الأولى:** بدأت Ethernet بسلك محوري واحد تتصل به كل الأجهزة: **10BASE5** (المحوري السميك Thicknet، حتى 500 متر للقطعة) ثم **10BASE2** (المحوري الرفيع Thinnet، حتى 185 متراً). كل الأجهزة على السلك نفسه، فإذا أرسل جهازان معاً تداخلت إشارتاهما، وهذا هو **التصادم (Collision)**.

**المكرر (Repeater):** جهاز في **الطبقة الأولى** يستقبل الإشارة الضعيفة ويعيد توليدها ليمد طول الشبكة. لا يفهم الـ Frames ولا العناوين. وكانت قاعدة **5-4-3** تحد Ethernet بعشرة ميغابت على المحوري: حتى خمس قطع بينها أربعة مكررات، وثلاث قطع فقط يُسمح فيها بأجهزة، حتى يبقى زمن انتشار الإشارة في الحدود التي يتطلبها اكتشاف التصادم.

**الموزع (Hub):** مكرر متعدد الـ Ports ظهر مع **10BASE-T** والـ Twisted-pair Cable والبنية النجمية. كل ما يدخل من Port يُرسل إلى **كل** الـ Ports الأخرى. فالموزع فيزيائياً نجمة لكن منطقياً سلك مشترك: **Collision Domain واحد** و**مجال Broadcast واحد (Broadcast domain)** لكل منافذه، والعمل **نصف ازدواج (Half duplex)** إجبارياً، والسعة مقسومة بين كل الأجهزة.

**الـ Bridge:** جهاز في **الطبقة الثانية** يقسم الشبكة إلى قطع. يتعلم عناوين MAC المصدر على كل Port، ويمرر الـ Frame إلى القطعة الأخرى فقط إذا كانت الوجهة هناك أو مجهولة، ويرشحه (Filter) إذا كانت في القطعة نفسها. هذا هو **التجسير الشفاف (Transparent bridging)**: تعلم، ثم غمر للمجهول، ثم تمرير أو ترشيح. كل Port في الـ Bridge يمثل Collision Domain مستقلاً، لكن كل الـ Ports مجال Broadcast واحد. وكانت الـ Bridges قليلة الـ Ports وتعالج بالبرمجيات. ومن هنا جاء STP: صُمم أصلاً لمنع الـ Loops بين الـ Bridges، ولذلك تقول المصطلحات «الـ Root Bridge» لا «الـ Root Switch».

**الـ Switch:** في جوهره **Bridge متعدد الـ Ports يعمل بالـ Hardware** (ASIC). كل Port يمثل Collision Domain خاصاً، ومع الازدواج الكامل يختفي التصادم كلياً. والـ Broadcast Domain يبقى واحداً لكل VLAN، والـ Router وحده (أو الـ Layer 3 Switch) يفصل الـ Broadcast Domains.

| الجهاز | الطبقة | الـ Collision Domains | الـ Broadcast Domains | الازدواج |
|---|---|---|---|---|
| مكرر/موزع | 1 | واحد لكل الجهاز | واحد | نصف فقط |
| Bridge | 2 | واحد لكل Port | واحد | نصف أو كامل |
| Switch | 2 | واحد لكل Port | واحد لكل VLAN | كامل عادة |
| Router | 3 | واحد لكل Port | واحد لكل Port | كامل عادة |

**CSMA/CD:** طريقة الوصول في Ethernet نصف الازدواج، واسمها **الوصول المتعدد بتحسس الحامل مع اكتشاف التصادم (Carrier Sense Multiple Access with Collision Detection)**:

1. **تحسس الحامل:** يستمع الجهاز إلى الوسط، فإن كان مشغولاً ينتظر.
2. **الإرسال:** إن كان الوسط هادئاً يبدأ الإرسال، ويستمر في الاستماع أثناءه.
3. **اكتشاف التصادم:** إن لاحظ تداخلاً يتوقف عن إرسال البيانات ويرسل **إشارة تشويش (Jam signal)** طولها 32 بتاً ليتأكد أن كل الأجهزة لاحظت التصادم.
4. **التراجع (Backoff):** ينتظر كل جهاز عدداً عشوائياً من **فترات الشق (Slot times)** بين 0 و2^k − 1، حيث k هو عدد التصادمات المتتالية لهذا الـ Frame حتى حد أقصى 10، وهذا يسمى **التراجع الأسي الثنائي (Binary exponential backoff)**. بعد 16 محاولة فاشلة يُتخلى عن الـ Frame.

**فترة الشق والـ Frame الأدنى:** فترة الشق في Ethernet بسرعة 10 و100 ميغابت تساوي **512 بت**، أي **64 بايتاً**، وهي أطول مدة يمكن أن يستغرقها اكتشاف التصادم في شبكة بالحجم المسموح. لذلك فإن أقل Frame هو 64 بايتاً: حتى لا ينتهي الجهاز من الإرسال قبل أن يعرف بالتصادم. فأي تصادم بعد أول 64 بايتاً يسمى **تصادماً متأخراً (Late collision)**، ولا يجب أن يحدث في شبكة سليمة، وأشهر أسبابه اليوم **عدم تطابق الازدواج**: طرف كامل يرسل متى شاء وطرف نصفي يظن ذلك تصادماً.

**Token Ring (IEEE 802.5):** تقنية IBM بسرعة 4 ثم 16 ميغابت. لا تصادمات فيها: يدور **رمز (Token)** صغير على Loop منطقية، ولا يرسل إلا الجهاز الذي يحمل الرمز، فالأداء **حتمي (Deterministic)** يمكن التنبؤ به. فيزيائياً كانت الأجهزة تتصل بنجمة عبر وحدة **MAU/MSAU**، بينما تمر الإشارة منطقياً في Loop.

**FDDI (Fiber Distributed Data Interface):** معيار من ANSI بسرعة 100 ميغابت على **الألياف الضوئية** بتمرير الرمز أيضاً، لكن بـ **حلقتين متعاكستي الاتجاه (Dual counter-rotating rings)**: Loop أساسية تعمل وLoop ثانوية احتياطية. إن انقطع موضع في الـ Loop يلتف الجهازان المجاوران للعطل (Wrap) فتتكون Loop واحدة مغلقة. استُخدم عموداً فقرياً للحرم والمدن قبل أن تتفوق عليه Fast Ethernet وGigabit Ethernet بالسعر والسرعة.

**الأثر الباقي:** في كل Cisco Switch توجد الـ VLANs الافتراضية `1002 fddi-default` و`1003 token-ring-default` و`1004 fddinet-default` و`1005 trnet-default` ولا يمكن حذفها، وهي بقايا تلك التقنيات وسبب توقف المدى العادي عند 1005.

#### مثال عملي

**عدّ المجالات:** الـ Port الداخلي في Router R1 متصل بالـ Switch SW1. على SW1 أربعة حواسيب مباشرة، وموزع HUB1 عليه ثلاثة حواسيب، وكل الـ Ports في VLAN واحدة. كم Collision Domain وكم مجال Broadcast؟

| الـ Link | الـ Collision Domains |
|---|---|
| R1 – SW1 | 1 |
| أربعة حواسيب على SW1 | 4 |
| SW1 – HUB1 مع حواسيبه الثلاثة | 1 (كل ما على الموزع مجال واحد) |
| **المجموع** | **6** |

والـ Broadcast Domain **واحد** (VLAN واحدة وPort واحد على الـ Router). ولو وزعنا الـ Ports في SW1 على اثنتين من الـ VLANs ووجهنا بينهما على R1 لأصبح عدد الـ Broadcast Domains اثنين، والـ Collision Domains كما هي.

**حساب التراجع:** على Ethernet بسرعة 10 ميغابت، فترة الشق = 512 بت ÷ 10,000,000 بت/ث = **51.2 ميكروثانية**، وعلى 100 ميغابت = **5.12 ميكروثانية**. بعد التصادم الثالث المتتالي لـ Frame ما يختار الجهاز رقماً عشوائياً من 0 إلى 2^3 − 1 = 7 فترات، أي ينتظر حتى 7 × 51.2 = **358.4 ميكروثانية** على 10 ميغابت. ومن التصادم العاشر فصاعداً يبقى المدى ثابتاً من 0 إلى 1023 فترة.

**أثره في عدادات اليوم** (مخرجات تمثيلية من Port عُطّل فيه التفاوض وضُبط على نصف الازدواج بينما الطرف الآخر كامل):

```text
SW1# show interfaces FastEthernet0/5 | include duplex|collision|runts
  Half-duplex, 100Mb/s, media type is 10/100BaseTX
     0 runts, 0 giants, 0 throttles
     0 output errors, 3412 collisions, 2 interface resets
     0 babbles, 418 late collision, 0 deferred
```

ارتفاع `late collision` على الطرف النصفي علامة عدم تطابق الازدواج (أما الطرف الكامل فتظهر عليه عادة أخطاء CRC وFrames قصيرة (runts))، والعلاج ضبط الطرفين على التفاوض التلقائي أو على القيمة نفسها.

#### الأخطاء الشائعة

- **القول إن الموزع جهاز طبقة ثانية**؛ هو طبقة أولى لا يقرأ العناوين.
- **القول إن الـ Switch يفصل الـ Broadcast Domains**؛ يفصل الـ Collision Domains، والـ Broadcast يُفصل بالـ VLAN والـ Router.
- **عدّ كل Port في الموزع Collision Domain**؛ الموزع كله مجال واحد مع الـ Port المقابل له في الـ Switch.
- **ظن أن CSMA/CD يعمل على الـ Links كاملة الازدواج**؛ يُعطّل فيها لأن الإرسال والاستقبال على أزواج منفصلة.
- **الخلط بين التصادم العادي والمتأخر**؛ العادي طبيعي على الوسط المشترك، والمتأخر علامة عطل.
- **محاولة حذف VLAN 1002–1005** في المختبر؛ هي محمية.

#### استكشاف الأعطال

- **عداد `collisions` على Port كامل الازدواج** يجب أن يكون صفراً؛ إن ارتفع فراجع إعداد الازدواج على الطرفين بـ `show interfaces status`.
- **`late collision` يرتفع** على الطرف النصفي في عدم تطابق الازدواج، أو مع Cable يتجاوز الطول المسموح في شبكة نصف ازدواج.
- **`runts` (Frames أقصر من 64 بايتاً)** بقايا تصادمات قُطعت فيها الـ Frames، وتظهر في عدم تطابق الازدواج على الطرف كامل الازدواج مع أخطاء CRC.
- **جهاز قديم لا يعمل إلا نصف ازدواج** (طابعة أو جهاز صناعي): لا تجبر الـ Port على الكامل، ودع التفاوض أو اضبط الطرفين نصفاً، وتقبّل التصادمات العادية.
- **أداء سيئ في شبكة فيها موزع مخفي** (مثل موزع صغير تحت مكتب): ستجد أكثر من عنوان MAC على Port واحد في `show mac address-table interface`، وPort بنصف ازدواج.

#### نقاط مهمة للامتحان

هذه النقاط مفيدة **للمقابلات وللأسس** التي يبني عليها الموضوعان 1.3.b و1.4 في الامتحان الحالي:

- المكرر والموزع طبقة أولى: Collision Domain واحد ومجال Broadcast واحد ونصف ازدواج.
- الـ Bridge والـ Switch طبقة ثانية: Collision Domain لكل Port، ومجال Broadcast لكل VLAN، والـ Router يفصل الـ Broadcast.
- CSMA/CD: تحسس ثم إرسال ثم Jam بـ 32 بتاً ثم تراجع أسي حتى 2^10 − 1 فترة، والتخلي بعد 16 محاولة.
- فترة الشق 512 بت = 64 بايتاً هي أقل Frame، والتصادم بعدها متأخر ويدل غالباً على عدم تطابق الازدواج.
- تعتمد Token Ring (802.5، حتى 16 ميغابت) وFDDI (100 ميغابت، ألياف، حلقتان متعاكستان) على تمرير الرمز، وبقاياهما VLAN 1002–1005.

#### أسئلة مراجعة

1. لدينا Switch عليه ثلاثة موزعات، على كل منها خمسة حواسيب، وكل الـ Ports في الـ Switch ضمن VLAN واحدة. كم Collision Domain وكم مجال Broadcast؟
   <details><summary>الإجابة</summary>ثلاثة Collision Domains (موزع واحد مع منفذه على الـ Switch لكل مجال) ومجال Broadcast واحد.</details>
2. لماذا يجب ألا يقل Ethernet Frame عن 64 بايتاً؟
   <details><summary>الإجابة</summary>لأن الجهاز يكتشف التصادم أثناء الإرسال فقط، وأطول زمن لوصول خبر التصادم في الشبكة المسموحة يعادل فترة الشق (512 بت = 64 بايتاً). لو أُرسل Frame أقصر لانتهى الإرسال قبل معرفة التصادم ولما أعيد الـ Frame.</details>
3. بعد التصادم الثاني المتتالي لـ Frame على Ethernet بعشرة ميغابت، ما أقصى زمن انتظار عشوائي؟
   <details><summary>الإجابة</summary>المدى من 0 إلى 2^2 − 1 = 3 فترات، فالأقصى 3 × 51.2 = 153.6 ميكروثانية.</details>
4. ما الفرق الجوهري بين الـ Shared Ethernet وToken Ring في التعامل مع الوسط؟
   <details><summary>الإجابة</summary>الـ Shared Ethernet تنافسية: يرسل من يجد الوسط هادئاً وقد تقع تصادمات تعالج بالتراجع العشوائي. Token Ring حتمية: لا يرسل إلا حامل الرمز فلا تصادمات ويمكن التنبؤ بزمن الانتظار.</details>
5. يظهر على Port في Switch عداد `late collision` يزداد. ما أرجح سبب، وعلى أي طرف يظهر العداد؟
   <details><summary>الإجابة</summary>عدم تطابق الازدواج: طرف كامل وآخر نصفي. يظهر العداد على الطرف النصفي لأنه وحده يطبق CSMA/CD ويرى إرسال الطرف الآخر أثناء إرساله بعد أول 64 بايتاً.</details>
6. كيف يتعامل FDDI مع انقطاع الألياف في موضع واحد من الـ Loop؟
   <details><summary>الإجابة</summary>يلتف الجهازان المجاوران للعطل (Wrap) فيصلان الـ Loop الأساسية بالثانوية، فتتكون Loop واحدة مغلقة ويستمر العمل.</details>

#### اللابات وبنك الأسئلة

لا يوجد بنك أسئلة لموضوعات المناهج السابقة. الأقرب للتطبيق:

- [Lab 03-02: Interface tuning and storm control](../../../ccna/03-ethernet-and-switching/labs/ccna-lab-03-02-interface-tuning-storm-control/README.md) — ضبط السرعة والازدواج وقراءة العدادات.
- [Lab 03-01: MAC learning and port security](../../../ccna/03-ethernet-and-switching/labs/ccna-lab-03-01-mac-learning-port-security/README.md) — تعلم العناوين كما في التجسير الشفاف.
- [Lab 01-06: Three-tier, WAN, NGFW, IPS and media](../../../ccna/01-network-fundamentals/labs/ccna-lab-01-06-three-tier-wan-ngfw-ips-media/README.md) — الوسائط الفيزيائية.
- [وحدة Ethernet والتبديل النظرية](../../../ccna/03-ethernet-and-switching/README.md).
- الأقسام الحالية في هذا الكتاب: [1.3.a](01-network-fundamentals.md#topic-1.3.a) و[1.3.b](01-network-fundamentals.md#topic-1.3.b) و[1.4](01-network-fundamentals.md#topic-1.4).
