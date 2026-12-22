## الفصل 4 — البنية الشبكية المحلية والهجينة (Implement and manage an on-premises and hybrid networking infrastructure)

خدمتان صغيرتان في الظاهر تقف عليهما كل البنية: **DNS** الذي يحول الأسماء إلى عناوين ويدل الأجهزة على وحدات التحكم بالمجال، و**DHCP** الذي يمنح الأجهزة عناوينها وإعداداتها. إذا تعطل DNS توقفت المصادقة وسياسات المجموعة والنسخ المتماثل في Active Directory، وإذا تعطل DHCP لم يحصل جهاز جديد على عنوان أصلاً. لذلك يخصص الامتحان لهما فصلاً كاملاً، ويضيف إليهما البعد الهجين: كيف تحل أجهزة Azure أسماء المجال المحلي، وكيف تحل الخوادم المحلية أسماء نقاط النهاية الخاصة في Azure، وكيف تتعامل مع العناوين عندما تمتد الشبكة إلى شبكة افتراضية (VNet) لها قواعدها الخاصة.

يغطي الهدف الأول (4.1) حل الأسماء: تكامل DNS مع AD DS، والمناطق والسجلات، وإعادة التوجيه والتوجيه الشرطي، والحل الهجين مع Azure، وسياسات DNS، وDNSSEC. ويغطي الهدف الثاني (4.2) إدارة العناوين: دور DHCP، واستكشاف أعطال العناوين في البيئة الهجينة، والنطاقات (Scopes)، والحجوزات (Reservations)، والإتاحة العالية بـ DHCP Failover. اقرأ الفصل وأنت تتخيل شبكة واحدة متصلة: مقر رئيسي `corp.example.com`، وفروع، وشبكة افتراضية في Azure متصلة عبر VPN أو ExpressRoute.

<a id="topic-4.1.a"></a>
### 4.1.a — تكامل DNS مع AD DS (Integrate domain name system (DNS) with AD DS)

#### الشرح

يقع هذا الموضوع تحت الهدف 4.1 «تنفيذ حل الأسماء محلياً وفي البيئة الهجينة». **Active Directory لا يعمل دون DNS**: كل جهاز يبحث عن وحدة تحكم بالمجال عبر سجلات **SRV** في DNS، لا عبر البث (Broadcast). لذلك فتكامل DNS مع AD DS ليس خياراً تجميلياً، بل هو شرط أساسي.

**كيف يجد الجهاز وحدة تحكم بالمجال (DC Locator)؟** تسأل خدمة Netlogon على العميل DNS عن سجلات مثل:

| السجل | الغرض |
|---|---|
| `_ldap._tcp.dc._msdcs.corp.example.com` | كل وحدات التحكم في المجال |
| `_ldap._tcp.<Site>._sites.dc._msdcs.corp.example.com` | وحدات التحكم في موقع (Site) العميل؛ لتفضيل الأقرب |
| `_kerberos._tcp.corp.example.com` | خوادم Kerberos (KDC) |
| `_ldap._tcp.gc._msdcs.corp.example.com` | خوادم الفهرس العام (Global Catalog) |
| `_ldap._tcp.pdc._msdcs.corp.example.com` | صاحب دور PDC Emulator |
| `<DSA-GUID>._msdcs.corp.example.com` (CNAME) | تستخدمه وحدات التحكم لتحديد شركاء النسخ المتماثل |

تسجّل **خدمة Netlogon** على كل وحدة تحكم هذه السجلات تلقائياً عند بدء التشغيل ودورياً، وتكتب نسخة منها في الملف `%SystemRoot%\System32\config\netlogon.dns`. ويعيد الأمر `nltest /dsregdns` تسجيلها فوراً.

**المناطق المتكاملة مع AD (Active Directory–integrated zones):** عندما يكون خادم DNS وحدة تحكم بالمجال، يمكن تخزين المنطقة **داخل قاعدة بيانات AD** بدلاً من ملف نصي. المزايا:

1. **تعدد الكتّاب (Multi-master):** كل وحدة تحكم تستضيف المنطقة تقبل التعديل، وتُنقل التغييرات عبر **النسخ المتماثل لـ AD (AD replication)** بدلاً من نقل المنطقة (Zone transfer).
2. **التحديثات الديناميكية الآمنة (Secure dynamic updates):** لا يُحدّث السجل إلا مالكه المصادَق عليه بـ Kerberos، فلا يستطيع جهاز منتحل أن يكتب فوق سجل خادم آخر.
3. **لا نقطة فشل واحدة** ولا خادم أساسي (Primary) وحيد.

**نطاق النسخ المتماثل (Replication scope)** يحدد أي قسم (Partition) في AD يحوي المنطقة:

| النطاق | القسم | تصل المنطقة إلى |
|---|---|---|
| Forest | `ForestDnsZones` | كل وحدات التحكم التي تشغّل DNS في الغابة |
| Domain (الافتراضي) | `DomainDnsZones` | كل وحدات التحكم التي تشغّل DNS في المجال |
| Legacy | قسم المجال نفسه | كل وحدات التحكم في المجال، سواء شغّلت DNS أم لا |
| Custom | قسم تطبيق (Application partition) مسمى | وحدات التحكم المسجلة في ذلك القسم فقط |

وعند إنشاء غابة جديدة يُنشئ معالج الترقية منطقتين: منطقة المجال `corp.example.com` بنطاق Domain، والمنطقة **`_msdcs.corp.example.com`** بنطاق **Forest**، لأن كل وحدات التحكم في الغابة تحتاج سجلات `_msdcs` للعثور على بعضها والنسخ المتماثل بين المجالات.

**إعداد عميل DNS على وحدة التحكم نفسها:** التوصية الشائعة أن تشير كل وحدة تحكم في بطاقة الشبكة أولاً إلى **وحدة تحكم أخرى** تشغّل DNS، ثم إلى نفسها (عنوانها أو `127.0.0.1`) كخادم ثانوي. السبب: لو أشارت إلى نفسها فقط، قد تنعزل بعد إعادة التشغيل أو تعطل النسخ المتماثل فتصبح «جزيرة» (Island) لا تعرف سجلات الآخرين. وأهم قاعدة: **لا تضع أبداً خادم DNS عاماً من الإنترنت** في إعدادات بطاقة الشبكة لعضو في المجال؛ الإنترنت يُصل إليه عبر إعادة التوجيه (Forwarders) على خادم DNS لا عبر العميل.

**السجلات الديناميكية:** أجهزة Windows تسجل سجل A الخاص بها بنفسها (خدمة DHCP Client أو DNS Client)، والأمر `ipconfig /registerdns` يفرض ذلك. والسجلات المحذوفة في المناطق المتكاملة مع AD لا تُمحى فوراً؛ بل تُعلَّم بالخاصية `dNSTombstoned` حتى يكتمل النسخ المتماثل ثم تُزال.

**منطقة GlobalNames:** لحل الأسماء ذات المقطع الواحد (Single-label names مثل `intranet`) على مستوى الغابة بدلاً من WINS، تُنشأ منطقة متكاملة باسم `GlobalNames` وتُفعّل الميزة على الخوادم، ثم تُضاف إليها سجلات CNAME يدوياً.

**صلاحيات إدارة DNS:** مجموعة **DnsAdmins** تدير خدمة DNS، وتعد مجموعة حساسة لأن عضويتها على وحدات التحكم قد تُستغل للحصول على صلاحيات أعلى؛ أضف إليها فقط من يحتاج فعلاً.

#### مثال عملي

التحقق من تكامل DNS في `corp.example.com`، ثم تحويل منطقة ملفية قديمة إلى منطقة متكاملة بنطاق المجال وتحديثات آمنة:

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

