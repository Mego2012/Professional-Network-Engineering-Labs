## الفصل 6 — الأتمتة والذكاء الاصطناعي (Automation and Artificial Intelligence)

يغطي هذا الفصل المجال الرسمي 6.0، ووزنه 15% من الامتحان. الفكرة الجامعة: مهندس الشبكات المحترف اليوم لا يكتفي بالـ CLI، بل يقرأ Python Scripts ويفهم بيانات JSON، ويعرف كيف تصف نماذج YANG إعدادات الأجهزة، ويستدعي Interfaces Catalyst Center وSD-WAN Manager ويفسر ردودها، ويكتب تطبيقات EEM صغيرة تعمل داخل الجهاز، ويختار بين أدوات التنسيق التي تحتاج Agent على الجهاز والتي لا تحتاجه. ترتيب الأقسام يتبع المخطط: Python (6.1)، ثم JSON (6.2)، ثم YANG (6.3)، ثم Interfaces الـ Controllers (6.4)، ثم رموز الاستجابة والحمولات (6.5)، ثم EEM (6.6)، ثم أدوات التنسيق (6.7).

أما «الذكاء الاصطناعي» في عنوان المجال، فيظهر في الإصدار 1.2 من خلال سير العمل المدعوم بالذكاء الاصطناعي في Catalyst Center (البند 4.5 في فصل ضمان الشبكة) ومن خلال الـ APIs التي تكشف نتائج التحليلات للأتمتة؛ لذلك تجد في القسمين 6.4 و6.7 فقرات عن دور الذكاء الاصطناعي التنبؤي والتوليدي في تشغيل الشبكات وحدوده. كل الأكواد في هذا الفصل صالحة نحوياً وتم التحقق منها بمحلل Python أو JSON أو YAML، وبيانات الاعتماد فيها تأتي دائماً من متغيرات البيئة أو من `getpass` وليس من نص مكتوب في الكود.

<a id="topic-6.1"></a>
### 6.1 — تفسير مكونات Python الأساسية والسكربتات (Interpret basic Python components and scripts)

#### الشرح

فعل الهدف هنا هو **«تفسير» (Interpret)**: المطلوب أن تقرأ Python Script قصيراً فتفهم ماذا يفعل، وما نوع كل متغير، وما الذي سيُطبع، وأين قد يفشل. لا يُطلب منك كتابة برنامج كبير، لكن لا يمكن التفسير دون فهم اللغة نفسها.

**لماذا Python؟** لغة مفسَّرة (Interpreted) سهلة القراءة، ولها مكتبات جاهزة لكل ما يحتاجه مهندس الشبكات: `requests` لـ REST Interfaces، و`ncclient` لـ NETCONF، و`netmiko` و`paramiko` لـ SSH، و`json` و`yaml` للبيانات، وSDK Packets رسمية لـ Catalyst Center وMeraki وغيرها. وتأتي Python أيضاً داخل IOS XE نفسه (Guest Shell) حسب المنصة.

**المكونات الأساسية:**

- **الإزاحة (Indentation):** تحدد الكتل البرمجية بدلاً من الأقواس. كل ما تحت `if` أو `for` أو `def` يُزاح بالقدر نفسه (عادة 4 مسافات). الإزاحة الخاطئة خطأ نحوي `IndentationError`، أو منطق مختلف تماماً.
- **التعليقات:** تبدأ بـ `#`، وسلسلة التوثيق (Docstring) بين ثلاث علامات تنصيص في أول الدالة أو الملف.
- **المتغيرات وأنواع البيانات:** المتغير لا يُعلن نوعه، والنوع يتحدد من القيمة:

| النوع | مثال | ملاحظات |
|---|---|---|
| `str` نص | `"GigabitEthernet1"` | بين علامات تنصيص مفردة أو مزدوجة، و`f"..."` لإدراج متغيرات (f-string) |
| `int` عدد صحيح | `1500` | |
| `float` عدد عشري | `99.5` | |
| `bool` منطقي | `True` / `False` | بحرف كبير في Python |
| `None` | `None` | غياب القيمة (يقابله `null` في JSON) |
| `list` قائمة | `[10, 20, 30]` | مرتبة وقابلة للتعديل، والفهرس يبدأ من 0، و`[-1]` آخر عنصر |
| `tuple` صف | `("R1", "10.0.0.1")` | مرتبة وغير قابلة للتعديل |
| `dict` قاموس | `{"hostname": "R1", "vlans": [10, 20]}` | أزواج مفتاح وقيمة، يقابله الكائن في JSON |
| `set` مجموعة | `{10, 20}` | عناصر فريدة بلا ترتيب |

- **الوصول إلى البيانات المتداخلة:** `data["interfaces"][0]["name"]` يعني: مفتاح `interfaces` في القاموس، ثم أول عنصر في القائمة، ثم المفتاح `name`. و`intf.get("description", "none")` يعيد قيمة افتراضية إذا غاب المفتاح بدلاً من رفع `KeyError`.
- **العمليات:** المقارنة `==` و`!=` و`<`، والمنطق `and` و`or` و`not`، والعضوية `in` (مثل `"up" in status`).
- **التحكم في التدفق:** `if` / `elif` / `else`، وLoop `for item in collection:` للمرور على قائمة أو مفاتيح قاموس (`for key, value in d.items():`)، وLoop `while` مع شرط، و`break` و`continue`.
- **الدوال (Functions):** تُعرّف بـ `def name(params):` وتعيد قيمة بـ `return`؛ والتلميحات مثل `-> list[str]` توثيق للنوع ولا تُفرض وقت التشغيل.
- **الوحدات والمكتبات (Modules):** `import json` أو `from netmiko import ConnectHandler`. المكتبة القياسية تأتي مع Python، والخارجية تُثبت بـ `pip`.
- **معالجة الأخطاء:** `try:` / `except <نوع الخطأ>:` / `finally:` لالتقاط الاستثناءات (Exceptions) مثل `FileNotFoundError` و`KeyError` و`requests.exceptions.ConnectionError` دون انهيار الـ Script.
- **مدير السياق `with`:** `with open(path) as f:` يغلق الملف تلقائياً حتى لو حدث خطأ؛ ويُستخدم أيضاً مع Sessions الاتصال.
- **الأصناف والكائنات (Classes/Objects):** كثير من المكتبات تعيد كائنات لها خصائص ودوال، مثل `resp.status_code` و`resp.json()` في `requests`.
- **نقطة البدء:** `if __name__ == "__main__":` تعني «نفّذ هذا فقط عند تشغيل الملف مباشرة، لا عند استيراده».

```mermaid
flowchart TD
    S["بدء السكربت"] --> I["import json, sys"]
    I --> M["main()"]
    M --> T{"try: load_interfaces"}
    T -->|"FileNotFoundError"| E1["طباعة خطأ و return 2"]
    T -->|"نجاح"| F["for intf in interfaces"]
    F --> C{"enabled and oper_status != up؟"}
    C -->|"نعم"| A["append إلى down"]
    C -->|"لا"| F
    A --> F
    F -->|"انتهت القائمة"| P["print النتيجة"]
    P --> R["return 1 إن وُجد تعطل، وإلا 0"]
```

#### مثال عملي

اقرأ الـ Script التالي، ثم توقع مخرجاته على ملف البيانات المرفق قبل قراءة الشرح.

```python
#!/usr/bin/env python3
"""Report interfaces that are administratively up but operationally down."""
import json
import sys

THRESHOLD = 1                                   # عدد الواجهات المعطلة الذي يستدعي التنبيه


def load_interfaces(path: str) -> list[dict]:
    with open(path, encoding="utf-8") as f:     # يُغلق الملف تلقائياً
        data = json.load(f)                     # من JSON إلى قاموس Python
    return data["interfaces"]


def find_down(interfaces: list[dict]) -> list[str]:
    down = []
    for intf in interfaces:
        if intf["enabled"] and intf["oper_status"] != "up":
            down.append(f'{intf["name"]} ({intf.get("description", "no description")})')
    return down


def main() -> int:
    path = sys.argv[1] if len(sys.argv) > 1 else "interfaces.json"
    try:
        interfaces = load_interfaces(path)
    except FileNotFoundError:
        print(f"File not found: {path}")
        return 2
    except (KeyError, json.JSONDecodeError) as err:
        print(f"Bad input: {err}")
        return 2
    down = find_down(interfaces)
    print(f"Checked {len(interfaces)} interfaces, {len(down)} down")
    for line in down:
        print(" -", line)
    return 1 if len(down) >= THRESHOLD else 0


if __name__ == "__main__":
    sys.exit(main())
```

ملف البيانات `interfaces.json`:

```json
{
  "device": "R1",
  "interfaces": [
    {"name": "GigabitEthernet1", "enabled": true, "oper_status": "up", "description": "WAN"},
    {"name": "GigabitEthernet2", "enabled": true, "oper_status": "down", "description": "LAN-A"},
    {"name": "GigabitEthernet3", "enabled": false, "oper_status": "down"},
    {"name": "Loopback0", "enabled": true, "oper_status": "up"}
  ]
}
```

المخرجات الفعلية عند التشغيل (`python3 check_intf.py interfaces.json`):

```text
Checked 4 interfaces, 1 down
 - GigabitEthernet2 (LAN-A)
```

**التفسير خطوة بخطوة:**

1. `json.load` يحول `true` في JSON إلى `True` في Python، فيصبح كل عنصر في القائمة قاموساً.
2. الـ Loop تمر على أربع Interfaces. `GigabitEthernet3` معطلة إدارياً (`enabled` = `False`) فلا تُحسب، رغم أن حالتها `down`، لأن الشرط يستخدم `and`.
3. `GigabitEthernet2` تحقق الشرط فتضاف، وبما أن لها وصفاً يُطبع `LAN-A`؛ ولو غاب الوصف لطبعت `.get` القيمة الافتراضية `no description`.
4. رمز الخروج 1 لأن عدد المعطل (1) ≥ `THRESHOLD`؛ ويمكن لأداة مراقبة أو خط CI أن تبني قرارها على هذا الرمز. وإذا لم يوجد الملف يُطبع خطأ ويكون الرمز 2 بدلاً من انهيار الـ Script.

#### الأخطاء الشائعة

- **الخلط بين القائمة والقاموس** عند قراءة JSON: `data["interfaces"]["name"]` خطأ لأن `interfaces` قائمة تحتاج فهرساً أو Loop.
- **الفهرس يبدأ من 0:** أول عنصر `[0]`، و`[len(x)]` يرفع `IndexError`.
- **الإزاحة غير المتسقة** (خلط Tab ومسافات) أو إزاحة سطر خارج الكتلة المقصودة.
- **`=` بدلاً من `==`** في الشرط، وهو خطأ نحوي في `if`.
- **`true` بدلاً من `True`:** الأولى JSON والثانية Python.
- **الوصول إلى مفتاح غير موجود** بالأقواس المربعة بدلاً من `.get()` فيرفع `KeyError`.
- **كتابة كلمات المرور في الـ Script:** استخدم `os.environ` أو `getpass.getpass()`.

#### استكشاف الأعطال

1. **اقرأ آخر سطر في رسالة الخطأ (Traceback) أولاً:** يحدد نوع الاستثناء (`KeyError: 'name'` مثلاً)، والأسطر فوقه تحدد مكانه في الملف.
2. **اطبع البنية قبل الوصول إليها:** `print(type(data))` و`print(json.dumps(data, indent=2))` لترى هل هي قائمة أم قاموس وما المفاتيح.
3. **`ModuleNotFoundError`:** المكتبة غير مثبتة في البيئة الحالية؛ ثبتها في بيئة افتراضية (`python3 -m venv` ثم `pip install`).
4. **`IndentationError` أو `SyntaxError`:** شغّل `python3 -m py_compile script.py` للتحقق النحوي دون تنفيذ.
5. **الـ Script يعلق عند الاتصال:** أضف Timeout (`timeout`) لكل طلب شبكي.

#### نقاط مهمة للامتحان

- القاموس `dict` يقابل كائن JSON، والقائمة `list` تقابل مصفوفة JSON، و`True/False/None` تقابل `true/false/null`.
- الفهرسة تبدأ من 0، و`[-1]` آخر عنصر، و`len()` يعيد العدد.
- الإزاحة جزء من القواعد النحوية وتحدد الكتل.
- `for` للمرور على العناصر، و`if/elif/else` للشروط، و`def` و`return` للدوال، و`try/except` لمعالجة الأخطاء.
- `json.load`/`json.loads` تحول JSON إلى Python، و`json.dump`/`json.dumps` تحول Python إلى JSON.
- `if __name__ == "__main__":` يحدد نقطة التشغيل المباشر.

#### أسئلة مراجعة

1. ما الذي يطبعه السطر `print(d["vlans"][-1], len(d))` إذا كان `d = {"hostname": "R1", "vlans": [10, 20], "mgmt": None}`؟
   <details><summary>الإجابة</summary>`20 3`: آخر عنصر في القائمة هو 20، والقاموس فيه ثلاثة مفاتيح (`None` قيمة صحيحة لمفتاح موجود).</details>
2. في المثال العملي، لو غيّرنا الشرط إلى `if intf["enabled"] or intf["oper_status"] != "up":`، كم Interface ستظهر؟
   <details><summary>الإجابة</summary>أربع: كل الـ Interfaces المفعلة (ثلاث) تحقق الطرف الأول، و`GigabitEthernet3` المعطلة تحقق الطرف الثاني لأن حالتها `down`.</details>
3. Script ينهار بالرسالة `KeyError: 'description'`. ما السبب وما الإصلاح؟
   <details><summary>الإجابة</summary>بعض العناصر لا تحتوي المفتاح `description` والـ Script يصل إليه بالأقواس المربعة. الإصلاح `intf.get("description", "")` أو التحقق بـ `if "description" in intf`.</details>
