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

func swipe(a:Vector2,b:Vector2):
	var e:=InputEventScreenTouch.new()
	e.index=3
	e.position=a*game.hud.size
	e.pressed=true
	root.push_input(e,true)
	if game.s.phase==Phase.REPORT: await frame(2)
	var move:=InputEventScreenDrag.new()
	move.index=e.index
	move.position=b*game.hud.size
	move.relative=move.position-e.position
	root.push_input(move,true)
	e.position=move.position
	e.pressed=false
	root.push_input(e,true)
	await frame(2)

func click(key:String):
	var matching:bool=game.hud.buttons.has(key)
	expect(matching,"missing "+key)
	if not matching: return
	tap(game.hud.buttons[key].get_center())
	await frame(17 if game.task and game.task!="build" else 1)

func construct_to_stop():
	var s=game.s
	var plan:Dictionary=s.work_plan()
	var start:int=s.minute
	var step:int=s.stage
	var clicks:=count
	await click("build")
	for i in 120:
		if game.task!="build": break
		if step!=s.stage:
			expect(step+1==s.stage,"no skipped construction step")
			step=s.stage
			await capture("step"+str(step))
		await frame(5)
	expect(game.task=="" and count==clicks+1,"one tap for all funded steps")
	expect(s.minute==start+plan.minutes,"work estimate matches elapsed time")
	if plan.goal=="完工": expect(s.stage==5,"full job on one tap")
	elif plan.goal.begins_with("缺"): expect(not s.work_block().is_empty(),"unfunded step stays unstarted")

func walk(point:Vector2):
	var p:Vector2=game.valley.camera.unproject_position(game.valley.world(point))
	expect(Rect2(Vector2.ZERO,game.hud.size).has_point(p),"offscreen "+str(p))
	tap(p)
	for i in 100:
		game._process(dt)
		if not game.target.is_finite(): break
	await frame(2)
	expect(game.s.pos.distance_to(point)<=Sim.cfg.range_m or (game.s.site>=0 and point==Sim.cfg.camps[game.s.site] and game.s.nearby()==game.s.site),"missed destination "+str(point))

func check_layout():
	var bounds:=Rect2(Vector2.ZERO,game.hud.size)
	var keys:Array=game.hud.buttons.keys()
	for i in keys.size():
		var a:Rect2=game.hud.buttons[keys[i]]
		if keys[i]=="guide_pin": continue
		expect(bounds.encloses(a),"button clipped "+str(keys[i])+" "+str(a))
		for j in range(i+1,keys.size()):
			if keys[j]=="guide_pin": continue
			var b:Rect2=game.hud.buttons[keys[j]]
			expect(not a.intersects(b),"button overlap "+str(keys[i])+" & "+str(keys[j]))

func capture(tag:String):
	await frame(2)
	check_layout()
	var path := ProjectSettings.globalize_path("res://../"+route+"_"+tag+".png")
	root.get_texture().get_image().save_png(path)
	var gpu := RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid())
	print("FRAME ",route,"_",tag," fps ",Engine.get_frames_per_second()," GPU ms ",gpu)

func harvest(i:int,n:int):
	await walk(game.s.region_data.resources[i][0])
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

func check_orientation(view:Transform3D,anchor:Vector2,stand:Vector3,face:int):
	var v=game.valley
	expect(game.s.facing==face and v.hiker.visible,"visible during rotation")
	expect(v.camera.global_transform.is_equal_approx(view),"same walking view at face "+str(face))
	expect(v.hiker.position.is_equal_approx(stand) and game.s.pos==anchor,"fixed figure and simulated position")
	var normal:Vector3=v.shelter.global_basis.z
	var expected:Vector2=[Vector2.DOWN,Vector2.RIGHT,Vector2.UP,Vector2.LEFT][face]
	expect(Vector2(normal.x,normal.z).is_equal_approx(expected),"door rotates with model")
	var origin:Vector3=v.shelter.global_position
	var direction:Vector2=v.camera.unproject_position(origin).direction_to(v.camera.unproject_position(origin+normal))
	expect(direction.is_equal_approx(game.hud.ground_direction(origin,game.s.entrance_axis())),"arrow follows projected doorway")
	var wind:Vector2=game.hud.ground_direction(origin,-Sim.cfg.wind_from)
	if is_zero_approx(game.s.exposure()): expect(direction.dot(wind)>0.999,"lee faces downwind")
	if is_equal_approx(game.s.exposure(),1.0): expect(direction.dot(wind)<-0.999,"windward faces into wind")

func inspect_work(tag:String):
	await swipe(Vector2(0.51,0.78),Vector2(0.51,0.22))
	await frame(32)
	await capture(tag)
	await swipe(Vector2(0.51,0.22),Vector2(0.51,0.78))

