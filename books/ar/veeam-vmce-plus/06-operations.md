## الفصل 6 — المراقبة والإدارة المركزية واستكشاف الأعطال (Monitoring, Enterprise Manager and troubleshooting)

بعد أن تبني البنية وتنشئ الـ Jobs وتختبر الاستعادة، يبدأ العمل الحقيقي: التشغيل اليومي لسنوات. هذا الفصل عن العين التي ترى واليد التي تصلح. الموضوع 1.14 يشرح كيف تعمل المراقبة والتقارير والإنذارات: إشعارات البريد على مستوى الـ Job والمستوى العام، وSNMP وSyslog وسجل أحداث Windows، ثم Veeam ONE بإنذاراته وتقاريره ولوحاته. والموضوع 1.15 يشرح Veeam Backup Enterprise Manager: النشر، وربط عدة Backup Servers، والأدوار ونطاقات الاستعادة، والاستعادة الذاتية، والتقارير، وتوزيع الـ License، وإدارة مفاتيح التشفير واسترداد كلمات المرور المفقودة. ويختم الموضوع 1.16 بمنهجية استكشاف الأعطال: قراءة الـ Sessions وتحليل عنق الزجاجة، ومواقع السجلات وجمعها، والأعطال الشائعة، والعمل مع الدعم الفني.

البيئة المرجعية: `VBR01` و`VBRDR01`، وServer Enterprise Manager `EM01` بالعنوان `10.0.100.45`، وServer Veeam ONE `MON01`، وSMTP Server داخلي `smtp.corp.example.com`. المخرجات تمثيلية.

<a id="topic-1.14"></a>
### 1.14 كيف تعمل المراقبة والتقارير والإنذارات (Describe how monitoring, reporting and alerting function)

#### الشرح

**ثلاث طبقات للمراقبة.** الطبقة الأولى **مدمجة في VBR**: حالة كل Session، والإحصائيات، والإشعارات، والأحداث. والطبقة الثانية **Veeam ONE**: مراقبة وتحليل وتقارير للـ Backup والبنية الافتراضية معاً. والطبقة الثالثة **أنظمة المؤسسة**: SIEM ومنصات المراقبة العامة التي تتلقى الأحداث عبر Syslog أو SNMP أو سجل Windows أو REST API.

**ما الذي يعرضه VBR نفسه؟** لكل Job سجل **Sessions** بحالتها (Success أو Warning أو Failed)، وفي كل Session تفاصيل لكل VM ولكل قرص: المدة، والبيانات المقروءة والمنقولة، ونسبة الضغط وإزالة التكرار، و**عنق الزجاجة (Bottleneck)** بين Source وProxy وNetwork وTarget. وفي الـ Console لوحة **Home → Last 24 hours** تعطي صورة اليوم، وعقدة **Malware Detection** للأحداث الأمنية.

**الإشعارات:**

| القناة | الإعداد | الاستخدام |
|---|---|---|
| **Global e-mail** | *Options → E-mail Settings*: Server SMTP (أو OAuth 2.0 لـ Microsoft 365 وGoogle منذ v12)، والمرسل والمستلمون، والإرسال عند Success أو Warning أو Failure، وتجميع الإشعارات | فريق الـ Backup؛ وهو أيضاً من يتلقى طلبات Four-eyes |
| **Job-level e-mail** | في الـ Job نفسه: مستلمون إضافيون أو بديلون | صاحب التطبيق |
| **SNMP traps** | *Options → SNMP* ثم التفعيل في الـ Job | منصات مراقبة الشبكة |
| **Syslog** | *Options → Event Forwarding* إلى Server Syslog (منذ v12.1) | SIEM ومراكز العمليات الأمنية |
| **Windows Event Log** | سجل **Veeam Backup** على الـ Backup Server بنظام Windows | أي أداة تجمع أحداث Windows |
| **REST API** | TCP 443 في v13 (و9419 لـ Swagger والتوافق مع الأدوات القديمة) | لوحات مخصصة وأتمتة |

**Veeam ONE.** منتج منفصل جزء من Veeam Data Platform، يجمع البيانات من الـ Backup Servers ومن vCenter وHyper-V (ومن Veeam Backup for Microsoft 365 وغيره). مكوناته: **Veeam ONE Server** (خدمة الجمع)، وقاعدة بيانات Microsoft SQL Server (في Veeam ONE 13 من SQL Server 2017 إلى 2025، ويأتي SQL Express مع المثبت بحد 10 GB أو 50 GB لإصدار 2025) إضافة إلى قاعدة تقارير منفصلة على PostgreSQL من 14 إلى 17 (Veeam ONE Reporting Database)، ويجمع من الـ Backup Servers عبر Ports منها 2741 و2805 و1239؛ و**Web Client** للتقارير واللوحات (حل محل Reporter القديم)، و**Client** لوحدة المراقبة والإنذارات. ويقدم:

