## الفصل 4 — البنية الشبكية المحلية والهجينة (Implement and manage an on-premises and hybrid networking infrastructure)

خدمتان صغيرتان في الظاهر تقف عليهما كل البنية: **DNS** الذي يحول الأسماء إلى عناوين ويدل الأجهزة على الـ Domain Controllers، و**DHCP** الذي يمنح الأجهزة عناوينها وإعداداتها. إذا تعطل DNS توقفت المصادقة وPolicies المجموعة والـ Replication في Active Directory، وإذا تعطل DHCP لم يحصل جهاز جديد على عنوان أصلاً. لذلك يخصص الامتحان لهما فصلاً كاملاً، ويضيف إليهما البعد الهجين: كيف تحل أجهزة Azure أسماء الـ Domain المحلي، وكيف تحل الـ Servers المحلية أسماء نقاط النهاية الخاصة في Azure، وكيف تتعامل مع العناوين عندما تمتد الشبكة إلى شبكة افتراضية (VNet) لها قواعدها الخاصة.

يغطي الهدف الأول (4.1) حل الأسماء: تكامل DNS مع AD DS، والمناطق والسجلات، وإعادة التوجيه والتوجيه الشرطي، والحل الهجين مع Azure، وDNS Policies، وDNSSEC. ويغطي الهدف الثاني (4.2) إدارة العناوين: دور DHCP، واستكشاف أعطال العناوين في البيئة الهجينة، والنطاقات (Scopes)، والحجوزات (Reservations)، والإتاحة العالية بـ DHCP Failover. اقرأ الفصل وأنت تتخيل شبكة واحدة متصلة: مقر رئيسي `corp.example.com`، وفروع، وشبكة افتراضية في Azure متصلة عبر VPN أو ExpressRoute.

<a id="topic-4.1.a"></a>
### 4.1.a — تكامل DNS مع AD DS (Integrate domain name system (DNS) with AD DS)

#### الشرح

يقع هذا الموضوع تحت الهدف 4.1 «تنفيذ حل الأسماء محلياً وفي البيئة الهجينة». **Active Directory لا يعمل دون DNS**: كل جهاز يبحث عن Domain Controller عبر سجلات **SRV** في DNS، لا عبر الـ Broadcast. لذلك فتكامل DNS مع AD DS ليس خياراً تجميلياً، بل هو شرط أساسي.

**كيف يجد الجهاز Domain Controller (DC Locator)؟** تسأل خدمة Netlogon على الـ Client DNS عن سجلات مثل:

| السجل | الغرض |
|---|---|
| `_ldap._tcp.dc._msdcs.corp.example.com` | كل الـ Domain Controllers في الـ Domain |
| `_ldap._tcp.<Site>._sites.dc._msdcs.corp.example.com` | الـ Domain Controllers في موقع (Site) الـ Client؛ لتفضيل الأقرب |
| `_kerberos._tcp.corp.example.com` | Servers Kerberos (KDC) |
| `_ldap._tcp.gc._msdcs.corp.example.com` | Servers الفهرس العام (Global Catalog) |
| `_ldap._tcp.pdc._msdcs.corp.example.com` | صاحب دور PDC Emulator |
| `<DSA-GUID>._msdcs.corp.example.com` (CNAME) | تستخدمه الـ Domain Controllers لتحديد شركاء الـ Replication |

تسجّل **خدمة Netlogon** على كل Domain Controller هذه السجلات تلقائياً عند بدء التشغيل ودورياً، وتكتب نسخة منها في الملف `%SystemRoot%\System32\config\netlogon.dns`. ويعيد الأمر `nltest /dsregdns` تسجيلها فوراً.

**المناطق المتكاملة مع AD (Active Directory–integrated zones):** عندما يكون DNS Server Domain Controller، يمكن تخزين المنطقة **داخل قاعدة بيانات AD** بدلاً من ملف نصي. المزايا:

1. **تعدد الكتّاب (Multi-master):** كل Domain Controller تستضيف المنطقة تقبل التعديل، وتُنقل التغييرات عبر **الـ Replication لـ AD (AD replication)** بدلاً من نقل المنطقة (Zone transfer).
2. **التحديثات الديناميكية الآمنة (Secure dynamic updates):** لا يُحدّث السجل إلا مالكه المصادَق عليه بـ Kerberos، فلا يستطيع جهاز منتحل أن يكتب فوق سجل Server آخر.
3. **لا نقطة فشل واحدة** ولا Server أساسي (Primary) وحيد.

**نطاق الـ Replication (Replication scope)** يحدد أي قسم (Partition) في AD يحوي المنطقة:

| النطاق | القسم | تصل المنطقة إلى |
|---|---|---|
| Forest | `ForestDnsZones` | كل الـ Domain Controllers التي تشغّل DNS في الـ Forest |
| Domain (الافتراضي) | `DomainDnsZones` | كل الـ Domain Controllers التي تشغّل DNS في الـ Domain |
| Legacy | قسم الـ Domain نفسه | كل الـ Domain Controllers في الـ Domain، سواء شغّلت DNS أم لا |
| Custom | قسم تطبيق (Application partition) مسمى | الـ Domain Controllers المسجلة في ذلك القسم فقط |

وعند إنشاء Forest جديدة يُنشئ معالج الترقية منطقتين: منطقة الـ Domain `corp.example.com` بنطاق Domain، والمنطقة **`_msdcs.corp.example.com`** بنطاق **Forest**، لأن كل الـ Domain Controllers في الـ Forest تحتاج سجلات `_msdcs` للعثور على بعضها والـ Replication بين الـ Domains.

**إعداد DNS Client على الـ Domain Controller نفسها:** التوصية الشائعة أن تشير كل Domain Controller في بطاقة الشبكة أولاً إلى **Domain Controller أخرى** تشغّل DNS، ثم إلى نفسها (عنوانها أو `127.0.0.1`) كـ Server ثانوي. السبب: لو أشارت إلى نفسها فقط، قد تنعزل بعد إعادة التشغيل أو تعطل الـ Replication فتصبح «جزيرة» (Island) لا تعرف سجلات الآخرين. وأهم قاعدة: **لا تضع أبداً DNS Server عاماً من الإنترنت** في إعدادات بطاقة الشبكة لعضو في الـ Domain؛ الإنترنت يُصل إليه عبر إعادة التوجيه (Forwarders) على DNS Server لا عبر الـ Client.

**السجلات الديناميكية:** أجهزة Windows تسجل سجل A الخاص بها بنفسها (خدمة DHCP Client أو DNS Client)، والأمر `ipconfig /registerdns` يفرض ذلك. والسجلات المحذوفة في المناطق المتكاملة مع AD لا تُمحى فوراً؛ بل تُعلَّم بالخاصية `dNSTombstoned` لكي ينتقل الحذف إلى باقي الـ Domain Controllers عبر الـ Replication، ثم تُزال نهائياً بعد فترة احتفاظ يحددها إعداد الـ Server `DsTombstoneInterval`.

**منطقة GlobalNames:** لحل الأسماء ذات المقطع الواحد (Single-label names مثل `intranet`) على مستوى الـ Forest بدلاً من WINS، تُنشأ منطقة متكاملة باسم `GlobalNames` وتُفعّل الميزة على الـ Servers، ثم تُضاف إليها سجلات CNAME يدوياً.

**صلاحيات إدارة DNS:** مجموعة **DnsAdmins** تدير خدمة DNS، وتعد مجموعة حساسة لأن عضويتها على الـ Domain Controllers قد تُستغل للحصول على صلاحيات أعلى؛ أضف إليها فقط من يحتاج فعلاً.

#### مثال عملي

التحقق من تكامل DNS في `corp.example.com`، ثم تحويل منطقة ملفية قديمة إلى منطقة متكاملة بنطاق الـ Domain وتحديثات آمنة:

```powershell
# هل سجلات DC Locator موجودة؟
Resolve-DnsName -Name '_ldap._tcp.dc._msdcs.corp.example.com' -Type SRV -Server DC01
```

مخرجات تمثيلية:

```text
Name                                      Type TTL  Section NameTarget             Priority Weight Port
----                                      ---- ---  ------- ----------             -------- ------ ----
_ldap._tcp.dc._msdcs.corp.example.com     SRV  600  Answer  dc01.corp.example.com  0        100    389
_ldap._tcp.dc._msdcs.corp.example.com     SRV  600  Answer  dc02.corp.example.com  0        100    389
```

```powershell
Get-DnsServerZone -ComputerName DC01 | Select-Object ZoneName, ZoneType, IsDsIntegrated, ReplicationScope, DynamicUpdate

# تحويل منطقة ملفية إلى متكاملة مع AD
ConvertTo-DnsServerPrimaryZone -Name 'apps.corp.example.com' -ReplicationScope 'Domain' -ComputerName DC01 -Force
Set-DnsServerPrimaryZone -Name 'apps.corp.example.com' -DynamicUpdate 'Secure' -ComputerName DC01

# إعداد عميل DNS على DC02: الشريك أولاً ثم نفسه
Set-DnsClientServerAddress -InterfaceAlias 'Ethernet' -ServerAddresses '10.0.100.10','127.0.0.1'

# إعادة تسجيل سجلات Netlogon واختبار DNS الخاص بـ AD
nltest /dsregdns
dcdiag /test:dns /v /s:DC02
```

```mermaid
sequenceDiagram
    participant C as عميل في موقع Riyadh
    participant D as خادم DNS (DC01)
    participant DC as DC02 في الموقع نفسه
    C->>D: SRV _ldap._tcp.Riyadh._sites.dc._msdcs.corp.example.com؟
    D-->>C: dc02.corp.example.com:389
    C->>D: A dc02.corp.example.com؟
    D-->>C: 10.0.100.11
    C->>DC: LDAP ping (UDP 389)
    DC-->>C: أنا وحدة تحكم في موقعك
    C->>DC: Kerberos وGroup Policy...
```

#### الأخطاء الشائعة

- **وضع DNS عام (مثل Server مزود الإنترنت) في بطاقة شبكة عضو في الـ Domain**، فيفشل الانضمام وتطبيق الـ Policies بشكل متقطع.
- **Domain Controller تشير إلى نفسها فقط** فتنعزل بعد مشكلة Replication.
- **حذف المنطقة `_msdcs` أو تغيير نطاقها إلى Domain** في Forest متعددة الـ Domains، فتعجز الـ Domain Controllers في الـ Domains الأخرى عن إيجاد شركائها.
- **ترك التحديثات الديناميكية على «Nonsecure and secure»** في منطقة متكاملة مع AD بلا سبب.
- **اختيار نطاق Legacy** دون حاجة، فتُنسخ المنطقة إلى Domain Controllers لا تشغّل DNS.
- **إضافة مستخدمين إلى DnsAdmins** كأنها مجموعة عادية.

#### استكشاف الأعطال

1. `dcdiag /test:dns /v` على كل Domain Controller: يفحص التفويض وإعادة التوجيه والتسجيل الديناميكي وسجلات SRV.
2. `nltest /dsgetdc:corp.example.com` على الـ Client: هل يجد Domain Controller، وفي أي موقع؟
3. سجلات SRV ناقصة: شغّل `nltest /dsregdns` على الـ Domain Controller وراجع سجل **System** لأحداث Netlogon (مثل أخطاء تسجيل DNS).
4. منطقة لا تظهر على Domain Controller: تحقق من نطاق الـ Replication ومن نجاح الـ Replication لـ AD (`repadmin /showrepl`).
5. سجل **DNS Server** في Event Viewer يبين مشكلات تحميل المناطق من AD عند بدء التشغيل.

#### نقاط مهمة للامتحان

- الـ Clients يجدون الـ Domain Controllers عبر سجلات **SRV** تحت `_msdcs`، وتسجلها خدمة **Netlogon** (`nltest /dsregdns`).
- المنطقة المتكاملة مع AD: **تعدد الكتّاب** + **التحديثات الآمنة** + Replication عبر AD بدلاً من نقل المنطقة.
- نطاقات النسخ: Forest (`ForestDnsZones`) وDomain (`DomainDnsZones` — الافتراضي) وLegacy وCustom؛ والمنطقة `_msdcs` بنطاق Forest.
- الـ Domain Controller تشير أولاً إلى Domain Controller أخرى ثم إلى نفسها؛ ولا DNS عام في بطاقات أعضاء الـ Domain.
- `dcdiag /test:dns` هو الأداة الشاملة لفحص صحة DNS في AD.

#### أسئلة مراجعة

1. Forest فيها اثنان من الـ Domains، وأنشأت منطقة `_msdcs.corp.example.com` بنطاق Domain بالخطأ. ما الأثر المتوقع؟
   <details><summary>الإجابة</summary>لن تصل المنطقة إلى DNS Servers في الـ Domain الآخر، فتعجز الـ Domain Controllers هناك عن حل سجلات CNAME الخاصة بـ DSA GUID وسجلات `_msdcs`، فتتأثر عمليات الـ Replication وإيجاد الـ Domain Controllers عبر الـ Domains. الصحيح نطاق Forest.</details>
2. موظف وضع الـ Server `198.51.100.53` (DNS مزود الإنترنت) كـ DNS Server ثانوي على أجهزة الفرع، فصارت أحياناً تفشل في تطبيق Group Policy. لماذا؟
   <details><summary>الإجابة</summary>الـ Client قد يسأل الـ Server العام الذي لا يعرف سجلات `corp.example.com` ولا SRV، فيفشل في إيجاد الـ Domain Controller. يجب أن تكون كل DNS Servers في إعدادات الـ Client Servers داخلية، ويُصل إلى الإنترنت عبر Forwarders.</details>
3. لماذا يُفضل التحديث الديناميكي «Secure only» في المناطق المتكاملة مع AD؟
   <details><summary>الإجابة</summary>لأنه يسمح فقط لمالك السجل المصادَق عليه بـ Kerberos بتحديثه، فيمنع أي جهاز غير منضم أو منتحل من الكتابة فوق سجلات الـ Servers.</details>
4. تريد أن يحل كل المستخدمين في الـ Forest الاسم المختصر `intranet` دون WINS ودون لاحقة DNS. ما الحل؟
   <details><summary>الإجابة</summary>منطقة GlobalNames متكاملة مع AD بنطاق Forest، مع تفعيل دعمها على DNS Servers، وإضافة سجل CNAME باسم `intranet` يشير إلى الاسم الكامل.</details>
5. Domain Controller جديدة لا تظهر سجلات SRV الخاصة بها في DNS. ما أول أمرين تنفذهما؟
   <details><summary>الإجابة</summary>`nltest /dsregdns` على الوحدة لإعادة تسجيل السجلات، ثم `dcdiag /test:dns /v` لمعرفة سبب فشل التسجيل (مثل إعداد DNS خاطئ في بطاقة الشبكة أو منع التحديثات).</details>

#### اللابات وبنك الأسئلة

- [Lab 02-01: الـ Forest الأولى وDomain Controller إضافية بـ PowerShell](../../../windows-server/02-active-directory/01-adds-deployment/labs/win-lab-02-01-first-domain-controller/README.md) — المستوى الأساسي.
- [Lab 02-05-02: مناطق DNS المتكاملة مع AD — نطاقات النسخ وقسم التطبيق والسجلات والتفويض والمنطقة الجذعية](../../../windows-server/02-active-directory/05-trusts-and-dns-integration/labs/win-lab-02-05-02-ad-integrated-dns-zones/README.md) — المستوى الأساسي.
- [Lab 03-01: مناطق DNS والنقل الآمن والتوجيه الشرطي وDNSSEC](../../../windows-server/03-network-services/01-dns-server/labs/win-lab-03-01-dns-zones-dnssec/README.md) — المستوى الأساسي.
- [Lab 02-05: DNS بين الـ Forests وثقة الـ Forest بالمصادقة الانتقائية](../../../windows-server/02-active-directory/05-trusts-and-dns-integration/labs/win-lab-02-05-forest-trust-dns/README.md) — المستوى المتوسط.
- [Lab 03-01-02: DNS المنقسم بالـ Policies وتفويض المنطقة الفرعية](../../../windows-server/03-network-services/01-dns-server/labs/win-lab-03-01-02-dns-split-brain-delegation/README.md) — المستوى المتوسط.
- [Lab 02-05-03: استكشاف أعطال ثقة الـ Forests](../../../windows-server/02-active-directory/05-trusts-and-dns-integration/labs/win-lab-02-05-03-trust-troubleshooting/README.md) — المستوى المتقدم.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/az-802/4.1.a.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).
- [وحدة 03-01: DNS Server](../../../windows-server/03-network-services/01-dns-server/README.md) و[وحدة 02-05: الثقة وتكامل DNS](../../../windows-server/02-active-directory/05-trusts-and-dns-integration/README.md) للشرح بالإنجليزية.

<a id="topic-4.1.b"></a>
### 4.1.b — إنشاء مناطق DNS وسجلاتها وإدارتها (Create and manage DNS zones and records)

#### الشرح

ضمن الهدف 4.1، **المنطقة (Zone)** هي الجزء من فضاء أسماء DNS الذي يكون Server ما مسؤولاً عنه ويجيب عنه **بشكل موثوق (Authoritative)**. والسجلات (Resource records) هي محتوى المنطقة.

**أنواع المناطق في Windows Server:**

| النوع | ما يحويه | قابل للكتابة؟ | الاستخدام |
|---|---|---|---|
| أساسية (Primary) ملفية | المنطقة كاملة في `%SystemRoot%\System32\dns\<zone>.dns` | نعم، على Server واحد | Servers خارج AD، الشبكة المحيطة (DMZ) |
| أساسية متكاملة مع AD | المنطقة كاملة في AD | نعم، على كل Domain Controller تستضيفها | الخيار الافتراضي في الـ Domain (القسم 4.1.a) |
| ثانوية (Secondary) | نسخة للقراءة فقط عبر نقل المنطقة | لا | التكرار في موقع بعيد أو مع Servers غير Windows |
| جذعية (Stub) | سجلات SOA وNS والسجلات اللاصقة (Glue A) فقط | لا | متابعة الـ Name Servers لمنطقة أخرى تتغير خوادمها |
| بحث عكسي (Reverse lookup) | سجلات PTR تحت `in-addr.arpa` أو `ip6.arpa` | حسب النوع | تحويل العنوان إلى اسم |
| GlobalNames | سجلات CNAME لأسماء المقطع الواحد | نعم | بديل WINS |

**نقل المنطقة (Zone transfer):** الثانوية تنسخ المنطقة من الـ Server الرئيس (Master) عبر **AXFR** (المنطقة كاملة) أو **IXFR** (التغييرات فقط منذ رقم تسلسلي معين). والـ Server الأساسي يرسل **NOTIFY** للثانويات عند أي تغيير لتسحب فوراً. وتعتمد الثانوية على Timers سجل **SOA**:

| حقل SOA | المعنى |
|---|---|
| Serial number | يزيد مع كل تغيير؛ الثانوية تنقل فقط إذا كان رقم الرئيس أكبر |
| Primary server / Responsible person | الـ Server الأساسي وبريد المسؤول |
| Refresh | متى تسأل الثانوية الرئيس عن الرقم التسلسلي |
| Retry | متى تعيد المحاولة إن فشل السؤال |
| Expire | إن لم تصل الثانوية إلى الرئيس طوال هذه المدة **تتوقف عن الإجابة** عن المنطقة |
| Minimum (negative caching TTL) | مدة تخزين الإجابات السلبية (الاسم غير موجود) |

وفي Windows، النقل **معطل افتراضياً في المناطق المتكاملة مع AD** (لأنها تُنسخ عبر AD)، وفي المناطق الملفية يُسمح به افتراضياً **فقط للـ Servers المدرجة في تبويب Name Servers** (سجلات NS للمنطقة). والأفضل دائماً تعطيله إن لم يُحتج إليه، أو السماح به لعناوين IP محددة.

**السجلات الأساسية:**

