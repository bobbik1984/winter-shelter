extends "res://tools/touch_smoke_test.gd"
## Run once for each --lang=en|zh and --form=RaisedCave|Quinzhee.
## --resolution 844x390 --fixed-fps 60 -s res://tools/pace_ui_review.gd
## -- --touch --touch-css=390 --lang=zh --form=RaisedCave [--out=/existing/directory]

var form: String
var language: String
var latest_budget := -1

func _option(name_: String, fallback: String) -> String:
	var prefix := "--%s=" % name_
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with(prefix):
			return arg.trim_prefix(prefix)
	return fallback

func _initialize() -> void:
	form = _option("form", "RaisedCave")
	language = _option("lang", "zh")
	shots = _option("out", "")
	SessionLog.disabled = true
	LevelState.auto_begin = false
	Records.path = "user://pace_ui_%d_%d.cfg" % [OS.get_process_id(), Time.get_ticks_usec()]
	Loc.lang = language
	LevelState.begin(1, -1, 2, 0)
	_run.call_deferred()

func _frames(n: int = 5) -> void:
	for i in range(n):
		await process_frame

func _capture(label: String) -> void:
	if shots.is_empty():
		return
	if DisplayServer.get_name() == "headless":
		check(false, "--out needs a rendered window")
		return
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var path := shots.path_join("pace_%s_%s_%s.png" % [language, form, label])
	check(image.get_size() == Vector2i(844, 390), "rendered screenshot is 844x390")
	check(image.save_png(path) == OK, "write " + path)
	print("PACE_UI SHOT ", path, " fps=", Engine.get_frames_per_second(),
		" gpu_ms=", RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid()))
	# Readback resumes after gameplay has processed this frame. Dispatch the next
	# touch before the next gameplay tick so the just-pressed edge is observable.
	await process_frame

## The review compares controls from different CanvasLayers in touch-canvas coordinates.
func _rect_on_touch_canvas(control: Control) -> Rect2:
	var canvas: Control = d._touch._canvas
	var transform := canvas.get_global_transform_with_canvas().affine_inverse() * control.get_global_transform_with_canvas()
	return transform * Rect2(Vector2.ZERO, control.size)

func _read(stage_name: String, focused: bool, wait_min: int = 0) -> void:
	await _frames()
	var label: Label = d.ui._focus_time if focused else d.ui._build_budget
	var card: Control = d.ui._focus_panel if focused else d.ui._build_card
	var primary := "work" if focused else "place"
	var bounds := Rect2(Vector2.ZERO, d._touch._canvas.size)
	var box := _rect_on_touch_canvas(label)
	var panel := _rect_on_touch_canvas(card)
	check(label.is_visible_in_tree() and box.has_area(), stage_name + " live budget is visible")
	var physical_font := label.get_theme_font_size("font_size") * float(root.size.y) / bounds.size.y
	print("PACE_UI FONT ", stage_name, " rendered_px=", snappedf(physical_font, 0.1),
		" color=", label.get_theme_color("font_color").to_html(false))
	check(bounds.encloses(box) and bounds.encloses(panel), stage_name + " entire budget card is on screen")
	check(label.get_visible_line_count() >= label.get_line_count(), stage_name + " all wrapped text lines fit")
	var ancestor := label.get_parent()
	while ancestor != null:
		var control := ancestor as Control
		if control != null and control.clip_contents:
			check(_rect_on_touch_canvas(control).encloses(box), stage_name + " label fits clipping ancestor " + control.name)
		ancestor = ancestor.get_parent()
	check(has_btn(primary) and bounds.encloses(rect_of(primary)), stage_name + " primary touch button is on screen")
	check(not panel.intersects(rect_of(primary)), stage_name + " card clears primary touch button")
	for i in range(d._touch._buttons.size()):
		var id := String(d._touch._buttons[i].id)
		var button := rect_of(id)
		check(bounds.encloses(button) and not box.intersects(button), stage_name + " budget clears " + id)
	var prefix := Loc.t("To finish ~%d min").get_slice("%d", 0)
	var suffix := label.text.get_slice(prefix, 1).strip_edges()
	var decimal := RegEx.new()
	decimal.compile("^[0-9]+")
	var match_ := decimal.search(suffix)
	latest_budget = match_.get_string().to_int() if match_ != null else -1
	check(latest_budget > 0, stage_name + " has remaining construction minutes")
	var daylight: float = d.weather.minutes_to_sunset()
	if latest_budget > ceili(daylight):
		var finish := NightText.clock(d.weather.current_time_minutes, latest_budget)
		var forecast := Loc.t("%s finish · %d min after sunset") % [finish, ceili(latest_budget - daylight)]
		var rounded := Loc.t("%s finish · %d min after sunset") % [finish, ceili(latest_budget - daylight) - 1]
		check(label.text.contains(forecast) or label.text.contains(rounded), stage_name + " has expected finish after sunset")
	else:
		check(label.text.contains(Loc.t("%d min of daylight left") % floori(daylight)), stage_name + " has current daylight")
	if wait_min > 0:
		check(label.text.contains(Loc.t(" (incl. %d min settling)") % wait_min), stage_name + " includes exact outstanding settling time")
	if not focused:
		check(not d.ui._build_info.is_visible_in_tree(), stage_name + " folds estimate assumptions")
		if await press_ui_button("ActionDisclosure"):
			check(d.ui._build_info.is_visible_in_tree() and d.ui._build_info.text.contains(Loc.t("Assumes steady warmth and materials on site.")), stage_name + " explains estimate on demand")
			if GameRules.dig_tool(d.gear) == "pot":
				var tool_note := Loc.t("Digging with a pot: ×%d time on excavation only.") % int(d.tuning.no_shovel_dig_factor)
				check(d.ui._build_info.text.contains(tool_note), stage_name + " identifies which operations cost extra")
			await press_ui_button("ActionDisclosure")
	if language == "zh":
		check(prefix != "To finish ~", stage_name + " Chinese translation is actually in use")
	print("PACE_UI ", stage_name, " label=", label.text, " card=", panel, " primary=", rect_of(primary), " canvas=", bounds)
	await _capture(stage_name)