| المجال | أمثلة |
|---|---|
| **Alarms** | حالة الـ Jobs، ومساحة الـ Repositories، و**انتهاك الـ RPO**، ونقاط Suspicious أو Infected، وتغير إعدادات الـ Immutability، ونشاط محتمل لـ Ransomware على الـ VMs (أنماط CPU والأقراص والشبكة) |
| **Reports** | الـ VMs المحمية وغير المحمية، والامتثال للـ RPO، وتدقيق البنية، وتاريخ الـ Jobs، وتخطيط سعة الـ Repositories، وتقرير الـ Immutability |
| **Dashboards** | نظرة على حماية البيانات، و**Threat Center** (درجة الأمان وشذوذ الـ RPO وأحداث الـ Malware) |
| **Business View** | تصنيف الـ VMs حسب الخدمة أو الـ SLA للتقارير |
| **Remediation actions** | إجراءات مقترحة على الإنذارات تنفذ بموافقة أو تلقائياً (مثل إعادة محاولة Job) |

**مبدأ التصميم:** لا تجعل الإنذار يصل إلى صندوق بريد لا يقرؤه أحد. وزع الإنذارات حسب الجمهور (فريق الـ Backup، وأصحاب التطبيقات، وفريق الأمن)، وحدد شدتها، وراجع كل أسبوع الإنذارات المتكررة لتصلح أسبابها أو تضبط عتباتها؛ وإلا تتعلم الفرق تجاهلها، وهذا أخطر من غياب المراقبة.

```mermaid
flowchart LR
    VBR["VBR01 / VBRDR01"] -- "بيانات الـ Jobs" --> V1["Veeam ONE MON01"]
    HV["Hyper-V / vCenter"] -- "أداء البنية" --> V1
    V1 -- "Alarms + تقارير مجدولة" --> OPS["فريق الـ Backup"]
    VBR -- "E-mail يومي + فوري" --> OPS
    VBR -- "Syslog" --> SIEM["SIEM لفريق الأمن"]
    VBR -- "SNMP" --> NMS["منصة مراقبة الشبكة"]
    V1 -- "تقرير RPO شهري" --> MGMT["الإدارة والمدققون"]
```

#### مثال عملي

نضبط الإشعارات العامة، ونحول الأحداث إلى SIEM، ونقيس زمن وصول الإنذار. من *Options → E-mail Settings*: الـ Server `smtp.corp.example.com` الـ Port 587 مع TLS، والمرسل `vbr01@corp.example.com`، والمستلم `backup-team@corp.example.com`، وتفعيل الإرسال عند Warning وFailure، وتقرير يومي. ثم *Event Forwarding*: Syslog إلى `10.0.100.30` على UDP 514. ونتحقق بـ PowerShell:

```powershell
# آخر جلسات الـ Jobs ونتائجها خلال 24 ساعة
Get-VBRBackupSession | Where-Object { $_.EndTime -gt (Get-Date).AddDays(-1) } |
  Select-Object JobName, Result, CreationTime, EndTime | Sort-Object EndTime
# أحداث Veeam في سجل Windows على Backup Server بنظام Windows
Get-WinEvent -LogName 'Veeam Backup' -MaxEvents 20 | Select-Object TimeCreated, Id, LevelDisplayName, Message
```

```text
JobName        Result   CreationTime         EndTime            (representative)
-------        ------   ------------         -------
BJ-HV-DAILY    Success  2026-12-29 22:00     2026-12-29 23:41
BCJ-HV-HARD    Warning  2026-12-29 23:41     2026-12-30 00:20
```

وفي Veeam ONE: نضيف `VBR01` و`VBRDR01`، ونفعّل إنذار *Backup job state* و*Repository free space* بعتبة 20%، وإنذار *RPO violation* لـ Tier 1 بعتبة 30 دقيقة، ونجدول تقرير *Protected VMs* أسبوعياً لمالكي الخدمات. ثم نوقف Job عمداً ونقيس: وصل الإنذار بعد بضع دقائق (القيمة تعتمد على فترة الجمع).

#### الأخطاء الشائعة

- الإشعار عند Success لكل Job إلى فريق كامل، فيضيع الإنذار المهم وسط مئات الرسائل.
- الاعتماد على الإشعارات البريدية وحدها دون مراقبة لتوقف البريد نفسه.
- عدم مراقبة الـ VMs غير المحمية؛ الـ Job الناجح لا يخبرك بالـ VM التي ليست فيه.
- تجاهل حالة Warning المزمنة حتى تتحول إلى Failed في أسوأ يوم.
- عدم إرسال أحداث الـ Backup إلى فريق الأمن، مع أن حذف Backup أو تعطيل Job قد يكون أول مؤشر على هجوم.

#### استكشاف الأعطال

- **لا تصل رسائل البريد:** استخدم *Send Test E-mail*، وتحقق من الـ Port والـ TLS والمصادقة أو OAuth، ومن قواعد مكافحة الـ Spam.
- **Veeam ONE لا يعرض بيانات الـ Backup:** حساب الربط لا يملك الصلاحية على VBR، أو الـ Ports مغلقة، أو فترة الجمع لم تمر.
- **لا تصل أحداث Syslog:** تحقق من البروتوكول والـ Port والـ Firewall وتنسيق الرسائل المتوقع في الـ SIEM.
- **إنذارات كثيرة كاذبة:** عدّل العتبات، واستخدم Business View لتطبيق قواعد مختلفة على الفئات.
- **تقرير RPO يظهر انتهاكاً لـ VM أُزيلت:** نظف الكائنات القديمة أو استثنها في نطاق التقرير.

#### نقاط مهمة للامتحان

