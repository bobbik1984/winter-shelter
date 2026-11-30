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
func _candidates(preset: String) -> Array:
	if review_case == "treewell":
		return super._candidates(preset)
	return [_surface(pair[review_case])]

func _walk(to: Vector3) -> void:
	var before: float = d.weather.current_time_minutes
	super._walk(to)
	budget_walk_minutes += d.weather.current_time_minutes - before

func _overnight() -> void:
	var preset: String = {"near":"SnowTrench", "far":"RaisedCave", "treewell":"TreeWell"}[review_case]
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
	if review_case != "treewell":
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
	var wood := _have("wood")
	var bedding := _have("bedding")
	# Return to the normal exploration HUD so the same pre-sleep text is on screen.
	if d.session.focused():
		d._step_back()
	for i in 6: await physics_frame
	var bedside := d.ui.find_child("ShelterLine", true, false) as Label
	var reach := Loc.t("Fire warms only the open side.") if preset != "RaisedCave" else Loc.t("Even a lit doorway fire cannot warm this enclosed bed.")
	var closed_fire := Loc.t("The fire is burning outside. Its heat cannot reach this bed.")
	if _check(bedside != null and bedside.is_visible_in_tree(), "bedside facts visible before sleep"):
		_check(bedside.text.contains(reach) or (preset == "RaisedCave" and bedside.text.contains(closed_fire)), "bedside explains fire reach")
		print("BEDSIDE ", review_case, " ", bedside.text)
		if not _arg("out", "").is_empty():
			await RenderingServer.frame_post_draw
			var bedside_path := _arg("out", "").path_join("bedside_" + review_case + ".png")
			_check(root.get_texture().get_image().save_png(bedside_path) == OK, "capture visible pre-sleep HUD")
	var bedtime: String = d.weather.clock_string()
	d._request_sleep()
	if d.state == GameDirector.State.PLAYING and d._sleep_confirm_t > 0.0:
		d._request_sleep()
	if not _check(d.state == GameDirector.State.NIGHT_FADE, "go to bed through the director"):
		return
	d._begin_night()
	# Advance the same clock and take the same event actions as a live game.
	# Each tick may stop at a wake; the director itself must enter the report.
	for i in range(100):
		d._tick_night(d.tuning.night_real_seconds + 1.0)
		if d.state == GameDirector.State.REPORT:
			break
		if d.night.waiting():
			for action in [NightCurve.ACT_CLEAR_VENT, NightCurve.ACT_KNOCK_SNOW, NightCurve.ACT_ADD_WOOD, NightCurve.ACT_DRY_SOCKS]:
				if action in d.night.available_actions():
					d._night_act(action)
			while d.night.warmth <= d.tuning.night_wake_cold_w and d.night.exercise_gain() >= 3.0:
				d._night_act(NightCurve.ACT_EXERCISE)
			d._night_act(NightCurve.ACT_SLEEP)
	if not _check(d.state == GameDirector.State.REPORT, "reach morning through the night clock"):
		return
	var night: Dictionary = d.night.result()
	var events: Array = []
	for entry in night.timeline:
		if entry.kind == "event":
			events.append([entry.minute, entry.id])
	print("U2 NIGHT ", JSON.stringify({"route":review_case, "preset":preset, "trial_seed":LevelState.game_seed,
		"done":done, "bedtime":bedtime, "construction_min":construction_minutes,
		"dig_tool":GameRules.dig_tool(d.gear), "budget_walk_m":walked,
		"budget_walk_game_min":budget_walk_minutes, "site_returns":trips, "spare_wood":wood,
		"spare_bedding":bedding, "bedding_quality":d._night_input.get("bedding_quality"),
		"min_warmth":night.min_warmth, "wakes":night.wakes, "events":events, "outcome":night.outcome}))
	_check(LevelState.unlocks_next(night.outcome), "prepared " + review_case + " route must survive the night")
	if review_case == "treewell":
		for i in 3: await process_frame
		var heat := d.ui.find_child("ReportBedHeat", true, false) as Label
		if _check(heat != null and heat.is_visible_in_tree() and not heat.text.is_empty(), "chapter two report explains heat at the bed"):
			print("TREEWELL MORNING ", heat.text)
		await _shot("morning_treewell")
	else:
		await _review_morning(night, preset, bedtime)

func _click(button: Button) -> void:
	var point := button.get_global_rect().get_center()
	for pressed in [true, false]:
		if TouchMode.enabled:
			var tap := InputEventScreenTouch.new()
			tap.index = 0
			tap.pressed = pressed
			tap.position = point
			root.push_input(tap, true)
		else:
			var click := InputEventMouseButton.new()
			click.button_index = MOUSE_BUTTON_LEFT
			click.pressed = pressed
			click.position = point
			root.push_input(click, true)
		await process_frame

