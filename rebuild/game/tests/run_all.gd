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
		if s.fire_stir or not help: s.respond("rest")
		elif s.blocked: s.respond("clear")
		elif s.efforts==0: s.respond("warm")
		elif s.site==0 and s.pile.x and s.can_stoke_from_bed(): s.respond("wood")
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
		check(is_equal_approx(s.bed_c(),cold) and s.pile.x==2 and s.pile.z==0,"ignition does not heat bed air")
		check(s.outside_rate("kindle")>s.outside_rate("bask"),"fuel handling is not basking")
		var before:float=s.warmth
		s.prepare("bask")
		check(s.warmth>before,"outside rewarming")
		var locked_at:int=s.minute
		s.kindle()
		check(s.minute==locked_at and s.pile.x==2,"no stacking wood on a hot fire")
		s.pass_day(s.flame()-Sim.cfg.low_fire_minutes)
		var old_heat:float=s.heat
		var old_end:int=s.fire_end
		var span:int=s.burn_span()
		s.kindle()
		check(s.fire_end==old_end+span and s.pile.x==1,"extend fire")
		check(s.heat>old_heat if i==0 else s.heat==0 and old_heat==0,"stoking requires an open path")
		print("HEAT ",i," air=",cold," steady=",old_heat," stoked=",s.heat)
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
		check(s.flame()==0 and s.power(s.minute)>0 and (residual>0 if i==0 else residual==0),"embers obey occlusion")
		s.pass_day(Sim.cfg.ember_minutes)
		check(s.power(s.minute)==0 and s.heat==0,"embers cool")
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
		check(report.contains("%.2f" % s.depth(s.pos)) and s.measured(s.pos),"survey at feet")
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
		print("SITES ",deep," ",s.probes," slope=",s.slope(Sim.cfg.camps[1]))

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

