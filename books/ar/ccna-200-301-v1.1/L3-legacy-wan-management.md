## موضوعات من المناهج السابقة: الشبكات الواسعة وإدارة الأجهزة (Legacy topics: WAN and device management)

يجمع هذا الجزء موضوعات كانت مقررة في مناهج CCNA السابقة، ثم حُذفت من الامتحان الحالي **200-301 v1.1**؛ فهي **ليست من أهداف الامتحان الحالي** ولن تُسأل عنها فيه مباشرة. حين حلّ امتحان 200-301 في 24 فبراير 2020 محل امتحان CCNA Routing and Switching بإصداره الثالث (200-125، ومعه الامتحانان المنفصلان ICND1 100-105 وICND2 200-105)، أعادت Cisco ترتيب المنهج: خرجت الروابط التسلسلية (Serial) وبروتوكولا HDLC وPPP وPPPoE وGRE وIP SLA وإدارة التراخيص وصيانة صور IOS واستعادة كلمات المرور ووحدة التحكم APIC-EM، بعد أن كان Frame Relay قد خرج قبل ذلك مع نهاية الامتحان 200-120. لكن هذه الموضوعات تستحق الدراسة لثلاثة أسباب: أولاً، أسئلة المقابلات الوظيفية لا تزال تدور حولها كثيراً (ما الفرق بين PAP وCHAP؟ كيف تستعيد كلمة مرور راوتر؟ لماذا MTU نفق GRE هو 1476؟). ثانياً، شبكات حقيقية كثيرة تعمل بها حتى اليوم: وصلات PPPoE في خطوط DSL والألياف المنزلية والتجارية، وأنفاق GRE فوق IPsec بين الفروع، وIP SLA في كل راوتر طرفي له مزودان للإنترنت. ثالثاً، كثير منها انتقل إلى مستوى أعلى: GRE وIPsec وIP SLA في امتحان **ENCOR 350-401**، وDMVPN وتتبع الكائنات واستكشاف أعطال البنية التحتية في امتحان **ENARSI 300-410**. أما ما استُبدل فعلاً، فقد حلت Ethernet وMPLS وخدمات Metro Ethernet والإنترنت العريض والشبكات المعرّفة بالبرمجيات SD-WAN محل Frame Relay وISDN وATM، وحلت **DNA Center** (التي صار اسمها **Catalyst Center**) محل APIC-EM، وحل الترخيص الذكي (Smart Licensing) محل الترخيص بمفاتيح PAK. اقرأ كل قسم هنا على أنه خلفية مهنية وجسر نحو شهادات CCNP، لا مادة امتحانية لامتحان 200-301.

<a id="legacy-serial-hdlc-ppp"></a>
### L3.1 — الروابط التسلسلية وبروتوكولا HDLC وPPP مع المصادقة PAP وCHAP (Serial WAN links, HDLC and PPP with PAP/CHAP)

#### الشرح

> **من المنهج السابق:** كان ضبط PPP والتحقق منه واستكشاف أعطاله، مع المصادقة بـ PAP وCHAP، من أهداف ICND2 200-105 وCCNA 200-125؛ وفي 200-301 لم يبقَ منه إلا وصف عام لروابط WAN ونقطة إلى نقطة في الموضوعين 1.2.d و1.3.b.

**الرابط التسلسلي (Serial link)** هو خط مؤجر (Leased line) نقطة إلى نقطة بين موقعين، مثل T1 بسرعة 1.544 Mbps أو E1 بسرعة 2.048 Mbps، تؤجره شركة الاتصالات. في المختبر يوصل راوتران مباشرة بكابل تسلسلي متقاطع (Back-to-back)، وأحد طرفي الكابل هو **DCE (Data Circuit-terminating Equipment)** والآخر **DTE (Data Terminal Equipment)**. في الشبكة الحقيقية يكون الـ DCE هو جهاز **CSU/DSU** أو جهاز المزود، وهو الذي يولّد **إشارة التوقيت (Clocking)** التي تحدد سرعة الخط، والراوتر هو DTE. في المختبر يجب أن يولّد الراوتر الموصول بطرف DCE من الكابل التوقيت بنفسه بالأمر `clock rate 64000` مثلاً، وإلا بقي الرابط معطلاً على مستوى البروتوكول. ويعرض الأمر `show controllers serial` نوع طرف الكابل الموصول (DCE أو DTE) وسرعة التوقيت.

**بروتوكول HDLC (High-Level Data Link Control):** بروتوكول طبقة ربط بيانات معياري من ISO، لكن الإطار المعياري ليس فيه حقل يحدد بروتوكول الطبقة الثالثة المحمول. لذلك أضافت Cisco حقل **النوع (Type)** فصار **Cisco HDLC** نسخة خاصة لا تتوافق بالضرورة مع أجهزة مصنعين آخرين. وهو **التغليف الافتراضي** على واجهات Cisco التسلسلية، فلا يحتاج إلى أي ضبط، ولا يقدم مصادقة ولا تفاوضاً، ويرسل رسائل Keepalive كل 10 ثوانٍ افتراضياً.

