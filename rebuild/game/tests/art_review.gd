extends SceneTree
## [TUNE] Fixed visual fixtures, independent of the player's save file.
const Sim = preload("res://episode.gd")
var game
var valley
var sim
func _initialize():
	review.call_deferred()

func shot(tag:String, minute:int, phase:int):
	sim.phase=phase
	valley.time=0.0
	sim.minute=minute
	valley.update(sim,0,Vector2.ZERO,"")
	game.hud.queue_redraw()
	# Lock the cross-section view across revisions even if the default framing changed.
	if valley.inside:
		var center:Vector3=valley.section.position+(Vector3(-0.25,0.95,0.04) if sim.site else Vector3(-0.15,0.52,-0.5))
		var distance:=7.45 if sim.site else 5.83
		valley.camera.position=center+Vector3(distance,distance*0.19,0)
		valley.camera.look_at(center,Vector3.UP)
	for i in 10: await process_frame
	var fixed:Transform3D=valley.camera.transform
	var start:=Time.get_ticks_usec()
	var gpu:float=0
	for i in 22:
		valley.update(sim,1.0/60.0,Vector2.ZERO,"")
		if valley.inside: valley.camera.transform=fixed
		await process_frame
		await RenderingServer.frame_post_draw
		gpu+=RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid())
	var elapsed:=Time.get_ticks_usec()-start
	var frame := root.get_texture().get_image()
	if frame.save_png(ProjectSettings.globalize_path("res://../"+tag+".png"))!=OK:
		quit(2)
	print(tag," fps=",snappedf(22000000.0/elapsed,0.1)," gpu_ms=",snappedf(gpu/22.0,0.01)," draws=",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)," triangles=",Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))

func review():
	game=load("res://camp.tscn").instantiate()
	game.offer_lesson=false
	root.add_child(game)
	game.set_process(false)
	valley=game.valley
	sim=game.s
	for i in 50: await process_frame
	await shot("valley",Sim.cfg.start,Sim.Phase.FIELD)
	valley.yaw=0.8
	valley.zoom=15.0
	sim.pos=Vector2(0.7,1.6)
	await shot("grove",920,Sim.Phase.FIELD)
	for i in 2:
		var tag:String = ["trench","cave"][i]
		sim=Sim.new()
		game.s=sim
		sim.site=i
		sim.stage=0
		sim.probes[i]=Sim.depth(Sim.cfg.camps[i])
		sim.pos=sim.approach()
		sim.padded=true
		sim.pile=Vector3i.ZERO
		valley.yaw=0.32
		valley.zoom=12.5
		await shot(tag+"-preview",810,Sim.Phase.PREVIEW)
		sim.stage=5
		sim.pile=Vector3i(3,1,0)
		await shot(tag+"-day",900,Sim.Phase.FIELD)
		sim.fire_end=1240
		await shot(tag+"-gold",970,Sim.Phase.FIELD)
		await shot(tag+"-blue",1065,Sim.Phase.FIELD)
		await shot(tag+"-inside",1080,Sim.Phase.BED)
		await shot(tag+"-sleep",1230,Sim.Phase.SLEEP)
		sim.warmth=Sim.cfg.wake_at
		sim.wake_reason="冷醒"
		await shot(tag+"-wake",1506,Sim.Phase.WAKE)
		await shot(tag+"-dawn",1858,Sim.Phase.SLEEP)
	valley.wind.stop()
	game.queue_free()
	await process_frame
	await process_frame
	quit()
