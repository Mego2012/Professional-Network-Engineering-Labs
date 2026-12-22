## الفصل 4 — خدمات IP (IP Services)

يغطي هذا الفصل المجال الرسمي 4.0، ووزنه 10%: الـ NAT، ومزامنة الوقت NTP، وخدمتا DHCP وDNS، وSNMP، وSyslog، والـ QoS، والوصول الآمن بـ SSH، ونقل الملفات بـ TFTP وFTP.

<a id="topic-4.1"></a>
### 4.1 — إعداد ترجمة عناوين المصدر الداخلية الثابتة وبالمجمّعات والتحقق منها (Configure and verify inside source NAT using static and pools)

#### الشرح

**الـ NAT (Network Address Translation)** تغيّر عنوان IP في الـ Header الخاص بالـ Packet أثناء مرورها بالـ Router. السبب الأصلي لظهورها نقص عناوين IPv4 العامة: الشبكة الداخلية تستخدم عناوين خاصة من RFC 1918 لا تُوجَّه على الإنترنت، فيترجمها الـ Edge Router إلى عناوين عامة عند الخروج، ويعيد الترجمة في الاتجاه المعاكس عند عودة الرد.

**«ترجمة المصدر الداخلية» (Inside source NAT)** تعني أن الـ Router يغير **عنوان المصدر** للـ Packets القادمة من الـ Interface الداخلية والمتجهة إلى الخارجية، ويغير **عنوان الوجهة** في الردود العائدة. لذلك نعلّم كل Interface بدورها: `ip nat inside` على الـ Interface المتجهة إلى الشبكة الداخلية، و`ip nat outside` على الـ Interface المتجهة إلى الإنترنت.

**المصطلحات الأربعة** أهم ما في الموضوع:

| المصطلح | المعنى | مثال |
|---|---|---|
| Inside local | عنوان الجهاز الداخلي كما يُرى داخل الشبكة (عادة خاص) | `192.168.10.25` |
| Inside global | عنوان الجهاز الداخلي كما يراه العالم الخارجي بعد الترجمة | `203.0.113.20` |
| Outside local | عنوان الجهاز الخارجي كما يُرى من الداخل | `198.51.100.80` |
| Outside global | عنوان الجهاز الخارجي الحقيقي على الإنترنت | `198.51.100.80` |

القاعدة لتذكرها: **Inside/Outside** يحدد مكان الجهاز، و**Local/Global** يحدد من أين ننظر إلى العنوان. وفي ترجمة المصدر الداخلية لا يتغير عنوان الجهاز الخارجي، فيكون Outside local = Outside global.

**أنواع ترجمة المصدر الداخلية:**

1. **الترجمة الثابتة (Static NAT):** ربط دائم واحد إلى واحد بين عنوان داخلي وعنوان عام، بالأمر `ip nat inside source static <local> <global>`. تُستخدم للـ Servers التي يجب الوصول إليها من الإنترنت، لأن الربط موجود دائماً ويعمل في الاتجاهين.
2. **الترجمة الديناميكية بمجمّع (Dynamic NAT with a pool):** مجموعة عناوين عامة تُعرّف بـ `ip nat pool`، وقائمة تحكم (ACL) تحدد العناوين الداخلية المسموح بترجمتها، ويربطهما الأمر `ip nat inside source list <acl> pool <name>`. كل جهاز داخلي يأخذ عنواناً عاماً من المجمّع **لمدة**، والترجمة تبقى واحداً إلى واحد. إذا نفد المجمّع، تُرفض ترجمة الأجهزة الإضافية.
3. **PAT أو التحميل الزائد (Port Address Translation / Overload):** إضافة الكلمة `overload` تجعل عدة أجهزة داخلية تشترك في عنوان عام واحد، ويميز الـ Router بينها **بأرقام الـ Ports** في طبقة النقل. يمكن تطبيقها على مجمّع أو على عنوان الـ Interface الخارجية مباشرة (`ip nat inside source list 1 interface <if> overload`)، وهي ما يعمل في كل Router منزلي.

**مدة الترجمة:** الترجمات الديناميكية تُحذف بعد فترة خمول، والافتراضي العام 24 ساعة، بينما ترجمات PAT لبروتوكولات مثل UDP وDNS لها مدد أقصر. ويمكن حذف الترجمات الديناميكية يدوياً بـ `clear ip nat translation *`، أما الثابتة فتبقى ما دام إعدادها موجوداً.

#### مثال عملي

الـ Router R1: الـ Interface الداخلية `Gi0/0/1` (`192.168.10.1/24`) والخارجية `Gi0/0/0` (`203.0.113.2/27`). المطلوب: الـ Server `192.168.10.10` يظهر دائماً بالعنوان `203.0.113.10`، وباقي المستخدمين يُترجمون بـ PAT إلى عناوين المجمّع `203.0.113.20` إلى `203.0.113.30` (11 عنواناً). مع الكلمة `overload` على مجمّع لا يعطي الـ Router كل جهاز عنواناً مستقلاً، بل يُشرك الأجهزة في العنوان الأول من المجمّع ويميزها بالـ Ports، ولا ينتقل إلى العنوان التالي إلا إذا نفدت الـ Ports المتاحة على العنوان الأول.

```text
R1(config)# interface GigabitEthernet0/0/1
R1(config-if)# ip nat inside
R1(config-if)# interface GigabitEthernet0/0/0
R1(config-if)# ip nat outside
R1(config-if)# exit
R1(config)# ip nat inside source static 192.168.10.10 203.0.113.10
R1(config)# access-list 1 permit 192.168.10.0 0.0.0.255
R1(config)# ip nat pool PUB-POOL 203.0.113.20 203.0.113.30 netmask 255.255.255.224
R1(config)# ip nat inside source list 1 pool PUB-POOL overload
R1(config)# end
R1# show ip nat translations
Pro Inside global         Inside local          Outside local         Outside global
--- 203.0.113.10          192.168.10.10         ---                   ---
tcp 203.0.113.10:443      192.168.10.10:443     198.51.100.7:50122    198.51.100.7:50122
tcp 203.0.113.20:51001    192.168.10.25:51001   198.51.100.80:443     198.51.100.80:443
tcp 203.0.113.20:51002    192.168.10.26:51002   198.51.100.80:443     198.51.100.80:443
R1# show ip nat statistics
Total active translations: 4 (1 static, 3 dynamic; 3 extended)
Outside interfaces:
  GigabitEthernet0/0/0
Inside interfaces:
  GigabitEthernet0/0/1
Hits: 1520  Misses: 0
...
```

المخرجات تمثيلية. السطر الأول ترجمة ثابتة دائمة. والسطر الثاني Session واردة إلى الـ Server بفضلها. والسطران الأخيران جهازان مختلفان يشتركان في العنوان `203.0.113.20` ويتميزان بالـ Port، وهذه هي PAT.

**مسار الـ Packet:** الحاسوب `192.168.10.25` يرسل إلى `198.51.100.80:443`. تدخل الـ Packet عبر الـ Interface `inside`، ويتحقق الـ Router من أن المصدر يطابق ACL 1، فيبني ترجمة ويستبدل المصدر بـ `203.0.113.20:51001`، ثم يوجّهها خارجاً. يعود الرد إلى `203.0.113.20:51001` على الـ Interface `outside`، فيجد الـ Router الترجمة ويعيد الوجهة إلى `192.168.10.25:51001`.

#### الأخطاء الشائعة

- **نسيان `ip nat inside` أو `ip nat outside`**، أو عكسهما، فلا تحدث أي ترجمة.
- **قائمة تحكم لا تطابق الشبكة الداخلية** (مثلاً Wildcard Mask خاطئ)، فتمر الـ Packets دون ترجمة وتسقطها الإنترنت.
- **مجمّع دون `overload` أصغر من عدد المستخدمين**، فيفشل اتصال المستخدمين الزائدين.
- **خلط Inside local بـ Inside global** في أسئلة قراءة الجدول.
- **عدم وجود مسار عائد** لعناوين المجمّع لدى مزود الخدمة، فتخرج الـ Packets ولا ترجع ردودها.

#### استكشاف الأعطال

1. `show ip nat statistics`: تحقق من الـ Interfaces الداخلية والخارجية، ومن عداد Misses ونسبة استخدام المجمّع.
2. `show ip nat translations`: هل تُنشأ ترجمة عند إرسال حركة؟ إذا لم تُنشأ، فراجع ACL والـ Interfaces.
3. `show access-lists 1`: هل يزداد عداد المطابقة عند اختبار الاتصال؟
4. `debug ip nat` في المختبر يعرض كل ترجمة لحظة حدوثها.
5. `clear ip nat translation *` بعد تعديل الإعداد لإزالة الترجمات القديمة، ثم أعد الاختبار.

#### نقاط مهمة للامتحان

- **Inside local** = العنوان الخاص للجهاز الداخلي، و**Inside global** = العنوان العام الذي يظهر به.
- Static: `ip nat inside source static <local> <global>`، واحد إلى واحد ودائم ويسمح بالاتصال الوارد.
- Dynamic: `ip nat pool` + ACL + `ip nat inside source list <acl> pool <name>`.
- `overload` = PAT، تمييز بالـ Ports، وتعمل على مجمّع أو على عنوان الـ Interface.
- الأوامر الأساسية للتحقق: `show ip nat translations` و`show ip nat statistics` و`clear ip nat translation *`.

#### أسئلة مراجعة

1. في جدول NAT، ما العنوان الذي يمثل الجهاز الداخلي كما تراه الـ Servers على الإنترنت؟
   <details><summary>الإجابة</summary>Inside global.</details>
2. مجمّع من 5 عناوين دون `overload`، و8 مستخدمين يحاولون الخروج في الوقت نفسه. ماذا يحدث؟
   <details><summary>الإجابة</summary>يحصل خمسة على ترجمات، وتفشل محاولات الثلاثة الباقين حتى تنتهي ترجمة أحد الخمسة.</details>
3. لماذا تُستخدم الـ Static NAT بدلاً من الـ Dynamic NAT لإتاحة Web Server داخلي؟
   <details><summary>الإجابة</summary>لأن الترجمة الثابتة موجودة دائماً، فيستطيع الـ Clients الخارجيون بدء الاتصال بالعنوان العام في أي وقت، أما الديناميكية فلا تنشأ إلا عندما يبدأ الجهاز الداخلي الاتصال.</details>
4. اكتب الأمر الذي يترجم كل الأجهزة المطابقة لـ ACL 10 إلى عنوان الـ Interface `Gi0/0/0` مع PAT.
   <details><summary>الإجابة</summary>`ip nat inside source list 10 interface GigabitEthernet0/0/0 overload`.</details>
5. `show ip nat translations` فارغ رغم وجود حركة من الداخل. اذكر ثلاثة أسباب محتملة.
   <details><summary>الإجابة</summary>غياب `ip nat inside` أو `ip nat outside` على الـ Interfaces الصحيحة، أو ACL لا تطابق عناوين المصدر، أو أمر `ip nat inside source` يشير إلى قائمة أو مجمّع باسم خاطئ.</details>

#### اللابات وبنك الأسئلة

- [Lab 12-01: DHCP server and relay, DNS client, static NAT with PAT, and authenticated NTP](../../../ccna/12-ip-services-dhcp-dns-nat-ntp/labs/ccna-lab-12-01-dhcp-dns-nat-ntp/README.md) — المستوى الأساسي.
- [Lab 12-02: Multi-Subnet NAT/PAT with Port Forwarding, NTP Hierarchy and Syslog Timestamps](../../../ccna/12-ip-services-dhcp-dns-nat-ntp/labs/ccna-lab-12-02-multi-subnet-nat-ntp-syslog/README.md) — المستوى المتوسط.
- [Lab 13-02: Edge, DMZ and management-plane protection with extended and time-based ACLs](../../../ccna/13-access-control-lists/labs/ccna-lab-13-02-mgmt-plane-dmz-acls/README.md) — المستوى المتوسط.
- [Lab 12-03: IP Services Fault Hunt - DHCP Relay, NAT ACL, DNS Option and NTP Authentication](../../../ccna/12-ip-services-dhcp-dns-nat-ntp/labs/ccna-lab-12-03-ip-services-troubleshooting/README.md) — المستوى المتقدم.
- [بنك أسئلة الموضوع 4.1](../../../questions/ccna-200-301-v1.1/4.1.yaml) — 22 سؤالاً، ويمكن حلها في [محاكي الامتحانات](../../../exam/index.html) من «اختبار موضوع».
- [وحدة CCNA 12: خدمات IP: DHCP وDNS وNAT وNTP](../../../ccna/12-ip-services-dhcp-dns-nat-ntp/README.md) للشرح الكامل بالإنجليزية.

<a id="topic-4.2"></a>
### 4.2 — إعداد NTP بوضعي العميل والخادم والتحقق منه (Configure and verify NTP operating in a client and server mode)

#### الشرح