- **وضع DNS عام (مثل خادم مزود الإنترنت) في بطاقة شبكة عضو في المجال**، فيفشل الانضمام وتطبيق السياسات بشكل متقطع.
- **وحدة تحكم تشير إلى نفسها فقط** فتنعزل بعد مشكلة نسخ متماثل.
- **حذف المنطقة `_msdcs` أو تغيير نطاقها إلى Domain** في غابة متعددة المجالات، فتعجز وحدات التحكم في المجالات الأخرى عن إيجاد شركائها.
- **ترك التحديثات الديناميكية على «Nonsecure and secure»** في منطقة متكاملة مع AD بلا سبب.
- **اختيار نطاق Legacy** دون حاجة، فتُنسخ المنطقة إلى وحدات تحكم لا تشغّل DNS.
- **إضافة مستخدمين إلى DnsAdmins** كأنها مجموعة عادية.

#### استكشاف الأعطال

1. `dcdiag /test:dns /v` على كل وحدة تحكم: يفحص التفويض وإعادة التوجيه والتسجيل الديناميكي وسجلات SRV.
2. `nltest /dsgetdc:corp.example.com` على العميل: هل يجد وحدة تحكم، وفي أي موقع؟
3. سجلات SRV ناقصة: شغّل `nltest /dsregdns` على وحدة التحكم وراجع سجل **System** لأحداث Netlogon (مثل أخطاء تسجيل DNS).
4. منطقة لا تظهر على وحدة تحكم: تحقق من نطاق النسخ المتماثل ومن نجاح النسخ المتماثل لـ AD (`repadmin /showrepl`).
5. سجل **DNS Server** في Event Viewer يبين مشكلات تحميل المناطق من AD عند بدء التشغيل.

#### نقاط مهمة للامتحان

- العملاء يجدون وحدات التحكم عبر سجلات **SRV** تحت `_msdcs`، وتسجلها خدمة **Netlogon** (`nltest /dsregdns`).
- المنطقة المتكاملة مع AD: **تعدد الكتّاب** + **التحديثات الآمنة** + نسخ متماثل عبر AD بدلاً من نقل المنطقة.
- نطاقات النسخ: Forest (`ForestDnsZones`) وDomain (`DomainDnsZones` — الافتراضي) وLegacy وCustom؛ والمنطقة `_msdcs` بنطاق Forest.
- وحدة التحكم تشير أولاً إلى وحدة تحكم أخرى ثم إلى نفسها؛ ولا DNS عام في بطاقات أعضاء المجال.
- `dcdiag /test:dns` هو الأداة الشاملة لفحص صحة DNS في AD.

#### أسئلة مراجعة

1. غابة فيها مجالان، وأنشأت منطقة `_msdcs.corp.example.com` بنطاق Domain بالخطأ. ما الأثر المتوقع؟
   <details><summary>الإجابة</summary>لن تصل المنطقة إلى خوادم DNS في المجال الآخر، فتعجز وحدات التحكم هناك عن حل سجلات CNAME الخاصة بـ DSA GUID وسجلات `_msdcs`، فتتأثر عمليات النسخ المتماثل وإيجاد وحدات التحكم عبر المجالات. الصحيح نطاق Forest.</details>
2. موظف وضع الخادم `198.51.100.53` (DNS مزود الإنترنت) كخادم DNS ثانوي على أجهزة الفرع، فصارت أحياناً تفشل في تطبيق Group Policy. لماذا؟
   <details><summary>الإجابة</summary>العميل قد يسأل الخادم العام الذي لا يعرف سجلات `corp.example.com` ولا SRV، فيفشل في إيجاد وحدة التحكم. يجب أن تكون كل خوادم DNS في إعدادات العميل خوادم داخلية، ويُصل إلى الإنترنت عبر Forwarders.</details>
3. لماذا يُفضل التحديث الديناميكي «Secure only» في المناطق المتكاملة مع AD؟
   <details><summary>الإجابة</summary>لأنه يسمح فقط لمالك السجل المصادَق عليه بـ Kerberos بتحديثه، فيمنع أي جهاز غير منضم أو منتحل من الكتابة فوق سجلات الخوادم.</details>
4. تريد أن يحل كل المستخدمين في الغابة الاسم المختصر `intranet` دون WINS ودون لاحقة DNS. ما الحل؟
   <details><summary>الإجابة</summary>منطقة GlobalNames متكاملة مع AD بنطاق Forest، مع تفعيل دعمها على خوادم DNS، وإضافة سجل CNAME باسم `intranet` يشير إلى الاسم الكامل.</details>
5. وحدة تحكم جديدة لا تظهر سجلات SRV الخاصة بها في DNS. ما أول أمرين تنفذهما؟
   <details><summary>الإجابة</summary>`nltest /dsregdns` على الوحدة لإعادة تسجيل السجلات، ثم `dcdiag /test:dns /v` لمعرفة سبب فشل التسجيل (مثل إعداد DNS خاطئ في بطاقة الشبكة أو منع التحديثات).</details>

#### اللابات وبنك الأسئلة

- [لاب 02-01: الغابة الأولى ووحدة تحكم إضافية بـ PowerShell](../../../windows-server/02-active-directory/01-adds-deployment/labs/win-lab-02-01-first-domain-controller/README.md) — المستوى الأساسي.
- [لاب 02-05-02: مناطق DNS المتكاملة مع AD — نطاقات النسخ وقسم التطبيق والسجلات والتفويض والمنطقة الجذعية](../../../windows-server/02-active-directory/05-trusts-and-dns-integration/labs/win-lab-02-05-02-ad-integrated-dns-zones/README.md) — المستوى الأساسي.
- [لاب 03-01: مناطق DNS والنقل الآمن والتوجيه الشرطي وDNSSEC](../../../windows-server/03-network-services/01-dns-server/labs/win-lab-03-01-dns-zones-dnssec/README.md) — المستوى الأساسي.
- [لاب 02-05: DNS بين الغابات وثقة الغابة بالمصادقة الانتقائية](../../../windows-server/02-active-directory/05-trusts-and-dns-integration/labs/win-lab-02-05-forest-trust-dns/README.md) — المستوى المتوسط.
- [لاب 03-01-02: DNS المنقسم بالسياسات وتفويض المنطقة الفرعية](../../../windows-server/03-network-services/01-dns-server/labs/win-lab-03-01-02-dns-split-brain-delegation/README.md) — المستوى المتوسط.
- [لاب 02-05-03: استكشاف أعطال ثقة الغابات](../../../windows-server/02-active-directory/05-trusts-and-dns-integration/labs/win-lab-02-05-03-trust-troubleshooting/README.md) — المستوى المتقدم.
- لا يوجد بنك أسئلة لهذا الموضوع بعد.
- [وحدة 03-01: خادم DNS](../../../windows-server/03-network-services/01-dns-server/README.md) و[وحدة 02-05: الثقة وتكامل DNS](../../../windows-server/02-active-directory/05-trusts-and-dns-integration/README.md) للشرح بالإنجليزية.

<a id="topic-4.1.b"></a>
### 4.1.b — إنشاء مناطق DNS وسجلاتها وإدارتها (Create and manage DNS zones and records)

#### الشرح

ضمن الهدف 4.1، **المنطقة (Zone)** هي الجزء من فضاء أسماء DNS الذي يكون خادم ما مسؤولاً عنه ويجيب عنه **بشكل موثوق (Authoritative)**. والسجلات (Resource records) هي محتوى المنطقة.

**أنواع المناطق في Windows Server:**

| النوع | ما يحويه | قابل للكتابة؟ | الاستخدام |
|---|---|---|---|
| أساسية (Primary) ملفية | المنطقة كاملة في `%SystemRoot%\System32\dns\<zone>.dns` | نعم، على خادم واحد | خوادم خارج AD، الشبكة المحيطة (DMZ) |
| أساسية متكاملة مع AD | المنطقة كاملة في AD | نعم، على كل وحدة تحكم تستضيفها | الخيار الافتراضي في المجال (القسم 4.1.a) |
| ثانوية (Secondary) | نسخة للقراءة فقط عبر نقل المنطقة | لا | التكرار في موقع بعيد أو مع خوادم غير Windows |
| جذعية (Stub) | سجلات SOA وNS والسجلات اللاصقة (Glue A) فقط | لا | متابعة خوادم الأسماء لمنطقة أخرى تتغير خوادمها |
| بحث عكسي (Reverse lookup) | سجلات PTR تحت `in-addr.arpa` أو `ip6.arpa` | حسب النوع | تحويل العنوان إلى اسم |
| GlobalNames | سجلات CNAME لأسماء المقطع الواحد | نعم | بديل WINS |

