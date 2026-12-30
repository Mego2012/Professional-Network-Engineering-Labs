## الفصل 4 — قابلية الاستعادة والأمان ومكافحة البرمجيات الخبيثة (Recoverability, security and malware detection)

في الهجمات الحديثة لا يبدأ المهاجم بتشفير الإنتاج؛ يبدأ بالبحث عن الـ Backup Server وحذف الـ Backups، ثم يشفر، ثم يطلب الفدية وهو يعلم أنك لا تملك طريق عودة. لذلك صار الأمان جزءاً من تصميم الـ Backup لا ملحقاً به. يتناول هذا الفصل ثلاثة موضوعات مترابطة. الموضوع 1.9 يضمن أن النسخة **موجودة وسليمة**: المخازن غير القابلة للتعديل (Hardened Repository وObject Lock) والتحقق الآلي بـ SureBackup. والموضوع 1.10 يحمي **البنية نفسها**: الأدوار والصلاحيات، والـ MFA، وموافقة الشخصين، والتشفير ومفاتيحه، وعزل الهوية، وأداة Security & Compliance Analyzer. والموضوع 1.11 يكشف **الإصابة** ويعالجها: طرق كشف الـ Malware في v13، وحالات Suspicious وInfected وClean، والبحث عن آخر نقطة نظيفة، والاستعادة الآمنة.

البيئة المرجعية: `VBR01` (أو الجهاز البرمجي `vbr01`)، والـ Hardened Repository `HARD-REPO-01` بالعنوان `10.0.100.70`، ومخزن Object Storage متوافق مع S3 للمختبر، وVirtual Lab على `HV01`. المخرجات تمثيلية.

<a id="topic-1.9"></a>
### 1.9 ضمان قابلية الاستعادة بـ SureBackup والمخازن غير القابلة للتعديل (Ensure backup recoverability by leveraging SureBackup and immutable repositories)

#### الشرح

قابلية الاستعادة لها شرطان: أن تبقى النسخة **موجودة دون عبث** حتى تحتاجها، وأن تكون **صالحة للتشغيل** حين تستعيدها. الشرط الأول تحققه الـ **Immutability**، والثاني يحققه **SureBackup**. وهذان هما الرقمان الأخيران في قاعدة 3-2-1-1-0.

**الـ Hardened Repository (Linux).** Server Linux يجعل Veeam ملفات الـ Backup عليه **غير قابلة للتعديل أو الحذف** لعدد أيام تحدده، حتى على Veeam نفسه وعلى مسؤول الـ Backup. تعمل الآلية بخدمتين: **Veeam Data Mover / Transport Service** (`veeamtransport`) تعمل بمستخدم غير مميز (Non-root) على الـ Port 6162 وتتلقى مدة الـ Immutability من الـ Backup Server، و**Veeam Immutability Service** (`veeamimmureposvc`) تعمل بصلاحية Root وتفحص الملفات كل 20 دقيقة وتضبط علامة Immutable في نظام الملفات أو تزيلها. وتكتشف الخدمة أيضاً **تلاعب الوقت (Timeshift detection)** لأن الـ Immutability مبنية على الساعة. ومتطلبات التصميم:

| المتطلب | السبب |
|---|---|
| **XFS** مع `reflink=1,crc=1` | Fast Clone للـ Synthetic fulls؛ أساسي للـ Hardened Repository |
| **Single-use credentials** | تُستخدم مرة واحدة عبر SSH لنشر الـ Data Mover ثم تُنسى، فلا يحمل الـ Backup Server أي كلمة مرور للـ Repository |
| مستخدم Non-root بلا sudo بعد النشر | الـ Data Mover لا يستطيع إزالة الـ Immutability |
| تعطيل SSH بعد النشر | يزيل طريق الدخول عن بعد |
| سلاسل بـ **Full دوري** (Synthetic أو Active) | الملفات المقفلة لا تُدمج، فـ Forever forward وReverse incremental غير مدعومين |
| **Per-machine backup files** | مطلوب، وهو الافتراضي في المخازن الجديدة منذ v12 |
| NTP دقيق وتحكم بالوصول إلى الـ Console | الوقت أساس الـ Immutability، ومن يملك الـ Console أو الـ Hypervisor قد يتجاوزها |

وفي v13 يمكن نشر الـ Hardened Repository على **Veeam Infrastructure Appliance** المقوّى مسبقاً بـ Immutability من 7 إلى 9999 يوماً، بدلاً من بناء Linux يدوياً. ومن الإعدادات الحساسة المحمية بموافقة الشخصين: تعطيل الـ Immutability أو تقليل مدتها.

**الـ Immutability في Object Storage.** في Amazon S3 والمخازن المتوافقة معه تُستخدم **S3 Object Lock** (يجب إنشاء الـ Bucket مع Object Lock والـ Versioning **قبل** إضافته)، وفي Azure Blob تُستخدم Immutability على مستوى الإصدار. ولتقليل طلبات الـ API يمدد Veeam القفل على دفعات (Block generation)، فقد تبقى الكائنات مقفلة أياماً أكثر من المدة المضبوطة: فترة الـ Block generation الافتراضية **10 أيام** لمعظم المخازن، و**30 يوماً** لـ Amazon S3 وIBM Cloud وGoogle Cloud و11:11 Systems وVeeam Data Cloud Vault على AWS؛ احسب ذلك في السعة والتكلفة. ويمكن أن تكون الـ Immutability على مخزن Object مباشر أو على **Capacity Tier** في SOBR.

**ما لا تحميه الـ Immutability:** من يملك Root على الـ Repository (عبر الـ Console أو iLO أو iDRAC، أو مسؤول الـ Hypervisor إن كان الـ Repository افتراضياً)، وتدمير الـ Hardware، والنسخة التي كانت مصابة أصلاً عند كتابتها. ولهذا يأتي الرقم **0**.

