extends SceneTree
## 情报 · 庇护所卡片的配图：每种庇护所完工后的外观 + 剖面，各一张，相机按庇护所实际大小取景。
## 必须窗口模式：godot --path . --resolution 1280x720 -s res://tools/shelter_cards.gd -- [--out=assets/ui/shelters] [--only=TreeWell]
## 输出 <id>_out.webp / <id>_cut.webp（1024×576，WebP）。模型改了就重跑。
## 树井只出剖面（从外面看就是一棵树的树冠）。

const PRESETS := ["RaisedCave", "BasicCave", "SnowTrench", "LeanTo", "TreeWell", "Quinzhee", "RockOverhang", "FallenLog"]
const W := 1024
const H := 576
const SUBJECT_LAYER := 1 << 16

var out_dir := "res://assets/ui/shelters"
var only: PackedStringArray = []
var d
var snow_review := false
var main_n: Node

func _initialize() -> void:
	LevelState.auto_begin = false
	SessionLog.disabled = true
	Loc.lang = "en"
	for a in OS.get_cmdline_user_args():
		if a == "--snow-review":
			snow_review = true
		if a.begins_with("--out="):
			out_dir = a.substr(6)
		elif a.begins_with("--only="):
			only = a.substr(7).split(",")
	_run.call_deferred()

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _shot(name_: String) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.resize(W, H, Image.INTERPOLATE_LANCZOS)
	var path := ProjectSettings.globalize_path(out_dir.path_join(name_ + ".webp"))
	if img.save_webp(path, true, 0.92) != OK:
		push_error("Cannot save " + path)
		quit(1)
	print("CARD ", path)

## 庇护所所有可见网格的包围盒（世界坐标）。
func _bounds(site: Node3D) -> AABB:
	var box := AABB()
	var first := true
	for n in site.find_children("*", "MeshInstance3D", true, false):
		var vi := n as MeshInstance3D
		if not vi.is_visible_in_tree() or vi.mesh == null:
			continue
		if vi.name in ["GroundSkirt", "TroddenSnow", "CampGroundDress"]:
			continue
		var b := vi.global_transform * vi.get_aabb()
		if b.size.length() > 12.0:
			print("  skip big mesh ", vi.name, " ", b.size)
			continue
		box = b if first else box.merge(b)
		first = false
	return box

## 平坦、离树远的空地（树井例外：放在老云杉底下）。和 shelter_gallery 同一个办法。
func _open_spot(near: Vector3) -> Vector3:
	var trees: PackedVector2Array = []
	for n in get_nodes_in_group("forest") + get_nodes_in_group("scenery"):
		if "spruce_points" in n:
			trees.append_array(n.spruce_points)
	var best := near
	var best_score := -INF
	for r in range(4, 40, 3):
		for k in 16:
			var a := TAU * k / 16.0
			var p := near + Vector3(cos(a), 0, sin(a)) * r
			var clear := INF
			for t in trees:
				clear = minf(clear, t.distance_to(Vector2(p.x, p.z)))
			var slope := absf(TerrainHeight.height_at(p.x + 2, p.z) - TerrainHeight.height_at(p.x - 2, p.z)) \
				+ absf(TerrainHeight.height_at(p.x, p.z + 2) - TerrainHeight.height_at(p.x, p.z - 2))
			var score := minf(clear, 14.0) - slope * 4.0 - r * 0.03
			if score > best_score:
				best_score = score
				best = p
	return Vector3(best.x, TerrainHeight.height_at(best.x, best.z), best.z)

func _aim(cam: Camera3D, box: AABB, dir: Vector3, elev_deg: float, fill: float) -> void:
	var c := box.get_center()
	var r := maxf(maxf(box.size.x, box.size.z) * 0.5 + box.size.y * 0.25, 1.2)
	var flat := Vector3(dir.x, 0.0, dir.z).normalized()
	var v := (flat * cos(deg_to_rad(elev_deg)) + Vector3.UP * sin(deg_to_rad(elev_deg))).normalized()
	var dist := r / tan(deg_to_rad(cam.fov * 0.5)) * fill
	cam.global_position = c + v * dist
	cam.look_at(c, Vector3.UP)

