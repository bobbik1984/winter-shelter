extends "res://tools/chapter_bot.gd"
## Run each case in a fresh process on the same --map=N.
## --case=frame measures the opening. maps lists rerolls covering each valley/wind
## combination. survey adds real movement and held probes.
## near/far build at those exact sites with chapter_bot's timed travel model.
## Supply --out=/existing/directory on a windowed run to save screenshots.

var pair: Dictionary
var failures: Array[String] = []
var review_case: String
var budget_walk_minutes := 0.0

func _initialize() -> void:
	LevelState.auto_begin = false
	SessionLog.disabled = true
	Records.path = "user://u2_review_%d.cfg" % OS.get_process_id()
	Loc.lang = "zh"
	_run.call_deferred()

func _check(ok: bool, message: String) -> bool:
	if not ok:
		failures.append(message)
		printerr("FAIL ", message)
	return ok

func _xz(pos: Vector3) -> Vector2:
	return Vector2(pos.x, pos.z)

func _surface(q: Vector2) -> Vector3:
	return Vector3(q.x, SnowField.height_at(q.x, q.y), q.y)

func _closest_resource(q: Vector2, kinds: Array) -> Interactable:
	var closest: Interactable = null
	var best := INF
	for node in get_nodes_in_group("interactables"):
		var it := node as Interactable
		if it == null or it.kind not in kinds or it.current_prompt().is_empty():
			continue
		var distance := _xz(it.global_position).distance_squared_to(q)
		if distance < best:
			best = distance
			closest = it
	return closest

func _shot(name_: String) -> void:
	var out := _arg("out", "")
	if out.is_empty():
		return
	if not _check(DisplayServer.get_name() != "headless", "screenshots need a display"):
		return
	# Skip the first frames spent loading the scene. Measure rendered frames so
	# physics catch-up at startup cannot appear as a one-frame FPS sample.
	for i in range(24):
		await RenderingServer.frame_post_draw
	var elapsed_start := Time.get_ticks_usec()
	var gpu_ms := 0.0
	const FRAME_COUNT := 36
	for i in range(FRAME_COUNT):
		await RenderingServer.frame_post_draw
		gpu_ms += RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid())
	var render_fps := FRAME_COUNT * 1000000.0 / maxi(1, Time.get_ticks_usec() - elapsed_start)
	var path := out.path_join("u2_%d_%s.png" % [LevelState.game_seed, name_])
	_check(root.get_texture().get_image().save_png(path) == OK, "write " + path)
	print("U2 SHOT ", path, " fps=", snappedf(render_fps, 0.1),
		" gpu_ms=", snappedf(gpu_ms / FRAME_COUNT, 0.01), " frames=", FRAME_COUNT)

func _inspect() -> void:
	var cam := root.get_camera_3d()
	var bounds := root.get_visible_rect()
	var wood_distance := {}
	for label in ["near", "far"]:
		var q: Vector2 = pair[label]
		var point := _surface(q)
		var screen := cam.unproject_position(point)
		var on_screen := not cam.is_position_behind(point) and bounds.has_point(screen)
		_check(on_screen, "%s site off opening screen at %s in %s" % [label, screen, bounds])
		var wood := _closest_resource(q, ["deadwood"])
		var bed := _closest_resource(q, ["grass", "bough"])
		if not _check(wood != null and bed != null, "%s site needs live wood and bedding" % label):
			continue
		wood_distance[label] = q.distance_to(_xz(wood.global_position))
		var cover: float = d.wind_shelter_at(point, d.tuning.wind_body_height_m)
		_check(cover > 0.0, "%s site has zero effective wind cover" % label)
		var depth := SnowField.snow_at(q.x, q.y)
		if label == "near":
			_check(depth >= d.tuning.snow_depth_trench_wall_min_m and depth < d.tuning.snow_depth_cave_min_m, "near depth must support a trench, below cave depth")
		else:
			_check(depth >= d.tuning.snow_depth_raised_cave_min_m, "far depth must support raised cave")
		print("U2 SITE ", JSON.stringify({"label":label, "xz":str(q), "depth_m":depth,
			"slope_deg":SnowField.slope_at(q.x, q.y), "cover":cover, "screen_fraction":str(screen / bounds.size),
			"from_spawn_m":q.distance_to(MapLayout.spawn()),
			"wood_m":wood_distance[label], "wood":str(wood.get_path()), "bedding":str(bed.get_path()),
			"bedding_m":q.distance_to(_xz(bed.global_position))}))
	if wood_distance.size() == 2:
		_check(wood_distance.near < wood_distance.far, "near site must be closer to real, standing harvestable wood")

