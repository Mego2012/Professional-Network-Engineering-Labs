## تمهيد — تطور Windows Server: من Windows NT Domains إلى الإدارة الهجينة عبر Azure Arc (The Evolution of Windows Server: From NT Domains to Hybrid Management with Azure Arc)

افتح مخطط امتحان AZ-802 وستجد فيه خليطاً قد يبدو غريباً لأول وهلة: الـ Domain Controllers وأدوار FSMO والـ Group Policy، وهي أفكار عمرها أكثر من ربع قرن، بجانب Azure Arc وAzure Update Manager وAzure Monitor وMicrosoft Entra Password Protection، وهي أفكار لم يكن لها وجود قبل عقد واحد. وفي الفصل نفسه تجد Hyper-V المحلي بجانب الـ VMs في Azure، وDFS بجانب Azure File Sync. قد يسأل الطالب: لماذا يجتمع القديم والجديد في امتحان واحد؟ الجواب أن بيئة Windows Server في المؤسسة اليوم **طبقات متراكمة**: كل جيل جاء ليعالج مشكلة عجز عنها الجيل الذي قبله، دون أن يلغيه. فـ Azure Arc لا يلغي Active Directory، بل يمد يد Azure إلى Server يقف في غرفة الـ Servers المحلية وما زال عضواً في الـ Domain نفسه. وAzure File Sync لا يلغي الـ File Server، بل يحوله إلى ذاكرة قريبة من المستخدم لمحتوى يعيش في السحابة.

هذا التمهيد ليس من أهداف الامتحان، ولن تُسأل فيه عن سنة صدور إصدار بعينه. غرضه أن يمنحك **الخريطة الذهنية**: لماذا ظهرت كل تقنية، وما المشكلة التي حلّتها، وما الذي بقي منها في مخطط AZ-802. سنسير بالترتيب الزمني تقريباً، ونذكر التواريخ والأسماء التي نحن متأكدون منها فقط، ونترك الغامض. وفي الختام نروي قصة الشهادة نفسها: من MCSE وMCSA إلى امتحاني AZ-800 وAZ-801 ثم إلى AZ-802، ونربط كل محطة بقسم من أقسام هذا الكتاب.

### المرحلة الأولى: الشبكات المحلية ومجالات Windows NT (أواخر الثمانينيات — 1999)

#### NetBIOS وLAN Manager: مشاركة الملفات قبل الدليل

في منتصف الثمانينيات كانت الحواسيب الشخصية في المكاتب تحتاج إلى شيء بسيط: أن يشارك جهاز ملفاته وطابعته مع أجهزة أخرى على الـ LAN نفسها. صممت شركة **Sytek** لحساب IBM عام **1983** API سمّتها **NetBIOS**، تمنح كل جهاز اسماً مسطحاً قصيراً (حتى 15 حرفاً يُضاف إليها حرف سادس عشر يحدد نوع الخدمة)، وتسمح للبرامج بالتخاطب بهذه الأسماء دون أن تعرف شيئاً عن العناوين. ثم طورت Microsoft بالتعاون مع شركة **3Com** نظام **LAN Manager** في أواخر الثمانينيات، وكان يعمل فوق نظام OS/2، وقدّم مفهوم الـ Server الذي يحمل قائمة المستخدمين وكلمات مرورهم ويشارك الموارد. ومن LAN Manager ورثنا لاحقاً ما يسمى **LM hash**، وهي طريقة ضعيفة لتخزين كلمات المرور تُعطَّل اليوم في كل بيئة محترمة، وستراها حين تقرأ عن تقوية المصادقة في القسم 6.2.i.

كانت المشكلة الكبرى في ذلك العالم هي **الأسماء المسطحة**. الاسم NetBIOS لا يحمل أي تسلسل هرمي، فلا يمكن أن يوجد جهازان بالاسم نفسه في الشبكة، وكانت أسماء الأجهزة تُكتشف بالـ Broadcast. والـ Broadcast لا يعبر الـ Router، فإذا امتدت الشركة إلى عدة Subnets انقطعت الأسماء بينها.

#### Windows NT ونموذج PDC وBDC

في **يوليو 1993** أصدرت Microsoft نظام **Windows NT 3.1**، وهو نظام جديد كلياً قاد تصميمه **ديفيد كتلر (Dave Cutler)** الذي جاء من شركة DEC بخبرته في نظام VMS. ومع NT جاء مفهوم **Domain Windows NT (NT domain)**: مجموعة من الأجهزة تشترك في قاعدة حسابات واحدة اسمها **SAM**. وقاعدة SAM تُكتب على Server واحد فقط هو **الـ Domain Controller الرئيسي (Primary Domain Controller — PDC)**، وتُنسخ منه نسخ للقراءة فقط إلى **Domain Controllers احتياطية (Backup Domain Controllers — BDC)** تخدم تسجيل الدخول في الفروع.

هذا النموذج بسيط لكنه محدود. أولاً: **نقطة كتابة واحدة**. إن تعطل الـ PDC لا يستطيع أحد تغيير كلمة مروره حتى يُرقّى BDC يدوياً. ثانياً: **قاعدة مسطحة** لا تعرف الـ OUs، فإما أن يكون المسؤول مديراً للـ Domain كله أو لا شيء، ولا يمكن تفويض إدارة قسم واحد لفريق محلي. ثالثاً: **علاقات الثقة** بين Domains NT كانت أحادية الاتجاه وغير متعدية (Non-transitive)، فالمؤسسة التي تملك عشرة Domains تحتاج إلى شبكة كثيفة من الثقات اليدوية. وقد بلغ هذا النموذج نضجه مع **Windows NT 4.0** عام **1996**، وبقي في كثير من المؤسسات حتى منتصف العقد التالي.

#### WINS: ترقيع مشكلة الأسماء

لحل مشكلة الـ Broadcast عبر الـ Subnets جاء **WINS (Windows Internet Name Service)**: Server مركزي تسجل فيه الأجهزة أسماءها NetBIOS وعناوينها، وتسأله بدل أن تصرخ في الـ Broadcast. كان WINS حلاً عملياً لكنه ترقيع لنموذج مسطح، وكان يحتاج إلى Replication خاصة به بين Servers WINS. وما زالت بعض البيئات القديمة تشغّله إلى اليوم من أجل تطبيقات قديمة تعتمد على NetBIOS، لكن الاتجاه الواضح هو إيقاف NetBIOS حيث أمكن والاعتماد على DNS وحده، وهو ما يتكرر في أقسام استكشاف أعطال الأسماء في الفصل السابع.

### المرحلة الثانية: Active Directory يغير قواعد اللعبة (Windows 2000 وWindows Server 2003)

#### دليل هرمي مبني على DNS

