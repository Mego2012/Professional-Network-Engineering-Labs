## موضوعات من المناهج السابقة: من MCSA Windows Server وAZ-800 (Legacy topics: MCSA Windows Server and AZ-800)

يجمع هذا الجزء موضوعات **ليست من أهداف امتحان AZ-802** الحالي، لكنها كانت مطلوبة في مناهج Microsoft السابقة لمسؤول Windows Server. مصدرها نوعان. النوع الأول **امتحان AZ-800** الذي تقاعد مع AZ-801 في 30 سبتمبر 2026 بحسب سجل هذا المستودع: كان يطلب إدارة IPAM (الهدف 4.2.a)، ودور Remote Access والـ VPN من موقع إلى موقع (4.3.a و4.3.f)، ودور Network Policy and Access Services (4.3.d)، وBranchCache (5.2.c)، والـ Containers على Windows Server (المحور 3.2)، والـ Guarded fabric والـ Shielded VMs (3.1.o و3.1.p)، والهوية الهجينة ومزامنتها بـ Microsoft Entra Connect Sync وCloud Sync (المحور 1.4). النوع الثاني **امتحانات MCSA: Windows Server 2016** التي تقاعدت في 31 يناير 2021: امتحان **70-740** الذي تناول Nano Server والـ Containers، وامتحان **70-741** الذي تناول IPAM وNPS والـ VPN وDirectAccess، وامتحان **70-742** الذي تناول خدمات الشهادات Active Directory Certificate Services (AD CS)، وهي خدمة لم تدخل أياً من امتحانات AZ-800 وAZ-801 وAZ-802.

**لا شيء في هذا الجزء مطلوب لامتحان AZ-802.** فإن كان هدفك الوحيد النجاح، فاقرأه بعد إنهاء الفصول السبعة. لكنه يستحق وقتك لثلاثة أسباب. أولاً: هذه الأدوار ما زالت تعمل في كثير من المؤسسات؛ فكل شبكة فيها 802.1X تحتاج إلى RADIUS، وكل Domain تقريباً فيه Certification Authority داخلية تصدر شهادات LDAPS وRDP وSMB over QUIC، وكل بيئة هجينة فيها أداة مزامنة للهوية. ثانياً: أسئلة المقابلات الوظيفية لمسؤول الأنظمة تأتي منها كثيراً («لماذا رُفض اتصال الـ VPN؟»، «ما الفرق بين Password Hash Sync وPass-through Authentication؟»، «لماذا انتهت صلاحية CRL فتوقف كل شيء؟»). ثالثاً: بعضها مطلوب في امتحانات أخرى من Microsoft، فالهوية الهجينة مثلاً من صلب امتحانات Microsoft Entra. وما الذي حل محلها في المنهج الحالي؟ صار التركيز على إدارة الـ Servers وحمايتها ومراقبتها عبر Azure Arc وAzure Monitor وDefender for Servers، وعلى أدوات الوصول الآمن الحديثة مثل SMB over QUIC وAzure Bastion والـ JIT VM access.

<a id="legacy-ipam"></a>
### L1.1 — إدارة عناوين IP بخدمة IPAM (IP Address Management: provisioning, discovery and address space management)

#### الشرح

> **من المنهج السابق:** كان «تنفيذ IPAM وإدارته» هدفاً صريحاً في امتحان AZ-800 (الهدف 4.2.a)، وقبله في امتحان الشبكات 70-741 لشهادة MCSA: Windows Server 2016. في AZ-802 بقي DHCP وحجوزاته وتوافره العالي واستكشاف أعطال العناوين في البيئة الهجينة (4.2.a حتى 4.2.e)، وخرج IPAM.

**المشكلة التي يحلها IPAM.** في المؤسسة المتوسطة تجد عشرات الـ Subnets، وعدة DHCP Servers، وعدة DNS Servers، وجداول Excel يحفظ فيها كل فريق «أي عنوان لمن». ومع الوقت تختلف الجداول عن الواقع: نطاق DHCP يمتلئ دون أن يلاحظ أحد، وعنوان ثابت يتعارض مع حجز، ومحقق أمني يسأل «من كان يستخدم العنوان 10.20.5.37 يوم الثلاثاء الماضي؟» فلا يجد جواباً. ظهرت ميزة **IP Address Management (IPAM)** في Windows Server 2012 لتجمع ثلاث وظائف في Console واحدة: **إدارة مساحة العناوين (Address space management)**، و**إدارة الـ Servers المتعددة ومراقبتها (Multi-server management and monitoring)** لخدمات DHCP وDNS، و**تتبع العناوين وتدقيقها (IP address tracking and auditing)**.

**المكونات.** الـ **IPAM Server** هو عضو في الـ Domain تُثبَّت عليه الميزة IPAM، ويجمع البيانات عبر مهام مجدولة (Scheduled tasks) من **الـ Servers المُدارة (Managed servers)**: الـ Domain Controllers، وDNS Servers، وDHCP Servers، وNPS Servers. ولا يُثبَّت IPAM على Domain Controller، وهذه نقطة اختبارية تقليدية. يحفظ IPAM بياناته في **Windows Internal Database (WID)** افتراضياً، ويمكن من Windows Server 2012 R2 وضعها في **SQL Server** للأحجام الكبيرة أو للتوافر العالي. ونطاق IPAM الأصلي Forest واحد، ثم أضاف Windows Server 2016 دعماً لإدارة DNS وDHCP في **Forests متعددة** بشرط وجود ثقة ثنائية الاتجاه (Two-way trust) بين الـ Forest الذي فيه IPAM وكل Forest بعيدة.

**التهيئة (Provisioning).** يحتاج IPAM إلى صلاحيات على الـ Servers المُدارة: قراءة سجلات الأحداث، وإدارة DHCP وDNS، وقواعد Firewall مفتوحة. وهناك طريقتان:

| الطريقة | ماذا تفعل | متى تختارها |
|---|---|---|
| **عبر الـ Group Policy (Group Policy based)** | ينشئ الأمر `Invoke-IpamGpoProvisioning` (بصلاحيات Domain Admins، وفي كل Domain مُدار) ثلاثة GPOs ويربطها بالـ Domain، تبدأ أسماؤها بالنص الذي اخترته عند تهيئة الـ IPAM Server: `<prefix>_DHCP` و`<prefix>_DNS` و`<prefix>_DC_NPS`. وينشئ أيضاً مجموعة عامة (Universal group) اسمها **IPAMUG** يضع فيها حساب حاسوب الـ IPAM Server، وتمنح الـ GPOs هذه المجموعة الصلاحيات اللازمة وتفتح قواعد الـ Firewall | الخيار الموصى به لمعظم البيئات، لأن كل Server جديد يُعلَّم «مُداراً» يأخذ الإعدادات تلقائياً |
| **يدوياً (Manual)** | تضبط بنفسك على كل Server: عضوية المجموعات (مثل Event Log Readers وDHCP Users)، والمشاركات، وقواعد الـ Firewall | بيئات صغيرة أو مقيدة تمنع إنشاء GPOs |

وطريقة التهيئة تُحدَّد عند تهيئة الـ IPAM Server نفسه (في المعالج أو بـ `Invoke-IpamServerProvisioning -ProvisioningMethod`)، والافتراضي في الأمر إن لم تحددها هو **Manual**، فخطط لها مسبقاً ولا تعتمد على تغييرها لاحقاً. وبعد التهيئة يكتشف IPAM الـ Servers في الـ Domains التي تحددها (Server discovery)، فتظهر بحالة **غير محدد (Unspecified)**، ولا يبدأ جمع البيانات منها حتى تجعلها **مُدارة (Managed)** ويصل إليها الـ GPO.

**مساحة العناوين.** يرتب IPAM العناوين في أربعة مستويات: **الـ IP address blocks** مثل 10.0.0.0/8، وتحتها **الـ Subnets** مثل 10.20.5.0/24، وتحتها **النطاقات (IP address ranges)** التي قد تكون نطاق DHCP مكتشفاً أو نطاقاً ثابتاً، وتحتها **العناوين المفردة** بحالتها (محجوز، ثابت، مؤجر). ويحسب IPAM **نسبة الاستخدام (Utilization)** لكل مستوى، ويرفع تنبيهاً حين تتجاوز عتبة تضبطها، فيرى المسؤول مسبقاً أن نطاق فرع ما سيمتلئ.

**التتبع والتدقيق.** يجمع IPAM أحداث تأجير DHCP، وأحداث تسجيل الدخول من الـ Domain Controllers وNPS، فيستطيع الإجابة عن سؤال المحقق: ابحث بعنوان IP أو بعنوان MAC أو باسم المستخدم أو باسم الجهاز، ضمن فترة زمنية، فتعرف من استخدم العنوان ومتى. ويحفظ أيضاً سجل تغييرات الإعدادات التي أجراها المسؤولون عبره.

**التحكم بالوصول القائم على الأدوار (RBAC).** يأتي IPAM بمجموعات محلية على الـ IPAM Server تحدد الصلاحيات: **IPAM Users** (قراءة فقط)، و**IPAM MSM Administrators** (إدارة الـ Servers المتعددة: DHCP وDNS)، و**IPAM ASM Administrators** (إدارة مساحة العناوين)، و**IPAM IP Audit Administrators** (بيانات التدقيق)، و**IPAM Administrators** (كل شيء). ومن Windows Server 2012 R2 صار ممكناً تعريف أدوار ونطاقات وصول دقيقة داخل IPAM نفسه.

**ما الذي حل محله؟** IPAM ما زال ميزة مدعومة في Windows Server 2025، لكنه خرج من الامتحان لأن البيئات الكبيرة تتجه إلى أدوات DDI متخصصة، ولأن العناوين في Azure تُدار بخطة الـ Virtual Networks نفسها. وما بقي في AZ-802 هو أساس الموضوع: DHCP Server ونطاقاته وحجوزاته وFailover، واستكشاف تعارض العناوين وتداخل الشبكات بين الموقع المحلي وAzure.

```mermaid
flowchart LR
    IPAM["IPAM server<br/>member server, not a DC"] -- "GPO-based provisioning" --> GPO["GPOs: IPAM_DHCP, IPAM_DNS, IPAM_DC_NPS"]
    GPO --> DHCP["DHCP servers"]
    GPO --> DNS["DNS servers"]
    GPO --> DC["Domain controllers and NPS"]
    DHCP -- "scopes, leases, events" --> IPAM
    DNS -- "zones, records" --> IPAM
    DC -- "logon events for IP tracking" --> IPAM
    IPAM --> DB["WID or SQL Server database"]
```

#### مثال عملي

**السيناريو:** مؤسسة Domain اسمه `corp.example.com`، فيها DHCP Servers في المقر والفروع. نريد Server باسم `SRV-IPAM01` يجمع البيانات من كل DHCP وDNS وDomain Controllers. الأوامر من وحدة IpamServer، وأسماء المعاملات قد تختلف قليلاً بين الإصدارات، فتحقق منها بـ `Get-Help` قبل التنفيذ.

```powershell
# On SRV-IPAM01 (member server, not a domain controller)
Install-WindowsFeature -Name IPAM -IncludeManagementTools

# Choose GPO-based provisioning (also available in Server Manager > IPAM > Provision the IPAM server)
# Without -ProvisioningMethod the cmdlet assumes Manual; default database is WID
Invoke-IpamServerProvisioning -ProvisioningMethod Automatic -GpoPrefix 'IPAM'

# Run with Domain Admins rights in every managed domain: creates and links IPAM_DHCP, IPAM_DNS
# and IPAM_DC_NPS, and adds this server to the universal group IPAMUG
Invoke-IpamGpoProvisioning -Domain 'corp.example.com' -GpoPrefixName 'IPAM' `
    -IpamServerFqdn 'srv-ipam01.corp.example.com'

# Tell IPAM which domain to discover and which roles to look for
Add-IpamDiscoveryDomain -Name 'corp.example.com' -DiscoverDc $true -DiscoverDns $true -DiscoverDhcp $true

