extends SceneTree
const Sim = preload("res://episode.gd")
const Phase = Sim.Phase
var checks := 0
var errors := 0

func check(ok:bool, why:String):
	checks += 1
	if not ok:
		push_error(why)
		errors += 1

func route(i:int, facing:int, padded:bool, dry:bool, light:bool):
	var s = Sim.new()
	var camp:Vector2 = Sim.cfg.camps[i]
	s.move(camp)
	s.survey()
	check(s.preview()=="","site rejected "+str(i))
	s.facing = facing
	s.confirm()
	for point in [0,1,2]:
		s.move(Sim.cfg.resources[point][0])
		s.collect()
		if point!=2: s.collect()
		if point==1:
			s.move(camp)
			s.unload()
	s.move(camp)
	for n in 5: s.build()
	check(s.stage==5,"build route "+str(i))
	if padded: s.prepare("pad")
	if light:
		s.move(Sim.cfg.resources[0][0])
		s.collect()
		s.move(camp)
		s.kindle()
	if dry: s.prepare("dry")
	s.prepare("bed")
	s.sleep()
	check(s.phase==Phase.SLEEP,"sleep entry")
	return s

func run(s,help:bool):
	for idx in 20:
		s.advance(2000)
		if s.phase==Phase.REPORT: break
		check(s.phase==Phase.WAKE,"wake pause")
		var now:int=s.minute
		s.advance(12)
		check(now==s.minute,"time stopped")
		if not help: s.respond("rest")
		elif s.blocked: s.respond("clear")
		elif s.efforts==0: s.respond("warm")
		elif s.site==0 and s.pile.x and s.fire_end: s.respond("wood")
		else: s.respond("warm")
	print(Sim.NAMES[s.site]," finish ",Sim.clock(s.finished)," min ",s.low," ",s.events," ",s.advice())
	check(s.phase==Phase.REPORT,"reached report")
	return s

func thermal_checks():
	for i in 2:
		var s=route(i,1,false,false,false)
		check(s.warmth<100 and s.wet>0 and s.stamina<100,"day work changes body")
		var prediction:int=s.forecast
		for j in 3:
			s.advance(2000)
			if s.blocked: s.respond("clear")
			else: break
		check(s.wakes==1,"first cold")
		if i==0: check(abs(s.minute-prediction)<=1,"forecast shares sleep model")
		s.respond("up")
		check(s.tending() and not s.blocked,"can leave bed")
		var t:int=s.minute
		var old_stock=s.stock.duplicate()
		s.pile=Vector3i.ZERO
		s.kindle()
		check(s.fire_end==0 and t==s.minute,"no free ignition")
		s.pile=Vector3i(4,1,1)
		var cold:float=s.bed_c()
		s.kindle()
		check(s.bed_c()>cold and s.pile.x==2 and s.pile.z==0,"first ignition heats interior")
		var before:float=s.warmth
		s.prepare("bask")
		check(s.warmth>before,"outside rewarming")
		s.pass_day(Sim.cfg.blaze_minutes+Sim.cfg.warm_time*2)
		var old_heat:float=s.heat
		var old_end:int=s.fire_end
		var span:int=s.burn_span()
		s.kindle()
		check(s.fire_end==old_end+span and s.pile.x==1,"extend fire")
		check(s.heat>old_heat,"stoking raises stored heat")
		print("HEAT ",i," cold=",cold," steady=",s.bed_c()-(s.heat-old_heat)/Sim.cfg.heat_per_degree," stoked=",s.bed_c())
		s.prepare("dry")
		s.prepare("pad")
		check(s.wet==0 and s.padded,"fix damp bedding at night")
		# Start a fresh early evening so the full burn and ember period fit before dawn.
		s=route(i,1,true,false,true)
		s.get_up()
		s.pile.x=1
		old_stock=s.stock.duplicate()
		s.pass_day(s.flame())
		var residual:float=s.heat
		check(s.flame()==0 and s.power(s.minute)>0 and residual>0,"embers hold heat")
		s.pass_day(Sim.cfg.ember_minutes)
		check(s.power(s.minute)==0 and s.heat<residual,"embers cool")
		s.kindle()
		check(s.flame()>0 and s.pile.x==0 and s.stock==old_stock,"restart from prepared hearth")
		var result=route(i,3,false,false,true)
		result.pile.x=3
		for k in 10:
			result.advance(2000)
			if result.phase==Phase.REPORT or result.warmth<=Sim.cfg.critical: break
			result.respond("clear" if result.blocked else "rest")
		check(result.phase==Phase.WAKE and result.warmth<=Sim.cfg.critical,"critical wake before death")
		var reserve:float=result.warmth
		result.respond("wood")
		result.advance(1)
		check(result.warmth>reserve and result.result!="严重失温","stoke rescues a critical sleeper")
		var wall=route(i,3,false,false,false)
		wall.get_up()
		wall.pile=Sim.cfg.baffle_cost
		var loss:float=wall.facts().rate
		wall.prepare("shield")
		check(wall.shielded and wall.facts().rate<loss and wall.pile==Vector3i.ZERO,"wind protection")
		wall.prepare("bed")
		wall.sleep()
		wall.get_up()
		wall.minute=Sim.cfg.dawn-2
		wall.pass_day(3)
		check(wall.phase==Phase.REPORT and wall.minute==Sim.cfg.dawn,"dawn out of bed")

