class_name BuildMode
extends Node3D

## 建造模式（B，T2.4）：玩家前方显示预览（ghost），实时按 D5 雪深区间、坡度、挡风物校验，
## 不合格时显示**第一条原因**；入口朝向可旋转（R），预设可切换（Tab）。
## 本节点只做预览与校验；确认放置由 GameDirector 处理（材料、唯一工地）。

const PRESETS := ["RaisedCave", "BasicCave", "SnowTrench", "LeanTo", "TreeWell", "Quinzhee", "RockOverhang", "FallenLog"]

var player: Node3D
var visual: Node3D          # 玩家朝向来源（player.visual_node）
var tuning: Tuning
var wind_from: Vector3 = Vector3.LEFT
var active: bool = false
var preset_id: String = "RaisedCave"
## 本局可用的庇护所（D13 §9.2：已学会 ∪ 本关引入；GameDirector 设置）。
var available: PackedStringArray = PackedStringArray(PRESETS)
var entrance_dir: Vector3 = Vector3.RIGHT
## 内部细节（MVP 清单第 9 项，仅雪庇护所）：快速薄顶 / 结实顶；通风管 1 或 2 根。
var quick_roof: bool = false
var vent_count: int = 1

## 当前预览点的校验结果（供 HUD 读取）
var windthrow_roof: Node3D
var site_pos: Vector3
var depth: float
var slope: float
var near_windbreak: bool
var valid: bool
var reason: String
var wind_angle: float

var _builder := ShelterBuilder.new()
var _ghost: Node3D
var _ring_mat: StandardMaterial3D
var _arrow: MeshInstance3D
var _last_aim := Vector2.INF
var _last_preset := ""
var _last_wind := Vector3.ZERO
var _last_entrance := Vector3.ZERO
var _free_entrance := Vector3.RIGHT
var _auto_pick := true
var _choice_dirty := false
var _choice_tool := "shovel"
var _daylight := INF
var _warmth_eff := 1.0
var _inventory: Inventory
var _stock := Vector3i.ZERO
var _next_deadline := -INF
var _options := {}
var _rock_beds := {}
var _rock_wind := Vector3.ZERO

func _ready() -> void:
	add_child(_builder)
	_ghost = Node3D.new()
	add_child(_ghost)
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 1.45
	torus.outer_radius = 1.6
	torus.rings = 32
	ring.mesh = torus
	_ring_mat = StandardMaterial3D.new()
	_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring.material_override = _ring_mat
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ghost.add_child(ring)
	_arrow = MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 0.35
	cone.height = 0.8
	_arrow.mesh = cone
	_arrow.material_override = _ring_mat
	_arrow.rotation = Vector3(PI * 0.5, 0, 0)
	_arrow.position = Vector3(0, 0.15, 2.1)
	_arrow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ghost.add_child(_arrow)
	_ghost.visible = false

## 地图上的树（工地避开树干用）。
func _tree_points() -> PackedVector2Array:
	var out := PackedVector2Array(OldSpruces.points)
	for g in ["forest", "scenery"]:
		for n in get_tree().get_nodes_in_group(g):
			if "spruce_points" in n:
				out.append_array(n.get("spruce_points"))
	return out

func enter(tool: String = "shovel", daylight: float = INF, warmth_eff: float = 1.0, inventory: Inventory = null) -> void:
	if available.is_empty():
		exit()
		valid = false
		return
	windthrow_roof = null
	entrance_dir = -wind_from
	_free_entrance = entrance_dir
	_auto_pick = true
	set_choice_conditions(tool, daylight, warmth_eff, inventory)
	_review_here()
	active = true
	_refresh_preview()
	_ghost.visible = true

## The HUD supplies live conditions. Reconsider a stationary auto-selection
## only when its time budget is crossed or equipment/efficiency changes.
func set_choice_conditions(tool: String, daylight: float, warmth_eff: float, inventory: Inventory = null) -> void:
	var stock := Vector3i(inventory.wood, inventory.bedding, inventory.bark) if inventory != null else Vector3i.ZERO
	var crossed_deadline := _daylight >= _next_deadline and daylight < _next_deadline
	if stock != _stock or tool != _choice_tool or not is_equal_approx(warmth_eff, _warmth_eff) or crossed_deadline:
		_choice_dirty = true
	_stock = stock
	_choice_tool = tool
	_daylight = daylight
	_warmth_eff = warmth_eff
	_inventory = inventory

