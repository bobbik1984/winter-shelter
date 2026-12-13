extends Control
const Sim = preload("res://episode.gd")
const cfg = Sim.cfg
const Phase = Sim.Phase
const ink := Color("142633f4")
const muted := Color("c1d1d8")
const gold := Color("ffd18a")
const paper := Color("f3f5ec")
const glass := Color("142b39d8")
const accent := Color("f7bd6a")
var game
var s
var buttons := {}
var disabled: Array[Rect2] = []
var landmarks := []
var font := FontVariation.new()
var boxes := {}
var width := 0.0
var height := 0.0
var middle := 0.0

func _ready():
	font.base_font = load("res://assets/fonts/DejaVuSans.ttf")
	font.fallbacks = [load("res://assets/fonts/DroidSansFallbackFull.ttf")]

func label(at:Vector2, value:String, px:=22, color:=paper, centered:=false):
	if centered: at.x -= font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x/2
	draw_string(font,at,value,HORIZONTAL_ALIGNMENT_LEFT,-1,px,color)

func panel(rect:Rect2,color:=ink,r:=12):
	var key := str([color,r])
	if not boxes.has(key):
		var box := StyleBoxFlat.new()
		box.bg_color = color
		box.set_corner_radius_all(r)
		boxes[key] = box
	draw_style_box(boxes[key],rect)

func button(id:String,txt:String,x:float,y:float,w:float,primary:=false,disabled:=false):
	var rect := Rect2(x,y,w,62)
	panel(rect,Color("31424be6") if disabled else (accent if primary else glass),14)
	label(Vector2(x+w/2,y+39),txt,22,muted if disabled else (ink if primary else paper),true)
	if disabled: self.disabled.append(rect)
	else: buttons[id] = rect

func _draw():
	if not game: return
	s = game.s
	width = size.x
	middle = width/2
	height = size.y
	buttons.clear()
	disabled.clear()
	landmarks.clear()
	if game.paused:
		draw_rect(Rect2(Vector2.ZERO,size),Color("0b1c29bb"))
		panel(Rect2(middle-330,height/2-167,660,334))
		label(Vector2(middle,height/2-103),"隔 脊    /    暂停",32,gold,true)
		label(Vector2(middle,height/2-42),"点地面行走，横拖环绕，左下方滑动控制方向",23,paper,true)
		label(Vector2(middle,height/2+2),"WASD 移动    Q / E 环绕    空格 动手    P 探雪",21,muted,true)
		label(Vector2(middle,height/2+42),"捡枝快，伐树可反复劈柴。选址后就能生火。",22,muted,true)
		button("pause","返回山谷",middle-116,height/2+73,232,true)
		return
	if s.phase==Phase.REPORT:
		report()
		return
	panel(Rect2(24,22,306,78),ink,17)
	label(Vector2(45,71),Sim.clock(s.minute),34,paper)
	label(Vector2(169,55),"隔 脊    /    第一晚",17,gold)
	label(Vector2(169,82),"日落 "+Sim.clock(cfg.sunset) if s.minute<cfg.sunset else "天亮 "+Sim.clock(cfg.dawn),18,muted)
	button("mute","静音" if not game.muted else "有声",width-198,23,82)
	button("pause","暂停",width-106,23,82)
	if s.phase==Phase.FIELD: field()
	elif s.phase==Phase.PREVIEW: preview()
	else: night()
	if game.message_time>0 and s.phase in [Phase.FIELD,Phase.SLEEP]:
		var w := font.get_string_size(game.message,HORIZONTAL_ALIGNMENT_LEFT,-1,21).x+46
		var y := height-235 if s.phase==Phase.SLEEP else height-219
		panel(Rect2(middle-w/2,y,w,47),ink)
		label(Vector2(middle,y+31),game.message,21,gold,true)

func pin(p:Vector2,text:String,color:Color,alt:float):
	var cam:Camera3D = game.valley.camera
	var point:Vector2 = cam.unproject_position(game.valley.world(p)+Vector3.UP*alt)
	if point.x<68 or point.x>width-68 or point.y<140 or point.y>height-115: return
	if point.x<345 and point.y<(406 if (s.stage==5 or s.fire_end) else 310): return
	if color==paper and s.pos.distance_to(p)>cfg.range_m:
		# Keep the target tappable without labeling every visible resource.
		var c:=point+Vector2(0,9)
		draw_circle(c,7,glass)
		draw_circle(c,3.5,paper)
		landmarks.append([c,p])
		return
	var w := font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,19).x+30
	var rect := Rect2(point.x-w/2,point.y-33,w,38)
	panel(rect,glass,12)
	label(point+Vector2(0,-7),text,19,color,true)
	draw_line(point+Vector2(0,5),point+Vector2(0,17),ink,2)
	draw_circle(point+Vector2(0,18),4,color)
	landmarks.append([point+Vector2(0,-12),p])

