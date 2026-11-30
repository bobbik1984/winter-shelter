class_name NightText
extends RefCounted

## D14 夜晚的文案：醒来原因、可选行动、整夜时间线、报告结局（CORE_GAMEPLAY §10）。只陈述 NightCurve 算出来的事实。

static func clock(bed_minutes: float, minute: float) -> String:
	var m := int(bed_minutes + minute) % 1440
	return "%02d:%02d" % [m / 60, m % 60]

static func event_title(ev: String) -> String:
	match ev:
		NightCurve.EV_COLD: return Loc.t("You wake up cold")
		NightCurve.EV_CRITICAL: return Loc.t("You wake up shivering violently")
		NightCurve.EV_FIRE_DYING: return Loc.t("The fire is burning down")
		NightCurve.EV_FIRE_OUT: return Loc.t("The fire has gone out and the cold is creeping in")
		NightCurve.EV_WET_FEET: return Loc.t("Your feet are freezing")
		NightCurve.EV_NO_VENT: return Loc.t("A pounding headache")
		NightCurve.EV_VENT_CLOGGED: return Loc.t("Headache: the vent is blocked")
		NightCurve.EV_SNOW_LOAD: return Loc.t("The roof sags under new snow")
		NightCurve.EV_SELF: return Loc.t("You wake yourself")
		NightCurve.EV_FIRE_WATCH: return Loc.t("Fire watch: the fire is low")
	return ev

static func event_body(ev: String, warmth: float) -> String:
	match ev:
		NightCurve.EV_COLD: return Loc.t("Body warmth %d. The cold woke you — do something, or try to sleep on.") % int(warmth)
		NightCurve.EV_CRITICAL: return Loc.t("Body warmth %d. You are dangerously cold. Move in your bedding or use an available heat source.") % int(warmth)
		NightCurve.EV_FIRE_DYING: return Loc.t("The fire is low. Add fuel if you need its heat; the remaining burn time depends on the weather.")
		NightCurve.EV_FIRE_OUT: return Loc.t("Body warmth %d. There is still wood in your pile — you can get it going again.") % int(warmth)
		NightCurve.EV_WET_FEET: return Loc.t("You went to bed in wet socks. Wet layers insulate less effectively.")
		NightCurve.EV_NO_VENT: return Loc.t("There is no open vent. Clear an air passage before going back to sleep.")
		NightCurve.EV_VENT_CLOGGED: return Loc.t("New snow has buried the vent. The air is getting thick.")
		NightCurve.EV_SNOW_LOAD: return Loc.t("Snow is piling on the boughs above you. If it caves in, the cold gets in.")
		NightCurve.EV_SELF: return Loc.t("Body warmth %d. Awake by choice, before the cold wakes you: check your shelter and bedding, then sleep again. Every wake costs sleep.") % int(warmth)
		NightCurve.EV_FIRE_WATCH: return Loc.t("Body warmth %d. You woke as planned, while still warm — feed it now and it keeps you warm.") % int(warmth)
	return ""

## 为什么现在没法添柴（Hard ≠ Obscure：选项不能无声地消失）。能添柴时为空。
static func fire_note(n: NightCurve) -> String:
	if n._fire_factor() <= 0.0:
		return Loc.t("Snow shelter: no indoor fire. The outside fire warms you only when you go out to its heat circle; it does not block cold air at the entrance. Get out of bed to tend it or gather wood.")
	if n.has_fire_place and n.stock_logs > 0:
		return Loc.t("Tent: fuel goes into the chimney stove inside.") if n._shelter == "Tent" else Loc.t("Open shelter: fuel goes into the fire at the opening. Get out of bed to move around or gather more wood.")
	if n.has_fire_place:
		return Loc.t("No fire to tend: you have no logs left.") if n.fire_minutes <= 0.0 else Loc.t("No spare logs for the fire.")
	if n.fire_blocked == "wind":
		return Loc.t("No fire to tend: the wind here is too strong to keep one going.")
	return Loc.t("No fire to tend: you didn't build one near your bed.")

