## الملحق A1 — قاموس المصطلحات (Glossary)

يجمع هذا القاموس المصطلحات التي تتكرر في الكتاب وفي Consoles الـ KSC وKES Interface ووثائقهما الرسمية. يبقى المصطلح بالإنجليزية كما يظهر في المنتج، ويليه معناه بالعربية ثم القسم الذي يشرحه. المصطلحات مرتبة أبجدياً بالإنجليزية. وتذكر أن أسماء القوائم والأقسام قد تختلف قليلاً بين الـ Administration Console والـ Web Console وبين الإصدارات.

| المصطلح | المعنى بالعربية | القسم |
|---|---|---|
| Activation proxy | وكيل على الـ Administration Server يمرر طلبات تفعيل التطبيقات من الأجهزة (TCP 17000) | 1.1 |
| Activation rules (policy profile) | قواعد تفعيل ملف تعريف الـ Policy: شروط مثل الوسم أو عضوية AD أو الـ OU تُفحص على الجهاز | 1.5 |
| Adaptive Anomaly Control | ضابط يمنع الأفعال غير المعتادة للمستخدم أو المؤسسة (مثل تشغيل Office لمفسر سكربتات) ويبدأ بوضع تعلم | 1.8 |
| Administration Console | واجهة الإدارة الكلاسيكية المبنية على MMC، تتصل بالـ Server على TCP 13291 | 1.1، L1 |
| Administration group | مجموعة إدارة في شجرة Managed devices تُورث فيها الـ Policies والمهام | 1.3 |
| Administration Kit | الاسم القديم لأداة الإدارة المركزية قبل KSC (حتى الإصدار 8.0) | L1 |
| Administration Server | خادم الإدارة المركزي في KSC (الخدمة `kladminserver`) | 1.1 |
| Administration Server maintenance | مهمة صيانة قاعدة البيانات: فحص وضغط وإعادة فهرسة | 1.12 |
| AMSI Protection | فحص المحتوى الممرر عبر واجهة Microsoft AMSI (سكربتات وماكرو) | 1.7 |
| Application Control | التحكم بالتطبيقات بقائمة منع أو قائمة سماح مبنية على فئات | 1.8 |
| Application Privilege Control | الاسم القديم في KES 10 للوظيفة التي صارت Host Intrusion Prevention | L1 |
| Applications registry | سجل التطبيقات المثبتة الذي يبلغ به الـ Network Agent | 1.10 |
| Approval (updates) | حالة الموافقة على تحديث: Undefined أو Approved أو Declined | 1.10 |
| Authentication Agent | مكون المصادقة قبل الإقلاع في التشفير الكامل للقرص بتقنية Kaspersky | 1.8 |
| Auto-tagging rule | قاعدة وسم تلقائي تضيف وسماً إلى الجهاز بحسب خصائصه | 1.3 |
| BadUSB Attack Prevention | منع أجهزة USB التي تنتحل لوحة مفاتيح حتى إدخال رمز | 1.7 |
| Behavior Detection | اكتشاف السلوك: مراقبة أنماط نشاط العمليات الخبيثة | 1.7 |
| BitLocker management | إدارة تشفير BitLocker المدمج في Windows من KSC مع حفظ مفاتيح الاسترداد | 1.8 |
| Change Administration Server (task) | مهمة للـ Network Agent تغير عنوان الـ Server الذي يتصل به | 1.12 |
| Connection gateway | بوابة اتصال: نقطة توزيع تمرر اتصالات أجهزة في DMZ أو شبكة بعيدة إلى الـ Server | 1.1، 1.9 |
| Connection profile | ملف اتصال في Policy الـ Network Agent يحدد الـ Server وشروط وضع خارج المكتب | 1.5 |
| Converting policies / tasks | معالج ينشئ Policies ومهام لتطبيق أحدث (مثل KES 10 → KES 11) بإعدادات القديمة؛ من KES 11 فصاعداً تُحدَّث الـ Policy نفسها في الإضافة الأحدث | L1 |
| Custom installation | التثبيت المخصص الذي يتيح اختيار DBMS والحساب والـ Ports والمجلد المشترك | 1.2 |
| Database (KSC) | قاعدة بيانات KSC (اسمها الافتراضي `KAV`) على SQL Server أو MySQL/MariaDB أو PostgreSQL | 1.1 |
| Device Control | التحكم بالأجهزة الطرفية بحسب النوع والناقل مع أجهزة موثوقة | 1.8 |
| Device moving rule | قاعدة نقل الأجهزة من Unassigned devices أو بين المجموعات بشروط | 1.3 |
| Device selection | اختيار أجهزة: استعلام محفوظ يُستخدم هدفاً للمهام أو للعرض | 1.6 |
| Device status | حالة الجهاز OK أو Warning أو Critical بحسب شروط المجموعة | 1.11 |
| Discovery (device) | اكتشاف الأجهزة عبر AD ونطاقات IP وشبكة Windows وZeroconf ونقاط التوزيع | 1.3 |
| Distribution point | نقطة توزيع: جهاز عليه Network Agent يخزن التحديثات والحزم ويوزعها ويعمل بوابة | 1.1، 1.9 |
| Download updates to the Administration Server repository | مهمة الـ Server التي تنزل التحديثات إلى المستودع | 1.9 |
| EDR | الاكتشاف والاستجابة على النقاط الطرفية: تسجيل النشاط والتحقيق والاستجابة | تمهيد |
| EICAR test file | ملف اختبار موحد غير ضار يكتشفه كل برنامج حماية | 1.7 |
| EPP | منصة حماية النقاط الطرفية: المنع مع الإدارة المركزية | تمهيد |
| Event selection | اختيار أحداث: استعلام محفوظ على الأحداث | 1.11 |
| Event severity | خطورة الحدث: Critical، Functional failure، Warning، Info | 1.11 |
| Exploit Prevention | منع الاستغلال: مراقبة تقنيات الاستغلال وحماية ذاكرة عمليات النظام | 1.7 |
| File Level Encryption (FLE) | تشفير الملفات والمجلدات مع قواعد وصول بحسب التطبيق | 1.8 |
| File Threat Protection | حماية الملفات عند الفتح والتشغيل والحفظ | 1.7 |
| Find vulnerabilities and required updates | مهمة اكتشاف الثغرات والتحديثات المطلوبة | 1.10 |
| Force inheritance of settings in child policies | خيار في الـ Policy الأب يجبر الـ Policies الفرعية على الوراثة | 1.5 |
| Full Disk Encryption (FDE) | تشفير الأقراص كاملة بتقنية Kaspersky أو بإدارة BitLocker | 1.8 |
| Group task | مهمة مجموعة تُطبق على كل أجهزة المجموعة ومجموعاتها الفرعية | 1.6 |
| Host Intrusion Prevention (HIPS) | منع التسلل على الجهاز بمجموعات ثقة تقيد التطبيقات | 1.7 |
| Inherit settings from parent policy | خيار في الـ Policy الفرعية لوراثة إعدادات الأب المقفلة | 1.5 |
| Install application remotely | مهمة التثبيت عن بعد لحزمة على الأجهزة | 1.4، 1.6 |
| Install required updates and fix vulnerabilities | مهمة تثبيت التحديثات وإصلاح الثغرات وفق قواعد | 1.10 |
| Installation package | حزمة تثبيت: ملف التوزيع مع إعداداته في المجلد المشترك | 1.4 |
| Inventory (task) | مهمة جرد الملفات التنفيذية في KES لاستخدامها في Application Control | 1.6، 1.10 |
| Kaspersky Endpoint Security (KES) | تطبيق حماية النقاط الطرفية المُدار من KSC | 1.7 |
| Kaspersky Next | عائلة منتجات Kaspersky المؤسسية بمستويات EDR وXDR | تمهيد |
| Kaspersky Security Network (KSN) | شبكة السمعة السحابية لـ Kaspersky | 1.7 |
| Kaspersky Security for Windows Server (KSWS) | منتج حماية Servers Windows سابقاً، يُرحَّل إلى KES | L1 |
| `klbackup` | أداة النسخ الاحتياطي والاستعادة للـ Administration Server | 1.12 |
| `klmover` | أداة تغيير عنوان الـ Server في الـ Network Agent، و`-dupfix` لإصلاح الهوية المكررة | 1.3، 1.12 |
| `klnagchk` | أداة فحص إعدادات الـ Network Agent واتصاله بالـ Server | 1.4، 1.12 |
| KLSHARE | الاسم الافتراضي للمجلد المشترك الذي يخزن الحزم والتحديثات | 1.2 |
| KSC Linux | خط KSC الذي يعمل على Linux ويُدار بالـ Web Console فقط | 1.1، 1.2 |
| KSN Proxy | وكيل KSN على الـ Server أو نقطة التوزيع يمرر طلبات السمعة | 1.7 |
| KUMA | نظام SIEM من Kaspersky | تمهيد |
| Local task | مهمة محلية تُنشأ لجهاز واحد | 1.6 |
| Lock (policy setting) | قفل الإعداد في الـ Policy: المغلق يمنع التغيير في الأدنى وعلى الجهاز | 1.5 |
| Mail Threat Protection | حماية البريد الوارد والصادر | 1.7 |
| Managed devices | العقدة الجذر لشجرة مجموعات الإدارة | 1.3 |
| Management plug-in | إضافة الإدارة لتطبيق في الـ MMC | 1.1، L1 |
| Network Agent | وكيل الشبكة على كل جهاز مُدار (الخدمة `klnagent`) | 1.1 |
| Network location | موقع الشبكة (Subnet أو نطاق أو DNS) يُستخدم لتعيين نقاط التوزيع | 1.9 |
| Network Threat Protection | حماية من الهجمات الشبكية الواردة | 1.7 |
| Notification | إشعار بحدث عبر البريد أو SMS أو تشغيل ملف أو Syslog | 1.11 |
| OpenAPI (KSC) | واجهة برمجية لأتمتة KSC، تتصل بالـ Server على TCP 13299 | 1.1 |
| OSMP | Open Single Management Platform: منصة Kaspersky الموحدة للإدارة وXDR | تمهيد، L1 |
| Out-of-office policy | Policy خارج المكتب تُطبق حين يكون الجهاز خارج الشبكة المحددة | 1.5 |
| Password protection | الحماية بكلمة مرور لمنع إيقاف KES أو إزالته (حساب `KLAdmin`) | 1.7 |
| Policy | مجموعة إعدادات لتطبيق واحد مرتبطة بمجموعة إدارة | 1.5 |
| Policy profile | ملف تعريف Policy: فروق مسماة تُفعل بقواعد (حتى 100 في الـ Policy) | 1.5 |
| Published package | حزمة مستقلة منشورة برابط تنزيل على 8060/8061 | 1.4 |
| Push server | دور نقطة التوزيع لإرسال إشارات التزامن للأجهزة (TCP 13295) | 1.1، 1.9 |
| Quick Start Wizard | معالج البدء السريع بعد التثبيت | 1.2 |
| Remediation Engine | محرك التراجع عن أفعال البرمجية الخبيثة المكتشفة | 1.7 |
| Remote diagnostics | التشخيص عن بعد لجهاز من خصائصه في الـ Console | 1.12 |
| Repository | مستودع التحديثات والحزم في المجلد المشترك | 1.9 |
| Revision history (policy) | سجل مراجعات الـ Policy للمقارنة والتراجع | 1.5 |
| Secondary Administration Server | Server ثانوي كامل بقاعدة بياناته تحت Server رئيسي | 1.1 |
| SIEM export | تصدير الأحداث إلى SIEM بصيغة Syslog عبر UDP أو TCP أو TLS | 1.11 |
| Stand-alone installation package | حزمة تثبيت مستقلة في ملف تنفيذي واحد | 1.4 |
| Tag | وسم على الجهاز يُستخدم في قواعد النقل وملفات التعريف | 1.3 |
| Task | مهمة: فعل محدد على هدف بجدول ونتائج | 1.6 |
| Test mode (Application Control) | وضع الاختبار: تسجيل ما كان سيُمنع دون منعه | 1.8 |
| Trusted application | تطبيق موثوق لا يُفحص نشاطه، تجاوز قوي يُقيد بالمسار والشهادة | 1.7 |
| Trusted device | جهاز موثوق في Device Control بالمعرّف أو الطراز | 1.8 |
| Unassigned devices | مجلد الأجهزة المكتشفة غير المعينة لمجموعة | 1.3 |
| Update agent | الاسم القديم لنقطة التوزيع | L1 |
| Update rollback | التراجع عن آخر تحديث للقواعد | 1.9 |
| Update verification | التحقق من التحديثات على أجهزة اختبار قبل التوزيع | 1.9 |
| Virtual Administration Server | Server منطقي داخل Server فعلي للفصل بين المستأجرين | 1.1 |
| Virus scan | مهمة الفحص: المناطق الحرجة أو كامل أو مخصص | 1.6 |
| Web Console | واجهة الإدارة في المتصفح (8080 للمتصفح و13299 إلى الـ Server) | 1.1، 1.2 |
| Web Control | التحكم بالويب بالفئات وأنواع البيانات والجداول | 1.8 |
| Web plug-in | إضافة الويب لتطبيق في الـ Web Console | 1.1، L1 |
| Web Threat Protection | حماية حركة HTTP وHTTPS من المحتوى الخبيث والتصيد | 1.7 |
| XDR | الاكتشاف والاستجابة الموسعة عبر طبقات متعددة مع ربط الأحداث | تمهيد |
| Zeroconf polling | استطلاع أجهزة IPv6 عبر نقطة توزيع تعمل على Linux (تحتاج `avahi-browse`) | 1.3 |

### ملاحظات لغوية

- يكتب الكتاب «الـ Policy» و«الـ Server» و«الـ Agent» بالإنجليزية لأن المهندسين يقولونها هكذا، ويترك «مجموعة الإدارة» و«نقطة التوزيع» و«المستودع» و«المهمة» بالعربية لأنها أوضح وتُفهم مباشرة.
- «مهمة» في KSC تعني Task بمعناها التقني (فعل مجدول بنتائج)، لا أي عمل عام.
- الـ Installation package في KSC (ملف التوزيع مع إعداداته) شيء مختلف تماماً عن Packet الشبكة؛ لذلك يكتبهما الكتاب بالإنجليزية دائماً.
- «حالة الجهاز» (Device status) تختلف عن «حالة الحماية» (Protection status): الأولى حساب شامل لشروط متعددة، والثانية تخص تشغيل مكونات الحماية.
