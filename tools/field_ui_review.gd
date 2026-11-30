extends "res://tools/touch_smoke_test.gd"
## Exercise compact briefing, daytime HUD disclosure and build preview with real input.
## --resolution 1280x720; for 844x390 add --touch --touch-css=390 after --.
## Optional --out=<existing dir> records the rendered frames; --en selects English.

var device: String

func _initialize() -> void:
	SessionLog.disabled = true
	Records.path = "user://field_ui_review_%d.cfg" % OS.get_process_id()
	LevelState.auto_begin = false
	LevelState.begin(1, -1, 2, 0)
	Loc.lang = "zh"
	for arg in OS.get_cmdline_user_args():
		if arg == "--en": Loc.lang = "en"
		if arg.begins_with("--out="): shots = arg.trim_prefix("--out=")
	_run.call_deferred()

func _visible(id: String) -> bool:
	var node := current_scene.find_child(id, true, false) as Control
	return node != null and node.is_visible_in_tree()

func _key(code: Key) -> void:
	for pressed in [true, false]:
		var key := InputEventKey.new()
		key.keycode = code
		key.physical_keycode = code
		key.pressed = pressed
		root.push_input(key, true)
		await process_frame
	for i in 3: await process_frame

func _check_center() -> void:
	var point := root.get_visible_rect().get_center()
	var covers: Array[String] = []
	for panel in current_scene.find_children("*", "PanelContainer", true, false):
		var control := panel as PanelContainer
		var rect := control.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, control.size)
		if control.is_visible_in_tree() and rect.has_point(point):
			covers.append(str(control.get_path()))
	check(covers.is_empty(), "center of the world view is clear: " + str(covers))

func _capture(label: String) -> void:
	if shots.is_empty(): return
	if DisplayServer.get_name() == "headless":
		check(false, "captures need a rendered viewport")
		return
	const SAMPLES := 24
	# Let a freshly changed layout draw before measuring and reading the image.
	for i in 6: await RenderingServer.frame_post_draw
	var start := Time.get_ticks_usec()
	var gpu_ms := 0.0
	for i in SAMPLES:
		await RenderingServer.frame_post_draw
		gpu_ms += RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid())
	var fps := float(SAMPLES) * 1000000.0 / maxi(1, Time.get_ticks_usec() - start)
	var path := shots.path_join("field_%s_%s_%s.png" % [device, Loc.lang, label])
	var image := root.get_texture().get_image()
	check(image.get_size() == (Vector2i(844, 390) if TouchMode.enabled else Vector2i(1280, 720)), "requested capture size")
	check(image.save_png(path) == OK, "capture " + path)
	print("FIELD SHOT ", path, " fps=", snappedf(fps, 0.1), " gpu_ms=", snappedf(gpu_ms / SAMPLES, 0.01))

func _review_briefing() -> bool:
	check(_visible("LevelTitle") and _visible("LevelFirstAction") and _visible("LevelConditions"), "stage, first action and conditions visible")
	check(not _visible("BriefingOptions") and not _visible("BriefingLoadout") and not _visible("LevelLesson"), "full briefing starts folded")
	_check_center()
	await _capture("briefing")
	if not await press_ui_button("BriefingDetailsToggle"): return false
	check(_visible("BriefingOptions") and _visible("BriefingIntel"), "briefing options open")
	await _capture("options")
	if not await press_ui_button("BriefingIntel"): return false
	check(d.ui.intel_open(), "open full briefing information on demand")
	if TouchMode.enabled: await tap("close")
	else: await _key(KEY_ESCAPE)
	check(not d.ui.intel_open() and d.state == d.State.BRIEFING, "close information and stay on briefing")
	var map: int = LevelState.map_index
	if not await press_ui_button("BriefingMap"): return false
	check(LevelState.map_index == map + 1 and _visible("BriefingOptions"), "change map and keep editing options")
	if not await press_ui_button("BriefingDetailsToggle"): return false
	check(not _visible("BriefingOptions"), "return to compact briefing")
	var old_id := current_scene.get_instance_id()
	if not await press_ui_button("BriefingBegin"): return false
	for i in 180:
		await process_frame
		if current_scene == null or current_scene.get_instance_id() == old_id: continue
		m = current_scene
		d = m.get_node("GameDirector")
		if d.state == d.State.PLAYING: return true
	check(false, "start selected map from briefing")
	return false

