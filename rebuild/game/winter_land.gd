extends "res://brush.gd"
## Procedural snow, timberline, loose stones, and foraging sites.
var powder:=ShaderMaterial.new()
var crag_mat:=ShaderMaterial.new()
var understory:MeshInstance3D
var clipped:=ShaderMaterial.new()

func sightline(center:Vector3,eye:Vector3,width:float):
	var a:=Vector2(center.x,center.z)
	var ray:=Vector2(eye.x,eye.z)-a
	var axis:=ray.normalized()
	var line:=Vector4(a.x,a.y,axis.x,axis.y)
	var extent:=Vector2(ray.length()+cfg.crag_clearance,width)
	understory.material_override=clipped
	for mat in [clipped,crag_mat]:
		mat.set_shader_parameter("sight",line)
		mat.set_shader_parameter("corridor",extent)

func restore_sightline():
	understory.material_override=v.vertex_mat
	crag_mat.set_shader_parameter("corridor",Vector2.ZERO)

# Exposure bands share materials. Terrain is sampled only at setup and on a
# wind shift, never in the per-vertex or per-frame loop.
const BANDS:=8
var foliage:=ShaderMaterial.new()
var wind_bands:Array[ShaderMaterial]=[]
var live_trees:Array[MeshInstance3D]=[]
var sampled_from:=Vector2.ZERO
var tree_push:=Vector2.ZERO
var wave:=0.0
var gusts:=FastNoiseLite.new()
var bend:=Vector2.ZERO
var recoil:=Vector2.ZERO

func wind_materials():
	gusts.seed=cfg.map_seed
	gusts.noise_type=FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	gusts.fractal_type=FastNoiseLite.FRACTAL_NONE
	gusts.frequency=cfg.tree_frequency
	for i in BANDS:
		var mat:=ShaderMaterial.new()
		mat.shader=preload("res://boughs.gdshader")
		var shelter:=float(i)/(BANDS-1)
		mat.set_shader_parameter("reach",cfg.tree_flex*(1.0-shelter*cfg.tree_lee))
		wind_bands.append(mat)
	foliage=wind_bands[0]

func exposure_band(s,p:Vector2,wf:Vector2)->int:
	var cover:Vector2=s.terrain_cover(p,wf)
	var combined:=1.0-(1.0-cover.x)*(1.0-cover.y)
	return clampi(roundi(combined*(BANDS-1)),0,BANDS-1)

func stir(s,dt:float,wind:Vector2):
	var wf:Vector2=s.active_wind()
	if sampled_from!=wf:
		sampled_from=wf
		for tree in live_trees:
			var band:=exposure_band(s,Vector2(tree.position.x,tree.position.z),wf)
			tree.material_override=wind_bands[band]
	# Two slightly delayed samples of the same gust. Each tree mixes the
	# responses at its root, so nothing travels up and down its branches.
	var elapsed:=minf(dt,0.2)
	wave+=elapsed
	tree_push=tree_push.lerp(wind,1.0-exp(-cfg.tree_response*elapsed))
	var samples:=Vector2(gusts.get_noise_1d(wave),gusts.get_noise_1d(wave-cfg.tree_lag))
	var load_factor:=Vector2(smoothstep(-0.4,0.5,samples.x),smoothstep(-0.4,0.5,samples.y))
	var target:=Vector2.ONE.lerp(load_factor,cfg.tree_gust_weight)
	# Integrate the damped return in bounded substeps, including on slow devices.
	var count:=maxi(1,ceili(elapsed*60))
	var step:=elapsed/count
	for i in count:
		recoil+=((target-bend)*cfg.tree_spring-2.0*cfg.tree_damping*recoil)*(cfg.tree_spring*step)
		bend+=recoil*step
	for mat in wind_bands:
		mat.set_shader_parameter("push",tree_push)
		mat.set_shader_parameter("bend",bend)

var grains_tex:ImageTexture
var detailed:={}
var simplified:={}
var occlusion:PackedFloat32Array
# Rectangular grid keeps the wider valley near the former 353² sample budget.
const SIDE:=417
const ROWS:=297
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
	var w:=p.z/STEP+floori(ROWS/2.0)
	for z in range(maxi(0,floori(w-rz/STEP)),mini(ROWS,ceili(w+rz/STEP))):
		for x in range(maxi(0,floori(u-rx/STEP)),mini(SIDE,ceili(u+rx/STEP))):
			var d:=Vector2((x-u)*STEP/rx,(z-w)*STEP/rz).length_squared()
			occlusion[z*SIDE+x]*=1.0-weight*pow(maxf(0,1-d),2)

