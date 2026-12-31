extends "res://trail_hud.gd"
const Tx=Sim.Tx
const cooling:=Color("cfafff")
const Lesson=preload("res://lesson.gd")

func _draw():
	if not game: return
	s = game.s
	width = size.x
	middle = width/2
	height = size.y
	buttons.clear()
	disabled.clear()
	landmarks.clear()
	if game.map_open:
		atlas()
		return
	if game.stats:
		status_sheet()
		return
	if game.paused:
		draw_rect(Rect2(Vector2.ZERO,size),Color("0b1c29bb"))
		var setup:bool=game.can_practice()
		var ph:float=428.0 if setup else 334.0
		panel(Rect2(middle-346,height/2-ph/2.0,692,ph))
		label(Vector2(middle,height/2-ph/2.0+58),"隔 脊    /    "+str(ProjectSettings.get_setting("application/config/version")),32,gold,true)
		label(Vector2(middle,height/2-ph/2.0+114),"点地行走，横拖环绕，竖拖远近，左下控制方向",22,paper,true)
		label(Vector2(middle,height/2-ph/2.0+154),"WASD 移动    Q / E 环绕    空格 动手    P 探雪",20,muted,true)
		label(Vector2(middle,height/2-ph/2.0+192),"进入森林将结束练习，重新出发。" if game.lesson else (s.weather_brief()+"  ·  种子 #"+str(s.seed_val)),21,frost if not game.lesson else muted,true)
		var row1:float=height/2-ph/2.0+226
		if game.lesson:
			button("forest","进入森林",middle-305,row1,188)
			button("restart_lesson","重新练习",middle-94,row1,188)
			button("pause","继续练习",middle+117,row1,188,true)
		elif game.can_practice():
			button("practice","练习第一关",middle-316,row1,196)
			if game.unlocked: button("switch","回到浅谷" if s.deep else "深入山谷",middle-102,row1,204)
			button("pause","返回山谷",middle+120,row1,196,true)
			var row2:float=row1+80
			button("weather","气象 · "+s.weather_name(),middle-316,row2,248)
			button("reseed","换地形与风向",middle-52,row2,216)
			var custom:bool=game.weather_id!=0 or game.seed_val!=cfg.map_seed or game.wind_origin!=cfg.wind_from
			button("reset_seed","恢复标准局",middle+180,row2,136,false,not custom)
		else: button("pause","返回山谷",middle-116,row1,232,true)
		return
	if s.phase==Phase.REPORT:
		report()
		return
	header()
	if s.phase==Phase.FIELD: field()
	elif s.phase==Phase.PREVIEW: preview()
	else: night()
	if not game.details and game.message_time>0 and (not game.lesson or s.asleep) and s.phase in [Phase.FIELD,Phase.SLEEP]:
		var w := font.get_string_size(game.message,HORIZONTAL_ALIGNMENT_LEFT,-1,21).x+46
		var y := height-235 if s.phase==Phase.SLEEP else height-219
		panel(Rect2(middle-w/2,y,w,47),ink)
		label(Vector2(middle,y+31),game.message,21,gold,true)

func pin(p:Vector2,text:String,color:Color,alt:float):
	var cam:Camera3D = game.valley.camera
	if cam.is_position_behind(game.valley.world(p)): return
	var point:Vector2 = cam.unproject_position(game.valley.world(p)+Vector3.UP*alt)
	# Keep nearby callouts clear of the hiker’s head, including uphill approaches.
	if s.pos.distance_to(p)<=cfg.range_m:
		var head:Vector2=cam.unproject_position(game.valley.world(s.pos)+Vector3.UP*1.84)
		if absf(point.x-head.x)<(140 if color==gold else 72): point.y=minf(point.y,head.y-28)
	if point.x<68 or point.x>width-68 or point.y<140 or point.y>height-115: return
	if point.x<316 and point.y<(317 if s.fire_end else 248): return
	if color==paper and s.pos.distance_to(p)>cfg.range_m and text!="横倒木":
		# Keep the target tappable without labeling every visible resource.
		var c:=point+Vector2(0,9)
		draw_circle(c,7,glass)
		draw_circle(c,3.5,paper)
		landmarks.append([c,p])
		return
	var camp_pin:=color==gold
	var icon_space:=34 if camp_pin else 0
	var w := font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,19).x+30+icon_space
	var rect := Rect2(clampf(point.x-w/2,12,width-w-12),point.y-33,w,38)
	if rect.position.x<296 and rect.position.y<(298 if s.fire_end else 229): return
	panel(rect,glass,12)
	if camp_pin: glyph("tent",rect.position+Vector2(25,19),gold,0.78)
	label(rect.get_center()+Vector2(icon_space/2.0,7),text,19,color,true)
	draw_line(point+Vector2(0,5),point+Vector2(0,17),ink,2)
	draw_circle(point+Vector2(0,18),4,color)
	landmarks.append([rect.get_center(),p,rect.grow(10).expand(point+Vector2(0,21))])

func camp_actions():
	var have:Vector3i=s.pack+s.pile
	var need:=Sim.items((s.fuel_cost()-have).max(Vector3i.ZERO))
	var fire: String="添柴" if s.flame() else ("复燃" if s.fire_end else "生火")
	var cost:=Sim.items(s.fuel_cost())
	# Keep a generous 20px safety gutter between the primary right-thumb button (width-270) and camp maintenance buttons.
	var locked:bool=s.refuel_locked(s.fire_end)
	var fire_title:=fire+" · "+("缺"+need if need else cost)
	if locked: fire_title=Tx.t("ready_fire") % Sim.clock(s.refuel_at(s.fire_end))
	if not s.fire_space: fire_title="门外无火位"
	button("fire",fire_title,width-548,height-91,258,false,locked or not need.is_empty() or not s.fire_space)
	var x:=width-562
	if s.blocked:
		x-=148
		button("clear","疏通风口",x,height-91,148,true)
		x-=14
	if s.flame():
		x-=148
		button("bask","烤火 %d分" % cfg.bask_minutes,x,height-91,148,s.warmth<=cfg.wake_at,s.flame()<cfg.bask_minutes)
		x-=14
		if s.wet>0:
			x-=148
			button("dry","烘衣 %d分" % cfg.dry_minutes,x,height-91,148,false,s.flame()<cfg.dry_minutes)
			x-=14
	if s.stage==5 and not s.padded:
		x-=136
		button("pad","加铺 · 1草",x,height-91,136,false,have.y<1)
	# Secondary camp upgrades sit cleanly left of the primary right-thumb column (never stacked over "查看铺位").
	var sx:=width-290
	if s.stage==5 and not s.shielded and s.wind()>0:
		sx-=212
		button("shield","挡风 · 1柴1草",sx,height-172,212,false,have.x<cfg.baffle_cost.x or have.y<cfg.baffle_cost.y)
		sx-=14
	if s.flame() and s.minute>=cfg.sunset:
		var span:=mini(cfg.watch_minutes,mini(s.flame(),cfg.dawn-s.minute))
		sx-=218
		button("watch","守火 %d分 · 耗体力" % span,sx,height-172,218)
		sx-=14
	if s.stage==5 and s.site>=2 and not s.reflector and s.fire_space:
		sx-=218
		button("wall","反射墙 · %d柴 %d分" % [cfg.wall_logs,cfg.wall_minutes],sx,height-172,218,false,have.x<cfg.wall_logs)
	if s.flame() and s.flame()<(cfg.dry_minutes if s.wet>0 else cfg.bask_minutes):
		label(Vector2(width-495,height-115),"火将熄灭，先添柴",20,gold)

