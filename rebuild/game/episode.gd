extends RefCounted
## [GAME] Authoritative simulation. No camera, wall clock or UI dependencies.
const Tx=preload("res://thermal_text.gd")
const cfg = preload("res://balance.tres")
const SitePlan=preload("res://siting.gd")
const LOCATIONS = ["林边","坡脚","林间","根盘"]
const KINDS = ["雪沟","高床雪洞","单坡棚","倒木棚"]
const NAMES = KINDS

const MATERIAL = ["干柴", "垫料", "桦皮"]
const STEPS = [["开挖沟槽", "垒起雪墙", "铺设枝床", "架设顶梁", "覆雪封顶"],
	["掏出入口", "挖冷气槽", "抬高睡台", "留出通风孔", "加固雪顶"],
	["立柱绑脊","架起斜梁","铺床覆枝","编织侧墙","封严檐口"],
	["清理根窝","倚木架梁","铺床盖枝","填补风缝","堆雪封边"]]
enum Phase { FIELD, PREVIEW, BED, SLEEP, WAKE, REPORT }
var phase := Phase.FIELD
var pos: Vector2 = cfg.spawn
var minute: int = cfg.start
var fraction := 0.0
var stock: Array[int] = []
var probes := {}
var pack := Vector3i.ZERO
var pile := Vector3i.ZERO
# site indexes the construction recipe. The two camp flags are suggestions only.
var site := -1
var anchor:=Vector2.INF
var samples: Array[Vector2]=[]
var reflector:=false
var support:=Vector2.INF
var footing:=0.0
var wall_minutes_hot:=0
var layout_error:=""
var fire_space:=true
var fire_side:=1.0

func center() -> Vector2:
	return anchor if anchor.is_finite() else region_data.camps[site]

func measured(p:Vector2) -> bool:
	for sample in samples:
		if sample.distance_to(p)<=cfg.probe_reach: return true
	return false

func thinnest() -> float:
	var half:Vector2=cfg.footprint[site]
	var axis:=entrance_axis()
	var minimum:=depth(center())
	for side in [-1,0,1]:
		for along in [-1,0,1]:
			minimum=minf(minimum,depth(center()+axis*half.y*along+axis.orthogonal()*half.x*side))
	return minimum

func dig() -> float:
	if site>=2 or site<0: return 0
	return clampf(thinnest()-cfg.floor_margin,0,cfg.pit_max if site==1 else cfg.trench_max)

func cost_at(index:int) -> Vector3i:
	if index==stage and work_span>0: return Vector3i.ZERO
	if site==2 and index==0 and support.is_finite(): return Vector3i.ZERO
	return cfg.costs[site][index]

func set_layout(p:Vector2,kind:int):
	if phase!=Phase.PREVIEW: return
	site=kind
	anchor=pos+(p-pos).limit_length(cfg.layout_radius)
	if site==3:
		var idx:=SitePlan.nearest_log(self,anchor)
		if idx>=0 and pos.distance_to(region_data.log_sites[idx])<=cfg.layout_radius:
			anchor=region_data.log_sites[idx]
			facing=region_data.log_faces[idx]
	support=SitePlan.supports(self) if site==2 else Vector2.INF
	layout_error=SitePlan.inspect(self)
	for side in [1.0,-1.0,2.0,-2.0,0.0]:
		fire_side=side
		fire_space=SitePlan.clear(self,hearth(),cfg.fire_margin)
		if fire_space: break
	footing=dig() if measured(anchor) else 0.0
	grid_site=-2

func turn():
	if site!=3: facing=(facing+1)%4
	set_layout(anchor,site)

func layout(kind:int=0):
	if site>=0 or phase!=Phase.FIELD: return
	phase=Phase.PREVIEW
	set_layout(pos,kind)

func wall_position() -> Vector2:
	return hearth()+entrance_axis()*cfg.wall_gap

func bonus_wall() -> bool:
	return site>=2 and reflector

# Presentation only. Use the wood swing for raising posts and beams.
func timber_step(index:int) -> bool:
	return (site==0 and index==3) or (site==2 and index in [0,1,3]) or (site==3 and index==1)

func step_name() -> String:
	if site==2 and stage==0 and support.is_finite(): return "借树绑脊"
	return STEPS[site][stage]

var stage := 0
# A started step owns its materials and duration until it is finished.
var work_span := 0
var work_done := 0
var work_part := 0.0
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
var raised:=false
var lift_option:=false
var lift_forecast:=-1
var packed_minutes:=0
var ray_key:=[]
var ray_factor:=0.0
var heat:float:
	get: return target_heat(minute) if stage==5 else 0.0
var hot_until := 0
# One early decision per fuel load. It must not move the cold-wake clock.
var fire_stir:=false
var stoke_forecast:=-1
var tended_end:=0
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
# [GAME] Index zero is departure. Each following entry closes one elapsed minute.
# Keep the sleep score (low) independent of these full-trip observations.
var journey:=PackedVector2Array()
var activities:=PackedStringArray()
var event_minutes:=PackedInt32Array()
var coldest:=0
var wettest:=0
var recording:=true

func observe(activity:String):
	if not recording: return
	var idx:=journey.size()
	journey.append(Vector2(warmth,wet))
	activities.append(activity)
	if journey[idx].x<journey[coldest].x: coldest=idx
	if journey[idx].y>journey[wettest].y: wettest=idx

var trips := 0
var cold_pending := false
var rest_minutes := 0
var walked := 0.0

var deep := false
var boundary:Vector2
var discovered := {}
var trail_grid := AStarGrid2D.new()
var grid_site := -2
# [GAME] 1.0 Weather template (0=blizzard baseline, 1=clear frigid, 2=shifting wind),
# reproducible seed, active wind origin, and Day-2 storm reinforcement state.
var weather_id := 0
const Basin = preload("res://basin.gd")
var basin
var region_data
var seed_val:int = cfg.map_seed
var wind_origin:Vector2 = cfg.wind_from
var wind_after:Vector2 = cfg.wind_from
var wind_shifted := false
var day_num := 1

static func wind_label_dir(w:Vector2) -> String:
	if w.x < -0.5: return "西风"
	if w.x > 0.5: return "东风"
	if w.y < -0.5: return "北风"
	return "南风"

static func wind_arrow_text(w:Vector2) -> String:
	if w.x < -0.5: return "西风 →"
	if w.x > 0.5: return "东风 ←"
	if w.y < -0.5: return "北风 ↓"
	return "南风 ↑"

func active_wind(at:int = -1) -> Vector2:
	var t:int = minute if at < 0 else at
	if weather_id == 2 and t >= cfg.wind_shift_minute:
		return wind_after
	return wind_origin

func wind_scale() -> float:
	var base:float = cfg.weather_wind[weather_id]
	return base * (cfg.day2_wind_boost if day_num >= 2 else 1.0)

