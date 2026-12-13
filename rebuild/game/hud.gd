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
		label(Vector2(middle,height/2+42),"枯木取柴，草穗铺床，白桦剥皮。回旗边卸料。",22,muted,true)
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
		var y := height-219 if s.phase==Phase.SLEEP else height-204
		panel(Rect2(middle-w/2,y,w,47),ink)
		label(Vector2(middle,y+31),game.message,21,gold,true)

func pin(p:Vector2,text:String,color:Color,alt:float):
	var cam:Camera3D = game.valley.camera
	var point:Vector2 = cam.unproject_position(game.valley.world(p)+Vector3.UP*alt)
	if point.x<68 or point.x>width-68 or point.y<140 or point.y>height-115: return
	if point.x<320 and point.y<(285 if s.flame() else (234 if s.site>=0 else 177)): return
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

func field():
	var arrow := cfg.wind_from.rotated(game.valley.yaw+PI)
	var hub := Vector2(width-330,54)
	panel(Rect2(width-370,23,158,62),glass)
	draw_line(hub-arrow*18,hub+arrow*18,gold,3,true)
	for k in [-1,1]: draw_line(hub+arrow*18,hub+arrow.rotated(k*0.6)*4,gold,3,true)
	label(hub+Vector2(36,8),"西风",22)
	var focus := ""
	if s.site<0:
		focus = "走到旗边探雪，比较林边和坡脚" if s.probes.size()<2 else "林边近柴，坡脚雪深。选一处扎营"
	elif s.stage<5:
		var need := Sim.items((s.remaining()-s.pile-s.pack).max(Vector3i.ZERO))
		focus = "施工 %d / 5    %s" % [s.stage, "还需 "+need if need else "材料已齐，回工地继续"]
	else: focus = "回床边查看保暖，或再备些柴和干草"
	var w := font.get_string_size(focus,HORIZONTAL_ALIGNMENT_LEFT,-1,21).x+40
	panel(Rect2(middle-w/2,29,w,49),glass)
	label(Vector2(middle,61),focus,21,paper,true)
	for i in 2:
		if s.site>=0 and s.site!=i: continue
		var title:String = ["林边","坡脚"][i]
		if s.site==i and s.stage==5 and s.nearby()==i: continue
		if s.site==i: title = Sim.NAMES[i]
		if s.probes.has(i): title += "  %.2f m" % s.probes[i]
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
			pin(item[0],Sim.MATERIAL[item[1]],paper,[0.89,1.06,2.59][item[1]])
	var bag := "背包  %d 柴   %d 草   %d 皮" % [s.pack.x,s.pack.y,s.pack.z]
	panel(Rect2(24,116,275,46),glass)
	label(Vector2(42,147),bag,20)
	if s.site>=0:
		panel(Rect2(24,169,275,46),glass)
		label(Vector2(42,200),"营地  %d 柴   %d 草   %d 皮" % [s.pile.x,s.pile.y,s.pile.z],20,gold)
	if game.stick>=0:
		draw_circle(game.stick_start,72,Color("10242e60"))
		draw_circle(game.stick_start+game.stick_axis*60,29,paper)
	if game.task:
		var what:String = {"survey":"测量雪深","collect":"收集材料","build":"施工中"}[game.task]
		panel(Rect2(middle-120,height-112,240,70))
		label(Vector2(middle,height-78),what,23,paper,true)
		draw_rect(Rect2(middle-92,height-61,184*(1-game.left/(1.15 if game.task=="build" else 0.64)),4),gold)
		return
	if game.direction!=Vector2.ZERO: return
	if s.site<0 and s.probes.is_empty():
		panel(Rect2(24,height-84,416,58),glass)
		label(Vector2(45,height-47),"点地面行走   ·   横拖环绕   ·   旗边探雪",20)
	var id:String = game.context()
	var primary := ""
	match id:
		"survey": primary = "探雪"
		"collect": primary = "采集"+Sim.MATERIAL[cfg.resources[s.resource()][1]]
		"preview": primary = "预览"+Sim.NAMES[s.nearby()]
		"build": primary = Sim.STEPS[s.site][s.stage]+"  %d分" % s.duration(s.minute,s.stage)
		"unload": primary = "卸下材料"
		"bed": primary = "查看铺位"
	button(id,primary,width-276,height-91,250,true)
	if id!="survey" and s.stage<5: button("survey","探雪",width-414,height-91,123)
	if s.stage==5 and s.nearby()==s.site:
		var have:Vector3i = s.pack+s.pile
		var cost:Vector3i = Vector3i(1,0,0) if s.flame() else cfg.fire_cost
		var need := Sim.items((cost-have).max(Vector3i.ZERO))
		var fire := "添柴" if s.flame() else "生火"
		button("fire",fire+" · 缺"+need if need else fire,width-558,height-91,266,false,not need.is_empty())
		if not s.padded: button("pad","加铺  ·  1 草",width-755,height-91,181,false,have.y<1)
		if s.wet>0: button("dry","烘衣  ·  %d 分" % cfg.dry_minutes,width-950,height-91,180,false,s.flame()<cfg.dry_minutes)
		if s.flame():
			panel(Rect2(24,224,275,46),glass)
			label(Vector2(42,255),"火还可烧 %d 分" % s.flame(),20,gold)

