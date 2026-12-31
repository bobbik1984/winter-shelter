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
var relief:=TextureRect.new()
var ink_map:=ShaderMaterial.new()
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
	relief.mouse_filter=Control.MOUSE_FILTER_IGNORE
	relief.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	relief.show_behind_parent=true
	relief.visible=false
	relief.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	ink_map.shader=preload("res://contours.gdshader")
	ink_map.set_shader_parameter("low",chart_low)
	ink_map.set_shader_parameter("high",chart_high)
	ink_map.set_shader_parameter("line_color",chart_line)
	ink_map.set_shader_parameter("height_range",HEIGHT_RANGE)
	relief.material=ink_map
	add_child(relief)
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
		label(Vector2(80,266),s.fire_name()+" "+Sim.clock(s.fire_end) if s.flame() else s.fire_name(),20)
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
	label(Vector2(a,y+354),s.fire_name()+("  ·  "+Sim.clock(s.fire_end)+" 转余烬" if s.flame() else "")+("  ·  "+s.heat_text() if s.stage==5 and s.fire_end else "")+"  ·  种子 #"+str(s.seed_val),20)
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

# A fixed overscan in world space lets one cached relief texture cover different
# phone ratios. Markers and travel distances share the same metres-to-pixels scale.
const OVERSCAN:=Vector2(2.25,1.26)
const HEIGHT_RANGE:=32.0 # Signed height encoding spans -16 to +16 metres.
const PIN_FONT:=22
var atlas_area:=Rect2()
var route_card:=Rect2()
var chart_origin:=Vector2.ZERO
var chart_scale:=1.0

func terrain_chart() -> Texture2D:
	var extent:Vector2=game.map_extent()
	var key:=Vector2i(extent)
	if not charts.has(key):
		var img:=Image.create(340,156,false,Image.FORMAT_RG8)
		var step:=extent*OVERSCAN*2.0/Vector2(img.get_size())
		for y in img.get_height():
			for x in img.get_width():
				var p:Vector2=(Vector2(x,y)+Vector2.ONE*0.5)*step-extent*OVERSCAN
				var packed:=clampf(s.elevation(p)/HEIGHT_RANGE+0.5,0,1)*255
				img.set_pixel(x,y,Color(floorf(packed)/255,packed-floorf(packed),0))
		charts[key]=ImageTexture.create_from_image(img)
	return charts[key]

func chart_at(p:Vector2)->Vector2:
	return chart_origin+p*chart_scale

func map_ground():
	var extent:Vector2=game.map_extent()
	chart_scale=minf((height-30)/(2*extent.y),(width-366)/(2*extent.x))
	var half:=extent*chart_scale
	chart_origin=Vector2(minf(width*0.46,width-344-half.x),height/2)
	atlas_area=Rect2(chart_origin-half,2*half)
	var page:=Rect2(Vector2.ZERO,size)
	var pad:=half*OVERSCAN
	relief.texture=terrain_chart()
	relief.position=chart_origin-pad
	relief.size=pad*2
	ink_map.set_shader_parameter("interval",1.0 if game.wide else 0.3)
	if game.wide:
		# Dim only the non-playable slopes beyond the valley edge.
		draw_rect(Rect2(0,0,atlas_area.position.x,height),veil)
		draw_rect(Rect2(atlas_area.end.x,0,width-atlas_area.end.x,height),veil)
		for y in [0.0,atlas_area.end.y]:
			draw_rect(Rect2(atlas_area.position.x,y,atlas_area.size.x,atlas_area.position.y),veil)
		draw_rect(atlas_area,Color(frost,0.32),false,1.5)
		for t in s.region_data.forest:
			if s.outside_core(t) and atlas_area.has_point(chart_at(t)): draw_circle(chart_at(t),3,Color(moss,0.56))
		for t in s.stands():
			if atlas_area.has_point(chart_at(t)): draw_circle(chart_at(t),2,Color(moss,0.36))
		var core:Vector2=s.local_extent()*chart_scale
		draw_rect(Rect2(chart_origin-core,core*2),Color(frost,0.42),false,2)
	else:
		for t in s.stands():
			if not s.outside_core(t): draw_circle(chart_at(t),3,Color(moss,0.48))
		for t in s.region_data.forest:
			if page.has_point(chart_at(t)): glyph("pine",chart_at(t),moss,0.86)
	for r in s.region_data.rocks:
		if game.wide and not s.outside_core(r): continue
		var at:=chart_at(r)
		if not page.has_point(at): continue
		draw_circle(at,10,rim)
		draw_circle(at+Vector2(9,3),7,muted)
		draw_circle(at-Vector2(6,2),8,muted)
	for i in s.stock.size():
		var item:Array=s.region_data.resources[i]
		var dot:=chart_at(item[0])
		if not s.stock[i] or not page.has_point(dot) or (game.wide and not s.outside_core(item[0])): continue
		draw_circle(dot,6,[gold,moss,paper][item[1]],true,-1,true)
	for pit in s.trail_fires:
		if s.trail_fires[pit]>s.minute and page.has_point(chart_at(pit)):
			glyph("fire",chart_at(pit),gold,0.85)

