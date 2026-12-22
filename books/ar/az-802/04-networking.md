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

**السجلات الديناميكية:** أجهزة Windows تسجل سجل A الخاص بها بنفسها (خدمة DHCP Client أو DNS Client)، والأمر `ipconfig /registerdns` يفرض ذلك. والسجلات المحذوفة في المناطق المتكاملة مع AD لا تُمحى فوراً؛ بل تُعلَّم بالخاصية `dNSTombstoned` لكي ينتقل الحذف إلى باقي وحدات التحكم عبر النسخ المتماثل، ثم تُزال نهائياً بعد فترة احتفاظ يحددها إعداد الخادم `DsTombstoneInterval`.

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

وفي Windows، النقل **معطل افتراضياً في المناطق المتكاملة مع AD** (لأنها تُنسخ عبر AD)، وفي المناطق الملفية يُسمح به افتراضياً **فقط للخوادم المدرجة في تبويب Name Servers** (سجلات NS للمنطقة). والأفضل دائماً تعطيله إن لم يُحتج إليه، أو السماح به لعناوين IP محددة.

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

1. `Resolve-DnsName app01.corp.example.com -Server DC01 -DnsOnly` لسؤال خادم بعينه عبر بروتوكول DNS فقط (دون LLMNR أو NetBIOS).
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

ويمكن **تخزين المعيد الشرطي في AD** ونسخه إلى كل خوادم DNS في المجال أو الغابة (نطاق Domain أو Forest)، فيُضبط مرة واحدة بدلاً من كل خادم. ولكل معيد شرطي مهلته الخاصة (`-ForwarderTimeout`)، وهي قيمة بين 0 و15 ثانية، وتعرض واجهة DNS Manager عادةً 5 ثوانٍ عند الإنشاء.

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

**الإجراءات (Actions):** **ALLOW** (الإجابة، من نطاق المنطقة المحدد)، و**DENY** (رد بـ REFUSED)، و**IGNORE** (إسقاط الاستعلام دون رد). وتُقيّم السياسات حسب **ترتيب المعالجة (ProcessingOrder)** الأصغر أولاً داخل كل نوع، وأول سياسة تطابق تُطبق. ويطبق الخادم سياسات مستوى الخادم أولاً، ثم سياسات مستوى المنطقة، ثم سياسات العودية. وسياسات مستوى الخادم على الاستعلامات الواردة لا تملك إلا DENY أو IGNORE (مثل قوائم الحجب)، أما ALLOW مع نطاقات المنطقة فهو لسياسات مستوى المنطقة.

**التوزيع بالأوزان:** في `-ZoneScope` يمكن ذكر عدة نطاقات بأوزان، مثل `'DC1Scope,3;DC2Scope,1'`، فيجيب الخادم من النطاق الأول بنسبة 3 من 4 استعلامات تقريباً ومن الثاني بنسبة 1 من 4. هذا يستخدم لموازنة الحمل بين مراكز بيانات.

**السيناريوهات الشائعة:**

- **DNS المنقسم (Split-brain):** سجل `www` يعيد عنواناً داخلياً للموظفين وعاماً للزوار، من خادم واحد.
- **الإدارة حسب الموقع الجغرافي (Geo-location):** فرع الرياض يحصل على عنوان الخادم في الرياض، وفرع جدة على خادم جدة.
- **حسب الوقت:** تحويل جزء من الحمل إلى مركز بيانات آخر في ساعات الذروة.
- **الحجب والتصفية:** رفض أو تجاهل استعلامات أسماء ضارة معروفة، أو استعلامات من شبكات مسيئة، أو نوع `ANY`.
- **تقييد العودية:** منع الخادم من أن يكون محللاً مفتوحاً للإنترنت.

**قيود مهمة:** السياسات وشبكات العملاء **تُخزن في إعدادات كل خادم** ولا تُنسخ عبر AD، فيجب إنشاؤها على كل خادم DNS يُفترض أن يطبقها (بسكربت واحد، أو بتمرير ناتج `Get-DnsServerQueryResolutionPolicy` إلى `Add-DnsServerQueryResolutionPolicy -ComputerName <server>`). أما **نطاقات المنطقة وسجلاتها في منطقة متكاملة مع AD فتُنسخ عبر AD** مع المنطقة. والتحديث الديناميكي والتنظيف لا يعملان إلا على **النطاق الافتراضي** للمنطقة؛ النطاقات الإضافية تُدار سجلاتها يدوياً. وتعتمد السياسات المبنية على `ClientSubnet` على عنوان **من أرسل الاستعلام فعلاً**؛ إذا مرت استعلامات العملاء عبر خادم DNS وسيط يعيد التوجيه، فسيرى الخادم عنوان الوسيط لا عنوان العميل.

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

<a id="topic-4.1.f"></a>
### 4.1.f — تنفيذ امتدادات أمان DNS (Implement DNS security extensions (DNSSEC))

#### الشرح

آخر موضوعات الهدف 4.1. بروتوكول DNS الأصلي لا يملك أي وسيلة لإثبات أن الإجابة صحيحة، فيستطيع مهاجم في مسار الشبكة، أو بهجوم **تسميم الذاكرة المؤقتة (Cache poisoning)**، أن يعطي العميل عنواناً مزيفاً. **DNSSEC** يضيف **توقيعات رقمية** إلى سجلات المنطقة، فيستطيع **المحلل المتحقق (Validating resolver)** التأكد أن الإجابة صادرة عن صاحب المنطقة ولم تتغير، وأن الاسم غير الموجود غير موجود فعلاً. ولاحظ أن DNSSEC يوفر **الأصالة والسلامة (Authenticity and integrity)** وليس **السرية**؛ الاستعلامات والإجابات تبقى غير مشفرة.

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

