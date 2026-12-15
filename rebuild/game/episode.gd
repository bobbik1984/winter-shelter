extends RefCounted
## [GAME] Authoritative simulation. No camera, wall clock or UI dependencies.
const cfg = preload("res://balance.tres")
const LOCATIONS = ["林边","坡脚"]
const KINDS = ["雪沟","高床雪洞"]
const NAMES = [LOCATIONS[0]+KINDS[0], LOCATIONS[1]+KINDS[1]]

static func site_label(i:int) -> String:
	return LOCATIONS[i]+" · "+KINDS[i]
const MATERIAL = ["干柴", "垫料", "桦皮"]
const STEPS = [["开挖沟槽", "垒起雪墙", "铺设枝床", "架设顶梁", "覆雪封顶"],
	["掏出入口", "挖冷气槽", "抬高睡台", "留出通风孔", "加固雪顶"]]
enum Phase { FIELD, PREVIEW, BED, SLEEP, WAKE, REPORT }
var phase := Phase.FIELD
var pos: Vector2 = cfg.spawn
var minute: int = cfg.start
var fraction := 0.0
var stock: Array[int] = []
var probes := {}
var pack := Vector3i.ZERO
var pile := Vector3i.ZERO
var site := -1
var stage := 0
var facing := 0
var warmth := 100.0
var wet := 0.0
var padded := false
var fire_end := 0
var finished := 0
var asleep := 0
var low := 100.0
var low_time := 0
var wakes := 0
var efforts := 0
var blocked := false
var vent_due := false
var wake_reason := ""
var first_cold := {}
var last_facts := {}
var lowest_facts := {}
var events: Array[String] = []
var result := ""
var next_wake := 0
var heat := 0.0
var hot_until := 0
var shielded := false
var stamina := 100.0
var heated_minutes := 0
var saved_heat := 0.0
var warmed_outside := 0.0
var rescue_until := 0
var forecast := -1
var pad_forecast := -1
var pad_option := false
var pad_before := ""
var first_bedding := -1
var first_padded := false
var first_pad_option := false
var first_pad_forecast := -1
var cold_fire_out := -1
var night_curve:=PackedFloat32Array()
var trips := 0
var cold_pending := false
var rest_minutes := 0
var walked := 0.0

var deep := false
var boundary:Vector2
var discovered := {}
var trail_grid := AStarGrid2D.new()
var grid_site := -2

func _init(far:=false):
	deep=far
	boundary=cfg.valley_sizes[int(deep)]
	if deep: pos=cfg.pass_spawn
	for i in cfg.resources.size():
		var point:Array=cfg.resources[i]
		var count:int=cfg.sparse_stock.get(i,point[2]) if deep else point[2]
		stock.append(count if in_bounds(point[0]) else 0)

# [GAME] Share a deterministic stand layout between rendering, wind and routes.
static var outer_firs:Array[Vector2]=[]
static func stands() -> Array[Vector2]:
	if outer_firs.is_empty():
		var rng:=RandomNumberGenerator.new()
		rng.seed=cfg.map_seed
		var span:Vector2=cfg.valley_sizes.back()
		for i in cfg.wood_lots:
			var center:=Vector2(rng.randf_range(-span.x,span.x),rng.randf_range(-span.y,span.y))
			for j in 5:
				var p:=center+Vector2.from_angle(rng.randf()*TAU)*rng.randf()*cfg.wood_spread
				if p.abs().x<36 and p.abs().y<29: continue
				var clear:=true
				for item in cfg.resources:
					if p.distance_to(item[0])<cfg.discovery_radius: clear=false
				if clear: outer_firs.append(p)
	return outer_firs

func local_extent() -> Vector2:
	return cfg.inner_sizes[int(deep)]

func outside_core(p:Vector2) -> bool:
	return p.abs().x>local_extent().x or p.abs().y>local_extent().y

func in_bounds(p:Vector2) -> bool:
	return absf(p.x)<=boundary.x and absf(p.y)<=boundary.y

func survived() -> bool:
	return phase==Phase.REPORT and minute==cfg.dawn and warmth>cfg.critical

func discover() -> String:
	for i in cfg.groves:
		if not discovered.has(i) and in_bounds(cfg.resources[i][0]) and pos.distance_to(cfg.resources[i][0])<=cfg.discovery_radius:
			discovered[i]=minute
			note("发现"+cfg.groves[i])
			return cfg.groves[i]+"  ·  每次可取 "+str(cfg.rich_yields[i])+MATERIAL[cfg.resources[i][1]]
	return ""

# A grid is built once per camp placement. Only solid cores block automatic walking.
func _prepare_grid():
	if grid_site==site: return
	grid_site=site
	var extent:=Vector2i(boundary/cfg.route_cell)
	trail_grid.region=Rect2i(-extent,extent*2+Vector2i.ONE)
	trail_grid.cell_size=Vector2.ONE*cfg.route_cell
	trail_grid.diagonal_mode=AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	trail_grid.update()
	trail_grid.fill_solid_region(trail_grid.region,false)
	for rock in cfg.rocks: _block(rock,cfg.crag_clearance)
	for tree in stands(): _block(tree,cfg.tree_clearance)
	for tree in cfg.forest: _block(tree,cfg.tree_clearance)
	if site>=0: _block(cfg.camps[site],cfg.clearance[site]+cfg.route_cell*0.3)