لماذا يهتم مهندس الشبكات بالوقت؟ لأن رسائل السجلات من عشرات الأجهزة لا يمكن ربطها ببعضها إذا اختلفت ساعاتها، ولأن الشهادات الرقمية وبروتوكولات الأمان تعتمد على وقت صحيح، ولأن التحقيق في أي حادث أمني يبدأ بسؤال «متى حدث؟». **بروتوكول وقت الشبكة (Network Time Protocol – NTP)** يزامن ساعات الأجهزة بدقة عالية عبر **UDP 123**.

**الطبقات (Stratum).** يصف NTP بُعد المصدر عن الساعة المرجعية:

| Stratum | المعنى |
|---|---|
| 0 | الساعة المرجعية نفسها: ساعة ذرية أو مستقبل GPS، ولا تتصل بالشبكة مباشرة |
| 1 | Server متصل مباشرة بمصدر Stratum 0 |
| 2 – 15 | كل جهاز يتزامن من Server يكون أعلى منه بدرجة واحدة |
| 16 | غير متزامن، لا يُعتمد عليه |

كلما صغر الرقم كان المصدر أقرب إلى المرجع وأكثر موثوقية، ويختار الـ Client عادة المصدر الأفضل من بين عدة Servers.

**وضع الـ Client (Client mode).** الجهاز يطلب الوقت من Server أو أكثر، بالأمر `ntp server <address>`. وطبقته تصبح طبقة الـ Server زائد واحد. يمكن ذكر عدة Servers، ويُفضَّل أحدها بالكلمة `prefer`.

**وضع الـ Server (Server mode).** في IOS، الجهاز الذي تزامن مع Server يصبح **تلقائياً Server** لغيره، فالـ Router R1 الذي يأخذ الوقت من الـ Server المركزي في المؤسسة يستطيع خدمة الـ Switches خلفه. وإذا لم يوجد مصدر خارجي إطلاقاً (مثل مختبر معزول)، يجعل الأمر `ntp master <stratum>` الجهاز **مصدراً موثوقاً يعتمد على ساعته الداخلية**، والقيمة الافتراضية للطبقة 8. ويوجد أيضاً وضع **الند (Symmetric active – `ntp peer`)** حيث يتزامن جهازان من بعضهما، وهو خارج تركيز هذا الهدف.

**إعدادات مساندة:**

- **المنطقة الزمنية:** NTP ينقل الوقت بتوقيت UTC، والعرض المحلي يُضبط بـ `clock timezone AST 3 0`.
- **عنوان المصدر:** `ntp source Loopback0` يجعل الطلبات تخرج من عنوان ثابت يسهل السماح به في قوائم التحكم.
- **المصادقة:** حتى لا يتزامن الجهاز من Server مزيف: `ntp authenticate` و`ntp authentication-key 1 md5 <key>` و`ntp trusted-key 1`، ثم `ntp server <address> key 1`.
- **تحديث ساعة الـ Hardware:** `ntp update-calendar` على الأجهزة التي تملك ساعة عتادية.

المزامنة **ليست فورية**: يحتاج الـ Client عدة دورات استطلاع (Poll)، تبدأ من 64 ثانية، قبل أن يعلن التزامن، وقد يستغرق ذلك دقائق.

#### مثال عملي

يعمل R1 كـ Client للـ Server المركزي `10.10.99.5` (طبقته 3)، ويعمل في الوقت نفسه كـ Server للـ Switch SW1:

```mermaid
graph LR
  REF["مرجع GPS<br/>Stratum 0"] --> NTP1["خادم NTP 10.10.99.5<br/>Stratum 3"]
  NTP1 -->|"UDP 123"| R1["R1<br/>Stratum 4"]
  R1 -->|"UDP 123"| SW1["SW1<br/>Stratum 5"]
```

```text
R1(config)# clock timezone AST 3 0
R1(config)# ntp authentication-key 1 md5 CHANGE_ME_LAB_ONLY
R1(config)# ntp trusted-key 1
R1(config)# ntp authenticate
R1(config)# ntp server 10.10.99.5 key 1 prefer
R1(config)# ntp source Loopback0
R1(config)# end

SW1(config)# ntp server 10.10.99.1

R1# show ntp associations
  address         ref clock       st   when   poll reach  delay  offset   disp
*~10.10.99.5      192.0.2.123      3     41     64   377  1.204   0.215  0.981
 * sys.peer, # selected, + candidate, - outlyer, x falseticker, ~ configured

R1# show ntp status
Clock is synchronized, stratum 4, reference is 10.10.99.5
...
SW1# show ntp status
Clock is synchronized, stratum 5, reference is 10.10.99.1
```

المخرجات تمثيلية. الرمز `*` يعني أن هذا هو المصدر المعتمد حالياً (sys.peer)، و`~` أنه مضبوط يدوياً. قيمة `reach` 377 بالنظام الثماني تعني أن آخر 8 استطلاعات نجحت. ولاحظ تسلسل الطبقات: 3 ثم 4 ثم 5.

**مختبر بلا مصدر خارجي:** على R1 نكتب `ntp master 3` فيصبح مصدراً بطبقة 3 من ساعته الداخلية، ويأخذ منه الباقون الطبقة 4.

#### الأخطاء الشائعة

- **انتظار التزامن الفوري** والحكم بالفشل بعد ثوانٍ.
- **قائمة تحكم تحجب UDP 123** بين الـ Client والـ Server.
- **تفعيل `ntp authenticate` دون `ntp trusted-key`**، أو مفتاح غير متطابق، فيرفض الـ Client الـ Server.
- **ضبط المنطقة الزمنية على الـ Server فقط** وتوقع أن يرثها الـ Clients؛ NTP ينقل UTC فقط.
- **استخدام `ntp master` على جهاز متصل بمصادر حقيقية** دون حاجة، فيعلن وقتاً غير دقيق.

#### استكشاف الأعطال

1. `show ntp associations`: هل يظهر الـ Server؟ وهل عليه `*`؟ قيمة `reach` صفر تعني أن لا رد يصل.
2. `show ntp status`: هل الساعة `synchronized`، وما الطبقة؟ الطبقة 16 تعني عدم التزامن.
3. `ping 10.10.99.5 source Loopback0`: هل الـ Server قابل للوصول من عنوان المصدر المضبوط؟
4. راجع قوائم التحكم على المسار لـ UDP 123.
5. `debug ntp packets` في المختبر لرؤية الطلبات والردود، و`show clock detail` لمعرفة مصدر الوقت الحالي.

#### نقاط مهمة للامتحان

- NTP على **UDP 123**.
- الـ Stratum الأصغر = أدق، والـ Client = طبقة الـ Server + 1، والطبقة 16 = غير متزامن.
- الـ Client: `ntp server <ip>`؛ المصدر الموثوق دون مرجع خارجي: `ntp master [stratum]` (الافتراضي 8).
- الجهاز المتزامن في IOS يخدم غيره تلقائياً.
- التحقق: `show ntp status` و`show ntp associations` (`*` = المصدر المعتمد).

#### أسئلة مراجعة

1. لدينا Router يتزامن من Server طبقته 2. ما طبقة الـ Router؟
   <details><summary>الإجابة</summary>3.</details>
2. ما الأمر الذي يجعل Router في مختبر معزول مصدراً للوقت بطبقة 4؟
   <details><summary>الإجابة</summary>`ntp master 4`.</details>
3. في `show ntp associations` ظهر الـ Server بقيمة `reach 0`. ماذا يعني ذلك؟
   <details><summary>الإجابة</summary>لم يصل أي رد من الـ Server في الاستطلاعات الأخيرة، فالمشكلة في الاتصال أو قوائم التحكم أو أن الـ Server لا يعمل.</details>
4. لماذا لا يكفي ضبط المنطقة الزمنية على NTP Server ليظهر الوقت المحلي على كل الأجهزة؟
   <details><summary>الإجابة</summary>لأن NTP ينقل الوقت بتوقيت UTC، وكل جهاز يحتاج `clock timezone` خاصاً به لعرض الوقت المحلي.</details>
5. ما الأوامر الثلاثة اللازمة على الـ Client لتفعيل مصادقة NTP بالمفتاح 7 إضافة إلى أمر الـ Server؟
   <details><summary>الإجابة</summary>`ntp authenticate` و`ntp authentication-key 7 md5 <key>` و`ntp trusted-key 7`، ثم `ntp server <ip> key 7`.</details>

#### اللابات وبنك الأسئلة

- [Lab 12-01: DHCP server and relay, DNS client, static NAT with PAT, and authenticated NTP](../../../ccna/12-ip-services-dhcp-dns-nat-ntp/labs/ccna-lab-12-01-dhcp-dns-nat-ntp/README.md) — المستوى الأساسي.
- [Lab 15-01: Management plane baseline: syslog, SNMPv3, NTP, CDP/LLDP and configuration backup](../../../ccna/15-device-management/labs/ccna-lab-15-01-syslog-snmpv3-backup/README.md) — المستوى الأساسي.
- [Lab 01-02: Branch Office with Two Subnets, Local DNS and Network Documentation](../../../ccna/01-network-fundamentals/labs/ccna-lab-01-02-branch-two-subnets-dns/README.md) — المستوى المتوسط.
- [Lab 12-02: Multi-Subnet NAT/PAT with Port Forwarding, NTP Hierarchy and Syslog Timestamps](../../../ccna/12-ip-services-dhcp-dns-nat-ntp/labs/ccna-lab-12-02-multi-subnet-nat-ntp-syslog/README.md) — المستوى المتوسط.
- [Lab 12-03: IP Services Fault Hunt - DHCP Relay, NAT ACL, DNS Option and NTP Authentication](../../../ccna/12-ip-services-dhcp-dns-nat-ntp/labs/ccna-lab-12-03-ip-services-troubleshooting/README.md) — المستوى المتقدم.
- [Lab 15-03: Management-plane outage recovery: lost SSH, broken NTP, syslog and SNMP, config-register and password recovery](../../../ccna/15-device-management/labs/ccna-lab-15-03-mgmt-plane-outage-recovery/README.md) — المستوى المتقدم.
- [بنك أسئلة الموضوع 4.2](../../../questions/ccna-200-301-v1.1/4.2.yaml) — 21 سؤالاً، ويمكن حلها في [محاكي الامتحانات](../../../exam/index.html) من «اختبار موضوع».
- [وحدة CCNA 12: خدمات IP: DHCP وDNS وNAT وNTP](../../../ccna/12-ip-services-dhcp-dns-nat-ntp/README.md) للشرح الكامل بالإنجليزية.
- [وحدة CCNA 15: إدارة الأجهزة](../../../ccna/15-device-management/README.md) للشرح الكامل بالإنجليزية.

<a id="topic-4.3"></a>
### 4.3 — دور DHCP وDNS في الشبكة (Explain the role of DHCP and DNS within the network)

#### الشرح

خدمتان لا يراهما المستخدم، لكنه يلاحظ غيابهما فوراً: **DHCP** يعطي الجهاز هويته الشبكية عند الاتصال، و**DNS** يحول الأسماء التي يتذكرها البشر إلى عناوين تفهمها الأجهزة.

**بروتوكول الإعداد الديناميكي للـ Host (Dynamic Host Configuration Protocol – DHCP)** يوزع تلقائياً العنوان والـ Mask والـ Default Gateway وعناوين الـ DNS Servers وغيرها، بدلاً من إعداد كل جهاز يدوياً. يعمل على **UDP 67 للـ Server** و**UDP 68 للـ Client**، ويتم الحصول على العنوان في أربع رسائل تُختصر بـ **DORA**:

| الرسالة | من → إلى | الطريقة | المضمون |
|---|---|---|---|
| Discover | الـ Client → الكل | Broadcast | «أحتاج عنواناً» |
| Offer | الـ Server → الـ Client | Broadcast أو Unicast | «أعرض عليك هذا العنوان وهذه الخيارات» |
| Request | الـ Client → الكل | Broadcast | «أقبل عرض هذا الـ Server» (فتعرف الـ Servers الأخرى أن عرضها رُفض) |
| Acknowledgment | الـ Server → الـ Client | Broadcast أو Unicast | «تم، العنوان لك لمدة كذا» |

العنوان **مؤجر (Lease)** لمدة محددة. يحاول الـ Client التجديد مع الـ Server نفسه عند منتصف المدة (T1 = 50%)، فإن لم ينجح حاول مع أي Server عند 87.5% (T2)، فإن انتهت المدة تخلى عن العنوان. ومن الخيارات المهمة: الـ Gateway (الخيار 3)، والـ DNS Servers (الخيار 6)، واسم النطاق (الخيار 15)، وعنوان الـ Wireless LAN Controller (الخيار 43)، وTFTP Server للهواتف (الخيار 150).

يمكن لـ Cisco Router أن يكون DHCP Server صغيراً للفروع، ويحتفظ بقائمة العناوين المستبعدة (مثل الـ Gateway والطابعات) حتى لا يوزعها. وإذا لم يجد الـ Client أي DHCP Server، يعطي نفسه عنواناً من `169.254.0.0/16` (APIPA)، وهذه علامة واضحة على فشل DHCP.