func map_route():
	var path:=PackedVector2Array([chart_at(s.pos)])
	for point in game.plan:
		var next:=chart_at(point)
		if not next.is_equal_approx(path[-1]): path.append(next)
	if path.size()>1:
		draw_polyline(path,ink,8,true)
		draw_polyline(path,gold,4,true)

func map_marker(key:String,place:Array):
	var at:Vector2=chart_at(place[0])
	var title:String=place[1]
	var rich:int=place[2]
	var active:bool=key==game.choice
	if rich>=0 and s.discovered.has(rich): title="已探 · "+title
	var span:=maxf(106,font.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,PIN_FONT).x+36)
	var bounds:=Rect2(20,18,width-366,height-36)
	var anchor:=at.clamp(bounds.position+Vector2.ONE*10,bounds.end-Vector2.ONE*10)
	var left:=clampf(anchor.x-span/2,bounds.position.x,bounds.end.x-span)
	var top:=anchor.y-68 if anchor.y>bounds.position.y+80 else anchor.y+18
	if rich<0 and game.wide and s.site<0:
		left=anchor.x-span-22 if key=="camp0" else anchor.x+22
		top=anchor.y-82 if key=="camp0" else anchor.y-26
	var rect:=Rect2(left,top,span,52)
	# A custom shelter can be beside an existing grove. Keep the two touch
	# targets separate even when their pins share a small patch of snow.
	var hit:=rect.expand(anchor).grow(6)
	for taken:Rect2 in buttons.values():
		if not taken.intersects(hit): continue
		var y:=taken.end.y+18
		if y+52>bounds.end.y: y=taken.position.y-70
		rect.position.y=y
		hit=rect.grow(6)
	draw_line(anchor.clamp(rect.position,rect.end),anchor,gold if active else paper,2,true)
	panel(rect,gold if active else ink,16)
	label(rect.get_center()+Vector2(0,8),title,PIN_FONT,ink if active else paper,true)
	draw_circle(anchor,10,ink)
	draw_circle(anchor,6,gold if active else paper)
	buttons[key]=hit

func map_controls(selected:bool):
	var extent:Vector2=game.map_extent()
	var title:="深谷" if s.deep else "浅谷"
	panel(Rect2(width-330,22,306,151),shade,21)
	label(Vector2(width-306,63),title+"  /  "+("全谷" if game.wide else "林间"),26,paper)
	label(Vector2(width-306,100),"%d × %d 米" % [extent.x*2,extent.y*2],20,muted)
	label(Vector2(width-306,142),s.wind_brief(),20,frost)
	var n:=Vector2(width-77,84)
	draw_arc(n,31,0,TAU,48,rim,2,true)
	draw_colored_polygon(PackedVector2Array([n-Vector2(0,23),n+Vector2(13,16),n+Vector2(0,9),n+Vector2(-13,16)]),gold)
	label(n+Vector2(0,-37),"北",17,gold,true)
	button("zoommap","看林间" if game.wide else "看全谷",width-330,185,166)
	button("close","返回",width-152,185,128)
	if not selected:
		var hint:="你在图外 · 切回全谷" if not game.wide and s.outside_core(s.pos) else "点地名或雪地选路"
		if not game.wide and s.site>=0 and s.outside_core(s.approach()): hint="营地在图外 · 看全谷"
		panel(Rect2(width-330,height-158,306,134),glass,18)
		label(Vector2(width-177,height-112),hint,22,paper,true)
		for i in 3:
			var x:=width-304+i*94
			draw_circle(Vector2(x,height-65),6,[gold,moss,paper][i])
			label(Vector2(x+14,height-58),Sim.MATERIAL[i],19,muted)