func weather_and_day2_checks():
	# 1. Three weather templates: 0=blizzard baseline, 1=clear frigid (-26C, calm, no vent clog), 2=shifting wind.
	for wid in 3:
		var s=Sim.new(false,wid,Sim.cfg.map_seed,Vector2.LEFT)
		check(s.weather_id==wid and s.weather_name()==Sim.cfg.weather_names[wid],"weather template "+str(wid))
		check(not s.weather_brief().is_empty() and not s.wind_brief().is_empty(),"weather/wind labels present "+str(wid))
	var blizzard=Sim.new(false,0)
	var frigid=Sim.new(false,1)
	var shift=Sim.new(false,2)
	check(frigid.cold_extra()>blizzard.cold_extra() and frigid.wind_scale()<blizzard.wind_scale(),"frigid is colder and calmer")
	check(not frigid.has_vent_clog() and blizzard.has_vent_clog() and shift.has_vent_clog(),"vent clog rule per weather")
	# Verify clear frigid raised cave does NOT clog vent at snow_event while baseline blizzard DOES.
	for wid in [0,1]:
		var cave=Sim.new(false,wid)
		cave.site=1
		cave.stage=5
		cave.facing=1
		cave.padded=true
		cave.pos=cave.approach()
		cave.minute=Sim.cfg.snow_event-15
		cave.prepare("bed")
		cave.sleep()
		cave.advance(40)
		if wid==1: check(not cave.blocked and not cave.vent_due,"clear frigid night has zero snowfall vent clog")
		else: check(cave.blocked and cave.vent_due,"blizzard clogs cave vent")
	# 2. Shifting wind: rotates 90 deg at wind_shift_minute, updates exposure & matches bedtime forecast across 02:00.
	var sw=Sim.new(false,2,Sim.cfg.map_seed,Vector2.LEFT)
	check(sw.active_wind(Sim.cfg.wind_shift_minute-1)==Vector2.LEFT,"pre-shift west wind")
	check(sw.active_wind(Sim.cfg.wind_shift_minute)==Vector2.UP,"post-shift north wind")
	sw.site=0
	sw.stage=5
	sw.facing=2 # North-facing doorway: crosswind before shift, direct headwind after 02:00!
	sw.pos=sw.approach()
	sw.minute=Sim.cfg.wind_shift_minute-45
	var exp_before:float=sw.exposure(Sim.cfg.wind_shift_minute-1)
	var exp_after:float=sw.exposure(Sim.cfg.wind_shift_minute)
	check(is_equal_approx(exp_before,0.5) and is_equal_approx(exp_after,1.0),"north door becomes direct headwind after west->north shift")
	# Full reserve can now last through a late shift. Check that case too.
	var rested=sw.copy_state()
	rested.prepare("bed")
	rested.sleep()
	rested.advance(2000)
	check(rested.forecast==-1 and rested.survived(),"short exposure at full reserve")
	sw.warmth=Sim.cfg.comfortable_at # a partially chilled traveller
	sw.prepare("bed")
	var predicted_wake:int=sw.forecast
	check(predicted_wake>0,"shifting wind headwind predicts cold wake")
	sw.sleep()
	sw.advance(Sim.cfg.dawn-sw.minute)
	check(sw.wind_shifted,"shift triggered during sleep")
	check(sw.events.any(func(e): return e.contains("风向转为北风")),"shift logged in event timeline")
	if sw.phase==Phase.WAKE:
		check(absi(sw.minute-predicted_wake)<=1,"bedtime forecast matches exact shifting-wind wake minute")
	# 3. Reproducible custom seeds, cardinal wind origins & copy_state isolation.
	var seeds:=[123456, 246810, 555777, 888999]
	var cardinals:=[Vector2.LEFT, Vector2.UP, Vector2.RIGHT, Vector2.DOWN]
	for idx in seeds.size():
		var a=Sim.new(false,2,seeds[idx],cardinals[idx])
		var b=Sim.new(false,2,seeds[idx],cardinals[idx])
		check(a.stock==b.stock and a.wind_origin==b.wind_origin and a.wind_after==b.wind_after,"reproducible seed "+str(seeds[idx]))
		check(absf(a.wind_origin.dot(a.wind_after))<0.01,"shifted wind is perpendicular "+str(idx))
		check(not Sim.wind_label_dir(cardinals[idx]).is_empty() and not Sim.wind_arrow_text(cardinals[idx]).is_empty(),"cardinal label "+str(idx))
		var cp=a.copy_state()
		check(cp.weather_id==a.weather_id and cp.seed_val==a.seed_val and cp.wind_origin==a.wind_origin and cp.wind_after==a.wind_after,"copy_state preserves weather and seed "+str(idx))
		for face in 4:
			a.site=0
			a.facing=face
			check(a.exposure()>=0.0 and a.exposure()<=1.0,"valid exposure "+str([idx,face]))
			check(a.exposure(Sim.cfg.wind_shift_minute)>=0.0 and a.exposure(Sim.cfg.wind_shift_minute)<=1.0,"valid post-shift exposure "+str([idx,face]))
			check(not a.wind_brief().is_empty(),"wind brief valid "+str([idx,face]))
	# Verify shifting wind forecast matches padded vs unpadded bed comparison across 02:00 shift.
	for wid in 3:
		var tsim=Sim.new(false,wid,Sim.cfg.map_seed,Vector2.LEFT)
		tsim.site=0
		tsim.stage=5
		tsim.facing=1
		tsim.pos=tsim.approach()
		tsim.pile=Vector3i(3,2,1)
		tsim.kindle()
		tsim.prepare("bed")
		check(tsim.pad_option,"pad option available for weather "+str(wid))
		var pf:int=tsim.pad_forecast
		tsim.pad_from_bed()
		check(tsim.forecast==pf and tsim.padded,"pad forecast matches actual for weather "+str(wid))
		check(tsim.bed_c()<20.0 and tsim.bed_c()>-40.0,"sane bed index for weather "+str(wid))
	# 4. Day-2 Storm Reinforcement Mode preserves built camp, remaining pile, felled snags & depleted stock.
	var d1=Sim.new(false,0)
	var camp:Vector2=Sim.cfg.camps[0]
	d1.move(camp)
	d1.survey()
	d1.preview()
	d1.facing=1
	d1.confirm()
	# Fell windbreak snag #9 on Day 1!
	d1.move(Sim.cfg.resources[9][0])
	d1.collect()
	check(not d1.standing(9),"snag 9 felled on day 1")
	var stock_after_d1:Array[int]=d1.stock.duplicate()
	d1.move(camp)
	d1.pile=Vector3i(5,2,2)
	for st in 5: d1.build()
	check(d1.stage==5,"built trench on day 1")
	d1.prepare("pad")
	d1.kindle()
	d1.prepare("dry")
	d1.prepare("bed")
	d1.sleep()
	d1.advance(Sim.cfg.dawn-d1.minute)
	check(d1.survived(),"survived night 1 cleanly")
	var pile_end_d1:Vector3i=d1.pile
	var anchor_d1:Vector2=d1.center()
	var wind_d1_felled:float=d1.local_wind(camp)
	d1.start_day2()
	check(d1.day_num==2 and d1.phase==Phase.FIELD and d1.minute==Sim.cfg.start,"entered day 2 morning")
	check(d1.site==0 and d1.stage==5 and d1.padded and d1.center()==anchor_d1,"day 2 preserves built shelter and padding")
	check(d1.pile==pile_end_d1 and d1.stock==stock_after_d1 and not d1.standing(9),"day 2 preserves pile, depleted stock, and felled windbreak snag")
	check(is_equal_approx(d1.local_wind(camp),wind_d1_felled),"felled windbreak consequence carries into day 2")
	check(d1.weather_id==2 and d1.cold_extra()>0 and d1.wind_scale()>1.0,"day 2 escalates to shifting blizzard")
	check(d1.fire_end==0 and d1.heat==0.0 and d1.journey.size()==1,"day 2 resets overnight fire and starts fresh journey")
	var d2_cp=d1.copy_state()
	check(d2_cp.day_num==2 and d2_cp.weather_id==2,"copy_state preserves day 2 escalation")
	# Survive Day 2 by reinforcing & stoking.
	d1.pile+=Vector3i(4,1,2)
	d1.kindle()
	d1.prepare("bed")
	d1.sleep()
	for step in 12:
		d1.advance(2000)
		if d1.phase==Phase.REPORT: break
		if d1.blocked: d1.respond("clear")
		elif d1.pile.x>0 and d1.fire_end: d1.respond("wood")
		else: d1.respond("warm")
	check(d1.survived() and d1.day_num==2 and d1.wind_shifted,"survived escalated day 2 shifting storm")

