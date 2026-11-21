extends "res://tools/shelter_gallery.gd"

## Capture finished sites through the gameplay rig at a repeatable entrance and side/rear angle.
## godot --path . --resolution 1280x720 -s res://tools/shelter_orbit_review.gd -- --mobile-profile --out=<directory>

const FORMS := ["SnowTrench", "Quinzhee", "TreeWell", "RockOverhang", "LeanTo", "FallenLog", "Tent"]

func _run() -> void:
	if DisplayServer.get_name() == "headless" or out_dir.is_empty():
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(out_dir)
	Records.path = "user://test_orbit_gallery.cfg"
	LevelState.begin(1, -1, 1, 0)
	main_n = load("res://scenes/main.tscn").instantiate()
	root.add_child(main_n)
	current_scene = main_n
	d = main_n.get_node("GameDirector")
	await _frames(18)
	d.graphics.level = 1
	d.graphics.apply()
	d.start_game()
	d.weather.time_scale = 0
	d.weather.current_time_minutes = 12.5 * 60
	d.weather._apply_sun()
	d.player.controls_enabled = false
	d.player.set_physics_process(false)
	var rig: IsometricCameraRig = d.rig
	var open := _open_spot(d.player.global_position)
	var yaw := rig.camera_yaw_degrees
	var door := Vector3.BACK.rotated(Vector3.UP, deg_to_rad(yaw - 22))
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	for preset in FORMS:
		if not only.is_empty() and preset not in only: continue
		var pos := open
		if preset == "TreeWell":
			var tree_pos := _tree_with_clear_approach(open, door)
			print("TREE FIXTURE ", tree_pos, " snow=", TerrainHeight.snow_depth_at(tree_pos.x, tree_pos.y))
			pos = Vector3(tree_pos.x, SnowField.height_at(tree_pos.x, tree_pos.y), tree_pos.y)
		var site := ShelterSite.new()
		site.setup(preset, door, 2.6, 0.0, preset in ["FallenLog", "RockOverhang"])
		site.position = pos
		main_n.add_child(site)
		d.site = site
		if preset == "TreeWell":
			# Hold the completed-build camera long enough to capture both sides of its cutaway.
			d.session.complete()
			d.set_process(false)
		site.builder.current_stage = 5
		site._refresh()
		var figure_pos := pos + Vector3.UP.cross(door) * 3.05 + door * 0.35
		figure_pos.y = SnowField.height_at(figure_pos.x, figure_pos.z) + 0.04
		d.player.global_position = figure_pos
		var aim := pos + Vector3.UP * (0.58 if preset == "TreeWell" else 0.40)
		rig.set_focus(aim, 0.49 if preset == "TreeWell" else 0.40)
		rig.global_position = aim
		for angle in [0, 105]:
			var difference := wrapf(yaw + angle - rig.camera_yaw_degrees, -180.0, 180.0)
			rig.orbit_by(difference)
			assert(absf(angle_difference(rig.rotation.y, deg_to_rad(yaw + angle))) < 0.001)
			d._update_section(preset == "TreeWell")
			_hide_hud()
			await _frames(25)
			assert(rig.is_focusing() and rig._focus_blend > 0.99)
			# Measure settled frames before PNG readback and encoding stall the render thread.
			await RenderingServer.frame_post_draw
			var start := Time.get_ticks_usec()
			var gpu_ms := 0.0
			for sample in 16:
				await RenderingServer.frame_post_draw
				gpu_ms += RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid())
			var fps := 16000000.0 / maxf(1, Time.get_ticks_usec() - start)
			print("REVIEW_METRICS ", preset, " angle=", angle, " fps=", fps, " gpu_ms=", gpu_ms / 16,
				" draw=", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
				" triangles=", Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
			await _shot("%s_%d" % [preset, angle])
		d.set_process(true)
		d.session.reset()
		d._update_section(false)
		d.site = null
		site.queue_free()
		await _frames(2)
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), false)
	print("ORBIT GALLERY PASS")
	main_n.queue_free()
	await _frames(3)
	quit()

# Prefer an old spruce with buildable snow and room around the uphill camera path.
func _tree_with_clear_approach(near: Vector3, door: Vector3) -> Vector2:
	var best: Vector2 = OldSpruces.nearest(Vector2(near.x, near.z)).point
	var score_max := -INF
	var forest := get_first_node_in_group("forest")
	for p: Vector2 in OldSpruces.points:
		if TerrainHeight.snow_depth_at(p.x, p.y) < d.tuning.tree_well_min_snow_m: continue
		var clearance := 12.0
		for other: Vector2 in forest.spruce_points:
			if p.distance_to(other) > 0.05: clearance = minf(clearance, p.distance_to(other))
		for sphere: Vector3 in forest.rock_spheres:
			clearance = minf(clearance, p.distance_to(Vector2(sphere.x, sphere.y)) - sphere.z)
		for rock: Vector2 in LandFeatures.rocks:
			clearance = minf(clearance, p.distance_to(rock) - 1.5)
		var exposure := 0.0
		for deg in [22.0, 127.0]:
			var flank := door.rotated(Vector3.UP, deg_to_rad(deg))
			for dist in [2.0, 5.0]:
				var q: Vector2 = p + Vector2(flank.x, flank.z) * dist
				exposure = maxf(exposure, SnowField.height_at(q.x, q.y) - SnowField.height_at(p.x, p.y))
		var score := clearance - exposure * 5.0 - SnowField.slope_at(p.x, p.y) * 0.15 - p.distance_to(Vector2(near.x, near.z)) * 0.016
		if score > score_max:
			score_max = score
			best = p
	return best