# Project on a level plane so perspective and the current field yaw affect
# both arrows equally. The wind arrow points downwind, from source to lee.
func ground_direction(origin:Vector3,axis:Vector2) -> Vector2:
	var cam:Camera3D=game.valley.camera
	var tip:=origin+Vector3(axis.x,0,axis.y)
	return cam.unproject_position(origin).direction_to(cam.unproject_position(tip))

func direction_arrow(start:Vector2,tip:Vector2,tint:Color,thickness:float):
	var axis:=start.direction_to(tip)
	var wing:=thickness*3.4
	for color in [ink,tint]:
		var weight:=thickness+(3.0 if color==ink else 0.0)
		draw_line(start,tip,color,weight,true)
		for side in [-1,1]:
			draw_line(tip,tip-axis.rotated(side*0.64)*wing,color,weight,true)

func lesson_banner(tip:Dictionary):
	var part:int=tip.part
	var x:=middle-184
	panel(Rect2(x,20,368,70),shade,22)
	label(Vector2(middle,54),"第一关   ·   "+Lesson.LESSONS[part],24,gold,true)
	for i in Lesson.LESSONS.size():
		draw_rect(Rect2(x+46+i*56,68,50,5),gold if i<=part else rim)
	if s.minute==cfg.start: button("forest","跳过教学",width-382,23,166)

func work_eta(plan:Dictionary) -> String:
	var goal:String=plan.goal
	if goal.begins_with("缺"): goal="停 · "+goal
	return "约 "+Sim.clock(s.minute+plan.minutes)+" "+goal

func work_strip():
	var plan:Dictionary=s.work_plan()
	var w:=minf(width-48,850)
	var x:=middle-w/2
	var y:=height-120
	panel(Rect2(x,y,w,101),ink,22)
	label(Vector2(x+25,y+38),"%d / 5   %s" % [s.stage+1,s.step_name()],23,gold)
	label(Vector2(x+241,y+38),work_eta(plan),21,paper)
	var span:float=(w-338)/5
	for i in 5:
		var rect:=Rect2(x+26+i*span,y+53,span-5,5)
		draw_rect(rect,rim)
		if i<=s.stage:
			if i==s.stage: rect.size.x*=s.step_progress()
			draw_rect(rect,gold)
	var line:String=Lesson.WORK[s.stage] if game.lesson else "剩 %d 分   ·   停工保留进度" % plan.minutes
	if plan.goal=="日落停工" and (s.remaining()-s.pile-s.pack).max(Vector3i.ZERO)==Vector3i.ZERO:
		line="日落后若继续，约 "+Sim.clock(s.minute+s.estimate())+" 完工"
	label(Vector2(x+25,y+85),line,18,paper)
	button("speed","恢复原速" if game.fast_work else "加速 ×2",x+w-293,y+16,133)
	button("stop","停工",x+w-146,y+16,130,true)

func lesson_field(tip:Dictionary):
	lesson_banner(tip)
	body(s.outside_rate("walk" if game.direction!=Vector2.ZERO else ("work" if game.task=="build" else game.task)))
	if game.task=="build":
		work_strip()
		return
	var traveling:bool=game.navigating or game.direction!=Vector2.ZERO
	if tip.point.is_finite() and not traveling:
		var cam:Camera3D=game.valley.camera
		var point:Vector3=game.valley.world(tip.point)
		var screen:=cam.unproject_position(point)
		if cam.is_position_in_frustum(point) and Rect2(55,157,width-110,height-360).has_point(screen) and (screen.x>345 or screen.y>320):
			draw_circle(screen,26,Color(ink,0.72))
			draw_arc(screen,25,0,TAU,36,gold,4,true)
			draw_circle(screen,7,gold)
			direction_arrow(screen-Vector2(0,85),screen-Vector2(0,32),gold,4)
			buttons["guide_pin"]=Rect2(screen-Vector2(54,93),Vector2(108,143))
	# Align right-thumb primary button with free-play primary button zone (width-270, height-91).
	var box:=Rect2(24,height-119,width-48,100)
	panel(box,ink,22)
	var left:=box.position.x+30
	var text:String=tip.tip
	var title:String=tip.title
	if game.task:
		draw_rect(Rect2(left,height-38,minf(680.0,box.size.x-340.0)*(1.0-game.left/game.task_span),4),gold)
		title="进行中"
	elif traveling:
		text="走到目标旁，再动手。"
		title="行走中"
	if tip.id=="build":
		text=work_eta(s.work_plan())+"   ·   可随时停工，保留进度"
	if tip.id=="guide_walk" and not buttons.has("guide_pin") and not traveling: text="目标在视野外，点右侧按钮前往。"
	if s.warmth<=cfg.critical: text="极冷！可从暂停菜单重新练习。"
	label(Vector2(left,height-60),text,24,paper)
	if game.task or traveling:
		label(Vector2(width-147,height-61),title,24,gold,true)
	else:
		button(tip.id,title,width-284,height-101,246,true)

func lesson_preview():
	var tip:=Lesson.guide(s)
	panel(Rect2(middle-104,97,208,48),shade,22)
	label(Vector2(middle,129),"第一关   ·   选址",22,gold,true)
	panel(Rect2(24,height-119,width-48,100),ink,20)
	label(Vector2(54,height-60),tip.tip,23,paper)
	button(tip.id,tip.title,width-284,height-101,246,true)
	button("back","取消",24,112,144)
	icon_key("pause","pause",width-55)

