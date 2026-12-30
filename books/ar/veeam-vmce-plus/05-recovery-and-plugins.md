## الفصل 5 — الاستعادة والإضافات المؤسسية (Recovery and enterprise plug-ins)

كل ما سبق في الكتاب يخدم لحظة واحدة: لحظة الاستعادة. وفي تلك اللحظة يكون الضغط في أعلاه، والمدير يسأل كل خمس دقائق «متى تعود الخدمة؟»، ولا وقت للبحث في الوثائق. لذلك يجب أن تعرف خيارات الاستعادة كلها، وأن تختار أسرعها وأسلمها لكل حالة قبل أن تحتاجها. الموضوع 1.12 يغطي الاستعادة من Backups الـ VMs والـ Agents والتطبيقات: استعادة الـ VM كاملة والتراجع السريع (Quick rollback)، والـ Instant Recovery بأنواعه، واستعادة الأقراص والملفات، والـ Veeam Explorers لعناصر التطبيقات، والاستعادة إلى منصة مختلفة أو إلى السحابة، والاستعادة الكاملة للأجهزة الفعلية. والموضوع 1.13 يشرح الإضافات المؤسسية (Veeam Plug-ins) التي تجعل أدوات قواعد البيانات الأصلية مثل Oracle RMAN وSAP HANA backint تكتب مباشرة إلى مخازن Veeam، وكيف تُدار مركزياً وكيف يُستعاد منها.

البيئة المرجعية: `VBR01`، و`HV01` و`HV02`، والـ VMs `DC01` و`SQL01` و`APP01` و`FS01`، والـ Server الفعلي `FS-PHY01`، وServer Oracle `ORA01`. المخرجات تمثيلية.

<a id="topic-1.12"></a>
### 1.12 استعادة البيانات للـ VMs والـ Agents والتطبيقات وفق سيناريو (Given a scenario, recover data from backups for VMs, agents and applications)

#### الشرح

**ابدأ بسؤال واحد: ما الذي فُقد؟** الـ VM كلها؟ قرص واحد؟ ملف؟ صندوق بريد؟ جدول في قاعدة بيانات؟ لكل حالة أداة، واختيار الأداة الخاطئة يحول دقائق إلى ساعات.

| ما فُقد | الأداة | الـ RTO التقريبي | ملاحظات |
|---|---|---|---|
| الـ VM كاملة والخدمة متوقفة | **Instant Recovery** | دقائق | تعمل الـ VM من ملف الـ Backup عبر الـ Mount Server، ثم **Migrate to production** |
| الـ VM كاملة والوقت متاح | **Entire VM restore** | ساعات حسب الحجم | إلى المكان الأصلي أو مكان جديد |
| الـ VM موجودة لكن نظامها تعطل (تحديث فاشل) | **Entire VM restore مع Quick rollback** | دقائق | ينقل الكتل المتغيرة فقط مستعيناً بـ CBT أو RCT؛ لا يصلح بعد عطل Storage |
| قرص واحد | **Instant disk recovery** أو **Virtual disk restore** | دقائق / أطول | ينشر القرص لـ VM قائمة أو ينسخه |
| ملفات داخل الـ Guest | **Guest OS file restore** | دقائق | Windows: تركيب على الـ Mount Server؛ Linux وأنظمة أخرى: Helper appliance أو Helper host |
| عنصر تطبيق | **Veeam Explorers** | دقائق | AD وSQL Server وOracle وPostgreSQL وExchange وSharePoint |
| تشغيل على منصة أخرى | **Instant Recovery to Hyper-V / vSphere** أو **Restore to Azure** وغيرها | دقائق / ساعات | من Backup VM أو Agent؛ مفيد للـ DR والترحيل |
| جهاز فعلي كامل | **Bare-metal recovery** بالـ Recovery media | ساعات | أو Instant Recovery للجهاز كـ VM مؤقتاً |

