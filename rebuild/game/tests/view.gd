extends SceneTree
var game
func _initialize():
	start.call_deferred()
func start():
	game = load("res://camp.tscn").instantiate()
	game.offer_lesson=false
	game.shuffle_forest=false
	root.add_child(game)
	for i in 60: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://../first.png"))
	print("Ridge FPS ",Engine.get_frames_per_second())
	game.sounds.silence(true)
	game.queue_free()
	await process_frame
	await create_timer(0.45).timeout
	quit()