**بروتوكول PPP (Point-to-Point Protocol):** معيار مفتوح (RFC 1661) يعمل بين أجهزة كل المصنعين، ويتكون من ثلاثة أجزاء:

- **إطار شبيه بإطار HDLC** فيه حقل بروتوكول (Protocol) يحدد ما يحمله الإطار.
- **بروتوكول التحكم في الرابط LCP (Link Control Protocol):** يفتح الرابط ويتفاوض على خصائصه: حجم الوحدة القصوى المستقبلة (MRU)، ونوع المصادقة، وضغط البيانات، واكتشاف الحلقات بـ Magic number، ومراقبة جودة الرابط، ودمج الروابط (Multilink). وإذا اختلف الطرفان على خيار إلزامي يبقى LCP غير مفتوح.
- **بروتوكولات التحكم في الشبكة NCP (Network Control Protocols):** واحد لكل بروتوكول طبقة ثالثة، مثل **IPCP** لـ IPv4 و**IPv6CP** لـ IPv6 و**CDPCP** لرسائل CDP. يتفاوض IPCP مثلاً على العناوين، ويمكنه أن يعطي الطرف الآخر عنوانه.

تمر جلسة PPP بالمراحل: إنشاء الرابط عبر LCP، ثم المصادقة (اختيارية)، ثم تفاوض NCP، ثم نقل البيانات. ومن الآثار الجانبية المعروفة أن PPP يضيف في جدول التوجيه **مساراً مضيفاً /32 متصلاً** لعنوان الطرف الآخر (ميزة `peer neighbor-route` المفعلة افتراضياً)، لذلك يعمل الاتصال أحياناً حتى لو كان الطرفان في شبكتين فرعيتين مختلفتين.

**المصادقة في PPP:**

- **PAP (Password Authentication Protocol):** مصافحة ثنائية؛ الطرف الذي يُطلب منه المصادقة يرسل اسم المستخدم وكلمة المرور **نصاً واضحاً (Clear text)** مرة واحدة عند فتح الرابط. ضعيف لأن أي التقاط للحركة يكشف كلمة المرور.
- **CHAP (Challenge Handshake Authentication Protocol):** مصافحة ثلاثية؛ الطرف المُصادِق يرسل **تحدياً (Challenge)** فيه رقم تعريف وقيمة عشوائية واسم جهازه، فيحسب الطرف الآخر بصمة **MD5** من رقم التعريف وكلمة المرور المشتركة والقيمة العشوائية ويرسلها في **رد (Response)**، فيقارنها المُصادِق ببصمته ويرسل **نجاحاً (Success)** أو **فشلاً (Failure)**. كلمة المرور لا تعبر الرابط أبداً، ويمكن تكرار التحدي دورياً أثناء الجلسة. في Cisco IOS يبحث كل راوتر في قاعدة المستخدمين المحلية عن **اسم المضيف للطرف الآخر** (Hostname)، ويجب أن تكون كلمة المرور متطابقة على الطرفين.

#### مثال عملي

R1 موصول بطرف DCE من الكابل، وR2 بطرف DTE. نضبط PPP مع CHAP:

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

لو أردنا PAP بدلاً من CHAP، فعلى كل طرف يُطلب منه المصادقة أن يرسل بياناته بالأمر `ppp pap sent-username R1 password CHANGE_ME_LAB_ONLY` تحت الواجهة، مع `ppp authentication pap`. ويمكن كتابة `ppp authentication chap pap` لتجربة CHAP أولاً ثم PAP إذا رفضه الطرف الآخر.

التحقق (مخرجات تمثيلية):