func field():
	if game.lesson and not s.asleep:
		lesson_field(Lesson.guide(s))
		return
	icon_key("map","map",width-202)
	var arrow:=ground_direction(game.valley.world(s.pos),-s.active_wind())
	var hub := Vector2(width-371,54)
	panel(Rect2(width-411,24,163,60),glass,32)
	direction_arrow(hub-arrow*18,hub+arrow*18,gold,3)
	label(hub+Vector2(25,8),"挡风%d%%" % roundi(100*(1-s.local_wind(s.pos))),18)
	var focus := ""
	if s.site<0:
		if s.measured(s.pos): focus="已测 %.2f 米 · 可在脚下修建" % s.depth(s.pos)
		for log_at in s.region_data.log_sites:
			if log_at.distance_to(s.pos)<=cfg.layout_radius: focus="附近有倒木 · 修建时选倒木棚"
	elif s.stage<5:
		var need := Sim.items((s.remaining()-s.pile-s.pack).max(Vector3i.ZERO))
		focus = "施工 %d / 5    %s" % [s.stage, "还需 "+need if need else ("材料已齐" if s.at_camp() else "材料已齐，回工地继续")]
		if game.task=="build": focus=""
		elif s.at_camp() and not s.work_block():
			var cost:=Sim.items(s.cost_at(s.stage))
			focus=s.step_name()+(" · "+cost if cost else (" · 已备料" if s.work_span else " · 无需材料"))
	elif s.blocked: focus = "风雪堵口，回营地疏通"
	elif s.at_camp() and s.warmth<=cfg.wake_at: focus = "先烤火回暖"
	var wood:int=s.resource()
	if s.warmth<=cfg.critical: focus="极冷！尽快生火取暖"
	elif s.pack.x+s.pack.y+s.pack.z==cfg.capacity and not s.at_camp():
		focus="背包已满，回营卸料" if s.site>=0 else "背包已满，先去选址"
	elif s.standing(wood) and s.site>=0 and s.shadow(s.center(),s.region_data.resources[wood][0],cfg.snag_shadow)>0:
		focus="这棵枯树替营地挡风，砍倒后风会变大"
	elif s.minute>=cfg.nightfall and s.stage<5 and s.site>=0: focus="夜间施工较慢  ·  可先在工地生火" if not s.fire_end else "继续施工，或留在火边守夜"
	elif s.minute>=cfg.sunset and s.site<0: focus="先探雪选址，生火后仍可施工"
	elif s.minute>=cfg.sunset and s.stage<5 and s.site>=0 and not s.fire_end: focus="柴和桦皮带回工地，封顶前也能生火"
	elif s.minute>=cfg.sunset-cfg.late_warning and s.minute<cfg.sunset: focus="日落后施工变慢，天黑仍能行动"
	elif s.stamina<cfg.tired_at: focus="疲惫，施工变慢  ·  烤火或睡觉恢复"
	if s.boundary.x-absf(s.pos.x)<cfg.boundary_warning or s.boundary.y-absf(s.pos.y)<cfg.boundary_warning:
		focus="谷边  ·  打开地图选路"
	if game.navigating:
		focus=""
	var alarm:String=game.warning()
	if alarm: focus=alarm
	var urgent:bool=alarm!="" and not alarm.begins_with("已背风")
	var live_rate:float=s.outside_rate("walk" if game.direction!=Vector2.ZERO else ("work" if game.task=="build" else game.task))
	if s.warmth<=cfg.critical or live_rate>=cfg.rapid_loss:
		# Subtle low-cost screen-edge frost/cold warning pulse legible even when muted.
		var pulse:=0.16+0.10*sin(game.valley.time*3.6)
		var edge_col:=Color(0.95,0.34,0.22,pulse) if s.warmth<=cfg.critical else Color(0.56,0.83,1.0,pulse*0.85)
		var band:=14.0
		draw_rect(Rect2(0,0,width,band),edge_col)
		draw_rect(Rect2(0,height-band,width,band),edge_col)
		draw_rect(Rect2(0,band,band,height-band*2),edge_col)
		draw_rect(Rect2(width-band,band,band,height-band*2),edge_col)
	if focus and (game.direction==Vector2.ZERO or alarm):
		var shown:String=("!  "+focus) if urgent else focus
		var w := font.get_string_size(shown,HORIZONTAL_ALIGNMENT_LEFT,-1,21).x+44
		if urgent:
			panel(Rect2(middle-w/2,27,w,52),Color("291418f2"),26,Color("ff734a"),2)
			label(Vector2(middle,60),shown,21,Color("ffd4bf"),true)
		else:
			panel(Rect2(middle-w/2,29,w,49),glass,26)
			label(Vector2(middle,61),shown,21,paper,true)
	if s.site>=0 and not s.at_camp():
		pin(s.center(),Sim.NAMES[s.site],gold,3.32 if s.site==1 else 2.12)
	if s.site<0:
		for log_at in s.region_data.log_sites:
			if log_at.distance_to(s.pos)<cfg.camera_follow_start: pin(log_at,"横倒木",paper,1.58)
	var nearest := [-1,-1,-1]
	for i in s.stock.size():
		if s.stock[i]<=0: continue
		var kind:int = s.region_data.resources[i][1]
		var j:int = nearest[kind]
		if j<0 or s.pos.distance_to(s.region_data.resources[i][0])<s.pos.distance_to(s.region_data.resources[j][0]):
			nearest[kind] = i
	for i in s.stock.size():
		var item:Array = s.region_data.resources[i]
		if s.stock[i]>0 and (s.pos.distance_to(item[0])<4.4 or (s.site>=0 and i in nearest)):
			pin(item[0],s.resource_name(i),paper,3.65 if s.standing(i) else [0.89,1.06,2.59][item[1]])
	body(s.outside_rate("walk" if game.direction!=Vector2.ZERO else ("work" if game.task=="build" else game.task)))
	if game.navigating:
		button("stop","停下   ·   约 "+Sim.clock(game.arrival)+" 到",middle-128,height-95,256)
	elif s.site>=0 and s.pos.distance_to(s.approach())>cfg.return_hint and not game.task and game.direction==Vector2.ZERO:
		var direct:Vector2=(s.approach()-s.pos).rotated(game.valley.yaw).normalized()
		var hub_home:=Vector2(60,height-65)
		buttons["home"]=Rect2(24,height-99,170,68)
		panel(buttons["home"],glass,34)
		glyph("tent",hub_home,gold,0.88)
		draw_circle(hub_home+direct*24,4,gold)
		label(Vector2(98,height-57),"回营",22)
	if game.target.is_finite() and game.stick<0:
		var goal:Vector2=game.trail[-1] if game.trail.size() else game.target
		var p:Vector2=game.valley.camera.unproject_position(game.valley.world(goal))
		if p.y>120 and p.y<height-116 and p.x>260 and p.x<width-40:
			draw_arc(p,14,0,TAU,28,ink,5,true)
			draw_arc(p,14,0,TAU,28,gold,3,true)
	if game.stick>=0:
		draw_circle(game.stick_start,72,Color("10242e60"))
		draw_circle(game.stick_start+game.stick_axis*60,29,paper)
	if game.task=="build":
		work_strip()
		return
	if game.task:
		var what:String = {"survey":"测量雪深","collect":s.verb(s.resource()) if game.task=="collect" else "采集","watch":"守火中","bask":"火边取暖","dry":"烘干衣物","shield":"加固挡风侧","wall":"立反射墙"}[game.task]
		panel(Rect2(middle-120,height-112,240,70))
		label(Vector2(middle,height-78),what,23,paper,true)
		draw_rect(Rect2(middle-92,height-61,184*(1-game.left/game.task_span),4),gold)
		return
	if game.direction!=Vector2.ZERO: return
	var id:String = game.context()
	var primary := ""
	match id:
		"survey": primary = "探雪 · 脚下"
		"collect": primary = "%s · %d分" % [s.verb(s.resource()),s.harvest_time(s.resource())]
		"preview": primary = "修建 · 试摆"
		"build":
			var plan:Dictionary=s.work_plan()
			primary=("继续" if s.stage or s.work_span else "施工")+" · %d分" % plan.minutes if plan.minutes else s.step_name()+" · 缺料"
		"unload": primary = "卸下材料"
		"bed": primary = "查看铺位"
	button(id,primary,width-270,height-91,246,true)
	var secondary:bool=id=="collect" and s.stage<5 and not s.at_camp()
	if s.site<0 and id!="preview":
		button("preview" if id=="collect" else "place","修建",width-412,height-91,124)
		secondary=true
		if id=="collect": button("survey","探雪",width-412,height-172,124)
	elif secondary: button("survey","探雪",width-412,height-91,124)
	if s.at_camp():
		if id=="collect":
			var also:="unload" if s.pack!=Vector3i.ZERO else ("bed" if s.stage==5 else "build")
			button(also,{"bed":"查看铺位","unload":"卸下材料","build":"继续施工"}[also],width-270,height-248,246)
		if s.stage<5:
			var need:=Sim.items((s.cost_at(s.stage)-s.pile-s.pack).max(Vector3i.ZERO))
			var hint:="缺 "+need if need else work_eta(s.work_plan())
			panel(Rect2(width-270,height-164,246,58),glass,14)
			label(Vector2(width-147,height-140),hint,18,gold if need else paper,true)
			for step in 5:
				draw_rect(Rect2(width-254+step*44,height-126,39,5),gold if step<s.stage else (frost if step==s.stage else rim))
				if step==s.stage: draw_rect(Rect2(width-254+step*44,height-126,39*s.step_progress(),5),gold)
		camp_actions()
	else:
		var pit:Vector2=s.nearest_fire()
		var cost:Vector3i=s.trail_cost()
		var need:=Sim.items((cost-s.pack).max(Vector3i.ZERO))
		var left:float=width-(692 if secondary else 560)
		var locked:bool=pit.is_finite() and s.refuel_locked(s.trail_fires[pit])
		var text:String=("添柴" if pit.is_finite() else ("生火" if need else "野外生火"))+" · "+("缺"+need if need else Sim.items(cost))
		if locked: text=Tx.t("ready_fire") % Sim.clock(s.refuel_at(s.trail_fires[pit]))
		button("trailfire",text,left,height-91,266,false,locked or not need.is_empty())
		if pit.is_finite():
			button("trailrest","烤火 · 余 %d分" % (s.trail_fires[pit]-s.minute),left,height-169,266,true)