func cold_extra() -> float:
	var base:float = cfg.weather_cold[weather_id]
	return base + (cfg.day2_cold_bonus if day_num >= 2 else 0.0)

func has_vent_clog() -> bool:
	return bool(cfg.weather_clog[weather_id])

func weather_name() -> String:
	return cfg.weather_names[weather_id]

func weather_brief() -> String:
	if weather_id == 2:
		return "%s · %s→%s (%s)" % [weather_name(), wind_label_dir(wind_origin), wind_label_dir(wind_after), clock(cfg.wind_shift_minute)]
	return "%s · %s" % [weather_name(), wind_label_dir(wind_origin)]

func wind_brief() -> String:
	var cur := wind_arrow_text(active_wind())
	if weather_id == 2 and not wind_shifted:
		return cur + " (" + clock(cfg.wind_shift_minute) + "转" + wind_label_dir(wind_after) + ")"
	return cur

func _init(far:=false, weather:=0, map_seed_in:=-1, wind_dir_in:=Vector2.ZERO,shared_basin=null):
	deep=far
	weather_id=clampi(weather,0,cfg.weather_names.size()-1)
	seed_val=cfg.map_seed if map_seed_in<0 else map_seed_in
	basin=Basin.new(seed_val) if shared_basin==null else shared_basin
	region_data=basin.data
	wind_origin=cfg.wind_from if wind_dir_in==Vector2.ZERO else wind_dir_in.normalized()
	# Shifting wind rotates 90 degrees clockwise (e.g. West -> North).
	wind_after=Vector2(-wind_origin.y, wind_origin.x).normalized()
	observe("出发")
	boundary=cfg.valley_sizes[int(deep)]
	if deep: pos=cfg.pass_spawn
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	for i in region_data.resources.size():
		var point:Array=region_data.resources[i]
		var count:int=cfg.sparse_stock.get(i,point[2]) if deep else point[2]
		if seed_val != cfg.map_seed and count > 2 and i not in region_data.snags:
			count = maxi(2, count + rng.randi_range(-1, 1))
		stock.append(count if in_bounds(point[0]) else 0)

func start_day2():
	# [GAME] Day-2 Storm Reinforcement Mode: preserve built camp, pile, pack, felled snags & depleted stock.
	surface_history.sync(self)
	var prev_wind:Vector2 = active_wind()
	day_num = 2
	weather_id = 2
	wind_origin = prev_wind
	wind_after = Vector2(-wind_origin.y, wind_origin.x).normalized()
	wind_shifted = false
	breeze.clear()
	phase = Phase.FIELD
	minute = cfg.start
	fraction = 0.0
	pos = approach() if site >= 0 else (cfg.pass_spawn if deep else cfg.spawn)
	warmth = maxf(cfg.day2_min_warmth, warmth)
	stamina = maxf(cfg.day2_min_stamina, stamina)
	wet = 0.0
	fire_end = 0
	hot_until = 0
	fire_stir=false
	tended_end=0
	surface_history.last=Vector2.INF
	surface_history.fires.clear()
	trail_lit.clear()
	trail_fires.clear()
	trail_hot_until.clear()
	asleep = 0
	low = warmth
	low_time = minute
	wakes = 0
	efforts = 0
	trips = 0
	rest_minutes = 0
	watch_time = 0
	wall_minutes_hot = 0
	heated_minutes = 0
	saved_heat = 0.0
	warmed_outside = 0.0
	blocked = false
	vent_due = false
	wake_reason = ""
	first_cold = {}
	last_facts = {}
	lowest_facts = {}
	result = ""
	next_wake = 0
	rescue_until = 0
	cold_pending = false
	cold_fire_out = -1
	pad_before = ""
	events.clear()
	event_minutes.clear()
	journey.clear()
	activities.clear()
	coldest = 0
	wettest = 0
	observe("次日晨起")
	note("第 2 日 · 留守旧营迎转向暴风雪")

# [GAME] Share a deterministic stand layout between rendering, wind and routes.
func stands() -> Array[Vector2]:
	var outer_firs:Array[Vector2]=basin.firs
	if outer_firs.is_empty():
		var rng:=RandomNumberGenerator.new()
		rng.seed=seed_val
		var span:Vector2=cfg.valley_sizes.back()
		for i in cfg.wood_lots:
			var center:=Vector2(rng.randf_range(-span.x,span.x),rng.randf_range(-span.y,span.y))
			for j in 5:
				var p:=center+Vector2.from_angle(rng.randf()*TAU)*rng.randf()*cfg.wood_spread
				if p.abs().x<cfg.fringe_half_extent.x and p.abs().y<cfg.fringe_half_extent.y: continue
				var clear:=true
				for item in region_data.resources:
					if p.distance_to(item[0])<cfg.discovery_radius: clear=false
				if clear:
					for center_pt in basin.pockets:
						if p.distance_to(center_pt)<cfg.bank_radius.x: clear=false
				if clear: outer_firs.append(p)
		# These used to be separate visual-only trees. Keep an open approach to
		# the starting glade and the pass, then index every actual trunk once.
		for attempt in cfg.fringe_attempts:
			var p:=Vector2(rng.randf_range(-1,1),rng.randf_range(-1,1))*cfg.fringe_half_extent
			var q:Vector2=(p-basin.shift).abs()
			if q.x<cfg.glade_extent.x and q.y<cfg.glade_extent.y: continue
			if absf(p.x)<cfg.discovery_radius and p.y>0 and p.y<cfg.pass_spawn.y+cfg.layout_radius: continue
			var clear:=true
			for item in region_data.resources:
				if p.distance_to(item[0])<cfg.discovery_radius:
					clear=false
					break
			if not clear: continue
			for center in region_data.log_sites:
				if p.distance_to(center)<cfg.layout_radius: clear=false
			for center in region_data.rocks:
				if p.distance_to(center)<cfg.crag_clearance: clear=false
			if clear: outer_firs.append(p)
		for tree in outer_firs:
			var cell:=Vector2i((tree/basin.bin_width).floor())
			if not basin.bins.has(cell): basin.bins[cell]=[]
			basin.bins[cell].append(tree)
	return outer_firs

func nearby_stands(p:Vector2) -> Array:
	if basin.bins.is_empty(): stands()
	var cell:=Vector2i((p/basin.bin_width).floor())
	var result:=[]
	for y in range(-1,2):
		for x in range(-1,2):
			var bucket:Vector2i=cell+Vector2i(x,y)
			if basin.bins.has(bucket): result.append_array(basin.bins[bucket])
	return result

func local_extent() -> Vector2:
	return cfg.inner_sizes[int(deep)]

func outside_core(p:Vector2) -> bool:
	return p.abs().x>local_extent().x or p.abs().y>local_extent().y

func in_bounds(p:Vector2) -> bool:
	return absf(p.x)<=boundary.x and absf(p.y)<=boundary.y