في **فبراير 2000** صدر **Windows 2000**، وجاء معه أهم تحول في تاريخ إدارة Windows: **Active Directory**. الفكرة الجوهرية أن الدليل لم يعد قاعدة حسابات مسطحة، بل **دليل هرمي** مبني على اسم DNS: الـ Domain اسمه مثل `corp.example.com`، والـ Domains تنتظم في **شجرة (Tree)**، والأشجار في **Forest** تشترك في Schema واحد وإعداد واحد وفهرس عام (**Global Catalog**). وصار الـ Client يجد الـ Domain Controller عبر **سجلات SRV في DNS** بدل الـ Broadcast وWINS. ولهذا يرتبط DNS بـ AD DS ارتباطاً عضوياً، ولهذا تجد في الكتاب القسم 4.1.a «دمج DNS مع AD DS»: من دون DNS سليم لا يعمل Active Directory.

وتغيّر نموذج الكتابة كلياً: صار كل Domain Controller **قابلاً للكتابة** في نموذج **النسخ المتعدد الرئيس (Multi-master replication)**، فلم تعد هناك نقطة كتابة واحدة. لكن بعض العمليات لا تحتمل كاتبين في الوقت نفسه، مثل تعديل الـ Schema أو توزيع كتل معرّفات RID، فخُصصت لها خمسة أدوار مفردة هي **أدوار FSMO** التي تدرسها في القسم 1.1.e. وظهرت **الـ OU** التي تسمح بتفويض إدارة جزء من الدليل لفريق معين (القسم 6.2.h)، وظهرت **المواقع (Sites)** و**الـ Site Links** التي تخبر الدليل بشكل الشبكة الفعلية حتى يضبط الـ Replication بين المدن (القسمان 1.2.b و1.2.c). وصارت الثقة داخل الـ Forest **متعدية وثنائية الاتجاه تلقائياً**.

#### Kerberos والـ Group Policy

جاء Windows 2000 أيضاً بـ **Kerberos v5** بروتوكولاً افتراضياً للمصادقة داخل الـ Domain، مع بقاء NTLM للتوافق. وKerberos هو ما تستكشف أعطاله في القسم 7.3.f، وهو ما يجعل الوقت المتزامن شرطاً لا ترفاً (القسم 7.2.d)، لأن التذاكر تحمل طوابع زمنية ولا تُقبل إن اختلفت الساعات أكثر من الحد المسموح.

وجاءت **الـ Group Policy**: بدل أن يضبط المسؤول إعدادات كل جهاز بيده، يكتب **Group Policy Object (GPO)** مرة واحدة ويربطها بـ Site أو Domain أو OU، فتطبَّق على كل الأجهزة والمستخدمين تحتها. هذه الفكرة ما زالت قلب إدارة Windows بعد أكثر من خمسة وعشرين عاماً، وتجدها في القسمين 1.4.a و6.1.e. أما **تفضيلات الـ Group Policy (Group Policy Preferences)** فجاءت لاحقاً مع Windows Server 2008، بعد أن استحوذت Microsoft على شركة DesktopStandard التي كانت تبيع منتجاً بهذه الوظيفة، وهي موضوع القسم 1.4.b.

#### Windows Server 2003 وR2: الثقة بين الـ Forests وDFS Replication

في **أبريل 2003** صدر **Windows Server 2003**، ومن أبرز ما قدمه لـ Active Directory **الثقة بين الـ Forests (Forest trust)** التي تتطلب مستوى الـ Forest الوظيفي 2003، فصار بإمكان مؤسستين مندمجتين ربط الـ Forest لدى كل منهما بالأخرى بثقة متعدية واحدة بدل ثقات بين كل الـ Domains (القسم 1.2.a). وظهرت **مستويات الأداء الوظيفي (Functional levels)** بصيغتها المعروفة، وهي فكرة ستراها في كل ترقية: ميزات الـ Domain أو الـ Forest الجديدة لا تعمل حتى يُرفع المستوى الوظيفي، ولا يُرفع المستوى إلا بعد أن يصبح كل Domain Controller من الإصدار المطلوب أو أحدث.

وفي أواخر **2005** صدر **Windows Server 2003 R2**، وأهم ما جاء به لهذا الكتاب **DFS Replication (DFSR)**: محرك Replication جديد يعتمد على ضغط الفروقات (Remote Differential Compression) فلا ينقل إلا الأجزاء المتغيرة من الملف. وكان SYSVOL حتى ذلك الحين يُنسخ بالمحرك القديم **FRS (File Replication Service)** المعروف ببطئه وأعطاله، ثم صار ممكناً من Windows Server 2008 نقل SYSVOL إلى DFSR. وما زال هذا التاريخ حياً في الامتحان: في القسم 7.3.c تتعلم استعادة SYSVOL المنسوخ بـ DFSR، وفي القسم 5.2.c تبني DFS Namespaces وReplication، وفي القسم 5.1.e تنقل DFS إلى Azure File Sync.

### المرحلة الثالثة: Server Core وHyper-V وPowerShell (Windows Server 2008 و2008 R2)

#### Server Core وRODC

في **فبراير 2008** صدر **Windows Server 2008**، وجاء بفكرة **Server Core**: تثبيت بلا سطح المكتب (Desktop Experience)، يُدار من الـ CLI أو عن بعد. الدافع أمني وعملي: كل مكوّن غير مثبت لا يحتاج إلى تحديثات ولا يفتح ثغرة. واليوم صار Server Core هو الخيار الافتراضي في معالج التثبيت، وهو ما يجعل الإدارة عن بعد بـ Windows Admin Center وPowerShell مهارة إلزامية (القسمان 2.1.a و2.1.b).

وجاء في الإصدار نفسه **الـ Domain Controller للقراءة فقط (Read-Only Domain Controller — RODC)** لحل مشكلة الفروع غير الآمنة: Domain Controller في فرع صغير بلا غرفة مؤمنة لا يحمل كلمات مرور كل المستخدمين، بل يخزن فقط ما تسمح به **الـ Password Replication Policy (PRP)**، فإن سُرق الجهاز اقتصر الضرر على تلك الحسابات. وتدرس ذلك في القسمين 1.1.c و1.1.d. وظهرت أيضاً **Policies كلمات المرور الدقيقة (Fine-grained password policies)** التي سمحت لأول مرة بأكثر من Policy كلمة مرور في الـ Domain الواحد (القسم 6.2.a)، وصار AD DS خدمة يمكن إيقافها وإعادة تشغيلها دون إعادة إقلاع الجهاز.

#### Hyper-V

