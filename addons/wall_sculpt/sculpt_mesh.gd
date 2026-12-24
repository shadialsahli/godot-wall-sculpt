@tool
extends RefCounted
## CPU geometry engine. Coincident vertices share deformation across UV seams.

const MAX_VERTICES := 120000
const MAX_TRIANGLES := 240000
const LARGE := 30000

class Cell:
	var bounds: AABB
	var points: Array[int] = []
	var triangles: Array[int] = []

# Conservative bounds grow as vertices move. A triangle belongs to the cell
# of its first vertex and is included in full, even across a UV seam.
var cells: Array[Cell] = []
var home: Array[Cell] = []
var incident: Array[Array] = []
var dirty := {}
var vertex_normals := PackedVector3Array()
var face_points := PackedVector3Array()
var previous_hard := true
var normals_ready := false

var surfaces: Array = []
var vertices := PackedVector3Array()
var indices := PackedInt32Array()
var groups: Array = []
var vertex_group := PackedInt32Array()
var mesh_name := ""
var preserve_hard_edges := true
var normal_groups := PackedInt32Array()
var normal_group_count := 0
var original_normals := PackedVector3Array()

static func supported(mesh: Mesh) -> bool:
	return validation_error(mesh).is_empty()

static func validation_error(mesh: Mesh, inspect_indices := true) -> String:
	if mesh == null or mesh.get_surface_count() == 0:
		return "empty"
	if mesh is ArrayMesh and mesh.get_blend_shape_count() > 0:
		return "blend_shapes"
	if not (mesh is ArrayMesh or mesh is PrimitiveMesh) or mesh is PointMesh:
		return "type"
	var total := 0
	var corners := 0
	for s in mesh.get_surface_count():
		if mesh is ArrayMesh and mesh.surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES:
			return "triangles"
		if mesh is ArrayMesh and (total + mesh.surface_get_array_len(s) > MAX_VERTICES or corners + mesh.surface_get_array_index_len(s) > MAX_TRIANGLES * 3):
			return "limit"
		var a := mesh.surface_get_arrays(s)
		if a[Mesh.ARRAY_VERTEX] == null or a[Mesh.ARRAY_VERTEX].is_empty():
			return "empty"
		if a[Mesh.ARRAY_BONES] != null and not a[Mesh.ARRAY_BONES].is_empty():
			return "bones"
		var count: int = a[Mesh.ARRAY_VERTEX].size()
		total += count
		if total > MAX_VERTICES:
			return "limit"
		var triangle_count: int = count
		if a[Mesh.ARRAY_INDEX] != null and not a[Mesh.ARRAY_INDEX].is_empty():
			triangle_count = a[Mesh.ARRAY_INDEX].size()
			if corners + triangle_count > MAX_TRIANGLES * 3: return "limit"
			if inspect_indices:
				for index in a[Mesh.ARRAY_INDEX]:
					if index < 0 or index >= count:
						return "indices"
		corners += triangle_count
		if corners > MAX_TRIANGLES * 3: return "limit"
		if triangle_count % 3 != 0:
			return "triangles"
	return ""

static func vertex_count(mesh: Mesh) -> int:
	var total := 0
	for i in mesh.get_surface_count():
		total += mesh.surface_get_array_len(i) if mesh is ArrayMesh else mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX].size()
	return total

func load_mesh(mesh: Mesh) -> void:
	read_surfaces(mesh)
	index_geometry()

