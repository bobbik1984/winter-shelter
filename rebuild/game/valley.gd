extends Node3D
const Sim = preload("res://episode.gd")
const cfg = Sim.cfg
const Hiker = preload("res://scripts/player/hiker_visual.gd")
var camera := Camera3D.new()
var fill := DirectionalLight3D.new()
var sun := DirectionalLight3D.new()
var sky := Environment.new()
var hiker = Hiker.new()
var surface := SurfaceTool.new()
var vertex_mat := StandardMaterial3D.new()
var glb_mat := StandardMaterial3D.new()
var survey_flags:=[]
var trunks:=[]
var markers := []
var supplies := []
var trees := []
var shelter:Node3D
var fire := OmniLight3D.new()
var wild_models:Dictionary={}
var flame := Node3D.new()
var section := Node3D.new()
var sleeper:=Node3D.new()
var yaw: float
var zoom: float
var inside := false
var exterior:=false
var manual_lens:=false
var orbit:=0.0
var rest_zoom:=1.0
var orbit_clock:=0.0
var last_phase:=-1
var transition:=0.0
var rest_pad:=false
var seen := ""
var last_scoop := 0
var wind := AudioStreamPlayer.new()
var snow := CPUParticles3D.new()
var work_fx := CPUParticles3D.new()
var work_fx_mat := StandardMaterial3D.new()
var time := 0.0
var tree_meshes := []
var rest_origin:=Vector3.ZERO
var bed_top := 0.0
var bed_axis := Vector3.ZERO
var lantern: Node3D:
	get: return camp.lamp_glass

func world(p:Vector2) -> Vector3:
	return Vector3(p.x, region.elevation(p), p.y)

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

var camp = preload("res://winter_camp.gd").new(self)
var land = preload("res://winter_land.gd").new(self)

func reset_field_view():
	yaw = deg_to_rad(cfg.field_yaw_deg)
	zoom = cfg.field_distance

var region

func prepare(sim):
	region=sim
	land.rng.seed=sim.seed_val
	reset_field_view()
	vertex_mat.vertex_color_use_as_albedo = true
	vertex_mat.vertex_color_is_srgb = true
	vertex_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	vertex_mat.roughness = 1.0
	glb_mat.vertex_color_use_as_albedo = true
	glb_mat.vertex_color_is_srgb = false
	glb_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	glb_mat.roughness = 0.94
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var environment := WorldEnvironment.new()
	environment.environment = sky
	sky.background_mode = Environment.BG_COLOR
	sky.background_color = Color("c0d4ec")
	sky.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	sky.ambient_light_color = Color("b2ceef")
	sky.ambient_light_energy = 0.58
	sky.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	sky.tonemap_exposure = 0.83
	sky.fog_enabled = true
	sky.fog_density = 0.006
	sky.fog_light_color = Color("bdcfe2")
	add_child(environment)
	add_child(sun)
	add_child(fill)
	fill.look_at(Vector3(-0.63,-0.72,0.42),Vector3.UP)
	fill.light_color=Color("a2d6ff")
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 50.0
	sun.shadow_bias = 0.055
	sun.shadow_blur = 1.7
	sun.shadow_opacity = 0.96
	add_child(camera)
	camera.fov = 37
	camera.current = true
	if not OS.has_feature("mobile"): get_viewport().msaa_3d=Viewport.MSAA_2X
	add_child(hiker)
	add_child(section)
	add_child(sleeper)
	section.hide()
	add_child(fire)
	fire.light_color = Color("ff982e")
	fire.omni_range = cfg.flare_range
	add_child(flame)
	camp.hearth()
	land.build()
	for idx in region.region_data.log_sites.size():
		var log_model:=model(3,false)
		add_child(log_model)
		log_model.position=world(region.region_data.log_sites[idx])
		log_model.rotation.y=region.region_data.log_faces[idx]*PI/2
		for part in log_model.find_children("*","MeshInstance3D",true,false):
			part.visible=part.name.begins_with("s1_")
		trunks.append(log_model)
	for i in 2:
		var p:Vector3 = world(region.region_data.camps[i])
		# A survey pennant is placed only by a completed sounding.
		limb(p,p+Vector3.UP*1.55,0.035,0.027,Color("634739"))
		triangle(p+Vector3.UP*1.52,p+Vector3(0.56,1.39,0.08),p+Vector3.UP*1.25,Color("d64c1e"))
		markers.append(finish(self))
	add_child(snow)
	snow.amount = 350
	snow.lifetime = 5
	snow.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	snow.emission_box_extents = Vector3(15,2.5,10)
	snow.direction = Vector3(0.78,-0.62,0)
	snow.initial_velocity_min = 2.7
	snow.initial_velocity_max = 4.2
	snow.gravity = Vector3(0,-0.15,0)
	snow.spread = 12
	snow.preprocess = 4.0
	var flake := SphereMesh.new()
	flake.radial_segments=5
	flake.rings=2
	flake.radius=0.016
	flake.height=0.032
	var white := StandardMaterial3D.new()
	white.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flake.material = white
	snow.mesh = flake
	# Reusable lightweight one-shot tactile work burst (<= 14 particles).
	add_child(work_fx)
	work_fx.one_shot = true
	work_fx.emitting = false
	work_fx.explosiveness = 0.88
	work_fx.amount = 14
	work_fx.lifetime = 0.55
	work_fx.direction = Vector3(0,1,0)
	work_fx.spread = 68.0
	work_fx.initial_velocity_min = 1.1
	work_fx.initial_velocity_max = 2.5
	work_fx.gravity = Vector3(0,-5.4,0)
	var chip := BoxMesh.new()
	chip.size = Vector3(0.06,0.06,0.06)
	work_fx_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	chip.material = work_fx_mat
	work_fx.mesh = chip
	add_child(wind)
	wind.finished.connect(_loop_wind)
	air(false)