func survived() -> bool:
	return phase==Phase.REPORT and minute==cfg.dawn and warmth>cfg.critical

func discover() -> String:
	for i in region_data.groves:
		if not discovered.has(i) and in_bounds(region_data.resources[i][0]) and pos.distance_to(region_data.resources[i][0])<=cfg.discovery_radius:
			discovered[i]=minute
			note("发现"+region_data.groves[i])
			return region_data.groves[i]+"  ·  每次可取 "+str(cfg.rich_yields[i])+MATERIAL[region_data.resources[i][1]]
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
	for rock in region_data.rocks: _block(rock,cfg.crag_clearance)
	for tree in stands(): _block(tree,cfg.tree_clearance)
	for tree in region_data.forest: _block(tree,cfg.tree_clearance)
	if site>=0: _block(center(),cfg.clearance[site]+cfg.route_cell*0.3)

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
		var normal:Vector2=center().direction_to(destination)
		goal=Vector2i((center()/cfg.route_cell).round())+Vector2i(normal.round())*ceili(cfg.clearance[site]/cfg.route_cell+0.3)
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

# Resolve a finger-sized tap on a trunk or rock to the nearest traversable
# cell. Named landmarks still use their exact, deterministic approach.
func trail_landing(p:Vector2) -> Vector2:
	_prepare_grid()
	var cell:=Vector2i((p/cfg.route_cell).round())
	if not trail_grid.is_in_boundsv(cell): return p
	if not trail_grid.is_point_solid(cell): return p
	var reach:=ceili((cfg.clearance.max()+cfg.route_cell)/cfg.route_cell)
	var nearest:=p
	var best:=INF
	for i in range(-reach,reach+1):
		for j in range(-reach,reach+1):
			var next:=cell+Vector2i(i,j)
			if not trail_grid.is_in_boundsv(next) or trail_grid.is_point_solid(next): continue
			var ground:Vector2=Vector2(next)*cfg.route_cell
			var cost:=p.distance_squared_to(ground)
			if cost<best:
				best=cost
				nearest=ground
	return nearest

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
	# Match move(): unfinished walking minutes carry across stops.
	return floori(fraction+path_cost(path,origin))


static func clock(value:int) -> String:
	return "%02d:%02d" % [floori(value / 60.0) % 24, value % 60]

static func items(count:Vector3i) -> String:
	var names := PackedStringArray()
	for i in 3:
		if count[i] > 0:
			names.append("%d%s" % [count[i], MATERIAL[i]])
	return "  ".join(names)

func elevation(p:Vector2) -> float:
	# Analytic ridge and drift surface shared by survey and mesh sampling.
	var q:Vector2=p-basin.shift
	q.x*=basin.mirror
	var ridge := 1.5 * exp(-pow((q.x - 7.0) / 5.2, 2) - pow((q.y + 5.3) / 3.6, 2))
	var lip:Vector4=cfg.snow_lip
	var d:=p-Vector2(region_data.camps[1])
	if absf(d.x)<lip.y and d.y<0:
		var u:=d.x/lip.y
		var w:=(d.y+lip.x-lip.z*u*u)/lip.z
		ridge+=lip.w*pow(maxf(0,1-u*u-w*w),2)
	var shape:Vector3=cfg.ridge_profile
	var freq:Vector3=cfg.ridge_frequency
	var hills:=smoothstep(cfg.relief_start,cfg.relief_end,p.length())*(shape.x+shape.y*sin(p.x*freq.x)+shape.z*sin(p.y*freq.y+freq.z*p.x))
	var outer:Vector3=cfg.highlands
	var phases:Vector3=basin.phases
	var uplift:=outer.y*(sin(p.x*outer.z+phases.x)*cos(p.y*outer.z+phases.y)+0.5*sin((p.y-p.x)*outer.z+phases.z))
	if seed_val!=cfg.map_seed:
		var spine:Vector3=cfg.wild_ridge
		uplift+=spine.x*sin(p.x*spine.y+p.y*spine.z+phases.y)
	hills=lerpf(hills,shape.x+uplift+hills*0.15,smoothstep(cfg.relief_end,outer.x,p.length()))
	return drift(p) + ridge + hills + 0.19 * sin(q.x * 0.49) * cos(q.y * 0.51) + 0.045 * sin(q.y * 1.8 + q.x)

func drift(p:Vector2) -> float:
	for bank in region_data.drifts:
		var r2:float=p.distance_squared_to(Vector2(bank.x,bank.y))/(bank.z*bank.z)
		if r2<1.0: return bank.w*(1.0-r2)*(1.0-r2)
	return 0.0

func depth(p:Vector2) -> float:
	return drift(p) + cfg.base_depth + cfg.drift_depth * exp(-p.distance_squared_to(region_data.camps[1]) / cfg.drift_extent_squared) + cfg.depth_variation * cos(p.y-basin.shift.y)

func slope(p:Vector2) -> float:
	var x := elevation(p + Vector2(0.1,0)) - elevation(p - Vector2(0.1,0))
	var z := elevation(p + Vector2(0,0.1)) - elevation(p - Vector2(0,0.1))
	return rad_to_deg(atan(Vector2(x,z).length() / 0.2))

func nearby() -> int:
	if site>=0: return site if pos.distance_to(center())<=cfg.camp_reach[site] else -1
	for i in 2:
		var reach:float = cfg.camp_reach[i] if site==i else cfg.range_m
		if pos.distance_to(region_data.camps[i]) <= reach:
			return i
	return -1

func resource() -> int:
	var best := -1
	var dist:float = cfg.range_m
	for i in stock.size():
		var d := pos.distance_to(region_data.resources[i][0])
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

func shadow(p:Vector2, obstacle:Vector2, shape:Vector3, wdir:=Vector2.ZERO) -> float:
	var wf:Vector2=active_wind() if wdir==Vector2.ZERO else wdir
	var delta:=obstacle-p
	var along:=delta.dot(wf)
	if along<=0 or along>=shape.x: return 0
	return shape.z*(1.0-along/shape.x)*(1.0-smoothstep(0.0,shape.y,absf(delta.cross(wf))))

# Shared by the walker and the forest. Sample only fixed obstacles here:
# a moving crown must never feed back into the wind acting on its own root.
func terrain_cover(p:Vector2,wf:Vector2) -> Vector2:
	var rise:=0.0
	var height:=elevation(p)
	for i in range(1,cfg.slope_samples+1):
		var d:float=i*cfg.slope_stride
		rise=maxf(rise,(elevation(p+wf*d)-height)/(1.0+d))
	var stone:=0.0
	for rock in region_data.rocks:
		stone=maxf(stone,shadow(p,rock,cfg.rock_shadow,wf))
	return Vector2(minf(1,rise*cfg.slope_shelter),stone)