ومع Windows Server 2008 دخلت Microsoft عالم الافتراضية بجدية عبر **Hyper-V**، وهو Hypervisor من النوع الأول يعمل مباشرة فوق الـ Hardware، ويصبح نظام Windows نفسه «القسم الأب (Parent partition)» الذي يدير الـ VMs. صدرت النسخة النهائية من Hyper-V في **يونيو 2008** بعد أشهر من صدور النظام. ومنذ ذلك الحين لم يتوقف تطوره: الترحيل الحي (Live Migration) في 2008 R2، وHyper-V Replica في 2012، والافتراضية المتداخلة (Nested virtualization) وPowerShell Direct وتعيين الأجهزة المنفصلة (Discrete Device Assignment) في 2016، وتقسيم الـ GPU في 2025. كل هذه المحطات أقسام في الفصل الثالث. وكانت Microsoft توزع أيضاً منتجاً مجانياً باسم Hyper-V Server، وكان آخر إصدار منه هو Hyper-V Server 2019.

#### PowerShell: من Monad إلى أداة الإدارة الأولى

في عام **2002** كتب **جيفري سنوفر (Jeffrey Snover)** وثيقة داخلية في Microsoft عُرفت باسم «Monad Manifesto»، يقترح فيها Shell جديداً يمرر **كائنات (Objects)** بين الأوامر لا نصوصاً. صدر **Windows PowerShell 1.0** في **نوفمبر 2006**، ثم جاء **PowerShell 2.0** مع Windows Server 2008 R2 وWindows 7 بميزة غيّرت الإدارة: **الإدارة عن بعد (PowerShell remoting)** فوق WinRM. ثم أضاف الإصدار 4.0 تقنية **Desired State Configuration (DSC)**، وجاء الإصدار 5.0 ثم **5.1**، وهو آخر إصدار من «Windows PowerShell» المبني على .NET Framework ويُشحن مع Windows Server 2016 وما بعده. وفي **نوفمبر 2026** أدرجت Microsoft إصدار Windows PowerShell 5.1 في قائمة الميزات المهملة (Deprecated)، مع بقائه متاحاً ومدعوماً، ونصحت باختبار الـ Scripts على PowerShell 7 تمهيداً للانتقال.

وفي **أغسطس 2016** فتحت Microsoft مصدر PowerShell، ثم صدر **PowerShell Core 6.0** في **يناير 2018** متعدد المنصات، ثم **PowerShell 7** في **مارس 2020**. ولهذا تجد في هذا الكتاب أوامر تعمل على Windows PowerShell 5.1 وأخرى على PowerShell 7، وتجد Just Enough Administration (JEA) ومشكلة الـ Double-hop في القسم 2.1.b، وكلها مبنية على البنية التي وضعها PowerShell remoting.

#### Windows Server 2008 R2: سلة المحذوفات وإدارة AD بـ PowerShell

في **أكتوبر 2009** صدر **Windows Server 2008 R2**، وهو أول إصدار Server يعمل على معمارية 64 بت فقط. وقدّم لـ Active Directory ميزتين يعيش معهما كل مسؤول اليوم: **سلة محذوفات Active Directory (AD Recycle Bin)** التي تسمح باستعادة كائن محذوف بكل خصائصه دون إقلاع الـ Domain Controller في وضع استعادة خدمات الدليل (القسم 7.3.a في مقابل القسم 7.3.b)، و**وحدة ActiveDirectory لـ PowerShell** ومركز إدارة Active Directory (Active Directory Administrative Center). وظهرت أيضاً **حسابات الخدمات المُدارة (Managed Service Accounts)** في صيغتها الأولى. وجاءت في هذا الإصدار تقنيتان للفروع والوصول البعيد هما **BranchCache** و**DirectAccess**، وستجدهما في الجزء L1 لأنهما خرجتا من المنهج الحالي.

### المرحلة الرابعة: Windows Server 2012 و2012 R2 — نظام تشغيل للسحابة

#### التخزين المعرّف بالبرمجيات وSMB 3.0

صدر **Windows Server 2012** في **سبتمبر 2012**، وقدمته Microsoft بوصفه «نظام تشغيل للسحابة (Cloud OS)». وفي التخزين تحديداً كان نقلة كبيرة: **Storage Spaces** التي تجمع أقراصاً عادية في مجمع (Pool) وتبني منه أقراصاً افتراضية بالمرآة أو التكافؤ دون بطاقة RAID (القسم 5.3.b)، ونظام الملفات **ReFS** المصمم للسلامة والأحجام الكبيرة (القسم 5.3.h)، و**إزالة البيانات المكررة (Data Deduplication)** (القسم 5.3.e)، و**SMB 3.0** الذي جعل مشاركة الملفات صالحة لحمل ملفات الـ VMs وقواعد البيانات بفضل ميزات مثل SMB Multichannel وSMB Direct فوق RDMA (القسم 5.3.f) والتشفير.

#### Hyper-V Replica وNIC Teaming وDHCP Failover وIPAM

وفي الافتراضية جاء **Hyper-V Replica** الذي ينسخ الـ VM بشكل غير متزامن إلى Host آخر لأغراض التعافي من الكوارث (القسم 3.1.n)، و**Hyper-V Extensible Switch**، و**NIC Teaming** المدمج في النظام لأول مرة (القسم 3.1.l). وفي الشبكات جاء **DHCP Failover** الذي أنهى عصر تقسيم النطاق بنسبة 80/20 بين اثنين من الـ Servers (القسم 4.2.e)، وجاء **IPAM** لإدارة العناوين مركزياً، وهو اليوم في الجزء L1. وجاء في الهوية **حسابات الخدمات المُدارة للمجموعات (gMSA)** التي تتشارك كلمة مرورها عدة Servers (القسم 1.3.c)، و**الاستنساخ الآمن للـ Domain Controller الافتراضي** المعتمد على معرّف VM-GenerationID، وهو ما يجعل تشغيل Domain Controllers في Azure آمناً من مشكلة استعادة الـ Snapshots (القسم 1.1.b).

#### Windows Server 2012 R2: Protected Users وDSC وWork Folders

في **أكتوبر 2013** صدر **Windows Server 2012 R2**، وأضاف مجموعة **المستخدمين المحميين (Protected Users)** وPolicies المصادقة وصوامعها (Authentication policies and silos) لحماية الحسابات المميزة من سرقة بيانات الاعتماد (القسم 6.2.c)، وجيل الـ VMs الثاني (Generation 2) المبني على UEFI، وتقنية **Work Folders** لمزامنة ملفات المستخدمين، وخدمة **Web Application Proxy** لنشر التطبيقات الداخلية. وكانت تقنية **حماية الوصول إلى الشبكة (Network Access Protection — NAP)** التي ظهرت في 2008 قد أُعلن إهمالها في هذا الإصدار، ثم أزيلت في Windows Server 2016؛ مثال واضح على أن ليس كل ما يدخل المنهج يبقى فيه.

### المرحلة الخامسة: Nano Server والحاويات والأمان المبني على الافتراضية (Windows Server 2016 و2019)

#### Nano Server: تجربة جريئة

