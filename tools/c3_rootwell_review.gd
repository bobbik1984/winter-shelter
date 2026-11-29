extends "res://tools/shelter_gallery.gd"

## Render both states of one real Chapter 3 windthrow with the same gameplay camera.
## Use a window and --fixed-fps 30. The player's HTML only reads the pictures.
var roof_index := 0
var angle_offset := 16.0
var cam: Camera3D
var roof: Node3D
var bed: Vector3
var entrance: Vector3
var review_id := ""

func _run() -> void:
	var replay_pick := false
	var key_path := "res://playtests/c3_review/key.json"
	var clock_minutes := -1.0
	var clock_source := "chapter"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--roof="): roof_index = arg.trim_prefix("--roof=").to_int()
		if arg.begins_with("--angle="): angle_offset = arg.trim_prefix("--angle=").to_float()
		if arg.begins_with("--replay-uv="): replay_pick = true
		if arg.begins_with("--key="): key_path = arg.trim_prefix("--key=")
		if arg.begins_with("--clock-minutes="):
			var value := arg.trim_prefix("--clock-minutes=")
			if not value.is_valid_float() or not _is_day_minute(value.to_float()):
				_fail("--clock-minutes must be in [0,1440)")
				return
			clock_minutes = value.to_float()
			clock_source = "argument"
	if replay_pick:
		var key = JSON.parse_string(FileAccess.get_file_as_string(key_path))
		if not key is Dictionary or not _is_day_minute(key.get("clock_minutes")):
			_fail("Missing or invalid clock_minutes in " + key_path)
			return
		var recorded: float = key["clock_minutes"]
		if clock_minutes >= 0 and not is_equal_approx(clock_minutes, recorded):
			_fail("Replay clock must match the selected key")
			return
		clock_minutes = recorded
		clock_source = "key"
	if out_dir.is_empty() or DisplayServer.get_name() == "headless":
		_fail("Window and --out=<directory> required")
		return
	out_dir = ProjectSettings.globalize_path(out_dir)
	if DirAccess.make_dir_recursive_absolute(out_dir) != OK:
		_fail("Cannot create output directory: " + out_dir)
		return
	Records.path = "user://c3_capture.cfg"
	LevelState.begin(3, -1, 1, 0)
	var chapter_minutes := float(LevelState.roll["start_minutes"])
	if clock_minutes >= 0:
		# Restore before scene creation so sunlight, weather and the director's initial
		# clock all take the same path as a normal chapter start.
		LevelState.roll["start_minutes"] = clock_minutes
	main_n = load("res://scenes/main.tscn").instantiate()
	root.add_child(main_n)
	current_scene = main_n
	d = main_n.get_node("GameDirector")
	await _frames(42)
	d.start_game()
	d.weather.time_scale = 0
	var expected_minutes := chapter_minutes if clock_minutes < 0 else clock_minutes
	if not is_equal_approx(float(d.weather.current_time_minutes), expected_minutes):
		_fail("Live weather clock disagrees with the selected capture time")
		return
	print("C3_CLOCK source=", clock_source, " chapter_start_minutes=", chapter_minutes,
		" clock_minutes=", d.weather.current_time_minutes)
	d.player.set_physics_process(false)
	d.player.controls_enabled = false
	var roofs := get_nodes_in_group("windthrow_roofs")
	if roof_index < 0 or roof_index >= roofs.size():
		_fail("Map has %d windthrow roofs" % roofs.size())
		return
	roof = roofs[roof_index] as Node3D
	# Place the unmodified targeting ghost directly onto the existing landmark.
	d.build.preset_id = "FallenLog"
	var yaw: float = d.player.visual_node.rotation.y
	var ghost_offset := Vector3(sin(yaw), 0, cos(yaw)) * float(d.tuning.ghost_distance_m)
	d.player.global_position = _ground(roof.global_position - ghost_offset)
	d.build._update_site()
	if not d.build.valid or d.build.windthrow_roof != roof:
		_fail("Existing landmark was not selected: " + String(d.build.reason))
		return
	bed = d.build.site_pos
	entrance = d.build.entrance_dir
	var rig: IsometricCameraRig = d.rig
	var look_from := entrance.rotated(Vector3.UP, deg_to_rad(angle_offset))
	var target_yaw := rad_to_deg(atan2(look_from.x, look_from.z))
	rig.orbit_by(wrapf(target_yaw - rig.camera_yaw_degrees, -180.0, 180.0))
	var focus := bed + Vector3.UP * 0.55
	rig.set_focus(focus, 0.48)
	rig.global_position = focus
	# Stand beside the site, out of the way of the sleeping and fire spots.
	d.player.global_position = _ground(bed + entrance.cross(Vector3.UP) * 3.0 + entrance * 1.2)
	d.set_process(false)
	_hide_hud()
	await _frames(60)
	rig.set_process(false)
	cam = root.get_camera_3d()
	if cam != rig.camera_3d:
		_fail("Gameplay camera is not current")
		return
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--replay-uv="):
			var replay = load("res://tools/c3_replay_pick.gd").new()
			var replay_ok: bool = await replay.run(self, arg.trim_prefix("--replay-uv="))
			quit(0 if replay_ok else 1)
			return
	var transform_before := cam.global_transform
	var projection_before := cam.get_camera_projection()
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	if not await _capture("natural.png"):
		return
	for i in range(1, 8):
		await _frames(2)
		if not await _capture("motion_%d.jpg" % i):
			return
	var natural_fire := _fire_grid()
	# The placement snapshot above is still valid. The normal director attaches the
	# site to that exact root. Advance construction only for the second picture.
	var figure_position: Vector3 = d.player.global_position
	d._place_site()
	if d.site == null or d.site.windthrow_roof != roof:
		_fail("Placed site lost the windthrow")
		return
	d._step_back()
	d.player.global_position = figure_position
	d.player.visual_node.rotation.y = yaw
	d.site.builder.current_stage = ShelterBuilder.STAGES_MAX
	d.site._refresh()
	_hide_hud()
	await _frames(4)
	if cam.global_transform != transform_before or cam.get_camera_projection() != projection_before:
		_fail("Camera/framing changed between captures")
		return
	if not await _capture("furnished.png"):
		return
	review_id = "c3-%s-%s-%s-%s" % [LevelState.game_seed, roof_index, angle_offset,
		FileAccess.get_sha256(out_dir.path_join("natural.png")).substr(0, 12)]
	var furnished_fire := _fire_grid()
	var key := _answer_key(natural_fire, furnished_fire)
	if natural_fire["eligible"] == 0 or furnished_fire["eligible"] == 0:
		_fail("No outside fire in reach; select a different --roof index")
		return
	if not _save_json("key.json", key):
		_fail("Cannot write fixture identification or private key")
		return
	# A local script also loads under file:// without an HTTP server or CORS.
	var manifest := FileAccess.open(out_dir.path_join("session.js"), FileAccess.WRITE)
	if manifest == null:
		_fail("Cannot write public session id")
		return
	manifest.store_string("window.C3_FIXTURE = " + JSON.stringify(review_id) + ";")
	manifest.close()
	print("C3_CAPTURE_PASS ", review_id, " eligible fire samples (natural/furnished)=",
		natural_fire["eligible"], "/", furnished_fire["eligible"],
		" FPS=", Engine.get_frames_per_second(), " GPU ms=",
		RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid()))
	quit(0)