**SureBackup.** Job للتحقق الآلي من الاستعادة، ويعمل في v13 بوضعين:

| الوضع | ماذا يفعل | ما يحتاجه |
|---|---|---|
| **Full recoverability testing** | يقلع الـ VMs من الـ Backup مباشرة في بيئة معزولة ويجري اختبارات على التطبيقات الحية | **Virtual lab** و**Application group** (اختياري) و**Linked jobs** |
| **Backup verification and content scan only** | يتحقق من سلامة الملفات (CRC) ويفحص المحتوى بحثاً عن Malware أو بيانات غير مرغوبة، دون إقلاع | لا Virtual lab ولا Application group |

مكونات الوضع الكامل: **Virtual lab** على Host (Switches معزولة) مع **Proxy appliance** يقف بين الإنتاج والشبكة المعزولة ويترجم العناوين؛ و**Masquerade network** تجعل كل Subnet معزول يظهر للـ Backup Server بعنوان بديل (مثل `10.199.100.0/24` بدل `10.0.100.0/24`) عبر Static route إلى الـ Proxy appliance؛ و**Application group** للـ VMs التي يجب أن تعمل أولاً (DC وDNS قبل Server التطبيق) وتبقى تعمل طوال الـ Job؛ و**الاختبارات**: Heartbeat، وPing، وApplication scripts (اختبار Ports مثل 53 و389 و1433 و80)، وفحص سلامة النقطة، وفحص الـ Malware. وافتراضياً تُختبر ثلاث VMs في الوقت نفسه ويمكن زيادة العدد. وإن لم يجد الـ Job نقطة صالحة لإحدى VMs الـ Application group يفشل كله، أما فشل VM مُتحقق منها فلا يوقف الباقي.

```mermaid
flowchart LR
    VBR["VBR01 10.0.100.40<br/>route 10.199.100.0/24 → 10.0.100.60"] --> PA
    subgraph VLAB["Virtual lab على HV01"]
        PA["Proxy appliance<br/>جهة الإنتاج 10.0.100.60<br/>جهة العزل 10.0.100.1"]
        DCI["DC01 (Application group)<br/>10.0.100.10 = 10.199.100.10"]
        APP["APP01 (Verified)<br/>10.0.100.51"]
        PA --- DCI
        PA --- APP
    end
```

#### مثال عملي

نضيف Hardened Repository على Ubuntu ثم Job تحقق يومي. على الـ Server الجديد `HARD-REPO-01` (من الـ Console، لا عن بعد):

```bash
# تهيئة القرص بـ XFS مع reflink (الأقراص في المختبر فقط)
sudo mkfs.xfs -b size=4096 -m reflink=1,crc=1 /dev/sdb
sudo mkdir -p /mnt/veeam && echo '/dev/sdb /mnt/veeam xfs defaults 0 0' | sudo tee -a /etc/fstab
sudo mount -a
sudo useradd -m veeamrepo && sudo passwd veeamrepo     # كلمة المرور تُكتب تفاعلياً
sudo chown veeamrepo:veeamrepo /mnt/veeam && sudo chmod 700 /mnt/veeam
sudo usermod -aG sudo veeamrepo                        # مؤقتاً للنشر فقط
```

ثم في VBR: *Backup Infrastructure → Add Repository → Direct attached storage → Linux (Hardened Repository)*، مع **Single-use credentials** للمستخدم `veeamrepo`، والمسار `/mnt/veeam`، و*Use fast cloning on XFS volumes*، و*Make recent backups immutable for* 14 يوماً. بعد النجاح نعود إلى الـ Server:

```bash
sudo deluser veeamrepo sudo
sudo systemctl disable --now ssh
lsattr -R /mnt/veeam | grep -- '-i-' | head -3   # الملفات Immutable تحمل العلامة i
```

ونجرب الحذف من الـ Console: *Delete from disk* على الـ Backup يُرفض مع رسالة أن الملفات Immutable حتى تاريخ محدد. وأخيراً SureBackup Job بوضع Full recoverability: Virtual lab `VLAB-HV01`، وApplication group فيها `DC01` بدور DNS وDomain Controller، وLinked job `BJ-HV-DAILY` مع اختبار الـ Port 1433 لـ `SQL01`، وجدول بعد انتهاء الـ Backup.

```text
SureBackup SB-DAILY   Success   (representative)
DC01   Heartbeat OK  Ping OK  Script DNS:53 OK  LDAP:389 OK
SQL01  Heartbeat OK  Ping OK  Script TCP:1433 OK   Backup validation OK   Malware scan: Clean
```

#### الأخطاء الشائعة

- إبقاء SSH مفعلاً وصلاحية sudo للمستخدم بعد النشر، فيصبح الـ Hardened Repository «Hardened» بالاسم فقط.
- استخدام Forever forward incremental مع Repository Immutable، فيفشل الـ Job أو لا يطبق الـ Immutability كما تتوقع.
- إضافة Bucket لم يُنشأ مع Object Lock ثم محاولة تفعيل الـ Immutability؛ لا يمكن تفعيل Object Lock لاحقاً على كل المزودين بالطريقة نفسها، فخطط له من البداية.
- تشغيل الـ Hardened Repository كـ VM على Hypervisor يديره الفريق نفسه بالحساب نفسه؛ من يملك الـ Hypervisor يملك القرص.
- SureBackup بلا Application group لـ Server يحتاج AD، فيفشل الاختبار ويُتجاهل التنبيه مع الوقت.

#### استكشاف الأعطال

