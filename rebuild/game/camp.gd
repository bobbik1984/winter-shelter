extends Node3D
const Sim = preload("res://episode.gd")
const cfg = Sim.cfg
const Phase = Sim.Phase
const Valley = preload("res://valley.gd")
const Hud = preload("res://hud.gd")
var s = Sim.new()
var valley = Valley.new()
var hud = Hud.new()
var direction := Vector2.ZERO
var target := Vector2.INF
var stick := -1
var stick_start := Vector2.ZERO
var stick_axis := Vector2.ZERO
var drag := -1
var drag_start := Vector2.ZERO
var dragged := false
var task := ""
var left := 0.0
var task_span := 0.0
var night_fraction := 0.0
var muted := false
var paused := false
var previous := {}
var saved := false
var record_file := "user://ridge.cfg"
var details := false
var page := 0
var slow := 0.0
var message := ""
var message_time := 0.0

func _ready():
	add_child(valley)
	valley.prepare()
	var canvas := CanvasLayer.new()
	add_child(canvas)
	canvas.add_child(hud)
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.game = self
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	valley.update(s,0,Vector2.ZERO,"")
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(),true)

func tell(text:String):
	message = text
	message_time = 2.7 if text else 0.0

func context() -> String:
	if s.phase != Phase.FIELD: return ""
	if s.stage==5 and s.near_fire() and s.pos.distance_to(s.approach())<cfg.range_m:
		return "unload" if s.pack!=Vector3i.ZERO else "bed"
	var i:int = s.resource()
	var nearby:int = s.nearby()
	var location:Vector2 = s.approach() if s.site>=0 else cfg.camps[nearby]
	if i>=0 and (nearby<0 or s.pos.distance_to(cfg.resources[i][0]) < s.pos.distance_to(location)):
		return "collect"
	if nearby < 0: return "survey"
	if s.site < 0: return "preview" if s.probes.has(s.nearby()) else "survey"
	if s.site != s.nearby(): return "survey"
	if s.pack != Vector3i.ZERO: return "unload"
	return "build" if s.stage<5 else "bed"

func activate(id:String):
	if id=="mute":
		muted = not muted
		valley.wind.stream_paused = muted
		return
	if id=="pause":
		paused = not paused
		reset_input()
		return
	if paused or task or id.is_empty(): return
	if id=="up" and s.phase not in [Phase.SLEEP,Phase.WAKE]: return
	if id=="page" and s.phase==Phase.REPORT and s.events.size()>10:
		page=(page+1)%ceili(s.events.size()/10.0)
		return
	if id=="details":
		page=0
		details = not details
		return
	if id=="retry" and s.phase==Phase.REPORT:
		retry()
		return
	if id=="back":
		if s.phase == Phase.PREVIEW: s.cancel()
		elif s.phase == Phase.BED: s.phase = Phase.FIELD
		details = false
		valley.update(s,0,Vector2.ZERO,"")
		return
	message_time = 0
	reset_input()
	match s.phase:
		Phase.FIELD:
			if id in ["collect","build","survey","bask","dry","shield","watch"]:
				task = id
				task_span = cfg.work_seconds if id == "build" else cfg.gather_seconds
				if id=="collect":
					var i:int=s.resource()
					if i<0 or s.pack.x+s.pack.y+s.pack.z>=cfg.capacity:
						task=""
						tell("背包满了，先回营地卸料")
						return
					if s.chopping(i): task_span=cfg.fell_seconds if s.standing(i) else cfg.chop_seconds
				left=task_span
			elif id=="preview": tell(s.preview())
			elif id=="unload":
				s.unload()
				tell("材料已放在营地")
			elif id=="fire": tell(s.kindle())
			else: tell(s.prepare(id))
		Phase.PREVIEW:
			if id=="turn": s.facing = (s.facing+1)%4
			if id=="confirm":
				s.confirm()
				s.pos = s.approach()
				tell("已选址  ·  带回的材料自动卸到工地")
		Phase.BED:
			if id=="sleep":
				s.sleep()
				slow=cfg.slow_seconds
				details = false
		Phase.SLEEP:
			if id=="up": s.get_up()
			details=false
		Phase.WAKE:
			var before:float = s.warmth
			var old_bed:float = s.bed_c()
			s.respond(id)
			slow=cfg.slow_seconds
			if s.phase==Phase.SLEEP:
				match id:
					"warm": tell("起身活动  ·  保暖 +%d" % roundi(s.warmth-before))
					"clear": tell("通风口已清理  ·  积雪带来的散热已消除")
					"wood": tell("回暖 %+.1f  ·  铺位 %+.1f°C  ·  余 %d 柴" % [s.warmth-before,s.bed_c()-old_bed,s.pile.x])
			details = false
	valley.update(s,0,Vector2.ZERO,"")
	valley.wind.stream_paused = muted

func reset_input():
	target = Vector2.INF
	stick = -1
	drag = -1
	stick_axis = Vector2.ZERO
	direction = Vector2.ZERO

func retry():
	if saved:
		previous = {"site":s.site,"low":s.low,"wakes":s.wakes,"result":s.result,"stage":s.stage,
			"facing":s.facing,"pad":s.padded,"wet":s.wet,"finished":s.finished}
	s = Sim.new()
	saved = false
	details = false
	night_fraction = 0.0
	reset_input()
	valley.reset_field_view()
	for mark in valley.tracks: mark.queue_free()
	valley.tracks.clear()
	valley.last_step = Vector2.INF
	valley.update(s,0,direction,"")
	valley.wind.stream_paused = muted
	tell("回到同一片山谷  ·  风和物资与上次相同")