func burst(at:Vector2,kind:String):
	if inside: return
	work_fx.position = world(at)+Vector3.UP*0.36
	match kind:
		"wood":
			work_fx_mat.albedo_color = Color("b68652")
			work_fx.gravity = Vector3(0,-6.2,0)
			work_fx.initial_velocity_max = 2.6
		"spark":
			work_fx_mat.albedo_color = Color("ffd56e")
			work_fx.gravity = Vector3(0,1.4,0)
			work_fx.initial_velocity_max = 1.9
		_:
			work_fx_mat.albedo_color = Color("e6f2fc")
			work_fx.gravity = Vector3(0,-5.0,0)
			work_fx.initial_velocity_max = 2.2
	work_fx.restart()
	work_fx.emitting = true

func _loop_wind():
	wind.play()

func air(muffled:bool):
	wind.pitch_scale=1.0
	wind.stream = load("res://assets/audio/wind_muffled.wav" if muffled else "res://assets/audio/wind_open.wav")
	wind.volume_db = -12 if muffled else -8
	wind.play()

func model(id:int,cut:bool) -> Node3D:
	var name_id:String=["SnowTrench","RaisedCave","LeanTo","FallenLog"][id]
	var obj = load("res://assets/models/shelters/"+name_id+("_section" if cut else "")+".glb").instantiate()
	var mat := vertex_mat.duplicate()
	mat.vertex_color_is_srgb = false

	for part in obj.find_children("*","MeshInstance3D",true,false):
		# Exteriors have separate materials, only cutaways carry vertex colours.
		if cut: part.material_override = mat
		elif id==1:
			var key:String=part.name
			if "brow" in key or "ventcap" in key or "vent" in key:
				var tone:=vertex_mat.duplicate() as StandardMaterial3D
				tone.vertex_color_use_as_albedo=false
				if "ventcap" in key: tone.albedo_color=Color("cf5629")
				elif "vent" in key: tone.albedo_color=Color("4b5d6e")
				else: tone.albedo_color=Color("e6f0f8")
				part.material_override=tone
		elif id>=2:
			var tone:=vertex_mat.duplicate() as StandardMaterial3D
			tone.vertex_color_use_as_albedo=false
			var key:String=part.name
			tone.albedo_color=Color("6b5442")
			if "rootplate" in key: tone.albedo_color=Color("47372d")
			if "rootsnow" in key or "snow" in key: tone.albedo_color=Color("e3edf4")
			if "thatch" in key or "roofmat" in key or "weave" in key: tone.albedo_color=Color("425552")
			if "grass" in key or "lashings" in key: tone.albedo_color=Color("b79c65")
			part.material_override=tone
	return obj