- **فشل إضافة الـ Hardened Repository:** هل SSH مفعل مؤقتاً؟ هل المستخدم في sudo أثناء النشر؟ هل XFS مهيأ بـ reflink (`xfs_info /mnt/veeam | grep reflink`)؟
- **الـ Immutability لا تُطبق:** تحقق من خدمة `veeamimmureposvc`، ومن الساعة وNTP، ومن أن الـ Job يستخدم سلسلة متوافقة.
- **Object Lock: الـ Repository يرفض الإعداد:** تأكد من Versioning وObject Lock على الـ Bucket، ومن صلاحيات المفتاح المستخدم.
- **SureBackup: الـ VM تقلع لكن الـ Ping يفشل:** Static route من الـ Backup Server إلى الـ Masquerade network غير موجود، أو الـ Proxy appliance بلا عنوان صحيح، أو Firewall الـ Guest يمنع ICMP.
- **SureBackup: انتهى الوقت قبل جاهزية الـ VM:** زد Timeout الإقلاع (Maximum allowed boot time) للـ Servers الكبيرة.

#### نقاط مهمة للامتحان

- الـ Hardened Repository: **XFS reflink**، و**Single-use credentials**، ومستخدم **Non-root**، والـ Immutability **بالأيام**، والسلسلة بـ **Full دوري**.
- خدمة **Veeam Immutability Service** تعمل بـ Root وتضبط العلامة، والـ **Data Mover** يعمل Non-root على **6162**.
- **S3 Object Lock** يُفعّل على الـ Bucket **قبل** إضافته، والقفل قد يمتد أياماً إضافية بسبب Block generation (**10 أيام** افتراضياً لمعظم المخازن و**30 يوماً** لـ Amazon S3 وبعض المزودين).
- SureBackup بوضعين: **Full recoverability testing** (Virtual lab وApplication group وLinked jobs) و**Backup verification and content scan only** (بلا Virtual lab).
- الـ **Masquerade network** والـ **Proxy appliance** يسمحان بالوصول إلى الـ VMs المعزولة دون تعارض العناوين.

#### أسئلة مراجعة

1. لماذا تُستخدم Single-use credentials عند إضافة Hardened Repository؟
   <details><summary>الإجابة</summary>لأنها تُستخدم مرة واحدة لنشر الـ Data Mover ثم لا تُحفظ في قاعدة إعدادات VBR. فإن اختُرق الـ Backup Server لا يجد المهاجم كلمة مرور يدخل بها إلى الـ Repository.</details>
2. مسؤول Backup مخترق ضغط Delete from disk على Backup في Hardened Repository مضبوط على 14 يوماً. ماذا يحدث؟
   <details><summary>الإجابة</summary>تُرفض العملية للملفات التي لم تنتهِ مدة الـ Immutability الخاصة بها، وتبقى حتى تنقضي المدة. وإن كانت Four-eyes authorization مفعلة فإن الطلب نفسه يحتاج موافقة ثانية أصلاً.</details>
3. ما الفرق بين وضعي SureBackup في v13؟
   <details><summary>الإجابة</summary>Full recoverability testing يقلع الـ VMs في Virtual lab ويختبر التطبيقات (Heartbeat وPing وScripts) إضافة إلى الفحوص. Backup verification and content scan only يتحقق من سلامة الملفات ويفحص المحتوى دون إقلاع، فلا يحتاج Virtual lab أو Application group.</details>
4. لماذا يحتاج SureBackup إلى Application group لـ SQL Server مرتبط بـ AD؟
   <details><summary>الإجابة</summary>لأن الـ Server يحتاج DC وDNS ليقلع وتعمل خدماته ومصادقته. الـ Application group تشغل DC وDNS أولاً في البيئة المعزولة وتبقيهما يعملان أثناء اختبار الـ SQL.</details>
5. الـ Backup Server لا يستطيع Ping الـ VM داخل الـ Virtual lab مع أن الـ Heartbeat ناجح. ما أول ما تفحصه؟
   <details><summary>الإجابة</summary>الـ Static route على الـ Backup Server نحو الـ Masquerade network عبر عنوان الـ Proxy appliance في جهة الإنتاج، ثم إعدادات الـ Proxy appliance، ثم Firewall الـ Guest.</details>
6. ما الذي لا تحميه الـ Immutability؟
   <details><summary>الإجابة</summary>من يملك Root على الـ Repository عبر الـ Console أو إدارة الـ Hardware أو الـ Hypervisor، والتدمير المادي، والنسخة المصابة أصلاً لحظة كتابتها، والتلاعب بالوقت إن لم تُكتشف. لذلك تُجمع مع نسخة أخرى خارج الموقع والتحقق وكشف الـ Malware.</details>

#### اللابات وبنك الأسئلة

- [Lab 04-02: Restore Basics — Content Scan SureBackup Job](../../../veeam/04-restore-and-recovery-verification/labs/vbr-lab-04-02-restore-basics-content-scan-and-enterprise-manager/README.md) — المستوى الأساسي.
- [Lab 04-01: Restore Operations, Secure Restore and SureBackup Verification on Hyper-V](../../../veeam/04-restore-and-recovery-verification/labs/vbr-lab-04-01-restore-and-surebackup/README.md) — المستوى المتوسط.
- [Lab 02-03: Scale-Out Backup Repository with an Object Lock Capacity Tier on MinIO](../../../veeam/02-repositories-and-immutability/labs/vbr-lab-02-03-sobr-object-lock-capacity-tier/README.md) — المستوى المتوسط.
- [Lab 02-01: Hardened Linux Repository with XFS Reflink, Single-Use Credentials and Immutability](../../../veeam/02-repositories-and-immutability/labs/vbr-lab-02-01-hardened-linux-repository/README.md) — المستوى المتقدم.
- الوحدتان النظريتان: [وحدة 02](../../../veeam/02-repositories-and-immutability/README.md) و[وحدة 04](../../../veeam/04-restore-and-recovery-verification/README.md).
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/veeam-vmce-plus/1.9.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).

<a id="topic-1.10"></a>
### 1.10 مفاهيم الأمان في Veeam وتطبيقها في المنتج (Describe Veeam security concepts and how to implement within the product)

#### الشرح