| السجل | الوظيفة | ملاحظة |
|---|---|---|
| A / AAAA | اسم إلى IPv4 / IPv6 | `-CreatePtr` ينشئ PTR تلقائياً إن وُجدت منطقة عكسية |
| PTR | عنوان إلى اسم | في المنطقة العكسية |
| CNAME | اسم مستعار | لا يوضع في Root المنطقة، ولا يجاور سجلات أخرى بالاسم نفسه |
| MX | Server البريد مع **الأفضلية (Preference)** | الرقم الأصغر أولاً |
| SRV | موقع خدمة: أولوية ووزن وPort وهدف | أساس DC Locator |
| NS | الـ Name Servers للمنطقة أو للمنطقة الفرعية المفوضة | |
| SOA | بداية السلطة وTimers المنطقة | سجل واحد لكل منطقة |
| TXT | نص حر: SPF وسلاسل التحقق | |

**التفويض (Delegation):** لنقل مسؤولية منطقة فرعية مثل `branch.corp.example.com` إلى Servers أخرى، تُنشأ في المنطقة الأم سجلات **NS** للمنطقة الفرعية (وسجلات Glue A إن كانت الـ Servers داخلها). يختلف هذا عن المنطقة الجذعية: التفويض جزء من المنطقة الأم ويُعدل يدوياً، والجذعية تتحدث تلقائياً من Servers المنطقة الأخرى.

**التحديثات الديناميكية:** ثلاثة خيارات: **None**، و**Nonsecure and secure** (خطرة؛ أي جهاز يكتب)، و**Secure only** (للمناطق المتكاملة مع AD فقط).

**الشيخوخة والتنظيف (Aging and scavenging):** السجلات الديناميكية التي لم يجددها أصحابها تبقى في المنطقة وتسبب أعطالاً (اسم يشير إلى عنوان صار لجهاز آخر). يحذفها التنظيف وفق ثلاثة إعدادات:

| الإعداد | المستوى | الافتراضي عند التفعيل |
|---|---|---|
| No-refresh interval | المنطقة | 7 أيام: لا يُقبل تجديد الطابع الزمني خلالها (لتقليل الـ Replication) |
| Refresh interval | المنطقة | 7 أيام: الفترة التي يجب أن يجدد فيها الـ Client |
| Scavenging period | الـ Server | 7 أيام: كم مرة تعمل عملية التنظيف |

يصبح السجل قابلاً للحذف عندما يكون **الطابع الزمني + No-refresh + Refresh < الآن**. والسجلات الثابتة (Static) طابعها الزمني صفر فلا تُحذف أبداً. ويجب تفعيل الشيخوخة على المنطقة **و**التنظيف على Server واحد على الأقل، والأفضل Server واحد فقط لتسهيل التتبع.

#### مثال عملي

**1) حساب أسماء المناطق العكسية** (تحقق منها بـ Python):

| الشبكة | اسم المنطقة العكسية |
|---|---|
| `10.20.30.0/24` | `30.20.10.in-addr.arpa` |
| السجل PTR للعنوان `10.20.30.45` | `45.30.20.10.in-addr.arpa` |
| `2001:db8:10::/48` | `0.1.0.0.8.b.d.0.1.0.0.2.ip6.arpa` (12 خانة سداسية = 48 بت، معكوسة) |

**2) الإنشاء بـ PowerShell:**

```powershell
Add-DnsServerPrimaryZone -NetworkId '10.20.30.0/24' -ReplicationScope 'Domain' -DynamicUpdate 'Secure'
Add-DnsServerPrimaryZone -NetworkId '2001:db8:10::/48' -ReplicationScope 'Domain' -DynamicUpdate 'Secure'

Add-DnsServerResourceRecordA     -ZoneName 'corp.example.com' -Name 'app01' -IPv4Address '10.20.30.45' -CreatePtr
Add-DnsServerResourceRecordCName -ZoneName 'corp.example.com' -Name 'portal' -HostNameAlias 'app01.corp.example.com'
Add-DnsServerResourceRecordMX    -ZoneName 'corp.example.com' -Name '.' -MailExchange 'mx1.corp.example.com' -Preference 10
Add-DnsServerResourceRecord      -ZoneName 'corp.example.com' -Name '.' -Txt -DescriptiveText 'v=spf1 mx -all'

# تفويض منطقة فرعية لخادم الفرع
Add-DnsServerZoneDelegation -Name 'corp.example.com' -ChildZoneName 'branch' `
    -NameServer 'brdns01.branch.corp.example.com' -IPAddress '10.30.0.10'

# الشيخوخة والتنظيف
Set-DnsServerZoneAging -Name 'corp.example.com' -Aging $true -NoRefreshInterval 7.00:00:00 -RefreshInterval 7.00:00:00
Set-DnsServerScavenging -ScavengingState $true -ScavengingInterval 7.00:00:00 -ComputerName DC01

Get-DnsServerResourceRecord -ZoneName 'corp.example.com' -Name 'app01'
```

مخرجات تمثيلية:

```text
HostName  RecordType Type Timestamp  TimeToLive  RecordData
--------  ---------- ---- ---------  ----------  ----------
app01     A          1    0          01:00:00    10.20.30.45
```

الطابع الزمني `0` يعني أنه سجل ثابت لن يحذفه التنظيف.

**3) مثال حساب التنظيف:** جهاز جدد سجله آخر مرة في 1 مارس، والإعدادات 7 + 7 أيام: يصبح قديماً بعد 15 مارس، ويحذفه أول تشغيل للتنظيف بعد ذلك، أي قد يتأخر حتى 7 أيام أخرى حسب دورة الـ Server.

```mermaid
flowchart LR
    T0["تسجيل/تجديد السجل<br/>الطابع الزمني T"] --> NR["No-refresh 7 أيام<br/>لا تجديد للطابع"]
    NR --> R["Refresh 7 أيام<br/>يجب أن يجدد العميل"]
    R --> ST{"لم يجدد؟"}
    ST -- "جدد" --> T0
    ST -- "لم يجدد" --> SC["قابل للحذف<br/>عند تشغيل التنظيف التالي"]
```

#### الأخطاء الشائعة

- **تفعيل التنظيف بمدد أقصر من مدة تأجير DHCP**، فتُحذف سجلات أجهزة ما زالت تعمل. اجعل Refresh لا يقل عن مدة التأجير.
- **تفعيل الشيخوخة على المنطقة دون تفعيل التنظيف على أي Server** (أو العكس) فلا يحدث شيء.
- **إنشاء CNAME في Root المنطقة** أو بجانب سجل آخر بالاسم نفسه.
- **السماح بنقل المنطقة إلى «Any server»** فيستطيع أي شخص نسخ خريطة الشبكة كاملة.
- **تعديل التفويض يدوياً ثم نسيان تحديثه** عند تغيير عناوين Servers المنطقة الفرعية؛ هنا تكون المنطقة الجذعية أنسب.
- **نسيان إنشاء المنطقة العكسية** ثم التساؤل لماذا لا ينجح `-CreatePtr`.

#### استكشاف الأعطال

1. `Resolve-DnsName app01.corp.example.com -Server DC01 -DnsOnly` لسؤال Server بعينه عبر بروتوكول DNS فقط (دون LLMNR أو NetBIOS).
2. الثانوية لا تتحدث: قارن الرقم التسلسلي على الطرفين (`Get-DnsServerResourceRecord -RRType SOA`)، وتحقق من إعداد السماح بالنقل والـ Port TCP 53، ثم `Start-DnsServerZoneTransfer -Name <zone> -FullTransfer`.
3. منطقة ثانوية توقفت عن الإجابة: غالباً انقضى Expire لأن الرئيس غير متاح.
4. سجل قديم يشير لعنوان خاطئ: افحص `Timestamp`، وإعدادات الشيخوخة على المنطقة (`Get-DnsServerZoneAging`) والتنظيف على الـ Server (`Get-DnsServerScavenging`).
5. التفويض لا يعمل: `Resolve-DnsName branch.corp.example.com -Type NS` ثم سؤال الـ Server المفوض إليه مباشرة.

#### نقاط مهمة للامتحان

- أنواع المناطق: Primary وSecondary وStub وAD-integrated وReverse وGlobalNames؛ والجذعية تحوي SOA وNS وGlue فقط.
- AXFR للنقل الكامل وIXFR للتزايدي، وNOTIFY يسرّع التحديث؛ وExpire يوقف إجابة الثانوية.
- التنظيف: No-refresh + Refresh (افتراضياً 7 + 7 أيام) على المنطقة، وScavenging period على الـ Server؛ والسجلات الثابتة لا تُحذف.
- MX: الأفضلية الأصغر أولاً؛ CNAME لا يوضع في Root المنطقة.
- أسماء المناطق العكسية تُعكس: `10.20.30.0/24` ← `30.20.10.in-addr.arpa`.

#### أسئلة مراجعة

1. Server ثانوي في الفرع انقطع عن الـ Server الرئيس ثلاثة أسابيع، فتوقف عن الإجابة عن المنطقة. أي حقل في SOA يفسر ذلك؟
   <details><summary>الإجابة</summary>Expire: إذا لم تستطع الثانوية تحديث المنطقة من الرئيس طوال هذه المدة تعتبر بياناتها غير موثوقة وتتوقف عن الإجابة.</details>
2. فعّلت التنظيف بـ No-refresh يوم واحد وRefresh يوم واحد، ومدة تأجير DHCP ثمانية أيام. ما المشكلة المتوقعة؟
   <details><summary>الإجابة</summary>قد تُحذف سجلات أجهزة ما زالت تعمل وتحمل عناوين صالحة لأنها لا تجدد سجلاتها بالسرعة الكافية. يجب أن تكون Refresh على الأقل مساوية لمدة التأجير.</details>
3. شريك يغير عناوين DNS Servers الخاصة به كثيراً، وتريد أن يعرف خادمك دائماً خوادمه الحالية دون تدخل. ما نوع المنطقة المناسب؟
   <details><summary>الإجابة</summary>منطقة جذعية (Stub zone) تأخذ سجلات NS وGlue من Servers الشريك وتحدّثها تلقائياً.</details>
4. ما اسم المنطقة العكسية للشبكة `172.16.5.0/24`؟
   <details><summary>الإجابة</summary>`5.16.172.in-addr.arpa`.</details>
5. لماذا لا يحذف التنظيف سجل Server الطباعة الذي أنشأته يدوياً قبل سنتين؟
   <details><summary>الإجابة</summary>لأن السجل اليدوي ثابت وطابعه الزمني صفر، والتنظيف لا يحذف إلا السجلات الديناميكية ذات الطابع الزمني.</details>

#### اللابات وبنك الأسئلة

- [Lab 03-01: مناطق DNS والنقل الآمن والتوجيه الشرطي وDNSSEC](../../../windows-server/03-network-services/01-dns-server/labs/win-lab-03-01-dns-zones-dnssec/README.md) — المستوى الأساسي.
- [Lab 02-05-02: مناطق DNS المتكاملة مع AD والسجلات والتفويض والمنطقة الجذعية](../../../windows-server/02-active-directory/05-trusts-and-dns-integration/labs/win-lab-02-05-02-ad-integrated-dns-zones/README.md) — المستوى الأساسي.
- [Lab 03-01-02: DNS المنقسم بالـ Policies وتفويض المنطقة الفرعية وأمان النقل](../../../windows-server/03-network-services/01-dns-server/labs/win-lab-03-01-02-dns-split-brain-delegation/README.md) — المستوى المتوسط.
- [Lab 03-01-03: البحث عن أعطال حل الأسماء — سجلات قديمة وتنظيف وLoop إعادة توجيه وDNSSEC](../../../windows-server/03-network-services/01-dns-server/labs/win-lab-03-01-03-dns-resolution-failure-hunt/README.md) — المستوى المتقدم.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/az-802/4.1.b.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).
- [وحدة 03-01: DNS Server](../../../windows-server/03-network-services/01-dns-server/README.md) للشرح بالإنجليزية.
- مراجعة أنواع السجلات من منظور الشبكات: [كتاب CCNA v2.0 — القسم 4.4](../ccna-200-301-v2.0/04-services-and-security.md#topic-4.4).

<a id="topic-4.1.c"></a>
### 4.1.c — إعداد إعادة توجيه DNS والتوجيه الشرطي (Configure DNS forwarding and conditional forwarding)

#### الشرح

ضمن الهدف 4.1، يجب أن يقرر DNS Server ماذا يفعل باستعلام عن اسم **ليس موثوقاً له** ولا موجوداً في ذاكرته المؤقتة. هناك طريقتان: أن يحل الاسم بنفسه **تكرارياً (Iteratively)** بدءاً من Servers الـ Root عبر **تلميحات الـ Root (Root hints)**، أو أن **يعيد توجيه (Forward)** الاستعلام إلى Server آخر يحله نيابة عنه **عودياً (Recursively)**.

**ترتيب القرار في DNS Server على Windows:**

1. هل الـ Server موثوق للمنطقة (Primary أو Secondary أو متكاملة مع AD)؟ يجيب مباشرة.
2. هل الإجابة في **الـ Cache**؟
3. هل يطابق الاسم **معيد توجيه شرطياً (Conditional forwarder)**؟ يرسل الاستعلام لخوادمه فقط.
4. هل توجد **منطقة جذعية أو تفويض** للاسم؟ يتبع سجلات NS.
5. هل توجد **معيدات توجيه عامة (Forwarders)**؟ يرسل إليها بالترتيب.
6. وإلا يستخدم **تلميحات الـ Root** (إلا إذا عُطل ذلك).

**معيدات التوجيه العامة (Forwarders):** قائمة عناوين على مستوى الـ Server كله، تُستخدم لكل اسم لا يعرفه الـ Server. الاستخدام النموذجي: DNS Servers الداخلية تعيد التوجيه إلى DNS Servers في الشبكة المحيطة أو Servers المزود، فلا تخرج كل الـ Domain Controllers إلى الإنترنت مباشرة. ونقاط مهمة:

- تُجرب العناوين بالترتيب، ولكل منها Timeout (**Timeout**) قيمتها الافتراضية **3 ثوانٍ**.
- الخيار **«Use root hints if no forwarders are available»** مفعل افتراضياً؛ إن عُطّل (`-UseRootHint $false`) يصبح الـ Server «معتمداً كلياً» على المعيدات ويعيد فشلاً إن تعطلت.
- معيدات التوجيه العامة **إعداد خاص بكل Server** ولا تُنسخ عبر AD؛ يجب ضبطها على كل Domain Controller.
- إذا عُطّلت **العودية (Recursion)** على الـ Server بالكامل، تتوقف إعادة التوجيه أيضاً لأنها جزء من العودية.

**معيدات التوجيه الشرطية (Conditional forwarders):** ترسل استعلامات **نطاق أسماء معين** فقط إلى Servers محددة. الاستخدامات الأشهر:

- الحل بين اثنين من الـ Forests أو منظمتين (مثلاً عند إنشاء ثقة بين `corp.example.com` و`partner.example.net`).
- الحل الهجين: إرسال أسماء نقاط النهاية الخاصة في Azure إلى محلل Azure (القسم 4.1.d).
- إرسال نطاق داخلي يملكه DNS Server غير Windows.

ويمكن **تخزين المعيد الشرطي في AD** ونسخه إلى كل DNS Servers في الـ Domain أو الـ Forest (نطاق Domain أو Forest)، فيُضبط مرة واحدة بدلاً من كل Server. ولكل معيد شرطي مهلته الخاصة (`-ForwarderTimeout`)، وهي قيمة بين 0 و15 ثانية، وتعرض Interface DNS Manager عادةً 5 ثوانٍ عند الإنشاء.

**مقارنة الخيارات الثلاثة لحل نطاق خارجي:**

| | معيد توجيه شرطي | منطقة جذعية | تفويض |
|---|---|---|---|
| ماذا يخزن | عناوين Servers ثابتة تضعها أنت | SOA وNS وGlue من الطرف الآخر | سجلات NS داخل منطقتك الأم |
| التحديث عند تغيير Servers الطرف الآخر | يدوي | تلقائي | يدوي |
| العلاقة | أي نطاق | أي نطاق | فقط منطقة **فرعية** لمنطقة تملكها |
| يحتاج نقل منطقة/وصول لـ Servers الطرف الآخر | استعلامات فقط | يحتاج سماح الطرف الآخر بالاستعلام عن SOA/NS ونقلها | لا |
| ملاحظة | الأبسط، ويناسب الشبكات التي لا تسمح إلا بـ Servers معينة | يناسب الشريك الذي يغير خوادمه | للهرمية داخل فضاء أسمائك |

**Loop إعادة التوجيه (Forwarding loop):** إذا أعاد الـ Server A التوجيه إلى B، وأعاد B التوجيه إلى A (عامةً أو شرطياً للنطاق نفسه)، يدور الاستعلام حتى الـ Timeout وتعود SERVFAIL. صمم السلسلة باتجاه واحد دائماً.

**الـ Cache على الـ Server:** الإجابات من المعيدات تُخزن حسب TTL، والإجابات السلبية تُخزن أيضاً. بعد تعديل إعادة التوجيه امسح ذاكرة الـ Server (`Clear-DnsServerCache`) وذاكرة الـ Client (`Clear-DnsClientCache`) قبل الاختبار.

#### مثال عملي

مقر `corp.example.com` (وحدتا تحكم DC01 وDC02)، وForest شريكة `partner.example.net` خوادمها `192.168.50.10` و`192.168.50.11`، وDNS Server في الشبكة المحيطة `172.16.0.53` و`172.16.0.54` يخرجان إلى الإنترنت.

```powershell
# معيدات عامة على كل وحدة تحكم (إعداد محلي لكل خادم)
foreach ($dc in 'DC01','DC02') {
    Set-DnsServerForwarder -ComputerName $dc -IPAddress '172.16.0.53','172.16.0.54' -UseRootHint $false -Timeout 3
}

# معيد شرطي واحد مخزن في AD بنطاق الغابة
Add-DnsServerConditionalForwarderZone -Name 'partner.example.net' `
    -MasterServers '192.168.50.10','192.168.50.11' -ReplicationScope 'Forest' -ComputerName DC01

Get-DnsServerForwarder -ComputerName DC02
Get-DnsServerZone -ComputerName DC02 | Where-Object ZoneType -eq 'Forwarder'
Resolve-DnsName -Name 'dc1.partner.example.net' -Server DC02
```

مخرجات تمثيلية:

```text
UseRootHint        : False
Timeout(s)         : 3
EnableReordering   : True
IPAddress          : {172.16.0.53, 172.16.0.54}

ZoneName             ZoneType  IsAutoCreated IsDsIntegrated IsReverseLookupZone IsSigned
--------             --------  ------------- -------------- ------------------- --------
partner.example.net  Forwarder False         True           False
```

ظهور المعيد الشرطي على DC02 رغم إنشائه على DC01 دليل على نسخه عبر AD.

```mermaid
flowchart TD
    Q["استعلام يصل إلى DC02"] --> A{"موثوق للمنطقة؟<br/>corp.example.com"}
    A -- نعم --> R1["إجابة موثوقة"]
    A -- لا --> C{"في الذاكرة المؤقتة؟"}
    C -- نعم --> R2["إجابة من الذاكرة"]
    C -- لا --> CF{"يطابق partner.example.net؟"}
    CF -- نعم --> P["192.168.50.10 / .11"]
    CF -- لا --> F{"معيدات عامة؟"}
    F -- نعم --> DMZ["172.16.0.53 ثم .54<br/>مهلة 3 ثوانٍ لكل منهما"]
    F -- لا --> RH["Root hints"]
    DMZ -- "فشل الاثنين و UseRootHint=False" --> SF["SERVFAIL"]
```

#### الأخطاء الشائعة

- **ضبط المعيدات العامة على Domain Controller واحدة** والظن أنها تُنسخ لباقي الوحدات.
- **إنشاء معيد شرطي غير مخزن في AD** على Server واحد، فتختلف نتائج الحل باختلاف الـ Server الذي يسأله الـ Client.
- **Loop إعادة توجيه** بين اثنين من الـ Servers، تظهر كمهلات وSERVFAIL متقطع.
- **إنشاء معيد شرطي ومنطقة جذعية للنطاق نفسه** على الـ Server نفسه، فيتعذر التنبؤ بالسلوك؛ اختر آلية واحدة.
- **تعطيل Root hints مع معيدات غير موثوقة** فيتوقف حل أسماء الإنترنت عند تعطلها.
- **نسيان أن الطرف الآخر يحتاج معيداً شرطياً عكسياً** إلى نطاقك لكي تعمل الثقة في الاتجاهين.

