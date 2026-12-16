extends "res://trail_hud.gd"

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
		panel(Rect2(middle-330,height/2-167,660,334))
		label(Vector2(middle,height/2-103),"隔 脊    /    0.7.0-ridge",32,gold,true)
		label(Vector2(middle,height/2-42),"点地行走，横拖环绕，竖拖远近，左下控制方向",23,paper,true)
		label(Vector2(middle,height/2+2),"WASD 移动    Q / E 环绕    空格 动手    P 探雪",21,muted,true)
		label(Vector2(middle,height/2+42),"野外火暖身，门火暖床。越背风，柴越耐烧。",22,muted,true)
		if game.unlocked and s.minute==cfg.start and not game.task and s.phase==Phase.FIELD:
			button("switch","回到浅谷" if s.deep else "深入山谷",middle-243,height/2+73,232)
			button("pause","继续",middle+10,height/2+73,232,true)
		else: button("pause","返回山谷",middle-116,height/2+73,232,true)
		return
	if s.phase==Phase.REPORT:
		report()
		return
	header()
	if s.phase==Phase.FIELD: field()
	elif s.phase==Phase.PREVIEW: preview()
	else: night()
	if game.message_time>0 and s.phase in [Phase.FIELD,Phase.SLEEP]:
		var w := font.get_string_size(game.message,HORIZONTAL_ALIGNMENT_LEFT,-1,21).x+46
		var y := height-235 if s.phase==Phase.SLEEP else height-219
		panel(Rect2(middle-w/2,y,w,47),ink)
		label(Vector2(middle,y+31),game.message,21,gold,true)

# Project the same radius used by nearby(), following the snow under the ring.
func site_ring(i:int):
	var cam:Camera3D=game.valley.camera
	var center:Vector2=cfg.camps[i]
	if not cam.is_position_in_frustum(game.valley.world(center)): return
	var inside:bool=s.nearby()==i
	var tint:=gold if inside else Color(gold,0.76)
	var steps:=64
	var last:=Vector2.ZERO
	for j in steps+1:
		var ground:Vector2=center+Vector2.from_angle(TAU*j/steps)*cfg.range_m
		var point:=cam.unproject_position(game.valley.world(ground))
		if j and (inside or j%2) and point.y>110 and point.y<height-105:
			draw_line(last,point,Color(ink,0.58),4,true)
			draw_line(last,point,tint,2,true)
		last=point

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
	button("fire","门外无火位" if not s.fire_space else fire+" · "+("缺"+need if need else cost),width-560,height-91,268,false,not need.is_empty() or not s.fire_space)
	var x:=width-575
	if s.blocked:
		x-=160
		button("clear","疏通风口",x,height-91,160,true)
		x-=14
	if s.flame():
		x-=158
		button("bask","烤火 %d分" % cfg.bask_minutes,x,height-91,158,s.warmth<=cfg.wake_at,s.flame()<cfg.bask_minutes)
		x-=14
		if s.wet>0:
			x-=158
			button("dry","烘衣 %d分" % cfg.dry_minutes,x,height-91,158,false,s.flame()<cfg.dry_minutes)
			x-=14
	if s.flame() and s.minute>=cfg.sunset:
		var span:=mini(cfg.watch_minutes,mini(s.flame(),cfg.dawn-s.minute))
		button("watch","守火 %d分 · 耗体力" % span,width-503,height-168,220)
	if s.stage<5: return
	if s.site>=2 and not s.reflector and s.fire_space:
		button("wall","反射墙 · %d柴 %d分" % [cfg.wall_logs,cfg.wall_minutes],width-736,height-168,220,false,have.x<cfg.wall_logs)
	if not s.padded:
		x-=142
		button("pad","加铺 · 1草",x,height-91,142,false,have.y<1)
	if not s.shielded and s.wind()>0:
		button("shield","挡风 · 1柴1草",width-265,height-168,239,false,have.x<cfg.baffle_cost.x or have.y<cfg.baffle_cost.y)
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

