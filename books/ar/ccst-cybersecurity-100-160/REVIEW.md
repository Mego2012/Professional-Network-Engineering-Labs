# سجل المراجعة التقنية المستقلة — كتاب أساسيات الأمن السيبراني بالعربي (CCST Cybersecurity)

يراجع كل قسم مراجعٌ مستقل غير كاتبه. يتحقق من صحة كل معلومة تقنية، وكل رقم وحساب، وصيغة كل أمر وإعداد، ومن تغطية كل بند في نص الموضوع الرسمي، ومن دقة الملخصات القانونية والتنظيمية. يُصحَّح الخطأ في الكتاب نفسه ثم يُسجَّل هنا. المراجعة نظرية (Static review) ولا تعني التنفيذ على أنظمة حية.

لا يُحتسب القسم مُراجَعاً إلا إذا كانت الحالة في العمود الأخير `reviewed`.

| الموضوع | المراجعة | التاريخ | التصحيحات والملاحظات | الحالة |
|---|---|---|---|---|
| prologue | مراجعة تقنية مستقلة | 2026-12-30 | قصة CTSS: الفصل بين بدء النظام (أوائل الستينيات) وحادثة ظهور ملف كلمات المرور (منتصف الستينيات تقريباً، رواية شفهية)؛ «Hop» المقحمة → «محطة عبور»؛ Heartbleed «نصف الإنترنت» → «جزء كبير جداً»؛ «تحديث متاح منذ شهرين» → «أسابيع أو شهور» (Slammer نحو 6 أشهر). تأكيد: ARPANET 29/10/1969، تقرير Ware 1970، Creeper نحو 1971 (Bob Thomas/BBN) وReaper، DES 1977، DH 1976، RSA 1977، TCP/IP 1/1/1983، Elk Cloner 1982، Brain 1986، CFAA 1986، Morris 2/11/1988 ونحو 6,000 من نحو 60,000 (تقديري)، CERT/CC 1988، إدانة 1990، AIDS Trojan 1989، TLS 1.0 1999 و1.3 RFC 8446 2018، CVE 1999، NVD 2005، Slammer 376 بايت UDP 1434، XP SP2 2004، Patch Tuesday 10/2003، Kill Chain 2011، Diamond 2013، ATT&CK 2015، WannaCry وMS17-010 (مارس 2017)، Mirai/Dyn 21/10/2016، Equifax 147 مليوناً وCVE-2017-5638، Colonial Pipeline 5/2021 (حساب VPN قديم بلا MFA)، Log4Shell CVE-2021-44228، PCI DSS 4.0 2022، GDPR 25/5/2018، CSF 2.0 2024، SP 800-61r3 2025، SP 800-207 2020 | reviewed |
| 1.1 | مراجعة تقنية مستقلة | 2026-12-30 | «Packets كثيرة تحتاج تحديثاً» (استبدال آلي خاطئ) → «Packages برمجية». تأكيد تعريفات الثغرة/التهديد/الاستغلال/المخاطرة، صيغة awk لحسابات الدخول، أوامر ss وGet-NetTCPConnection، وتغطية كل بنود الهدف (نواقل الهجوم، التقوية، الدفاع في العمق، CIA، أنواع المهاجمين ودوافعهم، الأخلاقيات) | reviewed |
| 1.2 | مراجعة تقنية مستقلة | 2026-12-30 | شرح الـ Link المزيف كان خاطئاً («النطاق الحقيقي قبل أول / من اليمين») → اسم الموقع الكامل بين https:// وأول /، والنطاق المملوك يُقرأ من نهايته (example.net)؛ «Headers الرسالة (Headers)» → «الـ Headers الخاصة بالرسالة». تأكيد أنواع البرامج الضارة وأشكال الهندسة الاجتماعية (Tailgating/Piggybacking، Vishing، Smishing، Whaling، BEC)، DDoS والتضخيم، Evil twin، ونتائج SPF/DKIM/DMARC | reviewed |
| 1.3 | مراجعة تقنية مستقلة | 2026-12-30 | تصحيح لغوي («فتفشل فك» → «فيفشل فك»). تأكيد: RADIUS RFC 2865/2866 وUDP 1812/1813 (1645/1646 التاريخية)، إخفاء حقل كلمة المرور فقط، TACACS+ على TCP 49 وRFC 8907 المعلوماتي، سلوك IOS في `group … local` (المحلي فقط عند عدم الاستجابة لا عند Access-Reject)، صيغة radtest وclients.conf، وصياغة NIST SP 800-63B-4 (2025): حد أدنى أطول للعامل الوحيد وأقصر مع MFA، و64 حرفاً على الأقل، ولا تركيب إجباري ولا تغيير دوري | reviewed |
| 1.4 | مراجعة تقنية مستقلة | 2026-12-30 | «ما يُشفر بأحدهما لا يُفك إلا بالآخر» قُيّد بـ RSA (لا ينطبق على ECC)؛ التوقيع الرقمي وُصف بدقة (توقيع لا تشفير)؛ أُضيفت معايير PQC: FIPS 203 (ML-KEM) و204 (ML-DSA) و205 (SLH-DSA) في أغسطس 2024؛ أُضيف تنبيه أن OpenSSL 3 قد يرفض TLS 1.0 من جهة الـ Client. تأكيد 2^56≈72 كوادريليون، Ports (FTPS 990، SMTPS 465/587، IMAPS 993، POP3S 995، LDAPS 636، DoT 853، Syslog TLS 6514، IKE 500/4500)، أوامر openssl enc/genpkey/req/s_client/x509 | reviewed |
| 2.1 | مراجعة تقنية مستقلة | 2026-12-30 | «Flooding الهدف» (استبدال آلي مكسور) → «يُغرق المهاجم الهدف» في UDP flood وICMP flood؛ «Tunnels DNS (DNS tunneling)» و«الـ Tunnels (ICMP tunneling)» → «الـ DNS tunneling» و«الـ ICMP tunneling»؛ نقطة الامتحان «SYN Handshake / SYN-ACK / ACK» → Three-way handshake (SYN ثم SYN-ACK ثم ACK). تأكيد: DORA وUDP 67/68، DNS على UDP/TCP 53 وأنواع السجلات، DNSSEC يوقع ولا يشفر، Smurf وDirected broadcast، BCP 38، إعدادات DHCP Snooping وDAI وأوامر التحقق، ss state syn-recv | reviewed |
| 2.2 | مراجعة تقنية مستقلة | 2026-12-30 | «الأصفار الـ Prefix» (استبدال آلي خاطئ لـ «البادئة») → «الأصفار التي في بداية كل مجموعة (Leading zeros)» في الشرح وفي إجابة السؤال 6؛ «Flooding جدول MAC» → «MAC flooding». تأكيد: MAC 48 بت وOUI 24 بت، جدول CIDR (/8 حتى /32)، ‏/27 = 30 جهازاً و255.255.255.224، RFC 1918 و100.64.0.0/10 و169.254.0.0/16 وRFC 5737، أنواع IPv6 (2000::/3، fc00::/7، fe80::/10، ff00::/8، 2001:db8::/32)، اختصار 2001:db8::a0:0:0:1 (RFC 5952: أول سلسلة عند التساوي)، أوامر NAT/PAT في IOS XE | reviewed |
| 2.3 | مراجعة تقنية مستقلة | 2026-12-30 | «VMs (Virtual Machines – VMs)» → «VMs (Virtual Machines)»؛ أُضيف أن local.rules يجب أن تُضاف إلى rule-files في suricata.yaml وأن suricata-update يكتب في /var/lib/suricata/rules. تأكيد: DMZ/Screened subnet وقواعدها، Hypervisor النوع 1 و2، خصائص السحابة الخمس لدى NIST ونماذج الخدمة والنشر والمسؤولية المشتركة، Honeypot/Honeynet/Honeytoken، Forward/Reverse proxy، IDS مقابل IPS وFail-open/closed، صيغة قاعدة Suricata (threshold type both) وصيغة fast.log | reviewed |
| 2.4 | مراجعة تقنية مستقلة | 2026-12-30 | PMF: «إلزامي مع WPA3» دُقّق: Required في WPA3-Personal الخالص وOptional/Capable في وضع Transition. تأكيد: WEP (RC4، IV 24 بت)، WPA/TKIP 2003، WPA2/802.11i/CCMP 2004، WPA3 2018 وSAE وGCMP-256 في وضع 192 بت، OWE، ثغرة WPS PIN (التحقق من النصفين)، ضعف إخفاء SSID وفلترة MAC، مخرجات netsh wlan show interfaces وأمر nmcli | reviewed |
| 2.5 | مراجعة تقنية مستقلة | 2026-12-30 | «الـ VPN (VPN – Virtual Private Network)» و«الـ ACLs (Access Control Lists – ACLs)» → إزالة التكرار؛ تصحيح لغوي («فيُقطع الطابعات» → «فتنقطع الطابعات»). تأكيد: نطاقات Standard (1–99، 1300–1999) وExtended (100–199، 2000–2699)، المنع الضمني وترتيب القواعد والـ Wildcard Mask، IKE UDP 500/4500 وESP/AH ووضعا Tunnel/Transport، Split/Full tunnel وZTNA، أدوار 802.1X وEAP-TLS/PEAP وMAB، أوامر ufw وdot1x/mab وshow access-session وshow crypto | reviewed |
| 3.1 | لم تبدأ بعد | — | — | pending |
| 3.2 | لم تبدأ بعد | — | — | pending |
| 3.3 | لم تبدأ بعد | — | — | pending |
| 3.4 | لم تبدأ بعد | — | — | pending |
| 3.5 | لم تبدأ بعد | — | — | pending |
| 3.6 | لم تبدأ بعد | — | — | pending |
| 4.1 | لم تبدأ بعد | — | — | pending |
| 4.2 | لم تبدأ بعد | — | — | pending |
| 4.3 | لم تبدأ بعد | — | — | pending |
| 4.4 | لم تبدأ بعد | — | — | pending |
| 5.1 | لم تبدأ بعد | — | — | pending |
| 5.2 | لم تبدأ بعد | — | — | pending |
| 5.3 | لم تبدأ بعد | — | — | pending |
| 5.4 | لم تبدأ بعد | — | — | pending |
| A1 | لم تبدأ بعد | — | — | pending |
| A2 | لم تبدأ بعد | — | تحقق من صيغ الأوامر وخياراتها على الإصدارات الحالية | pending |
| A3 | لم تبدأ بعد | — | تحقق من مطابقة الحقائق الرسمية لسجل الشهادة وبيانات الامتحان | pending |