# After discovery (scheduled task or "Start server discovery"), list the servers
Get-IpamServerInventory | Select-Object Name, ServerType, ManageabilityStatus
```

مخرجات تمثيلية قبل تعليم الـ Servers مُدارة:

```text
Name                         ServerType   ManageabilityStatus
----                         ----------   -------------------
dc01.corp.example.com        {DC, DNS}    Unspecified
dhcp01.corp.example.com      {DHCP}       Unspecified
dhcp-br1.corp.example.com    {DHCP}       Unspecified
```

بعد ذلك تُعلَّم الـ Servers **Managed** من Console الـ IPAM (Server Inventory > Edit Server > Manageability status) أو بالأمر `Set-IpamServerInventory -Name 'dhcp01.corp.example.com' -ManageabilityStatus Managed`، فيضيفها IPAM إلى Security Filtering الخاص بالـ GPOs، ثم ننفذ على كل منها `gpupdate /force` حتى تطبق الإعدادات، ونتابع حالة الوصول في Console حتى تصبح **IPAM Access Status: Unblocked**. وأخيراً نضيف الـ Block الخاص بالمؤسسة ونترك IPAM يربط الـ Subnets المكتشفة بها:

| المستوى | القيمة | الحالة في IPAM |
|---|---|---|
| Block | 10.20.0.0/16 | خاص (RFC 1918) |
| Subnet | 10.20.5.0/24 | فرع الرياض |
| Range | 10.20.5.50 – 10.20.5.200 | نطاق DHCP مكتشف من `dhcp-br1` |
| Address | 10.20.5.10 | ثابت: طابعة الفرع |

نسبة الاستخدام في هذا النطاق: النطاق يضم 151 عنواناً (من 50 إلى 200)، فإن كان المؤجر منها 130 عنواناً كانت النسبة 130 ÷ 151 ≈ 86%، وتتجاوز عتبة التنبيه إن ضبطتها عند 80%.

#### الأخطاء الشائعة

- تثبيت IPAM على Domain Controller، وهو غير مدعوم. الصحيح Server عضو مخصص.
- تنفيذ `Invoke-IpamGpoProvisioning` بحساب ليس له صلاحية إنشاء GPOs وربطها بالـ Domain، أو نسيان تنفيذه في كل Domain يحوي Servers مُدارة.
- ترك الـ Servers بحالة Unspecified وانتظار البيانات؛ IPAM لا يجمع شيئاً حتى تُعلَّم Managed ويصلها الـ GPO.
- تغيير النص الذي تبدأ به أسماء الـ GPOs بعد التهيئة، أو حذف الـ GPOs يدوياً، فيفقد IPAM وصوله دون رسالة واضحة.
- الاعتماد على IPAM مصدراً وحيداً للحقيقة دون أن تُدار نطاقات DHCP من خلاله، فتتباعد البيانات.

#### استكشاف الأعطال

- **الحالة Blocked:** افحص على الـ Server المُدار `gpresult /r /scope computer` وتأكد من ظهور الـ GPO المناسب في القائمة المطبقة. إن لم يظهر، فراجع Security Filtering في الـ GPO، وهل أضاف IPAM الـ Server إليه.
- **لا تظهر أحداث التدقيق:** تأكد أن الـ IPAM Server عضو في مجموعة **Event Log Readers** على الـ Domain Controllers والـ DHCP Servers (الـ GPO يفعل ذلك في الطريقة الآلية)، وأن قواعد الـ Firewall الخاصة بالإدارة عن بعد لسجل الأحداث مفتوحة.
- **لا يكتشف IPAM أي Server:** تأكد من تنفيذ `Add-IpamDiscoveryDomain`، ومن تشغيل المهمة المجدولة الخاصة بالاكتشاف في Task Scheduler تحت المسار `Microsoft\Windows\IPAM`.
- **بيانات DHCP قديمة:** المهام المجدولة تعمل بفواصل زمنية، فاستخدم «Retrieve All Server Data» في Console لتحديث فوري.
- **أخطاء قاعدة البيانات:** راجع سجل الأحداث الخاص بـ IPAM في Applications and Services Logs، وتحقق من وصول الـ IPAM Server إلى SQL Server إن نُقلت القاعدة إليه.

#### نقاط مهمة للامتحان

هذه النقاط للمقابلات ولأي امتحان قادم يتناول IPAM:

- IPAM يُثبَّت على **Server عضو، لا على Domain Controller**، ويدير DHCP وDNS ويجمع أحداث الـ Domain Controllers وNPS.
- طريقتا التهيئة: **GPO-based** (ثلاثة GPOs: `_DHCP` و`_DNS` و`_DC_NPS` تمنح الصلاحيات لمجموعة **IPAMUG**) أو **Manual** (الافتراضي في `Invoke-IpamServerProvisioning`)، وتُحدَّد عند تهيئة الـ IPAM Server.
- الـ Server المكتشف لا يُدار حتى تُعلّمه **Managed** ويطبق الـ GPO، فتصبح حالة الوصول **Unblocked**.
- تسلسل مساحة العناوين: **Block ثم Subnet ثم Range ثم Address**، مع نسب استخدام وعتبات تنبيه.
- قاعدة البيانات **WID** افتراضياً، و**SQL Server** خيار من 2012 R2، والصلاحيات عبر مجموعات **IPAM Administrators** و**ASM** و**MSM** و**IP Audit** و**Users**.

#### أسئلة مراجعة

1. ثبّت زميلك IPAM على `DC02` لأنه «Server متاح». ماذا تقول له؟
   <details><summary>الإجابة</summary>تثبيت IPAM على Domain Controller غير مدعوم. يجب أن يكون الـ IPAM Server عضواً عادياً في الـ Domain، لأن IPAM يحتاج إلى مجموعات محلية وصلاحيات تختلف على الـ Domain Controller (لا توجد مجموعات محلية حقيقية عليه)، ولأن فصل الأدوار يقلل سطح الهجوم على الـ Domain Controller. الحل نقله إلى Server عضو مخصص.</details>
2. بعد التهيئة بطريقة GPO ظهرت كل الـ DHCP Servers في IPAM لكنها بلا بيانات. ما أول ما تفحصه؟
   <details><summary>الإجابة</summary>حالة الإدارة (Manageability status): الـ Servers المكتشفة تبدأ Unspecified، ولا تُضاف إلى Security Filtering في الـ GPOs حتى تُعلّم Managed. بعد ذلك يجب أن يطبق كل Server الـ GPO (بـ `gpupdate /force` أو بالانتظار)، ثم تتحول حالة الوصول إلى Unblocked ويبدأ جمع البيانات.</details>
3. طلب فريق الأمن معرفة الجهاز والمستخدم الذين استخدموا عنواناً معيناً قبل أسبوع. أي ميزة في IPAM تخدمه، وما مصادر بياناتها؟
   <details><summary>الإجابة</summary>ميزة تتبع العناوين وتدقيقها (IP address tracking). تجمع أحداث التأجير من DHCP Servers (العنوان وMAC واسم الجهاز)، وأحداث تسجيل الدخول من الـ Domain Controllers وNPS (اسم المستخدم)، فيمكن البحث بالعنوان ضمن فترة زمنية وربطه بالجهاز والمستخدم.</details>
4. نطاق DHCP من 10.20.5.50 إلى 10.20.5.200، والمؤجر 130 عنواناً، وعتبة التنبيه 80%. هل يظهر تنبيه؟
   <details><summary>الإجابة</summary>نعم. النطاق يضم 200 − 50 + 1 = 151 عنواناً، ونسبة الاستخدام 130 ÷ 151 ≈ 86%، وهي أعلى من العتبة 80%، فيظهر النطاق في IPAM بحالة استخدام مرتفع.</details>
5. لماذا خرج IPAM من AZ-802 مع أن DHCP بقي فيه؟
   <details><summary>الإجابة</summary>لأن AZ-802 يركز على المهام اليومية لمسؤول Windows Server الهجين: تشغيل DHCP وضمان توافره واستكشاف أعطال العناوين بين الموقع المحلي وAzure. أما IPAM فأداة إدارة مركزية إضافية، تستبدلها المؤسسات الكبيرة غالباً بأدوات DDI متخصصة، ولا تمتد إلى إدارة عناوين Azure، فصار معرفة إثرائية لا هدفاً امتحانياً.</details>

#### اللابات وبنك الأسئلة

- لا يوجد في المستودع Lab مخصص لـ IPAM؛ أقرب Lab هو [Lab 03-02: DHCP Failover](../../../windows-server/03-network-services/02-dhcp-and-ipam/labs/win-lab-03-02-dhcp-failover/README.md) — المستوى الأساسي، ويمكن إضافة IPAM إلى بيئته نفسها.
- الوحدة النظرية: [وحدة 03-02: DHCP وIPAM](../../../windows-server/03-network-services/02-dhcp-and-ipam/README.md) (قسم IPAM فيها).
- أقسام مرتبطة في المنهج الحالي: [4.2.a دور DHCP Server](04-networking.md#topic-4.2.a) و[4.2.c نطاقات DHCP](04-networking.md#topic-4.2.c) و[4.2.e التوافر العالي لـ DHCP](04-networking.md#topic-4.2.e) و[4.2.b استكشاف أعطال العناوين في البيئة الهجينة](04-networking.md#topic-4.2.b).
- لا يوجد بنك أسئلة مخصص لهذا الموضوع لأنه خارج المنهج الحالي.

<a id="legacy-remote-access-vpn"></a>
### L1.2 — دور Remote Access: الـ VPN والتوجيه وDirectAccess (Remote Access role: RRAS VPN, site-to-site VPN and DirectAccess)

#### الشرح

> **من المنهج السابق:** كان «تنفيذ دور Remote Access وإدارته» و«تنفيذ VPN من موقع إلى موقع» هدفين في امتحان AZ-800 (4.3.a و4.3.f)، وكان امتحان 70-741 يطلب إعداد الـ VPN وDirectAccess والتوجيه وNAT. خرجت كلها من AZ-802، وقد أعلنت Microsoft في **يونيو 2024** أن DirectAccess تقنية مهملة (Deprecated) ستُزال في إصدار قادم من Windows، وتوصي بشدة باستخدام Always On VPN بدلاً منه في أي نشر جديد.

**دور Remote Access وخدماته.** في Windows Server يجمع دور **Remote Access** ثلاث خدمات فرعية (Role services): **DirectAccess and VPN (RAS)**، و**Routing** الذي يحول الـ Server إلى Router برمجي يدعم التوجيه وNAT والـ Demand-dial interfaces، و**Web Application Proxy** لنشر تطبيقات الويب الداخلية (وكان مرتبطاً بـ AD FS). ويُدار الدور تاريخياً من Console **Routing and Remote Access (RRAS)** ومن **Remote Access Management Console**، ومن وحدة PowerShell المسماة RemoteAccess.

**بروتوكولات الـ VPN.** يدعم RRAS أربعة بروتوكولات Tunnel، ويجب أن تعرف ما يمر في الـ Firewall لكل منها:

| البروتوكول | النقل | المصادقة والتشفير | الحالة اليوم |
|---|---|---|---|
| PPTP | TCP 1723 + بروتوكول GRE (رقم 47) | MS-CHAPv2 وMPPE | ضعيف ومهمل، لا يُنشر |
| L2TP/IPsec | UDP 500 و4500 (ومعها UDP 1701 داخل IPsec) | IPsec بشهادة أو Pre-shared key | مدعوم، يتعثر أحياناً خلف NAT |
| SSTP | TCP 443 فوق TLS | يحتاج شهادة Server يثق بها الـ Client، مع CRL يمكن الوصول إليها | يعبر تقريباً أي Firewall أو Proxy |
| IKEv2 | UDP 500 و4500 | IPsec بشهادات أو EAP، ويدعم MOBIKE لإعادة الاتصال عند تبدل الشبكة | الخيار المفضل حديثاً |

**المصادقة وتوزيع العناوين.** يصادق RRAS الـ Clients إما بنفسه عبر Windows authentication (حسابات الـ Domain وخصائص Dial-in للمستخدم)، وإما بتمرير الطلب إلى **RADIUS Server**، وهو غالباً NPS (القسم L1.3). وطرق المصادقة المقبولة تُحدد في الـ Server: EAP (للشهادات وPEAP)، أو MS-CHAPv2، والطرق القديمة مثل PAP وCHAP يجب أن تبقى معطلة. وتُوزَّع العناوين على الـ Clients إما من DHCP Server عبر الـ Server نفسه، وإما من **نطاق ثابت (Static pool)** يُعرَّف في RRAS، ويجب أن يكون للشبكة الداخلية مسار عائد إلى هذا النطاق.

**الـ VPN من موقع إلى موقع.** يستطيع RRAS إنشاء **Demand-dial interface** دائمة أو عند الحاجة، تربط موقعين عبر IKEv2 بـ Pre-shared key أو شهادة. وكان AZ-800 يطلب ربط RRAS محلي بـ **Azure VPN Gateway**: تنشئ في Azure الـ Virtual Network Gateway وLocal Network Gateway يمثل الموقع المحلي، ثم Connection من نوع Site-to-site، وتطابق الإعدادات في RRAS. وكان معه أيضاً **Azure Network Adapter** الذي يجعل Windows Admin Center ينشئ اتصال Point-to-site من Server واحد إلى Azure VPN Gateway. وانتبه إلى أن Microsoft لا تدعم تشغيل دور Remote Access (VPN أو DirectAccess) على VM داخل Azure؛ فطرف Azure يكون دائماً VPN Gateway، وRRAS يبقى في الموقع المحلي.

**DirectAccess.** ظهر في Windows Server 2008 R2 مع Windows 7، ثم بُسّط نشره في Windows Server 2012. الفكرة أن الحاسوب المحمول المنضم إلى الـ Domain يتصل تلقائياً وبلا تدخل المستخدم بشبكة المؤسسة كلما كان على الإنترنت، فتصله الـ Group Policy والتحديثات حتى قبل تسجيل الدخول. يعتمد DirectAccess على IPv6 داخل الـ Tunnel، وعلى تقنيات انتقال لحمله عبر IPv4: **6to4** و**Teredo** و**IP-HTTPS** (فوق TCP 443)؛ وبما أن 6to4 وTeredo صارا معطلين افتراضياً في إصدارات Windows 10 الحديثة، فـ IP-HTTPS هو ما يُستخدم عملياً. ويعرف الـ Client أنه داخل الشبكة عبر **Network Location Server (NLS)**، وهو موقع HTTPS داخلي: إن وصل إليه فهو داخل الشبكة فلا يفعّل الـ Tunnel. ويستخدم **Name Resolution Policy Table (NRPT)** ليرسل استعلامات أسماء الـ Domain الداخلي إلى DNS المؤسسة. وكانت قيوده كثيرة: يتطلب Clients بإصدار Enterprise منضمة إلى الـ Domain، ولا يعمل لغير Windows.

**ما الذي حل محله؟** حلت **Always On VPN** محل DirectAccess في الموقع المحلي: **Device tunnel** بـ IKEv2 وحده وشهادة الجهاز يتصل قبل تسجيل الدخول لأغراض الإدارة، ويتطلب جهازاً منضماً إلى الـ Domain بإصدار Enterprise أو Education، و**User tunnel** بـ IKEv2 أو SSTP لمصادقة المستخدم، ويعمل على كل إصدارات Windows وعلى الأجهزة المنضمة إلى Microsoft Entra ID أو غير المنضمة، ويُنشر الملف التعريفي عبر Intune أو ProfileXML، ويعمل RRAS أو جهاز من طرف آخر نقطةَ إنهاء للـ Tunnel. وفي السحابة صارت خدمات الوصول القائم على مبدأ الثقة المعدومة مثل **Microsoft Entra Private Access** بديلاً للـ VPN التقليدي، وكانت هي الأخرى ضمن AZ-800 (4.3.h). أما في AZ-802 فالبدائل المطلوبة للوصول الإداري هي Azure Bastion والـ JIT VM access (القسم 3.2.d)، وSMB over QUIC للوصول إلى الملفات دون VPN (القسم 5.2.d).

```mermaid
flowchart LR
    C["Remote client<br/>IKEv2 or SSTP"] -- "UDP 500/4500 or TCP 443" --> FW["Edge firewall"]
    FW --> R["RRAS server<br/>two NICs, static pool 10.0.150.0/24"]
    R -- "RADIUS 1812/1813" --> N["NPS server"]
    N -- "LDAP / Kerberos" --> DC["Domain controller"]
    R --> LAN["Internal network 10.0.100.0/24<br/>needs route back to the VPN pool"]
```

#### مثال عملي

**السيناريو:** Server باسم `SRV-VPN01` بـ Interface خارجية وأخرى داخلية، نريده VPN Server يقبل IKEv2 وSSTP بالشهادات، ويوزع عناوين من نطاق ثابت 10.0.150.10 حتى 10.0.150.200، ويستخدم الشهادة `vpn.corp.example.com` لـ SSTP. الأوامر من وحدة RemoteAccess كما في الوحدة النظرية للمستودع.

```powershell
# Install the role services
Install-WindowsFeature -Name RemoteAccess, DirectAccess-VPN, Routing -IncludeManagementTools

# Deploy VPN only (no DirectAccess)
Install-RemoteAccess -VpnType Vpn

# Accept EAP for users; advertise certificate-based IKEv2 machine authentication
Set-VpnAuthProtocol -UserAuthProtocolAccepted EAP -TunnelAuthProtocolsAdvertised Certificates `
    -RootCertificateNameToAccept (Get-ChildItem Cert:\LocalMachine\Root |
        Where-Object Subject -like '*CORP-ROOT-CA*')

# TLS certificate for SSTP: subject must match the public name clients use
Set-RemoteAccess -SslCertificate (Get-ChildItem Cert:\LocalMachine\My |
    Where-Object Subject -eq 'CN=vpn.corp.example.com')

# Static address pool for VPN clients
Set-VpnIPAddressAssignment -IPAssignmentMethod StaticPool -IPAddressRange 10.0.150.10,10.0.150.200

Get-RemoteAccess | Select-Object VpnStatus, SslCertificate
Get-RemoteAccessConnectionStatistics | Format-List ClientIPAddress, UserName, ConnectionType
```

مخرجات تمثيلية:

```text
VpnStatus SslCertificate
--------- --------------
Installed [Subject] CN=vpn.corp.example.com ...

ClientIPAddress : {10.0.150.11}
UserName        : {corp.example.com\sara.ahmed}
ConnectionType  : Vpn

ClientIPAddress : {10.0.150.12}
UserName        : {corp.example.com\omar.khaled}
ConnectionType  : Vpn
```

ثم نضيف على الـ Router الداخلي أو على الـ Default Gateway للشبكة 10.0.100.0/24 مساراً إلى النطاق 10.0.150.0/24 عبر العنوان الداخلي للـ VPN Server، وإلا وصل الـ Client إلى الـ VPN Server وحده ولم تعد إليه الردود من بقية الأجهزة. ونفتح في الـ Firewall الخارجي UDP 500 و4500 لـ IKEv2 وTCP 443 لـ SSTP فقط، ولا نفتح PPTP.

#### الأخطاء الشائعة

- نشر PPTP «لأنه يعمل بسرعة»؛ هو ضعيف ومهمل، ويكشف كلمات المرور عبر MS-CHAPv2 لمن يلتقطها.
- شهادة SSTP لا يطابق اسمها الاسم الذي يتصل به الـ Client، أو صادرة من CA لا يثق بها، أو CRL الخاصة بها غير قابلة للوصول من الإنترنت.
- نسيان المسار العائد إلى نطاق عناوين الـ VPN، أو اختيار نطاق يتداخل مع شبكة داخلية.
- ترك طرق مصادقة قديمة (PAP وCHAP) مفعّلة في الـ Server.
- محاولة نشر DirectAccess لـ Clients بإصدار Pro أو غير منضمة إلى الـ Domain، أو التخطيط لـ DirectAccess في مشروع جديد بدل Always On VPN.

#### استكشاف الأعطال

- **الخطأ 0x80092013 في SSTP:** الـ Client لا يصل إلى CRL شهادة الـ Server. انشر CRL على عنوان HTTP يمكن الوصول إليه من الإنترنت، واختبر بـ `certutil -verify -urlfetch`.
- **الاتصال يفشل في IKEv2 خلف NAT:** تأكد من مرور UDP 4500، وأن الشهادة تحمل EKU المناسب لـ IKE حسب التصميم، وراجع سجل الأحداث RemoteAccess على الـ Server.
- **رفض المصادقة:** إن كان RRAS يمرر إلى NPS، فراجع على NPS الحدث 6273 ورمز السبب (القسم L1.3)؛ وإن كانت المصادقة محلية، فراجع خاصية Network Access Permission في تبويب Dial-in للمستخدم.
- **الاتصال قائم لكن بلا وصول:** افحص `Get-VpnIPAddressAssignment`، والمسار العائد، وقواعد الـ Firewall الداخلية.
- **DirectAccess:** الأداة الكلاسيكية للتشخيص على الـ Client هي `Get-DAConnectionStatus`، وتجاوز NLS عن طريق الخطأ (إن كان NLS غير متاح من الداخل) يجعل الأجهزة الداخلية تظن أنها خارج الشبكة فتتعطل أسماء الـ Domain.

#### نقاط مهمة للامتحان

هذه النقاط للمقابلات ولأي امتحان قادم في الشبكات أو الوصول البعيد:

- **SSTP = TCP 443** ويحتاج شهادة Server صحيحة الاسم وCRL قابلة للوصول، و**IKEv2 = UDP 500/4500** ويدعم MOBIKE، و**PPTP** مهمل.
- دور Remote Access = **DirectAccess and VPN (RAS)** و**Routing** و**Web Application Proxy**.
- عناوين الـ Clients من **DHCP** أو **Static pool**، ويجب وجود **مسار عائد** إلى النطاق.
- **DirectAccess**: IPv6 فوق 6to4 وTeredo وIP-HTTPS، وNLS لتحديد الموقع، وNRPT لتوجيه الأسماء، ويتطلب Windows Enterprise منضماً إلى الـ Domain؛ وبديله **Always On VPN** (Device tunnel وUser tunnel).
- الـ VPN من موقع إلى موقع مع Azure يحتاج **Virtual Network Gateway** و**Local Network Gateway** وConnection، مع تطابق إعدادات IKE في الطرفين.

#### أسئلة مراجعة

1. موظفون في فنادق تحجب كل شيء عدا HTTPS لا يستطيعون الاتصال بـ VPN الشركة المبني على IKEv2. ما الحل الأبسط على RRAS؟
   <details><summary>الإجابة</summary>تفعيل SSTP بجانب IKEv2، لأنه يعمل فوق TCP 443 داخل TLS فيعبر الشبكات التي لا تسمح إلا بـ HTTPS. يحتاج ذلك شهادة Server تطابق الاسم العام وصادرة من CA يثق بها الـ Client، مع CRL قابلة للوصول، وفتح TCP 443 نحو الـ VPN Server.</details>
2. يتصل المستخدم بالـ VPN ويحصل على العنوان 10.0.150.25، ويستطيع الوصول إلى الـ VPN Server فقط. ما السبب المرجح؟
   <details><summary>الإجابة</summary>غياب المسار العائد: الأجهزة الداخلية لا تعرف أن الشبكة 10.0.150.0/24 تقع خلف الـ VPN Server، فترسل ردودها إلى الـ Default Gateway الذي لا يعرفها. الحل إضافة مسار إلى النطاق عبر العنوان الداخلي للـ VPN Server، أو توزيع عناوين من الشبكة الداخلية نفسها عبر DHCP مع تفعيل التمرير المناسب.</details>
3. ما وظيفة Network Location Server في DirectAccess، وماذا يحدث إن تعطل؟
   <details><summary>الإجابة</summary>هو موقع HTTPS داخلي يحاول الـ Client الوصول إليه: إن نجح عرف أنه داخل الشبكة فلا يفعّل الـ Tunnel ولا يستخدم NRPT. إن تعطل NLS ظنت الأجهزة الداخلية أنها خارج الشبكة، فتحاول بناء الـ Tunnel وتطبيق NRPT، فتفشل أسماء الـ Domain الداخلية وتتعطل الخدمات، ولهذا يجب أن يكون NLS عالي التوافر.</details>