**نقل المنطقة (Zone transfer):** الثانوية تنسخ المنطقة من الخادم الرئيس (Master) عبر **AXFR** (المنطقة كاملة) أو **IXFR** (التغييرات فقط منذ رقم تسلسلي معين). والخادم الأساسي يرسل **NOTIFY** للثانويات عند أي تغيير لتسحب فوراً. وتعتمد الثانوية على مؤقتات سجل **SOA**:

| حقل SOA | المعنى |
|---|---|
| Serial number | يزيد مع كل تغيير؛ الثانوية تنقل فقط إذا كان رقم الرئيس أكبر |
| Primary server / Responsible person | الخادم الأساسي وبريد المسؤول |
| Refresh | متى تسأل الثانوية الرئيس عن الرقم التسلسلي |
| Retry | متى تعيد المحاولة إن فشل السؤال |
| Expire | إن لم تصل الثانوية إلى الرئيس طوال هذه المدة **تتوقف عن الإجابة** عن المنطقة |
| Minimum (negative caching TTL) | مدة تخزين الإجابات السلبية (الاسم غير موجود) |

وفي Windows، النقل **غير مسموح افتراضياً** في المناطق الملفية الجديدة، والأفضل دائماً السماح به فقط لعناوين محددة.

**السجلات الأساسية:**

| السجل | الوظيفة | ملاحظة |
|---|---|---|
| A / AAAA | اسم إلى IPv4 / IPv6 | `-CreatePtr` ينشئ PTR تلقائياً إن وُجدت منطقة عكسية |
| PTR | عنوان إلى اسم | في المنطقة العكسية |
| CNAME | اسم مستعار | لا يوضع في جذر المنطقة، ولا يجاور سجلات أخرى بالاسم نفسه |
| MX | خادم البريد مع **الأفضلية (Preference)** | الرقم الأصغر أولاً |
| SRV | موقع خدمة: أولوية ووزن ومنفذ وهدف | أساس DC Locator |
| NS | خوادم الأسماء للمنطقة أو للمنطقة الفرعية المفوضة | |
| SOA | بداية السلطة ومؤقتات المنطقة | سجل واحد لكل منطقة |
| TXT | نص حر: SPF وسلاسل التحقق | |

**التفويض (Delegation):** لنقل مسؤولية منطقة فرعية مثل `branch.corp.example.com` إلى خوادم أخرى، تُنشأ في المنطقة الأم سجلات **NS** للمنطقة الفرعية (وسجلات Glue A إن كانت الخوادم داخلها). يختلف هذا عن المنطقة الجذعية: التفويض جزء من المنطقة الأم ويُعدل يدوياً، والجذعية تتحدث تلقائياً من خوادم المنطقة الأخرى.

**التحديثات الديناميكية:** ثلاثة خيارات: **None**، و**Nonsecure and secure** (خطرة؛ أي جهاز يكتب)، و**Secure only** (للمناطق المتكاملة مع AD فقط).

**الشيخوخة والتنظيف (Aging and scavenging):** السجلات الديناميكية التي لم يجددها أصحابها تبقى في المنطقة وتسبب أعطالاً (اسم يشير إلى عنوان صار لجهاز آخر). يحذفها التنظيف وفق ثلاثة إعدادات:

| الإعداد | المستوى | الافتراضي عند التفعيل |
|---|---|---|
| No-refresh interval | المنطقة | 7 أيام: لا يُقبل تجديد الطابع الزمني خلالها (لتقليل النسخ المتماثل) |
| Refresh interval | المنطقة | 7 أيام: الفترة التي يجب أن يجدد فيها العميل |
| Scavenging period | الخادم | 7 أيام: كم مرة تعمل عملية التنظيف |

يصبح السجل قابلاً للحذف عندما يكون **الطابع الزمني + No-refresh + Refresh < الآن**. والسجلات الثابتة (Static) طابعها الزمني صفر فلا تُحذف أبداً. ويجب تفعيل الشيخوخة على المنطقة **و**التنظيف على خادم واحد على الأقل، والأفضل خادم واحد فقط لتسهيل التتبع.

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

**3) مثال حساب التنظيف:** جهاز جدد سجله آخر مرة في 1 مارس، والإعدادات 7 + 7 أيام: يصبح قديماً بعد 15 مارس، ويحذفه أول تشغيل للتنظيف بعد ذلك، أي قد يتأخر حتى 7 أيام أخرى حسب دورة الخادم.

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
- **تفعيل الشيخوخة على المنطقة دون تفعيل التنظيف على أي خادم** (أو العكس) فلا يحدث شيء.
- **إنشاء CNAME في جذر المنطقة** أو بجانب سجل آخر بالاسم نفسه.
- **السماح بنقل المنطقة إلى «Any server»** فيستطيع أي شخص نسخ خريطة الشبكة كاملة.
- **تعديل التفويض يدوياً ثم نسيان تحديثه** عند تغيير عناوين خوادم المنطقة الفرعية؛ هنا تكون المنطقة الجذعية أنسب.
- **نسيان إنشاء المنطقة العكسية** ثم التساؤل لماذا لا ينجح `-CreatePtr`.

#### استكشاف الأعطال

1. `Resolve-DnsName app01.corp.example.com -Server DC01 -DnsOnly` لسؤال خادم بعينه متجاوزاً ملف hosts.
2. الثانوية لا تتحدث: قارن الرقم التسلسلي على الطرفين (`Get-DnsServerResourceRecord -RRType SOA`)، وتحقق من إعداد السماح بالنقل والمنفذ TCP 53، ثم `Start-DnsServerZoneTransfer -Name <zone> -FullTransfer`.
3. منطقة ثانوية توقفت عن الإجابة: غالباً انقضى Expire لأن الرئيس غير متاح.
4. سجل قديم يشير لعنوان خاطئ: افحص `Timestamp`، وإعدادات الشيخوخة على المنطقة (`Get-DnsServerZoneAging`) والتنظيف على الخادم (`Get-DnsServerScavenging`).
5. التفويض لا يعمل: `Resolve-DnsName branch.corp.example.com -Type NS` ثم سؤال الخادم المفوض إليه مباشرة.

#### نقاط مهمة للامتحان

- أنواع المناطق: Primary وSecondary وStub وAD-integrated وReverse وGlobalNames؛ والجذعية تحوي SOA وNS وGlue فقط.
- AXFR للنقل الكامل وIXFR للتزايدي، وNOTIFY يسرّع التحديث؛ وExpire يوقف إجابة الثانوية.
- التنظيف: No-refresh + Refresh (افتراضياً 7 + 7 أيام) على المنطقة، وScavenging period على الخادم؛ والسجلات الثابتة لا تُحذف.
- MX: الأفضلية الأصغر أولاً؛ CNAME لا يوضع في جذر المنطقة.
- أسماء المناطق العكسية تُعكس: `10.20.30.0/24` ← `30.20.10.in-addr.arpa`.

#### أسئلة مراجعة

1. خادم ثانوي في الفرع انقطع عن الخادم الرئيس ثلاثة أسابيع، فتوقف عن الإجابة عن المنطقة. أي حقل في SOA يفسر ذلك؟
   <details><summary>الإجابة</summary>Expire: إذا لم تستطع الثانوية تحديث المنطقة من الرئيس طوال هذه المدة تعتبر بياناتها غير موثوقة وتتوقف عن الإجابة.</details>
2. فعّلت التنظيف بـ No-refresh يوم واحد وRefresh يوم واحد، ومدة تأجير DHCP ثمانية أيام. ما المشكلة المتوقعة؟
   <details><summary>الإجابة</summary>قد تُحذف سجلات أجهزة ما زالت تعمل وتحمل عناوين صالحة لأنها لا تجدد سجلاتها بالسرعة الكافية. يجب أن تكون Refresh على الأقل مساوية لمدة التأجير.</details>
