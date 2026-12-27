extends RefCounted
## A seed owns its terrain and objects. The base resource is never mutated.
const cfg=preload("res://balance.tres")
var data=cfg
var mirror:=1.0
var shift:=Vector2.ZERO
var phases:=Vector3.ZERO
var firs:Array[Vector2]=[]
var bins:Dictionary={}
var bin_width:float=maxf(cfg.fir_shadow.length(),maxf(cfg.layout_radius*2,cfg.support_reach))
var pockets:Array[Vector2]=[]
var seed_id:int

func _init(key:int):
	seed_id=key
	if key==cfg.map_seed: return
	data=cfg.duplicate()
	# Isolate nested arrays and dictionaries even on older Resource.duplicate implementations.
	for field in ["resources","camps","snags","groves","log_faces","forest","rocks","log_sites","drifts"]:
		data.set(field,cfg.get(field).duplicate(true))
	var rng:=RandomNumberGenerator.new()
	rng.seed=key
	mirror=1.0 if rng.randi()%2 else -1.0
	shift=Vector2(rng.randf_range(-1,1),rng.randf_range(-1,1))*cfg.clearing_shift
	phases=Vector3(rng.randf(),rng.randf(),rng.randf())*TAU
	for i in data.camps.size(): data.camps[i]=clearing(cfg.camps[i])
	if mirror<0:
		data.groves[11]="东岭倒木"
		data.groves[13]="西滩草甸"
	for i in data.snags: data.snags[i].x*=mirror
	for i in data.log_faces.size():
		if mirror<0 and cfg.log_sites[i].length()<cfg.highlands.x:
			data.log_faces[i]=posmod(-cfg.log_faces[i],4)
	# Outer places keep their compass names. Each parcel stays walkable as a unit.
	var offsets:={}
	for i in cfg.groves:
		var center:Vector2=cfg.resources[i][0]
		if center.length()<cfg.highlands.x: continue
		var scale_factor:=1.0 if center.abs().x>cfg.valley_sizes[0].x else rng.randf_range(cfg.outer_stretch.x,cfg.outer_stretch.y)
		var jitter:=Vector2(rng.randf_range(-1,1),rng.randf_range(-1,1))*cfg.grove_drift
		offsets[i]=center*(scale_factor-1.0)+jitter
	for i in data.resources.size():
		data.resources[i][0]=place(cfg.resources[i][0],offsets)
	for group in ["forest","rocks","log_sites"]:
		for i in data.get(group).size():
			data.get(group)[i]=place(cfg.get(group)[i],offsets)
	for i in data.drifts.size():
		var bank:Vector4=cfg.drifts[i]
		var p:=place(Vector2(bank.x,bank.y),offsets)
		data.drifts[i]=Vector4(p.x,p.y,bank.z,bank.w)
	for center in cfg.far_banks:
		for attempt in 8:
			var p:Vector2=center+Vector2.from_angle(TAU*rng.randf())*cfg.grove_drift
			if not bank_clear(p): continue
			add_bank(p,rng)
			break

func bank_clear(p:Vector2) -> bool:
	for item in data.resources:
		if p.distance_to(item[0])<cfg.bank_clearance: return false
	for rock in data.rocks:
		if p.distance_to(rock)<cfg.bank_clearance: return false
	return true

func add_bank(p:Vector2,rng:RandomNumberGenerator):
	# Each pocket has a drift, a rocky windbreak and unlabelled gatherables.
	# Compass angle varies. Resources stay outside the bed and its approach.
	pockets.append(p)
	var radius:=rng.randf_range(cfg.bank_radius.x,cfg.bank_radius.y)
	data.drifts.append(Vector4(p.x,p.y,radius,cfg.drifts[0].w))
	var axis:=Vector2.from_angle(rng.randf()*TAU)
	data.rocks.append(p+axis*radius)
	for i in 3:
		var direction:=axis.rotated(PI*(0.5+i*0.5))
		data.resources.append([p+direction*radius*0.82,i,cfg.bank_stock[i]])
	for i in cfg.bank_stand_count:
		var dir:=axis.rotated(rng.randf_range(-1.2,1.2))
		var trunk:=p+dir*rng.randf_range(cfg.bank_timber_radius.x,cfg.bank_timber_radius.y)
		if trunk.distance_to(data.rocks.back())>cfg.crag_clearance: data.forest.append(trunk)


func clearing(p:Vector2) -> Vector2:
	return Vector2(p.x*mirror,p.y)+shift

func place(p:Vector2,offsets:Dictionary) -> Vector2:
	if p.length()<cfg.highlands.x: return clearing(p)
	var nearest:=INF
	var delta:=Vector2.ZERO
	for i in offsets:
		var d:=p.distance_squared_to(cfg.resources[i][0])
		if d<nearest:
			nearest=d
			delta=offsets[i]
	return p+delta
