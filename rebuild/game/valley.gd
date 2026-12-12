extends Node3D
const Sim = preload("res://episode.gd")
const cfg = Sim.cfg
const Hiker = preload("res://scripts/player/hiker_visual.gd")
var camera := Camera3D.new()
var sun := DirectionalLight3D.new()
var sky := Environment.new()
var hiker = Hiker.new()
var rng := RandomNumberGenerator.new()
var surface := SurfaceTool.new()
var vertex_mat := StandardMaterial3D.new()
var markers := []
var supplies := []
var trees := []
var shelter:Node3D
var fire := OmniLight3D.new()
var flame := Node3D.new()
var section := Node3D.new()
var tracks: Array[Node3D] = []
var last_step := Vector2.INF
var yaw := 0.0
var zoom := 23.5
var inside := false
var seen := ""
var wind := AudioStreamPlayer.new()
var snow := CPUParticles3D.new()
var time := 0.0
var footprint := BoxMesh.new()
var tree_meshes := []
var bed_top := 0.0
var lantern: Node3D
var lining: StandardMaterial3D
var bed_axis := Vector3.ZERO

func world(p:Vector2) -> Vector3:
	return Vector3(p.x, Sim.elevation(p), p.y)

func triangle(a:Vector3,b:Vector3,c:Vector3,color:Color):
	var norm := (b-a).cross(c-a).normalized()
	surface.set_color(color)
	surface.set_normal(norm)
	surface.add_vertex(a)
	surface.add_vertex(c)
	surface.add_vertex(b)

# Tapered, slightly irregular branch or trunk with an optional snowy upper face.
func limb(a:Vector3,b:Vector3,r:float,top:float,tint:Color,cap:=false,sides:=6):
	var axis := a.direction_to(b)
	var side := axis.cross(Vector3.RIGHT if absf(axis.x)<0.85 else Vector3.FORWARD).normalized()
	var up := axis.cross(side)
	for i in sides:
		var angle := TAU*i/sides
		var v := side*cos(angle)+up*sin(angle)
		var w := side*cos(angle+TAU/sides)+up*sin(angle+TAU/sides)
		var color := tint
		if cap and v.y + w.y > 0.34: color = Color("e0ecfa")
		triangle(a+r*v,a+r*w,b+top*v,color)
		triangle(b+top*v,a+r*w,b+top*w,color)
		triangle(b+top*v,b+top*w,b,color)

func finish(parent:Node3D) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = surface.commit()
	node.material_override = vertex_mat
	parent.add_child(node)
	surface = SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	return node

func pine(variant:int) -> ArrayMesh:
	limb(Vector3.DOWN*0.25,Vector3.UP*5.4,0.17,0.04,Color("513c37"))
	for layer in 10:
		var y := 0.9 + layer * 0.47
		var radius := (1.65 - layer * 0.145) * rng.randf_range(0.86,1.1)
		for j in 9:
			var a := j * TAU/9 + layer * 1.7 + rng.randf_range(-0.18,0.18)
			var dir := Vector3(cos(a),0,sin(a))
			var start := Vector3.UP*(y+0.45)
			var tip := Vector3.UP*(y+rng.randf_range(-0.32,0.15))+dir*radius*rng.randf_range(0.78,1.2)
			var broad := radius*0.28 + 0.08
			var dark := Color("203d43").lerp(Color("446160"),rng.randf()*0.7)
			limb(start,tip,broad,0.035,dark,false,5)
			if rng.randf()>0.17:
				limb(start+Vector3.UP*broad*0.55,tip.lerp(start,0.12)+Vector3.UP*0.12,broad*0.92,0.06,Color("dae9f7"),false,5)
	var result := surface.commit()
	surface = SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	return result