3. شريك يغير عناوين خوادم DNS الخاصة به كثيراً، وتريد أن يعرف خادمك دائماً خوادمه الحالية دون تدخل. ما نوع المنطقة المناسب؟
   <details><summary>الإجابة</summary>منطقة جذعية (Stub zone) تأخذ سجلات NS وGlue من خوادم الشريك وتحدّثها تلقائياً.</details>
4. ما اسم المنطقة العكسية للشبكة `172.16.5.0/24`؟
   <details><summary>الإجابة</summary>`5.16.172.in-addr.arpa`.</details>
5. لماذا لا يحذف التنظيف سجل خادم الطباعة الذي أنشأته يدوياً قبل سنتين؟
   <details><summary>الإجابة</summary>لأن السجل اليدوي ثابت وطابعه الزمني صفر، والتنظيف لا يحذف إلا السجلات الديناميكية ذات الطابع الزمني.</details>

#### اللابات وبنك الأسئلة

- [لاب 03-01: مناطق DNS والنقل الآمن والتوجيه الشرطي وDNSSEC](../../../windows-server/03-network-services/01-dns-server/labs/win-lab-03-01-dns-zones-dnssec/README.md) — المستوى الأساسي.
- [لاب 02-05-02: مناطق DNS المتكاملة مع AD والسجلات والتفويض والمنطقة الجذعية](../../../windows-server/02-active-directory/05-trusts-and-dns-integration/labs/win-lab-02-05-02-ad-integrated-dns-zones/README.md) — المستوى الأساسي.
- [لاب 03-01-02: DNS المنقسم بالسياسات وتفويض المنطقة الفرعية وأمان النقل](../../../windows-server/03-network-services/01-dns-server/labs/win-lab-03-01-02-dns-split-brain-delegation/README.md) — المستوى المتوسط.
- [لاب 03-01-03: البحث عن أعطال حل الأسماء — سجلات قديمة وتنظيف وحلقة إعادة توجيه وDNSSEC](../../../windows-server/03-network-services/01-dns-server/labs/win-lab-03-01-03-dns-resolution-failure-hunt/README.md) — المستوى المتقدم.
- لا يوجد بنك أسئلة لهذا الموضوع بعد.
- [وحدة 03-01: خادم DNS](../../../windows-server/03-network-services/01-dns-server/README.md) للشرح بالإنجليزية.
- مراجعة أنواع السجلات من منظور الشبكات: [كتاب CCNA v2.0 — القسم 4.4](../ccna-200-301-v2.0/04-services-and-security.md#topic-4.4).

<a id="topic-4.1.c"></a>
### 4.1.c — إعداد إعادة توجيه DNS والتوجيه الشرطي (Configure DNS forwarding and conditional forwarding)

#### الشرح

ضمن الهدف 4.1، يجب أن يقرر خادم DNS ماذا يفعل باستعلام عن اسم **ليس موثوقاً له** ولا موجوداً في ذاكرته المؤقتة. هناك طريقتان: أن يحل الاسم بنفسه **تكرارياً (Iteratively)** بدءاً من خوادم الجذر عبر **تلميحات الجذر (Root hints)**، أو أن **يعيد توجيه (Forward)** الاستعلام إلى خادم آخر يحله نيابة عنه **عودياً (Recursively)**.

**ترتيب القرار في خادم DNS على Windows:**

1. هل الخادم موثوق للمنطقة (Primary أو Secondary أو متكاملة مع AD)؟ يجيب مباشرة.
2. هل الإجابة في **الذاكرة المؤقتة (Cache)**؟
3. هل يطابق الاسم **معيد توجيه شرطياً (Conditional forwarder)**؟ يرسل الاستعلام لخوادمه فقط.
4. هل توجد **منطقة جذعية أو تفويض** للاسم؟ يتبع سجلات NS.
5. هل توجد **معيدات توجيه عامة (Forwarders)**؟ يرسل إليها بالترتيب.
6. وإلا يستخدم **تلميحات الجذر** (إلا إذا عُطل ذلك).

**معيدات التوجيه العامة (Forwarders):** قائمة عناوين على مستوى الخادم كله، تُستخدم لكل اسم لا يعرفه الخادم. الاستخدام النموذجي: خوادم DNS الداخلية تعيد التوجيه إلى خوادم DNS في الشبكة المحيطة أو خوادم المزود، فلا تخرج كل وحدات التحكم إلى الإنترنت مباشرة. ونقاط مهمة:

- تُجرب العناوين بالترتيب، ولكل منها مهلة (**Timeout**) قيمتها الافتراضية **3 ثوانٍ**.
- الخيار **«Use root hints if no forwarders are available»** مفعل افتراضياً؛ إن عُطّل (`-UseRootHint $false`) يصبح الخادم «معتمداً كلياً» على المعيدات ويعيد فشلاً إن تعطلت.
- معيدات التوجيه العامة **إعداد خاص بكل خادم** ولا تُنسخ عبر AD؛ يجب ضبطها على كل وحدة تحكم.
- إذا عُطّلت **العودية (Recursion)** على الخادم بالكامل، تتوقف إعادة التوجيه أيضاً لأنها جزء من العودية.

**معيدات التوجيه الشرطية (Conditional forwarders):** ترسل استعلامات **نطاق أسماء معين** فقط إلى خوادم محددة. الاستخدامات الأشهر:

- الحل بين غابتين أو منظمتين (مثلاً عند إنشاء ثقة بين `corp.example.com` و`partner.example.net`).
- الحل الهجين: إرسال أسماء نقاط النهاية الخاصة في Azure إلى محلل Azure (القسم 4.1.d).
- إرسال نطاق داخلي يملكه خادم DNS غير Windows.

ويمكن **تخزين المعيد الشرطي في AD** ونسخه إلى كل خوادم DNS في المجال أو الغابة (نطاق Domain أو Forest)، فيُضبط مرة واحدة بدلاً من كل خادم. ولكل معيد شرطي مهلته الخاصة (افتراضياً 5 ثوانٍ في واجهة الإعداد، حسب الإصدار).

**مقارنة الخيارات الثلاثة لحل نطاق خارجي:**

| | معيد توجيه شرطي | منطقة جذعية | تفويض |
|---|---|---|---|
| ماذا يخزن | عناوين خوادم ثابتة تضعها أنت | SOA وNS وGlue من الطرف الآخر | سجلات NS داخل منطقتك الأم |
| التحديث عند تغيير خوادم الطرف الآخر | يدوي | تلقائي | يدوي |
| العلاقة | أي نطاق | أي نطاق | فقط منطقة **فرعية** لمنطقة تملكها |
| يحتاج نقل منطقة/وصول لخوادم الطرف الآخر | استعلامات فقط | يحتاج سماح الطرف الآخر بالاستعلام عن SOA/NS ونقلها | لا |
| ملاحظة | الأبسط، ويناسب الشبكات التي لا تسمح إلا بخوادم معينة | يناسب الشريك الذي يغير خوادمه | للهرمية داخل فضاء أسمائك |

**حلقة إعادة التوجيه (Forwarding loop):** إذا أعاد الخادم A التوجيه إلى B، وأعاد B التوجيه إلى A (عامةً أو شرطياً للنطاق نفسه)، يدور الاستعلام حتى المهلة وتعود SERVFAIL. صمم السلسلة باتجاه واحد دائماً.

**الذاكرة المؤقتة على الخادم:** الإجابات من المعيدات تُخزن حسب TTL، والإجابات السلبية تُخزن أيضاً. بعد تعديل إعادة التوجيه امسح ذاكرة الخادم (`Clear-DnsServerCache`) وذاكرة العميل (`Clear-DnsClientCache`) قبل الاختبار.

#### مثال عملي

مقر `corp.example.com` (وحدتا تحكم DC01 وDC02)، وغابة شريكة `partner.example.net` خوادمها `192.168.50.10` و`192.168.50.11`، وخادما DNS في الشبكة المحيطة `172.16.0.53` و`172.16.0.54` يخرجان إلى الإنترنت.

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

- **ضبط المعيدات العامة على وحدة تحكم واحدة** والظن أنها تُنسخ لباقي الوحدات.
- **إنشاء معيد شرطي غير مخزن في AD** على خادم واحد، فتختلف نتائج الحل باختلاف الخادم الذي يسأله العميل.
- **حلقة إعادة توجيه** بين خادمين، تظهر كمهلات وSERVFAIL متقطع.
- **إنشاء معيد شرطي ومنطقة جذعية للنطاق نفسه** على الخادم نفسه، فيتعذر التنبؤ بالسلوك؛ اختر آلية واحدة.
- **تعطيل Root hints مع معيدات غير موثوقة** فيتوقف حل أسماء الإنترنت عند تعطلها.
- **نسيان أن الطرف الآخر يحتاج معيداً شرطياً عكسياً** إلى نطاقك لكي تعمل الثقة في الاتجاهين.

#### استكشاف الأعطال

1. `Resolve-DnsName <name> -Server <dns>` على الخادم نفسه، ثم سؤال خوادم الطرف الآخر مباشرة: `Resolve-DnsName dc1.partner.example.net -Server 192.168.50.10`؛ إن فشل الثاني فالمشكلة في الشبكة أو خوادم الطرف الآخر لا في المعيد.
2. `Test-NetConnection 192.168.50.10 -Port 53` (وتذكر أن DNS يستخدم UDP 53 أيضاً، فقد يحجبه جدار ناري يسمح بـ TCP فقط أو العكس).
3. `Get-DnsServerForwarder` و`Get-DnsServerZone` على **كل** خادم للمقارنة.
4. `Clear-DnsServerCache` ثم أعد الاختبار لاستبعاد إجابة سلبية مخزنة.
5. لتتبع دقيق فعّل **DNS debug logging** أو سجل **DNS Server Analytical** مؤقتاً لرؤية الاستعلامات الصادرة.

#### نقاط مهمة للامتحان

- ترتيب الحل: الموثوقية ← الذاكرة ← المعيد الشرطي ← الجذعية/التفويض ← المعيدات العامة ← Root hints.
- المعيدات العامة إعداد **لكل خادم** ولا تُنسخ؛ والمعيدات الشرطية **يمكن تخزينها في AD** بنطاق Domain أو Forest.
- مهلة المعيد العام الافتراضية **3 ثوانٍ**، و`-UseRootHint $false` يجعل الخادم معتمداً على المعيدات فقط.
- تعطيل العودية يعطل إعادة التوجيه.
- الجذعية تتحدث تلقائياً عند تغيير خوادم الطرف الآخر؛ المعيد الشرطي لا.

#### أسئلة مراجعة

1. أنشأت معيداً شرطياً لـ `partner.example.net` على DC01، والمستخدمون الذين يستخدمون DC02 كخادم DNS لا يحلون أسماء الشريك. ما الحل الأمثل؟
   <details><summary>الإجابة</summary>إعادة إنشاء المعيد الشرطي مخزناً في AD (`-ReplicationScope Domain` أو `Forest`) فيُنسخ تلقائياً إلى كل خوادم DNS في النطاق المختار.</details>
2. خادمان داخليان: الأول يعيد التوجيه عامةً إلى الثاني، والثاني يعيد التوجيه عامةً إلى الأول. ما العرض المتوقع؟
   <details><summary>الإجابة</summary>حلقة إعادة توجيه: الاستعلامات عن أسماء الإنترنت تدور حتى المهلة وتنتهي بـ SERVFAIL أو بطء شديد.</details>
3. شريك يغير عناوين خوادم DNS عدة مرات في السنة ويسمح لك بالاستعلام عن سجلات NS لمنطقته. أيهما أنسب: معيد شرطي أم منطقة جذعية؟
   <details><summary>الإجابة</summary>منطقة جذعية، لأنها تحدّث قائمة خوادم الأسماء تلقائياً من الشريك، بينما المعيد الشرطي يحتاج تعديلاً يدوياً كلما تغيرت العناوين.</details>
4. فريق الأمن يريد ألا تتصل وحدات التحكم بخوادم الجذر على الإنترنت مطلقاً. ما الإعداد؟
   <details><summary>الإجابة</summary>ضبط المعيدات العامة إلى خوادم DNS المحيطة مع `-UseRootHint $false` على كل وحدة تحكم، ومنع منفذ 53 الصادر من وحدات التحكم إلى الإنترنت في الجدار الناري.</details>
5. لماذا قد يعطي أمر `Resolve-DnsName` نتيجة قديمة بعد تصحيح عنوان خادم في معيد شرطي؟
   <details><summary>الإجابة</summary>بسبب الذاكرة المؤقتة على خادم DNS (وعلى العميل)، بما فيها الإجابات السلبية. امسحها بـ `Clear-DnsServerCache` و`Clear-DnsClientCache`.</details>

#### اللابات وبنك الأسئلة

- [لاب 03-01: مناطق DNS والنقل الآمن والتوجيه الشرطي وDNSSEC](../../../windows-server/03-network-services/01-dns-server/labs/win-lab-03-01-dns-zones-dnssec/README.md) — المستوى الأساسي.
- [لاب 02-01: الغابة الأولى ووحدة تحكم إضافية](../../../windows-server/02-active-directory/01-adds-deployment/labs/win-lab-02-01-first-domain-controller/README.md) — المستوى الأساسي.
- [لاب 02-05-02: مناطق DNS المتكاملة مع AD والمنطقة الجذعية](../../../windows-server/02-active-directory/05-trusts-and-dns-integration/labs/win-lab-02-05-02-ad-integrated-dns-zones/README.md) — المستوى الأساسي.
- [لاب 02-05: DNS بين الغابات وثقة الغابة](../../../windows-server/02-active-directory/05-trusts-and-dns-integration/labs/win-lab-02-05-forest-trust-dns/README.md) — المستوى المتوسط.
- [لاب 03-01-02: DNS المنقسم بالسياسات وتفويض المنطقة الفرعية](../../../windows-server/03-network-services/01-dns-server/labs/win-lab-03-01-02-dns-split-brain-delegation/README.md) — المستوى المتوسط.
- [لاب 03-01-03: البحث عن أعطال حل الأسماء — بما فيها حلقة إعادة التوجيه](../../../windows-server/03-network-services/01-dns-server/labs/win-lab-03-01-03-dns-resolution-failure-hunt/README.md) — المستوى المتقدم.
- لا يوجد بنك أسئلة لهذا الموضوع بعد.
- [وحدة 03-01: خادم DNS](../../../windows-server/03-network-services/01-dns-server/README.md) و[وحدة 02-05: الثقة وتكامل DNS](../../../windows-server/02-active-directory/05-trusts-and-dns-integration/README.md).

<a id="topic-4.1.d"></a>
### 4.1.d — إعداد حل أسماء DNS في البيئة الهجينة (Configure DNS name resolution in a hybrid environment)

#### الشرح

هذا هو الموضوع الهجين في الهدف 4.1. عندما تمتد الشبكة إلى Azure عبر **VPN موقع إلى موقع (Site-to-Site VPN)** أو **ExpressRoute**، يظهر اتجاهان للحل يجب أن يعملا معاً:

1. **من Azure إلى المحلي:** أجهزة Azure تحتاج حل `corp.example.com` لتنضم إلى المجال وتجد وحدات التحكم.
2. **من المحلي إلى Azure:** الخوادم والمستخدمون في المقر يحتاجون حل أسماء موارد Azure الخاصة، خصوصاً **نقاط النهاية الخاصة (Private endpoints)** مثل `storacct.file.core.windows.net` التي يجب أن تُحل إلى عنوان خاص داخل الشبكة الافتراضية لا إلى العنوان العام.

**مكونات DNS في Azure:**

| المكون | الوصف |
|---|---|
| **DNS المقدم من Azure (Azure-provided DNS)** | يعمل على العنوان الافتراضي الثابت **`168.63.129.16`**، يحل أسماء الأجهزة داخل الشبكة الافتراضية وأسماء الإنترنت ومناطق Private DNS المرتبطة. **لا يمكن الوصول إليه من خارج Azure** (لا من المقر عبر VPN) |
| **مناطق DNS الخاصة (Azure Private DNS zones)** | مناطق مُدارة لا تُرى إلا من الشبكات الافتراضية **المرتبطة بها (Virtual network links)**؛ ويمكن تفعيل **التسجيل التلقائي (Auto-registration)** لأجهزة الشبكة الافتراضية، والشبكة الافتراضية الواحدة لها منطقة تسجيل تلقائي واحدة فقط |
| **Azure DNS Private Resolver** | خدمة مُدارة فيها **نقطة نهاية واردة (Inbound endpoint)** بعنوان IP خاص يستقبل الاستعلامات من المقر، و**نقطة نهاية صادرة (Outbound endpoint)** مع **مجموعة قواعد إعادة توجيه (DNS forwarding ruleset)** ترسل نطاقات معينة (مثل `corp.example.com`) إلى خوادم DNS المحلية. كل نقطة تحتاج **شبكة فرعية مخصصة ومفوضة** للخدمة |
| **خوادم DNS مخصصة على الشبكة الافتراضية** | إعداد **DNS servers** للشبكة الافتراضية (أو لبطاقة شبكة بعينها) يحدد ما تعطيه Azure DHCP للأجهزة: Azure-provided (الافتراضي) أو عناوين مخصصة مثل وحدات تحكم في Azure |
| **Azure DNS العام (Public zones)** | استضافة مناطق عامة على الإنترنت؛ ليس حلاً للأسماء الداخلية |

**التصميمان الشائعان:**

**أ) وحدات تحكم بالمجال في Azure (الأكثر شيوعاً في سياق Windows Server):** تُنشر وحدتا تحكم بـ DNS في الشبكة الافتراضية، ويُضبط **DNS servers** للشبكة الافتراضية على عنوانيهما. هاتان الوحدتان:
- تحلان `corp.example.com` لأنهما تحملان المنطقة المتكاملة مع AD.
- تعيدان توجيه كل ما سواه **إلى `168.63.129.16`** كمعيد عام (أو معيد شرطي لنطاقات `privatelink`)، فتحلان أسماء نقاط النهاية الخاصة ومناطق Private DNS المرتبطة.
- وفي المقر يُنشأ **معيد شرطي** لنطاق خدمة Azure (مثل `file.core.windows.net`) يشير إلى وحدتي التحكم في Azure، لأن خوادم المقر لا تستطيع الوصول إلى `168.63.129.16` مباشرة.