**افترض الاختراق (Assume breach).** تصمم Veeam الأمان على افتراض أن المهاجم سيصل يوماً إلى الشبكة وربما إلى حساب مسؤول. السؤال إذن: كم طبقة يجب أن يكسر حتى يدمر قدرتك على الاستعادة؟ ويمكن ترتيب الضوابط في خمس طبقات:

| الطبقة | الضوابط في VBR |
|---|---|
| **الهوية والوصول** | الـ Backup Server خارج الـ Domain الإنتاجي (Workgroup أو Domain إداري)، و**الأدوار**، و**الـ MFA**، و**Auto log-off**، و**SAML** للدخول الموحد، و**Four-eyes authorization** |
| **البنية** | الجهاز البرمجي المقوى، و**Backup infrastructure lockdown**، والحسابات المنفصلة لكل وظيفة في **Credentials Manager**، وأقل صلاحية |
| **البيانات** | **التشفير** (Job وحركة الشبكة وConfiguration Backup) بكلمات مرور أو **KMS**، و**الـ Immutability** |
| **الكشف** | **Malware detection**، والأحداث إلى **Syslog** وSIEM، وإنذارات Veeam ONE |
| **الامتثال والمراجعة** | **Security & Compliance Analyzer**، وسجلات التدقيق، والتقارير |

**الأدوار (Roles).** الأدوار الافتراضية في v13:

| الدور | الصلاحيات |
|---|---|
| **Backup Administrator** | كل العمليات الإدارية |
| **Security Administrator** | إدارة سجلات الاعتماد، وإدارة Security & Compliance Analyzer، والموافقة على طلبات Four-eyes |
| **Incident API Operator** | طلبات REST API لإدارة أحداث الـ Malware فقط، بلا وصول إلى الـ Console (ويُعطل له الـ MFA لأنه حساب خدمة) |
| **Restore Operator** | الاستعادة من الـ Backups والـ Replicas والكتابة فوق الموجود وMigrate بعد Instant Recovery؛ دور حساس لأنه يستطيع استعادة محتوى خبيث |
| **Backup Operator** | تشغيل الـ Jobs الموجودة وإيقافها، وتصدير الـ Backups ونسخها، وإنشاء VeeamZIP |
| **Backup Viewer** | قراءة فقط |
| **Tape Operator** | عمليات الـ Tape |

ويتيح v13 **أدواراً مخصصة (Custom roles)** بنطاقات دقيقة (Inventory وRepositories وManaged servers وأهداف الاستعادة وصلاحيات الاستعادة) لتطبيق مبدأ أقل صلاحية. ويمكن جمع أكثر من دور لمستخدم واحد.

**الـ MFA وFour-eyes.** الـ MFA بتطبيق مصادقة (TOTP) لمستخدمي الـ Console والـ Web UI، مع استثناء حسابات الخدمة الضيقة المخصصة للأتمتة. و**Four-eyes authorization** (تحتاج مسؤولَين على الأقل) تفرض موافقة Backup Administrator أو Security Administrator آخر على عمليات منها: حذف ملفات الـ Backup أو الـ Snapshots، وحذف معلومات الـ Backups غير المتاحة، وإزالة Repositories، وإضافة المستخدمين والمجموعات أو تعديلهم أو حذفهم، وتفعيل الـ MFA أو تعطيله أو إعادة تعيينه، وتفعيل Auto log-off أو تعديله أو تعطيله، وبعض عمليات Cloud Connect، و**تعطيل الـ Immutability أو تقليل مدتها**. الطلب غير المعالج يُرفض تلقائياً بعد **7 أيام** افتراضياً، وصاحب الطلب لا يستطيع إلا رفض طلبه هو، وعمليات الحذف المحمية تُمنع من PowerShell والـ REST API وEnterprise Manager لأنها لا تمر بآلية الموافقة. وتنبه Veeam إلى أنها لا تحمي إذا اختُرق الـ Backup Server نفسه، فهي طبقة لا حل كامل.

**التشفير وإدارة المفاتيح.** AES-256 على مستوى الـ Job، مع **تلميح** لكلمة المرور. ويمكن بدلاً من كلمات المرور استخدام **مفاتيح KMS** يديرها ويدوّرها KMS Server خارجي، وتدعمها Jobs الـ Backup والـ Backup Copy والـ Agents المدارة وPolicies الـ Plug-ins وFile backup وTransaction log وVeeamZIP. ولحماية كلمات المرور من الضياع يقدم Enterprise Manager **Password loss protection** (الموضوع 1.15). وتشفير **Configuration Backup** ضروري: بدونه لا يحمل الملف كلمات المرور المحفوظة.

**Security & Compliance Analyzer.** قائمة فحص مدمجة لأفضل الممارسات: هل الـ MFA مفعلة؟ هل يوجد Repository Immutable؟ هل Configuration Backup مشفر؟ هل خدمات Windows غير اللازمة معطلة؟ شغّله بعد كل تغيير وجدوله دورياً، واستثنِ بنداً فقط بقرار موثق.

**عزل الهوية والشبكة.** لا تضم الـ Backup Server إلى الـ Domain الإنتاجي؛ ضع مكونات الـ Backup في شبكة إدارة مستقلة مع قواعد Firewall مبنية على قائمة **Used Ports**؛ وقيّد الوصول إلى RDP وSSH وإدارة الـ Hardware؛ وافصل حساب الـ Hosts عن حساب الـ Guests عن حساب الـ NAS.

```mermaid
flowchart TB
    ATT["مهاجم بحساب Domain Admin إنتاجي"] -->|"لا ثقة"| VBR["Backup Server<br/>خارج الـ Domain + MFA"]
    ATT2["مهاجم سرق كلمة مرور مسؤول الـ Backup"] --> MFA{"MFA"}
    MFA -->|"تجاوزها"| FE{"Four-eyes<br/>لحذف الـ Backups"}
    FE -->|"رُفض"| STOP["لا حذف"]
    FE -->|"وُوفق خطأً"| IMM[("Immutability<br/>تمنع الحذف")]
```

