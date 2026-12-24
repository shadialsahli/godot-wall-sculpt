@tool
extends EditorPlugin

const Geometry = preload("sculpt_mesh.gd")
const Subdivide = preload("subdivide.gd")
const Sculpt = preload("wall_sculpt_3d.gd")
const Inspector = preload("inspector.gd")
const Collision = preload("sculpt_collision.gd")
var data = Geometry.new()
var collision_note := ""
var index_thread: Thread
var pending_data: Geometry
var pending_mesh: Mesh
var blocked_mesh: Mesh
var stroke_collision := true
var stroke_slot: CollisionShape3D
var stroke_root: Node

var inspector: EditorInspectorPlugin
var sculpt: Sculpt
var enabled := false
var message := ""
var face_normal := Vector3.ZERO
var target: MeshInstance3D
var cached_mesh: Mesh
var before: Mesh
var stroke_target: MeshInstance3D
var drawing := false
var changed := false
var anchor := Vector3.ZERO
var grab_plane := Plane()
var grab_source := PackedVector3Array()
var last_stamp := Vector3.INF
var noise := FastNoiseLite.new()
var marker: MeshInstance3D
var marker_mesh := ImmediateMesh.new()
var arabic := true
var stroke_mode := 0

func _enter_tree() -> void:
	noise.seed = 7481
	noise.frequency = 1.0
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	var settings := EditorInterface.get_editor_settings()
	if settings.has_setting("wall_sculpt/language"):
		arabic = settings.get_setting("wall_sculpt/language") == "ar"
	inspector = Inspector.new()
	inspector.host = self
	add_inspector_plugin(inspector)
	get_editor_interface().get_selection().selection_changed.connect(_selection_changed)
	scene_changed.connect(_scene_changed)
	set_input_event_forwarding_always_enabled()
	_selection_changed()

func _exit_tree() -> void:
	_finish()
	if index_thread != null:
		index_thread.wait_to_finish()
		index_thread = null
	_watch_mesh(null)
	if is_instance_valid(marker):
		marker.queue_free()
	get_editor_interface().get_selection().selection_changed.disconnect(_selection_changed)
	remove_inspector_plugin(inspector)
	inspector = null

func _handles(object: Object) -> bool:
	return object is Sculpt

func _scene_changed(_root: Node) -> void:
	_finish()
	if is_instance_valid(marker):
		marker.queue_free()
	marker = null
	_watch_mesh(null)
	_selection_changed()

func _text(ar: String, en: String) -> String:
	return ar if arabic else en

func _selection_changed() -> void:
	_finish()
	_hide_marker()
	enabled = false
	var selected := EditorInterface.get_selection().get_selected_nodes()
	sculpt = selected[0] as Sculpt if selected.size() == 1 else null
	_resolve_target()
	_update_status()

func set_brush_enabled(on: bool) -> void:
	_finish()
	_hide_marker()
	enabled = on and is_instance_valid(sculpt)
	_update_status()
	if enabled and _valid_target() and Geometry.vertex_count(target.mesh) > Geometry.LARGE:
		_sync()

func _resolve_target() -> void:
	var next: MeshInstance3D
	if is_instance_valid(sculpt) and sculpt.is_inside_tree():
		next = sculpt.get_mesh_target()
	if target != next or (not is_instance_valid(target) and cached_mesh != null):
		_finish()
		_hide_marker()
		target = next
		collision_note = ""
		blocked_mesh = null
		_watch_mesh(null)
		enabled = false
		message = ""

func _invalidate_mesh() -> void:
	cached_mesh = null
	_hide_marker()

func _valid_target() -> bool:
	if not is_instance_valid(target) or not target.is_inside_tree() or not target.is_visible_in_tree() or target.mesh == null:
		return false
	var basis := target.global_transform.basis
	var scale_volume := basis.x.length() * basis.y.length() * basis.z.length()
	return scale_volume > 0.0 and absf(basis.determinant()) > scale_volume * 0.000001