- الإشعارات: **Global e-mail** (مع OAuth 2.0 لـ Microsoft 365 وGoogle)، و**Job-level e-mail**، و**SNMP**، و**Syslog**، و**Windows Event Log**.
- إحصائيات الـ Session تعرض **Bottleneck** بين **Source** و**Proxy** و**Network** و**Target**.
- **Veeam ONE**: Alarms، وReports، وDashboards (منها **Threat Center**)، وBusiness View، وRemediation actions.
- مراقبة **الـ VMs غير المحمية** و**انتهاك الـ RPO** أهم من مراقبة نجاح الـ Jobs وحدها.
- مستلمو البريد العام يتلقون أيضاً طلبات **Four-eyes** وتقرير أحداث الـ **Malware** اليومي.

#### أسئلة مراجعة

1. كيف تعرف إن كان الـ Job البطيء محدوداً بالـ Repository أم بالمصدر؟
   <details><summary>الإجابة</summary>من إحصائيات الـ Session: قيمة Bottleneck تبين المرحلة الأكثر انشغالاً (Source أو Proxy أو Network أو Target). Target مرتفع يعني الـ Repository، وSource مرتفع يعني Storage الإنتاج أو وضع النقل.</details>
2. فريق الأمن يريد كل أحداث الـ Backup في الـ SIEM. ما الطريقة؟
   <details><summary>الإجابة</summary>Event Forwarding إلى Syslog من إعدادات VBR، أو جمع سجل Veeam Backup في Windows Event Log على Backup Server بنظام Windows، أو REST API.</details>
3. ما الذي يكشفه Veeam ONE ولا تكشفه إشعارات الـ Job؟
   <details><summary>الإجابة</summary>الـ VMs غير المحمية، وانتهاك الـ RPO عبر الزمن، وتوقعات سعة الـ Repositories، وتغير إعدادات الـ Immutability، والنشاط المشبوه على مستوى البنية الافتراضية، والتقارير المجمعة لعدة Backup Servers.</details>
4. لماذا قد يكون تفعيل البريد عند Success لكل Job فكرة سيئة؟
   <details><summary>الإجابة</summary>لأنه يغرق المستلمين برسائل لا تتطلب فعلاً، فيتعلمون تجاهلها ويفوتون رسالة Failed المهمة. الأفضل تقرير يومي مجمع مع إشعار فوري للـ Warning والـ Failure.</details>
5. ما فائدة Business View في Veeam ONE؟
   <details><summary>الإجابة</summary>تصنيف الـ VMs حسب الخدمة أو الـ SLA أو المالك، ثم تطبيق إنذارات وتقارير لكل فئة، فيحصل كل مالك خدمة على تقرير حمايته، وتختلف عتبات Tier 1 عن Tier 2.</details>
6. كيف تتحقق من أن الإنذار يصل في الوقت المطلوب؟
   <details><summary>الإجابة</summary>بتمرين مقصود: إيقاف Job أو ملء Repository تجريبي، ثم قياس الزمن بين الحدث ووصول الإنذار إلى المستلم الفعلي، وتوثيقه، وتعديل فترات الجمع أو القنوات إن تجاوز الهدف.</details>

#### اللابات وبنك الأسئلة

- [Lab 06-01: Securing, Monitoring and Automating Veeam Backup & Replication](../../../veeam/06-security-monitoring-and-automation/labs/vbr-lab-06-01-security-monitoring-automation/README.md) — المستوى الأساسي.
- [Lab 06-02: Enterprise Manager Operations and Veeam ONE Alerting — Measured Alert Latency](../../../veeam/06-security-monitoring-and-automation/labs/vbr-lab-06-02-enterprise-manager-keys-and-veeam-one-alerting/README.md) — المستوى المتوسط.
- [Lab 06-03: Ransomware and Lost-Key Incident Drill](../../../veeam/06-security-monitoring-and-automation/labs/vbr-lab-06-03-ransomware-and-key-loss-incident-drill/README.md) — المستوى المتقدم.
- الوحدة النظرية: [وحدة 06: Security, Monitoring and Automation](../../../veeam/06-security-monitoring-and-automation/README.md) (القسمان 3 و4).
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/veeam-vmce-plus/1.14.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).

<a id="topic-1.15"></a>
### 1.15 تطبيق Enterprise Manager (Implement the enterprise manager)

#### الشرح

**ما هو؟** Veeam Backup Enterprise Manager (EM) طبقة ويب اختيارية **توحّد عدة Backup Servers** في Interface واحدة. لا يحل محل الـ Console، لكنه يضيف ما يحتاجه المؤسسة الكبيرة: لوحة واحدة لكل المواقع، والتحكم بالـ Jobs (تشغيل وإيقاف وتعديل ونسخ)، والتقارير، وتوزيع الـ License، والبحث في الملفات المفهرسة واستعادتها، وPortals الاستعادة الذاتية، و**إدارة مفاتيح التشفير**.

**النشر في v13:**

| الخيار | التفاصيل |
|---|---|
| **على Windows** | موقع IIS بـ HTTPS على **9443** افتراضياً مع REST API خاص (الـ Port 9398 للـ API القديم)، على الـ Backup Server أو على Server مخصص، بقاعدة PostgreSQL أو SQL Server |
| **على Veeam Software Appliance** | يُختار عند التثبيت، ويعمل على Linux |