#### مثال عملي

نطبق خط أساس أمني على `VBR01` بعد التثبيت. من الـ Console: *Users and Roles* → إنشاء `vbradmin1` و`vbradmin2` بدور Backup Administrator، و`secadmin` بدور Security Administrator، وحساب `svc-automation` بدور مخصص لتشغيل Jobs محددة؛ ثم تفعيل *Require multi-factor authentication* واستثناء `svc-automation`؛ ثم *Enable four-eyes authorization*؛ ثم *Auto log-off* بعد 15 دقيقة. وبعدها:

```powershell
Connect-VBRServer -Server 'vbr01.corp.example.com' -Credential (Get-Credential)
# مفتاح تشفير جديد بكلمة مرور من المستخدم لا من النص
$pw = Read-Host -AsSecureString -Prompt 'New encryption password'
Add-VBREncryptionKey -Password $pw -Description 'Jobs 2026 - stored in vault entry VBR-ENC-2026'
Get-VBREncryptionKey | Select-Object Description, ModificationDateUtc
# جدولة Configuration Backup مشفر إلى Repository غير محلي
$cfgRepo = Get-VBRBackupRepository -Name 'HARD-REPO-01'
Set-VBRConfigurationBackupJob -Repository $cfgRepo -EnableEncryption -EncryptionKey (Get-VBREncryptionKey | Select-Object -First 1)
```

ثم نشغّل Security & Compliance Analyzer ونعالج كل بند أحمر، ونرسل الأحداث إلى Syslog الخاص بفريق الأمن.

```text
Security & Compliance Analyzer   (representative)
MFA is enabled for all users ........................ Passed
Immutable or offline backups exist .................. Passed
Configuration backup is encrypted ................... Passed
Backup server is not a domain member ................ Passed
Remote Desktop Service is disabled .................. Not implemented
```

#### الأخطاء الشائعة

- منح الجميع دور Backup Administrator «للتبسيط»، فيضيع مبدأ أقل صلاحية وتفقد Four-eyes معناها.
- تفعيل الـ MFA لحسابات الأتمتة فتتعطل الـ Scripts، ثم تعطيل الـ MFA للجميع بدلاً من استثناء حساب واحد ضيق الصلاحية.
- تفعيل Four-eyes مع مسؤول واحد فقط؛ تحتاج مسؤولَين على الأقل.
- Configuration Backup غير مشفر، فيضطر الفريق يوم الكارثة إلى إعادة إدخال كل كلمات المرور.
- ضم الـ Backup Server إلى الـ Domain الإنتاجي لتسهيل الدخول بحسابات الموظفين.

#### استكشاف الأعطال

- **مستخدم فقد تطبيق المصادقة:** مسؤول آخر يعيد تعيين الـ MFA له (وتحتاج العملية موافقة ثانية إن كانت Four-eyes مفعلة).
- **طلب Four-eyes معلق ولا أحد يراه:** تأكد من إعداد الإشعارات البريدية العامة، فالمستلمون فيها يتلقون الطلبات.
- **Script أتمتة يفشل بعد تفعيل الـ MFA:** استثنِ حساب الخدمة من الـ MFA وقيد دوره، أو استخدم REST API بحساب مخصص.
- **بند Analyzer يبقى أحمر بعد الإصلاح:** أعد تشغيل الفحص، فبعض البنود تتطلب إعادة تشغيل خدمة أو انتظار الجدولة.
- **Restore Operator استعاد ملفات أضرت الـ Server:** راجع سجل التدقيق، وقيد الدور بنطاق أضيق، واستخدم Secure Restore.

#### نقاط مهمة للامتحان

- الأدوار الافتراضية: **Backup Administrator** و**Security Administrator** و**Incident API Operator** و**Restore Operator** و**Backup Operator** و**Backup Viewer** و**Tape Operator**، مع **Custom roles** في v13.
- **Four-eyes** تتطلب موافقة **Backup Administrator أو Security Administrator** ثانٍ على حذف الـ Backups وإزالة المخازن وتغيير المستخدمين والـ MFA و**تقليل الـ Immutability**.
- التشفير **AES-256**، وبديل كلمات المرور **مفاتيح KMS**، وConfiguration Backup **يجب** أن يُشفر ليحمل كلمات المرور.
- **Security & Compliance Analyzer** يفحص أفضل الممارسات، ويديره Security Administrator.
- الـ Backup Server **خارج الـ Domain الإنتاجي** مع MFA وحسابات منفصلة لكل وظيفة.

#### أسئلة مراجعة

1. أي دور تعطيه لحساب أداة EDR ترسل أحداث الإصابة إلى VBR؟
   <details><summary>الإجابة</summary>Incident API Operator: يسمح بطلبات REST API لإدارة أحداث الـ Malware فقط، بلا وصول إلى الـ Console، ويُعطل له الـ MFA لأنه حساب خدمة.</details>
2. ما العمليات التي تحميها Four-eyes authorization؟ اذكر أربعاً.
   <details><summary>الإجابة</summary>حذف ملفات الـ Backup أو الـ Snapshots، وإزالة الـ Repositories، وإضافة المستخدمين أو المجموعات وتعديلهم وحذفهم، وتفعيل الـ MFA أو تعطيلها أو إعادة تعيينها، وتعطيل الـ Immutability أو تقليل مدتها على Linux أو Hardened Repository.</details>
3. لماذا يجب تشفير Configuration Backup؟
   <details><summary>الإجابة</summary>لأن الملف غير المشفر لا يتضمن كلمات المرور المحفوظة في Credentials Manager وكلمات مرور التشفير، فتضطر بعد الاستعادة إلى إدخالها كلها يدوياً، وقد لا تعرف بعضها.</details>
