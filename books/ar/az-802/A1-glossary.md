## الملحق A1 — قاموس المصطلحات (Glossary)

يجمع هذا القاموس المصطلحات التقنية التي وردت في فصول الكتاب السبعة (من 1.1.a إلى 7.3.g)، مرتبة أبجدياً حسب الاسم الإنجليزي، لأن الامتحان وشاشات Windows Admin Center وبوابة Azure وأسماء الـ Cmdlets ورسائل الأخطاء كلها بالإنجليزية. لكل مصطلح: اسمه الإنجليزي، واختصاره إن وُجد، وشرح مختصر بعربية واضحة، وLink إلى القسم الذي يشرحه بالتفصيل أو يستخدمه في مثال عملي. الشرح هنا تذكير سريع وليس بديلاً عن القسم نفسه؛ فأسئلة AZ-802 نادراً ما تكون «ما تعريف كذا؟» وكثيراً ما تكون سيناريو يطلب منك اختيار الحل أو الأداة المناسبة.

**كيف تستخدم هذا الملحق؟**

- **أثناء القراءة:** إذا صادفت مصطلحاً غير واضح، ابحث عنه هنا (Ctrl+F في المتصفح أو في ملف PDF)، ثم افتح الـ Link في العمود الأخير لترى المصطلح في سياقه.
- **للمراجعة الذاتية:** غطِّ عمود «المعنى بالعربية» وحاول شرح كل مصطلح بكلماتك، ثم غطِّ عمود المصطلح واقرأ الشرح وحاول تسميته؛ هكذا تُبنى أسئلة المطابقة والسحب والإفلات عادةً.
- **الاختصارات المتشابهة:** انتبه لاختصارات يكثر الخلط بينها: NLA بمعنى Network Level Authentication في RDP وNLA بمعنى Network Location Awareness التي تختار Firewall profile، وRDC بمعنى Remote Differential Compression في DFSR وRDC بمعنى Remote Desktop Connection، وDC بمعنى Domain Controller وDC agent في Entra Password Protection، وD2 وD4 في استعادة SYSVOL (غير مرجعية ومرجعية).
- **الأسماء الجديدة والقديمة:** غيّرت Microsoft أسماء كثيرة: Azure AD أصبح Microsoft Entra ID، وWindows Defender Application Control أصبح App Control for Business، وGuest Configuration أصبح Machine Configuration، وUpdate Management في Azure Automation حل محله Azure Update Manager، وLog Analytics agent (MMA) حل محله Azure Monitor Agent. ستجد الأسماء القديمة هنا لأنها ما زالت في أسماء بعض الـ Cmdlets (مثل AzureADPasswordProtection) وفي الوثائق القديمة.
- **القيم الافتراضية:** الأرقام المذكورة (Ports وفترات ومدد وحدود) هي القيم الموثقة لـ Windows Server 2025 وخدمات Azure كما شرحتها الفصول، وقد تتغير بين الإصدارات وتحديثات الخدمات السحابية. الأوامر نفسها مجمّعة في [الملحق A2](A2-command-reference.md)، وخطة المذاكرة في [الملحق A3](A3-exam-guide.md).