func _block(center:Vector2,radius:float):
	var mid:=Vector2i((center/cfg.route_cell).round())
	var n:=ceili(radius/cfg.route_cell)
	for x in range(-n,n+1):
		for y in range(-n,n+1):
			var cell:=mid+Vector2i(x,y)
			if trail_grid.is_in_boundsv(cell) and center.distance_to(Vector2(cell)*cfg.route_cell)<radius:
				trail_grid.set_point_solid(cell)

func path_to(destination:Vector2,from:Vector2=Vector2.INF) -> PackedVector2Array:
	_prepare_grid()
	var origin:=pos if not from.is_finite() else from
	var start:=Vector2i((origin/cfg.route_cell).round())
	var goal:=Vector2i((destination/cfg.route_cell).round())
	if not trail_grid.is_in_boundsv(goal): return PackedVector2Array()
	if site>=0 and destination.is_equal_approx(approach()):
		# Round the landing outward so the route never ends inside the wall.
		var normal:Vector2=cfg.camps[site].direction_to(destination)
		goal=Vector2i((cfg.camps[site]/cfg.route_cell).round())+Vector2i(normal.round())*ceili(cfg.clearance[site]/cfg.route_cell+0.3)
	# A direct tap or joystick can stop inside a decorative rock. Exit at the nearest open cell.
	var path:=PackedVector2Array()
	if site>=0 and destination.is_equal_approx(approach()) and origin.distance_to(destination)<0.08: return PackedVector2Array([origin])
	if trail_grid.is_point_solid(start):
		var best:=INF
		var exit_cell:=start
		var reach:=ceili((cfg.crag_clearance+cfg.route_cell)/cfg.route_cell)
		for x in range(-reach,reach+1):
			for y in range(-reach,reach+1):
				var cell:=start+Vector2i(x,y)
				if not trail_grid.is_in_boundsv(cell) or trail_grid.is_point_solid(cell): continue
				var distance:=Vector2(cell-start).length_squared()
				if distance<best:
					best=distance
					exit_cell=cell
		path=trail_grid.get_point_path(exit_cell,goal)
		if path.size()>1: path.insert(0,origin)
	else: path=trail_grid.get_point_path(start,goal)
	if path.is_empty(): return path
	if path.size()>1: path.remove_at(0)
	# Skip intermediate cells on straight stretches so walking speed stays constant.
	for j in range(path.size()-2,0,-1):
		if (path[j]-path[j-1]).is_equal_approx(path[j+1]-path[j]): path.remove_at(j)
	if site>=0 and destination.is_equal_approx(approach()):
		path.append(destination)
	else: path[-1]=destination
	return path

# Clip a segment against the local chart. ETA and movement integrate the same two rates.
func travel(a:Vector2,b:Vector2) -> float:
	var delta:=b-a
	var span:=local_extent()
	var enter:=0.0
	var leave:=1.0
	for axis in 2:
		if is_zero_approx(delta[axis]):
			if absf(a[axis])>span[axis]: return delta.length()*cfg.outer_minutes
			continue
		var t0:=(-span[axis]-a[axis])/delta[axis]
		var t1:float=(span[axis]-a[axis])/delta[axis]
		enter=maxf(enter,minf(t0,t1))
		leave=minf(leave,maxf(t0,t1))
	return delta.length()*lerpf(cfg.outer_minutes,cfg.travel_minutes,maxf(0,leave-enter))

func path_cost(path:PackedVector2Array,origin:Vector2) -> float:
	var distance:=0.0
	for point in path:
		distance+=travel(origin,point)
		origin=point
	return distance

func path_minutes(path:PackedVector2Array,origin:Vector2) -> int:
	return ceili(path_cost(path,origin))


static func clock(value:int) -> String:
	return "%02d:%02d" % [floori(value / 60.0) % 24, value % 60]

static func items(count:Vector3i) -> String:
	var names := PackedStringArray()
	for i in 3:
		if count[i] > 0:
			names.append("%d%s" % [count[i], MATERIAL[i]])
	return "  ".join(names)

