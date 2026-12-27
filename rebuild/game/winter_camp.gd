extends "res://brush.gd"
## Geometry is local to the entrance frame (+Z out) or the detached side cut (+X).
var skyline:ImageTexture
var sparks:=CPUParticles3D.new()
var smoke:=CPUParticles3D.new()
var lamp:OmniLight3D
var bounce:OmniLight3D
var door_flame:Node3D
var embers:OmniLight3D
var inner_snow:CPUParticles3D
var backdrop:MeshInstance3D
var lamp_glass:MeshInstance3D

var flame_mat:ShaderMaterial

func hearth():
	# The firelight lives outside the door. Ash, charcoal and glowing coals stay below the flame.
	for i in 13:
		var a:=dir(TAU*i/13)*rand(0.38,0.46)
		lump(a,Vector3(0.12,rand(0.08,0.16),0.12),Color("463c3c"),5)
	for i in 7:
		var axis:=dir(i*2.39)
		log_piece(axis*0.34,axis*(-0.11)+U*rand(0.14,0.34),0.064)
	v.finish(v.flame)
	# Glowing ember bed at the core of the firepit
	var coal_mat:=v.vertex_mat.duplicate() as StandardMaterial3D
	coal_mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	for i in 9:
		var cpos:=dir(i*2.4)*rand(0.04,0.22)+U*0.07
		lump(cpos,Vector3(0.09,0.048,0.09),Color("d64514").lerp(Color("ff922e"),rand(0,1)),5)
	v.finish(v.flame).material_override=coal_mat
	# Sculpted multi-height organic flame tongues (tall central flame + dancing side tongues + bright inner heart).
	flame_mat=ShaderMaterial.new()
	flame_mat.shader=preload("res://flame.gdshader")
	flame_mat.set_shader_parameter("wind_dir",-cfg.wind_from.normalized())
	for i in 9:
		var ang:=TAU*i/9.0+rand(-0.22,0.22)
		var ring_r:=0.05 if i==0 else rand(0.11,0.25)
		var root:=dir(ang)*ring_r+U*0.11
		var h:=0.72 if i==0 else (rand(0.46,0.62) if i%2==0 else rand(0.28,0.42))
		var bulge:=dir(ang)*(ring_r*1.18)+U*(0.11+h*0.44)
		var tip:=dir(ang)*(ring_r*0.52)+U*(0.11+h)+X*rand(0.03,0.12)
		v.limb(root,bulge,0.088,0.072,Color("ff6e1a"),false,5)
		v.limb(bulge,tip,0.072,0.008,Color("ffbc36"),false,5)
	for i in 6:
		var ang:=TAU*i/6.0+0.3
		var p:=dir(ang)*rand(0.03,0.14)+U*0.13
		var h:=rand(0.24,0.44)
		v.limb(p,p*0.75+U*(0.13+h*0.52),0.064,0.048,Color("ffe36e"),false,5)
		v.limb(p*0.75+U*(0.13+h*0.52),p*0.3+U*(0.13+h)+X*0.04,0.048,0.006,Color("fff7be"),false,5)
	v.finish(v.flame).material_override=flame_mat
	for cloud in [smoke,sparks]:
		var mist:bool=cloud==smoke
		v.flame.add_child(cloud)
		cloud.position.y=0.66 if mist else 0.28
		# Strictly bounded mobile particle budget: <= 14 smoke, <= 24 sparks.
		cloud.amount=14 if mist else 24
		cloud.direction=Vector3(0.35,1,0)
		cloud.spread=16
		cloud.lifetime=2.45 if mist else 1.25
		cloud.preprocess=2.5
		cloud.initial_velocity_min=0.47
		cloud.initial_velocity_max=1.22
		cloud.gravity=Vector3(0.79,0,0)
		var dots:=SphereMesh.new()
		dots.radial_segments=6
		dots.rings=3
		dots.radius=0.14 if mist else 0.015
		dots.height=0.28 if mist else 0.038
		var mat:=coal_mat.duplicate() as StandardMaterial3D
		mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
		dots.material=mat
		cloud.mesh=dots
		var gradient:=Gradient.new()
		gradient.colors=PackedColorArray([Color("a1abb514"),Color("d3e2e900")] if mist else [Color("fff698"),Color("ff4c1800")])
		cloud.color_ramp=gradient
		var scale_curve:=Curve.new()
		scale_curve.max_value=3
		scale_curve.add_point(Vector2(0,0.6 if mist else 1))
		scale_curve.add_point(Vector2(1,2.3 if mist else 0.06))
		cloud.scale_amount_curve=scale_curve

