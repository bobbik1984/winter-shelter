extends "res://tools/environment_detail_review.gd"
## Same seed, collectible sites, time, view, and graphic profile on both versions.
## godot --path . --resolution 1280x720 -s res://tools/environment_landmarks_review.gd -- --mobile-profile --out=<folder>

func _run() -> void:
	if DisplayServer.get_name() == "headless":
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(out)
	LevelState.begin(1, -1, 1, 0)
	var scene = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	d = scene.get_node("GameDirector")
	await frames(22)
	d.graphics.level = 0
	d.graphics.apply()
	d.start_game()
	d.weather.time_scale = 0
	d.weather.current_time_minutes = 825
	d.weather._apply_sun()
	d.player.controls_enabled = false
	d.player.set_physics_process(false)
	var rig: IsometricCameraRig = d.rig
	var forest = get_first_node_in_group("forest")
	var clusters: Array = LandFeatures.rocks.duplicate()
	var crags: Array = []
	var stumps: Array = []
	for group in forest.find_children("*", "MultiMeshInstance3D", true, false):
		var is_outcrop := String(group.name).begins_with("Outcrop")
		if not is_outcrop and not String(group.name).begins_with("Stump"): continue
		var bucket := crags if is_outcrop else stumps
		var mm := group.multimesh as MultiMesh
		for i in mm.instance_count:
			var origin: Vector3 = group.to_global(mm.get_instance_transform(i).origin)
			bucket.append(Vector2(origin.x, origin.z))
	var points := {"cluster": clusters, "crag": crags, "birch": [], "deadwood": [], "grass": [], "wet_log": [], "stump": stumps}
	for item in get_nodes_in_group("interactables"):
		if item is Interactable and item.kind in ["birch", "deadwood", "grass", "wet_log"]:
			var model := item.get_parent() as Node3D
			if model.get_child(0) is MeshInstance3D:
				points[item.kind].append(Vector2(model.global_position.x, model.global_position.z))
	var trees: PackedVector2Array = forest.spruce_points.duplicate()
	trees.append_array(get_first_node_in_group("scenery").spruce_points)
	var home := Vector2(d.player.global_position.x, d.player.global_position.z)
	for layer in root.find_children("*", "CanvasLayer", true, false):
		layer.visible = false
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	for key in ["cluster", "crag", "birch", "deadwood", "grass", "stump", "wet_log"]:
		assert(not points[key].is_empty(), "No fixture candidates for " + key)
		var angle := 215.0 if key == "crag" else 135.0
		rig.orbit_by(wrapf(angle - rig.camera_yaw_degrees, -180.0, 180.0))
		var anchor := _clear_angle(points[key], home, trees, rig)
		var p := Vector3(anchor.x, TerrainHeight.height_at(anchor.x, anchor.y), anchor.y)
		var figure := p + rig.global_basis.x * (2.8 if key == "grass" else 3.7)
		figure.y = TerrainHeight.height_at(figure.x, figure.z) + 0.03
		d.player.global_position = figure
		if key == "cluster":
			rig.clear_focus()
			rig.global_position = figure
			await _capture("play", anchor)
		var lift: float = {"birch": 2.9, "deadwood": 3.3, "grass": 0.32, "cluster": 0.72, "crag": 1.9, "stump": 0.43, "wet_log": 0.6}[key]
		var zoom: float = {"birch": 0.61, "deadwood": 0.64, "grass": 0.29, "cluster": 0.4, "crag": 0.89, "stump": 0.30, "wet_log": 0.40}[key]
		var aim := p + Vector3.UP * lift
		if key == "grass": aim += rig.global_basis.x * 0.45
		rig.global_position = aim
		rig.set_focus(aim, zoom)
		await _capture(key, anchor)
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), false)
	print("LANDMARKS PASS")
	scene.queue_free()
	await frames(3)
	quit()

func _clear_angle(candidates: Array, near: Vector2, trees: PackedVector2Array, rig: IsometricCameraRig) -> Vector2:
	var toward_camera := Vector2(rig.global_basis.z.x, rig.global_basis.z.z).normalized()
	var best: Vector2 = candidates[0]
	var high := -INF
	for p: Vector2 in candidates:
		var clearance := 10.0
		for t in trees:
			var q := Geometry2D.get_closest_point_to_segment(t, p, p + toward_camera * 9.0)
			clearance = minf(clearance, q.distance_to(t))
		var score := clearance - TerrainHeight.slope_at(p.x, p.y) * 0.07 - p.distance_to(near) * 0.025
		if score > high:
			high = score
			best = p
	return best

func _capture(label: String, anchor: Vector2) -> void:
	await frames(28)
	await RenderingServer.frame_post_draw
	var start := Time.get_ticks_usec()
	var gpu_ms := 0.0
	for i in 16:
		await RenderingServer.frame_post_draw
		gpu_ms += RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid())
	var fps := 16000000.0 / maxf(1, Time.get_ticks_usec() - start)
	print("LANDMARK ", label, " at=", anchor, " fps=", fps, " gpu_ms=", gpu_ms / 16.0,
		" draw=", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		" triangles=", Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	await shot(label)
