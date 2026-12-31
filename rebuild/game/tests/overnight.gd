extends "res://tests/touch.gd"
## Replay three full nights by touch. Assign the seed before a run, never the supplies,
## time, site, shelter, weather effects, fire, heat or sleep state.
func run():
	game=load("res://camp.tscn").instantiate()
	game.record_file="user://ridge-overnight.cfg"
	game.offer_lesson=false
	game.shuffle_forest=true
	root.add_child(game)
	game.set_process(false)
	await frame(4)
	expect(game.s.seed_val!=Sim.cfg.map_seed,"free entry rolls a fresh forest")
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	for i in 2:
		route=["hollow","crest"][i]
		game.seed_val=[180028,181365][i]
		game.retry()
		await frame(6)
		await capture("start")
		await journey(i)
		if errors: break
	if not errors:
		route="outpost"
		game.seed_val=180028
		game.retry()
		await frame(3)
		await outpost()
	if not errors:
		await click("pause")
		await click("reseed")
		await click("pause")
		await frame(3)
		await click("map")
		await click("zoommap")
		route="wander"
		var mark:Vector2=game.hud.chart_at(Vector2(-79,22))
		for candidate in [Vector2(-79,22),Vector2(64,-16),Vector2(7,-53),Vector2(47,27)]:
			var screen:Vector2=game.hud.chart_at(candidate)
			var free:=true
			for rect in game.hud.buttons.values():
				if rect.has_point(screen): free=false
			if free:
				mark=screen
				break
		tap(mark)
		await frame(2)
		expect(game.choice=="point" and game.plan.size()>0,"custom trail planned by a blank-map tap")
		if game.choice=="point":
			var spot:Vector2=game.waypoint
			await capture("route")
			await click("go")
			await arrive()
			expect(game.s.pos.distance_to(spot)<0.1,"arrive at unmarked patch")
			await capture("arrival")
	print("OVERNIGHT checks=",checks," taps=",count," failures=",errors)
	game.sounds.silence(true)
	game.queue_free()
	await process_frame
	await create_timer(0.45).timeout
	quit(1 if errors else 0)

func journey(kind:int):
	var s=game.s
	var v=game.valley
	print("START ",s.seed_val," camps ",s.region_data.camps," mirror ",s.basin.mirror)
	await click("map")
	await capture("core")
	await click("zoommap")
	await capture("wide")
	await click("close")
	await harvest(0,2)
	await harvest(1,1)
	await harvest(3,1)
	if errors: return
	await select_place("camp"+str(kind))
	await click("go")
	await arrive()
	await click("survey")
	await click("preview")
	if s.site!=kind: await click("kind"+str(kind))
	for i in 4:
		if not s.layout_error and s.fire_space and s.entrance_axis().dot(s.active_wind())<0: break
		await click("turn")
	if not s.fire_space or s.layout_error:
		for i in 4:
			if s.fire_space and not s.layout_error: break
			await click("turn")
	await click("confirm")
	if errors: return
	await construct_to_stop()
	if errors: return
	await click("fire")
	await click("dry")
	await click("pad")
	await capture("camp")
	await click("bed")
	await capture("bed")
	expect(v.section.position.is_equal_approx(v.shelter.position),"actual floor datum")
	expect(v.hiker.position.distance_to(v.world(s.center()))<3.0,"resting at the surveyed camp")
	await click("sleep")
	var looked:=false
	var coals:=false
	var woke:=false
	for i in 460:
		await frame(2)
		if s.phase==Phase.REPORT: break
		if s.phase==Phase.WAKE:
			if not woke: await capture("wake")
			woke=true
			if s.blocked: await click("clear")
			else: await click("warm" if s.stamina>=Sim.cfg.activity_cost else "rest")
			continue
		if not looked and s.minute>=Sim.cfg.sunset+45:
			looked=true
			expect(v.shelter.visible and v.flame.visible==(s.flame()>0),"real campfire")
			expect(Vector2(v.flame.position.x,v.flame.position.z).is_equal_approx(s.hearth()),"same fire position")
			await capture("night")
			await click("details")
			var stopped:int=s.minute
			await frame(12)
			expect(game.details and s.minute==stopped and v.section.visible,"thermal view stops accelerated time")
			await capture("heat")
			await click("details")
			expect(v.exterior,"thermal view restores player's lens")
			await measure_rest()
			var before:Vector3=v.camera.position
			await swipe(Vector2(0.55,0.44),Vector2(0.45,0.45))
			expect(before.distance_to(v.camera.position)>1 and game.s.phase==Phase.SLEEP,"look around without standing")
			await capture("turn")
			await click("lens")
			expect(v.section.visible and not v.lantern.visible,"inspect sleeping without a lit candle")
			await capture("quilt")
			await click("lens")
		if not coals and s.minute>s.fire_end+Sim.cfg.ember_minutes:
			coals=true
			expect(not v.flame.visible,"same fire goes out")
			await capture("late")
	expect(looked and coals and s.survived(),"completed the night")
	print("RESULT ",route," ",s.events," low=",s.low)
	await capture("report")
	await click("retry")
	expect(game.s.seed_val==s.seed_val and game.s.region_data.resources==s.region_data.resources,"retry the same forest")