func snow_checks():
	var s=Sim.new()
	var h=s.surface_history
	var p:=Vector2(-0.035,0.02)
	h.walk(p,Vector2.RIGHT,0)
	var once:float=h.sample(p).x
	check(once>0 and h.tiles.size()==4,"single foot crosses negative tile boundary")
	h.walk(p,Vector2.RIGHT,0)
	check(h.sample(p).x==once,"standing does not deepen snow")
	for j in 3:
		h.walk(p+Vector2.RIGHT,Vector2.RIGHT,1)
		h.walk(p,Vector2.LEFT,1)
	check(h.sample(p).x>once*3,"return trips compact a continuous lane")
	var other=Sim.new()
	check(other.surface_history.tiles.is_empty(),"new run clears snow tiles")
	s.pack=Vector3i(3,0,1)
	s.trail_action(false)
	var pit:Vector2=s.nearest_fire()
	check(pit.is_finite(),"lit wild fire")
	if not pit.is_finite(): return
	h.sync(s)
	var early:float=h.sample(pit).z
	s.pass_day(90,"bask")
	h.sync(s)
	check(early>0 and h.sample(pit).z>early and h.sample(pit+Vector2(1.5,0)).z==0,"bounded wild melt grows with burn time")
	var edge:float=h.sample(pit+Vector2(0.6,0)).z
	check(edge>0,"melt extends beyond fire ring")
	s.minute=s.trail_fires[pit]+1
	h.sync(s)
	s.snowfall+=0.14
	h.sync(s)
	check(h.sample(pit+Vector2(0.6,0)).z<edge,"expired pit receives new snow")
	s.start_day2()
	check(s.surface_history==h and h.sample(p).x>0 and h.sample(p).x<1 and s.trail_fires.is_empty(),"snow fades across nights but old lane remains")
	var clear=Sim.new(false,1)
	clear.pass_day(60,"")
	check(clear.snowfall==0 and s.snowfall>0,"clear weather does not bury tracks")
	for site in 2:
		var c=Sim.new()
		c.move(Sim.cfg.camps[site])
		c.survey()
		c.preview()
		c.confirm()
		c.pile=Vector3i(8,3,2)
		check(c.can_excavate() and c.cut_fraction()==0 and c.cut_fraction(0.45)>0,"progressive paid cut "+str(site))
		var first:float=c.cut_fraction(1)
		c.build()
		check(c.cut_fraction()==first,"no floor pop on stage completion")
		for step in 4: c.build()
		check(c.cut_fraction()==1.0 and not c.can_excavate(),"floor matches measured depth")
		c.kindle()
		c.surface_history.sync(c)
		var hot:float=c.surface_history.sample(c.hearth()).z
		c.pass_day(100,"bask")
		c.surface_history.sync(c)
		check(hot>0 and c.surface_history.sample(c.hearth()).z>hot,"camp pit heat history")