## Photograph the same in-game section against a matte backdrop. Include the
## actor and root plate in the portrait without bringing the surrounding forest into it.
func _section_photo(site: ShelterSite, key_light: DirectionalLight3D, preset: String) -> void:
	var cam := root.get_camera_3d()
	# The live cutaway uses unshaded vertex colours for night legibility. In
	# the guide, let the side light describe the slope of the roof and bed.
	var view := site.interior_view()
	if view._mat != null:
		var matte := view._mat.duplicate() as StandardMaterial3D
		matte.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
		matte.albedo_color = Color(0.94, 0.96, 1.0)
		matte.roughness = 0.95
		for part: MeshInstance3D in view.find_children("*", "MeshInstance3D", true, false):
			if part.material_override == view._mat:
				part.material_override = matte
				part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	var subjects: Array[Node] = [site, d.player.visual_node]
	if is_instance_valid(site.windthrow_roof):
		subjects.append(site.windthrow_roof)
	var layers := {}
	for subject in subjects:
		var visuals := subject.find_children("*", "GeometryInstance3D", true, false)
		if subject is GeometryInstance3D:
			visuals.append(subject)
		for visual: GeometryInstance3D in visuals:
			if visual.name in ["GroundSkirt", "CampGroundDress", "WorksiteFootprints"]:
				continue
			layers[visual] = visual.layers
			visual.layers = SUBJECT_LAYER
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#43576b")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#bccde2")
	env.ambient_light_energy = 1.05
	var old_mask := cam.cull_mask
	var old_env := cam.environment
	var old_light := key_light.light_energy
	var daylight: Array[DirectionalLight3D] = []
	for light: DirectionalLight3D in main_n.find_children("*", "DirectionalLight3D", true, false):
		if light != key_light and light.visible:
			daylight.append(light)
			light.hide()
	cam.environment = env
	cam.cull_mask = SUBJECT_LAYER
	var old_transform := cam.global_transform
	var old_fov := cam.fov
	if is_instance_valid(site.windthrow_roof):
		# The view is already isolated. Keep the trunk that forms the actual roof.
		call_group("occlusion_fade", "set_section", false, Vector3.ZERO, Vector3.RIGHT, 0.0)
		var center := site.global_position.lerp(site.windthrow_roof.global_position, 0.35) + Vector3.UP * 0.75
		cam.global_position = center + site.entrance_dir * 7.8 + site.global_basis.x * 1.9 + Vector3.UP * 2.4
		cam.look_at(center, Vector3.UP)
	key_light.light_energy = 0.72
	key_light.shadow_enabled = true
	key_light.global_basis = cam.global_basis.rotated(cam.global_basis.y, deg_to_rad(-30.0))
	cam.fov = minf(cam.fov * 1.4, 100.0)
	await _frames(3)
	await _frame_section(cam)
	await _frames(3)
	await _shot(preset + "_cut")
	for visual: GeometryInstance3D in layers:
		visual.layers = layers[visual]
	cam.cull_mask = old_mask
	cam.environment = old_env
	cam.global_transform = old_transform
	cam.fov = old_fov
	key_light.light_energy = old_light
	for light in daylight:
		light.show()

## Use the visible silhouette rather than invisible construction meshes to frame each spread.
func _frame_section(cam: Camera3D) -> void:
	await RenderingServer.frame_post_draw
	var thumb := root.get_texture().get_image()
	thumb.resize(160, 90, Image.INTERPOLATE_LANCZOS)
	var bg := thumb.get_pixel(0, 0)
	var bounds := Rect2i()
	var found := false
	for y in thumb.get_height():
		for x in thumb.get_width():
			var p := thumb.get_pixel(x, y)
			if maxf(absf(p.r - bg.r), maxf(absf(p.g - bg.g), absf(p.b - bg.b))) < 0.05:
				continue
			var cell := Rect2i(x, y, 1, 1)
			bounds = bounds.merge(cell) if found else cell
			found = true
	if not found: return
	var uv := (Vector2(bounds.position) + Vector2(bounds.size) * 0.5) / Vector2(thumb.get_size())
	var ray := cam.project_ray_normal(uv * root.get_visible_rect().size)
	cam.look_at(cam.global_position + ray, Vector3.UP)
	var ratio := Vector2(bounds.size) / Vector2(thumb.get_size())
	cam.fov = rad_to_deg(2.0 * atan(tan(deg_to_rad(cam.fov) * 0.5) * maxf(ratio.x, ratio.y) / 0.85))

func _run() -> void:
	if DisplayServer.get_name() == "headless":
		printerr("shelter_cards needs a window")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir))
	LevelState.begin(1, -1, 1, 0)
	main_n = load("res://scenes/main.tscn").instantiate()
	root.add_child(main_n)
	current_scene = main_n
	await _frames(40)
	d = main_n.get_node("GameDirector")
	d.start_game()
	await _frames(20)
	d.weather.time_scale = 0.0
	root.scaling_3d_scale = 1.0
	root.msaa_3d = Viewport.MSAA_2X
	# 黄金午后斜阳（14:10）：金光与冰蓝阴影对比饱满，比正午干瘪白光更有体积感
	d.weather.current_time_minutes = 14.15 * 60.0
	d.weather.advance_minutes(0.0)
	d.player.controls_enabled = false
	d._set_figure_particles(false)
	var rig = d.rig
	var spawn: Vector3 = d.player.global_position
	var open := _open_spot(spawn)
	for preset in PRESETS:
		if not only.is_empty() and not (preset in only):
			continue
		var pos: Vector3 = open
		await _card_for(preset, pos, rig)
	quit(0)

