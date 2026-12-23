## الفصل 2 — الافتراضية (Virtualization)

الافتراضية في ENCOR ثلاث طبقات مختلفة يجب ألا تخلط بينها. الأولى **افتراضية الأجهزة**: تشغيل عدة أنظمة على Server واحد عبر الـ Hypervisor، والـ VMs، والـ Virtual Switch الذي يربطها؛ وهي اليوم أساس تشغيل الـ Routers والـ Firewalls الافتراضية مثل Catalyst 8000V. والثانية **افتراضية مسار البيانات**: تقسيم الـ Router الواحد إلى Routing Tables مستقلة بـ VRF، وبناء GRE Tunnels وIPsec تنقل الحركة فوق شبكات لا تملكها. والثالثة **افتراضية الشبكة**: فصل هوية الجهاز عن موقعه بـ LISP، وبناء شبكات الطبقة الثانية والثالثة فوق طبقة تحتية موجّهة بـ VXLAN.

يزن هذا الفصل 10% من الامتحان، لكنه يرتبط بكل ما سبقه: SD-Access في الفصل الأول مبني على LISP وVXLAN وVRF، وSD-WAN مبني على Tunnels IPsec وVRF. لاحظ أفعال الأهداف: 2.1 و2.3 «صِف» (Describe)، أي مفاهيم ومكونات، بينما 2.2 «أعِدّ وتحقق» (Configure and verify)، أي أن الامتحان قد يطلب منك قراءة أو إكمال إعداد VRF وGRE وIPsec على IOS XE، فأعطِ المثال العملي في هذين القسمين وقتاً أطول.

<a id="topic-2.1.a"></a>
### 2.1.a — المشرف الافتراضي من النوع الأول والنوع الثاني (Hypervisor type 1 and 2)

#### الشرح

هذا الموضوع تحت الهدف 2.1 «صِف تقنيات افتراضية الأجهزة». **افتراضية الأجهزة (Device virtualization)** تعني تشغيل عدة أنظمة تشغيل مستقلة على Hardware فيزيائي واحد، وكل نظام يظن أنه يملك جهازاً كاملاً. البرنامج الذي يصنع هذا الوهم ويوزع الموارد هو **الـ Hypervisor**، ويُسمى أيضاً **مراقب الـ VMs (VMM — Virtual Machine Monitor)**. والجهاز الفيزيائي يُسمى **الـ Host**، وكل نظام يعمل فوقه يُسمى **ضيفاً (Guest)**.

**وظائف الـ Hypervisor:**

- **جدولة المعالج:** يوزع وقت الأنوية الفيزيائية على المعالجات الافتراضية (vCPU) للـ VMs.
- **إدارة الذاكرة:** يعطي كل ضيف مساحة ذاكرة معزولة، ويترجم عناوينها إلى الذاكرة الفيزيائية.
- **افتراضية الإدخال والإخراج:** يقدم للضيف بطاقات شبكة وأقراصاً افتراضية، إما بمحاكاة Hardware معروف، أو بمشغلات **افتراضية مُحسنة (Paravirtualized)** مثل virtio في KVM أو VMXNET3 في VMware، أو بتمرير الـ Hardware مباشرة إلى الضيف.
- **العزل:** عطل أو اختراق في ضيف لا يجب أن يؤثر في بقية الضيوف.

ولتسريع ذلك تحتوي المعالجات الحديثة على **امتدادات الافتراضية المدعومة بالـ Hardware**: **Intel VT-x** و**AMD-V** للمعالج، وVT-d / AMD-Vi (IOMMU) لتمرير الأجهزة. بدونها لا تعمل معظم المشرفات الحديثة أو تعمل ببطء شديد، ولذلك تجدها مطلوبة لتشغيل الـ Routers الافتراضية في الـ Labs.

**النوع الأول — المشرف على الـ Hardware مباشرة (Type 1 / Bare-metal / Native):** يُثبت المشرف مباشرة على الـ Server دون نظام تشغيل عام تحته، فهو نفسه نظام التشغيل المصغر الذي يتحكم في الـ Hardware. أمثلة: **VMware ESXi**، و**Microsoft Hyper-V** (يعمل تحت نظام Windows الإداري الذي يصبح نفسه قسماً خاصاً)، و**KVM** (وحدة في نواة Linux تحول النواة نفسها إلى مشرف؛ يصنفه معظم المراجع، ومنها مواد Cisco، من النوع الأول، وإن وصفه بعضهم بأنه هجين لأن نظام Linux الكامل يبقى قائماً)، و**Xen**. وفي عالم Cisco: **NFVIS** على منصات ENCS وCatalyst 8200 uCPE مبني على Linux وKVM لاستضافة وظائف شبكة افتراضية (VNFs) مثل Catalyst 8000V وFirewall افتراضي في الفرع.

**النوع الثاني — المشرف المستضاف (Type 2 / Hosted):** برنامج يُثبت فوق نظام تشغيل عادي (Windows أو macOS أو Linux)، ويطلب الموارد من هذا النظام. أمثلة: **VMware Workstation** و**VMware Fusion** و**Oracle VirtualBox** و**Parallels Desktop**. يكثر استخدامه في أجهزة المهندسين للتجربة وتشغيل الـ Labs (مثل تشغيل GNS3 VM أو EVE-NG داخل Workstation).

| الجانب | النوع الأول (Bare-metal) | النوع الثاني (Hosted) |
|---|---|---|
| موقعه | مباشرة على الـ Hardware | فوق نظام تشغيل Host |
| الأداء | أعلى، عبء أقل | أقل، لأن الطلبات تمر بنظام الـ Host |
| الأمان والعزل | سطح هجوم أصغر | يتأثر بأمان نظام الـ Host وتحديثاته |
| الاستقرار | مخصص للإنتاج 24/7 | إعادة تشغيل الـ Host توقف كل الضيوف |
| الإدارة | مركزية (vCenter، SCVMM، أدوات KVM) | محلية على الحاسوب |
| ميزات المؤسسات | ترحيل حي، عناقيد توافر، موازنة موارد | محدودة |
| الاستخدام | مراكز البيانات، السحابة، NFV في الفروع | المختبرات وأجهزة المطورين |

**مصطلحات مرتبطة يسأل عنها الامتحان ضمنياً:**

- **الإفراط في التخصيص (Overcommit):** تخصيص vCPU أو ذاكرة أكثر مما يوجد فيزيائياً، اعتماداً على أن الضيوف لا يستخدمون كل مواردهم معاً. مفيد للكثافة، لكنه خطر على التطبيقات الحساسة للزمن مثل الـ Routers الافتراضية التي تمرر الـ Packets.
- **الترحيل الحي (Live migration)**، مثل vMotion: نقل VM عامل بين Hosts دون إيقافه، ويتطلب شبكة وتخزيناً مشتركين.
- **الـ Containers**، مثل Docker: ليست مشرفاً افتراضياً؛ تتشارك الـ Containers نواة نظام الـ Host وتعزل التطبيقات فقط، فهي أخف وأسرع إقلاعاً لكنها لا تشغل نظام تشغيل مختلفاً. وتستخدمها Cisco في **استضافة التطبيقات (Application hosting / IOx)** على Catalyst 9000.

```mermaid
flowchart TB
    subgraph T1["النوع الأول"]
        direction TB
        VM1["VM: Catalyst 8000V"] --- HV1["المشرف: ESXi / KVM / Hyper-V"]
        VM2["VM: Linux"] --- HV1
        HV1 --- HW1["عتاد الخادم (VT-x / AMD-V)"]
    end
    subgraph T2["النوع الثاني"]
        direction TB
        VM3["VM: EVE-NG"] --- HV2["المشرف: Workstation / VirtualBox"]
        HV2 --- OS["نظام تشغيل المضيف: Windows / macOS"]
        OS --- HW2["عتاد الحاسوب"]
    end
```

#### مثال عملي

**أ) التحقق من دعم الافتراضية وتشغيل VM على KVM (Linux Host):**

```text
$ grep -Ec '(vmx|svm)' /proc/cpuinfo
16
$ lsmod | grep kvm
kvm_intel             409600  4
kvm                  1351680  1 kvm_intel
$ virsh list --all
 Id   Name        State
-----------------------------
 1    c8kv-br1    running
 -    asav-lab    shut off
```

(مخرجات تمثيلية.) الرقم غير الصفري في السطر الأول يعني أن المعالج يدعم VT-x (العلامة `vmx`) أو AMD-V (العلامة `svm`). ووجود الوحدة `kvm_intel` يعني أن نواة Linux صارت مشرفاً من النوع الأول، و`virsh` أداة إدارة libvirt التي تعرض الـ VMs.

**ب) حساب سعة Host من النوع الأول:** Server بمعالجين، في كل منهما 16 نواة مع تقنية الخيوط المتعددة (خيطان لكل نواة)، و512 GB ذاكرة. نترك 32 GB للمشرف، ونسمح بإفراط في المعالج بنسبة 4:1 للـ Servers العامة، وكل VM يحتاج 4 vCPU و16 GB.

| المورد | الحساب | الحد الأقصى من الأجهزة |
|---|---|---|
| المعالج المنطقي | 2 × 16 × 2 = 64 خيطاً؛ × 4 = 256 vCPU | 256 ÷ 4 = 64 جهازاً |
| الذاكرة | 512 − 32 = 480 GB | 480 ÷ 16 = 30 جهازاً |

الذاكرة هي العامل المحدد: 30 جهازاً. أما لو كانت الأجهزة Routers افتراضية تمرر حركة إنتاج، فالأفضل **عدم الإفراط** في المعالج وحجز الأنوية، لأن تأخر الجدولة يظهر كاهتزاز وفقد Packets.

#### الأخطاء الشائعة

- **وصف KVM بأنه من النوع الثاني** لأنه يعمل مع Linux؛ هو من النوع الأول لأن النواة نفسها تصبح المشرف.
- **الخلط بين الـ Containers والـ VMs**: الـ Container لا تحمل نواة خاصة بها.
- **تشغيل Labs الـ Routers الافتراضية داخل VM دون تفعيل الافتراضية المتداخلة (Nested virtualization)**، فتعمل ببطء شديد أو لا تعمل.
- **نسيان تفعيل VT-x/AMD-V في BIOS/UEFI** فيرفض المشرف تشغيل الضيوف.
- **الإفراط في تخصيص المعالج لأجهزة شبكية حساسة** فيظهر اهتزاز وفقد بلا سبب واضح في الشبكة.
- **استخدام النوع الثاني في الإنتاج** فتتوقف الخدمات مع تحديثات نظام الـ Host.

#### استكشاف الأعطال

1. **الضيف لا يقلع ويظهر خطأ عن الافتراضية:** تحقق من العلامات `vmx`/`svm` ومن تفعيلها في BIOS، ومن عدم تعارض مشرفين على الحاسوب نفسه (مثل Hyper-V مع مشرف آخر من النوع الثاني على Windows، حسب الإصدار).
2. **أداء الـ Router الافتراضي ضعيف:** راجع نسبة الإفراط واستهلاك المعالج على الـ Host (مثل `top` أو `esxtop`)، واستخدم مشغلات virtio/VMXNET3 بدل البطاقات المحاكاة.
3. **ذاكرة الضيف تبدو ممتلئة رغم توفرها على الـ Host:** راجع الحجز (Reservation) وآليات استرداد الذاكرة على المشرف.
4. **الترحيل الحي يفشل:** تحقق من توافق المعالجات بين الـ Hosts ومن التخزين المشترك ومن الشبكة المخصصة للترحيل.

#### نقاط مهمة للامتحان

- النوع الأول يعمل على الـ Hardware مباشرة: ESXi وHyper-V وKVM وXen، وهو للإنتاج ومراكز البيانات.
- النوع الثاني يعمل فوق نظام تشغيل: VMware Workstation/Fusion وVirtualBox، وهو للمختبرات.
- النوع الأول أعلى أداءً وأكثر عزلاً وأماناً، والثاني أسهل للمستخدم الفردي.
- الامتدادات العتادية VT-x وAMD-V شرط عملي للمشرفات الحديثة.
- الـ Containers تتشارك نواة الـ Host وليست VMs.
- NFVIS من Cisco منصة استضافة VNFs مبنية على KVM.

#### أسئلة مراجعة

1. مهندس يريد تشغيل Catalyst 8000V وFirewall افتراضي في فرع على Server صغير يعمل 24/7. أي نوع مشرف يختار؟ ولماذا؟
   <details><summary>الإجابة</summary>النوع الأول (مثل NFVIS/KVM أو ESXi)، لأنه أعلى أداءً وعزلاً واستقراراً، ولا يعتمد على نظام تشغيل عام يحتاج تحديثات وإعادة تشغيل.</details>
2. هل Microsoft Hyper-V من النوع الأول أم الثاني؟
   <details><summary>الإجابة</summary>من النوع الأول؛ المشرف يعمل مباشرة على الـ Hardware، ونظام Windows الإداري يعمل فوقه كقسم أب (Parent partition).</details>
3. ما الفرق الجوهري بين Container Docker وVM؟
   <details><summary>الإجابة</summary>الـ VM يحمل نظام تشغيل كاملاً بنواته فوق Hardware افتراضي يقدمه المشرف؛ الـ Container تتشارك نواة الـ Host وتعزل التطبيق ومكتباته فقط.</details>
