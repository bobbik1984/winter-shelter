extends "res://brush.gd"
## Geometry is local to the entrance frame (+Z out) or the detached side cut (+X).
var skyline:ImageTexture
var banks:Dictionary={}
var sparks:=CPUParticles3D.new()
var smoke:=CPUParticles3D.new()
var lamp:OmniLight3D
var bounce:OmniLight3D
var door_flame:Node3D
var embers:OmniLight3D
var inner_snow:CPUParticles3D
var backdrop:MeshInstance3D
var lamp_glass:MeshInstance3D

func hearth():
	# The firelight lives outside the door. Ash, charcoal and wood stay below the glow.
	for i in 13:
		var a:=dir(TAU*i/13)*rand(0.38,0.46)
		lump(a,Vector3(0.12,rand(0.08,0.16),0.12),Color("4d4241"),5)
	for i in 7:
		var axis:=dir(i*2.39)
		log_piece(axis*0.32,axis*(-0.12)+U*rand(0.14,0.35),0.063)
	v.finish(v.flame)
	var hot:=v.vertex_mat.duplicate() as StandardMaterial3D
	hot.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	for i in 13:
		var root:=dir(i*2.39)*rand(0.036,0.24)+U*0.13
		var h:=rand(0.32,0.71)
		var mid:=root*0.75+U*h*0.52
		v.limb(root,mid,0.079,0.085,Color("ffe957"))
		v.limb(mid,mid+U*h*0.69+X*rand(0.02,0.15),0.087,0.002,Color("ff7721"))
	for i in 17:
		var p:=dir(i*2.39)*rand(0.14,0.28)+U*0.14
		v.limb(p,p+U*rand(0.05,0.36)+X*0.036,0.052,0.005,Color("fff7c3"))
	v.finish(v.flame).material_override=hot
	for cloud in [smoke,sparks]:
		var mist:bool=cloud==smoke
		v.flame.add_child(cloud)
		cloud.position.y=0.66 if mist else 0.28
		cloud.amount=18 if mist else 32
		cloud.direction=Vector3(0.35,1,0)
		cloud.spread=15
		cloud.lifetime=2.45 if mist else 1.3
		cloud.preprocess=2.5
		cloud.initial_velocity_min=0.47
		cloud.initial_velocity_max=1.24
		cloud.gravity=Vector3(0.79,0,0)
		var dots:=SphereMesh.new()
		dots.radial_segments=6
		dots.rings=3
		dots.radius=0.14 if mist else 0.014
		dots.height=0.28 if mist else 0.038
		var mat:=hot.duplicate() as StandardMaterial3D
		mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
		dots.material=mat
		cloud.mesh=dots
		var gradient:=Gradient.new()
		gradient.colors=PackedColorArray([Color("a1abb512"),Color("d3e2e900")] if mist else [Color("fff898"),Color("ff421500")])
		cloud.color_ramp=gradient
		var scale_curve:=Curve.new()
		scale_curve.max_value=3
		scale_curve.add_point(Vector2(0,0.6 if mist else 1))
		scale_curve.add_point(Vector2(1,2.4 if mist else 0.05))
		cloud.scale_amount_curve=scale_curve