func preview():
	var cam:Camera3D=game.valley.camera
	var origin:Vector3=game.valley.shelter.global_position
	var center:=cam.unproject_position(origin)
	var outward:=ground_direction(origin,s.entrance_axis())
	var downwind:=ground_direction(origin,-s.active_wind())
	var door:=cam.unproject_position(origin+game.valley.shelter.global_basis.z*cfg.clearance[s.site])
	var reach:=center.distance_to(door)
	var start:=center+outward*maxf(12,reach-12)
	direction_arrow(start,start+outward*56,gold,6)

	# Keep the comparison above the landscape, leaving the footprint visible.
	var wind_side:="侧风"
	if is_zero_approx(s.exposure()): wind_side="背风"
	elif is_equal_approx(s.exposure(),1.0): wind_side="迎风"
	panel(Rect2(middle-205,21,410,66),shade,33)
	var hub:=Vector2(middle-165,54)
	direction_arrow(hub-downwind*18,hub+downwind*18,frost,3)
	label(hub+Vector2(29,8),"风向",22,frost)
	draw_line(Vector2(middle-63,37),Vector2(middle-63,71),rim,2)
	hub=Vector2(middle-25,54)
	direction_arrow(hub-outward*18,hub+outward*18,gold,3)
	label(hub+Vector2(29,8),"入口朝"+["南","东","北","西"][s.facing]+"  ·  "+wind_side,22,gold)

	var issue:String=s.layout_error
	var tint:Color=alert if issue and not issue.begins_with("先探") else (gold if issue else moss)
	var last:=Vector2.ZERO
	for j in 65:
		var p:Vector2=s.pos+Vector2.from_angle(TAU*j/64)*cfg.layout_radius
		var dot:=cam.unproject_position(game.valley.world(p))
		if j%2: draw_line(last,dot,Color(paper,0.85),2,true)
		last=dot
	var axis:Vector2=s.entrance_axis()
	var half:Vector2=cfg.footprint[s.site]
	var outline:=PackedVector2Array()
	for c in [Vector2(-1,-1),Vector2(1,-1),Vector2(1,1),Vector2(-1,1),Vector2(-1,-1)]:
		var p:Vector2=s.center()+axis*c.y*half.y+axis.orthogonal()*half.x*c.x
		outline.append(cam.unproject_position(game.valley.world(p)))
	draw_polyline(outline,tint,4,true)
	draw_circle(cam.unproject_position(game.valley.world(s.pos)),7,paper)
	if not game.lesson:
		for i in Sim.KINDS.size():
			button("kind"+str(i),Sim.KINDS[i],24,112+i*73,164,i==s.site)
	panel(Rect2(width-292,112,268,206),glass,18)
	var depth_text:="积雪待测"
	if s.measured(s.center()): depth_text="雪 %.2f m" % s.depth(s.center())
	label(Vector2(width-270,148),depth_text+" · 坡 %.0f°" % s.slope(s.center()),20)
	label(Vector2(width-270,182),s.wind_label(s.center()),20,frost)
	label(Vector2(width-270,216),"%d 分 · " % s.estimate()+Sim.items(s.remaining()),19)
	var desc:="可借树 · 省一根柴" if s.support.is_finite() else "空地需立柱"
	if s.site==3: desc="沿横干固定入口"
	if s.site<2: desc="下挖 %.2f m" % s.footing if s.footing else "探雪后估算开挖"
	if s.site==0 and s.footing: desc+=" · "+("补墙" if s.footing<cfg.dry_wall else "借雪壁")
	label(Vector2(width-270,250),desc,19,gold)
	label(Vector2(width-270,286),"门火约 %d 分" % s.burn_span() if s.fire_space else "门火位被挡",19,muted if s.fire_space else alert)
	if game.lesson:
		lesson_preview()
		return
	var info:String=issue if issue else "拖动选址 · 白点是脚下 · 半径 %d 米" % cfg.layout_radius
	panel(Rect2(middle-223,height-161,446,51),ink,22)
	label(Vector2(middle,height-128),info,21,tint,true)
	button("back","取消",24,height-92,134)
	button("origin","回到脚下",172,height-92,155)
	if s.site!=3: button("turn","转动入口",width-446,height-92,184)
	if s.site<2 and not s.measured(s.center()):
		button("probe","此处探雪 · %d分" % cfg.survey_minutes,width-246,height-92,222,true)
	else: button("confirm","确认营址",width-246,height-92,222,true,not issue.is_empty())