static func action_label(a: String, n: NightCurve, t: Tuning) -> String:
	match a:
		NightCurve.ACT_ADD_WOOD:
			var logs := mini(n.stock_logs, t.night_add_wood_logs)
			return (Loc.t("Stoke the tent stove: %d logs, +%d min (%d left)") if n._shelter == "Tent" else Loc.t("Tend the fire at the opening: %d logs, +%d min (%d left)")) % [logs, int(round(logs * n.log_minutes)), n.stock_logs - logs]
		NightCurve.ACT_EXERCISE:
			var minutes := n.exercise_minutes()
			var gain := minf(t.warmth_max, n.warmth - n.loss_per_hour() * minutes / 60.0 + n.exercise_gain()) - n.warmth
			return Loc.t("Move in your bedding (%+d warmth net, %d min; costs sleep)") % [roundi(gain), ceili(minutes)]
		NightCurve.ACT_CLEAR_VENT: return Loc.t("Poke the vent clear")
		NightCurve.ACT_KNOCK_SNOW: return Loc.t("Knock the snow off the roof")
		NightCurve.ACT_DRY_SOCKS: return Loc.t("Dry your socks and boots by the fire")
		NightCurve.ACT_GET_UP: return Loc.t("Get out of bed: move, tend a fire or gather wood (exposure continues)")
		NightCurve.ACT_SLEEP: return Loc.t("Go back to sleep  [Enter]")
	return a

static func action_done(a: String) -> String:
	match a:
		NightCurve.ACT_ADD_WOOD: return Loc.t("added wood")
		NightCurve.ACT_EXERCISE: return Loc.t("got up and moved")
		NightCurve.ACT_CLEAR_VENT: return Loc.t("cleared the vent")
		NightCurve.ACT_KNOCK_SNOW: return Loc.t("knocked the snow off")
		NightCurve.ACT_DRY_SOCKS: return Loc.t("dried socks and boots")
		NightCurve.ACT_GET_UP: return Loc.t("got out of bed")
		"awake": return Loc.t("awake in the world; exposure continued")
	return ""

static func event_short(ev: String) -> String:
	match ev:
		NightCurve.EV_COLD: return Loc.t("woke cold")
		NightCurve.EV_CRITICAL: return Loc.t("woke shivering")
		NightCurve.EV_FIRE_DYING: return Loc.t("fire burning down")
		NightCurve.EV_FIRE_OUT: return Loc.t("fire out, getting cold")
		NightCurve.EV_WET_FEET: return Loc.t("cold wet feet")
		NightCurve.EV_NO_VENT: return Loc.t("stale air, no vent")
		NightCurve.EV_VENT_CLOGGED: return Loc.t("vent blocked")
		NightCurve.EV_SNOW_LOAD: return Loc.t("snow on the roof")
		NightCurve.EV_SELF: return Loc.t("woke yourself")
		NightCurve.EV_FIRE_WATCH: return Loc.t("fire watch")
	return ev

## "21:40 火要灭了 → 添柴 · 02:10 冻醒（38）→ 起来活动"
static func timeline(res: Dictionary, bed_minutes: float) -> String:
	var parts: Array[String] = []
	var cur := ""
	for e in res["timeline"]:
		if e["kind"] == "event":
			if cur != "":
				parts.append(cur)
			cur = "%s %s (%d)" % [clock(bed_minutes, float(e["minute"])), event_short(String(e["id"])), int(e["warmth"])]
		elif e["kind"] == "action" and action_done(String(e["id"])) != "":
			cur += " → " + action_done(String(e["id"]))
	if cur != "":
		parts.append(cur)
	if parts.is_empty():
		return Loc.t("Your night: you slept through until dawn.")
	return Loc.t("Your night: ") + "  ·  ".join(parts)