صدر **Windows Server 2016** في **أكتوبر 2016**، وحمل أجرأ تجربة في تاريخ المنتج: **Nano Server**، نسخة صغيرة جداً بلا GUI محلية ولا تسجيل دخول محلي، تُبنى صورتها مسبقاً وتُدار عن بعد فقط. كانت الفكرة أن يكون Host مثالياً لـ Hyper-V والتطبيقات السحابية. لكن التجربة العملية أثبتت أن المؤسسات تحتاج إلى توافق أوسع، فأعلنت Microsoft مع إصدار 1709 من القناة نصف السنوية في أواخر 2017 أن Nano Server لم يعد مدعوماً كنظام Host، وصار يُستخدم **صورةً أساسية للـ Containers (Container base image)** فقط. ولهذا ترى Nano Server في الجزء L1 وليس في المخطط.

#### الحاويات والـ VMs المحمية

وجاءت مع 2016 **الـ Windows containers** بنمطي العزل: عزل العمليات (Process isolation) وعزل Hyper-V، في شراكة مع Docker، ثم جاء دعم Kubernetes لعُقد Windows لاحقاً. وجاءت **الـ VMs المحمية (Shielded VMs)** مع **الـ Host Guardian Service (HGS)** التي تحمي الـ VM حتى من مسؤول الـ Hyper-V نفسه. كلاهما كان في امتحان AZ-800 وخرج من AZ-802، وتجدهما في الجزء L1.

#### Storage Spaces Direct وStorage Replica وCredential Guard

وفي التخزين جاء **Storage Spaces Direct (S2D)** الذي يبني تخزيناً مشتركاً من الأقراص المحلية لعدة Servers في Cluster (القسم 5.3.c)، و**Storage Replica** لنسخ الأحجام نسخاً على مستوى الـ Block (Block-level) بين Servers أو Clusters (القسم 5.3.d)، وPolicies **Storage QoS** المركزية (القسم 5.3.g). وفي الأمان جاء **Credential Guard** الذي يعزل أسرار المصادقة في بيئة محمية بالافتراضية (Virtualization-based security) فلا تستطيع أداة مثل Mimikatz قراءتها من ذاكرة LSASS (القسم 6.1.c)، وجاءت الافتراضية المتداخلة (القسم 3.1.c) وPowerShell Direct (القسم 3.1.b)، وصار JEA جزءاً مدمجاً. وفي DNS ظهرت **الـ DNS Policies** للاستجابة بحسب موقع السائل أو الوقت (القسم 4.1.e). وكان المستوى الوظيفي «Windows Server 2016» هو أعلى مستوى للـ Domain والـ Forest حتى جاء Windows Server 2025.

#### Windows Admin Center وWindows Server 2019

في **سبتمبر 2017** كشفت Microsoft عن مشروع باسم **Project Honolulu**، وهو أداة إدارة عبر المتصفح تحل محل كثير من أدوات MMC وServer Manager، ثم صدرت نسخته العامة باسم **Windows Admin Center** في **أبريل 2018** (القسم 2.1.a). ومع الوقت صار Windows Admin Center أيضاً نقطة الربط بخدمات Azure، ثم صار متاحاً داخل Azure portal لإدارة الـ VMs والأجهزة المتصلة بـ Azure Arc.

وفي **أكتوبر 2018** صدر **Windows Server 2019**، وجاء بميزة **System Insights** للتحليل التنبئي لاستهلاك الموارد (القسم 7.1.d)، و**خدمة ترحيل التخزين (Storage Migration Service)**، و**OpenSSH Server** ميزةً اختيارية (Feature on Demand) مدعومة في إصدار طويل الدعم لأول مرة، بعد أن ظهر تجريبياً في إصدارات القناة نصف السنوية (القسم 2.1.c)، ودعم عُقد Kubernetes. وهكذا صار Windows Server يُدار بـ SSH كما تُدار أنظمة Linux.

### المرحلة السادسة: الهجين صار الأصل (Azure وEntra ID وAzure Arc وWindows Server 2022 و2025)

#### Azure، ثم Azure AD الذي صار Microsoft Entra ID

أُعلن عن **Windows Azure** في مؤتمر المطورين **PDC** في **أكتوبر 2008**، وصار متاحاً تجارياً في **فبراير 2010**، ثم تغير اسمه إلى **Microsoft Azure** في **مارس 2014**. ومع انتقال البريد والمستندات إلى Office 365 احتاجت المؤسسات إلى هوية في السحابة، فجاءت خدمة **Azure Active Directory (Azure AD)**. ورغم تشابه الاسم فإن Azure AD ليس Domain Controller في السحابة: لا يعرف الـ OU ولا الـ Group Policy ولا Kerberos بشكله التقليدي، بل هو خدمة هوية تعتمد بروتوكولات الويب مثل OAuth 2.0 وOpenID Connect وSAML. ولربط العالمين ظهرت أدوات المزامنة التي تطورت حتى صارت **Azure AD Connect** ثم المزامنة السحابية (Cloud Sync).

وفي **يوليو 2023** أعادت Microsoft تسمية Azure AD إلى **Microsoft Entra ID**، وصار Azure AD Connect اسمه **Microsoft Entra Connect**، وAzure AD Domain Services اسمها **Microsoft Entra Domain Services**. ولهذا ترى في المخطط عبارة «Microsoft Entra Password Protection for AD DS» في القسم 6.2.b: أداة سحابية تمنع كلمات المرور الضعيفة في Active Directory المحلي. أما مزامنة الهوية نفسها فكانت محوراً كاملاً في AZ-800 وخرجت من AZ-802، فتجدها في الجزء L1.

#### Azure Arc: Azure يمتد إلى الـ Server المحلي

كانت أدوات Azure في البداية تخدم الـ VMs داخل Azure فقط. لكن معظم الـ Servers في العالم ما زالت محلية أو في سحب أخرى. فأعلنت Microsoft عن **Azure Arc** في مؤتمر **Ignite** في **نوفمبر 2019**: يُثبَّت **Azure Connected Machine agent** على الـ Server المحلي فيصبح له تمثيل (Resource) في Azure، في Subscription وResource Group، فتطبق عليه Azure Policy وMachine Configuration، وتُنشر عليه الإضافات (Extensions) مثل Azure Monitor Agent وDefender for Servers، وتُدار تحديثاته من Azure Update Manager، وتُشغَّل عليه Runbooks الأتمتة. هذا هو قلب الفصل الثاني كله (2.2.a حتى 2.2.e)، وجزء كبير من المراقبة في الفصل السابع (7.1.f و7.1.h و7.2.f).

وفي الاتجاه نفسه أعلنت Microsoft في **سبتمبر 2024** إهمال **WSUS (Windows Server Update Services)**: يبقى مدعوماً ويعمل، لكن لن تُضاف إليه ميزات جديدة، والاتجاه نحو أدوات السحابة مثل Azure Update Manager. ولهذا يجمع المخطط بين استكشاف أعطال Windows Update في القسم 7.2.c وإدارة التحديثات من Azure في القسم 2.2.d.