**Instant Recovery من الداخل.** يركب الـ Mount Server نقطة الاستعادة للقراءة فقط، ويقدم أقراصها للـ Host، فيسجل الـ Host الـ VM ويشغلها، وتذهب الكتابات إلى منطقة مؤقتة (Redo/Cache). يعود المستخدمون خلال دقائق، لكن الـ Repository صار يخدم I/O إنتاجياً؛ لذلك: ضع الـ Cache على Storage سريع، ولا تترك الـ VM في Instant Recovery أياماً، وأنهِ بـ **Migrate to production** (ينقل الأقراص إلى Storage الإنتاج ثم يحول التشغيل إليها) أو بـ **Stop publishing** إن كان اختباراً. وفي v13 يدعم Instant Recovery فحص الـ Malware (Antivirus أو YARA) قبل التشغيل، وربط الشبكات، وتعطيل البطاقات.

**الـ Veeam Explorers.** مدمجة في التثبيت ولا تحتاج License إضافياً. من Backups الصور مع الـ AAP: **Active Directory** (كائنات، وخصائص، وكلمات مرور، وGPOs، وسجلات DNS المدمجة، ومقارنة مع الإنتاج)، و**SQL Server** (قاعدة كاملة، أو **إلى نقطة زمنية** إن وُجدت Log backups، أو تصدير جداول)، و**Oracle** و**PostgreSQL**، و**Exchange** (صناديق بريد وعناصر، وتصدير PST)، و**SharePoint**. ومن Backups الـ Plug-ins وMongoDB: SAP HANA وSQL Server وOracle وMongoDB. وتغطي الـ Web UI في v13 جزءاً من الـ Explorers فقط ويتسع هذا الجزء مع كل تحديث، والـ Console تبقى المسار الكامل؛ فراجع وثائق بنائك قبل الاعتماد على الويب. ومن Backups Veeam Agent for Windows يمكن استعادة عناصر AD وExchange وSharePoint وSQL وOracle، ومن Agent for Linux عناصر Oracle وPostgreSQL.

**الاستعادة الآمنة (Secure Restore) والتدريجية.** قبل استعادة VM أو قرص أو ملفات بعد حادثة، فعّل الفحص بالـ Antivirus أو Threat Hunter أو YARA (الموضوع 1.11). وتوجد أيضاً **Staged restore** لتشغيل Script على الـ VM في Virtual lab قبل نقلها إلى الإنتاج، مثل إزالة بيانات شخصية من أجل الامتثال، وإن كان توافرها يختلف حسب المنصة.

**قاعدة الذهب: الأسرع ليس دائماً الأصح.** بعد هجوم Ransomware قد تكون «آخر نقطة» مصابة؛ وبعد عطل Storage لا يعمل Quick rollback؛ وبعد حذف مستخدم في AD لا تستعِد DC كاملاً بل استخدم Explorer.

```mermaid
flowchart TD
    A["ما الذي فُقد؟"] --> B{"الـ VM كلها؟"}
    B -- "نعم" --> C{"RTO بالدقائق؟"}
    C -- "نعم" --> IR["Instant Recovery<br/>ثم Migrate to production"]
    C -- "لا" --> FULL["Entire VM restore<br/>(Quick rollback إن بقيت الـ VM وسلم الـ Storage)"]
    B -- "لا" --> D{"قرص؟"}
    D -- "نعم" --> DISK["Instant disk recovery / Virtual disk restore"]
    D -- "لا" --> E{"عنصر تطبيق؟"}
    E -- "نعم" --> EXP["Veeam Explorer"]
    E -- "لا" --> FLR["Guest OS file restore"]
    IR --> S["Secure restore إن اشتُبه بإصابة"]
    FULL --> S
```

#### مثال عملي

ثلاث حوادث في صباح واحد، وثلاثة قرارات:

**الحادثة 1 — `APP01` لا يقلع بعد تحديث، والـ Storage سليم.** Entire VM restore إلى المكان الأصلي مع **Quick rollback** من نقطة الأمس، فتُنقل الكتل المتغيرة فقط وتعود خلال دقائق.

**الحادثة 2 — تعطل الـ LUN الذي يحمل `SQL01`.** Quick rollback لا يصلح؛ نشغله بـ Instant Recovery على `HV02` ثم ننقله:

```powershell
$rp = Get-VBRRestorePoint -Backup (Get-VBRBackup -Name 'BJ-HV-DAILY') -Name 'SQL01' |
      Sort-Object CreationTime | Select-Object -Last 1
$hv = Get-VBRServer -Name 'hv02.corp.example.com'
Start-VBRHvInstantRecovery -RestorePoint $rp -Server $hv -Path 'D:\IR' -PowerUp $true `
    -NICsEnabled $true -Reason 'LUN failure INC-2291'