func outpost():
	var v=game.valley
	var s=game.s
	var bank:Vector2=s.basin.pockets.front()
	await click("map")
	await click("zoommap")
	var mark:Vector2=game.hud.chart_at(bank)
	tap(mark)
	await frame(2)
	expect(game.choice=="point" and game.plan.size()>0,"select unlabelled ridge")
	if errors: return
	await capture("route")
	var eta:int=s.minute+s.path_minutes(game.plan,s.pos)
	await click("go")
	await arrive()
	expect(s.minute==eta,"walked to unlabelled snow bank at forecast time")
	print("ARRIVAL ",Sim.clock(eta)," actual=",Sim.clock(s.minute))
	await capture("arrival")
	var first:int=Sim.cfg.resources.size()
	await harvest(first,2)
	await harvest(first+1,1)
	await harvest(first+2,1)
	if errors: return
	await walk(bank)
	await click("survey")
	await click("place" if game.hud.buttons.has("place") else "preview")
	if s.site!=1: await click("kind1")
	for i in 4:
		if not s.layout_error and s.fire_space and s.entrance_axis().dot(s.active_wind())<0: break
		await click("turn")
	if s.layout_error:
		print("OUTPOST ",s.layout_error," ",s.slope(s.center()))
		await click("kind0")
	await capture("plan")
	await click("confirm")
	if errors: return
	await construct_to_stop()
	if not s.stage==5: await construct_to_stop()
	await click("fire")
	await click("pad")
	await click("dry")
	await click("bed")
	await capture("bed")
	await click("sleep")
	var seen:=false
	for i in 320:
		await frame(3)
		if s.phase==Phase.REPORT: break
		if s.phase==Phase.WAKE:
			if s.blocked: await click("clear")
			else: await click("warm" if s.stamina>=Sim.cfg.activity_cost else "rest")
		elif s.minute>Sim.cfg.sunset+65 and not seen:
			seen=true
			await capture("night")
			await click("details")
			var stopped:int=s.minute
			await frame(12)
			expect(game.details and s.minute==stopped and v.section.visible,"thermal view stops accelerated time")
			await capture("heat")
			await click("details")
			expect(v.exterior,"thermal view restores player's lens")
			await measure_rest()
	expect(s.survived() and s.outside_core(s.center()),"survive at a remote bank")
	print("OUTPOST ",s.seed_val," ",s.center()," ",s.site," ",s.events," low=",s.low)
	await capture("report")
	await click("fresh")
	expect(game.s.seed_val!=s.seed_val and game.s.site<0 and game.previous.is_empty(),"fresh rerolls without comparing unrelated camps")

# Hold the simulation clock for a comparable 60-frame sample of the live camera.
func measure_rest():
	var rid:=root.get_viewport_rid()
	var gpu:=0.0
	var start:=0
	for i in 72:
		if i==12: start=Time.get_ticks_usec()
		game.valley.update(game.s,1.0/60,Vector2.ZERO,"")
		await process_frame
		await RenderingServer.frame_post_draw
		if i>=12: gpu+=RenderingServer.viewport_get_measured_render_time_gpu(rid)
	var seconds:float=(Time.get_ticks_usec()-start)*0.000001
	print("REST ",route," fps=",snappedf(60.0/seconds,0.1)," gpu_ms=",snappedf(gpu/60,0.01))
