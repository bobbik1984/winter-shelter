extends Node3D
const Sim = preload("res://episode.gd")
const cfg = Sim.cfg
const Phase = Sim.Phase
const Lesson=preload("res://lesson.gd")
const Valley = preload("res://valley.gd")
const Hud = preload("res://hud.gd")
var s = Sim.new()
var valley = Valley.new()
var hud = Hud.new()
var direction := Vector2.ZERO
var target := Vector2.INF
var trail:=PackedVector2Array()
var plan:=PackedVector2Array()
var navigating:=false
var arrival:=0
var route_risk:=false
var home_time:=-1.0
var choice:=""
var waypoint:=Vector2.INF
var night_touch:=-1
var map_open:=false
var wide:=false

func map_extent() -> Vector2:
	return s.boundary if wide else s.local_extent()

func clear_route():
	waypoint=Vector2.INF
	choice=""
	plan.clear()
	home_time=-1
	route_risk=false
	hud.queue_redraw()

var stats:=false
var unlocked:=false
var lesson:=false
var offer_lesson:=true
var shuffle_forest:=true
var weather_id := 0
var seed_val:int = cfg.map_seed
var wind_origin:Vector2 = cfg.wind_from
var milestones:Dictionary = {}
const MILESTONE_LABELS := {
	"lee_zero_wake": "背风零冷醒",
	"reflector_heat": "反射墙回热",
	"clear_cold": "晴冷夜生还",
	"wind_shift": "转向风生还",
	"day2_hold": "两晚留守",
	"deep_valley": "深谷生还",
}

func can_practice() -> bool:
	return not lesson and not task and s.phase==Phase.FIELD and s.day_num==1 and s.site<0 and s.minute==cfg.start

func remember_lesson():
	var file:=ConfigFile.new()
	file.load(record_file)
	file.set_value("ridge","lesson_seen",true)
	if file.save(record_file)!=OK: tell("教学进度保存失败")

var stick := -1
var stick_start := Vector2.ZERO
var stick_axis := Vector2.ZERO
var drag := -1
var drag_start := Vector2.ZERO
var dragged := false
var zoom_drag := false
var task := ""
var fast_work:=false
var left := 0.0
var task_span := 0.0
var night_fraction := 0.0
var muted := false
var sounds:=preload("res://foley.gd").new()
var step_at:=0.0
var paused := false
var previous := {}
var saved := false
var record_file := "user://ridge.cfg"
var details := false
var return_outside:=false
var return_manual:=false
var page := 0
var journal_events:=false
var cursor:=-1
var event_index:=-1
var scrub_touch:=-1
var slow := 0.0
var message := ""
var message_time := 0.0

func _ready():
	var file:=ConfigFile.new()
	if file.load(record_file)==OK:
		unlocked=file.get_value("ridge","deep",false)
		for k in MILESTONE_LABELS:
			if file.get_value("milestones",k,false): milestones[k]=true
	lesson=offer_lesson and Lesson.offer(file)
	add_child(sounds)
	if shuffle_forest and not lesson:
		seed_val=fresh_seed()
		s=Sim.new(false,weather_id,seed_val,wind_origin)
	add_child(valley)
	valley.prepare(s)
	var canvas := CanvasLayer.new()
	add_child(canvas)
	canvas.add_child(hud)
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.game = self
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	valley.update(s,0,Vector2.ZERO,"")
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(),true)

func fresh_seed() -> int:
	var next:=randi_range(100000,999999)
	while next in [seed_val,cfg.map_seed]: next=randi_range(100000,999999)
	return next

func load_region():
	# Only a different landscape needs a new mesh, atlas and occlusion bake.
	if valley.region.seed_val==s.seed_val:
		valley.region=s
		return
	var old=valley
	valley=Valley.new()
	remove_child(old)
	old.queue_free()
	hud.charts.clear()
	add_child(valley)
	valley.prepare(s)

func tell(text:String):
	message = text
	message_time = 2.7 if text else 0.0