func shelter_at(p:Vector2, at:int = -1) -> Dictionary:
	var wf:Vector2=active_wind(at)
	var key:=Vector4(p.x,p.y,wf.x,wf.y)
	if breeze.has(key): return breeze[key]
	var terrain:=terrain_cover(p,wf)
	var cover:={"雪坡":terrain.x,"林木":0.0,"岩堆":terrain.y,"枯树":0.0}
	for tree in region_data.forest:
		cover["林木"]=maxf(cover["林木"],shadow(p,tree,cfg.fir_shadow,wf))
	for tree in nearby_stands(p):
		if tree.distance_squared_to(p)<cfg.fir_shadow.length_squared():
			cover["林木"]=maxf(cover["林木"],shadow(p,tree,cfg.fir_shadow,wf))
	for i in region_data.log_sites.size():
		var root_plate:Vector2=region_data.log_sites[i]-Vector2.DOWN.rotated(-region_data.log_faces[i]*PI/2)*2.5
		cover["根盘"]=maxf(cover.get("根盘",0.0),shadow(p,root_plate,cfg.root_shadow,wf))
	for i in stock.size():
		var item:Array=region_data.resources[i]
		if item[1]==2 and in_bounds(item[0]) and not (deep and cfg.sparse_stock.get(i,-1)==0):
			cover["林木"]=maxf(cover["林木"],shadow(p,item[0],cfg.birch_shadow,wf))
		elif standing(i):
			cover["枯树"]=maxf(cover["枯树"],shadow(p,item[0],cfg.snag_shadow,wf))
	var strongest:=0.0
	var source:="开阔"
	var strength:=1.0
	for k in cover:
		strength*=1.0-cover[k]
		if cover[k]>strongest:
			source=k
			strongest=cover[k]
	var result_at:={"wind":maxf(cfg.min_wind,strength),"source":source}
	if breeze.size()>64: breeze.clear()
	breeze[key]=result_at
	return result_at

func local_wind(p:Vector2, at:int = -1) -> float:
	return shelter_at(p, at).wind

func wind_label(p:Vector2) -> String:
	var cut:=roundi(100*(1-local_wind(p)))
	return "%s挡风 %d%%" % [shelter_at(p).source,cut] if cut else "迎风开阔"

func wind(at:int = -1) -> float:
	var cut:=smoothstep(cfg.trench_min,cfg.trench_max,footing) if site==0 else 0.0
	var screen:float=cfg.wall_wind_factor if reflector else 1.0
	return exposure(at)*local_wind(center(),at)*wind_scale()*screen*(1.0-cut*cfg.wind_floor_gain)*(cfg.baffle_factor if shielded else 1.0)

# Fronts advance only on the simulation clock. The night forecast uses exactly this curve.
static func front(at:int) -> float:
	for event in cfg.fronts:
		if at>=event.x and at<event.z:
			return event.w*(smoothstep(event.x,event.y,at) if at<event.y else 1.0-smoothstep(event.y,event.z,at))
	return 0.0

func gust_at(p:Vector2,at:int) -> float:
	return local_wind(p,at)*wind_scale()*(1.0+front(at))

func fire_wind(at:int = -1) -> float:
	var wall:=0.0
	if stage>=cfg.wall_stage or phase==Phase.PREVIEW:
		wall=maxf(0,1-2*exposure(at))*cfg.wall_shelter
	return local_wind(hearth(),at)*wind_scale()*(cfg.wall_wind_factor if reflector else 1.0)*(1.0-wall)*(cfg.baffle_factor if shielded else 1.0)

func burn_span() -> int:
	return roundi((cfg.extra_log if fire_end else cfg.fire_minutes)*(1.0-fire_wind()*cfg.fuel_wind_cost))

# Model +Z is the doorway. Use the same quarter turn for the preview, fire and wind.
func entrance_axis() -> Vector2:
	return Vector2.DOWN.rotated(-facing * PI / 2)

func hearth() -> Vector2:
	var axis := entrance_axis()
	return center()+axis*cfg.fire_distance[site]+axis.rotated(PI/2)*cfg.fire_offset*fire_side

func near_fire() -> bool:
	return site >= 0 and pos.distance_to(hearth()) <= cfg.fire_reach

func at_camp() -> bool:
	return site >= 0 and (nearby()==site or near_fire())

func state_name() -> String:
	if warmth <= cfg.critical: return "极冷"
	if warmth <= cfg.wake_at: return "寒冷"
	if warmth < cfg.cool_at: return "微冷"
	return "舒适" if warmth < cfg.comfortable_at else "温暖"

# [GAME] Decay starts before each named phase. The transition spans twice
# the original plateau length, keeping roughly the same heat per load.
static func burn_curve(remaining:int,hot_left:int) -> float:
	if remaining<=0:
		return cfg.ember_power*(1.0-smoothstep(0.0,cfg.ember_minutes,-remaining))
	var blaze:=smoothstep(-cfg.blaze_minutes,cfg.blaze_minutes,hot_left)
	var fading:=smoothstep(0.0,2*cfg.low_fire_minutes,remaining)
	return lerpf(cfg.ember_power,lerpf(1.0,cfg.blaze_power,blaze),fading)

func power(at:int) -> float:
	if not fire_end or at>=fire_end+cfg.ember_minutes: return 0.0
	return burn_curve(fire_end-at,hot_until-at)*maxf(0.0,1.0-fire_wind(at)*cfg.heat_wind_cost)

func refuel_at(end:int) -> int:
	return end-cfg.low_fire_minutes

func refuel_locked(end:int) -> bool:
	return minute<refuel_at(end)

func fire_pause_at() -> int:
	# Do not interrupt a warm night or a bed that cannot see the fire.
	if fire_end==tended_end or not flame() or not fire_space or pile.x<1 or blocked: return -1
	var at:=maxi(cfg.sunset,refuel_at(fire_end))
	if at<=minute or at>=fire_end or at+cfg.ignition_minutes>=cfg.dawn: return -1
	if forecast<=at or view_factor()<=0: return -1
	return at

func can_stoke_from_bed() -> bool:
	if not fire_end or not fire_space or blocked or refuel_locked(fire_end): return false
	return minute+cfg.ignition_minutes+(0 if fire_stir else cfg.bask_minutes)<cfg.dawn

func fire_name() -> String:
	if not fire_end: return "未点火"
	if not flame(): return "余烬" if power(minute)>0 else "已熄灭"
	if minute < hot_until and refuel_locked(fire_end): return "旺火"
	return "小火" if flame()<=cfg.low_fire_minutes else "稳燃"

func fuel_cost() -> Vector3i:
	return Vector3i(1,0,0) if fire_end else cfg.fire_cost

# [GAME] Sill and sleeping deck share the floor datum. Digging the whole
# footprint deeper screens wind but cannot raise the bed above its own inlet.
func sill() -> float:
	return cfg.bed_sill[site]+(cfg.bench_rise if raised and site==0 else 0.0)

