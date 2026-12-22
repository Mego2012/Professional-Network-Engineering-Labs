## موضوعات من المناهج السابقة: الشبكات الواسعة وإدارة الأجهزة (Legacy topics: WAN and device management)

يجمع هذا الجزء موضوعات كانت مقررة في مناهج CCNA السابقة، ثم حُذفت من الامتحان الحالي **200-301 v1.1**؛ فهي **ليست من أهداف الامتحان الحالي** ولن تُسأل عنها فيه مباشرة. حين حلّ امتحان 200-301 في 24 فبراير 2020 محل امتحان CCNA Routing and Switching بإصداره الثالث (200-125، ومعه الامتحانان المنفصلان ICND1 100-105 وICND2 200-105)، أعادت Cisco ترتيب المنهج: خرجت الـ Links التسلسلية (Serial) وبروتوكولا HDLC وPPP وPPPoE وGRE وIP SLA وإدارة الـ Licenses وصيانة صور IOS واستعادة كلمات المرور والـ Controller APIC-EM، بعد أن كان Frame Relay قد خرج قبل ذلك مع نهاية الامتحان 200-120. لكن هذه الموضوعات تستحق الدراسة لثلاثة أسباب: أولاً، أسئلة المقابلات الوظيفية لا تزال تدور حولها كثيراً (ما الفرق بين PAP وCHAP؟ كيف تستعيد كلمة مرور Router؟ لماذا تكون قيمة MTU في الـ GRE Tunnel هي 1476؟). ثانياً، شبكات حقيقية كثيرة تعمل بها حتى اليوم: PPPoE Links في خطوط DSL والألياف المنزلية والتجارية، وGRE Tunnels فوق IPsec بين الفروع، وIP SLA في كل Router طرفي له مزودان للإنترنت. ثالثاً، كثير منها انتقل إلى مستوى أعلى: GRE وIPsec وIP SLA في امتحان **ENCOR 350-401**، وDMVPN وتتبع الكائنات واستكشاف أعطال البنية التحتية في امتحان **ENARSI 300-410**. أما ما استُبدل فعلاً، فقد حلت Ethernet وMPLS وخدمات Metro Ethernet والإنترنت العريض والشبكات المعرّفة بالبرمجيات SD-WAN محل Frame Relay وISDN وATM، وحلت **DNA Center** (التي صار اسمها **Catalyst Center**) محل APIC-EM، وحل الـ License الذكي (Smart Licensing) محل الـ License بمفاتيح PAK. اقرأ كل قسم هنا على أنه خلفية مهنية وجسر نحو شهادات CCNP، لا مادة امتحانية لامتحان 200-301.

<a id="legacy-serial-hdlc-ppp"></a>
### L3.1 — الروابط التسلسلية وبروتوكولا HDLC وPPP مع المصادقة PAP وCHAP (Serial WAN links, HDLC and PPP with PAP/CHAP)

#### الشرح

> **من المنهج السابق:** كان ضبط PPP والتحقق منه واستكشاف أعطاله، مع المصادقة بـ PAP وCHAP، من أهداف ICND2 200-105 وCCNA 200-125؛ وفي 200-301 لم يبقَ منه إلا وصف عام للـ WAN Links وللـ Links من نوع نقطة إلى نقطة في الموضوعين 1.2.d و1.3.b.

**الـ Serial link** هو خط مؤجر (Leased line) نقطة إلى نقطة بين موقعين، مثل T1 بسرعة 1.544 Mbps أو E1 بسرعة 2.048 Mbps، تؤجره شركة الاتصالات. في المختبر يوصل اثنان من الـ Routers مباشرة بـ Cable تسلسلي متقاطع (Back-to-back)، وأحد طرفي الـ Cable هو **DCE (Data Circuit-terminating Equipment)** والآخر **DTE (Data Terminal Equipment)**. في الشبكة الحقيقية يكون الـ DCE هو جهاز **CSU/DSU** أو جهاز المزود، وهو الذي يولّد **إشارة التوقيت (Clocking)** التي تحدد سرعة الخط، والـ Router هو DTE. في المختبر يجب أن يولّد الـ Router الموصول بطرف DCE من الـ Cable التوقيت بنفسه بالأمر `clock rate 64000` مثلاً، وإلا بقي الـ Link معطلاً على مستوى البروتوكول. ويعرض الأمر `show controllers serial` نوع طرف الـ Cable الموصول (DCE أو DTE) وسرعة التوقيت.

**بروتوكول HDLC (High-Level Data Link Control):** بروتوكول طبقة ربط بيانات معياري من ISO، لكن الـ Frame المعياري ليس فيه حقل يحدد بروتوكول الطبقة الثالثة المحمول. لذلك أضافت Cisco حقل **النوع (Type)** فصار **Cisco HDLC** نسخة خاصة لا تتوافق بالضرورة مع أجهزة مصنعين آخرين. وهو **الـ Encapsulation الافتراضي** على الـ Serial Interfaces في أجهزة Cisco، فلا يحتاج إلى أي ضبط، ولا يقدم مصادقة ولا تفاوضاً، ويرسل رسائل Keepalive كل 10 ثوانٍ افتراضياً.

**بروتوكول PPP (Point-to-Point Protocol):** معيار مفتوح (RFC 1661) يعمل بين أجهزة كل المصنعين، ويتكون من ثلاثة أجزاء:

- **Frame شبيه بـ HDLC Frame** فيه حقل بروتوكول (Protocol) يحدد ما يحمله الـ Frame.
- **بروتوكول التحكم في الـ Link LCP (Link Control Protocol):** يفتح الـ Link ويتفاوض على خصائصه: حجم الوحدة القصوى المستقبلة (MRU)، ونوع المصادقة، وضغط البيانات، واكتشاف الـ Loops بـ Magic number، ومراقبة جودة الـ Link، ودمج الـ Links (Multilink). وإذا اختلف الطرفان على خيار إلزامي يبقى LCP غير مفتوح.
- **بروتوكولات التحكم في الشبكة NCP (Network Control Protocols):** واحد لكل بروتوكول طبقة ثالثة، مثل **IPCP** لـ IPv4 و**IPv6CP** لـ IPv6 و**CDPCP** لرسائل CDP. يتفاوض IPCP مثلاً على العناوين، ويمكنه أن يعطي الطرف الآخر عنوانه.

تمر الـ PPP Session بالمراحل التالية: إنشاء الـ Link عبر LCP، ثم المصادقة (اختيارية)، ثم تفاوض NCP، ثم نقل البيانات. ومن الآثار الجانبية المعروفة أن PPP يضيف في الـ Routing Table **مساراً Host /32 متصلاً** لعنوان الطرف الآخر (ميزة `peer neighbor-route` المفعلة افتراضياً)، لذلك يعمل الاتصال أحياناً حتى لو كان الطرفان في اثنين مختلفين من الـ Subnets.

**المصادقة في PPP:**

- **PAP (Password Authentication Protocol):** Handshake ثنائية؛ الطرف الذي يُطلب منه المصادقة يرسل اسم المستخدم وكلمة المرور **نصاً واضحاً (Clear text)** مرة واحدة عند فتح الـ Link. ضعيف لأن أي التقاط للحركة يكشف كلمة المرور.
- **CHAP (Challenge Handshake Authentication Protocol):** Handshake ثلاثية؛ الطرف المُصادِق يرسل **تحدياً (Challenge)** فيه رقم تعريف وقيمة عشوائية واسم جهازه، فيحسب الطرف الآخر بصمة **MD5** من رقم التعريف وكلمة المرور المشتركة والقيمة العشوائية ويرسلها في **رد (Response)**، فيقارنها المُصادِق ببصمته ويرسل **نجاحاً (Success)** أو **فشلاً (Failure)**. كلمة المرور لا تعبر الـ Link أبداً، ويمكن تكرار التحدي دورياً أثناء الـ Session. في Cisco IOS يبحث كل Router في قاعدة المستخدمين المحلية عن **الـ Hostname للطرف الآخر**، ويجب أن تكون كلمة المرور متطابقة على الطرفين. ويمكن إرسال اسم غير الـ Hostname بالأمر `ppp chap hostname` تحت الـ Interface، وعندها يجب أن يعرّف الطرف الآخر ذلك الاسم في `username`.

#### مثال عملي

R1 موصول بطرف DCE من الـ Cable، وR2 بطرف DTE. نضبط PPP مع CHAP:

```text
R1(config)# username R2 password CHANGE_ME_LAB_ONLY
R1(config)# interface Serial0/0/0
R1(config-if)# ip address 10.0.12.1 255.255.255.252
R1(config-if)# clock rate 64000
R1(config-if)# encapsulation ppp
R1(config-if)# ppp authentication chap
R1(config-if)# no shutdown

R2(config)# username R1 password CHANGE_ME_LAB_ONLY
R2(config)# interface Serial0/0/0
R2(config-if)# ip address 10.0.12.2 255.255.255.252
R2(config-if)# encapsulation ppp
R2(config-if)# ppp authentication chap
R2(config-if)# no shutdown
```

لو أردنا PAP بدلاً من CHAP، فعلى كل طرف يُطلب منه المصادقة أن يرسل بياناته بالأمر `ppp pap sent-username R1 password CHANGE_ME_LAB_ONLY` تحت الـ Interface، مع `ppp authentication pap`. ويمكن كتابة `ppp authentication chap pap` لتجربة CHAP أولاً ثم PAP إذا رفضه الطرف الآخر.

التحقق (مخرجات تمثيلية):

```text
R1# show controllers serial 0/0/0
Interface Serial0/0/0
Hardware is GT96K
DCE V.35, clock rate 64000

R1# show interfaces serial 0/0/0
Serial0/0/0 is up, line protocol is up
  Hardware is GT96K Serial
  Internet address is 10.0.12.1/30
  MTU 1500 bytes, BW 1544 Kbit/sec, DLY 20000 usec,
  Encapsulation PPP, LCP Open
  Open: IPCP, CDPCP, crc 16, loopback not set
  Keepalive set (10 sec)

R1# show ip route | include 10.0.12
C        10.0.12.0/30 is directly connected, Serial0/0/0
C        10.0.12.2/32 is directly connected, Serial0/0/0
L        10.0.12.1/32 is directly connected, Serial0/0/0
```

مخرجات `show controllers` هنا مختصرة إلى أسطرها الأولى، ونص سطر الـ Hardware (GT96K) يختلف حسب المنصة. لاحظ «LCP Open» ثم قائمة بروتوكولات NCP المفتوحة، ومسار الـ Host `10.0.12.2/32` الذي أضافه PPP. والنطاق الترددي الافتراضي للـ Interface التسلسلية 1544 Kbit/sec مهما كانت سرعة التوقيت الفعلية، لأنه قيمة إدارية تستخدمها الـ Routing Protocols، لا قياس للسرعة.

| الخاصية | Cisco HDLC | PPP |
|---|---|---|
| المعيار | خاص بـ Cisco (معدّل عن ISO) | مفتوح، RFC 1661 |
| الافتراضي على الـ Serial Interfaces في Cisco | نعم | لا، يُضبط بـ `encapsulation ppp` |
| المصادقة | لا | PAP أو CHAP (وغيرهما) |
| التفاوض على الخيارات | لا | نعم، عبر LCP وNCP |
| دمج الـ Links | لا | نعم (MLPPP) |
| العمل فوق Ethernet | لا | نعم (PPPoE) |

| المقارنة | PAP | CHAP |
|---|---|---|
| الـ Handshake | ثنائية | ثلاثية |
| كلمة المرور على الـ Link | نص واضح | لا تُرسل؛ تُرسل بصمة MD5 |
| من يبدأ | الطرف الذي يُطلب منه المصادقة | الطرف المُصادِق بإرسال التحدي |
| التكرار أثناء الـ Session | لا | ممكن دورياً |

#### الأخطاء الشائعة

- **نسيان `clock rate` على طرف DCE** في المختبر، فتبقى الـ Interface `up/down`.
- **اختلاف الـ Encapsulation:** HDLC على طرف وPPP على الآخر؛ النتيجة `up/down` دائماً.
- **كتابة اسم المستخدم خطأ في CHAP:** الاسم في `username` يجب أن يطابق **الـ Hostname للطرف الآخر** حرفياً، مع مراعاة حالة الأحرف، لا اسم الـ Router نفسه.
- **اختلاف كلمة المرور** بين الطرفين، فيفشل CHAP وتظهر الـ Interface `up/down` وتتكرر محاولات LCP.
- **ضبط `ppp authentication pap` دون `ppp pap sent-username`** على الطرف الآخر، فلا يرسل الطرف الآخر اسماً وكلمة مرور مطابقين وتفشل المصادقة.
- **الظن أن `bandwidth` يغير السرعة الفعلية**؛ السرعة يحددها التوقيت من DCE.

#### استكشاف الأعطال

1. `show ip interface brief`: الحالة `up/down` على Link تسلسلي تعني غالباً مشكلة طبقة ثانية: توقيت أو Encapsulation أو مصادقة أو Keepalive.
2. `show controllers serial <if>`: هل الـ Cable موصول؟ هل هذا الطرف DCE؟ هل يوجد `clock rate`؟
3. `show interfaces serial <if>`: سطر «Encapsulation» على الطرفين، وحالة LCP (Open أو Listen أو REQsent)، وبروتوكولات NCP المفتوحة.
4. `debug ppp negotiation` لمتابعة رسائل LCP (`CONFREQ` و`CONFACK` و`CONFNAK` و`CONFREJ`) واكتشاف الخيار المرفوض.
5. `debug ppp authentication` لرؤية تبادل CHAP؛ رسالة مثل «Failed» أو «MD/DES compare failed» تعني اختلاف كلمة المرور أو اسم المستخدم. أوقف التتبع بعدها بالأمر `undebug all`.

#### نقاط مهمة للامتحان

هذه نقاط للمقابلات الوظيفية ولامتحاني ENCOR وENARSI، لا لامتحان 200-301:

- طرف DCE يولّد التوقيت (`clock rate`)، والـ Router في الشبكة الحقيقية هو DTE.
- Cisco HDLC هو الافتراضي على الـ Interfaces التسلسلية وهو خاص بـ Cisco؛ PPP معيار مفتوح.
- LCP يفتح الـ Link ويتفاوض على المصادقة وMRU والدمج؛ NCP (مثل IPCP وIPv6CP) لكل بروتوكول طبقة ثالثة.
- PAP Handshake ثنائية بنص واضح؛ CHAP Handshake ثلاثية ببصمة MD5 ولا يرسل كلمة المرور.
- اسم المستخدم في CHAP هو الـ Hostname للطرف الآخر، وكلمة المرور متطابقة على الطرفين.
- عدم تطابق الـ Encapsulation أو فشل المصادقة يعطي `up/down`.

#### أسئلة مراجعة

1. لماذا يبقى Link تسلسلي بين اثنين من الـ Routers في المختبر `up/down` رغم تطابق الـ Encapsulation والعناوين؟
   <details><summary>الإجابة</summary>غالباً لأن الـ Router الموصول بطرف DCE من الـ Cable لم يُضبط عليه `clock rate`، فلا يوجد توقيت للخط.</details>
2. ما الفرق في الوظيفة بين LCP وNCP؟
   <details><summary>الإجابة</summary>LCP يفتح الـ Link نفسه ويتفاوض على خصائصه العامة كالمصادقة وMRU والدمج، وNCP يجهز بروتوكول طبقة ثالثة محدداً للعمل فوق الـ Link، مثل IPCP لـ IPv4.</details>
3. على R1 كُتب `username R1 password ...` وعلى R2 كُتب `username R2 password ...` مع CHAP. ما الخطأ؟
   <details><summary>الإجابة</summary>كل Router يجب أن يعرّف الـ Hostname للطرف الآخر: على R1 `username R2` وعلى R2 `username R1`.</details>
4. لماذا يُعد CHAP أكثر أماناً من PAP؟
   <details><summary>الإجابة</summary>لأن CHAP لا يرسل كلمة المرور، بل بصمة MD5 محسوبة من التحدي العشوائي وكلمة المرور ورقم التعريف، ويمكن تكرار التحدي أثناء الـ Session، بينما يرسل PAP كلمة المرور نصاً واضحاً.</details>