static func elevation(p:Vector2) -> float:
	# Analytic ridge and drift surface shared by survey and mesh sampling.
	var ridge := 1.5 * exp(-pow((p.x - 7.0) / 5.2, 2) - pow((p.y + 5.3) / 3.6, 2))
	var lip:Vector4=cfg.snow_lip
	var d:=p-Vector2(cfg.camps[1])
	if absf(d.x)<lip.y and d.y<0:
		var u:=d.x/lip.y
		var w:=(d.y+lip.x-lip.z*u*u)/lip.z
		ridge+=lip.w*pow(maxf(0,1-u*u-w*w),2)
	var shape:Vector3=cfg.ridge_profile
	var freq:Vector3=cfg.ridge_frequency
	var hills:=smoothstep(cfg.relief_start,cfg.relief_end,p.length())*(shape.x+shape.y*sin(p.x*freq.x)+shape.z*sin(p.y*freq.y+freq.z*p.x))
	var outer:Vector3=cfg.highlands
	var uplift:=outer.y*(sin(p.x*outer.z)*cos(p.y*outer.z)+0.5*sin((p.y-p.x)*outer.z))
	hills=lerpf(hills,shape.x+uplift+hills*0.15,smoothstep(cfg.relief_end,outer.x,p.length()))
	return ridge + hills + 0.19 * sin(p.x * 0.49) * cos(p.y * 0.51) + 0.045 * sin(p.y * 1.8 + p.x)

static func depth(p:Vector2) -> float:
	return cfg.base_depth + cfg.drift_depth * exp(-p.distance_squared_to(cfg.camps[1]) / cfg.drift_extent_squared) + cfg.depth_variation * cos(p.y)

static func slope(p:Vector2) -> float:
	var x := elevation(p + Vector2(0.1,0)) - elevation(p - Vector2(0.1,0))
	var z := elevation(p + Vector2(0,0.1)) - elevation(p - Vector2(0,0.1))
	return rad_to_deg(atan(Vector2(x,z).length() / 0.2))

func nearby() -> int:
	for i in 2:
		var reach:float = cfg.camp_reach[i] if site==i else cfg.range_m
		if pos.distance_to(cfg.camps[i]) <= reach:
			return i
	return -1

func resource() -> int:
	var best := -1
	var dist:float = cfg.range_m
	for i in stock.size():
		var d := pos.distance_to(cfg.resources[i][0])
		if d < dist and stock[i] > 0:
			best = i
			dist = d
	return best

func move(to:Vector2):
	if phase != Phase.FIELD: return
	to = to.clamp(-boundary,boundary)
	var length := pos.distance_to(to)
	walked += length
	fraction += travel(pos,to)
	pos = to
	var spend := floori(fraction)
	fraction -= spend
	pass_day(spend,"walk")

func tending() -> bool:
	return asleep > 0 and phase == Phase.FIELD

# [GAME] Sample the uphill horizon and the lee of actual near-field objects.
# Cache only a few recent points (fire, bed, walker). Invalidate on felling.
var breeze := {}
var watch_time := 0

func shadow(p:Vector2, obstacle:Vector2, shape:Vector3) -> float:
	var delta:=obstacle-p
	var along:=delta.dot(cfg.wind_from)
	if along<=0 or along>=shape.x: return 0
	return shape.z*(1.0-along/shape.x)*(1.0-smoothstep(0.0,shape.y,absf(delta.cross(cfg.wind_from))))

func shelter_at(p:Vector2) -> Dictionary:
	if breeze.has(p): return breeze[p]
	var rise:=0.0
	var height:=elevation(p)
	for i in range(1,cfg.slope_samples+1):
		var d:float=i*cfg.slope_stride
		rise=maxf(rise,(elevation(p+cfg.wind_from*d)-height)/(1.0+d))
	var cover:={"雪坡":minf(1,rise*cfg.slope_shelter),"林木":0.0,"岩堆":0.0,"枯树":0.0}
	for tree in cfg.forest:
		cover["林木"]=maxf(cover["林木"],shadow(p,tree,cfg.fir_shadow))
	if outside_core(p):
		for tree in stands():
			if tree.distance_squared_to(p)<cfg.fir_shadow.length_squared():
				cover["林木"]=maxf(cover["林木"],shadow(p,tree,cfg.fir_shadow))
	for rock in cfg.rocks:
		cover["岩堆"]=maxf(cover["岩堆"],shadow(p,rock,cfg.rock_shadow))
	for i in stock.size():
		var item:Array=cfg.resources[i]
		if item[1]==2 and in_bounds(item[0]) and not (deep and cfg.sparse_stock.get(i,-1)==0):
			cover["林木"]=maxf(cover["林木"],shadow(p,item[0],cfg.birch_shadow))
		elif standing(i):
			cover["枯树"]=maxf(cover["枯树"],shadow(p,item[0],cfg.snag_shadow))
	var strongest:=0.0
	var source:="开阔"
	var strength:=1.0
	for key in cover:
		strength*=1.0-cover[key]
		if cover[key]>strongest:
			source=key
			strongest=cover[key]
	var result_at:={"wind":maxf(cfg.min_wind,strength),"source":source}
	if breeze.size()>32: breeze.clear()
	breeze[p]=result_at
	return result_at

func local_wind(p:Vector2) -> float:
	return shelter_at(p).wind

func wind_label(p:Vector2) -> String:
	var cut:=roundi(100*(1-local_wind(p)))
	return "%s挡风 %d%%" % [shelter_at(p).source,cut] if cut else "迎风开阔"

func wind() -> float:
	return exposure()*local_wind(cfg.camps[site])*(cfg.baffle_factor if shielded else 1.0)