func bed_wind(at:int) -> float:
	var protection:float=cfg.raised_draft_cut*smoothstep(0.0,cfg.layer_depth,sill())
	return wind(at)*cfg.bed_draft[site]*(1.0-protection)

func pool(at:int) -> float:
	if site>=2: return 0.0
	return (1.0-smoothstep(0.0,cfg.layer_depth,sill()))*(1.0-clampf(bed_wind(at)*(1.0+front(at)),0,1))

func bed_c() -> float:
	return cfg.bed_base_c[site]-cold_extra()*cfg.weather_degrees-pool(minute)*cfg.cold_layer_c

# [GAME] A finite source seen through the door. Cache the static sightline,
# not the weather or the burning state. No rays through a bent snow tunnel.
func view_factor() -> float:
	if not fire_space or site==1 or site<0: return 0.0
	var key:=[site,center(),facing,fire_side,footing,raised,shielded]
	if key==ray_key: return ray_factor
	ray_key=key
	ray_factor=0.0
	var delta:=hearth()-center()
	var axis:=entrance_axis()
	var forward:=delta.dot(axis)
	if forward<=0: return 0.0
	var fraction:float=cfg.footprint[site].y/forward
	var side:=absf(delta.cross(axis))*fraction
	var aperture:float=cfg.opening_half[site]
	var lateral:=1.0-smoothstep(aperture-cfg.radiant_height*0.5,aperture+cfg.radiant_height*0.5,side)
	var deck:float=elevation(center())-footing
	var source:float=elevation(hearth())+cfg.radiant_height-deck
	var receiver:float=sill()+cfg.body_height
	var ray_y:=lerpf(receiver,source,fraction)
	var lintel:float=cfg.opening_height[site]
	var vertical:=smoothstep(-cfg.radiant_height,0.0,ray_y)*(1.0-smoothstep(lintel-cfg.radiant_height*0.5,lintel+cfg.radiant_height*0.5,ray_y))
	for obstacle in SitePlan.obstacles(self,center()):
		if obstacle[2]=="野外火": continue
		var point:Vector2=obstacle[0]-center()
		var t:=point.dot(delta)/delta.length_squared()
		if t<=0.0 or t>=1.0: continue
		var clearance:float=point.distance_to(delta*t)
		lateral*=smoothstep(0.0,obstacle[1],clearance)
	var distance_sq:float=delta.length_squared()+pow(source-receiver,2)
	ray_factor=lateral*vertical*minf(1.0,cfg.radiant_range*cfg.radiant_range/distance_sq)
	if shielded: ray_factor*=cfg.screen_view
	return ray_factor

func target_heat(at:int) -> float:
	var strength:=power(at)
	if strength<=0 or site<0: return 0.0
	var reflected:=0.0
	if bonus_wall() and at<fire_end:
		var align:=entrance_axis().dot((wall_position()-center()).normalized())
		var width:float=minf(1.0,cfg.reflector_half_width/cfg.wall_gap)
		var coverage:float=minf(1.0,cfg.log_pitch*cfg.reflector_courses/cfg.radiant_height)
		reflected=cfg.reflected*maxf(0,align)*width*coverage
	return cfg.fire_gain*strength*view_factor()*(cfg.heat_transfer[site]+reflected)

func tick_clock(activity:String):
	if bonus_wall() and flame() and phase==Phase.SLEEP and heat>0: wall_minutes_hot+=1
	if recording and has_vent_clog():
		var fall:float=cfg.flurry_per_hour+front(minute)*cfg.storm_per_hour
		if minute>=cfg.sunset: fall+=cfg.night_drift_rate
		snowfall=minf(1.0,snowfall+fall*wind_scale()/60.0)
	minute+=1
	if weather_id==2 and minute>=cfg.wind_shift_minute and not wind_shifted:
		wind_shifted=true
		breeze.clear()
		note("风向转为"+wind_label_dir(wind_after))
	observe(activity)
	if phase!=Phase.SLEEP and fire_end and minute==refuel_at(fire_end): note(Tx.t("fading"))
	if minute==fire_end: note("门火转为余烬")
	if fire_end and minute==fire_end+cfg.ember_minutes: note("余烬熄灭")
	if stage==5 and site==1 and has_vent_clog() and minute>=cfg.snow_event and not vent_due:
		blocked=true
		vent_due=true
		note("积雪堵口")

# [GAME] Temporary fires are paid from the backpack. They cannot feed the bed model.
# Snow history belongs to the played run. Forecast copies never edit it.
var surface_history = preload("res://snow_memory.gd").new()
var snowfall := 0.0
var lit_at := 0
var trail_lit := {}
var trail_hot_until := {}
var trail_fires:Dictionary={}

func trail_power(point:Vector2) -> float:
	var remaining:int=trail_fires.get(point,0)-minute
	if remaining<=0: return 0.0
	return burn_curve(remaining,trail_hot_until.get(point,minute)-minute)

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
		if site>=0 and p.distance_to(center())<=cfg.camp_reach[site]: free=false
		for item in region_data.resources:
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
	if near.is_finite() and refuel_locked(trail_fires[near]): return Tx.t("full_fire") % clock(refuel_at(trail_fires[near]))
	var cost:=trail_cost()
	var need:=items((cost-pack).max(Vector3i.ZERO))
	if need: return "背包缺 "+need
	var point:=pit_position()
	if not point.is_finite(): return "离开石堆和营址，换块空地"
	pack-=cost
	var span:int=cfg.extra_log if near.is_finite() else cfg.fire_minutes
	if not near.is_finite(): trail_lit[point]=minute
	trail_hot_until[point]=minute+cfg.blaze_minutes
	trail_fires[point]=maxi(minute,trail_fires.get(point,minute))+roundi(span*(1.0-local_wind(point)*cfg.fuel_wind_cost))
	pass_day(cfg.ignition_minutes,"kindle")
	note("野外添柴" if near.is_finite() else "野外生火")
	return "烧至 %s  ·  只暖火边，不暖铺位" % clock(trail_fires[point])

func outside_rate(action:String="") -> float:
	var rate:float=(cfg.nighttime_loss if minute>=cfg.sunset else cfg.daytime_loss)+cold_extra()
	rate+=wet*cfg.wet_loss+cfg.field_chill*gust_at(pos,minute)+cfg.night_chill*smoothstep(cfg.sunset,cfg.snow_event,minute)
	if action=="walk": rate-=cfg.movement_heat
	if action in ["work","collect"]: rate-=cfg.effort_heat
	if near_fire() and power(minute)>0:
		# Tending fuel gives passive warmth. Only deliberate basking/drying uses full recovery.
		var boost:float=cfg.bask_gain if action in ["bask","dry"] else cfg.fireside_gain
		rate-=(cfg.watch_gain if action=="watch" else boost)*power(minute)
	elif not trail_fires.is_empty():
		var pit:=nearest_fire()
		if pit.is_finite():
			rate-=(cfg.bask_gain if action=="bask" else cfg.fireside_gain)*trail_power(pit)
	return rate