func _update_status() -> void:
	if is_instance_valid(target) and not _valid_target():
		message = _text("تأكد من ظهور المجسّم ووجود Mesh ومقياس غير صفري.", "Check mesh visibility, geometry and nonzero scale.")
	elif not _valid_target():
		message = _text("اسحب مجسّمًا إلى Target Mesh، أو أضف عقدة النحت تحت MeshInstance3D، أو أنشئ جدارًا.", "Assign Target Mesh, parent this node to a MeshInstance3D, or create a wall.")
	else:
		var issue: String = Geometry.validation_error(target.mesh, false)
		if not issue.is_empty():
			match issue:
				"bones", "blend_shapes":
					message = _text("هذا الماش يحتوي عظامًا أو أشكال مزج. النحت يدعم المجسمات الثابتة فقط.", "This mesh has bones or blend shapes. Only static meshes are supported.")
				"limit":
					message = _text("الحد 120 ألف رأس و240 ألف مثلث. قلّل التفاصيل أو قسّمه إلى عقد مستقلة.", "Limit: 120,000 vertices or 240,000 triangles. Simplify it or split it into separate nodes.")
				_:
					message = _text("يلزم ArrayMesh أو PrimitiveMesh ثابت ببيانات مثلثات صالحة.", "Use a static ArrayMesh or PrimitiveMesh with valid triangle data.")
			return
		var state := _text("النحت مفعّل: ", "Sculpt ON: ") if enabled else _text("جاهز — فعّل الفرشاة: ", "Ready — enable brush: ")
		message = state + str(target.name) + "\n" + _text("عدد الأسطح: ", "Surfaces: ") + str(target.mesh.get_surface_count()) + _text(" • الرؤوس: ", " • Vertices: ") + str(Geometry.vertex_count(target.mesh))
		if Geometry.vertex_count(target.mesh) <= Geometry.LARGE and Subdivide.longest_edge(target.mesh, target.global_transform.basis) > sculpt.radius * 0.75:
			message += "\n" + _text("التقسيمات كبيرة بالنسبة للفرشاة: استخدم تهيئة المجسم للنحت أولًا.", "Faces are coarse for this brush: prepare the mesh first.")

func _prepare_mesh() -> void:
	_finish()
	_resolve_target()
	if not _valid_target():
		_update_status()
		return
	var prepared: Dictionary = Subdivide.prepare(target.mesh, target.global_transform.basis, sculpt.cell_size)
	if prepared.has("error"):
		match prepared.error:
			"limit":
				message = _text("التقسيم المطلوب يتجاوز حد 120 ألف رأس أو 240 ألف مثلث. ارفع حجم التقسيم أو افصل الجزء المطلوب في برنامج النمذجة. لم يتغير المجسم.", "Requested detail exceeds 120,000 vertices or 240,000 triangles. Increase cell size or separate the desired part in a modeling tool. Mesh unchanged.")
			"custom":
				message = _text("الماش يحتوي قنوات بيانات مخصصة. زِد تقسيماته في برنامج النمذجة للحفاظ عليها. لم يتغير المجسم.", "Mesh has custom data channels. Subdivide in your modeling tool to preserve them. Mesh unchanged.")
			_:
				_update_status()
		return
	if prepared.steps == 0:
		message = _text("التقسيمات كافية للحجم المطلوب. فعّل الفرشاة وابدأ النحت.", "Detail is already sufficient for this cell size. Enable the brush and sculpt.")
		return
	var history := get_undo_redo()
	history.create_action(_text("تهيئة المجسم للنحت", "Prepare mesh for sculpting"), UndoRedo.MERGE_DISABLE, target)
	history.add_do_property(target, "mesh", prepared.mesh)
	history.add_undo_property(target, "mesh", target.mesh)
	if sculpt.auto_collision:
		_record_collision(history, EditorInterface.get_edited_scene_root(), target, Collision.mesh_faces(prepared.mesh), sculpt.collision_target)
	history.commit_action()
	_watch_mesh(null)
	_sync()
	_update_status()

func working() -> bool:
	return index_thread != null