func work_checks():
	for i in 2:
		var s=Sim.new()
		s.move(Sim.cfg.camps[i])
		s.survey()
		s.preview()
		s.confirm()
		s.pile=Vector3i(4,3,1)
		s.stamina=Sim.cfg.tired_at+1.0
		var plan:Dictionary=s.work_plan()
		var start:int=s.minute
		var needed:Vector3i=s.remaining()
		var copy=s.copy_state()
		for j in 5: copy.build()
		check(copy.minute==start+plan.minutes,"estimate includes upcoming fatigue")
		for j in 5:
			var old_stock:Vector3i=s.pile
			var price:Vector3i=s.cost_at(j)
			s.work_minute()
			var span:int=s.work_span
			check(s.stage==j and s.step_progress()>0 and s.step_progress()<1,"partial progress")
			check(s.pile==old_stock-price and s.cost_at(j)==Vector3i.ZERO,"stage paid once")
			check(s.work_plan().minutes==copy.minute-s.minute,"remaining ETA includes paid part")
			var paused=s.copy_state()
			check(paused.step_progress()==s.step_progress() and paused.remaining()==s.remaining(),"paused state retained")
			for k in range(1,span): s.work_minute()
			check(s.pile==old_stock-price and s.stage==j+1,"resume no double charge")
		check(s.pile==Vector3i(4,3,1)-needed and s.finished==copy.finished and s.wet==copy.wet and s.warmth==copy.warmth,"same state with or without interruption")

func basin_checks():
	var fixed=Sim.new()
	for n in 12:
		var seed_id:=180028+n*1337
		var s=Sim.new(n%2==0,0,seed_id)
		var data=s.region_data
		var twin=Sim.new(s.deep,0,seed_id)
		check(data.camps==twin.region_data.camps and data.rocks==twin.region_data.rocks and data.resources==twin.region_data.resources,"same seed same landmarks")
		check(s.stands()==twin.stands() and s.stands()!=fixed.stands(),"seed changes tree clusters")
		for tree in s.stands():
			if not s.outside_core(tree):
				check(s.nearby_stands(tree).has(tree),"visible inner trunk indexed")
				check(not Sim.SitePlan.clear(s,tree,0.0),"cannot build through a visible trunk")
				break
		check(s.elevation(Vector2(47,30))!=fixed.elevation(Vector2(47,30)),"seed changes relief")
		check(data.resources[11][0].x*data.resources[13][0].x<0 and data.resources[11][0].x*s.basin.mirror<0,"groves keep compass direction")
		for i in data.groves:
			var p:Vector2=data.resources[i][0]
			check(s.in_bounds(p)==(s.deep or i not in [17,18]),"valley-specific resource "+str(i))
			if not s.in_bounds(p): continue
			var to:=p+Vector2.DOWN*Sim.cfg.pickup_distance
			check(not s.path_to(to).is_empty(),"unreachable grove "+str([seed_id,i,to]))
		for i in 2:
			var point:Vector2=data.camps[i]
			check(not s.path_to(point).is_empty(),"seeded camp reachable")
			s.pos=point
			s.survey()
			s.layout(i)
			var valid:=false
			for face in 4:
				if not s.layout_error and s.fire_space: valid=true
				s.turn()
			check(valid,"no usable door "+str([seed_id,i,s.layout_error]))
			s.cancel()
		var pockets:=0
		for bank in s.basin.pockets:
			if not s.in_bounds(bank): continue
			pockets+=1
			check(s.depth(bank)>Sim.cfg.high_min_depth and not s.path_to(bank).is_empty(),"walkable snow bank")
			var found:=Vector3i.ZERO
			for k in s.stock.size():
				var item:Array=data.resources[k]
				if bank.distance_to(item[0])<Sim.cfg.bank_radius.y: found[item[1]]+=s.stock[k]
			check(found.x>=4 and found.y>=2 and found.z>=1,"regional camp supplies "+str([s.seed_val,bank,found]))
		check(pockets>=(8 if s.deep else 4),"usable remote pockets")
		var trial=s.copy_state()
		check(trial.basin==s.basin and trial.surface_history!=s.surface_history,"forecast shares only immutable geography")
		s.start_day2()
		check(s.region_data.resources==data.resources and s.basin==trial.basin,"same forest second night")
	check(fixed.region_data.camps[0]==Vector2(-5,0) and fixed.region_data.resources[11][0]==Vector2(-16,1),"no mutation of practice map")

