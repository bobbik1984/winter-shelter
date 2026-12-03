extends SceneTree

## Chapter five's real placement preview and confirmation, including tent-only gear.
## godot --headless -s res://tools/camp_choice_review.gd
## In a rendering window append -- --out=/existing/directory to capture each preview.
var d: GameDirector
var scene: Node3D
var output := ""
var failures := 0
var checks := 0

func _initialize() -> void:
	LevelState.auto_begin = false
	SessionLog.disabled = true
	Records.path = "user://camp_choice_%d_%d.cfg" % [OS.get_process_id(), Time.get_ticks_usec()]
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="): output = arg.trim_prefix("--out=")
		if arg.begins_with("--lang="): Loc.lang = Loc.normalize_locale(arg.trim_prefix("--lang="))
	_run.call_deferred()

func _check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("CAMP CHOICE FAIL ", what)

func _start(tent: bool, chapter: int = 5) -> void:
	LevelState.begin(chapter, -1, 1, 0)
	LevelState.tent_kit = false
	scene = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	current_scene = scene
	d = scene.get_node("GameDirector")
	for i in 12: await process_frame
	if tent:
		d._briefing_key(KEY_T)
		var first: Label = d.ui.find_child("LevelFirstAction", true, false)
		var detail: Label = d.ui.find_child("LevelLesson", true, false)
		_check(LevelState.tent_kit and first.text == d._first_action() and detail.text == d._lesson_text(), "switching kit refreshes the first action and lesson")
	d.start_game()
	d.weather.time_scale = 0.0
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)

func _aim(at: Vector2) -> void:
	var stand := at - Vector2.RIGHT * d.tuning.ghost_distance_m
	d.player.global_position = Vector3(stand.x, SnowField.height_at(stand.x, stand.y) + 0.2, stand.y)
	d.player.visual_node.rotation.y = PI / 2.0
	d.rig.global_position = d.player.global_position

func _site_point(kind: String) -> Vector2:
	var spawn := Vector2(d.player.global_position.x, d.player.global_position.z)
	var nearest := INF
	var best := Vector2.INF
	if kind == "rock":
		for at in LandFeatures.rocks:
			if LandFeatures.rock_bed(at, d.build.wind_from, d.build._tree_points(), d.tuning).is_empty(): continue
			if maxf(absf(at.x), absf(at.y)) < 40.0 and spawn.distance_squared_to(at) < nearest:
				best = at
				nearest = spawn.distance_squared_to(at)
		return best
	for x in range(-39, 40, 3):
		for z in range(-39, 40, 3):
			var at := Vector2(x,z)
			var dist := spawn.distance_squared_to(at)
			if dist >= nearest or TerrainHeight.is_lake_at(x,z): continue
			var slope := SnowField.slope_at(x,z)
			if kind == "steep":
				if slope <= d.tuning.tent_max_slope_deg: continue
			else:
				# Flat ground supports a tent and rules out horizontal cave excavation.
				if slope >= 8.0 or SnowField.snow_at(x,z) < 0.30: continue
				if float(LandFeatures.nearest(LandFeatures.rocks, at).distance) <= d.tuning.rock_max_dist_m: continue
				if LandFeatures.cliff_upwind(x,z,d.build.wind_from,d.tuning.rock_cliff_run_m,d.tuning.rock_cliff_rise_m): continue
			nearest = dist
			best = at
	return best

func _capture(label: String) -> void:
	if output.is_empty(): return
	if DisplayServer.get_name() == "headless":
		_check(false, "--out requires a rendering window")
		return
	# Let the new scene settle past its first shader/terrain frame before sampling FPS.
	await create_timer(1.5, true, false, true).timeout
	await RenderingServer.frame_post_draw
	var path := output.path_join("camp_choice_" + label + ".png")
	_check(root.get_texture().get_image().save_png(path) == OK, path)
	print("CAMP CHOICE SHOT ", path, " fps=", Engine.get_frames_per_second(),
		" gpu_ms=", RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid()))

