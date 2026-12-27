extends RefCounted
## [GAME] Construction checks use the same world-space bed/entrance frame as the meshes.
const cfg=preload("res://balance.tres")

static func nearest_log(s,p:Vector2) -> int:
	var index:=-1
	var best:float=cfg.log_snap
	for i in s.region_data.log_sites.size():
		var d:=p.distance_to(s.region_data.log_sites[i])
		if d<=best:
			index=i
			best=d
	return index

static func supports(s) -> Vector2:
	var chosen:=Vector2.INF
	var best:float=cfg.support_reach
	var axis:Vector2=s.entrance_axis()
	var origin:Vector2=s.center()
	for tree in s.region_data.forest + s.nearby_stands(origin):
		var d:Vector2=tree-origin
		if d.length()<=best and absf(d.dot(axis))<=cfg.footprint[2].y and absf(d.cross(axis))>=cfg.footprint[2].x:
			chosen=tree
			best=d.length()
	return chosen

static func obstacles(s,point:Vector2) -> Array:
	var list:=[]
	for rock in s.region_data.rocks:
		list.append([rock,cfg.crag_clearance,"岩石"])
	for tree in s.region_data.forest:
		list.append([tree,cfg.tree_clearance,"树干"])
	for tree in s.nearby_stands(point):
		if tree.distance_squared_to(point)<cfg.layout_radius*cfg.layout_radius*4:
			list.append([tree,cfg.tree_clearance,"树干"])
	for i in s.region_data.resources.size():
		var item:Array=s.region_data.resources[i]
		if s.standing(i) or (item[1]==2 and not (s.deep and cfg.sparse_stock.get(i,-1)==0)):
			list.append([item[0],cfg.tree_clearance,"树干"])
	for i in s.region_data.log_sites.size():
		var center:Vector2=s.region_data.log_sites[i]
		if s.site==3 and center.is_equal_approx(s.center()): continue
		var axis:=Vector2.DOWN.rotated(-s.region_data.log_faces[i]*PI/2)
		for step in [-1,0,1]:
			list.append([center+axis*step,cfg.tree_clearance,"倒木"])
	for p in s.trail_fires:
		if s.trail_fires[p]>s.minute: list.append([p,cfg.fire_margin,"野外火"])
	return list

static func clear(s,p:Vector2,r:float) -> bool:
	if not s.in_bounds(p): return false
	for obj in obstacles(s,p):
		if p.distance_to(obj[0])<obj[1]+r: return false
	return true

static func inspect(s) -> String:
	var point:Vector2=s.center()
	var axis:Vector2=s.entrance_axis()
	var half:Vector2=cfg.footprint[s.site]
	if s.site==3 and not s.region_data.log_sites.has(point): return "移到横倒木上，沿树干搭棚"
	if not s.in_bounds(s.approach()): return "入口超出谷界"
	for x in [-1,1]:
		for z in [-1,1]:
			if not s.in_bounds(point+axis*half.y*z+axis.orthogonal()*half.x*x): return "移回谷内"
	for obj in obstacles(s,point):
		var d:Vector2=obj[0]-point
		var span:=Vector2(absf(d.cross(axis)),absf(d.dot(axis)))
		if (span-half).max(Vector2.ZERO).length()<obj[1]: return "床位碰到"+obj[2]+"，向旁挪动"
		var door:Vector2=Geometry2D.get_closest_point_to_segment(obj[0],point,s.approach())
		if door.distance_to(obj[0])<obj[1]+cfg.door_margin: return "入口被"+obj[2]+"挡住，转动入口"
	var tilt:float=s.slope(point)
	if tilt>(cfg.cave_limit if s.site==1 else cfg.pitch_limit): return "坡太陡，往平缓处移动"
	if s.site==1 and tilt<cfg.high_min_slope: return "找更陡的积雪坡面"
	if s.site<2:
		if not s.measured(point): return "先探雪，确认雪层厚度"
		if s.site==1:
			if s.depth(point)<cfg.high_min_depth: return "高床洞需深雪，试试雪沟"
			if s.thinnest()<cfg.cave_edge: return "洞缘雪薄，往雪坡深处挪"
		elif s.thinnest()<cfg.trench_min: return "雪层太薄，换单坡棚"
	return ""