**ب) Azure DNS Private Resolver (دون خوادم DNS تديرها بنفسك في Azure):**
- في المقر: معيد شرطي لنطاق الخدمة يشير إلى **عنوان نقطة النهاية الواردة**.
- في Azure: مجموعة قواعد إعادة توجيه مرتبطة بالشبكة الافتراضية ترسل `corp.example.com` عبر **نقطة النهاية الصادرة** إلى وحدات التحكم المحلية.

**نقاط النهاية الخاصة وDNS:** عند إنشاء نقطة نهاية خاصة لحساب تخزين، تُنشأ منطقة Private DNS باسم مثل **`privatelink.file.core.windows.net`** وفيها سجل A بالعنوان الخاص، ويتحول الاسم العام `storacct.file.core.windows.net` إلى CNAME نحو `storacct.privatelink.file.core.windows.net`. والتوصية لـ DNS المحلي أن يُنشأ المعيد الشرطي **لنطاق الخدمة العام** (مثل `file.core.windows.net`) نحو المحلل في Azure، فتتبع سلسلة CNAME وتنتهي إلى العنوان الخاص. ولا يُنشأ في المقر منطقة محلية باسم `privatelink...` بسجلات يدوية إلا كحل مؤقت، لأنها تنفصل عن الواقع عند أي تغيير.

