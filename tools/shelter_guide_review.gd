extends "res://tools/touch_smoke_test.gd"
## Exercise the in-game Intel → Shelters page. tools/shelter_cards.gd generates source art.
## godot --path . --resolution 1280x720 -s res://tools/shelter_guide_review.gd -- --out=/existing/directory
## Phone: --resolution 844x390 and add --touch --touch-css=390 after --.

var art_seen := {}
var device: String

func _initialize() -> void:
	SessionLog.disabled = true
	Records.path = "user://guide_review_%d.cfg" % OS.get_process_id()
	LevelState.auto_begin = false
	LevelState.begin(1, -1, 2, 0)
	Loc.lang = "zh"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			shots = arg.trim_prefix("--out=")
		if arg == "--en":
			Loc.lang = "en"
	_run.call_deferred()

func _settle() -> void:
	for i in 4:
		await process_frame

func _key(code: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = pressed
		root.push_input(event, true)
		await process_frame
	await _settle()

func _control(id: String) -> Control:
	return d.ui._intel.find_child(id, true, false) as Control

func _click(id: String) -> bool:
	var button := _control(id) as Button
	if button == null or not button.is_visible_in_tree():
		check(false, id + " is unavailable")
		return false
	var point := button.get_global_transform_with_canvas() * (button.size * 0.5)
	check(root.get_visible_rect().has_point(point), id + " is on screen")
	if TouchMode.enabled:
		await down(2, point)
		await up(2, point)
	else:
		for pressed in [true, false]:
			var event := InputEventMouseButton.new()
			event.button_index = MOUSE_BUTTON_LEFT
			event.pressed = pressed
			event.position = point
			root.push_input(event, true)
			await process_frame
	await _settle()
	return true

func _open_shelters() -> bool:
	if TouchMode.enabled:
		await tap("intel")
	else:
		await _key(KEY_I)
	if not await _click("IntelTab_shelters"): return false
	var opened: bool = d.ui.intel_open() and d.ui.intel_tab_key() == "shelters"
	check(opened, "open the shelter collection from the live Intel menu")
	return opened

func _record_art() -> String:
	var image := _control("GuideImage") as TextureRect
	if image == null or not image.is_visible_in_tree() or image.texture == null:
		check(false, "guide image has no visible texture")
		return ""
	var source := image.texture.get_size()
	var uniform := minf(image.size.x / source.x, image.size.y / source.y)
	var fitted := source * uniform
	var drawing := image.get_global_transform_with_canvas() * Rect2((image.size - fitted) * 0.5, fitted)
	var bounds := root.get_visible_rect()
	var pixels := drawing.size * Vector2(root.size) / bounds.size
	var path := image.texture.resource_path
	check(image.stretch_mode == TextureRect.STRETCH_KEEP_ASPECT_CENTERED, "preserve the complete centered picture")
	check(bounds.grow(1).encloses(drawing), "entire illustration fits the viewport")
	var ancestor := image.get_parent()
	while ancestor is CanvasItem:
		if ancestor is Control and ancestor.clip_contents:
			var clip: Rect2 = ancestor.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, ancestor.size)
			check(clip.grow(1).encloses(drawing), "illustration fits " + str(ancestor.name))
		ancestor = ancestor.get_parent()
	check(source.x > 0.0 and pixels.x > 0.0 and pixels.y > 0.0, "visible illustration has area")
	art_seen[path] = true
	print("GUIDE ART ", device, " ", path, " source=", source, " visible_px=", pixels.round(), " viewport=", root.size)
	return path

func _read_font(id: String) -> void:
	var label := _control(id) as Label
	if label == null:
		check(false, id + " label is missing")
		return
	var font_px := label.get_theme_font_size("font_size") * label.get_global_transform_with_canvas().get_scale().y * root.size.y / root.get_visible_rect().size.y
	print("GUIDE TEXT ", device, " ", id, " px=", snappedf(font_px, 0.1), " text=", label.text)
	check(label.is_visible_in_tree() and not label.text.is_empty(), id + " is readable")