func _check_case(kind: String, expected: String) -> void:
	var at := _site_point(kind)
	_check(at != Vector2.INF, "real " + kind + " landmark found")
	if at == Vector2.INF: return
	_aim(at)
	# This stale preview from a previous interaction must not affect the opening frame.
	d.build.preset_id = "RaisedCave"
	d._enter_build()
	var preview := d.build
	var options := preview.local_choices(GameRules.dig_tool(d.gear), d.weather.minutes_to_sunset(), d.warmth.get_action_efficiency(), d.inventory)
	_check(preview.active and options.recommended == expected, kind + " recommendation " + str(options.recommended))
	var tag := ("tent_" if LevelState.tent_kit else "") + kind
	if expected.is_empty():
		_check(preview.preset_id == "Tent" and not preview.valid and not preview.reason.is_empty() and options.options.is_empty(), "steep tent starts invalid with a reason")
		await _capture(tag)
		d._place_site()
		_check(d.site == null, "invalid tent cannot be placed")
	else:
		_check(preview.valid and preview.preset_id == expected, "valid opening selection before next frame")
		_check(options.options.has(expected), "actual option " + expected)
		if not options.options.has(expected):
			d._exit_build()
			return
		var facts: Dictionary = options.options[expected]
		_check(preview.site_pos.is_equal_approx(facts.position) and is_equal_approx(preview.slope, facts.slope) and is_equal_approx(preview.depth, facts.depth), "opening ghost position, slope and snow match evidence")
		if LevelState.tent_kit:
			_check(preview.available == PackedStringArray(["Tent"]) and options.options.size() == 1, "tent kit excludes every other plan")
		elif kind == "rock":
			_check(facts.anchor == "rock" and facts.near_windbreak and facts.bedding == 5 and facts.wood == 3, "registered lee rock and its actual bedding/wood costs")
			var delta: Vector3 = facts.position - Vector3(at.x, facts.position.y, at.y)
			_check(delta.dot(-preview.wind_from) > 0.0 and facts.rock_wind_cover > 0.0, "the matched rock actually breaks the wind at the bed")
			for tree in preview._tree_points():
				var bed := Vector2(preview.site_pos.x, preview.site_pos.z)
				if tree.distance_to(bed) < d.tuning.rock_bed_clearance_m:
					_check(false, "rock bed overlaps the nearby trees")
					break
		else:
			_check(not options.options.has("RockOverhang") and not options.options.has("RaisedCave") and not options.options.has("BasicCave"), "no phantom rocks or caves on the flat site")
		print("CAMP CHOICE ", tag, " seed=", LevelState.game_seed, " aim=", at, " picked=", expected,
			" anchor=", facts.anchor, " slope=", facts.slope, " snow=", facts.depth,
			" work=", facts.work, " wait=", facts.wait, " daylight=", options.daylight, " alternatives=", options.options.keys())
		await _capture(tag)
		if preview.available.size() > 1:
			preview.cycle_preset()
			_check(preview.preset_id != expected, "manual cycling keeps other unlocked types accessible")
			for i in preview.available.size():
				if preview.preset_id == expected: break
				preview.cycle_preset()
		# Physics can settle the standing player during the frames spent capturing.
		# Read the current visible ghost after cycling, immediately before confirming.
		var shown := preview.site_pos
		var final_choices := preview.local_choices(GameRules.dig_tool(d.gear), d.weather.minutes_to_sunset(), d.warmth.get_action_efficiency(), d.inventory)
		d._place_site()
		_check(d.site != null and d.site.preset_id == expected and d.site.global_position.is_equal_approx(shown),
			"placement matches the visible ghost: %s, shown %s, built %s" % [tag, shown, d.site.global_position if d.site else Vector3.INF])
		if d.site != null:
			_check(d._camp_evidence.local_choices.has(expected) and is_equal_approx(d._camp_evidence.placement_budget.earliest, final_choices.options[expected].earliest),
				"report keeps the placement budget for the selected shelter")
			_check(is_equal_approx(d._camp_evidence.site_depth, SnowField.snow_at(d.site.position.x, d.site.position.z)), "report uses the snow depth at the anchored bed")
			d._replace_site()
	d._exit_build()
	await process_frame