func prepare():
	rng.seed = cfg.map_seed
	vertex_mat.vertex_color_use_as_albedo = true
	vertex_mat.vertex_color_is_srgb = true
	vertex_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	vertex_mat.roughness = 1.0
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var environment := WorldEnvironment.new()
	environment.environment = sky
	sky.background_mode = Environment.BG_COLOR
	sky.background_color = Color("c0d4ec")
	sky.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	sky.ambient_light_color = Color("b2ceef")
	sky.ambient_light_energy = 0.55
	sky.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	sky.tonemap_exposure = 0.79
	sky.fog_enabled = true
	sky.fog_density = 0.009
	sky.fog_light_color = Color("bdcfe2")
	add_child(environment)
	add_child(sun)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 50.0
	sun.shadow_bias = 0.055
	add_child(camera)
	camera.fov = 37
	camera.current = true
	add_child(hiker)
	add_child(section)
	section.position = Vector3(0,68,0)
	add_child(fire)
	fire.light_color = Color("ff982e")
	fire.omni_range = 5
	add_child(flame)
	for i in 7:
		var p := Vector3(rng.randf_range(-0.18,0.18),0,rng.randf_range(-0.18,0.18))
		limb(p,p+Vector3.UP*rng.randf_range(0.27,0.72),0.13,0.01,Color("ffbc39"))
	var flame_mesh := finish(flame)
	var glow := vertex_mat.duplicate()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flame_mesh.material_override = glow
	for x in range(-55,55):
		for y in range(-55,55):
			var point := Vector2(x,y)*0.65
			var a := world(point)
			var b := world(point+Vector2.RIGHT*0.65)
			var c := world(point+Vector2.ONE*0.65)
			var d := world(point+Vector2.DOWN*0.65)
			var shade := Color("d4e1f3").lerp(Color("f6f9ff"),rng.randf()*0.36)
			triangle(a,d,b,shade)
			triangle(b,d,c,shade)
	finish(self)
	for i in 4: tree_meshes.append(pine(i))
	for i in 165:
		var p := Vector2(rng.randf_range(-27,27),rng.randf_range(-27,27))
		var edge := [Vector2(-9,0.8),Vector2(-8,-4.7),Vector2(-6.2,-4.3),Vector2(-4.9,-6.2),Vector2(-10,5),Vector2(11,-2),Vector2(10.7,3),Vector2(1,-6),Vector2(0,-6.3),Vector2(-1.2,-7)]
		if i<edge.size(): p=edge[i]
		elif absf(p.x)<11 and p.y > -8 and p.y < 10: continue
		var tree := MeshInstance3D.new()
		tree.mesh = tree_meshes[i%4]
		tree.material_override = vertex_mat
		tree.position = world(p)
		tree.rotation.y = rng.randf()*TAU
		tree.scale = Vector3.ONE*rng.randf_range(0.52,1.54)
		add_child(tree)
		trees.append(tree)
		if i<edge.size(): tree.scale *= 0.74
	for ridge in [Vector2(0,-3.2),Vector2(7,-6),Vector2(-10,4.8),Vector2(10,4),Vector2(-6,-5)]:
		for j in 11:
			var p:Vector3 = world(ridge+Vector2(rng.randf_range(-1.65,1.65),rng.randf_range(-1.2,1.2)))
			var r := rng.randf_range(0.35,1.3)
			var axis := Vector3(rng.randf_range(-0.32,0.32),1,rng.randf_range(-0.3,0.3))
			limb(p-Vector3.UP*r*0.54,p+axis*r*0.65,r,r*0.72,Color("616873"),false,7)
			limb(p+axis*r*0.61,p+axis*r*0.82,r*0.74,r*0.49,Color("d7e7f7"),false,7)
	finish(self)
	for i in 2:
		var p:Vector3 = world(cfg.camps[i])
		# A short survey pennant marks a possible camp, never the measured depth.
		limb(p,p+Vector3.UP*1.55,0.035,0.027,Color("634739"))
		triangle(p+Vector3.UP*1.52,p+Vector3(0.56,1.39,0.08),p+Vector3.UP*1.25,Color("d64c1e"))
		markers.append(finish(self))
	for point in cfg.resources:
		var base := world(point[0])
		match point[1]:
			0:
				for j in 5:
					var start := base+Vector3(-0.64,0.12+(j/3)*0.21, (j%3-1)*0.27)
					limb(start,start+Vector3(1.34,0.04,0.06*j),0.135,0.117,Color("885636"),true)
				limb(base,base+Vector3(0.12,1.1,0),0.23,0.18,Color("573924"))
			1:
				for j in 26:
					var tip := Vector3(rng.randf_range(-0.52,0.52),rng.randf_range(0.4,1.03),rng.randf_range(-0.48,0.48))
					limb(base+tip*0.3-Vector3.UP*0.24,base+tip,0.029,0.013,Color("b67e39"),false,3)
					limb(base+tip,base+tip*1.18,0.063,0.03,Color("e2ad57"),false,4)
			2:
				limb(base,base+Vector3.UP*2.6,0.165,0.11,Color("fff4dc"))
				for j in 6:
					var y := 0.22+j*0.38
					limb(base+Vector3.UP*y,base+Vector3.UP*(y+0.065),0.176-j*0.008,0.168-j*0.008,Color("554138"))
				limb(base+Vector3.UP*1.6,base+Vector3(-0.68,2.38,0),0.105,0.035,Color("594540"))
		supplies.append(finish(self))
	footprint.size = Vector3(0.15,0.022,0.32)
	var imprint := StandardMaterial3D.new()
	imprint.albedo_color = Color("92acc6")
	footprint.material = imprint
	add_child(snow)
	snow.amount = 570
	snow.lifetime = 5
	snow.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	snow.emission_box_extents = Vector3(15,2.5,10)
	snow.direction = Vector3(0.78,-0.62,0)
	snow.initial_velocity_min = 2.7
	snow.initial_velocity_max = 4.2
	snow.gravity = Vector3(0,-0.15,0)
	snow.spread = 12
	snow.preprocess = 4.0
	var flake := BoxMesh.new()
	flake.size = Vector3(0.057,0.035,0.035)
	var white := StandardMaterial3D.new()
	white.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flake.material = white
	snow.mesh = flake
	add_child(wind)
	wind.finished.connect(_loop_wind)
	air(false)