func _review_hud() -> void:
	for i in 8: await process_frame
	check(_visible("HUDWarmth") and _visible("ValueLabel"), "warmth remains visible")
	check(_visible("ActionDisclosure") and not _visible("FirstSteps") and not _visible("PackSlots"), "exploration shows one action and folds checklist and pack")
	_check_center()
	await _capture("exploration")
	if TouchMode.enabled:
		await _review_field_actions()
	if not await press_ui_button("ActionDisclosure"): return
	check(_visible("FirstSteps") and _visible("PackSlots") and _visible("ObjectiveDetail"), "expand real objectives and pack contents")
	await _capture("details")
	if not await press_ui_button("ActionDisclosure"): return
	check(not _visible("FirstSteps") and not _visible("PackSlots"), "fold HUD and keep exploring")
	# Put the player in a known cold/wet state to test warnings with the drawer closed.
	var old_warmth: float = d.warmth.body_warmth
	var old_damp: float = d.dampness
	d.warmth.set_body_warmth(d.tuning.night_wake_critical_w)
	d.dampness = 1.0
	d._update_cloth_label()
	await process_frame
	var warmth := current_scene.find_child("ValueLabel", true, false) as Label
	check(warmth.is_visible_in_tree() and warmth.text.begins_with(str(roundi(d.warmth.body_warmth))), "low warmth remains readable")
	check(_visible("ClothingLabel") and d._cloth_label.text == Loc.t("▣ CLOTHING · WET — no longer warm"), "wet-clothing warning stays visible with details folded")
	d.dampness = old_damp
	d._update_cloth_label()
	d.warmth.set_body_warmth(old_warmth)
	if TouchMode.enabled: await tap("build")
	else: await _key(KEY_B)
	check(d.build.active and _visible("BuildPreviewBudget"), "build preview shows the current construction budget")
	await _capture("preview")
	if TouchMode.enabled: await tap("cancel")
	else: await _key(KEY_B)
	check(not d.build.active and d.state == d.State.PLAYING and _visible("ActionDisclosure"), "cancel preview back to exploration")

func _review_field_actions() -> void:
	var size: Vector2 = d._touch._canvas.size
	var origin := Vector2(size.x * 0.15, size.y * 0.74)
	check(has_btn("fire") and not d._touch._context().can_fire, "fire visible when stopped without wood")
	await down(0, origin)
	await drag(0, origin + Vector2(0, -80))
	for i in 5: await process_frame
	check(d._touch._buttons.is_empty() and d.ui.touch_rects.is_empty(), "walking clears field actions and their hit areas")
	await _capture("walking")
	await drag(0, origin)
	for i in 5: await process_frame
	check(has_btn("fire") and has_btn("probe"), "centering the stick restores controls before finger lift")
	await up(0, origin)
	await down(1, rect_of("fire").get_center())
	check(not HoldAssist.touch_fire and d._fire_hold < 0.0 and d.ui._toast_panel.visible and d.ui._toast.text.contains("0/%d" % d.tuning.fire_wood_cost), "missing wood shows fuel counts without starting ignition")
	await up(1, rect_of("fire").get_center())
	await _capture("fire_materials")
	var original_wood: int = d.inventory.wood
	var original_bark: int = d.inventory.bark
	d.inventory.wood = d.tuning.fire_wood_cost
	d.inventory.bark = 0
	for i in 3: await process_frame
	await down(1, rect_of("fire").get_center())
	check(not HoldAssist.touch_fire and d._fire_hold < 0.0, "wood alone cannot start ignition")
	await up(1, rect_of("fire").get_center())
	d.inventory.bark = d.tuning.fire_tinder_cost
	for i in 3: await process_frame
	await down(1, rect_of("fire").get_center())
	for i in 3: await process_frame
	check(HoldAssist.touch_fire and d._fire_hold >= 0.0, "ready fire button starts ignition")
	await down(0, origin)
	await drag(0, origin + Vector2(0, -80))
	for i in 5: await process_frame
	check(not HoldAssist.touch_fire and d._fire_hold < 0.0, "walking cancels a held ignition")
	await up(0, origin)
	await up(1, rect_of("fire").get_center())
	d.inventory.wood = original_wood
	d.inventory.bark = original_bark

func _run() -> void:
	m = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(m)
	current_scene = m
	d = m.get_node("GameDirector")
	device = "phone" if TouchMode.enabled else "desktop"
	if not shots.is_empty() and DisplayServer.get_name() != "headless":
		RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	for i in 12: await process_frame
	if await _review_briefing(): await _review_hud()
	print("FIELD RESULT ", device, " ", Loc.lang, " ", "PASS" if fails.is_empty() else str(fails))
	quit(0 if fails.is_empty() else 1)