**قواعد مهمة لأجهزة Azure:**

- لا تضبط عنوان IP أو DNS **ثابتاً داخل نظام التشغيل** في جهاز Azure؛ اترك البطاقة على DHCP، واضبط العنوان الثابت وخوادم DNS من إعدادات بطاقة الشبكة أو الشبكة الافتراضية في Azure. التعديل داخل الضيف قد يقطع الاتصال بالجهاز.
- بعد تغيير DNS servers للشبكة الافتراضية يجب **إعادة تشغيل الأجهزة** (أو تجديد DHCP) لتأخذ الإعداد الجديد.
- لكي تنضم أجهزة Azure إلى المجال يجب أن يكون DNS للشبكة الافتراضية وحدات تحكم (أو محللاً يعيد التوجيه إليها) قبل الانضمام.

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

لكن انتبه: لأن وحدتي التحكم في Azure جزء من الغابة نفسها، فالمعيد الشرطي المنسوخ بنطاق Forest سيصلهما أيضاً فيعيدان التوجيه إلى نفسيهما. الحل أن يكون نطاق النسخ **قسم تطبيق مخصصاً** يضم وحدات المقر فقط، أو أن يُنشأ المعيد الشرطي غير مخزن في AD على خوادم المقر وحدها.

**4) التحقق من خادم في المقر** (مخرجات تمثيلية):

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

- **وضع `168.63.129.16` كمعيد على خوادم DNS في المقر**؛ هذا العنوان لا يُصل إليه إلا من داخل Azure.
- **ترك الشبكة الافتراضية على Azure-provided DNS** ثم محاولة ضم أجهزة Azure إلى المجال فتفشل لعدم وجود سجلات SRV.
- **ضبط IP ثابت داخل نظام تشغيل جهاز Azure** فيفقد الاتصال بعد إعادة التشغيل أو التغيير.
- **عدم ربط منطقة Private DNS بالشبكة الافتراضية** التي يستعلم منها المحلل أو وحدات التحكم، فتعود الإجابة بالعنوان العام.
- **إنشاء منطقة `privatelink` محلية بسجلات يدوية** في المقر، ثم تتغير العناوين في Azure فيتعطل الوصول.
- **حلقة إعادة توجيه** بسبب نسخ معيد شرطي بنطاق Forest إلى وحدات التحكم في Azure نفسها.
- **نسيان إعادة تشغيل أجهزة Azure** بعد تعديل DNS servers للشبكة الافتراضية.

#### استكشاف الأعطال

1. على جهاز Azure: `ipconfig /all` لمعرفة خوادم DNS التي أعطاها Azure DHCP؛ يجب أن تطابق إعداد الشبكة الافتراضية أو البطاقة.
2. من المقر: `Resolve-DnsName corpfiles01.file.core.windows.net -Server 10.100.1.4`؛ إن نجح هنا وفشل عبر DNS المقر فالمشكلة في المعيد الشرطي المحلي.
3. إن رجع العنوان العام بدل الخاص: تحقق من ربط منطقة `privatelink` بالشبكة الافتراضية الصحيحة ومن وجود سجل A فيها.
4. `Test-NetConnection 10.100.1.4 -Port 53` ومراجعة مجموعات أمان الشبكة (NSG) والجدار الناري المحلي لـ UDP وTCP 53 عبر النفق.
5. مع Private Resolver: تحقق من أن مجموعة القواعد مرتبطة بالشبكة الافتراضية وأن نقطة النهاية الصادرة تصل إلى وحدات التحكم المحلية.

#### نقاط مهمة للامتحان

- **`168.63.129.16`** هو DNS المقدم من Azure، ويُصل إليه **من داخل Azure فقط**.
- مناطق **Private DNS** تُرى فقط من الشبكات الافتراضية المرتبطة بها، والتسجيل التلقائي يدعم منطقة تسجيل واحدة لكل شبكة افتراضية.
- **Azure DNS Private Resolver**: نقطة **واردة** للاستعلامات من المقر، ونقطة **صادرة** مع **ruleset** لإرسال النطاقات المحلية إلى DNS المحلي.
- من المقر إلى نقاط النهاية الخاصة: **معيد شرطي لنطاق الخدمة** (مثل `file.core.windows.net`) نحو محلل في Azure.
- في أجهزة Azure يُضبط DNS والعنوان الثابت **من Azure** لا داخل الضيف، وتُعاد الأجهزة للتشغيل بعد تغيير DNS الشبكة الافتراضية.

