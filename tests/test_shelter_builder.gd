extends RefCounted

## T2.4–T2.7 4 策略庇护所：选址推荐/校验、5 阶推进、Warmth/NightSim 联调。

const BuilderScript = preload("res://scripts/systems/shelter_builder.gd")
const WarmthScript = preload("res://scripts/player/warmth_controller.gd")

var _passed := 0
var _failures: Array[String] = []


func run() -> Dictionary:
	_passed = 0
	_failures = []
	var tuning := load("res://resources/tuning.tres") as Tuning
	if tuning == null:
		_failures.append("无法加载 resources/tuning.tres")
		return {"passed": 0, "failures": _failures}

	var builder = BuilderScript.new()
	builder.set_site_conditions(2.15, 16.0, false)
	_test_raised_cave(builder, tuning)
	_test_shallow_trench(builder)
	_test_lean_to(builder, tuning)
	_test_stage_titles(builder)
	_test_time_budget(builder, tuning)
	_test_digging_stages(builder, tuning)
	_test_local_recommendations(builder, tuning)
	_test_rock_bed(tuning)
	builder.free()
	return {"passed": _passed, "failures": _failures}

func _test_local_recommendations(builder: ShelterBuilder, tuning: Tuning) -> void:
	var daylight := 90.0
	var learned := ["RaisedCave", "BasicCave", "SnowTrench"]
	var options := {}
	for tool in ["shovel", "pot"]:
		for id in learned:
			options[id] = ShelterSite.remaining_minutes(builder.presets[id], 0, 1.0, tool, 1.0, daylight, 0.0, tuning)
		var expected := "BasicCave" if tool == "shovel" else "SnowTrench"
		_check(BuildMode.recommend_local(options, [], true, daylight) == expected, tool + " + 90 min: select a shelter that fits")
	options.RockOverhang = {"total": 30.0}
	_check(BuildMode.recommend_local(options, [], true, daylight) == "RockOverhang", "storm: valid rock in front of player takes priority")
	_check(BuildMode.recommend_local(options, [], true, 0.0) == "RockOverhang", "after dark: shortest local fallback")
	_check(BuildMode.recommend_local({"RaisedCave": {"total": 105.0}}, [], true, 40.0).is_empty(), "storm: do not recommend an unaffordable cave")
	_check(BuildMode.recommend_local({"Tent": {"total": 30.0}}, [], true, 15.0) == "Tent", "tent-only gear stays tent-only in short daylight")
	_check(BuildMode.recommend_local({}, ["RaisedCave"], true, daylight).is_empty(), "no legal plan at this spot")
	var preview := BuildMode.new()
	preview.add_child(preview._builder)
	preview.tuning = tuning
	preview.preset_id = "TreeWell"
	var thick := preview.interior_text()
	preview.toggle_vents()
	preview.toggle_roof()
	_check(preview.vent_count == 1 and preview.quick_roof and preview.interior_text() != thick, "tree well changes branch roof but has no vent tube")
	preview.preset_id = "Tent"
	preview.toggle_roof()
	_check(preview.quick_roof and preview.interior_text() == Loc.t("Tent on your back — no firewood, slower. Pitch it before you gather wood."), "tent receives kit details and no snow roof control")
	preview.free()

func _test_rock_bed(t: Tuning) -> void:
	var previous := LandFeatures.wind_rocks
	var rock := {"pos": Vector2.ZERO, "h": 2.0, "w": 1.0, "r": 0.8}
	LandFeatures.wind_rocks = [rock]
	var open := LandFeatures.rock_bed(Vector2.ZERO, Vector3.LEFT, PackedVector2Array(), t)
	_check(not open.is_empty() and open.point.x > 0.0 and open.rock_wind_cover > 0.0,
		"岩檐床落在匹配岩体的真实风影中")
	var trunks := PackedVector2Array()
	for x in range(0, ceili(t.rock_max_dist_m) + 1):
		for z in range(-ceili(t.rock_max_dist_m), ceili(t.rock_max_dist_m) + 1):
			trunks.append(Vector2(x, z))
	_check(LandFeatures.rock_bed(Vector2.ZERO, Vector3.LEFT, trunks, t).is_empty(),
		"背风处没有净空时，不能把岩床挪到风影外仍称岩檐")
	LandFeatures.wind_rocks = previous