4. Server بـ 256 GB ذاكرة، يحتجز المشرف 16 GB، وكل VM 8 GB. كم جهازاً يتسع دون إفراط في الذاكرة؟
   <details><summary>الإجابة</summary>(256 − 16) ÷ 8 = 30 جهازاً.</details>
5. لماذا يعمل EVE-NG داخل VMware Workstation ببطء شديد على حاسوب أحد المتدربين؟
   <details><summary>الإجابة</summary>غالباً لأن الافتراضية المتداخلة غير مفعلة (خيار تمرير VT-x/AMD-V إلى الضيف)، أو لأن الافتراضية غير مفعلة في BIOS، فتُحاكى التعليمات برمجياً.</details>

#### اللابات وبنك الأسئلة

- لا يوجد في المستودع Lab مخصص للمشرفات الافتراضية؛ كل ENCOR Labs تعمل على VMs (مثل Cat8000v) فوق مشرف، وأقربها [Lab 08-01: VRF-Lite مع GRE فوق IPsec وVTI](../../../ccnp-enterprise/encor/08-vrf-gre-and-ipsec/labs/encor-lab-08-01-vrf-lite-gre-ipsec-vti/README.md) — المستوى المتقدم.
- [وحدة ENCOR 08: الافتراضية](../../../ccnp-enterprise/encor/08-vrf-gre-and-ipsec/README.md)، قسم Device virtualization.
- مراجعة CCNA: [1.12 أساسيات الافتراضية](../ccna-200-301-v1.1/01-network-fundamentals.md#topic-1.12).
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/encor-350-401-v1.2/2.1.a.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).

<a id="topic-2.1.b"></a>
### 2.1.b — الجهاز الافتراضي (Virtual machine)

#### الشرح

ما زلنا في الهدف 2.1 (تقنيات افتراضية الأجهزة). **الـ VM (Virtual Machine — VM)** حاسوب كامل مصنوع من البرمجيات: له معالج وذاكرة وأقراص وبطاقات شبكة، لكنها كلها **افتراضية** يقدمها المشرف ويربطها بالموارد الفيزيائية الحقيقية. يقلع الـ VM بنظام تشغيله الخاص (Guest OS) ونواته الخاصة، ولا يعرف عادة أنه افتراضي إلا من خلال أسماء الـ Hardware المحاكى أو المشغلات.

**مكونات الـ VM:**

| المكون | الوصف | أمثلة |
|---|---|---|
| المعالج الافتراضي (vCPU) | حصة زمنية من نواة أو خيط فيزيائي | 2 أو 4 vCPU |
| الذاكرة الافتراضية (vRAM) | مساحة معزولة من ذاكرة الـ Host | 8 GB |
| القرص الافتراضي | ملف على تخزين الـ Host يظهر للضيف كقرص | VMDK (VMware)، VHDX (Hyper-V)، qcow2 (KVM) |
| بطاقة الشبكة الافتراضية (vNIC) | بطاقة لها عنوان MAC خاص، متصلة بـ Virtual Switch | E1000 (محاكاة)، VMXNET3، virtio |
| ملف التعريف | يصف الـ Hardware الافتراضي وإعداداته | `.vmx` في VMware، XML في libvirt |
| أدوات الضيف | مشغلات وخدمات تحسن الأداء والتكامل | VMware Tools، مشغلات virtio |

**لماذا نستخدم الـ VMs؟**

- **التجميع (Consolidation):** Servers كثيرة قليلة الاستخدام تصبح VMs على عدد قليل من الـ Hosts، فتنخفض كلفة الـ Hardware والطاقة والتبريد والمساحة.
- **العزل:** كل تطبيق في Autonomous System، فلا يؤثر عطل أحدها في الآخر.
- **السرعة والمرونة:** إنشاء Server جديد من **Template** أو ملف **OVA/OVF** في دقائق بدل أسابيع شراء.
- **الاستقلال عن الـ Hardware:** الـ VM ملفات، يمكن نقلها أو نسخها أو ترحيلها حياً إلى Host آخر.
- **التوافر:** عناقيد المشرف تعيد تشغيل الأجهزة على Host آخر عند فشل Host.
- **الـ Snapshots:** حفظ حالة الجهاز قبل تغيير خطر والعودة إليها؛ لكنها **ليست نسخاً احتياطياً**، لأنها تعتمد على القرص الأصلي نفسه، وتبطئ الأداء إذا بقيت طويلاً.

**الأجهزة الشبكية الافتراضية:** صار جزء كبير من شبكة المؤسسة VMs، وهذا ما يجعل الموضوع مهماً لمهندس الشبكات:

- **Catalyst 8000V** (خلف CSR 1000v): Router IOS XE افتراضي للسحابة العامة والخاصة والفروع، يدعم SD-WAN وIPsec وBGP وغيرها.
- Firewalls افتراضية مثل **ASAv** و**Secure Firewall Threat Defense Virtual**.
- مكونات التحكم: **Catalyst SD-WAN Manager/Controller/Validator** و**ISE** و**Catalyst Center** (في بعض الأحجام كـ VM).
- هذه هي فكرة **افتراضية وظائف الشبكة (NFV)**: تشغيل الوظيفة الشبكية (VNF) برمجياً على Server عام بدل جهاز مخصص.

**تخصيص الموارد والتحكم بها:** يتيح المشرف **الحجز (Reservation)** لضمان حد أدنى من المورد، و**الحد (Limit)** لسقف أعلى، و**الحصص (Shares)** لتحديد الأولوية عند التنافس. وللأجهزة الشبكية التي تمرر الـ Packets يُنصح بحجز الذاكرة والمعالج، واختيار بطاقات شبكة مُحسنة (VMXNET3 أو virtio) أو تقنيات تمرير الـ Hardware مثل **SR-IOV** للأداء العالي، وقد تُربط الأنوية بأجهزة محددة (CPU pinning) حسب المنصة.

**الفرق بين VM والـ Container والجهاز الفيزيائي:**

| الجانب | جهاز فيزيائي | VM | Container |
|---|---|---|---|
| النواة | خاصة | خاصة (Guest OS) | مشتركة مع الـ Host |
| زمن الإقلاع | دقائق | دقيقة تقريباً | ثوانٍ |
| العزل | كامل | قوي (عبر المشرف) | أضعف (عبر النواة) |
| الحجم | — | جيجابايتات | ميجابايتات غالباً |
| تشغيل نظام مختلف | — | نعم (Linux على Windows مثلاً) | لا، نفس نوع النواة |

```mermaid
flowchart LR
    subgraph VM["جهاز افتراضي: Catalyst 8000V"]
        GOS["IOS XE (Guest OS)"]
        G1["Gi1 = vNIC1"]
        G2["Gi2 = vNIC2"]
        VD["قرص qcow2 / VMDK"]
    end
    G1 --> VS1["سويتش افتراضي: WAN"]
    G2 --> VS2["سويتش افتراضي: LAN"]
    VS1 --> P1["منفذ فيزيائي NIC1"]
    VS2 --> P2["منفذ فيزيائي NIC2"]
    VD --> ST["تخزين المضيف"]
```

#### مثال عملي

**نشر Catalyst 8000V على KVM Host.** الأمر `virt-install` من Package libvirt ينشئ جهازاً افتراضياً من قرص qcow2 جاهز، ببطاقتي شبكة virtio متصلتين بجسرين (اثنين من الـ Switches افتراضيين) على الـ Host:

```text
$ virt-install --name c8kv-br1 --memory 8192 --vcpus 4 --import \
    --disk path=/var/lib/libvirt/images/c8kv-br1.qcow2,bus=virtio \
    --network bridge=br-wan,model=virtio \
    --network bridge=br-lan,model=virtio \
    --os-variant generic --graphics none --console pty,target_type=serial
```

الحد الأدنى من الذاكرة والمعالجات لـ Catalyst 8000V يعتمد على الإصدار وملف التعريف المختار، فارجع إلى ملاحظات الإصدار. بعد الإقلاع، تظهر البطاقات الافتراضية بترتيبها كـ Interfaces IOS XE (مخرجات تمثيلية):

```text
c8kv-br1# show ip interface brief
Interface              IP-Address      OK? Method Status                Protocol
GigabitEthernet1       192.0.2.10      YES manual up                    up
GigabitEthernet2       10.30.1.1       YES manual up                    up
```

البطاقة الأولى في التعريف (br-wan) أصبحت GigabitEthernet1، والثانية (br-lan) أصبحت GigabitEthernet2. لذلك ترتيب بطاقات الشبكة في ملف تعريف الـ VM جزء من التصميم: تغييره يغير الـ Interface التي تتصل بالشبكة.

**قبل ترقية IOS XE على الـ VM:** خذ Snapshot من المشرف (`virsh snapshot-create-as c8kv-br1 pre-upgrade`)، ونفذ الترقية، وتحقق، ثم احذف الـ Snapshot. وإن فشلت الترقية، عد إلى الـ Snapshot في دقائق. واحفظ Backup من الإعداد (`copy running-config` إلى Server) لأن الـ Snapshot ليست Backup.

#### الأخطاء الشائعة

- **اعتبار الـ Snapshot Backup** وتركها أشهراً، فيتضخم ملف الفروقات ويبطؤ الأداء، ويضيع كل شيء إذا تلف القرص الأصلي.
- **استخدام بطاقات E1000 المحاكاة** لـ Router افتراضي يمرر حركة كثيفة بدل VMXNET3/virtio.
- **تبديل ترتيب البطاقات الافتراضية** فتتصل GigabitEthernet1 بالشبكة الخطأ.
- **عدم حجز الموارد** لجهاز شبكي حساس، فيتنافس مع أجهزة أخرى ويظهر فقد Packets.
- **نسخ VM دون تغيير المعرفات** (عناوين MAC، واسم الجهاز، والشهادات أو الرقم التسلسلي الافتراضي)، فيحدث تضارب.
- **الظن أن الـ VM يحصل تلقائياً على حماية فيزيائية**: إن فشل الـ Host دون عنقود توافر تتوقف كل أجهزته.

#### استكشاف الأعطال

1. **الـ Interface في الضيف `down`:** تحقق في المشرف أن البطاقة الافتراضية «متصلة» وموصولة بالـ Virtual Switch الصحيح، وأن مجموعة الـ Ports (Port group) بالـ VLAN الصحيحة.
2. **أداء منخفض:** راجع نوع البطاقة الافتراضية، واستهلاك معالج الـ Host، وزمن جاهزية المعالج (CPU ready) في المشرف.
3. **الجهاز لا يقلع بعد النقل:** تحقق من نوع ناقل القرص (virtio أو SCSI أو IDE) المطابق لما يتوقعه الضيف، ومن صيغة القرص.
4. **License الـ Router الافتراضي يتغير بعد الاستنساخ:** المعرف الفريد للـ VM تغير؛ راجع وثائق الـ License لإصدارك.

#### نقاط مهمة للامتحان

- الـ VM = vCPU + vRAM + قرص افتراضي + vNIC + ملف تعريف، ويشغل نظام تشغيل ضيفاً كاملاً.
- الفوائد: التجميع والعزل وسرعة الإنشاء والاستقلال عن الـ Hardware والترحيل الحي.
- الـ Snapshot ليست Backup.
- NFV: وظائف الشبكة كـ VMs، مثل Catalyst 8000V وASAv.
- البطاقات المُحسنة (VMXNET3، virtio) وSR-IOV للأداء العالي.

#### أسئلة مراجعة

1. ما الذي يجعل الـ VM قادراً على تشغيل Linux على Host يعمل بـ Windows بينما الـ Container لا تستطيع ذلك مباشرة؟
   <details><summary>الإجابة</summary>الـ VM يحمل نواته الخاصة فوق Hardware افتراضي، أما الـ Container فتتشارك نواة الـ Host فلا تشغل إلا تطبيقات متوافقة مع تلك النواة.</details>
2. مهندس أخذ Snapshot لجهاز ISE قبل ستة أشهر ونسيها. ما المخاطر؟
   <details><summary>الإجابة</summary>تضخم ملف الفروقات واستهلاك التخزين، وتدهور أداء القراءة والكتابة، وخطر فقدان البيانات لأن الـ Snapshot تعتمد على القرص الأصلي وليست Backup مستقلة.</details>
3. Router Catalyst 8000V يمرر 2 Gbps ويظهر فقد Packets مع ارتفاع معالج الـ Host. ما خطوتان للتحسين؟
   <details><summary>الإجابة</summary>استخدام بطاقات VMXNET3/virtio أو SR-IOV بدل المحاكاة، وحجز المعالج والذاكرة (ومنع الإفراط) للـ VM.</details>
4. ما الفرق بين الحجز (Reservation) والحد (Limit)؟
   <details><summary>الإجابة</summary>الحجز حد أدنى مضمون من المورد للـ VM، والحد سقف لا يتجاوزه حتى لو كان المورد متاحاً.</details>
5. ما فائدة ملف OVA عند نشر جهاز شبكي افتراضي؟
   <details><summary>الإجابة</summary>Packet واحدة تحمل القرص وتعريف الـ Hardware الافتراضي (OVF)، فيُنشر الجهاز بالإعدادات الموصى بها من المورد بخطوات قليلة.</details>

#### اللابات وبنك الأسئلة

