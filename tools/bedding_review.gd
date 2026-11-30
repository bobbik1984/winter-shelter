extends "res://tools/touch_smoke_test.gd"
## Ch1 stage 2, real generated bedding and normal touch prompts before choosing a campsite.
## Optional --out=<existing directory> saves full-screen evidence in a rendered window.
var out_dir := ""

func _initialize() -> void:
	SessionLog.disabled = true
	Records.path = "user://review_bedding_%d.cfg" % OS.get_process_id()
	LevelState.auto_begin = false
	LevelState.begin(1, -1, 2, 0)
	LevelState.start_on_load = true
	Loc.lang = "zh"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="): out_dir = arg.trim_prefix("--out=")
	_run.call_deferred()

func _run() -> void:
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	current_scene = m
	if not out_dir.is_empty() and DisplayServer.get_name() != "headless":
		RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	for i in 45: await process_frame
	d = m.get_node("GameDirector")
	check(d.state == d.State.PLAYING and d.site == null and not d.ui.details_open(), "resource survey before selecting a site")
	for kind in ["grass", "bough"]:
		await _review_item(kind)
	m.queue_free()
	for i in 3: await process_frame
	print("BEDDING RESULT ", "PASS" if fails.is_empty() else str(fails))
	quit(0 if fails.is_empty() else 1)

func _stand_at(p: Vector3) -> void:
	d.player.global_position = Vector3(p.x, TerrainHeight.height_at(p.x, p.z) + 0.15, p.z)
	for i in 8: await physics_frame

func _review_item(kind: String) -> void:
	d.ui.toast("", 0.0)
	var target: Interactable
	var best := INF
	for it: Interactable in get_nodes_in_group("interactables"):
		var dist := it.global_position.distance_squared_to(d.player.global_position)
		if it.kind == kind and dist < best:
			best = dist
			target = it
	check(target != null, "generated " + kind)
	if target == null: return
	var label := Loc.t("Dry grass" if kind == "grass" else "Spruce boughs")
	var axis: Vector3 = d.rig.camera_offset(1.0)
	axis.y = 0.0
	var stop_offset := Vector3.ZERO
	for angle in 8:
		stop_offset = axis.normalized().rotated(Vector3.UP, angle * TAU / 8.0)
		await _stand_at(target.global_position + stop_offset * (d.tuning.interact_radius_m + 1.0))
		var card: Dictionary = d.callouts._entries.get("near_item", {})
		if is_equal_approx(target.global_position.x, card.get("world", Vector3.INF).x) and card.get("title") == label:
			break
	var entry: Dictionary = d.callouts._entries.get("near_item", {})
	check(entry.get("title") == label and entry.get("sub") == Loc.t("Bedding · walk up, hold [E]"), "recognise bedding type and purpose: " + kind)
	if not out_dir.is_empty() and DisplayServer.get_name() != "headless":
		for i in 6: await RenderingServer.frame_post_draw
		check(d.callouts.shown_ids().has("near_item"), "visible type and use: " + kind)
		if not d.callouts.shown_ids().has("near_item"):
			print("LAYOUT ", root.get_visible_rect(), " target ", entry.screen, " card size ", entry.card.get_combined_minimum_size(), " blocked ", d._hud_rects(), " chosen ", d.callouts.shown_ids())
		var start := Time.get_ticks_usec()
		var gpu := 0.0
		for i in 24:
			await RenderingServer.frame_post_draw
			gpu += RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid())
		var fps := 24000000.0 / maxi(1, Time.get_ticks_usec() - start)
		var image := root.get_texture().get_image()
		check(image.save_png(out_dir.path_join("bedding_" + kind + ".png")) == OK, "rendered " + kind)
		print("BEDDING VIEW ", kind, " FPS=", snappedf(fps, 0.1), " gpu_ms=", snappedf(gpu / 24.0, 0.01))
	Input.action_press("move_right")
	for i in 3: await physics_frame
	check(not d.callouts.has_callout("near_item"), "walking clears the resource label: " + kind)
	Input.action_release("move_right")
	await _stand_at(target.global_position + stop_offset)
	check(d.interaction.current == target and not d.callouts.has_callout("near_item"), "local interaction takes over: " + kind)
	var before: int = d.inventory.bedding
	await hold("use", d.tuning.gather_seconds + 0.4)
	check(d.inventory.bedding == before + d.tuning.bedding_per_harvest, "collect by touch: " + kind)
