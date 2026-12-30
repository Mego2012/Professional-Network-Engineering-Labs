## الملحق A1 — قاموس المصطلحات (Glossary)

يجمع هذا القاموس المصطلحات التي يستخدمها الكتاب في تمهيده وفصوله الخمسة: من مبادئ الأمن الأساسية (ثالوث CIA وAAA والتشفير) إلى أمن الشبكات (الهجمات على بروتوكولات TCP/IP، والتقسيم، والـ DMZ، والشبكات اللاسلكية، والـ VPN)، ومن أمن الأجهزة الطرفية (التحديثات، والسجلات، وإزالة البرامج الضارة) إلى إدارة الثغرات والمخاطر والتعافي من الكوارث، وصولاً إلى التعامل مع الحوادث (SIEM وSOAR والنماذج التحليلية والأدلة الرقمية والأطر التنظيمية ودليل NIST SP 800-61). المصطلحات مرتبة أبجدياً حسب الاسم الإنجليزي، لأن الامتحان والأدوات والوثائق الرسمية كلها بالإنجليزية. لكل مصطلح: اسمه الإنجليزي، واختصاره إن وُجد، ومعناه بعربية واضحة، ورقم القسم الذي يشرحه بالتفصيل.

**كيف تستخدم هذا الملحق؟**

- **أثناء القراءة:** إذا صادفت مصطلحاً غامضاً، ابحث عنه هنا (Ctrl+F)، واقرأ التعريف القصير، ثم ارجع إلى القسم المرتبط لتفهمه في سياقه. التعريف هنا تذكير وليس بديلاً عن الشرح.
- **للمراجعة السريعة:** غطِّ عمود المعنى وحاول أن تشرح المصطلح بكلماتك، ثم غطِّ عمود المصطلح وحاول تسميته من تعريفه. أسئلة كثيرة تعطيك وصفاً وتطلب الاسم.
- **انتبه للأزواج المتشابهة:** الثغرة والتهديد والمخاطرة، والمصادقة والتفويض، والتشفير المتماثل وغير المتماثل، والتجزئة والتشفير، وIDS وIPS، والاستطلاع السلبي والنشط، والمعالجة والتخفيف، والنسخ التزايدي والتفاضلي، وRTO وRPO، وSIEM وSOAR، والمؤشرات السابقة والمؤشرات، والإيجابي الكاذب والسلبي الكاذب.
- **الأرقام:** القيم المذكورة (أرقام الـ Ports ومعرفات الأحداث ومستويات CVSS والمهل القانونية) هي الشائعة والموثقة وقت الكتابة؛ تحقق دائماً من المصادر الرسمية الحديثة.

### A