func _review_morning(night: Dictionary, preset: String, bedtime: String) -> void:
	for i in range(3):
		await process_frame
	var moments := d.ui.find_child("CampMoments", true, false) as VBoxContainer
	var reason := d.ui.find_child("CampReason", true, false) as Label
	var advice := d.ui.find_child("CampNextTry", true, false) as Label
	var retry := d.ui.find_child("CampRetry", true, false) as Button
	var toggle := d.ui.find_child("CampDetailsToggle", true, false) as Button
	var details := d.ui.find_child("CampDetails", true, false) as Control
	if not _check(moments != null and reason != null and advice != null and retry != null and toggle != null and details != null, "morning report controls exist"):
		return
	var lines: Array[String] = []
	for label in moments.find_children("*", "Label", true, false):
		if label.is_visible_in_tree():
			lines.append(label.text)
	_check(lines.size() == 3, "three visible moments")
	_check(not reason.text.is_empty() and reason.is_visible_in_tree(), "visible cause")
	_check(not advice.text.is_empty() and advice.is_visible_in_tree(), "visible next change")
	var heat := d.ui.find_child("CampBedHeat", true, false) as Label
	if _check(heat != null and heat.is_visible_in_tree() and not heat.text.is_empty(), "bed heat in compact morning report"):
		print("CAMP HEAT ", review_case, " ", heat.text)
	_check(retry.is_visible_in_tree() and not retry.disabled, "same map button available")
	_check(not details.is_visible_in_tree(), "six scores start folded")
	_check(bedtime in "\n".join(lines), "actual bedtime appears in the morning")
	var wake_clock := ""
	var cold_wake: Dictionary = {}
	for event in night.timeline:
		if event.kind == "event" and event.id in [NightCurve.EV_COLD, NightCurve.EV_CRITICAL]:
			cold_wake = event
			wake_clock = NightText.clock(d._bed_minutes, float(event.minute))
			break
	if not wake_clock.is_empty():
		_check(wake_clock in "\n".join(lines), "show the actual time of the cold wake")
	else:
		_check(Loc.t("No cold wake · lowest warmth %d") % int(night.min_warmth) in lines, "quiet night shows the actual low without inventing a cold wake")
	if lines.size() == 3:
		_check(d.weather.clock_string() in lines[2], "show the ending time on the game clock")
	if preset == "RaisedCave" and wake_clock.is_empty():
		_check(reason.text == Loc.t("The raised bed kept you above the cold air collecting in the lower passage."), "completed raised cave explains its warm bed")
	if preset == "SnowTrench" and not cold_wake.is_empty():
		if cold_wake.get("wet", false):
			_check(advice.text == Loc.t("Dry your layers by the fire before getting into bed."), "wet trench sleeper is advised to dry off")
		elif cold_wake.has("fire_out_at"):
			var fire_out := NightText.clock(d._bed_minutes, cold_wake.fire_out_at)
			_check(fire_out in reason.text, "reason identifies when the heating fire went out")
			var fuel_advice := Loc.t("When the fire burns low, use the wood already at your shelter to feed it.") if int(cold_wake.wood_left) > 0 else Loc.t("Stock more dry wood beside the shelter before bed, ready to add at the next fire watch.")
			_check(advice.text == fuel_advice, "trench advice reflects fuel on hand at the wake")
		else:
			_check(advice.text == Loc.t("Try the deep drift beyond the ridge. Dig a raised cave and compare the lowest warmth."), "cold trench recommends trying the raised cave")
	print("U2 MORNING ", JSON.stringify({"route":review_case, "moments":lines, "reason":reason.text, "next_try":advice.text}))
	await _shot("morning_" + review_case)
	await _click(toggle)
	_check(details.is_visible_in_tree(), "open the six scores by clicking")
	_check(details.find_children("*", "ProgressBar", true, false).size() == 6, "expanded report contains all six scores")
	await _click(toggle)
	_check(not details.is_visible_in_tree(), "fold the scores again")
	var seed_before := LevelState.game_seed
	var index_before := LevelState.map_index
	var roll_before := LevelState.roll.duplicate()
	var progress := Records.chapter_progress()
	var earned := Records.stage_best(1, 2)
	_check(Records.stage_unlocked(1, 3) and not earned.is_empty(), "survival recorded before retry")
	var key := Records.key_for(preset, 1, d.full_day, 2)
	var nights_before := int(Records._cfg().get_value(key, "nights", 0))
	_check(nights_before >= 1, "record includes this night")
	var old_scene := current_scene.get_instance_id()
	await _click(retry)
	for i in range(120):
		await process_frame
		if current_scene != null and current_scene.get_instance_id() != old_scene:
			break
	if not _check(current_scene != null and current_scene.get_instance_id() != old_scene, "retry loads a fresh world"):
		return
	d = current_scene.get_node("GameDirector")
	for i in range(3):
		await physics_frame
	var new_pair: Dictionary = MapLayout.get_layout().get("camp_pair", {})
	_check(LevelState.level.index == 1 and LevelState.stage == 2, "retry stays in chapter one, stage two")
	_check(LevelState.game_seed == seed_before and LevelState.map_index == index_before, "retry keeps seed and map index")
	_check(pair == new_pair and roll_before.valley_seed == LevelState.roll.valley_seed and roll_before.wind_rotation_deg == LevelState.roll.wind_rotation_deg, "same sites, terrain and wind")
	_check(d.state == GameDirector.State.PLAYING and d.player.controls_enabled, "retry starts exploration")
	_check(d.site == null and d.night == null and d._probe_count == 0, "previous camp and night cleared")
	_check(Records.chapter_progress() == progress and Records.stage_best(1, 2) == earned, "record and unlock retained")
	_check(int(Records._cfg().get_value(key, "nights", 0)) == nights_before, "retry records this night only once")
	print("U2 RETRY ", JSON.stringify({"route":review_case, "seed":LevelState.game_seed, "map":LevelState.map_index, "chapter":LevelState.level.index, "stage":LevelState.stage, "camp_cleared":d.site == null, "third_stage_unlocked":Records.stage_unlocked(1, 3)}))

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
	var forest := review_case == "treewell"
	LevelState.begin(2 if forest else 1, int(_arg("seed", "-1")), 1 if forest else 2, int(_arg("map", "0")))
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
	if forest:
		if _check(GameRules.dig_tool(d.gear) == "pot", "forest run starts with pot and no shovel"):
			await _overnight()
	elif _check(pair.get("near") is Vector2 and pair.get("far") is Vector2, "stage two needs two world-space sites"):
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