#### Windows Server 2022: Secured-core وSMB over QUIC

صدر **Windows Server 2022** في **2021**، ومن أبرز ما جاء به مفهوم **Secured-core server** المعتمد على TPM 2.0 وحماية الإقلاع وأمان الذاكرة بالافتراضية، وتفعيل **TLS 1.3** افتراضياً، وتشفير SMB بخوارزمية AES-256، و**SMB over QUIC** الذي يسمح بالوصول إلى مشاركات الملفات عبر الإنترنت دون VPN، وكان في 2022 حكراً على إصدار **Azure Edition** (القسم 5.2.d). وقدّم Azure Edition أيضاً **التحديث الساخن (Hotpatch)** الذي يطبق كثيراً من التحديثات الأمنية دون إعادة تشغيل.

#### Windows Server 2025

في **نوفمبر 2024** صدر **Windows Server 2025**، وهو الخط الأساسي التقني لهذا الكتاب. من أهم ما جاء به لموضوعات الامتحان: **مستوى وظيفي جديد للـ Domain والـ Forest** هو الأول منذ 2016، مع دعم اختياري لصفحات قاعدة بيانات بحجم 32 كيلوبايت (القسم 1.1.a)، و**حسابات الخدمات المُدارة المفوَّضة (dMSA)** (القسم 1.3.c)، وإتاحة **SMB over QUIC** في كل الإصدارات لا في Azure Edition وحدها، و**تقسيم الـ GPU (GPU partitioning)** لـ Hyper-V (القسم 3.1.g)، و**Hotpatch** للـ Servers المحلية عبر Azure Arc بـ Subscription مدفوعة، وإدارة خط الأمان الأساسي عبر **OSConfig** (القسم 6.1.f). وقبل ذلك بعام ونصف، في **أبريل 2023**، صار **Windows LAPS** مدمجاً في النظام عبر التحديثات بعد أن كان LAPS القديم أداة تُنزَّل منفصلة (القسم 6.1.g).

### قصة الشهادة: من MCSE إلى AZ-802

#### MCSE وMCSA: الشهادة المرتبطة بالإصدار

في عصر Windows NT كانت شهادة **MCSE (Microsoft Certified Systems Engineer)** من أشهر الشهادات في عالم تقنية المعلومات، وكانت تتطلب سلسلة طويلة من الامتحانات. ثم ظهرت مع Windows 2000 شهادة أخف هي **MCSA (Microsoft Certified Systems Administrator)** للمسؤولين الذين يديرون الأنظمة يومياً. ومع Windows Server 2008 جربت Microsoft مسارات أخرى (MCTS وMCITP)، ثم عادت مع Windows Server 2012 إلى الاسمين بمعنى جديد: **MCSA** لمستوى المسؤول، و**MCSE** صار اختصاراً لـ **Microsoft Certified Solutions Expert**.

كانت هذه الشهادات **مرتبطة بإصدار النظام**: شهادة MCSA: Windows Server 2012 تتطلب ثلاثة امتحانات هي **70-410** و**70-411** و**70-412**، وشهادة MCSA: Windows Server 2016 تتطلب **70-740** (التثبيت والتخزين والحوسبة) و**70-741** (الشبكات) و**70-742** (الهوية). وكانت هذه الامتحانات تغطي كل ما يمكن أن يفعله المسؤول على Windows Server تقريباً: من Nano Server والـ Containers، إلى DirectAccess وNPS وIPAM، إلى AD CS وAD FS. وفي **31 يناير 2021** تقاعدت امتحانات MCSA وMCSE هذه ضمن تحول Microsoft إلى **الشهادات القائمة على الأدوار الوظيفية (Role-based certifications)**.

#### AZ-800 وAZ-801: المسؤول الهجين

لم يكن للمسؤول عن Windows Server شهادة دور مخصصة في البداية، حتى جاءت شهادة **Windows Server Hybrid Administrator Associate** بعد صدور Windows Server 2022، وتتطلب امتحانين: **AZ-800** (إدارة بنية Windows Server الهجينة الأساسية: AD DS والهوية الهجينة والـ VMs والـ Containers والشبكات والتخزين) و**AZ-801** (الخدمات المتقدمة: الأمان والتوافر العالي والتعافي من الكوارث والترحيل والمراقبة). وكلمة «Hybrid» في الاسم تعكس الفكرة التي شرحناها: الـ Server محلي، لكن أدوات إدارته وحمايته ومراقبته تأتي من Azure. وبحسب سجل هذا المستودع تقاعد الامتحانان في **30 سبتمبر 2026**.

#### AZ-802: امتحان واحد بنطاق أكثر تركيزاً

جاء **AZ-802** لشهادة **Windows Server Administrator Associate** امتحاناً واحداً يجمع جوهر الامتحانين في سبعة محاور: AD DS، وإدارة الـ Servers في البيئة الهجينة، والـ VMs، والشبكات، والتخزين، والأمان، والمراقبة واستكشاف الأعطال. وإذا قارنت مخططه بمخططي AZ-800 وAZ-801 وجدت ما **خرج**: الهوية الهجينة ومزامنتها (Entra Connect Sync وCloud Sync وEntra Domain Services)، والـ Containers وAKS، والـ Guarded fabric والـ Shielded VMs، وIPAM، وRemote Access وNPS وWeb Application Proxy وAzure Relay، وBranchCache، وكثير من موضوعات Failover Clustering والتعافي من الكوارث بـ Azure Site Recovery والترحيل. وما **بقي** هو ما يفعله مسؤول Windows Server كل يوم: الـ Domain Controllers والـ Group Policy وHyper-V وDNS وDHCP والملفات والتخزين والتقوية والمراقبة، مع امتداد Azure Arc وAzure Monitor إلى كل ذلك. وتذكّر دائماً أن المرجع النهائي هو دليل الدراسة الرسمي المنشور على Microsoft Learn، لا أي كتاب.

### كيف يرتبط هذا التاريخ بأقسام الكتاب

