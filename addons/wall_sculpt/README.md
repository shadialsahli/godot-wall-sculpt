# Wall Sculpt 1.3.0 · ALSAHLY

## إضافة نود النحت

1. فعّل **Wall Sculpt** من إعدادات المشروع ← الإضافات.
2. حدّد **MeshInstance3D** في شجرة المشهد واضغط **Ctrl+A** ثم ابحث عن **WallSculpt3D** وأضفه كابن. اترك **Target Mesh** فارغًا لاستخدام المجسّم الأب تلقائيًا.
3. إذا أضفت النود في مكان آخر، اسحب المجسّم المطلوب من الشجرة إلى **Target Mesh**. يمكنك أيضًا فتح «إنشاء جدار جديد» ثم «إضافة جدار وربطه» لإنشاء مجسّم مقسّم تابع للنود.
4. اختر نود النحت وحده. من Inspector اختر الفرشاة وحجمها وقوتها، فعّل «تفعيل فرشاة النحت» واسحب بالزر الأيسر على المجسّم. أوقف الفرشاة قبل اختيار مجسّم آخر. يتوقّف النحت تلقائيًا عند تغيير التحديد أو الهدف.
5. احفظ المشهد. تُحفظ إعدادات كل نود والنتيجة على المجسّم المستهدف. يبدأ النحت معطّلًا عند إعادة فتح المشهد. إزالة النود لا تعيد المجسّم لحالته الأصلية.

## الفرش والتحكم

- **تعرّجات طبيعية** تضيف بروزًا وانخفاضًا موضعيًا. زيادة التكرار تصغّر التفاصيل.
- **تنعيم الحواف** يقرّب الرؤوس من جيرانها. قد لا يظهر أثر على سطح مستوٍ.
- **دفع / سحب السطح** يحرّك السطح باتجاه العمودي عليه. اضغط Ctrl لعكس الاتجاه.
- **سحب وثني الأطراف** يحرّك المنطقة في مستوى الشاشة أثناء السحب.
- **حماية الوجه الخلفي** مفعّلة افتراضيًا. تستبعد الرؤوس التي تتجه بعكس وجه الضربة. ألغها للتأثير الكروي القديم. يمكن أن تتأثر الأسطح القريبة ذات الاتجاه نفسه.
- **الحفاظ على الحواف الحادة** يحافظ على فواصل الإضاءة عند الزوايا. ألغِ الخيار للحصول على إضاءة أنعم.
- ابدأ الضربة مع Shift للتنعيم المؤقت. استخدم Esc لإلغاء الضربة الجارية وCtrl+Z للتراجع. استخدم Alt أو الزر الأيمن أو الأوسط للتنقل.

## تجهيز المجسّمات

عند استيراد FBX أو GLB أو glTF إلى مشهدك المحلي، فعّل Editable Children عند الحاجة واختر عقدة MeshInstance3D الفعلية. إذا كان OBJ مستوردًا كمورد Mesh، عيّنه داخل MeshInstance3D. لربط مجسّم داخل مشهد مستورد يفضّل أن تضع نود النحت في مشهدك المحلي وتختار الهدف من Target Mesh.

للمجسّم قليل التفاصيل، جرّب «تهيئة المجسم للنحت» بحجم تقسيم 0.15 لجدار عرضه أربع وحدات. التهيئة تقسّم كل مثلث إلى أربعة حتى يتحقق حجم الحواف المطلوب بوحدات العالم. تشمل المجسّم كله وتحافظ على شكله والخامات وإحداثيات UV وUV2 وألوان الرؤوس. يمكن التراجع عنها. التهيئة ترفض قنوات البيانات المخصّصة لتجنّب فقدانها. النحت العادي يدعمها.

## التصادم والتعامل مع المجسّمات الكبيرة

خيار **تحديث التصادم تلقائيًا** مفعّل افتراضيًا. تتحرك الشبكة أثناء السحب ويُحدّث التصادم عند إفلات الزر، وكذلك بعد التهيئة وإنشاء الجدار. Ctrl+Z يعيد الشكل والتصادم معًا. Esc يلغي الضربة. زر **تحديث التصادم الآن** يعمل حتى لو كان التحديث التلقائي معطلًا.

عند عدم وجود جسم تصادم على المجسّم، تنشئ الأداة StaticBody3D وCollisionShape3D. إذا كان للجدار شكل تصادم ثابت واحد، تستبدل مورده بشبكة مثلثات تطابق النحت وتُبقي طبقات التصادم وإعدادات الجسم. إذا أردت إبقاء تصادم مبسّط يدويًا، عطّل التحديث التلقائي قبل النحت. عند وجود عدة أشكال اختر **Collision Target** من نوع CollisionShape3D تحت StaticBody3D. لا تختَر جزءًا من أجزاء التصادم المولّدة تلقائيًا. التصادم المثلثي مخصّص للأسطح الثابتة، وليس للأجسام الديناميكية.