**نظام أسماء النطاقات (Domain Name System – DNS)** قاعدة بيانات موزعة هرمية: الجذر (Root) (`.`) ثم نطاقات المستوى الأعلى مثل `.com` و`.org`، ثم نطاقات المؤسسات. يعمل أساساً على **UDP 53**، ويستخدم **TCP 53** للردود الكبيرة ولنقل المناطق (Zone transfer) بين الـ Servers. من أنواع السجلات:

- **A:** اسم إلى عنوان IPv4.
- **AAAA:** اسم إلى عنوان IPv6.
- **CNAME:** اسم بديل يشير إلى اسم آخر.
- **MX:** الـ Mail Server الخاص بالنطاق.
- **PTR:** عنوان إلى اسم (البحث العكسي).
- **NS:** الـ Servers المسؤولة عن النطاق.

**عملية الحل:** يسأل الجهاز **الـ Local DNS Server (Resolver)** سؤالاً **عَوديّاً (Recursive)**: «أعطني الجواب النهائي». يسأل الـ Server المحلي بدوره أسئلة **تكرارية (Iterative)**، كل منها يُجاب بإحالة: الـ Root Server يحيله إلى الـ Servers المسؤولة عن `.com`، وهذه تحيله إلى الـ Server المسؤول عن النطاق، الذي يعطي الجواب. يحفظ الـ Server المحلي الجواب في **الـ Cache** مدة صلاحيته (TTL)، فتُجاب الأسئلة التالية فوراً.

على أجهزة Cisco نفسها: `ip name-server` يحدد DNS Server للـ Router، و`ip domain lookup` يفعل الحل (مفعّل افتراضياً)، و`ip host` يضيف اسماً محلياً ثابتاً. وفي المختبرات يُستخدم `no ip domain lookup` حتى لا يحاول الـ Router حل كل أمر مكتوب خطأ كأنه اسم جهاز.

#### مثال عملي

**إعداد Branch Router كـ DHCP Server مع DNS:**

```text
R1(config)# ip dhcp excluded-address 192.168.10.1 192.168.10.20
R1(config)# ip dhcp pool LAN10
R1(dhcp-config)# network 192.168.10.0 255.255.255.0
R1(dhcp-config)# default-router 192.168.10.1
R1(dhcp-config)# dns-server 10.10.99.53
R1(dhcp-config)# domain-name example.internal
R1(dhcp-config)# lease 8
R1(dhcp-config)# exit
R1(config)# ip name-server 10.10.99.53
R1(config)# ip domain lookup
R1(config)# end
R1# show ip dhcp binding
Bindings from all pools not associated with VRF:
IP address      Client-ID/              Lease expiration        Type
                Hardware address/
                User name
192.168.10.21   0100.5079.6668.01       Dec 23 2026 09:14 AM    Automatic
```

المخرجات تمثيلية. أول عنوان وُزع هو `.21` لأن `.1` إلى `.20` مستبعدة.

**حساب الـ Timers الخاصة بالتجديد** لإيجار 8 أيام: T1 = 8 × 0.5 = 4 أيام، وT2 = 8 × 0.875 = 7 أيام.

**التحقق من الـ Client (Windows):**

```text
C:\> ipconfig /all
   IPv4 Address. . . . . . . . . . . : 192.168.10.21(Preferred)
   Subnet Mask . . . . . . . . . . . : 255.255.255.0
   Default Gateway . . . . . . . . . : 192.168.10.1
   DHCP Server . . . . . . . . . . . : 192.168.10.1
   DNS Servers . . . . . . . . . . . : 10.10.99.53
C:\> nslookup intranet.example.internal
Server:  dns1.example.internal
Address:  10.10.99.53

Name:    intranet.example.internal
Address:  10.10.20.15
```

#### الأخطاء الشائعة

- **نسيان استبعاد عنوان الـ Gateway والأجهزة الثابتة**، فيوزع DHCP عنواناً مستخدماً فيظهر تعارض.
- **الخلط بين رسائل DORA**، كأن تُنسب رسالة Request إلى الـ Server.
- **توقع وصول Discover إلى Server في شبكة أخرى** دون Relay (الموضوع 4.6).
- **ظن أن DNS يستخدم TCP فقط أو UDP فقط**؛ يستخدم الاثنين على الـ Port 53.
- **تشخيص «الإنترنت لا يعمل» بينما المشكلة DNS**: `ping` بالعنوان ينجح وبالاسم يفشل.

#### استكشاف الأعطال

1. عنوان `169.254.x.x` على الـ Client: DHCP لم يرد. تحقق من الـ VLAN والـ Trunk ووجود الـ Server أو الـ Relay.
2. على الـ Router الذي يعمل كـ Server: `show ip dhcp pool` (استهلاك العناوين) و`show ip dhcp conflict` و`show ip dhcp binding`.
3. اختبر الاتصال بالعنوان ثم بالاسم لفصل مشكلة DNS عن مشكلة التوجيه.
4. `nslookup` أو `dig` لمعرفة الـ Server المستخدم والجواب، و`ipconfig /flushdns` لمسح الـ Cache على Windows.
5. على الـ Router: `show hosts` يعرض الأسماء المحلولة والمضافة يدوياً.

#### نقاط مهمة للامتحان

- DHCP: **UDP 67 للـ Server و68 للـ Client**، والتسلسل **DORA**؛ وتُرسل Discover وRequest بشكل Broadcast.
- التجديد عند **50% (T1)** ثم **87.5% (T2)**، وفشل DHCP يعطي عنوان APIPA `169.254.0.0/16`.
- DNS: **UDP 53** للاستعلامات و**TCP 53** لنقل المناطق (Zone transfer) والردود الكبيرة.
- السجلات: A لـ IPv4، وAAAA لـ IPv6، وCNAME للاسم البديل، وMX للبريد، وPTR للبحث العكسي، وNS للـ Servers المسؤولة عن النطاق.
- أوامر IOS: `ip dhcp excluded-address` و`ip dhcp pool` و`ip name-server` و`ip domain lookup`.

#### أسئلة مراجعة

1. ما الرسالة التي يرسلها الـ Client ليقبل عرض DHCP Server، ولماذا تُرسل بثاً؟
   <details><summary>الإجابة</summary>Request، وتُرسل بثاً لتعرف كل الـ Servers التي قدمت عروضاً أي عرض قُبل، فتعيد الـ Servers الأخرى عناوينها إلى مجمّعاتها.</details>
2. إيجار مدته 24 ساعة. متى يحاول الـ Client التجديد أول مرة؟
   <details><summary>الإجابة</summary>بعد 12 ساعة (T1 = 50%).</details>
3. أي نوع من سجلات DNS يُستخدم لمعرفة اسم جهاز من عنوانه؟
   <details><summary>الإجابة</summary>سجل PTR.</details>
4. ما الفرق بين الاستعلام العَودي والاستعلام التكراري في DNS؟
   <details><summary>الإجابة</summary>العَودي (Recursive) يطلب الجواب النهائي من الـ Server المحلي، والتكراري (Iterative) هو ما يرسله الـ Server المحلي إلى الـ Root Servers ثم إلى الـ Servers في المستويات التالية، فيرد كل منها بإحالة إلى الـ Server الأقرب للجواب.</details>
5. مستخدم يستطيع `ping 10.10.20.15` لكن لا يستطيع فتح `intranet.example.internal`. أين تبحث أولاً؟
   <details><summary>الإجابة</summary>في DNS: هل عنوان الـ DNS Server صحيح على الـ Client، وهل يرد، وهل يوجد سجل A صحيح للاسم.</details>

#### اللابات وبنك الأسئلة

- [Lab 12-01: DHCP server and relay, DNS client, static NAT with PAT, and authenticated NTP](../../../ccna/12-ip-services-dhcp-dns-nat-ntp/labs/ccna-lab-12-01-dhcp-dns-nat-ntp/README.md) — المستوى الأساسي.
- [Lab 01-02: Branch Office with Two Subnets, Local DNS and Network Documentation](../../../ccna/01-network-fundamentals/labs/ccna-lab-01-02-branch-two-subnets-dns/README.md) — المستوى المتوسط.
- [Lab 02-02: TCP and UDP Behaviour, Ports, ARP and ICMP with Packet Captures](../../../ccna/02-osi-and-tcpip-models/labs/ccna-lab-02-02-transport-ports-mtu/README.md) — المستوى المتوسط.
- [Lab 02-03: End-to-End Path Failure Isolation, Layer by Layer](../../../ccna/02-osi-and-tcpip-models/labs/ccna-lab-02-03-layered-path-isolation/README.md) — المستوى المتقدم.
- [Lab 12-03: IP Services Fault Hunt - DHCP Relay, NAT ACL, DNS Option and NTP Authentication](../../../ccna/12-ip-services-dhcp-dns-nat-ntp/labs/ccna-lab-12-03-ip-services-troubleshooting/README.md) — المستوى المتقدم.
- [بنك أسئلة الموضوع 4.3](../../../questions/ccna-200-301-v1.1/4.3.yaml) — 21 سؤالاً، ويمكن حلها في [محاكي الامتحانات](../../../exam/index.html) من «اختبار موضوع».
- [وحدة CCNA 12: خدمات IP: DHCP وDNS وNAT وNTP](../../../ccna/12-ip-services-dhcp-dns-nat-ntp/README.md) للشرح الكامل بالإنجليزية.

<a id="topic-4.4"></a>
### 4.4 — وظيفة SNMP في تشغيل الشبكة (Explain the function of SNMP in network operations)

#### الشرح

في شبكة فيها مئات الأجهزة، لا يمكن الدخول إلى كل جهاز لمعرفة حالة واجهاته أو حمل معالجه. **بروتوكول إدارة الشبكة البسيط (Simple Network Management Protocol – SNMP)** يسمح لنظام مراقبة مركزي بجمع هذه المعلومات تلقائياً، وبتلقي تنبيهات فورية عند حدوث مشكلة، بل وتغيير بعض الإعدادات.

**المكونات:**

- **مدير SNMP (Manager):** نظام إدارة الشبكة (NMS)، وهو البرنامج الذي يسأل ويجمع ويرسم البيانات ويطلق الإنذارات.
- **الـ SNMP Agent:** برنامج يعمل على الجهاز المُدار (مثل Router أو Switch أو Server) ويرد على المدير.
- **قاعدة معلومات الإدارة (Management Information Base – MIB):** هيكل شجري يصف المتغيرات التي يعرفها الـ Agent.
- **معرف الكائن (Object Identifier – OID):** عنوان رقمي لكل متغير في الشجرة. مثلاً `1.3.6.1.2.1.1.5.0` هو اسم النظام (sysName)، و`1.3.6.1.2.1.1.3.0` مدة التشغيل منذ الإقلاع (sysUpTime).

**العمليات:**

| العملية | الاتجاه | الوظيفة |
|---|---|---|
| Get | مدير → Agent | قراءة قيمة OID محدد |
| GetNext | مدير → Agent | قراءة الـ OID التالي في الشجرة، لتصفح جدول |
| GetBulk | مدير → Agent | قراءة كمية كبيرة دفعة واحدة (من SNMPv2c) |
| Set | مدير → Agent | تغيير قيمة، مثل إطفاء Interface |
| Trap | Agent → مدير | تنبيه غير مطلوب عند حدث، **دون إقرار** |
| Inform | Agent → مدير | تنبيه **مع إقرار**، يُعاد إرساله إذا لم يُستلم (من SNMPv2c) |

**الـ Ports:** المدير يسأل الـ Agent على **UDP 161**، والـ Agent يرسل Traps وInforms إلى المدير على **UDP 162**.

**الإصدارات:**

| الإصدار | الأمان | ملاحظات |
|---|---|---|
| SNMPv1 | سلسلة مجتمع (Community) بنص صريح | قديم |
| SNMPv2c | سلسلة مجتمع بنص صريح | أضاف GetBulk وInform، وهو الأكثر انتشاراً |
| SNMPv3 | مستخدمون مع مصادقة وتشفير | المعيار الآمن الموصى به |

سلسلة المجتمع في v1/v2c تعمل ككلمة مرور مشتركة، ولها صلاحية **RO (قراءة فقط)** أو **RW (قراءة وكتابة)**. أما SNMPv3 فيقدم ثلاثة مستويات أمان:

- **noAuthNoPriv:** اسم مستخدم فقط، دون مصادقة ولا تشفير.
- **authNoPriv:** مصادقة بخوارزمية مثل SHA، دون تشفير.
- **authPriv:** مصادقة وتشفير (مثل AES)، وهو المستوى المطلوب في الإنتاج.

**في التشغيل اليومي** يستخدم SNMP لرسم استخدام الـ Interfaces بمرور الوقت، ومراقبة المعالج والذاكرة ودرجة الحرارة، واكتشاف انقطاع الـ Interfaces فور حدوثه عبر Traps، وجرد الأجهزة. ويكمّله بروتوكول Syslog للرسائل النصية، وتحل محله تدريجياً تقنيات القياس المتدفق (Streaming telemetry) في الشبكات الحديثة.

#### مثال عملي

**إعداد SNMPv3 بمستوى authPriv، مع قراءة فقط محصورة بقائمة تحكم، وإرسال Informs:**

