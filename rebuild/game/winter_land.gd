extends "res://brush.gd"
## Procedural snow, timberline, loose stones, and foraging sites.
var powder:=ShaderMaterial.new()
var crag_mat:=ShaderMaterial.new()
var grains_tex:ImageTexture
var occlusion:PackedFloat32Array
const SIDE:=353
const STEP:=0.68 # Mesh sample spacing, including the valley rim.

func load_glb_mesh(path:String) -> Mesh:
	var scene:PackedScene=load(path)
	var inst:Node=scene.instantiate()
	var found:MeshInstance3D=null
	for child in inst.find_children("*","MeshInstance3D",true,false):
		found=child
		break
	var mesh:Mesh=found.mesh if found else null
	inst.free()
	return mesh

func make_grains():
	var tex:=Image.create(256,256,false,Image.FORMAT_RGB8)
	# Three independent scales in one sampler, no external texture dependencies.
	var noise:=FastNoiseLite.new()
	noise.seed=cfg.map_seed
	noise.frequency=0.088
	var a:=noise.get_seamless_image(256,256)
	noise.frequency=0.22
	var b:=noise.get_seamless_image(256,256)
	for y in 256:
		for x in 256:
			tex.set_pixel(x,y,Color(a.get_pixel(x,y).r,b.get_pixel(x,y).r,rng.randf()))
	tex.generate_mipmaps()
	grains_tex=ImageTexture.create_from_image(tex)

func shade(p:Vector3,rx:float,rz:float,weight:float):
	var u:=p.x/STEP+floori(SIDE/2.0)
	var w:=p.z/STEP+floori(SIDE/2.0)
	for z in range(maxi(0,floori(w-rz/STEP)),mini(SIDE,ceili(w+rz/STEP))):
		for x in range(maxi(0,floori(u-rx/STEP)),mini(SIDE,ceili(u+rx/STEP))):
			var d:=Vector2((x-u)*STEP/rx,(z-w)*STEP/rz).length_squared()
			occlusion[z*SIDE+x]*=1.0-weight*pow(maxf(0,1-d),2)

func snowfield():
	var pts:=PackedVector3Array()
	var colors:=PackedColorArray()
	var idx:=PackedInt32Array()
	var normals:=PackedVector3Array()
	for z in SIDE:
		for x in SIDE:
			var p:=Vector2(x-SIDE/2,z-SIDE/2)*STEP
			# Stretch only the apron outside the largest route to cover low sightlines.
			var skirt:Vector2=(p.abs()-cfg.valley_sizes.back()-Vector2.ONE*2).max(Vector2.ZERO)
			p+=p.sign()*skirt*skirt
			var pos:Vector3=v.world(p)
			var i:=pts.size()
			pts.append(pos)
			colors.append(Color(occlusion[i],1,1))
			if x>0 and z>0:
				idx.append_array(PackedInt32Array([i-SIDE-1,i-SIDE,i-1,i-1,i-SIDE,i]))
	for z in SIDE:
		for x in SIDE:
			var i:=z*SIDE+x
			var dx:=pts[mini(i+1,pts.size()-1)].y-pts[maxi(0,i-1)].y
			var dz:=pts[mini(i+SIDE,pts.size()-1)].y-pts[maxi(0,i-SIDE)].y
			normals.append(Vector3(-dx,STEP*2,-dz).normalized())
	var arrays:=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=pts
	arrays[Mesh.ARRAY_NORMAL]=normals
	arrays[Mesh.ARRAY_COLOR]=colors
	arrays[Mesh.ARRAY_INDEX]=idx
	var ground:=MeshInstance3D.new()
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	ground.mesh=mesh
	ground.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	powder.shader=preload("res://powder.gdshader")
	powder.set_shader_parameter("grains",grains_tex)
	powder.set_shader_parameter("slope",cfg.camps[1])
	ground.material_override=powder
	v.add_child(ground)

