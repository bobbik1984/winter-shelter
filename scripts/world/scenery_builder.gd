class_name SceneryBuilder
extends Node3D

## M2 视觉群落：5 层积雪云杉、覆雪巨石、8 个生态小岛、干草丛、
## 参考图 Box 2/3 的橙色交互圈 + 雪地脚印链、远景雪山剪影。
## 全部由 TerrainHeight 落地，不依赖外部资产；不修改地形/Shader 核心公式。

## 生态小岛中心、脚印链来自 MapLayout（S2：旧地图 = 旧坐标；其它配方按规则摆放）。
const MAIN_TYPES := ["spruce", "deadwood", "spruce", "spruce", "deadwood", "spruce", "spruce", "deadwood"]

var _mat_green: StandardMaterial3D
var _mat_snow: StandardMaterial3D
var _mat_bark: StandardMaterial3D
var _mat_deadwood: Material
var _mat_rock: ShaderMaterial
## 岩石顶雪 / 背风雪枕（与岩石一起参与遮挡镂空）。
var _mat_rock_snow: ShaderMaterial
var _mat_grass: StandardMaterial3D
var _mat_footprint: StandardMaterial3D
var _mat_ring: StandardMaterial3D
var _mat_peak_rock: StandardMaterial3D
var _mat_peak_snow: StandardMaterial3D
var _mat_spruce: ShaderMaterial
## 场景立枯木位置（由 ResourceSpawner 挂采集点）。
var deadwood_points: PackedVector2Array = PackedVector2Array()
var spruce_points: PackedVector2Array = PackedVector2Array()
var _spruce_meshes: Dictionary = {}
var _outcrop_meshes: Array[Mesh] = []

const SPRUCE_VARIANTS := 4
const SNOW_COVER_SHADER := preload("res://shaders/snow_cover.gdshader")

## 风数据：云杉偏冠 / 迎风枝短的方向来源（SSOT：WindData）。
@export var wind_data: WindData
## [TUNE] 偏冠与迎风枝缩短强度（0 = 对称）。
@export var wind_lean: float = 0.38
## 地图内 10–16 m 圆锥"远山"占位默认关闭，由 FarTerrainBuilder 的真实远景取代。
@export var show_distant_peaks: bool = false

func _ready() -> void:
	_make_materials()
	_build_clusters()
	# 交互立枯木与橙圈改由 ResourceSpawner + InteractionController 提供（T2.1）
	_build_footprints()
	if show_distant_peaks:
		_build_distant_peaks()
	# 碰撞：只挡树干（与 ForestScatter 一致）
	var body := StaticBody3D.new()
	body.name = "SceneryColliders"
	add_child(body)
	for p in spruce_points:
		ForestScatter.add_trunk(body, p, 0.3)
	for p in deadwood_points:
		ForestScatter.add_trunk(body, p, 0.28)

func _make_materials() -> void:
	_mat_green = _make_material(Color(0.07, 0.16, 0.11), 0.92)
	_mat_spruce = ShaderMaterial.new()
	_mat_spruce.shader = SNOW_COVER_SHADER
	_mat_spruce.set_shader_parameter("base_color", EnvPalette.SPRUCE)
	_mat_spruce.set_shader_parameter("snow_amount", 0.56)
	_mat_spruce.set_shader_parameter("tree_branches", false)
	_mat_spruce.set_shader_parameter("bark_color", EnvPalette.DEAD_WOOD)
	_mat_spruce.set_shader_parameter("occlusion_fade", true)
	_mat_spruce.set_shader_parameter("sway_amount", 1.0)
	var bd := _wind_dir()
	_mat_spruce.set_shader_parameter("wind_dir", Vector2(bd.x, bd.z))
	add_to_group("occlusion_fade")
	add_to_group("scenery")
	_mat_snow = _make_material(Color(0.92, 0.95, 1.0), 0.78)
	_mat_bark = _make_material(Color(0.16, 0.11, 0.07), 0.95)
	var dw := ShaderMaterial.new()
	dw.shader = SNOW_COVER_SHADER
	dw.set_shader_parameter("base_color", Color(0.30, 0.28, 0.26))
	dw.set_shader_parameter("snow_amount", 0.22)
	dw.set_shader_parameter("occlusion_fade", true)
	dw.set_shader_parameter("rim_amount", 0.45)
	_mat_deadwood = dw
	var rock_style := EnvironmentDetails.settings()
	_mat_rock = _fade_material(rock_style.rock_color, rock_style.rock_snow_amount)
	_mat_rock.set_shader_parameter("snow_softness", rock_style.rock_snow_softness)
	_mat_rock.set_shader_parameter("noise_strength", rock_style.rock_snow_noise)
	_mat_rock.set_shader_parameter("surface_kind", 1)
	_mat_rock.set_shader_parameter("detail_strength", rock_style.surface_detail_strength)
	_mat_rock.set_shader_parameter("rim_amount", 0.35)
	_mat_rock_snow = _fade_material(Color(0.86, 0.90, 0.98), 1.0)
	_mat_grass = _make_material(EnvPalette.DRY_GRASS, 0.94)
	_mat_grass.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mat_footprint = _make_material(Color(0.42, 0.49, 0.60), 0.92)
	_mat_peak_rock = _make_material(Color(0.28, 0.34, 0.46), 0.98)
	_mat_peak_snow = _make_material(Color(0.70, 0.81, 0.95), 0.78)
	_mat_ring = _make_material(Color(1.0, 0.55, 0.12), 0.45)
	_mat_ring.emission_enabled = true
	_mat_ring.emission = Color(1.0, 0.55, 0.12)
	_mat_ring.emission_energy_multiplier = 2.2