**ربط الـ Backup Servers.** من *Configuration → Backup Servers → Add*. يجب أن يكون إصدار EM **مساوياً أو أحدث** من كل Backup Server (يدعم v12.3 فما فوق). والمصادقة بالشهادات فلا يحفظ EM كلمات مرور الـ Servers. يتصل EM بـ Backup Server على Windows أولاً على TCP **9392**، ثم يجمع البيانات عبر Port الشهادة (**443** لـ Backup Servers من v13، و**9405** لـ v12) ويستخدم 6162 و2500–3300 لنسخ الفهرسة واستعادة الملفات؛ أما Backup Server على Linux (الجهاز البرمجي) فكل الاتصال الأولي عبر **443**. EM على Windows يستخدم Kerberos افتراضياً ويرجع إلى NTLM، بينما EM على Linux يشترط أن تكون Backup Servers **بنظام Windows** منضمة إلى Domain (Kerberos)، ولا يشترط ذلك لـ Backup Servers على Linux. وإن كان الـ Backup Server ضمن HA cluster فيُضاف بعنوانه الافتراضي (Virtual IP). ويوصى بربط كل Backup Server بـ EM **واحد** فقط.

**الأدوار ونطاقات الاستعادة:**

| الدور | الصلاحية |
|---|---|
| **Portal Administrator** | كل شيء؛ افتراضياً Administrators المحليون على EM Server ومن ثبّته |
| **Portal User** | نطاق استعادة + اللوحات والـ Jobs والتقارير + Quick Backup |
| **Restore Operator** | نطاق استعادة فقط |

لكل دور **Restore scope** (أي VMs أو أجهزة يستعيد منها) و**Allowed operations** (استعادة ملفات، تنزيل، عناصر تطبيقات...)، والنطاقات المخصصة تتطلب إصدار Enterprise Plus. والحسابات مستخدمون أو مجموعات أو هويات خارجية عبر SAML. و**Self-Service File Restore Portal** على المسار `/selfrestore` يتيح لمستخدمي الـ Domain الذين هم Administrators محليون على أجهزة Windows أن يستعيدوا ملفات أجهزتهم بأنفسهم (ميزة Enterprise Plus). وكل استعادة عبر EM تُسجل في التدقيق.

**التقارير والـ License.** لوحة مجمعة، وإحصائيات الـ Jobs والـ Policies، و**تقارير تدقيق** (CSV بعمليات المستخدمين لكل Backup Server). والـ License يُثبت أو يُحدث مرة في EM فيُوزع على الـ Backup Servers المرتبطة، مع تقارير استخدام شهرية للـ Licenses المؤجرة.

**إدارة المفاتيح واسترداد كلمات المرور (Password loss protection).** من *Configuration → Settings → Key Management → Enable encryption password loss protection*. يحمل EM **Enterprise Manager keyset**: المفتاح العام يُرسل إلى الـ Backup Servers المرتبطة فتشفر به مفاتيح التخزين وتضمّنها في الـ Backups المشفرة، والمفتاح الخاص يبقى في EM. أنشئ Keysets جديدة دورياً و**فعّلها**، واضبط مدة الاحتفاظ بالقديمة، و**صدّرها إلى ملف PEM** واحفظه في خزنة غير متصلة. وتدفق الاسترداد:

1. على الـ Backup Server: معالج **Encryption Key Restore** (يبدأ من الـ Backup المشفر حين تكون كلمة المرور مجهولة) ينشئ **طلباً (Request)**.
2. في EM: *Key Management → Password Recovery*، تلصق الطلب، فيفك EM مفاتيح التخزين بمفتاحه الخاص ويعيد **استجابة (Response)**.
3. تلصق الاستجابة في المعالج على الـ Backup Server الطالب فقط، فيفتح الـ Backup.

الشروط: أن يكون الـ Backup قد أُنشئ **بعد** ربط الـ Server بـ EM مع تفعيل الحماية، وأن يحتفظ EM بالـ Keyset المطابق (إزالة الـ Backup Server من EM تحذف مفتاحه العام، وقاعدة EM جديدة بلا استيراد الـ Keyset لا تفيد)، وأن يكون الـ License مدفوعاً (لا Community Edition).

```mermaid
sequenceDiagram
    participant OP as مشغل على VBR01
    participant VBR as VBR01
    participant EM as Enterprise Manager EM01
    OP->>VBR: Encryption Key Restore (كلمة المرور مجهولة)
    VBR-->>OP: Request
    OP->>EM: Key Management → Password Recovery + Request
    EM->>EM: فك مفاتيح التخزين بالمفتاح الخاص للـ Keyset
    EM-->>OP: Response
    OP->>VBR: لصق الـ Response
    VBR-->>OP: الـ Backup مفتوح للاستعادة
```

#### مثال عملي

ننشر EM على `EM01` (Windows Server عضو في Domain الإدارة)، ونربط `VBR01` و`VBRDR01`، ونفوض الاستعادة. بعد التثبيت نفتح `https://em01.corp.example.com:9443`، ثم:

- *Configuration → Backup Servers → Add*: `vbr01` و`vbrdr01` بحساب له دور Backup Administrator.
- *Configuration → Roles*: مجموعة `CORP\HelpDesk-L2` بدور **Restore Operator** بنطاق VMs قسم الموارد البشرية، وعمليات مسموحة: استعادة ملفات وتنزيلها فقط.
- *Key Management*: تفعيل Password loss protection، وإنشاء Keyset جديد وتفعيله، وتصديره إلى PEM.

ثم نختبر سيناريو فقد كلمة المرور على VM مختبر: ننشئ Job مشفراً بكلمة نتعمد «نسيانها»، ونستورد الـ Backup على Server آخر مرتبط، ونجري تدفق Request/Response، ونقيس الزمن.

```powershell
# التحقق من المنافذ من EM01 إلى الـ Backup Servers
'vbr01.corp.example.com','vbrdr01.corp.example.com' | ForEach-Object {
  foreach ($p in 9392, 443) { Test-NetConnection $_ -Port $p | Select-Object ComputerName, RemotePort, TcpTestSucceeded } }
```

```text
ComputerName               TcpTestSucceeded     (representative)
------------               ----------------
vbr01.corp.example.com     True
vbrdr01.corp.example.com   True
```

#### الأخطاء الشائعة

- ترقية الـ Backup Servers قبل EM، فيصبح EM أقدم ويُرفض الربط.
- تفعيل Password loss protection بعد إنشاء الـ Backups المشفرة، وتوقع أنها مشمولة؛ الحماية تشمل ما يُنشأ بعد التفعيل فقط.
- إعادة بناء EM بقاعدة جديدة دون استيراد الـ Keysets المصدرة، فتضيع القدرة على الاسترداد.
- ربط Backup Server بأكثر من EM واحد.
- منح Help Desk دور Portal User بلا نطاق محدد فيرى كل الـ VMs.

#### استكشاف الأعطال

- **فشل إضافة Backup Server:** الـ Port 9392 (للـ Servers على Windows) أو 443 مغلق، أو المصادقة (Kerberos لا يعمل لعدم صحة SPN أو DNS أو الوقت)، أو الإصدار أقدم من المدعوم، أو EM على Linux والـ Server غير منضم إلى Domain.
- **البحث في الملفات لا يجد شيئاً:** الفهرسة غير مفعلة في الـ Job، أو لم تكتمل الفهرسة بعد.
- **Password Recovery يرفض الطلب:** الـ Backup أُنشئ قبل تفعيل الحماية، أو الـ Keyset المستخدم حُذف أو انتهت مدته، أو الـ Response يُلصق على Server غير الطالب.
- **مستخدم الـ Self-Service Portal لا يرى جهازه:** يجب أن يكون Administrator محلياً على الجهاز، وأن يكون الجهاز Windows ضمن Backup مفهرس، والميزة تتطلب Enterprise Plus.
- **تقارير التدقيق ناقصة:** تأكد من ربط كل Backup Servers واكتمال المزامنة.

#### نقاط مهمة للامتحان

- EM **يوحّد عدة Backup Servers**: لوحة، وتحكم بالـ Jobs، وتقارير، وLicense، واستعادة مفوضة، و**إدارة المفاتيح**.
- النشر: Windows (IIS، **9443**) أو ضمن **Veeam Software Appliance**؛ وإصدار EM **مساوٍ أو أحدث** من الـ Backup Servers.
- الأدوار: **Portal Administrator** و**Portal User** و**Restore Operator**، مع **Restore scope**، والنطاقات المخصصة والـ **Self-Service File Restore Portal** تتطلب **Enterprise Plus**.
- **Password loss protection**: Keyset، وRequest من **Encryption Key Restore**، وResponse من EM للـ Server الطالب فقط؛ ويشمل الـ Backups المنشأة **بعد** التفعيل.
- صدّر الـ Keysets إلى **PEM** واحفظها خارج النظام.

#### أسئلة مراجعة

1. ما الشرط في الإصدارات لربط Backup Server بـ EM؟
   <details><summary>الإجابة</summary>أن يكون إصدار EM مساوياً لإصدار الـ Backup Server أو أحدث منه، وفي v13 يدعم Backup Servers من v12.3 فما فوق.</details>
2. نسي مسؤول كلمة مرور Job مشفر أُنشئ قبل سنة، وEM مرتبط منذ سنتين مع تفعيل الحماية. كيف يستعيد؟
   <details><summary>الإجابة</summary>يبدأ Encryption Key Restore على الـ Backup Server فيحصل على Request، ويلصقه في EM تحت Key Management → Password Recovery، فيحصل على Response يلصقه في المعالج، فيُفتح الـ Backup. ينجح لأن الـ Backup أُنشئ بعد التفعيل والـ Keyset ما زال موجوداً.</details>
3. ما الفرق بين Portal User وRestore Operator في EM؟
   <details><summary>الإجابة</summary>كلاهما مقيد بنطاق استعادة، لكن Portal User يرى أيضاً اللوحات والـ Jobs والتقارير ويمكنه Quick Backup، بينما Restore Operator يستعيد فقط ضمن نطاقه.</details>