func _review_here() -> void:
	var choice := local_choices(_choice_tool, _daylight, _warmth_eff, _inventory)
	_options = choice.options
	if _auto_pick:
		preset_id = choice.recommended
		if preset_id.is_empty():
			preset_id = available[0] if _options.is_empty() else _options.keys()[0]
	_choice_dirty = false
	_next_deadline = -INF
	for facts: Dictionary in _options.values():
		var needed := snappedf(facts.earliest, 0.001)
		if needed <= _daylight: _next_deadline = maxf(_next_deadline, needed)

func refresh_for_placement() -> void:
	var p := _aim_point()
	if _choice_dirty or not _last_aim.is_equal_approx(Vector2(p.x, p.z)) or _last_wind != wind_from:
		_review_here()
	_refresh_preview()

## Evaluate all available recipes only when the player opens the picker,
## stops at a different sight line, or records the final choice.
func local_choices(tool: String, daylight: float, warmth_eff: float, inventory: Inventory = null) -> Dictionary:
	var options := {}
	var target := _aim_point()
	var ground := _ground_at(target)
	for id in available:
		var facts := _site_for(id, ground, target)
		if not facts.valid: continue
		var preset: ShelterPreset = _builder.presets[id]
		var factor := tuning.quick_roof_time_factor if quick_roof and id in NightSimulator.SNOW_TYPES else 1.0
		var budget := ShelterSite.remaining_minutes(preset, 0, factor, tool, warmth_eff, daylight, 0.0, tuning)
		facts.merge(budget)
		facts.work = budget.total - budget.wait
		var needs := preset.material_cost()
		var before_wait := {}
		for stage in preset.stage_wait_minutes.size():
			if preset.stage_wait_minutes[stage] > 0:
				before_wait = preset.material_cost(0, stage)
				break
		facts.wood = int(needs.get("wood", 0))
		facts.bedding = int(needs.get("bedding", 0))
		facts.gather = _gather_minutes(needs, inventory)
		# Pegs that must already be in the mound cannot be collected during settling.
		facts.earliest = facts.total + maxf(_gather_minutes(before_wait, inventory), facts.gather - facts.wait)
		facts.erase("roof")
		options[id] = facts
	var storm := LevelState.active() and LevelState.level.theme == "storm_mix"
	var targets := LevelState.target_presets() if not storm else PackedStringArray()
	var same_root: bool = options.get("FallenLog", {}).get("anchor", "") == "root"
	if options.has("LeanTo"):
		var root: Vector2 = options.FallenLog.anchor_point if same_root else Vector2.INF
		options.LeanTo.root_lee = _root_lee(options.LeanTo.position, root)
	if LevelState.active() and LevelState.level.theme == "blowdown" and same_root and options.has("LeanTo"):
		var lean: Dictionary = options.LeanTo
		var wood := _nearby_dry_wood(lean.position) + (inventory.wood if inventory != null else 0)
		lean.local_wood = wood
		# Aim at the sheltered root face with fuel for a reflector, or use the
		# horizontal trunk when daylight or nearby fuel is insufficient.
		var reflector: bool = lean.root_lee > 0.0 and wood >= lean.wood and lean.earliest <= daylight
		targets = PackedStringArray(["LeanTo", "FallenLog"] if reflector else ["FallenLog", "LeanTo"])
	return {"recommended": recommend_local(options, targets, storm, daylight), "options": options,
		"daylight": daylight, "tool": tool}

func _gather_minutes(cost: Dictionary, inventory: Inventory) -> float:
	if inventory == null or cost.is_empty(): return 0.0
	var chops := ceili(float(maxi(int(cost.get("wood", 0)) - inventory.wood, 0)) / tuning.wood_per_harvest)
	var grass := ceili(float(maxi(int(cost.get("bedding", 0)) - inventory.bedding, 0)) / tuning.bedding_per_harvest)
	var bark := ceili(float(maxi(int(cost.get("bark", 0)) - inventory.bark, 0)) / tuning.bark_per_harvest)
	return (chops + 0.5 * (grass + bark)) * tuning.gather_minutes