# Cross sections through the piled snow. The outside edge follows this hillside
# in world space. +Z is the walking line and must remain open in every orientation.
func earthworks(root:Node3D,cave:bool,stage:int):
	var rise:float=[0.0,0.36,0.78,1.0,1.34,0.87][stage] if cave else (0.33 if stage==1 else 0.85)
	var rows:Array[PackedVector3Array]=[]
	for i in 65:
		var a:=lerpf(0.36,TAU-0.36,i/64.0)
		var axis:=Vector3(sin(a),0,cos(a))
		var lip:=smoothstep(0,9,mini(i,64-i))
		var radius:=1.0/maxf(absf(axis.x),absf(axis.z)/1.52)
		if cave:
			var reach:=1.62 if stage!=1 else 1.08
			if stage==4: reach-=0.33*smoothstep(-0.4,0.92,-axis.z)
			radius=reach+0.10*sin(3*a)+0.05*cos(7*a)
		var offset:=Vector3.ZERO if cave else -Z*0.49
		var crest:=offset+axis*radius
		var h:=rise*(0.94+0.045*sin(a*5)+0.025*sin(13*a))*(0.22+0.78*lip)
		var width:=(2.46 if cave else 1.61)*(0.88+0.13*cos(3*a)+0.07*sin(a*7)-0.19*axis.z)
		# Longer drift toward the uphill shoulder, independent of the door yaw.
		var uphill:=maxf(0,-(root.basis*axis).z)
		if cave: width+=uphill*0.82
		var row:=PackedVector3Array()
		for j in 13:
			var t:=maxf(0,(j-2)/10.0)
			var p:=crest+axis*(t*width)
			var y:float=point(root.to_global(p)).y-root.position.y
			var edge:=lerpf(y-0.12,maxf(h,y+0.06),smoothstep(0,4,mini(i,64-i)))
			p.y=lerpf(edge,y-0.07,smoothstep(-0.12,0.96,t))
			p.y+=sin(t*PI)*lip*(0.09*sin(a*6+t*4)+0.07*sin(a*11-t*5))
			if j==0: p=crest-axis*0.09-U*0.19
			if j==1: p=crest-axis*0.08+U*(h*0.88)
			if i==0 or i==64: p.y=minf(p.y,y-0.12)
			row.append(p)
		rows.append(row)
	# Shared normals on the drift, hard edge at the cut face.
	for i in 64:
		for j in 12:
			for corner in [Vector2i(0,0),Vector2i(1,0),Vector2i(0,1),Vector2i(1,0),Vector2i(1,1),Vector2i(0,1)]:
				var u:int=i+corner.x
				var w:int=j+corner.y
				var around:Vector3=rows[mini(64,u+1)][w]-rows[maxi(0,u-1)][w]
				var radial:Vector3=rows[u][mini(12,w+1)]-rows[u][maxi(0,w-1)]
				var tint:=Color("aec7dd") if w==0 else WHITE
				v.surface.set_color(tint)
				v.surface.set_normal(radial.cross(around).normalized())
				v.surface.add_vertex(rows[u][w])
	# Packed floor and worn approach, lower and bluer in the cold well.
	var start:float=(-0.88 if stage==1 else -1.6) if cave else -2.0
	var end:=3.16 if cave else 1.98
	for j in 30:
		var line:=PackedVector3Array()
		for k in 2:
			var z:=lerpf(start,end,(j+k)/30.0)
			var half:=0.67 if not cave else lerpf(0.84 if stage==1 else 1.45,0.56,smoothstep(0.12,1.5,z))
			for side in [-1,1]:
				var q:=Vector3(side*half,0,z)
				var ground:float=point(root.to_global(q)).y-root.position.y
				q.y=lerpf(-0.045 if stage>=2 and cave else 0.015,ground-0.04,smoothstep(end-1.1,end,z))
				line.append(q)
		var shade:=Color("849fba") if cave and stage>=2 and j<21 else Color("bdd2e5")
		v.triangle(line[0],line[2],line[1],shade)
		v.triangle(line[1],line[2],line[3],shade)
	# Each cut deposits more broken snow to the sides, in the same local frame as the opening.
	var depth:float=maxf(0.0,point(root.global_position).y-root.global_position.y)
	for side in [-1,1]:
		for k in 10:
			var a:=float(k)/9.0
			var bank:=Vector3(side*((1.83 if cave else 1.47)+rand(-0.11,0.14)),0.0,(2.36 if cave else 1.66)-a*2.52)
			bank.y=point(root.to_global(bank)).y-root.position.y-0.025
			var r:=rand(0.26,0.48)
			lump(bank,Vector3(r,(0.6+0.4*sin(PI*a))*cfg.spoil_rise*minf(depth,1.5),r*1.41),Color("e0ecfa"),7)
	# Fresh spoil thins out on the ground beside the path.
	for i in 23:
		var p:=Vector3(rand(0.68,1.27)*(1 if i%2 else -1),0,end+rand(-0.72,0.42))
		p.y=point(root.to_global(p)).y-root.position.y
		lump(p,Vector3(0.14,rand(0.04,0.13),0.18),WHITE,5)
		if stage>=3 and i%5==0: bough(p+U*0.07,Z*0.41,0.12,false)