5. يظهر في الـ Routing Table مسار `/32` متصل لعنوان الطرف الآخر على PPP Link. من أين جاء؟
   <details><summary>الإجابة</summary>أضافه PPP بعد تفاوض IPCP، بميزة `peer neighbor-route` المفعلة افتراضياً.</details>
6. أي أمرين تستخدم لمعرفة سبب فشل مصادقة PPP؟
   <details><summary>الإجابة</summary>`debug ppp authentication` لرؤية تبادل PAP أو CHAP، و`debug ppp negotiation` لرؤية تفاوض LCP، مع `show interfaces` لمعرفة حالة LCP.</details>

#### اللابات وبنك الأسئلة

لا يوجد بنك أسئلة لهذه الموضوعات القديمة. للربط بالمنهج الحالي ومواد المستودع:

- [القسم 1.2.d: الـ WANs](01-network-fundamentals.md#topic-1.2.d) في هذا الكتاب.
- [القسم 1.3.b: Ethernet ذو الوسط المشترك ونقطة إلى نقطة](01-network-fundamentals.md#topic-1.3.b).
- [وحدة CCNA 02: نموذجا OSI وTCP/IP](../../../ccna/02-osi-and-tcpip-models/README.md) لطبقة ربط البيانات والـ Encapsulation.
- [وحدة CCNA 20: أساسيات الـ Router](../../../ccna/20-router-fundamentals/README.md) لأوامر الـ Interfaces والتحقق.

<a id="legacy-mlppp"></a>
### L3.2 — دمج روابط PPP (Multilink PPP, MLPPP)

#### الشرح

> **من المنهج السابق:** أُضيف MLPPP إلى أهداف ICND2 200-105 وCCNA 200-125 (ضبط PPP متعدد الـ Links والتحقق منه)، وخرج مع 200-301. فكرة تجميع الـ Links بقيت في المنهج الحالي عبر EtherChannel وLACP في الموضوع 2.4.

حين لا يكفي خط T1 واحد (1.544 Mbps) بين موقعين، يستأجر المكتب خطاً ثانياً أو ثالثاً. لكن الـ IP Links المستقلة المتوازية لها مشكلات: فلكل Link منها Subnet مستقل، والـ Load Balancing بينها يعتمد على الـ Routing Table وعلى تبديل CEF الذي يوزع **لكل وجهة** افتراضياً، فقد تتكدس محادثة كبيرة على Link واحد ويبقى الآخر فارغاً. **PPP متعدد الـ Links (Multilink PPP, MLPPP)** المعرّف في RFC 1990 يحل ذلك: يدمج عدة PPP Links فعلية في **Bundle** منطقية واحدة، لها عنوان IP واحد وInterface منطقية واحدة، وتظهر للـ Routing Protocols كأنها Link واحد نطاقه الترددي مجموع نطاقات الأعضاء.

**كيف يعمل:**

- أثناء تفاوض LCP يعلن كل طرف دعمه للدمج بخيار **MRRU (Maximum Received Reconstructed Unit)**، وهو أكبر Packet يستطيع إعادة تجميعها، ويرسل **معرّف الطرف (Endpoint Discriminator)** حتى يعرف الطرف الآخر أن هذه الـ Links كلها تأتي من الجهاز نفسه فتنضم إلى Bundle واحدة.
- عند الإرسال تُقسم كل IP Packet كبيرة إلى **أجزاء (Fragments)**، وتُرسل الأجزاء على الـ Links الأعضاء بالتوازي. كل جزء يحمل **MLPPP Header** فيه **رقم تسلسلي (Sequence number)** وبتان: B لبداية الـ Packet وE لنهايتها. ويوجد شكلان للـ Header: طويل برقم تسلسلي من 24 بتاً (الافتراضي) وقصير من 12 بتاً.
- الطرف المستقبل يعيد ترتيب الأجزاء حسب الرقم التسلسلي ويجمعها في الـ Packet الأصلية. لذلك لا تصل الـ Packets بترتيب مقلوب، وتنتفع محادثة واحدة بكل الـ Links معاً، بخلاف التوزيع لكل وجهة.
- عند سقوط Link عضو تستمر الـ Bundle بالـ Links الباقية بنطاق أقل، دون تغيير في الـ Routing Table ودون إعادة تقارب.

**التقسيم والتداخل (LFI, Link Fragmentation and Interleaving):** على الـ Links البطيئة، قد تؤخر Packet كبيرة تحمل بيانات Packet صغيرة تحمل صوتاً خلفها. يسمح MLPPP بتقسيم الـ Packets الكبيرة إلى أجزاء صغيرة وإدخال الـ Packets الصوتية بينها، بالأمرين `ppp multilink fragment delay` و`ppp multilink interleave`. هذه الفكرة كانت جزءاً من مواد الـ QoS القديمة على الـ WAN Links البطيئة.

**الـ Interface المنطقية:** في Cisco IOS تُنشأ Interface `interface Multilink<n>` يوضع عليها عنوان IP وكل إعدادات الطبقة الثالثة، والـ Interfaces التسلسلية الأعضاء لا تحمل عنوان IP، بل تُضبط بالـ Encapsulation PPP وتُربط بالمجموعة نفسها. المصادقة (PAP أو CHAP) تُضبط على الـ Interfaces الأعضاء لأنها هي التي تتفاوض في LCP، ويمكن وضعها أيضاً على الـ Multilink Interface حسب الإصدار؛ الأوضح في المختبر وضعها على الأعضاء.

#### مثال عملي

اثنان من الـ Serial Links بين R1 وR2 يُدمجان في `Multilink1`. نعرض R1، وR2 مماثل بالعنوان `10.0.12.2`:

```text
R1(config)# interface Multilink1
R1(config-if)# ip address 10.0.12.1 255.255.255.252
R1(config-if)# ppp multilink
R1(config-if)# ppp multilink group 1
R1(config-if)# exit
R1(config)# interface range Serial0/0/0 - 1
R1(config-if-range)# no ip address
R1(config-if-range)# encapsulation ppp
R1(config-if-range)# ppp multilink
R1(config-if-range)# ppp multilink group 1
R1(config-if-range)# no shutdown
```

التحقق (مخرجات تمثيلية):

```text
R1# show ppp multilink

Multilink1
  Bundle name: R2
  Remote Endpoint Discriminator: [1] R2
  Local Endpoint Discriminator: [1] R1
  Bundle up for 00:04:51, total bandwidth 3088, load 1/255
  Receive buffer limit 24000 bytes, frag timeout 1000 ms
    0/0 fragments/bytes in reassembly list
    0 lost fragments, 0 reordered
    0/0 discarded fragments/bytes, 0 lost received
  Member links: 2 active, 0 inactive (max 255, min not set)
    Se0/0/0, since 00:04:51
    Se0/0/1, since 00:04:49

R1# show interfaces Multilink1 | include BW|Encapsulation|Open
  MTU 1500 bytes, BW 3088 Kbit/sec, DLY 20000 usec,
  Encapsulation PPP, LCP Open, multilink Open
  Open: IPCP, CDPCP, loopback not set
```

الحساب: نطاق كل Interface تسلسلية افتراضياً 1544 Kbit/sec، فمجموع العضوين 2 × 1544 = 3088 Kbit/sec، وهي القيمة التي تراها الـ Routing Protocols على `Multilink1`. ولو سقط `Serial0/0/1` لانخفض النطاق إلى 1544 مع بقاء الـ Interface `up/up` والعنوان نفسه.

| المقارنة | IP Links متوازية | MLPPP | EtherChannel (المنهج الحالي) |
|---|---|---|---|
| الطبقة | ثالثة (مسارات متساوية الكلفة) | ثانية فوق PPP | ثانية أو ثالثة فوق Ethernet |
| عدد عناوين IP | واحد لكل Link | واحد للـ Bundle | واحد للقناة المنطقية |
| الـ Load Balancing | لكل وجهة غالباً (CEF) | تقسيم كل Packet إلى أجزاء على كل الأعضاء | لكل تدفق حسب خوارزمية Hash |
| ترتيب الـ Packets | محفوظ لكل وجهة | محفوظ بالأرقام التسلسلية | محفوظ لكل تدفق |
| بروتوكول التفاوض | لا يوجد | LCP (MRRU وEndpoint Discriminator) | LACP أو PAgP |

#### الأخطاء الشائعة

- **وضع عنوان IP على الـ Interfaces الأعضاء** بدل الـ Multilink Interface، فتعمل الـ Links مستقلة ولا تُبنى الـ Bundle.
- **اختلاف رقم المجموعة** بين العضو والـ Interface المنطقية، فيبقى العضو خارج الـ Bundle.
- **نسيان `encapsulation ppp`** على عضو؛ يبقى بـ HDLC Encapsulation الافتراضي ولا يدخل الـ Bundle.
- **اختلاف المصادقة أو كلمة المرور** على أحد الأعضاء فقط؛ تعمل الـ Bundle بعضو واحد بنصف النطاق دون أن يلاحظ أحد.
- **توقع زيادة سرعة محادثة واحدة مع IP Links متوازية**؛ هذا ما يحققه MLPPP لا التوزيع لكل وجهة.

#### استكشاف الأعطال

1. `show ppp multilink`: عدد الأعضاء النشطين وغير النشطين، واسم الـ Bundle (اسم الطرف الآخر بعد المصادقة)، وعدادات الأجزاء المفقودة والمعاد ترتيبها.
2. `show interfaces Multilink1`: سطر `LCP Open, multilink Open` والنطاق الترددي المجموع.
3. `show interfaces serial <if>` لكل عضو: الـ Encapsulation PPP وحالة LCP؛ العضو الذي LCP عنده مغلق لن ينضم.
4. `debug ppp negotiation`: ابحث عن خيار MRRU وEndpoint Discriminator في رسائل `CONFREQ`؛ رفض MRRU يعني أن الطرف الآخر لم يُضبط عليه الدمج.
5. عدادات «lost fragments» المتزايدة تدل على أخطاء على أحد الأعضاء؛ افحص أخطاء CRC على كل Interface تسلسلية.

#### نقاط مهمة للامتحان

هذه نقاط للمقابلات ولمن يعمل على WAN Links قديمة، ولا تُسأل في 200-301:

- MLPPP معرّف في RFC 1990، ويدمج عدة PPP Links في Interface منطقية `Multilink` بعنوان IP واحد.
- عنوان IP على الـ Multilink Interface فقط؛ الأعضاء بلا عنوان، بـ PPP Encapsulation، ومربوطة بـ `ppp multilink group`.
- الخيار MRRU في LCP يعلن دعم الدمج، وEndpoint Discriminator يربط الـ Links بالجهاز نفسه.
- MLPPP Header فيه رقم تسلسلي وبتا B/E لإعادة تجميع الأجزاء بالترتيب.
- النطاق الترددي للـ Bundle مجموع الأعضاء؛ مثال: 2 × 1544 = 3088 Kbit/sec.
- LFI يقسم الـ Packets الكبيرة ويُدخل الصوت بينها على الـ Links البطيئة.

#### أسئلة مراجعة

1. ما الميزة الأساسية لـ MLPPP مقارنة بـ IP Links متوازية متساوية الكلفة؟
   <details><summary>الإجابة</summary>يظهر Link منطقياً واحداً بعنوان واحد، ويقسم كل Packet على كل الأعضاء مع حفظ الترتيب، فتنتفع حتى محادثة واحدة بكل النطاق، ولا يتغير الـ Routing Table عند سقوط عضو.</details>
2. أين يوضع عنوان IP في إعداد MLPPP؟
   <details><summary>الإجابة</summary>على Interface `Multilink<n>` المنطقية فقط، لا على الـ Interfaces التسلسلية الأعضاء.</details>
3. ما وظيفة الرقم التسلسلي في الـ MLPPP Header؟
   <details><summary>الإجابة</summary>يسمح للطرف المستقبل بإعادة ترتيب الأجزاء القادمة من Links مختلفة وتجميعها في الـ Packet الأصلية بالترتيب الصحيح.</details>
4. Bundle من ثلاثة E1 Links نطاق كل منها مضبوط على 2048 Kbit/sec. كم يكون نطاق الـ Multilink Interface؟
   <details><summary>الإجابة</summary>3 × 2048 = 6144 Kbit/sec.</details>
5. يظهر `show ppp multilink` عضواً واحداً نشطاً من اثنين. ما أول ما تفحصه في العضو الآخر؟
   <details><summary>الإجابة</summary>الـ Encapsulation (يجب أن يكون PPP)، ورقم المجموعة، وحالة LCP، ونجاح المصادقة عليه، بالأمرين `show interfaces serial` و`debug ppp negotiation`.</details>
6. ما الغرض من LFI؟
   <details><summary>الإجابة</summary>تقسيم الـ Packets الكبيرة التي تحمل البيانات إلى أجزاء صغيرة على الـ Links البطيئة وإدخال الـ Packets الصوتية بينها، حتى لا تنتظر الـ Packet الصوتية خلف Packet كبيرة فيزيد التأخير والتذبذب.</details>

#### اللابات وبنك الأسئلة

لا يوجد بنك أسئلة لهذا الموضوع القديم. الأقرب إليه في المنهج الحالي والمستودع:

- [القسم 2.4: EtherChannel مع LACP](02-network-access.md#topic-2.4) في هذا الكتاب، وهو البديل الحالي لفكرة دمج الـ Links.
- [Lab 08-02: EtherChannel بـ LACP](../../../ccna/08-stp-and-etherchannel/labs/ccna-lab-08-02-lacp-etherchannel/README.md) — المستوى المتوسط.
- [Lab 19-02: LLQ وCBWFQ على طرف WAN](../../../ccna/19-qos-fundamentals/labs/ccna-lab-19-02-llq-cbwfq-wan-edge/README.md) للـ QoS على الـ Links البطيئة.
- [القسم L3.1: الـ Links التسلسلية وPPP](#legacy-serial-hdlc-ppp) في هذا الجزء.

<a id="legacy-pppoe"></a>
### L3.3 — عميل PPPoE على الراوتر (PPPoE client configuration)

#### الشرح

> **من المنهج السابق:** كان «ضبط الـ Interfaces في الـ PPPoE Client والتحقق منها واستكشاف أعطالها بالمصادقة المحلية» من أهداف ICND2 200-105 وCCNA 200-125. في 200-301 بقي الحديث عن اتصال الفروع بالإنترنت العريض (Broadband) وصفياً في الموضوع 1.2.d دون ضبط PPPoE.

مزودو الإنترنت يحبون PPP لأنه يعطيهم **مصادقة المشترك** باسم مستخدم وكلمة مرور، و**توزيع العناوين** عبر IPCP، و**المحاسبة** لكل Session عبر RADIUS Servers. لكن الوسط بين المشترك والمزود صار Ethernet (مودم DSL في وضع الـ Bridge، أو جهاز ألياف ONT). **PPPoE (PPP over Ethernet)** المعرّف في RFC 2516 يجمع الاثنين: يحمل PPP Frames داخل Ethernet Frames، فيبني Session نقطة إلى نقطة منطقية فوق شبكة متعددة الوصول. وفي جهة المزود يوجد مُركِّز يسمى **BRAS** أو **BNG** يُنهي آلاف الـ Sessions.

**مرحلتا PPPoE:**

1. **الاكتشاف (Discovery)** بنوع Ethernet `0x8863`، وهي أربع رسائل:
   - **PADI (Initiation):** الـ Client يبث طلباً إلى عنوان الـ Broadcast بحثاً عن مُركِّز.
   - **PADO (Offer):** المُركِّز يرد بعرض أحادي يحمل اسمه.
   - **PADR (Request):** الـ Client يختار أحد العروض ويطلب Session.
   - **PADS (Session-confirmation):** المُركِّز يؤكد ويعطي **معرّف الـ Session (Session ID)** من 16 بتاً.
   وتُنهى الـ Session برسالة **PADT (Terminate)** من أي طرف.
2. **الـ Session** بنوع Ethernet `0x8864`: تجري فيها مراحل PPP المعتادة: LCP ثم المصادقة (CHAP أو PAP) ثم IPCP الذي يعطي الـ Client عنوانه العام، ثم نقل البيانات.

**مشكلة MTU:** الـ PPPoE Header طوله 6 بايتات، ويضاف إليه حقل بروتوكول PPP بطول 2 بايت، أي **8 بايتات** داخل الـ Payload في الـ Ethernet Frame البالغ 1500 بايت. لذلك أكبر IP Packet تمر دون تقسيم هي **1500 − 8 = 1492** بايتاً. إذا أرسلت الأجهزة في الشبكة الداخلية Packets بطول 1500 وفيها البت DF (لا تقسم)، فستُسقط ويُفترض أن ترجع رسائل ICMP «Fragmentation needed»؛ وكثير من الـ Servers والـ Firewalls تحجب هذه الرسائل فتظهر الأعراض الشهيرة: صفحات ويب لا تكتمل، وSessions تتجمد بعد الـ Handshake. الحل المعتاد:

- `mtu 1492` على الـ Dialer Interface.
- `ip tcp adjust-mss 1452` حتى يعدّل الـ Router قيمة **MSS** في رسائل TCP SYN العابرة؛ والقيمة 1452 = 1492 − 20 (IP Header) − 20 (TCP Header).

**البنية في Cisco IOS:** ثلاث طبقات من الـ Interfaces:

- **الـ Interface الفعلية** (مثل `GigabitEthernet0/1`) بلا عنوان IP، يُفعّل عليها PPPoE وتُربط بـ **مجمّع اتصال (Dial pool)** برقم.
- **الـ Dialer Interface** المنطقية: عليها كل الإعدادات المنطقية: `encapsulation ppp`، و`ip address negotiated` لأخذ العنوان من المزود، وبيانات المصادقة، وMTU، وNAT الخارجي، ورقم المجمّع نفسه.
- **الـ Virtual-Access Interface** التي يُنشئها الـ Router تلقائياً عند قيام الـ Session، وهي التي تحمل الـ Session فعلياً، وتظهر في المخرجات.

#### مثال عملي

Router في أحد الفروع يتصل بمزود عبر PPPoE على `GigabitEthernet0/1`، والشبكة الداخلية `192.168.10.0/24` تخرج بـ PAT:

```text
R1(config)# interface GigabitEthernet0/1
R1(config-if)# no ip address
R1(config-if)# pppoe enable group global
R1(config-if)# pppoe-client dial-pool-number 1
R1(config-if)# no shutdown
R1(config-if)# exit
R1(config)# interface Dialer1
R1(config-if)# mtu 1492
R1(config-if)# ip address negotiated
R1(config-if)# encapsulation ppp
R1(config-if)# dialer pool 1
R1(config-if)# ppp authentication chap callin
R1(config-if)# ppp chap hostname branch1@example.net
R1(config-if)# ppp chap password CHANGE_ME_LAB_ONLY
R1(config-if)# ip tcp adjust-mss 1452
R1(config-if)# ip nat outside
R1(config-if)# exit
R1(config)# ip route 0.0.0.0 0.0.0.0 Dialer1
R1(config)# access-list 1 permit 192.168.10.0 0.0.0.255
R1(config)# ip nat inside source list 1 interface Dialer1 overload
```

الكلمة `callin` تعني أن الـ Client لا يطلب من المُركِّز أن يصادق نفسه، بل يجيب عن تحدي المُركِّز فقط. وفي إصدارات IOS الأقدم كان الأمر `pppoe enable` بدل `pppoe enable group global`. والـ Default Route يشير إلى الـ Dialer Interface لأن عنوان الـ Gateway عند المزود قد يتغير.

التحقق (مخرجات تمثيلية):

```text
R1# show pppoe session
     1 client session

Uniq ID  PPPoE  RemMAC          Port                    VT  VA         State
           SID  LocMAC                                      VA-st      Type
    N/A      7  0011.2233.4455  Gi0/1                   Di1 Vi2        UP
                aabb.cc00.0110                              UP

R1# show ip interface brief | include Dialer|Virtual
Dialer1                203.0.113.45    YES IPCP     up                    up
Virtual-Access2        unassigned      YES unset    up                    up

R1# show interfaces Dialer1 | include MTU|Encapsulation
  MTU 1492 bytes, BW 56 Kbit/sec, DLY 20000 usec,
  Encapsulation PPP, LCP Closed, loopback not set
```

لاحظ أن عمود Method يعرض `IPCP`، أي أن العنوان `203.0.113.45` جاء من المزود. أما «LCP Closed» على الـ Dialer Interface فطبيعي، لأن LCP يعمل فعلياً على الـ Virtual-Access Interface. والنطاق الترددي المعروض قيمة إدارية افتراضية لا علاقة لها بسرعة الخط.

| رسالة الاكتشاف | المرسل | الوجهة | الغرض |
|---|---|---|---|
| PADI | الـ Client | Broadcast (`ffff.ffff.ffff`) | البحث عن مُركِّز |
| PADO | المُركِّز | الـ Client (أحادي) | عرض الخدمة |
| PADR | الـ Client | المُركِّز المختار | طلب Session |
| PADS | المُركِّز | الـ Client | تأكيد ومعرّف الـ Session |
| PADT | أي طرف | الطرف الآخر | إنهاء الـ Session |

#### الأخطاء الشائعة

- **وضع عنوان IP على الـ Interface الفعلية** أو نسيان `pppoe-client dial-pool-number`؛ لا تُرسل PADI أصلاً.
- **اختلاف رقم المجمّع** بين `pppoe-client dial-pool-number 1` و`dialer pool 1`.
- **ترك MTU على 1500** دون تعديل MSS؛ يعمل `ping` الصغير وتتعطل المواقع الكبيرة.
- **بيانات مصادقة خاطئة أو على الـ Interface الخطأ**؛ تُضبط على الـ Dialer Interface لا على الـ Interface الفعلية.
- **نسيان `ip nat outside` على الـ Dialer Interface** ووضعه على الـ Interface الفعلية التي لا عنوان لها.
- **Default Route نحو عنوان IP ثابت** للـ Gateway بدل الـ Dialer Interface، فيتعطل عند تغير العنوان.

#### استكشاف الأعطال

1. `show pppoe session`: هل توجد Session؟ إذا لم تظهر أي Session، فالمشكلة في مرحلة الاكتشاف (Cable، VLAN عند المزود، أو PPPoE غير مفعّل).
2. `debug pppoe events`: تُظهر إرسال PADI واستقبال PADO؛ إرسال PADI متكرر بلا رد يعني أن المُركِّز لا يُرى.
3. إذا قامت الـ Session ولم يأتِ عنوان: `debug ppp negotiation` و`debug ppp authentication`؛ فشل CHAP يعني اسماً أو كلمة مرور خاطئة.
4. `show ip interface brief`: يجب أن تحمل الـ Dialer Interface عنواناً بطريقة IPCP.
5. لمشكلات MTU: `ping 198.51.100.10 size 1492 df-bit` ينجح و`size 1493 df-bit` يفشل؛ ثم تأكد من `ip tcp adjust-mss 1452`.

#### نقاط مهمة للامتحان

نقاط للمقابلات ولمهندسي الفروع والمزودين، وليست من أهداف 200-301:

- PPPoE (RFC 2516) يحمل PPP فوق Ethernet ليعطي المزود المصادقة وتوزيع العناوين والمحاسبة لكل مشترك.
- الاكتشاف بأربع رسائل: PADI ثم PADO ثم PADR ثم PADS، والإنهاء بـ PADT؛ نوع Ethernet للاكتشاف `0x8863` وللـ Session `0x8864`.
- الإضافة 8 بايتات، فـ MTU يساوي 1492 وMSS يساوي 1452.
- في IOS: Interface فعلية مع `pppoe-client dial-pool-number`، وDialer Interface مع `dialer pool` و`ip address negotiated` و`encapsulation ppp`، وVirtual-Access Interface تلقائية.
- التحقق بـ `show pppoe session` و`show ip interface brief` (الطريقة IPCP).

#### أسئلة مراجعة

1. لماذا يُضبط MTU على 1492 في الـ Dialer Interface؟
   <details><summary>الإجابة</summary>لأن PPPoE يضيف 6 بايتات Header و2 بايت لحقل بروتوكول PPP داخل الـ Ethernet Payload البالغ 1500 بايت، فيبقى 1500 − 8 = 1492 للـ IP Packet.</details>
2. كيف حُسبت القيمة 1452 في `ip tcp adjust-mss`؟
   <details><summary>الإجابة</summary>1492 (MTU) − 20 (IPv4 Header) − 20 (TCP Header) = 1452 بايتاً من بيانات TCP في كل مقطع.</details>
3. رتب رسائل اكتشاف PPPoE وبيّن أيها Broadcast.
   <details><summary>الإجابة</summary>PADI (Broadcast من الـ Client)، ثم PADO، ثم PADR، ثم PADS؛ والإنهاء بـ PADT.</details>
4. على أي Interface تُضبط بيانات CHAP وعنوان IP في الـ PPPoE Client؟
   <details><summary>الإجابة</summary>على الـ Dialer Interface المنطقية، والعنوان بالأمر `ip address negotiated`؛ والـ Interface الفعلية تبقى بلا عنوان.</details>
5. `show pppoe session` لا يعرض أي Session، و`debug pppoe events` يُظهر PADI متكرراً. أين المشكلة؟
   <details><summary>الإجابة</summary>في مرحلة الاكتشاف: المُركِّز لا يرد بـ PADO، بسبب الـ Link الفعلي أو المودم أو VLAN مطلوبة عند المزود، لا بسبب المصادقة التي تأتي لاحقاً.</details>
6. ما معنى `callin` في `ppp authentication chap callin`؟
   <details><summary>الإجابة</summary>أن الـ Router لا يطلب من المُركِّز إثبات هويته، بل يكتفي بالإجابة عن تحدي CHAP الذي يرسله المُركِّز.</details>

#### اللابات وبنك الأسئلة

لا يوجد بنك أسئلة لهذا الموضوع القديم. الأقرب إليه في الكتاب والمستودع:

- [القسم 1.2.e: شبكات المكاتب الصغيرة والمنزلية](01-network-fundamentals.md#topic-1.2.e) و[القسم 1.2.d: الـ WANs](01-network-fundamentals.md#topic-1.2.d).
- [القسم 4.1: NAT الثابت وPAT](04-ip-services.md#topic-4.1)، لأن الـ PPPoE Client يعمل غالباً مع PAT على الـ Dialer Interface.
- [Lab 12-01: DHCP وDNS وNAT وNTP](../../../ccna/12-ip-services-dhcp-dns-nat-ntp/labs/ccna-lab-12-01-dhcp-dns-nat-ntp/README.md) — المستوى الأساسي.
- [Lab 02-02: الـ Ports في طبقة النقل وMTU](../../../ccna/02-osi-and-tcpip-models/labs/ccna-lab-02-02-transport-ports-mtu/README.md) لمسائل MTU وMSS.
- [القسم L3.1: PPP والمصادقة](#legacy-serial-hdlc-ppp) في هذا الجزء.

<a id="legacy-gre-tunnels"></a>
### L3.4 — أنفاق GRE (GRE tunnels)

#### الشرح

> **من المنهج السابق:** كان «ضبط اتصال GRE Tunnels والتحقق منه واستكشاف أعطاله» من أهداف ICND2 200-105 وCCNA 200-125. في 200-301 v1.1 بقي وصف شبكات IPsec الافتراضية في الموضوع 5.5، وانتقل ضبط GRE وGRE فوق IPsec إلى امتحان ENCOR 350-401، وDMVPN إلى ENARSI 300-410.

**GRE (Generic Routing Encapsulation)** هو بروتوكول **Encapsulation** بسيط معرّف في RFC 2784، يأخذ Packet كاملة (الـ Payload، Passenger) ويضعها داخل IP Packet جديدة (الناقل، Transport) تعبر شبكة وسيطة مثل الإنترنت. والنتيجة **Tunnel** يبدو لكلا الـ Routers كأنه Link مباشر من نوع نقطة إلى نقطة، حتى لو كان بينهما عشرات الـ Hops. ورقم بروتوكول GRE في الـ IP Header الخارجي هو **47**.

**ما يميز GRE:**

- يحمل **أي بروتوكول** تقريباً: IPv4 وIPv6 وحتى بروتوكولات غير IP، ويحمل **الـ Multicast** و**الـ Broadcast**؛ لذلك تعمل الـ Routing Protocols مثل OSPF وEIGRP عبر الـ Tunnel كأنه Link عادي.
- **لا يشفّر ولا يصادق** على البيانات؛ الـ Payload يعبر الإنترنت مقروءاً. لذلك يُجمع غالباً مع IPsec.
- **عديم الحالة (Stateless):** لا يوجد افتراضياً أي تفاوض أو رسائل بين طرفي الـ Tunnel، فالـ Tunnel يبقى `up/up` حتى لو كان الطرف الآخر معطلاً، ما لم تُفعّل رسائل **Keepalive** بالأمر `keepalive`.

**الـ Header والحمل الإضافي:** يضيف GRE الأساسي **24 بايتاً**: 20 بايتاً للـ IPv4 Header الخارجي (المصدر والوجهة هما عنوانا طرفي الـ Tunnel) و4 بايتات للـ GRE Header (أعلام ورقم الإصدار في بايتين، ثم حقل **نوع البروتوكول (Protocol Type)** في بايتين، وقيمته `0x0800` حين يكون الـ Payload من نوع IPv4). وتضيف الخيارات الاختيارية مثل المفتاح (Key) والرقم التسلسلي والمجموع الاختباري بايتات أخرى. لذلك أكبر Packet داخلية تمر دون تقسيم على Link قيمة MTU فيه 1500 هي **1500 − 24 = 1476**، ولهذا يُضبط عادة `ip mtu 1476` و`ip tcp adjust-mss 1436` (1476 − 40) على الـ Tunnel Interface.

**شروط قيام الـ Tunnel Interface:** في Cisco IOS تصبح الـ Tunnel Interface `up/up` حين: يكون لها مصدر (`tunnel source`) صالح على Interface قائمة لها عنوان، ووجهة (`tunnel destination`) يوجد لها مسار في الـ Routing Table، ولا يكون ذلك المسار عبر الـ Tunnel نفسه. وإذا فُعّلت Keepalive فيجب أيضاً أن تصل الردود.

**التوجيه التكراري (Recursive routing):** المشكلة الكلاسيكية. إذا تعلّم الـ Router **المسار إلى عنوان وجهة الـ Tunnel عبر الـ Tunnel نفسه** (مثلاً لأن OSPF يعمل داخل الـ Tunnel ويعلن أيضاً شبكة عناوين الإنترنت)، فسيحاول إجراء الـ Encapsulation للـ Packet الخارجية داخل الـ Tunnel مرة أخرى بلا نهاية. يكتشف IOS ذلك فيعطل الـ Tunnel مؤقتاً برسالة مثل `%TUN-5-RECURDOWN: Tunnel0 temporarily disabled due to recursive routing`، ثم يعود فيقوم ويسقط دورياً (Flapping). الحل: الفصل بين **شبكة الناقل (Underlay)** و**الشبكة الداخلية (Overlay)**: لا تعلن عناوين الناقل في الـ Routing Protocol الذي يعمل داخل الـ Tunnel، واجعل الوصول إلى عنوان الوجهة عبر Default Route أو Static Route نحو المزود.

**GRE فوق IPsec:** IPsec بالخرائط التشفيرية (Crypto map) يحمي الـ Unicast فقط، ولا يحمل OSPF الذي يرسل إلى عناوين Multicast. وGRE يحمل كل شيء لكنه لا يحمي شيئاً. الجمع بينهما يعطي الميزتين: الحركة الداخلية تُغلف في GRE، ثم تُشفَّر الـ GRE Packet كاملة بـ IPsec. الحمل الإضافي هنا أكبر، فتُخفض قيمة MTU أكثر (قيم مثل 1400 شائعة). والبديل الحديث هو **الـ Tunnel Interface الافتراضية (IPsec VTI)** (`tunnel mode ipsec ipv4`) التي تبسط الإعداد. وفي الشبكات الكبيرة حلت **DMVPN** ثم **SD-WAN** محل الـ Tunnels اليدوية بين كل موقعين.

#### مثال عملي

R1 (عنوانه العام `203.0.113.1`) وR2 (عنوانه العام `198.51.100.2`) يربطان شبكتيهما الداخليتين بـ GRE Tunnel شبكته `172.16.0.0/30`، ويعمل OSPF داخل الـ Tunnel فقط:

```text
R1(config)# interface Tunnel0
R1(config-if)# ip address 172.16.0.1 255.255.255.252
R1(config-if)# tunnel source GigabitEthernet0/0
R1(config-if)# tunnel destination 198.51.100.2
R1(config-if)# ip mtu 1476
R1(config-if)# ip tcp adjust-mss 1436
R1(config-if)# keepalive 10 3
R1(config-if)# exit
R1(config)# ip route 0.0.0.0 0.0.0.0 203.0.113.254
R1(config)# router ospf 1
R1(config-router)# network 172.16.0.0 0.0.0.3 area 0
R1(config-router)# network 10.1.0.0 0.0.255.255 area 0
```

R2 مماثل بالعنوان `172.16.0.2` والوجهة `203.0.113.1` وشبكته الداخلية `10.2.0.0/16`. الـ Encapsulation الافتراضي `tunnel mode gre ip` فلا يحتاج إلى كتابة. لاحظ أن شبكة الإنترنت لا تدخل OSPF أبداً، فلا يمكن أن يحدث توجيه تكراري.

التحقق (مخرجات تمثيلية):

```text
R1# show interfaces Tunnel0
Tunnel0 is up, line protocol is up
  Hardware is Tunnel
  Internet address is 172.16.0.1/30
  MTU 17916 bytes, BW 100 Kbit/sec, DLY 50000 usec,
  Encapsulation TUNNEL, loopback not set
  Keepalive set (10 sec), retries 3
  Tunnel source 203.0.113.1 (GigabitEthernet0/0), destination 198.51.100.2
  Tunnel protocol/transport GRE/IP
    Key disabled, sequencing disabled
    Checksumming of packets disabled
  Tunnel TTL 255
  Tunnel transport MTU 1476 bytes

R1# show ip route ospf
      10.0.0.0/8 is variably subnetted, 4 subnets, 3 masks
O        10.2.0.0/16 [110/1001] via 172.16.0.2, 00:02:10, Tunnel0
```

كلفة OSPF هنا 1001: كلفة الـ Tunnel 1000 (النطاق المرجعي 100 Mbps ÷ النطاق الافتراضي للـ Tunnel 100 Kbit/sec = 1000) زائد كلفة 1 للـ Interface المتصلة بالشبكة الداخلية عند R2 بسرعة Gigabit. النطاق الافتراضي المنخفض للـ Tunnel يجعل OSPF يفضّل أي Link آخر عليه، ويمكن تغييره بالأمر `bandwidth`.

```mermaid
flowchart LR
    A["حزمة داخلية<br/>10.1.1.10 → 10.2.1.20"] --> B["رأس GRE 4 بايت<br/>Protocol 0x0800"]
    B --> C["رأس IP خارجي 20 بايت<br/>203.0.113.1 → 198.51.100.2<br/>Protocol 47"]
    C --> D["الإنترنت"]
    D --> E["R2 يزيل الرأسين<br/>ويوجه الحزمة الداخلية"]
```

| المقارنة | GRE | IPsec بالخريطة التشفيرية | GRE فوق IPsec أو VTI |
|---|---|---|---|
| التشفير | لا | نعم | نعم |
| الـ Multicast والـ Routing Protocols | نعم | لا | نعم |
| Interface منطقية لها عنوان | نعم | لا | نعم |
| الحمل الإضافي على IPv4 | 24 بايتاً | حسب الخوارزميات | أكبر من الاثنين |

#### الأخطاء الشائعة

- **عكس المصدر والوجهة** أو استخدام عنوان داخلي بدل العنوان العام في `tunnel destination`.
- **إعلان شبكة الناقل داخل الـ Routing Protocol** فيحدث التوجيه التكراري ويتذبذب الـ Tunnel.
- **الظن أن الـ Tunnel `up/up` يعني أن الطرف الآخر يعمل**؛ دون Keepalive لا يعني ذلك شيئاً.
- **ترك MTU على حاله** فتتعطل التطبيقات التي ترسل Packets كبيرة مع البت DF.
- **الظن أن GRE يحمي البيانات**؛ هو Encapsulation فقط بلا تشفير.
- **Firewall يحجب بروتوكول IP رقم 47**؛ GRE ليس TCP ولا UDP، فلا يكفي فتح Ports.

#### استكشاف الأعطال

1. `show ip interface brief | include Tunnel`: إذا كانت `up/down`، فتحقق من مسار نحو `tunnel destination` ومن أن الـ Interface المصدر قائمة.
2. `show interfaces Tunnel0`: المصدر والوجهة ونوع الـ Tunnel `GRE/IP` وحالة Keepalive.
3. `show ip route 198.51.100.2`: يجب أن يكون المسار إلى وجهة الـ Tunnel عبر الـ Interface المتصلة بالإنترنت، **لا** عبر Tunnel0.
4. `show logging | include TUN`: رسائل `RECURDOWN` تعني توجيهاً تكرارياً.
5. `ping 172.16.0.2` ثم `ping 172.16.0.2 size 1476 df-bit` لاختبار MTU عبر الـ Tunnel، ثم `show ip ospf neighbor` للتأكد من الـ Adjacency عبر الـ Tunnel.

#### نقاط مهمة للامتحان

هذه النقاط مطلوبة في ENCOR 350-401 والمقابلات، لا في 200-301:

- GRE (RFC 2784) بروتوكول IP رقم 47، يغلف أي Payload بما فيها الـ Multicast، ولا يشفّر.
- الحمل الإضافي الأساسي 24 بايتاً (20 IP Header خارجي + 4 GRE Header)، فـ MTU 1476 وMSS 1436.
- الـ Tunnel `up/up` بوجود مصدر صالح ومسار إلى الوجهة؛ دون Keepalive لا يعكس حالة الطرف الآخر.
- التوجيه التكراري: تعلّم المسار إلى وجهة الـ Tunnel عبر الـ Tunnel نفسه؛ الحل فصل الناقل عن الشبكة الداخلية.
- GRE فوق IPsec يجمع حمل الـ Routing Protocols مع التشفير؛ والبديل الحديث IPsec VTI.

#### أسئلة مراجعة

1. لماذا لا يكفي IPsec بالخريطة التشفيرية وحده لتشغيل OSPF بين فرعين؟
   <details><summary>الإجابة</summary>لأنه يحمي الـ Unicast فقط ولا يحمل رسائل OSPF المرسلة إلى عناوين Multicast؛ لذلك يُستخدم GRE فوق IPsec أو VTI.</details>
2. احسب أكبر MTU لـ IP Packet داخل GRE Tunnel أساسي على Link قيمة MTU فيه 1500، وقيمة MSS المناسبة.
   <details><summary>الإجابة</summary>1500 − 24 = 1476 لـ MTU، و1476 − 20 − 20 = 1436 لـ MSS.</details>
3. يتذبذب GRE Tunnel وتظهر رسالة RECURDOWN. ما السبب وما الحل؟
   <details><summary>الإجابة</summary>تعلّم الـ Router المسار إلى عنوان وجهة الـ Tunnel عبر الـ Tunnel نفسه، غالباً لأن شبكة الناقل أُعلنت في الـ Routing Protocol داخل الـ Tunnel. الحل إزالة شبكة الناقل من ذلك البروتوكول والوصول إلى الوجهة بـ Static Route أو افتراضي عبر المزود.</details>
4. سقط R2 تماماً لكن الـ Interface Tunnel0 على R1 بقيت `up/up`. لماذا؟
   <details><summary>الإجابة</summary>لأن GRE عديم الحالة، والـ Tunnel يبقى قائماً ما دام المصدر صالحاً والمسار إلى الوجهة موجوداً. تفعيل `keepalive` يجعل الـ Tunnel يسقط عند غياب الردود.</details>
5. ما رقم بروتوكول GRE، ولماذا يهم مسؤول الـ Firewall؟
   <details><summary>الإجابة</summary>رقم بروتوكول IP 47؛ يجب السماح به صراحة، لأن GRE لا يستخدم Ports من TCP أو UDP.</details>
6. لماذا تظهر كلفة OSPF للـ Tunnel 1000 افتراضياً؟
   <details><summary>الإجابة</summary>لأن النطاق الافتراضي للـ Tunnel Interface هو 100 Kbit/sec، والنطاق المرجعي 100 Mbps، و100000 ÷ 100 = 1000.</details>

#### اللابات وبنك الأسئلة

لا يوجد بنك أسئلة لهذا الموضوع القديم. الأقرب إليه في الكتاب والمستودع:

- [القسم 5.5: شبكات IPsec الافتراضية الخاصة](05-security-fundamentals.md#topic-5.5) في هذا الكتاب.
- [Lab 14-05: IPsec بين موقعين بالخريطة التشفيرية](../../../ccna/14-network-security-fundamentals/labs/ccna-lab-14-05-site-to-site-ipsec-crypto-map/README.md) — المستوى الأساسي.
- [Lab 14-06: نموذج تهديد الفرع وIPsec VTI](../../../ccna/14-network-security-fundamentals/labs/ccna-lab-14-06-branch-threat-model-vti-l2-security/README.md) — المستوى المتوسط.
- [Lab ENCOR 08-01: VRF-Lite مع GRE فوق IPsec وVTI](../../../ccnp-enterprise/encor/08-vrf-gre-and-ipsec/labs/encor-lab-08-01-vrf-lite-gre-ipsec-vti/README.md) — المستوى المتقدم.
- [وحدة ENCOR 08: VRF وGRE وIPsec](../../../ccnp-enterprise/encor/08-vrf-gre-and-ipsec/README.md).

<a id="legacy-frame-relay-legacy-wan"></a>
### L3.5 — تقنيات WAN القديمة: Frame Relay وISDN وATM وX.25 ومفهوم DMVPN (Legacy WAN technologies and DMVPN concept)

#### الشرح

> **من المنهج السابق:** كان ضبط Frame Relay واستكشاف أعطاله من أهداف مناهج CCNA السابقة حتى امتحان 200-120 (ICND2 200-101)، ثم خرج عند صدور 200-125 عام 2016. أما ISDN وATM وX.25 فقد كانت تُذكر وصفاً في المناهج الأقدم، وكان DMVPN يُذكر وصفاً بين خيارات الاتصال في 200-125. في 200-301 حلت محلها كلها خيارات WAN الحديثة في الموضوع 1.2.d: MPLS وMetro Ethernet والإنترنت العريض وVPN.

**لماذا ندرس التاريخ؟** لأن مصطلحات هذه التقنيات لا تزال حية: **NBMA** و**الدائرة الافتراضية** و**الأهمية المحلية للمعرّف** و**Split horizon على المحور** كلها مفاهيم تعود في OSPF وDMVPN وSD-WAN. وتتطور تقنيات WAN في خط واضح: من شبكات Packets بطيئة كثيرة التحقق، إلى شبكات أسرع تثق بجودة الألياف، ثم إلى نقل كل شيء فوق IP.

**X.25 (منتصف السبعينيات):** معيار من ITU-T لشبكات تبديل الـ Packets العامة. صُمم لخطوط نحاسية رديئة، فكان كل Hop يتحقق من الأخطاء ويعيد الإرسال (عبر بروتوكول LAPB في طبقة ربط البيانات)، فيأتي بأمان لكن ببطء. استُخدم في البنوك وأجهزة نقاط البيع وشبكات الحجز طويلاً.

**ISDN (Integrated Services Digital Network):** خدمة هاتفية رقمية بتبديل الدوائر، يتصل فيها الـ Router **عند الحاجة**. قنواتها: **B (Bearer)** بسرعة 64 Kbps للبيانات، و**D (Delta)** للإشارات. الـ Interface من نوع **BRI** فيها 2B+D، والقناة D فيها 16 Kbps، فالمجموع 2 × 64 + 16 = 144 Kbps. والـ Interface من نوع **PRI** على خط T1 فيها 23B+D وعلى خط E1 فيها 30B+D، والقناة D فيها 64 Kbps. كان استخدامها الأشهر **Link احتياطياً** يتصل تلقائياً عند سقوط الخط الأساسي (Dial backup / DDR).

**Frame Relay:** شبكة تبديل Packets من مزود الخدمة حلت محل X.25 في التسعينيات، وتترك تصحيح الأخطاء للأطراف فهي أسرع بكثير. مفاهيمها:

- **الدائرة الافتراضية الدائمة PVC (Permanent Virtual Circuit):** مسار منطقي ثابت يضبطه المزود بين موقعين داخل سحابته. فرع واحد بـ Interface تسلسلية واحدة يصل إلى عدة مواقع عبر عدة PVCs.
- **DLCI (Data-Link Connection Identifier):** رقم من 10 بتات يحدد الدائرة على الـ Link بين الـ Router والـ Switch لدى المزود، وهو **ذو أهمية محلية (Locally significant)**: الدائرة نفسها قد تحمل الرقم 102 في طرف و201 في الطرف الآخر. والأرقام المتاحة للمستخدم عادة من 16 إلى 1007.
- **LMI (Local Management Interface):** رسائل حالة بين الـ Router والـ Switch لدى المزود: Keepalive كل 10 ثوانٍ، وتقرير حالة كامل بكل الدوائر دورياً. أنواعها ثلاثة: `cisco` (على DLCI 1023) و`ansi` (Annex D على DLCI 0) و`q933a` (Annex A على DLCI 0)، ويكتشف IOS النوع تلقائياً في الإصدارات الحديثة نسبياً. حالات الدائرة: **ACTIVE** (تعمل) و**INACTIVE** (الطرف البعيد معطل) و**DELETED** (غير مضبوطة عند المزود).
- **Inverse ARP:** يربط كل DLCI بعنوان IP للطرف الآخر تلقائياً، بدل الخرائط اليدوية `frame-relay map ip`.
- **التحكم في الازدحام:** معدل المعلومات الملتزم به **CIR**، وبتات **FECN** و**BECN** للإبلاغ عن الازدحام، وبت **DE** لتعليم الـ Frames القابلة للإسقاط أولاً.
- **NBMA ومشكلاته:** سحابة Frame Relay **متعددة الوصول لكن دون Broadcast (Non-Broadcast Multi-Access)**. في تصميم المحور والأطراف (Hub-and-spoke) على Interface واحدة متعددة النقاط، يمنع **Split horizon** في بروتوكولات متجه المسافة (RIP وEIGRP) المحورَ من إعادة إعلان مسار تعلّمه من طرف إلى طرف آخر عبر الـ Interface نفسها. وفي OSPF يكون نوع الشبكة الافتراضي **NBMA** (Hello كل 30 ثانية، والـ Neighbors يُعرَّفون يدوياً، والمحور يجب أن يكون DR). وفي Cisco IOS تفصيل مهم: Split horizon الخاص بـ IP (الذي يحكم RIP) **معطل افتراضياً** على الـ Interface الرئيسية المغلّفة بـ Frame Relay، ومفعّل على الـ Interfaces الفرعية بنوعيها؛ أما EIGRP فيستخدم إعداده المستقل `ip split-horizon eigrp` المفعّل افتراضياً، فيلزم `no ip split-horizon eigrp <AS>` على الـ Interface متعددة النقاط في المحور. الحل الشائع كان **الـ Interfaces الفرعية نقطة إلى نقطة**، كل واحدة بـ Subnet وDLCI واحد.

**ATM (Asynchronous Transfer Mode):** تقنية عالية السرعة تنقل كل شيء في **خلايا (Cells)** ثابتة الطول **53 بايتاً**: 5 بايتات Header و48 Payload، وتحدد الدائرة بزوج **VPI/VCI**. الطول الثابت سهّل التبديل في الـ Hardware وضمن تأخيراً ثابتاً للصوت، لكن نسبة الـ Payload 48 ÷ 53 ≈ 90.6% فقط. بقي ATM طويلاً في شبكات DSL الخلفية لدى المزودين.

**ما حل محلها:** **MPLS** لدى المزودين (L3VPN بين الفروع)، و**Metro Ethernet**، و**الإنترنت العريض** مع VPN. ومن هنا جاء **DMVPN (Dynamic Multipoint VPN)** من Cisco: محور (Hub) له Interface **mGRE (Multipoint GRE)** واحدة تخدم كل الفروع، وكل فرع يسجل عنوانه العام لدى المحور ببروتوكول **NHRP (Next Hop Resolution Protocol)**، فيصبح المحور **NHRP Server (NHS)**. NHRP يربط عنوان الـ Tunnel الداخلي بالعنوان العام، تماماً كما كان Inverse ARP يربط عنوان IP بالـ DLCI. وفي المراحل المتقدمة (Phase 2 وPhase 3) تبني الفروع Tunnels مباشرة بينها عند الحاجة، ويُضاف IPsec للتشفير. واليوم تتولى **SD-WAN** هذا الدور مع إدارة مركزية.

#### مثال عملي

إعداد فرع Frame Relay كلاسيكي بـ Interface فرعية نقطة إلى نقطة (للاطلاع التاريخي؛ لا يتوفر في IOS XE الحديث على كل المنصات):

```text
R2(config)# interface Serial0/0/0
R2(config-if)# no ip address
R2(config-if)# encapsulation frame-relay
R2(config-if)# frame-relay lmi-type ansi
R2(config-if)# exit
R2(config)# interface Serial0/0/0.201 point-to-point
R2(config-subif)# ip address 10.0.12.2 255.255.255.252
R2(config-subif)# frame-relay interface-dlci 201
```

التحقق (مخرجات تمثيلية):

```text
R2# show frame-relay pvc 201
PVC Statistics for interface Serial0/0/0 (Frame Relay DTE)
DLCI = 201, DLCI USAGE = LOCAL, PVC STATUS = ACTIVE, INTERFACE = Serial0/0/0.201
  input pkts 152          output pkts 149          in bytes 13410
  in FECN pkts 0          in BECN pkts 0           in DE pkts 0

R2# show frame-relay lmi | include LMI TYPE|Status
LMI Statistics for interface Serial0/0/0 (Frame Relay DTE) LMI TYPE = ANSI
  Num Status Enq. Sent 61         Num Status msgs Rcvd 61

R1# show frame-relay map
Serial0/0/0 (up): ip 10.0.12.2 dlci 102(0x66,0x1860), dynamic,
              broadcast, status defined, active
```

في السطر الأخير على المحور R1 (الـ Interface الرئيسية لديه متعددة النقاط تعتمد Inverse ARP، والطرف الآخر للدائرة هو R2 الذي يراها بالرقم 201): «dynamic» تعني أن الخريطة جاءت من Inverse ARP. والقيمتان بين القوسين هما DLCI بالست عشري (102 = `0x66` = `0001100110` ثنائياً) ثم شكله داخل حقل العنوان ذي البايتين في الـ Frame. البايت الأول: البتات الستة العليا من DLCI (`000110`) ثم بت **C/R** ثم بت **EA** = 0، فيصبح `0x18`. البايت الثاني: البتات الأربع الدنيا (`0110`) ثم بتات **FECN** و**BECN** و**DE** ثم بت **EA** = 1 (نهاية حقل العنوان)، فيصبح `0x60` إذا صُفّرت كل هذه البتات. ويعرض IOS القيمة `0x1860` بتصفير بتات C/R وFECN وBECN وDE وEA كلها؛ أما في الـ Frame الفعلي فبت EA الأخير يساوي 1 فتكون القيمة `0x1861` على الأقل.

| التقنية | النوع | الوحدة والمعرّف | السرعة النموذجية | ما حل محلها |
|---|---|---|---|---|
| X.25 | تبديل Packets مع تصحيح لكل Hop | Packets، عناوين X.121 | Kbps منخفضة | Frame Relay |
| ISDN | تبديل دوائر عند الطلب | قنوات B وD | BRI 144 Kbps، PRI حتى خط T1 أو E1 | الإنترنت العريض و4G/5G احتياطياً |
| Frame Relay | تبديل Packets بدوائر افتراضية | Frames، DLCI محلي | حتى T3 تقريباً | MPLS وMetro Ethernet |
| ATM | تبديل خلايا | خلايا 53 بايتاً، VPI/VCI | حتى مئات Mbps | MPLS وEthernet |
| DMVPN | Tunnels فوق الإنترنت | mGRE وNHRP وIPsec | حسب خط الإنترنت | SD-WAN (أو يبقى معه) |

#### الأخطاء الشائعة

- **الظن أن DLCI عنوان عام في السحابة** مثل عنوان MAC؛ هو محلي بين الـ Router والـ Switch لدى المزود فقط.
- **نسيان الكلمة `broadcast` في `frame-relay map`** اليدوية؛ لا تمر رسائل الـ Routing Protocols.
- **إعلانات مفقودة بين الأطراف في المحور متعدد النقاط** بسبب Split horizon، والظن أنها مشكلة في الدوائر.
- **OSPF على NBMA Interface دون Neighbors معرَّفين يدوياً** أو مع طرف يفوز بانتخاب DR.
- **الخلط بين ISDN BRI وPRI** أو حساب BRI 128 Kbps مع نسيان القناة D.
- **الخلط بين NHRP وDNS**؛ NHRP يحول عنوان الـ Tunnel إلى العنوان العام لا اسماً إلى عنوان.

#### استكشاف الأعطال

1. `show frame-relay lmi`: إذا لم تُستقبل رسائل الحالة فالمشكلة بين الـ Router والمزود (نوع LMI أو الخط).
2. `show frame-relay pvc`: الحالة **DELETED** تعني DLCI خاطئاً أو غير مضبوط لدى المزود؛ **INACTIVE** تعني أن الطرف البعيد معطل.
3. `show frame-relay map`: هل الخريطة موجودة وفيها `broadcast`؟ وهل هي ديناميكية أم يدوية؟
4. للتوجيه في المحور والأطراف: افحص Split horizon ونوع شبكة OSPF بالأمر `show ip ospf interface`.
5. في DMVPN اليوم: `show dmvpn` على المحور يعرض الفروع المسجلة، و`show ip nhrp` يعرض الربط بين عناوين الـ Tunnel والعناوين العامة.

#### نقاط مهمة للامتحان

نقاط للمقابلات وخلفية لامتحان ENARSI 300-410 (DMVPN):

- Frame Relay: PVC وDLCI محلي الأهمية بطول 10 بتات، وLMI بأنواعها الثلاثة (Cisco على DLCI 1023، وANSI وQ.933A على DLCI 0)، وحالات ACTIVE وINACTIVE وDELETED.
- Inverse ARP يربط DLCI بعنوان IP للطرف الآخر؛ وNHRP يقوم بدور مشابه في DMVPN.
- NBMA: Split horizon يمنع المحور من إعادة الإعلان للأطراف؛ OSPF على NBMA يحتاج إلى Neighbors معرَّفين يدوياً، ويجب أن يكون المحور هو الـ DR.
- ISDN: BRI = 2B+D = 144 Kbps، وPRI = 23B+D على T1 أو 30B+D على E1.
- ATM: خلايا 53 بايتاً (5 Header + 48 Payload)، والدائرة VPI/VCI.
- DMVPN: محور بـ mGRE Interface، وفروع تسجل لدى NHS ببروتوكول NHRP، وIPsec للتشفير.

#### أسئلة مراجعة

1. دائرة PVC واحدة تحمل الرقم 102 عند R1 والرقم 201 عند R2. هل هذا خطأ؟
   <details><summary>الإجابة</summary>لا؛ DLCI ذو أهمية محلية بين كل Router والـ Switch لدى المزود، والمزود يربط الرقمين داخل سحابته.</details>
2. ما الفرق بين الحالتين INACTIVE وDELETED للدائرة؟
   <details><summary>الإجابة</summary>INACTIVE: الدائرة معرّفة لدى المزود لكن الطرف البعيد معطل. DELETED: الـ DLCI المضبوط على الـ Router غير معرّف لدى المزود.</details>
3. لماذا لا يصل مسار تعلّمه المحور من الفرع A إلى الفرع B في تصميم محور وأطراف على Interface متعددة النقاط مع EIGRP؟
   <details><summary>الإجابة</summary>بسبب Split horizon الذي يمنع إعلان المسار عبر الـ Interface نفسها التي تعلّمه منها؛ الحل تعطيله على المحور أو استخدام Interfaces فرعية نقطة إلى نقطة.</details>
4. احسب السعة الكلية للـ ISDN BRI Interface، وسعة البيانات القابلة للاستخدام.
   <details><summary>الإجابة</summary>2 × 64 + 16 = 144 Kbps إجمالاً، و128 Kbps للبيانات في القناتين B.</details>
5. ما الدور الذي يقوم به NHRP في DMVPN؟ وبأي آلية قديمة يُشبَّه؟
   <details><summary>الإجابة</summary>يسجل كل فرع لدى المحور (NHS) الربط بين عنوانه في الـ Tunnel وعنوانه العام، ويستعلم عنه الآخرون لبناء الـ Tunnels؛ ويشبه Inverse ARP الذي كان يربط عنوان IP بـ DLCI في Frame Relay.</details>
6. لماذا كان Frame Relay أسرع من X.25؟
   <details><summary>الإجابة</summary>لأنه لا يصحح الأخطاء ولا يعيد الإرسال في كل Hop، بل يُسقط الـ Frames التالفة ويترك الاستعادة للأطراف، اعتماداً على جودة الخطوط الرقمية والألياف.</details>

#### اللابات وبنك الأسئلة

لا يوجد بنك أسئلة لهذه الموضوعات القديمة. الأقرب إليها في الكتاب والمستودع:

- [القسم 1.2.d: الـ WANs](01-network-fundamentals.md#topic-1.2.d) لخيارات WAN الحالية.
- [القسم 3.4.c: شبكة الـ Broadcast وانتخاب DR/BDR في OSPF](03-ip-connectivity.md#topic-3.4.c) لفهم سلوك OSPF على الشبكات متعددة الوصول.
- [Lab ENARSI 07-01: DMVPN Phase 3 مع IPsec وEIGRP](../../../ccnp-enterprise/enarsi/07-vpn-technologies/labs/enarsi-lab-07-01-dmvpn-phase3/README.md) — المستوى المتقدم.
- [Lab ENCOR 11-01: تصميم SD-WAN](../../../ccnp-enterprise/encor/11-sd-wan-architecture/labs/encor-lab-11-01-sdwan-underlay-and-policy-design/README.md) — البديل الحديث.
- [القسم L3.4: GRE Tunnels](#legacy-gre-tunnels) في هذا الجزء.

<a id="legacy-ip-sla"></a>
### L3.6 — اتفاقيات مستوى الخدمة على IP وتتبع المسارات الثابتة (IP SLA with object tracking)

#### الشرح

> **من المنهج السابق:** كان «استكشاف أعطال الاتصال باستخدام IP SLA المعتمد على ICMP echo» من أهداف ICND2 200-105 وCCNA 200-125. في 200-301 v1.1 بقي الـ Floating Static Route في الموضوع 3.3.d، أما IP SLA وتتبع الكائنات فانتقلا إلى ENCOR 350-401 (Network assurance) وENARSI 300-410.

**المشكلة:** الـ Floating Static Route يتحول إلى الخط الاحتياطي **فقط إذا سقطت الـ Interface** أو اختفى العنوان التالي من الشبكة المتصلة. لكن الأعطال الحقيقية غالباً ليست كذلك: الـ Interface نحو مزود الإنترنت الأول `up/up`، ومودم المزود يرد، لكن شبكة المزود خلفه معطلة. يبقى المسار الأساسي في الجدول، وتذهب الحركة إلى ثقب أسود.

**الحل: IP SLA (IP Service Level Agreement):** ميزة في Cisco IOS تجعل الـ Router **يولّد حركة اختبار اصطناعية** بنفسه ويقيس النتيجة دورياً. أنواع العمليات كثيرة: ICMP echo، وUDP jitter لقياس جودة الصوت، وHTTP، وDNS، وTCP connect، وغيرها. أبسطها وأشهرها **ICMP echo**: إرسال ping إلى هدف بعيد (مثل Server عند المزود أو عنوان عام موثوق) كل عدد من الثواني، وتسجيل زمن الرحلة ونتيجتها.

**المكونات الثلاثة لإعداد الفشل التلقائي:**

1. **عملية IP SLA** (`ip sla <n>`): تحدد نوع الاختبار والهدف والمصدر والتكرار. الإعدادات الافتراضية المهمة: **التكرار (Frequency)** كل 60 ثانية، و**الـ Timeout** 5000 ميلي ثانية، و**العتبة (Threshold)** 5000 ميلي ثانية. ويجب ألا تزيد الـ Timeout على التكرار.
2. **الجدولة** (`ip sla schedule`): العملية لا تعمل حتى تُجدول، عادة `life forever start-time now`.
3. **كائن التتبع (Track object)** (`track <n> ip sla <n>`): يحول نتيجة العملية إلى حالة **Up** أو **Down**. وله نوعان: **reachability** (يكون Up إذا كانت النتيجة OK أو تجاوزت العتبة فقط، فالمهم أن الهدف يرد) و**state** (يكون Up فقط إذا كانت النتيجة OK). ويمكن إضافة **تأخير (Delay)** قبل تغيير الحالة لمنع التذبذب.

ثم يُربط الـ Static Route بالكائن بالكلمة `track`: يبقى المسار في الـ Routing Table ما دام الكائن Up، ويُسحب عندما يصبح Down، فيظهر الـ Floating Static Route ذو الـ Administrative Distance الأعلى. وعندما يعود الهدف للرد يرجع المسار الأساسي تلقائياً.

**نقطة تصميم دقيقة:** يجب أن يخرج اختبار IP SLA **دائماً عبر المزود الأساسي**. فإذا انتقل الـ Default Route إلى المزود الاحتياطي، وخرج ping الاختبار عبره ونجح، لعاد المسار الأساسي ثم فشل ثم عاد... تذبذب دائم. لذلك يُضاف **Host Route ثابت** للهدف عبر العنوان التالي للمزود الأساسي، ويُحدد مصدر الاختبار بالـ Interface المتصلة بالمزود الأساسي.

ويُستخدم الكائن نفسه في مواضع أخرى: خفض أولوية HSRP (كما في الموضوع 3.5)، أو التحكم في NAT وPBR. وفي الـ Routers الحديثة تتولى منصات المراقبة وSD-WAN قياسات مشابهة بصورة مركزية، لكن IP SLA لا يزال الطريقة الأكثر شيوعاً في فروع الإنترنت المزدوج.

#### مثال عملي

R1 له مزودان: الأساسي عبر `GigabitEthernet0/0` (العنوان التالي `203.0.113.1`) والاحتياطي عبر `GigabitEthernet0/1` (العنوان التالي `192.0.2.1`). الهدف المراقب `198.51.100.10` داخل شبكة المزود الأساسي:

```text
R1(config)# ip sla 1
R1(config-ip-sla)# icmp-echo 198.51.100.10 source-interface GigabitEthernet0/0
R1(config-ip-sla-echo)# frequency 5
R1(config-ip-sla-echo)# timeout 2000
R1(config-ip-sla-echo)# exit
R1(config)# ip sla schedule 1 life forever start-time now
R1(config)# track 1 ip sla 1 reachability
R1(config-track)# delay down 10 up 30
R1(config-track)# exit
R1(config)# ip route 198.51.100.10 255.255.255.255 203.0.113.1
R1(config)# ip route 0.0.0.0 0.0.0.0 203.0.113.1 track 1
R1(config)# ip route 0.0.0.0 0.0.0.0 192.0.2.1 10
```

الاختبار كل 5 ثوانٍ، والـ Timeout ثانيتان. التأخير `down 10` يعني أن الكائن لا يسقط إلا إذا استمر الفشل 10 ثوانٍ، و`up 30` يعني انتظار 30 ثانية من النجاح المستمر قبل العودة، حتى لا نرجع إلى مزود لا يزال غير مستقر. في الأنظمة الأقدم كان الأمر `ip sla monitor` بدل `ip sla`.

التحقق (مخرجات تمثيلية):

```text
R1# show ip sla statistics 1
IPSLAs Latest Operation Statistics

IPSLA operation id: 1
        Latest RTT: 14 milliseconds
Latest operation start time: 10:15:32 UTC Tue Dec 15 2026
Latest operation return code: OK
Number of successes: 118
Number of failures: 2
Operation time to live: Forever

R1# show track 1
Track 1
  IP SLA 1 reachability
  Reachability is Up
    3 changes, last change 00:12:40
  Delay up 30 secs, down 10 secs
  Latest operation return code: OK
  Latest RTT (millisecs) 14
  Tracked by:
    Static IP Routing 0

R1# show ip route static | include 0.0.0.0
S*    0.0.0.0/0 [1/0] via 203.0.113.1
```

بعد عطل في شبكة المزود الأساسي (مع بقاء الـ Interface قائمة) تتحول النتيجة إلى `Timeout`، وبعد 10 ثوانٍ يصبح الكائن Down، فيظهر المسار `S* 0.0.0.0/0 [10/0] via 192.0.2.1`.

```mermaid
flowchart LR
    SLA["ip sla 1<br/>ping 198.51.100.10 كل 5 ثوانٍ"] --> TR{"track 1<br/>reachability"}
    TR -- "Up" --> P["المسار الأساسي AD 1<br/>via 203.0.113.1"]
    TR -- "Down" --> B["يُسحب الأساسي ويظهر العائم AD 10<br/>via 192.0.2.1"]
```

| المقارنة | Floating Static Route وحده | Static Route مع IP SLA وتتبع |
|---|---|---|
| يكتشف سقوط الـ Interface | نعم | نعم |
| يكتشف عطلاً خلف العنوان التالي | لا | نعم |
| سرعة الاكتشاف | فورية عند سقوط الـ Interface | حسب التكرار والـ Timeout والتأخير |
| حمل إضافي | لا شيء | Packets صغيرة دورية للاختبار |

#### الأخطاء الشائعة

- **نسيان `ip sla schedule`**؛ العملية موجودة لكنها لا تعمل، والكائن يبقى Down فيُسحب المسار الأساسي من البداية.
- **عدم تثبيت مسار الهدف عبر المزود الأساسي**، فيتذبذب المسار بين المزودين.
- **Administrative Distance للمسار الاحتياطي ليست أعلى** من الأساسي، فيدخلان الجدول معاً.
- **Timeout أكبر من التكرار** فيرفض الـ Router الإعداد أو يعمل بغير المتوقع.
- **اختيار هدف لا يرد على ping** أو يحجب ICMP، فيبدو المزود معطلاً دائماً.
- **الخلط بين reachability وstate** وتوقع أن تجاوز العتبة يُسقط الكائن في وضع reachability.

#### استكشاف الأعطال

1. `show ip sla configuration 1`: الهدف والمصدر والتكرار والـ Timeout، وهل الجدولة فعالة.
2. `show ip sla statistics 1`: آخر نتيجة (`OK` أو `Timeout` أو `Over threshold`) وعدادات النجاح والفشل.
3. `show track 1`: الحالة الحالية وعدد التغيرات ووقت آخر تغيير؛ تغيرات كثيرة تعني تذبذباً.
4. `show ip route 198.51.100.10`: يجب أن يكون مسار الهدف عبر المزود الأساسي دائماً.
5. `debug ip routing` أثناء اختبار التحويل لرؤية سحب المسار الأساسي وإدخال العائم، ثم `undebug all`.

#### نقاط مهمة للامتحان

نقاط للمقابلات ولامتحاني ENCOR وENARSI:

- IP SLA يولّد حركة اختبار دورية؛ ICMP echo أبسط عملياته.
- الافتراضي: التكرار 60 ثانية، والـ Timeout 5000 ميلي ثانية، والعتبة 5000 ميلي ثانية.
- السلسلة: `ip sla` ثم `ip sla schedule` ثم `track ... ip sla ... reachability` ثم `ip route ... track`.
- reachability يكون Up مع OK أو تجاوز العتبة؛ state يكون Up مع OK فقط.
- المسار المتتبَّع يُسحب عند سقوط الكائن فيظهر Floating Static Route بـ Administrative Distance أعلى.
- ثبّت مسار الهدف عبر المزود الأساسي لمنع التذبذب.

#### أسئلة مراجعة

1. لماذا لا يكفي الـ Floating Static Route وحده للتحويل إلى مزود احتياطي؟
   <details><summary>الإجابة</summary>لأنه لا يتحول إلا إذا سقطت الـ Interface أو اختفت الشبكة المتصلة؛ عطل داخل شبكة المزود مع بقاء الـ Interface قائمة يترك المسار الأساسي في الجدول.</details>
2. ضُبطت عملية IP SLA وكائن التتبع والمسار، لكن المسار الأساسي لا يظهر أبداً في الجدول. ما أول احتمال؟
   <details><summary>الإجابة</summary>نسيان `ip sla schedule`، فلا تعمل العملية ويبقى الكائن Down، فيُسحب المسار المرتبط به.</details>
3. ما الفرق بين `reachability` و`state` في كائن التتبع؟
   <details><summary>الإجابة</summary>reachability يعتبر النتيجة ناجحة إذا رد الهدف حتى لو تجاوز العتبة، وstate يعتبرها ناجحة فقط إذا كانت OK دون تجاوز العتبة.</details>
4. لماذا يُضاف Host Route لهدف الاختبار عبر المزود الأساسي؟
   <details><summary>الإجابة</summary>حتى لا يخرج اختبار ping عبر المزود الاحتياطي بعد التحويل فينجح ويعيد المسار الأساسي خطأً، فيتذبذب المسار.</details>
5. ما فائدة `delay down 10 up 30` في كائن التتبع؟
   <details><summary>الإجابة</summary>تمنع التذبذب: لا يسقط الكائن إلا بعد 10 ثوانٍ من الفشل المستمر، ولا يعود إلا بعد 30 ثانية من النجاح المستمر.</details>
6. ما القيم الافتراضية لتكرار عملية IP SLA ومهلتها؟
   <details><summary>الإجابة</summary>التكرار 60 ثانية، والـ Timeout 5000 ميلي ثانية.</details>

#### اللابات وبنك الأسئلة

لا يوجد بنك أسئلة لهذا الموضوع القديم. الـ Labs المرتبطة في المستودع، والأقسام الحالية القريبة:

- [القسم 3.3.d: الـ Floating Static Route](03-ip-connectivity.md#topic-3.3.d) و[القسم 3.5: بروتوكولات FHRP مع التتبع](03-ip-connectivity.md#topic-3.5).
- [Lab 16-03: أدوات الاستكشاف وIP SLA](../../../ccna/16-network-troubleshooting/labs/ccna-lab-16-03-tools-sla-ticketing/README.md) — المستوى المتوسط.
- [Lab 09-03: استكشاف أعطال التحويل في الـ Static Routes](../../../ccna/09-static-routing/labs/ccna-lab-09-03-static-failover-troubleshooting/README.md) — المستوى المتقدم.
- [Lab ENCOR 20-01: التحويل بـ IP SLA وNetFlow والقياس](../../../ccnp-enterprise/encor/20-network-assurance/labs/encor-lab-20-01-assurance-netflow-sla-telemetry/README.md) — المستوى المتقدم.
- [Lab ENARSI 09-01: خدمات البنية التحتية والأمان](../../../ccnp-enterprise/enarsi/09-infrastructure-services-and-security/labs/enarsi-lab-09-01-infrastructure-services/README.md) — المستوى المتقدم.

<a id="legacy-boot-password-recovery"></a>
### L3.7 — إقلاع الراوتر وROMMON وسجل الإعداد واستعادة كلمة المرور وإدارة صور IOS (Boot process, configuration register, password recovery and IOS image management)

#### الشرح

> **من المنهج السابق:** كانت «صيانة الأجهزة» بنداً صريحاً في ICND1 100-105 وCCNA 200-125: ترقية IOS واستعادته (SCP وFTP وTFTP والتحقق بـ MD5)، واستعادة كلمة المرور وسجل الإعداد، وإدارة نظام الملفات، وتفضيلات الإقلاع. في 200-301 v1.1 بقيت قدرات TFTP وFTP في الموضوع 4.9 دون إجراءات الإقلاع والاستعادة؛ لكنها من أكثر أسئلة المقابلات العملية شيوعاً.

**ذواكر الـ Router الأربع:**

- **ROM:** فيها برنامج الفحص الذاتي **POST** وبرنامج الإقلاع **Bootstrap** ونظام الطوارئ **ROMMON**.
- **Flash:** ذاكرة دائمة فيها **صورة نظام IOS** وملفات أخرى.
- **NVRAM:** ذاكرة دائمة صغيرة فيها **ملف الإعداد المحفوظ (startup-config)** وقيمة **سجل الإعداد** في المنصات الكلاسيكية.
- **RAM:** ذاكرة مؤقتة (متطايرة) فيها IOS أثناء التشغيل و**الإعداد الجاري (running-config)** والـ Routing Tables وARP والمخازن.

**تسلسل الإقلاع:**

1. **POST** يفحص الـ Hardware.
2. **Bootstrap** يقرأ **سجل الإعداد (Configuration register)** ليعرف من أين يُقلع.
3. **البحث عن IOS:** إذا كان **حقل الإقلاع (Boot field)**، وهو آخر رقم ست عشري في السجل، يساوي 0 دخل الـ Router ROMMON. وإذا كان 1 حمّل أول صورة في Flash (أو صورة الإقلاع المحدودة في ROM في المنصات القديمة جداً). وإذا كان من 2 إلى F، قرأ أوامر `boot system` من ملف الإعداد المحفوظ بالترتيب، فإذا لم توجد حمّل **أول صورة صالحة في Flash**، فإذا فشل حاول الإقلاع من الشبكة عبر TFTP، وأخيراً يدخل ROMMON.
4. **فك ضغط IOS في RAM** وتشغيله.
5. **تحميل الإعداد:** يقرأ IOS ملف startup-config من NVRAM إلى RAM ليصبح running-config، **إلا إذا كان البت 6 (القيمة `0x0040`) في السجل مفعلاً** فيتجاهله. وإذا لم يجد إعداداً عرض **حوار الإعداد الأولي (Setup dialog)**.

**قيم سجل الإعداد الشائعة:**

| القيمة | حقل الإقلاع | تجاهل NVRAM؟ | الاستخدام |
|---|---|---|---|
| `0x2102` | 2 (عادي) | لا | القيمة الافتراضية للتشغيل العادي |
| `0x2142` | 2 (عادي) | نعم (البت 6) | استعادة كلمة المرور |
| `0x2100` | 0 | — | الإقلاع إلى ROMMON |

وفي `0x2102` نفسها البت 8 (`0x0100`) يعطل مفعول مفتاح Break بعد اكتمال الإقلاع، والبت 13 (`0x2000`) يجعل الـ Router يعود إلى البرنامج الافتراضي إذا فشل الإقلاع من الشبكة. وسرعة الـ Console Port مع هذه القيم 9600 bps.

**استعادة كلمة المرور (Password recovery):** الفكرة أن تجعل الـ Router يُقلع **متجاهلاً** الإعداد المحفوظ دون حذفه، فتدخل بلا كلمة مرور، ثم تنسخ الإعداد إلى الذاكرة يدوياً وتغير كلمة المرور. ولأن الإجراء يحتاج إلى الوصول الفعلي إلى الـ Console Port وإعادة تشغيل الجهاز، فإن **الأمن الفيزيائي** هو الحماية الحقيقية. ويمكن تعطيل الإجراء بالأمر `no service password-recovery`، فيصبح الخيار الوحيد عند الضغط على Break هو مسح الإعداد بالكامل.

وفي الـ Catalyst Switches الكلاسيكية تُطبَّق الفكرة نفسها بطريقة مختلفة: يُضغط زر **Mode** أثناء التشغيل للوصول إلى موجّه `switch:`، ثم `flash_init` ثم إعادة تسمية `config.text` حتى لا يُقرأ، ثم الإقلاع.

**إدارة صور IOS:** اسم الصورة يحمل معلومات، مثلاً `c2900-universalk9-mz.SPA.157-3.M8.bin`: المنصة `c2900`، ومجموعة الميزات `universalk9` (والحرفان `k9` يعنيان دعم التشفير القوي)، و`mz` تعني أنها مضغوطة وتعمل من RAM، و`SPA` تعني أنها موقعة رقمياً، ثم الإصدار 15.7(3)M8. خطوات الترقية: التحقق من المساحة بـ `show flash:`، ثم النسخ بـ `copy tftp: flash:` (أو SCP أو FTP)، ثم التحقق من السلامة بـ `verify /md5`، ثم ضبط `boot system flash:<file>`، ثم الحفظ وإعادة التشغيل. وفي منصات IOS XE الحديثة (مثل ISR 4000 وCatalyst 9000) يوجد إضافة إلى ذلك **وضع التثبيت (Install mode)** الذي يُقلع من ملف `packages.conf` بدل ملف `.bin` واحد.

**الـ Backup والاستعادة:** `copy running-config tftp:` أو إلى Flash. تذكّر أن النسخ **إلى** running-config **يدمج** الأوامر مع الإعداد الحالي ولا يستبدله؛ للاستبدال الكامل يُستخدم `configure replace`.

#### مثال عملي

استعادة كلمة المرور على Router من طراز ISR (المسار الكامل):

```text
! 1) أعد تشغيل الراوتر واضغط Break من برنامج الطرفية خلال أول 60 ثانية
rommon 1 > confreg 0x2142
rommon 2 > reset

! 2) يُقلع دون إعداد؛ أجب no على حوار الإعداد
Would you like to enter the initial configuration dialog? [yes/no]: no
Router> enable
Router# copy startup-config running-config
Destination filename [running-config]?
R1# configure terminal
R1(config)# enable secret CHANGE_ME_LAB_ONLY
R1(config)# interface GigabitEthernet0/0
R1(config-if)# no shutdown
R1(config-if)# exit
R1(config)# config-register 0x2102
R1(config)# end
R1# copy running-config startup-config
R1# show version | include register
Configuration register is 0x2142 (will be 0x2102 at next reload)
```

لاحظ أن الموجّه تغير من `Router` إلى `R1` بعد النسخ، لأن الـ Hostname جاء من الإعداد المحفوظ. وإعادة `0x2102` **قبل** الحفظ وإعادة التشغيل هي الخطوة الأكثر نسياناً.

ترقية صورة IOS (مخرجات تمثيلية مختصرة):

```text
R1# show flash: | include bin|available
2  106938648 Mar 3 2026 08:11:20 +00:00 c2900-universalk9-mz.SPA.157-3.M8.bin
146112512 bytes available (110592000 bytes used)
R1# copy tftp://192.168.10.50/c2900-universalk9-mz.SPA.157-3.M9.bin flash:
R1# verify /md5 flash:c2900-universalk9-mz.SPA.157-3.M9.bin
R1# configure terminal
R1(config)# no boot system
R1(config)# boot system flash:c2900-universalk9-mz.SPA.157-3.M9.bin
R1(config)# boot system flash:c2900-universalk9-mz.SPA.157-3.M8.bin
R1(config)# end
R1# copy running-config startup-config
R1# reload
```

نضع الصورة الجديدة أولاً والقديمة احتياطاً ثانياً، فإذا فشلت الجديدة حاول الـ Router القديمة قبل الوصول إلى ROMMON. ونقارن ناتج `verify /md5` بالبصمة المنشورة مع الصورة.

```mermaid
flowchart TD
    A["POST"] --> B["Bootstrap يقرأ سجل الإعداد"]
    B -->|"حقل الإقلاع 0"| R["ROMMON"]
    B -->|"حقل الإقلاع 2-F"| C{"أوامر boot system؟"}
    C -->|"نعم"| D["تحميل الصورة المحددة"]
    C -->|"لا"| E["أول صورة صالحة في Flash"]
    D --> F{"البت 6 مفعّل؟"}
    E --> F
    F -->|"نعم 0x2142"| G["تجاهل startup-config"]
    F -->|"لا 0x2102"| H["تحميل startup-config"]
```

#### الأخطاء الشائعة

- **نسيان إعادة السجل إلى `0x2102`**؛ في كل إعادة تشغيل لاحقة يُقلع الـ Router بلا إعداد ويبدو كأنه فقد كل شيء.
- **نسخ running-config إلى startup-config قبل** `copy startup-config running-config`، فيُمحى الإعداد المحفوظ بإعداد فارغ.
- **ترك الـ Interfaces معطلة** بعد الاستعادة دون فحصها بـ `show ip interface brief`.
- **الظن أن النسخ إلى running-config يستبدل الإعداد**؛ هو دمج فقط.
- **حذف الصورة القديمة قبل التحقق من الجديدة**، أو نسخ صورة دون `verify /md5`.
- **أمر `boot system` باسم ملف فيه خطأ إملائي**؛ يتجاوزه الـ Router وقد ينتهي في ROMMON.

#### استكشاف الأعطال

1. الـ Router يعرض `rommon 1 >` عند كل إقلاع: افحص السجل بالأمر `confreg` دون معامل؛ إذا كان حقل الإقلاع 0 فغيّره إلى `0x2102`. وإذا لم توجد صورة صالحة، فاستخدم `dir flash:` ثم `boot flash:<file>`، أو أدوات النقل من ROMMON مثل `tftpdnld` في المنصات التي تدعمها.
2. الـ Router يُقلع دائماً إلى حوار الإعداد: `show version | include register`؛ القيمة `0x2142` هي السبب غالباً. وإذا كانت `0x2102` فتحقق بـ `show startup-config` من وجود الإعداد أصلاً.
3. `show version`: اسم الصورة الفعلية، وسبب آخر إعادة تشغيل، وقيمة السجل الحالية والقادمة.
4. `show bootvar` في الـ Router (و`show boot` في الـ Switches) أو `show running-config | include boot` لرؤية ترتيب أوامر الإقلاع.
5. عند فشل النسخ عبر TFTP: الاتصال بالـ Server، والمساحة الحرة في Flash، واسم الملف الدقيق.

#### نقاط مهمة للامتحان

نقاط شائعة في المقابلات وفي العمل اليومي، وليست من أهداف 200-301 الحالية:

- ترتيب الإقلاع: POST ثم Bootstrap ثم البحث عن IOS ثم تحميل الإعداد.
- `0x2102` عادي، و`0x2142` يتجاهل NVRAM (للاستعادة)، و`0x2100` يُقلع إلى ROMMON.
- الاستعادة: Break خلال 60 ثانية، `confreg 0x2142`، `reset`، ثم `copy startup-config running-config`، وتغيير كلمة المرور، و`config-register 0x2102`، والحفظ.
- النسخ إلى running-config دمج؛ و`configure replace` للاستبدال.
- الترقية: `show flash:` ثم `copy tftp: flash:` ثم `verify /md5` ثم `boot system`.
- `no service password-recovery` يمنع الاستعادة دون مسح الإعداد.

#### أسئلة مراجعة

1. ما الفرق بين القيمتين `0x2102` و`0x2142`؟
   <details><summary>الإجابة</summary>كلتاهما تقلع IOS بطريقة عادية، لكن `0x2142` تفعّل البت 6 (`0x0040`) فيتجاهل الـ Router startup-config في NVRAM.</details>
2. أكملت الاستعادة ونسيت أمر `config-register 0x2102`. ماذا يحدث بعد أسبوع عند انقطاع الكهرباء؟
   <details><summary>الإجابة</summary>يُقلع الـ Router متجاهلاً الإعداد المحفوظ ويعرض حوار الإعداد، فتنقطع خدماته رغم أن الإعداد لا يزال في NVRAM.</details>
3. لماذا نكتب `copy startup-config running-config` لا العكس أثناء الاستعادة؟
   <details><summary>الإجابة</summary>لأن الإعداد الحقيقي محفوظ في NVRAM والإعداد الجاري فارغ؛ النسخ بالعكس يكتب الإعداد الفارغ فوق المحفوظ ويضيعه.</details>
4. ماذا يفعل الـ Router إذا لم يجد أي أمر `boot system` وحقل الإقلاع 2؟
   <details><summary>الإجابة</summary>يحمّل أول صورة IOS صالحة في Flash، فإن لم يجد حاول الإقلاع من الشبكة، ثم يدخل ROMMON.</details>
5. لماذا نضيف أمرين `boot system` عند الترقية، الجديد ثم القديم؟
   <details><summary>الإجابة</summary>حتى إذا فشل تحميل الصورة الجديدة يحاول الـ Router القديمة تلقائياً بدل الانتهاء في ROMMON.</details>
6. ماذا يعني الحرفان `k9` في اسم صورة IOS؟
   <details><summary>الإجابة</summary>أن الصورة تدعم التشفير القوي، مثل SSH وIPsec.</details>

#### اللابات وبنك الأسئلة

لا يوجد بنك أسئلة لهذا الموضوع القديم. الـ Labs المرتبطة في المستودع، والأقسام الحالية القريبة:

- [Lab 20-03: أعطال الإقلاع والاستعادة وسجل الإعداد](../../../ccna/20-router-fundamentals/labs/ccna-lab-20-03-boot-and-recovery-faults/README.md) — المستوى المتقدم.
- [Lab 20-02: الـ Backup والاستعادة والتراجع](../../../ccna/20-router-fundamentals/labs/ccna-lab-20-02-config-backup-restore-rollback/README.md) — المستوى المتوسط.
- [Lab 15-02: أرشيف الإعداد ودورة حياة صورة IOS](../../../ccna/15-device-management/labs/ccna-lab-15-02-config-archive-image-lifecycle/README.md) — المستوى المتوسط.
- [القسم 4.9: TFTP وFTP](04-ip-services.md#topic-4.9) و[القسم 5.3: كلمات المرور المحلية](05-security-fundamentals.md#topic-5.3) في هذا الكتاب.
- [وحدة CCNA 20: أساسيات الـ Router](../../../ccna/20-router-fundamentals/README.md).

<a id="legacy-ios-licensing"></a>
### L3.8 — ترخيص Cisco IOS: من مفاتيح PAK إلى الترخيص الذكي (Cisco IOS licensing)

#### الشرح

> **من المنهج السابق:** كان هدف إدارة ملفات IOS في ICND1 100-101 وCCNA 200-120 يشمل «الـ License: عرض الـ License وتغييره» (`show license` وتغيير الـ Package)، ثم بقي الـ Licensing في 200-125 بنداً ضمن «ضبط إدارة الأجهزة والتحقق منها». خرج الموضوع مع 200-301، ولم يحل محله هدف آخر، لكن الـ License اليوم جزء أساسي من تشغيل أي جهاز Cisco حديث. يقدم هذا القسم الصورة المفاهيمية؛ والتفاصيل الدقيقة تتغير مع الإصدارات، فارجع دائماً إلى وثائق إصدار جهازك.

**لماذا الـ License؟** الجهاز الواحد يستطيع تقنياً تشغيل ميزات كثيرة (توجيه متقدم، تشفير، اتصالات صوتية، أمان)، وCisco تبيع هذه القدرات منفصلة. تطورت طريقة ضبط ذلك عبر أربع مراحل:

**1) صور منفصلة لكل مجموعة ميزات (قبل IOS 15):** كانت توجد صورة IOS مختلفة لكل مستوى، مثل IP Base وAdvanced IP Services وAdvanced Enterprise Services. للحصول على ميزة إضافية كان عليك تنزيل صورة أخرى وتثبيتها.

**2) الصورة الموحدة مع Packages التقنية والـ License بـ PAK (IOS 15 على Routers ISR G2، مثل سلاسل 1900 و2900 و3900):** صورة واحدة **عالمية (Universal)** فيها كل الميزات، وتُفتح **Packages التقنية (Technology packages)** بالـ Licenses:

| الـ Package | المحتوى العام |
|---|---|
| `ipbasek9` | الأساس: التوجيه والخدمات الأساسية؛ مفعّلة دائماً |
| `securityk9` | الأمان: IPsec VPN والـ Firewall في IOS وغيرهما |
| `uck9` | الاتصالات الموحدة: الصوت والفيديو |
| `datak9` | ميزات البيانات المتقدمة مثل MPLS |

الـ License مربوط بـ **المعرّف الفريد للجهاز UDI (Unique Device Identifier)**، وهو رقم المنتج (PID) مع الرقم التسلسلي (SN). الخطوات: تشتري **مفتاح تفعيل المنتج PAK (Product Activation Key)**، وتدخله مع UDI في بوابة تسجيل الـ Licenses لدى Cisco، فتحصل على **ملف License** (`.lic`) لا يعمل إلا على هذا الجهاز، ثم تثبته بالأمر `license install` وتعيد التشغيل. وكانت هناك أيضاً Licenses **تقييم (Evaluation)** أو **حق الاستخدام (Right-to-Use, RTU)**: تُفعّل الـ Package بالأمر `license boot module ... technology-package ...` مع قبول اتفاقية الاستخدام (EULA)، فتعمل مؤقتاً (60 يوماً في تقييم ISR G2) على أساس الثقة، دون ملف من Cisco.

**3) الـ License الذكي (Smart Licensing):** بدل ملفات مربوطة بجهاز بعينه، تُحفظ الـ Licenses في **حساب ذكي (Smart Account)** لدى Cisco، مقسم إلى **حسابات افتراضية (Virtual Accounts)** (لكل فرع أو قسم مثلاً)، وتُدار من بوابة **Cisco Smart Software Manager (CSSM)**. يُسجَّل الجهاز مرة واحدة برمز **Token** من الحساب الافتراضي، ثم يُبلغ دورياً عن الـ Licenses التي يستهلكها، فتصبح الـ Licenses **مجمّعة (Pooled)** يمكن نقلها بين الأجهزة. وللشبكات التي لا تتصل بالإنترنت يوجد Server محلي (كان يُسمى **Satellite**، ثم **Smart Software Manager On-Prem**).

**4) الـ License الذكي القائم على الـ Policy (Smart Licensing Using Policy, SLP):** تطوير لاحق في IOS XE، بدءاً من الإصدار 17.3.2 (17.3.2a في بعض المنصات). يلغي حالتي «التسجيل» و«التقييم»: الجهاز يعمل بالـ Licenses المطلوبة فوراً، ثم يُرسل **تقارير استخدام** بحسب **Policy** تحدد متى يلزم الإبلاغ. ويمكن الإبلاغ مباشرة إلى CSSM، أو عبر Server محلي، أو عبر Controller مثل Catalyst Center، أو يدوياً بملفات للشبكات المعزولة.

وفي الـ Catalyst 9000 Switches مثلاً يتكون الـ License عادة من مستويين: **License للشبكة (Network Essentials أو Network Advantage)** وهو دائم، و**اشتراك زمني** إضافي لميزات الإدارة المركزية والتحليل (عُرف باسم DNA Essentials أو DNA Advantage، وتغيرت تسمياته مع الزمن).

#### مثال عملي

عرض الـ License على Router من طراز ISR G2 وتفعيل الـ Package الخاصة بالأمان (مخرجات تمثيلية مختصرة):

```text
R1# show license udi
Device#  PID                SN              UDI
--------------------------------------------------------------
*0       CISCO2911/K9       FTX0000A0AA     CISCO2911/K9:FTX0000A0AA

R1# configure terminal
R1(config)# license boot module c2900 technology-package securityk9
! تُعرض اتفاقية الاستخدام ويُطلب القبول
ACCEPT? [yes/no]: yes
R1(config)# end
R1# copy running-config startup-config
R1# reload

R1# show version | begin Technology Package
Technology Package License Information for Module:'c2900'

-----------------------------------------------------------------
Technology    Technology-package           Technology-package
              Current       Type           Next reboot
------------------------------------------------------------------
ipbase        ipbasek9      Permanent      ipbasek9
security      securityk9    EvalRightToUse securityk9
uc            None          None           None
data          None          None           None
```

لاحظ أن الـ Package لا تعمل إلا **بعد إعادة التشغيل**، وأن نوعها `EvalRightToUse`، أي تقييم مؤقت. لتحويلها إلى دائمة يُثبت ملف الـ License المشترى بالأمر `license install flash:<file>.lic` فيصبح النوع `Permanent`. وفي الأجهزة الحديثة بالـ License الذكي تُستخدم أوامر مثل `show license summary` و`show license status` و`show license usage`.

| المرحلة | أين يُحفظ الـ License؟ | مربوط بجهاز؟ | التفعيل | مثال منصات |
|---|---|---|---|---|
| صور منفصلة | لا License؛ صورة مختلفة | — | تثبيت صورة أخرى | ما قبل IOS 15 |
| PAK وملف `.lic` | ملف على Flash | نعم (UDI) | `license install` وإعادة تشغيل | ISR G2 |
| RTU / التقييم | لا ملف؛ قبول EULA | — | `license boot module` | ISR G2 وأوائل ISR 4000 |
| الـ License الذكي | الحساب الذكي في CSSM | لا، مجمّع | تسجيل بـ Token | IOS XE 16.x |
| الـ License القائم على الـ Policy | CSSM مع تقارير استخدام | لا | يعمل فوراً ثم يُبلغ | IOS XE 17.x |

#### الأخطاء الشائعة

- **توقع تفعيل الـ Package فوراً** بعد الأمر دون إعادة تشغيل في ISR G2.
- **ترك License من نوع التقييم يعمل في الإنتاج** حتى تنتهي مدته.
- **نقل ملف `.lic` إلى جهاز آخر**؛ لا يعمل لأنه مربوط بـ UDI.
- **الخلط بين اسم الـ Package والميزة**: IPsec يحتاج `securityk9`، والصوت يحتاج `uck9`.
- **الظن أن صورة IOS بدون k9 تدعم SSH أو IPsec**؛ ميزات التشفير تحتاج صورة k9 أولاً.
- **عزل جهاز بالـ License الذكي عن الإنترنت** دون Server محلي أو إبلاغ يدوي، فتظهر رسائل عدم الامتثال.

#### استكشاف الأعطال

1. `show version`: جدول الـ Technology Packages الحالي والقادم بعد إعادة التشغيل.
2. `show license` و`show license feature` في IOS 15: نوع كل License (Permanent أو Evaluation) والمدة المتبقية.
3. `show license udi` للحصول على UDI الصحيح عند طلب ملف الـ License.
4. في IOS XE: `show license summary` و`show license status` لحالة الاتصال بـ CSSM ونتيجة آخر إبلاغ.
5. ميزة لا تقبل أوامرها (مثل `crypto` غير معروف): افحص صورة k9 والـ Package `securityk9` قبل البحث عن خطأ في الإعداد.

#### نقاط مهمة للامتحان

نقاط مفاهيمية للمقابلات وللعمل الميداني، وليست من أهداف 200-301:

- IOS 15 على ISR G2: صورة موحدة وPackages تقنية (`ipbasek9` و`securityk9` و`uck9` و`datak9`) تُفتح بالـ Licenses.
- PAK يتحول إلى ملف License مربوط بـ UDI (PID + SN)، ويُثبت بـ `license install`.
- التقييم أو RTU يُفعّل بقبول EULA ويعمل مؤقتاً، وتفعيل الـ Package يحتاج إلى إعادة تشغيل.
- الـ License الذكي: حساب ذكي وحسابات افتراضية في CSSM، وتسجيل بـ Token، وLicenses مجمّعة غير مربوطة بجهاز.
- الـ License القائم على الـ Policy يلغي التسجيل والتقييم ويعتمد على تقارير الاستخدام.

#### أسئلة مراجعة

1. ما الفرق الجوهري بين PAK License والـ License الذكي؟
   <details><summary>الإجابة</summary>PAK License ينتج ملفاً مربوطاً بالـ UDI لجهاز واحد، بينما الـ License الذكي يحفظ الـ Licenses في حساب مركزي مجمّع يمكن توزيعه على الأجهزة دون ربط ثابت.</details>
2. ما مكونا UDI؟
   <details><summary>الإجابة</summary>رقم المنتج (PID) والرقم التسلسلي (SN).</details>
3. فعّلت الـ Package `securityk9` بأمر `license boot module` لكن أوامر IPsec لا تعمل بعد. لماذا؟
   <details><summary>الإجابة</summary>لأن الـ Package لا تُفعَّل إلا بعد حفظ الإعداد وإعادة تشغيل الـ Router.</details>
4. أي Technology Package تحتاجها لتشغيل IPsec VPN على Router من طراز ISR G2؟
   <details><summary>الإجابة</summary>`securityk9`.</details>
5. ما الذي ألغاه الـ License القائم على الـ Policy مقارنة بالـ License الذكي الأول؟
   <details><summary>الإجابة</summary>ألغى خطوتي التسجيل الإلزامي ووضع التقييم؛ يعمل الجهاز بالـ Licenses فوراً ثم يرسل تقارير الاستخدام حسب الـ Policy.</details>
6. ما دور الحسابات الافتراضية داخل الحساب الذكي؟
   <details><summary>الإجابة</summary>تقسيم الـ Licenses والأجهزة داخل المؤسسة حسب الفروع أو الأقسام أو المشاريع، ولكل حساب افتراضي رموز تسجيل خاصة به.</details>

#### اللابات وبنك الأسئلة

لا يوجد بنك أسئلة لهذا الموضوع القديم. الأقرب إليه في المستودع:

- [Lab 15-02: أرشيف الإعداد ودورة حياة صورة IOS](../../../ccna/15-device-management/labs/ccna-lab-15-02-config-archive-image-lifecycle/README.md) — المستوى المتوسط، ويتناول الـ License ضمن دورة حياة الصورة.
- [وحدة CCNA 20: أساسيات الـ Router](../../../ccna/20-router-fundamentals/README.md) لأوامر `show version` و`show license`.
- [القسم L3.7: الإقلاع وإدارة صور IOS](#legacy-boot-password-recovery) في هذا الجزء.
- [القسم 1.1.a: الـ Routers](01-network-fundamentals.md#topic-1.1.a) في هذا الكتاب.

<a id="legacy-apic-em"></a>
### L3.9 — وحدة التحكم APIC-EM وأداة Path Trace وما حل محلهما (APIC-EM and Path Trace, replaced by DNA Center / Catalyst Center)

#### الشرح

> **من المنهج السابق:** أدخل امتحان CCNA 200-125 لأول مرة موضوع البرمجة الشبكية في المؤسسات، ومن أهدافه «التحقق من الـ ACLs باستخدام أداة تحليل ACL في APIC-EM Path Trace». في 200-301 حلت محله مفاهيم الشبكات المعتمدة على الـ Controller في الموضوعين 6.2 و6.3، وأصبح المنتج الفعلي هو Cisco DNA Center، الذي صار اسمه **Catalyst Center**.

**APIC-EM (Application Policy Infrastructure Controller – Enterprise Module)** كان أول **SDN Controller** من Cisco موجه إلى شبكات المؤسسات (الـ Campus والفروع وWAN)، ويعمل على Server أو VM. لا تخلط بينه وبين **APIC** وحده، وهو الـ Controller في مراكز البيانات ضمن حل ACI. وميزة APIC-EM الكبرى أنه لم يشترط أجهزة جديدة ولا بروتوكول OpenFlow؛ بل كان يتعامل مع الـ Routers والـ Switches **الموجودة** عبر Interfaces **جنوبية (Southbound)** تقليدية: **CLI عبر SSH أو Telnet** و**SNMP**، ويعرض للمبرمجين والتطبيقات **Northbound REST API**.

**تطبيقاته الرئيسية:**

- **الاكتشاف (Discovery):** يمسح الشبكة انطلاقاً من جهاز بذرة عبر CDP أو نطاق عناوين، ويجمع الإعدادات والحالة.
- **المخزون والـ Topology (Inventory and Topology):** قائمة الأجهزة وإصداراتها، ورسم بياني تلقائي للشبكة.
- **التوصيل والتشغيل (Network Plug and Play, PnP):** جهاز جديد يتصل بالـ Controller عند أول تشغيل ويأخذ صورته وإعداده دون تدخل يدوي.
- **EasyQoS:** يصف المسؤول أولويات التطبيقات بلغة الأعمال، فيولّد الـ Controller الـ QoS Policies للأجهزة.
- **IWAN:** أتمتة إعداد WAN الذكي على الفروع.
- **Path Trace:** موضوع الامتحان القديم.

**أداة Path Trace:** يدخل المسؤول **عنوان المصدر** و**عنوان الوجهة**، واختيارياً **الـ Ports** و**البروتوكول**، فيحسب الـ Controller **المسار الذي ستسلكه الحركة** Hop بعد Hop اعتماداً على المعلومات التي جمعها من الأجهزة (الـ Routing Tables والـ Adjacency وغيرها)، ويرسمه على الـ Topology مع الـ Interfaces الداخلة والخارجة في كل جهاز. ومع خيار **ACL Trace (تحليل قوائم التحكم)** يفحص كل قائمة ACL مطبقة على الـ Interfaces في هذا المسار، ويبين أي سطر (ACE) **يسمح** بالتدفق أو **يمنعه**، وأين بالضبط. بدل أن يسجل المهندس الدخول إلى عشرة أجهزة ويقرأ قوائمها يدوياً، يحصل على جواب واحد: «التدفق ممنوع على R3، الـ Interface Gi0/1 الداخلة، القائمة BRANCH-IN، السطر 30». هذا جوهر ما أرادت Cisco أن يفهمه طالب CCNA: الـ Controller يرى الشبكة كلها **كنظام واحد**.

**التطور إلى DNA Center ثم Catalyst Center:** عام 2017 قدمت Cisco رؤية **الشبكة المعتمدة على النية (Intent-Based Networking)** ومنتجها **DNA Center**، الذي ورث وظائف APIC-EM ووسعها: **التصميم** (المواقع والعناوين والصور الذهبية)، و**الـ Policy** (عبر SD-Access)، و**التجهيز** (Provisioning)، و**الضمان (Assurance)** الذي يجمع القياسات ويحلل الأعطال ويقترح الحلول. وتوجد في الضمان أداة **Path Trace** نفسها بصورة أحدث. ثم أعادت Cisco تسمية المنتج إلى **Catalyst Center** عام 2023. أما APIC-EM فقد توقف تطويره وانتهى دعمه.

**المصادقة في REST API (مثال للفرق بين الجيلين):** في APIC-EM كان الـ Client يطلب **تذكرة خدمة (Service ticket)** عبر `POST /api/v1/ticket` باسم المستخدم وكلمة المرور، ثم يضع التذكرة في الـ Header `X-Auth-Token` في كل طلب لاحق. وفي DNA Center وCatalyst Center يطلب الـ Client **رمزاً (Token)** عبر `POST /dna/system/api/v1/auth/token` بمصادقة Basic، ثم يضعه في الـ Header نفسه `X-Auth-Token`. الفكرة واحدة: مصادقة أولى ثم رمز مؤقت.

#### مثال عملي

**تحليل ACL بأداة Path Trace (سيناريو):** المستخدم `10.10.20.15` في الفرع لا يستطيع الوصول إلى الـ Web Server `10.50.1.10` على الـ Port TCP 443. يدخل المهندس في Path Trace: المصدر `10.10.20.15`، والوجهة `10.50.1.10`، والبروتوكول TCP، والـ Destination Port 443، ويفعّل ACL Trace. النتيجة (تمثيلية):

| الـ Hop | الجهاز | الـ Interface الداخلة | الـ Interface الخارجة | نتيجة ACL |
|---|---|---|---|---|
| 1 | SW-ACC1 | Gi1/0/12 (VLAN 20) | Gi1/0/48 | لا توجد ACL |
| 2 | R-BR1 | Gi0/1 | Tunnel0 | `BRANCH-OUT` سطر 10: مسموح |
| 3 | R-HQ1 | Tunnel0 | Gi0/2 | `DC-IN` سطر 30: **ممنوع** |
| 4 | DC-SW1 | — | — | لم يصل التدفق |

يكفي الآن فحص السطر 30 في القائمة `DC-IN` على R-HQ1، وغالباً هو سطر `deny` أعم من اللازم وُضع قبل سطر السماح المطلوب. التحقق التقليدي المقابل على الجهاز نفسه:

```text
R-HQ1# show ip access-lists DC-IN
Extended IP access list DC-IN
    10 permit tcp 10.10.10.0 0.0.0.255 host 10.50.1.10 eq 443 (512 matches)
    20 permit tcp 10.10.0.0 0.0.255.255 host 10.50.1.20 eq 22
    30 deny ip 10.10.20.0 0.0.0.255 10.50.1.0 0.0.0.255 (37 matches)
    40 permit tcp 10.10.20.0 0.0.0.255 host 10.50.1.10 eq 443
```

السطر 40 لن يُطابق أبداً لأن السطر 30 يسبقه ويمنع الشبكة كلها؛ الحل نقل السماح قبل المنع.

**طلبا المصادقة في الجيلين (توضيحيان، بعناوين وثائق):**

```text
# APIC-EM
POST https://192.0.2.20/api/v1/ticket
Content-Type: application/json
{"username": "netops", "password": "CHANGE_ME_LAB_ONLY"}
-> {"response": {"serviceTicket": "ST-0000-example", ...}, "version": "1.0"}

# DNA Center / Catalyst Center
POST https://192.0.2.30/dna/system/api/v1/auth/token
Authorization: Basic <base64 of netops:CHANGE_ME_LAB_ONLY>
-> {"Token": "eyJ0eXAi...example"}

# في كل طلب لاحق للجيلين:
X-Auth-Token: <ticket or token>
```

```mermaid
flowchart TB
    APP["تطبيقات ونصوص برمجية"] -- "Northbound REST API" --> C["APIC-EM<br/>ثم DNA Center / Catalyst Center"]
    C -- "Southbound: CLI عبر SSH وSNMP<br/>(ولاحقاً NETCONF وغيرها)" --> R1["راوترات"]
    C --> S1["سويتشات"]
    C --> W1["وحدات تحكم لاسلكية"]
```

| المقارنة | APIC-EM | DNA Center / Catalyst Center |
|---|---|---|
| الفترة | منتصف العقد الثاني من القرن | من 2017 حتى اليوم |
| الفلسفة | SDN Controller بتطبيقات منفصلة | شبكة معتمدة على النية: تصميم وPolicy وتجهيز وضمان |
| Path Trace | تطبيق مستقل مع ACL Trace | ضمن الضمان (Assurance) |
| مصادقة API | تذكرة عبر `/api/v1/ticket` | رمز عبر `/dna/system/api/v1/auth/token` |
| الحالة | انتهى تطويره ودعمه | المنتج الحالي |

#### الأخطاء الشائعة

- **الخلط بين APIC وAPIC-EM**: الأول لمراكز البيانات (ACI)، والثاني للمؤسسات.
- **الظن أن APIC-EM احتاج OpenFlow أو أجهزة جديدة**؛ كان يدير الأجهزة الموجودة عبر CLI وSNMP.
- **الظن أن Path Trace يرسل حركة حقيقية** دائماً؛ أساسه تحليل المعلومات التي جمعها الـ Controller، فإذا كانت قديمة أو ناقصة جاءت النتيجة ناقصة.
- **نسيان تحديد الـ Port والبروتوكول** في Path Trace؛ تحليل ACL الموسعة يحتاجهما ليعطي نتيجة دقيقة.
- **الظن أن الـ Northbound API تتحدث مع الأجهزة**؛ الـ Northbound API بين التطبيقات والـ Controller، والـ Southbound API بين الـ Controller والأجهزة.

#### استكشاف الأعطال

1. إذا لم يظهر جهاز في الـ Topology: تحقق من بيانات الدخول عبر SSH وSNMP التي أُعطيت للـ Controller، ومن وصول الـ Controller إلى عنوان إدارة الجهاز.
2. إذا توقف Path Trace عند Hop دون سبب: الجهاز التالي ربما غير مُدار في الـ Controller، أو بياناته لم تُجمع بعد؛ أعد المزامنة (Resync).
3. إذا ظهر «ممنوع» على قائمة ما: افحص الترتيب بالأمر `show ip access-lists` على الجهاز، وعدادات المطابقة.
4. في API: الرد `401` يعني غالباً تذكرة أو رمزاً منتهياً أو غير موجود في الـ Header `X-Auth-Token`.
5. قارن نتيجة الـ Controller بالأدوات التقليدية: `traceroute` من المصدر و`show ip route` على كل Hop.

#### نقاط مهمة للامتحان

نقاط للمقابلات وخلفية لموضوعات الأتمتة في 200-301 وENCOR:

- APIC-EM أول SDN Controller من Cisco للمؤسسات؛ جنوبياً CLI وSNMP، وشمالياً REST API.
- Path Trace يرسم مسار تدفق بين مصدر ووجهة، ومع ACL Trace يحدد القائمة والسطر الذي يسمح أو يمنع.
- حل محله Cisco DNA Center (2017)، الذي صار اسمه Catalyst Center، ضمن مفهوم الشبكة المعتمدة على النية.
- المصادقة: تذكرة `serviceTicket` في APIC-EM، ورمز `Token` في DNA Center، وكلاهما في الـ Header `X-Auth-Token`.
- APIC (بلا EM) هو ACI Controller لمراكز البيانات.

#### أسئلة مراجعة

1. ما الذي جعل APIC-EM قابلاً للتطبيق على الشبكات القائمة دون تغيير أجهزتها؟
   <details><summary>الإجابة</summary>استخدامه Southbound APIs تقليدية (CLI عبر SSH أو Telnet وSNMP) بدل اشتراط OpenFlow أو أجهزة جديدة.</details>
2. ما المدخلات المطلوبة لأداة Path Trace، وما الذي يضيفه ACL Trace؟
   <details><summary>الإجابة</summary>عنوانا المصدر والوجهة، واختيارياً الـ Ports والبروتوكول. ويضيف ACL Trace تحليل كل قائمة تحكم على المسار وتحديد السطر الذي يسمح بالتدفق أو يمنعه.</details>
3. أظهر Path Trace منعاً عند السطر 30، والسماح المطلوب في السطر 40 من القائمة نفسها. ما المشكلة وما الحل؟
   <details><summary>الإجابة</summary>القائمة تُقرأ من الأعلى ويتوقف التطابق عند أول سطر مطابق، فالسطر 30 يمنع قبل أن يصل التدفق إلى السطر 40. الحل وضع سطر السماح قبل سطر المنع.</details>
4. ما المنتج الذي حل محل APIC-EM، وما اسمه الحالي؟
   <details><summary>الإجابة</summary>Cisco DNA Center، واسمه الحالي Catalyst Center.</details>
5. ما الفرق بين الـ Northbound API والـ Southbound API في الـ Controller؟
   <details><summary>الإجابة</summary>الشمالية بين الـ Controller والتطبيقات أو النصوص البرمجية (REST API عادة)، والجنوبية بين الـ Controller وأجهزة الشبكة (CLI وSNMP وNETCONF وغيرها).</details>
6. كيف يثبت الـ Client هويته في طلبات REST المتتالية لـ DNA Center؟
   <details><summary>الإجابة</summary>يطلب رمزاً من `/dna/system/api/v1/auth/token` بمصادقة Basic، ثم يرسله في الـ Header `X-Auth-Token` مع كل طلب لاحق.</details>

#### اللابات وبنك الأسئلة

لا يوجد بنك أسئلة لهذا الموضوع القديم. الأقرب إليه في الكتاب والمستودع:

- [القسم 6.2: مقارنة الشبكات التقليدية بالمعتمدة على الـ Controller](06-automation-and-programmability.md#topic-6.2) و[القسم 6.3.b: الـ Northbound APIs والـ Southbound APIs](06-automation-and-programmability.md#topic-6.3.b) و[القسم 5.6: الـ ACLs](05-security-fundamentals.md#topic-5.6).
- [Lab 17-05: مستويات الـ Controller والـ Northbound APIs والـ Southbound APIs](../../../ccna/17-automation-and-programmability/labs/ccna-lab-17-05-controller-nbi-sbi-planes/README.md) — المستوى الأساسي.
- [Lab 13-03: صيد أعطال قوائم التحكم](../../../ccna/13-access-control-lists/labs/ccna-lab-13-03-acl-fault-hunt/README.md) — المستوى المتقدم.
- [وحدة CCNA 17: الأتمتة والبرمجة الشبكية](../../../ccna/17-automation-and-programmability/README.md).
