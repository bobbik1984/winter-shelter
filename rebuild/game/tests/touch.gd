extends SceneTree
const Sim = preload("res://episode.gd")
const Phase = Sim.Phase
var game
var errors := 0
var checks := 0
var count := 0
var route := ""
var dt := 0.08

func _initialize():
	run.call_deferred()

func expect(ok:bool,why:String):
	checks+=1
	if not ok:
		printerr("FAIL ",route,": ",why," pos ",game.s.pos," state ",game.s.phase," options ",game.hud.buttons.keys())
		errors += 1

func frame(steps:=1):
	for i in steps: game._process(dt)
	await process_frame
	await RenderingServer.frame_post_draw

func tap(p:Vector2):
	for down in [true,false]:
		var e := InputEventScreenTouch.new()
		e.index=2
		e.position=p
		e.pressed=down
		root.push_input(e,true)
	count+=1

func click(key:String):
	var matching:bool=game.hud.buttons.has(key)
	expect(matching,"missing "+key)
	if not matching: return
	tap(game.hud.buttons[key].get_center())
	await frame(17 if game.task else 1)

func walk(point:Vector2):
	var p:Vector2=game.valley.camera.unproject_position(game.valley.world(point))
	expect(Rect2(Vector2.ZERO,game.hud.size).has_point(p),"offscreen "+str(p))
	tap(p)
	for i in 100:
		game._process(dt)
		if not game.target.is_finite(): break
	await frame(2)
	expect(game.s.pos.distance_to(point)<=Sim.cfg.range_m or (game.s.site>=0 and point==Sim.cfg.camps[game.s.site] and game.s.nearby()==game.s.site),"missed destination "+str(point))

func capture(tag:String):
	await frame(2)
	var path := ProjectSettings.globalize_path("res://../"+route+"_"+tag+".png")
	root.get_texture().get_image().save_png(path)
	var gpu := RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid())
	print("FRAME ",tag," fps ",Engine.get_frames_per_second()," GPU ms ",gpu)

func harvest(i:int,n:int):
	await walk(Sim.cfg.resources[i][0])
	var standing:bool=game.s.standing(i)
	for j in n:
		if standing and not j:
			tap(game.hud.buttons["collect"].get_center())
			await frame(6)
			expect(game.valley.hiker._current=="Chop","swing on snag")
			await frame(11)
		else: await click("collect")
		if standing and not j:
			await frame(8)
			expect(game.valley.supplies[i].basis.y.normalized().y<0.3 and not game.s.standing(i),"snag fell")
			await capture("felled")

func play(site:int):
	route = ["near","far"][site]
	var p:Vector2=Sim.cfg.camps[site]
	var s=game.s
	await walk(p)
	await click("survey")
	await click("preview")
	for face in 4:
		expect(game.s.facing==face and game.valley.hiker.visible,"visible during rotation")
		if site==1 and face in [0,2]:
			expect(not game.valley.supplies[5 if face==0 else 8].visible,"no tree masking size reference")
		if face!=1: await capture("face"+str(face))
		await click("turn")
	await click("turn")
	expect(game.valley.hiker.visible and game.valley.hiker.position.distance_to(game.valley.shelter.position)>Sim.cfg.clearance[site],"scale figure beside entrance")
	await capture("preview")
	await click("confirm")
	expect(game.valley.supplies[5].visible and game.valley.supplies[8].visible,"field restores preview trees")
	await click("build")
	await click("build")
	expect(s.stage==(1 if not site else 2),"missing materials")
	await harvest(0 if not site else 5,2)
	await harvest(1 if not site else 7,1)
	await harvest(3,1)
	await walk(p)
	await click("unload")
	for i in range(s.stage,5): await click("build")
	await capture("built")
	if s.stage!=5: return
	await click("fire")
	if not site:
		expect(not game.hud.buttons.has("fire") and not game.hud.disabled.is_empty(),"no fuel")
		tap(game.hud.disabled.front().get_center())
		await frame()
		expect(not game.target.is_finite() and s.pile.x==0,"disabled fire consumed tap")
	if site==1:
		await click("pad")
		await click("dry")
	await click("bed")
	await capture("bed")
	expect(game.valley.inside and absf(game.valley.bed_axis.length()-1)<0.01,"bed direction")
	expect(absf(game.valley.hiker.position.y-game.valley.section.position.y-game.valley.bed_top-0.16)<0.005,"rest contact")
	await click("back")
	expect(not game.valley.inside,"bed exit")
	expect(game.valley.hiker.basis.y.is_equal_approx(Vector3.UP),"stand after inspection")
	await click("bed")
	await click("sleep")
	expect(not game.valley.lantern.visible,"lamp out during sleep")
	await click("up")
	expect(s.tending(),"voluntary wake")
	await click("bed")
	await click("sleep")
	for i in 15:
		for j in 300:
			if s.phase!=Phase.SLEEP: break
			game._process(dt)
		await frame()
		if s.phase==Phase.REPORT: break
		if i==0:
			expect(game.valley.lantern.visible,"lamp on when awake")
			await capture("wake")
		if i==0:
			await click("up")
			expect(s.tending() and not game.valley.inside,"walkable night camp")
			if not site:
				await harvest(0,1)
				await walk(p)
				await click("unload")
			if s.blocked: await click("clear")
			var before:float=s.bed_c()
			var reserve:float=s.warmth
			var fuel:int=s.pile.x
			await click("fire")
			expect(s.pile.x==fuel-1 and s.bed_c()>before,"stoke heats sleeping space")
			await capture("fire")
			await click("bask")
			expect(s.warmth>reserve and s.bed_c()>before,"warm up at fire")
			if not site:
				await click("pad")
				await click("dry")
				expect(s.padded and s.wet==0,"care at night")
			await capture("care")
			await click("bed")
			await click("back")
			expect(s.phase==Phase.FIELD,"can leave inspection after nightfall")
			await click("bed")
			expect(game.valley.inside,"return to bunk")
			await click("sleep")
		elif s.blocked: await click("clear")
		elif game.hud.buttons.has("wood") and s.efforts>0: await click("wood")
		else: await click("warm")
	await capture("report")
	print("RESULT ",route," ",s.events," low=",s.low," finish=",Sim.clock(s.finished)," distance=",s.walked)
	expect(s.phase==Phase.REPORT and s.minute==Sim.cfg.dawn,"survived")
	var file := ConfigFile.new()
	file.load(game.record_file)
	var runs:int = file.get_value("ridge","runs",0)
	game.record()
	await click("details")
	file.load(game.record_file)
	expect(runs>0 and file.get_value("ridge","runs",0)==runs,"one result per run")
	# A rotated, zoomed view must not carry over into the next attempt.
	game.valley.yaw+=PI/2
	game.valley.zoom=Sim.cfg.field_distance*0.75
	await click("retry")
	check_view()
	expect(game.valley.hiker.basis.y.is_equal_approx(Vector3.UP),"stand after retry")
	expect(game.s.site==-1 and game.s.probes.is_empty() and game.s.pack==Vector3i.ZERO and game.previous.result==s.result,"retry")