func rest(s):
	inside = true
	air(true)
	rest_pad=s.padded
	# The cut model, bedding and player all share the real doorway frame.
	section.transform=shelter.transform
	if s.site>=2:
		section.position.y=world(s.center()).y
	var obj := model(s.site,true)
	section.add_child(obj)
	for name_id in ["sec_flame","sec_candle"]:
		var prop:=obj.find_child(name_id,true,false)
		if prop: prop.hide()
	for cap in obj.find_children("sec_snowload*","MeshInstance3D",true,false): cap.hide()
	var bed = obj.find_child("sec_bed",true,false)
	var bag = obj.find_child("sec_bag",true,false)
	var pillow = obj.find_child("sec_pillow",true,false)
	if s.raised: bed.position.y+=cfg.bench_rise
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
	# The lean-to bed spans the ridge. Turn the opening toward the cutaway camera.
	if s.site==2:
		obj.rotation.y=PI/2
		section.rotate_y(-PI/2)
		head=obj.transform*head
		bed_axis=obj.basis*bed_axis
	sleeper.transform=section.transform
	for part in [bed,bag,pillow]:
		part.reparent(sleeper)
	var cross := bed_axis.cross(Vector3.UP).normalized()
	hiker.set_resting(true)
	# Model's head is 1.60 m above the foot origin and the coat projects 16 cm.
	hiker.transform = section.transform*Transform3D(Basis(cross,bed_axis,Vector3.UP),head-bed_axis*1.60+Vector3.UP*0.16)
	bed_axis=section.basis*bed_axis
	rest_origin=hiker.position
	camp.inside(s,bed_top)

func exit_rest():
	inside = false
	fire.omni_range=cfg.flare_range
	exterior=false
	manual_lens=false
	last_phase=-1
	orbit=0
	rest_zoom=1.0
	orbit_clock=0
	transition=0
	section.hide()
	land.restore_sightline()
	if shelter: shelter.show()
	land.powder.set_shader_parameter("open_cut",false)
	hiker.transform = Transform3D.IDENTITY
	hiker.set_resting(false)
	for obj in section.get_children(): obj.queue_free()
	for obj in sleeper.get_children(): obj.queue_free()
	air(false)