func fire_wind() -> float:
	var wall:=0.0
	if stage>=cfg.wall_stage or phase==Phase.PREVIEW:
		wall=maxf(0,1-2*exposure())*cfg.wall_shelter
	return local_wind(hearth())*(1.0-wall)*(cfg.baffle_factor if shielded else 1.0)

func burn_span() -> int:
	return roundi((cfg.extra_log if fire_end else cfg.fire_minutes)*(1.0-fire_wind()*cfg.fuel_wind_cost))

# Model +Z is the doorway. Use the same quarter turn for the preview, fire and wind.
func entrance_axis() -> Vector2:
	return Vector2.DOWN.rotated(-facing * PI / 2)

func hearth() -> Vector2:
	var axis := entrance_axis()
	return cfg.camps[site]+axis*cfg.fire_distance[site]+axis.rotated(PI/2)*cfg.fire_offset

func near_fire() -> bool:
	return site >= 0 and pos.distance_to(hearth()) <= cfg.fire_reach

func at_camp() -> bool:
	return site >= 0 and (nearby()==site or near_fire())

func state_name() -> String:
	if warmth <= cfg.critical: return "极冷"
	if warmth <= cfg.wake_at: return "寒冷"
	if warmth < cfg.cool_at: return "微冷"
	return "舒适" if warmth < cfg.comfortable_at else "温暖"

func power(at:int) -> float:
	if not fire_end: return 0.0
	if at >= fire_end: return cfg.ember_power if at < fire_end+cfg.ember_minutes else 0.0
	var yield_factor:float=1.0-fire_wind()*cfg.heat_wind_cost
	if at < hot_until: return cfg.blaze_power*yield_factor
	return yield_factor*(cfg.low_power if fire_end-at <= cfg.low_fire_minutes else 1.0)

func fire_name() -> String:
	if not fire_end: return "未点火"
	if not flame(): return "余烬" if power(minute)>0 else "已熄灭"
	if minute < hot_until: return "旺火"
	return "小火" if flame()<=cfg.low_fire_minutes else "稳燃"

func fuel_cost() -> Vector3i:
	return Vector3i(1,0,0) if fire_end else cfg.fire_cost

# [GAME] A source transfers warmth through the entrance. The high bed is sheltered
# from direct radiation. Air heats and cools gradually, even while out gathering.
func target_heat(at:int) -> float:
	return cfg.fire_gain*power(at)*cfg.heat_transfer[site]*(1.0-wind()*cfg.wind_leak)

func next_heat(current:float,at:int) -> float:
	var target := target_heat(at)
	return current+(target-current)/(cfg.warm_time if target>current else cfg.cooling_time)

func bed_c() -> float:
	return cfg.bed_base_c[site]-wind()*cfg.wind_chill+heat/cfg.heat_per_degree

func tick_clock():
	if stage==5: heat=next_heat(heat,minute)
	minute+=1
	if asleep: night_curve.append(warmth)
	if minute==fire_end: note("门火转为余烬")
	if fire_end and minute==fire_end+cfg.ember_minutes: note("余烬熄灭")
	if stage==5 and site==1 and minute>=cfg.snow_event and not vent_due:
		blocked=true
		vent_due=true
		note("积雪堵口")

# [GAME] Temporary fires are paid from the backpack. They cannot feed the bed model.
var trail_fires:Dictionary={}

func nearest_fire() -> Vector2:
	var best:=Vector2.INF
	var reach:float=cfg.fire_reach
	for point in trail_fires:
		var d:=pos.distance_to(point)
		if d<=reach and trail_fires[point]>minute:
			best=point
			reach=d
	return best

func pit_position() -> Vector2:
	var here:=nearest_fire()
	if here.is_finite(): return here
	_prepare_grid()
	for i in 8:
		var p:=pos+Vector2.from_angle(i*TAU/8)*cfg.pickup_distance
		if not in_bounds(p) or trail_grid.is_point_solid(Vector2i((p/cfg.route_cell).round())): continue
		var free:=true
		for j in cfg.camps.size():
			if p.distance_to(cfg.camps[j])<=cfg.camp_reach[j]: free=false
		for item in cfg.resources:
			if p.distance_to(item[0])<cfg.pickup_distance: free=false
		if free: return p
	return Vector2.INF

func trail_cost() -> Vector3i:
	return Vector3i(1,0,0) if nearest_fire().is_finite() else cfg.fire_cost

func trail_action(bask:bool) -> String:
	if phase!=Phase.FIELD or at_camp(): return ""
	var near:=nearest_fire()
	if bask:
		if not near.is_finite(): return "先点火"
		var before:=warmth
		pass_day(mini(cfg.bask_minutes,trail_fires[near]-minute),"bask")
		return "野外烤火  ·  回暖 %.1f" % (warmth-before)
	var cost:=trail_cost()
	var need:=items((cost-pack).max(Vector3i.ZERO))
	if need: return "背包缺 "+need
	var point:=pit_position()
	if not point.is_finite(): return "离开石堆和营址，换块空地"
	pack-=cost
	var span:int=cfg.extra_log if near.is_finite() else cfg.fire_minutes
	trail_fires[point]=trail_fires.get(point,minute)+roundi(span*(1.0-local_wind(point)*cfg.fuel_wind_cost))
	pass_day(cfg.ignition_minutes,"kindle")
	note("野外添柴" if near.is_finite() else "野外生火")
	return "烧至 %s  ·  只暖火边，不暖铺位" % clock(trail_fires[point])