Get-VBRInstantRecovery   # جلسات Instant Recovery القائمة (افحص أعمدتها بـ Get-Member)
# بعد عودة الخدمة وتجهيز Storage جديد: Migrate to production من الـ Console
# (Instant Recovery node → SQL01 → Migrate to production) أو Start-VBRHvInstantRecoveryMigration
```

**الحادثة 3 — حُذفت OU كاملة من AD بالخطأ.** لا نستعيد `DC01` كاملاً؛ نفتح نقطة الأمس بـ **Veeam Explorer for Microsoft Active Directory**، ونقارنها بالإنتاج، ونستعيد الـ OU بكائناتها مع عضويات المجموعات وكلمات المرور.

```text
Instant Recovery  SQL01  Mounted  Running on HV02  00:04:12      (representative)
AD Explorer       OU=Finance  restored 46 objects  0 errors
```

ولـ Server فعلي `FS-PHY01` مات قرص نظامه: نقلع من Recovery media، ونتصل بالـ Repository، ونختار *Bare Metal Recovery* من آخر نقطة نظيفة. وإن تأخر الـ Hardware البديل نشغل النقطة نفسها كـ VM مؤقتة بـ Instant Recovery إلى Hyper-V.

#### الأخطاء الشائعة

- استعادة DC كاملاً لاستعادة كائن واحد محذوف، مع ما يسببه ذلك من مشكلات في الـ Replication.
- ترك VM في Instant Recovery أسبوعاً، فيمتلئ الـ Cache ويثقل الـ Repository وتتأثر الـ Jobs.
- استخدام Quick rollback بعد عطل في الـ Storage أو بعد Ransomware؛ هو مناسب لأعطال الـ Guest فقط.
- الاستعادة فوق الـ VM الأصلية دون التأكد من أنها لم تعد مطلوبة للتحقيق الجنائي.
- نسيان أن SQL إلى نقطة زمنية يتطلب Log backups مفعلة في الـ Job.

#### استكشاف الأعطال

- **Instant Recovery بطيء جداً:** الـ Repository على Deduplication appliance أو أقراص بطيئة، أو الـ Mount Server بعيد عن الـ Repository؛ ضع الـ Mount Server قرب الـ Repository واستخدم Storage سريعاً.
- **Guest file restore لـ Linux يفشل:** الـ Helper appliance أو الـ Helper host لا يملك عنواناً أو شبكة تصل إلى الـ Backup Server، أو نظام الملفات غير مدعوم.
- **Explorer لا يرى قاعدة SQL:** الـ Backup أُخذ بلا AAP، أو فشل الـ AAP في تلك الـ Session؛ راجع سجل الـ Job.
- **Migrate to production يفشل:** مساحة غير كافية على الـ Datastore أو الـ Volume الهدف، أو انقطع الاتصال بالـ Host.
- **Bare-metal لا يرى الأقراص:** أضف Drivers الـ RAID أو الـ NVMe إلى الـ Recovery media.

#### نقاط مهمة للامتحان

- **Instant Recovery** = تشغيل من الـ Backup خلال دقائق ثم **Migrate to production**؛ و**Entire VM restore** = نسخ كامل؛ و**Quick rollback** = نقل الكتل المتغيرة لعطل داخل الـ Guest فقط.
- **Guest OS file restore**: Windows عبر الـ Mount Server، وLinux وغيره عبر **Helper appliance** أو **Helper host**.
- **Veeam Explorers** مدمجة بلا License إضافي: AD وSQL وOracle وPostgreSQL وExchange وSharePoint من Backups الصور، وSAP HANA وMongoDB وغيرها من Backups الـ Plug-ins.
- SQL إلى **نقطة زمنية** يحتاج **Log backups**.
- من Backup الـ Agent: ملفات، وأقراص، و**Bare-metal recovery**، و**Instant Recovery** إلى Hyper-V أو vSphere.

#### أسئلة مراجعة

1. تعطل الـ Datastore الذي يحمل 5 VMs حرجة، والـ RTO ساعة واحدة. ماذا تفعل؟
   <details><summary>الإجابة</summary>Instant Recovery للـ VMs الخمس على Host وStorage سليمين لتعود الخدمة خلال دقائق، ثم Migrate to production إلى Storage دائم. لا يصلح Quick rollback لأن الـ Storage الأصلي معطل.</details>
2. متى يكون Quick rollback الخيار الأمثل؟
   <details><summary>الإجابة</summary>حين تكون الـ VM الأصلية موجودة وسليمة الـ Storage، والمشكلة داخل الـ Guest (تحديث فاشل، خطأ إعداد)، فينقل الكتل المتغيرة منذ النقطة فقط.</details>
3. كيف تستعيد جدولاً حذفه مطور قبل ساعتين من قاعدة SQL تُنسخ يومياً مع Log backup كل 15 دقيقة؟
   <details><summary>الإجابة</summary>بـ Veeam Explorer for Microsoft SQL Server: استعادة إلى نقطة زمنية قبل الحذف مباشرة (إلى قاعدة بديلة) ثم تصدير الجدول أو نسخه، دون المساس بالقاعدة الإنتاجية.</details>
4. ما مكونات استعادة الملفات من Backup VM بنظام Linux؟
   <details><summary>الإجابة</summary>Helper appliance (VM مؤقتة يشغلها VBR) أو Helper host (Linux مُدار) يركب أنظمة الملفات، ثم تُستعاد الملفات أو تُنسخ. أما Windows فيُركب على الـ Mount Server مباشرة.</details>
5. Server فعلي محمي بـ Agent تعطل والـ Hardware البديل يصل بعد ثلاثة أيام. ما الحل المؤقت؟
   <details><summary>الإجابة</summary>Instant Recovery لنقطة الـ Agent إلى Hyper-V أو vSphere كـ VM، ثم Migrate to production لتعمل حتى وصول الـ Hardware، ثم Bare-metal recovery أو ترحيل عكسي لاحقاً.</details>
6. لماذا لا تستعيد DC كاملاً لاستعادة مستخدمين محذوفين؟
   <details><summary>الإجابة</summary>لأن استعادة DC كاملة تعيد كل الدليل إلى نقطة قديمة وقد تسبب تعارضات في الـ Replication. Veeam Explorer for AD يستعيد الكائنات المحددة فقط مع خصائصها وعضوياتها.</details>

#### اللابات وبنك الأسئلة

- [Lab 04-02: Restore Basics — Pick the Restore Type](../../../veeam/04-restore-and-recovery-verification/labs/vbr-lab-04-02-restore-basics-content-scan-and-enterprise-manager/README.md) — المستوى الأساسي.
- [Lab 04-01: Restore Operations, Secure Restore and SureBackup Verification on Hyper-V](../../../veeam/04-restore-and-recovery-verification/labs/vbr-lab-04-01-restore-and-surebackup/README.md) — المستوى المتوسط.
- [Lab 03-04: File Server Recovery Drill — Bare-Metal Recovery of an Agent-Protected Server](../../../veeam/03-backup-jobs-and-agents/labs/vbr-lab-03-04-agent-and-file-share-recovery-drill/README.md) — المستوى المتقدم.
- [Lab 04-03: Oracle Recovery Drill — Point-in-Time Recovery of a PDB](../../../veeam/04-restore-and-recovery-verification/labs/vbr-lab-04-03-oracle-recovery-drill/README.md) — المستوى المتقدم.
- [Lab 06-03: Ransomware and Lost-Key Incident Drill — Secure Restore](../../../veeam/06-security-monitoring-and-automation/labs/vbr-lab-06-03-ransomware-and-key-loss-incident-drill/README.md) — المستوى المتقدم.
- الوحدة النظرية: [وحدة 04: Restore and Recovery Verification](../../../veeam/04-restore-and-recovery-verification/README.md).
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/veeam-vmce-plus/1.12.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).

<a id="topic-1.13"></a>
### 1.13 المنتجات المؤسسية التي طورت لها Veeam إضافات (Articulate the enterprise products Veeam has developed plug-ins for)

#### الشرح

**لماذا Plug-in وليس Backup صورة؟** بعض قواعد البيانات الكبيرة تُحمى أفضل بأداتها الأصلية: الـ DBA يعرف RMAN أو HANA Studio أو أدوات SQL Server، ويحتاج تحكماً دقيقاً في الـ Archive logs ونقاط الاستعادة واستعادة جزء من القاعدة. والـ **Veeam Plug-in** يوصل هذه الأداة بمخازن Veeam: يستمر الـ DBA في استخدام أداته، وتصل البيانات إلى Veeam Repository مع الـ Retention والتشفير والـ Immutability والـ Backup Copy والمراقبة المركزية. أي أنه Bridge بين عالم قواعد البيانات وعالم الـ Backup، لا بديل عن أدوات الـ DBA.

**الإضافات وتكاملها:**

| الـ Plug-in | يتكامل مع | إدارة مركزية من VBR في v13 |
|---|---|---|
| **Veeam Plug-in for Oracle RMAN** | RMAN كجهاز `SBT_TAPE` (Windows وLinux وSolaris وAIX) | نعم |
| **Veeam Plug-in for SAP HANA** | Interface **backint** في SAP HANA | نعم |
| **Veeam Plug-in for SAP on Oracle** | أدوات SAP BR*Tools (BRBACKUP وBRARCHIVE) | نعم |
| **Veeam Plug-in for Microsoft SQL Server** | الـ Backup الأصلي في SQL Server | نعم |
| **Veeam Plug-in for IBM Db2** | مكتبة المورد في Db2 | لا — مستقل فقط |
| **Veeam Plug-in for SAP MaxDB** | أدوات Backup في MaxDB | لا — مستقل فقط |

ويحمي v13 أيضاً من الـ Backup Server **MongoDB** وأنظمة **Epic EHR** (على InterSystems IRIS). وتوجد إضافات أخرى للـ Hypervisors والسحابات (Nutanix AHV وProxmox VE وAWS وAzure وGoogle Cloud وغيرها)، لكنها عائلة مختلفة؛ و«الإضافات المؤسسية» في هذا الموضوع تعني إضافات التطبيقات وقواعد البيانات.

**وضعا التشغيل:**

| الوضع | كيف يعمل | متى |
|---|---|---|
| **Standalone** | تثبت الـ Plug-in على Server القاعدة وتشغل أداة إعداده (لـ Oracle: `OracleRMANConfigTool --wizard`)، ويشغل الـ DBA الـ Backups من Scripts أو جدوله | الـ DBA يملك الـ Backups، أو منصات بلا إدارة مركزية (Db2 وMaxDB، وAIX وSolaris) |
| **Managed** | يكتشف VBR الـ Server عبر **Protection group** وينشر الـ Plug-in، وتحدد **Application backup policy** الجدول والـ Retention والـ Log backups، وتظهر الإحصائيات في الـ Console | فريق الـ Backup يريد تحكماً مركزياً |

**تدفق البيانات والـ License.** يتواصل Server القاعدة مع الـ Backup Server على TCP **10006** (و443)، ويرسل البيانات **مباشرة** إلى الـ Data Mover في الـ Repository على TCP **6162**، لا عبر الـ Backup Server. ويستهلك كل Server قاعدة محمي Instance License واحداً (والـ VM المحمية أيضاً بـ Backup صورة تُحسب مرة واحدة). ويمكن نسخ Backups الـ Plug-ins بـ **Backup Copy Job** (يدعم Immediate copy لـ Oracle RMAN وSAP HANA وSAP on Oracle وMaxDB وSQL Server وDb2)، واستعادتها بأدوات التطبيق نفسه أو بـ **Veeam Explorer** لـ Oracle وSAP HANA وSQL Server. وقاعدة الإصدارات: رقِّ الـ Plug-ins مع الـ Backup Server؛ فبحسب ملاحظات إصدار VBR 13.1 تتوقف الـ Plug-ins الأقدم من 13.0.0 عن العمل بعد الترقية، وتستمر الـ Plug-ins 13.0.0 فما بعد لكن دون ميزات 13.1 الجديدة.

**الاستعادة.** لـ Oracle: `RESTORE` و`RECOVER` في RMAN على الـ Server نفسه؛ وإلى نقطة زمنية بـ `SET UNTIL TIME` أو `SCN` للقاعدة أو لـ PDB واحدة؛ وإلى Server آخر بتثبيت الـ Plug-in عليه وتحديد بيانات الاعتماد أو **Recovery token** من VBR ثم اختيار الـ Backup المصدر. وإن فُقدت البيانات الوصفية على Hardened Repository فإن Rescan يعيد بناءها من الملفات.

```mermaid
flowchart LR
    DBA["DBA: RMAN / HANA Studio / SSMS"] --> PLG["Veeam Plug-in<br/>على خادم القاعدة"]
    PLG -- "تحكم TCP 10006" --> VBR["Backup Server"]
    PLG == "بيانات مباشرة TCP 6162" ==> REPO[("Veeam Repository<br/>Immutable")]
    VBR -- "Protection group +<br/>Application backup policy" --> PLG
    REPO -- "Backup Copy Job" --> REPO2[("نسخة خارج الموقع")]
    REPO --> EXP["Veeam Explorer for Oracle /<br/>SAP HANA / SQL Server"]