func snowfield():
	var pts:=PackedVector3Array()
	var colors:=PackedColorArray()
	var idx:=PackedInt32Array()
	var normals:=PackedVector3Array()
	for z in ROWS:
		for x in SIDE:
			var p:=Vector2(x-SIDE/2,z-ROWS/2)*STEP
			# Stretch only the apron outside the largest route to cover low sightlines.
			var skirt:Vector2=(p.abs()-cfg.valley_sizes.back()-Vector2.ONE*2).max(Vector2.ZERO)
			p+=p.sign()*skirt*skirt*5.0
			var pos:Vector3=v.world(p)
			var i:=pts.size()
			pts.append(pos)
			colors.append(Color(occlusion[i],1,1))
			if x>0 and z>0:
				idx.append_array(PackedInt32Array([i-SIDE-1,i-SIDE,i-1,i-1,i-SIDE,i]))
	for z in ROWS:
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
	powder.set_shader_parameter("slope",v.region.region_data.camps[1])
	ground.material_override=powder
	v.add_child(ground)

# Geometry only. Fold the needles below each bowed branch. The snow has its
# own soft normals, so the lip catches light without a second material pass.
func snow_fan(start:Vector3,span:Vector3,side:Vector3,h:float,close:bool):
	var left:=start+span*0.48-side
	var right:=start+span*0.57+side*0.88
	var crest:=start+span*0.51+U*h
	var lip:=start+span
	var out:=Vector3(span.x,0,span.z).normalized()
	var across:=side.normalized()
	var verts:=[start,left,crest,right,lip]
	var normals:=[U,(U-across*1.46).normalized(),(U+out*0.3).normalized(),(U+across*1.46).normalized(),(U+out).normalized()]
	var order:=[0,1,2,0,2,3,1,4,2,2,4,3]
	if close:
		verts.append_array([start+span*0.84-side*0.62-U*h*0.38,start+span*0.88+side*0.44-U*h*0.2])
		normals.append_array([(U-across+out).normalized(),(U+across+out).normalized()])
		order=[0,1,2,0,2,3,1,5,2,2,5,4,2,4,6,2,6,3]
	for k in order:
		v.surface.set_color(Color("b3c9de") if k==0 else Color("e4edf7"))
		v.surface.set_normal(normals[k])
		v.surface.add_vertex(verts[k])

func fir_branch(p:Vector3,axis:Vector3,w:float,snowy:bool,details:bool):
	var col:=Color("132a2d").lerp(Color("405449"),rng.randf())
	var side:=axis.cross(U).normalized()*w
	spray(p,p+axis,w*0.81,col,w*0.52)
	if snowy:
		snow_fan(p+U*w*0.34,axis*0.91,side*0.86,w*0.62,true)
	for i in (6 if details else 2):
		var sign_side:=1 if i%2 else -1
		var a:=p+axis*(0.18+0.099*i)
		var tip:=a+axis*rand(0.23,0.43)+side*sign_side*rand(0.82,1.32)-U*w*rand(0.23,0.92)
		var hue:=col.lightened(rand(0,0.065))
		var shoulder:=a.lerp(tip,0.52)+U*w*0.27
		v.triangle(a,shoulder,tip,hue)
		v.triangle(shoulder,a+axis*0.24,tip,hue.darkened(0.14))
		if snowy and rng.randf()<0.76:
			var brim:=a+U*w*0.45
			var end:=tip.lerp(a,0.16)+U*w*0.13
			v.triangle(brim,brim.lerp(end,0.54)+U*w*0.19,end,Color("cbdaea"))
			v.triangle(brim+axis*0.21,brim.lerp(end,0.54)+U*w*0.19,end,Color("e4ecf6"))

