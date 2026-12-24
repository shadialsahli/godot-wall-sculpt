@tool
extends VBoxContainer

var host: EditorPlugin
var sculpt: Node3D
var fields := {}
var labels: Array = []
var status: Label
var enabled: CheckButton
var language: OptionButton
var mode: OptionButton
var last_target: MeshInstance3D
var last_mesh: Mesh
var last_radius := -1.0
var was_valid := false
var last_basis := Basis.IDENTITY
var wall_options: VBoxContainer
var actions: Array[Button] = []

func _label(parent: Control, ar: String, en: String) -> Label:
	var label := Label.new()
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(label)
	labels.append([label, ar, en])
	return label

func _button(parent: Control, ar: String, en: String, callback: Callable) -> Button:
	var button := Button.new()
	button.custom_minimum_size.y = 34
	button.pressed.connect(callback)
	parent.add_child(button)
	labels.append([button, ar, en])
	return button

func _spin(parent: Control, key: String, ar: String, en: String, low: float, high: float, step: float) -> void:
	var row := HBoxContainer.new()
	parent.add_child(row)
	var title := _label(row, ar, en)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var field := SpinBox.new()
	field.min_value = low
	field.max_value = high
	field.step = step
	field.custom_minimum_size = Vector2(94, 30)
	field.value_changed.connect(func(value: float): _change(key, value))
	row.add_child(field)
	fields[key] = field

func _check(key: String, ar: String, en: String) -> void:
	var check := CheckBox.new()
	check.toggled.connect(func(on: bool): _change(key, on))
	add_child(check)
	labels.append([check, ar, en])
	fields[key] = check

func _change(key: String, value: Variant) -> void:
	if not is_instance_valid(sculpt) or sculpt.get(key) == value: return
	host._finish()
	host._hide_marker()
	var history := host.get_undo_redo()
	history.create_action(host._text("إعداد النحت", "Sculpt setting") + " • " + key, UndoRedo.MERGE_DISABLE, sculpt)
	history.add_do_property(sculpt, key, value)
	history.add_undo_property(sculpt, key, sculpt.get(key))
	history.commit_action()

func setup(plugin: EditorPlugin, node: Node3D) -> void:
	host = plugin
	sculpt = node
	add_theme_constant_override("separation", 6)
	language = OptionButton.new()
	language.add_item("العربية")
	language.add_item("English")
	add_child(language)
	language.item_selected.connect(func(i: int):
		host.arabic = i == 0
		EditorInterface.get_editor_settings().set_setting("wall_sculpt/language", "ar" if host.arabic else "en")
		_translate())
	enabled = CheckButton.new()
	labels.append([enabled, "تفعيل فرشاة النحت", "Enable sculpt brush"])
	add_child(enabled)
	enabled.toggled.connect(func(on: bool):
		if host.sculpt == sculpt:
			host.set_brush_enabled(on)
			_refresh_status())
	status = Label.new()
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(status)
	mode = OptionButton.new()
	for i in 4: mode.add_item("")
	mode.item_selected.connect(func(i: int): _change("brush_mode", i))
	add_child(mode)
	_spin(self, "radius", "حجم الفرشاة", "Brush radius", 0.05, 10.0, 0.05)
	_spin(self, "strength", "القوة", "Strength", 0.01, 1.0, 0.01)
	_spin(self, "frequency", "تكرار التعرّجات", "Roughness frequency", 0.1, 20.0, 0.1)
	_check("auto_collision", "تحديث التصادم تلقائيًا", "Auto-update collision")
	actions.append(_button(self, "تحديث التصادم الآن", "Sync collision now", func():
		if host.sculpt == sculpt: host.sync_collision()))
	_check("front_only", "حماية الوجه الخلفي", "Protect back faces")
	_check("hard_edges", "الحفاظ على الحواف الحادة", "Preserve hard edges")
	_label(self, "اسحب للنحت • Shift للتنعيم • Ctrl للعكس • Esc للإلغاء • Ctrl+Z للتراجع", "Drag to sculpt • Shift smooths • Ctrl reverses • Esc cancels • Ctrl+Z undoes")
	add_child(HSeparator.new())
	_spin(self, "cell_size", "حجم التقسيم", "Sculpt cell size", 0.01, 10.0, 0.01)
	actions.append(_button(self, "تهيئة المجسم للنحت", "Prepare mesh", func():
		if host.sculpt == sculpt:
			host._prepare_mesh()
			status.text = host.message))
	var toggle := _button(self, "إنشاء جدار جديد…", "Create a new wall…", func(): wall_options.visible = not wall_options.visible)
	toggle.toggle_mode = true
	wall_options = VBoxContainer.new()
	add_child(wall_options)
	wall_options.hide()
	_spin(wall_options, "width", "العرض", "Width", 0.2, 10.0, 0.1)
	_spin(wall_options, "height", "الارتفاع", "Height", 0.2, 10.0, 0.1)
	_spin(wall_options, "depth", "السماكة", "Thickness", 0.1, 2.0, 0.05)
	_spin(wall_options, "spacing", "حجم التقسيم", "Cell size", 0.1, 0.5, 0.05)
	actions.append(_button(wall_options, "إضافة جدار وربطه", "Add and link wall", func():
		if host.sculpt == sculpt: host._create_wall()))
	_translate()

func _translate() -> void:
	layout_direction = Control.LAYOUT_DIRECTION_RTL if host.arabic else Control.LAYOUT_DIRECTION_LTR
	language.select(0 if host.arabic else 1)
	for item in labels:
		item[0].text = host._text(item[1], item[2])
	var ar := ["تعرّجات طبيعية", "تنعيم الحواف", "دفع / سحب السطح", "سحب وثني الأطراف"]
	var en := ["Natural roughness", "Smooth edges", "Push / pull surface", "Grab / bend edges"]
	for i in 4: mode.set_item_text(i, host._text(ar[i], en[i]))
	_refresh_status()

func _refresh_status() -> void:
	if host.sculpt != sculpt:
		status.text = host._text("حدّد عقدة النحت وحدها.", "Select the sculpt node alone.")
	else:
		host._update_status()
		status.text = host.message

func _process(_delta: float) -> void:
	if not is_instance_valid(host) or not is_instance_valid(sculpt): return
	var active: bool = host.sculpt == sculpt
	enabled.disabled = not active
	for button in actions: button.disabled = not active
	enabled.set_pressed_no_signal(active and host.enabled)
	if mode.selected != sculpt.brush_mode: mode.select(sculpt.brush_mode)
	for key in fields:
		var field: Control = fields[key]
		if field is SpinBox:
			if not field.get_line_edit().has_focus() and not is_equal_approx(field.value, sculpt.get(key)):
				field.set_value_no_signal(sculpt.get(key))
		else:
			field.set_pressed_no_signal(sculpt.get(key))
	fields.frequency.get_parent().visible = sculpt.brush_mode == 0
	if not active: return
	host._resolve_target()
	if host.drawing: return
	if host.working():
		status.text = host._text("جارٍ تجهيز المجسّم الكبير…", "Indexing large mesh…")
		return
	var current: Mesh = host.target.mesh if is_instance_valid(host.target) else null
	var valid: bool = host._valid_target()
	var basis: Basis = host.target.global_basis if valid else Basis.IDENTITY
	if host.target != last_target or current != last_mesh or last_radius != sculpt.radius or valid != was_valid or basis != last_basis:
		was_valid = valid
		last_basis = basis
		last_target = host.target
		last_mesh = current
		last_radius = sculpt.radius
		_refresh_status()
	status.text = host.message
	if host.collision_note != "": status.text += "\n" + host.collision_note
