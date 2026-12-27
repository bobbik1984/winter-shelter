extends SceneTree
## Fixed comparison scenes, not scored player runs. Keep the real camp untouched.
const Sim=preload("res://episode.gd")
var game
var valley
var s
var failed:=false
func _initialize():
	review.call_deferred()

func update(motion:=Vector2.ZERO,frac:=0.0):
	valley.update(s,1.0/60,motion,"build" if frac>0 else "",frac)

func snap(tag:String,frac:=0.0):
	for i in 4:
		update(Vector2.ZERO,frac)
		await process_frame
		await RenderingServer.frame_post_draw
	var path:=ProjectSettings.globalize_path("res://../snow_"+tag+".png")
	if root.get_texture().get_image().save_png(path)!=OK: failed=true

func bench(moving:bool):
	var gpu:=0.0
	var start:=Time.get_ticks_usec()
	var prev:int=s.surface_history.uploads
	for i in 90:
		if moving:
			s.pos=Vector2(-3.0+i*0.065,1.95)
			update(Vector2.RIGHT)
		else: update()
		await process_frame
		await RenderingServer.frame_post_draw
		gpu+=RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid())
	var count:int=s.surface_history.uploads-prev
	print("SNOW moving=",moving," gpu_ms=",snappedf(gpu/90,0.01)," fps=",snappedf(90000000.0/(Time.get_ticks_usec()-start),0.1)," uploads=",count," tiles=",s.surface_history.tiles.size())
	if (not moving and count>0) or (moving and (count==0 or count>24)): failed=true

func review():
	game=load("res://camp.tscn").instantiate()
	game.record_file="user://ridge-snow-check.cfg"
	game.offer_lesson=false
	game.shuffle_forest=false
	root.add_child(game)
	game.set_process(false)
	game.hud.hide()
	valley=game.valley
	s=game.s
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	for i in 50:
		update()
		await process_frame
	await bench(false)
	await bench(true)
	valley.zoom=10.5
	s.pos=Vector2(2.35,1.95)
	await snap("once")
	for j in 5:
		for i in 56:
			s.pos=Vector2(2.8-i*0.10 if j%2==0 else -2.8+i*0.10,1.95+0.045*j)
			update(Vector2.LEFT if j%2==0 else Vector2.RIGHT)
	s.pos=Vector2(2.35,1.95)
	await snap("lane")
	var old:float=s.surface_history.sample(Vector2(0.1,2.05)).x
	s.pos=Vector2(-68,-40)
	await snap("far")
	s.pos=Vector2(2.35,1.95)
	await snap("return")
	if old<0.6 or old!=s.surface_history.sample(Vector2(0.1,2.05)).x: failed=true
	s.pack=Vector3i(3,0,1)
	s.trail_action(false)
	await snap("lit")
	s.pass_day(100,"bask")
	await snap("melt")
	s.minute=s.trail_fires.values()[0]+1
	await snap("ash")
	s.snowfall=0.21
	await snap("covered")
	for idx in 2:
		s=Sim.new()
		game.s=s
		s.move(Sim.cfg.camps[idx])
		s.survey()
		s.preview()
		s.facing=1
		s.confirm()
		s.pile=Vector3i(9,3,2)
		valley.zoom=12.5
		valley.yaw=1.1
		await snap(str(idx)+"-start")
		await snap(str(idx)+"-cut",0.55)
		s.build()
		await snap(str(idx)+"-first")
		s.build()
		await snap(str(idx)+"-dug")
		for i in 3: s.build()
		s.kindle()
		s.pass_day(95,"bask")
		await snap(str(idx)+"-finish")
	print("SNOW REVIEW failed=",failed)
	game.sounds.silence(true)
	game.queue_free()
	await process_frame
	await create_timer(0.45).timeout
	quit(1 if failed else 0)