| المصطلح | الاختصار | المعنى بالعربية | القسم |
|---|---|---|---|
| Accounting | — | المحاسبة: تسجيل ما فعله المستخدم ومتى، الركن الثالث في AAA | [1.3](01-essential-security-principles.md#topic-1.3) |
| Access Control List | ACL | قائمة قواعد تسمح بالحركة أو تمنعها حسب العناوين والـ Ports والبروتوكول | [2.5](02-network-security-concepts.md#topic-2.5) |
| Active reconnaissance | — | استطلاع يتفاعل مباشرة مع أنظمة الهدف (فحص Ports، Banner grabbing)، وقابل للاكتشاف | [4.1](04-vulnerability-and-risk-management.md#topic-4.1) |
| Advanced Persistent Threat | APT | مهاجم منظم طويل النفس، غالباً مدعوم من دولة، يبقى في الشبكة مدة طويلة | [1.2](01-essential-security-principles.md#topic-1.2) |
| Annualized Loss Expectancy | ALE | الخسارة السنوية المتوقعة = SLE × ARO | [4.3](04-vulnerability-and-risk-management.md#topic-4.3) |
| ARP spoofing / poisoning | — | تسميم جداول ARP لربط عنوان IP بعنوان MAC للمهاجم وتنفيذ هجوم الوسيط | [2.1](02-network-security-concepts.md#topic-2.1) |
| Artifact | — | أثر رقمي يتركه النشاط على نظام أو شبكة ويُستخدم دليلاً | [5.2](05-incident-handling.md#topic-5.2) |
| Asymmetric encryption | — | تشفير بمفتاحين: عام وخاص (RSA، ECC) | [1.4](01-essential-security-principles.md#topic-1.4) |
| Audit log | — | سجل يوثق من فعل ماذا ومتى للمحاسبة والتحقيق | [3.5](03-endpoint-security.md#topic-3.5) |
| Authentication / Authorization | — | المصادقة: إثبات الهوية؛ التفويض: تحديد ما يُسمح للهوية بفعله | [1.3](01-essential-security-principles.md#topic-1.3) |

### B

| المصطلح | الاختصار | المعنى بالعربية | القسم |
|---|---|---|---|
| Backup (full / incremental / differential) | — | نسخ احتياطي: كامل، أو ما تغير منذ آخر نسخة أياً كانت، أو ما تغير منذ آخر نسخة كاملة | [4.4](04-vulnerability-and-risk-management.md#topic-4.4) |
| Baseline | — | خط الأساس: وصف للحالة أو السلوك الطبيعي يُقارن به لاكتشاف الانحراف | [3.5](03-endpoint-security.md#topic-3.5) |
| Beaconing | — | اتصال منتظم بفواصل ثابتة من جهاز مصاب إلى Server القيادة والتحكم | [3.2](03-endpoint-security.md#topic-3.2) |
| BitLocker / FileVault | — | تشفير القرص الكامل في Windows وmacOS | [3.1](03-endpoint-security.md#topic-3.1) |
| Brute force | — | تخمين كلمات المرور بتجربة احتمالات كثيرة | [1.3](01-essential-security-principles.md#topic-1.3) |
| Business Continuity Plan | BCP | خطة استمرار الوظائف الحيوية للمؤسسة أثناء الأزمة وبعدها | [4.4](04-vulnerability-and-risk-management.md#topic-4.4) |
| Business Impact Analysis | BIA | تحليل أثر توقف كل وظيفة حيوية بمرور الوقت، وأساس RTO وRPO | [4.4](04-vulnerability-and-risk-management.md#topic-4.4) |
| BYOD | — | إحضار الموظف جهازه الشخصي للعمل، ويُدار بسياسات MDM/MAM | [3.3](03-endpoint-security.md#topic-3.3) |

### C

| المصطلح | الاختصار | المعنى بالعربية | القسم |
|---|---|---|---|
| Certificate Authority | CA | جهة تصدر الشهادات الرقمية وتوقعها لتربط المفتاح العام بهوية | [1.4](01-essential-security-principles.md#topic-1.4) |
| Chain of custody | — | تسلسل العهدة: سجل موثق لكل من تعامل مع الدليل ومتى وأين | [5.2](05-incident-handling.md#topic-5.2) |
| CIA triad | — | ثالوث السرية والسلامة والتوافر | [1.1](01-essential-security-principles.md#topic-1.1) |
| Command and Control | C2 | قناة يتحكم بها المهاجم في الأجهزة المصابة عن بعد | [5.2](05-incident-handling.md#topic-5.2) |
| Common Vulnerabilities and Exposures | CVE | معرّف فريد للثغرة المعلنة بصيغة CVE-YYYY-NNNN (الجزء الأخير أربعة أرقام أو أكثر) | [4.2](04-vulnerability-and-risk-management.md#topic-4.2) |
| Common Vulnerability Scoring System | CVSS | درجة من 0 إلى 10 للخطورة التقنية للثغرة | [4.2](04-vulnerability-and-risk-management.md#topic-4.2) |
| Compensating control | — | ضابط بديل حين يتعذر تطبيق الضابط الأساسي | [4.3](04-vulnerability-and-risk-management.md#topic-4.3) |
| Containment / Eradication / Recovery | — | الاحتواء، والاستئصال، والتعافي: المرحلة الثالثة في دورة NIST | [5.4](05-incident-handling.md#topic-5.4) |
| Cyber Kill Chain | — | نموذج Lockheed Martin لمراحل الهجوم السبع | [5.2](05-incident-handling.md#topic-5.2) |

### D – E

| المصطلح | الاختصار | المعنى بالعربية | القسم |
|---|---|---|---|
| Data classification | — | تصنيف البيانات حسب حساسيتها: عام، وداخلي، وسري، ومقيد | [4.3](04-vulnerability-and-risk-management.md#topic-4.3) |
| Data states | — | حالات البيانات: في السكون، وأثناء النقل، وقيد الاستخدام | [1.4](01-essential-security-principles.md#topic-1.4) |
| Defense in depth | — | الدفاع في العمق: طبقات متعددة من الضوابط | [1.1](01-essential-security-principles.md#topic-1.1) |
| Demilitarized zone | DMZ | شبكة وسيطة للخدمات المكشوفة للإنترنت، معزولة عن الشبكة الداخلية | [2.3](02-network-security-concepts.md#topic-2.3) |
| Denial of Service / Distributed DoS | DoS / DDoS | هجوم يعطل التوافر بإغراق الهدف، والموزع من أجهزة كثيرة | [1.2](01-essential-security-principles.md#topic-1.2) |
| DHCP snooping / Dynamic ARP Inspection | DAI | ميزات Switch تمنع خوادم DHCP المزيفة وتسميم ARP | [2.1](02-network-security-concepts.md#topic-2.1) |
| Diamond Model | — | نموذج تحليل التسلل بأربعة أركان: الخصم والقدرة والبنية التحتية والضحية | [5.2](05-incident-handling.md#topic-5.2) |
| Disaster Recovery Plan | DRP | خطة استعادة أنظمة تقنية المعلومات والبيانات بعد الكارثة | [4.4](04-vulnerability-and-risk-management.md#topic-4.4) |
| EICAR test file | — | ملف اختبار غير ضار تكتشفه برامج المكافحة لاختبار الكشف بأمان | [3.6](03-endpoint-security.md#topic-3.6) |
| Endpoint Detection and Response | EDR | منصة كشف واستجابة على الأجهزة الطرفية مع إمكانية العزل عن بعد | [3.1](03-endpoint-security.md#topic-3.1) |
| Event ID 4624 / 4625 / 1102 | — | دخول ناجح / دخول فاشل / مسح سجل التدقيق في Windows | [3.5](03-endpoint-security.md#topic-3.5) |

### F – H

| المصطلح | الاختصار | المعنى بالعربية | القسم |
|---|---|---|---|
| False positive / False negative | — | تنبيه على نشاط سليم / نشاط ضار لم يُنبه عليه | [5.1](05-incident-handling.md#topic-5.1) |
| FERPA | — | قانون أمريكي (1974) لخصوصية السجلات التعليمية | [5.3](05-incident-handling.md#topic-5.3) |
| Firmware | — | البرنامج الثابت المدمج في العتاد (UEFI، أجهزة الشبكة، IoT) | [3.4](03-endpoint-security.md#topic-3.4) |
| FISMA | — | قانون أمريكي لأمن معلومات الوكالات الفيدرالية بمعايير NIST | [5.3](05-incident-handling.md#topic-5.3) |
| GDPR | — | لائحة الاتحاد الأوروبي لحماية البيانات الشخصية؛ إبلاغ السلطة الرقابية خلال 72 ساعة حيثما أمكن | [5.3](05-incident-handling.md#topic-5.3) |
| Hashing | — | دالة أحادية الاتجاه تنتج بصمة ثابتة الطول لإثبات السلامة (SHA-256) | [1.4](01-essential-security-principles.md#topic-1.4) |
| HIPAA | — | قانون أمريكي لحماية المعلومات الصحية (PHI)؛ إبلاغ الأفراد خلال 60 يوماً كحد أقصى | [5.3](05-incident-handling.md#topic-5.3) |
| Honeypot | — | نظام شَرَك يجذب المهاجمين لرصدهم ودراسة أساليبهم | [2.3](02-network-security-concepts.md#topic-2.3) |

### I – M

| المصطلح | الاختصار | المعنى بالعربية | القسم |
|---|---|---|---|
| Incident / Event | — | الحادثة: انتهاك أو تهديد وشيك بانتهاك السياسات الأمنية؛ الحدث: أي شيء يمكن ملاحظته | [5.1](05-incident-handling.md#topic-5.1) |
| Indicator of Compromise | IOC | أثر يدل على حدوث اختراق: بصمة، أو عنوان، أو نطاق | [5.2](05-incident-handling.md#topic-5.2) |
| Intrusion Detection / Prevention System | IDS / IPS | نظام يكتشف الهجمات وينبه / يكتشفها ويمنعها في المسار | [2.3](02-network-security-concepts.md#topic-2.3) |
| ISAC | — | مركز قطاعي لتبادل معلومات التهديدات وتحليلها | [4.2](04-vulnerability-and-risk-management.md#topic-4.2) |
| Known Exploited Vulnerabilities | KEV | كتالوج CISA للثغرات المستغلة فعلاً | [4.2](04-vulnerability-and-risk-management.md#topic-4.2) |
| Least privilege | — | أقل الصلاحيات: منح ما يلزم للمهمة فقط | [1.1](01-essential-security-principles.md#topic-1.1) |
| Malware remediation | — | معالجة البرامج الضارة: عزل، وفحص، وإزالة، وسد الثغرة، وتحقق، وتوعية | [3.6](03-endpoint-security.md#topic-3.6) |
| Man-in-the-middle / On-path | MitM | هجوم الوسيط: المهاجم يقف بين طرفين يتنصت أو يعدّل | [2.1](02-network-security-concepts.md#topic-2.1) |
| MITRE ATT&CK | — | قاعدة معرفة لتكتيكات المهاجمين وتقنياتهم بمعرفات مثل T1566 | [5.2](05-incident-handling.md#topic-5.2) |
| Multifactor authentication | MFA | مصادقة بعاملين أو أكثر من فئات مختلفة: ما تعرفه، وما تملكه، وما أنت | [1.3](01-essential-security-principles.md#topic-1.3) |

### N – P

| المصطلح | الاختصار | المعنى بالعربية | القسم |
|---|---|---|---|
| Network Address Translation | NAT | ترجمة العناوين الخاصة إلى عامة عند الخروج إلى الإنترنت | [2.2](02-network-security-concepts.md#topic-2.2) |
| NetFlow | — | ملخص الاتصالات (من، وإلى، والأحجام) دون المحتوى | [5.1](05-incident-handling.md#topic-5.1) |
| NIST SP 800-61 | — | دليل NIST للتعامل مع حوادث أمن الحاسوب (الإصدار 2 مرجع المنهج) | [5.4](05-incident-handling.md#topic-5.4) |
| Nmap port states | — | open (SYN-ACK)، وclosed (RST)، وfiltered (لا رد) | [4.1](04-vulnerability-and-risk-management.md#topic-4.1) |
| Order of volatility | — | ترتيب جمع الأدلة من الأكثر تقلباً (الذاكرة) إلى الأقل | [5.2](05-incident-handling.md#topic-5.2) |
| OSINT | — | الاستخبارات مفتوحة المصدر: جمع المعلومات من المصادر العامة | [4.1](04-vulnerability-and-risk-management.md#topic-4.1) |
| Passive reconnaissance | — | استطلاع دون تفاعل مع أنظمة الهدف (WHOIS، DNS العام) | [4.1](04-vulnerability-and-risk-management.md#topic-4.1) |
| Patch management | — | إدارة الترقيع: جرد، وتقييم، واختبار، ونشر تدريجي، وتحقق | [3.4](03-endpoint-security.md#topic-3.4) |
| PCI DSS | — | معيار تعاقدي لحماية بيانات بطاقات الدفع | [5.3](05-incident-handling.md#topic-5.3) |
| Phishing | — | التصيد: خداع الضحية برسالة لسرقة بيانات أو تشغيل برنامج ضار | [1.2](01-essential-security-principles.md#topic-1.2) |
| PII / PHI | — | البيانات الشخصية المعرِّفة / المعلومات الصحية المحمية | [4.3](04-vulnerability-and-risk-management.md#topic-4.3) |
| Playbook | — | دليل تشغيل: خطوات محددة للتعامل مع نوع حادثة، يدوياً أو آلياً في SOAR | [5.1](05-incident-handling.md#topic-5.1) |
| Precursor / Indicator | — | علامة على حادثة قد تقع / علامة على حادثة وقعت أو تقع | [5.4](05-incident-handling.md#topic-5.4) |
| Public Key Infrastructure | PKI | البنية التحتية للمفاتيح العامة: CA والشهادات وقوائم الإبطال | [1.4](01-essential-security-principles.md#topic-1.4) |

### R – S

| المصطلح | الاختصار | المعنى بالعربية | القسم |
|---|---|---|---|
| RADIUS / TACACS+ | — | بروتوكولا AAA المركزيان؛ RADIUS للشبكات والوصول، وTACACS+ لإدارة الأجهزة | [1.3](01-essential-security-principles.md#topic-1.3) |
| Ransomware | — | الفدية: برنامج يشفر البيانات ويطلب مالاً | [1.2](01-essential-security-principles.md#topic-1.2) |
| Recovery Point / Time Objective | RPO / RTO | أقصى فقدان مقبول للبيانات مقيساً بالزمن / زمن العودة إلى العمل | [4.4](04-vulnerability-and-risk-management.md#topic-4.4) |
| Risk (avoid / mitigate / transfer / accept) | — | أساليب التعامل مع المخاطر: تجنب، وتخفيف، ونقل، وقبول | [4.3](04-vulnerability-and-risk-management.md#topic-4.3) |
| Risk register | — | سجل المخاطر: الوصف والمالك والمستوى والأسلوب والضوابط | [4.3](04-vulnerability-and-risk-management.md#topic-4.3) |
| SIEM | — | نظام جمع السجلات وتطبيعها وربطها والتنبيه | [5.1](05-incident-handling.md#topic-5.1) |
| SOAR | — | التنسيق والأتمتة والاستجابة الأمنية عبر Playbooks | [5.1](05-incident-handling.md#topic-5.1) |
| Social engineering | — | الهندسة الاجتماعية: خداع البشر بدل كسر التقنية | [1.2](01-essential-security-principles.md#topic-1.2) |
| Syslog | — | معيار إرسال السجلات عبر الشبكة؛ UDP 514 وTLS على 6514؛ درجات 0 (Emergency) إلى 7 (Debug) | [3.5](03-endpoint-security.md#topic-3.5) |
| Symmetric encryption | — | تشفير بمفتاح واحد مشترك (AES) | [1.4](01-essential-security-principles.md#topic-1.4) |

### T – Z

| المصطلح | الاختصار | المعنى بالعربية | القسم |
|---|---|---|---|
| Tactics, Techniques, and Procedures | TTP | وصف سلوك المهاجم: الهدف، والطريقة، والتطبيق المحدد | [5.2](05-incident-handling.md#topic-5.2) |
| Threat / Vulnerability / Risk | — | التهديد: ما قد يسبب ضرراً؛ الثغرة: نقطة ضعف؛ المخاطرة: الاحتمالية × الأثر | [1.1](01-essential-security-principles.md#topic-1.1) |
| Threat intelligence | — | معلومات تهديدات محللة وفي سياق قابل للتنفيذ | [4.2](04-vulnerability-and-risk-management.md#topic-4.2) |
| Traffic Light Protocol | TLP | وسم يحدد نطاق مشاركة المعلومة: RED، وAMBER، وAMBER+STRICT، وGREEN، وCLEAR | [4.2](04-vulnerability-and-risk-management.md#topic-4.2) |
| User Account Control | UAC | ميزة Windows تطلب تأكيداً قبل رفع الصلاحيات | [3.1](03-endpoint-security.md#topic-3.1) |
| Virtual Private Network | VPN | نفق مشفر عبر شبكة غير موثوقة (Site-to-site أو Remote access) | [2.5](02-network-security-concepts.md#topic-2.5) |
| Vulnerability management | — | دورة مستمرة: جرد، وتحديد، وأولوية، ومعالجة، وتحقق، وتقرير | [4.1](04-vulnerability-and-risk-management.md#topic-4.1) |
| WPA2 / WPA3 | — | معايير أمن الشبكات اللاسلكية؛ WPA3-Personal يستخدم SAE بدل مصادقة PSK في WPA2-Personal | [2.4](02-network-security-concepts.md#topic-2.4) |
| Zero trust | — | الثقة الصفرية: لا ثقة ضمنية بالموقع؛ تحقق دائماً من كل طلب | [2.3](02-network-security-concepts.md#topic-2.3) |
| Zero-day | — | ثغرة تُستغل قبل توفر تحديث يصلحها | [3.4](03-endpoint-security.md#topic-3.4) |
