extends RefCounted
## [GAME] Authoritative simulation. No camera, wall clock or UI dependencies.
const cfg = preload("res://balance.tres")
const NAMES = ["林边雪沟", "坡脚高床洞"]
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
var dangerously_cold := false
var rest_minutes := 0
var walked := 0.0

func _init():
	for point in cfg.resources:
		stock.append(point[2])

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
	return ridge + 0.19 * sin(p.x * 0.49) * cos(p.y * 0.51) + 0.045 * sin(p.y * 1.8 + p.x)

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
	to = to.clamp(-cfg.boundary,cfg.boundary)
	var length := pos.distance_to(to)
	walked += length
	fraction += length * cfg.travel_minutes
	pos = to
	var spend := floori(fraction)
	fraction -= spend
	pass_day(spend)

func pass_day(cost:int):
	minute += cost
	if minute >= cfg.deadline and phase == Phase.FIELD:
		if stage < 5:
			end("未能完工")
		else:
			phase = Phase.BED

func survey() -> String:
	if phase != Phase.FIELD: return ""
	var i := nearby()
	var point:Vector2 = cfg.camps[i] if i >= 0 else pos
	if i >= 0: probes[i] = depth(point)
	pass_day(cfg.survey_minutes)
	return "雪深 %.2f 米   坡度 %.0f°  ·  %s" % [depth(point),slope(point),
		"走近旗边查看营址" if i < 0 else (NAMES[i]+"可建" if site<0 else ("已扎营" if i==site else "本局已在另一处扎营"))]

func collect() -> String:
	var i := resource()
	if i < 0 or phase != Phase.FIELD: return "走近枯木、干草或白桦"
	var kind:int = cfg.resources[i][1]
	var room:int = cfg.capacity - pack.x - pack.y - pack.z
	var amount := mini(room, mini(stock[i], cfg.bundles[kind]))
	if amount <= 0: return "背包满了，回营地卸料"
	stock[i] -= amount
	pack[kind] += amount
	pass_day(cfg.harvest_minutes)
	return "+%d %s" % [amount,MATERIAL[kind]]

func preview() -> String:
	var i := nearby()
	if phase != Phase.FIELD or site >= 0: return ""
	if i < 0: return "靠近林边或坡脚的积雪"
	if not probes.has(i): return "先在这里探雪"
	var p:Vector2 = cfg.camps[i]
	if i == 1 and (depth(p) < cfg.high_min_depth or slope(p) < cfg.high_min_slope):
		return "找一处更深、更陡的雪坡"
	site = i
	phase = Phase.PREVIEW
	return ""

func cancel():
	if phase == Phase.PREVIEW:
		phase = Phase.FIELD
		site = -1
		facing = 0

func unload():
	if phase == Phase.FIELD and site >= 0 and site == nearby():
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
	pass_day(spent)
	return msg

func flame() -> int:
	return maxi(0,fire_end - minute)

func kindle() -> String:
	if phase != Phase.FIELD or nearby() != site or site < 0 or stage < 5: return "完工后在门外生火"
	unload()
	var cost:Vector3i = Vector3i(1,0,0) if flame() else cfg.fire_cost
	var missing := items((cost - pile).max(Vector3i.ZERO))
	if missing: return "还缺 " + missing
	pile -= cost
	fire_end = fire_end + cfg.extra_log if flame() else minute + cfg.fire_minutes
	pass_day(cfg.ignition_minutes)
	return "门火燃烧中  ·  " + heat_text()

func prepare(action:String):
	if phase != Phase.FIELD or stage != 5 or nearby() != site: return
	unload()
	if action == "pad" and not padded and pile.y > 0:
		pile.y -= 1
		padded = true
		pass_day(cfg.bed_minutes)
	elif action == "dry" and flame() >= cfg.dry_minutes:
		wet = 0.0
		pass_day(cfg.dry_minutes)
	elif action == "bed":
		phase = Phase.BED

func exposure() -> float:
	return (1.0 + Vector2.DOWN.rotated(-facing * PI / 2).dot(cfg.wind_from)) / 2.0

func heat_text() -> String:
	if site == 1: return "门火暖不到洞内高床"
	if flame(): return "开口借热至 " + clock(fire_end)
	return "门火已灭" if fire_end else "门外未点火"