func body(rate:float):
	var col:=Color("a8deff") if rate>0 else gold
	var drift:="降温" if rate>0 else ("回暖" if s.warmth<100 else "已暖足")
	if absf(rate)<0.05: drift="平稳"
	panel(Rect2(24,114,306,91),glass)
	label(Vector2(42,145),"%s  %d   %s %s" % [s.state_name(),roundi(s.warmth),"→" if drift in ["平稳","已暖足"] else ("↓" if rate>0 else "↑"),drift],22,col)
	draw_rect(Rect2(42,156,270,6),Color("566c78"))
	draw_rect(Rect2(42,156,2.7*s.warmth,6),col)
	label(Vector2(42,191),"衣湿 %d%%     体力 %d" % [roundi(s.wet*100),roundi(s.stamina)],19,muted)

func camp_actions():
	var have:Vector3i=s.pack+s.pile
	var need:=Sim.items((s.fuel_cost()-have).max(Vector3i.ZERO))
	var fire: String="添柴" if s.flame() else ("复燃" if s.fire_end else "生火")
	var cost:=Sim.items(s.fuel_cost())
	button("fire",fire+" · "+("缺"+need if need else cost),width-560,height-91,268,false,not need.is_empty())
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
	if not s.padded:
		x-=142
		button("pad","加铺 · 1草",x,height-91,142,false,have.y<1)
	if not s.shielded and s.wind()>0:
		button("shield","挡风 · 1柴1草",width-265,height-168,239,false,have.x<cfg.baffle_cost.x or have.y<cfg.baffle_cost.y)
	if s.flame() and s.flame()<(cfg.dry_minutes if s.wet>0 else cfg.bask_minutes):
		label(Vector2(width-495,height-115),"火将熄灭，先添柴",20,gold)