4. لماذا يجب تصدير الـ Keyset إلى ملف PEM؟
   <details><summary>الإجابة</summary>لأن فقدان EM Server أو قاعدة بياناته يفقد المفتاح الخاص، فلا يمكن استرداد كلمات المرور. الملف المصدر يسمح باستيراد الـ Keyset إلى EM جديد، ويجب حفظه في خزنة غير متصلة.</details>
5. من يستطيع استخدام Self-Service File Restore Portal؟
   <details><summary>الإجابة</summary>مستخدمو الـ Domain الذين هم Administrators محليون على أجهزة Windows محمية ومفهرسة، لاستعادة ملفات تلك الأجهزة فقط، والميزة متاحة في إصدار Enterprise Plus.</details>
6. ما قيد EM المنشور على Linux في ربط الـ Backup Servers؟
   <details><summary>الإجابة</summary>يشترط أن تكون Backup Servers بنظام Windows منضمة إلى Domain (مصادقة Kerberos)، ولا يشترط ذلك لـ Backup Servers على الجهاز البرمجي (Linux)؛ بينما EM على Windows يستخدم Kerberos ويمكنه الرجوع إلى NTLM.</details>

#### اللابات وبنك الأسئلة

- [Lab 04-02: Restore Basics — Delegate File Restores through Enterprise Manager](../../../veeam/04-restore-and-recovery-verification/labs/vbr-lab-04-02-restore-basics-content-scan-and-enterprise-manager/README.md) — المستوى الأساسي.
- [Lab 06-02: Enterprise Manager Operations — Password Loss Protection, Keyset Lifecycle, Roles, Audit Reports](../../../veeam/06-security-monitoring-and-automation/labs/vbr-lab-06-02-enterprise-manager-keys-and-veeam-one-alerting/README.md) — المستوى المتوسط.
- [Lab 06-03: Ransomware and Lost-Key Incident Drill — Enterprise Manager Key Recovery](../../../veeam/06-security-monitoring-and-automation/labs/vbr-lab-06-03-ransomware-and-key-loss-incident-drill/README.md) — المستوى المتقدم.
- الوحدتان النظريتان: [وحدة 06](../../../veeam/06-security-monitoring-and-automation/README.md) (القسم 7) و[وحدة 04](../../../veeam/04-restore-and-recovery-verification/README.md) (القسم 6).
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/veeam-vmce-plus/1.15.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).

<a id="topic-1.16"></a>
### 1.16 إجراءات استكشاف الأعطال الأساسية والعمل مع الدعم الفني (Explain how to perform basic troubleshooting procedures and how to work with support)

#### الشرح

**منهجية قبل الأدوات.** أكثر وقت يضيع في استكشاف أعطال الـ Backup يضيع في التخمين. اتبع ترتيباً ثابتاً:

1. **حدد العَرَض بدقة:** أي Job؟ أي VM أو قرص؟ منذ متى؟ هل يتكرر؟ ما رسالة الخطأ الحرفية؟
2. **ما الذي تغير؟** تحديث للـ Hypervisor أو الـ Guest أو VBR، أو كلمة مرور، أو قاعدة Firewall، أو شهادة، أو مساحة.
3. **حدد المرحلة:** هل الفشل في الإعداد (الاتصال بالـ Host)، أم في معالجة الـ Guest (VSS)، أم في الـ Snapshot أو الـ Checkpoint، أم في نقل البيانات، أم في الكتابة إلى الـ Repository، أم في الـ Retention والدمج؟
4. **اقرأ السجل** المرتبط بتلك المرحلة.
5. **غيّر متغيراً واحداً** ثم أعد الاختبار.
6. **وثّق** الحل في قاعدة معرفة الفريق.

**مصادر المعلومات:**

| المصدر | المكان | ما تجده |
|---|---|---|
| تفاصيل الـ Session | الـ Console → History أو الـ Job → Statistics | الخطوة الفاشلة، والرسالة، والـ Bottleneck |
| سجلات الـ Backup Server (Windows) | `%ProgramData%\Veeam\Backup` (مجلد لكل Job، وسجل الخدمة `Svc.VeeamBackup.log`) | التفاصيل الكاملة لكل مهمة |
| سجلات مكونات Linux | `/var/log/VeeamBackup/` | سجلات الـ Data Mover والـ Repository |
| سجلات الـ Guest | داخل الـ VM في مجلد سجلات Veeam | فشل VSS أو الـ AAP |
| سجل أحداث Windows | سجل **Veeam Backup** وسجلات VSS وHyper-V | أحداث الخدمات وأخطاء VSS |
| الجهاز البرمجي | *Host Management → Logs and Services → Logs* | الـ Support bundle |

**جمع السجلات للدعم.** من الـ Console معالج **Export Logs** (*Help → Support Information*): تختار النطاق (Jobs معينة، أو مكونات معينة، أو كل البنية) والفترة الزمنية، فيجمع الملفات من كل المكونات المعنية في أرشيف واحد. وعلى الجهاز البرمجي تُنشأ **Support bundle** من Host Management. اجمع السجلات **فور** حدوث المشكلة وبفترة تغطيها، فالسجلات القديمة تُدوّر.

**أعطال شائعة وأسبابها:**