4. ما الفرق بين دور Backup Operator ودور Restore Operator؟
   <details><summary>الإجابة</summary>Backup Operator يشغل الـ Jobs الموجودة ويوقفها وينسخ الـ Backups ويصدرها وينشئ VeeamZIP، ولا يستعيد. Restore Operator يستعيد من الـ Backups والـ Replicas ويكتب فوق الموجود، وهو دور حساس يجب تقييده.</details>
5. ما ميزة مفاتيح KMS على كلمات مرور التشفير؟
   <details><summary>الإجابة</summary>تُدار وتُدوّر في KMS Server خارجي مبني على تشفير غير متماثل، فلا تعتمد على كلمات مرور يحفظها البشر وقد تضيع أو تُسرب، وتدعم مستويات تشفير متعددة في الـ Jobs والمخازن.</details>
6. هل تحمي Four-eyes authorization إذا اختُرق الـ Backup Server بصلاحيات النظام؟
   <details><summary>الإجابة</summary>لا؛ تنص Veeam على أنها لا تحمي البنية إذا اختُرق الـ Backup Server نفسه. لذلك تُجمع مع الـ Immutability وعزل الهوية والجهاز المقوى وبقية الطبقات.</details>

#### اللابات وبنك الأسئلة

- [Lab 01-01: Deploy a Veeam Backup Server and Register a Hyper-V Host with Least Privilege](../../../veeam/01-architecture-and-deployment/labs/vbr-lab-01-01-deploy-backup-server/README.md) — المستوى الأساسي.
- [Lab 06-01: Securing, Monitoring and Automating Veeam Backup & Replication](../../../veeam/06-security-monitoring-and-automation/labs/vbr-lab-06-01-security-monitoring-automation/README.md) — المستوى الأساسي.
- [Lab 01-03: Operate the Veeam Appliances — Lockdown and Security Officer Approvals](../../../veeam/01-architecture-and-deployment/labs/vbr-lab-01-03-appliance-operations-and-support/README.md) — المستوى المتوسط.
- [Lab 06-02: Enterprise Manager Operations — Password Loss Protection and Keyset Lifecycle](../../../veeam/06-security-monitoring-and-automation/labs/vbr-lab-06-02-enterprise-manager-keys-and-veeam-one-alerting/README.md) — المستوى المتوسط.
- [Lab 02-03: SOBR with an Object Lock Capacity Tier](../../../veeam/02-repositories-and-immutability/labs/vbr-lab-02-03-sobr-object-lock-capacity-tier/README.md) — المستوى المتوسط.
- [Lab 02-01: Hardened Linux Repository](../../../veeam/02-repositories-and-immutability/labs/vbr-lab-02-01-hardened-linux-repository/README.md) — المستوى المتقدم.
- [Lab 06-03: Ransomware and Lost-Key Incident Drill](../../../veeam/06-security-monitoring-and-automation/labs/vbr-lab-06-03-ransomware-and-key-loss-incident-drill/README.md) — المستوى المتقدم.
- الوحدة النظرية: [وحدة 06: Security, Monitoring and Automation](../../../veeam/06-security-monitoring-and-automation/README.md).
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/veeam-vmce-plus/1.10.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).

<a id="topic-1.11"></a>
### 1.11 إعداد كشف البرمجيات الخبيثة والمعالجة (Configure malware detection and explain how to remediate)

#### الشرح

**لماذا يكشف الـ Backup الـ Malware؟** لأن الـ Backup Server يرى كل Workload كل يوم، ويرى ما تغير فيه. فإذا ظهر فجأة أن نصف الملفات صارت مشفرة، أو أن آلاف الملفات غيرت امتدادها، أو ظهرت رسائل فدية، فهذه إشارة مبكرة قد تسبق اكتشاف فريق الأمن. والأهم: يوم الاستعادة تحتاج أن تعرف **آخر نقطة نظيفة** حتى لا تعيد الـ Malware إلى الإنتاج.

**من يدير الكشف؟** خدمة **Veeam Data Analyzer Service**. تعيد تشغيل نفسها يومياً عند منتصف الليل وتبدأ Session جديدة: تحدّث قوائم الملفات والامتدادات المشبوهة ومؤشرات الاختراق، وترسل بريداً بأحداث آخر 24 ساعة، وتبدأ الفحص حين تظهر بيانات جديدة.

**طرق الكشف في v13:**

| الطريقة | ماذا تفحص | ماذا تكشف | النتيجة |
|---|---|---|---|
| **File system activity analysis** | بيانات الفهرسة (Indexing) | ملفات وامتدادات مشبوهة معروفة، ومؤشرات اختراق (IoC)، وحذف ملفات بالجملة، وتغيير الامتدادات | **Suspicious** |
| **Inline entropy analysis** (Inline scan) | كتل البيانات أثناء الـ Backup | ملفات مشفرة، وLinks Onion، ورسائل فدية | **Suspicious** |
| **Signature-based: Veeam Threat Hunter** | نقاط الاستعادة | توقيعات الـ Malware، أثناء Scan Backup أو Secure Restore أو SureBackup | **Infected** |
| **Antivirus من طرف ثالث** | نقاط الاستعادة | حسب الـ Antivirus المثبت على الـ Mount Server وملف الإعداد XML | **Infected** |
| **YARA rules** | نقاط الاستعادة | قواعد مخصصة، أو البحث عن محتوى معين مثل بيانات حساسة | **Infected** |
| **Veeam Incident API** | أحداث من أنظمة أمنية خارجية (EDR/XDR) | ما يبلغ عنه النظام الخارجي | حدث Malware، ويمكن أن يطلق **Quick Backup** |