func play(site:int,improve:=false):
	route = "repeat" if improve else ["near","far"][site]
	var p:Vector2=Sim.cfg.camps[site]
	var s=game.s
	await walk(p)
	await click("survey")
	var v=game.valley
	var start:Vector2=s.pos
	var field:Transform3D=v.camera.global_transform
	await capture("field")
	await click("preview")
	var stand:Vector3=v.hiker.position
	for face in 4:
		check_orientation(field,start,stand,face)
		if face!=1: await capture("face"+str(face))
		await click("turn")
	await click("turn")
	check_orientation(field,start,stand,1)
	expect(v.hiker.position.distance_to(v.shelter.position)>Sim.cfg.clearance[site],"scale figure clear of footprint")
	await capture("preview")
	await click("confirm")
	expect(s.facing==1 and v.camera.global_basis.is_equal_approx(field.basis),"confirmation preserves selected entrance and viewing angle")
	expect(v.supplies[5].visible and v.supplies[8].visible,"field restores preview trees")
	await construct_to_stop()
	await inspect_work("shortage")
	expect(s.stage==(1 if not site else 2),"missing materials")
	await harvest(0 if not site else 5,2)
	await harvest(1 if not site else 7,1)
	await harvest(3,1)
	await walk(p)
	await click("unload")
	await construct_to_stop()
	await inspect_work("built")
	if s.stage!=5: return
	await click("fire")
	var yaw:float=v.yaw
	var zoom:float=v.zoom
	await swipe(Vector2(0.52,0.78),Vector2(0.52,0.22))
	expect(v.zoom<zoom and v.yaw==yaw and not game.target.is_finite(),"zoom without walking or turning")
	await frame(32)
	await capture("hearth")
	await swipe(Vector2(0.52,0.22),Vector2(0.52,0.78))
	expect(is_equal_approx(v.zoom,zoom),"recover original zoom")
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
	if improve:
		var projected:int=s.pad_forecast
		var time:int=s.minute
		var grass:int=s.pile.y
		await click("bed_pad")
		expect(s.minute-time==Sim.cfg.bed_minutes and s.pile.y==grass-1,"one bundle and exact time")
		expect(s.padded and not game.hud.buttons.has("bed_pad") and s.forecast==projected,"comparison becomes actual forecast")
		await capture("padded")
	expect(game.valley.inside and absf(game.valley.bed_axis.length()-1)<0.01,"bed direction")
	expect(absf(game.valley.hiker.position.y-game.valley.section.position.y-game.valley.bed_top-0.16)<0.005,"rest contact")
	await click("back")
	expect(not game.valley.inside,"bed exit")
	expect(game.valley.hiker.basis.y.is_equal_approx(Vector3.UP),"stand after inspection")
	await click("bed")
	await click("sleep")
	expect(not game.valley.lantern.visible,"lamp out during sleep")
	for i in 15:
		for j in 300:
			if s.phase!=Phase.SLEEP: break
			game._process(dt)
		await frame()
		if s.phase==Phase.REPORT: break
		if i==0:
			expect(game.valley.lantern.visible,"lamp on when awake")
			await capture("wake")
			await click("details")
			await capture("cold" if not s.blocked else "vent")
			await click("details")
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
			expect(s.pile.x==fuel-1 and is_equal_approx(s.bed_c(),before) and (s.heat==0 if site else s.heat>0),"radiation follows the doorway, not air temperature")
			await capture("fire")
			await click("bask")
			expect(s.warmth>reserve and is_equal_approx(s.bed_c(),before),"warm the body at fire")
			if not site and not improve:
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
	if improve: expect(s.wakes==0,"replay with extra bedding reaches dawn without cold wake")
	elif site: expect(s.wakes==0 and s.trips>=1,"snowfall wakes even a warm sleeper")
	else: expect(s.wakes>0 and s.first_pad_option,"first night has a viable alternative")
	print("RESULT ",route," ",s.events," low=",s.low," finish=",Sim.clock(s.finished)," distance=",s.walked)
	expect(s.phase==Phase.REPORT and s.minute==Sim.cfg.dawn,"survived")
	var file := ConfigFile.new()
	file.load(game.record_file)
	var runs:int = file.get_value("ridge","runs",0)
	game.record()
	await click("details")
	await capture("curve")
	expect(s.journey.size()==s.minute-Sim.cfg.start+1 and s.event_minutes.size()==s.events.size(),"one observation per minute and all events linked")
	for i in s.events.size():
		if s.events[i].ends_with("衣物已干"):
			expect(is_zero_approx(s.journey[s.event_minutes[i]-Sim.cfg.start].y),"dry event uses the final reading")
	var plot:Rect2=game.hud.plot
	await swipe(plot.get_center()/game.hud.size,Vector2(plot.end.x,plot.get_center().y)/game.hud.size)
	expect(game.cursor==s.journey.size()-1,"scrub to dawn")
	tap(Vector2(plot.position.x,plot.get_center().y))
	await frame(1)
	expect(game.cursor==0,"inspect departure")
	await click("events")
	expect(game.journal_events,"event list remains accessible")
	await capture("events")
	await click("event_1")
	expect(not game.journal_events and game.cursor==s.event_minutes[1]-Sim.cfg.start and game.event_index==1,"pick the right event even if two share a minute")
	await click("events")
	if game.hud.buttons.has("page"):
		await click("page")
		expect(game.page==1,"subsequent night events are accessible")
		await click("event_10")
		expect(game.cursor==s.event_minutes[10]-Sim.cfg.start,"second page maps to timeline")
		await capture("later")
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
		expect(not visible,"unprobed landmark kept on map only "+str(site))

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
	await construct_to_stop()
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
	# Independent test of the same trip using just the touches advertised by the map.
	game.retry()
	await frame(2)
	await select_place("camp0")
	await click("go")
	await arrive()
	await click("survey")
	await click("preview")
	await click("turn")
	await click("confirm")
	await select_place("grove11")
	var exact:Dictionary=game.s.excursion(11,game.s.path_cost(game.plan,game.s.pos),game.home_time)
	await click("go")
	await arrive()
	await click("collect")
	await click("home")
	await arrive()
	print("TOUCH RETURN projected=",Sim.clock(exact.back)," actual=",Sim.clock(game.s.minute))
	expect(game.s.minute==exact.back,"mapped pickup with direct return matches walking time")
	game.retry()
	await frame(2)
	await click("pause")
	await click("switch")
	expect(not game.s.deep and not game.s.stock[17],"back to shallows")