func record():
	if saved: return
	saved = true
	var record := ConfigFile.new()
	var path := record_file
	record.load(path)
	record.set_value("ridge","runs",int(record.get_value("ridge","runs",0))+1)
	if s.rest_minutes>0:
		var key:String = Sim.NAMES[s.site]
		record.set_value("best",key,maxf(s.low,record.get_value("best",key,0.0)))
	if record.save(path)!=OK: tell("本机记录写入失败")

func _process(dt):
	message_time -= dt
	if not paused:
		if s.phase==Phase.FIELD:
			var prior:int=s.minute
			field(dt)
			if prior<cfg.nightfall and s.minute>=cfg.nightfall:
				tell((message+"  ·  " if message_time>0 else "")+"入夜了，仍可行动，入睡由你决定")
		else: reset_input()
		if s.phase==Phase.SLEEP and not details:
			slow=maxf(0,slow-dt)
			night_fraction += minf(dt,0.2)*(cfg.night_start_speed if slow>0 else cfg.night_speed)
			var ticks := floori(night_fraction)
			night_fraction -= ticks
			s.advance(ticks)
		if s.phase==Phase.REPORT:
			if not saved: details=false
			record()
		valley.update(s,dt,direction,task)
		valley.wind.stream_paused = muted
	hud.queue_redraw()

func field(dt:float):
	direction = Vector2.ZERO
	if task:
		left -= dt
		if left <= 0:
			match task:
				"survey": tell(s.survey())
				"build": tell(s.build())
				"collect": tell(s.collect())
				"bask","dry","shield","watch": tell(s.prepare(task))
			task = ""
		return
	var axis := Vector2(float(Input.is_key_pressed(KEY_D))-float(Input.is_key_pressed(KEY_A)),
			float(Input.is_key_pressed(KEY_S))-float(Input.is_key_pressed(KEY_W)))
	if stick>=0: axis = stick_axis
	if axis.length()>0.1:
		target = Vector2.INF
		direction = axis.limit_length().rotated(-valley.yaw)
	elif target.is_finite():
		if s.pos.distance_to(target)<0.08: target=Vector2.INF
		else: direction = s.pos.direction_to(target)
	if Input.is_key_pressed(KEY_Q): valley.yaw += dt*1.8
	if Input.is_key_pressed(KEY_E): valley.yaw -= dt*1.8
	if direction != Vector2.ZERO:
		var step:float = minf(dt,0.1)*cfg.pace
		if target.is_finite(): step=minf(step,s.pos.distance_to(target))
		var to:Vector2 = s.pos+direction*step
		if s.site>=0:
			var center:Vector2 = cfg.camps[s.site]
			var radius:float = cfg.clearance[s.site]
			if to.distance_to(center)<radius:
				var normal := center.direction_to(s.pos)
				var tangent := normal.orthogonal()
				if direction.dot(tangent)<0: tangent = -tangent
				var stride := step if target.is_finite() else step * absf(direction.dot(tangent))
				to = center+(normal*radius+tangent*stride).normalized()*(radius+0.01)
		s.move(to)

func aim(p:Vector2):
	var ray:Vector3 = valley.camera.project_ray_normal(p)
	var origin:Vector3 = valley.camera.project_ray_origin(p)
	if ray.y>=-0.01: return
	var point := origin
	for i in 6: point = origin+ray*((Sim.elevation(Vector2(point.x,point.z))-origin.y)/ray.y)
	target = Vector2(point.x,point.z).clamp(-cfg.boundary,cfg.boundary)
	for entry in hud.landmarks:
		if p.distance_to(entry[0]) < 40:
			target = entry[1]
			break
	for item in cfg.resources:
		if target.distance_to(item[0])<cfg.pickup_distance:
			target=item[0]+item[0].direction_to(s.pos)*cfg.pickup_distance
			break
	if s.site>=0 and target.distance_to(cfg.camps[s.site])<cfg.clearance[s.site]:
		target = s.approach()

func pointer(id:int, p:Vector2, pressed:bool):
	if pressed:
		for k in hud.buttons:
			if hud.buttons[k].has_point(p):
				activate(k)
				return
		for rect in hud.disabled:
			if rect.has_point(p): return
		if paused or s.phase!=Phase.FIELD or task: return
		if p.x<hud.size.x*0.32 and p.y>hud.size.y*0.58 and id!=99:
			stick=id
			stick_start=p
			stick_axis=Vector2.ZERO
			target=Vector2.INF
		else:
			drag=id
			drag_start=p
			dragged=false
	else:
		if id==stick:
			if stick_start.distance_to(p)<8 and stick_axis.length()<0.1: aim(p)
			stick=-1
			stick_axis=Vector2.ZERO
		if id==drag:
			drag=-1
			if not dragged and s.phase==Phase.FIELD: aim(p)

func motion(id:int,p:Vector2,relative:Vector2):
	if id==stick: stick_axis=((p-stick_start)/65).limit_length()
	if id==drag and (dragged or p.distance_to(drag_start)>10):
		dragged=true
		valley.yaw -= relative.x*0.006

func _input(event):
	if not is_node_ready(): return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_ESCAPE:
				if s.phase in [Phase.BED,Phase.PREVIEW] and not paused: activate("back")
				else: activate("pause")
			KEY_M: activate("mute")
			KEY_SPACE,KEY_ENTER:
				if s.phase==Phase.SLEEP: activate("up")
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
		if event.button_index==MOUSE_BUTTON_WHEEL_UP: valley.zoom=maxf(10,valley.zoom-1)
		if event.button_index==MOUSE_BUTTON_WHEEL_DOWN: valley.zoom=minf(28,valley.zoom+1)
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		motion(99,event.position,event.relative)
