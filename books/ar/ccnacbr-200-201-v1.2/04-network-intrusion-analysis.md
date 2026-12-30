## الفصل 4 — تحليل التسلل عبر الشبكة (Network Intrusion Analysis)

يمثل هذا المجال **20%** من امتحان 200-201 حسب الوزن المنشور في المخطط الرسمي، وهو أكثر المجالات عملية: Wireshark وPCAP وحقول الـ Headers وسجلات أجهزة الأمن. هنا يتعلم المحلل أن يقرأ **ما قالته الشبكة**: من تحدث مع من، وعلى أي Port، وبأي بروتوكول، وماذا حمل الـ Payload، وأي جهاز أمني رأى ذلك وكيف وصفه.

نبدأ في **4.1** بربط الحدث بمصدره: الـ IDS/IPS، والـ Firewall، والتحكم في التطبيقات، وسجلات الـ Proxy، ومكافحة الفيروسات، وبيانات المعاملات (NetFlow). ثم في **4.2** نميز نتائج التنبيه الخمس: إيجابي كاذب، وسلبي كاذب، وإيجابي صحيح، وسلبي صحيح، وحميد. وفي **4.3–4.5** نقارن تقنيات الفحص والتجميع: الفحص العميق للـ Packets مقابل الترشيح وحالة الاتصال، والفحص المضمّن (Inline) مقابل الـ TAP والمراقبة، وبيانات الالتقاط الكامل مقابل NetFlow. وفي **4.6** نستخرج ملفات من TCP Stream في Wireshark. وفي **4.7** نحدد عناصر التسلل في PCAP، وفي **4.8** نفسر حقول الـ Headers لعشرة بروتوكولات، وفي **4.9** نفسر عناصر الأدلة في التنبيه، وأخيراً في **4.10** التعابير النمطية (Regular expressions).

**عن المخرجات في هذا الفصل:** صنعنا ملف PCAP اصطناعياً صغيراً بعناوين مختبرية (RFC 1918 وRFC 5737 و2001:db8::/32) ونطاقات example.com، وشغّلنا عليه فعلاً `tshark` و`tcpdump` وSuricata 7 في بيئة إعداد هذا الكتاب؛ المخرجات المعلَّمة «نُفذت فعلاً على PCAP اصطناعي» هي مخرجات حقيقية لتلك الأدوات على ذلك الملف. أما مخرجات الأجهزة (Firewall وProxy وNetFlow) فهي **تمثيلية** مكتوبة بصيغ تلك المنتجات، ولم تُجمع من أجهزة حقيقية.

للأساسيات (ثغرات TCP/IP والعناوين والـ IDS/IPS والـ Proxy) راجع فصل [مفاهيم أمن الشبكات في كتاب CCST Cybersecurity](../ccst-cybersecurity-100-160/02-network-security-concepts.md)، ولأساسيات البروتوكولات نفسها راجع [كتاب CCNA](../ccna-200-301-v2.0/README.md).

**تنبيه قانوني وأخلاقي:** التقاط حركة الشبكة وفحص محتواها مسموح فقط على شبكات تملكها أو مخول رسمياً بمراقبتها؛ والأمثلة الهجومية (المسح والحقن والاستطلاع) وصفية للتحليل، وأي محاكاة لها تكون في مختبر معزول.

<a id="topic-4.1.a"></a>
### 4.1.a — ربط الأحداث بمصدرها: IDS/IPS

#### الشرح

هذا الموضوع والخمسة التالية تحت الهدف 4.1 «اربط الأحداث المقدمة بالتقنيات المصدر». المطلوب أن تنظر إلى سجل أو تنبيه فتعرف **أي تقنية أنتجته**، لأن كل تقنية ترى جزءاً مختلفاً من الحقيقة وتستخدم صيغة مميزة. وأول هذه التقنيات **نظام كشف التسلل (IDS — Intrusion Detection System)** و**نظام منع التسلل (IPS — Intrusion Prevention System)**.

**الـ IDS** يحلل نسخة من الحركة (من SPAN أو TAP) ويطلق **تنبيهاً** فقط، ولا يستطيع إيقاف الـ Packet لأنها مرت أصلاً. **الـ IPS** يعمل **مضمّناً (Inline)** في مسار الحركة، فيستطيع **إسقاط** الـ Packet أو إعادة تعيين الاتصال (TCP Reset) أو حظر المصدر. أمثلة: **Snort** (الذي تملكه Cisco ويُستخدم محركاً في Cisco Secure Firewall Threat Defense — FTD)، و**Suricata**، و**Zeek** (أداة مراقبة شبكية تنتج سجلات وصفية غنية أكثر منها نظام تواقيع).

**ما يميز حدث الـ IDS/IPS:**

- **معرف التوقيع** (SID في Snort/Suricata، مع GID والمراجعة rev): مثل `[1:2100498:7]`.
- **رسالة التوقيع** (`msg`) التي تصف الهجوم.
- **التصنيف والأولوية** (`classtype` وPriority).
- **الـ 5-tuple:** العنوان والـ Port للمصدر والوجهة والبروتوكول.
- **الإجراء:** `allowed`/`alert` في الـ IDS، أو `blocked`/`drop` في الـ IPS.
- غالباً **الـ Payload** أو جزء منه، أو PCAP Link للحدث.

**طرق الكشف:** بالتواقيع (Signature-based)، وبالشذوذ عن خط أساس (Anomaly-based)، وبالـ Policy (مخالفة قاعدة سلوك محددة)، وبالسمعة. وقاعدة Snort/Suricata تتكون من **Header** (الإجراء، والبروتوكول، والعناوين، والـ Ports، والاتجاه) و**خيارات** بين قوسين (`msg`، `content`، `flow`، `sid`...).

| الحقل في السجل | يدل على |
|---|---|
| `[**] [1:9000002:1] ... [**]` | صيغة `fast.log` في Snort/Suricata |
| `"event_type":"alert"` و`"signature_id"` | صيغة EVE JSON في Suricata |
| `Classification: Attempted Information Leak` | تصنيف `classtype` |
| `"action":"blocked"` | الـ IPS أسقط الحركة |

```mermaid
flowchart LR
    subgraph IDS["IDS (Passive)"]
        SW["Switch SPAN/TAP"] -->|"نسخة"| S1["مستشعر"] --> A1["تنبيه فقط"]
    end
    subgraph IPS["IPS (Inline)"]
        I1["داخل"] --> S2["IPS"] --> O1["خارج"]
        S2 --> A2["تنبيه + إسقاط"]
    end
```

#### مثال عملي

شغّلنا Suricata 7.0.3 على PCAP اصطناعي بقواعد مختبرية بسيطة (نُفذت فعلاً على PCAP اصطناعي)، ومنها قاعدة مسح:

```text
alert tcp $EXTERNAL_NET any -> $HOME_NET any (msg:"LAB Possible SYN scan"; flags:S,12; threshold:type both, track by_src, count 5, seconds 10; classtype:attempted-recon; sid:9000002; rev:1;)
```

الناتج في `fast.log`:

```text
01/01/2026-00:00:00.250000  [**] [1:9000002:1] LAB Possible SYN scan [**] [Classification: Attempted Information Leak] [Priority: 2] {TCP} 203.0.113.66:61000 -> 10.10.30.5:443
```

ونفس الحدث في `eve.json` (مقتطف من سطر حقيقي لتنبيه DNS من التشغيل نفسه):

```json
{"timestamp":"2026-01-01T00:00:00.030000+0000","event_type":"alert","src_ip":"10.10.20.15","src_port":53111,
 "dest_ip":"10.10.0.53","dest_port":53,"proto":"UDP",
 "alert":{"action":"allowed","gid":1,"signature_id":9000003,"rev":1,
          "signature":"LAB DNS query for updates.example.com","category":"","severity":3},
 "dns":{"query":[{"type":"query","id":6699,"rrname":"updates.example.com","rrtype":"A"}]},"app_proto":"dns"}
```

القراءة: صيغة `[gid:sid:rev]` والـ Classification والـ Priority تدل فوراً على Snort/Suricata. والحقل `"action":"allowed"` يعني أن المحرك يعمل كـ IDS (أو أن القاعدة `alert` لا `drop`)، فالحركة لم تُمنع.

#### الأخطاء الشائعة

- **ظن أن الـ IDS يمنع:** هو ينبه فقط؛ المنع للـ IPS المضمّن.
- **الخلط بين تنبيه IDS وسجل Firewall:** الـ Firewall يسجل قرار سماح/منع وفق قاعدة وصول، والـ IDS يسجل تطابق توقيع هجوم.
- **وضع IPS بتواقيع كثيرة على وضع الإسقاط فوراً** فيقطع حركة مشروعة؛ يبدأ عادة بوضع الكشف ثم يُضبط.
- **تجاهل حقل الاتجاه** في القاعدة فيُفهم المصدر والوجهة بالعكس.
- **إهمال أن الـ IDS لا يرى داخل TLS** دون فك تشفير.

#### استكشاف الأعطال

1. **لا تنبيهات إطلاقاً:** تحقق من أن المستشعر يستقبل الحركة (`tcpdump -i <iface> -c 10`)، ومن تعريف `HOME_NET` الصحيح، ومن تحميل القواعد دون أخطاء في سجل البدء.
2. **تنبيه يُطلق على حركة مشروعة:** اقرأ القاعدة ونص الـ Payload، ثم اضبط بـ `threshold` أو `suppress` أو استثنِ المصدر.
3. **IPS يسقط حركة تطبيق مهم:** حدد الـ SID من السجل وغيّر إجراءه إلى تنبيه مؤقتاً مع فتح تذكرة ضبط.
4. **قاعدة HTTP لا تطابق:** تحقق من اتجاه الـ Header و`flow:to_client`/`to_server` (اكتشفنا في التجربة نفسها أن قاعدة كُتب اتجاهها بالعكس لم تطابق حتى صُححت).

#### نقاط مهمة للامتحان

- الـ IDS سلبي ينبه، والـ IPS مضمّن يمنع.
- علامات حدث IDS/IPS: SID، ورسالة توقيع، وClassification، وPriority، وPayload.
- Snort وSuricata محركا تواقيع؛ وSnort هو محرك الفحص في Cisco Secure Firewall (FTD).
- الكشف: بالتواقيع، أو الشذوذ، أو الـ Policy، أو السمعة.
- قاعدة Snort: Header (إجراء، بروتوكول، عناوين، Ports، اتجاه) + خيارات.

#### أسئلة مراجعة

1. سجل يحتوي `[1:2019401:3] ET POLICY ... [Classification: Potential Corporate Privacy Violation] [Priority: 1]`. ما التقنية المصدر؟
   <details><summary>الإجابة</summary>IDS/IPS بمحرك Snort أو Suricata (صيغة gid:sid:rev والتصنيف والأولوية).</details>
2. لماذا لا يستطيع الـ IDS المتصل بـ SPAN أن يمنع الهجوم؟
   <details><summary>الإجابة</summary>لأنه يستقبل نسخة من الحركة بينما الأصل يمر في طريقه؛ فلا يملك وسيلة لإسقاط الـ Packet الأصلية.</details>
3. ما الحقل في EVE JSON الذي يبين هل منع المحرك الحركة؟
   <details><summary>الإجابة</summary>الحقل `alert.action` (allowed أو blocked).</details>
4. ما جزءا قاعدة Snort/Suricata؟
   <details><summary>الإجابة</summary>الـ Header (الإجراء والبروتوكول والعناوين والـ Ports والاتجاه) والخيارات بين القوسين (msg وcontent وsid وغيرها).</details>
5. ما الفرق بين الكشف بالتوقيع والكشف بالشذوذ؟
   <details><summary>الإجابة</summary>التوقيع يطابق نمط هجوم معروف؛ والشذوذ يقارن الحركة بخط أساس طبيعي وينبه على الانحراف، فيكشف الجديد مع إيجابيات كاذبة أكثر.</details>

#### اللابات وبنك الأسئلة

- [وحدة CCNA Cybersecurity 04: تحليل التسلل عبر الشبكة](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/README.md).
- الأساسيات: [2.3 البنية التحتية للشبكة: IDS وIPS في كتاب CCST](../ccst-cybersecurity-100-160/02-network-security-concepts.md#topic-2.3).
- [Lab: Event sources and alert verdicts: map IDS, firewall, app-control, proxy, AV and NetFlow events and classify them](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-02-event-sources-and-alert-verdicts/README.md) — المستوى الأساسي.
- [Lab: Multi-source alert triage: correlate IDS, proxy, firewall, AV, NetFlow and Sysmon in one UTC timeline](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-05-multi-source-alert-triage/README.md) — المستوى المتوسط.
- [Lab: Sensor placement and visibility: tagged SPAN vs edge TAP, NAT, tunnels, SPAN loss and Flexible NetFlow](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-06-sensor-placement-and-visibility/README.md) — المستوى المتوسط.
- [Lab: Multi-stage intrusion reconstruction: phishing to exfiltration with file carving, XOR decoding, YARA and one UTC timeline](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-08-multi-stage-intrusion-reconstruction/README.md) — المستوى المتقدم.
- [Lab: Detection tuning and verdict metrics: score IDS, proxy, AV, NetFlow and firewall models against labelled traffic](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-09-detection-tuning-and-verdict-metrics/README.md) — المستوى المتقدم.
- بنك الأسئلة: [23 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/ccnacbr-200-201-v1.2/4.1.a.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).

<a id="topic-4.1.b"></a>
### 4.1.b — ربط الأحداث بمصدرها: الـ Firewall

#### الشرح

**الـ Firewall** يطبق **Policy وصول**: يسمح أو يمنع الاتصالات حسب العناوين والـ Ports والبروتوكولات (وفي الجيل التالي حسب التطبيق والمستخدم والسمعة). وسجلاته تتميز بأنها تصف **قراراً على اتصال** وفق **قاعدة**، لا تطابق توقيع هجوم. وحدث الـ Firewall النموذجي يحوي: الوقت، والجهاز، ورقم الرسالة أو نوعها، والإجراء (Permit/Deny أو Built/Teardown)، والـ 5-tuple، و**اسم الـ Interface أو المنطقة** (inside/outside/dmz)، واسم القاعدة أو الـ ACL، وأحياناً عناوين الـ NAT والحجم والمدة.

**صيغ شائعة تعرف بها المصدر:**

- **Cisco ASA:** رسائل Syslog تبدأ بـ `%ASA-<severity>-<message-id>`، مثل `%ASA-6-302013` (بناء اتصال TCP)، و`%ASA-6-302014` (إنهاؤه مع المدة والبايتات)، و`%ASA-4-106023` (منع بالـ ACL)، و`%ASA-6-305011` (ترجمة NAT ديناميكية).
- **Cisco Secure Firewall (FTD) عبر FMC:** أحداث اتصال (Connection events) بحقول مثل Action وAccess Control Rule وApplication وURL وUser وIntrusion events منفصلة.
- **iptables/nftables:** سطور النواة بالـ Prefix المعرفة (`IN= OUT= SRC= DST= PROTO= SPT= DPT=`).
- **Windows Firewall:** ملف `pfirewall.log` بحقول `date time action protocol src-ip dst-ip src-port dst-port ...`.

**ما يخبرك به سجل الـ Firewall وما لا يخبرك:** يخبرك بمن اتصل بمن، ومتى، وهل سُمح، وكم دام وكم نقل. ولا يخبرك بمحتوى الاتصال (ما لم يكن NGFW بفحص تطبيقات). لذلك سجل الـ Firewall ممتاز لـ **تأكيد** الاتصالات (دليل معزز) ولكشف المسح (كثير من Deny) والاتصالات الصادرة غير المعتادة.

| الرسالة/الحقل | المعنى |
|---|---|
| `%ASA-6-302013 Built inbound/outbound TCP connection` | بدء Session مسموح بها وحالتها في جدول الاتصالات |
| `%ASA-6-302014 Teardown ... duration ... bytes ...` | انتهاء الـ Session مع مدتها وحجمها |
| `%ASA-4-106023 Deny tcp src outside:... by access-group "OUTSIDE_IN"` | منع بقاعدة ACL مسماة |
| `%ASA-2-106001 Inbound TCP connection denied ... flags SYN` | منع اتصال وارد |
| `action=DROP` / `Deny` / `block` | قرار المنع في منتجات أخرى |

```mermaid
flowchart LR
    C["10.10.20.15"] -->|"inside"| FW{"Firewall\nACL + Stateful + NAT"}
    FW -->|"outside, NAT 203.0.113.10"| S["198.51.100.23:443"]
    FW --> LOG["Syslog: Built / Teardown / Deny"]
```

#### مثال عملي

مقتطف Syslog بصيغة Cisco ASA (مخرجات تمثيلية):

```text
Mar 14 2026 09:30:01: %ASA-4-106023: Deny tcp src outside:203.0.113.66/61000 dst dmz:10.10.30.5/23 by access-group "OUTSIDE_IN" [0x0, 0x0]
Mar 14 2026 09:30:01: %ASA-4-106023: Deny tcp src outside:203.0.113.66/61000 dst dmz:10.10.30.5/445 by access-group "OUTSIDE_IN" [0x0, 0x0]
Mar 14 2026 09:30:02: %ASA-6-302013: Built inbound TCP connection 77120 for outside:203.0.113.66/61000 (203.0.113.66/61000) to dmz:10.10.30.5/443 (198.51.100.5/443)
Mar 14 2026 09:30:02: %ASA-6-302014: Teardown TCP connection 77120 for outside:203.0.113.66/61000 to dmz:10.10.30.5/443 duration 0:00:00 bytes 0 TCP Reset-O
```

التفسير: العنوان `203.0.113.66` جرب عدة Ports على Server في الـ DMZ فمُنع على 23 و445 بالـ ACL `OUTSIDE_IN`، وسُمح على 443 (الـ Server منشور عبر NAT ثابت إلى `198.51.100.5`)، لكن الـ Session انتهت فوراً بـ 0 بايت وReset من الخارج (`Reset-O`): نمط مسح SYN يرسل RST بعد SYN-ACK. المصدر: **Firewall** (لا IDS)، لأن السطور قرارات ACL وبناء Sessions.

#### الأخطاء الشائعة

- **تفسير «Built» كتأكيد على هجوم ناجح:** هو فقط سماح ببدء Session؛ الحجم والمدة يكشفان ما حدث بعدها.
- **نسيان الـ NAT:** العنوان المترجم في السجل قد لا يكون عنوان الجهاز الحقيقي.
- **الخلط بين `Reset-O` و`Reset-I`:** الأول من جهة الـ Interface الخارجية، والثاني من الداخلية.
- **تسجيل الـ Deny فقط:** يفقد التحقيق القدرة على رؤية الاتصالات المسموحة المريبة.
- **مستوى تسجيل منخفض** (مثلاً 4) لا يُظهر رسائل البناء والإنهاء (مستوى 6).

#### استكشاف الأعطال

1. **لا ترى الـ Sessions المسموحة:** ارفع مستوى `logging trap` إلى informational (6) لـ Syslog Server، مع مراعاة الحجم.
2. **عنوان في السجل لا يطابق أي جهاز:** ابحث في رسائل NAT (`305011` وما شابه) عن الترجمة في ذلك الوقت.
3. **منع غير متوقع:** استخدم أداة تتبع الـ Packet في المنتج (مثل `packet-tracer` في ASA/FTD) لمعرفة القاعدة التي تمنع.
4. **أوقات السجلات لا تطابق الـ SIEM:** تحقق من إعداد `logging timestamp` والمنطقة الزمنية وNTP.

#### نقاط مهمة للامتحان

- سجل الـ Firewall = قرار سماح/منع على اتصال وفق قاعدة، مع Interfaces/مناطق.
- صيغة `%ASA-x-xxxxxx` تدل على Cisco ASA؛ 302013/302014 بناء/إنهاء، و106023 منع بالـ ACL.
- لا يحتوي عادة الـ Payload؛ ممتاز للتأكيد ولكشف المسح والاتصالات الصادرة.
- حجم الـ Session ومدتها في رسالة الإنهاء مفتاح لكشف التسريب أو الفشل.
- الـ NGFW يضيف التطبيق والمستخدم والـ URL.

#### أسئلة مراجعة

1. ما المصدر المرجح لسطر يبدأ بـ `%ASA-4-106023: Deny tcp src outside:...`؟
   <details><summary>الإجابة</summary>Cisco ASA Firewall، رسالة منع بقاعدة ACL (access-group).</details>
2. لماذا لا يكفي سجل الـ Firewall لإثبات أن هجوم حقن SQL نجح؟
   <details><summary>الإجابة</summary>لأنه يسجل الاتصال وقراره وحجمه دون محتوى الـ Request والرد؛ تحتاج سجلات الويب أو الـ IDS أو PCAP.</details>
3. Session Teardown بمدة 6 ساعات و4 GB من Server داخلي إلى عنوان خارجي غير معروف. ما الذي يوحي به؟
   <details><summary>الإجابة</summary>تسريب بيانات محتمل أو قناة C2 طويلة، يستدعي التحقيق.</details>
4. ما الفرق بين رسالة 302013 و302014 في ASA؟
   <details><summary>الإجابة</summary>302013 بناء اتصال TCP، و302014 إنهاؤه مع المدة وعدد البايتات وسبب الإنهاء.</details>
5. عشرات رسائل Deny من مصدر واحد إلى Ports متتالية على Server واحد. ماذا يحدث؟
   <details><summary>الإجابة</summary>مسح Ports (استطلاع) من ذلك المصدر.</details>

#### اللابات وبنك الأسئلة

- [وحدة CCNA Cybersecurity 04: تحليل التسلل عبر الشبكة](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/README.md).
- الأساسيات: [2.5 الـ ACL والـ Firewall في كتاب CCST](../ccst-cybersecurity-100-160/02-network-security-concepts.md#topic-2.5).
- [Lab: Event sources and alert verdicts: map IDS, firewall, app-control, proxy, AV and NetFlow events and classify them](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-02-event-sources-and-alert-verdicts/README.md) — المستوى الأساسي.
- [Lab: Packet filter vs stateful vs DPI, SPAN/TAP vs inline IPS, and full PCAP vs NetFlow from the same traffic](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-03-firewall-types-taps-and-flow-data/README.md) — المستوى الأساسي.
- [Lab: Multi-source alert triage: correlate IDS, proxy, firewall, AV, NetFlow and Sysmon in one UTC timeline](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-05-multi-source-alert-triage/README.md) — المستوى المتوسط.
- [Lab: Sensor placement and visibility: tagged SPAN vs edge TAP, NAT, tunnels, SPAN loss and Flexible NetFlow](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-06-sensor-placement-and-visibility/README.md) — المستوى المتوسط.
- [Lab: Multi-stage intrusion reconstruction: phishing to exfiltration with file carving, XOR decoding, YARA and one UTC timeline](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-08-multi-stage-intrusion-reconstruction/README.md) — المستوى المتقدم.
- [Lab: Detection tuning and verdict metrics: score IDS, proxy, AV, NetFlow and firewall models against labelled traffic](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-09-detection-tuning-and-verdict-metrics/README.md) — المستوى المتقدم.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/ccnacbr-200-201-v1.2/4.1.b.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).

<a id="topic-4.1.c"></a>
### 4.1.c — ربط الأحداث بمصدرها: التحكم في تطبيقات الشبكة (Network application control)

#### الشرح

**التحكم في تطبيقات الشبكة (Network application control)**، ويُسمى أيضاً **رؤية التطبيقات والتحكم بها (AVC — Application Visibility and Control)**، قدرة في الـ Firewalls من الجيل التالي (NGFW) وبعض الـ Routers تتعرف على **التطبيق الفعلي** في الحركة بغض النظر عن الـ Port: Facebook وTeams وBitTorrent وTOR وSSH وأدوات التحكم عن بعد، وتطبق عليه Policy (سماح، منع، تحديد سرعة، تسجيل). الفكرة أن Port 443 وحده لا يخبرك شيئاً؛ مئات التطبيقات تعمل عليه.

**كيف يتعرف على التطبيق؟**

- **تواقيع التطبيقات (App-ID / Application detectors):** أنماط في أول Packets من الـ Session، وحقول بروتوكولية (مثل SNI في TLS، وHost في HTTP، وبصمات الـ Handshake).
- **الفحص العميق للـ Packets (DPI)** وتحليل السلوك (حجم وتوقيت Packets للتطبيقات المشفرة).
- **في Cisco:** محرك **NBAR2** (Network-Based Application Recognition) في الـ Routers وCatalyst، و**OpenAppID** وكاشفات التطبيقات في Cisco Secure Firewall (FTD)، حيث تظهر في الأحداث حقول **Application Protocol** و**Client Application** و**Web Application** مع **Application Risk** و**Business Relevance**.

**ما يميز حدث التحكم في التطبيقات:** اسم التطبيق (وليس فقط الـ Port)، وفئته (Category: P2P، Social، Remote Access، Anonymizer)، ودرجة خطورته، والإجراء الذي اتخذته الـ Policy، واسم القاعدة. فإذا رأيت سجلاً يقول «Application: BitTorrent, Action: Block» على Port 443 فهو بالتأكيد من التحكم في التطبيقات، لا من Firewall تقليدي.

**قيمته الأمنية:** كشف **Tunnels التهرب** (مثل SSH أو DNS tunneling على Ports غير معتادة)، ومنع أدوات الوصول عن بعد غير المعتمدة (التي يستخدمها المهاجمون للبقاء)، ومنع أدوات الإخفاء مثل TOR، وكشف **الـ Shadow IT** (خدمات تخزين سحابي غير معتمدة).

| المصدر | ما يقوله السجل | مثال |
|---|---|---|
| Firewall تقليدي | TCP 443 مسموح | `Built outbound TCP ... /443` |
| التحكم في التطبيقات | التطبيق = TOR، الخطورة عالية، ممنوع | `Application: Tor, Risk: Very High, Action: Block` |
| IDS | توقيع هجوم داخل الـ Session | `ET TROJAN ...` |

```mermaid
flowchart LR
    P["جلسة TCP/443"] --> D["DPI + App detectors\n(SNI، Handshake، سلوك)"]
    D --> A{"التطبيق؟"}
    A -->|"Microsoft 365"| AL["سماح"]
    A -->|"Tor / Anonymizer"| BL["منع + تسجيل"]
    A -->|"تخزين سحابي غير معتمد"| LIM["تنبيه أو منع الرفع"]
```

#### مثال عملي

حدث اتصال من Cisco Secure Firewall كما يظهر في FMC (حقول تمثيلية مختصرة):

```text
First Packet     : 2026-03-14 11:02:17
Action           : Block
Reason           : Application Blocked
Initiator IP     : 10.10.20.44
Responder IP     : 198.51.100.120
Responder Port   : 443 / tcp
Application Protocol : HTTPS
Client           : Tor Browser
Web Application  : Tor
Application Risk : Very High
Business Relevance : Very Low
Access Control Rule : Block-Anonymizers
```

وعلى Router بـ NBAR2، يظهر في التقارير أو NetFlow v9/IPFIX اسم التطبيق بدل الـ Port فقط (مخرجات تمثيلية):

```text
Router# show ip nbar protocol-discovery interface GigabitEthernet0/0/1 top-n 3
 Protocol                 Input Packet Count   Output Packet Count
                          Input Byte Count     Output Byte Count
 ------------------------ -------------------- --------------------
 ssl                      1825123              1530021
                          1412883112           211003291
 ms-teams                 422991               401220
 bittorrent               88123                90122
```

التفسير: جهاز `10.10.20.44` حاول استخدام TOR فمُنع بقاعدة مخصصة للتطبيقات، ويجب التحقيق لماذا يستخدمه (تجاوز للـ Policy أم أداة مهاجم). ووجود BitTorrent على Router الفرع مخالفة استخدام.

#### الأخطاء الشائعة

- **الاعتماد على الـ Port لتحديد التطبيق** («443 = ويب آمن») بينما يمر عليه أي شيء.
- **الخلط بين التحكم في التطبيقات والـ IDS:** الأول يحدد **ما هو** التطبيق، والثاني يحدد **هل فيه هجوم**.
- **منع تطبيقات بناءً على الفئة دون تجربة** فتتعطل خدمات أعمال تقع في الفئة نفسها.
- **نسيان أن التعرف يحتاج عدة Packets:** الـ Packets الأولى قد تمر قبل تحديد التطبيق.
- **تجاهل التطبيقات المشفرة الجديدة** (QUIC/HTTP3) التي قد تتجاوز بعض الكاشفات إن لم تُحجب أو تُدعم.

#### استكشاف الأعطال

1. **تطبيق لا يُتعرف عليه (Unknown):** حدّث Packet كاشفات التطبيقات (VDB في FTD أو NBAR2 Protocol Pack)، أو أنشئ كاشفاً مخصصاً.
2. **منع تطبيق أعمال بالخطأ:** راجع الحدث لمعرفة القاعدة والفئة، وأضف قاعدة سماح أدق قبلها.
3. **TOR يمر رغم المنع:** تحقق من أن الحركة تمر بالجهاز فعلاً، ومن منع الـ Bridges والنقل المموه، وأضف قوائم عناوين خروج TOR من الاستخبارات.
4. **QUIC يتجاوز الفحص:** امنع UDP/443 لإجبار المتصفحات على الرجوع إلى TLS عبر TCP حيث يعمل الفحص.

#### نقاط مهمة للامتحان

- التحكم في التطبيقات يتعرف على التطبيق الفعلي بغض النظر عن الـ Port ويطبق عليه Policy.
- يعتمد على DPI وكاشفات التطبيقات وحقول مثل SNI.
- Cisco: NBAR2 على الـ Routers، وOpenAppID/Application detectors في Secure Firewall مع Risk وBusiness Relevance.
- حدثه يذكر اسم التطبيق وفئته وخطورته والإجراء.
- يكشف الـ Tunnels وأدوات الوصول عن بعد غير المعتمدة والـ Anonymizers.

#### أسئلة مراجعة

1. سجل يقول «Application: TeamViewer, Category: Remote Administration, Action: Block» على Port 443. ما التقنية المصدر؟
   <details><summary>الإجابة</summary>التحكم في تطبيقات الشبكة (AVC) في NGFW، لأنه حدد التطبيق لا الـ Port فقط.</details>
2. لماذا لا يكفي منع الـ Ports لمنع TOR؟
   <details><summary>الإجابة</summary>لأن TOR يستطيع العمل على Port 443 أو غيره ويحاكي حركة TLS، فيلزم التعرف على التطبيق بالكاشفات والسمعة.</details>
3. ما محرك التعرف على التطبيقات في Cisco IOS XE؟
   <details><summary>الإجابة</summary>NBAR2 (Network-Based Application Recognition).</details>
4. ما الفرق بين حدث تحكم في التطبيقات وتنبيه IPS؟
   <details><summary>الإجابة</summary>الأول يصنف الحركة حسب التطبيق ويطبق Policy الاستخدام؛ الثاني يطابق توقيع هجوم أو استغلال داخل الحركة.</details>
5. كيف يساعد التحكم في التطبيقات على كشف Shadow IT؟
   <details><summary>الإجابة</summary>يُظهر استخدام خدمات وتطبيقات سحابية غير معتمدة بالاسم، فيمكن مراقبتها أو منعها.</details>

#### اللابات وبنك الأسئلة

- [وحدة CCNA Cybersecurity 04: تحليل التسلل عبر الشبكة](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/README.md).
- [Lab: Event sources and alert verdicts: map IDS, firewall, app-control, proxy, AV and NetFlow events and classify them](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-02-event-sources-and-alert-verdicts/README.md) — المستوى الأساسي.
- [Lab: Packet filter vs stateful vs DPI, SPAN/TAP vs inline IPS, and full PCAP vs NetFlow from the same traffic](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-03-firewall-types-taps-and-flow-data/README.md) — المستوى الأساسي.
- [Lab: Multi-source alert triage: correlate IDS, proxy, firewall, AV, NetFlow and Sysmon in one UTC timeline](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-05-multi-source-alert-triage/README.md) — المستوى المتوسط.
- [Lab: Sensor placement and visibility: tagged SPAN vs edge TAP, NAT, tunnels, SPAN loss and Flexible NetFlow](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-06-sensor-placement-and-visibility/README.md) — المستوى المتوسط.
- [Lab: Detection tuning and verdict metrics: score IDS, proxy, AV, NetFlow and firewall models against labelled traffic](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-09-detection-tuning-and-verdict-metrics/README.md) — المستوى المتقدم.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/ccnacbr-200-201-v1.2/4.1.c.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).

<a id="topic-4.1.d"></a>
### 4.1.d — ربط الأحداث بمصدرها: سجلات الـ Proxy (Proxy logs)

#### الشرح

**الـ Proxy** (Agent الويب، Web Proxy) وسيط يمر عبره تصفح المستخدمين: يستقبل طلب الـ Client، ويطلب الصفحة نيابة عنه، ويطبق Policies (فئات المواقع، والسمعة، ومنع الملفات، وفحص البرامج الضارة)، ويسجل كل طلب. أمثلته: **Cisco Secure Web Appliance** (المعروف سابقاً بـ WSA)، وSquid مفتوح المصدر، وخدمات الويب الآمنة السحابية (مثل Cisco Umbrella SIG). ويعمل بطريقتين: **صريح (Explicit)** حيث يُعد المتصفح لاستخدامه، و**شفاف (Transparent)** حيث تُعاد توجيه الحركة إليه (مثلاً عبر WCCP) دون علم الـ Client.

**ما يميز سجل الـ Proxy عن سجل الـ Firewall:** يحتوي **الـ URL الكامل** (لـ HTTP، ولـ HTTPS إن كان يفك التشفير؛ وإلا فالنطاق من CONNECT أو SNI)، و**طريقة HTTP** (GET/POST/CONNECT)، و**رمز الحالة**، و**نوع المحتوى (MIME)**، و**User-Agent**، و**اسم المستخدم** المصادق عليه، و**فئة الموقع** و**درجة السمعة** و**قرار الـ Policy**.

**صيغة Squid النموذجية (native access.log):**

```text
time.ms  elapsed  client  code/status  bytes  method  URL  user  hierarchy/peer  content-type
```

**ماذا تكشف سجلات الـ Proxy؟**

- **Beaconing:** طلبات منتظمة إلى النطاق نفسه كل N ثانية بأحجام متقاربة.
- **تنزيل ملفات تنفيذية** (`application/x-dosexec`، `.exe`، `.ps1`) من مواقع جديدة أو غير مصنفة.
- **رفع كبير (POST)** إلى مواقع تخزين أو Paste.
- **User-Agent غريب:** `python-requests` أو `curl` أو `PowerShell` من حاسوب موظف، أو User-Agent فارغ.
- **مواقع بفئات خطرة:** Malware، Phishing، Newly Registered Domain.
- **طلبات إلى IP مباشر** بدل نطاق.

| الحقل | قيمته في التحقيق |
|---|---|
| المستخدم | يربط الحدث بشخص لا بجهاز فقط |
| URL والطريقة | ما الذي طُلب ورُفع |
| الحالة والحجم | هل نجح وكم نُقل |
| نوع المحتوى | ملف تنفيذي؟ أرشيف؟ |
| User-Agent | أي برنامج قام بالطلب |
| الفئة/السمعة/القرار | ماذا قرر الـ Proxy ولماذا |

```mermaid
sequenceDiagram
    participant C as Client 10.10.20.15
    participant P as Web Proxy
    participant S as Server خارجي
    C->>P: GET http://198.51.100.23/a.bin
    P->>P: فئة؟ سمعة؟ فحص ملف؟
    alt مسموح
        P->>S: GET /a.bin
        S-->>P: 200 application/octet-stream
        P-->>C: 200 + الملف
    else ممنوع
        P-->>C: 403 صفحة حظر
    end
    P->>P: تسجيل: user, URL, status, bytes, UA, decision
```

#### مثال عملي

مقتطف بصيغة Squid الأصلية (مخرجات تمثيلية):

```text
1773480181.112   2310 10.10.20.15 TCP_MISS/200 221581 GET http://198.51.100.23/a.bin fatima HIER_DIRECT/198.51.100.23 application/octet-stream
1773480241.507    188 10.10.20.15 TCP_TUNNEL/200 4877 CONNECT cdn-update.example.net:8443 fatima HIER_DIRECT/198.51.100.23 -
1773480301.498    191 10.10.20.15 TCP_TUNNEL/200 4869 CONNECT cdn-update.example.net:8443 fatima HIER_DIRECT/198.51.100.23 -
1773480361.503    187 10.10.20.15 TCP_TUNNEL/200 4881 CONNECT cdn-update.example.net:8443 fatima HIER_DIRECT/198.51.100.23 -
```

التحليل: المستخدمة `fatima` من `10.10.20.15` نزّلت ملفاً ثنائياً من IP مباشر (`TCP_MISS/200`، حوالي 221 KB)، ثم بدأت اتصالات `CONNECT` إلى Port غير قياسي كل **60 ثانية** تقريباً (فرق الطوابع الزمنية) بأحجام شبه ثابتة: **Beaconing**. المصدر واضح: **Proxy**، بدلالة الطريقة وكود Squid والمستخدم ونوع المحتوى. وبما أن HTTPS لم يُفك، لا نرى إلا النطاق والـ Port في CONNECT.

#### الأخطاء الشائعة

- **ظن أن الـ Proxy يرى مسار HTTPS دائماً:** دون فك TLS يرى النطاق (CONNECT/SNI) فقط.
- **إهمال الحركة التي لا تمر بالـ Proxy:** البرامج الضارة قد تتصل مباشرة إن سمح الـ Firewall بذلك؛ يجب منع الخروج المباشر.
- **تحويل الطابع الزمني الخاطئ:** صيغة Squid بالثواني منذ 1970 (Unix epoch) وبتوقيت UTC.
- **تجاهل User-Agent** وهو من أفضل مؤشرات البرامج غير المتصفحة.
- **الخلط بين سجل Proxy وسجل Web server:** الأول من جهة المستخدمين الصادرين، والثاني من جهة الـ Server الذي يُطلب منه.

#### استكشاف الأعطال

1. **لا يظهر المستخدم في السجل:** المصادقة غير مفعلة أو الحركة شفافة دون تعريف؛ اربط العنوان بالمستخدم عبر سجلات تسجيل الدخول.
2. **طلبات HTTPS تظهر كـ CONNECT فقط:** فعّل فك TLS للفئات المسموح بها قانونياً واستثنِ الفئات الحساسة (البنوك والصحة).
3. **أوقات غير مفهومة:** حوّل الـ Epoch (`date -u -d @1773480181`) وانتبه للمنطقة الزمنية.
4. **تطبيق يتعطل خلف الـ Proxy:** قد يرفض شهادة فك التشفير (Certificate pinning)؛ أضفه إلى قائمة عدم الفك.

#### نقاط مهمة للامتحان

- سجلات الـ Proxy تحتوي URL والطريقة والحالة ونوع المحتوى وUser-Agent والمستخدم والفئة والقرار.
- طلبات CONNECT تعني HTTPS نفقياً دون فك تشفير.
- Beaconing يظهر كطلبات منتظمة التوقيت والحجم.
- Cisco Secure Web Appliance (WSA سابقاً) وUmbrella SIG أمثلة على Proxies من Cisco.
- يربط الحدث بالمستخدم، ويكشف التنزيلات والرفع غير المعتاد.

#### أسئلة مراجعة

1. سجل يحتوي `TCP_DENIED/403 ... GET http://.../invoice.exe ... category=Malware`. ما المصدر؟
   <details><summary>الإجابة</summary>Web Proxy منع تنزيل ملف من موقع مصنف ضاراً.</details>
2. ماذا يعني ظهور `CONNECT example.net:443` في سجل الـ Proxy؟
   <details><summary>الإجابة</summary>الـ Client طلب Tunnel لـ HTTPS، والـ Proxy لم يفك التشفير فلا يرى إلا النطاق والـ Port.</details>
3. User-Agent بقيمة `WindowsPowerShell/5.1` من حاسوب محاسب. لماذا مريب؟
   <details><summary>الإجابة</summary>لأن الطلب جاء من PowerShell لا من متصفح، وهو نمط شائع لتنزيل الحمولات بالـ Scripts.</details>
4. كيف تكشف الـ Beaconing في سجلات الـ Proxy؟
   <details><summary>الإجابة</summary>بالبحث عن طلبات متكررة من الجهاز نفسه إلى الوجهة نفسها بفواصل زمنية منتظمة وأحجام متقاربة.</details>
5. ما الفرق بين الـ Proxy الصريح والشفاف؟
   <details><summary>الإجابة</summary>الصريح يُعد له المتصفح أو النظام مباشرة؛ الشفاف تُعاد إليه الحركة بالشبكة (مثل WCCP) دون إعداد على الـ Client.</details>

#### اللابات وبنك الأسئلة

- [وحدة CCNA Cybersecurity 04: تحليل التسلل عبر الشبكة](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/README.md).
- الأساسيات: [2.3 الـ Proxy server في كتاب CCST](../ccst-cybersecurity-100-160/02-network-security-concepts.md#topic-2.3).
- [Lab: Event sources and alert verdicts: map IDS, firewall, app-control, proxy, AV and NetFlow events and classify them](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-02-event-sources-and-alert-verdicts/README.md) — المستوى الأساسي.
- [Lab: Multi-source alert triage: correlate IDS, proxy, firewall, AV, NetFlow and Sysmon in one UTC timeline](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-05-multi-source-alert-triage/README.md) — المستوى المتوسط.
- [Lab: Detection tuning and verdict metrics: score IDS, proxy, AV, NetFlow and firewall models against labelled traffic](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-09-detection-tuning-and-verdict-metrics/README.md) — المستوى المتقدم.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/ccnacbr-200-201-v1.2/4.1.d.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).

<a id="topic-4.1.e"></a>
### 4.1.e — ربط الأحداث بمصدرها: مكافحة الفيروسات (Antivirus)

#### الشرح

تكلمنا في 3.1.b عن كيف تعمل مكافحة البرامج الضارة على الـ Host. هنا السؤال مختلف: **كيف تعرف أن حدثاً ما صادر من منتج مكافحة فيروسات**، سواء كان على الجهاز الطرفي، أو على **Gateway الشبكة** (Gateway antivirus) في Firewall أو Proxy أو Gateway بريد تفحص الملفات أثناء مرورها؟

**علامات حدث مكافحة الفيروسات:**

- **اسم التهديد** بصيغة تسمية المورد، مثل `Trojan:Win32/Agent.XYZ` أو `W32.Generic.Malware` أو `Eicar-Signature`.
- **مسار الملف** على الجهاز (`C:\Users\...\Downloads\file.exe`) أو اسم الملف في الـ Stream (لـ Gateway الشبكة).
- **Hash الملف** (غالباً SHA-256).
- **الإجراء:** Quarantined، Deleted، Cleaned، Blocked، أو Allowed/Detected-only.
- **محرك الكشف أو الأسلوب:** Signature، Heuristic، Cloud/Reputation، Machine learning، Behavioral.
- **اسم الجهاز والمستخدم والعملية** التي حاولت كتابة الملف أو تشغيله (على الجهاز).

**الفرق بين AV على الجهاز وعلى الشبكة:**

| الجانب | AV على الجهاز (Endpoint) | AV على الـ Gateway (Network) |
|---|---|---|
| ما يفحصه | ملفات على القرص والذاكرة والعمليات | ملفات أثناء نقلها (HTTP، SMTP، FTP، SMB) |
| HTTPS | يرى الملف بعد فك التشفير محلياً | يحتاج فك TLS ليرى الملف |
| السياق في السجل | المسار والمستخدم والعملية الأب | العناوين والـ URL والبروتوكول |
| مثال Cisco | Cisco Secure Endpoint | Malware Defense (AMP for Networks) في Secure Firewall، وفحص الملفات في Secure Email/Web |

في Cisco Secure Firewall تُسمى هذه **File and Malware events**: تذكر اسم الملف ونوعه وSHA-256 و**Disposition** (Clean، Malware، Unknown، Custom detection) والإجراء (Block Malware، Malware Cloud Lookup...)، وهي سجلات **مكافحة فيروسات شبكية** لا IPS.

**لماذا التمييز مهم؟** لأنك إذا رأيت حدث AV على الـ Gateway بإجراء «Detected» فقط فالملف وصل إلى الجهاز وربما شُغّل، فيجب التحقق من الـ Endpoint. وإن رأيت حدث AV على الجهاز بإجراء «Quarantined»، فالتساؤل: كيف وصل الملف؟ (البريد؟ الويب؟ USB؟) فتنتقل إلى سجلات الشبكة.

```mermaid
flowchart LR
    W["Server ويب ضار"] -->|"HTTP: invoice.exe"| NG["Firewall/Proxy\nNetwork AV / File policy"]
    NG -->|"Malware event: Block"| X["توقف هنا"]
    NG -->|"Unknown: Allow"| EP["Endpoint AV / EDR"]
    EP -->|"Quarantine"| Q["حجر + حدث"]
```

#### مثال عملي

حدثان لنفس الملف من مصدرين (مخرجات تمثيلية):

```text
# Network file/malware event (Secure Firewall-style)
Time: 2026-03-14 09:41:58  Action: Malware Cloud Lookup  Disposition: Unknown
Sending IP: 198.51.100.23  Receiving IP: 10.10.20.15  Protocol: HTTP
File Name: a.bin  File Type: MSEXE  SHA256: 9b2d4f6a...e0b2d  URI: http://198.51.100.23/a.bin

# Endpoint AV event (Defender-style, Event ID 1116 then 1117)
Name: Trojan:Win32/Agent.LAB  Severity: Severe  Category: Trojan
Path: file:_C:\Users\fatima\AppData\Local\Temp\rt.exe
Detection Origin: Local machine  Detection Type: Concrete  Detection Source: Real-Time Protection
Process Name: C:\Windows\System32\WindowsPowerShell\v1.0\powershell.exe
Action: Quarantine  Action Status: No additional actions required
```

القراءة: الـ Gateway رأت الملف لكن حكمه «Unknown» فسمحت به (لم يكن معروفاً بعد)، ثم على الجهاز كُتب باسم `rt.exe` بواسطة PowerShell، فكشفه الـ AV المحلي وحجره. المصدران كلاهما «مكافحة فيروسات»: الأول شبكي، والثاني على الـ Host؛ والـ Hash الواحد يربطهما.

#### الأخطاء الشائعة

- **اعتبار حدث «Detected» كأن التهديد انتهى:** تحقق من الإجراء؛ الكشف دون حجر يعني أن الملف ما زال موجوداً.
- **الخلط بين حدث ملف/برنامج ضار وتنبيه IPS** في الـ Firewall نفسه؛ الأول يتعلق بملف كامل وحكمه، والثاني بتوقيع هجوم في الحركة.
- **تجاهل حكم «Unknown»:** ليس «Clean»؛ قد يتغير لاحقاً (تحليل رجعي).
- **عدم الربط بالـ Hash** بين أحداث الشبكة والجهاز.
- **نسيان أن الـ Gateway لا ترى الملفات داخل HTTPS** دون فك التشفير.

#### استكشاف الأعطال

1. **الـ AV الشبكي لا يُنتج أحداث ملفات:** تحقق من وجود File Policy مرتبطة بقاعدة الوصول، ومن الـ License، ومن فك TLS إن كانت الحركة مشفرة.
2. **حكم Unknown لكل الملفات:** تحقق من اتصال الجهاز بالسحابة للسمعة (DNS والـ Proxy والشهادات).
3. **AV الجهاز يحجر ثم يعود الملف:** ابحث عن المصدر الذي يعيد التنزيل (مهمة مجدولة، أو Script بقاء).
4. **تعارض الأسماء بين الموردين:** اعتمد على الـ Hash لا على اسم التهديد.

#### نقاط مهمة للامتحان

- حدث AV = اسم تهديد + ملف/مسار + Hash + إجراء (Quarantine/Delete/Block).
- AV على الجهاز يرى المسار والعملية والمستخدم؛ AV على الـ Gateway يرى العناوين والـ URL والبروتوكول.
- في Cisco Secure Firewall تُسمى File/Malware events مع Disposition (Clean/Malware/Unknown).
- «Detected» دون إجراء يعني أن الملف ما زال موجوداً.
- الـ Hash يربط الأحداث عبر المصادر.

#### أسئلة مراجعة

1. سجل يحتوي `Threat: Win.Trojan.Generic, Action: Quarantined, Path: C:\Users\...`. ما التقنية؟
   <details><summary>الإجابة</summary>مكافحة فيروسات على الجهاز الطرفي.</details>
2. حدث من الـ Firewall يحتوي اسم ملف ونوعه وSHA-256 وDisposition: Malware. هل هو IPS أم AV شبكي؟
   <details><summary>الإجابة</summary>AV شبكي (حدث ملف/برنامج ضار في File Policy)، لأنه يتعلق بالملف وحكمه لا بتوقيع هجوم.</details>
3. لماذا يجب التحقق من الجهاز بعد حدث شبكي بحكم Unknown وإجراء Allow؟
   <details><summary>الإجابة</summary>لأن الملف وصل إلى الجهاز وربما شُغّل؛ والحكم قد يتغير لاحقاً إلى Malware.</details>
4. ما أفضل حقل لربط حدث الـ AV الشبكي بحدث الـ AV على الجهاز؟
   <details><summary>الإجابة</summary>الـ Hash (SHA-256) للملف.</details>
5. ماذا يحتاج الـ AV الشبكي ليفحص ملفاً يُنزّل عبر HTTPS؟
   <details><summary>الإجابة</summary>فك تشفير TLS على الـ Gateway، وإلا لا يرى محتوى الملف.</details>

#### اللابات وبنك الأسئلة

- [وحدة CCNA Cybersecurity 04: تحليل التسلل عبر الشبكة](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/README.md).
- قسم مرتبط: [3.1.b مكافحة البرامج الضارة](03-host-based-analysis.md#topic-3.1.b).
- [Lab: Event sources and alert verdicts: map IDS, firewall, app-control, proxy, AV and NetFlow events and classify them](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-02-event-sources-and-alert-verdicts/README.md) — المستوى الأساسي.
- [Lab: Multi-source alert triage: correlate IDS, proxy, firewall, AV, NetFlow and Sysmon in one UTC timeline](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-05-multi-source-alert-triage/README.md) — المستوى المتوسط.
- [Lab: Multi-stage intrusion reconstruction: phishing to exfiltration with file carving, XOR decoding, YARA and one UTC timeline](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-08-multi-stage-intrusion-reconstruction/README.md) — المستوى المتقدم.
- [Lab: Detection tuning and verdict metrics: score IDS, proxy, AV, NetFlow and firewall models against labelled traffic](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-09-detection-tuning-and-verdict-metrics/README.md) — المستوى المتقدم.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/ccnacbr-200-201-v1.2/4.1.e.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).

<a id="topic-4.1.f"></a>
### 4.1.f — ربط الأحداث بمصدرها: بيانات المعاملات (NetFlow)

#### الشرح

**بيانات المعاملات (Transaction data)** في هذا السياق تعني سجلات التدفق: ملخص لكل محادثة دون محتواها، و**NetFlow** هو بروتوكول Cisco الأشهر لذلك، ومعياره المفتوح **IPFIX** (المبني على NetFlow v9). الـ Router أو الـ Switch أو الـ Firewall (المصدّر Exporter) يجمع الـ Packets في **تدفقات (Flows)** ويرسل سجلاتها إلى **مُجمِّع (Collector)** يحللها، مثل Cisco Secure Network Analytics (المعروف سابقاً بـ Stealthwatch).

**ما التدفق؟** مجموعة Packets تشترك في مفتاح، تقليدياً **7 حقول** في NetFlow v5: عنوان المصدر، وعنوان الوجهة، والـ Port المصدر، والـ Port الوجهة، والبروتوكول، و**ToS**، و**الـ Interface الداخلة**. وسجل التدفق يضيف: عدد الـ Packets والبايتات، ووقت البداية والنهاية، و**أعلام TCP المجمعة** (اتحاد كل الأعلام التي ظهرت)، والـ Next hop، وأرقام الـ AS. ويسمح v9/IPFIX بالـ Templates لحقول إضافية مثل اسم التطبيق من NBAR أو عناوين NAT.

**مفاهيم مهمة:**

- **التدفق أحادي الاتجاه** في NetFlow التقليدي: المحادثة الواحدة = تدفقان (ذهاب وإياب). أما **Flexible NetFlow** وبعض المجمعات فتربطهما.
- **مهلات الانتهاء:** تدفق نشط طويل يُصدَّر دورياً (Active timeout، مثل 1–30 دقيقة) وتدفق خامل يُصدَّر بعد Timeout (Inactive timeout، مثل 15 ثانية)، وتدفق TCP ينتهي بـ FIN/RST.
- **العينات (Sampled NetFlow):** في الشبكات الكبيرة يُؤخذ Packet واحد من كل N، فتضيع التدفقات القصيرة.
- **NSEL (NetFlow Security Event Logging)** في ASA: نسخة أمنية تصدر أحداث إنشاء وإنهاء ومنع.

**ما يميز سجل NetFlow كمصدر:** لا Payload، ولا أسماء مستخدمين أو URLs (إلا بامتدادات)، بل **أرقام**: عناوين، Ports، بايتات، Packets، مدد، أعلام. لذلك إذا رأيت جدولاً بهذه الحقول فقط، فهو NetFlow/IPFIX.

| ما يكشفه NetFlow | النمط |
|---|---|
| مسح Ports | مصدر واحد → وجهة واحدة، Ports كثيرة، تدفقات بـ 1–2 Packets وعلم S فقط أو SR |
| مسح شبكة (Sweep) | مصدر واحد → عناوين كثيرة على الـ Port نفسه |
| تسريب بيانات | بايتات صادرة كبيرة جداً من Server داخلي إلى عنوان خارجي |
| Beaconing | تدفقات صغيرة منتظمة إلى الوجهة نفسها |
| DDoS | آلاف المصادر → وجهة واحدة |
| الحركة الجانبية | اتصالات SMB/RDP بين حواسيب مستخدمين |

```mermaid
flowchart LR
    R1["Router (Exporter)"] -->|"UDP 2055 / 4739: سجلات التدفق"| COL["Collector / Secure Network Analytics"]
    SW["Switch (Exporter)"] --> COL
    FW["ASA NSEL"] --> COL
    COL --> AN["تحليل: Baseline، مسح، تسريب، Beaconing"]
```

#### مثال عملي

إعداد Flexible NetFlow مختصر على Router بـ IOS XE (مرجع إعداد، لم يُختبر على جهاز):

```text
flow exporter EXP-COLLECTOR
 destination 10.10.99.50
 source Loopback0
 transport udp 2055
 export-protocol netflow-v9
flow monitor MON-IPV4
 exporter EXP-COLLECTOR
 record netflow ipv4 original-input
 cache timeout active 60
interface GigabitEthernet0/0/1
 ip flow monitor MON-IPV4 input
```

مخرجات مجمع (بصيغة nfdump، تمثيلية):

```text
Date first seen          Duration Proto      Src IP Addr:Port          Dst IP Addr:Port   Flags Packets  Bytes Flows
2026-03-14 09:30:01.120     0.010 TCP     203.0.113.66:61000  ->    10.10.30.5:21    ....S.       1     58     1
2026-03-14 09:30:01.130     0.010 TCP     203.0.113.66:61000  ->    10.10.30.5:22    ...RS.       2    112     1
2026-03-14 09:30:01.150     0.010 TCP     203.0.113.66:61000  ->    10.10.30.5:23    ....S.       1     58     1
2026-03-15 02:14:09.331  1802.410 TCP     10.10.50.10:51544   ->  203.0.113.140:443  .AP.SF  1.9 M   2.6 G     1
```

السطور الثلاثة الأولى: مسح (Packet واحد بعلم SYN لكل Port؛ وعلى 22 ظهر RST بعد SYN لأن الماسح أنهى المحاولة). السطر الأخير: 2.6 GB صادرة من Server قاعدة البيانات خلال 30 دقيقة ليلاً.

#### الأخطاء الشائعة

- **توقع رؤية الـ Payload أو الـ URL في NetFlow:** ليس فيه محتوى.
- **نسيان أن التدفقات أحادية الاتجاه** فيُحسب حجم الرد على أنه اتصال مستقل.
- **الاعتماد على NetFlow مع العينات لكشف المسح البطيء:** التدفقات الصغيرة قد تضيع.
- **إهمال Timeout التدفق النشط:** تدفق طويل يظهر كعدة سجلات متتالية؛ اجمعها.
- **الخلط بين NetFlow وSNMP:** الـ SNMP يعطي عدادات الـ Interface الإجمالية لا المحادثات.

#### استكشاف الأعطال

1. **لا تصل سجلات إلى المجمع:** تحقق من الـ Port (2055/9995/4739 حسب الإعداد) في الـ Firewall، ومن `show flow exporter statistics`، ومن تطابق إصدار الـ Templates.
2. **قيم البايتات أقل من الحقيقة:** ربما العينات مفعلة؛ اضرب في معدل العينة أو عطلها للتحقيق.
3. **التدفقات تظهر متأخرة:** الـ Timeout النشطة طويلة؛ قصرها (مثلاً 60 ثانية) لرؤية شبه فورية.
4. **ساعة المصدر مختلفة:** أوقات NetFlow نسبية لوقت تشغيل الجهاز (sysUptime) في بعض الإصدارات؛ تأكد من NTP.

#### نقاط مهمة للامتحان

- NetFlow/IPFIX = بيانات معاملات: من، إلى، أي Port، كم، متى، كم دام؛ بلا Payload.
- المفتاح التقليدي 7 حقول: العنوانان، والـ Portان، والبروتوكول، والـ ToS، والـ Interface الداخلة.
- المكونات: Exporter وCollector؛ وCisco Secure Network Analytics مجمع ومحلل.
- يكشف المسح والتسريب والـ Beaconing والـ DDoS والحركة الجانبية عبر الأنماط.
- IPFIX هو المعيار المفتوح المبني على NetFlow v9.

#### أسئلة مراجعة

1. جدول بأعمدة (Src IP، Dst IP، Src Port، Dst Port، Proto، Packets، Bytes، Duration، Flags) دون أي محتوى. ما المصدر؟
   <details><summary>الإجابة</summary>NetFlow/IPFIX (بيانات معاملات).</details>
2. لماذا لا يكشف NetFlow كلمة مرور أُرسلت بنص واضح عبر HTTP؟
   <details><summary>الإجابة</summary>لأنه يسجل البيانات الوصفية للتدفق فقط، دون الـ Payload.</details>
3. ما الفرق بين الـ Timeout النشطة والخاملة؟
   <details><summary>الإجابة</summary>النشطة تصدر سجلاً لتدفق مستمر بعد مدة محددة حتى لو لم ينته؛ الخاملة تصدر التدفق إذا لم تصله Packets جديدة خلال مدة محددة.</details>
4. مئات التدفقات من عنوان داخلي واحد إلى Port 445 على عناوين مختلفة في الشبكة. ما التفسير؟
   <details><summary>الإجابة</summary>مسح أفقي لـ SMB (Sweep)، غالباً من جهاز مصاب يحاول الانتشار.</details>
5. ما المعيار المفتوح المكافئ لـ NetFlow v9؟
   <details><summary>الإجابة</summary>IPFIX.</details>

#### اللابات وبنك الأسئلة

- [وحدة CCNA Cybersecurity 04: تحليل التسلل عبر الشبكة](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/README.md).
- [Lab: Event sources and alert verdicts: map IDS, firewall, app-control, proxy, AV and NetFlow events and classify them](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-02-event-sources-and-alert-verdicts/README.md) — المستوى الأساسي.
- [Lab: Packet filter vs stateful vs DPI, SPAN/TAP vs inline IPS, and full PCAP vs NetFlow from the same traffic](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-03-firewall-types-taps-and-flow-data/README.md) — المستوى الأساسي.
- [Lab: Multi-source alert triage: correlate IDS, proxy, firewall, AV, NetFlow and Sysmon in one UTC timeline](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-05-multi-source-alert-triage/README.md) — المستوى المتوسط.
- [Lab: Sensor placement and visibility: tagged SPAN vs edge TAP, NAT, tunnels, SPAN loss and Flexible NetFlow](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-06-sensor-placement-and-visibility/README.md) — المستوى المتوسط.
- [Lab: Multi-stage intrusion reconstruction: phishing to exfiltration with file carving, XOR decoding, YARA and one UTC timeline](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-08-multi-stage-intrusion-reconstruction/README.md) — المستوى المتقدم.
- [Lab: Detection tuning and verdict metrics: score IDS, proxy, AV, NetFlow and firewall models against labelled traffic](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-09-detection-tuning-and-verdict-metrics/README.md) — المستوى المتقدم.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/ccnacbr-200-201-v1.2/4.1.f.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).

<a id="topic-4.2.a"></a>
### 4.2.a — الإيجابي الكاذب (False positive)

#### الشرح

هذا الموضوع والأربعة التالية تحت الهدف 4.2 «قارن بين وجود الأثر وعدمه (Impact / No impact) لهذه العناصر». كل تنبيه أو غيابه يقع في واحدة من خانات **مصفوفة الالتباس (Confusion matrix)**، وهي مبنية على سؤالين: **هل أطلق النظام تنبيهاً؟** (إيجابي/سلبي) و**هل كان القرار صحيحاً؟** (صحيح/كاذب).

| | هجوم حقيقي حدث | لا يوجد هجوم |
|---|---|---|
| **أُطلق تنبيه** | إيجابي صحيح (True positive) | **إيجابي كاذب (False positive)** |
| **لم يُطلق تنبيه** | سلبي كاذب (False negative) | سلبي صحيح (True negative) |

**الإيجابي الكاذب (False positive)** تنبيه أُطلق على نشاط **ليس ضاراً**: النظام قال «هجوم» والواقع «لا هجوم». مثل: توقيع IDS يطابق كلمة `cmd.exe` داخل صفحة توثيق تقنية، أو قاعدة تخمين كلمات مرور تطلق لأن تطبيقاً بكلمة مرور قديمة يحاول الدخول كل دقيقة، أو مكافحة فيروسات تحجر أداة إدارة شرعية.

**الأثر (Impact):** الإيجابي الكاذب **لا أثر أمني مباشر له** (لم يحدث اختراق)، لكن له **أثر تشغيلي** حقيقي:

- **إرهاق التنبيهات (Alert fatigue):** المحللون يغرقون في تنبيهات خاطئة فيتجاهلون الحقيقية.
- **وقت وموارد ضائعة** في التحقيق.
- **تعطيل الأعمال** إذا كان النظام في وضع المنع (IPS يسقط حركة مشروعة، أو EDR يعزل Server إنتاج).
- **فقدان الثقة بالأداة** حتى يعطلها الفريق، فيتحول الأمر إلى سلبيات كاذبة.

**أسباب الإيجابيات الكاذبة:**

1. **توقيع عام جداً** (مثلاً `content:"admin"` دون سياق).
2. **عدم معرفة البيئة:** `HOME_NET` غير صحيح، أو قاعدة لهجوم على Windows تطلق على Servers Linux.
3. **أدوات مشروعة تشبه أدوات الهجوم:** ماسحات الثغرات الداخلية، وأدوات الإدارة عن بعد، وScripts النسخ.
4. **خط أساس قديم** في كشف الشذوذ.
5. **نماذج تنبؤية حساسة جداً.**

**الضبط (Tuning)** هو علاج الإيجابيات الكاذبة: تضييق القاعدة، أو إضافة سياق (المصدر والوجهة والوقت)، أو `threshold`/`suppress`، أو استثناء محدد جداً، مع **توثيق** كل استثناء ومراجعته دورياً. والـ Metric: **الدقة (Precision)** = TP ÷ (TP + FP)؛ كلما زادت الإيجابيات الكاذبة قلت الدقة.

```mermaid
flowchart TD
    A["تنبيه"] --> I["تحقيق: Payload، المصدر، السياق"]
    I --> Q{"نشاط ضار فعلاً؟"}
    Q -- لا --> FP["إيجابي كاذب"]
    FP --> T["ضبط القاعدة + توثيق الاستثناء"]
    Q -- نعم --> TP["إيجابي صحيح → استجابة"]
```

#### مثال عملي

تنبيه IDS (تمثيلي):

```text
[**] [1:2001219:20] ET SCAN Potential SSH Scan [**] [Classification: Attempted Information Leak] [Priority: 2]
{TCP} 10.10.99.20:44120 -> 10.10.30.0/24:22   (count 120 in 60s)
```

التحقيق: العنوان `10.10.99.20` في الـ CMDB هو **ماسح الثغرات الداخلي** المعتمد، وجدول فحصه الأسبوعي يبدأ الساعة نفسها، وتذكرة التغيير موجودة. الحكم: **إيجابي كاذب** بالنسبة لنية الهجوم (المسح حدث فعلاً لكنه مخول). الضبط المناسب:

```text
suppress gen_id 1, sig_id 2001219, track by_src, ip 10.10.99.20
```

مع تسجيل الاستثناء: من طلبه، ولماذا، وتاريخ المراجعة. لاحظ: الاستثناء لعنوان الماسح فقط، لا تعطيل القاعدة كلها.

> ملاحظة اصطلاحية: بعض الفرق تسمي هذا «إيجابياً صحيحاً حميداً» (Benign true positive) لأن السلوك المكتشف حدث فعلاً لكنه مشروع؛ انظر 4.2.e. في سياق الامتحان، المهم أنه **لا أثر أمني**.

#### الأخطاء الشائعة

- **تعطيل القاعدة كاملة** بسبب إيجابي كاذب واحد، فتضيع الحماية من الهجوم الحقيقي.
- **استثناءات واسعة** (شبكة /16 كاملة) تفتح ثغرة يختبئ فيها المهاجم.
- **إغلاق التنبيه كإيجابي كاذب دون تحقيق** لأن «هذا التنبيه دائماً خاطئ».
- **عدم توثيق الاستثناءات** فلا يعرف أحد لاحقاً لماذا وُضعت.
- **الخلط بينه وبين السلبي الكاذب:** الإيجابي الكاذب تنبيه بلا هجوم، والسلبي الكاذب هجوم بلا تنبيه.

#### استكشاف الأعطال

1. **قاعدة تطلق مئات المرات يومياً:** صنّف المصادر والوجهات الأكثر تكراراً؛ غالباً مصدر واحد مشروع يحتاج استثناءً محدداً.
2. **التوقيع يطابق نصاً عاماً:** اقرأ خيارات `content` و`pcre` في القاعدة، وأضف `flow` أو مواضع أدق، أو استبدلها بقاعدة أحدث من المورد.
3. **إيجابيات كاذبة بعد تحديث قواعد:** راجع ملاحظات التحديث، وعطّل القاعدة الجديدة مؤقتاً مع تذكرة ضبط.
4. **EDR يعزل Server بالخطأ:** ضع الـ Servers الحرجة في مجموعة Policy بإجراء تنبيه فقط مع مراجعة بشرية.

#### نقاط مهمة للامتحان

- الإيجابي الكاذب = تنبيه دون هجوم حقيقي.
- لا أثر أمني مباشر، لكن أثر تشغيلي: إرهاق التنبيهات وضياع الوقت وتعطيل الأعمال في وضع المنع.
- العلاج: الضبط (Tuning) بقواعد أدق واستثناءات محددة وموثقة.
- كثرة الإيجابيات الكاذبة تقلل الدقة وقد تقود إلى سلبيات كاذبة لاحقاً.
- مثال كلاسيكي: ماسح ثغرات داخلي معتمد يطلق تنبيه مسح.

#### أسئلة مراجعة

1. الـ IPS أسقط حركة نظام الرواتب بسبب توقيع حقن SQL، والتحقيق أثبت أن الطلب مشروع. ما التصنيف وما أثره؟
   <details><summary>الإجابة</summary>إيجابي كاذب؛ لا أثر أمني لكن أثر تشغيلي: تعطيل خدمة أعمال.</details>
2. لماذا يُعد تعطيل القاعدة بالكامل حلاً سيئاً؟
   <details><summary>الإجابة</summary>لأنه يلغي كشف الهجمات الحقيقية التي تطابقها القاعدة، فيحول المشكلة إلى سلبيات كاذبة محتملة.</details>
3. ما «إرهاق التنبيهات»؟
   <details><summary>الإجابة</summary>حالة يغرق فيها المحللون بعدد كبير من التنبيهات (غالباً كاذبة) فيقل انتباههم ويتجاهلون التنبيهات الحقيقية.</details>
4. ما صيغة الدقة (Precision)؟
   <details><summary>الإجابة</summary>TP ÷ (TP + FP).</details>
5. أعط مثالين على أسباب الإيجابيات الكاذبة.
   <details><summary>الإجابة</summary>توقيع عام جداً، وأدوات إدارة أو مسح مشروعة تشبه سلوك المهاجم، أو تعريف خاطئ لـ HOME_NET، أو خط أساس قديم.</details>

#### اللابات وبنك الأسئلة

- [وحدة CCNA Cybersecurity 04: تحليل التسلل عبر الشبكة](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/README.md).
- [Lab: Event sources and alert verdicts: map IDS, firewall, app-control, proxy, AV and NetFlow events and classify them](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-02-event-sources-and-alert-verdicts/README.md) — المستوى الأساسي.
- [Lab: Multi-source alert triage: correlate IDS, proxy, firewall, AV, NetFlow and Sysmon in one UTC timeline](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-05-multi-source-alert-triage/README.md) — المستوى المتوسط.
- [Lab: Multi-stage intrusion reconstruction: phishing to exfiltration with file carving, XOR decoding, YARA and one UTC timeline](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-08-multi-stage-intrusion-reconstruction/README.md) — المستوى المتقدم.
- [Lab: Detection tuning and verdict metrics: score IDS, proxy, AV, NetFlow and firewall models against labelled traffic](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-09-detection-tuning-and-verdict-metrics/README.md) — المستوى المتقدم.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/ccnacbr-200-201-v1.2/4.2.a.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).

<a id="topic-4.2.b"></a>
### 4.2.b — السلبي الكاذب (False negative)

#### الشرح

**السلبي الكاذب (False negative)** هو **هجوم حقيقي لم يُطلق عليه أي تنبيه**: النظام قال «لا شيء» والواقع «هجوم». وهو **أخطر** خانة في المصفوفة لأن **أثره الأمني كامل وغير مرئي**: المهاجم يعمل بحرية، والفريق مطمئن خطأً. ومتوسط مدة بقاء المهاجمين دون اكتشاف (Dwell time) في التقارير الصناعية يُقاس بالأيام وأحياناً بالأشهر، وكثير من ذلك سلبيات كاذبة.

**الأثر (Impact):** اختراق مستمر، وسرقة بيانات، وانتشار، ثم اكتشاف متأخر غالباً من **جهة خارجية** (Client، أو جهة إنفاذ قانون، أو تسريب منشور، أو ملاحظة فدية). ويرفع ذلك SOC Metrics مثل **الوقت حتى الكشف (Time to detect)** (انظر 5.11).

**أسباب السلبيات الكاذبة:**

| السبب | مثال |
|---|---|
| لا يوجد توقيع | Zero-day، أو برنامج ضار معدل تغير الـ Hash الخاص به |
| التشفير | الهجوم داخل TLS والـ IDS لا يفك التشفير |
| التهرب (Evasion) | تجزئة Packets، أو ترميز، أو تعدد طبقات الضغط |
| نقص الرؤية | جزء من الشبكة بلا مستشعر، أو جهاز بلا EDR Agent، أو سجلات لا تُجمع |
| ضبط زائد | قاعدة عُطلت أو استثناء واسع بسبب إيجابيات كاذبة |
| أدوات مشروعة | «العيش على موارد النظام» بـ PowerShell وWMI دون ملف ضار |
| حدود الأداء | المستشعر يسقط Packets تحت الضغط |
| عتبات عالية | مسح بطيء جداً تحت عتبة 5 محاولات في 10 ثوانٍ |

**كيف نكتشف السلبيات الكاذبة إذا كانت بطبيعتها غير مرئية؟**

- **صيد التهديدات (Threat hunting):** بحث استباقي بفرضيات («هل يوجد Beaconing في NetFlow؟») دون انتظار تنبيه.
- **مراجعة ما بعد الحادثة:** بعد كل حادثة، أي مرحلة كان يجب أن تُكتشف ولم تُكتشف؟
- **اختبارات الاختراق وتمارين الفريق الأحمر/البنفسجي (Purple team):** تنفيذ تقنيات معروفة والتحقق من الكشف.
- **البحث بأثر رجعي** في السجلات بمؤشرات جديدة.
- **قياس التغطية** مقابل مصفوفة MITRE ATT&CK.

والـ Metric المرتبط: **الاستدعاء/الحساسية (Recall/Sensitivity)** = TP ÷ (TP + FN). وهناك **مقايضة (Trade-off)**: تخفيف القواعد لتقليل الإيجابيات الكاذبة يزيد السلبيات الكاذبة، والعكس.

```mermaid
flowchart LR
    S["حساسية عالية\n(عتبات منخفضة)"] -->|"FP أكثر، FN أقل"| M(("نقطة التوازن"))
    L["حساسية منخفضة\n(عتبات عالية)"] -->|"FP أقل، FN أكثر"| M
```

#### مثال عملي

تمرين بنفسجي في المختبر: نفذ الفريق تنزيل أداة عبر `certutil` على جهاز اختباري، وتحقق المحلل من الكشف:

```text
Purple-team test log (representative)
Test ID   Technique                              Expected alert                Result
PT-07     T1105 Ingress tool transfer (certutil)  EDR: suspicious LOLBin use   NOT DETECTED
PT-08     T1059.001 PowerShell encoded command    SIEM rule PS-ENC-01          DETECTED (2 min)
PT-09     T1046 Slow port scan (1 port / 30 s)    IDS scan threshold           NOT DETECTED
```

PT-07 وPT-09 **سلبيات كاذبة**. السبب في PT-09: عتبة قاعدة المسح «5 SYN خلال 10 ثوانٍ» والمسح البطيء تحتها. الإجراء: قاعدة ارتباط في الـ SIEM على نافذة أطول (مثلاً أكثر من 20 Port مختلفاً من المصدر نفسه خلال ساعة) باستخدام NetFlow، وقاعدة EDR لاستخدام `certutil` مع `-urlcache`. ثم يُعاد الاختبار.

#### الأخطاء الشائعة

- **اعتبار غياب التنبيهات دليلاً على الأمان.**
- **الضبط المفرط** لإسكات الإيجابيات الكاذبة دون قياس أثره على الكشف.
- **إهمال الأجهزة بلا Agents** وأجزاء الشبكة بلا مستشعرات.
- **عدم فك التشفير أو تعويضه** برؤية على الـ Host.
- **الخلط في الامتحان:** «هجوم بلا تنبيه» = سلبي كاذب.

#### استكشاف الأعطال

1. **حادثة اكتُشفت خارجياً:** أعد بناء الخط الزمني، وحدد لكل مرحلة أي مصدر كان يجب أن يرى، ولماذا لم ينبه (لا بيانات؟ لا قاعدة؟ قاعدة معطلة؟).
2. **المستشعر يسقط Packets:** راجع إحصاءات الإسقاط (`capture.kernel_drops` في Suricata) ووزع الحمل أو حدّث الـ Hardware.
3. **قاعدة لا تطلق في الاختبار:** اختبرها على PCAP معروف للهجوم؛ تحقق من تحليل الحقول والمتغيرات.
4. **فجوات التغطية:** ارسم التقنيات المكتشفة على مصفوفة ATT&CK وأولوِ الفجوات الأكثر استخداماً في قطاعك.

#### نقاط مهمة للامتحان

- السلبي الكاذب = هجوم حقيقي دون تنبيه؛ أخطر الحالات لأن أثره كامل وخفي.
- أسبابه: Zero-day، والتشفير، والتهرب، ونقص الرؤية، والضبط المفرط، والعتبات العالية.
- يُكتشف بصيد التهديدات وتمارين الفريق البنفسجي والمراجعات.
- الاستدعاء = TP ÷ (TP + FN).
- تقليل الإيجابيات الكاذبة قد يزيد السلبيات الكاذبة (مقايضة).

#### أسئلة مراجعة

1. برنامج فدية شفّر Server ولم يُطلق الـ IDS ولا الـ AV أي تنبيه. ما التصنيف؟
   <details><summary>الإجابة</summary>سلبي كاذب (هجوم حقيقي دون تنبيه).</details>
2. لماذا يُعد السلبي الكاذب أخطر من الإيجابي الكاذب؟
   <details><summary>الإجابة</summary>لأن الهجوم يستمر دون علم الفريق فيتراكم أثره، بينما الإيجابي الكاذب يكلف وقتاً فقط.</details>
3. كيف يسبب التشفير سلبيات كاذبة في الـ NIDS؟
   <details><summary>الإجابة</summary>لأن الـ Payload مشفر فلا تستطيع التواقيع مطابقة محتوى الهجوم إلا بفك التشفير أو بالاعتماد على البيانات الوصفية.</details>
4. ما صيغة الاستدعاء (Recall)؟
   <details><summary>الإجابة</summary>TP ÷ (TP + FN).</details>
5. اذكر طريقتين لاكتشاف السلبيات الكاذبة.
   <details><summary>الإجابة</summary>صيد التهديدات الاستباقي، وتمارين الفريق الأحمر/البنفسجي، والبحث بأثر رجعي بمؤشرات جديدة، ومراجعة ما بعد الحوادث.</details>

#### اللابات وبنك الأسئلة

- [وحدة CCNA Cybersecurity 04: تحليل التسلل عبر الشبكة](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/README.md).
- [Lab: Event sources and alert verdicts: map IDS, firewall, app-control, proxy, AV and NetFlow events and classify them](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-02-event-sources-and-alert-verdicts/README.md) — المستوى الأساسي.
- [Lab: Multi-source alert triage: correlate IDS, proxy, firewall, AV, NetFlow and Sysmon in one UTC timeline](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-05-multi-source-alert-triage/README.md) — المستوى المتوسط.
- [Lab: Multi-stage intrusion reconstruction: phishing to exfiltration with file carving, XOR decoding, YARA and one UTC timeline](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-08-multi-stage-intrusion-reconstruction/README.md) — المستوى المتقدم.
- [Lab: Detection tuning and verdict metrics: score IDS, proxy, AV, NetFlow and firewall models against labelled traffic](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-09-detection-tuning-and-verdict-metrics/README.md) — المستوى المتقدم.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/ccnacbr-200-201-v1.2/4.2.b.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).

<a id="topic-4.2.c"></a>
### 4.2.c — الإيجابي الصحيح (True positive)

#### الشرح

**الإيجابي الصحيح (True positive)** تنبيه أُطلق على **نشاط ضار حقيقي**: النظام قال «هجوم» والواقع «هجوم». هذا ما صُممت أنظمة الكشف من أجله. وأثره: **يوجد أثر (Impact)**، أي حادثة أو محاولة تستدعي استجابة، لكن الكشف نفسه **قلل الأثر** لأنه أتاح التدخل.

**مهم: الإيجابي الصحيح لا يعني دائماً اختراقاً ناجحاً.** يجب التمييز بين:

- **محاولة فاشلة:** توقيع استغلال Apache أُطلق على Server يعمل بـ IIS أو بإصدار مُرقع. التنبيه صحيح (الهجوم حدث)، لكن **لا أثر فعلي على الأصل**؛ الأولوية منخفضة أو متوسطة، والإجراء غالباً توثيق وحظر المصدر.
- **محاولة ناجحة:** توقيع تنزيل Payload تبعه اتصال C2 من الجهاز. التنبيه صحيح **مع أثر**: حادثة نشطة، تُطبق عليها مراحل الاستجابة (الاحتواء والاستئصال والتعافي).

لذلك تحتاج إلى **سياق الأصل**: هل الهدف ضعيف أمام هذا الهجوم؟ هل ظهرت مؤشرات ما بعد الاستغلال (عملية جديدة، اتصال صادر، ملف مكتوب)؟

**خطوات التحقق من الإيجابي الصحيح (Triage):**

1. اقرأ التوقيع: ما الهجوم الذي يصفه؟
2. افحص الـ Payload أو الـ PCAP: هل المحتوى فعلاً هجوم؟
3. تحقق من الهدف: هل هو موجود وحي وضعيف أمام هذه الثغرة؟
4. ابحث عن رد الهدف: رمز HTTP 200 مع بيانات؟ أم 404/403؟
5. ابحث عن مؤشرات لاحقة في المصادر الأخرى (EDR، Proxy، NetFlow).
6. صنّف، وحدد الخطورة، وصعّد أو أغلق مع التوثيق.

| الحالة | التنبيه | الأثر | الاستجابة |
|---|---|---|---|
| TP — محاولة فاشلة | صحيح | لا أثر على الأصل | توثيق، حظر المصدر، تأكيد الترقيع |
| TP — اختراق ناجح | صحيح | أثر فعلي | تفعيل خطة الاستجابة للحوادث |

```mermaid
flowchart TD
    A["تنبيه IDS: استغلال"] --> P["الـ Payload هجوم فعلاً؟"]
    P -- نعم --> V{"الهدف ضعيف؟ رد ناجح؟ مؤشرات لاحقة؟"}
    V -- لا --> TPF["إيجابي صحيح — محاولة فاشلة"]
    V -- نعم --> TPS["إيجابي صحيح — حادثة نشطة → تصعيد"]
    P -- لا --> FP["إيجابي كاذب"]
```

#### مثال عملي

تنبيهات من مصادر متعددة على الجهاز نفسه، رتبها المحلل زمنياً. أول سطرين من تشغيل Suricata الفعلي على PCAP اصطناعي (نُفذ فعلاً على PCAP اصطناعي)، والباقي تمثيلي:

```text
00:00:00.030  IDS   [1:9000003:1] LAB DNS query for updates.example.com   10.10.20.15:53111 -> 10.10.0.53:53
00:00:00.120  IDS   [1:9000001:1] LAB Shell script download over HTTP     198.51.100.80:80 -> 10.10.20.15:49832
00:00:05.400  EDR   /bin/sh /tmp/setup.sh executed by user deploy (parent: curl)
00:00:06.100  FW    Built outbound TCP 10.10.20.15:50211 -> 198.51.100.80:4444
```

التنبيه الثاني (تنزيل Script Shell) **إيجابي صحيح** إذا كان النطاق غير معتمد، والأحداث التالية (التنفيذ ثم اتصال صادر إلى Port 4444) تثبت **الأثر**: الجهاز نفذ الـ Payload. التصنيف: إيجابي صحيح مع أثر ← حادثة، تصعيد إلى الطبقة الثانية، عزل الجهاز.

ومن سجل الـ HTTP في Suricata للتشغيل نفسه (حقيقي) يظهر الدليل على نجاح التنزيل:

```json
{"event_type":"http","src_ip":"10.10.20.15","dest_ip":"198.51.100.80","http":{"hostname":"updates.example.com","url":"/dl/setup.sh","http_user_agent":"curl/8.5.0","http_content_type":"application/x-sh","http_method":"GET","protocol":"HTTP/1.1","status":200,"length":32}}
```

الرمز 200 والطول 32 بايتاً يعنيان أن الملف وصل كاملاً.

#### الأخطاء الشائعة

- **اعتبار كل إيجابي صحيح اختراقاً ناجحاً** وتفعيل خطة طوارئ لمحاولة فاشلة.
- **العكس: إغلاق الإيجابي الصحيح كـ «فاشل» دون التحقق** من المؤشرات اللاحقة.
- **عدم توثيق المحاولات الفاشلة** وهي مفيدة لفهم من يستهدفك.
- **تجاهل رد الـ Server** (رمز الحالة والحجم) في تقييم النجاح.
- **التحقيق من مصدر واحد** دون تعزيز.

#### استكشاف الأعطال

1. **لا تعرف إن كان الهدف ضعيفاً:** راجع نتائج ماسح الثغرات وإصدار البرمجيات في الـ CMDB.
2. **التنبيه بلا PCAP:** فعّل حفظ الـ Packets المرتبطة بالتنبيهات أو الالتقاط الكامل لفترة قصيرة.
3. **النتيجة غير واضحة:** عامله كحادثة محتملة وفق الخطورة واجمع أدلة إضافية من الـ Host.
4. **تنبيهات صحيحة متكررة من المصدر نفسه:** احظر المصدر على الحافة وارفع ذلك في تقرير الاستخبارات.

#### نقاط مهمة للامتحان

- الإيجابي الصحيح = تنبيه على هجوم حقيقي.
- له أثر: محاولة يجب التعامل معها، وقد تكون فاشلة (لا أثر على الأصل) أو ناجحة (حادثة).
- التحقق يشمل الـ Payload وضعف الهدف ورده والمؤشرات اللاحقة.
- الإيجابي الصحيح يقلل الأثر لأنه يسمح بالاستجابة المبكرة.
- اربط المصادر المتعددة لتأكيد النجاح أو الفشل.

#### أسئلة مراجعة

1. تنبيه «Apache Struts RCE attempt» على Server يعمل بـ Nginx فقط. ما التصنيف؟
   <details><summary>الإجابة</summary>إيجابي صحيح (الهجوم حدث فعلاً) لكنه محاولة فاشلة بلا أثر على الأصل.</details>
2. ما الذي يحول الإيجابي الصحيح من محاولة إلى حادثة نشطة؟
   <details><summary>الإجابة</summary>أدلة على النجاح: رد ناجح من الهدف، وعمليات أو ملفات جديدة، واتصالات صادرة غير معتادة.</details>
3. لماذا تُوثق المحاولات الفاشلة؟
   <details><summary>الإجابة</summary>لفهم من يستهدف المؤسسة وبأي أساليب، ولحظر المصادر، ولتحسين الاستخبارات والقياسات.</details>
4. أي رمز حالة HTTP في رد على طلب تنزيل يؤكد نجاح التنزيل؟
   <details><summary>الإجابة</summary>200 OK مع حجم يطابق الملف.</details>
5. ما الخطوة الأولى في فرز تنبيه IDS؟
   <details><summary>الإجابة</summary>فهم التوقيع وفحص الـ Payload للتحقق من أن المحتوى هجوم فعلاً.</details>

#### اللابات وبنك الأسئلة

- [وحدة CCNA Cybersecurity 04: تحليل التسلل عبر الشبكة](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/README.md).
- [Lab: Event sources and alert verdicts: map IDS, firewall, app-control, proxy, AV and NetFlow events and classify them](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-02-event-sources-and-alert-verdicts/README.md) — المستوى الأساسي.
- [Lab: Multi-source alert triage: correlate IDS, proxy, firewall, AV, NetFlow and Sysmon in one UTC timeline](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-05-multi-source-alert-triage/README.md) — المستوى المتوسط.
- [Lab: Multi-stage intrusion reconstruction: phishing to exfiltration with file carving, XOR decoding, YARA and one UTC timeline](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-08-multi-stage-intrusion-reconstruction/README.md) — المستوى المتقدم.
- [Lab: Detection tuning and verdict metrics: score IDS, proxy, AV, NetFlow and firewall models against labelled traffic](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-09-detection-tuning-and-verdict-metrics/README.md) — المستوى المتقدم.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/ccnacbr-200-201-v1.2/4.2.c.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).

<a id="topic-4.2.d"></a>
### 4.2.d — السلبي الصحيح (True negative)

#### الشرح

**السلبي الصحيح (True negative)** هو حركة أو نشاط **طبيعي** لم يُطلق عليه تنبيه: النظام قال «لا شيء» والواقع «لا شيء». وهو **الحالة الأكثر شيوعاً بفارق هائل**: ملايين الاتصالات اليومية المشروعة تمر دون تنبيه. **لا أثر** أمني ولا تشغيلي، وهذا بالضبط المطلوب.

**لماذا يهتم الامتحان بحالة «لا شيء»؟** لأن:

1. **الدقة الحقيقية للنظام** تُقاس بقدرته على عدم التنبيه على الطبيعي. Metric **النوعية (Specificity)** = TN ÷ (TN + FP): نسبة النشاط الطبيعي الذي مر بصمت صحيح.
2. **التمييز بين السلبي الصحيح والسلبي الكاذب** هو التحدي: كلاهما «لا تنبيه». لا يمكنك أن تعرف من غياب التنبيه وحده أيهما؛ تحتاج تحقيقاً أو صيداً أو اختبارات.
3. **فهم الطبيعي (Baseline)** شرط لكشف الشاذ؛ والسلبيات الصحيحة هي ذلك الطبيعي.

**أمثلة:**

- موظف يتصفح Gateway المؤسسة عبر HTTPS ولا تنبيه.
- تحديث Windows من Servers Microsoft الرسمية ولا تنبيه.
- استعلامات DNS لنطاقات معروفة بنمط طبيعي.
- Backup ليلي مجدول إلى وجهة معتمدة يُنتج حجماً كبيراً، ولم يُنبه عليه لأن القاعدة تستثنيه بشكل صحيح ومحدد.

**كيف «تثبت» أن غياب التنبيه سلبي صحيح؟** عملياً تستند إلى: (1) **التغطية**: الجهاز مراقب والسجلات تصل والقواعد ذات الصلة مفعلة؛ (2) **التحقق العيني** (Sampling) لعينة من الحركة غير المنبه عليها؛ (3) **تمارين الكشف** التي تثبت أن الهجوم المماثل كان سيُكتشف. إن لم يوجد أي من هذه فالأدق أن تقول «لا تنبيه» لا «لا هجوم».

| | النشاط طبيعي | النشاط ضار |
|---|---|---|
| لا تنبيه | **سلبي صحيح** — لا أثر | سلبي كاذب — أثر خفي |

**Metrics المصفوفة معاً:** الدقة الكلية (Accuracy) = (TP + TN) ÷ المجموع. ولأن TN ضخم جداً في الأمن، فالدقة الكلية **مضللة**: نظام لا ينبه أبداً قد تكون دقته الكلية 99.99% لكنه عديم الفائدة. لذلك يُركز في الـ SOC على Precision وRecall.

```mermaid
pie title "توزيع نموذجي لأحداث يوم واحد (توضيحي)"
    "سلبي صحيح" : 9900
    "إيجابي كاذب" : 70
    "إيجابي صحيح" : 25
    "سلبي كاذب (غير مرئي)" : 5
```

#### مثال عملي

من التشغيل الفعلي لـ Suricata على PCAP اصطناعي (نُفذ فعلاً على PCAP اصطناعي) لدينا 33 Packet و12 سجل تدفق و3 تنبيهات فقط. أحد التدفقات التي **لم** يُنبه عليها هو ICMP Echo داخلي:

```text
14   0.130000  10.10.20.15 → 10.10.30.5   ICMP 74 Echo (ping) request  id=0x0001, seq=1/256, ttl=64
15   0.140000   10.10.30.5 → 10.10.20.15  ICMP 74 Echo (ping) reply    id=0x0001, seq=1/256, ttl=64 (request in 14)
```

Ping واحد من جهاز مستخدم إلى Server داخلي، بحجم Payload قياسي (32 بايتاً من الحروف المتسلسلة، كما يرسل Windows) ورد طبيعي. لا توجد قاعدة يجب أن تطلق، والنشاط مشروع: **سلبي صحيح**. لو كان هناك 500 Ping إلى 500 عنوان في ثانيتين، لكان غياب التنبيه **سلبياً كاذباً** (مسح ICMP).

وإحصاء أنواع الأحداث في ملف EVE نفسه (حقيقي):

```text
Counter({'flow': 12, 'alert': 2, 'dns': 2, 'http': 1, 'fileinfo': 1, 'stats': 1})
```

(هذا العد من تشغيل سبق تصحيح قاعدة HTTP؛ بعد التصحيح صارت التنبيهات ثلاثة.) أغلب الأحداث بيانات وصفية بلا تنبيه، وهذا متوقع.

#### الأخطاء الشائعة

- **افتراض أن «لا تنبيه» = «لا هجوم»** دون التحقق من التغطية.
- **الاعتماد على الدقة الكلية (Accuracy)** لتقييم نظام كشف.
- **إهمال بناء خط الأساس** فلا تعرف ما هو الطبيعي أصلاً.
- **الخلط في الامتحان:** نشاط مشروع دون تنبيه = سلبي صحيح.
- **عدم مراجعة الاستثناءات:** استثناء كان صحيحاً قد يصبح ثغرة لاحقاً فتتحول السلبيات الصحيحة إلى كاذبة.

#### استكشاف الأعطال

1. **جزء من الشبكة لا يُنتج أي تنبيه أبداً:** تحقق أنه مراقب فعلاً (المستشعر يرى الحركة، والسجلات تصل)؛ الصمت التام مريب.
2. **لا تعرف الطبيعي:** ابنِ خط أساس من NetFlow (حجم، Ports، وجهات) لكل فئة أصول لمدة أسبوعين على الأقل.
3. **شك في أن استثناءً يخفي هجوماً:** راجع الحركة المستثناة عينياً ودورياً.
4. **قياس النوعية:** اختبر الأنظمة على حركة طبيعية معروفة وتحقق من عدم إطلاق تنبيهات.

#### نقاط مهمة للامتحان

- السلبي الصحيح = نشاط طبيعي دون تنبيه؛ لا أثر.
- أكثر الحالات شيوعاً، ويمثل خط الأساس الطبيعي.
- النوعية (Specificity) = TN ÷ (TN + FP).
- غياب التنبيه وحده لا يميز بين السلبي الصحيح والسلبي الكاذب.
- الدقة الكلية مضللة في الأمن لضخامة TN.

#### أسئلة مراجعة

1. مستخدم يفتح موقع المؤسسة الداخلي ولا يُطلق أي تنبيه. ما التصنيف؟
   <details><summary>الإجابة</summary>سلبي صحيح.</details>
2. لماذا لا يمكن تمييز السلبي الصحيح عن السلبي الكاذب من السجلات وحدها؟
   <details><summary>الإجابة</summary>لأن كليهما يظهر كغياب للتنبيه؛ التمييز يحتاج تحقيقاً أو صيداً أو اختباراً للتغطية.</details>
3. ما صيغة النوعية (Specificity)؟
   <details><summary>الإجابة</summary>TN ÷ (TN + FP).</details>
4. لماذا تُعد الدقة الكلية Metric مضللاً لنظام IDS؟
   <details><summary>الإجابة</summary>لأن معظم الحركة طبيعية (TN ضخم)، فحتى نظام لا ينبه أبداً يحصل على دقة كلية عالية جداً.</details>
5. Backup ليلي معتمد بحجم كبير لم يُنبه عليه. ما التصنيف؟
   <details><summary>الإجابة</summary>سلبي صحيح، بشرط التحقق من أن الوجهة والجدول معتمدان.</details>

#### اللابات وبنك الأسئلة

- [وحدة CCNA Cybersecurity 04: تحليل التسلل عبر الشبكة](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/README.md).
- [Lab: Event sources and alert verdicts: map IDS, firewall, app-control, proxy, AV and NetFlow events and classify them](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-02-event-sources-and-alert-verdicts/README.md) — المستوى الأساسي.
- [Lab: Multi-source alert triage: correlate IDS, proxy, firewall, AV, NetFlow and Sysmon in one UTC timeline](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-05-multi-source-alert-triage/README.md) — المستوى المتوسط.
- [Lab: Multi-stage intrusion reconstruction: phishing to exfiltration with file carving, XOR decoding, YARA and one UTC timeline](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-08-multi-stage-intrusion-reconstruction/README.md) — المستوى المتقدم.
- [Lab: Detection tuning and verdict metrics: score IDS, proxy, AV, NetFlow and firewall models against labelled traffic](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-09-detection-tuning-and-verdict-metrics/README.md) — المستوى المتقدم.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/ccnacbr-200-201-v1.2/4.2.d.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).

<a id="topic-4.2.e"></a>
### 4.2.e — الحميد (Benign)

#### الشرح

**الحميد (Benign)** وصف لحدث أو تنبيه يتعلق بنشاط **غير ضار**؛ والمقصود في هذا الهدف غالباً حالة **التنبيه الحميد**: القاعدة عملت **كما صُممت تماماً** والسلوك الذي تصفه **حدث فعلاً**، لكن السياق يجعله **مشروعاً** وبلا أثر. لذلك يسميه بعض الأطر **«إيجابياً صحيحاً حميداً» (Benign true positive)**: صحيح تقنياً (القاعدة لم تخطئ)، وحميد من حيث النية (لا هجوم).

**الفرق بينه وبين الإيجابي الكاذب:**

| الجانب | إيجابي كاذب | حميد (إيجابي صحيح حميد) |
|---|---|---|
| هل حدث السلوك الذي تصفه القاعدة؟ | لا (القاعدة طابقت شيئاً آخر خطأً) | نعم |
| هل النشاط ضار؟ | لا | لا |
| أين الخلل؟ | في دقة القاعدة/التوقيع | لا خلل؛ ينقص القاعدة سياق |
| المثال | توقيع `cmd.exe` يطابق صفحة توثيق | مسؤول يستخدم PsExec فعلاً لصيانة مجدولة |
| العلاج | تصحيح القاعدة أو استبدالها | استثناء سياقي أو قبول وتوثيق |

**أمثلة نموذجية على الحميد:**

- اختبار اختراق مُعتمد يطلق تنبيهات استغلال حقيقية.
- ماسح الثغرات الداخلي يطلق تنبيهات المسح.
- مسؤول يشغل أوامر استطلاع (`net group /domain`) أثناء مراجعة صلاحيات.
- ملف EICAR في اختبار سلسلة الكشف.
- تنبيه «تسجيل دخول من بلد جديد» لموظف مسافر فعلاً وأكد ذلك عبر الـ MFA.

**الأثر:** **لا أثر أمني**، لكن يبقى أثر تشغيلي إذا تكرر (وقت المحلل). والممارسة الصحيحة: إغلاق التنبيه بتصنيف «حميد» مع **السبب والدليل** (رقم تذكرة التغيير، أو تأكيد المستخدم)، ثم التفكير هل يحتاج سياقاً آلياً (مثل إدراج نوافذ الصيانة أو حسابات الإدارة) لتقليل تكراره دون إعماء القاعدة.

**الحذر من «الحميد المزعوم»:** المهاجمون يستخدمون الأدوات الإدارية نفسها. قبل الحكم بالحميد تأكد بدليل مستقل: هل الحساب فعلاً حساب الإدارة؟ هل التذكرة موجودة؟ هل التوقيت ضمن النافذة؟ هل المصدر جهاز الإدارة المعتمد (Jump host)؟ أي اختلاف يعيد التصنيف إلى «يحتاج تحقيقاً».

```mermaid
flowchart TD
    A["تنبيه"] --> B{"حدث السلوك الموصوف فعلاً؟"}
    B -- لا --> FP["إيجابي كاذب: أصلح القاعدة"]
    B -- نعم --> C{"مشروع ومخول بدليل مستقل؟"}
    C -- نعم --> BN["حميد: أغلق مع الدليل + سياق آلي"]
    C -- لا --> TP["إيجابي صحيح: استجابة"]
```

#### مثال عملي

تنبيه EDR وسجل التحقق (تمثيلي):

```text
Alert: Remote service creation via PsExec (T1569.002)  Severity: High
Host: FS-02  Source: JMP-01 (10.10.99.10)  Account: CORP\adm-khalid
Time: 2026-03-14 22:05 UTC+3

Analyst notes:
- CHG-2026-0311 approved: monthly patching on file servers 22:00-23:00, owner adm-khalid  -> matches
- Source JMP-01 is the approved jump host                                                 -> matches
- adm-khalid confirmed via phone callback (number from HR directory)                     -> confirmed
- No other hosts touched outside the change scope                                          -> confirmed
Disposition: Benign (authorized administrative activity). Ticket closed with evidence links.
Follow-up: add change-window context to rule to lower severity for JMP-01 + admin group during approved changes.
```

لو كان المصدر حاسوب موظف عادي بدلاً من `JMP-01`، أو الوقت خارج النافذة، لكان التصنيف مختلفاً تماماً رغم أن الأداة نفسها.

#### الأخطاء الشائعة

- **الحكم بالحميد من اسم الأداة** («PsExec أداة إدارة») دون التحقق من الحساب والمصدر والتذكرة.
- **الخلط بين الحميد والإيجابي الكاذب** في التوثيق، فتُعدل قاعدة صحيحة بلا داع.
- **التأكد من المستخدم بقناة قد تكون مخترقة** (مثل رسالة بريد إلى الحساب نفسه)؛ استخدم قناة مستقلة.
- **إغلاق الحميد دون دليل مرفق** فلا يمكن مراجعته لاحقاً.
- **استثناء حساب إدارة بالكامل** فيصبح هدفاً مثالياً للمهاجم.

#### استكشاف الأعطال

1. **تنبيهات حميدة كثيرة من اختبار اختراق:** اطلب من الفريق المختبر عناوين مصادره ونافذته مسبقاً، وضع سياقاً مؤقتاً لا استثناءً دائماً.
2. **لا تجد تذكرة تغيير:** لا تفترض الحميد؛ صعّد وتحقق من صاحب الحساب.
3. **تكرار التصنيف نفسه أسبوعياً:** حوّل التحقق إلى إثراء آلي في الـ SOAR (مطابقة نافذة التغيير والمصدر المعتمد).
4. **خلاف داخل الفريق على التصنيف:** اعتمد تعريفات مكتوبة في دليل الـ SOC للتصنيفات الخمسة.

#### نقاط مهمة للامتحان

- الحميد = نشاط غير ضار؛ وفي التنبيهات: القاعدة صحيحة والسلوك حدث لكنه مشروع (إيجابي صحيح حميد).
- يختلف عن الإيجابي الكاذب الذي تخطئ فيه القاعدة في وصف ما حدث.
- لا أثر أمني؛ يُغلق مع دليل التخويل.
- أمثلة: اختبار اختراق معتمد، ماسح ثغرات، صيانة مجدولة بأدوات إدارة.
- تحقق بدليل مستقل لأن المهاجمين يستخدمون الأدوات نفسها.

#### أسئلة مراجعة

1. تنبيه «Mimikatz-like LSASS access» أثناء اختبار اختراق معتمد على جهاز ضمن النطاق. ما التصنيف؟
   <details><summary>الإجابة</summary>حميد (إيجابي صحيح حميد): السلوك حدث فعلاً لكنه مخول ضمن الاختبار.</details>
2. ما الفرق الجوهري بين الحميد والإيجابي الكاذب؟
   <details><summary>الإجابة</summary>في الحميد السلوك الموصوف حدث فعلاً لكنه مشروع؛ في الإيجابي الكاذب القاعدة طابقت خطأً شيئاً لم يكن السلوك الموصوف.</details>
3. ما الأدلة التي تطلبها قبل تصنيف تنبيه أداة إدارة بأنه حميد؟
   <details><summary>الإجابة</summary>تذكرة تغيير معتمدة، ومطابقة التوقيت والنطاق، والمصدر المعتمد (Jump host)، وتأكيد صاحب الحساب بقناة مستقلة.</details>
4. لماذا لا يُستثنى حساب الإدارة كلياً من القواعد؟
   <details><summary>الإجابة</summary>لأن سرقته تجعل المهاجم غير مرئي؛ الأفضل استثناء سياقي (مصدر ونافذة محددان).</details>
5. ما أثر التنبيه الحميد؟
   <details><summary>الإجابة</summary>لا أثر أمني، مع كلفة تشغيلية لوقت التحقيق إذا تكرر.</details>

#### اللابات وبنك الأسئلة

- [وحدة CCNA Cybersecurity 04: تحليل التسلل عبر الشبكة](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/README.md).
- [Lab: Event sources and alert verdicts: map IDS, firewall, app-control, proxy, AV and NetFlow events and classify them](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-02-event-sources-and-alert-verdicts/README.md) — المستوى الأساسي.
- [Lab: Multi-source alert triage: correlate IDS, proxy, firewall, AV, NetFlow and Sysmon in one UTC timeline](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-05-multi-source-alert-triage/README.md) — المستوى المتوسط.
- [Lab: Multi-stage intrusion reconstruction: phishing to exfiltration with file carving, XOR decoding, YARA and one UTC timeline](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-08-multi-stage-intrusion-reconstruction/README.md) — المستوى المتقدم.
- [Lab: Detection tuning and verdict metrics: score IDS, proxy, AV, NetFlow and firewall models against labelled traffic](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-09-detection-tuning-and-verdict-metrics/README.md) — المستوى المتقدم.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/ccnacbr-200-201-v1.2/4.2.e.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).

<a id="topic-4.3"></a>
### 4.3 — مقارنة الفحص العميق للـ Packets بالترشيح وبالـ Firewall ذي الحالة (Compare deep packet inspection with packet filtering and stateful firewall operation)

#### الشرح

ثلاث تقنيات تمثل تطور الـ Firewalls، وكل منها تنظر إلى «عمق» مختلف من الـ Packet:

**1) ترشيح الـ Packets (Packet filtering / Stateless):** يفحص كل Packet **منفردة** مقابل قواعد في Headers الطبقتين 3 و4: العناوين والـ Ports والبروتوكول، وأحياناً أعلام TCP. لا يتذكر شيئاً عن الـ Packets السابقة. مثاله الكلاسيكي **الـ ACL** على Router Cisco. ميزته السرعة وقلة الموارد؛ وعيبه أنه لا يعرف هل هذه الـ Packet ردٌّ على اتصال بدأه الداخل أم محاولة دخول، فيضطر المسؤول إلى فتح نطاقات واسعة من الـ Ports للردود (مثل كل الـ Ports العالية)، أو استخدام خدعة `established` التي تكتفي بفحص علم ACK/RST ويمكن خداعها بـ Packets مصنوعة.

**2) الـ Firewall ذو الحالة (Stateful firewall):** يحتفظ بـ **جدول الحالة (State table / Connection table)** لكل Session: الـ 5-tuple، وحالة TCP (SYN_SENT، ESTABLISHED...)، وأرقام التسلسل المتوقعة، والمهلات. عندما يبدأ جهاز داخلي اتصالاً مسموحاً، يُسمح **تلقائياً** بالردود المطابقة للـ Session فقط، وتُرفض Packets لا تنتمي لـ Session قائمة (مثل ACK منفرد من الخارج). مثاله Cisco ASA وZone-Based Firewall في IOS. ويفهم بعض البروتوكولات المعقدة (FTP النشط، SIP) عبر **فحص التطبيقات (Application inspection)** لفتح القنوات الثانوية ديناميكياً. لكنه لا يفحص **محتوى** الـ Payload بحثاً عن هجمات: اتصال HTTP مسموح يحمل حقن SQL يمر.

**3) الفحص العميق للـ Packets (DPI — Deep Packet Inspection):** يفحص **الـ Payload** وطبقة التطبيق (الطبقة 7): يجمع الـ Stream، ويحلل البروتوكول (HTTP، DNS، TLS)، ويتعرف على التطبيق، ويطابق التواقيع، ويستخرج الملفات. هو أساس **NGFW** وIPS والتحكم في التطبيقات والـ AV الشبكي. مثاله Cisco Secure Firewall (FTD) بمحرك Snort. عيبه: استهلاك كبير للمعالج وزمن تأخير، وعدم رؤية المحتوى المشفر دون فك TLS، ومخاوف خصوصية.

| المعيار | Packet filtering | Stateful | DPI / NGFW |
|---|---|---|---|
| الطبقات | L3–L4 | L3–L4 + حالة الـ Session | L3–L7 |
| الذاكرة | لا حالة | جدول اتصالات | حالة + إعادة تجميع Streams |
| يسمح بالردود تلقائياً | لا (يجب قاعدة) | نعم | نعم |
| يكشف هجوماً داخل HTTP مسموح | لا | لا | نعم |
| يعرف التطبيق الحقيقي على 443 | لا | لا | نعم |
| الأداء | الأسرع | سريع | الأبطأ، يحتاج عتاداً أقوى |
| مقاومة Packet ACK مزورة | ضعيفة | قوية | قوية |
| مثال | ACL على Router | ASA، ZBF | Secure Firewall FTD، IPS |

```mermaid
flowchart LR
    P["Packet"] --> L34["L3/L4 Headers"]
    L34 --> F1["Packet filter: قرار على الـ Packet وحدها"]
    L34 --> ST["Stateful: + هل تنتمي لجلسة قائمة؟"]
    ST --> DPI["DPI: + ماذا في الـ Payload؟ أي تطبيق؟ توقيع هجوم؟"]
```

#### مثال عملي

**ACL عديمة الحالة على Router** (مرجع إعداد):

```text
ip access-list extended OUTSIDE_IN
 permit tcp any host 198.51.100.5 eq 443
 permit tcp any 10.10.0.0 0.0.255.255 established
 deny   ip any any log
```

السطر الثاني يسمح بأي Packet فيها علم ACK أو RST نحو الشبكة الداخلية، ظناً أنها ردود. مهاجم يرسل `ACK` مصنوعاً إلى Port داخلي سيمر (يُستخدم في مسح ACK لاكتشاف الـ Ports غير المرشحة).

**الـ Firewall ذو الحالة** يعرض جدول الاتصالات (ASA، مخرجات تمثيلية):

```text
asa# show conn address 10.10.20.15
TCP outside  198.51.100.80:80 inside  10.10.20.15:49832, idle 0:00:03, bytes 721, flags UIO
UDP outside  10.10.0.53:53 inside  10.10.20.15:53111, idle 0:00:01, bytes 193, flags -
```

الـ Packet الواردة من `198.51.100.80:80` إلى `10.10.20.15:49832` مسموحة لأنها تطابق اتصالاً قائماً (`U` = up، `I` = inbound data، `O` = outbound data)؛ وأي Packet ACK من عنوان آخر تُسقط.

**DPI:** في التشغيل الفعلي لـ Suricata على PCAP اصطناعي (نُفذ فعلاً على PCAP اصطناعي) طابقت قاعدة `http.content_type; content:"application/x-sh"` داخل رد HTTP؛ هذا الحقل في الـ Payload لا يراه الـ ACL ولا جدول الحالة:

```text
[**] [1:9000001:1] LAB Shell script download over HTTP [**] [Classification: Potential Corporate Privacy Violation] [Priority: 1] {TCP} 198.51.100.80:80 -> 10.10.20.15:49832
```

#### الأخطاء الشائعة

- **الاعتقاد أن الـ Stateful يفحص المحتوى:** هو يتتبع الـ Sessions فقط؛ المحتوى للـ DPI.
- **الظن أن `established` في الـ ACL تعني Stateful:** هي فحص أعلام فقط بلا ذاكرة.
- **توقع أن الـ DPI يرى داخل TLS** دون فك تشفير.
- **إهمال الأداء:** تفعيل كل خيارات الـ DPI على Hardware ضعيف يسبب اختناقاً وإسقاطاً.
- **ترك ACLs عديمة الحالة على حافة الإنترنت** كدفاع وحيد.

#### استكشاف الأعطال

1. **الردود تُرفض في ACL:** أضف قاعدة للردود أو انتقل إلى Firewall ذي حالة (Reflexive ACL أو ZBF على الـ Router).
2. **FTP النشط لا يعمل عبر Firewall:** فعّل فحص FTP (Application inspection) ليفتح قناة البيانات ديناميكياً.
3. **جدول الاتصالات ممتلئ:** تحقق من هجوم SYN flood أو اتصالات نصف مفتوحة كثيرة، وفعّل حدود الاتصالات وTCP Intercept أو SYN cookies.
4. **الـ DPI يبطئ الشبكة:** راجع إحصاءات المعالج والإسقاط، وخفف الـ Policies على الحركة الموثوقة الكبيرة (مثل الـ Backup) بقواعد Trust/Fastpath مدروسة.

#### نقاط مهمة للامتحان

- Packet filtering: عديم الحالة، L3–L4، كل Packet وحدها (ACL).
- Stateful: جدول اتصالات، يسمح بالردود المطابقة فقط، لا يفحص المحتوى.
- DPI: يفحص الـ Payload حتى L7، يتعرف على التطبيقات ويكشف الهجمات، ومكلف في الأداء.
- NGFW = Stateful + DPI + التحكم في التطبيقات + IPS + سمعة.
- لا أحد منها يرى داخل TLS دون فك التشفير.

#### أسئلة مراجعة

1. هجوم حقن SQL داخل طلب HTTP إلى Server مسموح عبر Port 80. أي التقنيات الثلاث تستطيع كشفه؟
   <details><summary>الإجابة</summary>الـ DPI فقط، لأن الهجوم في الـ Payload والـ Session نفسها مسموحة.</details>
2. ما الذي يجعل الـ Firewall ذا الحالة يرفض Packet ACK منفردة قادمة من الإنترنت؟
   <details><summary>الإجابة</summary>عدم وجود Session مطابقة في جدول الاتصالات.</details>
3. لماذا تُعد الكلمة `established` في ACL Cisco غير كافية؟
   <details><summary>الإجابة</summary>لأنها تفحص وجود علم ACK أو RST فقط دون تتبع حالة، فيمكن تمرير Packets مصنوعة بهذه الأعلام.</details>
4. ما العيب الرئيسي للـ DPI؟
   <details><summary>الإجابة</summary>استهلاك كبير للموارد وزيادة زمن التأخير، وعدم رؤية المحتوى المشفر دون فك TLS.</details>
5. أي تقنية تستخدم في ACL قياسية على Router؟
   <details><summary>الإجابة</summary>ترشيح الـ Packets عديم الحالة.</details>

#### اللابات وبنك الأسئلة

- [وحدة CCNA Cybersecurity 04: تحليل التسلل عبر الشبكة](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/README.md).
- الأساسيات: [2.5 الـ ACL والـ Firewall في كتاب CCST](../ccst-cybersecurity-100-160/02-network-security-concepts.md#topic-2.5).
- [Lab: Packet filter vs stateful vs DPI, SPAN/TAP vs inline IPS, and full PCAP vs NetFlow from the same traffic](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-03-firewall-types-taps-and-flow-data/README.md) — المستوى الأساسي.
- [Lab: Sensor placement and visibility: tagged SPAN vs edge TAP, NAT, tunnels, SPAN loss and Flexible NetFlow](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-06-sensor-placement-and-visibility/README.md) — المستوى المتوسط.
- [Lab: Detection tuning and verdict metrics: score IDS, proxy, AV, NetFlow and firewall models against labelled traffic](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-09-detection-tuning-and-verdict-metrics/README.md) — المستوى المتقدم.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/ccnacbr-200-201-v1.2/4.3.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).

<a id="topic-4.4"></a>
### 4.4 — مقارنة فحص الحركة المضمّن بالـ TAP ومراقبة الحركة (Compare inline traffic interrogation and taps or traffic monitoring)

#### الشرح

السؤال هنا: **أين يقف جهاز الأمن من مسار الحركة؟**

**الفحص المضمّن (Inline traffic interrogation):** الجهاز **في المسار نفسه**؛ كل Packet تمر **عبره** قبل أن تصل إلى وجهتها. أمثلته: Firewall، وIPS، وProxy، وNGFW. ميزته الكبرى: **يستطيع المنع** فوراً (إسقاط، Reset، تعديل). عيوبه: يضيف **زمن تأخير**، وهو **نقطة فشل واحدة** (لو تعطل قد تنقطع الشبكة)، ويجب أن يتحمل **كامل معدل الحركة** وإلا صار عنق زجاجة. ولتخفيف خطر الفشل تُستخدم أوضاع مثل **Fail-open** (يمرر الحركة دون فحص عند العطل، فيبقى العمل وتضيع الحماية) أو **Fail-closed** (يقطع الحركة، فتبقى الحماية ويتوقف العمل)، وأجهزة **Bypass** فيزيائية، وأزواج توافر عالٍ (HA).

**المراقبة السلبية (Passive monitoring):** الجهاز يتلقى **نسخة** من الحركة، ولا يقف في مسارها. فلا يضيف تأخيراً ولا يُسقط الشبكة لو تعطل، لكنه **لا يستطيع المنع** مباشرة (يمكنه فقط إرسال TCP Reset وهو أسلوب غير موثوق، أو إبلاغ جهاز آخر). مثاله IDS، وأجهزة تسجيل الـ PCAP، وNetwork Detection and Response. ومصادر النسخة:

- **Port النسخ في الـ Switch (SPAN — Switched Port Analyzer / Port mirroring):** الـ Switch ينسخ حركة Ports أو VLANs إلى Port مراقبة. و**RSPAN** ينقلها عبر VLAN إلى Switch آخر، و**ERSPAN** يغلفها بـ GRE عبر شبكة IP.
- **الـ TAP (Test Access Point):** جهاز فيزيائي يوضع على الـ Cable وينسخ الحركة **كهربائياً أو ضوئياً**.

**SPAN مقابل TAP:**

| المعيار | SPAN | TAP |
|---|---|---|
| الكلفة | مجاني (ميزة في الـ Switch) | جهاز إضافي |
| الاكتمال | قد يُسقط Packets عند ازدحام Port الوجهة أو ضغط المعالج | ينسخ كل شيء بما فيه الأخطاء |
| الـ Frames التالفة وأخطاء الطبقة 1/2 | تُسقط عادة | تُنسخ |
| الأولوية | أقل من حركة الإنتاج | لا يتأثر |
| التركيب | إعداد برمجي سريع | يحتاج قطع الـ Cable لحظة التركيب |
| الدقة الزمنية | قد تتغير | دقيقة |
| الاتجاهان | قد يتجاوز مجموعهما سعة Port الوجهة | الـ TAP السلبي يخرج كل اتجاه على Port مستقل غالباً |
| المرونة | يمكن تغيير المصادر عن بعد | ثابت على Link واحد |

**كيف تختار؟** للمنع: Inline. للتحقيق والأدلة الدقيقة على Link حرج: TAP. للمراقبة الواسعة المرنة بكلفة منخفضة: SPAN. وكثير من البيئات تستخدم **IPS في وضع مضمّن على الحافة** و**مستشعرات سلبية بـ TAP/SPAN في الداخل**. ويمكن تشغيل IPS أيضاً في **وضع سلبي (IDS mode)** أو **Inline tap mode** (مضمّن فيزيائياً لكنه ينبه فقط) أثناء الضبط.

```mermaid
flowchart LR
    subgraph Inline
        A1["LAN"] --> IPS["IPS / NGFW"] --> B1["WAN"]
    end
    subgraph Passive
        A2["LAN"] --- SW["Switch"] --- B2["WAN"]
        SW -. "SPAN نسخة" .-> IDS1["IDS / PCAP"]
        A3["Server"] --- TAP["TAP"] --- C3["Switch"]
        TAP -. "نسخة كاملة" .-> IDS2["مستشعر"]
    end
```

#### مثال عملي

إعداد SPAN محلي على Catalyst (مرجع إعداد):

```text
monitor session 1 source interface GigabitEthernet1/0/1 both
monitor session 1 source vlan 30 rx
monitor session 1 destination interface GigabitEthernet1/0/48
```

```text
SW1# show monitor session 1
Session 1
---------
Type                     : Local Session
Source Ports             :
    Both                 : Gi1/0/1
Source VLANs             :
    RX Only              : 30
Destination Ports        : Gi1/0/48
    Encapsulation        : Native
          Ingress        : Disabled
```

(مخرجات تمثيلية.) على المستشعر المتصل بـ `Gi1/0/48` نتحقق من وصول النسخة:

```bash
sudo tcpdump -ni ens224 -c 5
```

وإن ظهر في إحصاءات Suricata ارتفاع `capture.kernel_drops` أو فجوات في TCP (رسائل «ACKed segment that wasn't captured» في Wireshark) فهذا دليل على نسخة ناقصة: الـ SPAN مُثقل (مجموع اتجاهين بـ 1 Gbps لكل منهما يتجاوز Port وجهة بـ 1 Gbps)، والحل TAP أو Port وجهة أسرع.

#### الأخطاء الشائعة

- **توقع أن الـ IDS على SPAN يمنع الهجوم.**
- **وضع IPS مضمّن دون خطة فشل** (Fail-open/HA) فيتوقف العمل عند عطله.
- **الثقة باكتمال الـ SPAN** في Links مزدحمة.
- **مراقبة الاتجاهين بـ SPAN على Port وجهة بالسرعة نفسها** فيحدث فقد.
- **نسيان أن SPAN قد لا ينسخ الـ Frames التالفة** فلا تظهر مشكلات الطبقة الأولى.

#### استكشاف الأعطال

1. **المستشعر لا يرى شيئاً:** تحقق من الـ Session (`show monitor`)، ومن أن Port الوجهة متصل وأن Interface المستشعر في وضع Promiscuous.
2. **المستشعر يرى اتجاهاً واحداً فقط:** المصدر مضبوط على `rx` أو `tx`، أو الـ TAP يخرج كل اتجاه على Port ويجب دمجهما (Bonding).
3. **فجوات في الـ Streams:** راجع الحمل على Port الوجهة وإحصاءات الإسقاط؛ استخدم TAP أو مُجمِّع حركة (Packet broker).
4. **الـ IPS المضمّن يسبب تأخيراً:** راجع استهلاك المعالج والقواعد الثقيلة، وفعّل الاستثناء للحركة الموثوقة الكبيرة.

#### نقاط مهمة للامتحان

- المضمّن (Inline): في المسار، يمنع، يضيف تأخيراً، نقطة فشل؛ أمثلة IPS وFirewall.
- السلبي: نسخة عبر SPAN أو TAP، لا يمنع ولا يؤخر؛ أمثلة IDS وأجهزة PCAP.
- الـ TAP ينسخ كل شيء بدقة بما فيه الأخطاء؛ الـ SPAN مجاني ومرن لكنه قد يُسقط.
- RSPAN عبر VLAN، وERSPAN عبر GRE.
- Fail-open يحفظ الاتصال ويفقد الحماية؛ Fail-closed العكس.

#### أسئلة مراجعة

1. تريد منع الاستغلالات قبل وصولها إلى الـ Servers. أي وضع تختار؟
   <details><summary>الإجابة</summary>الوضع المضمّن (Inline IPS/NGFW).</details>
2. لماذا يُفضل الـ TAP على الـ SPAN لجمع أدلة جنائية على Link حرج؟
   <details><summary>الإجابة</summary>لأنه ينسخ كل الحركة بدقة (بما فيها الأخطاء) دون إسقاط بسبب الضغط أو الأولوية، فالأدلة أكمل.</details>
3. ما عيب الفحص المضمّن من حيث التوافر؟
   <details><summary>الإجابة</summary>هو نقطة فشل واحدة؛ عطله قد يقطع الشبكة ما لم يوجد Bypass أو HA أو Fail-open.</details>
4. ما الفرق بين RSPAN وERSPAN؟
   <details><summary>الإجابة</summary>RSPAN ينقل النسخة عبر VLAN مخصصة في الطبقة 2، وERSPAN يغلفها بـ GRE لتعبر شبكة IP موجهة.</details>
5. Wireshark على مستشعر SPAN يُظهر رسائل «ACKed segment that wasn't captured». ماذا يعني ذلك؟
   <details><summary>الإجابة</summary>أن الالتقاط ناقص (Packets لم تُنسخ)، غالباً بسبب تجاوز سعة Port الوجهة أو ضغط الـ Switch.</details>

#### اللابات وبنك الأسئلة

- [وحدة CCNA Cybersecurity 04: تحليل التسلل عبر الشبكة](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/README.md).
- [Lab: Packet filter vs stateful vs DPI, SPAN/TAP vs inline IPS, and full PCAP vs NetFlow from the same traffic](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-03-firewall-types-taps-and-flow-data/README.md) — المستوى الأساسي.
- [Lab: Sensor placement and visibility: tagged SPAN vs edge TAP, NAT, tunnels, SPAN loss and Flexible NetFlow](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-06-sensor-placement-and-visibility/README.md) — المستوى المتوسط.
- [Lab: Detection tuning and verdict metrics: score IDS, proxy, AV, NetFlow and firewall models against labelled traffic](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-09-detection-tuning-and-verdict-metrics/README.md) — المستوى المتقدم.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/ccnacbr-200-201-v1.2/4.4.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).

<a id="topic-4.5"></a>
### 4.5 — خصائص بيانات الـ TAP والمراقبة مقابل بيانات المعاملات (Compare the characteristics of data obtained from taps or traffic monitoring and transactional data, NetFlow, in the analysis of network traffic)

#### الشرح

الموضوع السابق قارن **مكان** الجهاز. هذا يقارن **نوع البيانات** الناتجة: **الالتقاط الكامل (Full packet capture — PCAP)** من الـ TAP أو الـ SPAN، مقابل **بيانات المعاملات (NetFlow/IPFIX)**. وهما متكاملان في كل SOC ناضج.

**الالتقاط الكامل (PCAP):** كل بايت في كل Packet: الـ Headers والـ Payload. هو **أغنى** مصدر: يمكن إعادة بناء الـ Sessions، واستخراج الملفات (4.6)، ورؤية الأوامر وكلمات المرور المرسلة بنص واضح، وإثبات ما حدث بالضبط (دليل أفضل). لكنه **ضخم جداً**: Link بمعدل 1 Gbps بنصف الاستخدام يُنتج تقريباً 5.4 TB يومياً (0.5 Gbps × 86400 ثانية ÷ 8)، فلا يُحفظ عادة إلا أياماً قليلة. ويحمل **مخاطر خصوصية** (بيانات شخصية ومحتوى رسائل). ويفقد كثيراً من قيمته أمام **التشفير** (يبقى الـ Headers والـ SNI والشهادات وبصمات TLS).

**بيانات المعاملات (NetFlow):** سجل وصفي لكل تدفق: العناوين، والـ Ports، والبروتوكول، والبايتات، والـ Packets، والتوقيت، والمدة، والأعلام. **أصغر بكثير** (عادة نسبة ضئيلة من حجم الحركة)، فيُحفظ **أشهراً أو سنة**، ويُجمع من كل Router وSwitch دون أجهزة إضافية، ويعمل جيداً مع الحركة **المشفرة** لأنه لا يحتاج المحتوى. لكنه **لا يحمل الـ Payload**، فلا يجيب عن «ماذا قيل؟»، ودقته الزمنية أقل (مهلات التصدير)، وقد يكون **بالعينات**.

| الخاصية | PCAP (TAP/SPAN) | NetFlow (معاملات) |
|---|---|---|
| المحتوى | Headers + Payload كامل | بيانات وصفية للتدفق فقط |
| الحجم | ضخم جداً | صغير (نسبة ضئيلة) |
| مدة الاحتفاظ النموذجية | أيام | أشهر |
| التغطية | حيث يوجد TAP/SPAN | كل جهاز يصدر NetFlow |
| استخراج ملفات وأوامر | نعم | لا |
| مع التشفير | محدود (Headers، SNI) | فعال بنفس الدرجة |
| الخصوصية | حساسة جداً | أقل حساسية |
| أفضل استخدام | التحقيق العميق والأدلة | الرؤية الواسعة، خط الأساس، كشف الشذوذ، التحقيق التاريخي |
| سؤال يجيب عنه | ماذا حدث بالضبط؟ | من تحدث مع من، متى، وكم؟ |

**سير العمل المتكامل:** NetFlow يكشف الشذوذ ويحدد **الإبرة** (جهاز، وقت، وجهة)، ثم يُستخرج PCAP لتلك النافذة الزمنية (إن كان محفوظاً) للتحقيق العميق. وإن انتهت مدة حفظ الـ PCAP، يبقى NetFlow الدليل الوحيد على ما حدث قبل أشهر. وهناك حل وسط: **سجلات بيانات وصفية غنية** مثل سجلات Zeek (`conn.log`، `dns.log`، `http.log`، `ssl.log`) أو سجلات EVE في Suricata، تحمل حقول الطبقة 7 (أسماء النطاقات، والـ URLs، والشهادات) بحجم أقل كثيراً من PCAP.

```mermaid
flowchart LR
    NF["NetFlow: أشهر من البيانات الوصفية"] -->|"شذوذ: 10.10.50.10 → 203.0.113.140، 2.6 GB"| WIN["نافذة زمنية محددة"]
    WIN --> PC["PCAP: أيام من المحتوى الكامل"]
    PC --> DEEP["إعادة بناء الجلسة، استخراج الملف، دليل"]
```

#### مثال عملي

المقارنة على PCAP الاصطناعي نفسه (نُفذ فعلاً على PCAP اصطناعي): إحصاء المحادثات في `tshark` يعطي رؤية **شبيهة بـ NetFlow**:

```text
$ tshark -r lab.pcap -q -z conv,tcp
                                                           |       <-      | |       ->      | |     Total     |    Relative    |   Duration   |
                                                           | Frames  Bytes | | Frames  Bytes | | Frames  Bytes |      Start     |              |
10.10.20.15:49832          <-> 198.51.100.80:80                 3 292 bytes       6 429 bytes       9 721 bytes     0.040000000         0.0800
203.0.113.66:61000         <-> 10.10.30.5:22                    1 54 bytes        2 112 bytes       3 166 bytes     0.170000000         0.0200
203.0.113.66:61000         <-> 10.10.30.5:443                   1 54 bytes        2 112 bytes       3 166 bytes     0.240000000         0.0200
203.0.113.66:61000         <-> 10.10.30.5:21                    1 54 bytes        1 58 bytes        2 112 bytes     0.150000000         0.0100
```

هذا يكفي لترى مسحاً من `203.0.113.66` واتصال HTTP صغيراً. لكن فقط **الـ PCAP** يُظهر ما الذي نُقل في محادثة الـ HTTP:

```text
$ tshark -r lab.pcap -q -z follow,tcp,ascii,0
GET /dl/setup.sh HTTP/1.1
Host: updates.example.com
User-Agent: curl/8.5.0
...
HTTP/1.1 200 OK
Content-Type: application/x-sh
Content-Length: 32

#!/bin/sh
echo lab-payload-only
```

السطر الأول (721 بايت) هو كل ما سيعرفه NetFlow؛ والثاني (محتوى الـ Script) لا يُعرف إلا من الالتقاط الكامل.

#### الأخطاء الشائعة

- **توقع استخراج ملف أو قراءة أمر من NetFlow.**
- **الاعتماد على PCAP وحده** ثم اكتشاف أن الحادثة بدأت قبل أسابيع خارج مدة الحفظ.
- **تجاهل NetFlow مع الحركة المشفرة** وهو فيها بنفس القيمة تقريباً.
- **التقاط كامل بلا Policy خصوصية** وتحكم في الوصول.
- **الخلط بين NetFlow الكامل وبالعينات** عند تقدير الأحجام.

#### استكشاف الأعطال

1. **تحتاج محتوى لحادثة قديمة لا يوجد لها PCAP:** اعتمد على NetFlow وسجلات الـ Proxy والـ DNS والـ Host، ووثق حدود الدليل.
2. **مساحة الـ PCAP تنفد بسرعة:** التقط بفلاتر (استبعاد الـ Backup والـ Broadcast)، أو احفظ أول N بايت من كل Session، أو الالتقاط المرتبط بالتنبيهات فقط.
3. **أرقام NetFlow لا تطابق PCAP:** تحقق من العينات والمهلات وطريقة العد (اتجاه واحد مقابل اتجاهين).
4. **حركة مشفرة كلها:** استخدم بصمات TLS (JA3/JA4) والـ SNI والشهادات وتوقيت التدفقات.

#### نقاط مهمة للامتحان

- PCAP: كامل، ضخم، قصير الحفظ، يثبت المحتوى ويسمح باستخراج الملفات.
- NetFlow: وصفي، صغير، طويل الحفظ، واسع التغطية، لا يحمل Payload.
- PCAP يجيب «ماذا؟»؛ NetFlow يجيب «من، مع من، متى، كم؟».
- التشفير يقلل قيمة PCAP ولا يؤثر كثيراً على NetFlow.
- يُستخدمان معاً: NetFlow لتحديد النافذة، وPCAP للتحقيق العميق.

#### أسئلة مراجعة

1. تريد معرفة هل اتصل جهاز داخلي بعنوان C2 قبل ثلاثة أشهر. أي البيانات أرجح أن تكون متاحة؟
   <details><summary>الإجابة</summary>NetFlow، لأنه يُحفظ مدة أطول بكثير من PCAP.</details>
2. تريد استخراج ملف PDF نُزّل عبر HTTP أمس. ماذا تحتاج؟
   <details><summary>الإجابة</summary>PCAP كامل للـ Session (من TAP/SPAN)؛ NetFlow لا يحمل المحتوى.</details>
3. لماذا يبقى NetFlow مفيداً مع انتشار TLS؟
   <details><summary>الإجابة</summary>لأنه لا يعتمد على المحتوى أصلاً؛ العناوين والأحجام والتوقيت والمدد تبقى مرئية.</details>
4. احسب تقريبياً حجم الالتقاط الكامل ليوم واحد على Link يحمل 100 Mbps في المتوسط.
   <details><summary>الإجابة</summary>100 Mbps × 86400 ثانية = 8.64 Tb ÷ 8 ≈ 1.08 TB يومياً.</details>
5. ما الحل الوسط بين NetFlow والـ PCAP الذي يحفظ حقول طبقة التطبيق بحجم صغير؟
   <details><summary>الإجابة</summary>سجلات البيانات الوصفية الغنية مثل سجلات Zeek (conn/dns/http/ssl) أو EVE في Suricata.</details>

#### اللابات وبنك الأسئلة

- [وحدة CCNA Cybersecurity 04: تحليل التسلل عبر الشبكة](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/README.md).
- قسم مرتبط: [4.1.f NetFlow](#topic-4.1.f).
- [Lab: Packet filter vs stateful vs DPI, SPAN/TAP vs inline IPS, and full PCAP vs NetFlow from the same traffic](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-03-firewall-types-taps-and-flow-data/README.md) — المستوى الأساسي.
- [Lab: Sensor placement and visibility: tagged SPAN vs edge TAP, NAT, tunnels, SPAN loss and Flexible NetFlow](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-06-sensor-placement-and-visibility/README.md) — المستوى المتوسط.
- [Lab: Detection tuning and verdict metrics: score IDS, proxy, AV, NetFlow and firewall models against labelled traffic](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-09-detection-tuning-and-verdict-metrics/README.md) — المستوى المتقدم.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/ccnacbr-200-201-v1.2/4.5.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).

<a id="topic-4.6"></a>
### 4.6 — استخراج الملفات من TCP Stream باستخدام PCAP وWireshark (Extract files from a TCP stream when given a PCAP file and Wireshark)

#### الشرح

مهارة عملية يختبرها الامتحان: لديك PCAP، والمطلوب استخراج الملف الذي نُقل (Payload نزّلها البرنامج الضار، أو مستند سُرّب) لحساب الـ Hash وتحليله. **Wireshark** يعيد تجميع الـ TCP Segments بالترتيب (Reassembly)، ثم يفهم البروتوكول الأعلى (HTTP، SMB، FTP، TFTP، IMF للبريد) ليفصل الملف عن الـ Headers.

**الطرق الرئيسية:**

1. **File → Export Objects:** أسرع طريقة. يعرض قائمة بالملفات المنقولة عبر **HTTP** و**SMB** و**TFTP** و**IMF** (رسائل البريد) و**DICOM**، مع الـ Hostname ونوع المحتوى والحجم واسم الملف؛ تختار وتحفظ. وفي `tshark`: `--export-objects http,<dir>`.
2. **Follow → TCP Stream:** يعرض المحادثة كاملة نصاً (الـ Client بلون والـ Server بلون). يمكن تغيير العرض إلى **Raw** واختيار **اتجاه واحد** (رد الـ Server فقط) ثم **Save as**؛ لكن الناتج يتضمن Headers البروتوكول، فيجب حذفها يدوياً (مثلاً بمحرر Hex حتى بداية توقيع الملف مثل `MZ` لملفات Windows التنفيذية، أو `%PDF`، أو `PK` لملفات ZIP/Office).
3. **FTP-DATA:** في FTP يُنقل الملف في **اتصال بيانات منفصل**؛ اتبع ذلك الـ Stream في وضع Raw واحفظه (لا Headers فيه).
4. **أدوات مساعدة:** NetworkMiner، و`tcpflow`، وZeek بخيار استخراج الملفات، وSuricata بخيار `file-store`.

**شروط النجاح:**

- **الالتقاط كامل:** لو فاتتك Segments (فجوات) سيكون الملف تالفاً؛ Wireshark ينبه بـ «TCP previous segment not captured».
- **التفضيلات:** يجب تفعيل «Allow subdissector to reassemble TCP streams» (مفعل افتراضياً) لتعمل Export Objects مع الملفات الكبيرة.
- **الترميز:** HTTP قد يستخدم `Content-Encoding: gzip` أو `Transfer-Encoding: chunked`؛ Wireshark يفك ذلك في Export Objects عادة، لكن الحفظ من Follow Stream يعطي البيانات الخام المضغوطة.
- **التشفير:** لا يمكن استخراج ملف من HTTPS دون مفاتيح الـ Session (ملف `SSLKEYLOGFILE` أو المفتاح الخاص في حالات RSA القديمة).

**بعد الاستخراج:** احسب الـ Hash فوراً ووثقه (تسلسل العهدة)، ولا تفتح الملف على محطتك؛ حلّله في Sandbox أو ابحث بالـ Hash.

| البروتوكول | الطريقة في Wireshark | ملاحظة |
|---|---|---|
| HTTP | Export Objects → HTTP | الأسهل؛ يفك chunked/gzip |
| SMB/SMB2 | Export Objects → SMB | ملفات مشاركة Windows |
| FTP | Follow TCP Stream على قناة FTP-DATA → Raw → Save | الأوامر في قناة 21، الملف في قناة أخرى |
| TFTP | Export Objects → TFTP | ملفات إعداد الأجهزة |
| SMTP | Export Objects → IMF ثم فك MIME للمرفق | المرفق بترميز Base64 |
| HTTPS | يتطلب مفاتيح TLS أولاً | وإلا مستحيل |

```mermaid
flowchart TD
    P["PCAP"] --> S["Statistics → Conversations / Protocol Hierarchy"]
    S --> F{"البروتوكول؟"}
    F -->|"HTTP/SMB/TFTP/IMF"| EO["File → Export Objects"]
    F -->|"FTP-DATA / بروتوكول خام"| FS["Follow TCP Stream → Raw → اتجاه واحد → Save"]
    EO & FS --> H["Hash + توثيق + Sandbox"]
```

#### مثال عملي

على PCAP الاصطناعي (نُفذ فعلاً على PCAP اصطناعي)، أولاً نحدد الـ Stream ومحتواه:

```text
$ tshark -r lab.pcap -Y 'tcp.stream==0' | head -5
    5   0.040000  10.10.20.15 → 198.51.100.80 TCP 66 49832 → 80 [SYN] Seq=0 Win=64240 Len=0 MSS=1460 SACK_PERM WS=128
    6   0.050000 198.51.100.80 → 10.10.20.15  TCP 66 80 → 49832 [SYN, ACK] Seq=0 Ack=1 Win=65160 Len=0 MSS=1460 SACK_PERM WS=128
    7   0.060000  10.10.20.15 → 198.51.100.80 TCP 54 49832 → 80 [ACK] Seq=1 Ack=1 Win=64256 Len=0
    8   0.070000  10.10.20.15 → 198.51.100.80 HTTP 147 GET /dl/setup.sh HTTP/1.1
    9   0.080000 198.51.100.80 → 10.10.20.15  HTTP 172 HTTP/1.1 200 OK  (application/x-sh)
```

ثم نستخرج الكائنات ونحسب الـ Hash (المكافئ في الـ Interface: File → Export Objects → HTTP → Save All):

```text
$ mkdir ex && tshark -r lab.pcap -q --export-objects http,ex
$ ls -l ex
-rw-r--r-- 1 analyst analyst 32 ... setup.sh
$ sha256sum ex/setup.sh
18e3c7a50644f198bba297a5b52a59aa09c27d77684bda46c04e038883876b40  ex/setup.sh
```

الحجم 32 بايتاً يطابق `Content-Length: 32` في الرد، فالملف كامل. وفي Wireshark، فلتر العرض `http.request.method == "GET"` ثم Follow → HTTP Stream يُظهر الحوار نفسه. لو كان الملف تنفيذياً لـ Windows لرأيت `MZ` في أول بايتين من الجسم.

#### الأخطاء الشائعة

- **حفظ Follow Stream بالاتجاهين معاً** فيختلط الطلب بالرد ويتلف الملف.
- **نسيان حذف Headers الـ HTTP** عند الحفظ اليدوي.
- **فتح الملف المستخرج على محطة المحلل** بدل بيئة معزولة.
- **البحث عن الملف في قناة FTP 21** وهو في قناة البيانات.
- **الاستخراج من التقاط ناقص** وعدم ملاحظة الفجوات، فيُحسب Hash لملف تالف.

#### استكشاف الأعطال

1. **Export Objects فارغة:** البروتوكول ليس على Port معروف (مثلاً HTTP على 8081)؛ استخدم **Decode As** لتعريفه، أو الحركة مشفرة.
2. **الحجم المستخرج أصغر من Content-Length:** التقاط ناقص؛ ابحث عن «previous segment not captured» وأعد الالتقاط أو استخدم مصدراً آخر.
3. **الملف لا يُفتح بعد الحفظ:** ربما مضغوط gzip أو chunked؛ استخدم Export Objects بدل Follow، أو فك الضغط.
4. **HTTPS:** إن توفر ملف مفاتيح الـ Session، أضفه في Preferences → Protocols → TLS → (Pre)-Master-Secret log filename، ثم أعد المحاولة.

#### نقاط مهمة للامتحان

- File → Export Objects يعمل مع HTTP وSMB وTFTP وIMF وDICOM.
- Follow → TCP Stream ثم Raw واتجاه واحد ثم Save لاستخراج يدوي (مع حذف Headers البروتوكول).
- في FTP الملف في قناة FTP-DATA المنفصلة.
- تحقق من الاكتمال بمقارنة الحجم بـ Content-Length، واحسب الـ Hash فوراً.
- لا استخراج من HTTPS دون مفاتيح TLS.

#### أسئلة مراجعة

1. ما أسرع طريقة لاستخراج ملف نُقل عبر HTTP في Wireshark؟
   <details><summary>الإجابة</summary>File → Export Objects → HTTP ثم حفظ الكائن.</details>
2. تريد ملفاً نُقل عبر FTP. أي Stream تتبع؟
   <details><summary>الإجابة</summary>Stream قناة البيانات (FTP-DATA)، لا قناة الأوامر على Port 21.</details>
3. لماذا تختار اتجاهاً واحداً عند الحفظ من Follow TCP Stream؟
   <details><summary>الإجابة</summary>لأن الملف المُنزّل في اتجاه الـ Server إلى الـ Client فقط؛ دمج الاتجاهين يخلط بيانات الطلب بالملف ويتلفه.</details>
4. أول بايتين في جسم الرد `4D 5A`. ما نوع الملف؟
   <details><summary>الإجابة</summary>ملف تنفيذي لـ Windows (توقيع `MZ` لملفات PE).</details>
5. Export Objects لا تُظهر شيئاً لحركة HTTP على Port 8081. ما الحل؟
   <details><summary>الإجابة</summary>استخدام Decode As لتعريف الـ Port 8081 كـ HTTP.</details>

#### اللابات وبنك الأسئلة

- [وحدة CCNA Cybersecurity 04: تحليل التسلل عبر الشبكة](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/README.md).
- [Lab: Protocol headers on the wire and file extraction from TCP streams with Wireshark/tshark](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-01-protocol-headers-and-file-extraction/README.md) — المستوى الأساسي.
- [Lab: Intrusion PCAP investigation: sweep, scan, web-shell upload, tool download and three exfiltration channels](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-04-intrusion-pcap-investigation/README.md) — المستوى المتوسط.
- [Lab: Multi-stage intrusion reconstruction: phishing to exfiltration with file carving, XOR decoding, YARA and one UTC timeline](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-08-multi-stage-intrusion-reconstruction/README.md) — المستوى المتقدم.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/ccnacbr-200-201-v1.2/4.6.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).

<a id="topic-4.7.a"></a>
### 4.7.a — عناصر التسلل في PCAP: عنوان المصدر (Source address)

#### الشرح

هذا الموضوع والخمسة التالية تحت الهدف 4.7 «حدد العناصر الأساسية للتسلل من ملف PCAP معطى». أول سؤال في أي تحقيق: **من بدأ؟** و**عنوان المصدر (Source address)** هو عنوان الجهاز الذي أرسل الـ Packet. لكن في تحليل التسلل نهتم بمعنيين مختلفين:

- **مصدر الـ Packet:** حقل `ip.src` في كل Packet (يتبدل بين الطرفين ذهاباً وإياباً).
- **مُبادِر الاتصال (Initiator / Client):** الجهاز الذي أرسل **أول SYN** في TCP، أو أول Packet في UDP. هذا هو «المصدر» بمعنى التحقيق.

**عناوين المصدر في طبقات مختلفة:** عنوان MAC للمصدر في الطبقة 2 (`eth.src`) يدل على **آخر جهاز أرسل الـ Frame في هذا القطاع** (غالباً الـ Router/Gateway لحركة قادمة من خارج الشبكة)، بينما عنوان IP للمصدر (`ip.src` أو `ipv6.src`) يدل على المرسل الأصلي من طرف لطرف — ما لم يتدخل NAT أو Proxy.

**ما الذي يخبرك به عنوان المصدر؟**

| نوع العنوان | المعنى في التحقيق |
|---|---|
| خاص RFC 1918 (10/8، 172.16/12، 192.168/16) | جهاز داخلي (أو داخلي لشبكة أخرى قبل NAT) |
| عام | جهاز على الإنترنت أو عنوان NAT خارجي لمؤسسة |
| 169.254.0.0/16 | APIPA: الجهاز لم يحصل على DHCP |
| 0.0.0.0 | جهاز بلا عنوان بعد (طلب DHCP Discover) |
| عناوين Bogon/محجوزة من الإنترنت (مثل عنوان خاص قادم من الـ WAN) | تزوير (Spoofing) محتمل |
| `fe80::/10` في IPv6 | Link-local، لا يعبر الـ Router |

**الحذر من التزوير (Spoofing):** في UDP وICMP يمكن تزوير عنوان المصدر بسهولة لأنه لا يوجد Handshake (هجمات الانعكاس والتضخيم DDoS تعتمد على ذلك). أما في اتصال TCP **اكتمل فيه الـ Handshake** فعنوان المصدر حقيقي غالباً (لأن المرسل استلم SYN-ACK)، لكنه قد يكون جهازاً وسيطاً مخترقاً أو VPN أو Tor. و**NAT/PAT** يجعل عدة أجهزة داخلية تظهر بعنوان واحد، والـ Proxy يجعل كل التصفح يظهر من عنوانه، فيجب الرجوع إلى سجلات الترجمة والـ Proxy أو إلى Header `X-Forwarded-For` إن وُجدت.

```mermaid
flowchart LR
    C["10.10.20.15 (داخلي)"] -->|"src 10.10.20.15"| NAT["Firewall NAT"]
    NAT -->|"src 203.0.113.10"| S["Server خارجي"]
    S -.->|"يرى المصدر 203.0.113.10 فقط"| S
```

#### مثال عملي

على PCAP الاصطناعي (نُفذ فعلاً على PCAP اصطناعي)، نحدد كل المبادرين بالاتصال عبر فلتر SYN بلا ACK:

```text
$ tshark -r lab.pcap -Y 'tcp.flags.syn==1 && tcp.flags.ack==0' -T fields -E header=y \
    -e frame.number -e ip.src -e tcp.srcport -e ip.dst -e tcp.dstport
frame.number	ip.src	tcp.srcport	ip.dst	tcp.dstport
5	10.10.20.15	49832	198.51.100.80	80
16	203.0.113.66	61000	10.10.30.5	21
18	203.0.113.66	61000	10.10.30.5	22
21	203.0.113.66	61000	10.10.30.5	23
23	203.0.113.66	61000	10.10.30.5	80
25	203.0.113.66	61000	10.10.30.5	443
28	203.0.113.66	61000	10.10.30.5	445
30	203.0.113.66	61000	10.10.30.5	3389
```

مصدران مبادران: `10.10.20.15` (داخلي، اتصال واحد مشروع الشكل)، و`203.0.113.66` (خارجي، سبعة اتصالات في 0.15 ثانية إلى Ports مختلفة من الـ Port المصدر نفسه 61000) ← **مصدر المسح**. وفي Wireshark: Statistics → Endpoints → IPv4 مرتبة بعدد الـ Packets، أو Statistics → Conversations.

وفي فلتر العرض: `ip.src == 203.0.113.66` لعرض كل ما أرسله، و`ip.addr == 203.0.113.66` لعرض الاتجاهين.

#### الأخطاء الشائعة

- **اعتبار `ip.src` في Packet الرد هو المبادر:** المبادر من أرسل الـ SYN الأول.
- **الخلط بين `ip.src` و`ip.addr`** في فلاتر Wireshark.
- **نسيان الـ NAT** فيُتهم عنوان Firewall المؤسسة نفسها.
- **الثقة بعنوان مصدر UDP** في هجمات الانعكاس؛ قد يكون عنوان الضحية مزوراً.
- **قراءة MAC المصدر كهوية المرسل الأصلي** لحركة عبرت Router.

#### استكشاف الأعطال

1. **كل الحركة تظهر من عنوان واحد:** الالتقاط بعد NAT أو Proxy؛ التقط قبله أو استخدم سجلات الترجمة.
2. **عنوان مصدر خاص قادم من الإنترنت:** تزوير أو خطأ توجيه؛ يجب أن تمنعه ACL مكافحة التزوير (uRPF أو قواعد Bogon) على الحافة.
3. **عنوان مصدر IPv6 مؤقت يتغير:** عناوين الخصوصية (Privacy extensions) تتبدل؛ اربطها بالـ MAC عبر جداول NDP.
4. **لا تعرف الجهاز الداخلي:** راجع DHCP وDNS وجرد الأصول (انظر 3.3.a).

#### نقاط مهمة للامتحان

- المبادر = مرسل أول SYN (TCP) أو أول Packet (UDP).
- فلتر Wireshark: `ip.src ==` للمصدر، و`ip.addr ==` لأي اتجاه.
- مصدر UDP/ICMP سهل التزوير؛ مصدر TCP مكتمل الـ Handshake موثوق أكثر.
- الـ NAT والـ Proxy يخفيان المصدر الحقيقي.
- مصدر واحد إلى Ports أو عناوين كثيرة = مسح.

#### أسئلة مراجعة

1. في محادثة TCP، كيف تعرف المبادر بالاتصال؟
   <details><summary>الإجابة</summary>الجهاز الذي أرسل الـ Packet التي فيها SYN دون ACK.</details>
2. لماذا يُعد عنوان المصدر في هجوم تضخيم DNS غير موثوق؟
   <details><summary>الإجابة</summary>لأن المهاجم يزور عنوان المصدر ليكون عنوان الضحية، فتذهب الردود المضخمة إليها؛ وUDP بلا Handshake يسمح بذلك.</details>
3. ما فلتر Wireshark الذي يعرض الـ Packets المرسلة من 10.10.20.15 فقط؟
   <details><summary>الإجابة</summary>`ip.src == 10.10.20.15`.</details>
4. وصلت Packet من الإنترنت بعنوان مصدر 10.0.0.5. ماذا يعني ذلك؟
   <details><summary>الإجابة</summary>تزوير محتمل (عنوان خاص لا يجب أن يأتي من الإنترنت)، ويجب أن تمنعه قواعد مكافحة التزوير.</details>
5. لماذا قد يكون عنوان MAC المصدر لكل حركة الإنترنت في PCAP واحداً؟
   <details><summary>الإجابة</summary>لأنه عنوان الـ Router/Gateway الذي أعاد إرسال الـ Frames في هذا القطاع.</details>

#### اللابات وبنك الأسئلة

- [وحدة CCNA Cybersecurity 04: تحليل التسلل عبر الشبكة](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/README.md).
- الأساسيات: [2.2 أثر عناوين الشبكة على الأمن في كتاب CCST](../ccst-cybersecurity-100-160/02-network-security-concepts.md#topic-2.2).
- [Lab: Protocol headers on the wire and file extraction from TCP streams with Wireshark/tshark](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-01-protocol-headers-and-file-extraction/README.md) — المستوى الأساسي.
- [Lab: Intrusion PCAP investigation: sweep, scan, web-shell upload, tool download and three exfiltration channels](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-04-intrusion-pcap-investigation/README.md) — المستوى المتوسط.
- [Lab: Header anomalies and evasion: ARP/RA spoofing, stealth scans, fragment overlap, tunnels, spoofed mail, SNI/DNS and h2c](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-07-header-anomalies-and-evasion/README.md) — المستوى المتقدم.
- [Lab: Multi-stage intrusion reconstruction: phishing to exfiltration with file carving, XOR decoding, YARA and one UTC timeline](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-08-multi-stage-intrusion-reconstruction/README.md) — المستوى المتقدم.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/ccnacbr-200-201-v1.2/4.7.a.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).

<a id="topic-4.7.b"></a>
### 4.7.b — عناصر التسلل في PCAP: عنوان الوجهة (Destination address)

#### الشرح

**عنوان الوجهة (Destination address)** هو عنوان الجهاز الذي أُرسلت إليه الـ Packet. في تحليل التسلل يجيب عن: **ما الهدف؟** وفي الحركة الصادرة: **إلى أين يذهب الجهاز المصاب؟** (C2، أو تنزيل Payload، أو تسريب).

**أنواع الوجهات وما توحي به:**

| الوجهة | المعنى |
|---|---|
| Unicast داخلي لـ Server حرج | هدف هجوم أو حركة جانبية |
| Unicast خارجي غير معروف | C2، أو تنزيل، أو تسريب، يحتاج سمعة |
| Broadcast (`255.255.255.255` أو عنوان الـ Subnet الأخير) | ARP، DHCP، اكتشاف؛ أو هجوم Smurf قديم |
| Multicast (`224.0.0.0/4`، و`ff00::/8` في IPv6) | Routing Protocols واكتشاف (OSPF، mDNS، LLMNR) |
| `ff:ff:ff:ff:ff:ff` في الطبقة 2 | Broadcast في الـ LAN |
| عنوان DNS خارجي غير معتمد (مثل `198.51.100.53` بدل الـ Resolver الداخلي) | تجاوز Policy أو DNS tunneling |

**أنماط الوجهة في التسلل:**

- **وجهة واحدة، Ports كثيرة:** مسح عمودي لجهاز (Vertical scan).
- **وجهات كثيرة، Port واحد:** مسح أفقي (Horizontal sweep)، مثل البحث عن 445 أو 3389 في الشبكة؛ نمط الديدان.
- **وجهة خارجية واحدة متكررة بانتظام:** Beaconing إلى C2.
- **وجهة خارجية تتلقى حجماً كبيراً:** تسريب.
- **وجهات داخلية كثيرة من جهاز مستخدم:** حركة جانبية.

**إثراء الوجهة:** بعد استخراج العنوان، ابحث عنه في: سجلات DNS (أي اسم حُل إليه؟)، وخدمات السمعة والاستخبارات، وWHOIS/RDAP (من يملك النطاق والكتلة؟)، والـ CMDB (إن كان داخلياً). وانتبه أن عنوان خدمة سحابية مشتركة قد يستضيف آلاف المواقع، فالسمعة يجب أن تُقرأ مع اسم النطاق (الـ SNI أو Host).

```mermaid
flowchart TD
    D["عنوان الوجهة"] --> I{"داخلي أم خارجي؟"}
    I -->|"داخلي"| C["CMDB: ما الأصل؟ حرج؟"]
    I -->|"خارجي"| R["DNS + SNI + سمعة + WHOIS"]
    C & R --> P{"النمط؟"}
    P --> V["Ports كثيرة → مسح عمودي"]
    P --> H["وجهات كثيرة → مسح أفقي"]
    P --> B["تكرار منتظم → Beacon"]
```

#### مثال عملي

على PCAP الاصطناعي (نُفذ فعلاً على PCAP اصطناعي)، Statistics → Endpoints في Wireshark أو بـ tshark نرى الوجهات ونربطها بالـ DNS:

```text
$ tshark -r lab.pcap -Y dns -T fields -e frame.number -e dns.qry.name -e dns.a
3	updates.example.com
4	updates.example.com	198.51.100.80
$ tshark -r lab.pcap -Y 'ip.dst==198.51.100.80' | head -3
    5   0.040000  10.10.20.15 → 198.51.100.80 TCP 66 49832 → 80 [SYN] Seq=0 Win=64240 Len=0 MSS=1460 SACK_PERM WS=128
    7   0.060000  10.10.20.15 → 198.51.100.80 TCP 54 49832 → 80 [ACK] Seq=1 Ack=1 Win=64256 Len=0
    8   0.070000  10.10.20.15 → 198.51.100.80 HTTP 147 GET /dl/setup.sh HTTP/1.1
```

الوجهة الخارجية `198.51.100.80` حُلت من `updates.example.com` قبل الاتصال مباشرة (الـ Frame 4 ثم 5)، فاسم النطاق هو مؤشر الوجهة الحقيقي. والوجهة الداخلية `10.10.30.5` تلقت سبع محاولات اتصال من `203.0.113.66` على Ports مختلفة: **هدف مسح عمودي**. ومن الردود نعرف أن الـ Ports 22 و443 مفتوحة (SYN-ACK)، والباقي مغلقة (RST-ACK):

```text
   19   0.180000   10.10.30.5 → 203.0.113.66 TCP 54 22 → 61000 [SYN, ACK] Seq=0 Ack=1 Win=8192 Len=0
   17   0.160000   10.10.30.5 → 203.0.113.66 TCP 54 21 → 61000 [RST, ACK] Seq=1 Ack=1 Win=8192 Len=0
```

#### الأخطاء الشائعة

- **حظر عنوان سحابي مشترك** لأنه وجهة مشبوهة، فتتعطل خدمات أخرى عليه.
- **تجاهل وجهات Multicast/Broadcast** وهي قد تكشف تسميم LLMNR/NBT-NS أو اكتشاف شبكي.
- **عدم الربط بالـ DNS** فيبقى العنوان رقماً بلا سياق.
- **الخلط بين المسح الأفقي والعمودي.**
- **نسيان أن وجهة الرد هي المبادر** عند قراءة Packets الرد.

#### استكشاف الأعطال

1. **وجهة خارجية بلا استعلام DNS قبلها:** الاتصال بعنوان IP مباشر (مشبوه)، أو الـ DNS عبر DoH مشفر، أو الاستعلام قبل بداية الالتقاط.
2. **وجهات كثيرة مجهولة:** استخدم Statistics → Endpoints مع GeoIP/ASN (إن كانت القواعد مثبتة) لتجميعها.
3. **وجهة داخلية لا تُعرف:** راجع الـ CMDB وDHCP وسجلات الـ Switch.
4. **حركة إلى Resolver خارجي:** تحقق من Policy الـ DNS ومن أن الـ Firewall يمنع UDP/TCP 53 الصادر إلا من الـ Resolvers الداخلية.

#### نقاط مهمة للامتحان

- عنوان الوجهة يحدد الهدف أو مكان C2/التسريب.
- وجهة واحدة وPorts كثيرة = مسح عمودي؛ وجهات كثيرة وPort واحد = مسح أفقي.
- فلتر Wireshark: `ip.dst ==`.
- اربط الوجهة بالـ DNS والـ SNI والسمعة وWHOIS.
- SYN-ACK من الوجهة = Port مفتوح؛ RST-ACK = مغلق؛ لا رد = مرشح.

#### أسئلة مراجعة

1. جهاز داخلي أرسل SYN إلى 254 عنواناً في الشبكة على Port 445 خلال دقيقة. ما النمط؟
   <details><summary>الإجابة</summary>مسح أفقي (Sweep) لـ SMB، غالباً جهاز مصاب يبحث عن ضحايا.</details>
2. كيف تعرف اسم النطاق المرتبط بوجهة خارجية في PCAP؟
   <details><summary>الإجابة</summary>من استعلام وجواب DNS قبل الاتصال، أو من Header Host في HTTP، أو من الـ SNI في TLS Client Hello.</details>
3. ما فلتر Wireshark لعرض كل ما أُرسل إلى 10.10.30.5؟
   <details><summary>الإجابة</summary>`ip.dst == 10.10.30.5`.</details>
4. الوجهة ردت بـ RST-ACK على SYN. ماذا يعني؟
   <details><summary>الإجابة</summary>أن الـ Port مغلق (لا خدمة تستمع)، والجهاز موجود.</details>
5. لماذا يجب الحذر عند حظر عنوان وجهة تابع لمزود CDN؟
   <details><summary>الإجابة</summary>لأن العنوان قد يخدم مواقع شرعية كثيرة، فحظره يقطعها كلها؛ الأفضل الحظر بالنطاق أو الـ URL.</details>

#### اللابات وبنك الأسئلة

- [وحدة CCNA Cybersecurity 04: تحليل التسلل عبر الشبكة](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/README.md).
- [Lab: Protocol headers on the wire and file extraction from TCP streams with Wireshark/tshark](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-01-protocol-headers-and-file-extraction/README.md) — المستوى الأساسي.
- [Lab: Intrusion PCAP investigation: sweep, scan, web-shell upload, tool download and three exfiltration channels](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-04-intrusion-pcap-investigation/README.md) — المستوى المتوسط.
- [Lab: Header anomalies and evasion: ARP/RA spoofing, stealth scans, fragment overlap, tunnels, spoofed mail, SNI/DNS and h2c](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-07-header-anomalies-and-evasion/README.md) — المستوى المتقدم.
- [Lab: Multi-stage intrusion reconstruction: phishing to exfiltration with file carving, XOR decoding, YARA and one UTC timeline](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-08-multi-stage-intrusion-reconstruction/README.md) — المستوى المتقدم.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/ccnacbr-200-201-v1.2/4.7.b.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).

<a id="topic-4.7.c"></a>
### 4.7.c — عناصر التسلل في PCAP: الـ Port المصدر (Source port)

#### الشرح

**الـ Port المصدر (Source port)** رقم من 16 بت (0–65535) في Header الـ TCP أو UDP يحدد **التطبيق أو الـ Socket** المرسل على جهاز المصدر. في الاتصال العادي يختار نظام تشغيل الـ Client Port مصدر **مؤقتاً (Ephemeral)** عشوائياً من نطاق ديناميكي، ويستمع الـ Server على Port معروف (الوجهة). ولذلك قراءة الـ Port المصدر تساعدك في:

**1) تحديد الاتجاه والدور:** في الرد يصبح Port الـ Server (مثل 80) هو المصدر. فإذا رأيت `src port 80 → dst port 49832`، فهذا رد من Server ويب.

**2) بصمة نظام التشغيل والأداة:** النطاقات المؤقتة الافتراضية تختلف:

| النظام | النطاق المؤقت الافتراضي (قابل للتغيير) |
|---|---|
| المعيار IANA (RFC 6335) | 49152–65535 |
| Windows (Vista وما بعدها) | 49152–65535 |
| Linux (القيمة الشائعة) | 32768–60999 |

فـ Port مصدر 49832 يتسق مع Windows أو أي نظام يتبع IANA، وPort مثل 33012 يتسق مع Linux. وهي دلائل لا إثبات.

**3) كشف الأدوات والشذوذ:**

- **Port مصدر ثابت لاتصالات متعددة** (كما في مثالنا: 61000 لكل محاولات المسح): أدوات المسح التي تصنع الـ Packets بنفسها (مثل SYN scan) لا تستخدم Socket نظام التشغيل، فيبقى الـ Port ثابتاً أو قليل التغير. أما الاتصالات العادية فكل اتصال بـ Port مؤقت جديد.
- **Port مصدر منخفض معروف** من Client، مثل 53 أو 80 أو 20: حيلة قديمة لتجاوز ACL عديمة الحالة تسمح بالحركة «القادمة من 53» ظناً أنها ردود DNS.
- **Port مصدر 0:** غير صالح في الاستخدام العادي؛ يدل على Packet مصنوعة أو بصمة نظام.
- **Port مصدر يتزايد تسلسلياً بانتظام** لاتصالات كثيرة: أداة آلية.

**4) ربط الاتصالات بالعمليات:** على الـ Host، الـ Port المصدر مع الوقت يربط الاتصال بالعملية (`netstat -ano` أو `ss -tnp` أو حدث Sysmon 3)؛ هكذا تعرف أي برنامج أرسل الحركة.

```mermaid
sequenceDiagram
    participant C as Client 10.10.20.15
    participant S as Server 198.51.100.80
    C->>S: SYN  sport 49832 → dport 80
    S-->>C: SYN-ACK sport 80 → dport 49832
    Note over C,S: الـ Port المصدر يتبادل مع الوجهة في الردود
```

#### مثال عملي

من tcpdump على PCAP الاصطناعي (نُفذ فعلاً على PCAP اصطناعي):

```text
$ tcpdump -nn -r lab.pcap 'tcp[tcpflags] & tcp-syn != 0'
00:00:00.050000 IP 10.10.20.15.49832 > 198.51.100.80.80: Flags [S], seq 1000, win 64240, options [mss 1460,sackOK,wscale 7,eol], length 0
00:00:00.060000 IP 198.51.100.80.80 > 10.10.20.15.49832: Flags [S.], seq 5000, ack 1001, win 65160, options [mss 1460,sackOK,wscale 7,eol], length 0
00:00:00.160000 IP 203.0.113.66.61000 > 10.10.30.5.21: Flags [S], seq 777, win 1024, options [mss 1460], length 0
00:00:00.180000 IP 203.0.113.66.61000 > 10.10.30.5.22: Flags [S], seq 777, win 1024, options [mss 1460], length 0
...
```

(في tcpdump يظهر الـ Port بعد آخر نقطة من العنوان: `10.10.20.15.49832`.) الملاحظات:

- الـ Client `10.10.20.15` استخدم 49832 (مؤقت)، والرد جاء **من** الـ Port 80.
- المهاجم `203.0.113.66` استخدم **الـ Port المصدر نفسه 61000** و**رقم التسلسل نفسه 777** و**نافذة 1024** لكل المحاولات: بصمة أداة مسح تصنع Packets خاماً، لا اتصالات نظام تشغيل.

#### الأخطاء الشائعة

- **ظن أن الـ Port المصدر يحدد الخدمة:** الخدمة يحددها Port الـ Server (الوجهة في الطلب).
- **الحكم على النظام من الـ Port المصدر وحده** والنطاقات قابلة للتعديل.
- **تجاهل ثبات الـ Port المصدر** في محاولات متعددة، وهو علامة أداة.
- **الثقة بقواعد ACL تسمح بـ «source port 53»** دون حالة.
- **الخلط بين ترتيب العرض في tcpdump** (العنوان.الـ Port).

#### استكشاف الأعطال

1. **لا تعرف أي عملية استخدمت الـ Port:** اجمع `ss -tnp` أو `netstat -ano` في الوقت نفسه، أو فعّل Sysmon 3 ليُسجل الـ Port والعملية.
2. **اتصالات كثيرة تفشل بسبب نفاد الـ Ports المؤقتة:** على Proxy أو NAT مزدحم، راقب استهلاك الـ PAT وزد العناوين أو النطاق.
3. **قاعدة Firewall تعتمد على الـ Port المصدر:** أعد كتابتها بالوجهة والحالة.
4. **NAT يغير الـ Port المصدر (PAT):** استخدم سجلات الترجمة لربط الـ Port الخارجي بالداخلي.

#### نقاط مهمة للامتحان

- الـ Port المصدر للـ Client مؤقت عادة (IANA: 49152–65535)، والـ Server يرد من Port الخدمة.
- Port مصدر ثابت عبر محاولات كثيرة = أداة تصنع Packets (مثل ماسح SYN).
- Ports مصدر منخفضة من Client (53، 80، 20) حيلة لتجاوز الترشيح عديم الحالة.
- الـ PAT يغير الـ Port المصدر؛ ارجع لسجلات الترجمة.
- الـ Port المصدر + الوقت يربطان الاتصال بالعملية على الـ Host.

#### أسئلة مراجعة

1. Packet من `198.51.100.80:443` إلى `10.10.20.15:51200`. من الـ Server ومن الـ Client؟
   <details><summary>الإجابة</summary>الـ Server هو 198.51.100.80 (Port 443 هو Port الخدمة)، والـ Client 10.10.20.15 بـ Port مؤقت 51200؛ هذه Packet رد.</details>
2. مئة SYN من المصدر نفسه بـ Port مصدر 40000 ثابت إلى Ports مختلفة. ماذا تستنتج؟
   <details><summary>الإجابة</summary>أداة مسح تصنع Packets خاماً (مثل SYN scan)، لا اتصالات تطبيق عادية.</details>
3. ما النطاق المؤقت الذي توصي به IANA؟
   <details><summary>الإجابة</summary>49152–65535.</details>
4. لماذا قد يستخدم مهاجم Port مصدر 53؟
   <details><summary>الإجابة</summary>لتجاوز ACL عديمة الحالة تسمح بالحركة الواردة من Port 53 ظناً أنها ردود DNS.</details>
5. كيف تعرف أي برنامج على Windows فتح اتصالاً بـ Port مصدر معين؟
   <details><summary>الإجابة</summary>بـ `netstat -ano` لمعرفة الـ PID ثم Task Manager أو `Get-Process`، أو من حدث Sysmon 3 الذي يسجل الـ Port والعملية.</details>

#### اللابات وبنك الأسئلة

- [وحدة CCNA Cybersecurity 04: تحليل التسلل عبر الشبكة](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/README.md).
- [Lab: Protocol headers on the wire and file extraction from TCP streams with Wireshark/tshark](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-01-protocol-headers-and-file-extraction/README.md) — المستوى الأساسي.
- [Lab: Intrusion PCAP investigation: sweep, scan, web-shell upload, tool download and three exfiltration channels](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-04-intrusion-pcap-investigation/README.md) — المستوى المتوسط.
- [Lab: Header anomalies and evasion: ARP/RA spoofing, stealth scans, fragment overlap, tunnels, spoofed mail, SNI/DNS and h2c](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-07-header-anomalies-and-evasion/README.md) — المستوى المتقدم.
- [Lab: Multi-stage intrusion reconstruction: phishing to exfiltration with file carving, XOR decoding, YARA and one UTC timeline](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-08-multi-stage-intrusion-reconstruction/README.md) — المستوى المتقدم.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/ccnacbr-200-201-v1.2/4.7.c.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).

<a id="topic-4.7.d"></a>
### 4.7.d — عناصر التسلل في PCAP: الـ Port الوجهة (Destination port)

#### الشرح

**الـ Port الوجهة (Destination port)** في الطلب يحدد **الخدمة المستهدفة** على الـ Server. هو أهم دليل على **نوع** الهجوم أو النشاط: محاولة على 3389 تعني استهداف RDP، وعلى 445 تعني SMB. وقد صنفت IANA الـ Ports في ثلاث فئات: **المعروفة (Well-known) 0–1023**، و**المسجلة (Registered) 1024–49151**، و**الديناميكية/الخاصة 49152–65535**.

**Ports يجب أن تعرفها في سياق التسلل:**

| الـ Port | الخدمة | سياق أمني |
|---|---|---|
| 20/21 TCP | FTP بيانات/تحكم | نص واضح، كلمات مرور مكشوفة |
| 22 TCP | SSH/SFTP | تخمين كلمات المرور، Tunnels |
| 23 TCP | Telnet | نص واضح، أجهزة IoT ضعيفة |
| 25 TCP | SMTP | بريد، Relay مفتوح، رسائل مزورة |
| 53 UDP/TCP | DNS | Tunneling، تضخيم، نقل المنطقة (TCP) |
| 67/68 UDP | DHCP | DHCP مزيف |
| 69 UDP | TFTP | نقل إعدادات بلا مصادقة |
| 80 / 443 TCP | HTTP / HTTPS | هجمات الويب، C2 مختبئ |
| 110 / 143 TCP | POP3 / IMAP | بريد بنص واضح |
| 123 UDP | NTP | تضخيم |
| 135, 139, 445 TCP | RPC, NetBIOS, SMB | حركة جانبية، ديدان |
| 161/162 UDP | SNMP | Community strings افتراضية |
| 389 / 636 TCP | LDAP / LDAPS | استطلاع Active Directory |
| 1433 / 3306 / 5432 TCP | MSSQL / MySQL / PostgreSQL | قواعد بيانات مكشوفة |
| 3389 TCP | RDP | تخمين، برامج فدية |
| 4444 TCP | (غير قياسي) | Port افتراضي شائع في أدوات الاختبار والـ Reverse shells |
| 5985/5986 TCP | WinRM | تنفيذ عن بعد |

**مهارات القراءة:**

- **الـ Port لا يضمن البروتوكول:** يمكن تشغيل SSH على 443 أو C2 على 53. تحقق بمحتوى الـ Packet (Wireshark يحلل حسب الـ Port افتراضياً، ويمكنه التخمين بالمحتوى في بعض البروتوكولات؛ وDecode As للتصحيح).
- **حالة الـ Port من الرد:** SYN-ACK = مفتوح؛ RST(-ACK) = مغلق؛ لا رد أو ICMP Destination Unreachable (نوع 3، رمز 13 Administratively prohibited) = مرشح بـ Firewall.
- **في UDP:** لا Handshake؛ لا رد قد يعني مفتوحاً أو مرشحاً، وICMP Port Unreachable (نوع 3 رمز 3) يعني مغلقاً.
- **الأنماط:** Ports مخصصة لقواعد البيانات من الإنترنت = استهداف مباشر؛ 445 خارج الشبكة = خطأ إعداد أو دودة.

```mermaid
flowchart LR
    SYN["SYN → dport X"] --> R{"الرد؟"}
    R -->|"SYN-ACK"| O["مفتوح"]
    R -->|"RST-ACK"| CL["مغلق"]
    R -->|"لا رد / ICMP 3/13"| F["مرشح"]
```

#### مثال عملي

على PCAP الاصطناعي (نُفذ فعلاً على PCAP اصطناعي)، نحدد حالة كل Port وجهة استهدفه الماسح:

```text
$ tshark -r lab.pcap -Y 'ip.src==10.10.30.5 && tcp.dstport==61000' \
    -T fields -e tcp.srcport -e tcp.flags.str
21	·······A·R··
22	·······A··S·
23	·······A·R··
80	·······A·R··
443	·······A··S·
445	·······A·R··
3389	·······A·R··
```

(هنا Port الـ Server يظهر كـ Port مصدر لأننا نقرأ ردوده.) الـ Ports المفتوحة: **22 (SSH)** و**443 (HTTPS)**؛ والباقي مغلق. التقرير: «المصدر 203.0.113.66 أجرى مسح SYN على 10.10.30.5 لسبعة Ports شائعة، واكتشف SSH وHTTPS مفتوحين؛ لم تُرصد اتصالات مكتملة بعد ذلك في نافذة الالتقاط». والخطوة التالية: مراقبة محاولات دخول SSH من المصدر نفسه، والتأكد من أن إتاحة SSH مقصودة.

فلتر Wireshark للبحث عن خدمات حساسة: `tcp.dstport in {22 23 445 3389}`.

#### الأخطاء الشائعة

- **افتراض أن 443 دائماً HTTPS مشروع.**
- **قراءة الـ Port من Packet الرد على أنه الوجهة المستهدفة** (هو المصدر في الرد).
- **اعتبار عدم الرد في UDP دليلاً على أن الـ Port مغلق.**
- **نسيان الـ Ports غير القياسية** للخدمات (مثل HTTP على 8080/8443).
- **الخلط بين Port 4444 وخدمة رسمية:** ليس معيارياً لكنه شائع في أدوات الاختبار.

#### استكشاف الأعطال

1. **Wireshark يعرض البروتوكول خطأ:** استخدم Decode As، أو تحقق من المحتوى (مثلاً `SSH-2.0-` في أول Packet).
2. **لا تعرف خدمة Port مجهول:** ابحث في سجل IANA، وانظر إلى المحتوى، واسأل مالك الـ Server.
3. **ICMP Destination Unreachable كثيرة:** اقرأ النوع والرمز؛ 3/3 مغلق UDP، و3/13 منع إداري.
4. **Port مفتوح غير متوقع على Server:** تحقق على الـ Host (`ss -tulpn`) وقارن بخط الأساس (انظر 5.8.a).

#### نقاط مهمة للامتحان

- الـ Port الوجهة يحدد الخدمة المستهدفة ونوع الهجوم.
- احفظ الـ Ports الشائعة: 21، 22، 23، 25، 53، 80، 110، 143، 443، 445، 3389 وغيرها.
- SYN-ACK مفتوح، RST مغلق، لا رد مرشح؛ وفي UDP ICMP 3/3 مغلق.
- الـ Port لا يضمن البروتوكول؛ تحقق بالمحتوى.
- فئات IANA: 0–1023، 1024–49151، 49152–65535.

#### أسئلة مراجعة

1. محاولات SYN كثيرة إلى Port 3389 من عناوين إنترنت. ما الهدف المرجح؟
   <details><summary>الإجابة</summary>استهداف RDP (مسح أو تخمين كلمات مرور)، وهو مدخل شائع لبرامج الفدية.</details>
2. أرسل الماسح UDP إلى Port 161 ورجع ICMP نوع 3 رمز 3. ما حالة الـ Port؟
   <details><summary>الإجابة</summary>مغلق (Port Unreachable).</details>
3. اتصال على Port 443 أول Packet فيه بعد الـ Handshake `SSH-2.0-OpenSSH`. ما البروتوكول الحقيقي؟
   <details><summary>الإجابة</summary>SSH على Port غير قياسي (443)، غالباً لتجاوز الترشيح.</details>
4. ما الفرق بين الـ Port الوجهة في الطلب والـ Port المصدر في الرد؟
   <details><summary>الإجابة</summary>هما الرقم نفسه (Port الخدمة على الـ Server)؛ في الطلب يظهر كوجهة، وفي الرد كمصدر.</details>
5. ما الخدمة على Port 445 ولماذا تُراقب؟
   <details><summary>الإجابة</summary>SMB؛ تُستغل للحركة الجانبية وانتشار الديدان وبرامج الفدية.</details>

#### اللابات وبنك الأسئلة

- [وحدة CCNA Cybersecurity 04: تحليل التسلل عبر الشبكة](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/README.md).
- الأساسيات: [2.1 ثغرات بروتوكولات TCP/IP في كتاب CCST](../ccst-cybersecurity-100-160/02-network-security-concepts.md#topic-2.1).
- [Lab: Protocol headers on the wire and file extraction from TCP streams with Wireshark/tshark](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-01-protocol-headers-and-file-extraction/README.md) — المستوى الأساسي.
- [Lab: Intrusion PCAP investigation: sweep, scan, web-shell upload, tool download and three exfiltration channels](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-04-intrusion-pcap-investigation/README.md) — المستوى المتوسط.
- [Lab: Header anomalies and evasion: ARP/RA spoofing, stealth scans, fragment overlap, tunnels, spoofed mail, SNI/DNS and h2c](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-07-header-anomalies-and-evasion/README.md) — المستوى المتقدم.
- [Lab: Multi-stage intrusion reconstruction: phishing to exfiltration with file carving, XOR decoding, YARA and one UTC timeline](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-08-multi-stage-intrusion-reconstruction/README.md) — المستوى المتقدم.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/ccnacbr-200-201-v1.2/4.7.d.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).

<a id="topic-4.7.e"></a>
### 4.7.e — عناصر التسلل في PCAP: البروتوكولات (Protocols)

#### الشرح

تحديد **البروتوكولات** في PCAP يجيب عن: **بأي لغة تحدث الطرفان؟** وعلى مستويين:

- **بروتوكول الطبقة 3/4:** حقل **Protocol** في IPv4 (أو **Next Header** في IPv6) يحدد ما يحمله الـ IP: 1 = ICMP، 6 = TCP، 17 = UDP، 47 = GRE، 50 = ESP، 51 = AH، و58 = ICMPv6 (في IPv6). وفي Ethernet حقل **EtherType**: 0x0800 IPv4، 0x0806 ARP، 0x86DD IPv6، 0x8100 Tag VLAN (802.1Q).
- **بروتوكول التطبيق (الطبقة 7):** HTTP، DNS، TLS، SMB، SMTP، SSH... يحدده Wireshark من الـ Port افتراضياً ومن **المحللات الاستكشافية (Heuristic dissectors)** للمحتوى.

**أداة البداية:** **Statistics → Protocol Hierarchy** في Wireshark (أو `tshark -z io,phs`)؛ تعطيك شجرة البروتوكولات مع نسبة الـ Frames والبايتات، فتلاحظ فوراً ما لا ينتمي:

| ملاحظة في التسلسل الهرمي | ما قد تعنيه |
|---|---|
| حجم DNS كبير جداً مقارنة بالطبيعي | DNS tunneling أو تسريب |
| ICMP بحجم كبير أو كثير | ICMP tunneling أو مسح |
| بروتوكولات نص واضح (Telnet، FTP، HTTP Basic) | بيانات اعتماد مكشوفة |
| SMB من/إلى الإنترنت | خطأ إعداد أو هجوم |
| «Data» بلا محلل على Port غير معروف | بروتوكول مخصص (C2 محتمل) |
| IRC أو بروتوكولات P2P | Botnet قديمة أو مخالفة Policy |
| GRE/IP-in-IP غير متوقع | Tunnels تهرب |
| بيانات «Malformed» كثيرة | أداة تصنع Packets أو تهرب |

**البروتوكولات المشفرة:** مع TLS ترى `tls` ثم «Application Data» فقط. لكن تبقى معلومات مهمة: إصدار TLS، و**الـ SNI** في Client Hello، والشهادة (في TLS 1.2؛ في TLS 1.3 الشهادة مشفرة)، وبصمات JA3/JA4. ومع **QUIC** (UDP/443) يحتاج Wireshark إلى مفاتيح أيضاً.

**تطابق البروتوكول مع الـ Port:** من أقوى مؤشرات الشذوذ: **بروتوكول على Port غير متوقع** (HTTP على 53، SSH على 443)، أو **Port بغير بروتوكوله** (حركة على 53 ليست DNS صالحاً). وفلتر Wireshark مثل `tcp.port == 443 && !tls` يكشف ذلك.

```mermaid
flowchart TD
    ETH["Ethernet (EtherType)"] -->|"0x0800"| IP4["IPv4 (Protocol)"]
    ETH -->|"0x86DD"| IP6["IPv6 (Next Header)"]
    ETH -->|"0x0806"| ARP["ARP"]
    IP4 -->|"6"| TCP["TCP"] --> HTTP["HTTP / TLS / SMB / SMTP"]
    IP4 -->|"17"| UDP["UDP"] --> DNS["DNS / NTP / DHCP / QUIC"]
    IP4 -->|"1"| ICMP["ICMP"]
    IP6 -->|"58"| ICMP6["ICMPv6"]
```

#### مثال عملي

التسلسل الهرمي للبروتوكولات في PCAP الاصطناعي (نُفذ فعلاً على PCAP اصطناعي):

```text
$ tshark -r lab.pcap -q -z io,phs
===================================================================
Protocol Hierarchy Statistics
Filter:

eth                                      frames:33 bytes:2187
  arp                                    frames:2 bytes:84
  ip                                     frames:30 bytes:2041
    udp                                  frames:2 bytes:193
      dns                                frames:2 bytes:193
    tcp                                  frames:26 bytes:1700
      http                               frames:2 bytes:319
        media                            frames:1 bytes:172
      smtp                               frames:1 bytes:87
    icmp                                 frames:2 bytes:148
  ipv6                                   frames:1 bytes:62
    icmpv6                               frames:1 bytes:62
===================================================================
```

القراءة: 26 Frame TCP لكن 2 فقط HTTP و1 SMTP؛ البقية بلا بيانات تطبيق (Handshakes وRSTs) ← دليل إضافي على المسح. وطبقة `media` تحت HTTP تعني أن الرد حمل جسماً بنوع محتوى (هنا `application/x-sh`). وهناك IPv6 وICMPv6 في شبكة قد يظن مسؤولوها أنها IPv4 فقط: يجب التأكد من أن الرقابة تغطيه.

#### الأخطاء الشائعة

- **الوثوق بتسمية Wireshark للبروتوكول حسب الـ Port** دون التحقق من المحتوى.
- **تجاهل IPv6** لأن الشبكة «لا تستخدمه»، والأنظمة تفعّله افتراضياً.
- **الخلط بين رقم البروتوكول (6، 17) والـ Port.**
- **إهمال البروتوكولات بنص واضح** التي تكشف كلمات المرور.
- **عدم الانتباه لـ «Malformed Packet»** كمؤشر على أدوات مخصصة.

#### استكشاف الأعطال

1. **Wireshark يعرض «Data» فقط:** البروتوكول غير معروف أو على Port غير قياسي؛ جرب Decode As أو فعّل المحللات الاستكشافية.
2. **TLS لا يُفك:** حمّل ملف مفاتيح الـ Sessions إن توفر، وإلا حلّل البيانات الوصفية (SNI، JA3، الأحجام).
3. **HTTP لا يظهر على 8080:** تحقق من إعدادات HTTP TCP ports في التفضيلات (8080 مدرج عادة) وDecode As للباقي.
4. **QUIC يحجب الرؤية:** حلّل SNI في QUIC Initial أو امنع UDP/443 على الحافة لإجبار TCP.

#### نقاط مهمة للامتحان

- Protocol في IPv4 / Next Header في IPv6: 1 ICMP، 6 TCP، 17 UDP، 58 ICMPv6، 47 GRE، 50 ESP.
- EtherType: 0x0800 IPv4، 0x0806 ARP، 0x86DD IPv6.
- Statistics → Protocol Hierarchy أول خطوة لمعرفة البروتوكولات الموجودة.
- بروتوكول على Port غير متوقع مؤشر قوي على التهرب أو الـ Tunnels.
- مع TLS يبقى SNI وإصدار TLS والبصمات مرئية.

#### أسئلة مراجعة

1. ما قيمة حقل Protocol في IPv4 لـ UDP؟
   <details><summary>الإجابة</summary>17.</details>
2. أي ميزة في Wireshark تعطي نظرة سريعة على نسب البروتوكولات في PCAP؟
   <details><summary>الإجابة</summary>Statistics → Protocol Hierarchy.</details>
3. فلتر يكشف حركة على Port 443 ليست TLS؟
   <details><summary>الإجابة</summary>`tcp.port == 443 && !tls`.</details>
4. ما EtherType الخاص بـ ARP؟
   <details><summary>الإجابة</summary>0x0806.</details>
5. حركة DNS تمثل 40% من بايتات PCAP لجهاز مستخدم. ما الشك؟
   <details><summary>الإجابة</summary>DNS tunneling أو تسريب عبر DNS، لأن الـ DNS الطبيعي صغير الحجم.</details>

#### اللابات وبنك الأسئلة

- [وحدة CCNA Cybersecurity 04: تحليل التسلل عبر الشبكة](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/README.md).
- [Lab: Protocol headers on the wire and file extraction from TCP streams with Wireshark/tshark](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-01-protocol-headers-and-file-extraction/README.md) — المستوى الأساسي.
- [Lab: Intrusion PCAP investigation: sweep, scan, web-shell upload, tool download and three exfiltration channels](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-04-intrusion-pcap-investigation/README.md) — المستوى المتوسط.
- [Lab: Header anomalies and evasion: ARP/RA spoofing, stealth scans, fragment overlap, tunnels, spoofed mail, SNI/DNS and h2c](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-07-header-anomalies-and-evasion/README.md) — المستوى المتقدم.
- [Lab: Multi-stage intrusion reconstruction: phishing to exfiltration with file carving, XOR decoding, YARA and one UTC timeline](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-08-multi-stage-intrusion-reconstruction/README.md) — المستوى المتقدم.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/ccnacbr-200-201-v1.2/4.7.e.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).

<a id="topic-4.7.f"></a>
### 4.7.f — عناصر التسلل في PCAP: الحمولة (Payloads)

#### الشرح

**الـ Payload** هي البيانات التي يحملها البروتوكول بعد الـ Headers: نص طلب HTTP، ومحتوى ملف، وأوامر Shell، واستعلام SQL. وفي تحليل التسلل هي **الدليل المباشر** على ما فعله المهاجم: العناوين والـ Ports تقول «من ومع من»، والـ Payload تقول «ماذا».

**كيف تقرأ الـ Payload في Wireshark وأدواته:**

- **Packet Bytes pane:** عرض Hex وASCII للـ Packet المحددة.
- **Follow → TCP/UDP/HTTP/TLS Stream:** إعادة بناء المحادثة كاملة نصاً.
- **فلاتر المحتوى:** `frame contains "cmd.exe"`، و`http.request.uri contains "../"`، و`tcp.payload contains 4d:5a` (بايتات `MZ`)، و`data.len > 1000`.
- **tcpdump:** `-X` لعرض Hex وASCII، و`-A` لـ ASCII.

**ماذا تبحث عنه في الـ Payload؟**

| النمط | مثال | المعنى |
|---|---|---|
| حقن SQL | `' OR '1'='1`، `UNION SELECT` | هجوم على تطبيق ويب |
| XSS | `<script>alert(1)</script>` | حقن Script |
| اجتياز مسار | `../../etc/passwd` أو `%2e%2e%2f` | قراءة ملفات خارج الـ Root |
| حقن أوامر | `; cat /etc/passwd`، `\| whoami` | تنفيذ أوامر نظام |
| Web shell | `cmd=whoami` في POST إلى `.php` مرفوع | تحكم عن بعد |
| ملف تنفيذي | `MZ` ثم `This program cannot be run in DOS mode` | تنزيل PE |
| Base64 طويل | `powershell -enc SQBFAFgA...` | أوامر مرمزة |
| NOP sled | تسلسل `0x90` طويل | استغلال فائض ذاكرة (قديم) |
| بيانات اعتماد بنص واضح | `USER admin` / `PASS ...` في FTP | تسريب كلمات مرور |
| بيانات مرمزة في DNS | `aGVsbG8.x.example.net` | Tunneling |

**الترميز والتهرب:** المهاجمون يرمّزون الـ Payload لتجاوز التواقيع: ترميز URL (`%27` = `'`)، وترميز مزدوج (`%252e`)، وUnicode، وBase64، وضغط gzip، وتقسيم الـ Payload على عدة Packets أو Fragments. Wireshark يجمع ويفك كثيراً منها، لكن يجب أن **تفك الترميز** يدوياً أحياناً (مثل CyberChef في بيئة آمنة).

**التشفير:** إذا كان الـ Payload مشفراً (TLS، SSH)، لا تراه في PCAP. يبقى: الحجم والتوقيت والاتجاه (أنماط مثل رفع كبير)، والانتقال إلى سجلات الـ Host أو الـ Proxy المفكك للتشفير.

**الخصوصية:** الـ Payloads تحوي بيانات شخصية ورسائل؛ لا تفحصها إلا ضمن صلاحيات التحقيق.

```mermaid
flowchart LR
    H["Headers: من؟ إلى أين؟ أي Port؟"] --> PL["Payload: ماذا؟"]
    PL --> D{"مشفر؟"}
    D -- لا --> R["اقرأ: Follow Stream، فك الترميز، طابق الأنماط"]
    D -- نعم --> M["بيانات وصفية + سجلات المضيف/الـ Proxy"]
```

#### مثال عملي

قراءة Payload طلب HTTP بالـ Hex وASCII في tcpdump على PCAP الاصطناعي (نُفذ فعلاً على PCAP اصطناعي):

```text
$ tcpdump -nn -X -r lab.pcap 'tcp port 80 and tcp[13]&8!=0' | head -11
00:00:00.080000 IP 10.10.20.15.49832 > 198.51.100.80.80: Flags [P.], seq 1001:1094, ack 5001, win 502, length 93: HTTP: GET /dl/setup.sh HTTP/1.1
	0x0000:  4500 0085 0001 0000 4006 31d6 0a0a 140f  E.......@.1.....
	0x0010:  c633 6450 c2a8 0050 0000 03e9 0000 1389  .3dP...P........
	0x0020:  5018 01f6 d180 0000 4745 5420 2f64 6c2f  P.......GET./dl/
	0x0030:  7365 7475 702e 7368 2048 5454 502f 312e  setup.sh.HTTP/1.
	0x0040:  310d 0a48 6f73 743a 2075 7064 6174 6573  1..Host:.updates
	0x0050:  2e65 7861 6d70 6c65 2e63 6f6d 0d0a 5573  .example.com..Us
	0x0060:  6572 2d41 6765 6e74 3a20 6375 726c 2f38  er-Agent:.curl/8
	0x0070:  2e35 2e30 0d0a 4163 6365 7074 3a20 2a2f  .5.0..Accept:.*/
	0x0080:  2a0d 0a0d 0a                             *....
```

(الفلتر `tcp[13]&8!=0` يختار الـ Packets التي فيها علم PSH.) أول 20 بايتاً Header الـ IPv4 (`4500...`)، ثم 20 بايتاً Header الـ TCP (من `c2a8 0050` = الـ Ports 49832 و80)، ثم يبدأ الـ Payload عند `4745 5420` = `GET `. والـ Payload يكشف المسار `/dl/setup.sh` والـ User-Agent `curl/8.5.0`: الطلب من أداة سطر أوامر لا من متصفح. ورد الـ Server (Follow Stream في 4.6) يحمل Script Shell: هذا هو الدليل المباشر على **ما** نُزّل.

#### الأخطاء الشائعة

- **التوقف عند الـ Headers** دون فتح الـ Payload.
- **عدم فك ترميز URL أو Base64** فيفوت الهجوم.
- **فتح ملفات من الـ Payload على محطة المحلل.**
- **توقع رؤية Payload داخل TLS.**
- **قراءة Packet واحدة** بينما الـ Payload مقسم على عدة Segments؛ استخدم Follow Stream.

#### استكشاف الأعطال

1. **الـ Payload يظهر مقطوعاً:** الالتقاط بـ snaplen صغير (مثل 96 بايتاً)؛ أعد الالتقاط بـ `-s 0` (الافتراضي في الإصدارات الحديثة) أو استخدم مصدراً آخر.
2. **محتوى غير مقروء:** قد يكون مضغوطاً (gzip) أو مشفراً أو ثنائياً؛ تحقق من Content-Encoding والتوقيعات.
3. **فلتر `contains` لا يجد النص:** النص مرمز أو بأحرف مختلفة؛ جرب `matches` بتعبير نمطي غير حساس لحالة الأحرف (`(?i)`).
4. **الهجوم موزع على Fragments:** تأكد من تفعيل إعادة تجميع IP في Wireshark.

#### نقاط مهمة للامتحان

- الـ Payload هو الدليل على ما فعله المهاجم (الحقن، الأوامر، الملفات).
- اعرف أنماط SQLi وXSS واجتياز المسار وحقن الأوامر وملفات `MZ` وBase64.
- أدوات: Packet Bytes، وFollow Stream، و`frame contains`، و`tcpdump -X/-A`.
- الترميز والتقسيم أساليب تهرب؛ فك الترميز ضروري.
- الـ Payload المشفر غير مرئي في PCAP.

#### أسئلة مراجعة

1. في Payload طلب HTTP: `GET /search?q=%3Cscript%3Ealert(1)%3C%2Fscript%3E`. ما الهجوم؟
   <details><summary>الإجابة</summary>XSS: بعد فك الترميز `<script>alert(1)</script>`.</details>
2. ما فلتر Wireshark للبحث عن الـ Packets التي تحوي النص cmd.exe؟
   <details><summary>الإجابة</summary>`frame contains "cmd.exe"`.</details>
3. في Hex الـ Payload بايتات `4d 5a` في بداية جسم الرد. ماذا يعني؟
   <details><summary>الإجابة</summary>تنزيل ملف تنفيذي لـ Windows (PE، توقيع MZ).</details>
4. لماذا قد لا تجد توقيع الهجوم في Packet واحدة؟
   <details><summary>الإجابة</summary>لأن الـ Payload قد يكون مقسماً على عدة TCP Segments أو IP Fragments؛ تحتاج إعادة التجميع وFollow Stream.</details>
5. في FTP رأيت `PASS Winter2026!`. ما الخطر؟
   <details><summary>الإجابة</summary>كلمة المرور مكشوفة بنص واضح لأي شخص يلتقط الحركة؛ يجب استخدام SFTP/FTPS وتغيير كلمة المرور.</details>

#### اللابات وبنك الأسئلة

- [وحدة CCNA Cybersecurity 04: تحليل التسلل عبر الشبكة](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/README.md).
- [Lab: Protocol headers on the wire and file extraction from TCP streams with Wireshark/tshark](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-01-protocol-headers-and-file-extraction/README.md) — المستوى الأساسي.
- [Lab: Intrusion PCAP investigation: sweep, scan, web-shell upload, tool download and three exfiltration channels](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-04-intrusion-pcap-investigation/README.md) — المستوى المتوسط.
- [Lab: Header anomalies and evasion: ARP/RA spoofing, stealth scans, fragment overlap, tunnels, spoofed mail, SNI/DNS and h2c](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-07-header-anomalies-and-evasion/README.md) — المستوى المتقدم.
- [Lab: Multi-stage intrusion reconstruction: phishing to exfiltration with file carving, XOR decoding, YARA and one UTC timeline](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-08-multi-stage-intrusion-reconstruction/README.md) — المستوى المتقدم.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/ccnacbr-200-201-v1.2/4.7.f.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).

<a id="topic-4.8.a"></a>
### 4.8.a — حقول الـ Headers في تحليل التسلل: Ethernet Frame

#### الشرح

هذا الموضوع والتسعة التالية تحت الهدف 4.8 «فسّر حقول Headers البروتوكولات فيما يتعلق بتحليل التسلل». نبدأ من الطبقة 2: **Ethernet II Frame**، وهو ما يُلتقط فعلياً على الـ LAN.

**بنية الـ Frame:**

| الحقل | الحجم | الوصف | قيمته التحليلية |
|---|---|---|---|
| Preamble + SFD | 7 + 1 بايت | تزامن؛ لا تظهر في الالتقاط عادة | — |
| Destination MAC | 6 بايت | عنوان الوجهة في القطاع | Broadcast `ff:ff:ff:ff:ff:ff`، Multicast (البت الأقل في أول بايت = 1) |
| Source MAC | 6 بايت | عنوان المرسل في القطاع | الـ OUI (أول 3 بايت) يكشف المُصنع، والتزوير ممكن |
| 802.1Q Tag (اختياري) | 4 بايت | TPID 0x8100 + أولوية + VLAN ID (12 بت) | وسمان متتاليان = **VLAN hopping** بالـ Tag المزدوج |
| EtherType / Length | 2 بايت | ≥ 0x0600 = EtherType؛ أقل = طول (802.3) | 0x0800 IPv4، 0x86DD IPv6، 0x0806 ARP، 0x88CC LLDP |
| Payload | 46–1500 بايت | البيانات | حجم أكبر من 1500 = Jumbo أو خطأ |
| FCS | 4 بايت | CRC للتحقق من الأخطاء | يُزال غالباً قبل الالتقاط في البرامج |

**عنوان MAC:** 48 بتاً، أول 24 بتاً **OUI** (معرف المُصنع). وفي أول بايت بتان مهمان: **I/G** (أقل بت: 0 فردي Unicast، 1 جماعي Group) و**U/L** (البت الثاني: 0 عالمي من المصنع، 1 مدار محلياً). وWireshark يعرض هذين البتين صراحة (LG bit وIG bit). العناوين المدارة محلياً شائعة في الـ VMs وفي **عناوين MAC العشوائية** للهواتف (ميزة خصوصية)، وفي أدوات التزوير.

**مؤشرات التسلل في الطبقة 2:**

- **تزوير MAC (MAC spoofing):** لتجاوز ترشيح MAC أو انتحال جهاز.
- **فيضان جدول CAM (MAC flooding):** آلاف عناوين MAC مصدر عشوائية في ثوانٍ لملء جدول الـ Switch فيتحول إلى Hub؛ يُعالج بـ **Port Security**.
- **VLAN hopping بالـ Tag المزدوج:** Frame بوسمي 802.1Q؛ يُعالج بعدم استخدام الـ Native VLAN للمستخدمين.
- **تسميم ARP** (انظر 4.8.j): MAC واحد يدعي عناوين IP كثيرة.
- **Broadcast storm** أو كثافة Broadcasts غير طبيعية.
- **OUI لا يتسق مع نوع الجهاز** (مثلاً OUI لبطاقة Raspberry Pi على Port مخصص لطابعة).

```mermaid
flowchart LR
    D["Dst MAC 6B"] --> S["Src MAC 6B"] --> Q["802.1Q 4B (اختياري)"] --> T["EtherType 2B"] --> P["Payload 46–1500B"] --> F["FCS 4B"]
```

#### مثال عملي

Frame من PCAP الاصطناعي بعرض Wireshark المفصل (نُفذ فعلاً على PCAP اصطناعي):

```text
Ethernet II, Src: VMware_aa:00:15 (00:50:56:aa:00:15), Dst: VMware_aa:00:01 (00:50:56:aa:00:01)
    Destination: VMware_aa:00:01 (00:50:56:aa:00:01)
        .... ..0. .... .... .... .... = LG bit: Globally unique address (factory default)
        .... ...0 .... .... .... .... = IG bit: Individual address (unicast)
    Source: VMware_aa:00:15 (00:50:56:aa:00:15)
        .... ..0. .... .... .... .... = LG bit: Globally unique address (factory default)
        .... ...0 .... .... .... .... = IG bit: Individual address (unicast)
    Type: IPv4 (0x0800)
```

القراءة: Wireshark ترجم الـ OUI `00:50:56` إلى `VMware`: الجهازان افتراضيان. الوجهة Unicast (IG=0)، والـ EtherType يقول إن الـ Payload هو IPv4. وطلب ARP في الـ Frame 1 كانت وجهته `ff:ff:ff:ff:ff:ff` (Broadcast):

```text
$ tcpdump -nn -e -r lab.pcap arp
00:00:00.010000 00:50:56:aa:00:15 > ff:ff:ff:ff:ff:ff, ethertype ARP (0x0806), length 42: Request who-has 10.10.20.1 tell 10.10.20.15, length 28
```

الخيار `-e` في tcpdump يعرض عناوين الطبقة 2، وهو ضروري لتحليل هجمات الطبقة 2. وفلاتر Wireshark المفيدة: `eth.src == 00:50:56:aa:00:15`، و`eth.dst == ff:ff:ff:ff:ff:ff`، و`vlan`، و`eth.type == 0x0806`.

#### الأخطاء الشائعة

- **اعتبار عنوان MAC دليلاً قاطعاً على هوية جهاز** وهو قابل للتزوير بسهولة.
- **البحث عن MAC جهاز بعيد في PCAP التُقط خلف Router:** ستجد MAC الـ Router.
- **الخلط بين EtherType وحقل Protocol في IP.**
- **توقع رؤية FCS والـ Preamble** في كل التقاط.
- **تجاهل الـ VLAN tags** فيفوت الـ Tag المزدوج.

#### استكشاف الأعطال

1. **لا ترى Tags 802.1Q:** بطاقة الشبكة أو برنامج تشغيلها يزيل الـ Tags؛ استخدم TAP أو اضبط البطاقة لتمريرها، أو التقط من Trunk.
2. **MAC Flooding مشتبه:** `show mac address-table count` على الـ Switch، وفعّل Port Security بحد أقصى.
3. **عنوان MAC يتغير لجهاز واحد:** عشوائية MAC للخصوصية في الهواتف؛ اربط بالهوية عبر 802.1X.
4. **OUI غير معروف:** ربما مدار محلياً (LG=1)؛ لا يدل على مصنع.

#### نقاط مهمة للامتحان

- Ethernet II: MAC وجهة 6B، MAC مصدر 6B، EtherType 2B، Payload 46–1500B، FCS 4B.
- EtherType: 0x0800 IPv4، 0x86DD IPv6، 0x0806 ARP، 0x8100 Tag VLAN.
- الـ OUI أول 3 بايت يحدد المُصنع؛ IG وLG بتّان في البايت الأول.
- `ff:ff:ff:ff:ff:ff` Broadcast.
- هجمات L2: MAC spoofing، MAC flooding، VLAN hopping، تسميم ARP.

#### أسئلة مراجعة

1. ما قيمة EtherType التي تدل على أن الـ Frame يحمل IPv6؟
   <details><summary>الإجابة</summary>0x86DD.</details>
2. آلاف عناوين MAC مصدر مختلفة من Port واحد خلال ثوانٍ. ما الهجوم؟
   <details><summary>الإجابة</summary>MAC flooding (فيضان جدول CAM) لتحويل الـ Switch إلى سلوك Hub.</details>
3. لماذا يكون MAC المصدر لحركة الإنترنت في الالتقاط هو MAC الـ Gateway؟
   <details><summary>الإجابة</summary>لأن عنوان MAC يتغير عند كل Hop؛ آخر جهاز أرسل الـ Frame في هذا القطاع هو الـ Router.</details>
4. ما الدليل على هجوم VLAN hopping في Frame ملتقط؟
   <details><summary>الإجابة</summary>وجود وسمي 802.1Q متتاليين (Tag مزدوج).</details>
5. ماذا يخبرك أول 3 بايت من عنوان MAC؟
   <details><summary>الإجابة</summary>الـ OUI، أي معرف المُصنع (ما لم يكن العنوان مداراً محلياً).</details>

#### اللابات وبنك الأسئلة

- [وحدة CCNA Cybersecurity 04: تحليل التسلل عبر الشبكة](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/README.md).
- [Lab: Protocol headers on the wire and file extraction from TCP streams with Wireshark/tshark](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-01-protocol-headers-and-file-extraction/README.md) — المستوى الأساسي.
- [Lab: Intrusion PCAP investigation: sweep, scan, web-shell upload, tool download and three exfiltration channels](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-04-intrusion-pcap-investigation/README.md) — المستوى المتوسط.
- [Lab: Sensor placement and visibility: tagged SPAN vs edge TAP, NAT, tunnels, SPAN loss and Flexible NetFlow](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-06-sensor-placement-and-visibility/README.md) — المستوى المتوسط.
- [Lab: Header anomalies and evasion: ARP/RA spoofing, stealth scans, fragment overlap, tunnels, spoofed mail, SNI/DNS and h2c](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-07-header-anomalies-and-evasion/README.md) — المستوى المتقدم.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/ccnacbr-200-201-v1.2/4.8.a.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).

<a id="topic-4.8.b"></a>
### 4.8.b — حقول الـ Headers في تحليل التسلل: IPv4

#### الشرح

Header الـ **IPv4** طوله 20 بايتاً على الأقل (حتى 60 مع الخيارات). وكل حقل فيه قد يحمل أثراً لهجوم أو أداة:

| الحقل | الحجم | الوصف | قيمته التحليلية |
|---|---|---|---|
| Version | 4 بت | 4 | — |
| IHL | 4 بت | طول الـ Header بكلمات 32 بت (5 = 20 بايتاً) | IHL > 5 = خيارات IP (نادرة، مثل Source routing = مريب) |
| DSCP/ECN | 8 بت | الـ QoS | قيم غريبة من مستخدمين = قنوات خفية أو إساءة QoS |
| Total Length | 16 بت | طول الـ Packet كاملة | يجب أن يتسق مع الالتقاط |
| Identification | 16 بت | معرف لإعادة تجميع الـ Fragments | أنماطه تكشف نظام التشغيل أو أداة؛ ثابت = Packets مصنوعة |
| Flags | 3 بت | Reserved، DF (لا تجزئة)، MF (المزيد من الـ Fragments) | البت المحجوز = 1 مريب («evil bit»)، DF في Path MTU |
| Fragment Offset | 13 بت | موضع الـ Fragment بوحدات 8 بايت | Fragments متداخلة (Teardrop) أو صغيرة جداً للتهرب |
| TTL | 8 بت | ينقص 1 عند كل Router | قيمة البدء تكشف النظام (64 Linux/macOS، 128 Windows، 255 أجهزة شبكة)؛ تغيره المفاجئ = تزوير |
| Protocol | 8 بت | 1 ICMP، 6 TCP، 17 UDP، 47 GRE، 50 ESP | بروتوكولات Tunnels غير متوقعة |
| Header Checksum | 16 بت | سلامة الـ Header | يُحسب على الـ NIC أحياناً فيظهر خطأ في الالتقاط المحلي |
| Source / Destination | 32 بت لكل | العناوين | تزوير، عناوين خاصة من الإنترنت، Land attack (المصدر = الوجهة) |

**الـ TTL في التحليل:** إذا وصلت Packets من «المصدر نفسه» بقيم TTL مختلفة جداً (مثلاً 52 ثم 110)، فهذا يوحي بأن مرسلَين مختلفين يستخدمان العنوان نفسه (تزوير). وقيمة TTL المتبقية تقدّر عدد الـ Hops: TTL=52 من نظام يبدأ بـ 64 تعني نحو 12 Hop. وTTL منخفض جداً لـ Packets داخلية قد يدل على Routing Loop أو على **traceroute**.

**التجزئة والتهرب:** المهاجم يقسم الهجوم على Fragments صغيرة أو متداخلة لكي لا يرى الـ IDS الذي لا يعيد التجميع التوقيع كاملاً، أو ليُعيد الـ IDS التجميع بطريقة تختلف عن الهدف (مشكلة **Policies إعادة التجميع** بين أنظمة التشغيل). وهجمات قديمة مثل **Teardrop** (Fragments متداخلة) و**Ping of Death** (Packet أكبر من 65535 بعد التجميع) تُعرف بهذه الحقول.

```mermaid
flowchart LR
    A["Ver | IHL | DSCP/ECN | Total Length"] --> B["Identification | Flags | Fragment Offset"] --> C["TTL | Protocol | Header Checksum"] --> D["Source Address"] --> E["Destination Address"] --> F["Options (إن وُجدت)"]
```

#### مثال عملي

Header IPv4 من الـ Frame 5 في PCAP الاصطناعي (نُفذ فعلاً على PCAP اصطناعي):

```text
Internet Protocol Version 4, Src: 10.10.20.15, Dst: 198.51.100.80
    0100 .... = Version: 4
    .... 0101 = Header Length: 20 bytes (5)
    Differentiated Services Field: 0x00 (DSCP: CS0, ECN: Not-ECT)
    Total Length: 52
    Identification: 0x0001 (1)
    000. .... = Flags: 0x0
        0... .... = Reserved bit: Not set
        .0.. .... = Don't fragment: Not set
        ..0. .... = More fragments: Not set
    ...0 0000 0000 0000 = Fragment Offset: 0
    Time to Live: 64
    Protocol: TCP (6)
    Header Checksum: 0x3227 [validation disabled]
    Source Address: 10.10.20.15
    Destination Address: 198.51.100.80
```

وحقول تستحق الملاحظة في الحركة نفسها: ردود الـ Server `198.51.100.80` وصلت بـ **TTL 52** (نظام يبدأ بـ 64 على بعد نحو 12 Hop)، وPackets المسح من `203.0.113.66` وصلت بـ **TTL 45**. أما **Identification = 1** في كل الـ Packets فبصمة أداة صناعة Packets (Scapy) استخدمناها لتوليد الملف، وفي حركة حقيقية من نظام تشغيل يتغير هذا الحقل. ومثل هذه البصمات بالضبط ما يستخدمه المحلل لتمييز الحركة المصنوعة.

فلاتر مفيدة: `ip.ttl < 10`، و`ip.flags.mf == 1 || ip.frag_offset > 0` (كل الـ Fragments)، و`ip.hdr_len > 20` (خيارات)، و`ip.src == ip.dst`.

#### الأخطاء الشائعة

- **قراءة IHL كعدد بايتات:** هو بكلمات 4 بايت (5 × 4 = 20).
- **اعتبار Checksum الخاطئ في الالتقاط المحلي هجوماً:** غالباً Checksum offload على بطاقة الشبكة.
- **الجزم بنظام التشغيل من الـ TTL وحده.**
- **تجاهل الـ Fragments** وهي أداة تهرب كلاسيكية.
- **الخلط بين Total Length (الـ Packet كاملة) وIHL (الـ Header فقط).**

#### استكشاف الأعطال

1. **أخطاء Checksum في كل الـ Packets الصادرة من جهاز الالتقاط:** عطّل التحقق في Wireshark أو التقط من جهاز آخر؛ السبب Offload.
2. **الـ IDS لا يكشف هجوماً مجزأ:** تأكد من تفعيل إعادة تجميع IP (defrag في Suricata) وPolicy التجميع المناسبة للهدف.
3. **Packets بـ TTL=1 كثيرة:** traceroute أو Loop؛ راجع ICMP Time Exceeded المرافقة.
4. **مشكلات MTU مع DF:** راقب ICMP Fragmentation Needed (نوع 3 رمز 4) وتأكد من عدم حظرها.

#### نقاط مهمة للامتحان

- Header IPv4 الأدنى 20 بايتاً؛ IHL بوحدات 4 بايت.
- TTL الابتدائي الشائع: 64 (Linux/macOS)، 128 (Windows)، 255 (أجهزة شبكة).
- Flags: DF وMF؛ مع Fragment Offset تُستخدم للتجزئة والتهرب.
- Protocol: 1 ICMP، 6 TCP، 17 UDP.
- علامات الهجوم: Fragments متداخلة، TTL غير متسق للمصدر نفسه، المصدر = الوجهة، خيارات IP غير معتادة.

#### أسئلة مراجعة

1. قيمة IHL هي 5. ما طول الـ Header؟
   <details><summary>الإجابة</summary>20 بايتاً (5 × 4).</details>
2. Packet وصلت بـ TTL=118. ما نظام التشغيل المرجح للمرسل وكم Hop تقريباً؟
   <details><summary>الإجابة</summary>Windows (يبدأ بـ 128) على بعد نحو 10 Hops.</details>
3. ما معنى بت MF = 1؟
   <details><summary>الإجابة</summary>توجد Fragments أخرى بعد هذه الـ Fragment.</details>
4. كيف يستخدم المهاجم التجزئة لتجاوز الـ IDS؟
   <details><summary>الإجابة</summary>بتقسيم الهجوم على Fragments صغيرة أو متداخلة لا يجمعها الـ IDS بالطريقة نفسها التي يجمعها بها الهدف، فلا يطابق التوقيع.</details>
5. Packet عنوان مصدرها يساوي عنوان وجهتها والـ Port نفسه. ما الهجوم؟
   <details><summary>الإجابة</summary>Land attack (هجوم حجب خدمة قديم).</details>

#### اللابات وبنك الأسئلة

- [وحدة CCNA Cybersecurity 04: تحليل التسلل عبر الشبكة](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/README.md).
- [Lab: Protocol headers on the wire and file extraction from TCP streams with Wireshark/tshark](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-01-protocol-headers-and-file-extraction/README.md) — المستوى الأساسي.
- [Lab: Intrusion PCAP investigation: sweep, scan, web-shell upload, tool download and three exfiltration channels](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-04-intrusion-pcap-investigation/README.md) — المستوى المتوسط.
- [Lab: Sensor placement and visibility: tagged SPAN vs edge TAP, NAT, tunnels, SPAN loss and Flexible NetFlow](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-06-sensor-placement-and-visibility/README.md) — المستوى المتوسط.
- [Lab: Header anomalies and evasion: ARP/RA spoofing, stealth scans, fragment overlap, tunnels, spoofed mail, SNI/DNS and h2c](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-07-header-anomalies-and-evasion/README.md) — المستوى المتقدم.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/ccnacbr-200-201-v1.2/4.8.b.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).

<a id="topic-4.8.c"></a>
### 4.8.c — حقول الـ Headers في تحليل التسلل: IPv6

#### الشرح

Header الـ **IPv6** ثابت الطول **40 بايتاً**، وأبسط من IPv4: لا Checksum (تعتمد على الطبقات الأخرى)، ولا تجزئة في الـ Routers (المرسل وحده يجزئ عبر Extension header)، والخيارات نُقلت إلى **Extension headers** متسلسلة.

| الحقل | الحجم | الوصف | قيمته التحليلية |
|---|---|---|---|
| Version | 4 بت | 6 | — |
| Traffic Class | 8 بت | مثل DSCP/ECN | قنوات خفية |
| Flow Label | 20 بت | تمييز التدفقات | قيم غير معتادة قد تُستخدم للتسريب |
| Payload Length | 16 بت | طول ما بعد الـ Header الأساسي | — |
| Next Header | 8 بت | نوع الـ Header التالي (6 TCP، 17 UDP، 58 ICMPv6، 0 Hop-by-Hop، 43 Routing، 44 Fragment، 60 Destination Options) | سلاسل Extension headers طويلة = تهرب |
| Hop Limit | 8 بت | مثل TTL | قيم 255 مطلوبة في رسائل NDP (تحقق من أنها محلية) |
| Source / Destination | 128 بت لكل | العناوين | أنواع العناوين تكشف السياق |

**أنواع العناوين المهمة:**

| الـ Prefix | النوع |
|---|---|
| `2000::/3` | عالمي Unicast (و`2001:db8::/32` محجوز للتوثيق) |
| `fe80::/10` | Link-local، لا يُوجَّه |
| `fc00::/7` | Unique local (مكافئ الخاص) |
| `ff00::/8` | Multicast (`ff02::1` كل العقد، `ff02::2` كل الـ Routers) |
| `::1` | Loopback |
| `::ffff:0:0/96` | عناوين IPv4 مضمنة |

**لماذا IPv6 مهم أمنياً حتى في شبكة «IPv4 فقط»؟** لأن أنظمة التشغيل الحديثة تفعّله افتراضياً وتفضله، فيوجد **سطح هجوم غير مراقب**:

- **Rogue Router Advertisement (RA):** جهاز يعلن نفسه Router عبر ICMPv6 نوع 134، فتوجه الأجهزة حركتها إليه (هجوم وسيط). يُعالج بـ **RA Guard**.
- **DHCPv6 مزيف** لتوزيع DNS خبيث.
- **IPv6 Tunnels فوق IPv4** (Protocol 41، و6to4، وTeredo على UDP 3544) تتجاوز Firewalls IPv4.
- **Extension headers** لتهرب من الـ IDS والـ ACLs (الـ Header الحقيقي للطبقة 4 بعيد في الـ Packet).
- **عناوين الخصوصية** المتغيرة تصعب ربط النشاط بجهاز.

**المسح في IPv6 مختلف:** الـ Subnet النموذجية `/64` تحوي 2^64 عنواناً، فالمسح الأعمى للعناوين كما في IPv4 غير عملي. لذلك يعتمد المهاجم على مصادر أخرى لاكتشاف الأجهزة: الـ Multicast المحلي (Echo إلى `ff02::1` تجيب عليه كل العقد في الـ Link)، وسجلات DNS (خاصة AAAA وPTR)، والعناوين المتوقعة (مثل `::1` و`::10` للـ Servers، أو العناوين المشتقة من MAC بصيغة EUI-64 حيث يظهر `ff:fe` في منتصف معرف الـ Interface). وعلى المحلل أن يراقب هذه الأنماط، وأن يتأكد من أن سجلات الـ Firewall والـ IDS والـ NetFlow تشمل IPv6 فعلاً، وأن جرد الأصول يربط العناوين الثلاثة المحتملة لكل جهاز (Link-local وعالمي ومؤقت) بالجهاز نفسه.

```mermaid
flowchart LR
    B["IPv6 Base 40B\nNext Header=0"] --> HBH["Hop-by-Hop\nNext=44"] --> FR["Fragment\nNext=6"] --> TCP["TCP"]
```

**كيف يتعامل المحلل مع IPv6 عملياً؟** أول خطوة أن يعرف هل الشبكة تحمل حركة IPv6 فعلاً، حتى لو لم يُخطط لذلك؛ فلتر بسيط في الالتقاط أو إحصاء البروتوكولات يكفي لكشف ذلك. والخطوة الثانية أن يتحقق من أن كل أداة في سلسلة المراقبة تفهم هذا الإصدار: المستشعر، وقواعد الكشف، والـ SIEM، وجرد الأصول. والثالثة أن يراجع ضوابط الطبقة الثانية الخاصة به على الـ Switches، لأن هجمات الإعلانات المزيفة تحدث داخل الـ Link المحلي قبل أن تصل الحركة إلى أي جهاز أمني مركزي. وفي التقارير، يُكتب العنوان بصيغته المختصرة المعيارية (حذف الأصفار الـ Prefix، واستبدال أطول سلسلة أصفار بـ `::` مرة واحدة) حتى يسهل البحث عنه ومقارنته بين الأنظمة.

#### مثال عملي

Header IPv6 لـ ICMPv6 Echo من PCAP الاصطناعي (نُفذ فعلاً على PCAP اصطناعي):

```text
Internet Protocol Version 6, Src: 2001:db8:10:20::15, Dst: 2001:db8:10:30::5
    0110 .... = Version: 6
    .... 0000 0000 .... .... .... .... .... = Traffic Class: 0x00 (DSCP: CS0, ECN: Not-ECT)
    .... 0000 0000 0000 0000 0000 = Flow Label: 0x00000
    Payload Length: 8
    Next Header: ICMPv6 (58)
    Hop Limit: 64
    Source Address: 2001:db8:10:20::15
    Destination Address: 2001:db8:10:30::5
```

القراءة: Next Header = 58 مباشرة (لا Extension headers)، وPayload Length = 8 (رسالة Echo بلا بيانات)، وHop Limit 64. وفي tcpdump:

```text
00:00:00.320000 IP6 2001:db8:10:20::15 > 2001:db8:10:30::5: ICMP6, echo request, id 7, seq 1, length 8
```

وفلاتر للبحث عن هجمات IPv6: `icmpv6.type == 134` (Router Advertisements؛ تحقق أن مصدرها Routers معروفة فقط)، و`ipv6.nxt == 44` (Fragments)، و`ip.proto == 41` (IPv6 داخل IPv4)، و`udp.port == 3544` (Teredo).

#### الأخطاء الشائعة

- **تجاهل IPv6 في المراقبة والـ Firewall** لأن «الشبكة IPv4».
- **البحث عن Checksum في Header IPv6** وهو غير موجود.
- **ظن أن الـ Routers تجزئ في IPv6:** المرسل فقط.
- **الحكم على جهاز بعنوان خصوصية متغير** دون ربطه بالـ MAC.
- **عدم تفعيل RA Guard** على Ports المستخدمين.

#### استكشاف الأعطال

1. **أجهزة تحصل على Gateway IPv6 غير متوقع:** التقط `icmpv6.type == 134` لتحديد مصدر الإعلان، وفعّل RA Guard.
2. **الـ IDS لا يرى TCP Payload في IPv6:** تحقق من دعم المحرك لتسلسل Extension headers والتجميع.
3. **حركة تتجاوز Firewall IPv4:** ابحث عن Protocol 41 وTeredo وامنعهما إن لم تكن مطلوبة.
4. **لا تعرف أي جهاز يحمل عنواناً:** راجع الـ Neighbor Table (`show ipv6 neighbors` أو `ip -6 neigh`).

#### نقاط مهمة للامتحان

- Header IPv6 ثابت 40 بايتاً، بلا Checksum، وبلا تجزئة في الـ Routers.
- Next Header يحدد التالي: 6 TCP، 17 UDP، 58 ICMPv6، 44 Fragment، 0 Hop-by-Hop.
- Hop Limit يقابل TTL.
- fe80::/10 Link-local، ff00::/8 Multicast، fc00::/7 Unique local.
- مخاطر: RA مزيف، Tunnels فوق IPv4، Extension headers للتهرب.

#### أسئلة مراجعة

1. ما طول Header IPv6 الأساسي؟
   <details><summary>الإجابة</summary>40 بايتاً ثابتة.</details>
2. ما قيمة Next Header لـ ICMPv6؟
   <details><summary>الإجابة</summary>58.</details>
3. جهاز مستخدم يرسل ICMPv6 نوع 134. ما الخطر؟
   <details><summary>الإجابة</summary>إعلان Router مزيف (Rogue RA) قد يجعل الأجهزة توجه حركتها عبره (هجوم وسيط).</details>
4. ما الحقل في IPv6 المكافئ لـ TTL؟
   <details><summary>الإجابة</summary>Hop Limit.</details>
5. لماذا قد تستخدم البرامج الضارة Teredo أو Protocol 41؟
   <details><summary>الإجابة</summary>لنقل حركة IPv6 داخل IPv4 وتجاوز Firewalls وأدوات مراقبة لا تفحص IPv6.</details>

#### اللابات وبنك الأسئلة

- [وحدة CCNA Cybersecurity 04: تحليل التسلل عبر الشبكة](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/README.md).
- [Lab: Protocol headers on the wire and file extraction from TCP streams with Wireshark/tshark](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-01-protocol-headers-and-file-extraction/README.md) — المستوى الأساسي.
- [Lab: Intrusion PCAP investigation: sweep, scan, web-shell upload, tool download and three exfiltration channels](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-04-intrusion-pcap-investigation/README.md) — المستوى المتوسط.
- [Lab: Sensor placement and visibility: tagged SPAN vs edge TAP, NAT, tunnels, SPAN loss and Flexible NetFlow](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-06-sensor-placement-and-visibility/README.md) — المستوى المتوسط.
- [Lab: Header anomalies and evasion: ARP/RA spoofing, stealth scans, fragment overlap, tunnels, spoofed mail, SNI/DNS and h2c](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-07-header-anomalies-and-evasion/README.md) — المستوى المتقدم.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/ccnacbr-200-201-v1.2/4.8.c.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).

<a id="topic-4.8.d"></a>
### 4.8.d — حقول الـ Headers في تحليل التسلل: TCP

#### الشرح

**TCP** بروتوكول موجه للاتصال وموثوق، وHeader الـ TCP (20 بايتاً على الأقل، حتى 60 مع الخيارات) غني بالحقول التي تكشف المسح والتزوير والـ Sessions غير الطبيعية.

| الحقل | الحجم | قيمته التحليلية |
|---|---|---|
| Source / Destination Port | 16 بت لكل | الخدمة والمبادر (4.7.c/d) |
| Sequence Number | 32 بت | ISN عشوائي في الأنظمة الحديثة؛ ثابت أو متوقع = أداة أو ثغرة اختطاف Sessions |
| Acknowledgment Number | 32 بت | التالي المتوقع؛ ACK بلا Session = مسح ACK |
| Data Offset | 4 بت | طول الـ Header بكلمات 4 بايت |
| Flags | 9 بت | CWR، ECE، URG، ACK، PSH، RST، SYN، FIN (وAE/NS) |
| Window | 16 بت | نافذة الاستقبال؛ قيمها الأولية بصمة نظام/أداة؛ 0 = الطرف لا يستقبل |
| Checksum | 16 بت | سلامة |
| Urgent Pointer | 16 بت | نادر؛ استخدامه قد يكون تهرباً |
| Options | متغير | MSS، Window Scale، SACK، Timestamps؛ ترتيبها بصمة نظام التشغيل |

**الـ Handshake:** SYN ← SYN-ACK ← ACK. والإنهاء: FIN/ACK من كل طرف، أو RST للإنهاء المفاجئ.

**أنماط الأعلام في التسلل:**

| النمط | الأعلام | المعنى |
|---|---|---|
| SYN scan (نصف مفتوح) | SYN ← SYN-ACK ← **RST** من الماسح | كشف Ports مفتوحة دون إكمال الاتصال |
| Connect scan | Handshake كاملة ثم RST/FIN | أداة تستخدم Sockets النظام |
| SYN flood | سيل SYN بلا ACK، مصادر مزورة | حجب خدمة؛ جدول نصف مفتوح ممتلئ |
| NULL scan | لا أعلام | استطلاع/تهرب |
| FIN scan | FIN وحده | استطلاع |
| Xmas scan | FIN + PSH + URG | استطلاع |
| ACK scan | ACK وحده | معرفة قواعد الـ Firewall (مرشح أم لا) |
| SYN + FIN معاً | تركيبة غير صالحة | Packet مصنوعة للتهرب |
| RST injection | RST من طرف ثالث برقم تسلسل مناسب | قطع Sessions |

**البصمات:** مجموعة (Window الأولي، وترتيب الخيارات، وMSS، وTTL) تكشف نظام التشغيل (Passive OS fingerprinting كأداة p0f). مثلاً نافذة 1024 مع خيار MSS فقط ومع رقم تسلسل متكرر بين الـ Packets = سلوك أدوات المسح.

```mermaid
sequenceDiagram
    participant A as الماسح 203.0.113.66
    participant V as الهدف 10.10.30.5
    A->>V: SYN dport 22 (win 1024)
    V-->>A: SYN-ACK (مفتوح)
    A->>V: RST (لا يكمل المصافحة)
    A->>V: SYN dport 23
    V-->>A: RST-ACK (مغلق)
```

#### مثال عملي

Header TCP لأول SYN من الـ Client في PCAP الاصطناعي (نُفذ فعلاً على PCAP اصطناعي، مختصر):

```text
Transmission Control Protocol, Src Port: 49832, Dst Port: 80, Seq: 0, Len: 0
    Sequence Number: 0    (relative sequence number)
    Sequence Number (raw): 1000
    Acknowledgment Number: 0
    1000 .... = Header Length: 32 bytes (8)
    Flags: 0x002 (SYN)
    Window: 64240
    Options: (12 bytes), Maximum segment size, SACK permitted, Window scale, ...
        TCP Option - Maximum segment size: 1460 bytes
        TCP Option - Window scale: 7 (multiply by 128)
```

ومسح SYN نصف المفتوح كما يظهر في tcpdump (من الملف نفسه):

```text
00:00:00.180000 IP 203.0.113.66.61000 > 10.10.30.5.22: Flags [S], seq 777, win 1024, options [mss 1460], length 0
00:00:00.190000 IP 10.10.30.5.22 > 203.0.113.66.61000: Flags [S.], seq 9000, ack 778, win 8192, length 0
00:00:00.200000 IP 203.0.113.66.61000 > 10.10.30.5.22: Flags [R], seq 778, win 8192, length 0
```

(في tcpdump: `S` SYN، `.` ACK، `R` RST، `F` FIN، `P` PSH.) الـ Client الشرعي: نافذة 64240 وخيارات MSS وSACK وWindow scale (بصمة Linux حديث شائعة). الماسح: نافذة 1024 وMSS فقط، ورقم تسلسل 777 ثابت عبر كل المحاولات، ثم RST بعد SYN-ACK = **SYN scan نصف مفتوح**. لاحظ أيضاً أن Wireshark يعرض **أرقام تسلسل نسبية** (Seq=0) بينما الخام 1000؛ استخدم الخام عند مقارنة الالتقاطات.

فلاتر: `tcp.flags == 0x002` (SYN فقط)، و`tcp.flags == 0x000` (NULL)، و`tcp.flags == 0x029` (Xmas: FIN+PSH+URG)، و`tcp.flags.reset == 1`، و`tcp.analysis.flags` (مشكلات إعادة الإرسال والفجوات).

#### الأخطاء الشائعة

- **الخلط بين أرقام التسلسل النسبية والخام** في المقارنات.
- **اعتبار كل RST هجوماً:** الـ RST رد طبيعي على Port مغلق.
- **عدم تمييز SYN scan من Connect scan:** الأول يرسل RST بعد SYN-ACK، والثاني يكمل الـ Handshake.
- **تجاهل تركيبات الأعلام المستحيلة** (SYN+FIN).
- **الخلط بين Window size الخام والمحسوب** بعد Window scale.

#### استكشاف الأعطال

1. **Wireshark يعرض «TCP Retransmission» كثيراً:** فقد في الشبكة أو التقاط ناقص؛ قارن بنقطة التقاط أخرى.
2. **SYN كثيرة بلا ردود:** Port مرشح، أو SYN flood، أو مسار عودة غير متماثل.
3. **Zero Window:** الطرف المستقبل مثقل؛ قد تكون مشكلة أداء لا هجوم.
4. **RST غير متوقع يقطع Sessions:** حدد مصدره (الـ TTL والـ MAC) لتعرف هل هو الطرف الحقيقي أم IPS أم حقن.

#### نقاط مهمة للامتحان

- الـ Handshake: SYN، SYN-ACK، ACK؛ والإنهاء: FIN أو RST.
- SYN scan: SYN ← SYN-ACK ← RST من الماسح.
- NULL (لا أعلام)، FIN، Xmas (FIN+PSH+URG)، ACK scans للاستطلاع.
- Window والخيارات وTTL بصمة نظام التشغيل والأدوات.
- أرقام التسلسل العشوائية تحمي من اختطاف الـ Sessions.

#### أسئلة مراجعة

1. ما تسلسل الأعلام الذي يدل على SYN scan لـ Port مفتوح؟
   <details><summary>الإجابة</summary>SYN من الماسح، SYN-ACK من الهدف، ثم RST من الماسح.</details>
2. Packet فيها أعلام FIN وPSH وURG معاً. ما اسم المسح؟
   <details><summary>الإجابة</summary>Xmas scan.</details>
3. ماذا يعني الرد RST-ACK على SYN؟
   <details><summary>الإجابة</summary>الـ Port مغلق.</details>
4. ما الهجوم الذي يملأ جدول الاتصالات نصف المفتوحة؟
   <details><summary>الإجابة</summary>SYN flood.</details>
5. لماذا يُعد رقم تسلسل ثابت عبر عشرات Packets SYN مؤشراً؟
   <details><summary>الإجابة</summary>لأن أنظمة التشغيل تولد ISN عشوائياً لكل اتصال؛ الثبات يدل على أداة تصنع Packets خاماً.</details>

#### اللابات وبنك الأسئلة

- [وحدة CCNA Cybersecurity 04: تحليل التسلل عبر الشبكة](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/README.md).
- [Lab: Protocol headers on the wire and file extraction from TCP streams with Wireshark/tshark](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-01-protocol-headers-and-file-extraction/README.md) — المستوى الأساسي.
- [Lab: Intrusion PCAP investigation: sweep, scan, web-shell upload, tool download and three exfiltration channels](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-04-intrusion-pcap-investigation/README.md) — المستوى المتوسط.
- [Lab: Header anomalies and evasion: ARP/RA spoofing, stealth scans, fragment overlap, tunnels, spoofed mail, SNI/DNS and h2c](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-07-header-anomalies-and-evasion/README.md) — المستوى المتقدم.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/ccnacbr-200-201-v1.2/4.8.d.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).

<a id="topic-4.8.e"></a>
### 4.8.e — حقول الـ Headers في تحليل التسلل: UDP

#### الشرح

**UDP** بروتوكول بلا اتصال: لا Handshake، ولا أرقام تسلسل، ولا إعادة إرسال. Header الـ UDP بسيط جداً، **8 بايت فقط**:

| الحقل | الحجم | الوصف | قيمته التحليلية |
|---|---|---|---|
| Source Port | 16 بت | Port المرسل (اختياري، قد يكون 0) | Ports مصدر خدمات (53، 123) لاتصالات واردة غير مطلوبة = انعكاس |
| Destination Port | 16 بت | الخدمة | 53 DNS، 67/68 DHCP، 69 TFTP، 123 NTP، 161 SNMP، 514 Syslog، 1900 SSDP، 443 QUIC |
| Length | 16 بت | طول الـ Header + البيانات (≥ 8) | عدم اتساقه مع طول IP = Packet مشوهة |
| Checksum | 16 بت | اختياري في IPv4 (0 = غير محسوب)، إلزامي في IPv6 | — |

**لماذا UDP مهم في التسلل؟**

1. **سهولة التزوير:** بلا Handshake، يمكن إرسال Packet بعنوان مصدر مزور وسيذهب الرد إلى صاحب العنوان المزور. هذا أساس **هجمات الانعكاس والتضخيم (Reflection/Amplification DDoS)**: المهاجم يرسل طلباً صغيراً بعنوان الضحية إلى خدمة UDP عامة تعطي رداً أكبر بكثير. وأمثلتها التاريخية: DNS (ردود ANY كبيرة)، وNTP (`monlist` القديم)، وSSDP، وCLDAP، وMemcached. **معامل التضخيم** = حجم الرد ÷ حجم الطلب.
2. **الـ Tunnels والتسريب:** DNS (UDP 53) مسموح غالباً عبر الـ Firewalls فيُستغل للـ Tunnels.
3. **مسح UDP:** بطيء وغامض؛ Port مغلق يرد ICMP Port Unreachable (3/3)، وPort مفتوح أو مرشح قد لا يرد.
4. **QUIC/HTTP3** على UDP 443: حركة ويب مشفرة كاملة تتجاوز بعض أدوات الفحص.
5. **DHCP مزيف** (UDP 67/68) لتوزيع Gateway أو DNS خبيث.

**أنماط في PCAP:**

| النمط | الدليل |
|---|---|
| ضحية انعكاس | ردود DNS/NTP كثيرة كبيرة إلى عنوانك دون طلبات صادرة مقابلة |
| مستخدَم كعاكس | طلبات صغيرة واردة لخدمتك من «مصادر» كثيرة متنوعة |
| مسح UDP | Packets إلى Ports كثيرة وردود ICMP 3/3 |
| DNS Tunnel | استعلامات طويلة كثيرة لنطاق واحد بأسماء عشوائية |

```mermaid
sequenceDiagram
    participant M as المهاجم
    participant R as Resolver مفتوح
    participant V as الضحية 198.51.100.200
    M->>R: طلب DNS 60B (src مزور = الضحية)
    R-->>V: رد 3000B
    Note over M,V: تضخيم ×50، والضحية لم تطلب شيئاً
```

#### مثال عملي

Header UDP لاستعلام DNS من PCAP الاصطناعي (نُفذ فعلاً على PCAP اصطناعي):

```text
User Datagram Protocol, Src Port: 53111, Dst Port: 53
    Source Port: 53111
    Destination Port: 53
    Length: 45
    Checksum: 0xdf35 [unverified]
    UDP payload (37 bytes)
```

Length = 45 = 8 (Header) + 37 (رسالة DNS). وفي tcpdump يظهر الاستعلام والرد مترابطين بمعرف المعاملة 6699 (= 0x1a2b):

```text
00:00:00.030000 IP 10.10.20.15.53111 > 10.10.0.53.53: 6699+ A? updates.example.com. (37)
00:00:00.040000 IP 10.10.0.53.53 > 10.10.20.15.53111: 6699 1/0/0 A 198.51.100.80 (72)
```

حجم الرد 72 بايتاً مقابل طلب 37: نسبة طبيعية. أما في هجوم تضخيم فترى رداً بآلاف البايتات ولا طلب مقابلاً صادراً من الضحية. وفلاتر: `udp && !dns && !(udp.port==123)` لاستكشاف UDP غير المعتاد، و`udp.length > 1000 && udp.srcport == 53`، و`icmp.type == 3 && icmp.code == 3`.

#### الأخطاء الشائعة

- **توقع Handshake أو أعلام في UDP.**
- **الثقة بعنوان مصدر UDP.**
- **تفسير غياب الرد في مسح UDP بأن الـ Port مغلق.**
- **ترك خدمات UDP عامة مفتوحة** (Resolver مفتوح، NTP monlist) فتصبح عاكسات.
- **إهمال QUIC** في Policies الفحص.

#### استكشاف الأعطال

1. **ردود DNS كبيرة واردة بلا طلبات:** أنت ضحية انعكاس؛ نسق مع مزود الخدمة للترشيح الأعلى، وحدد معدل الحركة.
2. **Resolverك يُستخدم كعاكس:** امنع التكرار للعناوين الخارجية، وفعّل Response Rate Limiting.
3. **Length في UDP لا يطابق IP:** Packet مشوهة؛ قد تكون محاولة استغلال محلل؛ احفظها للتحليل.
4. **تطبيق UDP يفقد بيانات:** UDP لا يعيد الإرسال؛ الفقد قد يكون من الشبكة لا من هجوم.

#### نقاط مهمة للامتحان

- Header UDP ثمانية بايتات: Source Port، Destination Port، Length، Checksum.
- بلا اتصال: سهل التزوير، أساس هجمات الانعكاس والتضخيم.
- معامل التضخيم = حجم الرد ÷ حجم الطلب.
- مسح UDP: ICMP 3/3 = مغلق؛ لا رد = مفتوح أو مرشح.
- Ports UDP المهمة: 53، 67/68، 69، 123، 161، 514، 443 (QUIC).

#### أسئلة مراجعة

1. ما طول Header الـ UDP؟
   <details><summary>الإجابة</summary>8 بايت.</details>
2. لماذا تُستخدم بروتوكولات UDP في هجمات التضخيم لا TCP؟
   <details><summary>الإجابة</summary>لأن UDP بلا Handshake فيمكن تزوير المصدر، وبعض خدمات UDP ترد بأحجام أكبر بكثير من الطلب.</details>
3. قيمة Length في UDP = 45. ما حجم البيانات؟
   <details><summary>الإجابة</summary>37 بايتاً (45 − 8).</details>
4. طلب 64 بايتاً أنتج رداً 3200 بايت. ما معامل التضخيم؟
   <details><summary>الإجابة</summary>50.</details>
5. ما البروتوكول الذي يحمل HTTP/3 ولماذا يهم المحلل؟
   <details><summary>الإجابة</summary>QUIC على UDP 443؛ مشفر ومختلف عن TLS عبر TCP، وقد يتجاوز أدوات الفحص.</details>

#### اللابات وبنك الأسئلة

- [وحدة CCNA Cybersecurity 04: تحليل التسلل عبر الشبكة](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/README.md).
- [Lab: Protocol headers on the wire and file extraction from TCP streams with Wireshark/tshark](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-01-protocol-headers-and-file-extraction/README.md) — المستوى الأساسي.
- [Lab: Intrusion PCAP investigation: sweep, scan, web-shell upload, tool download and three exfiltration channels](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-04-intrusion-pcap-investigation/README.md) — المستوى المتوسط.
- [Lab: Header anomalies and evasion: ARP/RA spoofing, stealth scans, fragment overlap, tunnels, spoofed mail, SNI/DNS and h2c](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-07-header-anomalies-and-evasion/README.md) — المستوى المتقدم.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/ccnacbr-200-201-v1.2/4.8.e.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).

<a id="topic-4.8.f"></a>
### 4.8.f — حقول الـ Headers في تحليل التسلل: ICMP

#### الشرح

**ICMP (Internet Control Message Protocol)** بروتوكول رسائل التحكم والأخطاء في IP (رقم البروتوكول 1؛ وICMPv6 رقمه 58). Header الـ ICMP: **Type** (8 بت)، و**Code** (8 بت)، و**Checksum** (16 بت)، ثم 4 بايت تختلف حسب النوع (في Echo: Identifier وSequence)، ثم البيانات. وفي رسائل الخطأ تحمل البيانات **Header الـ IP الأصلي وأول 8 بايت من الـ Packet** التي سببت الخطأ، وهذا كنز تحليلي: يخبرك أي Packet رُفضت.

**الأنواع والرموز الأهم:**

| Type | Code | الاسم | السياق الأمني |
|---|---|---|---|
| 0 | 0 | Echo Reply | رد Ping |
| 3 | 0 | Net Unreachable | — |
| 3 | 1 | Host Unreachable | الهدف غير موجود/لا يرد على ARP |
| 3 | 3 | Port Unreachable | Port UDP مغلق (مسح UDP) |
| 3 | 4 | Fragmentation Needed and DF set | Path MTU Discovery؛ حظره يكسر الاتصالات |
| 3 | 13 | Communication Administratively Prohibited | Firewall أو ACL منعت |
| 5 | 0–3 | Redirect | إعادة توجيه؛ مزيفة = هجوم وسيط |
| 8 | 0 | Echo Request | Ping، Sweep |
| 11 | 0 | Time Exceeded (TTL) | traceroute، Loops |
| 13/14 | 0 | Timestamp Request/Reply | استطلاع قديم |

**ICMP في التسلل:**

- **Ping sweep:** Echo Request (8) من مصدر واحد إلى عناوين كثيرة لاكتشاف الأجهزة الحية.
- **traceroute:** في Linux UDP أو ICMP بـ TTL متزايد، وفي Windows (`tracert`) ICMP Echo؛ والردود Time Exceeded (11) من كل Router: رسم خريطة الشبكة.
- **ICMP tunneling:** بيانات في حقل Data لرسائل Echo؛ العلامات: **Payload كبير أو متغير** (Ping الطبيعي في Windows 32 بايتاً من الحروف `abcdefghijklmnopqrstuvwabcdefghi`، وفي Linux 56 بايتاً بنمط متزايد)، ومحتوى ثنائي أو نصي غير معتاد، وكثرة الـ Packets.
- **Smurf (قديم):** Echo إلى عنوان Broadcast بعنوان مصدر الضحية.
- **Ping of Death (قديم):** Echo مجزأ يتجاوز 65535 بعد التجميع.
- **ICMP flood:** حجب خدمة.
- **Redirect مزيف:** يغير مسار جهاز إلى المهاجم.
- **رسائل 3/13 كثيرة:** شيء يحاول الوصول إلى ما يمنعه الـ Firewall.

وفي **ICMPv6** الدور أكبر: **NDP** (Neighbor Discovery) يحل محل ARP (أنواع 135/136)، وRouter Solicitation/Advertisement (133/134)؛ لذلك لا يمكن حظر ICMPv6 بالكامل.

```mermaid
flowchart TD
    P["Packet ICMP"] --> T{"Type"}
    T -->|"8/0"| E["Echo: Payload طبيعي؟ عدد الوجهات؟"]
    T -->|"3"| U["Unreachable: اقرأ الـ Packet الأصلية المضمنة"]
    T -->|"11"| X["Time Exceeded: traceroute؟"]
    T -->|"5"| R["Redirect: من أرسله؟"]
```

**ما الذي يحسم أن رسالة ICMP طبيعية أم لا؟** ثلاثة أسئلة بسيطة: هل حجمها ومحتواها يطابقان ما تنتجه أدوات التشخيص المعروفة؟ هل عددها ووتيرتها معقولان لنشاط بشري أو مراقبة مجدولة؟ وهل المصدر والوجهة منطقيان (جهاز مراقبة يتفقد الـ Servers، لا حاسوب موظف يرسل إلى عنوان خارجي مجهول طوال الليل)؟ إذا كانت الإجابة «لا» عن أي منها فالرسالة تستحق الفحص. ويوصي معظم مصممي الشبكات بالسماح بأنواع ICMP الضرورية للتشغيل (مثل Echo من شبكات الإدارة، وFragmentation Needed، وTime Exceeded) مع تحديد معدلها، بدلاً من الحظر الشامل أو السماح الشامل.

#### مثال عملي

ICMP Echo Request من PCAP الاصطناعي (نُفذ فعلاً على PCAP اصطناعي):

```text
Internet Control Message Protocol
    Type: 8 (Echo (ping) request)
    Code: 0
    Checksum: 0x4d5a [correct]
    Identifier (BE): 1 (0x0001)
    Sequence Number (BE): 1 (0x0001)
    Data (32 bytes)
0000  61 62 63 64 65 66 67 68 69 6a 6b 6c 6d 6e 6f 70   abcdefghijklmnop
0010  71 72 73 74 75 76 77 61 62 63 64 65 66 67 68 69   qrstuvwabcdefghi
```

Payload من 32 بايتاً بالنمط المعروف لأداة Ping في Windows: طبيعي. ومقارنة بـ Tunnel ICMP (تمثيلي):

```text
14:02:11 IP 10.10.20.44 > 203.0.113.90: ICMP echo request, id 4242, seq 117, length 1032
	0x0020:  ... 7573 6572 6e61 6d65 3d66 6174 696d 613b  username=fatima;
```

Payload بطول 1024 بايتاً يحمل نصاً، وتسلسل متواصل من الطلبات إلى عنوان خارجي واحد: Tunnel أو تسريب عبر ICMP. فلاتر: `icmp.type == 8 && data.len > 64`، و`icmp.type == 3 && icmp.code == 13`، و`icmp.type == 5`.

#### الأخطاء الشائعة

- **حظر ICMP بالكامل** فيتعطل Path MTU Discovery (3/4) وتظهر مشكلات اتصال غامضة؛ وفي IPv6 تتعطل الشبكة.
- **إهمال الـ Packet الأصلية المضمنة في رسائل الخطأ.**
- **اعتبار كل Ping هجوماً:** Ping واحد بحجم طبيعي أداة تشخيص.
- **عدم فحص حجم ومحتوى الـ Payload** فيفوت الـ Tunnel.
- **الخلط بين Type وCode.**

#### استكشاف الأعطال

1. **مواقع تُفتح ببطء أو تتجمد في الإرسال الكبير:** ابحث عن ICMP 3/4 محجوبة (مشكلة Black hole MTU).
2. **ردود 3/13 من Firewall:** حدد القاعدة التي ترسلها، وقرر هل ترد أم تُسقط بصمت.
3. **Echo بأحجام كبيرة لعنوان خارجي:** افحص المحتوى وقارن بالحجم الطبيعي، وحد حجم ICMP المسموح على الحافة.
4. **Redirects غير متوقعة:** عطّل قبولها على الـ Hosts (`net.ipv4.conf.all.accept_redirects=0`) وحدد المرسل.

#### نقاط مهمة للامتحان

- Header ICMP: Type، Code، Checksum، ثم حقول حسب النوع.
- 8 Echo Request، 0 Echo Reply، 3 Unreachable (3 Port، 4 Frag needed، 13 Prohibited)، 11 Time Exceeded، 5 Redirect.
- رسائل الخطأ تضمن Header الـ IP الأصلي وأول 8 بايت.
- ICMP tunneling: Payload كبير/غير نمطي وكثير.
- Ping sweep وtraceroute أدوات استطلاع.

#### أسئلة مراجعة

1. ما Type وCode لرسالة Port Unreachable؟
   <details><summary>الإجابة</summary>Type 3، Code 3.</details>
2. ما الذي يدل على ICMP Tunnel في PCAP؟
   <details><summary>الإجابة</summary>Echo Requests كثيرة إلى وجهة واحدة بـ Payload كبير أو متغير يحمل بيانات غير نمطية (نص أو ثنائي).</details>
3. لماذا لا يجب حظر ICMP 3/4؟
   <details><summary>الإجابة</summary>لأنه ضروري لـ Path MTU Discovery؛ حظره يسبب تعطل الاتصالات ذات الـ Packets الكبيرة.</details>
4. أي رسالة ICMP يعتمد عليها traceroute؟
   <details><summary>الإجابة</summary>Time Exceeded (Type 11) من كل Router في المسار.</details>
5. ما الفائدة التحليلية من البيانات في رسالة ICMP Unreachable؟
   <details><summary>الإجابة</summary>تحتوي Header الـ IP الأصلي وأول 8 بايت (أي الـ Ports) للـ Packet التي لم تصل، فتعرف أي اتصال فشل.</details>

#### اللابات وبنك الأسئلة

- [وحدة CCNA Cybersecurity 04: تحليل التسلل عبر الشبكة](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/README.md).
- [Lab: Protocol headers on the wire and file extraction from TCP streams with Wireshark/tshark](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-01-protocol-headers-and-file-extraction/README.md) — المستوى الأساسي.
- [Lab: Intrusion PCAP investigation: sweep, scan, web-shell upload, tool download and three exfiltration channels](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-04-intrusion-pcap-investigation/README.md) — المستوى المتوسط.
- [Lab: Header anomalies and evasion: ARP/RA spoofing, stealth scans, fragment overlap, tunnels, spoofed mail, SNI/DNS and h2c](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-07-header-anomalies-and-evasion/README.md) — المستوى المتقدم.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/ccnacbr-200-201-v1.2/4.8.f.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).

<a id="topic-4.8.g"></a>
### 4.8.g — حقول الـ Headers في تحليل التسلل: DNS

#### الشرح

**DNS** يترجم الأسماء إلى عناوين، ويعمل على UDP 53 (وTCP 53 للردود الكبيرة ونقل المناطق)، وعلى DoT (TCP 853) وDoH (HTTPS 443) في الصيغ المشفرة. ولأن كل اتصال تقريباً يبدأ باستعلام DNS، فسجلاته من **أغنى مصادر التحليل**، والمهاجمون يستغلونه للـ C2 والتسريب.

**Header الـ DNS (12 بايتاً):**

| الحقل | الوصف | قيمته التحليلية |
|---|---|---|
| Transaction ID | 16 بت يربط الاستعلام بالرد | معرفات متوقعة تسهل تسميم الـ Cache |
| Flags | QR (استعلام/رد)، Opcode، AA (رد موثوق)، TC (مقطوع)، RD، RA، RCODE | RCODE 3 = NXDOMAIN؛ كثرتها = DGA |
| QDCOUNT/ANCOUNT/NSCOUNT/ARCOUNT | أعداد الأقسام | ردود بإجابات كثيرة جداً = تضخيم |
| Question | الاسم والنوع والفئة | الأسماء الطويلة والعشوائية |
| Answer | RRs: الاسم والنوع والـ TTL والبيانات | TTL منخفض جداً = Fast flux |

**أنواع السجلات:** A (IPv4)، AAAA (IPv6)، CNAME (اسم مستعار)، MX (البريد)، NS، PTR (عكسي)، TXT (نص؛ يُستغل للـ Tunnels)، SOA، SRV، و**ANY** (يُستغل للتضخيم)، وAXFR (نقل منطقة؛ استطلاع إذا سُمح به لأي أحد).

**هجمات وأنماط DNS:**

| النمط | الدليل في الحقول |
|---|---|
| DNS tunneling/تسريب | Subdomains طويلة مرمزة (Base32/Hex)، نوع TXT أو NULL، حجم ومعدل عاليان لنطاق واحد |
| DGA | NXDOMAIN كثيرة لنطاقات بأحرف عشوائية |
| Fast flux | TTL قصير جداً وعناوين A كثيرة تتغير |
| تسميم الـ Cache | ردود متعددة بمعرفات مختلفة قبل الرد الحقيقي |
| تضخيم | ردود ANY كبيرة إلى ضحية |
| نقل منطقة غير مصرح | AXFR من عنوان خارجي على TCP 53 |
| تجاوز الـ Resolver | استعلامات مباشرة إلى Resolvers خارجية أو DoH |
| نطاقات حديثة التسجيل أو Typosquatting | الاسم نفسه |

```mermaid
flowchart LR
    C["Client"] -->|"Q: A updates.example.com"| R["Resolver"]
    R -->|"Recursive"| AUTH["Authoritative"]
    R -->|"R: A 198.51.100.80 TTL 300"| C
    T["Tunnel"] -.->|"Q: TXT ndfxa2l0zq.x.example.net"| R
```

#### مثال عملي

رد DNS من PCAP الاصطناعي (نُفذ فعلاً على PCAP اصطناعي، مختصر):

```text
Domain Name System (response)
    Transaction ID: 0x1a2b
    Flags: 0x8180 Standard query response, No error
        1... .... .... .... = Response: Message is a response
        .... .0.. .... .... = Authoritative: Server is not an authority for domain
        .... ...1 .... .... = Recursion desired: Do query recursively
        .... .... 1... .... = Recursion available: Server can do recursive queries
        .... .... .... 0000 = Reply code: No error (0)
    Questions: 1
    Answer RRs: 1
    Queries
        updates.example.com: type A, class IN
    Answers
        updates.example.com: type A, class IN, addr 198.51.100.80
            Time to live: 300 (5 minutes)
```

قراءة الـ Flags `0x8180`: QR=1 (رد)، وRD=1 وRA=1 (استعلام تكراري من Resolver)، وAA=0 (ليس الـ Server المسؤول عن النطاق)، وRCODE=0. والـ TTL 300 ثانية طبيعي. وSuricata سجّل الاستعلام في EVE (حقيقي من التشغيل): `"dns":{"query":[{"type":"query","id":6699,"rrname":"updates.example.com","rrtype":"A"}]}`.

ونمط DNS Tunnel للمقارنة (تمثيلي، بصيغة Zeek `dns.log` مختصرة):

```text
ts            id.orig_h     query                                              qtype  rcode
1773480401.1  10.10.20.44   mzxw6ytboi2dqnrrgq3dimbsgu.e1.x.example.net        TXT    NOERROR
1773480401.3  10.10.20.44   ge3tcnzsgq2tmmzrgq3dgnbvha.e2.x.example.net        TXT    NOERROR
```

أسماء فرعية طويلة بترميز Base32 ومتسلسلة (e1، e2...) ونوع TXT: تسريب عبر DNS. فلاتر Wireshark: `dns.flags.rcode == 3`، و`dns.qry.type == 16` (TXT)، و`len(dns.qry.name) > 50`، و`dns.flags.response == 0 && !(ip.dst == 10.10.0.53)`.

#### الأخطاء الشائعة

- **حظر الـ DNS الخارجي دون منع DoH** فيتجاوزه المهاجم عبر HTTPS.
- **تجاهل TCP 53** وهو قد يحمل نقل المناطق أو الـ Tunnels.
- **اعتبار NXDOMAIN واحدة مؤشراً:** الأخطاء الإملائية طبيعية؛ المؤشر هو الكثرة والعشوائية.
- **إهمال سجلات الـ Resolver الداخلية** وهي تعطي الجهاز الأصلي (بخلاف الالتقاط بعد الـ Resolver).
- **عدم ربط اسم الاستعلام بالاتصال التالي.**

#### استكشاف الأعطال

1. **لا ترى الأجهزة الأصلية في سجلات DNS الخارجية:** كلها تمر بالـ Resolver الداخلي؛ فعّل تسجيل الاستعلامات عليه.
2. **استعلامات تذهب مباشرة إلى الإنترنت:** امنع UDP/TCP 53 الصادر إلا من الـ Resolvers، وراقب DoH بقوائم نطاقاته.
3. **ردود مقطوعة (TC=1):** الرد كبير ويحتاج TCP؛ تأكد أن TCP 53 غير محظور داخلياً.
4. **نطاقات DGA:** استخدم حظر DNS قائماً على السمعة (مثل Cisco Umbrella) مع تحليل الإنتروبيا.

#### نقاط مهمة للامتحان

- Header DNS: Transaction ID، Flags (QR، AA، TC، RD، RA، RCODE)، أعداد الأقسام.
- RCODE 3 = NXDOMAIN؛ كثرتها مع أسماء عشوائية = DGA.
- Tunneling: Subdomains طويلة مرمزة، TXT، معدل وحجم عاليان لنطاق واحد.
- UDP 53 للاستعلامات، TCP 53 للكبيرة وAXFR، DoT 853، DoH 443.
- TTL قصير وعناوين متغيرة = Fast flux.

#### أسئلة مراجعة

1. ما قيمة RCODE التي تعني أن النطاق غير موجود؟
   <details><summary>الإجابة</summary>3 (NXDOMAIN).</details>
2. مئات استعلامات TXT لأسماء فرعية طويلة مرمزة تحت نطاق واحد. ما الهجوم؟
   <details><summary>الإجابة</summary>DNS tunneling أو تسريب بيانات عبر DNS.</details>
3. ما معنى أن تكون الـ Flags في رد DNS هي `0x8180`؟
   <details><summary>الإجابة</summary>رد (QR=1)، استعلام تكراري مطلوب ومتاح (RD=1، RA=1)، غير موثوق (AA=0)، بلا خطأ (RCODE=0).</details>
4. طلب AXFR من عنوان إنترنت إلى خادمك المسؤول. ما الخطر؟
   <details><summary>الإجابة</summary>نقل المنطقة يكشف كل سجلات النطاق (استطلاع)؛ يجب قصره على الـ Servers الثانوية المعتمدة.</details>
5. لماذا لا يكفي منع Port 53 الصادر لمنع تجاوز الـ Resolver الداخلي؟
   <details><summary>الإجابة</summary>لأن DoH يمرر الـ DNS عبر HTTPS على Port 443؛ يجب حظر نطاقات DoH المعروفة أو إدارتها بالـ Policy.</details>

#### اللابات وبنك الأسئلة

- [وحدة CCNA Cybersecurity 04: تحليل التسلل عبر الشبكة](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/README.md).
- [Lab: Protocol headers on the wire and file extraction from TCP streams with Wireshark/tshark](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-01-protocol-headers-and-file-extraction/README.md) — المستوى الأساسي.
- [Lab: Intrusion PCAP investigation: sweep, scan, web-shell upload, tool download and three exfiltration channels](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-04-intrusion-pcap-investigation/README.md) — المستوى المتوسط.
- [Lab: Header anomalies and evasion: ARP/RA spoofing, stealth scans, fragment overlap, tunnels, spoofed mail, SNI/DNS and h2c](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-07-header-anomalies-and-evasion/README.md) — المستوى المتقدم.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/ccnacbr-200-201-v1.2/4.8.g.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).

<a id="topic-4.8.h"></a>
### 4.8.h — حقول الـ Headers في تحليل التسلل: SMTP وPOP3 وIMAP

#### الشرح

البريد الإلكتروني أكثر نقطة دخول للهجمات (الـ Phishing والمرفقات الضارة واحتيال البريد التجاري BEC). ثلاثة بروتوكولات:

| البروتوكول | الدور | الـ Ports |
|---|---|---|
| **SMTP** | **إرسال** البريد ونقله بين الـ Servers | 25 (بين الـ Servers)، 587 (Submission مع STARTTLS)، 465 (SMTPS ضمني) |
| **POP3** | **استرجاع** البريد إلى الـ Client (ينزل ويحذف غالباً) | 110، و995 (POP3S) |
| **IMAP** | **مزامنة** البريد مع بقاء النسخ على الـ Server | 143، و993 (IMAPS) |

**أوامر SMTP التي تراها في PCAP:** `HELO`/`EHLO` (تعريف الـ Server المرسل)، و`STARTTLS`، و`AUTH LOGIN` (اسم وكلمة مرور بـ Base64، أي ليست مشفرة)، و`MAIL FROM:` (**مرسل الظرف Envelope sender**)، و`RCPT TO:`، و`DATA` (ثم الرسالة بـ Headers وجسم MIME وتنتهي بسطر فيه نقطة)، و`QUIT`. والردود رقمية: 220 جاهز، 250 تم، 354 ابدأ البيانات، 421/450 مؤقت، 5xx رفض (مثلاً 550).

**Headers الرسالة (داخل DATA) المهمة للتحليل:**

| الـ Header | القيمة التحليلية |
|---|---|
| `From:` | المرسل الظاهر، **سهل التزوير** |
| `Reply-To:` | إن اختلف عن From = علامة احتيال شائعة |
| `Return-Path:` | مرسل الظرف (MAIL FROM) |
| `Received:` | سلسلة الـ Servers من الأسفل (الأقدم) إلى الأعلى؛ أصدق دليل على المصدر |
| `Message-ID` | معرف فريد؛ نطاقه قد يكشف الـ Server الحقيقي |
| `Authentication-Results:` | نتائج **SPF** و**DKIM** و**DMARC** |
| `Content-Type` / `Content-Disposition` | المرفقات ونوعها (`application/x-msdownload`، `.iso`، `.html`) |
| `X-Mailer` / `User-Agent` | البرنامج المرسل |

**آليات مصادقة البريد:** **SPF** (هل الـ Server المرسل مخول من نطاق الظرف عبر سجل TXT؟)، و**DKIM** (توقيع رقمي على الرسالة بمفتاح النطاق)، و**DMARC** (Policy تربط النطاق في From بنتائج SPF/DKIM: none، quarantine، reject).

**POP3/IMAP في التسلل:** أوامر `USER`/`PASS` في POP3 و`LOGIN` في IMAP **بنص واضح** على 110/143؛ فشل متكرر = تخمين كلمات مرور؛ تسجيلات دخول من مواقع غريبة؛ تنزيل صندوق بريد كامل = سرقة. وفي الحسابات المخترقة ينشئ المهاجمون **قواعد إعادة توجيه** لإخفاء الردود.

```mermaid
sequenceDiagram
    participant S as خادم المرسل
    participant M as mail.corp.example.com:25
    M-->>S: 220 ESMTP
    S->>M: EHLO / MAIL FROM / RCPT TO
    M-->>S: 250 OK
    S->>M: DATA (Headers + MIME + مرفق)
    M-->>S: 250 Queued
    Note over M: فحص SPF/DKIM/DMARC والمرفقات
```

#### مثال عملي

لافتة SMTP من PCAP الاصطناعي (نُفذ فعلاً على PCAP اصطناعي):

```text
00:00:00.330000 IP 10.10.40.25.25 > 10.10.20.15.50500: Flags [P.], seq 1:34, ack 1, win 8192, length 33: SMTP: 220 mail.corp.example.com ESMTP
```

ومقتطف SMTP Session غير مشفرة وHeader رسالة تصيد (تمثيلي):

```text
S: 220 mail.corp.example.com ESMTP
C: EHLO mx.bad-sender.example.net
C: MAIL FROM:<billing@bad-sender.example.net>
C: RCPT TO:<finance@corp.example.com>
C: DATA
   From: "CEO" <ceo@corp.example.com>
   Reply-To: ceo.office@freemail.example.org
   Subject: Urgent wire transfer
   Authentication-Results: mail.corp.example.com; spf=fail smtp.mailfrom=bad-sender.example.net; dkim=none; dmarc=fail header.from=corp.example.com
   Content-Type: multipart/mixed; boundary="b1"
   --b1
   Content-Type: application/x-iso9660-image; name="Invoice.iso"
```

التحليل: `From` ينتحل المدير التنفيذي بنطاق المؤسسة، لكن الظرف من نطاق آخر، وSPF وDMARC فشلا، و`Reply-To` لخدمة بريد مجاني، والمرفق ISO: **تصيد/BEC**. في Wireshark: Follow TCP Stream، أو Export Objects → IMF لاستخراج الرسالة. فلاتر: `smtp.req.command == "AUTH"`، و`imf.from`، و`pop.request.command == "PASS"`.

#### الأخطاء الشائعة

- **الثقة بحقل From** وهو قابل للتزوير.
- **قراءة سلسلة Received من الأعلى كمصدر:** المصدر الأقدم في الأسفل.
- **ظن أن `AUTH LOGIN` مشفر:** هو Base64 فقط.
- **الخلط بين أدوار SMTP (إرسال) وPOP3/IMAP (استرجاع).**
- **تجاهل اختلاف Reply-To عن From.**

#### استكشاف الأعطال

1. **رسائل مزورة باسم نطاقك تصل:** انشر SPF وDKIM وDMARC بـ Policy quarantine/reject تدريجياً.
2. **لا ترى محتوى SMTP:** الاتصال بـ STARTTLS؛ اعتمد على سجلات Gateway البريد (مثل Cisco Secure Email) لا على PCAP.
3. **فشل تسجيلات دخول IMAP كثيرة:** حدد المصادر، وطبق MFA، وعطّل المصادقة القديمة.
4. **مستخدم لا يرى الردود:** ابحث عن قواعد صندوق بريد تعيد التوجيه أو تحذف (مؤشر اختراق حساب).

#### نقاط مهمة للامتحان

- SMTP للإرسال (25، 587، 465)؛ POP3 للتنزيل (110/995)؛ IMAP للمزامنة (143/993).
- MAIL FROM (الظرف) قد يختلف عن From (الظاهر)؛ From سهل التزوير.
- سلسلة Received تُقرأ من الأسفل للأعلى.
- SPF وDKIM وDMARC تكشف الانتحال في Authentication-Results.
- POP3/IMAP/SMTP بلا TLS تكشف بيانات الاعتماد.

#### أسئلة مراجعة

1. أي بروتوكول يستخدمه Server لإرسال البريد إلى Server آخر، وعلى أي Port؟
   <details><summary>الإجابة</summary>SMTP على Port 25.</details>
2. رسالة `From:` فيها نطاق المؤسسة و`dmarc=fail`. ماذا يعني؟
   <details><summary>الإجابة</summary>الرسالة لم تجتز التحقق من أنها مرسلة فعلاً من نطاق المؤسسة؛ انتحال محتمل.</details>
3. في أي ترتيب تُقرأ Headers الـ Received لتتبع المصدر؟
   <details><summary>الإجابة</summary>من الأسفل (الأقدم، الأقرب للمصدر) إلى الأعلى.</details>
4. ما الفرق بين POP3 وIMAP؟
   <details><summary>الإجابة</summary>POP3 ينزل الرسائل إلى الـ Client (ويحذفها من الـ Server غالباً)، وIMAP يزامنها مع بقائها على الـ Server.</details>
5. لماذا تُعد `AUTH LOGIN` على Port 25 دون STARTTLS خطراً؟
   <details><summary>الإجابة</summary>لأن اسم المستخدم وكلمة المرور مرمزان بـ Base64 فقط، ويمكن فكهما من الالتقاط.</details>

#### اللابات وبنك الأسئلة

- [وحدة CCNA Cybersecurity 04: تحليل التسلل عبر الشبكة](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/README.md).
- [Lab: Protocol headers on the wire and file extraction from TCP streams with Wireshark/tshark](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-01-protocol-headers-and-file-extraction/README.md) — المستوى الأساسي.
- [Lab: Intrusion PCAP investigation: sweep, scan, web-shell upload, tool download and three exfiltration channels](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-04-intrusion-pcap-investigation/README.md) — المستوى المتوسط.
- [Lab: Header anomalies and evasion: ARP/RA spoofing, stealth scans, fragment overlap, tunnels, spoofed mail, SNI/DNS and h2c](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-07-header-anomalies-and-evasion/README.md) — المستوى المتقدم.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/ccnacbr-200-201-v1.2/4.8.h.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).

<a id="topic-4.8.i"></a>
### 4.8.i — حقول الـ Headers في تحليل التسلل: HTTP وHTTPS وHTTP/2

#### الشرح

**HTTP** بروتوكول الويب؛ وأغلب هجمات التطبيقات والـ C2 تمر عبره. نبدأ بـ **HTTP/1.1** النصي:

**الطلب:** سطر بداية `METHOD URI VERSION` (مثل `GET /dl/setup.sh HTTP/1.1`)، ثم Headers، ثم سطر فارغ، ثم جسم اختياري. **الرد:** `VERSION STATUS REASON` (مثل `HTTP/1.1 200 OK`) ثم Headers ثم الجسم.

| الحقل | القيمة التحليلية |
|---|---|
| Method | GET/POST شائعان؛ PUT/DELETE/TRACE/CONNECT على Server ويب عام = مريب؛ POST متكرر صغير = Beacon |
| URI | الحقن، واجتياز المسار، وWeb shells، وامتدادات تنفيذية |
| Host | النطاق المطلوب؛ IP خام = مريب |
| User-Agent | المتصفح أو الأداة (`curl`، `python-requests`، `sqlmap`، فارغ) |
| Referer | من أين جاء المستخدم؛ غيابه مع POST إلى صفحة دخول = آلي |
| Cookie / Authorization | Sessions وبيانات اعتماد (`Basic` = Base64 بنص واضح) |
| Content-Type / Content-Length | نوع الجسم وحجمه؛ `application/x-dosexec` = PE |
| X-Forwarded-For | العنوان الأصلي خلف Proxy/موازن (قابل للتزوير) |
| Status code | 2xx نجاح، 3xx تحويل، 401/403 رفض، 404 غير موجود، 5xx خطأ Server |
| Server / X-Powered-By | تكشف الإصدارات للمهاجم |

**HTTPS:** HTTP داخل **TLS**. لا يُرى الـ URI ولا الـ Headers ولا الجسم دون فك التشفير. ما يبقى مرئياً: **SNI** في Client Hello (اسم النطاق، إلا مع ECH)، وإصدار TLS، وقوائم Cipher suites، وبصمة **JA3/JA4** للـ Client وJA3S للـ Server، و**الشهادة** في TLS 1.2 (المُصدر، والموضوع، والصلاحية؛ الشهادات ذاتية التوقيع أو الجديدة جداً مريبة)، والأحجام والتوقيت. في TLS 1.3 الشهادة مشفرة.

**HTTP/2:** ثنائي لا نصي، يقسم البيانات إلى **Frames** على **Streams** متعددة في اتصال واحد (Multiplexing)، ويضغط الـ Headers بـ **HPACK**، والـ Headers صارت **Pseudo-headers**: `:method` و`:path` و`:authority` (بدل Host) و`:scheme` و`:status`. يُتفاوض عليه في TLS عبر **ALPN** (`h2`)، أو بنص واضح `h2c` (نادر، وقد يُستغل لتهريب الطلبات عبر Proxies لا تفهمه). وWireshark يفك HTTP/2 بعد فك TLS. وهجمات مرتبطة: **HTTP/2 Rapid Reset** (حجب خدمة بإلغاء Streams بسرعة)، و**Request smuggling** عبر التحويل بين HTTP/2 وHTTP/1.1.

```mermaid
flowchart LR
    H1["HTTP/1.1: نص، طلب واحد في كل مرة لكل اتصال"] --> H2["HTTP/2: ثنائي، Streams متعددة، HPACK، ALPN h2"]
    H2 --> H3["HTTP/3: فوق QUIC/UDP"]
    TLS["TLS: يخفي كل ما سبق إلا SNI/الشهادة/البصمات"] -.-> H1 & H2
```

#### مثال عملي

من PCAP الاصطناعي، Follow TCP Stream للطلب والرد (نُفذ فعلاً على PCAP اصطناعي):

```text
GET /dl/setup.sh HTTP/1.1
Host: updates.example.com
User-Agent: curl/8.5.0
Accept: */*

HTTP/1.1 200 OK
Server: nginx
Content-Type: application/x-sh
Content-Length: 32
```

وسجل HTTP من Suricata للـ Session نفسها (حقيقي):

```json
{"event_type":"http","http":{"hostname":"updates.example.com","url":"/dl/setup.sh","http_user_agent":"curl/8.5.0","http_content_type":"application/x-sh","http_method":"GET","protocol":"HTTP/1.1","status":200,"length":32}}
```

القراءة: أداة سطر أوامر (`curl`) نزّلت Script Shell بنجاح (200) من نطاق «تحديثات». في حاسوب مستخدم عادي هذا مريب؛ في Server بناء قد يكون طبيعياً: السياق يحسم. وفي HTTPS، كان سيظهر فقط (تمثيلي):

```text
TLSv1.3 Client Hello  SNI=updates.example.com  ALPN=h2,http/1.1  JA4=t13d1516h2_...
```

فلاتر: `http.request.method == "POST"`، و`http.user_agent contains "python"`، و`http.response.code >= 500`، و`tls.handshake.extensions_server_name`، و`http2.header.name == ":path"`.

#### الأخطاء الشائعة

- **الثقة بـ X-Forwarded-For أو User-Agent** وهما يكتبهما الـ Client.
- **توقع رؤية الـ URI في HTTPS** دون فك تشفير.
- **البحث عن Header `Host` في HTTP/2:** يحل محله `:authority`.
- **إهمال رمز الحالة** في تقييم نجاح الهجوم.
- **اعتبار Basic Authentication آمنة:** Base64 فقط.

#### استكشاف الأعطال

1. **Wireshark لا يفك HTTP/2:** يحتاج مفاتيح TLS (SSLKEYLOGFILE) أولاً، ثم يتعرف عبر ALPN.
2. **HTTP على Port غير قياسي لا يُحلل:** Decode As أو أضف الـ Port إلى تفضيلات HTTP.
3. **SNI لا يظهر:** ربما ECH (Encrypted Client Hello) أو اتصال بالـ IP مباشرة؛ اعتمد على DNS والشهادة والبصمات.
4. **الطلب والرد مقسمان:** فعّل إعادة التجميع، واستخدم Follow HTTP Stream.

#### نقاط مهمة للامتحان

- طلب HTTP: Method وURI وVersion ثم Headers؛ الرد: Status code ثم Headers.
- Headers تحليلية: Host، وUser-Agent، وReferer، وContent-Type، وCookie، وX-Forwarded-For.
- HTTPS يخفي المحتوى؛ يبقى SNI والشهادة (TLS 1.2) وJA3/JA4 والأحجام.
- HTTP/2: ثنائي، Streams، HPACK، Pseudo-headers (`:method`، `:path`، `:authority`)، ALPN `h2`.
- رموز الحالة: 200 نجح، 302 تحويل، 401/403 رفض، 404 غير موجود، 500 خطأ Server.

#### أسئلة مراجعة

1. ما الـ Pseudo-header في HTTP/2 المقابل لـ Host في HTTP/1.1؟
   <details><summary>الإجابة</summary>`:authority`.</details>
2. ما الذي يبقى مرئياً لمحلل الشبكة في HTTPS Session دون فك تشفير؟
   <details><summary>الإجابة</summary>العناوين والـ Ports، وSNI، وإصدار TLS والـ Ciphers، وبصمات JA3/JA4، والشهادة في TLS 1.2، والأحجام والتوقيت.</details>
3. User-Agent بقيمة `sqlmap/1.8` في سجلات الويب. ماذا يعني؟
   <details><summary>الإجابة</summary>أداة آلية لاختبار/استغلال حقن SQL تُستخدم ضد التطبيق.</details>
4. كيف يتفاوض الـ Client والـ Server على HTTP/2 داخل TLS؟
   <details><summary>الإجابة</summary>عبر امتداد ALPN بقيمة `h2`.</details>
5. طلبات POST صغيرة كل 30 ثانية تماماً إلى `/submit.php` بلا Referer. ما الشك؟
   <details><summary>الإجابة</summary>Beaconing من برنامج ضار إلى C2.</details>

#### اللابات وبنك الأسئلة

- [وحدة CCNA Cybersecurity 04: تحليل التسلل عبر الشبكة](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/README.md).
- [Lab: Protocol headers on the wire and file extraction from TCP streams with Wireshark/tshark](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-01-protocol-headers-and-file-extraction/README.md) — المستوى الأساسي.
- [Lab: Intrusion PCAP investigation: sweep, scan, web-shell upload, tool download and three exfiltration channels](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-04-intrusion-pcap-investigation/README.md) — المستوى المتوسط.
- [Lab: Header anomalies and evasion: ARP/RA spoofing, stealth scans, fragment overlap, tunnels, spoofed mail, SNI/DNS and h2c](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-07-header-anomalies-and-evasion/README.md) — المستوى المتقدم.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/ccnacbr-200-201-v1.2/4.8.i.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).

<a id="topic-4.8.j"></a>
### 4.8.j — حقول الـ Headers في تحليل التسلل: ARP

#### الشرح

**ARP (Address Resolution Protocol)** يربط عنوان IPv4 بعنوان MAC داخل الـ LAN. يُحمل مباشرة في Ethernet (EtherType 0x0806). وهو **بلا مصادقة**: أي جهاز يستطيع أن يقول «أنا صاحب هذا العنوان»، والأجهزة تصدقه وتحدث جداولها، حتى لو لم تطلب (ARP غير المطلوب). ولذلك هو أساس هجمات **الوسيط (MITM)** في الطبقة 2.

**حقول رسالة ARP (28 بايتاً لـ IPv4 على Ethernet):**

| الحقل | القيمة النموذجية | قيمته التحليلية |
|---|---|---|
| Hardware type | 1 (Ethernet) | — |
| Protocol type | 0x0800 (IPv4) | — |
| Hardware size / Protocol size | 6 / 4 | — |
| Opcode | 1 Request، 2 Reply | كثرة Replies بلا Requests = تسميم |
| Sender MAC | عنوان المرسل | MAC واحد يدعي عناوين IP كثيرة |
| Sender IP | عنوان المرسل | عنوان الـ Gateway من MAC غير الـ Router |
| Target MAC | في الطلب: أصفار | — |
| Target IP | العنوان المطلوب | Requests لكل عناوين الشبكة = مسح ARP |

**الأنماط:**

- **طلب عادي:** Broadcast `ff:ff:ff:ff:ff:ff` «Who has 10.10.20.1? Tell 10.10.20.15»، والرد Unicast «10.10.20.1 is at ...».
- **Gratuitous ARP (ARP غير المطلوب):** جهاز يعلن عنوانه (Sender IP = Target IP)؛ طبيعي عند الإقلاع وتبديل التوافر العالي (HSRP/VRRP)، ومستغل في التسميم.
- **تسميم ARP / ARP spoofing:** المهاجم يرسل Replies متكررة: «عنوان الـ Gateway عندي (MAC المهاجم)» إلى الضحية، و«عنوان الضحية عندي» إلى الـ Gateway، فتمر الحركة عبره. Wireshark ينبه بـ **«duplicate use of 10.10.20.1 detected!»**.
- **مسح ARP:** طلبات متتالية لكل عناوين الـ Subnet؛ أدوات الاكتشاف الداخلي (من جهاز مخترق).
- **ARP flooding:** Flooding الجداول.

**الحماية:** **Dynamic ARP Inspection (DAI)** في Switches Cisco يتحقق من رسائل ARP مقابل جدول **DHCP Snooping**، وARP ثابت للأجهزة الحرجة، وتقسيم الـ VLANs، وأدوات مراقبة مثل arpwatch. وفي IPv6 يحل محل ARP بروتوكول **NDP** (ICMPv6 135/136) وله هجماته المكافئة، وحمايته RA Guard وND Inspection.

```mermaid
sequenceDiagram
    participant V as الضحية 10.10.20.15
    participant A as المهاجم MAC aa:bb
    participant G as Gateway 10.10.20.1
    A->>V: ARP Reply: 10.10.20.1 is at aa:bb (متكرر)
    A->>G: ARP Reply: 10.10.20.15 is at aa:bb
    V->>A: حركة الضحية تذهب للمهاجم
    A->>G: يمررها (وسيط)
```

#### مثال عملي

طلب ARP طبيعي من PCAP الاصطناعي (نُفذ فعلاً على PCAP اصطناعي):

```text
Address Resolution Protocol (request)
    Hardware type: Ethernet (1)
    Protocol type: IPv4 (0x0800)
    Hardware size: 6
    Protocol size: 4
    Opcode: request (1)
    Sender MAC address: VMware_aa:00:15 (00:50:56:aa:00:15)
    Sender IP address: 10.10.20.15
    Target MAC address: 00:00:00_00:00:00 (00:00:00:00:00:00)
    Target IP address: 10.10.20.1
```

```text
$ tcpdump -nn -e -r lab.pcap arp
00:00:00.010000 00:50:56:aa:00:15 > ff:ff:ff:ff:ff:ff, ethertype ARP (0x0806), length 42: Request who-has 10.10.20.1 tell 10.10.20.15, length 28
00:00:00.020000 00:50:56:aa:00:01 > 00:50:56:aa:00:15, ethertype ARP (0x0806), length 42: Reply 10.10.20.1 is-at 00:50:56:aa:00:01, length 28
```

طلب Broadcast ثم رد Unicast من الـ Gateway الحقيقي: سلوك طبيعي. أما تسميم ARP فيظهر هكذا (تمثيلي):

```text
10:15:01.002 de:ad:be:ef:00:66 > 00:50:56:aa:00:15, ARP, Reply 10.10.20.1 is-at de:ad:be:ef:00:66
10:15:03.004 de:ad:be:ef:00:66 > 00:50:56:aa:00:15, ARP, Reply 10.10.20.1 is-at de:ad:be:ef:00:66
10:15:05.001 de:ad:be:ef:00:66 > 00:50:56:aa:00:01, ARP, Reply 10.10.20.15 is-at de:ad:be:ef:00:66
```

Replies بلا Requests، كل ثانيتين، تربط عنوان الـ Gateway وعنوان الضحية بـ MAC واحد مختلف عن الـ Router. فلاتر: `arp.duplicate-address-detected`، و`arp.opcode == 2`، و`arp.src.proto_ipv4 == 10.10.20.1 && !(eth.src == 00:50:56:aa:00:01)`.

#### الأخطاء الشائعة

- **اعتبار كل Gratuitous ARP هجوماً:** طبيعي في الإقلاع وتبديل HSRP/VRRP.
- **البحث عن ARP في التقاط على شبكة أخرى:** ARP لا يعبر الـ Routers.
- **تفعيل DAI دون DHCP Snooping** (أو دون ARP ACL للعناوين الثابتة) فتنقطع الأجهزة.
- **نسيان NDP في IPv6.**
- **قراءة Target MAC في الطلب** (أصفار) كخطأ.

#### استكشاف الأعطال

1. **مستخدمون يفقدون الاتصال بشكل متقطع:** قارن `arp -a` على جهاز مع MAC الـ Gateway الحقيقي؛ ابحث عن تكرار العنوان.
2. **DAI يسقط ARP مشروعة:** أجهزة بعناوين ثابتة غير موجودة في جدول DHCP Snooping؛ أضف ARP ACL.
3. **تحديد جهاز المهاجم:** ابحث عن الـ MAC في `show mac address-table` لتصل إلى الـ Port.
4. **تنبيهات Gratuitous ARP عند تبديل HSRP:** طبيعي؛ تحقق من الـ MAC الافتراضي (`0000.0c07.acXX` في HSRPv1).

#### نقاط مهمة للامتحان

- ARP: Opcode 1 Request (Broadcast)، 2 Reply (Unicast)؛ EtherType 0x0806.
- بلا مصادقة، فيسهل التسميم وهجوم الوسيط.
- علامات التسميم: Replies بلا Requests، MAC واحد لعدة عناوين، تكرار عنوان الـ Gateway بـ MAC مختلف.
- الحماية: Dynamic ARP Inspection مع DHCP Snooping.
- Gratuitous ARP: Sender IP = Target IP؛ طبيعي أحياناً ومستغل أحياناً.

#### أسئلة مراجعة

1. ما قيمة Opcode لـ ARP Reply؟
   <details><summary>الإجابة</summary>2.</details>
2. ما الدليل الأوضح على تسميم ARP في PCAP؟
   <details><summary>الإجابة</summary>Replies متكررة بلا Requests تربط عنوان الـ Gateway (أو الضحية) بـ MAC مختلف عن الحقيقي، وتنبيه Wireshark بالاستخدام المزدوج للعنوان.</details>
3. ما ميزة Cisco التي تمنع تسميم ARP؟
   <details><summary>الإجابة</summary>Dynamic ARP Inspection (DAI) المعتمدة على جدول DHCP Snooping.</details>
4. لماذا لا ترى رسائل ARP لشبكة أخرى في التقاطك؟
   <details><summary>الإجابة</summary>لأن ARP يعمل داخل نطاق Broadcast واحد ولا تمرره الـ Routers.</details>
5. ما البروتوكول البديل لـ ARP في IPv6؟
   <details><summary>الإجابة</summary>NDP (Neighbor Discovery) عبر ICMPv6 بالنوعين 135 و136.</details>

#### اللابات وبنك الأسئلة

- [وحدة CCNA Cybersecurity 04: تحليل التسلل عبر الشبكة](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/README.md).
- قسم مرتبط: [4.8.a Ethernet Frame](#topic-4.8.a).
- [Lab: Protocol headers on the wire and file extraction from TCP streams with Wireshark/tshark](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-01-protocol-headers-and-file-extraction/README.md) — المستوى الأساسي.
- [Lab: Intrusion PCAP investigation: sweep, scan, web-shell upload, tool download and three exfiltration channels](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-04-intrusion-pcap-investigation/README.md) — المستوى المتوسط.
- [Lab: Header anomalies and evasion: ARP/RA spoofing, stealth scans, fragment overlap, tunnels, spoofed mail, SNI/DNS and h2c](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-07-header-anomalies-and-evasion/README.md) — المستوى المتقدم.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/ccnacbr-200-201-v1.2/4.8.j.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).

<a id="topic-4.9.a"></a>
### 4.9.a — عناصر الأدلة في التنبيه: عنوان IP (المصدر والوجهة)

#### الشرح

هذا الموضوع والخمسة التالية تحت الهدف 4.9 «فسّر عناصر الأدلة (Artifacts) الشائعة في حدث لتحديد تنبيه». الفرق عن 4.7 أن هناك كنا نستخرج العناصر من PCAP خام؛ وهنا لدينا **تنبيه جاهز** (من SIEM أو IDS أو EDR) يحوي حقولاً، وعلينا أن **نفسرها** لنقرر: ما الذي حدث؟ هل هو مهم؟ ماذا نفعل؟

**عنوانا IP في التنبيه** أول ما تقرأ، والسؤال الأول: **ما الاتجاه؟**

| المصدر → الوجهة | الاتجاه | أمثلة ما يعنيه |
|---|---|---|
| خارجي → داخلي | وارد (Inbound) | استطلاع، استغلال Server عام، تخمين كلمات مرور |
| داخلي → خارجي | صادر (Outbound) | C2، تنزيل Payload، تسريب — جهاز داخلي **قد يكون مخترقاً بالفعل** |
| داخلي → داخلي | جانبي (East-West) | حركة جانبية، انتشار دودة، استطلاع داخلي |
| خارجي → خارجي | عابر | غالباً خطأ في التعريف (`HOME_NET`) أو حركة عابرة لـ Tunnel |

**قاعدة ذهبية:** التنبيه **الصادر** من جهاز داخلي غالباً أخطر من الوارد، لأن الوارد قد يكون محاولة فاشلة، بينما الصادر يعني أن شيئاً **داخل** الشبكة يتصرف بشكل ضار.

**إثراء العنوان (Enrichment):** التنبيه لا يكفي وحده؛ المحلل (أو الـ SOAR آلياً) يضيف:

- **للعنوان الداخلي:** اسم الجهاز، والمستخدم، والدور، والأهمية من الـ CMDB، وسجل DHCP في وقت التنبيه (3.3.a).
- **للعنوان الخارجي:** السمعة (Talos وخدمات الاستخبارات)، والـ ASN والمالك، والموقع الجغرافي التقريبي، واسم النطاق المرتبط (DNS/SNI)، وهل ظهر في حوادث سابقة.
- **التكرار:** كم جهازاً آخر تواصل مع العنوان نفسه؟ (IOC sweep).

**الحذر:** العنوان قد يكون **مُترجماً** (NAT)، أو **Proxy** (كل الحركة تظهر منه)، أو **مزوراً** (UDP)، أو تابعاً **لخدمة سحابية مشتركة**. والموقع الجغرافي للعنوان تقريبي ولا يحدد مكان المهاجم الفعلي.

```mermaid
flowchart TD
    AL["تنبيه: src / dst"] --> DIR{"الاتجاه"}
    DIR -->|"وارد"| IN["هل الهدف ضعيف؟ هل نجح؟"]
    DIR -->|"صادر"| OUT["الجهاز الداخلي مشتبه بإصابته → أولوية عالية"]
    DIR -->|"جانبي"| LAT["حركة جانبية؟ أي حساب؟"]
    IN & OUT & LAT --> EN["إثراء: CMDB، DHCP، سمعة، ASN، DNS"]
```

#### مثال عملي

تنبيهان من التشغيل الفعلي لـ Suricata على PCAP الاصطناعي (نُفذ فعلاً على PCAP اصطناعي):

```text
[1:9000002:1] LAB Possible SYN scan ... {TCP} 203.0.113.66:61000 -> 10.10.30.5:443
[1:9000001:1] LAB Shell script download over HTTP ... {TCP} 198.51.100.80:80 -> 10.10.20.15:49832
```

التفسير:

- **التنبيه الأول:** خارجي (`203.0.113.66`) ← داخلي (`10.10.30.5`): **وارد**، استطلاع. الإثراء: من الـ CMDB، `10.10.30.5` Server في الـ DMZ. الأولوية متوسطة: التحقق من أن الـ Ports المفتوحة (22 و443) مقصودة، وحظر المصدر إن تكرر.
- **التنبيه الثاني:** يبدو المصدر خارجياً (`198.51.100.80:80`) لأن التنبيه على **رد** الـ Server (القاعدة `to_client`)؛ لكن **المبادر** هو الجهاز الداخلي `10.10.20.15` الذي طلب الملف. هذا في الحقيقة اتصال **صادر** بدأه جهاز داخلي ونزّل Script: أولوية أعلى.

الدرس: لا تقرأ عمود المصدر في التنبيه آلياً؛ افهم **من بدأ الاتصال** (من الـ Port: 80 خدمة، و49832 مؤقت).

#### الأخطاء الشائعة

- **عكس الاتجاه** عندما يطلق التنبيه على Packet الرد.
- **حظر عنوان داخلي** يمثل NAT أو Proxy فيقطع مئات المستخدمين.
- **الحكم بالموقع الجغرافي** على هوية المهاجم.
- **إهمال التنبيهات الجانبية** (داخلي ← داخلي) لأنها «داخل الشبكة الموثوقة».
- **عدم التحقق من DHCP في وقت التنبيه.**

#### استكشاف الأعطال

1. **كل التنبيهات مصدرها عنوان واحد داخلي:** الحساس يرى بعد NAT/Proxy؛ انقل نقطة المراقبة أو اربط بسجلات الترجمة.
2. **تنبيهات «خارجي ← خارجي»:** `HOME_NET` معرف بشكل خاطئ في المستشعر؛ صححه.
3. **عنوان خارجي بسمعة سيئة لكن الخدمة مشروعة:** عنوان مشترك (CDN)؛ قيّم بالنطاق.
4. **عنوان IPv6 لا يُعرف جهازه:** اربطه عبر جداول NDP وسجلات DHCPv6.

#### نقاط مهمة للامتحان

- حدد الاتجاه أولاً: وارد، صادر، جانبي.
- التنبيه الصادر من جهاز داخلي يعني إصابة محتملة؛ أولوية أعلى عادة.
- المبادر يُعرف من الـ Port المؤقت مقابل Port الخدمة، أو من أول SYN.
- أثرِ العناوين: CMDB وDHCP للداخلي، وسمعة وASN وDNS للخارجي.
- NAT وProxy والتزوير والخدمات المشتركة تُعقد تفسير العنوان.

#### أسئلة مراجعة

1. تنبيه C2 مصدره `10.10.21.33` ووجهته `198.51.100.23:443`. ما الاتجاه وماذا يعني؟
   <details><summary>الإجابة</summary>صادر؛ الجهاز الداخلي 10.10.21.33 يُرجح أنه مصاب ويتصل بـ C2.</details>
2. تنبيه مصدره `198.51.100.80:80` ووجهته `10.10.20.15:49832`. من بدأ الاتصال؟
   <details><summary>الإجابة</summary>الجهاز الداخلي 10.10.20.15 (Port مؤقت)، والتنبيه أُطلق على رد الـ Server.</details>
3. ما الإثراء المطلوب لعنوان داخلي في تنبيه؟
   <details><summary>الإجابة</summary>اسم الجهاز والمستخدم والدور والأهمية من CMDB، وسجل DHCP في وقت الحدث.</details>
4. لماذا لا يُعتمد على الموقع الجغرافي للعنوان في الإسناد؟
   <details><summary>الإجابة</summary>لأنه تقريبي وقد يكون لجهاز وسيط أو VPN أو خدمة سحابية، لا لمكان المهاجم الحقيقي.</details>
5. ما نوع الحركة في تنبيه من `10.10.20.15` إلى `10.10.30.40:445`؟
   <details><summary>الإجابة</summary>جانبية (East-West) داخلية؛ قد تكون حركة جانبية أو انتشاراً.</details>

#### اللابات وبنك الأسئلة

- [وحدة CCNA Cybersecurity 04: تحليل التسلل عبر الشبكة](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/README.md).
- قسم مرتبط: [4.7.a عنوان المصدر](#topic-4.7.a).
- [Lab: Event sources and alert verdicts: map IDS, firewall, app-control, proxy, AV and NetFlow events and classify them](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-02-event-sources-and-alert-verdicts/README.md) — المستوى الأساسي.
- [Lab: Multi-source alert triage: correlate IDS, proxy, firewall, AV, NetFlow and Sysmon in one UTC timeline](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-05-multi-source-alert-triage/README.md) — المستوى المتوسط.
- [Lab: Multi-stage intrusion reconstruction: phishing to exfiltration with file carving, XOR decoding, YARA and one UTC timeline](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-08-multi-stage-intrusion-reconstruction/README.md) — المستوى المتقدم.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/ccnacbr-200-201-v1.2/4.9.a.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).

<a id="topic-4.9.b"></a>
### 4.9.b — عناصر الأدلة في التنبيه: هوية Port العميل والـ Server (Client and server port identity)

#### الشرح

في كل اتصال طرفان: **الـ Client** الذي يطلب الخدمة، و**الـ Server** الذي يقدمها. وفي التنبيه، الـ Ports تكشف أي طرف هو أي، وأي خدمة متضمنة. وهذا يحسم أسئلة مثل: **هل الجهاز الداخلي يقدم خدمة لمن في الخارج (وهذا غريب لحاسوب مستخدم)، أم يطلب خدمة منهم (طبيعي)؟**

**القواعد:**

- **Port الـ Server** عادة Port معروف أو مسجل وثابت (80، 443، 22، 3389، 1433...).
- **Port الـ Client** مؤقت عشوائي مرتفع (49152–65535 في Windows، 32768–60999 في Linux).
- في **الطلب**: Port الـ Client مصدر، وPort الـ Server وجهة. في **الرد**: العكس.

**حالات تستدعي الانتباه:**

| الملاحظة | التفسير المحتمل |
|---|---|
| حاسوب مستخدم يظهر كـ **Server** على Port مرتفع (مثل 4444) لعنوان خارجي | **Bind shell** أو باب خلفي يستمع |
| حاسوب مستخدم كـ **Client** إلى Port 4444/8443 خارجي | **Reverse shell** أو C2 |
| Server ويب يبدأ اتصالاً **كـ Client** إلى الإنترنت | الـ Server مخترق وينزل أدوات (Web servers لا تبدأ اتصالات عادة) |
| Client بـ Port مصدر منخفض ثابت (مثلاً 53) | تحايل على ACLs عديمة الحالة |
| خدمة معروفة على Port غير قياسي (SSH على 443) | تهرب |
| Port Server غير معروف إطلاقاً | بروتوكول مخصص، يحتاج فحص الـ Payload |

**Bind shell مقابل Reverse shell:** في **Bind shell** يفتح الجهاز المخترق Port ويستمع، والمهاجم يتصل به (الضحية = Server). يمنعه عادة الـ Firewall الذي يمنع الوارد. في **Reverse shell** يتصل الجهاز المخترق بالمهاجم (الضحية = Client)، فيتجاوز الـ Firewalls التي تسمح بالصادر؛ لذلك هو الأكثر شيوعاً. وفهم هوية الـ Client والـ Server في التنبيه هو ما يميز بينهما.

**التحقق على الـ Host:** `netstat -ano` أو `ss -tanp` يعرض الحالة: `LISTEN` يعني أن الجهاز Server على ذلك الـ Port، و`ESTABLISHED` مع Port محلي مرتفع وPort بعيد معروف يعني أنه Client.

```mermaid
flowchart LR
    subgraph Bind["Bind shell"]
        AT1["المهاجم (عميل)"] -->|"dport 4444"| V1["الضحية تستمع (Server)"]
    end
    subgraph Reverse["Reverse shell"]
        V2["الضحية (عميل) sport مؤقت"] -->|"dport 4444"| AT2["المهاجم يستمع (Server)"]
    end
```

#### مثال عملي

ثلاثة تنبيهات (تمثيلية) وتفسير هوية الأطراف:

```text
A) 10.10.20.15:51213 -> 203.0.113.50:4444  TCP  "Possible reverse shell (cmd.exe banner)"
B) 203.0.113.50:40122 -> 10.10.20.15:4444  TCP  "Inbound connection to non-standard listening port"
C) 10.10.30.21:44310 -> 198.51.100.23:80   TCP  "Web server initiated outbound HTTP download"
```

- (A) الجهاز الداخلي **Client** (Port مؤقت 51213) إلى Port 4444 لدى المهاجم: **Reverse shell**.
- (B) الجهاز الداخلي **Server** على 4444 والمهاجم Client: **Bind shell**؛ تحقق على الـ Host:

```text
C:\> netstat -ano | findstr :4444
  TCP    0.0.0.0:4444      0.0.0.0:0          LISTENING       6120
  TCP    10.10.20.15:4444  203.0.113.50:40122 ESTABLISHED     6120
```

PID 6120 يستمع على كل العناوين: باب خلفي؛ الخطوة التالية `tasklist /fi "PID eq 6120"`.

- (C) Server الويب `10.10.30.21` يتصرف **كـ Client** ويطلب من الإنترنت: سلوك غير معتاد لـ Server، غالباً بعد Web shell (تنزيل أدوات).

ومن PCAP الاصطناعي (حقيقي)، Port الـ Client 49832 مؤقت والـ Server على 80: علاقة طبيعية الشكل؛ ما يجعلها مريبة هو محتوى الـ Payload لا الأدوار.

#### الأخطاء الشائعة

- **عكس الأدوار** عند قراءة Packet رد.
- **الخلط بين Bind shell وReverse shell.**
- **اعتبار كل اتصال صادر من Server طبيعياً:** الـ Servers العامة نادراً ما تبدأ اتصالات (عدا التحديثات من مصادر معروفة).
- **الوثوق بأن 443 = HTTPS**.
- **إهمال حالة LISTEN غير المتوقعة** على حواسيب المستخدمين.

#### استكشاف الأعطال

1. **لا تعرف أي طرف بدأ:** ابحث عن أول SYN في PCAP، أو عن رسالة Built في الـ Firewall (inbound/outbound).
2. **Port مستمع مجهول على Host:** `ss -tulpn`/`netstat -ano` ثم العملية والمسار والتوقيع.
3. **Server يتصل بالخارج:** راجع Policy الخروج للـ Servers (Egress filtering) واسمح فقط بالوجهات المطلوبة.
4. **الـ Ports تتغير بسبب PAT:** اربط بسجلات الترجمة.

#### نقاط مهمة للامتحان

- Port الـ Server معروف وثابت؛ Port الـ Client مؤقت مرتفع.
- Bind shell: الضحية Server تستمع؛ Reverse shell: الضحية Client تتصل بالمهاجم.
- Server يبدأ اتصالاً صادراً = مؤشر اختراق محتمل.
- `LISTEN` في netstat = الجهاز يقدم خدمة على الـ Port.
- هوية الأطراف تحدد الاتجاه والخطورة.

#### أسئلة مراجعة

1. تنبيه: `10.10.20.15:52001 -> 203.0.113.50:4444` مع نص `Microsoft Windows [Version`. ما الحدث؟
   <details><summary>الإجابة</summary>Reverse shell: الجهاز الداخلي (Client) يرسل Shell لأداة المهاجم المستمعة على 4444.</details>
2. لماذا يُفضل المهاجمون Reverse shell على Bind shell؟
   <details><summary>الإجابة</summary>لأن الـ Firewalls تمنع الاتصالات الواردة غالباً وتسمح بالصادرة، فالاتصال من الداخل إلى الخارج يمر.</details>
3. في `netstat` حالة `LISTENING` على `0.0.0.0:5555` في حاسوب مستخدم. ماذا تفعل؟
   <details><summary>الإجابة</summary>تحدد العملية بالـ PID ومسارها وتوقيعها؛ Port مستمع غير متوقع قد يكون باباً خلفياً.</details>
4. كيف تعرف Port الـ Client في محادثة TCP؟
   <details><summary>الإجابة</summary>هو الـ Port المؤقت المرتفع لدى الطرف الذي أرسل أول SYN.</details>
5. لماذا يُعد اتصال صادر من Server ويب عام إلى IP خارجي على Port 80 مريباً؟
   <details><summary>الإجابة</summary>لأن الـ Servers تستقبل الطلبات ولا تبدأ اتصالات عادة؛ قد يكون تنزيل أدوات بعد اختراقه.</details>

#### اللابات وبنك الأسئلة

- [وحدة CCNA Cybersecurity 04: تحليل التسلل عبر الشبكة](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/README.md).
- [Lab: Event sources and alert verdicts: map IDS, firewall, app-control, proxy, AV and NetFlow events and classify them](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-02-event-sources-and-alert-verdicts/README.md) — المستوى الأساسي.
- [Lab: Multi-source alert triage: correlate IDS, proxy, firewall, AV, NetFlow and Sysmon in one UTC timeline](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-05-multi-source-alert-triage/README.md) — المستوى المتوسط.
- [Lab: Multi-stage intrusion reconstruction: phishing to exfiltration with file carving, XOR decoding, YARA and one UTC timeline](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-08-multi-stage-intrusion-reconstruction/README.md) — المستوى المتقدم.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/ccnacbr-200-201-v1.2/4.9.b.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).

<a id="topic-4.9.c"></a>
### 4.9.c — عناصر الأدلة في التنبيه: العملية (الملف أو الـ Registry) (Process — file or registry)

#### الشرح

تنبيهات الـ Host (EDR وSysmon وسجلات Windows) تحمل عناصر **العملية**: أي برنامج فعل ماذا، ومن أي ملف، وبأي أب، وما الذي عدّله في الملفات والـ Registry. وهذه العناصر تجيب عن سؤال لا يجيب عنه تنبيه الشبكة: **ما الذي على الجهاز تسبب في هذا؟**

**حقول العملية في التنبيه:**

| الحقل | ما تبحث عنه |
|---|---|
| Image / Process path | مسار غير معتاد (`%TEMP%`، `AppData`، `C:\Users\Public`، `/tmp`، `/dev/shm`) |
| Process name | تنكر باسم نظام (`svch0st.exe`، `lsas.exe`) |
| PID / PPID | ربط بالأب |
| Parent image | علاقة شاذة (Word ← PowerShell، w3wp ← cmd) |
| Command line | `-enc`، `IEX`، `DownloadString`، `-w hidden`، `certutil -urlcache` |
| User / Integrity | SYSTEM أو مسؤول دون سبب |
| Hash / Signer | غير موقع، أو موقع بشهادة مسروقة |
| Current directory | مكان التنفيذ |

**لماذا نربط العملية بالملف والـ Registry معاً؟** لأن كل عنصر منفرد قد يكون بريئاً: برامج التحديث الشرعية تكتب في `AppData`، وبرامج كثيرة تضيف قيماً في مفتاح Run عند تثبيتها. لكن **السلسلة** هي التي تتحدث: عملية غير موقعة، أبوها PowerShell، أبوه برنامج Office، كتبت ملفاً ثم أنشأت قيمة بقاء تشير إليه ثم اتصلت بعنوان خارجي. والتنبيه الجيد في الـ EDR يعرض هذه السلسلة كشجرة (Process tree)، والمحلل الجيد يقرأ الشجرة من الـ Root إلى الأوراق قبل أن يحكم على عقدة واحدة. وعند التحقيق اليدوي في Windows تساعد أدوات مثل Autoruns من Sysinternals في عرض كل آليات التشغيل التلقائي مع حالة التوقيع، وتساعد Process Explorer في عرض الأب والمسار والتوقيع لكل عملية حية.

**عناصر الملفات:** إنشاء ملف تنفيذي في مكان غريب، أو إعادة تسمية امتداد مزدوج (`invoice.pdf.exe`)، أو كتابة جماعية لملفات بامتداد جديد (فدية)، أو ملفات في مجلدات بدء التشغيل (`...\Start Menu\Programs\Startup`)، أو Web shell في مجلد الويب. وفي Sysmon: الحدث **11** (إنشاء ملف)، و**23** (حذف ملف مع أرشفة إن فُعل)، و**15** (إنشاء Alternate Data Stream).

**عناصر الـ Registry:** الأحداث **12** (إنشاء/حذف مفتاح)، و**13** (تعيين قيمة)، و**14** (إعادة تسمية). والمفاتيح المهمة:

| المفتاح | الغرض الضار |
|---|---|
| `HKCU\...\CurrentVersion\Run` و`HKLM\...\Run` و`RunOnce` | بقاء عند الدخول/الإقلاع |
| `HKLM\SYSTEM\CurrentControlSet\Services\<name>` | خدمة ضارة |
| `HKLM\...\Winlogon\Shell` و`Userinit` | اختطاف الدخول |
| `HKLM\...\Image File Execution Options\<exe>\Debugger` | تشغيل برنامج بدل آخر |
| `HKLM\SOFTWARE\Policies\Microsoft\Windows Defender` (`DisableAntiSpyware`) | تعطيل الحماية |
| `HKCU\Software\Classes\ms-settings\shell\open\command` | تجاوز UAC (تقنية معروفة) |

```mermaid
flowchart TD
    P["Parent: WINWORD.EXE"] --> C["Child: powershell.exe -enc ..."]
    C --> F["File: %TEMP%\\rt.exe (Sysmon 11)"]
    C --> R["Registry: HKCU\\...\\Run\\Updater (Sysmon 13)"]
    F --> N["Network: 198.51.100.23:8443 (Sysmon 3)"]
```

#### مثال عملي

تنبيه EDR بعناصر العملية والملف والـ Registry (تمثيلي، بصيغة Sysmon مختصرة):

```text
Event 1 ProcessCreate
  Image: C:\Users\fatima\AppData\Local\Temp\rt.exe
  CommandLine: "C:\Users\fatima\AppData\Local\Temp\rt.exe" -k 7f3a
  ParentImage: C:\Windows\System32\WindowsPowerShell\v1.0\powershell.exe
  User: CORP\fatima   IntegrityLevel: Medium
  Hashes: SHA256=9b2d4f6a...e0b2d   Signed: false
Event 11 FileCreate
  Image: ...\rt.exe  TargetFilename: C:\Users\fatima\AppData\Roaming\upd\rt.exe
Event 13 RegistryEvent (Value Set)
  Image: ...\rt.exe
  TargetObject: HKU\S-1-5-21-...-1107\Software\Microsoft\Windows\CurrentVersion\Run\Updater
  Details: C:\Users\fatima\AppData\Roaming\upd\rt.exe
```

التفسير: ملف **غير موقع** في `Temp` أبوه PowerShell، **نسخ نفسه** إلى `AppData\Roaming\upd`، ثم أنشأ قيمة **Run** باسم بريء (`Updater`) تشير إلى النسخة: **بقاء على مستوى المستخدم** (HKU/HKCU، فلا يحتاج صلاحيات مسؤول). الإجراءات: عزل الجهاز، وحذف القيمة والملفين، والبحث بالـ Hash والمسار واسم القيمة في كل الأجهزة.

وعلى Windows للتحقق اليدوي:

```powershell
Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run'
Get-CimInstance Win32_Process -Filter "Name='rt.exe'" | Select ProcessId,ParentProcessId,CommandLine
```

#### الأخطاء الشائعة

- **حذف الملف وترك مفتاح البقاء** فيُعاد التشغيل (أو العكس).
- **البحث في HKLM فقط** ونسيان HKCU/HKU.
- **الاعتماد على اسم العملية** دون المسار والتوقيع.
- **تجاهل الـ CLI**، وهو غالباً أوضح دليل.
- **قتل العملية قبل جمع الأدلة** (الذاكرة، والملف، والاتصالات).

#### استكشاف الأعطال

1. **لا ترى أحداث الـ Registry:** إعدادات Sysmon لا تشمل تلك المفاتيح؛ حدّث ملف الإعداد.
2. **العملية انتهت قبل التحقيق:** اعتمد على أحداث 1/11/13 المسجلة، وعلى Prefetch وAmcache والسجلات.
3. **البقاء يعود بعد الحذف:** ابحث عن آليات أخرى (مهام مجدولة 4698، خدمات 7045، WMI، مجلد Startup).
4. **ملف موقع لكن سلوكه ضار:** تحقق من صلاحية الشهادة وهل هو برنامج شرعي يُستغل (LOLBin أو DLL sideloading).

#### نقاط مهمة للامتحان

- عناصر العملية: المسار، والاسم، والأب، والـ CLI، والمستخدم، والـ Hash، والتوقيع.
- Sysmon: 1 عملية، 3 شبكة، 11 ملف، 12/13/14 Registry، 22 DNS.
- مفاتيح Run/RunOnce والخدمات وWinlogon وIFEO آليات بقاء.
- العلاقات الشاذة بين الأب والابن مؤشر قوي.
- اربط العملية بالملف والـ Registry والشبكة لبناء القصة.

#### أسئلة مراجعة

1. قيمة جديدة في `HKCU\Software\Microsoft\Windows\CurrentVersion\Run`. ما الغرض المرجح؟
   <details><summary>الإجابة</summary>بقاء: تشغيل البرنامج تلقائياً عند تسجيل دخول المستخدم.</details>
2. أي حدث Sysmon يسجل تعيين قيمة في الـ Registry؟
   <details><summary>الإجابة</summary>الحدث 13.</details>
3. عملية `svchost.exe` في `C:\Users\Public\`. ما تقييمك؟
   <details><summary>الإجابة</summary>تنكر: `svchost.exe` الحقيقي في System32 وأبوه services.exe.</details>
4. لماذا يكفي للمهاجم البقاء في HKCU دون صلاحيات مسؤول؟
   <details><summary>الإجابة</summary>لأن المستخدم يملك صلاحية الكتابة في خلية HKCU الخاصة به، والمفتاح يشغل البرنامج عند دخوله.</details>
5. ما أهمية الـ CLI في تنبيه العملية؟
   <details><summary>الإجابة</summary>يكشف ما طُلب من البرنامج فعله (تنزيل، ترميز، إخفاء نافذة، معاملات C2)، وهو غالباً أوضح دليل على النية.</details>

#### اللابات وبنك الأسئلة

- [وحدة CCNA Cybersecurity 04: تحليل التسلل عبر الشبكة](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/README.md).
- قسم مرتبط: [3.2 مكونات نظام التشغيل](03-host-based-analysis.md#topic-3.2).
- [Lab: Event sources and alert verdicts: map IDS, firewall, app-control, proxy, AV and NetFlow events and classify them](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-02-event-sources-and-alert-verdicts/README.md) — المستوى الأساسي.
- [Lab: Multi-source alert triage: correlate IDS, proxy, firewall, AV, NetFlow and Sysmon in one UTC timeline](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-05-multi-source-alert-triage/README.md) — المستوى المتوسط.
- [Lab: Multi-stage intrusion reconstruction: phishing to exfiltration with file carving, XOR decoding, YARA and one UTC timeline](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-08-multi-stage-intrusion-reconstruction/README.md) — المستوى المتقدم.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/ccnacbr-200-201-v1.2/4.9.c.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).

<a id="topic-4.9.d"></a>
### 4.9.d — عناصر الأدلة في التنبيه: النظام (استدعاءات API) (System — API calls)

#### الشرح

**الـ API (API — Application Programming Interface)** في نظام التشغيل هي الدوال التي تستدعيها البرامج لتطلب من النظام شيئاً: فتح ملف، أو إنشاء عملية، أو تخصيص ذاكرة، أو الاتصال بالشبكة. في Windows: **Win32 API** (مكتبات مثل `kernel32.dll` و`advapi32.dll` و`user32.dll` و`ws2_32.dll`) و**Native API** في `ntdll.dll` (دوال `Nt*`/`Zw*`) التي تنفذ **استدعاءات النظام (System calls / syscalls)** إلى النواة. وفي Linux: syscalls مثل `execve` و`open` و`connect` و`ptrace` و`mmap`.

لماذا تظهر في التنبيهات؟ لأن **تسلسل استدعاءات API** يكشف السلوك بغض النظر عن اسم البرنامج. تقارير الـ Sandbox (3.7.c) وبعض منصات EDR وأدوات مثل `auditd` وeBPF تسجل هذه الاستدعاءات.

**استدعاءات API ودلالاتها:**

| الاستدعاءات | السلوك |
|---|---|
| `OpenProcess` → `VirtualAllocEx` → `WriteProcessMemory` → `CreateRemoteThread` | **حقن عملية (Process injection)** كلاسيكي |
| `CreateProcess` (معلّق) → `NtUnmapViewOfSection` → `WriteProcessMemory` → `SetThreadContext` → `ResumeThread` | **Process hollowing** |
| `OpenProcess(lsass)` + `MiniDumpWriteDump` | تفريغ ذاكرة lsass لسرقة بيانات الاعتماد |
| `SetWindowsHookEx` (WH_KEYBOARD_LL) أو `GetAsyncKeyState` | تسجيل لوحة المفاتيح (Keylogger) |
| `CryptEncrypt`/`BCryptEncrypt` على ملفات كثيرة + `FindFirstFile`/`FindNextFile` | تشفير فدية |
| `RegSetValueEx` على مفاتيح Run | بقاء |
| `CreateService`/`StartService` | خدمة ضارة |
| `IsDebuggerPresent`، `GetTickCount`، `Sleep` طويل | التهرب من التحليل |
| `URLDownloadToFile`، `InternetOpenUrl`، `WinHttpSendRequest` | تنزيل/اتصال |
| `LoadLibrary` + `GetProcAddress` لدوال كثيرة | تحميل ديناميكي لإخفاء الاستيرادات |
| Linux: `ptrace(PTRACE_ATTACH)`، `execve("/bin/sh")` من خدمة ويب، `memfd_create` | حقن، Shell، تنفيذ من الذاكرة |

**كيف يصل المحلل إلى هذه المعلومات عملياً؟** لا يرى محلل الطبقة الأولى عادة كل استدعاء API؛ فهذا كم هائل من البيانات. ما يصله هو **أحداث مشتقة**: منصة EDR تراقب الاستدعاءات الحساسة (عبر Hooks في وضع المستخدم، أو Callbacks في النواة، أو ETW في Windows) وتولد تنبيهاً باسم السلوك («Process injection detected»)، مع ذكر الاستدعاءات التي أطلقته. وتقرير الـ Sandbox يعطي القائمة التفصيلية. وفي Linux توفر أدوات `auditd` وeBPF رؤية مشابهة لاستدعاءات النظام. فمهارة الامتحان هي أن تقرأ اسم الاستدعاء أو تسلسله في التقرير وتربطه بالسلوك والتقنية.

**الـ API الواحد ليس دليلاً:** برامج كثيرة شرعية تستخدم `WriteProcessMemory` (مصححات الأخطاء ومنتجات الحماية). المؤشر هو **التسلسل** و**السياق** (عملية Office تحقن في `explorer.exe`؟).

**مرتبط بـ ATT&CK:** T1055 (Process Injection) وفروعها، وT1003.001 (LSASS Memory)، وT1056.001 (Keylogging)، وT1486 (Data Encrypted for Impact).

```mermaid
sequenceDiagram
    participant M as rt.exe
    participant K as Windows API
    participant E as explorer.exe
    M->>K: OpenProcess(explorer, PROCESS_ALL_ACCESS)
    M->>K: VirtualAllocEx(RWX)
    M->>K: WriteProcessMemory(shellcode)
    M->>K: CreateRemoteThread
    K->>E: الكود الضار يعمل داخل explorer.exe
```

#### مثال عملي

مقتطف من قسم API في تقرير Sandbox (تمثيلي):

```text
PID 3560 rt.exe
  kernel32.OpenProcess(dwDesiredAccess=0x1F0FFF, dwProcessId=2280 [explorer.exe]) = 0x1A4
  kernel32.VirtualAllocEx(hProcess=0x1A4, dwSize=0x3000, flProtect=PAGE_EXECUTE_READWRITE) = 0x04A10000
  kernel32.WriteProcessMemory(hProcess=0x1A4, lpBaseAddress=0x04A10000, nSize=0x2E40) = TRUE
  kernel32.CreateRemoteThread(hProcess=0x1A4, lpStartAddress=0x04A10000) = 0x1B8
  wininet.InternetOpenUrlA("https://cdn-update.example.net:8443/api/v2/gate.php") [from PID 2280]
```

التفسير: `rt.exe` فتح `explorer.exe` بكل الصلاحيات (`0x1F0FFF` = PROCESS_ALL_ACCESS)، وخصص ذاكرة **قابلة للتنفيذ والكتابة** (RWX، علامة حمراء)، وكتب فيها كوداً، وشغله بخيط بعيد، ثم صدر الاتصال بالـ C2 **من** `explorer.exe`: الحقن نجح، والاتصال الآن يبدو صادراً من عملية نظام شرعية. في Sysmon يظهر هذا كحدث **8** (CreateRemoteThread) وحدث **10** (ProcessAccess) بـ `GrantedAccess`.

وعلى Linux، قاعدة `auditd` تسجل تنفيذ Shell من حساب الويب (مرجع):

```text
-a always,exit -F arch=b64 -S execve -F euid=33 -k web_exec
```

#### الأخطاء الشائعة

- **اعتبار استدعاء API منفرد دليلاً قاطعاً.**
- **إغفال أن الاتصال الشبكي قد يصدر من عملية محقونة** فيُتهم `explorer.exe` نفسه.
- **عدم معرفة أن الذاكرة RWX نادرة** في البرامج الشرعية الحديثة.
- **الخلط بين Win32 API وsyscalls:** الأولى في مكتبات المستخدم، والثانية انتقال إلى النواة.
- **تجاهل استدعاءات التهرب** (Sleep الطويل، كشف المصحح) التي تفسر سلوكاً فارغاً في الـ Sandbox.

#### استكشاف الأعطال

1. **الـ EDR لا يسجل استدعاءات API:** معظم المنتجات تسجل أحداثاً مشتقة (حقن، وصول لـ lsass)، لا كل الاستدعاءات؛ استخدم Sandbox للتفاصيل.
2. **عملية نظام تتصل بالإنترنت:** ابحث عن حدث 8 أو 10 يستهدفها قبل ذلك، وافحص الذاكرة.
3. **إيجابيات كاذبة من أدوات الحماية:** استثنِ بالمسار والتوقيع لا بالاسم.
4. **Linux:** فعّل `auditd` أو أداة eBPF لتسجيل `execve` و`ptrace` و`connect` للحسابات الحساسة.

#### نقاط مهمة للامتحان

- استدعاءات API تكشف السلوك: الحقن، والتفريغ، والتسجيل، والتشفير، والبقاء.
- الحقن الكلاسيكي: OpenProcess، VirtualAllocEx، WriteProcessMemory، CreateRemoteThread.
- الذاكرة RWX والوصول PROCESS_ALL_ACCESS لعملية أخرى علامات قوية.
- التسلسل والسياق أهم من الاستدعاء الواحد.
- Sysmon 8 (CreateRemoteThread) و10 (ProcessAccess) يعكسان هذه الاستدعاءات.

#### أسئلة مراجعة

1. ما تسلسل API الذي يدل على حقن عملية كلاسيكي؟
   <details><summary>الإجابة</summary>OpenProcess ثم VirtualAllocEx ثم WriteProcessMemory ثم CreateRemoteThread.</details>
2. عملية تستدعي `MiniDumpWriteDump` على `lsass.exe`. ما الهدف؟
   <details><summary>الإجابة</summary>تفريغ ذاكرة lsass لاستخراج بيانات الاعتماد.</details>
3. لماذا يظهر اتصال C2 من `explorer.exe` بعد حقنه؟
   <details><summary>الإجابة</summary>لأن الكود الضار يعمل الآن داخل عملية explorer.exe ويستخدم سياقها، للتخفي خلف عملية شرعية.</details>
4. ما الاستدعاء الذي يُستخدم لتسجيل لوحة المفاتيح على مستوى النظام؟
   <details><summary>الإجابة</summary>`SetWindowsHookEx` بنوع WH_KEYBOARD_LL (أو مراقبة GetAsyncKeyState).</details>
5. لماذا قد لا تُظهر عينة أي سلوك في Sandbox رغم أنها ضارة؟
   <details><summary>الإجابة</summary>لأنها تستخدم استدعاءات تهرب مثل Sleep طويل أو IsDebuggerPresent أو فحص البيئة الافتراضية، فتتوقف أو تنتظر.</details>

#### اللابات وبنك الأسئلة

- [وحدة CCNA Cybersecurity 04: تحليل التسلل عبر الشبكة](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/README.md).
- قسم مرتبط: [3.7.c الأنظمة والأحداث والشبكة في تقرير الـ Sandbox](03-host-based-analysis.md#topic-3.7.c).
- [Lab: Event sources and alert verdicts: map IDS, firewall, app-control, proxy, AV and NetFlow events and classify them](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-02-event-sources-and-alert-verdicts/README.md) — المستوى الأساسي.
- [Lab: Multi-source alert triage: correlate IDS, proxy, firewall, AV, NetFlow and Sysmon in one UTC timeline](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-05-multi-source-alert-triage/README.md) — المستوى المتوسط.
- [Lab: Multi-stage intrusion reconstruction: phishing to exfiltration with file carving, XOR decoding, YARA and one UTC timeline](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-08-multi-stage-intrusion-reconstruction/README.md) — المستوى المتقدم.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/ccnacbr-200-201-v1.2/4.9.d.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).

<a id="topic-4.9.e"></a>
### 4.9.e — عناصر الأدلة في التنبيه: القيم المجزأة (Hashes)

#### الشرح

رأينا في 3.7.a الـ Hashes في تقارير الـ Sandbox. هنا نتعامل مع الـ Hash **كعنصر في تنبيه**: حقل `SHA256` في حدث EDR، أو في حدث ملف من الـ Firewall، أو في تنبيه SIEM. وكيف نفسره ونستخدمه لاتخاذ القرار.

**أين يظهر الـ Hash في التنبيهات؟**

- أحداث إنشاء العمليات (Sysmon 1 يسجل `Hashes=SHA256=...,IMPHASH=...` حسب الإعداد).
- أحداث الملفات من الـ AV/EDR (الملف المكتشف أو المحجور).
- أحداث الملفات في الـ NGFW والـ Proxy وGateway البريد (File/Malware events).
- تنبيهات استخبارات التهديدات: «تطابق Hash مع قائمة مؤشرات».
- وأيضاً **بصمات شبكية** محسوبة: **JA3/JA3S** (MD5 لمعاملات TLS Client/Server Hello)، و**JA4**، و**HASSH** لـ SSH؛ وهي Hashes لسلوك الـ Client لا لملف.

**تفسير الـ Hash في التنبيه — أسئلة المحلل:**

1. **ما الحكم عليه؟** ابحث في الاستخبارات (Talos، وخدمات السمعة، والمنصة الداخلية). معروف ضار؟ معروف نظيف؟ مجهول؟
2. **أين يوجد أيضاً؟** كم جهازاً يحمله؟ متى ظهر أول مرة (First seen) في البيئة؟ ملف ظهر في جهاز واحد فقط اليوم (Prevalence منخفضة) أكثر ريبة من ملف على آلاف الأجهزة منذ سنة.
3. **هل يطابق المتوقع؟** Hash لـ `svchost.exe` لا يطابق Hashes Microsoft المعروفة للإصدار = ملف مستبدل.
4. **هل التوقيع الرقمي صالح؟** Hash مجهول لكن الملف موقع من ناشر موثوق: أقل ريبة (مع الحذر من الشهادات المسروقة).

**الخوارزميات:** MD5 (32 حرفاً سداسياً)، SHA-1 (40)، SHA-256 (64). للحظر والمشاركة استخدم **SHA-256**. ولربط العائلات: imphash وSSDEEP وTLSH.

**الحظر بالـ Hash وحدوده:** فعال وسريع ضد ملف بعينه (Simple Custom Detection في Cisco Secure Endpoint مثلاً، أو قوائم الحظر في Defender)، لكنه ضعيف أمام البرامج التي تولد نسخة مختلفة لكل ضحية. لذا يُستكمل بـ **قوائم السماح (Allow-listing)** مثل AppLocker/WDAC حيث يُسمح فقط بالمعروف.

| الحالة في التنبيه | التفسير | الإجراء |
|---|---|---|
| Hash معروف ضار | تطابق IOC | احتواء، بحث في البيئة |
| Hash مجهول، انتشار منخفض، غير موقع، في Temp | مشبوه جداً | Sandbox، عزل احترازي |
| Hash نظيف معروف لملف نظام | غالباً إيجابي كاذب في القاعدة | راجع السلوك لا الملف |
| Hash ملف نظام لا يطابق الإصدار الرسمي | استبدال ملف | تحقيق عاجل |

```mermaid
flowchart TD
    H["SHA-256 في التنبيه"] --> TI{"الاستخبارات"}
    TI -->|"ضار"| C["احتواء + Sweep"]
    TI -->|"مجهول"| PR{"انتشار؟ توقيع؟ مسار؟"}
    PR -->|"نادر، غير موقع، Temp"| SB["Sandbox + عزل احترازي"]
    PR -->|"شائع وموقع"| LOW["أولوية منخفضة، راقب"]
    TI -->|"نظيف"| BEH["قيّم السلوك"]
```

#### مثال عملي

حساب Hash للملف المستخرج من PCAP الاصطناعي (نُفذ فعلاً على PCAP اصطناعي) ومقارنته بحدث من الـ EDR:

```text
$ sha256sum ex/setup.sh
18e3c7a50644f198bba297a5b52a59aa09c27d77684bda46c04e038883876b40  ex/setup.sh
```

```text
EDR alert (representative)
  Host: LNX-BLD-04   File: /tmp/setup.sh   SHA256: 18e3c7a50644f198bba297a5b52a59aa09c27d77684bda46c04e038883876b40
  Prevalence: 1 host   First seen: today 00:00:05   Signed: n/a   Disposition: Unknown
```

الـ Hash في تنبيه الـ EDR يطابق تماماً الملف المستخرج من الحركة: **ربط قاطع** بين حدث الشبكة وحدث الـ Host (دليل معزز). والانتشار على جهاز واحد مع حكم مجهول يستدعي التحليل في Sandbox.

وعلى Windows:

```powershell
Get-FileHash C:\Users\fatima\AppData\Local\Temp\rt.exe -Algorithm SHA256 | Format-List
```

#### الأخطاء الشائعة

- **اعتبار «Unknown» نظيفاً.**
- **مقارنة Hashes بخوارزميات مختلفة** (MD5 مقابل SHA-256).
- **رفع ملف حساس إلى خدمة عامة** بدلاً من البحث بالـ Hash أولاً.
- **الاعتماد على حظر الـ Hash وحده** ضد البرامج متعددة الأشكال.
- **إهمال الانتشار (Prevalence)** كمؤشر قوي.

#### استكشاف الأعطال

1. **الـ Hash غير موجود في السجلات:** فعّل حساب الـ Hashes في Sysmon (`HashAlgorithms`) أو في منتج الحماية.
2. **Hashes مختلفة لنفس «الملف»:** نسخ متعددة (Polymorphic) أو تغير الملف بعد النقل؛ استخدم Fuzzy hash.
3. **أداة الحظر لا تقبل الـ Hash:** تحقق من الخوارزمية المطلوبة (SHA-256 عادة).
4. **ملف نظام بـ Hash غير متوقع:** تحقق من إصدار النظام والتحديثات قبل الاستنتاج.

#### نقاط مهمة للامتحان

- الـ Hash في التنبيه يربط الأحداث عبر المصادر ويُستخدم للبحث والحظر.
- الحكم: ضار، نظيف، مجهول؛ والمجهول ليس نظيفاً.
- الانتشار والتوقيع والمسار تضيف سياقاً للـ Hash المجهول.
- SHA-256 = 64 حرفاً، وهو المعيار.
- JA3/JA4 بصمات Hash لـ TLS Clients.

#### أسئلة مراجعة

1. Hash ملف في تنبيه EDR يطابق Hash ملف استُخرج من PCAP. ما قيمة ذلك؟
   <details><summary>الإجابة</summary>يربط حدث الشبكة بحدث الـ Host ربطاً قاطعاً (الملف نفسه)، فيعزز الدليل.</details>
2. ملف بحكم Unknown، على جهاز واحد، غير موقع، في Temp. ما الإجراء؟
   <details><summary>الإجابة</summary>معاملته كمشبوه: تحليل في Sandbox، وعزل احترازي حسب الخطورة، والبحث عنه في البيئة.</details>
3. ما JA3؟
   <details><summary>الإجابة</summary>بصمة MD5 محسوبة من معاملات TLS Client Hello (الإصدار والـ Ciphers والامتدادات)، تميز البرنامج الـ Client.</details>
4. لماذا لا يكفي حظر الـ Hash ضد البرامج متعددة الأشكال؟
   <details><summary>الإجابة</summary>لأن كل نسخة لها Hash مختلف، فالحظر لا يطابق النسخ الجديدة.</details>
5. Hash لـ `lsass.exe` على جهاز لا يطابق أي Hash رسمي للإصدار نفسه. ماذا يعني؟
   <details><summary>الإجابة</summary>احتمال استبدال ملف نظام بنسخة معدلة/ضارة؛ يستدعي تحقيقاً عاجلاً.</details>

#### اللابات وبنك الأسئلة

- [وحدة CCNA Cybersecurity 04: تحليل التسلل عبر الشبكة](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/README.md).
- قسم مرتبط: [3.7.a الـ Hashes في تقرير الـ Sandbox](03-host-based-analysis.md#topic-3.7.a).
- [Lab: Event sources and alert verdicts: map IDS, firewall, app-control, proxy, AV and NetFlow events and classify them](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-02-event-sources-and-alert-verdicts/README.md) — المستوى الأساسي.
- [Lab: Multi-source alert triage: correlate IDS, proxy, firewall, AV, NetFlow and Sysmon in one UTC timeline](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-05-multi-source-alert-triage/README.md) — المستوى المتوسط.
- [Lab: Multi-stage intrusion reconstruction: phishing to exfiltration with file carving, XOR decoding, YARA and one UTC timeline](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-08-multi-stage-intrusion-reconstruction/README.md) — المستوى المتقدم.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/ccnacbr-200-201-v1.2/4.9.e.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).

<a id="topic-4.9.f"></a>
### 4.9.f — عناصر الأدلة في التنبيه: URI وURL

#### الشرح

**URI (Uniform Resource Identifier)** معرف موحد للمورد، و**URL (Uniform Resource Locator)** نوع من URI يحدد **مكان** المورد وطريقة الوصول إليه (`scheme://host:port/path?query#fragment`). في التحليل العملي: الـ **URL** الكامل (مع النطاق)، والـ **URI** في سياق HTTP غالباً يعني **المسار والاستعلام** في سطر الطلب (`/dl/setup.sh?x=1`)، وهكذا يسميه Wireshark (`http.request.uri`) والـ Firewalls.

**أين يظهر في التنبيهات؟** سجلات الـ Proxy، وسجلات الـ Web server، وتنبيهات الـ IDS (حقل `http.url`)، وGateways البريد (Links في الرسائل)، والـ EDR (سطر أوامر يحوي URL)، والـ DNS (النطاق فقط).

**تفسير الـ URI/URL — العناصر وما تكشفه:**

| العنصر | مؤشرات ضارة |
|---|---|
| Scheme | `http` لتنزيل تنفيذي؛ `data:`/`javascript:` في Links؛ `file://`، `smb://` لسرقة تجزئات NTLM |
| Host | IP خام؛ نطاق حديث؛ Typosquatting (`rnicrosoft`)؛ Punycode `xn--` لانتحال بأحرف دولية؛ أسماء فرعية طويلة؛ استخدام `@` (`https://corp.example.com@198.51.100.9/` الوجهة الحقيقية بعد `@`) |
| Port | غير قياسي |
| Path | امتدادات تنفيذية؛ `wp-admin`/`phpmyadmin` (استطلاع)؛ ملفات PHP في مجلدات الرفع (Web shell)؛ `../` |
| Query | حقن SQL/XSS/أوامر؛ قيم Base64؛ معرفات الضحية |
| Fragment | لا يُرسل للـ Server؛ يُستغل أحياناً في صفحات الـ Phishing |

**الترميز:** يجب **فك ترميز URL** قبل الحكم: `%2e%2e%2f` = `../`، و`%27` = `'`، و`%3C` = `<`، و`+` = مسافة في الاستعلام. والترميز المزدوج (`%252e`) أسلوب تهرب.

**الاستعلام (Query) كمؤشر تسريب أو تحكم:** بعض البرامج الضارة ترسل بيانات الضحية في معاملات GET (مثلاً `?u=fatima&h=FIN-PC-015&os=10.0`) أو تستقبل أوامرها في الرد على URL ثابت. ووجود معاملات تحمل اسم الجهاز أو المستخدم أو قيم Base64 طويلة متغيرة في كل طلب إلى الوجهة نفسها نمط معروف لتسجيل الضحية لدى الـ C2. كما أن **Referer** الفارغ مع URL عميق، أو تسلسل URLs لا يمكن أن يصل إليه مستخدم بالنقر، يوحي بأداة آلية لا بإنسان يتصفح.

**الطول والإنتروبيا:** URLs طويلة جداً أو بأحرف عشوائية (DGA، أو بيانات مسربة مرمزة في الاستعلام) مؤشر.

**في HTTPS:** الـ URI غير مرئي للشبكة دون فك تشفير؛ يبقى النطاق (SNI). سجلات الـ Proxy المفكك أو سجلات الـ Host تعطي الـ URL كاملاً.

```mermaid
flowchart LR
    U["URL في التنبيه"] --> D["فك الترميز"]
    D --> H["Host: IP؟ حديث؟ Punycode؟ @؟"]
    D --> P["Path: امتداد؟ مجلد رفع؟ ../؟"]
    D --> Q["Query: حقن؟ Base64؟ معرف ضحية؟"]
    H & P & Q --> V["حكم + حظر بالـ URL الدقيق"]
```

#### مثال عملي

سجل ويب صغير، وفرز بـ `grep` (نُفذ فعلاً على ملف سجل مختبري):

```text
$ grep -Ei '(\.\./|%2e%2e)|union.+select|%27' web.log
198.51.100.9 - - [14/Mar/2026:10:20:01 +0000] "GET /products.php?id=1%27%20OR%20%271%27=%271 HTTP/1.1" 500 312 "-" "sqlmap/1.8"
203.0.113.77 - - [14/Mar/2026:10:21:13 +0000] "GET /download.php?file=../../../etc/passwd HTTP/1.1" 403 199 "-" "curl/8.5.0"
```

التفسير بعد فك الترميز:

- `/products.php?id=1' OR '1'='1`: **حقن SQL** بأداة sqlmap، والرد 500 (خطأ في الـ Server، قد يعني أن الحقن وصل إلى قاعدة البيانات).
- `/download.php?file=../../../etc/passwd`: **اجتياز مسار**، والرد 403 (منعه شيء، غالباً WAF أو صلاحيات): محاولة فاشلة.

ومن PCAP الاصطناعي (حقيقي) في سجل Suricata: `"hostname":"updates.example.com","url":"/dl/setup.sh"` = الـ URL `http://updates.example.com/dl/setup.sh`؛ Script Shell عبر HTTP غير مشفر من أداة سطر أوامر.

وفي Wireshark: `http.request.uri contains "../"`، و`http.request.full_uri`، و`http.host matches "^[0-9.]+$"` (Host بعنوان IP).

#### الأخطاء الشائعة

- **عدم فك الترميز** فيفوت الهجوم.
- **الخلط في Links `@`:** الوجهة الحقيقية بعد `@`.
- **الحكم بالنجاح دون رمز الحالة.**
- **حظر نطاق مشترك كامل** بدل المسار.
- **فتح الـ URL المشبوه في متصفح المحلل** بدل أدوات معزولة.

#### استكشاف الأعطال

1. **الـ URL في التنبيه مقطوع:** بعض الأجهزة تحد الطول المسجل؛ ارجع إلى PCAP أو سجل الـ Proxy الخام.
2. **Punycode:** حوّل `xn--` إلى الشكل المعروض لترى الانتحال (مثل أحرف تشبه اللاتينية).
3. **Links تصيد تعيد توجيهاً متعدداً:** تتبعها في Sandbox ويب آمن.
4. **URI لا يظهر لأن الحركة HTTPS:** اعتمد على سجلات الـ Proxy المفكك أو سجلات الـ Web server أو الـ Host.

#### نقاط مهمة للامتحان

- URL = Scheme + Host + Port + Path + Query + Fragment؛ والـ URI في HTTP غالباً المسار والاستعلام.
- فك الترميز ضروري: `%2e%2e%2f` = `../`، `%27` = `'`.
- مؤشرات: IP خام، Punycode، `@`، امتداد تنفيذي، `../`، حقن في الاستعلام.
- رمز الحالة يقيّم نجاح المحاولة.
- في HTTPS لا يُرى الـ URI إلا بفك التشفير أو من السجلات الطرفية.

#### أسئلة مراجعة

1. ما الوجهة الحقيقية في `https://corp.example.com@198.51.100.9/login`؟
   <details><summary>الإجابة</summary>198.51.100.9؛ ما قبل `@` يُعامل كمعلومات مستخدم.</details>
2. فك ترميز `%2e%2e%2f%2e%2e%2fetc%2fpasswd`.
   <details><summary>الإجابة</summary>`../../etc/passwd` (اجتياز مسار).</details>
3. ما دلالة نطاق يبدأ بـ `xn--`؟
   <details><summary>الإجابة</summary>نطاق دولي مرمز Punycode، وقد يُستخدم لانتحال نطاق معروف بأحرف متشابهة.</details>
4. طلب `POST /uploads/avatar.php?cmd=whoami` برد 200. ما الشك؟
   <details><summary>الإجابة</summary>Web shell في مجلد الرفع ينفذ أوامر، والرد 200 يوحي بنجاح التنفيذ.</details>
5. لماذا لا يرى الـ IDS الـ URI في Session HTTPS؟
   <details><summary>الإجابة</summary>لأن الطلب كاملاً (المسار والـ Headers) مشفر داخل TLS؛ يظهر النطاق فقط عبر SNI.</details>

#### اللابات وبنك الأسئلة

- [وحدة CCNA Cybersecurity 04: تحليل التسلل عبر الشبكة](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/README.md).
- قسم مرتبط: [3.7.b عناوين URL في تقرير الـ Sandbox](03-host-based-analysis.md#topic-3.7.b).
- [Lab: Event sources and alert verdicts: map IDS, firewall, app-control, proxy, AV and NetFlow events and classify them](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-02-event-sources-and-alert-verdicts/README.md) — المستوى الأساسي.
- [Lab: Multi-source alert triage: correlate IDS, proxy, firewall, AV, NetFlow and Sysmon in one UTC timeline](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-05-multi-source-alert-triage/README.md) — المستوى المتوسط.
- [Lab: Multi-stage intrusion reconstruction: phishing to exfiltration with file carving, XOR decoding, YARA and one UTC timeline](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-08-multi-stage-intrusion-reconstruction/README.md) — المستوى المتقدم.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/ccnacbr-200-201-v1.2/4.9.f.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).

<a id="topic-4.10"></a>
### 4.10 — تفسير التعابير النمطية الأساسية (Interpret basic regular expressions)

#### الشرح

**التعبير النمطي (Regular expression — Regex)** لغة لوصف **أنماط النصوص**. يستخدمه المحلل في كل مكان: `grep` على السجلات، وفلاتر Wireshark (`matches`)، وقواعد Snort/Suricata (`pcre`)، وقواعد YARA، واستعلامات الـ SIEM، وقواعد الـ DLP، وأدوات الـ SOAR. والامتحان يطلب **تفسير** تعابير أساسية: ما الذي يطابقه هذا النمط؟

**الرموز الأساسية:**

| الرمز | المعنى | مثال | يطابق |
|---|---|---|---|
| `.` | أي حرف واحد (عدا السطر الجديد) | `h.t` | hat, hot, h1t |
| `*` | صفر أو أكثر من السابق | `ab*c` | ac, abc, abbbc |
| `+` | واحد أو أكثر | `ab+c` | abc, abbc (لا ac) |
| `?` | صفر أو واحد (اختياري) | `colou?r` | color, colour |
| `{n}` / `{n,m}` | عدد محدد / نطاق | `[0-9]{3}` | 443 |
| `[abc]` | حرف واحد من المجموعة | `[Ss]ecurity` | Security, security |
| `[a-z]` | نطاق | `[A-Fa-f0-9]` | رقم سداسي |
| `[^abc]` | أي حرف **ليس** من المجموعة | `[^0-9]` | غير رقم |
| `^` | بداية السطر | `^Failed` | سطر يبدأ بـ Failed |
| `$` | نهاية السطر | `\.exe$` | ينتهي بـ .exe |
| `\` | هروب لحرف خاص | `\.` | نقطة حرفية |
| `\d` `\w` `\s` | رقم، حرف كلمة، مسافة (PCRE) | `\d+` | 2026 |
| `\b` | حد كلمة | `\badmin\b` | admin لا administrator |
| `\|` | أو | `cat\|dog` | cat أو dog |
| `( )` | تجميع | `(ab)+` | ab, abab |
| `(?i)` | تجاهل حالة الأحرف (PCRE) | `(?i)select` | SELECT, select |

**الجشع (Greedy) والكسل (Lazy):** `.*` جشع يطابق أطول ما يمكن؛ `.*?` يطابق أقصر ما يمكن (PCRE). مهم في استخراج قيم بين علامات اقتباس.

**أمثلة جاهزة للمحلل:**

| النمط | يطابق |
|---|---|
| `^([0-9]{1,3}\.){3}[0-9]{1,3}` | عنوان IPv4 في بداية السطر (شكلياً، يقبل 999 أيضاً) |
| `\b[a-fA-F0-9]{64}\b` | SHA-256 |
| `\b[a-fA-F0-9]{32}\b` | MD5 |
| `[A-Za-z0-9+/]{40,}={0,2}` | Base64 طويل |
| `(?i)(union.+select\|or\s+'1'='1)` | أنماط حقن SQL |
| `(\.\./\|%2e%2e%2f)` | اجتياز مسار |
| `Failed password for (invalid user )?\w+ from ([0-9.]+)` | فشل SSH مع استخراج العنوان |
| `\.(exe\|dll\|ps1\|hta\|vbs)$` | امتدادات تنفيذية |

**كيف تقرأ تعبيراً معقداً؟** جزّئه من اليسار إلى اليمين إلى «ذرات» (حرف حرفي، أو مجموعة، أو تجميع)، ثم انظر إلى **المُكمِّم** (Quantifier) الذي يلي كل ذرة (`*` أو `+` أو `?` أو `{n,m}`)، ثم المراسي (`^`، `$`، `\b`)، ثم البدائل (`|`) داخل الأقواس. وجرّب التعبير ذهنياً على مثال يطابق ومثال لا يطابق. هذه الطريقة نفسها هي ما يطلبه سؤال الامتحان: «أي السلاسل التالية يطابقها النمط؟».

**أنواع اللهجات:** POSIX الأساسي (BRE في `grep` العادي حيث `+` و`?` و`|` تحتاج `\` أو `-E`)، وPOSIX الممتد (ERE في `grep -E`)، وPCRE (في Snort/Suricata و`grep -P` وPython). الأساسيات متشابهة.

```mermaid
flowchart LR
    R["^Failed password for (invalid user )?(\\w+) from ([0-9.]+)"] --> A["^ بداية السطر"]
    R --> B["(invalid user )? اختياري"]
    R --> C["(\\w+) اسم المستخدم"]
    R --> D["([0-9.]+) العنوان"]
```

#### مثال عملي

على سجل ويب مختبري (نُفذ فعلاً على ملف سجل مختبري):

```text
$ grep -Eo '^([0-9]{1,3}\.){3}[0-9]{1,3}' web.log | sort | uniq -c
      1 10.10.20.15
      1 10.10.21.33
      2 198.51.100.9
      1 203.0.113.77

$ grep -E '"[A-Z]+ [^"]*\.php[^"]*" (4|5)[0-9]{2} ' web.log
198.51.100.9 - - [14/Mar/2026:10:20:01 +0000] "GET /products.php?id=1%27%20OR%20%271%27=%271 HTTP/1.1" 500 312 "-" "sqlmap/1.8"
203.0.113.77 - - [14/Mar/2026:10:21:13 +0000] "GET /download.php?file=../../../etc/passwd HTTP/1.1" 403 199 "-" "curl/8.5.0"

$ grep -E '"POST [^"]+" 200 ' web.log | grep -Ev 'Mozilla'
10.10.21.33 - - [14/Mar/2026:10:22:40 +0000] "POST /upload/img.php HTTP/1.1" 200 41 "-" "python-requests/2.31"
```

تفسير النمط الثاني: `"` علامة اقتباس حرفية، ثم `[A-Z]+` طريقة HTTP، ثم مسافة، ثم `[^"]*` أي أحرف ليست اقتباساً، ثم `\.php` (نقطة حرفية)، ثم `[^"]*" ` بقية الطلب حتى الاقتباس، ثم `(4|5)[0-9]{2}` رمز حالة 4xx أو 5xx. أي: **طلبات PHP فشلت أو سببت خطأ**. والثالث وجد POST ناجحاً إلى ملف PHP في مجلد الرفع من مكتبة Python: Web shell محتمل.

وفي Suricata، خيار PCRE (مرجع): `pcre:"/\/upload\/[^\/]+\.php/Ui";` (`U` على الـ URI المطبع، و`i` تجاهل الحالة). وفي Wireshark: `http.request.uri matches "(?i)\\.(exe|ps1)$"`.

#### الأخطاء الشائعة

- **نسيان هروب النقطة:** `10.10.20.1` يطابق `10x10y20z1` أيضاً؛ الصحيح `10\.10\.20\.1`.
- **الخلط بين `*` في Regex و`*` في Wildcards الملفات** (`*.log`).
- **عدم تثبيت النمط بـ `^`/`$`** فيطابق أجزاء غير مقصودة.
- **استخدام `+` أو `|` في `grep` دون `-E`.**
- **الجشع:** `".*"` يبتلع من أول اقتباس إلى آخر اقتباس في السطر.

#### استكشاف الأعطال

1. **النمط لا يطابق شيئاً:** اختبره على سطر واحد معروف، وتحقق من اللهجة (`grep -E` أو `-P`) ومن حالة الأحرف.
2. **يطابق أكثر من اللازم:** أضف مراسي (`^`، `$`، `\b`) وهرّب الرموز الخاصة، واستبدل `.*` بـ `[^"]*` أو `.*?`.
3. **بطء شديد في الـ SIEM أو الـ IDS:** أنماط مثل `(a+)+` تسبب تراجعاً كارثياً (Catastrophic backtracking)؛ بسّطها وابدأ بنص ثابت (`content`) قبل `pcre`.
4. **الـ Hash لا يُطابق:** تحقق من الطول وحالة الأحرف (`[a-fA-F0-9]`).

#### نقاط مهمة للامتحان

- `.` أي حرف، `*` صفر أو أكثر، `+` واحد أو أكثر، `?` اختياري، `{n,m}` تكرار.
- `[ ]` مجموعة، `[^ ]` نفي، `^` بداية، `$` نهاية، `\` هروب، `|` أو، `( )` تجميع.
- `\d` رقم، `\w` حرف كلمة، `\s` مسافة، `\b` حد كلمة.
- `grep -E` للتعابير الممتدة؛ PCRE في Snort/Suricata.
- استخدامات: البحث في السجلات، وقواعد IDS، وYARA، وDLP، والـ SIEM.

#### أسئلة مراجعة

1. ماذا يطابق `^Failed`؟
   <details><summary>الإجابة</summary>الأسطر التي تبدأ بكلمة Failed.</details>
2. ما الفرق بين `ab*c` و`ab+c`؟
   <details><summary>الإجابة</summary>الأول يطابق ac أيضاً (صفر b أو أكثر)، والثاني يشترط b واحدة على الأقل.</details>
3. اكتب تعبيراً يطابق قيمة SHA-256.
   <details><summary>الإجابة</summary>`\b[a-fA-F0-9]{64}\b` (أو `[0-9a-f]{64}` للأحرف الصغيرة).</details>
4. لماذا يجب كتابة `\.` في نمط عنوان IP؟
   <details><summary>الإجابة</summary>لأن `.` وحدها تعني أي حرف؛ `\.` تعني النقطة الحرفية.</details>
5. ماذا يطابق `\.(exe|dll)$`؟
   <details><summary>الإجابة</summary>النصوص التي تنتهي بـ .exe أو .dll.</details>

#### اللابات وبنك الأسئلة

- [وحدة CCNA Cybersecurity 04: تحليل التسلل عبر الشبكة](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/README.md).
- [Lab: Event sources and alert verdicts: map IDS, firewall, app-control, proxy, AV and NetFlow events and classify them](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-02-event-sources-and-alert-verdicts/README.md) — المستوى الأساسي.
- [Lab: Multi-source alert triage: correlate IDS, proxy, firewall, AV, NetFlow and Sysmon in one UTC timeline](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-05-multi-source-alert-triage/README.md) — المستوى المتوسط.
- [Lab: Header anomalies and evasion: ARP/RA spoofing, stealth scans, fragment overlap, tunnels, spoofed mail, SNI/DNS and h2c](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-07-header-anomalies-and-evasion/README.md) — المستوى المتقدم.
- [Lab: Multi-stage intrusion reconstruction: phishing to exfiltration with file carving, XOR decoding, YARA and one UTC timeline](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-08-multi-stage-intrusion-reconstruction/README.md) — المستوى المتقدم.
- [Lab: Detection tuning and verdict metrics: score IDS, proxy, AV, NetFlow and firewall models against labelled traffic](../../../security/ccna-cybersecurity/04-network-intrusion-analysis/labs/ccnacbr-lab-04-09-detection-tuning-and-verdict-metrics/README.md) — المستوى المتقدم.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/ccnacbr-200-201-v1.2/4.10.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).