#### استكشاف الأعطال

1. `Resolve-DnsName <name> -Server <dns>` على الـ Server نفسه، ثم سؤال Servers الطرف الآخر مباشرة: `Resolve-DnsName dc1.partner.example.net -Server 192.168.50.10`؛ إن فشل الثاني فالمشكلة في الشبكة أو Servers الطرف الآخر لا في المعيد.
2. `Test-NetConnection 192.168.50.10 -Port 53` (وتذكر أن DNS يستخدم UDP 53 أيضاً، فقد يحجبه Firewall يسمح بـ TCP فقط أو العكس).
3. `Get-DnsServerForwarder` و`Get-DnsServerZone` على **كل** Server للمقارنة.
4. `Clear-DnsServerCache` ثم أعد الاختبار لاستبعاد إجابة سلبية مخزنة.
5. لتتبع دقيق فعّل **DNS debug logging** أو سجل **DNS Server Analytical** مؤقتاً لرؤية الاستعلامات الصادرة.

#### نقاط مهمة للامتحان

- ترتيب الحل: الموثوقية ← الذاكرة ← المعيد الشرطي ← الجذعية/التفويض ← المعيدات العامة ← Root hints.
- المعيدات العامة إعداد **لكل Server** ولا تُنسخ؛ والمعيدات الشرطية **يمكن تخزينها في AD** بنطاق Domain أو Forest.
- Timeout المعيد العام الافتراضية **3 ثوانٍ**، و`-UseRootHint $false` يجعل الـ Server معتمداً على المعيدات فقط.
- تعطيل العودية يعطل إعادة التوجيه.
- الجذعية تتحدث تلقائياً عند تغيير Servers الطرف الآخر؛ المعيد الشرطي لا.

#### أسئلة مراجعة

1. أنشأت معيداً شرطياً لـ `partner.example.net` على DC01، والمستخدمون الذين يستخدمون DC02 كـ DNS Server لا يحلون أسماء الشريك. ما الحل الأمثل؟
   <details><summary>الإجابة</summary>إعادة إنشاء المعيد الشرطي مخزناً في AD (`-ReplicationScope Domain` أو `Forest`) فيُنسخ تلقائياً إلى كل DNS Servers في النطاق المختار.</details>
2. اثنان من الـ Servers داخليان: الأول يعيد التوجيه عامةً إلى الثاني، والثاني يعيد التوجيه عامةً إلى الأول. ما العرض المتوقع؟
   <details><summary>الإجابة</summary>Loop إعادة توجيه: الاستعلامات عن أسماء الإنترنت تدور حتى الـ Timeout وتنتهي بـ SERVFAIL أو بطء شديد.</details>
3. شريك يغير عناوين DNS Servers عدة مرات في السنة ويسمح لك بالاستعلام عن سجلات NS لمنطقته. أيهما أنسب: معيد شرطي أم منطقة جذعية؟
   <details><summary>الإجابة</summary>منطقة جذعية، لأنها تحدّث قائمة الـ Name Servers تلقائياً من الشريك، بينما المعيد الشرطي يحتاج تعديلاً يدوياً كلما تغيرت العناوين.</details>
4. فريق الأمن يريد ألا تتصل الـ Domain Controllers بـ Servers الـ Root على الإنترنت مطلقاً. ما الإعداد؟
   <details><summary>الإجابة</summary>ضبط المعيدات العامة إلى DNS Servers المحيطة مع `-UseRootHint $false` على كل Domain Controller، ومنع Port 53 الصادر من الـ Domain Controllers إلى الإنترنت في الـ Firewall.</details>
5. لماذا قد يعطي أمر `Resolve-DnsName` نتيجة قديمة بعد تصحيح عنوان Server في معيد شرطي؟
   <details><summary>الإجابة</summary>بسبب الـ Cache على Server DNS (وعلى الـ Client)، بما فيها الإجابات السلبية. امسحها بـ `Clear-DnsServerCache` و`Clear-DnsClientCache`.</details>

#### اللابات وبنك الأسئلة

- [Lab 03-01: مناطق DNS والنقل الآمن والتوجيه الشرطي وDNSSEC](../../../windows-server/03-network-services/01-dns-server/labs/win-lab-03-01-dns-zones-dnssec/README.md) — المستوى الأساسي.
- [Lab 02-01: الـ Forest الأولى وDomain Controller إضافية](../../../windows-server/02-active-directory/01-adds-deployment/labs/win-lab-02-01-first-domain-controller/README.md) — المستوى الأساسي.
- [Lab 02-05-02: مناطق DNS المتكاملة مع AD والمنطقة الجذعية](../../../windows-server/02-active-directory/05-trusts-and-dns-integration/labs/win-lab-02-05-02-ad-integrated-dns-zones/README.md) — المستوى الأساسي.
- [Lab 02-05: DNS بين الـ Forests وثقة الـ Forest](../../../windows-server/02-active-directory/05-trusts-and-dns-integration/labs/win-lab-02-05-forest-trust-dns/README.md) — المستوى المتوسط.
- [Lab 03-01-02: DNS المنقسم بالـ Policies وتفويض المنطقة الفرعية](../../../windows-server/03-network-services/01-dns-server/labs/win-lab-03-01-02-dns-split-brain-delegation/README.md) — المستوى المتوسط.
- [Lab 03-01-03: البحث عن أعطال حل الأسماء — بما فيها Loop إعادة التوجيه](../../../windows-server/03-network-services/01-dns-server/labs/win-lab-03-01-03-dns-resolution-failure-hunt/README.md) — المستوى المتقدم.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/az-802/4.1.c.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).
- [وحدة 03-01: DNS Server](../../../windows-server/03-network-services/01-dns-server/README.md) و[وحدة 02-05: الثقة وتكامل DNS](../../../windows-server/02-active-directory/05-trusts-and-dns-integration/README.md).

<a id="topic-4.1.d"></a>
### 4.1.d — إعداد حل أسماء DNS في البيئة الهجينة (Configure DNS name resolution in a hybrid environment)

#### الشرح

هذا هو الموضوع الهجين في الهدف 4.1. عندما تمتد الشبكة إلى Azure عبر **VPN موقع إلى موقع (Site-to-Site VPN)** أو **ExpressRoute**، يظهر اتجاهان للحل يجب أن يعملا معاً:

1. **من Azure إلى المحلي:** أجهزة Azure تحتاج حل `corp.example.com` لتنضم إلى الـ Domain وتجد الـ Domain Controllers.
2. **من المحلي إلى Azure:** الـ Servers والمستخدمون في المقر يحتاجون حل أسماء موارد Azure الخاصة، خصوصاً **نقاط النهاية الخاصة (Private endpoints)** مثل `storacct.file.core.windows.net` التي يجب أن تُحل إلى عنوان خاص داخل الشبكة الافتراضية لا إلى العنوان العام.

**مكونات DNS في Azure:**

| المكون | الوصف |
|---|---|
| **DNS المقدم من Azure (Azure-provided DNS)** | يعمل على العنوان الافتراضي الثابت **`168.63.129.16`**، يحل أسماء الأجهزة داخل الشبكة الافتراضية وأسماء الإنترنت ومناطق Private DNS المرتبطة. **لا يمكن الوصول إليه من خارج Azure** (لا من المقر عبر VPN) |
| **مناطق DNS الخاصة (Azure Private DNS zones)** | مناطق مُدارة لا تُرى إلا من الشبكات الافتراضية **المرتبطة بها (Virtual network links)**؛ ويمكن تفعيل **التسجيل التلقائي (Auto-registration)** لأجهزة الشبكة الافتراضية، والشبكة الافتراضية الواحدة لها منطقة تسجيل تلقائي واحدة فقط |
| **Azure DNS Private Resolver** | خدمة مُدارة فيها **نقطة نهاية واردة (Inbound endpoint)** بعنوان IP خاص يستقبل الاستعلامات من المقر، و**نقطة نهاية صادرة (Outbound endpoint)** مع **مجموعة قواعد إعادة توجيه (DNS forwarding ruleset)** ترسل نطاقات معينة (مثل `corp.example.com`) إلى DNS Servers المحلية. كل نقطة تحتاج **Subnet مخصصة ومفوضة** للخدمة |
| **DNS Servers مخصصة على الشبكة الافتراضية** | إعداد **DNS servers** للشبكة الافتراضية (أو لبطاقة شبكة بعينها) يحدد ما تعطيه Azure DHCP للأجهزة: Azure-provided (الافتراضي) أو عناوين مخصصة مثل Domain Controllers في Azure |
| **Azure DNS العام (Public zones)** | استضافة مناطق عامة على الإنترنت؛ ليس حلاً للأسماء الداخلية |

**التصميمان الشائعان:**

**أ) Domain Controllers بالـ Domain في Azure (الأكثر شيوعاً في سياق Windows Server):** تُنشر وحدتا تحكم بـ DNS في الشبكة الافتراضية، ويُضبط **DNS servers** للشبكة الافتراضية على عنوانيهما. هاتان الوحدتان:
- تحلان `corp.example.com` لأنهما تحملان المنطقة المتكاملة مع AD.
- تعيدان توجيه كل ما سواه **إلى `168.63.129.16`** كمعيد عام (أو معيد شرطي لنطاقات `privatelink`)، فتحلان أسماء نقاط النهاية الخاصة ومناطق Private DNS المرتبطة.
- وفي المقر يُنشأ **معيد شرطي** لنطاق خدمة Azure (مثل `file.core.windows.net`) يشير إلى وحدتي التحكم في Azure، لأن Servers المقر لا تستطيع الوصول إلى `168.63.129.16` مباشرة.

**ب) Azure DNS Private Resolver (دون DNS Servers تديرها بنفسك في Azure):**
- في المقر: معيد شرطي لنطاق الخدمة يشير إلى **عنوان نقطة النهاية الواردة**.
- في Azure: مجموعة قواعد إعادة توجيه مرتبطة بالشبكة الافتراضية ترسل `corp.example.com` عبر **نقطة النهاية الصادرة** إلى الـ Domain Controllers المحلية.

**نقاط النهاية الخاصة وDNS:** عند إنشاء نقطة نهاية خاصة لحساب تخزين، تُنشأ منطقة Private DNS باسم مثل **`privatelink.file.core.windows.net`** وفيها سجل A بالعنوان الخاص، ويتحول الاسم العام `storacct.file.core.windows.net` إلى CNAME نحو `storacct.privatelink.file.core.windows.net`. والتوصية لـ DNS المحلي أن يُنشأ المعيد الشرطي **لنطاق الخدمة العام** (مثل `file.core.windows.net`) نحو المحلل في Azure، فتتبع سلسلة CNAME وتنتهي إلى العنوان الخاص. ولا يُنشأ في المقر منطقة محلية باسم `privatelink...` بسجلات يدوية إلا كحل مؤقت، لأنها تنفصل عن الواقع عند أي تغيير.

**قواعد مهمة لأجهزة Azure:**

- لا تضبط عنوان IP أو DNS **ثابتاً داخل نظام التشغيل** في جهاز Azure؛ اترك البطاقة على DHCP، واضبط العنوان الثابت وDNS Servers من إعدادات بطاقة الشبكة أو الشبكة الافتراضية في Azure. التعديل داخل الضيف قد يقطع الاتصال بالجهاز.
- بعد تغيير DNS servers للشبكة الافتراضية يجب **إعادة تشغيل الأجهزة** (أو تجديد DHCP) لتأخذ الإعداد الجديد.
- لكي تنضم أجهزة Azure إلى الـ Domain يجب أن يكون DNS للشبكة الافتراضية Domain Controllers (أو محللاً يعيد التوجيه إليها) قبل الانضمام.

#### مثال عملي

الشبكة الافتراضية `vnet-hub` (`10.100.0.0/16`) فيها وحدتا تحكم `AZDC01` (`10.100.1.4`) و`AZDC02` (`10.100.1.5`)، ومتصلة بالمقر عبر VPN. حساب تخزين `corpfiles01` له نقطة نهاية خاصة بالعنوان `10.100.2.10`.

**1) Azure CLI — توجيه الشبكة الافتراضية إلى وحدتي التحكم وربط منطقة privatelink:**

```bash
az network vnet update --resource-group rg-hub --name vnet-hub --dns-servers 10.100.1.4 10.100.1.5

az network private-dns zone create --resource-group rg-hub --name privatelink.file.core.windows.net
az network private-dns link vnet create --resource-group rg-hub \
  --zone-name privatelink.file.core.windows.net --name link-vnet-hub \
  --virtual-network vnet-hub --registration-enabled false
```

**2) على وحدتي التحكم في Azure — إعادة التوجيه إلى DNS Azure:**

```powershell
foreach ($dc in 'AZDC01','AZDC02') {
    Set-DnsServerForwarder -ComputerName $dc -IPAddress '168.63.129.16'
}
```

**3) في المقر — معيد شرطي لنطاق الخدمة نحو وحدتي التحكم في Azure، مخزن في AD:**

```powershell
Add-DnsServerConditionalForwarderZone -Name 'file.core.windows.net' `
    -MasterServers '10.100.1.4','10.100.1.5' -ReplicationScope 'Forest' -ComputerName DC01
```

لكن انتبه: لأن وحدتي التحكم في Azure جزء من الـ Forest نفسها، فالمعيد الشرطي المنسوخ بنطاق Forest سيصلهما أيضاً فيعيدان التوجيه إلى نفسيهما. الحل أن يكون نطاق النسخ **قسم تطبيق مخصصاً** يضم وحدات المقر فقط، أو أن يُنشأ المعيد الشرطي غير مخزن في AD على Servers المقر وحدها.

**4) التحقق من Server في المقر** (مخرجات تمثيلية):

```powershell
Resolve-DnsName corpfiles01.file.core.windows.net
```

```text
Name                                         Type   TTL  Section    NameHost
----                                         ----   ---  -------    --------
corpfiles01.file.core.windows.net            CNAME  60   Answer     corpfiles01.privatelink.file.core.windows.net
corpfiles01.privatelink.file.core.windows.net A     10   Answer     10.100.2.10
```

```mermaid
flowchart LR
    subgraph OnPrem["المقر — corp.example.com"]
        C["خادم/مستخدم"] --> DC1["DC01 / DC02<br/>معيد شرطي:<br/>file.core.windows.net"]
    end
    subgraph Azure["vnet-hub — 10.100.0.0/16"]
        AZ["AZDC01 / AZDC02<br/>Forwarder: 168.63.129.16"] --> AP["Azure DNS<br/>168.63.129.16"]
        AP --> PZ["Private DNS zone<br/>privatelink.file.core.windows.net<br/>corpfiles01 = 10.100.2.10"]
        VM["أجهزة Azure<br/>DNS = 10.100.1.4/.5"] --> AZ
    end
    DC1 -- "VPN / ExpressRoute — UDP/TCP 53" --> AZ