```

#### مثال عملي

نحمي `ORA01` (Oracle على Linux) أولاً بالوضع المستقل للتعلم، ثم ننتقل إلى الإدارة المركزية. بعد تثبيت الـ Package على الـ Server:

```bash
# على ORA01 بحساب oracle؛ المعالج يسأل عن الـ Backup Server والاعتماد والـ Repository
OracleRMANConfigTool --wizard
```

ثم في RMAN:

```sql
-- القناة SBT_TAPE أعدها الـ Plug-in
RUN { BACKUP DATABASE PLUS ARCHIVELOG; }
LIST BACKUP SUMMARY;
-- استعادة PDB واحدة إلى نقطة زمنية (في نافذة صيانة)
RUN {
  SET UNTIL TIME "TO_DATE('2026-12-28 09:40:00','YYYY-MM-DD HH24:MI:SS')";
  RESTORE PLUGGABLE DATABASE SALESPDB;
  RECOVER PLUGGABLE DATABASE SALESPDB;
}
```

وبالوضع المدار: Protection group لـ `ORA01` مع خيار نشر الـ Plug-ins، ثم *Application backup policy* لـ Oracle: Backup كامل يومي، وArchive logs كل 15 دقيقة، وRetention 14 يوماً، والهدف `HARD-REPO-01`، ثم Backup Copy Job بوضع Immediate إلى Object Storage. ونقيس RPO الـ Logs الفعلي من إحصائيات الـ Policy.

```text
Policy ORA-POLICY   ORA01   Full: Success 01:12   Logs: every 15 min, last 09:45   (representative)
```

#### الأخطاء الشائعة

- الظن أن الـ Plug-in يغني عن الـ DBA؛ الاستعادة الفعلية تتم بأدوات القاعدة ومعرفتها.
- حماية القاعدة بـ Backup صورة وبـ Plug-in معاً بإعدادات Logs متضاربة، فتنكسر سلسلة الـ Archive logs أو تُحذف قبل نسخها.
- ترقية الـ Backup Server وترك الـ Plug-ins بإصدار قديم غير مدعوم.
- فتح الـ Ports إلى الـ Backup Server فقط ونسيان أن البيانات تذهب مباشرة إلى الـ Repository على 6162.
- محاولة إدارة Db2 أو MaxDB مركزياً؛ هما بالوضع المستقل فقط.

#### استكشاف الأعطال

- **RMAN يفشل في تخصيص القناة:** أعد تشغيل أداة الإعداد وتحقق من مسار المكتبة في إعدادات القناة، ومن أن المستخدم `oracle` يملك صلاحية تشغيل الـ Plug-in.
- **الـ Plug-in لا يصل إلى الـ Repository:** افحص الاتصال على 6162 ونطاق نقل البيانات من Server القاعدة إلى الـ Repository، والـ Firewall بينهما.
- **الـ Policy المدارة لا تظهر الـ Server:** هل نجح Rescan للـ Protection group؟ هل خيار نشر الـ Plug-ins مفعل؟
- **فشل الاستعادة إلى Server آخر:** يجب أن يكون الـ Server الجديد بنفس التوزيعة، وأن يُثبت عليه الـ Plug-in، وأن تُحدد بيانات الاعتماد أو Recovery token للوصول إلى Backups الـ Server الأصلي.
- **السجلات:** راجع سجلات الـ Plug-in على Server القاعدة وسجلات الـ Policy على الـ Backup Server، وأرسلهما معاً للدعم.

#### نقاط مهمة للامتحان

- الإضافات المؤسسية: **Oracle RMAN**، و**SAP HANA**، و**SAP on Oracle**، و**Microsoft SQL Server**، و**IBM Db2**، و**SAP MaxDB**.
- إدارة مركزية بـ **Protection group** و**Application backup policy** لـ Oracle RMAN وSAP HANA وSAP on Oracle وSQL Server؛ وDb2 وMaxDB **مستقلة فقط**.
- البيانات من Server القاعدة **مباشرة** إلى الـ Repository على **6162**، والتحكم مع الـ Backup Server على **10006**.
- Backups الـ Plug-ins تُنسخ بـ **Backup Copy Job** وتُستعاد بأدوات التطبيق أو بـ **Veeam Explorer**.
- RMAN يرى الـ Plug-in كجهاز **SBT_TAPE**، وSAP HANA عبر **backint**.

#### أسئلة مراجعة

1. ما الفرق بين الوضع Standalone والوضع Managed لـ Plug-in Oracle؟
   <details><summary>الإجابة</summary>في Standalone يثبت الـ DBA الـ Plug-in ويعده بأداة الإعداد ويجدول RMAN بنفسه. في Managed يكتشف VBR الـ Server عبر Protection group وينشر الـ Plug-in، وتحدد Application backup policy الجدول والـ Retention والـ Logs، مع إحصائيات مركزية.</details>
2. أي إضافتين لا تُداران من VBR؟
   <details><summary>الإجابة</summary>Veeam Plug-in for IBM Db2 وVeeam Plug-in for SAP MaxDB؛ تعملان بالوضع المستقل فقط.</details>
3. فريق الشبكات فتح الـ Port 10006 بين Server SAP HANA والـ Backup Server فقط، والـ Backups تفشل. لماذا؟
   <details><summary>الإجابة</summary>لأن البيانات تذهب مباشرة من Server القاعدة إلى الـ Data Mover في الـ Repository على 6162 (ونطاق نقل البيانات)، فيجب فتحها بين HANA Server والـ Repository أيضاً.</details>
4. كيف تجعل Backups الـ Plug-in محمية من الـ Ransomware وخارج الموقع؟
   <details><summary>الإجابة</summary>اكتبها إلى Hardened Repository أو Repository بـ Object Lock، وانسخها بـ Backup Copy Job (Immediate copy) إلى موقع آخر أو Object Storage Immutable.</details>
5. لماذا قد تختار Plug-in لقاعدة Oracle بدل Backup صورة مع AAP؟
   <details><summary>الإجابة</summary>لأن الـ DBA يحتاج تحكم RMAN الكامل: Backup متكرر للـ Archive logs، واستعادة PDB أو Tablespace إلى نقطة زمنية، وتكامل مع إجراءاته، خاصة للقواعد الكبيرة أو على منصات فعلية مثل AIX وSolaris، مع بقاء البيانات في مخازن Veeam.</details>
6. ما الأدوات المتاحة لاستعادة Backup صُنع بـ Plug-in SAP HANA؟
   <details><summary>الإجابة</summary>أدوات SAP HANA نفسها (HANA Studio أو Cockpit عبر backint)، أو Veeam Explorer for SAP HANA من VBR.</details>

#### اللابات وبنك الأسئلة

- [Lab 03-05: Veeam Plug-in for Oracle RMAN in Standalone Mode](../../../veeam/03-backup-jobs-and-agents/labs/vbr-lab-03-05-oracle-rman-plugin-standalone/README.md) — المستوى الأساسي.
- [Lab 03-06: Managed Veeam Plug-ins — Protection Group Deployment and Application Backup Policy](../../../veeam/03-backup-jobs-and-agents/labs/vbr-lab-03-06-managed-plugin-policy-and-backup-copy/README.md) — المستوى المتوسط.
- [Lab 04-03: Oracle Recovery Drill — Restore to a New Server from Veeam Plug-in Backups](../../../veeam/04-restore-and-recovery-verification/labs/vbr-lab-04-03-oracle-recovery-drill/README.md) — المستوى المتقدم.
- الوحدة النظرية: [وحدة 03: Backup Jobs and Agents](../../../veeam/03-backup-jobs-and-agents/README.md) (القسم 9).
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/veeam-vmce-plus/1.13.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).