func exterior(s,stage:int):
	rng.seed=cfg.map_seed+s.site
	var cave:bool=s.site==1
	var root:Node3D=v.shelter
	var key:=Vector3i(s.site,s.facing,stage+(6 if s.shielded else 0))
	if banks.has(key):
		var cached:=MeshInstance3D.new()
		cached.mesh=banks[key]
		cached.material_override=v.vertex_mat
		root.add_child(cached)
		return
	for side in [-1,1]:
		# Spoil is heaped against the shell. Leave the middle of the entrance walkable.
		for i in 16:
			var z:=rand(-2.08,1.36)
			var x:=float(side)*(sqrt(maxf(0.1,5.35-z*z))*0.93 if cave else 1.04)
			var p:=Vector3(x,0,z)
			var ground:float=point(root.to_global(p)).y-root.position.y
			p.y=ground*0.6-0.07
			var h:=rand(0.28,0.65) if cave else rand(0.24,0.48)
			lump(p,Vector3(rand(0.32,0.75),h+absf(ground)*0.64,rand(0.48,0.86)),WHITE,8,0.15,0.1)
		if cave:
			for j in 6:
				var p:=Vector3((0.86+rand(-0.07,0.15))*side,0,1.96+j*0.145)
				var y:=point(root.to_global(p)).y-root.position.y
				p.y=y*0.65
				lump(p,Vector3(0.59,rand(0.18,0.34)+absf(y)*0.42,0.81),WHITE)
		if stage>=2 and not cave:
			# exposed ends of retaining logs and uneven spruce skirts
			for j in 4:
				var q:=Vector3(0.97*side,0.12+j*0.205,1.01)
				log_piece(q-Z*0.46,q+Z*rand(0.06,0.16),0.096)
	if cave and stage>=2:
		# Shadowed return inside the tunnel, with a broken lip around the arched opening.
		lump(Vector3(0,0.44,1.62),Vector3(0.68,0.66,0.12),Color("132338"),11)
		for i in 17:
			var a:=PI*i/16.0
			var o:=Vector3(cos(a)*0.67,0.41+sin(a)*0.71,2.03-sin(a)*0.24)
			lump(o,Vector3(0.29,0.19,0.32),WHITE,8,a,0.09)
		# Ramp the excavated sill into the sampled slope for every entrance heading.
		for j in 14:
			var a:=1.51+0.102*j
			var b:=a+0.102
			var line:=[]
			for z in [a,b]:
				for x in [-0.69,0.69]:
					var p:=Vector3(x,0,z)
					var ground:float=point(root.to_global(p)).y-root.position.y
					p.y=lerpf(0.06,ground-0.044,smoothstep(2.01,2.91,z))
					line.append(p)
			v.triangle(line[0],line[2],line[1],Color("b8d1df"))
			v.triangle(line[1],line[2],line[3],Color("b8d1df"))
			for i in 2:
				v.triangle(line[i],line[i+2],line[i]-U*1.6,WHITE)
				v.triangle(line[i+2],line[i+2]-U*1.6,line[i]-U*1.6,WHITE)
		for j in 24:
			var a:=j*TAU/24.0
			var p:=dir(a)*2.04
			if p.z>1.7: continue
			var y:=point(root.to_global(p)).y-root.position.y
			p.y=(y+0.39)*0.5
			lump(p,Vector3(rand(0.56,0.97),maxf(0.26,0.56-y*0.58),0.91),WHITE,10,a,0.08)
	if cave and stage>=4:
		for i in 5: lump(Vector3(0.06*i-0.17,2.39,0.06),Vector3(0.19,0.092,0.17),WHITE)
		v.triangle(Vector3(0,2.71,0.1),Vector3(0.36,2.67,0.18),Vector3(0,2.6,0.1),Color("ba4121"))
	if not cave and stage>=4:
		for i in 8:
			var z:=0.99-i*0.42
			log_piece(Vector3(-1.14,0.99,z),Vector3(1.14,0.99,z+0.04),0.081)
		for i in 62:
			var side:=1 if i%2 else -1
			var p:=Vector3(0.61*side,1.13,rand(-2.03,0.86))
			bough(p,Vector3(side*rand(0.56,0.86),rand(-0.5,-0.19),rand(-0.3,0.36)),rand(0.11,0.22),i%4==0)
		for i in 20:
			bough(Vector3(rand(-1.04,1.04),1.12,0.49),Vector3(rand(-0.19,0.2),rand(-0.38,-0.09),0.7),0.14,i%6==0)
		if stage==5:
			for i in 24:
				lump(Vector3(rand(-0.42,0.42),rand(1.18,1.27),rand(-1.83,0.58)),Vector3(rand(0.71,1.03),rand(0.18,0.31),rand(0.62,0.94)),WHITE,11,rand(-0.34,0.34),0.07)
			log_piece(Vector3(-0.67,1.45,-1.91),Vector3(-0.61,1.48,0.77),0.067,true)
			lump(Vector3(0,0.39,0.67),Vector3(0.65,0.51,0.15),Color("1c2930"))
	if stage==5:
		for j in 9:
			var z:=2.04 if cave else 1.11
			var x:=rand(-0.53,0.53)
			var y:=0.94-x*x*0.72 if cave else 0.99
			var a:=Vector3(x,y,z)
			v.limb(a,a-U*rand(0.06,0.2),0.028,0.001,Color("adcce0"))
	if s.shielded:
		# Low wing outside the windward jamb. Keep the walking line open.
		var side:=1.0 if root.basis.x.x<0 else -1.0
		for j in 5:
			var q:=Vector3(side*0.91,0, (2.56 if cave else 1.33)+j*0.18)
			q.y=point(root.to_global(q)).y-root.position.y
			lump(q,Vector3(0.32,0.65-j*0.052,0.4),WHITE)
			bough(q+U*(0.58-j*0.052),Z*0.34-U*0.21,0.22,true)
	banks[key]=v.finish(root).mesh

