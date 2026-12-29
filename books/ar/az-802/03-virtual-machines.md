## الفصل 3 — إدارة الأجهزة الافتراضية (Manage VMs)

يغطي هذا الفصل المجال الرسمي 3.0 بوزن يقارب 12.5% من الامتحان، وهو Domain ذو وجهين. الوجه الأول محلي بالكامل: منصة **Hyper-V** على Windows Server 2025 (و2022 حيث يلزم)، من طريقة الاتصال بالـ VM وإدارته عن بعد، مروراً بالذاكرة وخدمات التكامل وتمرير الأجهزة وتقسيم معالجات الرسوم، ونقاط الاستعادة والأقراص الافتراضية، وانتهاءً بالشبكة الافتراضية (المحول والمحول المضمّن بالفريق والـ Ports) والإتاحة العالية بالـ Cluster والتكرار إلى موقع ثانٍ بـ Hyper-V Replica. والوجه الثاني سحابي: تشغيل Windows Server على **أجهزة Azure الافتراضية (Azure Virtual Machines)**، أي التخزين بالأقراص المُدارة، والسعة بتغيير الحجم ومجموعات التوسع، والتوافر بمجموعات الإتاحة والمناطق، والوصول الإداري الآمن بـ JIT وAzure Bastion، وإعدادات الشبكة.

نعتمد في الأمثلة بيئة واحدة متكررة: Domain `corp.example.com`، وHyper-V Host باسمي `HV01` و`HV02` على الشبكة الإدارية `10.0.100.0/24`، وشبكة ترحيل حي `10.0.120.0/24`، وشبكة تخزين `10.0.130.0/24`. وفي Azure Resource Group `rg-corp-prod` في منطقة واحدة، وشبكة افتراضية `vnet-corp` بالمدى `10.20.0.0/16`. كل العناوين خاصة (RFC 1918)، وكل كلمة سر في الأمثلة تُطلب تفاعلياً بـ `Get-Credential` أو `Read-Host -AsSecureString`. اقرأ أقسام 3.1 بالترتيب لأن كل قسم يبني على ما قبله، ثم انتقل إلى 3.2 الذي يعيد استخدام المفاهيم نفسها (الحجم، القرص، بطاقة الشبكة) بلغة Azure.

<a id="topic-3.1.a"></a>
### 3.1.a — تفعيل وضع الجلسة المحسّنة (Enable Enhanced Session Mode)

#### الشرح

هذا الموضوع جزء من الهدف 3.1 «إدارة Hyper-V والـ VMs الضيفة (Manage Hyper-V and guest VM)»، وأول ما يحتاجه المسؤول بعد إنشاء VM هو أن **يتصل بشاشته**. الأداة التي تفعل ذلك هي **Virtual Machine Connection** (الملف `vmconnect.exe`)، وهي تفتح من Hyper-V Manager أو Windows Admin Center أو بالأمر مباشرة. ولها نمطان:

- **الـ Basic session:** صورة الشاشة ولوحة المفاتيح والفأرة فقط، تُنقل عبر ناقل الـ VM **VMBus** بين الـ Host والضيف. تعمل في كل الأحوال، حتى أثناء الإقلاع وشاشة BIOS/UEFI وتثبيت النظام، لكنها لا تدعم الحافظة الكاملة ولا الأقراص المحلية ولا تغيير الدقة بسهولة.
- **الـ Enhanced session:** تستخدم بروتوكول سطح المكتب البعيد **RDP** لكن فوق VMBus لا فوق الشبكة. لذلك تعمل **حتى لو لم يكن للضيف أي بطاقة شبكة أو عنوان IP**، ولا تحتاج فتح الـ Port 3389 في الـ Firewall. وتضيف ما يضيفه RDP عادة: **الحافظة (Clipboard)** للنص والملفات، و**إعادة توجيه الأقراص المحلية (Local drives)**، والطابعات، والصوت، والبطاقات الذكية، وبعض أجهزة USB، واختيار **دقة الشاشة** وتعدد الشاشات عند الاتصال.

**المستويان اللذان يتحكمان بالميزة:**

1. **Policy الـ Host (Server policy):** في Hyper-V Manager من **Hyper-V Settings ← Server ← Enhanced Session Mode Policy** وخانة **Allow enhanced session mode**. هي **معطلة افتراضياً على Windows Server** ومفعلة افتراضياً على إصدارات Windows للـ Client. وبـ PowerShell: `Set-VMHost -EnableEnhancedSessionMode $true`. إذا كانت معطلة لا يرى أحد خيار الـ Session المحسّنة مهما فعل داخل الضيف.
2. **تفضيل المستخدم (User preference):** في **Hyper-V Settings ← User ← Enhanced Session Mode** وخانة **Use enhanced session mode**. وهي تفضيل لكل مستخدم على الجهاز الذي يشغّل VMConnect. ويمكن التبديل أثناء الاتصال من قائمة **View ← Enhanced session** في نافذة VMConnect.

**المتطلبات كما يذكرها توثيق Microsoft الحالي:** الجهاز الذي يشغّل VMConnect بنظام **Windows 10 أو Windows Server 2016 فما بعد**، والضيف بنظام **Windows 10 أو Windows Server 2016 فما بعد** (كانت الميزة قد ظهرت أول مرة مع Windows 8.1 وWindows Server 2012 R2، لكن التوثيق الحالي يذكر 2016/Windows 10 حداً أدنى)، مع **خدمة Remote Desktop Services** (`TermService`) مفعّلة وتعمل داخل الضيف، ومستخدم مسموح له بتسجيل الدخول عبر سطح المكتب البعيد (عضو في Administrators أو Remote Desktop Users). ولأن الاتصال لا يمر بالشبكة فلا علاقة له بقواعد الـ Firewall الشبكية، لكن تعطيل خدمة RDS نفسها يُسقط الميزة. وفي ضيوف Linux الميزة غير متاحة تلقائياً، ويمكن تفعيلها في بعض التوزيعات بتشغيل Server **xrdp** مهيأ للعمل فوق مقابس Hyper-V، ثم ضبط نوع النقل على الـ Host بـ `Set-VM -EnhancedSessionTransportType HvSocket`؛ والتفاصيل تختلف حسب التوزيعة وإصدارها.

**متى تستخدمها؟** عند الحاجة لنسخ ملف أو نص إلى ضيف معزول، أو تثبيت برنامج من قرص المسؤول المحلي، أو العمل على شاشة بدقة مريحة. **ومتى لا تستخدمها؟** أثناء الإقلاع وتثبيت النظام وقبل تسجيل الدخول الأول، وعند تعطل خدمة RDS في الضيف، وعندما تمنع Policy الأمان نقل الحافظة والملفات بين الـ Host والضيف؛ عندها تلجأ إلى الـ Session الأساسية. ومن منظور الأمان، الـ Session المحسّنة قناة نقل بيانات بين الـ Host والضيف، فمن يملك صلاحية Hyper-V على الـ Host يستطيع نقل الملفات إلى أي ضيف يملك بيانات دخوله، ولهذا يجب أن تكون عضوية مجموعة **Hyper-V Administrators** محدودة.

```mermaid
flowchart LR
    U["المسؤول على HV01<br/>vmconnect.exe"] -->|"Basic: شاشة + لوحة مفاتيح"| VB["VMBus"]
    U -->|"Enhanced: RDP فوق VMBus"| VB
    VB --> G["الضيف VM-APP01<br/>خدمة TermService"]
    P["سياسة المضيف<br/>EnableEnhancedSessionMode"] -.->|"شرط"| U
    N["بطاقة شبكة الضيف"] -.->|"غير مطلوبة"| G
```

#### مثال عملي

الـ Host `HV01` يشغّل Windows Server 2025، والضيف `VM-APP01` يشغّل Windows Server 2022 بلا بطاقة شبكة متصلة. المطلوب نسخ ملف إعداد من سطح مكتب المسؤول إلى الضيف عبر الحافظة.

```powershell
# على HV01: فحص السياسة الحالية ثم تفعيلها
(Get-VMHost).EnableEnhancedSessionMode
Set-VMHost -EnableEnhancedSessionMode $true
(Get-VMHost).EnableEnhancedSessionMode

# داخل الضيف (من الجلسة الأساسية أو PowerShell Direct): التأكد من خدمة RDS
Get-Service -Name TermService | Select-Object Name, Status, StartType

# فتح الاتصال
vmconnect.exe localhost VM-APP01
```

مخرجات تمثيلية:

```text
False
True

Name        Status StartType
----        ------ ---------
TermService Running   Manual
```

عند فتح VMConnect تظهر نافذة **Display configuration** لاختيار الدقة، ومن **Show Options ← Local Resources ← More** تختار القرص `C:` للمسؤول، فيظهر داخل الضيف في File Explorer تحت «Redirected drives and folders». ولو ظهرت الشاشة دون هذه النافذة فالـ Session أساسية؛ تحقق من زر **Enhanced session** في شريط الأدوات.

لضيف Ubuntu مهيأ بـ xrdp (حسب التوزيعة):

```powershell
Stop-VM -Name VM-LNX01
Set-VM -Name VM-LNX01 -EnhancedSessionTransportType HvSocket
Start-VM -Name VM-LNX01
```

| الخاصية | الـ Session الأساسية | الـ Session المحسّنة |
|---|---|---|
| النقل | VMBus (صورة الـ Frame) | RDP فوق VMBus |
| تحتاج شبكة في الضيف | لا | لا |
| أثناء الإقلاع والتثبيت | نعم | لا، بعد تحميل النظام وخدمة RDS |
| الحافظة والملفات والأقراص | نص محدود بـ Type clipboard text | كاملة |
| دقة الشاشة وتعدد الشاشات | محدودة | قابلة للاختيار |
| الشرط على الـ Host | لا شيء | Allow enhanced session mode |

#### الأخطاء الشائعة

- **البحث عن الخلل داخل الضيف بينما الـ Policy معطلة على الـ Host.** على Windows Server الافتراض هو التعطيل.
- **الظن أن الـ Session المحسّنة تحتاج شبكة أو قاعدة Firewall لـ 3389.** هي تعمل فوق VMBus.
- **تعطيل خدمة Remote Desktop Services في الضيف ضمن «تقوية» عامة** ثم الاستغراب من اختفاء الحافظة.
- **محاولة استخدامها لتثبيت نظام التشغيل** أو لدخول إعدادات UEFI؛ هذه مهمة الـ Session الأساسية.
- **الخلط بين تفضيل المستخدم وPolicy الـ Server:** تفعيل «Use enhanced session mode» لا يكفي إن لم يُسمح بها في «Server».

#### استكشاف الأعطال

1. `(Get-VMHost).EnableEnhancedSessionMode` على الـ Host: إن كانت `False` فعّلها أولاً.
2. تحقق أن الضيف أقلع وأن **خدمات التكامل** تعمل (`Get-VMIntegrationService -VMName VM-APP01`) لأن النقل يعتمد على VMBus.
3. داخل الضيف: `Get-Service TermService` وحالة الـ Policies التي قد تعطّل إعادة توجيه الحافظة أو الأقراص (Policies Remote Desktop Session Host ← Device and Resource Redirection).
4. إن كان المستخدم ليس مسؤولاً، تحقق من عضويته في Remote Desktop Users.
5. في ضيف Linux: هل xrdp مثبت ومهيأ لمقابس Hyper-V؟ وهل `EnhancedSessionTransportType` مضبوط على `HvSocket` والجهاز أُعيد تشغيله؟
6. إن تعذر كل شيء، اعمل بالـ Session الأساسية أو بـ PowerShell Direct ([القسم 3.1.b](#topic-3.1.b)).

#### نقاط مهمة للامتحان

- الـ Session المحسّنة = RDP فوق **VMBus**، فلا تحتاج اتصالاً شبكياً بالضيف.
- التفعيل على الـ Host: **Hyper-V Settings ← Server ← Enhanced Session Mode Policy** أو `Set-VMHost -EnableEnhancedSessionMode $true`، وهي معطلة افتراضياً على Windows Server.
- تفضيل المستخدم منفصل: **Hyper-V Settings ← User ← Enhanced Session Mode**.
- تضيف الحافظة وإعادة توجيه الأقراص والطابعات والصوت والبطاقات الذكية واختيار الدقة.
- لا تعمل قبل تحميل نظام الضيف، ولضيوف Linux تحتاج xrdp ونقل `HvSocket`.

#### أسئلة مراجعة

1. مسؤول يريد نسخ ملف من جهازه إلى ضيف ليست فيه بطاقة شبكة، وخيار Enhanced session لا يظهر أبداً في VMConnect على Host Windows Server 2025. ما أول ما تفحصه؟
   <details><summary>الإجابة</summary>Policy الـ Host: `(Get-VMHost).EnableEnhancedSessionMode`. على Windows Server تكون معطلة افتراضياً، وبدونها لا يُعرض الخيار مهما كانت حالة الضيف.</details>
2. هل يلزم إنشاء قاعدة Firewall تسمح بالـ Port TCP 3389 داخل الضيف لكي تعمل الـ Session المحسّنة؟
   <details><summary>الإجابة</summary>لا. الـ Session المحسّنة تحمل RDP فوق VMBus وليس فوق الشبكة، فلا علاقة لها بقواعد الـ Firewall الشبكية.</details>
3. فريق الأمن عطّل خدمة Remote Desktop Services في Template الضيوف. ما أثر ذلك على الاتصال عبر VMConnect؟
   <details><summary>الإجابة</summary>تسقط الـ Session المحسّنة لأن الضيف يحتاج خدمة RDS لاستقبالها، ويبقى الاتصال ممكناً بالـ Session الأساسية فقط (شاشة ولوحة مفاتيح دون حافظة كاملة أو أقراص).</details>
4. لماذا لا تستطيع استخدام الـ Session المحسّنة لاختيار جهاز الإقلاع في شاشة UEFI لضيف من الجيل الثاني؟
   <details><summary>الإجابة</summary>لأنها تعتمد على RDP داخل نظام الضيف، وهذا لم يُحمَّل بعد أثناء الإقلاع. الـ Session الأساسية هي التي تعرض Frame الشاشة منذ لحظة التشغيل.</details>
5. ضيف Ubuntu ثُبت عليه xrdp المهيأ لمقابس Hyper-V، لكن VMConnect يفتح Session أساسية دائماً. ما الإعداد الناقص على الـ Host؟
   <details><summary>الإجابة</summary>نوع النقل: `Set-VM -Name VM-LNX01 -EnhancedSessionTransportType HvSocket` والجهاز متوقف، ثم تشغيله، إضافة إلى تفعيل Policy الـ Host.</details>

#### اللابات وبنك الأسئلة

- [Lab 04-04-02: أساسيات Hyper-V — المحولات وVHDX والذاكرة وخدمات التكامل ونقاط الاستعادة](../../../windows-server/04-infrastructure-services/04-hyper-v/labs/win-lab-04-04-02-hyperv-vm-management-basics/README.md) — المستوى الأساسي (المهمة 6: الـ Session المحسّنة).
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/az-802/3.1.a.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).
- [وحدة Windows Server 04-04: Hyper-V](../../../windows-server/04-infrastructure-services/04-hyper-v/README.md) للشرح بالإنجليزية.
- القسم التالي [3.1.b](#topic-3.1.b) عن PowerShell Direct وSSH Direct، وهما البديل النصي للـ Session المحسّنة.
- Labs إضافية لهذا الموضوع: [WIN 04-04-06](../../../windows-server/04-infrastructure-services/04-hyper-v/labs/win-lab-04-04-06-hyperv-guest-access-integration-memory/README.md) (متوسط)، [WIN 04-04-09](../../../windows-server/04-infrastructure-services/04-hyper-v/labs/win-lab-04-04-09-hyperv-host-guest-fault-hunt/README.md) (متقدم).

<a id="topic-3.1.b"></a>
### 3.1.b — إدارة الأجهزة الافتراضية عن بعد بـ PowerShell وPowerShell Direct وSSH Direct لضيوف Linux (Manage VMs remotely by using PowerShell, PowerShell Direct, and SSH Direct for Linux guests)

#### الشرح

ضمن الهدف 3.1 يطلب المخطط ثلاث طرق للإدارة النصية، ولكل منها طريق نقل مختلف، والفرق بينها هو جوهر الأسئلة:

**1. PowerShell Remoting العادي (عبر الشبكة):** يستخدم بروتوكول **WS-Management** وخدمة **WinRM** على الـ Port **5985 (HTTP)** أو **5986 (HTTPS)**، وفي PowerShell 7 يمكن أن يعمل فوق SSH أيضاً. له استخدامان في هذا الموضوع:
- **إدارة الـ Host نفسه عن بعد:** معظم أوامر وحدة Hyper-V تقبل `-ComputerName` (مثل `Get-VM -ComputerName HV01`)، أو تفتح Session `Enter-PSSession -ComputerName HV01` وتنفذ الأوامر هناك، أو `Invoke-Command` على عدة Hosts معاً. ويستطيع Hyper-V Manager وWindows Admin Center الاتصال بالـ Host البعيد.
- **إدارة نظام الضيف عبر الشبكة:** كأي Server آخر، بشرط أن يكون للضيف عنوان يمكن الوصول إليه وWinRM مفعلاً (`Enable-PSRemoting`) والـ Firewall يسمح.
وتنتبه هنا لـ **مشكلة الـ Double hop**: إذا دخلت Session على HV01 ثم حاولت منه الوصول لمورد ثالث (مشاركة ملفات أو Host آخر) فلن تُمرَّر بيانات اعتمادك افتراضياً؛ الحل تفويض Kerberos المقيد المعتمد على المورد أو تمرير بيانات الاعتماد صراحة بحذر.

**2. PowerShell Direct:** PowerShell Session من **الـ Host** إلى **الضيف** مباشرة عبر **VMBus**، دون شبكة ودون WinRM ودون إعداد Firewall. تستخدم المعامل `-VMName` أو `-VMId` بدل `-ComputerName`:
- `Enter-PSSession -VMName VM-APP01 -Credential $cred` Session تفاعلية.
- `Invoke-Command -VMName VM-APP01 -ScriptBlock {…}` تنفيذ أمر أو Script.
- `New-PSSession -VMName …` ثم `Copy-Item -ToSession $s` أو `-FromSession $s` لنسخ الملفات في الاتجاهين.
الشروط: الأمر يُنفَّذ **على Hyper-V Host نفسه** (أو داخل Session بعيدة على الـ Host)، والـ Host والضيف بنظام **Windows 10 أو Windows Server 2016 فما بعد**، والجهاز **قيد التشغيل** وقد أقلع نظامه، وأنت مسؤول Hyper-V على الـ Host، و**تملك بيانات اعتماد صالحة داخل الضيف** (محلية أو من الـ Domain). الـ Host لا يمنحك دخولاً تلقائياً إلى الضيف؛ يجب أن تعرّف نفسك للضيف. ويعتمد على خدمة التكامل **Hyper-V PowerShell Direct Service** داخل الضيف. الفائدة الكبرى: إصلاح ضيف شبكته معطلة أو جدار حمايته يغلق كل شيء، أو إعداد ضيف جديد قبل أن يحصل على عنوان.

**3. SSH Direct لضيوف Linux:** المكافئ لـ PowerShell Direct مع ضيوف Linux، وينفذ بأداة **`hvc.exe`** على الـ Host بالصيغة `hvc ssh user@VM-LNX01`. ينقل SSH فوق **مقابس Hyper-V (Hyper-V sockets / hv_sock)** بدلاً من TCP/IP، فيعمل والضيف بلا شبكة. يحتاج في الضيف نواة تدعم مقابس Hyper-V (مدمجة في التوزيعات الحديثة ضمن مكونات Linux Integration Services)، وSSH Server يستقبل الاتصال عبر هذه المقابس؛ وطريقة تهيئة ذلك تختلف حسب التوزيعة وإصدارها، فاتبع توثيق Microsoft الخاص بـ SSH Direct لتوزيعتك. وتبقى المصادقة مصادقة SSH العادية (كلمة سر أو مفتاح).

| الطريقة | النقل | يحتاج شبكة الضيف | أين يُنفذ | الضيف |
|---|---|---|---|---|
| PowerShell Remoting | WinRM 5985/5986 أو SSH | نعم | أي جهاز إداري | Windows (وLinux بـ PowerShell 7 فوق SSH) |
| PowerShell Direct | VMBus | لا | على Hyper-V Host | Windows 10 / Server 2016+ |
| SSH Direct | Hyper-V sockets | لا | على Host Hyper-V (`hvc ssh`) | Linux بدعم hv_sock وSSH Server مهيأ |

```mermaid
flowchart LR
    A["محطة المسؤول"] -->|"WinRM 5985/5986"| H["HV01 مضيف Hyper-V"]
    A -->|"WinRM عبر الشبكة"| W["VM-APP01 (إن كانت له شبكة)"]
    H -->|"PowerShell Direct فوق VMBus"| W
    H -->|"hvc ssh فوق Hyper-V sockets"| L["VM-LNX01"]
```

#### مثال عملي

السيناريو: الضيف `VM-APP01` فقد عنوانه بعد تعديل خاطئ، والمسؤول يعمل من محطته `ADM01`.

```powershell
# من ADM01: جلسة إلى المضيف عبر WinRM
Enter-PSSession -ComputerName HV01.corp.example.com

# داخل الجلسة على HV01: بيانات اعتماد الضيف تُطلب تفاعلياً
$cred = Get-Credential -UserName 'CORP\adm-hyperv' -Message 'Guest credentials'
Invoke-Command -VMName VM-APP01 -Credential $cred -ScriptBlock {
    Get-NetIPConfiguration | Select-Object InterfaceAlias, IPv4Address, IPv4DefaultGateway
}

# الإصلاح
Invoke-Command -VMName VM-APP01 -Credential $cred -ScriptBlock {
    New-NetIPAddress -InterfaceAlias 'Ethernet' -IPAddress 10.0.150.11 -PrefixLength 24 -DefaultGateway 10.0.150.1
    Set-DnsClientServerAddress -InterfaceAlias 'Ethernet' -ServerAddresses 10.0.100.10
}

# نسخ ملف إلى الضيف دون شبكة
$s = New-PSSession -VMName VM-APP01 -Credential $cred
Copy-Item -Path C:\Tools\agent.msi -Destination C:\Temp\ -ToSession $s
Remove-PSSession $s
```

مخرجات تمثيلية للأمر الأول:

```text
InterfaceAlias IPv4Address              IPv4DefaultGateway PSComputerName
-------------- -----------              ------------------ --------------
Ethernet       {169.254.31.7}           {}                 VM-APP01
```

العنوان `169.254.x.x` (APIPA) يكشف أن الضيف لم يحصل على عنوان، ومع ذلك وصلنا إليه عبر VMBus. أما لضيف Linux على الـ Host نفسه:

```powershell
hvc ssh labadmin@VM-LNX01
```

#### الأخطاء الشائعة

- **تشغيل `Enter-PSSession -VMName` من محطة المسؤول مباشرة.** PowerShell Direct لا يعبر الشبكة؛ يجب أن تكون على الـ Host أو في Session عليه.
- **استخدام بيانات اعتماد الـ Host وافتراض أنها تكفي للضيف.** الضيف يصادق بنفسه.
- **محاولة PowerShell Direct على ضيف Windows Server 2012 R2** أو ضيف متوقف أو لم يكمل الإقلاع.
- **الخلط بين `-VMName` و`-ComputerName`:** الأول VMBus، والثاني شبكة وWinRM.
- **الظن أن SSH Direct يعمل على أي Linux دون تهيئة.** يحتاج hv_sock وSSH Server مهيأ للاستماع على المقابس.
- **نسيان الـ Hop الثانية** عند الوصول من Session بعيدة على الـ Host إلى مشاركة ملفات أخرى.

#### استكشاف الأعطال

1. **فشل `Enter-PSSession -ComputerName HV01`:** اختبر `Test-WSMan HV01` و`Test-NetConnection HV01 -Port 5985`، وتأكد من `Enable-PSRemoting` ومن قواعد الـ Firewall «Windows Remote Management».
2. **فشل PowerShell Direct برسالة تفيد أن الجهاز غير موجود أو غير مشغل:** `Get-VM VM-APP01` لحالة `Running`، وتأكد أنك على الـ Host الصحيح (في الـ Cluster قد يكون الجهاز على عقدة أخرى؛ `Get-ClusterGroup`).
3. **فشل المصادقة:** جرّب حساباً محلياً في الضيف بالصيغة `VM-APP01\Administrator`؛ قد تكون علاقة الضيف بالـ Domain مكسورة.
4. **تحقق من خدمة التكامل:** `Get-VMIntegrationService -VMName VM-APP01` يجب أن تُظهر الخدمات تعمل، وداخل الضيف الخدمة `vmicvmsession`.
5. **فشل `hvc ssh`:** تحقق داخل الضيف من وحدة النواة الخاصة بمقابس Hyper-V ومن إعداد SSH Server حسب توثيق التوزيعة، وجرّب `ssh` العادي عبر الشبكة للتفريق بين مشكلة مصادقة ومشكلة نقل.

#### نقاط مهمة للامتحان

- PowerShell Direct: `-VMName`/`-VMId` مع `Enter-PSSession` و`Invoke-Command` و`New-PSSession`، عبر **VMBus**، بلا شبكة ولا Firewall.
- يُنفَّذ من **الـ Host نفسه** إلى ضيف **Windows 10/Server 2016+** قيد التشغيل، و**يحتاج بيانات اعتماد الضيف**.
- `Copy-Item -ToSession`/`-FromSession` لنقل الملفات عبر Session PowerShell Direct.
- SSH Direct: `hvc ssh user@vmname` عبر **Hyper-V sockets** لضيوف Linux.
- PowerShell Remoting العادي: WinRM على 5985/5986 ويحتاج شبكة، وأوامر Hyper-V تقبل `-ComputerName` لإدارة Host بعيد.

#### أسئلة مراجعة

1. ضيف Windows Server 2025 أُغلق جدار حمايته بالكامل بـ Policy خاطئة. كيف تصل إلى PowerShell داخله لإصلاحها دون تعديل الشبكة؟
   <details><summary>الإجابة</summary>من Hyper-V Host نفسه بـ `Enter-PSSession -VMName <الاسم> -Credential (Get-Credential)`؛ PowerShell Direct يمر عبر VMBus ولا يتأثر بالـ Firewall.</details>
2. مسؤول ينفذ `Invoke-Command -VMName VM-APP01` من محطته الإدارية فيحصل على خطأ بأن الجهاز غير موجود. لماذا؟
   <details><summary>الإجابة</summary>PowerShell Direct يبحث عن الجهاز على الـ Host المحلي فقط. يجب تنفيذه على الـ Host، أو داخل Session `Enter-PSSession -ComputerName HV01` ثم استخدام `-VMName` هناك.</details>
3. هل يكفي أن تكون عضواً في Hyper-V Administrators على الـ Host لتفتح Session PowerShell Direct على الضيف؟
   <details><summary>الإجابة</summary>لا. هذا شرط على الـ Host فقط، ويجب أيضاً تقديم بيانات اعتماد صالحة يقبلها نظام الضيف.</details>
4. كيف تنسخ ملف سجل من الضيف إلى الـ Host دون شبكة؟
   <details><summary>الإجابة</summary>`$s = New-PSSession -VMName VM-APP01 -Credential $cred` ثم `Copy-Item -Path C:\Logs\app.log -Destination D:\Collect\ -FromSession $s`.</details>
5. ضيف Linux بلا شبكة على الـ Host HV01. ما الأداة التي تفتح بها SSH Session إليه، وما الشرط داخل الضيف؟
   <details><summary>الإجابة</summary>`hvc ssh user@VM-LNX01` على HV01، ويشترط في الضيف دعم مقابس Hyper-V في النواة وSSH Server مهيأ للاستماع عليها حسب توثيق التوزيعة.</details>
6. ما الفرق في النقل بين `Get-VM -ComputerName HV02` و`Enter-PSSession -VMName VM1`؟
   <details><summary>الإجابة</summary>الأول يدير الـ Host HV02 عن بعد عبر الشبكة (WMI/CIM أو WinRM)، والثاني يدخل نظام الضيف VM1 عبر VMBus من الـ Host المحلي.</details>

#### اللابات وبنك الأسئلة

- [Lab 04-04-02: أساسيات Hyper-V — المحولات وVHDX والذاكرة وخدمات التكامل ونقاط الاستعادة](../../../windows-server/04-infrastructure-services/04-hyper-v/labs/win-lab-04-04-02-hyperv-vm-management-basics/README.md) — المستوى الأساسي (المهمة 7: PowerShell Direct وSSH Direct).
- [Lab 01-01-03: التعافي من أعطال النشر](../../../windows-server/01-fundamentals/01-installation-and-deployment/labs/win-lab-01-01-03-deployment-fault-recovery/README.md) — المستوى المتقدم (ثقة WinRM عبر HTTPS والإدارة عن بعد).
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/az-802/3.1.b.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).
- [وحدة Windows Server 04-04: Hyper-V](../../../windows-server/04-infrastructure-services/04-hyper-v/README.md)، و[وحدة إدارة PowerShell](../../../windows-server/01-fundamentals/02-powershell-administration/README.md) لأساسيات WinRM.
- Labs إضافية لهذا الموضوع: [WIN 04-04-06](../../../windows-server/04-infrastructure-services/04-hyper-v/labs/win-lab-04-04-06-hyperv-guest-access-integration-memory/README.md) (متوسط).

<a id="topic-3.1.c"></a>
### 3.1.c — تفعيل الافتراضية المتداخلة (Enable nested virtualization)

#### الشرح

**الافتراضية المتداخلة (Nested virtualization)** هي تشغيل مشرف VMs (Hypervisor) داخل VM. في الوضع العادي لا يرى نظام الضيف امتدادات المعالج الخاصة بالافتراضية (Intel VT-x أو AMD-V)، لأن Hyper-V يحتفظ بها لنفسه. حين تفعّل الميزة، يكشف Hyper-V هذه الامتدادات للضيف، فيستطيع الضيف تثبيت دور Hyper-V وتشغيل VMs بداخله.

**استخداماتها الواقعية:**
- **المختبرات والتدريب:** Hyper-V Cluster من عقدتين داخل Host فعلي واحد، كما في Labs هذا المستودع.
- **Hyper-V Containers المعزولة (Hyper-V isolated containers)** وWSL 2 داخل VM.
- **Azure:** أحجام معينة من أجهزة Azure تدعم التداخل، فتشغّل Hyper-V داخل VM في السحابة للتجارب.
- **الأمان المعتمد على الافتراضية (VBS)** داخل الضيف يعتمد هو الآخر على امتدادات الافتراضية.

**المتطلبات (من الأساسي للتفصيلي):**
1. معالج فعلي يدعم الافتراضية مع الـ NAT من المستوى الثاني (**SLAT**: Intel EPT أو AMD RVI)، ومفعلة في BIOS/UEFI.
2. **Hyper-V Host الخارجي وإصدار الإعدادات:** مع **Intel VT-x/EPT** يكفي Host Windows Server 2016 أو Windows 10 فما بعد، و**إصدار إعدادات الجهاز (Configuration version) 8.0 فأعلى**. ومع **AMD EPYC/Ryzen** يلزم Host **Windows Server 2022 أو Windows 11 فما بعد** وإصدار إعدادات **9.3 فأعلى**. ترقّي إصدار الإعدادات بـ `Update-VMVersion` والجهاز متوقف (لا رجوع بعدها). ويمكن أن يكون نظام الضيف أي نظام Windows مدعوم.
3. **الجهاز متوقف** عند التفعيل: `Set-VMProcessor -VMName HV01 -ExposeVirtualizationExtensions $true`.
4. **الذاكرة:** ما دام Hyper-V يعمل داخل الجهاز، **لا تتغير ذاكرته أثناء التشغيل**: حتى لو كانت الذاكرة الديناميكية مفعّلة لا تتذبذب كميتها، ومحاولة تغيير الذاكرة الثابتة أثناء التشغيل (Runtime memory resize) تفشل. التفعيل وحده لا يغير شيئاً؛ التعارض يظهر حين يعمل Hyper-V في الضيف. لذلك اضبط ذاكرة ثابتة كافية للضيوف الداخلية، وأي تعديل عليها يكون والجهاز متوقف.
5. **الشبكة للضيوف الداخلية:** Frames الضيوف الداخلية تخرج من بطاقة الجهاز الخارجي بعناوين MAC مختلفة عن عنوانه، فيرفضها الـ Virtual Switch الخارجي. الحل إما **انتحال عنوان MAC (MAC address spoofing)** على بطاقة الجهاز الخارجي (`Set-VMNetworkAdapter -MacAddressSpoofing On`)، أو **NAT** داخل الـ Host المتداخل بمحول داخلي و`New-NetNat`. وإذا احتاج الضيوف الداخليون شبكات VLAN مختلفة فبطاقة الجهاز الخارجي تُضبط بوضع **Trunk**.

**القيود والدعم:** أوضح قيد هو الذاكرة كما سبق. والأداء أقل من التشغيل المباشر لأن هناك طبقتين من مشرف الأجهزة، ولا يمرر التداخل الأجهزة الفعلية (DDA وGPU-P) إلى ضيوف الطبقة الثانية لأنها تحتاج عتاداً فعلياً على الـ Host المالك. وتدعم Microsoft في الإنتاج سيناريوهات محددة (أجهزة Hyper-V داخل أجهزة Hyper-V، وHyper-V Containers المعزولة بمستوى تداخل واحد، وWSL 2 داخل جهاز)، لكنها تنص على أن التداخل **غير مناسب للـ Failover Clusters (Failover Clustering)** وللتطبيقات الحساسة للأداء، وأن تشغيل منصات افتراضية من غير Microsoft داخل Hyper-V (أو Hyper-V داخلها) غير مدعوم منها. لذلك Clusters الـ Labs المتداخلة في هذا المستودع للتعلم فقط. وفي **Azure** يلزم اختيار حجم يدعم التداخل، وضبط **نوع الأمان (Security type) على Standard** لا Trusted Launch.

```mermaid
flowchart TB
    subgraph L0["المستوى 0: مضيف فعلي LABHOST + Hyper-V"]
        subgraph L1["المستوى 1: HV01 (ExposeVirtualizationExtensions = True، ذاكرة ثابتة)"]
            subgraph L2["المستوى 2: ضيوف داخلية"]
                A["VM-APP01"]
                B["VM-LNX01"]
            end
        end
    end
    L1 -.->|"MAC spoofing على بطاقة HV01 أو NAT داخله"| NET["الشبكة"]
```

#### مثال عملي

على الـ Host الفعلي `LABHOST` نحوّل الجهاز `HV01` إلى Hyper-V Host متداخل بذاكرة 8 GB:

```powershell
Stop-VM -Name HV01
Get-VM -Name HV01 | Select-Object Name, Version, State

Set-VMProcessor -VMName HV01 -ExposeVirtualizationExtensions $true -Count 4
Set-VMMemory   -VMName HV01 -DynamicMemoryEnabled $false -StartupBytes 8GB
Set-VMNetworkAdapter -VMName HV01 -MacAddressSpoofing On
# إذا كانت الضيوف الداخلية في VLAN 10 و20:
Set-VMNetworkAdapterVlan -VMName HV01 -Trunk -AllowedVlanIdList '10,20' -NativeVlanId 0

Start-VM -Name HV01
Get-VMProcessor -VMName HV01 | Select-Object VMName, Count, ExposeVirtualizationExtensions
```

مخرجات تمثيلية:

```text
Name Version State
---- ------- -----
HV01 12.0    Off

VMName Count ExposeVirtualizationExtensions
------ ----- ------------------------------
HV01       4                           True
```

ثم داخل `HV01`:

```powershell
Install-WindowsFeature -Name Hyper-V -IncludeManagementTools -Restart
```

لو نُفذ هذا قبل كشف الامتدادات لفشل التثبيت برسالة مفادها أن المعالج لا يملك قدرات الافتراضية المطلوبة. وبديل MAC spoofing داخل `HV01`:

```powershell
New-VMSwitch -Name 'NAT-SW' -SwitchType Internal
New-NetIPAddress -InterfaceAlias 'vEthernet (NAT-SW)' -IPAddress 192.168.50.1 -PrefixLength 24
New-NetNat -Name 'LabNat' -InternalIPInterfaceAddressPrefix 192.168.50.0/24
```

| الخيار الشبكي | الضيوف الداخلية تظهر على الشبكة؟ | متى تختاره |
|---|---|---|
| MAC spoofing + محول خارجي داخل HV01 | نعم، بعناوينها الحقيقية | مختبر يحاكي الإنتاج، Clusters، VLAN |
| NAT بمحول داخلي داخل HV01 | لا، خلف عنوان HV01 | بيئة خاصة أو سحابية لا تسمح بالانتحال |

#### الأخطاء الشائعة

- **تنفيذ `Set-VMProcessor -ExposeVirtualizationExtensions` والجهاز يعمل.** يفشل الأمر؛ يجب إيقافه أولاً.
- **الاعتماد على الذاكرة الديناميكية أو تغيير الذاكرة أثناء التشغيل** في Host متداخل يعمل فيه Hyper-V؛ لن تتغير الذاكرة حتى يُوقف الجهاز.
- **نسيان MAC spoofing**، فتعمل الضيوف الداخلية لكن بلا شبكة خارج الـ Host المتداخل.
- **Host خارجي على VMware أو منصة أخرى دون تفعيل خيار كشف الافتراضية عندها.**
- **الظن أن التداخل مناسب لتمرير GPU أو NVMe** إلى ضيوف الطبقة الثانية.

#### استكشاف الأعطال

1. داخل الضيف: `systeminfo` يعرض قسم متطلبات Hyper-V أو يذكر أن مشرفاً مكتشفاً؛ وفي مدير المهام قيمة «Virtualization».
2. على الـ Host الخارجي: `Get-VMProcessor HV01 | fl ExposeVirtualizationExtensions`.
3. `Get-VMMemory HV01` للتأكد من `DynamicMemoryEnabled : False`.
4. ضيوف داخلية بلا شبكة: `Get-VMNetworkAdapter -VMName HV01 | fl MacAddressSpoofing` ثم وضع VLAN بـ `Get-VMNetworkAdapterVlan -VMName HV01`.
5. فشل التشغيل بعد التفعيل: تحقق من إصدار الإعدادات (`Version`: ‏8.0+ لـ Intel و9.3+ لـ AMD) ومن نظام الـ Host (AMD يحتاج Windows Server 2022 / Windows 11 فما بعد)، وفي Azure من أن نوع الأمان Standard.

#### نقاط مهمة للامتحان

- الأمر: `Set-VMProcessor -VMName <vm> -ExposeVirtualizationExtensions $true` والجهاز **متوقف**.
- ما دام Hyper-V يعمل في الضيف **لا تتغير ذاكرته** (لا ديناميكية فعلية ولا تغيير أثناء التشغيل)؛ استخدم ذاكرة ثابتة كافية.
- الشبكة: **MAC address spoofing** على بطاقة الـ Host المتداخل، أو **NAT** داخله.
- Intel: Host 2016+ وإصدار إعدادات 8.0+؛ AMD: Host Windows Server 2022 / Windows 11+ وإصدار إعدادات 9.3+.
- الاستخدامات: مختبرات، Hyper-V Containers المعزولة، تجارب في Azure على أحجام تدعمه.

#### أسئلة مراجعة

1. ثبّت مسؤول دور Hyper-V داخل VM ففشل التثبيت لعدم توفر دعم الافتراضية. ما الأمر الناقص وأين يُنفذ؟
   <details><summary>الإجابة</summary>على الـ Host الخارجي والجهاز متوقف: `Set-VMProcessor -VMName <vm> -ExposeVirtualizationExtensions $true`، ثم تشغيل الجهاز وإعادة التثبيت.</details>
2. الضيوف الداخلية في Host متداخل تحصل على عناوين من DHCP الداخلي لكنها لا تصل إلى أي جهاز خارج الـ Host المتداخل. ما السبب الأرجح؟
   <details><summary>الإجابة</summary>انتحال MAC غير مفعل على بطاقة الـ Host المتداخل، فيُسقط المحول الخارجي الـ Frames ذات عناوين MAC الغريبة. الحل `Set-VMNetworkAdapter -VMName HV01 -MacAddressSpoofing On` أو استخدام NAT.</details>
3. لماذا يُنصح بذاكرة ثابتة للـ Host المتداخل؟
   <details><summary>الإجابة</summary>لأن ذاكرة الجهاز لا تتغير ما دام Hyper-V يعمل داخله (فلا فائدة من الديناميكية، وتغيير الذاكرة أثناء التشغيل يفشل)، ولأن الضيوف الداخلية تحتاج ذاكرة محجوزة ثابتة. أي تعديل يتم والجهاز متوقف.</details>
4. بيئة سحابية لا تسمح بانتحال عناوين MAC. كيف توفر شبكة للضيوف الداخلية؟
   <details><summary>الإجابة</summary>محول داخلي داخل الـ Host المتداخل مع عنوان Gateway و`New-NetNat` على Prefix الضيوف، فتخرج كل حركتها بعنوان الـ Host المتداخل.</details>
5. Host متداخل يحمل ضيوفاً في VLAN 10 وVLAN 20. كيف تضبط بطاقته على الـ Host الخارجي؟
   <details><summary>الإجابة</summary>بوضع Trunk: `Set-VMNetworkAdapterVlan -VMName HV01 -Trunk -AllowedVlanIdList '10,20' -NativeVlanId 0` مع تفعيل MAC spoofing.</details>

#### اللابات وبنك الأسئلة

- [Lab 04-04-02: أساسيات Hyper-V — المحولات وVHDX والذاكرة وخدمات التكامل ونقاط الاستعادة](../../../windows-server/04-infrastructure-services/04-hyper-v/labs/win-lab-04-04-02-hyperv-vm-management-basics/README.md) — المستوى الأساسي.
- [Lab 04-04-03: شبكة Hyper-V Host — SET وبطاقات Tagged والنطاق الترددي](../../../windows-server/04-infrastructure-services/04-hyper-v/labs/win-lab-04-04-03-hyperv-set-teaming-and-qos/README.md) — المستوى المتوسط.
- [Lab 04-05-02: أجهزة Hyper-V عالية الإتاحة على CSV مع Storage QoS](../../../windows-server/04-infrastructure-services/05-failover-clustering/labs/win-lab-04-05-02-cluster-hyperv-csv/README.md) — المستوى المتوسط.
- [Lab 04-04: Hyper-V المتداخل — VLAN والترحيل الحي وReplica](../../../windows-server/04-infrastructure-services/04-hyper-v/labs/win-lab-04-04-hyperv-vswitch-replica/README.md) — المستوى المتقدم.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/az-802/3.1.c.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).
- [وحدة Windows Server 04-04: Hyper-V](../../../windows-server/04-infrastructure-services/04-hyper-v/README.md) (قسم Nested virtualization).