# A low rail leaves the real doorway, fire and approach tracks in view.
func heat_trend(rate:float) -> String:
	if rate<0 and s.warmth>=100: return Tx.t("full")
	return "保暖稳定" if absf(rate)<0.05 else "保暖 %+.1f / 时" % -rate

func sleep_bar(f:Dictionary):
	var y:=height-121
	var left:=width-678.0
	var bar:=375.0
	var span:float=maxi(1,cfg.dawn-s.asleep)
	var now:=left+bar*clampf((s.minute-s.asleep)/span,0,1)
	var until:=left+bar*clampf((s.fire_end-s.asleep)/span,0,1)
	panel(Rect2(24,y,width-48,98),ink,18)
	label(Vector2(47,y+38),Tx.t("sleeping")+"   ·   "+diagnosis(f)+"   ·   "+heat_trend(f.rate),21,paper)
	var status:String=s.heat_text()
	if s.flame(): status=Tx.t("burn_left") % [s.fire_name(),s.flame()]+"  ·  "+status
	var cue:String="横拖环顾，竖拖远近" if game.valley.exterior else sill_text()
	if s.flame(): cue=Tx.t("stock") % s.pile.x
	if game.details: cue=Tx.t("trend")
	label(Vector2(47,y+74),status+"   ·   "+cue,20,gold if f.fire>0 else muted)
	label(Vector2(left,y+36),Sim.clock(s.asleep)+" 入睡",18,muted)
	label(Vector2(left+bar-94,y+36),Sim.clock(cfg.dawn)+" 天亮",18,muted)
	draw_line(Vector2(left,y+64),Vector2(left+bar,y+64),rim,6)
	if s.flame():
		var weak:=left+bar*clampf((s.refuel_at(s.fire_end)-s.asleep)/span,0,1)
		if weak>now: draw_line(Vector2(now,y+64),Vector2(weak,y+64),gold,6)
		draw_line(Vector2(maxf(now,weak),y+64),Vector2(until,y+64),alert,6)
	draw_line(Vector2(left,y+64),Vector2(now,y+64),frost,6)
	draw_circle(Vector2(now,y+64),8,paper)
	button("up","起身照料",width-258,y+17,206,true)

func night():
	var f:Dictionary=s.facts()
	night_effects(f)
	body(f.rate)
	buttons["details"]=Rect2(24,95,268,60)
	if s.phase==Phase.SLEEP:
		sleep_bar(f)
		night_tools(f)
		return
	var y:=height-177
	panel(Rect2(24,y,width-48,155),ink,18)
	var title:String="睡前检查" if s.phase==Phase.BED else ("熟睡中" if s.phase==Phase.SLEEP else s.wake_reason)
	if not s.blocked and not s.fire_stir: title+="  ·  "+diagnosis(f)
	label(Vector2(46,y+37),title,24,gold)
	label(Vector2(46,y+73),sill_text()+"   ·   "+heat_trend(f.rate),21)
	var info:String=s.heat_text()+"   ·   "+Tx.t("mat_thick" if s.padded else "mat_thin")+"   ·   "+Tx.t("left") % s.pile.x
	label(Vector2(46,y+108),info,20,gold if f.fire>0 else muted)
	var hint:String=Tx.t("warm_hint")
	if s.phase==Phase.BED:
		if game.lesson and not s.asleep:
			var tip:=Lesson.guide(s)
			panel(Rect2(middle-324,22,648,63),ink,24)
			label(Vector2(middle,63),tip.tip,22,gold,true)
		hint=Sim.cold_text(s.forecast)
		if s.blocked: hint="风雪堵口，先疏通再睡"
		elif s.warmth<=cfg.critical: hint="极冷，先在火边回暖"
		elif s.pad_before: hint=s.pad_before+"  →  "+hint
		elif not s.padded and not s.pile.y: hint+="  ·  加铺还缺 1 份垫料"
		if s.site==1 and not s.vent_due and s.has_vent_clog() and not s.blocked: hint+=" · "+Tx.t("risk")
		var watch:int=s.fire_pause_at()
		var low_now:bool=s.flame()>0 and not s.refuel_locked(s.fire_end) and s.pile.x>0 and s.view_factor()>0 and not s.blocked
		if (watch>=0 or low_now) and not game.details and not game.lesson:
			var tip:String=Tx.t("watch_tip") % Sim.clock(watch) if watch>=0 else Tx.t("already_low")
			panel(Rect2(width-374,y-68,350,56),ink,18)
			label(Vector2(width-199,y-32),tip,20,gold,true)
			if watch>=0 and not s.pad_before: hint=Tx.t("unaided")+hint
		if s.lift_option and not game.lesson and not game.details:
			panel(Rect2(24,y-84,493,74),ink,16)
			button("lift",Tx.t("work") % cfg.bench_minutes,30,y-79,222)
			label(Vector2(267,y-39),Tx.t("lift") % Sim.cold_text(s.lift_forecast),19,frost)
		if s.pad_option:
			var left:=width-795
			draw_line(Vector2(left-18,y+25),Vector2(left-18,y+128),rim,2)
			label(Vector2(left+153,y+49),"加铺后  ·  "+Sim.cold_text(s.pad_forecast),20,frost,true)
			button("bed_pad","加铺 · 1 草 / %d 分" % cfg.bed_minutes,left,y+66,306,game.lesson and not s.asleep)
		button("back","回到营地",width-431,y+47,170)
		button("sleep","入睡",width-242,y+47,193,true,game.lesson and not s.asleep and s.pad_option)
	elif s.fire_stir:
		hint=Tx.t("tend_tip") % [Sim.cold_text(s.forecast),Sim.cold_text(s.stoke_forecast)]
		button("up","起身照料",width-720,y+47,163)
		button("rest",Tx.t("slept"),width-543,y+47,158)
		button("wood",Tx.t("stoke") % cfg.ignition_minutes,width-371,y+47,319,true)
	elif s.phase==Phase.WAKE:
		hint=Tx.t("back_out") if s.site==1 else Tx.t("warm_hint")
		if s.blocked: hint="通风口堵住了，先清理积雪"
		elif s.warmth<=cfg.critical: hint="极冷，继续睡可能失温"
		elif s.stamina<cfg.activity_cost: hint="体力不足，起身到火边回暖"
		elif cfg.dawn-s.minute<=cfg.bask_minutes+cfg.ignition_minutes: hint=Tx.t("soon") % (cfg.dawn-s.minute)
		elif s.pile.x==0 and s.site!=1: hint="没有备柴，起身后可在附近收集"
		button("up","起身照料",width-646,y+47,165,not s.blocked)
		if s.blocked:
			button("clear","疏通 %d分" % cfg.clear_minutes,width-467,y+47,160,true)
		else:
			button("warm","活动 %d分" % cfg.exercise_minutes,width-467,y+47,160,false,s.stamina<cfg.activity_cost)
		button("rest","继续睡",width-293,y+47,152,false,s.blocked)
		if s.can_stoke_from_bed() and not game.details:
			button("wood","添柴烤火 · 1柴 / %d分" % (cfg.ignition_minutes+cfg.bask_minutes),width-501,y-81,312,false,s.pile.x<1)
	label(Vector2(46,y+139),hint,19,gold)
	night_tools(f)

