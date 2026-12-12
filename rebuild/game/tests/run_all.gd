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

func _initialize():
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
	check(far.facts().fire==0,"fire outside sealed cave")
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