func site_checks():
	for deep in [false,true]:
		var s=Sim.new(deep)
		var report:String=s.survey()
		check(report.contains("%.2f" % Sim.depth(s.pos)) and s.measured(s.pos),"survey at feet")
		s.layout()
		check(s.anchor==s.pos and s.site==0,"free placement starts at feet")
		s.cancel()
		for i in Sim.cfg.camps.size():
			var center:Vector2=Sim.cfg.camps[i]
			s.pos=center+Vector2.RIGHT*(Sim.cfg.range_m+0.01)
			check(s.nearby()==-1 and s.preview()!="","outside survey ring")
			s.pos=center+Vector2.RIGHT*(Sim.cfg.range_m-0.01)
			check(s.nearby()==i and s.preview()!="","just inside requires probe")
			s.survey()
			check(s.measured(s.pos) and not s.measured(center),"does not read nearby marker")
			s.pos=center
			check(s.survey().contains(Sim.KINDS[i]) and s.site_issue(i).is_empty(),"probe matches shelter")
			check(s.preview()=="" and s.site==i,"probe opens preview")
			s.cancel()
		s.preview()
		s.confirm()
		s.pos=Sim.cfg.camps[0]
		s.survey()
		s.layout()
		check(s.phase==Phase.FIELD and s.site==1 and s.center()==Sim.cfg.camps[1],"one confirmed site")
		print("SITES ",deep," ",s.probes," slope=",Sim.slope(Sim.cfg.camps[1]))