func backdrop_world(cave:bool):
	var section:Node3D=v.section
	backdrop=MeshInstance3D.new()
	var plane:=QuadMesh.new()
	plane.size=Vector2(48,26)
	var mat:=ShaderMaterial.new()
	mat.shader=preload("res://treeline.gdshader")
	if not skyline:
		# Three depth bands in a single strip. Build once and share across nights.
		var lut:=Image.create(2048,1,false,Image.FORMAT_RGB8)
		var peaks:=FastNoiseLite.new()
		peaks.seed=cfg.map_seed
		peaks.noise_type=FastNoiseLite.TYPE_VALUE
		peaks.fractal_octaves=6
		peaks.frequency=0.012
		for i in 2048:
			var h:=peaks.get_noise_1d(i)
			var m:=peaks.get_noise_1d(i*0.76+3267)
			var t:=peaks.get_noise_1d(i*0.62+1201)
			lut.set_pixel(i,0,Color(0.46+h*0.52,0.48+m*0.51,0.5+t*0.47))
		skyline=ImageTexture.create_from_image(lut)
	mat.set_shader_parameter("terrain",skyline)
	plane.material=mat
	backdrop.mesh=plane
	backdrop.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	section.add_child(backdrop)
	backdrop.position=Vector3(-16,0,0)
	backdrop.rotation.y=PI/2
	# A band of trees at a real depth, seen beyond the sliced bank.
	for j in 15:
		var tree:=MeshInstance3D.new()
		var side:=1 if j%2 else -1
		var h:=rand(0.22,0.54)
		tree.mesh=v.tree_meshes[6+j%3 if j%3 else j%4]
		tree.material_override=v.vertex_mat
		tree.scale=Vector3.ONE*h
		tree.position=Vector3(rand(-7,-2.8),-0.85,(2.48+rand(0.25,4.1))*side)
		if not cave: tree.position.z-=0.5
		tree.rotation.y=rand(0,TAU)
		tree.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		section.add_child(tree)
	for j in 26:
		var a:=rand(-6,6)
		var d:=rand(-5.8,-2.46)
		lump(Vector3(d,-0.44,a),Vector3(2.1,rand(0.49,0.85),1.9),WHITE,10,0.11,0.09)
	for i in 2:
		var sign_x:=1 if not i else -1
		for j in 14:
			var p:=Vector3(rand(-1.96,-0.69),-0.04,(2.17+rand(0.13,3.7))*sign_x)
			if not cave: p.z-=0.55
			lump(p,Vector3(1.19,rand(0.18,0.51),1.04),WHITE)
			if j%3==0:
				for k in 6:
					var b:=p+dir(k*1.24)*0.38+U*rand(0.22,0.82)
					v.limb(p,b,0.016,0.005,BARK,false,4)
					v.limb(b.lerp(p,0.48),b+dir(k)*0.12,0.012,0.003,BARK,false,4)
	# Layered blue snow below the cut, crisp upper rim flush with the floor.
	for i in 6:
		var a:=Vector3(-0.86,-0.105-i*0.14,-0.24)
		var shade:=Color("aec8e0").lerp(Color("486183"),i*0.19)
		lump(a,Vector3(0.94+0.024*i,0.186,7),shade,28,0,0.06)
		var q:=Vector3(0.29,-0.1-i*0.14,0)
		v.triangle(q+Z*7,q-Z*7,q+Z*7-U*0.15,shade)
		v.triangle(q-Z*7,q-Z*7-U*0.15,q+Z*7-U*0.15,shade)
	for j in 51:
		var p:=Vector3(rand(-0.06,0.09),rand(-0.135,-0.103),rand(-4.7,4.7))
		lump(p,Vector3(0.18,rand(0.085,0.142),0.31),WHITE,6)
	v.finish(section)
	inner_snow=CPUParticles3D.new()
	section.add_child(inner_snow)
	inner_snow.mesh=v.snow.mesh
	inner_snow.scale_amount_min=0.26
	inner_snow.scale_amount_max=1.1
	inner_snow.amount=204
	inner_snow.position=Vector3(-3.9,3.65,2.1)
	inner_snow.emission_shape=CPUParticles3D.EMISSION_SHAPE_BOX
	inner_snow.emission_box_extents=Vector3(1.2,1.28,6.5)
	inner_snow.direction=Vector3(0,-1,-1)
	inner_snow.spread=11
	inner_snow.lifetime=5.0
	inner_snow.gravity=Vector3.ZERO
	inner_snow.initial_velocity_min=0.95
	inner_snow.initial_velocity_max=1.8
	inner_snow.preprocess=4.0