- لا يوجد Lab مخصص لإدارة الـ VMs؛ ENCOR Labs نفسها تعمل على أجهزة Cat8000v افتراضية، مثل [Lab 11-01: الطبقة التحتية لـ SD-WAN](../../../ccnp-enterprise/encor/11-sd-wan-architecture/labs/encor-lab-11-01-sdwan-underlay-and-policy-design/README.md) — المستوى المتقدم.
- [وحدة ENCOR 08: الافتراضية](../../../ccnp-enterprise/encor/08-vrf-gre-and-ipsec/README.md)، قسم Device virtualization.
- مراجعة CCNA: [1.12 أساسيات الافتراضية](../ccna-200-301-v1.1/01-network-fundamentals.md#topic-1.12).
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/encor-350-401-v1.2/2.1.b.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).

<a id="topic-2.1.c"></a>
### 2.1.c — التحويل الافتراضي (Virtual switching)

#### الشرح

هذا آخر موضوعات الهدف 2.1 (تقنيات افتراضية الأجهزة). بعد أن صار على الـ Server الواحد عشرات الـ VMs، كل منها ببطاقة شبكة افتراضية أو أكثر، احتجنا إلى «Switch» داخل الـ Host يربط هذه البطاقات ببعضها وبالـ Ports الفيزيائية. هذا هو **الـ Virtual Switch (Virtual switch — vSwitch)**: برنامج داخل المشرف يتصرف كـ Switch طبقة ثانية، يتعلم عناوين MAC ويمرر الـ Frames ويطبق VLANs.

**عناصر الـ Virtual Switch:**

- **Ports افتراضية:** تتصل بها vNICs للـ VMs.
- **الـ Uplinks:** الـ Ports الفيزيائية للـ Host (pNICs)، وتربط الـ Virtual Switch بالشبكة الفيزيائية، وغالباً تكون Trunk 802.1Q.
- **مجموعات الـ Ports (Port groups)** في VMware: Templates إعداد (VLAN، والأمان، والتجميع) تُطبق على مجموعة Ports افتراضية.
- **Ports داخلية للـ Host نفسه**: مثل Port VMkernel في ESXi لإدارة الـ Host والترحيل الحي والتخزين.

**أمثلة المنتجات:**

| المنصة | الـ Virtual Switch | ملاحظات |
|---|---|---|
| VMware ESXi | **Standard vSwitch (vSS)** | يُدار لكل Host على حدة |
| VMware vCenter | **Distributed vSwitch (vDS)** | Switch منطقي واحد يمتد على عدة Hosts، إعداده مركزي، ويحافظ على إعدادات الـ Port عند الترحيل الحي |
| Microsoft Hyper-V | **Hyper-V Virtual Switch** | ثلاثة أنواع: External (متصل بالشبكة الفيزيائية)، Internal (الضيوف والـ Host فقط)، Private (بين الضيوف فقط) |
| Linux / KVM | **Linux bridge** و**Open vSwitch (OVS)** | OVS Switch مفتوح المصدر متعدد الطبقات يدعم VLAN وVXLAN وOpenFlow، ويُستخدم كثيراً في السحابة الخاصة |
| Cisco (تاريخياً) | Nexus 1000V | Virtual Switch بنظام NX-OS، وقد انتهى دعمه |

**Tag VLAN في الـ Virtual Switch** (المصطلحات بأسلوب VMware):

- **EST (External Switch Tagging):** الـ Virtual Switch لا يرى الـ Tags؛ الـ Port الفيزيائي على الـ Switch الخارجي Access.
- **VST (Virtual Switch Tagging):** الأكثر شيوعاً؛ مجموعة الـ Ports لها VLAN، والـ Virtual Switch يضيف الـ Tag ويزيله، والـ Uplink Trunk.
- **VGT (Virtual Guest Tagging):** الـ VM نفسه يرسل Frames Tagged (مثل Router افتراضي بـ Interfaces فرعية)، ومجموعة الـ Ports تمرر الـ Tags كما هي.

**تجميع البطاقات (NIC teaming):** أكثر من Uplink للتكرار والـ Load Balancing. Policies التوزيع الشائعة: حسب الـ Port الافتراضي الأصلي (كل VM يُثبت على Link)، أو حسب MAC المصدر، أو حسب تجزئة IP (وهي الوحيدة التي تتطلب EtherChannel على الـ Switch الفيزيائي)، وفي vDS حسب الحمل الفعلي أو بـ LACP. والقاعدة المهمة: **Policy التجميع يجب أن تطابق إعداد الـ Switch الفيزيائي**؛ تجزئة IP دون EtherChannel أو EtherChannel مع Policy الـ Port الأصلي يسببان تذبذب MAC وفقداً.

**الـ Virtual Switch وSTP:** الـ Virtual Switch القياسي في VMware لا يشارك في STP ولا يرسل BPDUs، ويمنع الـ Loops بطريقة أخرى: لا يمرر Frame قادماً من Uplink إلى Uplink أخرى. لذلك يُعد الـ Port الفيزيائي المقابل كـ Port طرفي: `spanning-tree portfast trunk` (أو `portfast edge trunk`)، ويُضاف BPDU Guard حسب التصميم لحماية الشبكة إن أرسل VM (Bridge داخل ضيف) BPDUs.

**الأداء والبدائل:** التحويل البرمجي يستهلك معالج الـ Host. للأداء العالي تُستخدم **SR-IOV** حيث تقسم البطاقة الفيزيائية نفسها إلى وظائف افتراضية (VFs) تُسند مباشرة إلى الـ VMs متجاوزة الـ Virtual Switch، أو تسريع **DPDK** في OVS. والمقابل: الأجهزة التي تستخدم SR-IOV تفقد بعض ميزات الـ Virtual Switch، وقد يصعب ترحيلها حياً.

**معنى آخر لـ «التحويل الافتراضي» في Cisco:** يستخدم المصطلح أيضاً لوصف دمج اثنين من الـ Switches فيزيائيين في Switch منطقي واحد: **VSS** قديماً على Catalyst 4500/6500، و**StackWise Virtual** على Catalyst 9000. هنا المستوى التحكمي واحد، والـ Link بينهما **SVL (StackWise Virtual Link)**، وآلية **DAD (Dual-Active Detection)** تمنع أن يصبح العضوان نشطين معاً عند انقطاع SVL، والأجهزة المجاورة ترتبط بهما بـ **MEC**. اعرف هذا المعنى أيضاً لأن الامتحان قد يستخدمه.

```mermaid
flowchart TB
    subgraph HOST["مضيف ESXi / KVM"]
        VM1["VM1 vNIC<br/>Port group VLAN 10"]
        VM2["VM2 vNIC<br/>Port group VLAN 20"]
        VR["راوتر افتراضي<br/>VGT: Trunk 10,20"]
        VS["السويتش الافتراضي<br/>(تعلم MAC، وسم VLAN، تجميع)"]
        VM1 --- VS
        VM2 --- VS
        VR --- VS
    end
    VS -- "pNIC1 Trunk" --- SW1["سويتش فيزيائي 1<br/>portfast trunk"]
    VS -- "pNIC2 Trunk" --- SW2["سويتش فيزيائي 2<br/>portfast trunk"]
```

#### مثال عملي

**أ) Open vSwitch على KVM Host:** إنشاء Bridge، وإضافة البطاقة الفيزيائية كـ Trunk Uplink، وإضافة بطاقتي جهازين افتراضيين في VLAN 10 و20:

```text
$ sudo ovs-vsctl add-br br-lan
$ sudo ovs-vsctl add-port br-lan ens1f0
$ sudo ovs-vsctl add-port br-lan vnet0 tag=10
$ sudo ovs-vsctl add-port br-lan vnet1 tag=20
$ sudo ovs-vsctl show
    Bridge br-lan
        Port ens1f0
            Interface ens1f0
        Port vnet0
            tag: 10
            Interface vnet0
        Port vnet1
            tag: 20
            Interface vnet1
        Port br-lan
            Interface br-lan
                type: internal
```

(مخرجات تمثيلية.) الـ Port `ens1f0` Untagged يعمل Trunk يحمل كل VLANs، والـ Ports الاثنان `vnet0` و`vnet1` Access Port في VLAN 10 و20 (أسلوب VST).

**ب) الـ Port المقابل على Switch Catalyst 9300:**

```text
interface TenGigabitEthernet1/0/10
 description ESXi-01 vmnic0
 switchport mode trunk
 switchport trunk allowed vlan 10,20,100
 spanning-tree portfast edge trunk
 spanning-tree bpduguard enable
```

الصيغة `spanning-tree portfast edge trunk` هي صيغة IOS XE على Catalyst 9000، وتقابلها `spanning-tree portfast trunk` في الإصدارات الأقدم. لم نُعد EtherChannel هنا لأن Policy التجميع على الـ Host «حسب الـ Port الافتراضي الأصلي»؛ لو اختيرت «تجزئة IP» لوجب إعداد `channel-group` بوضع `on` (VMware Standard vSwitch لا يدعم LACP، بينما vDS يدعمه).

**ج) التحقق من تعلم MAC:** على الـ Switch الفيزيائي `show mac address-table interface Te1/0/10` يجب أن يُظهر عناوين MAC الخاصة بالـ VMs في VLANها، وهذا يثبت أن الـ Virtual Switch يمررها.

#### الأخطاء الشائعة

- **عدم تطابق VLAN** بين مجموعة الـ Ports وقائمة VLANs المسموح بها على Trunk الفيزيائي، فيفقد الـ VM الاتصال.
- **تجزئة IP على الـ Host دون EtherChannel على الـ Switch** (أو العكس)، فيحدث تذبذب MAC وفقد Packets.
- **محاولة تشغيل LACP مع Standard vSwitch**؛ يحتاج vDS.
- **ترك الـ Port المقابل للـ Host بلا PortFast** فيتأخر الاتصال 30 ثانية بعد كل تغيير في الـ Link.
- **ظن أن الـ Virtual Switch القياسي يشارك في STP**.
- **الخلط بين Internal وPrivate في Hyper-V**: Internal يشمل الـ Host، وPrivate بين الضيوف فقط.
- **استخدام VGT دون السماح بالـ Tags في مجموعة الـ Ports** فتسقط الـ Frames الـ Tagged من الـ Router الافتراضي.

#### استكشاف الأعطال

1. **الـ VM معزول:** تحقق من أن vNIC متصلة، ومن VLAN مجموعة الـ Ports، ثم `show interfaces trunk` على الـ Switch الفيزيائي للتأكد من السماح بالـ VLAN.
2. **اتصال متقطع مع رسائل تذبذب MAC** (`%SW_MATM-4-MACFLAP_NOTIF`): راجع تطابق Policy التجميع مع EtherChannel.
3. **أداء ضعيف:** راجع استخدام المعالج على الـ Host، ونوع vNIC، وإمكانية SR-IOV.
4. **ترحيل حي يقطع الشبكة:** تأكد أن مجموعة الـ Ports نفسها بنفس VLAN موجودة على الـ Host الهدف (أو استخدم vDS).
5. **في OVS:** `ovs-vsctl show` للبنية، و`ovs-appctl fdb/show br-lan` لجدول MAC.

#### نقاط مهمة للامتحان

- الـ Virtual Switch يربط vNICs ببعضها وبالـ Ports الفيزيائية، ويتعلم MAC ويدعم VLAN وTrunk.
- أمثلة: VMware vSS وvDS، وHyper-V Virtual Switch (External/Internal/Private)، وLinux bridge، وOpen vSwitch.
- vDS Switch موزع واحد عبر الـ Hosts بإدارة مركزية.
- أنماط الـ Tag: EST وVST وVGT.
- الـ Virtual Switch القياسي لا يشارك في STP، فالـ Port المقابل يُعد `portfast edge trunk` (أو `portfast trunk` في الصيغة الأقدم).
- SR-IOV يتجاوز الـ Virtual Switch للأداء.
- StackWise Virtual/VSS: اثنان من الـ Switches فيزيائيان كـ Switch منطقي واحد، مع SVL وDAD وMEC.

#### أسئلة مراجعة

1. Router افتراضي يحتاج إلى Interfaces فرعية في VLANs 10 و20 و30 داخل الضيف. أي نمط Tag يُستخدم؟
   <details><summary>الإجابة</summary>VGT: الضيف يضع الـ Tags بنفسه، ومجموعة الـ Ports تمرر الـ Frames الـ Tagged، والـ Uplink Trunk تحملها.</details>
2. ما ميزة Distributed vSwitch على Standard vSwitch في بيئة من 20 Host؟
   <details><summary>الإجابة</summary>إعداد مركزي واحد يطبق على كل الـ Hosts، فلا يختلف إعداد VLAN بينها، وتنتقل إعدادات الـ Port مع الـ VM عند الترحيل، ويدعم ميزات مثل LACP.</details>
3. في Hyper-V، أي نوع Virtual Switch يسمح للـ VMs بالاتصال ببعضها فقط دون الـ Host ودون الشبكة الخارجية؟
   <details><summary>الإجابة</summary>Private.</details>
4. ظهرت رسائل تذبذب MAC على الـ Switch الفيزيائي لعناوين VMs بعد تغيير Policy التجميع إلى تجزئة IP. ما السبب؟
   <details><summary>الإجابة</summary>تجزئة IP ترسل Frames المصدر نفسه على عدة Uplinks، فيرى الـ Switch الفيزيائي العنوان على اثنين من الـ Ports. يجب إعداد EtherChannel على الـ Ports المقابلة.</details>
5. ما وظيفة DAD في StackWise Virtual؟
   <details><summary>الإجابة</summary>اكتشاف حالة النشاط المزدوج عند انقطاع SVL Link، فيتخلى أحد العضوين عن الدور النشط ويعطل منافذه، لمنع تضارب العناوين والمسارات.</details>