static func title(res: Dictionary, wet: bool) -> String:
	match String(res["outcome"]):
		"SAFE":
			for event: Dictionary in res.get("timeline", []):
				if event.kind == "event" and event.id in [NightCurve.EV_COLD, NightCurve.EV_CRITICAL]:
					return Loc.t("SAFE AT DAWN AFTER A COLD WAKE")
			return Loc.t("SURVIVED COZY")
		"COLD": return Loc.t("SURVIVED, COLD")
	if String(res["cause"]) == "suffocated":
		return Loc.t("SUFFOCATED")
	return Loc.t("SOAKED THROUGH") if wet else Loc.t("SEVERE HYPOTHERMIA")

## The two losses and the heat offset are warmth points per game hour at this moment.
static func bed_heat(facts: Dictionary) -> String:
	var loss := Loc.t("Air and ground −%.1f warmth/h") % float(facts.loss)
	if float(facts.wet) > 0.0:
		loss += Loc.t(" · wet clothing −%.1f/h") % float(facts.wet)
	return loss + "\n" + fire_at_bed(facts)

static func fire_at_bed(facts: Dictionary) -> String:
	if facts.reach == "outside":
		if facts.state == "burning":
			return Loc.t("The fire is burning outside. Its heat cannot reach this bed.")
		return Loc.t("Even a lit doorway fire cannot warm this enclosed bed.")
	var reach := Loc.t("Fire can warm the bed.")
	if facts.reach == "opening":
		reach = Loc.t("Fire warms only the open side.")
	elif facts.reach == "reflector":
		reach = Loc.t("The reflector directs fire heat toward the bed.")
	var status: String
	match facts.state:
		"burning":
			status = Loc.t("+%.1f warmth/h · about %d min of fuel alight.") % [float(facts.fire), ceili(float(facts.fuel_minutes))]
		"wind":
			status = Loc.t("Too exposed to wind to keep a fire lit here.")
		"out", "unlit":
			status = Loc.t("Fire out · spare wood available.") if int(facts.wood_left) > 0 else Loc.t("Fire out · no spare wood.")
		_:
			status = Loc.t("No burning fire within reach.")
	return reach + " " + status

static func conclusion(res: Dictionary) -> String:
	var lo := int(res["min_warmth"])
	var w := int(res["wakes"])
	match String(res["outcome"]):
		"SAFE": return Loc.t("You made it to dawn in good condition. Lowest body warmth %d.") % lo
		"COLD":
			return Loc.t("Lowest warmth %d · unplanned wakes %d.") % [lo, w]
	if String(res["cause"]) == "suffocated":
		return Loc.t("The air ran out in a shelter with no vent. You woke with the warning and went back to sleep.")
	return Loc.t("Your warmth fell to %d. You suffered severe hypothermia.") % lo

## "三样只受一样"（[OB]）：同时承受了冷 / 睡地面 / 湿中的两样以上。
static func three_comforts(input: Dictionary, res: Dictionary, t: Tuning) -> String:
	var bad: Array[String] = []
	if float(res["protection"]) < 0.6:
		bad.append(Loc.t("the cold"))
	if float(input.get("bedding_quality", 0.0)) < 0.5:
		bad.append(Loc.t("the bare ground"))
	if NightSimulator.wet_fraction(float(input.get("dampness", 0.0)), t) > 0.5:
		bad.append(Loc.t("wet clothes"))
	if bad.size() < 2:
		return ""
	return Loc.t("You took on %s at the same time. \"Cold, the ground, or hunger — only one of those at a time.\"") % " + ".join(bad)

static func boots_line(res: Dictionary) -> String:
	return Loc.t("Wet kit and no drying fire during sleep — cold, damp boots made the night harder.") if bool(res.get("boots_frozen", false)) else ""

## 报告：夜晚得分一行（总分 + 三项 + 睡了多久）。
static func score_line(res: Dictionary) -> String:
	return Loc.t("Night score %d / 100   ·   warmth %d  ·  sleep %d  ·  health %d   ·   slept about %.1f h") % [
		int(res.get("score", 0)), int(res.get("score_warmth", 0)), int(res.get("score_sleep", 0)), int(res.get("score_health", 0)), float(res.get("sleep_h", 0.0))]