func outside_rate(action:String="") -> float:
	var rate:float=cfg.nighttime_loss if minute>=cfg.sunset else cfg.daytime_loss
	rate+=wet*cfg.wet_loss+cfg.field_chill*local_wind(pos)
	if action=="walk": rate-=cfg.movement_heat
	if action in ["work","collect"]: rate-=cfg.effort_heat
	if near_fire() and power(minute)>0:
		var boost:float=cfg.bask_gain if action in ["bask","dry","kindle"] else cfg.fireside_gain
		rate-=(cfg.watch_gain if action=="watch" else boost)*power(minute)
	elif nearest_fire().is_finite():
		rate-=cfg.bask_gain if action in ["bask","kindle"] else cfg.fireside_gain
	return rate

func track_low(f:Dictionary):
	if warmth < low:
		low=warmth
		low_time=minute
		lowest_facts=f

func pass_day(cost:int,action:String=""):
	for i in cost:
		if phase==Phase.REPORT: return
		var rate:=outside_rate(action)
		if action in ["walk","work","collect"]:
			stamina=maxf(0,stamina-cfg.stamina_cost)
		elif action=="watch":
			watch_time+=1
			stamina=maxf(0,stamina-cfg.watch_cost)
		elif action in ["bask","dry"]:
			stamina=minf(100,stamina+cfg.rest_recovery)
		if action=="dry": wet=maxf(0,wet-1.0/cfg.dry_minutes)
		var before:=warmth
		warmth=clampf(warmth-rate/60.0,0,100)
		if rate<0: warmed_outside+=warmth-before
		tick_clock()
		if minute==cfg.nightfall: note("入夜，仍可行动")
		if asleep or minute>=cfg.sunset or warmth<=cfg.wake_at:
			track_low({"minute":minute,"heat":fire_name() if near_fire() else ("野外火" if nearest_fire().is_finite() else "远离火源"),"cause":"夜间外出","rate":rate,"fire":0.0})
		if warmth<=0:
			end("严重失温")
			return
		if minute>=cfg.dawn:
			finish_night()
			return

# [GAME] A snow reading elsewhere cannot unlock one of the two predesigned sites.
func site_issue(i:int) -> String:
	if site>=0: return "已在"+LOCATIONS[site]+"扎营"
	if i<0: return "此处不能建，地图上找营址"
	if not probes.has(i): return "先探雪"
	if i==1:
		if depth(cfg.camps[i])<cfg.high_min_depth: return "积雪不够深"
		if slope(cfg.camps[i])<cfg.high_min_slope: return "坡度不够"
	return ""

func survey() -> String:
	if phase != Phase.FIELD: return ""
	var i := nearby()
	var point:Vector2 = cfg.camps[i] if i >= 0 else pos
	if i >= 0: probes[i] = depth(point)
	pass_day(cfg.survey_minutes)
	var reason:=site_issue(i)
	return "%.2f 米  ·  坡度 %.0f°  ·  %s  ·  %s" % [depth(point),slope(point),wind_label(point),
		reason if reason else "可建"+KINDS[i]+"，点预览"]

func standing(i:int) -> bool:
	return i in cfg.snags and stock[i]==cfg.resources[i][2]

func chopping(i:int) -> bool:
	return i>=0 and cfg.resources[i][1]==0 and i not in cfg.twigs

func resource_name(i:int) -> String:
	if standing(i): return "枯立木"
	if i in cfg.twigs: return "落枝"
	return ["倒木","草穗","白桦"][cfg.resources[i][1]]

func harvest_time(i:int) -> int:
	if i in cfg.snags: return cfg.fell_minutes if standing(i) else cfg.split_minutes
	return cfg.pick_minutes if i in cfg.twigs else cfg.harvest_minutes

func verb(i:int) -> String:
	if standing(i): return "伐枯树"
	if i in cfg.twigs: return "捡落枝"
	return ["劈倒木","割草穗","取桦皮"][cfg.resources[i][1]]

func space_left() -> int:
	return maxi(0,cfg.capacity-pack.x-pack.y-pack.z)

func harvest_amount(i:int) -> int:
	var kind:int=cfg.resources[i][1]
	return mini(space_left(),mini(stock[i],cfg.rich_yields.get(i,cfg.bundles[kind])))

func excursion(index:int,outbound:float,home:float) -> Dictionary:
	if index<0 or index>=stock.size() or home<0 or site<0: return {}
	var amount:=harvest_amount(index)
	var work:=harvest_time(index) if amount else 0
	var back:=minute+floori(fraction+outbound+home)+work
	return {"amount":amount,"work":work,"back":back,"daylight":cfg.sunset-back}