func _loop_wind():
	wind.play()

func air(muffled:bool):
	wind.stream = load("res://assets/audio/wind_muffled.wav" if muffled else "res://assets/audio/wind_open.wav")
	wind.volume_db = -12 if muffled else -8
	wind.play()

func model(id:int,cut:bool) -> Node3D:
	var name_id := "SnowTrench" if id == 0 else "RaisedCave"
	var obj = load("res://assets/models/shelters/"+name_id+("_section" if cut else "")+".glb").instantiate()
	var mat := vertex_mat.duplicate()
	mat.vertex_color_is_srgb = false
	if cut: mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for part in obj.find_children("*","MeshInstance3D",true,false):
		part.material_override = mat
	return obj

func rest(s):
	inside = true
	air(true)
	var obj := model(s.site,true)
	section.add_child(obj)
	lantern = obj.find_child("sec_flame",true,false)
	lining = obj.find_child("sec_bed",true,false).material_override
	var bed = obj.find_child("sec_bed",true,false)
	var bag = obj.find_child("sec_bag",true,false)
	var pillow = obj.find_child("sec_pillow",true,false)
	if s.padded:
		var bottom:float = (bed.transform * bed.get_aabb()).position.y
		bed.scale.y *= 1.65
		bed.position.y += bottom - (bed.transform * bed.get_aabb()).position.y
	var bounds:AABB = bed.transform * bed.get_aabb()
	for part in [bag,pillow]:
		part.scale.y *= 0.6
		part.position.y += bounds.end.y - (part.transform * part.get_aabb()).position.y
	bed_top = (bag.transform * bag.get_aabb()).end.y
	var head:Vector3 = (pillow.transform * pillow.get_aabb()).get_center()
	head.y = bed_top
	bed_axis = head - bounds.get_center()
	bed_axis.y = 0
	bed_axis = bed_axis.normalized()
	var cross := bed_axis.cross(Vector3.UP).normalized()
	hiker.set_resting(true)
	# Model's head is 1.60 m above the foot origin and the coat projects 16 cm.
	hiker.transform = Transform3D(Basis(cross,bed_axis,Vector3.UP),section.position+head-bed_axis*1.60+Vector3.UP*0.16)