func field():
	var arrow := cfg.wind_from.rotated(game.valley.yaw+PI)
	var hub := Vector2(width-330,54)
	panel(Rect2(width-370,23,158,62),glass)
	draw_line(hub-arrow*18,hub+arrow*18,gold,3,true)
	for k in [-1,1]: draw_line(hub+arrow*18,hub+arrow.rotated(k*0.6)*4,gold,3,true)
	label(hub+Vector2(25,8),"挡风%d%%" % roundi(100*(1-s.local_wind(s.pos))),18)
	var focus := ""
	if s.site<0:
		focus = "点林边或坡脚，探雪留标记" if s.probes.size()<2 else "林边近柴，坡脚雪深。选一处扎营"
	elif s.stage<5:
		var need := Sim.items((s.remaining()-s.pile-s.pack).max(Vector3i.ZERO))
		focus = "施工 %d / 5    %s" % [s.stage, "还需 "+need if need else "材料已齐，回工地继续"]
	elif s.blocked: focus = "风雪堵口，回营地疏通"
	elif s.at_camp(): focus = "先烤火回暖，或查看铺位" if s.warmth<=cfg.wake_at else "靠近门火回暖，准备好再睡"
	else: focus = "点营地标记回到铺位"
	var wood:int=s.resource()
	if s.warmth<=cfg.critical: focus="极冷！尽快生火取暖"
	elif s.standing(wood) and s.site>=0 and s.shadow(cfg.camps[s.site],cfg.resources[wood][0],cfg.snag_shadow)>0:
		focus="这棵枯树替营地挡风，砍倒后风会变大"
	elif s.minute>=cfg.nightfall and s.stage<5 and s.site>=0: focus="夜间施工较慢  ·  可先在工地生火" if not s.fire_end else "继续施工，或留在火边守夜"
	elif s.minute>=cfg.sunset and s.site<0: focus="先探雪选址，生火后仍可施工"
	elif s.minute>=cfg.sunset and s.stage<5 and s.site>=0 and not s.fire_end: focus="柴和桦皮带回工地，封顶前也能生火"
	elif s.minute>=cfg.sunset-cfg.late_warning and s.minute<cfg.sunset: focus="日落后施工变慢，天黑仍能行动"
	elif s.stamina<cfg.tired_at: focus="疲惫，施工变慢  ·  烤火或睡觉恢复"
	var w := font.get_string_size(focus,HORIZONTAL_ALIGNMENT_LEFT,-1,21).x+40
	panel(Rect2(middle-w/2,29,w,49),glass)
	label(Vector2(middle,61),focus,21,paper,true)
	for i in 2:
		if s.site>=0 and s.site!=i: continue
		var title:String = ["林边","坡脚"][i]
		if s.site==i and s.stage==5 and s.nearby()==i: continue
		if s.site==i: title = Sim.NAMES[i]
		if s.probes.has(i) and s.site<0: title += " %.2fm · 挡风%d%%" % [s.probes[i],roundi(100*(1-s.local_wind(cfg.camps[i])))]
		pin(cfg.camps[i],title,gold,(3.32 if i==1 else 2.12) if s.site==i else 1.86)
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
	var bag:="背包  %d 柴   %d 草   %d 皮" % [s.pack.x,s.pack.y,s.pack.z]
	panel(Rect2(24,215,306,82 if s.site>=0 else 46),glass)
	label(Vector2(42,246),bag,20)
	if s.site>=0:
		label(Vector2(42,281),"营地  %d 柴   %d 草   %d 皮" % [s.pile.x,s.pile.y,s.pile.z],20,gold)
	if s.stage==5 or s.fire_end:
		panel(Rect2(24,306,306,83),glass)
		var burn:String=s.fire_name()
		if s.flame(): burn+="  ·  "+Sim.clock(s.fire_end)+" 转余烬"
		label(Vector2(42,339),burn,21,gold)
		label(Vector2(42,374),"工地可取暖  ·  尚未封顶" if s.stage<5 else "铺位 %+.1f°C    %s" % [s.bed_c(),("升温" if s.heat+0.03<s.target_heat(s.minute) else ("降温" if s.heat>s.target_heat(s.minute)+0.03 else "平稳"))],20)
	if game.stick>=0:
		draw_circle(game.stick_start,72,Color("10242e60"))
		draw_circle(game.stick_start+game.stick_axis*60,29,paper)
	if game.task:
		var what:String = {"survey":"测量雪深","collect":s.verb(s.resource()) if game.task=="collect" else "采集","watch":"守火中","build":"施工中","bask":"火边取暖","dry":"烘干衣物","shield":"加固挡风侧"}[game.task]
		panel(Rect2(middle-120,height-112,240,70))
		label(Vector2(middle,height-78),what,23,paper,true)
		draw_rect(Rect2(middle-92,height-61,184*(1-game.left/game.task_span),4),gold)
		return
	if game.direction!=Vector2.ZERO: return
	if s.site<0 and s.probes.is_empty():
		panel(Rect2(24,height-84,416,58),glass)
		label(Vector2(45,height-47),"点地面行走   ·   横拖环绕   ·   近处探雪",20)
	var id:String = game.context()
	var primary := ""
	match id:
		"survey": primary = "探雪"
		"collect": primary = "%s · %d分" % [s.verb(s.resource()),s.harvest_time(s.resource())]
		"preview": primary = "预览"+Sim.NAMES[s.nearby()]
		"build": primary = Sim.STEPS[s.site][s.stage]+"  %d分" % s.duration(s.minute,s.stage)
		"unload": primary = "卸下材料"
		"bed": primary = "查看铺位"
	button(id,primary,width-276,height-91,250,true)
	if id!="survey" and s.stage<5 and not s.at_camp(): button("survey","探雪",width-414,height-91,123)
	if s.at_camp(): camp_actions()

func preview():
	panel(Rect2(24,125,390,306))
	label(Vector2(48,173),Sim.NAMES[s.site],29,gold)
	label(Vector2(48,215),"施工约 %d 分   ·   五道工序" % s.estimate(),22)
	label(Vector2(48,253),"需要 "+Sim.items(s.remaining()),22)
	label(Vector2(48,294),"入口朝"+["南","东","北","西"][s.facing]+"   /   "+["侧风","背风","侧风","迎风"][s.facing],22)
	label(Vector2(48,335),s.wind_label(cfg.camps[s.site])+" · 完工燃时 %d 分" % s.burn_span(),20,gold)
	label(Vector2(48,383),"开口可借门火，记得备柴" if not s.site else "高床留热，门火间接增温",21,muted)
	button("back","返回",24,height-92,150)
	button("turn","转动入口",width-446,height-92,184)
	button("confirm","在这里开工",width-246,height-92,222,true)

