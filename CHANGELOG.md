# Wall Sculpt 1.3.0

## Sculpt from the Inspector

Add **WallSculpt3D** under a MeshInstance3D. Select the new node, choose a brush in the Inspector and enable sculpting. The parent mesh is detected automatically. To sculpt another mesh, drag it into **Target Mesh**. You can also create a subdivided wall and link it from the Inspector. Each node saves its own settings. Changing the selection or target turns off the brush.

### Brushes

- Natural roughness, smooth edges, push/pull and grab/bend now protect back faces by default. Turn protection off for the previous spherical influence. Nearby faces pointing the same way can still be affected.
- Fast drags sample intermediate points. Empty strokes no longer replace the original primitive or add an undo step. Editing the source mesh refreshes the brush data.
- Use Shift to smooth, Ctrl to reverse push or roughness, Esc to cancel and Ctrl+Z to undo.

### Collision

- **Auto-update collision** runs on mouse release, mesh preparation and wall creation. Undo and redo restore geometry and collision together.
- A missing static collider is created automatically. An existing single static shape may be replaced by triangle collision. Turn the option off to keep a hand-built collider. For compound bodies, choose **Collision Target**. **Sync collision now** also works with automatic updates disabled.
- Large generated colliders reuse unchanged sections. Navigation meshes still need a separate rebuild.

### Larger meshes

The limit is now **120,000 vertices and 240,000 triangles** per mesh, up from 30,000 vertices. Above 30,000 vertices, wait for background indexing before the first stroke. The brush searches nearby regions, updates affected normals and defers tangent generation until release. A large first collision build may briefly pause the editor. The Inspector shows vertex count and preparation checks the subdivision budget before proceeding.

### Upgrading from 1.2

Back up your project, close the editor, replace `addons/wall_sculpt` and enable Wall Sculpt in Project Settings → Plugins. Existing sculpted meshes keep their shape. Add WallSculpt3D to resume editing from the Inspector. Static triangle meshes only. Bones and blend shapes are unsupported.

Tested on Windows with Godot 4.7.1, 4.7.2 and 4.8, including all four brushes on meshes with up to 119,716 vertices. Android hardware remains untested.

---

## النحت من Inspector

أضف **WallSculpt3D** تحت MeshInstance3D، ثم حدّد نود النحت واختر الفرشاة وفعّلها من Inspector. يتعرّف النود على المجسّم الأب تلقائيًا. يمكنك سحب مجسّم آخر إلى **Target Mesh** أو إنشاء جدار مقسّم وربطه مباشرة. تُحفظ إعدادات كل نود على حدة وتتوقّف الفرشاة عند تغيير التحديد أو الهدف.

### الفرش

- فعّلنا حماية الوجه الخلفي افتراضيًا في فرش التعرّجات والتنعيم والدفع والسحب والثني. ألغِ الحماية لاستخدام التأثير الكروي السابق. قد تتأثّر الأسطح القريبة ذات الاتجاه نفسه.
- أضفنا نقاطًا بين حركات الماوس السريعة لتقليل الفجوات. الضربة التي لا تغيّر السطح تحافظ على المجسّم الأصلي ولا تضيف خطوة تراجع. تتجدّد بيانات الفرشاة عند تعديل المجسّم.
- استخدم Shift للتنعيم وCtrl لعكس الدفع أو التعرّجات وEsc للإلغاء وCtrl+Z للتراجع.

### التصادم

- يتحدّث التصادم تلقائيًا عند إفلات زر الماوس وبعد تهيئة المجسّم أو إنشاء جدار. التراجع والإعادة يشملان النحت والتصادم معًا.
- تنشئ الأداة تصادمًا ثابتًا عند الحاجة. إذا كان لديك شكل تصادم ثابت واحد فقد يُستبدل بتصادم مثلثي. عطّل التحديث التلقائي إذا أردت الاحتفاظ بتصادم يدوي. عند وجود عدة أشكال حدّد **Collision Target**. يمكنك استخدام «تحديث التصادم الآن» حتى عند تعطيل التحديث التلقائي.
- يُعاد استخدام الأجزاء التي لم تتغيّر من التصادم الكبير الذي أنشأته الأداة. تبقى إعادة بناء شبكة الملاحة خطوة منفصلة.

### المجسّمات الكبيرة

ارتفع الحد من 30 ألف رأس إلى **120 ألف رأس و240 ألف مثلث** للمجسّم الواحد. فوق 30 ألف رأس، انتظر اكتمال الفهرسة في الخلفية قبل أول ضربة. تبحث الفرشاة في المناطق القريبة وتحدّث اتجاهات السطح المتأثّر، وتؤجّل حساب المماسّات حتى نهاية الضربة. قد يستغرق إنشاء أول تصادم كبير وقتًا قصيرًا. يظهر عدد الرؤوس في Inspector وتتحقق الأداة من حدود التقسيم قبل التهيئة.

### التحديث من 1.2

خذ نسخة احتياطية وأغلق المحرّر واستبدل مجلد `addons/wall_sculpt` ثم فعّل الإضافة من إعدادات المشروع ← الإضافات. تبقى المجسّمات المنحوتة سابقًا على شكلها. أضف WallSculpt3D لمتابعة النحت من Inspector. تدعم الأداة المجسّمات المثلثية الثابتة، ولا تدعم العظام أو أشكال المزج.

اختبرنا الفرش الأربع على Windows في Godot 4.7.1 و4.7.2 و4.8، ووصلنا إلى 119,716 رأسًا. لم نختبرها على هاتف Android فعلي.