```text
SW1(config)# ip access-list standard NMS-ONLY
SW1(config-std-nacl)# permit 10.10.99.40
SW1(config-std-nacl)# exit
SW1(config)# snmp-server group NMS-GROUP v3 priv access NMS-ONLY
SW1(config)# snmp-server user nmsuser NMS-GROUP v3 auth sha CHANGE_ME_LAB_ONLY priv aes 128 CHANGE_ME_LAB_ONLY
SW1(config)# snmp-server host 10.10.99.40 informs version 3 priv nmsuser
SW1(config)# snmp-server enable traps snmp linkdown linkup
SW1(config)# snmp-server location DC1-ROW3-RACK7
SW1(config)# snmp-server contact noc@example.internal
SW1(config)# end
SW1# show snmp user
User name: nmsuser
Engine ID: 800000090300A0B1C2D3E401
storage-type: nonvolatile        active
Authentication Protocol: SHA
Privacy Protocol: AES128
Group-name: NMS-GROUP
```

المخرجات تمثيلية. ولاحظ أن مستخدمي SNMPv3 لا يظهرون في `show running-config` لأسباب أمنية، بل في `show snmp user`.

**حساب الاستخدام من عدادات SNMP:** يقرأ المدير العداد `ifInOctets` لـ Interface 100 ميجابت مرتين بفارق 300 ثانية، فيجد الفرق 450,000,000 بايت.

- البتات = 450,000,000 × 8 = 3,600,000,000 بت.
- المعدل = 3,600,000,000 ÷ 300 = 12,000,000 بت/ث = 12 ميجابت/ث.
- نسبة الاستخدام = 12 ÷ 100 = **12%**.

هكذا ترسم أنظمة المراقبة منحنيات الاستخدام: قراءات دورية لعدادات متزايدة، ثم حساب الفرق.

#### الأخطاء الشائعة

- **استخدام سلاسل مجتمع افتراضية مثل `public` و`private`**، أو منح صلاحية RW دون حاجة.
- **الخلط بين رقمي الـ Port:** الاستعلامات على 161 والتنبيهات على 162.
- **الظن أن Trap مضمون الوصول**؛ Inform وحده يحمل إقراراً.
- **اختيار SNMPv3 بمستوى noAuthNoPriv** والظن أنه آمن.
- **عدم حصر الوصول بقائمة تحكم**، فيستطيع أي جهاز أن يسأل الـ Agent.

#### استكشاف الأعطال

1. `show snmp` يعرض عدادات الـ Packets الواردة والصادرة وأخطاء مثل `Unknown community name` أو `Illegal operation`.
2. `show snmp user` و`show snmp group`: هل المستخدم في المجموعة الصحيحة، وبالمستوى الصحيح؟
3. `show snmp host`: هل وجهة التنبيهات وإصدارها صحيحان؟
4. تحقق من أن قوائم التحكم على المسار وعلى الـ Agent تسمح بـ UDP 161 من المدير و162 نحوه.
5. على المدير، تأكد من تطابق خوارزميات المصادقة والتشفير وكلمات مرورها مع الجهاز.

#### نقاط مهمة للامتحان

- المكونات: **Manager (NMS)** و**Agent** و**MIB** و**OID**.
- **UDP 161** للاستعلامات، و**UDP 162** للـ Traps والـ Informs.
- **الـ Trap دون إقرار، والـ Inform مع إقرار**؛ وقد ظهر GetBulk وInform في v2c.
- في v1 وv2c سلاسل مجتمع بنص صريح (RO/RW)، أما v3 فيعتمد على المستخدمين، وأقوى مستوياته **authPriv**.
- العملية Set لتغيير القيم، وGet/GetNext/GetBulk للقراءة.

#### أسئلة مراجعة

1. ما الفرق بين Trap وInform؟
   <details><summary>الإجابة</summary>كلاهما تنبيه من الـ Agent إلى المدير، لكن Inform يتطلب إقراراً من المدير ويُعاد إرساله إذا لم يُستلم، وTrap يُرسل مرة واحدة دون إقرار.</details>
2. على أي Port يستمع الـ Agent لطلبات المدير؟
   <details><summary>الإجابة</summary>UDP 161.</details>
3. ما مستوى أمان SNMPv3 الذي يوفر المصادقة والتشفير معاً؟
   <details><summary>الإجابة</summary>authPriv.</details>
4. أي عملية تستخدم لإطفاء Interface عن بعد عبر SNMP؟
   <details><summary>الإجابة</summary>Set، وتحتاج صلاحية كتابة (RW في v2c أو مجموعة v3 بصلاحية كتابة).</details>
5. عداد ifOutOctets لـ Interface 1 جيجابت زاد 3,750,000,000 بايت خلال 60 ثانية. ما نسبة الاستخدام؟
   <details><summary>الإجابة</summary>3,750,000,000 × 8 ÷ 60 = 500,000,000 بت/ث = 500 ميجابت/ث، أي 50%.</details>

#### اللابات وبنك الأسئلة

- [Lab 15-01: Management plane baseline: syslog, SNMPv3, NTP, CDP/LLDP and configuration backup](../../../ccna/15-device-management/labs/ccna-lab-15-01-syslog-snmpv3-backup/README.md) — المستوى الأساسي.
- [Lab 15-04: SNMP in Operations - MIB Views, Utilisation Polling, Traps versus Informs](../../../ccna/15-device-management/labs/ccna-lab-15-04-snmp-polling-traps-informs/README.md) — المستوى المتوسط.
- [Lab 15-03: Management-plane outage recovery: lost SSH, broken NTP, syslog and SNMP, config-register and password recovery](../../../ccna/15-device-management/labs/ccna-lab-15-03-mgmt-plane-outage-recovery/README.md) — المستوى المتقدم.
- [بنك أسئلة الموضوع 4.4](../../../questions/ccna-200-301-v1.1/4.4.yaml) — 20 سؤالاً، ويمكن حلها في [محاكي الامتحانات](../../../exam/index.html) من «اختبار موضوع».
- [وحدة CCNA 15: إدارة الأجهزة](../../../ccna/15-device-management/README.md) للشرح الكامل بالإنجليزية.

<a id="topic-4.5"></a>
### 4.5 — ميزات Syslog: المنشآت ومستويات الخطورة (Describe the use of syslog features, including facilities and severity levels)

#### الشرح

كل جهاز Cisco يولّد رسائل نصية عن أحداثه: Interface سقطت، OSPF Neighbor تغيرت حالته، مستخدم دخل، مروحة تعطلت. **Syslog** هو المعيار الذي يصف تنسيق هذه الرسائل وطريقة إرسالها إلى Server مركزي يجمعها، على **UDP 514**. وجمع السجلات مركزياً ضروري لأن ذاكرة الجهاز محدودة وتُمسح عند إعادة التشغيل، ولأن ربط الأحداث بين أجهزة مختلفة لا يتم إلا في مكان واحد.

**تنسيق رسالة IOS:**

```text
*Dec 15 10:22:31.415: %LINEPROTO-5-UPDOWN: Line protocol on Interface GigabitEthernet0/0/1, changed state to down
```

| الجزء | القيمة في المثال | المعنى |
|---|---|---|
| الختم الزمني | `Dec 15 10:22:31.415` | وقت الحدث (يحتاج `service timestamps` وNTP ليكون مفيداً). والنجمة `*` قبله تعني أن ساعة الجهاز غير متزامنة فلا يُوثق بالوقت |
| المنشأة (Facility) | `LINEPROTO` | الجزء من النظام الذي ولّد الرسالة |
| الخطورة (Severity) | `5` | مستوى الأهمية |
| الرمز (Mnemonic) | `UPDOWN` | اسم مختصر لنوع الحدث |
| النص | `Line protocol on ...` | الوصف |

ويمكن إضافة رقم تسلسلي في البداية بالأمر `service sequence-numbers`، وهو مفيد لاكتشاف الرسائل المفقودة.

**مستويات الخطورة الثمانية** هي قلب الموضوع:

| الرقم | الاسم | الكلمة في IOS | مثال |
|---|---|---|---|
| 0 | Emergency | `emergencies` | النظام غير قابل للاستخدام |
| 1 | Alert | `alerts` | يجب التصرف فوراً |
| 2 | Critical | `critical` | حالة حرجة في الـ Hardware |
| 3 | Error | `errors` | `%LINK-3-UPDOWN` |
| 4 | Warning | `warnings` | تحذيرات مثل تعارض العناوين |
| 5 | Notification | `notifications` | `%LINEPROTO-5-UPDOWN`، `%SYS-5-CONFIG_I` |
| 6 | Informational | `informational` | رسائل معلوماتية مثل تطابق قوائم التحكم |
| 7 | Debugging | `debugging` | مخرجات أوامر `debug` |

جملة تساعد على الحفظ بالإنجليزية: «**E**very **A**wesome **C**isco **E**ngineer **W**ill **N**eed **I**ce cream **D**aily». والقاعدة الحاسمة: **الرقم الأصغر أخطر**، وعندما تحدد مستوى لوجهة ما، فإنها تستقبل **ذلك المستوى وكل ما هو أخطر منه** (الأرقام الأصغر). فإعداد `warnings` (4) يرسل المستويات من 0 إلى 4.

**المنشأة بمعنييها:** في رسالة IOS، المنشأة مثل `LINK` أو `OSPF` أو `SYS` تخبرك بالمكوّن الذي ولّد الحدث. أما في بروتوكول Syslog عند الإرسال للـ Server، فتوجد **منشأة Syslog** تصنف الجهاز المرسل، وأجهزة Cisco تستخدم افتراضياً **`local7`**، ويمكن تغييرها بالأمر `logging facility local5` مثلاً، فيفرز الـ Server رسائل الـ Routers عن رسائل الـ Firewalls إلى ملفات مختلفة.

**وجهات الرسائل:**

| الوجهة | الأمر | ملاحظات |
|---|---|---|
| الـ Console | `logging console <level>` | الافتراضي debugging؛ الرسائل الكثيرة قد تبطئ الجهاز |
| VTY Sessions | `logging monitor <level>` | تظهر فقط بعد `terminal monitor` في الـ Session |
| ذاكرة الجهاز | `logging buffered <size> <level>` | تُقرأ بـ `show logging`، وتضيع عند إعادة التشغيل |
| Syslog Server | `logging host <ip>` و`logging trap <level>` | المستوى الافتراضي للـ Server informational |

#### مثال عملي

إرسال الرسائل حتى المستوى 6 إلى Server مركزي بالمنشأة `local5`، والاحتفاظ بالرسائل حتى المستوى 5 في الذاكرة، وإظهار التحذيرات فقط على الـ Console:

```text
R1(config)# service timestamps log datetime msec localtime show-timezone
R1(config)# service sequence-numbers
R1(config)# logging buffered 32768 notifications
R1(config)# logging console warnings
R1(config)# logging host 10.10.99.30
R1(config)# logging trap informational
R1(config)# logging facility local5
R1(config)# logging source-interface Loopback0
R1(config)# end
R1# show logging
Syslog logging: enabled (0 messages dropped, 0 messages rate-limited, ...)
    Console logging: level warnings, 12 messages logged, xml disabled,
    Monitor logging: level debugging, 0 messages logged, xml disabled,
    Buffer logging:  level notifications, 41 messages logged, xml disabled,
    Trap logging: level informational, 58 message lines logged
        Logging to 10.10.99.30  (udp port 514, audit disabled,
              link up),
              58 message lines logged,
...
000041: Dec 15 13:22:31.415 AST: %SYS-5-CONFIG_I: Configured from console by netadmin on vty0 (10.10.99.25)
```

المخرجات تمثيلية. قرر الآن أين تظهر كل رسالة:

| الرسالة | الخطورة | الـ Console (≤4) | الذاكرة (≤5) | الـ Server (≤6) |
|---|---|---|---|---|
| `%LINK-3-UPDOWN` | 3 | نعم | نعم | نعم |
| `%LINEPROTO-5-UPDOWN` | 5 | لا | نعم | نعم |
| `%SEC-6-IPACCESSLOGP` | 6 | لا | لا | نعم |
| مخرجات `debug` | 7 | لا | لا | لا |

#### الأخطاء الشائعة

- **عكس معنى الأرقام**: الظن أن 7 أخطر من 0.
- **الظن أن اختيار مستوى يرسل ذلك المستوى وحده**، بينما يرسل كل ما هو أخطر منه أيضاً.
- **عدم رؤية الرسائل في SSH Session** لنسيان `terminal monitor`.
- **سجلات بلا وقت صحيح** لغياب NTP أو `service timestamps`، فلا يمكن ربط الأحداث.
- **تفعيل debugging على الـ Console في جهاز مشغول**، فيتباطأ أو يتوقف عن الاستجابة.

#### استكشاف الأعطال

1. `show logging`: مستويات كل وجهة، وعدد الرسائل، وحالة الاتصال بالـ Server.
2. الـ Server لا يستقبل: تحقق من `logging host` و`logging trap`، ومن الوصول إلى الـ Server من عنوان المصدر، ومن قوائم التحكم على UDP 514.
3. الرسائل لا تظهر في VTY Session: نفّذ `terminal monitor` وتحقق من `logging monitor`.
4. الأوقات غير منطقية: `show clock detail` و`show ntp status`.
5. ابحث في الذاكرة بالتصفية، مثل `show logging | include UPDOWN`.