## Choose a real legal spot, then use the existing touch preview and placement buttons.
func _stand_for_preview() -> bool:
	var recipe: ShelterPreset = ShelterPreset.create_all_presets()[form]
	var best := Vector2.INF
	var nearest := INF
	var spawn := Vector2(m.player.global_position.x, m.player.global_position.z)
	for x in range(-40, 41, 2):
		for z in range(-40, 41, 2):
			var q := Vector2(x, z)
			var dist := q.distance_squared_to(spawn)
			if dist < nearest and recipe.validate_site(SnowField.snow_at(x, z), SnowField.slope_at(x, z)).ok:
				nearest = dist
				best = q
	if best == Vector2.INF:
		return false
	var stand := best - Vector2.RIGHT * float(d.tuning.ghost_distance_m)
	m.player.global_position = Vector3(stand.x, SnowField.height_at(stand.x, stand.y) + 0.2, stand.y)
	m.player.visual_node.rotation.y = PI / 2.0
	return true

func _work_one_stage() -> bool:
	var old: int = d.site.stage()
	if not has_btn("work"):
		check(false, "construction touch button available at stage %d" % old)
		return false
	var center := rect_of("work").get_center()
	await down(3, center)
	for i in range(360):
		if d.site.stage() != old:
			break
		await process_frame
	await up(3, center)
	await _frames()
	var advanced: bool = d.site.stage() == old + 1
	check(advanced, "holding Work advances exactly one stage from %d" % old)
	return advanced

func _exercise() -> void:
	# This fixture supplies two depth-gauge sticks so the setting phase is reachable.
	# Its recipe is learned through the normal record API in an isolated test save.
	if form == "Quinzhee":
		Records.learn_shelter(form, "SAFE")
	m = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(m)
	current_scene = m
	d = m.get_node("GameDirector")
	await _frames(20)
	check(TouchMode.enabled and d._touch != null, "touch controls active")
	if d._touch == null:
		return
	await tap("begin")
	d.weather.time_scale = 0.0    # Only charged construction/settling moves this comparison clock.
	if form == "Quinzhee":
		d.inventory.add("wood", 2)
	var legal := _stand_for_preview()
	check(legal, "real legal spot found for " + form)
	if not legal:
		return
	await _frames()
	await tap("build")
	for i in range(d.build.available.size()):
		if d.build.preset_id == form:
			break
		await tap("type")
	check(d.build.active and d.build.preset_id == form and d.build.valid, form + " selected through touch preview")
	if not d.build.valid or d.build.preset_id != form:
		return
	var full_wait: int = ceili(d.tuning.quinzhee_set_minutes) if form == "Quinzhee" else 0
	await _read("preview", false, full_wait)
	var initial := latest_budget
	if form == "RaisedCave":
		var morning: float = d.weather.current_time_minutes
		d.gear.shovel = false
		d.weather.current_time_minutes = d.weather.sunset_minutes
		d.weather.advance_minutes(0.0)
		await _read("pot_at_sunset", false)
		check(latest_budget == 343, "late shovel-free build agrees with the 343 minute work forecast")
		d.gear.shovel = true
		d.weather.current_time_minutes = morning
		d.weather.advance_minutes(0.0)
		await tap("roof")
		await _read("quick_roof", false)
		check(d.build.quick_roof and latest_budget < initial, "quick roof visibly reduces finish time")
	var confirmed := latest_budget
	await tap("place")
	if d.site == null:
		printerr("PACE_UI placement refused: active=", d.build.active, " valid=", d.build.valid,
			" reason=", d.build.reason, " site_pos=", d.build.site_pos, " state=", d.state)
	check(d.site != null and d.session.focused(), "touch confirmation enters build focus")
	if d.site == null or not d.session.focused():
		return
	await _read("focus", true, full_wait)
	check(latest_budget == confirmed, "focus retains the chosen roof estimate")
	if not await _work_one_stage():
		return
	await _read("after_stage_one", true, full_wait)
	check(latest_budget < confirmed, "completed work is removed from the forecast")
	if form == "Quinzhee":
		if not await _work_one_stage():
			return
		var left: float = d.site.ready_at - d.weather.current_time_minutes
		check(left > 0.0, "two completed stages start snow settling")
		if left <= 0.0:
			return
		await _read("settling", true, ceili(left))
		var before := latest_budget
		d._skip(left * 0.5)
		left = d.site.ready_at - d.weather.current_time_minutes
		await _read("partly_settled", true, ceili(left))
		check(d.ui._focus_needs.text.contains(Loc.t("The snow is setting: %d min left.") % ceili(left)), "wait prompt agrees with remaining settling budget")
		check(latest_budget < before, "elapsed settling reduces remaining time")

func _run() -> void:
	check(form in ["RaisedCave", "Quinzhee"] and language in ["en", "zh"], "supported form and language")
	root.size = Vector2i(844, 390)
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	if fails.is_empty():
		await _exercise()
	check(root.size == Vector2i(844, 390), "mobile window size")
	if FileAccess.file_exists(Records.path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Records.path))
	if is_instance_valid(m):
		m.queue_free()
		await _frames(3)
	print("PACE_UI RESULT ", form, " ", language, " ", "PASS" if fails.is_empty() else str(fails))
	quit(0 if fails.is_empty() else 1)