#### أسئلة مراجعة

1. أنشأت جهازين في Azure وتريد ضمهما إلى `corp.example.com`، والشبكة الافتراضية متصلة بالمقر عبر VPN. فشل الانضمام بخطأ عدم العثور على وحدة تحكم. ما الإعداد الناقص؟
   <details><summary>الإجابة</summary>خوادم DNS للشبكة الافتراضية ما زالت على Azure-provided DNS الذي لا يعرف `corp.example.com`. اضبطها على عناوين وحدات تحكم (في Azure أو في المقر عبر VPN)، ثم أعد تشغيل الجهازين.</details>
2. مسؤول أضاف `168.63.129.16` كمعيد على خوادم DNS في المقر لحل نقاط النهاية الخاصة، ولم ينجح. لماذا؟
   <details><summary>الإجابة</summary>هذا العنوان لا يُصل إليه إلا من داخل Azure. يجب إرسال الاستعلامات إلى محلل داخل Azure: نقطة نهاية واردة في Azure DNS Private Resolver أو خوادم DNS في الشبكة الافتراضية تعيد التوجيه إلى `168.63.129.16`.</details>
3. مستخدم في المقر يحل `corpfiles01.file.core.windows.net` إلى عنوان عام رغم وجود نقطة نهاية خاصة. ما المرجح؟
   <details><summary>الإجابة</summary>DNS المقر يرسل الاستعلام إلى الإنترنت، لعدم وجود معيد شرطي لنطاق الخدمة نحو محلل Azure، أو لأن منطقة `privatelink.file.core.windows.net` غير مرتبطة بالشبكة الافتراضية التي يستعلم منها ذلك المحلل.</details>
4. شركة لا تريد إدارة أي خوادم DNS في Azure، وتحتاج أن تحل أجهزة Azure الأسماء المحلية وأن يحل المقر نقاط النهاية الخاصة. ما الخدمة؟
   <details><summary>الإجابة</summary>Azure DNS Private Resolver: نقطة نهاية واردة يشير إليها معيد شرطي في المقر، ونقطة نهاية صادرة مع قواعد إعادة توجيه لنطاق `corp.example.com` إلى DNS المحلي.</details>
5. لماذا يُعد ضبط عنوان IP ثابت داخل Windows في جهاز Azure خطأً، وما البديل؟
   <details><summary>الإجابة</summary>لأن Azure يعطي العنوان عبر DHCP المرتبط ببطاقة الشبكة، والعنوان اليدوي قد لا يطابق ما يعرفه Azure فيفقد الجهاز الاتصال. البديل ضبط العنوان الخاص كـ Static في إعدادات بطاقة الشبكة في Azure مع ترك Windows على DHCP.</details>

#### اللابات وبنك الأسئلة

