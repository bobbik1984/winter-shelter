extends RefCounted
## Local +Z is the entrance. Five transverse sections give the fabric a slack
## ridge between poles and put alternating seams where the two panels meet.

const CANVAS := Color(0.49, 0.54, 0.43)
const HEM := Color(0.33, 0.38, 0.29)
const CORD := Color(0.55, 0.46, 0.31)
const POLE := Color(0.36, 0.28, 0.17)
const SECTIONS := [-1.40, -0.75, 0.0, 0.75, 1.40]
const HEIGHTS := [0.0, 0.22, 0.65, 1.0]

static func _panel_point(side: float, z: float, up: float, edge_y: float, ridge_y: float) -> Vector3:
	var slack := 1.0 - absf(z) / 1.4
	var x := side * (1.31 * (1.0 - up) - sin(up * PI) * (0.075 + 0.035 * slack))
	return Vector3(x, lerpf(edge_y, ridge_y, up), z)

static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, face: Vector3, tint: Color) -> void:
	var normal := (c - a).cross(b - a).normalized()
	if normal == Vector3.ZERO: return
	if normal.dot(face) < 0:
		var swap := b
		b = c
		c = swap
		normal = -normal
	st.set_color(tint)
	st.set_normal(normal)
	for p in [a, b, c]:
		st.add_vertex(p)

static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, face: Vector3, tint: Color) -> void:
	_tri(st, a, b, c, face, tint)
	_tri(st, a, c, d, face, tint)

## One low-sided rod between actual endpoints. Guy lines and poles join the
## fabric and terrain at their visible contact points even on uneven ground.
static func _rod(st: SurfaceTool, start: Vector3, end: Vector3, radius: float, tint: Color) -> void:
	var axis := start.direction_to(end)
	var radial := axis.cross(Vector3.RIGHT).normalized()
	if radial.length_squared() < 0.5: radial = axis.cross(Vector3.UP).normalized()
	for i in 5:
		var a := radial.rotated(axis, TAU * i / 5.0) * radius
		var b := radial.rotated(axis, TAU * (i + 1) / 5.0) * radius
		_quad(st, start + a, start + b, end + b, end + a, a + b, tint)

static func build(ground: Callable, final_hem: bool) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side: float in [-1.0, 1.0]:
		var face := Vector3(side, 1, 0)
		var rows: Array[PackedVector3Array] = []
		for z: float in SECTIONS:
			var edge_y := float(ground.call(Vector3(side * 1.31, 0, z))) + 0.05
			var ridge_y := float(ground.call(Vector3(0, 0, z))) + 1.52 + 0.10 * absf(z) / 1.4
			var row := PackedVector3Array()
			for height: float in HEIGHTS:
				row.append(_panel_point(side, z, height, edge_y, ridge_y))
			rows.append(row)
		for i in SECTIONS.size() - 1:
			for j in HEIGHTS.size() - 1:
				var tint := CANVAS.lightened(0.035 * (i % 2))
				var a := rows[i][j]
				var b := rows[i + 1][j]
				var c := rows[i + 1][j + 1]
				var d := rows[i][j + 1]
				_quad(st, a, b, c, d, face, tint)
				if j == 0 and final_hem:
					var lift := face.normalized() * 0.008
					_quad(st, a + lift, b + lift, b.lerp(c, 0.28) + lift, a.lerp(d, 0.28) + lift, face, HEM)
				if i > 0:
					var offset := face.normalized() * 0.004
					_quad(st, a + offset, a.lerp(b, 0.025) + offset, d.lerp(c, 0.025) + offset, d + offset, face, HEM)
		for end_index: int in [0, rows.size() - 1]:
			var row := rows[end_index]
			var peak := row[-1]
			var toe := row[0]
			var z := toe.z
			var midway := _panel_point(side, z, 0.52, toe.y, peak.y)
			var end_face := Vector3(0, 0, signf(z))
			var inner := toe
			inner.x = 0 if z < 0 else side * 0.84
			inner.z += 0.035 * signf(z)
			inner.y = ground.call(inner) + 0.045
			_tri(st, peak, midway, inner, end_face, CANVAS.darkened(0.08))
			_tri(st, midway, toe, inner, end_face, HEM)
			_rod(st, toe, peak, 0.026, POLE)
			var stake := Vector3(side * 1.69, 0, z * 1.13)
			stake.y = ground.call(stake)
			_rod(st, midway, stake + Vector3.UP * 0.06, 0.013, CORD)
			_rod(st, stake, stake + Vector3(side * 0.045, 0.18, 0), 0.031, POLE)
	st.index()
	return st.commit()