func distant_branch(p:Vector3,axis:Vector3,w:float,snowy:bool,fork:float,nearby:bool):
	var side:=axis.cross(U).normalized()*w
	var tip:=p+axis
	var left:=p+axis*0.61-side
	var right:=p+axis*0.53+side
	var tint:=Color("213839")
	v.triangle(p,left,tip,tint)
	v.triangle(p,tip,right,Color("2e4341"))
	v.triangle(left,p+axis*0.42,tip-side*0.82-U*w*0.58,tint)
	v.triangle(right,p+axis*0.52,tip+side*0.93+U*w*fork,tint)
	if snowy:
		snow_fan(p+U*w*0.23,axis*0.89,side*0.78,w*0.48,nearby)
	if not nearby: return
	# Small descending sprays fill the coarse silhouette at walking distance.
	for i in 4:
		var across:=side*(1.0 if i%2 else -1.0)
		var a:=p+axis*(0.16+0.12*i)
		var b:=a+axis*(0.27+fork*0.08)+across*(1.24+fork*0.38)-U*w*(0.39+0.13*i)
		var elbow:=a.lerp(b,0.56)+U*w*0.22
		v.triangle(a,elbow,b,tint)
		v.triangle(elbow,a+axis*0.24,b,Color("324744"))
		if snowy and i<3:
			snow_fan(a+U*w*0.26,(b-a)*0.84,(b-a).cross(U).normalized()*w*0.34,w*0.29,false)

func pine(variant:int)->ArrayMesh:
	var lean:=dir(rand(0,TAU))*rand(0.03,0.32)
	var slender:=rand(0.88,1.18)
	var bare:=variant==5
	v.limb(-U*0.33,U*5.68+lean,0.16,0.037,BARK)
	for layer in (9 if bare else 11):
		var t:=layer/11.0
		var y:=1.27+4.52*t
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
			var width:=rad*rand(0.23,0.35)+0.035
			fir_branch(base,tip-base,width,rng.randf()<0.58+0.25*t,layer<8 and variant<4)
			if layer<8 and j%3==0:
				lump(base.lerp(tip,0.46)+U*width*0.73,Vector3(rad*0.37,width*0.32,width*0.74),WHITE,5,atan2(axis.z,axis.x))
	if not bare:
		for j in 5:
			fir_branch(U*5.2+lean,dir(j*1.26)*0.2+U*0.59,0.105,true,false)
	var mesh:ArrayMesh=v.surface.commit()
	v.surface=SurfaceTool.new()
	v.surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	return mesh

func outer_spruce(nearby:bool)->ArrayMesh:
	v.limb(-U*0.17,U*5.25,0.14,0.027,BARK)
	for j in 10:
		var base:=U*(1.25+j*0.49)
		for k in 6:
			var d:=dir(k*1.047+j*2.37+rand(-0.18,0.18))*(1.66-j*0.159)*rand(0.71,1.2)
			var tip:=base+d-U*rand(0.41,0.94)
			var w:=d.length()*0.32
			distant_branch(base,tip-base,w,rand(0,1)>0.18,rand(-0.72,0.1),nearby)
	var mesh:ArrayMesh=v.surface.commit()
	v.surface=SurfaceTool.new()
	v.surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	return mesh

func detail_at(tree:MeshInstance3D,distance_sq:float):
	if tree.visibility_range_end>0:
		var near_shadow:bool=distance_sq<cfg.shadow_range*cfg.shadow_range
		if near_shadow!=(tree.cast_shadow!=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF):
			tree.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON if near_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Separate enter/leave distances prevent oscillation at the boundary.
	if distance_sq<cfg.tree_detail_range.x**2:
		if detailed.has(tree.mesh): tree.mesh=detailed[tree.mesh]
	elif distance_sq>cfg.tree_detail_range.y**2:
		if simplified.has(tree.mesh): tree.mesh=simplified[tree.mesh]

func grove():
	wind_materials()
	for i in 6: v.tree_meshes.append(pine(i))
	for i in 3:
		# Replay the same branch skeleton for both resolutions.
		var state:=rng.state
		var far_tree:=outer_spruce(false)
		rng.state=state
		var near_tree:=outer_spruce(true)
		detailed[far_tree]=near_tree
		simplified[near_tree]=far_tree
		v.tree_meshes.append(far_tree)
	var edge:Array=v.region.region_data.forest
	var outer:Array=v.region.stands()
	for i in edge.size()+outer.size():
		var p:Vector2=edge[i] if i<edge.size() else outer[i-edge.size()]
		var tree:=MeshInstance3D.new()
		tree.mesh=v.tree_meshes[i%6 if p.length()<13.0 else (6+i%3)]
		tree.material_override=v.vertex_mat if tree.mesh==v.tree_meshes[5] else foliage
		tree.rotation.y=rand(0,TAU)
		tree.position=v.world(p)
		var size:=rand(0.65,1.37) if i>=edge.size() or p.length()>cfg.highlands.x else rand(0.56,0.96)
		tree.scale=Vector3.ONE*size
		v.add_child(tree)
		v.trees.append(tree)
		if tree.material_override==foliage: live_trees.append(tree)
		if p.length()>cfg.inner_sizes.back().length():
			tree.visibility_range_end=cfg.forest_range
			tree.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			shade(tree.position,1.65*size,1.48*size,0.72)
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