func exterior(s,stage:int):
	rng.seed=cfg.map_seed+s.site
	var cave:bool=s.site==1
	var root:Node3D=v.shelter
	earthworks(root,cave,stage)
	if cave and stage==5:
		# Deepened dark tunnel portal right inside the arch brow + recessed blue-ice inner ring + flanking spoil berms.
		lump(Vector3(0,0.48,1.76),Vector3(0.64,0.70,0.14),Color("0d1829"),12)
		lump(Vector3(0,0.44,1.90),Vector3(0.54,0.58,0.10),Color("15263d"),10)
		for j in 16:
			var a:=PI*j/16.0
			var b:=PI*(j+1)/16.0
			var start:=Vector3(cos(a)*0.76,0.34+sin(a)*0.82,2.08-sin(a)*0.12)
			var end:=Vector3(cos(b)*0.76,0.34+sin(b)*0.82,2.08-sin(b)*0.12)
			v.limb(start,end,0.16,0.16,WHITE)
			var inner_a:=Vector3(cos(a)*0.62,0.32+sin(a)*0.68,1.98-sin(a)*0.10)
			var inner_b:=Vector3(cos(b)*0.62,0.32+sin(b)*0.68,1.98-sin(b)*0.10)
			v.limb(inner_a,inner_b,0.08,0.08,Color("5e7d9b"))
		# Asymmetric packed spoil berms & threshold pine twigs so doorway is readable at wide distance.
		for side:float in [-1.0, 1.0]:
			var bx:float=side*1.08
			var bp:=Vector3(bx,0.0,2.50+side*0.18)
			bp.y=point(root.to_global(bp)).y-root.position.y
			lump(bp+U*0.16,Vector3(0.46,0.30,0.76),WHITE,7,side*0.18)
			lump(bp+Vector3(side*0.28,0.08,0.48),Vector3(0.34,0.20,0.40),Color("d5e4f2"),6)
		bough(Vector3(0.46,0.05,2.24),Vector3(-0.34,0.04,0.46),0.14,false)
		bough(Vector3(-0.42,0.05,2.36),Vector3(0.28,0.03,0.38),0.13,false)
	# The bedding stays visible in the working cut until the final roof is packed.
	if 3<=stage and stage<5:
		var bed:=Vector3(-0.38,0.50 if cave else 0.19,-1.53)
		for i in 20:
			var a:=bed+Z*(i*0.093)+U*rand(0,0.055)
			bough(a-X*0.24,Vector3(rand(0.88,1.15),0.07,rand(-0.18,0.22)),0.18,false)
			for k in 7:
				var stem:=a+X*rand(-0.22,0.69)+U*0.08
				v.limb(stem,stem+Z*rand(0.2,0.48)+X*rand(-0.12,0.1),0.016,0.009,Color("e0aa58"),false,4)
	if cave and stage>=4:
		if stage==5:
			for i in 5: lump(Vector3(0.06*i-0.17,2.39,0.06),Vector3(0.19,0.092,0.17),WHITE)
		else:
			# Keep the vent in the roof, clear of the bed. The exposed edge shows
			# the thickness of the unfinished rear arch.
			var prev:=PackedVector3Array()
			for j in 13:
				var z:float=-1.44+0.14*j
				var span:=sqrt(2.86-z*z)
				var crest:=2.39-0.26*z*z
				var row:=PackedVector3Array()
				for k in 25:
					var angle:=PI*k/24.0
					var curve:=Vector3(cos(angle)*span,0.86+sin(angle)*(crest-0.86),z)
					var drift:=0.052*sin(5.0*angle+z*2.0)+0.038*cos(9*angle-z)
					var shell:=Vector3(cos(angle),sin(angle),0)
					row.append(curve+shell*drift)
					row.append(curve-shell*0.33)
					if not k: continue
					var idx:=2*k
					if j:
						v.triangle(prev[idx-2],prev[idx],row[idx-2],WHITE)
						v.triangle(prev[idx],row[idx],row[idx-2],WHITE)
						v.triangle(prev[idx-1],row[idx-1],prev[idx+1],Color("a4bcd2"))
						v.triangle(prev[idx+1],row[idx-1],row[idx+1],Color("a4bcd2"))
					if j==12 or j==0:
						v.triangle(row[idx-2],row[idx],row[idx-1],WHITE)
						v.triangle(row[idx],row[idx+1],row[idx-1],WHITE)
				prev=row
		v.limb(Vector3(0,2.62,0.1),Vector3(0,2.96,0.1),0.04,0.036,BARK)
		v.triangle(Vector3(0,2.96,0.1),Vector3(0.54,2.82,-0.20),Vector3(0,2.68,0.1),Color("d75221"))
	if not cave and stage>=4:
		for i in 8:
			var z:=0.99-i*0.42
			log_piece(Vector3(-1.14,0.99,z),Vector3(1.14,0.99,z+0.04),0.081)
		for i in (62 if stage==5 else 0):
			var side:=1 if i%2 else -1
			var p:=Vector3(0.61*side,1.13,rand(-2.03,0.86))
			bough(p,Vector3(side*rand(0.56,0.86),rand(-0.5,-0.19),rand(-0.3,0.36)),rand(0.11,0.22),i%4==0)
		for i in (20 if stage==5 else 0):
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
	v.finish(root)