func _root_lee(pos: Vector3, selected_root: Vector2) -> float:
	var spot := Vector2(pos.x, pos.z)
	var blow := -Vector2(wind_from.x, wind_from.z)
	var cover := 0.0
	for root in ResourceSpawner.windbreak_barriers(get_tree()):
		if selected_root != Vector2.INF and not selected_root.is_equal_approx(root.pos): continue
		if spot.distance_to(root.pos) < tuning.windbreak_radius_m:
			cover = maxf(cover, GameRules.barrier_shelter(root, spot, blow, tuning.wind_fire_height_m, tuning))
	return cover

func _nearby_dry_wood(pos: Vector3) -> int:
	var wood := 0
	for item: Interactable in get_tree().get_nodes_in_group("interactables"):
		if item.kind == "deadwood" and item.global_position.distance_to(pos) <= tuning.near_item_label_m:
			wood += maxi(item.uses_left, 0) * tuning.wood_per_harvest
	return wood

## Prefer the current lesson or the landscape feature in sight if it fits
## before sunset. If nothing fits, show the shortest viable route.
static func recommend_local(options: Dictionary, targets: PackedStringArray, storm: bool, daylight: float) -> String:
	var order := PackedStringArray()
	if storm:
		order.append("RockOverhang")
	else:
		for target in targets:
			if target == "LeanTo" and not options.get(target, {}).get("near_windbreak", false): continue
			order.append(target)
		order.append("TreeWell")
	order.append_array(["RaisedCave", "BasicCave", "FallenLog", "TreeWell", "RockOverhang"])
	if options.get("LeanTo", {}).get("near_windbreak", false):
		order.append("LeanTo")
	order.append_array(["SnowTrench", "Quinzhee", "LeanTo", "Tent"])
	var shortest := ""
	var minutes := INF
	for id in order:
		if not options.has(id): continue
		var total: float = options[id].get("earliest", options[id].total)
		if snappedf(total, 0.001) <= daylight:
			return id
		if storm and id in ["RaisedCave", "BasicCave"]: continue
		if total < minutes:
			minutes = total
			shortest = id
	return shortest

func exit() -> void:
	active = false
	_ghost.visible = false

func cycle_preset() -> void:
	if available.is_empty():
		return
	var i := available.find(preset_id)
	select_preset(available[(i + 1) % available.size()])

func select_preset(id: String) -> bool:
	if id not in available: return false
	_auto_pick = false
	preset_id = id
	if active: _refresh_preview()
	return true

func toggle_roof() -> void:
	if is_snow_preset():
		_auto_pick = false
		quick_roof = not quick_roof
		_choice_dirty = true

func toggle_vents() -> void:
	if is_snow_preset() and preset_id != "TreeWell":
		_auto_pick = false
		vent_count = 2 if vent_count == 1 else 1

func is_snow_preset() -> bool:
	return preset_id in NightSimulator.SNOW_TYPES

func roof_time_factor() -> float:
	return tuning.quick_roof_time_factor if quick_roof and is_snow_preset() else 1.0

func interior_text() -> String:
	if preset_id == "Tent":
		return Loc.t("Tent on your back — no firewood, slower. Pitch it before you gather wood.")
	if preset_id in ["LeanTo", "FallenLog"] and not _choice_dirty and _options.get("LeanTo", {}).has("local_wood"):
		var lean: Dictionary = _options.LeanTo
		var trunk: Dictionary = _options.FallenLog
		return Loc.t("Reflector: %.0f min, %d logs including the first fire. Trunk roof: %.0f min, %d logs. In your pack and nearby: %d logs.") % [lean.work, lean.wood, trunk.work, trunk.wood, lean.local_wood]
	if preset_id == "RockOverhang":
		return Loc.t("The rock is your wall and reflects a fire's heat, but cold stone drinks warmth: pile the bed thick.")
	if preset_id == "FallenLog":
		return Loc.t("The trunk is your ridgepole. No wall to reflect a fire, so keep your back to the wind.")
	if not is_snow_preset():
		return Loc.t("An open lean-to loses heat to the outside air. Use thick bedding and tend the reflector fire.")
	if preset_id == "TreeWell":
		return Loc.t("Light bough roof: faster, less insulation. Air passes through the branches. [T] change roof") if quick_roof else Loc.t("Thick bough roof: more insulation. Air passes through the branches. [T] change roof")
	var roof := Loc.t("Quick roof %.2f m (−%d%% time, weaker)") % [tuning.roof_thickness_min_m, int(round((1.0 - tuning.quick_roof_time_factor) * 100.0))] if quick_roof else Loc.t("Solid roof %.2f m") % tuning.roof_thickness_good_m
	var vents := Loc.t("2 vents (more air, a little colder)") if vent_count == 2 else Loc.t("1 vent")
	return Loc.t("%s · %s   [T] roof  [2] vents") % [roof, vents]