func _check_auto_and_manual() -> void:
	var open := _site_point("open")
	var rock := _site_point("rock")
	if open == Vector2.INF or rock == Vector2.INF: return
	_aim(open)
	d._enter_build()
	_check(d.build.preset_id == "SnowTrench", "open on trench")
	_aim(rock)
	d.build._process(0)
	d.build._process(0)
	_check(d.build.preset_id == "RockOverhang" and d.build.valid, "auto recommends local rock after stopping")
	_check(d.build.select_preset("BasicCave"), "explicitly select a learned cave")
	_aim(open)
	d.build._process(0)
	d.build._process(0)
	d.build.refresh_for_placement()
	_check(d.build.preset_id == "BasicCave" and not d.build.valid, "manual cave stays selected and explains invalid slope/depth")
	_check(not d.build.select_preset("Tent"), "cannot select gear left behind")
	d._exit_build()

func _check_root_choice() -> void:
	var roofs := get_nodes_in_group("windthrow_roofs")
	_check(not roofs.is_empty(), "chapter three has natural windthrow")
	if roofs.is_empty(): return
	d.inventory.add("wood", d.inventory.max_wood)
	var blow := -Vector2(d.build.wind_from.x, d.build.wind_from.z).normalized()
	var place := Vector2.INF
	var max_wood := -1
	for item: Node3D in roofs:
		var root_spot := Vector2(item.global_position.x, item.global_position.z)
		var lee := root_spot + blow
		var wood := d.build._nearby_dry_wood(Vector3(lee.x, SnowField.height_at(lee.x,lee.y), lee.y))
		if wood > max_wood and maxf(absf(lee.x), absf(lee.y)) < 40.0:
			place = root_spot
			max_wood = wood
	_check(place != Vector2.INF, "real root pocket within the valley")
	if place == Vector2.INF: return
	_aim(place + blow)
	d._enter_build()
	var open := d.build.local_choices(GameRules.dig_tool(d.gear), d.weather.minutes_to_sunset(), d.warmth.get_action_efficiency(), d.inventory)
	_check(open.options.has("LeanTo") and open.options.has("FallenLog"), "same visible tree allows two distinct structures")
	if not open.options.has("LeanTo") or not open.options.has("FallenLog"): return
	var lean: Dictionary = open.options.LeanTo
	var trunk: Dictionary = open.options.FallenLog
	_check(lean.root_lee > 0.0 and trunk.anchor == "root", "measured lee and real trunk anchor")
	_check(lean.wood > trunk.wood and lean.work > trunk.work, "reflector costs more wood and time than the trunk roof")
	var fuel_ok: bool = lean.local_wood >= lean.wood and lean.earliest <= open.daylight
	_check(open.recommended == ("LeanTo" if fuel_ok else "FallenLog"), "lee option accounts for the actual dry wood in reach")
	await _capture("root_lee")
	var rushed := d.build.local_choices(GameRules.dig_tool(d.gear), trunk.earliest, d.warmth.get_action_efficiency(), d.inventory)
	_check(rushed.recommended == "FallenLog", "short light favours trunk on the same tree")
	_aim(place - blow)
	d.build._process(0)
	d.build._process(0)
	var windward := d.build.local_choices(GameRules.dig_tool(d.gear), d.weather.minutes_to_sunset(), d.warmth.get_action_efficiency(), d.inventory)
	_check(float(windward.options.LeanTo.root_lee) < float(lean.root_lee) and windward.recommended == "FallenLog", "windward side cannot borrow the lee shelter")
	await _capture("root_windward")
	print("CAMP CHOICE root comparison at=", place, " lean_work=", lean.work, " trunk_work=", trunk.work,
		" wood nearby+pack=", lean.local_wood, " left=", open.daylight, " lee=", open.recommended, " short=", rushed.recommended)
	d._exit_build()

func _run() -> void:
	for id in ["BasicCave", "RaisedCave"]:
		Records.learn_shelter(id, "SAFE")
	await _start(false)
	_check_auto_and_manual()
	await _check_case("rock", "RockOverhang")
	await _check_case("open", "SnowTrench")
	scene.queue_free()
	await process_frame
	await process_frame
	await _start(true)
	await _check_case("steep", "")
	await _check_case("open", "Tent")
	scene.queue_free()
	await process_frame
	await process_frame
	await _start(false, 3)
	await _check_root_choice()
	scene.queue_free()
	await process_frame
	print("CAMP CHOICE RESULT checks=", checks, " failures=", failures)
	quit(1 if failures else 0)