func check_view():
	var v=game.valley
	var eye:Vector3=v.camera.global_basis.z
	expect(is_equal_approx(rad_to_deg(atan2(eye.x,eye.z)),Sim.cfg.field_yaw_deg),"opening yaw")
	expect(is_equal_approx(rad_to_deg(asin(eye.y)),Sim.cfg.field_pitch_deg),"field pitch")
	expect(is_equal_approx(v.zoom,Sim.cfg.field_distance),"opening distance")
	for flag in v.markers: expect(not flag.visible,"no preplaced flags")
	for site in Sim.cfg.camps:
		var visible:=false
		for marker in game.hud.landmarks:
			if marker[1]==site: visible=true
		expect(visible,"visible camp marker "+str(site))

func arrive():
	for i in 1400:
		game._process(dt)
		if not game.target.is_finite(): break
	await frame(2)
	expect(not game.target.is_finite(),"route reached end")

func select_place(id:String):
	await click("map")
	if not game.hud.buttons.has(id): await click("zoommap")
	await click(id)
	expect(game.choice==id and not game.plan.is_empty(),"route selected "+id)

func explore():
	route="deep"
	await click("pause")
	await click("switch")
	expect(game.s.deep and game.s.site<0 and game.previous.is_empty(),"enter deep valley")
	var s=game.s
	await capture("start")
	await select_place("camp0")
	await click("go")
	await frame(4)
	await click("stop")
	expect(not game.target.is_finite() and game.trail.is_empty(),"interrupt route")
	await select_place("camp0")
	await click("go")
	await arrive()
	await click("survey")
	await click("preview")
	await click("turn")
	await click("confirm")
	await select_place("grove11")
	await capture("chart")
	var eta:int=s.path_minutes(game.plan,s.pos)
	var start:int=s.minute
	await click("go")
	await arrive()
	expect(s.discovered.has(11) and absi(s.minute-start-eta)<=1,"discover west and verify ETA")
	await capture("timber")
	await click("collect")
	expect(s.pack.x==4,"bonus wood")
	await harvest(12,1)
	await click("home")
	await arrive()
	await click("unload")
	expect(s.pile.x==4 and s.pile.z==1,"return from west")
	await harvest(1,1)
	await click("map")
	await click("camp0")
	await click("go")
	await arrive()
	await click("unload")
	for i in 5: await click("build")
	await click("fire")
	await click("dry")
	await click("status")
	await capture("notes")
	await click("close")
	expect(s.stage==5 and s.flame()>0,"deep site complete")
	if errors: return
	await click("bed")
	await click("sleep")
	for i in 12:
		for j in 350:
			if s.phase!=Phase.SLEEP: break
			game._process(dt)
		await frame()
		if s.phase==Phase.REPORT: break
		await click("warm" if game.hud.buttons.has("warm") else "rest")
	print("DEEP ",s.events," finish=",Sim.clock(s.finished)," distance=",s.walked)
	expect(s.survived(),"deep survival")
	await capture("report")
	await click("retry")
	expect(game.s.deep and game.s.discovered.is_empty() and game.s.stock[11]==Sim.cfg.resources[11][2],"deep retry")
	for index in [18,13,15,17]:
		await select_place("grove"+str(index))
		if index==18: await capture("wide")
		await click("go")
		await arrive()
		expect(game.s.resource()==index and game.s.discovered.has(index),"arrived at "+str(index))
	await capture("edge")
	game.retry()
	await frame(2)
	await click("pause")
	await click("switch")
	expect(not game.s.deep and not game.s.stock[17],"back to shallows")

