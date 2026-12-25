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

func panel(rect:Rect2,color:=ink,r:=12,border:=Color.TRANSPARENT,border_w:=0):
	var key := str([color,r,border,border_w])
	if not boxes.has(key):
		var box := StyleBoxFlat.new()
		box.bg_color = color
		box.set_corner_radius_all(r)
		if border_w > 0:
			box.border_color = border
			box.set_border_width_all(border_w)
		boxes[key] = box
	draw_style_box(boxes[key],rect)

func button(id:String,txt:String,x:float,y:float,w:float,primary:=false,disabled:=false):
	var rect := Rect2(x,y,w,64)
	panel(rect,Color("31424be6") if disabled else (accent if primary else glass),14)
	var px:=22
	while px>16 and font.get_string_size(txt,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>w-24:
		px-=1
	label(rect.get_center()+Vector2(0,roundf(px*0.34)),txt,px,muted if disabled else (ink if primary else paper),true)
	if disabled: self.disabled.append(rect)
	else: buttons[id] = rect

const frost:=Color("91d6ff")
const moss:=Color("a6e4bc")
const rim:=Color("516875")
const shade:=Color("0b202ded")
const alert:=Color("ff9875")
const veil:=Color("07192385")
const chart_low:=Color("28444c")
const chart_high:=Color("5b7875")
const chart_line:=Color("9db8a960")
const MATERIAL_ICONS:=["log","reed","bark"]
var charts:={}

# Vector symbols use a 32-unit square so they remain legible at phone density.
func stroke(points:Array,c:Color,w:=2.6):
	var line:=PackedVector2Array()
	for i in range(0,points.size(),2): line.append(Vector2(points[i],points[i+1]))
	draw_polyline(line,c,w,true)

func glyph(name:String,at:Vector2,c:Color,scale_factor:=1.0):
	draw_set_transform(at,0,Vector2.ONE*scale_factor)
	match name:
		"sun":
			draw_circle(Vector2.ZERO,7,c,true,-1,true)
			for i in 8:
				var d:=Vector2.RIGHT.rotated(i*PI/4)
				draw_line(d*10,d*15,c,2.5,true)
		"moon":
			draw_circle(Vector2.ZERO,11,c,true,-1,true)
			draw_circle(Vector2(5,-4),10,shade,true,-1,true)
			stroke([8,-9,8,-3],c,2)
			stroke([5,-6,11,-6],c,2)
		"warm":
			stroke([-4,4,-4,-9,-2,-12,2,-12,4,-9,4,4],c)
			draw_circle(Vector2(0,7),6,c,true,-1,true)
			stroke([0,6,0,-4],c,3)
			stroke([7,-6,12,-6],c)
			stroke([7,-1,10,-1],c)
		"water":
			# Winter coat silhouette + moisture droplet so players read wet clothes, not thirst.
			stroke([-12,-3,-7,-11,-3,-8,3,-8,7,-11,12,-3,9,1,6,-1,6,11,-6,11,-6,-1,-9,1,-12,-3],c,2.2)
			stroke([0,-3,-4,4,-3,8,0,10,3,8,4,4,0,-3],c,2.0)
		"energy":
			draw_colored_polygon(PackedVector2Array([Vector2(5,-14),Vector2(-10,2),Vector2(-2,2),Vector2(-5,14),Vector2(10,-3),Vector2(2,-3)]),c)
		"pack":
			stroke([-11,10,-11,-4,-7,-10,7,-10,11,-4,11,10,8,12,-8,12,-11,10],c)
			stroke([-4,-10,-4,-14,4,-14,4,-10],c)
			stroke([-7,9,-7,2,7,2,7,9],c)
			stroke([-6,-4,6,-4],c)
		"log":
			draw_circle(Vector2(-7,6),6,c,false,2.6,true)
			draw_circle(Vector2(-7,6),2,c)
			stroke([-11,1,4,-11,9,-11,13,-7,13,-2,-3,11],c)
			stroke([0,0,7,-6],c,1.8)
		"reed":
			stroke([-5,13,4,-11],c)
			stroke([-3,6,-9,1,-10,-5,-4,-1,-3,6,4,5,10,0,5,0,0,2],c,2)
			stroke([0,-1,-4,-8,0,-6,1,-4,7,-6,10,-10,5,-9],c,2)
		"bark":
			stroke([-10,10,-6,-9,10,-12,7,8,-10,11,-12,8,-10,5,-4,4],c)
			stroke([-6,-3,1,-4],c)
			stroke([4,2,8,1],c)
		"fire":
			stroke([-2,13,-9,9,-11,3,-8,-5,-5,-1,0,-8,0,-14,7,-6,11,3,9,9,3,13,-2,13],c)
			stroke([-3,11,-3,7,1,2,4,8,3,11],c)
		"tent":
			stroke([-15,11,0,-11,15,11,-15,11],c)
			stroke([-5,10,0,0,5,10],c)
		"map":
			stroke([-14,-8,-5,-12,5,-8,14,-12,14,8,5,12,-5,8,-14,12,-14,-8],c)
			stroke([-5,-12,-5,8],c,2)
			stroke([5,-8,5,12],c,2)
		"pause":
			for x in [-5,5]: draw_line(Vector2(x,-10),Vector2(x,10),c,5,true)
		"sound","quiet":
			stroke([-13,-4,-8,-4,-1,-10,-1,10,-8,4,-13,4,-13,-4],c)
			if name=="sound":
				for r in [7,13]: draw_arc(Vector2.ZERO,r,-0.8,0.8,12,c,2.5,true)
			else:
				stroke([4,-4,12,4],c)
				stroke([4,4,12,-4],c)
		"pine":
			stroke([-8,7,0,-10,8,7,-8,7],c,2)
			stroke([0,7,0,12],c,2)
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE)