func energy_checks():
	# Same daylight and local weather for comparisons, independent of route cost.
	for kind in 4:
		var s=Sim.new()
		s.site=kind
		s.anchor=[Sim.cfg.camps[0],Sim.cfg.camps[1],Vector2(-6.5,1.5),Sim.cfg.log_sites[1]][kind]
		s.facing=Sim.cfg.log_faces[1] if kind==3 else 1
		s.stage=5
		s.pos=s.approach()
		s.footing=s.dig()
		s.pile=Vector3i(4,2,1)
		s.minute=Sim.cfg.sunset
		var plain=s.facts()
		s.padded=true
		var thick=s.facts()
		check(thick.losses.y>0 and thick.rate<plain.rate and thick.air==plain.air,"resistance independent of air "+str(kind))
		check(s.losses(s.minute,600).y>thick.losses.y,"compression "+str(kind))
		s.wet=0.6
		check(s.facts().losses.y>thick.losses.y and s.facts().rate>thick.rate,"wet contact "+str(kind))
		s.wet=0.0
		var dry=s.copy_state()
		check(dry.padded and dry.facts().losses==thick.losses,"copy mat")
		s.fire_end=s.minute+Sim.cfg.fire_minutes
		s.hot_until=0
		var lit=s.facts()
		check(lit.air==thick.air and is_equal_approx(lit.rate+lit.fire,thick.rate),"radiation goes to body")
		if kind==1:
			check(lit.fire==0 and lit.losses.w==0 and s.sill()>0,"cave above layer, tunnel blocks fire")
			dry.prepare("bed")
			dry.sleep()
			dry.advance(2000)
			check(dry.blocked and dry.wakes==0,"independent vent wake")
			dry.respond("rest")
			check(dry.phase==Phase.WAKE and dry.blocked,"cannot skip blocked vent")
			dry.respond("clear")
			dry.advance(2000)
			check(dry.survived() and not dry.wakes and dry.saved_heat==0,"quiet dry fireless cave")
		else:
			check(lit.fire>0 and s.target_heat(s.fire_end)<lit.fire and s.target_heat(s.fire_end+Sim.cfg.ember_minutes)==0,"ember decay")
			s.shielded=true
			check(s.heat<lit.fire,"windbreak screens part of fire")
			s.shielded=false
			s.fire_side=10
			check(s.heat<lit.fire,"offset loses aperture")
			s.fire_side=1
		if kind==0:
			var low=s.sill()
			s.footing*=0.5
			check(is_equal_approx(s.sill(),low),"excavating both planes cannot raise bed")
			s.footing=dry.footing
			s.prepare("bed")
			var arrival:int=s.minute
			var stock:Vector3i=s.pile
			var forecast:int=s.lift_forecast
			s.lift_from_bed()
			s.lift_from_bed()
			check(s.raised and not s.lift_option and s.pile==stock and s.minute==arrival+Sim.cfg.bench_minutes,"one raise charge")
			check(s.sill()>low and s.facts().losses.w<lit.losses.w and s.forecast==forecast,"low layer and quoted forecast")
			check(s.copy_state().raised and not dry.raised,"independent forecast copy")
		else:
			s.prepare("lift")
			check(not s.raised,"no artificial raised floor")
		print("BUDGET ",Sim.NAMES[kind]," air=",snappedf(lit.air,0.01)," thin=",snappedf(plain.rate,0.01)," thick=",snappedf(thick.rate,0.01)," incident=",snappedf(lit.fire,0.01)," net_loss=",snappedf(lit.rate,0.01))
	# Replay both wind directions, with and without a fresh layer of bedding.
	for weather in 3:
		for face in [1,3]:
			for improved in [false,true]:
				var s=Sim.new(false,weather)
				s.site=0
				s.anchor=Sim.cfg.camps[0]
				s.facing=face
				s.stage=5
				s.footing=s.dig()
				s.pos=s.approach()
				s.pile=Vector3i(4,1,1)
				s.minute=Sim.cfg.sunset
				s.wet=0.25
				s.kindle()
				s.prepare("bed")
				if improved: s.pad_from_bed()
				var forecast:int=s.forecast
				s.sleep()
				s.advance(2000)
				if s.fire_stir:
					s.respond("rest")
					s.advance(2000)
				check((s.phase==Phase.REPORT and forecast==-1) or (s.phase==Phase.WAKE and s.minute==forecast),"minute agreement "+str([weather,face,improved]))

