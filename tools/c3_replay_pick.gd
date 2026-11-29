extends RefCounted

## Private review helper. Launched by c3_rootwell_review after its camera is frozen.
## One UV and state per process, so no previously lit fire or spent bark can leak in.
var review
var d
var camera: Camera3D
var size: Vector2

func _reject(reason: String) -> bool:
	printerr("C3_REPLAY_ERROR ", reason)
	return false

func run(scene_tree, specification: String) -> bool:
	review = scene_tree
	d = review.d
	Loc.lang = "zh"
	camera = review.cam
	size = review.root.get_visible_rect().size
	var values := specification.split(",")
	if values.size() != 2 or not values[0].is_valid_float() or not values[1].is_valid_float():
		return _reject("Expected --replay-uv=x,y")
	var uv := Vector2(values[0].to_float(), values[1].to_float())
	var state := ""
	var key_path := "res://playtests/c3_review/key.json"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--state="): state = arg.trim_prefix("--state=")
		if arg.begins_with("--key="): key_path = arg.trim_prefix("--key=")
	if state not in ["natural", "furnished"] or not Rect2(Vector2.ZERO, Vector2.ONE).has_point(uv):
		return _reject("Expected a normalized image UV and --state=natural or furnished")
	var key = JSON.parse_string(FileAccess.get_file_as_string(key_path))
	if not key is Dictionary or int(key["seed"]) != LevelState.game_seed or int(key["roof_index"]) != review.roof_index:
		return _reject("Captured map or roof mismatch")
	if state == "furnished":
		d._place_site()
		if d.site == null or d.site.windthrow_roof != review.roof:
			return _reject("Furnished site did not attach to original roof")
		d._step_back()
		d.site.builder.current_stage = ShelterBuilder.STAGES_MAX
		d.site._refresh()
	var goal := uv * size
	var nearest := INF
	var ground := Vector3.ZERO
	var calibration_error := 0.0
	for sample: Dictionary in key["fire"][state]["samples"]:
		var world := _ground(float(sample.world_xz[0]), float(sample.world_xz[1]))
		var recorded := Vector2(sample.uv[0], sample.uv[1]) * size
		var current := camera.unproject_position(world)
		calibration_error = maxf(calibration_error, current.distance_to(recorded))
		var dist := recorded.distance_squared_to(goal)
		if dist < nearest:
			nearest = dist
			ground = world
	if calibration_error >= 1.0:
		return _reject("Camera or terrain differs from capture; maximum error %.5f viewport pixels" % calibration_error)
	# Work in the actual tilted camera's projection, including the asymmetric frustum.
	for iteration in 10:
		var here := camera.unproject_position(ground)
		var residual := goal - here
		if residual.length() < 0.01: break
		var step := 0.02
		var dx := (camera.unproject_position(_ground(ground.x + step, ground.z)) - here) / step
		var dz := (camera.unproject_position(_ground(ground.x, ground.z + step)) - here) / step
		var determinant := dx.cross(dz)
		if absf(determinant) < 0.00001: return _reject("Degenerate ground projection")
		ground = _ground(ground.x + residual.cross(dz) / determinant, ground.z + dx.cross(residual) / determinant)
	var projection_error := camera.unproject_position(ground).distance_to(goal)
	if projection_error >= 1.0: return _reject("Ground pick could not be projected exactly")
	if not review.get_nodes_in_group("campfires").is_empty():
		return _reject("Fresh replay has an existing fire")
	if not _stand_for_fire(ground, goal):
		return _reject("No clear stance reproduces the clicked fire position within one viewport pixel")
	d.inventory.wood = d.tuning.fire_wood_cost
	d.inventory.bark = d.tuning.fire_tinder_cost
	var actual: Vector3 = d._fire_place()
	var actual_error := camera.unproject_position(actual).distance_to(goal)
	var exposure: float = d.fire_exposure_at(actual)
	var check: Dictionary = d.fire_check_at(actual)
	var stance: Vector3 = d.player.global_position
	var facing: Vector3 = d.player.facing()
	var wood_before: int = d.inventory.wood
	var bark_before: int = d.inventory.bark
	var visible_hold: Dictionary = await _hold_fire()
	if not visible_hold["completed"]:
		return _reject("Fire key did not complete a visible normal hold: " + JSON.stringify(visible_hold))
	var wood_after: int = d.inventory.wood
	var bark_after: int = d.inventory.bark
	var all_fires: Array = review.get_nodes_in_group("campfires")
	var fire := all_fires[0] as Campfire if all_fires.size() == 1 else null
	var lit := fire != null and fire.lit
	if lit != bool(check.ok):
		return _reject("Actual ignition and preceding placement check disagree")
	if lit and fire.global_position.distance_to(actual) > 0.001:
		return _reject("Spawned fire moved from the requested position")
	d.player.global_position = review.bed
	var night: Dictionary = d.night_input()
	var dist_to_bed := Vector2(actual.x - review.bed.x, actual.z - review.bed.z).length()
	var local: Vector3 = review.roof.to_local(ground)
	var outdoors := not (local.x >= 0.55 and local.x <= 2.55 and absf(local.z) < 0.85)
	var result := {"fixture": key.fixture, "view": state, "uv": [uv.x, uv.y], "lang": Loc.lang,
		"viewport_px": [size.x, size.y], "calibration_max_error_px": calibration_error,
		"ground_error_px": projection_error, "requested_ground_xyz": [ground.x, ground.y, ground.z],
		"actual_fire_error_px": actual_error, "actual_attempt_xyz": [actual.x, actual.y, actual.z],
		"stance_xyz": [stance.x,stance.y,stance.z], "facing_xz": [facing.x,facing.z],
		"fire_exposure": exposure, "blowout_threshold": d.tuning.fire_blowout_dot,
		"actually_ignited": lit, "reason": check.reason, "outside_roof": outdoors,
		"hold_hint": visible_hold["hint"], "hold_progress": visible_hold["progress"],
		"final_toast": visible_hold["toast"], "game_minutes_spent": visible_hold["minutes"],
		"wood_before": wood_before, "wood_after": wood_after,
		"bark_before": bark_before, "bark_after": bark_after,
		"bed_distance_m": dist_to_bed, "night_reach_m": d.tuning.night_fire_reach_m,
		"within_bed_range": dist_to_bed <= d.tuning.night_fire_reach_m,
		"night_input_fire_near": bool(night.get("campfire_near",false)),
		"night_input_fire_lit": bool(night.get("fire_lit",false))}
	print("C3_REPLAY_RESULT ", JSON.stringify(result))
	return true