## "occlusion_fade" 组回调（见 snow_cover.gdshader）。
func set_focus(pos: Vector3) -> void:
	for m in [_mat_spruce, _mat_deadwood, _mat_rock, _mat_rock_snow]:
		if m is ShaderMaterial:
			(m as ShaderMaterial).set_shader_parameter("focus_pos", pos)

## D16：建造特写时放大镂空范围（"occlusion_fade" 组回调）。
func set_focus_fade(radius: float, strength: float) -> void:
	for m in [_mat_spruce, _mat_deadwood, _mat_rock, _mat_rock_snow]:
		if m is ShaderMaterial:
			(m as ShaderMaterial).set_shader_parameter("occlusion_radius", radius)
			(m as ShaderMaterial).set_shader_parameter("occlusion_strength", strength)

## 剖面切开（"occlusion_fade" 组回调，见 snow_cover.gdshader 的 section_*）。
func set_section(on: bool, point: Vector3, normal: Vector3, radius: float) -> void:
	for m in [_mat_spruce, _mat_deadwood, _mat_rock, _mat_rock_snow]:
		if m is ShaderMaterial:
			var sm := m as ShaderMaterial
			sm.set_shader_parameter("section_on", on)
			sm.set_shader_parameter("section_point", point)
			sm.set_shader_parameter("section_normal", normal)
			sm.set_shader_parameter("section_radius", radius)