func exit_rest():
	inside = false
	hiker.transform = Transform3D.IDENTITY
	hiker.set_resting(false)
	for obj in section.get_children(): obj.queue_free()
	air(false)

func refresh(s):
	var key := str([s.site,s.stage,s.facing,s.phase == Sim.Phase.PREVIEW,s.pile,s.flame()>0])
	if seen == key: return
	seen = key
	if shelter: shelter.queue_free()
	shelter = null
	flame.visible = s.flame()>0
	fire.visible = flame.visible
	for i in 2: markers[i].visible = s.site != i or (s.stage==0 and s.phase!=Sim.Phase.PREVIEW)
	if s.site < 0: return
	shelter = model(s.site,false)
	add_child(shelter)
	shelter.position = world(cfg.camps[s.site])
	shelter.rotation.y = s.facing*PI/2
	var preview:bool = s.phase == Sim.Phase.PREVIEW
	var show_stage := 5 if preview else maxi(s.stage,1)
	for part in shelter.find_children("*","MeshInstance3D",true,false):
		var bits = part.name.split("__")[0].trim_prefix("s").split("_")
		if bits.size() == 2:
			part.visible = int(bits[0])<=show_stage and show_stage<=int(bits[1])
		if "snowload" in part.name or "vent2" in part.name: part.visible = false
		if s.site==1 and ("spoil" in part.name or "berm" in part.name or "jamb" in part.name or "offcuts" in part.name): part.visible=false
		if not preview and not s.stage: part.visible=false
		if "glow" in part.name: part.visible = not preview and s.stage == 5
		if preview:
			var ghost := vertex_mat.duplicate()
			ghost.albedo_color = Color("80cabe")
			part.material_override = ghost
	var dir := shelter.basis.z
	var spot:Vector3 = shelter.position+dir*cfg.fire_distance[s.site]
	flame.position = world(Vector2(spot.x,spot.z))+Vector3.UP*0.08
	fire.position = flame.position+Vector3.UP*0.5
	var edge:Vector3 = shelter.basis.x*(cfg.clearance[s.site]+0.64)
	var pile_pos := shelter.position+edge
	var base := world(Vector2(pile_pos.x,pile_pos.z))
	if s.pile.x > 0 or s.pile.y > 0:
		for i in s.pile.x:
			var p := base+Vector3(-0.42,0.1+(i/3)*0.19,(i%3)*0.2)
			limb(p,p+Vector3.RIGHT*0.87,0.1,0.09,Color("865334"))
		for i in s.pile.y:
			var p := base+Vector3(-0.4,0.12+i*0.15,-0.43)
			limb(p,p+Vector3.RIGHT,0.14,0.09,Color("ad8548"))
		var stack := finish(shelter)
		stack.global_transform = Transform3D.IDENTITY