func refresh(s):
	var key := str([s.site,s.stage,s.facing,s.phase == Sim.Phase.PREVIEW,s.pile,s.shielded,s.anchor,s.footing,s.reflector,s.fire_side])
	flame.visible = s.power(s.minute)>0
	fire.visible = flame.visible
	if seen == key: return
	seen = key
	if shelter: shelter.queue_free()
	shelter = null
	if s.site < 0: return
	shelter = model(s.site,false)
	add_child(shelter)
	shelter.position = world(s.center())
	shelter.rotation.y = s.facing*PI/2
	if s.stage>0: shelter.position.y-=s.footing*s.cut_fraction()
	var preview:bool = s.phase == Sim.Phase.PREVIEW
	var show_stage := 5 if preview else maxi(s.stage,1)
	for part in shelter.find_children("*","MeshInstance3D",true,false):
		var bits = part.name.split("__")[0].trim_prefix("s").split("_")
		if bits.size() == 2:
			part.visible = int(bits[0])<=show_stage and show_stage<=int(bits[1])
		if ("slabs" in part.name and show_stage<5) or "spoil" in part.name: part.visible=false
		if ("snowload" in part.name and s.site<2) or "vent2" in part.name: part.visible = false
		if s.site==1 and ("spoil" in part.name or "berm" in part.name or "jamb" in part.name or "offcuts" in part.name): part.visible=false
		if not preview and not s.stage: part.visible=false
		if "reflector" in part.name or "glow" in part.name: part.visible=false
		if "mound" in part.name:
			part.visible=show_stage==5
			var wall:=ShaderMaterial.new()
			wall.shader=preload("res://drift.gdshader")
			wall.set_shader_parameter("grains",land.powder.get_shader_parameter("grains"))
			# Sample a circle just outside the vault in its rotated local frame.
			var heights:=PackedFloat32Array()
			for j in 24:
				var edge:Vector3=shelter.to_global(camp.dir(j*TAU/24.0)*3.12)
				heights.append(land.point(edge).y-shelter.position.y)
			wall.set_shader_parameter("ground_ring",heights)
			part.material_override=wall
	if preview:
		for part in shelter.find_children("*","MeshInstance3D",true,false):
			part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if s.site<2:
				var ice:=vertex_mat.duplicate() as StandardMaterial3D
				ice.albedo_color=Color("8ecadc") if not s.layout_error else Color("b5c0c7")
				part.material_override=ice
	elif s.stage>0:
		if s.site<2: camp.exterior(s,show_stage)
		else: camp.timber(s,show_stage)
	flame.position = world(s.hearth())+Vector3.UP*0.08
	fire.position = flame.position+Vector3.UP*0.5
	var edge:Vector3 = shelter.basis.x*(cfg.clearance[s.site]+0.64)
	var pile_pos := shelter.position+edge
	# Follow the sampled slope at both ends. A depleted wood pile can still leave a tied
	# bundle of straw. Keep that silhouette distinct from a cut log.
	if s.pile.x > 0 or s.pile.y > 0:
		var along:=shelter.basis.z
		var across:=shelter.basis.x
		for i in s.pile.x:
			var row:Vector3=pile_pos+across*((i%3)*0.21)
			var lift:Vector3=Vector3.UP*(0.09+(i/3)*0.19)
			camp.log_piece(land.point(row-along*0.43)+lift,land.point(row+along*0.43)+lift,0.1,true)
		for i in s.pile.y:
			var row:Vector3=pile_pos+along*1.02+across*((i%3)*0.23)
			var lift:Vector3=Vector3.UP*(0.09+(i/3)*0.16)
			var a:Vector3=land.point(row-along*0.38)+lift
			var b:Vector3=land.point(row+along*0.38)+lift
			for j in 9:
				var angle:=j*TAU/9
				var strand:Vector3=(across*cos(angle)+Vector3.UP*sin(angle))*0.084
				limb(a+strand*1.4,a.lerp(b,0.5)+strand*0.68,0.036,0.03,Color("c79046"),false,4)
				limb(a.lerp(b,0.5)+strand*0.68,b+strand*1.4+along*(j%3)*0.035,0.03,0.02,Color("e5bc71"),false,4)
			limb(a.lerp(b,0.43),a.lerp(b,0.57),0.094,0.094,Color("6e4637"))
		var stack := finish(shelter)
		stack.global_transform = Transform3D.IDENTITY

func update_trail_fires(s):
	for point in wild_models.keys():
		if s.trail_fires.get(point,0)<=s.minute:
			wild_models[point].queue_free()
			wild_models.erase(point)
	for point in s.trail_fires:
		if s.trail_fires[point]<=s.minute: continue
		if not wild_models.has(point):
			var model:Node3D=flame.duplicate()
			add_child(model)
			model.position=world(point)+Vector3.UP*0.08
			model.scale=Vector3.ONE
			for part in ["Coals","Tongues"]:
				var mesh:MeshInstance3D=model.get_node(part)
				mesh.material_override=mesh.material_override.duplicate()
			var light:OmniLight3D=fire.duplicate()
			model.add_child(light)
			light.position=Vector3.UP*0.5
			light.name="Glow"
			light.show()
			wild_models[point]=model
		var pit:Node3D=wild_models[point]
		pit.position.y=world(point).y+0.025-cfg.snow_sink.y*s.surface_history.sample(point).z
		pit.visible=true
		var strength:float=s.trail_power(point)
		camp.show_fire(pit,strength,true,time)
		pit.get_node("Glow").light_energy=1.35*strength