```

#### الأخطاء الشائعة

- **وضع `168.63.129.16` كمعيد على DNS Servers في المقر**؛ هذا العنوان لا يُصل إليه إلا من داخل Azure.
- **ترك الشبكة الافتراضية على Azure-provided DNS** ثم محاولة ضم أجهزة Azure إلى الـ Domain فتفشل لعدم وجود سجلات SRV.
- **ضبط IP ثابت داخل نظام تشغيل جهاز Azure** فيفقد الاتصال بعد إعادة التشغيل أو التغيير.
- **عدم ربط منطقة Private DNS بالشبكة الافتراضية** التي يستعلم منها المحلل أو الـ Domain Controllers، فتعود الإجابة بالعنوان العام.
- **إنشاء منطقة `privatelink` محلية بسجلات يدوية** في المقر، ثم تتغير العناوين في Azure فيتعطل الوصول.
- **Loop إعادة توجيه** بسبب نسخ معيد شرطي بنطاق Forest إلى الـ Domain Controllers في Azure نفسها.
- **نسيان إعادة تشغيل أجهزة Azure** بعد تعديل DNS servers للشبكة الافتراضية.

#### استكشاف الأعطال

1. على جهاز Azure: `ipconfig /all` لمعرفة DNS Servers التي أعطاها Azure DHCP؛ يجب أن تطابق إعداد الشبكة الافتراضية أو البطاقة.
2. من المقر: `Resolve-DnsName corpfiles01.file.core.windows.net -Server 10.100.1.4`؛ إن نجح هنا وفشل عبر DNS المقر فالمشكلة في المعيد الشرطي المحلي.
3. إن رجع العنوان العام بدل الخاص: تحقق من ربط منطقة `privatelink` بالشبكة الافتراضية الصحيحة ومن وجود سجل A فيها.
4. `Test-NetConnection 10.100.1.4 -Port 53` ومراجعة مجموعات أمان الشبكة (NSG) والـ Firewall المحلي لـ UDP وTCP 53 عبر الـ Tunnel.
5. مع Private Resolver: تحقق من أن مجموعة القواعد مرتبطة بالشبكة الافتراضية وأن نقطة النهاية الصادرة تصل إلى الـ Domain Controllers المحلية.

#### نقاط مهمة للامتحان

- **`168.63.129.16`** هو DNS المقدم من Azure، ويُصل إليه **من داخل Azure فقط**.
- مناطق **Private DNS** تُرى فقط من الشبكات الافتراضية المرتبطة بها، والتسجيل التلقائي يدعم منطقة تسجيل واحدة لكل شبكة افتراضية.
- **Azure DNS Private Resolver**: نقطة **واردة** للاستعلامات من المقر، ونقطة **صادرة** مع **ruleset** لإرسال النطاقات المحلية إلى DNS المحلي.
- من المقر إلى نقاط النهاية الخاصة: **معيد شرطي لنطاق الخدمة** (مثل `file.core.windows.net`) نحو محلل في Azure.
- في أجهزة Azure يُضبط DNS والعنوان الثابت **من Azure** لا داخل الضيف، وتُعاد الأجهزة للتشغيل بعد تغيير DNS الشبكة الافتراضية.

#### أسئلة مراجعة

1. أنشأت جهازين في Azure وتريد ضمهما إلى `corp.example.com`، والشبكة الافتراضية متصلة بالمقر عبر VPN. فشل الانضمام بخطأ عدم العثور على Domain Controller. ما الإعداد الناقص؟
   <details><summary>الإجابة</summary>DNS Servers للشبكة الافتراضية ما زالت على Azure-provided DNS الذي لا يعرف `corp.example.com`. اضبطها على عناوين Domain Controllers (في Azure أو في المقر عبر VPN)، ثم أعد تشغيل الجهازين.</details>
2. مسؤول أضاف `168.63.129.16` كمعيد على DNS Servers في المقر لحل نقاط النهاية الخاصة، ولم ينجح. لماذا؟
   <details><summary>الإجابة</summary>هذا العنوان لا يُصل إليه إلا من داخل Azure. يجب إرسال الاستعلامات إلى محلل داخل Azure: نقطة نهاية واردة في Azure DNS Private Resolver أو DNS Servers في الشبكة الافتراضية تعيد التوجيه إلى `168.63.129.16`.</details>
3. مستخدم في المقر يحل `corpfiles01.file.core.windows.net` إلى عنوان عام رغم وجود نقطة نهاية خاصة. ما المرجح؟
   <details><summary>الإجابة</summary>DNS المقر يرسل الاستعلام إلى الإنترنت، لعدم وجود معيد شرطي لنطاق الخدمة نحو محلل Azure، أو لأن منطقة `privatelink.file.core.windows.net` غير مرتبطة بالشبكة الافتراضية التي يستعلم منها ذلك المحلل.</details>
4. شركة لا تريد إدارة أي DNS Servers في Azure، وتحتاج أن تحل أجهزة Azure الأسماء المحلية وأن يحل المقر نقاط النهاية الخاصة. ما الخدمة؟
   <details><summary>الإجابة</summary>Azure DNS Private Resolver: نقطة نهاية واردة يشير إليها معيد شرطي في المقر، ونقطة نهاية صادرة مع قواعد إعادة توجيه لنطاق `corp.example.com` إلى DNS المحلي.</details>
5. لماذا يُعد ضبط عنوان IP ثابت داخل Windows في جهاز Azure خطأً، وما البديل؟
   <details><summary>الإجابة</summary>لأن Azure يعطي العنوان عبر DHCP المرتبط ببطاقة الشبكة، والعنوان اليدوي قد لا يطابق ما يعرفه Azure فيفقد الجهاز الاتصال. البديل ضبط العنوان الخاص كـ Static في إعدادات بطاقة الشبكة في Azure مع ترك Windows على DHCP.</details>

#### اللابات وبنك الأسئلة

- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/az-802/4.1.d.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).
- [وحدة 03-01: DNS Server](../../../windows-server/03-network-services/01-dns-server/README.md) — أقرب وحدة، وفيها المعيدات الشرطية وذكر Azure DNS Private Resolver.
- [Lab 03-01: مناطق DNS والتوجيه الشرطي](../../../windows-server/03-network-services/01-dns-server/labs/win-lab-03-01-dns-zones-dnssec/README.md) — المستوى الأساسي، لتطبيق المعيد الشرطي الذي يقوم عليه الحل الهجين.
- القسم [4.1.c](#topic-4.1.c) لإعادة التوجيه، والقسم [4.2.b](#topic-4.2.b) لعناوين الشبكات الافتراضية.
- Labs إضافية لهذا الموضوع: [WIN 06-04-01](../../../windows-server/06-hybrid-and-azure/04-hybrid-networking/labs/win-lab-06-04-01-hybrid-dns-private-resolver-basics/README.md) (أساسي)، [WIN 06-04-02](../../../windows-server/06-hybrid-and-azure/04-hybrid-networking/labs/win-lab-06-04-02-rras-s2s-vpn-hybrid-dns/README.md) (متوسط)، [WIN 06-04-03](../../../windows-server/06-hybrid-and-azure/04-hybrid-networking/labs/win-lab-06-04-03-hybrid-dns-ip-fault-hunt/README.md) (متقدم).

<a id="topic-4.1.e"></a>
### 4.1.e — تنفيذ سياسات DNS (Implement DNS policies)

#### الشرح

ضمن الهدف 4.1، تتيح **Policies DNS (DNS policies)**، المتوفرة منذ Windows Server 2016، أن يجيب DNS Server بإجابات مختلفة عن السؤال نفسه حسب **من سأل** و**كيف** و**متى**. من دونها يعطي الـ Server الإجابة نفسها لكل الناس.

**مكونات الـ Policies:**

| المكون | الوصف | الأمر |
|---|---|---|
| **شبكة الـ Clients الفرعية (Client subnet)** | مجموعة مسماة من شبكات IPv4/IPv6 تمثل فئة من الـ Clients | `Add-DnsServerClientSubnet` |
| **نطاق المنطقة (Zone scope)** | نسخة إضافية من سجلات المنطقة نفسها بقيم مختلفة؛ لكل منطقة نطاق افتراضي، ويمكن إضافة نطاقات أخرى | `Add-DnsServerZoneScope` |
| **نطاق العودية (Recursion scope)** | مجموعة إعدادات عودية (مفعلة أو معطلة، ومعيدات توجيه خاصة) | `Add-DnsServerRecursionScope` |
| **الـ Policy** | معايير + إجراء + أولوية | `Add-DnsServerQueryResolutionPolicy` وغيرها |

**أنواع الـ Policies:**

1. **Policies حل الاستعلامات (Query resolution policies):** تحدد كيف يُجاب عن استعلام: من أي نطاق منطقة، أو يُرفض، أو يُتجاهل. وتكون على **مستوى الـ Server** أو **مستوى المنطقة**.
2. **Policies العودية (Recursion policies):** تحدد هل يُسمح بالعودية لهذا الـ Client وبأي معيدات. أساس DNS المنقسم (Split-brain) على Server واحد: عودية للـ Clients الداخليين فقط.
3. **Policies نقل المنطقة (Zone transfer policies):** تسمح بنقل المنطقة أو تمنعه حسب معايير.

**المعايير (Criteria):**

| المعيار | المثال |
|---|---|
| `ClientSubnet` | الـ Client من شبكة الفرع |
| `TransportProtocol` | UDP أو TCP |
| `InternetProtocol` | IPv4 أو IPv6 |
| `ServerInterfaceIP` | الـ Interface التي وصل عليها الاستعلام (داخلية أو خارجية) |
| `FQDN` | الاسم المسؤول عنه، ويدعم `*` مثل `*.malware.example.net` |
| `QType` | نوع السجل: A أو AAAA أو ANY... |
| `TimeOfDay` | وقت الاستعلام حسب ساعة الـ Server |

صيغة المعيار: عامل `EQ` (يساوي) أو `NE` (لا يساوي) ثم قائمة قيم، مثل `-ClientSubnet 'EQ,BranchSubnet'`. وإذا تعددت المعايير في Policy واحدة يحدد `-Condition` العلاقة بينها: **AND** (الافتراضي) أو **OR**.

**الإجراءات (Actions):** **ALLOW** (الإجابة، من نطاق المنطقة المحدد)، و**DENY** (رد بـ REFUSED)، و**IGNORE** (إسقاط الاستعلام دون رد). وتُقيّم الـ Policies حسب **ترتيب المعالجة (ProcessingOrder)** الأصغر أولاً داخل كل نوع، وأول Policy تطابق تُطبق. ويطبق الـ Server Policies مستوى الـ Server أولاً، ثم Policies مستوى المنطقة، ثم Policies العودية. وPolicies مستوى الـ Server على الاستعلامات الواردة لا تملك إلا DENY أو IGNORE (مثل قوائم الحجب)، أما ALLOW مع نطاقات المنطقة فهو لـ Policies مستوى المنطقة.

**التوزيع بالأوزان:** في `-ZoneScope` يمكن ذكر عدة نطاقات بأوزان، مثل `'DC1Scope,3;DC2Scope,1'`، فيجيب الـ Server من النطاق الأول بنسبة 3 من 4 استعلامات تقريباً ومن الثاني بنسبة 1 من 4. هذا يستخدم للـ Load Balancing بين مراكز بيانات.

**السيناريوهات الشائعة:**

- **DNS المنقسم (Split-brain):** سجل `www` يعيد عنواناً داخلياً للموظفين وعاماً للزوار، من Server واحد.
- **الإدارة حسب الموقع الجغرافي (Geo-location):** فرع الرياض يحصل على عنوان الـ Server في الرياض، وفرع جدة على Server جدة.
- **حسب الوقت:** تحويل جزء من الحمل إلى مركز بيانات آخر في ساعات الذروة.
- **الحجب والتصفية:** رفض أو تجاهل استعلامات أسماء ضارة معروفة، أو استعلامات من شبكات مسيئة، أو نوع `ANY`.
- **تقييد العودية:** منع الـ Server من أن يكون محللاً مفتوحاً للإنترنت.

**قيود مهمة:** الـ Policies وشبكات الـ Clients **تُخزن في إعدادات كل Server** ولا تُنسخ عبر AD، فيجب إنشاؤها على كل DNS Server يُفترض أن يطبقها (بـ Script واحد، أو بتمرير ناتج `Get-DnsServerQueryResolutionPolicy` إلى `Add-DnsServerQueryResolutionPolicy -ComputerName <server>`). أما **نطاقات المنطقة وسجلاتها في منطقة متكاملة مع AD فتُنسخ عبر AD** مع المنطقة. والتحديث الديناميكي والتنظيف لا يعملان إلا على **النطاق الافتراضي** للمنطقة؛ النطاقات الإضافية تُدار سجلاتها يدوياً. وتعتمد الـ Policies المبنية على `ClientSubnet` على عنوان **من أرسل الاستعلام فعلاً**؛ إذا مرت استعلامات الـ Clients عبر DNS Server وسيط يعيد التوجيه، فسيرى الـ Server عنوان الوسيط لا عنوان الـ Client.

#### مثال عملي

**السيناريو 1 — الموقع الجغرافي:** التطبيق `app.corp.example.com` موجود في الرياض (`10.10.20.50`) وجدة (`10.30.20.50`). Clients جدة على `10.30.0.0/16`.

```powershell
Add-DnsServerClientSubnet -Name 'JeddahSubnet' -IPv4Subnet '10.30.0.0/16'
Add-DnsServerZoneScope -ZoneName 'apps.example.net' -Name 'JeddahScope'
Add-DnsServerResourceRecord -ZoneName 'apps.example.net' -A -Name 'app' -IPv4Address '10.10.20.50'
Add-DnsServerResourceRecord -ZoneName 'apps.example.net' -ZoneScope 'JeddahScope' -A -Name 'app' -IPv4Address '10.30.20.50'
Add-DnsServerQueryResolutionPolicy -Name 'JeddahPolicy' -Action ALLOW `
    -ClientSubnet 'EQ,JeddahSubnet' -ZoneScope 'JeddahScope,1' -ZoneName 'apps.example.net'
```

**السيناريو 2 — حجب نطاق ضار على مستوى الـ Server:**

```powershell
Add-DnsServerQueryResolutionPolicy -Name 'BlockBadDomain' -Action IGNORE -FQDN 'EQ,*.bad.example.org' -ProcessingOrder 1
```

**السيناريو 3 — عودية للداخل فقط (Server باثنين من الـ Interfaces):**

```powershell
Set-DnsServerRecursionScope -Name '.' -EnableRecursion $false
Add-DnsServerRecursionScope -Name 'InternalRecursion' -EnableRecursion $true
Add-DnsServerQueryResolutionPolicy -Name 'RecursionForInternal' -Action ALLOW -ApplyOnRecursion `
    -RecursionScope 'InternalRecursion' -ServerInterfaceIP 'EQ,10.0.100.53'
```

التحقق:

```powershell
Get-DnsServerQueryResolutionPolicy -ZoneName 'apps.example.net'
Resolve-DnsName app.apps.example.net -Server 10.0.100.53     # من جهاز في جدة
```

مخرجات تمثيلية من جهاز في جدة:

```text
Name                     Type TTL  Section IPAddress
----                     ---- ---  ------- ---------
app.apps.example.net     A    3600 Answer  10.30.20.50
```

```mermaid
flowchart TD
    Q["استعلام A لـ app.apps.example.net"] --> P1{"BlockBadDomain<br/>ProcessingOrder 1<br/>FQDN يطابق؟"}
    P1 -- نعم --> IG["IGNORE — لا رد"]
    P1 -- لا --> P2{"JeddahPolicy<br/>ClientSubnet = 10.30.0.0/16؟"}
    P2 -- نعم --> JS["إجابة من JeddahScope<br/>10.30.20.50"]
    P2 -- لا --> DS["النطاق الافتراضي<br/>10.10.20.50"]
```

#### الأخطاء الشائعة

- **إنشاء الـ Policies على Server واحد** والتوقع أن تنتقل إلى باقي DNS Servers عبر AD.
- **الاعتماد على `ClientSubnet` بينما الاستعلامات تمر عبر Server وسيط** فيرى الـ Server عنوان الوسيط فقط.
- **ترتيب معالجة خاطئ** فتطابق Policy عامة قبل Policy خاصة.
- **نسيان إضافة السجل في نطاق المنطقة الجديد** فيرجع للـ Client رد فارغ بدلاً من السجل.
- **استخدام DENY حين يكون IGNORE أنسب** (أو العكس): DENY يرد بـ REFUSED فيعرف المرسل أن الـ Server موجود، وIGNORE يسقط الاستعلام بصمت.
- **تعطيل العودية على النطاق الافتراضي `.`** دون إنشاء Policy تعيدها للـ Clients الداخليين، فيتوقف حل أسماء الإنترنت للجميع.

#### استكشاف الأعطال

1. `Get-DnsServerQueryResolutionPolicy` (على مستوى الـ Server ومع `-ZoneName` لكل منطقة) للتحقق من المعايير والترتيب وحالة التفعيل.
2. `Get-DnsServerClientSubnet` و`Get-DnsServerZoneScope -ZoneName <zone>` و`Get-DnsServerResourceRecord -ZoneScope <scope>`.
3. اختبر من جهاز في الـ Subnet المقصودة نفسها، أو تحقق من عنوان المصدر الذي يراه الـ Server.
4. فعّل سجل **DNS Server Audit** و**Analytical** لرؤية الاستعلام والـ Policy التي طابقته.
5. عطّل الـ Policy مؤقتاً (`Set-DnsServerQueryResolutionPolicy -IsEnabled $false`) لعزل أثرها.

#### نقاط مهمة للامتحان

- الـ Policies منذ **Windows Server 2016**: حل الاستعلامات، والعودية، ونقل المنطقة.
- المكونات: **Client subnet** و**Zone scope** و**Recursion scope** والـ Policy.
- المعايير: ClientSubnet وTransportProtocol وInternetProtocol وServerInterfaceIP وFQDN وQType وTimeOfDay، بعامل EQ/NE.
- الإجراءات: **ALLOW** و**DENY** و**IGNORE**، والترتيب بـ **ProcessingOrder**.
- الـ Policies **لا تُنسخ عبر AD**؛ تُنشأ على كل Server.
- Split-brain على Server واحد: نطاقا منطقة + Policy حل، وعودية للداخل فقط عبر Recursion scope.

#### أسئلة مراجعة

1. تريد أن يحصل موظفو الداخل على `www.example.net = 10.0.50.10` والزوار من الإنترنت على `203.0.113.10`، من DNS Server واحد باثنين من الـ Interfaces. ما المكونات المطلوبة؟
   <details><summary>الإجابة</summary>نطاق منطقة داخلي فيه السجل الداخلي، وPolicy حل استعلامات تختار النطاق الداخلي عندما يصل الاستعلام على الـ Interface الداخلية (`ServerInterfaceIP`) أو من الشبكات الداخلية (`ClientSubnet`)، ويبقى النطاق الافتراضي بالعنوان العام. ويُضاف نطاق عودية يسمح بالعودية للداخل فقط.</details>
2. أنشأت Policy جغرافية على DC01، وClients جدة الذين يستخدمون DC02 لا يحصلون على عنوان جدة. لماذا؟
   <details><summary>الإجابة</summary>الـ Policies وشبكات الـ Clients لا تُنسخ عبر AD؛ يجب إنشاؤها على DC02 أيضاً.</details>
3. ما الفرق العملي بين الإجراءين DENY وIGNORE؟
   <details><summary>الإجابة</summary>DENY يرد على الـ Client برمز REFUSED، أما IGNORE فلا يرد إطلاقاً فينتظر الـ Client حتى الـ Timeout. IGNORE مفيد ضد الاستعلامات المسيئة لأنه لا يكشف وجود الـ Server ولا يولد حركة رد.</details>
4. كيف توزع الإجابات عن `app` بنسبة 75% لمركز البيانات A و25% لمركز البيانات B؟
   <details><summary>الإجابة</summary>نطاقا منطقة (ScopeA وScopeB) بسجلين مختلفين، وPolicy حل استعلامات بـ `-ZoneScope 'ScopeA,3;ScopeB,1'`.</details>
5. Policy حسب شبكة الـ Client لا تعمل لأن كل Clients الفروع يسألون DNS Server محلياً في الفرع يعيد التوجيه إلى Server المقر الذي يحمل الـ Policy. ما السبب؟
   <details><summary>الإجابة</summary>Server المقر يرى عنوان Server الفرع الوسيط لا عناوين الـ Clients، فلا يطابق `ClientSubnet`. الحل تطبيق الـ Policy على Server الفرع، أو بناء المعيار على عنوان الـ Server الوسيط.</details>

#### اللابات وبنك الأسئلة

- [Lab 03-01: مناطق DNS والنقل الآمن والتوجيه الشرطي وDNSSEC](../../../windows-server/03-network-services/01-dns-server/labs/win-lab-03-01-dns-zones-dnssec/README.md) — المستوى الأساسي.
- [Lab 03-01-02: DNS المنقسم بالـ Policies وتفويض المنطقة الفرعية وأمان النقل](../../../windows-server/03-network-services/01-dns-server/labs/win-lab-03-01-02-dns-split-brain-delegation/README.md) — المستوى المتوسط.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/az-802/4.1.e.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).
- [وحدة 03-01: DNS Server](../../../windows-server/03-network-services/01-dns-server/README.md) للشرح بالإنجليزية.
- Labs إضافية لهذا الموضوع: [WIN 03-01-05](../../../windows-server/03-network-services/01-dns-server/labs/win-lab-03-01-05-dns-policy-fault-hunt/README.md) (متقدم).

<a id="topic-4.1.f"></a>
### 4.1.f — تنفيذ امتدادات أمان DNS (Implement DNS security extensions (DNSSEC))

#### الشرح

آخر موضوعات الهدف 4.1. بروتوكول DNS الأصلي لا يملك أي وسيلة لإثبات أن الإجابة صحيحة، فيستطيع مهاجم في مسار الشبكة، أو بهجوم **تسميم الـ Cache (Cache poisoning)**، أن يعطي الـ Client عنواناً مزيفاً. **DNSSEC** يضيف **توقيعات رقمية** إلى سجلات المنطقة، فيستطيع **المحلل المتحقق (Validating resolver)** التأكد أن الإجابة صادرة عن صاحب المنطقة ولم تتغير، وأن الاسم غير الموجود غير موجود فعلاً. ولاحظ أن DNSSEC يوفر **الأصالة والسلامة (Authenticity and integrity)** وليس **السرية**؛ الاستعلامات والإجابات تبقى غير مشفرة.

**السجلات التي يضيفها DNSSEC:**

| السجل | الوظيفة |
|---|---|
| **RRSIG** | توقيع لكل مجموعة سجلات (RRset) من النوع والاسم نفسيهما |
| **DNSKEY** | المفاتيح العامة للمنطقة (KSK وZSK) |
| **DS (Delegation Signer)** | بصمة (Hash) لمفتاح KSK للمنطقة الفرعية، توضع في **المنطقة الأم** لبناء سلسلة الثقة |
| **NSEC / NSEC3** | إثبات عدم الوجود (Authenticated denial of existence)؛ NSEC3 يستخدم أسماء مجزأة (Hashed) لمنع تعداد المنطقة (Zone walking) |
| **NSEC3PARAM** | معاملات NSEC3 (الخوارزمية وعدد التكرارات والملح) |

**نوعا المفاتيح:**

| المفتاح | يوقّع | التدوير الافتراضي في Windows |
|---|---|---|
| **KSK (Key Signing Key)** | مجموعة سجلات DNSKEY فقط | 755 يوماً |
| **ZSK (Zone Signing Key)** | باقي سجلات المنطقة | 90 يوماً |

الفصل بينهما يجعل تدوير ZSK المتكرر لا يحتاج تحديث سجل DS في المنطقة الأم، أما تدوير KSK فيحتاجه.

**التوقيع في Windows Server:**

- يُوقّع على Server واحد يسمى **مدير المفاتيح (Key Master)** للمنطقة، وهو من يولد المفاتيح ويديرها ويدورها تلقائياً. ويمكن نقل الدور لـ Server آخر.
- في المناطق المتكاملة مع AD تُنسخ المنطقة الموقعة (ومفاتيحها إن خُزنت في AD) إلى الـ Domain Controllers ضمن نطاق نسخها، وتدعم **التوقيع الفوري (Online signing)**، أي أن التحديثات الديناميكية تُوقع تلقائياً.
- خياران عند التوقيع: **الإعدادات الموصى بها (Use recommended settings / `-SignWithDefault`)** أو تخصيص المعاملات (الخوارزمية مثل RSA/SHA-256 أو ECDSA، وطول المفتاح، وNSEC أو NSEC3، ومدد التدوير).
- **سجل DS لا يُنشأ تلقائياً في المنطقة الأم:** عند التوقيع يكتب الـ Server ملفاً يبدأ اسمه بـ `dsset-` متبوعاً باسم المنطقة في مجلد DNS (`%SystemRoot%\System32\dns\`)، يحوي سجلات DS لتُضاف يدوياً في المنطقة الأم (أو تُرسل للمسجل في المناطق العامة).

**مرتكزات الثقة (Trust anchors):** التحقق تقوم به DNS Servers **غير الموثوقة (Non-authoritative)** للمنطقة، أي التي تحل اسمها عودياً؛ والـ Server الذي يستضيف المنطقة يجيب من بياناته ولا يحتاج مرتكز ثقة لها. ولكي يتحقق الـ Server غير الموثوق، يجب أن يثق بمفتاح المنطقة العام (أو بسلسلة تبدأ من الـ Root). في الشبكة الداخلية التي لا ترتبط بالـ Root العام، يُوزع **مرتكز الثقة** (DNSKEY أو DS للمنطقة) إلى هذه الـ Servers. ويستطيع Windows توزيعه عبر AD: على الـ Domain Controllers تُخزن مرتكزات الثقة في قسم الـ Forest فتصل إلى كل الـ Domain Controllers في الـ Forest، لكن التوزيع **غير مفعل افتراضياً** (`DistributeTrustAnchor` قيمته None) ويُفعل بـ `-DistributeTrustAnchor DnsKey`. وعلى الـ Servers المستقلة تُحفظ في الملف `TrustAnchors.dns`. وتظهر في Container **Trust Points** في وحدة DNS.

**دور الـ Clients ونقطة جوهرية في الامتحان:** Windows Client **محلل جذعي لا يتحقق بنفسه (Non-validating stub resolver)**؛ DNS Server هو من يتحقق. يخبر الـ Server الـ Client بنجاح التحقق عبر بت **AD (Authenticated Data)**. ولإلزام الـ Client بأن يقبل فقط الإجابات التي تحقق منها الـ Server لنطاق معين يُستخدم **جدول Policy حل الأسماء (Name Resolution Policy Table — NRPT)**، ويوزع عادة عبر Group Policy: **Computer Configuration > Policies > Windows Settings > Name Resolution Policy**. وإذا فشل التحقق، يرد الـ Server بـ SERVFAIL ولا يحصل الـ Client على الإجابة.

**إلغاء التوقيع:** `Invoke-DnsServerZoneUnsign`، مع ضرورة إزالة سجل DS من المنطقة الأم أولاً، وإلا اعتُبرت المنطقة مزيفة لدى المحللات المتحققة.

#### مثال عملي

توقيع `corp.example.com` بالإعدادات الموصى بها، وتوزيع مرتكز الثقة عبر AD، وإلزام الـ Clients بالتحقق. الـ Server المتحقق هنا `RDNS01`: DNS Server على Domain Controller في Domain آخر من الـ Forest نفسها (`emea.corp.example.com`) **لا يستضيف** المنطقة `corp.example.com` بل يحل أسماءها عودياً، ويسأله Clients الفرع:

```powershell
Invoke-DnsServerZoneSign -ZoneName 'corp.example.com' -SignWithDefault -Force -ComputerName DC01
Set-DnsServerDnsSecZoneSetting -ZoneName 'corp.example.com' -DistributeTrustAnchor 'DnsKey' -ComputerName DC01