# Forecast paid actions with real minutes on an independent copy, including cooling embers.
func danger_after(cost:int,action:String,route:=PackedVector2Array()) -> bool:
	if warmth<=cfg.critical: return false
	var trial=copy_state()
	if action=="work" and site>=0 and stage<5 and not work_span:
		trial.wet+=cfg.build_wet[site]/5.0
		if site==0 and stage==0: trial.wet+=maxf(0,footing-cfg.dry_wall)*cfg.wet_per_m
	if route.is_empty(): trial.pass_day(cost,action)
	else:
		for goal in route:
			while trial.pos.distance_to(goal)>0.001 and trial.phase==Phase.FIELD:
				var start:Vector2=trial.pos
				trial.move(start.move_toward(goal,cfg.route_cell))
				if trial.warmth<=cfg.critical: return true
				if trial.pos==start: break
	return trial.warmth<=cfg.critical

func track_low(f:Dictionary):
	if warmth < low:
		low=warmth
		low_time=minute
		lowest_facts=f

const FIELD_ACTIONS={"walk":"赶路","work":"施工","dry":"烘衣","collect":"采集","watch":"守火","bask":"火边取暖","kindle":"照料营火"}

func pass_day(cost:int,action:String="",activity:String=""):
	if not activity: activity=FIELD_ACTIONS.get(action,"整理营地")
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
		tick_clock(activity)
		if minute==cfg.nightfall: note("入夜，仍可行动")
		if asleep or minute>=cfg.sunset or warmth<=cfg.wake_at:
			track_low({"minute":minute,"heat":fire_name() if near_fire() else ("野外火" if nearest_fire().is_finite() else "远离火源"),"cause":"夜间外出","rate":rate,"fire":0.0})
		if warmth<=0:
			end("严重失温")
			return
		if minute>=cfg.dawn:
			finish_night()
			return

func site_issue(i:int) -> String:
	if site>=0: return "已在"+KINDS[site]+"扎营"
	if i<0 or not measured(pos): return "先探雪"
	if i==1 and depth(pos)<cfg.high_min_depth: return "试试雪沟"
	return ""

func survey() -> String:
	if phase not in [Phase.FIELD,Phase.PREVIEW]: return ""
	var point:=anchor if phase==Phase.PREVIEW else pos
	var i:=nearby() if phase==Phase.FIELD else -1
	if not measured(point):
		samples.append(point)
		pass_day(cfg.survey_minutes,"","探雪")
	for j in region_data.camps.size():
		if region_data.camps[j].distance_to(point)<=cfg.probe_reach: probes[j]=depth(point)
	if phase==Phase.PREVIEW: set_layout(point,site)
	var suggestion:String=KINDS[i] if i>=0 and site<0 and site_issue(i).is_empty() else "可试摆"
	return "%.2f 米  ·  坡度 %.0f°  ·  %s  ·  %s" % [depth(point),slope(point),wind_label(point),suggestion]

func standing(i:int) -> bool:
	return i in region_data.snags and stock[i]==region_data.resources[i][2]

func chopping(i:int) -> bool:
	return i>=0 and region_data.resources[i][1]==0 and i not in cfg.twigs

func resource_name(i:int) -> String:
	if standing(i): return "枯立木"
	if i in cfg.twigs: return "落枝"
	return ["倒木","草穗","白桦"][region_data.resources[i][1]]

func harvest_time(i:int) -> int:
	if i in region_data.snags: return cfg.fell_minutes if standing(i) else cfg.split_minutes
	return cfg.pick_minutes if i in cfg.twigs else cfg.harvest_minutes

func verb(i:int) -> String:
	if standing(i): return "伐枯树"
	if i in cfg.twigs: return "捡落枝"
	return ["劈倒木","割草穗","取桦皮"][region_data.resources[i][1]]

func space_left() -> int:
	return maxi(0,cfg.capacity-pack.x-pack.y-pack.z)

func harvest_amount(i:int) -> int:
	var kind:int=region_data.resources[i][1]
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
	var kind:int = region_data.resources[i][1]
	var amount:=harvest_amount(i)
	if amount <= 0: return "背包满了，回营地卸料"
	var spent:=harvest_time(i)
	var felled:=standing(i)
	var prior:=local_wind(center()) if site>=0 else 0.0
	stock[i] -= amount
	if felled:
		breeze.clear()
		ray_key.clear()
	pack[kind] += amount
	pass_day(spent,"collect")
	var text:="+%d %s  ·  %d 分" % [amount,MATERIAL[kind],spent]
	if felled:
		note("伐倒枯树")
		text+="  ·  再劈只需 %d 分" % cfg.split_minutes if stock[i] else ""
		if site>=0 and local_wind(center())>prior: text+="  ·  营地风变大了"
	return text

func preview() -> String:
	var i := nearby()
	if phase != Phase.FIELD or site >= 0: return ""
	var reason:=site_issue(i)
	if reason: return reason
	layout(i)
	return ""

func cancel():
	if phase == Phase.PREVIEW:
		phase = Phase.FIELD
		site = -1
		anchor=Vector2.INF
		grid_site=-2
		footing=0
		facing = 0

func unload():
	if phase == Phase.FIELD and site >= 0 and (site == nearby() or near_fire()):
		pile += pack
		pack = Vector3i.ZERO

func confirm() -> bool:
	if phase!=Phase.PREVIEW: return false
	set_layout(anchor,site)
	if layout_error: return false
	if path_to(approach(),cfg.pass_spawn if deep else cfg.spawn).is_empty() or (pos.distance_to(center())>cfg.clearance[site] and path_to(approach()).is_empty()):
		layout_error="入口无可达路线，尝试转向"
		return false
	phase=Phase.FIELD
	pos=approach()
	unload()
	return true

func remaining() -> Vector3i:
	var cost := Vector3i.ZERO
	for i in range(stage,5):
		cost += cost_at(i)
	return cost

func duration(start:int, index:int,energy:float=stamina) -> int:
	if index==stage and work_span>0: return work_span-work_done
	var base:int = cfg.work[site][index]
	if site==0 and index==0: base+=roundi(maxf(0,footing-cfg.dry_wall)*cfg.dig_extra)
	if site==2 and index==0 and support.is_finite(): base=ceili(base*0.5)
	if energy<cfg.tired_at: base=ceili(base*cfg.fatigue_delay)
	var daytime := clampi(cfg.sunset - start, 0, base)
	return daytime + ceili((base - daytime) * cfg.dusk_factor)