func update(s,dt:float,motion:Vector2,action:String):
	time += dt
	refresh(s)
	for i in supplies.size(): supplies[i].visible = s.stock[i]>0
	var sleeping:bool = s.phase in [Sim.Phase.BED,Sim.Phase.SLEEP,Sim.Phase.WAKE,Sim.Phase.REPORT] and s.stage == 5
	if sleeping and not inside: rest(s)
	if not sleeping and inside: exit_rest()
	var darkness := smoothstep(cfg.sunset-86,cfg.sunset+cfg.clear_sky_after,s.minute)*(1.0-smoothstep(cfg.dawn-65,cfg.dawn,s.minute))
	var evening := 1.0 - smoothstep(0,115,absf(s.minute-cfg.sunset))
	sky.ambient_light_color = Color("91b6e6").lerp(Color("566389"),darkness)
	sky.background_color = Color("b7cee6").lerp(Color("192942"),darkness)
	sky.fog_light_color = sky.background_color
	sun.light_color = Color("ffe0bb").lerp(Color("ff9960"),evening).lerp(Color("99b9ff"),darkness)
	sun.light_energy = lerpf(0.34,0.12,darkness)
	# Horizontal coordinates for astronomical solar time. North lies along -Z.
	var hour:float = (s.minute-cfg.noon)*TAU/1440.0
	var lat := deg_to_rad(cfg.solar_latitude)
	var dec := deg_to_rad(cfg.solar_declination)
	var east := -cos(dec)*sin(hour)
	var north := cos(lat)*sin(dec)-sin(lat)*cos(dec)*cos(hour)
	var altitude := sin(lat)*sin(dec)+cos(lat)*cos(dec)*cos(hour)
	sun.look_at(-Vector3(east,maxf(0.08,altitude),-north),Vector3.UP)
	sun.light_energy *= smoothstep(-0.05,0.15,altitude)
	flame.scale.y = 1+sin(time*18)*0.15
	fire.light_energy = 4.0+sin(time*15)*0.4
	if inside:
		lantern.visible = s.phase in [Sim.Phase.BED,Sim.Phase.WAKE]
		var lit := Color("ffebd5") if s.site==0 and s.flame()>0 else Color("b3cef4")
		lining.albedo_color = Color.WHITE.lerp(lit,darkness*(0.46 if lantern.visible else 0.90))
		sky.background_color = Color("516a85").lerp(Color("0c1b31"),darkness)
		sky.fog_enabled = false
		var aim := section.position+(Vector3(-0.25,1.05,0.04) if s.site else Vector3(-0.15,0.55,-0.5))
		var dist := 6.3 if s.site else 4.8
		camera.position = aim+Vector3(dist,dist*0.19,0)
		camera.look_at(aim,Vector3.UP)
		return
	sky.fog_enabled = true
	hiker.visible = s.phase != Sim.Phase.PREVIEW
	var p := world(s.pos)
	hiker.position = p
	if motion.length()>0:
		hiker.rotation.y = atan2(motion.x,motion.y)
		if s.pos.distance_to(last_step)>0.48:
			var mark := MeshInstance3D.new()
			mark.mesh = footprint
			add_child(mark)
			mark.rotation.y = hiker.rotation.y
			mark.position = p+Vector3.UP*0.03+mark.basis.x*(0.11 if tracks.size()%2 else -0.11)
			tracks.append(mark)
			last_step = s.pos
			if tracks.size()>90: tracks.pop_front().queue_free()
	hiker.set_load(s.pack.x,s.pack.y)
	hiker.set_motion(motion.length()*cfg.pace,action=="survey",action in ["build","collect"],"Chop" if action=="collect" else "Dig")
	snow.position = p+Vector3(-6,6,0)
	var follow := lerpf(1.0,0.53,smoothstep(10,23.5,zoom))
	var aim := p*follow+Vector3(0,0.45,-0.85)
	if s.phase == Sim.Phase.PREVIEW: aim = shelter.position + Vector3.UP*0.6
	var offset := Vector3(0,0.62,0.785).rotated(Vector3.UP,yaw)
	if s.phase==Sim.Phase.PREVIEW:
		offset = Vector3(0.42,0.39,0.83).rotated(Vector3.UP,shelter.rotation.y)
		aim += Vector3.UP*0.3
	camera.position = aim+offset*(11 if s.phase==Sim.Phase.PREVIEW else zoom)
	camera.look_at(aim,Vector3.UP)
	for tree in trees:
		var v:Vector3 = tree.position-(aim if s.phase==Sim.Phase.PREVIEW else p)
		tree.visible = not (v.dot(offset)>0 and absf(v.dot(camera.basis.x))<2.4 and v.length()<11.5)