func sill_text() -> String:
	return Tx.t("sill") % roundi(s.sill()*100) if s.site<2 else Tx.t("open")

func diagnosis(f:Dictionary) -> String:
	if s.blocked: return Tx.t("blocked")
	if s.warmth>=100 and f.rate<=0: return Tx.t("gaining")
	if f.rate<0: return Tx.t("gaining")
	if f.cause=="湿衣": return Tx.t("damp")
	if f.cause=="入口受风": return Tx.t("draft")
	if f.cause==Tx.t("layer"): return Tx.t("low")
	if not s.padded: return Tx.t("back")
	if s.site==1: return Tx.t("high")
	return Tx.t("slow")

# A small, projected overlay. Reuse the active camera and the same loss terms
# used in the forecast. No offscreen render pass or screen-space blur.
func stream(a:Vector2,b:Vector2,tint:Color,power:float):
	if power<=0.0 or a.distance_to(b)<8: return
	var axis:=(b-a).normalized()
	var side:=axis.orthogonal()
	var thickness:=clampf(power,1.5,6.0)
	draw_line(a,b,Color(tint,0.16),thickness*3.5,true)
	draw_line(a,b,Color(tint,0.86),thickness,true)
	var phase:float=fposmod(game.valley.time,1.0)
	var mid:=a.lerp(b,0.16+phase*0.78)
	for k in [-1,1]:
		draw_line(mid,mid-axis*11+side*k*8,tint,thickness,true)

func night_effects(f:Dictionary):
	var v=game.valley
	var stress:=1.0-smoothstep(cfg.critical,cfg.cool_at,s.warmth)
	var pulse:float=sin(TAU*v.time/cfg.breath_cycle)
	if stress>0:
		for i in 9:
			var fade:float=stress*cfg.night_frost*(1.0-i/9.0)*(1.0+pulse*0.22)
			draw_rect(Rect2(Vector2.ZERO,size).grow(-5-i*10),Color(frost,fade),false,11)
	if not v.section.visible: return
	var torso:Vector3=v.hiker.position+v.bed_axis*0.93
	var camera:Camera3D=v.camera
	var bed:=camera.unproject_position(torso)
	var side:=camera.unproject_position(torso-v.bed_axis)-bed
	var face:=camera.unproject_position(v.hiker.position+v.bed_axis*1.59+Vector3.UP*0.21)
	var ember:=camera.unproject_position(v.flame.position+Vector3.UP*cfg.radiant_height)
	var draft:float=s.bed_wind(s.minute)*(1.0+Sim.front(s.minute))
	var door:=camera.unproject_position(v.section.position+v.shelter.basis.z*cfg.footprint[s.site].y+Vector3.UP*0.14)
	# Small wisps leaving the face, and streaks travelling inward only in a draft.
	for i in 6:
		var u:=fposmod(v.time/cfg.breath_cycle-i*0.034,1.0)
		var p:=face+Vector2(13*sin(i+u)+u*draft*40,-u*95)
		draw_circle(p,4+u*13,Color(paper,sin(u*PI)*(0.08+stress*0.10)),true,-1,true)
	if draft>0:
		for i in 9:
			var u:=fposmod(v.time*(0.52+draft)+i*0.371,1)
			var p:=door.lerp(bed,u)+Vector2(0,13*sin(i*5.6+u*PI))
			draw_line(p,p+(bed-door).normalized()*18,Color(frost,clampf(draft,0,1)*sin(u*PI)*0.62),2,true)
	if not game.details: return
	var under:=bed+Vector2.DOWN*32
	var loss:Vector4=f.losses
	if s.site<2:
		var base:Vector3=v.section.position+v.shelter.basis.z*(0.89 if s.site==1 else 0.79)
		var pool:float=1-clampf(draft,0,1)
		var half:=0.67 if s.site==1 else 0.45
		var a:=camera.unproject_position(base+v.shelter.basis.z*half)
		var b:=camera.unproject_position(base-v.shelter.basis.z*half)
		var top:=camera.unproject_position(base+Vector3.UP*cfg.layer_depth)
		var depth:=maxf(0.0,a.lerp(b,0.5).y-top.y)
		for i in 8:
			var u:=i/8.0
			var p:=a.lerp(b,0.05*u)+Vector2.UP*(depth*u)
			var q:=b.lerp(a,0.05*u)+Vector2.UP*(depth*u)
			draw_line(p,q,Color(frost,pool*0.53*(1.0-u)),depth/8.0+1,true)
	for k in [-1,0,1]:
		var at:Vector2=under+side*0.53*k
		stream(at,at+Vector2.DOWN*(28+11*loss.y),cooling,loss.y*1.6)
	if f.fire>0:
		stream(ember,bed+(ember-bed).normalized()*39,gold,f.fire)
	if loss.z>0: stream(door+Vector2.UP*17,bed+Vector2.UP*32,frost,loss.z)
	if s.wet>0:
		for k in [-1,1]:
			var p:Vector2=bed+side*0.25*k+Vector2.UP*38
			stream(p,p+Vector2.UP*(28+s.wet*52),frost,s.wet*5)

