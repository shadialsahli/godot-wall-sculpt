@tool
extends RefCounted

const Geometry = preload("sculpt_mesh.gd")

static func prepare(mesh: Mesh, basis: Basis, cell_size: float) -> Dictionary:
	if not Geometry.supported(mesh):
		return {"error": "unsupported"}
	for s in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(s)
		for channel in [Mesh.ARRAY_CUSTOM0, Mesh.ARRAY_CUSTOM1, Mesh.ARRAY_CUSTOM2, Mesh.ARRAY_CUSTOM3]:
			if arrays[channel] != null and not arrays[channel].is_empty():
				return {"error": "custom"}
	# Each split quarters triangle area and halves edge length. Reject an
	# impossible request before allocating any of its intermediate meshes.
	var edge := longest_edge(mesh, basis)
	var corners := 0
	for s in mesh.get_surface_count(): corners += _indices(mesh.surface_get_arrays(s)).size()
	var needed := 0
	while edge > cell_size:
		needed += 1
		corners *= 4
		if corners > Geometry.MAX_TRIANGLES * 3 or needed > 8: return {"error": "limit"}
		edge *= 0.5
	var current: Mesh = mesh
	var steps := 0
	while steps < needed:
		var next := split_once(current)
		if next.has("error"):
			return next
		current = next.mesh
		steps += 1
	return {"mesh": current, "steps": steps}

static func longest_edge(mesh: Mesh, basis: Basis) -> float:
	var longest := 0.0
	for s in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(s)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var indices := _indices(arrays)
		for t in range(0, indices.size(), 3):
			for e in 3:
				longest = maxf(longest, (basis * (vertices[indices[t + e]] - vertices[indices[t + (e + 1) % 3]])).length())
	return longest

static func _indices(arrays: Array) -> PackedInt32Array:
	if arrays[Mesh.ARRAY_INDEX] != null and not arrays[Mesh.ARRAY_INDEX].is_empty():
		return arrays[Mesh.ARRAY_INDEX]
	var indices := PackedInt32Array()
	for i in arrays[Mesh.ARRAY_VERTEX].size():
		indices.append(i)
	return indices

static func split_once(mesh: Mesh) -> Dictionary:
	var records: Array = []
	var total := 0
	var triangles := 0
	# Preflight the complete mesh before allocating any subdivided geometry.
	for s in mesh.get_surface_count():
		var st := SurfaceTool.new()
		st.create_from(mesh, s)
		st.index()
		var arrays := st.commit_to_arrays()
		var indices := _indices(arrays)
		triangles += indices.size() * 4
		if triangles > Geometry.MAX_TRIANGLES * 3: return {"error": "limit"}
		var edges := {}
		for t in range(0, indices.size(), 3):
			for e in 3:
				var a := indices[t + e]
				var b := indices[t + (e + 1) % 3]
				edges[Vector2i(mini(a, b), maxi(a, b))] = true
		total += arrays[Mesh.ARRAY_VERTEX].size() + edges.size()
		if total > Geometry.MAX_VERTICES:
			return {"error": "limit"}
		records.append({"arrays": arrays, "indices": indices})
	var result := ArrayMesh.new()
	for s in records.size():
		var arrays: Array = records[s].arrays.duplicate(true)
		var indices: PackedInt32Array = records[s].indices
		var edges := {}
		var expanded := PackedInt32Array()
		for t in range(0, indices.size(), 3):
			var a := indices[t]
			var b := indices[t + 1]
			var c := indices[t + 2]
			var ab := _midpoint(arrays, edges, a, b)
			var bc := _midpoint(arrays, edges, b, c)
			var ca := _midpoint(arrays, edges, c, a)
			expanded.append_array(PackedInt32Array([a, ab, ca, ab, b, bc, ca, bc, c, ab, bc, ca]))
		arrays[Mesh.ARRAY_INDEX] = expanded
		arrays[Mesh.ARRAY_TANGENT] = null
		if arrays[Mesh.ARRAY_TEX_UV] != null and not arrays[Mesh.ARRAY_TEX_UV].is_empty() and arrays[Mesh.ARRAY_NORMAL] != null:
			var temporary := ArrayMesh.new()
			temporary.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			var st := SurfaceTool.new()
			st.create_from(temporary, 0)
			st.generate_tangents()
			arrays[Mesh.ARRAY_TANGENT] = st.commit_to_arrays()[Mesh.ARRAY_TANGENT]
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		result.surface_set_material(s, mesh.surface_get_material(s))
		if mesh is ArrayMesh:
			result.surface_set_name(s, mesh.surface_get_name(s))
	result.resource_name = mesh.resource_name
	result.resource_local_to_scene = true
	return {"mesh": result}

static func _midpoint(arrays: Array, edges: Dictionary, a: int, b: int) -> int:
	var key := Vector2i(mini(a, b), maxi(a, b))
	if edges.has(key):
		return edges[key]
	var index: int = arrays[Mesh.ARRAY_VERTEX].size()
	for channel in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2, Mesh.ARRAY_COLOR]:
		if arrays[channel] == null or arrays[channel].is_empty():
			continue
		var value: Variant = arrays[channel][a].lerp(arrays[channel][b], 0.5)
		if channel == Mesh.ARRAY_NORMAL:
			value = value.normalized()
		arrays[channel].append(value)
	edges[key] = index
	return index