func reflector_logs(base:Vector3):
	for side in [-1,1]:
		var foot:Vector3=base+X*(side*0.77)
		log_piece(foot-U*0.16,foot+U*1.0,0.068)
	for j in 5:
		var center:=base+U*(j*0.159+0.08)-Z*0.11
		log_piece(center-X*0.92,center+X*0.92,0.091,j==4)

func timber(s,stage:int):
	var root:Node3D=v.shelter
	rng.seed=cfg.map_seed+s.site
	# Stretch the ridge to the actual trunk and bed the uprights in the slope.
	if s.support.is_finite():
		var p:=root.to_local(v.world(s.support))
		var end:=Vector3(p.x,1.82,p.z)
		log_piece(Vector3(signf(p.x)*1.52,1.82,1.0),end,0.082,true)
		for j in 4: v.limb(end-X*0.21+U*j*0.034,end+X*0.21+U*j*0.034,0.028,0.028,Color("bd955e"))
	for i in 16:
		var x:=rand(-1.28,1.28)
		var p:=Vector3(x,0,rand(-1.03,0.45))
		p.y=point(root.to_global(p)).y-root.position.y
		lump(p,Vector3(0.4,0.12,0.32),WHITE,6)
	if stage>=3:
		for i in 42:
			var p:=Vector3(rand(-0.46,0.46),0.11,rand(-1.18,0.29))
			bough(p,Vector3(rand(-0.41,0.41),0.01,0.54),0.16,false)
	if s.shielded:
		for j in 6: lump(Vector3(-1.13,0.16,j*0.22),Vector3(0.34,0.63,0.4),WHITE)
	if s.reflector: reflector_logs(root.to_local(v.world(s.wall_position())))
	v.finish(root)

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
		tree.material_override=v.land.foliage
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
	# The hillside continues beyond the cut. Ramp from the roof shoulder into the
	# uphill snowfield, leaving the door, the occupied bed and the outside fire clear.
	for i in 24:
		var line:=PackedVector3Array()
		for j in 2:
			var t:float=(i+j)/24.0
			var z:=lerpf(-2.06 if cave else -2.16,-5.8,t)
			var h:=lerpf(1.34 if cave else 1.04,0.04,smoothstep(-0.09,0.86,t))
			h+=0.046*sin(18*t)+0.085*sin(8*t)
			line.append(Vector3(0.01,h,z))
			line.append(Vector3(-2.6,h+0.18*sin(t*7.0),z))
		v.triangle(line[0],line[2],line[1],WHITE)
		v.triangle(line[1],line[2],line[3],WHITE)
		v.triangle(line[0],line[0]-U*2.2,line[2],Color("b0c7df"))
		v.triangle(line[2],line[0]-U*2.2,line[2]-U*2.2,Color("b0c7df"))
	# Crisp architectural snow-strata cross-section below the sleeping platform (smooth compacted layers + fine bedding seams).
	var strata_colors:Array[Color]=[Color("dce9f5"),Color("bfd5ea"),Color("92b2d1"),Color("6284a8"),Color("3b5878")]
	var strata_heights:Array[float]=[0.02,-0.16,-0.38,-0.64,-0.98,-1.45]
	for band in strata_colors.size():
		var top_y:float=strata_heights[band]
		var bot_y:float=strata_heights[band+1]
		var col:Color=strata_colors[band]
		var seam_col:Color=col.darkened(0.14)
		for j in 36:
			var z0:float=-7.2+j*0.4
			var z1:float=z0+0.4
			var w0:float=0.014*sin(z0*0.95+band*1.3)
			var w1:float=0.014*sin(z1*0.95+band*1.3)
			var t0:=Vector3(0.14,top_y+w0,z0)
			var t1:=Vector3(0.14,top_y+w1,z1)
			var b0:=Vector3(0.14,bot_y+w0,z0)
			var b1:=Vector3(0.14,bot_y+w1,z1)
			if band>0:
				var s0:=Vector3(0.145,top_y+w0-0.016,z0)
				var s1:=Vector3(0.145,top_y+w1-0.016,z1)
				v.triangle(t1,t0,s1,seam_col)
				v.triangle(t0,s0,s1,seam_col)
			v.triangle(t1,t0,b1,col)
			v.triangle(t0,b0,b1,col)
			if band==0:
				v.triangle(t0,t1,Vector3(-1.35,top_y+w0,z0),WHITE)
				v.triangle(t1,Vector3(-1.35,top_y+w1,z1),Vector3(-1.35,top_y+w0,z0),WHITE)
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
	lump(origin+axis*1.59-U*0.15,Vector3(0.26,0.086,0.223),Color("be8647"),10,0,0.02)
	if s.site==0:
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
	elif cave:
		for j in 16:
			var a:=PI*j/15.0
			var p:=Vector3(-0.35,2.18*sin(a),2.33*cos(a)-0.24)
			if p.z>1.3 and p.y<0.93: continue
			lump(p,Vector3(0.32,0.19,0.28),Color("e3eff8"),8)
	# At night the only light inside is the inspection candle, extinguished during sleep.
	if s.reflector: reflector_logs(Vector3(-0.34,0,1.99+cfg.wall_gap))
	if s.site>=2:
		for i in 18:
			var p:=Vector3(rand(-1.45,-0.54),rand(0.04,0.23),rand(-1.73,1.3))
			bough(p,Z*0.48,0.19,false)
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
	door_flame.scale.y=maxf(0.14,strength)*(0.64+sin(v.time*14)*0.055)
	if flame_mat: flame_mat.set_shader_parameter("intensity",strength)
	embers.light_color=Color("d9481a").lerp(Color("ff882e"),clampf(strength,0.0,1.0))
	embers.light_energy=strength*(2.67+sin(v.time*11)*0.18)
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
