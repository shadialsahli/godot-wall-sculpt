# Wall Sculpt

**ALSAHLY · Godot 4.7.1 – 4.8 · MIT · العربية / English**

Sculpt static meshes in the Godot editor. Use natural roughness, smoothing, push/pull and grab/bend with per-node controls and automatic static collision.

[Godot Asset Store](https://store.godotengine.org/asset/alsahly/wall-sculpt/) · [Download 1.3.0](https://github.com/shadialsahli/godot-wall-sculpt/releases/tag/v1.3.0) · [Manual / دليل الاستخدام](addons/wall_sculpt/README.md) · [Changes / سجل التغييرات](CHANGELOG.md)

## Quick start

1. Extract **WallSculpt-1.3.0.zip** at the project root. Enable Wall Sculpt under **Project → Project Settings → Plugins**.
2. Select a MeshInstance3D in the scene tree. Press Ctrl+A and add **WallSculpt3D** as its child.
3. Select WallSculpt3D. In the Inspector, choose a brush, enable sculpting and drag on the mesh. Use **Prepare mesh** for coarse surfaces. Save the scene to keep your work.

For a separate demo, extract **WallSculpt-1.3.0-Examples.zip** into an empty directory and import its project.godot. Use Test.tscn for a wall and LargeMesh.tscn for a 100,489-vertex surface.

**Upgrading from 1.2?** Back up your scene before replacing the addon. Controls have moved from the dock to the WallSculpt3D Inspector. Automatic collision is on by default and can replace a single existing static collider. Disable it before sculpting to retain a custom shape.

## البدء السريع

1. فك ضغط **WallSculpt-1.3.0.zip** في مجلد مشروعك وفعّل Wall Sculpt من إعدادات المشروع ← الإضافات.
2. حدّد MeshInstance3D في شجرة المشهد واضغط Ctrl+A وأضف **WallSculpt3D** تحته.
3. حدّد نود النحت واختر الفرشاة وفعّلها من Inspector، ثم اسحب على المجسّم. استخدم «تهيئة المجسم للنحت» إذا كانت تفاصيل السطح قليلة واحفظ المشهد عند الانتهاء.

للتجربة المستقلة فك ضغط **WallSculpt-1.3.0-Examples.zip** في مجلد فارغ واستورد project.godot. يتضمّن المشروع جدارًا تجريبيًا في Test.tscn وسطحًا فيه 100,489 رأسًا في LargeMesh.tscn.

**عند الترقية من 1.2** خذ نسخة احتياطية. انتقلت الأدوات من اللوحة الجانبية إلى Inspector الخاص بالنود. التصادم التلقائي مفعّل افتراضيًا وقد يستبدل شكل تصادم ثابتًا موجودًا. عطّله قبل النحت إذا أردت الاحتفاظ بالشكل اليدوي.

## License

[MIT](LICENSE) © 2026 ALSAHLY. Code and documentation developed with AI assistance.