func rotate_entrance() -> void:
	_auto_pick = false
	entrance_dir = entrance_dir.rotated(Vector3.UP, deg_to_rad(-45.0)).normalized()
	if active: _refresh_preview()

func selected_preset() -> ShelterPreset:
	return _builder.presets[preset_id] as ShelterPreset

func display_name() -> String:
	return Loc.t(selected_preset().display_name)

func _process(_delta: float) -> void:
	if not active or player == null:
		return
	var p := _aim_point()
	var moved := not _last_aim.is_equal_approx(Vector2(p.x, p.z)) or _last_wind != wind_from
	if moved:
		_choice_dirty = true
	elif _choice_dirty:
		_review_here()
	elif _last_preset == preset_id and _last_entrance == entrance_dir:
		return
	_refresh_preview()

func _refresh_preview() -> void:
	_update_site()
	var ok := Color(0.45, 1.0, 0.55, 0.85)
	var bad := Color(1.0, 0.35, 0.25, 0.85)
	_ring_mat.albedo_color = ok if valid else bad
	_ghost.global_position = site_pos + Vector3(0, 0.08, 0)
	_ghost.rotation.y = atan2(entrance_dir.x, entrance_dir.z)

func _aim_point() -> Vector3:
	var yaw := visual.rotation.y if visual else 0.0
	var fwd := Vector3(sin(yaw), 0, cos(yaw))
	return player.global_position + fwd * tuning.ghost_distance_m

func _ground_at(p: Vector3) -> Dictionary:
	# A root pocket fixes its own entrance; other plans retain the player's orientation.
	var door := _free_entrance if is_instance_valid(windthrow_roof) else entrance_dir
	return {"position": Vector3(p.x, SnowField.height_at(p.x, p.z), p.z),
		"depth": SnowField.snow_at(p.x, p.z), "slope": SnowField.slope_at(p.x, p.z),
		"near_windbreak": ResourceSpawner.nearest_windbreak_distance(get_tree(), p) < tuning.windbreak_radius_m,
		"entrance": door, "wind_angle": GameRules.entrance_wind_angle(door, wind_from),
		"anchor": "ground", "roof": null, "valid": false, "reason": ""}

func _update_site() -> void:
	var p := _aim_point()
	if not is_instance_valid(windthrow_roof): _free_entrance = entrance_dir
	var facts := _site_for(preset_id, _ground_at(p), p)
	site_pos = facts.position
	depth = facts.depth
	slope = facts.slope
	near_windbreak = facts.near_windbreak
	windthrow_roof = facts.roof
	entrance_dir = facts.entrance
	wind_angle = facts.wind_angle
	valid = facts.valid
	reason = facts.reason
	_last_aim = Vector2(p.x, p.z)
	_last_preset = preset_id
	_last_wind = wind_from
	_last_entrance = entrance_dir

