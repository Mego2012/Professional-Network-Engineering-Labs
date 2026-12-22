## الملحق A2 — مرجع الأوامر (Command Reference)

يجمع هذا الملحق أوامر Cisco IOS وIOS XE المستخدمة في فصول الكتاب، ومعها الأوامر القياسية التي يتوقع منك امتحان CCNA أن تعرفها أو تقرأ مخرجاتها. الأوامر مرتبة حسب الموضوع، ولكل أمر: صيغته، والوضع (Mode) الذي يُكتب فيه، ووظيفته، ومثال أو ملاحظة.

**قبل أن تبدأ:**

- الأوامر مكتوبة بصيغة IOS XE الحديثة (الـ Routers من طراز ISR 4000 وCatalyst 8000، والـ Switches من طراز Catalyst 9000) ما لم يُذكر غير ذلك. بعض الخيارات تختلف بين الإصدارات والمنصات؛ عند الشك استخدم علامة الاستفهام `?` على جهازك.
- ما بين `< >` قيمة تضعها أنت، وما بين `[ ]` اختياري، و`{a / b}` يعني اختيار خيار واحد من الخيارات المفصولة بالشرطة المائلة.
- كل العناوين في الأمثلة من نطاقات التوثيق (192.0.2.0/24 و198.51.100.0/24 و203.0.113.0/24 و2001:db8::/32) أو العناوين الخاصة (RFC 1918)، وكل كلمة مرور أو مفتاح هو `CHANGE_ME_LAB_ONLY`. لا تستخدم هذه القيمة في شبكة حقيقية.
- لكل موضوع رابط إلى القسم الذي يشرحه في الكتاب؛ الأمر وحده لا يكفي، فافهم لماذا تكتبه.

---

### A2.1 أوضاع IOS والموجّهات (Modes and prompts)

| الوضع | شكل الموجّه | كيف تدخله | كيف تخرج منه |
|---|---|---|---|
| User EXEC | `R1>` | الاتصال بالجهاز | `exit` أو `logout` |
| Privileged EXEC | `R1#` | `enable` | `disable` (يعود إلى User EXEC) |
| Global configuration | `R1(config)#` | `configure terminal` | `exit` أو `end` أو Ctrl+Z |
| Interface configuration | `R1(config-if)#` | `interface GigabitEthernet0/0/0` | `exit` (إلى global) أو `end` |
| Interface range | `SW1(config-if-range)#` | `interface range GigabitEthernet1/0/1 - 8` | `exit` |
| Subinterface | `R1(config-subif)#` | `interface GigabitEthernet0/0/1.10` | `exit` |
| Line | `R1(config-line)#` | `line console 0` أو `line vty 0 15` | `exit` |
| Router (Routing Protocol) | `R1(config-router)#` | `router ospf 1` | `exit` |
| VLAN | `SW1(config-vlan)#` | `vlan 10` | `exit` (تُحفظ VLAN عند الخروج) |
| Standard named ACL | `R1(config-std-nacl)#` | `ip access-list standard NAME` | `exit` |
| Extended named ACL | `R1(config-ext-nacl)#` | `ip access-list extended NAME` | `exit` |
| DHCP pool | `R1(dhcp-config)#` | `ip dhcp pool NAME` | `exit` |
| Class-map / Policy-map | `R1(config-cmap)#` / `R1(config-pmap)#` / `R1(config-pmap-c)#` | `class-map` / `policy-map` ثم `class` | `exit` |
| WLAN (Catalyst 9800) | `WLC(config-wlan)#` | `wlan NAME 1 SSID` | `exit` |
| ROMMON | `rommon 1 >` | مقاطعة الإقلاع (Break) أو فشل تحميل النظام | `boot` أو `reset` |

**قاعدة ذهبية:** أوامر العرض (`show`) والنسخ (`copy`) والاختبار (`ping`) تُكتب في Privileged EXEC. وإذا كنت داخل وضع الإعداد فأضف قبلها `do`، مثل `do show ip interface brief`.

#### اختصارات لوحة المفاتيح والمساعدة

| المفتاح أو الأمر | الوظيفة |
|---|---|
| `?` | يعرض الأوامر أو الخيارات المتاحة في الموضع الحالي، مثل `show ip ?` |
| `sh?` (دون مسافة) | يعرض الأوامر التي تبدأ بهذه الحروف |
| Tab | يكمل الأمر المختصر إذا كان فريداً |
| Ctrl+A / Ctrl+E | الانتقال إلى بداية السطر / نهايته |
| Ctrl+P أو السهم لأعلى | الأمر السابق من السجل (History) |
| Ctrl+N أو السهم لأسفل | الأمر التالي في السجل |
| Ctrl+Z | الخروج من أي وضع إعداد إلى Privileged EXEC مباشرة (مثل `end`) |
| Ctrl+C | إلغاء الأمر الحالي أو الخروج من وضع الإعداد |
| Ctrl+Shift+6 | مقاطعة عملية جارية مثل `ping` أو `traceroute` أو بحث DNS عالق |
| Ctrl+R | إعادة عرض السطر الحالي إذا قطعته رسالة سجل |
| Ctrl+W / Ctrl+U | حذف الكلمة السابقة / حذف السطر كله |
| المسافة / Enter عند `--More--` | صفحة تالية / سطر تالٍ؛ أي مفتاح آخر يوقف العرض |
| `show history` | يعرض آخر الأوامر المكتوبة |
| `terminal length 0` | يعرض المخرجات كاملة دون توقف `--More--` (مفيد عند النسخ) |
| `no <command>` | يلغي الأمر أو يعيد القيمة الافتراضية |
| `default interface <if>` | يعيد كل إعدادات الـ Interface إلى الافتراضي |

**الاختصار:** يقبل IOS أي جزء فريد من الكلمة: `conf t` = `configure terminal`، و`sh ip int br` = `show ip interface brief`، و`int g0/0/0` = `interface GigabitEthernet0/0/0`. في الامتحان قد ترى الأوامر مختصرة، فتعوّد على قراءتها.

#### فلترة المخرجات

تُكتب بعد أي أمر `show` بعلامة الخط العمودي:

```text
R1# show running-config | include hostname          ! الأسطر التي تحتوي الكلمة
R1# show running-config | exclude !                 ! كل الأسطر عدا التي تحتوي الكلمة
R1# show running-config | section router ospf       ! القسم كاملاً مع أسطره الفرعية
R1# show running-config | begin line vty            ! من أول تطابق حتى النهاية
R1# show running-config interface GigabitEthernet0/0/0   ! إعداد واجهة واحدة فقط
R1# show ip interface brief | exclude unassigned    ! الواجهات التي لها عنوان فقط
```

---

### A2.2 الإعداد الأساسي وإدارة الجهاز والملفات