func comparison_checks():
	for i in 2:
		var s=Sim.new()
		s.site=i
		s.stage=5
		s.facing=1
		s.pos=s.approach()
		s.pack=Vector3i(2,1,1)
		s.kindle()
		var now:int=s.minute
		var log=s.events.duplicate()
		var reserve:float=s.warmth
		s.prepare("bed")
		check(s.pad_option and s.pile.y==1 and s.minute==now and s.warmth==reserve and s.events==log,"comparison preserves live action history")
		var projected:int=s.pad_forecast
		s.pad_from_bed()
		s.pad_from_bed()
		check(s.forecast==projected and s.minute==now+Sim.cfg.bed_minutes and s.pile.y==0 and s.padded and not s.pad_option,"one real payment matches preview")
		s.sleep()
		s.get_up()
		check(s.tending(),"voluntary wake")
		s.prepare("bed")
		s.sleep()
		check(s.first_padded and s.phase==Phase.SLEEP,"first bedding survives re-entry")
	var late=Sim.new()
	late.site=0
	late.stage=5
	late.pos=late.approach()
	late.prepare("bed")
	check(not late.pad_option,"no supplies, no action")
	late.phase=Phase.FIELD
	late.pile.y=1
	late.minute=Sim.cfg.dawn-Sim.cfg.bed_minutes
	late.prepare("bed")
	check(not late.pad_option,"cannot promise a night after dawn")
	var trip=Sim.new(true)
	check(trip.excursion(11,8,9).is_empty(),"no base yet")
	trip.site=0
	trip.pack.x=Sim.cfg.capacity-1
	var deal:Dictionary=trip.excursion(11,8,9)
	check(deal.amount==1 and deal.back==trip.minute+17+trip.harvest_time(11) and deal.daylight==Sim.cfg.sunset-deal.back,"last slot, actual cost and sunset")
	trip.pack.x+=1
	check(trip.excursion(11,8,9).amount==0 and trip.excursion(11,8,-1).is_empty(),"full pack or no return")
	var thin=run(route(0,1,false,false,true),true)
	check(thin.first_cold.minute-thin.cold_fire_out>Sim.cfg.wake_interval and thin.first_pad_option and thin.advice().contains("加铺"),"ember gap and available option")
	check(thin.journey.size()==thin.minute-Sim.cfg.start+1,"departure to dawn including tending")
	check(thin.journey.size()==thin.activities.size() and thin.journey[0]==Vector2(100,0),"initial conditions and minute labels")
	check(thin.journey[-1].is_equal_approx(Vector2(thin.warmth,thin.wet)),"final observation")
	check(thin.journey[thin.wettest].y>0 and thin.journey[thin.coldest].x<=thin.low+0.001,"day and night extrema")
	check(is_equal_approx(thin.journey[thin.first_cold.minute-Sim.cfg.start].x,thin.first_cold.warmth),"wake marker aligned at midnight crossing")
	var unbuilt=Sim.new()
	unbuilt.pass_day(10,"walk")
	var recorded=unbuilt.journey.duplicate()
	unbuilt.danger_after(60,"walk")
	check(unbuilt.journey==recorded,"forecast leaves journey untouched")
	unbuilt.pass_day(Sim.cfg.dawn,"walk")
	check(unbuilt.phase==Phase.REPORT and not unbuilt.asleep and unbuilt.journey.size()==unbuilt.minute-Sim.cfg.start+1,"no sleep still has a journey")
	check(Sim.new().journey.size()==1,"fresh journey on retry")

func free_checks():
	var s=Sim.new()
	var p:=Vector2(3.1,-3.85)
	s.pos=p
	s.pack=Vector3i(4,2,1)
	s.layout()
	check(s.center()==p and not s.confirm(),"unmeasured placement blocked at feet")
	s.set_layout(p+Vector2(9,0),0)
	check(is_equal_approx(s.center().distance_to(p),Sim.cfg.layout_radius),"whole disc clamped")
	s.set_layout(p,0)
	s.survey()
	var minute:int=s.minute
	check(s.footing>1.0 and s.layout_error=="","deep trench below local snow")
	s.turn()
	check(s.layout_error.contains("岩石") and not s.confirm(),"reject overlap after rotation")
	s.survey()
	check(s.minute==minute,"rotate without extra survey charge")
	s.cancel()
	check(s.pos==p and s.pack.x==4 and not s.stage,"cancel leaves inventory")
	s.layout()
	check(s.confirm() and s.center()==p and s.pile.x==4,"exact foot anchor")
	check(s.path_to(s.approach(),Sim.cfg.spawn).size()>0,"return to custom doorway")
	var exposed:float=s.wind()
	s.footing=0
	check(s.wind()>exposed,"deep wall helps when crosswind")
	for i in Sim.cfg.log_sites.size():
		var trunk=Sim.new()
		trunk.pos=Sim.cfg.log_sites[i]+Vector2(0.3,0)
		trunk.layout(3)
		check(trunk.confirm() and trunk.anchor==Sim.cfg.log_sites[i] and trunk.facing==Sim.cfg.log_faces[i] and trunk.fire_space,"root and gate "+str(i))
	var dry=Sim.new()
	dry.pos=Vector2(-6.5,1.5)
	dry.layout(2)
	check(dry.support.is_finite() and dry.remaining().x==1,"standing tree saves post")
	dry.pack=Vector3i(4,2,1)
	check(dry.confirm(),"support layout valid")
	for j in 5: dry.build()
	dry.kindle()
	var bare=dry.copy_state()
	dry.prepare("wall")
	bare.pass_day(Sim.cfg.wall_minutes,"work")
	check(dry.pile.x==bare.pile.x-1 and dry.target_heat(dry.minute)>bare.target_heat(bare.minute),"reflection at equal fire age")
	var prev:int=dry.minute
	dry.prepare("wall")
	check(dry.minute==prev and dry.wind()<bare.wind(),"one payment and less wind")
	check(dry.target_heat(dry.fire_end+Sim.cfg.ember_minutes)==0,"no phantom warmth after embers")
	dry.prepare("bed")
	var forecast:int=dry.forecast
	dry.sleep()
	dry.advance(2000)
	check(dry.minute==forecast or (forecast==-1 and dry.minute==Sim.cfg.dawn),"dynamic night matches forecast")
	var trail=Sim.new()
	trail.minute=Sim.cfg.sunset
	var onset:float=trail.outside_rate("walk")
	trail.minute=Sim.cfg.snow_event
	check(trail.outside_rate("walk")>onset and trail.gust_at(trail.pos,trail.minute)>Sim.cfg.gale,"night gale stronger than sunset")
	trail.warmth=Sim.cfg.critical+1
	check(trail.danger_after(20,"work") and trail.minute==Sim.cfg.snow_event and trail.warmth==Sim.cfg.critical+1,"no speculative damage")
	check(trail.danger_after(0,"walk",PackedVector2Array([Vector2(16,0)])),"warn before cold trip")
	trail.pos=Vector2(2.4,-3.85)
	check(trail.gust_at(trail.pos,trail.minute)<Sim.cfg.gale,"wind shadow damps gusts")