func _ground(p: Vector3) -> Vector3:
	return Vector3(p.x, SnowField.height_at(p.x, p.z), p.z)

func _is_day_minute(value: Variant) -> bool:
	return (value is float or value is int) and is_finite(float(value)) and float(value) >= 0 and float(value) < 1440

func _uv(p: Vector3) -> Array:
	var uv := cam.unproject_position(p) / root.get_visible_rect().size
	return [uv.x, uv.y]

func _fire_grid() -> Dictionary:
	var saved_wood: int = d.inventory.wood
	var saved_bark: int = d.inventory.bark
	d.inventory.wood = d.tuning.fire_wood_cost
	d.inventory.bark = d.tuning.fire_tinder_cost
	var samples := []
	var eligible := 0
	var reach: float = d.tuning.night_fire_reach_m
	# A projected ground grid allows several distinct answers. No fire is staged.
	# Include one extra metre so picks just outside overnight reach can be distinguished.
	var spacing := 0.35
	var steps := ceili((reach + 1.0) / spacing)
	for x in range(-steps, steps + 1):
		for z in range(-steps, steps + 1):
			var offset := Vector3(x * spacing, 0, z * spacing)
			var pos := _ground(bed + offset)
			var local := roof.to_local(pos)
			# Same roof footprint that grants natural cover in night_input().
			var under_roof := local.x >= 0.55 and local.x <= 2.55 and absf(local.z) < 0.85
			var check: Dictionary = d.fire_check_at(pos)
			var ok := bool(check["ok"]) and offset.length() <= reach and not under_roof
			if ok: eligible += 1
			samples.append({"uv": _uv(pos), "world_xz": [pos.x, pos.z],
				"ok": ok, "can_ignite": check["ok"], "reason": check["reason"],
				"distance_m": offset.length(), "under_roof": under_roof})
	d.inventory.wood = saved_wood
	d.inventory.bark = saved_bark
	return {"samples": samples, "eligible": eligible, "spacing_m": spacing}

