# سجل المراجعة التقنية المستقلة — كتاب Kaspersky Security Center بالعربي

يراجع كل قسم مراجعٌ مستقل غير كاتبه. يتحقق من صحة كل معلومة تقنية، وكل رقم وحساب، وصيغة كل أمر وإعداد، ومن تغطية كل بند في نص الموضوع. يُصحَّح الخطأ في الكتاب نفسه ثم يُسجَّل هنا. المراجعة نظرية (Static review) ولا تعني التنفيذ على أنظمة حية.

لا يُحتسب القسم مُراجَعاً إلا إذا كانت الحالة في العمود الأخير `reviewed`.

| الموضوع | المراجعة | التاريخ | التصحيحات والملاحظات | الحالة |
|---|---|---|---|---|
| prologue | مراجعة تقنية مستقلة | 2026-12-30 | تصحيح واحد: حُذف ادعاء أن Kaspersky Next حوّل الـ License «نحو المستخدم بدل الجهاز» (غير موثق على صفحة المنتج) وحُدّثت قائمة المستويات (EDR Foundations/Optimum، XDR Optimum، EDR Expert، XDR Expert). تأكيد: Creeper/Reaper (أوائل السبعينيات)، Elk Cloner 1982، Brain 1986، Vienna/Jerusalem/Cascade 1987، يوجين كاسبرسكي وCascade 1989، Kaspersky Lab 1997، Concept 1995، Melissa 1999، ILOVEYOU 2000، Code Red/Nimda 2001، Slammer يناير وBlaster أغسطس 2003، Sasser 2004، Conficker 2008، Stuxnet 2010، Flame 2012، Equation 2015، WannaCry مايو/NotPetya يونيو 2017، مصطلح ETDR من Chuvakin 2013 وXDR نحو 2018، توجيه DHS 2017، تحذير BSI مارس 2022، قرار التجارة الأمريكية 20 يونيو 2024 (البيع 20 يوليو، التحديثات 29 سبتمبر)، KSC 10 SP1 (10.2.434) في 26 فبراير 2015 وKSC 11 (11.0.0.1131) في 14 مارس 2019 من صفحات technews الرسمية | reviewed |
| 1.1 | مراجعة تقنية مستقلة | 2026-12-30 | أُكمل جدول الـ Ports وفق صفحة 158830 لإصدار 15.1: أُضيفت 15001/UDP (Multicast من نقطة التوزيع)، و17111، و19170 (Tunneling)، و13292/13294، و13296 (Prometheus)، و30522/30523 (FileTransferBridge)، و389/636، و22. تأكيد: 13000 TCP/UDP، و14000، و13291، و13299، و8060/8061، و8080، و13111/15111، و17000، و15000/UDP، و13295 للـ Push server، واتصال الثانوي بالرئيسي على 13000، واشتراك الـ Server الافتراضي في قاعدة الفعلي، وحد 10 GB لـ SQL Express | reviewed |
| 1.2 | مراجعة تقنية مستقلة | 2026-12-30 | لا تصحيحات؛ تأكيد اسم القاعدة الافتراضي KAV والمجلد KLSHARE، ومسار الـ Web Console (8080 ← 13299)، وخطوات Quick Start Wizard، وعدم دعم KSC Linux للـ MMC وSQL Server، وصيغة أوامر New-NetFirewallRule وsqlcmd | reviewed |
| 1.3 | مراجعة تقنية مستقلة | 2026-12-30 | تصحيح واحد: استطلاع Zeroconf تنفذه نقطة توزيع تعمل على Linux فقط وتحتاج avahi-browse، ويستطلع الشبكة كلها متجاهلاً نطاقات IP، واستطلاع نطاقات IP وحده لا يجد إلا IPv4 (صفحة Zeroconf polling 221623). تأكيد: أوضاع تطبيق قواعد النقل الثلاثة، وخيار نقل غير المعينين فقط، ومسار Discovery & deployment > Discovery، وklmover -dupfix، وتمييز الجهاز بمعرّف الـ Network Agent | reviewed |
| 1.4 | مراجعة تقنية مستقلة | 2026-12-30 | لا تصحيحات؛ تأكيد طرق التثبيت عن بعد في 15.1 (عبر الـ Network Agent، وموارد نظام التشغيل عبر الـ Server أو نقاط التوزيع، وإسناد الـ GPO)، ومتطلبات ADMIN$ وSMB 445 وRPC 135 وقيود UAC عن بعد، وPorts 8060/8061 للـ Published packages، وSSH 22 لـ Linux، وأسماء الخدمات klnagent وavp وklnagent64 وkesl، ومسار klnagchk الافتراضي | reviewed |
| 1.5 | مراجعة تقنية مستقلة | 2026-12-30 | لا تصحيحات؛ تأكيد حد 100 ملف تعريف للـ Policy، والأولوية بموقع الملف في القائمة، واستقلال شروط التفعيل وإمكان تنشيط عدة ملفات، وأن ملفات الأب الموروثة أعلى أولوية من ملفات الفرعية (صفحة 175793)، ودلالات الأقفال وخياري Inherit settings from parent policy وForce inheritance، وPolicy واحدة نشطة مع Policy خارج المكتب | reviewed |
| 1.6 | مراجعة تقنية مستقلة | 2026-12-30 | تصحيح صغير: تسمية مهمة صيانة القاعدة باسمها الرسمي Administration Server maintenance في جدول النطاقات وفي قائمة مهام الـ Server. تأكيد أسماء المهام (Download updates to the Administration Server repository، Backup of Administration Server data، Find vulnerabilities and required updates، Install required updates and fix vulnerabilities، Change Administration Server، Integrity check)، وخيارات الجدولة (After Administration Server repository is updated، Run missed tasks، التوزيع العشوائي)، وترتيب مصادر التحديث الافتراضي، وقيمة productState 266240 (0x41000: مفعل ومحدّث) | reviewed |
| 1.7 | بانتظار مراجع مستقل | — | — | pending |
| 1.8 | بانتظار مراجع مستقل | — | — | pending |
| 1.9 | بانتظار مراجع مستقل | — | — | pending |
| 1.10 | بانتظار مراجع مستقل | — | — | pending |
| 1.11 | بانتظار مراجع مستقل | — | Port 13296 لمقاييس Prometheus من جدول المنافذ في 15.1 | pending |
| 1.12 | بانتظار مراجع مستقل | — | خيارات klbackup من صفحة «Data backup and recovery in silent mode» لإصدار 15.1 | pending |
| administration-kit-and-update-agents | بانتظار مراجع مستقل | — | — | pending |
| mmc-administration-console | بانتظار مراجع مستقل | — | — | pending |
| kes-upgrade-and-policy-conversion | بانتظار مراجع مستقل | — | ترحيل KSWS إلى KES وفق مساعدة KES 12.x | pending |
| A1 | بانتظار مراجع مستقل | — | — | pending |
| A2 | بانتظار مراجع مستقل | — | Ports 19170 و13296 و13292 من جدول 15.1؛ مسارات الـ Web Console تقريبية | pending |
| A3 | بانتظار مراجع مستقل | — | قيم التقييم (60 دقيقة، 40 سؤالاً، 80%) قيم المشروع لا Kaspersky | pending |