Get-DnsServerDnsSecZoneSetting -ZoneName 'corp.example.com' -ComputerName DC01 |
    Select-Object ZoneName, KeyMasterServer, DenialOfExistence, DistributeTrustAnchor
Get-DnsServerSigningKey -ZoneName 'corp.example.com' -ComputerName DC01 |
    Select-Object KeyType, CryptoAlgorithm, KeyLength, RolloverPeriod
```

مخرجات تمثيلية:

```text
ZoneName          KeyMasterServer        DenialOfExistence DistributeTrustAnchor
--------          ---------------        ----------------- ---------------------
corp.example.com  dc01.corp.example.com  NSec3             {DnsKey}

KeyType           CryptoAlgorithm KeyLength RolloverPeriod
-------           --------------- --------- --------------
KeySigningKey     RsaSha256       2048      755.00:00:00
ZoneSigningKey    RsaSha256       1024      90.00:00:00
```

التحقق من التوقيع ومن صحة الإجابة:

```powershell
Resolve-DnsName app01.corp.example.com -Server RDNS01 -DnssecOk
Get-DnsServerTrustAnchor -Name 'corp.example.com' -ComputerName RDNS01
```

قاعدة NRPT (تُوزع عادة بـ GPO؛ هنا للاختبار المحلي):

```powershell
Add-DnsClientNrptRule -Namespace '.corp.example.com' -DnsSecEnable -DnsSecValidationRequired
Get-DnsClientNrptPolicy
```

```mermaid
sequenceDiagram
    participant C as عميل Windows (NRPT يطلب التحقق)
    participant R as RDNS01 (خادم DNS متحقق غير موثوق للمنطقة)
    participant K as DC01 (يستضيف المنطقة الموقعة corp.example.com)
    C->>R: A app01.corp.example.com؟ (DO bit)
    R->>K: الاستعلام مع طلب DNSSEC
    K-->>R: A + RRSIG ثم DNSKEY + RRSIG
    R->>R: التحقق باستخدام مرتكز الثقة الموزع عبر AD
    alt التوقيع صحيح
        R-->>C: الإجابة مع بت AD
    else التوقيع غير صحيح أو منتهٍ
        R-->>C: SERVFAIL
    end
```

#### الأخطاء الشائعة

- **الظن أن DNSSEC يشفر حركة DNS**؛ هو يوقع فقط.
- **توقيع منطقة فرعية دون إضافة سجل DS في المنطقة الأم** فلا تكتمل سلسلة الثقة للمحللات التي تبدأ من الأم.
- **إلغاء توقيع منطقة مع ترك DS في الأم** فتفشل كل الإجابات لدى المحللات المتحققة.
- **عدم توزيع مرتكز الثقة** (التوزيع غير مفعل افتراضياً)، فلا تستطيع DNS Servers غير الموثوقة للمنطقة التحقق منها ولا تضع بت AD.
- **تطبيق NRPT يطلب التحقق قبل أن تصبح الـ Servers قادرة عليه**، فيفقد الـ Clients حل الأسماء في ذلك النطاق.
- **إهمال تزامن الوقت**: التوقيعات لها فترة صلاحية، وانحراف الساعة الكبير يجعلها تبدو منتهية أو لم تبدأ.

#### استكشاف الأعطال

1. `Resolve-DnsName <name> -DnssecOk -Server <dns>`: هل تظهر سجلات RRSIG؟ وهل يرجع SERVFAIL؟
2. `Get-DnsServerTrustAnchor` على الـ Server المتحقق: هل مرتكز الثقة موجود وحالته صالحة؟
3. `Get-DnsServerDnsSecZoneSetting` و`Get-DnsServerSigningKey`: من Key Master؟ وهل مفاتيح التدوير في حالة سليمة؟
4. على الـ Client: `Get-DnsClientNrptPolicy` لمعرفة القواعد النافذة فعلاً، و`gpresult` للتحقق من وصول GPO.
5. سجل **DNS Server** في Event Viewer يبين فشل التوقيع أو التدوير، وتحقق من وقت الـ Servers بـ `w32tm /query /status`.

#### نقاط مهمة للامتحان

- DNSSEC يوفر **الأصالة والسلامة**، لا السرية.
- السجلات: **RRSIG** و**DNSKEY** و**DS** و**NSEC/NSEC3**؛ وNSEC3 يمنع تعداد المنطقة وهو الافتراضي في Windows.
- **KSK** يوقع DNSKEY (تدوير افتراضي 755 يوماً)، و**ZSK** يوقع المنطقة (90 يوماً)؛ وDS في الأم بصمة KSK.
- **Key Master** Server واحد يدير المفاتيح؛ ومرتكزات الثقة يحتاجها الـ Server **غير الموثوق** الذي يتحقق، ويمكن توزيعها عبر AD (`-DistributeTrustAnchor DnsKey`، وليس افتراضياً).
- الـ Client **لا يتحقق بنفسه**؛ **NRPT** (عبر GPO) يلزمه بقبول الإجابات المتحقق منها فقط.

#### أسئلة مراجعة

1. مدير أمن يقول إن توقيع المنطقة بـ DNSSEC سيمنع المتنصت من معرفة الأسماء التي يستعلم عنها الموظفون. هل هذا صحيح؟
   <details><summary>الإجابة</summary>لا. DNSSEC يوقع الإجابات لإثبات أصالتها وسلامتها، ولا يشفر الاستعلامات أو الإجابات.</details>
2. وقعت المنطقة على DC01، لكن RDNS01 (DNS Server على Domain Controller في Domain آخر من الـ Forest، لا يستضيف المنطقة) لا يرجع بت AD عند الاستعلام عن سجلاتها. ما الإعداد الناقص المرجح؟
   <details><summary>الإجابة</summary>توزيع مرتكز الثقة: `Set-DnsServerDnsSecZoneSetting -DistributeTrustAnchor DnsKey` لتوزيعه عبر AD (قسم الـ Forest) على الـ Domain Controllers الأخرى، فيتمكن RDNS01 من التحقق. التوزيع غير مفعل افتراضياً.</details>
3. لماذا لا يحتاج تدوير ZSK تحديث المنطقة الأم بينما يحتاجه تدوير KSK؟
   <details><summary>الإجابة</summary>لأن سجل DS في الأم بصمة لمفتاح KSK فقط. ZSK موقع بـ KSK داخل المنطقة، فتغييره لا يمس الأم.</details>
4. بعد تطبيق NRPT يطلب التحقق لـ `.corp.example.com`، صار الـ Clients لا يحلون أسماء المنطقة إطلاقاً. ما الاحتمالان الأرجح؟
   <details><summary>الإجابة</summary>إما أن DNS Servers التي يسألها الـ Clients لا تملك مرتكز الثقة فلا تتحقق ولا تضع بت AD، أو أن التحقق يفشل (توقيعات منتهية أو مشكلة وقت) فيرجع الـ Server SERVFAIL.</details>
5. ما الملف الذي تعطيه لمسؤول المنطقة الأم بعد توقيع منطقتك الفرعية، وماذا يحوي؟
   <details><summary>الإجابة</summary>ملف `dsset-<zone>.` في مجلد DNS، ويحوي سجلات DS (بصمة KSK) ليضيفها في المنطقة الأم فتكتمل سلسلة الثقة.</details>

#### اللابات وبنك الأسئلة

- [Lab 03-01: مناطق DNS والنقل الآمن والتوجيه الشرطي وDNSSEC](../../../windows-server/03-network-services/01-dns-server/labs/win-lab-03-01-dns-zones-dnssec/README.md) — المستوى الأساسي.
- [Lab 03-01-03: البحث عن أعطال حل الأسماء — بما فيها DNSSEC](../../../windows-server/03-network-services/01-dns-server/labs/win-lab-03-01-03-dns-resolution-failure-hunt/README.md) — المستوى المتقدم.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/az-802/4.1.f.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).
- [وحدة 03-01: DNS Server](../../../windows-server/03-network-services/01-dns-server/README.md) للشرح بالإنجليزية.
- Labs إضافية لهذا الموضوع: [WIN 03-01-04](../../../windows-server/03-network-services/01-dns-server/labs/win-lab-03-01-04-dnssec-signing-validation-nrpt/README.md) (متوسط).

<a id="topic-4.2.a"></a>
### 4.2.a — تنفيذ دور خادم DHCP وإعداده (Implement and configure the Dynamic Host Configuration Protocol (DHCP) server role)

#### الشرح

يبدأ الهدف 4.2 «إدارة عناوين IP في السيناريوهات المحلية والهجينة» بدور **DHCP Server**. يمنح **DHCP** الأجهزة عنوان IP والـ Subnet Mask والـ Default Gateway وDNS Servers وغيرها تلقائياً، لمدة محددة تسمى **مدة التأجير (Lease duration)**.

**عملية DORA:** يعمل DHCPv4 فوق UDP: الـ Client على الـ Port **68** والـ Server على **67**.

1. **Discover:** Broadcast من الـ Client (لا عنوان له بعد) يبحث عن Server.
2. **Offer:** الـ Server يعرض عنواناً وإعدادات.
3. **Request:** الـ Client يطلب العنوان المعروض (بثاً، ويذكر معرف الـ Server الذي اختاره ليعرف الآخرون أن عرضهم رُفض).
4. **Acknowledge:** الـ Server يؤكد، فيبدأ التأجير.

**التجديد:** عند **T1 = 50%** من مدة التأجير يحاول الـ Client التجديد مباشرة (Unicast) مع الـ Server نفسه، وعند **T2 = 87.5%** يبث طلب إعادة الربط (Rebind) لأي Server. وعند انتهاء المدة دون تجديد يتخلى عن العنوان. والمدة الافتراضية في نطاقات Windows **8 أيام**.

**الـ Relay Agent (DHCP relay):** الـ Broadcast لا يعبر الموجهات، فإما DHCP Server في كل Subnet، وإما **Relay Agent** على الموجه أو Switch الطبقة الثالثة (`ip helper-address` في Cisco) أو دور **DHCP Relay Agent** في RRAS على Windows. الـ Agent يحول الـ Broadcast إلى رسالة موجهة للـ Server ويضع في حقل **giaddr** عنوان الـ Interface التي وصل عليها الـ Broadcast، **والـ Server يختار النطاق (Scope) الذي تقع فيه giaddr**. لذا فـ Relay Agent خاطئ يعني نطاقاً خاطئاً أو لا عرض.

**التثبيت والتفويض (Authorization):**

- يُثبت الدور بـ `Install-WindowsFeature DHCP -IncludeManagementTools`، ثم «إكمال إعداد DHCP» الذي ينشئ المجموعتين المحليتين **DHCP Administrators** و**DHCP Users** (`Add-DhcpServerSecurityGroup`).
- في بيئة AD يجب **تفويض** DHCP Server في AD قبل أن يؤجر أي عنوان، وهذا يحتاج عضوية **Enterprise Admins** أو تفويض صلاحية مكافئة على Container `NetServices` في قسم الإعداد (Configuration). الـ Server المنضم إلى الـ Domain وغير المفوض لا يؤجر عناوين، وهذه حماية من **DHCP Servers المارقة (Rogue DHCP)**.
- DHCP Server في **مجموعة عمل** لا يحتاج تفويضاً، لكنه يتوقف عن التأجير إذا اكتشف Server مفوضاً في الشبكة نفسها.

**مستويات الخيارات (Options) وأسبقيتها:** الأكثر تحديداً يغلب: **الحجز (Reservation) ← Policy على مستوى النطاق ← النطاق ← Policy على مستوى الـ Server ← الـ Server**. أشهر الخيارات: **003** الـ Gateway (Router)، و**006** DNS Servers، و**015** لاحقة DNS، و**042** NTP Servers، و**066/067** للإقلاع الشبكي القديم.

**Policies DHCP (DHCP policies):** منذ Windows Server 2012 تعطي عناوين أو خيارات مختلفة حسب معايير مثل **Vendor Class** و**User Class** وعنوان MAC (يدعم الـ Prefix مع `*`) ومعرف الـ Client وFQDN ومعلومات الـ Relay Agent (Option 82). مثال: إعطاء الهواتف الشبكية مدى عناوين وخيار TFTP خاصاً بها.

**تسجيل DNS الديناميكي:** افتراضياً يسجل الـ Client الحديث سجل A بنفسه ويسجل الـ Server سجل PTR. ويمكن ضبط الـ Server ليسجل الاثنين «دائماً»، وليحذف السجلات عند انتهاء التأجير، وليسجل للـ Clients القدامى. ومع المناطق الآمنة يُضبط **حساب مخصص لتسجيل DNS** (`Set-DhcpServerDnsCredential`) حتى لا تُملك السجلات باسم حساب كمبيوتر DHCP Server، وهو مهم جداً عندما يكون DHCP على Domain Controller.

**قاعدة البيانات والسجلات:** قاعدة البيانات في `%SystemRoot%\System32\dhcp\dhcp.mdb`، ويأخذ الـ Server Backup تلقائية كل 60 دقيقة إلى `dhcp\backup`، وسجلات التدقيق اليومية `DhcpSrvLog-<يوم>.log` في المجلد نفسه. والنسخ اليدوي بـ `Export-DhcpServer` (لإعادة البناء أو النقل).

**DHCPv6:** يعمل على UDP 546 (الـ Client) و547 (الـ Server). يعتمد الـ Client أولاً على **إعلانات الموجه (Router Advertisements)**: البت **M** يعني «احصل على العنوان من DHCPv6» (Stateful)، والبت **O** يعني «احصل على الخيارات فقط» (Stateless). و**DHCPv6 لا يعطي الـ Default Gateway أبداً**؛ الـ Gateway دائماً من إعلان الموجه.

**الحالة الهجينة:** داخل الشبكات الافتراضية في Azure يتولى Azure نفسه توزيع العناوين عبر DHCP خاص بالمنصة حسب إعداد بطاقة الشبكة، ولا يُستخدم دور DHCP Server في Windows لخدمة أجهزة Azure. فـ DHCP Server الخاص بك يخدم الـ LANs والفروع، حتى لو كان هو نفسه جهازاً في Azure يصل إليه الـ Relay Agents المحليون عبر VPN أو ExpressRoute.

#### مثال عملي

تثبيت DHCP على `SRV-DHCP01` (`10.0.100.21`)، وتفويضه، وضبط خيارات الـ Server وتسجيل DNS بحساب مخصص، ثم Policy للهواتف:

```powershell
Install-WindowsFeature -Name DHCP -IncludeManagementTools
Add-DhcpServerSecurityGroup
Restart-Service DHCPServer
Add-DhcpServerInDC -DnsName 'srv-dhcp01.corp.example.com' -IPAddress 10.0.100.21
Get-DhcpServerInDC

Set-DhcpServerv4OptionValue -DnsServer 10.0.100.10,10.0.100.11 -DnsDomain 'corp.example.com'
Set-DhcpServerv4DnsSetting -DynamicUpdates Always -DeleteDnsRROnLeaseExpiry $true
Set-DhcpServerDnsCredential -Credential (Get-Credential 'CORP\svc-dhcpdns')

# سياسة: الأجهزة التي يبدأ MAC لها بـ 00-1B-54 (هواتف) تحصل على خيار DNS لاحقة خاصة
Add-DhcpServerv4Policy -Name 'IP-Phones' -Condition OR -MacAddress 'EQ,001B54*' -ScopeId 10.0.10.0
Set-DhcpServerv4OptionValue -ScopeId 10.0.10.0 -PolicyName 'IP-Phones' -DnsDomain 'voice.corp.example.com'
```

مخرجات تمثيلية:

```text
IPAddress            DnsName
---------            -------
10.0.100.21          srv-dhcp01.corp.example.com
```

```mermaid
sequenceDiagram
    participant C as عميل VLAN 10
    participant R as موجه 10.0.10.1 (ip helper-address)
    participant S as SRV-DHCP01 10.0.100.21
    C->>R: DHCPDISCOVER (بث، UDP 68→67)
    R->>S: Discover موجه، giaddr = 10.0.10.1
    S->>S: اختيار النطاق 10.0.10.0/24 حسب giaddr
    S-->>R: DHCPOFFER 10.0.10.120
    R-->>C: Offer
    C->>R: DHCPREQUEST (بث)
    R->>S: Request
    S-->>R: DHCPACK (8 أيام، خيارات 3 و6 و15)
    R-->>C: Ack
    Note over C,S: T1 = 50% تجديد مباشر — T2 = 87.5% إعادة ربط بالبث