func field():
	icon_key("map","map",width-202)
	var arrow:=ground_direction(game.valley.world(s.pos),-cfg.wind_from)
	var hub := Vector2(width-371,54)
	panel(Rect2(width-411,24,163,60),glass,32)
	direction_arrow(hub-arrow*18,hub+arrow*18,gold,3)
	label(hub+Vector2(25,8),"挡风%d%%" % roundi(100*(1-s.local_wind(s.pos))),18)
	var focus := ""
	if s.site<0:
		focus="停下可修建 · 地名是推荐点"
		if s.measured(s.pos): focus="已测 %.2f 米 · 可在脚下修建" % Sim.depth(s.pos)
		for log_at in cfg.log_sites:
			if log_at.distance_to(s.pos)<=cfg.layout_radius: focus="附近有倒木 · 修建时选倒木棚"
	elif s.stage<5:
		var need := Sim.items((s.remaining()-s.pile-s.pack).max(Vector3i.ZERO))
		focus = "施工 %d / 5    %s" % [s.stage, "还需 "+need if need else ("材料已齐" if s.at_camp() else "材料已齐，回工地继续")]
	elif s.blocked: focus = "风雪堵口，回营地疏通"
	elif s.at_camp() and s.warmth<=cfg.wake_at: focus = "先烤火回暖"
	var wood:int=s.resource()
	if s.warmth<=cfg.critical: focus="极冷！尽快生火取暖"
	elif s.pack.x+s.pack.y+s.pack.z==cfg.capacity and not s.at_camp():
		focus="背包已满，回营卸料" if s.site>=0 else "背包已满，先去选址"
	elif s.standing(wood) and s.site>=0 and s.shadow(s.center(),cfg.resources[wood][0],cfg.snag_shadow)>0:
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
	if focus and (game.direction==Vector2.ZERO or alarm):
		var w := font.get_string_size(focus,HORIZONTAL_ALIGNMENT_LEFT,-1,21).x+40
		panel(Rect2(middle-w/2,29,w,49),glass,26)
		label(Vector2(middle,61),focus,21,alert if alarm and not alarm.begins_with("已背风") else paper,true)
	for i in ([s.site] if s.site>=0 else [0,1]):
		if s.site<0: site_ring(i)
		var title:String = Sim.site_label(i)
		if s.site==i and s.at_camp(): continue
		if s.site==i: title = Sim.NAMES[i]
		if s.probes.has(i) and s.site<0: title += " · %.2fm" % s.probes[i]
		pin(s.center() if s.site==i else cfg.camps[i],title,gold,(3.32 if i==1 else 2.12) if s.site==i else 1.86)
	if s.site<0:
		for log_at in cfg.log_sites:
			if log_at.distance_to(s.pos)<cfg.camera_follow_start: pin(log_at,"横倒木",paper,1.58)
	var nearest := [-1,-1,-1]
	for i in s.stock.size():
		if s.stock[i]<=0: continue
		var kind:int = cfg.resources[i][1]
		var j:int = nearest[kind]
		if j<0 or s.pos.distance_to(cfg.resources[i][0])<s.pos.distance_to(cfg.resources[j][0]):
			nearest[kind] = i
	for i in s.stock.size():
		var item:Array = cfg.resources[i]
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
	if game.task:
		var what:String = {"survey":"测量雪深","collect":s.verb(s.resource()) if game.task=="collect" else "采集","watch":"守火中","build":"施工中","bask":"火边取暖","dry":"烘干衣物","shield":"加固挡风侧","wall":"立反射墙"}[game.task]
		if game.task=="build": what=s.step_name()
		panel(Rect2(middle-120,height-112,240,70))
		label(Vector2(middle,height-78),what,23,paper,true)
		draw_rect(Rect2(middle-92,height-61,184*(1-game.left/game.task_span),4),gold)
		return
	if game.direction!=Vector2.ZERO: return
	if s.site<0 and s.samples.is_empty() and s.walked<cfg.return_hint and not s.deep:
		var hint:="点地行走  ·  横拖环绕  ·  竖拖远近"
		var w:=font.get_string_size(hint,HORIZONTAL_ALIGNMENT_LEFT,-1,19).x+48
		panel(Rect2(24,height-84,w,58),glass,30)
		label(Vector2(24+w/2,height-47),hint,19,paper,true)
	var id:String = game.context()
	var primary := ""
	match id:
		"survey": primary = "探雪 · "+Sim.LOCATIONS[s.nearby()] if s.site<0 and s.nearby()>=0 else "探雪 · 脚下"
		"collect": primary = "%s · %d分" % [s.verb(s.resource()),s.harvest_time(s.resource())]
		"preview": primary = "修建 · "+Sim.KINDS[s.nearby()]
		"build": primary = s.step_name()+"  %d分" % s.duration(s.minute,s.stage)
		"unload": primary = "卸下材料"
		"bed": primary = "查看铺位"
	button(id,primary,width-276,height-91,250,true)
	var secondary:bool=id=="collect" and s.stage<5 and not s.at_camp()
	if s.site<0 and id!="preview":
		button("preview" if id=="collect" else "place","修建",width-414,height-91,123)
		secondary=true
		if id=="collect": button("survey","探雪",width-414,height-169,123)
	elif secondary: button("survey","探雪",width-414,height-91,123)
	if s.at_camp():
		if id=="collect":
			var also:="unload" if s.pack!=Vector3i.ZERO else ("bed" if s.stage==5 else "build")
			button(also,{"bed":"查看铺位","unload":"卸下材料","build":"继续施工"}[also],width-264,height-236,238)
		if s.stage<5:
			var cost:=Sim.items(s.cost_at(s.stage))
			var need:=Sim.items((s.cost_at(s.stage)-s.pile-s.pack).max(Vector3i.ZERO))
			var hint:="缺 "+need if need else ("消耗 "+cost if cost else "无需材料")
			panel(Rect2(width-276,height-160,250,58),glass,14)
			label(Vector2(width-151,height-136),hint,18,gold if need else paper,true)
			for step in 5:
				draw_rect(Rect2(width-259+step*44,height-122,39,5),gold if step<s.stage else (frost if step==s.stage else rim))
		camp_actions()
	else:
		var pit:Vector2=s.nearest_fire()
		var cost:Vector3i=s.trail_cost()
		var need:=Sim.items((cost-s.pack).max(Vector3i.ZERO))
		var left:float=width-(692 if secondary else 560)
		button("trailfire",("添柴" if pit.is_finite() else ("生火" if need else "野外生火"))+" · "+("缺"+need if need else Sim.items(cost)),left,height-91,266,false,not need.is_empty())
		if pit.is_finite():
			button("trailrest","烤火 · 余 %d分" % (s.trail_fires[pit]-s.minute),left,height-169,266,true)

