# كتاب Windows Server الهجين بالعربي — شرح متكامل لامتحان AZ-802 (Windows Server Administrator Associate)

<div class="cover" markdown="1">

**أكاديمية هندسة الشبكات الاحترافية**

شرح عربي أصلي لكل موضوع في المخطط الرسمي لـ Windows Server Administrator Associate، مرتبط بالـ Labs العملية في هذا المستودع.

</div>

## عن هذا الكتاب

هذا الكتاب مكتوب بالعربية من الصفر، وهو مرتب بحسب المخطط الرسمي المنشور (https://learn.microsoft.com/en-us/credentials/certifications/resources/study-guides/az-802). لكل موضوع في المخطط قسم خاص به يبدأ برقم الموضوع كما في المخطط، ويضم الشرح ومثالاً عملياً والأخطاء الشائعة واستكشاف الأعطال ونقاطاً مهمة للامتحان وأسئلة مراجعة بإجاباتها وروابط الـ Labs المرتبطة. المصطلحات التي يقولها المهندسون العرب بالإنجليزية عادةً، مثل Router وSwitch وInterface وPort وRouting Table، تُكتب بالإنجليزية كما هي (مع «الـ» عند التعريف: «الـ Router») ولا تُترجم، والقائمة الكاملة في [books/terms-en.yaml](../../terms-en.yaml). أما بقية المصطلحات فتُكتب بالعربية مع الإنجليزية بين قوسين في أول ظهور لها، لأنها ما ستراه في المنتج وفي الامتحان.

لا يحتوي الكتاب أي أسئلة امتحان حقيقية أو مواد منقولة من دورات أو كتب محمية بحقوق النشر.

## كيف تستخدم الكتاب

1. اقرأ الشرح والمثال العملي لكل موضوع.
2. نفّذ Lab واحداً على الأقل من الـ Labs المرتبطة بالموضوع.
3. أجب عن أسئلة المراجعة قبل فتح الإجابات، ثم راجع «نقاط مهمة للامتحان».
4. استخدم الملاحق: قاموس المصطلحات ومرجع الأوامر ودليل الامتحان.

## الفهرس

| الفصل | الموضوع | عدد الموضوعات | الوزن في المخطط |
|---|---|---|---|
| [تمهيد](00-windows-server-evolution.md) | تطور Windows Server: من Windows NT Domains إلى الإدارة الهجينة عبر Azure Arc (خارج أهداف الامتحان) | — | — |
| [الفصل 1](01-ad-ds.md) | نشر وإدارة خدمات Active Directory Domain Services (Deploy and manage AD DS) | 13 | 22.5% |
| [الفصل 2](02-hybrid-workloads.md) | إدارة نسخ Windows Server وأحمالها في البيئة الهجينة (Manage Windows Server instances and workloads in a hybrid environment) | 9 | 12.5% |
| [الفصل 3](03-virtual-machines.md) | إدارة الـ VMs (Manage VMs) | 19 | 12.5% |
| [الفصل 4](04-networking.md) | البنية الشبكية المحلية والهجينة (Implement and manage an on-premises and hybrid networking infrastructure) | 11 | 12.5% |
| [الفصل 5](05-storage-and-files.md) | التخزين وخدمات الملفات (Manage storage and file services) | 22 | 17.5% |
| [الفصل 6](06-security.md) | تأمين بنية Windows Server (Secure Windows Server infrastructure) | 18 | 12.5% |
| [الفصل 7](07-monitoring-troubleshooting.md) | المراقبة واستكشاف الأعطال (Monitor and troubleshoot Windows Server environments) | 23 | 17.5% |

**موضوعات من المناهج السابقة** (إثراء خارج أهداف الامتحان الحالي، بنفس بنية الأقسام): [L1 من MCSA Windows Server وAZ-800](L1-legacy-windows-server-topics.md) — إدارة العناوين IPAM، ودور Remote Access والـ VPN وDirectAccess، وNPS والـ RADIUS، وBranchCache، والـ Containers وNano Server، والـ Guarded fabric والـ Shielded VMs، وخدمات الشهادات AD CS، والهوية الهجينة بـ Microsoft Entra Connect Sync وCloud Sync (8 أقسام).

**الملاحق:** [A1 قاموس المصطلحات](A1-glossary.md)، و[A2 مرجع الأوامر والإعدادات](A2-command-reference.md)، و[A3 دليل الامتحان وخطة المذاكرة](A3-exam-guide.md).

## معيار الاكتمال

يتحقق `tools/books.py` آلياً من كل قسم، ولا يُعد الكتاب مكتملاً إلا إذا تحقق كل ما يلي:

- لكل موضوع من موضوعات المخطط (115 موضوعاً) قسم خاص به، فيه سبعة عناوين فرعية: الشرح، ومثال عملي، والأخطاء الشائعة، واستكشاف الأعطال، ونقاط مهمة للامتحان، وأسئلة مراجعة، واللابات وبنك الأسئلة، وتخضع أقسام المناهج السابقة للقواعد نفسها.
- لا يقل نص القسم عن 600 كلمة، وفيه مخطط أو جدول، وأربع نقاط امتحانية على الأقل، وخمسة أسئلة مراجعة على الأقل مع إجاباتها.
- يغطي القسم كل بند وكل مصطلح وارد في نص الموضوع الرسمي.
- راجع كل قسم مراجعٌ تقني مستقل غير كاتبه، وسُجّلت المراجعة في سجل المراجعة `REVIEW.md`.
- الملاحق الثلاثة موجودة وفيها محتوى حقيقي.

> **ملاحظة صادقة:** المراجعة هنا مراجعة نظرية ومكتبية (Static review). الأوامر والإعدادات والمخرجات مكتوبة بصيغة المنتج الحقيقية، لكنها لم تُنفذ على أنظمة حية إلا إذا ذُكر ذلك صراحةً. نفّذ الـ Labs المرتبطة بكل قسم لتتأكد بنفسك.

> النسخة الجاهزة للطباعة والمذاكرة (PDF) تُبنى بالأمر `python3 tools/book_pdf.py az-802` بعد تثبيت أدواتها مرة واحدة: `npm --prefix tools/book-pdf install`.