**الفحص الاستباقي بالتوقيعات.** من *Malware Detection → Signature Detection* تختار المحرك الافتراضي (Veeam Threat Hunter أو «Bring your own antivirus»)، ويمكن تفعيل *Perform signature-based scan when malware event appears*: فعند ظهور حدث Suspicious من التحليلين الأولين (تشفير الملفات، رسائل الفدية وLinks Onion، امتدادات معروفة، إعادة تسمية أو حذف بالجملة) تبدأ Session Scan Backup تلقائياً؛ فإن وجدت إصابة تصبح النقطة والـ Workload **Infected**، وإلا يُنشأ حدث **Informative**، ويمكن ضبط *Mark backup as clean if no threats are detected* لتعليمها نظيفة تلقائياً. وتنبيه: الأقراص المشفرة داخل الـ Guest لا تُركب فلا تُفحص.

**الحالات وانتشارها.** حين يُكتشف نشاط يُعلَّم الـ Workload ونقطة الاستعادة الأولى التي ظهر فيها بـ **Suspicious** أو **Infected**، و**كل النقاط اللاحقة** التي ينشئها الـ Job نفسه والـ Jobs التابعة (Backup Copy، Backup to Tape) تُعلَّم بالحالة نفسها حتى يُعلَّم الـ Workload **Clean**. والنقطة المعلّمة **لا تُحذف**؛ هي إشارة للمشغل. وتظهر الحالة في الـ Console والـ Web UI، ولا تظهر في الأدوات المستقلة مثل Veeam Agent for Windows إن استُعيد منها مباشرة. والصلاحية الكاملة على هذه الوظائف لـ **Backup Administrator**، وبقية الأدوار ترى الأحداث فقط.

**المعالجة (Remediation):**

1. **الفرز:** افتح *Malware Detection events*: ما الطريقة التي أطلقت الحدث؟ ما الملفات؟ هل هو إنذار كاذب (مثل أداة ضغط تغير امتدادات آلاف الملفات)؟
2. **الاحتواء:** أبلغ فريق الأمن، وافصل الـ Workload إن ثبتت الإصابة. ولا تحذف أي Backup.
3. **إيجاد آخر نقطة نظيفة:** **Scan Backup** بمحرك توقيعات أو YARA على نطاق من النقاط، بخيار البحث عن آخر نقطة نظيفة.
4. **الاستعادة الآمنة:** **Secure Restore** يفحص الأقراص على الـ Mount Server قبل الاستعادة؛ إن وجد إصابة تختار إيقاف الاستعادة أو المتابعة مع **تعطيل بطاقات الشبكة** للـ VM المستعادة (أو تخطي الملفات المصابة في استعادة الملفات). ويمكن الاستعادة إلى Virtual lab أو شبكة معزولة أولاً.
5. **الإغلاق:** بعد التحقق، علّم النقاط أو الـ Workload **Clean**، وعدّل الاستثناءات (Exclusions) إن كان الإنذار كاذباً، ووثق الحادثة.

```mermaid
flowchart TD
    A["Backup Job + Inline scan<br/>أو Indexing analysis"] -->|"نشاط مشبوه"| S["Workload والنقطة: Suspicious"]
    S -->|"Signature scan استباقي"| D{"إصابة؟"}
    D -- "نعم" --> I["Infected"]
    D -- "لا" --> C["Informative أو Clean تلقائياً"]
    I --> F["Scan Backup: آخر نقطة نظيفة"]
    F --> R["Secure Restore<br/>أو Instant Recovery إلى شبكة معزولة"]
    R --> M["علّم Clean بعد التحقق"]
    EXT["EDR عبر Incident API"] -->|"حدث + Quick Backup"| S
```

#### مثال عملي

نفعّل الكشف ثم نحاكي حادثة على `FS01` (بملفات مختبر فقط وبتصريح؛ لا تستخدم Malware حقيقية، ويكفي ملف EICAR لاختبار التوقيعات). الإعداد من *Malware Detection → Settings*: تفعيل Inline scan، وتحليل نشاط نظام الملفات مع الفهرسة في Job `BJ-FILES`، وفي *Signature Detection* اختيار Veeam Threat Hunter وتفعيل الفحص الاستباقي، وفي *Incident API* تفعيل Quick Backup عند الحدث الخارجي.

نحاكي: Script في المختبر يعيد تسمية 5000 ملف اختبار إلى امتداد غريب ويضع ملف EICAR، ثم نشغل الـ Backup. النتيجة: حدث Suspicious، ثم Scan تلقائي يعلّم النقطة Infected. نجد آخر نقطة نظيفة ونستعيد بأمان:

```powershell
# نقاط FS01 وحالتها (الأعمدة تمثيلية)
$b = Get-VBRBackup -Name 'BJ-FILES'
Get-VBRRestorePoint -Backup $b -Name 'FS01' | Sort-Object CreationTime -Descending |
  Select-Object -First 5 CreationTime, Type
# بعد تحديد النقطة النظيفة: استعادة الـ VM كاملة مع فحص آمن تُبدأ من المعالج
# Restore → Entire VM → Secure restore → Scan the restored machine for malware prior to performing the recovery
```

```text
Event          Workload  Method                       Status      (representative)
-----          --------  ------                       ------
2026-12-28     FS01      Mass file renaming           Suspicious
2026-12-28     FS01      Veeam Threat Hunter          Infected
Last clean restore point for FS01: 2026-12-27 22:04
```

#### الأخطاء الشائعة

- حذف النقاط Infected فور ظهورها؛ قد تحتاجها للتحقيق، والحذف قد يزيل آخر نسخة لملفات سليمة.
- الاستعادة إلى الإنتاج مباشرة من نقطة لم تُفحص بعد حادثة.
- ترك الإنذارات الكاذبة بلا استثناءات، فيتعلم الفريق تجاهل كل الإنذارات.
- تعليم الـ Workload Clean دون تحقيق، فتعود كل النقاط اللاحقة «نظيفة» في الظاهر.
- الاعتماد على Inline scan وحده؛ هو يكشف السلوك (تشفير) لا التوقيعات، والعكس صحيح للـ Threat Hunter.

#### استكشاف الأعطال