الفهرس الحرفي: [0–9](#gl-0-9) · [A](#gl-a) · [B](#gl-b) · [C](#gl-c) · [D](#gl-d) · [E](#gl-e) · [F](#gl-f) · [G](#gl-g) · [H](#gl-h) · [I](#gl-i) · [J](#gl-j) · [K](#gl-k) · [L](#gl-l) · [M](#gl-m) · [N](#gl-n) · [O](#gl-o) · [P](#gl-p) · [Q](#gl-q) · [R](#gl-r) · [S](#gl-s) · [T](#gl-t) · [U](#gl-u) · [V](#gl-v) · [W](#gl-w) · [Z](#gl-z)

عدد المصطلحات في هذا الإصدار: **503** مصطلحاً، وكلها مرتبطة بأقسام المخطط الرسمي في الفصول من 1 إلى 7.


<a id="gl-0-9"></a>

### 0–9

| المصطلح (English) | الاختصار | المعنى بالعربية | انظر القسم |
|---|---|---|---|
| 168.63.129.16 | — | عنوان Azure الافتراضي (WireServer) لـ DNS المقدَّم من Azure وفحوص الصحة ووكيل الـ VM. | [4.1.d](04-networking.md#topic-4.1.d) |

<a id="gl-a"></a>

### A

| المصطلح (English) | الاختصار | المعنى بالعربية | انظر القسم |
|---|---|---|---|
| Accelerated Networking | — | تمرير SR-IOV في Azure يقلل زمن الاستجابة ويرفع الأداء، ويُفعّل على NIC جهاز موقوف (Deallocated) غالباً. | [3.2.e](03-virtual-machines.md#topic-3.2.e) |
| Access control entry | ACE | عنصر في قائمة الأذونات (ACL) يمنح حقاً أو يمنعه لهوية على كائن أو نوع كائنات أو خاصية. | [6.2.h](06-security.md#topic-6.2.h) |
| Access tier | — | فئة مشاركة Azure Files القياسية: Transaction optimized أو Hot أو Cool، تُوازن بين تكلفة التخزين وتكلفة العمليات. | [5.1.a](05-storage-and-files.md#topic-5.1.a) |
| Access-based enumeration | ABE | إخفاء الملفات والمجلدات التي لا يملك المستخدم حق قراءتها عند تصفح المشاركة. | [5.2.a](05-storage-and-files.md#topic-5.2.a) |
| Account is sensitive and cannot be delegated | — | خيار حساب يمنع تفويض اعتماده إلى أي خدمة، مناسب لكل حسابات المسؤولين. | [6.2.f](06-security.md#topic-6.2.f) |
| Account lockout | — | قفل الحساب بعد عدد محاولات فاشلة خلال نافذة مراقبة، لمدة محددة أو حتى فك القفل يدوياً. | [6.2.a](06-security.md#topic-6.2.a) |
| Account Operators | — | مجموعة مدمجة قديمة تدير الحسابات وتسجل الدخول إلى الـ DCs؛ يُنصح بإبقائها فارغة. | [6.2.g](06-security.md#topic-6.2.g) |
| Action group | — | قائمة إجراءات وإشعارات (بريد، SMS، Webhook، Runbook…) تستدعيها قواعد التنبيه. | [7.1.g](07-monitoring-troubleshooting.md#topic-7.1.g) |
| Active Directory Domain Services | AD DS | خدمة الدليل في Windows Server: قاعدة بيانات موزعة للهويات (المستخدمين والحواسيب والمجموعات) مع المصادقة بـ Kerberos وNTLM وإدارة الإعداد بـ Group Policy. | [1.1.a](01-ad-ds.md#topic-1.1.a) |
| Active Directory-integrated zone | — | منطقة DNS مخزنة في قاعدة AD DS تُنسخ معها وتدعم التحديث الديناميكي الآمن وتعدد الـ Primaries. | [4.1.a](04-networking.md#topic-4.1.a) |
| AD DS site | — | كائن يمثل موقعاً مادياً متصلاً بشبكة سريعة؛ يُستخدم لتوجيه الـ Clients إلى أقرب DC وللتحكم في النسخ بين المواقع. | [1.2.b](01-ad-ds.md#topic-1.2.b) |
| AD Recycle Bin | — | ميزة اختيارية على مستوى الـ Forest تحفظ الكائن المحذوف بكل خصائصه وعضوياته طوال Deleted object lifetime؛ لا تُعطل بعد التفعيل. | [7.3.a](07-monitoring-troubleshooting.md#topic-7.3.a) |
| adminCount | — | خاصية تُضبط على 1 للكائنات التي كانت عضواً في مجموعة محمية، وتبقى بعد الإزالة ما لم تُنظف. | [6.2.g](06-security.md#topic-6.2.g) |
| administrators_authorized_keys | — | ملف المفاتيح العامة لأعضاء مجموعة Administrators في Windows OpenSSH، ويجب أن تقتصر أذوناته على Administrators وSYSTEM. | [2.1.c](02-hybrid-workloads.md#topic-2.1.c) |
| AdminSDHolder | — | كائن قالب تُنسخ أذوناته كل 60 دقيقة (عملية SDProp) إلى الحسابات والمجموعات المحمية، فتُلغى أي أذونات مفوضة عليها. | [6.2.g](06-security.md#topic-6.2.g) |
| ADMX | — | ملفات قوالب إدارية بصيغة XML تعرّف إعدادات السجل في Administrative Templates، ومعها ملفات اللغة ADML. | [1.4.a](01-ad-ds.md#topic-1.4.a) |
| Advanced Audit Policy | — | إعدادات تدقيق تفصيلية (أكثر من 50 فئة فرعية) تتغلب على إعدادات التدقيق القديمة عند تفعيل خيار الفرض. | [6.1.e](06-security.md#topic-6.1.e) |
| AGDLP | — | نمط تصميم المجموعات: الحسابات (A) في Global groups (G)، وهذه في Domain Local groups (DL) التي تُمنح الأذونات (P)؛ ومع الـ Forests المتعددة AGUDLP. | [1.3.a](01-ad-ds.md#topic-1.3.a) |
| Aggregated policy | — | سياسة Storage QoS تتشارك حدودها كل الأقراص المرتبطة بها معاً. | [5.3.g](05-storage-and-files.md#topic-5.3.g) |
| Aging and scavenging | — | إزالة السجلات الديناميكية القديمة تلقائياً بعد فترتي No-refresh وRefresh (7 أيام لكل منهما افتراضياً) مع تفعيل الكنس على الـ Server. | [4.1.b](04-networking.md#topic-4.1.b) |
| Alert processing rule | — | قاعدة تعدل التنبيهات المطلقة: كتم الإشعارات أثناء الصيانة أو إضافة Action groups. | [7.1.g](07-monitoring-troubleshooting.md#topic-7.1.g) |
| Alert rule | — | قاعدة في Azure Monitor تراقب إشارة (Metric أو Log search أو Activity log) وتطلق تنبيهاً بشدة من Sev0 إلى Sev4. | [7.1.g](07-monitoring-troubleshooting.md#topic-7.1.g) |
| Allocation unit size | — | حجم الكتلة (Cluster) في نظام الملفات؛ 64 KB شائع لأحمال الملفات الكبيرة وقواعد البيانات وVHDX. | [5.3.a](05-storage-and-files.md#topic-5.3.a) |
| Allowed RODC Password Replication Group | — | مجموعة مدمجة في Domain تُضاف إلى قائمة السماح في PRP لكل RODC، وهي فارغة افتراضياً. | [1.1.d](01-ad-ds.md#topic-1.1.d) |
| Allowed to Authenticate | — | حق موسّع على كائن الحاسوب يُمنح لمستخدمي Forest موثوق عند استخدام Selective authentication. | [1.2.a](01-ad-ds.md#topic-1.2.a) |
| Anti-affinity | — | خاصية AntiAffinityClassNames تطلب من الـ Cluster ألا يضع أجهزة متماثلة (مثل اثنين من الـ DCs) على Node واحد. | [3.1.i](03-virtual-machines.md#topic-3.1.i) |
| APIPA | — | عنوان 169.254.0.0/16 يأخذه Client Windows ذاتياً حين لا يجد DHCP Server؛ ظهوره يعني فشل الحصول على عنوان. | [4.2.b](04-networking.md#topic-4.2.b) |
| App Control for Business | — | التحكم بالتطبيقات في Windows (الاسم السابق WDAC): سياسات Code Integrity تسمح بالبرامج الموثوقة فقط، في وضع Audit أو Enforce. | [6.1.b](06-security.md#topic-6.1.b) |
| Application security group | ASG | تجميع منطقي لـ NICs يُستخدم مصدراً أو هدفاً في قواعد NSG بدلاً من العناوين. | [3.2.e](03-virtual-machines.md#topic-3.2.e) |
| AppLocker | — | ميزة أقدم للتحكم بالتطبيقات بقواعد حسب المستخدم أو المجموعة، تعتمد خدمة Application Identity. | [6.1.b](06-security.md#topic-6.1.b) |
| Arc-enabled server | — | Server خارج Azure متصل بالوكيل يظهر في Azure كمورد من النوع Microsoft.HybridCompute/machines. | [2.2.a](02-hybrid-workloads.md#topic-2.2.a) |
| ASLR | — | توزيع عناوين الذاكرة عشوائياً لتصعيب الاستغلال؛ منه Mandatory ASLR وBottom-up ASLR. | [6.1.a](06-security.md#topic-6.1.a) |
| Asynchronous replication | — | يؤكد الكتابة محلياً ثم ينسخها لاحقاً؛ يتحمل المسافات الطويلة مع احتمال فقد بيانات حديثة. | [5.3.d](05-storage-and-files.md#topic-5.3.d) |
| AuditAndSet | — | نوع حزمة Machine Configuration يدقق الإعداد ويصححه، مقابل Audit الذي يدقق فقط. | [2.2.b](02-hybrid-workloads.md#topic-2.2.b) |
| Authenticated bypass | — | قاعدة Firewall تسمح بالاتصال فقط إذا كان الطرف مصادَقاً بـ IPsec ومن مجموعة حواسيب أو مستخدمين محددة. | [6.1.i](06-security.md#topic-6.1.i) |
| Authentication policy | — | سياسة Kerberos تحدد عمر TGT وشروط الأجهزة التي يُسمح للحساب بالمصادقة منها. | [6.2.e](06-security.md#topic-6.2.e) |
| Authentication policy silo | — | حاوية تجمع حسابات مستخدمين وحواسيب وخدمات تحت سياسة مصادقة مشتركة لعزل Tier 0. | [6.2.e](06-security.md#topic-6.2.e) |
| Authoritative restore | — | استعادة تعلّم كائنات محددة بأرقام إصدار أعلى عبر ntdsutil لتنتشر إلى بقية الـ DCs بدلاً من الحذف. | [7.3.b](07-monitoring-troubleshooting.md#topic-7.3.b) |
| Authoritative SYSVOL restore | D4 | إعادة تهيئة SYSVOL على DC مرجعي (msDFSR-Options = 1) ليُعتمد محتواه ويُنسخ إلى البقية. | [7.3.c](07-monitoring-troubleshooting.md#topic-7.3.c) |
| Auto apply quota | — | حصة تُطبق تلقائياً على كل مجلد فرعي حالي وجديد تحت المسار. | [5.2.b](05-storage-and-files.md#topic-5.2.b) |
| Auto-unlock | — | فك قفل وحدة بيانات BitLocker تلقائياً عند فك وحدة النظام المشفرة. | [5.3.j](05-storage-and-files.md#topic-5.3.j) |
| Autoscale | — | قواعد Azure Monitor تزيد عدد الأجهزة أو تنقصه حسب مقياس (مثل Percentage CPU) أو جدول، بين حد أدنى وأقصى. | [3.2.b](03-virtual-machines.md#topic-3.2.b) |
| Availability set | — | تجميع منطقي يوزع الأجهزة داخل مركز بيانات واحد على Fault domains وUpdate domains. | [3.2.c](03-virtual-machines.md#topic-3.2.c) |
| Availability zone | — | مركز بيانات أو أكثر معزول فعلياً داخل منطقة Azure؛ نشر الأجهزة في مناطق مختلفة يحمي من سقوط مركز كامل. | [3.2.c](03-virtual-machines.md#topic-3.2.c) |
| AVHDX | — | ملف القرص الفرقي الذي تنشئه نقطة الاستعادة وتُكتب فيه التغييرات، ويُدمج في القرص الأب عند حذف النقطة. | [3.1.h](03-virtual-machines.md#topic-3.1.h) |
| AzFilesHybrid | — | وحدة PowerShell تسجل حساب التخزين ككائن في AD DS (حساب حاسوب أو خدمة) لتفعيل مصادقة AD DS. | [5.1.b](05-storage-and-files.md#topic-5.1.b) |
| Azure Arc | — | خدمة تمد إدارة Azure (Policy وMonitor وUpdate Manager وDefender) إلى أجهزة خارج Azure بتمثيلها كموارد Azure. | [2.2.a](02-hybrid-workloads.md#topic-2.2.a) |
| Azure Automation account | — | مورد يحمل الـ Runbooks والجداول والمتغيرات والاعتمادات والهوية المُدارة اللازمة للأتمتة. | [2.2.e](02-hybrid-workloads.md#topic-2.2.e) |
| Azure Bastion | — | خدمة مُدارة تتيح RDP وSSH إلى الأجهزة عبر المتصفح أو العميل الأصلي دون عناوين عامة على الأجهزة. | [3.2.d](03-virtual-machines.md#topic-3.2.d) |
| Azure Connected Machine agent | azcmagent | الوكيل الذي يُثبت على الجهاز ليصبح Arc-enabled server؛ يتصل بـ Azure صادراً عبر HTTPS 443 ويدير الامتدادات والهوية. | [2.2.a](02-hybrid-workloads.md#topic-2.2.a) |
| Azure Disk Encryption | ADE | تشفير أقراص VMs في Azure بـ BitLocker داخل الضيف مع مفاتيح في Key Vault؛ يختلف عن تشفير الخادم (SSE) والتشفير على الـ Host. | [7.2.g](07-monitoring-troubleshooting.md#topic-7.2.g) |
| Azure DNS Private Resolver | — | خدمة مُدارة في VNet بنقاط Inbound (لاستقبال استعلامات من المقر) وOutbound مع Forwarding ruleset لتوجيه استعلامات Azure إلى المقر. | [4.1.d](04-networking.md#topic-4.1.d) |
| Azure file share | — | مشاركة ملفات مُدارة في Azure Files تُوصل بـ SMB على Port 445 (أو NFS في الفئة Premium) وتُستخدم من المقر أو Azure. | [5.1.a](05-storage-and-files.md#topic-5.1.a) |
| Azure File Sync | AFS | خدمة تزامن مشاركات Azure Files مع Windows Servers محلية كذاكرة مؤقتة، مع Cloud tiering اختياري. | [5.1.c](05-storage-and-files.md#topic-5.1.c) |
| Azure Monitor Agent | AMA | الوكيل الحالي لجمع السجلات والعدادات إلى Azure Monitor، يُدار بقواعد جمع البيانات (DCR) ويحل محل Log Analytics agent القديم. | [7.1.f](07-monitoring-troubleshooting.md#topic-7.1.f) |
| Azure Policy | — | خدمة لتقييم الموارد مقابل قواعد وفرضها (Audit وDeny وDeployIfNotExists وغيرها) على نطاق مجموعة إدارة أو اشتراك أو مجموعة موارد. | [2.2.b](02-hybrid-workloads.md#topic-2.2.b) |
| Azure Private DNS zone | — | منطقة DNS خاصة تُربط بالشبكات الافتراضية، مثل privatelink.file.core.windows.net لنقاط Private Endpoint. | [4.1.d](04-networking.md#topic-4.1.d) |
| Azure Storage account | — | المورد الذي يحمل خدمات التخزين (Blobs وFiles وغيرها) وله نوع تكرار (LRS أو ZRS أو GRS أو GZRS) ونقطة نهاية. | [5.1.a](05-storage-and-files.md#topic-5.1.a) |
| Azure Update Manager | — | خدمة Azure لتقييم التحديثات وتثبيتها على أجهزة Azure وArc بلا وكيل إضافي، بجداول وأنماط تنسيق التحديث. | [2.2.d](02-hybrid-workloads.md#topic-2.2.d) |
| Azure VM Agent | — | وكيل داخل VMs في Azure (خدمة WindowsAzureGuestAgent) يدير الامتدادات ويتواصل مع 168.63.129.16. | [7.2.f](07-monitoring-troubleshooting.md#topic-7.2.f) |
| AzureBastionSubnet | — | الـ Subnet المخصص لـ Azure Bastion بهذا الاسم حرفياً، وأقل حجم له /26. | [3.2.d](03-virtual-machines.md#topic-3.2.d) |

<a id="gl-b"></a>

### B

| المصطلح (English) | الاختصار | المعنى بالعربية | انظر القسم |
|---|---|---|---|
| Backup Operators | — | مجموعة مدمجة تستطيع نسخ أي ملف واستعادته متجاوزة الأذونات، بما فيها قاعدة AD DS على الـ DCs. | [6.2.g](06-security.md#topic-6.2.g) |
| Bandwidth management | — | ضبط حد أدنى (وزن أو قيمة مطلقة) وحد أقصى لعرض النطاق على محول الجهاز الافتراضي. | [3.1.k](03-virtual-machines.md#topic-3.1.k) |
| Banned password list | — | قائمة الكلمات الممنوعة: عامة تديرها Microsoft، ومخصصة يضيفها المستأجر؛ تعمل بنمط Audit أو Enforced. | [6.2.b](06-security.md#topic-6.2.b) |
| Baseline | — | قياس أداء في الظروف العادية يُقارن به عند الشكوى لاكتشاف الانحراف. | [7.1.a](07-monitoring-troubleshooting.md#topic-7.1.a) |
| BitLocker | — | تشفير كامل للوحدات في Windows بخوارزمية XTS-AES، مع حماة مفاتيح (Protectors) مثل TPM وكلمة الاسترداد. | [5.3.j](05-storage-and-files.md#topic-5.3.j) |
| BitLocker recovery mode | — | طلب كلمة الاسترداد عند الإقلاع بسبب تغير قياسات TPM (تحديث Firmware، تغيير ترتيب الإقلاع، نقل القرص). | [7.2.g](07-monitoring-troubleshooting.md#topic-7.2.g) |
| BLG | — | صيغة ملف سجل الأداء الثنائية، تُحوّل إلى CSV بالأداة relog. | [7.1.a](07-monitoring-troubleshooting.md#topic-7.1.a) |
| Block cloning | — | نسخ في ReFS بتعديل البيانات الوصفية بدلاً من نسخ الكتل، يسرّع دمج نقاط الاستعادة وعمليات VHDX. | [5.3.h](05-storage-and-files.md#topic-5.3.h) |
| Block Inheritance | — | خيار على الـ OU يمنع وراثة GPOs من المستويات الأعلى إلا المفروضة منها (Enforced). | [1.4.a](01-ad-ds.md#topic-1.4.a) |
| Boot diagnostics | — | لقطة شاشة وسجل تسلسلي لإقلاع VM في Azure لتشخيص فشل الإقلاع. | [7.2.f](07-monitoring-troubleshooting.md#topic-7.2.f) |
| Bridgehead server | — | Domain Controller يتولى النسخ بين المواقع نيابة عن موقعه؛ يختاره الـ ISTG تلقائياً أو يُحدَّد يدوياً. | [1.2.b](01-ad-ds.md#topic-1.2.b) |

<a id="gl-c"></a>

### C

| المصطلح (English) | الاختصار | المعنى بالعربية | انظر القسم |
|---|---|---|---|
| Central Store | — | مجلد PolicyDefinitions في SYSVOL يحمل ملفات ADMX/ADML لتستخدمها كل أدوات الإدارة بالنسخة نفسها. | [1.4.a](01-ad-ds.md#topic-1.4.a) |
| Certificate mapping (SMB) | — | ربط شهادة الـ Server باسم الوصول الذي يستخدمه الـ Clients في SMB over QUIC بالأمر New-SmbServerCertificateMapping. | [5.2.d](05-storage-and-files.md#topic-5.2.d) |
| Change detection job | — | مهمة تكتشف التغييرات التي تمت مباشرة على مشاركة Azure (خارج الـ Servers) وتعمل دورياً كل 24 ساعة. | [5.1.c](05-storage-and-files.md#topic-5.1.c) |
| Change notification | — | إشعار الشركاء بعد التغيير لبدء النسخ؛ مفعّل داخل الموقع، ويمكن تفعيله بين المواقع بتعديل خيارات الـ Site link. | [1.2.c](01-ad-ds.md#topic-1.2.c) |
| CHAP | — | مصادقة iSCSI بسر مشترك، أحادية أو متبادلة (Mutual)، وطول السر في Windows 12–16 حرفاً. | [5.3.i](05-storage-and-files.md#topic-5.3.i) |
| Checkpoint | — | حفظ حالة الجهاز الافتراضي وأقراصه في لحظة؛ يُنشأ قرص فرقي AVHDX، ولا يُعد بديلاً عن النسخ الاحتياطي. | [3.1.h](03-virtual-machines.md#topic-3.1.h) |
| Chunk store | — | مخزن الأجزاء الفريدة في System Volume Information الذي تشير إليه الملفات المحسّنة. | [5.3.e](05-storage-and-files.md#topic-5.3.e) |
| CiTool | — | أداة سطر أوامر لإدارة سياسات App Control على الجهاز: عرضها وتحديثها وحذفها. | [6.1.b](06-security.md#topic-6.1.b) |
| Classification | — | إسناد خصائص للملفات (مثل Department) يدوياً أو بقواعد تصنيف حسب المجلد أو المحتوى، لاستخدامها في التقارير ومهام الملفات. | [5.2.b](05-storage-and-files.md#topic-5.2.b) |
| Client subnet | — | كائن في DNS Server يسمي مدى عناوين الـ Clients لاستخدامه شرطاً في السياسات. | [4.1.e](04-networking.md#topic-4.1.e) |
| Clock skew | — | فرق الساعة بين الطرفين؛ يتجاوز 5 دقائق فتفشل مصادقة Kerberos افتراضياً. | [7.2.d](07-monitoring-troubleshooting.md#topic-7.2.d) |
| Cloud endpoint | — | مشاركة Azure Files داخل Sync group. | [5.1.c](05-storage-and-files.md#topic-5.1.c) |
| Cloud tiering | — | إبقاء الملفات الساخنة محلياً واستبدال الباردة بمؤشرات (Reparse points) تُستدعى عند الطلب، بسياسة مساحة حرة وسياسة تاريخ. | [5.1.c](05-storage-and-files.md#topic-5.1.c) |
| Cloud witness | — | Witness للـ Quorum مخزن كملف صغير في حساب Azure Storage، مناسب لـ Clusters المواقع المتعددة والفروع. | [5.3.c](05-storage-and-files.md#topic-5.3.c) |
| Cluster Shared Volume | CSV | وحدة تخزين في الـ Cluster تتاح لكل الـ Nodes معاً للقراءة والكتابة، وتُستخدم لملفات الأجهزة الافتراضية. | [3.1.i](03-virtual-machines.md#topic-3.1.i) |
| Cluster witness | — | صوت إضافي في الـ Quorum: Disk witness أو File share witness أو Cloud witness في حساب Azure Storage. | [3.1.i](03-virtual-machines.md#topic-3.1.i) |
| Cluster-Aware Updating | CAU | تحديث Nodes الـ Cluster بالتناوب مع تفريغ كل Node وإعادته تلقائياً. | [3.1.i](03-virtual-machines.md#topic-3.1.i) |
| Code Integrity policy | — | ملف سياسة XML يُحول إلى صيغة ثنائية (.cip) ويحدد قواعد السماح والمنع بالتوقيع أو الـ Hash أو المسار. | [6.1.b](06-security.md#topic-6.1.b) |
| Conditional forwarder | — | توجيه استعلامات اسم نطاق معين إلى خوادم محددة؛ يمكن تخزينه في AD DS ونسخه. | [4.1.c](04-networking.md#topic-4.1.c) |
| ConflictAndDeleted | — | مجلد يحتفظ فيه DFSR بالملفات الخاسرة في التعارض والمحذوفة، بحصة افتراضية 4 GB. | [5.2.c](05-storage-and-files.md#topic-5.2.c) |
| Connection security rule | — | قاعدة IPsec في Windows Firewall تفرض المصادقة أو التشفير بين الأجهزة (Isolation وServer-to-server وTunnel وAuthentication exemption). | [6.1.i](06-security.md#topic-6.1.i) |
| Constrained delegation | — | تفويض Kerberos يحدد على حساب الخدمة الأمامية الخدمات التي يجوز لها انتحال المستخدم أمامها. | [6.2.i](06-security.md#topic-6.2.i) |
| Continuous availability | — | ميزة مشاركات SMB 3 على Cluster تُبقي الملفات المفتوحة عند انتقال المشاركة بين الـ Nodes. | [5.2.a](05-storage-and-files.md#topic-5.2.a) |
| Control Flow Guard | CFG | حماية تتحقق من أهداف الاستدعاءات غير المباشرة قبل القفز إليها. | [6.1.a](06-security.md#topic-6.1.a) |
| cpassword | — | حقل كلمة مرور مشفرة بمفتاح منشور في ملفات GPP القديمة؛ ألغته Microsoft بتحديث MS14-025 ويجب البحث عن بقاياه في SYSVOL وحذفها. | [1.4.b](01-ad-ds.md#topic-1.4.b) |
| Credential Guard | — | عزل أسرار LSA (تجزئات NTLM وتذاكر Kerberos) في بيئة VBS معزولة (LsaIso) لمنع سرقة الاعتماد. | [6.1.c](06-security.md#topic-6.1.c) |
| Credential prepopulation | — | تعبئة كلمات مرور حسابات مسموح بها في الـ RODC مسبقاً حتى يعمل تسجيل الدخول في الفرع إذا انقطعت الـ WAN. | [1.1.d](01-ad-ds.md#topic-1.1.d) |
| CredSSP | — | بروتوكول يرسل الاعتماد الكامل إلى الـ Server البعيد لحل القفزة الثانية؛ يُتجنب لأنه يترك الاعتماد قابلاً للسرقة. | [2.1.b](02-hybrid-workloads.md#topic-2.1.b) |
| Custom Script Extension | — | امتداد يُنزل سكربتاً ويشغّله على الجهاز؛ مفيد للتجهيز لكنه حساس أمنياً ويُمنع غالباً بالـ Blocklist. | [2.2.c](02-hybrid-workloads.md#topic-2.2.c) |

<a id="gl-d"></a>

### D

| المصطلح (English) | الاختصار | المعنى بالعربية | انظر القسم |
|---|---|---|---|
| Data Center Bridging | DCB | مجموعة معايير لتصنيف الحركة وتخصيص عرض النطاق (ETS) والتحكم بالتدفق حسب الأولوية (PFC). | [5.3.f](05-storage-and-files.md#topic-5.3.f) |
| Data collection rule | DCR | مورد Azure Monitor يحدد ما يجمعه AMA (أحداث بـ XPath، عدادات أداء) والتحويلات والوجهة مثل Log Analytics workspace. | [7.1.f](07-monitoring-troubleshooting.md#topic-7.1.f) |
| Data Collector Set | DCS | مجموعة جامعات بيانات (عدادات أداء، تتبع أحداث، بيانات إعداد، تنبيهات عدادات) تُشغل يدوياً أو بجدول. | [7.1.b](07-monitoring-troubleshooting.md#topic-7.1.b) |
| Data Deduplication | — | إزالة تكرار الكتل المتطابقة على وحدات التخزين بمهام مجدولة (Optimization وGarbage collection وScrubbing). | [5.3.e](05-storage-and-files.md#topic-5.3.e) |
| Data Execution Prevention | DEP | منع تنفيذ الشيفرة من صفحات الذاكرة المخصصة للبيانات. | [6.1.a](06-security.md#topic-6.1.a) |
| Data Recovery Agent | DRA | شهادة تُعيَّن بـ GPO تسمح لجهة مركزية بفك وحدات BitLocker في المؤسسة. | [5.3.k](05-storage-and-files.md#topic-5.3.k) |
| DC agent | — | مكوّن Entra Password Protection المثبت على كل Domain Controller، يقيّم كلمات المرور الجديدة محلياً حسب السياسة المحملة. | [6.2.b](06-security.md#topic-6.2.b) |
| DC Locator | — | آلية يجد بها الـ Client أقرب Domain Controller عبر استعلام سجلات SRV في DNS ومعرفة موقعه. | [1.2.b](01-ad-ds.md#topic-1.2.b) |
| dcdiag | — | أداة اختبارات صحة الـ Domain Controllers وDNS والأدوار، مثل dcdiag /test:dns و/e /q. | [7.3.e](07-monitoring-troubleshooting.md#topic-7.3.e) |
| DCR association | — | ربط قاعدة جمع البيانات بجهاز Azure أو Arc حتى ينزلها وكيله ويطبقها. | [7.1.f](07-monitoring-troubleshooting.md#topic-7.1.f) |
| Deallocate | — | إيقاف VM في Azure مع تحرير الـ Hardware؛ يوقف تكلفة الحوسبة ويسمح بتغيير الحجم إلى أي Cluster، ويفقد القرص المؤقت. | [3.2.b](03-virtual-machines.md#topic-3.2.b) |
| Dedicated policy | — | سياسة Storage QoS تُطبق حدودها على كل قرص منفرداً. | [5.3.g](05-storage-and-files.md#topic-5.3.g) |
| Deduplication usage type | — | ملف إعداد لنوع الحمل: Default (خوادم الملفات العامة) أو HyperV (VDI) أو Backup. | [5.3.e](05-storage-and-files.md#topic-5.3.e) |
| Default-First-Site-Name | — | اسم أول موقع ينشئه AD DS تلقائياً، ويُفضّل إعادة تسميته ليعكس الموقع الحقيقي. | [1.2.b](01-ad-ds.md#topic-1.2.b) |
| DEFAULTIPSITELINK | — | الـ Site link الافتراضي الذي يُنشأ مع أول Domain؛ تُضاف إليه المواقع الجديدة ما لم تُنقل إلى Link آخر. | [1.2.b](01-ad-ds.md#topic-1.2.b) |
| DefaultShell | — | قيمة سجل تحت HKLM\SOFTWARE\OpenSSH تحدد الـ Shell الذي يفتحه sshd، مثل PowerShell بدلاً من cmd. | [2.1.c](02-hybrid-workloads.md#topic-2.1.c) |
| Defender for Servers | — | خطة حماية الخوادم في Defender for Cloud بمستويين Plan 1 وPlan 2، وتدمج Microsoft Defender for Endpoint. | [6.1.h](06-security.md#topic-6.1.h) |
| Delegated Managed Service Account | dMSA | نوع حساب خدمة جديد في Windows Server 2025 يرحّل حساب خدمة تقليدياً إلى حساب مُدار بمفاتيح عشوائية ويعطّل كلمة المرور القديمة. | [1.3.c](01-ad-ds.md#topic-1.3.c) |
| Delegated RODC administrator | — | مستخدم أو مجموعة تُمنح صلاحية إدارة الـ RODC محلياً (تثبيت التحديثات وصيانة الـ Server) دون أي صلاحية على الـ Domain. | [1.1.c](01-ad-ds.md#topic-1.1.c) |
| Delegation of Control Wizard | — | معالج في Active Directory Users and Computers يمنح مجموعة صلاحيات محددة على OU (مثل إعادة تعيين كلمات المرور). | [6.2.h](06-security.md#topic-6.2.h) |
| Deleted object lifetime | — | مدة بقاء الكائن قابلاً للاستعادة الكاملة (msDS-deletedObjectLifetime)، وتساوي Tombstone lifetime إذا لم تُضبط. | [7.3.a](07-monitoring-troubleshooting.md#topic-7.3.a) |
| Denied RODC Password Replication Group | — | مجموعة مدمجة في قائمة المنع لكل RODC، وتضم افتراضياً المجموعات الإدارية الحساسة مثل Domain Admins. | [1.1.d](01-ad-ds.md#topic-1.1.d) |
| Desired State Configuration | DSC | لغة PowerShell تصريحية لوصف الحالة المطلوبة للنظام؛ تُترجم إلى ملف MOF ثم إلى حزمة Machine Configuration. | [2.2.b](02-hybrid-workloads.md#topic-2.2.b) |
| Device naming | — | ميزة تمرر اسم محول الشبكة من Hyper-V إلى داخل ضيف Windows لتسهيل التعرف عليه. | [3.1.k](03-virtual-machines.md#topic-3.1.k) |
| DFS Namespaces | DFSN | مساحة أسماء موحدة (\\domain\root) تجمع مشاركات من Servers متعددة تحت مسار منطقي واحد مع إحالات حسب الموقع. | [5.2.c](05-storage-and-files.md#topic-5.2.c) |
| DFS Replication | DFSR | نسخ متعدد السادة للمجلدات بين Servers بضغط RDC وجداول وعرض نطاق؛ يستخدم أيضاً لـ SYSVOL. | [5.2.c](05-storage-and-files.md#topic-5.2.c) |
| DHCP authorization | — | تسجيل DHCP Server في AD DS قبل أن يوزع العناوين في بيئة Domain، لمنع الخوادم غير المصرح بها من نوع Windows. | [4.2.a](04-networking.md#topic-4.2.a) |
| DHCP failover | — | شراكة بين DHCP Serverين اثنين فقط لنطاقات IPv4 تتشارك قاعدة الإيجارات، بنمط Load balance أو Hot standby. | [4.2.e](04-networking.md#topic-4.2.e) |
| DHCP Guard | — | إعداد على محول الجهاز الافتراضي يسقط رسائل DHCP Server الصادرة منه لمنع الخوادم المارقة. | [3.1.k](03-virtual-machines.md#topic-3.1.k) |
| DHCP option | — | معلومة إضافية مع العنوان مثل 003 Router و006 DNS Servers و015 DNS Domain Name، على مستوى الـ Server أو النطاق أو الحجز. | [4.2.a](04-networking.md#topic-4.2.a) |
| DHCP policy | — | شروط (عنوان MAC أو Vendor class أو User class…) تعطي مجموعة من الـ Clients مدى أو خيارات مختلفة داخل النطاق. | [4.2.a](04-networking.md#topic-4.2.a) |
| DHCP relay agent | — | مكوّن (غالباً على الـ Router باسم IP helper) يمرر رسائل DHCP بين Subnet الـ Client والـ Server البعيد. | [4.2.a](04-networking.md#topic-4.2.a) |
| DHCP reservation | — | ربط عنوان ثابت بمعرّف Client (عنوان MAC غالباً) داخل النطاق، مع خيارات خاصة به. | [4.2.d](04-networking.md#topic-4.2.d) |
| DHCP scope | — | مدى عناوين قابلة للتوزيع لشبكة فرعية واحدة مع القناع ومدة الإيجار والخيارات. | [4.2.c](04-networking.md#topic-4.2.c) |
| Differencing disk | — | قرص ابن يكتب التغييرات فوق قرص أب للقراءة فقط؛ تعديل الأب يفسد كل الأبناء. | [3.1.j](03-virtual-machines.md#topic-3.1.j) |
| Directory partition | — | قسم من قاعدة AD DS له نطاق نسخ خاص: Schema وConfiguration على مستوى الـ Forest، وDomain، وأقسام التطبيقات مثل DomainDnsZones وForestDnsZones. | [1.2.c](01-ad-ds.md#topic-1.2.c) |
| Directory Services Restore Mode | DSRM | وضع إقلاع خاص في الـ Domain Controller تُوقف فيه خدمة AD DS لاستعادة قاعدة البيانات أو صيانتها، ويستخدم حساب مسؤول محلياً بكلمة مرور تُحدد عند الترقية. | [7.3.b](07-monitoring-troubleshooting.md#topic-7.3.b) |
| Discrete Device Assignment | DDA | تمرير جهاز PCIe كامل (GPU أو NVMe) من الـ Host إلى جهاز افتراضي واحد بمسار الموقع (Location path)؛ يفقد الجهاز حفظ/استعادة الحالة (Save/Restore) والترحيل الحي (Live migration) والذاكرة الديناميكية. | [3.1.f](03-virtual-machines.md#topic-3.1.f) |
| Disk Encryption Set | — | مورد يربط أقراص Azure بمفتاح يديره العميل (CMK) في Key Vault لتشفير SSE. | [7.2.g](07-monitoring-troubleshooting.md#topic-7.2.g) |
| Disk latency | — | زمن استجابة القرص (Avg. Disk sec/Read وWrite)؛ قيم بعشرات الملّي ثانية باستمرار تدل على مشكلة تخزين. | [7.2.e](07-monitoring-troubleshooting.md#topic-7.2.e) |
| DISM | — | أداة صيانة صور Windows؛ /Cleanup-Image /RestoreHealth يصلح مخزن المكونات من مصدر سليم. | [7.2.c](07-monitoring-troubleshooting.md#topic-7.2.c) |
| DNS client cache | — | ذاكرة الحل المؤقتة في Client Windows، تُعرض بـ Get-DnsClientCache وتُمسح بـ Clear-DnsClientCache. | [7.2.b](07-monitoring-troubleshooting.md#topic-7.2.b) |
| DNS policy | — | قواعد على DNS Server في Windows توجه الحل حسب الـ Subnet أو الوقت أو الـ Interface أو الاسم، بأفعال ALLOW وDENY وIGNORE. | [4.1.e](04-networking.md#topic-4.1.e) |
| DNS replication scope | — | نطاق نسخ المنطقة المدمجة: كل خوادم DNS في الـ Forest (ForestDnsZones) أو الـ Domain (DomainDnsZones) أو كل الـ DCs أو قسم مخصص. | [4.1.a](04-networking.md#topic-4.1.a) |
| DnsAdmins | — | مجموعة تدير DNS Server؛ عضويتها حساسة لأن DNS يعمل بهوية SYSTEM على الـ DCs. | [6.2.g](06-security.md#topic-6.2.g) |
| DNSSEC | — | توقيع سجلات DNS رقمياً ليتحقق المحلّل من صحتها ومصدرها؛ لا يشفر الاستعلامات. | [4.1.f](04-networking.md#topic-4.1.f) |
| Do not require Kerberos preauthentication | — | خيار حساب خطير يسمح بطلب بيانات مشفرة بمفتاح المستخدم دون مصادقة مسبقة (AS-REP roasting)؛ يجب ألا يُفعّل. | [6.2.f](06-security.md#topic-6.2.f) |
| Domain | — | وحدة إدارية ونطاق نسخ داخل الـ Forest، لها قسم بيانات خاص بها ويديرها Domain Admins. | [1.1.a](01-ad-ds.md#topic-1.1.a) |
| Domain Admins | — | المجموعة الإدارية الكاملة على الـ Domain، وعضو في Administrators على كل حاسوب منضم افتراضياً. | [6.2.g](06-security.md#topic-6.2.g) |
| Domain Controller | DC | Server يحمل نسخة قابلة للكتابة من قاعدة AD DS ويقدم المصادقة وخدمات الدليل؛ يُرقّى بالأمر Install-ADDSDomainController أو Install-ADDSForest. | [1.1.a](01-ad-ds.md#topic-1.1.a) |
| Domain functional level | DFL | مستوى وظيفي على مستوى الـ Domain يحدد أقدم إصدار Windows Server يُسمح له بأن يكون Domain Controller فيه. | [1.1.a](01-ad-ds.md#topic-1.1.a) |
| Domain Local group | — | مجموعة تُستخدم لمنح الأذونات على موارد الـ Domain نفسه، ويمكن أن تضم أعضاء من أي Domain موثوق. | [1.3.a](01-ad-ds.md#topic-1.3.a) |
| Domain Naming Master | — | دور FSMO على مستوى الـ Forest يتحكم بإضافة Domains وحذفها وقوائم الأقسام. | [1.1.e](01-ad-ds.md#topic-1.1.e) |
| Domain-based namespace | — | مساحة أسماء مخزنة في AD DS تدعم عدة Namespace servers؛ نمط Windows Server 2008 (DomainV2) يدعم ABE وأعداداً أكبر. | [5.2.c](05-storage-and-files.md#topic-5.2.c) |
| DORA | — | تسلسل الحصول على عنوان: Discover وOffer وRequest وAcknowledge. | [4.2.a](04-networking.md#topic-4.2.a) |
| Double-hop problem | — | عجز الجلسة البعيدة عن تمرير هوية المستخدم إلى Server ثالث لأن Kerberos لا يفوّض الاعتماد افتراضياً؛ الحل المفضل RBCD لا CredSSP. | [2.1.b](02-hybrid-workloads.md#topic-2.1.b) |
| Drift control | — | تصحيح OSConfig التلقائي للإعدادات التي تنحرف عن خط الأساس المطبق. | [6.1.f](06-security.md#topic-6.1.f) |
| dsacls | — | أداة سطر أوامر لعرض أذونات كائنات AD DS وتعديلها. | [6.2.h](06-security.md#topic-6.2.h) |
| Dynamic Memory | — | توزيع الذاكرة على الأجهزة الافتراضية حسب الطلب بين حد أدنى وأقصى مع Buffer وأولوية (Memory weight). | [3.1.d](03-virtual-machines.md#topic-3.1.d) |
| Dynamically expanding disk | — | قرص افتراضي يكبر ملفه مع الكتابة حتى الحجم الأقصى؛ يوفر المساحة ويحتاج مراقبة الامتلاء الزائد (Overcommit). | [3.1.j](03-virtual-machines.md#topic-3.1.j) |

<a id="gl-e"></a>

### E

| المصطلح (English) | الاختصار | المعنى بالعربية | انظر القسم |
|---|---|---|---|
| Enforced | — | خيار على Link الـ GPO يجعل إعداداته تفوز على GPOs الأدنى ولا يوقفه Block Inheritance. | [1.4.a](01-ad-ds.md#topic-1.4.a) |
| Enhanced Session Mode | — | اتصال VMConnect عبر RDP على VMBus يتيح الحافظة وإعادة توجيه الأقراص والطابعات والدقة المرنة دون شبكة. | [3.1.a](03-virtual-machines.md#topic-3.1.a) |
| Enterprise Admins | — | مجموعة في Forest root لها صلاحيات كاملة على الـ Forest؛ يجب أن تبقى فارغة إلا عند الحاجة. | [6.2.g](06-security.md#topic-6.2.g) |
| Event log retention | — | سلوك السجل عند الامتلاء: الكتابة فوق القديم، أو الأرشفة التلقائية، أو عدم الكتابة فوقه. | [7.1.e](07-monitoring-troubleshooting.md#topic-7.1.e) |
| Event Viewer | — | أداة عرض سجلات Windows وسجلات Applications and Services وإنشاء العروض المخصصة والاشتراكات. | [7.1.e](07-monitoring-troubleshooting.md#topic-7.1.e) |
| Exclusion range | — | عناوين داخل النطاق لا يوزعها الـ Server لأنها مخصصة يدوياً. | [4.2.c](04-networking.md#topic-4.2.c) |
| Exploit protection | — | مجموعة حمايات من الاستغلال على مستوى النظام أو التطبيق (DEP وASLR وSEHOP وCFG…) تُصدَّر وتُوزَّع كملف XML. | [6.1.a](06-security.md#topic-6.1.a) |
| Extended replication | — | نسخ الجهاز من الـ Replica إلى Host ثالث كطبقة إضافية. | [3.1.n](03-virtual-machines.md#topic-3.1.n) |
| Extension allowlist / blocklist | — | إعدادات محلية في azcmagent تحدد الامتدادات المسموح أو الممنوع تثبيتها على جهاز Arc، والمنع يتغلب. | [2.2.c](02-hybrid-workloads.md#topic-2.2.c) |
| External switch | — | Virtual Switch مرتبط ببطاقة شبكة فعلية، يصل الأجهزة الافتراضية بالشبكة الخارجية ويمكن مشاركته مع الـ Host. | [3.1.m](03-virtual-machines.md#topic-3.1.m) |
| External trust | — | ثقة غير متعدية مع Domain واحد في Forest آخر (أو Domain من نمط NT قديم)، تعتمد NTLM غالباً. | [1.2.a](01-ad-ds.md#topic-1.2.a) |

<a id="gl-f"></a>

### F

| المصطلح (English) | الاختصار | المعنى بالعربية | انظر القسم |
|---|---|---|---|
| Failover Cluster | — | مجموعة Servers (Nodes) تتشارك موارد وتنقل الأدوار (مثل الأجهزة الافتراضية) آلياً عند فشل Node. | [3.1.i](03-virtual-machines.md#topic-3.1.i) |
| Fault domain | FD | مجموعة أجهزة تتشارك مصدر طاقة وRack؛ مجموعة الإتاحة تستخدم حتى 3 حسب المنطقة. | [3.2.c](03-virtual-machines.md#topic-3.2.c) |
| File recall | — | استدعاء ملف متدرج من Azure إلى الـ Server عند فتحه أو بالأمر Invoke-StorageSyncFileRecall. | [5.1.c](05-storage-and-files.md#topic-5.1.c) |
| File screen | — | حجب أنواع ملفات بمجموعات الملفات (File groups): نشط يمنع الحفظ، أو سلبي يراقب وينبه. | [5.2.b](05-storage-and-files.md#topic-5.2.b) |
| File screen exception | — | استثناء لمجلد فرعي من قاعدة الحجب الأعلى منه. | [5.2.b](05-storage-and-files.md#topic-5.2.b) |
| File Server Resource Manager | FSRM | دور لإدارة خوادم الملفات: الحصص، وحجب أنواع الملفات، وتقارير التخزين، والتصنيف، ومهام إدارة الملفات. | [5.2.b](05-storage-and-files.md#topic-5.2.b) |
| Filtered Attribute Set | FAS | مجموعة خصائص تُستثنى من النسخ إلى الـ RODCs لحماية البيانات الحساسة الخاصة بالتطبيقات. | [1.1.c](01-ad-ds.md#topic-1.1.c) |
| Fine-grained password policy | FGPP | سياسة كلمة مرور وقفل (PSO) تُطبق على مستخدمين أو مجموعات عامة بدلاً من سياسة الـ Domain الافتراضية. | [6.2.a](06-security.md#topic-6.2.a) |
| Fixed-size disk | — | قرص افتراضي يحجز كامل حجمه عند الإنشاء؛ أداء متوقع ومساحة مستهلكة كاملة. | [3.1.j](03-virtual-machines.md#topic-3.1.j) |
| Flexible Single-Master Operations | FSMO | خمسة أدوار لا ينفذها إلا Domain Controller واحد: اثنان على مستوى الـ Forest وثلاثة على مستوى كل Domain. | [1.1.e](01-ad-ds.md#topic-1.1.e) |
| Folder target | — | المسار الفعلي (مشاركة) الذي تحيل إليه مجلدات الـ Namespace، ويمكن أن يكون للمجلد عدة أهداف. | [5.2.c](05-storage-and-files.md#topic-5.2.c) |
| Foreign security principal | FSP | كائن يمثل في الـ Domain حساباً أو مجموعة من Forest موثوق عند إضافته إلى مجموعة محلية. | [1.3.b](01-ad-ds.md#topic-1.3.b) |
| Forest | — | أعلى حدود الأمان والإدارة في AD DS: مجموعة Domains تشترك في Schema واحد وقسم Configuration واحد وGlobal Catalog واحد. | [1.1.a](01-ad-ds.md#topic-1.1.a) |
| Forest functional level | FFL | مستوى وظيفي يحدد الميزات المتاحة في الـ Forest كلها ويفرض أقل إصدار مسموح لكل الـ Domain Controllers؛ يمكن خفضه في حالات موثقة ما لم تُفعَّل ميزة تمنع ذلك (مثل AD Recycle Bin)، ولا يُخفض عن 2016 في وجود وحدات تحكم 2025. | [1.1.a](01-ad-ds.md#topic-1.1.a) |
| Forest trust | — | ثقة بين Domain الجذر في Forestين، متعدية داخل كل Forest، وتعتمد Kerberos وتوجيه لاحقات الأسماء. | [1.2.a](01-ad-ds.md#topic-1.2.a) |
| Forwarder | — | Server DNS يُرسل إليه الاستعلام الذي لا يستطيع الـ Server حله محلياً بدلاً من الاعتماد على Root hints. | [4.1.c](04-networking.md#topic-4.1.c) |
| FRS to DFSR migration | — | ترحيل نسخ SYSVOL من خدمة FRS القديمة إلى DFSR بالأداة dfsrmig؛ FRS لم يعد مدعوماً للـ DCs الحديثة. | [7.3.c](07-monitoring-troubleshooting.md#topic-7.3.c) |
| FSMO seizure | — | انتزاع الدور بالقوة (المعامل -Force أو seize في ntdsutil) عند فقدان المالك نهائياً؛ لا يجوز أن يعود المالك القديم إلى الشبكة بعدها. | [1.1.e](01-ad-ds.md#topic-1.1.e) |
| FSMO transfer | — | نقل دور FSMO بتعاون بين المالك الحالي والجديد وهما متصلان؛ هو الطريقة الصحيحة في الصيانة المخططة. | [1.1.e](01-ad-ds.md#topic-1.1.e) |

<a id="gl-g"></a>

### G

| المصطلح (English) | الاختصار | المعنى بالعربية | انظر القسم |
|---|---|---|---|
| Get-StorageHealthReport | — | Cmdlet يعرض مقاييس صحة نظام التخزين (S2D) التي تجمعها Health Service. | [7.2.h](07-monitoring-troubleshooting.md#topic-7.2.h) |
| Global Catalog | GC | Domain Controller يحمل نسخة جزئية من كل كائنات الـ Forest للبحث وحل أسماء UPN وعضوية المجموعات العامة؛ يستمع على Port 3268 (و3269 مع TLS). | [1.3.b](01-ad-ds.md#topic-1.3.b) |
| Global group | — | مجموعة نطاقها Global: أعضاؤها من الـ Domain نفسه، ويمكن استخدامها في أي Domain موثوق. | [1.3.a](01-ad-ds.md#topic-1.3.a) |
| GPT partition style | GPT | نمط تقسيم حديث يدعم أقراصاً أكبر من 2 TB وعدداً كبيراً من الأقسام، ويلزم للإقلاع بـ UEFI؛ مقابل MBR المحدود بـ 2 TB. | [5.3.a](05-storage-and-files.md#topic-5.3.a) |
| GPU partitioning | GPU-P | تقسيم GPU فعلي مدعوم إلى أجزاء يُعطى كل منها لجهاز افتراضي، مع برنامج تشغيل المصنّع على الـ Host والضيف. | [3.1.g](03-virtual-machines.md#topic-3.1.g) |
| Group Managed Service Account | gMSA | حساب خدمة مُدار يمكن أن يستخدمه عدة Servers معاً، وتُحسب كلمة مروره من مفتاح KDS وتُغيَّر تلقائياً (كل 30 يوماً افتراضياً). | [1.3.c](01-ad-ds.md#topic-1.3.c) |
| Group Policy background refresh | — | إعادة تطبيق GPOs دورياً: كل 90 دقيقة مع إزاحة عشوائية حتى 30 دقيقة للأعضاء، وكل 5 دقائق على الـ Domain Controllers. | [1.4.a](01-ad-ds.md#topic-1.4.a) |
| Group Policy Container | GPC | الجزء المخزن في قاعدة AD DS من الـ GPO (الإصدار والحالة)، ويُنسخ بنسخ AD. | [1.4.a](01-ad-ds.md#topic-1.4.a) |
| Group Policy Object | GPO | مجموعة إعدادات للحواسيب والمستخدمين تُربط بموقع أو Domain أو OU؛ تتكون من GPC في AD DS وGPT في SYSVOL. | [1.4.a](01-ad-ds.md#topic-1.4.a) |
| Group Policy Preferences | GPP | إعدادات تفضيلات (محركات أقراص، سجل، مجموعات محلية، مهام) يمكن للمستخدم تغييرها، وتُطبق بأفعال Create وReplace وUpdate وDelete. | [1.4.b](01-ad-ds.md#topic-1.4.b) |
| Group Policy Template | GPT | الجزء المخزن في SYSVOL من الـ GPO (الملفات والسكربتات وإعدادات السجل)، ويُنسخ بـ DFSR؛ عدم تطابق إصداري GPC وGPT سبب شائع للأعطال. | [1.4.a](01-ad-ds.md#topic-1.4.a) |
| Guest NIC teaming | — | تجميع محولين افتراضيين داخل الضيف؛ يحتاج تفعيل AllowTeaming على المحولين في Hyper-V. | [3.1.l](03-virtual-machines.md#topic-3.1.l) |
| Guest Service Interface | — | خدمة تكامل معطلة افتراضياً تتيح نسخ الملفات من الـ Host إلى الضيف بالأمر Copy-VMFile. | [3.1.e](03-virtual-machines.md#topic-3.1.e) |

<a id="gl-h"></a>

### H

| المصطلح (English) | الاختصار | المعنى بالعربية | انظر القسم |
|---|---|---|---|
| Hard quota | — | حصة FSRM تمنع الكتابة عند بلوغ الحد، مقابل Soft quota التي تنبه فقط. | [5.2.b](05-storage-and-files.md#topic-5.2.b) |
| Health Service | — | خدمة في S2D تجمع حالة المكونات والأعطال (Get-HealthFault) وتنفذ إجراءات تلقائية. | [5.3.c](05-storage-and-files.md#topic-5.3.c) |
| Host caching | — | التخزين المؤقت للقرص على الـ Host في Azure: None أو ReadOnly أو ReadWrite؛ أقراص قاعدة AD DS تُضبط على None. | [3.2.a](03-virtual-machines.md#topic-3.2.a) |
| Hot standby mode | — | نمط Failover يعمل فيه Server نشط وآخر احتياطي يحتفظ بنسبة عناوين (الافتراضي 5%). | [4.2.e](04-networking.md#topic-4.2.e) |
| Hotpatching | — | تثبيت تحديثات الأمان في الذاكرة دون إعادة تشغيل في شهرين من كل ثلاثة، مع تحديث أساس (Baseline) تراكمي كل ثلاثة أشهر يتطلب إعادة التشغيل (نحو 4 أساسات و8 Hotpatches سنوياً)؛ متاح لصور Datacenter: Azure Edition في Azure وAzure Local، ولـ Windows Server 2025 Standard/Datacenter المتصل بـ Azure Arc مع VBS عامل، وصار عبر Arc دون تكلفة إضافية في 2026 بعد أن كان Subscription مدفوعاً. | [2.2.d](02-hybrid-workloads.md#topic-2.2.d) |
| HvSocket | — | نقل Hyper-V socket الذي يُستخدم لـ Enhanced Session Mode مع ضيوف Linux (مع xrdp)، ويُضبط بـ EnhancedSessionTransportType. | [3.1.a](03-virtual-machines.md#topic-3.1.a) |
| Hybrid Runbook Worker | — | جهاز خارج بيئة Azure Automation السحابية (محلي أو Arc أو VM) يشغّل الـ Runbooks محلياً للوصول إلى موارد الشبكة الداخلية. | [2.2.e](02-hybrid-workloads.md#topic-2.2.e) |
| Hyper-converged infrastructure | HCI | تشغيل الحوسبة (Hyper-V) والتخزين (S2D) على الـ Cluster نفسه، مقابل Converged حيث يقدم Scale-Out File Server التخزين لـ Cluster حوسبة منفصل. | [5.3.c](05-storage-and-files.md#topic-5.3.c) |
| Hyper-V Port | — | خوارزمية توزيع تربط كل محول افتراضي بعضو واحد في الفريق. | [3.1.l](03-virtual-machines.md#topic-3.1.l) |
| Hyper-V Replica | — | نسخ غير متزامن للأجهزة الافتراضية من Host أساسي إلى Host نسخة، بتردد 30 ثانية أو 5 دقائق أو 15 دقيقة. | [3.1.n](03-virtual-machines.md#topic-3.1.n) |

<a id="gl-i"></a>

### I

| المصطلح (English) | الاختصار | المعنى بالعربية | انظر القسم |
|---|---|---|---|
| Identity-based authentication (Azure Files) | — | مصادقة الوصول إلى مشاركات Azure Files بـ Kerberos من AD DS أو Microsoft Entra Domain Services أو Microsoft Entra Kerberos بدلاً من مفتاح الحساب. | [5.1.b](05-storage-and-files.md#topic-5.1.b) |
| Incremental snapshot | — | لقطة لقرص Azure تحفظ التغييرات منذ اللقطة السابقة فقط، فتقل التكلفة. | [3.2.a](03-virtual-machines.md#topic-3.2.a) |
| Infrastructure Master | — | دور FSMO على مستوى الـ Domain يحدّث المراجع إلى كائنات في Domains أخرى؛ لا يهم موقعه إذا كانت كل الـ DCs Global Catalogs. | [1.1.e](01-ad-ds.md#topic-1.1.e) |
| Insights capability | — | نموذج تنبؤ في System Insights (مثل Volume consumption forecasting) له جدول ونتيجة (OK أو Warning أو Critical) وإجراءات. | [7.1.d](07-monitoring-troubleshooting.md#topic-7.1.d) |
| Install from Media | IFM | ترقية Domain Controller إضافي من نسخة قاعدة بيانات أُنشئت بأمر ntdsutil ifm بدلاً من نسخ كل البيانات عبر الشبكة. | [1.1.a](01-ad-ds.md#topic-1.1.a) |
| Integration services | — | خدمات تكامل Hyper-V داخل الضيف: Heartbeat وShutdown وTime Synchronization وData Exchange (KVP) وVSS وGuest Service Interface. | [3.1.e](03-virtual-machines.md#topic-3.1.e) |
| Integrity streams | — | مجاميع تحقق لبيانات الملفات في ReFS تكتشف التلف الصامت وتصلحه من نسخة سليمة عند وجود مرونة. | [5.3.h](05-storage-and-files.md#topic-5.3.h) |
| Inter-Site Topology Generator | ISTG | دور يؤديه DC واحد في كل موقع لحساب اتصالات النسخ بين المواقع واختيار الـ Bridgeheads. | [1.2.b](01-ad-ds.md#topic-1.2.b) |
| Internal switch | — | Virtual Switch يصل الأجهزة الافتراضية بالـ Host فقط عبر محول vEthernet؛ يُستخدم مع NAT للمختبرات. | [3.1.m](03-virtual-machines.md#topic-3.1.m) |
| IP flow verify | — | أداة Network Watcher تختبر هل يسمح NSG بحزمة بخمسة عناصر محددة وتسمي القاعدة المسؤولة. | [3.2.e](03-virtual-machines.md#topic-3.2.e) |
| IQN | — | الاسم المؤهل لعقدة iSCSI بصيغة iqn.yyyy-mm.domain:name، ويُستخدم للسماح للـ Initiators. | [5.3.i](05-storage-and-files.md#topic-5.3.i) |
| iSCSI | — | نقل أوامر SCSI فوق TCP/IP (Port 3260) لتقديم أقراص كتلية عبر الشبكة. | [5.3.i](05-storage-and-files.md#topic-5.3.i) |
| iSCSI initiator | — | الطرف العميل الذي يتصل بالـ Target ويرى الأقراص (خدمة MSiSCSI في Windows). | [5.3.i](05-storage-and-files.md#topic-5.3.i) |
| iSCSI target | — | الطرف الذي يقدم الأقراص (LUNs)؛ في Windows Server دور iSCSI Target Server بأقراص VHDX. | [5.3.i](05-storage-and-files.md#topic-5.3.i) |
| Item-level targeting | ILT | شرط على عنصر تفضيل واحد (مجموعة أمان، نطاق IP، نظام تشغيل…) يحدد الأجهزة أو المستخدمين الذين يُطبَّق عليهم. | [1.4.b](01-ad-ds.md#topic-1.4.b) |
| iWARP | — | RDMA فوق TCP، لا يحتاج إعداد DCB إلزامياً. | [5.3.f](05-storage-and-files.md#topic-5.3.f) |

<a id="gl-j"></a>

### J

| المصطلح (English) | الاختصار | المعنى بالعربية | انظر القسم |
|---|---|---|---|
| Just Enough Administration | JEA | نقطة PowerShell Remoting مقيدة تمنح المستخدم أوامر محددة فقط، وتعمل بحساب افتراضي مؤقت مع تسجيل كامل. | [2.1.b](02-hybrid-workloads.md#topic-2.1.b) |
| Just-in-time VM access | JIT | ميزة Defender for Cloud تُغلق Ports الإدارة في NSG وتفتحها مؤقتاً لعنوان محدد عند الطلب الموافق عليه. | [3.2.d](03-virtual-machines.md#topic-3.2.d) |

<a id="gl-k"></a>

### K

| المصطلح (English) | الاختصار | المعنى بالعربية | انظر القسم |
|---|---|---|---|
| KDC Proxy | KPS | خدمة تمرر طلبات Kerberos عبر HTTPS حتى يحصل Client خارج الشبكة على تذاكر للوصول عبر SMB over QUIC. | [5.2.d](05-storage-and-files.md#topic-5.2.d) |
| KDS root key | — | المفتاح الجذري لخدمة توزيع المفاتيح (Key Distribution Service) الذي تحتاجه gMSA؛ يُنشأ مرة واحدة في الـ Forest بـ Add-KdsRootKey. | [1.3.c](01-ad-ds.md#topic-1.3.c) |
| Kerberos | — | بروتوكول المصادقة الافتراضي في AD DS، يعتمد تذاكر TGT من الـ KDC وتذاكر خدمة لكل SPN، ويحتاج فرق وقت أقل من 5 دقائق. | [6.2.i](06-security.md#topic-6.2.i) |
| Kerberos armoring | FAST | حماية رسائل Kerberos الأولى داخل قناة مشفرة بتذكرة الحاسوب. | [6.2.e](06-security.md#topic-6.2.e) |
| Kerberos encryption types | — | خوارزميات تشفير التذاكر (AES256 وAES128 وRC4 القديم)؛ يُضبط الحساب على AES فقط بالخاصية msDS-SupportedEncryptionTypes. | [6.2.i](06-security.md#topic-6.2.i) |
| Key Distribution Center | KDC | خدمة على كل Domain Controller تصدر تذاكر TGT وتذاكر الخدمات. | [6.2.i](06-security.md#topic-6.2.i) |
| Key Master | — | DNS Server المسؤول عن توليد مفاتيح منطقة موقعة وتدويرها. | [4.1.f](04-networking.md#topic-4.1.f) |
| Key protector | — | طريقة فك قفل مفتاح التشفير: TPM أو TPM+PIN أو Startup key أو Recovery password أو Recovery key أو Password أو Auto-unlock. | [5.3.j](05-storage-and-files.md#topic-5.3.j) |
| Key Signing Key | KSK | مفتاح يوقّع مجموعة سجلات DNSKEY؛ عنه يُستخرج سجل DS للمنطقة الأب. | [4.1.f](04-networking.md#topic-4.1.f) |
| klist | — | أداة عرض تذاكر Kerberos وحذفها (purge) للمستخدم أو لجلسة الحاسوب (-li 0x3e7). | [7.3.f](07-monitoring-troubleshooting.md#topic-7.3.f) |
| Knowledge Consistency Checker | KCC | عملية على كل DC تبني اتصالات النسخ داخل الموقع (حلقة ثنائية الاتجاه) تلقائياً، وتُعيد حسابها دورياً. | [1.2.c](01-ad-ds.md#topic-1.2.c) |
| KRB_AP_ERR_MODIFIED | — | خطأ Kerberos يعني أن الخدمة لم تستطع فك التذكرة غالباً لأن الـ SPN مسجل على حساب غير الحساب الذي يشغل الخدمة. | [7.3.f](07-monitoring-troubleshooting.md#topic-7.3.f) |
| krbtgt_XXXXX | — | حساب krbtgt مستقل لكل RODC يوقّع به تذاكر TGT التي يصدرها، فاختراق الـ RODC لا يكشف مفتاح krbtgt الرئيسي. | [1.1.c](01-ad-ds.md#topic-1.1.c) |
| Kusto Query Language | KQL | لغة الاستعلام في Log Analytics، تُستخدم أيضاً في تنبيهات Log search. | [7.1.g](07-monitoring-troubleshooting.md#topic-7.1.g) |

<a id="gl-l"></a>

### L

| المصطلح (English) | الاختصار | المعنى بالعربية | انظر القسم |
|---|---|---|---|
| lastKnownParent | — | خاصية الكائن المحذوف التي تسجل الحاوية الأصلية، وتُستخدم لاستعادة الكائنات بالترتيب الصحيح. | [7.3.a](07-monitoring-troubleshooting.md#topic-7.3.a) |
| LDAP channel binding | — | ربط مصادقة LDAP بقناة TLS في LDAPS لمنع هجمات Relay. | [6.2.d](06-security.md#topic-6.2.d) |
| LDAP signing | — | اشتراط توقيع اتصالات LDAP على الـ DCs لمنع العبث والترحيل؛ الحدث 2889 يكشف الـ Clients غير الموقعة. | [6.2.d](06-security.md#topic-6.2.d) |
| Lease duration | — | مدة صلاحية العنوان المعطى (الافتراضي 8 أيام في Windows DHCP)، ويبدأ التجديد عند منتصفها. | [4.2.c](04-networking.md#topic-4.2.c) |
| Legacy LAPS | — | الإصدار القديم (MSI وخاصية ms-Mcs-AdmPwd) الذي حل محله Windows LAPS المدمج. | [6.1.g](06-security.md#topic-6.1.g) |
| Lingering object | — | كائن حُذف في بقية الـ Forest لكنه بقي على DC انقطع أطول من Tombstone lifetime؛ يُزال بـ repadmin /removelingeringobjects. | [1.2.c](01-ad-ds.md#topic-1.2.c) |
| Live Migration | — | نقل جهاز افتراضي يعمل بين Hosts دون توقف ملحوظ؛ يعمل داخل الـ Cluster أو بين Hosts مستقلين (Shared Nothing). | [3.1.i](03-virtual-machines.md#topic-3.1.i) |
| Load balance mode | — | نمط Failover يوزع فيه الـ Serverان العمل بنسبة (الافتراضي 50/50). | [4.2.e](04-networking.md#topic-4.2.e) |
| Log Analytics workspace | — | مستودع سجلات Azure Monitor تُخزن فيه البيانات في جداول وتُستعلم بلغة KQL. | [7.1.f](07-monitoring-troubleshooting.md#topic-7.1.f) |
| logman | — | أداة سطر أوامر لإنشاء Data Collector Sets وتشغيلها وتصديرها واستيرادها محلياً وعن بعد. | [7.1.b](07-monitoring-troubleshooting.md#topic-7.1.b) |
| Logon workstations | — | تقييد الحساب بتسجيل الدخول من حواسيب معينة فقط. | [6.2.f](06-security.md#topic-6.2.f) |
| Loopback processing | — | معالجة تطبق على المستخدم إعدادات المستخدم في الـ GPOs المطبقة على كائن الحاسوب (حسب الـ OU الذي فيه الحاسوب) لا حسب موقع حساب المستخدم، بوضع Merge أو Replace؛ شائعة في Servers الـ RDS. | [1.4.a](01-ad-ds.md#topic-1.4.a) |
| LSA protection | RunAsPPL | تشغيل عملية LSASS كعملية محمية لمنع قراءة ذاكرتها أو حقن الشيفرة فيها. | [6.2.d](06-security.md#topic-6.2.d) |
| LSDOU | — | ترتيب معالجة GPOs: Local ثم Site ثم Domain ثم OU؛ الأخير يفوز عند التعارض ما لم يكن هناك Enforced. | [1.4.a](01-ad-ds.md#topic-1.4.a) |

<a id="gl-m"></a>

### M

| المصطلح (English) | الاختصار | المعنى بالعربية | انظر القسم |
|---|---|---|---|
| MAC address spoofing | — | السماح للجهاز الافتراضي بإرسال إطارات بعناوين MAC غير عنوانه؛ لازم للأجهزة المتداخلة على External switch وللـ Guest teaming. | [3.1.c](03-virtual-machines.md#topic-3.1.c) |
| Machine Configuration | — | ميزة Azure Policy (الاسم السابق Guest Configuration) التي تدقق إعدادات داخل نظام التشغيل وتصححها اعتماداً على DSC. | [2.2.b](02-hybrid-workloads.md#topic-2.2.b) |
| Main mode / Quick mode | — | مرحلتا IPsec: Main mode لمصادقة الطرفين وإنشاء قناة آمنة، وQuick mode للاتفاق على حماية البيانات. | [6.1.i](06-security.md#topic-6.1.i) |
| Maintenance configuration | — | مورد يحدد نافذة الصيانة وتكرارها وتصنيفات التحديثات وسلوك إعادة التشغيل، ويُربط بالأجهزة أو بنطاقات ديناميكية. | [2.2.d](02-hybrid-workloads.md#topic-2.2.d) |
| Managed disk | — | قرص Azure تديره المنصة كمورد مستقل (مع حساب التخزين ضمنياً)، وله نوع وحجم ومستوى أداء. | [3.2.a](03-virtual-machines.md#topic-3.2.a) |
| Managed identity | — | هوية في Microsoft Entra ID تديرها Azure لمورد ما (VM أو جهاز Arc أو Automation account) فلا يحتاج كلمات سر مخزنة. | [2.2.e](02-hybrid-workloads.md#topic-2.2.e) |
| Managed Service Account | sMSA | حساب خدمة يدير AD DS كلمة مروره تلقائياً، مقيد بحاسوب واحد. | [1.3.c](01-ad-ds.md#topic-1.3.c) |
| Mark of the Web | MotW | علامة Zone.Identifier في Alternate Data Stream تُضاف للملفات المنزلة من الإنترنت ويعتمد عليها SmartScreen. | [6.1.d](06-security.md#topic-6.1.d) |
| Maximum Client Lead Time | MCLT | أقصى مدة يمدد بها Server إيجاراً بعد آخر معلومة يعرفها الشريك، وتحكم توقيت الانتقال إلى Partner down (الافتراضي ساعة). | [4.2.e](04-networking.md#topic-4.2.e) |
| Memory buffer | — | نسبة إضافية فوق طلب الجهاز تحاول Hyper-V حجزها له (افتراضياً 20%). | [3.1.d](03-virtual-machines.md#topic-3.1.d) |
| Memory leak | — | زيادة مطردة في ذاكرة عملية (Private Bytes) أو Pool دون تحرير، تُكشف بتسجيل طويل. | [7.2.e](07-monitoring-troubleshooting.md#topic-7.2.e) |
| Memory weight | — | أولوية الجهاز (Priority) عند تنافس الأجهزة على ذاكرة غير كافية. | [3.1.d](03-virtual-machines.md#topic-3.1.d) |
| Metadata cleanup | — | إزالة آثار DC فُقد نهائياً من AD DS (كائن NTDS Settings وحساب الحاسوب وسجلات DNS) بالأداة ntdsutil أو حذف الكائن من الأدوات الرسومية. | [7.3.e](07-monitoring-troubleshooting.md#topic-7.3.e) |
| Microsoft Defender for Cloud | — | منصة إدارة الوضع الأمني وحماية الأحمال في Azure والسحب الأخرى والمقر عبر Arc. | [6.1.h](06-security.md#topic-6.1.h) |
| Microsoft Defender for Endpoint | MDE | حل EDR ومكافحة البرامج الضارة الذي تفعّله Defender for Servers على الأجهزة (خدمة Sense). | [6.1.h](06-security.md#topic-6.1.h) |
| Microsoft Defender SmartScreen | — | حماية تقيّم سمعة الملفات والتطبيقات والمواقع المنزلة وتحذر من غير المعروف أو الضار أو تمنعه. | [6.1.d](06-security.md#topic-6.1.d) |
| Microsoft Entra Password Protection | — | منع كلمات المرور الضعيفة في AD DS بقائمة المحظورات العامة وقائمة مخصصة، عبر DC agent على الـ DCs وProxy يتصل بـ Azure. | [6.2.b](06-security.md#topic-6.2.b) |
| Mirror resiliency | — | مرونة بنسختين (Two-way) أو ثلاث (Three-way) من البيانات؛ أداء جيد وكفاءة سعة أقل. | [5.3.b](05-storage-and-files.md#topic-5.3.b) |
| Mirror-accelerated parity | — | وحدة تجمع طبقة Mirror لسرعة الكتابة وطبقة Parity للسعة على ReFS. | [5.3.c](05-storage-and-files.md#topic-5.3.c) |
| MMIO space | — | مساحة الذاكرة المعيّنة للمدخلات والمخرجات التي يحتاج بعض الـ GPUs زيادتها في الجهاز قبل التعيين (LowMemoryMappedIoSpace وHighMemoryMappedIoSpace). | [3.1.f](03-virtual-machines.md#topic-3.1.f) |
| Mount point | — | ربط وحدة تخزين بمجلد فارغ على وحدة NTFS بدلاً من حرف قرص. | [5.3.a](05-storage-and-files.md#topic-5.3.a) |
| MPIO | — | ميزة تعدد المسارات إلى التخزين للتحمل وتوزيع الحمل، مع Microsoft DSM وسياسات مثل Round Robin. | [5.3.i](05-storage-and-files.md#topic-5.3.i) |
| _msdcs | — | منطقة فرعية تحمل سجلات تحديد مواقع الـ DCs وسجلات CNAME لكل DC بمعرّف GUID، وتُنسخ على مستوى الـ Forest. | [4.1.a](04-networking.md#topic-4.1.a) |
| msFVE-RecoveryInformation | — | كائن ابن لكائن الحاسوب في AD DS يحفظ كلمة استرداد BitLocker ومعرّفها. | [5.3.k](05-storage-and-files.md#topic-5.3.k) |
| Multimaster replication | — | نموذج نسخ AD DS: كل DC قابل للكتابة يقبل التغييرات وينسخها إلى البقية، وتُحل التعارضات بأرقام الإصدار والوقت. | [1.2.c](01-ad-ds.md#topic-1.2.c) |

<a id="gl-n"></a>

### N

| المصطلح (English) | الاختصار | المعنى بالعربية | انظر القسم |
|---|---|---|---|
| Name Resolution Policy Table | NRPT | جدول سياسة في Client Windows يحدد لكل نطاق متطلبات خاصة مثل وجوب التحقق بـ DNSSEC. | [4.1.f](04-networking.md#topic-4.1.f) |
| Name suffix routing | — | إعداد في ثقة الـ Forest يحدد لاحقات الأسماء (UPN وDNS) التي تُوجَّه طلبات المصادقة لها إلى الـ Forest الآخر. | [1.2.a](01-ad-ds.md#topic-1.2.a) |
| Nested resiliency | — | مرونة خاصة بـ S2D على Nodeين تتحمل فشل Node وقرص في الوقت نفسه. | [5.3.c](05-storage-and-files.md#topic-5.3.c) |
| Nested virtualization | — | تشغيل Hyper-V داخل جهاز افتراضي بتمرير امتدادات الافتراضية إليه (ExposeVirtualizationExtensions) والجهاز متوقف؛ وما دام Hyper-V يعمل داخله لا تتغير ذاكرته (حتى مع Dynamic Memory). | [3.1.c](03-virtual-machines.md#topic-3.1.c) |
| Network Level Authentication | NLA | مصادقة المستخدم قبل إنشاء جلسة RDP كاملة، تقلل استهلاك الموارد وهجمات ما قبل المصادقة. | [2.1.d](02-hybrid-workloads.md#topic-2.1.d) |
| Network Location Awareness | NLA (service) | خدمة تصنف كل شبكة (DomainAuthenticated أو Private أو Public) فتحدد Firewall profile المطبق. | [7.2.a](07-monitoring-troubleshooting.md#topic-7.2.a) |
| Network security group | NSG | قائمة قواعد Allow/Deny بأولويات تُطبق على Subnet أو NIC لتصفية الحركة. | [3.2.e](03-virtual-machines.md#topic-3.2.e) |
| NIC Teaming (LBFO) | LBFO | تجميع بطاقات شبكة فعلية لتوزيع الحمل والتحمل على مستوى نظام التشغيل؛ لم يعد مدعوماً تحت Hyper-V Virtual Switch في الإصدارات الحديثة لصالح SET. | [3.1.l](03-virtual-machines.md#topic-3.1.l) |
| nltest | — | أداة تشخيص Netlogon: /sc_verify و/sc_reset للقناة الآمنة، و/dsgetdc لاكتشاف DC، و/dclist لسرد الـ DCs. | [7.3.g](07-monitoring-troubleshooting.md#topic-7.3.g) |
| Node drain | — | تفريغ Node من الأدوار بنقلها حية إلى Nodes أخرى (Suspend-ClusterNode -Drain) قبل الصيانة. | [3.1.i](03-virtual-machines.md#topic-3.1.i) |
| Nonauthoritative restore | — | استعادة الـ DC من نسخة احتياطية ثم تلقي التغييرات الأحدث من شركائه بالنسخ العادي. | [7.3.b](07-monitoring-troubleshooting.md#topic-7.3.b) |
| Nonauthoritative SYSVOL sync | D2 | إعادة مزامنة SYSVOL على DC واحد تالف من شركائه بتعطيل اشتراكه ثم تفعيله (msDFSR-Enabled). | [7.3.c](07-monitoring-troubleshooting.md#topic-7.3.c) |
| Normalized IOPS | — | وحدة القياس في Storage QoS: كل عملية حتى 8 KB تُعد واحدة، والأكبر تُعد عدة عمليات. | [5.3.g](05-storage-and-files.md#topic-5.3.g) |
| NSEC3 | — | سجل يثبت عدم وجود اسم بطريقة تصعّب تعداد أسماء المنطقة، مقابل NSEC. | [4.1.f](04-networking.md#topic-4.1.f) |
| NTDS.dit | — | ملف قاعدة بيانات AD DS على كل Domain Controller، ويُرافقه ملفات السجلات (Logs) في مجلد NTDS. | [1.1.a](01-ad-ds.md#topic-1.1.a) |
| ntdsutil | — | أداة إدارة قاعدة AD DS: IFM، والاستعادة المرجعية، وانتزاع أدوار FSMO، وتنظيف البيانات الوصفية، وصيانة القاعدة. | [7.3.e](07-monitoring-troubleshooting.md#topic-7.3.e) |
| NTFS | — | نظام الملفات التقليدي في Windows: أذونات وتدقيق وضغط وEFS وحصص قرص، ويقلع منه النظام. | [5.3.h](05-storage-and-files.md#topic-5.3.h) |
| NTFS permissions | — | أذونات نظام الملفات على الملفات والمجلدات، تُطبق محلياً وعبر الشبكة وتورث افتراضياً. | [5.2.a](05-storage-and-files.md#topic-5.2.a) |
| NTLM | — | بروتوكول مصادقة قديم بالتحدي والاستجابة، يُستخدم عند فشل Kerberos؛ يُدقق استخدامه ثم يُقيَّد تدريجياً. | [6.2.i](06-security.md#topic-6.2.i) |
| NUMA spanning | — | سماح Hyper-V بتوزيع ذاكرة الجهاز على أكثر من عقدة NUMA؛ تعطيله يحسن الأداء ويقلل المرونة. | [3.1.d](03-virtual-machines.md#topic-3.1.d) |

<a id="gl-o"></a>

### O

| المصطلح (English) | الاختصار | المعنى بالعربية | انظر القسم |
|---|---|---|---|
| Offline files caching | — | إعداد CachingMode للمشاركة يحدد هل يحتفظ الـ Client بنسخ دون اتصال؛ يُضبط None للبيانات الحساسة. | [5.2.a](05-storage-and-files.md#topic-5.2.a) |
| OpenSSH Server | sshd | خادم SSH المدمج كـ Windows Capability في Windows Server؛ يستمع على TCP 22 ويقرأ إعداده من sshd_config. | [2.1.c](02-hybrid-workloads.md#topic-2.1.c) |
| Organizational Unit | OU | حاوية داخل الـ Domain لتنظيم الكائنات وربط GPOs وتفويض الإدارة. | [1.3.a](01-ad-ds.md#topic-1.3.a) |
| OSConfig | — | منصة إعداد أمني في Windows Server 2025 تطبق خطوط الأساس (Member server وDomain controller وWorkgroup member) وتراقب الانحراف وتصححه. | [6.1.f](06-security.md#topic-6.1.f) |

<a id="gl-p"></a>

### P

| المصطلح (English) | الاختصار | المعنى بالعربية | انظر القسم |
|---|---|---|---|
| Parity resiliency | — | مرونة بحساب Parity (منفرد أو مزدوج) تعطي كفاءة سعة أعلى وأداء كتابة أقل؛ مناسبة للأرشيف. | [5.3.b](05-storage-and-files.md#topic-5.3.b) |
| Password Protection proxy | — | خدمة على Server عضو تنقل سياسة كلمات المرور من Azure إلى الـ DC agents، فلا يحتاج الـ DC إلى إنترنت. | [6.2.b](06-security.md#topic-6.2.b) |
| Password Replication Policy | PRP | قائمتا السماح والمنع اللتان تحددان الحسابات التي يجوز للـ RODC حفظ كلمات مرورها؛ المنع يتغلب على السماح دائماً. | [1.1.d](01-ad-ds.md#topic-1.1.d) |
| Password Settings Object | PSO | الكائن الذي يحمل إعدادات FGPP؛ عند تعدد الـ PSOs يفوز الأقل قيمة Precedence، والمطبق مباشرة على المستخدم يفوز على المطبق عبر مجموعة. | [6.2.a](06-security.md#topic-6.2.a) |
| pathping | — | أداة تجمع tracert مع إحصاءات فقد الحزم لكل قفزة. | [7.2.a](07-monitoring-troubleshooting.md#topic-7.2.a) |
| PDC Emulator | — | دور FSMO على مستوى الـ Domain: مصدر الوقت المرجعي، ويتلقى تغييرات كلمات المرور فوراً، ويعالج القفل؛ ومحاكي PDC في Forest root هو قمة هرم الوقت. | [1.1.e](01-ad-ds.md#topic-1.1.e) |
| Performance counter | — | قياس في صيغة \Object(Instance)\Counter مثل \Processor(_Total)\% Processor Time. | [7.1.a](07-monitoring-troubleshooting.md#topic-7.1.a) |
| Performance counter alert | — | جامع بيانات يراقب عداداً ويطلق إجراء (حدث في السجل، أو تشغيل مهمة، أو بدء DCS آخر) عند تجاوز حد. | [7.1.b](07-monitoring-troubleshooting.md#topic-7.1.b) |
| Performance Monitor | — | أداة Windows لعرض عدادات الأداء آنياً وتسجيلها وقراءة السجلات المحفوظة. | [7.1.a](07-monitoring-troubleshooting.md#topic-7.1.a) |
| Periodic assessment | — | إعداد في Update Manager يفحص التحديثات الناقصة تلقائياً كل 24 ساعة تقريباً. | [2.2.d](02-hybrid-workloads.md#topic-2.2.d) |
| Planned failover | — | نقل مخطط إلى موقع النسخة بعد إيقاف الجهاز الأساسي وإرسال آخر التغييرات، بلا فقد بيانات. | [3.1.n](03-virtual-machines.md#topic-3.1.n) |
| Port mirroring | — | نسخ حركة محول جهاز (Source) إلى محول جهاز آخر (Destination) على الـ Virtual Switch نفسه للتحليل. | [3.1.k](03-virtual-machines.md#topic-3.1.k) |
| Post-authentication actions | — | إجراء Windows LAPS بعد استخدام كلمة المرور (تدوير، تسجيل خروج، إعادة تشغيل) عند انتهاء فترة السماح. | [6.1.g](06-security.md#topic-6.1.g) |
| PowerShell Direct | — | تشغيل PowerShell داخل ضيف Windows من الـ Host عبر VMBus بالمعامل -VMName، دون شبكة أو إعداد Firewall، باعتماد الضيف. | [3.1.b](03-virtual-machines.md#topic-3.1.b) |
| PowerShell Remoting | — | تشغيل أوامر PowerShell على أجهزة بعيدة عبر WS-Management (WinRM) أو SSH، تفاعلياً بـ Enter-PSSession أو دفعة بـ Invoke-Command. | [2.1.b](02-hybrid-workloads.md#topic-2.1.b) |
| Premium SSD v2 | — | نوع قرص Azure يُضبط فيه الحجم وIOPS والإنتاجية بشكل مستقل. | [3.2.a](03-virtual-machines.md#topic-3.2.a) |
| Primary member | — | العضو الذي تُعد بياناته مرجعية في النسخ الأولي، فتفوز ملفاته عند التعارض الأول. | [5.2.c](05-storage-and-files.md#topic-5.2.c) |
| Primary zone | — | منطقة DNS قابلة للكتابة على الـ Server، مدمجة في AD DS أو مخزنة في ملف. | [4.1.b](04-networking.md#topic-4.1.b) |
| Priority Flow Control | PFC | إيقاف مؤقت لأولوية واحدة عند الازدحام بدلاً من إسقاط الحزم، أساسي لـ RoCE. | [5.3.f](05-storage-and-files.md#topic-5.3.f) |
| Private Endpoint | — | NIC بعنوان خاص في VNet يمثل خدمة PaaS (مثل حساب تخزين)، ويحتاج حل اسم الخدمة إلى العنوان الخاص. | [4.1.d](04-networking.md#topic-4.1.d) |
| Private switch | — | Virtual Switch يصل الأجهزة الافتراضية ببعضها فقط دون الـ Host. | [3.1.m](03-virtual-machines.md#topic-3.1.m) |
| Privileged Access Management feature | PAM | ميزة اختيارية في الـ Forest تتيح عضوية مجموعات مؤقتة بانتهاء صلاحية (MemberTimeToLive)؛ لا يُتراجع عن تفعيلها. | [6.2.e](06-security.md#topic-6.2.e) |
| Privileged Access Workstation | PAW | محطة مقواة مخصصة للمهام الإدارية فقط، ومنها وحدها يُسمح لحسابات Tier 0 بالدخول. | [6.2.e](06-security.md#topic-6.2.e) |
| Processor Queue Length | — | عداد عدد الخيوط المنتظرة للمعالج؛ ارتفاعه المستمر مقارنة بعدد الأنوية يدل على اختناق المعالج. | [7.2.e](07-monitoring-troubleshooting.md#topic-7.2.e) |
| Production checkpoint | — | نقطة استعادة تستخدم VSS داخل الضيف لحالة متسقة للتطبيقات دون حفظ الذاكرة؛ الافتراضي في Hyper-V الحديث ومدعوم للـ Domain Controllers. | [3.1.h](03-virtual-machines.md#topic-3.1.h) |
| Protected Users | — | مجموعة أمان تفرض حماية إضافية على أعضائها: لا NTLM ولا DES/RC4 ولا تفويض ولا اعتماد مخزن، وTGT لأربع ساعات. | [6.2.c](06-security.md#topic-6.2.c) |

<a id="gl-q"></a>

### Q

| المصطلح (English) | الاختصار | المعنى بالعربية | انظر القسم |
|---|---|---|---|
| Quorum | — | آلية تصويت تحدد هل يبقى الـ Cluster عاملاً عند انقسامه؛ تُعتمد أغلبية الأصوات مع Witness عند الحاجة. | [3.1.i](03-virtual-machines.md#topic-3.1.i) |
| Quota template | — | قالب حصة يُطبق على مجلدات متعددة ويحدّثها مركزياً. | [5.2.b](05-storage-and-files.md#topic-5.2.b) |

<a id="gl-r"></a>

### R

| المصطلح (English) | الاختصار | المعنى بالعربية | انظر القسم |
|---|---|---|---|
| RDMA | — | الوصول المباشر إلى الذاكرة البعيدة؛ تقنياته iWARP وRoCE (v2) وInfiniBand. | [5.3.f](05-storage-and-files.md#topic-5.3.f) |
| Read-Only Domain Controller | RODC | Domain Controller بنسخة للقراءة فقط من قاعدة البيانات، لا يحفظ كلمات المرور إلا لمن تسمح به PRP؛ مناسب للفروع ضعيفة الحماية المادية. | [1.1.c](01-ad-ds.md#topic-1.1.c) |
| Read-only replicated folder | — | عضو DFSR لا تُقبل فيه التعديلات المحلية، مناسب للفروع التي تستهلك البيانات فقط. | [5.2.c](05-storage-and-files.md#topic-5.2.c) |
| Realm trust | — | ثقة مع Kerberos realm خارج Windows مثل MIT Kerberos. | [1.2.a](01-ad-ds.md#topic-1.2.a) |
| Recovery password | — | رقم من 48 خانة لفك قفل وحدة BitLocker في وضع الاسترداد؛ يُنسخ احتياطياً إلى AD DS أو Microsoft Entra ID. | [5.3.k](05-storage-and-files.md#topic-5.3.k) |
| Recovery point | — | نقطة استعادة إضافية يحتفظ بها Hyper-V Replica، ويمكن أن تكون متسقة للتطبيقات بـ VSS. | [3.1.n](03-virtual-machines.md#topic-3.1.n) |
| Recursion scope | — | مجموعة إعدادات تكرار (تفعيل وForwarders) تختارها السياسة حسب الـ Client أو الـ Interface. | [4.1.e](04-networking.md#topic-4.1.e) |
| Referral | — | قائمة الأهداف التي يرسلها Namespace server للـ Client مرتبة حسب الموقع والتكلفة والأولوية، وتُحفظ مؤقتاً لمدة محددة. | [5.2.c](05-storage-and-files.md#topic-5.2.c) |
| ReFS | — | نظام ملفات مرن يكتشف التلف ويصلحه مع Storage Spaces، ويدعم Block cloning وIntegrity streams؛ مفضل لـ Hyper-V وS2D والنسخ الاحتياطي. | [5.3.h](05-storage-and-files.md#topic-5.3.h) |
| Registered server | — | Windows Server ثُبت عليه وكيل Azure File Sync وسُجل في Storage Sync Service. | [5.1.c](05-storage-and-files.md#topic-5.1.c) |
| Remediation task | — | مهمة في Azure Policy تطبق التصحيح على الموارد غير الممتثلة الموجودة مسبقاً لسياسات DeployIfNotExists وModify. | [2.2.b](02-hybrid-workloads.md#topic-2.2.b) |
| Remote Credential Guard | — | وضع RDP يُبقي الاعتماد على جهاز المسؤول ويعيد توجيه طلبات Kerberos إليه، فلا تبقى أسرار على الـ Server الهدف. | [2.1.d](02-hybrid-workloads.md#topic-2.1.d) |
| Remote Desktop Protocol | RDP | بروتوكول سطح المكتب البعيد على TCP/UDP 3389، يُفعّل بالقيمة fDenyTSConnections = 0 وقاعدة Firewall. | [2.1.d](02-hybrid-workloads.md#topic-2.1.d) |
| Remote Desktop Users | — | مجموعة محلية مدمجة يُسمح لأعضائها بتسجيل الدخول عبر RDP دون أن يكونوا مسؤولين. | [2.1.d](02-hybrid-workloads.md#topic-2.1.d) |
| Remote Differential Compression | RDC | خوارزمية ترسل الأجزاء المتغيرة من الملف فقط في DFSR. | [5.2.c](05-storage-and-files.md#topic-5.2.c) |
| repadmin | — | الأداة الرئيسية لتشخيص النسخ: /replsummary و/showrepl و/syncall و/replicate و/showobjmeta. | [7.3.d](07-monitoring-troubleshooting.md#topic-7.3.d) |
| repair-bde | — | أداة لاستخراج البيانات من وحدة BitLocker تالفة إلى وحدة أخرى بكلمة الاسترداد أو مفتاحه. | [5.3.k](05-storage-and-files.md#topic-5.3.k) |
| Replica Broker | — | دور في الـ Cluster يمثل الـ Cluster كـ Replica server واحد مهما تنقلت الأجهزة بين الـ Nodes. | [3.1.n](03-virtual-machines.md#topic-3.1.n) |
| Replication group | — | مجموعة أعضاء DFSR والاتصالات بينهم والمجلدات المنسوخة. | [5.2.c](05-storage-and-files.md#topic-5.2.c) |
| Reset-ComputerMachinePassword | — | Cmdlet يعيد تعيين كلمة مرور حساب الحاسوب لإصلاح الثقة من داخل الجهاز. | [7.3.g](07-monitoring-troubleshooting.md#topic-7.3.g) |
| Resolve-DnsName | — | Cmdlet لاستعلام DNS بدقة (النوع، والـ Server، وتجاوز الـ Cache، وDNSSEC) بديلاً عن nslookup. | [7.2.b](07-monitoring-troubleshooting.md#topic-7.2.b) |
| Resource-based constrained delegation | RBCD | تفويض Kerberos يُعرَّف على المورد الهدف بالخاصية PrincipalsAllowedToDelegateToAccount، ولا يحتاج صلاحية Domain Admin. | [2.1.b](02-hybrid-workloads.md#topic-2.1.b) |
| Restricted Admin mode | — | وضع RDP لا يرسل الاعتماد إلى الـ Server ويستخدم هوية الحاسوب للوصول الشبكي؛ يتطلب أن يكون المستخدم مسؤولاً على الهدف. | [2.1.d](02-hybrid-workloads.md#topic-2.1.d) |
| Resultant Set of Policy | RSoP | النتيجة الفعلية لكل GPOs المطبقة على حاسوب ومستخدم؛ تُعرض بـ gpresult أو Get-GPResultantSetOfPolicy. | [1.4.a](01-ad-ds.md#topic-1.4.a) |
| Retired disk | — | قرص يُعلَّم Retired لتُنقل بياناته عنه قبل إزالته من الـ Pool. | [5.3.b](05-storage-and-files.md#topic-5.3.b) |
| Revealed accounts | — | الحسابات التي حُفظت كلمات مرورها فعلاً على الـ RODC؛ هي القائمة التي يُعاد تعيين كلمات مرورها عند سرقة الـ RODC. | [1.1.d](01-ad-ds.md#topic-1.1.d) |
| Reverse lookup zone | — | منطقة لتحويل العنوان إلى اسم بسجلات PTR تحت in-addr.arpa أو ip6.arpa. | [4.1.b](04-networking.md#topic-4.1.b) |
| RID Master | — | دور FSMO على مستوى الـ Domain يوزع مجموعات أرقام RID على الـ DCs لتكوين SIDs فريدة للكائنات الجديدة. | [1.1.e](01-ad-ds.md#topic-1.1.e) |
| Robocopy | — | أداة نسخ ملفات متينة تحافظ على الأذونات والسمات، مع تعدد الخيوط (/MT) ونمط المرآة (/MIR)؛ شائعة في الترحيل إلى Azure Files. | [5.1.f](05-storage-and-files.md#topic-5.1.f) |
| RoCE v2 | — | RDMA فوق Ethernet وUDP/IP؛ يحتاج شبكة بلا فقد (Lossless) بإعداد DCB وPFC على الـ Hosts والـ Switches. | [5.3.f](05-storage-and-files.md#topic-5.3.f) |
| Role capability file | .psrc | ملف يحدد الأوامر والمعاملات والوظائف المرئية لدور JEA، ويوضع في مجلد RoleCapabilities داخل Module. | [2.1.b](02-hybrid-workloads.md#topic-2.1.b) |
| Root hints | — | قائمة خوادم الجذر التي يستخدمها DNS Server للحل التكراري عند غياب Forwarder أو فشله. | [4.1.c](04-networking.md#topic-4.1.c) |
| Router Guard | — | إعداد يسقط رسائل Router Advertisement وRedirect الصادرة من الجهاز الافتراضي. | [3.1.k](03-virtual-machines.md#topic-3.1.k) |
| RRSIG | — | سجل التوقيع المرافق لكل مجموعة سجلات موقعة. | [4.1.f](04-networking.md#topic-4.1.f) |
| Runbook | — | سكربت (PowerShell أو Python أو رسومي) يُنشر في Automation account ويُشغّل يدوياً أو بجدول أو Webhook. | [2.2.e](02-hybrid-workloads.md#topic-2.2.e) |
| Runtime memory resize | — | تغيير ذاكرة جهاز يعمل: رفع الحد الأقصى وخفض الأدنى مع Dynamic Memory، أو تعديل الذاكرة الثابتة منذ Windows Server 2016 لضيوف Windows 10/Server 2016 فما بعد. | [3.1.d](03-virtual-machines.md#topic-3.1.d) |

<a id="gl-s"></a>

### S

| المصطلح (English) | الاختصار | المعنى بالعربية | انظر القسم |
|---|---|---|---|
| S2D cache | — | أسرع الأقراص (NVMe أو SSD) تُربط تلقائياً كـ Cache للكتابة (والقراءة مع HDD) أمام أقراص السعة. | [5.3.c](05-storage-and-files.md#topic-5.3.c) |
| sAMAccountName | — | اسم الحساب القديم بصيغة DOMAIN\user، وطوله محدود بـ 20 حرفاً للمستخدمين. | [1.3.a](01-ad-ds.md#topic-1.3.a) |
| Schema Admins | — | مجموعة تسمح بتعديل الـ Schema؛ تبقى فارغة إلا أثناء التعديل. | [6.2.g](06-security.md#topic-6.2.g) |
| Schema Master | — | دور FSMO على مستوى الـ Forest يملك وحده صلاحية تعديل الـ Schema. | [1.1.e](01-ad-ds.md#topic-1.1.e) |
| Secondary zone | — | نسخة للقراءة فقط من منطقة تُحدَّث بنقل المناطق (Zone transfer) من Server أساسي. | [4.1.b](04-networking.md#topic-4.1.b) |
| Secure channel | — | قناة Netlogon الآمنة بين الحاسوب العضو والـ Domain تعتمد كلمة مرور حساب الحاسوب، التي تتغير تلقائياً كل 30 يوماً افتراضياً. | [7.3.g](07-monitoring-troubleshooting.md#topic-7.3.g) |
| Secure dynamic update | — | تسجيل السجلات تلقائياً مع التحقق من هوية المسجل بـ Kerberos، متاح في المناطق المدمجة فقط. | [4.1.a](04-networking.md#topic-4.1.a) |
| Security Compliance Toolkit | SCT | حزمة Microsoft لخطوط الأساس الأمنية كـ GPOs مع أدوات المقارنة مثل Policy Analyzer وLGPO. | [6.1.e](06-security.md#topic-6.1.e) |
| Security filtering | — | حصر تطبيق الـ GPO بمجموعات معينة عبر أذونات Read وApply Group Policy؛ يجب أن يبقى Read لـ Authenticated Users أو Domain Computers. | [1.4.a](01-ad-ds.md#topic-1.4.a) |
| Security group | — | مجموعة لها SID تُستخدم في أذونات الموارد والحقوق؛ تقابلها Distribution group للبريد فقط. | [1.3.a](01-ad-ds.md#topic-1.3.a) |
| Security Options | — | قسم في Local Policies داخل الـ GPO يضبط سلوكيات أمنية مثل LDAP signing وتقييد NTLM وأسماء الحسابات. | [6.1.e](06-security.md#topic-6.1.e) |
| SEHOP | — | حماية سلسلة معالجات الاستثناءات من الكتابة الفوقية في الذاكرة. | [6.1.a](06-security.md#topic-6.1.a) |
| Selective authentication | — | خيار ثقة لا يسمح للمستخدمين من الطرف الآخر إلا بالوصول إلى الحواسيب التي مُنحوا عليها صراحة حق Allowed to Authenticate. | [1.2.a](01-ad-ds.md#topic-1.2.a) |
| Server Core | — | خيار تثبيت Windows Server بلا واجهة رسومية كاملة؛ سطح هجوم أصغر وتحديثات أقل، ويُدار بـ PowerShell وsconfig وWindows Admin Center. | [1.1.a](01-ad-ds.md#topic-1.1.a) |
| Server endpoint | — | مسار على Server مسجّل (مجلد على وحدة NTFS غير وحدة النظام) يشارك في Sync group. | [5.1.c](05-storage-and-files.md#topic-5.1.c) |
| Server Operators | — | مجموعة مدمجة تدير الـ DCs (الخدمات والمشاركات والإيقاف) وتُعد عملياً Tier 0. | [6.2.g](06-security.md#topic-6.2.g) |
| Service principal | — | هوية تطبيق في Microsoft Entra ID تُستخدم لتسجيل أجهزة Arc بالجملة بأقل صلاحية (دور Azure Connected Machine Onboarding). | [2.2.a](02-hybrid-workloads.md#topic-2.2.a) |
| Service Principal Name | SPN | اسم فريد يربط خدمة (مثل HTTP/web.corp.example.com) بحساب في AD DS حتى يصدر الـ KDC تذكرة Kerberos لها؛ التكرار يكسر المصادقة. | [6.2.i](06-security.md#topic-6.2.i) |
| Session configuration file | .pssc | ملف يعرّف نقطة JEA: نوع الجلسة RestrictedRemoteServer، وحساب التشغيل، وربط المجموعات بالأدوار، ومجلد التسجيل. | [2.1.b](02-hybrid-workloads.md#topic-2.1.b) |
| Share permissions | — | أذونات على مستوى المشاركة (Read وChange وFull Control) تُطبق عبر الشبكة فقط، وتجتمع مع NTFS فيفوز الأشد تقييداً. | [5.2.a](05-storage-and-files.md#topic-5.2.a) |
| Share snapshot | — | لقطة للقراءة فقط لمشاركة Azure Files في لحظة، تظهر كـ Previous Versions في Windows. | [5.1.a](05-storage-and-files.md#topic-5.1.a) |
| Share soft delete | — | الاحتفاظ بالمشاركة المحذوفة مدة محددة (1–365 يوماً) لإمكان استعادتها. | [5.1.a](05-storage-and-files.md#topic-5.1.a) |
| Shortcut trust | — | ثقة يدوية بين Domainين داخل الـ Forest نفسه لتقصير مسار الإحالة في الـ Forests العميقة. | [1.2.a](01-ad-ds.md#topic-1.2.a) |
| SID filtering | — | حماية على الثقات الخارجية وثقات الـ Forest تحذف SIDs غريبة من sIDHistory في التذكرة لمنع رفع الصلاحيات عبر الثقة. | [1.2.a](01-ad-ds.md#topic-1.2.a) |
| Site link | — | كائن يصل بين موقعين أو أكثر وله تكلفة (Cost) وفترة نسخ (افتراضياً 180 دقيقة، وأقلها 15) وجدول زمني. | [1.2.b](01-ad-ds.md#topic-1.2.b) |
| Site link bridge | — | كائن يجعل الـ Site links متعدية لحساب مسارات النسخ؛ الجسر التلقائي مفعّل افتراضياً لكل الـ Links. | [1.2.b](01-ad-ds.md#topic-1.2.b) |
| Smart card is required for interactive logon | — | خيار يفرض البطاقة الذكية ويضبط كلمة مرور الحساب على قيمة عشوائية طويلة. | [6.2.f](06-security.md#topic-6.2.f) |
| Smart Paging | — | ملف ترحيل مؤقت تستخدمه Hyper-V عند إعادة تشغيل جهاز لا تتوافر له ذاكرة Startup، ويُزال بعد الإقلاع. | [3.1.d](03-virtual-machines.md#topic-3.1.d) |
| SMB authentication rate limiter | — | تأخير محاولات المصادقة الفاشلة على SMB Server لإبطاء التخمين (InvalidAuthenticationDelayTimeInMs). | [5.2.e](05-storage-and-files.md#topic-5.2.e) |
| SMB client access control | — | تقييد اتصال SMB over QUIC بالـ Clients الذين يملكون شهادات معينة (Grant/Block) مع RequireClientAuthentication. | [5.2.d](05-storage-and-files.md#topic-5.2.d) |
| SMB dialect | — | إصدار بروتوكول SMB المتفاوض عليه (2.0.2 حتى 3.1.1)؛ SMB 1.0 غير مثبت افتراضياً ويجب ألا يُستخدم. | [5.2.e](05-storage-and-files.md#topic-5.2.e) |
| SMB Direct | — | SMB 3 فوق RDMA: نقل مباشر بين ذاكرة الطرفين بأقل حمل على المعالج وزمن منخفض؛ يتطلب بطاقات RDMA. | [5.3.f](05-storage-and-files.md#topic-5.3.f) |
| SMB encryption | — | تشفير بيانات SMB 3 من طرف إلى طرف على مستوى المشاركة أو الـ Server. | [5.2.e](05-storage-and-files.md#topic-5.2.e) |
| SMB Multichannel | — | استخدام عدة اتصالات شبكة لجلسة SMB واحدة لرفع الإنتاجية والتحمل، مفعّل افتراضياً. | [5.2.e](05-storage-and-files.md#topic-5.2.e) |
| SMB over QUIC | — | نقل SMB داخل QUIC على UDP 443 مع TLS 1.3 وشهادة على الـ Server، للوصول الآمن إلى الملفات من الإنترنت دون VPN. | [5.2.d](05-storage-and-files.md#topic-5.2.d) |
| SMB signing | — | توقيع رسائل SMB لمنع العبث وهجمات الترحيل (Relay)؛ في Windows Server 2025 أصبح التوقيع الصادر مطلوباً افتراضياً، والوارد مطلوباً افتراضياً على الـ Domain Controllers. | [5.2.e](05-storage-and-files.md#topic-5.2.e) |
| Split-brain DNS | — | إعادة إجابات مختلفة للاسم نفسه للـ Clients الداخليين والخارجيين، تُنفذ بالسياسات أو بخوادم منفصلة. | [4.1.e](04-networking.md#topic-4.1.e) |
| SR log volume | — | وحدة تخزين سريعة على كل طرف تُكتب فيها العمليات قبل تطبيقها في Storage Replica، ويُحدد حجم السجل بالمعامل LogSizeInBytes. | [5.3.d](05-storage-and-files.md#topic-5.3.d) |
| SR-IOV | — | تقسيم بطاقة شبكة فعلية إلى وظائف افتراضية تُعطى للأجهزة مباشرة متجاوزة الـ Virtual Switch، ويجب تفعيله عند إنشاء الـ Switch. | [3.1.k](03-virtual-machines.md#topic-3.1.k) |
| SRV record | — | سجل خدمة يحدد اسم الـ Host والـ Port لخدمة مثل LDAP وKerberos؛ عليه يعتمد DC Locator. | [4.1.a](04-networking.md#topic-4.1.a) |
| SSH Direct (hvc) | — | اتصال SSH بضيف Linux من الـ Host عبر Hyper-V socket بالأمر hvc ssh، دون حاجة إلى شبكة بين الطرفين. | [3.1.b](03-virtual-machines.md#topic-3.1.b) |
| SSH for Arc-enabled servers | — | اتصال SSH بجهاز Arc عبر Azure (az ssh arc مع امتداد ssh في Azure CLI) دون عنوان عام أو Port وارد مفتوح، بحساب محلي على الجهاز أو بحساب Microsoft Entra (لأجهزة Linux فقط). | [2.1.c](02-hybrid-workloads.md#topic-2.1.c) |
| Staged RODC installation | — | نشر RODC على مرحلتين: إنشاء حساب الـ RODC مسبقاً من حساب Domain Admin، ثم إكمال الترقية في الفرع بحساب مفوَّض. | [1.1.c](01-ad-ds.md#topic-1.1.c) |
| Staging folder | — | مجلد مؤقت تُجهز فيه الملفات قبل نسخها؛ يُنصح بأن تساوي حصته حجم أكبر 32 ملفاً على الأقل (الافتراضي 4 GB). | [5.2.c](05-storage-and-files.md#topic-5.2.c) |
| Standard checkpoint | — | نقطة استعادة تحفظ الذاكرة وحالة الأجهزة كما هي، فلا تضمن اتساق التطبيقات وقد تضر بـ Domain Controller أو قاعدة بيانات. | [3.1.h](03-virtual-machines.md#topic-3.1.h) |
| Startup memory | — | الذاكرة التي يحصل عليها الجهاز عند الإقلاع؛ يجب أن تكفي لإقلاع النظام والخدمات. | [3.1.d](03-virtual-machines.md#topic-3.1.d) |
| Storage account key | — | مفتاح كامل الصلاحية لحساب التخزين يتجاوز RBAC وACLs؛ يُستخدم لمهام الإدارة فقط ويُحمى ويُدوَّر. | [5.1.b](05-storage-and-files.md#topic-5.1.b) |
| Storage File Data SMB Share Contributor | — | دور RBAC على مستوى المشاركة يمنح القراءة والكتابة والحذف عبر SMB؛ ومعه Reader للقراءة وElevated Contributor لتعديل ACLs. | [5.1.b](05-storage-and-files.md#topic-5.1.b) |
| Storage Migration Service | SMS | ميزة Windows Server تجرد Servers الملفات القديمة وتنقل البيانات والأذونات وتنفذ التحويل (Cutover) بهوية الـ Server القديم. | [5.1.f](05-storage-and-files.md#topic-5.1.f) |
| Storage pool | — | مجموعة الأقراص الفعلية التي تُنشأ منها الأقراص الافتراضية. | [5.3.b](05-storage-and-files.md#topic-5.3.b) |
| Storage QoS | — | ضبط مركزي لأداء أقراص الأجهزة الافتراضية على CSV أو Scale-Out File Server بحدود IOPS دنيا وقصوى. | [5.3.g](05-storage-and-files.md#topic-5.3.g) |
| Storage Replica | SR | نسخ وحدات التخزين على مستوى الكتل بين Servers أو Clusters، متزامناً أو غير متزامن، مع وحدة Log لكل طرف. | [5.3.d](05-storage-and-files.md#topic-5.3.d) |
| Storage Spaces | — | افتراضية التخزين في Windows Server: تجميع أقراص فعلية في Pool وإنشاء أقراص افتراضية بمرونة Simple أو Mirror أو Parity. | [5.3.b](05-storage-and-files.md#topic-5.3.b) |
| Storage Spaces Direct | S2D | تخزين معرّف بالبرمجيات يجمع الأقراص المحلية لـ Nodes الـ Cluster (2–16 Node) في Pool واحد مع Cache ومرونة على مستوى الـ Nodes. | [5.3.c](05-storage-and-files.md#topic-5.3.c) |
| Storage Sync Service | — | مورد Azure الأعلى في Azure File Sync، تُسجل فيه الـ Servers وتُنشأ تحته Sync groups. | [5.1.c](05-storage-and-files.md#topic-5.1.c) |
| Stretch cluster | — | Failover Cluster واحد ممتد بين موقعين، تتزامن وحداته بـ Storage Replica. | [5.3.d](05-storage-and-files.md#topic-5.3.d) |
| Strict replication consistency | — | إعداد يمنع DC من قبول كائنات متبقية من شريك قديم؛ مفعّل افتراضياً في الـ Forests الحديثة. | [1.2.c](01-ad-ds.md#topic-1.2.c) |
| Stub zone | — | منطقة لا تحمل إلا سجلات SOA وNS وA لخوادم منطقة أخرى، فتعرف الخوادم الموثوقة لها وتتحدث تلقائياً. | [4.1.b](04-networking.md#topic-4.1.b) |
| Subnet object | — | كائن يربط مدى عناوين IP بموقع AD DS؛ الـ Client الذي لا يقع عنوانه في أي Subnet معرّف لا يعرف موقعه. | [1.2.b](01-ad-ds.md#topic-1.2.b) |
| Superscope | — | تجميع إداري لعدة نطاقات تخدم الوسط الفعلي نفسه (Multinet). | [4.2.c](04-networking.md#topic-4.2.c) |
| Supplemental policy | — | سياسة App Control تضيف قواعد سماح إلى سياسة أساس (Base) في صيغة السياسات المتعددة. | [6.1.b](06-security.md#topic-6.1.b) |
| Suspend BitLocker | — | تعليق الحماية مؤقتاً (يُكتب المفتاح بلا حماية) قبل تحديث الـ Firmware أو تغييرات الإقلاع، ثم الاستئناف. | [5.3.j](05-storage-and-files.md#topic-5.3.j) |
| Switch Embedded Teaming | SET | تجميع بطاقات الشبكة داخل Hyper-V Virtual Switch نفسه، بنمط Switch Independent فقط، وبطاقات متماثلة، ويدعم RDMA. | [3.1.l](03-virtual-machines.md#topic-3.1.l) |
| Switch Independent | — | نمط تجميع لا يحتاج إعداداً على الـ Switch الفعلي، والوحيد الذي يدعمه SET. | [3.1.l](03-virtual-machines.md#topic-3.1.l) |
| Sync group | — | طوبولوجيا التزامن لمجموعة ملفات: Cloud endpoint واحد وServer endpoints متعددة. | [5.1.c](05-storage-and-files.md#topic-5.1.c) |
| Synchronous replication | — | لا يُؤكد الكتابة للتطبيق إلا بعد كتابتها في Log الطرفين؛ لا فقد بيانات، ويحتاج زمن رحلة منخفضاً. | [5.3.d](05-storage-and-files.md#topic-5.3.d) |
| Synthetic network adapter | — | محول الشبكة الافتراضي العادي في Hyper-V الذي يعمل عبر VMBus بأداء عالٍ، مقابل Legacy adapter المحاكي. | [3.1.k](03-virtual-machines.md#topic-3.1.k) |
| System File Checker | SFC | أداة sfc /scannow لفحص ملفات النظام المحمية وإصلاحها من مخزن المكونات. | [7.2.c](07-monitoring-troubleshooting.md#topic-7.2.c) |
| System Insights | — | ميزة تحليل تنبئي محلي في Windows Server تتوقع استهلاك المعالج والشبكة والتخزين ووحدات التخزين، مع إجراءات تلقائية. | [7.1.d](07-monitoring-troubleshooting.md#topic-7.1.d) |
| System State backup | — | نسخة احتياطية لحالة النظام (قاعدة AD DS وSYSVOL والسجل وملفات الإقلاع) بأداة wbadmin أو Windows Server Backup. | [7.3.b](07-monitoring-troubleshooting.md#topic-7.3.b) |
| SYSVOL | — | مجلد مشترك على كل Domain Controller يحمل قوالب GPO والسكربتات، ويُنسخ بين الـ DCs بـ DFS Replication. | [1.1.a](01-ad-ds.md#topic-1.1.a) |

<a id="gl-t"></a>

### T

| المصطلح (English) | الاختصار | المعنى بالعربية | انظر القسم |
|---|---|---|---|
| Temporary disk | — | قرص محلي مؤقت على الـ Host الفعلي في Azure (غالباً D:) تضيع بياناته عند إعادة التخصيص؛ لا يُخزن عليه شيء دائم. | [3.2.a](03-virtual-machines.md#topic-3.2.a) |
| Test failover | — | تشغيل نسخة اختبار من الجهاز على الـ Replica على شبكة معزولة دون إيقاف النسخ. | [3.1.n](03-virtual-machines.md#topic-3.1.n) |
| Test-ComputerSecureChannel | — | Cmdlet يفحص القناة الآمنة ويصلحها بالمعامل -Repair دون إعادة الانضمام إلى الـ Domain. | [7.3.g](07-monitoring-troubleshooting.md#topic-7.3.g) |
| Test-NetConnection | — | Cmdlet لاختبار الوصول (Ping وTCP Port وتتبع المسار) بديلاً عن telnet وping. | [7.2.a](07-monitoring-troubleshooting.md#topic-7.2.a) |
| Thin provisioning | — | حجز المساحة عند الكتابة الفعلية لا عند إنشاء القرص الافتراضي؛ يقابله Fixed. | [5.3.b](05-storage-and-files.md#topic-5.3.b) |
| Ticket-granting ticket | TGT | التذكرة الأولى بعد تسجيل الدخول، يُطلب بها تذاكر الخدمات، مدتها الافتراضية 10 ساعات. | [6.2.i](06-security.md#topic-6.2.i) |
| Tiered administration model | — | فصل الحسابات الإدارية إلى طبقات (Tier 0 للهوية، Tier 1 للخوادم، Tier 2 للأجهزة) ومنع تسجيل دخول الطبقة الأعلى على أجهزة الأدنى. | [6.2.e](06-security.md#topic-6.2.e) |
| Time Synchronization service | — | خدمة تكامل تزامن ساعة الضيف مع الـ Host؛ في الـ Domain Controllers الافتراضية يُعطَّل مزود VMICTimeProvider لتعتمد هرم الـ Domain. | [3.1.e](03-virtual-machines.md#topic-3.1.e) |
| Tombstone lifetime | TSL | مدة بقاء أثر الكائن المحذوف قبل إزالته نهائياً؛ القيمة الافتراضية في الـ Forests الحديثة 180 يوماً. | [7.3.a](07-monitoring-troubleshooting.md#topic-7.3.a) |
| Transitive trust | — | ثقة تمتد إلى ما بعد الطرفين: إذا وثق A بـ B وB بـ C فـ A يثق بـ C؛ ثقة Parent-child وTree-root متعدية تلقائياً. | [1.2.a](01-ad-ds.md#topic-1.2.a) |
| Trust | — | علاقة تسمح لمستخدمي Domain أو Forest بالوصول إلى موارد Domain أو Forest آخر؛ لها اتجاه (Direction) وقابلية تعدٍّ (Transitivity). | [1.2.a](01-ad-ds.md#topic-1.2.a) |
| Trust anchor | — | مفتاح عام موثوق مسبقاً (DNSKEY أو DS) يبدأ منه المحلّل سلسلة التحقق. | [4.1.f](04-networking.md#topic-4.1.f) |
| Trusted Platform Module | TPM | شريحة أمان تحفظ مفاتيح BitLocker وتفك قفلها فقط إذا لم تتغير قياسات الإقلاع؛ في Hyper-V يُستخدم vTPM. | [5.3.j](05-storage-and-files.md#topic-5.3.j) |
| TrustedHosts | — | قائمة في WinRM للأجهزة التي يُسمح بالاتصال بها دون Kerberos (خارج الـ Domain)، وتُستخدم بحذر لأنها تُضعف التحقق من هوية الـ Server. | [2.1.b](02-hybrid-workloads.md#topic-2.1.b) |

<a id="gl-u"></a>

### U

| المصطلح (English) | الاختصار | المعنى بالعربية | انظر القسم |
|---|---|---|---|
| Ultra Disk | — | أعلى أنواع أقراص Azure أداء، بزمن استجابة منخفض جداً ومعاملات أداء قابلة للتعديل. | [3.2.a](03-virtual-machines.md#topic-3.2.a) |
| Universal group | — | مجموعة تضم أعضاء من أي Domain في الـ Forest، وتُحفظ عضويتها في الـ Global Catalog. | [1.3.b](01-ad-ds.md#topic-1.3.b) |
| Universal Group Membership Caching | UGMC | ميزة على مستوى الموقع تسمح لـ DC ليس Global Catalog بحفظ عضوية المجموعات العامة للمستخدمين حتى لا يحتاج GC عبر الـ WAN عند تسجيل الدخول. | [1.2.b](01-ad-ds.md#topic-1.2.b) |
| Update domain | UD | مجموعة أجهزة تُعاد تشغيلها معاً في صيانة المنصة؛ افتراضياً 5 وأقصاها 20. | [3.2.c](03-virtual-machines.md#topic-3.2.c) |
| Update Sequence Number | USN | عدّاد محلي يزداد مع كل تغيير على الـ DC؛ يستخدمه الشركاء لمعرفة ما لم يُنسخ بعد. | [1.2.c](01-ad-ds.md#topic-1.2.c) |
| Urgent replication | — | نسخ فوري لتغييرات حساسة مثل قفل الحساب وتغييرات سياسة كلمة المرور دون انتظار الفترة العادية. | [1.2.c](01-ad-ds.md#topic-1.2.c) |
| Used space only encryption | — | تشفير المساحة المستخدمة فقط لتسريع التفعيل على الأقراص الجديدة. | [5.3.j](05-storage-and-files.md#topic-5.3.j) |
| User Principal Name | UPN | اسم تسجيل الدخول بصيغة البريد (user@suffix)؛ يمكن إضافة لاحقات بديلة على مستوى الـ Forest. | [1.3.b](01-ad-ds.md#topic-1.3.b) |
| User Rights Assignment | — | منح حقوق النظام (تسجيل الدخول محلياً أو عبر RDP، وBackup، وDebug…) لحسابات ومجموعات عبر GPO. | [6.1.e](06-security.md#topic-6.1.e) |
| USN rollback | — | حالة خطيرة تنشأ من استعادة DC بنسخة قديمة بطريقة غير مدعومة، فيتوقف الشركاء عن قبول تغييراته. | [1.2.c](01-ad-ds.md#topic-1.2.c) |

<a id="gl-v"></a>

### V

| المصطلح (English) | الاختصار | المعنى بالعربية | انظر القسم |
|---|---|---|---|
| vEthernet adapter | — | محول شبكة افتراضي في نظام الـ Host (Management OS) متصل بالـ Virtual Switch. | [3.1.m](03-virtual-machines.md#topic-3.1.m) |
| VHD Set | .vhds | صيغة القرص المشترك بين أجهزة الـ Cluster الضيف (Guest cluster) التي تحل محل Shared VHDX وتدعم النسخ الاحتياطي وتغيير الحجم. | [3.1.j](03-virtual-machines.md#topic-3.1.j) |
| VHDX | — | صيغة القرص الافتراضي الحديثة في Hyper-V: حتى 64 TB، ومقاومة للتلف عند انقطاع الكهرباء، وتدعم تغيير الحجم أثناء التشغيل على متحكم SCSI. | [3.1.j](03-virtual-machines.md#topic-3.1.j) |
| Virtual account | — | حساب محلي مُدار تلقائياً باسم NT SERVICE\<الخدمة>، يصل إلى الشبكة بهوية حساب الحاسوب؛ ويستخدمه JEA أيضاً. | [1.3.c](01-ad-ds.md#topic-1.3.c) |
| Virtual Machine Queue | VMQ | ميزة في بطاقة الشبكة توزع معالجة الحركة الواردة للأجهزة الافتراضية على عدة معالجات. | [3.1.k](03-virtual-machines.md#topic-3.1.k) |
| Virtual Machine Scale Set | VMSS | مجموعة أجهزة متماثلة أو مرنة (Flexible أو Uniform orchestration) تتوسع وتتقلص يدوياً أو تلقائياً. | [3.2.b](03-virtual-machines.md#topic-3.2.b) |
| Virtual network | VNet | شبكة خاصة معزولة في Azure بمدى عناوين وSubnets، ولها إعداد DNS على مستوى الشبكة. | [3.2.e](03-virtual-machines.md#topic-3.2.e) |
| Virtual Switch extension | — | إضافات Hyper-V Virtual Switch من نوع Capture أو Filtering أو Forwarding لمراقبة الحركة أو تصفيتها. | [3.1.m](03-virtual-machines.md#topic-3.1.m) |
| Virtualization-based security | VBS | بيئة ذاكرة معزولة يُنشئها الـ Hypervisor لتشغيل مكونات أمان مثل Credential Guard وHVCI. | [6.1.c](06-security.md#topic-6.1.c) |
| Virtualized DC cloning | — | استنساخ Domain Controller افتراضي من نسخة معدّة بملف DCCloneConfig.xml، ويعتمد على VM-GenerationID لتجنب تكرار الهوية. | [1.1.a](01-ad-ds.md#topic-1.1.a) |
| VM extension | — | حزمة برمجية صغيرة يثبتها وكيل Azure أو Arc على الجهاز لتقديم خدمة (مراقبة، أمان، سكربت مخصص) دون دخول يدوي. | [2.2.c](02-hybrid-workloads.md#topic-2.2.c) |
| VM Insights | — | حل في Azure Monitor يعرض أداء الأجهزة (Performance) وخريطة اتصالاتها (Map) اعتماداً على AMA وDCR خاصة به. | [7.1.h](07-monitoring-troubleshooting.md#topic-7.1.h) |
| VM resiliency | — | سلوك الـ Cluster مع الانقطاعات القصيرة: يُبقي الأجهزة في حالة Isolated لفترة (ResiliencyDefaultPeriod) قبل نقلها، ويعزل الـ Node المتقلب (Quarantine). | [3.1.i](03-virtual-machines.md#topic-3.1.i) |
| VM size | — | فئة الحوسبة في Azure (عائلة وعدد vCPU وذاكرة وحدود قرص وشبكة) مثل Standard_D4s_v5. | [3.2.b](03-virtual-machines.md#topic-3.2.b) |
| VM-GenerationID | — | معرّف يكشفه الـ Hypervisor للضيف ويتغير عند استعادة نقطة أو استنساخ؛ يستخدمه AD DS لحماية نفسه من USN rollback. | [1.1.a](01-ad-ds.md#topic-1.1.a) |
| VMBus | — | قناة الاتصال الداخلية بين الـ Host والأجهزة الافتراضية في Hyper-V، تستخدمها الأجهزة التركيبية وخدمات التكامل. | [3.1.b](03-virtual-machines.md#topic-3.1.b) |
| VMConnect | — | أداة Virtual Machine Connection لعرض شاشة الجهاز الافتراضي ولوحة مفاتيحه من الـ Host. | [3.1.a](03-virtual-machines.md#topic-3.1.a) |

<a id="gl-w"></a>

### W

| المصطلح (English) | الاختصار | المعنى بالعربية | انظر القسم |
|---|---|---|---|
| WAC gateway | — | الـ Server الذي يشغّل خدمة Windows Admin Center ويتصل بالأجهزة المُدارة عبر WinRM وPowerShell نيابة عن المستخدم. | [2.1.a](02-hybrid-workloads.md#topic-2.1.a) |
| wbadmin | — | أداة سطر أوامر لـ Windows Server Backup لإنشاء النسخ واستعراض إصداراتها واستعادة System State. | [7.3.b](07-monitoring-troubleshooting.md#topic-7.3.b) |
| Webhook | — | عنوان HTTPS سري يبدأ Runbook عند استدعائه، ولا يظهر رابطه إلا مرة واحدة عند الإنشاء. | [2.2.e](02-hybrid-workloads.md#topic-2.2.e) |
| Windows Admin Center | WAC | أداة إدارة في المتصفح لـ Servers وClusters وHyper-V، تُثبت كـ Gateway محلية أو تُفعّل من بوابة Azure لأجهزة Arc وAzure. | [2.1.a](02-hybrid-workloads.md#topic-2.1.a) |
| Windows Admin Center Administrator Login | — | دور RBAC في Azure يسمح بفتح Windows Admin Center على جهاز Arc أو VM من بوابة Azure. | [2.1.a](02-hybrid-workloads.md#topic-2.1.a) |
| Windows Event Forwarding | WEF | جمع الأحداث من أجهزة متعددة إلى Collector عبر الاشتراكات (Subscriptions)، بمبادرة من الجامع أو المصدر. | [7.1.e](07-monitoring-troubleshooting.md#topic-7.1.e) |
| Windows Firewall profiles | — | ملفات Domain وPrivate وPublic، يُختار أحدها لكل Interface حسب تصنيف NLA، ولكل منها إعداداته وقواعده. | [6.1.i](06-security.md#topic-6.1.i) |
| Windows LAPS | — | حل Windows المدمج لإدارة كلمة مرور المسؤول المحلي وتدويرها ونسخها إلى AD DS أو Microsoft Entra ID، مع التشفير وسجل كلمات المرور. | [6.1.g](06-security.md#topic-6.1.g) |
| Windows Server Update Services | WSUS | دور لاعتماد التحديثات وتوزيعها داخلياً على الأجهزة المستهدفة بـ GPO. | [7.2.c](07-monitoring-troubleshooting.md#topic-7.2.c) |
| Windows Time service | W32Time | خدمة الوقت في Windows: الـ Clients يتزامنون مع الـ DCs بهرم الـ Domain (NT5DS)، وجذره محاكي PDC في Forest root الذي يتزامن مع مصدر خارجي. | [7.2.d](07-monitoring-troubleshooting.md#topic-7.2.d) |
| WinRM | — | خدمة Windows Remote Management التي تنفذ WS-Management؛ تستمع على 5985 (HTTP) و5986 (HTTPS). | [2.1.b](02-hybrid-workloads.md#topic-2.1.b) |
| WinThreshold | — | القيمة التي تمثل المستوى الوظيفي Windows Server 2016 في معاملات ForestMode وDomainMode لأوامر ترقية AD DS. | [1.1.a](01-ad-ds.md#topic-1.1.a) |
| WMI filtering | — | شرط استعلام WQL يُقيَّم على الحاسوب ليقرر تطبيق الـ GPO، مثل إصدار النظام أو نوع المنتج. | [1.4.a](01-ad-ds.md#topic-1.4.a) |

<a id="gl-z"></a>

### Z

| المصطلح (English) | الاختصار | المعنى بالعربية | انظر القسم |
|---|---|---|---|
| Zone delegation | — | تفويض نطاق فرعي إلى خوادم أخرى بسجلات NS وGlue في المنطقة الأب. | [4.1.b](04-networking.md#topic-4.1.b) |
| Zone scope | — | نسخة إضافية من سجلات المنطقة نفسها تُعاد لـ Clients معينين حسب السياسة. | [4.1.e](04-networking.md#topic-4.1.e) |
| Zone Signing Key | ZSK | مفتاح يوقّع سجلات المنطقة، ويُدوَّر أكثر من KSK. | [4.1.f](04-networking.md#topic-4.1.f) |
| Zone transfer | — | نسخ محتوى المنطقة إلى خوادم Secondary، كاملاً (AXFR) أو تزايدياً (IXFR)، ويُقيد بقائمة خوادم. | [4.1.b](04-networking.md#topic-4.1.b) |

---

### ملاحظات على استخدام المصطلحات في الامتحان

- **المخطط الرسمي هو المرجع:** إذا ورد مصطلح في نص الموضوع الرسمي (مثل «double-hop and Just Enough Administration» في 2.1.b أو «connection security rules» في 6.1.i) فتوقع أن يُسأل عنه مباشرة. ستجد في عنوان كل قسم من أقسام الكتاب النص الإنجليزي الرسمي للموضوع بين قوسين.
- **الأفعال في المخطط تحدد العمق:** «Configure» و«Implement» تعني أن تعرف الخطوات والأدوات والمعاملات وتختار بينها، و«Manage» تضيف المراقبة والتعديل بعد النشر، و«Troubleshoot» تعني أن تقرأ عرضاً أو رسالة خطأ أو مخرجات أداة وتحدد السبب والإصلاح.
- **احفظ أزواج المقارنة:** كثير من الأسئلة تقارن بين مصطلحين: Transfer وSeize في FSMO، وExternal trust وForest trust، وGlobal وDomain Local وUniversal، وgMSA وdMSA، وPRP Allowed وDenied، وProduction وStandard checkpoint، وSET وLBFO، وExternal وInternal وPrivate switch، وAvailability set وAvailability zone، وForwarder وConditional forwarder، وLoad balance وHot standby في DHCP failover، وNTFS وReFS، وSynchronous وAsynchronous في Storage Replica، وDedicated وAggregated في Storage QoS، وAuthoritative وNonauthoritative restore. ارجع إلى جداول المقارنة داخل الأقسام المرتبطة.
- **فرّق بين المحلي والسحابي:** المخطط يمزج أدوات Windows Server المحلية بخدمات Azure التي تؤدي وظيفة مشابهة: Performance Monitor وAzure Monitor، وWSUS وAzure Update Manager، وGroup Policy وAzure Policy Machine Configuration، وDFS Replication وAzure File Sync، وHyper-V Replica وخدمات التعافي السحابية. السؤال غالباً يحدد البيئة بكلمة واحدة (on-premises أو Azure Arc أو Azure VM)، فاقرأها بعناية.
- **لا تحفظ التعريف وحده:** اربط كل مصطلح بسؤالين: «أين يُستخدم؟» و«ماذا يحدث إذا أخطأت في إعداده؟». قسم «الأخطاء الشائعة» في كل موضوع يجيب عن السؤال الثاني.
