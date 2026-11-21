extends RefCounted
## Continuous strips run from inside the excavated passage, over its lip,
## then down the broad shoulder of the drift. Local +Z faces the approach.

static func build(ground: Callable, snow: Material, interior: Material) -> ArrayMesh:
	# z, lateral centre, half-width, height above local snow surface
	var sections := [
		Vector4(0.15, -0.14, 0.42, 0.70), Vector4(0.90, -0.09, 0.53, 0.84),
		Vector4(1.66, -0.04, 0.59, 0.96), Vector4(2.04, 0.0, 0.64, 0.99),
		Vector4(2.16, 0.02, 0.80, 1.16), Vector4(2.08, 0.22, 1.36, 1.42),
		Vector4(1.72, 0.45, 2.28, 1.63), Vector4(0.70, 0.58, 3.08, 1.84),
		Vector4(-0.60, 0.44, 3.48, 1.89), Vector4(-1.95, 0.16, 3.30, 1.54),
		Vector4(-3.32, -0.15, 2.90, 0.98), Vector4(-4.64, -0.34, 2.37, 0.40),
		Vector4(-5.80, -0.45, 1.88, 0.0)]
	var mesh := ArrayMesh.new()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var previous := PackedVector3Array()
	var threshold_y := float(ground.call(Vector3(0, 0, 2.0)))
	for k in sections.size():
		var section: Vector4 = sections[k]
		var row := PackedVector3Array()
		for j in 21:
			var t := PI * j / 20.0
			var side := -cos(t)
			var crown := sin(t)
			var shoulder := smoothstep(3.0, 7.0, float(k))
			var p := Vector3(section.y + section.z * side, 0, section.x)
			p.z -= shoulder * (1.15 * side * side - 0.46 * side)
			p.z += 0.11 * crown * sin(3.0 * t + k * 0.46)
			var relief := section.w * pow(maxf(0, crown), lerpf(0.72, 1.58, shoulder))
			var surface_y := float(ground.call(p))
			# Rising terrain already supplies part of the roof. Let it swallow
			# the outside shoulder instead of lifting a second mound on top.
			relief -= maxf(0.0, surface_y - threshold_y) * shoulder * 0.88
			p.y = surface_y + maxf(0.0, relief) * (1.0 + 0.08 * sin(t * 3.0 + k * 0.37)) - 0.065
			row.append(p)
		for j in 20:
			if k == 0:
				st.add_vertex((row[0] + row[20]) * 0.5)
				st.add_vertex(row[j])
				st.add_vertex(row[j + 1])
			else:
				for v in [previous[j], row[j], row[j + 1], previous[j], row[j + 1], previous[j + 1]]:
					st.add_vertex(v)
		if k == 3 or k == sections.size() - 1:
			st.index()
			st.generate_normals()
			var surface_material := interior if k == 3 else snow
			if surface_material:
				st.set_material(surface_material)
			st.commit(mesh)
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
		previous = row
	var floor_mat := StandardMaterial3D.new()
	floor_mat.vertex_color_use_as_albedo = true
	floor_mat.roughness = 1.0
	var previous_floor := PackedVector3Array()
	var previous_color := Color.WHITE
	for k in 8:
		var u := float(k) / 7.0
		var z := lerpf(0.05, 2.20, u)
		var half_width := lerpf(0.40, 0.60, u)
		var strip := PackedVector3Array()
		for side in [-1.0, 0.0, 1.0]:
			var p := Vector3(lerpf(-0.14, 0, u) + side * half_width, 0, z)
			p.y = ground.call(p) + 0.026
			strip.append(p)
		var tint := Color(0.035, 0.066, 0.12).lerp(Color(0.46, 0.56, 0.67), pow(u, 2.6))
		if k > 0:
			for j in 2:
				for idx in [j, j + 1, j + 4, j, j + 4, j + 3]:
					st.set_color(previous_color if idx < 3 else tint)
					st.add_vertex(previous_floor[idx] if idx < 3 else strip[idx - 3])
		previous_floor = strip
		previous_color = tint
	st.index()
	st.generate_normals()
	st.set_material(floor_mat)
	st.commit(mesh)
	return mesh