func _site_for(id: String, ground: Dictionary, p: Vector3) -> Dictionary:
	var facts := ground.duplicate()
	var at := Vector2(p.x, p.z)
	if id == "TreeWell":
		# 树井：工地对准最近的老云杉树干；"深度"取树干周围的开阔积雪（坑壁有多高）
		var n := OldSpruces.nearest(Vector2(p.x, p.z))
		if float(n["distance"]) > tuning.tree_well_max_trunk_dist_m:
			facts.reason = Loc.t("No big spruce with low branches here — look for one: the snow around its trunk is shallow.")
			return facts
		var tp: Vector2 = n["point"]
		at = tp
		facts.anchor = "spruce"
	elif id == "RockOverhang":
		# 岩檐：工地贴在最近岩体的下风侧；悬崖脚就地算（上风方向要真的有崖）
		var rn := LandFeatures.nearest(LandFeatures.rocks, Vector2(p.x, p.z))
		var bed := {}
		if float(rn.distance) <= tuning.rock_max_dist_m:
			var rock: Vector2 = rn.point
			if wind_from != _rock_wind:
				_rock_beds.clear()
				_rock_wind = wind_from
			if not _rock_beds.has(rock):
				_rock_beds[rock] = LandFeatures.rock_bed(rock, wind_from, _tree_points(), tuning)
			bed = _rock_beds[rock]
		if not bed.is_empty():
			at = bed.point
			facts.anchor = "rock"
			facts.rock_wind_cover = bed.rock_wind_cover
		elif LandFeatures.cliff_upwind(p.x, p.z, wind_from, tuning.rock_cliff_run_m, tuning.rock_cliff_rise_m):
			facts.anchor = "cliff"
		else:
			facts.reason = Loc.t("No clear bed in this rock's wind shadow. Try another rock or the foot of a cliff.") if float(rn.distance) <= tuning.rock_max_dist_m else Loc.t("No rock or cliff to shelter behind here: it has to stand between you and the wind.")
			return facts
	elif id == "FallenLog":
		var ln := LandFeatures.nearest(LandFeatures.logs, Vector2(p.x, p.z))
		if float(ln["distance"]) > tuning.fallen_log_max_dist_m:
			facts.reason = Loc.t("No fallen trunk here to use as a ridgepole: look for a log lying in the snow.")
			return facts
		var lp: Vector2 = ln["point"]
		facts.anchor_point = lp
		var la := LandFeatures.clear_spot_downwind(lp, wind_from, 1.4, _tree_points(), 2.2)
		facts.anchor = "log"
		for roof: Node3D in get_tree().get_nodes_in_group("windthrow_roofs"):
			if lp.distance_squared_to(Vector2(roof.global_position.x, roof.global_position.z)) < 0.01:
				facts.roof = roof
				facts.anchor = "root"
				var bed := roof.to_global(Vector3(1.55, 0, -0.42))
				la = Vector2(bed.x, bed.z)
				facts.entrance = -roof.global_basis.z.normalized()
				break
		at = la
	if facts.anchor != "ground":
		facts.position = Vector3(at.x, SnowField.height_at(at.x, at.y), at.y)
		facts.depth = TerrainHeight.snow_depth_at(at.x, at.y) if id == "TreeWell" else SnowField.snow_at(at.x, at.y)
		facts.slope = SnowField.slope_at(at.x, at.y)
		facts.near_windbreak = id == "RockOverhang" or ResourceSpawner.nearest_windbreak_distance(get_tree(), facts.position) < tuning.windbreak_radius_m
	elif id == "LeanTo" and facts.near_windbreak:
		facts.anchor = "windbreak"
	facts.wind_angle = GameRules.entrance_wind_angle(facts.entrance, wind_from)
	var v := _builder.validate_site(id, facts.depth, facts.slope, facts.near_windbreak)
	facts.valid = v.ok
	facts.reason = v.reason
	if facts.valid and (maxf(absf(p.x), absf(p.z)) > 47.0 or maxf(absf(at.x), absf(at.y)) > 47.0):
		facts.valid = false
		facts.reason = Loc.t("Too close to the edge of the valley.")
	if facts.valid and id == "LeanTo" and not facts.near_windbreak and facts.depth >= tuning.snow_depth_non_snow_max_m:
		facts.reason = Loc.t("Allowed, but a lean-to without a rootball windbreak is cold. Snow here is deep enough for a snow shelter.")
	return facts

## 入口与风向的玩家可读描述。
func wind_text() -> String:
	if wind_angle < 60.0:
		return Loc.t("Entrance faces INTO the wind (%d°) — expect drafts. [R] rotate") % int(wind_angle)
	if wind_angle < 120.0:
		return Loc.t("Entrance is side-on to the wind (%d°)") % int(wind_angle)
	return Loc.t("Entrance is leeward (%d°) — good") % int(wind_angle)