<a id="topic-3.1.d"></a>
### 3.1.d — ضبط إعدادات ذاكرة الجهاز الافتراضي (Configure VM memory settings)

#### الشرح

الذاكرة أغلى موارد Hyper-V Host وأسرعها نفاداً، ولذلك يطلب الهدف 3.1 أن تعرف خيارات توزيعها بدقة. لكل VM أحد نمطين:

**1. الذاكرة الثابتة (Static memory):** يحجز الـ Host القيمة **Startup RAM** كاملة عند تشغيل الجهاز ولا يغيرها. هذا هو الخيار المفضل لأحمال تدير ذاكرتها بنفسها وتتأذى من سحب الذاكرة، مثل بعض إعدادات SQL Server وExchange، وللـ Host المتداخل ([3.1.c](#topic-3.1.c)) ولأجهزة DDA ([3.1.f](#topic-3.1.f)).

**2. الذاكرة الديناميكية (Dynamic Memory):** يوزع Hyper-V الذاكرة حسب الحاجة الفعلية للضيف، فيضيف ذاكرة بالإضافة الساخنة (Hot-add) ويستعيدها بآلية **البالون (Ballooning)** عبر برنامج تشغيل داخل الضيف ضمن خدمات التكامل. إعداداتها:
- **Startup RAM:** الذاكرة التي يُقلع بها الجهاز، ويجب أن تكفي للإقلاع لأن الضيف لا يتلقى ذاكرة إضافية قبل تحميل برامج التكامل.
- **Minimum RAM:** الحد الأدنى الذي قد ينزل إليه الجهاز بعد الإقلاع إذا كان خاملاً. يمكن أن يكون أقل من Startup.
- **Maximum RAM:** السقف الذي لا يتجاوزه الجهاز.
- **Memory buffer:** نسبة إضافية فوق الطلب الفعلي (Demand) يحاول Hyper-V توفيرها احتياطاً لـ Hops الحمل، والافتراضي **20%**.
- **Memory weight (الأولوية):** عند التنافس على ذاكرة غير كافية، يُفضَّل الجهاز ذو الوزن الأعلى. في PowerShell هو المعامل `-Priority` بقيمة من 0 إلى 100.

**تغيير الذاكرة أثناء التشغيل (Runtime memory resize):** منذ Windows Server 2016، يمكن زيادة الذاكرة **الثابتة** أو إنقاصها لجهاز يعمل إذا كان الضيف يدعم ذلك (Windows 10 / Windows Server 2016 فما بعد). ومع الذاكرة الديناميكية يمكن أثناء التشغيل **رفع الحد الأقصى وخفض الحد الأدنى** وتعديل الوزن والمخزن الاحتياطي، أما **التبديل بين الثابتة والديناميكية وتعديل Startup** فيحتاجان إيقاف الجهاز.

**Smart Paging:** إذا أُعيد تشغيل جهاز ديناميكي قيمة Startup فيه أكبر من Minimum، ولم يجد الـ Host ذاكرة فعلية كافية للإقلاع، يستخدم Hyper-V ملف ترحيل مؤقتاً على القرص لسد الفرق أثناء الإقلاع فقط، ثم يُحرر. مسار الملف قابل للضبط (`Set-VM -SmartPagingFilePath`)، ويُستحسن وضعه على قرص سريع. وجوده المتكرر علامة على ضغط ذاكرة مزمن.

**NUMA:** المعالجات الحديثة مقسمة إلى عقد **NUMA**، لكل عقدة ذاكرتها القريبة. يعرض Hyper-V على الأجهزة الكبيرة **NUMA افتراضياً (Virtual NUMA)** يحاكي الـ Topology الفعلية لتحسين أداء التطبيقات الواعية لها. خيار الـ Host **NUMA spanning** (`Set-VMHost -NumaSpanningEnabled`) يسمح بإعطاء جهاز ذاكرة من أكثر من عقدة؛ تعطيله يضمن أداء أفضل لكنه قد يمنع تشغيل أجهزة إن لم تتسع لها عقدة واحدة، ويحتاج إعادة تشغيل خدمة إدارة الـ VMs. ولا يُعرض Virtual NUMA للضيف عند تفعيل الذاكرة الديناميكية.

**الحدود:** وفق جدول الحدود الرسمي (Hyper-V maximum scale limits)، الحد الأقصى لذاكرة جهاز من **الجيل الثاني 240 TB** على Host Windows Server 2025 وعلى Windows Server 2022 أيضاً (وكان 12 TB على 2019 و2016)، و**1 TB للجيل الأول** في كل هذه الإصدارات. ويختلف عدد المعالجات الافتراضية: 2,048 للجيل الثاني على 2025 مقابل 1,024 على 2022، و64 للجيل الأول. وقد يدعم نظام الضيف أقل من حد Hyper-V، فالحد الفعلي هو الأصغر بينهما.

```mermaid
flowchart LR
    S["Startup RAM<br/>عند الإقلاع"] --> R["تشغيل"]
    R -->|"الطلب يرتفع<br/>Hot-add حتى Maximum"| UP["ذاكرة أكثر"]
    R -->|"خمول<br/>Balloon حتى Minimum"| DOWN["ذاكرة أقل"]
    R -.->|"إعادة إقلاع بلا ذاكرة فعلية كافية"| SP["Smart Paging مؤقت"]
```

#### مثال عملي

**التخطيط:** Host بذاكرة 64 GB نترك منها 4 GB لنظام الـ Host، فيبقى 60 GB. عشرة Servers ويب بالإعداد: Startup = 4 GB، Minimum = 2 GB، Maximum = 8 GB، Buffer = 20%.

| البند | الحساب | النتيجة |
|---|---|---|
| المتاح للأجهزة | 64 − 4 | 60 GB |
| تشغيل العشرة معاً | 10 × 4 | 40 GB (يكفي) |
| الحد الأدنى بعد الإقلاع | 10 × 2 | 20 GB |
| مجموع الحدود القصوى | 10 × 8 | 80 GB (التزام زائد بـ 20 GB، مقبول لأن الذروات لا تتزامن عادة) |
| جهاز طلبه 3000 MB وBuffer 20% | 3000 × 1.2 | يستهدف Hyper-V قرابة 3600 MB |

```powershell
Stop-VM -Name VM-WEB01
Set-VMMemory -VMName VM-WEB01 -DynamicMemoryEnabled $true `
    -StartupBytes 4GB -MinimumBytes 2GB -MaximumBytes 8GB -Buffer 20 -Priority 80
Start-VM -Name VM-WEB01

# أثناء التشغيل: رفع السقف مسموح
Set-VMMemory -VMName VM-WEB01 -MaximumBytes 10GB

# جهاز SQL بذاكرة ثابتة تُزاد أثناء التشغيل (ضيف 2016+)
Set-VMMemory -VMName VM-SQL01 -StartupBytes 24GB

Get-VM VM-WEB01, VM-SQL01 | Select-Object Name, DynamicMemoryEnabled,
    @{n='AssignedMB';e={$_.MemoryAssigned/1MB}}, @{n='DemandMB';e={$_.MemoryDemand/1MB}}, MemoryStatus
```

مخرجات تمثيلية:

```text
Name      DynamicMemoryEnabled AssignedMB DemandMB MemoryStatus
----      -------------------- ---------- -------- ------------
VM-WEB01                  True       3584     2990 OK
VM-SQL01                 False      24576    19870
```

`MemoryStatus` يعرض `OK` أو `Low` أو `Warning` للأجهزة الديناميكية؛ `Low` معناه أن الجهاز لم يحصل على المخزن الاحتياطي المطلوب.

#### الأخطاء الشائعة

- **Startup أقل من حاجة الإقلاع** فيعلق الضيف أو يبطؤ، ظناً أن الديناميكية ستعوض قبل تحميل برامج التكامل.
- **تفعيل الديناميكية لتطبيق يحجز الذاكرة كلها لنفسه**، فيظل الطلب مرتفعاً دائماً أو يتصرف التطبيق بشكل سيئ عند سحب الذاكرة.
- **محاولة تفعيل الديناميكية أو تغيير Startup والجهاز يعمل.**
- **التعامل مع Smart Paging كأنه ذاكرة إضافية دائمة**؛ هو للإقلاع فقط.
- **تعطيل NUMA spanning دون حساب حجم العقدة**، فيرفض الـ Host تشغيل جهاز كبير.

#### استكشاف الأعطال

1. `Get-VM | Select Name, MemoryAssigned, MemoryDemand, MemoryStatus` لرؤية الأجهزة المتضورة.
2. عدادات الأداء **Hyper-V Dynamic Memory Balancer** و**Hyper-V Dynamic Memory VM** (مثل Average Pressure) تبين الضغط العام؛ الضغط فوق 100 باستمرار يعني نقصاً.
3. فشل تشغيل جهاز «لعدم كفاية الذاكرة»: قارن Startup بالذاكرة الحرة على الـ Host وحالة NUMA spanning (`Get-VMHost | fl NumaSpanningEnabled`).
4. الضيف لا يعيد الذاكرة: تحقق أن خدمات التكامل محدّثة وتعمل، فالبالون يعتمد عليها.
5. أحداث سجل `Microsoft-Windows-Hyper-V-VMMS-Admin` و`Hyper-V-Worker-Admin` توضح فشل التخصيص أو استخدام Smart Paging.

#### نقاط مهمة للامتحان

- الديناميكية: Startup وMinimum وMaximum وBuffer (افتراضي **20%**) وWeight/Priority.
- أثناء التشغيل: رفع Maximum وخفض Minimum مسموحان؛ تغيير Startup أو تبديل النمط يحتاج إيقافاً.
- **Runtime memory resize** للذاكرة الثابتة منذ Windows Server 2016 لضيوف تدعمه.
- **Smart Paging** يسد فجوة الإقلاع فقط عندما تكون Startup أكبر من Minimum والذاكرة الفعلية غير كافية.
- الذاكرة الديناميكية **غير متاحة** لجهاز عليه جهاز DDA، ولا تتغير ذاكرة Host متداخل يعمل فيه Hyper-V، وتفعيلها يُخفي Virtual NUMA عن الضيف.
- حد الذاكرة للجهاز: **240 TB** للجيل الثاني (2022 و2025)، و**1 TB** للجيل الأول.

#### أسئلة مراجعة

1. جهاز ديناميكي يعمل، وتريد رفع حده الأقصى من 8 إلى 12 GB دون توقف. هل ذلك ممكن؟ وماذا عن رفع Startup؟
   <details><summary>الإجابة</summary>رفع Maximum ممكن أثناء التشغيل بـ `Set-VMMemory -MaximumBytes 12GB`. أما Startup فلا يتغير إلا والجهاز متوقف.</details>
2. Server ملفات خامل معظم الليل، وHost مزدحم بالأجهزة. أي إعداد يسمح لـ Hyper-V بأخذ ذاكرته الزائدة ليلاً؟
   <details><summary>الإجابة</summary>تفعيل الذاكرة الديناميكية مع Minimum أقل من Startup، فيستعيد الـ Host الذاكرة غير المستخدمة بآلية البالون.</details>
3. بعد إعادة تشغيل الـ Host، يقلع أحد الأجهزة ببطء ويظهر ملف `.slp` في مجلد الجهاز. ما تفسير ذلك؟
   <details><summary>الإجابة</summary>استخدم Hyper-V **Smart Paging** لأن الذاكرة الفعلية الحرة لم تكفِ قيمة Startup أثناء الإقلاع، وسيُزال الملف بعد انتهاء الإقلاع وتراجع الحاجة.</details>
4. جهازان ديناميكيان يتنافسان على ذاكرة محدودة، وأحدهما أهم للعمل. ما الإعداد الذي يرجّحه؟
   <details><summary>الإجابة</summary>وزن الذاكرة (Memory weight)، أي `Set-VMMemory -Priority` بقيمة أعلى للجهاز المهم.</details>
5. جهاز Windows Server 2022 من الجيل الثاني بذاكرة ثابتة 16 GB، ويحتاج 24 GB فوراً دون توقف. ما الحل؟
   <details><summary>الإجابة</summary>تغيير الذاكرة أثناء التشغيل (Runtime memory resize): `Set-VMMemory -VMName <vm> -StartupBytes 24GB` يطبق على الجهاز العامل بشرط توفر الذاكرة على الـ Host ودعم الضيف.</details>

#### اللابات وبنك الأسئلة

- [Lab 04-04-02: أساسيات Hyper-V — المحولات وVHDX والذاكرة وخدمات التكامل ونقاط الاستعادة](../../../windows-server/04-infrastructure-services/04-hyper-v/labs/win-lab-04-04-02-hyperv-vm-management-basics/README.md) — المستوى الأساسي (الذاكرة الديناميكية ومراقبة الطلب).
- [Lab 04-04: Hyper-V المتداخل — VLAN والترحيل الحي وReplica](../../../windows-server/04-infrastructure-services/04-hyper-v/labs/win-lab-04-04-hyperv-vswitch-replica/README.md) — المستوى المتقدم (الذاكرة الثابتة للـ Hosts المتداخلة).
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/az-802/3.1.d.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).
- [وحدة Windows Server 04-04: Hyper-V](../../../windows-server/04-infrastructure-services/04-hyper-v/README.md) (قسم Memory, processor and storage).
- Labs إضافية لهذا الموضوع: [WIN 04-04-06](../../../windows-server/04-infrastructure-services/04-hyper-v/labs/win-lab-04-04-06-hyperv-guest-access-integration-memory/README.md) (متوسط).

<a id="topic-3.1.e"></a>
### 3.1.e — ضبط خدمات التكامل (Configure integration services)

#### الشرح

**خدمات التكامل (Integration services)** مجموعة من الخدمات وبرامج التشغيل داخل الضيف تتعاون مع مقابلها على الـ Host عبر VMBus، فتجعل الضيف «واعياً» بأنه افتراضي. بعضها يحسن الأداء (برامج التشغيل التركيبية للتخزين والشبكة)، وبعضها يتيح للـ Host إدارة الضيف. الخدمات التي تظهر في **Settings ← Management ← Integration Services** وفي `Get-VMIntegrationService`:

| الاسم في PowerShell | الخدمة داخل ضيف Windows | الوظيفة | الافتراضي |
|---|---|---|---|
| Shutdown | `vmicshutdown` | يسمح للـ Host بإيقاف الضيف بشكل سليم (Stop-VM، إيقاف الـ Host، AutomaticStopAction) | مفعل |
| Time Synchronization | `vmictimesync` | يزامن ساعة الضيف مع الـ Host، خاصة بعد الاستئناف من الحفظ | مفعل |
| Key-Value Pair Exchange | `vmickvpexchange` | تبادل بيانات وصفية في السجل بين الـ Host والضيف (اسم الضيف، نظامه، عناوينه التي تظهر في Hyper-V Manager) | مفعل |
| Heartbeat | `vmicheartbeat` | نبضة تخبر الـ Host أن نظام الضيف حي؛ يستخدمها الكلستر لمراقبة الأجهزة | مفعل |
| VSS | `vmicvss` | يتيح أخذ Backup متسقة مع التطبيقات ونقاط استعادة إنتاجية | مفعل |
| Guest Service Interface | `vmicguestinterface` | نسخ الملفات من الـ Host إلى الضيف بـ `Copy-VMFile` | **معطل** |

وداخل ضيف Windows يعرض `Get-Service vmic*` خدمتين إضافيتين لا تظهران في تلك القائمة: **Hyper-V PowerShell Direct Service** (`vmicvmsession`) التي يعتمد عليها PowerShell Direct ([3.1.b](#topic-3.1.b))، و**Hyper-V Remote Desktop Virtualization Service** (`vmicrdv`) المتعلقة، كما يدل اسمها، باتصالات سطح المكتب البعيد عبر Hyper-V (سياق الـ Session المحسّنة في [3.1.a](#topic-3.1.a)). وقد تظهر `vmicvmsession` متوقفة في الوضع العادي؛ هذا طبيعي.

**طبقتا التحكم:** يجب أن تكون الخدمة مفعلة على الـ Host (خانة الخدمة في إعدادات الجهاز أو `Enable-VMIntegrationService`) وتعمل داخل الضيف معاً. بحسب توثيق Microsoft، تفعيلها على الـ Host يبدأ الخدمة المقابلة في الضيف تلقائياً، وإيقافها يدوياً في الضيف وهي مفعلة على الـ Host يجعل Hyper-V يعيد تشغيلها، أما **تعطيلها (Disabled)** في الضيف فيمنع Hyper-V من تشغيلها. لذلك الممارسة الموصى بها هي التحكم من Hyper-V لا من داخل الضيف. لذلك حالة الخدمة في `Get-VMIntegrationService` تعرض عمودين: `Enabled` (من الـ Host) و`PrimaryStatusDescription` (هل يرد الضيف: `OK` أو `No Contact` أو `Lost Communication`).

**التحديث:** في الإصدارات القديمة كانت تُثبت من قرص `vmguest.iso`. اليوم تصل لضيوف Windows عبر **Windows Update** كجزء من نظام الضيف، ولا يوجد قرص تثبيت على Hosts Windows Server 2016 / Windows 10 فما بعد (الأمر Insert Integration Services Setup Disk كان للـ Hosts الأقدم). ولمعرفة الإصدار داخل الضيف: `REG QUERY "HKLM\Software\Microsoft\Virtual Machine\Auto" /v IntegrationServicesVersion`. ولضيوف Linux تأتي مدمجة في النواة (برنامج التشغيل `hv_utils`) مع برامج خدمية في فضاء المستخدم هي `hv_kvp_daemon` و`hv_vss_daemon` و`hv_fcopy_daemon`، وتُحدَّث بتحديث النواة والتوزيعة.

**قرارات تصميمية مهمة:**
- **الـ DCs:** مزامنة الوقت من الـ Host قد تتعارض مع تسلسل وقت الـ Domain الذي يبدأ من محاكي PDC. التوجيه الشائع: أن يأخذ محاكي PDC وقته من مصدر خارجي موثوق، وأن تُعطَّل مزود الوقت الخاص بـ Hyper-V داخل الضيف (القيمة `Enabled = 0` في مفتاح `VMICTimeProvider` تحت `W32Time\TimeProviders`) بدل إطفاء الخدمة كلياً، حتى يبقى تصحيح الوقت بعد الاستئناف من الحفظ ممكناً. والحل الآخر الأبسط إطفاء Time Synchronization من الـ Host مع قبول أثر ذلك.
- **Guest Service Interface:** فعّلها عند الحاجة فقط (مثلاً لتجهيز أجهزة جديدة)، لأنها قناة لإدخال ملفات إلى الضيف من الـ Host.
- **Heartbeat:** إذا أُطفئت، لا يستطيع الكلستر اكتشاف تعطل نظام الضيف عبر النبضة.
- **VSS:** إطفاؤها يجعل الـ Backup ونقاط الاستعادة الإنتاجية «متسقة مع الأعطال» فقط بدل اتساق التطبيقات.

#### مثال عملي

```powershell
Get-VMIntegrationService -VMName VM-APP01 | Format-Table Name, Enabled, PrimaryStatusDescription

Enable-VMIntegrationService -VMName VM-APP01 -Name 'Guest Service Interface'
Copy-VMFile -Name VM-APP01 -SourcePath 'D:\Media\tools.zip' `
    -DestinationPath 'C:\Temp\tools.zip' -CreateFullPath -FileSource Host
Disable-VMIntegrationService -VMName VM-APP01 -Name 'Guest Service Interface'

# وحدة تحكم بالمجال: تعطيل مزود وقت Hyper-V داخل الضيف بدلاً من إطفاء الخدمة
$cred = Get-Credential -UserName 'CORP\adm-dc' -Message 'DC credentials'
Invoke-Command -VMName DC01 -Credential $cred -ScriptBlock {
    Set-ItemProperty -Path 'HKLM:\SYSTEM\CurrentControlSet\Services\W32Time\TimeProviders\VMICTimeProvider' -Name Enabled -Value 0
    Restart-Service w32time
    w32tm /query /source
}
```

مخرجات تمثيلية:

```text
Name                    Enabled PrimaryStatusDescription
----                    ------- ------------------------
Guest Service Interface   False OK
Heartbeat                  True OK
Key-Value Pair Exchange    True OK
Shutdown                   True OK
Time Synchronization       True OK
VSS                        True OK

DC02.corp.example.com
```

في المثال يعرض `w32tm /query /source` أن DC01 يأخذ وقته من DC آخر في الـ Domain وليس من «VM IC Time Synchronization Provider».

```mermaid
flowchart LR
    subgraph Host["المضيف HV01"]
        E["Enable-VMIntegrationService<br/>(Enabled)"]
    end
    subgraph Guest["الضيف"]
        G["خدمات vmic* تعمل<br/>(PrimaryStatus = OK)"]
    end
    E <-->|"VMBus"| G
```

#### الأخطاء الشائعة

- **البحث عن `vmguest.iso` لتحديث ضيف حديث.** التحديث يأتي عبر Windows Update.
- **تعطيل خدمة `vmicguestinterface` (Disabled) داخل الضيف** ثم تفعيل Guest Service Interface على الـ Host؛ Hyper-V لا يستطيع تشغيل خدمة معطلة في الضيف.
- **إطفاء Shutdown** ثم الاستغراب من أن إيقاف الـ Host «يقطع الكهرباء» عن الضيف.
- **ترك الـ Domain Controllers تتزامن مع الـ Host** بينما الـ Host نفسه عضو في الـ Domain، فتنشأ Loop وقت.
- **إطفاء VSS** في ضيف قاعدة بيانات ثم الاعتماد على Backups من الـ Host.

#### استكشاف الأعطال

1. `Get-VMIntegrationService -VMName <vm>`: `No Contact` تعني أن الضيف لا يرد (نظام لم يقلع، خدمة متوقفة، أو برامج تكامل قديمة).
2. داخل الضيف: `Get-Service vmic*` لمعرفة الخدمات المتوقفة أو المعطلة.
3. `Get-VM <vm> | Select IntegrationServicesState, IntegrationServicesVersion` قد تشير إلى أن التحديث مطلوب.
4. فشل `Copy-VMFile` يعني غالباً أن Guest Service Interface معطلة على أحد الطرفين.
5. لـ Linux: `lsmod | grep hv_utils` ثم `ps -ef | grep hv` للتأكد من تشغيل `hv_kvp_daemon` و`hv_vss_daemon` و`hv_fcopy_daemon`.

#### نقاط مهمة للامتحان

- ست خدمات في الـ Interface: Shutdown وTime Synchronization وKey-Value Pair Exchange وHeartbeat وVSS وGuest Service Interface.
- **Guest Service Interface معطلة افتراضياً**، وهي شرط `Copy-VMFile`.
- الأوامر: `Get-VMIntegrationService` و`Enable-VMIntegrationService` و`Disable-VMIntegrationService`.
- ضيوف Windows الحديثة تُحدّث خدمات التكامل عبر **Windows Update**؛ Linux عبر LIS المدمجة في النواة.
- الـ Domain Controllers: تعطيل مزود وقت Hyper-V داخل الضيف ليتبع تسلسل وقت الـ Domain.

#### أسئلة مراجعة

1. تريد نسخ Package تثبيت إلى ضيف لا شبكة له باستخدام `Copy-VMFile`، فيفشل الأمر. ما السبب الأرجح؟
   <details><summary>الإجابة</summary>خدمة Guest Service Interface معطلة (وهي معطلة افتراضياً). فعّلها بـ `Enable-VMIntegrationService -Name 'Guest Service Interface'` وتأكد أن `vmicguestinterface` تعمل داخل الضيف.</details>
2. أي خدمة تكامل تجعل عناوين IP للضيف تظهر في Hyper-V Manager؟
   <details><summary>الإجابة</summary>Key-Value Pair Exchange، لأنها تنقل البيانات الوصفية بين الضيف والـ Host.</details>
3. Host يُغلق للصيانة، فتظهر أنظمة الضيوف بعد التشغيل وكأنها انقطعت عنها الكهرباء. أي خدمة تفحص؟
   <details><summary>الإجابة</summary>Shutdown؛ بدونها لا يستطيع الـ Host طلب إيقاف سليم، فيُطفأ الجهاز قسراً عند تطبيق إجراء الإيقاف.</details>
4. لماذا يفضل تعطيل مزود VMICTimeProvider داخل الـ Domain Controller بدل إطفاء Time Synchronization من الـ Host؟
   <details><summary>الإجابة</summary>لأنه يمنع الـ Host من أن يكون مصدر الوقت المعتاد للـ DC مع إبقاء الخدمة متاحة لتصحيح الوقت بعد الاستئناف من حالة الحفظ.</details>
5. `Get-VMIntegrationService` يعرض `Enabled = True` لكن `No Contact` لخدمة Heartbeat. ماذا يعني؟
   <details><summary>الإجابة</summary>الـ Host فعّل القناة لكن الضيف لا يرد: النظام لم يكمل الإقلاع، أو الخدمة `vmicheartbeat` متوقفة، أو برامج التكامل غير متوافقة.</details>

#### اللابات وبنك الأسئلة

- [Lab 04-04-02: أساسيات Hyper-V — المحولات وVHDX والذاكرة وخدمات التكامل ونقاط الاستعادة](../../../windows-server/04-infrastructure-services/04-hyper-v/labs/win-lab-04-04-02-hyperv-vm-management-basics/README.md) — المستوى الأساسي (المهمة 6 والعطل D: Copy-VMFile وGuest Service Interface).
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/az-802/3.1.e.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).
- [وحدة Windows Server 04-04: Hyper-V](../../../windows-server/04-infrastructure-services/04-hyper-v/README.md).
- [وحدة FSMO والتكرار في Active Directory](../../../windows-server/02-active-directory/04-fsmo-and-replication/README.md) لسياق محاكي PDC.
- Labs إضافية لهذا الموضوع: [WIN 04-04-06](../../../windows-server/04-infrastructure-services/04-hyper-v/labs/win-lab-04-04-06-hyperv-guest-access-integration-memory/README.md) (متوسط)، [WIN 04-04-09](../../../windows-server/04-infrastructure-services/04-hyper-v/labs/win-lab-04-04-09-hyperv-host-guest-fault-hunt/README.md) (متقدم).

<a id="topic-3.1.f"></a>
### 3.1.f — ضبط تعيين الأجهزة (Configure device assignment)

#### الشرح

في الوضع الطبيعي يرى الضيف أجهزة **تركيبية (Synthetic)** يقدمها Hyper-V، بينما الجهاز الفعلي يملكه الـ Host. لكن بعض الأحمال تحتاج الجهاز الفعلي مباشرة: حوسبة على GPU بكامل قدرتها وبرامج تشغيل المصنّع، أو قرص **NVMe** بأقل زمن استجابة ممكن. لهذا وُجد **التعيين المنفصل للأجهزة (Discrete Device Assignment — DDA)**: تمرير جهاز **PCI Express** كامل من الـ Host إلى VM واحد، فيتعامل معه الضيف ببرنامج تشغيل المصنّع كأنه مركب فيه.

**الأجهزة المدعومة رسمياً:** صنفان فقط تدعمهما Microsoft: **محولات الرسوم (Graphics adapters / GPUs)** وأجهزة التخزين **NVMe**. أجهزة PCIe أخرى قد تعمل تقنياً، ويستطيع مصنّعها أن يصدر بيان دعم لها، لكن الدعم حينئذ من المصنّع لا من Microsoft.

**متطلبات الـ Host:**
- Hyper-V Host بنظام **Windows Server 2016 فما بعد**، على **Hardware Servers** يسمح لنظام التشغيل بالتحكم في إعداد ناقل PCIe (**Native PCI Express Control**)، ومجمّع الـ Root (PCIe Root Complex) يدعم **خدمات التحكم بالوصول (Access Control Services — ACS)** التي تُجبر كل حركة PCIe على المرور عبر **وحدة إدارة ذاكرة الإدخال/الإخراج (IOMMU)**، أي Intel VT-d أو AMD-Vi. هذه القدرات كثيراً ما تكون مخفية خلف إعدادات أخرى في BIOS/UEFI (أحياناً خلف خيار «Enable SR-IOV»)، فارجع إلى مصنّع الـ Server إن لم تجدها.
- **الجهاز نفسه** يجب أن يكون صالحاً للتعيين: الأجهزة القديمة التي تعتمد مقاطعات PCI التقليدية (**INTx**) غير مدعومة.
- **Script فحص الجهاز (Machine Profile Script)**: تنشر Microsoft الـ Script **`SurveyDDA.ps1`** في مستودع توثيق الافتراضية على GitHub. يُشغَّل بصلاحية مسؤول على Host عليه دور Hyper-V، فيخبرك إن كان الـ Server مهيأً، ويعدد أجهزة PCIe ويذكر لكل جهاز هل يصلح لـ DDA ولماذا لا، ويعرض **Location path** للجهاز الصالح ومتطلباته من مساحة MMIO.
- لا يلزم تثبيت برنامج تشغيل الجهاز على الـ Host؛ الشرط الوحيد أن يُعرف مسار موقعه. لكن تثبيته يسهل التعرف على الجهاز (بدونه قد يظهر GPU باسم Microsoft Basic Render Device).
- **Host فعلي**؛ لا يعمل DDA داخل Host متداخل لأنه لا يرى أجهزة PCIe فعلية.

**متطلبات الـ VM:**
- **الجيل الأول أو الثاني** كلاهما مدعوم.
- نظام ضيف مدعوم: **Windows 10 أو Windows Server 2016 فما بعد**، أو توزيعات Linux المدرجة في قائمة Microsoft لضيوف Linux على Hyper-V، مع برنامج تشغيل المصنّع داخل الضيف.
- **AutomaticStopAction = TurnOff:** يجب ضبط إجراء الإيقاف التلقائي على الإطفاء لأن حالة جهاز فعلي لا يمكن حفظها.
- **مساحة الإدخال/الإخراج المعيّنة على الذاكرة (Memory-mapped I/O — MMIO):** يبدأ كل VM افتراضياً بـ **128 MB** من مساحة MMIO المنخفضة (تحت 4 GB، لعناوين 32 بت) و**512 MB** من المساحة العالية. معالجات الرسوم خاصة تحتاج أكثر، فتُضبط بـ `Set-VM -LowMemoryMappedIoSpace` و`-HighMemoryMappedIoSpace`. وتوصي Microsoft بأن تساوي المساحة **مجموع ما تطلبه كل الأجهزة الممررة + هامش** للـ VMs الأخرى، والهامش هو القيمتان الافتراضيتان نفسهما. والمساحة المنخفضة لا تستخدمها إلا الأنظمة والأجهزة ذات العناوين 32 بت، فضبط العالية يكفي في أغلب الحالات.
- **`-GuestControlledCacheTypes $true`:** يسمح للضيف بالتحكم في أنواع الـ Cache للذاكرة (مثل Write-Combining على المعالج)، وتطلبه كثير من معالجات الرسوم؛ راجع المصنّع.

**الأمان:** DDA يمرر الجهاز **كاملاً** بكل قدراته إلى نظام الضيف، بما فيها قدرات خطرة مثل تحديث الـ Firmware للجهاز، وهذا قد يؤثر في استقرار الـ Host. لذلك يظهر للمسؤول تحذير عند الفصل، ولا يُستخدم DDA إلا مع ضيوف **موثوقين**. يستطيع المصنّع توفير **برنامج تشغيل تخفيف أمني (Device Mitigation / partitioning driver)** يُثبت على الـ Host قبل الفصل؛ إن لم يتوفر فيلزم `Dismount-VMHostAssignableDevice -Force` لتجاوز فحص الأمان، وهذا يغير الوضع الأمني للنظام ويُقبل في البيئات الموثوقة أو التجريبية فقط.

**خطوات التمرير:**
1. تحديد الجهاز ومسار موقعه (**Location path**) على ناقل PCIe.
2. تعطيله على الـ Host (`Disable-PnpDevice`).
3. فصله عن الـ Host (`Dismount-VMHostAssignableDevice -LocationPath … -Force`). بعدها يظهر للنظام كجهاز قابل للتعيين ولم يعد يستخدمه الـ Host.
4. تعيينه للـ VM المتوقف (`Add-VMAssignableDevice -LocationPath … -VMName …`).
5. تثبيت برنامج تشغيل المصنّع داخل الضيف.
والإرجاع بالعكس: `Remove-VMAssignableDevice` ثم `Mount-VMHostAssignableDevice` ثم `Enable-PnpDevice`.

**القيود الجوهرية:** الجهاز يملكه ضيف واحد فقط في كل مرة. ويذكر توثيق Microsoft أن الـ VM الذي يحمل جهاز DDA تفقد عنه الميزات التالية: **حفظ/استعادة الحالة (Save/Restore)، والترحيل الحي (Live migration)، والذاكرة الديناميكية (Dynamic memory)، وإضافته إلى Cluster عالية الإتاحة (HA cluster)** بالطريقة العادية.

**استثناء حديث للـ Clusters:** في **Windows Server 2025 Datacenter** (وAzure Local) يمكن استخدام DDA لمعالجات الرسوم مع أجهزة الـ Cluster عبر **مجموعات GPU (GPU pools)**: يُنشأ على كل عقدة مجمع موارد بالاسم نفسه (`New-VMResourcePool -ResourcePoolType PciExpress`)، وتُضاف إليه معالجات الرسوم المفصولة (`Add-VMHostAssignableDevice -ResourcePoolName`)، ويُربط الجهاز بالمجمع لا بجهاز بعينه، ويُضبط إجراء الإيقاف للمورد في الـ Cluster على الإطفاء القسري بدل الحفظ (`Set-ClusterParameter -Name OfflineAction -Value 3`). عندها تضع الـ Cluster الجهاز على عقدة فيها GPU متاح، وعند التصريف أو الفشل **تعيد تشغيله** على عقدة أخرى؛ أما **الترحيل الحي فيبقى غير مدعوم** مع DDA. ويشترط ذلك معالجات رسوم من الصنع والطراز نفسيهما على كل العقد. هذه القيود هي ما يدفع إلى **تقسيم GPU** ([3.1.g](#topic-3.1.g)) عندما يكفي جزء من المعالج الرسومي لعدة أجهزة أو يلزم ترحيل حي.

```mermaid
sequenceDiagram
    participant H as المضيف HV01
    participant D as جهاز PCIe (GPU أو NVMe)
    participant V as VM-AI01 (متوقف)
    H->>D: Disable-PnpDevice
    H->>D: Dismount-VMHostAssignableDevice -LocationPath
    H->>V: Set-VM AutomaticStopAction TurnOff + MMIO
    H->>V: Add-VMAssignableDevice -LocationPath
    V->>D: برنامج تشغيل المصنّع داخل الضيف
```

#### مثال عملي

تمرير قرص NVMe إلى جهاز قاعدة بيانات `VM-DB01` (الجهاز متوقف). مثال GPU يضيف إعدادات MMIO.

```powershell
# 1) تحديد الجهاز ومسار موقعه
$dev = Get-PnpDevice -PresentOnly | Where-Object FriendlyName -like '*NVMe*' | Select-Object -First 1
$loc = (Get-PnpDeviceProperty -InstanceId $dev.InstanceId -KeyName DEVPKEY_Device_LocationPaths).Data[0]
$loc

# 2) إعداد الجهاز الافتراضي
Stop-VM -Name VM-DB01
Set-VM -Name VM-DB01 -AutomaticStopAction TurnOff
Set-VMMemory -VMName VM-DB01 -DynamicMemoryEnabled $false

# 3) فصل الجهاز عن المضيف وتعيينه
Disable-PnpDevice -InstanceId $dev.InstanceId -Confirm:$false
Dismount-VMHostAssignableDevice -LocationPath $loc -Force
Add-VMAssignableDevice -LocationPath $loc -VMName VM-DB01
Start-VM -Name VM-DB01

Get-VMAssignableDevice -VMName VM-DB01 | Select-Object VMName, LocationPath
```

مخرجات تمثيلية:

```text
PCIROOT(0)#PCI(0300)#PCI(0000)

VMName  LocationPath
------  ------------
VM-DB01 PCIROOT(0)#PCI(0300)#PCI(0000)
```

لـ GPU قبل التعيين، القيمتان التاليتان هما ما يقترحه توثيق Microsoft نقطة بداية معقولة لتجربة GPU واحد، وتُعدَّل إن أبلغ الجهاز في الضيف عن نقص في الموارد:

```powershell
Set-VM -Name VM-AI01 -AutomaticStopAction TurnOff
Set-VM -Name VM-AI01 -GuestControlledCacheTypes $true -LowMemoryMappedIoSpace 3GB -HighMemoryMappedIoSpace 33280MB
```

**حساب MMIO الدقيق:** إذا قال `SurveyDDA.ps1` إن بطاقة ما تحتاج 176 MB من مساحة MMIO، فالمساحة العالية المطلوبة لبطاقة واحدة = 176 + 512 (الهامش الافتراضي) = **688 MB**، ولثلاث بطاقات من الطراز نفسه = 3 × 176 + 512 = 528 + 512 = **1040 MB**.

| عدد البطاقات | ما يطلبه الجهاز | الهامش | MMIO العالية |
|---|---|---|---|
| 1 | 176 MB | 512 MB | 688 MB |
| 3 | 528 MB | 512 MB | 1040 MB |

وإذا كان الضيف Server **Remote Desktop Session Host** يجب تمكين Policy المجموعة «Use hardware graphics adapters for all Remote Desktop Services sessions» داخله ثم إعادة تشغيله، وإلا لا تستخدم الـ Sessions البطاقة الممررة.

| المقارنة | جهاز تركيبي | DDA | GPU-P |
|---|---|---|---|
| من يملك الجهاز | الـ Host | ضيف واحد بالكامل | عدة ضيوف بأجزاء |
| برنامج التشغيل في الضيف | Hyper-V | المصنّع | المصنّع (برنامج الضيف) |
| الترحيل الحي | نعم | لا | ممكن في Windows Server 2025 بشروط |
| في الـ Cluster | عادي | إعادة تشغيل عبر GPU pools (2025 Datacenter) | إعادة تشغيل عند الفشل (2025 Datacenter) |

#### الأخطاء الشائعة

- **محاولة DDA في Host متداخل أو على Hardware بلا IOMMU مفعّل.**
- **نسيان `AutomaticStopAction TurnOff`** فيرفض Hyper-V إضافة الجهاز.
- **عدم تعطيل الجهاز وفصله عن الـ Host أولاً.**
- **قيم MMIO غير كافية لـ GPU**، فيظهر الجهاز في الضيف بعلامة خطأ أو لا يبدأ برنامج تشغيله.
- **توقع ترحيل الجهاز حياً بين العقد** أو حفظ حالته؛ حتى مع GPU pools في 2025 يكون الانتقال بإعادة التشغيل.
- **استخدام `-Force` في الإنتاج مع ضيوف غير موثوقين** دون برنامج تخفيف من المصنّع.
- **جهاز PCI قديم بمقاطعات INTx** يُتوقع أن يعمل مع DDA.

#### استكشاف الأعطال

1. شغّل Script المسح على الـ Host لمعرفة إن كان الجهاز قابلاً للتعيين ومتطلبات MMIO الخاصة به.
2. `Get-VMHostAssignableDevice` يعرض الأجهزة المفصولة عن الـ Host والمتاحة للتعيين.
3. `Get-VMAssignableDevice -VMName <vm>` للتأكد من التعيين.
4. داخل الضيف: Device Manager أو `Get-PnpDevice` لحالة الجهاز وبرنامج تشغيله.
5. لإرجاع الجهاز: الـ VM متوقف، ثم `Remove-VMAssignableDevice` و`Mount-VMHostAssignableDevice` و`Enable-PnpDevice` على الـ Host.

#### نقاط مهمة للامتحان

- DDA = تمرير جهاز **PCIe كامل** لضيف واحد؛ المدعوم رسمياً **GPU وNVMe**.
- التسلسل: `Disable-PnpDevice` ← `Dismount-VMHostAssignableDevice` ← `Add-VMAssignableDevice`.
- الشروط: **AutomaticStopAction TurnOff**، وIOMMU، وHost فعلي، وMMIO كافٍ لمعالجات الرسوم.
- القيود: لا ترحيل حي، لا حفظ/استعادة، لا ذاكرة ديناميكية، ولا HA Cluster عادية (في 2025 Datacenter: GPU pools مع إعادة تشغيل لا ترحيل حي).
- MMIO الافتراضية **128 MB منخفضة و512 MB عالية**؛ المطلوب = مجموع حاجة الأجهزة + هذا الهامش، ويحسبها **SurveyDDA.ps1**.
- المسار يُعرَّف بـ **Location path** من الخاصية `DEVPKEY_Device_LocationPaths`.

#### أسئلة مراجعة

1. فريق بيانات يريد GPU كاملاً لجهاز واحد بأداء أصلي وبرنامج تشغيل المصنّع، ولا يهتم بالترحيل الحي. أي تقنية تختار؟
   <details><summary>الإجابة</summary>DDA، لأنه يمرر الجهاز كاملاً لضيف واحد ويستخدم برنامج تشغيل المصنّع داخل الضيف.</details>
2. `Add-VMAssignableDevice` يفشل بخطأ يتعلق بإجراء الإيقاف. ما الإعداد المطلوب؟
   <details><summary>الإجابة</summary>`Set-VM -AutomaticStopAction TurnOff`، لأن جهازاً عليه Hardware ممرر لا يمكن حفظ حالته.</details>
3. ما الأمر الذي يجعل الـ Host يتخلى عن جهاز PCIe ليصبح قابلاً للتعيين؟
   <details><summary>الإجابة</summary>`Dismount-VMHostAssignableDevice -LocationPath <path> -Force` بعد تعطيل الجهاز بـ `Disable-PnpDevice`.</details>
4. لماذا لا يمكن إنجاز DDA Lab داخل Hyper-V Host متداخل؟
   <details><summary>الإجابة</summary>لأن DDA يحتاج جهاز PCIe فعلياً وIOMMU على الـ Host الذي يملكه؛ الـ Host المتداخل لا يرى إلا VMs.</details>
5. جهاز عليه NVMe ممرر يجب نقله إلى Host آخر للصيانة. هل يمكن ترحيله حياً؟ وما البديل؟
   <details><summary>الإجابة</summary>لا. يجب إيقافه وإزالة الجهاز الممرر، ثم نقله والتعيين على الـ Host الجديد إن كان فيه جهاز مماثل؛ أو تصميم الحمل على تكرار على مستوى التطبيق.</details>
6. Script `SurveyDDA.ps1` أظهر أن بطاقة رسوم تحتاج 176 MB من MMIO، وتريد تمرير بطاقتين منها إلى جهاز واحد. كم تضبط المساحة العالية تقريباً؟
   <details><summary>الإجابة</summary>2 × 176 + 512 = 864 MB على الأقل (مجموع حاجة البطاقتين + الهامش الافتراضي 512 MB) بالأمر `Set-VM -HighMemoryMappedIoSpace`.</details>

#### اللابات وبنك الأسئلة

- لا يوجد في المستودع Lab لهذا الموضوع لأنه يحتاج Host فعلياً وجهاز PCIe قابلاً للتعيين (لا يعمل متداخلاً)؛ أقرب وحدة هي [وحدة Windows Server 04-04: Hyper-V](../../../windows-server/04-infrastructure-services/04-hyper-v/README.md).
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/az-802/3.1.f.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).
- خطة الوحدة المقترحة لـ DDA وGPU-P في [تحليل الفجوات لـ AZ-802](../../../docs/gap-analysis/az-802.md).
- القسم التالي [3.1.g](#topic-3.1.g) عن تقسيم GPU.
- Labs إضافية لهذا الموضوع: [WIN 04-04-05](../../../windows-server/04-infrastructure-services/04-hyper-v/labs/win-lab-04-04-05-hyperv-dda-gpu-partitioning-basics/README.md) (أساسي)، [WIN 04-04-08](../../../windows-server/04-infrastructure-services/04-hyper-v/labs/win-lab-04-04-08-hyperv-dda-gpu-p-operations/README.md) (متوسط)، [WIN 04-04-09](../../../windows-server/04-infrastructure-services/04-hyper-v/labs/win-lab-04-04-09-hyperv-host-guest-fault-hunt/README.md) (متقدم).

<a id="topic-3.1.g"></a>
### 3.1.g — ضبط تقسيم معالج الرسوم (Configure GPU partitioning)

#### الشرح

رأينا في [3.1.f](#topic-3.1.f) أن DDA يعطي معالج الرسوم كله لجهاز واحد. لكن كثيراً من الأحمال (سطوح مكتب افتراضية، استدلال ذكاء اصطناعي خفيف، ترميز فيديو) لا تحتاج GPU كاملاً، وإهدار بطاقة باهظة على جهاز واحد مكلف. **تقسيم معالج الرسوم (GPU partitioning — GPU-P)** يحل ذلك: يقسّم Hyper-V معالج رسوم فعلياً واحداً إلى **أجزاء (Partitions)**، ويُسند كل جزء إلى VM مستقل، فيحصل كل ضيف على حصة **مخصصة له** من ذاكرة الرسوم (VRAM) ووحدات الحساب والترميز، معزولة عن غيره بالـ Hardware.

**كيف يعمل؟** يعتمد على **SR-IOV** في معالج الرسوم: البطاقة تعرض وظائف افتراضية (Virtual Functions) متعددة، وكل وظيفة تُربط بضيف. ولذلك يحتاج الـ Host **IOMMU** و**SR-IOV** مفعلين في UEFI، ومعالج رسوم مدرجاً في قائمة الدعم، وبرنامج تشغيل المصنّع الخاص بالـ Host الذي يفعّل التقسيم، ثم برنامج تشغيل الضيف داخل كل جهاز. ومع بطاقات NVIDIA مثلاً يلزم أيضاً License برنامج الـ vGPU من المصنّع.

**الإصدار:** الميزة متاحة على Hosts **Windows Server 2025** (وكانت قبله في Azure Stack HCI / Azure Local)، وتحتاج **إصدار إعدادات الجهاز 12.0**. ويذكر التوثيق أن GPU-P مصمم أصلاً **للـ Servers المستقلة**: يمكن **ترحيل** الأجهزة المقسّمة **حياً** بين Hosts مستقلين للتوقف المخطط، أما من يحتاج **الـ Cluster** للتوقف غير المخطط (إعادة التشغيل على عقدة أخرى) فيلزمه **Windows Server 2025 Datacenter**. وفي الـ Cluster يُضبط إجراء الإيقاف لمورد الجهاز على الإطفاء القسري (`OfflineAction = 3`) بدل الحفظ. والشرط الأساسي **التماثل (Homogeneous)**: بطاقات من الصنع والطراز والحجم نفسه على كل الـ Servers وبعدد الأجزاء نفسه؛ والخلط بين مصنّعين أو عائلات مختلفة غير مدعوم. وللترحيل الحي مع NVIDIA يلزم برنامج تشغيل vGPU إصدار 18.x فما بعد، ويستخدم الترحيل **TCP/IP مع الضغط** تلقائياً، فيستهلك معالج الـ Host أكثر ويستغرق وقتاً أطول.

**المعالج للترحيل الحي:** يلزم معالج يدعم **تتبع بت DMA في IOMMU** (مثل AMD EPYC 7003 فما بعد وIntel Xeon SP من الجيل الرابع)؛ دون ذلك يُعاد تشغيل الأجهزة حيث تتوفر موارد GPU بدل ترحيلها حياً.

**البطاقات والضيوف المدعومة (حسب التوثيق الحالي، وتتغير القائمة):** بطاقات مثل NVIDIA A2 وA10 وA16 وA40 وL2 وL4 وL40 وL40S وAMD Radeon PRO V710. والضيوف: Windows 10 فما بعد (ومنها Enterprise multi-session)، وWindows Server 2019 فما بعد، وUbuntu 18.04/20.04/22.04 LTS.

**متطلبات الـ VM:** نظام ضيف مدعوم مع برنامج تشغيل الضيف من المصنّع، والجهاز **متوقف** عند إضافة محول التقسيم أو إزالته (أداة Windows Admin Center توقفه وتعيد تشغيله تلقائياً). و**حالياً يُسند جزء واحد فقط لكل جهاز**، ويجب أن يكون الجهاز والجزء على الـ Host نفسه، والأجزاء **تُوزَّع تلقائياً** فلا تختار جزءاً بعينه لجهاز بعينه. ولا يمكن استخدام البطاقة نفسها لـ DDA والتقسيم معاً.

**خطوات الإعداد:**
1. على الـ Host: تثبيت برنامج تشغيل المصنّع، ثم عرض المعالجات القابلة للتقسيم بـ `Get-VMHostPartitionableGpu`، الذي يعرض الاسم و**عدد الأجزاء الصالح (ValidPartitionCounts)** الذي تدعمه البطاقة.
2. ضبط عدد الأجزاء: `Set-VMHostPartitionableGpu -Name <الاسم> -PartitionCount <n>` بقيمة من القائمة الصالحة. كل جزء يأخذ تقريباً 1/n من موارد البطاقة.
3. إضافة جزء إلى الجهاز: `Add-VMGpuPartitionAdapter -VMName <vm>`، والتحقق بـ `Get-VMGpuPartitionAdapter`، والإزالة بـ `Remove-VMGpuPartitionAdapter`.
4. تثبيت برنامج تشغيل الضيف ثم التحقق داخل الضيف.

وتوصي Microsoft بـ **Windows Admin Center** مع امتداد **GPUs** (الإصدار 2.8.0 فما بعد) لإدارة DDA والتقسيم، لأنه يتحقق تلقائياً من تماثل البطاقات عبر الـ Servers. يعرض عمود **Assigned status** لكل بطاقة إحدى الحالات: **Ready for DDA assignment** (للتمرير الكامل لا للتقسيم)، و**Partitioned** (قابلة للتقسيم)، و**Paravirtualization** (برنامج التقسيم مثبت لكن SR-IOV غير مفعل)، و**Not assignable**. ومع PowerShell يجب أن تضمن التماثل يدوياً على كل Server.

**DDA أم GPU-P؟**

| المعيار | DDA | GPU-P |
|---|---|---|
| عدد الضيوف لكل بطاقة | واحد | عدة ضيوف (حسب عدد الأجزاء) |
| الأداء للضيف | البطاقة كلها | حصة ثابتة 1/n |
| الترحيل الحي | لا | نعم في Windows Server 2025 بشروط التماثل |
| الأجهزة المدعومة | GPU وNVMe | GPU مدعوم بـ SR-IOV فقط |
| حالة الاستخدام | تدريب نماذج، حمل ثقيل واحد | VDI، استدلال، ترميز لعدة أجهزة |

تذكر أيضاً أن تقنية RemoteFX vGPU القديمة أُزيلت لأسباب أمنية، فلا تظهر كخيار حديث؛ GPU-P هو خليفتها العملي.

```mermaid
flowchart TB
    GPU["معالج رسوم فعلي واحد<br/>PartitionCount = 4"] --> P1["جزء 1 → VM-VDI01"]
    GPU --> P2["جزء 2 → VM-VDI02"]
    GPU --> P3["جزء 3 → VM-INF01"]
    GPU --> P4["جزء 4 → متاح"]
```

#### مثال عملي

Host `HV-GPU01` بنظام Windows Server 2025 فيه بطاقة مدعومة وبرنامج تشغيل المصنّع مثبت. نقسمها إلى أربعة أجزاء ونعطي جزءاً لجهاز `VM-VDI01`.

```powershell
Get-VMHostPartitionableGpu | Select-Object Name, ValidPartitionCounts, PartitionCount

$gpu = Get-VMHostPartitionableGpu | Select-Object -First 1
Set-VMHostPartitionableGpu -Name $gpu.Name -PartitionCount 4

Stop-VM -Name VM-VDI01
Add-VMGpuPartitionAdapter -VMName VM-VDI01
Get-VMGpuPartitionAdapter -VMName VM-VDI01 | Select-Object VMName, InstancePath
Start-VM -Name VM-VDI01
```

مخرجات تمثيلية (اسم الجهاز مختصر):

```text
Name                         ValidPartitionCounts PartitionCount
----                         -------------------- --------------
\\?\PCI#VEN_10DE&DEV_...     {16, 8, 4, 2...}     16

VMName   InstancePath
------   ------------
VM-VDI01 \\?\PCI#VEN_10DE&DEV_...
```

**حساب السعة (تقريبي):** بطاقة بذاكرة 24 GB مقسمة إلى 4 أجزاء تعطي كل ضيف في حدود 6 GB من VRAM؛ وبـ 8 أجزاء في حدود 3 GB. الحجم الفعلي لكل جزء يحدده برنامج تشغيل المصنّع (وقد يقل عن القسمة البسيطة)، وتعرضه أداة GPUs في Windows Admin Center عند اختيار عدد الأجزاء. اختر عدد الأجزاء حسب أثقل ضيف، لا حسب عدد الضيوف فقط. وفي الـ Cluster طبّق العدد نفسه على كل العقد حتى يجد الجهاز جزءاً مماثلاً عند الترحيل أو الفشل.

#### الأخطاء الشائعة

- **ضبط عدد أجزاء غير موجود في ValidPartitionCounts.**
- **إضافة محول التقسيم والجهاز يعمل.**
- **محاولة إسناد جزأين لجهاز واحد** أو اختيار جزء بعينه؛ حالياً جزء واحد لكل جهاز ويُوزَّع تلقائياً.
- **عقد Cluster بأعداد أجزاء أو برامج تشغيل مختلفة**، فيفشل الترحيل الحي أو إعادة التشغيل على عقدة أخرى.
- **نسيان برنامج تشغيل الضيف أو License المصنّع**، فيرى الضيف جهازاً بلا تسريع.
- **الخلط بين GPU-P وDDA** في سؤال يطلب مشاركة بطاقة بين عدة أجهزة.

#### استكشاف الأعطال

1. `Get-VMHostPartitionableGpu` فارغ: البطاقة غير مدعومة، أو برنامج تشغيل الـ Host غير مثبت، أو SR-IOV/IOMMU غير مفعلين في UEFI.
2. `Get-VMGpuPartitionAdapter -VMName <vm>` للتأكد أن الجزء مضاف.
3. داخل الضيف: Device Manager ← Display adapters، وأداة المصنّع لعرض حالة الـ License والذاكرة.
4. فشل الترحيل: قارن طراز البطاقة وإصدار برنامج التشغيل وعدد الأجزاء على الـ Hosts، وتأكد من توفر جزء حر على الهدف.
5. سجلات Hyper-V (VMMS وWorker) تعرض أخطاء تخصيص الجزء عند التشغيل.

#### نقاط مهمة للامتحان

- GPU-P يقسم **GPU واحداً** بين **عدة أجهزة** بحصص مخصصة، ويعتمد على **SR-IOV** وIOMMU.
- الأوامر: `Get-VMHostPartitionableGpu` و`Set-VMHostPartitionableGpu -PartitionCount` و`Add-VMGpuPartitionAdapter` و`Get-/Remove-VMGpuPartitionAdapter`.
- متاح على **Windows Server 2025**، ويدعم **الترحيل الحي** والفشل في الـ Cluster بشرط التماثل (الطراز، برنامج التشغيل، عدد الأجزاء).
- الجهاز **متوقف** عند إضافة الجزء، **جزء واحد لكل جهاز**، وإصدار الإعدادات **12.0**؛ والـ Cluster للفشل غير المخطط تحتاج **2025 Datacenter**.
- DDA لجهاز واحد بكامل البطاقة؛ GPU-P لعدة أجهزة بأجزاء.

#### أسئلة مراجعة

1. ثمانية أجهزة سطح مكتب افتراضية تحتاج تسريعاً رسومياً متوسطاً، ولديك بطاقة واحدة مدعومة على Windows Server 2025. أي تقنية تناسب؟
   <details><summary>الإجابة</summary>GPU-P بعدد أجزاء 8 (إن كان ضمن ValidPartitionCounts)، لأن DDA لا يعطي البطاقة إلا لجهاز واحد.</details>
2. ما الأمر الذي يكشف أعداد الأجزاء التي تقبلها البطاقة؟
   <details><summary>الإجابة</summary>`Get-VMHostPartitionableGpu`، في الخاصية `ValidPartitionCounts`.</details>
3. Cluster من عقدتين، الأولى مقسمة إلى 4 أجزاء والثانية إلى 8. ما أثر ذلك على جهاز يحمل جزءاً؟
   <details><summary>الإجابة</summary>قد يفشل ترحيله الحي أو إعادة تشغيله على العقدة الأخرى، لأن المتطلب أن تتماثل العقد في طراز البطاقة وبرنامج التشغيل وعدد الأجزاء.</details>
4. بطاقة بـ 48 GB من VRAM مقسمة إلى 8 أجزاء. كم يحصل كل ضيف تقريباً؟
   <details><summary>الإجابة</summary>قرابة 6 GB (48 ÷ 8).</details>
5. ظهر `Get-VMHostPartitionableGpu` فارغاً على Host فيه بطاقة مدعومة. ما الذي تفحصه أولاً؟
   <details><summary>الإجابة</summary>تثبيت برنامج تشغيل المصنّع على الـ Host الذي يفعّل التقسيم، وتفعيل SR-IOV وIOMMU في UEFI.</details>

#### اللابات وبنك الأسئلة

- لا يوجد في المستودع Lab لهذا الموضوع لأنه يحتاج Host فعلياً ببطاقة رسوم تدعم GPU-P (لا يعمل متداخلاً)؛ أقرب وحدة هي [وحدة Windows Server 04-04: Hyper-V](../../../windows-server/04-infrastructure-services/04-hyper-v/README.md).
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/az-802/3.1.g.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).
- الوحدة المقترحة لـ DDA وGPU-P في [تحليل الفجوات لـ AZ-802](../../../docs/gap-analysis/az-802.md).
- القسم السابق [3.1.f](#topic-3.1.f) عن DDA، والقسم [3.1.i](#topic-3.1.i) عن الإتاحة العالية.
- Labs إضافية لهذا الموضوع: [WIN 04-04-05](../../../windows-server/04-infrastructure-services/04-hyper-v/labs/win-lab-04-04-05-hyperv-dda-gpu-partitioning-basics/README.md) (أساسي)، [WIN 04-04-08](../../../windows-server/04-infrastructure-services/04-hyper-v/labs/win-lab-04-04-08-hyperv-dda-gpu-p-operations/README.md) (متوسط)، [WIN 04-04-09](../../../windows-server/04-infrastructure-services/04-hyper-v/labs/win-lab-04-04-09-hyperv-host-guest-fault-hunt/README.md) (متقدم).

<a id="topic-3.1.h"></a>
### 3.1.h — إدارة نقاط الاستعادة للأجهزة الافتراضية (Manage VM checkpoints)

#### الشرح

**نقطة الاستعادة (Checkpoint)**، وكانت تسمى سابقاً Snapshot، تحفظ حالة الـ VM في لحظة معينة لتعود إليها لاحقاً. عند إنشائها يتوقف Hyper-V عن الكتابة على القرص الأصلي، وينشئ **قرصاً تفاضلياً (Differencing disk)** بامتداد **`.avhdx`** تُكتب فيه كل التغييرات اللاحقة. ويحفظ إعدادات الجهاز في ملف `.vmcx`، وفي النوع القياسي يحفظ الذاكرة والحالة في ملف `.vmrs`.

**النوعان:**

| النوع | ما يُحفظ | الآلية | الاستخدام |
|---|---|---|---|
| **Production** (الافتراضي) | الأقراص فقط، دون الذاكرة | **VSS** داخل ضيف Windows أو تجميد نظام الملفات في Linux، فتكون النقطة متسقة مع التطبيقات | مدعومة للإنتاج قبل تحديث أو تعديل |
| **Standard** | الأقراص + الذاكرة + حالة الأجهزة | Snapshot لحظية لكل شيء، بما فيه البرامج المفتوحة | مختبرات وتطوير؛ استعادة «اللحظة» كما هي |

عند **تطبيق (Apply)** نقطة إنتاجية يعود الجهاز **متوقفاً** كأنه أُطفئ بسلام في تلك اللحظة، ثم تشغّله. وعند تطبيق نقطة قياسية يعود إلى حالة التشغيل نفسها. خطر النقطة القياسية أنها تعيد الوقت والذاكرة كما كانا، فيعود تطبيق موزّع (قاعدة بيانات متكررة، عضو في نظام تكرار) إلى حالة قديمة لا يتوقعها شركاؤه.

**إعدادات نوع النقطة (CheckpointType):** `Production` (إنتاجية، ومع الفشل تُنشأ قياسية بدلاً منها)، و`ProductionOnly` (إنتاجية فقط، وإن فشل VSS تفشل العملية)، و`Standard`، و`Disabled`. في الـ Interface: **Settings ← Management ← Checkpoints** مع خانة «Create standard checkpoints if it's not possible to create a production checkpoint». وفي الشاشة نفسها **مسار ملفات النقاط (Checkpoint File Location)** وخيار **النقاط التلقائية (Automatic checkpoints)** التي تُنشأ عند تشغيل الجهاز؛ قيمتها الافتراضية تختلف بين Windows للـ Client (حيث تأتي مفعّلة) وWindows Server، فلا تعتمد على الافتراض وتحقق منها بـ `Get-VM | Select Name, AutomaticCheckpointsEnabled`. ولا يمكن تغيير **مسار ملفات النقاط** إلا إذا لم يكن للجهاز أي نقطة، ومساره الافتراضي `C:\ProgramData\Microsoft\Windows\Hyper-V\Snapshots`.

**العمليات:**
- **إنشاء:** `Checkpoint-VM -Name VM -SnapshotName 'اسم'`.
- **عرض:** `Get-VMCheckpoint` (وفي وحدة Hyper-V أسماء مستعارة تجعل checkpoint وsnapshot متبادلتين، مثل `Get-VMSnapshot`) يعرض الشجرة، فالنقاط تكوّن **شجرة**: من نقطة قديمة يمكن أن تتفرع فروع.
- **تطبيق:** `Restore-VMCheckpoint`؛ الـ Interface تعرض «Create Checkpoint and Apply» لحفظ الحالة الحالية قبل الرجوع.
- **حذف:** `Remove-VMCheckpoint` (مع `-IncludeAllChildCheckpoints` للفرع كله). الحذف **يدمج (Merge)** ملف AVHDX في أبيه تلقائياً، ويجري والجهاز يعمل (Live merge) منذ Windows Server 2012.
- **إعادة تسمية وتصدير:** `Rename-VMCheckpoint` و`Export-VMCheckpoint` الذي يصدّر الجهاز كما كان عند تلك النقطة إلى جهاز مستقل.

**قواعد ذهبية:**
- **النقطة ليست Backup.** إنها تعتمد على القرص الأصلي؛ إن تلف أو ضاع ضاعت كل النقاط. الـ Backup الحقيقي يكون بأداة مثل Windows Server Backup أو برنامج مخصص.
- **لا تحذف ملفات AVHDX يدوياً** من المستكشف؛ ستكسر سلسلة الأقراص. احذف النقاط من Hyper-V ليُدمج كل شيء.
- **السلاسل الطويلة تبطئ الأداء** لأن القراءة تمر عبر عدة أقراص تفاضلية، وتستهلك مساحة. والحد الأقصى في جدول حدود Hyper-V **50 نقطة** للجهاز، مع الاعتماد على المساحة المتاحة.
- **الـ Domain Controllers:** منذ Windows Server 2012 تحمي ميزة **VM-GenerationID** من مشكلة تراجع أرقام USN عند تطبيق نقطة على DC، لكن الاستعادة الصحيحة لـ AD تبقى بالـ Backup.

```mermaid
flowchart LR
    BASE["VM-APP01.vhdx<br/>(أصبح للقراءة فقط)"] --> C1["Before-Update.avhdx"]
    C1 --> C2["After-IIS.avhdx"]
    C2 --> NOW["الحالة الحالية<br/>(الكتابة هنا)"]
    C1 -. "Apply ثم فرع جديد" .-> ALT["فرع تجريبي"]
```

#### مثال عملي

```powershell
Set-VM -Name VM-APP01 -CheckpointType ProductionOnly -AutomaticCheckpointsEnabled $false `
       -SnapshotFileLocation 'D:\Hyper-V\Checkpoints'

Checkpoint-VM -Name VM-APP01 -SnapshotName 'Before-Update-2026-12'
Get-VMCheckpoint -VMName VM-APP01 | Select-Object Name, SnapshotType, CreationTime, ParentSnapshotName

# التحديث فشل: الرجوع
Restore-VMCheckpoint -VMName VM-APP01 -Name 'Before-Update-2026-12' -Confirm:$false
Start-VM -Name VM-APP01

# بعد نجاح التحديث لاحقاً: الحذف لدمج AVHDX
Remove-VMCheckpoint -VMName VM-APP01 -Name 'Before-Update-2026-12'
Get-VMHardDiskDrive -VMName VM-APP01 | Select-Object Path
```

مخرجات تمثيلية:

```text
Name                   SnapshotType CreationTime        ParentSnapshotName
----                   ------------ ------------        ------------------
Before-Update-2026-12  Production   12/22/2026 09:14:03

Path
----
D:\Hyper-V\VHDs\VM-APP01.vhdx
```

بعد الحذف يعود مسار القرص إلى `VM-APP01.vhdx` لا `VM-APP01_<GUID>.avhdx`، علامة على اكتمال الدمج.

#### الأخطاء الشائعة

- **اعتبار النقاط بديلاً عن الـ Backup.**
- **حذف ملفات `.avhdx` يدوياً** لتوفير المساحة.
- **ترك نقاط لأشهر** فتمتلئ وحدة التخزين ويتوقف الجهاز (Paused-Critical).
- **استخدام نقاط قياسية مع أحمال موزعة أو متكررة.**
- **الاعتماد على Production مع خيار الرجوع للقياسية** في بيئة تمنع القياسية؛ استخدم `ProductionOnly`.

#### استكشاف الأعطال

1. **فشل النقطة الإنتاجية:** تحقق من خدمة تكامل VSS (`Get-VMIntegrationService -Name VSS`) ومن كاتبي VSS داخل الضيف (`vssadmin list writers`).
2. **مساحة ممتلئة والجهاز في حالة Paused-Critical:** حرر مساحة أو انقل الملفات، ثم احذف النقاط غير اللازمة واترك الدمج يكتمل.
3. **دمج عالق:** راقب حالة الجهاز (`Get-VM | Select Name, Status`) وسجل `Hyper-V-VMMS-Admin`.
4. **سلسلة مكسورة بعد حذف يدوي:** فحص القرص بـ `Get-VHD` لمعرفة `ParentPath`، وإعادة ربط الأب بـ `Set-VHD -ParentPath` أو Edit Disk ← Reconnect إن وُجد الأب الصحيح.
5. **الجهاز بطيء:** عدد النقاط و`Get-VHD` لطول السلسلة.

#### نقاط مهمة للامتحان

- **Production** افتراضية: VSS، بلا ذاكرة، والجهاز يعود متوقفاً بعد التطبيق؛ **Standard** تحفظ الذاكرة.
- أنواع الإعداد: `Production` و`ProductionOnly` و`Standard` و`Disabled`.
- الحذف **يدمج** AVHDX تلقائياً وبلا توقف؛ لا تحذف الملفات يدوياً.
- الحد الأقصى **50** نقطة للجهاز؛ النقاط **ليست نسخاً احتياطية**.
- الأوامر: `Checkpoint-VM` و`Get-VMCheckpoint` (`Get-VMSnapshot`) و`Restore-VMCheckpoint` و`Remove-VMCheckpoint` و`Export-VMCheckpoint`.

#### أسئلة مراجعة

1. Policy الشركة تمنع أي نقطة تحفظ الذاكرة لأسباب امتثال. أي إعداد يضمن ذلك حتى لو فشل VSS؟
   <details><summary>الإجابة</summary>`Set-VM -CheckpointType ProductionOnly`؛ مع `Production` قد يرجع Hyper-V إلى نقطة قياسية عند فشل VSS.</details>
2. طبّقت نقطة إنتاجية على جهاز فعاد متوقفاً. هل هذا خلل؟
   <details><summary>الإجابة</summary>لا. النقطة الإنتاجية لا تحفظ الذاكرة، فيعود الجهاز كأنه أُطفئ بسلام لحظة النقطة، وتشغّله بعد ذلك.</details>
3. مسؤول حذف ملفات AVHDX قديمة لتوفير المساحة فلم يعد الجهاز يعمل. ما الخطأ وما الإجراء الصحيح؟
   <details><summary>الإجابة</summary>كسر سلسلة الأقراص التفاضلية. الصحيح حذف النقاط من Hyper-V (`Remove-VMCheckpoint`) ليُدمج كل ملف في أبيه.</details>
4. هل تكفي نقطة استعادة يومية لحماية Server ملفات من تعطل وحدة التخزين؟
   <details><summary>الإجابة</summary>لا. النقاط على وحدة التخزين نفسها وتعتمد على القرص الأصلي؛ تعطل الوحدة يذهب بالجهاز ونقاطه. يلزم Backup مستقل.</details>
5. تريد إنشاء جهاز مستقل للاختبار يطابق حالة جهاز الإنتاج قبل أسبوع حين أُخذت نقطة. ما الأمر؟
   <details><summary>الإجابة</summary>`Export-VMCheckpoint -VMName <vm> -Name <نقطة> -Path <مسار>` ثم استيراد النسخة كجهاز جديد (Import-VM مع نسخ ومعرّف جديد).</details>

#### اللابات وبنك الأسئلة

- [Lab 04-04-02: أساسيات Hyper-V — المحولات وVHDX والذاكرة وخدمات التكامل ونقاط الاستعادة](../../../windows-server/04-infrastructure-services/04-hyper-v/labs/win-lab-04-04-02-hyperv-vm-management-basics/README.md) — المستوى الأساسي.
- [Lab 01-01-02: الصورة الذهبية والنشر غير المراقب](../../../windows-server/01-fundamentals/01-installation-and-deployment/labs/win-lab-01-01-02-golden-image-unattend/README.md) — المستوى المتوسط.
- [Lab 04-04: Hyper-V المتداخل — VLAN والترحيل الحي وReplica](../../../windows-server/04-infrastructure-services/04-hyper-v/labs/win-lab-04-04-hyperv-vswitch-replica/README.md) — المستوى المتقدم.
- [Lab 01-01-03: التعافي من أعطال النشر](../../../windows-server/01-fundamentals/01-installation-and-deployment/labs/win-lab-01-01-03-deployment-fault-recovery/README.md) — المستوى المتقدم.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/az-802/3.1.h.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).
- [وحدة Windows Server 04-04: Hyper-V](../../../windows-server/04-infrastructure-services/04-hyper-v/README.md) (قسم Checkpoints)، و[وحدة الـ Backup والتعافي من الكوارث](../../../windows-server/05-security-and-troubleshooting/05-backup-and-disaster-recovery/README.md).

<a id="topic-3.1.i"></a>
### 3.1.i — تنفيذ الإتاحة العالية لأجهزة Hyper-V (Implement high availability for Hyper-V VMs)

#### الشرح

الإتاحة العالية (High availability) لـ VM تعني أن يستمر الجهاز في العمل، أو يعود سريعاً، إذا تعطل الـ Host الذي يحمله أو احتاج صيانة. الأداة الأساسية في Windows Server هي **الـ Failover Cluster** من Hyper-V Hosts تتشارك تخزيناً واحداً.

**المكونات:**
- **العقد (Nodes):** Hyper-V Hosts بنظام وإصدار متماثلين، أعضاء في الـ Domain عادة (وفي **Windows Server 2025** توجد **Hyper-V Clusters لمجموعات العمل (Hyper-V workgroup clusters)** التي لا تنضم عقدها إلى Active Directory مع إمكانية الترحيل الحي للأجهزة بينها)، بـ Virtual Switches تحمل **الأسماء نفسها** على كل العقد.
- **التخزين المشترك:** أقراص SAN عبر iSCSI أو Fibre Channel، أو **Storage Spaces Direct** من أقراص العقد المحلية، أو مشاركات SMB 3. تُحوَّل الأقراص في Hyper-V Clusters إلى **وحدات تخزين مشتركة للـ Cluster (Cluster Shared Volumes — CSV)** تظهر لكل العقد تحت `C:\ClusterStorage\VolumeN`، فيمكن لكل عقدة تشغيل أجهزة من الوحدة نفسها في الوقت نفسه.
- **الشاهد والنصاب (Witness & Quorum):** قرص شاهد أو مشاركة ملفات أو **Cloud Witness** في Azure Storage، لمنع انقسام الـ Cluster.
- **الشبكات:** شبكة إدارة، وشبكة للترحيل الحي، وشبكة تخزين، تُحدد أدوارها في الـ Cluster.
- **دور الـ VM (Virtual Machine role):** يُضاف الجهاز إلى الـ Cluster كدور، فتراقبه الـ Cluster وتنقله.

**طرق نقل الجهاز:**

| الطريقة | التوقف | ما ينتقل | متى |
|---|---|---|---|
| **الترحيل الحي (Live migration)** | لا توقف ملموساً | الذاكرة والحالة، والقرص يبقى على CSV | صيانة مخططة، Load Balancing |
| **الترحيل السريع (Quick migration)** | توقف قصير (حفظ ثم استعادة) | الحالة المحفوظة | حين لا يتوفر الترحيل الحي |
| **الـ Failover** | إعادة تشغيل الجهاز | لا شيء، يُشغَّل من القرص المشترك على عقدة أخرى | تعطل مفاجئ للعقدة |
| **ترحيل التخزين / Shared-nothing** | لا توقف | القرص (وأحياناً الجهاز كله) بين Hosts بلا Cluster | خارج الـ Cluster أو نقل التخزين |

**ضبط سلوك الـ Cluster للأجهزة:**
- **التصريف (Drain):** `Suspend-ClusterNode -Drain` ينقل كل الأدوار حياً قبل الصيانة، و`Resume-ClusterNode -Failback Immediate` يعيدها. وهذا ما تستخدمه **Cluster-Aware Updating** أثناء التحديث.
- **الأولوية (Priority):** High وMedium وLow وNo Auto Start تحدد ترتيب التشغيل بعد الفشل ومن يُزاح عند نقص الموارد.
- **المالكون المفضلون (Preferred owners)** و**منع التجاور (Anti-affinity)** عبر الخاصية `AntiAffinityClassNames` لإبعاد جهازين متكاملين (مثل DC01 وDC02) عن العقدة نفسها.
- **ترتيب تشغيل الأجهزة (VM start ordering):** مجموعات الأدوار (Cluster group sets) لتشغيل قاعدة البيانات قبل Server التطبيق.
- **موازنة العقد (Node fairness):** تنقل الـ Cluster أجهزة من العقد المزدحمة تلقائياً حسب إعداد `AutoBalancerMode`.
- **مرونة الحوسبة (Compute resiliency):** عند انقطاع قصير في تواصل عقدة، تدخل حالة **Isolated** وتستمر أجهزتها في العمل بلا مراقبة مدة افتراضها **240 ثانية** (`ResiliencyDefaultPeriod`)، بدل إعادة تشغيلها فوراً. والعقدة التي تتعطل مراراً (افتراضياً 3 مرات خلال ساعة) تدخل **الحجر (Quarantine)** لساعتين افتراضياً.
- **مراقبة الجهاز (VM monitoring):** `Add-ClusterVMMonitoredItem` يراقب خدمة داخل الضيف ويعيد تشغيل الجهاز أو نقله إن فشلت، مستفيداً من خدمة Heartbeat ([3.1.e](#topic-3.1.e)).

**خارج الـ Cluster:** الترحيل الحي بين Hosts مستقلين يحتاج تفعيل الترحيل على كل Host، واختيار المصادقة: **CredSSP** (يجب أن تكون مسجلاً على الـ Host المصدر) أو **Kerberos** (يتطلب **التفويض المقيد** لخدمتي `cifs` و`Microsoft Virtual System Migration Service` على كائنات الحواسيب). وخيارات الأداء: TCP/IP أو Compression أو SMB. وهذا ما يُسمى **Shared-nothing live migration** حين ينتقل القرص أيضاً.

**تكامل مع أقسام أخرى:** **Hyper-V Replica** ([3.1.n](#topic-3.1.n)) للتعافي من الكوارث بين المواقع (غير متزامن)، و**الـ Cluster داخل الضيوف (Guest clustering)** باستخدام قرص VHD Set مشترك ([3.1.j](#topic-3.1.j)) لحماية التطبيق نفسه لا الجهاز فقط.

```mermaid
flowchart TB
    subgraph CL["كتلة CLU-HV (File share witness)"]
        N1["HV01"] --- CSV[("CSV<br/>C:\ClusterStorage\Volume1")]
        N2["HV02"] --- CSV
    end
    VM["VM-APP01 (دور في الكتلة)"] -->|"Live migration عبر 10.0.120.0/24"| N2
    N1 -->|"تعطل مفاجئ"| F["Failover: إعادة تشغيل على HV02"]
```

#### مثال عملي

```powershell
# على كل عقدة
Install-WindowsFeature -Name Hyper-V, Failover-Clustering -IncludeManagementTools -Restart

# من عقدة واحدة
Test-Cluster -Node HV01, HV02
New-Cluster -Name CLU-HV -Node HV01, HV02 -StaticAddress 10.0.100.50
Set-ClusterQuorum -FileShareWitness '\\FS01.corp.example.com\Witness-CLU-HV'
Add-ClusterSharedVolume -Name 'Cluster Disk 1'

# جعل جهاز موجود على CSV عالي الإتاحة
Add-ClusterVirtualMachineRole -VMName VM-APP01
(Get-ClusterGroup -Name VM-APP01).Priority = 3000   # High
(Get-ClusterGroup -Name DC01).AntiAffinityClassNames = 'DomainControllers'
(Get-ClusterGroup -Name DC02).AntiAffinityClassNames = 'DomainControllers'

# صيانة HV01
Move-ClusterVirtualMachineRole -Name VM-APP01 -Node HV02 -MigrationType Live
Suspend-ClusterNode -Name HV01 -Drain
Resume-ClusterNode  -Name HV01 -Failback Immediate

Get-ClusterGroup | Select-Object Name, OwnerNode, State, Priority
Get-Cluster | Select-Object ResiliencyDefaultPeriod, QuarantineThreshold, QuarantineDuration
```

مخرجات تمثيلية:

```text
Name      OwnerNode State  Priority
----      --------- -----  --------
VM-APP01  HV02      Online     3000
DC01      HV02      Online     2000
DC02      HV01      Online     2000

ResiliencyDefaultPeriod QuarantineThreshold QuarantineDuration
----------------------- ------------------- ------------------
                    240                   3               7200
```

#### الأخطاء الشائعة

- **أسماء Virtual Switches مختلفة بين العقد**، فيفشل الترحيل أو يعمل الجهاز بلا شبكة.
- **تخزين الجهاز على قرص محلي ثم إضافته للـ Cluster**؛ يجب أن يكون على CSV أو SMB مشترك.
- **Kerberos بلا تفويض مقيد** في الترحيل خارج الـ Cluster.
- **عدم توافق المعالجات** بين العقد دون تفعيل توافق المعالج للترحيل.
- **وضع DCs أو عقد Cluster الضيوف على الـ Host نفسه** دون منع التجاور.

#### استكشاف الأعطال

1. `Test-Cluster` وتقرير التحقق قبل أي إعداد، وبعد كل تغيير في الـ Hardware أو الشبكة.
2. فشل الترحيل الحي: سجل `Microsoft-Windows-Hyper-V-VMMS-Admin`، وشبكة الترحيل (`Get-VMMigrationNetwork`، وإعدادات Live Migration في Failover Cluster Manager)، وتوافق المعالج (`Get-VMProcessor | fl CompatibilityForMigrationEnabled`).
3. جهاز في حالة Unmonitored أو عقدة Isolated أو Quarantined: `Get-ClusterNode | fl Name, State, StatusInformation`، و`Start-ClusterNode -ClearQuarantine` بعد إصلاح السبب.
4. `Get-ClusterLog -Destination C:\Temp -TimeSpan 30` للتحليل التفصيلي.
5. CSV في وضع **Redirected access**: افحص اتصال التخزين للعقدة (`Get-ClusterSharedVolumeState`).

#### نقاط مهمة للامتحان

- الإتاحة العالية = **الـ Failover Cluster + CSV + دور Virtual Machine**؛ الترحيل الحي بلا توقف، والفشل المفاجئ يعني إعادة تشغيل.
- `Suspend-ClusterNode -Drain` للصيانة، و`Move-ClusterVirtualMachineRole -MigrationType Live` لنقل جهاز.
- **Anti-affinity** بـ `AntiAffinityClassNames`، والأولوية High = 3000.
- **مرونة الحوسبة:** حالة Isolated لمدة 240 ثانية افتراضياً، والحجر بعد 3 أعطال في الساعة لمدة 7200 ثانية.
- خارج الـ Cluster: **CredSSP** أو **Kerberos مع تفويض مقيد** لـ `cifs` و`Microsoft Virtual System Migration Service`.

#### أسئلة مراجعة

1. تريد تحديث عقدة Hyper-V في Cluster دون توقف أي جهاز. ما الأمر المناسب قبل التحديث؟
   <details><summary>الإجابة</summary>`Suspend-ClusterNode -Name <node> -Drain`، فتنتقل الأجهزة حياً إلى العقد الأخرى، ثم `Resume-ClusterNode -Failback Immediate` بعد الصيانة (أو استخدام Cluster-Aware Updating).</details>
2. وحدتا تحكم بالـ Domain في الـ Cluster نفسها، وتريد ألا تعملا على عقدة واحدة إن أمكن. ما الإعداد؟
   <details><summary>الإجابة</summary>قيمة واحدة في `AntiAffinityClassNames` لمجموعتي الدور، فتتجنب الـ Cluster وضعهما على العقدة نفسها ما دامت هناك عقدة بديلة.</details>
3. انقطعت شبكة عقدة لمدة 30 ثانية ثم عادت. لماذا لم تُعد الـ Cluster تشغيل أجهزتها على عقدة أخرى؟
   <details><summary>الإجابة</summary>بسبب **مرونة الحوسبة**: دخلت العقدة حالة Isolated واستمرت أجهزتها بلا مراقبة ضمن فترة 240 ثانية الافتراضية، وعادت قبل انتهائها.</details>
4. ترحيل حي بين Hosts مستقلين يفشل حين يبدأه المسؤول من محطته، وينجح حين يدخل إلى الـ Host المصدر. ما السبب؟
   <details><summary>الإجابة</summary>المصادقة مضبوطة على CredSSP التي تتطلب تسجيل الدخول على المصدر. للتشغيل عن بعد استخدم Kerberos مع التفويض المقيد.</details>
5. ما الفرق بين الترحيل السريع والترحيل الحي من حيث أثره على المستخدمين؟
   <details><summary>الإجابة</summary>الترحيل السريع يحفظ حالة الجهاز ثم يستعيدها على العقدة الأخرى، فيحدث توقف قصير. الترحيل الحي ينسخ الذاكرة أثناء العمل ولا يُلاحظ فيه توقف.</details>

#### اللابات وبنك الأسئلة

- [Lab 04-05-02: أجهزة Hyper-V عالية الإتاحة على CSV مع Storage QoS](../../../windows-server/04-infrastructure-services/05-failover-clustering/labs/win-lab-04-05-02-cluster-hyperv-csv/README.md) — المستوى المتوسط.
- [Lab 04-04: Hyper-V المتداخل — VLAN والترحيل الحي وReplica](../../../windows-server/04-infrastructure-services/04-hyper-v/labs/win-lab-04-04-hyperv-vswitch-replica/README.md) — المستوى المتقدم (ترحيل حي Shared-nothing بـ Kerberos).
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/az-802/3.1.i.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).
- [وحدة Windows Server 04-05: Failover Clustering](../../../windows-server/04-infrastructure-services/05-failover-clustering/README.md)، و[وحدة 04-04: Hyper-V](../../../windows-server/04-infrastructure-services/04-hyper-v/README.md) (قسم Live migration).
- Labs إضافية لهذا الموضوع: [WIN 04-04-04](../../../windows-server/04-infrastructure-services/04-hyper-v/labs/win-lab-04-04-04-hyperv-adapter-teaming-replica-basics/README.md) (أساسي).

<a id="topic-3.1.j"></a>
### 3.1.j — إدارة الأقراص الصلبة الافتراضية في Hyper-V (Manage Hyper-V virtual hard disks)

#### الشرح

القرص الافتراضي ملف على تخزين الـ Host يراه الضيف قرصاً كاملاً. إدارته الصحيحة تؤثر في الأداء والسعة والقدرة على الـ Backup والإتاحة العالية.

**الصيغ (Formats):**

| الصيغة | الحد الأقصى | مزايا | الاستخدام |
|---|---|---|---|
| **VHD** | 2040 GB (قرابة 2 TB) | توافق مع منصات قديمة | نقل من/إلى أنظمة قديمة فقط |
| **VHDX** | **64 TB** | قطاعات منطقية 4 KB، سجل بيانات وصفية يحمي من التلف عند انقطاع الكهرباء، كتل أكبر، دعم TRIM/UNMAP لتحرير المساحة، بيانات وصفية مخصصة | الافتراضي لكل جديد |
| **VHDS (VHD Set)** | مثل VHDX | قرص مشترك لعدة أجهزة في **Cluster داخل الضيوف (Guest cluster)**، يدعم تغيير الحجم أثناء العمل والـ Backup من الـ Host وReplica | بديل «Shared VHDX» القديم منذ Windows Server 2016 |

**الأنواع (Types):**
- **ثابت الحجم (Fixed):** يُحجز الملف بكامل حجمه عند الإنشاء. أداء متوقع وتجزئة أقل، لكنه يستهلك المساحة فوراً ويستغرق وقتاً للإنشاء.
- **متوسع ديناميكياً (Dynamically expanding):** يبدأ صغيراً ويكبر مع الكتابة. يوفر المساحة، وأداء VHDX الديناميكي اليوم قريب جداً من الثابت، لكن خطره **الالتزام الزائد (Over-commitment)**: مجموع الأحجام القصوى أكبر من المساحة الفعلية، فإذا امتلأت الوحدة توقفت الأجهزة.
- **تفاضلي (Differencing):** قرص ابن مرتبط بقرص أب **للقراءة فقط**، ويكتب التغييرات فقط. مثالي لنشر عدة أجهزة من صورة ذهبية واحدة مجهزة بـ Sysprep، وهو الآلية نفسها التي تقوم عليها نقاط الاستعادة ([3.1.h](#topic-3.1.h)). أي تعديل للأب يكسر كل الأبناء.
- **الأقراص الممررة (Pass-through):** قرص فعلي offline على الـ Host يُعطى للضيف مباشرة. خيار قديم يفقد مزايا النقاط والنقل، ولا يُنصح به اليوم.

**الـ Domain Controllers:** الجيل الأول يقلع من **IDE** (وحدتان × جهازان) ويضيف **SCSI**؛ الجيل الثاني **SCSI فقط** ويقلع منه. لكل جهاز حتى 4 وحدات SCSI × 64 قرصاً = 256 قرصاً. أقراص SCSI تُضاف وتُزال **أثناء التشغيل (Hot-add/remove)**، أما IDE فلا.

**العمليات (معالج Edit Virtual Hard Disk وأوامر وحدة Hyper-V):**
- **Compact** (`Optimize-VHD`): يصغّر ملف القرص الديناميكي أو التفاضلي بإزالة الكتل الفارغة؛ الوضع `Full` يحتاج القرص مفصولاً أو مركباً للقراءة فقط.
- **Convert** (`Convert-VHD`): بين VHD وVHDX، أو بين ثابت وديناميكي؛ ينشئ ملفاً جديداً والقرص غير مستخدم.
- **Expand** (`Resize-VHD`): تكبير القرص، ويُنفّذ **أثناء العمل لقرص VHDX على وحدة SCSI**، ثم تُمدَّد القسمة داخل الضيف.
- **Shrink**: لـ VHDX فقط، وفقط إلى حدود المساحة غير المقسّمة في نهاية القرص (لذلك صغّر القسمة داخل الضيف أولاً).
- **Merge** (`Merge-VHD`): دمج قرص تفاضلي في أبيه أو في قرص جديد.
- **Reconnect** (`Set-VHD -ParentPath`): إصلاح ارتباط ابن بأبيه بعد نقل الأب.
- **Inspect / Test** (`Get-VHD`, `Test-VHD`): معرفة النوع والحجم الفعلي والأب وحالة السلامة.
- **Mount** (`Mount-VHD` / `Dismount-VHD`): تركيب ملف القرص على الـ Host لقراءته أو حقن ملفات فيه.

**ضبط الأداء:** حدود **Storage QoS** للقرص (`Set-VMHardDiskDrive -MinimumIOPS -MaximumIOPS`) وتُحسب بوحدات طبيعية حجمها 8 KB. ولأقراص Linux يُنصح بحجم كتلة 1 MB عند إنشاء VHDX ديناميكي (`-BlockSizeBytes 1MB`) بدل الافتراضي 32 MB. وضع ملفات الأقراص على **ReFS** يسرّع إنشاء الأقراص الثابتة ودمج النقاط بفضل عمليات الكتل المعتمدة على البيانات الوصفية.

```mermaid
flowchart TB
    P["WS2025-Parent.vhdx<br/>(Sysprep، للقراءة فقط)"] --> A["VM-APP01.vhdx (تفاضلي)"]
    P --> B["VM-APP02.vhdx (تفاضلي)"]
    A --> C["VM-APP01_xxxx.avhdx<br/>(نقطة استعادة)"]
```

#### مثال عملي

```powershell
# قرص بيانات ثابت 100 GB يُضاف أثناء التشغيل على SCSI
New-VHD -Path 'D:\Hyper-V\VHDs\VM-APP01-Data.vhdx' -SizeBytes 100GB -Fixed
Add-VMHardDiskDrive -VMName VM-APP01 -ControllerType SCSI -Path 'D:\Hyper-V\VHDs\VM-APP01-Data.vhdx'

# جهاز جديد من صورة ذهبية بقرص تفاضلي
New-VHD -Path 'D:\Hyper-V\VHDs\VM-APP02.vhdx' -ParentPath 'D:\Hyper-V\VHDs\WS2025-Parent.vhdx' -Differencing

# تكبير قرص النظام أثناء التشغيل ثم تمديد القسمة داخل الضيف
Resize-VHD -Path 'D:\Hyper-V\VHDs\VM-APP01.vhdx' -SizeBytes 200GB
$cred = Get-Credential -UserName 'CORP\adm-hyperv' -Message 'Guest credentials'
Invoke-Command -VMName VM-APP01 -Credential $cred -ScriptBlock {
    $max = (Get-PartitionSupportedSize -DriveLetter C).SizeMax
    Resize-Partition -DriveLetter C -Size $max
}

# تحويل قرص VHD قديم (الجهاز متوقف)
Convert-VHD -Path 'D:\Old\LEGACY01.vhd' -DestinationPath 'D:\Hyper-V\VHDs\LEGACY01.vhdx' -VHDType Dynamic

Get-VHD -Path 'D:\Hyper-V\VHDs\VM-APP02.vhdx' | Select-Object VhdFormat, VhdType, FileSize, Size, ParentPath
```

مخرجات تمثيلية:

```text
VhdFormat VhdType      FileSize       Size ParentPath
--------- -------      --------       ---- ----------
VHDX      Differencing 4194304  64424509440 D:\Hyper-V\VHDs\WS2025-Parent.vhdx
```

`FileSize` هو حجم الملف الفعلي على القرص (4 MB لابن جديد)، و`Size` هو الحجم الذي يراه الضيف (60 GB).

#### الأخطاء الشائعة

- **تعديل القرص الأب أو تشغيله كجهاز** فتنكسر كل الأقراص التفاضلية المبنية عليه.
- **توقع تكبير قرص على IDE أو بصيغة VHD أثناء التشغيل.** التكبير الحي لـ VHDX على SCSI.
- **نسيان تمديد القسمة داخل الضيف** بعد `Resize-VHD`.
- **التزام زائد بالأقراص الديناميكية** دون مراقبة المساحة الحرة على الـ Host.
- **محاولة تصغير قرص دون تصغير القسمة داخل الضيف أولاً.**
- **استخدام VHD لأحجام فوق 2040 GB.**

#### استكشاف الأعطال

1. جهاز لا يقلع بعد نقل الملفات: `Get-VHD` يكشف `ParentPath` قديماً؛ أصلحه بـ `Set-VHD -Path <ابن> -ParentPath <الأب الجديد>`.
2. شك في تلف ملف القرص: `Test-VHD -Path <ملف>`.
3. أجهزة في حالة Paused-Critical: امتلاء وحدة التخزين؛ تحقق بـ `Get-Volume` وحرر مساحة أو انقل الأقراص بـ `Move-VMStorage`.
4. فشل `Resize-VHD`: تحقق من الصيغة ونوع الوحدة ووجود نقاط استعادة على القرص (لا يمكن تكبير قرص له نقاط).
5. أداء ضعيف: وجود سلسلة تفاضلية طويلة، أو حدود Storage QoS، أو تخزين بطيء.

#### نقاط مهمة للامتحان

- VHD حتى **2040 GB**، VHDX حتى **64 TB** مع حماية من التلف وقطاعات 4 KB؛ **VHDS** للأقراص المشتركة في Clusters الضيوف.
- الأنواع: ثابت، ديناميكي، تفاضلي (الأب للقراءة فقط).
- التكبير الحي: **VHDX على SCSI**؛ التصغير لـ VHDX فقط وإلى المساحة غير المقسّمة.
- الجيل الثاني يقلع من SCSI؛ حتى 4 × 64 = 256 قرص SCSI للجهاز.
- الأوامر: `New-VHD` و`Convert-VHD` و`Resize-VHD` و`Optimize-VHD` و`Merge-VHD` و`Set-VHD -ParentPath` و`Add-VMHardDiskDrive`.

#### أسئلة مراجعة

1. تحتاج قرصاً مشتركاً لـ SQL Cluster من جهازين افتراضيين على Windows Server 2025. أي صيغة تختار؟
   <details><summary>الإجابة</summary>**VHD Set (.vhds)**، لأنه البديل الحديث للـ Shared VHDX ويدعم تغيير الحجم أثناء العمل والـ Backup من الـ Host.</details>
2. قرص بيانات VHDX على وحدة IDE في جهاز من الجيل الأول، ويجب تكبيره دون توقف. ما المشكلة؟
   <details><summary>الإجابة</summary>التكبير الحي يتطلب أن يكون القرص على وحدة SCSI. يلزم إيقاف الجهاز، أو نقل القرص إلى SCSI مستقبلاً.</details>
3. بعد `Resize-VHD` إلى 200 GB ما زال الضيف يعرض C: بحجم 120 GB. لماذا؟
   <details><summary>الإجابة</summary>تكبير الملف يضيف مساحة غير مقسّمة فقط؛ يجب تمديد القسمة داخل الضيف بـ `Resize-Partition` أو Disk Management.</details>
4. نقلت مجلد الصورة الذهبية إلى قرص آخر فتوقفت عشرة أجهزة عن الإقلاع. كيف تصلحها دون إعادة بنائها؟
   <details><summary>الإجابة</summary>إعادة ربط كل قرص تفاضلي بالأب في مساره الجديد: `Set-VHD -Path <ابن> -ParentPath <الأب>` أو Edit Disk ← Reconnect.</details>
5. لماذا يُعد القرص التفاضلي خياراً سيئاً لـ Server إنتاج طويل العمر يكتب كثيراً؟
   <details><summary>الإجابة</summary>لأنه يعتمد على أب مشترك قد يصبح نقطة فشل واحدة، وتتراكم كتاباته في ملف يكبر بلا حدود، والأداء والإدارة أصعب. الأفضل دمجه أو استخدام قرص مستقل.</details>

#### اللابات وبنك الأسئلة

- [Lab 04-04-02: أساسيات Hyper-V — المحولات وVHDX والذاكرة وخدمات التكامل ونقاط الاستعادة](../../../windows-server/04-infrastructure-services/04-hyper-v/labs/win-lab-04-04-02-hyperv-vm-management-basics/README.md) — المستوى الأساسي (أقراص تفاضلية، تحويل وتكبير).
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/az-802/3.1.j.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).
- [وحدة Windows Server 04-04: Hyper-V](../../../windows-server/04-infrastructure-services/04-hyper-v/README.md)، و[وحدة iSCSI والتخزين](../../../windows-server/04-infrastructure-services/03-iscsi-storage/README.md) لسياق التخزين المشترك.
- Labs إضافية لهذا الموضوع: [WIN 04-04-07](../../../windows-server/04-infrastructure-services/04-hyper-v/labs/win-lab-04-04-07-hyperv-vhd-management-replica/README.md) (متوسط)، [WIN 04-04-09](../../../windows-server/04-infrastructure-services/04-hyper-v/labs/win-lab-04-04-09-hyperv-host-guest-fault-hunt/README.md) (متقدم).

<a id="topic-3.1.k"></a>
### 3.1.k — ضبط محول الشبكة في Hyper-V (Configure Hyper-V network adapter)

#### الشرح

بطاقة الشبكة الافتراضية (vNIC) هي «الـ Port» الذي يصل الـ VM بالـ Virtual Switch ([3.1.m](#topic-3.1.m)). وكثير من Policies الأمان والأداء تُضبط على مستوى هذه البطاقة لا على المحول.

**نوعا البطاقة:**
- **Network Adapter (تركيبية Synthetic):** تعمل عبر VMBus بأعلى أداء، وتحتاج برامج التكامل في الضيف. وفي الجيل الثاني تدعم **الإقلاع من الشبكة (PXE)**.
- **Legacy Network Adapter (محاكاة Emulated):** في **الجيل الأول فقط**، تحاكي بطاقة قديمة، أداؤها ضعيف، وتُستخدم للإقلاع من الشبكة في الجيل الأول أو لأنظمة بلا برامج تكامل.

**الإضافة أثناء التشغيل:** يمكن إضافة بطاقات تركيبية وإزالتها لأجهزة الجيل الثاني أثناء العمل (ضيوف Windows 10 / Server 2016 فما بعد). والحد الأعلى لعدد البطاقات حسب جدول حدود Hyper-V على Hosts 2019 و2022 و2025: **64 بطاقة قياسية للجيل الثاني**، و**8 قياسية + 4 Legacy للجيل الأول** (وعلى 2016 كان الجيل الثاني 8 فقط؛ رفع الحد إلى 64 يحتاج إصدار إعدادات 8.3 فأعلى).

**الإعدادات الرئيسية (Settings ← Network Adapter):**
- **Virtual switch:** المحول المتصل به، أو Not connected.
- **VLAN ID:** وضع Access بمعرف واحد، أو Trunk بقائمة (من PowerShell فقط بـ `Set-VMNetworkAdapterVlan`)، أو Untagged.
- **Bandwidth Management:** حد أدنى وحد أقصى. الحد الأقصى بـ `-MaximumBandwidth` (بت في الثانية). والحد الأدنى إما **وزن (Weight)** نسبي 0–100 أو **قيمة مطلقة (Absolute)** حسب **وضع المحول** الذي حُدّد عند إنشائه.

**Hardware Acceleration:**
- **Virtual Machine Queue (VMQ):** توزيع حركة الأجهزة على Queues وأنوية مختلفة في البطاقة الفعلية.
- **IPsec task offloading:** نقل حسابات IPsec إلى البطاقة الفعلية.
- **SR-IOV:** تجاوز الـ Virtual Switch وربط الضيف بوظيفة افتراضية في البطاقة الفعلية لأقل زمن استجابة. يتطلب بطاقة ووحدة أم تدعمانه، ومحولاً أُنشئ مع `-EnableIov $true`.

**Advanced Features:**
- **MAC address:** ديناميكي من مجموعة الـ Host (Set-VMHost -MacAddressMinimum/-Maximum) أو ثابت. الثابت ضروري لبعض الـ Licenses ولـ NLB، ويُفضَّل للأجهزة التي تتنقل بين الـ Hosts.
- **MAC address spoofing:** السماح للضيف بإرسال Frames بعناوين MAC غير عنوانه، لازم للـ Hosts المتداخلة ([3.1.c](#topic-3.1.c)) وبعض أجهزة الشبكة الافتراضية.
- **DHCP guard:** يُسقط رسائل عروض DHCP الصادرة من الضيف، فيمنع DHCP Server مزيفاً.
- **Router guard:** يُسقط إعلانات الموجّه وإعادات التوجيه (Router Advertisement/Redirect) من الضيف.
- **Protected network:** في الـ Cluster، إذا انقطعت شبكة الجهاز على عقدة، تنقله الـ Cluster إلى عقدة سليمة. مفعّل افتراضياً.
- **Port mirroring:** وضع **Source** لبطاقة مراقبة ووضع **Destination** لبطاقة جهاز التحليل على المحول نفسه.
- **NIC Teaming:** السماح للضيف بضم بطاقاته في فريق داخله ([3.1.l](#topic-3.1.l)).
- **Device naming:** يُظهر اسم البطاقة المحدد في Hyper-V داخل الضيف (للجيل الثاني)، فيسهل ربط كل vNIC بدورها.

وتوجد Policies أعمق من PowerShell فقط مثل **قوائم التحكم بالـ Ports (Port ACLs)** بـ `Add-VMNetworkAdapterAcl` و`Add-VMNetworkAdapterExtendedAcl`، وأوزان VMQ وSR-IOV.

**بطاقات الـ Host (Management OS vNICs):** الـ Host نفسه يملك بطاقات افتراضية على المحول عند `-AllowManagementOS`، وتُضاف المزيد بـ `Add-VMNetworkAdapter -ManagementOS -Name … -SwitchName …` لتخصيص بطاقة لكل نوع حركة (إدارة، ترحيل حي، تخزين، Cluster) مع VLAN ونطاق لكل منها.

#### مثال عملي

Server ويب في VLAN 10 بحماية من DHCP والموجهات المزيفة، وحد أقصى 2 Gbps، وجهاز تحليل يستقبل نسخة من حركته.

```powershell
Add-VMNetworkAdapter -VMName VM-WEB01 -SwitchName 'SET-EXT' -Name 'Frontend' -DeviceNaming On
Set-VMNetworkAdapterVlan -VMName VM-WEB01 -VMNetworkAdapterName 'Frontend' -Access -VlanId 10
Set-VMNetworkAdapter -VMName VM-WEB01 -Name 'Frontend' -DhcpGuard On -RouterGuard On `
    -MaximumBandwidth 2000000000 -MinimumBandwidthWeight 20 -PortMirroring Source -StaticMacAddress '00155D640A10'
Set-VMNetworkAdapter -VMName VM-IDS01 -PortMirroring Destination

# منع الضيف من الوصول إلى شبكة الإدارة
Add-VMNetworkAdapterAcl -VMName VM-WEB01 -VMNetworkAdapterName 'Frontend' -RemoteIPAddress 10.0.100.0/24 -Direction Both -Action Deny

Get-VMNetworkAdapter -VMName VM-WEB01 | Format-List Name, SwitchName, MacAddress, DhcpGuard, RouterGuard, PortMirroringMode, BandwidthSetting
Get-VMNetworkAdapterVlan -VMName VM-WEB01
```

مخرجات تمثيلية:

```text
Name              : Frontend
SwitchName        : SET-EXT
MacAddress        : 00155D640A10
DhcpGuard         : On
RouterGuard       : On
PortMirroringMode : Source
BandwidthSetting  : VMNetworkAdapterBandwidthSetting

VMName   VMNetworkAdapterName Mode   VlanList
------   -------------------- ----   --------
VM-WEB01 Frontend             Access 10
```

**حساب النطاق بالأوزان:** محول على بطاقتين 10 Gbps بوضع Weight، وبطاقات الـ Host: ترحيل حي وزن 40، وتخزين 30، والأجهزة 20، والإدارة 10. عند الازدحام الكامل يحصل الترحيل الحي على حد أدنى يقارب 40% من سعة الـ Link الذي يحمله (قرابة 4 Gbps على Link 10 Gbps)، والتخزين 3 Gbps، والأجهزة 2 Gbps، والإدارة 1 Gbps. وعندما لا يوجد ازدحام يستعمل أي منها السعة المتاحة كلها حتى حده الأقصى.

| الإعداد | يحمي من / يفيد في | الأمر |
|---|---|---|
| DHCP guard | DHCP Server مزيف في ضيف | `-DhcpGuard On` |
| Router guard | إعلانات موجّه مزيفة | `-RouterGuard On` |
| MAC spoofing | لازم للمتداخل وأجهزة الشبكة | `-MacAddressSpoofing On` |
| Port mirroring | التحليل وأنظمة كشف التسلل | `-PortMirroring Source/Destination` |
| Bandwidth | الـ Neighbor المزعج | `-MaximumBandwidth`، `-MinimumBandwidthWeight` |

#### الأخطاء الشائعة

- **ضبط `-MinimumBandwidthWeight` على محول أُنشئ بوضع Absolute** (أو العكس)؛ وضع المحول لا يتغير بعد الإنشاء.
- **كتابة الحد الأقصى بالميغابت بدل البت في الثانية.**
- **ضبط VLAN على الضيف بينما Port المحول الفعلي ليس Trunk** يحمل تلك الـ VLAN.
- **Port mirroring بين محولين مختلفين.** المصدر والوجهة على المحول نفسه.
- **عناوين MAC ديناميكية مكررة** بعد استيراد أجهزة أو استنساخ Hosts بالمدى نفسه.
- **إضافة Legacy Network Adapter لجهاز من الجيل الثاني.** غير موجود فيه.

#### استكشاف الأعطال

1. `Get-VMNetworkAdapter -VMName <vm> | fl *` للحالة والمحول والـ MAC وأي حراسة مفعلة.
2. `Get-VMNetworkAdapterVlan` مقارنة بإعدادات Port المحول الفعلي.
3. ضيف لا يحصل على عنوان من DHCP: هل DHCP Server نفسه VM عليه DHCP guard؟
4. داخل الضيف: `Get-NetAdapterAdvancedProperty -DisplayName 'Hyper-V Network Adapter Name'` لربط البطاقة باسمها عند تفعيل Device naming.
5. أداء ضعيف: `Get-NetAdapterVmq` و`Get-VMNetworkAdapter | select VmqWeight, IovWeight, Status`، وحالة SR-IOV (`Get-VMSwitch | fl IovEnabled, IovSupport, IovSupportReasons`).

#### نقاط مهمة للامتحان

- Legacy adapter في **الجيل الأول فقط**؛ الجيل الثاني يقلع PXE من البطاقة التركيبية.
- **DHCP guard** و**Router guard** لمنع الـ Servers والموجهات المزيفة؛ **MAC spoofing** للمتداخل.
- **Port mirroring:** Source وDestination على **المحول نفسه**.
- الحد الأدنى للنطاق **Weight أو Absolute** حسب وضع المحول عند إنشائه؛ الحد الأقصى بالبت في الثانية.
- **Protected network** في الـ Cluster ينقل الجهاز عند انقطاع شبكته، و**SR-IOV** يحتاج محولاً أُنشئ مع `-EnableIov`.

#### أسئلة مراجعة

1. مطوّر شغّل DHCP Server تجريبياً في جهازه الافتراضي فبدأت أجهزة الإنتاج تأخذ عناوين خاطئة. ما الإعداد الذي يمنع ذلك مستقبلاً؟
   <details><summary>الإجابة</summary>`Set-VMNetworkAdapter -VMName <vm> -DhcpGuard On` على أجهزة غير مخولة بتقديم DHCP، فتُسقط عروض DHCP الصادرة منها.</details>
2. تريد إرسال نسخة من حركة VM-WEB01 إلى جهاز IDS على الـ Host نفسه. ما الإعدادان؟
   <details><summary>الإجابة</summary>`-PortMirroring Source` على بطاقة VM-WEB01، و`-PortMirroring Destination` على بطاقة جهاز IDS، والبطاقتان على الـ Virtual Switch نفسه.</details>
3. جهاز من الجيل الأول يجب أن يقلع من PXE Server قديم. أي نوع بطاقة يلزم؟
   <details><summary>الإجابة</summary>Legacy Network Adapter، لأن البطاقة التركيبية في الجيل الأول لا تدعم الإقلاع من الشبكة.</details>
4. `Set-VMNetworkAdapter -MinimumBandwidthWeight 30` يفشل على محول موجود. ما السبب الأرجح؟
   <details><summary>الإجابة</summary>المحول أُنشئ بوضع `Absolute` أو `None` للحد الأدنى، والوضع لا يتغير بعد الإنشاء؛ يلزم إنشاء محول بـ `-MinimumBandwidthMode Weight`.</details>
5. في Hyper-V Cluster فُصل Cable شبكة الأجهزة عن عقدة واحدة، فانتقلت أجهزتها تلقائياً. أي ميزة فعلت ذلك؟
   <details><summary>الإجابة</summary>**Protected network** على بطاقة الجهاز، وهي مفعلة افتراضياً، فتنقل الـ Cluster الجهاز حين تنقطع شبكته على العقدة.</details>

#### اللابات وبنك الأسئلة

- [Lab 04-04-03: شبكة Hyper-V Host — SET وبطاقات Tagged والنطاق الترددي](../../../windows-server/04-infrastructure-services/04-hyper-v/labs/win-lab-04-04-03-hyperv-set-teaming-and-qos/README.md) — المستوى المتوسط (VLAN والحراسة وACL والحدود).
- [Lab 04-04: Hyper-V المتداخل — VLAN والترحيل الحي وReplica](../../../windows-server/04-infrastructure-services/04-hyper-v/labs/win-lab-04-04-hyperv-vswitch-replica/README.md) — المستوى المتقدم (بطاقات Trunk).
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/az-802/3.1.k.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).
- [وحدة Windows Server 04-04: Hyper-V](../../../windows-server/04-infrastructure-services/04-hyper-v/README.md) (أقسام Virtual switches وVLAN tagging).
- Labs إضافية لهذا الموضوع: [WIN 04-04-04](../../../windows-server/04-infrastructure-services/04-hyper-v/labs/win-lab-04-04-04-hyperv-adapter-teaming-replica-basics/README.md) (أساسي).

<a id="topic-3.1.l"></a>
### 3.1.l — ضبط فرق بطاقات الشبكة على مضيف Hyper-V وداخل الجهاز الافتراضي (Configure network interface card (NIC) teaming on the Hyper-V host and VM)

#### الشرح

**فريق بطاقات الشبكة (NIC teaming)** يجمع عدة بطاقات فعلية في وحدة منطقية واحدة لغرضين: **تحمل الأعطال (Failover)** إذا تعطلت بطاقة أو Cable أو Port محول، و**تجميع النطاق (Bandwidth aggregation)** بتوزيع الحركة على البطاقات. ويطلب المخطط مستويين: الـ Host والـ VM.

**على الـ Host: تقنيتان**

**1. Switch Embedded Teaming (SET):** الفريق مدمج **داخل محول Hyper-V الافتراضي** نفسه، ويُنشأ مع المحول: `New-VMSwitch -NetAdapterName NIC1,NIC2 -EnableEmbeddedTeaming $true`. خصائصه:
- من **1 إلى 8** بطاقات فعلية، ويُشترط تماثلها (المصنّع والطراز وبرنامج التشغيل والسرعة).
- وضع **Switch Independent** فقط: لا يحتاج إعداداً على المحول الفعلي، ولا يدعم LACP ولا Static.
- خوارزميات التوزيع: **Hyper-V Port** (كل vNIC مرتبطة ببطاقة فعلية) أو **Dynamic**؛ ويُعد Hyper-V Port الخيار الموصى به في الإصدارات الحديثة. تُغيَّر بـ `Set-VMSwitchTeam -LoadBalancingAlgorithm`.
- لا يدعم بطاقة احتياطية (Standby)؛ كل البطاقات نشطة.
- يدعم **RDMA** (SMB Direct) على بطاقات الـ Host الافتراضية، وVMQ وvRSS، وهو **الخيار الوحيد** مع Software Defined Networking وAzure Local والـ Clusters المتقاربة (Converged).
- إدارة الأعضاء: `Add-VMSwitchTeamMember` و`Remove-VMSwitchTeamMember` و`Get-VMSwitchTeam`، وربط بطاقة Host افتراضية ببطاقة فعلية بعينها (مهم لـ RDMA) بـ `Set-VMNetworkAdapterTeamMapping`.

**2. فريق LBFO التقليدي (Windows Server NIC Teaming):** يُنشأ في نظام التشغيل (`New-NetLbfoTeam` أو Server Manager ← NIC Teaming). خصائصه: حتى 32 بطاقة، ويمكن أن تكون مختلفة؛ أوضاع **Switch Independent** و**Static Teaming** و**LACP** (الأخيران يحتاجان إعداداً على المحول الفعلي)؛ خوارزميات **Address Hash** و**Hyper-V Port** و**Dynamic** (الافتراضية)؛ ويدعم بطاقة احتياطية في وضع Switch Independent، وInterfaces فريق بـ VLAN.
**مهم:** ربط محول Hyper-V بفريق LBFO **مُهمل (Deprecated)** منذ Windows Server 2022، فلا تعرضه الـ GUI، ولا يقبله `New-VMSwitch` إلا بتجاوز صريح (المعامل `-AllowNetLbfoTeams $true`)، والتوجيه الرسمي استخدام SET. يبقى LBFO مناسباً لـ Servers بلا Hyper-V أو لبطاقات غير متماثلة لا تُستخدم مع Virtual Switch.

**داخل الـ VM (Guest NIC teaming):** الحالة النموذجية جهاز يحتاج تحمل عطل بطاقة على Host ليس فيه فريق، أو جهاز يستخدم **SR-IOV** (لأن SR-IOV يتجاوز فريق الـ Host). الشروط:
1. بطاقتان افتراضيتان في الجهاز، كل منهما على **محول خارجي مختلف** مرتبط ببطاقة فعلية مختلفة (وإلا لا معنى للتكرار).
2. السماح بذلك على الـ Host: `Set-VMNetworkAdapter -VMName <vm> -AllowTeaming On` (Advanced Features ← NIC Teaming).
3. داخل ضيف Windows: فريق LBFO بوضع **Switch Independent** (الوضع المدعوم داخل الأجهزة)، وعادة بخوارزمية Address Hash.
وSET نفسه لا يُستخدم داخل الـ VMs.

| المعيار | SET | LBFO على الـ Host | فريق داخل الضيف |
|---|---|---|---|
| مكان الإنشاء | داخل محول Hyper-V | نظام الـ Host | نظام الضيف |
| عدد البطاقات | 1–8 متماثلة | حتى 32، قد تختلف | بطاقتان افتراضيتان نموذجياً |
| الأوضاع | Switch Independent فقط | SI وStatic وLACP | Switch Independent |
| RDMA / SDN | نعم | لا | لا |
| مع محول Hyper-V | الموصى به | مُهمل | — |

```mermaid
flowchart TB
    subgraph Host["HV01"]
        P1["NIC1 25GbE"] --> SET["SET-EXT (Switch Embedded Teaming)"]
        P2["NIC2 25GbE"] --> SET
        SET --> M["vEthernet Mgmt VLAN 100"]
        SET --> LM["vEthernet LM VLAN 120 (RDMA)"]
        SET --> VM["VMs"]
    end
```

#### مثال عملي

```powershell
# محول متقارب مع SET على بطاقتين
New-VMSwitch -Name 'SET-EXT' -NetAdapterName 'NIC1','NIC2' -EnableEmbeddedTeaming $true `
    -AllowManagementOS $false -MinimumBandwidthMode Weight
Set-VMSwitchTeam -Name 'SET-EXT' -LoadBalancingAlgorithm HyperVPort

Add-VMNetworkAdapter -ManagementOS -Name 'Mgmt' -SwitchName 'SET-EXT'
Add-VMNetworkAdapter -ManagementOS -Name 'LM'   -SwitchName 'SET-EXT'
Set-VMNetworkAdapterVlan -ManagementOS -VMNetworkAdapterName 'Mgmt' -Access -VlanId 100
Set-VMNetworkAdapterVlan -ManagementOS -VMNetworkAdapterName 'LM'   -Access -VlanId 120
Set-VMNetworkAdapterTeamMapping -ManagementOS -VMNetworkAdapterName 'LM' -PhysicalNetAdapterName 'NIC1'

Get-VMSwitchTeam -Name 'SET-EXT' | Format-List Name, NetAdapterInterfaceDescription, TeamingMode, LoadBalancingAlgorithm

# فريق داخل الضيف: على المضيف أولاً
Set-VMNetworkAdapter -VMName VM-APP01 -AllowTeaming On
# ثم داخل الضيف
$cred = Get-Credential -UserName 'CORP\adm-hyperv' -Message 'Guest credentials'
Invoke-Command -VMName VM-APP01 -Credential $cred -ScriptBlock {
    New-NetLbfoTeam -Name 'GuestTeam' -TeamMembers 'Ethernet','Ethernet 2' `
        -TeamingMode SwitchIndependent -LoadBalancingAlgorithm TransportPorts -Confirm:$false
}
```

مخرجات تمثيلية:

```text
Name                           : SET-EXT
NetAdapterInterfaceDescription : {Vendor 25GbE Adapter, Vendor 25GbE Adapter #2}
TeamingMode                    : SwitchIndependent
LoadBalancingAlgorithm         : HyperVPort
```

(`TransportPorts` هي إحدى قيم Address Hash في `New-NetLbfoTeam`.)

#### الأخطاء الشائعة

- **ضبط LACP على المحول الفعلي لـ SET Ports.** SET وضع Switch Independent فقط.
- **بطاقات غير متماثلة في SET.**
- **إنشاء فريق LBFO ثم ربط محول Hyper-V به** في Windows Server 2022/2025.
- **فريق داخل الضيف ببطاقتين على المحول نفسه** فلا يحمي من شيء.
- **نسيان `-AllowTeaming On`** فيسقط الفريق داخل الضيف عند تعطل عضو.
- **محاولة تحويل محول موجود إلى SET** بدل إنشائه بـ `-EnableEmbeddedTeaming`.

#### استكشاف الأعطال

1. `Get-VMSwitchTeam` لمعرفة الأعضاء والخوارزمية، و`Get-NetAdapter` لحالة كل بطاقة فعلية.
2. `Get-VMNetworkAdapterTeamMapping -ManagementOS` للتحقق من ربط بطاقات RDMA.
3. اختبر التحمل بتعطيل بطاقة: `Disable-NetAdapter NIC1` ثم ping مستمر، ثم أعدها.
4. لفريق LBFO: `Get-NetLbfoTeam` و`Get-NetLbfoTeamMember` (الحالة Active أو Failed).
5. حركة لا تتوزع: مع Hyper-V Port كل vNIC تستخدم بطاقة واحدة، فلا يتجاوز جهاز واحد سرعة بطاقة واحدة؛ هذا سلوك متوقع.

#### نقاط مهمة للامتحان

- **SET:** داخل المحول، 1–8 بطاقات متماثلة، **Switch Independent فقط**، Hyper-V Port أو Dynamic، يدعم **RDMA** وSDN.
- يُنشأ بـ `New-VMSwitch -EnableEmbeddedTeaming $true`، ويُدار بـ `Set-VMSwitchTeam` و`Add-/Remove-VMSwitchTeamMember`.
- ربط محول Hyper-V بفريق **LBFO مُهمل**؛ LBFO يدعم Static وLACP وحتى 32 بطاقة.
- فريق داخل الضيف: `-AllowTeaming On`، وبطاقتان على **محولين خارجيين مختلفين**، ووضع Switch Independent.
- SET لا يُستخدم داخل الـ VMs.

#### أسئلة مراجعة

1. Hyper-V Host جديد على Windows Server 2025 ببطاقتي RDMA متماثلتين، ويحتاج SMB Direct للترحيل الحي. أي نوع فريق تستخدم؟
   <details><summary>الإجابة</summary>SET، لأنه يدعم RDMA على بطاقات الـ Host الافتراضية وهو الخيار الموصى به لمحولات Hyper-V؛ LBFO لا يدعم RDMA.</details>
2. فريق الشبكات يريد LACP على Ports المحول المتصلة بـ Host يستخدم SET. ما ردك؟
   <details><summary>الإجابة</summary>SET لا يدعم إلا Switch Independent، فلا يُضبط LACP على تلك الـ Ports؛ تبقى Trunk Ports عادية.</details>
3. VM يستخدم SR-IOV ويحتاج تحمل عطل بطاقة. كيف تحققه؟
   <details><summary>الإجابة</summary>بطاقتان افتراضيتان على محولين خارجيين مختلفين، و`Set-VMNetworkAdapter -AllowTeaming On`، ثم فريق Switch Independent داخل الضيف؛ لأن SR-IOV يتجاوز أي فريق على الـ Host.</details>
4. أنشأت فريق LBFO على Host Windows Server 2022 ثم حاولت ربط محول خارجي به من Hyper-V Manager فلم يظهر. لماذا؟
   <details><summary>الإجابة</summary>ربط محول Hyper-V بفريق LBFO مُهمل منذ Windows Server 2022 ولا تعرضه الـ Interface؛ الحل الموصى به حذف الفريق وإنشاء محول SET على البطاقتين.</details>
5. مع خوارزمية Hyper-V Port في SET على بطاقتين 10 Gbps، هل يمكن لجهاز واحد ببطاقة افتراضية واحدة أن يحصل على 20 Gbps؟
   <details><summary>الإجابة</summary>لا. كل بطاقة افتراضية مرتبطة ببطاقة فعلية واحدة في هذه الخوارزمية، فالحد الأعلى لها 10 Gbps؛ التجميع يظهر عبر عدة أجهزة.</details>

#### اللابات وبنك الأسئلة

- [Lab 04-04-03: شبكة Hyper-V Host — SET وبطاقات Tagged والنطاق الترددي](../../../windows-server/04-infrastructure-services/04-hyper-v/labs/win-lab-04-04-03-hyperv-set-teaming-and-qos/README.md) — المستوى المتوسط (SET على الـ Host وفريق داخل الضيف).
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/az-802/3.1.l.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).
- [وحدة Windows Server 04-04: Hyper-V](../../../windows-server/04-infrastructure-services/04-hyper-v/README.md) (قسم SET).
- Labs إضافية لهذا الموضوع: [WIN 04-04-04](../../../windows-server/04-infrastructure-services/04-hyper-v/labs/win-lab-04-04-04-hyperv-adapter-teaming-replica-basics/README.md) (أساسي)، [WIN 04-04-09](../../../windows-server/04-infrastructure-services/04-hyper-v/labs/win-lab-04-04-09-hyperv-host-guest-fault-hunt/README.md) (متقدم).

<a id="topic-3.1.m"></a>
### 3.1.m — ضبط المحول الافتراضي في Hyper-V (Configure Hyper-V Virtual Switch)

#### الشرح

**محول Hyper-V الافتراضي (Hyper-V Virtual Switch)** محول طبقة ثانية برمجي يعمل داخل الـ Host: يتعلم عناوين MAC ويمرر الـ Frames بين بطاقات الـ VMs وبطاقات الـ Host والبطاقة الفعلية. يُدار من **Hyper-V Manager ← Virtual Switch Manager** أو بأوامر `*-VMSwitch` أو من Windows Admin Center.

**الأنواع الثلاثة:**

| النوع | من يتصل به | يصل إلى الشبكة الفعلية | بطاقة للـ Host | الاستخدام |
|---|---|---|---|---|
| **External** | الأجهزة + الـ Host (اختيارياً) + الشبكة الفعلية | نعم، عبر بطاقة فعلية أو فريق SET | اختيارية (`-AllowManagementOS`) | الإنتاج |
| **Internal** | الأجهزة + الـ Host | لا (إلا عبر NAT أو توجيه في الـ Host) | دائماً | مختبرات، NAT |
| **Private** | الأجهزة فقط | لا | لا | عزل تام، نبضات Clusters الضيوف |

عند إنشاء محول خارجي على البطاقة الوحيدة مع السماح للـ Host، **تنتقل إعدادات IP للـ Host** إلى بطاقة افتراضية جديدة اسمها `vEthernet (<اسم المحول>)`، وتنقطع الشبكة لحظياً؛ لذلك نفّذه من الـ Domain Controller أو عبر بطاقة إدارة أخرى. وعلى Windows 10/11 يوجد محول **Default Switch** مع NAT تلقائي، لكنه غير موجود على Windows Server.

**إعدادات تُحدد عند الإنشاء فقط:** تفعيل **SR-IOV** (`-EnableIov $true`)، و**وضع الحد الأدنى للنطاق** (`-MinimumBandwidthMode` بقيم `Weight` أو `Absolute` أو `None`)، وتفعيل **SET** (`-EnableEmbeddedTeaming`). لتغييرها يُحذف المحول ويُعاد إنشاؤه. أما النوع والبطاقة الفعلية فيمكن تغييرهما لاحقاً بـ `Set-VMSwitch`.

**VLAN:** المحول يحترم Tags 802.1Q. بطاقة الجهاز في وضع Access أو Trunk ([3.1.k](#topic-3.1.k))، وبطاقة الـ Host بـ `Set-VMNetworkAdapterVlan -ManagementOS`. وPort المحول الفعلي خلف المحول الخارجي يجب أن يكون **Trunk** يحمل هذه الشبكات. ويدعم أيضاً **Private VLAN** (المعزول Isolated والمجتمعي Community والمختلط Promiscuous) بالأمر `Set-VMNetworkAdapterVlan` لعزل الأجهزة في الـ Subnet نفسها.

**قابلية التوسع (Extensible switch):** يقبل المحول **امتدادات (Extensions)** من ثلاثة أنواع: **Capturing** لمراقبة الحركة، و**Filtering** لفحصها وإسقاطها (مثل Firewall افتراضي)، و**Forwarding** لتغيير قرار التمرير (ويُسمح بامتداد تمرير واحد لكل محول). تُعرض بـ `Get-VMSwitchExtension` وتُفعّل بـ `Enable-VMSwitchExtension`، وتأتي Microsoft بامتدادات مثل NDIS Capture وWindows Filtering Platform.

**NAT:** محول داخلي + عنوان Gateway على بطاقة الـ Host + `New-NetNat` يعطي الأجهزة وصولاً إلى الخارج عبر عنوان الـ Host. وتنبيه: WinNAT مصمم لشبكة NAT داخلية واحدة لكل Host في أغلب السيناريوهات، فخطط المدى مرة واحدة.

**قواعد التصميم:**
- **أسماء متطابقة** للمحولات على كل Hosts الـ Cluster والترحيل وReplica، وإلا وصل الجهاز بلا شبكة أو فشل نقله.
- **محول متقارب واحد بـ SET** ([3.1.l](#topic-3.1.l)) مع بطاقات Host Tagged لكل نوع حركة هو التصميم الحديث الشائع، بدل محول لكل بطاقة.
- **لا تعطِ الـ Host بطاقة على محول الأجهزة** إن لم تكن هناك حاجة، لتقليل سطح الهجوم.

```mermaid
flowchart LR
    PN["البطاقة الفعلية / فريق SET"] --- EXT["External: VM-EXT"]
    EXT --- V1["VM-WEB01"]
    EXT --- H1["vEthernet (VM-EXT) للمضيف"]
    INT["Internal: LAB-INT + NAT"] --- V2["VM-TEST01"]
    INT --- H2["vEthernet (LAB-INT) 192.168.50.1"]
    PRV["Private: LAB-PRIV"] --- V3["VM-ISO01"]
    PRV --- V4["VM-ISO02"]
```

#### مثال عملي

```powershell
# خارجي للإنتاج مع بطاقة إدارة موسومة
New-VMSwitch -Name 'VM-EXT' -NetAdapterName 'Ethernet' -AllowManagementOS $true -MinimumBandwidthMode Weight
Set-VMNetworkAdapterVlan -ManagementOS -VMNetworkAdapterName 'VM-EXT' -Access -VlanId 100

# داخلي مع NAT للمختبر
New-VMSwitch -Name 'LAB-INT' -SwitchType Internal
New-NetIPAddress -InterfaceAlias 'vEthernet (LAB-INT)' -IPAddress 192.168.50.1 -PrefixLength 24
New-NetNat -Name 'LabNat' -InternalIPInterfaceAddressPrefix 192.168.50.0/24

# خاص لنبضات كتلة الضيوف
New-VMSwitch -Name 'LAB-PRIV' -SwitchType Private

# تحويل الداخلي إلى خارجي لاحقاً
Set-VMSwitch -Name 'LAB-INT' -NetAdapterName 'Ethernet 2'

Get-VMSwitch | Select-Object Name, SwitchType, AllowManagementOS, BandwidthReservationMode, IovEnabled
Get-VMSwitchExtension -VMSwitchName 'VM-EXT' | Select-Object Name, ExtensionType, Enabled
```

مخرجات تمثيلية:

```text
Name     SwitchType AllowManagementOS BandwidthReservationMode IovEnabled
----     ---------- ----------------- ------------------------ ----------
VM-EXT   External                True                   Weight      False
LAB-INT  External                True                 Absolute      False
LAB-PRIV Private                False                 Absolute      False

Name                                  ExtensionType Enabled
----                                  ------------- -------
Microsoft Windows Filtering Platform  Filter           True
Microsoft NDIS Capture                Capture         False
```

(القيم الافتراضية لوضع النطاق وحالة الامتدادات قد تختلف حسب الإصدار وطريقة الإنشاء.)

#### الأخطاء الشائعة

- **إنشاء محول خارجي على بطاقة الإدارة الوحيدة عن بعد** فينقطع الاتصال بالـ Host.
- **اختيار Private ثم الاستغراب من عدم وصول الـ Host** إلى الأجهزة؛ المطلوب Internal.
- **أسماء محولات مختلفة بين الـ Hosts.**
- **محاولة تفعيل SR-IOV أو تغيير وضع النطاق على محول قائم.**
- **Port المحول الفعلي في وضع Access** بينما الأجهزة في VLANs متعددة.
- **إنشاء أكثر من شبكة NAT على الـ Host نفسه** بلا تخطيط.

#### استكشاف الأعطال

1. `Get-VMSwitch | fl *` للنوع والبطاقة المرتبطة والخصائص الثابتة.
2. `Get-VMNetworkAdapter -All` يعرض كل البطاقات (أجهزة وHost) ومحولاتها.
3. أجهزة بلا شبكة على محول خارجي: تحقق من VLAN على البطاقة والـ Port الفعلي، ومن حالة البطاقة الفعلية `Get-NetAdapter`.
4. NAT لا يعمل: `Get-NetNat`، والتأكد من أن Gateway الضيوف هي عنوان بطاقة الـ Host الداخلية، وعدم تداخل المدى.
5. امتداد طرف ثالث يُسقط الحركة: عطّله مؤقتاً بـ `Disable-VMSwitchExtension` للتشخيص.

#### نقاط مهمة للامتحان

- **External** = أجهزة + Host اختياري + شبكة فعلية؛ **Internal** = أجهزة + Host؛ **Private** = أجهزة فقط.
- SR-IOV ووضع الحد الأدنى للنطاق وSET تُحدد **عند الإنشاء فقط**.
- امتدادات المحول: Capturing وFiltering وForwarding (امتداد تمرير واحد).
- NAT: محول Internal + `New-NetIPAddress` + `New-NetNat`.
- يجب **تطابق أسماء المحولات** على الـ Hosts للترحيل والـ Failover وReplica.

#### أسئلة مراجعة

1. تحتاج شبكة تتواصل فيها أجهزة المختبر مع الـ Host فقط دون الوصول إلى الشبكة الفعلية. أي نوع؟
   <details><summary>الإجابة</summary>Internal؛ Private يستبعد الـ Host، وExternal يصل إلى الشبكة الفعلية.</details>
2. نسيت تفعيل SR-IOV عند إنشاء المحول الخارجي. كيف تصلح ذلك؟
   <details><summary>الإجابة</summary>لا يمكن تفعيله على محول قائم؛ يجب حذف المحول وإعادة إنشائه بـ `-EnableIov $true` (مع إعادة ربط بطاقات الأجهزة).</details>
3. أجهزة المختبر على محول داخلي تحتاج الوصول إلى الإنترنت عبر الـ Host دون ظهورها في الشبكة. ما الخطوات؟
   <details><summary>الإجابة</summary>إعطاء بطاقة الـ Host الداخلية عنوان Gateway (`New-NetIPAddress`) ثم `New-NetNat -InternalIPInterfaceAddressPrefix <المدى>`، وضبط Gateway الأجهزة على عنوان الـ Host.</details>
4. ترحيل حي بين HV01 وHV02 نجح لكن الجهاز فقد الشبكة على HV02. ما السبب الأرجح؟
   <details><summary>الإجابة</summary>اسم الـ Virtual Switch على HV02 مختلف عن HV01، فلم تجد بطاقة الجهاز محولاً بالاسم نفسه.</details>
5. أي نوع امتداد للمحول تستخدمه منتجات الـ Firewall الافتراضي التي تفحص الحركة وتُسقطها؟
   <details><summary>الإجابة</summary>امتداد **Filtering**؛ امتداد Capturing يراقب فقط، وForwarding يغير قرار التمرير.</details>

#### اللابات وبنك الأسئلة

- [Lab 04-04-02: أساسيات Hyper-V — المحولات وVHDX والذاكرة وخدمات التكامل ونقاط الاستعادة](../../../windows-server/04-infrastructure-services/04-hyper-v/labs/win-lab-04-04-02-hyperv-vm-management-basics/README.md) — المستوى الأساسي (الأنواع الثلاثة وNAT).
- [Lab 04-04-03: شبكة Hyper-V Host — SET وبطاقات Tagged والنطاق الترددي](../../../windows-server/04-infrastructure-services/04-hyper-v/labs/win-lab-04-04-03-hyperv-set-teaming-and-qos/README.md) — المستوى المتوسط.
- [Lab 04-04: Hyper-V المتداخل — VLAN والترحيل الحي وReplica](../../../windows-server/04-infrastructure-services/04-hyper-v/labs/win-lab-04-04-hyperv-vswitch-replica/README.md) — المستوى المتقدم.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/az-802/3.1.m.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).
- [وحدة Windows Server 04-04: Hyper-V](../../../windows-server/04-infrastructure-services/04-hyper-v/README.md) (قسم Virtual switches).
- Labs إضافية لهذا الموضوع: [WIN 04-04-04](../../../windows-server/04-infrastructure-services/04-hyper-v/labs/win-lab-04-04-04-hyperv-adapter-teaming-replica-basics/README.md) (أساسي).

<a id="topic-3.1.n"></a>
### 3.1.n — ضبط Hyper-V Replica (Configure Hyper-V Replica)

#### الشرح

**Hyper-V Replica** ميزة مدمجة في Hyper-V للتعافي من الكوارث: تنسخ الـ VM من **Server أساسي (Primary)** إلى **Server نسخة (Replica)** في موقع آخر، **بشكل غير متزامن (Asynchronous)**، فتبقى على الـ Server الآخر نسخة متوقفة جاهزة للتشغيل. لا تحتاج تخزيناً مشتركاً ولا Cluster، وتعمل بين Hosts مستقلين أو Clusters أو مزيج منهما. وهي تكمل الإتاحة العالية ([3.1.i](#topic-3.1.i)): الـ Cluster تحمي من تعطل عقدة داخل الموقع، وReplica تحمي من فقدان الموقع.

**كيف تعمل؟** بعد **النسخ الأولي (Initial replication)** للأقراص، يتتبع Hyper-V التغييرات في ملف سجل (**HRL — Hyper-V Replica Log**) ويرسلها دورياً حسب **تردد النسخ**: **30 ثانية أو 5 دقائق أو 15 دقيقة**. أقصى فقدان بيانات (RPO) يساوي تقريباً هذا التردد مضافاً إليه زمن النقل.

**إعداد Server النسخة (Hyper-V Settings ← Replication Configuration أو `Set-VMReplicationServer`):**
- تفعيله كـ Server نسخة.
- **المصادقة والـ Port:** **Kerberos عبر HTTP** على الـ Port **80** (داخل الـ Domain، والبيانات غير مشفرة أثناء النقل)، أو **شهادة عبر HTTPS** على الـ Port **443** (للمواقع غير الموثوقة أو خارج الـ Domain، والبيانات مشفرة). الشهادة تحتاج غرضي **Server Authentication** و**Client Authentication** واسم الـ Server (أو الوسيط) في الموضوع، ومن جهة موثوقة لدى الطرفين.
- **التخويل (Authorization):** السماح من أي Server مصادَق، أو من Servers محددة مع **مجموعة ثقة (Trust group)** ومسار تخزين لكل منها.
- **فتح الـ Firewall:** القاعدة `Hyper-V Replica HTTP Listener (TCP-In)` أو `Hyper-V Replica HTTPS Listener (TCP-In)`.

**تفعيل النسخ لجهاز (`Enable-VMReplication` أو معالج Enable Replication):**
- Server النسخة ومنفذه ونوع المصادقة، والأقراص المشمولة (يمكن استبعاد قرص ملف الترحيل لتقليل الحركة).
- **التردد:** 30 ثانية / 5 دقائق / 15 دقيقة.
- **نقاط الاستعادة الإضافية:** الاحتفاظ بأحدث نقطة فقط، أو نقاط ساعية إضافية **حتى 24 نقطة**، مع خيار **VSS Snapshots متسقة مع التطبيقات** كل 1 إلى 12 ساعة.
- **طريقة النسخ الأولي:** عبر الشبكة (الآن أو بجدولة)، أو بوسيط خارجي (تصدير إلى قرص ينقل يدوياً)، أو استخدام جهاز موجود على Server النسخة كنسخة أولى.

**النسخ الممتد (Extended replication):** من Server النسخة إلى Server ثالث، بتردد 5 أو 15 دقيقة فقط.

**في الـ Cluster:** يُضاف دور **Hyper-V Replica Broker** في الـ Cluster ليكون نقطة استقبال واحدة باسم شبكي، فتعرف أين يعمل الجهاز المنسوخ أياً كانت العقدة؛ وتُضبط إعدادات Server النسخة على مستوى الوسيط.

**أنواع الـ Failover:**

| النوع | يبدأ من | الجهاز الأساسي | فقدان البيانات | الأوامر |
|---|---|---|---|---|
| **Test failover** | Server النسخة | يبقى يعمل والنسخ مستمر | لا شيء (نسخة مؤقتة `<VM> - Test`) | `Start-VMFailover -AsTest` ثم `Stop-VMFailover` |
| **Planned failover** | الأساسي ثم النسخة | يُطفأ أولاً | **لا فقدان** (تُرسل التغييرات المتبقية) | على الأساسي `Start-VMFailover -Prepared`، على النسخة `Start-VMFailover` ثم `Set-VMReplication -Reverse` ثم `Start-VM` |
| **Unplanned failover** | Server النسخة | غير متاح | منذ آخر دورة نسخ | `Start-VMFailover` (مع اختيار نقطة) ثم `Complete-VMFailover` |

**إعدادات IP عند الفشل (Failover TCP/IP):** إذا كان الموقع الثاني بشبكة مختلفة، يُضبط للجهاز المنسوخ عنوان بديل يُطبق عند الفشل (`Set-VMNetworkAdapterFailoverConfiguration`)، وهو يحتاج برامج التكامل في الضيف. ويُحدد لكل بطاقة أيضاً المحول الذي تتصل به في **Test failover** لعزل الاختبار.

**الإدارة اليومية:** `Measure-VMReplication` لصحة النسخ وآخر وقت نسخ، و`Suspend-VMReplication`/`Resume-VMReplication`، و`Resume-VMReplication -Resynchronize` عندما تفقد السلسلة تزامنها. وللانتقال إلى Azure بدل موقع ثانٍ تُستخدم خدمة **Azure Site Recovery**.

```mermaid
sequenceDiagram
    participant P as HV01 (Primary)
    participant R as HV02 (Replica)
    P->>R: نسخ أولي للأقراص
    loop كل 5 دقائق
        P->>R: ملف HRL بالتغييرات (HTTP 80 Kerberos)
    end
    Note over P,R: Planned failover
    P->>P: إيقاف الجهاز + Start-VMFailover -Prepared
    P->>R: التغييرات المتبقية
    R->>R: Start-VMFailover + Set-VMReplication -Reverse + Start-VM
    R->>P: النسخ أصبح بالاتجاه المعاكس
```

#### مثال عملي

**حساب الشبكة:** جهاز يغير قرابة 6 GB في الساعة، بتردد 5 دقائق: 12 دورة في الساعة، فكل دورة ترسل قرابة 512 MB. لنقلها خلال 300 ثانية يلزم معدل مستمر يقارب 512 × 8 ÷ 300 ≈ 13.7 Mbps، دون حساب الضغط والذروات. إن كان الـ Link أبطأ تتأخر الدورات وتتراكم السجلات.

```powershell
# على HV02 (خادم النسخة)
Set-VMReplicationServer -ReplicationEnabled $true -AllowedAuthenticationType Kerberos `
    -ReplicationAllowedFromAnyServer $true -DefaultStorageLocation 'D:\Replica'
Enable-NetFirewallRule -DisplayName 'Hyper-V Replica HTTP Listener (TCP-In)'

# على HV01 (الأساسي)
Enable-VMReplication -VMName VM-WEB01 -ReplicaServerName 'HV02.corp.example.com' -ReplicaServerPort 80 `
    -AuthenticationType Kerberos -ReplicationFrequencySec 300 -RecoveryHistory 4 -VSSSnapshotFrequencyHour 4
Start-VMInitialReplication -VMName VM-WEB01

# عنوان بديل في الموقع الثاني (يُضبط على جهاز النسخة في HV02)
Set-VMNetworkAdapterFailoverConfiguration -VMName VM-WEB01 -IPv4Address 10.1.150.21 -IPv4SubnetMask 255.255.255.0 `
    -IPv4DefaultGateway 10.1.150.1 -IPv4PreferredDNSServer 10.1.100.10

Measure-VMReplication -VMName VM-WEB01
```

مخرجات تمثيلية:

```text
VMName   State       Health  LReplTime            PReplSize(M) AvgLatency AvgReplSize(M) Relationship
------   -----       ------  ---------            ------------ ---------- -------------- ------------
VM-WEB01 Replicating Normal  12/22/2026 10:05:12  0.00         00:00:03   498.20         Simple
```

**اختبار شهري دون أي أثر:**

```powershell
# على HV02
Start-VMFailover -VMName VM-WEB01 -AsTest
Start-VM -Name 'VM-WEB01 - Test'
# ... التحقق ...
Stop-VMFailover -VMName VM-WEB01
```

#### الأخطاء الشائعة

- **عدم فتح قاعدة الـ Firewall** على Server النسخة.
- **استخدام Kerberos بين Servers غير منضمة لـ Domain موثوق**؛ المطلوب الشهادات وHTTPS.
- **شهادة بلا غرض Client Authentication** أو باسم لا يطابق الـ Server.
- **تنفيذ Unplanned failover بينما الأساسي متاح** فتُفقد آخر التغييرات بلا داع؛ المخطط له أولى.
- **نسيان `Set-VMReplication -Reverse`** بعد الفشل المخطط، فيبقى الجهاز بلا حماية.
- **اختبار الفشل على شبكة الإنتاج** فيتعارض الاسم والعنوان مع الجهاز الأصلي.

#### استكشاف الأعطال

1. `Measure-VMReplication` و`Get-VMReplication`: الحالة `Replicating` والصحة `Normal`؛ و`Warning` أو `Critical` تعني تأخراً أو انقطاعاً.
2. اختبار الوصول: `Test-NetConnection HV02.corp.example.com -Port 80` (أو 443).
3. سجل `Microsoft-Windows-Hyper-V-VMMS-Admin` على الطرفين لأخطاء المصادقة والتخويل.
4. حالة **Resynchronization required** بعد انقطاع طويل أو تعطل: `Resume-VMReplication -VMName <vm> -Resynchronize` (مع جدولة خارج الذروة لأنه يقارن الأقراص).
5. في الـ Cluster: تحقق من أن دور Replica Broker متصل وأن إعدادات التخويل مضبوطة عليه لا على العقد فقط.

#### نقاط مهمة للامتحان

- Replica **غير متزامنة**؛ التردد **30 ثانية / 5 دقائق / 15 دقيقة**، وحتى **24** نقطة استعادة إضافية.
- **Kerberos + HTTP 80** داخل الـ Domain (بلا تشفير)؛ **شهادة + HTTPS 443** خارج الـ Domain أو بين مواقع غير موثوقة.
- Test (لا أثر) وPlanned (لا فقدان، من الأساسي المتوقف) وUnplanned (فقدان منذ آخر دورة، ثم `Complete-VMFailover`).
- **Hyper-V Replica Broker** لازم عندما يكون أحد الطرفين Cluster.
- النسخ الممتد إلى موقع ثالث بتردد 5 أو 15 دقيقة فقط.

#### أسئلة مراجعة

1. مضيفان في مجموعتي عمل منفصلتين عبر الإنترنت، وتريد نسخاً مشفراً. ما المصادقة والـ Port؟
   <details><summary>الإجابة</summary>مصادقة بالشهادات عبر HTTPS على الـ Port 443، مع شهادات تحمل Server وClient Authentication وأسماء الـ Hosts، من جهة موثوقة لدى الطرفين.</details>
2. صيانة مخطط لها لمركز البيانات الأساسي، وتريد نقل الجهاز إلى الموقع الثاني بلا فقدان أي بيانات. ما التسلسل؟
   <details><summary>الإجابة</summary>إطفاء الجهاز على الأساسي، ثم `Start-VMFailover -Prepared` عليه، ثم على Server النسخة `Start-VMFailover` و`Set-VMReplication -Reverse` و`Start-VM`.</details>
3. تريد إثبات قابلية التعافي شهرياً دون إيقاف الإنتاج أو النسخ. ماذا تستخدم؟
   <details><summary>الإجابة</summary>**Test failover** على Server النسخة (`Start-VMFailover -AsTest`) على شبكة معزولة، ثم `Stop-VMFailover` لحذف النسخة التجريبية.</details>
4. الطرف المستقبل كتلة من أربع عقد. لماذا لا يكفي إدخال اسم إحدى العقد كـ Server نسخة؟
   <details><summary>الإجابة</summary>لأن الجهاز المنسوخ قد ينتقل بين العقد؛ يلزم دور **Hyper-V Replica Broker** باسم ثابت يستقبل النسخ ويوجهه إلى العقدة المالكة.</details>
5. جهاز يغير 3 GB في الساعة بتردد 15 دقيقة. كم يُرسل تقريباً في كل دورة، وما أقصى فقدان بيانات متوقع؟
   <details><summary>الإجابة</summary>4 دورات في الساعة، فكل دورة قرابة 768 MB. وأقصى فقدان في Unplanned failover قرابة 15 دقيقة مضافاً إليها زمن نقل الدورة الجارية.</details>

#### اللابات وبنك الأسئلة

- [Lab 04-04: Hyper-V المتداخل — VLAN والترحيل الحي وReplica](../../../windows-server/04-infrastructure-services/04-hyper-v/labs/win-lab-04-04-hyperv-vswitch-replica/README.md) — المستوى المتقدم (Test وPlanned وReverse failover).
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/az-802/3.1.n.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).
- [وحدة Windows Server 04-04: Hyper-V](../../../windows-server/04-infrastructure-services/04-hyper-v/README.md) (قسم Hyper-V Replica)، و[وحدة الـ Backup والتعافي من الكوارث](../../../windows-server/05-security-and-troubleshooting/05-backup-and-disaster-recovery/README.md).
- Labs إضافية لهذا الموضوع: [WIN 04-04-04](../../../windows-server/04-infrastructure-services/04-hyper-v/labs/win-lab-04-04-04-hyperv-adapter-teaming-replica-basics/README.md) (أساسي)، [WIN 04-04-07](../../../windows-server/04-infrastructure-services/04-hyper-v/labs/win-lab-04-04-07-hyperv-vhd-management-replica/README.md) (متوسط).

<a id="topic-3.2.a"></a>
### 3.2.a — إدارة التخزين لأجهزة Windows Server في Azure (Manage storage for Windows Server VMs in Azure)

#### الشرح

ننتقل الآن إلى الهدف 3.2 «إدارة أجهزة Windows Server الافتراضية في Azure (Manage Windows Server VMs in Azure)». الفكرة نفسها التي رأيناها في Hyper-V (ملف قرص يراه الضيف قرصاً) موجودة في Azure، لكن الملف صار **مورداً مُداراً (Managed disk)** تتولى Azure تخزينه وتكراره، وأنت تختار نوعه وحجمه وطريقة تخزينه الـ Timer.

**أقراص الجهاز الثلاثة:**
- **قرص النظام (OS disk):** يحمل Windows، ويظهر عادة كـ `C:`.
- **أقراص البيانات (Data disks):** تُضاف حسب الحاجة على أرقام **LUN**، وعددها الأقصى يحدده **حجم الجهاز** (مثلاً الأحجام الصغيرة 4 أقراص والأكبر 8 أو 16 أو أكثر؛ راجع جدول الحجم).
- **القرص الـ Timer (Temporary disk):** قرص محلي على الـ Host الفعلي يظهر في Windows عادة كـ `D:`، سريع لكنه **غير دائم**: تضيع بياناته عند إيقاف الجهاز مع تحرير موارده (Deallocate) أو نقله إلى Host آخر أو صيانة الـ Host. يصلح لملف الترحيل وملفات tempdb المؤقتة فقط. وبعض الأحجام لا تحتوي قرصاً مؤقتاً (الحرف `d` في اسم الحجم، مثل `D4ds_v5`، يعني وجود قرص محلي).

**أنواع الأقراص المُدارة:**

| النوع | الوسيط | يصلح قرص نظام | الاستخدام |
|---|---|---|---|
| Standard HDD | أقراص دوارة | نعم | Backups، بيئات غير حرجة |
| Standard SSD | SSD | نعم | Servers ويب، تطوير، أحمال خفيفة |
| Premium SSD | SSD عالي الأداء | نعم | الإنتاج، قواعد البيانات؛ الأداء مرتبط بفئة الحجم (P10، P30...) ويمكن تغيير **فئة الأداء (Performance tier)** |
| Premium SSD v2 | SSD | **لا** | أداء IOPS وإنتاجية يُضبطان مستقلين عن الحجم |
| Ultra Disk | SSD فائق | **لا** | أحمال كثيفة الإدخال والإخراج جداً |

الحد الأقصى لحجم القرص 32 TiB تقريباً لأقراص Standard وPremium، وأكبر لـ Premium SSD v2 وUltra. والتكرار **LRS** (داخل مركز بيانات واحد) أو **ZRS** (عبر مناطق الإتاحة، لأقراص SSD المدعومة).

**الـ Cache على الـ Host (Host caching):** `None` أو `ReadOnly` أو `ReadWrite`. قرص النظام يستخدم `ReadWrite` افتراضياً. لأقراص البيانات: `ReadOnly` مناسب للبيانات التي تُقرأ كثيراً، و`None` للكتابة الكثيفة أو التسلسلية (مثل سجلات قواعد البيانات)، ولـ **قاعدة بيانات Active Directory وSYSVOL على الـ Domain Controllers** يُوصى بقرص بيانات بتخزين مؤقت **None**. وPremium SSD v2 وUltra لا تدعمان الـ Cache.

**المهام الإدارية:**
- **إضافة قرص:** إنشاء قرص وربطه (Portal ← VM ← **Disks** ← Create and attach a new disk)، ثم **تهيئته داخل Windows** (Initialize ← قسمة ← تنسيق).
- **التكبير:** يمكن تكبير الأقراص ولا يمكن تصغيرها. ميزة **Expand without downtime** تخص **أقراص البيانات فقط**؛ أما **قرص النظام** فتكبيره يتطلب **إيقاف الجهاز مع تحرير موارده (Deallocate)**، وحده الأقصى العملي 4,095 GiB (وقرص MBR لا يستعمل أكثر من 2 TiB). ولأقراص Standard HDD وStandard SSD وPremium SSD قيد إضافي: تكبير قرص حجمه 4 TiB أو أقل إلى ما فوق 4 TiB يتطلب Deallocate وفصل القرص، ولا ينطبق هذا القيد على Premium SSD v2 وUltra. وبعد التكبير **تمدد القسمة داخل Windows** (ولا تُمدَّد الوحدات المخططة Striped).
- **تغيير النوع:** من Standard إلى Premium مثلاً، ويتطلب عادة إيقاف الجهاز (Deallocated).
- **الـ Snapshots:** نسخة لحظية للقرص، كاملة أو **تزايدية (Incremental)** أرخص. تُستخدم لإنشاء قرص جديد أو قبل تغيير خطر، لكنها ليست بديلاً عن **Azure Backup**.
- **الصور:** صورة معممة (Sysprep) أو متخصصة في **Azure Compute Gallery** لنشر أجهزة متماثلة.
- **الأقراص المشتركة (Shared disks):** قرص واحد لعدة أجهزة للـ Failover Clusters داخل Azure.
- **أداء أعلى من قرص واحد:** جمع عدة أقراص بـ **Storage Spaces** داخل Windows بنمط التوزيع (Simple/Stripe)، مع مراعاة حد الإنتاجية الكلي لحجم الجهاز.

**التشفير:** كل قرص مُدار مشفر دائماً على مستوى الخدمة (**SSE**) بمفاتيح المنصة افتراضياً، ويمكن استخدام **مفاتيح الـ Client (CMK)** عبر **Disk Encryption Set** وKey Vault؛ لكن SSE **لا يشفر القرص المؤقت ولا الـ Cache**. و**Encryption at host** خيار على الجهاز يشفر القرص المؤقت (بمفاتيح المنصة فقط) والـ Cache ويجعل البيانات تنتقل مشفرة إلى التخزين. أما **Azure Disk Encryption (ADE)** فيستخدم BitLocker داخل Windows (ويستهلك معالج الجهاز)، وقد أعلنت Microsoft **إيقافه في 15 سبتمبر 2028**: بعد ذلك التاريخ تفشل الأقراص المشفرة به في الفتح بعد إعادة تشغيل الجهاز. التوصية: Encryption at host للأجهزة الجديدة، وترحيل كل الأجهزة المشفرة بـ ADE (ونسخها الاحتياطية) إليه قبل الموعد.

```mermaid
flowchart LR
    VM["vm-app01 (Standard_D4s_v5)"] --> OS["OS disk: Premium SSD<br/>Caching ReadWrite"]
    VM --> D1["Data LUN0: Premium SSD 256 GiB<br/>Caching ReadOnly"]
    VM --> D2["Data LUN1: Logs<br/>Caching None"]
    VM -.-> T["Temp disk D: (إن وُجد)<br/>غير دائم"]
    OS --> SSE["SSE: مفاتيح المنصة أو CMK"]
```

#### مثال عملي

```powershell
Connect-AzAccount
$rg = 'rg-corp-prod'; $loc = 'westeurope'

$cfg  = New-AzDiskConfig -Location $loc -CreateOption Empty -DiskSizeGB 256 -SkuName Premium_LRS
$disk = New-AzDisk -ResourceGroupName $rg -DiskName 'vm-app01-data01' -Disk $cfg

$vm = Get-AzVM -ResourceGroupName $rg -Name 'vm-app01'
$vm = Add-AzVMDataDisk -VM $vm -Name 'vm-app01-data01' -CreateOption Attach -ManagedDiskId $disk.Id -Lun 0 -Caching ReadOnly
Update-AzVM -ResourceGroupName $rg -VM $vm

# لقطة تزايدية قبل تغيير كبير
$snapCfg = New-AzSnapshotConfig -SourceUri $disk.Id -Location $loc -CreateOption Copy -Incremental
New-AzSnapshot -ResourceGroupName $rg -SnapshotName 'vm-app01-data01-pre-upgrade' -Snapshot $snapCfg
```

داخل Windows على الجهاز:

```powershell
Get-Disk | Where-Object PartitionStyle -eq 'RAW' |
    Initialize-Disk -PartitionStyle GPT -PassThru |
    New-Partition -DriveLetter F -UseMaximumSize |
    Format-Volume -FileSystem NTFS -AllocationUnitSize 65536 -NewFileSystemLabel 'Data'
```

التكبير لاحقاً بـ Azure CLI ثم داخل Windows:

```bash
az disk update --resource-group rg-corp-prod --name vm-app01-data01 --size-gb 512
```

```powershell
Update-HostStorageCache
Resize-Partition -DriveLetter F -Size (Get-PartitionSupportedSize -DriveLetter F).SizeMax
```

مخرجات تمثيلية لـ `Get-AzDisk -ResourceGroupName rg-corp-prod | Select Name, DiskSizeGB, Sku, DiskState`:

```text
Name              DiskSizeGB Sku          DiskState
----              ---------- ---          ---------
vm-app01_OsDisk          128 Premium_LRS  Attached
vm-app01-data01          512 Premium_LRS  Attached
```

#### الأخطاء الشائعة

- **وضع بيانات دائمة على القرص المؤقت D:** ثم فقدها بعد Deallocate.
- **نسيان تهيئة القرص داخل Windows** فلا يظهر في Explorer.
- **محاولة تصغير قرص مُدار.**
- **تخزين مؤقت ReadWrite لقاعدة بيانات AD أو سجلات قاعدة بيانات** بدل None.
- **اختيار Premium SSD v2 أو Ultra لقرص النظام.**
- **الاعتماد على الـ Snapshots كـ Backup** بلا Azure Backup أو Policy احتفاظ.

#### استكشاف الأعطال

1. القرص لا يظهر: Portal ← VM ← Disks للتأكد من الربط ورقم LUN، ثم Disk Management داخل Windows (Offline أو RAW؟).
2. أداء دون المتوقع: قارن IOPS وإنتاجية القرص مع **حد الجهاز نفسه** (حجم VM يضع سقفاً مستقلاً)، وMetrics Azure Monitor مثل «Data Disk IOPS Consumed Percentage» و«VM Cached/Uncached IOPS Consumed Percentage».
3. فشل التكبير: هل هو قرص نظام (يتطلب Deallocate)؟ أو قرص Standard/Premium SSD يعبر حد 4 TiB (يتطلب Deallocate وفصل القرص)؟ ثم أعد فحص الأقراص داخل Windows، وقد يتأخر ظهور الحجم الجديد بضع دقائق.
4. فشل ربط قرص جديد: تجاوز الحد الأقصى لأقراص البيانات لحجم الجهاز.
5. بيانات اختفت من D: تحقق من سجل النشاط (Activity Log) لعمليات Deallocate أو Redeploy.

#### نقاط مهمة للامتحان

- القرص المؤقت **غير دائم**؛ للبيانات المؤقتة وملف الترحيل فقط.
- Premium SSD v2 وUltra **لا تصلحان قرص نظام** ولا تدعمان host caching.
- قرص النظام **ReadWrite** افتراضياً؛ AD DS وSYSVOL على قرص بيانات بتخزين مؤقت **None**.
- الأقراص **تُكبَّر ولا تُصغَّر**، ثم تُمدد القسمة داخل Windows.
- SSE مفعّل دائماً (مفاتيح المنصة أو CMK عبر Disk Encryption Set) ولا يشمل القرص المؤقت؛ **Encryption at host** يشمله مع الـ Cache، وADE يُوقف في **15 سبتمبر 2028**.
- التكبير دون توقف لأقراص **البيانات** فقط؛ قرص النظام يحتاج **Deallocate**.

#### أسئلة مراجعة

1. Domain Controller في Azure: أين تضع NTDS.dit وSYSVOL وبأي تخزين مؤقت؟
   <details><summary>الإجابة</summary>على قرص بيانات مُدار منفصل بتخزين مؤقت **None**، لا على قرص النظام (ReadWrite) ولا على القرص المؤقت.</details>
2. مطور خزّن ملفات مشروع على D: في جهاز Azure، وبعد إيقافه من الـ Gateway وتشغيله اختفت. لماذا؟
   <details><summary>الإجابة</summary>D: هو القرص المؤقت المحلي، وإيقاف الجهاز من الـ Gateway يحرر موارده (Deallocate) فيُنقل إلى Host آخر وتضيع محتويات القرص المؤقت.</details>
3. قرص بيانات 1 TiB مستخدم منه 200 GiB فقط، وتريد تقليل التكلفة بتصغيره. ما الخيار؟
   <details><summary>الإجابة</summary>الأقراص المُدارة لا تُصغَّر؛ يلزم إنشاء قرص أصغر ونقل البيانات إليه داخل Windows ثم استبدال القرص، أو تغيير النوع إلى أرخص.</details>
4. قرص Premium SSD بإعداد P30 لا يعطي IOPS المتوقعة، رغم أن Metric القرص ليس ممتلئاً. ما الذي تفحصه بعد ذلك؟
   <details><summary>الإجابة</summary>حد الإدخال والإخراج الخاص بحجم الجهاز نفسه؛ الجهاز قد يصل إلى سقفه قبل القرص، فيلزم حجم أكبر أو أقراص أكثر توزيعاً.</details>
5. تريد تشفير القرص المؤقت والـ Cache على الـ Host أيضاً دون BitLocker داخل Windows. ما الخيار؟
   <details><summary>الإجابة</summary>**Encryption at host**، الذي يشفر البيانات على الـ Host بما فيها القرص المؤقت والـ Cache قبل وصولها إلى التخزين.</details>

#### اللابات وبنك الأسئلة

- لا يوجد في المستودع بعد Lab لأجهزة Azure الافتراضية (يحتاج Azure Subscription)؛ الوحدة المقترحة `windows-server/06-hybrid-and-azure/03-windows-server-on-azure-vms` موصوفة في [تحليل الفجوات لـ AZ-802](../../../docs/gap-analysis/az-802.md).
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/az-802/3.2.a.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).
- أقرب وحدة محلية: [وحدة Windows Server 04-04: Hyper-V](../../../windows-server/04-infrastructure-services/04-hyper-v/README.md) لمقارنة الأقراص الافتراضية، والقسم [3.1.j](#topic-3.1.j).
- Labs إضافية لهذا الموضوع: [WIN 06-03-01](../../../windows-server/06-hybrid-and-azure/03-azure-iaas-vms/labs/win-lab-06-03-01-azure-vm-disks-network-basics/README.md) (أساسي)، [WIN 06-03-03](../../../windows-server/06-hybrid-and-azure/03-azure-iaas-vms/labs/win-lab-06-03-03-azure-vmss-flex-disk-performance/README.md) (متوسط)، [WIN 06-03-05](../../../windows-server/06-hybrid-and-azure/03-azure-iaas-vms/labs/win-lab-06-03-05-azure-vm-recovery-fault-hunt/README.md) (متقدم).

<a id="topic-3.2.b"></a>
### 3.2.b — إدارة السعة، بما في ذلك تغيير الحجم ومجموعات توسع الأجهزة (Manage capacity, including resizing and VM scale sets)

#### الشرح

السعة في Azure تُدار بطريقتين: **التوسع الرأسي (Scale up/down)** بتغيير حجم الجهاز نفسه، و**التوسع الأفقي (Scale out/in)** بزيادة عدد الأجهزة المتماثلة عبر **مجموعات توسع الأجهزة (Virtual Machine Scale Sets — VMSS)**.

**قراءة اسم الحجم:** مثل `Standard_D4ds_v5`: الحرف الأول **العائلة** (`B` قابلة للانفجار الـ Timer في الأداء Burstable، `D` عامة، `E` ذاكرة كبيرة، `F` حوسبة، `L` تخزين، `M` ذاكرة ضخمة، `N` معالجات رسوم)، والرقم **عدد المعالجات الافتراضية (vCPU)**، ثم حروف الميزات: `a` معالج AMD، `d` قرص مؤقت محلي، `s` يدعم أقراص Premium، `l` ذاكرة أقل، `m` ذاكرة أكثر، `p` معالج ARM، ثم **الإصدار** (`v5`). كل حجم يحدد: المعالجات والذاكرة وعدد أقراص البيانات وحدود IOPS والإنتاجية وعدد بطاقات الشبكة والـ Bandwidth ودعم الشبكة المسرّعة.

**تغيير الحجم (Resize):**
- من الـ Gateway: VM ← **Size**؛ أو `az vm resize`؛ أو تعديل `HardwareProfile.VmSize` ثم `Update-AzVM`.
- **يعيد تشغيل الجهاز** دائماً، فخطط لنافذة صيانة.
- الأحجام المتاحة **على Cluster الـ Hardware الحالي** تظهر في `az vm list-vm-resize-options` أو `Get-AzVMSize -VMName`. إن لم يظهر الحجم المطلوب، **أوقف الجهاز مع تحرير موارده (Deallocate)** فتظهر كل أحجام المنطقة. وفي **مجموعة الإتاحة** قد تحتاج إيقاف كل أجهزة المجموعة إن كان الحجم الجديد غير متاح على الـ Cluster نفسه.
- **قيود:** لأجهزة **Windows** لا يُسمح بتغيير الحجم مباشرة بين حجم فيه قرص مؤقت محلي وحجم بلا قرص مؤقت (ولا العكس)؛ تظهر رسالة بأن التغيير بين الحالتين غير مسموح. والحل الموثق: نقل ملف الترحيل من D: إلى C:، ثم أخذ Snapshot للقرص وإنشاء جهاز جديد بالحجم الجديد منها (أما Linux فيُسمح له بذلك). وتأكد أن الحجم الجديد يدعم **جيل الجهاز** (Gen1/Gen2) و**Trusted Launch** وعدد الأقراص والبطاقات الحالية والشبكة المسرّعة إن كانت مفعّلة.
- **الحصة (Quota):** لكل Subscription ومنطقة حد لعدد vCPU لكل عائلة وإجمالاً، يُعرض في **Usage + quotas** أو `az vm list-usage --location`؛ الفشل بسبب الحصة يحل بطلب زيادة.

**خيارات سعة أخرى:** **حجز السعة عند الطلب (On-demand capacity reservation)** لضمان توفر حجم معين في منطقة أو منطقة إتاحة، و**Azure Spot** لأحمال تتحمل الإخلاء بسعر منخفض، و**الحجوزات (Reservations)** و**Azure Hybrid Benefit** لتخفيض التكلفة باستخدام Licenses Windows Server الحالية.

**مجموعات التوسع (VMSS):**
- **أوضاع التنسيق (Orchestration modes):**
  - **Flexible** (الموصى به حديثاً): الأجهزة موارد VM عادية يمكن إدارتها فردياً، وتُوزع على مناطق الإتاحة ونطاقات الأعطال، وتصلح للأحمال ذات الحالة وغيرها.
  - **Uniform**: نسخ متطابقة من نموذج واحد، مُحسنة لأحمال كبيرة عديمة الحالة.
- **عدد النسخ:** حد أدنى وأقصى وافتراضي، وتصل المجموعة إلى مئات النسخ (حتى 1000 في الحالات الشائعة).
- **التوسع التلقائي (Autoscale)** عبر Azure Monitor: **قواعد Metrics** (مثل متوسط `Percentage CPU` فوق 70% لمدة 10 دقائق ← أضف نسخة، وتحت 30% ← احذف نسخة)، مع **فترة تهدئة (Cool down)** بين القرارات، و**ملفات جدولة** (عدد أكبر في ساعات العمل)، و**التوسع التنبؤي** للأحمال الدورية.
- **Policy التقليص (Scale-in policy):** Default أو NewestVM أو OldestVM لاختيار النسخة التي تُحذف، و**حماية النسخ (Instance protection)** لاستثناء نسخة من التقليص.
- **Policy الترقية (Upgrade policy)** لتطبيق تغييرات النموذج: Manual أو Automatic أو Rolling.
- **صحة التطبيق:** امتداد Application Health أو مسبار الـ Load Balancer، مع **الإصلاح التلقائي (Automatic repairs)** لاستبدال النسخ غير السليمة.

```mermaid
flowchart LR
    M["Azure Monitor<br/>Percentage CPU"] --> R{"المتوسط 10 دقائق"}
    R -->|"> 70%"| OUT["Scale out +1"]
    R -->|"< 30%"| IN["Scale in −1"]
    OUT --> CD["Cool down 5 دقائق"]
    IN --> CD
    CD --> M
    OUT --> LB["موازن الحمل يضيف النسخة الجديدة"]
```

#### مثال عملي

**تغيير حجم جهاز:**

```bash
az vm list-vm-resize-options --resource-group rg-corp-prod --name vm-app01 --output table
az vm resize --resource-group rg-corp-prod --name vm-app01 --size Standard_D8s_v5
```

أو بـ PowerShell، مع إيقاف وتحرير إن لم يكن الحجم متاحاً على الـ Cluster الحالي:

```powershell
$vm = Get-AzVM -ResourceGroupName rg-corp-prod -Name vm-app01
Stop-AzVM -ResourceGroupName rg-corp-prod -Name vm-app01 -Force   # Deallocate
$vm.HardwareProfile.VmSize = 'Standard_E8s_v5'
Update-AzVM -ResourceGroupName rg-corp-prod -VM $vm
Start-AzVM -ResourceGroupName rg-corp-prod -Name vm-app01
```

**مجموعة توسع بتوسع تلقائي:**

```bash
az monitor autoscale create --resource-group rg-corp-prod --resource vmss-web \
  --resource-type Microsoft.Compute/virtualMachineScaleSets --name as-vmss-web \
  --min-count 2 --max-count 10 --count 2
az monitor autoscale rule create --resource-group rg-corp-prod --autoscale-name as-vmss-web \
  --condition "Percentage CPU > 70 avg 10m" --scale out 1
az monitor autoscale rule create --resource-group rg-corp-prod --autoscale-name as-vmss-web \
  --condition "Percentage CPU < 30 avg 10m" --scale in 1
az vmss scale --resource-group rg-corp-prod --name vmss-web --new-capacity 4
```

**حساب:** نسختان بمتوسط معالج 85% تعنيان حملاً يعادل 170% من نسخة واحدة. لإنزال المتوسط تحت 70% يلزم ⌈170 ÷ 70⌉ = 3 نسخ، فيصبح المتوسط قرابة 56.7%. قاعدة «+1» تصل إلى ذلك في خطوة واحدة؛ ولو كان الحمل يقفز أسرع، فاجعل الخطوة أكبر أو الحد الأدنى أعلى.

| الحالة | النسخ | متوسط المعالج |
|---|---|---|
| قبل التوسع | 2 | 85% |
| بعد +1 | 3 | ≈ 56.7% |

#### الأخطاء الشائعة

- **تغيير الحجم في وقت العمل** دون تذكر أنه يعيد تشغيل الجهاز.
- **عدم ظهور الحجم المطلوب** والظن أنه غير موجود في المنطقة، بينما يكفي Deallocate.
- **تجاهل الحصة** فيفشل التوسع التلقائي بصمت عند الحد.
- **قواعد توسع بلا قاعدة تقليص** فتبقى النسخ وتزيد التكلفة.
- **قاعدتا توسع وتقليص متقاربتان جداً** (مثلاً 60% و55%) فتتذبذب المجموعة.
- **تخزين حالة دائمة داخل نسخ Uniform** يمكن حذفها في أي تقليص.

#### استكشاف الأعطال

1. فشل التغيير برسالة عدم توفر السعة: Deallocate ثم جرّب، أو اختر حجماً أو منطقة إتاحة أخرى، أو استخدم حجز السعة.
2. فشل بسبب الحصة: **Usage + quotas** و`az vm list-usage --location <region>`.
3. التوسع التلقائي لا يعمل: سجل تشغيل التوسع في Azure Monitor (**Run history**) والتحقق من الـ Metric ونافذة الزمن وفترة التهدئة والحد الأقصى.
4. نسخ جديدة لا تستقبل حركة: مسبار صحة الـ Load Balancer وامتداد Application Health.
5. فشل تغيير حجم جهاز Windows برسالة تمنع الانتقال بين حجم بقرص مؤقت وحجم بدونه: اختر حجماً من الفئة نفسها (بالحرف `d` أو بدونه)، أو اتبع طريقة الـ Snapshot وإنشاء جهاز جديد؛ وراجع أيضاً عدد الأقراص والبطاقات الذي يسمح به الحجم الجديد.

#### نقاط مهمة للامتحان

- تغيير الحجم **يعيد تشغيل** الجهاز؛ إن لم يظهر الحجم فـ **Deallocate** أولاً (وكل أجهزة مجموعة الإتاحة إن لزم).
- `az vm list-vm-resize-options` و`az vm resize`، أو `HardwareProfile.VmSize` + `Update-AzVM`.
- VMSS: **Flexible** (موصى به، أجهزة عادية، توزيع على المناطق) مقابل **Uniform** (نسخ متطابقة).
- التوسع التلقائي: min/max/default، قواعد Metrics، Cool down، جداول، Scale-in policy، Instance protection.
- الحصص لكل منطقة وعائلة تحد التوسع؛ وحجز السعة يضمن التوفر.

#### أسئلة مراجعة

1. الحجم `Standard_E16s_v5` لا يظهر في قائمة الأحجام المتاحة لجهاز يعمل في منطقة تدعمه. ما الحل؟
   <details><summary>الإجابة</summary>إيقاف الجهاز مع تحرير موارده (Deallocate) فتُعرض كل أحجام المنطقة، ثم تغيير الحجم وتشغيله على Cluster Hardware يدعم الحجم.</details>
2. ماذا يعني الحرفان `d` و`s` في `Standard_D4ds_v5`؟
   <details><summary>الإجابة</summary>`d` وجود قرص مؤقت محلي، و`s` دعم الأقراص Premium.</details>
3. مجموعة توسع تتأرجح بين 3 و4 نسخ كل بضع دقائق. ما الإعدادات التي تراجعها؟
   <details><summary>الإجابة</summary>المسافة بين عتبتي التوسع والتقليص (مثلاً 70% و30%)، ومدة نافذة الـ Metric، وفترة التهدئة.</details>
4. تطبيق ذو حالة يحتاج أجهزة يمكن إدارتها فردياً وتوزيعها على مناطق الإتاحة مع التوسع. أي وضع تنسيق؟
   <details><summary>الإجابة</summary>**Flexible**، لأن أجهزته موارد VM عادية قابلة للإدارة الفردية ويدعم التوزيع على المناطق.</details>
5. التوسع التلقائي وصل إلى 6 نسخ وتوقف رغم أن الحد الأقصى 10 والمعالج ما زال 90%. ما السبب المحتمل؟
   <details><summary>الإجابة</summary>حصة vCPU للعائلة أو المنطقة في الـ Subscription وصلت إلى حدها، أو لا تتوفر سعة للحجم؛ يظهر ذلك في Run history وسجل النشاط.</details>

#### اللابات وبنك الأسئلة

- لا يوجد في المستودع بعد Lab لأجهزة Azure الافتراضية أو مجموعات التوسع (يحتاج Azure Subscription)؛ الوحدة المقترحة موصوفة في [تحليل الفجوات لـ AZ-802](../../../docs/gap-analysis/az-802.md).
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/az-802/3.2.b.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).
- أقرب وحدة محلية: [وحدة Windows Server 04-04: Hyper-V](../../../windows-server/04-infrastructure-services/04-hyper-v/README.md) لمقارنة تخطيط الذاكرة والمعالج، والقسم [3.1.d](#topic-3.1.d).
- Labs إضافية لهذا الموضوع: [WIN 06-03-01](../../../windows-server/06-hybrid-and-azure/03-azure-iaas-vms/labs/win-lab-06-03-01-azure-vm-disks-network-basics/README.md) (أساسي)، [WIN 06-03-03](../../../windows-server/06-hybrid-and-azure/03-azure-iaas-vms/labs/win-lab-06-03-03-azure-vmss-flex-disk-performance/README.md) (متوسط)، [WIN 06-03-05](../../../windows-server/06-hybrid-and-azure/03-azure-iaas-vms/labs/win-lab-06-03-05-azure-vm-recovery-fault-hunt/README.md) (متقدم).

<a id="topic-3.2.c"></a>
### 3.2.c — إدارة مجموعات الإتاحة ومناطق الإتاحة (Manage availability sets and zones)

#### الشرح

في Hyper-V حققنا الإتاحة بالـ Cluster. في Azure لا تملك الـ Hardware، لكنك تحدد **كيف تُوزَّع أجهزتك** على الـ Hardware حتى لا يُسقطها عطل واحد أو صيانة واحدة معاً. وهناك مستويان:

**1. مجموعة الإتاحة (Availability set):** توزيع داخل **مركز بيانات واحد**:
- **نطاق الأعطال (Fault domain — FD):** مجموعة Hardware تشترك في مصدر طاقة ومحول شبكة. تعطلها يُسقط كل ما عليها. الحد الأقصى غالباً **3** حسب المنطقة، والقيمة الشائعة 2.
- **نطاق التحديث (Update domain — UD):** مجموعة تُعاد تشغيلها معاً أثناء صيانة Azure المخططة، ونطاق واحد فقط في كل مرة، ويُعطى النطاق المعاد تشغيله 30 دقيقة للتعافي قبل الانتقال إلى غيره. الافتراضي **5** والحد الأقصى **20**؛ ومع 5 نطاقات يوضع الجهاز السادس في نطاق الأول، والسابع في نطاق الثاني، وهكذا.
- عدد FD وUD **يُحدد عند إنشاء المجموعة ولا يتغير بعدها**.
- تضع Azure الأجهزة بالتناوب على النطاقات، فجهازان أو أكثر في المجموعة لن يكونا في FD وUD نفسيهما معاً ما أمكن.
- مع الأقراص المُدارة يجب أن تكون المجموعة من نوع **Aligned** حتى تتوزع أقراص الأجهزة على وحدات تخزين متوافقة مع نطاقات الأعطال.
- **الجهاز يُضاف إلى المجموعة عند الإنشاء فقط**؛ لا يمكن إدخال جهاز قائم أو إخراجه، والحل إعادة إنشائه من أقراصه.

**2. مناطق الإتاحة (Availability zones):** مراكز بيانات **منفصلة فعلياً** داخل المنطقة الواحدة، لكل منها طاقة وتبريد وشبكة مستقلة، وعادة **ثلاث مناطق** في المناطق الداعمة (وليست كل المناطق تدعمها). الجهاز **Zonal** يُثبت في منطقة (1 أو 2 أو 3) عند الإنشاء، وتوزيع جهازين أو أكثر على منطقتين أو أكثر يحمي من فقدان مركز بيانات كامل. والموارد المرتبطة يجب أن تكون متوافقة: **Standard public IP** و**Standard Load Balancer** المتكررة على المناطق (Zone-redundant)، وأقراص في المنطقة نفسها أو بتكرار **ZRS**.

**لا يجتمعان:** الجهاز إما في مجموعة إتاحة أو في منطقة إتاحة، لا الاثنان. والبديل الحديث الذي يجمع المزايا هو **VMSS Flexible** ([3.2.b](#topic-3.2.b)) الذي يوزع الأجهزة على المناطق ونطاقات الأعطال تلقائياً.

**اتفاقية مستوى الخدمة (SLA) لاتصال الجهاز:**

الأرقام التالية من اتفاقية مستوى الخدمة المنشورة لـ Virtual Machines (وثيقة SLA تتحدث دورياً، فراجعها قبل الالتزام بها تعاقدياً):

| التصميم | SLA |
|---|---|
| جهازان أو أكثر موزعة على منطقتي إتاحة أو أكثر في المنطقة نفسها | 99.99% |
| جهازان أو أكثر في مجموعة الإتاحة نفسها | 99.95% |
| جهاز واحد بكل أقراصه Premium SSD أو Premium SSD v2 أو Ultra | 99.9% |
| جهاز واحد بأقراص Standard SSD | 99.5% |
| جهاز واحد بأقراص Standard HDD | 95% |

**أدوات مكملة:** **مجموعة القرب (Proximity placement group)** لتقريب الأجهزة لأقل زمن استجابة (وهي عكس فكرة التوزيع، فوازن بينهما)، و**Azure Site Recovery** للتعافي بين منطقتين أو بين مناطق الإتاحة، و**الإشعارات المجدولة (Scheduled Events)** التي تُعلم الجهاز بصيانة قادمة عبر خدمة البيانات الوصفية.

**تطبيق على Windows Server:** وحدتا تحكم بالـ Domain في منطقتين مختلفتين، وServers ويب خلف Load Balancer Standard على المناطق الثلاث، وSQL Cluster أو Failover Cluster بأجهزة في مناطق مختلفة مع شاهد سحابي.

```mermaid
flowchart TB
    subgraph REG["منطقة Azure"]
        subgraph Z1["Zone 1"]
            DC1["vm-dc01"]
            W1["vm-web01"]
        end
        subgraph Z2["Zone 2"]
            DC2["vm-dc02"]
            W2["vm-web02"]
        end
        subgraph Z3["Zone 3"]
            W3["vm-web03"]
        end
        LB["Standard Load Balancer<br/>Zone-redundant"] --> W1
        LB --> W2
        LB --> W3
    end
```

#### مثال عملي

**مجموعة إتاحة لتطبيق قديم لا يدعم المناطق:**

```powershell
New-AzAvailabilitySet -ResourceGroupName rg-corp-prod -Name avset-app -Location westeurope `
    -PlatformFaultDomainCount 2 -PlatformUpdateDomainCount 5 -Sku Aligned

$cred = Get-Credential -Message 'Local administrator for the new VM'
New-AzVM -ResourceGroupName rg-corp-prod -Name vm-app02 -Location westeurope -AvailabilitySetName avset-app `
    -Image 'MicrosoftWindowsServer:WindowsServer:2025-datacenter-azure-edition:latest' -Size Standard_D4s_v5 `
    -VirtualNetworkName vnet-corp -SubnetName snet-app -Credential $cred
```

**أجهزة في مناطق:**

```bash
az vm create --resource-group rg-corp-prod --name vm-dc02 --zone 2 \
  --image MicrosoftWindowsServer:WindowsServer:2025-datacenter-azure-edition:latest \
  --size Standard_D2s_v5 --vnet-name vnet-corp --subnet snet-identity \
  --admin-username corpadmin --public-ip-address ""
```

(تطلب الـ Interface كلمة السر تفاعلياً عند حذف `--admin-password`.)

**توزيع توضيحي:** سبعة أجهزة في مجموعة FD=2 وUD=5 تُوزع تقريباً بالتناوب:

| الجهاز | UD | FD |
|---|---|---|
| 1 | 0 | 0 |
| 2 | 1 | 1 |
| 3 | 2 | 0 |
| 4 | 3 | 1 |
| 5 | 4 | 0 |
| 6 | 0 | 1 |
| 7 | 1 | 0 |

أثناء صيانة UD0 يتوقف الجهازان 1 و6 فقط، وعند تعطل FD0 يتوقف 1 و3 و5 و7 وتبقى البقية. (التوزيع الفعلي تقرره المنصة؛ الجدول لتوضيح الفكرة.)

```powershell
Get-AzVM -ResourceGroupName rg-corp-prod -Name vm-app02 -Status |
    Select-Object Name, PlatformFaultDomain, PlatformUpdateDomain
```

#### الأخطاء الشائعة

- **محاولة إضافة جهاز قائم إلى مجموعة إتاحة** أو نقله بين المناطق بتعديل خاصية.
- **جهاز واحد في مجموعة إتاحة** والظن أنه يحصل على 99.95%.
- **أجهزة في مناطق مختلفة خلف Basic public IP أو موازن Basic** غير متوافق مع المناطق.
- **وضع الجهازين المتكاملين (DC01 وDC02) في المنطقة نفسها.**
- **الخلط بين المنطقة (Region) ومنطقة الإتاحة (Availability zone).**
- **مجموعة إتاحة Classic غير Aligned** مع أقراص مُدارة.

#### استكشاف الأعطال

1. فشل الإنشاء في منطقة إتاحة: الحجم غير متوفر في تلك المنطقة؛ جرّب منطقة أخرى أو حجماً آخر (`az vm list-skus --location <region> --zone`).
2. معرفة موضع الجهاز: `Get-AzVM -Status` لـ FD وUD، أو خاصية `zones` للجهاز.
3. توقف أجهزة متعددة معاً: افحص **Resource Health** و**Service Health** لمعرفة إن كان حدثاً على مستوى المنطقة أو النطاق.
4. لا يمكن تغيير حجم جهاز في مجموعة: قد يتطلب Deallocate لكل أجهزة المجموعة.
5. الاستعداد للصيانة: راقب **Scheduled Events** من داخل الجهاز ونوافذ الصيانة في الـ Gateway.

#### نقاط مهمة للامتحان

- مجموعة الإتاحة: **FD** (عطل Hardware، حتى 3) و**UD** (صيانة، افتراضي 5 وحتى 20)، SLA **99.95%** لجهازين أو أكثر.
- مناطق الإتاحة: مراكز بيانات منفصلة، SLA **99.99%** لجهازين أو أكثر في منطقتين أو أكثر.
- الجهاز الواحد بأقراص Premium/Ultra كلها: **99.9%**.
- العضوية في مجموعة الإتاحة أو المنطقة **تُحدد عند الإنشاء**، ولا يجتمع الخياران لجهاز واحد.
- الموارد المرافقة للمناطق: **Standard** public IP وStandard Load Balancer وأقراص ZRS أو في المنطقة نفسها.

#### أسئلة مراجعة

1. تطبيق من اثنين من الـ Servers يجب أن ينجو من فقدان مركز بيانات كامل داخل المنطقة. أي خيار؟
   <details><summary>الإجابة</summary>نشر الجهازين في **منطقتي إتاحة مختلفتين** (SLA 99.99%)؛ مجموعة الإتاحة تحمي داخل مركز بيانات واحد فقط.</details>
2. جهاز إنتاج قائم ليس في مجموعة إتاحة، والمطلوب إضافته إلى avset-app. كيف؟
   <details><summary>الإجابة</summary>لا يمكن إضافته مباشرة؛ يُحذف الجهاز مع الاحتفاظ بأقراصه ثم يُعاد إنشاؤه من قرص النظام داخل مجموعة الإتاحة.</details>
3. ما الفرق بين نطاق الأعطال ونطاق التحديث؟
   <details><summary>الإجابة</summary>نطاق الأعطال يمثل عتاداً مشتركاً (طاقة وشبكة) يتعطل معاً بشكل غير مخطط، ونطاق التحديث يمثل مجموعة يُعاد تشغيلها معاً أثناء الصيانة المخططة، نطاقاً بعد نطاق.</details>
4. جهاز واحد بقرص نظام Premium SSD وقرص بيانات Standard HDD. ما SLA المنطبق؟
   <details><summary>الإجابة</summary>لا ينطبق 99.9% لأن شرطه أن تكون **كل** الأقراص Premium أو Premium v2 أو Ultra؛ ينطبق المستوى المرتبط بأضعف قرص، أي مستوى Standard HDD (95%).</details>
5. وحدتا تحكم بالـ Domain في Azure: كيف تضعهما؟
   <details><summary>الإجابة</summary>في منطقتي إتاحة مختلفتين (أو على الأقل في مجموعة إتاحة إن لم تدعم المنطقة المناطق)، بعناوين خاصة ثابتة، وكل منهما يحمل AD DS على قرص بيانات بتخزين مؤقت None.</details>

#### اللابات وبنك الأسئلة

- لا يوجد في المستودع بعد Lab لمجموعات الإتاحة والمناطق (يحتاج Azure Subscription)؛ الوحدة المقترحة موصوفة في [تحليل الفجوات لـ AZ-802](../../../docs/gap-analysis/az-802.md).
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/az-802/3.2.c.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).
- المقابل المحلي: [وحدة Windows Server 04-05: Failover Clustering](../../../windows-server/04-infrastructure-services/05-failover-clustering/README.md) والقسم [3.1.i](#topic-3.1.i).
- Labs إضافية لهذا الموضوع: [WIN 06-03-02](../../../windows-server/06-hybrid-and-azure/03-azure-iaas-vms/labs/win-lab-06-03-02-azure-availability-bastion-jit/README.md) (أساسي)، [WIN 06-03-03](../../../windows-server/06-hybrid-and-azure/03-azure-iaas-vms/labs/win-lab-06-03-03-azure-vmss-flex-disk-performance/README.md) (متوسط)، [WIN 06-03-05](../../../windows-server/06-hybrid-and-azure/03-azure-iaas-vms/labs/win-lab-06-03-05-azure-vm-recovery-fault-hunt/README.md) (متقدم).

<a id="topic-3.2.d"></a>
### 3.2.d — إدارة الوصول في الوقت المناسب (JIT) وAzure Bastion (Manage just-in-time (JIT) VM access and Azure Bastion)

#### الشرح

أكبر خطر على جهاز Windows Server في السحابة هو Port إدارة مفتوح للإنترنت: RDP على 3389 أو WinRM على 5985/5986 يتعرض لمحاولات تخمين كلمات السر على مدار الساعة. يقدم المخطط أداتين متكاملتين لإغلاق هذا الباب.

**1. الوصول في الوقت المناسب (Just-in-time VM access — JIT):**
ميزة في **Microsoft Defender for Cloud** تتطلب خطة **Defender for Servers Plan 2** على الـ Subscription. فكرتها: الـ Ports الإدارية **مغلقة دائماً**، وتُفتح **عند الطلب** لعنوان مصدر محدد ومدة محدودة، ثم تُغلق تلقائياً.
- **الآلية:** عند تفعيل JIT على جهاز، يتأكد Defender for Cloud من وجود قواعد **منع كل الوارد** للـ Ports المحددة في **مجموعة أمان الشبكة (NSG)** وفي قواعد **Azure Firewall** إن وُجد. تنبيه مهم من التوثيق: إذا كانت هناك **قواعد موجودة مسبقاً** على هذه الـ Ports فإنها **تبقى أعلى أولوية** من قواعد المنع الجديدة، وإن لم توجد تأخذ قواعد المنع الأولوية العليا. عند الموافقة على طلب (بعد التحقق من صلاحيات RBAC للطالب على الجهاز) يُسمح بالحركة الواردة على الـ Ports المختارة من عنوان IP الطالب أو مدى يحدده طوال المدة، ثم **تُعاد NSG إلى حالتها السابقة**؛ والاتصالات القائمة لا تُقطع عند انتهاء المدة.
- **الإعدادات الافتراضية:** من صفحة Defender for Cloud تُقترح الـ Ports **22 (SSH) و3389 (RDP) و5985 و5986 (WinRM)**، أما التفعيل السريع من صفحة الجهاز (**Configuration ← Enable just-in-time**) فيستخدم **3389** لأجهزة Windows أو **22** لـ Linux، مع **أقصى مدة طلب 3 ساعات** ومصدر **Any** افتراضياً. وتستطيع تعديل الـ Ports والبروتوكول والمدة والعناوين المسموح بها لكل Port.
- **غير المدعوم:** الأجهزة الكلاسيكية (Classic)، والأجهزة المحمية بـ Azure Firewall يديره **Azure Firewall Manager**؛ وAzure Firewall المدعوم يجب أن يكون في الشبكة الافتراضية نفسها ومضبوطاً بقواعد Classic لا بـ Policies Firewall Policy.
- **الطلب:** من صفحة الجهاز ← **Connect**، أو من Defender for Cloud ← **Just-in-time VM access**، أو بـ PowerShell (`Start-AzJitNetworkAccessPolicy`) أو API.
- **الصلاحيات:** يمكن منح المستخدم صلاحية **طلب** الوصول فقط (عبر دور مخصص يتضمن الإجراء `Microsoft.Security/locations/jitNetworkAccessPolicies/initiate/action` وصلاحيات القراءة اللازمة) دون أن يملك تعديل NSG نفسها.
- **التدقيق:** كل طلب يُسجل في **سجل النشاط (Activity Log)**.
- **الشرط:** أن يكون للجهاز NSG على البطاقة أو الـ Subnet، أو Azure Firewall يحميه؛ وإلا يظهر في قائمة **Unsupported**.

**2. Azure Bastion:**
خدمة PaaS مُدارة تُنشر داخل الشبكة الافتراضية، وتوفر اتصال **RDP وSSH عبر TLS على الـ Port 443** من الـ Gateway في المتصفح (HTML5) أو من العميل الأصلي، إلى العنوان **الخاص** للجهاز. لا يحتاج الجهاز عنواناً عاماً ولا Port مفتوحاً للإنترنت.
- **الـ Subnet:** كل الفئات عدا Developer تحتاج Subnet مخصصة اسمها حرفياً **`AzureBastionSubnet`** بحجم **/26 أو أكبر**، في الشبكة الافتراضية والـ Resource Group نفسيهما، ولا تحتوي موارد أخرى.
- **عنوان عام:** Bastion نفسه يحتاج **Standard public IP** بتخصيص **Static** (عدا Developer والنشر الخاص فقط Private-only في Premium).
- **الوصول عبر الشبكات المقترنة (Peered VNets):** Bastion واحد يخدم شبكات مقترنة من فئة **Basic فما فوق**؛ Developer لا يدعم الاقتران.
- **النسخ (Instances):** Basic نسختان ثابتتان (قرابة 40 RDP Session)، وStandard وPremium من 2 إلى 50 نسخة بتوسيع الـ Host، وكل نسخة تتحمل قرابة 20 RDP Session و40 SSH Session.
- **الفئات (SKUs):**

| الميزة | Developer | Basic | Standard | Premium |
|---|---|---|---|---|
| التكلفة والبنية | مجاني، بنية مشتركة، جهاز واحد في كل مرة، مناطق محدودة | مخصص، نسختان ثابتتان | مخصص، **توسيع النسخ** 2–50 (Host scaling) | كل ما في Standard |
| AzureBastionSubnet وعنوان عام | لا | نعم | نعم | الـ Subnet نعم، والعنوان العام لا في النشر الخاص |
| الشبكات المقترنة | لا | نعم | نعم | نعم |
| RDP إلى Linux وSSH إلى Windows | لا | لا | نعم | نعم |
| الاتصال من الـ Gateway | نعم | نعم | نعم | نعم |
| العميل الأصلي (`az network bastion rdp/ssh`) | لا | لا | نعم | نعم |
| الاتصال بعنوان IP (أجهزة محلية عبر VPN/ExpressRoute) | لا | لا | نعم | نعم |
| Link قابل للمشاركة، Ports مخصصة، نقل الملفات بالعميل الأصلي | لا | لا | نعم | نعم |
| تسجيل الـ Sessions، نشر خاص فقط | لا | لا | لا | نعم |

يمكن ترقية الفئة لاحقاً (تستغرق قرابة 10 دقائق)، أما **الخفض فغير مدعوم** ويتطلب حذف Bastion وإعادة إنشائه؛ والترقية من Developer تتطلب إنشاء `AzureBastionSubnet` وعنوان عام Standard ثابت. وإذا وضعت NSG على `AzureBastionSubnet` فيجب أن تسمح بالحد الأدنى من القواعد التي توثقها Microsoft: داخلياً 443 من الإنترنت ومن Tag الخدمة `GatewayManager` ومن `AzureLoadBalancer`، وخارجياً RDP/SSH إلى `VirtualNetwork` و443 إلى `AzureCloud`، إضافة إلى Ports اتصال الـ Data Plane بين نسخ Bastion.

**JIT أم Bastion؟** JIT يقلل مدة التعرض لكنه يبقي الاتصال المباشر بعنوان عام؛ Bastion يلغي العنوان العام للجهاز كلياً ويركز الوصول في نقطة واحدة قابلة للتدقيق. والأفضل غالباً **Bastion للأجهزة بلا عناوين عامة**، وJIT حيث يلزم وصول مباشر استثنائي، ويمكن الجمع بينهما. ويُكمل ذلك **مصادقة Microsoft Entra** وMFA وPolicies الوصول المشروط حيثما أمكن.

```mermaid
sequenceDiagram
    participant A as المسؤول (متصفح أو az CLI)
    participant B as Azure Bastion (AzureBastionSubnet)
    participant V as vm-app01 (عنوان خاص فقط)
    A->>B: TLS 443 (مصادقة Entra ID + RBAC على البوابة)
    B->>V: RDP 3389 داخل الشبكة الافتراضية
    Note over V: لا عنوان عام ولا قاعدة NSG من الإنترنت
```

#### مثال عملي

**نشر Bastion بفئة Standard مع العميل الأصلي:**

```bash
az network vnet subnet create --resource-group rg-corp-prod --vnet-name vnet-corp \
  --name AzureBastionSubnet --address-prefixes 10.20.255.0/26
az network public-ip create --resource-group rg-corp-prod --name pip-bastion --sku Standard --allocation-method Static
az network bastion create --resource-group rg-corp-prod --name bas-corp --vnet-name vnet-corp \
  --public-ip-address pip-bastion --sku Standard --enable-tunneling true --location westeurope

# اتصال RDP بالعميل الأصلي من محطة Windows
az network bastion rdp --resource-group rg-corp-prod --name bas-corp \
  --target-resource-id $(az vm show -g rg-corp-prod -n vm-app01 --query id -o tsv)
```

**حساب الـ Subnet:** `/26` = 64 عنواناً، تحجز Azure منها 5، فيبقى 59 عنواناً لنسخ Bastion عند التوسيع.

**تفعيل JIT بـ PowerShell (Az.Security):**

```powershell
$vmId = (Get-AzVM -ResourceGroupName rg-corp-prod -Name vm-app01).Id
$policy = @(@{
    id    = $vmId
    ports = @(@{ number = 3389; protocol = '*'; allowedSourceAddressPrefix = @('*'); maxRequestAccessDuration = 'PT3H' })
})
Set-AzJitNetworkAccessPolicy -Kind 'Basic' -Location 'westeurope' -Name 'default' `
    -ResourceGroupName rg-corp-prod -VirtualMachine $policy

# طلب وصول لمدة ساعة من عنوان مكتب المسؤول
$req = @(@{
    id    = $vmId
    ports = @(@{ number = 3389; endTimeUtc = (Get-Date).ToUniversalTime().AddHours(1).ToString('o'); allowedSourceAddressPrefix = @('203.0.113.25') })
})
Start-AzJitNetworkAccessPolicy -ResourceId "/subscriptions/<sub-id>/resourceGroups/rg-corp-prod/providers/Microsoft.Security/locations/westeurope/jitNetworkAccessPolicies/default" -VirtualMachine $req
```

نتيجة تمثيلية في NSG أثناء صلاحية الطلب (مبسطة؛ الأسماء والأولويات الفعلية يحددها Defender for Cloud):

| الأولوية | الاسم | الـ Port | المصدر | الإجراء |
|---|---|---|---|---|
| 100 | SecurityCenter-JITRule-…-allow | 3389 | 203.0.113.25 | Allow |
| 1000 | SecurityCenter-JITRule-…-deny | 3389 | Any | Deny |

#### الأخطاء الشائعة

- **تسمية الـ Subnet بغير `AzureBastionSubnet`** أو جعلها أصغر من /26.
- **NSG على AzureBastionSubnet تحجب Ports التحكم** فيفشل النشر أو الاتصال.
- **توقع العميل الأصلي أو الاتصال بعنوان IP في فئة Basic.**
- **تفعيل JIT دون خطة Defender for Servers Plan 2** أو على جهاز بلا NSG/Azure Firewall.
- **قاعدة NSG يدوية تسمح بـ 3389 من Any** بأولوية أعلى، فتُبطل JIT عملياً.
- **إبقاء عنوان عام على الجهاز بعد نشر Bastion** بلا حاجة.

#### استكشاف الأعطال

1. Bastion لا يتصل: تحقق من حالة المورد، ومن أن الجهاز يعمل وأن RDP مفعّل في Windows وWindows Firewall يسمح به من مدى `AzureBastionSubnet`.
2. افحص NSG على الـ Subnet للجهاز: يجب السماح بـ 3389/22 من مدى Bastion، وأداة **Effective security rules** على بطاقة الجهاز.
3. العميل الأصلي يرفض: الفئة Standard/Premium، وخيار **Native client support** مفعّل، وإصدار Azure CLI حديث، ودور RBAC يسمح بقراءة الجهاز وBastion.
4. طلب JIT ينجح لكن الاتصال يفشل: تحقق أن عنوان المصدر الحقيقي (بعد NAT في المكتب) هو المسموح، وأنه لا توجد NSG أخرى على مستوى الـ Subnet تحجب.
5. مراجعة التدقيق: Activity Log لعمليات `Initiate JIT Network Access Policy`، وسجلات تشخيص Bastion للـ Sessions.

#### نقاط مهمة للامتحان

- JIT جزء من **Defender for Cloud** ويحتاج **Defender for Servers Plan 2**، ويعمل بتعديل **NSG** أو **Azure Firewall**.
- JIT Ports المقترحة **22 و3389 و5985 و5986** (والتفعيل السريع من صفحة الجهاز: 3389 لـ Windows أو 22 لـ Linux)، وأقصى مدة افتراضية **3 ساعات**.
- قواعد NSG الموجودة مسبقاً على الـ Port تبقى **أعلى أولوية** من قواعد منع JIT، فراجعها.
- Bastion: Subnet **`AzureBastionSubnet` بحجم /26 على الأقل**، واتصال **TLS 443**، والجهاز بلا عنوان عام.
- **Standard** يضيف العميل الأصلي والاتصال بعنوان IP وتوسيع النسخ والـ Link القابل للمشاركة؛ **Premium** يضيف تسجيل الـ Sessions والنشر الخاص.
- Bastion يخدم الشبكات **المقترنة** من فئة Basic فما فوق.

#### أسئلة مراجعة

1. مدقق أمني يطلب إزالة كل العناوين العامة من الأجهزة مع إبقاء RDP للمسؤولين من الـ Gateway. ما الحل؟
   <details><summary>الإجابة</summary>نشر **Azure Bastion** في `AzureBastionSubnet` (‏/26 أو أكبر) والاتصال من الـ Gateway عبر TLS 443 إلى العناوين الخاصة، ثم حذف العناوين العامة من الأجهزة.</details>
2. فريق يستخدم `mstsc` من محطاته ويريد ذلك عبر Bastion. أي فئة وأي إعداد؟
   <details><summary>الإجابة</summary>فئة **Standard** أو أعلى مع تفعيل **Native client support**، ثم `az network bastion rdp`.</details>
3. مقاول يجب أن يصل إلى جهاز عبر RDP ساعتين فقط من عنوان مكتبه، دون أن يعدّل NSG بنفسه. ما الأداة؟
   <details><summary>الإجابة</summary>**JIT VM access**: يُمنح دوراً يسمح بطلب الوصول فقط، فيضيف Defender for Cloud قاعدة سماح مؤقتة لعنوانه بأولوية أعلى من قاعدة المنع ثم يحذفها بعد ساعتين.</details>
4. فُعّل JIT لكن الـ Port 3389 بقي مفتوحاً للإنترنت دائماً. ما السبب المحتمل؟
   <details><summary>الإجابة</summary>قاعدة NSG يدوية تسمح بـ 3389 من أي مصدر بأولوية أعلى (رقم أقل) من قاعدة منع JIT، أو NSG أخرى على مستوى الـ Subnet؛ يجب حذفها.</details>
5. Bastion في شبكة المحور (Hub)، والأجهزة في Subnet مقترنة (Spoke). هل يلزم Bastion ثانٍ؟
   <details><summary>الإجابة</summary>لا، Bastion من فئة Basic فما فوق يصل إلى الأجهزة في الشبكات المقترنة، بشرط السماح بالحركة من مدى Bastion في NSG.</details>

#### اللابات وبنك الأسئلة

- لا يوجد في المستودع بعد Lab لـ JIT وBastion (يحتاج Azure Subscription وخطة Defender for Servers)؛ الوحدة المقترحة موصوفة في [تحليل الفجوات لـ AZ-802](../../../docs/gap-analysis/az-802.md).
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/az-802/3.2.d.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).
- المقابل المحلي لتقوية الوصول الإداري: [وحدة Windows Firewall](../../../windows-server/03-network-services/04-windows-firewall/README.md)، و[وحدة التقوية وPolicies الأمان](../../../windows-server/05-security-and-troubleshooting/01-hardening-and-security-policies/README.md).
- Labs إضافية لهذا الموضوع: [WIN 06-03-02](../../../windows-server/06-hybrid-and-azure/03-azure-iaas-vms/labs/win-lab-06-03-02-azure-availability-bastion-jit/README.md) (أساسي)، [WIN 06-03-04](../../../windows-server/06-hybrid-and-azure/03-azure-iaas-vms/labs/win-lab-06-03-04-azure-vm-network-secure-access/README.md) (متوسط)، [WIN 06-03-05](../../../windows-server/06-hybrid-and-azure/03-azure-iaas-vms/labs/win-lab-06-03-05-azure-vm-recovery-fault-hunt/README.md) (متقدم).

<a id="topic-3.2.e"></a>
### 3.2.e — إدارة إعدادات الشبكة لأجهزة Azure الافتراضية (Manage Azure Virtual Machines network configuration)

#### الشرح

كل جهاز Azure متصل بشبكة افتراضية (**Virtual Network — VNet**) عبر **بطاقة شبكة (Network interface — NIC)** هي مورد مستقل. فهم العلاقة بين هذه الموارد هو مفتاح الموضوع.

**الشبكة الافتراضية والـ Subnets:** VNet بمدى خاص (مثل `10.20.0.0/16`) مقسوم إلى **Subnets**. تحجز Azure **5 عناوين** في كل Subnet: عنوان الشبكة، و`.1` للـ Default Gateway، و`.2` و`.3` لخدمة DNS في Azure، وعنوان الـ Broadcast الأخير. أصغر Subnet `/29` (3 عناوين صالحة).

**بطاقة الشبكة وإعدادات IP:**
- لكل جهاز بطاقة **أساسية (Primary)** واحدة على الأقل، ويمكن إضافة بطاقات **ثانوية** حسب حد حجم الجهاز. البطاقات كلها في **الشبكة الافتراضية نفسها** (وقد تكون في Subnets مختلفة). وإضافة بطاقة أو إزالتها تتطلب أن يكون الجهاز **متوقفاً مع تحرير موارده**.
- لكل بطاقة **إعداد IP (IP configuration)** أو أكثر. **العنوان الخاص** إما **Dynamic** أو **Static** — والمعنى في Azure أن العنوان محجوز للبطاقة، وليس أن تكتبه داخل Windows. **داخل Windows تبقى البطاقة على DHCP دائماً**؛ كتابة عنوان ثابت يدوياً داخل النظام قد تقطع الاتصال بالجهاز.
- **العنوان العام (Public IP):** مورد مستقل يُربط بإعداد IP. الفئة الحالية **Standard**: ثابت، **مغلق افتراضياً** حتى تسمح NSG بالحركة، ويدعم المناطق. أما فئة Basic فقد أُوقفت.
- **إعادة توجيه IP (IP forwarding):** خيار على البطاقة يسمح للجهاز بتمرير حركة ليست موجهة إليه، لازم لأجهزة الشبكة الافتراضية (NVA) أو لـ Windows Server يعمل موجهاً، مع تفعيل التوجيه داخل النظام أيضاً.
- **الشبكة المسرّعة (Accelerated networking):** تقنية SR-IOV تتجاوز الـ Virtual Switch على الـ Host لأقل زمن استجابة وأعلى إنتاجية وأقل استهلاك للمعالج. مدعومة في معظم الأحجام بمعالجين فأكثر، وتُفعّل عند الإنشاء أو والجهاز متوقف.

**DNS:** افتراضياً يستخدم الجهاز **DNS المقدم من Azure** عبر العنوان الافتراضي **`168.63.129.16`**. لبيئة Active Directory تُضبط **DNS Servers مخصصة** على مستوى **الشبكة الافتراضية** (أو البطاقة، وإعداد البطاقة يتقدم على الشبكة) لتشير إلى الـ Domain Controllers، ويلتقط الجهاز التغيير بعد إعادة التشغيل أو تجديد DHCP. ولا تحجب العنوان `168.63.129.16` لأنه يخدم أيضاً DHCP ومسبارات الصحة وAgent الجهاز.

**مجموعات أمان الشبكة (NSGs):** قوائم قواعد ذات حالة (Stateful) تُربط **بالـ Subnet** أو **بالبطاقة** أو بكليهما. للحركة الواردة تُقيَّم قواعد الـ Subnet أولاً ثم البطاقة، وللصادرة العكس، ويجب أن يسمح المستويان. القواعد المخصصة بأولوية **100 إلى 4096** (الأقل رقماً يُقيَّم أولاً، وأول تطابق يُنهي التقييم)، والقواعد الافتراضية في نطاق **65000–65500**: السماح داخل الشبكة الافتراضية (`AllowVnetInBound`)، والسماح من Azure Load Balancer، ثم **منع كل وارد** (`DenyAllInBound`)؛ وفي الصادر يُسمح بالإنترنت افتراضياً. وتستخدم القواعد **Tags الخدمات (Service tags)** مثل `Internet` و`VirtualNetwork` و`AzureLoadBalancer`، و**مجموعات أمان التطبيقات (ASGs)** لتجميع الأجهزة حسب الدور (مثل `asg-web`) بدل العناوين.

**التوجيه والاتصال الصادر:** مسارات النظام الافتراضية تربط الـ Subnets ببعضها وبالإنترنت، و**الـ Routing Tables المخصصة (UDR)** تفرض مروراً بـ Firewall. **الوصول الصادر الافتراضي (Default outbound access):** الجهاز بلا طريقة خروج صريحة كان يحصل تلقائياً على عنوان عام تملكه Microsoft وقد يتغير دون إشعار. ومع إصدارات API Interface الصادرة بعد **31 مارس 2026** صارت الـ Subnets في **الشبكات الافتراضية الجديدة خاصة (Private subnets) افتراضياً** (`defaultOutboundAccess = false`، والـ Gateway تفعل ذلك من قبل)، فلا يصل الجهاز فيها إلى الإنترنت أو نقاط Microsoft العامة دون طريقة صريحة، بما في ذلك **تنشيط Windows وWindows Update**. الشبكات القائمة لا تتغير ما لم تُجعل شبكاتها الفرعية خاصة يدوياً (ويلزم Deallocate للأجهزة كي يسري التغيير). الطرق الصريحة: **NAT Gateway** على الـ Subnet (الموصى بها غالباً)، أو Load Balancer Standard بقواعد صادرة، أو عنوان عام Standard على بطاقة الجهاز، أو Firewall/NVA عبر UDR. وأجهزة VMSS بوضع Flexible لا تحصل على وصول صادر افتراضي أصلاً.

**أدوات Network Watcher:** **IP flow verify** (هل تسمح NSG بـ Packet معينة؟)، و**Effective security rules** و**Effective routes** على البطاقة، و**Connection troubleshoot**، و**Next hop**.

```mermaid
flowchart LR
    I["الإنترنت"] --> PIP["Standard public IP"]
    PIP --> NSGS["NSG الشبكة الفرعية"]
    NSGS --> NSGN["NSG البطاقة"]
    NSGN --> NIC["nic-vm-web01<br/>10.20.1.10 (Static)<br/>Accelerated networking"]
    NIC --> VM["vm-web01 (DHCP داخل Windows)"]
    VM -->|"DNS"| DC["DCs: 10.20.0.4 و10.20.0.5<br/>(DNS مخصص على VNet)"]
```

#### مثال عملي

**التخطيط:**

| الـ Subnet | المدى | العناوين | الصالحة بعد حجز Azure |
|---|---|---|---|
| snet-identity | 10.20.0.0/24 | 256 | 251 |
| snet-app | 10.20.1.0/24 | 256 | 251 |
| AzureBastionSubnet | 10.20.255.0/26 | 64 | 59 |

**التنفيذ بـ Azure CLI:**

```bash
# DNS مخصص على مستوى الشبكة الافتراضية يشير إلى وحدتي التحكم
az network vnet update --resource-group rg-corp-prod --name vnet-corp --dns-servers 10.20.0.4 10.20.0.5

# عنوان خاص ثابت لبطاقة خادم الويب
az network nic ip-config update --resource-group rg-corp-prod --nic-name nic-vm-web01 \
  --name ipconfig1 --private-ip-address 10.20.1.10

# مجموعة أمان تطبيقات وقاعدة NSG لـ HTTPS
az network asg create --resource-group rg-corp-prod --name asg-web
az network nic ip-config update --resource-group rg-corp-prod --nic-name nic-vm-web01 \
  --name ipconfig1 --application-security-groups asg-web
az network nsg rule create --resource-group rg-corp-prod --nsg-name nsg-snet-app --name Allow-HTTPS-Web \
  --priority 200 --direction Inbound --access Allow --protocol Tcp \
  --source-address-prefixes Internet --destination-asgs asg-web --destination-port-ranges 443

# الشبكة المسرّعة (الجهاز متوقف مع تحرير الموارد)
az vm deallocate --resource-group rg-corp-prod --name vm-web01
az network nic update --resource-group rg-corp-prod --name nic-vm-web01 --accelerated-networking true
az vm start --resource-group rg-corp-prod --name vm-web01

# التحقق
az network nic list-effective-nsg --resource-group rg-corp-prod --name nic-vm-web01 --output table
az network watcher test-ip-flow --resource-group rg-corp-prod --vm vm-web01 --direction Inbound \
  --protocol TCP --local 10.20.1.10:443 --remote 198.51.100.20:50000
```

مخرجات تمثيلية لاختبار IP flow verify:

```text
Access    RuleName
--------  ----------------------------------------------
Allow     securityRules/Allow-HTTPS-Web
```

داخل Windows بعد تغيير DNS:

```powershell
ipconfig /renew
Get-DnsClientServerAddress -AddressFamily IPv4 | Select-Object InterfaceAlias, ServerAddresses
```

#### الأخطاء الشائعة

- **ضبط عنوان IP ثابت يدوياً داخل Windows** بدل حجزه في إعداد البطاقة، فيفقد الجهاز اتصاله.
- **نسيان أن العنوان العام Standard مغلق افتراضياً** حتى تسمح NSG.
- **قاعدة سماح في NSG البطاقة مع منع في NSG الـ Subnet** والاستغراب من الحجب.
- **إضافة بطاقة ثانية والجهاز يعمل** أو من شبكة افتراضية أخرى.
- **حجب `168.63.129.16`** بـ Firewall داخلي فيتعطل DNS وتقارير صحة الـ Agent.
- **ضبط DNS مخصص يشير إلى DCs غير متاحة** فيفقد كل جهاز في الشبكة حل الأسماء.

#### استكشاف الأعطال

1. الحركة محجوبة: **IP flow verify** يعطي اسم القاعدة الحاجبة، ثم **Effective security rules** على البطاقة لرؤية الدمج بين المستويين.
2. المسار خاطئ: **Effective routes** و**Next hop** لكشف UDR تمرر الحركة إلى جهاز غير متاح.
3. لا يوجد اتصال RDP بعد إعداد شبكي خاطئ داخل Windows: من الـ Gateway **Reset password ← Reset configuration only** أو **Run command** أو **Serial console** لإعادة البطاقة إلى DHCP.
4. حل الأسماء: `Resolve-DnsName` داخل الجهاز، والتحقق من إعداد DNS للشبكة والبطاقة وأنه أُعيد التشغيل أو التجديد.
5. أداء الشبكة: تحقق من تفعيل الشبكة المسرّعة داخل Windows (`Get-NetAdapter` يُظهر بطاقة Mellanox/MANA بجانب بطاقة Hyper-V حسب الـ Hardware) ومن حد الـ Bandwidth لحجم الجهاز.

#### نقاط مهمة للامتحان

- Azure تحجز **5 عناوين** في كل Subnet؛ أصغر Subnet **/29**.
- العنوان الخاص **Static** يُضبط في إعداد البطاقة؛ **داخل Windows تبقى البطاقة DHCP**.
- إضافة/إزالة بطاقة وتفعيل الشبكة المسرّعة تتطلب **إيقاف الجهاز مع تحرير الموارد**؛ كل البطاقات في الشبكة الافتراضية نفسها.
- NSG: أولوية مخصصة **100–4096**، الافتراضية 65000–65500 وتنتهي بـ **DenyAllInBound**؛ الوارد يمر بـ NSG الـ Subnet ثم البطاقة.
- DNS المخصص على **الشبكة الافتراضية أو البطاقة** يشير إلى DCs؛ عنوان منصة Azure **168.63.129.16**.
- الـ Subnets في VNets الجديدة **خاصة افتراضياً** (منذ API ما بعد 31 مارس 2026): خطط لخروج صريح بـ **NAT Gateway** أو موازن Standard أو عنوان عام.

#### أسئلة مراجعة

1. Domain Controller في Azure يجب أن يبقى عنوانها 10.20.0.4 دائماً. كيف تضبطه؟
   <details><summary>الإجابة</summary>في إعداد IP للبطاقة في Azure بنمط **Static** و`10.20.0.4`، مع إبقاء Windows على DHCP؛ ثم ضبط هذا العنوان كـ DNS Server مخصص على الشبكة الافتراضية.</details>
2. أضفت قاعدة سماح لـ 443 في NSG البطاقة، لكن الحركة ما زالت محجوبة. ما الذي تفحصه؟
   <details><summary>الإجابة</summary>NSG المرتبطة بالـ Subnet؛ الحركة الواردة تُقيَّم هناك أولاً ويجب أن تسمح بها أيضاً. **IP flow verify** يحدد القاعدة الحاجبة.</details>
3. كم عنواناً صالحاً للأجهزة في Subnet `/27`؟
   <details><summary>الإجابة</summary>32 − 5 = **27** عنواناً.</details>
4. تريد إضافة بطاقة شبكة ثانية لجهاز في Subnet للـ Backup. ما الشروط؟
   <details><summary>الإجابة</summary>أن يسمح حجم الجهاز بعدد البطاقات، وأن تكون الـ Subnet في **الشبكة الافتراضية نفسها**، وأن يكون الجهاز **متوقفاً مع تحرير موارده** أثناء الإضافة.</details>
5. Servers ويب متعددة في الـ Subnet نفسها يتغير عددها، وتريد قاعدة NSG لا تعتمد على العناوين. ما الأداة؟
   <details><summary>الإجابة</summary>**مجموعة أمان التطبيقات (ASG)** مثل `asg-web` تُربط بها بطاقات الـ Servers، وتكون وجهة القاعدة هي الـ ASG.</details>
6. غيرت DNS Servers في الشبكة الافتراضية، لكن جهازاً قائماً ما زال يستخدم DNS الخاص بـ Azure. لماذا؟
   <details><summary>الإجابة</summary>الجهاز يأخذ إعداد DNS من DHCP؛ يلزم تجديد العنوان (`ipconfig /renew`) أو إعادة تشغيل الجهاز، أو أن البطاقة نفسها تحمل إعداد DNS يتقدم على إعداد الشبكة.</details>

#### اللابات وبنك الأسئلة

- لا يوجد في المستودع بعد Lab لشبكات أجهزة Azure (يحتاج Azure Subscription)؛ الوحدة المقترحة موصوفة في [تحليل الفجوات لـ AZ-802](../../../docs/gap-analysis/az-802.md).
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/az-802/3.2.e.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).
- مفاهيم محلية مقابلة: [وحدة DNS Server](../../../windows-server/03-network-services/01-dns-server/README.md)، و[وحدة Windows Firewall](../../../windows-server/03-network-services/04-windows-firewall/README.md)، والقسم [3.1.k](#topic-3.1.k) عن بطاقات Hyper-V.
- مراجعة العناوين والـ Subnets: [CCNA 1.6 — عناوين IPv4 والـ Subnets](../ccna-200-301-v1.1/01-network-fundamentals.md#topic-1.6).
- Labs إضافية لهذا الموضوع: [WIN 06-03-01](../../../windows-server/06-hybrid-and-azure/03-azure-iaas-vms/labs/win-lab-06-03-01-azure-vm-disks-network-basics/README.md) (أساسي)، [WIN 06-03-04](../../../windows-server/06-hybrid-and-azure/03-azure-iaas-vms/labs/win-lab-06-03-04-azure-vm-network-secure-access/README.md) (متوسط)، [WIN 06-03-05](../../../windows-server/06-hybrid-and-azure/03-azure-iaas-vms/labs/win-lab-06-03-05-azure-vm-recovery-fault-hunt/README.md) (متقدم).