func gauge(at:Vector2,key:String,ratio:float,color:Color):
	draw_arc(at,22,-PI/2,1.5*PI,44,rim,3.6,true)
	if ratio>0: draw_arc(at,22,-PI/2,ratio*TAU-PI/2,44,color,3.6,true)
	glyph(key,at,color,0.9)

func icon_key(id:String,name:String,x:float):
	var at:=Vector2(x,54)
	buttons[id]=Rect2(x-32,22,64,64)
	draw_circle(at,30,glass,true,-1,true)
	glyph(name,at,paper)

func header():
	var day:bool=s.minute<cfg.sunset
	panel(Rect2(24,21,170,66),shade,34)
	var part:float=float(s.minute-cfg.start)/(cfg.sunset-cfg.start) if day else float(s.minute-cfg.sunset)/(cfg.dawn-cfg.sunset)
	gauge(Vector2(58,54),"sun" if day else "moon",1.0-part,gold if day else frost)
	label(Vector2(92,65),Sim.clock(s.minute),30)
	icon_key("mute","quiet" if game.muted else "sound",width-128)
	icon_key("pause","pause",width-55)

func body(rate:float):
	var cold:bool=s.warmth<=cfg.wake_at
	var heat_color:=alert if rate>=cfg.rapid_loss else (frost if cold else gold)
	var at:=Vector2(55,125)
	panel(Rect2(24,95,268,60),shade,32)
	gauge(at,"warm",s.warmth/100.0,heat_color)
	label(Vector2(89,133),s.state_name(),22,heat_color)
	var sign_y:=1 if rate>0 else -1
	var tip:=Vector2(150,125)
	if absf(rate)>0.05 and (rate>0 or s.warmth<100):
		draw_line(tip+Vector2(0,-8*sign_y),tip+Vector2(0,8*sign_y),heat_color,2.8,true)
		for side in [-1,1]: draw_line(tip+Vector2(6*side,2*sign_y),tip+Vector2(0,8*sign_y),heat_color,2.8,true)
	else: draw_line(tip-Vector2(6,0),tip+Vector2(6,0),heat_color,2.6)
	if rate>=cfg.rapid_loss:
		for side in [-1,1]: draw_line(tip+Vector2(6*side,-6),tip,alert,2.8,true)
	gauge(Vector2(196,125),"water",s.wet,frost)
	gauge(Vector2(257,125),"energy",s.stamina/100.0,moss if s.stamina>=cfg.tired_at else alert)
	if s.wet>=0.15:
		var wet_txt:="衣湿 %d%%" % roundi(s.wet*100)
		var ww:=font.get_string_size(wet_txt,HORIZONTAL_ALIGNMENT_LEFT,-1,18).x+24
		panel(Rect2(300,107,ww,36),shade,18,Color(frost,0.6),1)
		label(Vector2(300+ww/2.0,131),wet_txt,18,frost,true)
	if s.phase!=Phase.FIELD: return
	var load_count:int=s.pack.x+s.pack.y+s.pack.z
	panel(Rect2(24,164,268,58),shade,30)
	glyph("pack",Vector2(55,193),alert if load_count==cfg.capacity else paper,0.91)
	for i in 3:
		var left:=100+64*i
		glyph(MATERIAL_ICONS[i],Vector2(left,193),[gold,moss,paper][i],0.8)
		label(Vector2(left+17,201),str(s.pack[i]),21)
	if not game.task:
		buttons["status"]=Rect2(24,21,268,264 if s.fire_end else 201)
	if s.fire_end:
		panel(Rect2(24,231,227,54),shade,28)
		glyph("fire",Vector2(54,258),gold if s.flame() else muted,0.88)
		label(Vector2(80,266),"燃至 "+Sim.clock(s.fire_end) if s.flame() else s.fire_name(),20)
	if s.warmth<=cfg.critical:
		draw_rect(Rect2(Vector2.ZERO,size),Color(frost,0.48),false,10)