func _move_input(direction: Vector2) -> void:
	var v := Vector3(direction.x, 0, direction.y).rotated(Vector3.UP, -p._camera_yaw())
	var strengths := {"move_left":-v.x, "move_right":v.x, "move_up":-v.z, "move_down":v.z}
	for action in strengths:
		if strengths[action] > 0.001:
			Input.action_press(action, strengths[action])
		else:
			Input.action_release(action)

## Actual player controls and collision, including on slopes. No teleport on survey.
func _walk_input(target: Vector2, radius: float, leg: String) -> bool:
	var start: float = d.weather.current_time_minutes
	var length_m := 0.0
	var last := _xz(p.global_position)
	var best := last.distance_to(target)
	var stalled := 0
	for frame in range(1800):
		var pos := _xz(p.global_position)
		length_m += pos.distance_to(last)
		last = pos
		if pos.distance_to(target) <= radius:
			_move_input(Vector2.ZERO)
			print("U2 WALK ", leg, " actual_m=", snappedf(length_m, 0.01), " game_min=", snappedf(d.weather.current_time_minutes - start, 0.01))
			return true
		var direction := pos.direction_to(target)
		# A short lateral step can go around a trunk on an otherwise clear trail.
		if pos.distance_to(target) < best - 0.1:
			best = pos.distance_to(target)
			stalled = 0
		else:
			stalled += 1
		if stalled > 30 and stalled % 120 < 65:
			direction = direction.rotated(PI * 0.4 if (stalled / 120) % 2 == 0 else -PI * 0.4)
		_move_input(direction)
		await physics_frame
	_move_input(Vector2.ZERO)
	return _check(false, "physical walk stalled on %s at %s, target %s" % [leg, str(last), str(target)])

func _probe_at(q: Vector2, label: String) -> void:
	var dir := _xz(p.global_position).direction_to(q)
	if dir.is_zero_approx():
		dir = Vector2.RIGHT
	if not await _walk_input(q - dir * 0.6, 0.18, label + ":probe"):
		return
	p.visual_node.rotation.y = atan2(q.x - p.global_position.x, q.y - p.global_position.z)
	var count: int = d._probe_count
	Input.action_press("probe")
	for i in range(ceili(d.tuning.probe_seconds * Engine.physics_ticks_per_second) + 8):
		await physics_frame
	Input.action_release("probe")
	await physics_frame
	if not _check(d._probe_count == count + 1 and d._markers.size() == count + 1, "held probe must leave marker " + label):
		return
	var marked: Vector3 = d._probe_points.back()
	var depth := SnowField.snow_at(marked.x, marked.z)
	_check(_xz(marked).distance_to(q) <= 0.35, "probe landed too far from " + label)
	var text := (d._markers.back() as Node).find_children("*", "Label3D", true, false)
	_check(not text.is_empty() and text[0].text == "%.1f m" % depth, "marker must retain measured depth for " + label)
	if label == "near":
		_check(depth >= d.tuning.snow_depth_trench_wall_min_m and depth < d.tuning.snow_depth_cave_min_m, "near probe must read trench depth")
	else:
		_check(depth >= d.tuning.snow_depth_raised_cave_min_m, "far probe must read raised cave depth")
	print("U2 PROBE ", label, " actual_xz=", _xz(marked), " depth=", depth)

func _survey() -> void:
	for label in ["near", "far"]:
		var q: Vector2 = pair[label]
		await _probe_at(q, label)
		for supply in [["deadwood"], ["grass", "bough"]]:
			var it := _closest_resource(q, supply)
			if it == null:
				continue
			var range_m: float = it.reach_m if it.reach_m > 0.0 else d.tuning.interact_radius_m
			if not await _walk_input(_xz(it.global_position), range_m * 0.8, label + ":to " + it.kind):
				return
			if not await _walk_input(q, 0.35, label + ":return from " + it.kind):
				return
	_check(d._markers.size() == 2, "both readouts persist after both return trips")
	await _shot("probed")

## Limit the chapter bot's normal placement preview to the prescribed spot.
func _candidates(_preset: String) -> Array:
	return [_surface(pair[review_case])]

