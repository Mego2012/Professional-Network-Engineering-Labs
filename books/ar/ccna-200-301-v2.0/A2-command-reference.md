## الملحق A2 — مرجع الأوامر (Command Reference)

يجمع هذا الملحق الأوامر المستخدمة في فصول الكتاب الخمسة: أوامر Cisco IOS XE على الـ Routers والـ Switches، وأوامر الـ Wireless LAN Controller Catalyst 9800، وأوامر أنظمة تشغيل الـ Clients (Windows وmacOS وLinux)، وأوامر Ansible وGit، وأدوات SNMP والـ Containers على الـ Host. الأوامر مرتبة حسب الموضوع، ولكل أمر صيغته، والوضع (Mode) الذي يُكتب فيه، ووظيفته بالعربية، ورابط إلى القسم الذي يشرحه أو يستخدمه في مثال.

**قبل أن تبدأ:**

- الصيغ مكتوبة لإصدارات IOS XE الحديثة (الـ Routers من طراز Catalyst 8000 وISR، والـ Switches من طراز Catalyst 9000) ما لم يُذكر غير ذلك. الأوامر المعلّمة بالرمز **†** تختلف صيغتها أو توفرها حسب المنصة أو الإصدار (مثل أوامر WLC، وEPC، وRA Guard، وبعض خيارات Storm control والتثبيت)؛ تحقق منها بعلامة الاستفهام `?` على جهازك قبل الاعتماد عليها.
- ما بين `< >` قيمة تضعها أنت، و`[ ]` جزء اختياري، و`{a / b}` اختيار واحد من البدائل، و`...` تعني بقية الأمر كما في السطر السابق. داخل الجداول تُكتب علامة الأنبوب في أوامر الفلترة بصيغة `\|`، وهي في الجهاز `|` عادية.
- كل العناوين في الأمثلة من النطاقات الخاصة (RFC 1918) أو نطاقات التوثيق (192.0.2.0/24 و198.51.100.0/24 و203.0.113.0/24 و2001:db8::/32)، وكل كلمة مرور أو مفتاح هو `CHANGE_ME_LAB_ONLY`. هذه قيمة مخبرية فقط، ولا تُستخدم في شبكة حقيقية.
- الأمر وحده لا يكفي: افتح القسم المرتبط لتفهم لماذا تكتبه، وما الخطأ الشائع معه، وكيف تتحقق من أثره.

**اختصارات عمود الوضع:** EXEC = Privileged EXEC (`R1#`)؛ Global = Global configuration (`R1(config)#`)؛ Interface = إعداد الـ Interface أو مجموعة Interfaces؛ Subinterface = Interface فرعية؛ Line = الـ Console أو VTY؛ Router = `router ospf` أو `ipv6 router ospf`؛ VLAN وDHCP pool وACL وServer وServer group وRA guard policy وARP ACL وVRRP = الأوضاع الفرعية الخاصة بها؛ WLAN = وضع ملف WLAN في Catalyst 9800؛ Shell/Terminal = سطر أوامر Linux أو macOS؛ cmd/PowerShell = Windows؛ Playbook = داخل ملف YAML في Ansible.