#### نقاط مهمة للامتحان

- Syslog على **UDP 514**.
- المستويات: **0 Emergency، و1 Alert، و2 Critical، و3 Error، و4 Warning، و5 Notification، و6 Informational، و7 Debugging**.
- اختيار مستوى يشمل **ذلك المستوى وكل الأرقام الأصغر**.
- التنسيق: `%FACILITY-SEVERITY-MNEMONIC: description`، والمنشأة الافتراضية للـ Server **local7**.
- `terminal monitor` لرؤية الرسائل في SSH/Telnet، و`logging buffered` للذاكرة، و`logging host` للـ Server.

#### أسئلة مراجعة

1. ما خطورة الرسالة `%OSPF-5-ADJCHG`، وما اسم هذا المستوى؟
   <details><summary>الإجابة</summary>5، أي Notification.</details>
2. ضبطت `logging trap errors`. أي المستويات تصل إلى الـ Server؟
   <details><summary>الإجابة</summary>المستويات من 0 إلى 3: Emergency وAlert وCritical وError.</details>
3. لماذا لا يرى مهندس متصل عبر SSH رسائل Syslog رغم أنها تظهر على الـ Console؟
   <details><summary>الإجابة</summary>لأن عرض الرسائل في VTY Sessions يحتاج الأمر `terminal monitor` في الـ Session نفسها.</details>
4. ما الفرق بين المنشأة `LINK` في رسالة IOS والمنشأة `local7`؟
   <details><summary>الإجابة</summary>`LINK` تحدد المكوّن داخل IOS الذي ولّد الحدث، و`local7` هي منشأة Syslog التي يصنف بها الـ Server الجهاز المرسل، وهي القيمة الافتراضية في Cisco.</details>
5. لماذا يُعد NTP شرطاً عملياً لنظام Syslog مركزي مفيد؟
   <details><summary>الإجابة</summary>لأن ربط الأحداث بين أجهزة مختلفة يعتمد على تطابق أوقاتها، وبدون تزامن تظهر الأحداث بترتيب مضلل.</details>

#### اللابات وبنك الأسئلة

- [Lab 15-01: Management plane baseline: syslog, SNMPv3, NTP, CDP/LLDP and configuration backup](../../../ccna/15-device-management/labs/ccna-lab-15-01-syslog-snmpv3-backup/README.md) — المستوى الأساسي.
- [Lab 12-02: Multi-Subnet NAT/PAT with Port Forwarding, NTP Hierarchy and Syslog Timestamps](../../../ccna/12-ip-services-dhcp-dns-nat-ntp/labs/ccna-lab-12-02-multi-subnet-nat-ntp-syslog/README.md) — المستوى المتوسط.
- [Lab 15-02: Configuration archive, change logging, safe rollback and IOS image, boot and licence verification](../../../ccna/15-device-management/labs/ccna-lab-15-02-config-archive-image-lifecycle/README.md) — المستوى المتوسط.
- [Lab 15-03: Management-plane outage recovery: lost SSH, broken NTP, syslog and SNMP, config-register and password recovery](../../../ccna/15-device-management/labs/ccna-lab-15-03-mgmt-plane-outage-recovery/README.md) — المستوى المتقدم.
- [بنك أسئلة الموضوع 4.5](../../../questions/ccna-200-301-v1.1/4.5.yaml) — 20 سؤالاً، ويمكن حلها في [محاكي الامتحانات](../../../exam/index.html) من «اختبار موضوع».
- [وحدة CCNA 15: إدارة الأجهزة](../../../ccna/15-device-management/README.md) للشرح الكامل بالإنجليزية.

<a id="topic-4.6"></a>
### 4.6 — إعداد عميل DHCP ووكيل الترحيل والتحقق منهما (Configure and verify DHCP client and relay)

#### الشرح

يتناول هذا الهدف دورين يؤديهما جهاز Cisco في عملية DHCP غير دور الـ Server (الذي شرحناه في 4.3): أن يكون **Client** يحصل على عنوانه من Server، وأن يكون **Relay agent** يوصل طلبات الـ Clients إلى Server في شبكة أخرى.

**الـ Router أو الـ Switch كـ DHCP Client.** الحالة الأشهر هي Router في فرع أو مكتب صغير متصل بمزود خدمة يعطي عنواناً متغيراً على الـ Interface الخارجية. الإعداد أمر واحد على الـ Interface: `ip address dhcp`. يحصل الـ Router حينها على العنوان والـ Mask، ويضيف تلقائياً **مساراً افتراضياً** نحو الـ Gateway الذي أعلنه الـ Server (بـ Administrative Distance 254)، ما لم يُمنع ذلك. وتظهر القيمة `DHCP` في عمود Method لهذه الـ Interface في مخرجات `show ip interface brief`. والـ Switch في الطبقة الثانية يمكنه بالمثل أخذ عنوان إدارته بالأمر `ip address dhcp` على الـ SVI.

**مشكلة الـ Broadcast.** رسالة Discover تُرسل **بثاً** إلى `255.255.255.255`، والـ Routers **لا تمرر الـ Broadcast** بين الشبكات. فإذا كان الـ DHCP Server المركزي في شبكة الـ Servers `10.10.99.0/24` والـ Clients في VLAN 10 `192.168.10.0/24`، فلن تصل طلباتهم إليه أبداً. الحل ليس وضع Server في كل شبكة، بل **ترحيل DHCP (DHCP relay)**.

**كيف يعمل الترحيل؟** نضع على الـ Interface التي تستقبل الـ Broadcast من الـ Clients، أي **بوابتهم الافتراضية** (الـ Interface في الـ Router أو الـ SVI)، الأمر `ip helper-address <server-ip>`. عندها:

1. يستقبل الـ Router رسالة Discover المرسلة Broadcast من الـ Client على تلك الـ Interface.
2. يحوّلها إلى رسالة **أحادية (Unicast)** موجهة إلى عنوان الـ Server.
3. يضع في الحقل **giaddr (Gateway IP address)** عنوان الـ Interface التي وصل منها الطلب، مثل `192.168.10.1`.
4. يرى الـ Server قيمة giaddr، فيختار **المجمّع الذي يطابق تلك الشبكة**، ويرد إلى الـ Router.
5. يمرر الـ Router الرد إلى الـ Client في شبكته.

حقل giaddr هو ما يسمح لـ Server واحد بخدمة عشرات الشبكات، لأنه يخبره من أي شبكة جاء الطلب.

ملاحظة: الأمر `ip helper-address` لا يرحّل DHCP وحده، بل يرحّل افتراضياً الـ Broadcast الموجه إلى **ثمانية UDP Ports**: Time (37)، وTACACS (49)، وDNS (53)، وBOOTP/DHCP للـ Server (67) وللـ Client (68)، وTFTP (69)، وخدمة أسماء NetBIOS (137)، وخدمة مخططات NetBIOS (138). ويمكن تعديل هذه القائمة بالأمر العام `ip forward-protocol udp <port>` أو حذف Port منها بصيغة `no`.

| الدور | الأمر | أين يوضع |
|---|---|---|
| DHCP Server | `ip dhcp pool <name>` | الـ Router الذي يعمل كـ Server (في الوضع العام) |
| DHCP Client | `ip address dhcp` | الـ Interface التي تحتاج عنواناً |
| Relay Agent | `ip helper-address <server>` | الـ Interface المواجهة للـ Clients (بوابتهم) |

#### مثال عملي

```mermaid
graph LR
  PC["PC في VLAN 10"] -- "Discover بث" --> DSW1["DSW1<br/>Vlan10 = 192.168.10.1<br/>ip helper-address 10.10.99.5"]
  DSW1 -- "Unicast، giaddr=192.168.10.1" --> SRV["خادم DHCP<br/>10.10.99.5"]
  SRV -- "Offer إلى 192.168.10.1" --> DSW1
  DSW1 -- "Offer" --> PC
  ISP["مزود الخدمة"] -- "DHCP" --> R1["R1 Gi0/0/0<br/>ip address dhcp"]
```

**الترحيل على DSW1، وهو Switch من الطبقة الثالثة:**

```text
DSW1(config)# interface Vlan10
DSW1(config-if)# ip address 192.168.10.1 255.255.255.0
DSW1(config-if)# ip helper-address 10.10.99.5
DSW1(config-if)# end
DSW1# show ip interface Vlan10 | include Helper
  Helper address is 10.10.99.5
```

وعلى الـ Server (إن كان Cisco Router) مجمّع للشبكة `192.168.10.0/24` كما في 4.3، وبعد حصول الـ Client على عنوان يظهر في `show ip dhcp binding` على الـ Server.

**إعداد R1 كـ DHCP Client على الـ Interface الخارجية:**

```text
R1(config)# interface GigabitEthernet0/0/0
R1(config-if)# ip address dhcp
R1(config-if)# no shutdown
R1(config-if)# end
%DHCP-6-ADDRESS_ASSIGN: Interface GigabitEthernet0/0/0 assigned DHCP address 203.0.113.34, mask 255.255.255.224, hostname R1
R1# show ip interface brief | include 0/0/0
GigabitEthernet0/0/0   203.0.113.34    YES DHCP   up                    up
R1# show dhcp lease
Temp IP addr: 203.0.113.34  for peer on Interface: GigabitEthernet0/0/0
Temp  sub net mask: 255.255.255.224
   DHCP Lease server: 203.0.113.1, state: 5 Bound
   DHCP transaction id: 1A2B
   Lease: 86400 secs,  Renewal: 43200 secs,  Rebind: 75600 secs
...
R1# show ip route static | include 0.0.0.0
S*    0.0.0.0/0 [254/0] via 203.0.113.1
```

المخرجات تمثيلية. لاحظ أن التجديد عند 43200 ثانية (50% من 86400) والـ Rebind عند 75600 ثانية (87.5%)، والـ Default Route بـ Administrative Distance 254.

#### الأخطاء الشائعة

- **وضع `ip helper-address` على الـ Interface المواجهة للـ Server** بدلاً من الـ Interface المواجهة للـ Clients.
- **غياب مجمّع على الـ Server يطابق giaddr**، فيصل الطلب لكن الـ Server لا يجد شبكة يعطي منها.
- **غياب مسار عائد من الـ Server إلى شبكة الـ Clients**، فلا يصل الـ Offer إلى الـ Router.
- **قائمة تحكم تحجب UDP 67/68** بين الـ Router والـ Server.
- **نسيان أن `ip address dhcp` يضيف مساراً افتراضياً بمسافة 254**، فيعلو عليه أي Static Route آخر بمسافة 1.

#### استكشاف الأعطال

1. الـ Client يأخذ `169.254.x.x`: تحقق في `show ip interface <gateway-if>` من وجود Helper address.
2. على الـ Server: `show ip dhcp pool` و`show ip dhcp server statistics`، وهل يزداد عداد DISCOVER؟
3. `ping 10.10.99.5 source Vlan10` من الـ Router المرحّل، لأن الـ Server سيرد إلى عنوان giaddr.
4. `debug ip dhcp server packet` على الـ Server أو `debug ip udp` في المختبر لرؤية الرسائل.
5. على الـ Router الذي يعمل كـ Client: `show dhcp lease` و`show ip interface brief`، و`release dhcp <if>` ثم `renew dhcp <if>` لإعادة المحاولة.

#### نقاط مهمة للامتحان

- DHCP Client على الـ Router: `ip address dhcp` على الـ Interface، ويُضاف Default Route بمسافة **254**.
- الترحيل: `ip helper-address <server>` على **الـ Interface المواجهة للـ Clients**.
- الـ Agent يحول الـ Broadcast إلى **Unicast** ويضع عنوان الـ Interface في **giaddr** ليختار الـ Server المجمّع الصحيح.
- `ip helper-address` يرحّل افتراضياً 8 UDP Ports: 37 و49 و53 و67 و68 و69 و137 و138.
- التحقق: `show ip interface` (Helper address)، و`show dhcp lease`، و`show ip dhcp binding`.

#### أسئلة مراجعة

1. على أي Interface يوضع `ip helper-address`؟
   <details><summary>الإجابة</summary>على الـ Interface التي تستقبل الـ Broadcast من الـ Clients، أي بوابتهم الافتراضية في شبكتهم.</details>
2. ما وظيفة الحقل giaddr في رسالة DHCP المرحّلة؟
   <details><summary>الإجابة</summary>يحمل عنوان الـ Interface في الـ Agent التي وصل منها الطلب، فيختار الـ Server المجمّع المطابق لتلك الشبكة ويرسل الرد إلى ذلك العنوان.</details>
3. لماذا لا تصل رسالة Discover إلى Server في شبكة أخرى دون ترحيل؟
   <details><summary>الإجابة</summary>لأنها Broadcast، والـ Routers لا تمرر الـ Broadcast بين الشبكات.</details>