func update(s,dt:float,motion:Vector2,action:String,dig_progress:=0.0):
	var history=s.surface_history
	history.sync(s)
	if s.phase==Sim.Phase.FIELD and not motion.is_zero_approx():
		history.walk(s.pos,motion,float(s.pack.x)/cfg.capacity)
	if s.phase!=Sim.Phase.REPORT:
		history.display(s.center() if inside and s.site>=0 else s.pos,land.powder)
		land.powder.set_shader_parameter("snowfall",s.snowfall)
	time += dt
	hiker.set_body_state(s.warmth,motion.length()>0 or not action.is_empty())
	refresh(s)
	for idx in trunks.size():
		trunks[idx].visible=s.in_bounds(region.region_data.log_sites[idx]) and not (s.site==3 and s.anchor==region.region_data.log_sites[idx] and (s.stage or s.phase==Sim.Phase.PREVIEW))
	for i in 2:
		markers[i].visible = s.probes.has(i) and (s.site<0 or (s.site==i and not s.stage and s.phase!=Sim.Phase.PREVIEW))
	while survey_flags.size()<s.samples.size():
		var flag:=MeshInstance3D.new()
		add_child(flag)
		flag.mesh=markers[0].mesh
		flag.material_override=vertex_mat
		survey_flags.append(flag)
	for idx in survey_flags.size():
		var flag:MeshInstance3D=survey_flags[idx]
		flag.visible=false
		if idx>=s.samples.size() or (s.site>=0 and s.phase!=Sim.Phase.PREVIEW): continue
		var pt:Vector2=s.samples[idx]
		if pt.distance_to(region.region_data.camps[0])<=cfg.probe_reach or pt.distance_to(region.region_data.camps[1])<=cfg.probe_reach: continue
		flag.visible=true
		flag.position=world(pt)-world(region.region_data.camps[0])
	for i in supplies.size():
		var tree:MeshInstance3D=supplies[i]
		tree.visible=s.stock[i]>0 or (region.region_data.resources[i][1]==2 and s.in_bounds(region.region_data.resources[i][0]) and not (s.deep and cfg.sparse_stock.get(i,-1)==0))
		if i in region.region_data.snags and tree.visible:
			if s.standing(i):
				tree.rotation=Vector3.ZERO
				tree.scale.y=1
			else:
				var line:Vector2=region.region_data.snags[i].normalized()
				var length:float=3.43*minf(1.0,float(s.stock[i])/maxi(1,region.region_data.resources[i][2]-cfg.bundles.x))
				var tip:=world(region.region_data.resources[i][0]+line*length)
				var tilt:=atan2(length,tip.y+0.12-tree.position.y)
				var incline:=acos(clampf(tree.basis.y.normalized().y,-1,1))
				tree.rotation=Vector3(move_toward(incline,tilt,dt*(1.5+incline*5)),atan2(line.x,line.y),0)
				tree.scale.y=maxf(0.01,length/3.43)
	var sleeping:bool = s.phase in [Sim.Phase.BED,Sim.Phase.SLEEP,Sim.Phase.WAKE] or (s.phase==Sim.Phase.REPORT and s.asleep>0 and inside)
	if sleeping and inside and rest_pad!=s.padded: exit_rest()
	if sleeping and not inside: rest(s)
	if not sleeping and inside: exit_rest()
	update_trail_fires(s)
	# The solar clock follows fractional work time between integer simulation ticks.
	var solar_time:float=s.minute+s.work_part
	var darkness := smoothstep(cfg.sunset-25,cfg.sunset+cfg.clear_sky_after,solar_time)*(1.0-smoothstep(cfg.dawn-65,cfg.dawn,solar_time))
	var evening := maxf(1.0-smoothstep(0,128,absf(solar_time-cfg.sunset+26)),smoothstep(cfg.dawn-53,cfg.dawn,solar_time))
	sky.ambient_light_color = Color("96bae5").lerp(Color("969ece"),evening).lerp(Color("597ab6"),darkness)
	sky.background_color = Color("d1e1ed").lerp(Color("ffa880"),evening).lerp(Color("476396"),darkness)
	sky.fog_light_color = sky.background_color
	sky.tonemap_exposure = 0.79+darkness*0.16
	sky.ambient_light_energy = 0.56-darkness*0.08
	fill.light_energy = darkness*(0.36 if inside else 0.21)+smoothstep(cfg.dawn-57,cfg.dawn,solar_time)*0.37
	fill.light_color=Color("a2d6ff").lerp(Color("ffc480"),smoothstep(cfg.dawn-58,cfg.dawn,solar_time))
	sun.light_color = Color("fff2df").lerp(Color("ffb267"),evening).lerp(Color("99b9ff"),darkness)
	sun.light_energy = lerpf(0.408+evening*0.375,0.12,darkness)
	# Horizontal coordinates for astronomical solar time. North lies along -Z.
	var hour:float = (solar_time-cfg.noon)*TAU/1440.0
	var lat := deg_to_rad(cfg.solar_latitude)
	var dec := deg_to_rad(cfg.solar_declination)
	var east := -cos(dec)*sin(hour)
	var north := cos(lat)*sin(dec)-sin(lat)*cos(dec)*cos(hour)
	var altitude := sin(lat)*sin(dec)+cos(lat)*cos(dec)*cos(hour)
	var sun_vec:=Vector3(east,maxf(0.08,altitude),-north).normalized()
	sun.look_at(-sun_vec,Vector3.UP)
	sun.light_energy *= smoothstep(-0.07,0.08,altitude)
	land.powder.set_shader_parameter("sunlight",1.0-darkness)
	land.powder.set_shader_parameter("evening",evening)
	land.powder.set_shader_parameter("sun_dir",sun_vec)
	var wind_blow:Vector2=-s.active_wind().normalized() if s.has_method("active_wind") else -cfg.wind_from.normalized()
	land.powder.set_shader_parameter("wind_dir",wind_blow)
	land.stir(s,dt,wind_blow*s.wind_scale()*(1.0+Sim.front(s.minute)))
	if land.crag_mat.shader:
		land.crag_mat.set_shader_parameter("sunlight",1.0-darkness)
		land.crag_mat.set_shader_parameter("wind_dir",wind_blow)
	if camp.flame_mat:
		camp.flame_mat.set_shader_parameter("wind_dir",wind_blow)
		var push:=Vector3(wind_blow.x,0,wind_blow.y)
		camp.smoke.gravity=push*s.wind_scale()
		camp.sparks.gravity=push*0.65*s.wind_scale()
	var preview:bool=s.phase==Sim.Phase.PREVIEW
	var field_anchor:=world(s.pos)
	var walker:Vector2=s.pos
	if preview:
		var stand:Vector2=cfg.preview_stand[s.site]
		# Keep the figure beside the footprint, independent of doorway rotation.
		walker=s.center()+stand.rotated(-yaw)
	land.powder.set_shader_parameter("walker",walker)
	var footprint_center:=Vector3(99,99,1)
	if s.site in [0,1] and (s.stage==0 or (s.site==1 and s.stage==1)):
		dig_progress=maxf(dig_progress,smoothstep(0,1,s.step_progress()))
	if s.site>=0 and (s.stage or dig_progress>0):
		var anchor:Vector2=s.center()
		footprint_center=Vector3(anchor.x,anchor.y,cfg.clearance[s.site]+0.66)
	land.powder.set_shader_parameter("camp",footprint_center)
	var axis:Vector2=s.entrance_axis() if s.site>=0 else Vector2.DOWN
	var fraction:float=s.cut_fraction(dig_progress)
	var floor_y:float=world(s.center()).y-s.footing*fraction if fraction>0 else (section.position.y if inside else 0.0)
	if s.site==1 and s.stage==1 and shelter: shelter.position.y=floor_y
	var scoop:=int(dig_progress*3.0)
	if scoop>last_scoop:
		burst(s.center()+axis.orthogonal()*(1.1 if scoop%2 else -1.1),"snow")
	last_scoop=scoop
	land.powder.set_shader_parameter("dig",Vector4(axis.x,axis.y,floor_y,float(s.site) if fraction>0 else -1.0))
	land.powder.set_shader_parameter("excavation",Vector2(fraction,cfg.spoil_rise*minf(1.0,s.footing)*fraction))
	var intensity:=clampf(s.power(s.minute),0.0,1.45)
	if s.fire_end and s.site>=0:
		flame.position.y=world(s.hearth()).y+0.025-cfg.snow_sink.y*history.sample(s.hearth()).z
	if flame.visible: camp.show_fire(flame,intensity,s.flame()>0,time)
	fire.light_color = Color("d84919").lerp(Color("ff9b34"),clampf(intensity,0.0,1.0))
	fire.light_energy = intensity*(1.12+darkness*1.34)*(1.0+sin(time*12)*0.07+cos(time*21)*0.045)
	var gust:float=s.gust_at(s.pos,s.minute)
	var audible:float=s.local_wind(s.pos)*s.wind_scale()
	if inside:
		audible=s.bed_wind(s.minute)
		gust=audible*(1.0+Sim.front(s.minute))
	var wf:Vector2=s.active_wind()
	wind.volume_db=lerpf(wind.volume_db,lerpf(-32 if inside else -30,-17 if inside else -9,clampf(audible,0.0,1.2))+minf(5,Sim.front(s.minute)*4)*minf(1.0,audible),minf(dt*7,1))
	wind.pitch_scale=lerpf(wind.pitch_scale,clampf(0.76+0.27*gust,0.78,1.36),minf(dt*5,1))
	snow.gravity=Vector3(-wf.x*maxf(0,gust-1)*4,-0.15,-wf.y*maxf(0,gust-1)*4)
	snow.direction=Vector3(-wf.x*maxf(0.25,gust),-0.79,-wf.y*maxf(0.25,gust)).normalized()
	snow.emitting=s.has_vent_clog()
	snow.position = (world(s.center()) if inside else field_anchor)+Vector3(wf.x*6,6,wf.y*6)
	sky.fog_density=lerpf(0.006,cfg.night_fog,darkness)
	if inside:
		night_view(s,dt,darkness)
		return
	sky.fog_enabled = true
	hiker.visible = true
	var p := world(walker)
	var wear:Vector3=history.sample(walker)
	p.y-=Vector2(wear.x,wear.z).dot(cfg.snow_sink)
	# Blend onto the excavated entrance ramp using the same profile as earthworks.
	if fraction>0.0:
		var local:Vector3=shelter.to_local(p)
		var end:=3.16 if s.site==1 else 1.98
		var sill:float=floor_y+(-0.045 if s.site==1 and s.stage>=2 else 0.015)
		var ramp:=lerpf(sill,p.y,smoothstep(end-1.1,end,local.z))
		if local.z>0:
			var descent:=1.0 if s.stage else smoothstep(0.0,0.38,fraction)
			p.y=lerpf(p.y,ramp,descent*(1.0-smoothstep(0.44,0.73,absf(local.x))))
	hiker.position = p
	if preview:
		var inward:Vector2=s.center()-walker
		hiker.rotation.y=atan2(inward.x,inward.y)
	elif s.near_fire() and s.flame() and motion.length()==0:
		var face:Vector2=s.hearth()-s.pos
		hiker.rotation.y=atan2(face.x,face.y)
	if motion.length()>0:
		hiker.rotation.y = atan2(motion.x,motion.y)
	hiker.set_load(s.pack.x,s.pack.y)
	var resource:int=s.resource() if action=="collect" else -1
	var chop:bool=s.chopping(resource)
	if action=="build" and s.site>=0:
		chop=s.timber_step(s.stage)
		var aim_build:Vector2=s.center()-s.pos
		hiker.rotation.y=atan2(aim_build.x,aim_build.y)
	if resource>=0:
		var aim_at:Vector2=region.region_data.resources[resource][0]-s.pos
		hiker.rotation.y=atan2(aim_at.x,aim_at.y)
	hiker.set_motion(motion.length()*cfg.pace,action=="survey" or (resource>=0 and not chop),action=="build" or chop,"Chop" if chop else "Dig")
	var follow := lerpf(1.0,0.53,smoothstep(10,cfg.field_distance,zoom))
	follow=lerpf(follow,1.0,smoothstep(cfg.camera_follow_start,cfg.camera_follow_full,s.pos.length()))
	# Follow the simulated position in both field and preview, never the reference figure.
	var aim := field_anchor*follow+Vector3(0,0.45,-0.85)
	var pitch := deg_to_rad(cfg.field_pitch_deg)
	var offset := Vector3(0,sin(pitch),cos(pitch)).rotated(Vector3.UP,yaw)
	camera.position = aim+offset*zoom
	camera.look_at(aim,Vector3.UP)
	if preview:
		# Keep trunks out of the standing figure's silhouette. Field visibility is
		# restored from stock above on every frame, including cancel and confirm.
		for i in supplies.size():
			if not supplies[i].visible or (not s.standing(i) and region.region_data.resources[i][1]!=2): continue
			var delta:=world(region.region_data.resources[i][0])-p
			if delta.dot(offset)>0 and absf(delta.dot(camera.basis.x))<cfg.preview_margin:
				supplies[i].hide()
	var lateral:float=cfg.preview_tree_width if preview else cfg.tree_fade_width
	for tree in trees:
		var v:Vector3 = tree.position-(shelter.position if preview else field_anchor)
		land.detail_at(tree,v.length_squared())
		tree.visible = not (v.dot(offset)>0 and absf(v.dot(camera.basis.x))<lateral and v.length()<cfg.tree_fade_range)