func _fire_key(pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = KEY_F
	event.physical_keycode = KEY_F
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func _hold_fire() -> Dictionary:
	# The capture hides canvas layers and freezes its director. Restore the normal
	# prompt path; physics and camera stay fixed at the measured position.
	d.ui.visible = true
	d.set_process(true)
	HoldAssist.enabled = false
	var start: float = d.weather.current_time_minutes
	_fire_key(true)
	var hint := ""
	var progress := 0.0
	var completed := false
	var toast := ""
	# Each wait is a presented frame of the live UI at the fixture's fixed 30 fps.
	for frame in ceili(float(d.tuning.fire_hold_seconds) * 60.0) + 30:
		await RenderingServer.frame_post_draw
		if hint.is_empty() and d._fire_hold > 0 and d.ui.visible and d.ui._prompt_label.is_visible_in_tree() and d.ui._progress.value > 0:
			hint = d.ui._prompt_label.text
			progress = d.ui._progress.value
		elif not hint.is_empty() and d._fire_hold < 0:
			toast = d.ui._toast.text
			completed = true
			break
	_fire_key(false)
	return {"completed": completed, "hint": hint, "progress": progress, "toast": toast,
		"minutes": float(d.weather.current_time_minutes) - start}

func _ground(x: float, z: float) -> Vector3:
	return Vector3(x, SnowField.height_at(x, z), z)

func _stand_for_fire(ground: Vector3, goal: Vector2) -> bool:
	var best := INF
	var best_stance := Vector3.ZERO
	var best_yaw := 0.0
	var body: CharacterBody3D = d.player
	var shape := body.get_node("CollisionShape3D") as CollisionShape3D
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape.shape
	query.collision_mask = body.collision_mask
	query.exclude = [body.get_rid()]
	var space := body.get_world_3d().direct_space_state
	for degree in 360:
		var yaw := deg_to_rad(degree)
		body.global_position = ground
		d.player.visual_node.rotation.y = yaw
		var offset: Vector3 = d._fire_place() - ground
		body.global_position = _ground(ground.x - offset.x, ground.z - offset.z)
		var placed: Vector3 = d._fire_place()
		var error := camera.unproject_position(placed).distance_to(goal)
		if error >= best: continue
		# Clearance test lifts the capsule slightly to ignore contact with the ground.
		# The actual actor remains positioned on the sampled terrain.
		query.transform = shape.global_transform.translated(Vector3.UP * 0.08)
		if not space.intersect_shape(query, 1).is_empty(): continue
		best = error
		best_stance = body.global_position
		best_yaw = yaw
	body.global_position = best_stance
	d.player.visual_node.rotation.y = best_yaw
	return best < 1.0