| العَرَض | السبب المرجح | الفحص |
|---|---|---|
| فشل إضافة Server | الـ Ports 445/135/6160/6162، أو الاعتماد، أو DNS | `Test-NetConnection`، وعضوية Administrators، وقيود UAC عن بعد |
| Job عالق في «Waiting for resources» | مهام الـ Proxy أو الـ Repository ممتلئة | حدود المهام والجداول المتزاحمة |
| فشل VSS أو الـ AAP | الاعتماد، أو خدمة VSS معطلة، أو كاتب (Writer) في حالة خطأ | `vssadmin list writers` داخل الـ Guest |
| فشل الـ Checkpoint أو الـ Snapshot | Integration Services، أو مساحة الـ Storage، أو Snapshot يتيم | إدارة الـ Hypervisor |
| بطء شديد | الـ Bottleneck | إحصائيات الـ Session |
| Repository ممتلئ | Retention أكبر من السعة، أو سلاسل لا تُحذف لأن الـ Immutability لم تنتهِ | تقرير السعة في Veeam ONE |
| فشل نقل البيانات بعد تثبيت ناجح | نطاق 2500–3300 مغلق | Firewall الـ Hosts والشبكة |

**العمل مع الدعم الفني.** قبل فتح الحالة: تأكد من وجود عقد دعم ساري (Community Edition تحصل على دعم بأفضل جهد)، وابحث في **قاعدة المعرفة (KB)** وفي منتديات Veeam، وحدد رقم البناء (Build) الدقيق. عند فتح الحالة عبر الـ Customer Portal في my.veeam.com: اختر المنتج والإصدار، و**الشدة (Severity)** المناسبة لأثر المشكلة على الأعمال (الأعلى لتوقف الإنتاج الحرج أو تعذر الاستعادة، والأدنى للأسئلة والطلبات)، واكتب وصفاً واضحاً: ماذا حدث، ومتى، وما الذي جربته، وما الذي تغير، وأرفق السجلات المصدرة. ثم احتفظ برقم الحالة واذكره في كل تواصل، ولا تغير البيئة كثيراً أثناء التحقيق دون إبلاغ المهندس. وقبل تطبيق أي إصلاح خاص (Private fix) تأكد من توافقه مع البناء.

```mermaid
flowchart TD
    A["Job فشل أو بطيء"] --> B["اقرأ الجلسة: الخطوة والرسالة"]
    B --> C{"ما المرحلة؟"}
    C -- "اتصال" --> N["DNS / المنافذ / الاعتماد"]
    C -- "Guest" --> G["VSS / AAP / Guest interaction proxy"]
    C -- "Snapshot" --> S["Hypervisor / Storage"]
    C -- "نقل / كتابة" --> T["Bottleneck / Repository / 2500-3300"]
    N --> K{"حُلّت؟"}
    G --> K
    S --> K
    T --> K
    K -- "لا" --> L["KB + Export Logs<br/>ثم حالة دعم بشدة مناسبة"]
    K -- "نعم" --> D["وثّق الحل"]
```

#### مثال عملي

`BJ-HV-DAILY` فشل لـ `SQL01` فقط برسالة «Failed to prepare guest for hot backup». نطبق المنهجية: العَرَض محدد بـ VM واحدة منذ أمس؛ وما تغير هو تحديث SQL Server تراكمي. المرحلة: معالجة الـ Guest. داخل `SQL01`:

```powershell
vssadmin list writers | Select-String -Pattern 'Writer name|State|Last error' -Context 0,0
Get-Service SQLWriter, VSS | Select-Object Name, Status
```

```text
Writer name: 'SqlServerWriter'      (representative)
   State: [8] Failed
   Last error: Retryable error
```

إعادة تشغيل خدمة `SQLWriter` في نافذة مناسبة تعيد الكاتب إلى Stable، ويعاد الـ Job بنجاح. ولو لم ينجح لجمعنا السجلات:

```powershell
# على الـ Backup Server بنظام Windows: موقع سجلات الـ Job
Get-ChildItem "$env:ProgramData\Veeam\Backup\BJ-HV-DAILY" | Sort-Object LastWriteTime -Descending | Select-Object -First 5 Name, LastWriteTime
```

ثم Export Logs للـ Job والفترة من أمس، وفتح حالة بشدة متوسطة لأن الإنتاج يعمل والـ Backup فقط متأثر لـ VM واحدة، مع وصف: البناء، والرسالة، ونتيجة `vssadmin`، وما جربناه.

#### الأخطاء الشائعة

- إعادة تشغيل الـ Backup Server أو الخدمات أولاً «لعلها تنحل»، فتضيع حالة الخطأ وقد تُدوّر السجلات.
- تغيير عدة إعدادات معاً، فلا تعرف أيها أصلح المشكلة أو أيها أحدث مشكلة جديدة.
- فتح حالة دعم بلا سجلات أو بسجلات لا تغطي وقت الحادثة.
- اختيار أعلى شدة لكل حالة، أو أدناها لحالة تمنع الاستعادة.
- تجاهل قاعدة المعرفة، مع أن كثيراً من الأعطال الشائعة موثقة بحلولها.

#### استكشاف الأعطال