func night_tools(f:Dictionary):
	if not game.details: button("lens","看铺位" if game.valley.exterior else "看营地",width-362,109,162)
	button("details",Tx.t("view" if game.details else "heat"),width-186,109,162)
	if not game.details: return
	var x:=width-338
	panel(Rect2(x,186,314,302),ink,18)
	label(Vector2(x+22,223),Tx.t("air") % f.air,22,paper)
	var v:Vector4=f.losses
	var row:=261
	for item in [[Tx.t("air_loss"),v.x,muted],[Tx.t("under"),v.y,cooling],
			["入口受风",v.z,frost],[Tx.t("layer"),v.w,frost],[Tx.t("wet"),s.wet*cfg.wet_loss,frost],
			[Tx.t("direct"),-f.fire,gold]]:
		label(Vector2(x+22,row),item[0],20,item[2])
		label(Vector2(x+208,row),"%+.1f" % -float(item[1]) if item[1]!=0 else "0.0",20,item[2])
		row+=30
	draw_line(Vector2(x+22,row-11),Vector2(x+285,row-11),rim,1)
	label(Vector2(x+22,row+24),Tx.t("total") % -f.rate,21,gold if f.rate<0 else paper)

# Both traces and the touch cursor share one linear time axis, including midnight.
var plot:=Rect2()

func sample_at(px:float) -> int:
	var fraction:=clampf((px-plot.position.x)/plot.size.x,0.0,1.0)
	return roundi(fraction*(s.journey.size()-1))

func time_x(idx:int) -> float:
	return plot.position.x+plot.size.x*idx/maxi(1,s.journey.size()-1)

func trace(row:Rect2,wetness:bool,idx:int):
	var tint:=frost if wetness else gold
	var points:=PackedVector2Array()
	for i in s.journey.size():
		var state:Vector2=s.journey[i]
		var level:=state.y if wetness else state.x/100.0
		points.append(Vector2(time_x(i),row.end.y-row.size.y*level))
	for y in [row.position.y,row.end.y]:
		draw_line(Vector2(row.position.x,y),Vector2(row.end.x,y),rim,1.5)
	if not wetness:
		var threshold:float=row.end.y-row.size.y*cfg.wake_at/100.0
		draw_dashed_line(Vector2(row.position.x,threshold),Vector2(row.end.x,threshold),Color(muted,0.58),1.5,7)
	if points.size()>1: draw_polyline(points,tint,3.0,true)
	var extreme:int=s.wettest if wetness else s.coldest
	draw_circle(points[extreme],5,tint)
	draw_circle(points[idx],9,ink)
	draw_circle(points[idx],6,paper)

func journal(x:float,y:float):
	plot=Rect2(x+150,y+138,784,244)
	var idx:int=game.cursor
	if idx<0: idx=s.coldest if s.first_cold.is_empty() else s.first_cold.minute-cfg.start
	idx=clampi(idx,0,s.journey.size()-1)
	var now:=cfg.start+idx
	var state:Vector2=s.journey[idx]
	var event:int=game.event_index if game.event_index>=0 else s.event_minutes.find(now)
	var what:String=s.events[event].strip_edges() if event>=0 else Sim.clock(now)+"    "+s.activities[idx]
	if game.event_index<0 and not s.first_cold.is_empty() and s.first_cold.minute==now: what=Sim.clock(now)+"    首次冷醒"
	if game.event_index<0 and idx==s.journey.size()-1: what=Sim.clock(now)+"    "+s.result
	label(Vector2(x+42,y+57),"全程回顾",32,paper)
	label(Vector2(x+212,y+55),what,24,gold)
	label(Vector2(x+928,y+54),"拖动查看",19,muted,true)
	var elapsed:int=s.journey.size()-1
	var night:=cfg.sunset-cfg.start
	if elapsed>night:
		var dim:=time_x(night)
		draw_rect(Rect2(dim,plot.position.y,plot.end.x-dim,plot.size.y),veil)
	# Leave room for both endpoint labels even on an early loss.
	var last:=plot.position.x
	for at in [cfg.start,cfg.sunset,24*60,cfg.start+elapsed]:
		var i:int=at-cfg.start
		if i<0 or i>elapsed: continue
		var px:=time_x(i)
		if i!=0 and i!=elapsed and (px-last<100 or plot.end.x-px<100): continue
		if i==elapsed: px=plot.end.x
		if i!=0 and px<=last: continue
		draw_line(Vector2(px,plot.position.y),Vector2(px,plot.end.y),Color(rim,0.8),1.5)
		label(Vector2(px,y+418),Sim.clock(at),19,muted,true)
		last=px
	var selected:=time_x(idx)
	draw_line(Vector2(selected,plot.position.y-9),Vector2(selected,plot.end.y+9),paper,2)
	trace(Rect2(plot.position,Vector2(plot.size.x,102)),false,idx)
	trace(Rect2(plot.position+Vector2(0,142),Vector2(plot.size.x,102)),true,idx)
	for i in 2:
		var tint:=gold if i==0 else frost
		var top:=y+171+i*142
		glyph("warm" if i==0 else "water",Vector2(x+51,top-8),tint,0.86)
		label(Vector2(x+73,top),"保暖" if i==0 else "衣湿",21,tint)
		label(Vector2(x+80,top+48),str(roundi(state.x)) if i==0 else "%d%%" % roundi(state.y*100),31,paper,true)
	label(Vector2(x+42,y+103),"全程最低 %d  ·  %s" % [roundi(s.journey[s.coldest].x),Sim.clock(cfg.start+s.coldest)],21,gold)
	var damp:float=s.journey[s.wettest].y
	label(Vector2(x+350,y+103),"最湿 %d%%  ·  %s" % [roundi(damp*100),Sim.clock(cfg.start+s.wettest)] if damp>0 else "全程干燥",21,frost)
	label(Vector2(x+666,y+103),"虚线为睡眠冷醒线",19,muted)
	if s.asleep:
		var initial:Vector2=s.journey[clampi(s.asleep-cfg.start,0,elapsed)]
		label(Vector2(x+42,y+469),"%s 入睡    保暖 %d    衣湿 %d%%" % [Sim.clock(s.asleep),roundi(initial.x),roundi(initial.y*100)],21,paper)
	else: label(Vector2(x+42,y+469),"未入睡",21,muted)
	var end:Vector2=s.journey[-1]
	label(Vector2(x+514,y+469),"%s 结束    保暖 %d    衣湿 %d%%" % [Sim.clock(s.minute),roundi(end.x),roundi(end.y*100)],21,paper)