4. ما الأمر الذي يجعل Interface في Router تحصل على عنوانها من مزود الخدمة؟
   <details><summary>الإجابة</summary>`ip address dhcp` على تلك الـ Interface.</details>
5. الـ Server يستقبل الطلبات المرحّلة من VLAN 30 لكن الـ Clients لا يحصلون على عناوين. اذكر سببين.
   <details><summary>الإجابة</summary>لا يوجد على الـ Server مجمّع لشبكة VLAN 30، أو لا يوجد مسار من الـ Server إلى عنوان giaddr في VLAN 30 فلا يصل الرد.</details>

#### اللابات وبنك الأسئلة

- [Lab 12-01: DHCP server and relay, DNS client, static NAT with PAT, and authenticated NTP](../../../ccna/12-ip-services-dhcp-dns-nat-ntp/labs/ccna-lab-12-01-dhcp-dns-nat-ntp/README.md) — المستوى الأساسي.
- [Lab 11-02: Campus WLC Integration - LAG, DHCP Relay, AP Groups, Guest Isolation and a FlexConnect Branch](../../../ccna/11-wireless-networking/labs/ccna-lab-11-02-campus-wlc-integration/README.md) — المستوى المتوسط.
- [Lab 07-03: Inter-VLAN Routing Fault Hunt - ROAS, SVIs and DHCP Relay](../../../ccna/07-inter-vlan-routing/labs/ccna-lab-07-03-inter-vlan-fault-hunt/README.md) — المستوى المتقدم.
- [Lab 12-03: IP Services Fault Hunt - DHCP Relay, NAT ACL, DNS Option and NTP Authentication](../../../ccna/12-ip-services-dhcp-dns-nat-ntp/labs/ccna-lab-12-03-ip-services-troubleshooting/README.md) — المستوى المتقدم.
- [بنك أسئلة الموضوع 4.6](../../../questions/ccna-200-301-v1.1/4.6.yaml) — 20 سؤالاً، ويمكن حلها في [محاكي الامتحانات](../../../exam/index.html) من «اختبار موضوع».
- [وحدة CCNA 12: خدمات IP: DHCP وDNS وNAT وNTP](../../../ccna/12-ip-services-dhcp-dns-nat-ntp/README.md) للشرح الكامل بالإنجليزية.

<a id="topic-4.7"></a>
### 4.7 — سلوك التمرير لكل قفزة في جودة الخدمة (Explain the forwarding per-hop behavior (PHB) for QoS such as classification, marking, queuing, congestion, policing, and shaping)

#### الشرح

حين تتسع الـ Link لكل الحركة، لا توجد مشكلة. لكن عند **الازدحام (Congestion)**، أي حين تصل Packets أسرع مما تستطيع الـ Interface إرساله، تتكدس الـ Packets في **Queue**، فيرتفع **التأخير (Delay)** و**الـ Jitter**، وعند امتلاء الـ Queue تُسقط الـ Packets (**Loss**). نقل ملف يتحمل ذلك لأن TCP يعيد الإرسال، أما المكالمة الصوتية فلا. التوصيات المعتادة للصوت: تأخير في اتجاه واحد لا يتجاوز **150 ملي ثانية**، وتذبذب لا يتجاوز **30 ملي ثانية**، وفقد لا يتجاوز **1%**.

**الـ QoS (Quality of Service)** مجموعة أدوات تعطي كل نوع من الحركة معاملة مناسبة. و**سلوك الـ Forwarding لكل Hop (Per-Hop Behavior – PHB)** يعني أن كل جهاز في المسار يقرر وحده كيف يعامل الـ Packet بناء على علامتها، دون حجز مسبق للموارد على طول المسار. هذا هو نموذج **DiffServ**. وأدوات PHB هي:

**1. التصنيف (Classification).** التعرف على نوع الحركة: بقائمة تحكم (عناوين وPorts)، أو بعلامة موجودة، أو بالتعرف على التطبيق عبر **NBAR**. التصنيف العميق مكلف، فيُفضَّل إجراؤه مرة واحدة قرب المصدر.

**2. الوسم (Marking).** كتابة قيمة في الـ Packet لكي لا تحتاج الأجهزة التالية إلى إعادة التصنيف:

- **CoS:** 3 بتات في الـ 802.1Q Tag (الطبقة الثانية، قيم 0–7)، ويضيع عند إزالة الـ Tag.
- **IP Precedence:** أول 3 بتات من بايت ToS في الـ IP Header (قديم).
- **DSCP:** 6 بتات في الحقل نفسه (قيم 0–63)، ويبقى مع الـ Packet عبر الـ Routers.

| علامة DSCP | القيمة العشرية | الاستخدام المعتاد |
|---|---|---|
| EF (Expedited Forwarding) | 46 | الصوت |
| AF41 | 34 | الفيديو التفاعلي |
| AF31 | 26 | تطبيقات حرجة |
| AF21 | 18 | بيانات المعاملات |
| AF11 | 10 | البيانات الكبيرة |
| CS3 | 24 | إشارات المكالمات (Signaling) |
| CS0 / Default | 0 | أفضل جهد |

قيم **AF** تتبع الصيغة **AFxy = 8x + 2y**، حيث x الفئة (1–4، الأعلى أفضل في الـ Queue) وy أولوية الإسقاط (1–3، **الأعلى يُسقط أولاً**). مثلاً AF31 = 26 وAF33 = 30.

**حد الثقة (Trust boundary)** هو النقطة التي تبدأ عندها الشبكة بقبول العلامات. عادة هو الـ Port على الـ Switch المتصل بهاتف IP: نثق بعلامات الهاتف، ونعيد وسم ما يأتي من الحاسوب، لأن المستخدم يستطيع وسم حركته بـ EF ليحصل على أولوية لا يستحقها.

**3. الـ Queues (Queuing).** عند الازدحام، توزع الـ Packets على عدة Queues ويقرر **المجدول (Scheduler)** أيها يُرسل:

- **FIFO:** Queue واحد، الأول يدخل الأول يخرج.
- **CBWFQ (Class-Based Weighted Fair Queuing):** Queue لكل فئة مع **حد أدنى مضمون** من الـ Bandwidth.
- **LLQ (Low Latency Queuing):** CBWFQ مضافاً إليه **Queue أولوية صارم** يُخدم أولاً دائماً، للصوت والفيديو التفاعلي، مع **سقف** يمنعه من خنق الـ Queues الأخرى.

**4. تجنب الازدحام (Congestion avoidance).** حين يمتلئ الـ Queue تُسقط كل الـ Packets الجديدة (**Tail drop**)، فتتباطأ كل الـ TCP Sessions معاً ثم تتسارع معاً، وهذا يسمى **التزامن العام لـ TCP (TCP global synchronization)** ويهدر السعة. أداة **WRED (Weighted Random Early Detection)** تُسقط حزماً عشوائية **قبل** امتلاء الـ Queue، وتختار أولاً الـ Packets ذات أولوية الإسقاط الأعلى، فتتباطأ بعض الـ Sessions فقط.

**5. التقييد (Policing) والتشكيل (Shaping).** كلاهما يفرض حداً للسرعة، لكن بأسلوبين مختلفين:

| الخاصية | Policing | Shaping |
|---|---|---|
| ما يفعله بالحركة الزائدة | يسقطها أو يعيد وسمها | يؤخرها في Queue |
| الأثر على التأخير | لا يضيف تأخيراً | يضيف تأخيراً |
| شكل الحركة الناتجة | متقطع (Bursty) | منتظم وسلس |
| الاتجاه | وارد أو صادر | صادر فقط |
| الاستخدام المعتاد | مزود الخدمة على حافة شبكته، تحديد حركة غير مرغوبة | جهة الـ Client لكي لا تتجاوز السرعة المتعاقد عليها فيُسقطها المزود |

#### مثال عملي

يتصل الـ Branch Router بمزود خدمة عبر Link فعلي سرعته 1 جيجابت، لكن العقد 50 ميجابت فقط. نشكّل الحركة إلى 50 ميجابت، وداخل هذا الحد نعطي الصوت أولوية صارمة والفيديو حداً مضموناً:

```text
R1(config)# class-map match-any VOICE
R1(config-cmap)# match dscp ef
R1(config-cmap)# class-map match-any VIDEO
R1(config-cmap)# match dscp af41
R1(config-cmap)# exit
R1(config)# policy-map WAN-QUEUING
R1(config-pmap)# class VOICE
R1(config-pmap-c)# priority percent 20
R1(config-pmap-c)# class VIDEO
R1(config-pmap-c)# bandwidth percent 30
R1(config-pmap-c)# class class-default
R1(config-pmap-c)# fair-queue
R1(config-pmap-c)# random-detect dscp-based
R1(config-pmap-c)# exit
R1(config-pmap)# exit
R1(config)# policy-map WAN-SHAPE-50M
R1(config-pmap)# class class-default
R1(config-pmap-c)# shape average 50000000
R1(config-pmap-c)# service-policy WAN-QUEUING
R1(config-pmap-c)# exit
R1(config-pmap)# exit
R1(config)# interface GigabitEthernet0/0/0
R1(config-if)# service-policy output WAN-SHAPE-50M
```

**قراءة الـ Policy:**

- `shape average 50000000` ينشئ ازدحاماً «مصطنعاً» عند 50 ميجابت، فتعمل الـ Queues الداخلية رغم أن سرعة الـ Link الفعلية 1 جيجابت.
- الصوت: Queue أولوية صارم حتى 20% من 50 ميجابت = 10 ميجابت.
- الفيديو: 30% مضمونة = 15 ميجابت عند الازدحام.
- الباقي: Queues عادلة مع WRED حسب DSCP.

**حساب حجم الدفعة للتشكيل:** إذا عمل المشكّل بفترة زمنية Tc = 10 ملي ثانية، فالكمية المسموح بها في كل فترة Bc = CIR × Tc = 50,000,000 × 0.01 = 500,000 بت = 62,500 بايت.

التحقق: `show policy-map interface GigabitEthernet0/0/0 output` يعرض لكل فئة عدد الـ Packets المطابقة والمسقطة وحالة الـ Queue.

#### الأخطاء الشائعة

- **الظن أن QoS يزيد السعة.** هو يقرر من يُعاقب عند الازدحام فقط، ولا تعمل آلية الـ Queuing إلا عند الازدحام.
- **الخلط بين Policing وShaping**: الأول يُسقط، والثاني يؤخر.
- **إعطاء الـ Priority Queue نسبة كبيرة جداً**، فتُخنق باقي الفئات.
- **الوثوق بعلامات الحواسيب** بدلاً من وضع حد الثقة عند الهاتف أو الـ Switch.
- **عكس معنى y في AFxy**: الرقم الأعلى يُسقط أولاً، لا أخيراً.
- **تطبيق الـ Queues على Interface سريعة دون تشكيل** حين يكون الاختناق في شبكة المزود.

#### استكشاف الأعطال

1. `show policy-map interface <if>`: هل تزداد عدادات المطابقة للفئات؟ إذا بقيت صفراً، فالتصنيف لا يطابق.
2. تحقق من العلامات فعلاً بالتقاط الـ Packets: هل يصل الصوت بـ DSCP 46؟
3. `show class-map` و`show policy-map` لمراجعة شروط المطابقة والترتيب.
4. فقد في فئة الصوت يعني أن سقف الـ Priority Queue أصغر من حجم المكالمات الفعلي.
5. على الـ Switches، تحقق من إعداد الثقة على الـ Ports المتصلة بالهواتف وفق المنصة المستخدمة.

#### نقاط مهمة للامتحان

- أدوات PHB: **التصنيف، الوسم (Marking)، الـ Queues، تجنب الازدحام، التقييد، التشكيل**.
- **EF = 46** للصوت، **AFxy = 8x + 2y**، وCS3 = 24، والافتراضي 0. ويتكون DSCP من 6 بتات وCoS من 3 بتات.
- **LLQ = Queue أولوية صارم + CBWFQ**؛ الصوت في الـ Priority Queue.
- **WRED** يمنع التزامن العام لـ TCP بإسقاط مبكر عشوائي.
- **الـ Policing يُسقط/يعيد الوسم**، و**الـ Shaping يؤخر** ويعمل على الحركة الصادرة.
- أهداف الصوت: تأخير ≤ 150 ms، تذبذب ≤ 30 ms، فقد ≤ 1%.

#### أسئلة مراجعة

1. احسب القيمة العشرية لـ AF23.
   <details><summary>الإجابة</summary>8 × 2 + 2 × 3 = 22.</details>
2. أيهما يضيف تأخيراً إلى الحركة الزائدة: Policing أم Shaping؟
   <details><summary>الإجابة</summary>Shaping، لأنه يحتفظ بالحركة الزائدة في Queue ويرسلها لاحقاً. أما Policing فيُسقطها أو يعيد وسمها فوراً.</details>
3. ما المشكلة التي يعالجها WRED؟
   <details><summary>الإجابة</summary>التزامن العام لـ TCP الناتج عن Tail drop، حيث تتباطأ كل الـ Sessions معاً ثم تتسارع معاً فتُهدر السعة.</details>