func _walk(to: Vector3) -> void:
	var before: float = d.weather.current_time_minutes
	super._walk(to)
	budget_walk_minutes += d.weather.current_time_minutes - before

func _overnight() -> void:
	var preset := "SnowTrench" if review_case == "near" else "RaisedCave"
	if not _check(preset in LevelState.available_presets(Records.learned_shelters()), "fresh builder must offer " + preset):
		return
	var recipe: ShelterPreset = ShelterPreset.create_all_presets()[preset]
	var costs := {"bedding":0, "wood":0}
	for stage_cost in recipe.stage_costs:
		for key in costs:
			costs[key] += int(stage_cost.get(key, 0))
	for key in ["wood", "bedding"]:
		await _gather(key, mini(costs[key], _cap(key)))
	if not _check(await _place(preset, false), "production preview must place " + preset + " at " + review_case):
		return
	_check(_xz(d.site.global_position).distance_to(pair[review_case]) < 0.3, "built at wrong site")
	await _stages(preset, costs.bedding, costs.wood)
	if not _check(d.site.is_complete(), "finish all construction stages"):
		return
	var done: String = d.weather.clock_string()
	await _fire_and_dry(false)
	await _gather("bedding", 3)
	_back_to_site()
	_walk(d.site.global_position)
	_check(not _late(), "route must have time left after preparation")
	var input: Dictionary = d.night_input()
	input["night_snowfall"] = d.weather.atmosphere.snowfall
	var night := NightCurve.run(input, d.tuning, "smart")
	var events: Array = []
	for entry in night.timeline:
		if entry.kind == "event":
			events.append([entry.minute, entry.id])
	print("U2 NIGHT ", JSON.stringify({"route":review_case, "preset":preset, "trial_seed":LevelState.game_seed,
		"done":done, "bedtime":d.weather.clock_string(), "budget_walk_m":walked,
		"budget_walk_game_min":budget_walk_minutes, "site_returns":trips, "spare_wood":_have("wood"),
		"spare_bedding":_have("bedding"), "bedding_quality":input.get("bedding_quality"),
		"min_warmth":night.min_warmth, "wakes":night.wakes, "events":events, "outcome":night.outcome}))
	_check(LevelState.unlocks_next(night.outcome), "prepared " + review_case + " route must survive the night")

func _list_maps() -> void:
	var seen := {}
	var def := LevelState.load_level(1)
	var valleys: int = def.valley_seeds.size() if not def.valley_seeds.is_empty() else TerrainHeight.VALLEY_SEEDS.size()
	var expected := valleys * def.wind_rotation_choices_deg.size()
	for index in range(2000):
		var roll := LevelState.begin(1, -1, 2, index)
		var key := Vector2i(int(roll.valley_seed), roundi(roll.wind_rotation_deg))
		if seen.has(key):
			continue
		seen[key] = index
		print("U2 MATRIX ", index, " valley=", key.x, " rotation=", key.y)
		if seen.size() == expected:
			break
	quit(0 if seen.size() == expected else 1)

func _run() -> void:
	review_case = _arg("case", "survey")
	if review_case == "maps":
		_list_maps()
		return
	LevelState.begin(1, int(_arg("seed", "-1")), 2, int(_arg("map", "0")))
	var scene := (load("res://scenes/main.tscn") as PackedScene).instantiate() as MainLevel
	root.add_child(scene)
	current_scene = scene
	d = scene.get_node("GameDirector")
	p = scene.player
	if not _arg("out", "").is_empty() and DisplayServer.get_name() != "headless":
		RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	d.start_game()
	for i in range(24):
		await physics_frame
	pair = MapLayout.get_layout().get("camp_pair", {})
	print("U2 MAP index=", LevelState.map_index, " seed=", LevelState.game_seed,
		" valley=", TerrainHeight.SEED, " wind_rotation=", TerrainHeight.ROTATION_DEG, " case=", review_case)
	if _check(pair.get("near") is Vector2 and pair.get("far") is Vector2, "stage two needs two world-space sites"):
		_inspect()
		match review_case:
			"frame":
				await _shot("opening")
			"survey":
				await _shot("opening")
				await _survey()
			"near", "far":
				await _overnight()
			_:
				_check(false, "unknown case " + review_case)
	print("U2 RESULT ", "PASS" if failures.is_empty() else "FAIL", " ", str(failures))
	quit(0 if failures.is_empty() else 1)
