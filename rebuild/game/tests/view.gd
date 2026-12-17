extends SceneTree
var game
func _initialize():
	start.call_deferred()
func start():
	game = load("res://camp.tscn").instantiate()
	game.offer_lesson=false
	root.add_child(game)
	for i in 60: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://../first.png"))
	print("Ridge FPS ",Engine.get_frames_per_second())
	game.queue_free()
	await process_frame
	await process_frame
	quit()
