extends RefCounted
## Local geometry helpers. Every batch is baked into a single in-memory mesh.
const Sim = preload("res://episode.gd")
const cfg = Sim.cfg
const U = Vector3.UP
const X = Vector3.RIGHT
const Z = Vector3.BACK
const WHITE = Color("eef6ff")
const BARK = Color("543835")
var v
var rng := RandomNumberGenerator.new()

func _init(scene):
	v=scene
	rng.seed=cfg.map_seed

func rand(a:float,b:float)->float:
	return rng.randf_range(a,b)

func dir(a:float)->Vector3:
	return Vector3(cos(a),0,sin(a))

func point(pos:Vector3)->Vector3:
	return v.world(Vector2(pos.x,pos.z))

func lump(o:Vector3,r:Vector3,col:Color,n:=8,angle:=0.0,rough:=0.13):
	# Uneven shoulders and a shallow crown, used for snow cornices and granite.
	var rings: Array[PackedVector3Array]=[]
	var axis:=dir(angle)
	var cross:=axis.cross(U)
	for k in 3:
		var row:=PackedVector3Array()
		for j in n:
			var a:=TAU*j/n+0.11*k
			var f:float=[0.76,1.0,0.69][k]*rand(1-rough,1+rough)
			var h:float=[-0.72,-0.08,0.69][k]+rand(-rough,rough)
			row.append(o+(axis*r.x*cos(a)+cross*r.z*sin(a))*f+U*r.y*h)
		rings.append(row)
	var top:=o+U*r.y
	var smooth:=col.b>0.77 and col.r>0.66
	for j in n:
		var b: int=(j+1)%n
		for k in 2:
			var q:=rings[k]
			var w:=rings[k+1]
			face(q[j],w[j],q[b],col,o,r,smooth)
			face(q[b],w[j],w[b],col,o,r,smooth)
		face(rings[2][j],top,rings[2][b],col,o,r,smooth)
		face(rings[0][b],o-U*r.y,rings[0][j],col,o,r,smooth)

func face(a:Vector3,b:Vector3,c:Vector3,hue:Color,o:Vector3,r:Vector3,smooth:bool):
	if not smooth:
		v.triangle(a,b,c,hue)
		return
	var normal:Vector3=(b-a).cross(c-a).normalized()
	v.surface.set_color(hue)
	for p:Vector3 in [a,c,b]:
		var rounded:=((p-o)/(r*r)).normalized()
		v.surface.set_normal(rounded.lerp(normal,0.18).normalized())
		v.surface.add_vertex(p)

func spray(root:Vector3,tip:Vector3,width:float,col:Color,thick:float):
	# Fan of overlapping needle sprays with asymmetrical downturned tips.
	var side:=U.cross(tip-root).normalized()*width
	var mid:=root.lerp(tip,0.48)+U*thick
	var a:=root.lerp(tip,0.53)-side
	var b:=root.lerp(tip,0.56)+side
	v.triangle(root,mid,a,col)
	v.triangle(root,b,mid,col)
	v.triangle(a,mid,tip,col)
	v.triangle(b,tip,mid,col)
	v.triangle(root,a,tip,col.darkened(0.2))
	v.triangle(root,tip,b,col.darkened(0.2))

func bough(p:Vector3,axis:Vector3,w:float,snowy:bool,details:=true):
	var color:=Color("152f32").lerp(Color("42584d"),rng.randf())
	var side:=axis.cross(U).normalized()
	spray(p,p+axis,w,color,w*0.63)
	if snowy:
		var start:=p+U*w*0.48
		spray(start,p+axis*0.89+U*w*0.28,w*0.88,WHITE,w*0.67)
	for i in (6 if details else 2):
		var along:=0.24+0.095*i
		var a:=p+axis*along
		var b:=a+axis*rand(0.23,0.43)+side*w*(1 if i%2 else -1)*rand(0.82,1.32)-U*w*rand(0.23,0.92)
		spray(a,b,w*0.44,color.lightened(rand(0,0.06)),w*0.32)
		if snowy and rng.randf()<0.76:
			spray(a+U*w*0.35,b.lerp(a,0.18)+U*w*0.07,w*0.39,WHITE,w*0.32)

func log_piece(a:Vector3,b:Vector3,r:float,cap:=false):
	var along:=a.direction_to(b)
	v.limb(a,b,r,r*0.96,BARK,false,8)
	for p in [a,b]:
		var axis:Vector3=along*(1 if p==b else -1)
		v.limb(p,p+axis*0.009,r*0.87,r*0.86,Color("d9a369"),false,8)
		v.limb(p+axis*0.009,p+axis*0.011,r*0.52,r*0.48,Color("b77945"))
	if cap: lump(a.lerp(b,0.48)+U*r*0.84,Vector3(a.distance_to(b)*0.48,r*0.54,r*0.84),WHITE,7,atan2(along.z,along.x))