```

#### الأخطاء الشائعة

- **عدم تفويض الـ Server في AD** فيبقى الدور يعمل ظاهرياً دون تأجير أي عنوان.
- **محاولة التفويض بحساب Domain Admins فقط** في Forest متعددة الـ Domains؛ التفويض يحتاج Enterprise Admins أو صلاحية مفوضة.
- **نسيان الـ Relay Agent** في Subnet جديدة، فتحصل أجهزتها على عناوين APIPA.
- **ضبط خيار الـ Gateway 003 على مستوى الـ Server** فتأخذ كل النطاقات Gateway شبكة واحدة؛ الـ Gateway تُضبط على مستوى النطاق.
- **تشغيل DHCP على Domain Controller دون حساب مخصص لتسجيل DNS**، فتُملك السجلات بحساب الـ Domain Controller.
- **توقع أن DHCPv6 يعطي الـ Default Gateway**.

#### استكشاف الأعطال

1. الـ Client يحصل على `169.254.x.x` (APIPA): تحقق من تفويض الـ Server (`Get-DhcpServerInDC`)، ومن عمل الخدمة، ومن الـ Relay Agent، ومن أن النطاق مفعل وغير ممتلئ.
2. سجل **Microsoft-Windows-Dhcp-Server/Operational** وسجل System (مثل أحداث عدم التفويض)، وملفات `DhcpSrvLog`.
3. `Get-DhcpServerv4OptionValue -ScopeId 10.0.10.0 -All` لمعرفة الخيار النافذ ومن أي مستوى.
4. على الـ Client: `ipconfig /all` (DHCP Server، ووقت الحصول والانتهاء)، و`ipconfig /release` ثم `/renew`.
5. على الموجه: التحقق من عنوان المساعد (مثل `show ip interface` في Cisco) ومن الـ Interface الصحيحة.

#### نقاط مهمة للامتحان

- DORA على UDP **67/68**؛ T1 = **50%** وT2 = **87.5%**؛ والمدة الافتراضية للنطاق **8 أيام**.
- الـ Server في الـ Domain يجب **تفويضه في AD** (Enterprise Admins) وإلا لا يؤجر.
- الـ Relay Agent يملأ **giaddr**، والـ Server يختار النطاق حسبها.
- أسبقية الخيارات: الحجز ← Policy النطاق ← النطاق ← Policy الـ Server ← الـ Server.
- DHCPv6 على UDP 546/547، ولا يعطي الـ Gateway؛ البتان M وO في إعلان الموجه يحددان الوضع.
- قاعدة البيانات `dhcp.mdb` وBackup تلقائي كل 60 دقيقة.

#### أسئلة مراجعة

1. ثبّتّ دور DHCP على Server عضو في الـ Domain، وأنشأت نطاقاً مفعلاً، لكن لا يحصل أي Client على عنوان، وفي سجل النظام حدث عن عدم التفويض. ما الحل؟
   <details><summary>الإجابة</summary>تفويض الـ Server في AD بـ `Add-DhcpServerInDC` أو من وحدة DHCP بحساب عضو في Enterprise Admins (أو له صلاحية مفوضة)، ثم الانتظار قليلاً أو إعادة تشغيل الخدمة.</details>
2. Subnet جديدة `10.0.40.0/24` خلف موجه، والنطاق موجود على الـ Server، لكن الـ Clients يحصلون على 169.254.x.x. ما المرجح؟
   <details><summary>الإجابة</summary>لا يوجد Relay Agent (`ip helper-address`) على Interface الموجه في تلك الشبكة، فلا يصل الـ Broadcast إلى الـ Server.</details>
3. ضبطت الخيار 006 على مستوى الـ Server بعنوانين، وعلى نطاق VLAN 20 بعنوان مختلف، وعلى حجز طابعة في ذلك النطاق بعنوان ثالث. ماذا تأخذ الطابعة؟
   <details><summary>الإجابة</summary>قيمة الحجز، لأن الحجز أكثر المستويات تحديداً ويتقدم على النطاق والـ Server.</details>
4. متى يحاول الـ Client لأول مرة تجديد تأجير مدته 8 أيام، ومع من؟
   <details><summary>الإجابة</summary>عند T1 = 50% أي بعد 4 أيام، برسالة مباشرة إلى الـ Server الذي أجّره. فإن فشل حتى T2 = 87.5% (7 أيام) يبث طلب إعادة الربط لأي Server.</details>
5. لماذا يُنصح بحساب مخصص لتسجيل DNS عند تشغيل DHCP على Domain Controller؟
   <details><summary>الإجابة</summary>لأن الـ Server دون حساب مخصص يسجل السجلات بهوية حساب كمبيوتر الـ Domain Controller الذي يملك صلاحيات واسعة على كائنات DNS في AD، فيصبح مالك السجلات ومن الممكن استغلال ذلك؛ الحساب المخصص منخفض الصلاحية يحل المشكلة.</details>

#### اللابات وبنك الأسئلة

- [Lab 03-02: DHCP Failover مع Cisco Relay Agent وIPAM](../../../windows-server/03-network-services/02-dhcp-and-ipam/labs/win-lab-03-02-dhcp-failover/README.md) — المستوى الأساسي.
- [Lab 03-02-02: تصميم DHCP متعدد النطاقات بالـ Policies والنطاق الفائق والحجوزات وترحيل DHCPv6](../../../windows-server/03-network-services/02-dhcp-and-ipam/labs/win-lab-03-02-02-dhcp-multiscope-policies-ipv6/README.md) — المستوى المتوسط.
- [Lab 03-02-03: استعادة حالة Failover وإعادة بناء الشريك واحتواء DHCP المارق](../../../windows-server/03-network-services/02-dhcp-and-ipam/labs/win-lab-03-02-03-dhcp-failover-recovery-rogue/README.md) — المستوى المتقدم.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/az-802/4.2.a.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).
- [وحدة 03-02: DHCP وIPAM](../../../windows-server/03-network-services/02-dhcp-and-ipam/README.md) للشرح بالإنجليزية.
- الـ Relay Agent من جهة الموجه: [كتاب CCNA — القسم 4.6](../ccna-200-301-v1.1/04-ip-services.md#topic-4.6).

<a id="topic-4.2.b"></a>
### 4.2.b — استكشاف أعطال عناوين IP في البيئات الهجينة (Troubleshoot IP addressing in hybrid environments)

#### الشرح

ضمن الهدف 4.2، يجمع هذا الموضوع أعطال العناوين التقليدية في الـ LAN مع قواعد العناوين الخاصة بالشبكات الافتراضية في Azure، لأن كثيراً من أعطال البيئة الهجينة سببه أن المسؤول يطبق عادات الـ LAN في Azure.

**أعطال العناوين في الـ LAN:**

| العرض | المعنى والأسباب |
|---|---|
| عنوان **169.254.x.x** (APIPA) | الـ Client لم يصل إلى أي DHCP Server: Server غير مفوض، أو خدمة متوقفة، أو Relay Agent ناقص، أو نطاق ممتلئ أو معطل، أو Port Switch في VLAN خاطئة |
| تعارض عناوين (Duplicate IP) | عنوان ثابت داخل مدى النطاق دون استثناء، أو اثنان من الـ Servers DHCP مستقلان يوزعان المدى نفسه. يظهر في Windows كحدث تعارض، ويصبح العنوان في الحالة **Duplicate** في `Get-NetIPAddress` |
| عنوان صحيح لكن لا اتصال خارج الشبكة | Gateway (خيار 003) خاطئة أو ناقصة، أو Mask خاطئ |
| يحل الأسماء الخارجية ولا يحل الداخلية | DNS Servers خاطئة في الخيار 006 أو مضبوطة يدوياً |
| عنوان من Subnet خاطئة | Relay Agent على Interface خاطئة، أو giaddr من عنوان ثانوي، أو جهاز في VLAN خاطئة |

**قواعد العناوين في الشبكات الافتراضية في Azure:**

- مساحة عناوين الشبكة الافتراضية (Address space) تكون عادةً من نطاقات RFC 1918 الخاصة، وتُقسّم إلى Subnets.
- **Azure يحجز 5 عناوين في كل Subnet:** عنوان الشبكة (`.0`)، والـ Default Gateway (`.1`)، وعنوانين لربط DNS في Azure (`.2` و`.3`)، وعنوان الـ Broadcast الأخير. فالـ Subnet `/27` (32 عنواناً) تعطي **27** عنواناً قابلاً للاستخدام، و`/24` تعطي **251**. وأصغر Subnet مدعومة لـ IPv4 هي `/29` (3 عناوين قابلة للاستخدام فقط).
- العنوان الخاص لجهاز Azure يُحدد في **بطاقة الشبكة (NIC)** في Azure: **Dynamic** (الافتراضي؛ يختار Azure عنواناً متاحاً من الـ Subnet، عادةً التالي في التسلسل دون ضمان، ولا تتحكم أنت في قيمته، ويُحرر إذا حُذفت البطاقة أو نُقلت إلى Subnet أخرى) أو **Static** (عنوان تختاره أنت ويبقى ثابتاً حتى تغيره أو تُحذف البطاقة). ويحصل عليه نظام التشغيل عبر DHCP الخاص بـ Azure. **لا يُضبط عنوان ثابت داخل Windows**؛ قد يفقد الجهاز الاتصال تماماً.
- **لا يمكن التوجيه بين شبكتين متداخلتين في العناوين**: إذا كانت `10.0.0.0/16` مستخدمة في المقر وفي الشبكة الافتراضية معاً، لن يعرف أي طرف أين يوجه الـ Packets. ولا يُسمح أصلاً بـ Peering بين شبكتين افتراضيتين متداخلتين، ومع VPN لا يحل الأمر إلا الـ NAT (NAT، تدعمها VPN Gateway في Azure في بعض الوحدات) كحل استثنائي. هذا أهم قرار تخطيط في البيئة الهجينة، ويجب حجز مساحة عناوين لـ Azure مسبقاً (ويمكن تتبعها بـ IPAM).
- شبكة الـ Gateway لـ VPN أو ExpressRoute يجب أن يكون اسمها **`GatewaySubnet`** بالضبط.
- لا يدعم Azure الـ Broadcast ولا ARP المجاني (Gratuitous ARP) بالطريقة المحلية، فلا تعمل حلول تعتمد عليهما (مثل بعض أنظمة العنقدة القديمة بعناوين عائمة) دون Load Balancer.

**أدوات Azure لاستكشاف الأعطال (Network Watcher وغيرها):**

| الأداة | تجيب عن سؤال |
|---|---|
| **IP flow verify** | هل تسمح NSG بهذه الـ Packet (مصدر، وجهة، Port، بروتوكول)؟ ومن أي قاعدة؟ |
| **Next hop** | إلى أين تذهب الـ Packet من هذا الجهاز (الإنترنت، VPN Gateway، VM، لا شيء)؟ |
| **Effective routes** | الـ Routing Table الفعلي لبطاقة الشبكة، بما فيه المسارات المتعلمة عبر BGP من المقر |
| **Effective security rules** | قواعد NSG المجمعة النافذة على البطاقة |
| **Connection troubleshoot** | اختبار اتصال من جهاز إلى وجهة مع تحديد مكان الانقطاع |

**أعطال هجينة نموذجية:** جهاز Azure لا يصل إلى المقر لأن مسار المقر غير معلن في الـ Gateway أو لأن مساحة العناوين المحلية في **Local network gateway** لا تشمل الشبكة المطلوبة؛ أو Server محلي لا يصل إلى Azure لأن الـ Routing Table المحلي أو الـ Firewall لا يرسل مساحة الشبكة الافتراضية إلى جهاز VPN؛ أو تداخل العناوين؛ أو جهاز Azure فقد الاتصال بعد ضبط عنوان يدوي داخل Windows.

#### مثال عملي

**1) حساب العناوين القابلة للاستخدام في شبكات Azure الفرعية** (تحقق منها بـ Python):

| الـ Prefix | إجمالي العناوين | المحجوز في Azure | القابل للاستخدام | أول عنوان قابل للتخصيص |
|---|---|---|---|---|
| `/29` | 8 | 5 | 3 | `.4` |
| `/27` | 32 | 5 | 27 | `.4` |
| `/26` | 64 | 5 | 59 | `.4` |
| `/24` | 256 | 5 | 251 | `.4` |

مثلاً في `10.100.1.0/27`: المحجوز `10.100.1.0` و`.1` و`.2` و`.3` و`10.100.1.31`، فأول عنوان قابل للتخصيص هو `10.100.1.4` (والعنوان الديناميكي ليس بالضرورة الأول).

**2) Server في المقر لا يصل إلى `AZAPP01` (`10.100.3.4`):**

```powershell
# على الخادم المحلي
Get-NetIPConfiguration | Select-Object InterfaceAlias, IPv4Address, IPv4DefaultGateway, DNSServer
Test-NetConnection 10.100.3.4 -Port 443
Find-NetRoute -RemoteIPAddress 10.100.3.4 | Select-Object -Last 1 | Format-List NextHop, InterfaceAlias
```

```bash
# في Azure: هل تسمح NSG بالحزمة الواردة من المقر؟ وما المسار الفعلي للعودة؟
az network watcher test-ip-flow --resource-group rg-app --vm AZAPP01 --direction Inbound \
  --protocol TCP --local 10.100.3.4:443 --remote 10.0.10.25:50000

az network nic show-effective-route-table --resource-group rg-app --name azapp01-nic -o table
```

مخرجات تمثيلية للـ Routing Table الفعلي:

```text
Source                 State    Address Prefix    Next Hop Type          Next Hop IP
---------------------  -------  ----------------  ---------------------  -------------
Default                Active   10.100.0.0/16     VnetLocal
VirtualNetworkGateway  Active   10.0.0.0/16       VirtualNetworkGateway  198.51.100.20
Default                Active   0.0.0.0/0         Internet
```

إذا لم يظهر مسار `10.0.0.0/16` نحو `VirtualNetworkGateway`، فالمشكلة في تعريف شبكات المقر على الـ Gateway أو في BGP، لا في الـ Server.

```mermaid
flowchart TD
    A["عطل عنوان في بيئة هجينة"] --> B{"أين الجهاز؟"}
    B -- "محلي" --> C{"169.254.x.x؟"}
    C -- نعم --> C1["DHCP: تفويض، خدمة، ترحيل، نطاق ممتلئ، VLAN"]
    C -- لا --> C2{"البوابة وDNS صحيحان؟"}
    C2 -- لا --> C3["خيارات 003/006 أو إعداد يدوي خاطئ"]
    C2 -- نعم --> C4["التوجيه المحلي إلى VPN والجدار الناري"]
    B -- "Azure" --> D{"عنوان مضبوط يدوياً داخل Windows؟"}
    D -- نعم --> D1["أعده إلى DHCP واضبط Static في NIC"]
    D -- لا --> D2["Effective routes وIP flow verify وNext hop"]
    D2 --> D3{"مساحات متداخلة؟"}
    D3 -- نعم --> D4["إعادة تخطيط العناوين"]
```

#### الأخطاء الشائعة

- **حساب العناوين القابلة للاستخدام في Azure بطريقة الـ LANs** (طرح 2 فقط) فينفد المدى قبل المتوقع.
- **ضبط عنوان ثابت داخل نظام تشغيل جهاز Azure** فيفقد الاتصال.
- **اختيار مساحة عناوين للشبكة الافتراضية تتداخل مع شبكة فرع** ثم اكتشاف ذلك عند إنشاء VPN.
- **ترك عنوان الجهاز Dynamic** في Azure لـ Server تعتمد عليه إعدادات أخرى (مثل Domain Controller يُشار إليها في DNS الشبكة الافتراضية)، بدلاً من تثبيته Static في NIC حتى تكون قيمته معروفة مسبقاً ولا تتغير عند نقل البطاقة إلى Subnet أخرى أو إعادة إنشائها.
- **نسيان تحديث شبكات المقر في Local network gateway** بعد إضافة Subnet محلية جديدة.
- **إلقاء اللوم على NSG** دون فحص التوجيه الفعلي، أو العكس.

#### استكشاف الأعطال

1. على أي جهاز Windows: `ipconfig /all` و`Get-NetIPConfiguration`، وابحث عن APIPA أو Gateway أو DNS خاطئة.
2. التعارض: `Get-NetIPAddress | Where-Object AddressState -eq 'Duplicate'`، و`Get-NetNeighbor` (أو `arp -a`) لمعرفة عنوان MAC الذي يحمل العنوان.
3. على DHCP Server: `Get-DhcpServerv4ScopeStatistics` للامتلاء، وتفعيل **اكتشاف التعارض** مؤقتاً (`Set-DhcpServerSetting -ConflictDetectionAttempts 2`) حتى يختبر الـ Server العنوان بـ ping قبل عرضه.
4. في Azure: Effective routes ثم IP flow verify ثم Next hop ثم Connection troubleshoot بالترتيب.
5. التداخل: قارن مساحات العناوين في المقر والشبكات الافتراضية وجميع الشبكات المتصلة (Peering) قبل أي ربط، ويفيد IPAM في تتبعها.

#### نقاط مهمة للامتحان

- **169.254.x.x** = لا وصول إلى DHCP.
- Azure يحجز **5 عناوين** في كل Subnet: `.0` و`.1` و`.2` و`.3` والأخير؛ `/27` = 27 قابلاً للاستخدام.
- العنوان الخاص لجهاز Azure يُضبط **Static أو Dynamic في NIC**، ولا يُضبط يدوياً داخل Windows.
- **لا يمكن وصل مساحات عناوين متداخلة** عبر VPN أو ExpressRoute أو Peering.
- أدوات Network Watcher: **IP flow verify** وNext hop وEffective routes وEffective security rules وConnection troubleshoot.

#### أسئلة مراجعة

1. تحتاج Subnet في Azure لـ 28 جهازاً. هل تكفي `/27`؟
   <details><summary>الإجابة</summary>لا. `/27` فيها 32 عنواناً يحجز Azure منها 5، فيبقى 27 فقط. تحتاج `/26` (59 عنواناً قابلاً للاستخدام).</details>
2. مسؤول ضبط عنواناً ثابتاً داخل Windows على جهاز Azure بالعنوان نفسه الذي يعطيه Azure، وبعد أسابيع فقد الجهاز الاتصال بعد تغيير في بطاقة الشبكة. ما الدرس؟
   <details><summary>الإجابة</summary>العنوان في أجهزة Azure يُدار من Azure. يجب ترك Windows على DHCP وضبط العنوان Static في إعدادات NIC في Azure، فأي تغيير في Azure ينعكس تلقائياً على الضيف.</details>
3. تريد ربط فرع جديد مساحته `10.100.0.0/16` بشبكة Azure الافتراضية `10.100.0.0/16`. ما المشكلة وما الحل؟
   <details><summary>الإجابة</summary>تداخل العناوين يمنع التوجيه بين الطرفين. الحل إعادة ترقيم أحدهما (غالباً الأسهل تغيير الشبكة الافتراضية الجديدة قبل وضع أحمال عليها)، أو حلول ترجمة عناوين معقدة كحل مؤقت.</details>
4. جهاز Azure لا يستقبل اتصالات من المقر على الـ Port 443. ما أول أداتين تستخدمهما في Azure؟
   <details><summary>الإجابة</summary>IP flow verify لمعرفة هل تمنع NSG الـ Packet ومن أي قاعدة، وEffective routes للتأكد من أن مسار العودة إلى شبكة المقر يمر عبر VPN Gateway.</details>
5. عدد من الـ Clients في الطابق الثالث حصلوا على 169.254.x.x بينما باقي المبنى يعمل. ما أسرع اختبارين؟
   <details><summary>الإجابة</summary>فحص إحصاءات النطاق الخاص بشبكة الطابق (`Get-DhcpServerv4ScopeStatistics`) لمعرفة هل امتلأ، وفحص عنوان المساعد على Interface الموجه لتلك الشبكة (أو VLAN Ports الـ Switch).</details>

#### اللابات وبنك الأسئلة

- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/az-802/4.2.b.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).
- [وحدة 03-02: DHCP وIPAM](../../../windows-server/03-network-services/02-dhcp-and-ipam/README.md) — أقرب وحدة، وفيها جدول أعطال DHCP وIPAM لتتبع مساحات العناوين.
- [Lab 03-02-03: استعادة حالة Failover واحتواء DHCP المارق](../../../windows-server/03-network-services/02-dhcp-and-ipam/labs/win-lab-03-02-03-dhcp-failover-recovery-rogue/README.md) — المستوى المتقدم، للجزء المحلي من استكشاف الأعطال.
- القسم [4.1.d](#topic-4.1.d) لإعداد DNS في الشبكات الافتراضية.
- Labs إضافية لهذا الموضوع: [WIN 06-04-01](../../../windows-server/06-hybrid-and-azure/04-hybrid-networking/labs/win-lab-06-04-01-hybrid-dns-private-resolver-basics/README.md) (أساسي)، [WIN 06-04-02](../../../windows-server/06-hybrid-and-azure/04-hybrid-networking/labs/win-lab-06-04-02-rras-s2s-vpn-hybrid-dns/README.md) (متوسط)، [WIN 06-04-03](../../../windows-server/06-hybrid-and-azure/04-hybrid-networking/labs/win-lab-06-04-03-hybrid-dns-ip-fault-hunt/README.md) (متقدم).

<a id="topic-4.2.c"></a>
### 4.2.c — إنشاء نطاقات DHCP وإدارتها (Create and manage DHCP scopes)

#### الشرح

ضمن الهدف 4.2، **النطاق (Scope)** هو الوحدة الإدارية الأساسية في DHCP Server: مجموعة متصلة من العناوين لـ Subnet واحدة، مع إعداداتها. يحدد معرف النطاق (**ScopeId**) عنوان الشبكة، مثل `10.0.10.0`.

**مكونات النطاق:**

| المكون | الوصف |
|---|---|
| **المدى (Start/End range)** | أول وآخر عنوان يمكن تأجيره |
| **الـ Mask (Subnet mask)** | يحدد الـ Subnet، ولا يُغير بعد الإنشاء (يُعاد إنشاء النطاق لتغييره) |
| **الاستثناءات (Exclusion ranges)** | عناوين داخل المدى لا تُعرض أبداً (Servers، طابعات بعناوين ثابتة، الـ Gateway) |
| **مدة التأجير (Lease duration)** | الافتراضي **8 أيام** |
| **خيارات النطاق (Scope options)** | أهمها **003 Router** لأنه يختلف لكل شبكة |
| **الحجوزات (Reservations)** | عناوين ثابتة لأجهزة بعينها (القسم 4.2.d) |
| **الـ Policies** | مدى أو خيارات خاصة لفئة أجهزة داخل النطاق |
| **الحالة (State)** | **Active** أو **Inactive**؛ النطاق غير المفعل لا يؤجر |
| **تأخير العرض (Delay)** | تأخير بالمللي ثانية قبل إرسال Offer، يستخدم لجعل Server احتياطي يرد بعد الـ Server الأساسي في تصميم Split scope |

**اختيار مدة التأجير:** شبكة لاسلكية للزوار أو قاعة مؤتمرات بأجهزة متغيرة كثيراً: مدة قصيرة (ساعات) حتى تعود العناوين سريعاً. شبكة مكاتب ثابتة: أيام. لكن تذكر أن المدة القصيرة تزيد عدد رسائل التجديد، وتؤثر في إعدادات تنظيف DNS (القسم 4.1.b).

**أنواع النطاقات الأخرى:**

- **النطاق الفائق (Superscope):** يجمع عدة نطاقات تُخدم على **المقطع الفيزيائي نفسه**، عندما تحمل Interface الموجه عدة شبكات IP (عنوان أساسي وعناوين ثانوية) — ما يُسمى Multinet. يستخدم مثلاً عند امتلاء شبكة `/24` وإضافة شبكة ثانية على الـ VLAN نفسها دون إعادة ترقيم.
- **النطاق الـ Multicast (Multicast scope / MADCAP):** لتوزيع عناوين الـ Multicast من `224.0.0.0/4` على التطبيقات، ونادر الاستخدام.
- **نطاق DHCPv6:** يُعرف بـ Prefix مثل `2001:db8:0:10::/64` مع مدتين: المفضلة (Preferred lifetime) والصالحة (Valid lifetime).

**الاستخدام والإحصاءات:** `Get-DhcpServerv4ScopeStatistics` يعرض العناوين المستخدمة والمتاحة والمحجوزة والنسبة المئوية للاستخدام. وامتلاء النطاق يعني أن الأجهزة الجديدة ستحصل على APIPA، فراقبه وضع تنبيهاً عند نسبة عالية (مثلاً من خلال IPAM أو أداة مراقبة).

**النطاق ومسار الترحيل:** يختار الـ Server النطاق بناءً على **giaddr** (عنوان Interface الموجه)، أو على عنوان واجهته هو إن جاء الطلب من شبكته المباشرة. لذلك يجب أن يتطابق ScopeId مع شبكة الـ Interface التي عليها الـ Relay Agent.

**نقل النطاقات وتصديرها:** `Export-DhcpServer` و`Import-DhcpServer` ينقلان الإعداد (والتأجيرات إن طُلبت) لنطاقات محددة أو للـ Server كاملاً، وهي الطريقة المعتادة للترحيل إلى Server جديد.

**تصميم Split scope (80/20):** الأسلوب القديم للتكرار قبل DHCP Failover: اثنان من الـ Servers، كل منهما ينشئ النطاق نفسه، لكن يستثني الأول 20% من المدى ويستثني الثاني 80% منه، فلا يتداخلان. الثاني يرد متأخراً (Delay). العيب أن الـ Servers الاثنين لا يتبادلان معلومات التأجير، وإذا تعطل الأول لا يتوفر إلا 20% من العناوين. البديل الحديث هو DHCP Failover (القسم 4.2.e).

#### مثال عملي

شبكة الموظفين في الطابق الأول `10.0.20.0/24`، الـ Gateway `10.0.20.1`، والعناوين `.1`–`.9` مستخدمة لأجهزة الشبكة، و`.240`–`.254` للطابعات الثابتة. المدى القابل للتأجير `.10`–`.239` أي 230 عنواناً.

```powershell
Add-DhcpServerv4Scope -Name 'F1-STAFF' -StartRange 10.0.20.1 -EndRange 10.0.20.254 `
    -SubnetMask 255.255.255.0 -LeaseDuration 8.00:00:00 -State InActive
Add-DhcpServerv4ExclusionRange -ScopeId 10.0.20.0 -StartRange 10.0.20.1   -EndRange 10.0.20.9
Add-DhcpServerv4ExclusionRange -ScopeId 10.0.20.0 -StartRange 10.0.20.240 -EndRange 10.0.20.254
Set-DhcpServerv4OptionValue    -ScopeId 10.0.20.0 -Router 10.0.20.1
Set-DhcpServerv4Scope          -ScopeId 10.0.20.0 -State Active

# امتلأ النطاق تقريباً؛ أُضيف عنوان ثانوي 10.0.21.1/24 على واجهة الموجه نفسها
Add-DhcpServerv4Scope -Name 'F1-STAFF-B' -StartRange 10.0.21.10 -EndRange 10.0.21.239 -SubnetMask 255.255.255.0 -State Active
Set-DhcpServerv4OptionValue -ScopeId 10.0.21.0 -Router 10.0.21.1
Add-DhcpServerv4Superscope -SuperscopeName 'F1-MULTINET' -ScopeId 10.0.20.0,10.0.21.0

Get-DhcpServerv4ScopeStatistics -ScopeId 10.0.20.0
```