func preview():
	var cam:Camera3D=game.valley.camera
	var origin:Vector3=game.valley.shelter.global_position
	var center:=cam.unproject_position(origin)
	var outward:=ground_direction(origin,s.entrance_axis())
	var downwind:=ground_direction(origin,-cfg.wind_from)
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
	for i in Sim.KINDS.size():
		button("kind"+str(i),Sim.KINDS[i],24,112+i*73,164,i==s.site)
	panel(Rect2(width-292,112,268,206),glass,18)
	var depth_text:="积雪待测"
	if s.measured(s.center()): depth_text="雪 %.2f m" % Sim.depth(s.center())
	label(Vector2(width-270,148),depth_text+" · 坡 %.0f°" % Sim.slope(s.center()),20)
	label(Vector2(width-270,182),s.wind_label(s.center()),20,frost)
	label(Vector2(width-270,216),"%d 分 · " % s.estimate()+Sim.items(s.remaining()),19)
	var desc:="可借树 · 省一根柴" if s.support.is_finite() else "空地需立柱"
	if s.site==3: desc="沿横干固定入口"
	if s.site<2: desc="下挖 %.2f m" % s.footing if s.footing else "探雪后估算开挖"
	if s.site==0 and s.footing: desc+=" · "+("补墙" if s.footing<cfg.dry_wall else "借雪壁")
	label(Vector2(width-270,250),desc,19,gold)
	label(Vector2(width-270,286),"门火约 %d 分" % s.burn_span() if s.fire_space else "门火位被挡",19,muted if s.fire_space else alert)
	var info:String=issue if issue else "拖动选址 · 白点是脚下 · 半径 %d 米" % cfg.layout_radius
	panel(Rect2(middle-223,height-161,446,51),ink,22)
	label(Vector2(middle,height-128),info,21,tint,true)
	button("back","取消",24,height-92,134)
	button("origin","回到脚下",172,height-92,155)
	if s.site!=3: button("turn","转动入口",width-446,height-92,184)
	if s.site<2 and not s.measured(s.center()):
		button("probe","此处探雪 · %d分" % cfg.survey_minutes,width-246,height-92,222,true)
	else: button("confirm","确认营址",width-246,height-92,222,true,not issue.is_empty())