# Project fatigue at each new step. The playable run stops at the first
# unfunded step or sunset. Placement still shows the whole job.
func work_plan(limit:=true) -> Dictionary:
	var total:=0
	var energy:=stamina
	var stock_left:=pile+pack
	for i in range(stage,5):
		stock_left-=cost_at(i)
		if limit and stock_left!=stock_left.max(Vector3i.ZERO):
			return {"minutes":total,"goal":"缺"+items((-stock_left).max(Vector3i.ZERO))}
		var span:=duration(minute+total,i,energy)
		total+=span
		energy=maxf(0,energy-cfg.stamina_cost*span)
		if limit and minute<cfg.sunset and (minute+total>cfg.sunset or (minute+total==cfg.sunset and i<4)):
			return {"minutes":cfg.sunset-minute,"goal":"日落停工"}
		if limit and minute+total>=cfg.dawn:
			return {"minutes":cfg.dawn-minute,"goal":"天亮"}
	return {"minutes":total,"goal":"完工"}

func estimate() -> int:
	return work_plan(false).minutes

func step_progress() -> float:
	if site<0 or stage>=5 or (not work_span and not work_part): return 0.0
	var span:=work_span if work_span else duration(minute,stage)
	return (work_done+work_part)/span

func can_excavate() -> bool:
	if site<0 or site>1 or stage>=(2 if site==1 else 1) or nearby()!=site: return false
	return (cost_at(stage)-pile-pack).max(Vector3i.ZERO)==Vector3i.ZERO

func cut_fraction(progress:=0.0)->float:
	if site==0: return 1.0 if stage>0 else progress
	if site!=1: return 0.0
	if stage==0: return cfg.cave_entry_fraction*progress
	return lerpf(cfg.cave_entry_fraction,1.0,progress) if stage==1 else 1.0

func work_block() -> String:
	if phase!=Phase.FIELD or site<0 or nearby()!=site or stage>=5: return "回到工地继续"
	var missing:=items((cost_at(stage)-pile-pack).max(Vector3i.ZERO))
	return "还缺 "+missing+"，工地会保留" if missing else ""

# Called only for paid, whole minutes. The model and simulation advance
# together, so a partially finished roof cannot warm a bed or block a vent.
func work_minute():
	if not work_span:
		unload()
		pile-=cost_at(stage)
		work_span=duration(minute,stage)
		wet+=cfg.build_wet[site]/5.0
		if site==0 and stage==0: wet+=maxf(0,footing-cfg.dry_wall)*cfg.wet_per_m
	pass_day(1,"work",step_name())
	work_done+=1
	if work_done==work_span:
		stage+=1
		work_span=0
		work_done=0
		if stage==5:
			finished=minute
			if phase!=Phase.REPORT: note("营地完工")

# Single-stage entry point for simulation routes and offline comparisons.
func build() -> String:
	var block:=work_block()
	if block: return block
	var spent:=duration(minute,stage)
	var operation:=step_name()
	work_part=0.0
	for i in spent:
		work_minute()
		if phase!=Phase.FIELD: break
	return operation+"  ·  %d 分" % spent

func flame() -> int:
	return maxi(0,fire_end - minute)

func kindle() -> String:
	if phase!=Phase.FIELD: return "先起身到室外"
	if not at_camp(): return trail_action(false)
	if not fire_space: return "门外没有安全火位"
	if refuel_locked(fire_end): return Tx.t("full_fire") % clock(refuel_at(fire_end))
	unload()
	var cost:=fuel_cost()
	var missing:=items((cost-pile).max(Vector3i.ZERO))
	if missing: return "还缺 "+missing
	var was:=flame()
	pile-=cost
	if not was: lit_at=minute
	fire_end=maxi(minute,fire_end)+burn_span()
	hot_until=minute+cfg.blaze_minutes
	pos=approach()
	note(("添柴" if was else "点火")+" · "+str(cost.x)+" 柴")
	pass_day(cfg.ignition_minutes,"kindle")
	if stage<5: return "工地火堆可烧至 "+clock(fire_end)+"  ·  可继续施工"
	return Tx.t("fire_end") % [clock(fire_end),heat_text(),pile.x]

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
		"lift":
			if site!=0 or raised or minute+cfg.bench_minutes>=cfg.dawn: return ""
			pass_day(cfg.bench_minutes,"work",Tx.t("raise"))
			if phase!=Phase.FIELD: return ""
			raised=true
			note(Tx.t("done"))
			return Tx.t("done")
		"pad":
			if padded or pile.y<1: return "加铺需要 1 草"
			pile.y-=1
			padded=true
			packed_minutes=0
			note("加铺床垫")
			pass_day(cfg.bed_minutes,"","加铺床垫")
			return Tx.t("mat")
		"wall":
			if site<2 or reflector or not fire_space: return ""
			if pile.x<cfg.wall_logs: return "反射墙缺少木材"
			if not SitePlan.clear(self,wall_position(),cfg.fire_margin): return "火后空间不足，无法立墙"
			pile.x-=cfg.wall_logs
			pass_day(cfg.wall_minutes,"work","立反射墙")
			reflector=true
			note("火后立反射墙")
			return "已立墙 · 火旺时回热，火灭后只挡风"
		"shield":
			if shielded or wind()<=0: return ""
			if (cfg.baffle_cost-pile).max(Vector3i.ZERO)!=Vector3i.ZERO: return "缺少挡风材料"
			pile-=cfg.baffle_cost
			shielded=true
			note("加固迎风侧")
			pass_day(cfg.baffle_minutes,"work","加固挡风侧")
			return "挡风侧已加固  ·  入口散热降低"
		"dry","bask":
			var span:int=cfg.dry_minutes if action=="dry" else cfg.bask_minutes
			if flame()<span: return "先添柴，火还不够久"
			pos=approach()
			note("开始烘衣" if action=="dry" else "火边取暖")
			pass_day(span,action)
			if action=="dry" and is_zero_approx(wet) and phase!=Phase.REPORT: note("衣物已干")
			return Tx.t("outside") % [warmth-before,roundi(wet*100)]
		"clear":
			if blocked:
				blocked=false
				note("清理通风口")
				pass_day(cfg.clear_minutes,"","清理通风口")
				return "通风口已疏通"
		"bed":
			pos=approach()
			phase=Phase.BED
			forecast=forecast_cold()
			pad_before=""
			lift_option=site==0 and not raised and minute+cfg.bench_minutes<cfg.dawn
			if lift_option:
				var alt=copy_state()
				alt.prepare("lift")
				lift_option=alt.phase==Phase.FIELD and alt.raised
				if lift_option: lift_forecast=alt.forecast_cold()
			pad_option=not padded and pile.y>0 and not blocked and minute+cfg.bed_minutes<cfg.dawn
			if pad_option:
				var trial=pad_trial()
				pad_option=trial.phase==Phase.FIELD and not trial.blocked
				if pad_option: pad_forecast=trial.forecast_cold()
	return ""