func _card_for(preset: String, pos: Vector3, rig: Node3D) -> void:
	for n in root.find_children("*", "CanvasLayer", true, false):
		(n as CanvasLayer).visible = false
	var cam_dir: Vector3 = rig.global_transform.basis.z
	cam_dir.y = 0.0
	var door := cam_dir.normalized().rotated(Vector3.UP, deg_to_rad(-35.0))
	var site := ShelterSite.new()
	if preset == "FallenLog":
		var roof := get_first_node_in_group("windthrow_roofs") as Node3D
		if roof != null:
			# Use the production placement to align the bed with this particular root plate.
			d.player.global_position = roof.global_position - d.build.tuning.ghost_distance_m * Vector3.FORWARD
			d.player.visual_node.rotation.y = PI
			d.build.preset_id = preset
			d.build._update_site()
			pos = d.build.site_pos
			door = d.build.entrance_dir
			site.windthrow_roof = d.build.windthrow_roof
	site.name = "CardSite"
	site.setup(preset, door, 2.6, 0.0, preset in ["RockOverhang", "FallenLog"])
	site.position = pos
	main_n.add_child(site)
	d.site = site
	while site.stage() < 5:
		site.advance()
	# 放一点余料在门口堆上，让外观工地显得真实有生活气息
	site.pile.stock["wood"] = 2
	site.pile.stock["bedding"] = 1
	site.refresh_pile()
	# 开放庇护所点燃反射篝火，烘托暖光（隐藏游戏里的地面范围提示黄圈，卡片里只展示火堆和火光）
	var temp_fire: Campfire = null
	if site.fire != null:
		site.fire.global_position.y = TerrainHeight.height_at(site.fire.global_position.x, site.fire.global_position.z)
		site.fire.ignite(90.0)
		if site.fire._circle != null:
			site.fire._circle.visible = false
	elif preset in ["RockOverhang", "FallenLog"]:
		temp_fire = Campfire.new()
		var fpos := pos + door * 1.85
		fpos.y = TerrainHeight.height_at(fpos.x, fpos.z)
		temp_fire.position = fpos
		main_n.add_child(temp_fire)
		temp_fire.ignite(90.0)
		if temp_fire._circle != null:
			temp_fire._circle.visible = false
	d.player.visual_node.visible = false
	d.player.global_position = pos + Vector3(30, 0, 30)
	var cam := Camera3D.new()
	cam.fov = 34.0
	main_n.add_child(cam)
	# 照亮背阴处细节的柔和暖侧补光
	var key_light := DirectionalLight3D.new()
	key_light.light_color = Color(0.84, 0.90, 1.0)
	key_light.light_energy = 0.28
	key_light.shadow_enabled = false
	main_n.add_child(key_light)
	await _frames(20)
	var box := _bounds(site)
	if is_instance_valid(site.windthrow_roof):
		var trunk := site.windthrow_roof as MeshInstance3D
		box = box.merge(trunk.global_transform * trunk.get_aabb())
	print(preset, " bounds ", box.size)
	# 外观：从入口一侧斜前方看（看得见门和暖光），30° 俯角
	if preset == "TreeWell":
		pass
	else:
		_aim(cam, box, door.rotated(Vector3.UP, deg_to_rad(51.0 if preset == "LeanTo" else 22.0)), 24.0, 1.0)
		key_light.global_basis = cam.global_basis
		cam.make_current()
		await _frames(25)
		if snow_review and preset == "LeanTo":
			await _shot("LeanTo_fresh")
			# Isolate snow for this art comparison; the pose review drives the actual clock.
			site.set_process(false)
			site.apply_roof_cover(1.0)
			await _frames(4)
			await _shot("LeanTo_loaded")
		await _shot(preset + "_out")
	# 剖面：和游戏里进洞一样切开（切面法线 = 工地 +X），人真实躺在里面，展示比例与结构
	if temp_fire != null:
		temp_fire.visible = false
	if site.fire != null:
		site.fire.visible = false
	if site._pile_root != null:
		site._pile_root.visible = false
	d.player.global_position = pos
	d.player.visual_node.visible = true
	d._enter_shelter()
	await _frames(60)
	d.player.visual_node.visible = true
	var sec_cam := root.get_camera_3d()
	if sec_cam:
		key_light.global_basis = sec_cam.global_basis
	for n in root.find_children("*", "CanvasLayer", true, false):
		(n as CanvasLayer).visible = false
	await _frames(30)
	await _section_photo(site, key_light, preset)
	d._leave_shelter()
	await _frames(30)
	d.rig.clear_focus()
	d._update_section(false)
	if temp_fire != null:
		temp_fire.queue_free()
	key_light.queue_free()
	cam.queue_free()
	d.site = null
	site.queue_free()
	await _frames(10)