func lesson_checks():
	var lesson=preload("res://lesson.gd")
	var file:=ConfigFile.new()
	check(lesson.offer(file),"fresh save is guided")
	file.set_value("ridge","runs",1)
	check(not lesson.offer(file),"never force a returning player through the lesson")
	file.clear()
	file.set_value("ridge","lesson_seen",true)
	check(not lesson.offer(file),"honour skip without a forest run")
	var s=Sim.new()
	var stock=s.stock.duplicate()
	var start=s.minute
	for i in 3: check(lesson.guide(s).id=="guide_walk","guide points at the clearing")
	check(stock==s.stock and start==s.minute and not s.samples,"drawing the guide is free")
	s.move(Sim.cfg.camps[0])
	check(lesson.guide(s).id=="survey","sound before siting")
	s.survey()
	s.preview()
	check(lesson.guide(s).id=="turn","recognise the crosswind")
	s.turn()
	check(lesson.guide(s).id=="confirm" and not s.layout_error and s.fire_space,"buildable downwind entrance")
	s.confirm()
	var total:Vector3i=s.remaining()+Sim.cfg.fire_cost+Vector3i(0,1,0)
	check(total.x+total.y+total.z<=Sim.cfg.capacity,"one trip including the spare mat")
	for kind in Sim.cfg.lesson_supplies.size():
		var index:int=Sim.cfg.lesson_supplies[kind]
		check(Sim.cfg.resources[index][1]==kind and s.stock[index]>=total[kind],"lesson source type and stock")
		var step:Dictionary=lesson.guide(s)
		check(step.id=="guide_walk" and not s.path_to(step.point).is_empty(),"walk to real supply")
		s.move(step.point)
		for j in ceili(float(total[kind])/Sim.cfg.bundles[kind]):
			check(lesson.guide(s).id=="collect" and s.resource()==index,"correct collection action")
			s.collect()
	check(s.pack==total,"no starter supplies required")
	s.move(s.approach())
	s.unload()
	for i in 5:
		check(lesson.guide(s).id=="build","pay construction cost from real pile")
		s.build()
	s.kindle()
	s.prepare("dry")
	s.prepare("bed")
	check(lesson.guide(s).id=="bed_pad" and s.forecast>0 and s.pad_forecast<0,"teach a meaningful bedding choice")
	s.pad_from_bed()
	check(lesson.guide(s).id=="sleep" and s.pile==Vector3i.ZERO,"last bundle spent once")
	s.sleep()
	s.advance(Sim.cfg.dawn-s.minute)
	check(s.survived() and s.wakes==0 and not s.flame(),"sleep through the night even after fire is gone")