func preview():
	panel(Rect2(24,125,372,258))
	label(Vector2(48,173),Sim.NAMES[s.site],29,gold)
	label(Vector2(48,215),"施工约 %d 分   ·   五道工序" % s.estimate(),22)
	label(Vector2(48,253),"需要 "+Sim.items(s.remaining()),22)
	label(Vector2(48,294),"入口朝"+["南","东","北","西"][s.facing]+"   /   "+["侧风","背风","侧风","迎风"][s.facing],22)
	label(Vector2(48,341),"开口可借门火，记得备柴" if not s.site else "睡台高过入口，门火只供烘衣",21,muted)
	button("back","返回",24,height-92,150)
	button("turn","转动入口",width-446,height-92,184)
	button("confirm","在这里开工",width-246,height-92,222,true)

func night():
	var f:Dictionary = s.facts()
	var bar := Rect2(24,116,270,79)
	panel(bar,glass)
	label(bar.position+Vector2(18,34),"保暖  %d / 100" % roundi(s.warmth),23)
	draw_rect(Rect2(42,169,232,8),Color("556677"))
	draw_rect(Rect2(42,169,2.32*s.warmth,8),gold)
	var y := height-162
	panel(Rect2(24,y,width-48,140),ink,18)
	var title:String = "睡前检查" if s.phase==Phase.BED else ("熟睡中" if s.phase==Phase.SLEEP else s.wake_reason)
	if f.cause and s.phase in [Phase.BED,Phase.WAKE] and not s.blocked:
		title += "    /    主要散热因素  "+f.cause
	label(Vector2(46,y+40),title,25,gold)
	var rate := "每小时%s %.1f" % ["下降" if f.rate>=0 else "回升",absf(f.rate)]
	label(Vector2(46,y+77),rate+"   ·   "+s.heat_text(),21)
	label(Vector2(46,y+111),"%s   ·   衣湿 %d%%   ·   备柴 %d" % ["厚垫" if s.padded else "薄垫",roundi(s.wet*100),s.pile.x],21,muted)
	if s.phase==Phase.BED:
		if s.minute<cfg.deadline: button("back","回到营地",width-431,y+42,170)
		button("sleep","入睡",width-242,y+42,193,true)
	elif s.phase==Phase.WAKE:
		button("rest","继续睡",width-213,y+42,161)
		button("warm","活动 %d 分" % cfg.exercise_minutes,width-410,y+42,181,true)
		if s.blocked: button("clear","通风 %d 分" % cfg.clear_minutes,width-608,y+42,182,true)
		elif s.site==0 and s.fire_end>0: button("wood","添柴 · 1 柴",width-608,y+42,182,false,s.pile.x<1)
	button("details","收起" if game.details else "热量明细",width-186,109,162)
	if game.details:
		panel(Rect2(width-353,180,329,281))
		var row := 219
		for key in f.terms:
			label(Vector2(width-329,row),key,21,muted)
			label(Vector2(width-139,row),"− %.1f" % f.terms[key],21)
			row+=40
		label(Vector2(width-329,row),"门火补偿       + %.1f" % f.fire,21,gold)

func report():
	draw_rect(Rect2(Vector2.ZERO,size),Color("0a1d2ca4"))
	var x := middle-405
	var y := height/2-305
	panel(Rect2(x,y,810,610),ink,24)
	label(Vector2(x+44,y+58),"隔 脊    /    "+Sim.clock(s.minute)+"    ·    营地记录",21,muted)
	label(Vector2(x+44,y+124),s.result,44,gold)
	if s.stage==5:
		label(Vector2(x+300,y+117),"%s     最低 %d     冷醒 %d 次" % [Sim.NAMES[s.site],roundi(s.low),s.wakes],23)
		if game.details:
			for i in mini(10,s.events.size()):
				label(Vector2(x+44+(i/5)*366,y+190+(i%5)*47),s.events[i],21)
		else:
			var f:Dictionary = s.report_facts()
			label(Vector2(x+44,y+194),Sim.clock(s.asleep)+"    入睡    ·    营地在 "+Sim.clock(s.finished)+" 完工",23)
			label(Vector2(x+44,y+248),Sim.clock(f.minute if s.wakes else s.low_time)+"    "+("第一次冷醒" if s.wakes else "最低保暖")+"    ·    "+f.heat,23)
			label(Vector2(x+44,y+298),"当时每小时散热 %.1f，门火补偿 %.1f" % [f.rate+f.fire,f.fire],22,muted)
			label(Vector2(x+44,y+358),"实际睡眠 %.1f 小时    ·    剩下 %d 份柴" % [s.rest_minutes/60.0,s.pile.x],22)
		button("details","看概览" if game.details else "整夜记录",x+44,y+509,180)
	else:
		label(Vector2(x+44,y+210),"天已经黑了。五道工序完成了 %d 道。" % s.stage,25)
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
