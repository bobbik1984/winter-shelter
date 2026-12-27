extends "res://tests/touch.gd"
## Deterministic, stocked dusk scene. Run with --fixed-fps 30 -- --film for a capture.
var film:=false
var frames:=0
var largest_jump:=0.0
var output:=ProjectSettings.globalize_path("res://../solar/")

func show(n:int):
	for i in n:
		var light:Vector3=game.valley.sun.global_basis.z
		await frame(1)
		largest_jump=maxf(largest_jump,rad_to_deg(light.angle_to(game.valley.sun.global_basis.z)))
		if film:
			var err:=root.get_texture().get_image().save_jpg(output+"%04d.jpg"%frames,0.94)
			if err!=OK: errors+=1
		frames+=1

func snapshot(tag:String):
	check_layout()
	var path:=ProjectSettings.globalize_path("res://../solar_"+tag+".png")
	expect(root.get_texture().get_image().save_png(path)==OK,"save "+tag)

func press(id:String):
	expect(game.hud.buttons.has(id),"touch "+id)
	if game.hud.buttons.has(id): tap(game.hud.buttons[id].get_center())

func run():
	route="solar"
	film=OS.get_cmdline_user_args().has("--film")
	if film: DirAccess.make_dir_recursive_absolute(output)
	dt=1.0/30
	game=load("res://camp.tscn").instantiate()
	game.record_file="user://ridge-sun-test.cfg"
	game.offer_lesson=false
	game.shuffle_forest=false
	root.add_child(game)
	game.set_process(false)
	var s=game.s
	s.move(Sim.cfg.camps[0])
	s.survey()
	s.preview()
	s.facing=1
	s.confirm()
	s.pile=Vector3i(4,3,1)
	s.minute=Sim.cfg.sunset-43
	game.valley.zoom=16
	await frame(30)
	var start:int=s.minute
	var stock:Vector3i=s.pile
	var price:Vector3i=s.remaining()
	var trial=s.copy_state()
	for i in 5: trial.build()
	expect(s.work_plan().minutes==43,"sunset on plan")
	await show(25)
	press("build")
	await show(2)
	expect(s.minute==start and s.work_part>0 and largest_jump>0,"sun changes before the first whole minute")
	await show(23)
	snapshot("dig")
	press("stop")
	var pos:float=s.step_progress()
	var time:int=s.minute
	var solar:Vector3=game.valley.sun.global_basis.z
	await show(27)
	expect(pos>0 and pos<1 and s.step_progress()==pos and time==s.minute and game.task=="","halt holds excavation")
	expect(game.valley.sun.global_basis.z.is_equal_approx(solar),"halt holds light")
	press("build")
	await show(47)
	snapshot("progress")
	press("speed")
	await show(2)
	expect(game.fast_work,"second speed")
	for i in 120:
		if not game.task: break
		await show(1)
	expect(s.minute==Sim.cfg.sunset and s.stage<5 and not game.task,"sunset stopped on the minute")
	await show(35)
	snapshot("sunset")
	press("build")
	for i in 240:
		if not game.task: break
		await show(1)
	await show(31)
	snapshot("built")
	expect(s.stage==5 and s.finished==trial.finished and s.pile==stock-price,"no time or material loss across stop and sunset")
	expect(s.wet==trial.wet and s.stamina==trial.stamina and s.warmth==trial.warmth,"same exposure and exertion on fast forward")
	expect(largest_jump<0.15,"no step-sized shadow snap")
	print("SOLAR ",Sim.clock(start)," -> ",Sim.clock(s.finished)," max_deg=",largest_jump," frames=",frames," taps=",count)
	film=false
	game.retry()
	s=game.s
	s.move(Sim.cfg.camps[0])
	s.survey()
	s.preview()
	s.confirm()
	s.pile=stock
	s.warmth=Sim.cfg.critical+0.001
	s.wet=1.0
	await frame(3)
	press("build")
	await frame(8)
	expect(game.task=="" and s.warmth<=Sim.cfg.critical and s.work_done==1,"stop immediately upon critical cold")
	print("WORK checks=",checks," failures=",errors)
	game.sounds.silence(true)
	game.queue_free()
	await process_frame
	await create_timer(0.45).timeout
	quit(1 if errors else 0)