func _initialize():
	lesson_checks()
	free_checks()
	comparison_checks()
	site_checks()
	thermal_checks()
	route_checks()
	var s = Sim.new()
	s.move(Sim.cfg.camps[0])
	check(s.preview()!="","probe requirement")
	s.survey()
	s.preview()
	s.cancel()
	check(s.site==-1 and s.stage==0 and s.pack==Vector3i.ZERO,"cancel construction")
	s.preview()
	s.confirm()
	s.build()
	var now:int=s.minute
	s.build()
	check(s.stage==1 and s.minute==now,"shortage preserves work")
	s.move(Sim.cfg.resources[0][0])
	s.collect()
	s.move(Sim.cfg.camps[0])
	s.build()
	check(s.stage==2 and s.pack.x==0 and s.pile.x==1,"resume and debit once")
	var near = route(0,1,true,true,true)
	check(near.facts().fire>0,"open bed fire reaches")
	var far = route(1,1,true,true,true)
	check(far.facts().fire>0 and far.facts().fire<near.facts().fire,"weaker indirect heating in cave")
	check(near.finished<far.finished and far.finished<Sim.cfg.sunset,"daylight margin")
	check(run(far,true).wakes==0,"quiet warm night")
	check(run(near,true).result!="严重失温","near survival")
	var poor = route(0,3,false,false,false)
	check(poor.kindle()!="","no ignition while asleep")
	var fail = run(poor,false)
	check(fail.result=="严重失温" and fail.wakes>0,"danger after warning")
	var help = run(route(0,1,false,false,true),true)
	check(help.wakes>0 and help.result!="严重失温","recovery")
	var again = run(route(0,1,false,false,true),true)
	check(again.events==help.events and again.low==help.low,"deterministic replay")
	var padded = run(route(0,1,true,false,true),true)
	check(padded.low>help.low or padded.wakes<help.wakes,"one change: thicker bed")
	var exposed = route(0,3,true,true,true)
	var sheltered = route(0,1,true,true,true)
	check(absi(exposed.minute-sheltered.minute)<=ceili(2*Sim.cfg.clearance[0]*Sim.cfg.travel_minutes)+1 and exposed.facts().rate > sheltered.facts().rate,"windward costs more")
	field_checks()
	var clean = Sim.new()
	check(clean.stock[0]==8 and clean.probes.is_empty() and clean.site==-1,"reset")
	print("RIDGE checks=",checks," failures=",errors)
	quit(1 if errors else 0)

func field_checks():
	var s=Sim.new()
	for i in [0,1]:
		var late=Sim.new()
		late.move(Sim.cfg.camps[i])
		late.survey()
		late.preview()
		late.confirm()
		late.stage=5 if i else 1
		var log_point:Vector2=Sim.cfg.resources[0][0]
		late.move(log_point)
		late.minute=Sim.cfg.nightfall-1
		late.collect()
		check(late.phase==Phase.FIELD and late.pos==log_point and late.pack.x==2 and late.pile.x==0,"no forced camp at dusk")
		late.move(Sim.cfg.camps[i])
		late.unload()
		if i:
			late.prepare("bed")
			check(late.phase==Phase.BED and not late.asleep,"voluntary bed")
		else:
			late.build()
			check(late.stage==2,"night work")
	var forecast=Sim.new()
	forecast.move(Sim.cfg.camps[0])
	forecast.survey()
	forecast.preview()
	forecast.facing=1
	var lee_span:int=forecast.burn_span()
	forecast.facing=3
	var west_span:int=forecast.burn_span()
	check(lee_span>west_span,"roof protects lee hearth")
	forecast.facing=1
	forecast.confirm()
	forecast.stage=5
	check(lee_span==forecast.burn_span(),"preview matches fuel")
	var camp:Vector2=Sim.cfg.camps[0]
	s.pos=camp
	var rate:float=s.outside_rate()
	s.pos=Vector2(-12,0)
	check(s.outside_rate()>rate,"wind chills walker")
	var lee:float=s.local_wind(camp)
	check(lee<s.local_wind(Vector2(-12,0)),"lee vs open")
	check(s.shelter_at(Vector2(3,-3.85)).source=="岩堆","crag shadow")
	check(s.shelter_at(Vector2(-6,0.9)).source=="林木","fir shadow")
	check(s.shelter_at(Vector2(10,-4.15)).source=="雪坡","terrain shadow")
	s.move(Sim.cfg.resources[9][0])
	s.collect()
	print("WIND camp cover ",roundi(100*(1-lee))," felled ",roundi(100*(1-s.local_wind(camp)))," lee burn ",lee_span," west ",west_span)
	check(not s.standing(9) and s.local_wind(camp)>lee,"snag changes lee")
	check(s.harvest_time(10)<s.harvest_time(0) and s.harvest_time(0)<s.harvest_time(5),"wood choices")
	s.move(camp)
	s.survey()
	s.preview()
	s.confirm()
	s.minute=Sim.cfg.nightfall
	s.pile=Vector3i(8,0,1)
	s.prepare("bed")
	check(s.phase==Phase.FIELD,"no bunk at unfinished site")
	s.kindle()
	check(s.flame()>0 and not s.stage,"early fire")
	for i in 18:
		if s.phase==Phase.REPORT: break
		if not s.flame(): s.kindle()
		s.prepare("watch")
	check(s.result=="彻夜未眠" and s.minute==Sim.cfg.dawn and s.stamina<30 and not s.asleep,"costly all-night vigil")
	var lost=Sim.new()
	lost.pass_day(Sim.cfg.dawn-lost.minute)
	check(lost.result=="严重失温" and lost.minute<Sim.cfg.dawn,"cold outdoors")