var risk_key:=""
var risk_text:=""
var gust_warning:=false
var calmer:=0.0
func warning() -> String:
	var walking:=direction!=Vector2.ZERO
	var wind:float=s.gust_at(s.pos,s.minute)
	var rate:float=s.outside_rate("walk" if walking else ("work" if task=="build" else task))
	if wind>=cfg.gale:
		gust_warning=true
		calmer=0
	elif gust_warning and s.local_wind(s.pos)<=cfg.lee_clear and wind<cfg.gale:
		calmer=2.0
		gust_warning=false
	if rate<0: return "正在回暖" if s.warmth<=cfg.wake_at else ""
	if s.warmth<=cfg.critical: return "极冷 · 立即取暖"
	if not walking and not task and s.warmth<=cfg.wake_at:
		var key:=str([s.minute,s.pos,s.stage,s.warmth,s.wet,s.pack,s.pile])
		if key!=risk_key:
			risk_key=key
			risk_text=""
			var act:=context()
			if act=="build" and s.danger_after(s.duration(s.minute,s.stage),"work"): risk_text="施工会进入极冷 · 先回暖"
			elif act=="collect" and s.danger_after(s.harvest_time(s.resource()),"collect"): risk_text="采集会进入极冷 · 先回暖"
			elif s.site>=0 and not s.at_camp():
				var path:PackedVector2Array=s.path_to(s.approach())
				if path.size() and s.danger_after(0,"walk",path): risk_text="返营途中会极冷 · 先取暖"
		if risk_text: return risk_text
	if calmer>0: return "已背风 · 仍在失温" if rate>=cfg.rapid_loss else "已背风 · 降温减缓"
	if rate>=cfg.rapid_loss: return "快速失温 · 尽快避风取暖" if s.warmth<=cfg.cool_at else "降温加快 · 寻找背风处"
	if wind>=cfg.gale: return "强阵风 · 留意体感"
	for front in cfg.fronts:
		if s.minute<front.x and s.minute+cfg.alert_span>=front.x:
			return "风将增强 · 留意体感" if s.at_camp() else "风将增强 · 留好返程时间"
	return ""

func context() -> String:
	if s.phase != Phase.FIELD: return ""
	if s.stage==5 and s.near_fire() and s.pos.distance_to(s.approach())<cfg.range_m:
		return "unload" if s.pack!=Vector3i.ZERO else "bed"
	var i:int = s.resource()
	var nearby:int = s.nearby()
	var location:Vector2 = s.approach() if s.site>=0 else s.region_data.camps[nearby]
	if i>=0 and (nearby<0 or s.pos.distance_to(s.region_data.resources[i][0]) < s.pos.distance_to(location)):
		return "collect"
	if nearby < 0: return "survey"
	if s.site < 0: return "preview" if s.site_issue(nearby).is_empty() else "survey"
	if s.site != s.nearby(): return "survey"
	if s.pack != Vector3i.ZERO: return "unload"
	return "build" if s.stage<5 else "bed"

func chart_points() -> Dictionary:
	var points:={}
	if waypoint.is_finite(): points["point"]=[waypoint,"自选落点",-2]
	for i in ([s.site] if s.site>=0 else [0,1]):
		var at:Vector2=s.approach() if s.site==i else s.region_data.camps[i]
		if not wide and s.outside_core(at): continue
		points["camp"+str(i)]=[at,Sim.NAMES[i] if s.site==i else Sim.LOCATIONS[i],-1]
	for index in s.region_data.groves:
		if s.in_bounds(s.region_data.resources[index][0]) and wide==s.outside_core(s.region_data.resources[index][0]):
			points["grove"+str(index)]=[s.region_data.resources[index][0],s.region_data.groves[index],index]
	return points

func choose(id:String):
	if id!="point": waypoint=Vector2.INF
	choice=id
	hud.queue_redraw()
	var place:Array=chart_points()[id]
	var dest:Vector2=place[0]
	if place[2]>=0:
		dest+=Vector2.DOWN*cfg.pickup_distance
	plan=s.path_to(dest)
	route_risk=not plan.is_empty() and s.danger_after(0,"walk",plan)
	home_time=-1
	if s.site>=0 and place[2]!=-1:
		var home:PackedVector2Array=s.path_to(s.approach(),dest)
		if not home.is_empty(): home_time=s.path_cost(home,dest)