#### اللابات وبنك الأسئلة

- لا يوجد في المستودع Lab مخصص للـ Virtual Switches؛ الأقرب [Lab 07-01: HSRPv2 مع التتبع ومقارنة VRRP وGLBP](../../../ccnp-enterprise/encor/07-first-hop-redundancy/labs/encor-lab-07-01-hsrp-vrrp-glbp/README.md) — المستوى المتوسط، لتمرين Trunk 802.1Q نحو أجهزة متعددة VLANs.
- [وحدة ENCOR 08: الافتراضية](../../../ccnp-enterprise/encor/08-vrf-gre-and-ipsec/README.md)، و[وحدة ENCOR 01: التحويل المتقدم](../../../ccnp-enterprise/encor/01-advanced-layer2-switching/README.md) لـ Trunk وEtherChannel وPortFast.
- مراجعة: [L1.3 التكديس وStackWise Virtual](../ccna-200-301-v1.1/L1-legacy-switching.md#legacy-switch-stacking)، و[1.1.b التوافر العالي](01-architecture.md#topic-1.1.b).
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/encor-350-401-v1.2/2.1.c.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).

<a id="topic-2.2.a"></a>
### 2.2.a — إعداد VRF والتحقق منه (VRF)

#### الشرح

هذا الموضوع تحت الهدف 2.2 «أعِدّ وتحقق من تقنيات افتراضية مسار البيانات»، وفعل الهدف «أعِدّ» يعني أنك يجب أن تكتب الإعداد وتقرأ مخرجات التحقق، لا أن تعرف التعريف فقط.

**VRF (Virtual Routing and Forwarding)** نسخة مستقلة من الـ RIB والـ Forwarding Table (FIB/CEF) داخل الـ Router نفسه. كل Interface تنتمي إلى VRF واحدة فقط (أو إلى الجدول العام Global إذا لم تُسند إلى VRF)، والـ Packet التي تدخل من Interface تُوجه **فقط** بجدول VRF تلك الـ Interface. النتيجة: Router فيزيائي واحد يتصرف كعدة Routers منطقية، وكل منها لا يرى مسارات الآخر.

**لماذا نستخدم VRF؟**

- **عناوين متداخلة (Overlapping):** عميلان أو شركتان مندمجتان تستخدمان 10.0.10.0/24 نفسها على الـ Router نفسه.
- **التجزئة الأمنية (Segmentation):** فصل شبكة الضيوف أو IoT أو PCI عن شبكة الموظفين في الطبقة الثالثة.
- **فصل الإدارة:** وضع Interface الإدارة في VRF خاصة؛ على Switches Catalyst 9000 توجد VRF جاهزة اسمها **Mgmt-vrf** لـ Port الإدارة GigabitEthernet0/0.
- **فصل الطبقة التحتية عن الغطاء:** مثل Front-door VRF للـ Tunnels، وVPN 0 مقابل VPNs الخدمة في SD-WAN، والشبكات الافتراضية (VNs) في SD-Access.

**VRF-Lite مقابل MPLS L3VPN:** **VRF-Lite** يعني استخدام VRFs دون MPLS: لكل VRF Interface أو Interface فرعية أو Tunnel مستقل بين كل اثنين من الـ Routers، وRouting Protocol لكل VRF. بسيط لكنه لا يتوسع جيداً (عدد الـ Interfaces = عدد VRFs × عدد الـ Links). أما **MPLS L3VPN** فينقل كل VRFs عبر Link واحد باستخدام MP-BGP والـ Tags، وهو موضوع ENARSI.

**عناصر الإعداد:**

| العنصر | الأمر | ملاحظات |
|---|---|---|
| تعريف VRF (الصيغة الحديثة) | `vrf definition NAME` ثم `address-family ipv4` و/أو `ipv6` | متعددة البروتوكولات؛ الصيغة القديمة `ip vrf NAME` لـ IPv4 فقط |
| مميز المسار (RD) | `rd ASN:nn` | يجعل الـ Prefixes فريدة في MP-BGP؛ غير مطلوب في VRF-Lite دون BGP، لكنه لا يضر |
| أهداف المسار (RT) | `route-target import/export` | للتسريب بين VRFs عبر BGP أو MPLS VPN |
| إسناد الـ Interface | `vrf forwarding NAME` | **يحذف عنوان IP** من الـ Interface، فيجب إعادة إدخاله بعده |
| Static Route | `ip route vrf NAME prefix mask next-hop` | مع الكلمة `global` يمكن أن يشير التالي إلى الجدول العام |
| OSPF | `router ospf N vrf NAME` | عملية مستقلة لكل VRF |
| EIGRP | `address-family ipv4 vrf NAME autonomous-system N` | داخل `router eigrp N` الكلاسيكي؛ وفي الصيغة المسماة `address-family ipv4 unicast vrf NAME autonomous-system N` |
| BGP | `address-family ipv4 vrf NAME` | Neighbors لكل VRF |

**الخدمات المدركة للـ VRF (VRF-aware):** الأوامر التشخيصية تحتاج إلى ذكر VRF صراحة: `ping vrf NAME` و`traceroute vrf NAME` و`show ip route vrf NAME` و`show ip arp vrf NAME`، وكذلك الخدمات مثل `ip helper-address`، وNTP وSNMP وsyslog وTACACS+ التي يجب أن يُذكر فيها VRF المصدر إن كانت خوادمها داخل VRF. ومن الأخطاء الشائعة أن تختبر بـ `ping` عادي فيبحث في الجدول العام ويفشل رغم سلامة VRF.