func inside(s,bed_top:float):
	var cave:bool=s.site==1
	var section:Node3D=v.section
	rng.seed=cfg.map_seed+9+s.site
	backdrop_world(cave)
	# Bedding sprigs spread out below the mat on the open face of the cut.
	var height:=0.46 if cave else 0.08
	var at_x:float=-0.18 if cave else -0.08
	for j in 76:
		var p:=Vector3(at_x-0.36,height+rand(0,0.036),rand(-1.56,0.25))
		bough(p,Vector3(rand(0.34,0.55),rand(-0.068,0.009),rand(-0.29,0.23)),rand(0.044,0.092),false,false)
		if s.padded:
			v.limb(p+U*0.066,p+X*rand(0.42,0.51)+U*0.087,0.016,0.009,Color("b9894e"),false,3)
	# Insulated foot box. Sewn transverse baffles taper at the ankles.
	var axis:Vector3=v.bed_axis
	var origin:Vector3=v.hiker.position-section.position
	quilt(origin,axis,bed_top)
	lump(Vector3(origin.x,bed_top+0.01,origin.z-1.59),Vector3(0.26,0.086,0.223),Color("be8647"),10,0,0.02)
	if not cave:
		for i in 18:
			var p:=Vector3(-0.02,1.24,rand(-2.18,0.76))
			lump(p-X*0.46,Vector3(0.51,rand(0.091,0.19),0.4),WHITE,8)
		for j in 34:
			var eave:=Vector3(-0.19,1.204,rand(-2.1,0.65))
			bough(eave,Vector3(rand(0.21,0.31),rand(-0.11,-0.02),rand(-0.17,0.16)),0.081,j%4==0,false)
		for j in 15:
			bough(Vector3(-0.46,1.12,0.43),Vector3(rand(-0.26,0.41),rand(-0.39,-0.13),rand(0.49,0.86)),0.175,j%4==0)
		for j in mini(3,s.pile.x):
			log_piece(Vector3(-1,0.097+(j/2)*0.175,1.28+j%2*0.22),Vector3(-0.12,0.097+(j/2)*0.175,1.28+j%2*0.22),0.106)
	else:
		for j in 16:
			var a:=PI*j/15.0
			var p:=Vector3(-0.35,2.18*sin(a),2.33*cos(a)-0.24)
			if p.z>1.3 and p.y<0.93: continue
			lump(p,Vector3(0.32,0.19,0.28),Color("e3eff8"),8)
	# At night the only light inside is the inspection candle, extinguished during sleep.
	var lamp_at:=Vector3(-0.126,height+0.1,-1.825)
	v.limb(lamp_at-U*0.11,lamp_at+U*0.036,0.057,0.053,Color("ffe4a4"))
	v.limb(lamp_at+U*0.038,lamp_at+U*0.087,0.009,0.009,BARK)
	v.finish(section)
	v.limb(lamp_at+U*0.064,lamp_at+U*0.17,0.04,0.002,Color("ffec85"))
	lamp_glass=v.finish(section)
	var wick:StandardMaterial3D=v.vertex_mat.duplicate()
	wick.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	lamp_glass.material_override=wick
	lamp=OmniLight3D.new()
	lamp.light_color=Color("ffae51")
	lamp.omni_range=3.2
	section.add_child(lamp)
	lamp.position=lamp_at+Vector3(0.52,0.46,0.04)
	bounce=OmniLight3D.new()
	bounce.light_color=Color("ff8437")
	bounce.omni_range=3.4
	section.add_child(bounce)
	bounce.position=Vector3(0.15,0.6,1.46)
	# The section is a separate coordinate system. Its fire reuses the actual hearth mesh.
	door_flame=v.flame.duplicate()
	section.add_child(door_flame)
	door_flame.position=Vector3(-0.34,0.155,3.15 if cave else 1.99)
	door_flame.scale=Vector3.ONE*0.67
	embers=OmniLight3D.new()
	door_flame.add_child(embers)
	embers.light_color=Color("ff7927")
	embers.omni_range=1.57
	embers.position=Vector3(0.11,0.47,0.06)