# Find the main summit and its adjacent corners in the imported rock.
# Build the soft lip once per mesh, then batch it with the landscape.
func summit(mesh:Mesh)->PackedVector3Array:
	var arrays:=mesh.surface_get_arrays(0)
	var verts:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
	var indices:PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
	var peak:=verts[0]
	for p in verts:
		if p.y>peak.y: peak=p
	var ring:Array[Vector3]=[]
	for i in range(0,indices.size(),3):
		var a:=verts[indices[i]]
		var b:=verts[indices[i+1]]
		var c:=verts[indices[i+2]]
		if a==peak or b==peak or c==peak:
			for p:Vector3 in [a,b,c]:
				if p!=peak and not ring.has(p): ring.append(p)
	ring.sort_custom(func(a:Vector3,b:Vector3): return atan2(a.z-peak.z,a.x-peak.x)<atan2(b.z-peak.z,b.x-peak.x))
	ring.push_front(peak)
	return PackedVector3Array(ring)

func snow_lip(ring:PackedVector3Array,xf:Transform3D):
	var peak:=xf*(ring[0]+U*0.092)
	var bottom:=PackedVector3Array()
	var edge:=PackedVector3Array()
	var crown:=PackedVector3Array()
	for j in range(1,ring.size()):
		var p:=ring[j]
		var overhang:=0.06+0.036*sin(j*2.35)
		bottom.append(xf*(p.lerp(ring[0],0.09)-U*0.11))
		edge.append(xf*(p+U*overhang))
		crown.append(xf*(p.lerp(ring[0],0.32)+U*0.13))
	var radius:=Vector3(1,0.53,1)
	var center:=peak-U*0.49
	for j in edge.size():
		var k:=(j+1)%edge.size()
		face(bottom[j],edge[j],bottom[k],Color("bed1e4"),center,radius,true)
		face(bottom[k],edge[j],edge[k],Color("cddcec"),center,radius,true)
		face(edge[j],crown[j],edge[k],WHITE,center,radius,true)
		face(edge[k],crown[j],crown[k],WHITE,center,radius,true)
		face(crown[j],peak,crown[k],WHITE,center,radius,true)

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
	var crests:Array[PackedVector3Array]=[]
	for mesh in rock_meshes: crests.append(summit(mesh))
	var debris:=RandomNumberGenerator.new()
	debris.seed=cfg.map_seed
	for idx in v.region.region_data.rocks.size():
		var strike:=debris.randf_range(0,TAU)
		var ridge:Vector2=v.region.region_data.rocks[idx]
		var center:Vector3=v.world(ridge)
		shade(center,3.65,2.39,0.78)
		# Lean the shoulders along a common fracture direction.
		for j in 4:
			var ang:=rand(0,TAU)
			var dist:=0.0 if j==0 else rand(0.85,1.85)
			var p:=point(center+dir(ang)*Vector3(dist*1.15,1.0,dist*0.82))
			var sx:=rand(1.38,1.76) if j==0 else rand(0.68,1.16)
			var sy:=sx*rand(0.92,1.28) if j==0 else sx*rand(0.62,1.05)
			var sz:=sx*rand(0.82,1.14)
			var yaw:=strike+rand(-0.36,0.36)
			var rot:=Basis(U,yaw)*Basis(Z,0.14)*Basis.from_scale(Vector3(sx*0.82,sy*1.22,sz))
			var xf:=Transform3D(rot,p-U*0.08)
			buckets[(idx+j)%3].append(xf)
			if j==0: snow_lip(crests[idx%3],xf)
			shade(p,sx*1.55,sz*1.45,0.62)
		# Small split-off plates sit in the same batches as the parent crag.
		for j in 4:
			var axis:=dir(-strike+debris.randf_range(-0.88,0.88)+PI*(j%2))
			var r:=debris.randf_range(0.14,0.42)
			var p:=point(center+axis*debris.randf_range(1.28,2.04))
			var rot:=Basis(U,strike+debris.randf_range(-0.5,0.5))*Basis(X,0.26)
			buckets[(idx+j)%3].append(Transform3D(rot*Basis.from_scale(Vector3(r,r*0.88,r*0.71)),p-U*r*0.13))
			shade(p,r+0.44,r+0.37,0.54)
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
	understory=v.finish(v)
	clipped.shader=preload("res://understory.gdshader")