func night():
	var f:Dictionary=s.facts()
	body(f.rate)
	var y:=height-177
	panel(Rect2(24,y,width-48,155),ink,18)
	var title:String="睡前检查" if s.phase==Phase.BED else ("熟睡中" if s.phase==Phase.SLEEP else s.wake_reason)
	if f.cause and not s.blocked and s.phase==Phase.WAKE: title+="  ·  "+f.cause
	label(Vector2(46,y+37),title,24,gold)
	var sign:="升温" if s.target_heat(s.minute)>s.heat+0.03 else ("降温" if s.heat>s.target_heat(s.minute)+0.03 else "平稳")
	label(Vector2(46,y+73),"铺位 %+.1f°C %s   ·   保暖 %+.1f / 时" % [s.bed_c(),sign,-f.rate],22)
	var info:String=s.heat_text()+"   ·   "+("厚垫" if s.padded else "薄垫")+"   ·   %d 柴" % s.pile.x
	label(Vector2(46,y+108),info,20,muted)
	var hint:String="火弱时可起身添柴，铺位会慢慢回暖"
	if s.phase==Phase.BED:
		hint=Sim.cold_text(s.forecast)
		if s.blocked: hint="风雪堵口，先疏通再睡"
		elif s.warmth<=cfg.critical: hint="极冷，先在火边回暖"
		elif s.pad_before: hint=s.pad_before+"  →  "+hint
		elif not s.padded and not s.pile.y: hint+="  ·  加铺还缺 1 份垫料"
		if s.pad_option:
			var left:=width-795
			draw_line(Vector2(left-18,y+25),Vector2(left-18,y+128),rim,2)
			label(Vector2(left+153,y+49),"加铺后  ·  "+Sim.cold_text(s.pad_forecast),20,frost,true)
			button("bed_pad","加铺 · 1 草 / %d 分" % cfg.bed_minutes,left,y+66,306)
		button("back","回到营地",width-431,y+47,170)
		button("sleep","入睡",width-242,y+47,193,true)
	elif s.phase==Phase.WAKE:
		hint="出门可添柴、烤火、烘衣或加铺"
		if s.blocked: hint="通风口堵住了，先清理积雪"
		elif s.warmth<=cfg.critical: hint="极冷，继续睡可能失温"
		elif s.stamina<cfg.activity_cost: hint="体力不足，起身到火边回暖"
		elif s.pile.x==0: hint="没有备柴，起身后可在附近收集"
		button("up","起身照料",width-646,y+47,165,not s.blocked)
		if s.blocked:
			button("clear","疏通 %d分" % cfg.clear_minutes,width-467,y+47,160,true)
		else:
			button("warm","活动 %d分" % cfg.exercise_minutes,width-467,y+47,160,false,s.stamina<cfg.activity_cost)
		button("rest","继续睡",width-293,y+47,152)
		if s.fire_end and not s.blocked:
			button("wood","添柴烤火 · 1柴 / %d分" % (cfg.ignition_minutes+cfg.bask_minutes),width-501,y-81,312,false,s.pile.x<1)
	elif s.phase==Phase.SLEEP:
		button("up","起身照料",width-258,y+47,206,true)
		var span:float=maxi(1,cfg.dawn-s.asleep)
		var left:float=width-659
		var bar:=352.0
		var now:float=left+bar*(s.minute-s.asleep)/span
		var until:float=left+bar*clampf((s.fire_end-s.asleep)/span,0,1)
		label(Vector2(left,y+56),Sim.clock(s.asleep)+" 入睡",18,muted)
		label(Vector2(left+bar-94,y+56),Sim.clock(cfg.dawn)+" 天亮",18,muted)
		draw_line(Vector2(left,y+80),Vector2(left+bar,y+80),Color("516673"),6)
		if s.flame(): draw_line(Vector2(now,y+80),Vector2(until,y+80),gold,6)
		draw_line(Vector2(left,y+80),Vector2(now,y+80),Color("92c9eb"),6)
		draw_circle(Vector2(now,y+80),8,paper)
		label(Vector2(left,y+116),"门火还可烧 %d 分" % s.flame() if s.flame() else s.fire_name(),19,gold)
		if game.details: hint="查看明细时暂停，收起后继续"
	label(Vector2(46,y+139),hint,19,gold)
	button("details","收起" if game.details else "热量明细",width-186,109,162)
	if game.details:
		panel(Rect2(width-353,180,329,268))
		var row:=216
		for key in f.terms:
			label(Vector2(width-329,row),key,20,muted)
			label(Vector2(width-139,row),"− %.1f" % f.terms[key],20)
			row+=34
		label(Vector2(width-329,row),"门火补偿    + %.1f / 时" % f.fire,20,gold)
		label(Vector2(width-329,row+35),"铺位为模拟温度，保暖上限 100",18,muted)