**الأقسام:** [A2.1](#a2-1) · [A2.2](#a2-2) · [A2.3](#a2-3) · [A2.4](#a2-4) · [A2.5](#a2-5) · [A2.6](#a2-6) · [A2.7](#a2-7) · [A2.8](#a2-8) · [A2.9](#a2-9) · [A2.10](#a2-10) · [A2.11](#a2-11) · [A2.12](#a2-12) · [A2.13](#a2-13) · [A2.14](#a2-14) · [A2.15](#a2-15) · [A2.16](#a2-16) · [A2.17](#a2-17) · [A2.18](#a2-18) · [A2.19](#a2-19) · [A2.20](#a2-20) · [A2.21](#a2-21) · [A2.22](#a2-22) · [A2.23](#a2-23) · [A2.24](#a2-24) · [A2.25](#a2-25) · [A2.26](#a2-26) · [A2.27](#a2-27) · [A2.28](#a2-28) · [A2.29](#a2-29) · [A2.30](#a2-30) · [A2.31](#a2-31) · [A2.32](#a2-32) · [A2.33](#a2-33) · [A2.34](#a2-34)

---

<a id="a2-1"></a>

### A2.1 أوضاع IOS XE والموجّهات (Modes and prompts)

| الوضع | شكل الموجّه | كيف تدخله | كيف تخرج منه |
|---|---|---|---|
| User EXEC | `R1>` | الاتصال بالجهاز | `exit` أو `logout` |
| Privileged EXEC | `R1#` | `enable` | `disable` |
| Global configuration | `R1(config)#` | `configure terminal` | `end` أو Ctrl+Z |
| Interface | `R1(config-if)#` | `interface GigabitEthernet0/0/0` | `exit` |
| Interface range | `SW1(config-if-range)#` | `interface range GigabitEthernet1/0/1 - 12` | `exit` |
| Subinterface | `R1(config-subif)#` | `interface GigabitEthernet0/0/1.10` | `exit` |
| VLAN | `SW1(config-vlan)#` | `vlan 10` | `exit` |
| Line | `R1(config-line)#` | `line vty 0 15` | `exit` |
| OSPFv2 / OSPFv3 | `R1(config-router)#` / `R1(config-rtr)#` | `router ospf 1` / `ipv6 router ospf 1` | `exit` |
| DHCP pool | `R1(dhcp-config)#` | `ip dhcp pool VLAN10` | `exit` |
| Named ACL | `R1(config-std-nacl)#` / `R1(config-ext-nacl)#` | `ip access-list standard/extended NAME` | `exit` |
| ARP ACL | `SW1(config-arp-nacl)#` | `arp access-list NAME` | `exit` |
| TACACS+ / RADIUS server | `R1(config-server-tacacs)#` / `R1(config-radius-server)#` | `tacacs server NAME` / `radius server NAME` | `exit` |
| AAA server group | `R1(config-sg-tacacs+)#` | `aaa group server tacacs+ NAME` | `exit` |
| RA guard policy | `SW1(config-nd-raguard)#` | `ipv6 nd raguard policy NAME` | `exit` |
| VRRPv3 group | `R1(config-if-vrrp)#` | `vrrp 20 address-family ipv4` | `exit` |
| WLAN (Catalyst 9800) | `WLC1(config-wlan)#` | `wlan NAME 3 SSID` | `exit` |

**قاعدة ذهبية:** أوامر العرض والاختبار (`show` و`ping` و`traceroute` و`copy`) تُكتب في Privileged EXEC. إذا كنت داخل وضع الإعداد فاسبقها بـ `do`، مثل `do show ip interface brief`. ويقبل IOS أي اختصار فريد للكلمة: `sh ip int br` تعني `show ip interface brief`، وقد ترى الأوامر مختصرة هكذا في الامتحان.

**فلترة المخرجات:** بعد أي أمر `show` تستطيع إضافة `| include <نص>` لعرض الأسطر المطابقة فقط، و`| exclude <نص>` لإخفائها، و`| begin <نص>` للبدء من أول تطابق، و`| section <نص>` لعرض قسم كامل من الإعداد. النص تعبير منتظم، فتستطيع كتابة `| include Mode|VLAN` لمطابقة كلمتين.


---

<a id="a2-2"></a>

### A2.2 الواجهات والكابلات والوحدات الضوئية

> الأوامر التي تكشف حالة الطبقة الأولى: هل الـ Link up؟ ما السرعة والاتجاه؟ هل الضوء كافٍ؟ هل في الـ Cable زوج مقطوع؟

انظر: [1.1](01-infrastructure-and-connectivity.md#topic-1.1)، [1.3](01-infrastructure-and-connectivity.md#topic-1.3)، [2.1.a](02-switching-and-access.md#topic-2.1.a)، [2.1.b](02-switching-and-access.md#topic-2.1.b)، [2.4](02-switching-and-access.md#topic-2.4).

| الأمر | الوضع | الوظيفة | القسم |
|---|---|---|---|
| `show interfaces` | EXEC | الحالة الكاملة لكل Interface، وتشمل up/down، والسرعة والاتجاه، وعدادات CRC وinput errors وcollisions وlate collision | [1.1](01-infrastructure-and-connectivity.md#topic-1.1) |
| `show interfaces <if>` | EXEC | تفاصيل Interface واحدة؛ ابدأ بسطر الحالة ثم العدادات | [1.1](01-infrastructure-and-connectivity.md#topic-1.1) |
| `show interfaces status` | EXEC | جدول مختصر: الوصف، الحالة (connected/notconnect/err-disabled)، VLAN أو trunk أو routed، الاتجاه والسرعة (a- تعني تفاوضاً) | [1.1](01-infrastructure-and-connectivity.md#topic-1.1) |
| `show interfaces status err-disabled` | EXEC | الـ Ports المعطلة وسبب التعطيل لكل منها | [2.4](02-switching-and-access.md#topic-2.4) |
| `show interfaces counters errors` | EXEC | عدادات الأخطاء لكل الـ Ports في جدول واحد | [1.1](01-infrastructure-and-connectivity.md#topic-1.1) |
| `clear counters [<if>]` | EXEC | تصفير العدادات لتعرف هل الأخطاء ما زالت تزداد الآن | [1.1](01-infrastructure-and-connectivity.md#topic-1.1) |
| `show interfaces transceiver` | EXEC | قراءات الوحدة الضوئية (DOM): الحرارة والجهد وTx/Rx power بالـ dBm | [1.1](01-infrastructure-and-connectivity.md#topic-1.1) |
| `show interfaces transceiver detail` † | EXEC | القراءات مع حدود الإنذار والتحذير العليا والدنيا لكل قيمة | [1.1](01-infrastructure-and-connectivity.md#topic-1.1) |
| `show inventory` | EXEC | قائمة الوحدات والـ SFPs المركبة وأرقامها التسلسلية ونوعها | [1.1](01-infrastructure-and-connectivity.md#topic-1.1) |
| `test cable-diagnostics tdr interface <if>` † | EXEC | تشغيل اختبار TDR على Cable نحاسي (يقطع الـ Link لحظياً على بعض المنصات) | [1.1](01-infrastructure-and-connectivity.md#topic-1.1) |
| `show cable-diagnostics tdr interface <if>` † | EXEC | نتيجة TDR: طول كل زوج وحالته (Normal أو Open أو Short) | [1.1](01-infrastructure-and-connectivity.md#topic-1.1) |
| `interface <type><slot/port>` | Global | الدخول إلى إعداد Interface، مثل interface GigabitEthernet1/0/48 | [2.1.a](02-switching-and-access.md#topic-2.1.a) |
| `interface range <if> - <n>` | Global | إعداد مجموعة Ports متتالية دفعة واحدة؛ يُفصل غير المتتالي بفاصلة | [2.1.a](02-switching-and-access.md#topic-2.1.a) |
| `description <text>` | Interface | وصف الـ Port (الجهاز والـ Port المقابل)؛ أساس التوثيق | [2.1.a](02-switching-and-access.md#topic-2.1.a) |
| `shutdown / no shutdown` | Interface | إغلاق الـ Interface إدارياً أو تشغيلها؛ الثنائي يعيد الـ Port من err-disabled بعد إزالة السبب | [1.1](01-infrastructure-and-connectivity.md#topic-1.1) |
| `speed auto / speed <10/100/1000>` | Interface | التفاوض على السرعة أو تثبيتها؛ ثبّت الطرفين معاً أو اتركهما على auto | [1.1](01-infrastructure-and-connectivity.md#topic-1.1) |
| `duplex auto / duplex full` | Interface | التفاوض على الاتجاه أو تثبيته؛ تثبيت طرف واحد سبب شائع لعدم تطابق الاتجاه | [1.1](01-infrastructure-and-connectivity.md#topic-1.1) |
| `no switchport` | Interface | تحويل الـ Port في الـ Switch إلى Port موجَّه في الطبقة الثالثة ليقبل عنوان IP | [2.1.a](02-switching-and-access.md#topic-2.1.a) |
| `switchport` | Interface | إعادة الـ Port إلى الطبقة الثانية | [2.1.a](02-switching-and-access.md#topic-2.1.a) |
| `ip routing` | Global | تفعيل التوجيه في الـ Switch من الطبقة الثالثة؛ بدونه لا توجيه بين SVIs | [2.1.a](02-switching-and-access.md#topic-2.1.a) |
| `ip mtu <bytes>` | Interface | أكبر IP Packet على الـ Interface الموجهة | [2.1.a](02-switching-and-access.md#topic-2.1.a) |
| `system mtu <bytes>` † | Global | قيمة MTU للطبقة الثانية في الـ Switch (للـ Jumbo Frames)؛ يختلف أثره حسب المنصة | [2.1.a](02-switching-and-access.md#topic-2.1.a) |
| `show interfaces <if> switchport` | EXEC | الوضع الإداري والتشغيلي (access/trunk)، وVLAN البيانات والصوت، وحالة التفاوض وNative VLAN | [2.1.b](02-switching-and-access.md#topic-2.1.b) |
| `show running-config interface <if>` | EXEC | إعداد Interface واحدة فقط من الإعداد الجاري | [1.3](01-infrastructure-and-connectivity.md#topic-1.3) |
| `show logging \| include <text>` | EXEC | البحث في السجل عن رسائل محددة، مثل DUPLEX_MISMATCH أو UPDOWN | [1.1](01-infrastructure-and-connectivity.md#topic-1.1) |

---

<a id="a2-3"></a>

### A2.3 عناوين IPv4 وIPv6

انظر: [1.3](01-infrastructure-and-connectivity.md#topic-1.3)، [1.4](01-infrastructure-and-connectivity.md#topic-1.4)، [1.7](01-infrastructure-and-connectivity.md#topic-1.7)، [2.1.d](02-switching-and-access.md#topic-2.1.d)، [2.4](02-switching-and-access.md#topic-2.4).

| الأمر | الوضع | الوظيفة | القسم |
|---|---|---|---|
| `ip address <ip> <mask>` | Interface | عنوان IPv4 ثابت للـ Interface؛ ويرفض IOS أي عنوان تتداخل شبكته مع Interface أخرى | [1.3](01-infrastructure-and-connectivity.md#topic-1.3) |
| `ip address <ip> 255.255.255.254` | Interface | عنونة Link نقطة إلى نقطة بـ Mask /31 (RFC 3021) دون عنوان شبكة أو Broadcast | [1.3](01-infrastructure-and-connectivity.md#topic-1.3) |
| `ip address dhcp` | Interface | جعل الـ Interface تعمل كـ DHCP Client (مثل الـ Link نحو المزود) | [1.7](01-infrastructure-and-connectivity.md#topic-1.7) |
| `ip default-gateway <ip>` | Global | الـ Default Gateway للـ Switch من الطبقة الثانية لحركة الإدارة؛ لا أثر له إذا فُعّل ip routing | [2.1.d](02-switching-and-access.md#topic-2.1.d) |
| `show ip interface brief` | EXEC | كل الـ Interfaces مع العنوان والطريقة (manual/DHCP/NVRAM) والحالة والبروتوكول | [1.3](01-infrastructure-and-connectivity.md#topic-1.3) |
| `show ip interface brief \| exclude unassigned` | EXEC | الـ Interfaces التي تحمل عناوين فقط | [1.3](01-infrastructure-and-connectivity.md#topic-1.3) |
| `show ip interface <if>` | EXEC | تفاصيل IP للـ Interface: الـ Mask وhelper address وACLs المطبقة | [1.7](01-infrastructure-and-connectivity.md#topic-1.7) |
| `show ip arp [<ip>]` | EXEC | جدول ARP؛ Incomplete يعني أن الـ Neighbor لم يرد | [2.4](02-switching-and-access.md#topic-2.4) |
| `show mac address-table address <mac>` | EXEC | على أي Port وVLAN يقع عنوان MAC معين | [1.3](01-infrastructure-and-connectivity.md#topic-1.3) |
| `ipv6 unicast-routing` | Global | تفعيل توجيه IPv6 وإرسال RA؛ غيابه يجعل الـ Router يتصرف كـ Host لا يوجه | [1.4](01-infrastructure-and-connectivity.md#topic-1.4) |
| `ipv6 address <prefix>/<len>` | Interface | عنوان IPv6 عام ثابت | [1.4](01-infrastructure-and-connectivity.md#topic-1.4) |
| `ipv6 address <prefix>/64 eui-64` | Interface | عنوان يشتق معرف الـ Interface من عنوان MAC بطريقة Modified EUI-64 | [1.4](01-infrastructure-and-connectivity.md#topic-1.4) |
| `ipv6 address fe80::1 link-local` | Interface | تثبيت عنوان link-local سهل القراءة لتستخدمه الـ Hosts كـ Gateway | [1.4](01-infrastructure-and-connectivity.md#topic-1.4) |
| `ipv6 address autoconfig [default]` | Interface | الـ Interface تبني عنوانها بـ SLAAC، و default تضيف مساراً افتراضياً من RA | [1.4](01-infrastructure-and-connectivity.md#topic-1.4) |
| `ipv6 enable` | Interface | تفعيل IPv6 بعنوان link-local فقط | [1.4](01-infrastructure-and-connectivity.md#topic-1.4) |
| `show ipv6 interface brief` | EXEC | عناوين IPv6 لكل Interface؛ [DUP] أو [TEN] علامة مشكلة | [1.4](01-infrastructure-and-connectivity.md#topic-1.4) |
| `show ipv6 interface <if>` | EXEC | العناوين ومجموعات Multicast التي انضمت إليها الـ Interface (FF02::1 وFF02::2) وإعدادات ND | [1.4](01-infrastructure-and-connectivity.md#topic-1.4) |
| `show ipv6 neighbors` | EXEC | الـ Neighbor Table في IPv6 (المقابل لجدول ARP) | [1.4](01-infrastructure-and-connectivity.md#topic-1.4) |
| `show running-config \| include ipv6 unicast-routing` | EXEC | التأكد من تفعيل توجيه IPv6 | [1.4](01-infrastructure-and-connectivity.md#topic-1.4) |

---

<a id="a2-4"></a>

### A2.4 الشبكات اللاسلكية على Catalyst 9800

> صيغة أوامر WLC تختلف بين إصدارات IOS XE للـ Controller، لذلك كل هذه الأوامر معلمة †. تحقق منها بـ `?` على إصدارك.

انظر: [1.5.a](01-infrastructure-and-connectivity.md#topic-1.5.a)، [1.5.c](01-infrastructure-and-connectivity.md#topic-1.5.c).

| الأمر | الوضع | الوظيفة | القسم |
|---|---|---|---|
| `wlan <profile> <id> <ssid>` † | Global (WLC) | إنشاء ملف WLAN ودخول وضعه، مثل wlan CORP-SAE 3 CORP-SAE | [1.5.c](01-infrastructure-and-connectivity.md#topic-1.5.c) |
| `no security wpa akm dot1x` † | WLAN | إزالة المصادقة المؤسسية الافتراضية قبل التحويل إلى وضع شخصي | [1.5.c](01-infrastructure-and-connectivity.md#topic-1.5.c) |
| `no security wpa wpa2` † | WLAN | تعطيل WPA2 على الملف | [1.5.c](01-infrastructure-and-connectivity.md#topic-1.5.c) |
| `security wpa wpa2` † | WLAN | تفعيل WPA2 | [1.5.c](01-infrastructure-and-connectivity.md#topic-1.5.c) |
| `security wpa wpa3` † | WLAN | تفعيل WPA3 | [1.5.c](01-infrastructure-and-connectivity.md#topic-1.5.c) |
| `security wpa akm sae` † | WLAN | إدارة المفاتيح بـ SAE (WPA3-Personal) | [1.5.c](01-infrastructure-and-connectivity.md#topic-1.5.c) |
| `security wpa akm psk` † | WLAN | إدارة المفاتيح بـ PSK (WPA2-Personal) | [1.5.c](01-infrastructure-and-connectivity.md#topic-1.5.c) |
| `security wpa psk set-key ascii 0 CHANGE_ME_LAB_ONLY` † | WLAN | ضبط كلمة المرور المشتركة (قيمة مخبرية فقط) | [1.5.c](01-infrastructure-and-connectivity.md#topic-1.5.c) |
| `security pmf mandatory` † | WLAN | جعل حماية الـ Frames الإدارية إلزامية، وهي شرط WPA3 | [1.5.c](01-infrastructure-and-connectivity.md#topic-1.5.c) |
| `no shutdown` † | WLAN | تشغيل الـ WLAN بعد إعدادها | [1.5.c](01-infrastructure-and-connectivity.md#topic-1.5.c) |
| `show wlan summary` † | EXEC (WLC) | كل ملفات WLAN وحالتها والـ SSID وطريقة الأمان | [1.5.c](01-infrastructure-and-connectivity.md#topic-1.5.c) |
| `show wlan name <name>` † | EXEC (WLC) | تفاصيل ملف WLAN واحد بما فيها AKM وPMF | [1.5.c](01-infrastructure-and-connectivity.md#topic-1.5.c) |
| `show wireless client summary` † | EXEC (WLC) | الـ Clients المتصلة وحالتها (Run تعني الاكتمال) | [1.5.c](01-infrastructure-and-connectivity.md#topic-1.5.c) |
| `show wireless client mac-address <mac> detail` † | EXEC (WLC) | تفاصيل الـ Client، وتشمل SSID ونوع الـ Policy والتشفير وAKM وحالة مدير الـ Policy | [1.5.c](01-infrastructure-and-connectivity.md#topic-1.5.c) |
| `show ap dot11 24ghz summary` † | EXEC (WLC) | قنوات الـ Access Points وقدرتها على راديو 2.4 GHz | [1.5.a](01-infrastructure-and-connectivity.md#topic-1.5.a) |
| `show ap dot11 5ghz summary` † | EXEC (WLC) | قنوات الـ Access Points وعرضها وقدرتها على راديو 5 GHz | [1.5.a](01-infrastructure-and-connectivity.md#topic-1.5.a) |

---

<a id="a2-5"></a>

### A2.5 DHCPv4: الخادم والترحيل والعميل

انظر: [1.7](01-infrastructure-and-connectivity.md#topic-1.7).

| الأمر | الوضع | الوظيفة | القسم |
|---|---|---|---|
| `service dhcp` | Global | خدمة DHCP في IOS (مفعلة افتراضياً)؛ no service dhcp يوقف الـ Server والترحيل | [1.7](01-infrastructure-and-connectivity.md#topic-1.7) |
| `ip dhcp excluded-address <first> [<last>]` | Global | استثناء عناوين (الـ Gateway والـ Servers) من التوزيع | [1.7](01-infrastructure-and-connectivity.md#topic-1.7) |
| `ip dhcp pool <name>` | Global | إنشاء نطاق DHCP ودخول وضع dhcp-config | [1.7](01-infrastructure-and-connectivity.md#topic-1.7) |
| `network <net> <mask>` | DHCP pool | شبكة النطاق؛ يجب أن تحتوي عنوان giaddr للطلبات المرحّلة | [1.7](01-infrastructure-and-connectivity.md#topic-1.7) |
| `default-router <ip>` | DHCP pool | الـ Gateway الذي يُعطى للـ Clients | [1.7](01-infrastructure-and-connectivity.md#topic-1.7) |
| `dns-server <ip>` | DHCP pool | عنوان الـ DNS Server للـ Clients | [1.7](01-infrastructure-and-connectivity.md#topic-1.7) |
| `domain-name <name>` | DHCP pool | اسم النطاق للـ Clients | [1.7](01-infrastructure-and-connectivity.md#topic-1.7) |
| `lease <days> [<hours>]` | DHCP pool | مدة الإيجار، مثل lease 0 8 لثماني ساعات | [1.7](01-infrastructure-and-connectivity.md#topic-1.7) |
| `ip helper-address <server-ip>` | Interface | جعل الـ Interface أو الـ SVI تعمل كـ Relay Agent يحوّل رسائل DHCP Broadcast إلى الـ Server | [1.7](01-infrastructure-and-connectivity.md#topic-1.7) |
| `ip dhcp relay information trusted` † | Interface | قبول الطلبات التي تحمل Option 82 على هذه الـ Interface | [1.7](01-infrastructure-and-connectivity.md#topic-1.7) |
| `ip dhcp relay information trust-all` † | Global | قبول Option 82 على كل الـ Interfaces | [1.7](01-infrastructure-and-connectivity.md#topic-1.7) |
| `show ip dhcp binding` | EXEC | العناوين المؤجرة ولمن ومتى تنتهي | [1.7](01-infrastructure-and-connectivity.md#topic-1.7) |
| `show ip dhcp pool [<name>]` | EXEC | إجمالي العناوين والمؤجر والمستثنى في النطاق | [1.7](01-infrastructure-and-connectivity.md#topic-1.7) |
| `show ip dhcp conflict` | EXEC | العناوين التي وجدها الـ Server مستخدمة فاستبعدها | [1.7](01-infrastructure-and-connectivity.md#topic-1.7) |
| `clear ip dhcp conflict {* / <ip>}` | EXEC | مسح التعارضات بعد حل سببها | [1.7](01-infrastructure-and-connectivity.md#topic-1.7) |
| `show ip dhcp server statistics` | EXEC | عدادات رسائل DORA على الـ Server | [1.7](01-infrastructure-and-connectivity.md#topic-1.7) |
| `show running-config \| section dhcp` | EXEC | كل إعداد DHCP في مكان واحد | [1.7](01-infrastructure-and-connectivity.md#topic-1.7) |
| `show ip interface <if> \| include Helper` | EXEC | التحقق من عنوان الترحيل على الـ Interface الصحيحة | [1.7](01-infrastructure-and-connectivity.md#topic-1.7) |
| `show dhcp lease` | EXEC | على الـ Interface التي تعمل كـ DHCP Client: العنوان المؤجر والـ Server والـ Timers الخاصة بالتجديد | [1.7](01-infrastructure-and-connectivity.md#topic-1.7) |
| `release dhcp <if> / renew dhcp <if>` | EXEC | تحرير العنوان على الـ Interface التي تعمل كـ DHCP Client أو تجديده | [1.7](01-infrastructure-and-connectivity.md#topic-1.7) |
| `debug ip dhcp server packet` | EXEC | تتبع رسائل DHCP على الـ Server (في المختبر أو بحذر) | [1.7](01-infrastructure-and-connectivity.md#topic-1.7) |
| `debug ip dhcp server events` | EXEC | أحداث الـ Server مثل التعارض وانتهاء الإيجار | [1.7](01-infrastructure-and-connectivity.md#topic-1.7) |

---

<a id="a2-6"></a>

### A2.6 VLANs والـ Trunk والتوجيه بين VLANs وSVI

انظر: [2.1.a](02-switching-and-access.md#topic-2.1.a)، [2.1.b](02-switching-and-access.md#topic-2.1.b)، [2.1.d](02-switching-and-access.md#topic-2.1.d)، [2.2.a](02-switching-and-access.md#topic-2.2.a).

| الأمر | الوضع | الوظيفة | القسم |
|---|---|---|---|
| `vlan <id>` | Global | إنشاء VLAN ودخول وضعها | [2.1.b](02-switching-and-access.md#topic-2.1.b) |
| `name <name>` | VLAN | اسم الـ VLAN | [2.1.b](02-switching-and-access.md#topic-2.1.b) |
| `switchport mode access` | Interface | جعل الـ Port بوضع Access ثابت لا يتفاوض عبر DTP ليصبح Trunk؛ أضف switchport nonegotiate لإيقاف رسائل DTP صراحة | [2.2.a](02-switching-and-access.md#topic-2.2.a) |
| `switchport access vlan <id>` | Interface | تحديد الـ Data VLAN للـ Access Port | [2.2.a](02-switching-and-access.md#topic-2.2.a) |
| `switchport mode trunk` | Interface | جعل الـ Port بوضع Trunk ثابت | [2.1.b](02-switching-and-access.md#topic-2.1.b) |
| `switchport mode dynamic desirable` | Interface | يبادر الـ Port عبر DTP بطلب Trunk | [2.1.b](02-switching-and-access.md#topic-2.1.b) |
| `switchport mode dynamic auto` | Interface | ينتظر الـ Port طلب DTP؛ والطرفان بوضع auto يبقيان Access | [2.1.b](02-switching-and-access.md#topic-2.1.b) |
| `switchport nonegotiate` | Interface | إيقاف رسائل DTP على Trunk أو Access ثابت | [2.1.b](02-switching-and-access.md#topic-2.1.b) |
| `switchport trunk encapsulation dot1q` † | Interface | مطلوب فقط على المنصات القديمة التي تدعم ISL أيضاً | [2.1.b](02-switching-and-access.md#topic-2.1.b) |
| `switchport trunk native vlan <id>` | Interface | تحديد الـ Native VLAN؛ ويجب أن تتطابق على الطرفين | [2.1.b](02-switching-and-access.md#topic-2.1.b) |
| `switchport trunk allowed vlan <list>` | Interface | استبدال قائمة الـ VLANs المسموحة كاملةً | [2.1.b](02-switching-and-access.md#topic-2.1.b) |
| `switchport trunk allowed vlan add <list>` | Interface | إضافة VLANs إلى القائمة الحالية دون حذف ما فيها | [2.1.b](02-switching-and-access.md#topic-2.1.b) |
| `switchport trunk allowed vlan remove <list>` | Interface | حذف VLANs من القائمة | [2.1.b](02-switching-and-access.md#topic-2.1.b) |
| `switchport trunk allowed vlan except <list>` | Interface | السماح بكل شيء عدا القائمة | [2.1.b](02-switching-and-access.md#topic-2.1.b) |
| `vlan dot1q tag native` † | Global | إضافة Tag إلى الـ Native VLAN أيضاً على كل الـ Trunks (حماية من Double tagging) | [2.1.b](02-switching-and-access.md#topic-2.1.b) |
| `show vlan brief` | EXEC | الـ VLANs وأسماؤها وحالتها والـ Access Ports في كل منها (لا تظهر فيها الـ Trunk Ports) | [2.1.b](02-switching-and-access.md#topic-2.1.b) |
| `show interfaces trunk` | EXEC | الـ Trunks النشطة: الوضع والـ Encapsulation وNative VLAN والمسموح والنشط وما في Forwarding | [2.1.b](02-switching-and-access.md#topic-2.1.b) |
| `interface <if>.<sub>` | Global | إنشاء Interface فرعية على الـ Router (Router-on-a-stick) | [2.1.b](02-switching-and-access.md#topic-2.1.b) |
| `encapsulation dot1Q <vlan> [native]` | Subinterface | ربط الـ Interface الفرعية بـ VLAN، والكلمة native للـ Native VLAN | [2.1.b](02-switching-and-access.md#topic-2.1.b) |
| `interface vlan <id>` | Global | إنشاء SVI؛ تكون up/up فقط إذا وُجدت VLAN وPort نشط فيها | [2.1.d](02-switching-and-access.md#topic-2.1.d) |
| `show ip interface brief \| include Vlan` | EXEC | حالة SVIs وعناوينها | [2.1.d](02-switching-and-access.md#topic-2.1.d) |
| `show ip route connected` | EXEC | الشبكات المتصلة فقط؛ كل SVI up تضيف سطراً | [2.1.d](02-switching-and-access.md#topic-2.1.d) |
| `show running-config \| include ip routing` | EXEC | التأكد من تفعيل التوجيه في الـ Switch من الطبقة الثالثة | [2.1.a](02-switching-and-access.md#topic-2.1.a) |

---

<a id="a2-7"></a>

### A2.7 EtherChannel وLACP

انظر: [2.1.c](02-switching-and-access.md#topic-2.1.c).

| الأمر | الوضع | الوظيفة | القسم |
|---|---|---|---|
| `channel-group <n> mode active` | Interface | عضو في Port-channel بـ LACP يبادر بالتفاوض | [2.1.c](02-switching-and-access.md#topic-2.1.c) |
| `channel-group <n> mode passive` | Interface | عضو LACP ينتظر؛ passive مع passive لا تتشكل قناة | [2.1.c](02-switching-and-access.md#topic-2.1.c) |
| `channel-group <n> mode desirable / auto` | Interface | وضعا PAgP الخاص بـ Cisco | [2.1.c](02-switching-and-access.md#topic-2.1.c) |
| `channel-group <n> mode on` | Interface | قناة ثابتة دون تفاوض؛ يجب أن يكون الطرف الآخر on أيضاً | [2.1.c](02-switching-and-access.md#topic-2.1.c) |
| `interface port-channel <n>` | Global | الـ Interface المنطقية؛ إعدادات Trunk أو IP توضع هنا | [2.1.c](02-switching-and-access.md#topic-2.1.c) |
| `lacp rate fast` † | Interface | إرسال LACPDU كل ثانية بدل 30 لاكتشاف أسرع | [2.1.c](02-switching-and-access.md#topic-2.1.c) |
| `port-channel load-balance <method>` | Global | دالة توزيع التدفقات، مثل src-dst-ip | [2.1.c](02-switching-and-access.md#topic-2.1.c) |
| `show etherchannel summary` | EXEC | كل القنوات: SU/RU سليمة، P عضو مجمع، I مستقل، s معلق، D down | [2.1.c](02-switching-and-access.md#topic-2.1.c) |
| `show etherchannel <n> detail` | EXEC | تفاصيل قناة: الأعضاء وحالة LACP لكل Port | [2.1.c](02-switching-and-access.md#topic-2.1.c) |
| `show etherchannel load-balance` | EXEC | طريقة التوزيع الحالية | [2.1.c](02-switching-and-access.md#topic-2.1.c) |
| `show lacp neighbor` | EXEC | الـ LACP Neighbor لكل عضو ومعرفه وأعلامه | [2.1.c](02-switching-and-access.md#topic-2.1.c) |

---

<a id="a2-8"></a>

### A2.8 منافذ الأطراف: PoE والصوت والمضيفات الافتراضية والأجهزة المتخصصة وSPAN

انظر: [1.2](01-infrastructure-and-connectivity.md#topic-1.2)، [2.2.a](02-switching-and-access.md#topic-2.2.a)، [2.2.b](02-switching-and-access.md#topic-2.2.b)، [2.2.c](02-switching-and-access.md#topic-2.2.c)، [2.2.d](02-switching-and-access.md#topic-2.2.d)، [2.2.e](02-switching-and-access.md#topic-2.2.e)، [2.4](02-switching-and-access.md#topic-2.4).

| الأمر | الوضع | الوظيفة | القسم |
|---|---|---|---|
| `power inline auto` | Interface | تغذية PoE تلقائية بعد الاكتشاف والتصنيف (الافتراضي) | [2.2.a](02-switching-and-access.md#topic-2.2.a) |
| `power inline auto max <mW>` † | Interface | تحديد أقصى قدرة للـ Port، مثل max 15400 | [2.2.a](02-switching-and-access.md#topic-2.2.a) |
| `power inline static [max <mW>]` | Interface | حجز قدرة ثابتة من الميزانية مسبقاً للجهاز المهم | [2.2.a](02-switching-and-access.md#topic-2.2.a) |
| `power inline never` | Interface | تعطيل PoE على Port لا يحتاجه | [2.2.a](02-switching-and-access.md#topic-2.2.a) |
| `show power inline [<if>]` | EXEC | الميزانية الكلية والمستخدم والمتبقي، والحالة والقدرة والفئة لكل Port | [2.2.a](02-switching-and-access.md#topic-2.2.a) |
| `show power inline <if> detail` | EXEC | تفاصيل التفاوض على القدرة لـ Port واحد | [2.2.a](02-switching-and-access.md#topic-2.2.a) |
| `switchport voice vlan <id>` | Interface | الـ Voice VLAN التي يُعلمها الـ Switch للهاتف عبر CDP أو LLDP-MED | [2.2.c](02-switching-and-access.md#topic-2.2.c) |
| `switchport voice vlan dot1p / untagged / none` | Interface | خيارات بديلة لحركة الهاتف: أولوية بلا VLAN، أو Untagged، أو لا شيء | [2.2.c](02-switching-and-access.md#topic-2.2.c) |
| `mls qos trust device cisco-phone` † | Interface | الثقة بعلامات QoS فقط إذا اكتُشف هاتف Cisco (منصات قديمة) | [2.2.c](02-switching-and-access.md#topic-2.2.c) |
| `auto qos voip cisco-phone` † | Interface | إعداد QoS آلي لـ Port متصل بهاتف | [2.2.c](02-switching-and-access.md#topic-2.2.c) |
| `show interfaces <if> switchport \| include Mode\|VLAN` | EXEC | التحقق من الـ Data VLAN والـ Voice VLAN على الـ Port المتصل بالهاتف | [2.2.c](02-switching-and-access.md#topic-2.2.c) |
| `spanning-tree portfast edge trunk` † | Interface | تفعيل PortFast على Trunk نحو Host افتراضي أو Firewall (الصيغة الأحدث بكلمة edge) | [2.2.d](02-switching-and-access.md#topic-2.2.d) |
| `spanning-tree portfast trunk` | Interface | الصيغة الأقدم للأمر نفسه | [2.2.b](02-switching-and-access.md#topic-2.2.b) |
| `show mac address-table interface <if>` | EXEC | العناوين المتعلمة على Port (VMs خلف Host، هاتف وحاسوب) | [1.2](01-infrastructure-and-connectivity.md#topic-1.2) |
| `show mac address-table vlan <id>` | EXEC | العناوين في VLAN معينة | [2.4](02-switching-and-access.md#topic-2.4) |
| `show logging \| include MACFLAP` | EXEC | رسائل تنقل عنوان MAC بين اثنين من الـ Ports (Teaming خاطئ أو Loop أو آلة مستنسخة) | [2.2.d](02-switching-and-access.md#topic-2.2.d) |
| `monitor session <n> source interface <if> [both/rx/tx]` | Global | مصدر الـ Local SPAN Session | [2.2.e](02-switching-and-access.md#topic-2.2.e) |
| `monitor session <n> destination interface <if>` | Global | الـ Port الوجهة الموصول بجهاز التحليل (المستشعر)، وإليه تُنسخ الحركة | [2.2.e](02-switching-and-access.md#topic-2.2.e) |
| `show monitor session {<n> / all}` | EXEC | مصادر SPAN Sessions ووجهاتها | [2.2.e](02-switching-and-access.md#topic-2.2.e) |

---

<a id="a2-9"></a>

### A2.9 CDP وLLDP

انظر: [2.2.c](02-switching-and-access.md#topic-2.2.c)، [2.3](02-switching-and-access.md#topic-2.3).

| الأمر | الوضع | الوظيفة | القسم |
|---|---|---|---|
| `cdp run / no cdp run` | Global | تشغيل CDP أو إيقافه على الجهاز كله (مفعل افتراضياً) | [2.3](02-switching-and-access.md#topic-2.3) |
| `cdp enable / no cdp enable` | Interface | تشغيل CDP أو إيقافه على Port (مثل الـ Port نحو المزود) | [2.3](02-switching-and-access.md#topic-2.3) |
| `cdp timer <sec> / cdp holdtime <sec>` | Global | فترة الإرسال (60) ومدة الاحتفاظ (180) | [2.3](02-switching-and-access.md#topic-2.3) |
| `lldp run` | Global | تشغيل LLDP على الجهاز (معطل افتراضياً على كثير من أجهزة Cisco) | [2.3](02-switching-and-access.md#topic-2.3) |
| `lldp transmit / lldp receive` | Interface | التحكم في الإرسال والاستقبال كلٌّ على حدة على الـ Port | [2.3](02-switching-and-access.md#topic-2.3) |
| `lldp timer <sec> / lldp holdtime <sec>` | Global | فترة الإرسال (30) ومدة الاحتفاظ (120) | [2.3](02-switching-and-access.md#topic-2.3) |
| `show cdp neighbors` | EXEC | الـ Neighbors: الاسم والـ Port المحلي ومدة الاحتفاظ والقدرات والطراز والـ Port على الـ Neighbor | [2.3](02-switching-and-access.md#topic-2.3) |
| `show cdp neighbors [<if>] detail` | EXEC | إضافة عنوان IP للـ Neighbor وإصدار البرنامج وNative VLAN والاتجاه | [2.3](02-switching-and-access.md#topic-2.3) |
| `show cdp entry <name>` | EXEC | تفاصيل Neighbor واحد بالاسم | [2.3](02-switching-and-access.md#topic-2.3) |
| `show cdp interface [<if>]` | EXEC | هل CDP يعمل على الـ Port ومؤقتاته | [2.3](02-switching-and-access.md#topic-2.3) |
| `show cdp traffic` | EXEC | عدادات رسائل CDP | [2.3](02-switching-and-access.md#topic-2.3) |
| `show lldp neighbors [detail]` | EXEC | عرض الـ LLDP Neighbors؛ وعمود Port ID هو الـ Port على الـ Neighbor | [2.3](02-switching-and-access.md#topic-2.3) |
| `show lldp neighbors <if> detail` | EXEC | تفاصيل LLDP Neighbor على Port، مثل الـ Network Policy التي يعلنها LLDP-MED للهاتف | [2.2.c](02-switching-and-access.md#topic-2.2.c) |
| `show lldp interface [<if>] / show lldp traffic` | EXEC | حالة LLDP على الـ Port وعداداته | [2.3](02-switching-and-access.md#topic-2.3) |
| `clear cdp table / clear lldp table` | EXEC | مسح الـ Neighbor Tables لتُبنى من جديد بعد تعديل التوصيل | [2.3](02-switching-and-access.md#topic-2.3) |

---

<a id="a2-10"></a>

### A2.10 أدوات استكشاف الأعطال: show وping وtraceroute والتقاط الحزم

انظر: [2.4](02-switching-and-access.md#topic-2.4)، [3.1](03-ip-routing.md#topic-3.1).

| الأمر | الوضع | الوظيفة | القسم |
|---|---|---|---|
| `show version` | EXEC | الإصدار ومدة التشغيل وسبب آخر إعادة تشغيل وملف الإقلاع | [2.4](02-switching-and-access.md#topic-2.4) |
| `show running-config` | EXEC | الإعداد الجاري كاملاً | [2.4](02-switching-and-access.md#topic-2.4) |
| `show processes cpu sorted` | EXEC | العمليات الأعلى استهلاكاً للمعالج | [2.4](02-switching-and-access.md#topic-2.4) |
| `show processes memory sorted` | EXEC | العمليات الأعلى استهلاكاً للذاكرة | [2.4](02-switching-and-access.md#topic-2.4) |
| `show environment` | EXEC | الحرارة والمراوح ومزودات الطاقة | [2.4](02-switching-and-access.md#topic-2.4) |
| `show logging` | EXEC | إعدادات التسجيل ومحتوى ذاكرة السجل | [2.4](02-switching-and-access.md#topic-2.4) |
| `show ip protocols` | EXEC | الـ Routing Protocols العاملة ومعرف الـ Router والشبكات والـ Neighbors | [2.4](02-switching-and-access.md#topic-2.4) |
| `ping <ip>` | EXEC | اختبار الوصول؛ الرمز ! يعني النجاح، والنقطة . تعني Timeout، والحرف U يعني أن الوجهة غير قابلة للوصول، والحرف M يعني الحاجة إلى التجزئة | [2.4](02-switching-and-access.md#topic-2.4) |
| `ping <ip> source {<if> / vlan <id>} repeat <n>` | EXEC | أمر ping ممتد من عنوان مصدر محدد لاختبار طريق العودة أيضاً | [2.4](02-switching-and-access.md#topic-2.4) |
| `ping <ip> size <bytes> df-bit` | EXEC | اختبار الـ Path MTU بـ Packet كبيرة ممنوعة من التجزئة | [2.4](02-switching-and-access.md#topic-2.4) |
| `ping` | EXEC | دون معاملات يفتح الحوار التفاعلي لـ ping الممتد | [2.4](02-switching-and-access.md#topic-2.4) |
| `traceroute <ip> [source <if>] [numeric]` | EXEC | المسار Hop بـ Hop؛ * لا رد، !H و!N و!A رموز عدم الوصول | [2.4](02-switching-and-access.md#topic-2.4) |
| `show ip cef <ip>` | EXEC | الـ Next Hop والـ Interface الفعلية التي سيستخدمها الـ Forwarding | [3.1](03-ip-routing.md#topic-3.1) |
| `monitor capture <name> interface <if> both` † | EXEC | تعريف نقطة التقاط EPC على Interface | [2.4](02-switching-and-access.md#topic-2.4) |
| `monitor capture <name> match ipv4 any any` † | EXEC | مرشح الالتقاط (إلزامي قبل البدء) | [2.4](02-switching-and-access.md#topic-2.4) |
| `monitor capture <name> start / stop` † | EXEC | بدء الالتقاط وإيقافه | [2.4](02-switching-and-access.md#topic-2.4) |
| `show monitor capture <name> buffer brief` † | EXEC | ملخص الـ Packets الملتقطة: المصدر والوجهة والبروتوكول | [2.4](02-switching-and-access.md#topic-2.4) |
| `debug` | EXEC | عائلة أوامر التتبع الحي؛ استخدمها بحذر وأوقفها بـ undebug all | [2.4](02-switching-and-access.md#topic-2.4) |

---

<a id="a2-11"></a>

### A2.11 Rapid PVST+ وميزات الحماية

انظر: [2.5.a](02-switching-and-access.md#topic-2.5.a)، [2.5.b](02-switching-and-access.md#topic-2.5.b)، [2.5.c](02-switching-and-access.md#topic-2.5.c)، [2.5.d](02-switching-and-access.md#topic-2.5.d).

| الأمر | الوضع | الوظيفة | القسم |
|---|---|---|---|
| `spanning-tree mode rapid-pvst` | Global | تشغيل Rapid PVST+ | [2.5.a](02-switching-and-access.md#topic-2.5.a) |
| `spanning-tree vlan <id> root primary` | Global | ماكرو يضبط الأولوية ليصبح الـ Switch هو الـ Root (24576 أو أقل من أولوية الـ Root الحالي) | [2.5.a](02-switching-and-access.md#topic-2.5.a) |
| `spanning-tree vlan <id> root secondary` | Global | ماكرو يضبط الأولوية 28672 ليكون الـ Root الاحتياطي | [2.5.a](02-switching-and-access.md#topic-2.5.a) |
| `spanning-tree vlan <id> priority <0-61440>` | Global | أولوية صريحة بمضاعفات 4096 | [2.5.a](02-switching-and-access.md#topic-2.5.a) |
| `spanning-tree vlan <id> cost <value>` | Interface | تغيير الـ Cost على الـ Port للتأثير في اختيار الـ Root Port | [2.5.a](02-switching-and-access.md#topic-2.5.a) |
| `spanning-tree vlan <id> port-priority <0-240>` | Interface | أولوية الـ Port (بمضاعفات 16) لكسر التعادل عند الـ Neighbor | [2.5.a](02-switching-and-access.md#topic-2.5.a) |
| `spanning-tree pathcost method long` | Global | تكاليف 32 بت للـ Links السريعة | [2.5.a](02-switching-and-access.md#topic-2.5.a) |
| `spanning-tree link-type point-to-point` | Interface | اعتبار الـ Link نقطة إلى نقطة ليعمل Proposal/Agreement | [2.5.b](02-switching-and-access.md#topic-2.5.b) |
| `spanning-tree portfast [edge]` | Interface | تفعيل PortFast على Access Port طرفي | [2.5.c](02-switching-and-access.md#topic-2.5.c) |
| `spanning-tree portfast default` | Global | تفعيل PortFast على كل الـ Access Ports (غير Trunk) | [2.5.c](02-switching-and-access.md#topic-2.5.c) |
| `spanning-tree portfast edge default` † | Global | الصيغة الأحدث للأمر السابق | [2.5.c](02-switching-and-access.md#topic-2.5.c) |
| `spanning-tree portfast disable` | Interface | استثناء Port حين يكون PortFast مفعلاً افتراضياً على كل الـ Ports | [2.5.c](02-switching-and-access.md#topic-2.5.c) |
| `spanning-tree bpduguard enable` | Interface | تفعيل BPDU guard على Port واحد | [2.5.d](02-switching-and-access.md#topic-2.5.d) |
| `spanning-tree portfast bpduguard default` | Global | تفعيل BPDU guard على كل الـ Ports المفعّل عليها PortFast | [2.5.d](02-switching-and-access.md#topic-2.5.d) |
| `spanning-tree guard root` | Interface | تفعيل Root guard على الـ Ports النازلة من التوزيع | [2.5.d](02-switching-and-access.md#topic-2.5.d) |
| `spanning-tree guard loop` | Interface | تفعيل Loop guard على Port واحد | [2.5.d](02-switching-and-access.md#topic-2.5.d) |
| `spanning-tree loopguard default` | Global | تفعيل Loop guard على كل الـ Links نقطة إلى نقطة | [2.5.d](02-switching-and-access.md#topic-2.5.d) |
| `show spanning-tree vlan <id>` | EXEC | معرف الـ Root والـ Bridge والـ Timers، والدور والحالة والـ Cost والنوع لكل Port | [2.5.a](02-switching-and-access.md#topic-2.5.a) |
| `show spanning-tree root` | EXEC | الـ Root وتكلفته والـ Root Port لكل VLAN | [2.5.a](02-switching-and-access.md#topic-2.5.a) |
| `show spanning-tree bridge` | EXEC | معرف الـ Bridge المحلي لكل VLAN | [2.5.a](02-switching-and-access.md#topic-2.5.a) |
| `show spanning-tree summary` | EXEC | الوضع وحالة الميزات الافتراضية (PortFast وBPDU guard وLoop guard) | [2.5.b](02-switching-and-access.md#topic-2.5.b) |
| `show spanning-tree interface <if> detail` | EXEC | تفاصيل الـ Port، وتشمل الـ BPDUs المرسلة والمستقبلة ونوع الـ Link والحماية | [2.5.b](02-switching-and-access.md#topic-2.5.b) |
| `show spanning-tree interface <if> portfast` | EXEC | هل PortFast فعال على الـ Port لكل VLAN | [2.5.c](02-switching-and-access.md#topic-2.5.c) |
| `show spanning-tree detail \| include occurr\|from` | EXEC | عدد تغييرات الـ Topology ومن أي Port جاء آخرها | [2.5.b](02-switching-and-access.md#topic-2.5.b) |
| `show spanning-tree inconsistentports` | EXEC | الـ Ports الموقوفة بسبب Root guard أو Loop guard | [2.5.d](02-switching-and-access.md#topic-2.5.d) |

---

<a id="a2-12"></a>

### A2.12 جدول التوجيه والمسارات الثابتة

انظر: [3.1](03-ip-routing.md#topic-3.1)، [3.2.a](03-ip-routing.md#topic-3.2.a)، [3.2.b](03-ip-routing.md#topic-3.2.b)، [3.2.c](03-ip-routing.md#topic-3.2.c)، [3.2.d](03-ip-routing.md#topic-3.2.d)، [3.4](03-ip-routing.md#topic-3.4).

| الأمر | الوضع | الوظيفة | القسم |
|---|---|---|---|
| `show ip route` | EXEC | عرض الـ IPv4 Routing Table كاملاً مع الرموز وGateway of last resort | [3.1](03-ip-routing.md#topic-3.1) |
| `show ip route <ip>` | EXEC | أي مسار سيُستخدم لهذا العنوان (أطول تطابق) ومصدره وAD والـ Metric | [3.1](03-ip-routing.md#topic-3.1) |
| `show ip route <prefix> <mask> longer-prefixes` | EXEC | كل المسارات داخل Prefix معين | [3.1](03-ip-routing.md#topic-3.1) |
| `show ip route static` | EXEC | الـ Static Routes المثبتة في الجدول فقط | [3.2.a](03-ip-routing.md#topic-3.2.a) |
| `show ipv6 route [<prefix>]` | EXEC | عرض الـ IPv6 Routing Table أو مسار واحد | [3.1](03-ip-routing.md#topic-3.1) |
| `show ipv6 route static` | EXEC | الـ IPv6 Static Routes المثبتة | [3.2.b](03-ip-routing.md#topic-3.2.b) |
| `ip route 0.0.0.0 0.0.0.0 <next-hop>` | Global | إنشاء IPv4 Default Route نحو Next Hop | [3.2.a](03-ip-routing.md#topic-3.2.a) |
| `ip route 0.0.0.0 0.0.0.0 <if> [<next-hop>]` | Global | إنشاء Default Route عبر Interface (أو مسار محدد بالكامل) | [3.2.a](03-ip-routing.md#topic-3.2.a) |
| `ipv6 route ::/0 <next-hop>` | Global | إنشاء IPv6 Default Route | [3.2.a](03-ip-routing.md#topic-3.2.a) |
| `ipv6 route ::/0 <if> fe80::<x>` | Global | مسار IPv6 بـ Next Hop من نوع link-local يحتاج ذكر الـ Interface | [3.2.a](03-ip-routing.md#topic-3.2.a) |
| `ip route <net> <mask> <next-hop> [<AD>]` | Global | مسار شبكة ثابت؛ الـ Mask يجب أن يطابق عنوان الشبكة | [3.2.b](03-ip-routing.md#topic-3.2.b) |
| `ipv6 route <prefix>/<len> <next-hop> [<AD>]` | Global | مسار شبكة IPv6 ثابت | [3.2.b](03-ip-routing.md#topic-3.2.b) |
| `ip route <net> <mask> Null0` | Global | مسار إسقاط (للـ Summarization أو الحجب) | [3.2.b](03-ip-routing.md#topic-3.2.b) |
| `ip route <host> 255.255.255.255 <next-hop>` | Global | إنشاء Host Route بطول /32 | [3.2.c](03-ip-routing.md#topic-3.2.c) |
| `ipv6 route <host>/128 <next-hop>` | Global | إنشاء IPv6 Host Route بطول /128 | [3.2.c](03-ip-routing.md#topic-3.2.c) |
| `ip route <net> <mask> <next-hop> 130` | Global | إنشاء Floating Static Route بـ Administrative Distance أعلى من OSPF (110) | [3.2.d](03-ip-routing.md#topic-3.2.d) |
| `no ip route <...>` | Global | حذف Static Route بكتابة الأمر نفسه مسبوقاً بـ no | [3.2.a](03-ip-routing.md#topic-3.2.a) |
| `no ip unreachables` | Interface | منع إرسال ICMP Unreachable من الـ Interface (مثلاً على Null0) | [3.2.c](03-ip-routing.md#topic-3.2.c) |
| `show running-config \| include ip route` | EXEC | الـ Static Routes المكتوبة حتى لو لم تُثبت في الجدول | [3.2.a](03-ip-routing.md#topic-3.2.a) |
| `track <n> interface <if> line-protocol` | Global | كائن تتبع لحالة Interface، يُربط بـ FHRP أو Static Route | [3.4](03-ip-routing.md#topic-3.4) |
| `show track` | EXEC | حالة كائنات التتبع وما يرتبط بها | [3.4](03-ip-routing.md#topic-3.4) |

---

<a id="a2-13"></a>

### A2.13 OSPFv2 وOSPFv3 في منطقة واحدة

انظر: [3.2.a](03-ip-routing.md#topic-3.2.a)، [3.3.a](03-ip-routing.md#topic-3.3.a)، [3.3.b](03-ip-routing.md#topic-3.3.b)، [3.3.c](03-ip-routing.md#topic-3.3.c)، [3.3.d](03-ip-routing.md#topic-3.3.d).

| الأمر | الوضع | الوظيفة | القسم |
|---|---|---|---|
| `router ospf <pid>` | Global | تشغيل عملية OSPFv2 ودخول وضع الـ Router | [3.3.a](03-ip-routing.md#topic-3.3.a) |
| `router-id <a.b.c.d>` | Router | معرف الـ Router يدوياً؛ يحتاج clear ip ospf process ليعمل إن كانت العملية قائمة | [3.3.d](03-ip-routing.md#topic-3.3.d) |
| `network <ip> <wildcard> area <n>` | Router | تفعيل OSPF على الـ Interfaces المطابقة (الطريقة الكلاسيكية) | [3.3.a](03-ip-routing.md#topic-3.3.a) |
| `ip ospf <pid> area <n>` | Interface | تفعيل OSPFv2 على الـ Interface مباشرة | [3.3.a](03-ip-routing.md#topic-3.3.a) |
| `passive-interface <if>` | Router | إعلان الشبكة دون إرسال Hello على الـ Interface | [3.3.a](03-ip-routing.md#topic-3.3.a) |
| `passive-interface default` | Router | كل الـ Interfaces خاملة، ثم no passive-interface للـ Interfaces التي تحتاج Adjacency | [3.3.a](03-ip-routing.md#topic-3.3.a) |
| `default-information originate` | Router | إعلان الـ Default Route الموجود في الجدول إلى بقية OSPF | [3.2.a](03-ip-routing.md#topic-3.2.a) |
| `ip ospf network point-to-point` | Interface | نوع الشبكة نقطة إلى نقطة: لا DR/BDR ولا مؤقت Wait | [3.3.b](03-ip-routing.md#topic-3.3.b) |
| `ip ospf priority <0-255>` | Interface | أولوية انتخاب DR؛ 0 يمنع الترشح | [3.3.c](03-ip-routing.md#topic-3.3.c) |
| `ip ospf hello-interval <sec> / ip ospf dead-interval <sec>` | Interface | الـ OSPF Timers؛ يجب أن تطابق قيم الـ Neighbor | [3.3.a](03-ip-routing.md#topic-3.3.a) |
| `ipv6 router ospf <pid>` | Global | عملية OSPFv3 (وضع config-rtr) | [3.3.a](03-ip-routing.md#topic-3.3.a) |
| `ipv6 ospf <pid> area <n>` | Interface | تفعيل OSPFv3 على الـ Interface | [3.3.a](03-ip-routing.md#topic-3.3.a) |
| `ipv6 ospf network point-to-point` | Interface | نوع الشبكة لـ OSPFv3 | [3.3.b](03-ip-routing.md#topic-3.3.b) |
| `ipv6 ospf priority <0-255>` | Interface | أولوية DR في OSPFv3 | [3.3.c](03-ip-routing.md#topic-3.3.c) |
| `ipv6 ospf hello-interval <sec>` | Interface | مؤقت Hello في OSPFv3 | [3.3.a](03-ip-routing.md#topic-3.3.a) |
| `clear ip ospf process` | EXEC | إعادة تشغيل OSPFv2 (يُسقط الـ Adjacency لحظياً) لتطبيق RID جديد أو فرض انتخاب | [3.3.d](03-ip-routing.md#topic-3.3.d) |
| `clear ipv6 ospf process` | EXEC | الأمر نفسه لـ OSPFv3 | [3.3.d](03-ip-routing.md#topic-3.3.d) |
| `show ip ospf neighbor` | EXEC | الـ Neighbors: المعرف والأولوية والحالة (FULL/DR أو 2WAY/DROTHER أو FULL/ -) والعنوان والـ Interface | [3.3.a](03-ip-routing.md#topic-3.3.a) |
| `show ipv6 ospf neighbor` | EXEC | عرض الـ OSPFv3 Neighbors مع Interface ID | [3.3.a](03-ip-routing.md#topic-3.3.a) |
| `show ip ospf interface [<if>]` | EXEC | الـ Area ونوع الشبكة والـ Cost والحالة والـ Timers وDR/BDR | [3.3.b](03-ip-routing.md#topic-3.3.b) |
| `show ipv6 ospf interface <if>` | EXEC | تفاصيل OSPFv3 على الـ Interface بما فيها عنوان link-local | [3.3.a](03-ip-routing.md#topic-3.3.a) |
| `show ip ospf` | EXEC | معرف الـ Router ومعلومات العملية والـ Areas | [3.3.d](03-ip-routing.md#topic-3.3.d) |
| `show ipv6 ospf` | EXEC | معرف الـ Router لعملية OSPFv3 | [3.3.d](03-ip-routing.md#topic-3.3.d) |
| `show ip ospf database [router / network]` | EXEC | محتوى LSDB؛ والـ Network LSA يصدره DR فقط | [3.3.c](03-ip-routing.md#topic-3.3.c) |
| `show ipv6 protocols` | EXEC | الـ Routing Protocols العاملة في IPv6 ومعرف الـ Router | [3.3.d](03-ip-routing.md#topic-3.3.d) |
| `debug ip ospf hello / debug ip ospf adj` | EXEC | تتبع عدم تطابق Hello وتقدم الـ Adjacency (في المختبر) | [3.3.a](03-ip-routing.md#topic-3.3.a) |
| `debug ipv6 ospf hello` | EXEC | التتبع نفسه لـ OSPFv3 | [3.3.a](03-ip-routing.md#topic-3.3.a) |

---

<a id="a2-14"></a>

### A2.14 HSRP وVRRP

انظر: [3.4](03-ip-routing.md#topic-3.4).

| الأمر | الوضع | الوظيفة | القسم |
|---|---|---|---|
| `standby version 2` | Interface | تفعيل HSRPv2 (يدعم IPv6 وأرقام مجموعات حتى 4095) | [3.4](03-ip-routing.md#topic-3.4) |
| `standby <grp> ip <vip>` | Interface | العنوان الافتراضي لمجموعة HSRP | [3.4](03-ip-routing.md#topic-3.4) |
| `standby <grp> priority <0-255>` | Interface | أولوية HSRP (الافتراضي 100) | [3.4](03-ip-routing.md#topic-3.4) |
| `standby <grp> preempt` | Interface | السماح بالاستباق (معطل افتراضياً في HSRP) | [3.4](03-ip-routing.md#topic-3.4) |
| `standby <grp> track <obj> decrement <n>` | Interface | خفض الأولوية عند سقوط الكائن المتتبع | [3.4](03-ip-routing.md#topic-3.4) |
| `fhrp version vrrp v3` † | Global | تفعيل صيغة VRRPv3 على IOS XE | [3.4](03-ip-routing.md#topic-3.4) |
| `vrrp <grp> address-family ipv4` † | Interface | إنشاء مجموعة VRRPv3 ودخول وضعها | [3.4](03-ip-routing.md#topic-3.4) |
| `address <vip> primary` † | VRRP | العنوان الافتراضي لمجموعة VRRPv3 | [3.4](03-ip-routing.md#topic-3.4) |
| `priority <1-254>` † | VRRP | أولوية VRRP (الافتراضي 100) | [3.4](03-ip-routing.md#topic-3.4) |
| `show standby [brief]` | EXEC | حالة HSRP، وتشمل Active/Standby والأولوية والاستباق، وعنوانا IP وMAC الافتراضيان | [3.4](03-ip-routing.md#topic-3.4) |
| `show standby <if> <grp>` | EXEC | تفاصيل مجموعة واحدة بما فيها Priority X (configured Y) | [3.4](03-ip-routing.md#topic-3.4) |
| `show vrrp [brief]` | EXEC | حالة VRRP، وتشمل Master/Backup والأولوية والمالك والاستباق | [3.4](03-ip-routing.md#topic-3.4) |

---

<a id="a2-15"></a>

### A2.15 الحسابات المحلية وAAA وSSH

انظر: [4.1](04-services-and-security.md#topic-4.1)، [4.2](04-services-and-security.md#topic-4.2).

| الأمر | الوضع | الوظيفة | القسم |
|---|---|---|---|
| `username <name> privilege 15 algorithm-type scrypt secret CHANGE_ME_LAB_ONLY` † | Global | حساب محلي بتجزئة scrypt (النوع 9) | [4.1](04-services-and-security.md#topic-4.1) |
| `enable algorithm-type scrypt secret CHANGE_ME_LAB_ONLY` † | Global | كلمة مرور enable مجزأة بـ scrypt | [4.1](04-services-and-security.md#topic-4.1) |
| `service password-encryption` | Global | إخفاء كلمات المرور النصية بتشفير ضعيف (النوع 7)؛ ليس بديلاً عن secret | [4.1](04-services-and-security.md#topic-4.1) |
| `security passwords min-length <n>` | Global | أقل طول مقبول لكلمات المرور الجديدة | [4.1](04-services-and-security.md#topic-4.1) |
| `login block-for <sec> attempts <n> within <sec>` | Global | إيقاف الدخول مؤقتاً بعد محاولات فاشلة متكررة | [4.1](04-services-and-security.md#topic-4.1) |
| `line console 0 / line vty 0 15` | Global | دخول إعداد الـ Console أو خطوط الوصول عن بعد | [4.1](04-services-and-security.md#topic-4.1) |
| `login local` | Line | المصادقة بالحسابات المحلية (دون aaa new-model) | [4.1](04-services-and-security.md#topic-4.1) |
| `login authentication <list>` | Line | ربط الخط بقائمة طرق AAA مسماة | [4.1](04-services-and-security.md#topic-4.1) |
| `transport input ssh` | Line | قبول SSH فقط على خطوط VTY | [4.1](04-services-and-security.md#topic-4.1) |
| `exec-timeout <min> <sec>` | Line | مدة الخمول قبل قطع الـ Session | [4.1](04-services-and-security.md#topic-4.1) |
| `aaa new-model` | Global | تفعيل AAA؛ يغير سلوك تسجيل الدخول فوراً، فأنشئ حساباً محلياً قبله | [4.1](04-services-and-security.md#topic-4.1) |
| `tacacs server <name>` | Global | تعريف TACACS+ Server | [4.1](04-services-and-security.md#topic-4.1) |
| `radius server <name>` | Global | تعريف RADIUS Server | [4.1](04-services-and-security.md#topic-4.1) |
| `address ipv4 <ip> [auth-port 1812 acct-port 1813]` | Server | عنوان الـ Server (وأرقام الـ Ports الخاصة بـ RADIUS) | [4.1](04-services-and-security.md#topic-4.1) |
| `key CHANGE_ME_LAB_ONLY` | Server | المفتاح المشترك مع الـ Server (قيمة مخبرية) | [4.1](04-services-and-security.md#topic-4.1) |
| `aaa group server {tacacs+ / radius} <group>` | Global | مجموعة Servers تُستخدم في قوائم الطرق | [4.1](04-services-and-security.md#topic-4.1) |
| `server name <name>` | Server group | إضافة Server معرَّف مسبقاً إلى المجموعة | [4.1](04-services-and-security.md#topic-4.1) |
| `ip tacacs source-interface <if> / ip radius source-interface <if>` | Global | عنوان المصدر الثابت لطلبات AAA (غالباً Loopback0) | [4.1](04-services-and-security.md#topic-4.1) |
| `aaa authentication login default group <grp> local` | Global | المصادقة بالـ Server، والقاعدة المحلية احتياطاً عند تعذر الوصول | [4.1](04-services-and-security.md#topic-4.1) |
| `aaa authentication login <list> local` | Global | قائمة مسماة للـ Console بالقاعدة المحلية | [4.1](04-services-and-security.md#topic-4.1) |
| `aaa authorization exec default group <grp> local` | Global | تفويض الـ EXEC Session ومستوى الصلاحية من الـ Server | [4.1](04-services-and-security.md#topic-4.1) |
| `aaa authorization commands 15 default group <grp> local` | Global | تفويض كل أمر من مستوى 15 عبر TACACS+ | [4.1](04-services-and-security.md#topic-4.1) |
| `aaa accounting exec default start-stop group <grp>` | Global | تسجيل بدء الـ Sessions وانتهائها على الـ Server | [4.1](04-services-and-security.md#topic-4.1) |
| `show aaa servers` | EXEC | حالة الـ Servers والطلبات والقبول والرفض والمهلات | [4.1](04-services-and-security.md#topic-4.1) |
| `show users` | EXEC | الـ Sessions الحالية ومن أين | [4.1](04-services-and-security.md#topic-4.1) |
| `test aaa group <grp> <user> CHANGE_ME_LAB_ONLY legacy` † | EXEC | اختبار المصادقة مع الـ Server دون تسجيل دخول فعلي | [4.1](04-services-and-security.md#topic-4.1) |
| `debug aaa authentication / debug tacacs / debug radius` | EXEC | تتبع حوار AAA مع الـ Server (بحذر) | [4.1](04-services-and-security.md#topic-4.1) |
| `ip domain name <name>` | Global | اسم النطاق، مطلوب لتوليد مفتاح RSA | [4.2](04-services-and-security.md#topic-4.2) |
| `crypto key generate rsa modulus 2048` | Global | توليد زوج مفاتيح RSA لـ SSH Server | [4.2](04-services-and-security.md#topic-4.2) |
| `ip ssh version 2` | Global | فرض الإصدار 2 من SSH | [4.2](04-services-and-security.md#topic-4.2) |
| `show ip ssh` | EXEC | حالة الـ SSH Server وإصداره | [4.2](04-services-and-security.md#topic-4.2) |

---

<a id="a2-16"></a>

### A2.16 نقل الملفات الآمن SCP وSFTP

انظر: [4.2](04-services-and-security.md#topic-4.2).

| الأمر | الوضع | الوظيفة | القسم |
|---|---|---|---|
| `dir bootflash:` | EXEC | محتوى نظام الملفات والمساحة الحرة قبل نسخ صورة | [4.2](04-services-and-security.md#topic-4.2) |
| `show file systems` | EXEC | أنظمة الملفات المتاحة (bootflash: وnvram: وsystem:...) | [4.2](04-services-and-security.md#topic-4.2) |
| `copy running-config scp://<user>@<host>/<path>` | EXEC | أخذ Backup مشفر للإعداد الجاري إلى SSH Server | [4.2](04-services-and-security.md#topic-4.2) |
| `copy sftp://<user>@<host>/<path> bootflash:` | EXEC | جلب صورة نظام عبر SFTP | [4.2](04-services-and-security.md#topic-4.2) |
| `copy scp://<user>@<host>/<path> running-config` | EXEC | دمج ملف إعداد في الإعداد الجاري (دمج لا استبدال) | [4.2](04-services-and-security.md#topic-4.2) |
| `copy running-config startup-config` | EXEC | حفظ الإعداد ليبقى بعد إعادة التشغيل | [4.2](04-services-and-security.md#topic-4.2) |
| `verify /md5 bootflash:<file>` | EXEC | حساب بصمة الملف ومقارنتها بالبصمة المنشورة | [4.2](04-services-and-security.md#topic-4.2) |
| `ip scp server enable` | Global | جعل الجهاز SCP Server (يحتاج AAA وSSH وتفويض exec) | [4.2](04-services-and-security.md#topic-4.2) |
| `boot system bootflash:<file>` | Global | ملف الإقلاع في Bundle mode | [4.2](04-services-and-security.md#topic-4.2) |
| `install add file bootflash:<file> activate commit` † | EXEC | الترقية في Install mode بخطوة واحدة | [4.2](04-services-and-security.md#topic-4.2) |
| `configure replace <url>` † | EXEC | استبدال الإعداد الجاري كاملاً بملف (بخلاف copy الذي يدمج) | [4.2](04-services-and-security.md#topic-4.2) |
| `debug ip scp` | EXEC | تتبع SCP Sessions | [4.2](04-services-and-security.md#topic-4.2) |

---

<a id="a2-17"></a>

### A2.17 NAT وPAT

انظر: [4.3](04-services-and-security.md#topic-4.3).

| الأمر | الوضع | الوظيفة | القسم |
|---|---|---|---|
| `ip nat inside / ip nat outside` | Interface | تحديد الـ Interfaces الداخلية والخارجية؛ كلاهما مطلوب | [4.3](04-services-and-security.md#topic-4.3) |
| `ip nat inside source list <acl> interface <if> overload` | Global | تفعيل PAT على عنوان الـ Interface الخارجية | [4.3](04-services-and-security.md#topic-4.3) |
| `ip nat pool <name> <first> <last> {netmask <mask> / prefix-length <n>}` | Global | مجموعة عناوين عامة لـ NAT الديناميكي | [4.3](04-services-and-security.md#topic-4.3) |
| `ip nat inside source list <acl> pool <name> [overload]` | Global | تفعيل NAT ديناميكي (أو PAT) من مجموعة | [4.3](04-services-and-security.md#topic-4.3) |
| `ip nat inside source static <local> <global>` | Global | تفعيل NAT ثابت واحد لواحد لـ Server | [4.3](04-services-and-security.md#topic-4.3) |
| `ip nat inside source static tcp <local> <port> <global> <port>` | Global | إعادة توجيه Port (Port forwarding) | [4.3](04-services-and-security.md#topic-4.3) |
| `show ip nat translations` | EXEC | جدول الترجمة: Inside global وInside local وOutside local وOutside global | [4.3](04-services-and-security.md#topic-4.3) |
| `show ip nat statistics` | EXEC | الـ Interfaces الداخلية والخارجية وعدد الترجمات وHits/Misses | [4.3](04-services-and-security.md#topic-4.3) |
| `clear ip nat translation *` | EXEC | مسح الترجمات الديناميكية بعد تعديل الإعداد | [4.3](04-services-and-security.md#topic-4.3) |
| `show ip access-lists <name>` | EXEC | عدادات تطابق ACL التي تحدد من يُترجم | [4.3](04-services-and-security.md#topic-4.3) |

---

<a id="a2-18"></a>

### A2.18 DNS على الجهاز

انظر: [4.4](04-services-and-security.md#topic-4.4).

| الأمر | الوضع | الوظيفة | القسم |
|---|---|---|---|
| `ip domain lookup / no ip domain lookup` | Global | تفعيل ترجمة الأسماء على الجهاز أو تعطيلها | [4.4](04-services-and-security.md#topic-4.4) |
| `ip name-server <ip>` | Global | الـ DNS Server الذي يسأله الجهاز | [4.4](04-services-and-security.md#topic-4.4) |
| `ip host <name> <ip>` | Global | ربط اسم بعنوان محلياً دون DNS | [4.4](04-services-and-security.md#topic-4.4) |
| `show hosts` | EXEC | الـ Name Servers والأسماء المخزنة | [4.4](04-services-and-security.md#topic-4.4) |

---

<a id="a2-19"></a>

### A2.19 IPsec: أوامر التحقق

انظر: [4.5](04-services-and-security.md#topic-4.5).

| الأمر | الوضع | الوظيفة | القسم |
|---|---|---|---|
| `show crypto ikev2 sa` | EXEC | اقترانات IKEv2 (READY تعني نجاح المرحلة الأولى) والخوارزميات | [4.5](04-services-and-security.md#topic-4.5) |
| `show crypto isakmp sa` | EXEC | اقترانات IKEv1 (QM_IDLE حالة سليمة) | [4.5](04-services-and-security.md#topic-4.5) |
| `show crypto ipsec sa` | EXEC | عدادات encaps/decaps وSPI والتحويل والوضع (Tunnel/Transport) | [4.5](04-services-and-security.md#topic-4.5) |

---

<a id="a2-20"></a>

### A2.20 قوائم التحكم بالوصول IPv4

انظر: [2.4](02-switching-and-access.md#topic-2.4)، [4.6](04-services-and-security.md#topic-4.6).

| الأمر | الوضع | الوظيفة | القسم |
|---|---|---|---|
| `access-list <1-99> {permit / deny} <src> <wildcard>` | Global | إنشاء ACL قياسية مرقمة (المصدر فقط) | [4.6](04-services-and-security.md#topic-4.6) |
| `access-list <n> remark <text>` | Global | ملاحظة توضيحية في ACL مرقمة | [4.6](04-services-and-security.md#topic-4.6) |
| `ip access-list standard <name/number>` | Global | إنشاء ACL قياسية مسماة (أو مرقمة بصيغة المسماة) | [4.6](04-services-and-security.md#topic-4.6) |
| `ip access-list extended <name/number>` | Global | إنشاء ACL موسعة مسماة؛ تسمح بتعديل الأسطر بأرقام التسلسل | [4.6](04-services-and-security.md#topic-4.6) |
| `remark <text>` | ACL | ملاحظة داخل ACL مسماة | [4.6](04-services-and-security.md#topic-4.6) |
| `permit/deny <proto> <src> <wc> <dst> <wc> [eq/neq/lt/gt/range <port>] [log]` | ACL | مدخل موسع: البروتوكول (ip/tcp/udp/icmp) والمصدر والوجهة والـ Port | [4.6](04-services-and-security.md#topic-4.6) |
| `permit tcp any any established` | ACL | السماح بحركة TCP العائدة لـ Sessions بدأت من الداخل | [4.6](04-services-and-security.md#topic-4.6) |
| `host <ip> / any` | ACL | اختصارا wildcard 0.0.0.0 و255.255.255.255 | [4.6](04-services-and-security.md#topic-4.6) |
| `<seq> permit ...` | ACL | إدراج سطر برقم تسلسل محدد بين سطرين | [4.6](04-services-and-security.md#topic-4.6) |
| `no <seq>` | ACL | حذف سطر واحد من ACL مسماة | [4.6](04-services-and-security.md#topic-4.6) |
| `ip access-list resequence <name> 10 10` | Global | إعادة ترقيم الأسطر بفواصل 10 | [4.6](04-services-and-security.md#topic-4.6) |
| `ip access-group <acl> {in / out}` | Interface | تطبيق ACL على الـ Interface في اتجاه واحد (واحدة لكل اتجاه) | [4.6](04-services-and-security.md#topic-4.6) |
| `access-class <acl> in` | Line | تقييد من يدخل إلى خطوط VTY | [4.6](04-services-and-security.md#topic-4.6) |
| `show ip access-lists [<name>]` | EXEC | الأسطر وأرقامها وعدادات التطابق | [4.6](04-services-and-security.md#topic-4.6) |
| `show access-lists` | EXEC | كل أنواع ACL | [2.4](02-switching-and-access.md#topic-2.4) |
| `show ip interface <if> \| include access list` | EXEC | أي ACL مطبقة على الـ Interface وفي أي اتجاه | [4.6](04-services-and-security.md#topic-4.6) |
| `clear ip access-list counters [<name>]` | EXEC | تصفير العدادات قبل الاختبار | [4.6](04-services-and-security.md#topic-4.6) |

---

<a id="a2-21"></a>

### A2.21 DHCP Snooping

انظر: [4.7.a](04-services-and-security.md#topic-4.7.a).

| الأمر | الوضع | الوظيفة | القسم |
|---|---|---|---|
| `ip dhcp snooping` | Global | تفعيل الميزة عاماً | [4.7.a](04-services-and-security.md#topic-4.7.a) |
| `ip dhcp snooping vlan <list>` | Global | تفعيلها على VLANs محددة؛ بدونه لا تعمل | [4.7.a](04-services-and-security.md#topic-4.7.a) |
| `ip dhcp snooping trust` | Interface | جعل الـ Port موثوقاً نحو الـ Server أو الـ Uplink | [4.7.a](04-services-and-security.md#topic-4.7.a) |
| `ip dhcp snooping limit rate <pps>` | Interface | حد رسائل DHCP في الثانية على Port غير موثوق | [4.7.a](04-services-and-security.md#topic-4.7.a) |
| `no ip dhcp snooping information option` | Global | إيقاف إضافة Option 82 حين يرفضها الـ Router | [4.7.a](04-services-and-security.md#topic-4.7.a) |
| `ip dhcp snooping information option allow-untrusted` † | Global | على الـ Switch في طبقة التجميع: قبول رسائل تحمل Option 82 من Ports غير موثوقة | [4.7.a](04-services-and-security.md#topic-4.7.a) |
| `ip dhcp snooping database <url>` † | Global | حفظ جدول الربط في ملف ليبقى بعد إعادة التشغيل | [4.7.a](04-services-and-security.md#topic-4.7.a) |
| `show ip dhcp snooping` | EXEC | الـ VLANs المفعلة وحالة Option 82 والـ Ports الموثوقة وحدودها | [4.7.a](04-services-and-security.md#topic-4.7.a) |
| `show ip dhcp snooping binding` | EXEC | جدول الربط: MAC وIP والإيجار وVLAN والـ Port | [4.7.a](04-services-and-security.md#topic-4.7.a) |
| `show ip dhcp snooping statistics` | EXEC | عدادات الرسائل المسقطة وأسبابها | [4.7.a](04-services-and-security.md#topic-4.7.a) |

---

<a id="a2-22"></a>

### A2.22 Dynamic ARP Inspection

انظر: [4.7.b](04-services-and-security.md#topic-4.7.b).

| الأمر | الوضع | الوظيفة | القسم |
|---|---|---|---|
| `ip arp inspection vlan <list>` | Global | تفعيل DAI على VLANs | [4.7.b](04-services-and-security.md#topic-4.7.b) |
| `ip arp inspection trust` | Interface | جعل الـ Port موثوقاً فلا تُفحص رسائله | [4.7.b](04-services-and-security.md#topic-4.7.b) |
| `ip arp inspection limit rate <pps>` | Interface | حد رسائل ARP (الافتراضي 15 pps على غير الموثوق) | [4.7.b](04-services-and-security.md#topic-4.7.b) |
| `ip arp inspection validate src-mac dst-mac ip` | Global | فحوص إضافية لتطابق MAC والعناوين غير الصالحة | [4.7.b](04-services-and-security.md#topic-4.7.b) |
| `arp access-list <name>` | Global | إنشاء ARP ACL لأجهزة ذات عناوين ثابتة | [4.7.b](04-services-and-security.md#topic-4.7.b) |
| `permit ip host <ip> mac host <mac>` | ARP ACL | السماح بزوج IP/MAC محدد | [4.7.b](04-services-and-security.md#topic-4.7.b) |
| `ip arp inspection filter <acl> vlan <id>` | Global | ربط ARP ACL بـ VLAN | [4.7.b](04-services-and-security.md#topic-4.7.b) |
| `show ip arp inspection vlan <id>` | EXEC | حالة DAI والفحوص وACL المرتبطة | [4.7.b](04-services-and-security.md#topic-4.7.b) |
| `show ip arp inspection interfaces [<if>]` | EXEC | الثقة وحد المعدل لكل Port | [4.7.b](04-services-and-security.md#topic-4.7.b) |
| `show ip arp inspection statistics vlan <id>` | EXEC | عدد الرسائل الممررة والمسقطة (DHCP Drops وACL Drops) | [4.7.b](04-services-and-security.md#topic-4.7.b) |
| `show ip arp inspection log` | EXEC | آخر الرسائل المرفوضة | [4.7.b](04-services-and-security.md#topic-4.7.b) |

---

<a id="a2-23"></a>

### A2.23 Storm control

انظر: [4.7.c](04-services-and-security.md#topic-4.7.c).

| الأمر | الوضع | الوظيفة | القسم |
|---|---|---|---|
| `storm-control broadcast level <rising%> [<falling%>]` | Interface | حد الـ Broadcast كنسبة من الـ Bandwidth | [4.7.c](04-services-and-security.md#topic-4.7.c) |
| `storm-control multicast level <rising%> [<falling%>]` | Interface | حد حركة Multicast | [4.7.c](04-services-and-security.md#topic-4.7.c) |
| `storm-control unicast level <rising%> [<falling%>]` | Interface | حد Unicast (المجهول على بعض المنصات) | [4.7.c](04-services-and-security.md#topic-4.7.c) |
| `storm-control broadcast level bps <rise> [<fall>]` † | Interface | الحد بالبت في الثانية، مثل 10m 5m | [4.7.c](04-services-and-security.md#topic-4.7.c) |
| `storm-control broadcast level pps <rise> [<fall>]` † | Interface | الحد بالـ Packets في الثانية، مثل 2k 1k | [4.7.c](04-services-and-security.md#topic-4.7.c) |
| `storm-control action {trap / shutdown}` | Interface | عند التجاوز: Trap وسجل، أو تعطيل الـ Port؛ دون الأمر يكون الإسقاط فقط | [4.7.c](04-services-and-security.md#topic-4.7.c) |
| `show storm-control [<if>] [broadcast]` | EXEC | الحالة (Forwarding/Blocking) والحدود والمستوى الحالي | [4.7.c](04-services-and-security.md#topic-4.7.c) |

---

<a id="a2-24"></a>

### A2.24 RA Guard

انظر: [4.7.d](04-services-and-security.md#topic-4.7.d).

| الأمر | الوضع | الوظيفة | القسم |
|---|---|---|---|
| `ipv6 nd raguard policy <name>` † | Global | إنشاء RA Guard Policy | [4.7.d](04-services-and-security.md#topic-4.7.d) |
| `device-role {host / router}` † | RA guard policy | القيمة host تسقط رسائل RA الواردة، والقيمة router تسمح بها | [4.7.d](04-services-and-security.md#topic-4.7.d) |
| `ipv6 nd raguard attach-policy <name>` † | Interface | ربط الـ Policy بالـ Port | [4.7.d](04-services-and-security.md#topic-4.7.d) |
| `show ipv6 nd raguard policy <name>` † | EXEC | إعداد الـ Policy والـ Ports المرتبطة بها | [4.7.d](04-services-and-security.md#topic-4.7.d) |
| `ipv6 nd ra suppress [all]` | Interface | على الـ Router: منع إرسال RA من الـ Interface | [4.7.d](04-services-and-security.md#topic-4.7.d) |

---

<a id="a2-25"></a>

### A2.25 Port Security

انظر: [4.7.e](04-services-and-security.md#topic-4.7.e).

| الأمر | الوضع | الوظيفة | القسم |
|---|---|---|---|
| `switchport port-security` | Interface | تفعيل Port Security (الـ Port يجب أن يكون access أو trunk ثابتاً) | [4.7.e](04-services-and-security.md#topic-4.7.e) |
| `switchport port-security maximum <n> [vlan {access / voice}]` | Interface | أقصى عدد عناوين، كلياً أو لكل VLAN | [4.7.e](04-services-and-security.md#topic-4.7.e) |
| `switchport port-security mac-address <mac>` | Interface | عنوان آمن ثابت | [4.7.e](04-services-and-security.md#topic-4.7.e) |
| `switchport port-security mac-address sticky` | Interface | تعلم العناوين وكتابتها في running-config | [4.7.e](04-services-and-security.md#topic-4.7.e) |
| `switchport port-security violation {protect / restrict / shutdown}` | Interface | إجراء المخالفة؛ shutdown هو الافتراضي | [4.7.e](04-services-and-security.md#topic-4.7.e) |
| `switchport port-security aging time <min>` | Interface | مدة بقاء العنوان الآمن | [4.7.e](04-services-and-security.md#topic-4.7.e) |
| `switchport port-security aging type {absolute / inactivity}` | Interface | نوع التقادم | [4.7.e](04-services-and-security.md#topic-4.7.e) |
| `show port-security` | EXEC | ملخص الـ Ports: الحد والحالي والمخالفات والإجراء | [4.7.e](04-services-and-security.md#topic-4.7.e) |
| `show port-security interface <if>` | EXEC | حالة الـ Port (Secure-up/Secure-shutdown) وآخر عنوان مخالف | [4.7.e](04-services-and-security.md#topic-4.7.e) |
| `show port-security address` | EXEC | كل العناوين الآمنة ونوعها | [4.7.e](04-services-and-security.md#topic-4.7.e) |
| `clear port-security {sticky / dynamic} interface <if>` | EXEC | مسح العناوين المتعلمة عند تبديل جهاز | [4.7.e](04-services-and-security.md#topic-4.7.e) |

---

<a id="a2-26"></a>

### A2.26 err-disabled والاستعادة

انظر: [2.5.d](02-switching-and-access.md#topic-2.5.d).

| الأمر | الوضع | الوظيفة | القسم |
|---|---|---|---|
| `errdisable recovery cause <cause>` | Global | استعادة تلقائية لسبب محدد (bpduguard وpsecure-violation وdhcp-rate-limit وarp-inspection وstorm-control) | [2.5.d](02-switching-and-access.md#topic-2.5.d) |
| `errdisable recovery interval <sec>` | Global | مدة الانتظار قبل الاستعادة (الافتراضي 300) | [2.5.d](02-switching-and-access.md#topic-2.5.d) |
| `show errdisable recovery` | EXEC | الأسباب المفعلة والـ Timer والـ Ports المنتظرة | [2.5.d](02-switching-and-access.md#topic-2.5.d) |

---

<a id="a2-27"></a>

### A2.27 SNMP

انظر: [5.4](05-ai-operations-management.md#topic-5.4).

| الأمر | الوضع | الوظيفة | القسم |
|---|---|---|---|
| `snmp-server view <name> iso included` | Global | عرض MIB يحدد ما يُرى من الشجرة | [5.4](05-ai-operations-management.md#topic-5.4) |
| `snmp-server group <grp> v3 priv read <view>` | Global | مجموعة SNMPv3 بمستوى authPriv وصلاحية قراءة | [5.4](05-ai-operations-management.md#topic-5.4) |
| `snmp-server user <user> <grp> v3 auth sha CHANGE_ME_LAB_ONLY priv aes 128 CHANGE_ME_LAB_ONLY` | Global | مستخدم SNMPv3 بمصادقة SHA وتشفير AES (قيم مخبرية) | [5.4](05-ai-operations-management.md#topic-5.4) |
| `snmp-server host <ip> version 3 priv <user>` | Global | وجهة الـ Traps بأمان v3 | [5.4](05-ai-operations-management.md#topic-5.4) |
| `snmp-server enable traps [snmp linkdown linkup]` | Global | أنواع التنبيهات التي يرسلها الجهاز | [5.4](05-ai-operations-management.md#topic-5.4) |
| `snmp-server location <text> / snmp-server contact <text>` | Global | معلومات الموقع والمسؤول في MIB | [5.4](05-ai-operations-management.md#topic-5.4) |
| `show snmp user` | EXEC | مستخدمو v3 وبروتوكولا المصادقة والخصوصية | [5.4](05-ai-operations-management.md#topic-5.4) |
| `show snmp group` | EXEC | المجموعات ومستوى الأمان والعروض | [5.4](05-ai-operations-management.md#topic-5.4) |
| `show snmp host` | EXEC | وجهات التنبيهات | [5.4](05-ai-operations-management.md#topic-5.4) |
| `show snmp` | EXEC | عدادات الـ SNMP Packets الواردة والصادرة والأخطاء | [5.4](05-ai-operations-management.md#topic-5.4) |
| `show running-config \| include traps` | EXEC | التحقق من التنبيهات المفعلة | [5.4](05-ai-operations-management.md#topic-5.4) |

---

<a id="a2-28"></a>

### A2.28 Syslog والوقت

انظر: [5.6](05-ai-operations-management.md#topic-5.6).

| الأمر | الوضع | الوظيفة | القسم |
|---|---|---|---|
| `service timestamps log datetime msec [localtime show-timezone]` | Global | ختم كل رسالة بالتاريخ والوقت بالمللي ثانية | [5.6](05-ai-operations-management.md#topic-5.6) |
| `service sequence-numbers` | Global | ترقيم الرسائل لكشف الفاقد | [5.6](05-ai-operations-management.md#topic-5.6) |
| `logging buffered <size> <level>` | Global | حجم ذاكرة السجل ومستواها | [5.6](05-ai-operations-management.md#topic-5.6) |
| `logging console <level>` | Global | أقصى مستوى يُعرض على الـ Console | [5.6](05-ai-operations-management.md#topic-5.6) |
| `logging monitor <level>` | Global | مستوى الرسائل المعروضة في الـ VTY Sessions | [5.6](05-ai-operations-management.md#topic-5.6) |
| `terminal monitor` | EXEC | عرض السجلات في الـ SSH Session الحالية | [5.6](05-ai-operations-management.md#topic-5.6) |
| `logging host <ip>` | Global | الـ Syslog Server الخارجي (UDP 514) | [5.6](05-ai-operations-management.md#topic-5.6) |
| `logging trap <level>` | Global | أقصى مستوى يُرسل إلى الـ Server؛ يرسل المستوى وكل ما هو أخطر | [5.6](05-ai-operations-management.md#topic-5.6) |
| `logging facility <local0-local7>` | Global | المنشأة التي تُوسم بها الرسائل للـ Server (الافتراضي local7) | [5.6](05-ai-operations-management.md#topic-5.6) |
| `logging source-interface <if>` | Global | عنوان المصدر الثابت لرسائل Syslog | [5.6](05-ai-operations-management.md#topic-5.6) |
| `show clock detail` | EXEC | الوقت ومصدره (NTP أو يدوي) | [5.6](05-ai-operations-management.md#topic-5.6) |
| `show ntp status` | EXEC | هل الساعة متزامنة ومع أي مصدر | [5.6](05-ai-operations-management.md#topic-5.6) |

---

<a id="a2-29"></a>

### A2.29 Ansible وGit والبنية التحتية ككود

> هذه الأوامر تُكتب في Shell على العقدة المتحكمة (Linux أو macOS)، لا على الجهاز.

انظر: [5.3](05-ai-operations-management.md#topic-5.3)، [5.5](05-ai-operations-management.md#topic-5.5).

| الأمر | الوضع | الوظيفة | القسم |
|---|---|---|---|
| `ansible-galaxy collection install cisco.ios` | Shell | تثبيت مجموعة Cisco IOS التي تضم ios_command وios_config وios_facts | [5.5](05-ai-operations-management.md#topic-5.5) |
| `ansible-inventory -i inventory.yml --graph` | Shell | عرض المجموعات والأجهزة كما فهمها Ansible من الـ Inventory | [5.5](05-ai-operations-management.md#topic-5.5) |
| `ansible routers -i inventory.yml -m cisco.ios.ios_command -a "commands='show clock'" --ask-pass` | Shell | أمر Ad-hoc: تنفيذ أمر show واحد على مجموعة دون Playbook | [5.5](05-ai-operations-management.md#topic-5.5) |
| `ansible-playbook -i inventory.yml <playbook>.yml` | Shell | تشغيل Playbook على الأجهزة في الـ Inventory | [5.5](05-ai-operations-management.md#topic-5.5) |
| `ansible-playbook ... --ask-pass` | Shell | طلب كلمة مرور SSH تفاعلياً بدل تخزينها | [5.5](05-ai-operations-management.md#topic-5.5) |
| `ansible-playbook ... --check --diff` | Shell | معاينة ما سيتغير دون تطبيقه، مع إظهار الفروق | [5.5](05-ai-operations-management.md#topic-5.5) |
| `ansible-playbook ... --limit <host/group>` | Shell | قصر التشغيل على جهاز أو مجموعة | [5.5](05-ai-operations-management.md#topic-5.5) |
| `ansible-playbook ... -v / -vvv / -vvvv` | Shell | زيادة التفاصيل لتشخيص UNREACHABLE أو أخطاء التحليل | [5.5](05-ai-operations-management.md#topic-5.5) |
| `cisco.ios.ios_command (commands:)` | Playbook | وحدة تنفذ أوامر show وتعيد المخرجات (لا تغير الإعداد) | [5.5](05-ai-operations-management.md#topic-5.5) |
| `cisco.ios.ios_config (lines: / parents:)` | Playbook | وحدة تضيف أسطر إعداد بشكل متكرر الأثر، مع parents للأوامر داخل Interface | [5.5](05-ai-operations-management.md#topic-5.5) |
| `cisco.ios.ios_facts` | Playbook | وحدة تجمع حقائق الجهاز (الإصدار والـ Interfaces...) | [5.5](05-ai-operations-management.md#topic-5.5) |
| `register: <var> / ansible.builtin.debug (var:)` | Playbook | حفظ نتيجة المهمة في متغير ثم عرضها (stdout_lines) | [5.5](05-ai-operations-management.md#topic-5.5) |
| `ssh <user>@<host>` | Shell | اختبار الوصول اليدوي عبر SSH قبل لوم Ansible | [5.5](05-ai-operations-management.md#topic-5.5) |
| `git diff main -- <file>` | Shell | مراجعة التغيير في ملف المصدر الموثوق قبل الدمج | [5.3](05-ai-operations-management.md#topic-5.3) |
| `git revert <commit>` | Shell | التراجع عن تغيير بإنشاء تغيير معاكس يمر بالخط نفسه | [5.3](05-ai-operations-management.md#topic-5.3) |
| `terraform plan / terraform apply` † | Shell | معاينة الخطة ثم تطبيقها في أداة IaC تصريحية | [5.3](05-ai-operations-management.md#topic-5.3) |

---

<a id="a2-30"></a>

### A2.30 أوامر Windows (cmd أو PowerShell)

انظر: [1.3](01-infrastructure-and-connectivity.md#topic-1.3)، [1.6](01-infrastructure-and-connectivity.md#topic-1.6)، [3.2.b](03-ip-routing.md#topic-3.2.b)، [4.4](04-services-and-security.md#topic-4.4)، [4.7.d](04-services-and-security.md#topic-4.7.d).

| الأمر | الوضع | الوظيفة | القسم |
|---|---|---|---|
| `ipconfig` | cmd | العنوان والـ Mask والـ Gateway باختصار | [1.3](01-infrastructure-and-connectivity.md#topic-1.3) |
| `ipconfig /all` | cmd | كل التفاصيل: MAC وDHCP وDHCP Server ومدة الإيجار وDNS | [1.6](01-infrastructure-and-connectivity.md#topic-1.6) |
| `ipconfig /release / ipconfig /renew` | cmd | تحرير عنوان DHCP وطلب عنوان جديد | [1.6](01-infrastructure-and-connectivity.md#topic-1.6) |
| `ipconfig /displaydns / ipconfig /flushdns` | cmd | عرض الـ DNS Cache أو مسحها | [4.4](04-services-and-security.md#topic-4.4) |
| `Get-NetIPConfiguration` | PowerShell | إعداد IP لكل Interface بصيغة PowerShell | [1.6](01-infrastructure-and-connectivity.md#topic-1.6) |
| `netsh wlan show interfaces` | cmd | حالة Wi-Fi، وتشمل SSID والمصادقة والتشفير والنطاق والقناة والإشارة | [1.6](01-infrastructure-and-connectivity.md#topic-1.6) |
| `netsh wlan show profiles` | cmd | ملفات الشبكات اللاسلكية المحفوظة | [1.6](01-infrastructure-and-connectivity.md#topic-1.6) |
| `netsh wlan delete profile name="<SSID>"` | cmd | حذف ملف محفوظ بإعدادات أمان قديمة ثم الاتصال من جديد | [1.6](01-infrastructure-and-connectivity.md#topic-1.6) |
| `arp -a` | cmd | جدول ARP على الـ Host | [1.6](01-infrastructure-and-connectivity.md#topic-1.6) |
| `route print [-6]` | cmd | الـ Routing Table في الـ Host (IPv4 أو IPv6) | [1.6](01-infrastructure-and-connectivity.md#topic-1.6) |
| `netsh interface ipv6 show route` | cmd | مسارات IPv6 ومصدرها (مثل RA) | [4.7.d](04-services-and-security.md#topic-4.7.d) |
| `ping <ip>` | cmd | اختبار الوصول (أربع Packets افتراضياً) | [1.6](01-infrastructure-and-connectivity.md#topic-1.6) |
| `tracert [-d] <ip>` | cmd | تتبع المسار؛ -d يمنع ترجمة الأسماء فيسرع | [3.2.b](03-ip-routing.md#topic-3.2.b) |
| `pathping <ip>` | cmd | تتبع المسار مع إحصاءات الفقد لكل Hop | [1.6](01-infrastructure-and-connectivity.md#topic-1.6) |
| `nslookup <name> [<server>]` | cmd | سؤال DNS؛ يمكن تحديد الـ Server | [1.6](01-infrastructure-and-connectivity.md#topic-1.6) |
| `Resolve-DnsName <name> [-Type MX]` | PowerShell | سؤال DNS بنوع سجل محدد | [4.4](04-services-and-security.md#topic-4.4) |
| `Test-NetConnection <host> -Port 443` | PowerShell | اختبار الوصول إلى TCP Port في تطبيق | [1.6](01-infrastructure-and-connectivity.md#topic-1.6) |

---

<a id="a2-31"></a>

### A2.31 أوامر macOS

انظر: [1.6](01-infrastructure-and-connectivity.md#topic-1.6).

| الأمر | الوضع | الوظيفة | القسم |
|---|---|---|---|
| `ifconfig en0` | Terminal | عناوين الـ Interface وحالتها | [1.6](01-infrastructure-and-connectivity.md#topic-1.6) |
| `networksetup -getinfo "Wi-Fi"` | Terminal | العنوان والـ Mask والـ Gateway لخدمة شبكة باسمها | [1.6](01-infrastructure-and-connectivity.md#topic-1.6) |
| `scutil --dns` | Terminal | الـ DNS Servers الفعلية المستخدمة | [1.6](01-infrastructure-and-connectivity.md#topic-1.6) |
| `sudo ipconfig set en0 DHCP` | Terminal | إعادة طلب DHCP على الـ Interface | [1.6](01-infrastructure-and-connectivity.md#topic-1.6) |
| `sudo wdutil info` † | Terminal | تفاصيل Wi-Fi (SSID والأمان والقناة وRSSI والضجيج) في الإصدارات الحديثة؛ أداة airport القديمة أُزيلت | [1.6](01-infrastructure-and-connectivity.md#topic-1.6) |
| `netstat -rn` | Terminal | الـ Routing Table | [1.6](01-infrastructure-and-connectivity.md#topic-1.6) |
| `ping -c <n> <ip>` | Terminal | أمر ping بعدد محدد من الـ Packets | [1.6](01-infrastructure-and-connectivity.md#topic-1.6) |
| `traceroute <ip>` | Terminal | تتبع المسار (UDP افتراضياً) | [1.6](01-infrastructure-and-connectivity.md#topic-1.6) |
| `arp -a` | Terminal | جدول ARP | [1.6](01-infrastructure-and-connectivity.md#topic-1.6) |

---

<a id="a2-32"></a>

### A2.32 أوامر Linux

انظر: [1.2](01-infrastructure-and-connectivity.md#topic-1.2)، [1.4](01-infrastructure-and-connectivity.md#topic-1.4)، [1.6](01-infrastructure-and-connectivity.md#topic-1.6)، [3.2.c](03-ip-routing.md#topic-3.2.c)، [4.2](04-services-and-security.md#topic-4.2)، [4.4](04-services-and-security.md#topic-4.4)، [4.7.d](04-services-and-security.md#topic-4.7.d).

| الأمر | الوضع | الوظيفة | القسم |
|---|---|---|---|
| `ip address (ip addr)` | Shell | عناوين كل Interface وحالتها | [1.6](01-infrastructure-and-connectivity.md#topic-1.6) |
| `ip -6 addr` | Shell | عناوين IPv6 فقط | [1.4](01-infrastructure-and-connectivity.md#topic-1.4) |
| `ip route` | Shell | الـ Routing Table والـ Default Gateway | [1.6](01-infrastructure-and-connectivity.md#topic-1.6) |
| `ip -6 route [show default]` | Shell | مسارات IPv6؛ «proto ra» تعني أنها جاءت من RA | [4.7.d](04-services-and-security.md#topic-4.7.d) |
| `ip neigh` | Shell | الـ Neighbor Table (ARP وND) | [1.6](01-infrastructure-and-connectivity.md#topic-1.6) |
| `resolvectl status / resolvectl query <name>` | Shell | الـ DNS Servers لكل Interface، وسؤال اسم عبر systemd-resolved | [1.6](01-infrastructure-and-connectivity.md#topic-1.6) |
| `nmcli device wifi list` | Shell | الشبكات اللاسلكية المرئية مع القناة والإشارة والأمان | [1.6](01-infrastructure-and-connectivity.md#topic-1.6) |
| `nmcli connection show <name>` | Shell | إعدادات اتصال محفوظ، مثل 802-11-wireless-security.key-mgmt | [1.6](01-infrastructure-and-connectivity.md#topic-1.6) |
| `nmcli connection modify <name> wifi-sec.key-mgmt sae` | Shell | تحويل الاتصال إلى WPA3-Personal | [1.6](01-infrastructure-and-connectivity.md#topic-1.6) |
| `nmcli connection up / down / delete <name>` | Shell | تشغيل الاتصال أو إيقافه أو حذفه | [1.6](01-infrastructure-and-connectivity.md#topic-1.6) |
| `iw dev <if> link` | Shell | الـ SSID والتردد والإشارة للاتصال الحالي | [1.6](01-infrastructure-and-connectivity.md#topic-1.6) |
| `dhclient [<if>]` † | Shell | طلب DHCP يدوياً (حسب التوزيعة) | [1.6](01-infrastructure-and-connectivity.md#topic-1.6) |
| `traceroute -n <ip> / tracepath <ip>` | Shell | تتبع المسار دون ترجمة الأسماء، أو مع اكتشاف MTU | [3.2.c](03-ip-routing.md#topic-3.2.c) |
| `nc -vz <host> <port>` | Shell | اختبار فتح TCP Port | [1.6](01-infrastructure-and-connectivity.md#topic-1.6) |
| `ss -ltn` | Shell | الـ Ports المستمعة على الـ Host | [1.2](01-infrastructure-and-connectivity.md#topic-1.2) |
| `dig <name> [A/AAAA/MX/NS]` | Shell | سؤال DNS بنوع سجل | [4.4](04-services-and-security.md#topic-4.4) |
| `dig +short <name> <type> / dig +noall +answer <name>` | Shell | مخرجات مختصرة أو قسم الإجابة فقط | [4.4](04-services-and-security.md#topic-4.4) |
| `dig -x <ip>` | Shell | بحث عكسي (PTR) | [4.4](04-services-and-security.md#topic-4.4) |
| `dig @<server> <name> <type>` | Shell | سؤال Server معين مباشرة (مثل الـ Authoritative Server) لتجاوز الـ Cache | [4.4](04-services-and-security.md#topic-4.4) |
| `nslookup <name>` | Shell | سؤال DNS بأداة متوفرة على كل الأنظمة | [4.4](04-services-and-security.md#topic-4.4) |
| `scp -O <user>@<host>:running-config ./R1.cfg` † | Shell | سحب الإعداد من الـ SCP Server على الجهاز؛ الخيار -O يفرض بروتوكول SCP القديم في الإصدارات الحديثة من OpenSSH | [4.2](04-services-and-security.md#topic-4.2) |

---

<a id="a2-33"></a>

### A2.33 أدوات الحاويات وSNMP على المضيف

انظر: [1.2](01-infrastructure-and-connectivity.md#topic-1.2)، [5.4](05-ai-operations-management.md#topic-5.4).

| الأمر | الوضع | الوظيفة | القسم |
|---|---|---|---|
| `docker run -d --name <n> -p 8080:80 <image>` | Shell | تشغيل Container في الخلفية ونشر الـ Port الخاص به على الـ Host | [1.2](01-infrastructure-and-connectivity.md#topic-1.2) |
| `docker ps` | Shell | الـ Containers العاملة والـ Ports المنشورة لها | [1.2](01-infrastructure-and-connectivity.md#topic-1.2) |
| `docker inspect -f '<template>' <name>` | Shell | استخراج معلومة من وصف الـ Container، مثل عنوانه الداخلي | [1.2](01-infrastructure-and-connectivity.md#topic-1.2) |
| `docker network inspect bridge` | Shell | تفاصيل شبكة الـ Bridge الافتراضية وعناوين الـ Containers | [1.2](01-infrastructure-and-connectivity.md#topic-1.2) |
| `snmpget -v3 -l authPriv -u <user> -a SHA -A CHANGE_ME_LAB_ONLY -x AES -X CHANGE_ME_LAB_ONLY <ip> <oid>` | Shell | قراءة كائن واحد بـ SNMPv3 (قيم مخبرية) | [5.4](05-ai-operations-management.md#topic-5.4) |
| `snmpwalk -v3 ... <ip> <oid>` | Shell | استعراض فرع كامل من MIB | [5.4](05-ai-operations-management.md#topic-5.4) |

---

<a id="a2-34"></a>

### A2.34 بطاقة مراجعة: أوامر يكثر الخلط بينها

| الأمر الأول | الأمر الثاني | الفرق |
|---|---|---|
| `switchport trunk allowed vlan 30` | `switchport trunk allowed vlan add 30` | الأول يستبدل القائمة كلها بـ VLAN 30 وحدها فيقطع البقية؛ الثاني يضيف إليها. ([2.1.b](02-switching-and-access.md#topic-2.1.b)) |
| `ip default-gateway` | `ip route 0.0.0.0 0.0.0.0` | الأول لـ Switch لا يوجه (ip routing معطل)؛ الثاني Default Route لجهاز يوجه. ([3.2.a](03-ip-routing.md#topic-3.2.a)) |
| `spanning-tree portfast` | `spanning-tree portfast trunk` / `edge trunk` | الأول للـ Access Ports فقط؛ الثاني لـ Trunk نحو Host افتراضي أو Firewall. ([2.5.c](02-switching-and-access.md#topic-2.5.c)) |
| `spanning-tree guard root` | `spanning-tree bpduguard enable` | الأول على الـ Ports النازلة من التوزيع يوقف الـ Port مؤقتاً؛ الثاني على الـ Ports الطرفية يضعه في حالة err-disabled. ([2.5.d](02-switching-and-access.md#topic-2.5.d)) |
| `channel-group 1 mode active` | `channel-group 1 mode on` | الأول يفاوض بـ LACP؛ الثاني ثابت بلا تفاوض ولا يتوافق مع طرف active. ([2.1.c](02-switching-and-access.md#topic-2.1.c)) |
| `ip ospf priority 0` | `ip ospf network point-to-point` | الأول يمنع الـ Router من أن يصبح DR مع بقاء الانتخاب؛ الثاني يلغي الانتخاب على الـ Link كله. ([3.3.c](03-ip-routing.md#topic-3.3.c)) |
| `standby 10 preempt` | (VRRP دون أمر) | الاستباق معطل افتراضياً في HSRP ويجب تفعيله؛ وفي VRRP مفعل افتراضياً. ([3.4](03-ip-routing.md#topic-3.4)) |
| `aaa authentication login default group TAC-GRP local` | `login local` | الأول قائمة طرق AAA بالـ Server ثم القاعدة المحلية؛ الثاني بلا AAA ويستخدم القاعدة المحلية وحدها. ([4.1](04-services-and-security.md#topic-4.1)) |
| `copy scp://... running-config` | `configure replace scp://...` | الأول يدمج الملف مع الإعداد الجاري؛ الثاني يستبدله كله. ([4.2](04-services-and-security.md#topic-4.2)) |
| `ip nat inside source list ... interface ... overload` | `ip nat inside source static ...` | الأول PAT ديناميكي للمستخدمين؛ الثاني ترجمة ثابتة لـ Server يُوصَل إليه من الخارج. ([4.3](04-services-and-security.md#topic-4.3)) |
| `ip access-group NAME in` | `access-class NAME in` | الأول يرشح الحركة المارة عبر الـ Interface؛ الثاني يرشح من يدخل إلى خطوط VTY. ([4.6](04-services-and-security.md#topic-4.6)) |
| `ip dhcp snooping trust` | `ip arp inspection trust` | ثقتان مستقلتان: كل ميزة تحتاج منفذها الموثوق الخاص بها على الـ Uplink. ([4.7.b](04-services-and-security.md#topic-4.7.b)) |
| `storm-control action trap` | `storm-control action shutdown` | الأول يسقط الفائض ويرسل تنبيهاً؛ الثاني يضع الـ Port في حالة err-disabled. ([4.7.c](04-services-and-security.md#topic-4.7.c)) |
| `switchport port-security violation restrict` | `... violation protect` | كلاهما يسقط الـ Frames المخالفة ويبقي الـ Port يعمل؛ يسجل restrict ويزيد العداد، أما protect فصامت. ([4.7.e](04-services-and-security.md#topic-4.7.e)) |
| `logging trap warnings` | `logging buffered informational` | الأول للـ Server الخارجي، والثاني لذاكرة الجهاز؛ لكل وجهة مستواها المستقل. ([5.6](05-ai-operations-management.md#topic-5.6)) |
| `cisco.ios.ios_command` | `cisco.ios.ios_config` | الأولى تقرأ (show) ولا تغير؛ الثانية تضيف أسطر إعداد وتعيد changed. ([5.5](05-ai-operations-management.md#topic-5.5)) |
| `ansible-playbook ... --check --diff` | `ansible-playbook ...` | الأول معاينة لا تغير شيئاً؛ الثاني تطبيق فعلي. ([5.5](05-ai-operations-management.md#topic-5.5)) |

**نصيحة أخيرة:** اكتب كل أمر في هذا الملحق مرة واحدة على الأقل في Lab، ثم تحقق من أثره بأمر `show` المقابل. الأمر الذي كتبته ورأيت نتيجته تتذكره في الامتحان وفي العمل، أما الأمر الذي قرأته فقط فينسى بسرعة.