func night():
	var f:Dictionary=s.facts()
	body(f.rate)
	var y:=height-177
	panel(Rect2(24,y,width-48,155),ink,18)
	var title:String="睡前检查" if s.phase==Phase.BED else ("熟睡中" if s.phase==Phase.SLEEP else s.wake_reason)
	if f.cause and not s.blocked and s.phase!=Phase.SLEEP: title+="  ·  "+f.cause
	label(Vector2(46,y+37),title,24,gold)
	var sign:="升温" if s.target_heat(s.minute)>s.heat+0.03 else ("降温" if s.heat>s.target_heat(s.minute)+0.03 else "平稳")
	label(Vector2(46,y+73),"铺位 %+.1f°C %s   ·   保暖 %+.1f / 时" % [s.bed_c(),sign,-f.rate],22)
	var info:String=s.heat_text()+"   ·   "+("厚垫" if s.padded else "薄垫")+"   ·   %d 柴" % s.pile.x
	label(Vector2(46,y+108),info,20,muted)
	var hint:String="火弱时可起身添柴，铺位会慢慢回暖"
	if s.phase==Phase.BED:
		hint="按当前条件，预计可睡到天亮" if s.forecast<0 else ("按当前条件，约 "+Sim.clock(s.forecast)+" 会冷醒")
		if s.blocked: hint="风雪堵口，先疏通再睡"
		elif s.warmth<=cfg.critical: hint="极冷，先在火边回暖"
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
	label(Vector2(x+44,y+58),"隔 脊    /    "+Sim.clock(s.minute)+"    ·    营地记录",21,muted)
	label(Vector2(x+44,y+124),s.result,44,gold)
	if s.rest_minutes>0 or s.asleep:
		label(Vector2(x+300,y+117),"%s     最低 %d     冷醒 %d 次" % [Sim.NAMES[s.site],roundi(s.low),s.wakes],23)
		if game.details:
			if s.events.size()>10: button("page","翻页  %d / %d" % [game.page+1,ceili(s.events.size()/10.0)],x+243,y+509,188)
			for i in mini(10,s.events.size()-game.page*10):
				label(Vector2(x+44+(i/5)*366,y+190+(i%5)*47),s.events[i+game.page*10],19)
		else:
			var f:Dictionary = s.report_facts()
			label(Vector2(x+44,y+194),Sim.clock(s.asleep)+"    入睡    ·    营地在 "+Sim.clock(s.finished)+" 完工",23)
			label(Vector2(x+44,y+248),Sim.clock(f.minute if s.wakes else s.low_time)+"    "+("第一次冷醒" if s.wakes else "最低保暖")+"    ·    "+f.heat,23)
			label(Vector2(x+44,y+298),"睡时有火 %.1f 小时  ·  铺位少损 %.1f 点  ·  火边回暖 %.1f 点" % [s.heated_minutes/60.0,s.saved_heat,s.warmed_outside],22,muted)
			label(Vector2(x+44,y+358),"睡了 %.1f 小时    ·    起身 %d 次    ·    剩下 %d 份柴" % [s.rest_minutes/60.0,s.trips,s.pile.x],22)
		button("details","看概览" if game.details else "整夜记录",x+44,y+509,180)
	else:
		label(Vector2(x+44,y+210),"未入睡  ·  完工 %d / 5  ·  最低保暖 %d" % [s.stage,roundi(s.low)],25)
		label(Vector2(x+44,y+270),"守火 %.1f 小时  ·  火边回暖 %.1f 点  ·  剩余体力 %d" % [s.watch_time/60.0,s.warmed_outside,roundi(s.stamina)],23)
	label(Vector2(x+44,y+418),s.advice(),23,gold)
	if game.previous:
		var last:Dictionary=game.previous
		var compare:String=last.result
		if last.stage==5: compare+="  ·  "+Sim.NAMES[last.site]+"  最低 %d  冷醒 %d 次" % [roundi(last.low),last.wakes]
		if last.stage==5 and s.stage==5:
			if last.site!=s.site: compare+="   /   本局%s %d 分完工" % ["晚" if s.finished>last.finished else "早",absi(s.finished-last.finished)]
			elif last.facing!=s.facing: compare+="   /   本局入口改朝"+["南","东","北","西"][s.facing]
			elif last.pad!=s.padded: compare+="   /   本局"+("加铺了床垫" if s.padded else "没加铺床垫")
			elif last.wet!=s.wet: compare+="   /   本局"+("烘干了衣服" if not s.wet else "没烘衣服")
		label(Vector2(x+44,y+466),"上一局    "+compare,19,muted)
	button("retry","同图再试",x+519,y+509,244,true)