# Rehearse the real action on independent state, including time spent by the fire.
# Never mutate the player's clock, inventory, history, heat or pending events.
func copy_state():
	var trial=get_script().new(deep,weather_id,seed_val,wind_origin,basin)
	trial.recording=false
	for key in ["site","anchor","support","footing","reflector","fire_side","fire_space","stage","work_span","work_done","work_part","facing","pos","pile","pack","minute","wet","warmth","stamina",
			"shielded","fire_end","hot_until","tended_end","raised","padded","packed_minutes","next_wake","vent_due","blocked","asleep","wind_after","wind_shifted","day_num"]:
		trial.set(key,get(key))
	trial.stock=stock.duplicate()
	trial.trail_fires=trail_fires.duplicate()
	trial.trail_lit=trail_lit.duplicate()
	trial.trail_hot_until=trail_hot_until.duplicate()
	trial.fraction=fraction
	return trial

func pad_trial():
	var trial=copy_state()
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

func exposure(at:int = -1) -> float:
	return (1.0 + entrance_axis().dot(active_wind(at))) / 2.0

func lift_from_bed():
	if phase!=Phase.BED or not lift_option or raised or site!=0: return
	var was:=cold_text(forecast)
	phase=Phase.FIELD
	prepare("lift")
	if phase==Phase.FIELD:
		prepare("bed")
		pad_before=was

func heat_text() -> String:
	if power(minute)<=0: return fire_name()
	if site==1: return Tx.t("zero")
	if heat<=0: return Tx.t("shield")
	if not flame(): return Tx.t("weak")
	return Tx.t("wall" if bonus_wall() else "lit")

# [GAME] Units per hour, net of sleeping metabolism. A thick mat has
# finite resistance and gradually loses loft under load and damp clothing.
# x air, y contact, z inlet flow, w extra loss in the cold layer.
func losses(at:int,loaded:int) -> Vector4:
	var compression:float=cfg.compression*clampf(loaded/(60.0*cfg.mat_settle_hours),0,1)
	var loft:float=(1.0-compression)*(1.0-cfg.contact_wet*clampf(wet,0,1))
	var insulation:float=(cfg.pad_resistance if padded else 1.0)*loft
	var ground:float=cfg.ground_min+cfg.ground_loss/insulation
	var air:float=cfg.loss[site]+cold_extra()
	var draft:float=bed_wind(at)*(cfg.wind_loss+cfg.gust_chill*front(at)+cfg.night_chill*smoothstep(cfg.sunset,cfg.snow_event,at))
	return Vector4(air,ground,draft,pool(at)*cfg.cold_layer_c/cfg.weather_degrees)

func net(v:Vector4,gain:float) -> float:
	return v.x+v.y+v.z+v.w+wet*cfg.wet_loss-gain

# Conditional on uninterrupted sleep. A snow blockage is a separate wake event.
func forecast_cold() -> int:
	var reserve:=warmth
	if reserve<=cfg.critical: return minute
	for at in range(minute,cfg.dawn-1):
		var rate:=net(losses(at,packed_minutes+at-minute),target_heat(at))
		reserve=clampf(reserve-rate/60.0,0,100)
		if reserve<=cfg.critical or (reserve<=cfg.wake_at and at+1>=next_wake): return at+1
	return -1

func facts() -> Dictionary:
	var v:=losses(minute,packed_minutes)
	var gain:=heat
	var terms:={"基础散热":v.x, (Tx.t("floor") if padded else "薄垫"):v.y,
		"湿衣":wet*cfg.wet_loss, "入口受风":v.z, Tx.t("layer"):v.w}
	var reason:=""
	var biggest:=0.0
	for key in terms:
		var extra:float=terms[key]
		if key in ["薄垫",Tx.t("floor")]: extra-=cfg.ground_min+cfg.ground_loss/cfg.pad_resistance
		if key!="基础散热" and extra>biggest:
			biggest=extra
			reason=key
	return {"minute":minute,"warmth":warmth,"rate":net(v,gain),"cause":reason,
		"heat":heat_text(),"terms":terms,"fire":gain,"extra":biggest,
		"losses":v,"air":bed_c(),"sill":sill(),"wet":wet}

func approach() -> Vector2:
	return center() + entrance_axis() * (cfg.clearance[site]+0.22)

func sleep():
	if phase!=Phase.BED: return
	fire_stir=false
	if not asleep:
		asleep=minute
		first_bedding=pile.y
		first_padded=padded
		first_pad_option=pad_option
		first_pad_forecast=pad_forecast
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
	fire_stir=false
	phase=Phase.FIELD
	pos=approach()
	note("起身照料营地")
	rescue_until=0

func note(what:String, at:int = -1):
	var when:=minute if at<0 else at
	events.append(clock(when)+"  "+what)
	event_minutes.append(when)

func wake(why:String):
	fire_stir=false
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
		var no_fire:=clampf(warmth-(last_facts.rate+last_facts.fire)/60.0,0,100)
		packed_minutes+=1
		warmth=clampf(warmth-last_facts.rate/60.0,0,100)
		saved_heat+=warmth-no_fire
		if flame(): heated_minutes+=1
		var had_event:=vent_due
		var check_fire:=minute+1==maxi(cfg.sunset,refuel_at(fire_end)) and fire_pause_at()==minute+1
		tick_clock("睡眠")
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
		elif check_fire and warmth>cfg.wake_at and facts().rate>0:
			tended_end=fire_end
			fire_stir=true
			phase=Phase.WAKE
			wake_reason=Tx.t("fire_stir") % flame()
			# Price the quick action once with the same time, wind and exposure as a real trip.
			var trial=copy_state()
			trial.pos=trial.approach()
			trial.kindle()
			stoke_forecast=trial.forecast_cold()
			note(wake_reason)
		if fire_end and minute==refuel_at(fire_end) and not fire_stir: note(Tx.t("fading"))

func respond(action:String):
	if phase!=Phase.WAKE: return
	if blocked and action not in ["clear","up"]: return
	if action=="up":
		get_up()
		return
	if fire_stir and action=="rest":
		fire_stir=false
		note(Tx.t("decline"))
		phase=Phase.SLEEP
		return
	if fire_stir and action!="wood": return
	var cost:=0
	match action:
		"wood":
			if not can_stoke_from_bed() or pile.x<1: return
			var quick:=fire_stir
			get_up()
			kindle()
			if phase==Phase.FIELD:
				if not quick: prepare("bask")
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
		tick_clock("起身活动" if action=="warm" else "清理通风口")
		if minute>=cfg.dawn:
			finish_night()
			return
	if blocked:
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
		if padded: return Tx.t("dry_pad")
		if is_zero_approx(wind()): return "入口背风，这一夜没有冷醒。"
		return "这一夜没有冷醒。下次可以试试少跑一趟。"
	var f := report_facts()
	if f.cause==Tx.t("layer"): return Tx.t("lower")
	if f.cause==Tx.t("floor"): return Tx.t("floor_tip")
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
	if site==1: return Tx.t("cave_tip")
	return "整夜没有冷醒，试试少跑一趟。" if wakes==0 else "下次多备些柴，门火转弱时可以起身续火。"
