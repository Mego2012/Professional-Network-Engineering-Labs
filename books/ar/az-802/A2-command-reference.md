## الملحق A2 — مرجع الأوامر (Command Reference)

يجمع هذا الملحق أوامر PowerShell وأدوات الـ CLI وأوامر Azure CLI المستخدمة في فصول الكتاب، مرتبة حسب الفصل ثم حسب الموضوع داخله، لأن مخطط AZ-802 نفسه مرتب بالـ Domains: إذا كنت تراجع «الفصل 4» تجد أوامر DNS وDHCP كلها في مكان واحد. لكل أمر: صيغته كما استُخدمت في المثال العملي، ووظيفته بالعربية، وLink إلى القسم الذي يشرحه ويعرض مخرجاته. الملحق مرجع سريع لا بديل عن الأقسام؛ فالأمر وحده لا يكفي في سؤال يطلب منك اختيار الأداة الصحيحة أو قراءة مخرجاتها.

**قبل أن تبدأ:**

- **الإصدار:** الصيغ مكتوبة لـ Windows Server 2025 (و2022 حيث يذكر القسم ذلك)، ولوحدات Az وAzure CLI الحالية. أسماء المعاملات في Az وAzure CLI تتغير أحياناً بين الإصدارات، فاستخدم `Get-Help <Cmdlet> -Full` أو `az <group> --help` قبل التشغيل في الإنتاج، وهما المرجع الأخير.
- **صلاحيات التشغيل:** معظم الأوامر تحتاج PowerShell Session مرفوعة الصلاحيات (Run as administrator) على الـ Server نفسه، أو Session Remoting بحساب له الصلاحية على الهدف. أوامر AD DS تحتاج صلاحية مناسبة في الـ Domain، وأوامر Azure تحتاج `Connect-AzAccount` أو `az login` ودور RBAC مناسباً على النطاق.
- **الاعتماد وكلمات المرور:** لا يُكتب أي سر في الأمر نفسه. كلمة مرور DSRM أو المستخدم الأولي تُقرأ بـ `Read-Host -AsSecureString`، والاعتماد الكامل بـ `Get-Credential`. لا تستخدم `ConvertTo-SecureString -AsPlainText` في الـ Scripts، ولا تحفظ مفاتيح حسابات التخزين أو أسرار Service principals في ملفات.
- **القيم في الأمثلة:** الأسماء مثل `corp.example.com` و`DC01` و`rg-arc-branch` مأخوذة من أمثلة الفصول، والعناوين كلها من النطاقات الخاصة (RFC 1918) أو نطاقات التوثيق. ما بين علامتي `< >` قيمة تستبدلها بقيمتك، وثلاث نقاط `...` تعني أن بقية المعاملات في القسم المرتبط.
- **سطر واحد وعدة أوامر:** إذا جمعت خانة أمرين بعلامة `/` فهما أمران مستقلان يُستخدمان معاً عادة، وكلمة «ثم» تعني تسلسلاً يُنفذ بالترتيب.

#### الوحدات (Modules) وأين تأتي

| الوحدة أو الأداة | كيف تحصل عليها | تُستخدم في |
|---|---|---|
| ActiveDirectory وADDSDeployment | دور AD DS أو الميزة `RSAT-AD-PowerShell` | الفصل 1، و6.2، و7.3 |
| GroupPolicy | الميزة `GPMC` | 1.4 و6.1.e |
| DnsServer وDhcpServer | الأدوار نفسها أو `RSAT-DNS-Server` و`RSAT-DHCP` | الفصل 4 |
| Hyper-V | الميزة `Hyper-V-PowerShell` (تُثبت مع الدور بـ `-IncludeManagementTools`) | 3.1 |
| FailoverClusters | الميزة `RSAT-Clustering-PowerShell` | 3.1.i و5.3.c و5.3.d |
| Storage وSmbShare وBitLocker وNetSecurity | مدمجة في Windows Server (BitLocker بعد تثبيت الميزة) | الفصلان 5 و6 |
| DFSN وDFSR وFileServerResourceManager | `RSAT-DFS-Mgmt-Con` وأدوات FSRM مع الدور | 5.2 |
| Az (Az.Accounts وAz.Compute وAz.ConnectedMachine وAz.Storage وAz.StorageSync وAz.Automation وAz.Maintenance وAz.Security) | `Install-Module -Name Az -Scope CurrentUser` من PowerShell Gallery | الفصول 2 و3 و5 و6 و7 |
| Azure CLI (`az`) | مثبّت Azure CLI على محطة الإدارة، مع امتدادات مثل `ssh` و`connectedmachine` عند الحاجة | الفصول 2 و3 و4 و7 |
| azcmagent | يأتي مع Azure Connected Machine agent على جهاز Arc | 2.2 و7.2.f |

**Windows PowerShell 5.1 أم PowerShell 7؟** الوحدات المدمجة في Windows Server مكتوبة أصلاً لـ Windows PowerShell 5.1، ومعظمها يعمل في PowerShell 7 مباشرة أو عبر طبقة التوافق مع Windows PowerShell. أما PowerShell Remoting فوق SSH (`Enter-PSSession -HostName`) فميزة PowerShell 7. وحدات Az تعمل في الاثنين، والتوصية الحالية استخدام PowerShell 7 معها. وتذكر أن JEA يُسجل على نقطة WinRM في الـ Server الهدف بصرف النظر عن إصدار PowerShell على محطتك.

#### أدوات سطر الأوامر الكلاسيكية