func depart(points:PackedVector2Array):
	reset_input()
	map_open=false
	if points.is_empty():
		tell("路被挡住了，换个落脚点")
		return
	navigating=true
	arrival=s.minute+s.path_minutes(points,s.pos)
	trail=points.duplicate()
	target=trail[0]
	trail.remove_at(0)
	message_time=0

func activate(id:String):
	if id=="guide_pin": id="guide_walk"
	if paused and ((id=="practice" and can_practice()) or (id=="restart_lesson" and lesson)):
		lesson=true
		retry(false,true)
		return
	if id=="forest" and lesson and (paused or s.phase==Phase.REPORT or s.minute==cfg.start):
		lesson=false
		retry(false,true)
		remember_lesson()
		return
	if task=="build" and not paused and not map_open and not stats:
		if id=="stop":
			task=""
			tell("已停工  ·  进度已保留")
			return
		if id=="speed":
			fast_work=not fast_work
			return
	if id=="lens" and not details and not paused and valley.inside and s.phase!=Phase.REPORT:
		night_touch=-1
		valley.switch_lens()
		valley.update(s,0,Vector2.ZERO,"")
		hud.queue_redraw()
		return
	if lesson and not paused and not stats and not map_open and id not in ["pause","mute","status","back","stop","details"]:
		var tip:=Lesson.guide(s)
		if tip:
			if task or navigating or id!=tip.id: return
			if id=="guide_walk":
				depart(s.path_to(tip.point))
				return
	if paused and can_practice() and id in ["weather","reseed","reset_seed"]:
		if id=="weather":
			weather_id=(weather_id+1)%cfg.weather_names.size()
		elif id=="reseed":
			seed_val=fresh_seed()
			var dirs:Array[Vector2]=[Vector2.LEFT,Vector2.UP,Vector2.RIGHT,Vector2.DOWN]
			wind_origin=dirs[seed_val%4]
		elif id=="reset_seed":
			weather_id=0
			seed_val=cfg.map_seed
			wind_origin=cfg.wind_from
		s=Sim.new(s.deep,weather_id,seed_val,wind_origin)
		previous.clear()
		reset_input()
		load_region()
		valley.update(s,0,Vector2.ZERO,"")
		tell(s.weather_brief()+"  ·  种子 #"+str(seed_val))
		return
	if not lesson and id=="day2" and s.phase==Phase.REPORT and s.survived() and s.day_num==1:
		start_day2_run()
		return
	if not lesson and id=="switch" and not map_open and not stats and unlocked and (s.phase==Phase.REPORT or (paused and can_practice())):
		paused=false
		retry(true)
		return
	if map_open or stats:
		if id in ["close","pause","map","status"]:
			map_open=false
			stats=false
		elif map_open and id=="zoommap":
			wide=not wide
			clear_route()
		elif map_open and id in chart_points(): choose(id)
		elif map_open and id=="go" and choice: depart(plan)
		return
	if s.phase==Phase.FIELD and not task and not paused:
		if id in ["map","status","stop","home"]:
			reset_input()
			if id=="status": stats=true
			if id=="map":
				map_open=true
				wide=s.outside_core(s.pos)
				clear_route()
			if id=="home" and s.site>=0: depart(s.path_to(s.approach()))
			return
	if id=="mute":
		muted = not muted
		sounds.silence(muted)
		# The master bus stays muted even when entering a shelter replaces the wind stream.
		AudioServer.set_bus_mute(0,muted)
		return
	if id=="pause":
		night_touch=-1
		paused = not paused
		reset_input()
		return
	if paused or task or id.is_empty(): return
	if id=="up" and s.phase not in [Phase.SLEEP,Phase.WAKE]: return
	if id=="page" and s.phase==Phase.REPORT and s.events.size()>10:
		page=(page+1)%ceili(s.events.size()/10.0)
		return
	if id.begins_with("event_") and s.phase==Phase.REPORT and details and journal_events:
		event_index=int(id.trim_prefix("event_"))
		cursor=s.event_minutes[event_index]-cfg.start
		journal_events=false
		return
	if id=="events" and s.phase==Phase.REPORT and details:
		journal_events=not journal_events
		scrub_touch=-1
		return
	if id=="details":
		if valley.inside and s.phase!=Phase.REPORT:
			night_touch=-1
			if not details:
				return_outside=valley.exterior
				return_manual=valley.manual_lens
				if valley.exterior: valley.switch_lens()
			else:
				if return_outside: valley.switch_lens()
				valley.manual_lens=return_manual
			valley.update(s,0,Vector2.ZERO,"")
		page=0
		cursor=-1
		event_index=-1
		journal_events=false
		scrub_touch=-1
		details = not details
		return
	if id=="fresh" and not lesson and s.phase==Phase.REPORT:
		seed_val=fresh_seed()
		saved=false
		previous.clear()
		retry()
		tell("新地形  ·  "+s.weather_brief()+"  #"+str(seed_val))
		return
	if id=="retry" and s.phase==Phase.REPORT:
		retry()
		return
	if id=="back":
		layout_touch=-1
		if s.phase == Phase.PREVIEW: s.cancel()
		elif s.phase == Phase.BED: s.phase = Phase.FIELD
		details = false
		valley.update(s,0,Vector2.ZERO,"")
		return
	message_time = 0
	reset_input()
	match s.phase:
		Phase.FIELD:
			if id in ["collect","build","survey","bask","dry","shield","wall","watch"]:
				task = id
				if id=="build":
					var block:String=s.work_block()
					if block:
						task=""
						tell(block)
					fast_work=false
					return
				task_span=cfg.gather_seconds
				if id=="collect":
					var i:int=s.resource()
					if i<0 or s.pack.x+s.pack.y+s.pack.z>=cfg.capacity:
						task=""
						tell("背包满了，先回营地卸料")
						return
					if s.chopping(i): task_span=cfg.fell_seconds if s.standing(i) else cfg.chop_seconds
				left=task_span
			elif id=="preview":
				if s.preview(): s.layout(maxi(s.nearby(),0))
			elif id=="place": s.layout(maxi(s.nearby(),0))
			elif id=="unload":
				s.unload()
				sounds.cue("brush")
				tell("材料已放在营地")
			elif id in ["fire","trailfire"] and direction==Vector2.ZERO:
				var prior:int=s.minute
				var msg:String=s.kindle()
				tell(msg)
				if s.minute>prior:
					sounds.cue("spark")
					valley.burst(s.hearth() if s.at_camp() else s.pos,"spark")
			elif id=="trailrest":
				tell(s.trail_action(true))
				sounds.cue("warm")
				valley.burst(s.pos,"spark")
			else:
				tell(s.prepare(id))
				if id=="pad":
					sounds.cue("brush")
					valley.burst(s.center() if s.site>=0 else s.pos,"wood")
		Phase.PREVIEW:
			if id=="turn": s.turn()
			if id=="origin": s.set_layout(s.pos,s.site)
			if id=="probe": s.survey()
			if id.begins_with("kind"):
				if s.site==3: s.facing=0
				s.set_layout(s.anchor,int(id.right(1)))
			if id=="confirm":
				layout_touch=-1
				if not s.confirm(): return
				tell("已选址  ·  带回的材料自动卸到工地")
		Phase.BED:
			if id=="lift" and s.lift_option:
				s.lift_from_bed()
				valley.exit_rest()
				details=false
			elif id=="bed_pad" and s.pad_option:
				s.pad_from_bed()
				valley.exit_rest()
				details=false
			elif id=="sleep":
				s.sleep()
				slow=cfg.slow_seconds
				details = false
		Phase.SLEEP:
			if id=="up": s.get_up()
			details=false
		Phase.WAKE:
			var before:float = s.warmth
			var was_fire:bool=s.fire_stir
			s.respond(id)
			slow=cfg.slow_seconds
			if s.phase==Phase.SLEEP:
				match id:
					"warm": tell("起身活动  ·  保暖 +%d" % roundi(s.warmth-before))
					"clear": tell(Sim.Tx.t("clear"))
					"wood":
						sounds.cue("spark")
						valley.burst(s.hearth(),"spark")
						tell(Sim.Tx.t("fire_again") % s.pile.x if was_fire else Sim.Tx.t("result") % [s.warmth-before,s.heat_text(),s.pile.x])
			details = false
	valley.update(s,0,Vector2.ZERO,"")