func birch(p:Vector3,index:int):
	# Keep the bark resource anchored to its original interaction point.
	var pale:=Color("e8dfce")
	var soot:=Color("433b3b")
	var tilt:=dir(index*2.4)
	var knee:=p+U*1.62+tilt*0.12
	var top:=knee+U*1.68+X*0.24
	v.limb(p-U*0.15,knee,0.176,0.126,pale,false,9)
	v.limb(knee,top,0.129,0.061,pale,false,9)
	var fork:=top+U*0.67-tilt*0.33
	v.limb(top,fork,0.062,0.029,Color("b9aa99"))
	v.limb(fork,fork+U*0.52+X*0.12,0.031,0.006,soot,false,4)
	v.limb(fork,fork+U*0.31-Z*0.41,0.028,0.004,soot,false,4)
	for j in 11:
		var t:=(j+0.45)/12.0
		var a:=p.lerp(knee,t*2) if t<0.5 else knee.lerp(top,t*2-1)
		var width:=rand(0.022,0.07)
		var r:=lerpf(0.175,0.127,t*2) if t<0.5 else lerpf(0.13,0.062,t*2-1)
		# Discontinuous tapered scars, no dark hoops around the trunk.
		for k in 3:
			var yaw:=j*2.39+k*2.11
			var c:=a+dir(yaw)*(r+0.006)+U*(k-1)*width*1.96
			var edge:=dir(yaw).cross(U)*r*(0.41+width*7.2)
			var h:=U*width*(0.77 if k==0 else 0.4)
			v.triangle(c-edge,c+h,c+edge*0.63,soot)
			v.triangle(c-edge,c+edge*0.63,c-h,Color("655858"))
		if j>4:
			var d:=dir(j*2.39)
			var end:=a+U*rand(0.42,1.13)+d*rand(0.55,1.02)
			var elbow:=a.lerp(end,0.54)+d*0.14-U*0.09
			v.limb(a,elbow,0.066,0.039,Color("cbbfab"),true)
			v.limb(elbow,end,0.041,0.015,Color("7d6859"),false,5)
			v.limb(end,end+d*0.36+U*0.46,0.017,0.004,soot,false,4)
			for k in 3:
				var b:=elbow.lerp(end,rand(0.06,0.99))
				var twig:=b+U*rand(0.21,0.61)+dir(k+j)*0.43
				v.limb(b,twig,0.024,0.008,soot,false,4)
				v.limb(twig,twig+dir(k+j*1.4)*0.28+U*0.2,0.011,0.002,soot,false,3)
				v.limb(b.lerp(twig,0.6),twig+d*0.23,0.01,0.003,soot,false,3)
	lump(p,Vector3(0.55,0.19,0.48),WHITE)

func gatherables():
	var log_meshes:Array[Mesh]=[
		load_glb_mesh("res://assets/models/fallen_log_A.glb"),
		load_glb_mesh("res://assets/models/fallen_log_B.glb"),
	]
	for index in v.region.region_data.resources.size():
		var item:Array=v.region.region_data.resources[index]
		var p:Vector3=v.world(item[0])
		shade(p,1.25,0.99,0.75)
		match item[1]:
			0:
				if index in v.region.region_data.snags:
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
				birch(Vector3.ZERO,index)
				var trunk:MeshInstance3D=v.finish(v)
				trunk.position=p
				trunk.material_override=foliage
				live_trees.append(trunk)
				v.supplies.append(trunk)
				continue
		v.supplies.append(v.finish(v))

func build():
	occlusion.resize(SIDE*ROWS)
	occlusion.fill(1.0)
	make_grains()
	grove()
	crags()
	gatherables()
	snowfield()