4. لماذا يوضع حد الثقة عند الـ Port المتصل بالهاتف لا عند الحاسوب؟
   <details><summary>الإجابة</summary>لأن الهاتف جهاز موثوق يضع علامات صحيحة، بينما يستطيع المستخدم وسم حركة حاسوبه بعلامات عالية دون استحقاق.</details>
5. ما الفرق بين CBWFQ وLLQ؟
   <details><summary>الإجابة</summary>CBWFQ يضمن حداً أدنى من الـ Bandwidth لكل فئة، وLLQ يضيف إليه Queue أولوية صارماً يُخدم دائماً أولاً لحركة الصوت والفيديو التفاعلي.</details>

#### اللابات وبنك الأسئلة

- [Lab 19-01: QoS classification and marking at the trust boundary with MQC](../../../ccna/19-qos-fundamentals/labs/ccna-lab-19-01-classification-marking/README.md) — المستوى الأساسي.
- [Lab 19-02: LLQ, CBWFQ and WRED under a shaper on a branch WAN edge](../../../ccna/19-qos-fundamentals/labs/ccna-lab-19-02-llq-cbwfq-wan-edge/README.md) — المستوى المتوسط.
- [Lab 19-03: Policing vs shaping on a sub-rate WAN and QoS troubleshooting - untrusted EF, mis-classified voice, shaper and LLQ faults](../../../ccna/19-qos-fundamentals/labs/ccna-lab-19-03-policing-shaping-troubleshooting/README.md) — المستوى المتقدم.
- [بنك أسئلة الموضوع 4.7](../../../questions/ccna-200-301-v1.1/4.7.yaml) — 20 سؤالاً، ويمكن حلها في [محاكي الامتحانات](../../../exam/index.html) من «اختبار موضوع».
- [وحدة CCNA 19: أساسيات الـ QoS](../../../ccna/19-qos-fundamentals/README.md) للشرح الكامل بالإنجليزية.

<a id="topic-4.8"></a>
### 4.8 — إعداد أجهزة الشبكة للوصول عن بعد بـ SSH (Configure network devices for remote access using SSH)

#### الشرح

**الصدفة الآمنة (Secure Shell – SSH)** تعطي المهندس سطر أوامر عن بعد كما يفعل Telnet، لكن مع **تشفير الـ Session كاملة** و**التحقق من هوية الجهاز** بمفتاحه العام. تعمل على **TCP 22**، والنسخة المطلوبة اليوم هي **SSHv2**، لأن النسخة الأولى فيها نقاط ضعف معروفة.

**المتطلبات على جهاز Cisco بالترتيب:**

1. **تغيير الـ Hostname الافتراضي:** `hostname R1`، لأن اسم المفاتيح يُبنى منه.
2. **اسم نطاق:** `ip domain name example.internal`، وهو الجزء الثاني من اسم المفاتيح.
3. **زوج مفاتيح RSA:** `crypto key generate rsa modulus 2048`. توليد المفاتيح هو ما **يفعّل SSH**، وطول 768 بت على الأقل مطلوب لـ SSHv2، والموصى به 2048 أو أكثر.
4. **فرض النسخة الثانية:** `ip ssh version 2`.
5. **مصادقة:** مستخدم محلي بـ `username <name> secret <password>`، أو AAA مع Server مركزي.
6. **خطوط VTY:** `login local` (أو قائمة AAA)، و`transport input ssh` لمنع Telnet.
7. **على الـ Switch في الطبقة الثانية:** عنوان IP على الـ SVI المخصصة للإدارة، و`ip default-gateway`، وإلا فلا يمكن الوصول إليه أصلاً.

**تحسينات أمنية:**

- `ip ssh time-out 60`: الـ Timeout المسموح لإكمال المصادقة بالثواني (الافتراضي 120).
- `ip ssh authentication-retries 3`: عدد المحاولات (الافتراضي 3).
- `access-class <acl> in` على خطوط VTY: يحصر مصادر الإدارة في شبكة الإدارة فقط.
- `exec-timeout 10 0`: إغلاق الـ Session الخاملة بعد 10 دقائق.
- `login block-for` لإبطاء هجمات التخمين.

| المقارنة | Telnet | SSH |
|---|---|---|
| الـ Port | TCP 23 | TCP 22 |
| التشفير | لا شيء، نص صريح | الـ Session كاملة |
| التحقق من هوية الجهاز | لا | نعم، بمفتاح الـ Host |
| المتطلبات على IOS | خطوط VTY وكلمة مرور | Hostname واسم نطاق ومفاتيح RSA ومستخدم |
| الاستخدام المقبول | مختبرات معزولة فقط | الإدارة الحقيقية دائماً |

#### مثال عملي

إعداد SSH كامل على SW1، وهو Switch من الطبقة الثانية، مع حصر الإدارة في الشبكة `10.10.99.0/24`:

```text
Switch(config)# hostname SW1
SW1(config)# ip domain name example.internal
SW1(config)# crypto key generate rsa modulus 2048
The name for the keys will be: SW1.example.internal
% The key modulus size is 2048 bits
% Generating 2048 bit RSA keys, keys will be non-exportable...
[OK] (elapsed time was 2 seconds)
%SSH-5-ENABLED: SSH 1.99 has been enabled
SW1(config)# ip ssh version 2
SW1(config)# ip ssh time-out 60
SW1(config)# username netadmin privilege 15 secret CHANGE_ME_LAB_ONLY
SW1(config)# ip access-list standard MGMT-HOSTS
SW1(config-std-nacl)# permit 10.10.99.0 0.0.0.255
SW1(config-std-nacl)# exit
SW1(config)# line vty 0 15
SW1(config-line)# login local
SW1(config-line)# transport input ssh
SW1(config-line)# access-class MGMT-HOSTS in
SW1(config-line)# exec-timeout 10 0
SW1(config-line)# exit
SW1(config)# interface Vlan99
SW1(config-if)# ip address 10.10.99.11 255.255.255.0
SW1(config-if)# no shutdown
SW1(config-if)# exit
SW1(config)# ip default-gateway 10.10.99.1
SW1(config)# end
SW1# show ip ssh
SSH Enabled - version 2.0
Authentication methods:publickey,keyboard-interactive,password
Authentication timeout: 60 secs; Authentication retries: 3
...
```

المخرجات تمثيلية. لاحظ أن الرسالة بعد توليد المفاتيح تقول `SSH 1.99`، أي أن الجهاز يقبل النسختين، حتى يُفرض SSHv2 بالأمر `ip ssh version 2`، فيتحول السطر إلى `version 2.0`.

الاتصال من محطة الإدارة والتحقق من الـ Session:

```text
admin@mgmt:~$ ssh netadmin@10.10.99.11
(netadmin@10.10.99.11) Password:
SW1# show ssh
Connection Version Mode Encryption  Hmac         State           Username
0          2.0     IN   aes256-ctr  hmac-sha2-256 Session started netadmin
0          2.0     OUT  aes256-ctr  hmac-sha2-256 Session started netadmin
```

المخرجات تمثيلية. كل SSH Session تظهر بسطرين، واحد لكل اتجاه (IN وOUT)، مع خوارزمية التشفير والتحقق المتفق عليها.

#### الأخطاء الشائعة

- **محاولة توليد المفاتيح قبل ضبط اسم النطاق**، فيرفض IOS ويطلب تعريف اسم نطاق.
- **`login` بدلاً من `login local`**، فتطلب الخطوط كلمة مرور الخط لا المستخدم المحلي، ويفشل SSH.
- **نسيان `transport input ssh`**، فيبقى Telnet مقبولاً.
- **استخدام مفتاح صغير جداً**، أقل من 768 بت، فلا يعمل SSHv2.
- **ضبط خطوط VTY من 0 إلى 4 فقط** وترك 5 إلى 15 بإعداد مختلف على الـ Switches.
- **نسيان `ip default-gateway` على الـ Switch في الطبقة الثانية**، فيعمل SSH من شبكة الإدارة فقط.

#### استكشاف الأعطال

1. `show ip ssh`: هل SSH مفعّل وما النسخة؟ إذا كان معطلاً فالمفاتيح غير موجودة.
2. `show crypto key mypubkey rsa`: هل المفاتيح موجودة وبالطول المطلوب؟
3. `show running-config | section line vty`: `login local` و`transport input ssh` و`access-class`.
4. `show access-lists MGMT-HOSTS`: هل تزداد عدادات المطابقة أو الرفض عند المحاولة؟
5. اختبر الوصول الشبكي أولاً: `ping` من محطة الإدارة إلى عنوان الإدارة، ثم من الجهاز إلى بوابته.
6. `debug ip ssh` في المختبر لرؤية مراحل التفاوض والمصادقة.

#### نقاط مهمة للامتحان

- SSH على **TCP 22**، وTelnet على TCP 23 دون تشفير.
- الخطوات: **hostname** ثم **ip domain name** ثم **crypto key generate rsa** ثم **ip ssh version 2** ثم **username** ثم **line vty: login local + transport input ssh**.
- SSHv2 يحتاج مفتاح RSA بطول **768 بت على الأقل**، والموصى به 2048.
- `access-class` على خطوط VTY يحصر مصادر الإدارة.
- القيم الافتراضية: الـ Timeout المسموح للمصادقة 120 ثانية، وعدد المحاولات 3.

#### أسئلة مراجعة

1. لماذا يجب ضبط الـ Hostname واسم النطاق قبل توليد مفاتيح RSA؟
   <details><summary>الإجابة</summary>لأن IOS يسمي زوج المفاتيح بصيغة hostname.domain، ويرفض التوليد دون اسم نطاق أو بالـ Hostname الافتراضي.</details>
2. ما الأمر الذي يمنع Telnet على خطوط VTY ويسمح بـ SSH فقط؟
   <details><summary>الإجابة</summary>`transport input ssh`.</details>
3. بعد توليد المفاتيح يعرض `show ip ssh` النسخة 1.99. ماذا تعني، وكيف تصحح ذلك؟
   <details><summary>الإجابة</summary>تعني أن الجهاز يقبل SSHv1 وSSHv2 معاً. يُفرض SSHv2 فقط بالأمر `ip ssh version 2`.</details>
4. كيف تحصر الوصول بـ SSH في محطات الشبكة `10.10.99.0/24` فقط؟
   <details><summary>الإجابة</summary>بقائمة تحكم قياسية تسمح بهذه الشبكة، ثم `access-class <acl> in` تحت `line vty`.</details>
5. لديك Switch من الطبقة الثانية يُدار بـ SSH من شبكة الإدارة نفسها، لكن ليس من شبكة أخرى. ما الأمر الناقص غالباً؟
   <details><summary>الإجابة</summary>`ip default-gateway` بعنوان الـ Router، لأن الـ Switch يحتاجه لإرسال الردود إلى الشبكات البعيدة.</details>

#### اللابات وبنك الأسئلة

- [Lab 01-01: Small Office Network with CDP and LLDP Verification](../../../ccna/01-network-fundamentals/labs/ccna-lab-01-01-small-office-network/README.md) — المستوى الأساسي.
- [Lab 06-01: VLANs, Access Ports and 802.1Q Trunking](../../../ccna/06-vlans-and-trunking/labs/ccna-lab-06-01-vlans-trunking/README.md) — المستوى الأساسي.
- [Lab 13-01: Standard, extended, named and IPv6 ACLs with correct placement](../../../ccna/13-access-control-lists/labs/ccna-lab-13-01-standard-extended-ipv6-acls/README.md) — المستوى الأساسي.
- [Lab 14-01: Layer 2 security (port security, DHCP snooping, DAI) and device hardening](../../../ccna/14-network-security-fundamentals/labs/ccna-lab-14-01-l2-security-device-hardening/README.md) — المستوى الأساسي.
- [Lab 20-01: Initial router setup and verification: CLI, addressing, hardening, SSH and CDP/LLDP](../../../ccna/20-router-fundamentals/labs/ccna-lab-20-01-initial-router-setup/README.md) — المستوى الأساسي.
- [Lab 01-02: Branch Office with Two Subnets, Local DNS and Network Documentation](../../../ccna/01-network-fundamentals/labs/ccna-lab-01-02-branch-two-subnets-dns/README.md) — المستوى المتوسط.
- [Lab 06-02: VTP Domains, Voice VLAN and a Dedicated Management VLAN](../../../ccna/06-vlans-and-trunking/labs/ccna-lab-06-02-vtp-voice-management-vlan/README.md) — المستوى المتوسط.
- [Lab 13-02: Edge, DMZ and management-plane protection with extended and time-based ACLs](../../../ccna/13-access-control-lists/labs/ccna-lab-13-02-mgmt-plane-dmz-acls/README.md) — المستوى المتوسط.
- [Lab 14-02: Centralised AAA with RADIUS, local fallback, SSH hardening and 802.1X port authentication](../../../ccna/14-network-security-fundamentals/labs/ccna-lab-14-02-aaa-radius-8021x/README.md) — المستوى المتوسط.
- [Lab 13-03: ACL fault hunt: ordering, direction, wildcards, ports and hit counters](../../../ccna/13-access-control-lists/labs/ccna-lab-13-03-acl-fault-hunt/README.md) — المستوى المتقدم.
- [Lab 15-03: Management-plane outage recovery: lost SSH, broken NTP, syslog and SNMP, config-register and password recovery](../../../ccna/15-device-management/labs/ccna-lab-15-03-mgmt-plane-outage-recovery/README.md) — المستوى المتقدم.
- [Lab 20-03: Router boot and recovery fault hunt: configuration register, lost startup-config, interface and SSH faults](../../../ccna/20-router-fundamentals/labs/ccna-lab-20-03-boot-and-recovery-faults/README.md) — المستوى المتقدم.
- [بنك أسئلة الموضوع 4.8](../../../questions/ccna-200-301-v1.1/4.8.yaml) — 20 سؤالاً، ويمكن حلها في [محاكي الامتحانات](../../../exam/index.html) من «اختبار موضوع».
- [وحدة CCNA 15: إدارة الأجهزة](../../../ccna/15-device-management/README.md) للشرح الكامل بالإنجليزية.
- [وحدة CCNA 14: أساسيات أمن الشبكات](../../../ccna/14-network-security-fundamentals/README.md) للشرح الكامل بالإنجليزية.