4. مؤسسة ما زالت تستخدم DirectAccess وتريد خطة بديلة. ماذا تقترح ولماذا؟
   <details><summary>الإجابة</summary>Always On VPN: Device tunnel بـ IKEv2 وشهادة الجهاز ليتصل الجهاز قبل تسجيل الدخول للإدارة والـ Group Policy، وUser tunnel بـ IKEv2 أو SSTP لوصول المستخدم، مع RRAS أو VPN Gateway من طرف آخر وNPS للتفويض، وإدارة الملفات التعريفية عبر Intune. والـ User tunnel يعمل على كل إصدارات Windows حتى غير المنضمة إلى الـ Domain، أما الـ Device tunnel فيبقى مشروطاً بإصدار Enterprise أو Education منضم إلى الـ Domain (كما كان DirectAccess)، ولا يعتمد أي منهما على تقنيات انتقال IPv6. وتقييم Microsoft Entra Private Access خيار إضافي لنموذج الثقة المعدومة.</details>
5. لماذا يُعد تفعيل PPTP خطأً حتى لو طلبه تطبيق قديم؟
   <details><summary>الإجابة</summary>لأن PPTP يعتمد على MS-CHAPv2 وMPPE، وكسرهما معروف: من يلتقط الـ Handshake يستطيع استرجاع ما يكافئ كلمة المرور ثم فك تشفير الـ Session. وهو أيضاً يحتاج إلى GRE الذي يتعثر خلف كثير من أجهزة NAT. الحل الصحيح تحديث الـ Client أو استخدام IKEv2 أو SSTP.</details>

#### اللابات وبنك الأسئلة