func status_sheet():
	draw_rect(Rect2(Vector2.ZERO,size),veil)
	var x:=middle-384
	var y:=height/2-286
	panel(Rect2(x,y,768,572),ink,30)
	label(Vector2(x+42,y+58),"随身手记",31,gold)
	var day_tag:="第 %d 日 · " % s.day_num if s.day_num>1 else ""
	label(Vector2(x+208,y+56),day_tag+s.weather_brief(),20,frost)
	button("close","收起",x+602,y+21,130)
	var a:=x+44
	var b:=x+396
	var rate:float=s.outside_rate()
	var notes:=["保暖已满" if s.warmth>=100 and rate<=0 else "保暖 %d   每小时 %+.1f" % [roundi(s.warmth),-rate],"衣湿 %d%%   %s" % [roundi(s.wet*100),"可烘衣" if s.wet>0 else "干燥"],"体力 %d   %s" % [roundi(s.stamina),"疲惫" if s.stamina<cfg.tired_at else "充足"]]
	for i in 3:
		var row:=y+122+i*52
		glyph(["warm","water","energy"][i],Vector2(a+14,row),[gold,frost,moss][i])
		label(Vector2(a+46,row+8),notes[i],21)
		glyph(MATERIAL_ICONS[i],Vector2(b+16,row),[gold,moss,paper][i])
		label(Vector2(b+46,row+8),"%s   随身 %d   营地 %d" % [Sim.MATERIAL[i],s.pack[i],s.pile[i]],21)
	draw_line(Vector2(a,y+268),Vector2(x+724,y+268),rim,1.8)
	label(Vector2(a,y+308),"背包 %d / %d  ·  %s  ·  %s" % [s.pack.x+s.pack.y+s.pack.z,cfg.capacity,s.wind_label(s.pos),("日落 " + Sim.clock(cfg.sunset)) if s.minute<cfg.sunset else ("黎明 "+Sim.clock(cfg.dawn))],21,gold)
	label(Vector2(a,y+354),s.fire_name()+("  ·  "+Sim.clock(s.fire_end)+" 转余烬" if s.flame() else "")+("  ·  铺位 %+.1f°C" % s.bed_c() if s.stage==5 else "")+"  ·  种子 #"+str(s.seed_val),20)
	label(Vector2(a,y+396),cfg.weather_notes[s.weather_id],19,muted)
	draw_line(Vector2(a,y+418),Vector2(x+724,y+418),rim,1.2)
	label(Vector2(a,y+448),"野外规律印记（%d / %d）" % [game.milestones.size(),game.MILESTONE_LABELS.size()],19,gold)
	var keys:Array=game.MILESTONE_LABELS.keys()
	for idx in keys.size():
		var k:String=keys[idx]
		var got:bool=game.milestones.get(k,false)
		var mx:=a+(idx%3)*232
		var my:=y+464+(idx/3)*44
		panel(Rect2(mx,my,218,34),Color("1e3a42ee") if got else Color("172833aa"),12,Color(moss,0.75) if got else Color(rim,0.45),1)
		label(Vector2(mx+109,my+23),("✓ " if got else "· ")+game.MILESTONE_LABELS[k],17,moss if got else muted,true)