## snow_cover 材质 + 遮挡镂空（岩石 / 雪枕在透视模式下也不能挡住玩家）。
func _fade_material(base: Color, snow_amount: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SNOW_COVER_SHADER
	m.set_shader_parameter("base_color", base)
	m.set_shader_parameter("snow_amount", snow_amount)
	m.set_shader_parameter("occlusion_fade", true)
	return m

func _make_material(color: Color, roughness: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = roughness
	return mat

# -----------------------------------------------------------------------------
# A. 5 层自然积雪云杉
# -----------------------------------------------------------------------------

func _spruce(pos: Vector3, scale_factor: float, tilt_deg: float, seed_idx: int) -> void:
	spruce_points.append(Vector2(pos.x, pos.z))
	if scale_factor >= OldSpruces.tuning().old_spruce_min_scale:
		OldSpruces.add(Vector2(pos.x, pos.z))
	var root := Node3D.new()
	root.name = "Spruce"
	root.position = Vector3(pos.x, TerrainHeight.height_at(pos.x, pos.z) - 0.12, pos.z)
	root.rotation.z = deg_to_rad(tilt_deg)
	root.scale = Vector3.ONE * scale_factor
	add_child(root)

	if not _spruce_meshes.has(seed_idx % SPRUCE_VARIANTS):
		_spruce_meshes[seed_idx % SPRUCE_VARIANTS] = SpruceMesh.build(
			seed_idx % SPRUCE_VARIANTS, _wind_dir(), wind_lean
		)
	var mi := MeshInstance3D.new()
	mi.name = "SpruceMesh"
	mi.mesh = _spruce_meshes[seed_idx % SPRUCE_VARIANTS]
	mi.material_override = _mat_spruce
	# 不绕 Y 旋转：偏冠 / 迎风枝缩短方向必须与风向一致，玩家靠它读风。
	root.add_child(mi)


func _wind_dir() -> Vector3:
	if wind_data == null:
		wind_data = load("res://resources/default_wind.tres") as WindData
	return wind_data.get_blow_direction_3d() if wind_data else Vector3.RIGHT

# -----------------------------------------------------------------------------
# B. 顶面覆雪巨石 + 背风侧雪枕
# -----------------------------------------------------------------------------

func _rock_outcrop(pos: Vector3, scale_vec: Vector3, yaw_deg: float) -> void:
	var ground_y := TerrainHeight.height_at(pos.x, pos.z)
	var root := Node3D.new()
	root.name = "RockOutcrop"
	root.position = Vector3(pos.x, ground_y, pos.z)
	root.rotation.y = deg_to_rad(yaw_deg)
	add_child(root)

	if _outcrop_meshes.is_empty():
		_outcrop_meshes = ForestScatter.outcrop_meshes()
		if _outcrop_meshes.is_empty():
			_outcrop_meshes.append(PropMeshes.rock(0))
	var mesh := _outcrop_meshes[posmod(roundi(yaw_deg / 31.0), _outcrop_meshes.size())]
	var rock := MeshInstance3D.new()
	rock.name = "Rock"
	rock.mesh = mesh
	rock.material_override = _mat_rock
	# Match the existing shelter windbreak height; the deep underside buries
	# both shoulders even where the terrain falls away to one side.
	rock.scale = Vector3(scale_vec.x, scale_vec.y * 1.45 / mesh.get_aabb().end.y, scale_vec.z)
	root.add_child(rock)

	var depth := TerrainHeight.snow_depth_at(pos.x, pos.z)
	if depth <= 0.0:
		return
	var blow := _wind_dir().normalized()
	var side := Vector3.UP.cross(blow).normalized()
	var centre := root.position + blow * scale_vec.x * 0.72
	var terrain := get_tree().get_first_node_in_group("terrain") as TerrainBuilder
	var crown := minf(depth * 0.24, scale_vec.y * 0.36)
	var rings: Array[PackedVector3Array] = []
	for r in [0.10, 0.58, 1.0]:
		var ring := PackedVector3Array()
		for i in 12:
			var a := TAU * float(i) / 12.0
			var edge := 1.0 + 0.10 * sin(3.0 * a + yaw_deg) + 0.06 * cos(5.0 * a)
			var p: Vector3 = centre + (side * sin(a) * scale_vec.z +
				blow * cos(a) * (1.25 + 0.30 * cos(a)) * scale_vec.x) * edge * r
			p.y = terrain.surface_height_at(p.x, p.z) if terrain else TerrainHeight.height_at(p.x, p.z)
			p.y += crown * (1.0 - r * r) - 0.045
			ring.append(root.to_local(p))
		rings.append(ring)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 12:
		var j := (i + 1) % 12
		if i > 0 and i < 11:
			for v in [rings[0][0], rings[0][j], rings[0][i]]:
				st.add_vertex(v)
		for k in 2:
			for v in [rings[k][i], rings[k + 1][j], rings[k + 1][i],
					rings[k][i], rings[k][j], rings[k + 1][j]]:
				st.add_vertex(v)
	st.generate_normals()
	var pillow := MeshInstance3D.new()
	pillow.name = "SnowPillow"
	pillow.mesh = st.commit()
	pillow.material_override = _mat_rock_snow
	pillow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(pillow)

# -----------------------------------------------------------------------------
# C. 8 个生态小岛
# -----------------------------------------------------------------------------

func _build_clusters() -> void:
	var centers: Array = MapLayout.get_layout()["clusters"]
	for cluster_idx in range(centers.size()):
		var c2: Vector2 = centers[cluster_idx]
		var center := Vector3(c2.x, 0.0, c2.y)
		if TerrainHeight.is_lake_at(center.x, center.z):
			continue   # 群落落在冰面上就不放（S1；S2 改为按规则摆放）
		var main_type: String = MAIN_TYPES[cluster_idx % MAIN_TYPES.size()]
		var seed_idx := 100 + cluster_idx * 37

		if main_type == "deadwood":
			_deadwood(center, 1.0 + float(cluster_idx % 3) * 0.08, float(cluster_idx) * 23.0, seed_idx)
		else:
			_spruce(center, 1.08 + float(cluster_idx % 2) * 0.08, -5.0, seed_idx)

		var young_count := 2 + cluster_idx % 2
		for young in range(young_count):
			var angle := float(young) * 2.15 + float(cluster_idx) * 0.67
			var dist := 1.6 + TerrainHeight.hash2(cluster_idx, young, 211) * 1.0
			var jitter := TerrainHeight.hash2(cluster_idx, young, 311) * 0.45
			var p := Vector3(
				center.x + cos(angle) * dist,
				0.0,
				center.z + sin(angle) * dist
			)
			var scale_factor := 0.55 + TerrainHeight.hash2(cluster_idx, young, 509) * 0.25
			_spruce(p, scale_factor, -5.0, seed_idx + young + 1)
			if jitter > 0.35:
				_dry_grass_tuft(Vector3(p.x + 0.7, 0.0, p.z - 0.4), seed_idx + young + 70)

		var rock_count := 1 + cluster_idx % 2
		for rock_idx in range(rock_count):
			var angle := 2.4 + float(rock_idx) * 2.0 + float(cluster_idx) * 0.4
			var p := Vector3(
				center.x + cos(angle) * (2.4 + float(rock_idx) * 0.7),
				0.0,
				center.z + sin(angle) * (2.2 + float(rock_idx) * 0.8)
			)
			# 每个林团第一块是够高的岩体（约 2 m）：S5 岩檐能躲在它后面；其余是矮石块
			if rock_idx == 0:
				LandFeatures.rocks.append(Vector2(p.x, p.z))
			var rs := Vector3(0.8 + float(rock_idx) * 0.25, (0.55 + float(cluster_idx % 3) * 0.12) * (2.0 if rock_idx == 0 else 1.0), 0.95)
			_rock_outcrop(p, rs, float(cluster_idx) * 31.0 + float(rock_idx) * 47.0)
			# 挡风：岩顶约在 1.45 × 纵向缩放处（见 _rock_outcrop 的岩冠高度）；高的挡得住人，矮的只挡得住火
			var rw := maxf(rs.x, rs.z)
			LandFeatures.wind_rocks.append({"pos": Vector2(p.x, p.z), "h": rs.y * 1.45, "r": rw * 0.8, "w": rw})

		var grass_count := 4 + cluster_idx % 3
		for grass_idx in range(grass_count):
			var angle := float(grass_idx) * 1.37 + float(cluster_idx) * 0.9
			var dist := 0.9 + TerrainHeight.hash2(cluster_idx, grass_idx, 601) * 2.2
			_dry_grass_tuft(
				Vector3(center.x + cos(angle) * dist, 0.0, center.z + sin(angle) * dist),
				seed_idx + grass_idx + 300
			)

func _dry_grass_tuft(pos: Vector3, seed_idx: int) -> void:
	var grass := MeshInstance3D.new()
	grass.name = "DryGrass"
	# Bare, short blades are scenery; tall ochre seed heads identify bedding.
	grass.mesh = PropMeshes.grass_tuft(seed_idx, PackedVector3Array([Vector3.ZERO]), false)
	grass.material_override = _mat_grass
	grass.position = Vector3(pos.x, TerrainHeight.height_at(pos.x, pos.z), pos.z)
	grass.rotation.y = TerrainHeight.hash2(seed_idx, 5, 83) * TAU
	grass.scale = Vector3.ONE * 0.68
	add_child(grass)

# -----------------------------------------------------------------------------
# D. 参考图标志性交互圈 + 雪地脚印链
# -----------------------------------------------------------------------------

func _build_special_deadwood() -> void:
	var sd2: Vector2 = MapLayout.get_layout()["special_deadwood"]
	var sd := Vector3(sd2.x, 0.0, sd2.y)
	var ground_y := TerrainHeight.height_at(sd.x, sd.z)
	_deadwood(sd, 1.18, 20.0, 777)

	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = 1.05
	ring_mesh.outer_radius = 1.22
	ring_mesh.rings = 20
	ring_mesh.ring_segments = 8
	var ring := MeshInstance3D.new()
	ring.name = "DeadwoodInteractRing"
	ring.mesh = ring_mesh
	ring.material_override = _mat_ring
	ring.position = Vector3(sd.x, ground_y + 0.05, sd.z)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ring)

	var light := OmniLight3D.new()
	light.name = "InteractGlow"
	light.light_color = Color(1.0, 0.52, 0.16)
	light.light_energy = 1.1
	light.omni_range = 3.2
	light.position = Vector3(sd.x, ground_y + 1.0, sd.z)
	add_child(light)

func _build_footprints() -> void:
	var lay := MapLayout.get_layout()
	var fp_start := Vector3(lay["footprint_start"].x, 0.0, lay["footprint_start"].y)
	var fp_end := Vector3(lay["footprint_end"].x, 0.0, lay["footprint_end"].y)
	var dir := fp_end - fp_start
	var path_angle := atan2(dir.x, dir.z)
	var perp := Vector3(-dir.z, 0.0, dir.x).normalized()
	for i in range(12):
		var t := float(i) / 11.0
		var p := fp_start.lerp(fp_end, t)
		var side := 1.0 if i % 2 == 0 else -1.0
		p += perp * 0.22 * side
		var mesh := SphereMesh.new()
		mesh.radius = 0.20
		mesh.height = 0.40
		mesh.radial_segments = 8
		mesh.rings = 3
		var print_instance := MeshInstance3D.new()
		print_instance.name = "Footprint"
		print_instance.mesh = mesh
		print_instance.material_override = _mat_footprint
		print_instance.position = Vector3(p.x, TerrainHeight.height_at(p.x, p.z) + 0.035, p.z)
		print_instance.scale = Vector3(0.62, 0.022, 1.18)
		print_instance.rotation.y = path_angle
		print_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(print_instance)

# -----------------------------------------------------------------------------
# E. 远景雪山剪影带
# -----------------------------------------------------------------------------

func _build_distant_peaks() -> void:
	for i in range(7):
		var x := -12.0 + float(i) * 6.5
		var z := -31.0 - float(i % 2) * 1.0
		var height := 10.0 + TerrainHeight.hash2(i, 3, 811) * 6.0
		var base_radius := 4.2 + TerrainHeight.hash2(i, 7, 821) * 2.4

		var root := Node3D.new()
		root.name = "DistantPeak"
		root.position = Vector3(x, -2.0, z)
		root.rotation.y = float(i) * 0.61
		add_child(root)

		var rock_mesh := CylinderMesh.new()
		rock_mesh.top_radius = 0.0
		rock_mesh.bottom_radius = base_radius
		rock_mesh.height = height
		rock_mesh.radial_segments = 6
		rock_mesh.rings = 2
		rock_mesh.cap_top = false
		var rock := MeshInstance3D.new()
		rock.name = "PeakRock"
		rock.mesh = rock_mesh
		rock.material_override = _mat_peak_rock
		rock.position = Vector3(0.0, height * 0.5, 0.0)
		rock.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(rock)

		var snow_mesh := CylinderMesh.new()
		snow_mesh.top_radius = 0.0
		snow_mesh.bottom_radius = base_radius * 0.58
		snow_mesh.height = height * 0.45
		snow_mesh.radial_segments = 6
		snow_mesh.rings = 2
		snow_mesh.cap_top = false
		var snow := MeshInstance3D.new()
		snow.name = "PeakSnow"
		snow.mesh = snow_mesh
		snow.material_override = _mat_peak_snow
		snow.position = Vector3(0.0, height * 0.72, 0.0)
		snow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(snow)

# -----------------------------------------------------------------------------
# 共用几何辅助
# -----------------------------------------------------------------------------

func _deadwood(pos: Vector3, scale_factor: float, yaw_deg: float, seed_idx: int) -> void:
	deadwood_points.append(Vector2(pos.x, pos.z))
	var tree := MeshInstance3D.new()
	tree.name = "StandingDeadwood"
	tree.mesh = PropMeshes.snag(seed_idx)
	tree.material_override = _mat_deadwood
	tree.position = Vector3(pos.x, TerrainHeight.height_at(pos.x, pos.z) - 0.1, pos.z)
	tree.rotation.y = deg_to_rad(yaw_deg)
	tree.scale = Vector3.ONE * scale_factor
	add_child(tree)