func read_surfaces(mesh: Mesh) -> void:

	surfaces.clear()
	vertices = PackedVector3Array()
	indices = PackedInt32Array()
	original_normals = PackedVector3Array()
	mesh_name = mesh.resource_name
	for s in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(s)
		var offset := vertices.size()
		var count: int = arrays[Mesh.ARRAY_VERTEX].size()
		vertices.append_array(arrays[Mesh.ARRAY_VERTEX])
		if arrays[Mesh.ARRAY_NORMAL] != null and not arrays[Mesh.ARRAY_NORMAL].is_empty():
			original_normals.append_array(arrays[Mesh.ARRAY_NORMAL])
		else:
			var empty := PackedVector3Array()
			empty.resize(count)
			original_normals.append_array(empty)
		if arrays[Mesh.ARRAY_INDEX] != null and not arrays[Mesh.ARRAY_INDEX].is_empty():
			for index in arrays[Mesh.ARRAY_INDEX]:
				indices.append(offset + index)
		else:
			for i in count:
				indices.append(offset + i)
		# Preserve custom-channel encodings without carrying compressed vertex flags.
		var flags := 0
		var surface_name := ""
		if mesh is ArrayMesh:
			var format: int = mesh.surface_get_format(s)
			for shift in [Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT, Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT, Mesh.ARRAY_FORMAT_CUSTOM2_SHIFT, Mesh.ARRAY_FORMAT_CUSTOM3_SHIFT]:
				flags |= format & (Mesh.ARRAY_FORMAT_CUSTOM_MASK << shift)
			surface_name = mesh.surface_get_name(s)
		surfaces.append({"arrays": arrays, "offset": offset, "count": count,
			"material": mesh.surface_get_material(s), "name": surface_name, "flags": flags})

# Uses private arrays only. Large meshes run this step on a worker thread.
func index_geometry() -> void:
	groups.clear()
	incident.clear()
	cells.clear()
	home.clear()
	dirty.clear()
	normals_ready = not original_normals.has(Vector3.ZERO)
	previous_hard = true
	vertex_normals = original_normals.duplicate()
	face_points.resize(indices.size())
	var box := AABB(vertices[0], Vector3.ZERO)
	for v in vertices: box = box.expand(v)
	var step := maxf(box.get_longest_axis_size() / 32.0, 0.000001)
	var buckets := {}
	vertex_group.resize(vertices.size())
	var lookup := {}
	for i in vertices.size():
		var key := vertices[i].snapped(Vector3.ONE * 0.00001)
		if not lookup.has(key):
			lookup[key] = groups.size()
			groups.append([])
			incident.append([])
			var address := Vector3i((vertices[i] - box.position) / step)
			if not buckets.has(address):
				var cell := Cell.new()
				cell.bounds = AABB(vertices[i], Vector3.ZERO)
				buckets[address] = cell
				cells.append(cell)
			var bucket: Cell = buckets[address]
			bucket.points.append(groups.size() - 1)
			bucket.bounds = bucket.bounds.expand(vertices[i])
			home.append(bucket)
		var g: int = lookup[key]
		groups[g].append(i)
		vertex_group[i] = g
	for t in range(0, indices.size(), 3):
		var cell := home[vertex_group[indices[t]]]
		cell.triangles.append(t)
		for j in range(t, t + 3):
			var idx := indices[j]
			incident[vertex_group[idx]].append(j)
			face_points[j] = vertices[idx]
			cell.bounds = cell.bounds.expand(vertices[idx])
	normal_groups.resize(vertices.size())
	normal_group_count = 0
	for group in groups:
		if group.size() == 1:
			normal_groups[group[0]] = normal_group_count
			normal_group_count += 1
			continue
		var representatives: Array = []
		for i in group:
			var matched := -1
			for representative in representatives:
				if original_normals[i].dot(original_normals[representative]) > 0.9999:
					matched = normal_groups[representative]
					break
			if matched < 0:
				matched = normal_group_count
				normal_group_count += 1
				representatives.append(i)
			normal_groups[i] = matched


func _normal(g: int, source: PackedVector3Array, split := -1) -> Vector3:
	var normal := Vector3.ZERO
	for j: int in incident[g]:
		if split >= 0 and normal_groups[indices[j]] != split: continue
		var t := j - j % 3
		var p := source[indices[t]]
		normal += (source[indices[t + 2]] - p).cross(source[indices[t + 1]] - p)
	return normal.normalized()