func route_info(sel:Array):
	var index:int=sel[2]
	var duration:int=s.path_minutes(game.plan,s.pos)
	var outbound:float=s.path_cost(game.plan,s.pos)
	var back_minutes:=floori(s.fraction+outbound+game.home_time)-duration
	var trip:Dictionary=s.excursion(index,outbound,game.home_time)
	var has_trip:bool=not trip.is_empty() and not game.plan.is_empty()
	var h:=424.0 if has_trip else 362.0
	var x:=width-308
	var y:=height-h-24
	route_card=Rect2(x-22,y,306,h)
	panel(route_card,shade,21)
	label(Vector2(x,y+41),sel[1],26,gold)
	if index==-2:
		var gain:float=s.elevation(sel[0])-s.elevation(s.pos)
		label(Vector2(x,y+79),"直线 %.0f 米  ·  高差 %+.1f 米" % [sel[0].distance_to(s.pos),gain],20)
		label(Vector2(x,y+112),"到达后探雪判断能否搭建",19,muted)
	elif index<0:
		var camp_id:=int(game.choice.right(1))
		var info:String="已扎营" if s.site>=0 else ("雪深 %.2f 米" % s.probes[camp_id] if s.probes.has(camp_id) else "到达后可探雪")
		label(Vector2(x,y+79),info,21)
		var cover:String=s.wind_label(s.center()) if s.site>=0 else s.wind_label(s.region_data.camps[camp_id]) if s.probes.has(camp_id) else ["林边近柴","深雪坡面"][camp_id]
		label(Vector2(x,y+112),cover,19,muted)
	else:
		var kind:int=s.region_data.resources[index][1]
		label(Vector2(x,y+79),"每次 %d %s   ·   余 %d" % [mini(s.stock[index],cfg.rich_yields[index]),Sim.MATERIAL[kind],s.stock[index]],21)
		var birch:=false
		for i in s.stock.size():
			if s.region_data.resources[i][1]==2 and s.stock[i] and sel[0].distance_to(s.region_data.resources[i][0])<=cfg.discovery_radius: birch=true
		label(Vector2(x,y+112),"附近还有白桦可取皮" if birch else "附近未见白桦",19,muted)
	draw_line(Vector2(x,y+135),Vector2(width-46,y+135),rim,2)
	var eta:="步行 %d 分 · %s 到" % [duration,Sim.clock(s.minute+duration)] if duration else "步行不到 1 分钟"
	if game.plan.is_empty(): eta="通路受阻"
	label(Vector2(x,y+170),eta,21)
	if has_trip:
		if trip.amount>0:
			var what:String=Sim.MATERIAL[s.region_data.resources[index][1]]
			label(Vector2(x,y+207),"取%d%s %d分 · 回程%d分" % [trip.amount,what,trip.work,back_minutes],19)
			var gap:int=trip.daylight
			var budget:="日落前 %d 分" % gap if gap>=0 else "日落后 %d 分" % -gap
			if trip.back>=cfg.dawn: budget="途中天亮"
			label(Vector2(x,y+245),"%s 返营 · %s" % [Sim.clock(trip.back),budget],19,gold)
			var limit:String="背包只剩 1 格" if s.space_left()==1 else "按采集一次估算"
			label(Vector2(x,y+283),limit,19,muted)
		else:
			label(Vector2(x,y+213),"这里已采空" if not s.stock[index] else "背包已满，先回营卸料",21,gold)
			label(Vector2(x,y+255),"返营约 %d 分" % back_minutes,20,muted)
	else:
		var late:bool=s.minute<cfg.sunset and s.minute+duration>=cfg.sunset
		label(Vector2(x,y+209),"途中可能天亮" if s.minute+duration>=cfg.dawn else ("途中将日落" if late else ("日落 " + Sim.clock(cfg.sunset) if s.minute<cfg.sunset else "天亮 "+Sim.clock(cfg.dawn))),21,gold)
	var note:String=("沿途停步也能修建" if s.site<0 else "已选营址，可回营") if index<0 else "采集点 · 附近可试摆"
	if index==-2:
		note="再点空白取消" if s.site<0 else ("预计 %s 返营" % Sim.clock(s.minute+duration+back_minutes) if game.home_time>=0 else "暂未找到返营路线")
	label(Vector2(x,y+h-108),"途中有极冷风险 · 先回暖" if game.route_risk else note,19,alert if game.route_risk else muted)
	button("go","出发",x,y+h-84,262,true,game.plan.is_empty())

func atlas():
	route_card=Rect2()
	map_ground()
	var targets:Dictionary=game.chart_points()
	var selected:bool=targets.has(game.choice)
	if selected: map_route()
	for key in targets:
		if key!="point": map_marker(key,targets[key])
	if game.choice=="point" and selected:
		var at:=chart_at(game.waypoint)
		draw_circle(at,16,ink)
		draw_arc(at,15,0,TAU,32,gold,3,true)
		draw_circle(at,5,gold)
	var pos:Vector2=chart_at(s.pos)
	if Rect2(Vector2.ZERO,size).grow(-12).has_point(pos) and (game.wide or not s.outside_core(s.pos)):
		draw_circle(pos,22,Color(frost,0.24))
		draw_circle(pos,15,ink)
		draw_circle(pos,11,frost)
		draw_circle(pos,5,paper)
		var dir:=Vector2(sin(game.valley.yaw),cos(game.valley.yaw))
		draw_colored_polygon(PackedVector2Array([pos-dir*29,pos-dir*14+dir.orthogonal()*7,pos-dir*14-dir.orthogonal()*7]),frost)
	map_controls(selected)
	if selected: route_info(targets[game.choice])