func _test_digging_stages(builder: ShelterBuilder, tuning: Tuning) -> void:
	# Check exact construction tasks, independently of the preset's digging list.
	var excavation := {"RaisedCave":[0, 1], "BasicCave":[0, 1], "SnowTrench":[0], "Quinzhee":[0, 2]}
	var site := ShelterSite.new()
	site.builder = builder
	for preset in builder.presets:
		builder.select_preset(preset)
		var digging: Array = excavation.get(preset, [])
		for stage in ShelterBuilder.STAGES_MAX:
			builder.current_stage = stage
			var shovel := site.stage_minutes("shovel", tuning)
			var pot_factor := tuning.no_shovel_dig_factor if stage in digging else 1.0
			var hands_factor := tuning.bare_hands_dig_factor if stage in digging else 1.0
			_check(is_equal_approx(site.stage_minutes("pot", tuning), shovel * pot_factor)
				and is_equal_approx(site.stage_minutes("hands", tuning), shovel * hands_factor),
				"%s 工序 %d 的工具倍率与工序类型一致" % [preset, stage + 1])
	site.free()

func _test_time_budget(builder: ShelterBuilder, tuning: Tuning) -> void:
	var p: ShelterPreset = builder.presets["RaisedCave"]
	var roof := tuning.quick_roof_time_factor
	var day_cave := ShelterSite.remaining_minutes(builder.presets["BasicCave"], 0, 1.0, "pot", 1.0, INF, 0.0, tuning)
	_check(is_equal_approx(day_cave.total, 144.0), "白天用锅建小雪洞只计两道挖雪工序，共 144 分钟")
	var late_cave := ShelterSite.remaining_minutes(p, 0, 1.0, "pot", 1.0, 0.0, 0.0, tuning)
	_check(is_equal_approx(late_cave.total, 343.0), "从日落开工的高床雪洞用锅工期含夜间减速，共 343 分钟")
	var warmth_eff := 0.8
	var site := ShelterSite.new()
	site.builder = builder
	site.time_factor = roof
	builder.select_preset(p.preset_id)
	var expected := 0.0
	for s in range(ShelterBuilder.STAGES_MAX):
		builder.current_stage = s
		var efficiency := GameRules.work_efficiency(warmth_eff, 5.0 - expected, tuning)
		expected += site.stage_minutes("pot", tuning) / efficiency
	var plan := ShelterSite.remaining_minutes(p, 0, roof, "pot", warmth_eff, 5.0, 0.0, tuning)
	_check(is_equal_approx(plan.total, expected), "薄顶、锅铲、体温与跨过日落的完工估时逐步匹配施工")
	p = builder.presets["Quinzhee"]
	var start := ShelterSite.remaining_minutes(p, 0, 1.0, "shovel", 1.0, 1440.0, 0.0, tuning)
	_check(is_equal_approx(start.total, p.build_minutes_total + tuning.quinzhee_set_minutes), "雪堆屋预估包含一次完整凝结")
	var left := ShelterSite.remaining_minutes(p, 2, 1.0, "shovel", 1.0, 1440.0, 7.0, tuning)
	var ready := ShelterSite.remaining_minutes(p, 2, 1.0, "shovel", 1.0, 1440.0, 0.0, tuning)
	_check(is_equal_approx(left.total - ready.total, 7.0) and left.wait == 7.0 and ready.wait == 0.0, "等待中过去的分钟不再计入完工预估")
	var done := ShelterSite.remaining_minutes(p, ShelterBuilder.STAGES_MAX, 1.0, "shovel", 1.0, 0.0, 0.0, tuning)
	_check(done.total == 0.0 and done.wait == 0.0, "完工处预算为零")
	site.free()


func _test_raised_cave(builder, tuning: Tuning) -> void:
	builder.set_site_conditions(2.15, 16.0, false)
	var recommended: String = builder.recommend_preset_for_site(2.15, 16.0, false)
	_check(recommended == "RaisedCave", "深雪坡应推荐 RaisedCave，实际 %s" % recommended)
	_check(builder.validate_site("RaisedCave", 2.15, 16.0, false)["ok"], "RaisedCave 应通过校验")

	var begin: Dictionary = builder.begin_build("RaisedCave", 2.15, 16.0, false)
	_check(bool(begin.get("ok", false)), "begin_build RaisedCave 应成功")

	var last_stage := {}
	for _i in range(5):
		last_stage = builder.advance_stage()
	_check(builder.current_stage == 5, "5 阶推进后 current_stage 应为 5")
	_check(is_equal_approx(builder.completion_ratio, 1.0), "完工度应为 1.0")
	_check(int(last_stage.get("shelter_level", -1)) == 2, "第 5 阶 shelter_level 应为 2")
	_check(String(last_stage.get("stage_title", "")).length() > 0, "第 5 阶应有 stage_title")
	_check(float(last_stage.get("wind_muffle", 0.0)) >= 0.6, "第 5 阶风声衰减应 >=0.6")
	_check(not bool(builder.active_preset().allows_open_fire), "雪洞不允许明火")

	var warmth = WarmthScript.new()
	warmth.tuning = tuning
	warmth.body_warmth = 100.0
	var input: Dictionary = builder.build_night_sim_input(warmth)
	_check(input["shelter_type"] == "RaisedCave", "NightSim 输入类型应为 RaisedCave")
	_check(is_equal_approx(float(input["completion_ratio"]), 1.0), "输入完工度应为 1.0")
	_check(bool(input["has_cold_pit"]), "高床雪洞应含冷气坑")
	_check(bool(input["has_raised_bed"]), "高床雪洞应含抬高睡床")
	_check(int(input["vent_count"]) == 1, "第 5 阶应有通风管")
	_check(is_equal_approx(float(input["starting_warmth"]), 100.0), "应透传 Warmth 100")

	var report := NightSimulator.evaluate(input, tuning)
	_check(report["outcome"] == "SAFE", "满阶高床雪洞应 SAFE，实际 %s" % report["outcome"])
	_check(String(report["outcome_title"]).contains("SURVIVED"), "outcome_title 应可读")
	warmth.free()