func _update_normals() -> void:
	if not normals_ready or previous_hard != preserve_hard_edges:
		for g in groups.size(): dirty[g] = true
		normals_ready = true
		previous_hard = preserve_hard_edges
	for g: int in dirty:
		if preserve_hard_edges and groups[g].size() > 1:
			for i in groups[g]:
				vertex_normals[i] = _normal(g, vertices, normal_groups[i])
		else:
			var n := _normal(g, vertices)
			for i in groups[g]: vertex_normals[i] = n
	dirty.clear()

func _region(center: Vector3, transform: Transform3D, radius: float) -> AABB:
	return transform.affine_inverse() * AABB(center - Vector3.ONE * radius, Vector3.ONE * radius * 2.0)

func _candidates(region: AABB) -> Array[int]:
	var result: Array[int] = []
	for cell in cells:
		if cell.bounds.intersects(region): result.append_array(cell.points)
	return result

func _record(g: int, point: Vector3) -> void:
	home[g].bounds = home[g].bounds.expand(point)
	for j: int in incident[g]:
		var t := j - j % 3
		var cell := home[vertex_group[indices[t]]]
		cell.bounds = cell.bounds.expand(point)
		face_points[j] = vertices[indices[j]]
		dirty[vertex_group[indices[t]]] = true
		dirty[vertex_group[indices[t + 1]]] = true
		dirty[vertex_group[indices[t + 2]]] = true

func _average(g: int, source: PackedVector3Array) -> Vector3:
	var neighbors := {}
	for j: int in incident[g]:
		var t := j - j % 3
		for k in range(t, t + 3):
			var other := vertex_group[indices[k]]
			if other != g: neighbors[other] = true
	if neighbors.is_empty(): return source[groups[g][0]]
	var avg := Vector3.ZERO
	for n in neighbors: avg += source[groups[n][0]]
	return avg / float(neighbors.size())

func brush(center: Vector3, transform: Transform3D, radius: float, strength: float, mode: int, sign_value: float, noise: FastNoiseLite, frequency: float, facing := Vector3.ZERO) -> bool:
	var moved := false
	var source := vertices
	var inverse := transform.basis.inverse()
	var normal_basis := inverse.transposed()
	for g in _candidates(_region(center, transform, radius)):
		var p: Vector3 = vertices[groups[g][0]]
		var world := transform * p
		var distance := world.distance_to(center)
		if distance >= radius:
			continue
		var normal := (normal_basis * _normal(g, source)).normalized() if mode != 1 or facing != Vector3.ZERO else Vector3.ZERO
		if facing != Vector3.ZERO and normal.dot(facing) <= 0.0: continue
		var w := pow(1.0 - distance / radius, 2.0)
		var delta := Vector3.ZERO
		if mode == 1:
			delta = (_average(g, source) - p) * strength * w * 0.45
		else:
			var amount := strength * radius * 0.08 * w * sign_value
			if mode == 0:
				amount *= noise.get_noise_3dv(world * frequency)
			delta = inverse * (normal * amount)
		if (transform.basis * delta).length_squared() < 1e-16: continue
		for i in groups[g]:
			if vertices[i] != p + delta:
				vertices[i] = p + delta
				moved = true
		_record(g, p + delta)
	return moved

func grab(source: PackedVector3Array, center: Vector3, transform: Transform3D, radius: float, delta_world: Vector3, strength: float, facing := Vector3.ZERO) -> bool:
	var inverse := transform.basis.inverse()
	var normal_basis := inverse.transposed()
	var moved := false
	for g in _candidates(_region(center, transform, radius)):
		var p: Vector3 = source[groups[g][0]]
		var distance := (transform * p).distance_to(center)
		if distance >= radius: continue
		if facing != Vector3.ZERO and (normal_basis * _normal(g, source)).dot(facing) <= 0.0: continue
		var weight := pow(1.0 - distance / radius, 2.0)
		var offset := inverse * delta_world * weight * strength
		for i in groups[g]:
			if vertices[i] != source[i] + offset:
				vertices[i] = source[i] + offset
				moved = true
		_record(g, p + offset)
	return moved