- يُوقّع على خادم واحد يسمى **مدير المفاتيح (Key Master)** للمنطقة، وهو من يولد المفاتيح ويديرها ويدورها تلقائياً. ويمكن نقل الدور لخادم آخر.
- في المناطق المتكاملة مع AD تُنسخ المنطقة الموقعة (ومفاتيحها إن خُزنت في AD) إلى وحدات التحكم ضمن نطاق نسخها، وتدعم **التوقيع الفوري (Online signing)**، أي أن التحديثات الديناميكية تُوقع تلقائياً.
- خياران عند التوقيع: **الإعدادات الموصى بها (Use recommended settings / `-SignWithDefault`)** أو تخصيص المعاملات (الخوارزمية مثل RSA/SHA-256 أو ECDSA، وطول المفتاح، وNSEC أو NSEC3، ومدد التدوير).
- **سجل DS لا يُنشأ تلقائياً في المنطقة الأم:** عند التوقيع يكتب الخادم ملفاً يبدأ اسمه بـ `dsset-` متبوعاً باسم المنطقة في مجلد DNS (`%SystemRoot%\System32\dns\`)، يحوي سجلات DS لتُضاف يدوياً في المنطقة الأم (أو تُرسل للمسجل في المناطق العامة).

**مرتكزات الثقة (Trust anchors):** التحقق تقوم به خوادم DNS **غير الموثوقة (Non-authoritative)** للمنطقة، أي التي تحل اسمها عودياً؛ والخادم الذي يستضيف المنطقة يجيب من بياناته ولا يحتاج مرتكز ثقة لها. ولكي يتحقق الخادم غير الموثوق، يجب أن يثق بمفتاح المنطقة العام (أو بسلسلة تبدأ من الجذر). في الشبكة الداخلية التي لا ترتبط بالجذر العام، يُوزع **مرتكز الثقة** (DNSKEY أو DS للمنطقة) إلى هذه الخوادم. ويستطيع Windows توزيعه عبر AD: على وحدات التحكم تُخزن مرتكزات الثقة في قسم الغابة فتصل إلى كل وحدات التحكم في الغابة، لكن التوزيع **غير مفعل افتراضياً** (`DistributeTrustAnchor` قيمته None) ويُفعل بـ `-DistributeTrustAnchor DnsKey`. وعلى الخوادم المستقلة تُحفظ في الملف `TrustAnchors.dns`. وتظهر في حاوية **Trust Points** في وحدة DNS.

**دور العملاء ونقطة جوهرية في الامتحان:** عميل Windows **محلل جذعي لا يتحقق بنفسه (Non-validating stub resolver)**؛ خادم DNS هو من يتحقق. يخبر الخادمُ العميلَ بنجاح التحقق عبر بت **AD (Authenticated Data)**. ولإلزام العميل بأن يقبل فقط الإجابات التي تحقق منها الخادم لنطاق معين يُستخدم **جدول سياسة حل الأسماء (Name Resolution Policy Table — NRPT)**، ويوزع عادة عبر Group Policy: **Computer Configuration > Policies > Windows Settings > Name Resolution Policy**. وإذا فشل التحقق، يرد الخادم بـ SERVFAIL ولا يحصل العميل على الإجابة.

**إلغاء التوقيع:** `Invoke-DnsServerZoneUnsign`، مع ضرورة إزالة سجل DS من المنطقة الأم أولاً، وإلا اعتُبرت المنطقة مزيفة لدى المحللات المتحققة.

#### مثال عملي

توقيع `corp.example.com` بالإعدادات الموصى بها، وتوزيع مرتكز الثقة عبر AD، وإلزام العملاء بالتحقق. الخادم المتحقق هنا `RDNS01`: خادم DNS على وحدة تحكم في مجال آخر من الغابة نفسها (`emea.corp.example.com`) **لا يستضيف** المنطقة `corp.example.com` بل يحل أسماءها عودياً، ويسأله عملاء الفرع:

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
- **عدم توزيع مرتكز الثقة** (التوزيع غير مفعل افتراضياً)، فلا تستطيع خوادم DNS غير الموثوقة للمنطقة التحقق منها ولا تضع بت AD.
- **تطبيق NRPT يطلب التحقق قبل أن تصبح الخوادم قادرة عليه**، فيفقد العملاء حل الأسماء في ذلك النطاق.
- **إهمال تزامن الوقت**: التوقيعات لها فترة صلاحية، وانحراف الساعة الكبير يجعلها تبدو منتهية أو لم تبدأ.

#### استكشاف الأعطال

1. `Resolve-DnsName <name> -DnssecOk -Server <dns>`: هل تظهر سجلات RRSIG؟ وهل يرجع SERVFAIL؟
2. `Get-DnsServerTrustAnchor` على الخادم المتحقق: هل مرتكز الثقة موجود وحالته صالحة؟
3. `Get-DnsServerDnsSecZoneSetting` و`Get-DnsServerSigningKey`: من Key Master؟ وهل مفاتيح التدوير في حالة سليمة؟
4. على العميل: `Get-DnsClientNrptPolicy` لمعرفة القواعد النافذة فعلاً، و`gpresult` للتحقق من وصول GPO.
5. سجل **DNS Server** في Event Viewer يبين فشل التوقيع أو التدوير، وتحقق من وقت الخوادم بـ `w32tm /query /status`.

#### نقاط مهمة للامتحان

- DNSSEC يوفر **الأصالة والسلامة**، لا السرية.
- السجلات: **RRSIG** و**DNSKEY** و**DS** و**NSEC/NSEC3**؛ وNSEC3 يمنع تعداد المنطقة وهو الافتراضي في Windows.
- **KSK** يوقع DNSKEY (تدوير افتراضي 755 يوماً)، و**ZSK** يوقع المنطقة (90 يوماً)؛ وDS في الأم بصمة KSK.
- **Key Master** خادم واحد يدير المفاتيح؛ ومرتكزات الثقة يحتاجها الخادم **غير الموثوق** الذي يتحقق، ويمكن توزيعها عبر AD (`-DistributeTrustAnchor DnsKey`، وليس افتراضياً).
- العميل **لا يتحقق بنفسه**؛ **NRPT** (عبر GPO) يلزمه بقبول الإجابات المتحقق منها فقط.

#### أسئلة مراجعة

1. مدير أمن يقول إن توقيع المنطقة بـ DNSSEC سيمنع المتنصت من معرفة الأسماء التي يستعلم عنها الموظفون. هل هذا صحيح؟
   <details><summary>الإجابة</summary>لا. DNSSEC يوقع الإجابات لإثبات أصالتها وسلامتها، ولا يشفر الاستعلامات أو الإجابات.</details>
2. وقعت المنطقة على DC01، لكن RDNS01 (خادم DNS على وحدة تحكم في مجال آخر من الغابة، لا يستضيف المنطقة) لا يرجع بت AD عند الاستعلام عن سجلاتها. ما الإعداد الناقص المرجح؟
   <details><summary>الإجابة</summary>توزيع مرتكز الثقة: `Set-DnsServerDnsSecZoneSetting -DistributeTrustAnchor DnsKey` لتوزيعه عبر AD (قسم الغابة) على وحدات التحكم الأخرى، فيتمكن RDNS01 من التحقق. التوزيع غير مفعل افتراضياً.</details>
3. لماذا لا يحتاج تدوير ZSK تحديث المنطقة الأم بينما يحتاجه تدوير KSK؟
   <details><summary>الإجابة</summary>لأن سجل DS في الأم بصمة لمفتاح KSK فقط. ZSK موقع بـ KSK داخل المنطقة، فتغييره لا يمس الأم.</details>
4. بعد تطبيق NRPT يطلب التحقق لـ `.corp.example.com`، صار العملاء لا يحلون أسماء المنطقة إطلاقاً. ما الاحتمالان الأرجح؟
   <details><summary>الإجابة</summary>إما أن خوادم DNS التي يسألها العملاء لا تملك مرتكز الثقة فلا تتحقق ولا تضع بت AD، أو أن التحقق يفشل (توقيعات منتهية أو مشكلة وقت) فيرجع الخادم SERVFAIL.</details>
5. ما الملف الذي تعطيه لمسؤول المنطقة الأم بعد توقيع منطقتك الفرعية، وماذا يحوي؟
   <details><summary>الإجابة</summary>ملف `dsset-<zone>.` في مجلد DNS، ويحوي سجلات DS (بصمة KSK) ليضيفها في المنطقة الأم فتكتمل سلسلة الثقة.</details>

#### اللابات وبنك الأسئلة

- [لاب 03-01: مناطق DNS والنقل الآمن والتوجيه الشرطي وDNSSEC](../../../windows-server/03-network-services/01-dns-server/labs/win-lab-03-01-dns-zones-dnssec/README.md) — المستوى الأساسي.
- [لاب 03-01-03: البحث عن أعطال حل الأسماء — بما فيها DNSSEC](../../../windows-server/03-network-services/01-dns-server/labs/win-lab-03-01-03-dns-resolution-failure-hunt/README.md) — المستوى المتقدم.
- لا يوجد لاب متوسط لـ DNSSEC حالياً، ولا بنك أسئلة لهذا الموضوع.
- [وحدة 03-01: خادم DNS](../../../windows-server/03-network-services/01-dns-server/README.md) للشرح بالإنجليزية.

<a id="topic-4.2.a"></a>
### 4.2.a — تنفيذ دور خادم DHCP وإعداده (Implement and configure the Dynamic Host Configuration Protocol (DHCP) server role)

#### الشرح

يبدأ الهدف 4.2 «إدارة عناوين IP في السيناريوهات المحلية والهجينة» بدور **DHCP Server**. يمنح **DHCP** الأجهزة عنوان IP وقناع الشبكة والبوابة الافتراضية وخوادم DNS وغيرها تلقائياً، لمدة محددة تسمى **مدة التأجير (Lease duration)**.

**عملية DORA:** يعمل DHCPv4 فوق UDP: العميل على المنفذ **68** والخادم على **67**.

1. **Discover:** بث من العميل (لا عنوان له بعد) يبحث عن خادم.
2. **Offer:** الخادم يعرض عنواناً وإعدادات.
3. **Request:** العميل يطلب العنوان المعروض (بثاً، ويذكر معرف الخادم الذي اختاره ليعرف الآخرون أن عرضهم رُفض).
4. **Acknowledge:** الخادم يؤكد، فيبدأ التأجير.

**التجديد:** عند **T1 = 50%** من مدة التأجير يحاول العميل التجديد مباشرة (Unicast) مع الخادم نفسه، وعند **T2 = 87.5%** يبث طلب إعادة الربط (Rebind) لأي خادم. وعند انتهاء المدة دون تجديد يتخلى عن العنوان. والمدة الافتراضية في نطاقات Windows **8 أيام**.

**وكيل الترحيل (DHCP relay):** البث لا يعبر الموجهات، فإما خادم DHCP في كل شبكة فرعية، وإما **وكيل ترحيل** على الموجه أو مبدل الطبقة الثالثة (`ip helper-address` في Cisco) أو دور **DHCP Relay Agent** في RRAS على Windows. الوكيل يحول البث إلى رسالة موجهة للخادم ويضع في حقل **giaddr** عنوان الواجهة التي وصل عليها البث، **والخادم يختار النطاق (Scope) الذي تقع فيه giaddr**. لذا فوكيل ترحيل خاطئ يعني نطاقاً خاطئاً أو لا عرض.

**التثبيت والتفويض (Authorization):**

- يُثبت الدور بـ `Install-WindowsFeature DHCP -IncludeManagementTools`، ثم «إكمال إعداد DHCP» الذي ينشئ المجموعتين المحليتين **DHCP Administrators** و**DHCP Users** (`Add-DhcpServerSecurityGroup`).
- في بيئة AD يجب **تفويض** خادم DHCP في AD قبل أن يؤجر أي عنوان، وهذا يحتاج عضوية **Enterprise Admins** أو تفويض صلاحية مكافئة على حاوية `NetServices` في قسم الإعداد (Configuration). الخادم المنضم إلى المجال وغير المفوض لا يؤجر عناوين، وهذه حماية من **خوادم DHCP المارقة (Rogue DHCP)**.
- خادم DHCP في **مجموعة عمل** لا يحتاج تفويضاً، لكنه يتوقف عن التأجير إذا اكتشف خادماً مفوضاً في الشبكة نفسها.

**مستويات الخيارات (Options) وأسبقيتها:** الأكثر تحديداً يغلب: **الحجز (Reservation) ← سياسة على مستوى النطاق ← النطاق ← سياسة على مستوى الخادم ← الخادم**. أشهر الخيارات: **003** البوابة (Router)، و**006** خوادم DNS، و**015** لاحقة DNS، و**042** خوادم NTP، و**066/067** للإقلاع الشبكي القديم.

**سياسات DHCP (DHCP policies):** منذ Windows Server 2012 تعطي عناوين أو خيارات مختلفة حسب معايير مثل **Vendor Class** و**User Class** وعنوان MAC (يدعم البادئة مع `*`) ومعرف العميل وFQDN ومعلومات وكيل الترحيل (Option 82). مثال: إعطاء الهواتف الشبكية مدى عناوين وخيار TFTP خاصاً بها.

**تسجيل DNS الديناميكي:** افتراضياً يسجل العميل الحديث سجل A بنفسه ويسجل الخادم سجل PTR. ويمكن ضبط الخادم ليسجل الاثنين «دائماً»، وليحذف السجلات عند انتهاء التأجير، وليسجل للعملاء القدامى. ومع المناطق الآمنة يُضبط **حساب مخصص لتسجيل DNS** (`Set-DhcpServerDnsCredential`) حتى لا تُملك السجلات باسم حساب كمبيوتر خادم DHCP، وهو مهم جداً عندما يكون DHCP على وحدة تحكم بالمجال.

**قاعدة البيانات والسجلات:** قاعدة البيانات في `%SystemRoot%\System32\dhcp\dhcp.mdb`، ويأخذ الخادم نسخة احتياطية تلقائية كل 60 دقيقة إلى `dhcp\backup`، وسجلات التدقيق اليومية `DhcpSrvLog-<يوم>.log` في المجلد نفسه. والنسخ اليدوي بـ `Export-DhcpServer` (لإعادة البناء أو النقل).

**DHCPv6:** يعمل على UDP 546 (العميل) و547 (الخادم). يعتمد العميل أولاً على **إعلانات الموجه (Router Advertisements)**: البت **M** يعني «احصل على العنوان من DHCPv6» (Stateful)، والبت **O** يعني «احصل على الخيارات فقط» (Stateless). و**DHCPv6 لا يعطي البوابة الافتراضية أبداً**؛ البوابة دائماً من إعلان الموجه.

**الحالة الهجينة:** داخل الشبكات الافتراضية في Azure يتولى Azure نفسه توزيع العناوين عبر DHCP خاص بالمنصة حسب إعداد بطاقة الشبكة، ولا يُستخدم دور DHCP Server في Windows لخدمة أجهزة Azure. فخادم DHCP الخاص بك يخدم الشبكات المحلية والفروع، حتى لو كان هو نفسه جهازاً في Azure يصل إليه وكلاء الترحيل المحليون عبر VPN أو ExpressRoute.

#### مثال عملي

تثبيت DHCP على `SRV-DHCP01` (`10.0.100.21`)، وتفويضه، وضبط خيارات الخادم وتسجيل DNS بحساب مخصص، ثم سياسة للهواتف:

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

- **عدم تفويض الخادم في AD** فيبقى الدور يعمل ظاهرياً دون تأجير أي عنوان.
- **محاولة التفويض بحساب Domain Admins فقط** في غابة متعددة المجالات؛ التفويض يحتاج Enterprise Admins أو صلاحية مفوضة.
- **نسيان وكيل الترحيل** في شبكة فرعية جديدة، فتحصل أجهزتها على عناوين APIPA.
- **ضبط خيار البوابة 003 على مستوى الخادم** فتأخذ كل النطاقات بوابة شبكة واحدة؛ البوابة تُضبط على مستوى النطاق.
- **تشغيل DHCP على وحدة تحكم دون حساب مخصص لتسجيل DNS**، فتُملك السجلات بحساب وحدة التحكم.
- **توقع أن DHCPv6 يعطي البوابة الافتراضية**.

#### استكشاف الأعطال

1. العميل يحصل على `169.254.x.x` (APIPA): تحقق من تفويض الخادم (`Get-DhcpServerInDC`)، ومن عمل الخدمة، ومن وكيل الترحيل، ومن أن النطاق مفعل وغير ممتلئ.
2. سجل **Microsoft-Windows-Dhcp-Server/Operational** وسجل System (مثل أحداث عدم التفويض)، وملفات `DhcpSrvLog`.
3. `Get-DhcpServerv4OptionValue -ScopeId 10.0.10.0 -All` لمعرفة الخيار النافذ ومن أي مستوى.
4. على العميل: `ipconfig /all` (خادم DHCP، ووقت الحصول والانتهاء)، و`ipconfig /release` ثم `/renew`.
5. على الموجه: التحقق من عنوان المساعد (مثل `show ip interface` في Cisco) ومن الواجهة الصحيحة.

#### نقاط مهمة للامتحان

- DORA على UDP **67/68**؛ T1 = **50%** وT2 = **87.5%**؛ والمدة الافتراضية للنطاق **8 أيام**.
- الخادم في المجال يجب **تفويضه في AD** (Enterprise Admins) وإلا لا يؤجر.
- وكيل الترحيل يملأ **giaddr**، والخادم يختار النطاق حسبها.
- أسبقية الخيارات: الحجز ← سياسة النطاق ← النطاق ← سياسة الخادم ← الخادم.
- DHCPv6 على UDP 546/547، ولا يعطي البوابة؛ البتان M وO في إعلان الموجه يحددان الوضع.
- قاعدة البيانات `dhcp.mdb` ونسخ احتياطي تلقائي كل 60 دقيقة.

#### أسئلة مراجعة

1. ثبّتّ دور DHCP على خادم عضو في المجال، وأنشأت نطاقاً مفعلاً، لكن لا يحصل أي عميل على عنوان، وفي سجل النظام حدث عن عدم التفويض. ما الحل؟
   <details><summary>الإجابة</summary>تفويض الخادم في AD بـ `Add-DhcpServerInDC` أو من وحدة DHCP بحساب عضو في Enterprise Admins (أو له صلاحية مفوضة)، ثم الانتظار قليلاً أو إعادة تشغيل الخدمة.</details>
2. شبكة فرعية جديدة `10.0.40.0/24` خلف موجه، والنطاق موجود على الخادم، لكن العملاء يحصلون على 169.254.x.x. ما المرجح؟
   <details><summary>الإجابة</summary>لا يوجد وكيل ترحيل (`ip helper-address`) على واجهة الموجه في تلك الشبكة، فلا يصل البث إلى الخادم.</details>
3. ضبطت الخيار 006 على مستوى الخادم بعنوانين، وعلى نطاق VLAN 20 بعنوان مختلف، وعلى حجز طابعة في ذلك النطاق بعنوان ثالث. ماذا تأخذ الطابعة؟
   <details><summary>الإجابة</summary>قيمة الحجز، لأن الحجز أكثر المستويات تحديداً ويتقدم على النطاق والخادم.</details>
4. متى يحاول العميل لأول مرة تجديد تأجير مدته 8 أيام، ومع من؟
   <details><summary>الإجابة</summary>عند T1 = 50% أي بعد 4 أيام، برسالة مباشرة إلى الخادم الذي أجّره. فإن فشل حتى T2 = 87.5% (7 أيام) يبث طلب إعادة الربط لأي خادم.</details>
5. لماذا يُنصح بحساب مخصص لتسجيل DNS عند تشغيل DHCP على وحدة تحكم بالمجال؟
   <details><summary>الإجابة</summary>لأن الخادم دون حساب مخصص يسجل السجلات بهوية حساب كمبيوتر وحدة التحكم الذي يملك صلاحيات واسعة على كائنات DNS في AD، فيصبح مالك السجلات ومن الممكن استغلال ذلك؛ الحساب المخصص منخفض الصلاحية يحل المشكلة.</details>

#### اللابات وبنك الأسئلة

- [لاب 03-02: DHCP Failover مع وكيل ترحيل Cisco وIPAM](../../../windows-server/03-network-services/02-dhcp-and-ipam/labs/win-lab-03-02-dhcp-failover/README.md) — المستوى الأساسي.
- [لاب 03-02-02: تصميم DHCP متعدد النطاقات بالسياسات والنطاق الفائق والحجوزات وترحيل DHCPv6](../../../windows-server/03-network-services/02-dhcp-and-ipam/labs/win-lab-03-02-02-dhcp-multiscope-policies-ipv6/README.md) — المستوى المتوسط.
- [لاب 03-02-03: استعادة حالة Failover وإعادة بناء الشريك واحتواء DHCP المارق](../../../windows-server/03-network-services/02-dhcp-and-ipam/labs/win-lab-03-02-03-dhcp-failover-recovery-rogue/README.md) — المستوى المتقدم.
- لا يوجد بنك أسئلة لهذا الموضوع بعد.
- [وحدة 03-02: DHCP وIPAM](../../../windows-server/03-network-services/02-dhcp-and-ipam/README.md) للشرح بالإنجليزية.
- وكيل الترحيل من جهة الموجه: [كتاب CCNA — القسم 4.6](../ccna-200-301-v1.1/04-ip-services.md#topic-4.6).

<a id="topic-4.2.b"></a>
### 4.2.b — استكشاف أعطال عناوين IP في البيئات الهجينة (Troubleshoot IP addressing in hybrid environments)

#### الشرح

ضمن الهدف 4.2، يجمع هذا الموضوع أعطال العناوين التقليدية في الشبكة المحلية مع قواعد العناوين الخاصة بالشبكات الافتراضية في Azure، لأن كثيراً من أعطال البيئة الهجينة سببه أن المسؤول يطبق عادات الشبكة المحلية في Azure.

**أعطال العناوين في الشبكة المحلية:**

| العرض | المعنى والأسباب |
|---|---|
| عنوان **169.254.x.x** (APIPA) | العميل لم يصل إلى أي خادم DHCP: خادم غير مفوض، أو خدمة متوقفة، أو وكيل ترحيل ناقص، أو نطاق ممتلئ أو معطل، أو منفذ مبدل في VLAN خاطئة |
| تعارض عناوين (Duplicate IP) | عنوان ثابت داخل مدى النطاق دون استثناء، أو خادمان DHCP مستقلان يوزعان المدى نفسه. يظهر في Windows كحدث تعارض، ويصبح العنوان في الحالة **Duplicate** في `Get-NetIPAddress` |
| عنوان صحيح لكن لا اتصال خارج الشبكة | بوابة (خيار 003) خاطئة أو ناقصة، أو قناع خاطئ |
| يحل الأسماء الخارجية ولا يحل الداخلية | خوادم DNS خاطئة في الخيار 006 أو مضبوطة يدوياً |
| عنوان من شبكة فرعية خاطئة | وكيل ترحيل على واجهة خاطئة، أو giaddr من عنوان ثانوي، أو جهاز في VLAN خاطئة |

**قواعد العناوين في الشبكات الافتراضية في Azure:**

- مساحة عناوين الشبكة الافتراضية (Address space) تكون عادةً من نطاقات RFC 1918 الخاصة، وتُقسّم إلى شبكات فرعية.
- **Azure يحجز 5 عناوين في كل شبكة فرعية:** عنوان الشبكة (`.0`)، والبوابة الافتراضية (`.1`)، وعنوانين لربط DNS في Azure (`.2` و`.3`)، وعنوان البث الأخير. فالشبكة الفرعية `/27` (32 عنواناً) تعطي **27** عنواناً قابلاً للاستخدام، و`/24` تعطي **251**. وأصغر شبكة فرعية مدعومة لـ IPv4 هي `/29` (3 عناوين قابلة للاستخدام فقط).
- العنوان الخاص لجهاز Azure يُحدد في **بطاقة الشبكة (NIC)** في Azure: **Dynamic** (الافتراضي؛ يختار Azure عنواناً متاحاً من الشبكة الفرعية، عادةً التالي في التسلسل دون ضمان، ولا تتحكم أنت في قيمته، ويُحرر إذا حُذفت البطاقة أو نُقلت إلى شبكة فرعية أخرى) أو **Static** (عنوان تختاره أنت ويبقى ثابتاً حتى تغيره أو تُحذف البطاقة). ويحصل عليه نظام التشغيل عبر DHCP الخاص بـ Azure. **لا يُضبط عنوان ثابت داخل Windows**؛ قد يفقد الجهاز الاتصال تماماً.
- **لا يمكن التوجيه بين شبكتين متداخلتين في العناوين**: إذا كانت `10.0.0.0/16` مستخدمة في المقر وفي الشبكة الافتراضية معاً، لن يعرف أي طرف أين يوجه الحزم. ولا يُسمح أصلاً بـ Peering بين شبكتين افتراضيتين متداخلتين، ومع VPN لا يحل الأمر إلا ترجمة العناوين (NAT، تدعمها بوابة VPN في Azure في بعض الوحدات) كحل استثنائي. هذا أهم قرار تخطيط في البيئة الهجينة، ويجب حجز مساحة عناوين لـ Azure مسبقاً (ويمكن تتبعها بـ IPAM).
- شبكة البوابة لـ VPN أو ExpressRoute يجب أن يكون اسمها **`GatewaySubnet`** بالضبط.
- لا يدعم Azure البث (Broadcast) ولا ARP المجاني (Gratuitous ARP) بالطريقة المحلية، فلا تعمل حلول تعتمد عليهما (مثل بعض أنظمة العنقدة القديمة بعناوين عائمة) دون موازن حمل.

**أدوات Azure لاستكشاف الأعطال (Network Watcher وغيرها):**

| الأداة | تجيب عن سؤال |
|---|---|
| **IP flow verify** | هل تسمح NSG بهذه الحزمة (مصدر، وجهة، منفذ، بروتوكول)؟ ومن أي قاعدة؟ |
| **Next hop** | إلى أين تذهب الحزمة من هذا الجهاز (الإنترنت، بوابة VPN، جهاز افتراضي، لا شيء)؟ |
| **Effective routes** | جدول التوجيه الفعلي لبطاقة الشبكة، بما فيه المسارات المتعلمة عبر BGP من المقر |
| **Effective security rules** | قواعد NSG المجمعة النافذة على البطاقة |
| **Connection troubleshoot** | اختبار اتصال من جهاز إلى وجهة مع تحديد مكان الانقطاع |

**أعطال هجينة نموذجية:** جهاز Azure لا يصل إلى المقر لأن مسار المقر غير معلن في البوابة أو لأن مساحة العناوين المحلية في **Local network gateway** لا تشمل الشبكة المطلوبة؛ أو خادم محلي لا يصل إلى Azure لأن جدول التوجيه المحلي أو الجدار الناري لا يرسل مساحة الشبكة الافتراضية إلى جهاز VPN؛ أو تداخل العناوين؛ أو جهاز Azure فقد الاتصال بعد ضبط عنوان يدوي داخل Windows.

#### مثال عملي

**1) حساب العناوين القابلة للاستخدام في شبكات Azure الفرعية** (تحقق منها بـ Python):

| البادئة | إجمالي العناوين | المحجوز في Azure | القابل للاستخدام | أول عنوان قابل للتخصيص |
|---|---|---|---|---|
| `/29` | 8 | 5 | 3 | `.4` |
| `/27` | 32 | 5 | 27 | `.4` |
| `/26` | 64 | 5 | 59 | `.4` |
| `/24` | 256 | 5 | 251 | `.4` |

مثلاً في `10.100.1.0/27`: المحجوز `10.100.1.0` و`.1` و`.2` و`.3` و`10.100.1.31`، فأول عنوان قابل للتخصيص هو `10.100.1.4` (والعنوان الديناميكي ليس بالضرورة الأول).

**2) خادم في المقر لا يصل إلى `AZAPP01` (`10.100.3.4`):**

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

مخرجات تمثيلية لجدول التوجيه الفعلي:

```text
Source                 State    Address Prefix    Next Hop Type          Next Hop IP
---------------------  -------  ----------------  ---------------------  -------------
Default                Active   10.100.0.0/16     VnetLocal
VirtualNetworkGateway  Active   10.0.0.0/16       VirtualNetworkGateway  198.51.100.20
Default                Active   0.0.0.0/0         Internet
```

إذا لم يظهر مسار `10.0.0.0/16` نحو `VirtualNetworkGateway`، فالمشكلة في تعريف شبكات المقر على البوابة أو في BGP، لا في الخادم.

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

- **حساب العناوين القابلة للاستخدام في Azure بطريقة الشبكات المحلية** (طرح 2 فقط) فينفد المدى قبل المتوقع.
- **ضبط عنوان ثابت داخل نظام تشغيل جهاز Azure** فيفقد الاتصال.
- **اختيار مساحة عناوين للشبكة الافتراضية تتداخل مع شبكة فرع** ثم اكتشاف ذلك عند إنشاء VPN.
- **ترك عنوان الجهاز Dynamic** في Azure لخادم تعتمد عليه إعدادات أخرى (مثل وحدة تحكم يُشار إليها في DNS الشبكة الافتراضية)، بدلاً من تثبيته Static في NIC حتى تكون قيمته معروفة مسبقاً ولا تتغير عند نقل البطاقة إلى شبكة فرعية أخرى أو إعادة إنشائها.
- **نسيان تحديث شبكات المقر في Local network gateway** بعد إضافة شبكة فرعية محلية جديدة.
- **إلقاء اللوم على NSG** دون فحص التوجيه الفعلي، أو العكس.

#### استكشاف الأعطال

1. على أي جهاز Windows: `ipconfig /all` و`Get-NetIPConfiguration`، وابحث عن APIPA أو بوابة أو DNS خاطئة.
2. التعارض: `Get-NetIPAddress | Where-Object AddressState -eq 'Duplicate'`، و`Get-NetNeighbor` (أو `arp -a`) لمعرفة عنوان MAC الذي يحمل العنوان.
3. على خادم DHCP: `Get-DhcpServerv4ScopeStatistics` للامتلاء، وتفعيل **اكتشاف التعارض** مؤقتاً (`Set-DhcpServerSetting -ConflictDetectionAttempts 2`) حتى يختبر الخادم العنوان بـ ping قبل عرضه.
4. في Azure: Effective routes ثم IP flow verify ثم Next hop ثم Connection troubleshoot بالترتيب.
5. التداخل: قارن مساحات العناوين في المقر والشبكات الافتراضية وجميع الشبكات المتصلة (Peering) قبل أي ربط، ويفيد IPAM في تتبعها.

#### نقاط مهمة للامتحان

- **169.254.x.x** = لا وصول إلى DHCP.
- Azure يحجز **5 عناوين** في كل شبكة فرعية: `.0` و`.1` و`.2` و`.3` والأخير؛ `/27` = 27 قابلاً للاستخدام.
- العنوان الخاص لجهاز Azure يُضبط **Static أو Dynamic في NIC**، ولا يُضبط يدوياً داخل Windows.
- **لا يمكن وصل مساحات عناوين متداخلة** عبر VPN أو ExpressRoute أو Peering.
- أدوات Network Watcher: **IP flow verify** وNext hop وEffective routes وEffective security rules وConnection troubleshoot.

#### أسئلة مراجعة

1. تحتاج شبكة فرعية في Azure لـ 28 جهازاً. هل تكفي `/27`؟
   <details><summary>الإجابة</summary>لا. `/27` فيها 32 عنواناً يحجز Azure منها 5، فيبقى 27 فقط. تحتاج `/26` (59 عنواناً قابلاً للاستخدام).</details>
2. مسؤول ضبط عنواناً ثابتاً داخل Windows على جهاز Azure بالعنوان نفسه الذي يعطيه Azure، وبعد أسابيع فقد الجهاز الاتصال بعد تغيير في بطاقة الشبكة. ما الدرس؟
   <details><summary>الإجابة</summary>العنوان في أجهزة Azure يُدار من Azure. يجب ترك Windows على DHCP وضبط العنوان Static في إعدادات NIC في Azure، فأي تغيير في Azure ينعكس تلقائياً على الضيف.</details>
3. تريد ربط فرع جديد مساحته `10.100.0.0/16` بشبكة Azure الافتراضية `10.100.0.0/16`. ما المشكلة وما الحل؟
   <details><summary>الإجابة</summary>تداخل العناوين يمنع التوجيه بين الطرفين. الحل إعادة ترقيم أحدهما (غالباً الأسهل تغيير الشبكة الافتراضية الجديدة قبل وضع أحمال عليها)، أو حلول ترجمة عناوين معقدة كحل مؤقت.</details>
4. جهاز Azure لا يستقبل اتصالات من المقر على المنفذ 443. ما أول أداتين تستخدمهما في Azure؟
   <details><summary>الإجابة</summary>IP flow verify لمعرفة هل تمنع NSG الحزمة ومن أي قاعدة، وEffective routes للتأكد من أن مسار العودة إلى شبكة المقر يمر عبر بوابة VPN.</details>
5. عدد من العملاء في الطابق الثالث حصلوا على 169.254.x.x بينما باقي المبنى يعمل. ما أسرع اختبارين؟
   <details><summary>الإجابة</summary>فحص إحصاءات النطاق الخاص بشبكة الطابق (`Get-DhcpServerv4ScopeStatistics`) لمعرفة هل امتلأ، وفحص عنوان المساعد على واجهة الموجه لتلك الشبكة (أو VLAN منافذ المبدل).</details>

#### اللابات وبنك الأسئلة

- لا يوجد في المستودع حالياً لاب مخصص لاستكشاف عناوين IP في بيئة هجينة مع Azure، ولا بنك أسئلة لهذا الموضوع.
- [وحدة 03-02: DHCP وIPAM](../../../windows-server/03-network-services/02-dhcp-and-ipam/README.md) — أقرب وحدة، وفيها جدول أعطال DHCP وIPAM لتتبع مساحات العناوين.
- [لاب 03-02-03: استعادة حالة Failover واحتواء DHCP المارق](../../../windows-server/03-network-services/02-dhcp-and-ipam/labs/win-lab-03-02-03-dhcp-failover-recovery-rogue/README.md) — المستوى المتقدم، للجزء المحلي من استكشاف الأعطال.
- القسم [4.1.d](#topic-4.1.d) لإعداد DNS في الشبكات الافتراضية.

<a id="topic-4.2.c"></a>
### 4.2.c — إنشاء نطاقات DHCP وإدارتها (Create and manage DHCP scopes)

#### الشرح

ضمن الهدف 4.2، **النطاق (Scope)** هو الوحدة الإدارية الأساسية في خادم DHCP: مجموعة متصلة من العناوين لشبكة فرعية واحدة، مع إعداداتها. يحدد معرف النطاق (**ScopeId**) عنوان الشبكة، مثل `10.0.10.0`.

**مكونات النطاق:**

| المكون | الوصف |
|---|---|
| **المدى (Start/End range)** | أول وآخر عنوان يمكن تأجيره |
| **القناع (Subnet mask)** | يحدد الشبكة الفرعية، ولا يُغير بعد الإنشاء (يُعاد إنشاء النطاق لتغييره) |
| **الاستثناءات (Exclusion ranges)** | عناوين داخل المدى لا تُعرض أبداً (خوادم، طابعات بعناوين ثابتة، البوابة) |
| **مدة التأجير (Lease duration)** | الافتراضي **8 أيام** |
| **خيارات النطاق (Scope options)** | أهمها **003 Router** لأنه يختلف لكل شبكة |
| **الحجوزات (Reservations)** | عناوين ثابتة لأجهزة بعينها (القسم 4.2.d) |
| **السياسات (Policies)** | مدى أو خيارات خاصة لفئة أجهزة داخل النطاق |
| **الحالة (State)** | **Active** أو **Inactive**؛ النطاق غير المفعل لا يؤجر |
| **تأخير العرض (Delay)** | تأخير بالمللي ثانية قبل إرسال Offer، يستخدم لجعل خادم احتياطي يرد بعد الخادم الأساسي في تصميم Split scope |

**اختيار مدة التأجير:** شبكة لاسلكية للزوار أو قاعة مؤتمرات بأجهزة متغيرة كثيراً: مدة قصيرة (ساعات) حتى تعود العناوين سريعاً. شبكة مكاتب ثابتة: أيام. لكن تذكر أن المدة القصيرة تزيد عدد رسائل التجديد، وتؤثر في إعدادات تنظيف DNS (القسم 4.1.b).

**أنواع النطاقات الأخرى:**

- **النطاق الفائق (Superscope):** يجمع عدة نطاقات تُخدم على **المقطع الفيزيائي نفسه**، عندما تحمل واجهة الموجه عدة شبكات IP (عنوان أساسي وعناوين ثانوية) — ما يُسمى Multinet. يستخدم مثلاً عند امتلاء شبكة `/24` وإضافة شبكة ثانية على الـ VLAN نفسها دون إعادة ترقيم.
- **النطاق متعدد البث (Multicast scope / MADCAP):** لتوزيع عناوين البث المتعدد من `224.0.0.0/4` على التطبيقات، ونادر الاستخدام.
- **نطاق DHCPv6:** يُعرف ببادئة (Prefix) مثل `2001:db8:0:10::/64` مع مدتين: المفضلة (Preferred lifetime) والصالحة (Valid lifetime).

**الاستخدام والإحصاءات:** `Get-DhcpServerv4ScopeStatistics` يعرض العناوين المستخدمة والمتاحة والمحجوزة والنسبة المئوية للاستخدام. وامتلاء النطاق يعني أن الأجهزة الجديدة ستحصل على APIPA، فراقبه وضع تنبيهاً عند نسبة عالية (مثلاً من خلال IPAM أو أداة مراقبة).

**النطاق ومسار الترحيل:** يختار الخادم النطاق بناءً على **giaddr** (عنوان واجهة الموجه)، أو على عنوان واجهته هو إن جاء الطلب من شبكته المباشرة. لذلك يجب أن يتطابق ScopeId مع شبكة الواجهة التي عليها وكيل الترحيل.

**نقل النطاقات وتصديرها:** `Export-DhcpServer` و`Import-DhcpServer` ينقلان الإعداد (والتأجيرات إن طُلبت) لنطاقات محددة أو للخادم كاملاً، وهي الطريقة المعتادة للترحيل إلى خادم جديد.

**تصميم Split scope (80/20):** الأسلوب القديم للتكرار قبل DHCP Failover: خادمان، كل منهما ينشئ النطاق نفسه، لكن يستثني الأول 20% من المدى ويستثني الثاني 80% منه، فلا يتداخلان. الثاني يرد متأخراً (Delay). العيب أن الخادمين لا يتبادلان معلومات التأجير، وإذا تعطل الأول لا يتوفر إلا 20% من العناوين. البديل الحديث هو DHCP Failover (القسم 4.2.e).

#### مثال عملي

شبكة الموظفين في الطابق الأول `10.0.20.0/24`، البوابة `10.0.20.1`، والعناوين `.1`–`.9` مستخدمة لأجهزة الشبكة، و`.240`–`.254` للطابعات الثابتة. المدى القابل للتأجير `.10`–`.239` أي 230 عنواناً.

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

تحقق الحساب: 230 عنواناً قابلاً للتأجير، 218 مستخدماً و12 متاحاً، والنسبة 218 / 230 ≈ 94.78%. وفي تصميم Split scope بنسبة 80/20 لهذا المدى (230 عنواناً) يأخذ الخادم الأول 184 عنواناً والثاني 46.

```mermaid
flowchart LR
    R["واجهة الموجه VLAN 20<br/>10.0.20.1/24 أساسي<br/>10.0.21.1/24 ثانوي<br/>ip helper-address 10.0.100.21"] -- "giaddr = 10.0.20.1" --> S["SRV-DHCP01"]
    S --> SS["Superscope F1-MULTINET"]
    SS --> A["Scope 10.0.20.0<br/>.10–.239، استثناءات .1–.9 و.240–.254"]
    SS --> B["Scope 10.0.21.0<br/>.10–.239"]
```

#### الأخطاء الشائعة

- **إنشاء النطاق مفعلاً قبل إضافة الاستثناءات والخيارات**، فيأخذ أول العملاء عناوين أجهزة ثابتة أو بلا بوابة. أنشئه Inactive ثم فعّله.
- **ضبط البوابة على مستوى الخادم** بدلاً من النطاق.
- **ScopeId لا يطابق شبكة واجهة الترحيل**، فلا يجد الخادم نطاقاً مناسباً ولا يرد.
- **إضافة شبكة ثانوية على الموجه دون نطاق فائق**، فقد يعطي الخادم عناوين من النطاق الأول فقط أو يتصرف بشكل غير متوقع.
- **مدة تأجير طويلة جداً في شبكة زوار** فيمتلئ النطاق بأجهزة غادرت منذ أيام.
- **محاولة تغيير قناع نطاق قائم**؛ يجب حذفه وإعادة إنشائه (بعد تصدير الإعداد).

#### استكشاف الأعطال

1. `Get-DhcpServerv4Scope` للحالة والقناع والمدى ومدة التأجير.
2. `Get-DhcpServerv4ScopeStatistics` للامتلاء؛ وإن امتلأ: قصّر المدة، أو وسّع المدى، أو أضف نطاقاً مع Superscope.
3. `Get-DhcpServerv4ExclusionRange -ScopeId` و`Get-DhcpServerv4OptionValue -ScopeId -All`.
4. `Get-DhcpServerv4Lease -ScopeId 10.0.20.0` لعرض التأجيرات وحالاتها، و`Remove-DhcpServerv4Lease` لتنظيف تأجيرات قديمة عند الضرورة.
5. سجلات `DhcpSrvLog` تظهر رسائل مثل عدم وجود عناوين متاحة في النطاق.

#### نقاط مهمة للامتحان

- النطاق = مدى + قناع + استثناءات + مدة تأجير (افتراضياً **8 أيام**) + خيارات + حالة.
- **Superscope** لعدة شبكات IP على المقطع الفيزيائي نفسه (Multinet).
- القناع لا يُغير بعد الإنشاء؛ يُعاد إنشاء النطاق.
- Split scope (80/20) قديم ولا يتبادل التأجيرات؛ البديل **DHCP Failover**.
- الخادم يختار النطاق بناءً على **giaddr**.

#### أسئلة مراجعة

1. شبكة `/24` لقسم المبيعات امتلأت، وأضاف فريق الشبكة عنواناً ثانوياً `10.0.31.1/24` على واجهة الـ VLAN نفسها. ماذا تفعل على DHCP؟
   <details><summary>الإجابة</summary>تنشئ نطاقاً جديداً للشبكة `10.0.31.0/24` بخيار البوابة `10.0.31.1`، ثم تجمعه مع النطاق الأصلي في نطاق فائق (Superscope) ليُخدما على المقطع نفسه.</details>
2. شبكة زوار لاسلكية فيها 120 عنواناً، ويمر بها أكثر من 400 جهاز مختلف أسبوعياً، ومدة التأجير 8 أيام. ما المشكلة والحل؟
   <details><summary>الإجابة</summary>النطاق سيمتلئ بتأجيرات لأجهزة غادرت. الحل تقصير مدة التأجير إلى ساعات قليلة، أو توسيع المدى.</details>
3. أنشأت نطاقاً وفعّلته فوراً، فحصل أول جهاز على عنوان البوابة نفسه. ما الخطأ في الترتيب؟
   <details><summary>الإجابة</summary>لم تُضف الاستثناءات قبل التفعيل؛ عنوان البوابة داخل المدى ولم يُستثن. الصحيح إنشاء النطاق Inactive وإضافة الاستثناءات والخيارات ثم تفعيله (أو جعل المدى لا يشمل العناوين الثابتة أصلاً).</details>
4. في تصميم 80/20 لمدى من 200 عنوان، كم عنواناً يُوزع كل خادم، وما المشكلة إذا تعطل الخادم الأول؟
   <details><summary>الإجابة</summary>الأول 160 عنواناً والثاني 40. إذا تعطل الأول لا يتوفر إلا 40 عنواناً، ولا يعرف الثاني تأجيرات الأول، ولذلك حل DHCP Failover محل هذا التصميم.</details>
5. تريد نقل نطاقات خادم DHCP قديم إلى خادم جديد مع تأجيراتها الحالية. ما الأداة؟
   <details><summary>الإجابة</summary>`Export-DhcpServer` على القديم مع تضمين التأجيرات (`-Leases`)، ثم `Import-DhcpServer` على الجديد، ثم تفويض الجديد وإيقاف القديم وتحديث عناوين المساعد على الموجهات.</details>

#### اللابات وبنك الأسئلة

- [لاب 03-02: DHCP Failover مع وكيل ترحيل Cisco وIPAM](../../../windows-server/03-network-services/02-dhcp-and-ipam/labs/win-lab-03-02-dhcp-failover/README.md) — المستوى الأساسي.
- [لاب 03-02-02: تصميم DHCP متعدد النطاقات بالسياسات والنطاق الفائق والحجوزات وترحيل DHCPv6](../../../windows-server/03-network-services/02-dhcp-and-ipam/labs/win-lab-03-02-02-dhcp-multiscope-policies-ipv6/README.md) — المستوى المتوسط.
- لا يوجد لاب متقدم مخصص للنطاقات حالياً، ولا بنك أسئلة لهذا الموضوع.
- [وحدة 03-02: DHCP وIPAM](../../../windows-server/03-network-services/02-dhcp-and-ipam/README.md) للشرح بالإنجليزية.

<a id="topic-4.2.d"></a>
### 4.2.d — إنشاء حجوزات عناوين IP (Create IP reservations)

#### الشرح

ضمن الهدف 4.2، **الحجز (Reservation)** يربط عنوان IP محدداً داخل نطاق بجهاز محدد، فيحصل الجهاز على العنوان نفسه في كل مرة، **مع بقائه عميل DHCP** يأخذ خياراته من الخادم. هذا يجمع مزايا العنوان الثابت (عنوان معروف تعتمد عليه قواعد الجدار الناري أو سجلات DNS أو تراخيص) ومزايا الإدارة المركزية (تغيير DNS أو البوابة من الخادم دون زيارة الجهاز).

**متى نستخدم الحجز بدل العنوان اليدوي؟** للطابعات، وكاميرات المراقبة، ونقاط الوصول اللاسلكية، والهواتف الشبكية، وأجهزة مختبر أو تصنيع. أما **الخوادم الأساسية** مثل وحدات التحكم بالمجال وخوادم DNS وDHCP نفسه فالأفضل لها عنوان ثابت يدوي، لأنها يجب أن تعمل حتى لو تعطل DHCP.

**معرف العميل (ClientId):** في IPv4 هو عادةً **عنوان MAC** للبطاقة، ويُكتب في PowerShell بصيغة `00-15-5D-0A-14-32`. بعض الأجهزة ترسل معرف عميل مختلفاً (خيار 61) عن MAC، فيجب أن يطابق الحجز ما يرسله الجهاز فعلاً. وفي **DHCPv6** يُبنى الحجز على **DUID** و**IAID** بدلاً من MAC.

**نوع الحجز (Type):** **DHCP** أو **BOOTP** أو **Both**؛ والافتراضي في `Add-DhcpServerv4Reservation` هو **Both**، وBOOTP للأجهزة القديمة جداً.

**خيارات الحجز:** يمكن ضبط خيارات على الحجز نفسه، وهي **أعلى أولوية** من خيارات السياسة والنطاق والخادم. مثال: طابعة واحدة تحتاج خادم DNS مختلفاً، أو جهاز يحتاج خادم إقلاع خاصاً.

**الحجز والمدى والاستثناءات:** يجب أن يقع عنوان الحجز **داخل الشبكة الفرعية للنطاق**. والممارسة الواضحة أن تكون الحجوزات داخل مدى النطاق، ويمكن تخصيص جزء من المدى للحجوزات لتسهيل القراءة. وتذكر أن الحجز لا يمنع جهازاً آخر يحمل العنوان نفسه يدوياً من التعارض معه.

**الحجز وعنوان مؤجر حالياً:** إذا كان العنوان المطلوب مؤجراً الآن لجهاز آخر، فلن يحصل عليه الجهاز المحجوز ما دام ذلك التأجير قائماً (وقد يرفض الخادم إنشاء الحجز أصلاً)؛ احذف التأجير القائم بعد التأكد من صاحبه، ثم أنشئ الحجز. وإذا أنشأت حجزاً لجهاز يحمل الآن عنواناً آخر، فسيأخذ العنوان المحجوز عند التجديد التالي أو بعد `ipconfig /release` و`/renew`.

**تحويل تأجير إلى حجز:** في وحدة DHCP: **Address Leases > كليك يمين على التأجير > Add to Reservation**، وفي PowerShell: `Get-DhcpServerv4Lease ... | Add-DhcpServerv4Reservation` لتحويل تأجيرات قائمة دفعة واحدة.

**الحجوزات وDHCP Failover:** في علاقة Failover، **الحجوزات جزء من إعداد النطاق** ويجب أن تكون موجودة على الشريكين. إنشاء حجز على خادم واحد **لا ينتقل تلقائياً** إلى الشريك؛ يلزم **تكرار العلاقة (Replicate relationship / Replicate scope)** من وحدة DHCP، أو `Invoke-DhcpServerv4FailoverReplication`، أو إنشاء الحجز على الخادمين. وإلا قد يعطي الشريك العنوان لجهاز آخر أو يرد على الجهاز المحجوز بعنوان مختلف.

**الحجوزات والتسجيل في DNS:** يمكن أن يسجل الخادم سجل A وPTR للجهاز المحجوز وفق إعدادات DNS الديناميكية، وهذا مفيد للطابعات والأجهزة التي لا تسجل نفسها.

**الحجز مقابل سياسة DHCP:** إذا أردت فئة أجهزة (كل الهواتف من مصنع معين) في مدى معين، استخدم **سياسة** حسب بادئة MAC أو Vendor Class. الحجز لجهاز واحد بعينه.

#### مثال عملي

حجز للطابعة `PRN-F1-01` بالعنوان `10.0.20.20` وخيار DNS خاص بها، ثم تحويل كل تأجيرات الكاميرات (بادئة MAC `00-40-8C`) إلى حجوزات، ثم تكرار الإعداد إلى الشريك:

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
- **إنشاء الحجز على خادم واحد في علاقة Failover** دون تكرار الإعداد إلى الشريك.
- **حجز عنوان يحمله جهاز آخر يدوياً** فيحدث تعارض.
- **استخدام الحجز لوحدات التحكم بالمجال وخوادم DNS**، فتصبح البنية الأساسية معتمدة على DHCP.
- **توقع انتقال الجهاز فوراً إلى العنوان المحجوز** دون تجديد التأجير.
- **إنشاء عشرات الحجوزات لفئة أجهزة** حيث تكفي سياسة DHCP حسب بادئة MAC.

#### استكشاف الأعطال

1. `Get-DhcpServerv4Reservation -ScopeId` للتحقق من ClientId والعنوان، وقارنه بـ `Get-DhcpServerv4Lease` لرؤية ClientId الذي يرسله الجهاز فعلاً.
2. على الجهاز: `ipconfig /all` (Physical Address)، ثم `ipconfig /release` و`/renew`.
3. في Failover: قارن الحجوزات على الشريكين (`Get-DhcpServerv4Reservation -ComputerName <partner>`)، ثم كرر الإعداد.
4. إن كان العنوان المحجوز مؤجراً لجهاز آخر: احذف ذلك التأجير (`Remove-DhcpServerv4Lease`) بعد التأكد من الجهاز.
5. سجلات `DhcpSrvLog` تبين لأي ClientId أُعطي كل عنوان.

#### نقاط مهمة للامتحان

- الحجز = عنوان ثابت + الجهاز يبقى عميل DHCP يأخذ الخيارات مركزياً.
- معرف الحجز في IPv4 هو **MAC/ClientId**، وفي DHCPv6 **DUID + IAID**.
- **خيارات الحجز أعلى أولوية** من السياسة والنطاق والخادم.
- في **DHCP Failover** الحجوزات لا تنتقل تلقائياً عند إنشائها على خادم واحد؛ استخدم **Replicate** أو `Invoke-DhcpServerv4FailoverReplication`.
- الخوادم الأساسية (DC وDNS وDHCP) بعناوين ثابتة يدوية لا بحجوزات.

#### أسئلة مراجعة

1. أنشأت حجزاً لطابعة، لكنها ما زالت تحمل عنوانها القديم بعد ساعة. ما التفسير وما الحل؟
   <details><summary>الإجابة</summary>الطابعة تحتفظ بتأجيرها الحالي حتى التجديد. أعد تشغيلها أو حرر التأجير وجدده، أو احذف تأجيرها القديم من الخادم.</details>
2. في علاقة Failover بنمط موازنة الحمل، أنشأت حجزاً على SRV-DHCP01 فقط، وأحياناً تحصل الكاميرا على عنوان مختلف. لماذا؟
   <details><summary>الإجابة</summary>الشريك SRV-DHCP02 لا يعرف الحجز، فعندما يرد هو على الكاميرا يعطيها عنواناً من المدى. الحل تكرار إعداد النطاق إلى الشريك (`Invoke-DhcpServerv4FailoverReplication` أو Replicate Relationship).</details>
3. جهاز محجوز يحتاج خادم DNS مختلفاً عن باقي النطاق. أين تضبط ذلك؟
   <details><summary>الإجابة</summary>في خيارات الحجز نفسه (`Set-DhcpServerv4OptionValue -ReservedIP ...`)، لأنها تتقدم على خيارات النطاق والخادم.</details>
4. هاتف ذكي يتصل بشبكة Wi‑Fi المؤسسة، وأنشأت له حجزاً بعنوان MAC المطبوع عليه، لكن الحجز لا يُطبق. ما الاحتمال الأقوى؟
   <details><summary>الإجابة</summary>الجهاز يستخدم عنوان MAC عشوائياً (خاصاً) لتلك الشبكة، فلا يطابق الـ MAC المطبوع. استخدم الـ MAC الذي يظهر في تأجيره على الخادم، أو عطّل العنوان العشوائي لتلك الشبكة في الجهاز.</details>
5. لماذا لا يُنصح بحجز عنوان وحدة التحكم بالمجال بدلاً من ضبطه يدوياً؟
   <details><summary>الإجابة</summary>لأن وحدة التحكم وخدمات DNS التي تقدمها يجب أن تعمل حتى إذا تعطل DHCP أو تأخر، وكثير من الخدمات تعتمد على أن تكون هذه الخوادم متاحة قبل أي شيء آخر.</details>

#### اللابات وبنك الأسئلة

- [لاب 03-02: DHCP Failover مع وكيل ترحيل Cisco وIPAM](../../../windows-server/03-network-services/02-dhcp-and-ipam/labs/win-lab-03-02-dhcp-failover/README.md) — المستوى الأساسي.
- [لاب 03-02-02: تصميم DHCP متعدد النطاقات بالسياسات والنطاق الفائق والحجوزات](../../../windows-server/03-network-services/02-dhcp-and-ipam/labs/win-lab-03-02-02-dhcp-multiscope-policies-ipv6/README.md) — المستوى المتوسط.
- [لاب 03-02-03: استعادة حالة Failover وإعادة بناء الشريك واحتواء DHCP المارق](../../../windows-server/03-network-services/02-dhcp-and-ipam/labs/win-lab-03-02-03-dhcp-failover-recovery-rogue/README.md) — المستوى المتقدم.
- لا يوجد بنك أسئلة لهذا الموضوع بعد.
- [وحدة 03-02: DHCP وIPAM](../../../windows-server/03-network-services/02-dhcp-and-ipam/README.md) للشرح بالإنجليزية.

<a id="topic-4.2.e"></a>
### 4.2.e — تنفيذ الإتاحة العالية لـ DHCP (Implement high availability for DHCP)

#### الشرح

آخر موضوعات الهدف 4.2. تعطل خادم DHCP لا يظهر فوراً، لأن الأجهزة تحتفظ بعناوينها حتى نهاية التأجير، لكن الأجهزة الجديدة والعائدة لن تحصل على عناوين، ثم تبدأ التأجيرات بالانتهاء. لذلك يحتاج DHCP تصميماً للإتاحة العالية.

**الخيارات الثلاثة:**

| الخيار | الفكرة | المزايا | العيوب |
|---|---|---|---|
| **DHCP Failover** (منذ Windows Server 2012) | خادمان يتشاركان النطاق نفسه ويتبادلان معلومات التأجير باستمرار | لا تخزين مشترك، تأجيرات متزامنة، إعداد بسيط | **IPv4 فقط**، وخادمان فقط لكل علاقة |
| Split scope (80/20) | خادمان بالنطاق نفسه ومديين منفصلين بالاستثناءات | يعمل مع أي إصدار | لا تزامن للتأجيرات، وعند تعطل الأول يبقى 20% فقط |
| DHCP على عنقود فشل (Failover cluster) | دور DHCP كمورد عنقودي على تخزين مشترك | قاعدة بيانات واحدة | يحتاج تخزيناً مشتركاً وعنقوداً، والتخزين نقطة فشل؛ أعقد من الحاجة غالباً |

الخيار الموصى به اليوم هو **DHCP Failover**.

**أنماط DHCP Failover:**

| النمط | السلوك | الاستخدام المعتاد |
|---|---|---|
| **موازنة الحمل (Load balance)** — الافتراضي | يرد الخادمان معاً؛ يُقسم العملاء بينهما بخوارزمية تجزئة على عنوان MAC (حسب RFC 3074)، والنسبة الافتراضية **50/50** وقابلة للتعديل | خادمان في الموقع نفسه |
| **الاستعداد الساخن (Hot standby)** | الخادم النشط يخدم كل العملاء؛ الاحتياطي يحتفظ بنسبة **احتياطية (Reserve)** من العناوين، افتراضياً **5%**، ليستخدمها فقط إذا انقطع الاتصال بالنشط | خادم في الفرع نشط، وخادم في المقر احتياطي لعدة فروع |

**المعاملات المهمة:**

- **MCLT (Maximum Client Lead Time):** أقصى مدة يمكن لخادم أن يمدد بها تأجيراً لعميل أبعد مما يعرفه شريكه، والمدة التي ينتظرها الخادم في حالة **Partner Down** قبل أن يتولى المدى كاملاً. الافتراضي **ساعة واحدة**.
- **فاصل التبديل التلقائي (State switchover interval):** إذا انقطع الاتصال بالشريك يدخل الخادم حالة **Communication Interrupted** ولا يعرف إن كان الشريك معطلاً أم الشبكة فقط. يمكن ضبط تحول تلقائي إلى **Partner Down** بعد مدة محددة؛ وهو **معطل افتراضياً**، فيبقى الخادم في Communication Interrupted حتى يتدخل المسؤول.
- **السر المشترك (Shared secret):** لمصادقة رسائل Failover بين الشريكين، والاتصال على **TCP 647**.
- **تزامن الوقت:** يجب أن يكون فرق الوقت بين الشريكين أقل من **دقيقة واحدة**، وإلا فشل إنشاء العلاقة أو تعطلت.

**حالات Failover:** **Normal**، و**Communication Interrupted** (كل خادم يخدم من حصته فقط ويمدد التأجيرات بحدود MCLT)، و**Partner Down** (الخادم الباقي يخدم كل المدى بعد انتهاء MCLT)، ثم **Recover** و**Recover Wait** و**Recover Done** عند عودة الشريك قبل الرجوع إلى Normal.

**ما الذي يُنسخ وما لا يُنسخ؟** تُنسخ **التأجيرات** تلقائياً وباستمرار. أما **إعداد النطاق** (الخيارات والحجوزات والاستثناءات والسياسات) فيُنسخ عند إنشاء العلاقة، وبعد ذلك **يجب تكراره يدوياً** عند أي تعديل (Replicate relationship أو `Invoke-DhcpServerv4FailoverReplication`). و**خيارات مستوى الخادم لا تُنسخ إطلاقاً**؛ تُضبط على الخادمين أو تُنقل إلى مستوى النطاق.

**وكلاء الترحيل:** يجب أن يرسل كل وكيل ترحيل الطلبات إلى **الخادمين معاً** (عنوانا مساعد)، وإلا فإن تعطل الخادم الوحيد المعروف للوكيل يعني انقطاع الخدمة عن تلك الشبكة رغم وجود الشريك.

**IPv6:** لأن Failover لا يدعم DHCPv6، تُستخدم للإتاحة في IPv6 حلول مثل خادمين بنطاقين مقسمين (Split) أو DHCPv6 عديم الحالة (Stateless) على خادمين بالخيارات نفسها.

#### مثال عملي

علاقة موازنة حمل بين `SRV-DHCP01` و`SRV-DHCP02` لنطاقي المقر، وعلاقة استعداد ساخن لفرع الدمام حيث `BR-DHCP01` نشط و`SRV-DHCP02` احتياطي. السر المشترك يُقرأ وقت التنفيذ ولا يُكتب في السكربت:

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

- **ضبط وكيل الترحيل على خادم واحد فقط** فلا يستفيد الموقع من الشريك عند التعطل.
- **تعديل خيارات أو حجوزات على خادم دون تكرار العلاقة**، فيختلف سلوك الخادمين.
- **وضع خيارات مهمة على مستوى الخادم** والظن أنها تُنسخ.
- **ترك التبديل التلقائي معطلاً دون إجراء تشغيلي واضح**، فيبقى الخادم في Communication Interrupted ويستهلك حصته فقط حتى تنفد العناوين.
- **فرق وقت أكبر من دقيقة** بين الشريكين، أو حجب **TCP 647** بجدار ناري بينهما.
- **محاولة استخدام Failover لـ DHCPv6**؛ هو لـ IPv4 فقط.
- **سر مشترك مكتوب نصاً في سكربت محفوظ**.

#### استكشاف الأعطال

1. `Get-DhcpServerv4Failover` على الخادمين: النمط والحالة والنسبة وMCLT.
2. حالة **Communication Interrupted**: `Test-NetConnection srv-dhcp02 -Port 647`، والجدار الناري، و`w32tm /query /status` لفرق الوقت.
3. اختلاف الإعداد بين الشريكين: قارن `Get-DhcpServerv4OptionValue -All` و`Get-DhcpServerv4Reservation` على الخادمين، ثم `Invoke-DhcpServerv4FailoverReplication`.
4. شريك معطل نهائياً: انقل الباقي يدوياً إلى Partner Down (`Set-DhcpServerv4Failover -PartnerDown`) ليخدم المدى كله بعد MCLT، ثم أعد بناء العلاقة عند استبدال الشريك.
5. سجل **Microsoft-Windows-Dhcp-Server/Operational** يسجل تغير حالات Failover، وسجل **Admin** للأخطاء مثل فشل المصادقة بالسر.

#### نقاط مهمة للامتحان

- **DHCP Failover**: خادمان لكل علاقة، **IPv4 فقط**، يتبادلان التأجيرات على **TCP 647**.
- **Load balance** افتراضياً **50/50**؛ و**Hot standby** باحتياطي افتراضي **5%**.
- **MCLT** افتراضياً **ساعة واحدة**؛ والتبديل التلقائي إلى Partner Down **معطل افتراضياً**.
- فرق الوقت بين الشريكين أقل من **دقيقة واحدة**.
- التأجيرات تُنسخ تلقائياً، أما تغييرات الإعداد فتحتاج **Replicate**؛ وخيارات مستوى الخادم **لا تُنسخ**.
- Split scope 80/20 قديم، والعنقود يحتاج تخزيناً مشتركاً.

#### أسئلة مراجعة

1. لديك عشرة فروع لكل منها خادم DHCP محلي، وخادم واحد في المقر. تريد أن يغطي المقر أي فرع يتعطل خادمه. أي نمط تختار ولماذا؟
   <details><summary>الإجابة</summary>Hot standby: خادم الفرع نشط ويخدم عملاءه محلياً بسرعة، وخادم المقر احتياطي في عشر علاقات يحتفظ بنسبة صغيرة من كل نطاق ويتولى عند انقطاع الفرع.</details>
2. انقطع الاتصال بين شريكي Failover ثلاث ساعات بسبب عطل شبكة، والخادمان يعملان. لماذا بدأت عناوين أحد النطاقين بالنفاد؟
   <details><summary>الإجابة</summary>في حالة Communication Interrupted يخدم كل خادم من حصته فقط ولا يأخذ حصة شريكه، والتبديل التلقائي إلى Partner Down معطل افتراضياً. عند الحاجة يُنقل الخادم يدوياً إلى Partner Down أو يُضبط فاصل تبديل تلقائي، مع الحذر من أن يكون الشريك ما زال يعمل.</details>
3. أضفت الخيار 042 (NTP) على مستوى الخادم في SRV-DHCP01، فلاحظت أن نصف العملاء فقط يحصلون عليه. لماذا؟
   <details><summary>الإجابة</summary>خيارات مستوى الخادم لا تُنسخ في Failover، والعملاء الذين يخدمهم SRV-DHCP02 في نمط موازنة الحمل لا يحصلون عليه. اضبطه على الخادمين أو على مستوى النطاق ثم كرر العلاقة.</details>
4. فشل إنشاء علاقة Failover برسالة تتعلق بالوقت. ما الشرط غير المتحقق؟
   <details><summary>الإجابة</summary>يجب أن يكون فرق الوقت بين الخادمين أقل من دقيقة واحدة؛ صحح مزامنة الوقت (مثلاً عبر تسلسل W32Time في المجال) ثم أعد المحاولة.</details>
5. شبكة تستخدم DHCPv6 بحالة كاملة (Stateful) وتحتاج تكراراً. هل تكفي علاقة DHCP Failover؟
   <details><summary>الإجابة</summary>لا، Failover يدعم IPv4 فقط. يستخدم لـ DHCPv6 تصميم خادمين بمديين غير متداخلين من البادئة نفسها، أو الوضع عديم الحالة على خادمين بالخيارات نفسها.</details>

#### اللابات وبنك الأسئلة

- [لاب 03-02: DHCP Failover مع وكيل ترحيل Cisco وIPAM](../../../windows-server/03-network-services/02-dhcp-and-ipam/labs/win-lab-03-02-dhcp-failover/README.md) — المستوى الأساسي.
- [لاب 03-02-03: استعادة حالة Failover وإعادة بناء الشريك واحتواء DHCP المارق](../../../windows-server/03-network-services/02-dhcp-and-ipam/labs/win-lab-03-02-03-dhcp-failover-recovery-rogue/README.md) — المستوى المتقدم.
- لا يوجد لاب متوسط مخصص للإتاحة العالية لـ DHCP حالياً، ولا بنك أسئلة لهذا الموضوع.
- [وحدة 03-02: DHCP وIPAM](../../../windows-server/03-network-services/02-dhcp-and-ipam/README.md) للشرح بالإنجليزية.
- وكيل الترحيل بعنوانين من جهة الموجه: [كتاب CCNA — القسم 4.6](../ccna-200-301-v1.1/04-ip-services.md#topic-4.6).