func light_section(s,darkness:float):
	var awake:bool=s.phase in [Sim.Phase.BED,Sim.Phase.WAKE]
	lamp.visible=awake
	lamp_glass.visible=awake
	lamp.light_energy=1.12+sin(v.time*13)*0.054
	var strength:float=s.power(s.minute)
	door_flame.visible=strength>0
	door_flame.scale.y=maxf(0.1,strength)*(0.64+sin(v.time*17)*0.071)
	embers.light_energy=strength*(2.67+sin(v.time*14)*0.2)
	bounce.visible=s.heat>0.01
	bounce.light_energy=(s.heat/cfg.fire_gain)*(0.82+sin(v.time*11)*0.08)
	var mat:ShaderMaterial=backdrop.mesh.material
	mat.set_shader_parameter("night",darkness)
	mat.set_shader_parameter("dawn",smoothstep(cfg.dawn-63,cfg.dawn,s.minute))

func quilt(origin:Vector3,axis:Vector3,bed_top:float):
	# A continuous shell, stitched across the calves, ending below the folded arms.
	var prev:=PackedVector3Array()
	for i in 49:
		var t:=i/48.0
		var seam:=pow(absf(cos(t*PI*7)),5)
		var w:float=lerpf(0.284,0.365,t)-seam*0.014
		var h:float=lerpf(0.31,0.418,t)-seam*0.029+0.035*cos(5*t)
		var row:=PackedVector3Array()
		var center:=origin+axis*(t*1.035-0.132)
		center.y=bed_top-0.003
		var col:=Color("cb5424").lerp(Color("843a1e"),seam*0.79)
		if i>44 or i<3: col=Color("482f29")
		for j in 17:
			var a:=PI*j/16.0
			var p:=center+X*w*cos(a)+U*h*pow(sin(a) if j<16 else 0.0,0.72)
			row.append(p)
			if j==0: continue
			if i==0 or i==48:
				v.triangle(center,row[j-1],p,Color("522f23"))
			if i>0:
				var fabric:=col if j!=7 else Color("633324")
				v.triangle(prev[j-1],prev[j],row[j],fabric)
				v.triangle(prev[j-1],row[j],row[j-1],fabric)
		prev=row