func build(preview := false) -> ArrayMesh:
	_update_normals()
	var result := ArrayMesh.new()
	for s in surfaces.size():
		var info: Dictionary = surfaces[s]
		var result_arrays: Array = info.arrays.duplicate()
		var start: int = info.offset
		var end: int = start + info.count
		result_arrays[Mesh.ARRAY_VERTEX] = vertices.slice(start, end)
		result_arrays[Mesh.ARRAY_NORMAL] = vertex_normals.slice(start, end)
		if not preview: result_arrays[Mesh.ARRAY_TANGENT] = null
		if not preview and result_arrays[Mesh.ARRAY_TEX_UV] != null and not result_arrays[Mesh.ARRAY_TEX_UV].is_empty():
			# Use a temporary standard-channel surface to generate only tangents.
			# Keep all original arrays, ordering and custom-channel formats intact.
			var tangent_arrays := []
			tangent_arrays.resize(Mesh.ARRAY_MAX)
			for channel in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_INDEX]:
				tangent_arrays[channel] = result_arrays[channel]
			var temporary := ArrayMesh.new()
			temporary.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, tangent_arrays)
			var surface := SurfaceTool.new()
			surface.create_from(temporary, 0)
			surface.generate_tangents()
			result_arrays[Mesh.ARRAY_TANGENT] = surface.commit_to_arrays()[Mesh.ARRAY_TANGENT]
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, result_arrays, [], {}, info.flags)
		result.surface_set_material(s, info.material)
		result.surface_set_name(s, info.name)
	result.resource_name = mesh_name
	result.resource_local_to_scene = true
	return result

func hit(origin: Vector3, direction: Vector3) -> Dictionary:
	var best := INF
	var result := {}
	for cell in cells:
		if cell.bounds.grow(0.00001).intersects_ray(origin, direction) == null: continue
		for t in cell.triangles:
			var a := vertices[indices[t]]
			var b := vertices[indices[t + 1]]
			var c := vertices[indices[t + 2]]
			var point: Variant = _ray_triangle(origin, direction, a, b, c)
			if point != null:
				var distance: float = origin.distance_squared_to(point)
				if distance < best:
					best = distance
					result = {"point": point, "normal": (c - a).cross(b - a).normalized()}
	return result

static func _ray_triangle(origin: Vector3, direction: Vector3, a: Vector3, b: Vector3, c: Vector3) -> Variant:
	# FBX can store centimeter-sized vertices under a 100x node scale.
	# A fixed triangle-area epsilon can miss those faces. Use a relative one.
	var edge1 := b - a
	var edge2 := c - a
	var cross_ray := direction.cross(edge2)
	var determinant := edge1.dot(cross_ray)
	var scale := edge1.length() * edge2.length()
	if scale == 0.0 or absf(determinant) <= scale * 0.0000001:
		return null
	var inverse := 1.0 / determinant
	var offset := origin - a
	var u := offset.dot(cross_ray) * inverse
	if u < -0.000001 or u > 1.000001:
		return null
	var cross_offset := offset.cross(edge1)
	var v := direction.dot(cross_offset) * inverse
	if v < -0.000001 or u + v > 1.000001:
		return null
	var distance := edge2.dot(cross_offset) * inverse
	return origin + direction * distance if distance >= 0.0 else null

static func make_wall(size: Vector3, spacing: float) -> ArrayMesh:
	var box := BoxMesh.new()
	box.size = size
	box.subdivide_width = clampi(int(ceil(size.x / spacing)) - 1, 1, 100)
	box.subdivide_height = clampi(int(ceil(size.y / spacing)) - 1, 1, 100)
	box.subdivide_depth = clampi(int(ceil(size.z / spacing)) - 1, 1, 24)
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, box.get_mesh_arrays())
	mesh.resource_local_to_scene = true
	return mesh
