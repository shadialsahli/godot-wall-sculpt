@tool
@icon("wall_sculpt.svg")
class_name WallSculpt3D
extends Node3D
## Select this node in the editor to sculpt. The edited mesh lives on the target.
## Drag a MeshInstance3D here, or leave empty to sculpt the parent mesh.
@export var target_mesh: MeshInstance3D
## Optional. Use this to choose a single collider in a compound static body.
@export var collision_target: CollisionShape3D
@export_storage var auto_collision := true
@export_enum("Natural roughness", "Smooth edges", "Push / pull", "Grab / bend") var brush_mode := 0
@export_storage var radius := 0.65
@export_storage var strength := 0.35
@export_storage var frequency := 3.0
@export_storage var front_only := true
@export_storage var hard_edges := true
@export_storage var cell_size := 0.15
@export_storage var width := 4.0
@export_storage var height := 2.5
@export_storage var depth := 0.4
@export_storage var spacing := 0.15

func get_mesh_target() -> MeshInstance3D:
	if is_instance_valid(target_mesh):
		return target_mesh
	return get_parent() as MeshInstance3D