func full_report():
	var x:=middle-496
	var y:=height/2-305
	panel(Rect2(x,y,992,610),ink,24)
	if game.journal_events:
		label(Vector2(x+44,y+68),"事件记录",32)
		label(Vector2(x+219,y+65),"点一条记录，查看当时的保暖和衣湿",20,muted)
		for i in mini(10,s.events.size()-game.page*10):
			var entry:int=i+game.page*10
			var rect:=Rect2(x+44+(i/5)*460,y+104+(i%5)*74,439,62)
			panel(rect,glass)
			buttons["event_"+str(entry)]=rect
			label(rect.position+Vector2(18,39),s.events[entry],21,paper)
			draw_polyline(PackedVector2Array([rect.position+Vector2(405,23),rect.position+Vector2(413,31),rect.position+Vector2(405,39)]),gold,2.5,true)
		if s.events.size()>10: button("page","翻页  %d / %d" % [game.page+1,ceili(s.events.size()/10.0)],x+459,y+509,188)
	else:
		journal(x,y)
	button("details","看概览",x+44,y+509,170)
	button("events","全程回顾" if game.journal_events else "事件记录",x+232,y+509,208)
	button("forest" if game.lesson else "retry","进入森林" if game.lesson else "同图再试",x+704,y+509,244,true)

func report():
	draw_rect(Rect2(Vector2.ZERO,size),Color("0a1d2ca4"))
	if game.details:
		full_report()
		return
	var x := middle-440
	var y := height/2-305
	panel(Rect2(x,y,880,610),ink,24)
	var area_tag:String=("第一关" if game.lesson else (("深 谷" if s.deep else "浅 谷")+(" · 第 %d 夜" % s.day_num if s.day_num>1 else "")))
	label(Vector2(x+40,y+58),area_tag+"  /  "+Sim.clock(s.minute)+"  ·  "+s.weather_name(),20,muted)
	label(Vector2(x+548,y+58),"足迹 %d 米  ·  探访 %d 处" % [roundi(s.walked),s.discovered.size()],19,moss)
	label(Vector2(x+40,y+124),s.result,44,gold)
	if s.rest_minutes>0 or s.asleep:
		label(Vector2(x+296,y+117),"%s   入睡后最低 %d   冷醒 %d 次" % [Sim.NAMES[s.site],roundi(s.low),s.wakes],23)
		var f:Dictionary = s.report_facts()
		label(Vector2(x+40,y+194),Sim.clock(s.asleep)+"    入睡    ·    营地在 "+Sim.clock(s.finished)+" 完工",23)
		label(Vector2(x+40,y+248),s.cold_summary() if s.wakes else Sim.clock(s.low_time)+"    最低保暖    ·    "+f.heat,22)
		if s.wakes and f.cause:
			label(Vector2(x+40,y+298),"冷醒时额外散热最多的是"+f.cause+"  ·  每小时多损失 %.1f 点" % f.extra,21,frost)
		else:
			label(Vector2(x+40,y+298),"睡时有火 %.1f 小时  ·  铺位少损 %.1f 点  ·  火边回暖 %.1f 点" % [s.heated_minutes/60.0,s.saved_heat,s.warmed_outside],22,muted)
		if s.site>=2:
			label(Vector2(x+40,y+328),Tx.t("tilt") % [roundi(100*clampf(1-s.bed_wind(s.minute),0,1)),s.wall_minutes_hot/60.0],18,moss)
		else:
			label(Vector2(x+40,y+328),Tx.t("report") % [sill_text(),s.saved_heat],18,moss)
		label(Vector2(x+40,y+358),"睡了 %.1f 小时   ·   活动 %d 次   ·   出门 %d 次   ·   剩 %d 柴" % [s.rest_minutes/60.0,s.efforts,s.trips,s.pile.x],22)
	else:
		label(Vector2(x+40,y+210),"未入睡  ·  完工 %d / 5  ·  最低保暖 %d" % [s.stage,roundi(s.journey[s.coldest].x)],25)
		label(Vector2(x+40,y+270),"守火 %.1f 小时  ·  火边回暖 %.1f 点  ·  剩余体力 %d" % [s.watch_time/60.0,s.warmed_outside,roundi(s.stamina)],23)
	label(Vector2(x+40,y+418),s.advice(),21,gold)
	button("details","全程回顾",x+36,y+509,166)
	if game.previous and not game.details:
		var last:Dictionary=game.previous
		var compare:String=last.result
		if last.stage==5: compare+="  ·  "+Sim.NAMES[last.site]+"  最低 %d  冷醒 %d 次" % [roundi(last.low),last.wakes]
		if last.stage==5 and s.stage==5:
			if last.site!=s.site: compare+="   /   本局%s %d 分完工" % ["晚" if s.finished>last.finished else "早",absi(s.finished-last.finished)]
			elif last.facing!=s.facing: compare+="   /   本局入口改朝"+["南","东","北","西"][s.facing]
			elif last.pad!=s.first_padded: compare+="   /   本局"+("睡前加铺" if s.first_padded else "薄垫入睡")
			elif last.wet!=s.wet: compare+="   /   本局"+("烘干了衣服" if not s.wet else "没烘衣服")
		label(Vector2(x+40,y+466),"上一局    "+compare,19,muted)
	if game.lesson:
		label(Vector2(x+40,y+466),"进入森林后，自行选址、选构型。练习物资不会带入。",20,moss)
		button("retry","再练一次",x+358,y+509,226)
		button("forest","进入森林",x+600,y+509,244,true)
		return
	if game.unlocked and not game.details:
		button("switch","回到浅谷" if s.deep else "深入山谷",x+214,y+509,143)
	if s.survived() and s.day_num==1 and not game.details:
		button("day2","留守次夜",x+369,y+509,141)
	button("fresh","换张地图",x+522,y+509,148)
	button("retry","同图再试",x+682,y+509,162,true)