```text
R1# show controllers serial 0/0/0 | include DCE|clock
Interface Serial0/0/0
Hardware is GT96K
DCE V.35, clock rate 64000

R1# show interfaces serial 0/0/0
Serial0/0/0 is up, line protocol is up
  Hardware is WIC MBRD Serial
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

لاحظ «LCP Open» ثم قائمة بروتوكولات NCP المفتوحة، والمسار المضيف `10.0.12.2/32` الذي أضافه PPP. والنطاق الترددي الافتراضي للواجهة التسلسلية 1544 Kbit/sec مهما كانت سرعة التوقيت الفعلية، لأنه قيمة إدارية تستخدمها بروتوكولات التوجيه، لا قياس للسرعة.

| الخاصية | Cisco HDLC | PPP |
|---|---|---|
| المعيار | خاص بـ Cisco (معدّل عن ISO) | مفتوح، RFC 1661 |
| الافتراضي على واجهات Cisco التسلسلية | نعم | لا، يُضبط بـ `encapsulation ppp` |
| المصادقة | لا | PAP أو CHAP (وغيرهما) |
| التفاوض على الخيارات | لا | نعم، عبر LCP وNCP |
| دمج الروابط | لا | نعم (MLPPP) |
| العمل فوق Ethernet | لا | نعم (PPPoE) |

| المقارنة | PAP | CHAP |
|---|---|---|
| المصافحة | ثنائية | ثلاثية |
| كلمة المرور على الرابط | نص واضح | لا تُرسل؛ تُرسل بصمة MD5 |
| من يبدأ | الطرف الذي يُطلب منه المصادقة | الطرف المُصادِق بإرسال التحدي |
| التكرار أثناء الجلسة | لا | ممكن دورياً |

#### الأخطاء الشائعة

- **نسيان `clock rate` على طرف DCE** في المختبر، فتبقى الواجهة `up/down`.
- **اختلاف التغليف:** HDLC على طرف وPPP على الآخر؛ النتيجة `up/down` دائماً.
- **كتابة اسم المستخدم خطأ في CHAP:** الاسم في `username` يجب أن يطابق **اسم مضيف الطرف الآخر** حرفياً، مع مراعاة حالة الأحرف، لا اسم الراوتر نفسه.
- **اختلاف كلمة المرور** بين الطرفين، فيفشل CHAP وتظهر الواجهة `up/down` وتتكرر محاولات LCP.
- **ضبط `ppp authentication pap` دون `ppp pap sent-username`** على الطرف الآخر، فلا يرسل أي بيانات.
- **الظن أن `bandwidth` يغير السرعة الفعلية**؛ السرعة يحددها التوقيت من DCE.

#### استكشاف الأعطال

1. `show ip interface brief`: الحالة `up/down` على رابط تسلسلي تعني غالباً مشكلة طبقة ثانية: توقيت أو تغليف أو مصادقة أو Keepalive.
2. `show controllers serial <if>`: هل الكابل موصول؟ هل هذا الطرف DCE؟ هل يوجد `clock rate`؟
3. `show interfaces serial <if>`: سطر «Encapsulation» على الطرفين، وحالة LCP (Open أو Listen أو REQsent)، وبروتوكولات NCP المفتوحة.
4. `debug ppp negotiation` لمتابعة رسائل LCP (`CONFREQ` و`CONFACK` و`CONFNAK` و`CONFREJ`) واكتشاف الخيار المرفوض.
5. `debug ppp authentication` لرؤية تبادل CHAP؛ رسالة مثل «Failed» أو «MD/DES compare failed» تعني اختلاف كلمة المرور أو اسم المستخدم. أوقف التتبع بعدها بالأمر `undebug all`.

#### نقاط مهمة للامتحان

هذه نقاط للمقابلات الوظيفية ولامتحاني ENCOR وENARSI، لا لامتحان 200-301:

- طرف DCE يولّد التوقيت (`clock rate`)، والراوتر في الشبكة الحقيقية هو DTE.
- Cisco HDLC هو الافتراضي على الواجهات التسلسلية وهو خاص بـ Cisco؛ PPP معيار مفتوح.
- LCP يفتح الرابط ويتفاوض على المصادقة وMRU والدمج؛ NCP (مثل IPCP وIPv6CP) لكل بروتوكول طبقة ثالثة.
- PAP مصافحة ثنائية بنص واضح؛ CHAP مصافحة ثلاثية ببصمة MD5 ولا يرسل كلمة المرور.
- اسم المستخدم في CHAP هو اسم مضيف الطرف الآخر، وكلمة المرور متطابقة على الطرفين.
- عدم تطابق التغليف أو فشل المصادقة يعطي `up/down`.

#### أسئلة مراجعة

1. لماذا يبقى رابط تسلسلي بين راوترين في المختبر `up/down` رغم تطابق التغليف والعناوين؟
   <details><summary>الإجابة</summary>غالباً لأن الراوتر الموصول بطرف DCE من الكابل لم يُضبط عليه `clock rate`، فلا يوجد توقيت للخط.</details>
2. ما الفرق في الوظيفة بين LCP وNCP؟
   <details><summary>الإجابة</summary>LCP يفتح الرابط نفسه ويتفاوض على خصائصه العامة كالمصادقة وMRU والدمج، وNCP يجهز بروتوكول طبقة ثالثة محدداً للعمل فوق الرابط، مثل IPCP لـ IPv4.</details>
3. على R1 كُتب `username R1 password ...` وعلى R2 كُتب `username R2 password ...` مع CHAP. ما الخطأ؟
   <details><summary>الإجابة</summary>كل راوتر يجب أن يعرّف اسم مضيف الطرف الآخر: على R1 `username R2` وعلى R2 `username R1`.</details>
4. لماذا يُعد CHAP أكثر أماناً من PAP؟
   <details><summary>الإجابة</summary>لأن CHAP لا يرسل كلمة المرور، بل بصمة MD5 محسوبة من التحدي العشوائي وكلمة المرور ورقم التعريف، ويمكن تكرار التحدي أثناء الجلسة، بينما يرسل PAP كلمة المرور نصاً واضحاً.</details>
5. يظهر في جدول التوجيه مسار `/32` متصل لعنوان الطرف الآخر على رابط PPP. من أين جاء؟
   <details><summary>الإجابة</summary>أضافه PPP بعد تفاوض IPCP، بميزة `peer neighbor-route` المفعلة افتراضياً.</details>
6. أي أمرين تستخدم لمعرفة سبب فشل مصادقة PPP؟
   <details><summary>الإجابة</summary>`debug ppp authentication` لرؤية تبادل PAP أو CHAP، و`debug ppp negotiation` لرؤية تفاوض LCP، مع `show interfaces` لمعرفة حالة LCP.</details>

#### اللابات وبنك الأسئلة

لا يوجد بنك أسئلة لهذه الموضوعات القديمة. للربط بالمنهج الحالي ومواد المستودع:

- [القسم 1.2.d: الشبكات الواسعة](01-network-fundamentals.md#topic-1.2.d) في هذا الكتاب.
- [القسم 1.3.b: Ethernet ذو الوسط المشترك ونقطة إلى نقطة](01-network-fundamentals.md#topic-1.3.b).
- [وحدة CCNA 02: نموذجا OSI وTCP/IP](../../../ccna/02-osi-and-tcpip-models/README.md) لطبقة ربط البيانات والتغليف.
- [وحدة CCNA 20: أساسيات الراوتر](../../../ccna/20-router-fundamentals/README.md) لأوامر الواجهات والتحقق.

<a id="legacy-mlppp"></a>
### L3.2 — دمج روابط PPP (Multilink PPP, MLPPP)

#### الشرح

> **من المنهج السابق:** أُضيف MLPPP إلى أهداف ICND2 200-105 وCCNA 200-125 (ضبط PPP متعدد الروابط والتحقق منه)، وخرج مع 200-301. فكرة تجميع الروابط بقيت في المنهج الحالي عبر EtherChannel وLACP في الموضوع 2.4.

حين لا يكفي خط T1 واحد (1.544 Mbps) بين موقعين، يستأجر المكتب خطاً ثانياً أو ثالثاً. لكن روابط IP مستقلة متوازية لها مشكلات: كل رابط شبكة فرعية مستقلة، وتوزيع الحمل بينها يعتمد على جدول التوجيه وعلى تبديل CEF الذي يوزع **لكل وجهة** افتراضياً، فقد تتكدس محادثة كبيرة على رابط واحد ويبقى الآخر فارغاً. **PPP متعدد الروابط (Multilink PPP, MLPPP)** المعرّف في RFC 1990 يحل ذلك: يدمج عدة روابط PPP فعلية في **حزمة (Bundle)** منطقية واحدة، لها عنوان IP واحد وواجهة منطقية واحدة، وتظهر لبروتوكولات التوجيه رابطاً واحداً نطاقه الترددي مجموع نطاقات الأعضاء.

**كيف يعمل:**

- أثناء تفاوض LCP يعلن كل طرف دعمه للدمج بخيار **MRRU (Maximum Received Reconstructed Unit)**، وهو أكبر حزمة يستطيع إعادة تجميعها، ويرسل **معرّف الطرف (Endpoint Discriminator)** حتى يعرف الطرف الآخر أن هذه الروابط كلها تأتي من الجهاز نفسه فتنضم إلى حزمة واحدة.
- عند الإرسال تُقسم كل حزمة IP كبيرة إلى **أجزاء (Fragments)**، وتُرسل الأجزاء على الروابط الأعضاء بالتوازي. كل جزء يحمل **رأس MLPPP** فيه **رقم تسلسلي (Sequence number)** وبتان: B لبداية الحزمة وE لنهايتها. ويوجد شكلان للرأس: طويل برقم تسلسلي من 24 بتاً (الافتراضي) وقصير من 12 بتاً.
- الطرف المستقبل يعيد ترتيب الأجزاء حسب الرقم التسلسلي ويجمعها في الحزمة الأصلية. لذلك لا تصل الحزم بترتيب مقلوب، وتنتفع محادثة واحدة بكل الروابط معاً، بخلاف التوزيع لكل وجهة.
- عند سقوط رابط عضو تستمر الحزمة بالروابط الباقية بنطاق أقل، دون تغيير في جدول التوجيه ودون إعادة تقارب.

**التقسيم والتداخل (LFI, Link Fragmentation and Interleaving):** على الروابط البطيئة، حزمة بيانات كبيرة قد تؤخر حزمة صوت صغيرة خلفها. يسمح MLPPP بتقسيم الحزم الكبيرة إلى أجزاء صغيرة وإدخال حزم الصوت بينها، بالأمرين `ppp multilink fragment delay` و`ppp multilink interleave`. هذه الفكرة كانت جزءاً من مواد جودة الخدمة القديمة على روابط WAN البطيئة.

**الواجهة المنطقية:** في Cisco IOS تُنشأ واجهة `interface Multilink<n>` يوضع عليها عنوان IP وكل إعدادات الطبقة الثالثة، والواجهات التسلسلية الأعضاء لا تحمل عنوان IP، بل تُضبط بالتغليف PPP وتُربط بالمجموعة نفسها. المصادقة (PAP أو CHAP) تُضبط على الواجهات الأعضاء لأنها هي التي تتفاوض في LCP، ويمكن وضعها أيضاً على واجهة Multilink حسب الإصدار؛ الأوضح في المختبر وضعها على الأعضاء.

#### مثال عملي

رابطان تسلسليان بين R1 وR2 يُدمجان في `Multilink1`. نعرض R1، وR2 مماثل بالعنوان `10.0.12.2`:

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

الحساب: نطاق كل واجهة تسلسلية افتراضياً 1544 Kbit/sec، فمجموع العضوين 2 × 1544 = 3088 Kbit/sec، وهي القيمة التي تراها بروتوكولات التوجيه على `Multilink1`. ولو سقط `Serial0/0/1` لانخفض النطاق إلى 1544 مع بقاء الواجهة `up/up` والعنوان نفسه.

| المقارنة | روابط IP متوازية | MLPPP | EtherChannel (المنهج الحالي) |
|---|---|---|---|
| الطبقة | ثالثة (مسارات متساوية الكلفة) | ثانية فوق PPP | ثانية أو ثالثة فوق Ethernet |
| عدد عناوين IP | واحد لكل رابط | واحد للحزمة | واحد للقناة المنطقية |
| توزيع الحمل | لكل وجهة غالباً (CEF) | تقسيم كل حزمة إلى أجزاء على كل الأعضاء | لكل تدفق حسب خوارزمية Hash |
| ترتيب الحزم | محفوظ لكل وجهة | محفوظ بالأرقام التسلسلية | محفوظ لكل تدفق |
| بروتوكول التفاوض | لا يوجد | LCP (MRRU وEndpoint Discriminator) | LACP أو PAgP |

#### الأخطاء الشائعة

- **وضع عنوان IP على الواجهات الأعضاء** بدل واجهة Multilink، فتعمل الروابط مستقلة ولا تُبنى الحزمة.
- **اختلاف رقم المجموعة** بين العضو والواجهة المنطقية، فيبقى العضو خارج الحزمة.
- **نسيان `encapsulation ppp`** على عضو؛ يبقى بتغليف HDLC الافتراضي ولا يدخل الحزمة.
- **اختلاف المصادقة أو كلمة المرور** على أحد الأعضاء فقط؛ تعمل الحزمة بعضو واحد بنصف النطاق دون أن يلاحظ أحد.
- **توقع زيادة سرعة محادثة واحدة مع روابط IP متوازية**؛ هذا ما يحققه MLPPP لا التوزيع لكل وجهة.

#### استكشاف الأعطال

1. `show ppp multilink`: عدد الأعضاء النشطين وغير النشطين، واسم الحزمة (اسم الطرف الآخر بعد المصادقة)، وعدادات الأجزاء المفقودة والمعاد ترتيبها.
2. `show interfaces Multilink1`: سطر `LCP Open, multilink Open` والنطاق الترددي المجموع.
3. `show interfaces serial <if>` لكل عضو: التغليف PPP وحالة LCP؛ العضو الذي LCP عنده مغلق لن ينضم.
4. `debug ppp negotiation`: ابحث عن خيار MRRU وEndpoint Discriminator في رسائل `CONFREQ`؛ رفض MRRU يعني أن الطرف الآخر لم يُضبط عليه الدمج.
5. عدادات «lost fragments» المتزايدة تدل على أخطاء على أحد الأعضاء؛ افحص أخطاء CRC على كل واجهة تسلسلية.

#### نقاط مهمة للامتحان

هذه نقاط للمقابلات ولمن يعمل على روابط WAN قديمة، ولا تُسأل في 200-301:

- MLPPP معرّف في RFC 1990، ويدمج عدة روابط PPP في واجهة منطقية `Multilink` بعنوان IP واحد.
- عنوان IP على واجهة Multilink فقط؛ الأعضاء بلا عنوان، بتغليف PPP، ومربوطة بـ `ppp multilink group`.
- الخيار MRRU في LCP يعلن دعم الدمج، وEndpoint Discriminator يربط الروابط بالجهاز نفسه.
- رأس MLPPP فيه رقم تسلسلي وبتا B/E لإعادة تجميع الأجزاء بالترتيب.
- النطاق الترددي للحزمة مجموع الأعضاء؛ مثال: 2 × 1544 = 3088 Kbit/sec.
- LFI يقسم الحزم الكبيرة ويُدخل الصوت بينها على الروابط البطيئة.

#### أسئلة مراجعة

1. ما الميزة الأساسية لـ MLPPP مقارنة بروابط IP متوازية متساوية الكلفة؟
   <details><summary>الإجابة</summary>يظهر رابطاً منطقياً واحداً بعنوان واحد، ويقسم كل حزمة على كل الأعضاء مع حفظ الترتيب، فتنتفع حتى محادثة واحدة بكل النطاق، ولا يتغير جدول التوجيه عند سقوط عضو.</details>
2. أين يوضع عنوان IP في إعداد MLPPP؟
   <details><summary>الإجابة</summary>على واجهة `Multilink<n>` المنطقية فقط، لا على الواجهات التسلسلية الأعضاء.</details>
3. ما وظيفة الرقم التسلسلي في رأس MLPPP؟
   <details><summary>الإجابة</summary>يسمح للطرف المستقبل بإعادة ترتيب الأجزاء القادمة من روابط مختلفة وتجميعها في الحزمة الأصلية بالترتيب الصحيح.</details>
4. حزمة من ثلاثة روابط E1 نطاق كل منها مضبوط على 2048 Kbit/sec. كم يكون نطاق واجهة Multilink؟
   <details><summary>الإجابة</summary>3 × 2048 = 6144 Kbit/sec.</details>
5. يظهر `show ppp multilink` عضواً واحداً نشطاً من اثنين. ما أول ما تفحصه في العضو الآخر؟
   <details><summary>الإجابة</summary>التغليف (يجب أن يكون PPP)، ورقم المجموعة، وحالة LCP، ونجاح المصادقة عليه، بالأمرين `show interfaces serial` و`debug ppp negotiation`.</details>
6. ما الغرض من LFI؟
   <details><summary>الإجابة</summary>تقسيم حزم البيانات الكبيرة إلى أجزاء صغيرة على الروابط البطيئة وإدخال حزم الصوت بينها، حتى لا تنتظر حزمة الصوت خلف حزمة كبيرة فيزيد التأخير والتذبذب.</details>

#### اللابات وبنك الأسئلة

لا يوجد بنك أسئلة لهذا الموضوع القديم. الأقرب إليه في المنهج الحالي والمستودع:

- [القسم 2.4: EtherChannel مع LACP](02-network-access.md#topic-2.4) في هذا الكتاب، وهو البديل الحالي لفكرة دمج الروابط.
- [لاب 08-02: EtherChannel بـ LACP](../../../ccna/08-stp-and-etherchannel/labs/ccna-lab-08-02-lacp-etherchannel/README.md) — المستوى المتوسط.
- [لاب 19-02: LLQ وCBWFQ على طرف WAN](../../../ccna/19-qos-fundamentals/labs/ccna-lab-19-02-llq-cbwfq-wan-edge/README.md) لجودة الخدمة على الروابط البطيئة.
- [القسم L3.1: الروابط التسلسلية وPPP](#legacy-serial-hdlc-ppp) في هذا الجزء.

<a id="legacy-pppoe"></a>
### L3.3 — عميل PPPoE على الراوتر (PPPoE client configuration)

#### الشرح

> **من المنهج السابق:** كان «ضبط واجهات عميل PPPoE والتحقق منها واستكشاف أعطالها بالمصادقة المحلية» من أهداف ICND2 200-105 وCCNA 200-125. في 200-301 بقي الحديث عن اتصال الفروع بالإنترنت العريض (Broadband) وصفياً في الموضوع 1.2.d دون ضبط PPPoE.

مزودو الإنترنت يحبون PPP لأنه يعطيهم **مصادقة المشترك** باسم مستخدم وكلمة مرور، و**توزيع العناوين** عبر IPCP، و**المحاسبة** لكل جلسة عبر خوادم RADIUS. لكن الوسط بين المشترك والمزود صار Ethernet (مودم DSL في وضع الجسر، أو جهاز ألياف ONT). **PPPoE (PPP over Ethernet)** المعرّف في RFC 2516 يجمع الاثنين: يحمل إطارات PPP داخل إطارات Ethernet، فيبني جلسة نقطة إلى نقطة منطقية فوق شبكة متعددة الوصول. وفي جهة المزود يوجد مُركِّز يسمى **BRAS** أو **BNG** يُنهي آلاف الجلسات.

**مرحلتا PPPoE:**

1. **الاكتشاف (Discovery)** بنوع Ethernet `0x8863`، وهي أربع رسائل:
   - **PADI (Initiation):** العميل يبث طلباً إلى عنوان البث بحثاً عن مُركِّز.
   - **PADO (Offer):** المُركِّز يرد بعرض أحادي يحمل اسمه.
   - **PADR (Request):** العميل يختار أحد العروض ويطلب جلسة.
   - **PADS (Session-confirmation):** المُركِّز يؤكد ويعطي **معرّف الجلسة (Session ID)** من 16 بتاً.
   وتُنهى الجلسة برسالة **PADT (Terminate)** من أي طرف.
2. **الجلسة (Session)** بنوع Ethernet `0x8864`: تجري فيها مراحل PPP المعتادة: LCP ثم المصادقة (CHAP أو PAP) ثم IPCP الذي يعطي العميل عنوانه العام، ثم نقل البيانات.

**مشكلة MTU:** رأس PPPoE طوله 6 بايتات، ويضاف إليه حقل بروتوكول PPP بطول 2 بايت، أي **8 بايتات** داخل حمولة إطار Ethernet البالغة 1500 بايت. لذلك أكبر حزمة IP تمر دون تقسيم هي **1500 − 8 = 1492** بايتاً. إذا أرسلت الأجهزة في الشبكة الداخلية حزماً بطول 1500 وفيها البت DF (لا تقسم)، فستُسقط ويُفترض أن ترجع رسائل ICMP «Fragmentation needed»؛ وكثير من الخوادم والجدران النارية تحجب هذه الرسائل فتظهر الأعراض الشهيرة: صفحات ويب لا تكتمل، وجلسات تتجمد بعد المصافحة. الحل المعتاد:

- `mtu 1492` على واجهة Dialer.
- `ip tcp adjust-mss 1452` حتى يعدّل الراوتر قيمة **MSS** في رسائل TCP SYN العابرة؛ والقيمة 1452 = 1492 − 20 (رأس IP) − 20 (رأس TCP).

**البنية في Cisco IOS:** ثلاث طبقات من الواجهات:

- **الواجهة الفعلية** (مثل `GigabitEthernet0/1`) بلا عنوان IP، يُفعّل عليها PPPoE وتُربط بـ **مجمّع اتصال (Dial pool)** برقم.
- **واجهة Dialer** المنطقية: عليها كل الإعدادات المنطقية: `encapsulation ppp`، و`ip address negotiated` لأخذ العنوان من المزود، وبيانات المصادقة، وMTU، وNAT الخارجي، ورقم المجمّع نفسه.
- **واجهة Virtual-Access** يُنشئها الراوتر تلقائياً عند قيام الجلسة، وهي التي تحمل الجلسة فعلياً، وتظهر في المخرجات.

#### مثال عملي

راوتر فرع يتصل بمزود عبر PPPoE على `GigabitEthernet0/1`، والشبكة الداخلية `192.168.10.0/24` تخرج بـ PAT:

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

الكلمة `callin` تعني أن العميل لا يطلب من المُركِّز أن يصادق نفسه، بل يجيب عن تحدي المُركِّز فقط. وفي إصدارات IOS الأقدم كان الأمر `pppoe enable` بدل `pppoe enable group global`. والمسار الافتراضي يشير إلى واجهة Dialer لأن عنوان البوابة عند المزود قد يتغير.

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

لاحظ أن عمود Method يعرض `IPCP`، أي أن العنوان `203.0.113.45` جاء من المزود. أما «LCP Closed» على واجهة Dialer فطبيعي، لأن LCP يعمل فعلياً على واجهة Virtual-Access. والنطاق الترددي المعروض قيمة إدارية افتراضية لا علاقة لها بسرعة الخط.

| رسالة الاكتشاف | المرسل | الوجهة | الغرض |
|---|---|---|---|
| PADI | العميل | بث (`ffff.ffff.ffff`) | البحث عن مُركِّز |
| PADO | المُركِّز | العميل (أحادي) | عرض الخدمة |
| PADR | العميل | المُركِّز المختار | طلب جلسة |
| PADS | المُركِّز | العميل | تأكيد ومعرّف الجلسة |
| PADT | أي طرف | الطرف الآخر | إنهاء الجلسة |

#### الأخطاء الشائعة

- **وضع عنوان IP على الواجهة الفعلية** أو نسيان `pppoe-client dial-pool-number`؛ لا تُرسل PADI أصلاً.
- **اختلاف رقم المجمّع** بين `pppoe-client dial-pool-number 1` و`dialer pool 1`.
- **ترك MTU على 1500** دون تعديل MSS؛ يعمل `ping` الصغير وتتعطل المواقع الكبيرة.
- **بيانات مصادقة خاطئة أو على الواجهة الخطأ**؛ تُضبط على Dialer لا على الواجهة الفعلية.
- **نسيان `ip nat outside` على Dialer** ووضعه على الواجهة الفعلية التي لا عنوان لها.
- **مسار افتراضي نحو عنوان IP ثابت** للبوابة بدل الواجهة Dialer، فيتعطل عند تغير العنوان.

#### استكشاف الأعطال

1. `show pppoe session`: هل توجد جلسة؟ إذا لم تظهر أي جلسة، فالمشكلة في مرحلة الاكتشاف (كابل، VLAN عند المزود، أو PPPoE غير مفعّل).
2. `debug pppoe events`: تُظهر إرسال PADI واستقبال PADO؛ إرسال PADI متكرر بلا رد يعني أن المُركِّز لا يُرى.
3. إذا قامت الجلسة ولم يأتِ عنوان: `debug ppp negotiation` و`debug ppp authentication`؛ فشل CHAP يعني اسماً أو كلمة مرور خاطئة.
4. `show ip interface brief`: يجب أن تحمل Dialer عنواناً بطريقة IPCP.
5. لمشكلات MTU: `ping 198.51.100.10 size 1492 df-bit` ينجح و`size 1493 df-bit` يفشل؛ ثم تأكد من `ip tcp adjust-mss 1452`.

#### نقاط مهمة للامتحان

نقاط للمقابلات ولمهندسي الفروع والمزودين، وليست من أهداف 200-301:

- PPPoE (RFC 2516) يحمل PPP فوق Ethernet ليعطي المزود المصادقة وتوزيع العناوين والمحاسبة لكل مشترك.
- الاكتشاف بأربع رسائل: PADI ثم PADO ثم PADR ثم PADS، والإنهاء بـ PADT؛ نوع Ethernet للاكتشاف `0x8863` وللجلسة `0x8864`.
- الإضافة 8 بايتات، فـ MTU يساوي 1492 وMSS يساوي 1452.
- في IOS: واجهة فعلية مع `pppoe-client dial-pool-number`، وواجهة Dialer مع `dialer pool` و`ip address negotiated` و`encapsulation ppp`، وواجهة Virtual-Access تلقائية.
- التحقق بـ `show pppoe session` و`show ip interface brief` (الطريقة IPCP).

#### أسئلة مراجعة

1. لماذا يُضبط MTU على 1492 في واجهة Dialer؟
   <details><summary>الإجابة</summary>لأن PPPoE يضيف 6 بايتات رأساً و2 بايت لحقل بروتوكول PPP داخل حمولة Ethernet البالغة 1500 بايت، فيبقى 1500 − 8 = 1492 للحزمة IP.</details>
2. كيف حُسبت القيمة 1452 في `ip tcp adjust-mss`؟
   <details><summary>الإجابة</summary>1492 (MTU) − 20 (رأس IPv4) − 20 (رأس TCP) = 1452 بايتاً من بيانات TCP في كل مقطع.</details>
3. رتب رسائل اكتشاف PPPoE وبيّن أيها بث.
   <details><summary>الإجابة</summary>PADI (بث من العميل)، ثم PADO، ثم PADR، ثم PADS؛ والإنهاء بـ PADT.</details>
4. على أي واجهة تُضبط بيانات CHAP وعنوان IP في عميل PPPoE؟
   <details><summary>الإجابة</summary>على واجهة Dialer المنطقية، والعنوان بالأمر `ip address negotiated`؛ والواجهة الفعلية تبقى بلا عنوان.</details>
5. `show pppoe session` لا يعرض أي جلسة، و`debug pppoe events` يُظهر PADI متكرراً. أين المشكلة؟
   <details><summary>الإجابة</summary>في مرحلة الاكتشاف: المُركِّز لا يرد بـ PADO، بسبب الوصلة الفعلية أو المودم أو VLAN مطلوبة عند المزود، لا بسبب المصادقة التي تأتي لاحقاً.</details>
6. ما معنى `callin` في `ppp authentication chap callin`؟
   <details><summary>الإجابة</summary>أن الراوتر لا يطلب من المُركِّز إثبات هويته، بل يكتفي بالإجابة عن تحدي CHAP الذي يرسله المُركِّز.</details>

#### اللابات وبنك الأسئلة

لا يوجد بنك أسئلة لهذا الموضوع القديم. الأقرب إليه في الكتاب والمستودع:

- [القسم 1.2.e: شبكات المكاتب الصغيرة والمنزلية](01-network-fundamentals.md#topic-1.2.e) و[القسم 1.2.d: الشبكات الواسعة](01-network-fundamentals.md#topic-1.2.d).
- [القسم 4.1: NAT الثابت وPAT](04-ip-services.md#topic-4.1)، لأن عميل PPPoE يعمل غالباً مع PAT على واجهة Dialer.
- [لاب 12-01: DHCP وDNS وNAT وNTP](../../../ccna/12-ip-services-dhcp-dns-nat-ntp/labs/ccna-lab-12-01-dhcp-dns-nat-ntp/README.md) — المستوى الأساسي.
- [لاب 02-02: منافذ النقل وMTU](../../../ccna/02-osi-and-tcpip-models/labs/ccna-lab-02-02-transport-ports-mtu/README.md) لمسائل MTU وMSS.
- [القسم L3.1: PPP والمصادقة](#legacy-serial-hdlc-ppp) في هذا الجزء.