4. لماذا نستخدم `with open(...) as f:` بدلاً من `f = open(...)`؟
   <details><summary>الإجابة</summary>لأن `with` يغلق الملف تلقائياً عند الخروج من الكتلة حتى لو حدث استثناء، فلا تبقى مقابض ملفات مفتوحة.</details>
5. Script يحتاج كلمة مرور الجهاز. ما الطريقتان المقبولتان للحصول عليها؟
   <details><summary>الإجابة</summary>من متغير بيئة (`os.environ["DEVICE_PASSWORD"]`) أو بطلبها تفاعلياً دون عرضها (`getpass.getpass()`)، وليس كتابتها نصاً في الكود.</details>

#### اللابات وبنك الأسئلة

- [Lab 16-01: أتمتة SSH بلغة Python عبر Netmiko وParamiko](../../../ccnp-enterprise/encor/16-python-for-network-engineers/labs/encor-lab-16-01-netmiko-paramiko-automation/README.md) — المستوى المتوسط.
- [Lab 17-01: REST Interfaces بمكتبة requests — عمليات RESTCONF وتحليل JSON](../../../ccnp-enterprise/encor/17-rest-apis/labs/encor-lab-17-01-restconf-requests-json/README.md) — المستوى المتوسط.
- [وحدة ENCOR 16: Python لمهندسي الشبكات](../../../ccnp-enterprise/encor/16-python-for-network-engineers/README.md) للشرح الكامل بالإنجليزية.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/encor-350-401-v1.2/6.1.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).
- القسم التالي: [6.2 بناء ملفات JSON صالحة](#topic-6.2).

<a id="topic-6.2"></a>
### 6.2 — بناء ملفات JSON صالحة (Construct valid JSON-encoded files)

#### الشرح

فعل هذا الهدف **«بناء» (Construct)**: يجب أن تستطيع كتابة ملف JSON صحيح نحوياً، وأن تكتشف الخطأ في ملف غير صالح، وأن تبني Payload تطابق ما يتوقعه الـ API. وهذا أعمق من مستوى CCNA الذي يكتفي بالتعرف على المكونات.

**JSON (JavaScript Object Notation)** صيغة نصية لتبادل البيانات، معرّفة في RFC 8259، وهي الصيغة الافتراضية لمعظم REST Interfaces الحديثة (Catalyst Center وSD-WAN Manager وMeraki) وإحدى صيغتي RESTCONF (مع XML). يقرؤها الإنسان والآلة بسهولة، وتتحول مباشرة إلى قواميس وقوائم في Python.

**أنواع القيم الستة في JSON:**

| النوع | مثال | القاعدة |
|---|---|---|
| كائن (Object) | `{"name": "R1"}` | بين أقواس معقوفة `{}`، أزواج `"مفتاح": قيمة` مفصولة بفواصل؛ المفتاح نص بين علامتي تنصيص مزدوجتين دائماً |
| مصفوفة (Array) | `[10, 20, 30]` | بين أقواس مربعة `[]`، قيم مرتبة مفصولة بفواصل، ويمكن أن تختلف أنواعها |
| نص (String) | `"GigabitEthernet1"` | علامات تنصيص **مزدوجة** فقط، والهروب بالشرطة المائلة العكسية مثل `\"` و`\\` و`\n` |
| رقم (Number) | `1500` أو `99.5` أو `-3` | بلا علامات تنصيص، ولا أصفار Prefix مثل `01`، ولا `NaN` |
| منطقي (Boolean) | `true` / `false` | بأحرف صغيرة |
| فارغ (Null) | `null` | بأحرف صغيرة |

**قواعد الصلاحية الصارمة (ما يجعل الملف صالحاً أو لا):**

1. الـ Root قيمة واحدة، وغالباً كائن أو مصفوفة.
2. لا **فاصلة زائدة (Trailing comma)** بعد آخر عنصر في كائن أو مصفوفة.
3. لا **تعليقات** من أي نوع (`//` أو `/* */` أو `#`).
4. المفاتيح وكل النصوص بعلامات تنصيص مزدوجة، لا مفردة.
5. كل قوس يُفتح يُغلق بالنوع نفسه وبالترتيب الصحيح (التداخل سليم).
6. المسافات والأسطر الجديدة بين العناصر لا تهم، فالمسافة الـ Prefix للقراءة فقط.
7. يجب ألا تتكرر المفاتيح في الكائن الواحد (المعيار يحذر منها والسلوك غير مضمون بين المحللات).
8. الترميز UTF-8.

**نوع القيمة مهم:** `"1500"` نص، و`1500` رقم، و`"true"` نص، و`true` منطقي. الـ API المبني على نموذج YANG سيرفض النص حيث يتوقع رقماً أو منطقياً، أو يقبل القيمة بمعنى مختلف.

**JSON في RESTCONF:** المفتاح الأعلى يُسبق باسم وحدة YANG ثم نقطتين، مثل `"ietf-interfaces:interface"`، وكلما دخلت عقدة من وحدة أخرى (Augment) يظهر اسمها، مثل `"ietf-ip:ipv4"` داخل الـ Interface. ونوع الوسائط هو `application/yang-data+json` في الترويستين `Content-Type` و`Accept`، بينما تستخدم معظم Interfaces الـ Controllers `application/json`.

**مقارنة مع YAML وXML:**

| الخاصية | JSON | YAML | XML |
|---|---|---|---|
| البنية | أقواس وفواصل | إزاحة بالمسافات | Tags فتح وإغلاق |
| التعليقات | غير مسموحة | مسموحة بـ `#` | مسموحة `<!-- -->` |
| الاستخدام المعتاد | REST وRESTCONF | ملفات Ansible وملفات الإعداد | NETCONF وRESTCONF |
| علاقة بينها | — | YAML 1.2 مجموعة شاملة لـ JSON تقريباً | — |

```mermaid
flowchart LR
    PY["قاموس Python<br/>dict / list / True / None"] -->|"json.dumps / json.dump"| J["نص JSON<br/>object / array / true / null"]
    J -->|"json.loads / json.load"| PY
    J -->|"HTTP body<br/>Content-Type: application/json"| API["REST API"]
    API -->|"رد JSON"| J
```

#### مثال عملي

**الجزء الأول — اكتشاف الأخطاء.** ملف كتبه زميل لإرساله إلى API، فيه خمسة أخطاء:

```text
{
  'hostname': 'R1',
  "vlans": [10, 20, 30,],
  "snmp_enabled": True,
  "mtu": "1500"   // jumbo later
}
```

الأخطاء: (1) و(2) علامات تنصيص مفردة حول المفتاح والقيمة، (3) فاصلة زائدة بعد `30`، (4) `True` بحرف كبير (صيغة Python لا JSON)، (5) تعليق `//`. وهناك ملاحظة سادسة منطقية لا نحوية: `"1500"` نص بينما الحقل رقمي على الأرجح. محلل Python يتوقف عند أول خطأ:

```text
$ python3 -m json.tool bad.json
Expecting property name enclosed in double quotes: line 2 column 3 (char 4)
```

وبعد إصلاح علامات التنصيص يتوقف عند الخطأ التالي (نص الرسالة يختلف حسب إصدار Python؛ هذا من Python 3.13):

```text
Illegal trailing comma before end of array: line 3 column 23 (char 44)
```

وفي Python 3.11 و3.12 يظهر الخطأ نفسه برسالة أعم: `Expecting value: line 3 column 24 (char 45)`، أي أن المحلل وجد `]` حيث توقع قيمة بعد الفاصلة.

الصيغة الصحيحة:

```json
{
  "hostname": "R1",
  "vlans": [10, 20, 30],
  "snmp_enabled": true,
  "mtu": 1500
}
```

**الجزء الثاني — بناء RESTCONF Payload** لإنشاء Interface Loopback100 بعنوان `10.100.100.1/32` وفق نموذجي `ietf-interfaces` و`ietf-ip`:

```json
{
  "ietf-interfaces:interface": {
    "name": "Loopback100",
    "description": "Service loopback - created by API",
    "type": "iana-if-type:softwareLoopback",
    "enabled": true,
    "ietf-ip:ipv4": {
      "address": [
        {
          "ip": "10.100.100.1",
          "netmask": "255.255.255.255"
        }
      ]
    }
  }
}
```

**قراءة البنية:** الكائن الـ Root له مفتاح واحد هو اسم العقدة مسبوقاً بالوحدة. `address` مصفوفة لأن الـ Interface قد تحمل أكثر من عنوان (هي `list` في YANG)، وكل عنصر كائن. والقيمة `type` هوية (identity) من وحدة `iana-if-type` فتُكتب مسبوقة باسمها. وفي Python نصل إلى العنوان هكذا: `payload["ietf-interfaces:interface"]["ietf-ip:ipv4"]["address"][0]["ip"]`، والنتيجة `10.100.100.1`.

**الجزء الثالث — بناء JSON من Python بدلاً من كتابته يدوياً** يضمن الصلاحية دائماً:

```python
import json

intf = {"name": "Gi2", "enabled": True, "mtu": None, "vlans": (10, 20)}
print(json.dumps(intf))
```

المخرجات الفعلية:

```text
{"name": "Gi2", "enabled": true, "mtu": null, "vlans": [10, 20]}
```

لاحظ التحويل التلقائي: `True` إلى `true`، و`None` إلى `null`، والصف `tuple` إلى مصفوفة.

#### الأخطاء الشائعة

- **الفاصلة الزائدة** بعد آخر عنصر، وهي أشهر الأخطاء لأن Python وكثيراً من اللغات تقبلها.
- **علامات التنصيص المفردة** أو علامات التنصيص «الذكية» المنسوخة من مستند نصي (`“ ”`).
- **التعليقات داخل JSON.**
- **`True`/`False`/`None`** بصيغة Python بدلاً من `true`/`false`/`null`.
- **الرقم كنص أو العكس** فيرفض الـ API الـ Payload بـ 400.
- **نسيان Prefix الوحدة** في RESTCONF (`"interface"` بدلاً من `"ietf-interfaces:interface"`).
- **وضع كائن حيث يُتوقع مصفوفة** (عنوان واحد كائن مباشرة بدل مصفوفة فيها كائن).

#### استكشاف الأعطال

1. تحقق من الصلاحية محلياً قبل الإرسال: `python3 -m json.tool file.json` أو `jq . file.json`؛ رسالة الخطأ تحدد السطر والعمود.
2. إذا رد الـ API بـ 400، اقرأ جسم الرد: RESTCONF يعيد كائن `ietf-restconf:errors` يحدد العقدة والسبب (`malformed-message` أو `invalid-value`).
3. إذا رد بـ 415 Unsupported Media Type، فالـ Header `Content-Type` خاطئة (مثلاً `application/json` بدلاً من `application/yang-data+json` في RESTCONF).
4. لمعرفة البنية الصحيحة، اقرأ الكائن الموجود أولاً بـ GET وابنِ حمولتك على شكله.

#### نقاط مهمة للامتحان

- ستة أنواع: كائن ومصفوفة ونص ورقم و`true/false` و`null`.
- المفاتيح والنصوص بعلامات تنصيص مزدوجة فقط، ولا تعليقات، ولا فاصلة زائدة.
- `{}` للكائن (أزواج مفتاح وقيمة)، و`[]` للمصفوفة (قيم مرتبة).
- `1500` رقم و`"1500"` نص؛ `true` منطقي و`"true"` نص.
- في RESTCONF يُسبق اسم العقدة باسم الوحدة، والوسائط `application/yang-data+json`.
- `json.loads` من نص إلى Python و`json.dumps` من Python إلى نص.

#### أسئلة مراجعة

1. هل `{"vlans": [10, 20], "name": "core", }` صالح؟ ولماذا؟
   <details><summary>الإجابة</summary>غير صالح بسبب الفاصلة الزائدة بعد آخر زوج قبل القوس المعقوف.</details>
2. اكتب JSON Payload صالحة لكائن فيه اسم الجهاز `SW1`، وقائمة VLAN هي 10 و20، وحقل `stp_root` منطقي بقيمة صحيحة، وحقل `site` بلا قيمة.
   <details><summary>الإجابة</summary>`{"hostname": "SW1", "vlans": [10, 20], "stp_root": true, "site": null}`.</details>
3. أرسلت RESTCONF Payload مفتاحها الأعلى `"interface"` فرفضها الجهاز. ما الإصلاح؟
   <details><summary>الإجابة</summary>إضافة Prefix الوحدة: `"ietf-interfaces:interface"`، لأن JSON في RESTCONF يحدد مساحة الأسماء باسم وحدة YANG.</details>
4. في الـ Payload `{"address": {"ip": "10.1.1.1", "netmask": "255.255.255.0"}}` لنموذج يعرّف `address` قائمة (list). ما الخطأ البنيوي؟
   <details><summary>الإجابة</summary>القائمة في YANG تُرمّز في JSON كمصفوفة، فالصحيح `"address": [{"ip": "10.1.1.1", "netmask": "255.255.255.0"}]`.</details>
5. لماذا يُفضل بناء الـ Payload بقاموس Python ثم `json.dumps` بدلاً من تركيب نص JSON بدمج السلاسل؟
   <details><summary>الإجابة</summary>لأن `json.dumps` يضمن الصلاحية النحوية (علامات التنصيص والهروب والتحويل الصحيح لـ `true` و`null`)، بينما دمج السلاسل يسهل فيه نسيان فاصلة أو علامة تنصيص أو هروب حرف خاص.</details>

#### اللابات وبنك الأسئلة

- [Lab 17-01: REST Interfaces بمكتبة requests — عمليات RESTCONF وتحليل JSON](../../../ccnp-enterprise/encor/17-rest-apis/labs/encor-lab-17-01-restconf-requests-json/README.md) — المستوى المتوسط.
- [Lab 16-01: أتمتة SSH بلغة Python عبر Netmiko وParamiko](../../../ccnp-enterprise/encor/16-python-for-network-engineers/labs/encor-lab-16-01-netmiko-paramiko-automation/README.md) — المستوى المتوسط.
- [Lab 19-01: نماذج YANG — شجرات pyang ونماذج Native وIETF وOpenConfig ومرشحات XPath](../../../ccnp-enterprise/encor/19-yang-models/labs/encor-lab-19-01-yang-pyang-models-xpath/README.md) — المستوى المتوسط.
- [وحدة ENCOR 17: REST Interfaces](../../../ccnp-enterprise/encor/17-rest-apis/README.md) و[وحدة ENCOR 16: Python](../../../ccnp-enterprise/encor/16-python-for-network-engineers/README.md) للشرح الكامل بالإنجليزية.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/encor-350-401-v1.2/6.2.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).
- للمراجعة من مستوى CCNA: [القسم 6.7 في كتاب CCNA: مكونات JSON](../ccna-200-301-v1.1/06-automation-and-programmability.md#topic-6.7).

<a id="topic-6.3"></a>
### 6.3 — مبادئ لغة نمذجة البيانات مثل YANG وفوائدها (Describe the high-level principles and benefits of a data modeling language, such as YANG)

#### الشرح

**المشكلة التي تحلها لغة النمذجة:** الـ CLI صُمم للإنسان: صيغته تختلف بين المنصات والإصدارات، ومخرجاته نص حر يجب «كشطه» (Screen scraping) بتعابير نمطية تنكسر عند أي تغيير في التنسيق، ولا يخبرك بوضوح هل نجح الأمر. الأتمتة تحتاج عقداً واضحاً بين الآلة والجهاز: ما العناصر الموجودة، وما نوع كل قيمة، وما حدودها، وما الإلزامي منها. هذا العقد هو **نموذج البيانات (Data model)**.

**YANG (Yet Another Next Generation)** لغة لكتابة نماذج البيانات، عرّفها IETF في RFC 6020 (الإصدار 1.0) ثم RFC 7950 (الإصدار 1.1). هي **لا تنقل** البيانات ولا تحدد صيغتها على السلك؛ بل تصف **بنية** البيانات وقيودها. أما النقل فتتولاه بروتوكولات مثل NETCONF وRESTCONF وgNMI، والترميز يكون XML أو JSON (أو Protobuf في gNMI). أي: النموذج واحد، والبروتوكولات والترميزات متعددة.

**المبادئ الأساسية:**

- **الوحدة (Module):** ملف YANG واحد له اسم ومساحة أسماء (Namespace) وPrefix وتاريخ مراجعة (Revision). ويمكن أن يستورد وحدات أخرى (`import`) لإعادة استخدام أنواعها.
- **التسلسل الهرمي (Hierarchy):** البيانات شجرة، كما في ملف الإعداد تماماً: Interfaces، ثم Interface، ثم عنوانها.
- **الأنواع والقيود (Types and constraints):** كل عقدة نهائية لها نوع (`string` و`uint8` و`boolean` و`enumeration` و`inet:ip-address`...) وقيود مثل المدى (`range "1..15"`) والنمط (`pattern`) والطول. الجهاز يرفض القيمة المخالفة قبل تطبيقها.
- **فصل الإعداد عن الحالة:** `config true` (الافتراضي) للبيانات القابلة للكتابة، و`config false` لبيانات الحالة التشغيلية والعدادات للقراءة فقط.
- **قابلية التوسع:** `augment` تضيف عقداً إلى نموذج آخر دون تعديله (مثل `ietf-ip` يضيف عناوين IP إلى `ietf-interfaces`)، و`deviation` يعلن بها المصنّع أين يختلف تنفيذه عن النموذج المعياري.
- **إعادة الاستخدام:** `typedef` لتعريف نوع مخصص، و`grouping` و`uses` لتجميع عقد واستخدامها في أكثر من مكان.
- **العمليات والإشعارات:** `rpc` أو `action` لعمليات مثل إعادة التشغيل أو ping، و`notification` لأحداث يرسلها الجهاز.

**عُقد YANG الأساسية:**

| العقدة | الوصف | يقابلها في JSON | رمزها في شجرة pyang |
|---|---|---|---|
| `leaf` | قيمة واحدة لها نوع | زوج مفتاح وقيمة بسيطة | الاسم بلا رمز، و`?` إن كانت اختيارية |
| `leaf-list` | قائمة قيم بسيطة من النوع نفسه | مصفوفة قيم | `*` |
| `container` | تجميع عقد بلا تكرار | كائن | — |
| `list` | مدخلات متكررة، لكل منها مفتاح فريد (`key`) | مصفوفة كائنات | `*` مع `[key]` |
| `choice`/`case` | خيارات متنافية | — | `(choice)` و`:(case)` |

**عائلات النماذج على أجهزة Cisco IOS XE:**

| العائلة | المصدر | الميزة | العيب |
|---|---|---|---|
| Native (مثل `Cisco-IOS-XE-native`) | Cisco | تغطي تقريباً كل ميزة في CLI | خاصة بالمنصة، فلا تصلح لعدة مصنعين |
| IETF (مثل `ietf-interfaces` و`ietf-ip`) | IETF | معيارية بين المصنعين | تغطي الأساسيات فقط |
| OpenConfig (مثل `openconfig-interfaces`) | تجمع مشغلين كبار | موحدة عملياً بين المصنعين وتشمل الحالة والإعداد معاً | تغطية تختلف حسب المصنع والإصدار |

وتوجد أيضاً نماذج تشغيلية من Cisco (أسماؤها تنتهي عادة بـ `-oper`) لبيانات الحالة.

**الفوائد (Benefits)** التي يركز عليها الهدف:

1. **بيانات منظمة قابلة للقراءة آلياً** بدلاً من نص حر يُكشط.
2. **التحقق قبل التطبيق (Validation):** القيمة الخاطئة تُرفض بخطأ واضح.
3. **الاتساق بين المصنعين والمنصات** عند استخدام نماذج IETF وOpenConfig.
4. **استقلال النموذج عن البروتوكول والترميز:** نفس النموذج عبر NETCONF أو RESTCONF أو gNMI، وبـ XML أو JSON.
5. **المعاملات (Transactions):** مع NETCONF ومخازن البيانات (candidate وcommit) تُطبق مجموعة التغييرات كلها أو لا شيء.
6. **توليد الأدوات والكود تلقائياً:** من النموذج تُولّد الوثائق والشجرات ومكتبات الـ Client والتحقق.
7. **القياس عن بعد المبني على النماذج (Model-driven telemetry):** الاشتراك في مسار من النموذج لاستلام بياناته دورياً أو عند التغير.

```mermaid
flowchart TD
    Y["نموذج YANG<br/>(البنية والأنواع والقيود)"] --> N["NETCONF<br/>SSH منفذ 830<br/>ترميز XML"]
    Y --> R["RESTCONF<br/>HTTPS<br/>XML أو JSON"]
    Y --> G["gNMI / Telemetry<br/>gRPC<br/>Protobuf أو JSON"]
    N --> D["الجهاز: يتحقق من البيانات ضد النموذج ثم يطبقها"]
    R --> D
    G --> D
```

#### مثال عملي

وحدة YANG صغيرة توضح المبادئ، تصف إعداد NTP لأجهزة مؤسسة وهمية:

```text
module corp-ntp {
  yang-version 1.1;
  namespace "urn:example:corp-ntp";
  prefix cntp;

  import ietf-inet-types { prefix inet; }

  description "Example model: NTP servers for corp devices.";

  revision 2026-12-01 { description "Initial revision."; }

  typedef stratum-type {
    type uint8 { range "1..15"; }
  }

  container ntp {
    leaf enabled {
      type boolean;
      default "true";
    }
    leaf-list source-interface {
      type string;
      max-elements 1;
    }
    list server {
      key "address";
      leaf address { type inet:ip-address; }
      leaf prefer { type boolean; default "false"; }
      leaf min-stratum { type stratum-type; }
    }
    container state {
      config false;
      leaf synchronized { type boolean; }
      leaf current-stratum { type stratum-type; }
    }
  }
}
```

الأداة `pyang` تتحقق من الوحدة وتعرضها شجرةً. المخرجات الفعلية من `pyang -f tree corp-ntp.yang` (الإصدار 2.7.1):

```text
module: corp-ntp
  +--rw ntp
     +--rw enabled?            boolean
     +--rw source-interface*   string
     +--rw server* [address]
     |  +--rw address        inet:ip-address
     |  +--rw prefer?        boolean
     |  +--rw min-stratum?   stratum-type
     +--ro state
        +--ro synchronized?      boolean
        +--ro current-stratum?   stratum-type
```

**قراءة الشجرة:** `rw` قابل للقراءة والكتابة (إعداد)، و`ro` للقراءة فقط (حالة، لأن `state` عليها `config false`). علامة `?` تعني اختيارية، و`*` تعني متعددة (قائمة أو leaf-list)، و`[address]` مفتاح القائمة. والقيمة `min-stratum` لا تقبل إلا 1 إلى 15 بسبب `typedef`، فلو أرسل Script القيمة 16 لرُفضت قبل التطبيق.

البيانات نفسها وفق هذا النموذج، بترميز JSON (كما في RESTCONF):

```json
{
  "corp-ntp:ntp": {
    "enabled": true,
    "server": [
      {"address": "192.0.2.123", "prefer": true},
      {"address": "198.51.100.123", "min-stratum": 3}
    ]
  }
}
```

وبترميز XML (كما في NETCONF):

```text
<ntp xmlns="urn:example:corp-ntp">
  <enabled>true</enabled>
  <server>
    <address>192.0.2.123</address>
    <prefer>true</prefer>
  </server>
  <server>
    <address>198.51.100.123</address>
    <min-stratum>3</min-stratum>
  </server>
</ntp>
```

لاحظ أن النموذج واحد والترميز اثنان: في JSON تُحدد الوحدة بـ Prefix الاسم `corp-ntp:`، وفي XML بمساحة الأسماء `xmlns`.

#### الأخطاء الشائعة

- **الخلط بين YANG وبروتوكول النقل:** YANG لا يُرسل شيئاً؛ NETCONF وRESTCONF هما من ينقلان البيانات.
- **الظن أن YANG صيغة ترميز** مثل JSON أو XML؛ هو وصف للبنية تُرمّز بياناته بأي منهما.
- **محاولة كتابة عقدة `config false`** (حالة أو عداد) فيرفضها الجهاز.
- **نسيان مفتاح القائمة** عند الإنشاء أو التعديل، فلا يعرف الجهاز أي مدخل تقصد.
- **افتراض أن كل نماذج IETF أو OpenConfig مدعومة كاملة** على كل منصة؛ يجب مراجعة القدرات المعلنة و`deviation`.
- **الاعتماد على نموذج Native لأتمتة متعددة المصنعين.**

#### استكشاف الأعطال

1. **معرفة النماذج المدعومة:** في NETCONF يعلن الجهاز قدراته (Capabilities) في رسالة `hello`، وفي RESTCONF تُقرأ قائمة الوحدات من مكتبة YANG على الجهاز (`ietf-yang-library`). ومستودع `YangModels/yang` على GitHub يحتوي نماذج كل إصدار.
2. **الجهاز يرفض الـ Payload:** اقرأ رسالة الخطأ، فهي تشير إلى العقدة والقيد المخالف (نوع أو مدى أو مفتاح مفقود). قارن حمولتك بشجرة `pyang -f tree` للنموذج.
3. **العقدة غير موجودة:** ربما تأتي من `augment` في وحدة أخرى، فتحتاج Prefix تلك الوحدة.
4. **على IOS XE** تأكد من أن Interface النماذج تعمل (`netconf-yang` أو `restconf`)، وأن العمليات الداخلية جاهزة؛ راجع `show platform software yang-management process`.

#### نقاط مهمة للامتحان

- YANG لغة نمذجة (RFC 6020 للإصدار 1.0 وRFC 7950 للإصدار 1.1) تصف البنية والأنواع والقيود، ولا تنقل البيانات.
- العقد: `leaf` قيمة واحدة، و`leaf-list` قائمة قيم، و`container` تجميع، و`list` مدخلات متكررة بمفتاح.
- `config false` لبيانات الحالة للقراءة فقط، و`augment` لتوسيع نموذج، و`deviation` لإعلان اختلاف التنفيذ.
- النماذج: Native (من Cisco وشاملة)، وIETF (معيارية أساسية)، وOpenConfig (موحدة بين المصنعين).
- الفوائد: بيانات منظمة، وتحقق قبل التطبيق، واتساق بين المصنعين، واستقلال عن البروتوكول والترميز، ومعاملات.
- في شجرة pyang: `rw` إعداد، و`ro` حالة، و`?` اختياري، و`*` متعدد، و`[key]` مفتاح القائمة.

#### أسئلة مراجعة

1. في شجرة pyang ظهر السطر `+--rw server* [address]`. ماذا يعني كل جزء منه؟
   <details><summary>الإجابة</summary>`rw` عقدة إعداد قابلة للكتابة، و`server` اسمها، و`*` أنها متعددة (list)، و`[address]` أن مفتاح كل مدخل هو `address` فيجب أن يكون فريداً وموجوداً.</details>
2. فريق يدير أجهزة من ثلاثة مصنعين ويريد Script واحداً لإعداد الـ Interfaces. أي عائلة نماذج يختار ولماذا؟
   <details><summary>الإجابة</summary>OpenConfig (أو IETF للأساسيات)، لأنها نماذج موحدة بين المصنعين؛ أما Native فخاص بكل مصنع ومنصة.</details>
3. ما الفرق بين YANG وNETCONF؟
   <details><summary>الإجابة</summary>YANG يصف بنية البيانات وقيودها، وNETCONF بروتوكول ينقل البيانات المطابقة لهذه النماذج (عبر SSH بترميز XML) وينفذ عمليات مثل get-config وedit-config.</details>
4. Script يحاول كتابة القيمة `current-stratum` في نموذج المثال فيرفض الجهاز. لماذا؟
   <details><summary>الإجابة</summary>لأن العقدة داخل `container state` المعرّفة `config false`، فهي بيانات حالة للقراءة فقط (`ro` في الشجرة).</details>
5. اذكر ثلاث فوائد عملية لاستخدام نموذج بيانات بدلاً من إرسال أوامر CLI عبر SSH.
   <details><summary>الإجابة</summary>منها: بيانات منظمة لا تحتاج كشط نص؛ وتحقق من الأنواع والقيود قبل التطبيق مع أخطاء واضحة؛ واستقلال عن تنسيق CLI الذي يتغير بين الإصدارات؛ وإمكانية المعاملات الكاملة مع NETCONF؛ وتوليد الأدوات والوثائق تلقائياً.</details>

#### اللابات وبنك الأسئلة

- [Lab 19-01: نماذج YANG — شجرات pyang ونماذج Native وIETF وOpenConfig ومرشحات XPath](../../../ccnp-enterprise/encor/19-yang-models/labs/encor-lab-19-01-yang-pyang-models-xpath/README.md) — المستوى المتوسط.
- [Lab 18-01: NETCONF بمكتبة ncclient وRESTCONF على IOS XE](../../../ccnp-enterprise/encor/18-netconf-and-restconf/labs/encor-lab-18-01-netconf-ncclient-restconf/README.md) — المستوى المتقدم.
- [وحدة ENCOR 19: نماذج YANG](../../../ccnp-enterprise/encor/19-yang-models/README.md) و[وحدة ENCOR 18: NETCONF وRESTCONF](../../../ccnp-enterprise/encor/18-netconf-and-restconf/README.md) للشرح الكامل بالإنجليزية.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/encor-350-401-v1.2/6.3.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).
- قسم مرتبط: [6.2 بناء ملفات JSON صالحة](#topic-6.2)، وإعداد NETCONF وRESTCONF في [فصل ضمان الشبكة](04-network-assurance.md).

<a id="topic-6.4"></a>
### 6.4 — واجهات Cisco Catalyst Center وSD-WAN Manager البرمجية (Describe APIs for Cisco Catalyst Center and SD-WAN Manager)

#### الشرح

الـ Controllers تجمع إدارة مئات الأجهزة في نقطة واحدة، وتكشف هذه الإدارة عبر APIs. بدلاً من أن يتصل سكربتك بكل جهاز عبر SSH، يطلب من الـ Controller: «أعطني قائمة الأجهزة وصحتها» أو «طبّق هذا الـ Template على هذه المواقع». والهدف 6.4 يطلب **وصف** Interfaces منصتين: **Catalyst Center** (المعروف سابقاً DNA Center) لشبكات الحرم والفروع، و**SD-WAN Manager** (المعروف سابقاً vManage) لـ Fabric Catalyst SD-WAN.

**اتجاهات الـ Interfaces حول الـ Controller:**

| الاتجاه | المعنى | مثال |
|---|---|---|
| الشمالي (Northbound) | من التطبيقات والـ Scripts إلى الـ Controller | Intent API في Catalyst Center، وREST API في SD-WAN Manager |
| الجنوبي (Southbound) | من الـ Controller إلى الأجهزة | NETCONF وSSH وSNMP وRESTCONF، وفي SD-WAN بروتوكول OMP والـ Templates عبر NETCONF |
| الشرقي والغربي (East/Westbound) | تكامل مع أنظمة أخرى وإشعارات | تكامل ITSM مثل ServiceNow، وإشعارات Webhook، وتكامل ISE وIPAM |

**أولاً: Catalyst Center**

- **Intent API (الشمالي):** REST Interface «قائمة على النية» (Intent-based): تطلب النتيجة المرغوبة، والـ Controller يتولى التفاصيل. مساراتها تبدأ بـ `/dna/intent/api/v1/...`، وتُجمع في نطاقات منها: معرفة الشبكة (المواقع والأجهزة والـ Clients والـ Topology)، وإدارة المواقع (التصميم، وإعدادات الشبكة، وإدارة صور البرمجيات SWIM، وPnP، وTemplates الإعداد)، والاتصال (Fabric SD-Access والـ Wireless)، والمهام التشغيلية (Command Runner وPath Trace والمهام والملفات والاكتشاف)، والـ Policies، وإدارة الأحداث.
- **المصادقة:** طلب `POST /dna/system/api/v1/auth/token` بمصادقة Basic يعيد `{"Token": "..."}`، ثم يُرسل الرمز في الـ Header `X-Auth-Token` مع كل طلب. للرمز عمر محدود (نحو ساعة حسب الإصدار).
- **العمليات غير المتزامنة (Asynchronous):** العمليات الطويلة (تطبيق Template، تشغيل Command Runner، اكتشاف) لا تعيد النتيجة مباشرة؛ ترد بـ `202 Accepted` ومعها `taskId`، فيستعلم الـ Script عن `GET /dna/intent/api/v1/task/{taskId}` حتى تنتهي المهمة، وقد تشير النتيجة إلى ملف يُقرأ من `/dna/intent/api/v1/file/{fileId}`.
- **الترقيم (Pagination):** بمعاملي `offset` و`limit`، وفي كثير من Interfaces Catalyst Center يبدأ `offset` من 1.
- **الإشعارات (Events/Webhooks):** يرسل Catalyst Center أحداثاً (عطل جهاز، مشكلة Assurance) إلى عنوان Webhook أو بريد أو Syslog، فتتحول الأتمتة من الاستعلام الدوري (Polling) إلى رد الفعل على الحدث.
- **Integration API وMultivendor SDK:** للتكامل مع أنظمة ITSM وIPAM، ولإضافة دعم أجهزة من مصنعين آخرين عبر Packets جنوبية.
- **الأدوات:** وثائق تفاعلية داخل المنصة (Platform ثم Developer Toolkit حسب الإصدار)، ومكتبة Python رسمية (`dnacentersdk`، ومع التسمية الجديدة `catalystcentersdk`)، ومجموعة Ansible ومزود Terraform.

**ثانياً: SD-WAN Manager**

- **REST API (الشمالي):** كل المسارات تحت `/dataservice/...`، وتغطي فئات منها: جرد الأجهزة (`/dataservice/device`)، والمراقبة والمراقبة اللحظية (مثل BFD Sessions والـ Tunnels والـ Interfaces لجهاز محدد بمعامل `deviceId`)، والإعداد (الـ Templates ومجموعات الإعداد والـ Policies)، وإدارة الشهادات، والإدارة (المستخدمون والأدوار)، وأدوات استكشاف الأعطال، وInterfaces الإحصاءات بالجملة (Bulk) للبيانات الكبيرة.
- **المصادقة:** تسجيل دخول بنموذج إلى `/j_security_check` بالحقلين `j_username` و`j_password`، فيعيد كوكي الـ Session `JSESSIONID`. ثم لعمليات الكتابة يُطلب رمز من `/dataservice/client/token` ويُرسل في الـ Header `X-XSRF-TOKEN` لحماية من تزوير الطلبات (CSRF). وتدعم الإصدارات الحديثة أساليب رموز أخرى حسب الإصدار.
- **شكل الرد:** غالباً كائن فيه `header` (وصف الأعمدة) و`data` (مصفوفة النتائج)، وأسماء الحقول بشرطات مثل `host-name` و`system-ip`.
- **الوثائق:** صفحة وثائق تفاعلية على الـ Controller نفسه (عادة تحت المسار `/apidocs`)، وSDK Packets من Cisco DevNet.

**مقارنة سريعة:**

| الجانب | Catalyst Center | SD-WAN Manager |
|---|---|---|
| Prefix المسار | `/dna/intent/api/v1/` | `/dataservice/` |
| المصادقة | رمز من `/dna/system/api/v1/auth/token` في `X-Auth-Token` | Session `JSESSIONID` من `/j_security_check` + `X-XSRF-TOKEN` للكتابة |
| غلاف الرد | `{"response": ..., "version": "..."}` | `{"header": ..., "data": [...]}` |
| العمليات الطويلة | `202` + `taskId` ثم `/task/{id}` | معرف عملية (Action/Process ID) يُتابع حالته حسب الـ Interface |
| الأحداث | Webhooks وإشعارات | Webhooks وتنبيهات |

**الذكاء الاصطناعي عبر الـ Interfaces:** يضيف Catalyst Center وSD-WAN Manager تحليلات مدعومة بالذكاء الاصطناعي، مثل خطوط الأساس الديناميكية واكتشاف الشذوذ والتنبؤ في Assurance، وتوصيات تحسين الراديو في الـ Wireless، ومساعدات بلغة طبيعية في الإصدارات الحديثة. نتائج هذه التحليلات (المشكلات Issues، ودرجات الصحة Health scores) متاحة عبر الـ APIs، فيستطيع Script أو منصة تذاكر أن يسحبها ويبني عليها إجراءً. أسماء الميزات وتوفرها تختلف حسب الإصدار والـ License، والقاعدة الثابتة: الذكاء الاصطناعي يقترح، والأتمتة المنضبطة بموافقة بشرية تنفذ.

ولتمييز المصطلحات التي يشير إليها عنوان المجال «الأتمتة والذكاء الاصطناعي»:

| النوع | ماذا يفعل | مثال في تشغيل الشبكة |
|---|---|---|
| التعلم الآلي والذكاء التنبؤي (ML / Predictive AI) | يتعلم من بيانات القياس التاريخية ليبني خطاً أساسياً ديناميكياً ويكتشف الشذوذ ويتنبأ بالمشكلة قبل وقوعها | إنذار بأن زمن الانضمام إلى الـ Wireless في موقع ما خرج عن المعتاد، بدل عتبة ثابتة يضعها المسؤول |
| الذكاء التوليدي (Generative AI) | نموذج لغوي ينشئ نصاً أو كوداً أو ملخصاً من وصف بلغة طبيعية | مساعد يجيب عن «لماذا صحة هذا الـ Switch منخفضة؟» أو يكتب مسودة Template أو Playbook |
| الذكاء الوكيلي (Agentic AI) | برنامج ذكاء اصطناعي يخطط لهدف ويستدعي الأدوات والـ Interfaces بنفسه على عدة خطوات | Agent يقرأ المشكلة من Assurance API، ويجمع الأدلة بـ Command Runner، ثم يقترح تغييراً ينتظر الموافقة |

وكلها تعتمد على الـ APIs الموصوفة في هذا القسم: البيانات تدخل إلى النماذج من القياس والـ API، والإجراءات تخرج عبر الـ API نفسها، لذلك تبقى ضوابط القسم 5.3 (أقل صلاحية، وسجل التدقيق، والموافقة البشرية على التغيير) سارية عليها بالكامل.

```mermaid
flowchart TB
    APP["سكربت Python / Ansible / ITSM"] -->|"Intent API<br/>X-Auth-Token"| CC["Catalyst Center"]
    APP -->|"/dataservice<br/>JSESSIONID + X-XSRF-TOKEN"| MGR["SD-WAN Manager"]
    CC -->|"Webhook events"| APP
    MGR -->|"Webhook alarms"| APP
    CC -->|"Southbound: SSH, NETCONF, SNMP"| CAMPUS["سويتشات ونقاط وصول ومتحكمات وايرلس"]
    MGR -->|"Southbound: NETCONF وأنفاق التحكم"| EDGE["راوترات WAN Edge"]
    MGR --- CTRL["SD-WAN Controller و Validator"]
```

#### مثال عملي

**الجزء الأول — Catalyst Center:** سير طلب جرد الأجهزة بعد الحصول على الرمز (كما في الـ Script الآمن في القسم 5.3):

```text
POST /dna/system/api/v1/auth/token          (Basic auth)      → 200 {"Token": "..."}
GET  /dna/intent/api/v1/network-device?offset=1&limit=500   (X-Auth-Token) → 200
```

جسم الرد (تمثيلي ومختصر):

```json
{
  "response": [
    {
      "hostname": "edge-sw-01.corp.example.com",
      "managementIpAddress": "10.0.99.21",
      "platformId": "C9300-24P",
      "softwareVersion": "17.9.4",
      "reachabilityStatus": "Reachable",
      "role": "ACCESS",
      "id": "3f1c0e2a-0000-4000-8000-000000000021"
    }
  ],
  "version": "1.0"
}
```

الحقل `id` هو المعرف الذي تستخدمه الطلبات التالية (مثل قراءة Interfaces هذا الجهاز أو تشغيل Command Runner عليه).

**الجزء الثاني — SD-WAN Manager:** Script يسجل الدخول ويحصل على رمز XSRF ثم يقرأ الأجهزة. اسم المستخدم من متغير بيئة، وكلمة المرور تُطلب تفاعلياً:

```python
import getpass
import os

import requests

MGR = os.environ["SDWAN_MGR_URL"]                 # مثال: https://sdwan-mgr.corp.example.com
VERIFY = os.environ.get("SDWAN_CA_BUNDLE", True)

s = requests.Session()
s.verify = VERIFY

# 1) تسجيل الدخول بنموذج: يعيد كوكي الجلسة JSESSIONID
login = s.post(
    f"{MGR}/j_security_check",
    data={"j_username": os.environ["SDWAN_USER"], "j_password": getpass.getpass("Password: ")},
    timeout=(5, 30),
)
# صفحة HTML في الرد تعني فشل الدخول حتى لو كان الرمز 200
if login.status_code != 200 or "<html" in login.text.lower():
    raise SystemExit("login failed")

# 2) رمز XSRF لعمليات الكتابة (POST/PUT/DELETE)
token = s.get(f"{MGR}/dataservice/client/token", timeout=(5, 30))
token.raise_for_status()
s.headers.update({"X-XSRF-TOKEN": token.text, "Accept": "application/json"})

# 3) قراءة قائمة الأجهزة
resp = s.get(f"{MGR}/dataservice/device", timeout=(5, 30))
resp.raise_for_status()
for dev in resp.json()["data"]:
    print(dev.get("host-name"), dev.get("system-ip"), dev.get("reachability"))
```

جسم رد `/dataservice/device` (تمثيلي ومختصر):

```json
{
  "header": {"title": "Device List"},
  "data": [
    {
      "host-name": "branch-01",
      "system-ip": "10.255.1.1",
      "device-type": "vedge",
      "reachability": "reachable",
      "site-id": "101",
      "version": "17.12.3"
    }
  ]
}
```

لاحظ الفرق في الشكل بين المنصتين: `response` وأسماء بنمط camelCase في Catalyst Center، و`data` وأسماء بشرطات في SD-WAN Manager. الـ Script الجيد يعرف غلاف كل منصة قبل أن يحلل الرد.

#### الأخطاء الشائعة

- **إرسال الرمز في Header خاطئة:** `Authorization: Bearer` بدلاً من `X-Auth-Token` في Catalyst Center.
- **نسيان رمز XSRF** في SD-WAN Manager فتفشل عمليات الكتابة مع نجاح القراءة.
- **معاملة الرد `202` كنجاح نهائي** دون متابعة `taskId`، فيظن الـ Script أن الـ Template طُبق وهو ما زال قيد التنفيذ أو فشل.
- **تجاهل الترقيم** فيقرأ الـ Script أول 500 جهاز فقط.
- **عدم تسجيل الخروج وترك Sessions مفتوحة** في SD-WAN Manager حتى تبلغ حد الـ Sessions.
- **الاعتماد على الاستعلام الدوري الكثيف** بدلاً من Webhooks، فيصطدم الـ Script بحدود المعدل.

#### استكشاف الأعطال

1. **401 من Catalyst Center:** الرمز منتهٍ أو مفقود؛ اطلب رمزاً جديداً وأعد المحاولة.
2. **SD-WAN Manager يعيد صفحة HTML بدلاً من JSON:** الـ Session غير صالحة أو تسجيل الدخول فشل؛ تحقق من بيانات الاعتماد ومن حفظ الكوكي في `Session`.
3. **مهمة Catalyst Center معلقة:** اقرأ `/task/{taskId}` وابحث عن `isError` و`failureReason` و`progress`.
4. **حقل غير موجود في الرد:** الحقول تختلف حسب الإصدار ونوع الجهاز؛ استخدم `.get()` واطبع الرد كاملاً أولاً.
5. **استخدم الوثائق التفاعلية على الـ Controller** (Developer Toolkit في Catalyst Center و`/apidocs` في SD-WAN Manager) لتجربة الطلب يدوياً ومقارنة النتيجة بسكربتك.

#### نقاط مهمة للامتحان

- Catalyst Center: Intent API شمالية تحت `/dna/intent/api/v1/`، والرمز من `/dna/system/api/v1/auth/token` في الـ Header `X-Auth-Token`.
- العمليات الطويلة في Catalyst Center ترد بـ `202` و`taskId`، وتُتابع عبر `/dna/intent/api/v1/task/{taskId}`.
- SD-WAN Manager: مسارات `/dataservice/`، ودخول عبر `j_security_check` يعطي `JSESSIONID`، و`X-XSRF-TOKEN` لعمليات الكتابة.
- الشمالي من التطبيقات إلى الـ Controller، والجنوبي من الـ Controller إلى الأجهزة، والشرقي/الغربي للتكامل والأحداث.
- غلاف الرد: `response` في Catalyst Center، و`data` في SD-WAN Manager.
- Webhooks تتيح أتمتة مبنية على الأحداث بدلاً من الاستعلام الدوري.

#### أسئلة مراجعة

1. Script أرسل طلب تطبيق Template إلى Catalyst Center فتلقى `202` مع `taskId`، ثم أعلن النجاح. ما الخطأ؟
   <details><summary>الإجابة</summary>`202` يعني أن الطلب قُبل للمعالجة فقط. يجب الاستعلام عن `/dna/intent/api/v1/task/{taskId}` حتى تنتهي المهمة والتحقق من `isError` قبل إعلان النجاح.</details>
2. ما الفرق بين الـ Northbound API والجنوبية في SD-WAN Manager؟ أعط مثالاً لكل منهما.
   <details><summary>الإجابة</summary>الشمالية تستخدمها التطبيقات والـ Scripts للتحدث مع الـ Controller (REST تحت `/dataservice`)، والجنوبية يستخدمها الـ Controller لإدارة الأجهزة (مثل NETCONF لدفع الإعداد إلى Routers WAN Edge).</details>
3. نظام تذاكر يريد فتح تذكرة تلقائياً عندما يكتشف Catalyst Center مشكلة في جهاز. هل يستعلم كل دقيقة؟
   <details><summary>الإجابة</summary>الأفضل اشتراك في إشعارات الأحداث (Webhook أو تكامل ITSM) فيرسل Catalyst Center الحدث فور حدوثه، بدلاً من الاستعلام الدوري الذي يهدر الموارد ويصطدم بحدود المعدل.</details>
4. Script SD-WAN Manager يقرأ `/dataservice/device` بنجاح، لكن أي طلب POST يفشل. ما أول ما تتحقق منه؟
   <details><summary>الإجابة</summary>وجود الـ Header `X-XSRF-TOKEN` بقيمة صحيحة من `/dataservice/client/token`، فهي مطلوبة لعمليات الكتابة.</details>
5. كيف تصل من جسم رد Catalyst Center في المثال إلى عنوان الإدارة لأول جهاز في Python؟
   <details><summary>الإجابة</summary>`data["response"][0]["managementIpAddress"]` حيث `data = resp.json()`؛ `response` مصفوفة، وأول عنصر قاموس فيه المفتاح.</details>

#### اللابات وبنك الأسئلة

- [Lab 17-01: REST Interfaces بمكتبة requests — RESTCONF وCatalyst Center (اختياري عبر DevNet Sandbox)](../../../ccnp-enterprise/encor/17-rest-apis/labs/encor-lab-17-01-restconf-requests-json/README.md) — المستوى المتوسط.
- [Lab 11-01: تصميم الطبقة السفلية والـ Policies في SD-WAN](../../../ccnp-enterprise/encor/11-sd-wan-architecture/labs/encor-lab-11-01-sdwan-underlay-and-policy-design/README.md) — المستوى المتقدم، لفهم مكونات الـ Fabric التي يديرها SD-WAN Manager.
- [وحدة ENCOR 17: REST Interfaces](../../../ccnp-enterprise/encor/17-rest-apis/README.md) و[وحدة ENCOR 11: معمارية SD-WAN](../../../ccnp-enterprise/encor/11-sd-wan-architecture/README.md) للشرح الكامل بالإنجليزية.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/encor-350-401-v1.2/6.4.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).
- للمراجعة من مستوى CCNA: [القسم 6.3.b في كتاب CCNA: الـ Northbound APIs والجنوبية](../ccna-200-301-v1.1/06-automation-and-programmability.md#topic-6.3.b) و[القسم 6.4: الذكاء الاصطناعي في تشغيل الشبكات](../ccna-200-301-v1.1/06-automation-and-programmability.md#topic-6.4).
- أقسام مرتبطة: [5.3 أمان REST Interfaces](05-security.md#topic-5.3) و[6.5 رموز الاستجابة والحمولات](#topic-6.5).

<a id="topic-6.5"></a>
### 6.5 — تفسير رموز استجابة REST والنتائج في الحمولة مع Catalyst Center وRESTCONF (Interpret REST API response codes and results in payload using Cisco Catalyst Center and RESTCONF)

#### الشرح

كل رد HTTP يحمل شيئين: **رمز الحالة (Status code)** من ثلاثة أرقام يلخص النتيجة، و**الجسم (Body/Payload)** الذي يحمل البيانات أو تفاصيل الخطأ. الـ Script الاحترافي يقرأ الاثنين: الرمز يقول «ماذا حدث»، والجسم يقول «لماذا» أو «ما النتيجة». والهدف 6.5 يطلب تفسيرهما في سياق منصتين محددتين: Catalyst Center وRESTCONF على أجهزة IOS XE.

**فئات الرموز (RFC 9110):**

| الفئة | المعنى | من المسؤول |
|---|---|---|
| 1xx | معلوماتية | نادرة في الأتمتة |
| 2xx | نجاح | — |
| 3xx | إعادة توجيه | الـ Client يتبع العنوان الجديد |
| 4xx | خطأ من الـ Client | الطلب نفسه خاطئ: عدّله قبل الإعادة |
| 5xx | خطأ من الـ Server | الطلب قد يكون صحيحاً؛ أعد المحاولة لاحقاً أو افحص الـ Server |

**الرموز التي يجب حفظها:**

| الرمز | الاسم | التفسير في السياق |
|---|---|---|
| 200 | OK | قراءة ناجحة والجسم فيه البيانات؛ أو تعديل ناجح يعيد جسماً |
| 201 | Created | أُنشئ مورد جديد (RESTCONF: POST لإنشاء، أو PUT لمورد لم يكن موجوداً) |
| 202 | Accepted | قُبل الطلب وسيُنفذ لاحقاً؛ نمط Catalyst Center للعمليات الطويلة مع `taskId` |
| 204 | No Content | نجح التغيير ولا جسم في الرد؛ رد RESTCONF المعتاد على PATCH وDELETE وعلى PUT الذي يستبدل موجوداً |
| 400 | Bad Request | Payload مشوهة أو قيمة لا تطابق النموذج |
| 401 | Unauthorized | بيانات اعتماد أو رمز غير صالح أو مفقود (المصادقة) |
| 403 | Forbidden | المصادقة نجحت لكن لا صلاحية للعملية (التفويض) |
| 404 | Not Found | المسار خاطئ أو المورد غير موجود (مثل GET لـ Interface غير موجودة) |
| 405 | Method Not Allowed | الطريقة غير مسموحة على هذا المورد |
| 409 | Conflict | تعارض مع الحالة: في RESTCONF غالباً POST لمورد موجود أصلاً (`data-exists`) |
| 415 | Unsupported Media Type | `Content-Type` غير مدعوم |
| 429 | Too Many Requests | تجاوز حد المعدل، احترم `Retry-After` |
| 500 | Internal Server Error | خطأ داخلي في الـ Server |
| 503 | Service Unavailable | الخدمة غير جاهزة أو مشغولة مؤقتاً |

**RESTCONF (RFC 8040) — ما يعيده كل فعل:**

| الطريقة | العملية | النجاح المعتاد | فشل شائع |
|---|---|---|---|
| GET | قراءة | 200 مع البيانات | 404 إن لم يوجد المورد |
| POST | إنشاء تحت الأب | 201 | 409 إن كان موجوداً |
| PUT | إنشاء أو استبدال كامل | 201 إن أُنشئ، 204 إن استُبدل | 400 إن خالف النموذج |
| PATCH | دمج وتعديل جزئي | 204 (أو 200 إن أُعيد جسم) | 404 إن لم يوجد الهدف (أو 409 مع `data-missing` حسب التنفيذ) |
| DELETE | حذف | 204 | 404 إن لم يوجد (أو 409 مع `data-missing` حسب التنفيذ) |

جسم الخطأ في RESTCONF له بنية معيارية: كائن `ietf-restconf:errors` فيه مصفوفة `error`، ولكل خطأ `error-type` (transport أو rpc أو protocol أو application) و`error-tag` (مثل `data-exists` و`invalid-value` و`malformed-message` و`access-denied`) واختيارياً `error-path` و`error-message`. والـ `error-tag` هو المفتاح الحقيقي لتشخيص المشكلة.

**Catalyst Center — شكل الحمولات:**

- **القراءة الناجحة:** `200` وجسم `{"response": [...], "version": "1.0"}`؛ النتائج داخل `response` قائمةً أو كائناً.
- **العملية غير المتزامنة:** `202` وجسم فيه `response.taskId` و`response.url`. الـ Script يقرأ `GET /dna/intent/api/v1/task/{taskId}`، ويكرر حتى يظهر `endTime`؛ ثم يفحص `isError`: إذا كان `true` فالسبب في `failureReason`، وإذا كان `false` ففي `progress` أو `data` ما يدل على النتيجة (أحياناً معرف ملف `fileId` يُقرأ منه الناتج).
- **الأخطاء:** رمز 4xx أو 5xx مع جسم يصف الخطأ؛ شكله يختلف بين نقاط النهاية والإصدارات، لكنه يحمل عادة رسالة ووصفاً.
- **رمز الحالة 200 لا يعني دائماً نجاح المهمة:** قراءة المهمة نفسها تنجح بـ 200 حتى لو كانت المهمة فشلت؛ النتيجة الحقيقية في `isError`.

```mermaid
sequenceDiagram
    participant S as السكربت
    participant CC as Catalyst Center
    S->>CC: POST /dna/intent/api/v1/network-device-poller/cli/read-request
    CC-->>S: 202 {"response": {"taskId": "a1b2..."}}
    loop حتى يظهر endTime
        S->>CC: GET /dna/intent/api/v1/task/a1b2...
        CC-->>S: 200 {"response": {"progress": "...", "isError": false}}
    end
    alt isError = true
        S->>S: اطبع failureReason وتوقف
    else isError = false
        S->>CC: GET /dna/intent/api/v1/file/{fileId}
        CC-->>S: 200 مخرجات الأوامر
    end
```

#### مثال عملي

**السيناريو الأول — RESTCONF:** Script يرسل POST لإنشاء `Loopback100` على `R1`، لكنها موجودة من تشغيل سابق. الرد:

```text
HTTP/1.1 409 Conflict
Content-Type: application/yang-data+json
```

الجسم (تمثيلي):

```json
{
  "ietf-restconf:errors": {
    "error": [
      {
        "error-type": "application",
        "error-tag": "data-exists",
        "error-path": "/ietf-interfaces:interfaces/interface[name='Loopback100']",
        "error-message": "object already exists"
      }
    ]
  }
}
```

التفسير: الرمز 409 والـ Tag `data-exists` يقولان إن الطلب صحيح نحوياً لكنه يتعارض مع الحالة. الحل الإداري: استخدام PUT (إنشاء أو استبدال، فيعيد 201 أو 204) أو PATCH للتعديل، أو تجاهل الخطأ إن كان المقصود «تأكد أنها موجودة». هذا التصميم يجعل الـ Script **متساوي الأثر (Idempotent)**: تشغيله مرتين لا يكسر شيئاً.

**السيناريو الثاني — Catalyst Center:** طلب Command Runner يعيد:

```json
{
  "response": {
    "taskId": "a1b2c3d4-0000-4000-8000-0000000000aa",
    "url": "/api/v1/task/a1b2c3d4-0000-4000-8000-0000000000aa"
  },
  "version": "1.0"
}
```

ثم قراءة المهمة تعيد `200` وهذا الجسم (تمثيلي):

```json
{
  "response": {
    "id": "a1b2c3d4-0000-4000-8000-0000000000aa",
    "isError": true,
    "failureReason": "Device 10.0.99.21 is not reachable",
    "progress": "Command runner request failed",
    "startTime": 1765872000000,
    "endTime": 1765872004000
  },
  "version": "1.0"
}
```

التفسير: رمز HTTP هو 200 لأن **قراءة المهمة** نجحت، لكن **المهمة نفسها** فشلت (`isError` = `true`) لأن الجهاز غير قابل للوصول. والطوابع الزمنية بالمللي ثانية: الفرق 4000 أي أن المهمة استغرقت 4 ثوانٍ.

**دالة تفسير موحدة** تجمع المنطقين:

```python
import json

MEANING = {
    200: "OK - read succeeded, body has data",
    201: "Created - new resource",
    202: "Accepted - async task started, poll taskId",
    204: "No Content - change applied, empty body",
    400: "Bad Request - malformed payload",
    401: "Unauthorized - missing/invalid credentials or token",
    403: "Forbidden - authenticated but not allowed",
    404: "Not Found - wrong URI or resource absent",
    409: "Conflict - resource already exists",
    415: "Unsupported Media Type - wrong Content-Type",
    429: "Too Many Requests - slow down",
    500: "Internal Server Error",
}


def explain(status: int, body: str) -> str:
    text = MEANING.get(status, "see RFC 9110")
    if not body:
        return f"{status}: {text}"
    data = json.loads(body)
    if "ietf-restconf:errors" in data:
        err = data["ietf-restconf:errors"]["error"][0]
        return f"{status}: {text} -> {err['error-tag']}: {err.get('error-message', '')}"
    if "response" in data and isinstance(data["response"], dict):
        resp = data["response"]
        if "taskId" in resp:
            return f"{status}: {text} -> task {resp['taskId']}"
        if resp.get("isError"):
            return f"{status}: task failed -> {resp.get('failureReason')}"
    return f"{status}: {text}"


if __name__ == "__main__":
    for code, path in [(409, "err.json"), (202, "task.json"), (200, "task2.json")]:
        with open(path, encoding="utf-8") as f:
            print(explain(code, f.read()))
    print(explain(204, ""))
```

المخرجات الفعلية بعد حفظ الأجسام الثلاثة أعلاه في الملفات `err.json` و`task.json` و`task2.json`:

```text
409: Conflict - resource already exists -> data-exists: object already exists
202: Accepted - async task started, poll taskId -> task a1b2c3d4-0000-4000-8000-0000000000aa
200: task failed -> Device 10.0.99.21 is not reachable
204: No Content - change applied, empty body
```

لاحظ معالجة الجسم الفارغ: رد 204 لا جسم له، ومحاولة `json.loads("")` سترفع خطأ، لذلك نتحقق أولاً.

#### الأخطاء الشائعة

- **استدعاء `resp.json()` على رد 204** فيفشل الـ Script لأن الجسم فارغ.
- **الخلط بين 401 و403:** الأول مشكلة هوية (المصادقة)، والثاني مشكلة صلاحية (التفويض).
- **اعتبار 200 عند قراءة مهمة Catalyst Center نجاحاً للمهمة** دون فحص `isError`.
- **استخدام POST في Script يُشغل مراراً** فيتلقى 409 في المرة الثانية؛ PUT أو PATCH أنسب للتكرار.
- **إعادة المحاولة على أخطاء 4xx دون تعديل الطلب**؛ إعادة المحاولة منطقية لـ 429 و503 وبعض 5xx فقط.
- **قراءة `error-message` فقط وإهمال `error-tag`** مع أن الـ Tag هو القيمة المعيارية الثابتة.

#### استكشاف الأعطال

1. **ابدأ بالرمز ثم الجسم:** اطبع `resp.status_code` و`resp.headers.get("Content-Type")` و`resp.text` عند أي فشل.
2. **404 في RESTCONF:** راجع المسار حرفياً: `/restconf/data/` ثم اسم الوحدة ثم العقدة، وأسماء الـ Interfaces التي فيها `/` تُرمّز (`GigabitEthernet1%2F0%2F1`).
3. **400 مع `invalid-value`:** القيمة لا تطابق نوع YANG (نص بدل رقم، أو خارج المدى).
4. **415:** الـ Header `Content-Type` يجب أن تكون `application/yang-data+json` في RESTCONF.
5. **مهمة Catalyst Center لا تنتهي:** تحقق من `progress` واستخدم Timeout قصوى في Loop الاستعلام حتى لا يعلق الـ Script.
6. **5xx متكرر:** راجع حالة الخدمة على الجهاز أو الـ Controller (على IOS XE: `show platform software yang-management process`).

#### نقاط مهمة للامتحان

- 2xx نجاح، و4xx خطأ الـ Client، و5xx خطأ الـ Server.
- 200 قراءة ناجحة مع بيانات، و201 إنشاء، و202 قبول لمهمة غير متزامنة، و204 نجاح بلا جسم.
- 401 مصادقة فاشلة، و403 لا صلاحية، و404 غير موجود، و409 تعارض (مورد موجود)، و415 نوع وسائط خاطئ، و429 تجاوز المعدل.
- RESTCONF: POST ينشئ (201 أو 409)، وPUT ينشئ أو يستبدل (201 أو 204)، وPATCH وDELETE يعيدان 204 عادة.
- جسم أخطاء RESTCONF: `ietf-restconf:errors` → `error` → `error-type` و`error-tag` و`error-message`.
- Catalyst Center: `response` غلاف النتائج، و`202` + `taskId` للمهام، والنتيجة النهائية في `isError` و`failureReason`.

#### أسئلة مراجعة

1. أرسلت PUT لإنشاء Loopback Interface غير موجودة عبر RESTCONF. ما الرمز المتوقع؟ وماذا لو أعدت الطلب نفسه؟
   <details><summary>الإجابة</summary>201 Created في المرة الأولى، ثم 204 No Content في الثانية لأن PUT يستبدل المورد الموجود بالمحتوى نفسه (عملية متساوية الأثر).</details>
2. Script يتلقى 403 من Catalyst Center رغم أن الرمز صالح وحديث. ما التفسير؟
   <details><summary>الإجابة</summary>المصادقة نجحت لكن الدور المرتبط بالحساب لا يملك صلاحية هذه العملية (مثلاً حساب قراءة فقط يحاول التعديل). الحل تعديل الدور وفق مبدأ أقل صلاحية.</details>
3. رد RESTCONF هو 400 والجسم يحتوي `"error-tag": "invalid-value"` على العقدة `mtu`. ما الذي تراجعه؟
   <details><summary>الإجابة</summary>قيمة `mtu` في الـ Payload: ربما أُرسلت نصاً بدل رقم، أو خارج المدى المسموح في نموذج YANG.</details>
4. Script يستدعي `resp.json()` بعد DELETE ناجح فينهار. لماذا؟
   <details><summary>الإجابة</summary>لأن DELETE الناجح في RESTCONF يعيد 204 No Content بجسم فارغ، وتحليل نص فارغ كـ JSON يرفع خطأ. يجب فحص الرمز أو وجود الجسم قبل التحليل.</details>
5. قراءة مهمة Catalyst Center أعادت 200 والحقل `isError` قيمته `true`. هل نجحت العملية؟
   <details><summary>الإجابة</summary>لا. 200 يعني أن قراءة حالة المهمة نجحت، أما المهمة نفسها ففشلت، والسبب في `failureReason`.</details>

#### اللابات وبنك الأسئلة

- [Lab 17-01: REST Interfaces بمكتبة requests — عمليات RESTCONF وتحليل JSON](../../../ccnp-enterprise/encor/17-rest-apis/labs/encor-lab-17-01-restconf-requests-json/README.md) — المستوى المتوسط، ويتدرب على الرموز 200 و201 و204 و400 و401 و404 و409 و415.
- [Lab 18-01: NETCONF بمكتبة ncclient وRESTCONF على IOS XE](../../../ccnp-enterprise/encor/18-netconf-and-restconf/labs/encor-lab-18-01-netconf-ncclient-restconf/README.md) — المستوى المتقدم.
- [وحدة ENCOR 17: REST Interfaces](../../../ccnp-enterprise/encor/17-rest-apis/README.md) للشرح الكامل بالإنجليزية.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/encor-350-401-v1.2/6.5.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).
- أقسام مرتبطة: [6.4 Interfaces الـ Controllers](#topic-6.4) و[5.3 أمان REST Interfaces](05-security.md#topic-5.3).

<a id="topic-6.6"></a>
### 6.6 — بناء تطبيق EEM لأتمتة الإعداد أو استكشاف الأعطال أو جمع البيانات (Construct an EEM applet to automate configuration, troubleshooting, or data collection)

#### الشرح

**مدير الأحداث المدمج (Embedded Event Manager – EEM)** محرك أتمتة يعمل **داخل** نظام Cisco IOS و IOS XE نفسه، دون Server خارجي ولا Script على حاسوب. يراقب الجهاز حدثاً معيناً، وعندما يقع ينفذ سلسلة إجراءات. قيمته الكبرى أنه يعمل في اللحظة نفسها وفي المكان نفسه: يجمع الأدلة عند وقوع العطل، قبل أن تختفي، ويعمل حتى لو انقطع الاتصال بنظام الإدارة. والهدف 6.6 يطلب **بناء** تطبيق (Applet) لأحد ثلاثة أغراض: أتمتة الإعداد، أو استكشاف الأعطال، أو جمع البيانات.

**المكونات الثلاثة:**

1. **كاشفات الأحداث (Event detectors):** تراقب مصدراً وتعلن الحدث. الأشهر:

| الكاشف | الصيغة | مثال استخدام |
|---|---|---|
| Syslog | `event syslog pattern "<regex>"` (مع `occurs` و`period` اختيارياً) | تعطل OSPF Neighbor أو BGP، Interface تسقط |
| Timer | `event timer cron cron-entry "<min hour day month weekday>"`، أو `watchdog time <sec>` (دوري)، أو `countdown time <sec>` (مرة واحدة)، أو `absolute` | Backup ليلي، جمع إحصاءات دوري |
| CLI | `event cli pattern "<regex>" sync yes/no ...` | منع أمر خطير، أو التفاعل عند كتابة أمر |
| Track | `event track <n> state up/down` | تغير حالة كائن تتبع (IP SLA، Interface، مسار) |
| Interface | `event interface name <if> parameter <counter> ...` | تجاوز عداد أخطاء حداً |
| SNMP | `event snmp oid <oid> ...` | قيمة OID تتجاوز عتبة (مثل استهلاك المعالج) |
| None | `event none` | تشغيل يدوي بالأمر `event manager run <name>` |

ومن الكاشفات الأخرى حسب الإصدار: `routing` وIP SLA وOIR وغيرها.

2. **الإجراءات (Actions):** خطوات مرقمة بتسميات (Labels) مثل `1.0` و`2.0`. أهمها:
   - `action <label> cli command "<command>"`: ينفذ أمراً في CLI Session خاصة بالتطبيق. أول أمر عادة `enable` ليدخل الوضع المميز، ولأوامر الإعداد `configure terminal` ثم الأوامر ثم `end`.
   - `action <label> syslog priority <level> msg "<text>"`: يكتب رسالة في السجل.
   - `action <label> mail server ... to ... from ... subject ... body ...`: يرسل بريداً.
   - `action <label> set <var> <value>`، و`if`/`else`/`end`، و`foreach`، و`wait <sec>`، و`puts`، و`regexp`، و`counter`، و`reload`.
   - **المتغيرات المدمجة:** مثل `$_syslog_msg` (نص الرسالة التي أطلقت الحدث)، و`$_cli_result` (مخرجات آخر أمر CLI)، و`$_event_pub_sec` (وقت الحدث بالثواني).

3. **الـ Server (EEM server):** يربط الأحداث بالـ Policies المسجلة ويشغلها. وإلى جانب التطبيقات (Applets) المكتوبة في الإعداد، توجد **Policies Tcl** للمنطق المعقد، تُخزن ملفات وتُسجل بالأمر `event manager policy`.

**قواعد مهمة عند البناء:**

- **ترتيب الإجراءات بالترتيب الأبجدي للتسمية كنص**، لا كرقم. لذلك `10.0` تأتي قبل `2.0`. الحل: تسميات بطول ثابت مثل `010` و`020`، أو البقاء ضمن `1.0` إلى `9.9`.
- **مدة التشغيل القصوى (maxrun)** الافتراضية 20 ثانية؛ إذا كان التطبيق يجمع مخرجات كثيرة يُرفع الحد بالخيار `maxrun` في سطر الحدث.
- **مع تفويض الأوامر عبر AAA** يجب تحديد مستخدم لـ EEM Sessions بالأمر `event manager session cli username <user>`، وإلا رُفضت الأوامر.
- **المطابقة بالتعابير النمطية (Regex):** النمط يجب أن يطابق نص الرسالة الفعلي في `show logging`، مع الانتباه للمحارف الخاصة.
- **`sync yes` في كاشف CLI:** ينفذ التطبيق قبل الأمر، وقيمة `_exit_status` تحدد هل يُنفذ الأمر الأصلي (`1`) أم يُلغى (`0`). و`sync no` مع `skip yes` يلغي الأمر ويشغل التطبيق بالتوازي.
- **تجنب الـ Loops:** تطبيق يكتب رسالة syslog تطابق نمطه نفسه سيستدعي نفسه بلا نهاية.

```mermaid
flowchart LR
    SRC["مصادر الأحداث<br/>syslog، timer، cli، track، interface، snmp"] --> ED["كاشفات الأحداث"]
    ED --> SRV["EEM server"]
    SRV --> AP["Applet: أفعال مرتبة بالتسمية"]
    SRV --> TCL["سياسة Tcl"]
    AP --> A1["cli command"]
    AP --> A2["syslog / mail"]
    AP --> A3["set / if / wait"]
    A1 --> OUT["ملف في flash، تغيير إعداد، أدلة"]
```

#### مثال عملي

**التطبيق الأول — جمع البيانات واستكشاف الأعطال:** عند سقوط OSPF Neighbor، اجمع الأدلة فوراً في ملف، ثم اكتب رسالة واضحة.

```text
event manager applet OSPF-DOWN-EVIDENCE
 event syslog pattern "%OSPF-5-ADJCHG:.*FULL to DOWN" maxrun 60
 action 1.0 cli command "enable"
 action 2.0 cli command "show clock | append flash:ospf-evidence.txt"
 action 2.1 cli command "show ip ospf neighbor | append flash:ospf-evidence.txt"
 action 2.2 cli command "show ip ospf interface brief | append flash:ospf-evidence.txt"
 action 2.3 cli command "show ip route ospf | append flash:ospf-evidence.txt"
 action 3.0 syslog priority warnings msg "EEM evidence saved to flash:ospf-evidence.txt after: $_syslog_msg"
```

لاحظ أن الرسالة في الإجراء 3.0 لا تحتوي `%OSPF-5-ADJCHG` فلا تُطلق التطبيق مرة أخرى.

**التطبيق الثاني — أتمتة الإعداد:** عندما يفشل كائن التتبع 10 (IP SLA يراقب الوصول عبر المزود الأساسي)، فعّل Interface احتياطية مغلقة عادة، وعند عودته أغلقها.

```text
event manager applet ISP1-DOWN
 event track 10 state down
 action 1.0 cli command "enable"
 action 2.0 cli command "configure terminal"
 action 2.1 cli command "interface GigabitEthernet0/0/3"
 action 2.2 cli command "no shutdown"
 action 2.3 cli command "end"
 action 3.0 syslog priority critical msg "EEM: ISP1 lost, backup link Gi0/0/3 enabled"
event manager applet ISP1-UP
 event track 10 state up
 action 1.0 cli command "enable"
 action 2.0 cli command "configure terminal"
 action 2.1 cli command "interface GigabitEthernet0/0/3"
 action 2.2 cli command "shutdown"
 action 2.3 cli command "end"
 action 3.0 syslog priority notifications msg "EEM: ISP1 restored, backup link Gi0/0/3 shut"
```

**التطبيق الثالث — الحماية والتوثيق:** منع `write erase` من الـ Sessions التفاعلية، ونسخ الإعداد ليلياً بملف يحمل وقت الحدث.

```text
event manager applet BLOCK-WRITE-ERASE
 event cli pattern "^(write erase|erase startup-config)" sync yes
 action 1.0 syslog priority alerts msg "EEM blocked: $_cli_msg"
 action 2.0 set _exit_status "0"
event manager applet NIGHTLY-BACKUP
 event timer cron cron-entry "30 1 * * *"
 action 1.0 cli command "enable"
 action 2.0 cli command "show running-config | redirect flash:backup-$_event_pub_sec.cfg"
 action 3.0 syslog priority informational msg "EEM nightly backup written"
```

`30 1 * * *` تعني الساعة 01:30 كل يوم (دقيقة ساعة يوم-الشهر شهر يوم-الأسبوع). التحقق (مخرجات تمثيلية مختصرة):

```text
R1# show event manager policy registered
No.  Class     Type    Event Type          Trap  Time Registered           Name
1    applet    user    syslog              Off   Wed Dec 16 09:10:02 2026  OSPF-DOWN-EVIDENCE
2    applet    user    track               Off   Wed Dec 16 09:10:02 2026  ISP1-DOWN
...
R1# show event manager history events
No.  Job Id Proc Status   Time of Event             Event Type   Name
1    12     Actv success  Wed Dec 16 09:42:17 2026  syslog       applet: OSPF-DOWN-EVIDENCE
```

#### الأخطاء الشائعة

- **تسميات إجراءات مثل `1` و`2` و`10`** فيُنفذ `10` قبل `2` لأن الترتيب نصي.
- **نسيان `enable`** فتفشل أوامر الوضع المميز، أو نسيان `configure terminal` قبل أوامر الإعداد.
- **نمط syslog لا يطابق النص الحقيقي** (مسافة زائدة، أو اختلاف الصيغة بين الإصدارات).
- **رسالة EEM تطابق نمط الحدث نفسه** فتنشأ Loop لا تنتهي.
- **تجاوز `maxrun` الافتراضي (20 ثانية)** عند جمع مخرجات كثيرة فيُقطع التطبيق في منتصفه.
- **تفويض أوامر AAA مفعل دون `event manager session cli username`** فتُرفض أوامر التطبيق.
- **الاعتماد على الملفات دون متابعة مساحة flash** فتمتلئ مع الوقت.

#### استكشاف الأعطال

1. `show event manager policy registered` يؤكد تسجيل التطبيق ونوع حدثه.
2. `show event manager history events` يبين هل أُطلق الحدث ومتى وبأي نتيجة؛ إذا لم يظهر شيء فالمشكلة في الكاشف لا في الإجراءات.
3. `debug event manager action cli` يعرض كل أمر ينفذه التطبيق ومخرجاته، فيكشف أمراً فاشلاً أو مرفوضاً (في المختبر أو بحذر).
4. اختبر الإجراءات بمعزل عن الحدث: انسخها إلى تطبيق مؤقت بحدث `event none` وشغله بـ `event manager run <name>`.
5. قارن نمط التعبير النمطي بنص الرسالة في `show logging` حرفاً بحرف.
6. `show event manager version` يعرض إصدار EEM والكاشفات المدعومة على المنصة.

#### نقاط مهمة للامتحان

- التطبيق = حدث واحد (`event ...`) + إجراءات مرتبة (`action <label> ...`).
- الكاشفات الأشهر: syslog وtimer (cron وwatchdog وcountdown) وcli وtrack وinterface وsnmp وnone.
- الإجراءات مرتبة بالتسمية ترتيباً نصياً؛ `action 1.0 cli command "enable"` بداية معتادة.
- `$_syslog_msg` و`$_cli_msg` و`$_cli_result` متغيرات مدمجة مفيدة.
- `sync yes` في كاشف CLI مع `_exit_status 0` يمنع تنفيذ الأمر الأصلي.
- `maxrun` الافتراضي 20 ثانية، و`event manager session cli username` مطلوب مع تفويض أوامر AAA.

#### أسئلة مراجعة

1. تطبيق EEM فيه الإجراءات `1.0` و`2.0` و`10.0`. بأي ترتيب تُنفذ؟
   <details><summary>الإجابة</summary>`1.0` ثم `10.0` ثم `2.0`، لأن التسميات تُرتب كنصوص لا كأرقام؛ "10.0" تأتي أبجدياً قبل "2.0".</details>
2. اكتب سطر الحدث لتطبيق يعمل كل خمس دقائق دورياً.
   <details><summary>الإجابة</summary>`event timer watchdog time 300`، لأن watchdog مؤقت دوري يعيد الإطلاق كل 300 ثانية، بخلاف `countdown` الذي يعمل مرة واحدة.</details>
3. تطبيق يُطلق عند رسالة `%LINEPROTO-5-UPDOWN` ويكتب رسالة syslog تبدأ بـ `%LINEPROTO-5-UPDOWN: EEM handled`. ما المشكلة؟
   <details><summary>الإجابة</summary>رسالة التطبيق تطابق نمط حدثه نفسه، فيُطلق نفسه في Loop متكررة. يجب أن تكون رسالة الإجراء مختلفة عن النمط.</details>
4. تطبيق مسجل لكن `show event manager history events` لا يُظهر أي تشغيل رغم ظهور الرسالة المقصودة في السجل. أين المشكلة؟
   <details><summary>الإجابة</summary>في الكاشف: التعبير النمطي لا يطابق نص الرسالة الفعلي (اختلاف حرف أو مسافة أو صيغة)، فلا يُعلن الحدث أصلاً.</details>
5. على Router مفعل عليه `aaa authorization commands 15`، يُطلق التطبيق لكن أوامره تفشل. ما الحل؟
   <details><summary>الإجابة</summary>تحديد مستخدم لـ EEM Sessions بالأمر `event manager session cli username <user>` وتفويض هذا المستخدم على AAA Server لتنفيذ الأوامر المطلوبة.</details>

#### اللابات وبنك الأسئلة

- [Lab 15-01: إدارة إعدادات IOS Routers بأداة Ansible](../../../ccnp-enterprise/encor/15-infrastructure-automation/labs/encor-lab-15-01-ansible-config-management/README.md) — المستوى المتوسط، ويتضمن جزءاً عن تطبيقات EEM.
- [وحدة ENCOR 15: أتمتة البنية التحتية وEEM](../../../ccnp-enterprise/encor/15-infrastructure-automation/README.md) للشرح الكامل بالإنجليزية.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/encor-350-401-v1.2/6.6.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).
- قسم مرتبط: IP SLA وكائنات التتبع التي يستخدمها التطبيق الثاني في [فصل ضمان الشبكة](04-network-assurance.md).

<a id="topic-6.7"></a>
### 6.7 — مقارنة أدوات التنسيق ذات الوكيل والخالية منه (Compare agent vs. agentless orchestration tools)

#### الشرح

**إدارة الإعدادات والتنسيق (Configuration management and orchestration):** بدلاً من ضبط كل جهاز يدوياً، تُكتب الحالة المرغوبة مرة واحدة في ملفات نصية تُحفظ في Git (البنية التحتية ككود – Infrastructure as Code)، وتتولى أداة متخصصة تطبيقها على عشرات أو آلاف الأجهزة وضمان بقائها متطابقة، واكتشاف **الانحراف (Configuration drift)** وإصلاحه. والسؤال المعماري الأول عند اختيار الأداة: هل تحتاج **برنامجاً Agent** مثبتاً على كل جهاز مُدار، أم تعمل **بلا Agent (Agentless)** عبر بروتوكولات موجودة أصلاً مثل SSH وNETCONF وHTTPS؟

**الأداة ذات الـ Agent (Agent-based):** برنامج يعمل باستمرار على العقدة المدارة، ويتصل بـ Server مركزي (Master/Server) دورياً. النموذج الشائع **السحب (Pull)**: الـ Agent يسأل الـ Server «ما حالتي المرغوبة؟» ثم يطبقها محلياً ويبلغ بالنتيجة.

- **المزايا:** فرض مستمر للحالة حتى لو انقطع الاتصال بالمسؤول؛ قابلية توسع عالية لأن العمل يتوزع على العقد؛ جمع معلومات غنية عن العقدة (Facts)؛ مناسب للـ Servers.
- **العيوب:** يجب تثبيت الـ Agent وتحديثه وتأمينه على كل عقدة؛ يحتاج بنية مركزية (Server وشهادات)؛ و**معظم أجهزة الشبكة لا تسمح بتثبيت Agents**، فتُدار عبر Agent وسيط (Proxy) يتحدث مع الجهاز بـ SSH أو API.

**الأداة الخالية من الـ Agent (Agentless):** لا شيء يُثبت على الجهاز. عقدة تحكم (Control node) تتصل بالأجهزة عند التنفيذ عبر SSH أو NETCONF أو REST، وتدفع (Push) التغييرات.

- **المزايا:** بدء سريع وبنية بسيطة؛ مثالية لأجهزة الشبكة لأنها تدعم SSH وNETCONF وRESTCONF أصلاً؛ لا برمجيات إضافية تُصان على الأجهزة.
- **العيوب:** لا فرض مستمر تلقائياً إلا بجدولة التشغيل؛ عقدة التحكم تتحمل الحمل وتحتاج وصولاً شبكياً إلى كل جهاز؛ تخزين بيانات الاعتماد على عقدة التحكم يتطلب عناية (Vault أو متغيرات بيئة).

**الأدوات الرئيسية:**

| الأداة | الـ Agent | النموذج | اللغة / الصيغة | النقل والـ Ports | ملاحظات |
|---|---|---|---|---|---|
| Ansible | بلا Agent | دفع (Push) | Playbooks بصيغة YAML مع Templates Jinja2، ووحداتها مكتوبة بـ Python | SSH (Port 22)، وNETCONF، وHTTPS API | الأكثر انتشاراً في الشبكات؛ اتصالات الشبكة `network_cli` و`netconf` و`httpapi`؛ مجموعات `cisco.ios` و`cisco.nxos` و`cisco.dnac`/Catalyst Center |
| Puppet | بـ Agent | سحب (Pull) | Manifests بلغة Puppet التصريحية (مبنية على Ruby) | الـ Agent يتصل بـ Puppet Server عبر HTTPS (Port 8140 افتراضياً) | للأجهزة الشبكية: إدارة عبر Agent وسيط (`puppet device`)؛ وتوجد أداة Bolt للتنفيذ بلا Agent |
| Chef | بـ Agent | سحب (Pull) | Recipes وCookbooks بلغة Ruby | Chef Infra Client يتصل بـ Chef Infra Server عبر HTTPS | محطة العمل (Workstation) وأداة `knife` لإدارة المحتوى |
| SaltStack (Salt) | بـ Agent في الأصل (Minion) | دفع سريع قائم على الأحداث، ويدعم السحب | ملفات حالة SLS بصيغة YAML مع Jinja2، وبايثون | الـ Master يتواصل مع Minions عبر ZeroMQ على الـ Ports الاثنين 4505 و4506 | `salt-ssh` للعمل بلا Agent، و**Proxy minion** لإدارة أجهزة الشبكة |
| Terraform | بلا Agent | تصريحي عبر APIs | HCL | HTTPS إلى APIs الخاصة بالمزود | يحتفظ بملف حالة (State)، ودورة `plan` ثم `apply`؛ مزودات لـ IOS XE وCatalyst Center وSD-WAN؛ أقوى في التوفير (Provisioning) منه في الإعداد اليومي |

**تصريحي أم إجرائي (Declarative vs Procedural):** Puppet وTerraform تصريحيان: تصف الحالة النهائية والأداة تحسب الخطوات. Ansible يُنفذ المهام بالترتيب المكتوب (إجرائي في التدفق)، لكن وحداته الجيدة **متساوية الأثر (Idempotent)**: التشغيل الثاني لا يغير شيئاً إذا كانت الحالة مطابقة، فيظهر `changed: false`.

**أين يدخل الذكاء الاصطناعي؟** أدوات الذكاء الاصطناعي التوليدي (GenAI) تستطيع اليوم كتابة مسودة Playbook أو Template أو شرح مخرجات معقدة، والتحليلات التنبؤية في الـ Controllers تقترح إجراءات. والمفهوم الأحدث «الـ AI agent» برنامج يستدعي الـ Interfaces بنفسه لتحقيق هدف؛ وهذا **لا علاقة له** بمصطلح «الـ Agent» في هذا الهدف الذي يعني برنامجاً مثبتاً على الجهاز المدار. والقاعدة المهنية: كل ما يولده الذكاء الاصطناعي يمر بالمراجعة البشرية والتحقق الآلي (`--syntax-check` و`--check --diff` وبيئة اختبار) والتحكم في الصلاحيات، تماماً مثل كود أي مهندس جديد.

```mermaid
flowchart TB
    subgraph PULL["بوكيل — سحب (Puppet، Chef)"]
        S1["Server / Master"]
        A1["Agent على العقدة 1"] -->|"كل فترة: ما حالتي؟"| S1
        A2["Agent على العقدة 2"] -->|"HTTPS"| S1
        S1 -->|"Catalog / Recipes"| A1
    end
    subgraph PUSH["بلا وكيل — دفع (Ansible)"]
        C["Control node<br/>Playbook + Inventory"] -->|"SSH / NETCONF / HTTPS"| R1["Router 1"]
        C -->|"SSH / NETCONF / HTTPS"| R2["Router 2"]
    end
```

#### مثال عملي

**الجزء الأول — Ansible بلا Agent لفرض خط أساس NTP والسجل على اثنين من الـ Routers.** ملف المخزون `inventory/hosts.yml`، وبيانات الاعتماد تُقرأ من متغيرات البيئة لا من الملف:

```yaml
all:
  children:
    ios_routers:
      hosts:
        r1:
          ansible_host: 10.0.99.11
        r2:
          ansible_host: 10.0.99.12
      vars:
        ansible_connection: ansible.netcommon.network_cli
        ansible_network_os: cisco.ios.ios
        ansible_user: "{{ lookup('ansible.builtin.env', 'IOS_USER') }}"
        ansible_password: "{{ lookup('ansible.builtin.env', 'IOS_PASSWORD') }}"
        ansible_become: true
        ansible_become_method: enable
```

ملف التشغيل `ntp.yml`:

```yaml
---
- name: Enforce NTP and logging baseline on IOS XE routers
  hosts: ios_routers
  gather_facts: false

  tasks:
    - name: Configure NTP servers and syslog host
      cisco.ios.ios_config:
        lines:
          - ntp server 192.0.2.123
          - ntp server 198.51.100.123
          - logging host 10.0.200.50
          - logging trap informational
        save_when: modified

    - name: Verify NTP associations
      cisco.ios.ios_command:
        commands: show ntp associations
      register: ntp_out

    - name: Show result
      ansible.builtin.debug:
        var: ntp_out.stdout_lines[0]
```

خطوات التشغيل الآمن:

```text
$ export IOS_USER=netadmin
$ read -rs IOS_PASSWORD && export IOS_PASSWORD
$ ansible-playbook -i inventory/hosts.yml ntp.yml --syntax-check
playbook: ntp.yml
$ ansible-playbook -i inventory/hosts.yml ntp.yml --check --diff
$ ansible-playbook -i inventory/hosts.yml ntp.yml
```

فحص `--syntax-check` نُفذ فعلاً على هذين الملفين أثناء إعداد الكتاب وأعاد `playbook: ntp.yml`، أما خطوتا `--check --diff` والتطبيق فتحتاجان أجهزة حية. في التشغيل الحقيقي يظهر في الخلاصة `changed=1` لكل Router في المرة الأولى، و`changed=0` في المرة الثانية لأن `ios_config` يقارن الأسطر بالإعداد الحالي ولا يرسل إلا الناقص، وهذا هو تساوي الأثر. ولا يوجد أي برنامج مثبت على الـ Routers الاثنين: يكفي SSH وحساب بصلاحية مناسبة.

**الجزء الثاني — اختيار الأداة لسيناريوهات مختلفة:**

| السيناريو | الاختيار المقترح | السبب |
|---|---|---|
| 300 Router وSwitch IOS XE، والفريق جديد على الأتمتة | Ansible | بلا Agent، وSSH متاح أصلاً، وYAML سهل التعلم |
| 2000 Linux Server يجب أن تبقى إعداداتها مطابقة باستمرار | Puppet أو Chef | الـ Agent يفرض الحالة كل فترة ويصحح الانحراف تلقائياً |
| آلاف العقد مع حاجة لرد فعل لحظي على الأحداث | Salt | ناقل أحداث سريع عبر ZeroMQ، ودعم Proxy minion للشبكات |
| إنشاء شبكات افتراضية في السحابة وربطها بمواقع SD-WAN | Terraform | توفير تصريحي عبر APIs مع ملف حالة وخطة قبل التطبيق |

#### الأخطاء الشائعة

- **الظن أن Ansible يحتاج Agent أو Python على الـ Router:** مع `network_cli` تعمل الوحدات على عقدة التحكم وترسل أوامر CLI عبر SSH.
- **الخلط بين اتجاه Puppet وAnsible:** Puppet سحب بـ Agent، وAnsible دفع بلا Agent.
- **وضع كلمات المرور في ملف المخزون** أو في Git بدلاً من Ansible Vault أو متغيرات البيئة.
- **كتابة مهام غير متساوية الأثر** (مثل إرسال أوامر خام في كل تشغيل) فتظهر `changed` دائماً ولا يُعرف الانحراف الحقيقي.
- **تشغيل مباشر على كل الأجهزة** دون `--check --diff` ودون نشر تدريجي (`serial` أو `--limit`).
- **الخلط بين «AI agent» و«agent» في أدوات الإعداد.**

#### استكشاف الأعطال

1. **`--syntax-check` أولاً:** يكشف أخطاء YAML وأسماء الوحدات دون الاتصال بالأجهزة؛ و`yamllint` يكشف الإزاحة الخاطئة.
2. **فشل الاتصال (Ansible):** شغّل بـ `-vvv` لرؤية تفاصيل SSH؛ تأكد من تصدير متغيرات البيئة ومن مفتاح الـ Host في `known_hosts` بدلاً من تعطيل التحقق.
3. **أخطاء الصلاحية:** المستخدم ليس بالمستوى 15 ولا يوجد `ansible_become: true` مع `become_method: enable`.
4. **المهمة تُظهر `changed` دائماً:** الأسطر لا تطابق صيغة IOS المخزنة (اختصار أوامر، أو صيغة مختلفة)، فيرى `ios_config` فرقاً في كل مرة.
5. **أداة بـ Agent لا تطبق التغيير:** تحقق من أن الـ Agent يعمل ويصل إلى الـ Server (الشهادات والـ Port)، ومن سجل آخر تشغيل على العقدة.

#### نقاط مهمة للامتحان

- Ansible: بلا Agent، دفع، YAML، عبر SSH/NETCONF/HTTPS، وعقدة تحكم واحدة.
- Puppet: بـ Agent، سحب، Manifests بلغة تصريحية مبنية على Ruby، وServer Puppet على 8140.
- Chef: بـ Agent، سحب، Recipes وCookbooks بلغة Ruby.
- SaltStack: Master وMinions عبر ZeroMQ (4505 و4506)، ودعم `salt-ssh` بلا Agent وProxy minion للشبكات.
- Terraform: بلا Agent، تصريحي بلغة HCL، مع ملف حالة و`plan`/`apply`.
- أجهزة الشبكة لا تستضيف Agents عادة، فالأدوات بلا Agent أو بـ Agent وسيط هي الأنسب لها.

#### أسئلة مراجعة

1. مؤسسة تريد أداة تصحح أي تعديل يدوي على إعدادات 1500 Server خلال دقائق دون تدخل المسؤول. هل الأداة ذات الـ Agent أم الخالية منه أنسب؟
   <details><summary>الإجابة</summary>ذات الـ Agent بنموذج السحب (Puppet أو Chef)، لأن الـ Agent على كل Server يتحقق دورياً من الحالة المرغوبة ويصحح الانحراف تلقائياً. ويمكن تحقيق نتيجة قريبة بأداة بلا Agent مع جدولة، لكن الفرض المستمر طبيعي في نموذج الـ Agent.</details>
2. لماذا يُعد Ansible مناسباً لإدارة Cisco Routers دون تعديل عليها؟
   <details><summary>الإجابة</summary>لأنه بلا Agent ويتصل عبر SSH أو NETCONF أو HTTPS الموجودة أصلاً على الـ Router، وتعمل وحداته على عقدة التحكم، فلا يحتاج تثبيت أي برنامج على الجهاز.</details>
3. ما معنى أن تكون مهمة Ansible متساوية الأثر، وكيف تتحقق منها؟
   <details><summary>الإجابة</summary>أن تشغيلها مرة ثانية على جهاز مطابق لا يغير شيئاً. تتحقق بتشغيل الـ Playbook مرتين: الثانية يجب أن تُظهر `changed=0`، أو بـ `--check --diff` الذي لا يُظهر فروقاً.</details>
4. كيف يدير SaltStack Switch لا يمكن تثبيت Minion عليه؟
   <details><summary>الإجابة</summary>عبر Proxy minion: عملية Minion تعمل على Server آخر وتتحدث مع الـ Switch عبر SSH أو API نيابة عنه، أو عبر `salt-ssh` بلا Agent.</details>
5. زميل يقول: «سنستخدم AI agent لأتمتة الشبكة، إذن الأداة ذات Agent». ما الخطأ في هذا الاستنتاج؟
   <details><summary>الإجابة</summary>«الـ Agent» في أدوات إدارة الإعدادات برنامج مثبت على الجهاز المدار، أما «AI agent» فبرنامج ذكاء اصطناعي يستدعي الـ Interfaces لتحقيق هدف، وقد يستخدم أداة بلا Agent مثل Ansible أو Interfaces الـ Controller. المصطلحان مختلفان تماماً.</details>

#### اللابات وبنك الأسئلة

- [Lab 15-01: إدارة إعدادات IOS Routers بأداة Ansible](../../../ccnp-enterprise/encor/15-infrastructure-automation/labs/encor-lab-15-01-ansible-config-management/README.md) — المستوى المتوسط، وهو أقرب Lab لهذا الموضوع (Ansible بلا Agent).
- [وحدة ENCOR 15: أتمتة البنية التحتية وإدارة الإعدادات](../../../ccnp-enterprise/encor/15-infrastructure-automation/README.md) للشرح الكامل بالإنجليزية، بما في ذلك مقارنة Puppet وChef وSalt.
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/encor-350-401-v1.2/6.7.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).
- للمراجعة من مستوى CCNA: [القسم 6.6 في كتاب CCNA: Ansible وTerraform](../ccna-200-301-v1.1/06-automation-and-programmability.md#topic-6.6) و[القسم 6.4: الذكاء الاصطناعي في تشغيل الشبكات](../ccna-200-301-v1.1/06-automation-and-programmability.md#topic-6.4).