func reset_input():
	if paused or s.phase!=Phase.REPORT: scrub_touch=-1
	navigating=false
	trail.clear()
	target = Vector2.INF
	stick = -1
	drag = -1
	stick_axis = Vector2.ZERO
	direction = Vector2.ZERO

func start_day2_run():
	paused=false
	map_open=false
	stats=false
	details=false
	saved=false
	layout_touch=-1
	task=""
	slow=0.0
	night_fraction=0.0
	step_at=0.0
	calmer=0.0
	gust_warning=false
	risk_key=""
	reset_input()
	s.start_day2()
	valley.seen=""
	valley.update(s,0,Vector2.ZERO,"")
	tell("第 2 日晨 · 留守旧营迎转向暴风雪")

func retry(switch_valley:=false,from_lesson:=false):
	paused=false
	map_open=false
	stats=false
	layout_touch=-1
	task=""
	slow=0.0
	message_time=0.0
	if from_lesson or lesson:
		weather_id=0
		seed_val=cfg.map_seed
		wind_origin=cfg.wind_from
	if from_lesson and not lesson and shuffle_forest: seed_val=fresh_seed()
	if switch_valley or from_lesson or lesson: previous={}
	elif saved:
		previous = {"site":s.site,"low":s.low,"wakes":s.wakes,"result":s.result,"stage":s.stage,
			"facing":s.facing,"pad":s.first_padded,"wet":s.wet,"finished":s.finished}
	s = Sim.new(false if from_lesson else (not s.deep if switch_valley else s.deep),weather_id,seed_val,wind_origin)
	load_region()
	saved = false
	step_at=0.0
	calmer=0.0
	gust_warning=false
	risk_key=""
	details = false
	night_fraction = 0.0
	reset_input()
	valley.reset_field_view()
	valley.seen=""
	valley.update(s,0,direction,"")
	if from_lesson or lesson: return
	if switch_valley: tell("深入山谷  ·  这次从南坡出发" if s.deep else "回到浅谷")
	else: tell("回到同一片山谷  ·  "+s.weather_brief())