- **Export Logs يفشل في جمع سجلات مكون:** المكون غير متاح أو الـ Ports مغلقة؛ اجمع سجلاته يدوياً من مجلده.
- **الـ Console لا يتصل:** الـ Port 443 في v13 (9392 في v12)، وخدمة Veeam Backup Service، وتطابق إصدار الـ Console مع الـ Server.
- **الـ Repository يظهر «Unavailable»:** خدمة الـ Data Mover، أو الشهادة على مكونات Linux، أو الـ Gateway لمخازن SMB.
- **Job يفشل بعد تحديث VBR:** راجع ملاحظات الإصدار (Release Notes) والمكونات التي تحتاج تحديثاً (Agents وPlug-ins والـ Proxies)، ونفذ *Upgrade* للمكونات من الـ Console.
- **لا تعرف البناء:** *Help → About* في الـ Console، أو Host Management في الجهاز البرمجي.

#### نقاط مهمة للامتحان

- السجلات على Windows في **`%ProgramData%\Veeam\Backup`**، وعلى Linux في **`/var/log/VeeamBackup/`**.
- **Export Logs** في الـ Console يجمع سجلات Jobs أو مكونات أو البنية كاملة لفترة محددة، و**Support bundle** من Host Management في الجهاز البرمجي.
- ابدأ بـ **تفاصيل الـ Session** و**Bottleneck** ثم السجل المرتبط بالمرحلة الفاشلة.
- حالة الدعم: عقد ساري، و**Severity** مناسبة لأثر الأعمال، ووصف دقيق، و**سجلات** تغطي وقت الحادثة، ورقم **Build**.
- فشل الـ AAP يُفحص داخل الـ Guest بـ **`vssadmin list writers`**.

#### أسئلة مراجعة

1. ما أول ثلاث خطوات تتبعها حين يفشل Job لـ VM واحدة؟
   <details><summary>الإجابة</summary>تحديد العَرَض بدقة (الرسالة والـ VM والتوقيت)، ثم سؤال ما الذي تغير مؤخراً، ثم تحديد المرحلة الفاشلة من تفاصيل الـ Session وقراءة السجل المرتبط بها.</details>
2. أين تجد سجلات Job باسم `BJ-SQL` على Backup Server بنظام Windows؟
   <details><summary>الإجابة</summary>في مجلد باسم الـ Job تحت `%ProgramData%\Veeam\Backup`، إضافة إلى سجلات الخدمة في المجلد نفسه.</details>
3. كيف تجمع السجلات لحالة دعم تتعلق بـ Job يكتب إلى Repository على Linux؟
   <details><summary>الإجابة</summary>بمعالج Export Logs في الـ Console مع اختيار الـ Job (أو المكونات المعنية) والفترة الزمنية التي تغطي الفشل؛ يجمع سجلات الـ Backup Server والـ Proxy والـ Repository. وإن تعذر، تُجمع سجلات `/var/log/VeeamBackup/` يدوياً.</details>
4. ما الشدة المناسبة لحالة «لا نستطيع استعادة قاعدة الإنتاج المتوقفة»؟
   <details><summary>الإجابة</summary>أعلى شدة (حرجة)، لأن الإنتاج متوقف والاستعادة متعذرة. أما فشل Backup ليلي لـ VM غير حرجة مع عمل الإنتاج فشدة أقل.</details>
5. رسالة «Failed to prepare guest for hot backup». أين تبحث؟
   <details><summary>الإجابة</summary>في معالجة الـ Guest: الاعتماد وصلاحياته، والوصول الشبكي أو PowerShell Direct، وخدمة VSS وحالة الكتّاب بـ `vssadmin list writers`، وسجلات Veeam داخل الـ Guest.</details>
6. لماذا لا يُنصح بإعادة تشغيل الخدمات فور ظهور الخطأ؟
   <details><summary>الإجابة</summary>لأن ذلك قد يمحو حالة الخطأ التي تحتاجها للتشخيص، وقد يخفي المشكلة مؤقتاً لتعود لاحقاً، وقد يؤثر على Jobs أخرى تعمل. الأفضل جمع المعلومات أولاً ثم التغيير المدروس.</details>

#### اللابات وبنك الأسئلة

- [Lab 01-01: Deploy a Veeam Backup Server — Verify Ports and Services](../../../veeam/01-architecture-and-deployment/labs/vbr-lab-01-01-deploy-backup-server/README.md) — المستوى الأساسي.
- [Lab 01-03: Operate the Veeam Appliances — Support Bundles and Fault Scenarios](../../../veeam/01-architecture-and-deployment/labs/vbr-lab-01-03-appliance-operations-and-support/README.md) — المستوى المتوسط.
- [Lab 01-04: Backup Server Loss Drill](../../../veeam/01-architecture-and-deployment/labs/vbr-lab-01-04-backup-server-loss-drill/README.md) — المستوى المتقدم.
- [Lab 03-04: File Server Recovery Drill](../../../veeam/03-backup-jobs-and-agents/labs/vbr-lab-03-04-agent-and-file-share-recovery-drill/README.md) — المستوى المتقدم.
- [Lab 04-03: Oracle Recovery Drill — Metadata Recovery on a Hardened Repository](../../../veeam/04-restore-and-recovery-verification/labs/vbr-lab-04-03-oracle-recovery-drill/README.md) — المستوى المتقدم.
- الوحدة النظرية: [وحدة 01: Architecture and Deployment](../../../veeam/01-architecture-and-deployment/README.md) (قسم Troubleshooting).
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/veeam-vmce-plus/1.16.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).