func run():
	game=load("res://camp.tscn").instantiate()
	game.record_file = "user://ridge-test.cfg"
	game.offer_lesson=false
	game.shuffle_forest=false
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
	print("TRAIL at ignition=",cold," after bask=",game.s.warmth)
	expect(game.s.warmth>cold,"outdoor recovery")
	await capture("pit")
	game.retry()
	await frame(2)
	await select_place("camp0")
	await click("go")
	await arrive()
	expect(game.s.nearby()==0,"landmark reachable from map")
	await click("survey")
	# Force a precise position in the overlap without aim snapping to the grass marker.
	game.s.move(Sim.cfg.camps[0]+Vector2(1,1.8))
	await frame(2)
	expect(game.hud.buttons.has("collect") and game.hud.buttons.has("preview"),"resource cannot hide probed camp preview")
	# Test a non-default yaw and zoom from the outer edge of the survey circle.
	var yaw:float=game.valley.yaw
	await swipe(Vector2(0.44,0.5),Vector2(0.6,0.5))
	expect(not is_equal_approx(game.valley.yaw,yaw) and game.valley.zoom==Sim.cfg.field_distance,"touch orbit")
	await swipe(Vector2(0.62,0.69),Vector2(0.62,0.38))
	await frame(2)
	var custom:Transform3D=game.valley.camera.global_transform
	var origin:Vector2=game.s.pos
	await capture("custom_field")
	await click("preview")
	expect(game.s.phase==Phase.PREVIEW,"preview from pickup overlap")
	var figure:Vector3=game.valley.hiker.position
	for face in 4:
		check_orientation(custom,origin,figure,face)
		if face==3: await capture("custom_west")
		await click("turn")
	await click("back")
	expect(game.valley.camera.global_transform.is_equal_approx(custom) and game.s.pos==origin,"cancel returns to original field framing")
	game.retry()
	await frame(2)
	await play(0)
	if not errors: await play(0,true)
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
		await construct_to_stop()
		expect(game.s.watch_time==Sim.cfg.watch_minutes and game.s.stage==2,"watch then work")
	expect(count>=56 and checks>=78,"complete both routes")
	game.retry()
	game.s.pass_day(Sim.cfg.dawn,"walk")
	await frame(2)
	expect(game.s.phase==Phase.REPORT and not game.s.asleep,"end while awake")
	await click("details")
	await capture("awake_curve")
	expect(game.hud.buttons.has("events"),"report available without sleep")
	await click("details")
	expect(not game.details,"return to overview")
	print("TOUCH checks=",checks," taps=",count," failures=",errors)
	game.sounds.silence(true)
	game.queue_free()
	await process_frame
	await process_frame
	await create_timer(0.45).timeout
	quit(1 if errors else 0)