func record():
	if saved: return
	saved = true
	if lesson:
		if s.survived():
			sounds.cue("ready")
			remember_lesson()
		return
	var record := ConfigFile.new()
	var path := record_file
	record.load(path)
	record.set_value("ridge","runs",int(record.get_value("ridge","runs",0))+1)
	if s.survived():
		sounds.cue("ready")
		unlocked=true
		record.set_value("ridge","deep",true)
		if s.rest_minutes>0 and s.wakes==0: milestones["lee_zero_wake"]=true
		if s.wall_minutes_hot>0: milestones["reflector_heat"]=true
		if s.weather_id==1: milestones["clear_cold"]=true
		if s.weather_id==2: milestones["wind_shift"]=true
		if s.day_num>=2: milestones["day2_hold"]=true
		if s.deep: milestones["deep_valley"]=true
		for k in milestones:
			record.set_value("milestones",k,true)
	if s.rest_minutes>0:
		var key:String = ("深谷" if s.deep else "")+Sim.NAMES[s.site]
		record.set_value("best",key,maxf(s.low,record.get_value("best",key,0.0)))
	if record.save(path)!=OK: tell("本机记录写入失败")

func _process(dt):
	# The map owns the entire viewport. Skip drawing the obscured 3D valley.
	if map_open and hud.relief.visible: return # Redraw only on selection, zoom or resize.
	if hud.relief.visible!=map_open:
		valley.visible=not map_open
		hud.relief.visible=map_open
	message_time -= dt
	calmer=maxf(0,calmer-dt)
	if not paused and not map_open and not stats:
		if s.phase==Phase.FIELD:
			var prior:int=s.minute
			field(dt)
			if prior<cfg.nightfall and s.minute>=cfg.nightfall:
				tell((message+"  ·  " if message_time>0 else "")+"入夜了，仍可行动，入睡由你决定")
		else: reset_input()
		if s.phase==Phase.SLEEP and not details:
			slow=maxf(0,slow-dt)
			var fading:bool=s.flame()>0 and s.flame()<=2*cfg.low_fire_minutes and s.view_factor()>0
			night_fraction += minf(dt,0.2)*(cfg.night_start_speed if slow>0 or fading else cfg.night_speed)
			var ticks := floori(night_fraction)
			night_fraction -= ticks
			s.advance(ticks)
		if s.phase==Phase.REPORT:
			if not saved: details=false
			record()
		valley.update(s,dt,direction,task)
	hud.queue_redraw()