| المحطة التاريخية | المفهوم في AZ-802 | أين تدرسه في الكتاب |
|---|---|---|
| Active Directory والنسخ المتعدد الرئيس (Windows 2000) | الـ Domain Controllers وأدوار FSMO | [1.1.a](01-ad-ds.md#topic-1.1.a) و[1.1.e](01-ad-ds.md#topic-1.1.e) |
| RODC وPolicy نسخ كلمات المرور (2008) | نشر RODC وحماية حساباته | [1.1.c](01-ad-ds.md#topic-1.1.c) و[1.1.d](01-ad-ds.md#topic-1.1.d) |
| الثقة بين الـ Forests (2003) | الثقة بين الـ Domains والـ Forests | [1.2.a](01-ad-ds.md#topic-1.2.a) |
| المواقع والـ Site Links | المواقع والـ Replication | [1.2.b](01-ad-ds.md#topic-1.2.b) و[1.2.c](01-ad-ds.md#topic-1.2.c) |
| MSA (2008 R2) ثم gMSA (2012) ثم dMSA (2025) | اختيار حسابات الخدمات وإدارتها | [1.3.c](01-ad-ds.md#topic-1.3.c) |
| الـ Group Policy (2000) والتفضيلات (2008) | الـ Group Policy وتفضيلاتها | [1.4.a](01-ad-ds.md#topic-1.4.a) و[1.4.b](01-ad-ds.md#topic-1.4.b) |
| Windows Admin Center (2018) | الإدارة عبر المتصفح ومن Azure portal | [2.1.a](02-hybrid-workloads.md#topic-2.1.a) |
| PowerShell remoting وJEA ثم OpenSSH (2019) | الإدارة عن بعد بـ PowerShell وSSH | [2.1.b](02-hybrid-workloads.md#topic-2.1.b) و[2.1.c](02-hybrid-workloads.md#topic-2.1.c) |
| Azure Arc (2019) | الـ Servers المتصلة بـ Azure Arc وإضافاتها | [2.2.a](02-hybrid-workloads.md#topic-2.2.a) و[2.2.c](02-hybrid-workloads.md#topic-2.2.c) |
| إهمال WSUS (2024) وأدوات السحابة | Azure Update Manager | [2.2.d](02-hybrid-workloads.md#topic-2.2.d) |
| PowerShell Direct والافتراضية المتداخلة (2016) | إدارة الـ VMs وتداخل الافتراضية | [3.1.b](03-virtual-machines.md#topic-3.1.b) و[3.1.c](03-virtual-machines.md#topic-3.1.c) |
| تقسيم الـ GPU (2025) | GPU partitioning | [3.1.g](03-virtual-machines.md#topic-3.1.g) |
| Hyper-V Replica وNIC Teaming (2012) | الـ Replication والـ Teaming | [3.1.n](03-virtual-machines.md#topic-3.1.n) و[3.1.l](03-virtual-machines.md#topic-3.1.l) |
| VM-GenerationID والـ Domain Controller الافتراضي (2012) | Domain Controllers في Azure | [1.1.b](01-ad-ds.md#topic-1.1.b) |
| سجلات SRV وDNS المدمج مع AD (2000) | دمج DNS مع AD DS | [4.1.a](04-networking.md#topic-4.1.a) |
| Policies DNS (2016) | DNS policies | [4.1.e](04-networking.md#topic-4.1.e) |
| DHCP Failover (2012) | التوافر العالي لـ DHCP | [4.2.e](04-networking.md#topic-4.2.e) |
| DFSR (2003 R2) ثم Azure File Sync | DFS وترحيله إلى Azure File Sync | [5.2.c](05-storage-and-files.md#topic-5.2.c) و[5.1.e](05-storage-and-files.md#topic-5.1.e) |
| Storage Spaces وReFS وData Deduplication (2012) | التخزين على Windows Server | [5.3.b](05-storage-and-files.md#topic-5.3.b) و[5.3.h](05-storage-and-files.md#topic-5.3.h) و[5.3.e](05-storage-and-files.md#topic-5.3.e) |
| S2D وStorage Replica (2016) | التخزين المعرّف بالبرمجيات | [5.3.c](05-storage-and-files.md#topic-5.3.c) و[5.3.d](05-storage-and-files.md#topic-5.3.d) |
| SMB over QUIC (2022 ثم كل الإصدارات في 2025) | الوصول إلى الملفات دون VPN | [5.2.d](05-storage-and-files.md#topic-5.2.d) |
| Credential Guard (2016) | حماية بيانات الاعتماد | [6.1.c](06-security.md#topic-6.1.c) |
| Windows LAPS (2023) وOSConfig (2025) | إدارة كلمات مرور المسؤول المحلي وخط الأساس الأمني | [6.1.g](06-security.md#topic-6.1.g) و[6.1.f](06-security.md#topic-6.1.f) |
| Protected Users (2012 R2) وKerberos (2000) | المستخدمون المحميون وبروتوكولات المصادقة | [6.2.c](06-security.md#topic-6.2.c) و[6.2.i](06-security.md#topic-6.2.i) |
| System Insights (2019) | التحليل التنبئي | [7.1.d](07-monitoring-troubleshooting.md#topic-7.1.d) |
| سلة محذوفات AD (2008 R2) | استعادة الكائنات المحذوفة | [7.3.a](07-monitoring-troubleshooting.md#topic-7.3.a) |
| FRS ثم DFSR لـ SYSVOL | استعادة SYSVOL | [7.3.c](07-monitoring-troubleshooting.md#topic-7.3.c) |
| ما خرج من المناهج السابقة | IPAM وRemote Access وNPS وBranchCache والـ Containers وShielded VMs وAD CS والهوية الهجينة | [الجزء L1](L1-legacy-windows-server-topics.md) |

### خط زمني للمحطات الكبرى

```mermaid
flowchart TB
    subgraph E1["1983-1999: LAN and NT domains"]
        A1["1983 NetBIOS (Sytek for IBM)"] --> A2["Late 1980s LAN Manager (Microsoft and 3Com)"]
        A2 --> A3["Jul 1993 Windows NT 3.1: PDC and BDC"]
        A3 --> A4["1996 Windows NT 4.0"]
    end
    subgraph E2["2000-2009: Active Directory era"]
        B1["Feb 2000 Windows 2000: Active Directory, Kerberos, Group Policy"] --> B2["Apr 2003 Windows Server 2003: forest trusts"]
        B2 --> B3["2005 Server 2003 R2: DFS Replication"]
        B3 --> B4["Nov 2006 PowerShell 1.0"]
        B4 --> B5["Feb 2008 Server 2008: Server Core, RODC; Jun 2008 Hyper-V"]
        B5 --> B6["Oct 2009 Server 2008 R2: AD Recycle Bin, PowerShell remoting"]
    end
    subgraph E3["2010-2018: Cloud OS and software-defined"]
        C1["Feb 2010 Windows Azure available"] --> C2["Sep 2012 Server 2012: Storage Spaces, ReFS, DHCP failover, gMSA"]
        C2 --> C3["Oct 2013 Server 2012 R2: Protected Users"]
        C3 --> C4["Oct 2016 Server 2016: Nano Server, containers, S2D, Credential Guard"]
        C4 --> C5["Apr 2018 Windows Admin Center"]
        C5 --> C6["Oct 2018 Server 2019: System Insights, OpenSSH"]
    end
    subgraph E4["2019-today: Hybrid by default"]
        D1["Nov 2019 Azure Arc announced"] --> D2["Jan 2021 MCSA and MCSE retired"]
        D2 --> D3["2021 Server 2022: Secured-core, SMB over QUIC"]
        D3 --> D4["Jul 2023 Azure AD renamed Microsoft Entra ID"]
        D4 --> D5["Nov 2024 Windows Server 2025"]
        D5 --> D6["Sep 2026 AZ-800 and AZ-801 retired; AZ-802"]
    end
    A4 --> B1
    B6 --> C1
    C6 --> D1
```

### جدول التواريخ الرئيسية

| السنة | الحدث | الشخص أو الجهة | لماذا يهمك |
|---|---|---|---|
| 1983 | NetBIOS API | Sytek لحساب IBM | أصل الأسماء المسطحة وWINS |
| يوليو 1993 | Windows NT 3.1 وNT Domains | Microsoft، بقيادة ديفيد كتلر | نموذج PDC وBDC الذي جاء AD ليتجاوزه |
| 1996 | Windows NT 4.0 | Microsoft | آخر جيل من NT Domains قبل AD |
| فبراير 2000 | Windows 2000 وActive Directory | Microsoft | الدليل الهرمي وKerberos والـ Group Policy: قلب الفصل الأول |
| 2002 | وثيقة Monad Manifesto | جيفري سنوفر — Microsoft | أصل PowerShell |
| أبريل 2003 | Windows Server 2003 | Microsoft | الثقة بين الـ Forests والمستويات الوظيفية |
| 2005 | Windows Server 2003 R2 | Microsoft | DFS Replication الذي يحمل SYSVOL ومشاركات DFS اليوم |
| نوفمبر 2006 | Windows PowerShell 1.0 | Microsoft | لغة الإدارة في كل الكتاب |
| فبراير 2008 | Windows Server 2008 | Microsoft | Server Core وRODC وPolicies كلمات المرور الدقيقة |
| يونيو 2008 | الإصدار النهائي من Hyper-V | Microsoft | أساس الفصل الثالث |
| أكتوبر 2009 | Windows Server 2008 R2 | Microsoft | سلة محذوفات AD وPowerShell remoting |
| فبراير 2010 | إتاحة Windows Azure تجارياً | Microsoft | بداية الطرف السحابي من البيئة الهجينة |
| سبتمبر 2012 | Windows Server 2012 | Microsoft | Storage Spaces وReFS وSMB 3.0 وHyper-V Replica وDHCP Failover وgMSA |
| أكتوبر 2013 | Windows Server 2012 R2 | Microsoft | Protected Users وPolicies المصادقة |
| أكتوبر 2016 | Windows Server 2016 | Microsoft | S2D وStorage Replica وCredential Guard والافتراضية المتداخلة وNano Server |
| أبريل 2018 | Windows Admin Center | Microsoft | أداة الإدارة عبر المتصفح في القسم 2.1.a |
| أكتوبر 2018 | Windows Server 2019 | Microsoft | System Insights وOpenSSH المدمج |
| نوفمبر 2019 | الإعلان عن Azure Arc | Microsoft | إدارة الـ Servers المحلية من Azure: الفصل الثاني |
| 31 يناير 2021 | تقاعد امتحانات MCSA وMCSE | Microsoft | نهاية الشهادات المرتبطة بالإصدار |
| 2021 | Windows Server 2022 | Microsoft | Secured-core وSMB over QUIC في Azure Edition |
| أبريل 2023 | Windows LAPS مدمجاً في النظام | Microsoft | القسم 6.1.g |
| يوليو 2023 | Azure AD يصبح Microsoft Entra ID | Microsoft | الأسماء الواردة في المخطط الحالي |
| سبتمبر 2024 | إعلان إهمال WSUS | Microsoft | الاتجاه نحو Azure Update Manager |
| نوفمبر 2024 | Windows Server 2025 | Microsoft | الخط الأساسي التقني لهذا الكتاب |
| 30 سبتمبر 2026 | تقاعد AZ-800 وAZ-801 (بحسب سجل المستودع) | Microsoft | AZ-802 امتحان واحد للشهادة |

#### نقاط للتذكر

- كل جيل من Windows Server جاء ليعالج مشكلة الجيل السابق **دون أن يلغيه**: Azure Arc فوق Active Directory، وAzure File Sync فوق الـ File Server، وAzure Update Manager فوق آلية Windows Update نفسها.
- Domains **Windows NT** كانت مسطحة بنقطة كتابة واحدة (**PDC**) ونسخ للقراءة (**BDC**) وثقات غير متعدية، وكانت الأسماء تعتمد على **NetBIOS** وWINS.
- **Active Directory (Windows 2000)** جاء بالدليل الهرمي المبني على DNS، والنسخ المتعدد الرئيس، وأدوار FSMO الخمسة، والـ OU، والمواقع، وKerberos، والـ Group Policy.
- **Windows Server 2003** جاء بالثقة بين الـ Forests، و**2003 R2** جاء بـ **DFSR** الذي حل لاحقاً محل **FRS** في نسخ SYSVOL.
- **Windows Server 2008** جاء بـ **Server Core** و**RODC** وPolicies كلمات المرور الدقيقة، وصدر **Hyper-V** في يونيو 2008.
- **PowerShell** وُلد من وثيقة Monad لجيفري سنوفر، وصدر 1.0 عام 2006، وجاءت الإدارة عن بعد في 2.0، و**5.1** آخر Windows PowerShell، و**PowerShell 7** هو الفرع الحديث متعدد المنصات.
- **2008 R2**: سلة محذوفات AD ووحدة ActiveDirectory لـ PowerShell، و**2012**: Storage Spaces وReFS وSMB 3.0 وHyper-V Replica وDHCP Failover وgMSA، و**2012 R2**: Protected Users.
- **2016**: S2D وStorage Replica وCredential Guard والافتراضية المتداخلة والـ Containers وNano Server، الذي صار بعد ذلك **صورة أساسية للـ Containers فقط**.
- **Windows Admin Center** صدر في أبريل 2018، و**Azure Arc** أُعلن عنه في نوفمبر 2019، و**Azure AD** صار **Microsoft Entra ID** في يوليو 2023.
- **Windows Server 2025** (نوفمبر 2024) جاء بمستوى وظيفي جديد للـ Domain والـ Forest، وdMSA، وSMB over QUIC في كل الإصدارات، وتقسيم الـ GPU، وHotpatch عبر Azure Arc.
- مسار الشهادات: **MCSE/MCSA** المرتبطة بالإصدار (70-410/411/412 ثم 70-740/741/742) تقاعدت في **31 يناير 2021**، ثم **AZ-800 + AZ-801**، ثم **AZ-802** امتحاناً واحداً.

#### أسئلة مراجعة

1. زميلك يقول إن Azure Arc «سيلغي الحاجة إلى Active Directory في الـ Servers المحلية». كيف ترد عليه مستعيناً بفكرة الطبقات المتراكمة؟
   <details><summary>الإجابة</summary>
   Azure Arc طبقة إدارة لا طبقة هوية. هو يمنح الـ Server المحلي تمثيلاً في Azure لتطبيق Azure Policy والإضافات وUpdate Manager والمراقبة، لكنه لا يصادق المستخدمين على الـ Server ولا يطبق الـ Group Policy ولا يصدر تذاكر Kerberos. الـ Server يبقى عضواً في الـ Domain، ويبقى AD DS مسؤولاً عن الدخول والصلاحيات والـ Policies، بينما يضيف Arc فوقه الحوكمة والمراقبة من السحابة. ولهذا يجمع AZ-802 الفصل الأول (AD DS) والفصل الثاني (Arc) في امتحان واحد.
   </details>

2. ما المشكلات الثلاث في نموذج Domains Windows NT التي جاء Active Directory ليحلها؟
   <details><summary>الإجابة</summary>
   أولاً نقطة كتابة واحدة: كل التغييرات تمر بالـ PDC، والـ BDCs نسخ للقراءة فقط، فإن تعطل الـ PDC توقفت الكتابة حتى الترقية اليدوية. وحلها AD بالنسخ المتعدد الرئيس مع أدوار FSMO للعمليات التي لا تحتمل كاتبين. ثانياً القاعدة المسطحة التي لا تسمح بتفويض جزئي، وحلها AD بالـ OU والتفويض. ثالثاً الثقات أحادية الاتجاه وغير المتعدية، وحلها AD بالثقة التلقائية المتعدية ثنائية الاتجاه داخل الـ Forest، ثم بالثقة بين الـ Forests في Windows Server 2003. ويضاف إلى ذلك الاعتماد على NetBIOS وWINS، الذي استُبدل بـ DNS وسجلات SRV.
   </details>

3. لماذا يُعد DNS شرطاً لعمل Active Directory منذ Windows 2000، وأي قسم في الكتاب يعالج ذلك؟
   <details><summary>الإجابة</summary>
   لأن الـ Client يجد الـ Domain Controllers وخدماتها (LDAP وKerberos والـ Global Catalog) عبر سجلات SRV في DNS، ولأن اسم الـ Domain نفسه اسم DNS. إن لم يستطع الجهاز حل `_ldap._tcp.dc._msdcs.<domain>` فلن يجد Domain Controller، فيفشل الانضمام وتسجيل الدخول والـ Replication. ويعالج ذلك القسم 4.1.a «دمج DNS مع AD DS»، وأعطاله في القسم 7.2.b.
   </details>

4. ما المشكلة التي حلّها RODC، ولماذا ظهر في Windows Server 2008 تحديداً؟
   <details><summary>الإجابة</summary>
   مشكلة الفروع التي تحتاج إلى Domain Controller محلي لسرعة تسجيل الدخول لكنها لا تملك غرفة مؤمنة. الـ Domain Controller العادي يحمل أسرار كل الحسابات، فسرقته كارثة. أما RODC فنسخة للقراءة فقط لا تخزن إلا كلمات مرور الحسابات المسموح بها في Policy نسخ كلمات المرور، ولا تكتب أي تغيير إلى بقية الـ Domain. ظهر في 2008 ضمن موجة تقوية أمنية شملت Server Core وPolicies كلمات المرور الدقيقة، مع ازدياد سرقة الأجهزة في الفروع وتطور هجمات بيانات الاعتماد.
   </details>

5. ما مصير Nano Server، ولماذا يظهر في الجزء L1 لا في المخطط؟
   <details><summary>الإجابة</summary>
   ظهر Nano Server في Windows Server 2016 نسخةً صغيرة جداً بلا GUI محلية تُدار عن بعد فقط، وكان مقصوداً أن يكون Host لـ Hyper-V وللتطبيقات السحابية. ثم أعلنت Microsoft مع إصدار 1709 في أواخر 2017 أنه لم يعد مدعوماً كنظام Host، وبقي صورة أساسية للـ Containers فقط. وبما أن AZ-802 لا يتضمن الـ Containers ولا خيارات التثبيت القديمة، فمكانه الجزء L1 مع موضوعات الـ Containers التي كانت في 70-740 وفي AZ-800.
   </details>

6. ما العلاقة بين FRS وDFSR وموضوع استعادة SYSVOL في المخطط الحالي؟
   <details><summary>الإجابة</summary>
   كان SYSVOL يُنسخ بين الـ Domain Controllers بمحرك FRS منذ Windows 2000، وكان بطيئاً وكثير الأعطال. جاء DFSR في Windows Server 2003 R2 بضغط الفروقات وموثوقية أعلى، وصار ممكناً نقل SYSVOL إليه منذ Windows Server 2008، ولا تقبل الإصدارات الحديثة ترقية Domain Controller جديد في Domain ما زال SYSVOL فيه على FRS. ولهذا يفترض القسم 7.3.c أن SYSVOL على DFSR، وتعتمد الاستعادة الموثوقة وغير الموثوقة فيه على إعدادات DFSR.
   </details>

7. مرشح يحمل MCSA: Windows Server 2016 يسأل: لماذا لا أجد IPAM وDirectAccess وAD CS في AZ-802؟ اشرح له.
   <details><summary>الإجابة</summary>
   امتحانات MCSA (70-740 و70-741 و70-742) كانت مرتبطة بإصدار النظام وتغطي كل أدوار Windows Server تقريباً، وقد تقاعدت في 31 يناير 2021. الشهادات القائمة على الأدوار تركز على ما يفعله المسؤول الهجين فعلاً اليوم. وفي AZ-800 بقي IPAM وRemote Access وNPS، ثم خرجت كلها من AZ-802 الذي ركّز على AD DS وHyper-V والشبكات الأساسية والتخزين والأمان وAzure Arc والمراقبة. أما DirectAccess فقد استبدلت به Microsoft حلول Always On VPN وخدمات الوصول السحابية، وAD CS لم يكن في أي من امتحانات AZ-80x. ويجد هذه الموضوعات في الجزء L1 إثراءً لا مطلوباً.
   </details>

8. ما الذي تغير في AZ-802 مقارنة بالشهادة السابقة المكونة من AZ-800 وAZ-801؟
   <details><summary>الإجابة</summary>
   صارت الشهادة امتحاناً واحداً باسم Windows Server Administrator Associate بدل امتحانين لشهادة Windows Server Hybrid Administrator Associate، وتقاعد AZ-800 وAZ-801 بحسب سجل المستودع في 30 سبتمبر 2026. خرجت من النطاق موضوعات كاملة منها الهوية الهجينة ومزامنتها، والـ Containers، والـ Guarded fabric، وIPAM، وRemote Access وNPS، وBranchCache، ومعظم Failover Clustering والتعافي من الكوارث والترحيل. وبقي الجوهر اليومي: AD DS والـ Group Policy، وHyper-V والـ VMs في Azure، وDNS وDHCP، والملفات والتخزين، والتقوية، والمراقبة واستكشاف الأعطال، مع Azure Arc وAzure Monitor بوصفهما امتداداً هجيناً لكل ذلك.
   </details>