func _process(_delta: float) -> void:
	if index_thread == null or index_thread.is_alive(): return
	index_thread.wait_to_finish()
	index_thread = null
	if pending_mesh != null and is_instance_valid(target) and target.mesh == pending_mesh and is_instance_valid(sculpt):
		data = pending_data
		data.preserve_hard_edges = sculpt.hard_edges
		_watch_mesh(pending_mesh)
		_update_status()
	if pending_mesh != null and pending_mesh.changed.is_connected(_discard_pending):
		pending_mesh.changed.disconnect(_discard_pending)
	pending_data = null
	pending_mesh = null

func _discard_pending() -> void:
	pending_mesh = null

func _sync() -> bool:
	if not _valid_target() or working(): return false
	data.preserve_hard_edges = sculpt.hard_edges
	if target.mesh == cached_mesh: return true
	if target.mesh == blocked_mesh: return false
	if not Geometry.supported(target.mesh):
		blocked_mesh = target.mesh
		if not blocked_mesh.changed.is_connected(_clear_blocked): blocked_mesh.changed.connect(_clear_blocked, CONNECT_ONE_SHOT)
		_update_status()
		return false
	if Geometry.vertex_count(target.mesh) > Geometry.LARGE:
		pending_data = Geometry.new()
		pending_mesh = target.mesh
		pending_mesh.changed.connect(_discard_pending, CONNECT_ONE_SHOT)
		pending_data.read_surfaces(pending_mesh)
		index_thread = Thread.new()
		if index_thread.start(pending_data.index_geometry) != OK:
			index_thread = null
			pending_mesh.changed.disconnect(_discard_pending)
			pending_mesh = null
			pending_data = null
			blocked_mesh = target.mesh
			message = _text("تعذّر تجهيز المجسّم.", "Could not start mesh indexing.")
		return false
	data.load_mesh(target.mesh)
	_watch_mesh(target.mesh)
	return true

func _clear_blocked() -> void:
	blocked_mesh = null

func _watch_mesh(mesh: Mesh) -> void:
	if cached_mesh != null and cached_mesh.changed.is_connected(_invalidate_mesh):
		cached_mesh.changed.disconnect(_invalidate_mesh)
	cached_mesh = mesh
	if mesh != null and not mesh.changed.is_connected(_invalidate_mesh):
		mesh.changed.connect(_invalidate_mesh, CONNECT_ONE_SHOT)

func _pick(camera: Camera3D, position: Vector2) -> Dictionary:
	var inverse := target.global_transform.affine_inverse()
	var found: Dictionary = data.hit(inverse * camera.project_ray_origin(position), (inverse.basis * camera.project_ray_normal(position)).normalized())
	if not found.is_empty():
		found.point = target.global_transform * found.point
		found.normal = (target.global_transform.basis.inverse().transposed() * found.normal).normalized()
	return found