func construct(dt:float):
	# Do not spend time in the background after a stalled or suspended frame.
	s.work_part+=minf(dt,0.2)*(cfg.work_speed.y if fast_work else cfg.work_speed.x)
	while s.work_part>=1.0:
		s.work_part-=1.0
		var prior:int=s.stage
		var warmth:float=s.warmth
		s.work_minute()
		if s.stage>prior:
			sounds.cue("ready" if s.stage==5 else ("wood" if s.timber_step(prior) else "dig"))
			valley.burst(s.center(),"wood" if s.timber_step(prior) else "snow")
		var halt:=""
		if s.phase!=Phase.FIELD: halt=s.result
		elif s.stage==5: halt="营地完工  ·  "+Sim.clock(s.minute)
		elif warmth>cfg.critical and s.warmth<=cfg.critical: halt="极冷，已停工  ·  先取暖"
		elif s.minute==cfg.sunset: halt="日落停工  ·  可点火或继续"
		elif s.stage!=prior: halt=s.work_block()
		if halt or s.phase!=Phase.FIELD:
			task=""
			s.work_part=0.0
			tell(halt)
			return

func field(dt:float):
	direction = Vector2.ZERO
	if task=="build":
		construct(dt)
		return
	if task:
		left -= dt
		if left <= 0:
			match task:
				"survey":
					tell(s.survey())
					sounds.cue("probe")
					valley.burst(s.pos,"snow")
				"collect":
					var idx:int=s.resource()
					var chop:bool=s.chopping(idx)
					var at_pt:Vector2=s.region_data.resources[idx][0] if idx>=0 else s.pos
					var falling:bool=idx>=0 and s.standing(idx)
					var before:int=s.stock[idx] if idx>=0 else 0
					tell(s.collect())
					if idx>=0 and s.stock[idx]<before:
						s.surface_history.stamp(at_pt,0.60,Vector3(0.55,0.14,0))
						if falling:
							var axis:Vector2=s.region_data.snags[idx].normalized()
							s.surface_history.stamp(at_pt+axis*1.7,1.82,Vector3(0.85,0.30,0),axis,0.22)
					sounds.cue("wood" if chop else "brush")
					valley.burst(at_pt,"wood" if chop else "snow")
				"bask","dry","shield","wall","watch":
					tell(s.prepare(task))
					sounds.cue("warm" if task in ["bask","dry","watch"] else "wood")
					valley.burst(s.hearth() if task in ["bask","dry","watch"] else s.center(),"spark" if task in ["bask","dry","watch"] else "wood")
			task = ""
		return
	var axis := Vector2(float(Input.is_key_pressed(KEY_D))-float(Input.is_key_pressed(KEY_A)),
			float(Input.is_key_pressed(KEY_S))-float(Input.is_key_pressed(KEY_W)))
	if stick>=0: axis = stick_axis
	if axis.length()>0.1:
		navigating=false
		trail.clear()
		target = Vector2.INF
		direction = axis.limit_length().rotated(-valley.yaw)
	elif target.is_finite():
		while s.pos.distance_to(target)<0.08 and not trail.is_empty():
			target=trail[0]
			trail.remove_at(0)
		if s.pos.distance_to(target)<0.08:
			target=Vector2.INF
			navigating=false
		else: direction = s.pos.direction_to(target)
	if Input.is_key_pressed(KEY_Q): valley.yaw += dt*1.8
	if Input.is_key_pressed(KEY_E): valley.yaw -= dt*1.8
	if direction != Vector2.ZERO:
		var step:float = minf(dt,0.1)*(cfg.outer_pace if s.outside_core(s.pos) else cfg.pace)
		if target.is_finite(): step=minf(step,s.pos.distance_to(target))
		var to:Vector2 = s.pos+direction*step
		if s.site>=0:
			var center:Vector2 = s.center()
			var radius:float = cfg.clearance[s.site]
			if to.distance_to(center)<radius:
				var normal := center.direction_to(s.pos)
				var tangent := normal.orthogonal()
				if direction.dot(tangent)<0: tangent = -tangent
				var stride := step if target.is_finite() else step * absf(direction.dot(tangent))
				to = center+(normal*radius+tangent*stride).normalized()*(radius+0.01)
		var prior:Vector2=s.pos
		var reserve:float=s.warmth
		s.move(to)
		if s.walked>=step_at and not prior.is_equal_approx(s.pos):
			sounds.cue("snow")
			step_at=s.walked+cfg.step_sound_distance
		if navigating and reserve>cfg.critical and s.warmth<=cfg.critical:
			reset_input()
			tell("极冷，已停下  ·  尽快回火边")
		if prior.is_equal_approx(s.pos):
			reset_input()
			tell("已到谷边，打开地图选路")
		var found:String=s.discover()
		if found:
			tell("发现  "+found)
			sounds.cue("ready")