- [Lab 03-03-02: VPN للوصول البعيد بـ RRAS (IKEv2 وSSTP) مع NPS والشهادات](../../../windows-server/03-network-services/03-nps-radius-and-remote-access/labs/win-lab-03-03-02-rras-ikev2-sstp-vpn-nps/README.md) — المستوى المتوسط.
- الوحدة النظرية: [وحدة 03-03: NPS والـ RADIUS والوصول البعيد](../../../windows-server/03-network-services/03-nps-radius-and-remote-access/README.md).
- أقسام مرتبطة في المنهج الحالي: [3.2.d الوصول JIT وAzure Bastion](03-virtual-machines.md#topic-3.2.d) و[5.2.d SMB over QUIC](05-storage-and-files.md#topic-5.2.d) و[3.2.e إعداد شبكات الـ VMs في Azure](03-virtual-machines.md#topic-3.2.e) و[7.2.a استكشاف أعطال الاتصال](07-monitoring-troubleshooting.md#topic-7.2.a).
- لا يوجد بنك أسئلة مخصص لهذا الموضوع لأنه خارج المنهج الحالي.

<a id="legacy-nps-radius"></a>
### L1.3 — خدمة Network Policy Server وRADIUS (Network Policy and Access Services: NPS as RADIUS server and proxy)

#### الشرح

> **من المنهج السابق:** كان «تنفيذ دور Network Policy and Access Services وإدارته» هدفاً في امتحان AZ-800 (4.3.d)، وكان امتحان 70-741 يطلب إعداد NPS بسياساته وقوالبه وشهاداته. لا يذكر AZ-802 دور NPS، لكنه ما زال حجر الأساس لمصادقة 802.1X والـ VPN في الشبكات المبنية على Windows.

**ما RADIUS، وأين يقع NPS منه؟** **RADIUS** بروتوكول مصادقة وتفويض ومحاسبة (AAA) بين جهاز يتحكم في الدخول إلى الشبكة وServer يتخذ القرار. في مصطلحاته: **الـ RADIUS Client** هو الجهاز الذي يفرض القرار، ويسمى أيضاً **Network Access Server (NAS)**: Switch يطبق 802.1X، أو Wireless LAN Controller، أو VPN Server مثل RRAS. و**الـ RADIUS Server** هو من يتحقق من الهوية ويعيد القبول أو الرفض مع خصائص (Attributes) مثل رقم الـ VLAN. و**الـ RADIUS Proxy** يمرر الطلبات إلى مجموعة Servers أخرى بحسب الـ Realm أو خصائص الطلب. يعمل RADIUS فوق UDP على الـ Port **1812** للمصادقة و**1813** للمحاسبة، ويقبل NPS أيضاً الـ Ports القديمة 1645 و1646. ويتشارك الطرفان **Shared secret** يُستخدم لحماية بعض الحقول وللتحقق من سلامة الرسائل.

**Network Policy Server (NPS)** هو تنفيذ Microsoft لـ RADIUS Server وProxy، وقد حل في Windows Server 2008 محل خدمة IAS القديمة. يُثبَّت ضمن دور **Network Policy and Access Services**، وكان الدور يضم في 2008 و2012 أيضاً **Network Access Protection (NAP)** الذي يفحص صحة الأجهزة، ثم أزيل NAP في Windows Server 2016. ولكي يقرأ NPS خصائص الطلب الهاتفي (Dial-in) للمستخدمين في AD، يُسجَّل في الـ Domain فيُضاف حساب الحاسوب إلى مجموعة **RAS and IAS Servers**.

**ترتيب معالجة الطلب.** يمر كل طلب بمرحلتين:

| المرحلة | ماذا تحدد | أمثلة على الشروط والإعدادات |
|---|---|---|
| **Connection Request Policies (CRP)** | هل يعالج NPS الطلب محلياً أم يمرره إلى Remote RADIUS server group (أي دور الـ Proxy) | نوع الـ NAS، أو الـ Realm في اسم المستخدم، أو عنوان الـ Client، أو الوقت |
| **Network Policies (NP)** | هل يُقبل المستخدم، وبأي قيود وخصائص | **Conditions** (مجموعة Windows، نوع الـ NAS Port مثل Ethernet أو Wireless أو Virtual)، و**Constraints** (طرق المصادقة مثل PEAP أو EAP-TLS، والـ Idle Timeout)، و**Settings** (خصائص RADIUS مثل Tunnel-Type وTunnel-Medium-Type وTunnel-Pvt-Group-ID لإسناد VLAN) |

تُقيَّم الـ Policies في كل مرحلة **بالترتيب**، وأول Policy تتطابق شروطها هي التي تُطبَّق. فإن تطابقت Network Policy ووُجد أن نوعها «رفض الوصول» رُفض الطلب، وإن لم تتطابق أي Policy رُفض الطلب أيضاً. ويُراعى كذلك إعداد Network Access Permission في تبويب Dial-in لحساب المستخدم: القيمة الافتراضية الحديثة **Control access through NPS Network Policy** تترك القرار للـ Policy.

**طرق EAP.** المصادقة اللاسلكية والسلكية الحديثة تعتمد على EAP: **PEAP-MSCHAPv2** (كلمة مرور المستخدم داخل Tunnel تحميه شهادة الـ NPS Server)، و**EAP-TLS** (شهادة على الـ Client والـ Server، وهو الأقوى)، و**PEAP-TLS**. في كل الحالات يحتاج NPS إلى **شهادة Server Authentication** صادرة من CA يثق بها الـ Client، وهنا تظهر علاقة NPS بخدمة AD CS (القسم L1.7).

**المحاسبة والتوافر.** يسجل NPS طلبات المحاسبة في ملفات نصية محلية أو في SQL Server. وللتوافر العالي تُنشر اثنتان أو أكثر من الـ NPS Servers، ويُعرَّف كل منها على الـ Switches والـ Controllers، وتُنسخ الإعدادات بينها بـ `Export-NpsConfiguration` و`Import-NpsConfiguration`، مع حماية ملف التصدير لأنه يحوي الـ Shared secrets. وتوجد **NPS extension for Microsoft Entra multifactor authentication** التي تضيف تحققاً متعدد العوامل من السحابة إلى طلبات RADIUS، مثل اتصالات الـ VPN.

```mermaid
sequenceDiagram
    participant S as Supplicant (Windows client)
    participant A as Switch (RADIUS client)
    participant N as NPS (RADIUS server)
    participant D as Domain controller
    S->>A: EAPOL start, EAP identity
    A->>N: Access-Request (EAP inside RADIUS, UDP 1812)
    N->>N: Match connection request policy, then network policy
    N->>D: Validate account and group membership
    N-->>A: Access-Accept + Tunnel attributes (VLAN 10)
    A-->>S: EAP success, port authorized in VLAN 10
```

#### مثال عملي

**السيناريو:** Server باسم `SRV-NPS01` (10.0.100.30) يخدم Switch وصول اسمه `ASW1` (10.0.100.5) لمصادقة 802.1X بـ PEAP-MSCHAPv2، ويضع أعضاء مجموعة `GG-Staff` في VLAN 10. النقطة الحساسة هي الـ Shared secret: لا نكتبه في الـ Script، بل يُطلب عند التشغيل.

```powershell
# NPS role and registration in AD (adds the computer to 'RAS and IAS Servers')
Install-WindowsFeature -Name NPAS -IncludeManagementTools
netsh ras add registeredserver domain=corp.example.com server=SRV-NPS01

# RADIUS client: the shared secret is typed at run time; the cmdlet expects a string
$s = Read-Host -AsSecureString 'Shared secret for ASW1'
$b = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($s)
New-NpsRadiusClient -Name 'ASW1' -Address '10.0.100.5' `
    -SharedSecret ([Runtime.InteropServices.Marshal]::PtrToStringBSTR($b))
[Runtime.InteropServices.Marshal]::ZeroFreeBSTR($b)

Get-NpsRadiusClient | Select-Object Name, Address, Enabled
```

ثم تُنشأ الـ Network Policy من Console **Network Policy Server** (NPS > Policies > Network Policies > New): الشرط Windows Groups = `CORP\GG-Staff` ونوع الـ NAS Port = Ethernet، والقيد Authentication Methods = PEAP (Secured password EAP-MSCHAP v2) مع شهادة الـ NPS Server، والإعدادات Tunnel-Type = Virtual LANs (VLAN) وTunnel-Medium-Type = 802 وTunnel-Pvt-Group-ID = 10. وعلى الـ Switch (صيغة IOS، والسر بالقيمة النائبة فقط):

```text
aaa new-model
radius server NPS01
 address ipv4 10.0.100.30 auth-port 1812 acct-port 1813
 key CHANGE_ME_LAB_ONLY
aaa group server radius RADIUS-NPS
 server name NPS01
aaa authentication dot1x default group RADIUS-NPS
aaa authorization network default group RADIUS-NPS
dot1x system-auth-control
```

مخرجات تمثيلية لحدث القبول في سجل Security على NPS:

```text
Event ID 6272  Network Policy Server granted access to a user.
  User: CORP\sara.ahmed
  NAS IPv4 Address: 10.0.100.5   NAS Port-Type: Ethernet
  Connection Request Policy Name: Use Windows authentication for all users
  Network Policy Name: Wired-Staff-VLAN10
  Authentication Type: PEAP   EAP Type: Microsoft: Secured password (EAP-MSCHAP v2)
```

#### الأخطاء الشائعة

- إضافة الـ Switch بعنوان غير العنوان الذي يرسل منه طلبات RADIUS فعلاً (مثل عنوان Interface أخرى)، فيعامله NPS كجهاز مجهول.
- اختلاف الـ Shared secret بين الطرفين، أو كتابته في Script أو في مستند مشترك.
- نسيان تسجيل NPS في AD، فلا يقرأ خصائص Dial-in ويفشل التفويض لبعض الحسابات.
- ترتيب Policies خاطئ: Policy عامة في الأعلى تلتقط الطلب قبل الـ Policy المخصصة.
- غياب شهادة Server Authentication على NPS، أو شهادة من CA لا يثق بها الـ Client، فيفشل PEAP قبل أن يصل إلى كلمة المرور.

#### استكشاف الأعطال

| العَرَض | السبب المرجح | التشخيص |
|---|---|---|
| الـ Switch يعلن الـ RADIUS Server ميتاً ولا شيء في سجلات NPS | UDP 1812 محجوب، أو عنوان المصدر ليس RADIUS Client | قاعدة الـ Firewall الخاصة بـ NPS، والحدث 13 في سجل System (طلب من عنوان ليس RADIUS Client مُعرَّفاً) |
| الحدث 18 في سجل System عن Message-Authenticator غير صالح | اختلاف الـ Shared secret | أعد إدخال السر في الطرفين |
| الحدث 6273 برمز السبب 48 | لم يتطابق الطلب مع أي Network Policy | قارن الشروط مع خصائص الطلب في الحدث |
| الحدث 6273 برمز السبب 66 | طريقة المصادقة في الـ Policy لا تطابق طريقة الـ Client | قيود الـ Policy مقابل إعداد الـ Client |
| الحدث 6273 برمز السبب 16 | بيانات اعتماد خاطئة | الحساب وكلمة المرور |
| الحدث 6273 برمز السبب 22 | تعذرت معالجة نوع EAP، غالباً لغياب شهادة الـ Server | سجّل شهادة Server Authentication للـ NPS |
| المستخدم مقبول لكنه في VLAN خاطئة | خصائص Tunnel ناقصة أو تفويض الشبكة غير مفعل على الـ Switch | `show authentication sessions` على الـ Switch |

وتأكد من تفعيل تدقيق NPS: `auditpol /get /subcategory:"Network Policy Server"`، وإلا لن تظهر الأحداث 6272 و6273 أصلاً.

#### نقاط مهمة للامتحان

هذه النقاط للمقابلات ولامتحانات الشبكات والأمان القادمة:

- RADIUS = **UDP 1812** للمصادقة و**1813** للمحاسبة (ويقبل NPS **1645/1646** القديمة)، والـ NAS هو الـ RADIUS Client.
- NPS يعالج الطلب بـ **Connection Request Policies** أولاً (محلي أم Proxy)، ثم **Network Policies** (Conditions ثم Constraints ثم Settings)، وأول تطابق يحكم.
- التسجيل في AD يضع حساب الحاسوب في مجموعة **RAS and IAS Servers**.
- **6272** = قبول، و**6273** = رفض مع Reason Code؛ و48 = لا Policy مطابقة، و66 = طريقة مصادقة غير مطابقة، و16 = بيانات اعتماد خاطئة.
- إسناد VLAN ديناميكياً عبر **Tunnel-Type** و**Tunnel-Medium-Type** و**Tunnel-Pvt-Group-ID**، وNAP أزيل في **Windows Server 2016**.

#### أسئلة مراجعة

1. شركة لها فرعان، ومستخدمو الفرع الثاني ينتمون إلى Forest أخرى لها NPS خاص. كيف يعالج NPS المقر طلباتهم؟
   <details><summary>الإجابة</summary>بدور الـ RADIUS Proxy: تُنشأ Connection Request Policy تطابق الـ Realm (مثل لاحقة الـ Domain في اسم المستخدم) وتمرر الطلب إلى Remote RADIUS server group تضم NPS الـ Forest الأخرى، بينما تعالج Policy أخرى بقية الطلبات محلياً.</details>
2. أنشأت Network Policy لمجموعة الموظفين، لكن الحدث 6273 يظهر برمز السبب 48 مع أن المستخدم عضو في المجموعة. ما الذي تفحصه؟
   <details><summary>الإجابة</summary>الرمز 48 يعني أن الطلب لم يطابق أي Network Policy. افحص الشروط الأخرى غير المجموعة، مثل نوع الـ NAS Port (Ethernet مقابل Wireless أو Virtual)، وترتيب الـ Policies، وهل سبقتها Policy رفض. وافحص أيضاً أن عضوية المجموعة وصلت إلى الـ Domain Controller الذي يسأله NPS.</details>
3. لماذا يفشل PEAP-MSCHAPv2 على كل الأجهزة فور تثبيت NPS جديد، مع أن كلمات المرور صحيحة؟
   <details><summary>الإجابة</summary>لأن PEAP يبني أولاً Tunnel محمياً بشهادة الـ NPS Server. إن لم يكن على NPS شهادة Server Authentication، أو كانت صادرة من CA لا يثق بها الـ Client، أو كان الـ Client مضبوطاً على التحقق من اسم Server مختلف، يفشل بناء الـ Tunnel قبل إرسال كلمة المرور. الحل تسجيل شهادة صحيحة من CA موثوقة وضبط الـ Clients عليها.</details>
4. كيف تنقل إعداد NPS إلى Server ثانٍ للتوافر العالي، وما الخطر الأمني في ذلك؟
   <details><summary>الإجابة</summary>بتصدير الإعداد بـ `Export-NpsConfiguration` واستيراده بـ `Import-NpsConfiguration` على الـ Server الثاني، ثم إضافة الـ Server الثاني على كل RADIUS Client. ملف التصدير يحوي الـ Shared secrets، فيجب حمايته وحذفه بعد الاستيراد.</details>
5. ما الفرق بين القيمة Allow access وControl access through NPS Network Policy في تبويب Dial-in لحساب المستخدم؟
   <details><summary>الإجابة</summary>Allow access تسمح للحساب صراحة من جهة الحساب، فيتجاهل NPS إعداد Grant/Deny في الـ Policy لهذا الحساب لكنه يبقى يطبق الشروط والقيود. أما Control access through NPS Network Policy فتترك قرار القبول أو الرفض لإعداد الـ Network Policy المطابقة، وهي القيمة المفضلة لأن الإدارة تصبح مركزية في NPS.</details>

#### اللابات وبنك الأسئلة

- [Lab 03-03: NPS كـ RADIUS لمصادقة 802.1X وإدارة أجهزة Cisco](../../../windows-server/03-network-services/03-nps-radius-and-remote-access/labs/win-lab-03-03-nps-8021x-radius/README.md) — المستوى الأساسي.
- [Lab 03-03-02: VPN بـ RRAS مع Policies NPS والشهادات](../../../windows-server/03-network-services/03-nps-radius-and-remote-access/labs/win-lab-03-03-02-rras-ikev2-sstp-vpn-nps/README.md) — المستوى المتوسط.
- [Lab 03-03-03: مطاردة أعطال RADIUS و802.1X](../../../windows-server/03-network-services/03-nps-radius-and-remote-access/labs/win-lab-03-03-03-radius-8021x-fault-hunt/README.md) — المستوى المتقدم.
- الوحدة النظرية: [وحدة 03-03: NPS والـ RADIUS والوصول البعيد](../../../windows-server/03-network-services/03-nps-radius-and-remote-access/README.md).
- أقسام مرتبطة: [6.2.i بروتوكولات المصادقة في AD DS](06-security.md#topic-6.2.i) و[7.1.e إدارة سجلات الأحداث](07-monitoring-troubleshooting.md#topic-7.1.e)، وفي كتاب CCNA: [5.8 مفاهيم AAA](../ccna-200-301-v1.1/05-security-fundamentals.md#topic-5.8).
- لا يوجد بنك أسئلة مخصص لهذا الموضوع لأنه خارج المنهج الحالي.

<a id="legacy-branchcache"></a>
### L1.4 — BranchCache لتسريع الفروع (BranchCache: distributed and hosted cache modes)

#### الشرح

> **من المنهج السابق:** كان «إعداد BranchCache» هدفاً في امتحان AZ-800 (5.2.c) ضمن خدمات الملفات، وكان قبله ضمن موضوعات الفروع في إصدارات سابقة من المنهج. خرج من AZ-802، الذي يعالج الفروع اليوم عبر Azure File Sync ومزامنة المحتوى إلى Server محلي.

**المشكلة.** فرع فيه ثلاثون موظفاً يتصل بالمقر بـ WAN Link بطيء. يفتح الموظف الأول عرضاً تقديمياً بحجم 200 ميجابايت من File Server في المقر، ثم يفتحه الموظف الثاني، ثم الثالث، وفي كل مرة يعبر الملف كله الـ Link نفسه. **BranchCache**، الذي ظهر في Windows Server 2008 R2 وWindows 7، يجعل الملف يعبر الـ WAN **مرة واحدة**، ثم يُخدم من Cache داخل الفرع، مع بقاء التحقق من الصلاحيات على الـ Server الأصلي.

**كيف يعمل؟** الفكرة الذكية أن الـ Client لا يطلب المحتوى من الـ Cache مباشرة، بل يطلب أولاً من **Content Server** في المقر **بيانات تعريف المحتوى (Content information)**، أي مجموعة Hashes تصف أجزاء الملف، وهي صغيرة جداً. والـ Content Server لا يعطيها إلا لمن يملك صلاحية قراءة الملف، فيبقى الأمان كما هو. ثم يبحث الـ Client بهذه الـ Hashes عن الأجزاء داخل الفرع؛ فإن وجدها أخذها محلياً، وإلا أخذها من المقر ثم صارت متاحة لغيره. والـ Hashes نفسها تحمي سلامة البيانات، لأن الـ Client يتحقق من كل جزء يستلمه.

**أنواع الـ Content Servers:**

- **File Server:** يحتاج خدمة الدور **BranchCache for Network Files** (الاسم في PowerShell `FS-BranchCache`)، وتفعيل **Hash Publication for BranchCache** عبر الـ Group Policy، ثم تفعيل BranchCache على كل مشاركة مطلوبة.
- **Web Server أو BITS Server:** يحتاج ميزة **BranchCache** على الـ Server.

**وضعا الـ Cache في الفرع:**

| الوضع | أين يُخزن المحتوى | الاكتشاف | يناسب |
|---|---|---|---|
| **Distributed cache mode** | على أجهزة الـ Clients نفسها في الفرع | الـ Clients تسأل بعضها بـ WS-Discovery (UDP 3702) داخل الـ Subnet نفسه، وتنقل المحتوى عبر HTTP (TCP 80) | فرع صغير بلا Server، وSubnet واحد |
| **Hosted cache mode** | على **Hosted Cache Server** في الفرع | يُعرَّف للـ Clients بالـ Group Policy، أو تكتشفه آلياً عبر Service Connection Point في AD (من Windows Server 2012 وWindows 8)؛ ويقدّم الـ Clients المحتوى للـ Server ويسترجعونه منه عبر HTTP، وتُستخدم HTTPS حين تُطلب مصادقة الـ Clients، وكانت HTTPS بشهادة إلزامية مع Hosted Cache Server على Windows Server 2008 R2 | فرع أكبر، أو أكثر من Subnet، أو أجهزة كثيرة الإطفاء |

ميزة الوضع المستضاف أن الـ Cache متاح دائماً ولو أُطفئ الحاسوب الذي جلب الملف أولاً، ويعبر حدود الـ Subnets، ومن Windows Server 2012 يمكن وضع أكثر من Hosted Cache Server في الفرع، ويُشفَّر الـ Cache عليه افتراضياً. وميزة الوضع الموزع أنه لا يحتاج إلى أي Server في الفرع. ويمكن استخدام الوضعين في المؤسسة نفسها، لكن بوضع واحد لكل فرع؛ وإن فعّلت في الـ GPO الوضع الموزع والاكتشاف عبر SCP معاً، عمل الـ Client بالوضع الموزع حتى يجد Hosted Cache Server في فرعه فينتقل إلى الوضع المستضاف.

**إعداد الـ Clients.** يتم غالباً بالـ Group Policy في المسار Computer Configuration > Policies > Administrative Templates > Network > BranchCache: **Turn on BranchCache**، ثم **Set BranchCache Distributed Cache mode** أو **Set BranchCache Hosted Cache mode**، ويمكن ضبط عتبة الـ Latency التي يبدأ عندها الـ Client استخدام BranchCache للملفات، ونسبة القرص المخصصة للـ Cache (القيمة الافتراضية 5% من القرص). ويجب أيضاً فتح قواعد الـ Firewall الجاهزة: مجموعة **BranchCache - Content Retrieval (Uses HTTP)** ومجموعة **BranchCache - Peer Discovery (Uses WSD)** للوضع الموزع، ومجموعة **BranchCache - Hosted Cache Client (Uses HTTPS)** للوضع المستضاف. ودعم BranchCache على الـ Clients يتوقف على إصدار Windows: إصدارات Enterprise وEducation تدعم BITS وHTTP وSMB، أما إصدار Pro فيدعم BITS فقط، فلا يستفيد من BranchCache للملفات المشتركة؛ فتحقق من الإصدار قبل التصميم.

**إصدارات الـ Hash.** جاء Windows Server 2008 R2 بالإصدار الأول (V1)، وجاء Windows Server 2012 بالإصدار الثاني (V2) الذي يقسم الملف إلى أجزاء متغيرة الحجم فيعيد استخدام الأجزاء المشتركة بين الملفات المتشابهة. وتختار الـ Content Servers والـ Hosted Cache Servers (من 2012) الإصدار بحسب نظام الـ Client الذي يطلب، ويمكن تقييد ذلك بإعداد Hash Version support for BranchCache في الـ Group Policy. وفي الوضع الموزع لا يتشارك Client يستخدم V1 مع Client يستخدم V2 المحتوى نفسه.

**ما الذي حل محله؟** في AZ-802 يأتي حل الفروع من **Azure File Sync** (القسم 5.1.c): الـ File Server في الفرع يحمل Cache محلياً للملفات الأكثر استخداماً، والنسخة الكاملة في Azure Files. ولتحديثات Windows يقوم **Delivery Optimization** بتوزيع المحتوى بين الأجهزة. وما زال BranchCache مدعوماً في Windows Server 2025 ويُستخدم مع WSUS وSCCM وFile Servers التقليدية.

```mermaid
flowchart LR
    subgraph HQ["Head office"]
        FS["File server<br/>FS-BranchCache, hash publication"]
    end
    subgraph BR["Branch office"]
        C1["Client 1"]
        C2["Client 2"]
        HC["Hosted cache server<br/>(hosted mode only)"]
    end
    C1 -- "1. request + permission check, receive hashes" --> FS
    C1 -- "2. data crosses WAN once" --> FS
    C1 -- "3. offer content" --> HC
    C2 -- "4. hashes from file server, data from branch cache" --> HC
```

#### مثال عملي

**السيناريو:** File Server باسم `FS01` في المقر يشارك `\\FS01\Docs`، وفرع فيه Server باسم `BR1-SRV01` نريده Hosted Cache Server، والـ Clients في الفرع تُضبط بالـ Group Policy.

```powershell
# On FS01 (content server)
Install-WindowsFeature -Name FS-BranchCache -IncludeManagementTools
# Hash publication: GPO Computer Configuration > Policies > Administrative Templates >
#   Network > Lanman Server > "Hash Publication for BranchCache" = Enabled (allow for shares with BranchCache enabled)
Set-SmbShare -Name 'Docs' -CachingMode BranchCache -Force

# On BR1-SRV01 (hosted cache server in the branch)
Install-WindowsFeature -Name BranchCache
Enable-BCHostedServer -RegisterSCP
Get-BCStatus | Select-Object BranchCacheIsEnabled, BranchCacheServiceStatus
```

وعلى الـ Clients نطبق GPO مرتبطاً بـ OU الفرع: Turn on BranchCache = Enabled، وEnable Automatic Hosted Cache Discovery by Service Connection Point = Enabled. وللاختبار على Client واحد يمكن استخدام `Enable-BCHostedClient -ServerNames 'BR1-SRV01.corp.example.com'`. ثم نتحقق:

```powershell
Get-BCStatus
netsh branchcache show status all
Get-BCDataCache | Select-Object CurrentActiveCacheSize, MaxCacheSizeAsPercentageOfDiskVolume
```

مخرجات تمثيلية مختصرة على Client:

```text
BranchCacheIsEnabled        : True
BranchCacheServiceStatus    : Running
ClientConfiguration:
    CurrentClientMode       : HostedCacheClient
    HostedCacheServerList   : BR1-SRV01.corp.example.com
```

ولقياس الأثر: إن فتح 30 موظفاً ملفاً بحجم 200 ميجابايت، فبدون BranchCache يعبر الـ WAN نحو 30 × 200 = 6000 ميجابايت، ومع BranchCache يعبره الملف مرة واحدة (200 ميجابايت) إضافة إلى بيانات الـ Hashes الصغيرة لكل طلب، أي توفير يقارب 97% من الحجم المنقول.

#### الأخطاء الشائعة

- تفعيل BranchCache على الـ Clients ونسيان Hash Publication على الـ File Server، أو نسيان تفعيل BranchCache على المشاركة نفسها.
- اختيار الوضع الموزع لفرع فيه عدة Subnets؛ الاكتشاف بـ WS-Discovery لا يعبر الـ Subnet.
- إغلاق قواعد الـ Firewall الخاصة بـ BranchCache على الـ Clients، فلا يجد أحد المحتوى عند جيرانه.
- الظن أن BranchCache يتجاوز الصلاحيات؛ الـ Client الذي لا يملك صلاحية القراءة لا يحصل على الـ Hashes أصلاً.
- توقع تسريع الكتابة؛ BranchCache يسرّع القراءة فقط، والكتابة تذهب إلى الـ Server الأصلي دائماً.
- تعطيل Offline Files على الـ Clients؛ توضح Microsoft أن BranchCache لمشاركات SMB لا يعمل بشكل صحيح إن عُطّلت Offline Files.

#### استكشاف الأعطال

- `Get-BCStatus` و`netsh branchcache show status all` على الـ Client: هل الخدمة تعمل؟ ما الوضع؟ هل قواعد الـ Firewall مفعلة؟ هل يظهر الـ Hosted Cache Server؟
- على الـ File Server: تأكد من تثبيت `FS-BranchCache` ومن وصول GPO الـ Hash Publication بـ `gpresult /r`، ومن أن المشاركة بخاصية CachingMode = BranchCache بـ `Get-SmbShare -Name Docs | Select-Object CachingMode`.
- إن لم يُستخدم الـ Cache للملفات: راجع عتبة الـ Latency في إعداد «Configure BranchCache for network files»، فقد يرى الـ Client أن الـ Link سريع بما يكفي فلا يستخدم الـ Cache.
- سجل الأحداث في Applications and Services Logs > Microsoft > Windows > BranchCache، وعدادات الأداء الخاصة بـ BranchCache في Performance Monitor لمعرفة البايتات المخدومة من الـ Cache مقابل الـ Server.
- لإعادة الاختبار من الصفر: `Clear-BCCache` على الـ Client.

#### نقاط مهمة للامتحان

هذه النقاط للمقابلات ولأي امتحان قادم في خدمات الملفات:

- وضعان: **Distributed** (الـ Clients، Subnet واحد، WS-Discovery UDP 3702 ونقل HTTP 80) و**Hosted** (Server في الفرع يخدم كل الـ Subnets، يُكتشف بالـ GPO أو بـ SCP، ولا يحتاج شهادة من Windows Server 2012).
- الـ File Server يحتاج **FS-BranchCache** و**Hash Publication** والمشاركة بـ **CachingMode BranchCache**.
- الـ Client يأخذ **الـ Hashes من الـ Server الأصلي** بعد التحقق من الصلاحيات، ثم **البيانات من الفرع**.
- إعداد الـ Clients من GPO في **Network > BranchCache**، والـ Cache الافتراضي **5%** من القرص.
- BranchCache يسرّع **القراءة فقط**، وبديله في AZ-802 هو **Azure File Sync** للفروع.

#### أسئلة مراجعة

1. فرع صغير بعشرة حواسيب على Subnet واحد ولا يوجد فيه أي Server. أي وضع تختار، وما الذي يجب فتحه على الـ Clients؟
   <details><summary>الإجابة</summary>Distributed cache mode، لأنه لا يحتاج إلى Server في الفرع ويناسب Subnet واحداً. يجب تفعيل قواعد الـ Firewall الجاهزة لاكتشاف الـ Peers عبر WS-Discovery (UDP 3702) ولاسترجاع المحتوى عبر HTTP (TCP 80)، وتفعيل BranchCache بالوضع الموزع بالـ Group Policy.</details>
2. موظف في الفرع لا يملك صلاحية قراءة ملف موجود في الـ Cache لدى زميله. هل يستطيع قراءته من الـ Cache؟
   <details><summary>الإجابة</summary>لا. الـ Client يجب أن يطلب أولاً بيانات تعريف المحتوى من الـ Content Server، وهذا يتحقق من صلاحياته؛ ولأنه لا يملك صلاحية القراءة لن يحصل على الـ Hashes، فلا يستطيع تحديد الأجزاء أو طلبها من الـ Cache.</details>
3. فرع فيه ثلاثة Subnets، ويطفئ الموظفون حواسيبهم في نهاية اليوم. لماذا لا يحقق الوضع الموزع توفيراً جيداً، وما البديل؟
   <details><summary>الإجابة</summary>الاكتشاف في الوضع الموزع لا يعبر الـ Subnet، فكل Subnet يبني Cache منفصلاً، والـ Cache يختفي حين يُطفأ الحاسوب الذي يحمله. البديل Hosted cache mode بـ Server دائم التشغيل في الفرع، يكتشفه الـ Clients عبر GPO أو SCP ويخدم كل الـ Subnets.</details>
4. فعّلت BranchCache على الـ Clients وعلى الـ File Server، لكن `Get-BCStatus` لا يُظهر أي محتوى مخزن بعد فتح الملفات. اذكر ثلاثة أسباب محتملة.
   <details><summary>الإجابة</summary>(1) المشاركة نفسها غير مفعل عليها BranchCache (CachingMode). (2) GPO الخاص بـ Hash Publication لم يُطبق على الـ File Server. (3) الـ Latency إلى الـ Server أقل من عتبة الـ Latency المضبوطة، فلا يستخدم الـ Client الـ Cache للملفات. ومن الأسباب الأخرى قواعد الـ Firewall المغلقة أو إصدار Windows لا يدعم BranchCache.</details>
5. إدارة تريد تسريع الوصول إلى الملفات في عشرين فرعاً مع نقل البيانات الأصلية إلى السحابة. لماذا يكون Azure File Sync أنسب من BranchCache هنا؟
   <details><summary>الإجابة</summary>لأن BranchCache يسرّع قراءة محتوى يبقى على File Server في المقر، ولا ينقل البيانات إلى السحابة ولا يسرّع الكتابة. أما Azure File Sync فيجعل Azure Files النسخة المرجعية، ويضع في كل فرع Server يحمل Cache للملفات النشطة مع Cloud tiering، فيقرأ ويكتب محلياً وتتزامن التغييرات، وتُدار الـ Backups من السحابة.</details>

#### اللابات وبنك الأسئلة

- لا يوجد في المستودع Lab مخصص لـ BranchCache؛ أقرب Lab هو [Lab 04-02-02: DFS متعدد المواقع بنموذج Hub-and-Spoke ونسخ للقراءة فقط](../../../windows-server/04-infrastructure-services/02-dfs-namespaces-and-replication/labs/win-lab-04-02-02-multisite-dfs-hub-spoke-readonly/README.md) — المستوى المتوسط، ويعالج المشكلة نفسها (الملفات في الفروع) بأسلوب الـ Replication.
- الوحدة النظرية الأقرب: [وحدة 04-01: التخزين وصلاحيات الملفات](../../../windows-server/04-infrastructure-services/01-file-storage-and-permissions/README.md) (خيار Offline files caching = BranchCache للمشاركات).
- أقسام مرتبطة في المنهج الحالي: [5.1.c إعداد Azure File Sync](05-storage-and-files.md#topic-5.1.c) و[5.2.c DFS](05-storage-and-files.md#topic-5.2.c) و[5.2.e إعدادات SMB](05-storage-and-files.md#topic-5.2.e).
- لا يوجد بنك أسئلة مخصص لهذا الموضوع لأنه خارج المنهج الحالي.

<a id="legacy-windows-containers"></a>
### L1.5 — الـ Containers على Windows Server وNano Server (Windows Server containers, isolation modes and Nano Server)

#### الشرح

> **من المنهج السابق:** كان محور «إنشاء الـ Containers وإدارتها» كاملاً في امتحان AZ-800 (من 3.2.a إلى 3.2.g: تجهيز الـ Container Host، وWSL للـ Linux containers، وبناء الـ Images وإدارتها، وشبكات الـ Containers، وAKS على Windows Server)، وكان امتحان 70-740 يطلب تثبيت Nano Server والـ Windows containers وإدارتهما. لا يتضمن AZ-802 الـ Containers.

**ما الـ Container، ولماذا جاء؟** الـ VM تحمل نظام تشغيل كاملاً بنواته، فتحتاج إلى دقائق للإقلاع وعدة جيجابايتات. أما الـ **Container** فيشارك نواة الـ Host ويحمل فقط ملفات التطبيق ومكتباته وطبقة رقيقة من النظام، فيبدأ في ثوانٍ، ويتحرك بين البيئات كما هو: «يعمل على جهازي» صار «يعمل في كل مكان». جاءت الـ Windows containers مع **Windows Server 2016** بالشراكة مع Docker، بعد أن كانت الفكرة مقصورة على Linux.

**نمطا العزل (Isolation modes):**

| النمط | النواة | العزل | شرط التوافق | متى تستخدمه |
|---|---|---|---|---|
| **Process isolation** | يشارك نواة الـ Host | بالـ Job objects والـ Server silos وحدود الموارد (فكرة مماثلة للـ Namespaces في Linux) | يجب أن يطابق رقم البناء (Build number) للـ Image رقم بناء الـ Host، مع استثناءات محددة توثقها Microsoft (مثل صور ltsc2022 على Host بـ Windows Server 2025) | تطبيقات موثوقة، أعلى كثافة، الافتراضي على Windows Server |
| **Hyper-V isolation** | كل Container داخل VM خفيفة جداً بنواة خاصة | عزل على مستوى الـ Hypervisor | يسمح بتشغيل Image أقدم على Host أحدث | تطبيقات متعددة المستأجرين أو غير موثوقة، أو اختلاف الإصدارات |

ويحتاج Hyper-V isolation إلى دور Hyper-V على الـ Host (أو افتراضية متداخلة إن كان الـ Host نفسه VM)، وهنا تظهر علاقة الموضوع بالقسم 3.1.c.

**الـ Base images.** كل Windows container يبدأ من صورة أساسية تنشرها Microsoft في مستودع `mcr.microsoft.com`:

- **Server Core** (`mcr.microsoft.com/windows/servercore`): الأكثر استخداماً، فيها PowerShell و.NET Framework، وتناسب تطبيقات IIS وASP.NET التقليدية.
- **Nano Server** (`mcr.microsoft.com/windows/nanoserver`): صغيرة جداً، بلا Windows PowerShell افتراضياً، وتناسب تطبيقات .NET الحديثة.
- **Windows Server** (`mcr.microsoft.com/windows/server`) و**Windows** (`mcr.microsoft.com/windows`): أكبر، لتطبيقات تحتاج APIs أكثر من Windows.

وتحمل الصور Tags مثل `ltsc2019` و`ltsc2022` و`ltsc2025` تدل على إصدار Windows Server الذي بُنيت منه. والقاعدة الذهبية في Process isolation: **رقم بناء الـ Image يجب أن يطابق رقم بناء الـ Host**، وإلا رفض النظام التشغيل بخطأ عدم توافق نظام التشغيل (0xc0370101) وعليك استخدام Hyper-V isolation. أما رقم المراجعة (Revision، أي مستوى التحديثات) فلا يلزم تطابقه منذ Windows Server 2019 (الإصدار 1809). وللقاعدة استثناءات حديثة في جدول التوافق الرسمي: فالـ Host بـ Windows Server 2025 يشغّل صور Windows Server 2022 بعزل العمليات أيضاً، بينما لا يشغّل صور 2019 أو 2016 إلا بعزل Hyper-V. ولا يمكن في أي نمط تشغيل Image أحدث من الـ Host.

**قصة Nano Server.** ظهر في Windows Server 2016 خياراً ثالثاً للتثبيت بجانب Server Core وDesktop Experience: نظام بلا GUI ولا تسجيل دخول محلي ولا دعم للتطبيقات 32 بت، تُبنى صورته مسبقاً بأداة **Nano Server Image Generator** (الأمر `New-NanoServerImage`) مع الـ Packages المطلوبة فقط (مثل Hyper-V أو IIS أو DNS)، ويُدار عن بعد بالكامل، ولا يملك محلياً إلا **Nano Server Recovery Console** لضبط الشبكة والـ Firewall. ثم قررت Microsoft مع إصدار 1709 من القناة نصف السنوية (أكتوبر 2017) إيقاف دعمه كنظام Host، وأبقته **صورة أساسية للـ Containers** فقط، وهي الصورة التي تراها اليوم في `mcr.microsoft.com/windows/nanoserver`؛ وتذكر قائمة الميزات المزالة في Windows Server 2019 أن خيار تثبيت Nano Server لم يعد متاحاً. أما فكرة «تقليل سطح الهجوم» فبقيت مع Server Core، وهو خيار التثبيت الافتراضي منذ Windows Server 2012.

**الـ Container runtime.** يحتاج الـ Host إلى ميزة **Containers** في Windows، ثم إلى Runtime. كان Docker EE هو الخيار المدعوم مع Windows Server، ثم انتقل إلى Mirantis باسم **Mirantis Container Runtime**، ويمكن استخدام **Docker CE** أو **containerd** (وهو ما تعتمد عليه Kubernetes)، والطريقة الموصى بها للتثبيت تتغير مع الوقت، فارجع إلى وثائق Microsoft الحالية.

**الشبكات.** يوفر Windows للـ Containers عدة Network drivers عبر Host Networking Service (HNS): **nat** (الافتراضي: Subnet داخلية خلف NAT على الـ Host، مع Port mapping)، و**transparent** (الـ Container يظهر مباشرة على شبكة الـ Host كأنه جهاز مستقل)، و**l2bridge** و**l2tunnel** (لسيناريوهات الـ SDN والـ Clusters)، و**overlay** (بين عدة Hosts في Swarm أو Kubernetes).

**الهوية.** الـ Container لا ينضم إلى الـ Domain، لكن يمكن تشغيل التطبيق داخله بهوية **gMSA** عبر ملف Credential Spec، فيستطيع المصادقة بـ Kerberos على موارد الـ Domain (القسم 1.3.c يشرح الـ gMSA نفسها).

**الـ Linux containers وKubernetes.** كان AZ-800 يتضمن أيضاً تشغيل Linux containers على Windows Server عبر **Windows Subsystem for Linux (WSL)**، و**AKS على Windows Server** لتشغيل Kubernetes محلياً. واليوم تُشغَّل الـ Containers في الإنتاج غالباً على **Azure Kubernetes Service** أو **Azure Container Instances** أو **Azure App Service**، ويبقى Windows Server Host لتطبيقات تقليدية تحتاج إلى .NET Framework.

```mermaid
flowchart TB
    subgraph H["Windows Server 2022 container host"]
        K["Host kernel (build 20348)"]
        P1["Process-isolated container<br/>servercore:ltsc2022"] --> K
        subgraph UVM["Utility VM (Hyper-V isolation)"]
            K2["Own kernel"]
            P2["Container<br/>servercore:ltsc2019"] --> K2
        end
        NAT["HNS nat network<br/>172.x internal, port mapping 8080 to 80"]
    end
    P1 --- NAT
```

#### مثال عملي

**السيناريو:** نريد تشغيل موقع IIS بسيط داخل Container على Server باسم `CH01` يعمل بـ Windows Server 2022، ثم تشغيل نسخة بعزل Hyper-V.

```powershell
# Prepare the container host (Hyper-V is needed only for Hyper-V isolation)
Install-WindowsFeature -Name Containers, Hyper-V -IncludeManagementTools -Restart
# Install a container runtime (Docker CE, Mirantis Container Runtime or containerd)
# following the current Microsoft documentation, then:
docker version
```

ملف `Dockerfile` في المجلد `C:\build\site` (يبني Image جديدة فوق صورة IIS الرسمية ويضيف صفحة الموقع):

```dockerfile
FROM mcr.microsoft.com/windows/servercore/iis:windowsservercore-ltsc2022
COPY index.html C:/inetpub/wwwroot/index.html
EXPOSE 80
```

```powershell
cd C:\build\site
docker build -t corp/site:1.0 .
docker run -d --name web1 -p 8080:80 corp/site:1.0                     # process isolation (default on Windows Server)
docker run -d --name web2 -p 8081:80 --isolation=hyperv corp/site:1.0 # Hyper-V isolation
docker ps --format "table {{.Names}}\t{{.Image}}\t{{.Ports}}"
docker inspect web2 --format "{{.HostConfig.Isolation}}"
docker network ls
```

مخرجات تمثيلية:

```text
NAMES   IMAGE           PORTS
web2    corp/site:1.0   0.0.0.0:8081->80/tcp
web1    corp/site:1.0   0.0.0.0:8080->80/tcp

hyperv

NETWORK ID     NAME   DRIVER   SCOPE
4d1c0a7e2b11   nat    nat      local
9a6f13c0de42   none   null     local
```

ثم يُختبر الموقع من جهاز آخر بالعنوان `http://CH01:8080`. ولو حاولنا تشغيل Image مبنية على `ltsc2019` بعزل العمليات على هذا الـ Host لفشل التشغيل بسبب عدم تطابق الإصدار، بينما ينجح بالخيار `--isolation=hyperv`.

#### الأخطاء الشائعة

- سحب Image بإصدار لا يطابق الـ Host ثم تشغيلها بعزل العمليات.
- الظن أن الـ Container «VM صغيرة»: في Process isolation يشارك نواة الـ Host، فثغرة في النواة تمس الجميع.
- حفظ بيانات التطبيق داخل طبقة الـ Container القابلة للكتابة؛ تُفقد عند حذفه، والصحيح استخدام Volumes أو تخزين خارجي.
- نسيان Port mapping مع شبكة nat، ثم الاستغراب من عدم الوصول من الخارج.
- محاولة ضم الـ Container إلى الـ Domain؛ الطريقة الصحيحة gMSA مع Credential Spec.
- التخطيط لـ Nano Server كنظام Host في مشروع جديد؛ لم يعد مدعوماً لهذا الدور.

#### استكشاف الأعطال

- **خطأ عدم توافق نظام التشغيل عند `docker run`** (رسالة «The operating system of the container does not match the operating system of the host» بالرمز 0xc0370101): قارن رقم بناء الـ Host (`[Environment]::OSVersion` أو `winver`) بالـ Tag الخاص بالـ Image وبجدول التوافق الرسمي، واستخدم الـ Tag المطابق أو `--isolation=hyperv` (إن كان الـ Host أحدث من الـ Image).
- **Hyper-V isolation لا يعمل داخل VM:** فعّل الافتراضية المتداخلة على الـ VM من الـ Host الخارجي (القسم 3.1.c).
- **لا وصول إلى الموقع:** `docker port web1` و`docker network inspect nat`، وقواعد الـ Firewall على الـ Host للـ Port المنشور، و`Get-HnsNetwork` إن كانت وحدة PowerShell الخاصة بـ HNS متاحة على الـ Host (توفرها يختلف بحسب الإصدار وأدوات التشخيص المثبتة).
- **الـ Container يتوقف فوراً:** `docker logs web1`؛ الـ Container يعيش ما دامت العملية الرئيسة تعمل، فإن انتهت انتهى.
- **فشل المصادقة بـ gMSA:** تأكد أن الـ Host مسموح له باسترجاع كلمة مرور الـ gMSA، وأن ملف Credential Spec يشير إلى الحساب الصحيح.

#### نقاط مهمة للامتحان

هذه النقاط للمقابلات ولامتحانات الـ Containers وAzure القادمة:

- نمطان: **Process isolation** (نواة مشتركة، يتطلب تطابق رقم بناء الـ Image مع الـ Host إلا في استثناءات موثقة مثل صور 2022 على Host بـ 2025) و**Hyper-V isolation** (نواة خاصة داخل Utility VM، يسمح بتشغيل Image أقدم على Host أحدث).
- الصور الأساسية: **Server Core** و**Nano Server** و**Windows Server** و**Windows**، من `mcr.microsoft.com`، بـ Tags مثل **ltsc2022** و**ltsc2025**.
- تجهيز الـ Host: ميزة **Containers** ثم Runtime، وHyper-V لعزل Hyper-V.
- شبكة **nat** هي الافتراضية، و**transparent** تضع الـ Container على شبكة الـ Host، و**overlay** بين الـ Hosts.
- **Nano Server**: خيار تثبيت في 2016 يُبنى بـ `New-NanoServerImage`، ثم صار **صورة Container فقط** منذ إصدار 1709 (أكتوبر 2017).

#### أسئلة مراجعة

1. شركة تستضيف تطبيقات جهات مختلفة على Container host واحد، وتخشى أن يؤثر تطبيق جهة على تطبيقات غيرها. أي نمط عزل تختار ولماذا؟
   <details><summary>الإجابة</summary>Hyper-V isolation، لأن كل Container يعمل داخل Utility VM بنواة خاصة، فثغرة في نواة Container لا تمس الآخرين ولا الـ Host مباشرة. أما Process isolation فيشارك نواة الـ Host ويناسب التطبيقات الموثوقة من جهة واحدة.</details>
2. Image مبنية على `servercore:ltsc2019` ترفض العمل على Host بـ Windows Server 2022 بعزل العمليات. ما الحلان؟
   <details><summary>الإجابة</summary>إما إعادة بناء الـ Image على صورة `ltsc2022` المطابقة للـ Host، وإما تشغيلها بالخيار `--isolation=hyperv`، لأن عزل Hyper-V يوفر نواة خاصة متوافقة مع الـ Image فلا يشترط التطابق.</details>
3. فريق تطوير يريد أصغر صورة ممكنة لتطبيق .NET حديث لا يحتاج PowerShell داخل الـ Container. أي صورة أساسية تناسبه؟
   <details><summary>الإجابة</summary>Nano Server، لأنها الأصغر حجماً وأسرع تنزيلاً وأقل سطحاً للهجوم، وتناسب تطبيقات .NET الحديثة. لا تناسب تطبيقات .NET Framework التقليدية أو التي تحتاج Windows PowerShell، فلهذه تُستخدم Server Core.</details>
4. لماذا لا يمكن تثبيت Nano Server اليوم كـ Hyper-V host كما كان في 2016؟
   <details><summary>الإجابة</summary>لأن Microsoft أوقفت دعم Nano Server كنظام Host منذ إصدار 1709 من القناة نصف السنوية (أكتوبر 2017)، وأبقته صورة أساسية للـ Containers فقط، فخيار تثبيته غير متاح منذ Windows Server 2019. والبديل لتقليل سطح الهجوم هو Server Core.</details>
5. تطبيق داخل Windows container يحتاج إلى الوصول إلى SQL Server بمصادقة Windows. كيف تمنحه هوية في الـ Domain؟
   <details><summary>الإجابة</summary>لا يُضم الـ Container إلى الـ Domain. يُنشأ gMSA ويُسمح لحساب الـ Container host باسترجاع كلمة مروره، ثم يُنشأ ملف Credential Spec يشير إلى الـ gMSA ويُمرر عند تشغيل الـ Container، فيعمل التطبيق بهوية الـ gMSA ويصادق بـ Kerberos على SQL Server.</details>

#### اللابات وبنك الأسئلة

- لا يوجد في المستودع Lab للـ Containers؛ أقرب Lab هو [Lab 01-01: نشر Server Core وإدارته](../../../windows-server/01-fundamentals/01-installation-and-deployment/labs/win-lab-01-01-server-core-deployment/README.md) — المستوى الأساسي، لأنه يعالج خيارات التثبيت التي كان Nano Server أحدها.
- الوحدة النظرية: [وحدة 01-01: التثبيت والنشر](../../../windows-server/01-fundamentals/01-installation-and-deployment/README.md) (قسم Nano Server وفروق الإصدارات).
- أقسام مرتبطة في المنهج الحالي: [3.1.c الافتراضية المتداخلة](03-virtual-machines.md#topic-3.1.c) و[1.3.c حسابات الخدمات وgMSA](01-ad-ds.md#topic-1.3.c) و[3.1.m Hyper-V Virtual Switch](03-virtual-machines.md#topic-3.1.m).
- لا يوجد بنك أسئلة مخصص لهذا الموضوع لأنه خارج المنهج الحالي.

<a id="legacy-shielded-vms"></a>
### L1.6 — الـ Guarded fabric والـ Shielded VMs (Guarded fabric, Host Guardian Service and shielded virtual machines)

#### الشرح

> **من المنهج السابق:** كان «إعداد الـ Guarded fabric والـ Shielded VMs» و«نقل الـ VMs الآمنة بين Hyper-V hosts» هدفين في امتحان AZ-800 (3.1.o و3.1.p)، وكانت الميزة قبل ذلك ضمن موضوعات أمان Windows Server 2016 في مناهج MCSA/MCSE السابقة. لا يتضمن AZ-802 هذين الهدفين، وإن بقيت فيه الحماية على مستوى الـ Hypervisor عبر Credential Guard وأمان الـ VMs العام.

**المشكلة.** في Hyper-V التقليدي يملك مسؤول الـ Host كل شيء: يستطيع نسخ ملف VHDX لـ VM فيها Domain Controller، وفتحه على جهاز آخر، واستخراج قاعدة `NTDS.dit` بما فيها من Hashes. ويستطيع أيضاً فتح Console الـ VM، أو أخذ Memory dump منها. في مركز بيانات تستضيفه جهة أخرى، أو في مؤسسة كبيرة يفصل فيها فريق الـ Fabric عن فريق الأعمال، هذا غير مقبول. جاء Windows Server 2016 بحل اسمه **الـ Guarded fabric**: بيئة Hyper-V لا تُشغَّل فيها الـ VM الحساسة إلا على Host ثبت أنه سليم، وتبقى الـ VM مشفرة حتى عن مسؤول الـ Fabric نفسه.

**حالة الميزة اليوم.** تُدرج Microsoft الـ Guarded Fabric والـ Shielded VMs ضمن الميزات التي توقف تطويرها (No longer developed) منذ Windows Server 2022: ما زالت مدعومة في الإصدارات الحالية حتى Windows Server 2025، لكن لا تُضاف إليها ميزات جديدة. وتذكر قائمة الميزات المزالة لـ Windows Server 2028 (وهو في مرحلة Preview عند كتابة هذا القسم) أن الـ Shielded VMs تُزال منه، وأن البديل المقترح هو **Trusted VMs** المبنية على Trusted Launch للـ VMs من الجيل الثاني. لذلك اقرأ هذا القسم لفهم البيئات القائمة لا للتخطيط لنشر جديد طويل الأمد.

**المكونات:**

- **Host Guardian Service (HGS):** دور Server (يُنشر عادة في Cluster من ثلاثة Servers) يحمل خدمتين: **Attestation Service** التي تتحقق من أن الـ Hyper-V host سليم ومصرح له، و**Key Protection Service (KPS)** التي تسلّم المفاتيح اللازمة لتشغيل الـ VM المحمية للـ Hosts التي اجتازت التحقق فقط. ويُنصح بأن يكون للـ HGS Forest مستقلة خاصة به، وهو ما يفعله `Install-HgsServer` افتراضياً، حتى لا يستطيع مسؤول الـ Forest الإنتاجية التحكم فيه.
- **Guarded hosts:** الـ Hyper-V hosts التي تُثبت عليها ميزة **Host Guardian Hyper-V Support** (اسمها في PowerShell `HostGuardian`) وتُضبط لتسأل HGS. وهذه الميزة متاحة في إصدار **Datacenter** فقط، فالـ Guarded host يجب أن يكون Datacenter.
- **Shielded VMs:** VMs من الجيل الثاني (Generation 2)، فيها **Virtual TPM** يحمل مفاتيح **BitLocker** التي تشفر قرص نظامها (وتدعم Microsoft أيضاً Shielded VMs بـ Linux من Template disk خاص). ويُفرض فيها Secure Boot والـ vTPM وتشفير حالة الـ VM وحركة الترحيل الحي، وتُحجب عنها مكونات تكامل مثل PowerShell Direct وData Exchange، وتُعطَّل الـ COM ports ولا يمكن ربط Debugger تقليدي بعمليتها. أما اتصال Console الـ VM فكان معطلاً على الـ Hosts الأقدم من Windows Server 1803، ويذكر جدول Microsoft أنه متاح على الأحدث منها؛ فلا تعتمد عليه لإدارة يومية، فالطريق الطبيعي إلى الـ VM هو الشبكة (RDP أو WinRM) كأي مستخدم بعيد.

**أنماط التحقق (Attestation modes):**

| النمط | على أي أساس يثق HGS بالـ Host | الإصدار | الملاحظات |
|---|---|---|---|
| **TPM-trusted attestation** | هوية الـ TPM 2.0 للجهاز، وقياسات الإقلاع (TCG log) المطابقة لخط أساس، وCode Integrity policy | منذ 2016 | الأقوى؛ يتطلب TPM 2.0 وUEFI 2.3.1 مع Secure Boot، وIOMMU وSLAT |
| **Host key attestation** | امتلاك مفتاح خاص يطابق مفتاحاً عاماً مسجلاً في HGS (يولده الـ Host أو يُستخدم Certificate موجود) | منذ 2019 | أبسط، يعمل على أي Hardware يشغّل Hyper-V، ولا يتحقق من سلامة الإقلاع؛ يتطلب HGS بـ Windows Server 2019 أو أحدث |
| **Admin-trusted attestation** | عضوية حساب الـ Host في مجموعة أمان في AD (يُرسل تذكرة Kerberos) | 2016 | مهمل (Deprecated) منذ 2019، وحل محله Host key attestation |

**مسار التشغيل.** حين يُطلب تشغيل Shielded VM، يرسل الـ Host إلى Attestation Service ما يثبت هويته (وقياساته في نمط TPM)، فيحصل على **شهادة صحة (Health certificate)**. وفي نمط TPM يجري التحقق عند إقلاع الـ Host ثم كل 8 ساعات، وعند تشغيل VM إن لم تكن لدى الـ Host شهادة صالحة. ثم يقدم هذه الشهادة مع **Key protector** الخاص بالـ VM إلى KPS، فتفك KPS المفتاح وتعيده مشفراً للـ Host، فيُفتح الـ vTPM ثم يفتح BitLocker داخل الـ VM القرص. إن لم يجتز الـ Host التحقق، لا تعمل الـ VM عليه أبداً.

**إنشاء الـ Shielded VM.** يجهز مالك الـ VM (لا مسؤول الـ Fabric) **ملف بيانات الحماية (Shielding data file, PDK)** يحمل الأسرار مثل كلمة مرور المسؤول وملف الإجابة، ويحدد **الـ Guardians** المسموح لها بتشغيل الـ VM. ويُعد مسؤول الـ Fabric **Template disk** موقّعاً بأداة **Template Disk Wizard** أو الأمر `Protect-TemplateDisk`، حتى يُعرف أن القرص لم يُعبث به. وهناك أيضاً Policy أخف هي **Encryption supported**، تشفر الـ VM وتسمح بـ vTPM دون تعطيل أدوات المسؤول؛ مفيدة حين تريد حماية البيانات الساكنة لا حماية الـ VM من مسؤول الـ Fabric.

**النقل بين الـ Hosts.** يمكن ترحيل Shielded VM ترحيلاً حياً أو نقلها، بشرط أن يكون الـ Host الهدف **Guarded host** اجتاز التحقق لدى HGS نفسه (أو HGS مصرح له في Key protector الـ VM). ويُشفَّر مسار الترحيل. ولهذا كان AZ-800 يسأل عن «نقل الـ VMs الآمنة»: إن فشل الـ Host الهدف في التحقق فشل الترحيل وبقيت الـ VM على مصدرها.

```mermaid
sequenceDiagram
    participant H as Guarded Hyper-V host
    participant A as HGS Attestation service
    participant K as HGS Key Protection service
    participant V as Shielded VM (vTPM + BitLocker)
    H->>A: Prove identity (TPM measurements or host key)
    A-->>H: Health certificate
    H->>K: Health certificate + VM key protector
    K-->>H: Wrapped key for this host only
    H->>V: Unlock vTPM, VM boots, BitLocker unlocks disk
```

#### مثال عملي

**السيناريو:** نبني HGS في Forest مستقلة اسمها `hgs.example.com`، بنمط Host key attestation، ثم نسجل Host اسمه `HV01` ونتحقق من أنه صار محروساً. الأوامر من وحدتي HgsServer وHgsClient؛ والشهادات والأسماء للمثال فقط. ويحتاج `Initialize-HgsServer` إلى Certificate للتوقيع وآخر للتشفير، إما ملفات PFX تُمرر مع كلمة مرورها، وإما Certificates مثبتة في مخزن الجهاز تُذكر ببصمتها (Thumbprint)، وفي الحالة الثانية يجب منح حساب الـ gMSA الخاص بـ HGS صلاحية Read على مفتاحها الخاص كما ينبه الأمر.

```powershell
# On the first HGS node (workgroup server before this step)
Install-WindowsFeature -Name HostGuardianServiceRole -IncludeManagementTools -Restart
$dsrm = Read-Host -AsSecureString 'DSRM password for the HGS forest'
Install-HgsServer -HgsDomainName 'hgs.example.com' -SafeModeAdministratorPassword $dsrm -Restart

# After restart: initialize HGS with host key attestation (signing/encryption certificates already in the store)
Initialize-HgsServer -HgsServiceName 'hgs' -TrustHostKey `
    -SigningCertificateThumbprint '<signing-cert-thumbprint>' `
    -EncryptionCertificateThumbprint '<encryption-cert-thumbprint>'

# On HV01 (Hyper-V host, Datacenter edition)
Install-WindowsFeature -Name Hyper-V, HostGuardian -IncludeManagementTools -Restart
Set-HgsClientHostKey
Get-HgsClientHostKey -Path 'C:\temp\HV01-hostkey.cer'

# Back on HGS: authorize the host key
Add-HgsAttestationHostKey -Name 'HV01' -Path 'C:\temp\HV01-hostkey.cer'

# On HV01: point the host at HGS and verify
Set-HgsClientConfiguration -AttestationServerUrl 'http://hgs.hgs.example.com/Attestation' `
    -KeyProtectionServerUrl 'http://hgs.hgs.example.com/KeyProtection'
Get-HgsClientConfiguration
```

مخرجات تمثيلية:

```text
IsHostGuarded                  : True
Mode                           : HostGuardianService
KeyProtectionServerUrl         : http://hgs.hgs.example.com/KeyProtection
AttestationServerUrl           : http://hgs.hgs.example.com/Attestation
AttestationOperationStatus     : Passed
AttestationStatus              : Passed
AttestationSubstatus           : NoInformation
```

بعد أن صار `HV01` محروساً، ينشئ مالك الـ VM ملف بيانات الحماية بأداة Shielding Data File Wizard، ويُنشئ مسؤول الـ Fabric الـ VM من Template disk موقّع، ثم يُتحقق من حالتها بـ `Get-VMSecurity -VMName 'DC-TENANT01'` فتظهر الحماية مفعلة.

#### الأخطاء الشائعة

- وضع HGS في الـ Forest الإنتاجية نفسها، فيستطيع مسؤول تلك الـ Forest التحكم في من يثق به HGS، وهذا يهدم الفكرة.
- نشر HGS على Server واحد؛ إن تعطل لم تعد أي Shielded VM تُقلع. يُنشر في Cluster.
- استخدام VMs من الجيل الأول، أو Host بإصدار Standard، فلا تُدعم الحماية.
- الخلط بين **Shielded** و**Encryption supported**: الثانية لا تحمي الـ VM من مسؤول الـ Fabric، فالـ Console وPowerShell Direct متاحان له.
- التخطيط لنشر جديد طويل الأمد على Shielded VMs دون مراعاة أنها متوقفة التطوير ومُعلن إزالتها في الإصدار التالي.
- نسيان أن الترحيل يحتاج Host هدفاً اجتاز التحقق، ثم تفسير فشل الترحيل بأنه عطل في الشبكة.

#### استكشاف الأعطال

- `Get-HgsClientConfiguration` على الـ Host: `AttestationStatus` و`AttestationSubstatus` تخبرك بسبب الفشل (مثل مفتاح غير مسجل أو Code Integrity policy غير مطابقة في نمط TPM).
- `Get-HgsTrace -RunDiagnostics -Detailed` أداة التشخيص الشاملة: تفحص إعداد الـ Host والـ HGS والشهادات والاتصال وتقترح الإصلاح.
- إن فشلت الـ VM في الإقلاع على Host محروس فأعد التحقق: هل تغيرت قياسات الإقلاع بعد تحديث الـ Firmware في نمط TPM؟ يجب تحديث خط الأساس في HGS.
- تحقق من أن الـ Host يحل اسم HGS ويصل إليه على الـ Port 80 (أو 443 إن فُعّل HTTPS) لعنواني Attestation وKeyProtection، ومن ضبط الوقت على الـ Hosts والـ HGS.
- راجع سجلات الأحداث الخاصة بـ HGS على الـ Servers، وسجلات Hyper-V على الـ Host عند فشل الترحيل.

#### نقاط مهمة للامتحان

هذه النقاط للمقابلات ولأي امتحان قادم في أمان مراكز البيانات:

- HGS = **Attestation Service** + **Key Protection Service**، يُفضل في **Forest مستقلة** وفي **Cluster**.
- أنماط التحقق: **TPM-trusted** (الأقوى، TPM 2.0 وUEFI وSecure Boot)، و**Host key** (من 2019)، و**Admin-trusted** (مهمل منذ 2019).
- الميزة كلها **متوقفة التطوير منذ Windows Server 2022** ومدعومة في الإصدارات الحالية، ومُعلن إزالة الـ Shielded VMs من Windows Server 2028 لصالح Trusted VMs.
- الـ Shielded VM: **Generation 2** مع **vTPM** و**BitLocker** وSecure Boot مفروض، وPowerShell Direct والـ Debugger والـ COM ports محجوبة، والـ Host بإصدار **Datacenter**.
- **Shielding data file (PDK)** يجهزه مالك الـ VM، و**Template disk** موقّع يجهزه مسؤول الـ Fabric.
- الترحيل مسموح فقط إلى **Guarded host** اجتاز التحقق؛ و**Encryption supported** أخف من **Shielded**.

#### أسئلة مراجعة

1. مسؤول Hyper-V في مزود استضافة نسخ ملف VHDX لـ Shielded VM إلى حاسوبه الشخصي. هل يستطيع قراءة البيانات؟ لماذا؟
   <details><summary>الإجابة</summary>لا. القرص مشفر بـ BitLocker داخل الـ VM، والمفتاح محفوظ في vTPM لا يُفتح إلا بمفتاح تسلمه Key Protection Service لـ Host اجتاز التحقق لدى HGS. حاسوبه الشخصي ليس Guarded host مسجلاً، فلا يحصل على المفتاح ويبقى القرص مشفراً.</details>
2. لماذا يُنصح بأن يكون لـ HGS Forest خاصة به؟
   <details><summary>الإجابة</summary>لأن HGS هو من يقرر أي الـ Hosts موثوقة. لو كان في الـ Forest الإنتاجية لاستطاع مسؤول تلك الـ Forest (أو مهاجم يسيطر عليها) تعديل HGS أو عضوية مجموعاته فيصرح لـ Host غير موثوق. فصله في Forest مستقلة بمسؤولين مختلفين يحقق فصل الصلاحيات الذي بُنيت عليه الفكرة.</details>
3. مؤسسة لا تملك Hosts فيها TPM 2.0 وتريد البدء بالـ Shielded VMs على Windows Server 2019. أي نمط تحقق تختار، وما الذي تخسره؟
   <details><summary>الإجابة</summary>Host key attestation، لأنه لا يحتاج TPM: يولد كل Host زوج مفاتيح ويُسجل مفتاحه العام في HGS. تخسر التحقق من سلامة الإقلاع والـ Code Integrity policy، فالـ Host المسجل يُعد موثوقاً حتى لو عُبث ببرمجياته، بينما يرفض نمط TPM أي Host تغيرت قياساته.</details>
4. فشل الترحيل الحي لـ Shielded VM من `HV01` إلى `HV02`. ما أول ما تفحصه؟
   <details><summary>الإجابة</summary>حالة الحراسة على `HV02`: `Get-HgsClientConfiguration` يجب أن يُظهر IsHostGuarded = True وAttestationStatus = Passed مع HGS نفسه المصرح له في Key protector الـ VM. إن لم يكن `HV02` محروساً أو فشل تحققه، فلن يُسمح له بتشغيل الـ VM فيفشل الترحيل.</details>
5. ما الفرق العملي بين سياستي Shielded وEncryption supported؟
   <details><summary>الإجابة</summary>كلتاهما تشفر الـ VM وتمنحها vTPM وتتطلب Guarded host. لكن Shielded تفرض هذه الحمايات فلا يستطيع مسؤول الـ Fabric تعطيلها، وتحجب الأدوات التي تكشف الـ VM مثل PowerShell Direct وData Exchange والـ COM ports وربط الـ Debugger، فتحمي الـ VM من مسؤول الـ Fabric. أما Encryption supported فحماياتها قابلة للضبط من مسؤول الـ Fabric، وتحمي البيانات الساكنة وأثناء الترحيل مع إبقاء أدوات الإدارة مثل Console الـ VM وPowerShell Direct متاحة، وتناسب بيئة يثق فيها المالك بمسؤولي الـ Fabric.</details>

#### اللابات وبنك الأسئلة

- لا يوجد في المستودع Lab للـ Guarded fabric؛ أقرب Lab هو [Lab 04-04-02: أساسيات إدارة الـ VMs في Hyper-V](../../../windows-server/04-infrastructure-services/04-hyper-v/labs/win-lab-04-04-02-hyperv-vm-management-basics/README.md) — المستوى الأساسي، وفيه الجيل الثاني وإعدادات الأمان للـ VM.
- الوحدة النظرية: [وحدة 04-04: Hyper-V](../../../windows-server/04-infrastructure-services/04-hyper-v/README.md) (قسم الجيل الثاني وvTPM).
- أقسام مرتبطة في المنهج الحالي: [6.1.c Credential Guard](06-security.md#topic-6.1.c) و[5.3.j BitLocker](05-storage-and-files.md#topic-5.3.j) و[3.1.i التوافر العالي للـ VMs](03-virtual-machines.md#topic-3.1.i) و[3.1.b إدارة الـ VMs بـ PowerShell Direct](03-virtual-machines.md#topic-3.1.b).
- لا يوجد بنك أسئلة مخصص لهذا الموضوع لأنه خارج المنهج الحالي.

<a id="legacy-ad-cs"></a>
### L1.7 — خدمات الشهادات في Active Directory (Active Directory Certificate Services: CA hierarchy, templates and revocation)

#### الشرح

> **من المنهج السابق:** كان «تثبيت AD CS وإعداده» و«إدارة الشهادات» (الـ Templates والتسجيل والإبطال وأرشفة المفاتيح) من أهداف امتحان 70-742 لشهادة MCSA: Windows Server 2016. لم تدخل AD CS أياً من امتحانات AZ-800 وAZ-801 وAZ-802، لكن مخطط AZ-802 مليء بما يحتاج إلى شهادات: LDAPS وSMB over QUIC وRDP والـ VPN و802.1X.

**لماذا PKI داخلية؟** الشهادة الرقمية تربط مفتاحاً عاماً بهوية (اسم Server أو مستخدم أو جهاز)، ويوقّعها **مرجع شهادات (Certification Authority — CA)** يثق به الطرف الآخر. المواقع العامة تشتري شهاداتها من CA عامة، لكن المؤسسة تحتاج آلاف الشهادات لأسماء داخلية مثل `dc01.corp.example.com`، ولأجهزة الموظفين في 802.1X، ولتسجيل الدخول بالبطاقات الذكية. **AD CS** هو دور Windows Server الذي يبني هذه البنية (Public Key Infrastructure — PKI) ويدمجها مع AD.

**الخدمات الفرعية (Role services):** **Certification Authority** نفسها، و**Certification Authority Web Enrollment** (صفحة ويب قديمة لطلب الشهادات)، و**Online Responder** (خدمة OCSP للتحقق الفوري من الإبطال)، و**Network Device Enrollment Service (NDES)** (تسجيل أجهزة الشبكة عبر بروتوكول SCEP)، و**Certificate Enrollment Policy Web Service** و**Certificate Enrollment Web Service** (التسجيل عبر HTTPS لأجهزة خارج الـ Domain أو خارج الشبكة).

**أنواع الـ CA:**

| النوع | يحتاج AD | الـ Templates والتسجيل الآلي | الاستخدام النموذجي |
|---|---|---|---|
| **Enterprise Root CA** | نعم | نعم | بيئة صغيرة بمستوى واحد (غير مفضل أمنياً) |
| **Enterprise Subordinate CA** | نعم | نعم | الـ CA المصدرة (Issuing CA) في التصميم ذي المستويين |
| **Standalone Root CA** | لا | لا، والطلبات معلقة افتراضياً حتى يوافق المسؤول | الـ Root غير المتصل (Offline root) |
| **Standalone Subordinate CA** | لا | لا | سيناريوهات خاصة خارج الـ Domain |

**التصميم ذو المستويين (Two-tier hierarchy).** الممارسة الموصى بها: **Root CA مستقلة غير متصلة بالشبكة** معظم الوقت، لا تصدر إلا شهادات الـ CAs المصدرة، وتُشغَّل فقط لتجديدها ولنشر قائمة الإبطال، ثم **Enterprise Subordinate CA** متصلة تصدر الشهادات اليومية. إن اختُرقت الـ CA المصدرة يُبطل الـ Root شهادتها وتُبنى بديلة دون المساس بثقة كل الأجهزة في الـ Root. وقبل تثبيت كل CA يُوضع ملف **`CAPolicy.inf`** في مجلد Windows لضبط طول المفتاح ومدة الصلاحية عند التجديد ومدة CRL، ولمنع تحميل الـ Templates الافتراضية (الإعداد `LoadDefaultTemplates=0`، وأثره على الـ Enterprise CA وحدها لأن الـ Standalone CA لا تستخدم Templates).

**الإبطال: CRL وOCSP.** كل شهادة تحمل امتدادين أساسيين: **CRL Distribution Point (CDP)** يقول أين تجد **قائمة الشهادات المبطلة (CRL)**، و**Authority Information Access (AIA)** يقول أين تجد شهادة الـ CA التي وقّعت. إن لم يستطع الـ Client التحقق من الإبطال، ترفض تطبيقات كثيرة الشهادة. ولهذا تُنشر CRL على عناوين **HTTP** يمكن الوصول إليها من كل مكان تُستخدم فيه الشهادة، وتُضبط **Base CRL** بفترة أطول و**Delta CRL** بفترة أقصر للتغييرات بينهما. وأشهر كارثة في عالم PKI الداخلية: **انتهاء صلاحية CRL الخاصة بالـ Root غير المتصل** لأن أحداً نسي تشغيله وتجديدها، فتفشل سلسلة التحقق لكل الشهادات وقد تتوقف الـ CA المصدرة نفسها عن العمل. أما **OCSP** عبر Online Responder فيجيب عن حالة شهادة واحدة فوراً بدل تنزيل القائمة كاملة.

**الـ Templates (Certificate templates) والتسجيل الآلي.** الـ Template يحدد نوع الشهادة: الغرض (EKU مثل Server Authentication أو Client Authentication)، ومدة الصلاحية، وطول المفتاح، ومن أين يُؤخذ اسم الموضوع (من AD أو من الطلب)، ومن يحق له التسجيل. ولا يُعدَّل الـ Template الافتراضي، بل **يُنسخ (Duplicate)** ثم يُعدَّل، ويُنشر على الـ CA. و**التسجيل الآلي (Autoenrollment)** يتطلب صلاحيات **Read** و**Enroll** و**Autoenroll** على الـ Template، وتفعيل الإعداد في الـ Group Policy، فتحصل الأجهزة والمستخدمون على شهاداتهم وتجددها دون تدخل.

**أرشفة المفاتيح (Key archival).** لشهادات التشفير (مثل EFS أو البريد المشفر) يمكن أن تحفظ الـ CA نسخة مشفرة من المفتاح الخاص، يستعيدها **Key Recovery Agent (KRA)** عند فقده. لا تُستخدم الأرشفة مع شهادات التوقيع.

**الأمان.** Template يسمح لأي مستخدم بأن **يحدد اسم الموضوع في الطلب (Supply in the request)** مع EKU لمصادقة الـ Client يتيح له طلب شهادة باسم مسؤول الـ Domain ثم الدخول بها؛ هذا النمط من الأخطاء صار معروفاً على نطاق واسع في أبحاث أمان AD CS. ولهذا تُراجع صلاحيات الـ Templates دورياً، وتُعامل الـ CA المصدرة معاملة الـ Domain Controller في الحماية (Tier 0).

```mermaid
flowchart TB
    R["CORP-ROOT-CA<br/>standalone, offline, 20-year cert"] -- "signs" --> I["CORP-ISSUING-CA01<br/>enterprise subordinate, online"]
    I -- "templates + autoenrollment via GPO" --> C1["Computer certificates (802.1X, RDP)"]
    I --> C2["Server certificates (LDAPS, SMB over QUIC, SSTP)"]
    I --> C3["User certificates (smart card, EFS)"]
    W["HTTP CDP/AIA on web server<br/>CRL and CA certificates"] -.-> C1
    W -.-> C2
    I -- "publish CRL" --> W
    R -- "publish root CRL (manual copy)" --> W
```

#### مثال عملي

**السيناريو:** بناء تسلسل من مستويين في `corp.example.com`: الـ Root `CORP-ROOT-CA` على Server خارج الـ Domain، ثم `CORP-ISSUING-CA01` على Server عضو، وTemplate لشهادات الحواسيب يُوزع آلياً. الأوامر من الوحدة النظرية للمستودع.

ملف `C:\Windows\CAPolicy.inf` على الـ Root قبل التثبيت:

```ini
[Version]
Signature="$Windows NT$"

[Certsrv_Server]
RenewalKeyLength=4096
RenewalValidityPeriod=Years
RenewalValidityPeriodUnits=20
CRLPeriod=Weeks
CRLPeriodUnits=26
CRLDeltaPeriodUnits=0
LoadDefaultTemplates=0
```

```powershell
# --- Root CA (standalone, not domain-joined) ---
Install-WindowsFeature ADCS-Cert-Authority -IncludeManagementTools
Install-AdcsCertificationAuthority -CAType StandaloneRootCA -CACommonName 'CORP-ROOT-CA' `
    -KeyLength 4096 -HashAlgorithmName SHA256 `
    -CryptoProviderName 'RSA#Microsoft Software Key Storage Provider' `
    -ValidityPeriod Years -ValidityPeriodUnits 20 -Force
certutil -setreg CA\ValidityPeriodUnits 10      # maximum lifetime of certificates it issues (issuing CA)
certutil -setreg CA\ValidityPeriod "Years"
# HTTP CDP/AIA written into the certificates it issues (copy CRL and .crt to the web server manually)
Add-CACrlDistributionPoint -Uri 'http://pki.corp.example.com/CertEnroll/<CAName><CRLNameSuffix><DeltaCRLAllowed>.crl' -AddToCertificateCdp -Force
Add-CAAuthorityInformationAccess -Uri 'http://pki.corp.example.com/CertEnroll/<CAName><CertificateName>.crt' -AddToCertificateAia -Force
Restart-Service certsvc ; certutil -crl

# --- Issuing CA (enterprise subordinate, domain member) ---
Install-WindowsFeature ADCS-Cert-Authority -IncludeManagementTools
Install-AdcsCertificationAuthority -CAType EnterpriseSubordinateCA -CACommonName 'CORP-ISSUING-CA01' `
    -KeyLength 4096 -HashAlgorithmName SHA256 -OutputCertRequestFile C:\PKI\CA-ISS01.req -Force
# take the request to the root, issue it, bring back the .crt, then:
certutil -installcert C:\PKI\CA-ISS01.crt
Start-Service certsvc
# same HTTP CDP/AIA URLs as on the root; add -AddToFreshestCrl to the CDP so clients also find the delta CRL
certutil -setreg CA\CRLPeriodUnits 1 ; certutil -setreg CA\CRLPeriod "Weeks"
certutil -setreg CA\CRLDeltaPeriodUnits 1 ; certutil -setreg CA\CRLDeltaPeriod "Days"
Restart-Service certsvc ; certutil -crl

# Publish a duplicated computer template named CorpComputer, then verify on a client
Add-CATemplate -Name 'CorpComputer' -Force
certutil -pulse
certutil -verify -urlfetch C:\Temp\srv01.cer
```

مخرجات تمثيلية مختصرة لـ `certutil -verify -urlfetch` (حُذفت منها أسطر كثيرة):

```text
  ----------------  Certificate AIA  ----------------
  Verified "Certificate (0)" Time: 0
    [0.0] http://pki.corp.example.com/CertEnroll/CORP-ISSUING-CA01.crt
  ----------------  Certificate CDP  ----------------
  Verified "Base CRL (1a)" Time: 0
    [0.0] http://pki.corp.example.com/CertEnroll/CORP-ISSUING-CA01.crl
  Verified "Delta CRL (1a)" Time: 0
    [0.0] http://pki.corp.example.com/CertEnroll/CORP-ISSUING-CA01+.crl
Verified Issuance Policies: None
Leaf certificate revocation check passed
CertUtil: -verify command completed successfully.
```

حساب التخطيط: CRL الـ Root مدتها 26 أسبوعاً، فيجب تشغيل الـ Root وإصدار CRL جديدة ونسخها إلى موقع النشر قبل انتهائها بهامش (مثلاً كل 24 أسبوعاً)، وإلا فشلت كل السلسلة. ومدة شهادة الـ Root 20 عاماً، والحد الأقصى لما يصدره 10 أعوام، فلا تتجاوز شهادة الـ CA المصدرة نصف عمر الـ Root (ولا تصدر أي CA شهادة تتجاوز تاريخ انتهاء شهادتها هي). وكل تعديل بـ `certutil -setreg` لا يسري إلا بعد إعادة تشغيل خدمة certsvc.

#### الأخطاء الشائعة

- بناء Enterprise Root CA واحدة متصلة تصدر كل شيء؛ اختراقها يعني إعادة بناء الثقة في كل المؤسسة.
- نشر CDP وAIA على مسارات LDAP فقط، فلا تصل إليها الأجهزة خارج الـ Domain أو الهواتف أو الأجهزة عبر الإنترنت.
- نسيان دورة تجديد CRL الخاصة بالـ Root غير المتصل حتى تنتهي.
- تعديل الـ Templates الافتراضية مباشرة بدل نسخها، أو منح Enroll لـ Domain Users على Template يسمح بتحديد الاسم في الطلب.
- نسيان `allowDoubleEscaping` على مجلد CertEnroll في IIS، فيفشل تنزيل Delta CRL لأن اسمها يحوي الرمز `+`.

#### استكشاف الأعطال

- **الخطأ 0x80092013 (تعذر التحقق من الإبطال):** CDP غير متاح أو CRL منتهية. افحص بـ `certutil -verify -urlfetch` وأداة **pkiview.msc** التي تعرض صحة كل CRL وكل عنوان، ثم انشر CRL جديدة بـ `certutil -crl`.
- **الـ CA المصدرة لا تبدأ:** غالباً CRL الـ Root منتهية فتفشل سلسلتها نفسها. شغّل الـ Root وأصدر CRL وانسخها.
- **الـ Template لا يظهر أو التسجيل الآلي لا يعمل:** هل نُشر الـ Template على الـ CA (`certutil -CATemplates` أو `Get-CATemplate`)؟ هل للجهاز صلاحيات Enroll وAutoenroll؟ هل وصل GPO؟ ثم `certutil -pulse` وأحداث المصدر CertificateServicesClient-AutoEnrollment في سجل Application.
- **الطلب معلق (Pending):** الـ Template يتطلب موافقة مدير الـ CA، أو الـ CA من النوع Standalone.
- **فشل الدخول بالشهادة بعد التحديثات:** راجع متطلبات الربط القوي للشهادات (Strong certificate mapping) التي فرضتها تحديثات Microsoft على الـ Domain Controllers، وأحداث Kdcsvc في سجل System، وأعد إصدار الشهادات من CA محدثة تضيف امتداد SID إلى الشهادة.

#### نقاط مهمة للامتحان

هذه النقاط للمقابلات ولأي امتحان قادم في PKI وأمان الهوية:

- **Enterprise CA** تحتاج AD وتدعم الـ Templates والتسجيل الآلي، و**Standalone CA** بلا Templates وتصلح لـ **Offline root**.
- التصميم الموصى به: **Root Standalone غير متصل + Enterprise Subordinate متصلة**، مع `CAPolicy.inf` قبل التثبيت.
- **CDP** لموقع CRL و**AIA** لشهادة الـ CA، ويُفضل نشرهما عبر **HTTP**؛ و**Base CRL** + **Delta CRL**، و**OCSP** عبر Online Responder.
- التسجيل الآلي = صلاحيات **Read + Enroll + Autoenroll** على Template منسوخ ومنشور + GPO.
- أدوات التشخيص: `certutil -verify -urlfetch` و**pkiview.msc** و`certutil -crl` و`certutil -pulse`.

#### أسئلة مراجعة

1. صباح يوم عمل توقفت اتصالات SSTP وLDAPS معاً، وتظهر رسالة تعذر التحقق من الإبطال. ما أول ما تفحصه؟
   <details><summary>الإجابة</summary>صلاحية CRL في السلسلة، وخاصة CRL الـ Root غير المتصل: إن انتهت، فشل التحقق من شهادة الـ CA المصدرة ثم كل الشهادات تحتها. افتح pkiview.msc أو نفذ `certutil -verify -urlfetch` على إحدى الشهادات. الحل تشغيل الـ Root وإصدار CRL جديدة ونسخها إلى موقع CDP، ثم وضع تذكير دوري قبل انتهائها.</details>
2. لماذا يُفضل أن يكون الـ Root Standalone وغير متصل بدل Enterprise Root متصلة؟
   <details><summary>الإجابة</summary>لأن الـ Root هو أساس الثقة لكل الشهادات. إبقاؤه مطفأً خارج الشبكة يجعل اختراقه شبه مستحيل، ولأنه لا يصدر إلا شهادات الـ CAs المصدرة فلا يحتاج إلى Templates ولا إلى AD، فيكون Standalone. وإن اختُرقت CA مصدرة يُبطل الـ Root شهادتها ويصدر بديلة دون تغيير الـ Root الموثوق في كل الأجهزة.</details>
3. فعّلت التسجيل الآلي بالـ GPO لكن الحواسيب لا تحصل على شهادات من الـ Template الجديد. اذكر ثلاثة أسباب.
   <details><summary>الإجابة</summary>(1) الـ Template لم يُنشر على الـ CA المصدرة. (2) مجموعة الحواسيب لا تملك صلاحيات Read وEnroll وAutoenroll على الـ Template، أو أُضيف الحاسوب إلى المجموعة ولم يُعد تشغيله فلم تتحدث عضويته. (3) الـ GPO لم يُطبق أو القيمة المضبوطة لا تفعّل التسجيل. والتحقق بـ `certutil -pulse` وسجل AutoEnrollment.</details>
4. فريق الأمن اكتشف Template فيه EKU لمصادقة الـ Client، وخيار Supply in the request مفعل، وصلاحية Enroll لكل Domain Users. ما الخطر، وما الإصلاح؟
   <details><summary>الإجابة</summary>أي مستخدم يستطيع طلب شهادة يضع فيها اسم مسؤول الـ Domain، ثم يستخدمها للمصادقة بصفته، أي تصعيد صلاحيات كامل. الإصلاح: أخذ اسم الموضوع من AD بدل الطلب، أو تقييد Enroll لمجموعة صغيرة، أو اشتراط موافقة مدير الـ CA، ثم البحث عن الشهادات الصادرة من الـ Template وإبطال المشبوه منها.</details>
5. ما الفرق بين CRL وOCSP، ومتى تضيف Online Responder؟
   <details><summary>الإجابة</summary>CRL قائمة كاملة بالشهادات المبطلة ينزلها الـ Client ويحفظها حتى موعد التحديث التالي، فقد تكبر ويتأخر انعكاس الإبطال. OCSP يسأل عن حالة شهادة واحدة ويتلقى جواباً موقعاً فوراً. يُضاف Online Responder حين تكبر القوائم، أو حين تحتاج تطبيقات أو أجهزة شبكة إلى تحقق سريع، أو حين يُطلب انعكاس الإبطال بسرعة أكبر.</details>

#### اللابات وبنك الأسئلة

- [Lab 05-03: تسلسل AD CS من مستويين مع CDP/AIA عبر HTTP والـ Templates والتسجيل الآلي](../../../windows-server/05-security-and-troubleshooting/03-pki-and-certificates/labs/win-lab-05-03-two-tier-pki/README.md) — المستوى الأساسي.
- [Lab 05-03-02: شهادات الخدمات: HTTPS وLDAPS وSMB over QUIC](../../../windows-server/05-security-and-troubleshooting/03-pki-and-certificates/labs/win-lab-05-03-02-service-certificates-ldaps-smb-quic/README.md) — المستوى المتوسط.
- [Lab 05-03-03: تعطل PKI: CRL منتهية وAIA معطوب وCA معلقة](../../../windows-server/05-security-and-troubleshooting/03-pki-and-certificates/labs/win-lab-05-03-03-pki-outage-recovery/README.md) — المستوى المتقدم.
- الوحدة النظرية: [وحدة 05-03: PKI والشهادات (AD CS)](../../../windows-server/05-security-and-troubleshooting/03-pki-and-certificates/README.md).
- أقسام مرتبطة في المنهج الحالي: [5.2.d SMB over QUIC](05-storage-and-files.md#topic-5.2.d) و[6.2.d تقوية الـ Domain Controllers](06-security.md#topic-6.2.d) و[6.2.i بروتوكولات المصادقة](06-security.md#topic-6.2.i) و[2.1.d الوصول عبر Remote Desktop](02-hybrid-workloads.md#topic-2.1.d).
- لا يوجد بنك أسئلة مخصص لهذا الموضوع لأنه خارج المنهج الحالي.

<a id="legacy-hybrid-identity-sync"></a>
### L1.8 — الهوية الهجينة: Microsoft Entra Connect Sync وCloud Sync (Hybrid identity: Microsoft Entra Connect Sync, Cloud Sync and sign-in methods)

#### الشرح

> **من المنهج السابق:** كان محور «تنفيذ الهويات الهجينة وإدارتها» كاملاً في امتحان AZ-800 (من 1.4.a إلى 1.4.g: دمج Microsoft Entra ID مع AD DS وEntra Domain Services، وEntra Connect Sync، وCloud Sync، وEntra Connect Health، والمصادقة في البيئة الهجينة، والـ Staged rollout)، وكان AZ-801 يطلب استكشاف أعطال المزامنة والمصادقة الهجينة. في AZ-802 بقي من الهوية السحابية تقريباً Microsoft Entra Password Protection (القسم 6.2.b) وحده.

**المشكلة.** المستخدم في المؤسسة الهجينة له حساب في AD المحلي يدخل به إلى حاسوبه والـ File Servers، ويحتاج إلى حساب في **Microsoft Entra ID** يدخل به إلى Microsoft 365 وAzure. إن كان الحسابان منفصلين فكلمتا مرور، وتعطيل في مكان دون الآخر عند ترك الموظف للعمل، ودعم فني مرهق. الحل **الهوية الهجينة**: حساب واحد مصدره AD المحلي، يُزامَن إلى Entra ID، مع طريقة دخول تجعل كلمة المرور واحدة.

**أداتا المزامنة:**

| الخاصية | **Microsoft Entra Connect Sync** | **Microsoft Entra Cloud Sync** |
|---|---|---|
| أين المحرك | تطبيق كامل على Server عضو، بقاعدة SQL (LocalDB افتراضياً) | **Provisioning agent** خفيف، والإعداد والمحرك في السحابة |
| التوافر العالي | Server نشط واحد + Server في **Staging mode** | عدة Agents نشطة معاً |
| الـ Forests المنفصلة (بعد استحواذ مثلاً) | يحتاج اتصالاً بها من الـ Server | مناسب جداً: Agent في كل Forest |
| السيناريوهات المتقدمة | قواعد مزامنة مخصصة، وكتابة عكسية للأجهزة، وغيرها | يغطي الشائع ويتوسع تدريجياً؛ راجع جدول المقارنة الرسمي |
| الإدارة | معالج Entra Connect وSynchronization Service Manager ووحدة ADSync | Microsoft Entra admin center |

ويمكن أن يعمل الاثنان معاً في المؤسسة نفسها على كائنات مختلفة، وهي طريقة شائعة للانتقال التدريجي إلى Cloud Sync.

**كيف تعمل Connect Sync؟** يقرأ **AD connector** الكائنات من AD، فتمر بـ **Metaverse** تُطبق فيه **قواعد المزامنة (Sync rules)**، ثم يكتبها **Entra connector** إلى Entra ID. وتعمل دورة المزامنة تلقائياً **كل 30 دقيقة** افتراضياً (وهو أيضاً أقصر فاصل تدعمه Microsoft)، دورة **Delta** للتغييرات أو **Initial** كاملة (Full import وFull sync) بعد تغيير الإعدادات. وإن غيّرت الجدولة فيجب أن تعمل دورة مزامنة مرة كل 7 أيام على الأقل، وإلا احتجت إلى مزامنة كاملة لإصلاح الحالة. ويربط بين الكائن المحلي والسحابي **Source anchor** (الخاصية `ms-DS-ConsistencyGuid` في الإعدادات الحديثة) فلا يتكرر المستخدم إن نُقل بين الـ OUs. ويمكن **تصفية** ما يُزامَن بالـ Domain أو الـ OU أو بخاصية، أو بمجموعة للتجربة فقط. ولا تدعم Microsoft أكثر من Server نشط واحد يزامن إلى الـ Tenant نفسه، حتى لو قُسمت الكائنات بينهما، ويجب أن يصل هذا الـ Server إلى كل الـ Forests التي يزامنها. أما Server الـ Staging فيستورد ويحسب ولا يصدّر، ويُرقّى عند تعطل النشط، مع نسخ أي تغيير في الإعدادات إليه يدوياً.

**طرق الدخول (Sign-in methods):**

- **Password Hash Synchronization (PHS):** تُزامَن **Hash مشتقة من Hash** كلمة المرور (لا كلمة المرور نفسها) إلى Entra ID، فيصادق Entra ID المستخدم بنفسه. هي الأبسط والأكثر صموداً: إن انقطع الموقع المحلي بقي الدخول السحابي يعمل، وتتيح ميزات مثل كشف بيانات الاعتماد المسربة.
- **Pass-through Authentication (PTA):** كلمة المرور لا تُخزن في السحابة؛ يُمرر Entra ID طلب التحقق إلى **Agents** محلية تتصل بالسحابة باتصالات صادرة فقط، فتتحقق من AD. تناسب المؤسسات التي تشترط سياساتها عدم وجود أي أثر لكلمات المرور في السحابة، لكن الدخول يعتمد على توافر الـ Agents والـ Domain Controllers.
- **Federation (AD FS):** يُعاد توجيه الدخول إلى Farm من AD FS محلية. الأكثر تعقيداً، وتدفع Microsoft المؤسسات إلى الانتقال منها إلى المصادقة السحابية.

ومع PHS أو PTA يُفعَّل عادة **Seamless SSO**: ينشئ Entra Connect حساب حاسوب في AD اسمه `AZUREADSSOACC` (في كل Forest يُفعَّل فيها)، فيدخل المستخدم من حاسوب منضم إلى الـ Domain داخل الشبكة دون كتابة كلمة المرور، عبر Kerberos. ويُنصح بتدوير مفتاح Kerberos الخاص بهذا الحساب دورياً. وميزة **Password writeback** تكتب تغيير كلمة المرور من السحابة (مثل إعادة التعيين الذاتية) إلى AD، وتتطلب License من فئة مناسبة في Entra ID. أما **Staged rollout** فيسمح بتجربة الانتقال من Federation إلى PHS أو PTA على مجموعات محددة قبل تحويل الـ Domain كله.

**أدوات مكملة كانت في AZ-800:** **Microsoft Entra Connect Health** (Agents تراقب Server المزامنة وAD FS وAD DS وترسل التنبيهات إلى السحابة)، و**Microsoft Entra Domain Services** (Domain مُدار في Virtual Network في Azure يُزامَن من Entra ID في اتجاه واحد، يدعم LDAP وKerberos وNTLM والـ Group Policy المحدودة، بلا Domain Admins، ويُدار عبر مجموعة **AAD DC Administrators**).

**التحضير قبل المزامنة.** أهم خطوة يتجاهلها كثيرون: **لاحقة UPN قابلة للتوجيه**. إن كان الـ Domain المحلي `corp.local` فلا يمكن التحقق منه في Entra ID، فتُضاف لاحقة مثل `example.com` (بعد التحقق منها في الـ Tenant) ويُحدَّث UPN المستخدمين إليها. وتُنظف البيانات من التكرار (UPN وproxyAddresses) قبل المزامنة الأولى، وتساعد أداة **IdFix** في ذلك.

```mermaid
flowchart LR
    subgraph OnPrem["corp.example.com (AD DS)"]
        DC["Domain controllers"]
        SYNC["Entra Connect Sync server<br/>AD connector, metaverse, Entra connector"]
        STG["Staging mode server"]
        PTA["PTA agents (only with PTA)"]
    end
    subgraph Cloud["Microsoft Entra ID tenant"]
        EID["Users, groups, devices"]
        M365["Microsoft 365 and Azure sign-in"]
    end
    DC --> SYNC
    DC --> STG
    SYNC -- "export every 30 min (delta), HTTPS outbound" --> EID
    EID --> M365
    M365 -. "PTA validation request (outbound channel)" .-> PTA
    PTA --> DC
```

#### مثال عملي

**السيناريو:** Server المزامنة `SRV-SYNC01` يعمل بـ Entra Connect Sync وطريقة PHS. نريد أن نفحص الجدولة، ونوقف المزامنة أثناء تغيير قواعد التصفية، ثم نشغل دورة يدوية. أوامر وحدة ADSync تعمل على Server المزامنة نفسه.

```powershell
# On SRV-SYNC01
Import-Module ADSync
Get-ADSyncScheduler

# Before changing OU filtering or sync rules: pause the scheduler
Set-ADSyncScheduler -SyncCycleEnabled $false
# ... change OU filtering in the Entra Connect wizard ("Customize synchronization options") ...
Set-ADSyncScheduler -SyncCycleEnabled $true

# Filtering/rule changes need a full (initial) cycle; normal changes need delta
Start-ADSyncSyncCycle -PolicyType Initial
Get-ADSyncConnectorRunStatus

# Prepare UPN suffix before first sync (on a DC or with RSAT)
Set-ADForest -Identity 'corp.example.com' -UPNSuffixes @{Add = 'example.com'}
```

مخرجات تمثيلية لـ `Get-ADSyncScheduler`:

```text
AllowedSyncCycleInterval            : 00:30:00
CurrentlyEffectiveSyncCycleInterval : 00:30:00
CustomizedSyncCycleInterval         :
NextSyncCyclePolicyType             : Delta
NextSyncCycleStartTimeInUTC         : 12/22/2026 10:30:00 AM
PurgeRunHistoryInterval             : 7.00:00:00
SyncCycleEnabled                    : True
MaintenanceEnabled                  : True
StagingModeEnabled                  : False
SchedulerSuspended                  : False
```

`AllowedSyncCycleInterval` هو أقصر فاصل مسموح، و`CustomizedSyncCycleInterval` يُضبط إن أردت فاصلاً أطول (مثل `Set-ADSyncScheduler -CustomizedSyncCycleInterval 03:00:00`)، و`SchedulerSuspended` يضبطه Entra Connect نفسه أثناء الترقية ولا يُعدَّل يدوياً. ولاحظ أن فتح معالج Entra Connect يعلّق الجدولة مؤقتاً، فلا تتركه مفتوحاً.

ثم نتحقق في Microsoft Entra admin center من وقت آخر مزامنة وحالة مزامنة كلمات المرور، ونراقب في **Synchronization Service Manager** تبويب Operations: كل تشغيل للـ Connectors (Import ثم Synchronization ثم Export) مع عدد الإضافات والتحديثات والأخطاء.

#### الأخطاء الشائعة

- بدء المزامنة بلاحقة UPN غير قابلة للتوجيه (`.local`)، فيدخل المستخدمون بأسماء من نوع `onmicrosoft.com`.
- تشغيل Serverين نشطين للمزامنة إلى الـ Tenant نفسه بدل Server نشط وآخر في Staging mode.
- تغيير التصفية دون إيقاف الجدولة، أو دون دورة Initial بعدها، فتُحذف كائنات من السحابة بشكل غير متوقع (وتوجد حماية من الحذف الجماعي يجب عدم تعطيلها بلا سبب).
- اختيار Federation للبساطة؛ هي الأعقد في التشغيل والأكثر عرضة لتعطيل الدخول إن سقطت الـ Farm.
- الاعتماد على PTA دون Agents إضافية للتوافر، فيتوقف الدخول السحابي إن تعطل Agent وحيد.

#### استكشاف الأعطال

- **كائن لا يظهر في السحابة:** هل هو داخل نطاق التصفية (Domain/OU/Group)؟ ابحث عنه في Synchronization Service Manager بخيار Metaverse Search أو Connector Space Search، وراجع أخطاء Export.
- **أخطاء تكرار الخصائص:** قيمتا UPN أو proxyAddresses متطابقتان لكائنين، فيرفض Entra ID الكائن الثاني. صحح البيانات في AD المحلي، لأنه المصدر.
- **تغيير كلمة المرور لا ينعكس في السحابة مع PHS:** افحص حالة مزامنة كلمات المرور في معالج Entra Connect (خيار **Troubleshoot** فيه أدوات تشخيص جاهزة)، وصلاحيات حساب الـ AD connector (Replicate Directory Changes وReplicate Directory Changes All).
- **فشل الدخول مع PTA:** حالة الـ Agents في Entra admin center، واتصالها الصادر عبر 443، وتوافر الـ Domain Controllers.
- **Seamless SSO لا يعمل:** تأكد أن العنوان `https://autologon.microsoftazuread-sso.com` مضاف إلى منطقة Intranet في المتصفح عبر الـ Group Policy، وأن حساب `AZUREADSSOACC` موجود ولم يُحذف خطأً، وأن المستخدم داخل الشبكة ويحصل على تذكرة Kerberos.

#### نقاط مهمة للامتحان

هذه النقاط للمقابلات ولامتحانات الهوية في Microsoft Entra:

- **Connect Sync**: Server واحد نشط + **Staging mode** (أكثر من Server نشط للـ Tenant نفسه غير مدعوم)، دورة **Delta كل 30 دقيقة**، و`Start-ADSyncSyncCycle -PolicyType Delta|Initial`.
- **Cloud Sync**: Provisioning agents خفيفة، عدة Agents للتوافر، والإعداد في السحابة، ومناسب للـ Forests المنفصلة.
- **PHS** الأبسط والأكثر صموداً، و**PTA** تُبقي التحقق محلياً عبر Agents صادرة الاتصال، و**Federation (AD FS)** الأعقد.
- **Seamless SSO** يعتمد على حساب الحاسوب **AZUREADSSOACC** وKerberos، و**Staged rollout** للانتقال من Federation على مجموعات.
- قبل المزامنة: **لاحقة UPN قابلة للتوجيه** وتنظيف التكرار بـ **IdFix**؛ وEntra Domain Services تُدار عبر **AAD DC Administrators**.

#### أسئلة مراجعة

1. مؤسسة تخشى أن يتوقف دخول الموظفين إلى Microsoft 365 إن تعطل مركز البيانات المحلي. أي طريقة دخول توصي بها؟
   <details><summary>الإجابة</summary>Password Hash Synchronization، لأن Entra ID يملك ما يكفي للتحقق من كلمة المرور بنفسه، فيستمر الدخول السحابي ولو انقطع الموقع المحلي كلياً. أما PTA وFederation فتعتمدان على Agents أو Servers محلية وعلى الـ Domain Controllers في كل عملية دخول.</details>
2. اندمجت شركتك مع شركة أخرى لها Forest منفصلة بلا اتصال شبكي مباشر بينكما، وتريدون مستخدميها في الـ Tenant نفسه. أي أداة مزامنة أنسب؟
   <details><summary>الإجابة</summary>Microsoft Entra Cloud Sync: يُثبت Provisioning agent في الـ Forest الأخرى يتصل بالسحابة بشكل صادر، والإعداد يُدار مركزياً من السحابة، فلا حاجة إلى اتصال بين الـ Forests. ومع Connect Sync يجب أن يصل Server المزامنة إلى كل Forest يزامنها.</details>
3. عدّلت تصفية الـ OUs في Entra Connect Sync، فما الخطوات الآمنة وأي نوع دورة تشغّل؟
   <details><summary>الإجابة</summary>أوقف الجدولة بـ `Set-ADSyncScheduler -SyncCycleEnabled $false`، وعدّل التصفية من المعالج، وراجع إن أمكن ما سيُصدَّر (مثلاً على Server الـ Staging)، ثم أعد تفعيل الجدولة وشغّل `Start-ADSyncSyncCycle -PolicyType Initial`، لأن تغيير النطاق يحتاج إعادة تقييم كاملة. وانتبه إلى الحذف الجماعي إن خرجت OU كبيرة من النطاق.</details>
4. لماذا يدخل المستخدمون بعد المزامنة الأولى بأسماء مثل `user@tenant.onmicrosoft.com` بدل أسماء شركتهم؟
   <details><summary>الإجابة</summary>لأن لاحقة UPN المحلية (مثل `corp.local`) غير قابلة للتحقق في Entra ID، فتستبدلها المزامنة بالـ Domain الافتراضي للـ Tenant. الحل إضافة لاحقة قابلة للتوجيه ومتحقق منها في الـ Tenant إلى الـ Forest، وتحديث UPN المستخدمين إليها، ثم المزامنة.</details>
5. ما وظيفة Server المزامنة في Staging mode، وكيف يُستخدم عند التعطل؟
   <details><summary>الإجابة</summary>يستورد من AD ومن Entra ID ويحسب التغييرات كأنه نشط، لكنه لا يصدّر شيئاً، فيبقى نسخة جاهزة بإعدادات مطابقة. عند تعطل الـ Server النشط يُخرج Server الـ Staging من هذا الوضع عبر المعالج فيصبح نشطاً ويكمل المزامنة. ويُستخدم أيضاً لمعاينة أثر تغييرات القواعد قبل تطبيقها، وللترقية إلى إصدار جديد بأمان.</details>

#### اللابات وبنك الأسئلة

- لا يوجد في المستودع Lab للهوية الهجينة لأنها تحتاج Tenant حقيقياً في Microsoft Entra ID؛ أقرب وحدة نظرية هي [وحدة 02-02: الـ OUs والمستخدمون والمجموعات](../../../windows-server/02-active-directory/02-ous-users-and-groups/README.md)، وأقرب Lab هو [Lab 02-02-02: أتمتة دورة حياة الهوية](../../../windows-server/02-active-directory/02-ous-users-and-groups/labs/win-lab-02-02-02-identity-lifecycle-automation/README.md) — المستوى المتوسط، لأنه يعالج جودة بيانات المستخدمين التي تقوم عليها المزامنة.
- أقسام مرتبطة في المنهج الحالي: [6.2.b Microsoft Entra Password Protection](06-security.md#topic-6.2.b) و[1.3.b المستخدمون والمجموعات في بيئات متعددة الـ Domains والـ Forests](01-ad-ds.md#topic-1.3.b) و[6.2.i بروتوكولات المصادقة](06-security.md#topic-6.2.i) و[1.1.b الـ Domain Controllers في Azure](01-ad-ds.md#topic-1.1.b).
- لا يوجد بنك أسئلة مخصص لهذا الموضوع لأنه خارج المنهج الحالي.