- لا يوجد في المستودع حالياً لاب لحل الأسماء الهجين مع Azure، ولا بنك أسئلة لهذا الموضوع.
- [وحدة 03-01: خادم DNS](../../../windows-server/03-network-services/01-dns-server/README.md) — أقرب وحدة، وفيها المعيدات الشرطية وذكر Azure DNS Private Resolver.
- [لاب 03-01: مناطق DNS والتوجيه الشرطي](../../../windows-server/03-network-services/01-dns-server/labs/win-lab-03-01-dns-zones-dnssec/README.md) — المستوى الأساسي، لتطبيق المعيد الشرطي الذي يقوم عليه الحل الهجين.
- القسم [4.1.c](#topic-4.1.c) لإعادة التوجيه، والقسم [4.2.b](#topic-4.2.b) لعناوين الشبكات الافتراضية.

<a id="topic-4.1.e"></a>
### 4.1.e — تنفيذ سياسات DNS (Implement DNS policies)

#### الشرح

ضمن الهدف 4.1، تتيح **سياسات DNS (DNS policies)**، المتوفرة منذ Windows Server 2016، أن يجيب خادم DNS بإجابات مختلفة عن السؤال نفسه حسب **من سأل** و**كيف** و**متى**. من دونها يعطي الخادم الإجابة نفسها لكل الناس.

**مكونات السياسات:**

| المكون | الوصف | الأمر |
|---|---|---|
| **شبكة العملاء الفرعية (Client subnet)** | مجموعة مسماة من شبكات IPv4/IPv6 تمثل فئة من العملاء | `Add-DnsServerClientSubnet` |
| **نطاق المنطقة (Zone scope)** | نسخة إضافية من سجلات المنطقة نفسها بقيم مختلفة؛ لكل منطقة نطاق افتراضي، ويمكن إضافة نطاقات أخرى | `Add-DnsServerZoneScope` |
| **نطاق العودية (Recursion scope)** | مجموعة إعدادات عودية (مفعلة أو معطلة، ومعيدات توجيه خاصة) | `Add-DnsServerRecursionScope` |
| **السياسة (Policy)** | معايير + إجراء + أولوية | `Add-DnsServerQueryResolutionPolicy` وغيرها |

**أنواع السياسات:**

1. **سياسات حل الاستعلامات (Query resolution policies):** تحدد كيف يُجاب عن استعلام: من أي نطاق منطقة، أو يُرفض، أو يُتجاهل. وتكون على **مستوى الخادم** أو **مستوى المنطقة**.
2. **سياسات العودية (Recursion policies):** تحدد هل يُسمح بالعودية لهذا العميل وبأي معيدات. أساس DNS المنقسم (Split-brain) على خادم واحد: عودية للعملاء الداخليين فقط.
3. **سياسات نقل المنطقة (Zone transfer policies):** تسمح بنقل المنطقة أو تمنعه حسب معايير.

**المعايير (Criteria):**

| المعيار | المثال |
|---|---|
| `ClientSubnet` | العميل من شبكة الفرع |
| `TransportProtocol` | UDP أو TCP |
| `InternetProtocol` | IPv4 أو IPv6 |
| `ServerInterfaceIP` | الواجهة التي وصل عليها الاستعلام (داخلية أو خارجية) |
| `FQDN` | الاسم المسؤول عنه، ويدعم `*` مثل `*.malware.example.net` |
| `QType` | نوع السجل: A أو AAAA أو ANY... |
| `TimeOfDay` | وقت الاستعلام حسب ساعة الخادم |

صيغة المعيار: عامل `EQ` (يساوي) أو `NE` (لا يساوي) ثم قائمة قيم، مثل `-ClientSubnet 'EQ,BranchSubnet'`. وإذا تعددت المعايير في سياسة واحدة يحدد `-Condition` العلاقة بينها: **AND** (الافتراضي) أو **OR**.

**الإجراءات (Actions):** **ALLOW** (الإجابة، من نطاق المنطقة المحدد)، و**DENY** (رد بـ REFUSED)، و**IGNORE** (إسقاط الاستعلام دون رد). وتُقيّم السياسات حسب **ترتيب المعالجة (ProcessingOrder)** الأصغر أولاً، وأول سياسة تطابق تُطبق.

**التوزيع بالأوزان:** في `-ZoneScope` يمكن ذكر عدة نطاقات بأوزان، مثل `'DC1Scope,3;DC2Scope,1'`، فيجيب الخادم من النطاق الأول بنسبة 3 من 4 استعلامات تقريباً ومن الثاني بنسبة 1 من 4. هذا يستخدم لموازنة الحمل بين مراكز بيانات.

**السيناريوهات الشائعة:**

- **DNS المنقسم (Split-brain):** سجل `www` يعيد عنواناً داخلياً للموظفين وعاماً للزوار، من خادم واحد.
- **الإدارة حسب الموقع الجغرافي (Geo-location):** فرع الرياض يحصل على عنوان الخادم في الرياض، وفرع جدة على خادم جدة.
- **حسب الوقت:** تحويل جزء من الحمل إلى مركز بيانات آخر في ساعات الذروة.
- **الحجب والتصفية:** رفض أو تجاهل استعلامات أسماء ضارة معروفة، أو استعلامات من شبكات مسيئة، أو نوع `ANY`.
- **تقييد العودية:** منع الخادم من أن يكون محللاً مفتوحاً للإنترنت.

**قيود مهمة:** السياسات وشبكات العملاء **تُخزن في إعدادات كل خادم** ولا تُنسخ عبر AD، فيجب إنشاؤها على كل خادم DNS يُفترض أن يطبقها (بسكربت واحد يُشغل على الجميع). ونطاقات المناطق خصوصاً مع المناطق المتكاملة مع AD لها اعتبارات نسخ تختلف حسب السيناريو والإصدار، فارجع إلى التوثيق عند تصميمها. وتعتمد السياسات المبنية على `ClientSubnet` على عنوان **من أرسل الاستعلام فعلاً**؛ إذا مرت استعلامات العملاء عبر خادم DNS وسيط يعيد التوجيه، فسيرى الخادم عنوان الوسيط لا عنوان العميل.

#### مثال عملي

**السيناريو 1 — الموقع الجغرافي:** التطبيق `app.corp.example.com` موجود في الرياض (`10.10.20.50`) وجدة (`10.30.20.50`). عملاء جدة على `10.30.0.0/16`.

```powershell
Add-DnsServerClientSubnet -Name 'JeddahSubnet' -IPv4Subnet '10.30.0.0/16'
Add-DnsServerZoneScope -ZoneName 'apps.example.net' -Name 'JeddahScope'
Add-DnsServerResourceRecord -ZoneName 'apps.example.net' -A -Name 'app' -IPv4Address '10.10.20.50'
Add-DnsServerResourceRecord -ZoneName 'apps.example.net' -ZoneScope 'JeddahScope' -A -Name 'app' -IPv4Address '10.30.20.50'
Add-DnsServerQueryResolutionPolicy -Name 'JeddahPolicy' -Action ALLOW `
    -ClientSubnet 'EQ,JeddahSubnet' -ZoneScope 'JeddahScope,1' -ZoneName 'apps.example.net'
```

**السيناريو 2 — حجب نطاق ضار على مستوى الخادم:**

```powershell
Add-DnsServerQueryResolutionPolicy -Name 'BlockBadDomain' -Action IGNORE -FQDN 'EQ,*.bad.example.org' -ProcessingOrder 1
```

**السيناريو 3 — عودية للداخل فقط (خادم بواجهتين):**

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

- **إنشاء السياسات على خادم واحد** والتوقع أن تنتقل إلى باقي خوادم DNS عبر AD.
- **الاعتماد على `ClientSubnet` بينما الاستعلامات تمر عبر خادم وسيط** فيرى الخادم عنوان الوسيط فقط.
- **ترتيب معالجة خاطئ** فتطابق سياسة عامة قبل سياسة خاصة.
- **نسيان إضافة السجل في نطاق المنطقة الجديد** فيرجع للعميل رد فارغ بدلاً من السجل.
- **استخدام DENY حين يكون IGNORE أنسب** (أو العكس): DENY يرد بـ REFUSED فيعرف المرسل أن الخادم موجود، وIGNORE يسقط الاستعلام بصمت.
- **تعطيل العودية على النطاق الافتراضي `.`** دون إنشاء سياسة تعيدها للعملاء الداخليين، فيتوقف حل أسماء الإنترنت للجميع.

#### استكشاف الأعطال

1. `Get-DnsServerQueryResolutionPolicy` (على مستوى الخادم ومع `-ZoneName` لكل منطقة) للتحقق من المعايير والترتيب وحالة التفعيل.
2. `Get-DnsServerClientSubnet` و`Get-DnsServerZoneScope -ZoneName <zone>` و`Get-DnsServerResourceRecord -ZoneScope <scope>`.
3. اختبر من جهاز في الشبكة الفرعية المقصودة نفسها، أو تحقق من عنوان المصدر الذي يراه الخادم.
4. فعّل سجل **DNS Server Audit** و**Analytical** لرؤية الاستعلام والسياسة التي طابقته.
5. عطّل السياسة مؤقتاً (`Set-DnsServerQueryResolutionPolicy -IsEnabled $false`) لعزل أثرها.

#### نقاط مهمة للامتحان

- السياسات منذ **Windows Server 2016**: حل الاستعلامات، والعودية، ونقل المنطقة.
- المكونات: **Client subnet** و**Zone scope** و**Recursion scope** والسياسة.
- المعايير: ClientSubnet وTransportProtocol وInternetProtocol وServerInterfaceIP وFQDN وQType وTimeOfDay، بعامل EQ/NE.
- الإجراءات: **ALLOW** و**DENY** و**IGNORE**، والترتيب بـ **ProcessingOrder**.
- السياسات **لا تُنسخ عبر AD**؛ تُنشأ على كل خادم.
- Split-brain على خادم واحد: نطاقا منطقة + سياسة حل، وعودية للداخل فقط عبر Recursion scope.

#### أسئلة مراجعة

1. تريد أن يحصل موظفو الداخل على `www.example.net = 10.0.50.10` والزوار من الإنترنت على `203.0.113.10`، من خادم DNS واحد بواجهتين. ما المكونات المطلوبة؟
   <details><summary>الإجابة</summary>نطاق منطقة داخلي فيه السجل الداخلي، وسياسة حل استعلامات تختار النطاق الداخلي عندما يصل الاستعلام على الواجهة الداخلية (`ServerInterfaceIP`) أو من الشبكات الداخلية (`ClientSubnet`)، ويبقى النطاق الافتراضي بالعنوان العام. ويُضاف نطاق عودية يسمح بالعودية للداخل فقط.</details>
2. أنشأت سياسة جغرافية على DC01، وعملاء جدة الذين يستخدمون DC02 لا يحصلون على عنوان جدة. لماذا؟
   <details><summary>الإجابة</summary>السياسات وشبكات العملاء لا تُنسخ عبر AD؛ يجب إنشاؤها على DC02 أيضاً.</details>
3. ما الفرق العملي بين الإجراءين DENY وIGNORE؟
   <details><summary>الإجابة</summary>DENY يرد على العميل برمز REFUSED، أما IGNORE فلا يرد إطلاقاً فينتظر العميل حتى المهلة. IGNORE مفيد ضد الاستعلامات المسيئة لأنه لا يكشف وجود الخادم ولا يولد حركة رد.</details>
4. كيف توزع الإجابات عن `app` بنسبة 75% لمركز البيانات A و25% لمركز البيانات B؟
   <details><summary>الإجابة</summary>نطاقا منطقة (ScopeA وScopeB) بسجلين مختلفين، وسياسة حل استعلامات بـ `-ZoneScope 'ScopeA,3;ScopeB,1'`.</details>
5. سياسة حسب شبكة العميل لا تعمل لأن كل عملاء الفروع يسألون خادم DNS محلياً في الفرع يعيد التوجيه إلى خادم المقر الذي يحمل السياسة. ما السبب؟
   <details><summary>الإجابة</summary>خادم المقر يرى عنوان خادم الفرع الوسيط لا عناوين العملاء، فلا يطابق `ClientSubnet`. الحل تطبيق السياسة على خادم الفرع، أو بناء المعيار على عنوان الخادم الوسيط.</details>

#### اللابات وبنك الأسئلة

- [لاب 03-01: مناطق DNS والنقل الآمن والتوجيه الشرطي وDNSSEC](../../../windows-server/03-network-services/01-dns-server/labs/win-lab-03-01-dns-zones-dnssec/README.md) — المستوى الأساسي.
- [لاب 03-01-02: DNS المنقسم بالسياسات وتفويض المنطقة الفرعية وأمان النقل](../../../windows-server/03-network-services/01-dns-server/labs/win-lab-03-01-02-dns-split-brain-delegation/README.md) — المستوى المتوسط.
- لا يوجد لاب متقدم لسياسات DNS حالياً، ولا بنك أسئلة لهذا الموضوع.
- [وحدة 03-01: خادم DNS](../../../windows-server/03-network-services/01-dns-server/README.md) للشرح بالإنجليزية.
