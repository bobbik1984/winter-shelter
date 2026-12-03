class_name LandFeatures
extends RefCounted

## D13 / S5 岩檐与倒木斜棚的自然条件（CORE_GAMEPLAY §9.3）。
## 摆放地物时登记；每张图重建一次（main.gd 调 reset）。悬崖不用登记，从地形算。

static var rocks: PackedVector2Array = PackedVector2Array()
static var logs: PackedVector2Array = PackedVector2Array()
## 所有岩石（高的和矮的）作为挡风物：{pos, h, r, w}，见 GameRules.barrier_shelter。
static var wind_rocks: Array = []

static func reset() -> void:
	rocks = PackedVector2Array()
	logs = PackedVector2Array()
	wind_rocks = []

## 最近的点与距离；没有时距离为 INF。
static func nearest(points: PackedVector2Array, p: Vector2) -> Dictionary:
	var best := Vector2.ZERO
	var bd := INF
	for q in points:
		var d := q.distance_to(p)
		if d < bd:
			bd = d
			best = q
	return {"point": best, "distance": bd}

## 地物下风侧、离树干够远的工地位置：正下风优先，其次两侧（地物周围常有云杉，工地不能压在树底下）。
static func clear_spot_downwind(feature: Vector2, wind_from: Vector3, dist: float, trees: PackedVector2Array, clearance: float) -> Vector2:
	var blow := Vector2(-wind_from.x, -wind_from.z).normalized()
	var best := feature + blow * dist
	var best_gap := -INF
	for ang in [0.0, 35.0, -35.0, 70.0, -70.0]:
		var c: Vector2 = feature + blow.rotated(deg_to_rad(ang)) * dist
		var gap := INF
		for q in trees:
			gap = minf(gap, q.distance_to(c))
		if gap >= clearance:
			return c
		if gap > best_gap:
			best_gap = gap
			best = c
	return best

## 在这块岩石自身的风影里寻找床位，同时避开树干。没有这样的空位时返回空。
static func rock_bed(rock: Vector2, wind_from: Vector3, trees: PackedVector2Array, t: Tuning) -> Dictionary:
	var barrier := {}
	for obstacle: Dictionary in wind_rocks:
		if rock.is_equal_approx(obstacle.pos):
			barrier = obstacle
			break
	if barrier.is_empty(): return {}
	var blow := -Vector2(wind_from.x, wind_from.z).normalized()
	var best := {}
	var cover := 0.0
	# Polar samples of the leeward half-disc, from the preferred distance outwards.
	for ring in 5:
		var dist := lerpf(t.rock_bed_offset_m, t.rock_max_dist_m, float(ring) / 4.0)
		for angle in [0, 15, -15, 30, -30, 45, -45, 60, -60, 75, -75]:
			var point := rock + blow.rotated(deg_to_rad(angle)) * dist
			var shade := GameRules.barrier_shelter(barrier, point, blow, t.wind_fire_height_m, t)
			if shade <= cover: continue
			var clear := true
			for tree in trees:
				if point.distance_squared_to(tree) < t.rock_bed_clearance_m * t.rock_bed_clearance_m:
					clear = false
					break
			if clear:
				cover = shade
				best = {"point": point, "rock_wind_cover": shade}
	return best

## 这里的上风方向有没有陡崖（往上风走 run 米，地面升高 ≥ rise 米）：悬崖脚的背风处。
static func cliff_upwind(x: float, z: float, wind_from: Vector3, run: float, rise: float) -> bool:
	var q := Vector3(x, 0.0, z) + wind_from.normalized() * run
	return TerrainHeight.height_at(q.x, q.z) - TerrainHeight.height_at(x, z) >= rise