func report():
	draw_rect(Rect2(Vector2.ZERO,size),Color("0a1d2ca4"))
	var x := middle-405
	var y := height/2-305
	panel(Rect2(x,y,810,610),ink,24)
	label(Vector2(x+44,y+58),("深 谷" if s.deep else "浅 谷")+"    /    "+Sim.clock(s.minute)+"    ·    营地记录",21,muted)
	label(Vector2(x+500,y+58),"足迹 %d 米   ·   探访 %d 处" % [roundi(s.walked),s.discovered.size()],19,moss)
	label(Vector2(x+44,y+124),s.result,44,gold)
	if s.rest_minutes>0 or s.asleep:
		label(Vector2(x+300,y+117),"%s     最低 %d     冷醒 %d 次" % [Sim.NAMES[s.site],roundi(s.low),s.wakes],23)
		if game.details:
			if s.events.size()>10: button("page","翻页  %d / %d" % [game.page+1,ceili(s.events.size()/10.0)],x+243,y+509,188)
			for i in mini(10,s.events.size()-game.page*10):
				label(Vector2(x+44+(i/5)*366,y+180+(i%5)*44),s.events[i+game.page*10],19)
		else:
			var f:Dictionary = s.report_facts()
			label(Vector2(x+44,y+194),Sim.clock(s.asleep)+"    入睡    ·    营地在 "+Sim.clock(s.finished)+" 完工",23)
			label(Vector2(x+44,y+248),s.cold_summary() if s.wakes else Sim.clock(s.low_time)+"    最低保暖    ·    "+f.heat,22)
			if s.wakes and f.cause:
				label(Vector2(x+44,y+298),"冷醒时额外散热最多的是"+f.cause+"  ·  每小时多损失 %.1f 点" % f.terms[f.cause],21,frost)
			else:
				label(Vector2(x+44,y+298),"睡时有火 %.1f 小时  ·  铺位少损 %.1f 点  ·  火边回暖 %.1f 点" % [s.heated_minutes/60.0,s.saved_heat,s.warmed_outside],22,muted)
			if s.site>=2:
				label(Vector2(x+44,y+328),"入口挡风 %d%% · 反射墙回热 %.1f 小时" % [roundi(100*(1-s.wind())),s.wall_minutes_hot/60.0],18,moss)
			label(Vector2(x+44,y+358),"睡了 %.1f 小时   ·   活动 %d 次   ·   出门 %d 次   ·   剩 %d 柴" % [s.rest_minutes/60.0,s.efforts,s.trips,s.pile.x],22)
		button("details","看概览" if game.details else "整夜记录",x+44,y+509,180)
	else:
		label(Vector2(x+44,y+210),"未入睡  ·  完工 %d / 5  ·  最低保暖 %d" % [s.stage,roundi(s.low)],25)
		label(Vector2(x+44,y+270),"守火 %.1f 小时  ·  火边回暖 %.1f 点  ·  剩余体力 %d" % [s.watch_time/60.0,s.warmed_outside,roundi(s.stamina)],23)
	if game.details and s.night_curve.size()>1:
		var graph:=Rect2(x+46,y+408,718,63)
		var points:=PackedVector2Array()
		for i in s.night_curve.size():
			points.append(graph.position+Vector2(graph.size.x*i/(s.night_curve.size()-1),graph.size.y*(1-s.night_curve[i]/100.0)))
		var threshold:float=graph.end.y-graph.size.y*cfg.wake_at/100.0
		draw_dashed_line(Vector2(graph.position.x,threshold),Vector2(graph.end.x,threshold),muted,1.5,6)
		draw_polyline(points,frost,2.4,true)
		if s.wakes: draw_circle(points[clampi(s.first_cold.minute-s.asleep,0,points.size()-1)],6,gold)
		label(Vector2(x+44,y+396),"保暖变化  ·  虚线是冷醒线"+("  ·  金点是首次冷醒" if s.wakes else ""),18,muted)
	else:
		label(Vector2(x+44,y+418),s.advice(),21,gold)
	if game.previous and not game.details:
		var last:Dictionary=game.previous
		var compare:String=last.result
		if last.stage==5: compare+="  ·  "+Sim.NAMES[last.site]+"  最低 %d  冷醒 %d 次" % [roundi(last.low),last.wakes]
		if last.stage==5 and s.stage==5:
			if last.site!=s.site: compare+="   /   本局%s %d 分完工" % ["晚" if s.finished>last.finished else "早",absi(s.finished-last.finished)]
			elif last.facing!=s.facing: compare+="   /   本局入口改朝"+["南","东","北","西"][s.facing]
			elif last.pad!=s.first_padded: compare+="   /   本局"+("睡前加铺" if s.first_padded else "薄垫入睡")
			elif last.wet!=s.wet: compare+="   /   本局"+("烘干了衣服" if not s.wet else "没烘衣服")
		label(Vector2(x+44,y+466),"上一局    "+compare,19,muted)
	if game.unlocked and not game.details:
		button("switch","回到浅谷" if s.deep else "深入山谷",x+261,y+509,226)
	button("retry","同图再试",x+519,y+509,244,true)