func collect() -> String:
	var i := resource()
	if i < 0 or phase != Phase.FIELD: return "走近枯木、干草或白桦"
	var kind:int = cfg.resources[i][1]
	var amount:=harvest_amount(i)
	if amount <= 0: return "背包满了，回营地卸料"
	var spent:=harvest_time(i)
	var felled:=standing(i)
	var prior:=local_wind(cfg.camps[site]) if site>=0 else 0.0
	stock[i] -= amount
	if felled: breeze.clear()
	pack[kind] += amount
	pass_day(spent,"collect")
	var text:="+%d %s  ·  %d 分" % [amount,MATERIAL[kind],spent]
	if felled:
		note("伐倒枯树")
		text+="  ·  再劈只需 %d 分" % cfg.split_minutes if stock[i] else ""
		if site>=0 and local_wind(cfg.camps[site])>prior: text+="  ·  营地风变大了"
	return text

func preview() -> String:
	var i := nearby()
	if phase != Phase.FIELD or site >= 0: return ""
	var reason:=site_issue(i)
	if reason: return reason
	site = i
	phase = Phase.PREVIEW
	return ""

func cancel():
	if phase == Phase.PREVIEW:
		phase = Phase.FIELD
		site = -1
		facing = 0

func unload():
	if phase == Phase.FIELD and site >= 0 and (site == nearby() or near_fire()):
		pile += pack
		pack = Vector3i.ZERO

func confirm():
	if phase == Phase.PREVIEW:
		phase = Phase.FIELD
		unload()

func remaining() -> Vector3i:
	var cost := Vector3i.ZERO
	for i in range(stage,5):
		cost += cfg.costs[site][i]
	return cost

func duration(start:int, index:int) -> int:
	var base:int = cfg.work[site][index]
	if stamina<cfg.tired_at: base=ceili(base*cfg.fatigue_delay)
	var daytime := clampi(cfg.sunset - start, 0, base)
	return daytime + ceili((base - daytime) * cfg.dusk_factor)

func estimate() -> int:
	var total := 0
	for i in range(stage,5): total += duration(minute + total,i)
	return total

func build() -> String:
	if phase != Phase.FIELD or site < 0 or nearby() != site or stage >= 5: return ""
	unload()
	var cost:Vector3i = cfg.costs[site][stage]
	var missing := items((cost - pile).max(Vector3i.ZERO))
	if not missing.is_empty(): return "还缺 " + missing + "，工地会保留"
	pile -= cost
	var spent := duration(minute,stage)
	var msg:String = STEPS[site][stage] + "  ·  %d 分" % spent
	wet += cfg.build_wet[site] / 5.0
	stage += 1
	if stage == 5: finished = minute + spent
	pass_day(spent,"work")
	return msg

func flame() -> int:
	return maxi(0,fire_end - minute)

func kindle() -> String:
	if phase!=Phase.FIELD: return "先起身到室外"
	if not at_camp(): return trail_action(false)
	unload()
	var cost:=fuel_cost()
	var missing:=items((cost-pile).max(Vector3i.ZERO))
	if missing: return "还缺 "+missing
	var was:=flame()
	var prior:=bed_c()
	pile-=cost
	fire_end=maxi(minute,fire_end)+burn_span()
	hot_until=minute+cfg.blaze_minutes
	pos=approach()
	note(("添柴" if was else "点火")+" · "+str(cost.x)+" 柴")
	pass_day(cfg.ignition_minutes,"kindle")
	if stage<5: return "工地火堆可烧至 "+clock(fire_end)+"  ·  可继续施工"
	return "火至 %s  ·  铺位 %+.1f°C  ·  余 %d 柴" % [clock(fire_end),bed_c()-prior,pile.x]

func prepare(action:String) -> String:
	if phase!=Phase.FIELD or not at_camp(): return ""
	if stage<5 and action not in ["bask","dry","watch"]: return ""
	if action=="watch" and minute<cfg.sunset: return ""
	unload()
	var before:=warmth
	match action:
		"watch":
			var span:=mini(cfg.watch_minutes,mini(flame(),cfg.dawn-minute))
			if span<=0: return "先添柴"
			pos=approach()
			note("守火 %d 分" % span)
			pass_day(span,"watch")
			return "守火 %d 分  ·  保暖 %+.1f  ·  体力 %d" % [span,warmth-before,roundi(stamina)]
		"pad":
			if padded or pile.y<1: return "加铺需要 1 草"
			pile.y-=1
			padded=true
			note("加铺床垫")
			pass_day(cfg.bed_minutes)
			return "厚垫已铺  ·  每小时少散热 %.1f" % cfg.ground_loss
		"shield":
			if shielded or wind()<=0: return ""
			if (cfg.baffle_cost-pile).max(Vector3i.ZERO)!=Vector3i.ZERO: return "缺少挡风材料"
			pile-=cfg.baffle_cost
			shielded=true
			note("加固迎风侧")
			pass_day(cfg.baffle_minutes,"work")
			return "挡风侧已加固  ·  入口散热降低"
		"dry","bask":
			var span:int=cfg.dry_minutes if action=="dry" else cfg.bask_minutes
			if flame()<span: return "先添柴，火还不够久"
			pos=approach()
			note("烘干衣物" if action=="dry" else "火边取暖")
			pass_day(span,action)
			if stage<5: return "保暖 %+.1f  ·  衣湿 %d%%" % [warmth-before,roundi(wet*100)]
			return "保暖 %+.1f  ·  衣湿 %d%%  ·  铺位 %.1f°C" % [warmth-before,roundi(wet*100),bed_c()]
		"clear":
			if blocked:
				blocked=false
				note("清理通风口")
				pass_day(cfg.clear_minutes)
				return "通风口已疏通"
		"bed":
			pos=approach()
			phase=Phase.BED
			forecast=forecast_cold()
			pad_before=""
			pad_option=not padded and pile.y>0 and not blocked and minute+cfg.bed_minutes<cfg.dawn
			if pad_option:
				var trial=pad_trial()
				pad_option=trial.phase==Phase.FIELD and not trial.blocked
				if pad_option: pad_forecast=trial.forecast_cold()
	return ""