func terrain_chart() -> Texture2D:
	var key:=Vector2i(game.map_extent())
	if not charts.has(key):
		var img:=Image.create(480,336,false,Image.FORMAT_RGB8)
		for y in img.get_height():
			for x in img.get_width():
				var p:Vector2=(Vector2(x,y)/Vector2(img.get_size())*2-Vector2.ONE)*game.map_extent()
				var height_m:=Sim.elevation(p)
				var hue:=chart_low.lerp(chart_high,smoothstep(-0.6,3.2,height_m))
				var contour:=absf(fposmod(height_m+0.145,0.29)-0.145)
				hue=hue.lerp(chart_line,0.24*(1-smoothstep(0.005,0.026,contour)))
				img.set_pixel(x,y,hue)
		charts[key]=ImageTexture.create_from_image(img)
	return charts[key]

func atlas():
	draw_rect(Rect2(Vector2.ZERO,size),veil)
	var x:=middle-585
	var y:=height/2-312
	panel(Rect2(x,y,1170,624),shade,27)
	var chart:=Rect2(x+25,y+54,748,524)
	var center:=chart.get_center()
	var unit:Vector2=chart.size/(game.map_extent()*2.0)
	label(Vector2(x+31,y+36),("%s   /   %d × %d 米" % ["深谷" if s.deep else "浅谷",game.map_extent().x*2,game.map_extent().y*2]),21,gold)
	label(Vector2(x+440,y+36),"北 ↑   "+s.wind_brief(),19,frost)
	draw_texture_rect(terrain_chart(),chart,false)
	if game.wide:
		for t in Sim.stands():
			if chart.has_point(center+t*unit): draw_circle(center+t*unit,2,Color("8abcaa66"))
		var core:Vector2=s.local_extent()*unit
		draw_rect(Rect2(center-core,core*2),rim,false,2)
	for t in cfg.forest:
		if game.wide: break
		if chart.has_point(center+t*unit): glyph("pine",center+t*unit,moss,0.74)
	for r in cfg.rocks:
		if game.wide and not s.outside_core(r): continue
		if chart.has_point(center+r*unit):
			var at:Vector2=center+r*unit
			draw_circle(at,10,rim)
			draw_circle(at+Vector2(9,3),7,muted)
			draw_circle(at-Vector2(6,2),8,muted)
	var pos:Vector2=center+s.pos.clamp(-game.map_extent(),game.map_extent())*unit
	if not game.wide and s.outside_core(s.pos): pos=Vector2.INF
	var last:=pos
	for point in game.plan:
		var step:Vector2=center+point.clamp(-game.map_extent(),game.map_extent())*unit
		if last.is_finite() and (game.wide or not s.outside_core(point)): draw_line(last,step,gold,4,true)
		last=step
	for i in s.stock.size():
		if s.stock[i]>0:
			var item:Array=cfg.resources[i]
			var dot:Vector2=center+item[0]*unit
			if not chart.has_point(dot) or (game.wide and not s.outside_core(item[0])): continue
			draw_circle(dot,5,[gold,moss,paper][item[1]],true,-1,true)
	for pit in s.trail_fires:
		if s.trail_fires[pit]>s.minute and chart.has_point(center+pit*unit):
			glyph("fire",center+pit*unit,gold,0.8)
	var targets:Dictionary=game.chart_points()
	for key in targets:
		var place:Array=targets[key]
		var at:Vector2=center+place[0]*unit
		var title:String=place[1]
		var rich:int=place[2]
		var active:bool=key==game.choice
		if rich>=0 and s.discovered.has(rich): title="已探 · "+title
		var span:=maxf(100,font.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,20).x+32)
		var left:=clampf(at.x-span/2,chart.position.x+5,chart.end.x-span-5)
		var top:=at.y-56 if at.y>chart.position.y+63 else at.y+12
		if rich<0 and game.wide and s.site<0:
			left=at.x-span-12 if key=="camp0" else at.x+12
			top=at.y-30
		var rect:=Rect2(left,top,span,44)
		panel(rect,gold if active else ink,15)
		if rich<0: draw_line(at.clamp(rect.position,rect.end),at,ink if active else gold,2,true)
		label(rect.get_center()+Vector2(0,7),title,20,ink if active else paper,true)
		draw_circle(at,9,ink)
		draw_circle(at,6,gold if active else paper)
		buttons[key]=rect.expand(at).grow(6)
	if pos.is_finite():
		draw_circle(pos,13,ink)
		draw_circle(pos,9,frost)
		draw_circle(pos,4,paper)
	label(Vector2(x+31,y+607),"你在图外   ·   切回全谷查看" if not game.wide and s.outside_core(s.pos) else "蓝圈是你   ·   点地名选路",18,muted)
	for i in 3:
		draw_circle(Vector2(x+462+i*102,y+600),5,[gold,moss,paper][i])
		label(Vector2(x+475+i*102,y+607),Sim.MATERIAL[i],18,muted)
	var col:=x+806
	button("zoommap","看营地附近" if game.wide else "看全谷",col,y+29,186,true)
	button("close","收起",x+1014,y+29,128)
	if not targets.has(game.choice):
		label(Vector2(col,y+148),"选择目的地",27,gold)
		label(Vector2(col,y+203),"点地名查看路线和用时",22,paper)
		label(Vector2(col,y+250),"沿途停步也能选址",20,muted)
		return
	var sel:Array=targets[game.choice]
	var index:int=sel[2]
	label(Vector2(col,y+149),sel[1],29,gold)
	if index<0:
		var camp_id:=int(game.choice.right(1))
		label(Vector2(col,y+195),"已扎营" if s.site>=0 else ("雪深 %.2f 米" % s.probes[camp_id] if s.probes.has(camp_id) else "地标 · 到达后可探雪"),22)
		label(Vector2(col,y+234),s.wind_label(s.center()) if s.site>=0 else s.wind_label(cfg.camps[camp_id]) if s.probes.has(camp_id) else ["林边近柴","深雪坡面"][camp_id],21,muted)
	else:
		var kind:int=cfg.resources[index][1]
		label(Vector2(col,y+195),"每次 %d %s   ·   余 %d" % [mini(s.stock[index],cfg.rich_yields[index]),Sim.MATERIAL[kind],s.stock[index]],22)
		var birch:=false
		for i in s.stock.size():
			if cfg.resources[i][1]==2 and s.stock[i] and sel[0].distance_to(cfg.resources[i][0])<=cfg.discovery_radius: birch=true
		label(Vector2(col,y+234),"附近还有白桦可取皮" if birch else "附近未见白桦",21,muted)
	draw_line(Vector2(col,y+269),Vector2(x+1136,y+269),rim,2)
	var duration:int=s.path_minutes(game.plan,s.pos)
	label(Vector2(col,y+320),"途中有极冷风险 · 先回暖" if game.route_risk else "步行约 %d 分  ·  %s 到达" % [duration,Sim.clock(s.minute+duration)] if game.plan.size() else "通路受阻",22)
	var trip:Dictionary=s.excursion(index,s.path_cost(game.plan,s.pos),game.home_time)
	if not trip.is_empty() and not game.plan.is_empty():
		if trip.amount>0:
			var what:String=Sim.MATERIAL[cfg.resources[index][1]]
			label(Vector2(col,y+363),"取 %d %s 用 %d 分  ·  回程 %d 分" % [trip.amount,what,trip.work,ceili(game.home_time)],20)
			var gap:int=trip.daylight
			var budget:="距日落 %d 分" % gap if gap>=0 else "日落后 %d 分" % -gap
			if trip.back>=cfg.dawn: budget="途中天亮"
			label(Vector2(col,y+418),"%s 返营  ·  %s" % [Sim.clock(trip.back),budget],22,gold)
			var limit:String="背包只剩 1 格" if s.space_left()==1 else "按采集一次估算"
			label(Vector2(col,y+466),limit+"  ·  采集点不可建",18,muted)
		else:
			label(Vector2(col,y+374),"这里已采空" if not s.stock[index] else "背包已满，先回营卸料",22,gold)
			label(Vector2(col,y+424),"返营约 %d 分" % ceili(game.home_time),20,muted)
	else:
		var late:bool=s.minute<cfg.sunset and s.minute+duration>=cfg.sunset
		label(Vector2(col,y+425),"途中可能天亮" if s.minute+duration>=cfg.dawn else ("途中将日落" if late else ("日落 " + Sim.clock(cfg.sunset) if s.minute<cfg.sunset else "天亮 "+Sim.clock(cfg.dawn))),21,gold)
		label(Vector2(col,y+471),("沿途停步也能修建" if s.site<0 else "已选营址，可回营") if index<0 else "采集点 · 附近可试摆",19,muted)
	button("go","出发",col,y+516,332,true,game.plan.is_empty())