func pine(variant:int)->ArrayMesh:
	var lean:=dir(rand(0,TAU))*rand(0.03,0.32)
	var slender:=rand(0.69,1.08)
	var bare:=variant==5
	v.limb(-U*0.33,U*5.68+lean,0.16,0.037,BARK)
	for layer in (9 if bare else 11):
		var t:=layer/11.0
		var y:=1.05+4.75*t
		var base:=U*y+lean*y/5.68
		var rad:float=slender*(1.65-1.42*t)*rand(0.82,1.19)
		var count:=rng.randi_range(5,8)
		for j in count:
			var axis:=dir(TAU*j/count+1.63*layer+rand(-0.24,0.24))
			var reach:=axis*rad*rand(0.67,1.12)
			var tip:=base+reach-U*rand(0.24,0.66)*(1.28-0.55*t)
			if bare or (layer<3 and rng.randf()<0.26):
				var end:=base+axis*rand(0.23,0.78)+U*rand(-0.23,0.38)
				v.limb(base,end,0.043,0.009,BARK,false,4)
				if j%2: v.limb(end.lerp(base,0.3),end+U*0.21,0.021,0.004,BARK,false,4)
				continue
			var width:=rad*rand(0.19,0.33)+0.035
			bough(base,tip-base,width,rng.randf()<0.58+0.25*t,layer<8 and variant<4)
			if layer<8 and j%3==0:
				lump(base.lerp(tip,0.42)+U*width*1.05,Vector3(rad*0.36,width*0.44,width*0.95),WHITE,5,atan2(axis.z,axis.x))
	if not bare:
		for j in 5:
			bough(U*5.2+lean,dir(j*1.26)*0.2+U*0.59,0.105,true,false)
	var mesh:ArrayMesh=v.surface.commit()
	v.surface=SurfaceTool.new()
	v.surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	return mesh

func grove():
	var near_spruces:Array[Mesh]=[
		load_glb_mesh("res://assets/models/spruce_near_A.glb"),
		load_glb_mesh("res://assets/models/spruce_near_B.glb"),
		load_glb_mesh("res://assets/models/spruce_near_C.glb"),
	]
	for i in 6: v.tree_meshes.append(pine(i))
	# Outside the clearing the same silhouette needs fewer small twigs.
	for i in 3:
		v.limb(-U*0.17,U*5.25,0.14,0.027,BARK)
		for j in 10:
			var base:=U*(1.25+j*0.49)
			for k in 6:
				var d:=dir(k*1.047+j*2.37+rand(-0.18,0.18))*(1.66-j*0.159)*rand(0.71,1.2)
				var tip:=base+d-U*rand(0.41,0.94)
				var w:=d.length()*0.32
				spray(base,tip,w,Color("182d32"),w*0.5)
				if rand(0,1)>0.18:
					spray(base+U*0.12,tip.lerp(base,0.16)+U*0.08,w*0.86,WHITE,w*0.56)
				var side:=d.cross(U)*rand(-0.51,0.51)
				var twig:=tip+side-U*0.22
				spray(base.lerp(tip,0.48),twig,w*0.52,Color("1e3235"),0.09)
		v.tree_meshes.append(v.surface.commit())
		v.surface=SurfaceTool.new()
		v.surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var edge:=cfg.forest
	var outer:=Sim.stands()
	for i in 254+outer.size():
		var p:=Vector2(rand(-36,36),rand(-29,29))
		if i>=254: p=outer[i-254]
		elif i<edge.size(): p=edge[i]
		elif absf(p.x)<11.5 and p.y>-8 and p.y<10: continue
		elif i>=edge.size():
			var clear:=false
			for item in cfg.resources:
				if p.distance_to(item[0])<2.25: clear=true
			if clear or (absf(p.x)<2.0 and p.y>0 and p.y<18): continue
		var tree:=MeshInstance3D.new()
		var near_ring:bool=p.length()<13.0 and (i%6)!=5
		if near_ring:
			tree.mesh=near_spruces[i%3]
			tree.material_override=v.glb_mat
			tree.rotation.y=rand(-0.58,0.58)
		else:
			tree.mesh=v.tree_meshes[i%6 if p.length()<13.0 else (6+i%3)]
			tree.material_override=v.vertex_mat
			tree.rotation.y=rand(0,TAU)
		tree.position=v.world(p)
		var size:=rand(0.65,1.37) if i>=edge.size() else rand(0.56,0.96)
		tree.scale=Vector3.ONE*size
		v.add_child(tree)
		v.trees.append(tree)
		if p.length()>cfg.inner_sizes.back().length():
			tree.visibility_range_end=cfg.forest_range
			tree.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			continue
		shade(tree.position,1.9*size,1.54*size,0.82)
		for j in 3:
			var root:=tree.position+dir(j*2.1)*0.38*size
			lump(root-U*0.05,Vector3(rand(0.49,1.1),rand(0.13,0.34),rand(0.4,0.7))*size,WHITE,8)
		if i<edge.size() and i%2:
			var base:=tree.position
			var end:=point(base+dir(rand(0,TAU))*rand(1.2,2.1))
			v.limb(base+U*0.13,end+U*0.1,0.11,0.035,BARK)
			for k in 5:
				var start:=base.lerp(end,rand(0.12,0.9))
				v.limb(start,start+dir(k*2.4)*0.36+U*rand(0.2,0.56),0.035,0.009,BARK)

