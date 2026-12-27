extends RefCounted
## [GAME] Local snow impressions. RGBA8 = tread, boot detail, fire pit, snowfall at contact.
## World tiles survive leaving the area. Only the 3x3 moving window is on the GPU.
const cfg = preload("res://balance.tres")
const TILE := 112
const SIZE := 3*TILE
var tiles := {}
var origin := Vector2i(99999,99999)
var dirty := {}
var cover := 0.0
var last := Vector2.INF
var right := false
var steps := 0
var fires := {}
var image:Image
var texture:ImageTexture
var uploads := 0
var drawn_frame := -1

func stamp(p:Vector2, radius:float, amount:Vector3, direction:=Vector2.DOWN, aspect:=1.0):
	var center := p/cfg.print_pitch
	var r := radius/cfg.print_pitch
	var across := direction.orthogonal()
	var lo := Vector2i((center-Vector2.ONE*r).floor())
	var hi := Vector2i((center+Vector2.ONE*r).ceil())
	# Resolve tile boundaries outside the pixel loop, including negative coordinates.
	var first := Vector2i((Vector2(lo)/TILE).floor())
	var end := Vector2i((Vector2(hi)/TILE).floor())
	for z in range(first.y,end.y+1):
		for x in range(first.x,end.x+1):
			var key:=Vector2i(x,z)
			if not tiles.has(key):
				tiles[key]=Image.create(TILE,TILE,false,Image.FORMAT_RGBA8)
			var tile:Image=tiles[key]
			var base:=key*TILE
			for j in range(maxi(lo.y,base.y),mini(hi.y+1,base.y+TILE)):
				for i in range(maxi(lo.x,base.x),mini(hi.x+1,base.x+TILE)):
					var d:=(Vector2(i+0.5,j+0.5)-center)/r
					var u:=d.dot(across)/aspect
					var v:=d.dot(direction)
					var dist:=u*u+v*v
					if amount.z>0:
						dist*=1.0+0.13*sin(u*7+v*4)+0.11*cos(v*11-u*3)
					var w:=1.0-smoothstep(0.08,1.0,dist)
					if w<=0: continue
					var c:=tile.get_pixel(i-base.x,j-base.y)
					var aged:Vector3=(Vector3(c.r,c.g,c.b)-cfg.cover_fade*maxf(0,cover-c.a)).max(Vector3.ZERO)
					# Compaction accumulates. Fire and boot marks retain their strongest visible impression.
					tile.set_pixel(i-base.x,j-base.y,Color(minf(1,aged.x+w*amount.x),maxf(aged.y,w*amount.y),maxf(aged.z,w*amount.z),cover))
			dirty[key]=true

func sample(p:Vector2)->Vector3:
	var pt:=Vector2i((p/cfg.print_pitch).floor())
	var key:=Vector2i((Vector2(pt)/TILE).floor())
	if not tiles.has(key): return Vector3.ZERO
	var c:Color=tiles[key].get_pixelv(pt-key*TILE)
	return (Vector3(c.r,c.g,c.b)-cfg.cover_fade*maxf(0,cover-c.a)).max(Vector3.ZERO)

func walk(p:Vector2,dir:Vector2,load_ratio:float):
	if last.is_finite() and p.distance_squared_to(last)<cfg.print_stride*cfg.print_stride: return
	var axis:=dir.normalized()
	var weight:=1.0+cfg.print_load_gain*load_ratio
	right=not right
	steps+=1
	last=p
	# Vary heel spacing slightly so repeated journeys do not resemble a ladder.
	var foot:=p+axis.orthogonal()*((0.10 if right else -0.10)+0.032*sin(steps*2.4))+axis*0.052*cos(steps*1.73)
	stamp(p,cfg.pack_radius*1.34,Vector3(cfg.pack_gain*weight,0,0),axis,0.75)
	stamp(foot,0.204,Vector3(0.08,minf(1.0,0.78*weight),0),axis,0.53)

func burn(p:Vector2,start:int,end:int,now:int):
	var at:=mini(now,end)
	if at<=start: return
	var state:Vector2i=fires.get(p,Vector2i(-1,-1))
	if state.x==start and (state.y>=at or (at<end and at-state.y<cfg.thaw_interval)): return
	fires[p]=Vector2i(start,at)
	var heat:=sqrt(clampf((at-start)/cfg.thaw_minutes,0,1))
	stamp(p,cfg.pit_radius*lerpf(0.37,1.0,heat),Vector3(0,0,lerpf(0.36,1.0,heat)))

func sync(s):
	cover=s.snowfall
	if s.fire_end and s.site>=0: burn(s.hearth(),s.lit_at,s.fire_end,s.minute)
	for p in s.trail_fires:
		burn(p,s.trail_lit.get(p,s.minute),s.trail_fires[p],s.minute)

func display(p:Vector2,mat:ShaderMaterial):
	var anchor:=Vector2i((p/(TILE*cfg.print_pitch)).floor())-Vector2i.ONE
	var moved:=origin!=anchor
	# A fast-forward may simulate dozens of steps in one rendered frame.
	if not moved and drawn_frame==Engine.get_frames_drawn(): return
	if not moved and dirty.is_empty(): return
	if image==null: image=Image.create(SIZE,SIZE,false,Image.FORMAT_RGBA8)
	var changed:=moved
	if moved:
		origin=anchor
		image.fill(Color(0,0,0,0))
	for j in 3:
		for i in 3:
			var k:=origin+Vector2i(i,j)
			if tiles.has(k) and (moved or dirty.has(k)):
				image.blit_rect(tiles[k],Rect2(0,0,TILE,TILE),Vector2i(i,j)*TILE)
				changed=true
	dirty.clear()
	if not changed: return
	if texture==null:
		texture=ImageTexture.create_from_image(image)
		mat.set_shader_parameter("imprint",texture)
		mat.set_shader_parameter("fade_rate",cfg.cover_fade)
		mat.set_shader_parameter("sink",cfg.snow_sink)
	else: texture.update(image)
	drawn_frame=Engine.get_frames_drawn()
	uploads+=1
	mat.set_shader_parameter("snow_window",Vector3(origin.x*TILE*cfg.print_pitch,origin.y*TILE*cfg.print_pitch,1.0/(SIZE*cfg.print_pitch)))
