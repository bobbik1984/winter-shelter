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
		s.kindle()
		check(s.fire_end==old_end+Sim.cfg.extra_log and s.pile.x==1,"extend fire")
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

func _initialize():
	thermal_checks()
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
	check(exposed.minute==sheltered.minute and exposed.facts().rate > sheltered.facts().rate,"windward costs more")
	var late = Sim.new()
	late.pass_day(Sim.cfg.deadline-late.minute)
	check(late.phase==Phase.REPORT and late.stage==0 and late.result=="未能完工","deadline")
	var clean = Sim.new()
	check(clean.stock[0]==8 and clean.probes.is_empty() and clean.site==-1,"reset")
	print("RIDGE checks=",checks," failures=",errors)
	quit(1 if errors else 0)