func crags():
	var rock_meshes:Array[Mesh]=[
		load_glb_mesh("res://assets/models/rock_outcrop_A.glb"),
		load_glb_mesh("res://assets/models/rock_outcrop_B.glb"),
		load_glb_mesh("res://assets/models/rock_outcrop_C.glb"),
	]
	crag_mat.shader=preload("res://crag.gdshader")
	crag_mat.set_shader_parameter("grains",grains_tex)
	crag_mat.set_shader_parameter("wind_dir",-cfg.wind_from.normalized())
	var buckets:Array=[[],[],[]]
	for idx in cfg.rocks.size():
		var ridge:Vector2=cfg.rocks[idx]
		var center:Vector3=v.world(ridge)
		shade(center,3.65,2.39,0.78)
		# Compose each outcrop cluster from 1 hero crag + 3 grounded shoulder slabs (3 draw calls total via MultiMesh).
		for j in 4:
			var ang:=rand(0,TAU)
			var dist:=0.0 if j==0 else rand(0.85,1.85)
			var p:=point(center+dir(ang)*Vector3(dist*1.15,1.0,dist*0.82))
			var sx:=rand(1.38,1.76) if j==0 else rand(0.68,1.16)
			var sy:=sx*rand(0.92,1.28) if j==0 else sx*rand(0.62,1.05)
			var sz:=sx*rand(0.82,1.14)
			var rot:=Basis(Vector3.UP,rand(0,TAU))*Basis.from_scale(Vector3(sx,sy,sz))
			var xf:=Transform3D(rot,p-U*0.08)
			buckets[(idx+j)%3].append(xf)
			shade(p,sx*1.55,sz*1.45,0.62)
	for b in 3:
		var mm:=MultiMesh.new()
		mm.transform_format=MultiMesh.TRANSFORM_3D
		mm.mesh=rock_meshes[b]
		mm.instance_count=buckets[b].size()
		for k in buckets[b].size():
			mm.set_instance_transform(k,buckets[b][k])
		var inst:=MultiMeshInstance3D.new()
		inst.multimesh=mm
		inst.material_override=crag_mat
		v.add_child(inst)
	for i in 93:
		var p:Vector3=v.world(Vector2(rand(-15,15),rand(-11,9)))
		if absf(p.x)<7.5 and p.z>-2.4: continue
		var scale:=rand(0.12,0.6)
		for j in 6:
			var axis:=dir(j*2.4)
			var a:=p+axis*0.12
			var end:=a+(axis*rand(0.39,0.94)+U*rand(0.45,1.45))*scale
			v.limb(a,end,0.014,0.005,Color("694a3e"),false,3)
			v.limb(end.lerp(a,0.49),end+axis.cross(U)*0.24*scale,0.009,0.003,BARK,false,3)
		shade(p,0.6,0.45,0.42)
	v.finish(v)

