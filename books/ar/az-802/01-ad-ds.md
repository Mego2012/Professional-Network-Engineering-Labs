## الفصل 1 — نشر وإدارة خدمات مجال Active Directory (Deploy and manage AD DS)

خدمات Domain Active Directory (AD DS) هي الأساس الذي تقوم عليه بقية الامتحان: الهوية التي يدخل بها المستخدم، والـ Policies التي تضبط الـ Servers، والثقة بين الـ Forests، وحسابات الخدمات التي تشغّل التطبيقات. ويحمل هذا الـ Domain أكبر وزن في المخطط (20–25%)، ولذلك يبدأ الفصل من وحدات البناء الأولى: كيف ننشر Domain Controller محلياً وفي Azure، ومتى نختار Domain Controller للقراءة فقط (RODC) وكيف نحمي الحسابات المخزنة عليها، وكيف ندير أدوار العمليات الرئيسية المفردة (FSMO) وننقلها أو نستولي عليها عند الكوارث.

ثم ينتقل الفصل إلى البيئات الكبيرة: علاقات الثقة بين الـ Domains والـ Forests، والمواقع (Sites) والـ Subnets والـ Site Links، وآلية الـ Replication واستكشاف أعطالها. ويختم بإدارة كائنات الأمان من مستخدمين ومجموعات وحسابات خدمات، وبالـ Group Policy وتفضيلاتها (Preferences). الخط الأساسي التقني هو Windows Server 2025 مع الإشارة إلى Windows Server 2022 حيث يلزم، وكل الأمثلة مكتوبة بصيغة PowerShell وأدوات المنتج الحقيقية، لكن مخرجاتها تمثيلية ما لم يُذكر غير ذلك.

<a id="topic-1.1.a"></a>
### 1.1.a — نشر وحدات التحكم بالمجال وإدارتها محلياً (Deploy and manage domain controllers locally)

#### الشرح

يقع هذا الموضوع تحت الهدف 1.1 «نشر وإدارة الـ Domain Controllers في AD DS». **الـ Domain Controller (Domain Controller, DC)** Server يشغّل دور AD DS ويحمل نسخة من قاعدة بيانات الدليل `NTDS.dit`، ويؤدي خدمات المصادقة (Kerberos وNTLM)، ويستجيب لاستعلامات LDAP، ويشارك مجلد `SYSVOL` الذي يحمل Scripts الدخول وTemplates الـ Group Policy. و«محلياً» تعني هنا Server فعلياً أو افتراضياً في مركز بياناتك (On-premises)، في مقابل الموضوع 1.1.b الذي يتناول Azure.

**البنية المنطقية التي تنشئها عند الترقية:** الـ Forest هي حدود الأمان الحقيقية، وتشترك مجالاتها في مخطط واحد (Schema) وقسم إعدادات (Configuration) واحد وكتالوج عام (Global Catalog). والـ Domain وحدة إدارة ونسخ، لكنه ليس حدود أمان كاملة لأن مسؤول أي Domain في الـ Forest يستطيع في النهاية السيطرة عليها. لذلك يسأل المصمم أولاً: هل أحتاج Forest جديدة، أم Domain جديداً في Forest موجودة، أم Domain Controller إضافية في Domain موجود؟ وهذه هي بالضبط الخيارات الثلاثة في معالج الترقية.

**طرق النشر:**

- **Server Manager:** تثبيت الدور من *Add Roles and Features* ثم Link *Promote this server to a domain controller*. صفحة *Deployment Configuration* تعرض الخيارات الثلاثة: *Add a domain controller to an existing domain* و*Add a new domain to an existing forest* و*Add a new forest*. صفحة *Domain Controller Options* تحدد هل يكون الـ Server DNS Server، وكتالوجاً عاماً (GC)، ووحدة للقراءة فقط (RODC)، واسم الموقع، وكلمة مرور وضع استعادة خدمات الدليل (DSRM). وفي صفحة *Additional Options* يمكن اختيار التثبيت من وسائط (Install from media, IFM) أو تحديد الـ Domain Controller التي ينسخ منها. وزر *View script* في صفحة المراجعة يعرض أمر PowerShell المكافئ، وهو مفيد لتوثيق البناء.
- **PowerShell (وحدة ADDSDeployment):** الأوامر `Install-ADDSForest` لـ Forest جديدة، و`Install-ADDSDomain` لـ Domain فرعي أو شجرة جديدة، و`Install-ADDSDomainController` لوحدة إضافية، ولكل منها أمر اختبار مسبق `Test-ADDS…` يشغّل فحوص المتطلبات دون تنفيذ. وهي الطريقة الأنسب على **Server Core** محلياً (أو Server Manager من حاسوب إدارة عن بعد)، وهو الخيار المفضل للـ Domain Controllers لأنه أصغر سطح هجوم وأقل تحديثات.
- **التثبيت من وسائط (IFM):** ينشئ الأمر `ntdsutil` على وحدة قائمة نسخة من قاعدة البيانات (ومن SYSVOL إن طُلب)، ثم تُرقّى الوحدة الجديدة منها بالمعامل `-InstallationMediaPath`، فلا ينسخ عبر الشبكة إلا التغييرات اللاحقة. مفيد للفروع ذات الـ Links البطيئة.
- **استنساخ Domain Controller افتراضية (Virtual DC cloning):** متاح منذ Windows Server 2012 على منصة تدعم معرّف توليد الـ VM (VM-GenerationID) مثل Hyper-V. تُضاف الوحدة المصدر إلى مجموعة *Cloneable Domain Controllers* ويُنشأ ملف الإعداد بالأمر `New-ADDCCloneConfigFile`.

**متطلبات ما قبل الترقية:** اسم نهائي للـ Server، وعنوان IP ثابت، وDNS Client يشير إلى DNS Server في AD (لا إلى مزود الإنترنت أبداً؛ فهذا مكانه المحوِّلات Forwarders)، وتوقيت صحيح لأن Kerberos يسمح افتراضياً بفرق خمس دقائق فقط، وكلمة مرور DSRM تُدخل بصيغة SecureString، وصلاحيات مناسبة: Domain Admins لوحدة إضافية، وEnterprise Admins لـ Domain جديد. وعند ترقية أول Domain Controller بإصدار أحدث في Forest قديمة يشغّل المعالج تحضير المخطط والـ Domain (`adprep /forestprep` و`/domainprep`) تلقائياً منذ Windows Server 2012، بشرط أن يملك الحساب صلاحيات Schema Admins وEnterprise Admins.

**مستويات الوظائف (Functional levels):** تحدد الميزات المتاحة لا إصدار النظام، لكن يجب أن تعمل كل Domain Controller بإصدار لا يقل عن المستوى. لا يوجد مستوى 2019 أو 2022؛ فالمستوى الأعلى قبل 2025 هو مستوى 2016 (القيمة `WinThreshold` في أوامر ADDSDeployment، و`Windows2016Forest`/`Windows2016Domain` في أوامر وحدة ActiveDirectory). وقدّم Windows Server 2025 مستوى جديداً قيمته الرقمية 10 (ويظهر في وحدة ActiveDirectory باسم `Windows2025Forest` و`Windows2025Domain`)، يتطلب أن تكون كل الـ Domain Controllers بإصدار 2025، وهو شرط لميزة حجم صفحة قاعدة البيانات 32 كيلوبايت الاختيارية (Database 32k pages optional feature) التي تُفعَّل على مستوى الـ Forest كلها. ويتم الرفع بالأمرين `Set-ADDomainMode` و`Set-ADForestMode` بعد إزالة الوحدات القديمة أو ترقيتها. والرفع لم يعد نهائياً: توثق Microsoft إمكانية خفض المستوى بالأمرين نفسيهما ما دامت لم تُفعَّل ميزة خاصة بالمستوى الحالي (مثل صفحات 32k)، وفي Forest فيها وحدات 2025 لا يُخفض المستوى إلى أقل من 2016. وفي Windows Server 2025 يجب أن يكون مستوى أي Forest جديدة 2016 أو أعلى، ولا تُرقّى وحدة 2025 في Domain قائم إلا إذا كان مستواه 2016 أو أعلى.

**الإدارة اليومية محلياً:** تشمل جعل الوحدة كتالوجاً عاماً أو إلغاءه، ونقل الوحدة بين المواقع (`Move-ADDirectoryServer`)، وإعادة تسميتها بالأمر `netdom computername` بالخطوات الثلاث (`/add` ثم `/makeprimary` ثم `/remove`)، وإيقاف خدمة AD DS نفسها لأعمال الصيانة دون الإقلاع إلى DSRM (خدمات AD DS قابلة لإعادة التشغيل منذ Windows Server 2008)، مثل الضغط غير المتصل لقاعدة البيانات بالأمر `ntdsutil files compact`. وتشمل أيضاً **الإنزال (Demotion)** بالأمر `Uninstall-ADDSDomainController`، أو الإنزال القسري `-ForceRemoval` لوحدة فقدت الاتصال، يليه **تنظيف البيانات الوصفية (Metadata cleanup)** على وحدة سليمة. وحذف كائن الحاسوب لوحدة ميتة من *Active Directory Users and Computers* أو كائن NTDS Settings من *Active Directory Sites and Services* ينفذ التنظيف تلقائياً منذ Windows Server 2008.

**وضع الوحدات وأدوارها:** في الـ Domain الواحد اجعل كل Domain Controller كتالوجاً عاماً وDNS Server. ولكل موقع فيه مستخدمون وحدتان على الأقل إن أمكن، أو RODC في الفروع ضعيفة الحماية المادية (الموضوع 1.1.c).

| الإجراء | أداة الـ Interface | الأمر في PowerShell |
|---|---|---|
| Forest جديدة | Server Manager → Add a new forest | `Install-ADDSForest` |
| Domain فرعي أو شجرة | Add a new domain to an existing forest | `Install-ADDSDomain -DomainType ChildDomain` أو `TreeDomain` |
| وحدة إضافية | Add a domain controller to an existing domain | `Install-ADDSDomainController` |
| إنزال | Remove Roles and Features → Demote | `Uninstall-ADDSDomainController` |
| رفع المستوى | Active Directory Domains and Trusts | `Set-ADDomainMode` و`Set-ADForestMode` |

```mermaid
flowchart TD
    A["خادم جديد: اسم نهائي + IP ثابت + توقيت صحيح"] --> B{"ما الهدف؟"}
    B -- "غابة جديدة" --> C["Install-ADDSForest<br/>DNS + GC تلقائياً"]
    B -- "مجال جديد في غابة قائمة" --> D["Install-ADDSDomain<br/>صلاحية Enterprise Admins"]
    B -- "وحدة إضافية" --> E["Install-ADDSDomainController<br/>عميل DNS يشير إلى DC قائم"]
    E --> F{"رابط WAN بطيء؟"}
    F -- "نعم" --> G["IFM: ntdsutil ifm ثم -InstallationMediaPath"]
    F -- "لا" --> H["نسخ كامل عبر الشبكة"]
    C --> I["التحقق: dcdiag و repadmin و SYSVOL"]
    D --> I
    G --> I
    H --> I
```

#### مثال عملي

بناء أول Domain Controller في الـ Forest `corp.example.com` ثم وحدة ثانية، على Server Core بإصدار Windows Server 2025:

```powershell
# على DC01 (10.0.100.10) — أول وحدة في الغابة
Rename-Computer -NewName DC01 -Restart
New-NetIPAddress -InterfaceAlias Ethernet -IPAddress 10.0.100.10 -PrefixLength 24 -DefaultGateway 10.0.100.1
Set-DnsClientServerAddress -InterfaceAlias Ethernet -ServerAddresses 127.0.0.1
Install-WindowsFeature -Name AD-Domain-Services -IncludeManagementTools
$dsrm = Read-Host -Prompt 'DSRM password' -AsSecureString
Test-ADDSForestInstallation -DomainName corp.example.com -DomainNetbiosName CORP -SafeModeAdministratorPassword $dsrm
Install-ADDSForest -DomainName corp.example.com -DomainNetbiosName CORP `
    -ForestMode WinThreshold -DomainMode WinThreshold -InstallDns `
    -SafeModeAdministratorPassword $dsrm

# على DC02 (10.0.100.11) — وحدة إضافية مع DNS وGC من وسائط IFM
Set-DnsClientServerAddress -InterfaceAlias Ethernet -ServerAddresses 10.0.100.10
Install-WindowsFeature -Name AD-Domain-Services -IncludeManagementTools
Install-ADDSDomainController -DomainName corp.example.com -InstallDns `
    -Credential (Get-Credential CORP\Administrator) -SiteName HQ `
    -InstallationMediaPath D:\IFM -SafeModeAdministratorPassword (Read-Host -AsSecureString 'DSRM')
```

ولإنشاء وسائط IFM على DC01 قبل ذلك: `ntdsutil "activate instance ntds" ifm "create sysvol full D:\IFM" quit quit`. وبعد إعادة الإقلاع نتحقق:

```text
PS C:\> Get-ADDomainController -Filter * | Format-Table Name, Site, IsGlobalCatalog, IsReadOnly, OperatingSystem
Name Site IsGlobalCatalog IsReadOnly OperatingSystem
---- ---- --------------- ---------- ---------------
DC01 HQ             True      False Windows Server 2025 Datacenter
DC02 HQ             True      False Windows Server 2025 Datacenter

PS C:\> Get-SmbShare -Name SYSVOL, NETLOGON | Format-Table Name, Path
Name     Path
----     ----
SYSVOL   C:\Windows\SYSVOL\sysvol
NETLOGON C:\Windows\SYSVOL\sysvol\corp.example.com\SCRIPTS
```

المخرجات تمثيلية. ظهور مشاركتي SYSVOL وNETLOGON على DC02 يعني أن النسخ الأولي لـ SYSVOL عبر DFSR اكتمل، وهو ما يسجله الحدث 4604 في سجل *DFS Replication*. وبعد إضافة الوحدة الثانية نعيد ضبط DNS Client على كل وحدة ليشير إلى شريكها أولاً ثم إلى نفسها بعنوان الـ Loop الراجعة.

#### الأخطاء الشائعة

- توجيه DNS Client للـ Domain Controller إلى Server مزود الإنترنت أو Server عام، فتفشل الترقية بخطأ تعذر الوصول إلى Domain Controller، أو تفشل سجلات SRV لاحقاً.
- ترقية Server ثم إعادة تسميته أو تغيير عنوانه بلا تخطيط، فتبقى سجلات DNS قديمة.
- اختيار مستوى وظيفي أعلى مما تحتمله الوحدات القائمة، أو محاولة ترقية وحدة 2025 في Domain مستواه الوظيفي أقل من 2016.
- حذف VM لـ Domain Controller دون إنزالها ودون تنظيف البيانات الوصفية، فيبقى شريك نسخ وهمي يولّد أخطاء دائمة.
- استعادة Snapshot قديمة لـ Domain Controller على منصة لا تدعم VM-GenerationID، فيحدث تراجع USN (USN rollback).
- كتابة كلمة مرور DSRM نصاً صريحاً في الـ Script بدلاً من `Read-Host -AsSecureString`.

#### استكشاف الأعطال

1. **فشل الترقية:** اقرأ `%windir%\debug\dcpromo.log` و`dcpromoui.log`، وتحقق من إمكانية حل `_ldap._tcp.dc._msdcs.corp.example.com` بالأمر `Resolve-DnsName -Type SRV`.
2. **الاتصال:** الـ Ports المطلوبة بين الوحدات تشمل 53 و88 و135 و389 و445 و464 و636 و3268 والنطاق الديناميكي 49152–65535.
3. **صحة الوحدة بعد الترقية:** `dcdiag /v` و`dcdiag /test:dns`، ثم `repadmin /replsummary`.
4. **سجلات SRV ناقصة (أحداث Netlogon مثل 5774):** صحح DNS Client ثم `ipconfig /registerdns` و`Restart-Service Netlogon`.
5. **فرق التوقيت:** `w32tm /query /source` و`w32tm /stripchart /computer:dc01.corp.example.com`.
6. **SYSVOL غير مشارك:** راجع سجل *DFS Replication* وانتظر الحدث 4604، أو افحص `dfsrdiag replicationstate`.

#### نقاط مهمة للامتحان

- الخيارات الثلاثة في المعالج: وحدة في Domain قائم، وDomain جديد في Forest قائمة، وForest جديدة؛ ولكل منها أمر `Install-ADDS…` وأمر `Test-ADDS…`.
- IFM يقلل حركة الشبكة عند ترقية وحدة في فرع بعيد؛ والاستنساخ يحتاج VM-GenerationID ومجموعة Cloneable Domain Controllers.
- لا يوجد مستوى وظيفي 2019 أو 2022؛ مستوى 2016 قيمته `WinThreshold` في أوامر ADDSDeployment، ومستوى 2025 (القيمة 10) يتطلب كل الوحدات بإصدار 2025، ووحدة 2025 تحتاج Domain بمستوى 2016 فأعلى.
- الـ Forest هي حدود الأمان، لا الـ Domain.
- حذف كائن Domain Controller ميتة من ADUC أو Sites and Services ينفذ تنظيف البيانات الوصفية؛ و`ntdsutil metadata cleanup` هو البديل النصي.
- `adprep` يعمل تلقائياً من معالج الترقية منذ 2012 إذا امتلك الحساب الصلاحيات اللازمة.

#### أسئلة مراجعة

1. تريد إضافة Domain Controller في فرع يتصل بـ Link 4 ميغابت في الثانية، وقاعدة البيانات حجمها 20 غيغابايت. ما الطريقة الأنسب؟
   <details><summary>الإجابة</summary>التثبيت من وسائط (IFM): إنشاء الوسائط على وحدة قائمة بالأمر `ntdsutil … ifm`، ونقلها إلى الفرع، ثم الترقية بالمعامل `-InstallationMediaPath`، فلا تنسخ عبر الـ Link إلا التغييرات بعد إنشاء الوسائط.</details>
2. فشلت ترقية Server إلى وحدة إضافية برسالة تعذر الاتصال بـ Domain Controller للـ Domain، مع أن الشبكة سليمة. ما أول ما تفحصه؟
   <details><summary>الإجابة</summary>إعدادات DNS Client على الـ Server: يجب أن تشير إلى DNS Server في AD يحمل منطقة الـ Domain وسجلات SRV، لا إلى Server مزود الإنترنت.</details>
3. أي أمر تستخدمه لإنشاء Domain فرعي `emea.corp.example.com`، وما الصلاحية المطلوبة؟
   <details><summary>الإجابة</summary>`Install-ADDSDomain -NewDomainName emea -ParentDomainName corp.example.com -DomainType ChildDomain` مع حساب عضو في Enterprise Admins، لأن إضافة Domain تغيّر قسم الإعدادات على مستوى الـ Forest.</details>
4. Domain Controller احترقت أقراصها ولن تعود. ما الخطوات اللازمة في الدليل؟
   <details><summary>الإجابة</summary>الاستيلاء على أي أدوار FSMO كانت تحملها، ثم تنظيف بياناتها الوصفية (بحذف كائنها من ADUC أو Sites and Services، أو بالأمر `ntdsutil metadata cleanup`)، ثم إزالة سجلاتها القديمة من DNS.</details>
5. لماذا لا يستطيع مسؤول رفع المستوى الوظيفي للـ Forest إلى 2025 بينما تعمل في الـ Forest وحدة بإصدار 2022؟
   <details><summary>الإجابة</summary>لأن المستوى الوظيفي يشترط أن تعمل كل Domain Controller بإصدار لا يقل عنه، فيجب ترقية تلك الوحدة أو إنزالها أولاً.</details>
6. ما فائدة زر *View script* في معالج الترقية؟
   <details><summary>الإجابة</summary>يعرض أمر PowerShell المكافئ لاختياراتك في المعالج، فيمكن حفظه وتكراره على Server Core أو توثيق البناء.</details>

#### اللابات وبنك الأسئلة