func run():
	game=load("res://camp.tscn").instantiate()
	game.record_file = "user://ridge-test.cfg"
	root.add_child(game)
	game.set_process(false)
	await frame()
	for i in 45: await frame()
	await capture("start")
	check_view()
	for key in ["snow","brush","wood","ready"]:
		expect(game.sounds.samples[key].get_length()>0,"audio cue "+key)
	await click("mute")
	expect(game.muted and game.sounds.quiet and AudioServer.is_bus_mute(0),"mute all")
	game.sounds.cue("ready")
	expect(not game.sounds.effect.playing,"no cue leaks while muted")
	await click("mute")
	expect(not game.muted and not game.sounds.quiet and not AudioServer.is_bus_mute(0),"restore game mix")
	await click("status")
	await frame(8)
	await click("close")
	await select_place("grove13")
	await capture("map")
	expect(not game.hud.buttons.has("grove17") and game.s.minute==Sim.cfg.start,"no cost to inspect")
	await click("close")
	await select_place("grove19")
	await capture("wide")
	expect(game.hud.buttons.has("camp0") and game.hud.buttons.has("camp1"),"both sites on full map")
	await click("camp1")
	expect(game.choice=="camp1","slope is selectable on full map")
	await click("grove19")
	var eta:int=game.s.path_minutes(game.plan,game.s.pos)
	await click("go")
	await arrive()
	expect(game.s.resource()==19 and absi(game.s.minute-Sim.cfg.start-eta)<=1,"first run west cape and ETA")
	await click("collect")
	await harvest(20,1)
	await click("trailfire")
	expect(game.s.nearest_fire().is_finite() and game.s.fire_end==0 and game.s.pack.z==0,"backpack fire outside camp")
	var cold:float=game.s.warmth
	await click("trailrest")
	expect(game.s.warmth>cold,"outdoor recovery")
	await capture("pit")
	game.retry()
	await frame(2)
	for marker in game.hud.landmarks:
		if marker[1]==Sim.cfg.camps[0]:
			var hit:Rect2=marker[2]
			tap(hit.position+Vector2(15,hit.size.y/2))
			break
	await arrive()
	expect(game.s.nearby()==0,"left edge of camp pin is tappable")
	await click("survey")
	# Force a precise position in the overlap without aim snapping to the grass marker.
	game.s.move(Sim.cfg.camps[0]+Vector2(1,1.8))
	await frame(2)
	expect(game.hud.buttons.has("collect") and game.hud.buttons.has("preview"),"resource cannot hide probed camp preview")
	await click("preview")
	expect(game.s.phase==Phase.PREVIEW,"preview from pickup overlap")
	await click("back")
	game.retry()
	await frame(2)
	await play(0)
	if not errors: await play(1)
	if not errors: await explore()
	if not errors:
		route = "scout"
		for i in 2:
			await walk(Sim.cfg.camps[i])
			await click("survey")
		expect(game.s.probes.size()==2 and game.s.probes[1]>game.s.probes[0],"recall both soundings")
		await click("preview")
		await click("back")
		expect(game.s.site==-1 and game.s.probes.size()==2,"preview leaves readings intact")
		await capture("both")
		for flag in game.valley.markers: expect(flag.visible,"survey adds flag")
		await click("preview")
		await click("confirm")
		await harvest(3,1)
		await walk(Sim.cfg.resources[10][0])
		game.s.minute=Sim.cfg.nightfall-1
		var pos:Vector2=game.s.pos
		await click("collect")
		expect(game.s.pos==pos and game.s.phase==Phase.FIELD and game.s.minute>Sim.cfg.nightfall and game.s.pack.x==2,"late gathering preserves control")
		await capture("dusk")
		await walk(Sim.cfg.camps[1])
		await click("fire")
		expect(game.s.flame()>0 and game.s.stage==0 and not game.hud.buttons.has("bed"),"fire before construction")
		await capture("watch")
		await click("watch")
		await click("build")
		expect(game.s.watch_time==Sim.cfg.watch_minutes and game.s.stage==1,"watch then work")
	expect(count>=56 and checks>=78,"complete both routes")
	print("TOUCH checks=",checks," taps=",count," failures=",errors)
	game.queue_free()
	await process_frame
	await process_frame
	quit(1 if errors else 0)
