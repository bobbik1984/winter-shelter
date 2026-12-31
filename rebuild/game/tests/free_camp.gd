extends "res://tests/touch.gd"
## Full touch-only routes, including paid gathering, layout gestures and night care.
func run():
	game=load("res://camp.tscn").instantiate()
	game.record_file="user://ridge-siting-test.cfg"
	game.offer_lesson=false
	game.shuffle_forest=false
	root.add_child(game)
	game.set_process(false)
	for kind in [2,3,0]:
		await free_play(kind)
		if errors: break
		if kind==0:
			expect(game.hud.buttons.has("day2"),"day2 button offered after surviving night 1")
			await click("day2")
			expect(game.s.day_num==2 and game.s.stage==5 and game.s.weather_id==2,"entered day 2 storm reinforcement keeping built camp")
			await capture("day2_morning")
			game.retry()
			await frame(4)
		else:
			await click("retry")
	# Controlled weather check + M4 weather/seed & Field Notes check.
	if not errors:
		route="weather"
		await click("pause")
		await capture("pause_m4")
		await click("weather")
		expect(game.s.weather_id==1,"cycle to clear frigid night")
		await click("weather")
		expect(game.s.weather_id==2,"cycle to shifting wind night")
		await click("reseed")
		expect(game.s.seed_val!=Sim.cfg.map_seed,"roll custom seed")
		await click("reset_seed")
		expect(game.s.weather_id==0 and game.s.seed_val==Sim.cfg.map_seed,"reset to standard valley")
		await click("pause")
		await click("status")
		await capture("notes_m4")
		await click("close")
		game.message_time=0
		game.s.minute=Sim.cfg.snow_event
		game.s.warmth=Sim.cfg.critical+10
		await frame(18)
		expect(game.warning().contains("失温"),"red alert while stationary")
		await capture("exposed")
		var exposed:float=game.valley.wind.volume_db
		game.s.move(Vector2(2.4,-3.85))
		await frame(18)
		expect(game.valley.wind.volume_db<exposed-5,"audible lee attenuation")
		print("WIND exposure=",exposed," lee=",game.valley.wind.volume_db," rate=",game.s.outside_rate())
		await capture("lee")
	print("FREE checks=",checks," taps=",count," failures=",errors)
	game.sounds.silence(true)
	game.queue_free()
	await process_frame
	await process_frame
	await create_timer(0.45).timeout
	quit(1 if errors else 0)

func free_play(kind:int):
	route=["bank","cave","pine","trunk"][kind]
	var s=game.s
	await frame(8)
	await harvest(0,2)
	await harvest(1,1)
	await harvest(3,1)
	var target:Vector2=[Vector2(3.1,-3.85),Sim.cfg.camps[1],Vector2(-6.5,1.5),Sim.cfg.log_sites[1]][kind]
	await walk([Vector2(4,-2),Sim.cfg.camps[1],Sim.cfg.camps[0],Vector2(3,6)][kind])
	var standing:Vector2=s.pos
	await click("place" if game.hud.buttons.has("place") else "preview")
	if s.phase!=Phase.PREVIEW: return
	await click("kind"+str(kind))
	var cam=game.valley.camera
	var a:Vector2=cam.unproject_position(game.valley.world(standing))/game.hud.size
	var b:Vector2=cam.unproject_position(game.valley.world(target))/game.hud.size
	await swipe(a,b)
	if kind==0: await click("probe")
	print("LAYOUT ",route," feet ",standing," center ",s.anchor," support ",s.support," depth ",s.footing," error ",s.layout_error)
	await capture("plan")
	expect(s.anchor.distance_to(target)<0.1 and s.pos==standing,"free drag")
	if kind==2: expect(s.support.is_finite(),"borrow pine")
	if errors: return
	await click("confirm")
	expect(s.phase==Phase.FIELD,"confirmed custom layout")
	if s.phase!=Phase.FIELD: return
	expect(s.site==kind and s.pack==Vector3i.ZERO,"commit stock")
	await construct_to_stop()
	expect(s.stage==5,"all five real stages complete")
	if s.stage!=5: return
	await inspect_work("built")
	if kind>=2:
		await click("wall")
		expect(s.reflector,"paid wall")
	await click("pad")
	await click("fire")
	expect(s.flame()>0 and s.padded,"paid fire and mat")
	await inspect_work("fire")
	await click("bed")
	await capture("bed")
	await click("details")
	expect(game.details and game.valley.section.visible,"heat view uses this shelter")
	await capture("heat")
	await click("details")
	if kind==0:
		var until:int=s.lift_forecast
		var t:int=s.minute
		var height:float=game.valley.bed_top
		await click("lift")
		expect(s.raised and s.minute==t+Sim.cfg.bench_minutes and s.forecast==until,"raise once at quoted time and forecast")
		expect(is_equal_approx(game.valley.bed_top-height,Sim.cfg.bench_rise),"mat and sleeper lifted together")
		await capture("raised")
	await click("lens")
	await capture("camp")
	expect(game.valley.exterior and game.valley.shelter.visible,"see exterior from bed")
	await click("lens")
	await click("back")
	await click("bed")
	await click("sleep")
	await frame(22)
	expect(game.valley.exterior and game.valley.shelter.visible,"sleep keeps real shelter in view")
	await capture("sleep")
	for n in 16:
		for j in 24:
			if s.phase!=Phase.SLEEP: break
			await frame(16)
		if s.phase==Phase.REPORT: break
		if s.phase!=Phase.WAKE: break
		await click("warm" if s.stamina>=Sim.cfg.activity_cost else "rest")
	await capture("report")
	print("FREE RESULT ",route," ",s.events," low=",s.low," wall minutes=",s.wall_minutes_hot," finish=",Sim.clock(s.finished)," distance=",s.walked)
	expect(s.phase==Phase.REPORT and s.survived(),"survive to dawn")