func _forward_3d_gui_input(camera: Camera3D, event: InputEvent) -> int:
	if not is_instance_valid(sculpt) or not sculpt.is_inside_tree():
		_hide_marker()
		return AFTER_GUI_INPUT_PASS
	_resolve_target()
	if drawing and event is InputEventKey and event.pressed:
		if event.keycode == KEY_ESCAPE:
			_cancel()
			return AFTER_GUI_INPUT_STOP
		if (event.ctrl_pressed or event.meta_pressed) and event.keycode == KEY_Z:
			_finish()
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed and drawing:
		_finish()
		return AFTER_GUI_INPUT_STOP
	if not enabled or not _sync():
		_hide_marker()
		if enabled and working() and event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			return AFTER_GUI_INPUT_STOP
		return AFTER_GUI_INPUT_PASS
	if not event is InputEventMouse:
		return AFTER_GUI_INPUT_PASS
	if event.alt_pressed or (event.button_mask & MOUSE_BUTTON_MASK_RIGHT) != 0 or (event.button_mask & MOUSE_BUTTON_MASK_MIDDLE) != 0:
		_finish()
		_hide_marker()
		return AFTER_GUI_INPUT_PASS
	var found := _pick(camera, event.position)
	if found.is_empty():
		last_stamp = Vector3.INF
		_hide_marker()
	else:
		_show_marker(found.point, found.normal)
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		if found.is_empty():
			return AFTER_GUI_INPUT_STOP
		drawing = true
		changed = false
		before = target.mesh
		stroke_target = target
		stroke_collision = sculpt.auto_collision
		stroke_slot = sculpt.collision_target
		stroke_root = EditorInterface.get_edited_scene_root()
		collision_note = ""
		stroke_mode = 1 if event.shift_pressed else sculpt.brush_mode
		anchor = found.point
		face_normal = found.normal if sculpt.front_only else Vector3.ZERO
		grab_plane = Plane(camera.global_basis.z.normalized(), anchor)
		grab_source = data.vertices.duplicate()
		last_stamp = Vector3.INF
		if stroke_mode != 3:
			_stamp(found.point, event.ctrl_pressed, found.normal)
		return AFTER_GUI_INPUT_STOP
	if drawing and event is InputEventMouseMotion:
		if (event.button_mask & MOUSE_BUTTON_MASK_LEFT) == 0:
			_finish()
			return AFTER_GUI_INPUT_PASS
		if stroke_mode == 3:
			var p: Variant = grab_plane.intersects_ray(camera.project_ray_origin(event.position), camera.project_ray_normal(event.position))
			if p != null:
				if data.grab(grab_source, anchor, target.global_transform, sculpt.radius, p - anchor, sculpt.strength, face_normal):
					_apply_live()
		elif not found.is_empty():
			_stamp(found.point, event.ctrl_pressed, found.normal)
		return AFTER_GUI_INPUT_STOP
	return AFTER_GUI_INPUT_PASS

func _stamp(point: Vector3, reverse: bool, normal: Vector3) -> void:
	var spacing := maxf(sculpt.radius * 0.22, 0.001)
	var start := point if last_stamp == Vector3.INF else last_stamp
	var distance := point.distance_to(start)
	if last_stamp != Vector3.INF and distance < spacing: return
	var steps := clampi(ceili(distance / spacing), 1, 24)
	var facing := normal if sculpt.front_only else Vector3.ZERO
	var moved := false
	# Sample the path in world units. Rebuild the mesh only once per mouse event.
	for i in range(1, steps + 1):
		var sample_point := start.lerp(point, float(i) / steps)
		if data.brush(sample_point, target.global_transform, sculpt.radius, sculpt.strength, stroke_mode, -1.0 if reverse else 1.0, noise, sculpt.frequency, facing):
			moved = true
	last_stamp = point
	if moved: _apply_live()

func _apply_changes() -> void:
	_finish()

func _apply_live() -> void:
	target.mesh = data.build(true)
	_watch_mesh(target.mesh)
	changed = true

func _finish() -> void:
	if not drawing:
		return
	drawing = false
	if changed and is_instance_valid(stroke_target) and data.vertices == grab_source:
		stroke_target.mesh = before
		_watch_mesh(null)
		changed = false
	if changed and is_instance_valid(stroke_target):
		var final_mesh: ArrayMesh = data.build()
		var history := get_undo_redo()
		history.create_action(_text("نحت الجدار", "Sculpt wall"), UndoRedo.MERGE_DISABLE, stroke_target)
		history.add_do_property(stroke_target, "mesh", final_mesh)
		history.add_undo_property(stroke_target, "mesh", before)
		if stroke_collision:
			_record_collision(history, stroke_root, stroke_target, data.face_points, stroke_slot)
		history.commit_action()
		_watch_mesh(final_mesh)
	before = null
	stroke_target = null
	stroke_root = null
	stroke_slot = null
	grab_source = PackedVector3Array()
	changed = false

func _cancel() -> void:
	if drawing and is_instance_valid(stroke_target):
		stroke_target.mesh = before
	drawing = false
	changed = false
	before = null
	stroke_target = null
	stroke_root = null
	stroke_slot = null
	grab_source = PackedVector3Array()
	_watch_mesh(null)
	_hide_marker()