فوق 30 ألف رأس، تُبنى فهارس المكان في الخلفية. انتظر إشارة الجاهزية قبل أول ضربة. عند إنشاء تصادم كبير توزّع الأداة المثلثات على عدة أشكال داخل جسم ثابت واحد. لا تحرّك أجزاء التصادم أو تفصلها يدويًا. مع كل ضربة تُستبدل الأجزاء المتغيّرة فقط. إذا كان المجسّم بطيئًا، استخدم فرشاة أصغر، أو عطّل تحديث التصادم أثناء العمل واضغط «تحديث التصادم الآن» قبل الحفظ.

## الحدود

- للسطوح المثلثية الثابتة، حتى 120 ألف رأس و240 ألف مثلث عبر جميع أسطح المجسّم. العظام وأشكال المزج غير مدعومة. ارفع حجم التقسيم إذا تجاوز المجسّم الحد.
- يعمل النحت على الرؤوس الموجودة. احفظ مشهدك المحلي بصيغة tscn. يبقى الملف المستورد دون تعديل. لا تُحدّث شبكة الملاحة تلقائيًا ولا تُنقل مستويات التفاصيل LOD الأصلية إلى الشبكة الناتجة.
- لترقية مشروع قديم خذ نسخة احتياطية، أغلق المحرر واستبدل مجلد `addons/wall_sculpt`، ثم أعد فتح المشروع وفعّل الإضافة. تبقى المجسّمات المنحوتة القديمة كما هي. أضف النود للنحت مجددًا.

## English

Enable Wall Sculpt in Project Settings → Plugins. Select a MeshInstance3D in the scene tree, press Ctrl+A and add **WallSculpt3D** as its child. Leave **Target Mesh** empty to use that parent. Alternatively, place the node anywhere in your scene and drag the mesh instance into **Target Mesh**, or use **Create a new wall → Add and link wall**.

Select the sculpt node alone. In the Inspector, switch the language if desired, choose a brush and enable sculpting. Drag with the left mouse button. Settings persist per node. The brush turns off on selection or target changes. Save the local scene to keep the edited mesh. The source file stays intact. Deleting the controller leaves edits in place.

- **Natural roughness** adds local irregularities. Higher frequency produces smaller features.
- **Smooth edges** averages neighboring points. Start a stroke with Shift for temporary smoothing.
- **Push / pull surface** moves the surface along its normals. Ctrl reverses push and roughness.
- **Grab / bend edges** moves the selected area in the plane of the screen.
- **Protect back faces** skips vertices facing away from the hit normal. Nearby faces pointing the same way can still move. Disable it for full spherical influence. Preserve hard edges controls shading across normal splits.
- Esc cancels a stroke. Ctrl+Z undoes a stroke, preparation or wall creation. Right or middle mouse and Alt retain camera controls.

For an imported scene, enable Editable Children if needed. Link the actual MeshInstance3D. For OBJ mesh resources, assign the mesh to a MeshInstance3D first. Use **Prepare mesh** for coarse surfaces. Try a world cell size of 0.15 for a wall four units wide. Preparation subdivides the whole mesh and preserves the shape, materials, UVs and vertex colors. Custom channels prevent preparation and are preserved during ordinary sculpting.

### Collision and large meshes

Auto-update collision is on by default. It runs once at mouse release, after preparation, and when adding a wall. Undo and redo cover the mesh and collision together. Cancel with Esc. Sync collision now also works with automatic updates disabled.

The tool creates a static body if needed. An existing single static shape is replaced with a concave triangle mesh. Disable automatic updates first if you need to keep a simplified collider. For compound bodies, select the intended CollisionShape3D under a StaticBody3D in Collision Target. Large generated collision bodies use several shapes so that local edits can reuse unchanged parts. Leave those parts together and leave Collision Target empty for them.

Above 30,000 vertices, wait for background indexing before the first stroke. For very broad strokes or slower machines, reduce the brush radius or switch off automatic collision updates and sync once before saving.

Static triangle meshes only, up to 120,000 vertices and 240,000 triangles across all surfaces. Bones and blend shapes are unsupported. Rebuild navigation separately. Original LODs are not transferred. Back up your scene before upgrading. Replace the addon folder while the editor is closed and add a controller to edit existing meshes.

## License · الترخيص

MIT License. Copyright (c) 2026 ALSAHLY. See LICENSE. Developed with AI assistance.
ترخيص MIT. حقوق النشر (c) 2026 ALSAHLY. راجع ملف LICENSE. طُوّرت الأداة بمساعدة الذكاء الاصطناعي.