| الأداة | ما تفعله | أهم الأقسام |
|---|---|---|
| `repadmin` | تشخيص نسخ AD DS وفرضه وقراءة البيانات الوصفية للكائنات | [1.2.c](01-ad-ds.md#topic-1.2.c)، [7.3.d](07-monitoring-troubleshooting.md#topic-7.3.d) |
| `dcdiag` | اختبارات صحة الـ Domain Controllers وDNS والأدوار | [4.1.a](04-networking.md#topic-4.1.a)، [7.3.e](07-monitoring-troubleshooting.md#topic-7.3.e) |
| `ntdsutil` | IFM والاستعادة المرجعية وانتزاع FSMO وتنظيف البيانات الوصفية | [1.1.a](01-ad-ds.md#topic-1.1.a)، [7.3.b](07-monitoring-troubleshooting.md#topic-7.3.b) |
| `netdom` | أدوار FSMO والثقات وكلمة مرور حساب الحاسوب | [1.1.e](01-ad-ds.md#topic-1.1.e)، [7.3.g](07-monitoring-troubleshooting.md#topic-7.3.g) |
| `nltest` | اكتشاف الـ DCs والمواقع والقناة الآمنة والثقات | [1.2.b](01-ad-ds.md#topic-1.2.b)، [7.3.g](07-monitoring-troubleshooting.md#topic-7.3.g) |
| `klist` | عرض تذاكر Kerberos وحذفها وطلبها | [6.2.i](06-security.md#topic-6.2.i)، [7.3.f](07-monitoring-troubleshooting.md#topic-7.3.f) |
| `setspn` | تسجيل SPNs والبحث عنها وكشف تكرارها | [6.2.i](06-security.md#topic-6.2.i)، [7.3.f](07-monitoring-troubleshooting.md#topic-7.3.f) |
| `w32tm` | إعداد خدمة الوقت وقياس فرق الوقت | [1.1.e](01-ad-ds.md#topic-1.1.e)، [7.2.d](07-monitoring-troubleshooting.md#topic-7.2.d) |
| `gpupdate` و`gpresult` | تطبيق Group Policy وعرض النتيجة الفعلية | [1.4.a](01-ad-ds.md#topic-1.4.a)، [6.1.e](06-security.md#topic-6.1.e) |
| `dfsrdiag` و`dfsutil` | حالة DFSR والـ Backlog، وحالة إحالات DFS على الـ Client | [5.2.c](05-storage-and-files.md#topic-5.2.c)، [7.3.c](07-monitoring-troubleshooting.md#topic-7.3.c) |
| `manage-bde` | حالة BitLocker وحماته وفك القفل من الـ CLI | [5.3.j](05-storage-and-files.md#topic-5.3.j)، [5.3.k](05-storage-and-files.md#topic-5.3.k) |
| `azcmagent` | تسجيل جهاز Arc وإعداد وكيله وتشخيصه | [2.2.a](02-hybrid-workloads.md#topic-2.2.a)، [7.2.f](07-monitoring-troubleshooting.md#topic-7.2.f) |
| `az` | إدارة موارد Azure من الـ CLI | الفصول 2 و3 و4 و7 |
| `wbadmin` و`bcdedit` | الـ Backup واستعادة System State والإقلاع في DSRM | [7.3.b](07-monitoring-troubleshooting.md#topic-7.3.b) |
| `logman` و`relog` و`typeperf` | جامعات البيانات وسجلات الأداء | [7.1.a](07-monitoring-troubleshooting.md#topic-7.1.a)، [7.1.b](07-monitoring-troubleshooting.md#topic-7.1.b) |
| `wevtutil` | إعداد سجلات الأحداث وتصديرها | [7.1.e](07-monitoring-troubleshooting.md#topic-7.1.e) |


### A2.1 الفصل 1: نشر AD DS وإدارتها

الأقسام المرتبطة: [1.1.a](01-ad-ds.md#topic-1.1.a)، [1.1.b](01-ad-ds.md#topic-1.1.b)، [1.1.c](01-ad-ds.md#topic-1.1.c)، [1.1.d](01-ad-ds.md#topic-1.1.d)، [1.1.e](01-ad-ds.md#topic-1.1.e)، [1.2.a](01-ad-ds.md#topic-1.2.a)، [1.2.b](01-ad-ds.md#topic-1.2.b)، [1.2.c](01-ad-ds.md#topic-1.2.c)، [1.3.a](01-ad-ds.md#topic-1.3.a)، [1.3.b](01-ad-ds.md#topic-1.3.b)، [1.3.c](01-ad-ds.md#topic-1.3.c)، [1.4.a](01-ad-ds.md#topic-1.4.a)، [1.4.b](01-ad-ds.md#topic-1.4.b)، [7.3.d](07-monitoring-troubleshooting.md#topic-7.3.d)، [7.3.e](07-monitoring-troubleshooting.md#topic-7.3.e)

#### ترقية الـ Domain Controllers وإدارتها (ActiveDirectory وADDSDeployment)

| الأمر | الوظيفة | القسم |
|---|---|---|
| `Install-WindowsFeature -Name AD-Domain-Services -IncludeManagementTools` | يثبت دور AD DS وأدوات إدارته قبل الترقية (لا يرقّي الـ Server بعد). | [1.1.a](01-ad-ds.md#topic-1.1.a) |
| `Test-ADDSForestInstallation -DomainName corp.example.com -DomainNetbiosName CORP -SafeModeAdministratorPassword $dsrm` | يختبر متطلبات إنشاء Forest جديد دون تنفيذه. | [1.1.a](01-ad-ds.md#topic-1.1.a) |
| `Install-ADDSForest -DomainName corp.example.com -DomainNetbiosName CORP -ForestMode WinThreshold -DomainMode WinThreshold -InstallDns -SafeModeAdministratorPassword $dsrm` | ينشئ أول Domain Controller في Forest جديد مع DNS؛ كلمة DSRM من `Read-Host -AsSecureString`. | [1.1.a](01-ad-ds.md#topic-1.1.a) |
| `Install-ADDSDomainController -DomainName corp.example.com -InstallDns -SiteName HQ -Credential (Get-Credential) -SafeModeAdministratorPassword (Read-Host -AsSecureString 'DSRM')` | يرقّي Server إلى Domain Controller إضافي في Domain موجود وفي موقع محدد. | [1.1.a](01-ad-ds.md#topic-1.1.a) |
| `Install-ADDSDomainController ... -InstallationMediaPath D:\IFM` | يرقّي Domain Controller من وسائط IFM بدلاً من النسخ الكامل عبر الشبكة. | [1.1.a](01-ad-ds.md#topic-1.1.a) |
| `ntdsutil "activate instance ntds" ifm "create sysvol full D:\IFM" quit quit` | ينشئ وسائط IFM تشمل قاعدة AD DS وSYSVOL على Domain Controller قائم. | [1.1.a](01-ad-ds.md#topic-1.1.a) |
| `Install-ADDSDomainController ... -DatabasePath F:\NTDS -LogPath F:\NTDS -SysvolPath F:\SYSVOL` | يضع قاعدة البيانات والسجلات وSYSVOL على قرص بيانات منفصل (مهم في Azure حيث يُضبط القرص على Host caching = None). | [1.1.b](01-ad-ds.md#topic-1.1.b) |
| `Add-ADDSReadOnlyDomainControllerAccount -DomainControllerAccountName BR1-RODC1 -DomainName corp.example.com -SiteName BR1 -DelegatedAdministratorAccountName 'CORP\GG-BR1-RODC-Admins'` | المرحلة الأولى من نشر RODC على مرحلتين: إنشاء الحساب مسبقاً وتعيين المسؤول المفوَّض. | [1.1.c](01-ad-ds.md#topic-1.1.c) |
| `Install-ADDSDomainController -DomainName corp.example.com -UseExistingAccount -Credential (Get-Credential)` | المرحلة الثانية: يُكمل ترقية الـ RODC في الفرع بالحساب المنشأ مسبقاً. | [1.1.c](01-ad-ds.md#topic-1.1.c) |
| `Get-ADDomainControllerPasswordReplicationPolicy -Identity BR1-RODC1 -Allowed` | يعرض قائمة السماح في PRP للـ RODC (و`-Denied` لقائمة المنع). | [1.1.d](01-ad-ds.md#topic-1.1.d) |
| `Add-ADDomainControllerPasswordReplicationPolicy -Identity BR1-RODC1 -AllowedList 'GG-BR1-Staff'` | يضيف مجموعة إلى قائمة السماح (و`-DeniedList` إلى قائمة المنع التي تتغلب دائماً). | [1.1.d](01-ad-ds.md#topic-1.1.d) |
| `Get-ADAccountResultantPasswordReplicationPolicy -Identity salma.nasser -DomainController BR1-RODC1` | يبين هل يُسمح بحفظ كلمة مرور حساب معين على الـ RODC بعد جمع القائمتين. | [1.1.d](01-ad-ds.md#topic-1.1.d) |
| `repadmin /rodcpwdrepl BR1-RODC1 DC02.corp.example.com "<DN الحساب>"` | يعبئ كلمة مرور حساب مسموح به على الـ RODC مسبقاً. | [1.1.d](01-ad-ds.md#topic-1.1.d) |
| `Get-ADDomainControllerPasswordReplicationPolicyUsage -Identity BR1-RODC1 -RevealedAccounts` | يسرد الحسابات المحفوظة كلمات مرورها فعلاً على الـ RODC (و`-AuthenticatedAccounts` لمن صادق عبره). | [1.1.d](01-ad-ds.md#topic-1.1.d) |

#### أدوار FSMO

| الأمر | الوظيفة | القسم |
|---|---|---|
| `netdom query fsmo` | يعرض مالكي أدوار FSMO الخمسة في سطر واحد لكل دور. | [1.1.e](01-ad-ds.md#topic-1.1.e) |
| `Get-ADDomain` / `Get-ADForest` | يعرضان أدوار الـ Domain (PDCEmulator وRIDMaster وInfrastructureMaster) وأدوار الـ Forest (SchemaMaster وDomainNamingMaster). | [1.1.e](01-ad-ds.md#topic-1.1.e) |
| `Move-ADDirectoryServerOperationMasterRole -Identity DC02 -OperationMasterRole PDCEmulator, RIDMaster, InfrastructureMaster` | ينقل الأدوار إلى DC02 بالتعاون مع المالك الحالي (Transfer). | [1.1.e](01-ad-ds.md#topic-1.1.e) |
| `Move-ADDirectoryServerOperationMasterRole -Identity DC02 -OperationMasterRole SchemaMaster, DomainNamingMaster -Force` | ينتزع الأدوار (Seize) عند فقدان المالك نهائياً؛ لا يعود المالك القديم إلى الشبكة بعدها. | [1.1.e](01-ad-ds.md#topic-1.1.e) |
| `dcdiag /s:DC03 /test:RidManager /test:KnowsOfRoleHolders /v` | يتحقق من أن الـ DC يعرف مالكي الأدوار ومن صحة مجموعة RID. | [7.3.e](07-monitoring-troubleshooting.md#topic-7.3.e) |

#### الثقات

| الأمر | الوظيفة | القسم |
|---|---|---|
| `Get-ADTrust -Filter *` | يعرض الثقات واتجاهها ونوعها وخصائصها مثل SID filtering وSelective authentication. | [1.2.a](01-ad-ds.md#topic-1.2.a) |
| `netdom trust corp.example.com /domain:lab.example.net /verify` | يتحقق من سلامة ثقة بين Domainين (الصيغة الكاملة واعتماد الطرفين في القسم). | [1.2.a](01-ad-ds.md#topic-1.2.a) |
| `nltest /domain_trusts` | يسرد الثقات التي يعرفها الجهاز وأنواعها. | [1.2.a](01-ad-ds.md#topic-1.2.a) |
| `dsacls '<DN كائن FS01>' /G 'LAB\GG-Partner-Engineers:CA;Allowed to Authenticate'` | يمنح حق Allowed to Authenticate على حاسوب للمستخدمين عبر ثقة Selective authentication. | [1.2.a](01-ad-ds.md#topic-1.2.a) |

#### المواقع والنسخ

| الأمر | الوظيفة | القسم |
|---|---|---|
| `New-ADReplicationSite -Name BR1` | ينشئ موقع AD DS جديداً. | [1.2.b](01-ad-ds.md#topic-1.2.b) |
| `New-ADReplicationSubnet -Name 10.1.0.0/16 -Site BR1 -Location 'Branch 1'` | يربط مدى عناوين بموقع حتى يجد الـ Clients أقرب DC. | [1.2.b](01-ad-ds.md#topic-1.2.b) |
| `New-ADReplicationSiteLink -Name HQ-BR1 -SitesIncluded HQ, BR1 -Cost 100 -ReplicationFrequencyInMinutes 15 -InterSiteTransportProtocol IP` | ينشئ Site link بتكلفة وفترة نسخ (أقلها 15 دقيقة). | [1.2.b](01-ad-ds.md#topic-1.2.b) |
| `Move-ADDirectoryServer -Identity DC03 -Site BR2` | ينقل كائن الـ Domain Controller إلى موقعه الصحيح. | [1.2.b](01-ad-ds.md#topic-1.2.b) |
| `nltest /dsgetsite` | يعرض اسم الموقع الذي يرى الجهاز أنه ينتمي إليه. | [1.2.b](01-ad-ds.md#topic-1.2.b) |
| `repadmin /replsummary` | ملخص صحة النسخ لكل الـ DCs: أكبر فارق زمني وعدد الإخفاقات. | [1.2.c](01-ad-ds.md#topic-1.2.c) |
| `repadmin /showrepl DC02` | يعرض شركاء النسخ الواردين لكل قسم ونتيجة آخر محاولة. | [1.2.c](01-ad-ds.md#topic-1.2.c) |
| `repadmin /syncall DC02 /AdeP` | يدفع (`/P`) تغييرات كل الأقسام (`/A`) من DC02 إلى شركائه في كل المواقع (`/e`) ويعرض الأسماء بصيغة DN (`/d`)؛ دون `/P` يسحب DC02 من شركائه. | [1.2.c](01-ad-ds.md#topic-1.2.c) |
| `repadmin /replicate DC03 DC01 "DC=corp,DC=example,DC=com"` | يفرض نسخ قسم واحد من شريك محدد إلى الـ DC الهدف. | [7.3.d](07-monitoring-troubleshooting.md#topic-7.3.d) |
| `repadmin /showobjmeta DC01 "<DN>"` | يعرض البيانات الوصفية لكل خاصية في الكائن (الإصدار والمصدر والوقت) لتتبع التغيير. | [1.2.c](01-ad-ds.md#topic-1.2.c) |
| `repadmin /removelingeringobjects DC03.corp.example.com <DSA GUID> "DC=corp,DC=example,DC=com" /advisory_mode` | يكشف الكائنات المتبقية دون حذفها (أزل `/advisory_mode` للحذف بعد المراجعة). | [1.2.c](01-ad-ds.md#topic-1.2.c) |
| `Get-ADReplicationFailure -Target DC03` | يعرض إخفاقات النسخ لـ DC مع الشريك وعدد الإخفاقات وآخر خطأ. | [1.2.c](01-ad-ds.md#topic-1.2.c) |
| `Get-ADReplicationPartnerMetadata -Target DC02 -Partition *` | يعرض آخر نسخ ناجح ونتيجته لكل شريك وقسم. | [1.2.c](01-ad-ds.md#topic-1.2.c) |
| `Sync-ADObject -Object '<DN>' -Source DC01 -Destination DC02` | ينسخ كائناً واحداً فوراً بين DCين. | [1.2.c](01-ad-ds.md#topic-1.2.c) |

#### المستخدمون والمجموعات وحسابات الخدمات

| الأمر | الوظيفة | القسم |
|---|---|---|
| `New-ADOrganizationalUnit -Name Finance -Path 'OU=Users,OU=Corp,DC=corp,DC=example,DC=com' -ProtectedFromAccidentalDeletion $true` | ينشئ OU محمية من الحذف العرضي. | [1.3.a](01-ad-ds.md#topic-1.3.a) |
| `New-ADUser -Name 'Salma Nasser' -SamAccountName salma.nasser -UserPrincipalName salma.nasser@corp.example.com -AccountPassword (Read-Host -AsSecureString) -ChangePasswordAtLogon $true -Enabled $true` | ينشئ مستخدماً بكلمة مرور أولية تُقرأ آمنة ويفرض تغييرها عند أول دخول. | [1.3.a](01-ad-ds.md#topic-1.3.a) |
| `New-ADGroup -Name GG-Finance-Analysts -GroupScope Global -GroupCategory Security` | ينشئ مجموعة أمان Global (و`DomainLocal` أو `Universal` للنطاقات الأخرى). | [1.3.a](01-ad-ds.md#topic-1.3.a) |
| `Add-ADGroupMember -Identity DL-FS01-Finance-RW -Members GG-Finance-Analysts` | يضيف عضواً إلى مجموعة؛ مثال على تعشيش AGDLP. | [1.3.a](01-ad-ds.md#topic-1.3.a) |
| `Search-ADAccount -AccountInactive -TimeSpan 90.00:00:00 -UsersOnly` | يجد الحسابات الخاملة منذ 90 يوماً لتعطيلها ونقلها. | [1.3.a](01-ad-ds.md#topic-1.3.a) |
| `Set-ADForest -Identity corp.example.com -UPNSuffixes @{Add='example.com'}` | يضيف لاحقة UPN بديلة على مستوى الـ Forest. | [1.3.b](01-ad-ds.md#topic-1.3.b) |
| `Get-ADUser -Filter "UserPrincipalName -like '*@example.com'" -Server dc01.corp.example.com:3268` | يبحث في الـ Global Catalog (Port 3268) عبر كل Domains الـ Forest. | [1.3.b](01-ad-ds.md#topic-1.3.b) |
| `Add-KdsRootKey -EffectiveImmediately` | ينشئ مفتاح KDS الجذري مرة واحدة في الـ Forest قبل أول gMSA (ينتظر انتشاره قبل الاستخدام في الإنتاج). | [1.3.c](01-ad-ds.md#topic-1.3.c) |
| `New-ADServiceAccount -Name gmsa-web -DNSHostName gmsa-web.corp.example.com -PrincipalsAllowedToRetrieveManagedPassword GG-gMSA-Web-Hosts` | ينشئ gMSA ويحدد الـ Servers المسموح لها بجلب كلمة مروره. | [1.3.c](01-ad-ds.md#topic-1.3.c) |
| `Install-ADServiceAccount -Identity gmsa-web` / `Test-ADServiceAccount -Identity gmsa-web` | يثبت الحساب على الـ Server ويتحقق من قدرته على استخدامه. | [1.3.c](01-ad-ds.md#topic-1.3.c) |
| `Start-ADServiceAccountMigration` / `Complete-ADServiceAccountMigration` | يبدأ ترحيل حساب خدمة تقليدي إلى dMSA في Windows Server 2025 ثم يُكمله (ومعهما `Undo-` و`Reset-`)؛ المعاملات في القسم. | [1.3.c](01-ad-ds.md#topic-1.3.c) |
| `setspn -L CORP\svc-sql01` | يسرد الـ SPNs المسجلة على حساب. | [1.3.c](01-ad-ds.md#topic-1.3.c) |

#### Group Policy (الوحدة GroupPolicy)

| الأمر | الوظيفة | القسم |
|---|---|---|
| `New-GPO -Name 'CORP-C-Servers-Baseline'` | ينشئ GPO فارغاً. | [1.4.a](01-ad-ds.md#topic-1.4.a) |
| `New-GPLink -Name 'CORP-C-Servers-Baseline' -Target 'OU=Servers,OU=Corp,DC=corp,DC=example,DC=com' -LinkEnabled Yes` | يربط الـ GPO بـ OU. | [1.4.a](01-ad-ds.md#topic-1.4.a) |
| `Set-GPLink -Name 'CORP-C-Servers-Baseline' -Target '<OU>' -Enforced Yes` | يجعل الـ Link مفروضاً (Enforced). | [1.4.a](01-ad-ds.md#topic-1.4.a) |
| `Set-GPRegistryValue -Name '<GPO>' -Key 'HKLM\Software\Policies\...' -ValueName <name> -Type DWord -Value 1` | يضبط إعداد Policy قائماً على السجل داخل GPO. | [1.4.a](01-ad-ds.md#topic-1.4.a) |
| `Set-GPPermission -Name '<GPO>' -TargetName 'GG-Servers-Baseline' -TargetType Group -PermissionLevel GpoApply` | تصفية أمنية: يمنح مجموعة حق Apply (مع إبقاء Read لـ Authenticated Users). | [1.4.a](01-ad-ds.md#topic-1.4.a) |
| `Get-GPInheritance -Target '<OU>'` | يعرض ترتيب الـ GPOs الموروثة والمربوطة وحالة Block Inheritance. | [1.4.a](01-ad-ds.md#topic-1.4.a) |
| `Invoke-GPUpdate -Computer WEB01 -RandomDelayInMinutes 0 -Force` | يفرض تحديث Group Policy على جهاز بعيد. | [1.4.a](01-ad-ds.md#topic-1.4.a) |
| `gpupdate /force` | يعيد تطبيق كل إعدادات Group Policy محلياً فوراً. | [1.4.a](01-ad-ds.md#topic-1.4.a) |
| `gpresult /r` / `gpresult /scope computer /r` / `gpresult /h C:\Reports\rsop.html` | يعرض الـ GPOs المطبقة والمرفوضة وسبب الرفض؛ و`/h` تقرير HTML مفصل. | [1.4.a](01-ad-ds.md#topic-1.4.a) |
| `Get-GPResultantSetOfPolicy -Computer WEB01 -ReportType Html -Path C:\Reports\WEB01-rsop.html` | ينتج تقرير RSoP لجهاز بعيد. | [1.4.a](01-ad-ds.md#topic-1.4.a) |
| `Backup-GPO -Name '<GPO>' -Path \\fs01\GPOBackups` / `Restore-GPO` / `Import-GPO` | نسخ GPO احتياطياً، واستعادته في الـ Domain نفسه، أو استيراد إعداداته إلى GPO آخر (مثل خطوط أساس SCT). | [1.4.a](01-ad-ds.md#topic-1.4.a) |
| `Set-GPPrefRegistryValue -Name '<GPO>' -Context User -Action Update -Key 'HKCU\Software\Corp\Branding' -ValueName CompanyPortal -Type String -Value '<url>'` | ينشئ عنصر تفضيل Registry بفعل Update. | [1.4.b](01-ad-ds.md#topic-1.4.b) |
| `Get-ChildItem \\corp.example.com\SYSVOL\corp.example.com\Policies -Recurse -Filter *.xml` ثم `Select-String -Pattern 'cpassword'` | يبحث عن بقايا كلمات مرور GPP القديمة في SYSVOL. | [1.4.b](01-ad-ds.md#topic-1.4.b) |


### A2.2 الفصل 2: الإدارة عن بعد والأحمال الهجينة

الأقسام المرتبطة: [2.1.a](02-hybrid-workloads.md#topic-2.1.a)، [2.1.b](02-hybrid-workloads.md#topic-2.1.b)، [2.1.c](02-hybrid-workloads.md#topic-2.1.c)، [2.1.d](02-hybrid-workloads.md#topic-2.1.d)، [2.2.a](02-hybrid-workloads.md#topic-2.2.a)، [2.2.b](02-hybrid-workloads.md#topic-2.2.b)، [2.2.c](02-hybrid-workloads.md#topic-2.2.c)، [2.2.d](02-hybrid-workloads.md#topic-2.2.d)، [2.2.e](02-hybrid-workloads.md#topic-2.2.e)، [7.2.c](07-monitoring-troubleshooting.md#topic-7.2.c)، [7.2.f](07-monitoring-troubleshooting.md#topic-7.2.f)

#### Windows Admin Center وPowerShell Remoting وJEA

| الأمر | الوظيفة | القسم |
|---|---|---|
| `Set-ADComputer -Identity SRV01 -PrincipalsAllowedToDelegateToAccount (Get-ADComputer WAC01)` | يضبط RBCD حتى يمرر Gateway الـ WAC (أو Server الـ Hop الأولى) هوية المستخدم إلى SRV01. | [2.1.a](02-hybrid-workloads.md#topic-2.1.a) |
| `az role assignment create --assignee <user> --role "Windows Admin Center Administrator Login" --scope <machine-id>` | يمنح مستخدماً حق فتح Windows Admin Center لجهاز Arc من بوابة Azure. | [2.1.a](02-hybrid-workloads.md#topic-2.1.a) |
| `Enable-PSRemoting -Force` | يفعّل WinRM ونقاط Remoting وقواعد الـ Firewall اللازمة (مفعّل افتراضياً على Windows Server). | [2.1.b](02-hybrid-workloads.md#topic-2.1.b) |
| `Test-WSMan -ComputerName SRV01 -Authentication Kerberos` | يتحقق من استجابة WinRM والمصادقة بـ Kerberos. | [2.1.b](02-hybrid-workloads.md#topic-2.1.b) |
| `Enter-PSSession -ComputerName SRV01` / `Invoke-Command -ComputerName SRV01,SRV02 -ScriptBlock {...}` | Session تفاعلية بعيدة، أو تنفيذ دفعة على عدة أجهزة بالتوازي. | [2.1.b](02-hybrid-workloads.md#topic-2.1.b) |
| `New-PSRoleCapabilityFile -Path ...\RoleCapabilities\HelpDeskOperator.psrc -VisibleCmdlets 'Get-Service', @{Name='Restart-Service'; Parameters=@{Name='Name'; ValidateSet='Spooler'}}` | ينشئ ملف قدرات دور JEA بأوامر ومعاملات محددة. | [2.1.b](02-hybrid-workloads.md#topic-2.1.b) |
| `New-PSSessionConfigurationFile -Path C:\JEA\HelpDesk.pssc -SessionType RestrictedRemoteServer -RunAsVirtualAccount -TranscriptDirectory <dir> -RoleDefinitions @{...}` | ينشئ ملف إعداد نقطة JEA ويربط المجموعات بالأدوار. | [2.1.b](02-hybrid-workloads.md#topic-2.1.b) |
| `Test-PSSessionConfigurationFile -Path C:\JEA\HelpDesk.pssc` | يتحقق من صحة ملف الـ .pssc قبل التسجيل. | [2.1.b](02-hybrid-workloads.md#topic-2.1.b) |
| `Register-PSSessionConfiguration -Name HelpDesk -Path C:\JEA\HelpDesk.pssc -Force` | يسجل نقطة JEA على الـ Server (يعيد تشغيل WinRM). | [2.1.b](02-hybrid-workloads.md#topic-2.1.b) |
| `Get-PSSessionCapability -ConfigurationName HelpDesk -Username 'CORP\helpdesk1'` | يعرض الأوامر المتاحة فعلاً لمستخدم في نقطة JEA. | [2.1.b](02-hybrid-workloads.md#topic-2.1.b) |
| `Enter-PSSession -ComputerName SRV01 -ConfigurationName HelpDesk` | يتصل بنقطة JEA بدلاً من النقطة الكاملة الافتراضية. | [2.1.b](02-hybrid-workloads.md#topic-2.1.b) |
| `klist purge -li 0x3e7` | يحذف تذاكر Kerberos لـ Session الحاسوب حتى يُطبق تغيير RBCD فوراً. | [2.1.b](02-hybrid-workloads.md#topic-2.1.b) |

#### SSH وRDP

| الأمر | الوظيفة | القسم |
|---|---|---|
| `Get-WindowsCapability -Online -Name OpenSSH.Server*` / `Add-WindowsCapability -Online -Name 'OpenSSH.Server~~~~0.0.1.0'` | يتحقق من حالة OpenSSH Server ويثبته في Windows Server 2019/2022؛ في Windows Server 2025 هو مثبت افتراضياً وتبقى خدمة sshd متوقفة حتى تُفعَّل. | [2.1.c](02-hybrid-workloads.md#topic-2.1.c) |
| `Set-Service -Name sshd -StartupType Automatic` ثم `Start-Service sshd` | يجعل خدمة SSH تبدأ تلقائياً ويشغلها. | [2.1.c](02-hybrid-workloads.md#topic-2.1.c) |
| `Set-NetFirewallRule -Name 'OpenSSH-Server-In-TCP' -RemoteAddress 10.10.50.0/24` | يقصر قاعدة SSH الواردة على Subnet الإدارة. | [2.1.c](02-hybrid-workloads.md#topic-2.1.c) |
| `New-ItemProperty -Path 'HKLM:\SOFTWARE\OpenSSH' -Name DefaultShell -Value '<powershell.exe>' -PropertyType String -Force` | يجعل PowerShell الـ Shell الافتراضي لـ SSH Sessions. | [2.1.c](02-hybrid-workloads.md#topic-2.1.c) |
| `ssh-keygen -t ed25519` | ينشئ زوج مفاتيح Ed25519 للمصادقة بالمفتاح. | [2.1.c](02-hybrid-workloads.md#topic-2.1.c) |
| `icacls C:\ProgramData\ssh\administrators_authorized_keys /inheritance:r /grant 'Administrators:F' /grant 'SYSTEM:F'` | يضبط الأذونات الإلزامية لملف مفاتيح المسؤولين وإلا يتجاهله sshd. | [2.1.c](02-hybrid-workloads.md#topic-2.1.c) |
| `Enter-PSSession -HostName SRV-CORE01 -UserName 'corp\adm-ali' -KeyFilePath <key>` | PowerShell Remoting فوق SSH (PowerShell 7). | [2.1.c](02-hybrid-workloads.md#topic-2.1.c) |
| `az ssh arc --resource-group <rg> --name <machine> --local-user <user>` | اتصال SSH بجهاز Arc عبر Azure دون عنوان عام أو Port وارد، بحساب محلي على الجهاز. يحتاج امتداد Azure CLI (`az extension add --name ssh`)، ومزود الموارد `Microsoft.HybridConnectivity` مسجلاً في الـ Subscription، وخدمة sshd عاملة على الجهاز، وConnected Machine agent بالإصدار 1.31 أو أحدث؛ تسجيل الدخول بحساب Microsoft Entra لأجهزة Linux فقط. | [2.1.c](02-hybrid-workloads.md#topic-2.1.c) |
| `Set-ItemProperty 'HKLM:\System\CurrentControlSet\Control\Terminal Server' -Name fDenyTSConnections -Value 0` | يفعّل Remote Desktop. | [2.1.d](02-hybrid-workloads.md#topic-2.1.d) |
| `Set-ItemProperty '...\Terminal Server\WinStations\RDP-Tcp' -Name UserAuthentication -Value 1` | يفرض NLA على RDP. | [2.1.d](02-hybrid-workloads.md#topic-2.1.d) |
| `Enable-NetFirewallRule -DisplayGroup 'Remote Desktop'` | يفعّل قواعد Firewall الخاصة بـ RDP. | [2.1.d](02-hybrid-workloads.md#topic-2.1.d) |
| `Add-LocalGroupMember -Group 'Remote Desktop Users' -Member 'CORP\GG-APP-Support'` | يسمح لمجموعة بالدخول عبر RDP دون صلاحيات إدارية. | [2.1.d](02-hybrid-workloads.md#topic-2.1.d) |
| `mstsc /v:SRV-APP01.corp.example.com /remoteGuard` | يتصل بـ Remote Credential Guard (و`/restrictedAdmin` لوضع Restricted Admin). | [2.1.d](02-hybrid-workloads.md#topic-2.1.d) |
| `qwinsta /server:SRV-APP01` / `logoff <id> /server:SRV-APP01` | يسرد RDP Sessions على Server بعيد ويسجل خروج Session عالقة. | [2.1.d](02-hybrid-workloads.md#topic-2.1.d) |

#### Azure Arc والامتدادات (azcmagent وAz.ConnectedMachine)

| الأمر | الوظيفة | القسم |
|---|---|---|
| `azcmagent connect --service-principal-id <appId> --service-principal-secret <secret> --tenant-id <id> --subscription-id <id> --resource-group <rg> --location <region>` | يسجل Server في Azure Arc؛ السر يُقرأ من `Get-Credential` ولا يُكتب في الـ Script. | [2.2.a](02-hybrid-workloads.md#topic-2.2.a) |
| `azcmagent show` | يعرض حالة الـ Agent والاتصال والمورد المرتبط به. | [2.2.a](02-hybrid-workloads.md#topic-2.2.a) |
| `azcmagent check` | يختبر الوصول الشبكي إلى نقاط نهاية Azure Arc المطلوبة. | [7.2.f](07-monitoring-troubleshooting.md#topic-7.2.f) |
| `azcmagent config set proxy.url 'http://proxy.corp.example.com:8080'` | يضبط Proxy للـ Agent. | [2.2.a](02-hybrid-workloads.md#topic-2.2.a) |
| `azcmagent config list` | يعرض إعدادات الـ Agent المحلية ومنها قوائم الامتدادات المسموحة والممنوعة. | [2.2.c](02-hybrid-workloads.md#topic-2.2.c) |
| `azcmagent config set extensions.blocklist 'Microsoft.Compute/CustomScriptExtension'` | يمنع تثبيت امتداد على هذا الجهاز (و`extensions.allowlist` للسماح بقائمة فقط). | [2.2.c](02-hybrid-workloads.md#topic-2.2.c) |
| `azcmagent disconnect` | يحذف مورد Arc ويفصل الـ Agent (يحتاج اعتماداً بصلاحية على المورد). | [2.2.a](02-hybrid-workloads.md#topic-2.2.a) |
| `az connectedmachine list --resource-group rg-arc-branch -o table` | يسرد أجهزة Arc وحالتها. | [2.2.a](02-hybrid-workloads.md#topic-2.2.a) |
| `New-AzConnectedMachineExtension -ResourceGroupName <rg> -MachineName BR-FS01 -Location <region> -Name AzureMonitorWindowsAgent -Publisher Microsoft.Azure.Monitor -ExtensionType AzureMonitorWindowsAgent -EnableAutomaticUpgrade` | ينشر امتداد Azure Monitor Agent على جهاز Arc. | [2.2.c](02-hybrid-workloads.md#topic-2.2.c) |
| `Get-AzConnectedMachineExtension -ResourceGroupName <rg> -MachineName BR-FS01` | يعرض الامتدادات وحالة الإعداد (ProvisioningState) وإصداراتها. | [2.2.c](02-hybrid-workloads.md#topic-2.2.c) |
| `Remove-AzConnectedMachineExtension -ResourceGroupName <rg> -MachineName FS01 -Name AzureMonitorWindowsAgent` | يزيل امتداداً معطلاً قبل إعادة نشره. | [7.2.f](07-monitoring-troubleshooting.md#topic-7.2.f) |
| `az connectedmachine extension list --machine-name FS01 --resource-group <rg> -o table` | المقابل في Azure CLI لسرد الامتدادات (`--machine-name` و`--resource-group` إلزاميان؛ الأمر من امتداد connectedmachine الذي يُثبت تلقائياً عند أول استخدام). | [7.2.f](07-monitoring-troubleshooting.md#topic-7.2.f) |

#### Azure Policy وMachine Configuration

| الأمر | الوظيفة | القسم |
|---|---|---|
| `az policy definition list --query "[?contains(displayName,'Azure compute security baseline')]" -o table` | يبحث عن تعريف Policy مدمج بالاسم. | [2.2.b](02-hybrid-workloads.md#topic-2.2.b) |
| `az policy assignment create --name win-baseline-audit --scope <scope> --policy <definition>` | يعيّن Policy على نطاق. | [2.2.b](02-hybrid-workloads.md#topic-2.2.b) |
| `New-GuestConfigurationPackage -Name DisableSpooler -Configuration .\out\localhost.mof -Type AuditAndSet` | يبني Package لـ Machine Configuration من ملف MOF ناتج عن DSC. | [2.2.b](02-hybrid-workloads.md#topic-2.2.b) |
| `Get-GuestConfigurationPackageComplianceStatus -Path .\DisableSpooler.zip` | يختبر الـ Package محلياً قبل نشرها. | [2.2.b](02-hybrid-workloads.md#topic-2.2.b) |

#### Azure Update Manager وAzure Automation

| الأمر | الوظيفة | القسم |
|---|---|---|
| `New-AzMaintenanceConfiguration -ResourceGroupName <rg> -Name mc-branch-saturday -MaintenanceScope InGuestPatch -StartDateTime ... -Duration '03:00' -RecurEvery 'Week Saturday' -InstallPatchRebootSetting IfRequired ...` | ينشئ إعداد صيانة (نافذة وتكرار وتصنيفات) لـ Update Manager؛ المعاملات الكاملة في القسم. | [2.2.d](02-hybrid-workloads.md#topic-2.2.d) |
| `New-AzConfigurationAssignment` | يربط جهازاً بإعداد الصيانة. | [2.2.d](02-hybrid-workloads.md#topic-2.2.d) |
| `Invoke-AzConnectedAssessMachinePatch -ResourceGroupName <rg> -Name BR-FS01` | يبدأ تقييم تحديثات فورياً لجهاز Arc. | [2.2.d](02-hybrid-workloads.md#topic-2.2.d) |
| `Get-WindowsUpdateLog -LogPath C:\Temp\WindowsUpdate.log` | يجمع سجل Windows Update المقروء من ملفات ETL. | [7.2.c](07-monitoring-troubleshooting.md#topic-7.2.c) |
| `Import-AzAutomationRunbook -AutomationAccountName <aa> -ResourceGroupName <rg> -Name Restart-StuckSpooler -Path .\Restart-StuckSpooler.ps1 -Type PowerShell` | يستورد Script كـ Runbook (مسودة). | [2.2.e](02-hybrid-workloads.md#topic-2.2.e) |
| `Publish-AzAutomationRunbook ... -Name Restart-StuckSpooler` | ينشر الـ Runbook حتى يمكن جدولته وتشغيله. | [2.2.e](02-hybrid-workloads.md#topic-2.2.e) |
| `New-AzAutomationSchedule ... -Name daily-0600 -StartTime <date> -DayInterval 1` | ينشئ جدولاً في Automation account. | [2.2.e](02-hybrid-workloads.md#topic-2.2.e) |
| `Register-AzAutomationScheduledRunbook ... -RunbookName <name> -ScheduleName daily-0600 -RunOn hwg-branch` | يربط الـ Runbook بالجدول ويشغله على Hybrid Runbook Worker group. | [2.2.e](02-hybrid-workloads.md#topic-2.2.e) |
| `Start-AzAutomationRunbook ... -Name <name> -RunOn hwg-branch` | يشغل الـ Runbook فوراً ويعيد Job. | [2.2.e](02-hybrid-workloads.md#topic-2.2.e) |
| `Get-AzAutomationJob ... -Id <jobId>` / `Get-AzAutomationJobOutput ... -Id <jobId> -Stream Output` | يتابع حالة التشغيل ويقرأ مخرجاته. | [2.2.e](02-hybrid-workloads.md#topic-2.2.e) |
| `New-AzAutomationWebhook` | ينشئ Webhook لبدء الـ Runbook من نظام خارجي (يُحفظ الـ Link فور إنشائه). | [2.2.e](02-hybrid-workloads.md#topic-2.2.e) |


### A2.3 الفصل 3: Hyper-V والأجهزة الافتراضية في Azure

الأقسام المرتبطة: [3.1.a](03-virtual-machines.md#topic-3.1.a)، [3.1.b](03-virtual-machines.md#topic-3.1.b)، [3.1.c](03-virtual-machines.md#topic-3.1.c)، [3.1.d](03-virtual-machines.md#topic-3.1.d)، [3.1.e](03-virtual-machines.md#topic-3.1.e)، [3.1.f](03-virtual-machines.md#topic-3.1.f)، [3.1.g](03-virtual-machines.md#topic-3.1.g)، [3.1.h](03-virtual-machines.md#topic-3.1.h)، [3.1.i](03-virtual-machines.md#topic-3.1.i)، [3.1.j](03-virtual-machines.md#topic-3.1.j)، [3.1.k](03-virtual-machines.md#topic-3.1.k)، [3.1.l](03-virtual-machines.md#topic-3.1.l)، [3.1.m](03-virtual-machines.md#topic-3.1.m)، [3.1.n](03-virtual-machines.md#topic-3.1.n)، [3.2.a](03-virtual-machines.md#topic-3.2.a)، [3.2.b](03-virtual-machines.md#topic-3.2.b)، [3.2.c](03-virtual-machines.md#topic-3.2.c)، [3.2.d](03-virtual-machines.md#topic-3.2.d)، [3.2.e](03-virtual-machines.md#topic-3.2.e)

#### الجلسات والإدارة عن بعد

| الأمر | الوظيفة | القسم |
|---|---|---|
| `Set-VMHost -EnableEnhancedSessionMode $true` | يفعّل Enhanced Session Mode على الـ Host (معطل افتراضياً على Windows Server). | [3.1.a](03-virtual-machines.md#topic-3.1.a) |
| `Set-VM -Name VM-LNX01 -EnhancedSessionTransportType HvSocket` | يضبط نقل Enhanced Session لضيف Linux (والجهاز متوقف). | [3.1.a](03-virtual-machines.md#topic-3.1.a) |
| `vmconnect.exe localhost VM-APP01` | يفتح نافذة VMConnect للجهاز. | [3.1.a](03-virtual-machines.md#topic-3.1.a) |
| `Invoke-Command -VMName VM-APP01 -Credential (Get-Credential) -ScriptBlock {...}` | PowerShell Direct: تنفيذ داخل الضيف عبر VMBus دون شبكة. | [3.1.b](03-virtual-machines.md#topic-3.1.b) |
| `New-PSSession -VMName VM-APP01 -Credential $cred` ثم `Copy-Item -ToSession $s` | ينسخ ملفات إلى الضيف عبر PowerShell Direct. | [3.1.b](03-virtual-machines.md#topic-3.1.b) |
| `hvc ssh labadmin@VM-LNX01` | SSH Direct إلى ضيف Linux عبر Hyper-V socket. | [3.1.b](03-virtual-machines.md#topic-3.1.b) |

#### المعالج والذاكرة وخدمات التكامل والأجهزة

| الأمر | الوظيفة | القسم |
|---|---|---|
| `Set-VMProcessor -VMName HV01 -ExposeVirtualizationExtensions $true` | يفعّل الافتراضية المتداخلة (والجهاز متوقف). | [3.1.c](03-virtual-machines.md#topic-3.1.c) |
| `Set-VMNetworkAdapter -VMName HV01 -MacAddressSpoofing On` | يسمح بانتحال MAC لشبكة الأجهزة المتداخلة. | [3.1.c](03-virtual-machines.md#topic-3.1.c) |
| `New-NetNat -Name LabNat -InternalIPInterfaceAddressPrefix 192.168.50.0/24` | يضيف NAT لشبكة Internal switch. | [3.1.c](03-virtual-machines.md#topic-3.1.c) |
| `Set-VMMemory -VMName VM-WEB01 -DynamicMemoryEnabled $true -StartupBytes 4GB -MinimumBytes 2GB -MaximumBytes 8GB -Buffer 20 -Priority 80` | يضبط Dynamic Memory بحدودها والـ Buffer والأولوية. | [3.1.d](03-virtual-machines.md#topic-3.1.d) |
| `Get-VM \| Select-Object Name, MemoryAssigned, MemoryDemand, MemoryStatus` | يقارن الذاكرة المعطاة بالطلب لكل جهاز. | [3.1.d](03-virtual-machines.md#topic-3.1.d) |
| `Get-VMIntegrationService -VMName VM-APP01` | يعرض خدمات التكامل وحالتها. | [3.1.e](03-virtual-machines.md#topic-3.1.e) |
| `Enable-VMIntegrationService -VMName VM-APP01 -Name 'Guest Service Interface'` | يفعّل خدمة تكامل (و`Disable-` للتعطيل). | [3.1.e](03-virtual-machines.md#topic-3.1.e) |
| `Copy-VMFile -Name VM-APP01 -SourcePath D:\Media\tools.zip -DestinationPath C:\Temp\tools.zip -CreateFullPath -FileSource Host` | ينسخ ملفاً من الـ Host إلى الضيف عبر Guest Service Interface. | [3.1.e](03-virtual-machines.md#topic-3.1.e) |
| `Dismount-VMHostAssignableDevice -LocationPath $loc -Force` ثم `Add-VMAssignableDevice -LocationPath $loc -VMName VM-DB01` | يفصل جهاز PCIe عن الـ Host ويعطيه لـ VM (DDA). | [3.1.f](03-virtual-machines.md#topic-3.1.f) |
| `Set-VM -Name VM-AI01 -GuestControlledCacheTypes $true -LowMemoryMappedIoSpace 3GB -HighMemoryMappedIoSpace 33280MB` | يزيد مساحة MMIO لجهاز سيحصل على GPU بـ DDA. | [3.1.f](03-virtual-machines.md#topic-3.1.f) |
| `Get-VMHostPartitionableGpu` / `Set-VMHostPartitionableGpu -Name <gpu> -PartitionCount 4` | يعرض الـ GPUs القابلة للتقسيم ويضبط عدد الأجزاء. | [3.1.g](03-virtual-machines.md#topic-3.1.g) |
| `Add-VMGpuPartitionAdapter -VMName VM-VDI01` | يعطي جهازاً جزءاً من الـ GPU. | [3.1.g](03-virtual-machines.md#topic-3.1.g) |

#### نقاط الاستعادة والأقراص

| الأمر | الوظيفة | القسم |
|---|---|---|
| `Set-VM -Name VM-APP01 -CheckpointType ProductionOnly -AutomaticCheckpointsEnabled $false` | يفرض نقاط Production فقط ويعطل النقاط التلقائية. | [3.1.h](03-virtual-machines.md#topic-3.1.h) |
| `Checkpoint-VM -Name VM-APP01 -SnapshotName 'Before-Update'` | ينشئ نقطة استعادة. | [3.1.h](03-virtual-machines.md#topic-3.1.h) |
| `Get-VMCheckpoint` / `Restore-VMCheckpoint` / `Remove-VMCheckpoint` | يسرد النقاط ويستعيد إحداها ويحذفها (الحذف يدمج AVHDX). | [3.1.h](03-virtual-machines.md#topic-3.1.h) |
| `New-VHD -Path <path>.vhdx -SizeBytes 100GB -Fixed` | ينشئ قرصاً ثابت الحجم (و`-Dynamic` أو `-ParentPath ... -Differencing`). | [3.1.j](03-virtual-machines.md#topic-3.1.j) |
| `Add-VMHardDiskDrive -VMName VM-APP01 -ControllerType SCSI -Path <path>` | يضيف قرصاً إلى جهاز على SCSI controller. | [3.1.j](03-virtual-machines.md#topic-3.1.j) |
| `Resize-VHD -Path <path> -SizeBytes 200GB` | يكبّر القرص (ثم توسيع القسم داخل الضيف). | [3.1.j](03-virtual-machines.md#topic-3.1.j) |
| `Convert-VHD -Path <old>.vhd -DestinationPath <new>.vhdx -VHDType Dynamic` | يحول صيغة القرص أو نوعه. | [3.1.j](03-virtual-machines.md#topic-3.1.j) |
| `Get-VHD -Path <path>` / `Merge-VHD` / `Optimize-VHD` | يعرض الصيغة والنوع والأب، ويدمج القرص الفرقي، ويضغط القرص الديناميكي. | [3.1.j](03-virtual-machines.md#topic-3.1.j) |

#### الشبكة والتجميع والـ Switch والنسخ

| الأمر | الوظيفة | القسم |
|---|---|---|
| `Add-VMNetworkAdapter -VMName VM-WEB01 -SwitchName SET-EXT -Name Frontend -DeviceNaming On` | يضيف محول شبكة مع تمرير اسمه إلى الضيف. | [3.1.k](03-virtual-machines.md#topic-3.1.k) |
| `Set-VMNetworkAdapterVlan -VMName VM-WEB01 -VMNetworkAdapterName Frontend -Access -VlanId 10` | يضع المحول في VLAN (و`-Trunk -AllowedVlanIdList` للـ Trunk). | [3.1.k](03-virtual-machines.md#topic-3.1.k) |
| `Set-VMNetworkAdapter -VMName VM-WEB01 -DhcpGuard On -RouterGuard On -MaximumBandwidth <bps> -MinimumBandwidthWeight 20` | يفعّل الحمايات ويضبط الـ Bandwidth. | [3.1.k](03-virtual-machines.md#topic-3.1.k) |
| `Set-VMNetworkAdapter -VMName VM-IDS01 -PortMirroring Destination` | يجعل الجهاز وجهة لـ Port mirroring (و`Source` للمصدر). | [3.1.k](03-virtual-machines.md#topic-3.1.k) |
| `New-VMSwitch -Name SET-EXT -NetAdapterName NIC1,NIC2 -EnableEmbeddedTeaming $true -AllowManagementOS $false` | ينشئ Virtual Switch بتجميع SET. | [3.1.l](03-virtual-machines.md#topic-3.1.l) |
| `Set-VMSwitchTeam -Name SET-EXT -LoadBalancingAlgorithm HyperVPort` | يغير خوارزمية التوزيع في SET. | [3.1.l](03-virtual-machines.md#topic-3.1.l) |
| `Add-VMNetworkAdapter -ManagementOS -Name Mgmt -SwitchName SET-EXT` | يضيف vNIC للـ Host على الـ Switch. | [3.1.l](03-virtual-machines.md#topic-3.1.l) |
| `Set-VMNetworkAdapter -VMName VM-APP01 -AllowTeaming On` | يسمح بالتجميع داخل الضيف. | [3.1.l](03-virtual-machines.md#topic-3.1.l) |
| `New-NetLbfoTeam -Name GuestTeam -TeamMembers 'Ethernet','Ethernet 2' -TeamingMode SwitchIndependent` | ينشئ فريق LBFO (داخل الضيف أو على Server لا يستخدم Hyper-V switch). | [3.1.l](03-virtual-machines.md#topic-3.1.l) |
| `New-VMSwitch -Name VM-EXT -NetAdapterName Ethernet -AllowManagementOS $true` | ينشئ External switch. | [3.1.m](03-virtual-machines.md#topic-3.1.m) |
| `New-VMSwitch -Name LAB-INT -SwitchType Internal` / `-SwitchType Private` | ينشئ Internal أو Private switch. | [3.1.m](03-virtual-machines.md#topic-3.1.m) |
| `Get-VMSwitchExtension -VMSwitchName VM-EXT` | يعرض امتدادات الـ Switch وحالتها. | [3.1.m](03-virtual-machines.md#topic-3.1.m) |
| `Set-VMReplicationServer -ReplicationEnabled $true -AllowedAuthenticationType Kerberos -DefaultStorageLocation D:\Replica` | يجعل الـ Host مستقبلاً لـ Hyper-V Replica. | [3.1.n](03-virtual-machines.md#topic-3.1.n) |
| `Enable-VMReplication -VMName VM-WEB01 -ReplicaServerName HV02.corp.example.com -ReplicaServerPort 80 -AuthenticationType Kerberos -ReplicationFrequencySec 300 -RecoveryHistory 4` | يفعّل النسخ لجهاز بتردد 5 دقائق وأربع نقاط استعادة. | [3.1.n](03-virtual-machines.md#topic-3.1.n) |
| `Start-VMInitialReplication -VMName VM-WEB01` | يبدأ النسخ الأولي. | [3.1.n](03-virtual-machines.md#topic-3.1.n) |
| `Measure-VMReplication -VMName VM-WEB01` | يعرض صحة النسخ وآخر نسخ ناجح. | [3.1.n](03-virtual-machines.md#topic-3.1.n) |
| `Start-VMFailover -VMName VM-WEB01 -AsTest` / `Stop-VMFailover -VMName VM-WEB01` | ينشئ نسخة اختبار معزولة ثم يزيلها. | [3.1.n](03-virtual-machines.md#topic-3.1.n) |

#### الإتاحة العالية بـ Failover Clustering (الوحدة FailoverClusters)

| الأمر | الوظيفة | القسم |
|---|---|---|
| `Test-Cluster -Node HV01, HV02` | يتحقق من صلاحية الـ Nodes قبل بناء الـ Cluster. | [3.1.i](03-virtual-machines.md#topic-3.1.i) |
| `New-Cluster -Name CLU-HV -Node HV01, HV02 -StaticAddress 10.0.100.50` | ينشئ الـ Cluster. | [3.1.i](03-virtual-machines.md#topic-3.1.i) |
| `Set-ClusterQuorum -FileShareWitness \\FS01.corp.example.com\Witness-CLU-HV` | يضبط File share witness (و`-CloudWitness` لـ Azure Storage). | [3.1.i](03-virtual-machines.md#topic-3.1.i) |
| `Add-ClusterSharedVolume -Name 'Cluster Disk 1'` | يحول قرص الـ Cluster إلى CSV. | [3.1.i](03-virtual-machines.md#topic-3.1.i) |
| `Add-ClusterVirtualMachineRole -VMName VM-APP01` | يجعل جهازاً افتراضياً دوراً عالي الإتاحة. | [3.1.i](03-virtual-machines.md#topic-3.1.i) |
| `Move-ClusterVirtualMachineRole -Name VM-APP01 -Node HV02 -MigrationType Live` | ينقل الجهاز حياً إلى Node آخر. | [3.1.i](03-virtual-machines.md#topic-3.1.i) |
| `Suspend-ClusterNode -Name HV01 -Drain` / `Resume-ClusterNode -Name HV01 -Failback Immediate` | يفرغ Node للصيانة ثم يعيده. | [3.1.i](03-virtual-machines.md#topic-3.1.i) |
| `(Get-ClusterGroup -Name DC01).AntiAffinityClassNames = 'DomainControllers'` | يمنع وضع أجهزة متماثلة على Node واحد. | [3.1.i](03-virtual-machines.md#topic-3.1.i) |
| `Get-ClusterLog -Destination C:\Temp` | يجمع سجل الـ Cluster التفصيلي للتشخيص. | [3.1.i](03-virtual-machines.md#topic-3.1.i) |

#### أجهزة Azure الافتراضية (Az.Compute وaz vm وaz network)

| الأمر | الوظيفة | القسم |
|---|---|---|
| `New-AzDiskConfig -Location <region> -CreateOption Empty -DiskSizeGB 256 -SkuName Premium_LRS` ثم `New-AzDisk` | ينشئ قرصاً مُداراً. | [3.2.a](03-virtual-machines.md#topic-3.2.a) |
| `Add-AzVMDataDisk -VM $vm -Name <disk> -CreateOption Attach -ManagedDiskId $disk.Id -Lun 0 -Caching ReadOnly` ثم `Update-AzVM` | يربط قرص بيانات بجهاز بـ LUN ونمط Cache. | [3.2.a](03-virtual-machines.md#topic-3.2.a) |
| `New-AzSnapshotConfig -SourceUri $disk.Id -CreateOption Copy -Incremental` ثم `New-AzSnapshot` | ينشئ Snapshot تزايدية لقرص. | [3.2.a](03-virtual-machines.md#topic-3.2.a) |
| `az disk update --resource-group <rg> --name <disk> --size-gb 512` | يكبر قرصاً مُداراً (ثم توسيع القسم داخل Windows). | [3.2.a](03-virtual-machines.md#topic-3.2.a) |
| `az vm list-vm-resize-options --resource-group <rg> --name vm-app01 -o table` | يسرد الأحجام المتاحة على الـ Cluster الحالي للجهاز. | [3.2.b](03-virtual-machines.md#topic-3.2.b) |
| `az vm resize --resource-group <rg> --name vm-app01 --size Standard_D8s_v5` | يغير حجم الجهاز (يعيد تشغيله). | [3.2.b](03-virtual-machines.md#topic-3.2.b) |
| `Stop-AzVM -ResourceGroupName <rg> -Name vm-app01 -Force` | يوقف الجهاز ويحرره (Deallocate) لتغيير الحجم إلى أي Hardware. | [3.2.b](03-virtual-machines.md#topic-3.2.b) |
| `az vmss scale --resource-group <rg> --name vmss-web --new-capacity 4` | يغير عدد نسخ Scale set يدوياً. | [3.2.b](03-virtual-machines.md#topic-3.2.b) |
| `az monitor autoscale create ... --min-count 2 --max-count 10 --count 2` ثم `az monitor autoscale rule create ... --condition "Percentage CPU > 70 avg 10m" --scale out 1` | ينشئ إعداد Autoscale وقواعد التوسع والتقلص. | [3.2.b](03-virtual-machines.md#topic-3.2.b) |
| `New-AzAvailabilitySet -ResourceGroupName <rg> -Name avset-app -Location <region> -PlatformFaultDomainCount 2 -PlatformUpdateDomainCount 5 -Sku Aligned` | ينشئ Availability set لأجهزة بأقراص مُدارة. | [3.2.c](03-virtual-machines.md#topic-3.2.c) |
| `az vm create ... --zone 2` | ينشئ جهازاً في Availability zone محددة. | [3.2.c](03-virtual-machines.md#topic-3.2.c) |
| `az network bastion create --resource-group <rg> --name bas-corp --vnet-name vnet-corp --public-ip-address pip-bastion --sku Standard --enable-tunneling true` | ينشر Azure Bastion مع دعم العميل الأصلي. | [3.2.d](03-virtual-machines.md#topic-3.2.d) |
| `az network bastion rdp --resource-group <rg> --name bas-corp --target-resource-id <vm-id>` | يتصل بـ RDP عبر Bastion من العميل الأصلي. | [3.2.d](03-virtual-machines.md#topic-3.2.d) |
| `Set-AzJitNetworkAccessPolicy` / `Start-AzJitNetworkAccessPolicy` | يعرّف Policy الـ JIT لجهاز ثم يطلب فتح Port مؤقتاً لعنوان محدد (الوحدة Az.Security). | [3.2.d](03-virtual-machines.md#topic-3.2.d) |
| `az network vnet update --resource-group <rg> --name vnet-corp --dns-servers 10.20.0.4 10.20.0.5` | يضبط DNS مخصصاً للـ VNet (يحتاج تجديد الإعداد داخل الأجهزة). | [3.2.e](03-virtual-machines.md#topic-3.2.e) |
| `az network nic ip-config update --resource-group <rg> --nic-name <nic> --name ipconfig1 --private-ip-address 10.20.1.10` | يجعل العنوان الخاص ثابتاً على مستوى Azure. | [3.2.e](03-virtual-machines.md#topic-3.2.e) |
| `az network nsg rule create ... --priority 200 --direction Inbound --access Allow --protocol Tcp --destination-asgs asg-web --destination-port-ranges 443` | ينشئ قاعدة NSG تستهدف ASG. | [3.2.e](03-virtual-machines.md#topic-3.2.e) |
| `az network nic update --resource-group <rg> --name <nic> --accelerated-networking true` | يفعّل Accelerated Networking (والجهاز محرر). | [3.2.e](03-virtual-machines.md#topic-3.2.e) |
| `az network nic list-effective-nsg` / `az network nic show-effective-route-table` | يعرضان القواعد والمسارات الفعالة على NIC. | [3.2.e](03-virtual-machines.md#topic-3.2.e) |
| `az network watcher test-ip-flow --vm <vm> --direction Inbound --protocol TCP --local <ip:port> --remote <ip:port>` | يختبر هل يسمح NSG بالـ Packet ويسمي القاعدة. | [3.2.e](03-virtual-machines.md#topic-3.2.e) |


### A2.4 الفصل 4: DNS وDHCP

الأقسام المرتبطة: [4.1.a](04-networking.md#topic-4.1.a)، [4.1.b](04-networking.md#topic-4.1.b)، [4.1.c](04-networking.md#topic-4.1.c)، [4.1.d](04-networking.md#topic-4.1.d)، [4.1.e](04-networking.md#topic-4.1.e)، [4.1.f](04-networking.md#topic-4.1.f)، [4.2.a](04-networking.md#topic-4.2.a)، [4.2.b](04-networking.md#topic-4.2.b)، [4.2.c](04-networking.md#topic-4.2.c)، [4.2.d](04-networking.md#topic-4.2.d)، [4.2.e](04-networking.md#topic-4.2.e)، [7.2.b](07-monitoring-troubleshooting.md#topic-7.2.b)

#### DNS Server (الوحدة DnsServer)

| الأمر | الوظيفة | القسم |
|---|---|---|
| `Get-DnsServerZone -ComputerName DC01` | يسرد المناطق ونوعها وهل هي مدمجة ونطاق نسخها ونمط التحديث. | [4.1.a](04-networking.md#topic-4.1.a) |
| `ConvertTo-DnsServerPrimaryZone -Name apps.corp.example.com -ReplicationScope Domain -Force` | يحول منطقة ملفية إلى منطقة مدمجة في AD DS. | [4.1.a](04-networking.md#topic-4.1.a) |
| `Set-DnsServerPrimaryZone -Name apps.corp.example.com -DynamicUpdate Secure` | يفرض التحديث الديناميكي الآمن. | [4.1.a](04-networking.md#topic-4.1.a) |
| `nltest /dsregdns` | يعيد تسجيل سجلات الـ DC في DNS. | [4.1.a](04-networking.md#topic-4.1.a) |
| `dcdiag /test:dns /v /s:DC02` | يختبر صحة DNS الخاصة بـ Domain Controller. | [4.1.a](04-networking.md#topic-4.1.a) |
| `Add-DnsServerPrimaryZone -NetworkId 10.20.30.0/24 -ReplicationScope Domain -DynamicUpdate Secure` | ينشئ منطقة بحث عكسي مدمجة. | [4.1.b](04-networking.md#topic-4.1.b) |
| `Add-DnsServerResourceRecordA -ZoneName corp.example.com -Name app01 -IPv4Address 10.20.30.45 -CreatePtr` | يضيف سجل A مع PTR. | [4.1.b](04-networking.md#topic-4.1.b) |
| `Add-DnsServerResourceRecordCName` / `Add-DnsServerResourceRecordMX` / `Add-DnsServerResourceRecord -Txt` | يضيف سجلات CNAME وMX وTXT. | [4.1.b](04-networking.md#topic-4.1.b) |
| `Add-DnsServerZoneDelegation -Name corp.example.com -ChildZoneName branch -NameServer brdns01.branch.corp.example.com -IPAddress 10.30.0.10` | يفوض نطاقاً فرعياً. | [4.1.b](04-networking.md#topic-4.1.b) |
| `Set-DnsServerZoneAging -Name corp.example.com -Aging $true -NoRefreshInterval 7.00:00:00 -RefreshInterval 7.00:00:00` | يفعّل Aging على المنطقة. | [4.1.b](04-networking.md#topic-4.1.b) |
| `Set-DnsServerScavenging -ScavengingState $true -ScavengingInterval 7.00:00:00` | يفعّل الكنس على الـ Server. | [4.1.b](04-networking.md#topic-4.1.b) |
| `Remove-DnsServerResourceRecord -ZoneName corp.example.com -Name FS01 -RRType A -RecordData 10.10.2.20 -Force` | يحذف سجلاً قديماً بعينه. | [7.2.b](07-monitoring-troubleshooting.md#topic-7.2.b) |
| `Set-DnsServerForwarder -IPAddress 172.16.0.53,172.16.0.54 -UseRootHint $false` | يضبط الـ Forwarders ويمنع الرجوع إلى Root hints. | [4.1.c](04-networking.md#topic-4.1.c) |
| `Add-DnsServerConditionalForwarderZone -Name partner.example.net -MasterServers 192.168.50.10 -ReplicationScope Forest` | ينشئ Conditional forwarder مخزناً في AD DS. | [4.1.c](04-networking.md#topic-4.1.c) |
| `Set-DnsServerForwarder -IPAddress 168.63.129.16` | على DNS Server داخل Azure: يحيل الاستعلامات إلى DNS المقدَّم من Azure لحل Private DNS zones. | [4.1.d](04-networking.md#topic-4.1.d) |
| `az network private-dns zone create` / `az network private-dns link vnet create` | ينشئ Private DNS zone ويربطها بالـ VNet. | [4.1.d](04-networking.md#topic-4.1.d) |
| `Add-DnsServerClientSubnet -Name JeddahSubnet -IPv4Subnet 10.30.0.0/16` | يعرّف Client subnet للـ Policies. | [4.1.e](04-networking.md#topic-4.1.e) |
| `Add-DnsServerZoneScope -ZoneName apps.example.net -Name JeddahScope` | ينشئ Zone scope. | [4.1.e](04-networking.md#topic-4.1.e) |
| `Add-DnsServerQueryResolutionPolicy -Name JeddahPolicy -Action ALLOW -ClientSubnet 'EQ,JeddahSubnet' -ZoneScope 'JeddahScope,1' -ZoneName apps.example.net` | يوجه Clients الـ Subnet إلى Zone scope خاص. | [4.1.e](04-networking.md#topic-4.1.e) |
| `Set-DnsServerRecursionScope -Name . -EnableRecursion $false` / `Add-DnsServerRecursionScope` | يعطل التكرار افتراضياً ويضيف نطاق تكرار للداخليين. | [4.1.e](04-networking.md#topic-4.1.e) |
| `Invoke-DnsServerZoneSign -ZoneName corp.example.com -SignWithDefault -Force` | يوقّع المنطقة بـ DNSSEC بالإعدادات الافتراضية. | [4.1.f](04-networking.md#topic-4.1.f) |
| `Get-DnsServerDnsSecZoneSetting` / `Get-DnsServerSigningKey` | يعرض إعدادات DNSSEC والمفاتيح. | [4.1.f](04-networking.md#topic-4.1.f) |
| `Set-DnsServerDnsSecZoneSetting -ZoneName corp.example.com -DistributeTrustAnchor DnsKey` | يوزع Trust anchor على DNS Servers المدمجة. | [4.1.f](04-networking.md#topic-4.1.f) |
| `Add-DnsClientNrptRule -Namespace .corp.example.com -DnsSecEnable -DnsSecValidationRequired` | يفرض التحقق بـ DNSSEC على الـ Client لهذا النطاق (يُنشر عادة بـ GPO). | [4.1.f](04-networking.md#topic-4.1.f) |
| `Resolve-DnsName app01.corp.example.com -Server RDNS01 -DnssecOk` | يستعلم مع طلب سجلات DNSSEC. | [4.1.f](04-networking.md#topic-4.1.f) |

#### DHCP Server (الوحدة DhcpServer)

| الأمر | الوظيفة | القسم |
|---|---|---|
| `Install-WindowsFeature -Name DHCP -IncludeManagementTools` ثم `Add-DhcpServerSecurityGroup` | يثبت الدور وينشئ مجموعتي DHCP Administrators وDHCP Users. | [4.2.a](04-networking.md#topic-4.2.a) |
| `Add-DhcpServerInDC -DnsName srv-dhcp01.corp.example.com -IPAddress 10.0.100.21` / `Get-DhcpServerInDC` | يفوض DHCP Server في AD DS ويسرد المفوضين. | [4.2.a](04-networking.md#topic-4.2.a) |
| `Set-DhcpServerv4OptionValue -DnsServer 10.0.100.10,10.0.100.11 -DnsDomain corp.example.com` | يضبط خيارات على مستوى الـ Server (أو النطاق مع `-ScopeId`). | [4.2.a](04-networking.md#topic-4.2.a) |
| `Set-DhcpServerv4DnsSetting -DynamicUpdates Always -DeleteDnsRROnLeaseExpiry $true` | يجعل DHCP يسجل السجلات نيابة عن الـ Clients ويحذفها عند انتهاء الإيجار. | [4.2.a](04-networking.md#topic-4.2.a) |
| `Set-DhcpServerDnsCredential -Credential (Get-Credential)` | يحدد الحساب الذي يسجل به DHCP في DNS. | [4.2.a](04-networking.md#topic-4.2.a) |
| `Add-DhcpServerv4Policy -Name IP-Phones -Condition OR -MacAddress 'EQ,001B54*' -ScopeId 10.0.10.0` | ينشئ DHCP policy حسب MAC Prefix. | [4.2.a](04-networking.md#topic-4.2.a) |
| `Get-NetIPConfiguration` / `Find-NetRoute -RemoteIPAddress <ip>` | يعرضان إعداد IP على الجهاز والمسار المختار لوجهة. | [4.2.b](04-networking.md#topic-4.2.b) |
| `Add-DhcpServerv4Scope -Name F1-STAFF -StartRange 10.0.20.1 -EndRange 10.0.20.254 -SubnetMask 255.255.255.0 -LeaseDuration 8.00:00:00 -State InActive` | ينشئ نطاقاً غير مفعّل حتى تكتمل خياراته. | [4.2.c](04-networking.md#topic-4.2.c) |
| `Add-DhcpServerv4ExclusionRange -ScopeId 10.0.20.0 -StartRange 10.0.20.1 -EndRange 10.0.20.9` | يستثني مدى من التوزيع. | [4.2.c](04-networking.md#topic-4.2.c) |
| `Set-DhcpServerv4OptionValue -ScopeId 10.0.20.0 -Router 10.0.20.1` ثم `Set-DhcpServerv4Scope -ScopeId 10.0.20.0 -State Active` | يضبط الـ Default Gateway ثم يفعّل النطاق. | [4.2.c](04-networking.md#topic-4.2.c) |
| `Add-DhcpServerv4Superscope -SuperscopeName F1-MULTINET -ScopeId 10.0.20.0,10.0.21.0` | يجمع نطاقين في Superscope. | [4.2.c](04-networking.md#topic-4.2.c) |
| `Get-DhcpServerv4ScopeStatistics -ScopeId 10.0.20.0` | يعرض نسبة الاستخدام والعناوين الحرة. | [4.2.c](04-networking.md#topic-4.2.c) |
| `Export-DhcpServer` / `Import-DhcpServer` | يصدّر إعداد DHCP وإيجاراته ويستورده عند الترحيل. | [4.2.c](04-networking.md#topic-4.2.c) |
| `Add-DhcpServerv4Reservation -ScopeId 10.0.20.0 -IPAddress 10.0.20.20 -ClientId 00-15-5D-0A-14-32 -Name PRN-F1-01` | ينشئ حجزاً لعنوان MAC. | [4.2.d](04-networking.md#topic-4.2.d) |
| `Get-DhcpServerv4Lease -ScopeId 10.0.20.0` ثم تمريره إلى `Add-DhcpServerv4Reservation` | يحول إيجارات حالية إلى حجوزات. | [4.2.d](04-networking.md#topic-4.2.d) |
| `Add-DhcpServerv4Failover -Name HQ-LB -PartnerServer srv-dhcp02.corp.example.com -ScopeId 10.0.10.0 -LoadBalancePercent 50 -MaxClientLeadTime 01:00:00 -SharedSecret <secret>` | ينشئ شراكة Failover بنمط Load balance (و`-ServerRole Active -ReservePercent 5` لـ Hot standby)؛ السر يُقرأ آمناً كما في القسم. | [4.2.e](04-networking.md#topic-4.2.e) |
| `Get-DhcpServerv4Failover` | يعرض الشراكات ونمطها وحالتها. | [4.2.e](04-networking.md#topic-4.2.e) |
| `Invoke-DhcpServerv4FailoverReplication -ScopeId 10.0.20.0 -Force` | ينسخ إعداد النطاق (الخيارات والحجوزات) إلى الشريك بعد التعديل. | [4.2.d](04-networking.md#topic-4.2.d) |


### A2.5 الفصل 5: Azure Files وخدمات الملفات والتخزين

الأقسام المرتبطة: [5.1.a](05-storage-and-files.md#topic-5.1.a)، [5.1.b](05-storage-and-files.md#topic-5.1.b)، [5.1.c](05-storage-and-files.md#topic-5.1.c)، [5.1.d](05-storage-and-files.md#topic-5.1.d)، [5.1.e](05-storage-and-files.md#topic-5.1.e)، [5.1.f](05-storage-and-files.md#topic-5.1.f)، [5.2.a](05-storage-and-files.md#topic-5.2.a)، [5.2.b](05-storage-and-files.md#topic-5.2.b)، [5.2.c](05-storage-and-files.md#topic-5.2.c)، [5.2.d](05-storage-and-files.md#topic-5.2.d)، [5.2.e](05-storage-and-files.md#topic-5.2.e)، [5.3.a](05-storage-and-files.md#topic-5.3.a)، [5.3.b](05-storage-and-files.md#topic-5.3.b)، [5.3.c](05-storage-and-files.md#topic-5.3.c)، [5.3.d](05-storage-and-files.md#topic-5.3.d)، [5.3.e](05-storage-and-files.md#topic-5.3.e)، [5.3.f](05-storage-and-files.md#topic-5.3.f)، [5.3.g](05-storage-and-files.md#topic-5.3.g)، [5.3.h](05-storage-and-files.md#topic-5.3.h)، [5.3.i](05-storage-and-files.md#topic-5.3.i)، [5.3.j](05-storage-and-files.md#topic-5.3.j)، [5.3.k](05-storage-and-files.md#topic-5.3.k)، [7.3.c](07-monitoring-troubleshooting.md#topic-7.3.c)

#### Azure Files وAzure File Sync (Az.Storage وAz.StorageSync)

| الأمر | الوظيفة | القسم |
|---|---|---|
| `New-AzStorageAccount -ResourceGroupName <rg> -Name stcorpfiles01 -Location <region> -Kind StorageV2 -SkuName Standard_ZRS -EnableHttpsTrafficOnly $true -MinimumTlsVersion TLS1_2` | ينشئ حساب تخزين بتكرار ZRS. | [5.1.a](05-storage-and-files.md#topic-5.1.a) |
| `New-AzRmStorageShare -ResourceGroupName <rg> -StorageAccountName <sa> -Name finance -AccessTier TransactionOptimized -QuotaGiB 1024` | ينشئ مشاركة Azure Files بفئة وحصة. | [5.1.a](05-storage-and-files.md#topic-5.1.a) |
| `Update-AzStorageFileServiceProperty ... -EnableShareDeleteRetentionPolicy $true -ShareRetentionDays 14` | يفعّل Soft delete للمشاركات. | [5.1.a](05-storage-and-files.md#topic-5.1.a) |
| `az storage share-rm create --resource-group <rg> --storage-account <sa> --name archive --quota 2048 --access-tier Cool` | المقابل في Azure CLI لإنشاء مشاركة. | [5.1.a](05-storage-and-files.md#topic-5.1.a) |
| `Test-NetConnection -ComputerName stcorpfiles01.file.core.windows.net -Port 445` | يتحقق من وصول SMB إلى المشاركة (كثير من مزودي الإنترنت يحجبون 445). | [5.1.a](05-storage-and-files.md#topic-5.1.a) |
| `Join-AzStorageAccount -ResourceGroupName <rg> -StorageAccountName <sa> -DomainAccountType ComputerAccount -OrganizationalUnitDistinguishedName <OU>` | من الوحدة AzFilesHybrid: يسجل حساب التخزين في AD DS لمصادقة Kerberos. | [5.1.b](05-storage-and-files.md#topic-5.1.b) |
| `Debug-AzStorageAccountAuth -StorageAccountName <sa> -ResourceGroupName <rg> -Verbose` | يشخص مشكلات مصادقة AD DS مع Azure Files. | [5.1.b](05-storage-and-files.md#topic-5.1.b) |
| `az role assignment create --assignee-object-id <group> --role "Storage File Data SMB Share Contributor" --scope <share-id>` | يمنح إذناً على مستوى المشاركة. | [5.1.b](05-storage-and-files.md#topic-5.1.b) |
| `icacls F:\ /grant 'CORP\GG-Finance-Modify:(OI)(CI)M'` | يضبط أذونات NTFS على المشاركة بعد تركيبها. | [5.1.b](05-storage-and-files.md#topic-5.1.b) |
| `New-AzStorageSyncService` / `New-AzStorageSyncGroup` / `New-AzStorageSyncCloudEndpoint` | ينشئ خدمة المزامنة ومجموعة المزامنة ونقطة النهاية السحابية. | [5.1.c](05-storage-and-files.md#topic-5.1.c) |
| `Register-AzStorageSyncServer -ParentObject $sss` | يسجل الـ Server المحلي (بعد تثبيت الـ Agent) في الخدمة. | [5.1.c](05-storage-and-files.md#topic-5.1.c) |
| `New-AzStorageSyncServerEndpoint -Name <name> -SyncGroup $sg -ServerResourceId <id> -ServerLocalPath E:\Finance -CloudTiering -VolumeFreeSpacePercent 20 -TierFilesOlderThanDays 30` | يضيف مجلداً محلياً إلى المزامنة مع Cloud tiering. | [5.1.c](05-storage-and-files.md#topic-5.1.c) |
| `Invoke-StorageSyncFileRecall -Path E:\Finance\Budget-2027` | يستدعي الملفات المتدرجة إلى الـ Server. | [5.1.c](05-storage-and-files.md#topic-5.1.c) |
| `Invoke-AzStorageSyncChangeDetection` | يشغّل اكتشاف التغييرات على المشاركة السحابية فوراً بدلاً من انتظار الدورة. | [5.1.c](05-storage-and-files.md#topic-5.1.c) |
| `Debug-StorageSyncServer -FileSyncErrorsReport` | يعرض الملفات التي فشلت مزامنتها وأسبابها (على الـ Server المسجل). | [5.1.d](05-storage-and-files.md#topic-5.1.d) |
| `Test-StorageSyncNetworkConnectivity` | يختبر وصول الـ Server إلى نقاط نهاية Azure File Sync. | [5.1.d](05-storage-and-files.md#topic-5.1.d) |
| `Get-WinEvent -LogName 'Microsoft-FileSync-Agent/Telemetry' -FilterXPath '*[System[EventID=9102]]'` | يقرأ أحداث Sessions المزامنة من سجل الـ Agent. | [5.1.d](05-storage-and-files.md#topic-5.1.d) |
| `Get-DfsrBacklog -GroupName RG-Finance -FolderName Finance -SourceComputerName BR-FS01 -DestinationComputerName HQ-FS01` | يتحقق من أن الـ Backlog صفر قبل إيقاف DFSR والانتقال إلى Azure File Sync. | [5.1.e](05-storage-and-files.md#topic-5.1.e) |
| `Remove-DfsReplicationGroup -GroupName RG-Finance -RemoveReplicatedFolders -Force` | يزيل مجموعة DFSR بعد اكتمال الترحيل. | [5.1.e](05-storage-and-files.md#topic-5.1.e) |
| `robocopy \\OLD-FS02\Projects P:\ /MT:20 /R:2 /W:1 /B /MIR /COPY:DATSO /DCOPY:DAT /UNILOG:<log>` | ينسخ البيانات مع الأذونات والسمات إلى مشاركة Azure (يُكرر للتمريرة الأخيرة عند التحويل). | [5.1.f](05-storage-and-files.md#topic-5.1.f) |
| `New-DfsnFolderTarget` / `Remove-DfsnFolderTarget` | يضيف الهدف الجديد في Azure إلى مسار DFS Namespace ويزيل القديم دون تغيير المسار عند المستخدمين. | [5.1.f](05-storage-and-files.md#topic-5.1.f) |

#### مشاركات Windows Server وFSRM وDFS وSMB

| الأمر | الوظيفة | القسم |
|---|---|---|
| `New-SmbShare -Name Finance -Path D:\Shares\Finance -FullAccess 'NT AUTHORITY\Authenticated Users' -FolderEnumerationMode AccessBased -CachingMode None` | ينشئ مشاركة مع ABE وبلا تخزين دون اتصال. | [5.2.a](05-storage-and-files.md#topic-5.2.a) |
| `Get-SmbShareAccess -Name Finance` / `Grant-SmbShareAccess` | يعرض أذونات المشاركة ويعدلها. | [5.2.a](05-storage-and-files.md#topic-5.2.a) |
| `icacls D:\Shares\Finance /inheritance:r /grant:r 'CORP\DL-FS-Finance-Modify:(OI)(CI)M'` | يضبط أذونات NTFS ويقطع الوراثة. | [5.2.a](05-storage-and-files.md#topic-5.2.a) |
| `Install-WindowsFeature FS-Resource-Manager -IncludeManagementTools` | يثبت FSRM. | [5.2.b](05-storage-and-files.md#topic-5.2.b) |
| `Set-FsrmSetting -SmtpServer smtp.corp.example.com -AdminEmailAddress fileops@corp.example.com` | يضبط بريد إشعارات FSRM. | [5.2.b](05-storage-and-files.md#topic-5.2.b) |
| `New-FsrmQuotaTemplate -Name 'Home 5GB Hard' -Size 5GB -Threshold $th` / `New-FsrmAutoQuota -Path D:\Home -Template 'Home 5GB Hard'` | ينشئ Template حصة ويطبقه تلقائياً على المجلدات الفرعية. | [5.2.b](05-storage-and-files.md#topic-5.2.b) |
| `New-FsrmFileScreen -Path D:\Shares -IncludeGroup 'Audio and Video Files' -Active` | يحجب أنواع ملفات حجباً نشطاً. | [5.2.b](05-storage-and-files.md#topic-5.2.b) |
| `New-FsrmStorageReport -Name 'Weekly large files' -Namespace D:\Shares -ReportType LargeFiles -Schedule $sched` | يجدول تقرير تخزين. | [5.2.b](05-storage-and-files.md#topic-5.2.b) |
| `New-FsrmClassificationRule` / `Start-FsrmClassification` | يعرّف قاعدة تصنيف ويشغل التصنيف. | [5.2.b](05-storage-and-files.md#topic-5.2.b) |
| `New-DfsnRoot -Path \\corp.example.com\Files -TargetPath \\NS01\Files -Type DomainV2 -EnableAccessBasedEnumeration $true` | ينشئ Namespace مبنياً على الـ Domain. | [5.2.c](05-storage-and-files.md#topic-5.2.c) |
| `New-DfsnFolder -Path \\corp.example.com\Files\Finance -TargetPath \\HQ-FS01\Finance` | يضيف مجلداً وهدفه في الـ Namespace. | [5.2.c](05-storage-and-files.md#topic-5.2.c) |
| `New-DfsReplicationGroup` / `New-DfsReplicatedFolder` / `Add-DfsrMember` / `Add-DfsrConnection` | يبني مجموعة نسخ DFSR وأعضاءها واتصالاتها. | [5.2.c](05-storage-and-files.md#topic-5.2.c) |
| `Set-DfsrMembership -GroupName RG-Finance -FolderName Finance -ComputerName HQ-FS01 -ContentPath D:\Shares\Finance -PrimaryMember $true -StagingPathQuotaInMB 16384` | يحدد المسار والعضو الأساسي وحصة الـ Staging. | [5.2.c](05-storage-and-files.md#topic-5.2.c) |
| `Update-DfsrConfigurationFromAD` | يجبر الأعضاء على قراءة إعداد DFSR الجديد من AD DS. | [5.2.c](05-storage-and-files.md#topic-5.2.c) |
| `Write-DfsrHealthReport` / `Get-DfsrBacklog` | تقرير صحة DFSR وعدد الملفات المنتظرة بين عضوين. | [5.2.c](05-storage-and-files.md#topic-5.2.c) |
| `dfsrdiag backlog /rgname:<group> /rfname:<folder> /smem:<src> /rmem:<dst>` | الأداة القديمة لقياس الـ Backlog (ما زالت مفيدة لـ SYSVOL). | [7.3.c](07-monitoring-troubleshooting.md#topic-7.3.c) |
| `dfsutil client property state '\\corp.example.com\Files\Finance'` | يعرض الهدف النشط الذي يستخدمه الـ Client. | [5.2.c](05-storage-and-files.md#topic-5.2.c) |
| `New-SmbServerCertificateMapping -Name fs-edge.corp.example.com -Thumbprint <thumbprint> -StoreName My` | يربط شهادة باسم الوصول لـ SMB over QUIC. | [5.2.d](05-storage-and-files.md#topic-5.2.d) |
| `Set-SmbServerCertificateMapping -Name fs-edge.corp.example.com -RequireClientAuthentication $true` / `Grant-SmbClientAccessToServer` | يفعّل التحكم بوصول الـ Clients بالشهادات ويسمح لشهادة محددة. | [5.2.d](05-storage-and-files.md#topic-5.2.d) |
| `net use Z: \\fs-edge.corp.example.com\Projects /TRANSPORT:QUIC` | يتصل بالمشاركة عبر QUIC صراحة. | [5.2.d](05-storage-and-files.md#topic-5.2.d) |
| `Get-SmbServerConfiguration` / `Set-SmbServerConfiguration -RequireSecuritySignature $true -Force` | يعرض إعدادات SMB Server ويفرض التوقيع الوارد. | [5.2.e](05-storage-and-files.md#topic-5.2.e) |
| `Set-SmbShare -Name HR -EncryptData $true -Force` | يفرض التشفير على مشاركة واحدة. | [5.2.e](05-storage-and-files.md#topic-5.2.e) |
| `Set-SmbServerConfiguration -Smb2DialectMin SMB300 -Force` | يرفع أقل إصدار SMB مقبول (Windows Server 2025). | [5.2.e](05-storage-and-files.md#topic-5.2.e) |
| `Get-SmbSession` / `Get-SmbOpenFile` / `Close-SmbOpenFile` | يعرض الـ Sessions والملفات المفتوحة ويغلق ملفاً عالقاً. | [5.2.e](05-storage-and-files.md#topic-5.2.e) |
| `Get-SmbConnection -ServerName FS01` | على الـ Client: الإصدار المتفاوض وهل الاتصال موقع ومشفر. | [5.2.e](05-storage-and-files.md#topic-5.2.e) |

#### الأقراص وStorage Spaces وS2D وStorage Replica (الوحدة Storage)

| الأمر | الوظيفة | القسم |
|---|---|---|
| `Get-Disk` / `Set-Disk -Number 2 -IsOffline $false` / `Initialize-Disk -Number 2 -PartitionStyle GPT` | يسرد الأقراص ويضعها Online ويهيئها بـ GPT. | [5.3.a](05-storage-and-files.md#topic-5.3.a) |
| `New-Partition -DiskNumber 2 -UseMaximumSize -DriveLetter D` ثم `Format-Volume -FileSystem NTFS -AllocationUnitSize 4096` | ينشئ قسماً ويهيئه. | [5.3.a](05-storage-and-files.md#topic-5.3.a) |
| `Add-PartitionAccessPath -AccessPath 'D:\Projects\Archive\'` | يركّب وحدة في مجلد (Mount point). | [5.3.a](05-storage-and-files.md#topic-5.3.a) |
| `Get-PartitionSupportedSize -DriveLetter E` ثم `Resize-Partition -DriveLetter E -Size <max>` | يوسع القسم إلى أقصى حجم بعد تكبير القرص (مع `Update-HostStorageCache`). | [5.3.a](05-storage-and-files.md#topic-5.3.a) |
| `diskpart` | الأداة التفاعلية القديمة لإدارة الأقراص؛ ما زالت تظهر في سيناريوهات الإصلاح. | [5.3.a](05-storage-and-files.md#topic-5.3.a) |
| `Get-PhysicalDisk -CanPool $true` ثم `New-StoragePool -FriendlyName Pool-Data -StorageSubSystemFriendlyName 'Windows Storage*' -PhysicalDisks $disks` | يجمع الأقراص المؤهلة في Pool. | [5.3.b](05-storage-and-files.md#topic-5.3.b) |
| `New-VirtualDisk -StoragePoolFriendlyName Pool-Data -FriendlyName VD-Files -ResiliencySettingName Mirror -NumberOfDataCopies 2 -ProvisioningType Fixed -UseMaximumSize` | ينشئ قرصاً افتراضياً بمرونة Mirror. | [5.3.b](05-storage-and-files.md#topic-5.3.b) |
| `Set-PhysicalDisk -InputObject $bad -Usage Retired` ثم `Repair-VirtualDisk` ثم `Remove-PhysicalDisk` | يستبدل قرصاً معطوباً بأمان. | [5.3.b](05-storage-and-files.md#topic-5.3.b) |
| `Get-StorageJob` | يتابع مهام الإصلاح وإعادة التوازن قبل الخطوة التالية. | [5.3.b](05-storage-and-files.md#topic-5.3.b) |
| `Enable-ClusterStorageSpacesDirect` | يفعّل S2D على الـ Cluster وينشئ الـ Pool ويربط الـ Cache. | [5.3.c](05-storage-and-files.md#topic-5.3.c) |
| `New-Volume -StoragePoolFriendlyName 'S2D*' -FriendlyName VMs01 -FileSystem CSVFS_ReFS -ResiliencySettingName Mirror -PhysicalDiskRedundancy 2 -Size 4TB` | ينشئ وحدة CSV بانعكاس ثلاثي. | [5.3.c](05-storage-and-files.md#topic-5.3.c) |
| `Get-HealthFault` / `Get-StorageSubSystem Cluster* ` ثم `Debug-StorageSubSystem` | يعرض أعطال Health Service ويشخص نظام التخزين. | [5.3.c](05-storage-and-files.md#topic-5.3.c) |
| `Test-SRTopology -SourceComputerName SR-SRV01 -SourceVolumeName F: -SourceLogVolumeName G: -DestinationComputerName SR-SRV02 -DestinationVolumeName F: -DestinationLogVolumeName G: -DurationInMinutes 30 -ResultPath C:\Temp` | يقيس المتطلبات والأداء قبل إنشاء الشراكة. | [5.3.d](05-storage-and-files.md#topic-5.3.d) |
| `New-SRPartnership -SourceComputerName SR-SRV01 -SourceRGName RG01 ... -LogSizeInBytes 32GB -ReplicationMode Synchronous` | ينشئ شراكة Storage Replica متزامنة. | [5.3.d](05-storage-and-files.md#topic-5.3.d) |
| `Get-SRGroup` / `Get-SRPartnership` | الأول يعرض مجموعات النسخ وحالة كل وحدة فيها (الخاصية `Replicas` ومنها `ReplicationStatus` و`NumOfBytesRemaining`)، والثاني يعرض الشراكات واتجاهها (المصدر والوجهة). | [5.3.d](05-storage-and-files.md#topic-5.3.d) |
| `Set-SRPartnership -NewSourceComputerName SR-SRV02 -SourceRGName RG02 -DestinationComputerName SR-SRV01 -DestinationRGName RG01` | يعكس الاتجاه (Failover) فتصبح الوجهة مصدراً. | [5.3.d](05-storage-and-files.md#topic-5.3.d) |

#### Deduplication وSMB Direct وStorage QoS وأنظمة الملفات وiSCSI

| الأمر | الوظيفة | القسم |
|---|---|---|
| `DDPEval.exe E:\Shares` | يقدّر التوفير المتوقع من Deduplication قبل التفعيل. | [5.3.e](05-storage-and-files.md#topic-5.3.e) |
| `Enable-DedupVolume -Volume E: -UsageType Default` / `Set-DedupVolume -MinimumFileAgeDays 3` | يفعّل Deduplication بنوع الاستخدام ويضبط عمر الملفات. | [5.3.e](05-storage-and-files.md#topic-5.3.e) |
| `Start-DedupJob -Volume E: -Type Optimization` / `Get-DedupJob` / `Get-DedupStatus` | يشغل مهمة ويتابعها ويعرض التوفير. | [5.3.e](05-storage-and-files.md#topic-5.3.e) |
| `New-NetQosPolicy -Name SMB -NetDirectPortMatchCondition 445 -PriorityValue8021Action 3` | يصنف حركة SMB Direct بأولوية 3. | [5.3.f](05-storage-and-files.md#topic-5.3.f) |
| `Enable-NetQosFlowControl -Priority 3` / `New-NetQosTrafficClass -Name SMB -Priority 3 -BandwidthPercentage 50 -Algorithm ETS` | يفعّل PFC للأولوية ويحجز عرض نطاق بـ ETS. | [5.3.f](05-storage-and-files.md#topic-5.3.f) |
| `Enable-NetAdapterQos` / `Enable-NetAdapterRdma` / `Get-NetAdapterRdma` | يفعّل DCB وRDMA على البطاقات ويتحقق منهما. | [5.3.f](05-storage-and-files.md#topic-5.3.f) |
| `Get-SmbClientNetworkInterface` / `Get-SmbMultichannelConnection` | يتحقق من أن SMB يرى البطاقات RDMA-capable ويستخدمها. | [5.3.f](05-storage-and-files.md#topic-5.3.f) |
| `New-StorageQosPolicy -Name Gold-SQL -PolicyType Dedicated -MinimumIops 1000 -MaximumIops 8000` | ينشئ Policy Storage QoS (و`Aggregated` للمشتركة). | [5.3.g](05-storage-and-files.md#topic-5.3.g) |
| `Get-VMHardDiskDrive` ثم `Set-VMHardDiskDrive -QoSPolicyID <id>` | يربط أقراص الأجهزة بالـ Policy. | [5.3.g](05-storage-and-files.md#topic-5.3.g) |
| `Get-StorageQosFlow` | يعرض تدفقات الإدخال والإخراج وحالتها مقابل الحدود. | [5.3.g](05-storage-and-files.md#topic-5.3.g) |
| `Format-Volume -DriveLetter F -FileSystem ReFS -AllocationUnitSize 65536 -SetIntegrityStreams $true` | يهيئ وحدة ReFS مع Integrity streams. | [5.3.h](05-storage-and-files.md#topic-5.3.h) |
| `Get-FileIntegrity` / `Set-FileIntegrity` | يعرض Integrity streams لملف أو مجلد ويضبطها. | [5.3.h](05-storage-and-files.md#topic-5.3.h) |
| `fsutil fsinfo refsinfo F:` | يعرض معلومات ReFS للوحدة. | [5.3.h](05-storage-and-files.md#topic-5.3.h) |
| `chkdsk E: /scan` | يفحص NTFS على الإنترنت دون فصل الوحدة (`Repair-Volume -Scan` مقابله في PowerShell). | [5.3.h](05-storage-and-files.md#topic-5.3.h) |
| `Install-WindowsFeature FS-iSCSITarget-Server` ثم `New-IscsiVirtualDisk` و`New-IscsiServerTarget` و`Add-IscsiVirtualDiskTargetMapping` | يبني iSCSI Target بقرص VHDX ويسمح لـ IQN محدد. | [5.3.i](05-storage-and-files.md#topic-5.3.i) |
| `Set-IscsiServerTarget -TargetName fs-target -EnableChap $true -Chap (Get-Credential)` | يفعّل CHAP على الـ Target. | [5.3.i](05-storage-and-files.md#topic-5.3.i) |
| `New-IscsiTargetPortal -TargetPortalAddress 10.0.110.50` / `Connect-IscsiTarget -NodeAddress <iqn> -IsPersistent $true -IsMultipathEnabled $true` | يكتشف الـ Target ويتصل به بـ Session دائمة متعددة المسارات. | [5.3.i](05-storage-and-files.md#topic-5.3.i) |
| `Enable-MSDSMAutomaticClaim -BusType iSCSI` / `Set-MSDSMGlobalDefaultLoadBalancePolicy -Policy RR` | يجعل MPIO يطالب بأقراص iSCSI ويضبط Round Robin. | [5.3.i](05-storage-and-files.md#topic-5.3.i) |
| `mpclaim -s -d` | يعرض الأقراص التي يديرها MPIO وسياساتها. | [5.3.i](05-storage-and-files.md#topic-5.3.i) |
| `Get-IscsiSession` / `Get-IscsiConnection` | يعرض الـ Sessions والاتصالات وحالتها. | [5.3.i](05-storage-and-files.md#topic-5.3.i) |

#### BitLocker (الوحدة BitLocker وmanage-bde)

| الأمر | الوظيفة | القسم |
|---|---|---|
| `Install-WindowsFeature BitLocker -IncludeAllSubFeature -IncludeManagementTools -Restart` | يثبت BitLocker على Windows Server (ميزة غير مثبتة افتراضياً). | [5.3.j](05-storage-and-files.md#topic-5.3.j) |
| `Enable-VMTPM -VMName BR-DC01` (بعد `Set-VMKeyProtector -NewLocalKeyProtector`) | يعطي جهاز الجيل الثاني vTPM. | [5.3.j](05-storage-and-files.md#topic-5.3.j) |
| `Get-Tpm` | يتحقق من وجود TPM وجاهزيته. | [5.3.j](05-storage-and-files.md#topic-5.3.j) |
| `Enable-BitLocker -MountPoint C: -EncryptionMethod XtsAes256 -UsedSpaceOnly -TpmProtector` | يشفر وحدة النظام بحامي TPM. | [5.3.j](05-storage-and-files.md#topic-5.3.j) |
| `Add-BitLockerKeyProtector -MountPoint C: -RecoveryPasswordProtector` | يضيف كلمة استرداد من 48 رقماً. | [5.3.j](05-storage-and-files.md#topic-5.3.j) |
| `Backup-BitLockerKeyProtector -MountPoint C: -KeyProtectorId <id>` | ينسخ الحامي احتياطياً إلى AD DS. | [5.3.j](05-storage-and-files.md#topic-5.3.j) |
| `Enable-BitLockerAutoUnlock -MountPoint E:` | يفك قفل وحدة البيانات تلقائياً. | [5.3.j](05-storage-and-files.md#topic-5.3.j) |
| `Suspend-BitLocker -MountPoint C: -RebootCount 1` / `Resume-BitLocker` | يعلّق الحماية قبل تحديث Firmware ثم يستأنفها. | [5.3.j](05-storage-and-files.md#topic-5.3.j) |
| `Get-BitLockerVolume` | يعرض حالة التشفير والحماية والحماة لكل وحدة. | [5.3.j](05-storage-and-files.md#topic-5.3.j) |
| `manage-bde -status` / `manage-bde -protectors -get E:` | المقابل في الـ CLI: الحالة والحماة ومعرّفاتهم. | [5.3.k](05-storage-and-files.md#topic-5.3.k) |
| `Unlock-BitLocker -MountPoint E: -RecoveryPassword <48-digit>` | يفك قفل وحدة بكلمة الاسترداد. | [5.3.k](05-storage-and-files.md#topic-5.3.k) |
| `Get-ADObject -SearchBase <DN الحاسوب> -Filter "objectClass -eq 'msFVE-RecoveryInformation'" -Properties msFVE-RecoveryPassword` | يقرأ كلمات الاسترداد المحفوظة في AD DS لحاسوب. | [5.3.k](05-storage-and-files.md#topic-5.3.k) |
| `Remove-BitLockerKeyProtector -MountPoint E: -KeyProtectorId <id>` | يزيل حامياً قديماً (مثلاً كلمة استرداد كُشفت) بعد إضافة بديل. | [5.3.k](05-storage-and-files.md#topic-5.3.k) |
| `Disable-BitLocker -MountPoint E:` | يفك تشفير الوحدة كاملة. | [5.3.k](05-storage-and-files.md#topic-5.3.k) |


### A2.6 الفصل 6: تأمين Windows Server وAD DS

الأقسام المرتبطة: [6.1.a](06-security.md#topic-6.1.a)، [6.1.b](06-security.md#topic-6.1.b)، [6.1.c](06-security.md#topic-6.1.c)، [6.1.d](06-security.md#topic-6.1.d)، [6.1.e](06-security.md#topic-6.1.e)، [6.1.f](06-security.md#topic-6.1.f)، [6.1.g](06-security.md#topic-6.1.g)، [6.1.h](06-security.md#topic-6.1.h)، [6.1.i](06-security.md#topic-6.1.i)، [6.2.a](06-security.md#topic-6.2.a)، [6.2.b](06-security.md#topic-6.2.b)، [6.2.c](06-security.md#topic-6.2.c)، [6.2.d](06-security.md#topic-6.2.d)، [6.2.e](06-security.md#topic-6.2.e)، [6.2.f](06-security.md#topic-6.2.f)، [6.2.g](06-security.md#topic-6.2.g)، [6.2.h](06-security.md#topic-6.2.h)، [6.2.i](06-security.md#topic-6.2.i)، [7.1.e](07-monitoring-troubleshooting.md#topic-7.1.e)

#### نظام التشغيل

| الأمر | الوظيفة | القسم |
|---|---|---|
| `Get-ProcessMitigation -System` / `Set-ProcessMitigation -System -Enable DEP,SEHOP` | يعرض حمايات الاستغلال على مستوى النظام ويفعلها. | [6.1.a](06-security.md#topic-6.1.a) |
| `Set-ProcessMitigation -Name LegacyApp.exe -Enable AuditChildProcess` | يضبط حماية لتطبيق واحد بوضع التدقيق أولاً. | [6.1.a](06-security.md#topic-6.1.a) |
| `Get-ProcessMitigation -RegistryConfigFilePath C:\EP\ep-approved.xml` | يصدّر الإعداد إلى ملف XML لتوزيعه بـ GPO أو Intune. | [6.1.a](06-security.md#topic-6.1.a) |
| `Set-OSConfigDesiredConfiguration -Scenario AppControl\WS2025\DefaultPolicy\Audit -Default` | يطبق Policy App Control الافتراضية من Microsoft في وضع Audit عبر OSConfig. | [6.1.b](06-security.md#topic-6.1.b) |
| `citool -lp` / `CiTool.exe --update-policy <file>.cip` | يسرد Policies App Control النشطة ويطبق Policy ثنائية. | [6.1.b](06-security.md#topic-6.1.b) |
| `New-CIPolicy` / `Merge-CIPolicy` / `Set-RuleOption -FilePath <xml> -Option 3 -Delete` / `ConvertFrom-CIPolicy` | ينشئ Policy ويدمجها ويحذف خيار Audit mode (3) لفرضها ويحولها إلى صيغة ثنائية. | [6.1.b](06-security.md#topic-6.1.b) |
| `Get-WinEvent -LogName 'Microsoft-Windows-CodeIntegrity/Operational'` | يقرأ أحداث App Control (3076 تدقيق، 3077 منع). | [6.1.b](06-security.md#topic-6.1.b) |
| `Set-VMFirmware -VMName FS02 -EnableSecureBoot On` ثم `Enable-VMTPM -VMName FS02` | يجهز جهاز الجيل الثاني لـ VBS وCredential Guard. | [6.1.c](06-security.md#topic-6.1.c) |
| `Get-CimInstance -Namespace root\Microsoft\Windows\DeviceGuard -ClassName Win32_DeviceGuard` | يتحقق من تشغيل VBS وCredential Guard (SecurityServicesRunning). | [6.1.c](06-security.md#topic-6.1.c) |
| `Get-Process LsaIso` | يؤكد وجود عملية LSA المعزولة. | [6.1.c](06-security.md#topic-6.1.c) |
| `Set-GPRegistryValue ... -Key 'HKLM\SOFTWARE\Policies\Microsoft\Windows\System' -ValueName EnableSmartScreen -Type DWord -Value 1` | يفعّل SmartScreen عبر GPO. | [6.1.d](06-security.md#topic-6.1.d) |
| `Get-Content .\file.exe -Stream Zone.Identifier` / `Unblock-File` | يعرض علامة Mark of the Web ويزيلها عن ملف موثوق. | [6.1.d](06-security.md#topic-6.1.d) |
| `Import-GPO -BackupGpoName '<baseline>' -Path <SCT GPOs> -TargetName SEC-Baseline-MemberServer -CreateIfNeeded` | يستورد خط أساس Microsoft من Security Compliance Toolkit إلى GPO. | [6.1.e](06-security.md#topic-6.1.e) |
| `secedit /export /cfg C:\Temp\effective.inf /areas USER_RIGHTS` | يصدّر الحقوق الفعالة للتحقق من تطبيق GPO. | [6.1.e](06-security.md#topic-6.1.e) |
| `auditpol /get /category:*` | يعرض Policy التدقيق الفعالة (Advanced Audit Policy). | [7.1.e](07-monitoring-troubleshooting.md#topic-7.1.e) |
| `Install-Module -Name Microsoft.OSConfig -Scope AllUsers -Repository PSGallery -Force` | يثبت وحدة OSConfig. | [6.1.f](06-security.md#topic-6.1.f) |
| `Set-OSConfigDesiredConfiguration -Scenario SecurityBaseline/WindowsServer/2025/MemberServer -Default` | يطبق خط الأساس الأمني لـ Member server. | [6.1.f](06-security.md#topic-6.1.f) |
| `Get-OSConfigDesiredConfiguration -Scenario SecurityBaseline/WindowsServer/2025/MemberServer` | يعرض الامتثال وسبب عدم الامتثال لكل إعداد. | [6.1.f](06-security.md#topic-6.1.f) |
| `Set-OSConfigDesiredConfiguration -Scenario <scenario> -Setting AuditDetailedFileShare -Value 3` | يخصص إعداداً واحداً في السيناريو. | [6.1.f](06-security.md#topic-6.1.f) |
| `Remove-OSConfigDesiredConfiguration -Scenario <scenario>` | الطريقة الصحيحة لإزالة السيناريو المطبق؛ تعديل الإعدادات يدوياً يعيدها التحكم بالانحراف. | [6.1.f](06-security.md#topic-6.1.f) |
| `Update-LapsADSchema` | يضيف خصائص Windows LAPS إلى الـ Schema. | [6.1.g](06-security.md#topic-6.1.g) |
| `Set-LapsADComputerSelfPermission -Identity <OU>` | يسمح للحواسيب بكتابة كلمات مرورها في AD DS. | [6.1.g](06-security.md#topic-6.1.g) |
| `Set-LapsADReadPasswordPermission -Identity <OU> -AllowedPrincipals 'CORP\GG-Tier1-Helpdesk'` | يمنح مجموعة حق قراءة كلمات المرور (و`Set-LapsADResetPasswordPermission` للتدوير). | [6.1.g](06-security.md#topic-6.1.g) |
| `Find-LapsADExtendedRights -Identity <OU>` | يكشف من يملك حق القراءة فعلاً. | [6.1.g](06-security.md#topic-6.1.g) |
| `Invoke-LapsPolicyProcessing` / `Get-LapsADPassword -Identity SRV01` / `Reset-LapsPassword` | يطبق الـ Policy فوراً، ويقرأ كلمة المرور الحالية، ويدورها من الجهاز. | [6.1.g](06-security.md#topic-6.1.g) |
| `Set-AzSecurityPricing -Name VirtualMachines -PricingTier Standard -SubPlan P2` | يفعّل Defender for Servers Plan 2 على الـ Subscription (و`az security pricing create`). | [6.1.h](06-security.md#topic-6.1.h) |
| `Get-MpComputerStatus` / `Get-Service Sense` | يتحقق من حالة Microsoft Defender Antivirus وخدمة MDE على الـ Server. | [6.1.h](06-security.md#topic-6.1.h) |
| `Set-NetFirewallProfile -PolicyStore <GPO> -Profile Domain,Private,Public -Enabled True -DefaultInboundAction Block -LogBlocked True` | يفعّل الـ Firewall ويحجب الوارد افتراضياً ويسجل المحجوب عبر GPO. | [6.1.i](06-security.md#topic-6.1.i) |
| `New-NetFirewallRule -DisplayName <name> -Direction Inbound -Protocol TCP -LocalPort 1433 -Authentication Required -RemoteMachine <SDDL> -Action Allow` | قاعدة تسمح فقط بالاتصال المصادَق بـ IPsec من مجموعة حواسيب. | [6.1.i](06-security.md#topic-6.1.i) |
| `New-NetIPsecRule -DisplayName <name> -InboundSecurity Request -OutboundSecurity Request -RemoteAddress 10.10.30.0/24` | ينشئ Connection security rule. | [6.1.i](06-security.md#topic-6.1.i) |
| `Get-NetIPsecMainModeSA` / `Get-NetIPsecQuickModeSA` | يتحقق من قيام IPsec Security Associations (Main mode وQuick mode) فعلاً. | [6.1.i](06-security.md#topic-6.1.i) |
| `Get-NetConnectionProfile` | يعرض تصنيف كل شبكة (DomainAuthenticated أو Private أو Public). | [6.1.i](06-security.md#topic-6.1.i) |
| `netsh advfirewall show allprofiles` | يعرض حالة الملفات الثلاثة وإعداداتها من الـ CLI. | [6.1.i](06-security.md#topic-6.1.i) |

#### AD DS

| الأمر | الوظيفة | القسم |
|---|---|---|
| `Get-ADDefaultDomainPasswordPolicy` | يعرض Policy كلمات المرور والقفل الافتراضية للـ Domain. | [6.2.a](06-security.md#topic-6.2.a) |
| `New-ADFineGrainedPasswordPolicy -Name PSO-Tier0-Admins -Precedence 10 -MinPasswordLength 16 -LockoutThreshold 5 ...` | ينشئ PSO. | [6.2.a](06-security.md#topic-6.2.a) |
| `Add-ADFineGrainedPasswordPolicySubject -Identity PSO-Tier0-Admins -Subjects GG-Tier0-Admins` | يطبق الـ PSO على مجموعة عامة أو مستخدم. | [6.2.a](06-security.md#topic-6.2.a) |
| `Get-ADUserResultantPasswordPolicy -Identity adm0-alice` | يبين الـ PSO الفائز لمستخدم. | [6.2.a](06-security.md#topic-6.2.a) |
| `Register-AzureADPasswordProtectionProxy -AccountUpn <admin>` / `Register-AzureADPasswordProtectionForest -AccountUpn <admin>` | يسجل الـ Proxy والـ Forest في Microsoft Entra Password Protection. | [6.2.b](06-security.md#topic-6.2.b) |
| `Test-AzureADPasswordProtectionProxyHealth -TestAll` / `Get-AzureADPasswordProtectionDCAgent` | يتحقق من صحة الـ Proxy ويسرد الـ DC agents ونبضاتها. | [6.2.b](06-security.md#topic-6.2.b) |
| `Get-AzureADPasswordProtectionSummaryReport -Domain corp.example.com` | ملخص قبول ورفض كلمات المرور في وضع Audit أو Enforce. | [6.2.b](06-security.md#topic-6.2.b) |
| `Add-ADGroupMember -Identity 'Protected Users' -Members <user>` | يضيف حساباً إلى Protected Users (بعد التأكد من عدم حاجته إلى NTLM أو التفويض). | [6.2.c](06-security.md#topic-6.2.c) |
| `wevtutil sl Microsoft-Windows-Authentication/ProtectedUserFailures-DomainController /e:true` | يفعّل سجل إخفاقات Protected Users على الـ DC. | [6.2.c](06-security.md#topic-6.2.c) |
| `Get-WinEvent -FilterHashtable @{LogName='Directory Service'; Id=2889}` | يكشف الـ Clients التي تستخدم LDAP غير موقع قبل فرض التوقيع. | [6.2.d](06-security.md#topic-6.2.d) |
| `New-ItemProperty -Path HKLM:\SYSTEM\CurrentControlSet\Control\Lsa -Name RunAsPPL -Value 1 -PropertyType DWord` | يفعّل LSA protection. | [6.2.d](06-security.md#topic-6.2.d) |
| `New-ADAuthenticationPolicy` / `New-ADAuthenticationPolicySilo` / `Grant-ADAuthenticationPolicySiloAccess` | ينشئ Policy مصادقة وSilo ويمنح الحسابات حق الانضمام. | [6.2.e](06-security.md#topic-6.2.e) |
| `Set-ADUser -Identity adm0-alice -AuthenticationPolicySilo Tier0-Silo` ثم `Set-ADAuthenticationPolicySilo -Identity Tier0-Silo -Enforce $true` | يضع الحساب في الـ Silo ثم يفرضه بعد التدقيق. | [6.2.e](06-security.md#topic-6.2.e) |
| `Enable-ADOptionalFeature 'Privileged Access Management Feature' -Scope ForestOrConfigurationSet -Target corp.example.com` | يفعّل PAM (لا رجعة فيه). | [6.2.e](06-security.md#topic-6.2.e) |
| `Add-ADGroupMember -Identity 'Domain Admins' -Members adm0-bob -MemberTimeToLive (New-TimeSpan -Hours 2)` | عضوية مؤقتة تنتهي تلقائياً (تتطلب PAM). | [6.2.e](06-security.md#topic-6.2.e) |
| `Set-ADAccountControl -Identity <user> -AccountNotDelegated $true` | يفعّل «Account is sensitive and cannot be delegated». | [6.2.f](06-security.md#topic-6.2.f) |
| `Set-ADUser -Identity <user> -SmartcardLogonRequired $true -KerberosEncryptionType AES128,AES256` | يفرض البطاقة الذكية وAES فقط. | [6.2.f](06-security.md#topic-6.2.f) |
| `Get-ADUser -Filter 'DoesNotRequirePreAuth -eq $true'` | يجد الحسابات المعرضة لـ AS-REP roasting. | [6.2.f](06-security.md#topic-6.2.f) |
| `Search-ADAccount -PasswordNeverExpires -UsersOnly` | يجد الحسابات التي لا تنتهي كلمات مرورها. | [6.2.f](06-security.md#topic-6.2.f) |
| `Get-ADGroupMember -Identity 'Domain Admins' -Recursive` | يعرض العضوية الفعلية للمجموعات الإدارية مع التعشيش. | [6.2.g](06-security.md#topic-6.2.g) |
| `Get-ADUser -Filter 'adminCount -eq 1'` | يسرد الحسابات التي تحميها AdminSDHolder حالياً أو سابقاً. | [6.2.g](06-security.md#topic-6.2.g) |
| `(Get-Acl "AD:<OU DN>").Access` | يعرض الأذونات المفوضة على OU. | [6.2.h](06-security.md#topic-6.2.h) |
| `dsacls '<OU DN>'` | يعرض أذونات الكائن من الـ CLI ويعدلها. | [6.2.h](06-security.md#topic-6.2.h) |
| `setspn -Q <spn>` / `setspn -X` / `setspn -S <spn> <account>` | يبحث عن SPN، ويكشف التكرار، ويضيف SPN بعد التحقق من عدم تكراره. | [6.2.i](06-security.md#topic-6.2.i) |
| `Get-WinEvent -LogName 'Microsoft-Windows-NTLM/Operational'` | يقرأ أحداث تدقيق NTLM قبل تقييده. | [6.2.i](06-security.md#topic-6.2.i) |


### A2.7 الفصل 7: المراقبة واستكشاف الأعطال

الأقسام المرتبطة: [7.1.a](07-monitoring-troubleshooting.md#topic-7.1.a)، [7.1.b](07-monitoring-troubleshooting.md#topic-7.1.b)، [7.1.d](07-monitoring-troubleshooting.md#topic-7.1.d)، [7.1.e](07-monitoring-troubleshooting.md#topic-7.1.e)، [7.1.f](07-monitoring-troubleshooting.md#topic-7.1.f)، [7.1.g](07-monitoring-troubleshooting.md#topic-7.1.g)، [7.1.h](07-monitoring-troubleshooting.md#topic-7.1.h)، [7.2.a](07-monitoring-troubleshooting.md#topic-7.2.a)، [7.2.b](07-monitoring-troubleshooting.md#topic-7.2.b)، [7.2.c](07-monitoring-troubleshooting.md#topic-7.2.c)، [7.2.d](07-monitoring-troubleshooting.md#topic-7.2.d)، [7.2.e](07-monitoring-troubleshooting.md#topic-7.2.e)، [7.2.f](07-monitoring-troubleshooting.md#topic-7.2.f)، [7.2.g](07-monitoring-troubleshooting.md#topic-7.2.g)، [7.2.h](07-monitoring-troubleshooting.md#topic-7.2.h)، [7.3.a](07-monitoring-troubleshooting.md#topic-7.3.a)، [7.3.b](07-monitoring-troubleshooting.md#topic-7.3.b)، [7.3.c](07-monitoring-troubleshooting.md#topic-7.3.c)، [7.3.d](07-monitoring-troubleshooting.md#topic-7.3.d)، [7.3.e](07-monitoring-troubleshooting.md#topic-7.3.e)، [7.3.f](07-monitoring-troubleshooting.md#topic-7.3.f)، [7.3.g](07-monitoring-troubleshooting.md#topic-7.3.g)

#### المراقبة المحلية

| الأمر | الوظيفة | القسم |
|---|---|---|
| `perfmon` / `perfmon /res` | يفتح Performance Monitor أو Resource Monitor. | [7.1.a](07-monitoring-troubleshooting.md#topic-7.1.a) |
| `Get-Counter -ComputerName FS01 -Counter '\Processor(_Total)\% Processor Time' -SampleInterval 5 -MaxSamples 10` | يقرأ عدادات الأداء محلياً أو عن بعد. | [7.1.a](07-monitoring-troubleshooting.md#topic-7.1.a) |
| `Get-Counter ... \| Export-Counter -Path C:\PerfLogs\FS01-baseline.blg -FileFormat BLG` | يحفظ العينات في ملف BLG. | [7.1.a](07-monitoring-troubleshooting.md#topic-7.1.a) |
| `relog <file>.blg -f CSV -o <file>.csv` | يحول سجل الأداء إلى CSV أو يقتطع منه. | [7.1.a](07-monitoring-troubleshooting.md#topic-7.1.a) |
| `typeperf "\Memory\Available MBytes" -si 5` | يعرض عداداً في الـ CLI دورياً. | [7.1.a](07-monitoring-troubleshooting.md#topic-7.1.a) |
| `logman create counter FS01-Baseline -s FS01 -c <counters> -si 00:00:15 -f bincirc -max 512 -o <path>` | ينشئ Data Collector Set للعدادات بسجل دائري. | [7.1.b](07-monitoring-troubleshooting.md#topic-7.1.b) |
| `logman start FS01-Baseline -s FS01` / `logman query -s FS01` | يبدأ الـ DCS ويسرد المجموعات وحالتها. | [7.1.b](07-monitoring-troubleshooting.md#topic-7.1.b) |
| `logman export <name> -xml <file>` / `logman import <name> -xml <file> -s <server>` | ينقل تعريف DCS بين Servers. | [7.1.b](07-monitoring-troubleshooting.md#topic-7.1.b) |
| `Install-WindowsFeature System-Insights -IncludeManagementTools` | يثبت System Insights. | [7.1.d](07-monitoring-troubleshooting.md#topic-7.1.d) |
| `Get-InsightsCapability` / `Invoke-InsightsCapability -Name 'Volume consumption forecasting'` / `Get-InsightsCapabilityResult` | يسرد القدرات ويشغل التنبؤ ويقرأ نتيجته. | [7.1.d](07-monitoring-troubleshooting.md#topic-7.1.d) |
| `Set-InsightsCapabilityAction -Name <capability> -Type Warning -Action <script> -ActionCredential (Get-Credential)` | يربط إجراء تصحيحياً بنتيجة Warning أو Critical. | [7.1.d](07-monitoring-troubleshooting.md#topic-7.1.d) |
| `Set-InsightsCapabilitySchedule -Name <capability> -Daily -At 2:00AM` | يغير جدول التنبؤ. | [7.1.d](07-monitoring-troubleshooting.md#topic-7.1.d) |
| `wevtutil gl Security` / `wevtutil sl Security /ms:1073741824 /rt:true /ab:true` | يعرض إعدادات سجل ويضبط حجمه وسلوك الأرشفة عند الامتلاء. | [7.1.e](07-monitoring-troubleshooting.md#topic-7.1.e) |
| `Get-WinEvent -ComputerName DC01 -FilterHashtable @{LogName='System'; Level=1,2; StartTime=(Get-Date).AddDays(-1)}` | يبحث في الأحداث الحرجة والأخطاء بكفاءة. | [7.1.e](07-monitoring-troubleshooting.md#topic-7.1.e) |
| `winrm quickconfig` / `wecutil qc` | يجهز المصدر والجامع لـ Windows Event Forwarding. | [7.1.e](07-monitoring-troubleshooting.md#topic-7.1.e) |

#### Azure Monitor

| الأمر | الوظيفة | القسم |
|---|---|---|
| `az monitor data-collection rule create --resource-group <rg> --name dcr-dc-extra --location <region> --rule-file dcr-dc-extra.json` | ينشئ DCR من ملف JSON. | [7.1.f](07-monitoring-troubleshooting.md#topic-7.1.f) |
| `az monitor data-collection rule association create --name <name> --rule-id <dcr-id> --resource <machine-id>` | يربط الـ DCR بجهاز Azure أو Arc. | [7.1.f](07-monitoring-troubleshooting.md#topic-7.1.f) |
| `az monitor action-group create --resource-group <rg> --name ag-ops-email --short-name opsmail --action email ops-team ops@corp.example.com` | ينشئ Action group للبريد. | [7.1.g](07-monitoring-troubleshooting.md#topic-7.1.g) |
| `az monitor metrics alert create --resource-group <rg> --name "VM-APP01 CPU > 85" --scopes <vm-id> --condition "avg Percentage CPU > 85" --window-size 15m --evaluation-frequency 5m --severity 2 --action <ag-id>` | ينشئ Metric alert. | [7.1.g](07-monitoring-troubleshooting.md#topic-7.1.g) |
| `az monitor data-collection rule association list --resource <vm-id> -o table` | يتحقق من ربط DCR الخاصة بـ VM Insights بالجهاز. | [7.1.h](07-monitoring-troubleshooting.md#topic-7.1.h) |

#### استكشاف أعطال Windows Server

| الأمر | الوظيفة | القسم |
|---|---|---|
| `Test-NetConnection FS01.corp.example.com -Port 445 -InformationLevel Detailed` | يختبر DNS والمسار وفتح Port TCP في أمر واحد. | [7.2.a](07-monitoring-troubleshooting.md#topic-7.2.a) |
| `Get-NetTCPConnection -State Listen -LocalPort 445` | يتحقق من أن الخدمة تستمع على الـ Port. | [7.2.a](07-monitoring-troubleshooting.md#topic-7.2.a) |
| `tracert` / `pathping` / `Get-NetRoute` / `Get-NetNeighbor` | يتتبع المسار ونسب الفقد ويعرض جدول المسارات وجدول ARP. | [7.2.a](07-monitoring-troubleshooting.md#topic-7.2.a) |
| `netsh trace start capture=yes tracefile=C:\Temp\net.etl` / `netsh trace stop` | يلتقط الـ Packets دون تثبيت أدوات إضافية. | [7.2.a](07-monitoring-troubleshooting.md#topic-7.2.a) |
| `Resolve-DnsName FS01.corp.example.com -Type A -Server 10.10.0.10 -DnsOnly` | يستعلم Server DNS محدداً بـ DNS فقط دون LLMNR وNetBIOS. | [7.2.b](07-monitoring-troubleshooting.md#topic-7.2.b) |
| `Get-DnsClientServerAddress` / `Get-DnsClientCache` / `Clear-DnsClientCache` | يعرض DNS Servers المضبوطة وذاكرة الـ Client ويمسحها. | [7.2.b](07-monitoring-troubleshooting.md#topic-7.2.b) |
| `Clear-DnsServerCache` | يمسح ذاكرة DNS Server بعد تصحيح سجل. | [7.2.b](07-monitoring-troubleshooting.md#topic-7.2.b) |
| `nslookup -type=SRV _ldap._tcp.dc._msdcs.corp.example.com` | الأداة التقليدية لاستعلام DNS. | [7.2.b](07-monitoring-troubleshooting.md#topic-7.2.b) |
| `DISM /Online /Cleanup-Image /RestoreHealth /Source:WIM:E:\sources\install.wim:2 /LimitAccess` | يصلح مخزن المكونات من مصدر محلي. | [7.2.c](07-monitoring-troubleshooting.md#topic-7.2.c) |
| `sfc /scannow` | يصلح ملفات النظام المحمية بعد DISM. | [7.2.c](07-monitoring-troubleshooting.md#topic-7.2.c) |
| `Get-WinEvent -FilterHashtable @{LogName='Microsoft-Windows-WindowsUpdateClient/Operational'; Level=2}` | يقرأ أخطاء Windows Update. | [7.2.c](07-monitoring-troubleshooting.md#topic-7.2.c) |
| `netsh winhttp show proxy` | يعرض Proxy النظام الذي تستخدمه خدمات مثل Windows Update. | [7.2.c](07-monitoring-troubleshooting.md#topic-7.2.c) |
| `w32tm /query /status` / `w32tm /query /source` / `w32tm /query /configuration` | يعرض حالة المزامنة ومصدر الوقت والإعداد. | [7.2.d](07-monitoring-troubleshooting.md#topic-7.2.d) |
| `w32tm /config /manualpeerlist:"ntp1.example.net,0x8 ntp2.example.net,0x8" /syncfromflags:manual /reliable:yes /update` | يجعل محاكي PDC في Forest root يتزامن مع مصدر خارجي. | [7.2.d](07-monitoring-troubleshooting.md#topic-7.2.d) |
| `w32tm /config /syncfromflags:domhier /update` ثم `w32tm /resync /rediscover` | يعيد الجهاز إلى هرم الـ Domain ويجبر المزامنة. | [7.2.d](07-monitoring-troubleshooting.md#topic-7.2.d) |
| `w32tm /stripchart /computer:DC01.corp.example.com /samples:3 /dataonly` / `w32tm /monitor /domain:corp.example.com` | يقيس فرق الوقت مع DC أو مع كل DCs الـ Domain. | [7.2.d](07-monitoring-troubleshooting.md#topic-7.2.d) |
| `logman create counter APP01-Leak -s APP01 -si 00:01:00 -c "\Process(*)\Private Bytes" ... -rf 72:00:00` | تسجيل طويل لكشف تسرب الذاكرة. | [7.2.e](07-monitoring-troubleshooting.md#topic-7.2.e) |
| `Import-Counter <file>.blg -Counter <path>` | يقرأ ملف سجل أداء في PowerShell لتحليله. | [7.2.e](07-monitoring-troubleshooting.md#topic-7.2.e) |
| `Get-Content C:\ProgramData\GuestConfig\ext_mgr_logs\gc_ext.log -Tail 30` | يقرأ سجل مدير الامتدادات على جهاز Arc. | [7.2.f](07-monitoring-troubleshooting.md#topic-7.2.f) |
| `Get-AzVMExtension -ResourceGroupName <rg> -VMName <vm>` / `Restart-Service WindowsAzureGuestAgent` | يعرض امتدادات VM في Azure ويعيد تشغيل وكيلها. | [7.2.f](07-monitoring-troubleshooting.md#topic-7.2.f) |
| `Get-AzVMDiskEncryptionStatus -ResourceGroupName <rg> -VMName <vm>` | يعرض حالة Azure Disk Encryption للجهاز. | [7.2.g](07-monitoring-troubleshooting.md#topic-7.2.g) |
| `az disk-encryption-set show -g <rg> -n des-prod` / `az keyvault key show --id <key-url>` | يتحقق من Disk Encryption Set وحالة مفتاحه في Key Vault. | [7.2.g](07-monitoring-troubleshooting.md#topic-7.2.g) |
| `Remove-BitLockerKeyProtector -MountPoint C: -KeyProtectorId <tpm-id>` ثم `Add-BitLockerKeyProtector -MountPoint C: -TpmProtector` | يعيد ربط BitLocker بقياسات TPM الحالية بعد تغيير مشروع أدى إلى وضع الاسترداد. | [7.2.g](07-monitoring-troubleshooting.md#topic-7.2.g) |
| `Get-StorageHealthReport` / `Get-VirtualDisk` / `Get-PhysicalDisk` | يفحص صحة التخزين والأقراص الافتراضية والفعلية. | [7.2.h](07-monitoring-troubleshooting.md#topic-7.2.h) |
| `Repair-Volume -DriveLetter E -Scan` | يفحص الوحدة على الإنترنت (و`-SpotFix` للإصلاح السريع). | [7.2.h](07-monitoring-troubleshooting.md#topic-7.2.h) |
| `Set-Disk -Number 3 -IsOffline $false` / `Set-Disk -Number 3 -IsReadOnly $false` | يعيد قرصاً SAN إلى Online ويرفع القراءة فقط. | [7.2.h](07-monitoring-troubleshooting.md#topic-7.2.h) |

#### استكشاف أعطال AD DS واستعادتها

| الأمر | الوظيفة | القسم |
|---|---|---|
| `Enable-ADOptionalFeature -Identity 'Recycle Bin Feature' -Scope ForestOrConfigurationSet -Target corp.example.com` | يفعّل سلة محذوفات AD (لا رجعة فيه). | [7.3.a](07-monitoring-troubleshooting.md#topic-7.3.a) |
| `Get-ADObject -Filter 'isDeleted -eq $true -and Name -like "*Finance*"' -IncludeDeletedObjects -Properties lastKnownParent` | يبحث عن الكائنات المحذوفة ومكانها الأصلي. | [7.3.a](07-monitoring-troubleshooting.md#topic-7.3.a) |
| `Get-ADObject ... -IncludeDeletedObjects` ثم `Restore-ADObject` | يستعيد الكائن بكل خصائصه (الـ Container الأب أولاً). | [7.3.a](07-monitoring-troubleshooting.md#topic-7.3.a) |
| `wbadmin start systemstatebackup -backupTarget:E:` | ينشئ نسخة System State احتياطية. | [7.3.b](07-monitoring-troubleshooting.md#topic-7.3.b) |
| `wbadmin get versions -backupTarget:E:` | يسرد النسخ المتاحة ومعرّفاتها الزمنية. | [7.3.b](07-monitoring-troubleshooting.md#topic-7.3.b) |
| `bcdedit /set safeboot dsrepair` / `bcdedit /deletevalue safeboot` | يقلع الـ DC في DSRM ثم يعيده إلى الإقلاع العادي. | [7.3.b](07-monitoring-troubleshooting.md#topic-7.3.b) |
| `wbadmin start systemstaterecovery -version:<id> -backupTarget:E: -quiet` | استعادة System State (غير مرجعية) في DSRM. | [7.3.b](07-monitoring-troubleshooting.md#topic-7.3.b) |
| `ntdsutil "activate instance ntds" "authoritative restore" "restore subtree <DN>" q q` | يعلّم شجرة كائنات مستعادة كمرجعية لتنتشر. | [7.3.b](07-monitoring-troubleshooting.md#topic-7.3.b) |
| `ldifde -i -k -f <links>.ldf` | يستورد ملف الـ Links (عضوية المجموعات) الذي ينتجه ntdsutil بعد الاستعادة المرجعية. | [7.3.b](07-monitoring-troubleshooting.md#topic-7.3.b) |
| `dfsrdiag replicationstate /member:DC02` / `dfsrdiag pollad` | يعرض حالة نسخ DFSR ويجبر قراءة الإعداد من AD DS. | [7.3.c](07-monitoring-troubleshooting.md#topic-7.3.c) |
| `Set-ADObject '<SYSVOL Subscription DN>' -Replace @{'msDFSR-Enabled'=$false}` | الخطوة الأولى في المزامنة غير المرجعية لـ SYSVOL (ثم `$true` بعد `dfsrdiag pollad`). | [7.3.c](07-monitoring-troubleshooting.md#topic-7.3.c) |
| `dfsrmig /getglobalstate` | يتحقق من اكتمال ترحيل SYSVOL من FRS إلى DFSR (الحالة Eliminated). | [7.3.c](07-monitoring-troubleshooting.md#topic-7.3.c) |
| `repadmin /showrepl DC03` / `dcdiag /test:dns /s:DC03 /v` | يحددان الشريك الفاشل ورمز الخطأ وسلامة سجلات DNS للـ DC. | [7.3.d](07-monitoring-troubleshooting.md#topic-7.3.d) |
| `Restart-Service Netlogon` | يعيد تسجيل سجلات SRV وCNAME للـ DC في DNS. | [7.3.d](07-monitoring-troubleshooting.md#topic-7.3.d) |
| `dcdiag /e /q` | يختبر كل DCs الـ Enterprise ويعرض الأخطاء فقط. | [7.3.e](07-monitoring-troubleshooting.md#topic-7.3.e) |
| `ntdsutil "metadata cleanup" "remove selected server <DN>" q q` | يزيل بقايا DC فُقد نهائياً. | [7.3.e](07-monitoring-troubleshooting.md#topic-7.3.e) |
| `nltest /dclist:corp.example.com` | يسرد الـ DCs المعروفة في الـ Domain. | [7.3.e](07-monitoring-troubleshooting.md#topic-7.3.e) |
| `klist` / `klist purge` / `klist get HTTP/intranet.corp.example.com` | يعرض التذاكر ويحذفها ويطلب تذكرة لخدمة محددة للاختبار. | [7.3.f](07-monitoring-troubleshooting.md#topic-7.3.f) |
| `setspn -X -F` / `setspn -D <spn> <account>` | يكشف تكرار SPN في الـ Forest ويحذف التسجيل الخاطئ. | [7.3.f](07-monitoring-troubleshooting.md#topic-7.3.f) |
| `Get-WinEvent -FilterHashtable @{LogName='Security'; Id=4769,4771}` | يقرأ أحداث طلب تذاكر الخدمة وفشل المصادقة المسبقة على الـ DC. | [7.3.f](07-monitoring-troubleshooting.md#topic-7.3.f) |
| `Test-ComputerSecureChannel -Verbose` / `Test-ComputerSecureChannel -Repair -Server DC01.corp.example.com -Credential (Get-Credential)` | يفحص القناة الآمنة ويصلحها دون إعادة الانضمام. | [7.3.g](07-monitoring-troubleshooting.md#topic-7.3.g) |
| `nltest /sc_verify:corp.example.com` / `nltest /sc_reset:corp.example.com` | يتحقق من القناة الآمنة ويعيد تعيينها مع DC. | [7.3.g](07-monitoring-troubleshooting.md#topic-7.3.g) |
| `nltest /dsgetdc:corp.example.com /force` | يكتشف DC للـ Domain متجاوزاً الـ Cache. | [7.3.g](07-monitoring-troubleshooting.md#topic-7.3.g) |
| `Reset-ComputerMachinePassword -Server DC01 -Credential (Get-Credential)` | يعيد تعيين كلمة مرور حساب الحاسوب من داخله. | [7.3.g](07-monitoring-troubleshooting.md#topic-7.3.g) |
| `netdom resetpwd /server:DC01 /userd:CORP\admin /passwordd:*` | البديل التقليدي لإعادة تعيين كلمة مرور الحاسوب (`*` يطلب كلمة المرور تفاعلياً). | [7.3.g](07-monitoring-troubleshooting.md#topic-7.3.g) |


### A2.8 بطاقة مراجعة: أوامر يكثر الخلط بينها

| الأمران | الفرق |
|---|---|
| `Move-ADDirectoryServerOperationMasterRole` بلا `-Force` ومعه | بلا `-Force` نقل بالتعاون مع المالك الحالي (Transfer)، ومعه انتزاع (Seize) عند فقدان المالك نهائياً. |
| `repadmin /syncall` و`repadmin /replicate` | الأول يزامن الـ DC مع كل شركائه (مع `/AdeP`: كل الأقسام، دفعاً إلى الشركاء، وعبر المواقع)، والثاني يفرض نسخ قسم واحد من شريك مصدر محدد إلى DC هدف. |
| `gpupdate /force` و`Invoke-GPUpdate` | الأول محلي على الجهاز، والثاني يجدول التحديث على أجهزة بعيدة من محطة الإدارة. |
| `gpresult /r` و`Get-GPResultantSetOfPolicy` | الأول ملخص نصي محلي، والثاني تقرير HTML أو XML لجهاز ومستخدم محددين. |
| `Enter-PSSession -ComputerName` و`-VMName` و`-HostName` | WinRM عبر الشبكة، وPowerShell Direct عبر VMBus من الـ Host، وSSH في PowerShell 7. |
| `Checkpoint-VM` و`Export-VM` | الأول ينشئ نقطة استعادة تعتمد على القرص الأصلي، والثاني ينسخ الجهاز كاملاً إلى مجلد مستقل. |
| `Set-DnsServerForwarder` و`Add-DnsServerConditionalForwarderZone` | الأول لكل الأسماء التي لا يحلها الـ Server، والثاني لنطاق محدد فقط ويُفضل على الأول عند تطابقه. |
| `Add-DhcpServerv4ExclusionRange` و`Add-DhcpServerv4Reservation` | الأول يمنع توزيع عناوين نهائياً، والثاني يربط عنواناً بجهاز معين عبر DHCP. |
| `Set-SmbShare -EncryptData` و`Set-SmbServerConfiguration -EncryptData` | الأول لمشاركة واحدة، والثاني لكل مشاركات الـ Server. |
| `Suspend-BitLocker` و`Disable-BitLocker` | الأول يعلّق الحماية مؤقتاً دون فك التشفير، والثاني يفك تشفير الوحدة كاملة. |
| `Test-ComputerSecureChannel -Repair` و`Reset-ComputerMachinePassword` و`netdom resetpwd` | ثلاث طرق لإصلاح ثقة حساب الحاسوب دون إعادة الانضمام؛ الأول يفحص ويصلح معاً. |
| `klist purge` و`klist purge -li 0x3e7` | الأول يحذف تذاكر المستخدم الحالي، والثاني تذاكر Session الحاسوب (SYSTEM) التي تستخدمها الخدمات. |
| `w32tm /config /syncfromflags:domhier` و`/syncfromflags:manual` | الأول للأعضاء والـ DCs العادية (هرم الـ Domain)، والثاني لمحاكي PDC في Forest root مع مصدر خارجي. |
| `New-AzConnectedMachineExtension` و`azcmagent config set extensions.allowlist` | الأول ينشر الامتداد من Azure، والثاني إعداد محلي على الجهاز يقرر هل يُسمح بتثبيته أصلاً. |

### A2.9 كيف تحفظ هذه الأوامر دون أن تحفظها

- **تعلّم الأفعال والأسماء:** PowerShell يتبع نمط «فعل-اسم». إذا عرفت الأسماء (ADUser وDnsServerZone وDhcpServerv4Scope وVMSwitch وSmbShare وBitLockerVolume) فإن `Get-` و`New-` و`Set-` و`Remove-` تكمل الباقي، و`Get-Command -Noun *Dhcp*` يسرد كل ما يتعلق بالموضوع.
- **ابدأ دائماً بـ Get:** قبل أي `Set-` أو `Remove-` شغّل `Get-` المقابل واقرأ الحالة، ثم استخدم `-WhatIf` حيث يدعمه الأمر. هذه عادة تشغيلية، وهي أيضاً ما يبحث عنه سؤال «ما الخطوة الأولى؟».
- **اربط كل أداة بالسؤال الذي تجيب عنه:** repadmin «هل النسخ يعمل؟»، وdcdiag «هل الـ DC سليم؟»، وnltest «أي DC وأي قناة آمنة؟»، وklist «أي تذكرة؟»، وw32tm «أي وقت ومن أين؟»، وgpresult «أي GPO طُبق ولماذا رُفض غيره؟».
- **نفّذ الـ Labs:** كل أمر هنا مستخدم في مثال عملي أو Lab في المستودع (انظر خطة الـ Labs في [الملحق A3](A3-exam-guide.md)). تنفيذ الأمر مرة واحدة وقراءة مخرجاته يرسخه أكثر من قراءته عشر مرات.