func _answer_key(natural_fire: Dictionary, furnished_fire: Dictionary) -> Dictionary:
	var upwind: Vector3 = d.wind.get_wind_direction_3d()
	var screen_wind := (cam.unproject_position(bed + upwind) - cam.unproject_position(bed)).normalized()
	var wind_octant := posmod(roundi(atan2(screen_wind.x, -screen_wind.y) / (PI / 4)), 8)
	var bedding := []
	# Corners of the finished bough bed, centred between both visible bough clumps.
	# The rectangle is a pointing tolerance for this review, not a simulation rule.
	for offset: Vector2 in [Vector2(-0.88,-0.40), Vector2(0.88,-0.40),
			Vector2(0.88,0.62), Vector2(-0.88,0.62)]:
		bedding.append(_uv(_ground(d.site.to_global(Vector3(offset.x, 0, offset.y))) + Vector3.UP * 0.04))
	return {"fixture": review_id, "stage": LevelState.stage, "map_index": LevelState.map_index,
		"chapter": LevelState.level.index, "seed": LevelState.game_seed, "roof_index": roof_index,
		"viewport": [root.get_visible_rect().size.x, root.get_visible_rect().size.y],
		"wind_from_world_xz": [upwind.x, upwind.z], "wind_from_screen": [screen_wind.x, screen_wind.y],
		"wind_screen_octant": wind_octant, "bedding_polygon_uv": bedding,
		"fire_reach_m": d.tuning.night_fire_reach_m, "clock_minutes": d.weather.current_time_minutes,
		"fire": {"natural": natural_fire, "furnished": furnished_fire}}

func _capture(filename: String) -> bool:
	await RenderingServer.frame_post_draw
	var picture := root.get_texture().get_image()
	var path := out_dir.path_join(filename)
	var error := picture.save_jpg(path, 0.90) if filename.ends_with(".jpg") else picture.save_png(path)
	if error != OK:
		_fail("Cannot save " + path)
	return error == OK

func _save_json(filename: String, data: Dictionary) -> bool:
	var f := FileAccess.open(out_dir.path_join(filename), FileAccess.WRITE)
	if f == null: return false
	f.store_string(JSON.stringify(data))
	f.flush()
	return f.get_error() == OK

func _fail(reason: String) -> void:
	printerr("C3_CAPTURE_FAIL ", reason)
	quit(1)