func _test_shallow_trench(builder) -> void:
	builder.set_site_conditions(0.65, 10.0, false)
	var recommended: String = builder.recommend_preset_for_site(0.65, 10.0, false)
	_check(recommended == "SnowTrench", "浅雪区应推荐 SnowTrench，实际 %s" % recommended)

	var raised: Dictionary = builder.validate_site("RaisedCave", 0.65, 10.0, false)
	_check(not bool(raised["ok"]), "浅雪区 RaisedCave 应被拒绝")
	_check(String(raised["reason"]).contains("Snow too shallow"), "拒绝原因应说明雪深不足")
	var trench: Dictionary = builder.validate_site("SnowTrench", 0.65, 10.0, false)
	_check(bool(trench["ok"]), "浅雪区 SnowTrench 应通过")

	var begin: Dictionary = builder.begin_build("SnowTrench", 0.65, 10.0, false)
	_check(bool(begin.get("ok", false)), "begin_build SnowTrench 应成功")
	for _i in range(5):
		builder.advance_stage()
	var input: Dictionary = builder.build_night_sim_input(null)
	_check(bool(input["has_snow_wall"]), "浅雪雪沟应标记砌墙变体")
	_check(int(input["vent_count"]) == 1, "满阶雪沟应完成通风/封顶")
	_check(not bool(input["fire_lit"]), "雪沟不允许开放火")


func _test_lean_to(builder, tuning: Tuning) -> void:
	builder.set_site_conditions(0.20, 10.0, true)
	var recommended: String = builder.recommend_preset_for_site(0.20, 10.0, true)
	_check(recommended == "LeanTo", "树根旁浅雪应推荐 LeanTo，实际 %s" % recommended)
	var validation: Dictionary = builder.validate_site("LeanTo", 0.20, 10.0, true)
	_check(bool(validation["ok"]), "LeanTo 在树根旁应通过校验")

	builder.begin_build("LeanTo", 0.20, 10.0, true)
	var preset = builder.active_preset()
	_check(preset.allows_open_fire, "LeanTo 应允许开放反射火")
	for _i in range(5):
		builder.advance_stage()
	var warmth = WarmthScript.new()
	warmth.tuning = tuning
	warmth.body_warmth = 84.0
	var input: Dictionary = builder.build_night_sim_input(warmth)
	_check(bool(input["fire_lit"]), "满阶 LeanTo 应点火")
	_check(bool(input["fire_held"]), "满阶 LeanTo 火应保持")
	_check(bool(input["has_reflector_wall"]), "满阶 LeanTo 应有反射墙")
	_check(is_equal_approx(float(input["starting_warmth"]), 84.0), "应透传 Warmth 84")
	var report := NightSimulator.evaluate(input, tuning)
	_check(report["details"]["fire_reaches_dawn"], "备柴应能烧到天亮")
	warmth.free()


func _test_stage_titles(builder) -> void:
	builder.begin_build("RaisedCave", 2.15, 16.0, false)
	var seen: Array[String] = []
	for _i in range(5):
		var stage: Dictionary = builder.advance_stage()
		seen.append(str(stage["stage_title"]))
	_check(seen[4].contains("Lantern") or seen[4].contains("candle"),
		"RaisedCave 第 5 阶应点亮烛灯，实际 %s" % seen[4])
	_check(builder.current_stage == 5, "阶段应停在 5")
	var overflow: Dictionary = builder.advance_stage()
	_check(int(overflow["stage"]) == 5, "超过 5 阶不应继续增加")
	_check(is_equal_approx(float(overflow["completion_ratio"]), 1.0), "超过 5 阶完工度保持 1.0")


func _check(condition: bool, message: String) -> void:
	if condition:
		_passed += 1
	else:
		_failures.append(message)