# Rehearse the real action on independent state, including time spent by the fire.
# Never mutate the player's clock, inventory, history, heat or pending events.
func pad_trial():
	var trial=get_script().new(deep)
	for key in ["site","stage","facing","pos","pile","pack","minute","wet","warmth","stamina",
			"shielded","fire_end","hot_until","heat","next_wake","vent_due","blocked","asleep"]:
		trial.set(key,get(key))
	trial.stock=stock.duplicate()
	trial.trail_fires=trail_fires.duplicate()
	trial.prepare("pad")
	return trial

static func cold_text(at:int) -> String:
	return "预计不会冷醒" if at<0 else "约 "+clock(at)+" 冷醒"

func pad_from_bed():
	if phase!=Phase.BED or not pad_option or padded or blocked or pile.y<1: return
	var old:=cold_text(forecast)
	phase=Phase.FIELD
	prepare("pad")
	if phase!=Phase.FIELD: return
	prepare("bed")
	pad_before=old

func exposure() -> float:
	return (1.0 + entrance_axis().dot(cfg.wind_from)) / 2.0

func heat_text() -> String:
	if flame(): return ("门火间接增温" if site==1 else "开口借热")+"至 "+clock(fire_end)
	return ("余烬尚温" if power(minute)>0 else "门火已灭") if fire_end else "门外未点火"

# Same minute integration as sleep. Assume no future interventions or new events.
func forecast_cold() -> int:
	var reserve:=warmth
	var stored:=heat
	var loss:float=facts().rate+heat
	if reserve<=cfg.wake_at and loss>=stored and minute>=next_wake: return minute
	for at in range(minute,cfg.dawn-1):
		reserve=clampf(reserve-(loss-stored)/60.0,0,100)
		stored=next_heat(stored,at)
		if reserve<=cfg.wake_at and at+1>=next_wake: return at+1
	return -1

func facts() -> Dictionary:
	var terms := {"基础散热":float(cfg.loss[site]), "薄垫":0.0 if padded else cfg.ground_loss,
		"湿衣":wet * cfg.wet_loss, "入口受风":wind() * cfg.wind_loss,
		"积雪":cfg.vent_penalty if blocked else 0.0}
	var rate := 0.0
	var reason := ""
	var biggest := 0.0
	for key in terms:
		rate += terms[key]
		if key != "基础散热" and terms[key] > biggest:
			biggest = terms[key]
			reason = key
	var gain:float = heat
	return {"minute":minute, "warmth":warmth, "rate":rate-gain, "cause":reason,
		"heat":heat_text(), "terms":terms, "fire":gain}

func approach() -> Vector2:
	return cfg.camps[site] + entrance_axis() * (cfg.clearance[site]+0.22)

func sleep():
	if phase!=Phase.BED: return
	if not asleep:
		asleep=minute
		first_bedding=pile.y
		first_padded=padded
		first_pad_option=pad_option
		first_pad_forecast=pad_forecast
		night_curve.append(warmth)
		low=warmth
		low_time=minute
		lowest_facts=facts()
		note("入睡")
	else: note("回铺入睡")
	if blocked:
		wake("风雪压住通风口")
		return
	if warmth<=cfg.critical:
		wake("极冷 · 先回暖再睡")
		return
	phase=Phase.SLEEP

func get_up():
	if phase not in [Phase.WAKE,Phase.SLEEP,Phase.BED]: return
	trips+=1
	phase=Phase.FIELD
	pos=approach()
	note("起身照料营地")
	rescue_until=0

func note(what:String, at:int = -1):
	events.append(clock(minute if at < 0 else at) + "  " + what)

func wake(why:String):
	phase = Phase.WAKE
	wake_reason = why
	note(why)
	if why.begins_with("极冷") and cold_pending: return
	if why.begins_with("极冷"): cold_pending=true
	if why != "风雪压住通风口":
		next_wake=minute+cfg.wake_interval
		wakes += 1
		if first_cold.is_empty():
			first_cold = facts()
			if fire_end and minute>=fire_end+cfg.ember_minutes:
				cold_fire_out=fire_end+cfg.ember_minutes