func route_checks():
	var trip=Sim.new()
	trip.pos=Sim.cfg.resources[19][0]+Vector2.DOWN*Sim.cfg.pickup_distance
	trip.pack=Vector3i(2,0,0)
	trip.kindle()
	check(trip.trail_fires.is_empty() and trip.minute==Sim.cfg.start,"no trail fire without tinder")
	trip.pack=Sim.cfg.fire_cost
	trip.warmth=50
	trip.kindle()
	var fire:Vector2=trip.nearest_fire()
	check(fire.is_finite() and trip.pack==Vector3i.ZERO and trip.fire_end==0,"trail fire paid separately")
	if fire.is_finite():
		var until:int=trip.trail_fires[fire]
		trip.pack.x=1
		trip.kindle()
		check(trip.trail_fires[fire]>until and trip.pack.x==0,"refuel nearby fire")
		check(trip.outside_rate()<0,"warm by trail fire")
		trip.pos=Sim.cfg.spawn
		check(trip.outside_rate()>0 and trip.heat==0,"no distant warmth")
		trip.pos=fire
		trip.minute=trip.trail_fires[fire]
		check(trip.outside_rate()>0,"trail fire expires")
	for deep in [false,true]:
		var s=Sim.new(deep)
		check(s.boundary==Sim.cfg.valley_sizes[int(deep)] and s.in_bounds(s.pos),"start within valley")
		var total:=0
		check(s.boundary==s.local_extent()*4,"four times the reach on each axis")
		for i in s.stock.size():
			if s.stock[i]: check(s.in_bounds(Sim.cfg.resources[i][0]),"reachable stock")
		for key in Sim.cfg.groves:
			var here:Vector2=Sim.cfg.resources[key][0]
			if not s.in_bounds(here): continue
			total+=1
			var landing:Vector2=here+Vector2.DOWN*Sim.cfg.pickup_distance
			var pickup_path=s.path_to(landing)
			check(not pickup_path.is_empty() and pickup_path[-1]==landing,"walk to pickup "+str(key))
			var path:PackedVector2Array=s.path_to(here)
			check(not path.is_empty() and path[-1]==here,"map destination "+str(key))
			check(s.path_minutes(path,s.pos)>0,"nonzero travel")
			for i in 2:
				for face in 4:
					var back=Sim.new(deep)
					back.site=i
					back.facing=face
					back.pos=here
					var way:PackedVector2Array=back.path_to(back.approach())
					check(not way.is_empty(),"return to "+str([i,face,key]))
		check(total==(11 if deep else 9),"distinct exploration ranges")
		for rock in Sim.cfg.rocks:
			if s.in_bounds(rock):
				check(s.path_to(Sim.cfg.camps[0],rock).size()>0,"can route from uneven ground")
		s.move(s.boundary*2)
		check(s.pos==s.boundary,"movement stays within route")