- [Lab 02-01: أول Forest وDomain Controller إضافية بـ PowerShell](../../../windows-server/02-active-directory/01-adds-deployment/labs/win-lab-02-01-first-domain-controller/README.md) — المستوى الأساسي.
- [Lab 02-01-02: موقع فرع مع RODC مرحلي وPolicy نسخ كلمات المرور](../../../windows-server/02-active-directory/01-adds-deployment/labs/win-lab-02-01-02-branch-rodc-prp/README.md) — المستوى المتوسط.
- [Lab 02-04-02: تصميم Topology المواقع](../../../windows-server/02-active-directory/04-fsmo-and-replication/labs/win-lab-02-04-02-site-topology-design/README.md) — المستوى المتوسط.
- [Lab 02-01-03: فشل دائم لـ Domain Controller، والاستيلاء على الأدوار، وتنظيف البيانات الوصفية، وإعادة البناء من IFM](../../../windows-server/02-active-directory/01-adds-deployment/labs/win-lab-02-01-03-dc-failure-metadata-cleanup/README.md) — المستوى المتقدم.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/az-802/1.1.a.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).
- [الوحدة 02-01: نشر خدمات Domain Active Directory](../../../windows-server/02-active-directory/01-adds-deployment/README.md) للشرح بالإنجليزية.
- أقسام مرتبطة: [1.1.b الـ Domain Controllers في Azure](#topic-1.1.b)، و[1.1.e أدوار FSMO](#topic-1.1.e)، و[1.2.c الـ Replication](#topic-1.2.c).

<a id="topic-1.1.b"></a>
### 1.1.b — نشر وحدات التحكم بالمجال وإدارتها في Azure (Deploy and manage domain controllers in Azure)

#### الشرح

ما زلنا تحت الهدف 1.1، لكن الـ Domain Controller هنا **VM في Azure (Azure VM)** ضمن شبكة افتراضية (Virtual Network, VNet) متصلة بمركز البيانات. الفكرة الأساسية: الـ Domain Controller في Azure **Domain Controller عادية تماماً** في غابتك، تنسخ وتصادق كأي وحدة أخرى، لكن المنصة تحتها مختلفة، ولذلك تتغير قواعد الشبكة والأقراص والتوقيت والـ Backup والوصول الإداري.

**لماذا نضع Domain Controller في Azure؟** لتخدم أحمال العمل المنقولة إلى Azure محلياً دون أن تعبر كل مصادقة VPN Tunnel، ولتبقى الهوية متاحة إذا انقطع الاتصال بمركز البيانات، ولتكون موقعاً احتياطياً عند الكوارث. والبديل الذي يجب تمييزه في الامتحان هو **Microsoft Entra Domain Services**: خدمة مُدارة تقدم Domain متوافقاً مع LDAP وKerberos وNTLM والـ Group Policy، لكنها **ليست امتداداً لغابتك**؛ لا تملك فيها صلاحية Domain Admins ولا Enterprise Admins، ويُزامن إليها المستخدمون من Microsoft Entra ID باتجاه واحد، ولا تُرقّي فيها Domain Controllers بنفسك. تختارها لتطبيقات قديمة تحتاج Domain في السحابة دون إدارة Domain Controllers، وتختار Domain Controllers في أجهزة Azure الافتراضية عندما تريد امتداد غابتك نفسها.

**المتطلبات الشبكية:**

- **اتصال هجين** بين مركز البيانات وVNet عبر VPN من موقع إلى موقع (Site-to-Site VPN) أو ExpressRoute، مع السماح بـ Ports AD DS بين الطرفين.
- **عنوان IP خاص ثابت**: يُضبط في Azure على Interface الشبكة (NIC) بجعل التخصيص Static، ويبقى نظام التشغيل داخل الجهاز على DHCP. لا تكتب العنوان يدوياً داخل Windows، لأن Azure هو الذي يسلّم العنوان، والتعارض بين الاثنين قد يقطع الجهاز عن الشبكة.
- **إعداد DNS في الشبكة الافتراضية:** تُغيَّر DNS Servers للـ VNet من Default (Azure-provided) إلى *Custom* وتُكتب عناوين الـ Domain Controllers، فيحصل كل جهاز في الشبكة على AD Servers عبر DHCP، ويجب إعادة تشغيل الأجهزة القائمة أو تجديد عنوانها لتلتقط الإعداد. ويمكن لـ DNS Servers على الـ Domain Controllers أن تستخدم خدمة DNS الخاصة بـ Azure محوِّلاً (Forwarder) لحل أسماء الموارد الخاصة في Azure.
- **لا عنوان IP عاماً للـ Domain Controller**، ويضبط مجموعة أمان الشبكة (NSG) لتسمح بحركة AD من الشبكات المعروفة فقط. والوصول الإداري يكون عبر Azure Bastion أو عبر VPN، ويمكن تقليل التعرض بوصول الـ VM في الوقت المناسب (Just-in-time VM access) من Microsoft Defender for Cloud.

**الأقراص:** يُوضع `NTDS.dit` وسجلاته و`SYSVOL` على **قرص بيانات (Data disk)** منفصل إعداد الـ Cache للـ Host فيه **None**، لا على قرص النظام الذي يكون تخزينه الـ Timer Read/Write افتراضياً. السبب أن AD DS يعتمد على أن الكتابة وصلت فعلاً إلى وسيط دائم، والـ Cache للكتابة على الـ Host قد يكسر هذا الضمان ويعرض القاعدة للتلف. ولذلك يُعطى مسار قرص البيانات في معاملات الترقية `-DatabasePath` و`-LogPath` و`-SysvolPath`.

**التوافر:** وحدتان على الأقل في Azure، موزعتان على مناطق توافر (Availability Zones) أو مجموعة توافر (Availability Set)، حتى لا تسقطا معاً في صيانة واحدة.

**التصميم المنطقي:** تُعامل Azure **موقعاً (Site) مستقلاً** في AD: موقع باسم مثل `Azure-WEU`، وSubnet تطابق مدى عناوين الـ VNet، وSite link إلى الموقع الرئيسي بتكلفة وجدول مناسبين. فائدة ذلك أن الـ Clients في Azure يجدون الـ Domain Controller القريبة منهم، وأن النسخ بين المواقع يُضغط ويُجدول، وهو مهم لأن **الحركة الخارجة من Azure (Egress) تُحسب تكلفتها**. وإذا كانت المخاطر الأمنية للبيئة السحابية تقلقك يمكن نشر RODC في Azure بدلاً من وحدة قابلة للكتابة (الموضوع 1.1.c).

**الترقية:** تتم بالأدوات نفسها في 1.1.a: `Install-ADDSDomainController` داخل الجهاز، ويفضل IFM إذا كانت القاعدة كبيرة. ولا تستخدم Sysprep على Domain Controller، ولا تنشئ صورة (Image) من Domain Controller لاستنساخها.

**الإدارة المستمرة:**

- **الـ Backup:** يدعم Azure Backup أجهزة الـ Domain Controllers، وAzure يدعم VM-GenerationID، فعند استعادة الجهاز تكتشف الوحدة التغيير وتحمي نفسها من تراجع USN بإعادة ضبط معرّف الاستدعاء (InvocationID). ومع ذلك تبقى أفضل حماية هي وجود وحدات أخرى سليمة تنسخ منها.
- **التعافي من الكوارث:** Domain Controller دائمة التشغيل في Azure أفضل من تكرار وحدة محلية بـ Azure Site Recovery، لأن الوحدة العاملة تبقى محدثة بالنسخ الطبيعي.
- **التوقيت:** يجب أن تبقى الـ Domain Controllers في Azure ضمن تسلسل توقيت الـ Domain (Domain hierarchy) الذي ينتهي عند محاكي PDC، لا أن يأخذ كل منها التوقيت من Azure Host بشكل مستقل. تحقق بالأمر `w32tm /query /source`.
- **الإيقاف والتكلفة:** إيقاف الجهاز إلى حالة Deallocated يوفر التكلفة، والعنوان الثابت في Azure يضمن عودته بالعنوان نفسه. لكن وحدة متوقفة مدة تتجاوز عمر الشاهد (Tombstone lifetime) لا يجوز إعادتها (الموضوع 1.2.c).

```mermaid
flowchart LR
    subgraph OnPrem["الموقع HQ — 10.0.100.0/24"]
        DC01["DC01 / DC02<br/>RWDC + GC + DNS"]
    end
    subgraph Azure["VNet في Azure — 10.50.0.0/16 (موقع Azure-WEU)"]
        AZDC1["AZ-DC1 — Zone 1<br/>IP ثابت 10.50.1.4"]
        AZDC2["AZ-DC2 — Zone 2<br/>IP ثابت 10.50.1.5"]
        APP["خوادم التطبيقات<br/>DNS = 10.50.1.4, 10.50.1.5"]
    end
    DC01 <-->|"Site-to-Site VPN أو ExpressRoute<br/>رابط موقع HQ-Azure"| AZDC1
    AZDC1 <--> AZDC2
    APP --> AZDC1
```

| البند | الإعداد الموصى به | لماذا |
|---|---|---|
| عنوان IP | Static على NIC في Azure، وDHCP داخل Windows | Azure يسلّم العنوان؛ يتجنب التعارض |
| DNS للـ VNet | Custom: عناوين الـ Domain Controllers | الـ Clients يجدون سجلات SRV للـ Domain |
| قرص NTDS وSYSVOL | قرص بيانات، Host caching = None | حماية سلامة الكتابة في قاعدة AD |
| التوافر | وحدتان في منطقتي توافر مختلفتين | تحمّل سقوط منطقة أو صيانة |
| العنوان العام | لا يوجد؛ الوصول عبر Bastion أو VPN | تقليل سطح الهجوم |
| AD Sites | موقع وSubnet وLink خاص بـ Azure | توجيه الـ Clients وضبط النسخ وتكلفة الحركة |

#### مثال عملي

إنشاء Domain Controller في Azure بـ Azure CLI ثم ترقيتها. المجموعة والشبكة موجودتان مسبقاً، والاتصال الهجين قائم:

```bash
# جهاز بلا عنوان عام، بعنوان خاص ثابت، وقرص بيانات بتخزين مؤقت None
az vm create --resource-group rg-identity --name AZ-DC1 \
  --image MicrosoftWindowsServer:WindowsServer:2025-datacenter-g2:latest \
  --size Standard_D2s_v5 --zone 1 \
  --vnet-name vnet-hub --subnet snet-identity \
  --private-ip-address 10.50.1.4 --public-ip-address "" --nsg "" \
  --data-disk-sizes-gb 32 --data-disk-caching None \
  --admin-username azadmin
# لم نمرر --admin-password، فيطلبها الأمر تفاعلياً

# توجيه DNS للشبكة الافتراضية إلى وحدات التحكم (المحلية أولاً حتى تكتمل ترقية AZ-DC1)
az network vnet update --resource-group rg-identity --name vnet-hub \
  --dns-servers 10.0.100.10 10.50.1.4
```

في AD نجهز الموقع قبل الترقية (من وحدة محلية):

```powershell
New-ADReplicationSite -Name Azure-WEU
New-ADReplicationSubnet -Name 10.50.0.0/16 -Site Azure-WEU
New-ADReplicationSiteLink -Name HQ-Azure -SitesIncluded HQ, Azure-WEU -Cost 100 -ReplicationFrequencyInMinutes 30 -InterSiteTransportProtocol IP
```

ثم داخل AZ-DC1 (عبر Bastion) نهيئ قرص البيانات ونرقّي:

```powershell
Get-Disk | Where-Object PartitionStyle -eq 'RAW' |
    Initialize-Disk -PartitionStyle GPT -PassThru |
    New-Partition -DriveLetter F -UseMaximumSize |
    Format-Volume -FileSystem NTFS -NewFileSystemLabel ADDS
Install-WindowsFeature AD-Domain-Services -IncludeManagementTools
Install-ADDSDomainController -DomainName corp.example.com -SiteName Azure-WEU -InstallDns `
    -DatabasePath F:\NTDS -LogPath F:\NTDS -SysvolPath F:\SYSVOL `
    -Credential (Get-Credential CORP\Administrator) `
    -SafeModeAdministratorPassword (Read-Host -AsSecureString 'DSRM')
```

```text
PS C:\> Get-ADDomainController AZ-DC1 | Format-List Site, IsGlobalCatalog, IPv4Address
Site            : Azure-WEU
IsGlobalCatalog : True
IPv4Address     : 10.50.1.4
```

المخرجات تمثيلية. ومررنا `--nsg ""` حتى لا تُنشأ مجموعة أمان على Interface الجهاز، لأن مجموعة أمان الشبكة (NSG) مربوطة مسبقاً بالـ Subnet `snet-identity`. واسم الصورة وحجم الجهاز أمثلة تختلف بحسب المنطقة والـ Subscription. وبعد اكتمال الترقية نعدّل ترتيب DNS في الـ VNet لتكون وحدات Azure أولاً.

#### الأخطاء الشائعة

- ضبط عنوان ثابت يدوياً داخل Windows بدلاً من Azure، فيفقد الجهاز الاتصال بعد إعادة التشغيل أو النقل.
- ترك قاعدة AD على قرص النظام بتخزين Read/Write المؤقت.
- ترك DNS للـ VNet على الإعداد الافتراضي، فلا تجد الأجهزة المنضمة سجلات الـ Domain وتفشل عملية الانضمام.
- إعطاء الـ Domain Controller عنواناً عاماً وفتح RDP للإنترنت.
- نسيان إنشاء موقع وSubnet لمدى Azure، فيصادق Azure Clients على وحدات بعيدة عبر الـ VPN.
- الخلط بين Microsoft Entra Domain Services وبين Domain Controllers في أجهزة Azure الافتراضية.

#### استكشاف الأعطال

1. **فشل الانضمام أو الترقية:** على الجهاز نفّذ `ipconfig /all` وتأكد أن DNS Servers هي الـ Domain Controllers، ثم `Resolve-DnsName -Type SRV _ldap._tcp.dc._msdcs.corp.example.com`.
2. **الاتصال عبر الـ Tunnel:** `Test-NetConnection 10.0.100.10 -Port 389` ثم الـ Ports 88 و135 و445؛ وافحص قواعد NSG وحالة VPN Gateway في الـ Gateway.
3. **الـ Client يصادق على وحدة بعيدة:** `nltest /dsgetsite` على الـ Client؛ إن لم يظهر `Azure-WEU` فالـ Subnet غير معرفة أو غير مربوطة بالموقع.
4. **النسخ:** `repadmin /showrepl AZ-DC1` و`repadmin /replsummary`.
5. **التوقيت:** `w32tm /query /source` و`w32tm /query /status`؛ فرق يتجاوز خمس دقائق يكسر Kerberos.

#### نقاط مهمة للامتحان

- العنوان الثابت يُضبط على NIC في Azure، ويبقى Windows داخل الجهاز على DHCP.
- قاعدة AD وSYSVOL على قرص بيانات بتخزين مؤقت للـ Host None.
- DNS للـ VNet يُضبط على Custom بعناوين الـ Domain Controllers.
- Azure موقع AD مستقل بـ Subnet وSite Link، لتوجيه الـ Clients وضبط النسخ وتكلفة الحركة الخارجة.
- Microsoft Entra Domain Services Domain مُدار منفصل وليس امتداداً لغابتك، ولا تملك فيه Domain Admins.
- Azure يدعم VM-GenerationID، فاستعادة جهاز Domain Controller من الـ Backup آمنة من تراجع USN.

#### أسئلة مراجعة

1. Domain Controller في Azure فقدت الاتصال بعد إعادة تشغيلها، ووجدت أن المسؤول كتب عنواناً ثابتاً في إعدادات Windows. ما الإصلاح الصحيح؟
   <details><summary>الإجابة</summary>إعادة Windows إلى DHCP وجعل تخصيص العنوان Static على NIC في Azure، لأن Azure هو الذي يسلّم العنوان للجهاز.</details>
2. أين تضع ملفات NTDS وSYSVOL على Domain Controller في Azure ولماذا؟
   <details><summary>الإجابة</summary>على قرص بيانات منفصل إعداد الـ Cache للـ Host فيه None، لأن AD DS يحتاج ضماناً بأن الكتابة وصلت إلى الوسيط الدائم.</details>
3. أجهزة جديدة في VNet لا تستطيع الانضمام إلى الـ Domain رغم أن الـ Domain Controller تعمل. ما السبب الأرجح؟
   <details><summary>الإجابة</summary>DNS Servers للـ VNet ما زالت على الإعداد الافتراضي لـ Azure، فلا تحل الأجهزة سجلات SRV للـ Domain؛ الحل ضبطها على Custom بعناوين الـ Domain Controllers ثم تجديد إعدادات الأجهزة.</details>
4. فريق يريد Domain في السحابة لتطبيق قديم يحتاج LDAP وKerberos، ولا يريد إدارة Domain Controllers أو تحديثها. ما الخيار؟
   <details><summary>الإجابة</summary>Microsoft Entra Domain Services، لأنه Domain مُدار؛ مع العلم أنه ليس امتداداً للـ Forest المحلية ولا يعطي صلاحية Domain Admins.</details>
5. لماذا تنشئ موقعاً خاصاً بـ Azure في Active Directory Sites and Services؟
   <details><summary>الإجابة</summary>ليجد الـ Clients في Azure الـ Domain Controllers القريبة، وليكون النسخ بين Azure والموقع الرئيسي نسخاً بين مواقع مضغوطاً ومجدولاً، فيقل الضغط على الـ Link والحركة الخارجة المدفوعة.</details>

#### اللابات وبنك الأسئلة

- لا يوجد بعد في المستودع Lab مخصص للـ Domain Controllers في Azure؛ أقرب مادة هي [الوحدة 02-01: نشر AD DS](../../../windows-server/02-active-directory/01-adds-deployment/README.md) (جدول الهوية الهجينة) و[الوحدة 02-04: FSMO والمواقع والنسخ](../../../windows-server/02-active-directory/04-fsmo-and-replication/README.md).
- [Lab 02-04-02: تصميم Topology المواقع](../../../windows-server/02-active-directory/04-fsmo-and-replication/labs/win-lab-02-04-02-site-topology-design/README.md) — المستوى المتوسط، ويطبق فكرة الموقع البعيد ورابطه.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/az-802/1.1.b.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).
- أقسام مرتبطة: [1.1.a النشر المحلي](#topic-1.1.a)، و[1.2.b المواقع](#topic-1.2.b).
- Labs إضافية لهذا الموضوع: [WIN 06-01-01](../../../windows-server/06-hybrid-and-azure/01-hybrid-identity/labs/win-lab-06-01-01-azure-dc-foundation/README.md) (أساسي)، [WIN 06-01-02](../../../windows-server/06-hybrid-and-azure/01-hybrid-identity/labs/win-lab-06-01-02-hq-to-azure-dc-extension/README.md) (متوسط)، [WIN 06-01-03](../../../windows-server/06-hybrid-and-azure/01-hybrid-identity/labs/win-lab-06-01-03-azure-rodc-and-site-fault-hunt/README.md) (متقدم).

<a id="topic-1.1.c"></a>
### 1.1.c — نشر وحدات التحكم للقراءة فقط (Deploy Read-Only Domain Controllers (RODCs))

#### الشرح

تحت الهدف 1.1، **الـ Domain Controller للقراءة فقط (Read-Only Domain Controller, RODC)** نوع من الـ Domain Controllers صُمم للمواقع التي لا يمكن ضمان حمايتها المادية، مثل فرع صغير يضع الـ Server في خزانة بلا حراسة، أو بيئة طرفية. الفكرة: إذا سُرق الـ Server أو اختُرق، يجب أن يكون الضرر محدوداً ولا يستطيع المهاجم تعديل الدليل أو سرقة كلمات مرور كل المستخدمين.

**خصائص RODC:**

- **قاعدة بيانات للقراءة فقط:** تحمل نسخة من قسم الـ Domain وأقسام الإعدادات والمخطط، ولا تقبل كتابة مباشرة. أي تطبيق يحاول الكتابة يُحال (Referral) إلى وحدة قابلة للكتابة (RWDC).
- **نسخ أحادي الاتجاه (Unidirectional replication):** تسحب التغييرات من RWDC ولا ترسل شيئاً، فلا يمكن لتعديل خبيث عليها أن ينتشر. ولا تنسخ RODC من RODC أخرى، وتحتاج وحدة قابلة للكتابة تعمل بإصدار Windows Server 2008 أو أحدث في الـ Domain، ويُفضل أن تكون في موقع مجاور عبر Site Link مباشر.
- **تخزين انتقائي لبيانات الاعتماد (Credential caching):** لا تخزن افتراضياً كلمة مرور أي حساب. تحدد **Policy نسخ كلمات المرور (Password Replication Policy, PRP)** الحسابات التي يجوز تخزين أسرارها عليها، وهو موضوع 1.1.d.
- **حساب krbtgt خاص بها:** لكل RODC حساب `krbtgt_<رقم>` تُوقَّع به تذاكر TGT التي تصدرها، فإذا اختُرقت لا يُكشف مفتاح krbtgt الخاص بالـ Domain، وتذاكرها لا تُقبل على وحدات الـ Domain الأخرى كتذاكر صادرة من RWDC.
- **مجموعة السمات المفلترة (RODC Filtered Attribute Set, FAS):** سمات يحددها المسؤول (عادة سمات سرية تضيفها تطبيقات) لا تُنسخ إلى أي RODC.
- **DNS للقراءة فقط:** إذا ثُبت DNS عليها فهي تحمل نسخة للقراءة من المناطق المدمجة في AD، وتحيل طلبات التحديث الديناميكي إلى Server قابل للكتابة، ثم تسحب السجل المحدث.
- **فصل الأدوار الإدارية (Administrator role separation):** يمكن تفويض مستخدم عادي أو مجموعة لإدارة RODC Server محلياً (تحديثات، أقراص، برامج تشغيل) دون أن يصبح Domain Admin.
- **كتالوج عام اختياري للقراءة**، ولا تحمل RODC أي دور FSMO، ولا تكون الوحدة الأولى في Domain.

**التثبيت المرحلي (Staged installation):** في الفروع لا يوجد غالباً مسؤول Domain. لذلك يقسَّم التثبيت إلى مرحلتين: يُنشئ عضو في Domain Admins **حساب RODC مسبقاً** (Pre-create) مع اسم الـ Server وموقعه والمسؤول المفوَّض وPRP Policy الأولية، ثم يربط فني الفرع الـ Server بالحساب بصلاحياته المفوضة فقط. في الـ Interface: *Active Directory Users and Computers* ← النقر الأيمن على OU المسمى *Domain Controllers* ← *Pre-create Read-only Domain Controller account*. وفي PowerShell: `Add-ADDSReadOnlyDomainControllerAccount` ثم `Install-ADDSDomainController -UseExistingAccount` على الـ Server.

**التثبيت المباشر:** من Server Manager باختيار *Read only domain controller (RODC)* في صفحة *Domain Controller Options*، أو `Install-ADDSDomainController -ReadOnlyReplica` مع `-SiteName`. ويُفضل Server Core لتقليل سطح الهجوم، مع BitLocker على الأقراص لأن الخطر الرئيسي هو السرقة المادية.

**متطلبات تاريخية:** في الـ Forests القديمة كان يلزم تشغيل `adprep /rodcprep` لتحديث أذونات أقسام DNS؛ أما في البيئات الحديثة فيتولى معالج الترقية التحضير تلقائياً. ويتطلب RODC مستوى وظيفياً للـ Forest لا يقل عن Windows Server 2003، وهو متحقق في أي Forest حديثة.

**متى لا تختار RODC؟** إذا كان في الفرع تطبيق يكتب في AD كثيراً، أو كان الموقع محمياً مادياً جيداً ويحتاج أداء وحدة كاملة. وتطبيقات قديمة قد لا تتعامل مع الإحالة إلى RWDC.

| المقارنة | RWDC | RODC |
|---|---|---|
| الكتابة في الدليل | نعم | لا؛ إحالة إلى RWDC |
| اتجاه النسخ | في الاتجاهين | إلى الداخل فقط |
| تخزين كلمات المرور | كل الحسابات | حسب PRP فقط |
| حساب krbtgt | المشترك للـ Domain | `krbtgt_<رقم>` خاص |
| أدوار FSMO | ممكنة | غير ممكنة |
| مسؤول محلي غير Domain Admin | لا | نعم (فصل الأدوار) |
| مناطق DNS | قابلة للكتابة | للقراءة فقط |

```mermaid
sequenceDiagram
    participant DA as Domain Admin (HQ)
    participant AD as RWDC (HQ)
    participant T as فني الفرع (GG-BR1-RODC-Admins)
    participant S as خادم BR1-RODC1
    DA->>AD: Add-ADDSReadOnlyDomainControllerAccount (الاسم، الموقع، المفوَّض، PRP)
    AD-->>AD: إنشاء حساب الحاسوب وkrbtgt_xxxxx غير مكتمل
    T->>S: Install-WindowsFeature AD-Domain-Services
    T->>S: Install-ADDSDomainController -UseExistingAccount
    S->>AD: نسخ أحادي الاتجاه للأقسام (بدون أسرار)
    S-->>T: إعادة إقلاع كـ RODC، و T مسؤول محلي فقط
```

#### مثال عملي

المرحلة الأولى، في المقر الرئيسي بحساب Domain Admin:

```powershell
Add-ADDSReadOnlyDomainControllerAccount -DomainControllerAccountName BR1-RODC1 `
    -DomainName corp.example.com -SiteName BR1 -InstallDns `
    -DelegatedAdministratorAccountName 'CORP\GG-BR1-RODC-Admins' `
    -AllowPasswordReplicationAccountName 'CORP\GG-BR1-Staff', 'CORP\GG-BR1-Computers'
```

المرحلة الثانية، على الـ Server في الفرع بحساب عضو في `GG-BR1-RODC-Admins` (اسم الـ Server يجب أن يطابق الحساب المنشأ):

```powershell
Install-WindowsFeature AD-Domain-Services -IncludeManagementTools
Install-ADDSDomainController -DomainName corp.example.com -UseExistingAccount `
    -Credential (Get-Credential CORP\br1tech) `
    -SafeModeAdministratorPassword (Read-Host -AsSecureString 'DSRM')
```

التحقق من المقر:

```text
PS C:\> Get-ADDomainController BR1-RODC1 | Format-List Name, Site, IsReadOnly, IsGlobalCatalog
Name            : BR1-RODC1
Site            : BR1
IsReadOnly      : True
IsGlobalCatalog : True

PS C:\> repadmin /showrepl BR1-RODC1
BR1\BR1-RODC1
DSA Options: IS_GC DISABLE_OUTBOUND_REPL IS_RODC
...
DC=corp,DC=example,DC=com
    HQ\DC02 via RPC
        Last attempt @ 2026-12-22 09:14:03 was successful.
```

المخرجات تمثيلية. لاحظ الخيارين `DISABLE_OUTBOUND_REPL` و`IS_RODC` اللذين يؤكدان أن الوحدة لا ترسل تغييرات. ولإضافة سمة إلى مجموعة السمات المفلترة يُضبط البت `0x200` في `searchFlags` على تعريف السمة في المخطط، وهو تغيير في المخطط يحتاج Schema Admins ويُختبر أولاً في بيئة معملية.

#### الأخطاء الشائعة

- جعل فني الفرع عضواً في Domain Admins لكي يثبت RODC، بدلاً من التثبيت المرحلي والتفويض.
- محاولة ترقية Server باسم مختلف عن الحساب المنشأ مسبقاً، فلا يُطابق الحساب.
- عدم وجود RWDC بإصدار 2008 أو أحدث يمكن الوصول إليه من موقع الفرع عبر الـ Site Link.
- توقع أن RODC تقبل تحديثات DNS الديناميكية أو تعديلات LDAP مباشرة.
- الظن أن مجموعة السمات المفلترة (FAS) تحمي السمة على الـ Domain Controllers القابلة للكتابة أيضاً؛ هي تمنع نسخها إلى RODC فقط.
- نشر RODC دون BitLocker أو Server Core في موقع ضعيف الحماية، فتضيع فائدة التصميم.

#### استكشاف الأعطال

1. **فشل الربط بالحساب المنشأ:** تأكد من تطابق اسم الـ Server ومن أن المستخدم عضو في المجموعة المفوضة على كائن الحساب (*Managed By*).
2. **النسخ:** `repadmin /showrepl BR1-RODC1` يجب أن يظهر شركاء وارد فقط ونجاحاً لكل قسم؛ وافحص الـ Ports إلى RWDC.
3. **تسجيل دخول بطيء في الفرع عند انقطاع WAN:** الحسابات غير المخزنة على RODC تحتاج RWDC؛ راجع PRP (الموضوع 1.1.d).
4. **تحديثات DNS:** إذا لم يظهر سجل جهاز جديد على RODC بسرعة، تحقق من أنه سُجل على Server قابل للكتابة ثم انتظر النسخ.
5. **سجلات الترقية** في `%windir%\debug\dcpromo.log` كما في أي وحدة.

#### نقاط مهمة للامتحان

- RODC: قاعدة للقراءة، نسخ وارد فقط، لا أسرار افتراضياً، krbtgt خاص، DNS للقراءة، وفصل الأدوار الإدارية.
- التثبيت المرحلي: `Add-ADDSReadOnlyDomainControllerAccount` ثم `Install-ADDSDomainController -UseExistingAccount`، أو *Pre-create Read-only Domain Controller account* في ADUC.
- تحتاج RODC وحدة قابلة للكتابة بإصدار 2008 أو أحدث، ولا تنسخ من RODC أخرى، ولا تحمل أدوار FSMO.
- مجموعة السمات المفلترة (FAS) تمنع نسخ سمات محددة إلى كل RODC.
- `-ReadOnlyReplica` هو معامل الترقية المباشرة إلى RODC.

#### أسئلة مراجعة

1. فرع بلا موظف تقنية معلومات ثابت، وتريد أن يثبت فني متعاقد RODC دون منحه صلاحيات الـ Domain. كيف؟
   <details><summary>الإجابة</summary>تثبيت مرحلي: ينشئ Domain Admin حساب RODC مسبقاً ويفوض مجموعة الفني مسؤولاً للـ Server، ثم ينفذ الفني `Install-ADDSDomainController -UseExistingAccount` بصلاحياته المفوضة فقط.</details>
2. تطبيق في الفرع يعدّل سمة على كائنات المستخدمين، ووُضعت RODC في الفرع. ماذا يحدث لطلبات الكتابة؟
   <details><summary>الإجابة</summary>ترفض RODC الكتابة المباشرة وتحيل الطلب إلى RWDC؛ إن لم يدعم التطبيق الإحالة أو انقطع الـ Link فستفشل الكتابة، وقد لا تكون RODC مناسبة لهذا الفرع.</details>
3. سُرق RODC Server. لماذا يبقى مفتاح krbtgt الخاص بالـ Domain آمناً؟
   <details><summary>الإجابة</summary>لأن RODC توقّع تذاكرها بحساب `krbtgt_<رقم>` خاص بها، ولا تحمل سر krbtgt الخاص بالـ Domain.</details>
4. ما معنى الخيار `DISABLE_OUTBOUND_REPL` في مخرجات `repadmin /showrepl`؟
   <details><summary>الإجابة</summary>أن الوحدة لا ترسل تغييرات إلى غيرها، وهو من سمات RODC ذات النسخ أحادي الاتجاه.</details>
5. تطبيق يخزن رمزاً سرياً في سمة مخصصة على حسابات المستخدمين. كيف تمنع وصوله إلى كل RODC؟
   <details><summary>الإجابة</summary>بإضافة السمة إلى مجموعة السمات المفلترة لـ RODC (تعيين البت `0x200` في `searchFlags` لتعريفها في المخطط)، فلا تُنسخ إلى أي RODC.</details>

#### اللابات وبنك الأسئلة

- [Lab 02-01-02: موقع فرع مع RODC مرحلي وPolicy نسخ كلمات المرور وتفويض إدارة RODC](../../../windows-server/02-active-directory/01-adds-deployment/labs/win-lab-02-01-02-branch-rodc-prp/README.md) — المستوى المتوسط.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/az-802/1.1.c.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).
- [الوحدة 02-01: نشر خدمات Domain Active Directory](../../../windows-server/02-active-directory/01-adds-deployment/README.md) للشرح بالإنجليزية.
- أقسام مرتبطة: [1.1.d أمان الحسابات على RODC](#topic-1.1.d)، و[1.2.b المواقع](#topic-1.2.b).
- Labs إضافية لهذا الموضوع: [WIN 02-01-04](../../../windows-server/02-active-directory/01-adds-deployment/labs/win-lab-02-01-04-rodc-install-and-prp-basics/README.md) (أساسي)، [WIN 06-01-03](../../../windows-server/06-hybrid-and-azure/01-hybrid-identity/labs/win-lab-06-01-03-azure-rodc-and-site-fault-hunt/README.md) (متقدم).

<a id="topic-1.1.d"></a>
### 1.1.d — إدارة أمان الحسابات على RODC (Manage account security on an RODC)

#### الشرح

تحت الهدف 1.1، بعد نشر RODC (الموضوع 1.1.c) يبقى السؤال الأهم: **كلمات مرور من يجوز أن تُخزن على هذا الـ Server؟** الإجابة تحددها **Policy نسخ كلمات المرور (Password Replication Policy, PRP)**. والقاعدة التصميمية: خزّن على RODC أسرار من يعمل في الفرع فقط (مستخدمين وحواسيب)، لكي يستطيعوا الدخول عند انقطاع WAN Link، ولا تخزن أبداً أسرار الحسابات المميزة، لأن سرقة الـ Server تكشف كل ما خُزن عليه.

**كيف يعمل التخزين:** يصل مستخدم الفرع إلى RODC للمصادقة. إن كانت كلمة مروره مخزنة صادقته RODC محلياً. وإلا تحيل RODC الطلب إلى وحدة قابلة للكتابة (RWDC) التي تصادقه، ثم تطلب RODC نسخ سره، فتفحص RWDC PRP Policy: إن كان مسموحاً نُسخ السر إلى RODC لتستخدمه في المرات القادمة، وإن لم يكن بقي المستخدم معتمداً على RWDC في كل مرة. وتُسجَّل RODC الحسابات التي صادقت عبرها حتى لو لم تُخزن أسرارها.

**مكونات الـ Policy:**

- **قائمة السماح (Allowed list):** مخزنة في السمة `msDS-RevealOnDemandGroup` على كائن حساب RODC. افتراضياً تحتوي المجموعة المحلية للـ Domain **Allowed RODC Password Replication Group**، وهي فارغة عند إنشاء الـ Domain.
- **قائمة المنع (Denied list):** في السمة `msDS-NeverRevealGroup`. افتراضياً تحتوي **Denied RODC Password Replication Group** والمجموعات المضمنة Account Operators وServer Operators وBackup Operators وAdministrators. ومجموعة Denied RODC Password Replication Group تضم افتراضياً Domain Admins وEnterprise Admins وSchema Admins وCert Publishers وGroup Policy Creator Owners وDomain Controllers وRead-only Domain Controllers وحساب krbtgt.
- **المنع يغلب السماح:** إذا كان الحساب في القائمتين معاً فلا يُخزن. والحساب غير الموجود في أي منهما لا يُخزن أيضاً (منع ضمني).
- **قوائم التقارير:** السمة `msDS-RevealedList` تحمل الحسابات المخزنة أسرارها فعلاً، و`msDS-AuthenticatedToAccountlist` الحسابات التي صادقت عبر RODC. وتظهران في الـ Interface تحت *Advanced* في تبويب PRP.

**التصميم الموصى به:** مجموعة لكل فرع للمستخدمين وأخرى لحواسيبهم، تُضاف إلى قائمة السماح الخاصة بـ RODC ذلك الفرع فقط (لا إلى Allowed RODC Password Replication Group العامة التي تنطبق على كل RODC). ولا تنس **حسابات الحواسيب**: المستخدم المخزن سره لا يستطيع الدخول دون الاتصال بـ RWDC إن لم يكن حساب حاسوبه مخزناً أيضاً. ويمكن **تعبئة الكلمات مسبقاً (Prepopulate)** قبل افتتاح الفرع أو قبل انقطاع متوقع.

**فصل الأدوار الإدارية (Administrator role separation):** جزء من أمان الحسابات على RODC هو ألا يحتاج من يدير الـ Server إلى حساب مميز. المجموعة المحددة في *Managed By* على كائن RODC تصبح مسؤولة محلياً على الـ Server فقط. ويمكن أيضاً إدارة الأدوار المحلية بالأداة `dsmgmt` من سياق `local roles`. والمسؤول المحلي هنا لا يملك أي صلاحية على الدليل نفسه.

**الاستجابة لاختراق RODC أو سرقته:** احذف حساب الحاسوب الخاص بها من OU المسمى *Domain Controllers* في ADUC. يعرض الحذف خيارات لإعادة تعيين كلمات مرور حسابات المستخدمين المخزنة على هذه الوحدة، وإعادة تعيين كلمات مرور حسابات الحواسيب المخزنة، وتصدير قائمة الحسابات المخزنة إلى ملف. ويُحذف معها حساب `krbtgt_<رقم>` الخاص بها، فتبطل التذاكر التي أصدرتها. التصدير مهم لإبلاغ المستخدمين المتأثرين، لأن إعادة التعيين تجعل كلمات مرورهم القديمة غير صالحة. وانتبه إلى أن إعادة تعيين كلمات مرور حسابات الحواسيب تقطع قناتها الآمنة مع الـ Domain، فيلزم إعادة ضمها أو إصلاح القناة (`Test-ComputerSecureChannel -Repair`).

```mermaid
flowchart TD
    A["مستخدم يسجل الدخول عبر BR1-RODC1"] --> B{"سره مخزن على RODC؟"}
    B -- "نعم" --> C["مصادقة محلية حتى مع انقطاع WAN"]
    B -- "لا" --> D["إحالة إلى RWDC للمصادقة"]
    D --> E{"PRP: في قائمة المنع؟"}
    E -- "نعم" --> F["لا يُخزن أبداً"]
    E -- "لا" --> G{"في قائمة السماح؟"}
    G -- "نعم" --> H["يُنسخ السر إلى RODC ويُضاف إلى msDS-RevealedList"]
    G -- "لا" --> I["منع ضمني: يُسجل في AuthenticatedToAccountlist فقط"]
```

#### مثال عملي

ضبط PRP لوحدة الفرع BR1-RODC1 وتعبئة الحسابات مسبقاً ومراجعة الاستخدام:

```powershell
# عرض السياسة الحالية
Get-ADDomainControllerPasswordReplicationPolicy -Identity BR1-RODC1 -Allowed | Select-Object Name
Get-ADDomainControllerPasswordReplicationPolicy -Identity BR1-RODC1 -Denied  | Select-Object Name

# السماح لمستخدمي الفرع وحواسيبه، ومنع مجموعة الإدارة صراحة
Add-ADDomainControllerPasswordReplicationPolicy -Identity BR1-RODC1 -AllowedList 'GG-BR1-Staff', 'GG-BR1-Computers'
Add-ADDomainControllerPasswordReplicationPolicy -Identity BR1-RODC1 -DeniedList 'GG-Tier0-Admins'

# ماذا ستقرر السياسة لحساب معين؟ (Allow أو DenyExplicit أو DenyImplicit أو Unknown)
Get-ADAccountResultantPasswordReplicationPolicy -Identity 'salma.nasser' -DomainController BR1-RODC1

# تعبئة مسبقة لسر مستخدم من وحدة قابلة للكتابة
repadmin /rodcpwdrepl BR1-RODC1 DC02.corp.example.com "CN=Salma Nasser,OU=BR1,OU=Users,OU=Corp,DC=corp,DC=example,DC=com"

# من خُزنت أسراره، ومن صادق عبر الوحدة؟
Get-ADDomainControllerPasswordReplicationPolicyUsage -Identity BR1-RODC1 -RevealedAccounts | Select-Object Name
Get-ADDomainControllerPasswordReplicationPolicyUsage -Identity BR1-RODC1 -AuthenticatedAccounts | Select-Object Name
```

```text
Name
----
Allowed RODC Password Replication Group
GG-BR1-Staff
GG-BR1-Computers

Allow

Name
----
salma.nasser
BR1-PC07$
```

المخرجات تمثيلية ومختصرة. وفي الـ Interface: *Active Directory Users and Computers* ← *Domain Controllers* ← خصائص BR1-RODC1 ← تبويب *Password Replication Policy* ← *Advanced*، وفيه القائمتان *Accounts whose passwords are stored on this Read-only Domain Controller* و*Accounts that have been authenticated to this Read-only Domain Controller*، وزر *Prepopulate Passwords*.

لو اختُرقت الوحدة: نصدّر أولاً قائمة الحسابات المخزنة بالأمر السابق، ثم نحذف كائن BR1-RODC1 من ADUC ونختار إعادة تعيين كلمات مرور المستخدمين والحواسيب المخزنة وتصدير القائمة، ثم ننظف سجلات DNS للوحدة ونبلغ المستخدمين.

#### الأخطاء الشائعة

- إضافة Domain Users إلى قائمة السماح لتسهيل الدخول، فتصبح سرقة الـ Server سرقة لأسرار كل الـ Domain.
- إضافة مجموعة الفرع إلى Allowed RODC Password Replication Group العامة بدلاً من قائمة RODC الفرع، فتُخزن أسرارهم على كل RODC في الـ Domain.
- تخزين أسرار المستخدمين دون حواسيبهم، فيفشل الدخول دون اتصال.
- الظن أن إضافة حساب إلى قائمة السماح تنسخ سره فوراً؛ النسخ يتم عند أول مصادقة أو بالتعبئة المسبقة.
- جعل مسؤول الفرع عضواً في Administrators للـ Domain بدلاً من استخدام *Managed By*.
- حذف RODC مخترقة دون اختيار إعادة تعيين كلمات المرور المخزنة.

#### استكشاف الأعطال

1. **مستخدم لا يدخل عند انقطاع WAN:** `Get-ADAccountResultantPasswordReplicationPolicy` لحسابه وحاسوبه؛ ثم تحقق من `-RevealedAccounts`. إن لم يكن مخزناً فعبّئه مسبقاً.
2. **التعبئة المسبقة تفشل:** غالباً لأن الحساب أو إحدى مجموعاته في قائمة المنع (المنع يغلب)، أو لأن الحساب غير مسموح أصلاً.
3. **حساب مميز ظهر في قائمة المخزنين:** راجع عضوياته المتداخلة وأضف مجموعته إلى قائمة المنع، ثم أعد تعيين كلمة مروره لأن سره صار على الـ Server.
4. **المسؤول المفوض لا يستطيع إدارة الـ Server:** تحقق من *Managed By* على كائن RODC، أو من الأدوار المحلية في `dsmgmt`.

#### نقاط مهمة للامتحان

- قائمة المنع تغلب قائمة السماح، والحساب غير المذكور في أي منهما لا يُخزن.
- Denied RODC Password Replication Group تضم افتراضياً Domain Admins وEnterprise Admins وSchema Admins وkrbtgt وغيرها، وAllowed RODC Password Replication Group فارغة.
- خزّن أسرار مستخدمي الفرع **وحواسيبهم** معاً.
- Prepopulate من الـ Interface أو `repadmin /rodcpwdrepl`، ومراجعة الاستخدام بـ `Get-ADDomainControllerPasswordReplicationPolicyUsage`.
- عند الاختراق: احذف كائن RODC واختر إعادة تعيين كلمات المرور المخزنة وتصدير القائمة؛ فيُحذف معه حساب krbtgt الخاص بها.

#### أسئلة مراجعة

1. مستخدم في Allowed RODC Password Replication Group وفي مجموعة عضو في Denied RODC Password Replication Group. هل يُخزن سره؟
   <details><summary>الإجابة</summary>لا، لأن المنع يغلب السماح دائماً في PRP.</details>
2. موظفو فرع يُخزن سرهم على RODC، ومع ذلك لا يستطيعون الدخول عند انقطاع WAN. ما السبب الأرجح؟
   <details><summary>الإجابة</summary>حسابات حواسيبهم غير مخزنة على RODC، فلا يستطيع الحاسوب إقامة قناته الآمنة والمصادقة دون RWDC؛ أضف مجموعة حواسيب الفرع إلى قائمة السماح وعبّئها مسبقاً.</details>
3. كيف تعرف أي حسابات خُزنت أسرارها على RODC قبل أن تحذفها بعد سرقة الـ Server؟
   <details><summary>الإجابة</summary>من `Get-ADDomainControllerPasswordReplicationPolicyUsage -RevealedAccounts` أو قائمة الحسابات المخزنة في تبويب PRP المتقدم، كما يعرض حذف الكائن في ADUC خيار تصدير القائمة إلى ملف.</details>
4. فني الفرع يحتاج تثبيت برامج تشغيل على RODC Server فقط. كيف تمنحه ذلك بأقل صلاحية؟
   <details><summary>الإجابة</summary>بفصل الأدوار الإدارية: ضع مجموعته في *Managed By* على كائن RODC (أو أضفه دوراً محلياً بالأداة `dsmgmt`)، فيصبح مسؤولاً محلياً على الـ Server وحده دون أي صلاحية على الـ Domain.</details>
5. ما الفرق بين القائمتين *stored* و*authenticated* في تبويب PRP المتقدم؟
   <details><summary>الإجابة</summary>الأولى الحسابات التي خُزنت أسرارها فعلاً على RODC، والثانية كل الحسابات التي صادقت عبر RODC سواء خُزنت أسرارها أم لا، وهي مفيدة لاكتشاف من يجب إضافته إلى قائمة السماح.</details>

#### اللابات وبنك الأسئلة

- [Lab 02-01-02: موقع فرع مع RODC مرحلي وPolicy نسخ كلمات المرور وتفويض إدارة RODC](../../../windows-server/02-active-directory/01-adds-deployment/labs/win-lab-02-01-02-branch-rodc-prp/README.md) — المستوى المتوسط.
- بنك الأسئلة: [23 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/az-802/1.1.d.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).
- [الوحدة 02-01: نشر خدمات Domain Active Directory](../../../windows-server/02-active-directory/01-adds-deployment/README.md) للشرح بالإنجليزية.
- أقسام مرتبطة: [1.1.c نشر RODC](#topic-1.1.c)، و[الفصل 6: تأمين البنية](06-security.md) لحماية الحسابات المميزة.
- Labs إضافية لهذا الموضوع: [WIN 02-01-04](../../../windows-server/02-active-directory/01-adds-deployment/labs/win-lab-02-01-04-rodc-install-and-prp-basics/README.md) (أساسي)، [WIN 06-01-03](../../../windows-server/06-hybrid-and-azure/01-hybrid-identity/labs/win-lab-06-01-03-azure-rodc-and-site-fault-hunt/README.md) (متقدم).

<a id="topic-1.1.e"></a>
### 1.1.e — إدارة أدوار FSMO واستكشاف أعطالها (Manage and troubleshoot Flexible Single-Master Operations (FSMO) roles)

#### الشرح

تحت الهدف 1.1: نسخ AD DS متعدد السادة (Multi-master)؛ أي وحدة قابلة للكتابة تقبل التغيير. لكن بعض العمليات لا تحتمل أن تنفذها وحدتان في الوقت نفسه، فتُسند كل واحدة منها إلى **مالك واحد** يسمى **مالك دور العمليات الرئيسية المفردة المرنة (Flexible Single-Master Operations, FSMO)** أو «سيد العمليات» (Operations master). و«مرنة» لأن الدور يمكن نقله بين الوحدات.

**الأدوار الخمسة:**

| الدور | النطاق | العدد في Forest من 3 Domains | وظيفته |
|---|---|---|---|
| سيد المخطط (Schema master) | الـ Forest | 1 | الوحيد الذي يقبل تعديل المخطط، مثل `adprep /forestprep` أو توسيع مخطط تطبيق |
| سيد تسمية الـ Domains (Domain naming master) | الـ Forest | 1 | إضافة الـ Domains وحذفها وأقسام التطبيقات |
| سيد RID (RID master) | الـ Domain | 3 | يوزع كتل معرّفات نسبية (RID) على الوحدات لإنشاء SIDs فريدة |
| محاكي PDC (PDC emulator) | الـ Domain | 3 | مصدر التوقيت، وتغييرات كلمات المرور، وقفل الحسابات، وتحرير GPO افتراضياً |
| سيد البنية التحتية (Infrastructure master) | الـ Domain | 3 | تحديث مراجع الكائنات من Domains أخرى |

**تفاصيل يجب فهمها:**

- **سيد RID:** كل كائن أمان (مستخدم، مجموعة، حاسوب) يحمل SID مكوناً من SID الـ Domain ومعرّف نسبي (RID). يعطي سيد RID كل وحدة كتلة من 500 معرّف افتراضياً، وتطلب الوحدة كتلة جديدة عندما تستهلك نصف كتلتها تقريباً. إذا غاب سيد RID مدة قصيرة تستمر الوحدات في الإنشاء من كتلها، وإذا طال الغياب تنفد الكتل ويفشل إنشاء الكائنات.
- **محاكي PDC:** أهم دور يومياً. محاكي PDC لـ Root Domain الـ Forest هو **مصدر التوقيت الموثوق** لكل الـ Forest، ويجب ضبطه على مصدر NTP خارجي موثوق. تُنسخ تغييرات كلمات المرور إليه بأولوية، فإذا فشلت مصادقة على وحدة بكلمة مرور خاطئة تسأل الوحدة محاكي PDC قبل الرفض النهائي، ويعالج قفل الحسابات. وتفتح GPMC الـ Group Policy على محاكي PDC افتراضياً لتجنب تعارض التعديل.
- **سيد البنية التحتية:** يحدّث الكائنات الوهمية (Phantoms) التي تمثل أعضاء من Domains أخرى. لا يُوضع على وحدة كتالوج عام في Forest متعددة الـ Domains، **إلا** إذا كانت كل الوحدات كتالوجات عامة، أو كانت الـ Forest أحادية الـ Domain، أو كانت سلة المحذوفات (AD Recycle Bin) مفعلة، ففي هذه الحالات لا يهم موضعه.
- **أدوار الـ Forest** في الـ Root Domain، ويُفضل وضع سيد المخطط وسيد التسمية معاً على وحدة واحدة محمية.

**النقل والاستيلاء:**

- **النقل (Transfer):** عملية منظمة والمالك الحالي يعمل؛ يتزامن المالكان ثم ينتقل الدور دون فقد. يُستخدم للصيانة أو قبل الإنزال.
- **الاستيلاء (Seize):** عندما يكون المالك معطلاً **دائماً**. تأخذ الوحدة الجديدة الدور دون موافقة المالك. بعد الاستيلاء على سيد RID أو المخطط أو التسمية **لا يجوز** إعادة المالك القديم إلى الشبكة أبداً؛ يُعاد بناؤه وحدةً جديدة بعد تنظيف بياناته الوصفية. أما محاكي PDC وسيد البنية التحتية فأثر عودتهما أخف، لكن الممارسة الآمنة واحدة: لا تُعِد وحدة استُولي على أدوارها دون إنزالها وإعادة بنائها.
- **قاعدة القرار:** انقطاع ساعات لا يبرر الاستيلاء غالباً؛ غياب محاكي PDC يُحس سريعاً (توقيت، قفل حسابات)، وغياب سيد RID يُحس عند نفاد الكتل، وغياب أدوار الـ Forest لا يُحس إلا عند تعديل المخطط أو إضافة Domain.

**الأدوات:** `netdom query fsmo` للعرض السريع، و`Get-ADDomain` و`Get-ADForest`. وفي الـ Interface: *Active Directory Users and Computers* ← النقر الأيمن على الـ Domain ← *Operations Masters* (RID وPDC وInfrastructure)، و*Active Directory Domains and Trusts* ← *Operations Master* (سيد التسمية)، وأداة *Active Directory Schema* بعد تسجيل `schmmgmt.dll` (سيد المخطط). وللنقل والاستيلاء الأمر `Move-ADDirectoryServerOperationMasterRole`، ومع `-Force` يصبح استيلاءً، أو أداة `ntdsutil` من سياق `roles`. ويمكن الإشارة إلى الأدوار بالأرقام: 0 محاكي PDC، و1 سيد RID، و2 سيد البنية التحتية، و3 سيد المخطط، و4 سيد التسمية.

```mermaid
flowchart TD
    A["مالك دور FSMO لا يستجيب"] --> B{"هل سيعود خلال مدة مقبولة؟"}
    B -- "نعم" --> C["انتظر وأصلح؛ الأدوار لا تُستخدم كل لحظة"]
    B -- "لا، فشل دائم" --> D["Move-ADDirectoryServerOperationMasterRole -Force<br/>على وحدة محدثة النسخ"]
    D --> E["تنظيف البيانات الوصفية + DNS"]
    E --> F["لا تُعِد المالك القديم؛ أعد بناءه"]
    A --> G{"صيانة مخططة؟"}
    G -- "نعم" --> H["نقل منظم بلا -Force قبل الإيقاف"]
```

#### مثال عملي

عرض الأدوار، ثم نقل أدوار الـ Domain إلى DC02 قبل صيانة DC01، ثم ضبط التوقيت على المالك الجديد لمحاكي PDC:

```text
PS C:\> netdom query fsmo
Schema master               DC01.corp.example.com
Domain naming master        DC01.corp.example.com
PDC                         DC01.corp.example.com
RID pool manager            DC01.corp.example.com
Infrastructure master       DC01.corp.example.com
The command completed successfully.
```

```powershell
Move-ADDirectoryServerOperationMasterRole -Identity DC02 `
    -OperationMasterRole PDCEmulator, RIDMaster, InfrastructureMaster

# DC02 أصبح محاكي PDC لمجال الجذر: يأخذ التوقيت من مصدر خارجي
w32tm /config /manualpeerlist:"ntp1.example.net ntp2.example.net" /syncfromflags:manual /reliable:yes /update
Restart-Service w32time
# على DC01: يعود إلى تسلسل المجال
w32tm /config /syncfromflags:domhier /reliable:no /update

Get-ADDomain | Format-List PDCEmulator, RIDMaster, InfrastructureMaster
```

```text
PDCEmulator          : DC02.corp.example.com
RIDMaster            : DC02.corp.example.com
InfrastructureMaster : DC02.corp.example.com
```

سيناريو كارثي: احترق DC01 وهو يحمل دوري الـ Forest. على DC02 بعد التأكد من أنه محدث النسخ:

```powershell
Move-ADDirectoryServerOperationMasterRole -Identity DC02 -OperationMasterRole SchemaMaster, DomainNamingMaster -Force
```

والبديل بأداة ntdsutil:

```text
ntdsutil
ntdsutil: roles
fsmo maintenance: connections
server connections: connect to server DC02
server connections: quit
fsmo maintenance: seize schema master
fsmo maintenance: seize naming master
fsmo maintenance: quit
ntdsutil: quit
```

المخرجات تمثيلية. تحاول `ntdsutil` النقل المنظم أولاً ثم تستولي إن لم يرد المالك. بعدها ننظف البيانات الوصفية لـ DC01 وسجلاته في DNS ولا نعيده إلى الشبكة.

#### الأخطاء الشائعة

- الاستيلاء على دور بسبب انقطاع قصير، ثم عودة المالك القديم فيوجد مالكان للدور نفسه.
- نقل محاكي PDC دون إعادة ضبط مصدر التوقيت على المالكين الجديد والقديم، فتنجرف ساعة الـ Forest.
- وضع سيد البنية التحتية على كتالوج عام في Forest متعددة الـ Domains لا تكون كل وحداتها كتالوجات عامة ولا تفعّل سلة المحذوفات.
- الاستيلاء على وحدة نسخها متأخر، فتضيع تغييرات أو تتكرر معرّفات.
- إنزال وحدة تحمل أدواراً دون نقلها أولاً.

#### استكشاف الأعطال

1. **من يملك الأدوار وهل يعرفه الجميع؟** `netdom query fsmo` على أكثر من وحدة، و`dcdiag /test:knowsofroleholders` و`dcdiag /test:fsmocheck`.
2. **فشل إنشاء المستخدمين أو الحواسيب:** `dcdiag /test:ridmanager /v` لعرض كتلة RID الحالية والتالية، وتحقق من الوصول إلى سيد RID.
3. **فشل تعديل المخطط أو `adprep /forestprep`:** يجب تنفيذه بحساب Schema Admins والوصول إلى سيد المخطط.
4. **انجراف التوقيت:** `w32tm /query /source` على محاكي PDC للـ Root Domain؛ يجب ألا يكون `Local CMOS Clock`.
5. **مرجع دور يشير إلى وحدة محذوفة:** انقل الدور أو استولِ عليه إلى وحدة حية، ثم تحقق بالأمر `netdom query fsmo` مرة أخرى.

#### نقاط مهمة للامتحان

- دوران على مستوى الـ Forest (المخطط والتسمية)، وثلاثة على مستوى كل Domain (RID وPDC والبنية التحتية).
- محاكي PDC للـ Root Domain مصدر توقيت الـ Forest، ويعالج كلمات المرور والقفل، وGPMC تحرر عليه افتراضياً.
- النقل للمالك العامل، والاستيلاء (`-Force` أو `seize` في ntdsutil) للمالك المعطل دائماً، ولا يعود المالك القديم بعد الاستيلاء.
- سيد البنية التحتية لا يُوضع على GC إلا إذا كانت كل الوحدات GC أو الـ Forest أحادية الـ Domain أو سلة المحذوفات مفعلة.
- العرض: `netdom query fsmo` و`Get-ADDomain` و`Get-ADForest`؛ والـ Interfaces: ADUC، وDomains and Trusts، وأداة Schema.

#### أسئلة مراجعة

1. Forest فيها Root Domain واثنان من الـ Domains فرعيان. كم مالك دور FSMO في المجموع؟
   <details><summary>الإجابة</summary>11: دوران للـ Forest كلها، وثلاثة أدوار لكل Domain من المجالات الثلاثة (2 + 3×3).</details>
2. المستخدمون يشكون من أن تغيير كلمة المرور لا يعمل فوراً على كل الفروع، وأن قفل الحسابات لا يعمل بانتظام، والساعات منجرفة. أي دور تفحصه؟
   <details><summary>الإجابة</summary>محاكي PDC، لأنه يستقبل تغييرات كلمات المرور بأولوية ويعالج القفل ويكون مصدر التوقيت.</details>
3. مالك سيد RID معطل منذ ساعتين ويُتوقع إصلاحه اليوم. هل تستولي على الدور؟
   <details><summary>الإجابة</summary>لا، لأن الوحدات تستمر في الإنشاء من كتل RID المتبقية لديها، والاستيلاء يمنع عودة المالك القديم ويتطلب إعادة بنائه.</details>
4. استوليت على دور المخطط من DC01 المعطل، ثم أصلح فريق الأجهزة DC01. ماذا تفعل؟
   <details><summary>الإجابة</summary>لا تعيده إلى الشبكة بحالته؛ امسح نظامه أو أعد تثبيته، وتأكد من تنظيف بياناته الوصفية، ثم رقّه من جديد إن احتجته.</details>
5. ما الأمر الذي ينقل دور محاكي PDC إلى DC03 بالأرقام؟
   <details><summary>الإجابة</summary>`Move-ADDirectoryServerOperationMasterRole -Identity DC03 -OperationMasterRole 0`، لأن الرقم 0 يمثل محاكي PDC.</details>

#### اللابات وبنك الأسئلة

- [Lab 02-04: المواقع والـ Subnets ووحدة الفرع ونقل FSMO والاستيلاء عليها وصحة النسخ](../../../windows-server/02-active-directory/04-fsmo-and-replication/labs/win-lab-02-04-sites-fsmo-replication/README.md) — المستوى الأساسي.
- [Lab 02-01-03: فشل دائم لـ Domain Controller والاستيلاء على الأدوار وتنظيف البيانات الوصفية](../../../windows-server/02-active-directory/01-adds-deployment/labs/win-lab-02-01-03-dc-failure-metadata-cleanup/README.md) — المستوى المتقدم.
- [Lab 05-05-03: تمرين فقد Domain Controller: الاستيلاء على FSMO واستعادة SYSVOL وإصلاح القناة الآمنة](../../../windows-server/05-security-and-troubleshooting/05-backup-and-disaster-recovery/labs/win-lab-05-05-03-dc-loss-fsmo-and-sysvol-recovery/README.md) — المستوى المتقدم.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/az-802/1.1.e.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).
- [الوحدة 02-04: أدوار FSMO والمواقع والنسخ](../../../windows-server/02-active-directory/04-fsmo-and-replication/README.md) للشرح بالإنجليزية.
- أقسام مرتبطة: [1.1.a النشر المحلي](#topic-1.1.a)، و[1.2.c النسخ](#topic-1.2.c)، و[الفصل 7: استكشاف أعطال التوقيت والاستعادة](07-monitoring-troubleshooting.md).
- Labs إضافية لهذا الموضوع: [WIN 06-01-02](../../../windows-server/06-hybrid-and-azure/01-hybrid-identity/labs/win-lab-06-01-02-hq-to-azure-dc-extension/README.md) (متوسط).

<a id="topic-1.2.a"></a>
### 1.2.a — إعداد علاقات الثقة بين المجالات والغابات (Configure domain and forest trust relationships)

#### الشرح

يقع الموضوع تحت الهدف 1.2 «إعداد وإدارة البيئات متعددة المواقع والـ Domains والـ Forests». **علاقة الثقة (Trust)** Link مصادقة بين اثنين من الـ Domains: الـ Domain **الواثق (Trusting)** يقبل أن يصادق الـ Domain **الموثوق (Trusted)** على مستخدميه، فيمكن بعدها منح هؤلاء المستخدمين أذونات على موارد الـ Domain الواثق. الثقة وحدها لا تعطي أي وصول؛ هي تجعل حسابات الطرف الآخر قابلة للاستخدام في الـ ACLs، ثم يمنح المسؤول الأذونات.

**المصطلحات التي يُبنى عليها كل سؤال:**

- **الاتجاه (Direction):** ثقة في اتجاه واحد (One-way) أو في الاتجاهين (Two-way). وفي Interface المعالج: *One-way: outgoing* تعني أن مجالك يثق بالطرف الآخر (الموارد عندك والمستخدمون عنده)، و*One-way: incoming* تعني أن الطرف الآخر يثق بمجالك. **اتجاه الوصول عكس اتجاه الثقة:** إذا كان A يثق بـ B فمستخدمو B يصلون إلى موارد A.
- **التعدي (Transitivity):** في الثقة المتعدية، إذا وثق A بـ B ووثق B بـ C فإن A يثق بـ C ضمنياً. الثقة غير المتعدية تقتصر على الطرفين.

**أنواع الثقة:**

| النوع | بين | التعدي | الاتجاه | ملاحظات |
|---|---|---|---|---|
| أب–ابن (Parent-child) | Domains الشجرة الواحدة | متعدية | في الاتجاهين | تُنشأ تلقائياً عند إضافة Domain فرعي ولا تُحذف يدوياً |
| Tree-root | Root شجرة جديدة والـ Forest Root | متعدية | في الاتجاهين | تلقائية |
| اختصار (Shortcut) | اثنين من الـ Domains في الـ Forest نفسها | متعدية | اتجاه أو اتجاهان | تقصّر مسار الإحالات في Forest عميقة |
| خارجية (External) | Domain في Forest وDomain في Forest أخرى | غير متعدية | اتجاه أو اتجاهان | تصفية SID مفعلة افتراضياً (Quarantine) |
| Forest | جذري اثنين من الـ Forests | متعدية بين الـ Forests الاثنين (غير متعدية إلى Forest ثالثة) | اتجاه أو اتجاهان | تحتاج مستوى وظيفي 2003 فأعلى للـ Forests الاثنين؛ توجيه لاحقات الأسماء |
| نطاق (Realm) | AD Domain ونطاق Kerberos v5 غير Windows | حسب الإعداد | اتجاه أو اتجاهان | للتكامل مع أنظمة Kerberos أخرى |

**ثقة الـ Forest مقابل الثقة الخارجية:** ثقة الـ Forest تغطي كل Domains الـ Forests الاثنين بعلاقة واحدة، وتدعم Kerberos وتسجيل الدخول بأسماء UPN، وتعتمد **توجيه لاحقات الأسماء (Name suffix routing)**: كل Forest تعلن لاحقاتها (مثل `corp.example.com` واللاحقات البديلة لـ UPN)، ويمكن تعطيل توجيه لاحقة معينة من تبويب *Name Suffix Routing* في خصائص الثقة. الثقة الخارجية تربط Domain بـ Domain فقط، وتُستخدم عندما يحتاج Domain واحد فقط إلى الوصول، أو عندما يكون الطرف الآخر Forest قديمة. والثقة بين الـ Forests غير متعدية إلى Forest ثالثة: إذا وثقت A بـ B ووثقت B بـ C فلا تثق A بـ C.

**نطاق المصادقة (Authentication scope):** عند إنشاء ثقة صادرة تختار:

- **مصادقة على مستوى الـ Forest أو الـ Domain (Forest-wide / Domain-wide authentication):** كل مستخدمي الطرف الموثوق يمكنهم المصادقة على كل حواسيب الطرف الواثق، ثم تحدد الأذونات ما يصلون إليه.
- **المصادقة الانتقائية (Selective authentication):** لا يصادق مستخدم من الطرف الآخر على أي حاسوب إلا إذا مُنح صراحةً الإذن **Allowed to Authenticate** على كائن ذلك الحاسوب في AD. تصلح لشريك خارجي يجب أن يصل إلى اثنين من الـ Servers فقط.

**تصفية SID (SID filtering):** تحذف من رمز المستخدم القادم عبر الثقة أي SID لا ينتمي إلى الـ Domain الموثوق، فتمنع هجوماً يضع فيه مسؤول الطرف الآخر SID مجموعة مميزة من مجالك في سمة `sIDHistory`. تكون مفعلة افتراضياً على الثقات الخارجية وثقات الـ Forests. ويعطّلها البعض مؤقتاً أثناء ترحيل الحسابات بسجل SID، وهذا يفتح خطراً يجب أن يكون مؤقتاً وموثقاً.

**متطلبات الإنشاء:** حل أسماء متبادل بين الطرفين، عادة بـ **محوِّل شرطي (Conditional forwarder)** مخزن في AD بنطاق نسخ على مستوى الـ Forest، أو بمنطقة كعب (Stub zone)؛ واتصال بالـ Ports نفسها المطلوبة للمصادقة (DNS وKerberos وLDAP وRPC وSMB)؛ وحساب عضو في Enterprise Admins أو Domain Admins لـ Root Domain الـ Forest لثقة الـ Forest، أو Domain Admins للثقة الخارجية، في الطرفين أو في طرف واحد مع إدخال بيانات اعتماد الطرف الآخر إن اخترت إنشاء الجانبين معاً. ويمكن أيضاً إنشاء جانب واحد بكلمة مرور ثقة مشتركة يدخلها المسؤول الآخر في جانبه.

**أين تُدار:** *Active Directory Domains and Trusts* ← خصائص الـ Domain ← تبويب *Trusts* ← *New Trust*. لا يوجد أمر PowerShell أصلي لإنشاء الثقة؛ تُعرض بـ `Get-ADTrust`، وتُدار بالأداة `netdom trust` أو بـ Interfaces .NET. وتُخزن الثقة كائنَ نطاق موثوق (Trusted Domain Object) في الـ Container `CN=System`، ولها كلمة مرور مشتركة تغيّرها الـ Domain Controller في الـ Domain الواثق تلقائياً كل 30 يوماً.

**البعد الهجين:** يدعم Microsoft Entra Domain Services ثقة Forest صادرة في اتجاه واحد (One-way outbound) من الـ Domain المُدار إلى غابتك المحلية (حتى خمس ثقات)، ليصادق مستخدموك المحليون على تطبيقات مستضافة في الـ Domain المُدار؛ يُنشأ الجانب الصادر من مركز إدارة Microsoft Entra، والجانب الوارد ينشئه مسؤول AD المحلي. وتذكر وثائق Microsoft الحالية أن الثقات في الاتجاهين والثقات الواردة ما زالت في مرحلة المعاينة (Preview)، فاعتمد الثقة الصادرة في اتجاه واحد إجابةً قياسية.

```mermaid
flowchart LR
    subgraph F1["غابة corp.example.com (الموارد)"]
        FS1["FS01<br/>Allowed to Authenticate لـ LAB\GG-Partner"]
    end
    subgraph F2["غابة lab.example.net (المستخدمون)"]
        U["LAB\GG-Partner-Engineers"]
    end
    F1 -- "ثقة غابة: one-way outgoing<br/>corp تثق بـ lab — مصادقة انتقائية" --> F2
    U -. "اتجاه الوصول عكس اتجاه الثقة" .-> FS1
```

#### مثال عملي

المطلوب: مهندسو الشريك في `lab.example.net` يصلون إلى الـ Server FS01 فقط في `corp.example.com`.

1. **DNS في الطرفين** (على DC01 في corp، وبالمقابل في lab):

```powershell
Add-DnsServerConditionalForwarderZone -Name lab.example.net -MasterServers 10.20.0.10 -ReplicationScope Forest
Resolve-DnsName -Type SRV _ldap._tcp.dc._msdcs.lab.example.net
```

2. **إنشاء الثقة من الـ Interface:** في *Active Directory Domains and Trusts* على corp: خصائص `corp.example.com` ← *Trusts* ← *New Trust* ← الاسم `lab.example.net` ← *Forest trust* ← *One-way: outgoing* ← *Both this domain and the specified forest* مع بيانات اعتماد Enterprise Admin لـ lab (عبر مربع الحوار) ← *Selective authentication* ← تأكيد الثقة الصادرة.

3. **منح Allowed to Authenticate** على كائن FS01 لمجموعة الشريك، ثم أذونات المشاركة وNTFS المعتادة:

```powershell
dsacls 'CN=FS01,OU=FileServers,OU=Servers,OU=Corp,DC=corp,DC=example,DC=com' /G 'LAB\GG-Partner-Engineers:CA;Allowed to Authenticate'
```

4. **التحقق:**

```text
PS C:\> Get-ADTrust -Filter * | Format-List Name, Direction, ForestTransitive, SelectiveAuthentication, SIDFilteringForestAware, SIDFilteringQuarantined
Name                    : lab.example.net
Direction               : Outbound
ForestTransitive        : True
SelectiveAuthentication : True
SIDFilteringForestAware : False
SIDFilteringQuarantined : False

PS C:\> netdom trust corp.example.com /domain:lab.example.net /verify /UserD:LAB\Administrator /PasswordD:*
The trust between corp.example.com and lab.example.net has been successfully verified
The command completed successfully.
```

المخرجات تمثيلية. `/PasswordD:*` يجعل الأداة تطلب كلمة المرور تفاعلياً دون كتابتها في الـ CLI. و`SIDFilteringQuarantined` يخص الثقات الخارجية؛ أما في ثقة الـ Forest فتصفية SID تعمل على مستوى حدود الـ Forest.

#### الأخطاء الشائعة

- عكس الاتجاه: إنشاء *One-way: incoming* بينما الموارد عندك والمستخدمون عند الشريك.
- إنشاء الثقة قبل ضبط DNS المتبادل، فيفشل المعالج في إيجاد الـ Domain الآخر.
- اختيار المصادقة الانتقائية ثم نسيان إذن Allowed to Authenticate، فيُرفض الدخول رغم صحة أذونات NTFS.
- استخدام ثقة خارجية حيث يلزم دخول بـ UPN أو Kerberos عبر كل Domains الـ Forests الاثنين، بدلاً من ثقة Forest.
- تعطيل تصفية SID بشكل دائم بعد انتهاء الترحيل.
- محاولة جعل ثقة اثنين من الـ Forests متعدية إلى Forest ثالثة.

#### استكشاف الأعطال

1. **التحقق من الثقة:** `netdom trust … /verify` أو زر *Validate* في تبويب *Trusts*، و`nltest /domain_trusts /all_trusts /v`.
2. **DNS:** `Resolve-DnsName` لسجلات SRV للطرف الآخر من الـ Domain Controllers في الطرفين.
3. **التوقيت:** فرق يزيد على خمس دقائق بين الـ Forests الاثنين يكسر Kerberos.
4. **مستخدم بلاحقة UPN بديلة لا يدخل عبر ثقة الـ Forest:** افحص تبويب *Name Suffix Routing* وتأكد أن اللاحقة مفعلة.
5. **رفض مع المصادقة الانتقائية:** تحقق من Allowed to Authenticate على كائن الحاسوب المستهدف، وراجع سجل الأمان على الـ Server.
6. **كلمة مرور الثقة غير متزامنة:** أعد ضبطها بالأداة `netdom trust` بخيار إعادة التعيين من جانب واحد، أو أعد إنشاء الثقة.

#### نقاط مهمة للامتحان

- اتجاه الوصول عكس اتجاه الثقة: الواثق يملك الموارد، والموثوق يملك الحسابات.
- ثقة الـ Forest متعدية بين Domains الـ Forests الاثنين فقط، وتتطلب مستوى 2003 فأعلى ومحولات DNS، وتدعم توجيه لاحقات الأسماء.
- الثقة الخارجية غير متعدية وDomain لـ Domain، وتصفية SID فيها مفعلة افتراضياً.
- المصادقة الانتقائية تتطلب إذن Allowed to Authenticate على كائن الحاسوب.
- ثقة الاختصار تسرّع المصادقة بين اثنين من الـ Domains بعيدين داخل الـ Forest نفسها، وثقة النطاق لـ Kerberos غير Windows.
- لا يوجد cmdlet لإنشاء الثقة؛ الـ Interface أو `netdom`، والعرض بـ `Get-ADTrust`.

#### أسئلة مراجعة

1. شركتان اندمجتا، ولكل منهما Forest من ثلاثة Domains، ويحتاج مستخدمو كل الـ Domains إلى موارد في كل الـ Domains. ما أقل عدد من الثقات اليدوية؟
   <details><summary>الإجابة</summary>ثقة Forest واحدة في الاتجاهين بين جذري الـ Forests الاثنين، لأنها متعدية بين كل Domains الـ Forests الاثنين.</details>
2. أنشأت ثقة يكون فيها `corp` واثقاً بـ `lab`. أي المستخدمين يمكنهم الوصول إلى أي موارد؟
   <details><summary>الإجابة</summary>مستخدمو `lab` يمكن منحهم أذونات على موارد `corp`، لأن اتجاه الوصول عكس اتجاه الثقة.</details>
3. شريك يجب أن يصل إلى اثنين من الـ Servers فقط من 400 Server. ما الإعداد؟
   <details><summary>الإجابة</summary>ثقة صادرة بمصادقة انتقائية، ومنح مجموعة الشريك إذن Allowed to Authenticate على كائني الـ Servers الاثنين فقط.</details>
4. فشل معالج الثقة في العثور على الـ Forest الأخرى. ما أول ما تصلحه؟
   <details><summary>الإجابة</summary>حل الأسماء المتبادل: محوِّل شرطي أو منطقة كعب لكل Forest على DNS Servers في الأخرى، ثم التحقق بسجلات SRV.</details>
5. في Forest عميقة، يشكو مستخدمو `a.emea.corp.example.com` من بطء الوصول إلى موارد `b.apac.corp.example.com`. ما الحل؟
   <details><summary>الإجابة</summary>ثقة اختصار بين الـ Domains الاثنين، فتختصر سلسلة إحالات Kerberos عبر شجرة الثقة.</details>

#### اللابات وبنك الأسئلة

- [Lab 02-05: DNS بين الـ Forests وثقة Forest بمصادقة انتقائية وتنظيف DNS](../../../windows-server/02-active-directory/05-trusts-and-dns-integration/labs/win-lab-02-05-forest-trust-dns/README.md) — المستوى المتوسط.
- [Lab 02-05-03: استكشاف أعطال ثقة الـ Forest: توجيه اللاحقات وفرق التوقيت وكلمة مرور الثقة والقناة الآمنة](../../../windows-server/02-active-directory/05-trusts-and-dns-integration/labs/win-lab-02-05-03-trust-troubleshooting/README.md) — المستوى المتقدم.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/az-802/1.2.a.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).
- [الوحدة 02-05: الثقات ودمج DNS](../../../windows-server/02-active-directory/05-trusts-and-dns-integration/README.md) للشرح بالإنجليزية.
- أقسام مرتبطة: [1.3.b إدارة المستخدمين والمجموعات عبر الـ Domains والـ Forests](#topic-1.3.b).
- Labs إضافية لهذا الموضوع: [WIN 02-05-04](../../../windows-server/02-active-directory/05-trusts-and-dns-integration/labs/win-lab-02-05-04-child-domain-trust-and-cross-domain-groups/README.md) (أساسي).

<a id="topic-1.2.b"></a>
### 1.2.b — إعداد مواقع AD DS وإدارتها (Configure and manage AD DS sites)

#### الشرح

تحت الهدف 1.2، **الموقع (Site)** في AD DS تمثيل منطقي لمكان شبكي جيد الاتصال، مثل مبنى أو مركز بيانات أو VNet في Azure. المواقع لا علاقة لها بالـ Domains: الموقع قد يضم وحدات من عدة Domains، والـ Domain قد يمتد على عدة مواقع. وهي تؤدي ثلاث وظائف: **توجيه الـ Clients** إلى Domain Controller قريبة عند المصادقة، و**ضبط النسخ** بين الأماكن المختلفة، و**توجيه الخدمات المعتمدة على المواقع** مثل DFS Namespaces وربط الـ Group Policy بالمواقع.

**المكونات:**

- **الموقع:** كائن في قسم الإعدادات. أول موقع اسمه الافتراضي `Default-First-Site-Name`، ويمكن إعادة تسميته.
- **الـ Subnet:** IPv4 Prefix أو IPv6 (مثل `10.1.0.0/16`) مرتبطة بموقع واحد. هكذا يعرف الدليل موقع الـ Client من عنوانه. إذا تداخلت شبكتان يُطابق الـ Client **الـ Prefix الأطول**.
- **الـ Site link:** يربط موقعين أو أكثر يمكن النسخ بينهما، وله **تكلفة (Cost)** افتراضيها 100، و**فترة نسخ** افتراضيها 180 دقيقة وأقلها 15 دقيقة، و**جدول** يحدد الساعات المسموحة. الـ Link الافتراضي `DEFAULTIPSITELINK`. يختار KCC المسار الأقل تكلفة إجمالية.
- **الـ Site link bridge:** يجعل الـ Links متعدية في حساب المسار. الخيار *Bridge all site links* مفعل افتراضياً على نقل IP، فيمكن لموقعين غير مرتبطين مباشرة أن ينسخا عبر مسار مركب. يُعطَّل في الشبكات غير المتصلة كلياً (Not fully routed) وتُنشأ Bridges يدوية.
- **وسيلة النقل (Transport):** IP (أي RPC عبر IP) هي الأساس؛ وSMTP قديمة ولا تنقل قسم الـ Domain.
- **الـ Bridgehead servers:** في كل موقع يختار **مولّد الـ Topology بين المواقع (Inter-Site Topology Generator, ISTG)** وحدات تتولى النسخ مع المواقع الأخرى. يمكن تعيين Bridgehead Servers مفضلة يدوياً، لكن إذا تعطلت كل الـ Servers المفضلة لقسم معين لا يختار KCC بديلاً تلقائياً، فتتوقف النسخ لهذا القسم.

**كيف يجد الـ Client الـ Domain Controller (DC Locator):** يسجل كل DC سجلات SRV عامة وسجلات خاصة بموقعه تحت `_sites` في DNS. يعرف الـ Client موقعه من رد الـ Domain Controller الأولى بناءً على عنوانه، ثم يستعلم عن السجلات الخاصة بموقعه. إن لم يكن في موقعه أي DC يمكن **تغطية الموقع تلقائياً (Automatic site coverage)** من وحدة في الموقع الأقرب تكلفةً، ويمكن تفعيل إعداد الـ Group Policy *Try Next Closest Site* لمحاولة الموقع التالي الأقرب قبل أي DC عشوائي. والـ Client الذي لا تطابق شبكته أي Subnet لا موقع له، فيصادق على أي وحدة ولو كانت في قارة أخرى، ويُسجل ذلك على الـ Domain Controller في `netlogon.log` بعبارة `NO_CLIENT_SITE`.

**تخزين عضوية المجموعات العامة مؤقتاً (Universal Group Membership Caching, UGMC):** في موقع بلا كتالوج عام، يُفعَّل من خصائص *NTDS Site Settings* للموقع، فتخزن وحدات الموقع عضويات المجموعات العامة للمستخدمين بعد أول دخول ناجح، ويصبح الدخول ممكناً عند انقطاع الوصول إلى GC.

**متى تنشئ موقعاً جديداً؟** عندما يكون الـ Link بطيئاً أو مكلفاً أو غير موثوق، وتريد التحكم في وقت النسخ، أو عندما تضع DC في المكان. حتى المكان الذي لا تضع فيه DC يستحق موقعاً وSubnet، ليجد عملاؤه أقرب وحدة بحسب التكلفة.

```mermaid
flowchart LR
    HQ["HQ<br/>10.0.0.0/16<br/>DC01, DC02"] ---|"HQ-BR1: cost 100, كل 15 دقيقة"| BR1["BR1<br/>10.1.0.0/16<br/>BR1-RODC1"]
    HQ ---|"HQ-BR2: cost 100"| BR2["BR2<br/>10.2.0.0/16<br/>DC03"]
    HQ ---|"HQ-Azure: cost 50"| AZ["Azure-WEU<br/>10.50.0.0/16<br/>AZ-DC1, AZ-DC2"]
    BR1 -. "لا رابط مباشر؛ عبر HQ بتكلفة 200<br/>بفضل Bridge all site links" .- BR2
```

#### مثال عملي

بناء Topology محورية (Hub-and-spoke) ونقل وحدة إلى موقعها:

```powershell
# المواقع والشبكات الفرعية
Rename-ADObject -Identity "CN=Default-First-Site-Name,CN=Sites,$((Get-ADRootDSE).configurationNamingContext)" -NewName HQ
'BR1','BR2' | ForEach-Object { New-ADReplicationSite -Name $_ }
New-ADReplicationSubnet -Name 10.0.0.0/16 -Site HQ  -Location 'Riyadh-HQ'
New-ADReplicationSubnet -Name 10.1.0.0/16 -Site BR1 -Location 'Branch 1'
New-ADReplicationSubnet -Name 10.2.0.0/16 -Site BR2 -Location 'Branch 2'

# روابط من المحور إلى الفروع، وحذف الرابط الافتراضي بعد إنشائها
New-ADReplicationSiteLink -Name HQ-BR1 -SitesIncluded HQ, BR1 -Cost 100 -ReplicationFrequencyInMinutes 15 -InterSiteTransportProtocol IP
New-ADReplicationSiteLink -Name HQ-BR2 -SitesIncluded HQ, BR2 -Cost 100 -ReplicationFrequencyInMinutes 15 -InterSiteTransportProtocol IP
Remove-ADReplicationSiteLink -Identity DEFAULTIPSITELINK -Confirm:$false

# DC03 رُقّي قبل إنشاء BR2 فبقي في HQ: ننقله
Move-ADDirectoryServer -Identity DC03 -Site BR2

# UGMC لموقع BR1 الذي لا يحوي GC (البت 0x20 في options على NTDS Site Settings)
Set-ADObject -Identity "CN=NTDS Site Settings,CN=BR1,CN=Sites,$((Get-ADRootDSE).configurationNamingContext)" -Replace @{options=32}
```

```text
PS C:\> Get-ADReplicationSiteLink -Filter * | Format-Table Name, Cost, ReplicationFrequencyInMinutes, SitesIncluded -AutoSize
Name   Cost ReplicationFrequencyInMinutes SitesIncluded
----   ---- ----------------------------- -------------
HQ-BR1  100                            15 {CN=BR1,..., CN=HQ,...}
HQ-BR2  100                            15 {CN=BR2,..., CN=HQ,...}

PS C:\> nltest /dsgetsite        # على حاسوب في 10.2.0.0/16
BR2
The command completed successfully.
```

المخرجات تمثيلية ومختصرة. الطريقة الأوضح لتفعيل UGMC هي الـ Interface: *Active Directory Sites and Services* ← BR1 ← خصائص *NTDS Site Settings* ← *Enable Universal Group Membership Caching*؛ وتعديل `options` مباشرة يستبدل القيمة كلها، فاقرأ القيمة الحالية أولاً إن كانت فيها أعلام أخرى.

#### الأخطاء الشائعة

- إنشاء المواقع دون Subnets، فلا يُعرف موقع أي Client.
- نسيان شبكات VPN وWi-Fi الضيوف وشبكات IPv6، فتظهر أحداث الـ Clients بلا موقع.
- ترقية DC قبل إنشاء موقعه، فيُوضع في موقع خاطئ ويبقى هناك حتى يُنقل.
- تعيين Bridgehead Server مفضل واحد لكل موقع ثم تعطله، فتتوقف النسخ بين المواقع.
- ترك `DEFAULTIPSITELINK` يربط كل المواقع، فتنتج Topology لا تعكس الشبكة الحقيقية.
- الظن أن المواقع تعكس الـ Domains، أو أن ربط GPO بموقع يتبع الـ Domain.

#### استكشاف الأعطال

1. **الـ Client يصادق على وحدة بعيدة:** `nltest /dsgetsite` و`nltest /dsgetdc:corp.example.com`؛ ثم تأكد من وجود الـ Subnet وربطها بالموقع الصحيح.
2. **Clients بلا موقع:** على الـ Domain Controllers ابحث عن الحدث 5807 من Netlogon، وافتح `%windir%\debug\netlogon.log` لعبارات `NO_CLIENT_SITE` مع عناوين الـ Clients، ثم أضف الشبكات الناقصة.
3. **سجلات الموقع في DNS:** `Resolve-DnsName -Type SRV _ldap._tcp.BR2._sites.dc._msdcs.corp.example.com`.
4. **النسخ بين المواقع بطيء:** راجع تكلفة الـ Link وفترته وجدوله، ومن هو ISTG والـ Bridgehead Servers في الموقع (`repadmin /bridgeheads` و`repadmin /istg`).
5. **وحدة في موقع خاطئ:** `Get-ADDomainController -Filter * | ft Name, Site` ثم `Move-ADDirectoryServer`.

#### نقاط مهمة للامتحان

- الموقع = منطقة شبكية جيدة الاتصال؛ تتحدد عضوية الـ Client بالـ Subnet، وأطول Prefix تفوز.
- الـ Site Link الافتراضي: تكلفة 100، وفترة 180 دقيقة، وأقل فترة 15 دقيقة؛ وKCC يختار أقل تكلفة إجمالية.
- *Bridge all site links* مفعل افتراضياً؛ يُعطَّل في الشبكات غير المتصلة كلياً.
- UGMC بديل عن GC في موقع صغير، ويُفعّل من *NTDS Site Settings*.
- الحدث 5807 و`NO_CLIENT_SITE` في netlogon.log يعنيان Clients من شبكات غير معرفة.
- الـ Bridgehead Servers المفضلة تمنع الاختيار التلقائي؛ تعطلها كلها يوقف النسخ لذلك القسم.

#### أسئلة مراجعة

1. Client عنوانه `10.1.5.20`، وفي الدليل شبكتان: `10.1.0.0/16` مرتبطة بـ HQ و`10.1.5.0/24` مرتبطة بـ BR1. إلى أي موقع ينتمي؟
   <details><summary>الإجابة</summary>BR1، لأن المطابقة تكون بأطول Prefix، و`/24` أطول من `/16`.</details>
2. موقعان BR1 وBR2 مرتبطان بـ HQ فقط، بتكلفة 100 لكل Link. ما تكلفة المسار بين BR1 وBR2، وما الشرط لاستخدامه؟
   <details><summary>الإجابة</summary>200، بشرط أن تكون الـ Links متعدية بفضل *Bridge all site links* المفعل افتراضياً أو Bridge يدوي يضم الـ Links الاثنين.</details>
3. فرع صغير فيه DC ليس كتالوجاً عاماً، والـ Link إلى المقر ينقطع أحياناً فيفشل الدخول. ما الحلان الممكنان؟
   <details><summary>الإجابة</summary>جعل DC الفرع كتالوجاً عاماً، أو تفعيل Universal Group Membership Caching للموقع.</details>
4. ظهرت على الـ Domain Controllers أحداث 5807 كثيرة بعد افتتاح شبكة VPN جديدة. ما معناها وما الحل؟
   <details><summary>الإجابة</summary>Clients يتصلون من عناوين لا تطابق أي Subnet معرفة، فلا موقع لهم؛ الحل إضافة شبكة VPN إلى Subnets وربطها بالموقع المناسب.</details>
5. لماذا قد يكون تعيين Bridgehead Server مفضل خطيراً؟
   <details><summary>الإجابة</summary>لأن ISTG لا يختار بديلاً تلقائياً إذا تعطلت كل الـ Servers المفضلة لقسم ما، فيتوقف النسخ بين المواقع لذلك القسم حتى يتدخل المسؤول.</details>

#### اللابات وبنك الأسئلة

- [Lab 02-04: المواقع والـ Subnets ووحدة الفرع ونقل FSMO وصحة النسخ](../../../windows-server/02-active-directory/04-fsmo-and-replication/labs/win-lab-02-04-sites-fsmo-replication/README.md) — المستوى الأساسي.
- [Lab 02-04-02: Topology محورية: تكاليف الـ Links والجداول وإشعار التغيير والـ Bridgehead Servers وKCC](../../../windows-server/02-active-directory/04-fsmo-and-replication/labs/win-lab-02-04-02-site-topology-design/README.md) — المستوى المتوسط.
- [Lab 02-01-02: موقع فرع مع RODC مرحلي](../../../windows-server/02-active-directory/01-adds-deployment/labs/win-lab-02-01-02-branch-rodc-prp/README.md) — المستوى المتوسط.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/az-802/1.2.b.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).
- [الوحدة 02-04: أدوار FSMO والمواقع والنسخ](../../../windows-server/02-active-directory/04-fsmo-and-replication/README.md) للشرح بالإنجليزية.
- أقسام مرتبطة: [1.2.c الـ Replication](#topic-1.2.c)، و[1.1.b الـ Domain Controllers في Azure](#topic-1.1.b).
- Labs إضافية لهذا الموضوع: [WIN 06-01-02](../../../windows-server/06-hybrid-and-azure/01-hybrid-identity/labs/win-lab-06-01-02-hq-to-azure-dc-extension/README.md) (متوسط)، [WIN 06-01-03](../../../windows-server/06-hybrid-and-azure/01-hybrid-identity/labs/win-lab-06-01-03-azure-rodc-and-site-fault-hunt/README.md) (متقدم).

<a id="topic-1.2.c"></a>
### 1.2.c — إعداد النسخ المتماثل في AD DS وإدارته (Configure and manage AD DS replication)

#### الشرح

تحت الهدف 1.2، **الـ Replication** هو ما يجعل كل الـ Domain Controllers تحمل الدليل نفسه. نسخ AD DS **متعدد السادة (Multi-master)** و**بالسحب (Pull)**: كل وحدة قابلة للكتابة تقبل التغييرات، والوحدة التي تحتاج التغيير هي التي تطلبه من شريكها بعد أن تُشعَر به أو حين يحل موعده.

**ما الذي يُنسخ وإلى أين:** يُنسخ كل قسم (Naming context) إلى مجموعة مختلفة: المخطط والإعدادات إلى كل وحدات الـ Forest، وقسم الـ Domain إلى وحدات الـ Domain، وأقسام DNS إلى DNS Servers حسب نطاقها، والنسخة الجزئية من كل Domain إلى الكتالوجات العامة. أما **SYSVOL** فلا ينسخه محرك AD، بل خدمة **DFS Replication (DFSR)** في مجموعة النسخ *Domain System Volume*. الخدمة القديمة FRS متوقفة، والإصدارات الحديثة من Windows Server لا تقبل الترقية في Domain ما زال يستخدم FRS، فيجب الترحيل إلى DFSR بالأداة `dfsrmig` أولاً.

**آلية تتبع التغييرات:**

- **رقم التسلسل التحديثي (Update Sequence Number, USN):** عداد محلي في كل وحدة يزيد مع كل تغيير تكتبه. كل وحدة تتذكر آخر USN رأته من كل شريك في **متجه العلامة العليا (High-watermark vector)**، فتطلب ما بعده فقط.
- **متجه الحداثة (Up-to-dateness vector):** يسجل أحدث تغيير أصلي رأته الوحدة من كل وحدة في الـ Forest، فيمنع إرسال التغيير نفسه مرتين عبر مسارات مختلفة (تخميد الانتشار، Propagation dampening).
- **معرّف الاستدعاء (InvocationID):** يميز قاعدة البيانات على الوحدة. يتغير عند الاستعادة من Backup بطريقة مدعومة، فيعرف الشركاء أن عليهم إعادة إرسال التغييرات.
- **النسخ على مستوى السمة:** يُنسخ ما تغير من سمات فقط. ومنذ مستوى 2003، تُنسخ عضوية المجموعات قيمةً قيمة (Linked-value replication).
- **حل التعارض:** إذا عُدلت السمة نفسها على وحدتين قبل النسخ، يفوز رقم الإصدار الأعلى، ثم الطابع الزمني الأحدث، ثم معرّف الوحدة الأصلية. وتعارض الأسماء ينتج كائناً بعلامة `CNF:` في اسمه.

**داخل الموقع وبين المواقع:**

| البند | داخل الموقع (Intra-site) | بين المواقع (Inter-site) |
|---|---|---|
| المحرك | إشعار التغيير (Change notification) | الجدول وفترة الـ Site Link |
| التأخير | نحو 15 ثانية للشريك الأول ثم 3 ثوانٍ بين الشركاء | من 15 دقيقة إلى ما يحدده الـ Link (180 افتراضياً) |
| الضغط | لا | نعم (يوفر الـ Bandwidth) |
| الـ Topology | Loop ثنائية الاتجاه يبنيها KCC، بحد أقصى ثلاث Hops | يبنيها ISTG بين الـ Bridgehead Servers |

**النسخ العاجل (Urgent replication):** بعض التغييرات تُرسل فوراً داخل الموقع دون انتظار، مثل قفل الحسابات وتغيير أسرار LSA وحالة سيد RID. وتغييرات كلمات المرور تُرسل إلى محاكي PDC مباشرة. ويمكن تفعيل إشعار التغيير على Link بين موقعين سريعين عبر خيارات الـ Link، فيتصرف كأنه داخل موقع.

**مدقق اتساق المعارف (Knowledge Consistency Checker, KCC):** عملية على كل DC تعمل كل 15 دقيقة افتراضياً، وتنشئ **كائنات اتصال (Connection objects)** تمثل من يسحب من مَن. يمكن إنشاء اتصالات يدوية، لكن KCC لا يديرها، فالأفضل ترك KCC يعمل وضبط المدخلات (المواقع والـ Links والتكاليف).

**عمر الشاهد والكائنات المتبقية:**

- عند حذف كائن يتحول إلى **شاهد (Tombstone)** يُنسخ ليعرف الجميع أنه حُذف، ويبقى مدة **عمر الشاهد (Tombstone lifetime)**، وهو 180 يوماً في الـ Forests الحديثة. ومع سلة المحذوفات يمر الكائن أولاً بحالة *Deleted object* قابلة للاستعادة الكاملة.
- الوحدة المنقطعة مدة أطول من عمر الشاهد لم تتلق الحذف، وقد تعيد كائنات محذوفة: **الكائنات المتبقية (Lingering objects)**. لذلك تمنع **قاعدة الاتساق الصارم (Strict replication consistency)**، المفعلة افتراضياً في الـ Forests الحديثة، النسخ من شريك يحمل كائناً متبقياً، ويُسجل الحدث 1988. والحدث 2042 يعني أن الوحدة لم تنسخ مدة تتجاوز عمر الشاهد.
- **تراجع USN (USN rollback):** يحدث عند إعادة وحدة إلى حالة سابقة بطريقة غير مدعومة (مثل Snapshot VM على منصة لا تدعم VM-GenerationID، أو استنساخ القرص). تعيد الوحدة استخدام أرقام USN رآها الشركاء، فيتجاهلون تغييراتها الجديدة بصمت. تكتشف الوحدة ذلك وتسجل الحدث 2095 وتوقف النسخ. الحل الآمن إنزالها وإعادة بنائها.

```mermaid
sequenceDiagram
    participant A as DC01 (HQ)
    participant B as DC02 (HQ)
    participant C as DC03 (BR2)
    Note over A: تغيير على مستخدم: USN 5120
    A->>B: إشعار تغيير بعد نحو 15 ثانية
    B->>A: سحب: أعطني ما بعد آخر USN رأيته منك
    A-->>B: السمات المتغيرة + بيانات الإصدار
    Note over B,C: بين المواقع: ينتظر الجدول (15 دقيقة هنا)
    C->>B: سحب مضغوط عبر رابط HQ-BR2
    B-->>C: التغيير (متجه الحداثة يمنع التكرار)
```

#### مثال عملي

فحص صحة النسخ في الـ Forest، ثم فرض نسخ تغيير عاجل، ثم معالجة كائنات متبقية بعد عودة وحدة منقطعة:

```text
PS C:\> repadmin /replsummary
Source DSA          largest delta    fails/total %%   error
 DC01                     05m:12s    0 /  10    0
 DC02                     04m:40s    0 /  10    0
 DC03                  >60 days      5 /   5  100  (8614) The directory service cannot replicate with this server because the time since the last replication with this server has exceeded the tombstone lifetime.
```

```powershell
# تفاصيل أي وحدة تفشل ومع من
Get-ADReplicationFailure -Target DC03 | Format-Table Server, Partner, FailureCount, LastError
Get-ADReplicationPartnerMetadata -Target DC02 -Partition * |
    Format-Table Partner, Partition, LastReplicationSuccess, LastReplicationResult

# دفع تغييرات DC02 إلى كل شركائه لكل الأقسام وعبر المواقع (/A كل الأقسام، /d أسماء مميزة، /e كل المواقع، /P دفع بدل السحب)
repadmin /syncall DC02 /AdeP

# نسخ كائن واحد فوراً بين وحدتين
Sync-ADObject -Object 'CN=Salma Nasser,OU=BR1,OU=Users,OU=Corp,DC=corp,DC=example,DC=com' -Source DC01 -Destination DC02

# من أين جاءت قيمة سمة؟ (رقم الإصدار والوحدة الأصلية)
repadmin /showobjmeta DC01 "CN=Salma Nasser,OU=BR1,OU=Users,OU=Corp,DC=corp,DC=example,DC=com"

# كائنات متبقية على DC03: وضع استشاري أولاً ثم الإزالة
$src = (Get-ADObject (Get-ADDomainController DC01).NTDSSettingsObjectDN).ObjectGUID   # DSA GUID لوحدة مرجعية سليمة
repadmin /removelingeringobjects DC03.corp.example.com $src "DC=corp,DC=example,DC=com" /advisory_mode
```

المخرجات تمثيلية ومختصرة. في المثال انقطعت DC03 أكثر من عمر الشاهد، فالقرار الأسلم غالباً إنزالها قسرياً وتنظيف بياناتها وإعادة ترقيتها، لا إجبارها على النسخ. والأمر `/removelingeringobjects` يحتاج معرّف DSA GUID للوحدة المرجعية السليمة، وهو `objectGUID` لكائن NTDS Settings الخاص بها ويظهر في Header مخرجات `repadmin /showrepl` باسم *DSA object GUID*؛ ولا تخلط بينه وبين InvocationID، وابدأ دائماً بـ `/advisory_mode` لترى ما سيُحذف.

#### الأخطاء الشائعة

- إجبار وحدة انقطعت أكثر من عمر الشاهد على النسخ بتعطيل الاتساق الصارم، فتنتشر كائنات محذوفة.
- استعادة Snapshot قديمة لـ Domain Controller بطريقة غير مدعومة، فيقع تراجع USN.
- إنشاء اتصالات يدوية كثيرة ثم نسيانها، فلا يتكيف KCC مع تغير الـ Topology.
- قراءة خطأ 8524 أو 1722 على أنه خطأ في AD، بينما سببه DNS أو Firewall.
- خفض فترة النسخ بين المواقع إلى 15 دقيقة على Link ضعيف جداً دون حساب الحركة.
- تجاهل SYSVOL: نسخ AD سليم لكن DFSR متوقف، فتختلف الـ Group Policy بين الوحدات.

#### استكشاف الأعطال

1. **الصورة العامة:** `repadmin /replsummary`، ثم `repadmin /showrepl <DC>` لكل وحدة فاشلة، أو `repadmin /showrepl * /csv` للتصدير.
2. **أخطاء شائعة:** 8524 فشل حل DNS (افحص سجل CNAME للوحدة `<GUID>._msdcs`)؛ و1722 RPC Server غير متاح (Ports أو خدمة)؛ و5 أو 8453 رفض وصول (أذونات أو قناة آمنة أو توقيت)؛ و8606 و8614 وما يرتبط بهما كائنات متبقية أو تجاوز عمر الشاهد.
3. **الأحداث:** سجل *Directory Service* على الوحدة: 1311 مشكلة في بناء KCC Topology، و2042 تجاوز عمر الشاهد، و1988 كائن متبقٍ مع الاتساق الصارم، و2095 تراجع USN، و2087 و2088 مشكلات حل DNS للشريك.
4. **التعطيل المقصود:** `repadmin /options DC02` يعرض إن كان `DISABLE_INBOUND_REPL` أو `DISABLE_OUTBOUND_REPL` مفعلاً، ويزال بـ `repadmin /options DC02 -DISABLE_INBOUND_REPL`.
5. **الـ Queue:** `repadmin /queue` أو `Get-ADReplicationQueueOperation` لمعرفة الطلبات المعلقة.
6. **SYSVOL:** سجل *DFS Replication* و`dfsrdiag replicationstate`، وقارن مجلدات Policies بين الوحدات.
7. **الشامل:** `dcdiag /test:replications` و`dcdiag /test:dns`.

#### نقاط مهمة للامتحان

- النسخ متعدد السادة وبالسحب؛ داخل الموقع بإشعار التغيير وبلا ضغط، وبين المواقع بالجدول ومضغوط.
- USN والمتجهات والإصدار تمنع التكرار وتحل التعارض؛ والتعارض في الأسماء ينتج `CNF:`.
- عمر الشاهد 180 يوماً في الـ Forests الحديثة؛ الوحدة المنقطعة أطول منه لا تُعاد بل تُبنى من جديد.
- الحدث 2095 تراجع USN، و1988 كائن متبقٍ، و2042 تجاوز عمر الشاهد، و1311 مشكلة KCC.
- SYSVOL يُنسخ بـ DFSR لا بمحرك AD، وFRS يجب ترحيله بـ `dfsrmig`.
- الأدوات: `repadmin /replsummary` و`/showrepl` و`/syncall /AdeP`، و`Get-ADReplicationFailure` و`Get-ADReplicationPartnerMetadata` و`Sync-ADObject`.

#### أسئلة مراجعة

1. عدّل مسؤول رقم هاتف مستخدم على DC01، وعدّل آخر الرقم نفسه على DC02 بعد ثانيتين قبل أي نسخ، وكلا التعديلين هو الأول على السمة. أي القيمتين تبقى؟
   <details><summary>الإجابة</summary>رقم الإصدار متساوٍ في التعديلين، فيفوز الطابع الزمني الأحدث، أي تعديل DC02.</details>
2. Domain Controller افتراضية استُعيدت من Snapshot قديمة، ثم توقفت عن النسخ وسجلت الحدث 2095. ما الذي حدث وما الحل؟
   <details><summary>الإجابة</summary>تراجع USN: تعيد الوحدة استخدام أرقام USN رآها الشركاء فيتجاهلون تغييراتها. الحل الآمن إنزالها قسرياً وتنظيف بياناتها الوصفية وإعادة ترقيتها.</details>
3. `repadmin /showrepl` يعرض الخطأ 8524 مع شريك. أين تبحث أولاً؟
   <details><summary>الإجابة</summary>في DNS: هل يُحل سجل CNAME للشريك `<DSA GUID>._msdcs.<forest>` وسجل A الخاص به من الوحدة المستقبلة.</details>
4. فرع لا يُرى فيه مستخدم أُنشئ قبل 20 دقيقة في المقر، والـ Link بفترة 180 دقيقة. ما الخيارات؟
   <details><summary>الإجابة</summary>انتظار الجدول، أو فرض النسخ بـ `repadmin /syncall /AdeP` أو `Sync-ADObject` للكائن نفسه، أو تقليل فترة الـ Link بشكل دائم إن كان الـ Link يحتمل.</details>
5. لماذا لا يكفي نجاح `repadmin /replsummary` للتأكد من تطابق الـ Group Policy على كل الوحدات؟
   <details><summary>الإجابة</summary>لأن ملفات GPO في SYSVOL تُنسخ بخدمة DFSR المستقلة، فيجب فحص سجل DFS Replication وحالة DFSR أيضاً.</details>

#### اللابات وبنك الأسئلة

- [Lab 02-04: المواقع والـ Subnets ونقل FSMO وصحة النسخ](../../../windows-server/02-active-directory/04-fsmo-and-replication/labs/win-lab-02-04-sites-fsmo-replication/README.md) — المستوى الأساسي.
- [Lab 02-04-02: Topology محورية وإشعار التغيير والـ Bridgehead Servers وKCC](../../../windows-server/02-active-directory/04-fsmo-and-replication/labs/win-lab-02-04-02-site-topology-design/README.md) — المستوى المتوسط.
- [Lab 02-04-03: التعافي من فشل النسخ: فقد CNAME، والنسخ الوارد المعطل، والكائنات المتبقية، وتراجع USN](../../../windows-server/02-active-directory/04-fsmo-and-replication/labs/win-lab-02-04-03-replication-failure-recovery/README.md) — المستوى المتقدم.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/az-802/1.2.c.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).
- [الوحدة 02-04: أدوار FSMO والمواقع والنسخ](../../../windows-server/02-active-directory/04-fsmo-and-replication/README.md) للشرح بالإنجليزية.
- أقسام مرتبطة: [1.2.b المواقع](#topic-1.2.b)، و[الفصل 7: استكشاف أعطال AD والنسخ](07-monitoring-troubleshooting.md).

<a id="topic-1.3.a"></a>
### 1.3.a — إنشاء مستخدمي AD DS ومجموعاتها وإدارتهم (Create and manage AD DS users and groups)

#### الشرح

يقع الموضوع تحت الهدف 1.3 «إنشاء كائنات الأمان في AD DS وإدارتها». **كائن الأمان (Security principal)** كائن يحمل **معرّف أمان (SID)** ويمكن أن يُمنح أذونات: المستخدم، والحاسوب، والمجموعة الأمنية، وحسابات الخدمات. وما يمنحه الأذونات فعلياً هو الـ SID لا الاسم، ولذلك لا يعيد إنشاء حساب بالاسم نفسه أذونات الحساب المحذوف.

**المستخدم وأسماؤه:**

- **sAMAccountName** (اسم الدخول لما قبل Windows 2000): بصيغة `CORP\salma.nasser`، وحده الأقصى 20 حرفاً، وفريد في الـ Domain.
- **اسم المستخدم الأساسي (User Principal Name, UPN):** بصيغة `salma.nasser@corp.example.com`، فريد في الـ Forest، ويمكن أن يستخدم لاحقة بديلة (الموضوع 1.3.b). هو الاسم الذي يُزامن عادة مع Microsoft Entra ID في البيئات الهجينة، فيجب أن يطابق نطاقاً موثقاً قابلاً للتوجيه.
- **الاسم المميز (Distinguished Name, DN):** مسار الكائن في الدليل، مثل `CN=Salma Nasser,OU=Finance,OU=Users,OU=Corp,DC=corp,DC=example,DC=com`، ويتغير عند النقل بين OUs.

**دورة حياة المستخدم:** الإنشاء بكلمة مرور أولية مع *User must change password at next logon*، ثم التعديل (القسم، المدير، العضويات)، ثم **التعطيل** عند الانتقال أو المغادرة بدلاً من الحذف الفوري، ثم الحذف بعد فترة احتفاظ. وفي *Active Directory Users and Computers* يمكن إنشاء **مستخدم Template** معطل ونسخه (*Copy*)، فيُنسخ معه بعض الخصائص مثل عضويات المجموعات ومسار الملف الشخصي. ولإيجاد الحسابات الخاملة تُستخدم السمة `lastLogonTimestamp`، وهي تُنسخ بين الوحدات بتأخير مقصود يصل إلى 14 يوماً تقريباً، فلا تصلح لقياس دقيق لآخر دخول.

**الحاسوب:** كائن أمان أيضاً، له كلمة مرور تتغير تلقائياً (كل 30 يوماً افتراضياً) وقناة آمنة مع الـ Domain. يمكن **تجهيزه مسبقاً (Pre-stage)** في OU معين وتحديد من يحق له ضمه. وافتراضياً يستطيع أي مستخدم مصادق ضم حتى 10 حواسيب إلى الـ Domain بسبب السمة `ms-DS-MachineAccountQuota`، وكثير من المؤسسات تضبطها على 0 وتفوض الضم لمجموعة محددة. والحاويتان الافتراضيتان `CN=Users` و`CN=Computers` ليستا OU، فلا تُربط بهما نُهج؛ ويغيّر `redircmp` و`redirusr` موضع الإنشاء الافتراضي إلى OU.

**المجموعات:** لكل مجموعة **نوع (Type)** و**نطاق (Scope)**:

- **النوع:** أمنية (Security) تُستخدم في الأذونات وتظهر في رمز الدخول، أو توزيع (Distribution) للبريد فقط. يمكن التحويل بينهما.
- **النطاق:**

| النطاق | من يمكن أن يكون عضواً | أين تُستخدم في الأذونات | تُنسخ عضويتها إلى GC |
|---|---|---|---|
| محلية للـ Domain (Domain local) | حسابات ومجموعات عامة وشاملة من أي Domain موثوق، ومجموعات محلية للـ Domain من الـ Domain نفسه | موارد الـ Domain نفسه فقط | لا |
| عامة (Global) | حسابات ومجموعات عامة من الـ Domain نفسه فقط | أي Domain في الـ Forest أو Domain واثق | لا |
| شاملة (Universal) | حسابات ومجموعات عامة وشاملة من أي Domain في الـ Forest | أي Domain في الـ Forest | نعم |

**استراتيجية التداخل AGDLP (أو AGUDLP في الـ Forests متعددة الـ Domains):** الحسابات (Accounts) توضع في مجموعات **عامة** حسب الدور الوظيفي (Global)، والمجموعات العامة توضع (عبر مجموعة **شاملة** عند الحاجة) في مجموعات **محلية للـ Domain** تمثل إذناً على مورد (Domain Local)، والأذونات (Permissions) تُمنح للمجموعة المحلية فقط. هكذا يتغير ما يملكه دور وظيفي بتعديل عضوية واحدة، ولا تمس الـ ACLs.

**تحويل النطاق:** العامة تصبح شاملة إذا لم تكن عضواً في مجموعة عامة أخرى؛ والمحلية للـ Domain تصبح شاملة إذا لم تحتوِ مجموعات محلية للـ Domain؛ والشاملة تصبح عامة أو محلية بشروط مماثلة على أعضائها وعضوياتها. ولا يمكن التحويل مباشرة بين العامة والمحلية للـ Domain؛ يُمر بالشاملة.

**الأدوات:** *Active Directory Users and Computers* (`dsa.msc`)، و*Active Directory Administrative Center* (`dsac.exe`) الذي يعرض أوامر PowerShell المكافئة لكل عملية في *Windows PowerShell History* ويدير سلة المحذوفات وPolicies كلمات المرور الدقيقة، ووحدة ActiveDirectory في PowerShell للعمل بالجملة. وخيار *Protect object from accidental deletion* مفعل افتراضياً على OUs الجديدة من الـ Interface، ويُستحسن على الكائنات الحساسة. والاستعادة بعد الحذف الخاطئ تكون من سلة المحذوفات (الفصل 7).

```mermaid
flowchart LR
    U1["salma.nasser"] --> G["GG-Finance-Analysts<br/>(Global)"]
    U2["omar.haddad"] --> G
    G --> DL["DL-FS01-Finance-RW<br/>(Domain local)"]
    DL --> P["أذونات Modify على<br/>\\FS01\Finance"]
```

#### مثال عملي

إنشاء OU ومستخدم ومجموعات بنمط AGDLP، ثم استيراد بالجملة من ملف CSV لا يحتوي كلمات مرور:

```powershell
$base = 'OU=Corp,DC=corp,DC=example,DC=com'
New-ADOrganizationalUnit -Name Finance -Path "OU=Users,$base" -ProtectedFromAccidentalDeletion $true

$initial = Read-Host -Prompt 'Initial password' -AsSecureString
New-ADUser -Name 'Salma Nasser' -GivenName Salma -Surname Nasser -SamAccountName salma.nasser `
    -UserPrincipalName salma.nasser@corp.example.com -Path "OU=Finance,OU=Users,$base" `
    -Department Finance -AccountPassword $initial -ChangePasswordAtLogon $true -Enabled $true

New-ADGroup -Name GG-Finance-Analysts -GroupScope Global -GroupCategory Security -Path "OU=Groups,$base"
New-ADGroup -Name DL-FS01-Finance-RW -GroupScope DomainLocal -GroupCategory Security -Path "OU=Groups,$base"
Add-ADGroupMember -Identity GG-Finance-Analysts -Members salma.nasser
Add-ADGroupMember -Identity DL-FS01-Finance-RW -Members GG-Finance-Analysts

# استيراد بالجملة: الملف يحتوي First,Last,Sam,Dept فقط
Import-Csv C:\HR\new-hires.csv | ForEach-Object {
    New-ADUser -Name "$($_.First) $($_.Last)" -GivenName $_.First -Surname $_.Last `
        -SamAccountName $_.Sam -UserPrincipalName "$($_.Sam)@corp.example.com" `
        -Path "OU=$($_.Dept),OU=Users,$base" -AccountPassword $initial -ChangePasswordAtLogon $true -Enabled $true
}

# صيانة: حسابات لم تُستخدم منذ 90 يوماً، ثم تعطيلها ونقلها
Search-ADAccount -AccountInactive -TimeSpan 90.00:00:00 -UsersOnly |
    Where-Object Enabled | Disable-ADAccount -PassThru |
    Move-ADObject -TargetPath "OU=Disabled,$base"
```

```text
PS C:\> Get-ADGroupMember DL-FS01-Finance-RW -Recursive | Select-Object Name, objectClass
Name         objectClass
----         -----------
Salma Nasser user

PS C:\> Get-ADPrincipalGroupMembership salma.nasser | Select-Object Name
Name
----
Domain Users
GG-Finance-Analysts
```

المخرجات تمثيلية. لاحظ أن `Get-ADPrincipalGroupMembership` يعرض العضويات المباشرة فقط، بينما يكشف `-Recursive` مع `Get-ADGroupMember` الأعضاء عبر التداخل. وفي ADAC تظهر الأوامر المكافئة لما تفعله بالـ Interface في لوحة *Windows PowerShell History*.

#### الأخطاء الشائعة

- منح الأذونات للمستخدمين مباشرة أو لمجموعات عامة على كل مورد، فتصبح قوائم التحكم غير قابلة للإدارة.
- وضع مستخدمين من Domain آخر في مجموعة عامة؛ النطاق العام لا يقبل إلا أعضاء من مجاله.
- حذف حساب موظف مغادر فوراً، ثم اكتشاف أن ملفات أو خدمات كانت مرتبطة بـ SID الخاص به.
- الاعتماد على `lastLogonTimestamp` كأنه دقيق لحظياً.
- ترك `ms-DS-MachineAccountQuota` على قيمته الافتراضية في بيئة حساسة.
- كتابة كلمات المرور الأولية في ملف CSV أو في الـ Script.

#### استكشاف الأعطال

1. **مستخدم أُضيف إلى مجموعة ولم يحصل على الإذن:** رمز الدخول يُبنى عند تسجيل الدخول، فيجب أن يسجل خروجاً ودخولاً (أو `klist purge` لتذاكر Kerberos)؛ وتحقق بالأمر `whoami /groups`.
2. **فشل الإنشاء بخطأ تكرار:** sAMAccountName مكرر في الـ Domain أو UPN مكرر في الـ Forest؛ ابحث بـ `Get-ADUser -Filter "UserPrincipalName -eq '…'" -Server dc01:3268`.
3. **تعذر تحويل نطاق مجموعة:** راجع أعضاءها وعضوياتها وفق قواعد التحويل.
4. **حساب مقفل باستمرار:** `Search-ADAccount -LockedOut`، ثم افحص سجل الأمان على محاكي PDC (الحدث 4740) لمعرفة الجهاز المصدر.
5. **حذف OU يفشل:** الحماية من الحذف العرضي مفعلة؛ أزلها من *Object* في خصائص OU (مع تفعيل *Advanced Features*) أو بـ `Set-ADObject -ProtectedFromAccidentalDeletion $false`.

#### نقاط مهمة للامتحان

- النطاقات الثلاثة وعضوياتها: العامة من مجالها فقط، والمحلية للـ Domain تقبل من أي Domain موثوق وتُستخدم في مجالها، والشاملة لكل الـ Forest وتُنسخ إلى GC.
- AGDLP/AGUDLP: الأذونات للمجموعات المحلية للـ Domain فقط.
- sAMAccountName بحد 20 حرفاً وفريد في الـ Domain، وUPN فريد في الـ Forest.
- `ms-DS-MachineAccountQuota` يسمح افتراضياً بضم 10 حواسيب لكل مستخدم مصادق.
- ADAC يعرض سجل أوامر PowerShell المكافئة، ويدير سلة المحذوفات وPolicies كلمات المرور الدقيقة.

#### أسئلة مراجعة

1. تريد منح فريق المحللين صلاحية تعديل على مجلد في FS01، والفريق قد يتغير كثيراً. صف التصميم.
   <details><summary>الإجابة</summary>مجموعة عامة للمحللين تضم حساباتهم، تُضاف إلى مجموعة محلية للـ Domain تمثل إذن التعديل على المجلد، ويُمنح الإذن للمجموعة المحلية وحدها (AGDLP).</details>
2. لماذا يفشل تحويل مجموعة عامة إلى شاملة؟
   <details><summary>الإجابة</summary>لأنها عضو في مجموعة عامة أخرى، والمجموعة الشاملة لا يمكن أن تكون عضواً في مجموعة عامة.</details>
3. أُضيف مستخدم إلى مجموعة تمنح الوصول، لكنه ما زال يُرفض. ما السبب الأرجح؟
   <details><summary>الإجابة</summary>رمز دخوله قديم لم يتضمن العضوية الجديدة؛ يجب أن يسجل الدخول من جديد أو تُجدد تذاكر Kerberos.</details>
4. أعاد مسؤول إنشاء حساب موظف حُذف خطأً بالاسم نفسه، لكن الموظف لا يصل إلى ملفاته. لماذا، وما البديل الصحيح؟
   <details><summary>الإجابة</summary>الحساب الجديد له SID جديد، والأذونات مرتبطة بالقديم. البديل استعادة الحساب من سلة المحذوفات بـ `Restore-ADObject` فيعود بالـ SID والعضويات نفسها.</details>
5. مستخدمون عاديون ضموا حواسيب شخصية إلى الـ Domain. ما الإعداد المسؤول وكيف تمنعه؟
   <details><summary>الإجابة</summary>`ms-DS-MachineAccountQuota` بقيمته الافتراضية 10؛ اضبطه على 0 وفوّض ضم الحواسيب لمجموعة محددة على OU معين، أو جهّز الحسابات مسبقاً.</details>

#### اللابات وبنك الأسئلة

- [Lab 02-02: تصميم OUs، والمستخدمون بالجملة، ومجموعات AGDLP، والتفويض، وgMSA، وسلة المحذوفات](../../../windows-server/02-active-directory/02-ous-users-and-groups/labs/win-lab-02-02-ou-delegation-gmsa/README.md) — المستوى الأساسي.
- [Lab 02-02-02: أتمتة الانضمام والانتقال والمغادرة من ملف الموارد البشرية ونظافة الحسابات الخاملة](../../../windows-server/02-active-directory/02-ous-users-and-groups/labs/win-lab-02-02-02-identity-lifecycle-automation/README.md) — المستوى المتوسط.
- بنك الأسئلة: [23 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/az-802/1.3.a.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).
- [الوحدة 02-02: OUs والمستخدمون والمجموعات وحسابات الخدمات](../../../windows-server/02-active-directory/02-ous-users-and-groups/README.md) للشرح بالإنجليزية.
- أقسام مرتبطة: [1.3.b البيئات متعددة الـ Domains والـ Forests](#topic-1.3.b)، و[الفصل 6: تفويض AD وأمان الحسابات](06-security.md).
- Labs إضافية لهذا الموضوع: [WIN 02-02-04](../../../windows-server/02-active-directory/02-ous-users-and-groups/labs/win-lab-02-02-04-service-accounts-and-group-hygiene/README.md) (متقدم).

<a id="topic-1.3.b"></a>
### 1.3.b — إدارة المستخدمين والمجموعات في البيئات متعددة المجالات أو الغابات (Manage users and groups in multi-domain or multi-forest environments)

#### الشرح

تحت الهدف 1.3، تصبح إدارة كائنات الأمان أصعب عندما تتوزع الحسابات والموارد على عدة Domains في Forest واحدة، أو على اثنين من الـ Forests بينهما ثقة (الموضوع 1.2.a). القواعد الأساسية هي نفسها في 1.3.a، لكن **نطاق المجموعة** يصبح العامل الحاسم، وتظهر مفاهيم جديدة: الكتالوج العام، وكائنات الأمان الخارجية، ولاحقات UPN، وتصفية SID.

**داخل Forest واحدة متعددة الـ Domains:**

- **المجموعة العامة (Global)** تضم مستخدمي مجالها فقط، لكنها تُستخدم في الأذونات في أي Domain. فهي «Container الأدوار» لكل Domain.
- **المجموعة الشاملة (Universal)** تجمع مجموعات عامة من عدة Domains، وتُخزن عضويتها في **الكتالوج العام (GC)**، فيُنسخ أي تغيير فيها إلى كل GC في الـ Forest. لذلك يُنصح بأن تحتوي مجموعات عامة لا مستخدمين أفراداً، حتى تبقى عضويتها مستقرة.
- **المجموعة المحلية للـ Domain (Domain local)** في Domain الموارد تقبل مجموعات عامة وشاملة من أي Domain، وتُمنح الإذن. وهذا هو نمط **AGUDLP**.
- **GC ضروري لتسجيل الدخول** في الـ Forest متعددة الـ Domains، لأن الـ Domain Controller تحتاج عضويات المجموعات الشاملة لبناء الرمز، ولأن تسجيل الدخول بـ UPN يحتاج GC لمعرفة Domain المستخدم. البديل في المواقع بلا GC هو UGMC (الموضوع 1.2.b).
- **المجموعات على مستوى المؤسسة:** Enterprise Admins وSchema Admins موجودتان في الـ Root Domain فقط، بينما لكل Domain Domain Admins خاصة به.
- **سيد البنية التحتية** يحدّث الكائنات الوهمية التي تمثل أعضاء من Domains أخرى (الموضوع 1.1.e).

**بين اثنين من الـ Forests:**

- لا يمكن وضع حساب من Forest أخرى إلا في **مجموعة محلية للـ Domain** أو مجموعة محلية على Server. المجموعات العامة والشاملة لا تقبل أعضاء من خارج الـ Forest.
- عند إضافة كائن من الـ Forest الأخرى ينشئ الدليل **كائن أمان خارجياً (Foreign Security Principal, FSP)** في الـ Container `CN=ForeignSecurityPrincipals`، اسمه هو الـ SID الخارجي، ويمثل العضو في المجموعة المحلية.
- **تصفية SID** على الثقة تمنع استخدام `sIDHistory` من الطرف الآخر للحصول على صلاحيات في غابتك.
- **المصادقة الانتقائية** تحدد على أي حواسيب يمكن لمستخدمي الطرف الآخر المصادقة (الموضوع 1.2.a).

**لاحقات UPN البديلة (Alternative UPN suffixes):** تُضاف على مستوى الـ Forest من خصائص *Active Directory Domains and Trusts* أو بالأمر `Set-ADForest`، ليدخل المستخدمون بلاحقة قصيرة أو مطابقة لبريدهم ولنطاقهم الموثق في Microsoft Entra ID، مهما كان مجالهم الفعلي. وفي ثقة الـ Forest، تظهر اللاحقة الجديدة في تبويب *Name Suffix Routing* وقد يلزم تفعيلها ليقبلها الطرف الآخر.

**أدوات الإدارة عبر الـ Domains:** معظم أوامر ActiveDirectory تقبل `-Server` لتحديد الـ Domain أو الوحدة المستهدفة، و`-Credential` عند الحاجة لحساب من الطرف الآخر. البحث على الـ Port 3268 يستعلم GC عن كل الـ Forest (نسخة جزئية من السمات). وفي ADUC يُستخدم *Change Domain*، وفي ADAC يمكن إضافة عقد تنقل لـ Domains متعددة.

**نقل الحسابات بين الـ Domains:** `Move-ADObject` ينقل داخل الـ Domain، ويستطيع النقل بين اثنين من الـ Domains في **الـ Forest نفسها** بالمعامل `-TargetServer` (يتطلب اسم Server كاملاً والوصول إلى سيد RID في الـ Domains الاثنين)، فيحصل كائن الأمان على SID جديد من الـ Domain الهدف. أما النقل بين اثنين من الـ Forests، أو الترحيل المنظم لأعداد كبيرة، فعملية ترحيل بأدوات مخصصة مثل Active Directory Migration Tool (ADMT) القديمة أو أدوات طرف ثالث، وتستخدم `sIDHistory` للحفاظ على الوصول أثناء الانتقال، ثم تُنظف SID history بعد إعادة الأذونات.

**حجم الرمز (Token size):** مستخدم في مئات المجموعات عبر الـ Domains قد يتجاوز رمزه الحد المسموح، فتفشل المصادقة أو الوصول إلى بعض الخدمات. القيمة الافتراضية لـ `MaxTokenSize` في الإصدارات الحديثة 48000 بايت، والحل الجذري تقليل التداخل غير الضروري.

**البعد الهجين:** في الـ Forests المتعددة تُزامن الهويات إلى Microsoft Entra ID بأداة مزامنة واحدة تدعم عدة Forests، ويجب أن تكون UPN فريدة وقابلة للتوجيه في كل الـ Forests.

| المجموعة في Domain الموارد | تقبل مستخدمين من Domain آخر في الـ Forest | تقبل مستخدمين من Forest أخرى (بثقة) |
|---|---|---|
| عامة | لا | لا |
| شاملة | نعم (ومجموعاتهم العامة) | لا |
| محلية للـ Domain | نعم | نعم (كـ FSP) |
| محلية على الـ Server | نعم | نعم |

```mermaid
flowchart LR
    subgraph EMEA["emea.corp.example.com"]
        GE["GG-EMEA-Auditors (Global)"]
    end
    subgraph APAC["apac.corp.example.com"]
        GA["GG-APAC-Auditors (Global)"]
    end
    U["UG-All-Auditors (Universal)<br/>في GC"]
    subgraph LAB["غابة lab.example.net (ثقة غابة)"]
        GP["LAB\GG-Partner-Auditors"]
    end
    subgraph RES["corp.example.com — مجال الموارد"]
        DL["DL-FS01-Audit-Read (Domain local)"]
    end
    GE --> U
    GA --> U
    U --> DL
    GP -- "FSP" --> DL
```

#### مثال عملي

```powershell
# مجموعات عامة في كل مجال، ثم مجموعة شاملة في الجذر
New-ADGroup GG-EMEA-Auditors -GroupScope Global -Path 'OU=Groups,DC=emea,DC=corp,DC=example,DC=com' -Server emea.corp.example.com
New-ADGroup GG-APAC-Auditors -GroupScope Global -Path 'OU=Groups,DC=apac,DC=corp,DC=example,DC=com' -Server apac.corp.example.com
New-ADGroup UG-All-Auditors  -GroupScope Universal -Path 'OU=Groups,OU=Corp,DC=corp,DC=example,DC=com' -Server corp.example.com

$emea = Get-ADGroup GG-EMEA-Auditors -Server emea.corp.example.com
$apac = Get-ADGroup GG-APAC-Auditors -Server apac.corp.example.com
Add-ADGroupMember -Identity UG-All-Auditors -Members $emea, $apac -Server corp.example.com
Add-ADGroupMember -Identity DL-FS01-Audit-Read -Members UG-All-Auditors -Server corp.example.com

# عضو من غابة الشريك: يُضاف بالـ SID أو بكائنه من وحدة تحكم في الغابة الأخرى
$partner = Get-ADGroup GG-Partner-Auditors -Server dc01.lab.example.net -Credential (Get-Credential LAB\Administrator)
Add-ADGroupMember -Identity DL-FS01-Audit-Read -Members $partner -Server corp.example.com

# لاحقة UPN بديلة على مستوى الغابة
Set-ADForest -Identity corp.example.com -UPNSuffixes @{Add='example.com'}

# بحث في كل الغابة عبر GC
Get-ADUser -Filter "UserPrincipalName -like '*@example.com'" -Server dc01.corp.example.com:3268 | Select-Object Name, DistinguishedName
```

```text
PS C:\> Get-ADObject -SearchBase 'CN=ForeignSecurityPrincipals,DC=corp,DC=example,DC=com' -Filter * | Select-Object Name
Name
----
S-1-5-11
S-1-5-21-1111111111-2222222222-3333333333-1108
```

المخرجات تمثيلية، والـ SID الثاني مثال مختلق. الكائن `S-1-5-11` (Authenticated Users) موجود افتراضياً، والثاني يمثل مجموعة الشريك. وفي ADUC تظهر الكائنات الخارجية بأسمائها المترجمة إذا كانت الثقة سليمة.

#### الأخطاء الشائعة

- محاولة إضافة مستخدمين من Domain أو Forest أخرى إلى مجموعة عامة.
- وضع آلاف المستخدمين مباشرة في مجموعة شاملة، فيتضخم نسخ GC مع كل تغيير.
- غياب GC أو UGMC في موقع فرعي في Forest متعددة الـ Domains، فيفشل الدخول عند انقطاع الـ Link.
- إضافة لاحقة UPN على الـ Forest ونسيان تفعيلها في توجيه لاحقات الأسماء على ثقة الـ Forest.
- إبقاء `sIDHistory` بعد اكتمال الترحيل، أو تعطيل تصفية SID بشكل دائم.
- تشغيل أوامر ActiveDirectory دون `-Server` فتُنفذ على Domain المسؤول نفسه لا على الـ Domain المقصود.

#### استكشاف الأعطال

1. **«لا يمكن إضافة العضو»:** تحقق من نطاق المجموعة ومن موقع العضو (Domain أو Forest أخرى) وفق الجدول.
2. **الدخول بـ UPN يفشل:** تأكد من وجود GC يمكن الوصول إليه، ومن تفرد UPN في الـ Forest، ومن توجيه اللاحقة في الثقة.
3. **مستخدم من الـ Forest الأخرى يُرفض رغم العضوية:** تحقق من المصادقة الانتقائية وإذن Allowed to Authenticate، ومن أن FSP ظاهر في المجموعة.
4. **FSP يظهر SID دون اسم:** الثقة معطلة أو حل DNS للطرف الآخر فاشل؛ اختبر بـ `nltest /sc_verify:lab.example.net`.
5. **مشكلات رمز كبير:** `whoami /groups` لعدد المجموعات، وراجع أحداث Kerberos المتعلقة بحجم الرمز.

#### نقاط مهمة للامتحان

- العامة: أعضاء من مجالها فقط؛ الشاملة: من كل الـ Forest وفي GC؛ المحلية للـ Domain: من أي Domain أو Forest موثوقة وتُمنح الأذونات.
- الأعضاء من Forest أخرى يُمثَّلون بكائنات FSP في `CN=ForeignSecurityPrincipals` ولا يدخلون إلا مجموعات محلية.
- GC مطلوب للدخول بـ UPN ولعضويات المجموعات الشاملة؛ UGMC بديل في المواقع الصغيرة.
- لاحقات UPN البديلة تُضاف على الـ Forest (`Set-ADForest -UPNSuffixes`) وتُوجَّه عبر ثقة الـ Forest.
- `Move-ADObject -TargetServer` ينقل بين Domains الـ Forest نفسها فقط؛ وبين الـ Forests يكون الترحيل بأدوات مخصصة مع `sIDHistory` وتصفية SID في الحسبان.

#### أسئلة مراجعة

1. مدققون من ثلاثة Domains في الـ Forest يحتاجون قراءة مجلد في الـ Root Domain. صمم المجموعات بأقل نسخ ممكن إلى GC.
   <details><summary>الإجابة</summary>مجموعة عامة في كل Domain تضم مدققيه، ومجموعة شاملة تضم المجموعات العامة الثلاث فقط، تُضاف إلى مجموعة محلية للـ Domain في الـ Root تملك إذن القراءة. عضوية الشاملة لا تتغير عند تغير الأفراد.</details>
2. حاولت إضافة مجموعة من Forest شريكة إلى مجموعة شاملة في غابتك ففشلت العملية. لماذا، وما البديل؟
   <details><summary>الإجابة</summary>المجموعات الشاملة والعامة لا تقبل أعضاء من Forest أخرى؛ ضع مجموعة الشريك في مجموعة محلية للـ Domain وامنحها الإذن.</details>
3. المستخدمون في `emea.corp.example.com` يريدون الدخول بـ `@example.com`. ما الخطوة؟
   <details><summary>الإجابة</summary>إضافة `example.com` لاحقةَ UPN بديلة على مستوى الـ Forest، ثم تحديث UPN للمستخدمين، والتأكد من تفرد القيم في الـ Forest.</details>
4. فرع بلا GC في Forest متعددة الـ Domains، وانقطع الـ Link فتعذر الدخول على مستخدمين لم يدخلوا من قبل. هل يحل UGMC المشكلة؟
   <details><summary>الإجابة</summary>جزئياً: UGMC يخزن عضويات المستخدمين بعد أول دخول ناجح فقط، فمن لم يدخل قبل الانقطاع يحتاج GC. الحل الكامل جعل وحدة الفرع GC.</details>
5. ماذا يمثل كائن اسمه SID في الـ Container ForeignSecurityPrincipals؟
   <details><summary>الإجابة</summary>كائن أمان من Domain خارج الـ Forest (عبر ثقة) أُضيف إلى مجموعة محلية أو مُنح إذناً، أو هوية معروفة مثل Authenticated Users.</details>

#### اللابات وبنك الأسئلة

- [Lab 02-05: DNS بين الـ Forests وثقة Forest بمصادقة انتقائية](../../../windows-server/02-active-directory/05-trusts-and-dns-integration/labs/win-lab-02-05-forest-trust-dns/README.md) — المستوى المتوسط.
- [Lab 02-05-03: استكشاف أعطال ثقة الـ Forest وتوجيه اللاحقات](../../../windows-server/02-active-directory/05-trusts-and-dns-integration/labs/win-lab-02-05-03-trust-troubleshooting/README.md) — المستوى المتقدم.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/az-802/1.3.b.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).
- [الوحدة 02-02: OUs والمستخدمون والمجموعات](../../../windows-server/02-active-directory/02-ous-users-and-groups/README.md) و[الوحدة 02-05: الثقات ودمج DNS](../../../windows-server/02-active-directory/05-trusts-and-dns-integration/README.md) للشرح بالإنجليزية.
- أقسام مرتبطة: [1.2.a الثقة](#topic-1.2.a)، و[1.3.a المستخدمون والمجموعات](#topic-1.3.a).
- Labs إضافية لهذا الموضوع: [WIN 02-05-04](../../../windows-server/02-active-directory/05-trusts-and-dns-integration/labs/win-lab-02-05-04-child-domain-trust-and-cross-domain-groups/README.md) (أساسي).

<a id="topic-1.3.c"></a>
### 1.3.c — اختيار حسابات الخدمات وإدارتها (Select and manage service accounts)

#### الشرح

تحت الهدف 1.3، **حساب الخدمة (Service account)** هو الهوية التي تعمل بها خدمة Windows أو مهمة مجدولة أو مجمع تطبيقات IIS أو خدمة SQL Server. والسؤال في الامتحان والعمل واحد: **أي نوع من الحسابات أختار لهذه الحالة؟** الخيار الخاطئ يؤدي إما إلى صلاحيات زائدة، وإما إلى كلمة مرور ثابتة لا تتغير لسنوات يستطيع المهاجم كسرها.

**الحسابات المحلية المضمنة:**

- **LocalSystem:** أعلى صلاحية على الجهاز، ويظهر على الشبكة بهوية حساب الحاسوب (`CORP\WEB01$`). لا يُستخدم إلا لخدمات النظام التي تحتاجه فعلاً.
- **LocalService:** صلاحيات محلية محدودة، ويظهر على الشبكة بهوية مجهولة.
- **NetworkService:** صلاحيات محلية محدودة، ويظهر على الشبكة بهوية حساب الحاسوب.
- **الحسابات الافتراضية (Virtual accounts):** بصيغة `NT SERVICE\<اسم الخدمة>`، يديرها النظام تلقائياً بلا كلمة مرور، ولكل خدمة هويتها المحلية المستقلة، وتظهر على الشبكة بهوية الحاسوب. وهي الافتراضية لخدمات SQL Server الحديثة، ومجمعات IIS تستخدم مفهوماً مشابهاً بهوية `IIS AppPool\<الاسم>`.

**حسابات الـ Domain المُدارة:**

- **حساب الخدمة المُدار المستقل (standalone Managed Service Account, sMSA):** ظهر في Windows Server 2008 R2، يعمل على **حاسوب واحد** فقط، وكلمة مروره يديرها الحاسوب وتتغير تلقائياً. حل قديم يحل محله gMSA في الغالب.
- **حساب الخدمة المُدار للمجموعة (group Managed Service Account, gMSA):** منذ Windows Server 2012. يعمل على **عدة حواسيب** (مزرعة ويب، عقد مجموعة تجاوز فشل، Servers مهام). تحسب الـ Domain Controllers كلمة مروره من **مفتاح Root خدمة توزيع المفاتيح (KDS root key)**، وهي عشوائية طويلة ومعقدة، وتتغير كل 30 يوماً افتراضياً (تُحدد الفترة بالمعامل `-ManagedPasswordIntervalInDays` عند الإنشاء فقط). الحواسيب المسموح لها بقراءة كلمة المرور تُحدد في `PrincipalsAllowedToRetrieveManagedPassword`، ويفضل أن تكون مجموعة. لا يُستخدم للدخول التفاعلي، ولا يدعمه كل تطبيق.
- **حساب الخدمة المُدار المفوَّض (delegated Managed Service Account, dMSA):** جديد في Windows Server 2025. صُمم لـ **ترحيل** حساب خدمة تقليدي (مستخدم عادي بكلمة مرور ثابتة) إلى حساب مُدار دون إعادة إعداد التطبيق من الصفر: يرتبط الحساب الجديد بهوية الجهاز، ويُعطَّل استخدام كلمة مرور الحساب القديم بعد اكتمال الترحيل، فلا يفيد سرقتها. يتطلب Windows Server 2025 (Domain Controllers وServers) ومفتاح KDS، وعضوية Domain Admins أو Enterprise Admins أو صلاحيات مكافئة لإنشائه أو الترحيل إليه، ولا يُحذف الحساب القديم بعد الترحيل لأنه قد يلزم للتراجع. وبما أنه ميزة حديثة، نُشرت في 2025 ملاحظات أمنية (عُرفت باسم BadSuccessor) حول إساءة استخدام صلاحية إنشاء هذا النوع من الكائنات داخل OUs؛ لذلك راجع من يملك صلاحية إنشاء الكائنات في كل OU، وطبّق آخر التحديثات الأمنية.

**حساب مستخدم عادي كحساب خدمة:** ما زال شائعاً لتطبيقات لا تدعم الحسابات المُدارة. مخاطره: كلمة مرور ثابتة يعرفها أشخاص، وتسجيل **اسم مبدأ خدمة (Service Principal Name, SPN)** عليه يجعله هدفاً لهجوم Kerberoasting (طلب تذكرة خدمة وكسر كلمة المرور دون اتصال). إذا اضطررت إليه: كلمة مرور طويلة جداً وعشوائية، وPolicy كلمات مرور دقيقة خاصة، ومنع الدخول التفاعلي وعبر RDP بالـ Group Policy، وعدم إضافته إلى مجموعات مميزة، وتفعيل *Account is sensitive and cannot be delegated* إن لم يحتج التفويض، ثم التخطيط لترحيله إلى gMSA أو dMSA.

**اسم مبدأ الخدمة (SPN):** يربط خدمة على Host بحساب، مثل `HTTP/web.corp.example.com`. يُدار بالأمر `setspn` (`-S` للإضافة بعد التحقق من التكرار، و`-L` للعرض، و`-X` للبحث عن المكرر). SPN المكرر على حسابين يكسر مصادقة Kerberos لتلك الخدمة.

| الحالة | الاختيار المناسب |
|---|---|
| خدمة على Server واحد لا تحتاج هوية شبكة خاصة | حساب افتراضي `NT SERVICE\…` |
| مزرعة IIS على اثنين من الـ Servers تصل إلى SQL بهوية واحدة | gMSA |
| مهمة مجدولة على Server تقرأ مشاركة شبكية | gMSA |
| تطبيق قديم بحساب مستخدم ثابت، والوحدات بإصدار 2025 | ترحيل إلى dMSA |
| تطبيق لا يدعم الحسابات المُدارة إطلاقاً | حساب مستخدم مُحصَّن بـ Policy دقيقة |
| خدمة نظام تحتاج صلاحية كاملة على الجهاز | LocalSystem فقط عند الضرورة |

```mermaid
flowchart TD
    A["خدمة تحتاج هوية"] --> B{"تحتاج الوصول إلى موارد شبكية بهوية خاصة؟"}
    B -- "لا" --> C["حساب افتراضي NT SERVICE أو NetworkService"]
    B -- "نعم" --> D{"تعمل على أكثر من خادم أو مهمة مجدولة؟"}
    D -- "نعم" --> E["gMSA + مفتاح KDS"]
    D -- "خادم واحد" --> E
    A --> F{"حساب مستخدم قديم قائم؟"}
    F -- "نعم والوحدات 2025" --> G["dMSA: ترحيل ثم إكمال"]
    F -- "التطبيق لا يدعم الحسابات المُدارة" --> H["حساب مستخدم مُحصَّن + FGPP + لا دخول تفاعلي"]
```

#### مثال عملي

gMSA لمزرعة الويب WEB01 وWEB02، ثم مهمة مجدولة تعمل به:

```powershell
# مرة واحدة في الغابة: مفتاح KDS (في الإنتاج ينتظر نحو 10 ساعات لينتشر)
Add-KdsRootKey -EffectiveImmediately
# في معمل معزول بوحدة تحكم واحدة فقط يمكن تقديم الوقت:
# Add-KdsRootKey -EffectiveTime ((Get-Date).AddHours(-10))

New-ADGroup GG-gMSA-Web-Hosts -GroupScope Global -Path 'OU=Groups,OU=Corp,DC=corp,DC=example,DC=com'
Add-ADGroupMember GG-gMSA-Web-Hosts -Members 'WEB01$', 'WEB02$'

New-ADServiceAccount -Name gmsa-web -DNSHostName gmsa-web.corp.example.com `
    -PrincipalsAllowedToRetrieveManagedPassword GG-gMSA-Web-Hosts `
    -ServicePrincipalNames 'HTTP/web.corp.example.com'

# على WEB01 (بعد إعادة التشغيل أو تحديث تذاكر الحاسوب لتظهر العضوية الجديدة)
klist purge -li 0x3e7
Install-ADServiceAccount -Identity gmsa-web
Test-ADServiceAccount -Identity gmsa-web

# مهمة مجدولة بهوية gMSA: نوع الدخول Password ولا تُعطى كلمة مرور
$principal = New-ScheduledTaskPrincipal -UserId 'CORP\gmsa-web$' -LogonType Password
$action    = New-ScheduledTaskAction -Execute 'pwsh.exe' -Argument '-File C:\Jobs\Export-Report.ps1'
$trigger   = New-ScheduledTaskTrigger -Daily -At 02:00
Register-ScheduledTask -TaskName 'Nightly report' -Action $action -Trigger $trigger -Principal $principal
```

```text
PS C:\> Test-ADServiceAccount -Identity gmsa-web
True

PS C:\> Get-ADServiceAccount gmsa-web -Properties PrincipalsAllowedToRetrieveManagedPassword, ManagedPasswordIntervalInDays |
>> Format-List Name, ManagedPasswordIntervalInDays, PrincipalsAllowedToRetrieveManagedPassword
Name                                       : gmsa-web
ManagedPasswordIntervalInDays              : 30
PrincipalsAllowedToRetrieveManagedPassword : {CN=GG-gMSA-Web-Hosts,OU=Groups,OU=Corp,DC=corp,DC=example,DC=com}
```

المخرجات تمثيلية. ولتشغيل مجمع IIS أو خدمة بالحساب يُكتب `CORP\gmsa-web$` ويُترك حقل كلمة المرور فارغاً. ولترحيل حساب قديم إلى dMSA على Windows Server 2025 تُستخدم أوامر وحدة ActiveDirectory حسب وثائق Microsoft: `New-ADServiceAccount -Name <dMSA> -DNSHostName <FQDN> -CreateDelegatedServiceAccount -KerberosEncryptionType AES256`، ثم `Start-ADServiceAccountMigration -Identity <dMSA> -SupersededAccount <DN الحساب القديم>`، ثم بعد التأكد `Complete-ADServiceAccountMigration` بالمعاملين نفسيهما فيُعطَّل الحساب القديم؛ وللتراجع `Undo-ADServiceAccountMigration` و`Reset-ADServiceAccountMigration`. وتحتاج الأجهزة المستخدمة له قيمة السجل `DelegatedMSAEnabled = 1` تحت `HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System\Kerberos\Parameters`.

#### الأخطاء الشائعة

- تشغيل الخدمات بحساب Domain Admin «حتى تعمل».
- إنشاء gMSA قبل وجود مفتاح KDS أو قبل انتشاره، فيفشل `Install-ADServiceAccount`.
- إضافة الـ Server إلى مجموعة المسموح لهم دون إعادة تشغيله أو تحديث تذاكره، فلا يرى العضوية الجديدة.
- كتابة كلمة مرور في حقل الخدمة لـ gMSA، أو نسيان علامة `$` في آخر الاسم.
- تسجيل SPN نفسه على حسابين، فتفشل مصادقة Kerberos.
- استخدام `-EffectiveImmediately` ثم توقع العمل الفوري في بيئة إنتاج بعدة Domain Controllers.

#### استكشاف الأعطال

1. **`Test-ADServiceAccount` يعيد False:** تحقق من أن الحاسوب (أو مجموعته) في `PrincipalsAllowedToRetrieveManagedPassword`، وأن تذاكره محدثة، وأن مفتاح KDS موجود (`Get-KdsRootKey`) وفعّال.
2. **الخدمة لا تبدأ بهوية gMSA:** امنح الحساب حق *Log on as a service* إن كان مقيداً بـ Group Policy، وتأكد من الاسم بصيغة `DOMAIN\name$`.
3. **أخطاء Kerberos للخدمة:** `setspn -L CORP\gmsa-web$` و`setspn -X` للبحث عن SPN مكرر.
4. **مهمة مجدولة لا تعمل:** نوع الدخول يجب أن يكون Password مع gMSA، وتحقق من سجل *TaskScheduler/Operational*.
5. **جرد الحسابات الخطرة:** `Get-ADUser -Filter 'ServicePrincipalName -like "*"' -Properties ServicePrincipalName, PasswordLastSet` يكشف حسابات المستخدمين التي تحمل SPN وكلمات مرورها القديمة.

#### نقاط مهمة للامتحان

- sMSA لحاسوب واحد، وgMSA لعدة حواسيب ومهام مجدولة، وdMSA في Windows Server 2025 لترحيل الحسابات التقليدية.
- gMSA يحتاج مفتاح KDS (`Add-KdsRootKey`)، ثم `New-ADServiceAccount` و`Install-ADServiceAccount` و`Test-ADServiceAccount`.
- فترة تغيير كلمة مرور gMSA الافتراضية 30 يوماً وتُحدد عند الإنشاء فقط.
- الحسابات الافتراضية `NT SERVICE\…` بلا كلمة مرور، وتظهر على الشبكة بهوية الحاسوب.
- حساب المستخدم الذي يحمل SPN هدف Kerberoasting؛ والبديل حساب مُدار.

#### أسئلة مراجعة

1. مزرعة IIS من ثلاثة Servers تتصل بقاعدة SQL بهوية واحدة، والتطبيق يدعم الحسابات المُدارة. ما الخيار؟
   <details><summary>الإجابة</summary>gMSA تُضاف خوادمه الثلاثة (عبر مجموعة) إلى `PrincipalsAllowedToRetrieveManagedPassword`، ويُشغَّل به مجمع التطبيقات.</details>
2. نفذت `Add-KdsRootKey -EffectiveImmediately` ثم أنشأت gMSA فوراً في بيئة بست Domain Controllers، وفشل التثبيت. لماذا؟
   <details><summary>الإجابة</summary>لأن المفتاح لا يصبح صالحاً للاستخدام إلا بعد نحو عشر ساعات حتى ينتشر إلى كل الوحدات؛ يجب الانتظار.</details>
3. أُضيف WEB03 إلى مجموعة الـ Hosts، لكن `Test-ADServiceAccount` يعيد False عليه. ما الإصلاح الأسرع؟
   <details><summary>الإجابة</summary>تحديث عضويات الحاسوب: إعادة التشغيل، أو مسح تذاكر حساب النظام بالأمر `klist purge -li 0x3e7`، ثم إعادة الاختبار.</details>
4. تطبيق قديم يعمل بحساب مستخدم كلمة مروره لم تتغير منذ سنوات، والوحدات كلها بإصدار 2025. ما الخيار الحديث؟
   <details><summary>الإجابة</summary>ترحيله إلى dMSA، فيرتبط الحساب بهوية الجهاز ويتوقف الاعتماد على كلمة مرور الحساب القديم.</details>
5. خدمة على Server واحد تحتاج فقط صلاحيات محلية محدودة. ما أبسط هوية آمنة؟
   <details><summary>الإجابة</summary>حساب افتراضي `NT SERVICE\<اسم الخدمة>`، لأنه بلا كلمة مرور ويديره النظام ويعزل صلاحيات الخدمة.</details>

#### اللابات وبنك الأسئلة

- [Lab 02-02: تصميم OUs، ومجموعات AGDLP، والتفويض، وgMSA، وسلة المحذوفات](../../../windows-server/02-active-directory/02-ous-users-and-groups/labs/win-lab-02-02-ou-delegation-gmsa/README.md) — المستوى الأساسي.
- [Lab 01-02-02: وحدة جرد CIM وتقارير HTML/CSV ومهمة مجدولة بهوية gMSA](../../../windows-server/01-fundamentals/02-powershell-administration/labs/win-lab-01-02-02-cim-inventory-reporting/README.md) — المستوى المتوسط.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/az-802/1.3.c.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).
- [الوحدة 02-02: OUs والمستخدمون والمجموعات وحسابات الخدمات](../../../windows-server/02-active-directory/02-ous-users-and-groups/README.md) للشرح بالإنجليزية.
- أقسام مرتبطة: [1.3.a المستخدمون والمجموعات](#topic-1.3.a)، و[الفصل 6: بروتوكولات المصادقة وأمان الحسابات](06-security.md).
- Labs إضافية لهذا الموضوع: [WIN 02-02-04](../../../windows-server/02-active-directory/02-ous-users-and-groups/labs/win-lab-02-02-04-service-accounts-and-group-hygiene/README.md) (متقدم).

<a id="topic-1.4.a"></a>
### 1.4.a — تطبيق نهج المجموعة (Implement Group Policy)

#### الشرح

يقع الموضوع تحت الهدف 1.4 «إدارة Windows Server باستخدام الـ Group Policy المعتمدة على الـ Domain». **الـ Group Policy** آلية مركزية لفرض الإعدادات على الحواسيب والمستخدمين المنضمين إلى الـ Domain: إعدادات الأمان، والسجل، والـ Scripts، وقيود سطح المكتب، والـ Firewall، وغيرها. ووحدة العمل هي **كائن الـ Group Policy (Group Policy Object, GPO)**.

**تشريح GPO:** لكل GPO معرّف GUID وجزءان يجب أن يبقيا متطابقين:

- **Container النهج (Group Policy Container, GPC):** كائن في الدليل تحت `CN=Policies,CN=System,DC=corp,DC=example,DC=com`، يحمل الاسم والحالة والإصدار والأذونات وWMI Links.
- **Template النهج (Group Policy Template, GPT):** مجلد في `SYSVOL\<domain>\Policies\{GUID}` يحمل الإعدادات الفعلية والملف `gpt.ini` الذي يحمل رقم الإصدار.

الجزء الأول ينسخه محرك AD والثاني تنسخه DFSR، فإذا اختلف رقما الإصدار بينهما على وحدة ما فقد يطبق الـ Client إعدادات ناقصة. ولكل GPO قسمان: **Computer Configuration** يطبق عند إقلاع الحاسوب وفي التحديث الدوري، و**User Configuration** يطبق عند دخول المستخدم وفي التحديث الدوري. وفي كل قسم عقدتا **Policies** (النُهج الحقيقية) و**Preferences** (التفضيلات، الموضوع 1.4.b).

**الربط والترتيب LSDOU:** لا يطبَّق GPO إلا إذا **رُبط (Link)** بموقع (Site) أو Domain أو OU. ويعالج الـ Client النُهج بالترتيب: النهج المحلي (Local) ثم الموقع ثم الـ Domain ثم OUs من الأب إلى الابن. عند التعارض **يفوز الأخير**، أي الأقرب إلى الكائن. وداخل الـ Container الواحدة يحدد **ترتيب الربط (Link order)**: الرقم 1 أعلى أولوية لأنه يعالج آخراً.

**تغيير الـ Default Route:**

- **منع التوريث (Block Inheritance)** على Domain أو OU يمنع النُهج المرتبطة بالـ Containers الأعلى.
- **الفرض (Enforced)** على ربط معين يجعل النهج لا يُمنع بمنع التوريث، ويفوز على النُهج الأدنى المتعارضة معه.
- **تعطيل الربط** أو تعطيل نصف GPO (إعدادات الحاسوب أو المستخدم) لتسريع المعالجة.
- **التصفية الأمنية (Security filtering):** النهج يطبَّق على من يملك إذني *Read* و*Apply group policy*. افتراضياً Authenticated Users. ومنذ التحديث الأمني MS16-072 تقرأ الحواسيب نُهج المستخدم بهوية الحاسوب، فإذا حذفت Authenticated Users واستبدلت بها مجموعة مستخدمين، يجب أن تبقى **Read** لـ Authenticated Users أو Domain Computers وإلا لن يطبَّق النهج.
- **مرشحات WMI (WMI filters):** استعلام WQL يُقيَّم على الـ Client، مثل نوع النظام أو إصداره؛ مرشح واحد لكل GPO، وكلفته وقت إضافي في المعالجة.
- **معالجة الاسترجاع (Loopback processing):** إعداد في قسم الحاسوب يجعل إعدادات **المستخدم** تُؤخذ من النُهج التي تنطبق على كائن **الحاسوب** (أي المرتبطة بالـ OU الذي يقع فيه الحاسوب): وضع *Merge* يضيفها فوق نُهج المستخدم العادية، ووضع *Replace* يستبدلها. يُستخدم لـ Servers Remote Desktop وأجهزة الأكشاك.

**التحديث:** تُحدَّث النُهج في الخلفية كل 90 دقيقة مع إزاحة عشوائية حتى 30 دقيقة على الأعضاء، وكل 5 دقائق على الـ Domain Controllers. وتُعاد إعدادات الأمان كل 16 ساعة حتى دون تغيير. وبعض الإعدادات لا تطبَّق إلا في المعالجة الأمامية (Foreground) عند الإقلاع أو الدخول، مثل تثبيت البرامج وإعادة توجيه المجلدات. للتحديث الفوري: `gpupdate /force` محلياً، أو `Invoke-GPUpdate` عن بعد، أو *Group Policy Update* على OU من GPMC (يحتاج قواعد الـ Firewall الخاصة بالمهام المجدولة عن بعد وWMI). وكشف الـ Links البطيئة افتراضيه 500 كيلوبت في الثانية، وبعض الامتدادات لا تُعالج على Link بطيء.

**النُهج الافتراضية:** *Default Domain Policy* المرتبط بالـ Domain، وفيه **Policy كلمات المرور وقفل الحسابات وKerberos** لحسابات الـ Domain؛ هذه الـ Policies تُقرأ من مستوى الـ Domain فقط، وللاستثناءات تُستخدم Policies كلمات المرور الدقيقة (الفصل 6). و*Default Domain Controllers Policy* المرتبط بـ OU الـ Domain Controllers، وفيه حقوق المستخدمين على الوحدات. يُفضل عدم حشو النهجين بإعدادات أخرى وإنشاء GPOs مستقلة.

**الـ Templates الإدارية والمخزن المركزي:** إعدادات *Administrative Templates* معرفة في ملفات **ADMX** (المحايدة للغة) و**ADML** (اللغة). المخزن المركزي (Central Store) هو المجلد `\\corp.example.com\SYSVOL\corp.example.com\Policies\PolicyDefinitions`، ويجعل كل المسؤولين يرون الـ Templates نفسها مهما كان نظام حاسوبهم.

**الإدارة:** أداة *Group Policy Management Console* (GPMC)، ومحرر *Group Policy Management Editor*، و*Group Policy Modeling* لمحاكاة النتيجة قبل التطبيق، و*Group Policy Results* لما طُبق فعلاً. و**GPOs الأولية (Starter GPOs)** Templates لإعدادات الـ Templates الإدارية. والـ Backup بـ `Backup-GPO` يحفظ الإعدادات والأذونات دون الـ Links، والاستعادة بـ `Restore-GPO`، والنسخ إلى Domain آخر بـ `Import-GPO` مع جدول ترحيل (Migration table) للمسارات والأسماء. وتفويض الإنشاء والربط والتعديل يتم من GPMC أو بعضوية *Group Policy Creator Owners*.

```mermaid
flowchart LR
    L["1. Local GPO"] --> S["2. Site GPOs"]
    S --> D["3. Domain GPOs<br/>Default Domain Policy"]
    D --> O1["4. OU=Corp"]
    O1 --> O2["5. OU=Servers (الأقرب يفوز)"]
    E["ربط Enforced في المجال"] -. "يتجاوز Block Inheritance<br/>ويفوز على الأدنى" .-> O2
```

#### مثال عملي

GPO أساس لـ Servers Windows Server 2025 في OU الـ Servers، مفروض، ومصفى لمجموعة، مع تحديث وتقرير:

```powershell
$ou = 'OU=Servers,OU=Corp,DC=corp,DC=example,DC=com'
New-GPO -Name 'CORP-C-Servers-Baseline' -Comment 'Server baseline: RDP NLA, screen lock'
Set-GPRegistryValue -Name 'CORP-C-Servers-Baseline' `
    -Key 'HKLM\Software\Policies\Microsoft\Windows NT\Terminal Services' -ValueName UserAuthentication -Type DWord -Value 1
(Get-GPO -Name 'CORP-C-Servers-Baseline').GpoStatus = 'UserSettingsDisabled'
New-GPLink -Name 'CORP-C-Servers-Baseline' -Target $ou -LinkEnabled Yes -Order 1
Set-GPLink -Name 'CORP-C-Servers-Baseline' -Target $ou -Enforced Yes

# تصفية أمنية آمنة مع MS16-072: Read للجميع، وApply لمجموعة الخوادم فقط
Set-GPPermission -Name 'CORP-C-Servers-Baseline' -TargetName 'Authenticated Users' -TargetType Group -PermissionLevel GpoRead -Replace
Set-GPPermission -Name 'CORP-C-Servers-Baseline' -TargetName 'GG-Servers-Baseline' -TargetType Group -PermissionLevel GpoApply

# المخزن المركزي (مرة واحدة)
Copy-Item C:\Windows\PolicyDefinitions -Destination \\corp.example.com\SYSVOL\corp.example.com\Policies\ -Recurse

Invoke-GPUpdate -Computer WEB01 -RandomDelayInMinutes 0 -Force
Get-GPResultantSetOfPolicy -Computer WEB01 -ReportType Html -Path C:\Reports\WEB01-rsop.html
Backup-GPO -Name 'CORP-C-Servers-Baseline' -Path \\fs01\GPOBackups
```

مرشح WMI يُنشأ من GPMC ← *WMI Filters* ← *New*، بالاستعلام `SELECT * FROM Win32_OperatingSystem WHERE Version LIKE "10.0.26100%" AND ProductType = "3"` (رقم البناء 26100 هو Windows Server 2025، و`ProductType` 3 Server عضو و2 Domain Controller)، ثم يُربط بالـ GPO من تبويب *Scope*. وعلى WEB01:

```text
C:\> gpresult /r /scope:computer
...
    Applied Group Policy Objects
    -----------------------------
        CORP-C-Servers-Baseline
        Default Domain Policy

    The following GPOs were not applied because they were filtered out
    -------------------------------------------------------------------
        CORP-C-Workstations
            Filtering:  Denied (WMI Filter)
```

المخرجات تمثيلية ومختصرة.

#### الأخطاء الشائعة

- إنشاء GPO وعدم ربطه، أو ربطه بـ Container `CN=Computers` التي ليست OU.
- إزالة Authenticated Users كلياً من التصفية الأمنية، فلا يُقرأ النهج بعد MS16-072.
- وضع Policy كلمات المرور في GPO مرتبط بـ OU والظن أنها ستنطبق على حسابات الـ Domain.
- استخدام Enforced وBlock Inheritance بكثرة حتى يصبح الناتج غير مفهوم.
- وضع إعدادات المستخدم في GPO مرتبط بـ OU حواسيب دون Loopback، ثم التساؤل لماذا لا تُطبق.
- تعديل الـ Templates الإدارية من حواسيب بإصدارات مختلفة دون مخزن مركزي.
- انتظار تطبيق إعداد أمامي (مثل تثبيت برنامج) بعد `gpupdate` دون إعادة إقلاع أو دخول.

#### استكشاف الأعطال

1. **ما الذي طُبق ولماذا:** `gpresult /r` و`gpresult /h report.html`، أو *Group Policy Results* في GPMC؛ ابحث عن *Denied (Security)* و*Denied (WMI Filter)* و*Empty*.
2. **سجل الأحداث:** *Applications and Services Logs ← Microsoft ← Windows ← GroupPolicy ← Operational*، وفي سجل System الحدثان 1058 (تعذر قراءة `gpt.ini` من SYSVOL) و1030 (فشل الاستعلام عن قائمة النُهج).
3. **عدم تطابق الإصدار بين GPC وGPT:** قارن رقم الإصدار في تقرير GPMC تحت *Details* وفي `gpt.ini` على كل وحدة، وتحقق من صحة DFSR لـ SYSVOL.
4. **التحديث عن بعد يفشل:** قواعد الـ Firewall على الـ Client (المهام المجدولة عن بعد وWMI) والوصول إلى RPC.
5. **ترتيب غير متوقع:** `Get-GPInheritance -Target <OU>` يعرض الـ Links الموروثة وترتيبها وحالة منع التوريث.
6. **بطء الدخول:** مرشحات WMI ثقيلة أو كثرة GPOs أو Scripts؛ فعّل تسجيل المعالجة وراجع أزمنة الامتدادات في سجل Operational.

#### نقاط مهمة للامتحان

- ترتيب LSDOU، والأقرب يفوز، وترتيب الربط 1 أعلى أولوية.
- Enforced يتجاوز Block Inheritance؛ والتصفية الأمنية تحتاج Read وApply، ويجب إبقاء Read للحواسيب بعد MS16-072.
- التحديث كل 90 دقيقة + حتى 30 دقيقة عشوائية للأعضاء، وكل 5 دقائق للـ Domain Controllers، وإعدادات الأمان كل 16 ساعة.
- Policy كلمات المرور للـ Domain من GPO مرتبط بالـ Domain فقط؛ والاستثناءات بـ Policies كلمات المرور الدقيقة.
- Loopback: Merge يضيف وReplace يستبدل إعدادات المستخدم حسب نُهج كائن الحاسوب (الـ OU الذي فيه الحاسوب).
- GPO = GPC في AD + GPT في SYSVOL؛ و`Backup-GPO` لا يحفظ الـ Links.

#### أسئلة مراجعة

1. GPO مرتبط بالـ Domain يضبط شاشة القفل على 10 دقائق، وآخر مرتبط بـ OU=Finance يضبطها على 5. ما القيمة لمستخدمي Finance؟ وماذا لو فُرض ربط الـ Domain؟
   <details><summary>الإجابة</summary>5 دقائق لأن OU تُعالج آخراً فتفوز؛ وإذا كان ربط الـ Domain Enforced فتفوز 10 دقائق.</details>
2. استبدلت Authenticated Users بمجموعة مستخدمي المالية في التصفية الأمنية لنهج مستخدمين، فتوقف تطبيقه على الجميع. لماذا؟
   <details><summary>الإجابة</summary>بعد MS16-072 يقرأ الحاسوب نُهج المستخدم بهويته، فيجب أن تملك الحواسيب (Authenticated Users أو Domain Computers) إذن Read؛ أضفه وأبقِ Apply لمجموعة المالية.</details>
3. Servers Remote Desktop يجب أن يحصل كل من يدخل إليها على قيود سطح مكتب خاصة، أياً كان OU حسابه. ما الإعداد؟
   <details><summary>الإجابة</summary>GPO بإعدادات المستخدم المطلوبة مرتبط بـ OU الـ Servers، مع تفعيل Loopback processing بوضع Replace (أو Merge إذا أردت الإضافة إلى نُهج المستخدم العادية).</details>
4. نهج جديد يعمل على Domain Controller ولا يعمل على أخرى في موقع بعيد، وفي سجل الـ Clients الحدث 1058. ما الاتجاه؟
   <details><summary>الإجابة</summary>مشكلة في الوصول إلى GPT في SYSVOL على الوحدة البعيدة، غالباً لأن DFSR لم ينسخ مجلد النهج بعد أو متعطل؛ افحص سجل DFS Replication وتطابق الإصدارات.</details>
5. تريد تطبيق GPO على Servers Windows Server 2025 فقط في OU مختلط. ما الأداة؟
   <details><summary>الإجابة</summary>مرشح WMI يستعلم `Win32_OperatingSystem` عن رقم الإصدار و`ProductType`، يُربط بالـ GPO.</details>

#### اللابات وبنك الأسئلة

- [Lab 02-03: تصميم GPO: المخزن المركزي والفرض والتصفية الأمنية وWMI والاسترجاع والـ Backup](../../../windows-server/02-active-directory/03-group-policy/labs/win-lab-02-03-gpo-design-and-filtering/README.md) — المستوى الأساسي.
- [Lab 02-03-02: استيراد خط أساس أمني وتفضيلات الـ Group Policy والاستهداف](../../../windows-server/02-active-directory/03-group-policy/labs/win-lab-02-03-02-baseline-preferences-targeting/README.md) — المستوى المتوسط.
- [Lab 05-05-02: AD Snapshots واستعادة السمات ونسخ GPO احتياطياً وBitLocker](../../../windows-server/05-security-and-troubleshooting/05-backup-and-disaster-recovery/labs/win-lab-05-05-02-ad-snapshots-gpo-and-bitlocker-recovery/README.md) — المستوى المتوسط.
- [Lab 02-03-03: استكشاف أعطال الـ Group Policy: عدم تطابق SYSVOL ومرشحات WMI والاسترجاع والـ Link البطيء](../../../windows-server/02-active-directory/03-group-policy/labs/win-lab-02-03-03-gpo-troubleshooting/README.md) — المستوى المتقدم.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/az-802/1.4.a.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).
- [الوحدة 02-03: الـ Group Policy](../../../windows-server/02-active-directory/03-group-policy/README.md) للشرح بالإنجليزية.
- أقسام مرتبطة: [1.4.b تفضيلات الـ Group Policy](#topic-1.4.b)، و[الفصل 6: أمان النظام بالـ Group Policy](06-security.md).
- Labs إضافية لهذا الموضوع: [WIN 02-03-04](../../../windows-server/02-active-directory/03-group-policy/labs/win-lab-02-03-04-gpp-items-actions-and-common-options/README.md) (أساسي).

<a id="topic-1.4.b"></a>
### 1.4.b — تطبيق تفضيلات نهج المجموعة (Implement Group Policy preferences)

#### الشرح

تحت الهدف 1.4، **تفضيلات الـ Group Policy (Group Policy Preferences, GPP)** جزء من كل GPO تحت العقدة *Preferences* في قسمي الحاسوب والمستخدم. هي تضبط إعدادات **لا تحتاج إلى ADMX Template**، مثل تعيين محركات الأقراص الشبكية، وإنشاء الاختصارات والملفات والمجلدات، وقيم السجل الحرة، وأعضاء المجموعات المحلية، والطابعات، والخدمات، والمهام المجدولة. والفرق الجوهري عن النُهج: **التفضيل يضبط القيمة ولا يقفلها**.

**النُهج مقابل التفضيلات:**

| البند | النُهج (Policies) | التفضيلات (Preferences) |
|---|---|---|
| الفرض | مفروضة، وتظهر الـ Interface معطلة للمستخدم | قيمة أولية يستطيع المستخدم تغييرها، وتُعاد في التحديث التالي ما لم تُضبط *Apply once* |
| عند إزالة GPO | تُزال (إعدادات مفاتيح `Policies` لا تبقى) | تبقى في الجهاز (Tattooing) إلا مع *Remove this item when it is no longer applied* |
| المصدر | ADMX Templates وإعدادات الأمان | امتدادات جاهزة لأي ملف أو مفتاح أو كائن |
| الاستهداف | التصفية الأمنية وWMI على مستوى GPO كله | إضافة إلى ذلك: استهداف على مستوى العنصر (Item-level targeting) |

**الامتدادات:** تنقسم في كل قسم إلى *Windows Settings* و*Control Panel Settings*. أبرزها في قسم المستخدم: *Drive Maps* (خاص بالمستخدم)، و*Shortcuts*، و*Files*، و*Folders*، و*Registry*، و*Environment*، و*Printers*، و*Scheduled Tasks*، و*Local Users and Groups*. وفي قسم الحاسوب: *Network Shares* و*Services* (خاصان بالحاسوب)، و*Registry*، و*Files*، و*Local Users and Groups*، و*Power Options*، و*Scheduled Tasks*.

**الإجراءات (Actions) — CRUD:**

- **Create:** ينشئ العنصر إن لم يكن موجوداً، ولا يمسه إن وُجد.
- **Replace:** يحذف العنصر ويعيد إنشاءه في كل تطبيق، فيصحح أي تعديل.
- **Update:** يعدّل الخصائص المحددة فقط وينشئ العنصر إن لم يكن موجوداً. هو الافتراضي في معظم العناصر.
- **Delete:** يحذف العنصر.

**خيارات تبويب Common لكل عنصر:**

- *Stop processing items in this extension if an error occurs*.
- *Run in logged-on user's security context (user policy option)*: يلزم لعناصر المستخدم التي تحتاج هويته، مثل تعيين محرك شبكي يتطلب صلاحياته.
- *Remove this item when it is no longer applied*: يحذف العنصر عندما يخرج المستخدم أو الحاسوب من نطاق GPO، ويتطلب أن يكون الإجراء Replace.
- *Apply once and do not reapply*: يطبَّق مرة واحدة فيمكن للمستخدم تغييره بعدها.
- *Item-level targeting*: شروط لتطبيق هذا العنصر وحده.

**الاستهداف على مستوى العنصر (Item-level targeting, ILT):** يمكّن من GPO واحد لكل الأقسام بدلاً من GPO لكل قسم. الأهداف كثيرة، أشهرها: Security Group، وOrganizational Unit، وIP Address Range، وOperating System، وComputer Name، وSite، وWMI Query، وRegistry Match، وPortable Computer، وTime Range. وتُجمع الشروط بـ And وOr مع Is Not، وفي مجموعات (Collections). وكل شرط إضافي يُقيَّم على الـ Client، فلا تبالغ فيها.

**المتغيرات:** حقول التفضيلات تقبل متغيرات مثل `%LogonUser%` و`%ComputerName%` و`%LogonDomain%`، ويعرض مفتاح F3 في حقول المحرر قائمة المتغيرات المتاحة.

**كلمات المرور ممنوعة:** كانت التفضيلات قديماً تسمح بكلمات مرور (في المستخدمين المحليين والخدمات والمهام وتعيين المحركات) تُخزن في SYSVOL في سمة `cpassword` مشفرة بمفتاح AES منشور علناً، فيستطيع أي مستخدم مصادق قراءتها. أزال التحديث الأمني **MS14-025** حقول كلمات المرور من هذه الامتدادات. الحل لكلمات مرور المسؤول المحلي هو **Windows LAPS** (الفصل 6)، وللخدمات gMSA (الموضوع 1.3.c). ويجب البحث عن ملفات XML قديمة في SYSVOL تحمل `cpassword` وحذفها.

**Local Users and Groups مقابل Restricted Groups:** لإضافة مجموعة Domain إلى Administrators المحلية على الـ Servers، عنصر GPP بإجراء Update وخيار *Add to this group* يضيف الأعضاء دون حذف الآخرين، بينما *Restricted Groups* في إعدادات الأمان بقائمة *Members of this group* تستبدل العضوية كلها. والتفضيل أيضاً يحتمل ILT.

**PowerShell:** وحدة GroupPolicy تدعم من التفضيلات **قيم السجل فقط** بالأوامر `Set-GPPrefRegistryValue` و`Get-GPPrefRegistryValue` و`Remove-GPPrefRegistryValue`. أما بقية الامتدادات فتُدار بالمحرر الرسومي.

```mermaid
flowchart TD
    A["GPO: CORP-U-Drive-Maps<br/>مرتبط بـ OU=Users"] --> B["عنصر F: \\fs01\Finance<br/>Action: Update"]
    A --> C["عنصر H: \\fs01\Home\%LogonUser%<br/>Action: Replace + Remove when no longer applied"]
    B --> D{"ILT: عضو في GG-Finance-Users؟"}
    D -- "نعم" --> E["تعيين F:"]
    D -- "لا" --> F["تخطي العنصر فقط"]
    C --> G["يُطبق على الجميع"]
```

#### مثال عملي

GPO واحد يعين محرك المالية لأعضاء مجموعتها فقط، ويضيف مجموعة دعم الـ Servers إلى Administrators المحلية، ويكتب قيمة سجل بـ PowerShell:

1. في GPMC أنشئ `CORP-U-Drive-Maps` واربطه بـ `OU=Users,OU=Corp`.
2. *User Configuration ← Preferences ← Windows Settings ← Drive Maps ← New ← Mapped Drive*: Action = **Update**، Location = `\\fs01.corp.example.com\Finance`، Reconnect مفعل، Label as = `Finance`، Drive Letter = **F:**.
3. تبويب *Common*: فعّل *Run in logged-on user's security context* و*Item-level targeting* ← *Targeting* ← *New Item* ← *Security Group* = `CORP\GG-Finance-Users`.
4. في GPO آخر للـ Servers: *Computer Configuration ← Preferences ← Control Panel Settings ← Local Users and Groups ← New ← Local Group*: Action = **Update**، Group name = `Administrators (built-in)`، *Members ← Add* = `CORP\GG-Server-Support` بإجراء *Add to this group*.
5. قيمة سجل بـ PowerShell:

```powershell
Set-GPPrefRegistryValue -Name 'CORP-U-Drive-Maps' -Context User -Action Update `
    -Key 'HKCU\Software\Corp\Branding' -ValueName CompanyPortal -Type String -Value 'https://portal.corp.example.com' -Order 1
Get-GPPrefRegistryValue -Name 'CORP-U-Drive-Maps' -Context User -Key 'HKCU\Software\Corp\Branding'

# بحث عن بقايا cpassword في SYSVOL (يجب ألا يعيد شيئاً)
Get-ChildItem \\corp.example.com\SYSVOL\corp.example.com\Policies -Recurse -Filter *.xml |
    Select-String -Pattern 'cpassword' | Select-Object Path
```

```text
C:\> gpresult /r /scope:user
...
    Applied Group Policy Objects
    -----------------------------
        CORP-U-Drive-Maps

C:\> net use
Status       Local     Remote                              Network
-------------------------------------------------------------------------------
OK           F:        \\fs01.corp.example.com\Finance     Microsoft Windows Network
```

المخرجات تمثيلية. إن ظهر GPO في النتائج ولم يظهر المحرك، فالمشكلة في العنصر نفسه أو في استهدافه لا في نطاق GPO، وتظهر تفاصيله في سجل Application بمصدر مثل *Group Policy Drive Maps*.

#### الأخطاء الشائعة

- استخدام التفضيلات لإعداد أمني يجب أن يكون مفروضاً، فيغيره المستخدم أو يبقى بعد إزالة GPO.
- اختيار *Remove this item when it is no longer applied* مع إجراء Update؛ الخيار يتطلب Replace.
- استخدام Replace على *Local Users and Groups* مع حذف كل الأعضاء دون قصد، أو استخدام Restricted Groups حيث المطلوب الإضافة فقط.
- عشرات شروط ILT الثقيلة (مثل WMI) في عناصر كثيرة، فيبطء الدخول.
- ترك ملفات XML قديمة فيها `cpassword` في SYSVOL.
- تعيين محرك شبكي دون *Run in logged-on user's security context* عندما يحتاج صلاحيات المستخدم.

#### استكشاف الأعطال

1. **GPO مطبق والعنصر لا:** `gpresult /h` يعرض نتيجة كل امتداد؛ راجع شروط ILT والإجراء.
2. **سجلات الامتدادات:** سجل Application بمصادر *Group Policy <اسم الامتداد>*، وسجل GroupPolicy/Operational لأزمنة المعالجة.
3. **تتبع مفصل:** فعّل من *Computer Configuration ← Policies ← Administrative Templates ← System ← Group Policy ← Logging and tracing* تتبع الامتداد المطلوب على جهاز اختبار.
4. **القيمة ترجع بعد تغيير المستخدم لها:** هذا سلوك التفضيل الطبيعي في كل تحديث؛ استخدم *Apply once* إن أردت قيمة أولية فقط.
5. **العنصر بقي بعد إخراج المستخدم من النطاق:** لم يُضبط *Remove this item…* أو لم يكن الإجراء Replace؛ احذفه بعنصر Delete أو أصلح الإعداد.

#### نقاط مهمة للامتحان

- التفضيلات لا تقفل الإعداد وتبقى بعد إزالة GPO، والنُهج مفروضة ولا تبقى.
- الإجراءات Create وReplace وUpdate وDelete، والافتراضي Update؛ و*Remove this item…* يتطلب Replace.
- الاستهداف على مستوى العنصر (ILT) يقلل عدد GPOs: مجموعة أمنية، OU، مدى IP، نظام تشغيل، WMI، وغيرها.
- MS14-025 أزال كلمات المرور من التفضيلات؛ استخدم Windows LAPS وgMSA بدلاً منها.
- PowerShell يدعم من التفضيلات قيم السجل فقط (`Set-GPPrefRegistryValue`).
- Local Users and Groups بـ Update يضيف دون حذف، وRestricted Groups يستبدل العضوية.

#### أسئلة مراجعة

1. تريد اختصاراً على سطح المكتب لكل المستخدمين يستطيعون حذفه، ولا يعود بعد حذفه. ما الإعداد؟
   <details><summary>الإجابة</summary>عنصر Shortcuts في تفضيلات المستخدم مع تفعيل *Apply once and do not reapply* في تبويب *Common*، فلا يُعاد إنشاؤه بعد أن يحذفه المستخدم. أما إجراء Create وحده فلا يكفي، لأنه يعيد إنشاء الاختصار في التحديث التالي ما دام غير موجود.</details>
2. نقلت مستخدمين من المالية إلى قسم آخر، وتريد أن يختفي محرك F: عنهم تلقائياً. ما الإعداد المطلوب على العنصر؟
   <details><summary>الإجابة</summary>إجراء Replace مع *Remove this item when it is no longer applied*، مع ILT على مجموعة المالية أو ربط GPO بـ OU المالية.</details>
3. مدقق وجد في SYSVOL ملف `Groups.xml` فيه `cpassword`. ما الخطر وما الإجراء؟
   <details><summary>الإجابة</summary>أي مستخدم مصادق يستطيع فك كلمة المرور لأن المفتاح منشور. احذف العنصر أو الملف، وغيّر كلمة مرور الحساب المكشوف فوراً، واستخدم Windows LAPS لإدارة كلمات مرور المسؤول المحلي.</details>
4. تريد إضافة مجموعة دعم إلى Administrators المحلية على كل الـ Servers دون حذف الأعضاء الحاليين. أي طريقة؟
   <details><summary>الإجابة</summary>عنصر Local Users and Groups في تفضيلات الحاسوب بإجراء Update وخيار *Add to this group*؛ أما Restricted Groups بقائمة *Members of this group* فتستبدل العضوية كلها.</details>
5. أي امتدادات التفضيلات يمكن إدارتها بوحدة GroupPolicy في PowerShell؟
   <details><summary>الإجابة</summary>قيم السجل فقط، بالأوامر `Set-GPPrefRegistryValue` و`Get-GPPrefRegistryValue` و`Remove-GPPrefRegistryValue`.</details>

#### اللابات وبنك الأسئلة

- [Lab 02-03-02: استيراد خط أساس أمني وتفضيلات الـ Group Policy والاستهداف على مستوى العنصر](../../../windows-server/02-active-directory/03-group-policy/labs/win-lab-02-03-02-baseline-preferences-targeting/README.md) — المستوى المتوسط.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/az-802/1.4.b.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).
- [الوحدة 02-03: الـ Group Policy](../../../windows-server/02-active-directory/03-group-policy/README.md) (قسم Policies vs Preferences) للشرح بالإنجليزية.
- أقسام مرتبطة: [1.4.a تطبيق الـ Group Policy](#topic-1.4.a)، و[1.3.c حسابات الخدمات](#topic-1.3.c)، و[الفصل 6: Windows LAPS](06-security.md).
- Labs إضافية لهذا الموضوع: [WIN 02-03-04](../../../windows-server/02-active-directory/03-group-policy/labs/win-lab-02-03-04-gpp-items-actions-and-common-options/README.md) (أساسي)، [WIN 02-03-05](../../../windows-server/02-active-directory/03-group-policy/labs/win-lab-02-03-05-gpp-troubleshooting-and-cpassword-audit/README.md) (متقدم).