func finish_night():
	if warmth<=cfg.critical: end("严重失温")
	elif not rest_minutes: end("彻夜未眠")
	elif wakes>0 or low<cfg.wake_at: end("寒冷生还")
	else: end("安稳过夜")

func advance(amount:int):
	for tick in amount:
		if phase!=Phase.SLEEP: return
		last_facts=facts()
		var no_fire:=maxf(0,warmth-(last_facts.rate+heat)/60.0)
		warmth=clampf(warmth-last_facts.rate/60.0,0,100)
		saved_heat+=warmth-no_fire
		if flame(): heated_minutes+=1
		var had_event:=vent_due
		tick_clock()
		rest_minutes+=1
		stamina=minf(100,stamina+cfg.sleep_recovery)
		track_low(last_facts)
		if warmth>cfg.critical+cfg.wake_recovery:
			rescue_until=0
			cold_pending=false
		if minute>=cfg.dawn:
			finish_night()
		elif warmth<=cfg.critical and rescue_until==0:
			wake("极冷 · 需要立即回暖")
		elif warmth<=cfg.critical and minute>=rescue_until:
			end("严重失温")
		elif not had_event and vent_due:
			wake("风雪压住通风口")
		elif warmth<=cfg.wake_at and minute>=next_wake:
			wake("冷醒")

func respond(action:String):
	if phase!=Phase.WAKE: return
	if action=="up":
		get_up()
		return
	var cost:=0
	match action:
		"wood":
			if not fire_end or pile.x<1: return
			get_up()
			kindle()
			if phase==Phase.FIELD:
				prepare("bask")
				if phase==Phase.FIELD:
					prepare("bed")
					if phase==Phase.BED: sleep()
			return
		"clear":
			if not blocked: return
			blocked=false
			cost=cfg.clear_minutes
			note("清理通风口")
		"warm":
			if stamina<cfg.activity_cost: return
			cost=cfg.exercise_minutes
			stamina-=cfg.activity_cost
			warmth=minf(100,warmth+cfg.exercise_gain/(1+efforts*cfg.gain_decay))
			efforts+=1
			note("起身活动")
		"rest": note("继续睡")
		_: return
	next_wake=minute+cfg.wake_interval
	for i in cost:
		tick_clock()
		if minute>=cfg.dawn:
			finish_night()
			return
	if blocked and action!="rest":
		wake("风雪压住通风口")
		return
	if warmth<=cfg.critical:
		if action=="rest": rescue_until=minute+cfg.rescue_minutes
		else:
			wake("极冷 · 先回暖再睡")
			return
	phase=Phase.SLEEP

func end(outcome:String):
	result = outcome
	phase = Phase.REPORT
	note(outcome)

func report_facts() -> Dictionary:
	if not first_cold.is_empty(): return first_cold
	return last_facts if lowest_facts.is_empty() else lowest_facts

func cold_summary() -> String:
	if first_cold.is_empty(): return ""
	var at:int=first_cold.minute
	var text:=clock(at)+"  首次冷醒"
	if cold_fire_out>=0:
		var gap:=at-cold_fire_out
		text+="  ·  "+clock(cold_fire_out)+" 余烬熄灭，已过 %d 时 %02d 分" % [gap/60,gap%60]
	else: text+="  ·  "+first_cold.heat
	return text

func advice() -> String:
	if not asleep:
		if result=="严重失温": return "在外面耗尽了保暖。选址后就能生火，不必等完工。"
		return "守火撑到了天亮。下次留些时间睡一觉，恢复体力。" if watch_time else "熬到了天亮。进铺位睡一觉能恢复更多体力。"
	if result=="安稳过夜":
		if vent_due and not blocked and asleep<cfg.snow_event: return "积雪堵住了通风口。疏通后睡到天亮，没有冷醒。"
		if padded: return "厚垫隔开了地面冷气，这一夜没有冷醒。"
		if is_zero_approx(wind()): return "入口背风，这一夜没有冷醒。"
		return "这一夜没有冷醒。下次可以试试少跑一趟。"
	var f := report_facts()
	match f.get("cause",""):
		"夜间外出": return "夜里在外面降温很快。先在门边备好柴。"
		"湿衣": return "湿衣增加了散热。下次在门外烘干再睡。"
		"薄垫":
			if first_bedding>0:
				var hint:="入睡时有 %d 份垫料。" % first_bedding
				if first_pad_option: return hint+"睡前加铺 %d 分，%s。" % [cfg.bed_minutes,cold_text(first_pad_forecast)]
				return hint+"下次试试在入睡前加铺。"
			return "入睡时没有多余垫料。下次留一捆草加铺。"
		"入口受风": return "入口吃风。下次把开口转向下风侧。"
		"积雪": return "积雪压住了通风口。下次醒来先清理。"
	return "整夜没有冷醒，试试少跑一趟。" if wakes==0 else "下次多备些柴，门火转弱时可以起身续火。"