func facts() -> Dictionary:
	var terms := {"基础散热":float(cfg.loss[site]), "薄垫":0.0 if padded else cfg.ground_loss,
		"湿衣":wet * cfg.wet_loss, "入口受风":exposure() * cfg.wind_loss,
		"积雪":cfg.vent_penalty if blocked else 0.0}
	var rate := 0.0
	var reason := ""
	var biggest := 0.0
	for key in terms:
		rate += terms[key]
		if key != "基础散热" and terms[key] > biggest:
			biggest = terms[key]
			reason = key
	var gain:float = cfg.fire_gain if site == 0 and flame() else 0.0
	return {"minute":minute, "warmth":warmth, "rate":rate-gain, "cause":reason,
		"heat":heat_text(), "terms":terms, "fire":gain}

func approach() -> Vector2:
	return cfg.camps[site] + Vector2.DOWN.rotated(-facing*PI/2) * (cfg.clearance[site]+0.22)

func sleep():
	if phase != Phase.BED: return
	asleep = minute
	low_time = minute
	phase = Phase.SLEEP
	note("入睡")

func note(what:String, at:int = -1):
	events.append(clock(minute if at < 0 else at) + "  " + what)

func wake(why:String):
	phase = Phase.WAKE
	wake_reason = why
	note(why)
	if why != "风雪压住通风口":
		wakes += 1
		if first_cold.is_empty(): first_cold = facts()

func advance(amount:int):
	for tick in amount:
		if phase != Phase.SLEEP: return
		last_facts = facts()
		warmth = clampf(warmth - last_facts.rate / 60.0, 0, 100)
		minute += 1
		rest_minutes += 1
		if warmth < low:
			low = warmth
			low_time = minute
			lowest_facts = last_facts
		if minute == fire_end: note("门火熄灭")
		if minute >= cfg.dawn and warmth > cfg.critical:
			end("寒冷生还" if low < cfg.wake_at else "安稳过夜")
		elif warmth <= cfg.critical:
			if dangerously_cold: end("严重失温")
			else:
				dangerously_cold = true
				wake("极冷 · 需要立即回暖")
		elif site == 1 and minute >= cfg.snow_event and not vent_due:
			blocked = true
			vent_due = true
			wake("风雪压住通风口")
		elif warmth <= cfg.wake_at and minute >= next_wake:
			wake("冷醒")

func respond(action:String):
	if phase != Phase.WAKE: return
	var cost := 0
	match action:
		"wood":
			if site != 0 or pile.x < 1 or not fire_end: return
			pile.x -= 1
			fire_end = maxi(minute,fire_end) + cfg.extra_log
			cost = cfg.ignition_minutes
			note("添柴护火")
		"clear":
			if not blocked: return
			blocked = false
			cost = cfg.clear_minutes
			note("清理通风口")
		"warm":
			cost = cfg.exercise_minutes
			warmth = minf(100,warmth + cfg.exercise_gain / (1 + efforts * cfg.gain_decay))
			efforts += 1
			note("起身活动")
		"rest": note("继续睡")
		_: return
	next_wake = minute + cfg.wake_interval
	var before := minute
	minute = mini(cfg.dawn, minute + cost)
	if before < fire_end and fire_end <= minute: note("门火熄灭", fire_end)
	if minute >= cfg.dawn:
		if warmth <= cfg.critical: end("严重失温")
		else: end("寒冷生还" if low < cfg.wake_at else "安稳过夜")
	else: phase = Phase.SLEEP

func end(outcome:String):
	result = outcome
	phase = Phase.REPORT
	note(outcome)

func report_facts() -> Dictionary:
	if not first_cold.is_empty(): return first_cold
	return last_facts if lowest_facts.is_empty() else lowest_facts

func advice() -> String:
	if stage < 5: return "先留出施工时间，往返取料也会消耗天光。"
	var f := report_facts()
	match f.get("cause",""):
		"湿衣": return "湿衣增加了散热。下次在门外烘干再睡。"
		"薄垫": return "薄垫让背部散热。下次多带一捆草铺床。"
		"入口受风": return "入口吃风。下次把开口转向下风侧。"
		"积雪": return "积雪压住了通风口。下次醒来先清理。"
	return "下次多备些柴，让门火再久一点。" if site == 0 else "高床隔开低处冷气，试试林边能省下多少工时。"