انظر: [2.8](02-network-access.md#topic-2.8) و[4.9](04-ip-services.md#topic-4.9) و[5.3](05-security-fundamentals.md#topic-5.3).

| الأمر | الوضع (mode) | الوظيفة | مثال/ملاحظة |
|---|---|---|---|
| `enable` | User EXEC | الدخول إلى Privileged EXEC | يطلب enable secret إن كان مضبوطاً |
| `configure terminal` | Privileged EXEC | الدخول إلى وضع الإعداد العام | الاختصار `conf t` |
| `hostname <name>` | global config | تسمية الجهاز | `hostname R1`؛ مطلوب قبل توليد مفاتيح SSH |
| `banner motd #<text>#` | global config | رسالة تحذير تظهر عند الاتصال | الرمز الأول والأخير فاصل يختاره المسؤول |
| `no ip domain lookup` | global config | يمنع محاولة ترجمة الأوامر المكتوبة خطأ كأسماء Hosts | يوفر الانتظار عند الخطأ الإملائي؛ يعطل أيضاً ترجمة الأسماء بـ DNS |
| `ip domain name <name>` | global config | اسم النطاق للجهاز | `ip domain name example.internal`؛ مطلوب لتوليد مفاتيح RSA |
| `ip default-gateway <ip>` | global config | الـ Default Gateway لـ Switch يعمل في الطبقة الثانية (لا يوجّه) | `ip default-gateway 192.168.99.1` |
| `interface vlan <id>` | global config | إنشاء SVI لإدارة الـ Switch | ثم `ip address` و`no shutdown` |
| `line console 0` | global config | إعداد الـ Console Port | يليه `password` و`login` أو `login local` |
| `logging synchronous` | line config | يمنع رسائل السجل من قطع سطر الكتابة | مفيد على الـ Console وVTY |
| `exec-timeout <min> <sec>` | line config | مدة الخمول قبل قطع الـ Session | `exec-timeout 10 0`؛ و`0 0` يعطلها (غير مستحسن) |
| `show running-config` | Privileged EXEC | يعرض الإعداد الجاري في الذاكرة RAM | يفقد عند إعادة التشغيل إن لم يُحفظ |
| `show startup-config` | Privileged EXEC | يعرض الإعداد المحفوظ في NVRAM | يُحمّل عند الإقلاع |
| `copy running-config startup-config` | Privileged EXEC | حفظ الإعداد | ويقابله الأمر القديم `write memory` |
| `erase startup-config` | Privileged EXEC | حذف الإعداد المحفوظ | يليه `reload` للبدء بإعداد فارغ؛ ويقابله `write erase` |
| `reload` | Privileged EXEC | إعادة تشغيل الجهاز | يسألك عن حفظ التغييرات غير المحفوظة |
| `reload in <min>` | Privileged EXEC | إعادة تشغيل مجدولة | شبكة أمان عند تعديل عن بعد؛ يلغيها `reload cancel` |
| `show version` | Privileged EXEC | الطراز وإصدار IOS ومدة التشغيل وسجل الإعدادات (config register) | أول أمر عند فحص جهاز جديد |
| `show inventory` | Privileged EXEC | الطراز والأرقام التسلسلية للوحدات | للتوثيق والدعم الفني |
| `dir flash:` | Privileged EXEC | محتوى الـ Flash | ويقابله `show flash:` على بعض المنصات |
| `copy running-config tftp:` | Privileged EXEC | أخذ Backup للإعداد على TFTP Server | يسأل عن العنوان واسم الملف |
| `copy tftp: flash:` | Privileged EXEC | تحميل صورة نظام أو ملف من TFTP | تحقق من المساحة الحرة أولاً |
| `copy ftp://<user>:<pw>@<ip>/<file> flash:` | Privileged EXEC | نقل ملف عبر FTP | أو اضبط `ip ftp username` و`ip ftp password` |
| `ip ftp username <user>` / `ip ftp password <pw>` | global config | بيانات FTP الافتراضية للجهاز | `ip ftp password CHANGE_ME_LAB_ONLY` |
| `ip tftp source-interface <if>` | global config | الـ Source Interface لحركة TFTP | مفيد مع ACL على الـ Server |
| `verify /md5 flash:<file>` | Privileged EXEC | حساب بصمة MD5 للصورة للتحقق من سلامتها | قارنها بالقيمة المنشورة من Cisco |
| `boot system flash:<file>` | global config | تحديد صورة النظام عند الإقلاع | احفظ الإعداد بعدها |
| `config-register 0x2142` | global config (أو `confreg` في ROMMON) | تجاهل startup-config عند الإقلاع التالي | لاستعادة كلمة المرور؛ أعده إلى `0x2102` بعدها |
| `show clock [detail]` | Privileged EXEC | الوقت الحالي ومصدره | `detail` يبين هل المصدر NTP |
| `clock set <hh:mm:ss> <day> <month> <year>` | Privileged EXEC | ضبط الساعة يدوياً | `clock set 09:30:00 15 Dec 2026` |
| `clock timezone <name> <hours>` | global config | المنطقة الزمنية | `clock timezone AST 3` |
| `description <text>` | interface config | وصف الـ Interface | ممارسة جيدة: اسم الجهاز والـ Port المقابل |

---

### A2.3 الواجهات (Interfaces)

انظر: [1.4](01-network-fundamentals.md#topic-1.4) و[1.6](01-network-fundamentals.md#topic-1.6).

| الأمر | الوضع (mode) | الوظيفة | مثال/ملاحظة |
|---|---|---|---|
| `interface <type><slot/port>` | global config | الدخول إلى إعداد Interface معيّنة | `interface GigabitEthernet0/0/0` أو `int g0/0/0` |
| `interface range <if> - <n>` | global config | إعداد عدة Ports معاً | `interface range GigabitEthernet1/0/1 - 24` |
| `ip address <ip> <mask>` | interface config | عنوان IPv4 للـ Interface | `ip address 192.168.10.1 255.255.255.0` |
| `ip address <ip> <mask> secondary` | interface config | عنوان إضافي على الـ Interface نفسها | نادر الاستخدام اليوم |
| `no shutdown` | interface config | تفعيل الـ Interface | الـ Interfaces في الـ Router معطلة افتراضياً |
| `shutdown` | interface config | تعطيل الـ Interface إدارياً | تظهر الحالة `administratively down` |
| `speed {10 / 100 / 1000 / auto}` | interface config | ضبط السرعة | يجب أن يتطابق مع الطرف الآخر |
| `duplex {full / half / auto}` | interface config | ضبط نمط الإرسال | الضبط اليدوي على طرف وauto على الآخر قد يسبب Duplex mismatch |
| `mdix auto` | interface config | اكتشاف نوع الـ Cable تلقائياً | مفعّل افتراضياً في معظم الـ Switches الحديثة |
| `bandwidth <kbps>` | interface config | قيمة الـ Bandwidth المنطقية | لا تغير السرعة الفعلية؛ تؤثر في OSPF Cost |
| `mtu <bytes>` / `ip mtu <bytes>` | interface config | حجم الوحدة القصوى | عدم تطابق MTU يوقف تكوين الـ OSPF Adjacency عند ExStart/Exchange |
| `show ip interface brief` | Privileged EXEC | ملخص الـ Interfaces: العنوان والحالة والبروتوكول | أهم أمر فحص؛ `up/up` هي الحالة السليمة |
| `show interfaces <if>` | Privileged EXEC | تفاصيل الـ Interface: السرعة والازدواج والعدادات والأخطاء | ابحث عن `input errors` و`CRC` و`late collision` |
| `show interfaces status` | Privileged EXEC (Switch) | حالة كل الـ Ports وVLAN والسرعة والازدواج | `a-full` و`a-1000` تعني قيمة تفاوضية |
| `show interfaces status err-disabled` | Privileged EXEC (Switch) | الـ Ports المعطلة تلقائياً وسببها | ثم `show errdisable recovery` |
| `show interfaces counters errors` | Privileged EXEC (Switch) | عدادات الأخطاء لكل الـ Ports | سريع للمقارنة بين الـ Ports |
| `show interfaces description` | Privileged EXEC | الحالة والوصف لكل Interface | مفيد في الشبكات الكبيرة |
| `show ip interface <if>` | Privileged EXEC | تفاصيل الطبقة الثالثة: الـ Mask وACL المطبقة وhelper | يعرض الـ Mask بصيغة /x |
| `show controllers <if>` | Privileged EXEC | معلومات الـ Hardware؛ على الـ Serial Interfaces يبين DCE/DTE | قديم لكنه يرد في الامتحان |
| `clear counters [<if>]` | Privileged EXEC | تصفير العدادات | لمعرفة هل الأخطاء ما زالت تزيد الآن |
| `errdisable recovery cause <cause>` | global config | الاستعادة التلقائية لـ Port في حالة err-disabled | `errdisable recovery cause bpduguard` |
| `errdisable recovery interval <sec>` | global config | مدة الانتظار قبل الاستعادة | الافتراضي 300 ثانية |
| `power inline {auto / never}` | interface config | التحكم في PoE على الـ Port | `show power inline` يعرض الاستهلاك والميزانية |

**حالات الـ Interface في `show ip interface brief`:**

| Status / Protocol | المعنى الأرجح |
|---|---|
| `up / up` | الـ Interface تعمل في الطبقتين الأولى والثانية |
| `administratively down / down` | الأمر `shutdown` مضبوط |
| `down / down` | مشكلة فيزيائية: عطل في الـ Cable، أو الطرف الآخر مغلق، أو عدم تطابق السرعة |
| `up / down` | مشكلة في الطبقة الثانية: عدم تطابق الـ Encapsulation، أو keepalive، أو غياب ساعة DCE على الـ Serial Link |
| `down / down (err-disabled)` | أغلقها الـ Switch بسبب مخالفة (Port security أو BPDU guard) |

---

### A2.4 شبكات VLAN والـ Trunk وDTP والتوجيه بين VLANs

انظر: [2.1.a](02-network-access.md#topic-2.1.a) و[2.1.b](02-network-access.md#topic-2.1.b) و[2.1.c](02-network-access.md#topic-2.1.c) و[2.2.a](02-network-access.md#topic-2.2.a) و[2.2.c](02-network-access.md#topic-2.2.c).

| الأمر | الوضع (mode) | الوظيفة | مثال/ملاحظة |
|---|---|---|---|
| `vlan <id>` | global config | إنشاء VLAN والدخول إلى إعدادها | `vlan 10` |
| `name <name>` | vlan config | تسمية VLAN | `name DATA` |
| `no vlan <id>` | global config | حذف VLAN | الـ Ports التابعة لها تصبح غير نشطة حتى تُنقل |
| `switchport mode access` | interface config | جعل الـ Port يعمل Access Port بشكل ثابت | يعطل تفاوض DTP على Trunk |
| `switchport access vlan <id>` | interface config | ربط الـ Access Port بشبكة VLAN | `switchport access vlan 10`؛ ينشئ VLAN إن لم تكن موجودة |
| `switchport voice vlan <id>` | interface config | الـ Voice VLAN للهاتف على الـ Port نفسه | `switchport voice vlan 110` |
| `switchport trunk encapsulation dot1q` | interface config | اختيار 802.1Q على الـ Switches التي تدعم ISL أيضاً | غير مطلوب على المنصات التي تدعم 802.1Q فقط مثل Catalyst 9000، وقد لا يظهر فيها أصلاً |
| `switchport mode trunk` | interface config | جعل الـ Port يعمل Trunk بشكل ثابت | يظل يرسل DTP ما لم يُضف `switchport nonegotiate` |
| `switchport nonegotiate` | interface config | إيقاف رسائل DTP | ممارسة أمنية على كل Trunk ثابت |
| `switchport mode dynamic desirable` | interface config | يبادر بطلب Trunk عبر DTP | desirable مع desirable أو auto = Trunk |
| `switchport mode dynamic auto` | interface config | يقبل Trunk إذا طلبه الطرف الآخر | auto مع auto = Access |
| `switchport trunk allowed vlan <list>` | interface config | تحديد الشبكات المسموح بها على الـ Trunk | `switchport trunk allowed vlan 10,20,99` |
| `switchport trunk allowed vlan add <id>` | interface config | إضافة VLAN إلى القائمة الحالية | بدون `add` تستبدل القائمة كلها: خطأ شائع يقطع الشبكة |
| `switchport trunk allowed vlan remove <id>` | interface config | حذف VLAN من القائمة | |
| `switchport trunk native vlan <id>` | interface config | تغيير الـ Native VLAN | `switchport trunk native vlan 999`؛ يجب أن تتطابق على الطرفين |
| `vtp mode transparent` / `vtp mode off` | global config | إيقاف مشاركة الـ Switch في مزامنة VTP | VTP خارج أهداف 200-301 v1.1 (انظر [L1.2](L1-legacy-switching.md#legacy-vtp))؛ كثير من المؤسسات تعطله؛ `off` متاح في الإصدارات التي تدعم VTPv3 |
| `interface <if>.<sub>` | global config | إنشاء Subinterface على الـ Router | `interface GigabitEthernet0/0/1.10` |
| `encapsulation dot1Q <vlan> [native]` | subinterface config | ربط الـ Subinterface بـ VLAN | `encapsulation dot1Q 10`؛ يجب أن يسبق `ip address` |
| `ip routing` | global config | تفعيل التوجيه في Switch متعدد الطبقات | الافتراضي يختلف بين المنصات |
| `no switchport` | interface config | تحويل الـ Port في الـ Switch إلى Port من الطبقة الثالثة (Routed port) | ثم `ip address` |
| `show vlan brief` | Privileged EXEC | الشبكات والـ Access Ports التابعة لكل منها | الـ Trunk Ports لا تظهر هنا |
| `show interfaces trunk` | Privileged EXEC | الـ Trunk Ports والـ Native VLAN وقوائم الـ VLANs المسموح بها والنشطة وغير المحجوبة بـ STP | أهم أمر لفحص الـ Trunk |
| `show interfaces <if> switchport` | Privileged EXEC | الوضع الإداري والتشغيلي والـ Access VLAN والـ Voice VLAN والـ Native VLAN | يبين نتيجة تفاوض DTP |

**مثال متكامل (Router on a stick):**

```text
SW1(config)# vlan 10
SW1(config-vlan)# name DATA
SW1(config-vlan)# vlan 20
SW1(config-vlan)# name VOICE
SW1(config-vlan)# exit
SW1(config)# interface GigabitEthernet1/0/24
SW1(config-if)# switchport mode trunk
SW1(config-if)# switchport trunk allowed vlan 10,20
SW1(config-if)# switchport nonegotiate

R1(config)# interface GigabitEthernet0/0/1
R1(config-if)# no shutdown
R1(config-if)# interface GigabitEthernet0/0/1.10
R1(config-subif)# encapsulation dot1Q 10
R1(config-subif)# ip address 192.168.10.1 255.255.255.0
R1(config-subif)# interface GigabitEthernet0/0/1.20
R1(config-subif)# encapsulation dot1Q 20
R1(config-subif)# ip address 192.168.20.1 255.255.255.0
```

---

### A2.5 CDP وLLDP

انظر: [2.3](02-network-access.md#topic-2.3).

| الأمر | الوضع (mode) | الوظيفة | مثال/ملاحظة |
|---|---|---|---|
| `cdp run` / `no cdp run` | global config | تفعيل CDP أو تعطيله على الجهاز كله | مفعّل افتراضياً على أجهزة Cisco |
| `cdp enable` / `no cdp enable` | interface config | تفعيل CDP أو تعطيله على Interface | عطّله على الـ Ports المواجهة للإنترنت أو لأجهزة غير موثوقة |
| `cdp timer <sec>` / `cdp holdtime <sec>` | global config | فترة الإرسال ومدة الاحتفاظ | الافتراضي 60 و180 ثانية |
| `show cdp` | Privileged EXEC | حالة CDP العامة والـ Timers | |
| `show cdp neighbors` | Privileged EXEC | الـ Neighbors: الاسم والـ Port المحلي والبعيد والطراز والقدرات | لا يعرض العنوان |
| `show cdp neighbors detail` | Privileged EXEC | تفاصيل كل Neighbor بما فيها عنوان IP وإصدار IOS | ويقابله `show cdp entry *` |
| `show cdp interface` | Privileged EXEC | الـ Interfaces التي يعمل عليها CDP | |
| `lldp run` / `no lldp run` | global config | تفعيل LLDP أو تعطيله | معطل افتراضياً على كثير من أجهزة Cisco |
| `lldp transmit` / `lldp receive` | interface config | التحكم في الإرسال والاستقبال كلاً على حدة | `no lldp transmit` يوقف الإرسال فقط |
| `lldp timer <sec>` / `lldp holdtime <sec>` | global config | فترة الإرسال ومدة الاحتفاظ | الافتراضي 30 و120 ثانية |
| `show lldp neighbors [detail]` | Privileged EXEC | LLDP Neighbors | رموز القدرات: R للـ Router، وB للـ Bridge، وT للهاتف، وW للـ Access Point |

---

### A2.6 EtherChannel

انظر: [2.4](02-network-access.md#topic-2.4) و[2.7](02-network-access.md#topic-2.7).

| الأمر | الوضع (mode) | الوظيفة | مثال/ملاحظة |
|---|---|---|---|
| `channel-group <n> mode active` | interface config | ضم الـ Port إلى قناة بـ LACP مع المبادرة | الوضع الموصى به |
| `channel-group <n> mode passive` | interface config | LACP بانتظار الطرف الآخر | passive مع passive لا يكوّن قناة |
| `channel-group <n> mode desirable` / `auto` | interface config | PAgP (خاص بـ Cisco) | auto مع auto لا يكوّن قناة |
| `channel-group <n> mode on` | interface config | قناة ثابتة دون تفاوض | يجب أن يكون الطرفان `on`؛ مطلوب عادةً مع WLC من نوع AireOS |
| `interface port-channel <n>` | global config | إعداد الـ Logical Interface للقناة | الإعدادات هنا تنتقل إلى الأعضاء |
| `no switchport` (على الأعضاء والقناة) | interface config | EtherChannel من الطبقة الثالثة | ثم `ip address` على `Port-channel` |
| `port-channel load-balance <method>` | global config | طريقة توزيع الحركة | `port-channel load-balance src-dst-ip` |
| `show etherchannel summary` | Privileged EXEC | حالة القنوات والأعضاء | `SU` = طبقة ثانية قيد الاستخدام، `RU` = طبقة ثالثة، `P` = عضو مجمع، `s` = معلّق، `D` = down |
| `show etherchannel load-balance` | Privileged EXEC | طريقة التوزيع الحالية | |
| `show lacp neighbor` | Privileged EXEC | الـ LACP Neighbors وحالتها | |
| `show etherchannel port-channel` | Privileged EXEC | تفاصيل كل قناة والبروتوكول | |

**شروط تكوين القناة:** تطابق السرعة والازدواج والوضع (Access/Trunk) والـ Access VLAN أو قائمة الـ VLANs المسموح بها والـ Native VLAN على كل الأعضاء.

---

### A2.7 STP وRSTP وميزات الحماية

انظر: [2.5.a](02-network-access.md#topic-2.5.a) و[2.5.b](02-network-access.md#topic-2.5.b) و[2.5.c](02-network-access.md#topic-2.5.c) و[2.5.d](02-network-access.md#topic-2.5.d).

| الأمر | الوضع (mode) | الوظيفة | مثال/ملاحظة |
|---|---|---|---|
| `spanning-tree mode {pvst / rapid-pvst / mst}` | global config | اختيار نسخة STP | `spanning-tree mode rapid-pvst` |
| `spanning-tree vlan <id> root primary` | global config | جعل الـ Switch هو الـ Root Bridge | ماكرو يحسب أولوية أقل من الـ Root الحالي (24576 أو أقل) |
| `spanning-tree vlan <id> root secondary` | global config | Root Bridge احتياطي | يضبط الأولوية 28672 |
| `spanning-tree vlan <id> priority <n>` | global config | ضبط الأولوية يدوياً | من مضاعفات 4096: `spanning-tree vlan 10 priority 4096` |
| `spanning-tree [vlan <id>] cost <n>` | interface config | تغيير الـ Cost على الـ Port | للتأثير في اختيار الـ Root Port |
| `spanning-tree [vlan <id>] port-priority <n>` | interface config | أولوية الـ Port (مضاعفات 16، الافتراضي 128) | تُستخدم عند تساوي الـ Cost والـ Neighbor |
| `spanning-tree pathcost method long` | global config | استخدام التكاليف الطويلة (32 بت) | |
| `spanning-tree portfast` | interface config | انتقال الـ Access Port إلى Forwarding فوراً | للأجهزة الطرفية فقط؛ في الإصدارات التي تدعم كلمة `edge` تظهر الصيغة `spanning-tree portfast edge` |
| `spanning-tree portfast trunk` | interface config | PortFast على Trunk متصل بـ Server أو Hypervisor | لا تستخدمه نحو Switch؛ وفي صيغة `edge`: `spanning-tree portfast edge trunk` |
| `spanning-tree portfast default` | global config | PortFast على كل الـ Access Ports (لا يشمل الـ Trunk Ports) | الصيغة تختلف حسب الإصدار: `spanning-tree portfast default` في الإصدارات الأقدم، و`spanning-tree portfast edge default` في الإصدارات التي أضافت كلمة `edge`؛ استخدم `?` لترى المتاح على جهازك |
| `spanning-tree bpduguard enable` | interface config | تعطيل الـ Port (err-disabled) إذا وصلته BPDU | يرافق PortFast دائماً |
| `spanning-tree portfast bpduguard default` | global config | BPDU guard على كل الـ Ports المفعّل عليها PortFast | وبصيغة `edge`: `spanning-tree portfast edge bpduguard default` |
| `spanning-tree bpdufilter enable` | interface config | إيقاف إرسال BPDU واستقبالها على الـ Port | خطير: قد يسمح بـ Loop |
| `spanning-tree guard root` | interface config | منع الـ Port من أن يصبح Root Port | على الـ Ports المواجهة للـ Switches في الـ Access Layer |
| `spanning-tree guard loop` | interface config | منع الانتقال إلى Forwarding عند انقطاع BPDU | للـ Ports غير المعيّنة؛ وعلى مستوى الجهاز كله `spanning-tree loopguard default` |
| `show spanning-tree` | Privileged EXEC | الـ Root والـ BID المحلي وأدوار الـ Ports وحالاتها لكل VLAN | `This bridge is the root` يعني أنك على الـ Root |
| `show spanning-tree vlan <id>` | Privileged EXEC | الشيء نفسه لـ VLAN واحدة | |
| `show spanning-tree summary` | Privileged EXEC | النسخة وحالة PortFast وBPDU guard على مستوى الجهاز | |
| `show spanning-tree interface <if> [detail]` | Privileged EXEC | دور الـ Port وحالته في كل VLAN | |
| `show spanning-tree inconsistentports` | Privileged EXEC | الـ Ports الموقوفة بـ Root guard أو Loop guard | |

---

### A2.8 عناوين IPv4 وIPv6

انظر: [1.6](01-network-fundamentals.md#topic-1.6) و[1.8](01-network-fundamentals.md#topic-1.8) و[1.9.a](01-network-fundamentals.md#topic-1.9.a) و[1.9.b](01-network-fundamentals.md#topic-1.9.b) و[1.9.d](01-network-fundamentals.md#topic-1.9.d).

| الأمر | الوضع (mode) | الوظيفة | مثال/ملاحظة |
|---|---|---|---|
| `ip address <ip> <mask>` | interface config | عنوان IPv4 يدوي | `ip address 10.1.12.1 255.255.255.252` |
| `ip address dhcp` | interface config | الحصول على العنوان من DHCP | شائع على الـ Interface المواجهة للإنترنت في الفروع |
| `ipv6 unicast-routing` | global config | تفعيل توجيه IPv6 وإرسال RA | بدونه يعمل الـ Router كـ IPv6 Host فقط |
| `ipv6 address <prefix>/<len>` | interface config | عنوان IPv6 يدوي | `ipv6 address 2001:db8:acad:10::1/64` |
| `ipv6 address <prefix>/64 eui-64` | interface config | معرّف الـ Interface من MAC بطريقة EUI-64 | `ipv6 address 2001:db8:acad:10::/64 eui-64` |
| `ipv6 address <fe80::x> link-local` | interface config | عنوان ربط محلي يدوي سهل القراءة | `ipv6 address fe80::1 link-local` |
| `ipv6 address <addr>/<len> anycast` | interface config | عنوان Anycast | `ipv6 address 2001:db8:acad:99::53/128 anycast` |
| `ipv6 address autoconfig` | interface config | عنوان بـ SLAAC من RA | |
| `ipv6 address dhcp` | interface config | عنوان من DHCPv6 Server | |
| `ipv6 enable` | interface config | تفعيل IPv6 بعنوان ربط محلي فقط | |
| `show ip interface brief` / `show ipv6 interface brief` | Privileged EXEC | ملخص العناوين والحالة | نسخة IPv6 تعرض العنوان المحلي والعام |
| `show ipv6 interface <if>` | Privileged EXEC | كل عناوين الـ Interface ومجموعات Multicast المنضمة | ترى فيها ff02::1 وff02::1:ffXX:XXXX |
| `show ip arp` / `show arp` | Privileged EXEC | جدول ARP | `clear arp-cache` لمسحه |
| `show ipv6 neighbors` | Privileged EXEC | الـ Neighbor Table في IPv6 (يقابل جدول ARP) | |
| `terminal ip netmask-format {bit-count / decimal}` | Privileged EXEC | عرض الـ Masks بصيغة /x أو عشرية في الـ Session | |

---

### A2.9 التوجيه الثابت (Static routing)

انظر: [3.3.a](03-ip-connectivity.md#topic-3.3.a) و[3.3.b](03-ip-connectivity.md#topic-3.3.b) و[3.3.c](03-ip-connectivity.md#topic-3.3.c) و[3.3.d](03-ip-connectivity.md#topic-3.3.d) و[3.1.a](03-ip-connectivity.md#topic-3.1.a).

| الأمر | الوضع (mode) | الوظيفة | مثال/ملاحظة |
|---|---|---|---|
| `ip route <net> <mask> <next-hop>` | global config | مسار شبكة عبر الـ Next Hop (Recursive) | `ip route 192.168.20.0 255.255.255.0 10.1.12.2` |
| `ip route <net> <mask> <exit-if>` | global config | مسار مرتبط بالـ Interface مباشرة | مناسب لـ Links نقطة إلى نقطة فقط، لا لـ Ethernet متعدد الوصول |
| `ip route <net> <mask> <exit-if> <next-hop>` | global config | مسار محدد بالكامل (Fully specified) | `ip route 192.168.20.0 255.255.255.0 GigabitEthernet0/0/0 10.1.12.2` |
| `ip route 0.0.0.0 0.0.0.0 <next-hop>` | global config | الـ Default Route | `ip route 0.0.0.0 0.0.0.0 203.0.113.1` |
| `ip route <host> 255.255.255.255 <next-hop>` | global config | Host Route /32 | `ip route 192.0.2.10 255.255.255.255 10.1.13.2` |
| `ip route <net> <mask> <next-hop> <AD>` | global config | Floating Static Route بـ Administrative Distance أعلى | `ip route 0.0.0.0 0.0.0.0 198.51.100.1 200` |
| `ip route <net> <mask> Null0` | global config | إسقاط حركة الشبكة عمداً (Black hole) | يستخدم مع الـ Summarization |
| `ipv6 route <prefix>/<len> <next-hop>` | global config | IPv6 Static Route | `ipv6 route 2001:db8:50::/64 2001:db8:14::2` |
| `ipv6 route ::/0 <next-hop>` | global config | الـ Default Route في IPv6 | `ipv6 route ::/0 2001:db8:14::1` |
| `ipv6 route <prefix>/<len> <exit-if> <fe80::x>` | global config | Next Hop بعنوان ربط محلي (Link-local) | عنوان Link-local يتطلب ذكر الـ Interface دائماً |
| `ipv6 route <prefix>/128 <next-hop>` | global config | IPv6 Host Route | |
| `show ip route` | Privileged EXEC | الـ Routing Table كاملاً | الرموز: C للمتصل، وL للمحلي، وS للثابت، وO لـ OSPF، و`*` للمرشح الافتراضي |
| `show ip route <ip>` | Privileged EXEC | المسار الذي سيُستخدم لوجهة محددة | يطبق أطول تطابق ويعرض AD والـ Metric |
| `show ip route static` / `connected` / `ospf` | Privileged EXEC | المسارات من مصدر واحد | |
| `show ipv6 route [static]` | Privileged EXEC | الـ IPv6 Routing Table | |
| `show ip cef <prefix>` | Privileged EXEC | قرار الـ Forwarding الفعلي في CEF | |

**قراءة سطر في الـ Routing Table:**

```text
O        192.168.30.0/24 [110/3] via 10.1.12.2, 00:12:41, GigabitEthernet0/0/0
^ الرمز  ^ البادئة/الطول  ^AD/المقياس ^ القفزة التالية ^ العمر   ^ واجهة الخروج
```

---

### A2.10 OSPFv2 (منطقة واحدة)

انظر: [3.4.a](03-ip-connectivity.md#topic-3.4.a) و[3.4.b](03-ip-connectivity.md#topic-3.4.b) و[3.4.c](03-ip-connectivity.md#topic-3.4.c) و[3.4.d](03-ip-connectivity.md#topic-3.4.d) و[3.2.c](03-ip-connectivity.md#topic-3.2.c).

| الأمر | الوضع (mode) | الوظيفة | مثال/ملاحظة |
|---|---|---|---|
| `router ospf <process-id>` | global config | تشغيل عملية OSPF | `router ospf 1`؛ الرقم محلي ولا يلزم تطابقه |
| `router-id <a.b.c.d>` | router config | ضبط معرّف الـ Router يدوياً | `router-id 1.1.1.1`؛ يطبق بعد `clear ip ospf process` إن كانت العملية تعمل |
| `network <ip> <wildcard> area <id>` | router config | تفعيل OSPF على الـ Interfaces المطابقة | `network 10.1.12.0 0.0.0.3 area 0` |
| `ip ospf <process-id> area <id>` | interface config | تفعيل OSPF على الـ Interface مباشرة | `ip ospf 1 area 0`؛ بديل أوضح من `network` |
| `passive-interface <if>` | router config | الإعلان عن الشبكة دون إرسال Hello | على الـ LAN Interfaces التي لا توجد خلفها Routers أخرى |
| `passive-interface default` | router config | جعل كل الـ Interfaces في وضع passive | ثم `no passive-interface <if>` للـ Links بين الـ Routers |
| `auto-cost reference-bandwidth <Mbps>` | router config | تغيير الـ Reference Bandwidth | `auto-cost reference-bandwidth 10000`؛ اضبطه على كل الـ Routers |
| `default-information originate [always]` | router config | الإعلان عن الـ Default Route في OSPF | يحتاج مساراً افتراضياً في الجدول ما لم تُضف `always` |
| `maximum-paths <n>` | router config | عدد المسارات المتساوية (ECMP) | الافتراضي 4 |
| `ip ospf cost <n>` | interface config | Cost يدوي للـ Interface | يتغلب على الحساب التلقائي |
| `ip ospf priority <0-255>` | interface config | الأولوية في انتخاب DR/BDR | `0` = لا يترشح أبداً؛ الافتراضي 1 |
| `ip ospf network point-to-point` | interface config | تغيير نوع الشبكة على Ethernet Link بين جهازَي Router فقط | لا انتخاب DR/BDR وتقارب أسرع |
| `ip ospf hello-interval <sec>` / `ip ospf dead-interval <sec>` | interface config | الـ Timers | يجب أن تتطابق بين الـ Neighbors |
| `clear ip ospf process` | Privileged EXEC | إعادة تشغيل OSPF | يقطع الـ Adjacency مؤقتاً؛ لتطبيق RID جديد |
| `show ip ospf neighbor` | Privileged EXEC | الـ Neighbors مع حالة كل منها ودوره والـ Interface المؤدية إليه | `FULL/DR` و`FULL/BDR` و`2WAY/DROTHER` حالات سليمة |
| `show ip ospf interface [brief]` | Privileged EXEC | الـ Area والـ Cost ونوع الشبكة والـ Timers والدور | أفضل أمر لاكتشاف عدم التطابق |
| `show ip ospf` | Privileged EXEC | RID والـ Reference Bandwidth والـ Areas | |
| `show ip ospf database` | Privileged EXEC | محتوى LSDB | |
| `show ip protocols` | Privileged EXEC | البروتوكولات العاملة وRID والشبكات والـ Interfaces التي في وضع passive والمصادر | |
| `show ip route ospf` | Privileged EXEC | المسارات المتعلمة من OSPF | الرمز O، وO IA بين الـ Areas |
| `debug ip ospf adj` | Privileged EXEC | تتبع تكوين الـ Adjacency | أوقفه بـ `undebug all` |
| `ipv6 router ospf <id>` | global config | OSPFv3 لعناوين IPv6 | يحتاج `router-id` إن لم يوجد عنوان IPv4 |
| `ipv6 ospf <id> area <area>` | interface config | تفعيل OSPFv3 على الـ Interface | |

**مثال:**

```text
R1(config)# router ospf 1
R1(config-router)# router-id 1.1.1.1
R1(config-router)# passive-interface GigabitEthernet0/0/1
R1(config-router)# auto-cost reference-bandwidth 10000
R1(config-router)# default-information originate
R1(config-router)# exit
R1(config)# interface GigabitEthernet0/0/0
R1(config-if)# ip ospf 1 area 0
R1(config-if)# ip ospf network point-to-point
R1(config-if)# interface GigabitEthernet0/0/1
R1(config-if)# ip ospf 1 area 0
```

**شروط الـ Adjacency:** الـ Area نفسها، والـ Subnet نفسه، وTimers Hello/Dead متطابقة، والمصادقة متطابقة، وMTU متطابق، وRouter ID فريد، وألا تكون الـ Interface passive، ونوع شبكة متوافق.

---

### A2.11 بروتوكولات التكرار في البوابة الأولى (FHRP)

انظر: [3.5](03-ip-connectivity.md#topic-3.5).

| الأمر | الوضع (mode) | الوظيفة | مثال/ملاحظة |
|---|---|---|---|
| `standby version 2` | interface config | استخدام HSRPv2 | يدعم IPv6 ومجموعات حتى 4095؛ يجب أن يتطابق على الطرفين |
| `standby <grp> ip <vip>` | interface config | العنوان الافتراضي للمجموعة | `standby 10 ip 192.168.10.1` |
| `standby <grp> priority <n>` | interface config | الأولوية (الافتراضي 100) | الأعلى يصبح Active |
| `standby <grp> preempt` | interface config | السماح باستعادة الدور النشط | معطل افتراضياً في HSRP |
| `standby <grp> track <obj> decrement <n>` | interface config | خفض الأولوية عند فشل كائن متتبَّع | `standby 10 track 1 decrement 20` |
| `standby <grp> timers <hello> <hold>` | interface config | الـ Timers | الافتراضي 3 و10 ثوانٍ |
| `track <obj> interface <if> line-protocol` | global config | إنشاء كائن تتبع لحالة Interface | `track 1 interface GigabitEthernet0/0/2 line-protocol` |
| `show standby [brief]` | Privileged EXEC | الحالة (Active/Standby) والأولوية وVIP والـ Active Router | |
| `vrrp <grp> ip <vip>` | interface config | VRRPv2 بالصيغة الكلاسيكية | متاحة على المنصات التي تدعم VRRPv2 ولم يُفعّل فيها VRRPv3 |
| `vrrp <grp> priority <n>` | interface config | أولوية VRRPv2 (الافتراضي 100) | الاستباق مفعّل افتراضياً |
| `fhrp version vrrp v3` | global config | الانتقال إلى صيغة VRRPv3 (RFC 5798) | بعده تُرفض أوامر VRRPv2 الكلاسيكية؛ بعض المنصات تدعم VRRPv3 فقط |
| `vrrp <grp> address-family {ipv4 / ipv6}` | interface config | إنشاء مجموعة VRRPv3 | يدخل وضع `config-if-vrrp`؛ يليه `address <vip> primary` و`priority <n>` |
| `show vrrp [brief]` | Privileged EXEC | حالة VRRP (Master/Backup) | |
| `glbp <grp> ip <vip>` | interface config | GLBP | `show glbp brief` للتحقق |

---

### A2.12 ترجمة العناوين (NAT)

انظر: [4.1](04-ip-services.md#topic-4.1).

| الأمر | الوضع (mode) | الوظيفة | مثال/ملاحظة |
|---|---|---|---|
| `ip nat inside` | interface config | تحديد الـ Inside Interface | على الـ LAN Interfaces |
| `ip nat outside` | interface config | تحديد الـ Outside Interface | على الـ Interface المواجهة للإنترنت |
| `ip nat inside source static <local> <global>` | global config | Static NAT واحد إلى واحد | `ip nat inside source static 192.168.10.10 203.0.113.10` |
| `ip nat inside source static tcp <local> <port> <global> <port>` | global config | نشر Port لخدمة داخلية (Static PAT) | `ip nat inside source static tcp 192.168.10.10 443 203.0.113.10 443` |
| `ip nat pool <name> <start> <end> netmask <mask>` | global config | مجمّع عناوين عامة | `ip nat pool PUB-POOL 203.0.113.17 203.0.113.30 netmask 255.255.255.240` (أو `prefix-length 28`) |
| `access-list <n> permit <net> <wildcard>` | global config | تحديد العناوين الداخلية المسموح بترجمتها | `access-list 1 permit 192.168.10.0 0.0.0.255` |
| `ip nat inside source list <acl> pool <name>` | global config | Dynamic NAT بالمجمّع | تنفد العناوين بعدد المجمّع |
| `ip nat inside source list <acl> pool <name> overload` | global config | PAT بعناوين المجمّع | |
| `ip nat inside source list <acl> interface <if> overload` | global config | PAT بعنوان الـ Outside Interface | الأكثر شيوعاً في الفروع والمنازل |
| `show ip nat translations` | Privileged EXEC | جدول الترجمات | الأعمدة: Inside global وInside local وOutside local وOutside global |
| `show ip nat statistics` | Privileged EXEC | العدادات والـ Interfaces والمجمعات والإصابات | |
| `clear ip nat translation *` | Privileged EXEC | مسح الترجمات الديناميكية | لا يمسح الثابتة |
| `debug ip nat` | Privileged EXEC | تتبع الترجمة لحظياً | بحذر في الإنتاج |

---

### A2.13 DHCP

انظر: [4.3](04-ip-services.md#topic-4.3) و[4.6](04-ip-services.md#topic-4.6).

| الأمر | الوضع (mode) | الوظيفة | مثال/ملاحظة |
|---|---|---|---|
| `ip dhcp excluded-address <start> [<end>]` | global config | عناوين لا يوزعها الـ Server | `ip dhcp excluded-address 192.168.10.1 192.168.10.20` |
| `ip dhcp pool <name>` | global config | إنشاء مجمّع DHCP | `ip dhcp pool LAN10` |
| `network <net> <mask>` | dhcp config | الشبكة التي يوزع منها | `network 192.168.10.0 255.255.255.0` |
| `default-router <ip>` | dhcp config | الـ Default Gateway للـ Clients | `default-router 192.168.10.1` |
| `dns-server <ip>` | dhcp config | DNS Server للـ Clients | `dns-server 192.168.1.53` |
| `domain-name <name>` | dhcp config | اسم النطاق للـ Clients | `domain-name example.internal` |
| `lease <days> [<hours>]` | dhcp config | مدة الإيجار (الافتراضي يوم واحد) | `lease 8` |
| `option 43 hex <value>` | dhcp config | خيار يحمل عنوان WLC للـ Access Points | تُحسب القيمة حسب عدد الـ Controllers |
| `ip helper-address <server>` | interface config | DHCP Relay Agent نحو Server بعيد | على الـ Interface في الـ Router المواجهة لشبكة الـ Clients (أو على الـ SVI) |
| `ip address dhcp` | interface config | جعل الـ Interface في الـ Router تعمل DHCP Client | |
| `show ip dhcp binding` | Privileged EXEC | العناوين الموزعة وMAC والانتهاء | |
| `show ip dhcp pool` | Privileged EXEC | استخدام المجمّعات | |
| `show ip dhcp conflict` | Privileged EXEC | العناوين المكتشف تعارضها | |
| `clear ip dhcp binding *` | Privileged EXEC | مسح الإيجارات | |
| `show dhcp lease` | Privileged EXEC | الإيجار الذي حصلت عليه الـ Interface العاملة كـ DHCP Client | |
| `debug ip dhcp server events` | Privileged EXEC | تتبع عمليات الـ Server | |

---

### A2.14 DNS على الجهاز

انظر: [4.3](04-ip-services.md#topic-4.3).

| الأمر | الوضع (mode) | الوظيفة | مثال/ملاحظة |
|---|---|---|---|
| `ip domain lookup` | global config | تفعيل ترجمة الأسماء بـ DNS (مفعّل افتراضياً) | تعطيله يوقف ترجمة الأسماء في `ping` و`ssh` |
| `ip name-server <ip> [<ip2>]` | global config | DNS Servers التي يستعلم منها الجهاز | `ip name-server 192.168.1.53` |
| `ip host <name> <ip>` | global config | ترجمة محلية ثابتة لاسم | `ip host SRV1 192.168.10.10` |
| `ip dns server` | global config | تشغيل الـ Router كـ DNS Server بسيط | للمختبرات والمكاتب الصغيرة |
| `show hosts` | Privileged EXEC | جدول الأسماء المخزن والـ Servers المضبوطة | |

---

### A2.15 NTP والوقت

انظر: [4.2](04-ip-services.md#topic-4.2).

| الأمر | الوضع (mode) | الوظيفة | مثال/ملاحظة |
|---|---|---|---|
| `ntp server <ip> [prefer]` | global config | جعل الجهاز NTP Client لهذا الـ Server | `ntp server 192.0.2.123 prefer` |
| `ntp master [<stratum>]` | global config | جعل الجهاز NTP Server يعتمد على ساعته الداخلية | الافتراضي stratum 8؛ للمختبرات أو عند غياب مصدر خارجي |
| `ntp peer <ip>` | global config | تزامن متبادل بين جهازين متكافئين | |
| `ntp source <if>` | global config | الـ Source Interface لحركة NTP | `ntp source Loopback0` |
| `ntp authenticate` | global config | تفعيل مصادقة NTP | |
| `ntp authentication-key <n> md5 <key>` | global config | تعريف مفتاح | `ntp authentication-key 1 md5 CHANGE_ME_LAB_ONLY` |
| `ntp trusted-key <n>` | global config | اعتبار المفتاح موثوقاً | |
| `ntp server <ip> key <n>` | global config | ربط الـ Server بالمفتاح | |
| `ntp update-calendar` | global config | تحديث الساعة العتادية من NTP | على المنصات التي فيها Calendar |
| `show ntp associations` | Privileged EXEC | الـ Servers وحالة كل منها | `*` = المصدر المتزامن معه حالياً |
| `show ntp status` | Privileged EXEC | هل الساعة متزامنة وما الـ stratum | `Clock is synchronized, stratum 3` |
| `show clock detail` | Privileged EXEC | الوقت ومصدره | `Time source is NTP` |
| `service timestamps log datetime msec localtime` | global config | ختم رسائل السجل بالتاريخ والوقت | مهم لمقارنة الأحداث بين الأجهزة |

---

### A2.16 SNMP

انظر: [4.4](04-ip-services.md#topic-4.4).

| الأمر | الوضع (mode) | الوظيفة | مثال/ملاحظة |
|---|---|---|---|
| `snmp-server community <string> {ro / rw} [<acl>]` | global config | SNMPv2c بسلسلة مجتمع | `snmp-server community CHANGE_ME_LAB_ONLY ro NMS-ONLY`؛ تجنب `rw` |
| `snmp-server location <text>` / `snmp-server contact <text>` | global config | معلومات وصفية للجهاز | `snmp-server location DC1-ROW3-RACK7` |
| `snmp-server group <group> v3 priv` | global config | مجموعة SNMPv3 بمستوى authPriv | يمكن ربطها بـ ACL |
| `snmp-server user <user> <group> v3 auth sha <pw> priv aes 128 <pw>` | global config | مستخدم SNMPv3 بمصادقة وتشفير | المستخدمون لا يظهرون في running-config؛ تحقق بـ `show snmp user` |
| `snmp-server host <ip> version 2c <community>` | global config | وجهة Traps بـ v2c | |
| `snmp-server host <ip> informs version 3 priv <user>` | global config | وجهة Informs بـ v3 | Informs تتطلب تأكيد الاستلام |
| `snmp-server enable traps [<type>]` | global config | تفعيل إرسال التنبيهات | |
| `show snmp` | Privileged EXEC | الإحصاءات العامة | |
| `show snmp user` / `show snmp group` | Privileged EXEC | مستخدمو ومجموعات v3 | |
| `show snmp community` | Privileged EXEC | سلاسل المجتمع | |

---

### A2.17 Syslog والتسجيل

انظر: [4.5](04-ip-services.md#topic-4.5).

| الأمر | الوضع (mode) | الوظيفة | مثال/ملاحظة |
|---|---|---|---|
| `logging host <ip>` | global config | إرسال السجلات إلى Syslog Server | `logging host 192.168.1.50` |
| `logging trap <level>` | global config | أعلى مستوى يُرسل إلى الـ Server (يشمل الأخطر منه) | `logging trap informational` = المستويات 0 إلى 6 |
| `logging buffered [<size>] [<level>]` | global config | التسجيل في ذاكرة الجهاز | `logging buffered 32768 notifications` |
| `logging console <level>` | global config | ما يظهر على الـ Console | `logging console warnings` |
| `logging monitor <level>` | global config | ما يظهر في VTY Sessions | يحتاج `terminal monitor` في الـ Session |
| `terminal monitor` | Privileged EXEC | عرض السجلات و`debug` في الـ SSH Session الحالية | `terminal no monitor` لإيقافه |
| `logging source-interface <if>` | global config | الـ Source Interface لرسائل syslog | |
| `logging facility <facility>` | global config | تصنيف المصدر لدى الـ Server | `logging facility local5`؛ الافتراضي local7 |
| `service timestamps log datetime msec` | global config | ختم زمني دقيق للرسائل | |
| `service sequence-numbers` | global config | ترقيم الرسائل تسلسلياً | لكشف الرسائل المفقودة |
| `show logging` | Privileged EXEC | إعدادات التسجيل ومحتوى الذاكرة | |
| `clear logging` | Privileged EXEC | مسح ذاكرة السجل | |

**صيغة الرسالة:** `*Dec 15 09:30:12.345: %LINEPROTO-5-UPDOWN: Line protocol on Interface GigabitEthernet0/0/0, changed state to up` — `LINEPROTO` هو المصدر (Facility في IOS)، و`5` مستوى الخطورة (Notifications)، و`UPDOWN` الرمز المختصر (Mnemonic).

---

### A2.18 جودة الخدمة (QoS — MQC)

انظر: [4.7](04-ip-services.md#topic-4.7).

| الأمر | الوضع (mode) | الوظيفة | مثال/ملاحظة |
|---|---|---|---|
| `class-map [match-any / match-all] <name>` | global config | تعريف فئة حركة | الافتراضي `match-all` |
| `match dscp <value>` | cmap config | مطابقة علامة DSCP | `match dscp ef` أو `match dscp af41` |
| `match access-group name <acl>` | cmap config | مطابقة بقائمة تحكم | |
| `match protocol <app>` | cmap config | مطابقة بالتطبيق عبر NBAR | يتطلب دعم NBAR على المنصة |
| `policy-map <name>` | global config | تعريف الـ Policy | |
| `class <name>` | pmap config | اختيار فئة داخل الـ Policy | `class class-default` لكل ما لم يُطابق |
| `priority {<kbps> / percent <n>}` | pmap-c config | Queue بأولوية صارمة (LLQ) | `priority percent 20` للصوت |
| `bandwidth {<kbps> / percent <n>}` | pmap-c config | ضمان حد أدنى (CBWFQ) | `bandwidth percent 30` |
| `fair-queue` | pmap-c config | Queues عادلة داخل الفئة | غالباً في class-default |
| `random-detect dscp-based` | pmap-c config | WRED حسب DSCP | |
| `set dscp <value>` | pmap-c config | وسم الـ Packets | `set dscp af41` |
| `police <bps> conform-action transmit exceed-action drop` | pmap-c config | تقييد بالإسقاط (Policing) | `police 10000000 conform-action transmit exceed-action drop` |
| `shape average <bps>` | pmap-c config | تشكيل الحركة (Shaping) | `shape average 50000000`؛ يُطبق على الخروج |
| `service-policy <name>` | pmap-c config | Child Policy داخل التشكيل (Hierarchical) | `service-policy WAN-QUEUING` |
| `service-policy {input / output} <name>` | interface config | تطبيق الـ Policy على الـ Interface | الـ Queues والتشكيل على `output` فقط |
| `show policy-map interface <if>` | Privileged EXEC | الإحصاءات لكل فئة: المطابق والمُسقط | أهم أمر للتحقق |
| `show class-map` / `show policy-map` | Privileged EXEC | عرض التعريفات | |

---

### A2.19 SSH وكلمات المرور وAAA

انظر: [4.8](04-ip-services.md#topic-4.8) و[5.3](05-security-fundamentals.md#topic-5.3) و[5.8](05-security-fundamentals.md#topic-5.8) و[2.8](02-network-access.md#topic-2.8).

| الأمر | الوضع (mode) | الوظيفة | مثال/ملاحظة |
|---|---|---|---|
| `enable secret <pw>` | global config | كلمة مرور Privileged EXEC مجزأة | الأولوية لها على `enable password` |
| `enable algorithm-type scrypt secret <pw>` | global config | enable secret بخوارزمية scrypt (Type 9) | الأقوى |
| `username <user> privilege 15 algorithm-type scrypt secret <pw>` | global config | مستخدم محلي بكلمة مرور Type 9 | `username netadmin privilege 15 algorithm-type scrypt secret CHANGE_ME_LAB_ONLY` |
| `username <user> secret <pw>` | global config | مستخدم محلي (Type 5 أو 9 حسب الإصدار) | تجنب `username ... password` لأنه نصي أو Type 7 |
| `service password-encryption` | global config | إخفاء كلمات المرور النصية بتشفير Type 7 | ضعيف وقابل للعكس؛ لا يغني عن secret |
| `security passwords min-length <n>` | global config | الحد الأدنى لطول كلمات المرور الجديدة | `security passwords min-length 12` |
| `login block-for <sec> attempts <n> within <sec>` | global config | إيقاف تسجيل الدخول مؤقتاً بعد محاولات فاشلة | `login block-for 120 attempts 3 within 60` |
| `login on-failure log` / `login on-success log` | global config | تسجيل محاولات الدخول | |
| `line console 0` ثم `login local` | line config | دخول الـ Console بقاعدة المستخدمين المحلية | أو `password` ثم `login` لكلمة مرور الخط |
| `crypto key generate rsa modulus <bits>` | global config | توليد مفاتيح SSH | `crypto key generate rsa modulus 2048`؛ يحتاج hostname وip domain name |
| `ip ssh version 2` | global config | فرض SSHv2 | |
| `ip ssh time-out <sec>` / `ip ssh authentication-retries <n>` | global config | الـ Timeout الخاص بالتفاوض وعدد المحاولات | |
| `line vty 0 15` | global config | الدخول إلى إعداد خطوط الوصول عن بعد | بعض الأجهزة `0 4` فقط |
| `transport input ssh` | line config | السماح بـ SSH وحده | يمنع Telnet |
| `login local` | line config | المصادقة بالمستخدمين المحليين | |
| `access-class <acl> in` | line config | تقييد العناوين المسموح لها بالدخول | `access-class MGMT-HOSTS in` |
| `privilege level <n>` | line config | مستوى الصلاحية عند الدخول إلى الخط | |
| `ip http secure-server` / `no ip http server` | global config | تفعيل HTTPS وتعطيل HTTP للإدارة الرسومية | |
| `aaa new-model` | global config | تفعيل نظام AAA | يغير سلوك الدخول فوراً؛ أعدّ مستخدماً محلياً قبله |
| `tacacs server <name>` | global config | تعريف TACACS+ Server | يليه `address ipv4 <ip>` و`key <key>` |
| `radius server <name>` | global config | تعريف RADIUS Server | يليه `address ipv4 <ip> auth-port 1812 acct-port 1813` و`key <key>` |
| `aaa group server tacacs+ <name>` | global config | مجموعة Servers | يليه `server name <name>` |
| `aaa authentication login default group tacacs+ local` | global config | المصادقة عبر TACACS+ ثم القاعدة المحلية احتياطياً | الطريقة `local` تعمل فقط إذا لم يرد الـ Server |
| `aaa authorization exec default group tacacs+ local` | global config | تفويض بدء الـ Session | |
| `aaa accounting exec default start-stop group tacacs+` | global config | محاسبة الـ Sessions | |
| `aaa accounting commands 15 default start-stop group tacacs+` | global config | تسجيل الأوامر بالمستوى 15 | |
| `login authentication <list>` | line config | ربط الخط بقائمة طرق مسماة | |
| `show ip ssh` | Privileged EXEC | إصدار SSH والـ Timeout والمحاولات | |
| `show ssh` | Privileged EXEC | الـ SSH Sessions الحالية | |
| `show users` | Privileged EXEC | المستخدمون المتصلون بالخطوط | |
| `show login` | Privileged EXEC | حالة login block-for | |
| `ssh -l <user> <ip>` | Privileged EXEC / User EXEC | الاتصال من الجهاز بجهاز آخر | `ssh -l netadmin 10.0.0.2` |

**الحد الأدنى لتشغيل SSH:**

```text
R1(config)# hostname R1
R1(config)# ip domain name example.internal
R1(config)# username netadmin privilege 15 algorithm-type scrypt secret CHANGE_ME_LAB_ONLY
R1(config)# crypto key generate rsa modulus 2048
R1(config)# ip ssh version 2
R1(config)# line vty 0 15
R1(config-line)# login local
R1(config-line)# transport input ssh
R1(config-line)# exec-timeout 10 0
```

---

### A2.20 قوائم التحكم بالوصول (ACLs)

انظر: [5.6](05-security-fundamentals.md#topic-5.6).

| الأمر | الوضع (mode) | الوظيفة | مثال/ملاحظة |
|---|---|---|---|
| `access-list <1-99> {permit / deny} <src> [<wildcard>]` | global config | Standard ACL مرقمة | `access-list 10 permit 192.168.10.0 0.0.0.255` |
| `access-list <100-199> {permit / deny} <proto> <src> <wc> <dst> <wc> [eq <port>]` | global config | Extended ACL مرقمة | `access-list 110 permit tcp 192.168.10.0 0.0.0.255 host 192.168.50.10 eq 443` |
| `ip access-list standard <name>` | global config | Standard ACL مسماة | ثم `permit host 192.168.99.10` |
| `ip access-list extended <name>` | global config | Extended ACL مسماة | ثم `permit udp any host 192.168.1.53 eq domain` |
| `<seq> {permit / deny} ...` | nacl config | إدراج سطر برقم تسلسلي | `25 permit icmp any any echo-reply` |
| `no <seq>` | nacl config | حذف سطر واحد | `no 25` |
| `remark <text>` | nacl config | تعليق توثيقي | |
| `... log` | (في نهاية السطر) | تسجيل التطابقات في syslog | مفيد لسطر deny الأخير |
| `permit tcp any any established` | ext nacl config | السماح بحركة TCP الراجعة فقط (ACK أو RST مضبوط) | فلترة بسيطة دون حالة |
| `ip access-list resequence <name> <start> <step>` | global config | إعادة ترقيم الأسطر | `ip access-list resequence USERS-IN 10 10` |
| `ip access-group <acl> {in / out}` | interface config | تطبيق ACL على Interface | واحدة لكل اتجاه ولكل بروتوكول |
| `access-class <acl> in` | line config | تطبيق Standard ACL على خطوط VTY | لحماية الإدارة |
| `ipv6 access-list <name>` | global config | ACL لـ IPv6 (مسماة دائماً) | فيها سماح ضمني لـ ND قبل المنع الضمني |
| `ipv6 traffic-filter <name> {in / out}` | interface config | تطبيق ACL لـ IPv6 على الـ Interface | |
| `show access-lists` / `show ip access-lists [<name>]` | Privileged EXEC | محتوى القوائم وعدادات التطابق | `(n matches)` بجانب كل سطر |
| `show ip interface <if>` | Privileged EXEC | يبين الـ ACL المطبقة في كل اتجاه | |
| `clear ip access-list counters [<name>]` | Privileged EXEC | تصفير العدادات | |

**كلمات مختصرة:** `host 192.0.2.1` = `192.0.2.1 0.0.0.0`، و`any` = `0.0.0.0 255.255.255.255`. أسماء TCP Ports مقبولة: `www` (80) و`domain` (53) و`ftp` (21) و`telnet` (23) و`smtp` (25) و`bgp` (179)، وأسماء UDP مثل `domain` (53) و`bootps` (67) و`tftp` (69) و`ntp` (123) و`snmp` (161). أما SSH فاكتبه رقماً: `eq 22`. العوامل: `eq` و`neq` و`gt` و`lt` و`range`.

---

### A2.21 أمان الطبقة الثانية: Port security وDHCP snooping وDAI وStorm control و802.1X

انظر: [5.7](05-security-fundamentals.md#topic-5.7) و[5.8](05-security-fundamentals.md#topic-5.8).

| الأمر | الوضع (mode) | الوظيفة | مثال/ملاحظة |
|---|---|---|---|
| `switchport port-security` | interface config | تفعيل Port security | يتطلب Port في وضع access أو trunk ثابت (ليس dynamic) |
| `switchport port-security maximum <n>` | interface config | أقصى عدد للعناوين (الافتراضي 1) | `maximum 2` لهاتف وحاسوب |
| `switchport port-security mac-address <mac>` | interface config | عنوان ثابت مسموح | `switchport port-security mac-address 0050.7966.6810` |
| `switchport port-security mac-address sticky` | interface config | تعلم العناوين وإضافتها إلى الإعداد الجاري | احفظ الإعداد ليبقى بعد الإقلاع |
| `switchport port-security violation {protect / restrict / shutdown}` | interface config | إجراء المخالفة (الافتراضي shutdown) | restrict يسجل ويزيد العداد؛ protect صامت |
| `switchport port-security aging time <min>` | interface config | تقادم العناوين الآمنة | |
| `show port-security` | Privileged EXEC | ملخص كل الـ Ports والمخالفات | |
| `show port-security interface <if>` | Privileged EXEC | الحالة (Secure-up أو Secure-shutdown) والعدد وآخر عنوان مخالف | |
| `show port-security address` | Privileged EXEC | العناوين الآمنة | |
| `errdisable recovery cause psecure-violation` | global config | استعادة تلقائية بعد مخالفة | |
| `ip dhcp snooping` | global config | تفعيل DHCP snooping على مستوى الجهاز | |
| `ip dhcp snooping vlan <list>` | global config | تفعيله على شبكات محددة | لا يعمل دون هذا الأمر |
| `no ip dhcp snooping information option` | global config | إيقاف إدراج الخيار 82 | ضروري أحياناً إذا رفض الـ Server الطلبات |
| `ip dhcp snooping trust` | interface config | Port موثوق (نحو الـ Server أو الـ Uplink) | كل الـ Ports غير موثوقة افتراضياً |
| `ip dhcp snooping limit rate <pps>` | interface config | حد لرسائل DHCP على الـ Port غير الموثوق | يحمي من استنزاف المجمّع |
| `show ip dhcp snooping` | Privileged EXEC | الشبكات المفعلة والـ Ports الموثوقة | |
| `show ip dhcp snooping binding` | Privileged EXEC | جدول الربط (MAC وIP وVLAN والـ Port) | |
| `ip arp inspection vlan <list>` | global config | تفعيل DAI | يعتمد على جدول DHCP snooping |
| `ip arp inspection trust` | interface config | Port موثوق لا تُفحص فيه رسائل ARP | الـ Uplinks |
| `ip arp inspection validate src-mac dst-mac ip` | global config | فحوص إضافية على رسائل ARP | |
| `ip arp inspection limit rate <pps>` | interface config | حد معدل ARP (الافتراضي 15 على الـ Ports غير الموثوقة) | |
| `show ip arp inspection [interfaces]` | Privileged EXEC | الإحصاءات والحالة | |
| `storm-control broadcast level <percent>` | interface config | حد لحركة الـ Broadcast على الـ Port | `storm-control broadcast level 1.00` |
| `storm-control action {shutdown / trap}` | interface config | الإجراء عند تجاوز الحد | |
| `aaa authentication dot1x default group radius` | global config | مصادقة 802.1X عبر RADIUS | يتطلب `aaa new-model` |
| `dot1x system-auth-control` | global config | تفعيل 802.1X على الـ Switch | |
| `authentication port-control auto` | interface config | الـ Port يطلب المصادقة | صيغة IBNS 1.0 الكلاسيكية (والأقدم منها `dot1x port-control auto`)؛ في وضع IBNS 2.0 على IOS XE تُكتب `access-session port-control auto` مع Policies `policy-map type control subscriber` |
| `dot1x pae authenticator` | interface config | دور الـ Port كمُصادِق | |
| `mac address-table static <mac> vlan <id> interface <if>` | global config | عنوان MAC ثابت | |
| `mac address-table aging-time <sec>` | global config | مدة التقادم (الافتراضي 300) | |
| `show mac address-table [dynamic / address <mac> / interface <if> / vlan <id>]` | Privileged EXEC | جدول MAC | |
| `show mac address-table count` | Privileged EXEC | عدد العناوين لكل VLAN | |
| `clear mac address-table dynamic` | Privileged EXEC | مسح العناوين الديناميكية | |

---

### A2.22 الشبكات اللاسلكية من سطر الأوامر

انظر: [2.9](02-network-access.md#topic-2.9) و[5.10](05-security-fundamentals.md#topic-5.10) و[1.11.d](01-network-fundamentals.md#topic-1.11.d) و[2.6](02-network-access.md#topic-2.6).

الامتحان يركز على الـ GUI الخاصة بالـ Controller، لكن الأوامر تساعدك في الفهم والتحقق. الصيغة أدناه لـ Catalyst 9800 Controller (IOS XE):

| الأمر | الوضع (mode) | الوظيفة | مثال/ملاحظة |
|---|---|---|---|
| `wlan <profile> <id> <ssid>` | global config | إنشاء ملف WLAN | `wlan CORP 1 CORP-WIFI` |
| `no security wpa akm dot1x` | wlan config | إلغاء مصادقة 802.1X (المفعلة افتراضياً) | قبل التحويل إلى PSK |
| `security wpa akm psk` | wlan config | مصادقة بمفتاح مشترك (WPA2-Personal) | |
| `security wpa psk set-key ascii 0 <key>` | wlan config | المفتاح المشترك | `security wpa psk set-key ascii 0 CHANGE_ME_LAB_ONLY` |
| `security wpa wpa2 ciphers aes` | wlan config | تشفير AES-CCMP | مفعل افتراضياً مع WPA2 |
| `no shutdown` | wlan config | تفعيل WLAN | الـ WLAN معطلة عند الإنشاء |
| `wireless profile policy <name>` | global config | ملف الـ Policy: VLAN وQoS والسلوك | يليه `vlan 10` و`no shutdown` |
| `wireless tag policy <name>` | global config | Tag يربط WLAN بملف الـ Policy | يليه `wlan CORP policy <policy-profile>` |
| `ap <ethernet-mac>` | global config | اختيار Access Point | يليه `policy-tag <name>` |
| `show wlan summary` | Privileged EXEC | قائمة WLANs وحالتها وأمانها | |
| `show wlan name <profile>` | Privileged EXEC | تفاصيل WLAN | |
| `show ap summary` | Privileged EXEC | الـ Access Points المنضمة وطرازها وعنوانها | |
| `show wireless client summary` | Privileged EXEC | الـ Clients المتصلة وحالتها | `Run` = متصل ومصادق |
| `show wireless tag policy summary` | Privileged EXEC | الـ Policy Tags | |

**في أجهزة AireOS Controller القديمة** تُستخدم أوامر عرض مختلفة مثل `show sysinfo` و`show ap summary` و`show client summary` و`show wlan summary`.

---

### A2.23 التحقق واستكشاف الأعطال (show / debug / ping / traceroute)

انظر: [1.4](01-network-fundamentals.md#topic-1.4) و[3.2.a](03-ip-connectivity.md#topic-3.2.a) و[3.1.a](03-ip-connectivity.md#topic-3.1.a).

| الأمر | الوضع (mode) | الوظيفة | مثال/ملاحظة |
|---|---|---|---|
| `ping <ip>` | User/Privileged EXEC | اختبار الوصول بـ ICMP Echo | `!` للنجاح، و`.` للـ Timeout، و`U` لوجهة غير قابلة للوصول |
| `ping` (دون عنوان) | Privileged EXEC | Ping موسع: المصدر والحجم والتكرار وبت DF | |
| `ping <ip> source <if> repeat <n> size <bytes> df-bit` | Privileged EXEC | Ping بمصدر وحجم محددين | `ping 192.168.30.1 source Loopback0 repeat 100` |
| `ping vrf <name> <ip>` | Privileged EXEC | Ping داخل VRF | |
| `traceroute <ip>` | User/Privileged EXEC | تتبع الـ Hops حتى الوجهة | `* * *` = لا رد من ذلك الـ Hop |
| `show ip route <ip>` | Privileged EXEC | أي مسار سيستخدم | |
| `show ip cef <ip>` | Privileged EXEC | قرار الـ Forwarding الفعلي | |
| `show ip protocols` | Privileged EXEC | البروتوكولات العاملة وتفاصيلها | |
| `show processes cpu sorted` | Privileged EXEC | استهلاك المعالج حسب العملية | |
| `show tech-support` | Privileged EXEC | مخرجات شاملة للدعم الفني | طويل جداً؛ احفظه في ملف |
| `debug <feature>` | Privileged EXEC | تتبع لحظي للأحداث | مثل `debug ip packet` بحذر شديد |
| `undebug all` / `no debug all` | Privileged EXEC | إيقاف كل عمليات debug | اكتبه قبل أي debug حتى تجده في السجل |
| `show debugging` | Privileged EXEC | عمليات debug المفعلة | |
| `ip sla <n>` | global config | إنشاء عملية قياس IP SLA (انظر [L3.6](L3-legacy-wan-management.md#legacy-ip-sla)) | يليه `icmp-echo 203.0.113.1 source-interface GigabitEthernet0/0/1` و`frequency 10` |
| `ip sla schedule <n> life forever start-time now` | global config | تشغيل عملية IP SLA | |
| `track <obj> ip sla <n> reachability` | global config | تتبع نتيجة IP SLA | يربط بالـ Static Route: `ip route 0.0.0.0 0.0.0.0 203.0.113.1 track 1` |
| `show ip sla statistics` | Privileged EXEC | نتائج القياس | |
| `show track` | Privileged EXEC | حالة كائنات التتبع | |
| `show crypto isakmp sa` / `show crypto ipsec sa` | Privileged EXEC | حالة الـ IPsec Tunnels | `QM_IDLE` = المرحلة الأولى قائمة؛ عدادات encaps/decaps للمرحلة الثانية |

**منهجية سريعة (من الأسفل إلى الأعلى):**

1. الطبقة الأولى والثانية: `show ip interface brief` و`show interfaces` و`show interfaces status` و`show cdp neighbors`.
2. الـ VLANs والـ Trunk: `show vlan brief` و`show interfaces trunk` و`show spanning-tree vlan <id>`.
3. العنونة: `show ip interface` و`show ipv6 interface` و`show ip arp`.
4. التوجيه: `show ip route <dest>` و`show ip ospf neighbor` و`show ip protocols`.
5. الخدمات والفلترة: `show ip nat translations` و`show access-lists` و`show ip dhcp binding` و`show ntp status`.
6. الاختبار من الطرف: `ping` ثم `traceroute` بمصدر محدد.

---

### A2.24 أوامر أنظمة تشغيل العملاء (Windows وLinux وmacOS)

انظر: [1.10](01-network-fundamentals.md#topic-1.10) و[1.5](01-network-fundamentals.md#topic-1.5) و[1.11.c](01-network-fundamentals.md#topic-1.11.c).

#### Windows (موجه الأوامر cmd أو PowerShell)

| الأمر | الوضع (mode) | الوظيفة | مثال/ملاحظة |
|---|---|---|---|
| `ipconfig` | cmd | العنوان والـ Mask والـ Gateway | لا يعرض DNS ولا MAC |
| `ipconfig /all` | cmd | كل التفاصيل: MAC وDHCP وDNS Servers ومدة الإيجار | أول أمر عند الفحص |
| `ipconfig /release` ثم `ipconfig /renew` | cmd | تحرير عنوان DHCP وطلب عنوان جديد | |
| `ipconfig /flushdns` / `ipconfig /displaydns` | cmd | مسح ذاكرة DNS المؤقتة / عرضها | |
| `ping <host>` / `ping -t <host>` / `ping -n <count> <host>` | cmd | اختبار الوصول؛ `-t` مستمر حتى Ctrl+C | Windows يرسل 4 Packets افتراضياً |
| `tracert <host>` | cmd | تتبع المسار | |
| `pathping <host>` | cmd | تتبع مع إحصاءات الفقد لكل Hop | |
| `nslookup <name> [<server>]` | cmd | استعلام DNS | `nslookup www.example.com 192.0.2.53` |
| `arp -a` | cmd | جدول ARP | |
| `route print` | cmd | الـ Routing Table | |
| `netstat -an` / `netstat -ano` | cmd | الاتصالات والـ Ports المفتوحة؛ `-o` يعرض رقم العملية | |
| `netsh wlan show interfaces` | cmd | حالة الواي فاي: SSID والقناة والإشارة والتشفير | |
| `Get-NetIPConfiguration` | PowerShell | ملخص إعداد IP | |
| `Test-NetConnection <host> -Port <n>` | PowerShell | اختبار الوصول إلى TCP Port | `Test-NetConnection www.example.com -Port 443` |
| `Resolve-DnsName <name>` | PowerShell | استعلام DNS | |

#### Linux

| الأمر | الوضع (mode) | الوظيفة | مثال/ملاحظة |
|---|---|---|---|
| `ip address` / `ip -br address` | shell | العناوين على الـ Interfaces (المختصر بـ `-br`) | `ip -4 addr show dev eth0` |
| `ip route` / `ip -6 route` | shell | الـ Routing Table والـ Default Gateway | السطر `default via ...` |
| `ip neigh` | shell | الـ Neighbor Table (ARP وND) | |
| `ip link set <if> {up / down}` | shell | تفعيل الـ Interface أو تعطيلها | يحتاج صلاحية root |
| `ss -tuln` | shell | الـ Ports المفتوحة للاستماع (TCP وUDP) | بديل `netstat` الحديث |
| `ping -c <n> <host>` | shell | اختبار الوصول بعدد محدد | دون `-c` يستمر حتى Ctrl+C |
| `traceroute <host>` / `tracepath <host>` | shell | تتبع المسار | قد يحتاج تثبيت الـ Package |
| `dig <name>` / `nslookup <name>` | shell | استعلام DNS | `dig AAAA www.example.com` |
| `resolvectl status` | shell | DNS Servers في الأنظمة التي تستخدم systemd-resolved | أو `cat /etc/resolv.conf` |
| `nmcli device show [<if>]` | shell | إعدادات NetworkManager | |
| `ethtool <if>` | shell | السرعة والازدواج وحالة الـ Link | مفيد في مشكلات الطبقة الأولى |
| `ip -6 maddr show dev <if>` | shell | مجموعات IPv6 Multicast المنضمة | |

#### macOS

| الأمر | الوضع (mode) | الوظيفة | مثال/ملاحظة |
|---|---|---|---|
| `ifconfig en0` | Terminal | العنوان والـ Mask (بصيغة ست عشرية مثل 0xffffff00) | |
| `ipconfig getifaddr en0` | Terminal | عنوان IPv4 للـ Interface فقط | |
| `networksetup -getinfo Wi-Fi` | Terminal | ملخص العنوان والـ Mask والـ Router | |
| `netstat -rn` / `netstat -rn -f inet` | Terminal | الـ Routing Table (IPv4 فقط مع `-f inet`) | |
| `route -n get default` | Terminal | الـ Default Gateway والـ Interface المؤدية إليه | |
| `scutil --dns` | Terminal | DNS Servers المستخدمة | |
| `arp -a` | Terminal | جدول ARP | |
| `ping -c <n> <host>` / `traceroute <host>` | Terminal | اختبار الوصول وتتبع المسار | |
| `dig <name>` / `nslookup <name>` | Terminal | استعلام DNS | |

---

### A2.25 بطاقة مراجعة: أوامر يكثر الخلط بينها

| الأمر الأول | الأمر الثاني | الفرق |
|---|---|---|
| `ip default-gateway` | `ip route 0.0.0.0 0.0.0.0` | الأول لـ Switch لا يوجّه (أو Router مع `no ip routing`)، والثاني للأجهزة التي توجّه |
| `ip access-group` | `access-class` | الأول على الـ Interface لحركة المرور، والثاني على خطوط VTY للإدارة |
| `ipv6 traffic-filter` | `ip access-group` | الأول لتطبيق ACL في IPv6، والثاني في IPv4 |
| `enable password` | `enable secret` | الأول نصي أو Type 7، والثاني مجزأ وله الأولوية |
| `switchport trunk allowed vlan 30` | `switchport trunk allowed vlan add 30` | الأول يستبدل القائمة كلها، والثاني يضيف |
| `logging trap` | `logging buffered` / `logging console` | الأول للـ Server الخارجي، والآخران للذاكرة والـ Console |
| `ntp server` | `ntp master` | الأول يجعل الجهاز Client، والثاني يجعله مصدراً للوقت |
| `channel-group 1 mode on` | `channel-group 1 mode active` | الأول دون تفاوض، والثاني LACP |
| `spanning-tree portfast` | `spanning-tree bpduguard enable` | الأول يسرّع التشغيل، والثاني يحمي الـ Port |
| `show ip interface brief` | `show interfaces` | الأول ملخص للعناوين والحالة، والثاني تفاصيل الطبقتين الأولى والثانية والعدادات |
| `show vlan brief` | `show interfaces trunk` | الأول الـ Access Ports، والثاني الـ Trunk Ports |
| `clear ip ospf process` | `clear ip route *` | الأول يعيد تشغيل OSPF، والثاني يعيد بناء الـ Routing Table |

---

### A2.26 أوامر موضوعات المناهج السابقة (Legacy topics)

هذه الأوامر تخص أقسام المناهج السابقة (L1 وL2 وL3)، وهي خارج أهداف 200-301 v1.1 لكنها ما زالت تعمل في شبكات كثيرة. كل جدول يبدأ برابط القسم الذي يشرحها.

#### STP الكلاسيكي وVTP والتكديس ومرآة المنافذ

انظر: [L1.1](L1-legacy-switching.md#legacy-stp-8021d-pvst) و[L1.2](L1-legacy-switching.md#legacy-vtp) و[L1.3](L1-legacy-switching.md#legacy-switch-stacking) و[L1.4](L1-legacy-switching.md#legacy-span-rspan).

| الأمر | الوضع (mode) | الوظيفة | مثال/ملاحظة |
|---|---|---|---|
| `spanning-tree mode pvst` | global config | تشغيل PVST+ (802.1D لكل VLAN) | الافتراضي في كثير من الـ Catalyst Switches |
| `spanning-tree uplinkfast` | global config | تقارب سريع لـ Switch في الـ Access Layer عند فشل الـ Root Port | يرفع قيمة أولوية الـ Bridge إلى 49152 ويزيد الـ Cost على الـ Ports الخاصة به حتى لا يصبح Root ولا مساراً عابراً؛ لا حاجة إليه مع RSTP |
| `spanning-tree backbonefast` | global config | اختصار انتظار Max age عند فشل Link غير مباشر | يُفعّل على كل الـ Switches؛ لا حاجة إليه مع RSTP |
| `vtp domain <name>` | global config | اسم نطاق VTP | حساس لحالة الأحرف ويجب أن يتطابق |
| `vtp mode {server / client / transparent / off}` | global config | دور الـ Switch في VTP | الافتراضي `server`، والوضع `off` متاح في الإصدارات التي تدعم VTPv3 |
| `vtp version {1 / 2 / 3}` | global config | إصدار VTP | VTPv3 يتطلب `vtp primary` لتعديل قاعدة VLANs |
| `vtp password <pw>` | global config | كلمة مرور النطاق | `vtp password CHANGE_ME_LAB_ONLY` |
| `vtp pruning` | global config | تقليم غمر الحركة على الـ Trunk | |
| `vtp primary` | Privileged EXEC | جعل الـ Switch Primary server في VTPv3 | |
| `show vtp status` | Privileged EXEC | الإصدار والنطاق والوضع ورقم المراجعة (Configuration Revision) | أول أمر قبل وصل Switch مستعمل بالشبكة |
| `switch <n> priority <1-15>` | Privileged EXEC (IOS XE) | أولوية العضو في انتخاب Active للمجموعة | الأعلى يفوز، والافتراضي 1؛ في الـ Switches القديمة العاملة بـ IOS مثل 3750 كان الأمر في global config |
| `switch <n> renumber <new-n>` | Privileged EXEC (IOS XE) | تغيير رقم العضو في المجموعة | يتطلب إعادة تشغيل العضو |
| `show switch` | Privileged EXEC | أعضاء المجموعة وأدوارهم وأولوياتهم وحالتهم | |
| `monitor session <n> source {interface <if> / vlan <id>} [rx / tx / both]` | global config | مصدر SPAN | `monitor session 1 source interface GigabitEthernet1/0/10 both` |
| `monitor session <n> destination interface <if> [encapsulation replicate]` | global config | الـ Destination Port في SPAN | الـ Destination Port لا يعمل كـ Port عادي أثناء الـ Session |
| `remote-span` | vlan config | تخصيص VLAN لنقل حركة RSPAN | على كل الـ Switches في المسار |
| `monitor session <n> destination remote vlan <id>` / `monitor session <n> source remote vlan <id>` | global config | طرفا RSPAN: الـ Source Switch ثم الـ Switch المتصل بالمحلل | |
| `monitor session <n> type erspan-source` | global config | ERSPAN Source Session | يليه `source` و`destination` و`erspan-id` و`ip address` و`origin ip address` |
| `show monitor [session <n>]` | Privileged EXEC | الـ SPAN Sessions ومصادرها ووجهاتها | |

#### RIP وEIGRP

انظر: [L2.1](L2-legacy-routing.md#legacy-ripv2) و[L2.2](L2-legacy-routing.md#legacy-eigrp-ipv4) و[L2.3](L2-legacy-routing.md#legacy-eigrp-ipv6).

| الأمر | الوضع (mode) | الوظيفة | مثال/ملاحظة |
|---|---|---|---|
| `router rip` | global config | تشغيل RIP | |
| `version 2` | router config | استخدام RIPv2 | دونه يرسل الـ Router v1 ويستقبل v1 وv2 |
| `network <classful-network>` | router config | تفعيل RIP على الـ Interfaces التابعة للشبكة الرئيسية | `network 10.0.0.0`؛ لا يقبل Mask |
| `no auto-summary` | router config | إيقاف الـ Auto-summary عند حدود الفئات | ضروري مع الشبكات غير المتصلة |
| `show ip rip database` | Privileged EXEC | قاعدة مسارات RIP | |
| `ipv6 router rip <name>` | global config | تشغيل RIPng | الاسم محلي |
| `ipv6 rip <name> enable` | interface config | تفعيل RIPng على الـ Interface | |
| `router eigrp <asn>` | global config | تشغيل EIGRP بالصيغة الكلاسيكية | رقم الـ Autonomous System يجب أن يتطابق بين الـ Neighbors |
| `network <net> [<wildcard>]` | router config | تفعيل EIGRP على الـ Interfaces المطابقة | `network 10.1.0.0 0.0.255.255` |
| `eigrp router-id <a.b.c.d>` | router config | معرّف الـ Router في EIGRP | |
| `variance <n>` | router config | الـ Load Balancing على مسارات غير متساوية | يشمل Feasible successors فقط |
| `router eigrp <name>` ثم `address-family ipv4 unicast autonomous-system <asn>` | global config ثم router config | EIGRP بالصيغة المسماة (Named mode) | إعدادات الـ Interfaces تحت `af-interface` |
| `ip hello-interval eigrp <asn> <sec>` / `ip hold-time eigrp <asn> <sec>` | interface config | EIGRP Timers | الافتراضي 5 و15 ثانية على الـ Links السريعة؛ لا يلزم تطابقها |
| `ipv6 router eigrp <asn>` | global config | تشغيل EIGRP لـ IPv6 بالصيغة الكلاسيكية | يحتاج `eigrp router-id` إن لم يوجد عنوان IPv4، وفي بعض الإصدارات `no shutdown` |
| `ipv6 eigrp <asn>` | interface config | تفعيل EIGRPv6 على الـ Interface | لا يوجد أمر `network` في EIGRPv6 الكلاسيكي |
| `show ip eigrp neighbors` | Privileged EXEC | EIGRP Neighbors | |
| `show ip eigrp topology [all-links]` | Privileged EXEC | جدول الـ Topology: Successor وFeasible successor وFD وRD | |
| `show ip eigrp interfaces` | Privileged EXEC | الـ Interfaces المشاركة في EIGRP | |
| `show ipv6 eigrp neighbors` | Privileged EXEC | الـ EIGRPv6 Neighbors (بعناوين Link-local) | |

#### OSPF متعدد المناطق وOSPFv3 وeBGP وإعادة التوزيع

انظر: [L2.4](L2-legacy-routing.md#legacy-ospf-multiarea) و[L2.5](L2-legacy-routing.md#legacy-ospfv3) و[L2.6](L2-legacy-routing.md#legacy-ebgp-single-homed) و[L2.7](L2-legacy-routing.md#legacy-routing-protocols-compare).

| الأمر | الوضع (mode) | الوظيفة | مثال/ملاحظة |
|---|---|---|---|
| `area <id> range <net> <mask>` | router config (على ABR) | تلخيص مسارات الـ Area عند حدودها | `area 1 range 10.1.0.0 255.255.252.0` |
| `summary-address <net> <mask>` | router config (على ASBR) | الـ Summarization للمسارات الخارجية المعاد توزيعها | |
| `show ip ospf border-routers` | Privileged EXEC | الـ ABRs والـ ASBRs المعروفة | |
| `ipv6 router ospf <pid>` | global config | تشغيل OSPFv3 بالصيغة الكلاسيكية | يحتاج `router-id` إن لم يوجد عنوان IPv4 |
| `ipv6 ospf <pid> area <id>` | interface config | تفعيل OSPFv3 على الـ Interface | |
| `router ospfv3 <pid>` ثم `address-family ipv6 unicast` | global config ثم router config | صيغة OSPFv3 الحديثة متعددة العائلات | على الـ Interface: `ospfv3 <pid> ipv6 area <id>` |
| `show ipv6 ospf neighbor` / `show ipv6 ospf interface brief` | Privileged EXEC | الـ Neighbors في OSPFv3 والـ Interfaces المشاركة فيه | |
| `router bgp <asn>` | global config | تشغيل BGP | `router bgp 65010` |
| `neighbor <ip> remote-as <asn>` | router config | تعريف BGP Neighbor | رقم AS مختلف = eBGP |
| `network <net> mask <mask>` | router config | الإعلان عن شبكة في BGP | يجب أن تطابق مساراً موجوداً بالضبط في الـ Routing Table |
| `neighbor <ip> default-originate` | router config | إرسال Default Route إلى الـ Neighbor | |
| `show ip bgp summary` | Privileged EXEC | الـ Neighbors وحالتها وعدد الـ Prefixes المستلمة | رقم في عمود State/PfxRcd = الـ Session في حالة Established |
| `show ip bgp` | Privileged EXEC | جدول BGP | `*>` = أفضل مسار صالح |
| `redistribute static subnets` | router config (OSPF) | إدخال الـ Static Routes إلى OSPF | يصبح الـ Router هو ASBR، والكلمة `subnets` تضاف تلقائياً في إصدارات IOS الحديثة |
| `redistribute ospf <pid> metric <bw> <delay> <rel> <load> <mtu>` | router config (EIGRP) | إدخال مسارات OSPF إلى EIGRP بـ Metric أولي | دون Metric تُعدّ المسارات غير قابلة للوصول في EIGRP |

#### الروابط التسلسلية وPPP وPPPoE وGRE والإقلاع

انظر: [L3.1](L3-legacy-wan-management.md#legacy-serial-hdlc-ppp) و[L3.2](L3-legacy-wan-management.md#legacy-mlppp) و[L3.3](L3-legacy-wan-management.md#legacy-pppoe) و[L3.4](L3-legacy-wan-management.md#legacy-gre-tunnels) و[L3.7](L3-legacy-wan-management.md#legacy-boot-password-recovery).

| الأمر | الوضع (mode) | الوظيفة | مثال/ملاحظة |
|---|---|---|---|
| `encapsulation {hdlc / ppp}` | interface config (Serial) | الـ Encapsulation في الطبقة الثانية | الافتراضي HDLC؛ يجب أن يتطابق الطرفان |
| `clock rate <bps>` | interface config (Serial) | سرعة الساعة على طرف DCE | تحقق من الطرف بـ `show controllers serial <if>` |
| `ppp authentication {chap / pap}` | interface config | طلب مصادقة PPP من الطرف الآخر | |
| `username <peer-hostname> password <pw>` | global config | كلمة سر CHAP المشتركة | اسم المستخدم هو الـ Hostname للطرف الآخر، وكلمة المرور متطابقة على الطرفين |
| `ppp pap sent-username <user> password <pw>` | interface config | البيانات التي يرسلها الـ Router في PAP | |
| `interface multilink <n>` ثم `ppp multilink group <n>` | global config ثم interface config | دمج Links في Multilink PPP | تُضاف `ppp multilink` على الـ Physical Interfaces والـ Logical Interface |
| `show ppp multilink` | Privileged EXEC | أعضاء الحزمة (Bundle) وحالتها | |
| `interface dialer <n>` | global config | الـ Logical Interface للـ PPPoE Client | يليه `encapsulation ppp` و`ip address negotiated` و`dialer pool <n>` و`ip mtu 1492` |
| `pppoe enable group global` ثم `pppoe-client dial-pool-number <n>` | interface config (Physical) | ربط الـ Physical Interface بـ Dialer Pool | |
| `show pppoe session` | Privileged EXEC | الـ PPPoE Sessions | |
| `interface tunnel <n>` | global config | إنشاء Tunnel Interface | يليه `ip address` و`tunnel source <if>` و`tunnel destination <ip>` |
| `tunnel mode gre ip` | interface config (Tunnel) | وضع GRE فوق IPv4 | الوضع الافتراضي لـ Tunnel Interfaces |
| `show interfaces tunnel <n>` | Privileged EXEC | حالة الـ Tunnel ومصدره ووجهته | الـ Tunnel يكون up/up إذا وُجد مسار إلى الوجهة |
| `debug ppp authentication` | Privileged EXEC | تتبع مصادقة PAP/CHAP | |
| `confreg 0x2142` | ROMMON | تجاهل startup-config عند الإقلاع التالي | ثم `reset` |
| `config-register 0x2102` | global config | إعادة سجل الإعداد إلى القيمة العادية | بعد استعادة كلمة المرور وحفظ الإعداد |