func _record_collision(history: EditorUndoRedoManager, root: Node, mesh: MeshInstance3D, faces: PackedVector3Array, slot: CollisionShape3D, new_wall := false) -> void:
	var issue := Collision.record(history, root, mesh, faces, slot, new_wall)
	match issue:
		"": collision_note = ""
		"multiple": collision_note = _text("يوجد أكثر من هدف للتصادم. حدّد Collision Target لتحديثه.", "Several colliders or meshes. Assign Collision Target to update one.")
		"moving": collision_note = _text("يلزم جسم ثابت لتصادم المثلثات.", "Triangle collision requires a static body.")
		_: collision_note = _text("اختر CollisionShape3D صالحًا تحت StaticBody3D.", "Choose a CollisionShape3D under a StaticBody3D.")

func sync_collision() -> void:
	_finish()
	_resolve_target()
	if not _valid_target() or not Geometry.supported(target.mesh):
		_update_status()
		return
	var history := get_undo_redo()
	history.create_action(_text("تحديث التصادم", "Sync collision"), UndoRedo.MERGE_DISABLE, target)
	var faces: PackedVector3Array = data.face_points if cached_mesh == target.mesh else Collision.mesh_faces(target.mesh)
	_record_collision(history, EditorInterface.get_edited_scene_root(), target, faces, sculpt.collision_target)
	history.commit_action()
	if collision_note == "": collision_note = _text("تم تحديث التصادم.", "Collision updated.")

func _create_wall() -> void:
	_finish()
	var root := EditorInterface.get_edited_scene_root()
	if root == null or not is_instance_valid(sculpt) or not sculpt.is_inside_tree(): return
	var wall := MeshInstance3D.new()
	wall.name = "SculptWall"
	wall.mesh = Geometry.make_wall(Vector3(sculpt.width, sculpt.height, sculpt.depth), sculpt.spacing)
	wall.position.y = sculpt.height * 0.5
	var history := get_undo_redo()
	history.create_action(_text("إضافة جدار", "Add sculpt wall"), UndoRedo.MERGE_DISABLE, sculpt)
	history.add_do_method(sculpt, "add_child", wall, true)
	history.add_do_property(wall, "owner", root)
	history.add_do_property(sculpt, "target_mesh", wall)
	history.add_do_property(sculpt, "collision_target", null)
	history.add_undo_property(sculpt, "collision_target", sculpt.collision_target)
	if sculpt.auto_collision:
		_record_collision(history, root, wall, Collision.mesh_faces(wall.mesh), null, true)
	history.add_do_reference(wall)
	history.add_undo_property(sculpt, "target_mesh", sculpt.target_mesh)
	history.add_undo_method(sculpt, "remove_child", wall)
	history.commit_action()
	_resolve_target()
	set_brush_enabled(true)
	sculpt.notify_property_list_changed()

func _hide_marker() -> void:
	if is_instance_valid(marker):
		marker.visible = false

func _show_marker(point: Vector3, normal: Vector3) -> void:
	var root := get_editor_interface().get_edited_scene_root()
	if root == null:
		return
	if not is_instance_valid(marker):
		marker = MeshInstance3D.new()
		marker.name = "_WallSculptBrushPreview"
		marker.mesh = marker_mesh
		marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = Color(0.15, 0.9, 0.8)
		mat.no_depth_test = true
		marker.material_override = mat
		root.add_child(marker) # No owner: preview is never saved into the scene.
		marker.top_level = true
	marker.visible = true
	marker.global_transform = Transform3D.IDENTITY
	var tangent := normal.cross(Vector3.UP).normalized()
	if tangent.length_squared() < 0.01:
		tangent = normal.cross(Vector3.RIGHT).normalized()
	var bitangent := normal.cross(tangent).normalized()
	marker_mesh.clear_surfaces()
	marker_mesh.surface_begin(Mesh.PRIMITIVE_LINES)
	for i in 64:
		for angle in [TAU * i / 64.0, TAU * (i + 1) / 64.0]:
			marker_mesh.surface_add_vertex(point + normal * 0.005 + sculpt.radius * (tangent * cos(angle) + bitangent * sin(angle)))
	marker_mesh.surface_end()