func _capture(label: String) -> void:
	if shots.is_empty():
		return
	if DisplayServer.get_name() == "headless":
		check(false, "--out needs a rendered window")
		return
	var start := Time.get_ticks_usec()
	var gpu_ms := 0.0
	for i in 16:
		await RenderingServer.frame_post_draw
		gpu_ms += RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid())
	var fps := 16000000.0 / maxi(1, Time.get_ticks_usec() - start)
	var screen := root.get_texture().get_image()
	var path := shots.path_join("guide_%s_%s.png" % [device, label])
	check(screen.get_size() == (Vector2i(844, 390) if TouchMode.enabled else Vector2i(1280, 720)), "rendered image dimensions")
	check(screen.save_png(path) == OK, "save " + path)
	print("GUIDE SHOT ", path, " fps=", snappedf(fps, 0.1), " gpu_ms=", snappedf(gpu_ms / 16.0, 0.01))
	await process_frame

func _browse() -> void:
	var cards: Array = d.shelter_cards()
	var titles := {}
	for index in cards.size():
		var path := _record_art()
		if path.is_empty():
			return
		var id := path.get_file().get_basename().rsplit("_", true, 1)[0]
		var active := _control("ShelterCard_" + id)
		check(active != null and active.is_visible_in_tree() and not titles.has(id), "read a different active shelter: " + id)
		titles[id] = true
		_read_font("GuideTitle")
		_read_font("GuideStatus")
		if index == 0:
			await _capture("opening")
			if not await _click("GuideDetailsToggle"): return
			var detail := _control("GuideDetails")
			check(detail != null and detail.is_visible_in_tree(), "expand construction details")
			_read_font("GuideAbout")
			await _capture("details")
			if not await _click("GuideDetailsToggle"): return
			detail = _control("GuideDetails")
			check(detail == null or not detail.is_visible_in_tree(), "collapse construction details")
		if id == "TreeWell":
			var switch := _control("GuideView")
			check(path.ends_with("_cut.webp") and (switch == null or not switch.is_visible_in_tree()), "tree well shows its single cutaway")
			await _capture("tree_well")
		else:
			if not await _click("GuideView"): return
			var other := _record_art()
			var alternate := "_out.webp" if path.ends_with("_cut.webp") else "_cut.webp"
			check(other.ends_with(id + alternate), "switch between this shelter's exterior and cutaway")
			if index == 0: await _capture("other_view")
		if not await _click("GuideNext"): return
	for card in cards:
		for view in ["cut", "out"]:
			if card.id == "TreeWell" and view == "out": continue
			check(art_seen.has("res://assets/ui/shelters/%s_%s.webp" % [card.id, view]), "reach %s %s" % [card.id, view])
	check(art_seen.size() == 15, "all fifteen original illustrations available")
	var current := _record_art().get_file().get_basename().rsplit("_", true, 1)[0]
	if not await _click("GuidePrev"): return
	var previous := _record_art().get_file().get_basename().rsplit("_", true, 1)[0]
	check(titles.has(previous) and previous != current, "previous button selects another shelter")

func _run() -> void:
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	current_scene = m
	d = m.get_node("GameDirector")
	device = "phone" if TouchMode.enabled else "desktop"
	if not shots.is_empty() and DisplayServer.get_name() != "headless":
		RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	await _settle()
	if await _open_shelters():
		await _browse()
		await _click("GuideClose")
		check(not d.ui.intel_open() and d.state == GameDirector.State.BRIEFING, "return to briefing")
		if TouchMode.enabled:
			await tap("begin")
		else:
			await _key(KEY_ENTER)
		check(d.state == GameDirector.State.PLAYING, "start exploration")
		if await _open_shelters():
			await _click("GuideClose")
			check(not d.ui.intel_open() and d.state == GameDirector.State.PLAYING and d.player.controls_enabled, "return to exploration")
	print("GUIDE RESULT ", device, " illustrations=", art_seen.size(), " errors=", fails)
	quit(0 if fails.is_empty() else 1)
