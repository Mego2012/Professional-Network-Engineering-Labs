## الفصل 7 — المراقبة واستكشاف الأعطال (Monitor and troubleshoot Windows Server environments)

هذا الفصل هو الأثقل في المخطط بعد فصل AD DS، لأنه يختبر ما يفعله المسؤول يومياً: أن يعرف حال خوادمه قبل أن يشتكي المستخدمون، وأن يصل إلى سبب العطل بسرعة ومنهجية عندما يقع. ينقسم الفصل إلى ثلاثة أهداف. الهدف 7.1 عن **المراقبة** بأدوات Windows Server المدمجة (Performance Monitor ومجموعات جامعي البيانات وسجلات الأحداث وSystem Insights وWindows Admin Center) وبخدمات Azure (قواعد جمع البيانات في Azure Monitor والتنبيهات وVM Insights). والهدف 7.2 عن **استكشاف أعطال الـ Server** نفسه: الاتصال الشبكي وحل الأسماء وWindows Update وخدمة الوقت والأداء وامتدادات الـ VMs وAzure Arc والتشفير والتخزين. والهدف 7.3 عن **استكشاف أعطال Active Directory**: سلة المحذوفات ووضع استعادة خدمات الدليل وSYSVOL والـ Replication والمصادقة والقناة الآمنة.

الفكرة الجامعة للفصل منهجية واحدة تتكرر في كل قسم: حدد الأعراض ونطاقها، واجمع الأدلة (عدادات أداء، أحداث، سجلات Agent، مخرجات أوامر تشخيص)، وافترض سبباً واحداً واختبره، ثم أصلح ووثّق وأضف مراقبة تكشف تكرار المشكلة مبكراً. لذلك ستجد أن أقسام المراقبة (7.1) تغذي أقسام استكشاف الأعطال (7.2 و7.3): خط الأساس الذي تبنيه في Performance Monitor هو ما تقارن به عند شكوى البطء، والتنبيه الذي تنشئه في Azure Monitor هو ما يخبرك بتوقف الـ Replication أو امتلاء القرص قبل أن يتحول إلى انقطاع.

<a id="topic-7.1.a"></a>
### 7.1.a — المراقبة باستخدام Performance Monitor (Monitor by using Performance Monitor)

#### الشرح

تحت الهدف 7.1 (المراقبة بأدوات Windows Server وخدمات Azure)، **مراقب الأداء (Performance Monitor)** هو الأداة المدمجة في كل إصدار من Windows Server لقراءة **عدادات الأداء (Performance counters)** لحظياً أو تسجيلها لتحليلها لاحقاً. يُفتح بالأمر `perfmon.exe` أو من *Server Manager* ← *Tools* ← *Performance Monitor*، ويتكون من ثلاث عقد: **Monitoring Tools ← Performance Monitor** للعرض الحي، و**Data Collector Sets** للتسجيل (الموضوع 7.1.b)، و**Reports** لعرض تقارير ما سُجل.

**بنية العداد:** كل عداد له مسار بالصيغة `\\Computer\Object(Instance)\Counter`. **الكائن (Object)** هو المورد، مثل `Processor` أو `Memory` أو `LogicalDisk` أو `Network Interface`. و**المثيل (Instance)** نسخة محددة منه، مثل المعالج `0` أو القرص `C:` أو `_Total` للمجموع. و**العداد (Counter)** هو القياس نفسه، مثل `% Processor Time`. عند إضافة عداد من نافذة *Add Counters* تختار الحاسوب (المحلي أو بعيد)، ثم الكائن، ثم العدادات والمثيلات، ويمكن تفعيل *Show description* لقراءة شرح كل عداد.

**طرق العرض:** ثلاث طرق يُبدَّل بينها بزر في شريط الأدوات أو بـ Ctrl+G: **الخط (Line)** وهو الافتراضي ويرسم القيم عبر الزمن، و**الأعمدة (Histogram bar)** للمقارنة السريعة بين مثيلات كثيرة، و**التقرير (Report)** الذي يعرض القيمة الحالية نصاً وهو الأنسب مع عشرات العدادات. في العرض الحي تكون فترة أخذ العينات (Sample interval) الافتراضية ثانية واحدة، ويعرض الرسم آخر 100 عينة، وتُغيّر من *Properties* ← *General*. ويمكن تغيير الـ Scale لكل عداد حتى تظهر عدادات ذات مدى مختلف على الرسم نفسه، وتمييز عداد بـ Ctrl+H.

**المراقبة عن بعد:** يكفي كتابة اسم الـ Server في *Select counters from computer*. يحتاج ذلك أن يكون الحساب عضواً في المجموعة المحلية **Performance Monitor Users** (للقراءة الحية) أو **Performance Log Users** (لإنشاء السجلات)، أو مسؤولاً، وأن تسمح قواعد الـ Firewall على الـ Server الهدف بالاتصال؛ وفي كثير من البيئات تلزم خدمة Remote Registry على الـ Server الهدف للقراءة الحية عن بعد.

**خط الأساس (Baseline):** لا معنى لرقم واحد دون مقارنة. خط الأساس تسجيل لعدادات الـ Server في ظروف عمله الطبيعية (أيام عمل وساعات ذروة ونهاية أسبوع)، يُحفظ ثم يُقارن به عند أي شكوى. ويُعاد بعد كل تغيير كبير (ترقية Hardware، دور جديد، ترحيل حمل). المراقبة الحية تجيب عن «ماذا يحدث الآن؟»، وخط الأساس يجيب عن «هل هذا طبيعي لهذا الـ Server؟».

**العدادات الأساسية وحدودها الإرشادية** (قيم إرشادية شائعة في الصناعة وليست حدوداً رسمية، والأهم هو الاستمرار والمقارنة بخط الأساس):

| المورد | العداد | ما يدل عليه | قيمة تستحق التحقيق (إرشادية) |
|---|---|---|---|
| المعالج | `\Processor(_Total)\% Processor Time` | نسبة انشغال المعالجات | فوق 80–85% بشكل مستمر |
| المعالج | `\System\Processor Queue Length` | خيوط تنتظر المعالج | أكثر من 2 لكل نواة بشكل مستمر |
| الذاكرة | `\Memory\Available MBytes` | الذاكرة المتاحة فوراً | أقل من نحو 10% من الذاكرة الكلية |
| الذاكرة | `\Memory\Pages/sec` | قراءة وكتابة صفحات من القرص لحل أخطاء الصفحات | ارتفاع مستمر مع انخفاض الذاكرة المتاحة |
| الذاكرة | `\Memory\% Committed Bytes In Use` | نسبة الالتزام إلى الحد | فوق 80% بشكل مستمر |
| القرص | `\LogicalDisk(*)\Avg. Disk sec/Read` و`Avg. Disk sec/Write` | الـ Latency | فوق 0.020 ثانية (20 ms) بشكل مستمر |
| القرص | `\LogicalDisk(*)\Current Disk Queue Length` | طلبات تنتظر القرص | ارتفاع مستمر مع زمن استجابة مرتفع |
| القرص | `\LogicalDisk(*)\% Free Space` | المساحة الحرة | أقل من 10–15% |
| الشبكة | `\Network Interface(*)\Bytes Total/sec` | الحركة الكلية | فوق 70% من `Current Bandwidth` |
| الشبكة | `\Network Interface(*)\Output Queue Length` | Packets تنتظر الإرسال | أكثر من 2 بشكل مستمر |

لاحظ أن `Avg. Disk sec/Read` يُعرض بالثواني وليس بالميلي ثانية، فالقيمة 0.025 تعني 25 ms. ولاحظ أن `Current Bandwidth` بالبت في الثانية بينما `Bytes Total/sec` بالبايت، فاضرب في 8 قبل حساب النسبة.

**داخل الـ VMs:** عداد `% Processor Time` داخل ضيف Hyper-V يقيس المعالجات الافتراضية فقط ولا يرى تنافس الـ Host. على الـ Host استخدم عدادات `Hyper-V Hypervisor Logical Processor` و`Hyper-V Hypervisor Virtual Processor` لمعرفة الحمل الحقيقي.

**بدائل الـ CLI:** `Get-Counter` في PowerShell يقرأ العدادات محلياً وعن بعد (`-ComputerName`) مع `-SampleInterval` و`-MaxSamples` أو `-Continuous`، و`Export-Counter` يحفظ النتائج بصيغة `.blg` أو `.csv` (في Windows PowerShell 5.1)، و`typeperf` يطبع القيم في نافذة الأوامر، و`relog` يحوّل ملفات `.blg` إلى CSV أو يقتطع منها فترة زمنية. ومن المفيد أيضاً **Resource Monitor** (`resmon.exe`) الذي يربط استهلاك المعالج والقرص والشبكة بالعملية والملف والـ Port.

```mermaid
flowchart LR
    A["شكوى أو مراجعة دورية"] --> B["Performance Monitor<br/>عرض حي: Line / Report"]
    B --> C{"القيم مقارنة بخط الأساس"}
    C -- "طبيعية" --> D["توثيق وإغلاق"]
    C -- "غير طبيعية" --> E["تحديد المورد: CPU / Memory / Disk / Network"]
    E --> F["Resource Monitor لتحديد العملية"]
    E --> G["Data Collector Set لتسجيل أطول (7.1.b)"]
```

#### مثال عملي

الـ File Server `FS01.corp.example.com` يشتكي مستخدموه من البطء بعد الظهر. نقرأ أربعة عدادات عشر مرات بفاصل 5 ثوانٍ من محطة الإدارة:

```powershell
$counters = '\Processor(_Total)\% Processor Time',
            '\Memory\Available MBytes',
            '\LogicalDisk(D:)\Avg. Disk sec/Read',
            '\Network Interface(*)\Bytes Total/sec'
$data = Get-Counter -ComputerName FS01 -Counter $counters -SampleInterval 5 -MaxSamples 10
$data.CounterSamples | Group-Object Path |
    Select-Object Name, @{n='Avg';e={[math]::Round(($_.Group | Measure-Object CookedValue -Average).Average,3)}}
```

```text
Name                                                             Avg
----                                                             ---
\\fs01\processor(_total)\% processor time                      22.41
\\fs01\memory\available mbytes                                5120
\\fs01\logicaldisk(d:)\avg. disk sec/read                      0.034
\\fs01\network interface(microsoft hyper-v network adapter)\bytes total/sec  41250000
```

مخرجات تمثيلية. القراءة: المعالج والذاكرة مريحان، لكن زمن القراءة على `D:` يبلغ 0.034 ثانية أي 34 ms، وهو فوق الحد الإرشادي 20 ms. والشبكة: 41,250,000 بايت/ث × 8 = 330 Mbps، أي 33% من بطاقة 1 Gbps، فهي ليست الاختناق. الاستنتاج المبدئي: اختناق في القرص، والخطوة التالية تسجيل أطول بمجموعة جامعي بيانات وفتح *Resource Monitor* ← *Disk* لمعرفة العملية والملفات الأعلى نشاطاً.

لحفظ Snapshot للمقارنة لاحقاً (Windows PowerShell 5.1):

```powershell
Get-Counter -ComputerName FS01 -Counter $counters -SampleInterval 15 -MaxSamples 240 |
    Export-Counter -Path C:\PerfLogs\FS01-baseline.blg -FileFormat BLG
relog C:\PerfLogs\FS01-baseline.blg -f CSV -o C:\PerfLogs\FS01-baseline.csv
```

240 عينة × 15 ثانية = 3600 ثانية، أي ساعة واحدة من البيانات.

#### الأخطاء الشائعة

- الحكم من قمة لحظية: المعالج يصل إلى 100% لثوانٍ في الحالة الطبيعية؛ المهم الاستمرار.
- قراءة `Avg. Disk sec/Read` كأنها ميلي ثانية، فتبدو القيمة 0.034 «صفراً تقريباً».
- مقارنة `Bytes Total/sec` بـ `Current Bandwidth` دون التحويل من بايت إلى بت.
- الاعتماد على `% Processor Time` داخل VM للحكم على ضغط الـ Host.
- غياب خط الأساس، فلا يُعرف هل القيمة الحالية طبيعية لهذا الـ Server أم لا.
- ترك العرض الحي مفتوحاً لساعات بفاصل ثانية واحدة بدلاً من مجموعة جامعي بيانات تسجل إلى ملف.

#### استكشاف الأعطال

1. **لا تظهر عدادات الـ Server البعيد أو رسالة رفض الوصول:** تحقق من عضوية الحساب في Performance Monitor Users أو Administrators، ومن قواعد الـ Firewall، ومن خدمة Remote Registry على الهدف.
2. **عدادات مفقودة أو تظهر أرقاماً بدل الأسماء:** قد تكون مكتبة العدادات تالفة؛ يعيد الأمر `lodctr /R` من نافذة أوامر مرفوعة الصلاحيات بناءها من ملفات النظام، ثم `winmgmt /resyncperf` لمزامنة WMI.
3. **عداد لتطبيق محدد غير موجود:** عدادات الأدوار والتطبيقات (مثل SQL Server وIIS) تُسجل عند تثبيتها؛ أعد تسجيلها حسب وثائق التطبيق.
4. **قيم غير منطقية داخل VM:** قارن بعدادات Hyper-V على الـ Host.
5. **`Get-Counter` يفشل عن بعد:** جرّب `Test-NetConnection FS01 -Port 445` و`135` للتحقق من الوصول، ثم الصلاحيات.

#### نقاط مهمة للامتحان

- صيغة مسار العداد `\\Computer\Object(Instance)\Counter`، و`_Total` مثيل المجموع.
- طرق العرض: Line (افتراضي) وHistogram bar وReport؛ العينة الافتراضية ثانية واحدة.
- المجموعتان المحليتان: Performance Monitor Users للقراءة، وPerformance Log Users للتسجيل وإنشاء مجموعات جامعي البيانات.
- عدادات الاختناق: `% Processor Time` و`Processor Queue Length` و`Available MBytes` و`Pages/sec` و`Avg. Disk sec/Read|Write` و`Output Queue Length`.
- `Get-Counter` و`Export-Counter` و`typeperf` و`relog` بدائل الـ CLI، و`lodctr /R` لإصلاح العدادات.
- خط الأساس شرط لتفسير أي قيمة.

#### أسئلة مراجعة

1. يظهر `\LogicalDisk(E:)\Avg. Disk sec/Write` بقيمة 0.045 بشكل مستمر. هل هذا طبيعي؟
   <details><summary>الإجابة</summary>لا. القيمة بالثواني، أي 45 ms، وهي أعلى بكثير من الحد الإرشادي الشائع نحو 20 ms. يشير ذلك إلى اختناق في التخزين يحتاج تحقيقاً في العملية المسببة أو في طبقة التخزين.</details>
2. مساعد في فريق الدعم يحتاج أن يرى عدادات Servers الإنتاج حياً دون أن يكون مسؤولاً. ما أقل صلاحية تكفي؟
   <details><summary>الإجابة</summary>عضوية المجموعة المحلية Performance Monitor Users على الـ Servers (ويمكن توزيعها بـ Restricted Groups أو تفضيلات GPO)، مع السماح بالاتصال في الـ Firewall.</details>
3. بطاقة شبكة 10 Gbps والعداد `Bytes Total/sec` يبلغ 250,000,000. ما نسبة الاستخدام؟
   <details><summary>الإجابة</summary>250,000,000 × 8 = 2,000,000,000 bit/s = 2 Gbps، أي 20% من 10 Gbps. الشبكة ليست الاختناق.</details>
4. مسؤول يرى `% Processor Time` داخل VM عند 40% لكن التطبيق بطيء وHyper-V Host مزدحم. ماذا يقيس؟
   <details><summary>الإجابة</summary>عدادات `Hyper-V Hypervisor Logical Processor\% Total Run Time` على الـ Host، لأن عداد الضيف لا يرى انتظار المعالجات الافتراضية لوقت المعالج الفعلي.</details>
5. فتحت Performance Monitor فوجدت أسماء العدادات أرقاماً. ما الإجراء؟
   <details><summary>الإجابة</summary>إعادة بناء مكتبة العدادات بـ `lodctr /R` من موجه أوامر مرفوع الصلاحيات، ثم `winmgmt /resyncperf`، ثم إعادة فتح الأداة.</details>

#### اللابات وبنك الأسئلة

- [Lab 05-04-02: خط أساس PerfMon وتنبيهات مجموعات جامعي البيانات وSystem Insights وتسجيل PowerShell](../../../windows-server/05-security-and-troubleshooting/04-auditing-and-event-logs/labs/win-lab-05-04-02-perfmon-dcs-and-powershell-logging/README.md) — المستوى المتوسط.
- [Lab 05-04-03: التحقيق في حادثة اختراق وحادثة أداء من الأحداث](../../../windows-server/05-security-and-troubleshooting/04-auditing-and-event-logs/labs/win-lab-05-04-03-incident-timeline-investigation/README.md) — المستوى المتقدم.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/az-802/7.1.a.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).
- [الوحدة 05-04: التدقيق وسجلات الأحداث](../../../windows-server/05-security-and-troubleshooting/04-auditing-and-event-logs/README.md) للشرح بالإنجليزية.
- أقسام مرتبطة: [7.1.b مجموعات جامعي البيانات](#topic-7.1.b)، و[7.2.e استكشاف أعطال الأداء](#topic-7.2.e).
- Labs إضافية لهذا الموضوع: [WIN 05-04-04](../../../windows-server/05-security-and-troubleshooting/04-auditing-and-event-logs/labs/win-lab-05-04-04-performance-baseline-and-wac-monitoring/README.md) (أساسي).

<a id="topic-7.1.b"></a>
### 7.1.b — إنشاء مجموعات جامعي البيانات وضبطها (Create and configure data collector sets)

#### الشرح

تحت الهدف 7.1، العرض الحي في Performance Monitor (الموضوع 7.1.a) لا يكفي لمشكلة تظهر ليلاً أو لبناء خط أساس أسبوعي. هنا تأتي **مجموعة جامعي البيانات (Data Collector Set, DCS)**: كائن يجمع عدة **جامعي بيانات (Data collectors)** بإعدادات مشتركة (مكان الحفظ، الجدول، شرط التوقف، الحساب الذي تعمل به عبر Run As)، ويعمل في الخلفية عبر خدمة **Performance Logs & Alerts** (المكوّن المسمى PLA) حتى لو لم يكن أحد مسجلاً للدخول.

**أنواع جامعي البيانات:**

| النوع | ماذا يجمع | الملف الناتج |
|---|---|---|
| **Performance counter** | قيم عدادات الأداء على فاصل زمني | `.blg` ثنائي افتراضياً، أو CSV/TSV، أو SQL عبر DSN |
| **Event trace data** | أحداث تتبع ETW من موفرين (Providers) مثل موفر النواة | `.etl` |
| **System configuration information** | قيم مفاتيح الـ Registry (ومعلومات إعداد أخرى) في لحظة التشغيل | ضمن مجلد الناتج |
| **Performance counter alert** | يراقب عداداً ويقارنه بحد (أعلى أو أقل من) | لا ملف؛ ينفذ إجراءات |

نوع التنبيه لا يجتمع مع الأنواع الأخرى في المجموعة نفسها، فالمجموعة إما «سجل بيانات» أو «تنبيه».

**المجموعات الجاهزة:** تحت *Data Collector Sets* ← *System* توجد **System Diagnostics** و**System Performance**، وعلى الـ Domain Controller **Active Directory Diagnostics**. تشغيلها ينتج تقريراً جاهزاً تحت *Reports* ← *System*. لا تُعدل مباشرة، لكن يمكن إنشاء مجموعة مستخدم منها كـ Template. وتحت *Event Trace Sessions* و*Startup Event Trace Sessions* تظهر Trace Sessions التي يشغلها النظام والتطبيقات.

**إنشاء مجموعة مستخدم (User Defined):** النقر الأيمن على *User Defined* ← *New* ← *Data Collector Set*، ثم اختيار:

- **Create from a template:** الـ Templates الجاهزة Basic وSystem Diagnostics وSystem Performance، أو ملف XML مُصدَّر من Server آخر.
- **Create manually (Advanced):** تختار *Create data logs* (عدادات وتتبع وإعدادات) أو *Performance Counter Alert*.

بعد الإنشاء، خصائص المجموعة (Properties) فيها التبويبات المهمة:

- **General:** الاسم والوصف والكلمات المفتاحية و**Run As** (الحساب الذي تعمل به المجموعة؛ الافتراضي `<Default>` أي حساب النظام). استخدم حساباً له صلاحية القراءة عند جمع عدادات Servers بعيدة.
- **Directory:** المجلد الـ Root، والافتراضي `%systemdrive%\PerfLogs\Admin\<اسم المجموعة>`، وصيغة اسم المجلد الفرعي لكل تشغيل (مثلاً بالتاريخ ورقم تسلسلي).
- **Schedule:** تاريخ البداية والنهاية والأيام والساعة.
- **Stop Condition:** المدة الكلية (Overall duration)، والحدود (Limits) بالحجم الأقصى أو المدة، مع خيار **Restart the data collector set at limits** لبدء ملف جديد عند الوصول للحد، وهذا ما يمنع ملفاً واحداً عملاقاً.
- **Task:** مهمة من Task Scheduler تُشغَّل عند توقف المجموعة (مثل نسخ الملفات إلى مشاركة مركزية).

وفي خصائص جامع العدادات نفسه: العدادات، وفاصل أخذ العينات (Sample interval، الافتراضي 15 ثانية في جامعي البيانات)، وصيغة السجل (Log format: Binary أو Comma Separated أو Tab Separated أو SQL)، ونوع الملف الثنائي الدائري (Binary circular) الذي يكتب فوق أقدم البيانات عند الوصول إلى حجم محدد.

**إدارة البيانات (Data Manager):** النقر الأيمن على المجموعة ← *Data Manager* يحدد الحد الأدنى للمساحة الحرة والحد الأقصى لعدد المجلدات وحجم الـ Root، وPolicy الحذف (الأقدم أو الأكبر)، وتوليد التقرير (Report). بهذا لا تملأ مجموعة تعمل لأشهر القرص.

**تنبيهات العدادات (Performance counter alerts):** تحدد العداد والحد (*Alert when: Above/Below*) وفاصل الفحص. في *Properties* ← *Alert Action* تختار **Log an entry in the application event log** (يُكتب الحدث فعلياً في القناة `Microsoft-Windows-Diagnosis-PLA/Operational`)، و**Start a data collector set** لتشغيل مجموعة تسجيل تفصيلية فور تجاوز الحد. وفي *Alert Task* تحدد مهمة من Task Scheduler تُشغَّل مع تمرير قيم التنبيه كوسائط. هذا هو أسلوب «التسجيل عند الحاجة»: تنبيه خفيف يعمل دائماً، يطلق تسجيلاً ثقيلاً فقط عندما تقع المشكلة.

**الـ CLI `logman`:** يُنشئ المجموعات ويديرها محلياً وعن بعد (`-s <server>`)، ويصدّرها ويستوردها بصيغة XML (`logman export` و`logman import`) لتوحيد الإعداد على عشرات الـ Servers.

```mermaid
flowchart TB
    A["DCS تنبيه: CPU-Alert<br/>CPU > 90% كل 15 ث"] -- "تجاوز الحد" --> B["حدث في Diagnosis-PLA/Operational"]
    A -- "تجاوز الحد" --> C["تشغيل DCS: FS01-Detail<br/>عدادات كل 5 ث + تتبع"]
    A -- "Alert Task" --> D["مهمة مجدولة: إشعار بريد أو سكربت"]
    C --> E["C:\PerfLogs\Admin\FS01-Detail\*.blg"]
    E --> F["Reports أو relog أو PAL"]
```

#### مثال عملي

إنشاء مجموعة خط أساس على `FS01` تسجل كل 15 ثانية بملف ثنائي دائري حجمه 512 MB:

```powershell
logman create counter FS01-Baseline -s FS01 `
  -c "\Processor(_Total)\% Processor Time" "\System\Processor Queue Length" `
     "\Memory\Available MBytes" "\Memory\Pages/sec" `
     "\LogicalDisk(*)\Avg. Disk sec/Read" "\LogicalDisk(*)\Avg. Disk sec/Write" `
     "\Network Interface(*)\Bytes Total/sec" `
  -si 00:00:15 -f bincirc -max 512 -o "C:\PerfLogs\Admin\FS01-Baseline"
logman start FS01-Baseline -s FS01
logman query -s FS01
```

```text
Data Collector Set                      Type                          Status
-------------------------------------------------------------------------------
FS01-Baseline                           Counter                       Running

The command completed successfully.
```

مخرجات تمثيلية. حساب سريع للحجم: سبعة عدادات (بعضها متعدد المثيلات) كل 15 ثانية تعطي 4 عينات في الدقيقة × 1440 دقيقة = 5760 عينة يومياً؛ والملف الدائري 512 MB يحتفظ بأيام كثيرة قبل الكتابة فوق الأقدم، فيبقى خط الأساس متاحاً دون ملء القرص.

إنشاء تنبيه عبر الـ GUI: *User Defined* ← *New* ← *Data Collector Set* ← الاسم `FS01-CPU-Alert` ← *Create manually* ← *Performance Counter Alert* ← إضافة `\Processor(_Total)\% Processor Time` و*Above* `90` ← إنهاء. ثم *Properties* على جامع التنبيه ← *Alert Action*: تفعيل *Log an entry in the application event log* واختيار *Start a data collector set: FS01-Detail* ← تشغيل المجموعة.

نقل الإعداد إلى Servers أخرى:

```powershell
logman export FS01-Baseline -s FS01 -xml C:\Temp\baseline.xml
foreach ($s in 'FS02','FS03') {
    logman import Baseline -s $s -xml C:\Temp\baseline.xml
    logman start Baseline -s $s
}
```

#### الأخطاء الشائعة

- تشغيل مجموعة بلا شرط توقف أو حد حجم، فتملأ قرص النظام بعد أسابيع.
- اختيار فاصل ثانية واحدة لتسجيل يمتد أياماً، فينتج ملف ضخم صعب التحليل.
- توقع أن التنبيه يرسل بريداً بنفسه: هو يكتب حدثاً أو يشغل مجموعة أو مهمة؛ الإرسال يحتاج مهمة أو أداة مراقبة.
- تعديل المجموعات الجاهزة تحت *System* بدلاً من نسخها إلى *User Defined*.
- وضع عدادات Server بعيد مع `Run As` افتراضي لا يملك صلاحية على الـ Server البعيد.
- نسيان أن المستخدم يحتاج عضوية Performance Log Users (أو مسؤول) لإنشاء المجموعات وجدولتها.

#### استكشاف الأعطال

1. **المجموعة لا تبدأ أو تتوقف فوراً:** راجع القناة `Microsoft-Windows-Diagnosis-PLA/Operational` في Event Viewer، وتحقق من وجود مساحة ومن صلاحية الكتابة على المجلد.
2. **الملف فارغ أو بلا عدادات:** عداد غير موجود على الـ Server (مثل مثيل قرص محذوف) أو مكتبة العدادات تالفة؛ جرّب `typeperf -q` لعرض العدادات المتاحة.
3. **التنبيه لا يطلق شيئاً:** تأكد أن مجموعة التنبيه نفسها في حالة *Running*، وأن الحد واتجاهه صحيحان، وأن المجموعة الهدف موجودة.
4. **فشل المجدولة:** المجموعات المجدولة تعتمد على Task Scheduler تحت `\Microsoft\Windows\PLA`؛ راجع سجل المهمة وحسابها.
5. **فشل `logman -s` عن بعد:** صلاحيات الحساب واتصال RPC والـ Firewall (قاعدة *Performance Logs and Alerts*).

#### نقاط مهمة للامتحان

- أنواع جامعي البيانات الأربعة: Performance counter وEvent trace data وSystem configuration information وPerformance counter alert.
- المجلد الافتراضي `%systemdrive%\PerfLogs\Admin\<الاسم>`، والصيغة الافتراضية للعدادات ثنائية `.blg`.
- إجراءات التنبيه: تسجيل حدث، وتشغيل مجموعة جامعي بيانات، وتشغيل مهمة مجدولة.
- Stop Condition وData Manager يمنعان امتلاء القرص؛ `bincirc` ملف دائري.
- `logman create counter|trace|alert` و`start` و`stop` و`query` و`export`/`import`.
- المجموعات الجاهزة System Diagnostics وSystem Performance، وActive Directory Diagnostics على DC.

#### أسئلة مراجعة

1. تريد تسجيلاً تفصيلياً كل 5 ثوانٍ فقط عندما يتجاوز المعالج 90%، دون تشغيل التسجيل الثقيل دائماً. كيف؟
   <details><summary>الإجابة</summary>مجموعة تنبيه (Performance Counter Alert) على `% Processor Time` بحد 90، وفي *Alert Action* اختيار *Start a data collector set* يشير إلى مجموعة تسجيل تفصيلية بفاصل 5 ثوانٍ وشرط توقف بمدة محددة.</details>
2. مجموعة خط أساس تعمل منذ شهرين وامتلأ القرص `C:`. ما الإعدادان اللذان كانا سيمنعان ذلك؟
   <details><summary>الإجابة</summary>حد في *Stop Condition* مع إعادة التشغيل عند الحد أو ملف دائري `bincirc` بحجم أقصى، وإعدادات *Data Manager* للحد الأدنى للمساحة الحرة وPolicy حذف الأقدم. ويمكن أيضاً نقل المجلد الـ Root إلى قرص بيانات.</details>
3. أنشأت مجموعة على Server مرجعي وتريدها على 30 Server مماثلاً. ما الطريقة الأسرع؟
   <details><summary>الإجابة</summary>تصديرها بـ `logman export -xml` ثم استيرادها بـ `logman import -s <server> -xml` في Loop، أو استخدام ملف XML كـ Template في المعالج.</details>
4. أين تبحث عن سبب فشل مجموعة جامعي بيانات في البدء؟
   <details><summary>الإجابة</summary>في قناة `Microsoft-Windows-Diagnosis-PLA/Operational`، ثم في صلاحيات المجلد ومساحته وصحة العدادات وحساب Run As.</details>
5. على Domain Controller تريد تقريراً جاهزاً عن أداء LDAP وKerberos دون تحديد العدادات بنفسك. ماذا تشغّل؟
   <details><summary>الإجابة</summary>المجموعة الجاهزة **Active Directory Diagnostics** تحت *Data Collector Sets* ← *System*، ثم قراءة تقريرها تحت *Reports* ← *System*.</details>

#### اللابات وبنك الأسئلة

- [Lab 05-04-02: خط أساس PerfMon وتنبيهات مجموعات جامعي البيانات وSystem Insights وتسجيل PowerShell](../../../windows-server/05-security-and-troubleshooting/04-auditing-and-event-logs/labs/win-lab-05-04-02-perfmon-dcs-and-powershell-logging/README.md) — المستوى المتوسط.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/az-802/7.1.b.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).
- [الوحدة 05-04: التدقيق وسجلات الأحداث](../../../windows-server/05-security-and-troubleshooting/04-auditing-and-event-logs/README.md).
- أقسام مرتبطة: [7.1.a Performance Monitor](#topic-7.1.a)، و[7.1.g إنشاء التنبيهات](#topic-7.1.g)، و[7.2.e أعطال الأداء](#topic-7.2.e).
- Labs إضافية لهذا الموضوع: [WIN 05-04-04](../../../windows-server/05-security-and-troubleshooting/04-auditing-and-event-logs/labs/win-lab-05-04-04-performance-baseline-and-wac-monitoring/README.md) (أساسي)، [WIN 05-04-06](../../../windows-server/05-security-and-troubleshooting/04-auditing-and-event-logs/labs/win-lab-05-04-06-monitoring-pipeline-fault-hunt/README.md) (متقدم).

<a id="topic-7.1.c"></a>
### 7.1.c — مراقبة الخوادم وضبط التنبيهات باستخدام Windows Admin Center (Monitor servers and configure alerts by using Windows Admin Center)

#### الشرح

تحت الهدف 7.1، **مركز إدارة Windows (Windows Admin Center, WAC)** يجمع أدوات المراقبة المتفرقة في Web UI واحدة، ويضيف إليها Bridge إلى Azure Monitor للتنبيهات المركزية. نشر WAC نفسه موضوعه 2.1.a؛ هنا نركز على ما يقدمه للمراقبة والتنبيه.

**أدوات المراقبة داخل اتصال الـ Server (Server connection):**

- **Overview:** رسوم حية للمعالج والذاكرة والشبكة مع معلومات النظام (وقت التشغيل، الإصدار، النطاق). مفيدة لنظرة سريعة، لكنها لا تحفظ تاريخاً.
- **Performance Monitor:** نسخة حديثة من مراقب الأداء داخل WAC. تبدأ بـ *Blank workspace*، وتضيف عدادات من الـ Server المتصل أو من عدة عقد في Cluster (*Sources*)، وتختار نوع الرسم: **Line** و**Report** و**Min-max** و**Heatmap**. الخريطة الحرارية تُظهر بسرعة أي مثيل (قرص أو نواة) يسخن. ومساحات العمل (Workspaces) تُحفظ ويمكن تنزيلها ملف JSON ومشاركتها مع زملاء ليرفعوها في WAC ويستخدموها مع Servers أخرى.
- **Events:** عارض سجلات الأحداث مع التصفية والتصدير (الموضوع 7.1.e).
- **Processes** و**Services:** العمليات واستهلاكها وإنهاؤها، وحالة الخدمات وتشغيلها.
- **Storage** و**Networks:** حالة الأقراص والأحجام والمحولات.
- **System Insights:** امتداد يعرض تنبؤات القدرات ويضبط جداولها وإجراءاتها (الموضوع 7.1.d).
- في اتصال الـ Cluster وStorage Spaces Direct تظهر لوحة **Health** و**الأعطال (Faults)** التي تولدها خدمة الصحة (Health Service).

**التنبيهات: لماذا Azure Monitor؟** WAC أداة إدارة وليس نظام مراقبة دائماً: لا يعمل في الخلفية ليرسل إشعاراً عند الثالثة فجراً. لذلك صُمم ليُلحق الـ Server بـ **Azure Monitor** الذي يحفظ البيانات في **مساحة عمل Log Analytics (Log Analytics workspace)** ويقيّم قواعد التنبيه ويرسل الإشعارات عبر **مجموعات الإجراءات (Action groups)**.

**المسار في WAC:** من صفحة الـ Server ← *Tools* ← **Azure Monitor** (يتطلب أولاً تسجيل WAC في Azure: *Register with Azure*). يتولى المعالج إنشاء مساحة عمل أو اختيار موجودة، وتثبيت الـ Agent على الـ Server، وتفعيل جمع عدادات الأداء الخاصة بـ **VM Insights**. بعدها يظهر في الصفحة نفسها Link ينقلك لإنشاء التنبيهات في بوابة Azure (*Configure monitoring and alerts from the Azure portal*)، حيث تبني **تنبيه بحث في السجلات (Log search alert)** من استعلام جاهز أو من استعلام KQL تكتبه أنت (الموضوع 7.1.g). أي أن **التنبيه يُعرَّف ويُقيَّم في Azure** بينما WAC هو نقطة البداية.

**تغير الـ Agent:** وثائق WAC القديمة تذكر **Microsoft Monitoring Agent (MMA)**، وهو الـ Agent الذي أوقفت Microsoft دعمه في 31 أغسطس 2024. المسار الحالي المدعوم لـ Server في المقر هو: ربطه بـ **Azure Arc** (الموضوع 2.2.a) ثم تثبيت **Azure Monitor Agent (AMA)** وربطه بـ **قاعدة جمع بيانات (DCR)** (الموضوع 7.1.f). ومعالج WAC يختلف حسب الإصدار؛ فإذا عرض عليك تثبيت MMA في بيئة حديثة فالأصح الانتقال إلى Arc وAMA. وفي الوقت نفسه يمكن فتح **Windows Admin Center في بوابة Azure** لـ Server ممكّن بـ Arc أو لجهاز Azure، فتدير الـ Server وتراقبه من بوابة Azure دون WAC Gateway محلي.

**تنبيهات محلية دون Azure:** إن لم يتوفر Azure Subscription، فالبدائل المدمجة هي تنبيهات مجموعات جامعي البيانات (7.1.b)، وإرفاق مهمة بحدث في Event Viewer (*Attach Task To This Event*)، وإجراءات System Insights التصحيحية (7.1.d). هذه تعمل لكل Server على حدة ولا تعطي لوحة مركزية.

| الحاجة | الأداة في WAC | أين يُحفظ أو يُقيَّم |
|---|---|---|
| نظرة حية سريعة | Overview | لا تاريخ |
| تحليل عدادات مخصص | Performance Monitor (Line/Report/Min-max/Heatmap) | مساحة عمل محفوظة، تُصدَّر JSON |
| تنبؤ بالسعة | System Insights | محلياً على الـ Server |
| تنبيه مركزي بالبريد أو SMS | Azure Monitor (ثم بوابة Azure) | Log Analytics وقواعد تنبيه Azure |
| صحة S2D | Cluster ← Health/Faults | خدمة الصحة في الـ Cluster |

```mermaid
sequenceDiagram
    participant Admin as المسؤول (WAC)
    participant Srv as FS01 (Arc + AMA)
    participant LA as Log Analytics workspace
    participant AM as Azure Monitor Alerts
    participant AG as Action group
    Admin->>Srv: Tools > Azure Monitor > إعداد
    Srv->>LA: عدادات أداء وأحداث كل دقيقة
    Admin->>AM: إنشاء Log search alert (رابط من WAC)
    AM->>LA: تنفيذ الاستعلام كل 5 دقائق
    AM-->>AG: الشرط تحقق: Fired
    AG-->>Admin: بريد إلكتروني أو SMS
```

#### مثال عملي

**1. مساحة عمل أداء في WAC:** اتصل بـ `FS01.corp.example.com` ← *Performance Monitor* ← *Blank workspace* ← *Add counter*: Object = `LogicalDisk`، Instance = `D:`، Counter = `Avg. Disk sec/Read`، Graph type = `Line`. أضف عداداً ثانياً `Processor Information` / `_Total` / `% Processor Time`. ثم *Save* باسم `FS01-Disk`، ثم *Download* لملف JSON يرفعه زميل على `FS02` بـ *Upload*.

**2. إلحاق الـ Server بالمراقبة السحابية:** *Tools* ← *Azure Monitor* ← *Set up*، واختيار الـ Subscription ومنطقة مساحة العمل `law-corp-monitor` في الـ Resource Group `rg-monitor`. بعد اكتمال الإعداد تحقق من وصول البيانات من بوابة Azure ← مساحة العمل ← *Logs*:

```kusto
Heartbeat
| where Computer startswith "FS01"
| summarize LastSeen = max(TimeGenerated) by Computer, Category
```

```text
Computer                 Category               LastSeen
FS01.corp.example.com    Azure Monitor Agent    2026-12-22T09:41:07Z
```

مخرجات تمثيلية. حقل `Category` يبين أن AMA هو الـ Agent الذي يرسل نبضات القلب.

**3. تنبيه انقطاع الـ Server:** من الـ Link في WAC إلى بوابة Azure ← *Alerts* ← *Create* ← *Alert rule*، النطاق مساحة العمل، والإشارة *Custom log search* بالاستعلام:

```kusto
Heartbeat
| summarize LastHeartbeat = max(TimeGenerated) by Computer
| where LastHeartbeat < ago(10m)
```

القياس *Table rows*، والشرط *Greater than 0*، والتقييم كل 5 دقائق مع فترة بحث (Lookback) أطول بكثير من 10 دقائق (مثل ساعة أو أكثر) حتى يبقى الـ Server الصامت ظاهراً في نتيجة الاستعلام، ثم ربط مجموعة إجراءات `ag-ops-email` بإرسال بريد إلى `ops@corp.example.com`، والخطورة `Sev1`.

#### الأخطاء الشائعة

- الظن أن WAC يرسل التنبيهات بنفسه وهو مغلق؛ التنبيه المستمر يحتاج Azure Monitor أو أداة مراقبة أخرى.
- اتباع خطوات قديمة تثبت MMA بعد إيقاف دعمه بدلاً من Arc وAMA وDCR.
- عدم تسجيل WAC Gateway في Azure (*Register with Azure*) قبل محاولة استخدام أدوات Azure.
- إنشاء مساحة عمل جديدة لكل Server بدلاً من مساحة مشتركة، فتتشتت الاستعلامات والتنبيهات.
- توقع أن يجد الزميل مساحة عمل Performance Monitor التي حفظتها دون أن تنزّلها له ملف JSON ليرفعها.

#### استكشاف الأعطال

1. **أداة Azure Monitor في WAC تفشل في الإعداد:** تحقق من تسجيل الـ Gateway في Azure ومن صلاحيات حسابك (إنشاء موارد في الـ Resource Group) ومن خروج الـ Gateway والـ Server إلى الإنترنت مباشرة أو عبر Proxy.
2. **لا بيانات في مساحة العمل:** استعلم جدول `Heartbeat`؛ إن غاب الـ Server فراجع حالة الـ Agent والامتداد على مورد Arc (الموضوع 7.2.f) وارتباطه بقاعدة جمع البيانات (7.1.f).
3. **عدادات Performance Monitor في WAC لا تظهر:** نفس أسباب 7.1.a (مكتبة العدادات، الصلاحيات)، بالإضافة إلى اتصال WinRM بين الـ Gateway والـ Server.
4. **التنبيه لا يصل:** راجع سجل التنبيهات (*Alerts* ← حالة Fired)، ثم مجموعة الإجراءات (البريد مؤكد؟)، ثم قواعد معالجة التنبيهات التي قد تكتم الإشعار.

#### نقاط مهمة للامتحان

- WAC: أدوات Overview وPerformance Monitor (Line/Report/Min-max/Heatmap، مساحات عمل JSON) وEvents وSystem Insights.
- التنبيهات من WAC تُبنى في Azure Monitor: *Tools* ← *Azure Monitor* يلحق الـ Server بمساحة عمل Log Analytics، ثم تُنشأ قاعدة التنبيه في بوابة Azure.
- MMA متوقف منذ 31 أغسطس 2024؛ الحالي Azure Arc + Azure Monitor Agent + DCR.
- VM Insights يعمل مع Servers المقر أيضاً (عرض الأداء)، رغم اسمه.
- البدائل المحلية: تنبيهات DCS، والمهام المرفقة بالأحداث، وإجراءات System Insights.

#### أسئلة مراجعة

1. مديرك يريد بريداً عند توقف أي File Server في المقر عن الاستجابة أكثر من 10 دقائق، وتستخدم WAC. ما المكونات اللازمة؟
   <details><summary>الإجابة</summary>إلحاق الـ Servers بـ Azure (Arc + AMA أو عبر أداة Azure Monitor في WAC) لإرسال نبضات القلب إلى مساحة عمل Log Analytics، ثم قاعدة تنبيه بحث في السجلات على جدول `Heartbeat` ومجموعة إجراءات ترسل البريد.</details>
2. زميل بنى في WAC مساحة عمل عدادات مفيدة على FS01 ويريدها على FS02. كيف؟
   <details><summary>الإجابة</summary>تنزيل مساحة العمل ملف JSON (*Download*) ثم رفعها (*Upload*) في أداة Performance Monitor في WAC وهو متصل بـ FS02، مع التأكد أن العدادات والمثيلات نفسها موجودة على FS02.</details>
3. أي نوع رسم في Performance Monitor داخل WAC يكشف أسرع قرصاً واحداً ساخناً بين عشرين قرصاً؟
   <details><summary>الإجابة</summary>الخريطة الحرارية (Heatmap)، لأنها تلوّن كل مثيل حسب قيمته فيبرز الشاذ فوراً.</details>
4. معالج قديم في WAC يعرض تثبيت Microsoft Monitoring Agent. ماذا تفعل في بيئة 2026؟
   <details><summary>الإجابة</summary>لا تعتمد على MMA لأنه متوقف الدعم؛ اربط الـ Server بـ Azure Arc وثبّت Azure Monitor Agent واربطه بقاعدة جمع بيانات، ثم ابنِ التنبيهات على البيانات الواردة.</details>
5. شركة بلا Azure Subscription تريد تنبيهاً محلياً عند امتلاء قرص Server واحد. ما الخيارات المدمجة؟
   <details><summary>الإجابة</summary>تنبيه مجموعة جامعي بيانات على `% Free Space` مع مهمة مجدولة، أو مهمة مرفقة بحدث امتلاء القرص في Event Viewer، أو إجراء تصحيحي في System Insights لقدرة استهلاك الحجم.</details>

#### اللابات وبنك الأسئلة

- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/az-802/7.1.c.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html). أقرب Lab هو [Lab 05-04-02: خط أساس PerfMon وتنبيهات DCS وSystem Insights](../../../windows-server/05-security-and-troubleshooting/04-auditing-and-event-logs/labs/win-lab-05-04-02-perfmon-dcs-and-powershell-logging/README.md) — المستوى المتوسط.
- [الوحدة 01-02: الإدارة بـ PowerShell](../../../windows-server/01-fundamentals/02-powershell-administration/README.md)، و[الوحدة 05-04: التدقيق وسجلات الأحداث](../../../windows-server/05-security-and-troubleshooting/04-auditing-and-event-logs/README.md).
- أقسام مرتبطة: [2.1.a نشر Windows Admin Center](02-hybrid-workloads.md#topic-2.1.a)، و[2.2.a Servers Azure Arc](02-hybrid-workloads.md#topic-2.2.a)، و[7.1.f قواعد جمع البيانات](#topic-7.1.f)، و[7.1.g التنبيهات](#topic-7.1.g).
- Labs إضافية لهذا الموضوع: [WIN 05-04-04](../../../windows-server/05-security-and-troubleshooting/04-auditing-and-event-logs/labs/win-lab-05-04-04-performance-baseline-and-wac-monitoring/README.md) (أساسي)، [WIN 05-04-05](../../../windows-server/05-security-and-troubleshooting/04-auditing-and-event-logs/labs/win-lab-05-04-05-performance-troubleshooting-tickets/README.md) (متوسط)، [WIN 05-04-06](../../../windows-server/05-security-and-troubleshooting/04-auditing-and-event-logs/labs/win-lab-05-04-06-monitoring-pipeline-fault-hunt/README.md) (متقدم).

<a id="topic-7.1.d"></a>
### 7.1.d — التحليل بميزة System Insights في Windows Server (Analyze by using the System Insights feature of Windows Server)

#### الشرح

تحت الهدف 7.1، **System Insights** ميزة في Windows Server (منذ 2019، ومتاحة في 2022 و2025) تضيف **تحليلاً تنبؤياً (Predictive analytics)** محلياً على الـ Server. بدلاً من أن تنتظر امتلاء القرص ثم تتلقى تنبيهاً، تتعلم الميزة من البيانات التاريخية للـ Server نفسه وتتوقع متى سيتجاوز الاستهلاك السعة المتاحة. كل شيء يجري على الـ Server نفسه، فلا يحتاج اتصالاً بالسحابة، والبيانات لا تغادر الجهاز.

**القدرة (Capability):** نموذج إحصائي أو نموذج تعلم آلي يحلل بيانات النظام ويخرج نتيجة. القدرات الافتراضية أربع:

| القدرة | البيانات المستخدمة | طريقة تلخيص اليوم |
|---|---|---|
| **CPU capacity forecasting** | `% Processor Time` | أعلى متوسط لساعتين في اليوم |
| **Networking capacity forecasting** | `Bytes Total/sec` لكل محول | أعلى متوسط لساعتين في اليوم |
| **Total storage consumption forecasting** | مجموع استخدام الأحجام ومجموع أحجام الأقراص | أقصى استخدام يومي |
| **Volume consumption forecasting** | استخدام كل حجم | أقصى استخدام يومي |

لماذا «أعلى متوسط لساعتين» للمعالج والشبكة؟ لأن القمم اللحظية لا تعني نقص سعة، أما الضغط المستمر لساعات فيؤثر فعلاً في الأحمال. وللتخزين يؤخذ الأقصى لأن القرص لا يحتمل تجاوز سعته ولو لحظة. وكل القدرات الافتراضية تتنبأ **بالاتجاه طويل المدى** بالاعتماد على بيانات يومية، لا بسلوك الساعات القادمة.

**النموذج ومدة التنبؤ:** يُدرَّب النموذج محلياً على بيانات كل Server عند كل تنبؤ، ويختلف نوع النموذج المستخدم حسب كمية البيانات المتاحة. وطول التنبؤ (أفق التنبؤ) يعتمد على حجم البيانات المجمعة:

| أيام البيانات المجمعة | طول التنبؤ |
|---|---|
| 0–5 أيام | لا تنبؤ (الحالة None) |
| 6–180 يوماً | ثلث عدد أيام البيانات |
| 180–365 يوماً | 60 يوماً |

**حالات النتيجة:** لكل تشغيل حالة (Status) ووصف لها (Status Description):

- **OK:** التنبؤ لا يتجاوز السعة.
- **Warning:** التنبؤ يتجاوز السعة خلال 30 يوماً.
- **Critical:** التنبؤ يتجاوز السعة خلال 7 أيام.
- **Error:** خطأ غير متوقع في القدرة.
- **None:** لا تنبؤ لقلة البيانات أو انقطاعها.

إذا تنبأت القدرة لعدة مثيلات (عدة أحجام أو محولات) فالحالة الإجمالية هي **الأسوأ** بينها، والتفاصيل لكل مثيل في ملف JSON الناتج وفي WAC.

**الإدارة:** تُثبت الميزة بـ `Install-WindowsFeature System-Insights -IncludeManagementTools`، وتُدار بوحدة PowerShell اسمها `SystemInsights` أو بامتداد **System Insights** في WAC الذي يرسم التنبؤات بيانياً. الأوامر الأساسية:

- `Get-InsightsCapability`: القدرات وحالتها (مفعّلة أم لا) وآخر نتيجة.
- `Enable-InsightsCapability` و`Disable-InsightsCapability`: تشغيل القدرة أو تعطيلها؛ كل القدرات مفعّلة افتراضياً.
- `Invoke-InsightsCapability`: تشغيل فوري للتنبؤ.
- `Get-InsightsCapabilityResult`: آخر نتيجة، ومع `-History` آخر 30 نتيجة، والخاصية `Output` تشير إلى ملف JSON بالتفاصيل.
- `Get-InsightsCapabilitySchedule` و`Set-InsightsCapabilitySchedule` و`Enable-/Disable-InsightsCapabilitySchedule`: الجدولة. **الجدول الافتراضي لكل قدرة يومياً عند الساعة 3 صباحاً**، ويُنصح بجداول يومية لأن البيانات يومية.
- `Set-InsightsCapabilityAction` و`Get-InsightsCapabilityAction` و`Remove-InsightsCapabilityAction`: **الإجراءات التصحيحية (Remediation actions)**، أي PowerShell Script يُشغَّل تلقائياً لحالة محددة (مثل Warning أو Critical) بحساب يُمرَّر في `-ActionCredential`.
- `Add-InsightsCapability` و`Remove-InsightsCapability`: إضافة قدرات جديدة (من Microsoft أو جهات أخرى) دون تحديث النظام.

**الأحداث:** كل تنبؤ يكتب حدثاً في القناة **`Microsoft-Windows-System-Insights/Admin`**، ولكل حالة معرّف حدث (Event ID) خاص بها؛ اقرأ المعرفات الفعلية من القناة على الـ Server (`Get-WinEvent`) قبل بناء مرشح عليها. هذه الأحداث هي نقطة الوصل بالمراقبة المركزية: اجمعها بقاعدة جمع بيانات في Azure Monitor (الموضوع 7.1.f) وابنِ عليها تنبيهاً (7.1.g)، فترى تنبؤات كل الـ Servers في مكان واحد.

```mermaid
flowchart LR
    A["بيانات يومية محلية<br/>CPU / Network / Volumes"] --> B["Capability<br/>(تدريب محلي)"]
    B -- "كل يوم 3:00 ص أو Invoke" --> C{"Status"}
    C -- "OK" --> D["حدث في القناة Admin"]
    C -- "Warning (خلال 30 يوماً)" --> E["حدث Warning + سكربت Warning"]
    C -- "Critical (خلال 7 أيام)" --> F["حدث Critical + سكربت Critical"]
    E --> G["Azure Monitor DCR + تنبيه"]
    F --> G
```

#### مثال عملي

على الـ File Server `FS01` نثبت الميزة ونقرأ تنبؤ الأحجام ونربط إجراءً تصحيحياً:

```powershell
Install-WindowsFeature System-Insights -IncludeManagementTools
Get-InsightsCapability | Format-Table Name, Enabled, Status
```

```text
Name                                   Enabled Status
----                                   ------- ------
CPU capacity forecasting                  True Ok
Networking capacity forecasting           True Ok
Total storage consumption forecasting     True Ok
Volume consumption forecasting            True Warning
```

```powershell
Invoke-InsightsCapability -Name 'Volume consumption forecasting' -Confirm:$false
$r = Get-InsightsCapabilityResult -Name 'Volume consumption forecasting'
$r | Format-List Status, Description
$json = Get-Content $r.Output -Encoding UTF8 | ConvertFrom-Json
```

```text
Status      : Warning
Description : ...
```

مخرجات تمثيلية؛ نص الوصف يختلف حسب الإصدار، ويذكر أن التنبؤ يتجاوز السعة خلال 30 يوماً، والتفاصيل لكل حجم (هنا `D:`) في `$json`. الآن نربط Script تنظيف بحالة Warning وScript توسيع حجم بحالة Critical، بحساب يُطلب تفاعلياً:

```powershell
$cred = Get-Credential CORP\svc-insights
Set-InsightsCapabilityAction -Name 'Volume consumption forecasting' -Type Warning `
    -Action 'C:\Scripts\Clear-TempShares.ps1' -ActionCredential $cred
Set-InsightsCapabilityAction -Name 'Volume consumption forecasting' -Type Critical `
    -Action 'C:\Scripts\Expand-DataVolume.ps1' -ActionCredential $cred
Set-InsightsCapabilitySchedule -Name 'Volume consumption forecasting' -Daily -At 2:00AM
Get-WinEvent -LogName 'Microsoft-Windows-System-Insights/Admin' -MaxEvents 3 |
    Format-Table TimeCreated, Id, LevelDisplayName
```

حساب طول التنبؤ: إذا جُمعت بيانات 90 يوماً فالتنبؤ 90 ÷ 3 = 30 يوماً؛ وإذا جُمعت 240 يوماً فالتنبؤ 60 يوماً (السقف).

#### الأخطاء الشائعة

- توقع تنبؤ في الأيام الأولى بعد التثبيت؛ أقل من 6 أيام بيانات يعطي None.
- معاملة System Insights كأداة إنذار لحظي؛ هي للاتجاه طويل المدى وتخطيط السعة.
- تشغيل الإجراءات التصحيحية بحساب مسؤول Domain كامل بدلاً من حساب بأقل صلاحية لازمة.
- جدولة القدرات كل دقيقة؛ البيانات يومية فلا فائدة، والتوصية جدول يومي.
- قراءة الحالة الإجمالية وحدها وإغفال أن حجماً واحداً فقط هو الذي في Warning؛ التفاصيل في JSON أو WAC.
- نسيان جمع أحداث القناة Admin مركزياً، فتبقى التحذيرات محبوسة على كل Server.

#### استكشاف الأعطال

1. **الحالة None باستمرار:** قلة أيام البيانات، أو انقطاع جمعها (Server أُعيد بناؤه، ساعة خاطئة)؛ تحقق من `Get-InsightsCapabilityResult -History`.
2. **الحالة Error:** راجع القناة `Microsoft-Windows-System-Insights/Admin` لرسالة الخطأ، وتحقق من سلامة عدادات الأداء.
3. **الإجراء التصحيحي لا يعمل:** صلاحيات الحساب في `-ActionCredential`، ومسار الـ Script، والـ Execution Policy في PowerShell، واختبار الـ Script يدوياً بالحساب نفسه.
4. **الامتداد لا يظهر في WAC:** تأكد من تثبيت الميزة على الـ Server ومن تثبيت امتداد System Insights في WAC Gateway.

#### نقاط مهمة للامتحان

- القدرات الافتراضية الأربع: CPU capacity، Networking capacity، Total storage consumption، Volume consumption forecasting.
- الحالات: OK، Warning (خلال 30 يوماً)، Critical (خلال 7 أيام)، Error، None.
- لا تنبؤ قبل 6 أيام بيانات؛ طول التنبؤ ثلث البيانات حتى سقف 60 يوماً.
- الجدول الافتراضي يومياً 3:00 صباحاً؛ `Set-InsightsCapabilitySchedule` لتغييره.
- `Set-InsightsCapabilityAction -Type Warning|Critical -Action <script> -ActionCredential` للإجراءات التصحيحية.
- الأحداث في `Microsoft-Windows-System-Insights/Admin`؛ يمكن جمعها بـ Azure Monitor.

#### أسئلة مراجعة

1. ثبتّ System Insights قبل ثلاثة أيام، والقدرات كلها None. هل هذا عطل؟
   <details><summary>الإجابة</summary>لا. القدرات الافتراضية لا تتنبأ قبل توفر 6 أيام على الأقل من البيانات اليومية.</details>
2. تنبؤ CPU في حالة Warning. ماذا يعني بالضبط؟
   <details><summary>الإجابة</summary>أن النموذج يتوقع أن يتجاوز الاستخدام (أعلى متوسط ساعتين يومياً) السعة المتاحة خلال 30 يوماً؛ Critical تعني خلال 7 أيام.</details>
3. تريد أن يُشغَّل Script ينقل ملفات قديمة إلى أرشيف تلقائياً عندما يتوقع النظام امتلاء حجم خلال أسبوع. ما الأمر؟
   <details><summary>الإجابة</summary>`Set-InsightsCapabilityAction -Name 'Volume consumption forecasting' -Type Critical -Action <مسار السكربت> -ActionCredential (Get-Credential)`.</details>
4. لديك 200 Server وتريد لوحة واحدة لكل تحذيرات System Insights. كيف؟
   <details><summary>الإجابة</summary>جمع أحداث القناة `Microsoft-Windows-System-Insights/Admin` (أحداث حالتي Warning وCritical) بقاعدة جمع بيانات عبر Azure Monitor Agent إلى مساحة عمل Log Analytics، ثم استعلام أو تنبيه عليها.</details>
5. Server جُمعت له بيانات 120 يوماً. كم يوماً يغطي التنبؤ؟
   <details><summary>الإجابة</summary>ثلث 120 = 40 يوماً، لأن البيانات بين 6 و180 يوماً.</details>

#### اللابات وبنك الأسئلة

- [Lab 05-04-02: خط أساس PerfMon وتنبيهات DCS وSystem Insights وتسجيل PowerShell](../../../windows-server/05-security-and-troubleshooting/04-auditing-and-event-logs/labs/win-lab-05-04-02-perfmon-dcs-and-powershell-logging/README.md) — المستوى المتوسط.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/az-802/7.1.d.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).
- [الوحدة 05-04: التدقيق وسجلات الأحداث](../../../windows-server/05-security-and-troubleshooting/04-auditing-and-event-logs/README.md).
- أقسام مرتبطة: [7.1.c المراقبة بـ WAC](#topic-7.1.c)، و[7.1.f قواعد جمع البيانات](#topic-7.1.f).
- Labs إضافية لهذا الموضوع: [WIN 05-04-04](../../../windows-server/05-security-and-troubleshooting/04-auditing-and-event-logs/labs/win-lab-05-04-04-performance-baseline-and-wac-monitoring/README.md) (أساسي)، [WIN 05-04-06](../../../windows-server/05-security-and-troubleshooting/04-auditing-and-event-logs/labs/win-lab-05-04-06-monitoring-pipeline-fault-hunt/README.md) (متقدم).

<a id="topic-7.1.e"></a>
### 7.1.e — إدارة سجلات الأحداث (Manage event logs)

#### الشرح

تحت الهدف 7.1، **سجلات الأحداث (Event logs)** هي الذاكرة الرسمية للـ Server: كل خدمة ودور ومكون يكتب فيها ما حدث ومتى ولماذا. إدارتها تعني أربعة أشياء: أن تعرف أين تبحث، وأن تضبط أحجامها وPolicy الاحتفاظ حتى لا يضيع الدليل، وأن تصفّي الضجيج لترى المهم، وأن تجمعها مركزياً.

**هيكل السجلات في Event Viewer (`eventvwr.msc`):**

- **Windows Logs:** السجلات الكلاسيكية: **Application** (أحداث التطبيقات)، و**Security** (أحداث التدقيق: دخول، تغيير حسابات، وصول لكائنات؛ تحتاج Policy تدقيق مفعلة)، و**Setup** (تثبيت الأدوار والتحديثات)، و**System** (برامج التشغيل والخدمات ومكونات النظام)، و**Forwarded Events** (ما يصل من Servers أخرى عبر الـ Subscriptions).
- **Applications and Services Logs:** قنوات خاصة بكل مكون، مثل `Directory Service` و`DNS Server` و`DFS Replication` على DC، و`Microsoft\Windows\<مكون>\Operational`. وأنواع القنوات: **Admin** (أحداث موجهة للمسؤول مع إجراء)، و**Operational** (تشغيلية للتحليل)، و**Analytic** و**Debug** (كثيفة ومخفية ومعطلة افتراضياً؛ تُظهرها من *View* ← *Show Analytic and Debug Logs* وتفعلها عند الحاجة فقط).

**مكونات الحدث:** Log Name، وSource (المصدر)، وEvent ID، و**Level** (المستوى: Critical = 1، Error = 2، Warning = 3، Information = 4، Verbose = 5؛ وفي Security تظهر Audit Success وAudit Failure)، وUser، وComputer، وTask Category، وKeywords، والتفاصيل في تبويب XML.

**الحجم وPolicy الاحتفاظ:** من *Properties* لكل سجل: **Maximum log size (KB)** و**When maximum event log size is reached** بثلاثة خيارات: **Overwrite events as needed (oldest events first)** (الافتراضي)، و**Archive the log when full, do not overwrite events** (يحفظ ملف `.evtx` مؤرشفاً ويبدأ جديداً)، و**Do not overwrite events (Clear logs manually)** (يتوقف التسجيل عند الامتلاء). الحجم الافتراضي للسجلات الكلاسيكية الثلاثة 20 MB في الإصدارات الحديثة، وهو صغير لـ Server مزدحم أو Domain Controller؛ سجل Security على DC قد يمتلئ في ساعات. يُضبط مركزياً بـ GPO في *Computer Configuration* ← *Policies* ← *Administrative Templates* ← *Windows Components* ← *Event Log Service* ← *<اسم السجل>* ← *Specify the maximum log file size (KB)* ومعه إعدادات الاحتفاظ. ومن الـ CLI: `wevtutil gl <log>` لقراءة الإعداد و`wevtutil sl <log> /ms:<bytes>` لتغيير الحجم. الملفات في `%SystemRoot%\System32\winevt\Logs\`.

**التصفية والعروض المخصصة:** *Filter Current Log* يصفّي سجلاً واحداً بالمستوى والمصدر والمعرف والوقت والكلمات المفتاحية والمستخدم. و**Custom Views** تحفظ مرشحاً يمتد عبر عدة سجلات (مثلاً كل Critical وError من System وApplication وDirectory Service في آخر 24 ساعة)، ويمكن تصديرها XML واستيرادها على Servers أخرى. وتحت *Custom Views* ← *Server Roles* عروض جاهزة لكل دور مثبت. وفي تبويب XML للمرشح ترى استعلام XPath نفسه الذي تستخدمه في `Get-WinEvent -FilterXPath` وفي قواعد جمع البيانات في Azure Monitor (7.1.f).

**المهام المرفقة بالأحداث:** النقر الأيمن على حدث ← *Attach Task To This Event* ينشئ مهمة في Task Scheduler تُطلق عند تكرار الحدث نفسه (السجل والمصدر والمعرف)، فتشغّل برنامجاً أو Script. هذا شكل بسيط من التنبيه المحلي.

**PowerShell:** `Get-WinEvent` هو الأمر الحديث ويعمل مع كل القنوات وملفات `.evtx` المحفوظة (`-Path`) وعن بعد (`-ComputerName`)، والتصفية الأسرع بـ `-FilterHashtable` (المفاتيح: LogName وId وLevel وProviderName وStartTime وEndTime)، لأنها تُنفذ في خدمة السجل بدلاً من جلب كل شيء ثم التصفية بـ `Where-Object`. الأمر القديم `Get-EventLog` يعمل مع السجلات الكلاسيكية فقط وغير موجود في PowerShell 7. ولمسح سجل: `wevtutil cl <log> /bu:<backup.evtx>` يحفظ نسخة قبل المسح. ومسح سجل Security نفسه يُسجَّل بالحدث 1102.

**الجمع المركزي (Windows Event Forwarding, WEF):** Server **جامع (Collector)** يشغّل خدمة Windows Event Collector (`wecsvc`) ويستقبل الأحداث عبر WinRM (الـ Port 5985 HTTP أو 5986 HTTPS) في سجل Forwarded Events. نوعا الـ Subscription:

| المقارنة | Collector initiated (يبدأه الجامع) | Source computer initiated (يبدأه المصدر) |
|---|---|---|
| من يتصل | الجامع يسحب من قائمة حواسيب محددة | المصادر تتصل بالجامع حسب GPO |
| الإعداد | `wecutil qc` على الجامع، و`winrm quickconfig` على المصادر، وإضافة حساب الجامع إلى Event Log Readers | GPO: *Configure target Subscription Manager* بعنوان الجامع، وWinRM على المصادر |
| التوسع | مناسب لعدد صغير ثابت | مناسب لمئات وآلاف الأجهزة ومجموعات حواسيب |

ولقراءة سجل Security على المصدر في الـ Subscription المبدوء من المصدر يُضاف حساب **NETWORK SERVICE** إلى مجموعة **Event Log Readers** (أو تُمنح صلاحية القناة)، لأن خدمة WinRM تقرأ به. خيارات تحسين التسليم: Normal وMinimize Bandwidth وMinimize Latency. والبديل السحابي الحديث هو Azure Monitor Agent مع قاعدة جمع بيانات.

```mermaid
flowchart LR
    S1["DC01 (مصدر)"] -- "WinRM 5985" --> C["WEC01 (Collector)<br/>wecsvc"]
    S2["FS01 (مصدر)"] -- "WinRM 5985" --> C
    G["GPO: Configure target<br/>Subscription Manager"] -.-> S1
    G -.-> S2
    C --> F["Forwarded Events"]
    S1 -. "بديل: AMA + DCR" .-> LA["Log Analytics"]
```

#### مثال عملي

**1. رفع حجم سجل Security على DC إلى 1 GB مع الأرشفة:**

```powershell
wevtutil sl Security /ms:1073741824 /rt:true /ab:true
wevtutil gl Security
```

```text
name: Security
enabled: true
type: Admin
...
logging:
  logFileName: %SystemRoot%\System32\Winevt\Logs\Security.evtx
  retention: true
  autoBackup: true
  maxSize: 1073741824
```

مخرجات تمثيلية. `1073741824` بايت = 1024 × 1024 × 1024 = 1 GB. والخياران `/rt:true` مع `/ab:true` يقابلان *Archive the log when full*.

**2. أخطاء آخر 24 ساعة من System على ثلاثة Servers:**

```powershell
$f = @{ LogName = 'System'; Level = 1,2; StartTime = (Get-Date).AddDays(-1) }
'DC01','FS01','WEC01' | ForEach-Object {
    Get-WinEvent -ComputerName $_ -FilterHashtable $f -ErrorAction SilentlyContinue
} | Group-Object MachineName, ProviderName, Id | Sort-Object Count -Descending |
    Select-Object -First 5 Count, Name
```

**3. Subscription يبدأه المصدر لأحداث القفل (4740) من الـ Domain Controllers:** على `WEC01`: `wecutil qc /q`، ثم في Event Viewer ← *Subscriptions* ← *Create Subscription* ← *Source computer initiated* ← مجموعة الحواسيب `Domain Controllers` ← *Select Events* ← سجل Security والمعرف `4740`. وفي GPO مرتبط بـ OU الـ Domain Controllers:

```text
Computer Configuration > Policies > Administrative Templates > Windows Components >
  Event Forwarding > Configure target Subscription Manager:
  Server=http://wec01.corp.example.com:5985/wsman/SubscriptionManager/WEC,Refresh=60
```

ثم إضافة `NETWORK SERVICE` إلى Event Log Readers على الـ Domain Controllers، والتحقق على الجامع بـ `wecutil gr <اسم الاشتراك>` الذي يعرض حالة كل مصدر.

#### الأخطاء الشائعة

- ترك سجل Security بحجمه الافتراضي على Domain Controller مزدحم، فتُكتب الأحداث فوق أدلة حادثة قبل التحقيق.
- اختيار *Do not overwrite events* دون مراقبة، فيتوقف التسجيل بصمت عند الامتلاء.
- تصفية `Get-WinEvent` بـ `Where-Object` على عشرات آلاف الأحداث بدلاً من `-FilterHashtable`.
- استخدام `Get-EventLog` لقنوات Applications and Services أو في PowerShell 7.
- تفعيل قنوات Analytic/Debug وتركها، فتستهلك موارد وتملأ القرص.
- في WEF: نسيان إضافة NETWORK SERVICE إلى Event Log Readers لسجل Security، أو غياب WinRM على المصادر.
- مسح السجلات دون Backup، مع أن المسح نفسه دليل (1102) يثير الشك في التحقيق.

#### استكشاف الأعطال

1. **حدث متوقع غير موجود في Security:** راجع Policy التدقيق المتقدمة بـ `auditpol /get /category:*`؛ الحدث لا يُكتب إن لم تُفعل الفئة الفرعية.
2. **السجل يمتلئ بسرعة:** `wevtutil gl` لمعرفة الحجم والـ Policy، وابحث عن مصدر يكتب بكثافة بـ `Group-Object ProviderName`.
3. **مصادر WEF لا تظهر في `wecutil gr`:** تحقق من وصول GPO (`gpresult /r`)، ومن `winrm enumerate winrm/config/listener` على المصدر، ومن قناة `Microsoft-Windows-Forwarding/Operational` على المصدر، والـ Firewall للـ Port 5985.
4. **أحداث Security لا تصل عبر WEF مع وصول System:** صلاحية NETWORK SERVICE على قناة Security.
5. **Event Viewer بطيء جداً مع ملف كبير:** استخدم `Get-WinEvent -Path <file.evtx> -FilterHashtable` أو *Filter Current Log* بدلاً من التمرير.

#### نقاط مهمة للامتحان

- السجلات الكلاسيكية: Application وSecurity وSetup وSystem وForwarded Events؛ والقنوات Admin وOperational وAnalytic وDebug.
- خيارات الامتلاء: Overwrite as needed (افتراضي)، وArchive when full، وDo not overwrite؛ تُضبط بـ GPO أو `wevtutil sl`.
- `Get-WinEvent -FilterHashtable` هو الأسلوب الفعال، و`Get-EventLog` للسجلات الكلاسيكية وWindows PowerShell 5.1 فقط.
- Custom Views تجمع مرشحاً عبر عدة سجلات وتُصدَّر XML؛ *Attach Task To This Event* ينشئ مهمة مجدولة.
- WEF: Collector initiated مقابل Source initiated، WinRM 5985/5986، `wecutil qc`، وGPO *Configure target Subscription Manager*، وEvent Log Readers.
- الحدث 1102 مسح سجل Security.

#### أسئلة مراجعة

1. محقق أمني يكتشف أن أقدم حدث في سجل Security على DC01 عمره 6 ساعات فقط. ما الإصلاح؟
   <details><summary>الإجابة</summary>رفع الحجم الأقصى لسجل Security عبر GPO أو `wevtutil sl`، واختيار الأرشفة عند الامتلاء إن لزم الاحتفاظ، والأفضل جمع الأحداث مركزياً بـ WEF أو Azure Monitor حتى لا يعتمد الدليل على الـ Server نفسه.</details>
2. تريد عرضاً واحداً في Event Viewer لكل أخطاء System وDNS Server وDirectory Service على DC. ما الأداة؟
   <details><summary>الإجابة</summary>Custom View بمرشح يشمل السجلات الثلاثة والمستويين Critical وError، ثم تصديره XML لاستخدامه على باقي الـ Domain Controllers.</details>
3. Subscription Source initiated يستقبل أحداث System من الـ Domain Controllers لكن لا يستقبل أحداث Security. ما السبب الأرجح؟
   <details><summary>الإجابة</summary>حساب NETWORK SERVICE الذي تعمل به خدمة WinRM لا يملك صلاحية قراءة قناة Security؛ يُضاف إلى Event Log Readers على المصادر.</details>
4. Script في PowerShell 7 يستخدم `Get-EventLog -LogName 'DFS Replication'` ويفشل. لماذا وما البديل؟
   <details><summary>الإجابة</summary>`Get-EventLog` غير موجود في PowerShell 7 ولا يدعم إلا السجلات الكلاسيكية بشكل كامل؛ البديل `Get-WinEvent -FilterHashtable @{LogName='DFS Replication'; ...}`.</details>
5. تريد تشغيل Script يرسل إشعاراً محلياً كلما ظهر الحدث 2042 في سجل Directory Service. ما الطريقة الأسرع في الـ GUI؟
   <details><summary>الإجابة</summary>النقر الأيمن على حدث 2042 ← *Attach Task To This Event*، وتحديد الـ Script كإجراء للمهمة المجدولة.</details>

#### اللابات وبنك الأسئلة

- [Lab 05-04-01: Policy التدقيق المتقدمة والتحقيق في القفل وWindows Event Forwarding](../../../windows-server/05-security-and-troubleshooting/04-auditing-and-event-logs/labs/win-lab-05-04-advanced-audit-and-wef/README.md) — المستوى الأساسي.
- [Lab 01-02-01: PowerShell Remoting ونقطة JEA وتسجيل التدقيق](../../../windows-server/01-fundamentals/02-powershell-administration/labs/win-lab-01-02-powershell-remoting-jea/README.md) — المستوى الأساسي.
- [Lab 05-04-02: PerfMon وDCS وSystem Insights وتسجيل PowerShell](../../../windows-server/05-security-and-troubleshooting/04-auditing-and-event-logs/labs/win-lab-05-04-02-perfmon-dcs-and-powershell-logging/README.md) — المستوى المتوسط.
- [Lab 03-04-02: Policy للـ Firewall حسب الدور مع التسجيل](../../../windows-server/03-network-services/04-windows-firewall/labs/win-lab-03-04-02-role-based-firewall-policy/README.md) — المستوى المتوسط.
- [Lab 01-02-02: وحدة جرد CIM وتقارير HTML/CSV](../../../windows-server/01-fundamentals/02-powershell-administration/labs/win-lab-01-02-02-cim-inventory-reporting/README.md) — المستوى المتوسط.
- [Lab 04-06-02: Rings النشر في WSUS والتقارير](../../../windows-server/04-infrastructure-services/06-backup-and-wsus/labs/win-lab-04-06-02-wsus-rings-and-reporting/README.md) — المستوى المتوسط.
- [Lab 05-04-03: إعادة بناء خط زمني لاختراق وحادثة أداء](../../../windows-server/05-security-and-troubleshooting/04-auditing-and-event-logs/labs/win-lab-05-04-03-incident-timeline-investigation/README.md) — المستوى المتقدم.
- Labs متقدمة تستخدم السجلات أداةَ تشخيص: [03-04-03 انقطاع الـ Firewall](../../../windows-server/03-network-services/04-windows-firewall/labs/win-lab-03-04-03-firewall-outage-hunt/README.md)، و[01-02-03 أعطال أمان Remoting](../../../windows-server/01-fundamentals/02-powershell-administration/labs/win-lab-01-02-03-remoting-security-troubleshooting/README.md)، و[02-03-03 أعطال الـ Group Policy](../../../windows-server/02-active-directory/03-group-policy/labs/win-lab-02-03-03-gpo-troubleshooting/README.md)، و[04-01-03 رفض الوصول وتدقيق SMB](../../../windows-server/04-infrastructure-services/01-file-storage-and-permissions/labs/win-lab-04-01-03-access-denied-hunt-acl-smb-audit/README.md)، و[04-06-03 الاستعادة وإصلاح WSUS Client](../../../windows-server/04-infrastructure-services/06-backup-and-wsus/labs/win-lab-04-06-03-bmr-recovery-and-wsus-client-repair/README.md)، و[04-05-03 أعطال الـ Cluster](../../../windows-server/04-infrastructure-services/05-failover-clustering/labs/win-lab-04-05-03-cluster-failure-recovery/README.md).
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/az-802/7.1.e.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html). الوحدة: [05-04 التدقيق وسجلات الأحداث](../../../windows-server/05-security-and-troubleshooting/04-auditing-and-event-logs/README.md).
- أقسام مرتبطة: [7.1.f قواعد جمع البيانات](#topic-7.1.f)، و[7.3.f أعطال Kerberos والمصادقة](#topic-7.3.f).

<a id="topic-7.1.f"></a>
### 7.1.f — ضبط قواعد جمع البيانات في Azure Monitor (Configure data collection rules for Azure Monitor)

#### الشرح

تحت الهدف 7.1، عندما تنتقل المراقبة من الـ Server الواحد إلى السحابة يصبح السؤال: من يقرر **ماذا** يُجمع من كل Server و**إلى أين** يُرسل؟ في Azure Monitor الحديث يجيب عن ذلك كائن مستقل اسمه **قاعدة جمع البيانات (Data Collection Rule, DCR)**، وينفذها **Azure Monitor Agent (AMA)** على الـ Server.

**المكونات الأربعة للمنظومة:**

1. **AMA:** Agent يُثبت كامتداد (Extension): `AzureMonitorWindowsAgent` على Windows. على جهاز Azure يحتاج هوية مُدارة (Managed identity) يفعّلها المعالج في بوابة Azure تلقائياً، وعلى Server المقر يحتاج أن يكون الـ Server **ممكّناً بـ Azure Arc** أولاً (الموضوع 2.2.a)، لأن الامتداد يُنشر عبر الـ Connected Machine Agent الخاص بـ Arc. AMA يحل محل الوكيلين القديمين MMA (Log Analytics agent) وWAD (Diagnostics extension).
2. **DCR:** مورد Azure مستقل في Resource Group، يعرّف:
   - **مصادر البيانات (Data sources):** عدادات أداء، أحداث Windows، Syslog (لـ Linux)، سجلات نصية مخصصة، سجلات IIS، سجلات Windows Firewall، وغيرها.
   - **الوجهات (Destinations):** مساحة عمل **Log Analytics** (الجدول `Event` للأحداث و`Perf` للعدادات)، و**Azure Monitor Metrics** للعدادات (تظهر في Metrics explorer تحت مساحة الأسماء *Virtual Machine Guest*).
   - **تدفقات البيانات (Data flows):** أي مصدر يذهب إلى أي وجهة.
   - **التحويلات (Transformations):** استعلام KQL اختياري (`transformKql`) يصفّي الصفوف أو يحذف أعمدة قبل التخزين، لتقليل التكلفة أو إزالة بيانات حساسة.
   - **نوع المنصة:** Windows أو Linux أو الاثنين، حتى لا تُجمع عدادات لنظام خاطئ.
3. **ارتباط قاعدة جمع البيانات (Data Collection Rule Association, DCRA):** يربط القاعدة بجهاز. **العلاقة متعدد إلى متعدد:** جهاز واحد يرتبط بعدة قواعد (قاعدة أساسية للجميع وقاعدة إضافية للـ Domain Controllers)، وقاعدة واحدة تُطبق على مئات الأجهزة. هذه أهم ميزة مقارنة بالـ Agent القديم الذي كان يُضبط على مستوى مساحة العمل كلها.
4. **نقطة نهاية جمع البيانات (Data Collection Endpoint, DCE):** مطلوبة في سيناريوهات محددة، أبرزها Azure Monitor Private Link (وتطلبها بعض أنواع السجلات المخصصة حسب الوثائق الحالية)، وليست لازمة للعدادات والأحداث العادية.

**مصدر أحداث Windows:** في الوضع **Basic** تختار السجل (Application وSecurity وSystem) والمستويات (Critical وError وWarning وInformation وVerbose، والتدقيق Audit success وAudit failure لسجل Security). وفي الوضع **Custom** تكتب استعلامات **XPath** بالصيغة `LogName!XPathQuery`، مثل `System!*[System[(Level=1 or Level=2)]]` أو `Directory Service!*[System[(EventID=2042)]]`. قيود مهمة: سجل أحداث Windows لا يدعم إلا جزءاً من XPath 1.0 (تعمل `band` و`position` و`timediff`، ولا تعمل مثلاً `contains` و`starts-with`)، ولعدد التعبيرات في الاستعلام حد أعلى؛ وقنوات Analytic وDebug غير مدعومة للجمع. اختبر الاستعلام محلياً أولاً: الجزء قبل `!` يذهب إلى `-LogName` والباقي إلى `-FilterXPath` في `Get-WinEvent`. وأحداث Security المجمعة بقاعدة عادية تذهب إلى الجدول `Event`؛ أما موصل Microsoft Sentinel فيرسلها إلى `SecurityEvent`.

**مصدر عدادات الأداء:** في Basic تختار فئات جاهزة (CPU وMemory وDisk وNetwork) وفاصل أخذ العينات (Sample rate) بالثواني، والقيمة الافتراضية في بوابة Azure 60 ثانية؛ وفي Custom تكتب المسار `\Object(Instance)\Counter`.

**المسار في بوابة Azure:** *Monitor* ← *Settings* ← *Data Collection Rules* ← *Create*. تبويب **Basics** (الاسم والمنطقة ونوع المنصة)، ثم **Resources** (إضافة أجهزة Azure أو Servers Arc؛ يُثبت AMA تلقائياً على ما ينقصه، ويُنشأ ارتباط لكل جهاز)، ثم **Collect and deliver** (إضافة مصدر بيانات ووجهته)، ثم **Review + create**. وعلى نطاق واسع تُستخدم **Azure Policy** (مبادرات جاهزة تثبت AMA وتنشئ الارتباط لكل Server جديد) أو ARM/Bicep Templates أو الأمر `az monitor data-collection rule`.

**التكلفة والتصميم:** كل حدث يُجمع يُدفع ثمن إدخاله وحفظه في Log Analytics. لذلك صمم القواعد بمبدأ «اجمع ما ستستعلم عنه أو تنبه عليه فقط»: Critical وError بدلاً من Information، ومعرفات محددة من Security بدلاً من كل التدقيق، وفاصل 60 ثانية للعدادات بدلاً من 10. ووجّه البيانات إلى مساحة عمل واحدة مركزية ما أمكن؛ إضافة مساحتين كوجهة يكرر البيانات ويضاعف التكلفة.

```mermaid
flowchart LR
    subgraph OnPrem["المقر"]
      S1["DC01 (Arc + AMA)"]
      S2["FS01 (Arc + AMA)"]
    end
    V["VM01 في Azure (AMA)"]
    R1["DCR: dcr-win-baseline<br/>System/Application Error+<br/>CPU/Memory/Disk كل 60 ث"]
    R2["DCR: dcr-dc-extra<br/>Directory Service + DFS Replication"]
    S1 -- "DCRA" --> R1
    S2 -- "DCRA" --> R1
    V -- "DCRA" --> R1
    S1 -- "DCRA" --> R2
    R1 --> LA["Log Analytics: Event / Perf"]
    R2 --> LA
    R1 --> M["Azure Monitor Metrics"]
```

#### مثال عملي

ملف تعريف قاعدة `dcr-dc-extra.json` (مقتطف) يجمع أحداث خطأ من System وأحداث نسخ AD الحرجة وعدادين:

```json
{
  "location": "westeurope",
  "kind": "Windows",
  "properties": {
    "dataSources": {
      "windowsEventLogs": [{
        "name": "dcEvents",
        "streams": ["Microsoft-Event"],
        "xPathQueries": [
          "System!*[System[(Level=1 or Level=2)]]",
          "Directory Service!*[System[(EventID=1311 or EventID=1988 or EventID=2042 or EventID=2095)]]",
          "DFS Replication!*[System[(Level=1 or Level=2 or Level=3)]]"
        ]
      }],
      "performanceCounters": [{
        "name": "dcPerf",
        "streams": ["Microsoft-Perf"],
        "samplingFrequencyInSeconds": 60,
        "counterSpecifiers": [
          "\\Processor(_Total)\\% Processor Time",
          "\\LogicalDisk(*)\\% Free Space"
        ]
      }]
    },
    "destinations": {
      "logAnalytics": [{
        "name": "lawCorp",
        "workspaceResourceId": "/subscriptions/<sub-id>/resourceGroups/rg-monitor/providers/Microsoft.OperationalInsights/workspaces/law-corp-monitor"
      }]
    },
    "dataFlows": [{
      "streams": ["Microsoft-Event", "Microsoft-Perf"],
      "destinations": ["lawCorp"]
    }]
  }
}
```

اختبار استعلام XPath محلياً على DC01 قبل النشر:

```powershell
Get-WinEvent -LogName 'Directory Service' -MaxEvents 5 `
  -FilterXPath '*[System[(EventID=1311 or EventID=1988 or EventID=2042 or EventID=2095)]]'
```

إذا ظهرت أحداث أو رسالة «No events were found…» فالصيغة صحيحة؛ أما «The specified query is invalid» فخطأ صيغة.

إنشاء القاعدة وربطها بـ Server Arc عبر Azure CLI:

```bash
az monitor data-collection rule create --resource-group rg-monitor \
  --name dcr-dc-extra --location westeurope --rule-file dcr-dc-extra.json

az monitor data-collection rule association create --name dc01-dc-extra \
  --rule-id "/subscriptions/<sub-id>/resourceGroups/rg-monitor/providers/Microsoft.Insights/dataCollectionRules/dcr-dc-extra" \
  --resource "/subscriptions/<sub-id>/resourceGroups/rg-arc/providers/Microsoft.HybridCompute/machines/DC01"
```

التحقق بعد دقائق في مساحة العمل:

```kusto
Event
| where Computer startswith "DC01" and TimeGenerated > ago(1h)
| summarize Count = count() by EventLog, EventID
| order by Count desc
```

ملاحظة: إنشاء الارتباط وحده لا يثبت الـ Agent؛ إذا أُنشئ بالأوامر فتأكد أن امتداد `AzureMonitorWindowsAgent` مثبت على مورد Arc (بوابة Azure تثبته تلقائياً عند إضافة الجهاز من تبويب Resources).

#### الأخطاء الشائعة

- إنشاء DCR وارتباط دون تثبيت AMA على الـ Server، أو محاولة ربط Server في المقر غير ممكّن بـ Arc.
- نسيان الـ Prefix `LogName!` في استعلام XPath المخصص، أو استخدام دوال غير مدعومة مثل `contains`.
- جمع كل أحداث Information وكل Security، فترتفع فاتورة الإدخال دون فائدة.
- إضافة مساحتي عمل كوجهتين دون حاجة، فتُكرر البيانات والتكلفة.
- البحث عن أحداث Security في الجدول `SecurityEvent` بينما القاعدة العادية ترسلها إلى `Event`.
- توقع أن DCR تُطبق على مستوى مساحة العمل تلقائياً كما في الـ Agent القديم؛ لا بيانات دون ارتباط بكل جهاز.

#### استكشاف الأعطال

1. **لا بيانات إطلاقاً من الـ Server:** استعلم `Heartbeat` واقرأ العمود `Category`؛ إن غاب الـ Server فالـ Agent لا يعمل أو لا يصل: تحقق من حالة الامتداد في بوابة Azure (*Extensions*) ومن اتصال Arc (`azcmagent show`) ومن الوصول إلى نقاط النهاية `global.handler.control.monitor.azure.com` ونقطة المنطقة ونقطة مساحة العمل `<workspace-id>.ods.opinsights.azure.com`، مباشرة أو عبر الـ Proxy إن وجد.
2. **نبضات القلب موجودة لكن لا أحداث:** الارتباط غير موجود أو يشير لقاعدة أخرى (`az monitor data-collection rule association list --resource <id>`)، أو استعلام XPath لا يطابق شيئاً.
3. **عدادات مفقودة:** مسار العداد خاطئ أو المثيل غير موجود؛ اختبره بـ `Get-Counter`.
4. **تأخير:** الإدخال يتأخر عادة دقائق؛ لا تحكم بالفشل في أول دقيقة.
5. **أداة المساعدة:** تتوفر أداة استكشاف أعطال لـ AMA (Azure Monitor Agent Troubleshooter) تُشغَّل على الجهاز وتجمع حالته؛ طريقة تشغيلها تختلف بين Azure وArc وحسب الإصدار.

#### نقاط مهمة للامتحان

- DCR تعرّف المصادر والوجهات والتدفقات والتحويلات؛ DCRA تربطها بالجهاز بعلاقة متعدد إلى متعدد.
- AMA هو الـ Agent الحالي؛ Servers المقر تحتاج Azure Arc أولاً؛ MMA متوقف.
- الأحداث إلى الجدول `Event`، والعدادات إلى `Perf` و/أو Azure Monitor Metrics.
- XPath بصيغة `LogName!XPath`، بجزء محدود من XPath 1.0، دون Analytic/Debug، واختباره بـ `Get-WinEvent -FilterXPath`.
- DCE ليست مطلوبة للأحداث والعدادات العادية؛ تلزم أساساً مع Private Link.
- النشر على نطاق واسع بـ Azure Policy، والتحويلات KQL لتقليل التكلفة.

#### أسئلة مراجعة

1. 40 Server في المقر، وتريد جمع أحداث Error من System إلى Log Analytics. ما الترتيب الصحيح للخطوات؟
   <details><summary>الإجابة</summary>تمكين الـ Servers بـ Azure Arc، ثم إنشاء DCR بمصدر أحداث Windows ووجهة مساحة العمل، وإضافة الـ Servers في تبويب Resources (فيُثبت AMA ويُنشأ الارتباط)، أو استخدام Azure Policy للتثبيت والربط تلقائياً.</details>
2. تريد جمع الحدث 4740 فقط من سجل Security على الـ Domain Controllers. ما استعلام XPath؟
   <details><summary>الإجابة</summary>`Security!*[System[(EventID=4740)]]` في الوضع Custom، بعد اختباره بـ `Get-WinEvent -LogName Security -FilterXPath '*[System[(EventID=4740)]]'`.</details>
3. الـ Domain Controllers تحتاج كل ما تجمعه القاعدة العامة إضافة إلى سجل Directory Service. هل تنسخ القاعدة العامة؟
   <details><summary>الإجابة</summary>لا حاجة؛ أنشئ قاعدة إضافية لسجل Directory Service واربط الـ Domain Controllers بالقاعدتين معاً، لأن الجهاز يمكن أن يرتبط بعدة قواعد.</details>
4. نبضات القلب تصل من FS01 لكن الجدول `Perf` فارغ له. ما أول ما تتحقق منه؟
   <details><summary>الإجابة</summary>وجود ارتباط بين FS01 وقاعدة فيها مصدر عدادات الأداء بوجهة مساحة العمل نفسها، ثم صحة مسارات العدادات ونوع المنصة في القاعدة.</details>
5. فريق الأمن يبحث عن أحداث Security في `SecurityEvent` ولا يجدها مع أن القاعدة تجمعها. لماذا؟
   <details><summary>الإجابة</summary>القاعدة العادية لأحداث Windows ترسل إلى الجدول `Event`؛ الجدول `SecurityEvent` يُملأ عبر موصل Microsoft Sentinel الخاص بأحداث الأمان عبر AMA.</details>

#### اللابات وبنك الأسئلة

- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/az-802/7.1.f.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html). أقرب مادة هي [الوحدة 05-04: التدقيق وسجلات الأحداث](../../../windows-server/05-security-and-troubleshooting/04-auditing-and-event-logs/README.md) التي تشرح WEF بوصفه البديل المحلي، و[Lab 05-04-01: التدقيق المتقدم وWindows Event Forwarding](../../../windows-server/05-security-and-troubleshooting/04-auditing-and-event-logs/labs/win-lab-05-04-advanced-audit-and-wef/README.md) — المستوى الأساسي.
- أقسام مرتبطة: [2.2.a Servers Azure Arc](02-hybrid-workloads.md#topic-2.2.a)، و[2.2.c امتدادات الأجهزة على Servers خارج Azure](02-hybrid-workloads.md#topic-2.2.c)، و[7.1.e سجلات الأحداث](#topic-7.1.e)، و[7.1.g التنبيهات](#topic-7.1.g)، و[7.1.h VM Insights](#topic-7.1.h).
- Labs إضافية لهذا الموضوع: [WIN 06-06-02](../../../windows-server/06-hybrid-and-azure/06-hybrid-security-and-monitoring/labs/win-lab-06-06-02-ama-dcr-alerts-and-vm-insights/README.md) (أساسي)، [WIN 06-06-04](../../../windows-server/06-hybrid-and-azure/06-hybrid-security-and-monitoring/labs/win-lab-06-06-04-dcr-design-and-vm-insights-operations/README.md) (متوسط)، [WIN 06-06-06](../../../windows-server/06-hybrid-and-azure/06-hybrid-security-and-monitoring/labs/win-lab-06-06-06-azure-monitoring-fault-hunt/README.md) (متقدم).

<a id="topic-7.1.g"></a>
### 7.1.g — إنشاء التنبيهات (Create alerts)

#### الشرح

تحت الهدف 7.1، المراقبة التي لا تنبّه أحداً تبقى سجلاً تاريخياً فقط. **التنبيه (Alert)** يحوّل البيانات إلى فعل: يقيّم شرطاً على فترات، وعندما يتحقق يُطلق إشعاراً أو إجراءً آلياً. في سياق AZ-802 يغطي الموضوع جانبين: تنبيهات **Azure Monitor** لأجهزة Azure وServers Arc (الجانب الأهم)، والتنبيهات **المحلية** في Windows Server.

**مكونات قاعدة التنبيه (Alert rule) في Azure Monitor:**

- **النطاق (Scope):** المورد المراقَب: VM، أو Resource Group أو Subscription (للتنبيهات المترية على عدة أجهزة في المنطقة نفسها)، أو مساحة عمل Log Analytics.
- **الإشارة والشرط (Signal / Condition):** ما يُقاس ومتى يُعد مخالفة.
- **الإجراءات (Actions):** **مجموعة إجراءات (Action group)** أو أكثر.
- **التفاصيل:** الاسم، و**الخطورة (Severity)** من **Sev0 (Critical)** وSev1 (Error) وSev2 (Warning) وSev3 (Informational) إلى **Sev4 (Verbose)**، وخيار الحل التلقائي.

**أنواع التنبيهات الأهم للـ Servers:**

| النوع | الإشارة | مثال للـ Server | ملاحظات |
|---|---|---|---|
| **Metric alert** | Metrics المنصة أو Metrics الضيف | `Percentage CPU` لجهاز Azure فوق 85% لمدة 15 دقيقة | سريع، عتبات ثابتة (Static) أو ديناميكية (Dynamic) يتعلمها من التاريخ؛ متعدد الموارد للأجهزة في منطقة واحدة |
| **Log search alert** | استعلام KQL على Log Analytics | لا نبض قلب من Server Arc منذ 10 دقائق؛ الحدث 2042 على DC | مرن جداً؛ يحدد تكرار التقييم وفترة البيانات وعدد المخالفات |
| **Activity log alert** | سجل النشاط في الـ Subscription | حذف VM أو إيقافه؛ تنبيهات Service Health وResource Health | لعمليات الإدارة وصحة الخدمة لا لأداء الضيف |

**ملاحظة لـ Servers Arc:** مورد الـ Server الممكّن بـ Arc لا يملك Metrics منصة للمعالج والذاكرة كجهاز Azure، فتنبيهات أداء Servers المقر تُبنى عادة على **سجلات** (`Perf` أو `InsightsMetrics` أو `Heartbeat` أو `Event`) بقواعد Log search. ودعم إرسال Metrics الضيف من Servers Arc إلى Azure Monitor Metrics محدود ويختلف حسب الوثائق الحالية، لذلك فالأسلوب المضمون لها هو تنبيهات Log search.

**مجموعة الإجراءات (Action group):** مورد قابل لإعادة الاستخدام عبر قواعد كثيرة، فيه **الإشعارات** (بريد إلكتروني، SMS، إشعار تطبيق Azure، مكالمة صوتية، أو بريد لدور Azure Resource Manager) و**الإجراءات** (Automation runbook، Azure Function، Logic App، Webhook وSecure webhook، ITSM، Event Hub). مثال: تنبيه امتلاء قرص يرسل بريداً ويشغّل Automation runbook على Hybrid Runbook Worker ينظف الملفات المؤقتة (الموضوع 2.2.e).

**قواعد معالجة التنبيهات (Alert processing rules):** تطبَّق على التنبيهات بعد إطلاقها: **كتم الإشعارات (Suppression)** أثناء نافذة صيانة مجدولة (مثلاً ليلة التحديثات الشهرية)، أو **إضافة مجموعة إجراءات** لكل التنبيهات في نطاق دون تعديل كل قاعدة. الكتم لا يمنع إطلاق التنبيه نفسه، بل يمنع الإجراءات.

**حالة التنبيه:** لكل تنبيه **حالة الشرط (Monitor condition)**: *Fired* ثم *Resolved* عند زوال الشرط في القواعد ذات الحالة (Stateful)، و**حالة المعالجة (Alert state)** التي يغيرها الفريق: *New* ثم *Acknowledged* ثم *Closed*. والقواعد عديمة الحالة (Stateless) تُطلق في كل تقييم يتحقق فيه الشرط، فقد تكرر الإشعار.

**التنبيهات الموصى بها:** عند تفعيل المراقبة المحسنة لجهاز Azure تعرض بوابة Azure مجموعة **Recommended alert rules** جاهزة (معالج، ذاكرة متاحة، مساحة قرص، توفر الجهاز) قابلة للتعديل، وهي بداية جيدة.

**التنبيهات المحلية في Windows Server** (عند غياب السحابة أو بجانبها): تنبيهات **مجموعات جامعي البيانات** (7.1.b)، و**المهام المرفقة بالأحداث** في Event Viewer (7.1.e)، و**إجراءات System Insights** (7.1.d)، وتنبيهات **File Server Resource Manager (FSRM)** للحصص (بريد وحدث وأمر). هذه تعمل لكل Server على حدة.

```mermaid
flowchart LR
    D["بيانات: Metrics / Logs / Activity log"] --> R["Alert rule<br/>Scope + Condition + Severity"]
    R -- "Fired" --> P{"Alert processing rule"}
    P -- "نافذة صيانة" --> X["كتم الإجراءات"]
    P -- "خارج النافذة" --> A["Action group"]
    A --> E["Email / SMS / Push"]
    A --> W["Runbook / Function / Logic App / Webhook"]
    R -- "زال الشرط" --> S["Resolved"]
```

#### مثال عملي

**1. مجموعة إجراءات بالبريد (Azure CLI):**

```bash
az monitor action-group create --resource-group rg-monitor \
  --name ag-ops-email --short-name opsmail \
  --action email ops-team ops@corp.example.com
```

**2. تنبيه مترّي لجهاز Azure `VM-APP01`:** متوسط المعالج فوق 85% في نافذة 15 دقيقة، يُقيّم كل 5 دقائق، بخطورة 2:

```bash
VMID=$(az vm show -g rg-app -n VM-APP01 --query id -o tsv)
AGID=$(az monitor action-group show -g rg-monitor -n ag-ops-email --query id -o tsv)
az monitor metrics alert create --resource-group rg-app --name "VM-APP01 CPU > 85" \
  --scopes "$VMID" --condition "avg Percentage CPU > 85" \
  --window-size 15m --evaluation-frequency 5m --severity 2 \
  --action "$AGID" --description "CPU sustained above 85 percent"
```

**3. تنبيه سجلات لانخفاض مساحة القرص على Servers Arc** (بوابة Azure: *Monitor* ← *Alerts* ← *Create* ← *Alert rule* ← النطاق مساحة العمل `law-corp-monitor` ← *Custom log search*):

```kusto
Perf
| where ObjectName == "LogicalDisk" and CounterName == "% Free Space"
| where InstanceName matches regex "^[A-Z]:$"
| summarize FreePct = avg(CounterValue) by Computer, InstanceName, bin(TimeGenerated, 15m)
| where FreePct < 10
```

الإعداد: *Measure* = Table rows، *Aggregation granularity* = 15 دقيقة، والتقسيم بالأبعاد (*Split by dimensions*) على `Computer` و`InstanceName` حتى يُطلق تنبيه مستقل لكل قرص، والشرط *Greater than 0*، و*Frequency of evaluation* = 15 دقيقة، والخطورة Sev2، ومجموعة الإجراءات `ag-ops-email`.

**4. كتم ليلة التحديث:** *Alerts* ← *Alert processing rules* ← *Create* ← النطاق الـ Resource Group `rg-arc` ← *Rule type*: *Suppress notifications* ← الجدول: نافذة لمرة واحدة (Specific time) تغطي ليلة التحديث من 22:00 إلى 02:00 بالتوقيت المحلي، أو تكرار أسبوعي إن كانت الصيانة أسبوعية (التكرار الشهري يُحدد بأيام من الشهر لا بـ «الثلاثاء الثاني»).

حساب مدة الإنذار: مع نافذة 15 دقيقة وتقييم كل 5 دقائق، أقصى تأخير بين بدء الحمل المستمر وإطلاق التنبيه نحو 15 + 5 = 20 دقيقة، إضافة إلى تأخر الإدخال في التنبيهات المبنية على السجلات.

#### الأخطاء الشائعة

- إنشاء تنبيه بلا مجموعة إجراءات، فيظهر في بوابة Azure فقط ولا يصل لأحد.
- البحث عن Metric `Percentage CPU` لمورد Server Arc كما لجهاز Azure؛ تنبيهات أداء Arc تُبنى على السجلات.
- نافذة قصيرة جداً (دقيقة) لعداد المعالج، فتتوالى الإنذارات الكاذبة من القمم اللحظية.
- تعطيل القواعد يدوياً أثناء الصيانة ثم نسيان إعادتها؛ الأصح قاعدة معالجة تكتم في نافذة محددة.
- عدم تقسيم تنبيه السجلات بالأبعاد، فيُطلق تنبيه واحد لكل الـ Servers، ولا يُطلق تنبيه جديد لـ Server ثانٍ يتعطل ما دام التنبيه الأول قائماً.
- إعطاء كل التنبيهات Sev0 فيفقد الفريق القدرة على ترتيب الأولويات.

#### استكشاف الأعطال

1. **التنبيه لم يُطلق رغم تحقق الشرط ظاهرياً:** شغّل استعلام KQL يدوياً على الفترة نفسها؛ تحقق من النطاق والتجميع وعدد المخالفات المطلوب وتأخر الإدخال.
2. **أُطلق ولم يصل إشعار:** صفحة التنبيه تعرض سجل الإجراءات؛ تحقق من قواعد المعالجة (كتم؟)، ومن عنوان البريد في مجموعة الإجراءات، ومن حدود معدل الإشعارات (مثل حدود SMS والبريد في فترة زمنية).
3. **إنذارات متكررة:** القاعدة عديمة الحالة أو العتبة قريبة من القيمة الطبيعية؛ استخدم عتبات ديناميكية أو نافذة أطول أو «عدد المخالفات من آخر N تقييمات».
4. **تنبيهات Activity log لا تظهر:** تأكد أن النطاق هو الـ Subscription أو المجموعة الصحيحة وأن نوع العملية (Operation name) مطابق.

#### نقاط مهمة للامتحان

- أنواع القواعد: Metric (ثابتة أو ديناميكية)، وLog search (KQL)، وActivity log (بما فيها Service/Resource Health).
- الخطورة من Sev0 (Critical) إلى Sev4 (Verbose).
- Action group قابلة لإعادة الاستخدام: إشعارات (Email/SMS/Push/Voice) وإجراءات (Runbook/Function/Logic App/Webhook/ITSM/Event Hub).
- Alert processing rules: كتم الإشعارات في نوافذ الصيانة أو إضافة مجموعات إجراءات على نطاق.
- Servers Arc: التنبيه على الأداء والتوفر عبر Log search على `Heartbeat` و`Perf`.
- التنبيهات المحلية: DCS alerts، وAttach Task To This Event، وإجراءات System Insights، وFSRM.

#### أسئلة مراجعة

1. تريد تنبيهاً واحداً يغطي كل الـ VMs الحالية والمستقبلية في Resource Group عند ارتفاع المعالج. ما نوع القاعدة ونطاقها؟
   <details><summary>الإجابة</summary>Metric alert متعدد الموارد نطاقه الـ Resource Group ونوع المورد Virtual machines في منطقة واحدة؛ تُضم الأجهزة الجديدة في المجموعة تلقائياً.</details>
2. Servers المقر ممكّنة بـ Arc وترسل `Heartbeat`. كيف تنبه إذا توقف أحدها؟
   <details><summary>الإجابة</summary>Log search alert على مساحة العمل باستعلام يحسب آخر `Heartbeat` لكل `Computer` ويرشح ما هو أقدم من الحد (مثل 10 دقائق)، مع التقسيم بـ `Computer` ومجموعة إجراءات.</details>
3. التحديثات الشهرية تعيد تشغيل كل الـ Servers فتنهال تنبيهات التوقف. كيف تمنع الإشعارات دون حذف القواعد؟
   <details><summary>الإجابة</summary>Alert processing rule بنوع Suppress notifications على النطاق المعني مع جدول متكرر يغطي نافذة الصيانة.</details>
4. تريد عند امتلاء قرص أن يُشغَّل Script تنظيف على الـ Server في المقر تلقائياً. ما الإجراء في مجموعة الإجراءات؟
   <details><summary>الإجابة</summary>Automation runbook يعمل على Hybrid Runbook Worker المثبت على الـ Server أو على Server قريب منه، فيصل إلى الموارد المحلية.</details>
5. ما الفرق بين حالة *Resolved* وحالة *Closed* في تنبيه؟
   <details><summary>الإجابة</summary>*Resolved* حالة الشرط يضعها النظام عند زوال الشرط في القواعد ذات الحالة؛ *Closed* حالة معالجة يضعها الفريق يدوياً بعد التعامل مع التنبيه.</details>

#### اللابات وبنك الأسئلة

- [Lab 05-04-02: تنبيهات مجموعات جامعي البيانات وSystem Insights](../../../windows-server/05-security-and-troubleshooting/04-auditing-and-event-logs/labs/win-lab-05-04-02-perfmon-dcs-and-powershell-logging/README.md) — المستوى المتوسط، ويغطي الجانب المحلي من التنبيهات.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/az-802/7.1.g.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).
- [الوحدة 05-04: التدقيق وسجلات الأحداث](../../../windows-server/05-security-and-troubleshooting/04-auditing-and-event-logs/README.md).
- أقسام مرتبطة: [2.2.e كتيبات Azure Automation](02-hybrid-workloads.md#topic-2.2.e)، و[7.1.c WAC والتنبيهات](#topic-7.1.c)، و[7.1.f قواعد جمع البيانات](#topic-7.1.f)، و[7.1.h VM Insights](#topic-7.1.h).
- Labs إضافية لهذا الموضوع: [WIN 06-06-02](../../../windows-server/06-hybrid-and-azure/06-hybrid-security-and-monitoring/labs/win-lab-06-06-02-ama-dcr-alerts-and-vm-insights/README.md) (أساسي)، [WIN 06-06-06](../../../windows-server/06-hybrid-and-azure/06-hybrid-security-and-monitoring/labs/win-lab-06-06-06-azure-monitoring-fault-hunt/README.md) (متقدم).

<a id="topic-7.1.h"></a>
### 7.1.h — مراقبة أداء أجهزة Azure الافتراضية باستخدام VM Insights (Monitor Azure Virtual Machines performance by using VM Insights)

#### الشرح

تحت الهدف 7.1، **VM Insights** حل جاهز داخل Azure Monitor يجمع أداء نظام التشغيل الضيف في الـ VMs (وفي Servers Arc أيضاً رغم الاسم) ويعرضه في لوحات وكتب عمل (Workbooks) جاهزة، فلا تحتاج أن تصمم الاستعلامات والرسوم بنفسك. لفهمه يجب التمييز بين نوعين من البيانات:

- **Metrics الـ Host (Host metrics):** يجمعها Azure تلقائياً ومجاناً لكل جهاز Azure من خارج الضيف: `Percentage CPU`، وحركة الشبكة، وعمليات القرص على مستوى المنصة، و`Available Memory Bytes` في بعض الحالات حسب نوع الجهاز. تظهر في *Metrics* وفي صفحة *Overview*. لا تحتاج Agent، لكنها لا ترى ما داخل النظام (مساحة القرص المنطقية، ذاكرة العمليات، الخدمات).
- **بيانات الضيف (Guest data):** من داخل نظام التشغيل، وتحتاج **Azure Monitor Agent (AMA)** وقاعدة جمع بيانات. هذا ما يضيفه VM Insights.

**تجربتان للأداء في بوابة Azure الحالية:** تطورت تجربة المراقبة في بوابة Azure، فعند *Enable* (أو «المراقبة المحسنة») يُعرض خياران (أسماء الخيارات وتفاصيلها تتغير مع تحديثات بوابة Azure):

| المقارنة | الـ Metrics عبر OpenTelemetry (التجربة الأحدث) | المعتمدة على السجلات (VM Insights الكلاسيكي) |
|---|---|---|
| مكان التخزين | Azure Monitor workspace | Log Analytics workspace |
| لغة الاستعلام | PromQL | KQL |
| الجداول | Metrics OpenTelemetry بأسماء موحدة لـ Windows وLinux | `InsightsMetrics` للـ Metrics الافتراضية، و`Perf` للعدادات الإضافية |
| التكلفة | حسب تسعير Azure Monitor workspace الحالي (راجع صفحة التسعير) | تكلفة إدخال وحفظ Log Analytics |
| اللوحات متعددة الأجهزة | لوحة Grafana للـ Metrics الافتراضية | لوحات وكتب عمل VM Insights الكاملة |
| ربط الـ Metrics بالسجلات | استعلامات منفصلة | استعلام KQL واحد |

توجّه وثائق Microsoft الحالية نحو تجربة الـ Metrics المعتمدة على OpenTelemetry، وتبقى التجربة المعتمدة على السجلات لازمة عند الحاجة إلى كتب عمل VM Insights الكاملة أو الربط مع السجلات في استعلام KQL واحد أو وجود استعلامات وتنبيهات قائمة على `InsightsMetrics`. ومعظم مواد التدريب الحالية تشرح التجربة الكلاسيكية، فافهمها جيداً.

**ما يحدث عند تفعيل VM Insights الكلاسيكي:** يُثبت امتداد AMA على الجهاز، وتُنشأ (أو تُختار) **قاعدة جمع بيانات خاصة بـ VM Insights**، يبدأ اسمها عادة بـ `MSVMI-`، ترسل مجموعة ثابتة من مقاييس الأداء إلى الجدول `InsightsMetrics` كل دقيقة تقريباً، ويُربط الجهاز بها. ويمكن تفعيله من صفحة الجهاز (*Monitoring* ← *Insights* في التصميم الأقدم لبوابة Azure، أو *Monitor* في التصميم الأحدث)، أو مركزياً من *Monitor* ← *Insights* ← *Virtual Machines*، أو على نطاق واسع بـ **Azure Policy** (مبادرات Enable Azure Monitor for VMs with AMA).

**عرض الأداء (Performance):** في *Monitor* ← *Virtual Machines* ← *Performance* تُعرض لوحات «أعلى N» (Top N) عبر كل الأجهزة، ورسوم لكل جهاز تشمل: **CPU Utilization %**، و**Available Memory**، و**Logical Disk IOPS**، و**Logical Disk MB/s**، و**Logical Disk Latency (ms)**، و**Max Logical Disk Used %**، و**Bytes Sent Rate** و**Bytes Received Rate**. لكل رسم تختار المئين (Percentile): Avg وP50 وP90 وP95 وMax وMin، فترى مثلاً أن P95 لزمن القرص مرتفع رغم أن المتوسط طبيعي. وتعرض قائمة الأجهزة جدولاً قابلاً للترتيب يحدد الجهاز الأكثر ضغطاً بسرعة، ومنه تقفز إلى صفحة الجهاز أو إلى السجلات.

**الخريطة (Map) والاعتماديات:** ميزة Map تعرض العمليات والاتصالات الواردة والصادرة بين الأجهزة وتحتاج **Dependency agent** إضافة إلى AMA، وتكتب في جداول مثل `VMProcess` و`VMConnection`. أعلنت Microsoft إيقاف (Retirement) ميزة Map وDependency agent في **30 يونيو 2028**، وتقلّص إتاحة تفعيلها لأجهزة جديدة قبل ذلك، وتوصي بعدم استخدامها في نشر جديد. اعرفها للامتحان ولا تبنِ عليها تصميماً جديداً.

**كتب العمل (Workbooks):** VM Insights يأتي بكتب عمل جاهزة للأداء ولمقارنة الأجهزة، قابلة للنسخ والتعديل، وكلها مبنية على KQL فوق `InsightsMetrics`.

**التنبيهات:** على بيانات VM Insights تُنشأ قواعد Log search (الموضوع 7.1.g)، وعند تفعيل المراقبة المحسنة تقترح بوابة Azure تنبيهات موصى بها. **أداة تشخيص الأداء (Performance Diagnostics)** لأجهزة Azure تكمل VM Insights عندما تحتاج جمعاً تفصيلياً لمرة واحدة لمشكلة قائمة.

```mermaid
flowchart LR
    VM["VM-APP01 (Azure)"] -- "Host metrics (تلقائي)" --> PM["Platform Metrics"]
    VM -- "AMA" --> DCR["DCR: MSVMI-law-corp-monitor"]
    ARC["FS01 (Arc)"] -- "AMA" --> DCR
    DCR --> LA["Log Analytics: InsightsMetrics"]
    LA --> P["Monitor > Virtual Machines > Performance<br/>Top N / P95 / Workbooks"]
    LA --> AL["Log search alerts"]
    VM -. "اختياري: OpenTelemetry" .-> AMW["Azure Monitor workspace (PromQL)"]
```

#### مثال عملي

تفعيل VM Insights الكلاسيكي لجهاز `VM-APP01` من بوابة Azure: صفحة الجهاز ← *Monitoring* ← *Insights* (أو *Monitor* ← *Configure*/*Enable* حسب تصميم بوابة Azure) ← اختيار التجربة المعتمدة على السجلات ← *Data collection rule*: إنشاء قاعدة جديدة بمساحة العمل `law-corp-monitor` ودون تفعيل *Processes and dependencies (Map)* ← *Configure*. بعد 10–15 دقيقة تقريباً تبدأ البيانات بالظهور.

استعلام يقارن المعالج والذاكرة المتاحة لكل الأجهزة في آخر 24 ساعة:

```kusto
InsightsMetrics
| where TimeGenerated > ago(24h)
| where (Namespace == "Processor" and Name == "UtilizationPercentage")
     or (Namespace == "Memory" and Name == "AvailableMB")
| summarize P95 = percentile(Val, 95), Avg = avg(Val) by Computer, Namespace, Name
| order by Computer asc
```

```text
Computer                     Namespace  Name                    P95     Avg
FS01.corp.example.com        Memory     AvailableMB             2210    3480
FS01.corp.example.com        Processor  UtilizationPercentage   38.5    17.2
VM-APP01                     Memory     AvailableMB             410     1290
VM-APP01                     Processor  UtilizationPercentage   91.3    63.8
```

مخرجات تمثيلية. القراءة: `VM-APP01` يصل في P95 إلى 91% معالجاً بينما تنخفض الذاكرة المتاحة إلى 410 MB؛ الجهاز صغير على حمله، والقرار المحتمل تغيير الحجم (الموضوع 3.2.b) بعد التحقق من العملية المسببة.

التحقق من الارتباط بقاعدة VM Insights عبر CLI:

```bash
VMID=$(az vm show -g rg-app -n VM-APP01 --query id -o tsv)
az monitor data-collection rule association list --resource "$VMID" -o table
```

#### الأخطاء الشائعة

- الظن أن `Percentage CPU` في *Metrics* يغني عن VM Insights؛ هو Metric على مستوى الـ Host لا يرى مساحة القرص المنطقية ولا تفاصيل الضيف.
- تفعيل Map وDependency agent في نشر جديد رغم إعلان الإيقاف.
- البحث عن بيانات VM Insights في `Perf` بينما الـ Metrics الافتراضية في `InsightsMetrics`.
- الحكم بالمتوسط وحده؛ P95 وMax تكشف الذروات التي يعاني منها المستخدمون.
- نسيان أن Servers المقر تحتاج Arc قبل أن تظهر في VM Insights.
- تفعيل الجهاز بقاعدة تشير إلى مساحة عمل مختلفة عن مساحة الفريق، فلا تظهر الأجهزة معاً في اللوحة.

#### استكشاف الأعطال

1. **الجهاز يظهر «Not monitored» أو بلا بيانات:** تحقق من امتداد `AzureMonitorWindowsAgent` (حالة *Provisioning succeeded*)، ومن الهوية المُدارة، ومن ارتباط قاعدة `MSVMI-`، ومن `Heartbeat`.
2. **بيانات أداء تظهر لكن الخريطة فارغة:** Map يحتاج Dependency agent والخيار مفعّل في القاعدة، وهي ميزة في طور الإيقاف.
3. **فجوات في الرسوم:** انقطاع الـ Agent أو إعادة تشغيل؛ قارن بـ `Heartbeat` وسجل النشاط (Activity log) للجهاز.
4. **امتداد AMA فاشل على جهاز Azure:** راجع Azure VM Agent على الجهاز وسجلاته (الموضوع 7.2.f).

#### نقاط مهمة للامتحان

- Metrics الـ Host تلقائية ومجانية؛ بيانات الضيف تحتاج AMA وDCR.
- VM Insights الكلاسيكي: قاعدة `MSVMI-*`، والجدول `InsightsMetrics`، وKQL، ويعمل مع أجهزة Azure وScale sets وServers Arc.
- عرض Performance: CPU Utilization % وAvailable Memory وLogical Disk IOPS/MB/s/Latency وMax Logical Disk Used % وBytes Sent/Received، مع المئين (P50/P90/P95/Max).
- Map وDependency agent: يتوقفان في 30 يونيو 2028، ولا يُبنى عليهما نشر جديد.
- التجربة الحديثة: Metrics OpenTelemetry في Azure Monitor workspace مع PromQL.
- التفعيل على نطاق واسع بـ Azure Policy.

#### أسئلة مراجعة

1. فريق التطبيقات يشكو أن صفحة *Overview* للجهاز لا تعرض مساحة القرص `D:` الحرة. ماذا تفعل؟
   <details><summary>الإجابة</summary>تفعيل VM Insights (أو المراقبة المحسنة) لتثبيت AMA وجمع Metrics الضيف؛ مساحة القرص المنطقية لا تظهر في Metrics الـ Host.</details>
2. تريد أن تُضم كل الأجهزة الجديدة في الـ Subscription إلى VM Insights تلقائياً. ما الأداة؟
   <details><summary>الإجابة</summary>Azure Policy بمبادرة تفعيل VM Insights مع AMA وقاعدة جمع البيانات، مع مهمة معالجة (Remediation task) للأجهزة الموجودة.</details>
3. متوسط زمن القرص طبيعي لكن المستخدمين يشكون بطئاً متقطعاً. أي إعداد في عرض Performance يساعد؟
   <details><summary>الإجابة</summary>تغيير المئين إلى P95 أو Max لرسم Logical Disk Latency، لأن المتوسط يخفي الذروات المتقطعة.</details>
4. مهندس جديد يريد تفعيل Map لتوثيق الاعتماديات بين Servers التطبيق. بماذا تنصحه؟
   <details><summary>الإجابة</summary>Map وDependency agent في طريقهما للإيقاف (30 يونيو 2028) وMicrosoft توصي بعدم استخدامهما في نشر جديد؛ يُبحث عن بديل لتوثيق الاعتماديات بدلاً من البناء عليهما.</details>
5. استعلام على `Perf` لا يعيد بيانات VM Insights الافتراضية. لماذا؟
   <details><summary>الإجابة</summary>لأن VM Insights الكلاسيكي يكتب مقاييسه الافتراضية في `InsightsMetrics`؛ الجدول `Perf` للعدادات الإضافية المعرفة في قواعد أخرى.</details>

#### اللابات وبنك الأسئلة

- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/az-802/7.1.h.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html). أقرب مادة هي [الوحدة 04-04: Hyper-V](../../../windows-server/04-infrastructure-services/04-hyper-v/README.md) لمفاهيم أداء الـ VMs، و[Lab 05-04-02: خط أساس PerfMon](../../../windows-server/05-security-and-troubleshooting/04-auditing-and-event-logs/labs/win-lab-05-04-02-perfmon-dcs-and-powershell-logging/README.md) — المستوى المتوسط — لمفاهيم العدادات نفسها.
- أقسام مرتبطة: [3.2.b إدارة السعة وتغيير الحجم](03-virtual-machines.md#topic-3.2.b)، و[7.1.f قواعد جمع البيانات](#topic-7.1.f)، و[7.1.g التنبيهات](#topic-7.1.g)، و[7.2.e أعطال الأداء](#topic-7.2.e).
- Labs إضافية لهذا الموضوع: [WIN 06-06-02](../../../windows-server/06-hybrid-and-azure/06-hybrid-security-and-monitoring/labs/win-lab-06-06-02-ama-dcr-alerts-and-vm-insights/README.md) (أساسي)، [WIN 06-06-04](../../../windows-server/06-hybrid-and-azure/06-hybrid-security-and-monitoring/labs/win-lab-06-06-04-dcr-design-and-vm-insights-operations/README.md) (متوسط)، [WIN 06-06-06](../../../windows-server/06-hybrid-and-azure/06-hybrid-security-and-monitoring/labs/win-lab-06-06-06-azure-monitoring-fault-hunt/README.md) (متقدم).

<a id="topic-7.2.a"></a>
### 7.2.a — استكشاف أعطال الاتصال (Troubleshoot connectivity issues)

#### الشرح

تحت الهدف 7.2 (استكشاف أعطال Windows Server)، «الـ Server لا يتصل» أكثر الشكاوى شيوعاً وأكثرها غموضاً. السر في المنهجية: انتقل **طبقة بطبقة من الأسفل إلى الأعلى** (أو قسّم المسار نصفين)، ولا تقفز إلى إعادة التشغيل أو تعطيل الـ Firewall. وفي البيئة الهجينة يضاف مسار ثالث: ما بين المقر وAzure.

**الطبقات وأدوات كل منها:**

1. **الطبقة المادية والارتباط:** `Get-NetAdapter` (الحالة Up/Disconnected والسرعة)، و`Get-NetAdapterStatistics` (الأخطاء والـ Packets المرفوضة)؛ في Hyper-V تحقق من ربط محول شبكة الجهاز (VM network adapter) بالـ Virtual Switch الصحيح ومن رقم VLAN عليه (`Get-VMNetworkAdapterVlan`)، وفي فرق NIC وSET من حالة الأعضاء.
2. **العنونة:** `Get-NetIPConfiguration` و`ipconfig /all`: هل العنوان صحيح؟ عنوان يبدأ بـ `169.254` يعني **APIPA**، أي فشل الحصول على عنوان من DHCP (الموضوع 4.2.b). تحقق من الـ Mask والـ Default Gateway، ومن تعارض العناوين (حدث تعارض IP في سجل System).
3. **الـ Neighbors والمسار:** `Get-NetNeighbor` (أو `arp -a`) لجدول ARP، و`Get-NetRoute` و`route print` للـ Routing Table؛ Static Route خاطئ أو Default Gateway على كل من بطاقتي شبكة (NIC) مختلفتين سبب شائع للاتصال غير المتماثل. `Find-NetRoute -RemoteIPAddress` يبين المسار والعنوان المصدر الذي سيُستخدم.
4. **الوصول:** `ping` (ICMP قد يكون محجوباً، ففشله لا يعني انقطاع الخدمة)، و`tracert` لمعرفة أين يتوقف المسار، و`pathping` لنسبة الفقد لكل Hop.
5. **الـ Port والخدمة:** `Test-NetConnection -ComputerName <host> -Port <n>` يختبر TCP مباشرة (`TcpTestSucceeded`)، ومع `-TraceRoute` أو `-InformationLevel Detailed`؛ وعلى الـ Server `Get-NetTCPConnection -State Listen -LocalPort <n>` للتأكد أن الخدمة تستمع فعلاً. انتبه أن `Test-NetConnection` يختبر TCP فقط؛ الـ UDP Ports (DNS 53 وNTP 123 وKerberos 88 بنوعيه) تحتاج أداة أخرى مثل `Resolve-DnsName` أو `w32tm /stripchart`.
6. **الـ Firewall:** `Get-NetConnectionProfile` (هل الملف الشخصي **DomainAuthenticated** أم سقط إلى **Public** فتطبق قواعد أشد؟)، و`Get-NetFirewallRule` مع `Get-NetFirewallPortFilter`، وسجل الـ Firewall `pfirewall.log` بعد تفعيل تسجيل الـ Packets المرفوضة. قاعدة الحظر الصريحة تتغلب على قاعدة السماح (إلا قاعدة سماح مضبوطة لتجاوز الحظر للاتصالات المصادَق عليها بـ IPsec)، وقواعد أمان الاتصال (IPsec) قد تشترط مصادقة لا يملكها الـ Client (الموضوع 6.1.i).
7. **الاسم:** إذا نجح الاتصال بالعنوان وفشل بالاسم فالعطل في حل الأسماء (الموضوع 7.2.b).
8. **الالتقاط:** `pktmon` المدمج أو `netsh trace start capture=yes` ثم `netsh trace stop` لملف `.etl`، يُحلل بأداة تحليل Packets.

**MTU والتجزئة:** أعراض مثل «الاتصال ينجح لكن نقل الملفات الكبيرة أو تسجيل الدخول يتجمد» قد تعني مشكلة MTU على VPN Tunnel. اختبر بـ `ping -f -l <size>` (عدم التجزئة): مع MTU قياسي 1500 يمر الحجم 1472 (1500 − 20 IP Header − 8 ICMP Header).

**البيئة الهجينة وAzure:**

- **مجموعات أمان الشبكة (NSG):** على الـ Subnet وعلى Interface الجهاز؛ يجب السماح في الاثنين. في Azure portal: الـ NIC ← *Effective security rules*.
- **Network Watcher:** *IP flow verify* (هل تسمح NSG بهذا التدفق ومن أي قاعدة؟)، و*Next hop* (أين تذهب الـ Packet: Internet أو VirtualNetworkGateway أو VirtualAppliance أو None)، و*Connection troubleshoot* (اختبار شامل من جهاز إلى وجهة)، و*Effective routes* على الـ Interface لكشف المسارات المعرفة من المستخدم (UDR).
- **VPN/ExpressRoute:** حالة الاتصال في Virtual Network Gateway، وتداخل نطاقات العناوين بين المقر والشبكة الافتراضية، والمسارات المعلنة.
- **Firewall الضيف:** حتى لو سمحت NSG، جدار Windows داخل الجهاز قد يحجب.
- **Azure Bastion وJIT:** إذا كان RDP مغلقاً عمداً بـ JIT فالحل طلب الوصول لا فتح الـ Port (الموضوع 3.2.d).

**Ports مهمة لـ Windows Servers:** DNS 53، وKerberos 88، وNTP 123/UDP، وRPC Endpoint Mapper 135 ثم الـ Ports الديناميكية 49152–65535، وLDAP 389 وLDAPS 636، وSMB 445، وGC 3268/3269، وRDP 3389، وWinRM 5985/5986، وWAC 443 (أو الـ Port الذي اخترته)، وSMB over QUIC 443/UDP.

| العَرَض | الاحتمال الأول | أداة التحقق |
|---|---|---|
| عنوان `169.254.x.x` | فشل DHCP | `ipconfig /renew`، سجل DHCP-Client |
| ping بالعنوان ينجح، بالاسم يفشل | DNS | `Resolve-DnsName` |
| ping ينجح، الخدمة لا | Port أو Firewall أو الخدمة متوقفة | `Test-NetConnection -Port`، `Get-NetTCPConnection` |
| يعمل داخل الـ Subnet فقط | الـ Gateway أو المسار | `Get-NetRoute`، `tracert` |
| بعد نقل الـ Server توقفت قواعد السماح | الملف الشخصي صار Public | `Get-NetConnectionProfile` |
| جهاز Azure لا يُصل إليه من المقر | NSG أو UDR أو VPN | IP flow verify، Next hop |

```mermaid
flowchart TD
    A["الخدمة لا تُصل"] --> B{"Get-NetAdapter: Up؟"}
    B -- "لا" --> B1["كابل / vSwitch / VLAN"]
    B -- "نعم" --> C{"عنوان صحيح؟ (ليس 169.254)"}
    C -- "لا" --> C1["DHCP أو إعداد ثابت"]
    C -- "نعم" --> D{"Test-NetConnection -Port"}
    D -- "نجح" --> E["التطبيق أو المصادقة أو الاسم"]
    D -- "فشل" --> F{"الخدمة تستمع على الخادم؟"}
    F -- "لا" --> F1["تشغيل الخدمة أو إعدادها"]
    F -- "نعم" --> G["جدار Windows / NSG / المسار"]
```

#### مثال عملي

الـ Client `APP01` (10.20.1.15) لا يصل إلى مشاركة على `FS01` (10.10.2.20) بعد نقل FS01 إلى Subnet جديدة:

```powershell
Test-NetConnection FS01.corp.example.com -Port 445 -InformationLevel Detailed
```

```text
ComputerName            : FS01.corp.example.com
RemoteAddress           : 10.10.2.20
RemotePort              : 445
NameResolutionResults   : 10.10.2.20
InterfaceAlias          : Ethernet
SourceAddress           : 10.20.1.15
NetRoute (NextHop)      : 10.20.1.1
PingSucceeded           : True
TcpTestSucceeded        : False
```

مخرجات تمثيلية. الاسم يُحل، والمسار يعمل (ping ناجح)، لكن TCP 445 يفشل. على FS01:

```powershell
Get-NetTCPConnection -State Listen -LocalPort 445
Get-NetConnectionProfile | Format-Table InterfaceAlias, NetworkCategory
```

```text
InterfaceAlias NetworkCategory
-------------- ---------------
Ethernet                Public
```

الخدمة تستمع، لكن الملف الشخصي **Public** لأن خدمة تحديد موقع الشبكة (NLA) لم تكتشف الـ Domain على الشبكة الجديدة، وقاعدة *File and Printer Sharing (SMB-In)* مفعلة لملف Domain فقط. السبب الجذري: الـ Server لا يصل إلى Domain Controller من الشبكة الجديدة (أو DNS خاطئ). نصلح DNS على المحول ثم نعيد اكتشاف الشبكة:

```powershell
Set-DnsClientServerAddress -InterfaceAlias Ethernet -ServerAddresses 10.10.0.10,10.10.0.11
Restart-Service NlaSvc -Force
Get-NetConnectionProfile   # يجب أن يظهر DomainAuthenticated
```

ثم نعيد `Test-NetConnection` فيظهر `TcpTestSucceeded : True`. لا نغيّر الملف الشخصي إلى Private يدوياً لأن ذلك يخفي السبب.

اختبار MTU عبر VPN Tunnel إلى Azure: `ping 10.50.0.4 -f -l 1472` يفشل بـ «Packet needs to be fragmented but DF set» بينما `-l 1372` ينجح؛ أي أن MTU المسار نحو 1372 + 28 = 1400، فيُضبط MSS أو MTU على أجهزة الـ Tunnel حسب توصية المصنع.

#### الأخطاء الشائعة

- اعتبار فشل `ping` دليلاً على انقطاع الـ Server، مع أن ICMP كثيراً ما يكون محجوباً بالـ Firewall أو بـ Policy المؤسسة.
- تعطيل جدار Windows بالكامل «للتجربة» ثم نسيانه.
- استخدام `Test-NetConnection` لاختبار UDP Port.
- تغيير ملف الشبكة إلى Private يدوياً على Server عضو في الـ Domain بدلاً من إصلاح وصوله إلى DC.
- السماح في NSG الـ Interface ونسيان NSG الـ Subnet أو العكس.
- تجاهل UDR يرسل الحركة إلى جهاز Firewall افتراضي يحجبها.
- Default Gateway على كل من بطاقتي شبكة، فتعود الردود من مسار مختلف.

#### استكشاف الأعطال

1. حدد النطاق: مستخدم واحد أم الجميع؟ Server واحد أم Subnet؟ منذ متى وما الذي تغير؟
2. اختبر من أقرب نقطة ثم ابتعد: من الـ Server نفسه (`Test-NetConnection localhost -Port`)، ثم من الـ Subnet نفسها، ثم من شبكة أخرى، ثم من المقر إلى Azure.
3. افحص الخدمة، ثم جدار Windows (`Get-NetFirewallProfile` وسجل الـ Packets المرفوضة)، ثم NSG وNetwork Watcher.
4. استخدم `pktmon` أو `netsh trace` على الطرفين لترى هل يصل SYN وهل يعود SYN-ACK.
5. وثّق الحل وأضف مراقبة (مثلاً تنبيه على حدث تغيير ملف الشبكة أو اختبار Port دوري).

#### نقاط مهمة للامتحان

- `Test-NetConnection -Port` لاختبار TCP؛ `TcpTestSucceeded` و`PingSucceeded` و`NameResolutionResults`.
- عنوان `169.254.x.x` يعني APIPA وفشل DHCP.
- ملف الشبكة Public على Server عضو في الـ Domain يعني غالباً عدم الوصول إلى DC أو DNS خاطئ؛ `Get-NetConnectionProfile` وخدمة NlaSvc.
- Azure: Effective security rules، وIP flow verify، وNext hop، وConnection troubleshoot، وEffective routes.
- اختبار MTU بـ `ping -f -l 1472` لـ MTU 1500.
- Ports مهمة: 53 و88 و123/UDP و135 + 49152–65535 و389/636 و445 و3268 و3389 و5985/5986.

#### أسئلة مراجعة

1. `Test-NetConnection` يعطي `PingSucceeded: False` و`TcpTestSucceeded: True` على الـ Port 3389. هل الـ Server يعمل؟
   <details><summary>الإجابة</summary>نعم؛ الخدمة تُصل عبر TCP، وفشل ping يعني فقط أن ICMP محجوب.</details>
2. جهاز Azure لا يقبل RDP من المقر عبر VPN رغم وجود قاعدة سماح في NSG الـ Interface. ما أول أداة في Network Watcher؟
   <details><summary>الإجابة</summary>IP flow verify من الجهاز بعنوان المصدر في المقر والـ Port 3389، فيبين القاعدة التي تحجب (غالباً NSG الـ Subnet)، ثم Next hop للتحقق من المسار.</details>
3. Server عضو في الـ Domain أُعيد تشغيله فتوقف الوصول إلى مشاركاته، و`Get-NetConnectionProfile` يظهر Public. لماذا؟
   <details><summary>الإجابة</summary>لم تتمكن خدمة NLA من التحقق من الاتصال بالـ Domain (DNS أو DC غير متاح عند الإقلاع)، فطُبق ملف Public الذي لا تشمله قاعدة SMB. الحل إصلاح الوصول إلى DC/DNS ثم إعادة تشغيل NlaSvc.</details>
4. نقل الملفات الصغيرة إلى جهاز Azure عبر VPN ينجح والكبيرة تتجمد. ما الفرضية والاختبار؟
   <details><summary>الإجابة</summary>مشكلة MTU/التجزئة على الـ Tunnel؛ الاختبار بـ `ping -f -l` بأحجام متناقصة لإيجاد أكبر حجم يمر، ثم ضبط MTU/MSS على أجهزة الـ Tunnel.</details>
5. كيف تتحقق أن خدمة على FS01 تستمع فعلاً على الـ Port 8080؟
   <details><summary>الإجابة</summary>`Get-NetTCPConnection -State Listen -LocalPort 8080` على FS01 (أو `netstat -ano`)؛ إن لم يظهر شيء فالمشكلة في الخدمة نفسها لا في الشبكة.</details>

#### اللابات وبنك الأسئلة

- [Lab 03-04-01: خط أساس الـ Firewall بـ GPO والوصول المؤمن بـ IPsec](../../../windows-server/03-network-services/04-windows-firewall/labs/win-lab-03-04-firewall-gpo-ipsec/README.md) — المستوى الأساسي.
- [Lab 03-04-03: تتبع انقطاع الـ Firewall: ملفات الشبكة ونطاق القواعد وأسبقية الحظر وIPsec](../../../windows-server/03-network-services/04-windows-firewall/labs/win-lab-03-04-03-firewall-outage-hunt/README.md) — المستوى المتقدم.
- [Lab 03-02-03: استعادة تجاوز فشل DHCP واحتواء DHCP دخيل](../../../windows-server/03-network-services/02-dhcp-and-ipam/labs/win-lab-03-02-03-dhcp-failover-recovery-rogue/README.md) — المستوى المتقدم.
- [Lab 03-03-03: أعطال RADIUS و802.1X](../../../windows-server/03-network-services/03-nps-radius-and-remote-access/labs/win-lab-03-03-03-radius-8021x-fault-hunt/README.md) — المستوى المتقدم.
- [Lab 01-01-03: استعادة أعطال النشر](../../../windows-server/01-fundamentals/01-installation-and-deployment/labs/win-lab-01-01-03-deployment-fault-recovery/README.md) — المستوى المتقدم.
- [Lab 04-03-03: أعطال مسارات iSCSI](../../../windows-server/04-infrastructure-services/03-iscsi-storage/labs/win-lab-04-03-03-iscsi-path-troubleshooting/README.md)، و[Lab 04-05-03: أعطال الـ Cluster](../../../windows-server/04-infrastructure-services/05-failover-clustering/labs/win-lab-04-05-03-cluster-failure-recovery/README.md)، و[Lab 04-06-03: الاستعادة وإصلاح WSUS Client](../../../windows-server/04-infrastructure-services/06-backup-and-wsus/labs/win-lab-04-06-03-bmr-recovery-and-wsus-client-repair/README.md) — كلها المستوى المتقدم.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/az-802/7.2.a.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html). الوحدة: [03-04 Windows Firewall](../../../windows-server/03-network-services/04-windows-firewall/README.md).
- أقسام مرتبطة: [4.2.b أعطال العنونة في البيئات الهجينة](04-networking.md#topic-4.2.b)، و[3.2.e شبكات أجهزة Azure](03-virtual-machines.md#topic-3.2.e)، و[7.2.b حل الأسماء](#topic-7.2.b).
- Labs إضافية لهذا الموضوع: [WIN 02-04-04](../../../windows-server/02-active-directory/04-fsmo-and-replication/labs/win-lab-02-04-04-dc-connectivity-time-and-replication-triage/README.md) (متوسط).

<a id="topic-7.2.b"></a>
### 7.2.b — استكشاف أعطال حل الأسماء (Troubleshoot name resolution)

#### الشرح

تحت الهدف 7.2، أغلب أعطال AD DS والمشاركات وتسجيل الدخول تبدأ فعلياً من DNS. لكي تستكشف العطل يجب أن تعرف **المسار الذي يسلكه الاسم** على Windows Client:

1. **ملف hosts** (`%SystemRoot%\System32\drivers\etc\hosts`) يُحمَّل في ذاكرة المحلل المؤقتة، فيتغلب على DNS.
2. **ذاكرة المحلل المؤقتة (DNS client cache)** لخدمة DNS Client (`Dnscache`): الإجابات الإيجابية تبقى حتى انتهاء TTL، والسلبية (الاسم غير موجود) تُخزن أيضاً لفترة قصيرة (Negative caching)، فقد يبقى خطأ قديم ظاهراً بعد إصلاحه على الـ Server.
3. **جدول Policy حل الأسماء (Name Resolution Policy Table, NRPT):** قواعد لنطاقات أسماء محددة تفرض DNS Server معيناً أو التحقق بـ DNSSEC (تُنشر بـ GPO أو مع DirectAccess/Always On VPN). قاعدة NRPT تتجاوز ترتيب الـ DNS Servers على المحول.
4. **DNS Servers على المحول** بترتيبها: يُسأل المفضل أولاً، ولا يُنتقل للبديل إلا عند **عدم الرد** (Timeout)، **لا** عند رد «الاسم غير موجود» (NXDOMAIN). لذلك DNS Server مفضل يعطي إجابة خاطئة يكسر الحل حتى لو كان البديل صحيحاً.
5. **لاحقات البحث (Suffix search list):** الاسم القصير (مثل `FS01`) يُلحق به اللاحق الأساسي ثم لاحقات المحول أو القائمة المعرفة بـ GPO. خطأ اللاحقة يجعل الاسم القصير يفشل والاسم الكامل (FQDN) ينجح.
6. **بدائل غير DNS:** LLMNR وNetBIOS (عبر الـ LAN) قد تجيب عند فشل DNS، فيبدو الحل «يعمل أحياناً». كثير من خطوط الأساس الأمنية تعطلها.

**على DNS Server:** المنطقة المحلية (Authoritative) أولاً، ثم ذاكرة الـ Server المؤقتة، ثم **المعيد الشرطي (Conditional forwarder)** إن طابق النطاق، ثم **المعيدات (Forwarders)**، ثم **التلميحات الجذرية (Root hints)** إن سُمح بالرجوع إليها. أسباب الأعطال على الـ Server: سجل قديم (Stale) لم يُنظف لأن **التنظيف (Scavenging)** غير مفعل، أو سجل مكرر بعنوانين، أو منطقة مدمجة في AD لم تُنسخ إلى كل الـ Domain Controllers (نطاق نسخ المنطقة)، أو معيد لا يستجيب، أو Loop بين معيدين يشير كل منهما للآخر، أو فشل تحقق DNSSEC، أو DNS Policy تعيد إجابة مختلفة حسب الـ Subnet (الموضوع 4.1.e).

**سجلات AD الحرجة:** يسجل كل DC سجلات SRV (مثل `_ldap._tcp.dc._msdcs.<domain>` و`_kerberos._tcp.<domain>`) وسجل CNAME باسم `<DSA GUID>._msdcs.<forest>` الذي يعتمد عليه الـ Replication. خدمة Netlogon تكتبها وتحفظ نسخة منها في `%SystemRoot%\System32\config\netlogon.dns`. إذا غابت، فالـ Clients لا تجد DC والنسخ يفشل بأخطاء مثل 8524.

**البيئة الهجينة:** جهاز Azure يستخدم افتراضياً **DNS المقدم من Azure** على العنوان الثابت `168.63.129.16`، الذي لا يعرف منطقة `corp.example.com` في المقر ولا يصل إليه أحد من خارج Azure. الحلول: ضبط DNS Servers الشبكة الافتراضية على Domain Controllers (في Azure أو المقر)، ومعيدات شرطية في المقر لمناطق `privatelink` تشير إلى **Azure DNS Private Resolver** أو إلى DNS في Azure، ومناطق **Private DNS** مرتبطة بالشبكة الافتراضية (الموضوع 4.1.d). أعراض شائعة: نقطة نهاية خاصة (Private endpoint) تُحل إلى عنوانها العام من المقر لأن المعيد الشرطي ناقص؛ أو تغيير DNS Servers للشبكة الافتراضية دون إعادة تشغيل الأجهزة أو تجديد DHCP فيها.

**الأدوات:**

| الأداة | الاستخدام |
|---|---|
| `Resolve-DnsName <name> -Server <ip> -Type <A/SRV/...>` | سؤال Server محدد مباشرة؛ `-DnsOnly` يستبعد LLMNR/NetBIOS، و`-NoHostsFile` يتجاوز hosts |
| `nslookup` | أداة تفاعلية تتجاوز ذاكرة الـ Client وتسأل الـ Server مباشرة |
| `Get-DnsClientCache` / `Clear-DnsClientCache` (`ipconfig /flushdns`) | قراءة ذاكرة الـ Client ومسحها |
| `Get-DnsClientServerAddress` و`Get-DnsClient` | الـ DNS Servers على المحول ولاحقاته |
| `Get-DnsClientNrptPolicy` | قواعد NRPT الفعالة |
| `ipconfig /registerdns` و`nltest /dsregdns` | إعادة تسجيل سجلات الـ Host وسجلات DC |
| `Clear-DnsServerCache` و`Get-DnsServerForwarder` و`Test-DnsServer` | على الـ Server |
| `Set-DnsServerDiagnostics` وقناة `Microsoft-Windows-DNSServer/Analytical` | تسجيل الاستعلامات للتحليل |
| `dcdiag /test:dns /v` | فحص شامل لـ DNS من منظور AD |

```mermaid
flowchart TD
    A["Resolve FS01"] --> H{"hosts / Cache؟"}
    H -- "نعم" --> R["إجابة (قد تكون قديمة)"]
    H -- "لا" --> N{"قاعدة NRPT؟"}
    N -- "نعم" --> NS["الخادم المحدد في القاعدة"]
    N -- "لا" --> P["الخادم المفضل على المحول"]
    P -- "لا رد" --> ALT["الخادم البديل"]
    P -- "NXDOMAIN" --> X["فشل (لا انتقال للبديل)"]
    P --> Z{"Zone محلية؟"}
    Z -- "لا" --> CF["Conditional forwarder / Forwarders / Root hints"]
```

#### مثال عملي

مستخدمو الفرع يصلون إلى `\\FS01` بعنوان قديم بعد ترحيل الـ Server من 10.10.2.20 إلى 10.10.3.20:

```powershell
Resolve-DnsName FS01.corp.example.com -Type A -Server 10.10.0.10 -DnsOnly
```

```text
Name                       Type   TTL   Section    IPAddress
----                       ----   ---   -------    ---------
FS01.corp.example.com      A      1200  Answer     10.10.2.20
FS01.corp.example.com      A      1200  Answer     10.10.3.20
```

مخرجات تمثيلية. يوجد سجلان: القديم لم يُحذف. نفحص طابعه الزمني وإعداد التنظيف:

```powershell
Get-DnsServerResourceRecord -ZoneName corp.example.com -Name FS01 -RRType A -ComputerName DC01 |
    Format-Table HostName, Timestamp, @{n='IP';e={$_.RecordData.IPv4Address}}
Get-DnsServerScavenging -ComputerName DC01
```

إذا كان `ScavengingState` معطلاً، نحذف السجل القديم ونفعّل التنظيف على الـ Server والمنطقة، ثم نمسح ذاكرة الـ Clients:

```powershell
Remove-DnsServerResourceRecord -ZoneName corp.example.com -Name FS01 -RRType A `
    -RecordData 10.10.2.20 -ComputerName DC01 -Force
Set-DnsServerScavenging -ComputerName DC01 -ScavengingState $true -ScavengingInterval 7.00:00:00 -ApplyOnAllZones
Invoke-Command -ComputerName (Get-ADComputer -Filter 'Name -like "BR1-*"').Name { Clear-DnsClientCache }
```

مثال هجين: من المقر `Resolve-DnsName stcorpfiles.file.core.windows.net` يعيد عنواناً عاماً بدل العنوان الخاص للنقطة الخاصة. السبب: لا يوجد معيد شرطي في المقر لـ `file.core.windows.net` (أو `privatelink.file.core.windows.net`) يشير إلى عنوان الوارد في Azure DNS Private Resolver. الإصلاح:

```powershell
Add-DnsServerConditionalForwarderZone -Name file.core.windows.net `
    -MasterServers 10.50.4.4 -ReplicationScope Forest
```

#### الأخطاء الشائعة

- الاختبار بـ `ping` الذي قد ينجح عبر LLMNR/NetBIOS أو hosts بينما DNS معطل؛ استخدم `Resolve-DnsName -DnsOnly`.
- توقع انتقال الـ Client إلى الـ Server البديل عند رد NXDOMAIN.
- وضع عنوان DNS عام (مزود الإنترنت) Server بديلاً على عضو الـ Domain، فتفشل استعلامات AD عشوائياً.
- نسيان التخزين السلبي (Negative caching) بعد إصلاح سجل على الـ Server.
- تفعيل التنظيف على المنطقة دون الـ Server أو العكس؛ يجب الاثنان.
- تغيير DNS الشبكة الافتراضية في Azure دون تجديد إعداد الأجهزة.
- Loop معيدات بين اثنين من الـ Servers، فتنتهي الاستعلامات بـ Timeout.

#### استكشاف الأعطال

1. **حدد الطبقة:** `Resolve-DnsName -DnsOnly -Server <DNS>`؛ إن نجح من الـ Server مباشرة وفشل من الـ Client فالمشكلة في الـ Client (hosts، cache، NRPT، ترتيب الـ Servers، اللاحقات).
2. **اسم قصير يفشل والكامل ينجح:** `Get-DnsClient` ولاحقات GPO.
3. **فشل على الـ Server:** هل المنطقة محلية؟ هل نسخت (نطاق النسخ)؟ هل المعيدات تجيب (`Test-DnsServer -IPAddress <fwd>`)؟ فعّل سجل التحليلات مؤقتاً.
4. **AD:** `dcdiag /test:dns /v /e`، و`nltest /dsgetdc:corp.example.com`، وإعادة التسجيل `nltest /dsregdns` أو إعادة تشغيل Netlogon، ومقارنة `netlogon.dns` بما في المنطقة.
5. **Azure:** إعداد DNS servers للشبكة الافتراضية، وارتباطات مناطق Private DNS، والمعيدات الشرطية في المقر، ونقطة الوارد في Private Resolver.

#### نقاط مهمة للامتحان

- الترتيب: hosts/cache ← NRPT ← الـ Server المفضل ← البديل عند عدم الرد فقط.
- `Resolve-DnsName -Server -Type -DnsOnly` و`Clear-DnsClientCache` و`ipconfig /registerdns` و`nltest /dsregdns`.
- سجلات SRV وCNAME الخاص بـ `_msdcs` أساسية لـ AD؛ نسختها في `netlogon.dns`.
- التنظيف يحتاج تفعيله على الـ Server والمنطقة معاً.
- Azure DNS `168.63.129.16` لا يُصل إليه من المقر؛ المعيد الشرطي إلى Private Resolver لمناطق `privatelink`.
- `dcdiag /test:dns` للفحص الشامل.

#### أسئلة مراجعة

1. عضو Domain إعداده DNS مفضل = DC01 وبديل = عنوان DNS عام. أحياناً يفشل تسجيل الدخول بخطأ «لا يمكن الوصول إلى الـ Domain». لماذا؟
   <details><summary>الإجابة</summary>عندما يتأخر DC01 في الرد ينتقل الـ Client إلى الـ Server العام الذي لا يعرف `corp.example.com`، فيُخزن رد سلبي ويفشل العثور على DC. يجب أن تكون كل الـ DNS Servers المضبوطة على العضو مما يعرف مناطق AD.</details>
2. صححت سجلاً على الـ Server لكن أحد الـ Clients ما زال يرى «الاسم غير موجود». ما الإجراء؟
   <details><summary>الإجابة</summary>مسح ذاكرة الـ Client بـ `Clear-DnsClientCache` (أو انتظار انتهاء التخزين السلبي)، وإن لزم مسح ذاكرة DNS Server الوسيط بـ `Clear-DnsServerCache`.</details>
3. `Resolve-DnsName fs01` يفشل و`Resolve-DnsName fs01.corp.example.com` ينجح. أين الخلل؟
   <details><summary>الإجابة</summary>في لاحقات البحث على الـ Client (اللاحقة الأساسية أو قائمة GPO)؛ تحقق بـ `Get-DnsClient` و`ipconfig /all`.</details>
4. جهاز في Azure لا يحل أسماء `corp.example.com` مع أن VPN إلى المقر يعمل. ما أول ما تفحصه؟
   <details><summary>الإجابة</summary>إعداد DNS servers للشبكة الافتراضية؛ إن كان «Default (Azure-provided)» فلن يعرف المنطقة. يُضبط على Domain Controllers ثم تُجدد إعدادات الجهاز (إعادة تشغيل أو تجديد).</details>
5. فشل نسخ AD بخطأ يدل على فشل بحث DNS (8524). ما السجل الذي تتحقق منه أولاً؟
   <details><summary>الإجابة</summary>سجل CNAME `<DSA GUID>._msdcs.<forest>` للشريك وسجل A الذي يشير إليه؛ وإن غاب يعاد تسجيله بإعادة تشغيل Netlogon أو `nltest /dsregdns` على الشريك.</details>

#### اللابات وبنك الأسئلة

- [Lab 03-01-01: مناطق DNS والنقل الآمن والتوجيه الشرطي وDNSSEC](../../../windows-server/03-network-services/01-dns-server/labs/win-lab-03-01-dns-zones-dnssec/README.md) — المستوى الأساسي.
- [Lab 02-05-01: DNS بين الـ Forests وثقة الـ Forest والتنظيف](../../../windows-server/02-active-directory/05-trusts-and-dns-integration/labs/win-lab-02-05-forest-trust-dns/README.md) — المستوى المتوسط.
- [Lab 03-01-03: تتبع فشل حل الأسماء: سجلات قديمة وتنظيف وLoop معيدات وDNSSEC](../../../windows-server/03-network-services/01-dns-server/labs/win-lab-03-01-03-dns-resolution-failure-hunt/README.md) — المستوى المتقدم.
- [Lab 02-04-03: استعادة فشل النسخ بفقد CNAME](../../../windows-server/02-active-directory/04-fsmo-and-replication/labs/win-lab-02-04-03-replication-failure-recovery/README.md)، و[Lab 02-01-03: فشل DC الدائم وتنظيف DNS](../../../windows-server/02-active-directory/01-adds-deployment/labs/win-lab-02-01-03-dc-failure-metadata-cleanup/README.md)، و[Lab 04-06-03: الاستعادة وإصلاح WSUS Client](../../../windows-server/04-infrastructure-services/06-backup-and-wsus/labs/win-lab-04-06-03-bmr-recovery-and-wsus-client-repair/README.md) — كلها المستوى المتقدم.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/az-802/7.2.b.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html). الوحدة: [03-01 DNS Server](../../../windows-server/03-network-services/01-dns-server/README.md).
- أقسام مرتبطة: [4.1.c إعادة التوجيه الشرطي](04-networking.md#topic-4.1.c)، و[4.1.d DNS الهجين](04-networking.md#topic-4.1.d)، و[7.3.d أعطال النسخ](#topic-7.3.d).

<a id="topic-7.2.c"></a>
### 7.2.c — استكشاف أعطال Windows Update (Troubleshoot Windows Update)

#### الشرح

تحت الهدف 7.2، فشل التحديثات ليس مشكلة واحدة بل سلسلة من المراحل، ولكل مرحلة أدلتها. افهم السلسلة أولاً:

1. **مصدر التحديث:** Microsoft Update مباشرة، أو **WSUS** داخلي، أو **Azure Update Manager** الذي يدير التقييم والتثبيت لأجهزة Azure والـ Arc-enabled Servers (الموضوع 2.2.d)، أو Configuration Manager. على الـ Server يحدد المصدر مفتاح الـ Policy `HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate` (القيم `WUServer` و`WUStatusServer`، و`UseWUServer` تحت المفتاح الفرعي `AU`) الذي يكتبه GPO.
2. **الكشف (Scan/Detection):** خدمة **Windows Update** (`wuauserv`) تتصل بالمصدر وتقارن ما هو مثبت. يعتمد على الشبكة (WSUS على الـ Port 8530 (HTTP) والـ Port 8531 (HTTPS) افتراضياً في الإصدارات الحديثة) والـ Proxy والشهادة عند HTTPS.
3. **التنزيل:** خدمة **BITS** وخدمة **Delivery Optimization**؛ الملفات تُحفظ في `C:\Windows\SoftwareDistribution\Download`.
4. **التثبيت:** عبر **مخزن المكونات (Component store, WinSxS)** وخدمة مثبت الوحدات (TrustedInstaller). سجله الأهم `C:\Windows\Logs\CBS\CBS.log`. تلف مخزن المكونات سبب كلاسيكي للفشل المتكرر.
5. **إعادة التشغيل:** كثير من التحديثات تكتمل عند الإقلاع؛ الـ Server الذي «ينتظر إعادة التشغيل» منذ أسابيع يرفض تحديثات أخرى أو يفشل فيها.

**أين الأدلة؟**

- **سجل الأحداث:** `Microsoft-Windows-WindowsUpdateClient/Operational` (نجاح وفشل كل تحديث مع رمز الخطأ)، وسجل **Setup** في Windows Logs، وسجل System لأحداث الخدمات.
- **`WindowsUpdate.log`:** في الإصدارات الحديثة يكتب الـ Client سجلات ETW في `C:\Windows\Logs\WindowsUpdate\`، والأمر `Get-WindowsUpdateLog` يدمجها في ملف نصي `WindowsUpdate.log` على سطح المكتب لقراءته.
- **`CBS.log` و`DISM.log`:** لمرحلة التثبيت وسلامة مخزن المكونات.
- **WSUS:** تقارير الحاسوب في وحدة WSUS (آخر تقرير حالة، آخر اتصال)، وسجلات IIS على WSUS Server.
- **Azure Update Manager:** نتائج التقييم والتثبيت في Azure portal لكل جهاز (Update history)، وسجلات امتداد التحديث على الجهاز تحت مجلد سجلات الامتدادات (لـ Arc-enabled Servers تحت `C:\ProgramData\GuestConfig\extension_logs\`، ولأجهزة Azure تحت `C:\WindowsAzure\Logs\Plugins\`).

**رموز أخطاء شائعة** (تظهر بالنظام الست عشري):

| الرمز | المعنى العام | اتجاه الحل |
|---|---|---|
| `0x80072EE2` | Timeout في الاتصال | الشبكة، الـ Proxy، الـ Firewall إلى المصدر |
| `0x80072EFD` | تعذر الاتصال بالـ Server | اسم أو عنوان المصدر، DNS، الـ Port |
| `0x80244022` | الـ Server أعاد HTTP 503 (الخدمة غير متاحة) | WSUS Server أو مجموعة تطبيقات IIS متوقفة أو مثقلة |
| `0x80070005` | رفض الوصول | الصلاحيات، برامج الحماية، الـ Policies |
| `0x800F081F` | ملفات المصدر غير موجودة | إصلاح مخزن المكونات بمصدر صحيح |
| `0x8024402C` | تعذر حل اسم الـ Proxy أو الـ Server | إعداد الـ Proxy (`netsh winhttp show proxy`) |

لا تحفظ الرموز كلها؛ اعرف أن الـ Prefix `0x8007` غالباً خطأ Win32 عام، و`0x8024` من مكونات Windows Update نفسها، وابحث عن الرمز الكامل في الوثائق.

**أدوات الإصلاح بالترتيب (من الأقل تدخلاً إلى الأكثر):**

1. التحقق من الخدمات `wuauserv` و`bits` و`cryptsvc` و`TrustedInstaller`.
2. التحقق من المصدر والاتصال: `Test-NetConnection wsus01 -Port 8530`، و`netsh winhttp show proxy` (خدمة Windows Update تعتمد أساساً على Proxy الـ WinHTTP أو المحدد بالـ Policy، لا على إعداد المتصفح للمستخدم).
3. إعادة تشغيل معلقة: أعد التشغيل في نافذة صيانة.
4. إصلاح مخزن المكونات: `DISM /Online /Cleanup-Image /ScanHealth` ثم `/RestoreHealth` (مع `/Source:` و`/LimitAccess` عند عدم الوصول إلى Windows Update، مستخدماً صورة `install.wim` مطابقة للإصدار)، ثم `sfc /scannow` لملفات النظام.
5. إعادة ضبط مكونات الـ Client: إيقاف الخدمات وإعادة تسمية `SoftwareDistribution` و`catroot2` ثم تشغيلها؛ يمسح ذلك سجل التحديثات المحلي الظاهر في Settings، فيُستخدم بعد استنفاد ما سبق.
6. WSUS Clients لا يظهرون أو يظهرون بأسماء مكررة: Servers مستنسخة دون Sysprep تحمل `SusClientId` نفسه في `HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate`؛ يُحذف المعرف ويُعاد الكشف.

**جانب WSUS والـ Server:** امتلاء قرص محتوى WSUS، وقاعدة بيانات WID متضخمة تحتاج صيانة، ومجموعة تطبيقات `WsusPool` في IIS تتوقف بسبب حد الذاكرة (فتظهر أخطاء 503)، ومعالج تنظيف WSUS Server (*Server Cleanup Wizard*) لإزالة التحديثات المستبدلة. وللعلم: أعلنت Microsoft سنة 2024 إهمال (Deprecation) خدمة WSUS؛ فهي باقية ومدعومة في Windows Server 2025 لكن دون ميزات جديدة، والتوجه المعلن إلى Azure Update Manager وحلول السحابة.

**Windows Server 2025 والتحديث الساخن (Hotpatch):** يطبق تحديثات أمنية دون إعادة تشغيل في أشهر محددة، مع إعادة تشغيل في أشهر «الخط الأساسي» (Baseline، كل ربع سنة عادةً). على Windows Server 2025 Datacenter: Azure Edition في Azure يتوفر مباشرة، وعلى Standard/Datacenter في المقر يتطلب Azure Arc وتفعيل خدمة Hotpatch، وهي اليوم دون تكلفة إضافية وفق صفحات Microsoft Learn الحالية. إذا لم تُطبق تحديثات Hotpatch فتحقق من الأهلية (الإصدار، وتفعيل VBS، واتصال Arc وتفعيل خدمة Hotpatch) ومن أن الجهاز على الخط الأساسي الصحيح.

```mermaid
flowchart LR
    A["المصدر<br/>WU / WSUS / Update Manager"] --> B["الكشف<br/>wuauserv"]
    B --> C["التنزيل<br/>BITS / DO"]
    C --> D["التثبيت<br/>CBS / WinSxS"]
    D --> E["إعادة التشغيل"]
    B -. "WindowsUpdateClient/Operational<br/>Get-WindowsUpdateLog" .-> L1["أدلة"]
    D -. "CBS.log / DISM" .-> L1
```

#### مثال عملي

الـ Server `APP02` يفشل في تثبيت التحديث التراكمي كل شهر بينما ينجح على بقية الـ Servers.

```powershell
Get-WinEvent -FilterHashtable @{LogName='Microsoft-Windows-WindowsUpdateClient/Operational'; Level=2} -MaxEvents 3 |
    Format-List TimeCreated, Id, Message
```

```text
TimeCreated : 12/10/2026 3:14:22 AM
Id          : 20
Message     : Installation Failure: Windows failed to install the following update with error 0x800F081F: ...
```

مخرجات تمثيلية. الرمز `0x800F081F` يشير إلى ملفات مصدر مفقودة في مخزن المكونات. ننفذ الإصلاح بمصدر من صورة مطابقة لإصدار الـ Server مركّبة على `E:`:

```powershell
Get-WindowsImage -ImagePath E:\sources\install.wim | Format-Table ImageIndex, ImageName
DISM /Online /Cleanup-Image /ScanHealth
DISM /Online /Cleanup-Image /RestoreHealth /Source:WIM:E:\sources\install.wim:2 /LimitAccess
sfc /scannow
```

ثم نعيد محاولة التحديث ونجمع السجل المقروء:

```powershell
Get-WindowsUpdateLog -LogPath C:\Temp\WindowsUpdate.log
Select-String -Path C:\Temp\WindowsUpdate.log -Pattern 'FATAL|0x8' | Select-Object -Last 10
```

حالة ثانية: 20 Server مستنسخة تظهر في WSUS كجهاز واحد. على كل Server:

```powershell
Stop-Service wuauserv
Remove-ItemProperty -Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate' `
    -Name SusClientId, SusClientIdValidation -ErrorAction SilentlyContinue
Start-Service wuauserv
```

ثم تشغيل كشف جديد من *Settings* أو `sconfig` (خيار التحديثات)، فيُنشأ معرف جديد ويظهر كل Server مستقلاً.

#### الأخطاء الشائعة

- حذف `SoftwareDistribution` كأول خطوة لكل مشكلة، فيضيع الدليل والسجل المحلي.
- إصلاح مخزن المكونات بصورة من إصدار أو لغة مختلفة عن الـ Server.
- ضبط الـ Proxy في إعدادات المستخدم وتوقع أن Windows Update يستخدمه، بينما يعتمد على WinHTTP أو الـ Policy.
- استنساخ Servers دون Sysprep ثم الاستغراب من ظهورها جهازاً واحداً في WSUS.
- تجاهل إعادة التشغيل المعلقة لأسابيع.
- الخلط بين فشل الكشف (شبكة أو مصدر) وفشل التثبيت (CBS ومخزن المكونات).
- افتراض أن Hotpatch يعمل على أي Server 2025 في المقر دون Arc ودون تفعيل خدمة Hotpatch عليه.

#### استكشاف الأعطال

1. **حدد المرحلة** من رسالة الحدث أو من صفحة Windows Update في Settings: كشف أم تنزيل أم تثبيت؟
2. **الكشف:** المصدر في الـ Policy (`gpresult /h` والمفتاح `WindowsUpdate`)، والاتصال بالـ Port، والـ Proxy، والشهادة.
3. **التنزيل:** خدمة BITS، والمساحة، ومحتوى WSUS متوفر وموافق عليه.
4. **التثبيت:** `CBS.log`، و`DISM /ScanHealth` و`/RestoreHealth`، و`sfc`.
5. **Update Manager:** نتيجة آخر تقييم، وحالة امتداد التحديث، ونمط التنسيق (Patch orchestration) المناسب، وسجلات الامتداد، واتصال Arc (`azcmagent show`).
6. **بعد الإصلاح:** تأكد من نجاح التقرير إلى WSUS أو Update Manager، وراقب الشهر التالي.

#### نقاط مهمة للامتحان

- السجلات: `Microsoft-Windows-WindowsUpdateClient/Operational`، و`Get-WindowsUpdateLog`، و`CBS.log`.
- `DISM /Online /Cleanup-Image /RestoreHealth [/Source /LimitAccess]` ثم `sfc /scannow`.
- WSUS: الـ Port 8530 (HTTP) و8531 (HTTPS)، مفاتيح الـ Policy `WUServer`/`UseWUServer`، و`SusClientId` المكرر في الـ Servers المستنسخة.
- `0x800F081F` ملفات مصدر مفقودة، و`0x80244022` WSUS Server غير متاح (503)، و`0x80072EE2` Timeout.
- Windows Update يعتمد على Proxy الـ WinHTTP (`netsh winhttp show proxy`) لا على إعداد المتصفح.
- Azure Update Manager لأجهزة Azure وArc: تقييم وتثبيت وسجل تحديثات في Azure portal.

#### أسئلة مراجعة

1. Server في شبكة معزولة يفشل بـ `0x800F081F` و`DISM /RestoreHealth` يفشل أيضاً. ما الحل؟
   <details><summary>الإجابة</summary>تشغيل `DISM /Online /Cleanup-Image /RestoreHealth /Source:WIM:<path>\install.wim:<index> /LimitAccess` بصورة مطابقة للإصدار واللغة، لأن الـ Server لا يستطيع جلب المكونات من Windows Update.</details>
2. كل WSUS Clients يفشلون فجأة بالخطأ `0x80244022`. أين تبحث؟
   <details><summary>الإجابة</summary>على WSUS Server نفسه: مجموعة التطبيقات `WsusPool` في IIS متوقفة على الأرجح (مثلاً بلوغ حد الذاكرة) فيعيد IIS خطأ 503؛ أعد تشغيلها وعالج السبب (الحد، صيانة قاعدة البيانات).</details>
3. لماذا يُفضل `Get-WindowsUpdateLog` على فتح ملف `WindowsUpdate.log` القديم مباشرة؟
   <details><summary>الإجابة</summary>لأن الـ Client الحديث يكتب سجلات ETW في `C:\Windows\Logs\WindowsUpdate\`، والأمر يحوّلها إلى ملف نصي مقروء؛ الملف القديم لم يعد يُحدَّث.</details>
4. Server ينجح في الكشف من Microsoft Update لكنه لا يرى WSUS رغم GPO. ما الذي تتحقق منه؟
   <details><summary>الإجابة</summary>وصول GPO (`gpresult`)، وقيم `WUServer` و`UseWUServer` في السجل، والاتصال بـ `Test-NetConnection wsus01 -Port 8530`، وخدمة `wuauserv` بعد تحديث الـ Policy.</details>
5. Arc-enabled Server في Azure Update Manager يظهر «فشل» في جولة الصيانة. أين تبدأ؟
   <details><summary>الإجابة</summary>تفاصيل التشغيل في Update history في Azure portal، ثم حالة اتصال Arc (`azcmagent show`) وحالة امتداد التحديث، ثم سجلات الامتداد تحت `C:\ProgramData\GuestConfig\extension_logs\` وسجلات Windows Update على الـ Server.</details>

#### اللابات وبنك الأسئلة

- [Lab 04-06-01: WSUS مع استهداف GPO وWindows Server Backup](../../../windows-server/04-infrastructure-services/06-backup-and-wsus/labs/win-lab-04-06-wsus-and-backup/README.md) — المستوى الأساسي.
- [Lab 04-06-02: Update rings في WSUS والمواعيد النهائية والتقارير](../../../windows-server/04-infrastructure-services/06-backup-and-wsus/labs/win-lab-04-06-02-wsus-rings-and-reporting/README.md) — المستوى المتوسط.
- [Lab 04-06-03: تمرين الاستعادة وإصلاح WSUS Clients الذين لا يرسلون تقارير](../../../windows-server/04-infrastructure-services/06-backup-and-wsus/labs/win-lab-04-06-03-bmr-recovery-and-wsus-client-repair/README.md) — المستوى المتقدم.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/az-802/7.2.c.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html). الوحدة: [04-06 الـ Backup وWSUS](../../../windows-server/04-infrastructure-services/06-backup-and-wsus/README.md).
- أقسام مرتبطة: [2.2.d Azure Update Manager](02-hybrid-workloads.md#topic-2.2.d)، و[7.2.f أعطال الامتدادات وArc](#topic-7.2.f).

<a id="topic-7.2.d"></a>
### 7.2.d — استكشاف أعطال خدمة الوقت (Troubleshoot Time service)

#### الشرح

تحت الهدف 7.2، الوقت في بيئة AD ليس رفاهية: **Kerberos يرفض المصادقة إذا تجاوز الفرق بين ساعة الـ Client وساعة KDC الحد المسموح، وهو 5 دقائق افتراضياً** (إعداد *Maximum tolerance for computer clock synchronization* في Kerberos Policy). وتعتمد عليه أيضاً طوابع الـ Replication والسجلات والشهادات وجداول المهام. خدمة **Windows Time** (`W32Time`) هي التي تزامن الساعة، وأداتها `w32tm`.

**التسلسل الهرمي في الـ Domain (Domain hierarchy, NT5DS):**

- كل **عضو** (Client أو Server) يزامن من Domain Controller في مجاله (يختاره عبر DC Locator).
- كل **DC** يزامن من مصدر أعلى منه في التسلسل: صاحب دور **محاكي PDC (PDC emulator)** في مجاله، أو DC في الـ Domain الأب.
- **محاكي PDC في الـ Root Domain للـ Forest** هو مصدر الوقت الموثوق للـ Forest كلها، ويجب أن يُضبط ليزامن من **مصدر خارجي موثوق** (NTP Servers، أو جهاز GPS/ساعة مرجعية) بالوضع **NTP** ويُعلن نفسه **Reliable**.
- **محاكي PDC في الـ Domains الفرعية** يزامن من أي DC في الـ Domain الأب أو من محاكي PDC للـ Root حسب التسلسل.

**الأنواع (`Type` في `HKLM\SYSTEM\CurrentControlSet\Services\W32Time\Parameters`):** `NT5DS` (التسلسل الهرمي، الافتراضي للأعضاء)، و`NTP` (من قائمة Servers يدوية `NtpServer`)، و`AllSync` (كل الآليات المتاحة)، و`NoSync`.

**الأوامر الأساسية:**

| الأمر | الوظيفة |
|---|---|
| `w32tm /query /status` | حالة التزامن: Source وStratum وLast Successful Sync Time وPhase Offset |
| `w32tm /query /source` | المصدر الحالي فقط |
| `w32tm /query /configuration` | الإعداد الفعلي (Type، NtpServer، مزودو الوقت، ومنها VMICTimeProvider) |
| `w32tm /query /peers` | الـ Peers وحالتهم |
| `w32tm /stripchart /computer:<host> /samples:5 /dataonly` | قياس الفرق الفعلي مع Server آخر |
| `w32tm /monitor` | فرق كل DC في الـ Domain عن المرجع |
| `w32tm /config /manualpeerlist:"..." /syncfromflags:manual /reliable:yes /update` | ضبط مصدر خارجي |
| `w32tm /config /syncfromflags:domhier /update` | إعادة العضو أو DC إلى التسلسل الهرمي |
| `w32tm /resync /rediscover` | مزامنة فورية وإعادة اكتشاف المصدر |
| `w32tm /debug /enable /file:<path> /size:<bytes> /entries:0-300` | سجل تشخيص مفصل |

**الـ VMs:** خدمة التكامل **Time Synchronization** في Hyper-V تجعل الضيف يأخذ الوقت من الـ Host عبر المزود `VMICTimeProvider`. هذا جيد للأعضاء عند الإقلاع، لكنه خطر على **Domain Controller افتراضي يحمل دور محاكي PDC للـ Root**: الـ Host (وهو غالباً عضو في الـ Domain يأخذ وقته من DC) يصير مصدراً للـ PDC، فتنشأ Loop أو انجراف. التوصية: على الـ PDC الافتراضي عطّل مزود وقت الـ Host داخل الضيف (القيمة `Enabled = 0` تحت `...\W32Time\TimeProviders\VMICTimeProvider`) مع إبقاء خدمة التكامل لضبط الساعة عند الإقلاع والاستعادة، أو عطّل خدمة التكامل من الـ Host بـ `Disable-VMIntegrationService -VMName <PDC-VM> -Name 'Time Synchronization'` حسب Policy المؤسسة، ثم اضبط مصدراً خارجياً. وفي **Azure** تأخذ الأجهزة وقتها افتراضياً من الـ Host عبر المزود نفسه (الـ Hosts تزامن من Servers تابعة لـ Microsoft)؛ أعضاء الـ Domain في Azure يبقون على التسلسل الهرمي، وتُطبق توصيات Microsoft للـ Domain Controllers في Azure بشأن مصدر الـ PDC.

**الأحداث:** في سجل System من المصدر `Microsoft-Windows-Time-Service`، ومن الأحداث المعروفة: **36** (لم تتم المزامنة لفترة طويلة)، و**47** (الـ Peer لا يرد)، و**129** (فشل اكتشاف DC للمزامنة)، و**134** (فشل حل اسم NTP Server يدوي)، و**12** (الـ PDC يستخدم ساعته المحلية لعدم وجود مصدر خارجي). وفي جانب Kerberos يظهر الخطأ **KRB_AP_ERR_SKEW** (رمز `0x25`) عند الفرق الكبير.

**الـ Firewall:** NTP يستخدم **UDP 123** في الاتجاهين؛ حجبه بين الفرع والـ Domain Controller يكسر المزامنة بصمت.

```mermaid
flowchart TD
    EXT["مصدر خارجي<br/>NTP / GPS"] --> PDC["محاكي PDC لجذر الغابة<br/>Type=NTP, Reliable"]
    PDC --> DC2["DC02 (الجذر)"]
    PDC --> CPDC["محاكي PDC لمجال فرعي"]
    DC2 --> M1["أعضاء المجال (NT5DS)"]
    CPDC --> DC3["DCs المجال الفرعي"]
    DC3 --> M2["أعضاء المجال الفرعي"]
    HV["مضيف Hyper-V"] -. "VMICTimeProvider<br/>(يُعطل على PDC الافتراضي)" .-> PDC
```

#### مثال عملي

مستخدمو فرع يفشلون في الدخول، وسجل الأمن على DC يظهر فشل ما قبل المصادقة. على محطة عمل في الفرع:

```powershell
w32tm /query /status
w32tm /stripchart /computer:DC01.corp.example.com /samples:3 /dataonly
```

```text
Leap Indicator: 3(not synchronized)
Stratum: 0 (unspecified)
Source: Local CMOS Clock
Last Successful Sync Time: unspecified
...
Tracking DC01.corp.example.com [10.10.0.10:123].
Collecting 3 samples.
10:14:02, +412.8820133s
10:14:04, +412.8813902s
10:14:06, +412.8809571s
```

مخرجات تمثيلية. الفرق نحو 413 ثانية، أي قرابة 6.9 دقيقة، وهو فوق حد Kerberos (300 ثانية). المصدر Local CMOS Clock يعني أن الجهاز لم يزامن من أحد. نفحص UDP 123: الـ Firewall الجديد في الفرع يحجبه. بعد فتح الـ Port:

```powershell
w32tm /config /syncfromflags:domhier /update
w32tm /resync /rediscover
w32tm /query /source
```

ضبط محاكي PDC للـ Root (افتراضي على Hyper-V) ليزامن من مصدر خارجي، داخل الضيف:

```powershell
Set-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Services\W32Time\TimeProviders\VMICTimeProvider' -Name Enabled -Value 0
w32tm /config /manualpeerlist:"ntp1.example.net,0x8 ntp2.example.net,0x8" /syncfromflags:manual /reliable:yes /update
Restart-Service w32time
w32tm /query /configuration | Select-String 'Type|NtpServer|VMICTimeProvider' -Context 0,1
w32tm /monitor /domain:corp.example.com
```

العلم `0x8` يعني إرسال الطلبات في وضع الـ Client (Client mode)، وهو الشائع مع NTP Servers العامة. وإذا انتقل دور محاكي PDC إلى DC آخر لاحقاً فيجب نقل هذا الإعداد معه، وإعادة الـ PDC السابق إلى `domhier`.

#### الأخطاء الشائعة

- ضبط مصدر خارجي على كل الـ Domain Controllers بدلاً من محاكي PDC للـ Root فقط.
- نقل دور PDC دون نقل إعداد المصدر الخارجي، فيصبح الـ PDC الجديد يزامن من ساعته المحلية.
- ترك `VMICTimeProvider` فعالاً على PDC افتراضي، فيأخذ الوقت من Host يأخذه بدوره من الـ Domain.
- تغيير الوقت يدوياً على عضو Domain بدلاً من إصلاح سبب فشل المزامنة.
- حجب UDP 123 بين المواقع.
- قراءة الفرق في `stripchart` كأنه بالدقائق؛ هو بالثواني.
- استعادة Checkpoint قديمة لجهاز DC تُرجع الساعة وتسبب انجرافاً ومشكلات أخرى.

#### استكشاف الأعطال

1. على الجهاز المتأثر: `w32tm /query /status` و`/source`؛ مصدر `Local CMOS Clock` أو `Free-running System Clock` يعني عدم المزامنة.
2. قس الفرق: `w32tm /stripchart /computer:<DC>`.
3. تحقق من الاتصال بـ UDP 123 والـ DC الذي يجده الـ Client (`nltest /dsgetdc:<domain>`).
4. على الـ Domain Controllers: `w32tm /monitor` لترى أي DC منحرف، ثم ارجع إلى المحاكي PDC وإعداده الخارجي.
5. في الـ VMs: `w32tm /query /configuration` لمعرفة هل `VMICTimeProvider` مفعل.
6. فعّل `w32tm /debug` عند الحاجة لتفاصيل، وراجع أحداث `Time-Service` في System.

#### نقاط مهمة للامتحان

- حد انحراف Kerberos الافتراضي 5 دقائق؛ الخطأ KRB_AP_ERR_SKEW.
- محاكي PDC للـ Forest Root هو المصدر الموثوق ويُضبط بـ `/manualpeerlist /syncfromflags:manual /reliable:yes /update`.
- الأعضاء وباقي DCs على `NT5DS` (`/syncfromflags:domhier`).
- `w32tm /query /status|/source|/configuration`، و`/stripchart`، و`/monitor`، و`/resync /rediscover`.
- PDC افتراضي: تعطيل `VMICTimeProvider` أو خدمة التكامل Time Synchronization.
- NTP على UDP 123.

#### أسئلة مراجعة

1. نقلت دور محاكي PDC من DC01 إلى DC02، وبعد أيام بدأ انجراف الوقت في الـ Forest. ما السبب الأرجح؟
   <details><summary>الإجابة</summary>DC02 بقي على التسلسل الهرمي دون مصدر خارجي، فصار المرجع يعتمد على ساعته المحلية. يُضبط DC02 بمصدر خارجي وReliable، ويُعاد DC01 إلى `domhier`.</details>
2. PDC للـ Root يعمل كـ VM على Hyper-V Host عضو في الـ Domain. ما الخطر وما الحل؟
   <details><summary>الإجابة</summary>يأخذ الـ PDC وقته من الـ Host عبر VMICTimeProvider بينما الـ Host يأخذ وقته من الـ Domain، فتنشأ Loop تفقد المرجع الخارجي. الحل تعطيل مزود وقت الـ Host للضيف وضبط مصدر NTP خارجي على الـ PDC.</details>
3. `w32tm /stripchart` يظهر `-185.2s` بين Client وDC. هل يفشل Kerberos؟
   <details><summary>الإجابة</summary>لا بعد؛ 185 ثانية أقل من 300 ثانية الافتراضية، لكنه انحراف كبير يجب إصلاح سببه قبل أن يتجاوز الحد.</details>
4. حدث Time-Service 134 يظهر على الـ PDC. ماذا يعني وما الإجراء؟
   <details><summary>الإجابة</summary>تعذر حل اسم NTP Server المحدد يدوياً؛ يُتحقق من DNS ومن صحة الاسم في `manualpeerlist` ومن الوصول إلى UDP 123 للخارج.</details>
5. عضو في فرع مصدره «Local CMOS Clock». ما خطواتك الثلاث الأولى؟
   <details><summary>الإجابة</summary>التحقق من أنه يجد DC (`nltest /dsgetdc`)، واختبار المزامنة والفرق (`w32tm /stripchart`)، والتحقق من UDP 123 في الـ Firewall؛ ثم `w32tm /config /syncfromflags:domhier /update` و`/resync /rediscover`.</details>

#### اللابات وبنك الأسئلة

- [Lab 02-01-01: أول Forest وDomain Controller إضافي بـ PowerShell](../../../windows-server/02-active-directory/01-adds-deployment/labs/win-lab-02-01-first-domain-controller/README.md) — المستوى الأساسي.
- [Lab 02-04-01: المواقع والـ Subnets ونقل أدوار FSMO وصحة النسخ](../../../windows-server/02-active-directory/04-fsmo-and-replication/labs/win-lab-02-04-sites-fsmo-replication/README.md) — المستوى الأساسي.
- [Lab 05-02-03: تتبع فشل المصادقة: SPN والوقت وأنواع التشفير والقناة الآمنة](../../../windows-server/05-security-and-troubleshooting/02-authentication-and-kerberos/labs/win-lab-05-02-03-authentication-failure-hunt/README.md) — المستوى المتقدم.
- [Lab 05-05-03: تمرين فقد DC والاستيلاء على FSMO وSYSVOL](../../../windows-server/05-security-and-troubleshooting/05-backup-and-disaster-recovery/labs/win-lab-05-05-03-dc-loss-fsmo-and-sysvol-recovery/README.md) — المستوى المتقدم.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/az-802/7.2.d.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html). الوحدتان: [02-04 FSMO والمواقع والنسخ](../../../windows-server/02-active-directory/04-fsmo-and-replication/README.md)، و[05-02 المصادقة وKerberos](../../../windows-server/05-security-and-troubleshooting/02-authentication-and-kerberos/README.md).
- أقسام مرتبطة: [1.1.e أدوار FSMO](01-ad-ds.md#topic-1.1.e)، و[3.1.e خدمات التكامل](03-virtual-machines.md#topic-3.1.e)، و[7.3.f أعطال Kerberos](#topic-7.3.f).
- Labs إضافية لهذا الموضوع: [WIN 02-04-04](../../../windows-server/02-active-directory/04-fsmo-and-replication/labs/win-lab-02-04-04-dc-connectivity-time-and-replication-triage/README.md) (متوسط).

<a id="topic-7.2.e"></a>
### 7.2.e — استكشاف أعطال الأداء (Troubleshoot performance issues)

#### الشرح

تحت الهدف 7.2، «الـ Server بطيء» شكوى تحتاج تحويلها إلى سؤال قابل للقياس: **أي مورد مختنق، ومنذ متى، وبسبب أي عملية؟** يجمع هذا الموضوع أدوات 7.1 (Performance Monitor ومجموعات جامعي البيانات وVM Insights) في منهجية تحقيق.

**المنهجية:**

1. **حدد العرض بدقة:** بطء في تطبيق واحد أم كل شيء؟ لكل المستخدمين أم بعضهم؟ في ساعات محددة؟ منذ تغيير معين (تحديث، دور جديد، ترحيل)؟
2. **قارن بخط الأساس:** بدون خط أساس لا تعرف هل 60% معالج طبيعي لهذا الـ Server.
3. **افحص الموارد الأربعة** (المعالج، الذاكرة، القرص، الشبكة) ثم انزل إلى العملية.
4. **غيّر شيئاً واحداً** وقِس النتيجة.
5. **وثّق** وأضف تنبيهاً يكشف التكرار.

**أدوات التحقيق:**

- **Task Manager:** صورة فورية؛ تبويب *Details* مع أعمدة إضافية (Commit size، Handles، I/O).
- **Resource Monitor (`resmon`):** يربط كل مورد بالعملية: في *Disk* ترى الملفات التي تُقرأ وتُكتب وزمن استجابتها، وفي *Network* الـ Ports والعناوين، وفي *Memory* مخطط Hard Faults، وفي *CPU* المقابض والوحدات المحملة.
- **Performance Monitor ومجموعات جامعي البيانات:** للتسجيل الطويل، والمجموعة الجاهزة *System Performance* تعطي تقريراً بأعلى العمليات.
- **Windows Performance Recorder/Analyzer (WPR/WPA):** تتبع ETW عميق لتحليل سبب انشغال المعالج على مستوى الدوال أو تأخير الإدخال/الإخراج؛ `wpr -start GeneralProfile` ثم `wpr -stop <file.etl>`، ويُفتح الملف في WPA على محطة تحليل.
- **Azure:** VM Insights وMetrics الـ Host، وأداة **Performance Diagnostics** للأجهزة في Azure التي تجمع تشخيصاً شاملاً.

**قراءة الأعراض لكل مورد:**

**المعالج:** `% Processor Time` مرتفع بشكل مستمر مع `Processor Queue Length` أكثر من 2 لكل نواة (قاعدة تقريبية) يعني نقص معالجة. افصل `% User Time` (تطبيقات) عن `% Privileged Time` (نواة وبرامج تشغيل)؛ ارتفاع Privileged مع `% Interrupt Time` قد يشير إلى برنامج تشغيل أو بطاقة شبكة. ابحث عن العملية بـ `\Process(*)\% Processor Time` (لاحظ أن قيمتها قد تتجاوز 100 على الأنظمة متعددة النوى، لأنها مجموع النوى).

**الذاكرة:** انخفاض `Available MBytes` مع ارتفاع `Pages/sec` و**أخطاء الصفحات الصلبة (Hard faults)** يعني ضغط ذاكرة يحوّل البطء إلى القرص. أما **تسرب الذاكرة (Memory leak)** فعلامته ارتفاع مستمر في `\Process(<app>)\Private Bytes` أو `\Process(<app>)\Handle Count` على مدى ساعات أو أيام دون أن يعود للانخفاض، أو ارتفاع `\Memory\Pool Nonpaged Bytes` أو `Pool Paged Bytes` (تسرب في برنامج تشغيل بالنواة). المهم **الاتجاه** لا القيمة؛ لذلك يُكشف التسرب بتسجيل طويل لا بقراءة واحدة.

**القرص:** المؤشر الأهم هو **الـ Latency** `Avg. Disk sec/Read|Write` (فوق نحو 20 ms بشكل مستمر يستحق التحقيق)، مع طول الـ Queue و`% Idle Time` منخفض. ثم اسأل: هل الحمل نفسه زاد (عمليات القراءة والكتابة في الثانية)، أم أن التخزين أبطأ (مسار iSCSI متدهور، مصفوفة تعيد البناء، تجاوز حد IOPS للقرص في Azure)؟ في Azure لكل قرص مُدار ولكل حجم جهاز حد IOPS وإنتاجية؛ تجاوز أيهما يسبب **تقييداً (Throttling)** يظهر كزمن استجابة مرتفع داخل الضيف رغم أن «القرص ليس مشغولاً».

**الشبكة:** `Bytes Total/sec` قرب سعة البطاقة، و`Output Queue Length` أكثر من 2 (قاعدة تقريبية)، والـ Packets المرفوضة أو الأخطاء. وتحقق من الإعدادات: السرعة والازدواج، وإعدادات RSS وVMQ في Hyper-V، وحدود الإنتاجية لحجم جهاز Azure.

**الافتراضية:** داخل ضيف Hyper-V قد يكون البطء من **تنافس الـ Host**؛ قِس على الـ Host `Hyper-V Hypervisor Logical Processor\% Total Run Time` و`Hyper-V Hypervisor Virtual Processor\% Total Run Time` (وفي الإصدارات الحديثة مؤشر انتظار المعالج الافتراضي إن توفر). والذاكرة الديناميكية (Dynamic Memory) بحد أقصى منخفض تسبب ضغط ذاكرة داخل الضيف. وفي Azure، أحجام **B-series** القابلة للانفجار (Burstable) تُقيد المعالج إلى خط أساس عند نفاد الأرصدة (CPU credits)، فيبدو الجهاز «بطيئاً فجأة».

| العرض | العدادات | السبب المحتمل | الإجراء |
|---|---|---|---|
| بطء متزايد على مدى أيام ثم يُحل بإعادة التشغيل | `Private Bytes`/`Handle Count` لعملية في ارتفاع مستمر | تسرب ذاكرة في تطبيق | تحديث التطبيق، جدولة إعادة تشغيل مؤقتة، تقرير للمورد |
| ارتفاع `Pool Nonpaged Bytes` | ذاكرة النواة | تسرب في برنامج تشغيل | تحديث برامج التشغيل، أدوات تحليل التجمع (poolmon) |
| زمن قرص 40 ms وقائمة طويلة | `Avg. Disk sec`، IOPS | حمل زائد أو تخزين متدهور أو Throttling في Azure | Resource Monitor للعملية، مسارات MPIO، حجم القرص/الجهاز |
| معالج 100% بنسبة Privileged عالية | `% Privileged Time`، `% Interrupt Time` | برنامج تشغيل أو مقاطعات شبكة | تحديث برنامج التشغيل، RSS، WPR |
| جهاز B-series بطيء بعد ساعات | CPU credits في Metrics | نفاد الأرصدة | حجم آخر أو سلسلة غير Burstable |

```mermaid
flowchart TD
    A["شكوى بطء"] --> B["مقارنة بخط الأساس"]
    B --> C{"أي مورد خارج المعتاد؟"}
    C -- "CPU" --> C1["Process % Processor Time<br/>User مقابل Privileged"]
    C -- "Memory" --> M1["Available MBytes / Hard faults<br/>اتجاه Private Bytes (تسرب؟)"]
    C -- "Disk" --> D1["Avg. Disk sec + IOPS<br/>resmon Disk / حدود Azure"]
    C -- "Network" --> N1["Bytes Total vs Bandwidth<br/>Output Queue"]
    C -- "لا شيء" --> X["التطبيق نفسه / الاعتماديات / المضيف"]
    C1 --> F["تغيير واحد ثم قياس"]
    M1 --> F
    D1 --> F
    N1 --> F
```

#### مثال عملي

Server التطبيقات `APP01` يصبح بطيئاً كل أسبوع ويتحسن بعد إعادة التشغيل. نسجل لمدة 72 ساعة كل 60 ثانية:

```powershell
logman create counter APP01-Leak -s APP01 -si 00:01:00 -f bin `
  -c "\Memory\Available MBytes" "\Memory\Pool Nonpaged Bytes" `
     "\Process(*)\Private Bytes" "\Process(*)\Handle Count" `
  -rf 72:00:00 -o C:\PerfLogs\Admin\APP01-Leak
logman start APP01-Leak -s APP01
```

بعد انتهاء التسجيل نحلل ملف `.blg`:

```powershell
$blg = Get-ChildItem \\APP01\C$\PerfLogs\Admin\APP01-Leak*.blg | Select-Object -Last 1
$s = Import-Counter $blg.FullName -Counter '\\APP01\Process(OrderSvc)\Private Bytes'
$first = $s[0].CounterSamples.CookedValue; $last = $s[-1].CounterSamples.CookedValue
'{0:N0} MB -> {1:N0} MB' -f ($first/1MB), ($last/1MB)
```

```text
612 MB -> 3,894 MB
```

مخرجات تمثيلية. العملية `OrderSvc` زادت ذاكرتها الخاصة من 612 MB إلى 3,894 MB خلال 72 ساعة دون انخفاض: (3894 − 612) ÷ 72 ≈ 45.6 MB في الساعة. هذا نمط تسرب ذاكرة في التطبيق. الإجراء: إبلاغ المورد بالدليل، وحل مؤقت بإعادة تشغيل الخدمة في نافذة صيانة، وتنبيه على `Private Bytes` للعملية فوق حد معين.

حالة ثانية في Azure: `VM-SQL01` بزمن قرص 60 ms. في *Metrics* نقارن `Data Disk IOPS Consumed Percentage` و`VM Cached/Uncached IOPS Consumed Percentage`: إذا بلغت 100% فالتقييد من حدود القرص أو حجم الجهاز لا من نظام التشغيل، والحل ترقية أداء القرص أو الحجم.

#### الأخطاء الشائعة

- إضافة ذاكرة أو معالجات قبل معرفة المورد المختنق.
- الحكم على التسرب من قراءة واحدة بدلاً من اتجاه عبر ساعات.
- قراءة `\Process(x)\% Processor Time` = 300% كخطأ؛ هي مجموع النوى.
- تجاهل حدود IOPS والإنتاجية في Azure وتشخيص المشكلة كأنها داخل Windows.
- قياس معالج الضيف وحده في بيئة افتراضية مزدحمة.
- تغيير عدة إعدادات معاً فلا يُعرف أيها أصلح المشكلة.
- إغفال أرصدة المعالج في أجهزة B-series.

#### استكشاف الأعطال

1. **اجمع:** مجموعة جامعي بيانات خلال فترة الشكوى، وVM Insights لأجهزة Azure وArc، وMetrics الـ Host.
2. **ضيّق:** Resource Monitor أثناء العرض لربط المورد بالعملية والملف.
3. **عمّق:** WPR/WPA للمعالج أو التأخير الغامض، وأدوات المورد للتطبيقات (SQL Server وغيره).
4. **تحقق من الطبقات تحت نظام التشغيل:** الـ Host، التخزين (MPIO، إعادة بناء المصفوفة)، حدود Azure.
5. **راجع الأحداث** في الفترة نفسها: أخطاء القرص (مثل الحدث 129 لإعادة ضبط برنامج التخزين، و153 لإعادة محاولة الإدخال/الإخراج)، وتحذيرات استنفاد الذاكرة الافتراضية (Resource-Exhaustion-Detector، الحدث 2004).

#### نقاط مهمة للامتحان

- المنهجية: تحديد العرض، المقارنة بخط الأساس، الموارد الأربعة، تغيير واحد، توثيق.
- تسرب الذاكرة: ارتفاع مستمر في `Private Bytes` أو `Handle Count` لعملية؛ تسرب النواة في `Pool Nonpaged/Paged Bytes`.
- القرص: `Avg. Disk sec/Read|Write` هو المؤشر الأهم؛ في Azure تحقق من حدود IOPS والإنتاجية للقرص والحجم.
- Resource Monitor يربط المورد بالعملية؛ WPR/WPA للتتبع العميق.
- الـ VMs: عدادات Hyper-V Hypervisor على الـ Host، والذاكرة الديناميكية، وأرصدة B-series في Azure.

#### أسئلة مراجعة

1. Server ويب يزداد بطئاً على مدى أسبوع ويعود طبيعياً بعد إعادة التشغيل. ما العدادات التي تسجلها وكيف تفسرها؟
   <details><summary>الإجابة</summary>`\Process(*)\Private Bytes` و`Handle Count` و`\Memory\Available MBytes` و`Pool Nonpaged Bytes` لعدة أيام؛ ارتفاع مستمر لعملية دون انخفاض يدل على تسرب ذاكرة فيها، وارتفاع Pool يدل على تسرب في برنامج تشغيل.</details>
2. جهاز Azure بزمن قرص مرتفع لكن داخل Windows لا عملية تقرأ بكثافة غير معتادة. ما الفرضية؟
   <details><summary>الإجابة</summary>تقييد على مستوى المنصة لبلوغ حد IOPS أو الإنتاجية للقرص أو لحجم الجهاز؛ يُتحقق بـ Metrics *IOPS Consumed Percentage* ويُعالج بترقية القرص أو الحجم.</details>
3. معالج الـ Server 95% و`% Privileged Time` يمثل معظمه، مع مقاطعات مرتفعة. أين تبحث؟
   <details><summary>الإجابة</summary>في برامج التشغيل، وخاصة بطاقة الشبكة أو التخزين (تحديث، إعدادات RSS)، واستخدام WPR/WPA لتحديد الوحدة المسببة.</details>
4. ضيف Hyper-V يظهر معالجاً 50% فقط والتطبيق بطيء جداً. ماذا تقيس؟
   <details><summary>الإجابة</summary>على الـ Host: `Hyper-V Hypervisor Logical Processor\% Total Run Time` لمعرفة تشبع المعالجات الفعلية، وتوزيع المعالجات الافتراضية على الأجهزة؛ فقد ينتظر الضيف وقت المعالج.</details>
5. تريد معرفة أي ملفات تسبب زمن استجابة القرص الآن. ما الأداة الأسرع؟
   <details><summary>الإجابة</summary>Resource Monitor ← تبويب *Disk* ← *Disk Activity*، يعرض الملفات والعمليات والـ Latency لكل ملف.</details>

#### اللابات وبنك الأسئلة

- [Lab 05-04-03: إعادة بناء حادثة اختراق وحادثة أداء من الأحداث](../../../windows-server/05-security-and-troubleshooting/04-auditing-and-event-logs/labs/win-lab-05-04-03-incident-timeline-investigation/README.md) — المستوى المتقدم.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/az-802/7.2.e.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html). Lab الأساس الأقرب [05-04-02: خط أساس PerfMon وDCS](../../../windows-server/05-security-and-troubleshooting/04-auditing-and-event-logs/labs/win-lab-05-04-02-perfmon-dcs-and-powershell-logging/README.md) — المستوى المتوسط.
- الوحدتان: [05-04 التدقيق وسجلات الأحداث](../../../windows-server/05-security-and-troubleshooting/04-auditing-and-event-logs/README.md)، و[04-04 Hyper-V](../../../windows-server/04-infrastructure-services/04-hyper-v/README.md).
- أقسام مرتبطة: [7.1.a Performance Monitor](#topic-7.1.a)، و[7.1.b مجموعات جامعي البيانات](#topic-7.1.b)، و[7.1.h VM Insights](#topic-7.1.h)، و[3.1.d ذاكرة الـ VM](03-virtual-machines.md#topic-3.1.d)، و[3.2.b السعة وتغيير الحجم](03-virtual-machines.md#topic-3.2.b).
- Labs إضافية لهذا الموضوع: [WIN 05-04-04](../../../windows-server/05-security-and-troubleshooting/04-auditing-and-event-logs/labs/win-lab-05-04-04-performance-baseline-and-wac-monitoring/README.md) (أساسي)، [WIN 05-04-05](../../../windows-server/05-security-and-troubleshooting/04-auditing-and-event-logs/labs/win-lab-05-04-05-performance-troubleshooting-tickets/README.md) (متوسط).

<a id="topic-7.2.f"></a>
### 7.2.f — استكشاف أعطال الأجهزة الافتراضية وامتدادات Azure Arc (Troubleshoot VM and Azure Arc extension issues)

#### الشرح

تحت الهدف 7.2، **الامتدادات (Extensions)** هي الطريقة التي تضيف بها Azure قدرات إلى جهاز: Agent المراقبة AMA، وتحديثات Update Manager، وCustom Script، وRun Command، وDefender for Endpoint، وHybrid Runbook Worker، وKey Vault، وغيرها (الموضوع 2.2.c). وعندما يفشل امتداد تتوقف معه المراقبة أو التحديث أو الحماية. البنية متشابهة بين جهاز Azure وArc-enabled Server، لكن **الـ Agent الذي يستضيف الامتدادات مختلف**، ومعه أماكن السجلات.

**على جهاز Azure الافتراضي:**

- **Azure VM Agent (الـ Guest Agent):** عملية داخل Windows تتواصل مع منصة Azure وتنزّل الامتدادات وتشغلها وتبلّغ حالتها. خدماته: **WindowsAzureGuestAgent** و**RdAgent**. يُثبت افتراضياً في صور Marketplace.
- يتواصل مع **WireServer على العنوان `168.63.129.16`** (الـ Ports 80 و32526) ومع خدمة بيانات المثيل IMDS على `169.254.169.254`. حجب هذين العنوانين بـ Firewall الضيف أو بـ Proxy إلزامي أو بمسار خاطئ يعطّل الامتدادات كلها.
- **السجلات:** `C:\WindowsAzure\Logs\WaAppAgent.log` لعمل الـ Agent، و`C:\WindowsAzure\Logs\Plugins\<Publisher.Type>\<Version>\` لكل امتداد، والإعدادات والحالة في `C:\Packages\Plugins\<Publisher.Type>\<Version>\` (ملفات `RuntimeSettings` و`Status`).
- **الحالة في Azure portal:** صفحة الجهاز ← *Properties* (حالة الـ Agent وإصداره: *Ready* أو *Not Ready*)، و*Extensions + applications* (حالة كل امتداد ورسالته). وبـ PowerShell: `Get-AzVM -Status` و`Get-AzVMExtension -Status`.
- **أدوات بدون دخول:** *Boot diagnostics* (Screenshot وسجل تسلسلي)، و**Serial Console**، و**Run Command** (يحتاج الـ Agent نفسه سليماً)، و*Reset password* و*Redeploy* و*Reapply*.

**على Azure Arc-enabled Server:**

- **Azure Connected Machine agent** يضم عدة خدمات: **himds** (خدمة بيانات المثيل الهجينة والهوية والاتصال بـ Azure)، و**GCArcService** (Guest Configuration)، و**ExtensionService** (مدير الامتدادات)، و**arcproxy** (اختيارية).
- **الأمر `azcmagent`:**
  - `azcmagent show`: حالة الاتصال (Connected/Disconnected/Expired)، والمورد، والمنطقة، وحالة الخدمات التابعة.
  - `azcmagent check`: يختبر الوصول إلى نقاط النهاية المطلوبة (يمكن تحديد المنطقة) ويكشف حجب الـ Proxy أو الـ Firewall أو فحص TLS.
  - `azcmagent logs`: يجمع السجلات في ملف ZIP للدعم (و`--full` لجمع أشمل).
  - `azcmagent config list|get|set`: الإعدادات المحلية، ومنها `proxy.url` و`extensions.allowlist` و`extensions.blocklist` و`extensions.enabled` و`guestconfiguration.enabled` و`config.mode` (full أو monitor).
- **السجلات:** `C:\ProgramData\AzureConnectedMachineAgent\Log\` (منها `himds.log` و`azcmagent.log`)، و**سجل مدير الامتدادات** `C:\ProgramData\GuestConfig\ext_mgr_logs\gc_ext.log` (أخطاء تنزيل Packages الامتدادات والتحقق منها)، وسجلات كل امتداد تحت `C:\ProgramData\GuestConfig\extension_logs\<Publisher.Type>\`، والإعدادات والحالة في `C:\Packages\Plugins`.
- **الحالة في Azure portal:** مورد الـ Server ← *Settings* ← *Extensions*.
- **انقطاع الاتصال:** يرسل الـ Agent نبضاً دورياً؛ إذا انقطع لفترة يظهر المورد **Disconnected**، وبعد انقطاع طويل جداً (45 يوماً حسب الوثائق الحالية) تنتهي صلاحية هوية الـ Server (**Expired**) ويلزم قطع الاتصال وإعادة الربط.

**ضوابط الأمان المحلية التي «تفشل» الامتدادات عمداً:** إذا ضبط مسؤول الـ Server **قائمة سماح** (allowlist) فكل امتداد خارجها يُرفض ويُبلَّغ كفشل، والقائمة المحلية لا يتجاوزها حتى مالك الـ Subscription. و**وضع المراقبة** (`config.mode monitor`) يسمح فقط بامتدادات المراقبة والأمان ويعطل Guest Configuration. و`extensions.enabled false` يوقف مدير الامتدادات كله. لذلك عند فشل تثبيت امتداد على Arc-enabled Server، تحقق أولاً من `azcmagent config list`.

**أسباب الفشل الشائعة:**

| السبب | العرض | التحقق |
|---|---|---|
| حجب نقاط النهاية أو فحص TLS في الـ Proxy | فشل تنزيل Package الامتداد؛ Arc Disconnected | `azcmagent check`، `gc_ext.log` |
| إعداد Proxy ناقص | الـ Agent متصل عبر Proxy لكن الامتداد لا (أو العكس) | `azcmagent config get proxy.url` |
| قائمة سماح/حظر أو وضع monitor | الامتداد «Failed» برسالة رفض محلي | `azcmagent config list` |
| خدمة متوقفة | امتدادات عالقة في Creating/Deleting | `azcmagent show`، `Get-Service himds,GCArcService,ExtensionService` |
| حالة عالقة بعد إزالة ناقصة | Deleting إلى الأبد | `gc_ext.log`، ثم الحذف من Azure ومن `C:\Packages\Plugins` |
| إعدادات خاطئة للامتداد نفسه | فشل بعد التثبيت | سجل الامتداد ووثائقه |
| VM Agent قديم أو متوقف (Azure) | *Not Ready*، كل الامتدادات فاشلة | الخدمات، `WaAppAgent.log`، الوصول إلى 168.63.129.16 |
| تحديث معلق يحتاج إعادة تشغيل | فشل امتدادات التحديث | Update history، إعادة التشغيل |

**القاعدة الذهبية للإصلاح:** أصلح السبب (الشبكة، الخدمة، الإعداد المحلي)، ثم **أزل الامتداد من Azure وأعد تثبيته**؛ الإزالة المحلية وحدها لا تكفي لأن مدير الامتدادات يعيد تثبيت ما تتوقعه Azure في المزامنة التالية.

```mermaid
flowchart TD
    A["امتداد Failed"] --> B{"Azure VM أم Arc؟"}
    B -- "Azure VM" --> V1["حالة VM Agent: Ready؟"]
    V1 -- "Not Ready" --> V2["خدمات WindowsAzureGuestAgent/RdAgent<br/>الوصول إلى 168.63.129.16"]
    V1 -- "Ready" --> V3["C:\\WindowsAzure\\Logs\\Plugins\\..."]
    B -- "Arc" --> R1["azcmagent show: Connected؟"]
    R1 -- "لا" --> R2["azcmagent check / Proxy / TLS"]
    R1 -- "نعم" --> R3["azcmagent config list<br/>allowlist / mode"]
    R3 --> R4["gc_ext.log ثم extension_logs"]
    V3 --> F["أصلح السبب ← Remove ← Reinstall"]
    R4 --> F
```

#### مثال عملي

Server المقر `FS01` (Arc) يظهر امتداد `AzureMonitorWindowsAgent` بحالة *Failed*:

```powershell
azcmagent show
```

```text
Resource Name                           : FS01
Resource Group Name                     : rg-arc
Location                                : westeurope
Agent Status                            : Connected
Agent Last Heartbeat                    : 2026-12-22T08:55:41Z
...
Dependent Service Status
  Agent Service (himds)                 : running
  Azure Arc Proxy (arcproxy)            : stopped
  Extension Service (extensionservice)  : running
  GC Service (gcarcservice)             : running
```

مخرجات تمثيلية (الحقول تختلف حسب الإصدار؛ توقف Azure Arc Proxy طبيعي إن لم تستخدمه). الـ Agent متصل والخدمات تعمل، فننتقل إلى الإعداد المحلي:

```powershell
azcmagent config list
Get-Content C:\ProgramData\GuestConfig\ext_mgr_logs\gc_ext.log -Tail 30 | Select-String -Pattern 'allow|block|error'
```

نجد أن `extensions.allowlist` يحتوي `Microsoft.Compute/CustomScriptExtension` فقط، فرُفض AMA محلياً. بعد موافقة فريق الأمن:

```powershell
azcmagent config set extensions.allowlist "Microsoft.Compute/CustomScriptExtension,Microsoft.Azure.Monitor/AzureMonitorWindowsAgent"
```

ثم إزالة الامتداد الفاشل من Azure وإعادة تثبيته (Az.ConnectedMachine):

```powershell
Remove-AzConnectedMachineExtension -ResourceGroupName rg-arc -MachineName FS01 -Name AzureMonitorWindowsAgent
New-AzConnectedMachineExtension -ResourceGroupName rg-arc -MachineName FS01 -Location westeurope `
    -Name AzureMonitorWindowsAgent -Publisher Microsoft.Azure.Monitor -ExtensionType AzureMonitorWindowsAgent
Get-AzConnectedMachineExtension -ResourceGroupName rg-arc -MachineName FS01 |
    Format-Table Name, ProvisioningState, TypeHandlerVersion
```

حالة Azure: `VM-APP01` كل امتداداته فاشلة وAgent الجهاز *Not Ready*. عبر Serial Console أو Run Command (إن أمكن) نجد أن Firewall Policy صادرة جديدة تحجب كل ما ليس في قائمة؛ نضيف استثناء:

```powershell
New-NetFirewallRule -DisplayName 'Allow Azure WireServer' -Direction Outbound `
    -RemoteAddress 168.63.129.16 -Protocol TCP -RemotePort 80,32526 -Action Allow
Restart-Service WindowsAzureGuestAgent
```

#### الأخطاء الشائعة

- حذف مجلد الامتداد محلياً دون إزالته من Azure، فيعاد تثبيته بالخطأ نفسه.
- نسيان قائمة السماح المحلية على Arc-enabled Server عند تشخيص «فشل» امتداد.
- ضبط Proxy على مستوى النظام وعدم ضبطه للـ Agent بـ `azcmagent config set proxy.url`، أو فحص TLS في الـ Proxy يكسر شهادات Azure.
- حجب `168.63.129.16` بـ Firewall Policy صادرة على أجهزة Azure.
- الخلط بين مسارات السجلات: `C:\WindowsAzure\Logs` لأجهزة Azure، و`C:\ProgramData\GuestConfig` و`C:\ProgramData\AzureConnectedMachineAgent` لـ Arc-enabled Servers.
- ترك Arc-enabled Server منقطعاً حتى تنتهي صلاحيته ثم محاولة إصلاح الامتدادات قبل إعادة الربط.

#### استكشاف الأعطال

1. **حالة الـ Agent أولاً:** Azure: *Ready*؟ Arc: `azcmagent show` = Connected والخدمات تعمل؟
2. **الشبكة:** Arc: `azcmagent check`؛ Azure: الوصول إلى `168.63.129.16` وIMDS.
3. **الإعداد المحلي (Arc):** `azcmagent config list` (allowlist/blocklist/mode/extensions.enabled).
4. **سجل مدير الامتدادات ثم سجل الامتداد:** `gc_ext.log` أو `WaAppAgent.log`، ثم مجلد الامتداد.
5. **وثائق الامتداد** لرموز خطئه الخاصة.
6. **الإصلاح:** السبب ثم Remove ثم Reinstall؛ وللحالات العالقة في Deleting: حذف من Azure (`az connectedmachine extension delete`) ثم حذف مجلد الامتداد من `C:\Packages\Plugins` ثم إعادة التثبيت.
7. **اجمع للدعم:** `azcmagent logs --full`.

#### نقاط مهمة للامتحان

- Azure VM: خدمتا WindowsAzureGuestAgent وRdAgent، والعنوانان `168.63.129.16` و`169.254.169.254`، والسجلات في `C:\WindowsAzure\Logs` والحالة في `C:\Packages\Plugins`.
- Arc: خدمات himds وGCArcService وExtensionService؛ `azcmagent show|check|logs|config`.
- سجل مدير امتدادات Arc: `C:\ProgramData\GuestConfig\ext_mgr_logs\gc_ext.log`، وسجلات الامتدادات في `C:\ProgramData\GuestConfig\extension_logs`.
- `extensions.allowlist`/`blocklist` و`config.mode monitor` و`extensions.enabled` ضوابط محلية لا تتجاوزها Azure؛ الحذف مسموح دائماً.
- الإصلاح: أصلح السبب ثم احذف الامتداد من Azure وأعد تثبيته.
- Arc Disconnected عند انقطاع النبض، وExpired بعد انقطاع طويل (45 يوماً) يتطلب إعادة الربط.

#### أسئلة مراجعة

1. مالك الـ Subscription يحاول تثبيت Custom Script Extension على Arc-enabled Server فيفشل دائماً، بينما AMA يعمل. ما السبب المحتمل؟
   <details><summary>الإجابة</summary>قائمة سماح محلية لا تتضمن Custom Script أو قائمة حظر تتضمنه، أو وضع الـ Agent `monitor`؛ تُعرض بـ `azcmagent config list`، ولا يمكن تجاوزها من Azure.</details>
2. كل امتدادات جهاز Azure فاشلة وحالة الـ Agent Not Ready بعد تطبيق GPO Firewall جديد. ما الفرضية؟
   <details><summary>الإجابة</summary>GPO يحجب الاتصال الصادر إلى WireServer على `168.63.129.16` (الـ Port 80 والـ Port 32526)، فلا يستطيع الـ Agent التواصل مع المنصة.</details>
3. حذفت مجلد امتداد فاشل من `C:\Packages\Plugins` على Arc-enabled Server، فعاد بعد دقائق بالحالة نفسها. لماذا؟
   <details><summary>الإجابة</summary>لأن Azure ما زالت تتوقع وجود الامتداد، فيعيد مدير الامتدادات تثبيته عند المزامنة؛ يجب حذفه من Azure أولاً بعد إصلاح السبب.</details>
4. أي أمر يختبر من Arc-enabled Server الوصول إلى نقاط النهاية المطلوبة ويكشف مشكلات Proxy؟
   <details><summary>الإجابة</summary>`azcmagent check` (مع تحديد المنطقة عند الحاجة)، ثم `azcmagent config get proxy.url` للتحقق من إعداد الـ Proxy في الـ Agent.</details>
5. Arc-enabled Server ظل مطفأً شهرين ثم عاد ويظهر Expired. ما الإجراء؟
   <details><summary>الإجابة</summary>انتهت صلاحية هوية الـ Server؛ يُقطع الاتصال (`azcmagent disconnect`، وقد يلزم حذف المورد القديم من Azure) ثم يُعاد الربط بـ `azcmagent connect`، ثم تُعاد الامتدادات.</details>

#### اللابات وبنك الأسئلة

- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/az-802/7.2.f.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html). أقرب مادة عملية هي [Lab 01-01-03: استعادة أعطال النشر (الهوية المستنسخة وثقة WinRM)](../../../windows-server/01-fundamentals/01-installation-and-deployment/labs/win-lab-01-01-03-deployment-fault-recovery/README.md) — المستوى المتقدم — لمنهجية تتبع الـ Agents والخدمات والشهادات، و[الوحدة 04-04: Hyper-V](../../../windows-server/04-infrastructure-services/04-hyper-v/README.md).
- أقسام مرتبطة: [2.2.a Azure Arc-enabled Servers](02-hybrid-workloads.md#topic-2.2.a)، و[2.2.c الامتدادات على أجهزة خارج Azure](02-hybrid-workloads.md#topic-2.2.c)، و[7.1.f قواعد جمع البيانات](#topic-7.1.f)، و[7.2.c أعطال Windows Update](#topic-7.2.c).
- Labs إضافية لهذا الموضوع: [WIN 06-06-02](../../../windows-server/06-hybrid-and-azure/06-hybrid-security-and-monitoring/labs/win-lab-06-06-02-ama-dcr-alerts-and-vm-insights/README.md) (أساسي)، [WIN 06-06-03](../../../windows-server/06-hybrid-and-azure/06-hybrid-security-and-monitoring/labs/win-lab-06-06-03-hybrid-security-rollout-tickets/README.md) (متوسط)، [WIN 06-06-05](../../../windows-server/06-hybrid-and-azure/06-hybrid-security-and-monitoring/labs/win-lab-06-06-05-hybrid-security-fault-hunt/README.md) (متقدم).

<a id="topic-7.2.g"></a>
### 7.2.g — استكشاف أعطال تشفير الأقراص (Troubleshoot disk encryption issues)

#### الشرح

تحت الهدف 7.2، أعطال التشفير لها طابع خاص: الخطأ قد يجعل البيانات **غير قابلة للوصول نهائياً** إذا ضاع مفتاح الاسترداد. لذلك يبدأ استكشاف الأعطال قبل وقوعها: التأكد من أن كل مفتاح استرداد محفوظ في مكان معروف. يغطي الموضوع جانبين: **BitLocker** على Servers المقر وداخل الـ VMs (إعداده وإدارته موضوعا 5.3.j و5.3.k)، و**خيارات تشفير الأقراص في Azure**.

**كيف يقرر BitLocker فتح القرص؟** حجم نظام التشغيل المحمي بـ **TPM** يُفتح تلقائياً فقط إذا كانت **قياسات الإقلاع** المسجلة في سجلات PCR مطابقة لما كانت عليه عند التشفير (الـ Firmware، إعدادات الإقلاع الآمن Secure Boot، مدير الإقلاع، بيانات BCD). أي تغيير في هذه السلسلة يجعل TPM يرفض تحرير المفتاح، فيدخل الجهاز **وضع الاسترداد (Recovery mode)** ويطلب **كلمة مرور الاسترداد** (48 رقماً). أسباب شائعة لدخول وضع الاسترداد على الـ Servers:

- تحديث الـ Firmware (BIOS/UEFI) أو تغيير إعداداته دون تعليق BitLocker أولاً.
- تغيير ترتيب الإقلاع أو الإقلاع من وسيط آخر، أو تعديل BCD.
- تفعيل Secure Boot أو تعطيله أو تحديث قواعد بياناته.
- مسح TPM أو استبدال اللوحة الأم، أو نقل القرص إلى جهاز آخر.
- في Hyper-V: نقل جهاز من الجيل الثاني يستخدم **vTPM** إلى Host لا يملك شهادات **الحارس (Guardian)** التي يعتمد عليها **حامي مفتاح الجهاز (Key Protector)** — في البيئات المستقلة شهادات *UntrustedGuardian* — أو استعادته في مكان آخر دون نقل هذه الشهادات.
- إدخال PIN خاطئ مرات متكررة إن كان الحامي TPM+PIN.

**التعليق (Suspend) هو الوقاية:** `Suspend-BitLocker -MountPoint C: -RebootCount 1` يجعل المفتاح متاحاً بلا حماية لإعادة تشغيل واحدة، فيمر تحديث الـ Firmware، ثم يعيد BitLocker القياسات تلقائياً ويستأنف. ومعظم أدوات تحديث الـ Firmware وتحديثات Windows تفعل ذلك تلقائياً، لكن ليست كلها.

**الحماة (Key protectors) والضمان (Escrow):** حجم واحد قد يحمل عدة حماة: TPM، وTPM+PIN، وكلمة مرور الاسترداد (RecoveryPassword)، ومفتاح خارجي (RecoveryKey/ExternalKey)، وNetwork Unlock، وكلمة مرور لأحجام البيانات. **مفتاح الاسترداد يجب أن يُحفظ مركزياً:** في AD DS (كائنات فرعية من الفئة `msFVE-RecoveryInformation` تحت كائن الحاسوب، تحمل السمة `msFVE-RecoveryPassword`) عبر إعداد GPO *Choose how BitLocker-protected operating system drives can be recovered* مع خيار عدم تفعيل BitLocker حتى ينجح الحفظ في AD DS، أو في Microsoft Entra ID، أو في نظام إدارة آخر. لعرضه من ADUC تُثبت أداة **BitLocker Recovery Password Viewer** (ضمن أدوات RSAT)، ويُبحث بالمعرف (Key ID) الذي يظهر على شاشة الاسترداد (أول 8 أحرف تكفي للبحث).

**أدوات التشخيص على Windows:**

- `manage-bde -status` و`Get-BitLockerVolume`: حالة الحجم (Fully Encrypted، Encryption in Progress، Decrypted)، ونسبة التشفير، وحالة الحماية (Protection On/Off)، وطريقة التشفير (XTS-AES 128/256).
- `manage-bde -protectors -get C:`: الحماة ومعرفاتهم.
- `Backup-BitLockerKeyProtector -MountPoint C: -KeyProtectorId <id>` (أو `manage-bde -protectors -adbackup`): إعادة ضمان المفتاح في AD.
- `Unlock-BitLocker` و`manage-bde -unlock` بكلمة مرور الاسترداد للأحجام غير النظامية.
- `repair-bde`: يحاول استرداد البيانات من قرص تالف إلى قرص آخر باستخدام كلمة مرور أو مفتاح الاسترداد؛ الملاذ الأخير.
- **السجلات:** `Microsoft-Windows-BitLocker/BitLocker Management` (يظهر في Event Viewer تحت BitLocker-API)، وسجل System لأحداث TPM.
- `Get-Tpm` وأداة `tpm.msc`: هل TPM موجود ومهيأ وجاهز (TpmReady)؟
- على Windows Server يجب تثبيت ميزة **BitLocker** (`Install-WindowsFeature BitLocker -IncludeAllSubFeature -IncludeManagementTools`) وإعادة التشغيل قبل الاستخدام.

**تشفير الأقراص في Azure:**

| الخيار | أين يحدث التشفير | ملاحظات استكشاف الأعطال |
|---|---|---|
| **Server-side encryption (SSE)** بمفاتيح المنصة | في التخزين، افتراضياً لكل الأقراص المُدارة | لا يحتاج إعداداً؛ لا يغطي قرص Temp وCache الـ Host |
| **SSE بـ Customer-managed keys (CMK)** | في التخزين عبر **Disk Encryption Set** ومفتاح في Key Vault | تعطيل المفتاح أو حذفه أو فقد صلاحية هوية DES يجعل الأقراص غير قابلة للاستخدام والأجهزة تتوقف |
| **التشفير على الـ Host (Encryption at host)** | على Azure Host قبل التخزين، يشمل Temp والـ Cache | يجب تسجيل الميزة في الـ Subscription وأن يدعمها حجم الجهاز |
| **Azure Disk Encryption (ADE)** | داخل الضيف بـ BitLocker (Windows) عبر امتداد | يحتاج Key Vault في المنطقة نفسها مفعّلاً لتشفير الأقراص؛ أعلنت Microsoft إيقافه في **15 سبتمبر 2028** مع التوصية بالانتقال إلى Encryption at host |
| **Confidential disk encryption** | لأجهزة Confidential VM | مرتبط بـ vTPM الجهاز |

**أعطال ADE النموذجية:** Key Vault في منطقة أخرى أو بلا Access policy أو الدور اللازم (الإعداد *Azure Disk Encryption for volume encryption*)، أو Firewall الـ Key Vault يحجب، أو امتداد `AzureDiskEncryption` فاشل (سجلاته تحت `C:\WindowsAzure\Logs\Plugins\Microsoft.Azure.Security.AzureDiskEncryption\`)، أو محاولة تشفير حجم لا يدعمه الإعداد، أو استعادة Backup لجهاز مشفر دون الوصول إلى المفاتيح. الأوامر: `Get-AzVMDiskEncryptionStatus` للحالة، و`Set-AzVMDiskEncryptionExtension` للتفعيل. ومع الإيقاف المعلن: للانتقال إلى Encryption at host خطوات تختلف بين Windows وLinux (قد تتطلب فك التشفير أو أقراصاً جديدة)، فراجع وثيقة الترحيل الحالية من Microsoft قبل التنفيذ.

```mermaid
flowchart TD
    A["الخادم يطلب مفتاح الاسترداد"] --> B["سجّل Key ID من الشاشة"]
    B --> C["ابحث في AD / Entra / نظام الضمان"]
    C -- "وُجد" --> D["أدخل كلمة المرور ← الإقلاع"]
    D --> E["حدد السبب: Firmware؟ Secure Boot؟ BCD؟ نقل vTPM؟"]
    E --> F["Suspend/Resume أو إعادة إضافة حامي TPM<br/>وإعادة الضمان Backup-BitLockerKeyProtector"]
    C -- "لم يوجد" --> G["لا استرداد عملي للبيانات المشفرة<br/>→ النسخ الاحتياطي"]
```

#### مثال عملي

بعد تحديث UEFI يدوي، طلب الـ Server `FS02` مفتاح الاسترداد. الشاشة تعرض المعرف `5A3C91E2-...`. من محطة إدارة فيها أداة العرض:

```powershell
$c = Get-ADComputer FS02
Get-ADObject -SearchBase $c.DistinguishedName -Filter 'objectClass -eq "msFVE-RecoveryInformation"' `
    -Properties msFVE-RecoveryPassword, whenCreated |
    Where-Object Name -like '*5A3C91E2*' | Select-Object whenCreated, msFVE-RecoveryPassword
```

بعد الإقلاع بكلمة مرور الاسترداد نتحقق ونعيد الحماية:

```powershell
manage-bde -status C:
Get-BitLockerVolume C: | Format-List VolumeStatus, ProtectionStatus, EncryptionMethod, KeyProtector
```

```text
VolumeStatus     : FullyEncrypted
ProtectionStatus : On
EncryptionMethod : XtsAes256
KeyProtector     : {Tpm, RecoveryPassword}
```

مخرجات تمثيلية. الحماية ما زالت On. إن تكرر طلب الاسترداد في الإقلاع التالي فالحامي TPM ما زال مربوطاً بالقياسات القديمة، فنعيد بناءه:

```powershell
$tpm = (Get-BitLockerVolume C:).KeyProtector | Where-Object KeyProtectorType -eq 'Tpm'
Remove-BitLockerKeyProtector -MountPoint C: -KeyProtectorId $tpm.KeyProtectorId
Add-BitLockerKeyProtector -MountPoint C: -TpmProtector
$rp = (Get-BitLockerVolume C:).KeyProtector | Where-Object KeyProtectorType -eq 'RecoveryPassword'
Backup-BitLockerKeyProtector -MountPoint C: -KeyProtectorId $rp.KeyProtectorId
```

والوقاية في المرة القادمة قبل تحديث الـ Firmware: `Suspend-BitLocker -MountPoint C: -RebootCount 1`.

حالة Azure: جهاز يستخدم CMK توقف ولا يبدأ بعد أن عطّل أحدهم مفتاحاً في Key Vault. التحقق من مجموعة تشفير الأقراص:

```bash
az disk-encryption-set show -g rg-sec -n des-prod --query "{key:activeKey.keyUrl, identity:identity.type}"
az keyvault key show --id <key-url> --query attributes.enabled
```

إعادة تفعيل المفتاح (أو استعادة الإصدار) ومنح هوية DES صلاحياتها، ثم تشغيل الجهاز.

#### الأخطاء الشائعة

- تفعيل BitLocker دون التحقق من وصول مفتاح الاسترداد إلى AD أولاً.
- تحديث الـ Firmware دون `Suspend-BitLocker`.
- نقل جهاز Hyper-V بـ vTPM دون شهادات الحارس (Guardian)، أو حذفها من الـ Host القديم.
- الخلط بين SSE (تلقائي وفي التخزين) وADE (داخل الضيف بـ BitLocker).
- إعداد Key Vault لـ ADE في منطقة مختلفة أو دون تفعيل الوصول لتشفير الأقراص.
- حذف مفتاح CMK أو تعطيله أو إزالة صلاحية هوية DES دون فهم الأثر على الأجهزة.
- بدء مشاريع جديدة بـ ADE رغم إعلان إيقافه.

#### استكشاف الأعطال

1. **شاشة استرداد:** سجّل Key ID، واسترجع كلمة المرور من الضمان، ثم بعد الإقلاع حدد السبب من أحداث BitLocker وTPM.
2. **التشفير لا يبدأ أو يفشل:** `Get-Tpm` (TPM جاهز؟)، والميزة مثبتة؟ وGPO يشترط الضمان في AD والاتصال بـ DC غير متاح؟ وأحداث `BitLocker-API`.
3. **المفتاح غير موجود في AD:** صلاحيات كتابة الحاسوب على سماته، والـ GPO، ثم `Backup-BitLockerKeyProtector` يدوياً.
4. **حجم بيانات لا يُفتح تلقائياً:** حامي فك القفل التلقائي (Auto-unlock) مرتبط بتشفير حجم النظام؛ `Enable-BitLockerAutoUnlock`.
5. **ADE:** `Get-AzVMDiskEncryptionStatus`، وحالة الامتداد وسجله، وإعدادات Key Vault والشبكة.
6. **CMK:** حالة المفتاح والإصدار، وهوية Disk Encryption Set وصلاحياتها، وسجل النشاط لمعرفة من غيّر المفتاح.

#### نقاط مهمة للامتحان

- وضع الاسترداد يحدث عند تغير قياسات الإقلاع (UEFI وSecure Boot وBCD وTPM)؛ الوقاية `Suspend-BitLocker -RebootCount`.
- كلمة مرور الاسترداد 48 رقماً، وتُحفظ في AD في كائنات `msFVE-RecoveryInformation` تحت كائن الحاسوب؛ عرضها بـ BitLocker Recovery Password Viewer والبحث بـ Key ID.
- الأدوات: `manage-bde -status|-protectors`، و`Get-BitLockerVolume`، و`Backup-BitLockerKeyProtector`، و`repair-bde`، و`Get-Tpm`.
- Azure: SSE افتراضي، وCMK عبر Disk Encryption Set، وEncryption at host يغطي Temp والـ Cache، وADE داخل الضيف ويتوقف في 15 سبتمبر 2028.
- ADE يحتاج Key Vault في المنطقة نفسها مفعّلاً لتشفير الأقراص.

#### أسئلة مراجعة

1. ثلاثة Servers دخلت وضع الاسترداد صباح اليوم نفسه. ما السؤال الأول الذي تطرحه؟
   <details><summary>الإجابة</summary>ما الذي تغير في سلسلة الإقلاع ليلاً؛ غالباً تحديث برامج ثابتة أو إعداد Secure Boot طُبق دون تعليق BitLocker. ثم تُسترجع مفاتيح الاسترداد من الضمان.</details>
2. Server مشفر ولا يوجد مفتاحه في AD رغم وجود GPO. ما خطوتان للتحقق والإصلاح؟
   <details><summary>الإجابة</summary>التحقق من تطبيق GPO على الـ Server ومن أحداث BitLocker-API لفشل الضمان، ثم ضمان المفتاح يدوياً بـ `Backup-BitLockerKeyProtector` باستخدام معرف حامي RecoveryPassword.</details>
3. فريق يريد تشفير القرص المؤقت (Temp) لجهاز Azure دون الاعتماد على امتداد داخل الضيف. ما الخيار؟
   <details><summary>الإجابة</summary>Encryption at host، بعد تسجيل الميزة في الـ Subscription واختيار حجم يدعمها؛ SSE وحده لا يغطي Temp، وADE داخل الضيف ومعلن إيقافه.</details>
4. أجهزة Azure تستخدم CMK توقفت فجأة. أين تبحث؟
   <details><summary>الإجابة</summary>في المفتاح داخل Key Vault (معطل؟ محذوف؟ إصدار منتهٍ؟) وفي هوية Disk Encryption Set وصلاحياتها، وفي سجل النشاط لمعرفة التغيير.</details>
5. قرص بيانات مشفر تالف جزئياً ولا يُفتح. ما الأداة الأخيرة قبل الاستعادة من الـ Backup؟
   <details><summary>الإجابة</summary>`repair-bde` لنسخ ما يمكن استرداده إلى قرص آخر باستخدام كلمة مرور الاسترداد أو مفتاح الاسترداد.</details>

#### اللابات وبنك الأسئلة

- [Lab 05-05-02: AD Snapshots واستعادة السمات ونسخ GPO ومزامنة كلمة مرور DSRM والنسخ المحمية بـ BitLocker](../../../windows-server/05-security-and-troubleshooting/05-backup-and-disaster-recovery/labs/win-lab-05-05-02-ad-snapshots-gpo-and-bitlocker-recovery/README.md) — المستوى المتوسط، وفيه جزء استرداد BitLocker (غير مُعيَّن رسمياً لهذا الموضوع في ملف الـ Lab).
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/az-802/7.2.g.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).
- الوحدة: [05-05 الـ Backup والتعافي من الكوارث](../../../windows-server/05-security-and-troubleshooting/05-backup-and-disaster-recovery/README.md).
- أقسام مرتبطة: الفصل 5 القسمان [5.3.j BitLocker و5.3.k الأحجام المشفرة](05-storage-and-files.md)، و[3.2.a تخزين أجهزة Azure](03-virtual-machines.md#topic-3.2.a).
- Labs إضافية لهذا الموضوع: [WIN 06-05-08](../../../windows-server/06-hybrid-and-azure/05-hybrid-storage-and-files/labs/win-lab-06-05-08-bitlocker-server-volumes/README.md) (أساسي)، [WIN 06-05-09](../../../windows-server/06-hybrid-and-azure/05-hybrid-storage-and-files/labs/win-lab-06-05-09-azure-vm-disk-encryption/README.md) (متوسط)، [WIN 06-05-10](../../../windows-server/06-hybrid-and-azure/05-hybrid-storage-and-files/labs/win-lab-06-05-10-encrypted-volume-recovery-hunt/README.md) (متقدم).

<a id="topic-7.2.h"></a>
### 7.2.h — استكشاف أعطال التخزين (Troubleshoot storage issues)

#### الشرح

تحت الهدف 7.2، أعطال التخزين تظهر بأشكال مختلفة: قرص لا يظهر، أو حجم للقراءة فقط، أو مساحة ممتلئة، أو بطء، أو مسار iSCSI مقطوع، أو قرص افتراضي في Storage Spaces متدهور، أو نسخ DFS متأخر. المنهجية: **انزل الطبقات من الأسفل** — الوسيط المادي أو الشبكي (SAN وiSCSI وMPIO)، ثم القرص في Windows، ثم التجمع والقرص الافتراضي (Storage Spaces)، ثم الحجم ونظام الملفات، ثم الطبقة فوقه (مشاركة SMB، حصص FSRM، DFSR، CSV في الـ Cluster).

**1. القرص لا يظهر أو يظهر Offline:**

- `Get-Disk` يعرض `OperationalStatus` و`IsOffline` و`OfflineReason`. من الأسباب: **SAN Policy** (`Get-StorageSetting` ← `NewDiskPolicy`؛ على Windows Server تجعل الأقراص المشتركة الجديدة Offline افتراضياً، القيمة *OfflineShared*)، أو **تعارض التوقيع** (Signature collision) عند استنساخ قرص أو LUN Snapshot، أو أن الـ Cluster يملك القرص.
- الإصلاح: `Set-Disk -Number <n> -IsOffline $false`، وإن كان للقراءة فقط `Set-Disk -IsReadOnly $false`، ثم `Update-HostStorageCache` لإعادة المسح.
- قرص جديد فارغ يحتاج `Initialize-Disk` (GPT مفضل؛ MBR محدود بـ 2 TB).

**2. iSCSI وMPIO:**

- `Get-IscsiTargetPortal` و`Get-IscsiTarget` (هل `IsConnected`؟) و`Get-IscsiSession` و`Get-IscsiConnection`: الـ Sessions والمسارات الفعلية.
- **الاتصال الدائم:** Session أُنشئت دون `-IsPersistent $true` تختفي بعد إعادة التشغيل، فيختفي القرص.
- **CHAP:** فشل المصادقة يمنع الدخول إلى الهدف؛ الاسم والسر يجب أن يتطابقا على الطرفين، وعلى الهدف قائمة المبادرين المسموح بهم (IQN).
- **MPIO:** يجب تثبيت الميزة (`Install-WindowsFeature Multipath-IO`) وتفعيل المطالبة بأقراص iSCSI (`Enable-MSDSMAutomaticClaim -BusType iSCSI`)، وإلا ظهر كل LUN مرتين (مرة لكل مسار). `mpclaim -s -d` و`Get-MSDSMGlobalDefaultLoadBalancePolicy` لعرض الـ Policy (مثل Round Robin أو Fail Over Only أو Least Queue Depth). مسار فاشل يظهر كمسار ناقص في `mpclaim -s -d <disk#>`.
- الشبكة: الـ Port الافتراضي لـ iSCSI هو **TCP 3260**، وشبكة تخزين منفصلة، وتطابق MTU (Jumbo frames) على كل المسار.

**3. Storage Spaces وStorage Spaces Direct:**

- `Get-PhysicalDisk` (`HealthStatus`: Healthy/Warning/Unhealthy، و`OperationalStatus` مثل Lost Communication أو Predictive Failure)، و`Get-StoragePool`، و`Get-VirtualDisk` (Healthy/Degraded/Detached)، و`Get-StorageJob` (إصلاح أو إعادة موازنة جارية).
- قرص افتراضي **Degraded** يعني فقد نسخة من البيانات مع استمرار الخدمة؛ استبدل القرص الفاشل: `Set-PhysicalDisk -Usage Retired`، ثم إضافة القرص الجديد إلى التجمع، ثم `Repair-VirtualDisk`، ثم `Remove-PhysicalDisk`.
- قرص **Detached** قد يحتاج `Connect-VirtualDisk`.
- في S2D: `Get-StorageSubSystem Cluster* | Get-StorageHealthReport`، و`Get-HealthFault` لأعطال خدمة الصحة، و`Debug-StorageSubSystem`.
- **CSV في الوضع المعاد توجيهه (Redirected access):** `Get-ClusterSharedVolumeState` يبين هل الإدخال/الإخراج يمر مباشرة أم عبر الشبكة إلى العقدة المالكة (Block أو File redirected)، وهو سبب شائع للبطء بعد فشل مسار تخزين أو أثناء Backup.

**4. الحجم ونظام الملفات:**

- `Get-Volume` (`HealthStatus` و`SizeRemaining`)، و`Repair-Volume -Scan` (فحص عبر الإنترنت دون فصل الحجم)، و`Repair-Volume -SpotFix` (إصلاح سريع للأخطاء المسجلة بفصل قصير)، و`Repair-Volume -OfflineScanAndFix`. وما يقابلها `chkdsk /scan` و`chkdsk /spotfix`.
- **ReFS** لا يستخدم `chkdsk` بالطريقة نفسها؛ يعتمد على تدفقات السلامة (Integrity streams) والإصلاح التلقائي من النسخ في Storage Spaces المعكوسة، ويسجل أحداثه في Event Viewer من المصدر `Microsoft-Windows-ReFS`.
- **الامتلاء:** ابحث عن المستهلك (ملفات الـ Backup، سجلات IIS، مجلد `DfsrPrivate\ConflictAndDeleted`، الـ Shadow copies في VSS)، وتحقق من **حصص FSRM** الصارمة (Hard quota) التي تجعل المستخدم يرى «القرص ممتلئ» رغم وجود مساحة على الحجم، ومن **إلغاء التكرار (Deduplication)** ووظائف التنظيف (`Get-DedupStatus`).
- **توسيع الحجم:** `Get-PartitionSupportedSize` ثم `Resize-Partition`؛ لا يمكن التوسيع إن لم تكن المساحة غير المخصصة مجاورة للقسم.

**5. الأحداث المهمة في سجل System:** المصدر `disk` الحدث **7** (Bad block) و**11** (خطأ في Disk controller) و**51** (خطأ أثناء عملية ترحيل صفحات)، و**153** (أُعيدت محاولة عملية إدخال/إخراج)، والمصدر `storport` أو برنامج التشغيل الحدث **129** (إعادة ضبط بسبب Timeout)، و`Ntfs` الحدث **55** و**98** (تلف أو حاجة لفحص نظام الملفات). وفي iSCSI أحداث المصدر `iScsiPrt`. تكرار 129 و153 يشير غالباً إلى مسار أو مصفوفة متأخرة لا إلى نظام الملفات.

**6. Azure:** القرص المُدار لا يظهر في الضيف بعد إرفاقه (يحتاج تهيئة وتنسيقاً)، أو زمن استجابة مرتفع بسبب حدود IOPS للقرص أو الحجم (الموضوع 7.2.e)، أو اختيار تخزين مؤقت (Host caching) غير مناسب لنوع الحمل.

| العرض | التحقق | الإصلاح النموذجي |
|---|---|---|
| LUN جديد Offline | `Get-Disk` ← OfflineReason، `Get-StorageSetting` | `Set-Disk -IsOffline $false` |
| كل LUN يظهر مرتين | `Get-Disk` بأرقام تسلسلية مكررة | تثبيت MPIO وتفعيل المطالبة بـ iSCSI |
| القرص يختفي بعد إعادة التشغيل | `Get-IscsiSession` ← IsPersistent | إعادة الاتصال بـ `-IsPersistent $true` |
| Virtual disk Degraded | `Get-PhysicalDisk`، `Get-StorageJob` | استبدال القرص و`Repair-VirtualDisk` |
| مستخدم يرى «القرص ممتلئ» ومساحة الحجم متوفرة | `Get-FsrmQuota` | رفع الحصة أو تنظيف المجلد |
| بطء على CSV | `Get-ClusterSharedVolumeState` | إصلاح مسار التخزين للعقدة |

```mermaid
flowchart TD
    A["عطل تخزين"] --> B["الوسيط: iSCSI/MPIO/SAN<br/>Get-IscsiSession، mpclaim"]
    B --> C["القرص: Get-Disk<br/>Offline؟ ReadOnly؟"]
    C --> D["التجمع: Get-StoragePool / Get-VirtualDisk<br/>Degraded؟"]
    D --> E["الحجم: Get-Volume / Repair-Volume<br/>NTFS أو ReFS"]
    E --> F["فوق الحجم: SMB / FSRM / DFSR / CSV"]
```

#### مثال عملي

بعد إعادة تشغيل `FS03` اختفى الحجم `E:` الموجود على LUN عبر iSCSI، وكان يُرى من قبل مرتين أحياناً:

```powershell
Get-IscsiTarget | Format-Table NodeAddress, IsConnected
Get-IscsiSession | Format-Table TargetNodeAddress, IsConnected, IsPersistent, NumberOfConnections
```

```text
NodeAddress                                          IsConnected
-----------                                          -----------
iqn.1991-05.com.microsoft:stor01-fs03data-target           False
```

مخرجات تمثيلية. الهدف غير متصل ولا توجد Session دائمة. نعيد الاتصال بمسارين دائمين مع تفعيل المسارات المتعددة:

```powershell
Install-WindowsFeature Multipath-IO        # يتطلب إعادة تشغيل إن لم تكن مثبتة
Enable-MSDSMAutomaticClaim -BusType iSCSI
Set-MSDSMGlobalDefaultLoadBalancePolicy -Policy RR
$t = 'iqn.1991-05.com.microsoft:stor01-fs03data-target'
Connect-IscsiTarget -NodeAddress $t -TargetPortalAddress 10.30.1.10 -InitiatorPortalAddress 10.30.1.21 -IsPersistent $true -IsMultipathEnabled $true
Connect-IscsiTarget -NodeAddress $t -TargetPortalAddress 10.30.2.10 -InitiatorPortalAddress 10.30.2.21 -IsPersistent $true -IsMultipathEnabled $true
Get-Disk | Where-Object BusType -eq 'iSCSI' | Format-Table Number, FriendlyName, OperationalStatus, IsOffline
mpclaim -s -d
```

إذا ظهر القرص Offline بسبب SAN Policy:

```powershell
Set-Disk -Number 3 -IsOffline $false
Set-Disk -Number 3 -IsReadOnly $false
Get-Volume -DriveLetter E | Format-Table DriveLetter, FileSystem, HealthStatus, SizeRemaining
Repair-Volume -DriveLetter E -Scan
```

`Repair-Volume -Scan` يفحص الحجم وهو متصل، وإن وجد أخطاء يُجدول `-SpotFix` في نافذة صيانة قصيرة.

#### الأخطاء الشائعة

- ربط iSCSI دون `-IsPersistent $true`، فيختفي القرص بعد إعادة التشغيل.
- ربط مسارين دون MPIO، فيظهر LUN مرتين ويُخاطر بتلف البيانات إذا استُخدم الاثنان.
- تشغيل `chkdsk /f` على حجم كبير في وقت العمل بدلاً من `/scan` ثم `/spotfix`.
- استخدام أدوات NTFS على ReFS وتوقع السلوك نفسه.
- إزالة قرص مادي من تجمع Storage Spaces قبل اكتمال `Repair-VirtualDisk` ووظائف التخزين.
- تفسير «القرص ممتلئ» بامتلاء الحجم والسبب حصة FSRM صارمة.
- جعل قرص مشترك في Cluster Online على عقدة خارج إدارة الـ Cluster.

#### استكشاف الأعطال

1. **ابدأ بالأحداث** في System (disk وstorport وiScsiPrt وNtfs) لتعرف الطبقة.
2. **المسار:** `Test-NetConnection <target> -Port 3260`، والـ Sessions، وMPIO.
3. **القرص:** `Get-Disk` (Offline/ReadOnly/OfflineReason)، وSAN Policy.
4. **التجمع:** حالة الأقراص المادية والافتراضية ووظائف الإصلاح.
5. **الحجم:** `Get-Volume` و`Repair-Volume -Scan`، والمساحة وFSRM والـ Shadow copies.
6. **الـ Cluster:** `Get-ClusterSharedVolumeState` وأحداث الـ Cluster.
7. **DFSR:** `Get-DfsrBacklog` وأحداث `DFS Replication` (مثل التوقف بعد إيقاف غير نظيف) عند شكوى «الملفات لا تصل».

#### نقاط مهمة للامتحان

- `Get-Disk`/`Set-Disk -IsOffline|-IsReadOnly`، وSAN Policy (`Get-StorageSetting`، `NewDiskPolicy`).
- iSCSI: الـ Port 3260، و`Connect-IscsiTarget -IsPersistent $true -IsMultipathEnabled $true`، وCHAP.
- MPIO: `Install-WindowsFeature Multipath-IO`، و`Enable-MSDSMAutomaticClaim -BusType iSCSI`، و`mpclaim -s -d`.
- Storage Spaces: Degraded ← استبدال القرص ← `Repair-VirtualDisk`؛ `Get-StorageJob` للمتابعة.
- `Repair-Volume -Scan|-SpotFix|-OfflineScanAndFix` (المقابل `chkdsk /scan` و`/spotfix`).
- أحداث disk 7/11/51/153 وstorport 129 تشير غالباً لمشكلة وسيط أو مسار.

#### أسئلة مراجعة

1. LUN جديد مقدم لـ Server مستقل يظهر Offline في Disk Management. ما السبب الأرجح والحل؟
   <details><summary>الإجابة</summary>SAN Policy على Windows Server تجعل الأقراص المشتركة الجديدة Offline (`OfflineShared`)؛ الحل `Set-Disk -IsOffline $false` (ومراجعة `-IsReadOnly`)، أو تغيير الـ Policy إن كان ذلك مقصوداً.</details>
2. كل قرص iSCSI يظهر مرتين بعد إضافة مسار ثانٍ. ماذا ينقص؟
   <details><summary>الإجابة</summary>ميزة MPIO أو تفعيل المطالبة بأقراص iSCSI (`Enable-MSDSMAutomaticClaim -BusType iSCSI`)، ثم إعادة التشغيل حتى يدمج DSM المسارين في قرص واحد.</details>
3. قرص افتراضي في Storage Spaces حالته Degraded. ما الخطوات الصحيحة؟
   <details><summary>الإجابة</summary>تحديد القرص المادي الفاشل بـ `Get-PhysicalDisk`، ووضعه Retired، وإضافة قرص جديد للتجمع، ثم `Repair-VirtualDisk` ومتابعة `Get-StorageJob` حتى الاكتمال، ثم إزالة القرص الفاشل.</details>
4. حجم NTFS بحجم 20 TB عليه أخطاء مسجلة. كيف تصلحه بأقل توقف؟
   <details><summary>الإجابة</summary>`Repair-Volume -Scan` (أو `chkdsk /scan`) أثناء العمل لتحديد الأخطاء، ثم `Repair-Volume -SpotFix` (أو `chkdsk /spotfix`) في نافذة قصيرة لإصلاح الأخطاء المسجلة فقط.</details>
5. VMs على CSV أصبحت بطيئة على عقدة واحدة في الـ Cluster فقط. ما الذي تتحقق منه؟
   <details><summary>الإجابة</summary>`Get-ClusterSharedVolumeState` لمعرفة هل العقدة في وضع الوصول المعاد توجيهه (Redirected) بسبب فقدها مسار التخزين المباشر، ثم مسارات iSCSI/MPIO أو FC لتلك العقدة.</details>

#### اللابات وبنك الأسئلة

- [Lab 04-03-01: iSCSI Target Server وCHAP وMPIO](../../../windows-server/04-infrastructure-services/03-iscsi-storage/labs/win-lab-04-03-iscsi-mpio/README.md) — المستوى المتوسط.
- [Lab 04-03-03: أعطال iSCSI المتعددة: LUNs مفقودة ومسارات فاشلة](../../../windows-server/04-infrastructure-services/03-iscsi-storage/labs/win-lab-04-03-03-iscsi-path-troubleshooting/README.md) — المستوى المتقدم.
- [Lab 04-01-03: تتبع رفض الوصول وطبقة المشاركة وتدقيق SMB](../../../windows-server/04-infrastructure-services/01-file-storage-and-permissions/labs/win-lab-04-01-03-access-denied-hunt-acl-smb-audit/README.md) — المستوى المتقدم.
- [Lab 04-05-03: سيناريوهات فشل الـ Cluster](../../../windows-server/04-infrastructure-services/05-failover-clustering/labs/win-lab-04-05-03-cluster-failure-recovery/README.md) — المستوى المتقدم.
- [Lab 04-02-03: تراكم DFSR والاستعادة](../../../windows-server/04-infrastructure-services/02-dfs-namespaces-and-replication/labs/win-lab-04-02-03-dfsr-backlog-recovery/README.md) — المستوى المتقدم.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/az-802/7.2.h.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html). الوحدة: [04-03 تخزين iSCSI](../../../windows-server/04-infrastructure-services/03-iscsi-storage/README.md).
- أقسام مرتبطة: الفصل 5 [التخزين وخدمات الملفات (5.3.a الأقراص، 5.3.b وStorage Spaces، 5.3.i وiSCSI)](05-storage-and-files.md)، و[7.2.e أعطال الأداء](#topic-7.2.e).
- Labs إضافية لهذا الموضوع: [WIN 05-04-04](../../../windows-server/05-security-and-troubleshooting/04-auditing-and-event-logs/labs/win-lab-05-04-04-performance-baseline-and-wac-monitoring/README.md) (أساسي).


<a id="topic-7.3.a"></a>
### 7.3.a — استعادة الكائنات من سلة محذوفات AD (Restore objects from AD Recycle Bin)

#### الشرح

تحت الهدف 7.3 (استكشاف أعطال Active Directory)، أكثر «عطل» يواجهه مسؤول AD في الواقع ليس انهيار Server بل **حذف خاطئ**: مستخدم مهم، أو مجموعة أمان تحمل صلاحيات مشروع، أو OU كاملة بما فيها من حسابات. **سلة محذوفات Active Directory (AD Recycle Bin)** هي الميزة التي تجعل التراجع عن هذا الحذف عملية دقائق دون إيقاف أي DC ودون Backup.

**ماذا يحدث للكائن عند حذفه؟** بدون السلة يتحول الكائن مباشرة إلى **شاهد (Tombstone)**: تُنزع منه معظم السمات (Attributes)، ومنها عضوية المجموعات ووصف الحساب والهاتف وغيرها، ويُنقل إلى الـ Container المخفية `CN=Deleted Objects`، ويبقى فيها مدة **عمر الشاهد (Tombstone lifetime)** ثم يمسحه جامع المهملات (Garbage collection). إعادة إحياء الشاهد ممكنة تقنياً لكنها تعيد كائناً «عارياً» من معظم سماته. أما مع السلة فتصبح دورة الحياة مرحلتين:

| الحالة | السمة المميزة | السمات المحفوظة | المدة | قابل للاستعادة بالسلة؟ |
|---|---|---|---|---|
| حي (Live) | — | كلها | — | — |
| محذوف (Deleted object) | `isDeleted = TRUE` | كلها تقريباً، ومنها الـ Links مثل عضوية المجموعات | `msDS-deletedObjectLifetime` | نعم، استعادة كاملة |
| مُعاد تدويره (Recycled object) | `isRecycled = TRUE` | قليل منها فقط (مثل الشاهد القديم) | `tombstoneLifetime` | لا |
| ممسوح | — | — | — | لا (يلزم Backup) |

القيمتان مخزنتان في الكائن `CN=Directory Service,CN=Windows NT,CN=Services,CN=Configuration,DC=...`. إذا كانت `msDS-deletedObjectLifetime` فارغة (الافتراضي) فهي تساوي قيمة `tombstoneLifetime`، وهذه 180 يوماً في الـ Forests الحديثة. أي أن لديك افتراضياً نحو 180 يوماً لاستعادة كائن محذوف بكامل سماته.

**المتطلبات والقيود:**

- مستوى وظيفي للـ Forest (Forest functional level) لا يقل عن **Windows Server 2008 R2**. الـ Forests الجديدة على Windows Server 2025 تبدأ بمستوى 2016 على الأقل، فالشرط متحقق، لكن **السلة لا تُفعّل تلقائياً** في أي إصدار.
- التفعيل على مستوى الـ Forest كلها و**لا يمكن التراجع عنه** (Irreversible).
- الكائنات التي حُذفت **قبل** التفعيل تبقى شواهد عادية، ولا تعيدها السلة؛ لها الاستعادة الموثوقة من Backup (الموضوع 7.3.b).
- السلة تحمي من **الحذف**، لا من **التعديل الخاطئ** للسمات. إذا غُيّر وصف مئات الحسابات أو أُفرغت مجموعة من أعضائها فالسلة لا تساعد؛ هنا تفيد **AD Snapshots** بـ `ntdsutil snapshot` مع `dsamain` لقراءة القيم القديمة، أو الاستعادة الموثوقة.

**طرق التفعيل والاستعادة:**

1. **Active Directory Administrative Center (ADAC):** انقر بالزر الأيمن على اسم الـ Domain في جزء التنقل ← **Enable Recycle Bin** ← تأكيد، ثم حدّث العرض (F5). بعدها تظهر الـ Container **Deleted Objects** تحت الـ Domain، وفيها لكل كائن الأمران **Restore** (إلى المكان الأصلي، أي `lastKnownParent`) و**Restore To** (إلى OU أخرى)، مع أعمدة مثل *When Deleted* و*Last known parent*.
2. **PowerShell (الوحدة ActiveDirectory):** `Enable-ADOptionalFeature` للتفعيل، و`Get-ADObject -IncludeDeletedObjects` للبحث، و`Restore-ADObject` للاستعادة، مع `-TargetPath` لاستعادة الكائن في مكان آخر.

التفعيل تعديل على قسم الإعدادات (Configuration partition) تتولاه الوحدة التي تحمل دور **Domain Naming Master**، ثم يُنسخ إلى باقي الوحدات؛ لذلك انتظر اكتمال النسخ قبل الاعتماد على السلة في كل المواقع.

**ترتيب الاستعادة الهرمي:** إذا حُذفت OU بما فيها، فلا يمكن استعادة الأبناء قبل الأب، لأن الأب نفسه غير موجود. استعد الـ OU أولاً، ثم الكائنات التي `lastKnownParent` لها يساوي الـ OU المستعادة. وفي الشجرة العميقة كرر الخطوة من الأعلى إلى الأسفل.

**ما الذي يعود مع الكائن؟** الـ SID نفسه (فتعود صلاحيات NTFS والمشاركات التي تشير إليه)، والـ objectGUID، وكلمة المرور، وعضوية المجموعات (لأن Links العضوية تبقى في حالة معطلة ثم تُفعّل)، وحالة التمكين. أما ما حذفه المسؤول **خارج** AD، مثل صندوق بريد في نظام آخر أو مجلد المستخدم، فليس من شأن السلة.

```mermaid
flowchart LR
    L["كائن حي<br/>Live"] -- "حذف" --> D["Deleted object<br/>isDeleted=TRUE<br/>كل السمات محفوظة"]
    D -- "Restore-ADObject<br/>أو Restore في ADAC" --> L
    D -- "بعد msDS-deletedObjectLifetime" --> R["Recycled object<br/>isRecycled=TRUE"]
    R -- "بعد tombstoneLifetime" --> G["مسح نهائي<br/>Garbage collection"]
    R -. "لا استعادة إلا من Backup" .-> B["الاستعادة الموثوقة<br/>DSRM + ntdsutil"]
```

**الوقاية:** خيار **Protect object from accidental deletion** (السمة المقابلة في PowerShell `ProtectedFromAccidentalDeletion`) يضيف إلى الكائن إدخالات رفض (Deny) لـ Everyone على *Delete* و*Delete subtree*، وهو مفعل افتراضياً على الـ OUs التي تُنشأ من ADUC أو ADAC أو بـ `New-ADOrganizationalUnit`، أما المستخدمون والمجموعات فلا يُحمَون افتراضياً. ويُضاف إليه تقليل من يملك صلاحية الحذف عبر التفويض (الموضوع 6.2.h).

#### مثال عملي

حذف مساعد OU باسم `Finance` فيها 40 مستخدماً ومجموعتان. نتحقق أولاً من أن السلة مفعلة في الـ Forest:

```powershell
Import-Module ActiveDirectory
Get-ADOptionalFeature -Filter "Name -eq 'Recycle Bin Feature'" |
    Select-Object Name, EnabledScopes
```

```text
Name                EnabledScopes
----                -------------
Recycle Bin Feature {CN=Partitions,CN=Configuration,DC=corp,DC=example,DC=com, CN=NTDS Settings,CN=DC01,...}
```

مخرجات تمثيلية: وجود قيم في `EnabledScopes` يعني أن السلة مفعلة. لو كانت فارغة لكان التفعيل (قبل الحذف وليس بعده):

```powershell
Enable-ADOptionalFeature -Identity 'Recycle Bin Feature' -Scope ForestOrConfigurationSet `
    -Target 'corp.example.com' -Server (Get-ADForest).DomainNamingMaster
```

البحث عن المحذوفات ومعرفة المدة المتبقية:

```powershell
Get-ADObject -Filter 'isDeleted -eq $true -and Name -like "*Finance*"' -IncludeDeletedObjects `
    -Properties lastKnownParent, whenChanged |
    Format-Table Name, ObjectClass, lastKnownParent, whenChanged -AutoSize

# كم يوماً تبقى المحذوفات قابلة للاستعادة؟
$ds = "CN=Directory Service,CN=Windows NT,CN=Services,$((Get-ADRootDSE).configurationNamingContext)"
Get-ADObject $ds -Properties tombstoneLifetime, msDS-deletedObjectLifetime
```

```text
Name                                              ObjectClass        lastKnownParent                     whenChanged
----                                              -----------        ---------------                     -----------
Finance...                                        organizationalUnit OU=Corp,DC=corp,DC=example,DC=com   12/20/2026 09:41
```

مخرجات تمثيلية ومختصرة؛ اسم الكائن المحذوف يحمل بعد الاسم الأصلي لاحقة `DEL:` ومعرّفه (اختُصرت هنا بالنقاط)، ولذلك يُبحث بـ `-like`. الاستعادة من الأعلى إلى الأسفل:

```powershell
# 1) الـ OU نفسها
Get-ADObject -LDAPFilter '(&(isDeleted=TRUE)(msDS-LastKnownRDN=Finance))' -IncludeDeletedObjects |
    Restore-ADObject

# 2) كل ما كان بداخلها مباشرة
Get-ADObject -Filter 'isDeleted -eq $true -and lastKnownParent -eq "OU=Finance,OU=Corp,DC=corp,DC=example,DC=com"' `
    -IncludeDeletedObjects | Restore-ADObject

# 3) التحقق من عودة العضوية لمستخدم
Get-ADUser 'salma.nasser' -Properties MemberOf | Select-Object -ExpandProperty MemberOf

# 4) حماية الـ OU من تكرار الخطأ
Set-ADOrganizationalUnit 'OU=Finance,OU=Corp,DC=corp,DC=example,DC=com' -ProtectedFromAccidentalDeletion $true
```

ولاستعادة مستخدم واحد إلى OU مؤقتة للمراجعة: `Get-ADObject -LDAPFilter '(&(isDeleted=TRUE)(msDS-LastKnownRDN=Omar Khalil))' -IncludeDeletedObjects | Restore-ADObject -TargetPath 'OU=Quarantine,DC=corp,DC=example,DC=com'`. السمة `msDS-LastKnownRDN` تحفظ الاسم الأصلي (RDN) للكائن المحذوف، والبحث بها أدق من `-like` على الاسم المعدّل. وبعد استعادة الأب في الخطوة 1 تعود قيمة `lastKnownParent` للأبناء لتشير إلى الـ DN الحي للـ OU، ولذلك تنجح الخطوة 2. في ADAC تكافئ ذلك **Restore To**.

#### الأخطاء الشائعة

- تفعيل السلة **بعد** وقوع الحذف ثم توقع استعادة الكائنات؛ ما حُذف قبل التفعيل لا يعود بها.
- محاولة استعادة المستخدمين قبل استعادة الـ OU الأم، فيفشل الأمر لأن الأب غير موجود.
- إنشاء حساب جديد بالاسم نفسه بدلاً من الاستعادة: SID جديد، فتضيع كل الصلاحيات والعضويات.
- الاعتماد على السلة لإصلاح **تعديل** خاطئ على السمات.
- انتظار أكثر من مدة `msDS-deletedObjectLifetime`؛ بعدها يصبح الكائن Recycled ولا يعود إلا من Backup.
- تعطيل `ProtectedFromAccidentalDeletion` للنقل ثم نسيان إعادته.
- الاستعادة على DC في فرع ثم الاستغراب من عدم ظهور الكائن في المقر قبل اكتمال النسخ.

#### استكشاف الأعطال

1. **لا تظهر Container Deleted Objects في ADAC:** تحقق من التفعيل بـ `Get-ADOptionalFeature`، ثم من النسخ إلى الوحدة التي يتصل بها ADAC، ثم حدّث العرض.
2. **`Restore-ADObject` يفشل بخطأ يخص الأب:** ابحث عن الأب المحذوف بالسمة `lastKnownParent` واستعده أولاً، أو استخدم `-TargetPath` إلى OU موجودة.
3. **يفشل بسبب تعارض الاسم:** يوجد الآن كائن حي بالاسم نفسه (أنشأه أحدهم بعد الحذف). أعد تسمية الحي أو احذفه بعد التأكد، أو استعد إلى مكان آخر.
4. **لا يجد البحث الكائن:** نسيت `-IncludeDeletedObjects`، أو الكائن تجاوز المدة فصار Recycled، أو حُذف قبل تفعيل السلة. هنا الحل الاستعادة الموثوقة.
5. **من حذف ومتى؟** فعّل تدقيق تغييرات خدمة الدليل (Audit Directory Service Changes)، وابحث في سجل Security عن الحدث **5141** (حذف كائن في خدمة الدليل). يُسجَّل الحدث على الـ DC الذي نُفذ عليه الحذف فقط، وبشرط وجود SACL تدقيق على الكائن أو أحد آبائه يدقق عملية الحذف (راجعه في تبويب *Security* ← *Advanced* ← *Auditing* للـ Domain أو الـ OU). واستخدم `repadmin /showobjmeta` على الكائن المستعاد لمعرفة الوحدة الأصلية للتغيير.

#### نقاط مهمة للامتحان

- السلة تتطلب Forest functional level ‏Windows Server 2008 R2 أو أعلى، والتفعيل لا رجعة فيه ولا يتم تلقائياً.
- التفعيل: `Enable-ADOptionalFeature -Identity 'Recycle Bin Feature' -Scope ForestOrConfigurationSet -Target <forest>` أو **Enable Recycle Bin** في ADAC.
- الاستعادة: `Get-ADObject -IncludeDeletedObjects` ثم `Restore-ADObject` (و`-TargetPath` لمكان آخر)، أو **Restore**/**Restore To** في ADAC.
- الاستعادة هرمية: الأب أولاً ثم الأبناء عبر `lastKnownParent`.
- الكائن المستعاد يحتفظ بالـ SID وكلمة المرور وعضوية المجموعات.
- المدة الافتراضية تساوي `tombstoneLifetime` (‏180 يوماً) ما لم تُضبط `msDS-deletedObjectLifetime`.

#### أسئلة مراجعة

1. حُذف مستخدم قبل ثلاثة أيام، والسلة مفعلة منذ سنة. أنشأ مكتب الدعم حساباً جديداً بالاسم نفسه فلم يستطع المستخدم فتح ملفاته. لماذا وما الحل الصحيح؟
   <details><summary>الإجابة</summary>الحساب الجديد له SID جديد لا يظهر في قوائم الصلاحيات. الحل حذف (أو إعادة تسمية) الحساب الجديد ثم استعادة الأصلي بـ `Restore-ADObject` فيعود بالـ SID القديم وعضوياته.</details>
2. حُذفت OU فيها 200 حساب. نفذت `Restore-ADObject` على كل الكائنات المحذوفة دفعة واحدة فاستُعيد بعضها وفشل الباقي. ما السبب؟
   <details><summary>الإجابة</summary>الترتيب: الكائنات الأبناء لا تُستعاد قبل أن تعود الـ OU الأم. يجب استعادة الـ OU أولاً ثم الأبناء عبر `lastKnownParent`، وتكرار ذلك لكل مستوى.</details>
3. غيّر Script خاطئ سمة `department` لكل المستخدمين. هل تساعد السلة؟
   <details><summary>الإجابة</summary>لا، فهي للكائنات المحذوفة فقط. يُستخدم مصدر بيانات صحيح (HR)، أو AD Snapshot مع `dsamain` لقراءة القيم القديمة وإعادة كتابتها، أو استعادة موثوقة عند الحاجة.</details>
4. فعّلت السلة اليوم لتستعيد مجموعة حُذفت أمس. ما النتيجة؟
   <details><summary>الإجابة</summary>لن تظهر المجموعة ككائن قابل للاستعادة الكاملة لأنها حُذفت قبل التفعيل وأصبحت شاهداً بلا عضوية. الحل استعادة موثوقة من Backup للنظام في DSRM.</details>
5. أين تُعرف المدة التي يبقى فيها الكائن قابلاً للاستعادة، وما قيمتها الافتراضية؟
   <details><summary>الإجابة</summary>في السمة `msDS-deletedObjectLifetime` على كائن `CN=Directory Service` في قسم الإعدادات؛ إن كانت فارغة فتساوي `tombstoneLifetime`، أي 180 يوماً في الـ Forests الحديثة.</details>

#### اللابات وبنك الأسئلة

- [Lab 02-02-01: تصميم الـ OUs والمستخدمين بالجملة ومجموعات AGDLP والتفويض وgMSA وسلة المحذوفات](../../../windows-server/02-active-directory/02-ous-users-and-groups/labs/win-lab-02-02-ou-delegation-gmsa/README.md) — المستوى الأساسي.
- [Lab 05-05-01: Backup حالة النظام لـ AD وسلة المحذوفات والاستعادة الموثوقة في DSRM](../../../windows-server/05-security-and-troubleshooting/05-backup-and-disaster-recovery/labs/win-lab-05-05-ad-backup-and-restore/README.md) — المستوى الأساسي.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/az-802/7.3.a.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html). الوحدتان: [02-02 الـ OUs والمستخدمون والمجموعات](../../../windows-server/02-active-directory/02-ous-users-and-groups/README.md)، و[05-05 الـ Backup والتعافي من الكوارث](../../../windows-server/05-security-and-troubleshooting/05-backup-and-disaster-recovery/README.md).
- أقسام مرتبطة: [1.3.a المستخدمون والمجموعات](01-ad-ds.md#topic-1.3.a)، و[6.2.h التفويض في AD](06-security.md#topic-6.2.h)، و[7.3.b الاستعادة في DSRM](#topic-7.3.b).
- Labs إضافية لهذا الموضوع: [WIN 05-05-05](../../../windows-server/05-security-and-troubleshooting/05-backup-and-disaster-recovery/labs/win-lab-05-05-05-recycle-bin-and-gpo-restore-tickets/README.md) (متوسط)، [WIN 05-05-06](../../../windows-server/05-security-and-troubleshooting/05-backup-and-disaster-recovery/labs/win-lab-05-05-06-dsrm-authoritative-recovery-incident/README.md) (متقدم).

<a id="topic-7.3.b"></a>
### 7.3.b — استعادة قاعدة بيانات AD بوضع استعادة خدمات الدليل (Recover AD database by using Directory Services Restore Mode)

#### الشرح

تحت الهدف 7.3، عندما لا تكفي سلة المحذوفات (كائنات حُذفت قبل تفعيلها، أو تعديل جماعي خاطئ، أو قاعدة بيانات تالفة على DC) يصبح الحل **استعادة حالة النظام (System state)** للـ Domain Controller. ولأن قاعدة البيانات `NTDS.dit` لا يمكن استبدالها وخدمة الدليل تعمل، يُقلع الـ Server في **وضع استعادة خدمات الدليل (Directory Services Restore Mode, DSRM)**.

**ما هو DSRM؟** وضع إقلاع آمن خاص بالـ Controllers، يعمل فيه الـ Server دون تحميل AD DS، فتكون قاعدة البيانات **غير متصلة (Offline)** ويمكن استعادتها أو فحصها أو ضغطها. ولأن AD غير متاح فلا يمكن تسجيل الدخول بحساب Domain؛ يُستخدم **حساب مسؤول DSRM**، وهو حساب محلي في قاعدة SAM الخاصة بالـ DC، كلمة مروره تُحدد عند الترقية (المعامل `-SafeModeAdministratorPassword` في `Install-ADDSForest` و`Install-ADDSDomainController`). كلمة المرور هذه تختلف لكل DC، وغالباً تُنسى، فيجب توثيقها أو مزامنتها.

**إدارة كلمة مرور DSRM بـ ntdsutil:**

- `ntdsutil "set dsrm password" "reset password on server null" q q` تعيين كلمة جديدة على الـ Server المحلي (يطلبها بشكل تفاعلي).
- `ntdsutil "set dsrm password" "sync from domain account dsrmsync" q q` مزامنتها مع كلمة مرور حساب Domain مخصص (يمكن أن يبقى معطلاً)، وهي نسخ لمرة واحدة لا ربط دائم، لذلك تُكرر بمهمة مجدولة لتبقى متزامنة.

**طرق الدخول إلى DSRM:**

| الطريقة | الأمر أو المسار | ملاحظة |
|---|---|---|
| bcdedit | `bcdedit /set safeboot dsrepair` ثم إعادة التشغيل | يبقى الـ Server يقلع في DSRM حتى `bcdedit /deletevalue safeboot` |
| System Configuration | `msconfig` ← Boot ← Safe boot ← **Active Directory repair** | الأثر نفسه، وتُلغى العلامة بعد الانتهاء |
| قائمة الإقلاع المتقدمة | F8 أو Advanced startup ← **Directory Services Repair Mode** | يحتاج وصولاً إلى الشاشة؛ في Azure يُستخدم bcdedit مع Serial Console حسب توفره |

**بديل للصيانة دون DSRM:** منذ Windows Server 2008 يمكن إيقاف خدمة AD DS نفسها (`Stop-Service NTDS -Force`، المسماة **Restartable AD DS**) لعمليات مثل ضغط قاعدة البيانات أو فحصها بـ ntdsutil، بينما تبقى الخدمات الأخرى تعمل. لكن **استعادة حالة النظام لـ DC تتطلب DSRM**. السلوك الافتراضي أن حساب DSRM لا يُستخدم إلا في DSRM؛ ويغيّره السجل `DsrmAdminLogonBehavior` تحت `HKLM\SYSTEM\CurrentControlSet\Control\Lsa` (‏0 الافتراضي في DSRM فقط، و1 عند إيقاف AD DS أيضاً، و2 دائماً وهو غير مستحسن أمنياً).

**Backup حالة النظام:** بميزة **Windows Server Backup** (‏`Install-WindowsFeature Windows-Server-Backup`) والأمر `wbadmin start systemstatebackup -backupTarget:<volume>`. تشمل حالة النظام لـ DC قاعدة `NTDS.dit` وسجلاتها وSYSVOL والسجل (Registry) وملفات الإقلاع وغيرها. **عمر Backup المفيد لا يتجاوز عمر الشاهد** (180 يوماً)؛ استعادة أقدم منه تعيد كائنات انتهت شواهدها لدى الشركاء فتنشئ كائنات متبقية.

**نوعا الاستعادة:**

- **غير موثوقة (Non-authoritative):** تعيد قاعدة البيانات إلى حالة الـ Backup، ثم بعد الإقلاع العادي تحصل الوحدة على **InvocationID** جديد وتستقبل من الشركاء كل ما تغير بعد الـ Backup. مناسبة لقاعدة تالفة على DC واحد بينما الآخرون سليمون. **أي كائن حذفه الشركاء بعد الـ Backup سيُحذف مرة أخرى**، لذلك لا تصلح وحدها لإرجاع المحذوفات.
- **موثوقة (Authoritative):** بعد الاستعادة غير الموثوقة، **وقبل إعادة التشغيل**، تُعلَّم كائنات محددة بأنها المرجع بـ `ntdsutil "activate instance ntds" "authoritative restore" "restore object <DN>"` أو `"restore subtree <DN>"`. تزيد الأداة رقم إصدار سمات هذه الكائنات بمقدار كبير (100000 افتراضياً، ويمكن تحديده بالخيار `verinc <n>` بعد الـ DN)، فتفوز في حل التعارض وتُنسخ إلى كل الوحدات بدلاً من أن يُعاد حذفها. وتنشئ ntdsutil ملفاً نصياً بالكائنات المستعادة، وعند وجود Back-links مثل عضوية المجموعات ملف `.ldf` يُستورد على الوحدة نفسها بعد الإقلاع العادي واكتمال النسخ الوارد بـ `ldifde -i -k -f <file>` (الخيار `-k` يتجاهل أخطاء مثل وجود القيمة مسبقاً) لإعادة العضويات. لا تُستعاد الـ Schema استعادة موثوقة.

```mermaid
flowchart TD
    A["المشكلة"] --> B{"كائنات محذوفة<br/>والسلة كانت مفعلة؟"}
    B -- "نعم" --> RB["Restore-ADObject<br/>(7.3.a)"]
    B -- "لا" --> C{"قاعدة تالفة على DC واحد<br/>والآخرون سليمون؟"}
    C -- "نعم" --> NA["DSRM + wbadmin systemstaterecovery<br/>استعادة غير موثوقة"]
    C -- "لا: نريد إرجاع كائنات" --> AU["DSRM + استعادة غير موثوقة<br/>ثم ntdsutil authoritative restore<br/>قبل إعادة التشغيل"]
    NA --> Z["bcdedit /deletevalue safeboot<br/>إقلاع عادي ثم repadmin /showrepl"]
    AU --> Z
```

**صيانة قاعدة البيانات في الوضع غير المتصل:** من ntdsutil: `files` ← `info` (المسارات والأحجام)، و`integrity` (فحص بنية ESE)، و`semantic database analysis` ثم `go` (فحص منطقي)، و`compact to <folder>` لضغط القاعدة ثم نسخها مكان الأصلية. هذه أوامر تُستخدم عند التلف أو الحاجة لاستعادة مساحة، ودائماً بعد Backup.

#### مثال عملي

حُذفت OU باسم `Sales` قبل يومين في Forest لم تُفعّل فيها السلة. يوجد Backup حالة نظام ليلي على DC02 أُخذ قبل الحذف.

```powershell
# على DC02: معرفة نسخ الـ Backup المتاحة
wbadmin get versions -backupTarget:E:
# الدخول إلى DSRM
bcdedit /set safeboot dsrepair
Restart-Computer
```

بعد الإقلاع، سجّل الدخول بـ `.\Administrator` وكلمة مرور DSRM:

```powershell
wbadmin start systemstaterecovery -version:12/20/2026-01:00 -backupTarget:E: -quiet
# قبل إعادة التشغيل: تعليم الـ OU وما تحتها كمرجع
ntdsutil "activate instance ntds" "authoritative restore" "restore subtree OU=Sales,OU=Corp,DC=corp,DC=example,DC=com" q q
```

تطلب ntdsutil تأكيداً، ثم تعرض عدد السجلات التي حدّثتها ومقدار زيادة أرقام الإصدار (100000 افتراضياً) ونتيجة العملية. سيعرض ntdsutil أيضاً أسماء الملفات التي أنشأها (النص والـ LDF) في المجلد الحالي.

```powershell
bcdedit /deletevalue safeboot
Restart-Computer
# بعد الإقلاع العادي: استيراد الروابط العكسية إن وُجد ملف LDF
ldifde -i -k -f .\ar_20261222-101247_links_corp.example.com.ldf
# التحقق من انتشار الكائنات وأرقام الإصدار
repadmin /syncall DC02 /AdeP
repadmin /showobjmeta DC01 "OU=Sales,OU=Corp,DC=corp,DC=example,DC=com"
```

اسم ملف LDF في المثال توضيحي؛ استخدم الاسم الذي تطبعه الأداة. في مخرجات `showobjmeta` ترى رقم الإصدار للسمات قفز فوق 100000 وأن الوحدة الأصلية للتغيير هي DC02.

#### الأخطاء الشائعة

- إعادة التشغيل بعد `wbadmin` ونسيان `authoritative restore`، فتحذف الشركاء الكائنات المستعادة مرة أخرى.
- نسيان `bcdedit /deletevalue safeboot`، فيعود الـ Server إلى DSRM في كل إقلاع.
- عدم معرفة كلمة مرور DSRM لحظة الكارثة.
- استعادة Backup أقدم من عمر الشاهد.
- تنفيذ `restore subtree` على مستوى أعلى من اللازم (مثل Root الـ Domain)، فتُعاد قيم قديمة لكائنات لم تتضرر.
- اعتبار استعادة Snapshot لـ VM بديلاً عن Backup حالة النظام على منصة لا تدعم VM-GenerationID، فيقع تراجع USN.

#### استكشاف الأعطال

1. **لا يقبل حساب DSRM:** تأكد من استخدام `.\Administrator` لا حساب Domain، وأعد التعيين من وضع عادي عبر `ntdsutil "set dsrm password"`.
2. **`wbadmin` لا يجد نسخاً:** تحقق من الهدف بـ `wbadmin get versions -backupTarget:` ومن أن الـ Backup شمل System state.
3. **عادت الكائنات ثم اختفت:** الاستعادة كانت غير موثوقة؛ كررها مع `authoritative restore`.
4. **عادت الكائنات بلا عضوية في المجموعات:** استورد ملف LDF الذي أنشأته ntdsutil بـ `ldifde`.
5. **بعد الاستعادة لا تنسخ الوحدة:** راجع `repadmin /showrepl` وسجل Directory Service؛ الحدث 2095 يعني تراجع USN (استعادة غير مدعومة)، والحدث 2042 تجاوز عمر الشاهد.
6. **تلف القاعدة:** في DSRM أو مع إيقاف NTDS نفّذ `ntdsutil "activate instance ntds" files integrity q q` ثم `ntdsutil "activate instance ntds" "semantic database analysis" go q q`.

#### نقاط مهمة للامتحان

- DSRM يقلع الـ DC دون AD DS؛ الدخول بحساب مسؤول DSRM المحلي.
- الدخول: `bcdedit /set safeboot dsrepair`، والخروج: `bcdedit /deletevalue safeboot`.
- Backup: `wbadmin start systemstatebackup`؛ الاستعادة: `wbadmin start systemstaterecovery -version:` في DSRM.
- غير الموثوقة تُحدّث من الشركاء؛ الموثوقة بـ `ntdsutil "authoritative restore" "restore object|restore subtree"` قبل إعادة التشغيل، وتزيد رقم الإصدار 100000.
- كلمة مرور DSRM تُغيّر بـ `ntdsutil "set dsrm password"` وتُزامن بـ `sync from domain account`.
- عمر الـ Backup المفيد لا يتجاوز عمر الشاهد (180 يوماً).

#### أسئلة مراجعة

1. DC واحد من أربعة قاعدة بياناته تالفة، والباقي سليم. أي استعادة تختار؟
   <details><summary>الإجابة</summary>استعادة غير موثوقة في DSRM (أو إنزال الوحدة وإعادة ترقيتها)؛ فالشركاء يحملون البيانات الحديثة وستتلقاها الوحدة بعد الإقلاع.</details>
2. بعد استعادة حالة النظام في DSRM وإعادة التشغيل، ظهرت الـ OU المحذوفة دقائق ثم اختفت. ماذا حدث؟
   <details><summary>الإجابة</summary>كانت الاستعادة غير موثوقة، فنسخ الشركاء إليها الحذف الأحدث. كان يجب تشغيل `ntdsutil "authoritative restore" "restore subtree <DN>"` قبل إعادة التشغيل.</details>
3. مسؤول لا يعرف كلمة مرور DSRM لـ DC03 الذي يعمل بشكل طبيعي. كيف يصلح ذلك قبل الحاجة إليها؟
   <details><summary>الإجابة</summary>من الوضع العادي على DC03: `ntdsutil "set dsrm password" "reset password on server null" q q`، أو المزامنة مع حساب Domain مخصص بـ `sync from domain account`.</details>
4. ما الفرق بين إيقاف خدمة NTDS والإقلاع في DSRM؟
   <details><summary>الإجابة</summary>إيقاف NTDS يتيح صيانة القاعدة (فحص، ضغط) مع بقاء الـ Server وخدماته الأخرى تعمل، لكن استعادة حالة النظام لـ DC تحتاج DSRM.</details>
5. Backup حالة النظام الوحيد عمره 200 يوم. هل تستعيده لإرجاع مجموعة محذوفة؟
   <details><summary>الإجابة</summary>لا؛ هو أقدم من عمر الشاهد (180 يوماً) فقد يعيد كائنات انتهت شواهدها لدى الشركاء فيسبب كائنات متبقية. يُعاد إنشاء المجموعة يدوياً بدلاً من ذلك.</details>

#### اللابات وبنك الأسئلة

- [Lab 05-05-01: Backup حالة النظام لـ AD وسلة المحذوفات والاستعادة الموثوقة في DSRM](../../../windows-server/05-security-and-troubleshooting/05-backup-and-disaster-recovery/labs/win-lab-05-05-ad-backup-and-restore/README.md) — المستوى الأساسي.
- [Lab 05-05-02: AD Snapshots واستعادة السمات وBackup الـ GPO ومزامنة كلمة مرور DSRM](../../../windows-server/05-security-and-troubleshooting/05-backup-and-disaster-recovery/labs/win-lab-05-05-02-ad-snapshots-gpo-and-bitlocker-recovery/README.md) — المستوى المتوسط.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/az-802/7.3.b.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html). الوحدات: [05-05 الـ Backup والتعافي](../../../windows-server/05-security-and-troubleshooting/05-backup-and-disaster-recovery/README.md)، و[04-06 Backup وWSUS](../../../windows-server/04-infrastructure-services/06-backup-and-wsus/README.md).
- أقسام مرتبطة: [1.1.a نشر الـ Controllers](01-ad-ds.md#topic-1.1.a)، و[1.2.c الـ Replication](01-ad-ds.md#topic-1.2.c)، و[7.3.a سلة المحذوفات](#topic-7.3.a)، و[7.3.c استعادة SYSVOL](#topic-7.3.c).
- Labs إضافية لهذا الموضوع: [WIN 05-05-06](../../../windows-server/05-security-and-troubleshooting/05-backup-and-disaster-recovery/labs/win-lab-05-05-06-dsrm-authoritative-recovery-incident/README.md) (متقدم).

<a id="topic-7.3.c"></a>
### 7.3.c — استعادة SYSVOL (Recover SYSVOL)

#### الشرح

تحت الهدف 7.3، **SYSVOL** هو المجلد المشترك على كل DC (افتراضياً `C:\Windows\SYSVOL\sysvol\<domain>`، ويُشارك باسمي `SYSVOL` و`NETLOGON`) الذي يحمل **ملفات الـ Group Policy (Group Policy Template)** في مجلد `Policies`، وScripts تسجيل الدخول في `scripts`. كائن الـ GPO نفسه (Group Policy Container) يعيش في AD ويُنسخ بمحرك AD، أما ملفاته فتُنسخ بخدمة **DFS Replication (DFSR)** في مجموعة النسخ **Domain System Volume** والمجلد المنسوخ **SYSVOL Share**. لذلك قد يكون نسخ AD سليماً وSYSVOL معطلاً، فتظهر GPO بإصدارين مختلفين بين الوحدات.

**FRS أم DFSR؟** خدمة FRS القديمة لم تعد مدعومة، والإصدارات الحديثة من Windows Server لا تقبل الترقية في Domain ما زال SYSVOL فيه على FRS. التحقق بـ `dfsrmig /getglobalstate`؛ الحالة المطلوبة **Eliminated** (الحالة 3). كل ما يلي يخص DFSR.

**أعراض مشكلة SYSVOL:**

- مستخدمون في موقع لا تُطبق عليهم GPO جديدة، و`gpresult` يظهر فشل قراءة `gpt.ini`.
- في **GPMC** على عقدة الـ Domain تبويب **Status** (‏*Detect Now*) يعرض Controllers غير متزامنة في محتوى SYSVOL أو في صلاحياته مقارنة بالوحدة المرجعية.
- الحدث **2213** في سجل *DFS Replication*: توقف DFSR بعد إيقاف غير نظيف (Dirty shutdown) لقاعدة بياناته، ونص الحدث نفسه يذكر أمر الاستئناف (استدعاء الأسلوب `ResumeReplication` لصنف WMI ‏`DfsrVolumeConfig` بمعرّف الوحدة التخزينية).
- الحدث **4012**: انقطع الـ DC عن النسخ مدة أطول من `MaxOfflineTimeInDays` (‏60 يوماً افتراضياً)، فأوقف DFSR المجلد حماية من إعادة محتوى قديم.
- غياب مشاركة SYSVOL أو NETLOGON (`net share`)، وهو عرض لوحدة لم تكمل التهيئة الأولى (قيمة `SysvolReady` تحت `HKLM\SYSTEM\CurrentControlSet\Services\Netlogon\Parameters`).

**الأداتان الرئيسيتان للاستعادة: السمتان على كائن الـ Subscription.** لكل DC كائن `CN=SYSVOL Subscription,CN=Domain System Volume,CN=DFSR-LocalSettings,CN=<DC>,OU=Domain Controllers,DC=...`. عليه سمتان:

| السمة | القيمة | المعنى |
|---|---|---|
| `msDFSR-Enabled` | `FALSE` ثم `TRUE` | تعطيل SYSVOL على هذه الوحدة ثم إعادة تفعيله، فتُعيد DFSR تهيئة المجلد |
| `msDFSR-Options` | `1` | تعليم هذه الوحدة كمصدر **موثوق (Primary)** عند إعادة التهيئة |

**الاستعادة غير الموثوقة (Non-authoritative):** لوحدة واحدة SYSVOL فيها تالف أو قديم بينما الشركاء سليمون. على كائن اشتراكها: `msDFSR-Enabled = FALSE` ← فرض نسخ AD ← `dfsrdiag pollad` على الوحدة ← يظهر الحدث **4114** (عُطل المجلد) ← `msDFSR-Enabled = TRUE` ← نسخ AD ← `dfsrdiag pollad` ← يظهر الحدث **4614** (تهيئة وانتظار النسخ الأولي) ثم **4604** (اكتملت التهيئة وأصبح SYSVOL جاهزاً). أثناءها تأخذ الوحدة المحتوى من شريك، وتنقل ما يتعارض إلى مجلدات `PreExisting` أو `ConflictAndDeleted`.

**الاستعادة الموثوقة (Authoritative):** عندما يكون SYSVOL تالفاً أو محذوفاً على كل الوحدات، أو حُذفت ملفات GPO وانتشر الحذف. تُختار وحدة واحدة (غالباً محاكي PDC) ويُصلح محتواها أولاً (من Backup أو من نسخة صالحة)، ثم:

1. أوقف خدمة DFSR على **كل** الـ Controllers.
2. على الوحدة المرجعية: `msDFSR-Enabled = FALSE` و`msDFSR-Options = 1`.
3. على كل الوحدات الأخرى: `msDFSR-Enabled = FALSE`.
4. فرض نسخ AD وانتظر وصول التغيير إلى كل الوحدات.
5. شغّل DFSR على المرجعية؛ يظهر **4114**.
6. على المرجعية: `msDFSR-Enabled = TRUE`، ثم نسخ AD و`dfsrdiag pollad`؛ يظهر **4602** (تهيئة SYSVOL كمصدر موثوق).
7. شغّل DFSR على الوحدات الأخرى (يظهر 4114)، ثم اجعل `msDFSR-Enabled = TRUE` عليها و`dfsrdiag pollad`؛ يظهر **4614** ثم **4604**.

**طرق أخرى مكملة:**

- **`wbadmin start systemstaterecovery ... -authsysvol`** في DSRM: استعادة حالة النظام مع جعل SYSVOL المستعاد موثوقاً. مناسبة عند استعادة DC كاملة وإرادة SYSVOL من الـ Backup.
- **Backup-GPO / Restore-GPO** (الوحدة GroupPolicy): لإرجاع GPO واحدة أو عدة GPOs (الكائن والملفات معاً) دون المساس ببقية SYSVOL. هي الأنسب عندما تكون المشكلة في GPO محددة لا في آلية النسخ.

```mermaid
flowchart TD
    S["مشكلة SYSVOL"] --> Q1{"DFSR متوقف بحدث 2213<br/>أو 4012؟"}
    Q1 -- "2213" --> R1["استئناف بـ ResumeReplication<br/>كما في نص الحدث"]
    Q1 -- "4012" --> NA
    Q1 -- "لا" --> Q2{"كم وحدة متأثرة؟"}
    Q2 -- "وحدة واحدة،<br/>والشركاء سليمون" --> NA["غير موثوقة:<br/>msDFSR-Enabled FALSE ثم TRUE<br/>4114 ثم 4614 و4604"]
    Q2 -- "الكل أو المحتوى<br/>تالف في كل مكان" --> AU["موثوقة:<br/>إصلاح المحتوى على وحدة<br/>msDFSR-Options=1<br/>4602 ثم البقية 4614 و4604"]
    Q2 -- "GPO واحدة فقط" --> G["Restore-GPO من Backup"]
```

#### مثال عملي

بعد إيقاف مفاجئ للتيار، DC02 في الفرع لا يحدّث GPO جديدة. في سجل DFS Replication الحدث 2213. الشركاء DC01 وDC03 سليمون.

```powershell
# الحالة على DC02
Get-WinEvent -LogName 'DFS Replication' -MaxEvents 20 | Where-Object Id -in 2213,4012,4114,4614,4604 |
    Format-Table TimeCreated, Id, Message -Wrap
dfsrdiag replicationstate /member:DC02
dfsrdiag backlog /rgname:"Domain System Volume" /rfname:"SYSVOL Share" /smem:DC01 /rmem:DC02
```

نستأنف بالأمر الذي يذكره نص الحدث 2213 (يحتوي معرّف الوحدة التخزينية `volumeGuid`)، ثم نراقب. إذا كان المحتوى على DC02 قد صار غير موثوق بعد الإيقاف، نجري استعادة غير موثوقة:

```powershell
Import-Module ActiveDirectory
$sub = 'CN=SYSVOL Subscription,CN=Domain System Volume,CN=DFSR-LocalSettings,CN=DC02,OU=Domain Controllers,DC=corp,DC=example,DC=com'

Set-ADObject $sub -Replace @{'msDFSR-Enabled' = $false} -Server DC01
repadmin /syncall DC01 /AdeP
Invoke-Command -ComputerName DC02 { dfsrdiag pollad }
# انتظر الحدث 4114 على DC02

Set-ADObject $sub -Replace @{'msDFSR-Enabled' = $true} -Server DC01
repadmin /syncall DC01 /AdeP
Invoke-Command -ComputerName DC02 { dfsrdiag pollad }
# انتظر 4614 ثم 4604 على DC02

Get-ADObject $sub -Properties 'msDFSR-Enabled','msDFSR-Options' -Server DC01
Invoke-Command -ComputerName DC02 { net share | Select-String 'SYSVOL|NETLOGON' }
```

```text
DistinguishedName : CN=SYSVOL Subscription,CN=Domain System Volume,CN=DFSR-LocalSettings,CN=DC02,...
msDFSR-Enabled    : True
...
NETLOGON     C:\Windows\SYSVOL\sysvol\corp.example.com\SCRIPTS   Logon server share
SYSVOL       C:\Windows\SYSVOL\sysvol                            Logon server share
```

مخرجات تمثيلية. الأداة `dfsrdiag` جزء من **DFS Management Tools** (‏`Install-WindowsFeature RSAT-DFS-Mgmt-Con`)؛ إن لم تكن مثبتة على الـ DC فثبّتها، أو استخدم `Update-DfsrConfigurationFromAD` من وحدة DFSR في PowerShell، وهو مكافئ لـ `pollad`. ثم في GPMC ← عقدة `corp.example.com` ← **Status** ← **Detect Now** للتأكد من أن DC02 متطابق مع المرجع. ولو كانت المشكلة أن مسؤولاً حذف مجلد GPO من SYSVOL على كل الوحدات، لكان الأنسب `Restore-GPO -Name 'Branch Security' -Path '\\fs01.corp.example.com\GPOBackups'` من Backup GPO، لا استعادة كل SYSVOL.

#### الأخطاء الشائعة

- نسخ ملفات يدوياً بين مجلدات SYSVOL على الوحدات، فيتعامل DFSR معها كتعارضات أو يعيد ما حُذف.
- الاستعادة الموثوقة لأجل وحدة واحدة معطلة، فيُفرض محتواها على الجميع بلا داعٍ.
- تعليم أكثر من وحدة بـ `msDFSR-Options = 1`.
- نسيان فرض نسخ AD بعد تغيير السمات، فلا ترى DFSR التغيير.
- تجاهل الحدث 4012 ثم رفع `MaxOfflineTimeInDays` لإجبار وحدة قديمة على العودة.
- فحص نسخ AD فقط واعتباره دليلاً على سلامة SYSVOL.
- البقاء على FRS حتى لحظة الترقية إلى إصدار حديث.

#### استكشاف الأعطال

1. `dfsrmig /getglobalstate`: هل الـ Domain على DFSR (Eliminated)؟
2. على كل DC: `net share` لوجود SYSVOL وNETLOGON، و`dcdiag /test:sysvolcheck /test:netlogons /test:dfsrevent`.
3. سجل *DFS Replication*: 2213 إيقاف غير نظيف، و4012 تجاوز مدة الانقطاع، و4114 تعطيل المجلد، و4602/4614/4604 مراحل التهيئة.
4. Backlog والحالة: `dfsrdiag backlog` و`dfsrdiag replicationstate`، أو `Get-DfsrBacklog` من وحدة DFSR.
5. GPMC ← Status ← Detect Now لمقارنة محتوى SYSVOL والصلاحيات بين الوحدات.
6. قرر: استئناف، أو غير موثوقة لوحدة، أو موثوقة للكل، أو `Restore-GPO` لـ GPO محددة.

#### نقاط مهمة للامتحان

- SYSVOL يُنسخ بـ DFSR في مجموعة Domain System Volume والمجلد SYSVOL Share.
- غير الموثوقة: `msDFSR-Enabled = FALSE` ثم `TRUE` على الوحدة المتأثرة؛ الأحداث 4114 ثم 4614 و4604.
- الموثوقة: `msDFSR-Options = 1` على وحدة واحدة مع تعطيل الكل؛ الحدث 4602 على المرجعية.
- `dfsrdiag pollad` لإجبار DFSR على قراءة الإعداد من AD بعد النسخ.
- `wbadmin start systemstaterecovery -authsysvol` يستعيد SYSVOL موثوقاً ضمن حالة النظام.
- لـ GPO واحدة: `Backup-GPO` و`Restore-GPO`.

#### أسئلة مراجعة

1. مسؤول حذف بالخطأ مجلد `Policies` على DC01، وانتشر الحذف إلى كل الوحدات. لا يوجد Backup GPO لكن يوجد Backup حالة نظام لـ DC01. ما الإجراء؟
   <details><summary>الإجابة</summary>استعادة موثوقة: استعادة محتوى SYSVOL على DC01 (مثلاً `wbadmin ... -authsysvol` في DSRM أو استعادة الملفات ثم تطبيق إجراء `msDFSR-Options = 1`) ثم تفعيل البقية ليتزامنوا منه.</details>
2. DC03 وحده يحمل نسخة قديمة من GPO، والبقية سليمة. ما الحل الأبسط؟
   <details><summary>الإجابة</summary>استعادة غير موثوقة لـ DC03: `msDFSR-Enabled = FALSE`، نسخ AD، `dfsrdiag pollad`، ثم `TRUE`، فيعيد مزامنة SYSVOL من شركائه.</details>
3. ظهر الحدث 4614 على وحدة ولم يظهر 4604 بعد ساعات. ما الذي تتحقق منه؟
   <details><summary>الإجابة</summary>الوحدة تنتظر النسخ الأولي من شريك؛ تحقق من الاتصال بالشركاء، ومن أن DFSR يعمل عليهم وأنهم سليمون (لا 2213 أو 4012)، ومن الـ Backlog بـ `dfsrdiag`.</details>
4. ما معنى الحدث 2213 وما الحل؟
   <details><summary>الإجابة</summary>توقف DFSR بعد إيقاف غير نظيف لقاعدته، والاسترداد التلقائي معطل. الحل تنفيذ أمر الاستئناف المذكور في نص الحدث، ثم مراقبة استكمال النسخ.</details>
5. لماذا لا يكفي `repadmin /replsummary` السليم لتأكيد سلامة الـ Group Policy؟
   <details><summary>الإجابة</summary>لأنه يقيس نسخ AD (الكائنات) فقط، بينما ملفات GPO تُنسخ بـ DFSR؛ يجب فحص DFSR وتبويب Status في GPMC.</details>

#### اللابات وبنك الأسئلة

- [Lab 02-03-03: استكشاف أعطال الـ Group Policy: عدم تطابق إصدار SYSVOL وتصفية WMI والـ Loopback](../../../windows-server/02-active-directory/03-group-policy/labs/win-lab-02-03-03-gpo-troubleshooting/README.md) — المستوى المتقدم.
- [Lab 05-05-03: تمرين فقد DC والاستيلاء على FSMO وتنظيف البيانات الوصفية واستعادة SYSVOL والقناة الآمنة](../../../windows-server/05-security-and-troubleshooting/05-backup-and-disaster-recovery/labs/win-lab-05-05-03-dc-loss-fsmo-and-sysvol-recovery/README.md) — المستوى المتقدم.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/az-802/7.3.c.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html). الوحدتان: [02-04 FSMO والمواقع والنسخ](../../../windows-server/02-active-directory/04-fsmo-and-replication/README.md)، و[05-05 الـ Backup والتعافي](../../../windows-server/05-security-and-troubleshooting/05-backup-and-disaster-recovery/README.md).
- أقسام مرتبطة: [1.2.c الـ Replication](01-ad-ds.md#topic-1.2.c)، و[1.4.a الـ Group Policy](01-ad-ds.md#topic-1.4.a)، و[5.2.c DFS](05-storage-and-files.md#topic-5.2.c)، و[7.3.b DSRM](#topic-7.3.b)، و[7.3.d أعطال النسخ](#topic-7.3.d).
- Labs إضافية لهذا الموضوع: [WIN 05-05-04](../../../windows-server/05-security-and-troubleshooting/05-backup-and-disaster-recovery/labs/win-lab-05-05-04-sysvol-and-secure-channel-recovery/README.md) (أساسي)، [WIN 05-05-05](../../../windows-server/05-security-and-troubleshooting/05-backup-and-disaster-recovery/labs/win-lab-05-05-05-recycle-bin-and-gpo-restore-tickets/README.md) (متوسط).

<a id="topic-7.3.d"></a>
### 7.3.d — استكشاف أعطال النسخ المتماثل في AD (Troubleshoot AD replication)

#### الشرح

تحت الهدف 7.3، فشل **الـ Replication** بين الـ Controllers يظهر بأعراض لا تبدو مرتبطة به: مستخدم غيّر كلمة مروره فلا يستطيع الدخول في فرع آخر، أو حساب جديد لا يظهر، أو GPO لا تُطبق، أو قفل حساب لا يزول. القسم 1.2.c شرح آلية النسخ (USN، والمتجهات، وKCC، وعمر الشاهد)؛ هنا نبني **منهجية التشخيص**: من الصورة العامة إلى الشريك الفاشل إلى رمز الخطأ إلى السبب.

**الطبقة الأولى: هل يوجد فشل وأين؟**

- `repadmin /replsummary` ملخص لكل الوحدات: أكبر فرق زمني منذ آخر نسخ ناجح (largest delta)، وعدد الإخفاقات، ورمز الخطأ.
- `repadmin /showrepl <DC>` لكل قسم ولكل شريك وارد: آخر محاولة، وآخر نجاح، والنتيجة. و`repadmin /showrepl * /csv > repl.csv` لتصدير الـ Forest كلها.
- في PowerShell: `Get-ADReplicationFailure -Target <name> -Scope Server|Site|Domain|Forest` (الافتراضي `Server`) و`Get-ADReplicationPartnerMetadata -Target <DC> -Partition *`.
- `dcdiag /test:replications` ضمن فحص الوحدة.

**الطبقة الثانية: رمز الخطأ يدلك على الطبقة الشبكية أو الأمنية أو المنطقية:**

| الرمز | المعنى المختصر | السبب الأرجح |
|---|---|---|
| 8524 | فشل البحث في DNS عن الشريك | سجل CNAME للوحدة `<DSA GUID>._msdcs.<forest>` أو سجل A مفقود، أو DNS Client يشير إلى Server خاطئ |
| 1722 | RPC Server غير متاح | Port 135 أو الـ Ports الديناميكية 49152–65535 محجوبة، أو الشريك متوقف |
| 1256 | النظام البعيد غير متاح | انقطاع شبكي أو Firewall |
| 5 | رفض الوصول | قناة آمنة أو كلمة مرور حساب الوحدة، أو فرق الوقت، أو صلاحيات |
| 8453 | رفض وصول النسخ | صلاحيات *Replicating Directory Changes* أو مشكلة RODC/التفويض |
| -2146893022 | اسم الكيان المستهدف غير صحيح (SEC_E_WRONG_PRINCIPAL، ‏0x80090322) | الشريك المستهدف لا يستطيع فك تذكرة الخدمة: كلمة مرور حسابه غير متطابقة مع نسخة الـ KDC، أو اسمه يُحل في DNS إلى Host آخر، أو SPN مكرر |
| 8606 / 8614 | سمات ناقصة لإنشاء كائن / تجاوز عمر الشاهد | كائنات متبقية أو وحدة انقطعت أكثر من 180 يوماً |
| 8456 / 8457 | المصدر أو الهدف يرفض النسخ | النسخ معطل عمداً بـ `repadmin /options` أو بسبب حماية مثل تراجع USN |

**الطبقة الثالثة: الأحداث في سجل Directory Service:** ‏**1311** (لا يستطيع KCC بناء Topology تربط المواقع)، و**1925** (فشل إنشاء ارتباط النسخ لقسم)، و**2087/2088** (فشل حل اسم الشريك في DNS؛ 2088 يعني أن النسخ نجح باسم NetBIOS بديلاً)، و**1988** (كائن متبقٍ مع الاتساق الصارم)، و**1388** (كائن متبقٍ أُعيد إنشاؤه لأن الاتساق الصارم معطل)، و**2042** (تجاوز عمر الشاهد منذ آخر نسخ)، و**2095** (تراجع USN).

**الـ Ports اللازمة بين الوحدات:** DNS ‏53، وKerberos ‏88 (و464 لتغيير كلمات المرور)، وRPC Endpoint Mapper ‏135 والمدى الديناميكي 49152–65535، وLDAP ‏389 (‏636 لـ LDAPS)، وSMB ‏445، وGlobal Catalog ‏3268 (‏3269 مع TLS)، والوقت UDP 123. وفرق الوقت أكثر من 5 دقائق يكسر Kerberos بين الوحدات (7.2.d).

**أدوات الفرض والتفصيل:**

- `repadmin /syncall <DC> /AdeP` دفع تغييرات وحدة إلى كل شركائها، و`repadmin /replicate <dest> <source> <NC>` قسم محدد بين وحدتين، و`Sync-ADObject` لكائن واحد.
- `repadmin /queue` الطلبات المعلقة، و`repadmin /showobjmeta` تاريخ سمات كائن، و`repadmin /showutdvec` متجه الحداثة.
- `repadmin /options <DC>` لكشف `DISABLE_INBOUND_REPL`/`DISABLE_OUTBOUND_REPL`، و`repadmin /regkey <DC> +strict` لتفعيل الاتساق الصارم.
- `repadmin /kcc <DC>` لإجبار KCC على إعادة الحساب، و`repadmin /bridgeheads`.

```mermaid
flowchart TD
    A["repadmin /replsummary"] --> B{"فشل؟"}
    B -- "لا" --> OK["فحص SYSVOL/DFSR<br/>(7.3.c)"]
    B -- "نعم" --> C["repadmin /showrepl DC<br/>رمز الخطأ والشريك"]
    C --> D{"الرمز"}
    D -- "8524 / 2087" --> DNS["DNS: CNAME _msdcs<br/>وإعداد DNS Client"]
    D -- "1722 / 1256" --> NET["الشبكة والمنافذ<br/>135 + الديناميكية"]
    D -- "5 / -2146893022" --> SEC["الوقت + كلمة مرور حساب الشريك<br/>(7.3.f و7.3.g)"]
    D -- "8606 / 8614 / 2042" --> LO["كائنات متبقية<br/>أو إعادة بناء الوحدة"]
    D -- "8456 / 8457 / 2095" --> OPT["repadmin /options<br/>أو تراجع USN"]
```

#### مثال عملي

بعد نقل DNS Server في فرع، توقف DC03 عن النسخ من DC01.

```text
PS C:\> repadmin /showrepl DC03
BR1\DC03
DSA Options: IS_GC
...
==== INBOUND NEIGHBORS ======================================
DC=corp,DC=example,DC=com
    HQ\DC01 via RPC
        DSA object GUID: 3f2a9c1e-....
        Last attempt @ 2026-12-22 09:05:11 failed, result 8524 (0x214c):
            The DSA operation is unable to proceed because of a DNS lookup failure.
        27 consecutive failure(s).
        Last success @ 2026-12-21 18:40:02.
```

مخرجات تمثيلية ومختصرة. نتحقق من DNS على DC03:

```powershell
Get-DnsClientServerAddress -InterfaceAlias Ethernet -AddressFamily IPv4
Resolve-DnsName '3f2a9c1e-....._msdcs.corp.example.com' -Type CNAME   # GUID الكامل من المخرجات
dcdiag /test:dns /s:DC03 /v
```

يظهر أن DC03 يشير إلى DNS Server قديم لا يحمل المنطقة `_msdcs.corp.example.com`. نصحح:

```powershell
Set-DnsClientServerAddress -InterfaceAlias Ethernet -ServerAddresses 10.20.0.10, 10.10.0.10
Clear-DnsClientCache
Restart-Service Netlogon        # يعيد تسجيل سجلات الـ DC
repadmin /replicate DC03 DC01 "DC=corp,DC=example,DC=com"
repadmin /syncall DC03 /AdeP
Get-ADReplicationFailure -Target DC03 | Format-Table Partner, FailureCount, LastError
repadmin /replsummary
```

لو كان الخطأ 1722 بدلاً من 8524، لاختبرنا الـ Ports: `Test-NetConnection DC01 -Port 135` ثم `portqry` أو قواعد الـ Firewall للمدى الديناميكي. ولو كان -2146893022 على DC بعد استعادة غير مدعومة، لعالجنا كلمة مرور حساب الـ DC (`netdom resetpwd`، الموضوع 7.3.g).

#### الأخطاء الشائعة

- البدء بإعادة تشغيل الوحدات أو KCC قبل قراءة رمز الخطأ.
- جعل الـ Controllers تشير إلى DNS عام أو Server لا يحمل منطقة `_msdcs`.
- فتح Port 135 فقط ونسيان المدى الديناميكي.
- تعطيل الاتساق الصارم لإسكات 1988 بدلاً من إزالة الكائنات المتبقية.
- محاولة إعادة وحدة انقطعت أكثر من عمر الشاهد بدل إنزالها وإعادة بنائها.
- ترك `DISABLE_INBOUND_REPL` بعد صيانة سابقة.
- نسيان أن فشل النسخ قد يكون في اتجاه واحد فقط؛ افحص الوحدتين.

#### استكشاف الأعطال

1. `repadmin /replsummary` لتحديد الوحدات والأخطاء.
2. `repadmin /showrepl <DC>` لكل وحدة فاشلة: الشريك والقسم والرمز وعدد الإخفاقات المتتالية.
3. حسب الرمز: DNS (`dcdiag /test:dns`، `Resolve-DnsName` للـ CNAME)، أو الشبكة (`Test-NetConnection`)، أو الأمن (الوقت والقناة الآمنة)، أو المنطق (الكائنات المتبقية والخيارات).
4. سجل Directory Service: 1311، 1925، 2087/2088، 1988، 2042، 2095.
5. أصلح ثم فرض النسخ (`repadmin /replicate` أو `/syncall /AdeP`) وراقب حتى يصبح عدد الإخفاقات صفراً.
6. للمراقبة المستمرة: تنبيه على الأحداث في Azure Monitor أو مهمة مجدولة تشغّل `repadmin /replsummary` (القسم 7.1).

#### نقاط مهمة للامتحان

- `repadmin /replsummary` و`/showrepl` و`/syncall /AdeP` و`/replicate` و`/showobjmeta` و`/options`.
- `Get-ADReplicationFailure` و`Get-ADReplicationPartnerMetadata` و`Sync-ADObject`.
- 8524 = DNS، و1722 = RPC/الـ Ports، و5 = رفض وصول، و8614 = تجاوز عمر الشاهد.
- الأحداث: 2095 تراجع USN، و1988 كائن متبقٍ، و2042 تجاوز عمر الشاهد، و1311 مشكلة KCC.
- وحدة انقطعت أكثر من 180 يوماً تُنزل وتُعاد ترقيتها.
- `dcdiag /test:replications` و`/test:dns`.

#### أسئلة مراجعة

1. `repadmin /showrepl` على DC04 يعرض 1722 مع كل الشركاء، وping ناجح. ما الخطوة التالية؟
   <details><summary>الإجابة</summary>اختبار RPC: Port 135 والمدى الديناميكي 49152–65535 بين الوحدتين، والتأكد من عمل خدمات الشريك؛ ping لا يثبت مرور RPC.</details>
2. وحدة تسجل 2088. هل النسخ متوقف؟
   <details><summary>الإجابة</summary>لا، النسخ نجح باسم بديل (NetBIOS) لكن حل DNS للشريك فشل؛ يجب إصلاح سجلات DNS قبل أن يتحول إلى فشل كامل.</details>
3. بعد صيانة، DC02 لا يستقبل أي تغييرات ولا يظهر خطأ شبكي، والنتيجة 8457. ماذا تفحص؟
   <details><summary>الإجابة</summary>`repadmin /options DC02`؛ على الأرجح بقي `DISABLE_INBOUND_REPL` مفعلاً، ويُزال بـ `repadmin /options DC02 -DISABLE_INBOUND_REPL`.</details>
4. وحدة في موقع مغلق عادت للعمل بعد 7 أشهر وتسجل 2042. ما الإجراء الصحيح؟
   <details><summary>الإجابة</summary>تجاوزت عمر الشاهد؛ لا تُجبر على النسخ. تُنزل قسرياً، وتُنظف بياناتها الوصفية من الـ Domain، ثم تُعاد ترقيتها.</details>
5. خطأ -2146893022 بين وحدتين بعد استعادة Snapshot لـ VM إحداهما. إلى ماذا يشير؟
   <details><summary>الإجابة</summary>إلى أن الوحدة المستهدفة لا تستطيع فك تذكرة الخدمة لأن كلمة مرور حسابها لم تعد متطابقة مع ما لدى الـ KDC (أو SPN مكرر، أو حل DNS إلى Host خاطئ)؛ يُعاد تعيين كلمة مرور حسابها بـ `netdom resetpwd` بعد إيقاف KDC عليها.</details>

#### اللابات وبنك الأسئلة

- [Lab 02-04-01: المواقع والـ Subnets ونقل FSMO وصحة النسخ](../../../windows-server/02-active-directory/04-fsmo-and-replication/labs/win-lab-02-04-sites-fsmo-replication/README.md) — المستوى الأساسي.
- [Lab 02-04-03: التعافي من فشل النسخ: فقد CNAME والنسخ الوارد المعطل والكائنات المتبقية وتراجع USN](../../../windows-server/02-active-directory/04-fsmo-and-replication/labs/win-lab-02-04-03-replication-failure-recovery/README.md) — المستوى المتقدم.
- [Lab 05-05-03: تمرين فقد DC والاستيلاء على FSMO وSYSVOL والقناة الآمنة](../../../windows-server/05-security-and-troubleshooting/05-backup-and-disaster-recovery/labs/win-lab-05-05-03-dc-loss-fsmo-and-sysvol-recovery/README.md) — المستوى المتقدم.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/az-802/7.3.d.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html). الوحدة: [02-04 FSMO والمواقع والنسخ](../../../windows-server/02-active-directory/04-fsmo-and-replication/README.md).
- أقسام مرتبطة: [1.2.c الـ Replication](01-ad-ds.md#topic-1.2.c)، و[4.1.a تكامل DNS مع AD DS](04-networking.md#topic-4.1.a)، و[7.2.b أعطال حل الأسماء](#topic-7.2.b)، و[7.3.e أعطال AD المحلي](#topic-7.3.e).
- Labs إضافية لهذا الموضوع: [WIN 02-04-04](../../../windows-server/02-active-directory/04-fsmo-and-replication/labs/win-lab-02-04-04-dc-connectivity-time-and-replication-triage/README.md) (متوسط).

<a id="topic-7.3.e"></a>
### 7.3.e — استكشاف أعطال AD المحلي (Troubleshoot on-premises AD)

#### الشرح

تحت الهدف 7.3، هذا الموضوع هو المظلة العامة: **صحة الـ Controllers نفسها وقدرة الـ Clients على العثور عليها واستخدامها**. الأقسام الأخرى من الهدف تعالج أعطالاً محددة (الحذف، والقاعدة، وSYSVOL، والنسخ، وKerberos، والقناة الآمنة)؛ هنا نبني الفحص الشامل الذي يسبقها، ونعالج ما لا يندرج تحتها: تحديد موقع الـ DC، وسجلات SRV، وأدوار FSMO، وإزالة وحدة ميتة، وخدمات الـ DC وقاعدة بياناته.

**1) أداة الفحص الشامل `dcdiag`:** تجري مجموعة اختبارات على وحدة أو أكثر. أهم الخيارات: `/s:<DC>` الوحدة الهدف، و`/v` تفصيلي، و`/c` كل الاختبارات تقريباً (Comprehensive)، و`/e` كل وحدات الـ Forest، و`/q` الأخطاء فقط، و`/test:<name>` اختبار محدد، و`/f:<file>` حفظ في ملف. اختبارات يجب أن تعرفها:

| الاختبار | ما يفحصه |
|---|---|
| `Connectivity` | تسجيل DNS للوحدة والوصول إليها عبر LDAP وRPC (يعمل دائماً أولاً) |
| `Advertising` | هل تعلن الوحدة نفسها DC وGC ومصدر وقت عبر DC Locator |
| `Services` | الخدمات الأساسية للـ DC، مثل NTDS وNetlogon وKDC وW32Time وIsmServ وDFSR (خدمة DNS Server يغطيها اختبار `DNS`) |
| `FsmoCheck` و`KnowsOfRoleHolders` | الوصول إلى أصحاب أدوار FSMO ومعرفة الوحدة بهم |
| `RidManager` | صحة سيد RID ومخزون RID على الوحدة |
| `MachineAccount` | حساب الوحدة وSPNs الخاصة بها |
| `NetLogons` و`SysVolCheck` | مشاركتا NETLOGON وSYSVOL والصلاحيات |
| `Replications` | النسخ مع الشركاء (7.3.d) |
| `DNS` (يُطلب صراحة) | التفويض والـ Forwarders والتسجيل الديناميكي وسجلات الـ DC |

**2) DC Locator وسجلات SRV:** الـ Client يجد الـ DC بالاستعلام في DNS عن سجلات مثل `_ldap._tcp.dc._msdcs.<domain>` و`_ldap._tcp.<site>._sites.dc._msdcs.<domain>` و`_kerberos._tcp.<domain>`، ثم يرسل ping بـ LDAP عبر UDP ليعرف موقعه. خدمة **Netlogon** على كل DC تسجل هذه السجلات، وتكتب نسخة منها في الملف `%SystemRoot%\System32\config\netlogon.dns`. الأدوات:

- `nltest /dsgetdc:corp.example.com` (مع `/force` لتجاوز الـ Cache، و`/gc` أو `/pdc` لنوع محدد) لمعرفة الـ DC الذي يجده الجهاز وموقعه.
- `nltest /dclist:corp.example.com` قائمة الوحدات، و`nltest /dsgetsite` موقع الجهاز.
- `nltest /dsregdns` أو `Restart-Service Netlogon` على الـ DC لإعادة تسجيل السجلات.
- أحداث Netlogon في System: **5774** و**5781** فشل تسجيل سجلات DNS، و**5719** على العضو تعذر إنشاء Session آمنة مع أي DC.

**3) أدوار FSMO:** `netdom query fsmo` أو `Get-ADDomain | Select PDCEmulator, RIDMaster, InfrastructureMaster` و`Get-ADForest | Select SchemaMaster, DomainNamingMaster`. إذا كان صاحب الدور متاحاً يُنقل (Transfer) بـ `Move-ADDirectoryServerOperationMasterRole`، وإذا مات نهائياً يُستولى عليه (Seize) بالأمر نفسه مع `-Force`. الوحدة التي استُولي على دورها **لا تعود إلى الشبكة أبداً** (القسم 1.1.e).

**4) إزالة DC ميت (Metadata cleanup):** إذا لم يمكن إنزال وحدة بشكل طبيعي، تُحذف بياناتها الوصفية حتى لا يحاول الآخرون النسخ معها:

- في **ADUC** احذف حساب الحاسوب للوحدة من OU ‏`Domain Controllers`؛ يعرض المعالج خياراً لتأكيد أن الوحدة متوقفة ويحذف بياناتها الوصفية، أو في **Active Directory Sites and Services** احذف كائن **NTDS Settings** تحت الـ Server في موقعه (مع التأكيد نفسه)، ثم احذف كائن الـ Server الفارغ.
- أو بـ `ntdsutil "metadata cleanup" "remove selected server <DN of server object>"`.
- ثم نظف DNS يدوياً: سجلات A وSRV وNS للوحدة، وسجل CNAME الخاص بها في `_msdcs`.
- وإذا كانت الوحدة نفسها ما زالت تعمل لكن لا يمكنها الوصول إلى الآخرين: `Uninstall-ADDSDomainController -ForceRemoval` عليها ثم تنظيف بياناتها في الـ Domain.

**5) الخدمات والقاعدة والموارد:** `Get-Service NTDS, Netlogon, KDC, DNS, DFSR, W32Time, IsmServ`، ومساحة القرص الذي يحمل `NTDS.dit` وسجلاته (نفاد المساحة يوقف كتابة AD)، وأداء الوحدة بالكائن `NTDS` في Performance Monitor (مثل `LDAP Searches/sec`) ومجموعة جامعي البيانات الجاهزة **Active Directory Diagnostics** تحت *Data Collector Sets* ← *System* (القسم 7.1.b).

**6) زيادة تفصيل سجل Directory Service:** تحت `HKLM\SYSTEM\CurrentControlSet\Services\NTDS\Diagnostics` قيمة لكل مكون (مثل *Knowledge Consistency Checker* و*Replication Events* و*Field Engineering*) بمستوى من 0 إلى 5. ارفع المستوى مؤقتاً للتشخيص ثم أعده إلى 0، لأن المستويات العليا تملأ السجل.

**7) البيئة الهجينة:** في بيئة متصلة بـ Microsoft Entra ID يمكن أن يراقب Agent **Microsoft Entra Connect Health for AD DS** الـ Controllers (النسخ والأداء والتنبيهات) ويرسل البيانات إلى خدمة Connect Health التي تعرضها في Microsoft Entra admin center (أو Azure portal). تتطلب Connect Health License من نوع Microsoft Entra ID P1 أو P2.

```mermaid
flowchart TD
    U["شكوى: الدخول بطيء أو يفشل"] --> L["nltest /dsgetdc:domain /force<br/>هل يجد DC؟ وفي أي موقع؟"]
    L -- "لا" --> D["DNS: سجلات SRV<br/>nltest /dsregdns، أحداث 5774/5781"]
    L -- "نعم لكن في موقع بعيد" --> S["المواقع والـ Subnets<br/>(1.2.b)"]
    L -- "نعم" --> H["dcdiag /s:DC /q<br/>ثم /test:dns"]
    H --> F{"أي اختبار يفشل؟"}
    F -- "Replications" --> R["7.3.d"]
    F -- "SysVolCheck / NetLogons" --> V["7.3.c"]
    F -- "FsmoCheck / RidManager" --> M["netdom query fsmo<br/>نقل أو استيلاء"]
    F -- "Services" --> SV["الخدمات والقرص والأحداث"]
```

#### مثال عملي

بعد عطل عتادي دائم في DC02 (كان يحمل دوري RID Master وInfrastructure Master)، يشتكي المسؤولون من فشل إنشاء حسابات جديدة على بعض الوحدات.

```powershell
dcdiag /e /q
netdom query fsmo
```

```text
Schema master               DC01.corp.example.com
Domain naming master        DC01.corp.example.com
PDC                         DC01.corp.example.com
RID pool manager            DC02.corp.example.com
Infrastructure master       DC02.corp.example.com
The command completed successfully.
```

مخرجات تمثيلية. ‏DC02 لن يعود، فنستولي على دوريه ثم ننظف بياناته:

```powershell
Move-ADDirectoryServerOperationMasterRole -Identity DC03 -OperationMasterRole RIDMaster, InfrastructureMaster -Force

# تنظيف البيانات الوصفية لـ DC02 (DN كائن الخادم في موقعه)
ntdsutil "metadata cleanup" "remove selected server CN=DC02,CN=Servers,CN=HQ,CN=Sites,CN=Configuration,DC=corp,DC=example,DC=com" q q

# تنظيف DNS
Get-DnsServerResourceRecord -ZoneName 'corp.example.com' -RRType A | Where-Object HostName -eq 'DC02'
Get-DnsServerResourceRecord -ZoneName '_msdcs.corp.example.com' -RRType CName |
    Where-Object { $_.RecordData.HostNameAlias -like 'DC02.*' }
# احذف ما يظهر بـ Remove-DnsServerResourceRecord بعد مراجعته، وكذلك سجلات SRV وNS التي تشير إلى DC02

# التحقق
netdom query fsmo
dcdiag /s:DC03 /test:RidManager /test:KnowsOfRoleHolders /v
nltest /dclist:corp.example.com
repadmin /replsummary
```

يطلب ntdsutil تأكيد الحذف. والطريقة الرسومية المكافئة حذف حساب الـ DC من ADUC أو كائنه من *Sites and Services* مع تأكيد أن الوحدة متوقفة نهائياً؛ وإن بقي كائن الـ Server فارغاً في موقعه بعد التنظيف فاحذفه من *Sites and Services*. وإذا كان DC02 أيضاً GC أو DNS Server فتأكد من وجود بديل في الموقع، وعدّل إعدادات DNS Client على الـ Clients التي كانت تشير إليه.

#### الأخطاء الشائعة

- تشغيل `dcdiag` دون `/test:dns` ثم الحكم بأن DNS سليم؛ اختبار DNS لا يجري ضمن الافتراضي.
- الاستيلاء على دور ثم إعادة الوحدة القديمة إلى الشبكة.
- حذف حساب الـ DC دون تنظيف سجلات DNS، فيستمر الـ Clients في محاولة الوصول إليه.
- Controllers تشير في DNS Client إلى نفسها فقط أو إلى DNS خارجي.
- ترك مستويات تفصيل NTDS Diagnostics مرتفعة بعد انتهاء التشخيص.
- شبكة فرع جديدة دون Subnet معرف في AD Sites، فيسجل الـ Clients الدخول عبر الـ WAN على وحدة بعيدة.
- نفاد مساحة قرص قاعدة البيانات دون تنبيه.

#### استكشاف الأعطال

1. من الـ Client: `nltest /dsgetdc:<domain> /force` و`nltest /dsgetsite`.
2. من الـ DC: `dcdiag /s:<DC> /q` ثم `dcdiag /test:dns /v`.
3. FSMO: `netdom query fsmo` و`dcdiag /test:FsmoCheck`.
4. السجلات: Directory Service، وDNS Server، وDFS Replication، وSystem (Netlogon 5719/5774/5781).
5. الخدمات والموارد: `Get-Service`، ومساحة القرص، وعدادات `NTDS`، ومجموعة *Active Directory Diagnostics*.
6. انتقل إلى القسم المختص حسب الفشل: النسخ 7.3.d، وSYSVOL ‏7.3.c، وKerberos ‏7.3.f، والقناة الآمنة 7.3.g.

#### نقاط مهمة للامتحان

- `dcdiag` بخيارات `/s` و`/v` و`/c` و`/e` و`/q` و`/test:`؛ اختبار DNS يُطلب صراحة.
- الـ Clients يجدون الوحدات بسجلات SRV في `_msdcs`؛ Netlogon يسجلها و`nltest /dsregdns` يعيد التسجيل.
- `nltest /dsgetdc` و`/dclist` و`/dsgetsite`.
- FSMO: `netdom query fsmo`؛ النقل والاستيلاء بـ `Move-ADDirectoryServerOperationMasterRole` (و`-Force` للاستيلاء).
- DC ميت: تنظيف البيانات الوصفية (ADUC أو Sites and Services أو `ntdsutil metadata cleanup`) ثم تنظيف DNS.
- مجموعة جامعي البيانات Active Directory Diagnostics لتحليل أداء الـ DC.

#### أسئلة مراجعة

1. مستخدمو فرع جديد يسجلون الدخول ببطء، و`nltest /dsgetsite` على أجهزتهم يعطي اسم موقع المقر. ما السبب؟
   <details><summary>الإجابة</summary>الـ Subnet الخاص بالفرع غير معرف أو غير مرتبط بموقع الفرع في AD Sites and Services، فيُعامل الـ Clients كأنهم في المقر ويستخدمون وحداته عبر الـ WAN.</details>
2. أعدت بناء DNS Server وخسرت سجلات SRV. كيف تعيدها دون إعادة تشغيل الوحدات؟
   <details><summary>الإجابة</summary>على كل DC: `nltest /dsregdns` (أو إعادة تشغيل خدمة Netlogon)، فيعيد تسجيل السجلات من محتوى `netlogon.dns`.</details>
3. DC يحمل دور PDC مات بلا رجعة. ما الإجراء؟
   <details><summary>الإجابة</summary>الاستيلاء على الدور لوحدة أخرى بـ `Move-ADDirectoryServerOperationMasterRole -Force`، وتنظيف البيانات الوصفية وDNS، ونقل إعداد مصدر الوقت الخارجي إلى الـ PDC الجديد، وعدم إعادة الوحدة القديمة أبداً.</details>
4. `dcdiag` يمر بنجاح لكن الـ Clients يفشلون في العثور على الـ DC. ما الذي لم يُفحص؟
   <details><summary>الإجابة</summary>اختبار DNS لا يجري افتراضياً؛ يجب `dcdiag /test:dns`، وفحص سجلات SRV من جهة الـ Client بـ `nltest /dsgetdc` و`Resolve-DnsName -Type SRV`.</details>
5. تريد قياس استهلاك LDAP على DC في وقت الذروة. ما الأداة الجاهزة؟
   <details><summary>الإجابة</summary>مجموعة جامعي البيانات **Active Directory Diagnostics** في Performance Monitor، أو عدادات الكائن `NTDS` في مجموعة مخصصة.</details>

#### اللابات وبنك الأسئلة

- [Lab 02-01-01: أول Forest وDomain Controller إضافي بـ PowerShell](../../../windows-server/02-active-directory/01-adds-deployment/labs/win-lab-02-01-first-domain-controller/README.md) — المستوى الأساسي.
- [Lab 02-01-03: فشل DC الدائم: الاستيلاء على الأدوار وتنظيف البيانات الوصفية وDNS وإعادة البناء من IFM](../../../windows-server/02-active-directory/01-adds-deployment/labs/win-lab-02-01-03-dc-failure-metadata-cleanup/README.md) — المستوى المتقدم.
- [Lab 02-03-03: استكشاف أعطال الـ Group Policy](../../../windows-server/02-active-directory/03-group-policy/labs/win-lab-02-03-03-gpo-troubleshooting/README.md) — المستوى المتقدم.
- [Lab 02-04-03: التعافي من فشل النسخ](../../../windows-server/02-active-directory/04-fsmo-and-replication/labs/win-lab-02-04-03-replication-failure-recovery/README.md) — المستوى المتقدم.
- [Lab 05-05-03: تمرين فقد DC](../../../windows-server/05-security-and-troubleshooting/05-backup-and-disaster-recovery/labs/win-lab-05-05-03-dc-loss-fsmo-and-sysvol-recovery/README.md) — المستوى المتقدم.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/az-802/7.3.e.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html). الوحدتان: [02-01 نشر AD DS](../../../windows-server/02-active-directory/01-adds-deployment/README.md)، و[02-04 FSMO والمواقع والنسخ](../../../windows-server/02-active-directory/04-fsmo-and-replication/README.md).
- أقسام مرتبطة: [1.1.e أدوار FSMO](01-ad-ds.md#topic-1.1.e)، و[1.2.b المواقع](01-ad-ds.md#topic-1.2.b)، و[7.1.b مجموعات جامعي البيانات](#topic-7.1.b)، و[7.3.d أعطال النسخ](#topic-7.3.d).
- Labs إضافية لهذا الموضوع: [WIN 02-04-04](../../../windows-server/02-active-directory/04-fsmo-and-replication/labs/win-lab-02-04-04-dc-connectivity-time-and-replication-triage/README.md) (متوسط).

<a id="topic-7.3.f"></a>
### 7.3.f — استكشاف أعطال Kerberos والمصادقة (Troubleshoot Kerberos and authentication issues)

#### الشرح

تحت الهدف 7.3، **Kerberos** هو بروتوكول المصادقة الافتراضي في AD DS، و**NTLM** بديل قديم يُستخدم عندما يتعذر Kerberos. معظم أعطال «لا أستطيع الدخول» أو «رفض الوصول إلى المشاركة» أو «يطلب مني كلمة المرور مرة ثانية» تعود إلى أحد خمسة أسباب: **الوقت، أو SPN، أو أنواع التشفير، أو التفويض، أو حالة الحساب**.

**تدفق Kerberos باختصار:** يعمل **مركز توزيع المفاتيح (KDC)** على كل DC على Port ‏88 (TCP وUDP).

1. **AS-REQ/AS-REP:** يطلب الـ Client **تذكرة منح التذاكر (TGT)** بإثبات معرفة كلمة المرور (المصادقة المسبقة، Pre-authentication). يسجل الـ DC الحدث **4768** (نجاحاً أو فشلاً)، وعند فشل المصادقة المسبقة الحدث **4771**.
2. **TGS-REQ/TGS-REP:** يقدم الـ Client الـ TGT ويطلب **تذكرة خدمة (Service ticket)** لـ **SPN** محدد، مثل `cifs/fs01.corp.example.com` أو `HTTP/web.corp.example.com`. يسجل الـ DC الحدث **4769**.
3. **AP-REQ:** يقدم الـ Client تذكرة الخدمة للـ Server، الذي يفكها بمفتاح الحساب صاحب الـ SPN.

هذه الأحداث في سجل Security على الـ Controllers، وتتطلب تفعيل التدقيق *Audit Kerberos Authentication Service* و*Audit Kerberos Service Ticket Operations* (فئة Account Logon). ومصادقة NTLM التي يتحقق منها الـ DC تظهر بالحدث **4776**.

**رموز الفشل الأكثر شيوعاً في 4768/4769/4771:**

| الرمز | الاسم | المعنى العملي |
|---|---|---|
| `0x6` | KDC_ERR_C_PRINCIPAL_UNKNOWN | اسم المستخدم غير موجود |
| `0x7` | KDC_ERR_S_PRINCIPAL_UNKNOWN | الـ SPN المطلوب غير مسجل على أي حساب |
| `0x12` | KDC_ERR_CLIENT_REVOKED | الحساب معطل أو منتهٍ أو مقفل |
| `0x17` | KDC_ERR_KEY_EXPIRED | كلمة المرور منتهية |
| `0x18` | KDC_ERR_PREAUTH_FAILED | كلمة مرور خاطئة |
| `0xE` | KDC_ERR_ETYPE_NOTSUPP | لا يوجد نوع تشفير مشترك |
| `0x25` | KRB_AP_ERR_SKEW | فرق الوقت أكبر من المسموح |

**الأسباب الخمسة بالتفصيل:**

- **الوقت:** الحد الافتراضي لفرق الساعة 5 دقائق (*Maximum tolerance for computer clock synchronization*). التفاصيل في 7.2.d.
- **SPN:** إذا لم يُسجل الـ SPN، يعجز الـ Client عن طلب تذكرة فيلجأ إلى NTLM (إن كان مسموحاً) أو يفشل. وإذا سُجل على **حساب غير الحساب الذي تعمل به الخدمة**، يُصدر الـ KDC التذكرة بمفتاح ذلك الحساب فيفشل فكها على الـ Server ويظهر **KRB_AP_ERR_MODIFIED** (حدث Security-Kerberos ذو المعرّف **4** في سجل System على الـ Client). وإذا سُجل **على حسابين** (مكرر) يسجل الـ KDC الحدث **11** (أسماء مكررة) في سجل System على الـ DC، ويفشل الطلب أو تُصدر التذكرة لحساب لا يطابق الخدمة، فيلجأ الـ Client إلى NTLM أو يظهر الخطأ السابق. الأداة **`setspn`**: `-L <account>` لعرض SPNs حساب، و`-Q <SPN>` للبحث عمن يملك SPN، و`-X` للبحث عن التكرارات في الـ Forest، و`-S` للإضافة مع فحص التكرار (لا تستخدم `-A` القديمة)، و`-D` للحذف. والوصول بعنوان IP بدلاً من الاسم يؤدي عادة إلى NTLM، لأن الـ SPNs تُسجل بالأسماء.
- **أنواع التشفير:** السمة `msDS-SupportedEncryptionTypes` على الحساب والـ Policy *Network security: Configure encryption types allowed for Kerberos*. تقييد بيئة على AES بينما حساب خدمة قديم ليس لديه مفاتيح AES (لم تتغير كلمة مروره منذ زمن طويل) يعطي `0xE`. إصدارات Windows Server الحديثة تتجه إلى إيقاف RC4، فراجع الحسابات القديمة حسب الإصدار.
- **التفويض (Delegation):** مشكلة **الـ Double hop**: المستخدم يتصل بـ `SRV01` (مثلاً عبر WinRM) ثم يحاول `SRV01` الوصول إلى `\\FS01` باسم المستخدم فيُرفض. الحلول: **التفويض المقيد المعتمد على المورد (RBCD)** بضبط `PrincipalsAllowedToDelegateToAccount` على حساب المورد `FS01`، أو **التفويض المقيد (KCD)** بقائمة `msDS-AllowedToDelegateTo` على `SRV01`. الحسابات في **Protected Users** أو المعلّمة **Account is sensitive and cannot be delegated** لا تُفوَّض مهما كان الإعداد، وهذا سلوك مقصود.
- **حالة الحساب وحجم التذكرة:** حساب مقفل أو كلمة مرور منتهية (`0x12`، `0x17`). والمستخدم العضو في مئات المجموعات قد تتجاوز تذكرته الحجم المسموح (**MaxTokenSize**، وافتراضيه 48000 بايت في الإصدارات الحديثة)، فتفشل المصادقة أو تفشل طلبات HTTP بسبب حجم الـ Header.

**أدوات الـ Client:** `klist` (التذاكر الحالية) و`klist tgt` و`klist purge` (حذف التذاكر لتجربة جديدة بعد تغيير عضوية أو SPN) و`klist get <SPN>` (طلب تذكرة لخدمة محددة لاختبار الـ SPN). ولحساب الحاسوب نفسه (SYSTEM): `klist -li 0x3e7 purge`. وسجل Kerberos المفصل على الـ Client بالقيمة `LogLevel = 1` تحت `HKLM\SYSTEM\CurrentControlSet\Control\Lsa\Kerberos\Parameters`، مؤقتاً.

**هل حدثت المصادقة بـ NTLM؟** الحدث **4624** على الـ Server يبين *Authentication Package* (Kerberos أو NTLM)، و`klist` على الـ Client لا يُظهر تذكرة للخدمة. وتدقيق NTLM في السجل `Microsoft-Windows-NTLM/Operational` بعد تفعيل Policies *Restrict NTLM: Audit* يحدد من ما زال يستخدمه قبل حظره.

```mermaid
sequenceDiagram
    participant C as العميل
    participant K as KDC على DC01
    participant S as FS01 (cifs)
    C->>K: AS-REQ + مصادقة مسبقة
    K-->>C: TGT (حدث 4768، أو 4771 عند كلمة مرور خاطئة)
    C->>K: TGS-REQ لـ cifs/fs01.corp.example.com
    alt SPN مسجل على حساب واحد
        K-->>C: تذكرة خدمة (حدث 4769)
        C->>S: AP-REQ
        S-->>C: وصول
    else SPN غير موجود
        K-->>C: KDC_ERR_S_PRINCIPAL_UNKNOWN (0x7)
        C->>S: محاولة NTLM إن كانت مسموحة
    end
```

#### مثال عملي

تطبيق ويب داخلي `http://intranet.corp.example.com` يعمل بحساب الخدمة `svc-intranet`، وفجأة بدأ يطلب بيانات الدخول من الجميع. على جهاز مستخدم:

```powershell
klist purge
Invoke-WebRequest http://intranet.corp.example.com -UseDefaultCredentials | Out-Null
klist get HTTP/intranet.corp.example.com
setspn -Q HTTP/intranet.corp.example.com
setspn -X -F
```

```text
Checking domain DC=corp,DC=example,DC=com
CN=svc-intranet,OU=Service Accounts,DC=corp,DC=example,DC=com
        HTTP/intranet.corp.example.com
CN=WEB02,OU=Servers,DC=corp,DC=example,DC=com
        HTTP/intranet.corp.example.com
        HOST/WEB02.corp.example.com

Existing SPN found!

Checking forest DC=corp,DC=example,DC=com
Processing entry 0
HTTP/intranet.corp.example.com is registered on these accounts:
        CN=svc-intranet,OU=Service Accounts,DC=corp,DC=example,DC=com
        CN=WEB02,OU=Servers,DC=corp,DC=example,DC=com

found 1 group of duplicate SPNs.
```

مخرجات تمثيلية ومختصرة (الجزء الأول من `setspn -Q`، والثاني من `setspn -X -F`؛ قد تختلف الصياغة حسب الإصدار): الـ SPN مسجل على حسابين بعد أن أضافه مسؤول إلى حساب الحاسوب `WEB02`. نزيل التكرار ونختبر:

```powershell
setspn -D HTTP/intranet.corp.example.com WEB02
setspn -L svc-intranet
klist purge
klist get HTTP/intranet.corp.example.com
```

وعلى الـ DC نفحص الأحداث حول وقت المشكلة:

```powershell
Get-WinEvent -FilterHashtable @{LogName='Security'; Id=4769,4771; StartTime=(Get-Date).AddHours(-1)} -MaxEvents 50 |
    Where-Object { $_.Message -match 'intranet|Failure Code:\s+0x(7|18|25)' } |
    Select-Object TimeCreated, Id -First 10
```

وحل الـ Double hop لسيناريو إداري: السماح لـ `SRV01` بالتفويض إلى `FS01`:

```powershell
Set-ADComputer FS01 -PrincipalsAllowedToDelegateToAccount (Get-ADComputer SRV01)
Invoke-Command -ComputerName SRV01 { klist -li 0x3e7 purge }   # لتطبيق التغيير دون انتظار انتهاء التذاكر
```

#### الأخطاء الشائعة

- إضافة SPN بـ `setspn -A` دون فحص التكرار.
- تشغيل الخدمة بحساب جديد مع ترك الـ SPN على الحساب القديم.
- إلغاء تفعيل NTLM قبل تدقيق من يستخدمه.
- تفعيل التفويض غير المقيد (Unconstrained) لحل الـ Double hop.
- إضافة حسابات الخدمة إلى Protected Users فتتوقف الخدمة لأنها تعتمد على NTLM أو التفويض.
- تقييد التشفير على AES دون تغيير كلمات مرور الحسابات القديمة لتوليد مفاتيح AES.
- نسيان `klist purge` بعد تغيير عضوية أو SPN، فتبقى التذكرة القديمة سارية حتى تنتهي (10 ساعات افتراضياً للـ TGT).

#### استكشاف الأعطال

1. **الوقت:** `w32tm /stripchart /computer:<DC>`؛ رمز `0x25` يحسم الأمر.
2. **الـ Client:** `klist`، ثم `klist purge` و`klist get <SPN>`.
3. **SPN:** `setspn -Q` و`setspn -X`؛ أحداث KDC 11 وKerberos 4.
4. **الـ DC:** الأحداث 4768/4769/4771/4776 ورموز الفشل.
5. **التفويض:** خصائص *Delegation* للحساب، و`Get-ADComputer FS01 -Properties PrincipalsAllowedToDelegateToAccount`، وعضوية Protected Users.
6. **التشفير:** `msDS-SupportedEncryptionTypes` والـ Policy؛ رمز `0xE`.
7. **NTLM:** الحدث 4624 (Authentication Package) وسجل NTLM/Operational.

#### نقاط مهمة للامتحان

- 4768 طلب TGT، و4769 طلب تذكرة خدمة، و4771 فشل المصادقة المسبقة، و4776 تحقق NTLM.
- `0x18` كلمة مرور خاطئة، و`0x12` حساب معطل أو مقفل، و`0x7` SPN غير موجود، و`0x25` فرق الوقت.
- حد فرق الوقت 5 دقائق، وعمر الـ TGT الافتراضي 10 ساعات.
- `setspn -Q` و`-X` و`-S` و`-L`؛ SPN على حساب خاطئ يعطي KRB_AP_ERR_MODIFIED، والمكرر يسجل حدث KDC ‏11.
- `klist`، و`klist purge`، و`klist get`، و`klist -li 0x3e7 purge`.
- الـ Double hop تُحل بـ RBCD أو KCD، لا بالتفويض غير المقيد.

#### أسئلة مراجعة

1. مستخدم يفشل دخوله، والحدث 4771 على الـ DC برمز `0x18`. ما السبب؟
   <details><summary>الإجابة</summary>كلمة مرور خاطئة في المصادقة المسبقة؛ غالباً كلمة مرور قديمة محفوظة على جهاز أو تطبيق تقفل الحساب، ويُتتبع المصدر من حقل عنوان الـ Client في الحدث.</details>
2. خدمة SQL تعمل بحساب خدمة، والـ Clients يتصلون بـ NTLM بدلاً من Kerberos. ما أول فحص؟
   <details><summary>الإجابة</summary>`setspn -L` لحساب الخدمة و`setspn -Q MSSQLSvc/<host>`؛ على الأرجح الـ SPN غير مسجل على حساب الخدمة، فيلجأ الـ Clients إلى NTLM.</details>
3. مسؤول يتصل بـ PowerShell Remoting إلى SRV01 ثم يفشل في قراءة `\\FS01\share`. ما الحل الموصى به؟
   <details><summary>الإجابة</summary>مشكلة الـ Double hop؛ يُضبط RBCD على FS01 بالسماح لـ SRV01 (`Set-ADComputer FS01 -PrincipalsAllowedToDelegateToAccount`)، أو يُستخدم KCD، مع تجنب CredSSP والتفويض غير المقيد ما أمكن.</details>
4. أضفت مستخدماً إلى مجموعة تمنح وصولاً إلى مشاركة، ولا يزال يُرفض. ما السبب الأرجح وكيف تتحقق دون تسجيل خروج؟
   <details><summary>الإجابة</summary>التذاكر الحالية تحمل العضوية القديمة. `klist purge` ثم إعادة الوصول، أو تسجيل الخروج والدخول لتجديد الـ TGT.</details>
5. بعد فرض AES فقط في GPO، فشلت خدمة قديمة بالرمز `0xE`. ما الحل؟
   <details><summary>الإجابة</summary>حساب الخدمة ليس لديه مفاتيح AES (أو `msDS-SupportedEncryptionTypes` لا يتضمنها)؛ تُغيّر كلمة مرور الحساب لتوليد مفاتيح AES وتُضبط السمة، أو يُرحّل إلى gMSA.</details>

#### اللابات وبنك الأسئلة

- [Lab 05-02-01: SPNs وklist وRBCD وProtected Users](../../../windows-server/05-security-and-troubleshooting/02-authentication-and-kerberos/labs/win-lab-05-02-kerberos-spn-and-delegation/README.md) — المستوى الأساسي.
- [Lab 05-02-02: Policies كلمات المرور وتقييد NTLM وKerberos بـ AES فقط](../../../windows-server/05-security-and-troubleshooting/02-authentication-and-kerberos/labs/win-lab-05-02-02-password-policy-and-ntlm-restriction/README.md) — المستوى المتوسط.
- [Lab 05-02-03: تتبع فشل المصادقة: SPN والوقت وأنواع التشفير والتفويض والقناة الآمنة](../../../windows-server/05-security-and-troubleshooting/02-authentication-and-kerberos/labs/win-lab-05-02-03-authentication-failure-hunt/README.md) — المستوى المتقدم.
- [Lab 01-02-03: أمان الإدارة عن بعد: الـ Double hop وSPNs والرجوع إلى NTLM](../../../windows-server/01-fundamentals/02-powershell-administration/labs/win-lab-01-02-03-remoting-security-troubleshooting/README.md) — المستوى المتقدم.
- [Lab 02-05-03: أعطال ثقة الـ Forests: توجيه لاحقة الأسماء وفرق الوقت وكلمة مرور الثقة والقناة الآمنة](../../../windows-server/02-active-directory/05-trusts-and-dns-integration/labs/win-lab-02-05-03-trust-troubleshooting/README.md) — المستوى المتقدم.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/az-802/7.3.f.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html). الوحدة: [05-02 المصادقة وKerberos](../../../windows-server/05-security-and-troubleshooting/02-authentication-and-kerberos/README.md).
- أقسام مرتبطة: [1.3.c حسابات الخدمات](01-ad-ds.md#topic-1.3.c)، و[2.1.b الـ Double hop وJEA](02-hybrid-workloads.md#topic-2.1.b)، و[6.2.c المستخدمون المحميون](06-security.md#topic-6.2.c)، و[6.2.i بروتوكولات المصادقة](06-security.md#topic-6.2.i)، و[7.2.d خدمة الوقت](#topic-7.2.d).

<a id="topic-7.3.g"></a>
### 7.3.g — استكشاف أعطال القناة الآمنة وثقة حساب الحاسوب (Troubleshoot secure channel and computer account trust issues)

#### الشرح

تحت الهدف 7.3، كل حاسوب عضو في الـ Domain له **حساب حاسوب (Computer account)** في AD بكلمة مرور يعرفها الحاسوب نفسه (مخزنة سراً في LSA) ويعرفها AD. بهذه الكلمة تنشئ خدمة **Netlogon** على العضو **قناة آمنة (Secure channel)** مع DC، تُستخدم لمصادقة NTLM المارة (Pass-through) وللتحقق من هوية الحاسوب، ويُشتق منها مفتاح Kerberos للحاسوب. إذا اختلفت الكلمة بين الطرفين انكسرت **علاقة الثقة بين الحاسوب والـ Domain**.

**دورة كلمة مرور الحاسوب:** يغيرها **الحاسوب نفسه** تلقائياً، كل **30 يوماً** افتراضياً (الـ Policy *Domain member: Maximum machine account password age*)، ولا يفرضها الـ DC. لذلك حاسوب مطفأ أشهراً **لا** تنكسر ثقته بمجرد الانقطاع؛ يغير كلمته عند عودته. ما يكسرها فعلاً:

- **استعادة Snapshot أو صورة قديمة** للجهاز (Checkpoint في Hyper-V، أو Backup لـ VM، أو صورة قرص) بعد أن غيّر كلمته في AD.
- **إعادة تعيين الحساب** في ADUC (‏*Reset Account*) أو حذفه وإعادة إنشائه.
- **حاسوبان بالاسم نفسه** (استنساخ بلا Sysprep، أو إعادة استخدام اسم)، فيغير كل منهما كلمة الحساب المشترك.
- **تكرار حساب** في Domain آخر أو OU بعد ترحيل.
- للـ DC نفسه: استعادة غير مدعومة تجعل كلمة مرور حسابه مختلفة عما لدى الشركاء.

**الأعراض:** الرسالة عند الدخول بحساب Domain: *The trust relationship between this workstation and the primary domain failed.* والأحداث: **NETLOGON 3210** على العضو (تعذرت المصادقة مع DC)، و**5719** (تعذر إنشاء Session آمنة)، و**NETLOGON 5722** على الـ DC (فشل إعداد الـ Session من حاسوب). الحسابات المخزنة مؤقتاً (Cached credentials) قد تسمح بالدخول دون شبكة، فيظن المستخدم أن الجهاز سليم بينما الوصول إلى الموارد يفشل.

**أدوات التحقق والإصلاح:**

| الأداة | الاستخدام | ملاحظة |
|---|---|---|
| `Test-ComputerSecureChannel` | يعيد `True`/`False`؛ مع `-Verbose` تفاصيل، و`-Server` DC محدد | في Windows PowerShell 5.1 (غير موجود في PowerShell 7) |
| `Test-ComputerSecureChannel -Repair -Credential (Get-Credential)` | يعيد تعيين كلمة مرور الحاسوب في الطرفين ويصلح القناة | يحتاج حساباً له حق إعادة تعيين حساب الحاسوب |
| `Reset-ComputerMachinePassword -Server DC01 -Credential (Get-Credential)` | يعيد تعيين كلمة المرور مع DC محدد | Windows PowerShell 5.1 أيضاً |
| `nltest /sc_query:corp.example.com` | حالة القناة والـ DC المستخدم | |
| `nltest /sc_verify:corp.example.com` | يتحقق من القناة ومن ثقة الـ Domain | |
| `nltest /sc_reset:corp.example.com[\DC01]` | يعيد إنشاء القناة (مع DC محدد اختيارياً) | لا يصلح كلمة مرور خاطئة |
| `netdom resetpwd /s:<DC> /ud:<domain\user> /pd:*` | إعادة تعيين كلمة مرور الحاسوب؛ الأداة المعتمدة للـ Controllers | `/pd:*` يطلب كلمة المرور تفاعلياً |
| إعادة الانضمام | الخروج إلى Workgroup ثم الانضمام | الحل الأخير؛ يحتاج حساباً محلياً وإعادة تشغيل واحدة على الأقل، ويغير SID الحاسوب في AD إن أُعيد إنشاء الحساب |

**الإصلاح يتطلب الدخول إلى الجهاز:** بحساب مسؤول محلي (ولهذا تفيد **Windows LAPS**، القسم 6.1.g)، أو بحساب Domain مخزن مؤقتاً مع اتصال بالشبكة، ثم تنفيذ الإصلاح ببيانات حساب Domain يملك الحق.

**حالة الـ DC:** إذا انكسرت كلمة مرور حساب DC (يظهر غالباً كخطأ نسخ -2146893022 أو رفض وصول)، فالإجراء المعروف: أوقف خدمة **KDC** على تلك الوحدة واجعل تشغيلها يدوياً، وامسح التذاكر (`klist purge`)، ونفذ `netdom resetpwd /server:<DC سليم، يفضل محاكي PDC> /userd:<domain\admin> /passwordd:*`، ثم أعد التشغيل وأعد KDC إلى التشغيل التلقائي، وتحقق بـ `repadmin /showrepl`.

**الثقة بين Domains أو Forests** شيء مختلف لكنه قريب: حساب الثقة (Trusted Domain Object) له كلمة مرور يتبادلها الطرفان. يُتحقق منها بـ `netdom trust <trusting> /domain:<trusted> /verify` أو `nltest /sc_verify:<trusted domain>` على DC، أو من *Active Directory Domains and Trusts* ← خصائص الثقة ← **Validate**، ويُعاد تعيينها بـ `netdom trust ... /resetOneSide` حسب الحالة (القسم 1.2.a).

```mermaid
flowchart TD
    A["رسالة: The trust relationship ... failed"] --> B["دخول بمسؤول محلي (LAPS)"]
    B --> C["Test-ComputerSecureChannel -Verbose<br/>nltest /sc_verify:domain"]
    C -- "True" --> D["المشكلة ليست القناة:<br/>DNS أو الوقت أو الحساب (7.3.f)"]
    C -- "False" --> E{"الحاسوب يجد DC؟<br/>nltest /dsgetdc"}
    E -- "لا" --> F["DNS والشبكة أولاً"]
    E -- "نعم" --> G["Test-ComputerSecureChannel -Repair<br/>-Credential (Get-Credential)"]
    G -- "فشل" --> H["Reset-ComputerMachinePassword<br/>أو netdom resetpwd"]
    H -- "فشل" --> I["إعادة الانضمام إلى الـ Domain"]
    G -- "نجاح" --> J["تحقق: nltest /sc_verify + تسجيل دخول"]
```

#### مثال عملي

Server ملفات افتراضي `FS02` استُعيد من Checkpoint عمرها 45 يوماً، وبعدها يرفض المستخدمون الوصول إلى مشاركاته وتظهر أحداث NETLOGON 3210. سجّل الدخول على `FS02` بحساب المسؤول المحلي، ثم في Windows PowerShell 5.1:

```powershell
Test-ComputerSecureChannel -Verbose
nltest /sc_verify:corp.example.com
```

```text
VERBOSE: Performing the operation "Test-ComputerSecureChannel" on target "FS02".
VERBOSE: The secure channel between the local computer and the domain corp.example.com is broken.
False
```

مخرجات تمثيلية ومختصرة. بما أن 45 يوماً تتجاوز دورة الثلاثين يوماً، فقد غيّر الـ Server كلمته بعد إنشاء الـ Checkpoint، والـ Checkpoint يحمل الكلمة القديمة. الإصلاح دون إعادة الانضمام:

```powershell
nltest /dsgetdc:corp.example.com /force          # التأكد من أنه يجد DC
Test-ComputerSecureChannel -Repair -Server DC01.corp.example.com -Credential (Get-Credential CORP\helpdesk-t1) -Verbose
Test-ComputerSecureChannel
nltest /sc_verify:corp.example.com
klist -li 0x3e7 purge                             # تذاكر الحاسوب القديمة
```

بديل مكافئ: `Reset-ComputerMachinePassword -Server DC01.corp.example.com -Credential (Get-Credential)`، أو من خارج PowerShell: `netdom resetpwd /s:DC01 /ud:CORP\helpdesk-t1 /pd:*`. لا يلزم إعادة التشغيل عادة للعضو بعد `-Repair`، لكنها مفيدة للتأكد من أن الخدمات تعمل بتذاكر جديدة. وللوقاية: لا تُستخدم Checkpoints كوسيلة Backup طويلة الأمد لأعضاء الـ Domain، ويُستخدم بدلاً منها Backup مدرك للتطبيقات.

#### الأخطاء الشائعة

- إعادة الانضمام فوراً بدلاً من `-Repair`، مع ما فيه من إعادة تشغيل وفقد إعدادات محلية مرتبطة أحياناً.
- استخدام *Reset Account* في ADUC «لإصلاح» القناة؛ هذا يكسرها حتى يُصلح العضو بـ `-Repair` أو `netdom resetpwd` أو يُعاد انضمامه.
- تشغيل `Test-ComputerSecureChannel` في PowerShell 7 ثم الظن أن الأمر غير موجود في النظام.
- محاولة `nltest /sc_reset` وحدها لإصلاح كلمة مرور غير متطابقة.
- استنساخ جهاز عضو دون Sysprep، فيتشارك جهازان حساباً واحداً.
- الحكم على المشكلة بأنها قناة آمنة بينما السبب فرق الوقت أو DNS.
- تعطيل تغيير كلمة مرور الحاسوب (*Disable machine account password changes*) كحل دائم، فيضعف الأمان.

#### استكشاف الأعطال

1. **الأعراض:** رسالة الثقة، وأحداث NETLOGON 3210/5719 على العضو و5722 على الـ DC.
2. **الأساسيات:** `nltest /dsgetdc:<domain> /force` (يجد DC؟) و`w32tm /stripchart` (الوقت).
3. **القناة:** `Test-ComputerSecureChannel -Verbose` و`nltest /sc_query` و`/sc_verify`.
4. **الإصلاح بالترتيب:** `-Repair -Credential (Get-Credential)` ← `Reset-ComputerMachinePassword` أو `netdom resetpwd` ← إعادة الانضمام.
5. **السبب الجذري:** هل استُعيدت Snapshot؟ هل يوجد جهاز آخر بالاسم نفسه (`Get-ADComputer FS02 -Properties pwdLastSet, whenChanged`)؟ هل أعاد أحد تعيين الحساب؟
6. **للـ DC:** أوقف KDC ثم `netdom resetpwd` إلى DC سليم وأعد التشغيل.
7. **للثقة بين Domains:** `netdom trust /verify` أو **Validate** في Domains and Trusts.

#### نقاط مهمة للامتحان

- الحاسوب يغير كلمة مروره كل 30 يوماً افتراضياً؛ الانقطاع الطويل وحده لا يكسر الثقة.
- `Test-ComputerSecureChannel` للتحقق، و`-Repair -Credential (Get-Credential)` للإصلاح دون إعادة انضمام.
- `Reset-ComputerMachinePassword` و`netdom resetpwd` بديلان؛ `netdom resetpwd` للـ Controllers بعد إيقاف KDC.
- `nltest /sc_query` و`/sc_verify` و`/sc_reset`.
- الأسباب الشائعة: استعادة Snapshot قديمة، وReset Account، وتكرار الاسم.
- الأحداث: NETLOGON 3210 و5719 على العضو، و5722 على الـ DC.

#### أسئلة مراجعة

1. حاسوب محمول بقي في درج 4 أشهر، وعند تشغيله دخل المستخدم بشكل طبيعي. لماذا لم تنكسر الثقة؟
   <details><summary>الإجابة</summary>لأن الحاسوب هو الذي يبادر إلى تغيير كلمة مروره، ولم يغيرها أحد في AD أثناء غيابه؛ الكلمتان ما زالتا متطابقتين، فيغيرها عند عودته.</details>
2. Server افتراضي استُعيد من Checkpoint عمرها شهران، وتظهر رسالة فشل الثقة. ما الحل الأسرع؟
   <details><summary>الإجابة</summary>الدخول بمسؤول محلي ثم `Test-ComputerSecureChannel -Repair -Credential (Get-Credential)` (أو `Reset-ComputerMachinePassword`)، دون الحاجة لإعادة الانضمام.</details>
3. فني نفّذ *Reset Account* على حساب حاسوب لأنه «لا يعمل». ما الأثر؟
   <details><summary>الإجابة</summary>تتغير كلمة المرور في AD إلى قيمة لا يعرفها الحاسوب، فتنكسر القناة الآمنة حتى يُصلح بـ `-Repair` أو يُعاد الانضمام.</details>
4. DC يفشل في النسخ بالخطأ -2146893022 بعد استعادة غير مدعومة. ما الإجراء؟
   <details><summary>الإجابة</summary>على الوحدة المتأثرة: إيقاف KDC وجعله يدوياً، و`klist purge`، ثم `netdom resetpwd /server:<DC سليم> /userd:<domain\admin> /passwordd:*`، وإعادة التشغيل، ثم إعادة KDC وفحص `repadmin /showrepl`.</details>
5. حاسوبان في مكتبين مختلفين ينقطع اتصالهما بالـ Domain بالتناوب كل بضعة أسابيع. ما السبب المرجح؟
   <details><summary>الإجابة</summary>يحملان الاسم نفسه ويتشاركان حساب الحاسوب، فكلما غيّر أحدهما كلمة المرور كسر ثقة الآخر. الحل إعادة تسمية أحدهما وضمه بحساب مستقل.</details>

#### اللابات وبنك الأسئلة

- [Lab 05-02-03: تتبع فشل المصادقة: SPN والوقت وأنواع التشفير والتفويض والقناة الآمنة](../../../windows-server/05-security-and-troubleshooting/02-authentication-and-kerberos/labs/win-lab-05-02-03-authentication-failure-hunt/README.md) — المستوى المتقدم.
- [Lab 05-05-03: تمرين فقد DC والاستيلاء على FSMO وSYSVOL وإصلاح القناة الآمنة](../../../windows-server/05-security-and-troubleshooting/05-backup-and-disaster-recovery/labs/win-lab-05-05-03-dc-loss-fsmo-and-sysvol-recovery/README.md) — المستوى المتقدم.
- [Lab 02-05-03: أعطال ثقة الـ Forests وكلمة مرور الثقة والقناة الآمنة](../../../windows-server/02-active-directory/05-trusts-and-dns-integration/labs/win-lab-02-05-03-trust-troubleshooting/README.md) — المستوى المتقدم.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/az-802/7.3.g.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html). الوحدتان: [05-02 المصادقة وKerberos](../../../windows-server/05-security-and-troubleshooting/02-authentication-and-kerberos/README.md)، و[02-05 الثقة وتكامل DNS](../../../windows-server/02-active-directory/05-trusts-and-dns-integration/README.md).
- أقسام مرتبطة: [1.2.a علاقات الثقة](01-ad-ds.md#topic-1.2.a)، و[6.1.g Windows LAPS](06-security.md#topic-6.1.g)، و[7.3.d أعطال النسخ](#topic-7.3.d)، و[7.3.f أعطال Kerberos](#topic-7.3.f).
- Labs إضافية لهذا الموضوع: [WIN 05-05-04](../../../windows-server/05-security-and-troubleshooting/05-backup-and-disaster-recovery/labs/win-lab-05-05-04-sysvol-and-secure-channel-recovery/README.md) (أساسي)، [WIN 02-04-04](../../../windows-server/02-active-directory/04-fsmo-and-replication/labs/win-lab-02-04-04-dc-connectivity-time-and-replication-triage/README.md) (متوسط).