مخرجات تمثيلية:

```text
ScopeId     Free  InUse  PercentageInUse  Reserved  Pending  SuperscopeName
-------     ----  -----  ---------------  --------  -------  --------------
10.0.20.0   12    218    94.78            0         0        F1-MULTINET
```

تحقق الحساب: 230 عنواناً قابلاً للتأجير، 218 مستخدماً و12 متاحاً، والنسبة 218 / 230 ≈ 94.78%. وفي تصميم Split scope بنسبة 80/20 لهذا المدى (230 عنواناً) يأخذ الـ Server الأول 184 عنواناً والثاني 46.

```mermaid
flowchart LR
    R["واجهة الموجه VLAN 20<br/>10.0.20.1/24 أساسي<br/>10.0.21.1/24 ثانوي<br/>ip helper-address 10.0.100.21"] -- "giaddr = 10.0.20.1" --> S["SRV-DHCP01"]
    S --> SS["Superscope F1-MULTINET"]
    SS --> A["Scope 10.0.20.0<br/>.10–.239، استثناءات .1–.9 و.240–.254"]
    SS --> B["Scope 10.0.21.0<br/>.10–.239"]
```

#### الأخطاء الشائعة

- **إنشاء النطاق مفعلاً قبل إضافة الاستثناءات والخيارات**، فيأخذ أول الـ Clients عناوين أجهزة ثابتة أو بلا Gateway. أنشئه Inactive ثم فعّله.
- **ضبط الـ Gateway على مستوى الـ Server** بدلاً من النطاق.
- **ScopeId لا يطابق شبكة Interface الترحيل**، فلا يجد الـ Server نطاقاً مناسباً ولا يرد.
- **إضافة شبكة ثانوية على الموجه دون نطاق فائق**، فقد يعطي الـ Server عناوين من النطاق الأول فقط أو يتصرف بشكل غير متوقع.
- **مدة تأجير طويلة جداً في شبكة زوار** فيمتلئ النطاق بأجهزة غادرت منذ أيام.
- **محاولة تغيير Mask نطاق قائم**؛ يجب حذفه وإعادة إنشائه (بعد تصدير الإعداد).

#### استكشاف الأعطال

1. `Get-DhcpServerv4Scope` للحالة والـ Mask والمدى ومدة التأجير.
2. `Get-DhcpServerv4ScopeStatistics` للامتلاء؛ وإن امتلأ: قصّر المدة، أو وسّع المدى، أو أضف نطاقاً مع Superscope.
3. `Get-DhcpServerv4ExclusionRange -ScopeId` و`Get-DhcpServerv4OptionValue -ScopeId -All`.
4. `Get-DhcpServerv4Lease -ScopeId 10.0.20.0` لعرض التأجيرات وحالاتها، و`Remove-DhcpServerv4Lease` لتنظيف تأجيرات قديمة عند الضرورة.
5. سجلات `DhcpSrvLog` تظهر رسائل مثل عدم وجود عناوين متاحة في النطاق.

#### نقاط مهمة للامتحان

- النطاق = مدى + Mask + استثناءات + مدة تأجير (افتراضياً **8 أيام**) + خيارات + حالة.
- **Superscope** لعدة شبكات IP على المقطع الفيزيائي نفسه (Multinet).
- الـ Mask لا يُغير بعد الإنشاء؛ يُعاد إنشاء النطاق.
- Split scope (80/20) قديم ولا يتبادل التأجيرات؛ البديل **DHCP Failover**.
- الـ Server يختار النطاق بناءً على **giaddr**.

#### أسئلة مراجعة

1. شبكة `/24` لقسم المبيعات امتلأت، وأضاف فريق الشبكة عنواناً ثانوياً `10.0.31.1/24` على Interface الـ VLAN نفسها. ماذا تفعل على DHCP؟
   <details><summary>الإجابة</summary>تنشئ نطاقاً جديداً للشبكة `10.0.31.0/24` بخيار الـ Gateway `10.0.31.1`، ثم تجمعه مع النطاق الأصلي في نطاق فائق (Superscope) ليُخدما على المقطع نفسه.</details>
2. شبكة زوار لاسلكية فيها 120 عنواناً، ويمر بها أكثر من 400 جهاز مختلف أسبوعياً، ومدة التأجير 8 أيام. ما المشكلة والحل؟
   <details><summary>الإجابة</summary>النطاق سيمتلئ بتأجيرات لأجهزة غادرت. الحل تقصير مدة التأجير إلى ساعات قليلة، أو توسيع المدى.</details>
3. أنشأت نطاقاً وفعّلته فوراً، فحصل أول جهاز على عنوان الـ Gateway نفسه. ما الخطأ في الترتيب؟
   <details><summary>الإجابة</summary>لم تُضف الاستثناءات قبل التفعيل؛ عنوان الـ Gateway داخل المدى ولم يُستثن. الصحيح إنشاء النطاق Inactive وإضافة الاستثناءات والخيارات ثم تفعيله (أو جعل المدى لا يشمل العناوين الثابتة أصلاً).</details>
4. في تصميم 80/20 لمدى من 200 عنوان، كم عنواناً يُوزع كل Server، وما المشكلة إذا تعطل الـ Server الأول؟
   <details><summary>الإجابة</summary>الأول 160 عنواناً والثاني 40. إذا تعطل الأول لا يتوفر إلا 40 عنواناً، ولا يعرف الثاني تأجيرات الأول، ولذلك حل DHCP Failover محل هذا التصميم.</details>
5. تريد نقل نطاقات DHCP Server قديم إلى Server جديد مع تأجيراتها الحالية. ما الأداة؟
   <details><summary>الإجابة</summary>`Export-DhcpServer` على القديم مع تضمين التأجيرات (`-Leases`)، ثم `Import-DhcpServer` على الجديد، ثم تفويض الجديد وإيقاف القديم وتحديث عناوين المساعد على الموجهات.</details>

#### اللابات وبنك الأسئلة

- [Lab 03-02: DHCP Failover مع Cisco Relay Agent وIPAM](../../../windows-server/03-network-services/02-dhcp-and-ipam/labs/win-lab-03-02-dhcp-failover/README.md) — المستوى الأساسي.
- [Lab 03-02-02: تصميم DHCP متعدد النطاقات بالـ Policies والنطاق الفائق والحجوزات وترحيل DHCPv6](../../../windows-server/03-network-services/02-dhcp-and-ipam/labs/win-lab-03-02-02-dhcp-multiscope-policies-ipv6/README.md) — المستوى المتوسط.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/az-802/4.2.c.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).
- [وحدة 03-02: DHCP وIPAM](../../../windows-server/03-network-services/02-dhcp-and-ipam/README.md) للشرح بالإنجليزية.
- Labs إضافية لهذا الموضوع: [WIN 03-02-05](../../../windows-server/03-network-services/02-dhcp-and-ipam/labs/win-lab-03-02-05-dhcp-scope-fault-hunt/README.md) (متقدم).

<a id="topic-4.2.d"></a>
### 4.2.d — إنشاء حجوزات عناوين IP (Create IP reservations)

#### الشرح

ضمن الهدف 4.2، **الحجز (Reservation)** يربط عنوان IP محدداً داخل نطاق بجهاز محدد، فيحصل الجهاز على العنوان نفسه في كل مرة، **مع بقائه DHCP Client** يأخذ خياراته من الـ Server. هذا يجمع مزايا العنوان الثابت (عنوان معروف تعتمد عليه قواعد الـ Firewall أو سجلات DNS أو Licenses) ومزايا الإدارة المركزية (تغيير DNS أو الـ Gateway من الـ Server دون زيارة الجهاز).

**متى نستخدم الحجز بدل العنوان اليدوي؟** للطابعات، وكاميرات المراقبة، والـ Access Points اللاسلكية، والهواتف الشبكية، وأجهزة مختبر أو تصنيع. أما **الـ Servers الأساسية** مثل الـ Domain Controllers وDNS Servers وDHCP نفسه فالأفضل لها عنوان ثابت يدوي، لأنها يجب أن تعمل حتى لو تعطل DHCP.

**معرف الـ Client (ClientId):** في IPv4 هو عادةً **عنوان MAC** للبطاقة، ويُكتب في PowerShell بصيغة `00-15-5D-0A-14-32`. بعض الأجهزة ترسل معرف Client مختلفاً (خيار 61) عن MAC، فيجب أن يطابق الحجز ما يرسله الجهاز فعلاً. وفي **DHCPv6** يُبنى الحجز على **DUID** و**IAID** بدلاً من MAC.

**نوع الحجز (Type):** **DHCP** أو **BOOTP** أو **Both**؛ والافتراضي في `Add-DhcpServerv4Reservation` هو **Both**، وBOOTP للأجهزة القديمة جداً.

**خيارات الحجز:** يمكن ضبط خيارات على الحجز نفسه، وهي **أعلى أولوية** من خيارات الـ Policy والنطاق والـ Server. مثال: طابعة واحدة تحتاج DNS Server مختلفاً، أو جهاز يحتاج Server إقلاع خاصاً.

**الحجز والمدى والاستثناءات:** يجب أن يقع عنوان الحجز **داخل الـ Subnet للنطاق**. والممارسة الواضحة أن تكون الحجوزات داخل مدى النطاق، ويمكن تخصيص جزء من المدى للحجوزات لتسهيل القراءة. وتذكر أن الحجز لا يمنع جهازاً آخر يحمل العنوان نفسه يدوياً من التعارض معه.

**الحجز وعنوان مؤجر حالياً:** إذا كان العنوان المطلوب مؤجراً الآن لجهاز آخر، فلن يحصل عليه الجهاز المحجوز ما دام ذلك التأجير قائماً (وقد يرفض الـ Server إنشاء الحجز أصلاً)؛ احذف التأجير القائم بعد التأكد من صاحبه، ثم أنشئ الحجز. وإذا أنشأت حجزاً لجهاز يحمل الآن عنواناً آخر، فسيأخذ العنوان المحجوز عند التجديد التالي أو بعد `ipconfig /release` و`/renew`.

**تحويل تأجير إلى حجز:** في وحدة DHCP: **Address Leases > كليك يمين على التأجير > Add to Reservation**، وفي PowerShell: `Get-DhcpServerv4Lease ... | Add-DhcpServerv4Reservation` لتحويل تأجيرات قائمة دفعة واحدة.

**الحجوزات وDHCP Failover:** في علاقة Failover، **الحجوزات جزء من إعداد النطاق** ويجب أن تكون موجودة على الشريكين. إنشاء حجز على Server واحد **لا ينتقل تلقائياً** إلى الشريك؛ يلزم **تكرار العلاقة (Replicate relationship / Replicate scope)** من وحدة DHCP، أو `Invoke-DhcpServerv4FailoverReplication`، أو إنشاء الحجز على الـ Servers الاثنين. وإلا قد يعطي الشريك العنوان لجهاز آخر أو يرد على الجهاز المحجوز بعنوان مختلف.

**الحجوزات والتسجيل في DNS:** يمكن أن يسجل الـ Server سجل A وPTR للجهاز المحجوز وفق إعدادات DNS الديناميكية، وهذا مفيد للطابعات والأجهزة التي لا تسجل نفسها.

**الحجز مقابل DHCP Policy:** إذا أردت فئة أجهزة (كل الهواتف من مصنع معين) في مدى معين، استخدم **Policy** حسب MAC Prefix أو Vendor Class. الحجز لجهاز واحد بعينه.

#### مثال عملي

حجز للطابعة `PRN-F1-01` بالعنوان `10.0.20.20` وخيار DNS خاص بها، ثم تحويل كل تأجيرات الكاميرات (MAC Prefix `00-40-8C`) إلى حجوزات، ثم تكرار الإعداد إلى الشريك:

```powershell
Add-DhcpServerv4Reservation -ScopeId 10.0.20.0 -IPAddress 10.0.20.20 `
    -ClientId '00-15-5D-0A-14-32' -Name 'PRN-F1-01' -Description 'Floor 1 printer' -Type Dhcp
Set-DhcpServerv4OptionValue -ReservedIP 10.0.20.20 -DnsServer 10.0.100.10

# تحويل تأجيرات الكاميرات القائمة إلى حجوزات
Get-DhcpServerv4Lease -ScopeId 10.0.20.0 |
    Where-Object { $_.ClientId -like '00-40-8c*' } |
    Add-DhcpServerv4Reservation

Get-DhcpServerv4Reservation -ScopeId 10.0.20.0 | Select-Object IPAddress, ClientId, Name, Type

# تكرار إعداد النطاق (ومنه الحجوزات) إلى شريك Failover
Invoke-DhcpServerv4FailoverReplication -ScopeId 10.0.20.0 -Force
```

مخرجات تمثيلية:

```text
IPAddress    ClientId           Name                        Type
---------    --------           ----                        ----
10.0.20.20   00-15-5d-0a-14-32  PRN-F1-01                   Dhcp
10.0.20.57   00-40-8c-11-22-33  cam-lobby.corp.example.com  Dhcp
10.0.20.58   00-40-8c-11-22-44  cam-gate.corp.example.com   Dhcp
```

على الطابعة بعد التجديد:

```text
DHCP Enabled. . . . . . . . . . . : Yes
IPv4 Address. . . . . . . . . . . : 10.0.20.20(Preferred)
DHCP Server . . . . . . . . . . . : 10.0.100.21
DNS Servers . . . . . . . . . . . : 10.0.100.10
```

```mermaid
flowchart TD
    D["DHCPDISCOVER من MAC 00-15-5D-0A-14-32"] --> L{"هل يوجد حجز<br/>لهذا ClientId في النطاق؟"}
    L -- نعم --> R["عرض 10.0.20.20<br/>+ خيارات الحجز أولاً"]
    L -- لا --> P{"تطابق سياسة؟"}
    P -- نعم --> PR["عنوان من مدى السياسة"]
    P -- لا --> S["أول عنوان حر من مدى النطاق<br/>خارج الاستثناءات والحجوزات"]