func aim(p:Vector2):
	navigating=false
	var ray:Vector3 = valley.camera.project_ray_normal(p)
	var origin:Vector3 = valley.camera.project_ray_origin(p)
	if ray.y>=-0.01: return
	var point := origin
	for i in 6: point = origin+ray*((s.elevation(Vector2(point.x,point.z))-origin.y)/ray.y)
	trail.clear()
	target = Vector2(point.x,point.z).clamp(-s.boundary,s.boundary)
	for entry in hud.landmarks:
		if (entry[2].has_point(p) if entry.size()>2 else p.distance_to(entry[0])<40):
			target = entry[1]
			break
	for item in s.region_data.resources:
		if target.distance_to(item[0])<cfg.pickup_distance:
			target=item[0]+item[0].direction_to(s.pos)*cfg.pickup_distance
			break
	if s.site>=0 and target.distance_to(s.center())<cfg.clearance[s.site]:
		target = s.approach()

var layout_touch:=-1
func place_at(p:Vector2):
	var ray:Vector3=valley.camera.project_ray_normal(p)
	var origin:Vector3=valley.camera.project_ray_origin(p)
	if ray.y>=0: return
	var lo:=0.0
	var hi:float=(origin.y+cfg.highlands.y*2)/-ray.y
	for i in 18:
		var mid:float=(lo+hi)*0.5
		var pt:=origin+ray*mid
		if pt.y>s.elevation(Vector2(pt.x,pt.z)): lo=mid
		else: hi=mid
	var hit:=origin+ray*hi
	s.set_layout(Vector2(hit.x,hit.z),s.site)