func fire_checks():
	var previous:float=Sim.cfg.blaze_power
	var smooth:=true
	for elapsed in range(Sim.cfg.fire_minutes+Sim.cfg.ember_minutes+1):
		var current:=Sim.burn_curve(Sim.cfg.fire_minutes-elapsed,Sim.cfg.blaze_minutes-elapsed)
		if current>previous or current<0.0: smooth=false
		previous=current
	check(smooth and previous==0,"continuous burn fades to zero")
	var s=Sim.new()
	s.site=0
	s.anchor=Sim.cfg.camps[0]
	s.facing=1
	s.stage=5
	s.footing=s.dig()
	s.pos=s.approach()
	s.pile=Vector3i(4,0,1)
	s.minute=Sim.cfg.sunset
	s.wet=0.25
	s.kindle()
	var until:int=s.fire_end
	var original:int=s.minute
	s.pack.x=1
	s.kindle()
	check(s.pack.x==1 and s.pile.x==2 and s.minute==original and s.fire_end==until,"locked attempt cannot unload or burn time")
	s.pack.x=0
	var field=s.copy_state()
	field.pass_day(field.flame()-Sim.cfg.low_fire_minutes-1)
	field.kindle()
	check(field.pile.x==2 and field.fire_end==until,"one minute too soon")
	field.pass_day(1)
	field.kindle()
	field.kindle()
	check(field.pile.x==1 and field.fire_end>until,"one log at boundary, no repeat")
	s.prepare("bed")
	var cold:int=s.forecast
	var stir:int=s.fire_pause_at()
	check(stir==until-Sim.cfg.low_fire_minutes and cold>stir,"expected fire watch")
	s.pile.x=0
	check(s.fire_pause_at()<0,"no reserve no watch")
	s.pile.x=2
	s.site=1
	check(s.fire_pause_at()<0,"tunnel blocks watch")
	s.site=0
	s.forecast=-1
	check(s.fire_pause_at()<0,"quiet if warm until dawn")
	s.forecast=cold
	var clock_before:int=s.next_wake
	s.sleep()
	s.advance(2000)
	check(s.phase==Phase.WAKE and s.fire_stir and s.minute==stir and s.wakes==0 and s.first_cold.is_empty(),"pause is not cold")
	var improved:int=s.stoke_forecast
	s.respond("wood")
	check(s.minute==stir+Sim.cfg.ignition_minutes and s.pile.x==1 and s.forecast==improved and (improved>cold or improved<0),"stoke preview and actual cost")
	s.advance(2000)
	check(s.fire_stir and s.wakes==0 and s.first_cold.is_empty(),"new load can fade again")
	var before:int=s.minute
	s.respond("rest")
	check(s.minute==before and s.next_wake==clock_before and s.pile.x==1,"declining is free and does not defer cold")
	s.advance(2000)
	check(s.wakes==1 and s.minute==improved and not s.fire_stir and s.first_cold.minute==s.minute,"cold wake preserved")
	print("FIRE initial=",Sim.clock(cold)," stoke=",Sim.clock(stir)," cold=",Sim.clock(s.minute))

func _initialize():
	fire_checks()
	energy_checks()
	basin_checks()
	work_checks()
	snow_checks()
	weather_and_day2_checks()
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
	check(far.facts().fire==0 and far.flame()>0,"low snow tunnel blocks direct fire")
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
		check(trip.trail_fires[fire]==until and trip.pack.x==1,"trail fire cannot stack")
		trip.pass_day(until-trip.minute-Sim.cfg.low_fire_minutes)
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
		check(s.boundary.x>=s.local_extent().x*5 and s.boundary.y>=s.local_extent().y*5,"outer routes reach five local maps across")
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