**الاتصال بين VRFs (Route leaking):** العزل هو الأصل، لكن أحياناً تحتاج VRF إلى خدمة في VRF أخرى أو في الجدول العام (مثل DNS أو الإنترنت). الطرق: Static Route بين VRF والجدول العام بالكلمة `global`، أو تسريب بـ BGP بأهداف المسار (Route targets) كما رأيت في Router الدمج في [1.3.b](01-architecture.md#topic-1.3.b)، أو المرور بـ Firewall يربط VRFs. والقاعدة التصميمية: سرّب أقل ما يمكن، لأن كل تسريب يضعف التجزئة.

```mermaid
flowchart LR
    subgraph R["راوتر HQ-R1 واحد"]
        GT["الجدول العام<br/>0.0.0.0/0 → الإنترنت"]
        A["VRF CUST-A<br/>10.0.10.0/24<br/>OSPF 10"]
        B["VRF CUST-B<br/>10.0.10.0/24 (نفس الشبكة)<br/>OSPF 20"]
    end
    PA["LAN العميل A"] -- "Gi0/2" --> A
    PB["LAN العميل B"] -- "Gi0/3" --> B
    A -- "Tunnel10" --> BR["الفرع"]
    B -- "Tunnel20" --> BR
    GT -- "Gi0/0" --> NET["الطبقة التحتية / الإنترنت"]
```

#### مثال عملي

عميلان يستخدمان الشبكة نفسها 10.0.10.0/24 على Router واحد، مع OSPF مستقل لكل منهما (IOS XE):

```text
HQ-R1(config)# vrf definition CUST-A
HQ-R1(config-vrf)#  rd 65001:10
HQ-R1(config-vrf)#  address-family ipv4
HQ-R1(config-vrf-af)#  exit-address-family
HQ-R1(config)# vrf definition CUST-B
HQ-R1(config-vrf)#  rd 65001:20
HQ-R1(config-vrf)#  address-family ipv4
HQ-R1(config-vrf-af)#  exit-address-family
HQ-R1(config)# interface GigabitEthernet0/2
HQ-R1(config-if)#  ip address 10.0.10.1 255.255.255.0
HQ-R1(config-if)#  vrf forwarding CUST-A
% Interface GigabitEthernet0/2 IPv4 disabled and address(es) removed due to enabling VRF CUST-A
HQ-R1(config-if)#  ip address 10.0.10.1 255.255.255.0
HQ-R1(config)# interface GigabitEthernet0/3
HQ-R1(config-if)#  vrf forwarding CUST-B
HQ-R1(config-if)#  ip address 10.0.10.254 255.255.255.0
HQ-R1(config)# router ospf 10 vrf CUST-A
HQ-R1(config-router)#  router-id 10.0.0.11
HQ-R1(config-router)#  network 10.0.10.0 0.0.0.255 area 0
HQ-R1(config-router)#  network 172.16.10.0 0.0.0.3 area 0
HQ-R1(config)# router ospf 20 vrf CUST-B
HQ-R1(config-router)#  router-id 10.0.0.21
HQ-R1(config-router)#  network 10.0.10.0 0.0.0.255 area 0
HQ-R1(config-router)#  network 172.16.20.0 0.0.0.3 area 0
```

لاحظ أن العنوان حُذف عندما أُسندت الـ Interface إلى VRF (نص الرسالة تمثيلي ويختلف قليلاً بين `vrf forwarding` و`ip vrf forwarding` والإصدارات)، فأُعيد إدخاله. لذلك الترتيب الصحيح في الإعداد هو `vrf forwarding` أولاً ثم `ip address`، كما في Gi0/3.

**التحقق (مخرجات تمثيلية):**

```text
HQ-R1# show vrf
  Name                             Default RD            Protocols   Interfaces
  CUST-A                           65001:10              ipv4        Gi0/2
                                                                     Tu10
  CUST-B                           65001:20              ipv4        Gi0/3
                                                                     Tu20

HQ-R1# show ip route vrf CUST-A
Routing Table: CUST-A
...
C        10.0.10.0/24 is directly connected, GigabitEthernet0/2
L        10.0.10.1/32 is directly connected, GigabitEthernet0/2
O        10.1.10.0/24 [110/1001] via 172.16.10.2, 00:12:40, Tunnel10
C        172.16.10.0/30 is directly connected, Tunnel10

HQ-R1# ping vrf CUST-A 10.1.10.1 source 10.0.10.1
!!!!!
```

**Static Route مسرب إلى الجدول العام:** لو أراد الـ Client A الخروج إلى الإنترنت عبر الجدول العام:

```text
ip route vrf CUST-A 0.0.0.0 0.0.0.0 203.0.113.2 global
```

الكلمة `global` تعني أن العنوان التالي 203.0.113.2 يُحل في الجدول العام لا في CUST-A. ويحتاج الرد إلى مسار عكسي من الجدول العام إلى شبكة الـ Client، وغالباً NAT مدرك للـ VRF، وإلا ذهب الذهاب ولم يعد الإياب.

#### الأخطاء الشائعة

- **نسيان أن `vrf forwarding` يحذف العنوان**، فتبقى الـ Interface بلا IP.
- **الاختبار بـ `ping` دون `vrf`** فيبحث الـ Router في الجدول العام.
- **وضع `network` لشبكة VRF داخل عملية OSPF العامة** بدل عملية `vrf`؛ لن تتكون العلاقة.
- **Interface Tunnel في VRF بينما مصدرها ووجهتها في الجدول العام**: هذا صحيح ومقصود، لكن الخطأ هو وضع الـ Tunnel ومصدره في VRF دون أن يكون مسار الوجهة في تلك الـ VRF.
- **الخلط بين RD وRT:** RD يميز الـ Prefix، وRT يحدد الاستيراد والتصدير.
- **تسريب واسع بين VRFs** يلغي الغرض من التجزئة.
- **خدمات الإدارة (NTP، syslog، AAA) بلا VRF المصدر** عندما تكون الـ Servers في Mgmt-vrf.

#### استكشاف الأعطال

1. `show vrf` أو `show ip vrf interfaces`: هل الـ Interface في الـ VRF الصحيحة وبعنوانها؟
2. `show ip route vrf NAME`: هل الشبكة البعيدة موجودة؟ إن لم تكن، فراجع عملية التوجيه الخاصة بالـ VRF (`show ip ospf vrf`... أو `show ip protocols vrf NAME`).
3. `show ip ospf neighbor` يعرض Neighbors كل العمليات؛ تحقق أن الـ Neighbor ظهر في العملية المرتبطة بالـ VRF.
4. `ping vrf NAME` و`traceroute vrf NAME` مع `source`.
5. `show ip cef vrf NAME <prefix>` للتأكد من الـ Forwarding الفعلي، و`show ip arp vrf NAME` لحل العناوين على LAN.
6. في التسريب: تحقق من المسار في الاتجاهين، ومن NAT إن وُجد.

#### نقاط مهمة للامتحان

- VRF = جدول RIB/FIB مستقل؛ الـ Interface في VRF واحدة فقط؛ يسمح بعناوين متداخلة.
- `vrf definition` (متعدد البروتوكولات) مقابل `ip vrf` (IPv4 فقط، قديم).
- `vrf forwarding` يحذف عنوان IP الحالي.
- VRF-Lite = VRF بلا MPLS، ويحتاج Interface/Interface فرعية/Tunnel لكل VRF على كل Link.
- RD مطلوب عملياً مع MP-BGP، وRT للاستيراد والتصدير.
- كل أوامر التحقق تحتاج `vrf NAME`: `show ip route vrf`، `ping vrf`.
- `ip route vrf X ... global` يسرب مساراً يُحل عبر الجدول العام.

#### أسئلة مراجعة

1. مهندس أدخل `ip address` ثم `vrf forwarding RED` على Interface، ثم وجد أن الـ Neighbors سقطوا. لماذا؟
   <details><summary>الإجابة</summary>إسناد الـ Interface إلى VRF حذف عنوانها، فلم تعد الـ Interface تحمل IP. يجب إعادة إدخال العنوان بعد `vrf forwarding`.</details>
2. `ping 10.1.10.1` يفشل، لكن `show ip route vrf CUST-A` يظهر المسار. ما الخطأ؟
   <details><summary>الإجابة</summary>الأمر بلا `vrf` يبحث في الجدول العام؛ الصحيح `ping vrf CUST-A 10.1.10.1`.</details>
3. لماذا يمكن أن تحمل VRF CUST-A وVRF CUST-B الشبكة 10.0.10.0/24 نفسها على الـ Router نفسه دون تعارض؟
   <details><summary>الإجابة</summary>لأن لكل VRF Routing Table وتمرير مستقلاً، والـ Packets تُوجه بجدول VRF Interface الدخول فقط.</details>
4. ما الفرق بين `vrf definition` و`ip vrf`؟
   <details><summary>الإجابة</summary>`vrf definition` صيغة حديثة متعددة البروتوكولات تتطلب تفعيل `address-family ipv4/ipv6`؛ `ip vrf` صيغة قديمة لـ IPv4 فقط.</details>
5. كيف تجعل VRF GUEST تستخدم الإنترنت الموجود في الجدول العام بـ Static Route؟ وما الذي تحتاجه أيضاً؟
   <details><summary>الإجابة</summary>`ip route vrf GUEST 0.0.0.0 0.0.0.0 <next-hop> global`، وتحتاج مساراً عائداً من الجدول العام إلى شبكة الضيوف أو NAT مدركاً للـ VRF.</details>
6. ما حدود VRF-Lite مقارنة بـ MPLS L3VPN عند 20 VRF وعشرة مواقع؟
   <details><summary>الإجابة</summary>تحتاج Interface فرعية أو Tunnel وSession توجيه لكل VRF على كل Link (عشرات أو مئات الـ Interfaces والـ Sessions)، بينما L3VPN ينقل كل VRFs على Link واحد وSession MP-BGP واحدة بالـ Tags.</details>

#### اللابات وبنك الأسئلة

- [Lab 08-01: VRF-Lite لعميلين مع GRE فوق IPsec وIPsec VTI](../../../ccnp-enterprise/encor/08-vrf-gre-and-ipsec/labs/encor-lab-08-01-vrf-lite-gre-ipsec-vti/README.md) — المستوى المتقدم.
- [Lab ENARSI 08-01: VRF-Lite بعناوين متداخلة وMPLS L3VPN](../../../ccnp-enterprise/enarsi/08-vrf-and-mp-bgp/labs/enarsi-lab-08-01-vrf-lite-and-l3vpn/README.md) — المستوى المتقدم.
- [وحدة ENCOR 08: VRF وGRE وIPsec](../../../ccnp-enterprise/encor/08-vrf-gre-and-ipsec/README.md)، و[وحدة ENARSI 08: VRF وMP-BGP](../../../ccnp-enterprise/enarsi/08-vrf-and-mp-bgp/README.md).
- مراجعة CCNA: [1.12 أساسيات الافتراضية وVRF](../ccna-200-301-v1.1/01-network-fundamentals.md#topic-1.12).
- بنك الأسئلة: [23 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/encor-350-401-v1.2/2.2.a.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).

<a id="topic-2.2.b"></a>
### 2.2.b — أنفاق GRE وIPsec (GRE and IPsec tunneling)

#### الشرح

هذا الموضوع الثاني في الهدف 2.2 (إعداد تقنيات افتراضية مسار البيانات والتحقق منها). **الـ Tunnel** يأخذ Packet كاملة ويضعها داخل Packet جديدة لها عنوانا مصدر ووجهة هما طرفا الـ Tunnel، فتعبر الـ Packet الأصلية شبكة لا تعرف عناوينها (مثل الإنترنت) وكأن طرفي الـ Tunnel متصلان بـ Link مباشر. هذا «Link افتراضي» فوق شبكة حقيقية، ولذلك يقع تحت الافتراضية.

**GRE (Generic Routing Encapsulation)**

- معيار RFC 2784 (والامتدادات الاختيارية للمفتاح ورقم التسلسل في RFC 2890). يُحمل فوق IP برقم البروتوكول **47**.
- يضيف IP Header خارجياً (20 بايتاً) وGRE Header أساسياً (4 بايتات) = **24 بايتاً** فوق IPv4، وتزيد إن فُعل المفتاح أو المجموع الاختباري.
- يغلف **أي بروتوكول طبقة ثالثة**، ويحمل **الـ Multicast**، فتعمل الـ Routing Protocols (OSPF وEIGRP) عبره. وهذه ميزته الأساسية على IPsec وحده.
- **لا يوفر تشفيراً ولا مصادقة ولا سلامة بيانات**؛ الـ Packet الداخلية مقروءة لمن يلتقطها.
- الـ Tunnel يصبح `up/up` بمجرد أن تكون Interface المصدر قائمة ويوجد مسار إلى الوجهة، حتى لو كان الطرف الآخر معطلاً. لذلك تُستخدم **رسائل البقاء (Keepalives)** مثل `keepalive 10 3` لاكتشاف موت الطرف البعيد (على GRE Tunnel نقطة إلى نقطة).
- **التوجيه التكراري (Recursive routing):** إذا تعلم الـ Router المسار إلى **وجهة الـ Tunnel** عبر الـ Tunnel نفسه (مثلاً لأن OSPF يعمل على الـ Tunnel وعلى الـ Interface الفيزيائية ويعلن شبكة الطرف البعيد)، يدخل في Loop، فيسقط الـ Tunnel برسالة `%TUN-5-RECURDOWN`. الحل فصل توجيه الطبقة التحتية (Static Route أو افتراضي للإنترنت) عن توجيه الغطاء (IGP على الـ Tunnel فقط)، أو وضع الطبقة التحتية في VRF خاصة (Front-door VRF).
- **MTU:** مع 24 بايتاً إضافية، الحد الأقصى للـ Packet الداخلية 1476 على Link 1500، والممارسة الشائعة `ip mtu 1400` و`ip tcp adjust-mss 1360` لترك هامش لـ IPsec أيضاً.

**IPsec**

IPsec Frame معايير (RFC 4301 وما يتبعه) يوفر **السرية (Confidentiality)** بالتشفير، و**سلامة البيانات (Integrity)**، و**مصادقة المصدر (Authentication)**، و**منع إعادة الإرسال (Anti-replay)**.

| العنصر | الخيارات |
|---|---|
| البروتوكول | **ESP** (رقم 50): تشفير + سلامة، وهو المستخدم عملياً؛ **AH** (رقم 51): سلامة ومصادقة دون تشفير، ولا يعمل عبر NAT لأنه يحمي IP Header |
| الوضع | **Tunnel mode**: IP Header جديد يغلف الـ Packet الأصلية كاملة (بين المواقع، وVTI)؛ **Transport mode**: يُبقي IP Header الأصلي ويحمي الـ Payload فقط (شائع مع GRE لأن GRE أضاف Header خارجياً أصلاً) |
| تبادل المفاتيح | **IKEv1**: المرحلة 1 (Main mode بست رسائل، أو Aggressive بثلاث) تبني ISAKMP SA، والمرحلة 2 (Quick mode بثلاث رسائل) تبني IPsec SAs؛ **IKEv2** (RFC 7296): التبادلان IKE_SA_INIT وIKE_AUTH بأربع رسائل، مع NAT-T وكشف الطرف الميت مدمجين، وهو المفضل حديثاً |
| الـ Ports | IKE على UDP 500، وعند اكتشاف NAT ينتقل IKE وESP إلى UDP 4500 (NAT-T) |
| الخوارزميات الموصى بها | AES-GCM أو AES-CBC مع SHA-256 فأعلى، ومجموعات DH 14 و19 و20 و21؛ تجنب DES و3DES وMD5 ومجموعات DH 1 و2 و5 |
| المصادقة | مفتاح مشترك مسبقاً (PSK) أو شهادات رقمية (PKI) |

نتيجة IKE هي **Links أمان (Security Associations — SAs)**: ISAKMP/IKE SA واحدة ثنائية الاتجاه للتحكم، واثنتان على الأقل من IPsec SAs أحاديتي الاتجاه (واردة وصادرة)، لكل منها **SPI** خاص.

**نماذج الإعداد على IOS XE:**

| | خريطة التشفير (Crypto map) | حماية الـ Tunnel / VTI |
|---|---|---|
| النوع | مبنية على الـ Policy (Policy-based) | مبنية على التوجيه (Route-based) |
| اختيار الحركة | قائمة ACL «الحركة المهمة» | كل ما يُوجه إلى Interface الـ Tunnel |
| مكان التطبيق | الـ Interface الفيزيائية الخارجة | Interface الـ Tunnel |
| الـ Routing Protocols والـ Multicast | لا (إلا مع GRE) | نعم |
| ميزات لكل Tunnel (QoS، ACL، VRF، NAT) | صعبة | طبيعية لأنه Interface |
| الاستخدام | قديم، أو للتوافق مع أجهزة أخرى | الحديث، وأساس DMVPN وFlexVPN |

وضمن نموذج الحماية خياران: **GRE فوق IPsec** (`tunnel mode gre ip`، وهو الافتراضي، مع `tunnel protection ipsec profile`) ويحمل الـ Multicast وأي بروتوكول؛ و**VTI الأصلي** (`tunnel mode ipsec ipv4`) بلا GRE Header، فيوفر 4 بايتات ويحمل IPv4 Packets فقط (unicast وmulticast، فتعمل عليه الـ Routing Protocols مثل OSPF)، لكنه لا يحمل بروتوكولات أخرى كما يفعل GRE، ويستخدم IPsec بوضع Tunnel.

```mermaid
sequenceDiagram
    participant HQ as "HQ-R1 203.0.113.1"
    participant BR as "BR1-R1 203.0.113.5"
    Note over HQ,BR: IKEv2 IKE_SA_INIT (UDP 500): الخوارزميات + DH + Nonces + كشف NAT
    HQ->>BR: IKE_SA_INIT request
    BR-->>HQ: IKE_SA_INIT response
    Note over HQ,BR: IKE_AUTH (مشفر): الهوية + المصادقة + أول Child SA
    HQ->>BR: IKE_AUTH request
    BR-->>HQ: IKE_AUTH response
    Note over HQ,BR: IKE SA + زوج IPsec SAs (SPI وارد وصادر)
    HQ->>BR: ESP [GRE [IP OSPF/بيانات]]
```

#### مثال عملي

**GRE فوق IPsec بـ IKEv2 في VRF الـ Client A** (IOS XE، الطبقة التحتية في الجدول العام):

```text
crypto ikev2 proposal PROP-AES256
 encryption aes-cbc-256
 integrity sha256
 group 14
crypto ikev2 policy POL-1
 proposal PROP-AES256
crypto ikev2 keyring KR-BR1
 peer BR1
  address 203.0.113.5
  pre-shared-key CHANGE_ME_LAB_ONLY
crypto ikev2 profile IKEV2-BR1
 match identity remote address 203.0.113.5 255.255.255.255
 authentication remote pre-share
 authentication local pre-share
 keyring local KR-BR1
!
crypto ipsec transform-set TS-GRE esp-aes 256 esp-sha256-hmac
 mode transport
crypto ipsec profile PROF-GRE
 set transform-set TS-GRE
 set ikev2-profile IKEV2-BR1
!
interface Tunnel10
 vrf forwarding CUST-A
 ip address 172.16.10.1 255.255.255.252
 ip mtu 1400
 ip tcp adjust-mss 1360
 tunnel source GigabitEthernet0/0
 tunnel destination 203.0.113.5
 tunnel protection ipsec profile PROF-GRE
!
ip route 0.0.0.0 0.0.0.0 203.0.113.2
```

لاحظ: الـ Tunnel في VRF CUST-A، لكن `tunnel source` و`tunnel destination` يُحلان في الجدول العام (الـ Default Route الأخير)، وهذا يمنع التوجيه التكراري لأن OSPF الخاص بالـ Client لا يعرف شيئاً عن 203.0.113.0. وفي الصيغة القديمة بـ IKEv1 تُستبدل أوامر IKEv2 بـ `crypto isakmp policy` و`crypto isakmp key`.

**VTI الأصلي للـ Client B:** يكفي تغيير وضع الـ Tunnel وملف IPsec بوضع Tunnel (`PROF-VTI` ملف آخر بمجموعة تحويل بالوضع الافتراضي Tunnel، وملف IKEv2 يطابق الـ Peer 198.51.100.2، بالأسلوب نفسه أعلاه):

```text
interface Tunnel20
 vrf forwarding CUST-B
 ip address 172.16.20.1 255.255.255.252
 tunnel source Loopback100
 tunnel mode ipsec ipv4
 tunnel destination 198.51.100.2
 tunnel protection ipsec profile PROF-VTI
```

**حساب الحجم:** Packet داخلية 1400 بايت في GRE فوق IPsec (Transport، ESP بـ AES-CBC-256 وSHA-256): GRE يضيف 4 → 1404، ثم ذيل ESP (بايتان) والحشو حتى مضاعف 16 → 1408، ثم Header ESP 8 وIV 16 وICV 16 وHeader IP 20: المجموع **1468** بايتاً < 1500. أما لو تُركت الـ Packet الداخلية 1476 (حد GRE وحده) فيصبح المجموع 1548 وتُجزأ. أقصى Packet داخلية لا تُجزأ بهذه الخوارزميات 1434 بايتاً، فاختيار 1400 يترك هامشاً، و`adjust-mss 1360` = 1400 − 40 (IP Header وTCP).

**التحقق (مخرجات تمثيلية مختصرة):**

```text
HQ-R1# show crypto ikev2 sa
 IPv4 Crypto IKEv2  SA
Tunnel-id Local                 Remote                fvrf/ivrf            Status
1         203.0.113.1/500       203.0.113.5/500       none/CUST-A          READY
      Encr: AES-CBC, keysize: 256, PRF: SHA256, Hash: SHA256, DH Grp:14, Auth sign: PSK, Auth verify: PSK

HQ-R1# show crypto ipsec sa interface Tunnel10 | include pkts|spi|mode
    #pkts encaps: 1204, #pkts encrypt: 1204, #pkts digest: 1204
    #pkts decaps: 1198, #pkts decrypt: 1198, #pkts verify: 1198
      current outbound spi: 0x9C1A22F1(2618958577)
        in use settings ={Transport, }

HQ-R1# show interfaces Tunnel10 | include protocol|Tunnel protocol
Tunnel10 is up, line protocol is up
  Tunnel protocol/transport GRE/IP
```

عدادات التشفير وفك التشفير تزيد في الاتجاهين، والوضع Transport كما أُعد، والـ Tunnel GRE/IP. وفي IKEv1 يقابل الأمر الأول `show crypto isakmp sa` والحالة السليمة `QM_IDLE`.

#### الأخطاء الشائعة

- **التوجيه التكراري:** إعلان شبكة الطبقة التحتية داخل IGP الذي يعمل على الـ Tunnel.
- **ظن أن GRE يشفر.** GRE وحده نص مكشوف.
- **إهمال MTU وMSS**: الـ Packets الصغيرة تعمل والكبيرة تعلق.
- **عدم تطابق مقترحات IKE أو المفتاح المشترك** فتبقى المرحلة الأولى عالقة (`MM_NO_STATE` في IKEv1).
- **عدم تطابق قوائم الحركة المهمة** في خرائط التشفير بين الطرفين (يجب أن تكون مرآة)، فتفشل المرحلة الثانية.
- **استخدام AH عبر NAT** فيفشل لأن NAT يغير IP Header المحمي.
- **حجب UDP 500 و4500 وبروتوكول ESP** على Firewall في الطريق.
- **الاعتماد على حالة `up/up` لـ GRE Tunnel** دون keepalive أو Routing Protocol يكشف موت الطرف الآخر.

#### استكشاف الأعطال

1. **الطبقة التحتية:** `ping 203.0.113.5 source GigabitEthernet0/0`؛ بدونها لا شيء يعمل.
2. **حالة الـ Tunnel:** `show interfaces tunnel 10`؛ إن ظهر `%TUN-5-RECURDOWN` فراجع كيف يُتعلم مسار الوجهة (`show ip route 203.0.113.5`).
3. **IKE:** `show crypto ikev2 sa` أو `show crypto isakmp sa`؛ إن لم تتكون، استخدم `debug crypto ikev2` أو `debug crypto isakmp` في الـ Lab، وقارن المقترحات والمفتاح والهوية.
4. **IPsec:** `show crypto ipsec sa`؛ زيادة encaps مع بقاء decaps صفراً تعني أن الحركة تُشفر وتخرج ولا يعود شيء (مشكلة في الطرف الآخر أو توجيهه أو Firewall)؛ أخطاء `verify` أو `replay` تشير إلى مشكلات سلامة أو ترتيب.
5. **الـ Session كاملة:** `show crypto session detail`.
6. **الحجم:** `ping vrf CUST-A 10.1.10.1 size 1400 df-bit` لاختبار المسار دون تجزئة.

#### نقاط مهمة للامتحان

- GRE: بروتوكول IP 47، يضيف 24 بايتاً، يحمل الـ Multicast والـ Routing Protocols، ولا يشفر.
- `%TUN-5-RECURDOWN` = توجيه تكراري؛ افصل توجيه الطبقة التحتية عن الغطاء.
- ESP = 50 (تشفير وسلامة)، AH = 51 (سلامة فقط، لا يعبر NAT)؛ IKE على UDP 500، وNAT-T على UDP 4500.
- IKEv1: المرحلة 1 (Main 6 رسائل / Aggressive 3) ثم المرحلة 2 (Quick mode)؛ IKEv2: IKE_SA_INIT + IKE_AUTH بأربع رسائل.
- Tunnel mode يضيف IP Header جديداً، وTransport mode يحمي الـ Payload فقط ويُستخدم عادة مع GRE.
- VTI (`tunnel mode ipsec ipv4`) و`tunnel protection` مبنيان على التوجيه ويفضلان على خريطة التشفير.
- `ip mtu 1400` و`ip tcp adjust-mss 1360` قيمتان شائعتان على الـ Tunnels المشفرة.

#### أسئلة مراجعة

1. مهندس يريد تشغيل OSPF بين موقعين عبر الإنترنت مع تشفير. لماذا لا تكفي خريطة تشفير وحدها على الـ Interface الفيزيائية؟
   <details><summary>الإجابة</summary>لأن OSPF يستخدم الـ Multicast، وخريطة التشفير تحمي حركة unicast المطابقة لـ ACL فقط. الحل GRE فوق IPsec أو VTI (حيث تعمل الـ Routing Protocols على Interface الـ Tunnel).</details>
2. GRE Tunnel يتذبذب كل دقيقة مع `%TUN-5-RECURDOWN`. ما السبب والحل؟
   <details><summary>الإجابة</summary>الـ Router تعلم المسار إلى وجهة الـ Tunnel عبر الـ Tunnel نفسه (غالباً لأن IGP على الـ Tunnel يعلن شبكة الطبقة التحتية). الحل Static Route للطبقة التحتية، وعدم إعلان شبكاتها في IGP الـ Tunnel، أو استخدام Front-door VRF.</details>
3. `show crypto ipsec sa` يظهر `#pkts encaps: 500` و`#pkts decaps: 0`. ما الذي تستنتجه؟
   <details><summary>الإجابة</summary>الحركة تُشفر وتُرسل، لكن لا يعود شيء عبر SA: الطرف الآخر لا يستقبل أو لا يوجه الرد عبر الـ Tunnel، أو Firewall يحجب ESP/UDP 4500 في اتجاه العودة.</details>
4. لماذا يُختار Transport mode غالباً مع GRE فوق IPsec؟
   <details><summary>الإجابة</summary>لأن GRE أضاف IP Header خارجياً بعنواني طرفي الـ Tunnel أصلاً، فوضع Tunnel يضيف Header ثانياً بلا فائدة (20 بايتاً إضافية).</details>
5. ما الفرق في الإعداد بين GRE Tunnel فوق IPsec وVTI Tunnel الأصلي على IOS XE؟
   <details><summary>الإجابة</summary>GRE فوق IPsec يبقي الوضع الافتراضي `tunnel mode gre ip` مع `tunnel protection ipsec profile`؛ VTI يستخدم `tunnel mode ipsec ipv4` مع ملف IPsec بوضع Tunnel، بلا GRE Header، ويحمل IPv4 فقط (unicast وmulticast) دون بروتوكولات أخرى.</details>
6. فرع خلف NAT لدى مزود الإنترنت. أي Port سيستخدمه IPsec بعد الاكتشاف، ولماذا لا يعمل AH؟
   <details><summary>الإجابة</summary>UDP 4500 (NAT-T) يغلف ESP. AH يحمي حقول IP Header، وNAT يغير العنوان، فيفشل تحقق السلامة.</details>

#### اللابات وبنك الأسئلة

- [Lab 08-01: VRF-Lite لعميلين مع GRE فوق IPsec وIPsec VTI](../../../ccnp-enterprise/encor/08-vrf-gre-and-ipsec/labs/encor-lab-08-01-vrf-lite-gre-ipsec-vti/README.md) — المستوى المتقدم.
- [Lab ENARSI 07-01: DMVPN Phase 3 مع NHRP وحماية IPsec](../../../ccnp-enterprise/enarsi/07-vpn-technologies/labs/enarsi-lab-07-01-dmvpn-phase3/README.md) — المستوى المتقدم.
- [وحدة ENCOR 08: VRF وGRE وIPsec](../../../ccnp-enterprise/encor/08-vrf-gre-and-ipsec/README.md)، و[وحدة ENARSI 07: تقنيات VPN](../../../ccnp-enterprise/enarsi/07-vpn-technologies/README.md).
- مراجعة CCNA: [5.5 شبكات IPsec الافتراضية](../ccna-200-301-v1.1/05-security-fundamentals.md#topic-5.5)، و[L3.4 GRE Tunnels](../ccna-200-301-v1.1/L3-legacy-wan-management.md#legacy-gre-tunnels).
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/encor-350-401-v1.2/2.2.b.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).

<a id="topic-2.3.a"></a>
### 2.3.a — بروتوكول فصل الموقع عن الهوية (LISP)

#### الشرح

هذا الموضوع تحت الهدف 2.3 «صِف مفاهيم افتراضية الشبكة». في IP التقليدي يحمل العنوان معنيين معاً: **من** هو الجهاز (هويته) و**أين** هو (موقعه في الـ Topology). هذا الدمج يسبب مشكلات: إذا انتقل الجهاز تغير عنوانه فتنقطع جلساته؛ والمؤسسة متعددة الاتصال (Multihoming) تُدخل بادئاتها في جداول الإنترنت فتكبر هذه الجداول؛ ونقل الـ Servers بين مراكز البيانات يتطلب مد الطبقة الثانية.

**LISP (Locator/ID Separation Protocol)** يحل ذلك بفصل العنوان إلى فضاءين: صدر أولاً تجريبياً في RFC 6830، ثم صار معياراً في **RFC 9300** (الـ Data Plane) و**RFC 9301** (الـ Control Plane).

| المصطلح | المعنى |
|---|---|
| **EID (Endpoint Identifier)** | هوية الجهاز الطرفي: عنوان IPv4 أو IPv6 (أو MAC في الطبقة الثانية). لا يتغير عند الانتقال، ولا يُعلن في الطبقة التحتية |
| **RLOC (Routing Locator)** | عنوان الـ Router الذي يقف الجهاز خلفه الآن، وهو عنوان قابل للتوجيه في الطبقة التحتية (غالباً Loopback) |
| **ITR (Ingress Tunnel Router)** | يستقبل الـ Packet من موقع LISP، ويبحث عن RLOC الوجهة، ويغلفها |
| **ETR (Egress Tunnel Router)** | يسجل EIDs موقعه، ويستقبل الـ Packets المغلفة ويفك تغليفها |
| **xTR** | جهاز يؤدي ITR وETR معاً، وهو الحالة المعتادة |
| **MS (Map-Server)** | يستقبل تسجيلات ETRs ويحفظ قاعدة الربط EID ← RLOC |
| **MR (Map-Resolver)** | يستقبل طلبات ITRs ويوجهها للإجابة؛ غالباً MS/MR في جهاز واحد |
| **PITR / PETR / PxTR** | Proxy للتعامل مع المواقع غير العاملة بـ LISP: PITR يجذب الحركة من خارج LISP إلى EIDs، وPETR يخرج حركة EIDs إلى الخارج |

**الـ Control Plane — الرسائل** (على UDP **4342**):

1. **Map-Register:** يرسلها ETR إلى MS دورياً، تحمل EID Prefixes وRLOCs الخاصة بها مع الأولوية والوزن، ومصادقة بمفتاح مشترك. ويرد MS بـ **Map-Notify** إن طُلب ذلك.
2. **Map-Request:** يرسلها ITR إلى MR عند وصول Packet لوجهة غير موجودة في **ذاكرة الخرائط (Map-cache)**.
3. يمرر MR/MS الطلب إلى ETR المسجل (أو يجيب MS بالنيابة إن فُعل **Proxy reply**، كما في SD-Access).
4. **Map-Reply:** تحمل الـ RLOC(s) مع مدة صلاحية (TTL)، فيخزنها ITR في Map-cache. وإن لم يكن الـ EID مسجلاً تأتي **Map-Reply سالبة (Negative)** فيوجه ITR الـ Packet أصلياً أو إلى PETR أو يسقطها.
5. **SMR (Solicit-Map-Request):** عند تغير موقع EID، يطلب ETR القديم من ITRs التي تراسله تحديث خرائطها.

هذا نموذج **السحب عند الطلب (Pull / On-demand)**: الـ ITR لا يعرف إلا ما يحتاجه فعلاً، بعكس الـ Routing Protocols التي **تدفع (Push)** كل المسارات لكل الـ Routers. لذلك تبقى جداول الطبقة التحتية صغيرة (Loopbacks فقط).

**الـ Data Plane — الـ Encapsulation** (على UDP **4341**): IP Header خارجي (المصدر RLOC الـ ITR، والوجهة RLOC الـ ETR)، ثم UDP، ثم **LISP Header** بطول 8 بايتات، ثم الـ Packet الأصلية دون تغيير. فوق IPv4 يضيف ذلك 20 + 8 + 8 = **36 بايتاً**. ويحمل LISP Header أعلاماً و**Nonce** و**بتات حالة المحددات (Locator-Status-Bits)** و**معرف المثيل (Instance ID)** بطول 24 بتاً، وهو ما يسمح بفصل الشبكات الافتراضية (VRFs) عبر LISP Fabric واحد.

**الأولوية والوزن (Priority / Weight):** كل RLOC يُسجل بأولوية ووزن. **الأولوية الأقل مفضلة**، وRLOCs بالأولوية نفسها تتقاسم الحركة بنسب أوزانها، والأولوية 255 تعني «لا تستخدم». هكذا يتحقق تعدد الاتصال والـ Load Balancing دون إدخال الـ Prefixes في جداول الآخرين.

**استخدامات LISP:**

- **الـ Control Plane في SD-Access:** عقدة التحكم هي MS/MR، والحواف xTRs، وقاعدة تتبع الأجهزة مبنية على LISP، مع VXLAN-GPO بدل LISP Encapsulation في الـ Data Plane.
- **تنقل الأجهزة والـ VMs (Mobility):** الجهاز يحتفظ بعنوانه بين المواقع ومراكز البيانات.
- **تعدد الاتصال وهندسة الحركة الواردة:** بالأولويات والأوزان.
- **IPv6 فوق IPv4 والعكس:** يمكن أن يكون EID من عائلة وRLOC من أخرى.

```mermaid
sequenceDiagram
    participant H1 as "H1 10.0.10.10"
    participant E1 as "EDGE1 (ITR) RLOC 10.0.0.11"
    participant MS as "CP-BN1 (MS/MR) 10.0.0.1"
    participant E2 as "EDGE2 (ETR) RLOC 10.0.0.12"
    participant H2 as "H2 10.0.20.10"
    E2->>MS: Map-Register IID 4099: 10.0.20.0/24 → 10.0.0.12 (UDP 4342)
    H1->>E1: حزمة إلى 10.0.20.10
    E1->>MS: Map-Request لـ 10.0.20.10
    MS->>E2: تمرير الطلب
    E2-->>E1: Map-Reply: 10.0.20.0/24 → 10.0.0.12 (أولوية 10، وزن 10، TTL)
    E1->>E2: IP 10.0.0.11→10.0.0.12 / UDP 4341 / LISP IID 4099 / الحزمة الأصلية
    E2->>H2: الحزمة بعد فك التغليف
```

#### مثال عملي

**إعداد xTR وMS/MR على IOS XE** (الصيغة الهرمية، من الـ Lab المرتبط). على الحافة EDGE1:

```text
router lisp
 locator-set RLOC
  IPv4-interface Loopback0 priority 10 weight 10
  exit-locator-set
 !
 service ipv4
  itr map-resolver 10.0.0.1
  etr map-server 10.0.0.1 key CHANGE_ME_LAB_ONLY
  etr
  itr
  exit-service-ipv4
 !
 instance-id 4099
  service ipv4
   eid-table default
   database-mapping 10.0.10.0/24 locator-set RLOC
   exit-service-ipv4
  exit-instance-id
 exit-router-lisp
```

وعلى عقدة التحكم CP-BN1:

```text
router lisp
 site FABRIC-SITE
  authentication-key CHANGE_ME_LAB_ONLY
  eid-record instance-id 4099 10.0.10.0/24 accept-more-specifics
  eid-record instance-id 4099 10.0.20.0/24 accept-more-specifics
  exit-site
 service ipv4
  map-server
  map-resolver
  exit-service-ipv4
 exit-router-lisp
```

قراءة الإعداد: `database-mapping` يحدد الـ Prefix التي يسجلها هذا الـ ETR وبأي RLOC؛ و`itr map-resolver` و`etr map-server` يحددان عنوان عقدة التحكم؛ و`eid-record` على MS يحدد الـ Prefixes المسموح بتسجيلها في الموقع، ويجب أن يتطابق المفتاح على الطرفين.

**التحقق بعد `ping` من H1 إلى H2 (مخرجات تمثيلية):**

```text
CP-BN1# show lisp site
Site Name      Last      Up   Who Last             Inst     EID Prefix
               Register       Registered           ID
FABRIC-SITE    00:00:37  yes  10.0.0.11:4342       4099     10.0.10.0/24
               00:00:42  yes  10.0.0.12:4342       4099     10.0.20.0/24

EDGE1# show lisp instance-id 4099 ipv4 map-cache
LISP IPv4 Mapping Cache for LISP 0 EID-table default (IID 4099), 2 entries

0.0.0.0/0, uptime: 00:12:10, expires: never, via static-send-map-request
  Negative cache entry, action: send-map-request
10.0.20.0/24, uptime: 00:00:15, expires: 23:59:44, via map-reply, complete
  Locator    Uptime    State  Pri/Wgt     Encap-IID
  10.0.0.12  00:00:15  up      10/10        -
```

**مثال الأولوية والوزن في موقع متعدد الاتصال:** موقع له xTRان: RLOC-A بأولوية 1 ووزن 70، وRLOC-B بأولوية 1 ووزن 30، وRLOC-C بأولوية 2 ووزن 100. الحركة الواردة تتوزع 70% إلى A و30% إلى B، ولا تذهب إلى C إلا إذا سقط A وB معاً.

#### الأخطاء الشائعة

- **الخلط بين EID وRLOC:** EID هو عنوان الجهاز، وRLOC عنوان الـ Router.
- **إدخال EID Prefixes في IGP الطبقة التحتية:** عندها يجد ITR مساراً عادياً في الـ Routing Table فيوجه الـ Packet أصلياً دون LISP، وتضيع فائدة البروتوكول.
- **مفتاح مختلف بين ETR وMS أو `eid-record` لا يغطي الـ Prefix** فلا يُقبل التسجيل.
- **ظن أن الأولوية الأعلى رقمياً مفضلة**؛ العكس هو الصحيح.
- **نسيان عبء الـ Encapsulation** (36 بايتاً لـ LISP، و50 لـ VXLAN) على MTU.
- **الخلط بين الـ Ports الاثنين:** 4342 للتحكم و4341 للبيانات.

#### استكشاف الأعطال

1. **الطبقة التحتية:** `ping 10.0.0.12 source Loopback0` بين RLOCs، و`show ip route` للتأكد أن Loopbacks معروفة وأن EIDs **ليست** في IGP.
2. **التسجيل:** `show lisp site` على MS؛ `no` في عمود Up يعني فشل التسجيل (مفتاح، أو `eid-record`، أو عنوان MS خاطئ على ETR). وعلى ETR: `show lisp instance-id 4099 ipv4 database` لرؤية ما يُفترض تسجيله، و`show lisp session` للاتصال بـ MS.
3. **الحل:** `show lisp instance-id 4099 ipv4 map-cache` على ITR؛ مدخل سالب للوجهة يعني أن MS لا يعرفها.
4. **البيانات:** التقاط Packets على عقدة وسيطة: يجب أن ترى UDP 4341 بعناوين RLOC خارجية؛ رؤية عناوين EID مباشرة تعني توجيهاً أصلياً.
5. **التنقل:** بعد نقل جهاز تحقق من `show lisp site` (من سجله آخر مرة) ومن تحديث Map-cache لدى ITRs.

#### نقاط مهمة للامتحان

- LISP يفصل الهوية (EID) عن الموقع (RLOC)؛ RFC 9300/9301.
- الأدوار: ITR، وETR، وxTR، وMS، وMR، وPITR/PETR/PxTR.
- التسلسل: Map-Register (ETR ← MS)، ثم Map-Request (ITR ← MR)، ثم Map-Reply، ثم الـ Encapsulation.
- التحكم UDP 4342، والبيانات UDP 4341، وعبء الـ Encapsulation 36 بايتاً فوق IPv4.
- نموذج سحب عند الطلب مع Map-cache، بخلاف الدفع في الـ Routing Protocols.
- الأولوية الأقل مفضلة، والوزن يوزع الحمل بين الأولويات المتساوية.
- Instance ID (24 بتاً) يفصل الشبكات الافتراضية؛ وLISP هو الـ Control Plane في SD-Access.

#### أسئلة مراجعة

1. حاسوب انتقل من موقع إلى آخر واحتفظ بعنوانه 10.0.20.10. أي القيمتين تغيرت في قاعدة LISP، ومن حدّثها؟
   <details><summary>الإجابة</summary>تغير الـ RLOC المرتبط بالـ EID 10.0.20.10؛ حدّثه الـ ETR الجديد بإرسال Map-Register إلى MS، ثم أُخطر ETR القديم وتُحدث ITRs بـ SMR.</details>
2. ITR استقبل Packet لوجهة غير موجودة في Map-cache. ما الرسالة التي يرسلها وإلى أي جهاز؟
   <details><summary>الإجابة</summary>Map-Request إلى Map-Resolver.</details>
3. مهندس أعلن شبكات المستخدمين في IS-IS فوجد أن الحركة لم تعد مغلفة. لماذا؟
   <details><summary>الإجابة</summary>لأن ITR يستخدم LISP فقط عندما لا يجد مساراً أفضل في الـ Routing Table؛ بإعلان EIDs في IGP صار هناك مسار عادي فوُجهت الـ Packets أصلياً.</details>
4. RLOC1 بأولوية 5 ووزن 50، وRLOC2 بأولوية 5 ووزن 50، وRLOC3 بأولوية 1 ووزن 100. إلى أين تذهب الحركة؟
   <details><summary>الإجابة</summary>كلها إلى RLOC3 لأن أولويته الأقل (1) هي المفضلة. RLOC1 وRLOC2 احتياط يتقاسمان الحركة مناصفة إن سقط RLOC3.</details>
5. ما الفائدة من كون LISP «سحباً عند الطلب»؟
   <details><summary>الإجابة</summary>كل ITR يحتفظ فقط بالخرائط التي يحتاجها، وتبقى الطبقة التحتية صغيرة (RLOCs فقط)، فيتوسع الـ Fabric دون أن تحمل كل الأجهزة كل عناوين الأجهزة الطرفية.</details>
6. لماذا لم تستخدم SD-Access Encapsulation بيانات LISP الأصلي؟
   <details><summary>الإجابة</summary>لأن LISP Header لا يحمل SGT ولا يغلف Frames الطبقة الثانية، بينما VXLAN-GPO يحمل VNI وSGT ويدعم الطبقتين؛ فبقي LISP للتحكم فقط.</details>

#### اللابات وبنك الأسئلة

- [Lab 12-01: LISP Fabric فوق طبقة تحتية IS-IS](../../../ccnp-enterprise/encor/12-sd-access/labs/encor-lab-12-01-lisp-fabric-isis-underlay/README.md) — المستوى المتقدم.
- [وحدة ENCOR 08: الافتراضية (قسم LISP)](../../../ccnp-enterprise/encor/08-vrf-gre-and-ipsec/README.md)، و[وحدة ENCOR 12: SD-Access](../../../ccnp-enterprise/encor/12-sd-access/README.md).
- أقسام مرتبطة: [1.3.a عناصر SD-Access](01-architecture.md#topic-1.3.a)، و[2.3.b VXLAN](#topic-2.3.b).
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/encor-350-401-v1.2/2.3.a.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).

<a id="topic-2.3.b"></a>
### 2.3.b — شبكات الطبقة الثانية الافتراضية الموسعة (VXLAN)

#### الشرح

هذا آخر موضوعات الهدف 2.3 (مفاهيم افتراضية الشبكة). **VXLAN (Virtual eXtensible LAN)**، المعرف في **RFC 7348**، يغلف Ethernet Frames من الطبقة الثانية داخل Packets **UDP/IP**، فتمتد شبكة طبقة ثانية افتراضية فوق طبقة تحتية موجّهة بالكامل. ظهر لحل ثلاث مشكلات في مراكز البيانات ثم في الحرم:

1. **حد عدد VLANs:** معرف VLAN بطول 12 بتاً يعطي 4094 شبكة صالحة فقط، وهذا لا يكفي لمزودي السحابة متعددي المستأجرين. **VNI** في VXLAN بطول **24 بتاً**، أي نحو **16 مليون** شبكة (16,777,216).
2. **قيود STP:** مد الطبقة الثانية بـ VLANs يتطلب STP الذي يحجب الـ Links. مع VXLAN تكون الطبقة التحتية موجّهة، فتعمل كل الـ Links بـ **ECMP** ولا يوجد STP بين الـ Switches.
3. **تنقل الـ VMs:** الـ VM يحتفظ بعنوانه وشبكته عند ترحيله إلى Host في رف آخر أو مركز بيانات آخر، لأن شبكته الافتراضية ممتدة فوق IP.

**المكونات:**

| المصطلح | المعنى |
|---|---|
| **VTEP (VXLAN Tunnel Endpoint)** | الجهاز الذي يغلف ويفك الـ Encapsulation؛ له عنوان IP في الطبقة التحتية (Loopback غالباً). قد يكون Switch (VTEP عتادي) أو Switch افتراضياً في مشرف (VTEP برمجي) |
| **NVE (Network Virtualization Edge) interface** | الـ Interface المنطقية على أجهزة Cisco التي تمثل الـ VTEP (`interface nve1`) |
| **VNI (VXLAN Network Identifier)** | رقم الشبكة الافتراضية؛ **L2 VNI** يقابل VLAN/نطاق Bridge، و**L3 VNI** يقابل VRF للتوجيه بين الشبكات |
| **الطبقة التحتية (Underlay)** | شبكة IP موجّهة بين VTEPs (OSPF أو IS-IS أو BGP)، بـ MTU كافٍ وECMP |
| **الغطاء (Overlay)** | الشبكات الافتراضية التي يراها المستخدمون |

**شكل الـ Packet:**

| الطبقة | الحجم | الحقول المهمة |
|---|---|---|
| Ethernet خارجي | 14 بايتاً (+4 مع 802.1Q) | MAC الـ VTEP والـ Next Hop |
| IP خارجي | 20 بايتاً (IPv4) أو 40 (IPv6) | المصدر = VTEP المغلِّف، الوجهة = VTEP البعيد (أو عنوان Multicast) |
| UDP | 8 بايتات | Port الوجهة **4789**؛ Port المصدر مشتق من تجزئة الـ Frame الداخلي لتوفير **إنتروبيا** للـ ECMP |
| VXLAN Header | 8 بايتات | علم I (VNI صالح)، و**VNI** بطول 24 بتاً، وحقول محجوزة |
| الـ Frame الأصلي | — | Ethernet الداخلي (MACs المستخدمين) والـ Payload |

العبء الكلي فوق IPv4 = 14 + 20 + 8 + 8 = **50 بايتاً**، ولذلك يُرفع MTU الطبقة التحتية إلى 1550 على الأقل، وعملياً إلى 9000 أو 9100. ولاحظ أن الـ Frame الداخلي يُحمل Untagged 802.1Q عادة، لأن الـ VNI حل محله.

**التعامل مع حركة BUM** (Broadcast وUnknown unicast وMulticast): الـ Frame الموجه إلى عنوان غير معروف يجب أن يصل إلى كل VTEPs التي تحمل الـ VNI نفسه، وذلك بإحدى طريقتين:

- **الـ Multicast في الطبقة التحتية (Multicast underlay):** كل VNI مرتبط بمجموعة Multicast (مثل 239.1.1.10)، والطبقة التحتية تشغل PIM. فعال لكنه يتطلب بنية Multicast.
- **النسخ عند المدخل (Ingress / Head-end replication):** الـ VTEP المرسل ينسخ الـ Frame ويرسل نسخة unicast إلى كل VTEP بعيد في القائمة. أبسط لكنه يستهلك عرض نطاق أكبر عند المصدر.

**الـ Control Plane:** VXLAN في الأصل Encapsulation بيانات فقط، ويحتاج طريقة لمعرفة «أي MAC خلف أي VTEP»:

| الأسلوب | كيف يتعلم | الملاحظات |
|---|---|---|
| **الـ Flooding والتعلم (Flood and learn)** | من البيانات نفسها كالـ Switch العادي، مع BUM Flooding | بسيط، لكن الـ Flooding يحد من التوسع |
| **BGP EVPN** | بروتوكول تحكم يعلن MAC وIP (النوع 2)، والـ VTEPs المهتمة بكل VNI (النوع 3)، والـ Prefixes (النوع 5) | المعيار في مراكز البيانات الحديثة؛ يدعم كبت ARP والـ Gateway Anycast الموزعة |
| **LISP** | تسجيل وطلب خرائط كما في 2.3.a | يُستخدم في **SD-Access** مع **VXLAN-GPO** |

**VXLAN-GPO في SD-Access:** امتداد يستخدم جزءاً من الحقول المحجوزة لحمل **معرف Policy المجموعة (Group Policy ID)** بطول 16 بتاً، أي الـ SGT، فتنتقل هوية المجموعة داخل كل Packet وتُطبق الـ Policy عند الحافة المستقبلة. هذا هو الفرق بين VXLAN القياسي (RFC 7348) وVXLAN في SD-Access.

```mermaid
flowchart LR
    VM1["VM-A 10.50.0.11<br/>MAC aaaa.0001"] --> L1["Leaf-1 VTEP<br/>NVE 10.0.0.11"]
    L1 -- "Outer IP 10.0.0.11→10.0.0.12<br/>UDP 4789 / VNI 5010" --> SP["Spine (توجيه IP فقط)"]
    SP --> L2["Leaf-2 VTEP<br/>NVE 10.0.0.12"]
    L2 --> VM2["VM-B 10.50.0.12<br/>MAC aaaa.0002"]
```

#### مثال عملي

**VXLAN بالـ Flooding والتعلم مع نسخ عند المدخل بين اثنين من الـ Routers افتراضيين (صيغة تمثيلية على IOS XE لـ Routers Catalyst 8000V؛ الصيغة تختلف بين المنصات، فـ Switches Catalyst 9000 تستخدم عادة EVPN بصيغة `l2vpn evpn`):**

```text
interface Loopback0
 ip address 10.0.0.11 255.255.255.255
!
interface nve1
 no ip address
 source-interface Loopback0
 member vni 5010
  ingress-replication 10.0.0.12
!
bridge-domain 10
 member vni 5010
 member GigabitEthernet2 service-instance 10
!
interface GigabitEthernet2
 no ip address
 service instance 10 ethernet
  encapsulation dot1q 10
  rewrite ingress tag pop 1 symmetric
```

قراءة الإعداد: الـ VTEP يستخدم Loopback0 مصدراً، والـ VNI 5010 مرتبط بنطاق الـ Bridge 10 الذي يضم VLAN 10 على الـ Port المحلي (`rewrite ingress tag pop 1 symmetric` ينزع Tag 802.1Q قبل الـ Encapsulation ويعيده عند الخروج)، وحركة BUM تُنسخ إلى الـ VTEP البعيد 10.0.0.12. والطبقة التحتية يجب أن توصل بين 10.0.0.11 و10.0.0.12 بـ MTU لا يقل عن 1550.

**التحقق (مخرجات تمثيلية):**

```text
VTEP1# show nve vni
Interface  VNI        Multicast-group VNI state  Mode  BD    cfg vrf
nve1       5010       N/A             Up         L2DP  10    CLI N/A

VTEP1# show nve peers
Interface  VNI      Type Peer-IP          RMAC/Num_RTs   eVNI     state flags UP time
nve1       5010     L2DP 10.0.0.12        1              5010       UP   N/A  00:14:02
```

**حساب MTU:** Frame مستخدم بـ Payload 1500 يصبح 1500 + 50 = 1550 بايتاً على الطبقة التحتية (IPv4). مع طبقة تحتية IPv6 يصبح العبء 14 + 40 + 8 + 8 = 70 بايتاً، فالحد 1570. ولهذا توصي التصاميم بـ Jumbo MTU على كل Links الطبقة التحتية.

**مسار الـ Packet الأولى (Flood and learn):** VM-A ترسل ARP (Broadcast) لـ 10.50.0.12. Leaf-1 لا يعرف الوجهة، فيغلف الـ Frame في VNI 5010 وينسخه إلى كل VTEPs في القائمة. Leaf-2 يفك الـ Encapsulation، **ويتعلم** أن MAC aaaa.0001 خلف VTEP 10.0.0.11، ويمرر الـ ARP إلى VM-B. يأتي الرد unicast إلى aaaa.0001، فيغلفه Leaf-2 مباشرة إلى 10.0.0.11، ويتعلم Leaf-1 بدوره MAC aaaa.0002. أما مع BGP EVPN فيُعلن MAC/IP مسبقاً في BGP، ويمكن لـ Leaf-1 أن يجيب ARP محلياً (كبت ARP) دون Flooding.

#### الأخطاء الشائعة

- **MTU 1500 في الطبقة التحتية**: يعمل ping العادي وتفشل النقلات الكبيرة.
- **الخلط بين منفذي VXLAN وLISP**: 4789 لـ VXLAN، و4341 لبيانات LISP.
- **الظن أن VNI ينحصر في 4094** مثل VLAN؛ هو 24 بتاً.
- **إغفال حركة BUM**: نسيان قائمة النسخ أو مجموعة الـ Multicast فلا يصل ARP إلى الـ VTEP البعيد.
- **عدم وصول Loopbacks الـ VTEPs** في الطبقة التحتية فلا تقوم علاقة الـ Peer.
- **الخلط بين VXLAN وVXLAN-GPO**: الحمل الإضافي للـ SGT خاص بـ GPO.
- **اختلاف ربط VNI بالـ VLAN بين طرفين**: VLAN 10 على طرف وVLAN 20 على الآخر لا مشكلة فيه إن كان الـ VNI نفسه، لكن VNI مختلف يفصل الشبكتين.

#### استكشاف الأعطال

1. **الطبقة التحتية:** `ping <VTEP البعيد> source Loopback0` ثم بحجم كبير مع `df-bit`.
2. **حالة NVE:** `show nve interface nve1` و`show nve vni`: هل الـ VNI `Up` ومرتبط بنطاق الـ Bridge/VLAN الصحيح؟
3. **الـ Peers:** `show nve peers`؛ غياب الـ Peer يعني مشكلة في الطبقة التحتية أو في قائمة النسخ/مجموعة الـ Multicast أو في BGP EVPN.
4. **تعلم MAC:** `show bridge-domain 10` أو جدول MAC حسب المنصة، لرؤية عناوين MAC البعيدة مرتبطة بالـ NVE والـ Peer.
5. **في BGP EVPN:** `show bgp l2vpn evpn` للتأكد من وصول مسارات النوع 2 والنوع 3.
6. **التقاط Packets** في الطبقة التحتية: UDP 4789 بعناوين الـ VTEPs، وVNI الصحيح في الـ Header.

#### نقاط مهمة للامتحان

- VXLAN (RFC 7348) يغلف Frames الطبقة الثانية في UDP، وPort الوجهة **4789**.
- VNI بطول **24 بتاً** (~16 مليون شبكة) مقابل 4094 VLAN.
- العبء **50 بايتاً** فوق IPv4 (14 + 20 + 8 + 8)، فيلزم MTU أكبر في الطبقة التحتية.
- VTEP يغلف ويفك الـ Encapsulation، وعلى Cisco تمثله NVE Interface.
- BUM: Multicast في الطبقة التحتية أو نسخ عند المدخل.
- الـ Control Plane: Flooding وتعلم، أو BGP EVPN، أو LISP (في SD-Access).
- VXLAN-GPO يحمل SGT بطول 16 بتاً، وهو الـ Data Plane في SD-Access.

#### أسئلة مراجعة

1. مزود سحابي يحتاج 50,000 شبكة طبقة ثانية معزولة. لماذا لا تكفي VLANs، وكيف يحل VXLAN ذلك؟
   <details><summary>الإجابة</summary>معرف VLAN 12 بتاً يعطي 4094 شبكة فقط؛ VNI في VXLAN 24 بتاً يعطي نحو 16 مليون شبكة.</details>
2. لماذا يُشتق Port المصدر في UDP من تجزئة الـ Frame الداخلي؟
   <details><summary>الإجابة</summary>لتوفير تنوع (إنتروبيا) في الـ Header الخارجي، فتوزع أجهزة الطبقة التحتية التدفقات المختلفة على مسارات ECMP المختلفة بدل وضعها كلها على مسار واحد.</details>
3. طبقة تحتية بلا Multicast. كيف تصل حركة BUM إلى كل VTEPs؟
   <details><summary>الإجابة</summary>بالنسخ عند المدخل (Ingress/Head-end replication): الـ VTEP المرسل يرسل نسخة unicast إلى كل VTEP بعيد في قائمة الـ Peers، أو بإعلانها عبر BGP EVPN مسارات النوع 3.</details>
4. ما الذي يضيفه BGP EVPN مقارنة بالـ Flooding والتعلم؟
   <details><summary>الإجابة</summary>Control Plane يعلن عناوين MAC وIP ومواقعها مسبقاً، فيقل الـ Flooding، ويمكن كبت ARP، وتدعم الـ Gateway Anycast الموزعة والتوجيه بين الشبكات بـ L3 VNI.</details>
5. ما الفرق بين VXLAN القياسي وVXLAN المستخدم في SD-Access؟
   <details><summary>الإجابة</summary>SD-Access يستخدم VXLAN-GPO الذي يحمل في الـ Header معرف Policy المجموعة (SGT، 16 بتاً) إضافة إلى VNI، والـ Control Plane فيه LISP بدل الـ Flooding والتعلم أو EVPN.</details>
6. Frame مستخدم بـ Payload 1500 بايت على طبقة تحتية IPv4. ما أقل MTU لازم على روابطها كي لا تُجزأ الـ Packet؟
   <details><summary>الإجابة</summary>1550 بايتاً (1500 + 50)، ويُنصح عملياً بـ Jumbo MTU مثل 9100.</details>

#### اللابات وبنك الأسئلة

- لا يوجد في المستودع Lab يبني VXLAN (يتطلب Catalyst 9000 أو منصات تدعم NVE)؛ الأقرب [Lab 12-01: LISP Fabric فوق طبقة تحتية IS-IS](../../../ccnp-enterprise/encor/12-sd-access/labs/encor-lab-12-01-lisp-fabric-isis-underlay/README.md) — المستوى المتقدم، الذي يبني الطبقة التحتية وLISP Control Plane ويوثق ما يضيفه VXLAN-GPO.
- [وحدة ENCOR 08: الافتراضية (قسم VXLAN)](../../../ccnp-enterprise/encor/08-vrf-gre-and-ipsec/README.md)، و[وحدة ENCOR 12: SD-Access](../../../ccnp-enterprise/encor/12-sd-access/README.md).
- أقسام مرتبطة: [1.3.a عناصر SD-Access](01-architecture.md#topic-1.3.a)، و[2.3.a LISP](#topic-2.3.a)، و[2.1.c التحويل الافتراضي](#topic-2.1.c).
- بنك الأسئلة: [22 سؤالاً تدريبياً أصلياً لهذا الموضوع](../../../questions/encor-350-401-v1.2/2.3.b.yaml)، وتظهر أيضاً في [محاكي الامتحانات](../../../exam/index.html).