func pointer(id:int, p:Vector2, pressed:bool):
	if pressed:
		for k in hud.buttons:
			if hud.buttons[k].has_point(p):
				activate(k)
				return
		if map_open:
			if hud.route_card.has_point(p): return
			if choice or not hud.atlas_area.has_point(p):
				clear_route()
			else:
				waypoint=s.trail_landing((p-hud.chart_origin)/hud.chart_scale)
				choose("point")
			return
		if not paused and s.phase==Phase.REPORT and details and not journal_events and hud.plot.grow(14).has_point(p):
			event_index=-1
			scrub_touch=id
			cursor=hud.sample_at(p.x)
			return
		for rect in hud.disabled:
			if rect.has_point(p): return
		if not paused and s.phase==Phase.PREVIEW:
			layout_touch=id
			place_at(p)
			return
		if valley.inside and valley.exterior and not paused and not details and s.phase!=Phase.REPORT:
			night_touch=id
			return
		if paused or map_open or stats or s.phase!=Phase.FIELD or task: return
		if p.x<hud.size.x*0.32 and p.y>hud.size.y*0.58 and id!=99:
			stick=id
			navigating=false
			trail.clear()
			stick_start=p
			stick_axis=Vector2.ZERO
			target=Vector2.INF
		else:
			drag=id
			drag_start=p
			dragged=false
	else:
		if id==night_touch: night_touch=-1
		if id==scrub_touch: scrub_touch=-1
		if id==layout_touch: layout_touch=-1
		if id==stick:
			if stick_start.distance_to(p)<8 and stick_axis.length()<0.1: aim(p)
			stick=-1
			stick_axis=Vector2.ZERO
		if id==drag:
			drag=-1
			if not dragged and s.phase==Phase.FIELD: aim(p)

func motion(id:int,p:Vector2,relative:Vector2):
	if id==night_touch and valley.inside and valley.exterior and not paused:
		valley.orbit-=TAU*relative.x/hud.size.x
		valley.rest_zoom=clampf(valley.rest_zoom+relative.y/hud.size.y,0.79,1.38)
		return
	if id==scrub_touch and s.phase==Phase.REPORT and details: cursor=hud.sample_at(p.x)
	if id==layout_touch and not paused and s.phase==Phase.PREVIEW: place_at(p)
	if id==stick: stick_axis=((p-stick_start)/65).limit_length()
	if id==drag and (dragged or p.distance_to(drag_start)>10):
		if not dragged:
			var delta:=p-drag_start
			zoom_drag=absf(delta.y)>absf(delta.x)
		dragged=true
		if zoom_drag:
			var limits:Vector2=cfg.field_zoom
			valley.zoom=clampf(valley.zoom+relative.y*(limits.y-limits.x)/hud.size.y,limits.x,limits.y)
		else:
			valley.yaw -= relative.x*0.006

func _input(event):
	if not is_node_ready(): return
	if (map_open or stats) and event is InputEventMouseButton and event.button_index!=MOUSE_BUTTON_LEFT: return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_ESCAPE:
				if s.phase in [Phase.BED,Phase.PREVIEW] and not paused: activate("back")
				else: activate("pause")
			KEY_TAB: activate("map")
			KEY_M: activate("mute")
			KEY_SPACE,KEY_ENTER:
				if task=="build": activate("stop")
				elif lesson and not Lesson.guide(s).is_empty(): activate(Lesson.guide(s).id)
				elif s.phase==Phase.SLEEP: activate("up")
				elif s.phase==Phase.FIELD: activate(context())
				elif s.phase==Phase.PREVIEW: activate("confirm")
				elif s.phase==Phase.BED: activate("sleep")
			KEY_F: activate("fire")
			KEY_R: activate("turn" if s.phase==Phase.PREVIEW else "retry")
			KEY_P: activate("survey")
	if event is InputEventScreenTouch: pointer(event.index,event.position,event.pressed)
	if event is InputEventScreenDrag: motion(event.index,event.position,event.relative)
	if event.device==InputEvent.DEVICE_ID_EMULATION: return
	if event is InputEventMouseButton:
		if event.button_index==MOUSE_BUTTON_LEFT: pointer(99,event.position,event.pressed)
		if event.button_index==MOUSE_BUTTON_WHEEL_UP: valley.zoom=maxf(cfg.field_zoom.x,valley.zoom-1)
		if event.button_index==MOUSE_BUTTON_WHEEL_DOWN: valley.zoom=minf(cfg.field_zoom.y,valley.zoom+1)
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		motion(99,event.position,event.relative)