```

#### الأخطاء الشائعة

- **كتابة MAC خاطئ** (بطاقة لاسلكية بدل السلكية، أو MAC عشوائي يولده الجهاز للخصوصية) فلا يطابق الحجز.
- **إنشاء الحجز على Server واحد في علاقة Failover** دون تكرار الإعداد إلى الشريك.
- **حجز عنوان يحمله جهاز آخر يدوياً** فيحدث تعارض.
- **استخدام الحجز للـ Domain Controllers وDNS Servers**، فتصبح البنية الأساسية معتمدة على DHCP.
- **توقع انتقال الجهاز فوراً إلى العنوان المحجوز** دون تجديد التأجير.
- **إنشاء عشرات الحجوزات لفئة أجهزة** حيث تكفي DHCP Policy حسب MAC Prefix.

#### استكشاف الأعطال

1. `Get-DhcpServerv4Reservation -ScopeId` للتحقق من ClientId والعنوان، وقارنه بـ `Get-DhcpServerv4Lease` لرؤية ClientId الذي يرسله الجهاز فعلاً.
2. على الجهاز: `ipconfig /all` (Physical Address)، ثم `ipconfig /release` و`/renew`.
3. في Failover: قارن الحجوزات على الشريكين (`Get-DhcpServerv4Reservation -ComputerName <partner>`)، ثم كرر الإعداد.
4. إن كان العنوان المحجوز مؤجراً لجهاز آخر: احذف ذلك التأجير (`Remove-DhcpServerv4Lease`) بعد التأكد من الجهاز.
5. سجلات `DhcpSrvLog` تبين لأي ClientId أُعطي كل عنوان.

#### نقاط مهمة للامتحان

- الحجز = عنوان ثابت + الجهاز يبقى DHCP Client يأخذ الخيارات مركزياً.
- معرف الحجز في IPv4 هو **MAC/ClientId**، وفي DHCPv6 **DUID + IAID**.
- **خيارات الحجز أعلى أولوية** من الـ Policy والنطاق والـ Server.
- في **DHCP Failover** الحجوزات لا تنتقل تلقائياً عند إنشائها على Server واحد؛ استخدم **Replicate** أو `Invoke-DhcpServerv4FailoverReplication`.
- الـ Servers الأساسية (DC وDNS وDHCP) بعناوين ثابتة يدوية لا بحجوزات.

#### أسئلة مراجعة

1. أنشأت حجزاً لطابعة، لكنها ما زالت تحمل عنوانها القديم بعد ساعة. ما التفسير وما الحل؟
   <details><summary>الإجابة</summary>الطابعة تحتفظ بتأجيرها الحالي حتى التجديد. أعد تشغيلها أو حرر التأجير وجدده، أو احذف تأجيرها القديم من الـ Server.</details>
2. في علاقة Failover بنمط الـ Load Balancing، أنشأت حجزاً على SRV-DHCP01 فقط، وأحياناً تحصل الكاميرا على عنوان مختلف. لماذا؟
   <details><summary>الإجابة</summary>الشريك SRV-DHCP02 لا يعرف الحجز، فعندما يرد هو على الكاميرا يعطيها عنواناً من المدى. الحل تكرار إعداد النطاق إلى الشريك (`Invoke-DhcpServerv4FailoverReplication` أو Replicate Relationship).</details>
3. جهاز محجوز يحتاج DNS Server مختلفاً عن باقي النطاق. أين تضبط ذلك؟
   <details><summary>الإجابة</summary>في خيارات الحجز نفسه (`Set-DhcpServerv4OptionValue -ReservedIP ...`)، لأنها تتقدم على خيارات النطاق والـ Server.</details>
4. هاتف ذكي يتصل بشبكة Wi‑Fi المؤسسة، وأنشأت له حجزاً بعنوان MAC المطبوع عليه، لكن الحجز لا يُطبق. ما الاحتمال الأقوى؟
   <details><summary>الإجابة</summary>الجهاز يستخدم عنوان MAC عشوائياً (خاصاً) لتلك الشبكة، فلا يطابق الـ MAC المطبوع. استخدم الـ MAC الذي يظهر في تأجيره على الـ Server، أو عطّل العنوان العشوائي لتلك الشبكة في الجهاز.</details>
5. لماذا لا يُنصح بحجز عنوان الـ Domain Controller بدلاً من ضبطه يدوياً؟
   <details><summary>الإجابة</summary>لأن الـ Domain Controller وخدمات DNS التي تقدمها يجب أن تعمل حتى إذا تعطل DHCP أو تأخر، وكثير من الخدمات تعتمد على أن تكون هذه الـ Servers متاحة قبل أي شيء آخر.</details>

#### اللابات وبنك الأسئلة

- [Lab 03-02: DHCP Failover مع Cisco Relay Agent وIPAM](../../../windows-server/03-network-services/02-dhcp-and-ipam/labs/win-lab-03-02-dhcp-failover/README.md) — المستوى الأساسي.
- [Lab 03-02-02: تصميم DHCP متعدد النطاقات بالـ Policies والنطاق الفائق والحجوزات](../../../windows-server/03-network-services/02-dhcp-and-ipam/labs/win-lab-03-02-02-dhcp-multiscope-policies-ipv6/README.md) — المستوى المتوسط.
- [Lab 03-02-03: استعادة حالة Failover وإعادة بناء الشريك واحتواء DHCP المارق](../../../windows-server/03-network-services/02-dhcp-and-ipam/labs/win-lab-03-02-03-dhcp-failover-recovery-rogue/README.md) — المستوى المتقدم.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/az-802/4.2.d.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).
- [وحدة 03-02: DHCP وIPAM](../../../windows-server/03-network-services/02-dhcp-and-ipam/README.md) للشرح بالإنجليزية.

<a id="topic-4.2.e"></a>
### 4.2.e — تنفيذ الإتاحة العالية لـ DHCP (Implement high availability for DHCP)

#### الشرح

آخر موضوعات الهدف 4.2. تعطل DHCP Server لا يظهر فوراً، لأن الأجهزة تحتفظ بعناوينها حتى نهاية التأجير، لكن الأجهزة الجديدة والعائدة لن تحصل على عناوين، ثم تبدأ التأجيرات بالانتهاء. لذلك يحتاج DHCP تصميماً للإتاحة العالية.

**الخيارات الثلاثة:**

| الخيار | الفكرة | المزايا | العيوب |
|---|---|---|---|
| **DHCP Failover** (منذ Windows Server 2012) | اثنان من الـ Servers يتشاركان النطاق نفسه ويتبادلان معلومات التأجير باستمرار | لا تخزين مشترك، تأجيرات متزامنة، إعداد بسيط | **IPv4 فقط**، واثنان من الـ Servers فقط لكل علاقة |
| Split scope (80/20) | اثنان من الـ Servers بالنطاق نفسه ومديين منفصلين بالاستثناءات | يعمل مع أي إصدار | لا تزامن للتأجيرات، وعند تعطل الأول يبقى 20% فقط |
| DHCP على Failover cluster | دور DHCP كمورد عنقودي على تخزين مشترك | قاعدة بيانات واحدة | يحتاج تخزيناً مشتركاً وCluster، والتخزين نقطة فشل؛ أعقد من الحاجة غالباً |

الخيار الموصى به اليوم هو **DHCP Failover**.

**أنماط DHCP Failover:**

| النمط | السلوك | الاستخدام المعتاد |
|---|---|---|
| **الـ Load Balancing (Load balance)** — الافتراضي | يرد الـ Servers الاثنان معاً؛ يُقسم الـ Clients بينهما بخوارزمية تجزئة على عنوان MAC (حسب RFC 3074)، والنسبة الافتراضية **50/50** وقابلة للتعديل | اثنان من الـ Servers في الموقع نفسه |
| **الاستعداد الساخن (Hot standby)** | الـ Server النشط يخدم كل الـ Clients؛ الاحتياطي يحتفظ بنسبة **احتياطية (Reserve)** من العناوين، افتراضياً **5%**، ليستخدمها فقط إذا انقطع الاتصال بالنشط | Server في الفرع نشط، وServer في المقر احتياطي لعدة فروع |

**المعاملات المهمة:**

- **MCLT (Maximum Client Lead Time):** أقصى مدة يمكن لـ Server أن يمدد بها تأجيراً لـ Client أبعد مما يعرفه شريكه، والمدة التي ينتظرها الـ Server في حالة **Partner Down** قبل أن يتولى المدى كاملاً. الافتراضي **ساعة واحدة**.
- **فاصل التبديل التلقائي (State switchover interval):** إذا انقطع الاتصال بالشريك يدخل الـ Server حالة **Communication Interrupted** ولا يعرف إن كان الشريك معطلاً أم الشبكة فقط. يمكن ضبط تحول تلقائي إلى **Partner Down** بعد مدة محددة؛ وهو **معطل افتراضياً**، فيبقى الـ Server في Communication Interrupted حتى يتدخل المسؤول.
- **السر المشترك (Shared secret):** لمصادقة رسائل Failover بين الشريكين، والاتصال على **TCP 647**.
- **تزامن الوقت:** يجب أن يكون فرق الوقت بين الشريكين أقل من **دقيقة واحدة**، وإلا فشل إنشاء العلاقة أو تعطلت.

**حالات Failover:** **Normal**، و**Communication Interrupted** (كل Server يخدم من حصته فقط ويمدد التأجيرات بحدود MCLT)، و**Partner Down** (الـ Server الباقي يخدم كل المدى بعد انتهاء MCLT)، ثم **Recover** و**Recover Wait** و**Recover Done** عند عودة الشريك قبل الرجوع إلى Normal.

**ما الذي يُنسخ وما لا يُنسخ؟** تُنسخ **التأجيرات** تلقائياً وباستمرار. أما **إعداد النطاق** (الخيارات والحجوزات والاستثناءات والـ Policies) فيُنسخ عند إنشاء العلاقة، وبعد ذلك **يجب تكراره يدوياً** عند أي تعديل (Replicate relationship أو `Invoke-DhcpServerv4FailoverReplication`). و**خيارات مستوى الـ Server لا تُنسخ إطلاقاً**؛ تُضبط على الـ Servers الاثنين أو تُنقل إلى مستوى النطاق.

**الـ Relay Agents:** يجب أن يرسل كل Relay Agent الطلبات إلى **الـ Servers الاثنين معاً** (عنوانا مساعد)، وإلا فإن تعطل الـ Server الوحيد المعروف للـ Agent يعني انقطاع الخدمة عن تلك الشبكة رغم وجود الشريك.

**IPv6:** لأن Failover لا يدعم DHCPv6، تُستخدم للإتاحة في IPv6 حلول مثل اثنين من الـ Servers بنطاقين مقسمين (Split) أو DHCPv6 عديم الحالة (Stateless) على اثنين من الـ Servers بالخيارات نفسها.

#### مثال عملي

علاقة Load Balancing بين `SRV-DHCP01` و`SRV-DHCP02` لنطاقي المقر، وعلاقة استعداد ساخن لفرع الدمام حيث `BR-DHCP01` نشط و`SRV-DHCP02` احتياطي. السر المشترك يُقرأ وقت التنفيذ ولا يُكتب في الـ Script:

```powershell
$sec  = Read-Host -Prompt 'Failover shared secret' -AsSecureString
$bstr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($sec)
try {
    $plain = [Runtime.InteropServices.Marshal]::PtrToStringBSTR($bstr)

    Add-DhcpServerv4Failover -ComputerName 'srv-dhcp01.corp.example.com' -Name 'HQ-LB' `
        -PartnerServer 'srv-dhcp02.corp.example.com' -ScopeId 10.0.10.0,10.0.20.0 `
        -LoadBalancePercent 50 -MaxClientLeadTime 01:00:00 `
        -AutoStateTransition $true -StateSwitchInterval 01:00:00 -SharedSecret $plain

    Add-DhcpServerv4Failover -ComputerName 'br-dhcp01.corp.example.com' -Name 'DMM-HS' `
        -PartnerServer 'srv-dhcp02.corp.example.com' -ScopeId 10.40.10.0 `
        -ServerRole Active -ReservePercent 5 -SharedSecret $plain
}
finally { [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($bstr) }

Get-DhcpServerv4Failover -ComputerName 'srv-dhcp01.corp.example.com' |
    Select-Object Name, Mode, State, LoadBalancePercent, MaxClientLeadTime, ScopeId
```

مخرجات تمثيلية:

```text
Name   Mode         State   LoadBalancePercent MaxClientLeadTime ScopeId
----   ----         -----   ------------------ ----------------- -------
HQ-LB  LoadBalance  Normal  50                 01:00:00          {10.0.10.0, 10.0.20.0}
```

حساب الاحتياطي في الفرع: النسبة تُحسب من **العناوين الحرة** في النطاق. مدى النطاق `10.40.10.50`–`10.40.10.250` = 201 عنوان، فإن كانت كلها حرة عند إنشاء العلاقة فالاحتياطي 5% ≈ **10 عناوين** يحتفظ بها `SRV-DHCP02` لاستخدامها عند انقطاع الاتصال بالفرع، وتكفي لخدمة الأجهزة الجديدة حتى انتهاء MCLT ثم الانتقال إلى Partner Down.

وعلى موجه الفرع وموجه المقر عنوانا مساعد لكل شبكة (مثال Cisco):

```text
interface GigabitEthernet0/1.10
 ip helper-address 10.0.100.21
 ip helper-address 10.0.100.22
```

```mermaid
stateDiagram-v2
    [*] --> Normal
    Normal --> CommunicationInterrupted: انقطاع TCP 647 مع الشريك
    CommunicationInterrupted --> Normal: عودة الاتصال
    CommunicationInterrupted --> PartnerDown: يدوياً أو بعد State switchover interval
    PartnerDown --> Recover: عودة الشريك
    Recover --> RecoverWait
    RecoverWait --> RecoverDone: بعد انتهاء MCLT
    RecoverDone --> Normal
```

#### الأخطاء الشائعة

- **ضبط الـ Relay Agent على Server واحد فقط** فلا يستفيد الموقع من الشريك عند التعطل.
- **تعديل خيارات أو حجوزات على Server دون تكرار العلاقة**، فيختلف سلوك الـ Servers الاثنين.
- **وضع خيارات مهمة على مستوى الـ Server** والظن أنها تُنسخ.
- **ترك التبديل التلقائي معطلاً دون إجراء تشغيلي واضح**، فيبقى الـ Server في Communication Interrupted ويستهلك حصته فقط حتى تنفد العناوين.
- **فرق وقت أكبر من دقيقة** بين الشريكين، أو حجب **TCP 647** بـ Firewall بينهما.
- **محاولة استخدام Failover لـ DHCPv6**؛ هو لـ IPv4 فقط.
- **سر مشترك مكتوب نصاً في Script محفوظ**.

#### استكشاف الأعطال

1. `Get-DhcpServerv4Failover` على الـ Servers الاثنين: النمط والحالة والنسبة وMCLT.
2. حالة **Communication Interrupted**: `Test-NetConnection srv-dhcp02 -Port 647`، والـ Firewall، و`w32tm /query /status` لفرق الوقت.
3. اختلاف الإعداد بين الشريكين: قارن `Get-DhcpServerv4OptionValue -All` و`Get-DhcpServerv4Reservation` على الـ Servers الاثنين، ثم `Invoke-DhcpServerv4FailoverReplication`.
4. شريك معطل نهائياً: انقل الباقي يدوياً إلى Partner Down (`Set-DhcpServerv4Failover -PartnerDown`) ليخدم المدى كله بعد MCLT، ثم أعد بناء العلاقة عند استبدال الشريك.
5. سجل **Microsoft-Windows-Dhcp-Server/Operational** يسجل تغير حالات Failover، وسجل **Admin** للأخطاء مثل فشل المصادقة بالسر.

#### نقاط مهمة للامتحان

- **DHCP Failover**: اثنان من الـ Servers لكل علاقة، **IPv4 فقط**، يتبادلان التأجيرات على **TCP 647**.
- **Load balance** افتراضياً **50/50**؛ و**Hot standby** باحتياطي افتراضي **5%**.
- **MCLT** افتراضياً **ساعة واحدة**؛ والتبديل التلقائي إلى Partner Down **معطل افتراضياً**.
- فرق الوقت بين الشريكين أقل من **دقيقة واحدة**.
- التأجيرات تُنسخ تلقائياً، أما تغييرات الإعداد فتحتاج **Replicate**؛ وخيارات مستوى الـ Server **لا تُنسخ**.
- Split scope 80/20 قديم، والـ Cluster يحتاج تخزيناً مشتركاً.

#### أسئلة مراجعة

1. لديك عشرة فروع لكل منها DHCP Server محلي، وServer واحد في المقر. تريد أن يغطي المقر أي فرع يتعطل خادمه. أي نمط تختار ولماذا؟
   <details><summary>الإجابة</summary>Hot standby: Server الفرع نشط ويخدم عملاءه محلياً بسرعة، وServer المقر احتياطي في عشر علاقات يحتفظ بنسبة صغيرة من كل نطاق ويتولى عند انقطاع الفرع.</details>
2. انقطع الاتصال بين شريكي Failover ثلاث ساعات بسبب عطل شبكة، والـ Servers الاثنان يعملان. لماذا بدأت عناوين أحد النطاقين بالنفاد؟
   <details><summary>الإجابة</summary>في حالة Communication Interrupted يخدم كل Server من حصته فقط ولا يأخذ حصة شريكه، والتبديل التلقائي إلى Partner Down معطل افتراضياً. عند الحاجة يُنقل الـ Server يدوياً إلى Partner Down أو يُضبط فاصل تبديل تلقائي، مع الحذر من أن يكون الشريك ما زال يعمل.</details>
3. أضفت الخيار 042 (NTP) على مستوى الـ Server في SRV-DHCP01، فلاحظت أن نصف الـ Clients فقط يحصلون عليه. لماذا؟
   <details><summary>الإجابة</summary>خيارات مستوى الـ Server لا تُنسخ في Failover، والـ Clients الذين يخدمهم SRV-DHCP02 في نمط الـ Load Balancing لا يحصلون عليه. اضبطه على الـ Servers الاثنين أو على مستوى النطاق ثم كرر العلاقة.</details>
4. فشل إنشاء علاقة Failover برسالة تتعلق بالوقت. ما الشرط غير المتحقق؟
   <details><summary>الإجابة</summary>يجب أن يكون فرق الوقت بين الـ Servers الاثنين أقل من دقيقة واحدة؛ صحح مزامنة الوقت (مثلاً عبر تسلسل W32Time في الـ Domain) ثم أعد المحاولة.</details>
5. شبكة تستخدم DHCPv6 بحالة كاملة (Stateful) وتحتاج تكراراً. هل تكفي علاقة DHCP Failover؟
   <details><summary>الإجابة</summary>لا، Failover يدعم IPv4 فقط. يستخدم لـ DHCPv6 تصميم اثنين من الـ Servers بمديين غير متداخلين من الـ Prefix نفسها، أو الوضع عديم الحالة على اثنين من الـ Servers بالخيارات نفسها.</details>

#### اللابات وبنك الأسئلة

- [Lab 03-02: DHCP Failover مع Cisco Relay Agent وIPAM](../../../windows-server/03-network-services/02-dhcp-and-ipam/labs/win-lab-03-02-dhcp-failover/README.md) — المستوى الأساسي.
- [Lab 03-02-03: استعادة حالة Failover وإعادة بناء الشريك واحتواء DHCP المارق](../../../windows-server/03-network-services/02-dhcp-and-ipam/labs/win-lab-03-02-03-dhcp-failover-recovery-rogue/README.md) — المستوى المتقدم.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/az-802/4.2.e.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).
- [وحدة 03-02: DHCP وIPAM](../../../windows-server/03-network-services/02-dhcp-and-ipam/README.md) للشرح بالإنجليزية.
- الـ Relay Agent بعنوانين من جهة الموجه: [كتاب CCNA — القسم 4.6](../ccna-200-301-v1.1/04-ip-services.md#topic-4.6).
- Labs إضافية لهذا الموضوع: [WIN 03-02-04](../../../windows-server/03-network-services/02-dhcp-and-ipam/labs/win-lab-03-02-04-dhcp-hot-standby-failover-operations/README.md) (متوسط).