- **لا تظهر أي أحداث رغم المحاكاة:** هل الطريقة مفعلة في *Malware Detection*؟ هل الفهرسة مفعلة في الـ Job لتحليل نشاط نظام الملفات؟ هل الـ Workload من منصة مدعومة؟ هل انتهت Sessions الفحص السابقة (الـ Session الجديدة لا تبدأ قبل انتهاء السابقة)؟
- **Scan Backup ينتهي بـ Warning وأخطاء Mount:** الأقراص مشفرة داخل الـ Guest (BitLocker مثلاً) فلا تُركب؛ استثنها حسب إرشاد Veeam.
- **Secure Restore بالـ Antivirus يفشل:** هل الـ Antivirus مثبت على الـ Mount Server ومعرف في ملف XML الخاص بالتكامل؟ هل التعريفات محدثة؟
- **Incident API لا يطلق Quick Backup:** الـ Quick Backup مدعوم فقط لـ VMs على vSphere وHyper-V وللأجهزة بـ Veeam Agent لـ Windows وLinux.
- **لم يصل بريد الأحداث:** راجع إعدادات البريد العامة، فالتقرير اليومي يُرسل مع Session منتصف الليل.

#### نقاط مهمة للامتحان

- الكشف تديره **Veeam Data Analyzer Service** بـ Session يومية عند **منتصف الليل**.
- **File system activity analysis** و**Inline entropy analysis** تعطيان **Suspicious**؛ و**Threat Hunter** والـ **Antivirus** و**YARA** تعطي **Infected**.
- النقاط المعلمة **لا تُحذف**، وتنتقل الحالة إلى النقاط اللاحقة والنسخ التابعة حتى يُعلّم الـ Workload **Clean**.
- المعالجة: **Scan Backup** لإيجاد **آخر نقطة نظيفة** ثم **Secure Restore** (إيقاف، أو متابعة مع تعطيل الشبكة).
- **Incident API** يستقبل أحداث EDR/XDR ويمكن أن يطلق **Quick Backup**، والدور المناسب **Incident API Operator**.

#### أسئلة مراجعة

1. أي طريقتين تعطيان حالة Suspicious، ولماذا لا تعطيان Infected؟
   <details><summary>الإجابة</summary>File system activity analysis وInline entropy analysis. لأنهما تكشفان سلوكاً مشبوهاً (تشفير، إعادة تسمية بالجملة، رسائل فدية) لا توقيع Malware مؤكداً، فتحتاجان إلى فحص بالتوقيعات أو تحقيق للتأكيد.</details>
2. ماذا يحدث للنقاط التالية بعد تعليم نقطة Infected؟
   <details><summary>الإجابة</summary>تُعلَّم كل النقاط اللاحقة للـ Workload من الـ Job نفسه والـ Jobs التابعة مثل Backup Copy وBackup to Tape بالحالة نفسها، حتى يُعلّم الـ Workload Clean.</details>
3. وجد Secure Restore إصابة في VM تريد استعادتها بسرعة للتحقيق. ما الخيار الآمن؟
   <details><summary>الإجابة</summary>المتابعة مع تعطيل بطاقات الشبكة للـ VM المستعادة، أو الاستعادة إلى شبكة معزولة أو Virtual lab، ثم التحقيق والتنظيف قبل الربط بالإنتاج. والبديل إيقاف الاستعادة والرجوع إلى نقطة أقدم نظيفة.</details>
4. كيف تجد آخر نقطة نظيفة لـ VM لديها 30 نقطة؟
   <details><summary>الإجابة</summary>بتشغيل Scan Backup بمحرك توقيعات (Threat Hunter أو Antivirus) أو YARA على نطاق النقاط مع خيار إيجاد آخر نقطة نظيفة، فيفحص النقاط ويحدد أحدثها بلا إصابة.</details>
5. نظام EDR اكتشف نشاطاً على Server وأرسل حدثاً عبر Incident API. ما الذي يمكن أن يفعله VBR تلقائياً؟
   <details><summary>الإجابة</summary>ينشئ حدث Malware ويعلّم الـ Workload، وإن كان خيار Quick Backup مفعلاً يأخذ Backup سريعاً للـ Server (إن كان VM على vSphere أو Hyper-V أو جهازاً بـ Veeam Agent لـ Windows أو Linux) لحفظ حالة حديثة للتحقيق.</details>
6. لماذا قد ينتهي Scan Backup بتحذير لـ Server يستخدم BitLocker داخل الـ Guest؟
   <details><summary>الإجابة</summary>لأن الأقراص المشفرة داخل الـ Guest لا يمكن تركيبها على الـ Mount Server، فلا تُفحص، وتظهر أخطاء Mount في السجل ولا يُنشأ حدث. الحل استثناء هذه الـ Workloads من الفحص بالتوقيعات أو فحصها بطريقة أخرى.</details>

#### اللابات وبنك الأسئلة

- [Lab 06-01: Securing, Monitoring and Automating Veeam Backup & Replication](../../../veeam/06-security-monitoring-and-automation/labs/vbr-lab-06-01-security-monitoring-automation/README.md) — المستوى الأساسي.
- [Lab 04-01: Restore Operations, Secure Restore and SureBackup Verification on Hyper-V](../../../veeam/04-restore-and-recovery-verification/labs/vbr-lab-04-01-restore-and-surebackup/README.md) — المستوى المتوسط.
- [Lab 06-03: Ransomware and Lost-Key Incident Drill — Malware Detection Triage, Last Clean Point, Secure Restore](../../../veeam/06-security-monitoring-and-automation/labs/vbr-lab-06-03-ransomware-and-key-loss-incident-drill/README.md) — المستوى المتقدم.
- الوحدة النظرية: [وحدة 06: Security, Monitoring and Automation](../../../veeam/06-security-monitoring-and-automation/README.md) (القسم 2).
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/veeam-vmce-plus/1.11.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).
