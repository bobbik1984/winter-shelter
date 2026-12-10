extends SceneTree
## Review production entry, settled body and exit on two measured slopes.
## godot --resolution 844x390 -s res://tools/bed_pose_review.gd -- --out=/existing/path
var d: GameDirector
var scene: Node3D
var output := ""
var failed := false
var checks := 0

func _initialize() -> void:
	LevelState.auto_begin = false
	LevelState.begin(3, -1, 1, 0)
	SessionLog.disabled = true
	Records.path = "user://bed_pose_review.cfg"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="): output = arg.trim_prefix("--out=")
	_run.call_deferred()

func check(ok: bool, info: String) -> void:
	checks += 1
	if not ok:
		failed = true
		printerr("POSE FAIL ", info)

func frames(n: int) -> void:
	for i in n: await process_frame

func capture(label: String) -> void:
	if output == "": return
	if DisplayServer.get_name() == "headless":
		check(false, "images need a rendering window")
		return
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_jpg(output.path_join(label + ".jpg"), 0.87) == OK, "capture " + label)

func _place(level: bool) -> Vector3:
	var pick := Vector3.ZERO
	var score := INF
	for x in range(-22, 24, 2):
		for z in range(-22, 24, 2):
			if TerrainHeight.is_lake_at(x, z): continue
			var delta := absf(TerrainHeight.slope_at(x,z) - (2.0 if level else 15.0))
			if delta < score:
				score = delta
				pick = Vector3(x, TerrainHeight.height_at(x,z), z)
	return pick

## Sample the occupied volume against the *triangles*, not the bounding boxes
## of hollow domes. Bedding is the supporting surface and is excluded here.
func _check_clearance(view: ShelterInterior, tag: String, roof: Node3D) -> void:
	var samples: Array[Vector3] = []
	var to_head := view.foot_support.direction_to(view.head_support)
	for f in [-0.02, 0.42, 0.78, 1.0, 1.06]:
		var width := 0.13 if f > 0.9 or f < 0.1 else 0.19
		for offset in [-width, 0.0, width]:
			samples.append(view.foot_support.lerp(view.head_support, f) + to_head.cross(Vector3.UP) * offset)
	var fixtures := view.find_children("sec_*", "MeshInstance3D", true, false)
	if roof is MeshInstance3D: fixtures.append(roof)
	for item in fixtures:
		var mesh := item as MeshInstance3D
		if mesh.name in ["sec_floor", "sec_platform", "sec_bed", "sec_bag", "sec_pillow"]: continue
		var faces := mesh.mesh.get_faces()
		for p in samples:
			var start := mesh.to_local(view.to_global(p + Vector3.UP * 0.015))
			var end := mesh.to_local(view.to_global(p + Vector3.UP * 0.30))
			for i in range(0, faces.size(), 3):
				var hit = Geometry3D.segment_intersects_triangle(start, end, faces[i], faces[i + 1], faces[i + 2])
				if hit != null:
					check(false, "%s intersects %s at %s" % [tag, mesh.name, p])
					return
	check(true, tag + " clears shell and fixtures")

func _run() -> void:
	scene = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	d = scene.get_node("GameDirector")
	await frames(35)
	d.start_game()
	d.weather.time_scale = 0.0
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	# Keep the actual terrain and section camera. Remove overlay cards for the anatomy review.
	for canvas in scene.find_children("*", "CanvasLayer", true, false): canvas.visible = false
	var roofs := get_nodes_in_group("windthrow_roofs")
	for kind in ShelterPreset.create_all_presets():
		for level in [true, false]:
			if kind == "Tent" and not level: continue
			await _case(kind, _place(level), "flat" if level else "slope", null)
	check(not roofs.is_empty(), "third chapter contains natural root pocket")
	if not roofs.is_empty():
		var roof := roofs[0] as Node3D
		var bed := roof.to_global(Vector3(1.55, 0, -0.42))
		bed.y = SnowField.height_at(bed.x, bed.z)
		await _case("FallenLog", bed, "root", roof)
	print("POSE RESULT ", "FAIL" if failed else "PASS", " checks=", checks)
	scene.queue_free()
	await frames(4)
	quit(1 if failed else 0)