<a id="topic-4.9"></a>
### 4.9 — قدرات TFTP وFTP ووظائفهما في الشبكة (Describe the capabilities and functions of TFTP/FTP in the network)

#### الشرح

يحتاج مهندس الشبكات باستمرار إلى نقل ملفات من الأجهزة وإليها: **Backups لملفات الإعداد**، و**صور نظام التشغيل (IOS images)** عند الترقية، وملفات إعداد الهواتف والـ Access Points. البروتوكولان التقليديان لذلك هما TFTP وFTP.

**بروتوكول نقل الملفات البسيط (Trivial File Transfer Protocol – TFTP):**

- يعمل على **UDP 69** لبدء الطلب، ثم يتابع النقل على Ports مؤقتة.
- **لا مصادقة** ولا اسم مستخدم ولا كلمة مرور، و**لا تشفير**.
- لا يدعم عرض محتويات المجلدات؛ يجب معرفة اسم الملف مسبقاً.
- يرسل البيانات في **كتل (Blocks) حجمها الافتراضي 512 بايت**، وينتظر **إقراراً (ACK) لكل كتلة** قبل إرسال التالية (Lock-step)، فيعوض بنفسه عن غياب موثوقية UDP. الكتلة الأصغر من 512 بايت تعني نهاية الملف.
- خفيف جداً، فيمكن تضمينه في برامج الإقلاع البسيطة، ولذلك تستخدمه الهواتف الشبكية لتنزيل إعداداتها، والأجهزة عند الإقلاع عبر الشبكة (PXE)، والـ Routers في وضع الاسترداد (ROMMON) لتنزيل صورة نظام.
- عيبه البطء على المسافات الطويلة بسبب انتظار الإقرار لكل كتلة، وانعدام الأمان، فيُحصر استخدامه في شبكات الإدارة الموثوقة.

**بروتوكول نقل الملفات (File Transfer Protocol – FTP):**

- يعمل على **TCP**، فيستفيد من موثوقية TCP ونوافذه، وهو أسرع للملفات الكبيرة.
- يستخدم **اتصالين**: **اتصال تحكم على TCP 21** للأوامر والمصادقة، و**اتصال بيانات** منفصل لكل نقل.
- **الوضع النشط (Active mode):** الـ Server يفتح اتصال البيانات من الـ Port **TCP 20** لديه إلى Port يحدده الـ Client. يتعثر هذا مع الـ Firewalls وNAT لأن الاتصال وارد إلى الـ Client.
- **الوضع السلبي (Passive mode):** الـ Client يفتح اتصال البيانات إلى Port مؤقت يحدده الـ Server، فيمر بسهولة أكبر عبر الـ Firewalls.
- **يتطلب مصادقة** باسم مستخدم وكلمة مرور، ويدعم عرض المجلدات وإنشاءها وحذف الملفات.
- لكنه يرسل كل شيء، **بما فيه كلمة المرور، بنص صريح**.

**البدائل الآمنة:** **SCP** و**SFTP** يعملان فوق SSH (TCP 22)، فيشفران البيانات وبيانات الدخول، وهما الخيار الصحيح عند النقل عبر شبكات غير موثوقة. أما FTPS فهو FTP مع TLS.

| الخاصية | TFTP | FTP |
|---|---|---|
| النقل | UDP | TCP |
| الـ Ports | 69 | 21 (تحكم)، 20 (بيانات في الوضع النشط) |
| المصادقة | لا | اسم مستخدم وكلمة مرور (بنص صريح) |
| عرض المجلدات وإدارتها | لا | نعم |
| الموثوقية | إقرار لكل كتلة داخل البروتوكول | من TCP |
| الحجم والتعقيد | بسيط جداً | أكبر |
| الاستخدام المعتاد | الإقلاع الشبكي، الهواتف، الاسترداد، المختبرات | نقل الصور والملفات الكبيرة مع مصادقة |

**على أجهزة Cisco** يتعامل IOS مع الـ Servers البعيدة كأنها أنظمة ملفات: `tftp:` و`ftp:` و`scp:`، إلى جانب `flash:` و`nvram:`. والأمر الأساسي هو `copy <source> <destination>`. ولـ FTP تُضبط بيانات الدخول بالأمرين `ip ftp username` و`ip ftp password`، أو تُكتب في الرابط (URL). وبعد نقل صورة نظام، يُتحقق من سلامتها بـ `verify /md5 flash:<file>` ومقارنة الناتج بالقيمة المنشورة.

#### مثال عملي

**أخذ Backup لملف الإعداد إلى TFTP Server:**

```text
R1# copy running-config tftp:
Address or name of remote host []? 10.10.99.20
Destination filename [r1-confg]? R1-backup.cfg
!!
4321 bytes copied in 0.512 secs (8439 bytes/sec)
```

**ترقية صورة النظام من FTP Server:**

```text
R1(config)# ip ftp username netadmin
R1(config)# ip ftp password CHANGE_ME_LAB_ONLY
R1(config)# ip ftp source-interface Loopback0
R1(config)# end
R1# show flash: | include bytes
7783784448 bytes total (6541230080 bytes free)
R1# copy ftp://10.10.99.21/isr4300-universalk9.17.09.05.SPA.bin flash:
Destination filename [isr4300-universalk9.17.09.05.SPA.bin]?
Accessing ftp://10.10.99.21/isr4300-universalk9.17.09.05.SPA.bin...
Loading isr4300-universalk9.17.09.05.SPA.bin !!!!!!!!!!!!!!!!!!!!!!!!!!!!
[OK - 1095846148/4096 bytes]
R1# verify /md5 flash:isr4300-universalk9.17.09.05.SPA.bin
```

المخرجات تمثيلية مختصرة. تأكد من المساحة الحرة في الـ Flash قبل النقل، ومن قيمة MD5 بعده.

**حساب عدد كتل TFTP:** ملف حجمه 1,048,576 بايت (1 ميجابايت) يُنقل بكتل 512 بايت:

- عدد الكتل الممتلئة = 1,048,576 ÷ 512 = 2048 كتلة.
- لأن الحجم مضاعف تام لـ 512، يرسل الـ Server كتلة أخيرة **فارغة** (0 بايت) ليعلن النهاية، فيصبح العدد 2049 Packet بيانات، ويقابلها 2049 إقراراً.

هذا الحساب يوضح لماذا يبطؤ TFTP مع الملفات الكبيرة والمسافات الطويلة: كل كتلة تنتظر رحلة ذهاب وإياب كاملة.

#### الأخطاء الشائعة

- **الظن أن TFTP يطلب كلمة مرور** أو أنه يعرض محتوى المجلد.
- **الخلط بين الـ Ports في FTP**: 21 للتحكم، و20 للبيانات في الوضع النشط فقط.
- **نقل صور النظام بـ FTP أو TFTP عبر شبكة غير موثوقة**، فيمكن التقاطها أو تعديلها؛ استخدم SCP أو SFTP.
- **قائمة تحكم أو Firewall يسمح بالـ Port 21 فقط**، فينجح الدخول ويفشل النقل.
- **عدم التحقق من MD5 بعد النقل**، فيُقلع الجهاز بصورة تالفة.
- **نسيان أن الـ TFTP Server يجب أن يسمح بإنشاء الملف** عند الرفع إليه، فبعض الـ Servers تتطلب وجود الملف مسبقاً.

#### استكشاف الأعطال

1. `ping` من الجهاز إلى الـ Server، ويفضل من الـ Interface نفسها المضبوطة مصدراً.
2. فشل TFTP برسالة `Timed out`: تحقق من أن خدمة TFTP تعمل وأن UDP 69 مسموح، ومن صلاحيات الكتابة في مجلد الـ Server.
3. ينجح دخول FTP ويفشل النقل: تحقق من الوضع النشط/السلبي وقوائم التحكم وNAT على المسار.
4. `show flash:` أو `dir flash:` للتأكد من المساحة ووجود الملف بعد النقل.
5. `verify /md5` ومقارنة القيمة؛ عدم التطابق يعني إعادة النقل.
6. `show running-config | include ip ftp|ip tftp` لمراجعة بيانات الدخول والـ Interface المستخدمة مصدراً.

#### نقاط مهمة للامتحان

- TFTP: **UDP 69**، دون مصادقة، دون عرض مجلدات، كتل **512 بايت** بإقرار لكل كتلة.
- FTP: **TCP 21 للتحكم**، و**TCP 20 للبيانات** في الوضع النشط، مع مصادقة بنص صريح.
- FTP يدعم الوضعين **النشط والسلبي**، والسلبي أنسب مع الـ Firewalls.
- البدائل الآمنة: **SCP وSFTP** فوق SSH.
- في IOS: `copy running-config tftp:` و`copy ftp://... flash:`، و`verify /md5` للتحقق.

#### أسئلة مراجعة

1. ما البروتوكول الأنسب لهاتف IP يحتاج تنزيل ملف إعداد صغير عند الإقلاع، ولماذا؟
   <details><summary>الإجابة</summary>TFTP، لأنه بسيط جداً ويمكن تضمينه في برامج الإقلاع، ولا يحتاج مصادقة.</details>
2. كيف يحقق TFTP الموثوقية رغم أنه يعمل على UDP؟
   <details><summary>الإجابة</summary>بإرسال كتلة واحدة في كل مرة وانتظار إقرار لها قبل الكتلة التالية، وإعادة الإرسال إذا لم يصل الإقرار.</details>
3. ما الفرق بين وضعي FTP النشط والسلبي؟
   <details><summary>الإجابة</summary>في النشط يفتح الـ Server اتصال البيانات من الـ Port 20 إلى الـ Client، وفي السلبي يفتح الـ Client اتصال البيانات إلى Port يحدده الـ Server، وهذا أسهل عبر الـ Firewalls وNAT.</details>
4. لماذا لا يُنصح باستخدام FTP لنقل صور النظام عبر الإنترنت؟
   <details><summary>الإجابة</summary>لأن بيانات الدخول والملفات تنتقل بنص صريح، فيمكن التقاطها أو تعديلها؛ البديل SCP أو SFTP.</details>
5. ملف حجمه 2,000 بايت يُنقل بـ TFTP بكتل 512 بايت. كم Packet بيانات تُرسل، وما حجم الأخيرة؟
   <details><summary>الإجابة</summary>4 Packets: ثلاث كتل بـ 512 بايت (1536 بايت) والأخيرة 464 بايت، وكونها أصغر من 512 يعلن نهاية الملف.</details>

#### اللابات وبنك الأسئلة

- [Lab 15-01: Management plane baseline: syslog, SNMPv3, NTP, CDP/LLDP and configuration backup](../../../ccna/15-device-management/labs/ccna-lab-15-01-syslog-snmpv3-backup/README.md) — المستوى الأساسي.
- [Lab 15-02: Configuration archive, change logging, safe rollback and IOS image, boot and licence verification](../../../ccna/15-device-management/labs/ccna-lab-15-02-config-archive-image-lifecycle/README.md) — المستوى المتوسط.
- [Lab 20-02: Router configuration management: archive, TFTP/SCP backup and restore, configure replace and rollback](../../../ccna/20-router-fundamentals/labs/ccna-lab-20-02-config-backup-restore-rollback/README.md) — المستوى المتوسط.
- [Lab 15-05: TFTP, FTP and SCP Compared - Captures, Throughput, Integrity and Filter Faults](../../../ccna/15-device-management/labs/ccna-lab-15-05-tftp-ftp-transfer-analysis/README.md) — المستوى المتقدم.
- [بنك أسئلة الموضوع 4.9](../../../questions/ccna-200-301-v1.1/4.9.yaml) — 20 سؤالاً، ويمكن حلها في [محاكي الامتحانات](../../../exam/index.html) من «اختبار موضوع».
- [وحدة CCNA 15: إدارة الأجهزة](../../../ccna/15-device-management/README.md) للشرح الكامل بالإنجليزية.