func gatherables():
	var log_meshes:Array[Mesh]=[
		load_glb_mesh("res://assets/models/fallen_log_A.glb"),
		load_glb_mesh("res://assets/models/fallen_log_B.glb"),
	]
	for index in cfg.resources.size():
		var item:Array=cfg.resources[index]
		var p:Vector3=v.world(item[0])
		shade(p,1.25,0.99,0.75)
		match item[1]:
			0:
				if index in cfg.snags:
					log_piece(p-U*0.14,p+U*0.24,0.19)
					for j in 5:
						v.limb(p+U*0.12,p+dir(j*1.28)*0.55-U*0.07,0.1,0.035,BARK)
					v.finish(v)
					# Separate crown pivot at the break above the permanent stump.
					v.limb(Vector3.ZERO,U*3.43+X*0.09,0.17,0.046,BARK,true,9)
					for j in 14:
						var a:=U*rand(0.44,3.35)+X*0.055
						var end:=a+dir(j*2.4)*rand(0.28,0.76)+U*rand(-0.12,0.38)
						v.limb(a,end,0.05,0.013,BARK,true)
						v.limb(a.lerp(end,0.58),end+X*0.19+U*0.21,0.024,0.005,BARK)
						if j%3==0: lump(a.lerp(end,0.47)+U*0.05,Vector3(0.14,0.065,0.12),WHITE)
					var crown:MeshInstance3D=v.finish(v)
					crown.position=p+U*0.235
					v.supplies.append(crown)
					continue
				if index in cfg.twigs:
					for j in 5:
						var a:=point(p+dir(j*2.4)*rand(0.26,1.15))+U*0.04
						var b:=point(a+dir(j*2.4+rand(0.9,3.4))*rand(0.54,1.08))+U*rand(0.09,0.28)
						v.limb(a,b,0.052,0.022,BARK)
						v.limb(a.lerp(b,0.42),b+dir(j)*0.37+U*0.08,0.028,0.007,BARK)
				else:
					var log_node:=MeshInstance3D.new()
					log_node.mesh=log_meshes[index%2]
					log_node.material_override=v.glb_mat
					var yaw_ang:=rand(0,TAU)
					var axis_v:=dir(yaw_ang)
					var slope_y:=point(p+axis_v*1.1).y-point(p-axis_v*1.1).y
					var pitch_ang:=clampf(atan2(slope_y,2.2),-0.26,0.26)
					log_node.position=p-U*0.04
					log_node.rotation=Vector3(0,yaw_ang,pitch_ang)
					var sc:=1.12 if index in cfg.rich_yields else 0.96
					log_node.scale=Vector3.ONE*sc
					v.add_child(log_node)
					v.supplies.append(log_node)
					continue
			1:
				for j in (78 if index in cfg.rich_yields else 44):
					var d:=dir(j*2.4)
					var height:=rand(0.36,1.04)
					var tip:=p+d*rand(0.15,1.24 if index in cfg.rich_yields else 0.63)+U*height
					var mid:=p.lerp(tip,0.51)+U*0.12
					var hue:=Color("ae6228").lerp(Color("f7ca65"),rand(0.0,0.96))
					v.limb(p+d*0.18-U*0.09,mid,0.019,0.013,hue,false,3)
					v.limb(mid,tip,0.013,0.009,hue,false,3)
					v.limb(tip,tip+d*0.074+U*0.155,0.046,0.008,hue.lightened(0.13),false,4)
			2:
				var top:=p+U*3.36+X*0.27
				v.limb(p-U*0.13,top,0.17,0.085,Color("fff1d6"))
				for j in 11:
					var a:=p.lerp(top,(j+0.4)/12.0)
					var r:=0.174-j*0.007
					v.limb(a,a+U*rand(0.022,0.07)+X*0.024,r,r,Color("493635"))
					if j>4:
						var d:=dir(j*2.39)
						var end:=a+U*rand(0.42,1.13)+d*rand(0.46,0.8)
						v.limb(a,end,0.064,0.017,Color("e6d9c5"))
						for k in 3:
							var b:=a.lerp(end,rand(0.24,0.89))
							v.limb(b,b+U*rand(0.12,0.54)+dir(k+j)*0.36,0.017,0.004,BARK,false,4)
				lump(p,Vector3(0.54,0.15,0.47),WHITE)
		v.supplies.append(v.finish(v))

func build():
	occlusion.resize(SIDE*SIDE)
	occlusion.fill(1.0)
	make_grains()
	grove()
	crags()
	gatherables()
	snowfield()