func _case(kind: String, point: Vector3, terrain: String, roof: Node3D) -> void:
	var site := ShelterSite.new()
	var dir := Vector3(0.7, 0.0, 1.0).normalized()
	if roof: dir = -roof.global_basis.z.normalized()
	site.setup(kind, dir, 2.4, TerrainHeight.slope_at(point.x,point.z), true)
	site.position = point
	site.windthrow_roof = roof
	scene.add_child(site)
	d.site = site
	for i in 5: site.advance()
	d.player.global_position = site.global_position + Vector3.UP * 0.7
	var tag := kind + "_" + terrain
	d._enter_shelter()
	if kind == "Tent":
		check(not d._in_shelter and site.interior_view() == null, "tent uses its exterior sleep flow")
	else:
		await create_timer(0.51).timeout
		var fig := d.player.visual_node
		var view := site.interior_view()
		check(view != null and d._in_shelter and root.get_camera_3d() == view.camera, tag + " entry")
		if view != null:
			if kind in ["BasicCave", "RaisedCave", "Quinzhee"]:
				check(view.find_child("sec_mound", true, false) != null, tag + " intact shell")
				var shovel := view.find_children("sec_shovel_*", "MeshInstance3D", true, false)
				check(shovel.size() == 2, tag + " shovel components")
				for equipped in [false, true]:
					view.show_equipment(equipped)
					for part in shovel:
						check(part.visible == equipped, tag + " shovel visibility")
				view.show_equipment(bool(d.gear.get("shovel", false)))
			if kind == "LeanTo":
				var axis := view.head_support.direction_to(view.foot_support)
				check(absf(axis.x) > 0.99, tag + " bed parallel to ridge")
				check(view.find_children("sec_thatchSide*", "MeshInstance3D", true, false).size() == 2, tag + " both wind screens")
			if kind in ["LeanTo","TreeWell","SnowTrench","RockOverhang","FallenLog"] and roof == null:
				var before := d.weather.current_time_minutes
				var caps := view.find_children("sec_snowload*", "MeshInstance3D", true, false)
				check(not caps.is_empty() and is_zero_approx(site.roof_cover),tag + " fresh caps")
				d.weather.advance_minutes(maxf(0, WeatherController.SNOW_START_MINUTES-before) + WeatherController.SNOW_RAMP_MINUTES + 2*d.tuning.roof_snow_minutes)
				site.update_roof_snow()
				check(site.roof_cover == 1.0 and caps[0].visible,tag + " loaded after clock jump")
				_check_clearance(view, tag+" loaded",roof)
				d.weather.current_time_minutes = before
				d.weather.advance_minutes(0.0)
				site.update_roof_snow()
			_check_clearance(view, tag, roof)
			var start := fig.global_transform
			check(start.is_equal_approx(view.rest_transform()), tag + " on support")
			check(absf(start.basis.determinant() - 1.0) < 0.001, tag + " upright surface normal")
			var head := fig.to_global(Vector3.UP * ShelterInterior.HIKER_HEAD_CENTER)
			check(head.distance_to(view.to_global(view.head_support)) < 0.19, tag + " head over cushion")
			await capture(tag + "_entry")
			# Exercise the physics parent independently: it can settle after a teleport on uneven ground.
			d.player.global_position.y += 0.50
			for i in 30: await physics_frame
			check(start.is_equal_approx(fig.global_transform), tag + " stable as collision body settles")
			await capture(tag + "_rest")
			var gpu := RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid())
			print("POSE ", tag, " slope=", snappedf(site.slope_deg, 0.1), " fps=", Engine.get_frames_per_second(), " gpu_ms=", gpu)
		d._leave_shelter()
		await create_timer(0.55).timeout
		check(not d._in_shelter and not fig.top_level and fig.position.is_equal_approx(d._figure_home) and is_zero_approx(fig.rotation.x), tag + " exit")
		check(d.player.controls_enabled and root.get_camera_3d() == d.rig.camera_3d, tag + " controls")
		await capture(tag + "_exit")
	d.site = null
	site.queue_free()
	await frames(2)
