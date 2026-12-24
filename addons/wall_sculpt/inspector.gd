@tool
extends EditorInspectorPlugin

const Sculpt = preload("wall_sculpt_3d.gd")
const Controls = preload("sculpt_controls.gd")
var host: EditorPlugin

func _can_handle(object: Object) -> bool:
	return object is Sculpt

func _parse_property(object: Object, _type: Variant.Type, name: String, _hint: PropertyHint, _hint_string: String, _usage: int, _wide: bool) -> bool:
	if name != "brush_mode":
		return false
	var controls := Controls.new()
	controls.setup(host, object)
	add_custom_control(controls)
	return true