func switch_lens():
	manual_lens=true
	exterior=not exterior
	transition=1.0 if exterior else 0.0

func night_view(s,dt:float,darkness:float):
	if last_phase!=s.phase:
		if not manual_lens:
			exterior=s.phase==Sim.Phase.SLEEP or s.fire_stir
			if not exterior: transition=0
		last_phase=s.phase
	if exterior:
		transition=minf(1.0,transition+dt)
		orbit_clock+=dt
	var blend:=smoothstep(0,1,transition)
	var covered:=blend>0.42
	shelter.visible=covered
	section.visible=not covered
	hiker.visible=not covered or s.site>=2
	sleeper.visible=hiker.visible
	camp.light_section(s)
	# Local movement only. Keep the quilt seams on the mat.
	var stress:=1.0-smoothstep(cfg.critical,cfg.cool_at,s.warmth)
	var breath:=sin(TAU*time/cfg.breath_cycle)
	var shiver:float=stress*cfg.shiver_size*sin(time*cfg.shiver_rate)*smoothstep(-0.2,0.4,breath)
	hiker.position=rest_origin+Vector3.UP*(cfg.shiver_size*breath*0.28)+camera.basis.x*shiver
	# No unshadowed outdoor point light leaking through a closed cutaway.
	fire.omni_range=cfg.flare_range if covered or s.site>=2 else minf(cfg.flare_range,cfg.fire_distance[s.site]*0.62)
	land.powder.set_shader_parameter("open_cut",not covered)
	# Stay on the side that looks through the open section. Pull back toward the
	# entrance on falling asleep. The hearth remains at its chosen world position.
	var door:=shelter.basis.z
	var side:=shelter.basis.x
	var bearing:float=lerpf(1.01 if s.site==2 else 0.0,0.74+cfg.orbit_limit*sin(orbit_clock*cfg.orbit_rate)+orbit,blend)
	var pitch:=deg_to_rad(lerpf(cfg.camp_pitch.x+(5 if s.site==2 else 0),cfg.camp_pitch.y,blend))
	var direction:Vector3=(side*cos(bearing)+door*sin(bearing))*cos(pitch)+Vector3.UP*sin(pitch)
	var bed:=section.position+Vector3.UP*(0.61 if s.site==1 else 0.40)
	var outside:=world(s.center())+door*0.84+Vector3.UP*(0.18 if s.site>=2 else -0.07)
	if s.site==1:
		outside=outside.lerp(section.position+door*1.6+Vector3.UP*0.57,0.57)
	var aim:=bed.lerp(outside,blend)
	var radius:float=lerpf(cfg.bed_distances[s.site],cfg.night_distance[s.site]*rest_zoom,blend)
	camera.position=aim+direction*radius
	if covered:
		# Keep the line of sight above an intervening hillside, even on a free orbit.
		for j in range(2,7):
			var t:=j/6.0
			var ray:=aim.lerp(camera.position,t)
			var ground:float=region.elevation(Vector2(ray.x,ray.z))
			camera.position.y+=maxf(0,ground+0.45-ray.y)/t
	camera.look_at(aim,Vector3.UP)
	land.sightline(aim,camera.position,cfg.preview_tree_width if not covered else cfg.tree_fade_width)
	# Cull only vegetation crossing the view corridor, never the surrounding forest.
	for tree in trees:
		var v:Vector3=tree.position-aim
		var along:=v.dot(Vector3(direction.x,0,direction.z))
		tree.visible=not (along>0 and along<radius and absf(v.dot(camera.basis.x))<cfg.tree_fade_width)
		land.detail_at(tree,v.length_squared())
	for i in supplies.size():
		if not supplies[i].visible: continue
		var v:Vector3=world(region.region_data.resources[i][0])-aim
		if v.dot(Vector3(direction.x,0,direction.z))>0 and absf(v.dot(camera.basis.x))<cfg.tree_fade_width:
			supplies[i].hide()
	# A cool moonlit valley should still leave the warm light local to the fire.
	sky.ambient_light_energy-=darkness*0.10
