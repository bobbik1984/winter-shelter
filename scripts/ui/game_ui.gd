class_name GameUI
extends CanvasLayer

## 游戏循环的屏幕 UI（代码构建）：交互提示 + 进度、背包托盘、消息、建造面板、
## 开场简报（T2.9）、入夜黑屏与 6 维报告（T2.8 / T3.7）。样式与现有 HUD 卡片一致。

const INK := Color(0.035, 0.05, 0.075, 0.88)
const CREAM := Color(0.96, 0.91, 0.80)
const MUTED := Color(0.75, 0.78, 0.84)
const AMBER := Color(1.0, 0.62, 0.20)

signal report_retry_requested
signal briefing_key_requested(key: Key)

func show_loading() -> void:
	var shade := ColorRect.new()
	shade.name = "MapLoading"
	shade.color = INK
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.add_child(center)
	center.add_child(_label(Loc.t("Loading the selected map…"), 28, CREAM))
	get_child(0).add_child(shade)

var _prompt_card: PanelContainer
var _prompt_label: Label
var _progress: ProgressBar
var _tray: Label
var _objective: Label
var _action_disclosure: Button
var _short_action := ""
## 「第一步」清单：每个里程碑一行，做完打勾，当前这一步高亮（参考图里的 First Steps）。
var _steps_box: VBoxContainer
var _step_labels: Array[Label] = []
var _steps_text := ""
## 背包格子：小色块 + 数量，满了变琥珀色（参考图里的格子背包，不画物品图）。
var _slot_box: HBoxContainer
var _slot_labels: Array[Label] = []
var _tray_card: PanelContainer
var _details_open := false
var _toast_panel: PanelContainer
var _toast: Label
var _toast_t := 0.0
var _build_card: PanelContainer
var _build_title: Label
var _build_budget: Label
var _build_reason: Label
var _build_info: Label
var _briefing: Control
var _briefing_loadout: Label
var _briefing_options_open := false
var _briefing_options: ScrollContainer
var _briefing_first_action: Label
var _briefing_lesson: Label
var _briefing_toggle: Button
var _fade: ColorRect
var _report: Control
var _report_box: VBoxContainer
var has_camp_report := false
var _pause: Control
## [I] 情报面板（= [H] 野外手册）与庇护所 HUD 卡片（第三次评审）。
var _intel: Control   # 全屏遮罩，内含情报卡片
var _intel_tabs: Array = []
var _intel_idx := 0
var _intel_tabs_row: HBoxContainer
var _intel_body: Label
## 情报正文和庇护所图鉴共用翻页入口，图鉴单独给原图留出画面。
var _intel_cards: VBoxContainer
var _intel_scroll: ScrollContainer
var _intel_pages: Control
var _guide_panel: PanelContainer
var _guide_cards: Array = []
var _guide_index := 0
var _shelter_card: PanelContainer
var _shelter_title: Label
var _shelter_line: Label
var _day_hud_on := true
## D16 建造特写面板。
var _focus_panel: PanelContainer
var _focus_title: Label
var _focus_needs: Label
var _focus_time: Label
var _focus_keys: Label
var _focus_progress: ProgressBar
var _credits: Control
var _build_keys: Label
var _vignette: Control
var _vignette_tex: TextureRect
## D14 夜晚：HUD（时钟 / 体温 / 曲线）与醒来面板。
var _night_hud: PanelContainer
var _night_clock: Label
var _night_hint: Label
var _night_graph: NightGraph
var _night_event: PanelContainer
var _night_event_box: VBoxContainer
## 触屏按钮占的区域（TouchControls 写入），世界标签不能压上去。
var touch_rects: Array[Rect2] = []

func _ready() -> void:
	layer = 5
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	# 交互提示（底部居中）
	_prompt_card = _card(AMBER)
	_prompt_card.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_prompt_card.position = Vector2(-190, -92) if TouchMode.enabled else Vector2(-220, -150)
	_prompt_card.custom_minimum_size = Vector2(240, 0)
	root.add_child(_prompt_card)
	var pv := VBoxContainer.new()
	_prompt_card.add_child(pv)
	_prompt_label = _label("", 17, CREAM)
	_prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pv.add_child(_prompt_label)
	_progress = ProgressBar.new()
	_progress.custom_minimum_size = Vector2(0, 6)
	_progress.show_percentage = false
	_progress.max_value = 1.0
	var fill := StyleBoxFlat.new()
	fill.bg_color = AMBER
	_progress.add_theme_stylebox_override("fill", fill)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(1, 1, 1, 0.12)
	_progress.add_theme_stylebox_override("background", bg)
	pv.add_child(_progress)
	_prompt_card.visible = false

	# 背包托盘（左下，操作说明上方；触屏模式紧凑挂在保暖卡下方，长说明默认折叠点开看详情）
	var tray_card := _card(Color(0.62, 0.78, 0.95))
	_tray_card = tray_card
	if TouchMode.enabled:
		tray_card.position = Vector2(10, 86)   # 左下留给摇杆；每帧按保暖卡底边动态对齐
		var ts := tray_card.get_theme_stylebox("panel").duplicate() as StyleBoxFlat
		ts.content_margin_left = 9
		ts.content_margin_right = 9
		ts.content_margin_top = 6
		ts.content_margin_bottom = 6
		tray_card.add_theme_stylebox_override("panel", ts)
	else:
		tray_card.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
		tray_card.grow_vertical = Control.GROW_DIRECTION_BEGIN
		tray_card.offset_left = 32.0
		tray_card.offset_bottom = -64.0
		tray_card.offset_top = -64.0
	root.add_child(tray_card)
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 3 if TouchMode.enabled else 4)
	tray_card.add_child(tv)
	_action_disclosure = _panel_button(tv, "ActionDisclosure", "", 0)
	_action_disclosure.flat = true
	_action_disclosure.focus_mode = Control.FOCUS_NONE
	_action_disclosure.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_action_disclosure.custom_minimum_size.y = 44 if TouchMode.enabled else 36
	_action_disclosure.add_theme_color_override("font_color", AMBER)
	_action_disclosure.add_theme_font_size_override("font_size", 18)
	_action_disclosure.pressed.connect(toggle_day_details)
	_objective = _label("", 12 if TouchMode.enabled else 14, AMBER)
	_objective.name = "ObjectiveDetail"
	_objective.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_objective.custom_minimum_size.x = 270 if TouchMode.enabled else 390
	_objective.hide()
	# 清单在提示句上面：先看"我在哪一步"，下面才是这一步具体怎么做
	_steps_box = VBoxContainer.new()
	_steps_box.name = "FirstSteps"
	_steps_box.hide()
	_steps_box.add_theme_constant_override("separation", 1)
	tv.add_child(_steps_box)
	tv.add_child(_objective)
	_tray = _label("", 13, CREAM)
	_tray.visible = false   # 旧的文字托盘，由下面的格子取代（留着给测试 / 兼容）
	tv.add_child(_tray)
	_slot_box = HBoxContainer.new()
	_slot_box.name = "PackSlots"
	_slot_box.hide()
	_slot_box.add_theme_constant_override("separation", 6 if TouchMode.enabled else 14)
	tv.add_child(_slot_box)
	for c in [Color(0.55, 0.36, 0.2), Color(0.93, 0.92, 0.88), Color(0.78, 0.66, 0.36)]:
		var slot_panel := PanelContainer.new()
		slot_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sps := StyleBoxFlat.new()
		sps.bg_color = Color(1, 1, 1, 0.04)
		sps.border_color = Color(1, 1, 1, 0.14)
		sps.set_border_width_all(1)
		sps.set_corner_radius_all(4)
		sps.content_margin_left = 5 if TouchMode.enabled else 8
		sps.content_margin_right = 5 if TouchMode.enabled else 8
		sps.content_margin_top = 2 if TouchMode.enabled else 3
		sps.content_margin_bottom = 2 if TouchMode.enabled else 3
		slot_panel.add_theme_stylebox_override("panel", sps)
		var chip := HBoxContainer.new()
		chip.add_theme_constant_override("separation", 4 if TouchMode.enabled else 6)
		chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sw := ColorRect.new()
		sw.color = c
		sw.custom_minimum_size = Vector2(10, 10) if TouchMode.enabled else Vector2(12, 12)
		sw.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		sw.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chip.add_child(sw)
		var lb := _label("", 11 if TouchMode.enabled else 13, CREAM)
		chip.add_child(lb)
		_slot_labels.append(lb)
		slot_panel.add_child(chip)
		_slot_box.add_child(slot_panel)

	# 消息（顶部居中，配深色半透明底框，不再把无底白字直接压在雪地上）
	_toast_panel = _card(Color(0.62, 0.78, 0.95))
	var tp_style := _toast_panel.get_theme_stylebox("panel").duplicate() as StyleBoxFlat
	tp_style.bg_color = Color(0.024, 0.038, 0.064, 0.84)
	tp_style.border_width_left = 2
	tp_style.content_margin_left = 14
	tp_style.content_margin_right = 14
	tp_style.content_margin_top = 7
	tp_style.content_margin_bottom = 7
	_toast_panel.add_theme_stylebox_override("panel", tp_style)
	_toast_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_toast_panel.position = Vector2(-210, 62) if TouchMode.enabled else Vector2(-320, 180)
	_toast_panel.custom_minimum_size = Vector2(420 if TouchMode.enabled else 640, 0)
	_toast_panel.visible = false
	root.add_child(_toast_panel)
	_toast = _label("", 14 if TouchMode.enabled else 16, CREAM)
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_toast_panel.add_child(_toast)

	# 建造面板
	_build_card = _card(Color(0.45, 1.0, 0.55))
	_build_card.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_build_card.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_build_card.offset_left = -300.0 if TouchMode.enabled else -330.0
	_build_card.offset_top = -16.0
	_build_card.offset_bottom = -16.0
	_build_card.custom_minimum_size = Vector2(520 if TouchMode.enabled else 660, 0)
	root.add_child(_build_card)
	var bv := VBoxContainer.new()
	bv.add_theme_constant_override("separation", 2)
	_build_card.add_child(bv)
	_build_title = _label("", 16, CREAM)
	_build_budget = _label("", 19, AMBER)
	_build_budget.name = "BuildPreviewBudget"
	_build_budget.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_build_reason = _label("", 13, CREAM)
	_build_reason.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_build_info = _label("", 12, MUTED)
	_build_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bv.add_child(_build_title)
	bv.add_child(_build_budget)
	bv.add_child(_build_reason)
	bv.add_child(_build_info)
	_build_keys = _label(Loc.t("[Tab] shelter type   [R] rotate entrance   [T] roof   [2] vents   [E] place   [B] cancel"), 12, MUTED)
	_build_keys.visible = not TouchMode.enabled
	bv.add_child(_build_keys)
	_build_card.visible = false

	_fade = ColorRect.new()
	_fade.color = Color(0.0, 0.0, 0.02, 0.0)
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_fade)

func _process(delta: float) -> void:
	if _toast_t > 0.0:
		_toast_t -= delta
		var a := clampf(_toast_t, 0.0, 1.0)
		_toast.modulate.a = a
		if _toast_panel:
			_toast_panel.modulate.a = a
			_toast_panel.visible = _toast_t > 0.0 and _toast.text != ""
	elif _toast_panel and _toast_panel.visible:
		_toast_panel.visible = false

func _card(accent: Color) -> PanelContainer:
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.032, 0.048, 0.075, 0.91)
	s.border_width_left = 3
	s.border_width_top = 1
	s.border_width_right = 1
	s.border_width_bottom = 1
	s.border_color = Color(accent.r, accent.g, accent.b, 0.78)
	s.corner_radius_top_left = 4
	s.corner_radius_bottom_left = 4
	s.corner_radius_top_right = 6
	s.corner_radius_bottom_right = 6
	s.shadow_color = Color(0, 0, 0, 0.36)
	s.shadow_size = 8
	s.shadow_offset = Vector2(0, 3)
	s.content_margin_left = 15
	s.content_margin_right = 15
	s.content_margin_top = 10
	s.content_margin_bottom = 10
	p.add_theme_stylebox_override("panel", s)
	return p

func _pill(text: String, font_size: int, fg: Color, bg: Color, border: Color, pad_x: int = 8, pad_y: int = 3) -> PanelContainer:
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(1)
	s.set_corner_radius_all(4)
	s.content_margin_left = pad_x
	s.content_margin_right = pad_x
	s.content_margin_top = pad_y
	s.content_margin_bottom = pad_y
	p.add_theme_stylebox_override("panel", s)
	var l := _label(text, font_size, fg)
	p.add_child(l)
	return p

func _label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

# ---------------------------------------------------------------- API

func set_prompt(text: String, progress: float) -> void:
	_prompt_card.visible = text != "" and not _build_card.visible
	_prompt_label.text = text
	_progress.value = progress
	_progress.visible = progress > 0.0

## 把操作提示放在 anchor（画布坐标）上方，不出屏。
func place_prompt(anchor: Vector2) -> void:
	if not _prompt_card.visible:
		return
	var view: Vector2 = get_viewport().get_visible_rect().size
	var sz := _prompt_card.size
	_prompt_card.global_position = Vector2(
		clampf(anchor.x - sz.x * 0.5, 12.0, view.x - sz.x - 12.0),
		clampf(anchor.y - sz.y - 10.0, 12.0, view.y - sz.y - 12.0))

func set_inventory(wood: int, bark: int, bedding: int, max_wood: int = 4, max_bedding: int = 4) -> void:
	_tray.text = Loc.t("Dry wood  %d/%d     Birch bark  %d     Bedding  %d/%d") % [wood, max_wood, bark, bedding, max_bedding]
	if _slot_labels.size() < 3:
		return
	var vals := [[Loc.t("Wood"), wood, max_wood], [Loc.t("Bark"), bark, -1], [Loc.t("Bedding"), bedding, max_bedding]]
	for i in 3:
		var v: Array = vals[i]
		var full: bool = int(v[2]) > 0 and int(v[1]) >= int(v[2])
		_slot_labels[i].text = ("%s %d/%d" % [v[0], v[1], v[2]]) if int(v[2]) > 0 else ("%s %d" % [v[0], v[1]])
		_slot_labels[i].add_theme_color_override("font_color", AMBER if full else CREAM)
		if full and not TouchMode.enabled:
			_slot_labels[i].text += " " + Loc.t("full")
		if _slot_box and i < _slot_box.get_child_count() and _slot_box.get_child(i) is PanelContainer:
			var sp := _slot_box.get_child(i) as PanelContainer
			var sps := sp.get_theme_stylebox("panel") as StyleBoxFlat
			if sps:
				sps.border_color = AMBER if full else Color(1, 1, 1, 0.14)
				sps.bg_color = Color(1.0, 0.62, 0.20, 0.14) if full else Color(1, 1, 1, 0.04)

## 「第一步」清单：steps = [{label, done}]，第一个没做完的是当前步。触屏只画一行进度（✓✓○○○ 2/5），省地方。
func set_steps(steps: Array) -> void:
	var key := str(steps)
	if key == _steps_text:
		return
	_steps_text = key
	var cur := -1
	var done_n := 0
	for i in steps.size():
		if bool(steps[i]["done"]):
			done_n += 1
		elif cur < 0:
			cur = i
	if TouchMode.enabled:
		for c in _step_labels:
			c.queue_free()
		_step_labels.clear()
		var marks := ""
		for st in steps:
			marks += "✓" if bool(st["done"]) else "○"
		var l := _label("%s %d/%d %s" % [marks, done_n, steps.size(), String(steps[cur]["label"]) if cur >= 0 else ""], 12, CREAM if cur >= 0 else MUTED)
		_steps_box.add_child(l)
		_step_labels.append(l)
		return
	while _step_labels.size() < steps.size():
		var l := _label("", 13, MUTED)
		_steps_box.add_child(l)
		_step_labels.append(l)
	for i in steps.size():
		var done := bool(steps[i]["done"])
		var l := _step_labels[i]
		l.text = ("✓ " if done else ("▸ " if i == cur else "○ ")) + String(steps[i]["label"])
		l.add_theme_color_override("font_color", Color(0.55, 0.85, 0.6) if done else (AMBER if i == cur else MUTED))

func set_objective(text: String, short_action: String) -> void:
	_objective.text = text
	if short_action != _short_action:
		_short_action = short_action
		_refresh_action_button()

func _refresh_action_button() -> void:
	_action_disclosure.text = ("▾  " if _details_open else "▸  ") + _short_action
	_action_disclosure.tooltip_text = Loc.t("Hide details") if _details_open else Loc.t("Show details")

func details_open() -> bool:
	return _details_open

func toggle_day_details() -> void:
	if not _action_disclosure.is_visible_in_tree():
		return
	_details_open = not _details_open
	_steps_box.visible = _details_open
	_objective.visible = _details_open
	_slot_box.visible = _details_open
	_tray_card.reset_size()
	_refresh_action_button()

## D18 / U1：手机左上紧凑任务条点击展开/收起详情，不侵占雪坡视野。
func action_button_at(pos: Vector2) -> bool:
	return _action_disclosure.is_visible_in_tree() and _action_disclosure.get_global_rect().has_point(pos)

## D18 / U1：手机左侧卡片栈随紧凑保暖卡底边顺排，不留空白也不重叠。
func sync_touch_stack(warmth_bottom: float) -> void:
	if not TouchMode.enabled or _tray_card == null:
		return
	_tray_card.position = Vector2(10.0, warmth_bottom + 6.0)
	if _shelter_card and _shelter_card.visible:
		_shelter_card.position.y = _tray_card.position.y + _tray_card.size.y + 6.0

func toast(text: String, seconds: float = 4.0) -> void:
	_toast.text = text
	_toast_t = seconds if text != "" else 0.0
	_toast.modulate.a = 1.0 if _toast_t > 0.0 else 0.0
	if _toast_panel:
		_toast_panel.modulate.a = _toast.modulate.a
		_toast_panel.visible = _toast_t > 0.0

func show_build(visible_: bool, title: String = "", reason: String = "", ok: bool = true, info: String = "", budget: String = "") -> void:
	_build_card.visible = visible_
	if not visible_:
		return
	_build_title.text = title
	_build_budget.text = budget
	_build_budget.visible = budget != ""
	_build_reason.text = reason
	_build_reason.add_theme_color_override("font_color", Color(0.55, 1.0, 0.6) if ok else Color(1.0, 0.5, 0.42))
	_build_info.text = info
	_build_info.visible = _details_open
	_build_keys.visible = not TouchMode.enabled and _details_open
	var s := _build_card.get_theme_stylebox("panel") as StyleBoxFlat
	s.border_color = Color(0.45, 1.0, 0.55) if ok else Color(1.0, 0.35, 0.25)

func set_fade(a: float) -> void:
	_fade.color.a = a

func _tent_kit_line() -> String:
	if LevelState.tent_kit:
		return Loc.t("[T] Tent kit ON — slower, no firewood on your back")
	return Loc.t("[T] Tent kit OFF — chapter equipment")

## 简报页切换装备时即时更新显示（不重建整个简报）。
func set_tent_kit(first_action: String, lesson: String) -> void:
	if is_instance_valid(_briefing_lesson):
		_briefing_lesson.text = lesson
		_briefing_lesson.visible = not lesson.is_empty()
	if is_instance_valid(_briefing_first_action):
		_briefing_first_action.text = first_action
	if _briefing_loadout != null:
		_briefing_loadout.text = _tent_kit_line()

func show_briefing(on: bool, _forecast: String = "", intro: String = "", level: Dictionary = {}) -> void:
	if on:
		if _briefing != null:
			_briefing.get_parent().remove_child(_briefing)
			_briefing.queue_free()
		_briefing = _make_briefing(intro, level)
		get_child(0).add_child(_briefing)
		if is_instance_valid(_intel):
			get_child(0).move_child(_briefing, _intel.get_index())
		_refresh_briefing_options()
	elif _briefing != null:
		_briefing.hide()
		_briefing_options_open = false

func toggle_briefing_details() -> void:
	if _briefing != null and _briefing.is_visible_in_tree():
		_briefing_options_open = not _briefing_options_open
		_refresh_briefing_options()

func close_briefing_details() -> void:
	_briefing_options_open = false
	if _briefing != null:
		_refresh_briefing_options()

func _refresh_briefing_options() -> void:
	_briefing_options.visible = _briefing_options_open
	_briefing_first_action.visible = not _briefing_options_open
	_briefing_toggle.text = Loc.t("Close") if _briefing_options_open else Loc.t("Stage options")
	if not TouchMode.enabled:
		_briefing_toggle.text += "  [Tab]"

func _briefing_button(parent: Container, id: String, caption: String, key: Key) -> Button:
	var button := _panel_button(parent, id, caption, 0)
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size.y = 54 if TouchMode.enabled else 44
	if key != KEY_NONE:
		button.pressed.connect(briefing_key_requested.emit.bind(key))
	return button

func _make_briefing(intro: String, level: Dictionary) -> Control:
	var margin := MarginContainer.new()
	margin.name = "Briefing"
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", 18)
	margin.add_theme_constant_override("margin_bottom", 18)
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	column.alignment = BoxContainer.ALIGNMENT_END
	margin.add_child(column)
	var board := _card(AMBER)
	board.name = "BriefingCard"
	column.add_child(board)
	var style := board.get_theme_stylebox("panel").duplicate() as StyleBoxFlat
	style.bg_color = Color(0.023, 0.040, 0.060, 0.96)
	style.border_width_left = 3
	style.content_margin_left = 20
	style.content_margin_right = 20
	style.content_margin_top = 13
	style.content_margin_bottom = 13
	board.add_theme_stylebox_override("panel", style)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 7)
	board.add_child(content)
	_wrapped_line(content, String(level.get("title", Loc.t("Free play"))), 17, AMBER).name = "LevelTitle"
	_briefing_first_action = _wrapped_line(content, String(level.get("first_action", Loc.t("Probe a sheltered patch of snow."))), 23, CREAM)
	_briefing_first_action.name = "LevelFirstAction"
	_wrapped_line(content, String(level.get("conditions", intro.get_slice("\n", 0))), 17, MUTED).name = "LevelConditions"
	_briefing_options = ScrollContainer.new()
	_briefing_options.name = "BriefingOptions"
	_briefing_options.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	content.add_child(_briefing_options)
	var options := VBoxContainer.new()
	options.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	options.add_theme_constant_override("separation", 8)
	_briefing_options.add_child(options)
	_build_briefing_options(options, level)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 10)
	content.add_child(actions)
	var begin := _briefing_button(actions, "BriefingBegin", Loc.t("Begin") + ("" if TouchMode.enabled else "  [Enter]"), KEY_ENTER)
	begin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	begin.add_theme_color_override("font_color", AMBER)
	var primary := StyleBoxFlat.new()
	primary.bg_color = Color(0.22, 0.14, 0.065)
	primary.border_color = AMBER
	primary.set_border_width_all(1)
	primary.set_corner_radius_all(4)
	begin.add_theme_stylebox_override("normal", primary)
	_briefing_toggle = _briefing_button(actions, "BriefingDetailsToggle", "", KEY_NONE)
	_briefing_toggle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_briefing_toggle.pressed.connect(toggle_briefing_details)
	# Respond to window rotation and the player's UI scale without covering the centre of the valley.
	var fit := func():
		column.custom_minimum_size.x = minf(580.0, maxf(280.0, margin.size.x * 0.46))
		_briefing_options.custom_minimum_size.y = clampf(margin.size.y - 236.0, 88.0, 420.0)
	margin.resized.connect(fit)
	margin.ready.connect(fit)
	return margin

func _build_briefing_options(options: VBoxContainer, level: Dictionary) -> void:
	var tools_row := HFlowContainer.new()
	tools_row.add_theme_constant_override("h_separation", 8)
	tools_row.add_theme_constant_override("v_separation", 6)
	options.add_child(tools_row)
	_briefing_button(tools_row, "BriefingIntel", Loc.t("Intel"), KEY_I)
	_briefing_button(tools_row, "BriefingLanguage", "中文 / EN", KEY_L)
	if level.is_empty() or bool(level.get("full_day_option", false)):
		_briefing_button(tools_row, "BriefingFullDay", Loc.t("Full day"), KEY_2)
	if not level.is_empty():
		var ch: int = level["index"]
		var can_switch: bool = level["chips"].any(func(c): return c["unlocked"] and not c["current"])
		_briefing_stepper(options, "Chapter", Loc.t("Free play") if ch == 0 else (Loc.t("Chapter") + " " + str(ch)), KEY_LEFT, KEY_RIGHT, can_switch, can_switch)
		if ch > 0:
			var stage_word := Loc.t("Challenge") if bool(level["optional"]) else Loc.t("Stage")
			var selected := ""
			for chip in level["stage_chips"]:
				if chip["current"]:
					selected = String(chip["label"])
					break
			var st := LevelState.stage
			_briefing_stepper(options, "Stage", stage_word + " " + selected, KEY_DOWN, KEY_UP,
				st > 1 and Records.stage_unlocked(ch, st - 1), st < LevelState.STAGES and Records.stage_unlocked(ch, st + 1))
		var map := _briefing_button(options, "BriefingMap", Loc.t("Map") + " " + str(level["map"]) + "   ·   " + Loc.t("New map"), KEY_N)
		map.tooltip_text = Loc.t("Map loads when you press Start.")
		_wrapped_line(options, Loc.t("Map loads when you press Start."), 15, MUTED).name = "LevelMeta"
		if String(level.get("locked_hint", "")) != "":
			_wrapped_line(options, String(level["locked_hint"]), 15, MUTED)
	var kit := _briefing_button(options, "BriefingTent", "", KEY_T)
	_briefing_loadout = _label(_tent_kit_line(), 16, CREAM)
	_briefing_loadout.name = "BriefingLoadout"
	_briefing_loadout.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_briefing_loadout.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_briefing_loadout.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_briefing_loadout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	kit.add_child(_briefing_loadout)
	var lesson := String(level.get("lesson", ""))
	_briefing_lesson = _wrapped_line(options, lesson, 17, CREAM)
	_briefing_lesson.name = "LevelLesson"
	_briefing_lesson.visible = not lesson.is_empty()

func _briefing_stepper(parent: Container, stem: String, value: String, prev_key: Key, next_key: Key, can_prev: bool, can_next: bool) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	parent.add_child(row)
	var prev := _briefing_button(row, "Briefing" + stem + "Prev", "◀", prev_key)
	prev.custom_minimum_size.x = 55
	prev.disabled = not can_prev
	var current := _label(value, 19, CREAM)
	current.name = "Briefing" + stem + "Value"
	current.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	current.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	row.add_child(current)
	var next := _briefing_button(row, "Briefing" + stem + "Next", "▶", next_key)
	next.custom_minimum_size.x = 55
	next.disabled = not can_next

# ---------------------------------------------------------------- [I] 情报面板（含 [H] 野外手册）

## tabs：[{key, title, body}]，由 GameDirector 生成；语言切换 / 换关时重新设置。
func set_intel(tabs: Array) -> void:
	_intel_tabs = tabs
	var selected := String(_guide_cards[_guide_index]["id"]) if not _guide_cards.is_empty() else ""
	_guide_cards = []
	var targets := LevelState.target_presets()
	for tab in tabs:
		if tab["key"] == "shelters":
			var remaining: Array = tab.get("cards", []).duplicate()
			for id in targets:
				for cd in remaining:
					if cd["id"] == id:
						_guide_cards.append(cd)
						remaining.erase(cd)
						break
			for state in ["known", "new", "locked"]:
				for cd in remaining:
					if cd["state"] == state:
						_guide_cards.append(cd)
			break
	_guide_index = 0
	for i in _guide_cards.size():
		if _guide_cards[i]["id"] == selected:
			_guide_index = i
			break
	if _intel and _intel.visible:
		_render_intel()

func intel_open() -> bool:
	return _intel != null and _intel.visible

func intel_tab_key() -> String:
	return String(_intel_tabs[_intel_idx]["key"]) if _intel_idx < _intel_tabs.size() else ""

## 打开到指定页；已经开着且就在这一页 → 关上。tab_key 为空 = 保持当前页。
func toggle_intel(tab_key: String = "") -> void:
	var idx := _intel_idx
	for i in _intel_tabs.size():
		if String(_intel_tabs[i]["key"]) == tab_key:
			idx = i
	if intel_open() and (tab_key == "" or idx == _intel_idx):
		_intel.visible = false
		return
	_intel_idx = idx
	if _intel == null:
		var shade := ColorRect.new()
		shade.name = "IntelPanel"
		shade.color = Color(0.015, 0.025, 0.045, 0.9)
		shade.set_anchors_preset(Control.PRESET_FULL_RECT)
		shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var center := CenterContainer.new()
		center.set_anchors_preset(Control.PRESET_FULL_RECT)
		center.mouse_filter = Control.MOUSE_FILTER_IGNORE
		shade.add_child(center)
		_intel_pages = center
		var card := _card(Color(0.62, 0.78, 0.95))
		card.custom_minimum_size = Vector2(960, 410) if TouchMode.enabled else Vector2(1060, 620)
		var cs := card.get_theme_stylebox("panel").duplicate() as StyleBoxFlat
		cs.bg_color = Color(0.024, 0.036, 0.060, 0.95)
		cs.border_width_left = 4
		cs.set_corner_radius_all(8)
		cs.content_margin_left = 20
		cs.content_margin_right = 20
		cs.content_margin_top = 16
		cs.content_margin_bottom = 16
		card.add_theme_stylebox_override("panel", cs)
		if TouchMode.enabled:
			center.offset_bottom = -76.0
			center.mouse_filter = Control.MOUSE_FILTER_PASS
			shade.mouse_filter = Control.MOUSE_FILTER_PASS
			card.mouse_filter = Control.MOUSE_FILTER_PASS
		center.add_child(card)
		_intel = shade
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 12)
		card.add_child(v)
		_intel_tabs_row = HBoxContainer.new()
		_intel_tabs_row.add_theme_constant_override("separation", 8)
		v.add_child(_intel_tabs_row)
		v.add_child(HSeparator.new())
		_intel_body = _label("", 15, CREAM)
		_intel_body.name = "IntelBody"
		_intel_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_intel_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
		# 情报正文支持手指拖动或滚轮；图鉴在独立面板显示。
		var sc := ScrollContainer.new()
		sc.name = "IntelScroll"
		sc.custom_minimum_size = Vector2(920, 330) if TouchMode.enabled else Vector2(1010, 505)
		sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_intel_scroll = sc
		var content := VBoxContainer.new()
		content.add_theme_constant_override("separation", 14)
		content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		content.mouse_filter = Control.MOUSE_FILTER_PASS
		_intel_body.custom_minimum_size = Vector2(900 if TouchMode.enabled else 980, 0)
		_intel_body.mouse_filter = Control.MOUSE_FILTER_PASS
		_intel_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		content.add_child(_intel_body)
		sc.add_child(content)
		v.add_child(sc)
		if not TouchMode.enabled:
			v.add_child(HSeparator.new())
			v.add_child(_label(Loc.t("[←] [→] or [Tab]  switch page      [I] / [H]  close") + "      " + Loc.t("[Wheel] scroll"), 13, AMBER))
		_guide_panel = _card(Color(0.62, 0.78, 0.95))
		_guide_panel.name = "ShelterGuide"
		_guide_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		if TouchMode.enabled:
			_guide_panel.offset_left = 10
			_guide_panel.offset_right = -10
			_guide_panel.offset_top = 10
			_guide_panel.offset_bottom = -10
		else:
			_guide_panel.anchor_left = 0.075
			_guide_panel.anchor_right = 0.925
			_guide_panel.anchor_top = 0.1
			_guide_panel.anchor_bottom = 0.9
		_intel_cards = VBoxContainer.new()
		_intel_cards.name = "IntelCards"
		_guide_panel.add_child(_intel_cards)
		shade.add_child(_guide_panel)
		get_child(0).add_child(_intel)
	_intel.visible = true
	_render_intel()

func intel_step(dir: int) -> void:
	if not intel_open() or _intel_tabs.is_empty():
		return
	_intel_idx = posmod(_intel_idx + dir, _intel_tabs.size())
	_render_intel()

func _render_intel() -> void:
	var gallery := intel_tab_key() == "shelters" and not _guide_cards.is_empty()
	_intel_pages.visible = not gallery
	_guide_panel.visible = gallery
	if gallery:
		_render_shelter()
		return
	for c in _intel_tabs_row.get_children():
		_intel_tabs_row.remove_child(c)
		c.queue_free()
	for i in _intel_tabs.size():
		var cur := i == _intel_idx
		var t := String(_intel_tabs[i]["title"])
		var tab_pill := _pill(
			t,
			15 if cur else 14,
			AMBER if cur else MUTED,
			Color(1.0, 0.62, 0.20, 0.18) if cur else Color(1, 1, 1, 0.04),
			AMBER if cur else Color(1, 1, 1, 0.12),
			12, 5
		)
		_intel_tabs_row.add_child(tab_pill)
		var hit := _panel_button(tab_pill, "IntelTab_" + String(_intel_tabs[i]["key"]), "", 0.0)
		hit.custom_minimum_size = Vector2.ZERO
		hit.flat = true
		hit.focus_mode = Control.FOCUS_NONE
		hit.tooltip_text = t
		tab_pill.move_child(hit, 0)
		hit.pressed.connect(_select_intel_tab.bind(i))
	_intel_body.text = String(_intel_tabs[_intel_idx]["body"]) if _intel_idx < _intel_tabs.size() else ""
	_intel_scroll.scroll_vertical = 0

func _select_intel_tab(index: int) -> void:
	_intel_idx = index
	_render_intel()

## The shelter page shares the intel navigation. Keep one photograph and one set of specs in memory.
func _render_shelter() -> void:
	for child in _intel_cards.get_children():
		_intel_cards.remove_child(child)
		child.queue_free()
	var cd: Dictionary = _guide_cards[_guide_index]
	var id := String(cd["id"])
	var row := HBoxContainer.new()
	row.name = "ShelterCard_" + id
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 18)
	_intel_cards.add_child(row)
	var frame := ColorRect.new()
	frame.color = Color(0.018, 0.027, 0.043)
	frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(frame)
	var photo := TextureRect.new()
	photo.name = "GuideImage"
	photo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	photo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	photo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	photo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(photo)
	var has_outside := ResourceLoader.exists("res://assets/ui/shelters/%s_out.webp" % id)
	photo.texture = load("res://assets/ui/shelters/%s_cut.webp" % id)
	var tag := _pill(Loc.t("CUTAWAY"), 16, CREAM, INK, Color(1, 1, 1, 0.20))
	tag.position = Vector2(10, 10)
	var tag_text := tag.get_child(0) as Label
	tag_text.name = "GuideImageTag"
	frame.add_child(tag)

	var rail := VBoxContainer.new()
	rail.custom_minimum_size.x = clampf(get_viewport().get_visible_rect().size.x * 0.25, 230, 360)
	rail.add_theme_constant_override("separation", 8)
	row.add_child(rail)
	var navigation := HBoxContainer.new()
	navigation.add_theme_constant_override("separation", 8)
	rail.add_child(navigation)
	var prev := _guide_button(navigation, "GuidePrev", "◀", KEY_COMMA, 52)
	prev.tooltip_text = Loc.t("Previous shelter") + "  [,]"
	prev.pressed.connect(_step_shelter.bind(-1))
	var count := _label("%d / %d" % [_guide_index + 1, _guide_cards.size()], 17, MUTED)
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	count.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	navigation.add_child(count)
	var next := _guide_button(navigation, "GuideNext", "▶", KEY_PERIOD, 52)
	next.tooltip_text = Loc.t("Next shelter") + "  [.]"
	next.pressed.connect(_step_shelter.bind(1))
	var title := _wrapped_line(rail, String(cd["name"]), 28, CREAM)
	title.name = "GuideTitle"
	var accent := AMBER if cd["state"] == "new" else MUTED
	var status := _wrapped_line(rail, String(cd["status"]), 18, accent)
	status.name = "GuideStatus"
	var swap := _guide_button(rail, "GuideView", "", KEY_V)
	swap.visible = has_outside
	var view_hint := "" if TouchMode.enabled else "  [V]"
	swap.text = Loc.t("OUTSIDE") + view_hint
	swap.pressed.connect(func():
		var cut := photo.texture.resource_path.ends_with("_out.webp")
		var view := "cut" if cut else "out"
		photo.texture = load("res://assets/ui/shelters/%s_%s.webp" % [id, view])
		tag_text.text = Loc.t("CUTAWAY") if cut else Loc.t("OUTSIDE")
		swap.text = (Loc.t("OUTSIDE") if cut else Loc.t("CUTAWAY")) + view_hint
	)
	var info := _guide_button(rail, "GuideDetailsToggle", Loc.t("Build details") + ("" if TouchMode.enabled else "  [G]"), KEY_G)
	info.toggle_mode = true
	var scroll := ScrollContainer.new()
	scroll.name = "GuideDetails"
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.hide()
	rail.add_child(scroll)
	var space := Control.new()
	space.mouse_filter = Control.MOUSE_FILTER_IGNORE
	space.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rail.add_child(space)
	info.pressed.connect(func():
		scroll.visible = not scroll.visible
		space.visible = not scroll.visible
		info.set_pressed_no_signal(scroll.visible)
	)
	var details := VBoxContainer.new()
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	details.add_theme_constant_override("separation", 8)
	scroll.add_child(details)
	_wrapped_line(details, String(cd["about"]), 18, CREAM).name = "GuideAbout"
	for field in [["SITE", "site"], ["WORK TIME", "time"], ["MATERIALS", "mats"], ["FIRE", "fire"]]:
		_wrapped_line(details, Loc.t(field[0]) + "  ·  " + String(cd[field[1]]), 17, MUTED)
	var close := _guide_button(rail, "GuideClose", Loc.t("Close") + ("" if TouchMode.enabled else "  [Esc]"), KEY_ESCAPE)
	close.pressed.connect(toggle_intel)

func _step_shelter(step: int) -> void:
	_guide_index = posmod(_guide_index + step, _guide_cards.size())
	_render_shelter()

func _guide_button(parent: Container, id: String, caption: String, keycode: Key, width: float = 0.0) -> Button:
	var button := _panel_button(parent, id, caption, width)
	# Keep Tab and the arrows available for page navigation after a mouse click.
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size.y = 52 if TouchMode.enabled else 46
	var key := InputEventKey.new()
	key.keycode = keycode
	var shortcuts: Array[InputEvent] = [key]
	button.shortcut = Shortcut.new()
	button.shortcut.events = shortcuts
	return button

## 野外手册内容（[H] 打开情报面板的这一页）。
static func field_guide_text() -> String:
	var lines: Array[String] = [Loc.t("READ THE LAND")]
	for line in [
			Loc.t("Trees show wind direction — branches are short on the windward side, crowns lean downwind."),
			Loc.t("Snow drifts reveal depth — leeward slopes collect the deepest snow. Probe to be sure."),
			Loc.t("Standing dead trees mean fuel — fallen logs are wet and won't burn."),
			Loc.t("Rootballs and thick forest break the wind — shelter there, and light fires there."),
			Loc.t("Shadows tell time — the longer they get, the less daylight you have left."),
		]:
		lines.append("•  " + line)
	lines.append("")
	lines.append(Loc.t("KEY RESOURCES"))
	for line in [Loc.t("Birch bark — tinder (white trunk, black bands)"), Loc.t("Dry grass / spruce boughs — bedding"),
			Loc.t("Dry wood — standing dead trees"), Loc.t("Snow — melt it over a fire for a hot drink")]:
		lines.append("•  " + line)
	return "\n".join(lines)

# ---------------------------------------------------------------- 庇护所 HUD 卡片

## 第三次评审（UI）：庇护所的状态是最高优先级的信息，放在固定的 HUD 卡片里（体温卡下方），
## 世界里只在入口画一个环和箭头。title 为空 = 隐藏。
func set_shelter_card(title: String, line: String, done: bool) -> void:
	if _shelter_card == null:
		_shelter_card = _card(Color(1.0, 0.7, 0.35))
		_shelter_card.name = "ShelterCard"
		_shelter_card.position = Vector2(10, 156) if TouchMode.enabled else Vector2(32, 178)
		var width := clampf(get_viewport().get_visible_rect().size.x * 0.32, 320.0, 410.0) if TouchMode.enabled else 398.0
		_shelter_card.custom_minimum_size = Vector2(width, 0)
		_shelter_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if TouchMode.enabled:
			var scs := _shelter_card.get_theme_stylebox("panel").duplicate() as StyleBoxFlat
			scs.content_margin_left = 9
			scs.content_margin_right = 9
			scs.content_margin_top = 6
			scs.content_margin_bottom = 6
			_shelter_card.add_theme_stylebox_override("panel", scs)
		var v := VBoxContainer.new()
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_theme_constant_override("separation", 2)
		_shelter_card.add_child(v)
		_shelter_title = _label("", 17 if TouchMode.enabled else 16, CREAM)
		_shelter_title.name = "ShelterTitle"
		v.add_child(_shelter_title)
		_shelter_line = _label("", 15 if TouchMode.enabled else 13, CREAM)
		_shelter_line.name = "ShelterLine"
		_shelter_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_shelter_line.custom_minimum_size = Vector2(width - 18.0 if TouchMode.enabled else 370.0, 0)
		v.add_child(_shelter_line)
		get_child(0).add_child(_shelter_card)
	_shelter_card.visible = title != "" and _day_hud_on
	var tray := _objective.get_parent().get_parent() as Control
	if TouchMode.enabled:
		_shelter_card.position.y = tray.position.y + tray.size.y + 6.0
	_shelter_title.text = title
	_shelter_line.text = line
	(_shelter_card.get_theme_stylebox("panel") as StyleBoxFlat).border_color = Color(1.0, 0.7, 0.35) if done else Color(0.62, 0.78, 0.95)

# ---------------------------------------------------------------- D16 建造特写面板

## 特写时唯一的建造信息：阶段、材料（需要 / 已有）、工时、剩余天光、退出方式。title 为空 = 隐藏。
func show_build_focus(title: String, needs: String, time_line: String, keys: String, short: bool, progress: float) -> void:
	if _focus_panel == null:
		if title == "":
			return
		_focus_panel = _card(AMBER)
		_focus_panel.name = "BuildFocusPanel"
		_focus_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
		_focus_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
		_focus_panel.offset_left = -400.0 if TouchMode.enabled else -330.0
		_focus_panel.offset_top = -16.0
		_focus_panel.offset_bottom = -16.0
		_focus_panel.custom_minimum_size = Vector2(560 if TouchMode.enabled else 660, 0)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 4)
		_focus_panel.add_child(v)
		_focus_title = _label("", 17, CREAM)
		_focus_needs = _label("", 15, CREAM)
		_focus_needs.name = "BuildFocusNeeds"
		_focus_needs.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_focus_time = _label("", 19, AMBER)
		_focus_time.name = "BuildFocusBudget"
		_focus_time.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_focus_keys = _label("", 15, AMBER)
		_focus_keys.name = "BuildFocusKeys"
		_focus_keys.visible = not TouchMode.enabled
		_focus_progress = ProgressBar.new()
		_focus_progress.custom_minimum_size = Vector2(0, 6)
		_focus_progress.show_percentage = false
		_focus_progress.max_value = 1.0
		var fill := StyleBoxFlat.new()
		fill.bg_color = AMBER
		_focus_progress.add_theme_stylebox_override("fill", fill)
		var bg := StyleBoxFlat.new()
		bg.bg_color = Color(1, 1, 1, 0.12)
		_focus_progress.add_theme_stylebox_override("background", bg)
		for c in [_focus_title, _focus_time, _focus_needs, _focus_progress, _focus_keys]:
			v.add_child(c)
		get_child(0).add_child(_focus_panel)
	_focus_panel.visible = title != ""
	if title == "":
		return
	_focus_title.text = title
	_focus_needs.text = needs
	_focus_needs.add_theme_color_override("font_color", Color(1.0, 0.55, 0.45) if short else CREAM)
	_focus_time.text = time_line
	_focus_time.visible = time_line != ""
	_focus_keys.text = keys
	_focus_progress.value = progress

## 世界标签不能压住的屏幕区域（画布坐标）。
func occupied_rects() -> Array[Rect2]:
	var out: Array[Rect2] = []
	for c in [_prompt_card, _build_card, _objective.get_parent().get_parent(), _shelter_card, _intel, _night_event]:
		if c != null and (c as Control).is_visible_in_tree():
			out.append((c as Control).get_global_rect())
	if _toast_panel != null and _toast_panel.is_visible_in_tree() and _toast_panel.modulate.a > 0.05:
		out.append(_toast_panel.get_global_rect())
	out.append_array(touch_rects)
	return out

func credits_open() -> bool:
	return _credits != null and _credits.is_visible_in_tree()

## 触屏：内容比屏幕高时放进可以用手指拖动的滚动框，底部给按钮留位置。
func _scroll_wrap(content: Control, parent: Control, bottom: float = 84.0) -> void:
	var scroll := ScrollContainer.new()
	scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	scroll.offset_left = 12.0
	scroll.offset_right = -12.0
	scroll.offset_top = 10.0
	scroll.offset_bottom = -bottom
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.add_child(content)
	scroll.add_child(center)
	parent.add_child(scroll)

## 切换语言后重建缓存的面板（简报 / 手册 / 暂停 / 建造面板操作行）。
func relocalize() -> void:
	for n in [_briefing, _intel, _pause]:
		if n:
			n.queue_free()
	_briefing = null
	_intel = null
	_pause = null
	if _build_keys:
		_build_keys.text = Loc.t("[Tab] shelter type   [R] rotate entrance   [T] roof   [2] vents   [E] place   [B] cancel")

## 致谢与许可（发布要求：Godot MIT 声明、随包字体 Apache-2.0）。暂停菜单里按 [C] 开关。
func toggle_credits() -> void:
	if _credits == null:
		var shade := ColorRect.new()
		shade.color = Color(0.02, 0.03, 0.05, 0.95)
		shade.set_anchors_preset(Control.PRESET_FULL_RECT)
		var scroll := ScrollContainer.new()
		scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
		scroll.offset_left = 160
		scroll.offset_right = -160
		scroll.offset_top = 80
		scroll.offset_bottom = -80
		shade.add_child(scroll)
		var v := VBoxContainer.new()
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.add_theme_constant_override("separation", 10)
		scroll.add_child(v)
		v.add_child(_label(Loc.t("CREDITS & LICENSES"), 24, CREAM))
		for line in [
				Loc.t("Snow Shelter Challenge — design and development by the Winter Shelter project."),
				Loc.t("Built with the Godot Engine (godotengine.org). Character modelled procedurally in Blender."),
				Loc.t("Chinese text fallback font: Droid Sans Fallback © Google, Apache License 2.0 (assets/fonts/DroidSansFallback-LICENSE.txt)."),
				Loc.t("DejaVu Sans symbols font © Bitstream and DejaVu authors, free license (assets/fonts/DejaVuSans-LICENSE.txt)."),
				Loc.t("All other art, sound and shaders are generated procedurally by this project."),
				"", "Godot Engine — MIT License:"]:
			var l := _label(line, 13, MUTED)
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			v.add_child(l)
		var lic := _label(Engine.get_license_text(), 11, MUTED)
		lic.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(lic)
		v.add_child(_label(Loc.t("[C] close"), 13, AMBER))
		_credits = shade
		get_child(0).add_child(shade)
	else:
		_credits.visible = not _credits.visible

func show_pause(on: bool) -> void:
	if on and _pause == null:
		var shade := ColorRect.new()
		shade.color = Color(0.018, 0.030, 0.052, 0.78)
		shade.set_anchors_preset(Control.PRESET_FULL_RECT)
		var center := CenterContainer.new()
		center.set_anchors_preset(Control.PRESET_FULL_RECT)
		shade.add_child(center)
		var card := _card(AMBER)
		var cs := card.get_theme_stylebox("panel").duplicate() as StyleBoxFlat
		cs.bg_color = Color(0.025, 0.038, 0.062, 0.94)
		cs.border_width_left = 4
		cs.set_corner_radius_all(8)
		cs.content_margin_left = 36
		cs.content_margin_right = 36
		cs.content_margin_top = 26
		cs.content_margin_bottom = 26
		card.add_theme_stylebox_override("panel", cs)
		center.add_child(card)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 10)
		card.add_child(v)
		var t := _label(Loc.t("PAUSED"), 36, CREAM)
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(t)
		v.add_child(HSeparator.new())
		var keys_lines := [] if TouchMode.enabled else [Loc.t("[Esc] resume      [R] restart      [Q] quit      [C] credits"),
				"", Loc.t("[WASD] move    [Space] hold: probe snow    [E] hold: gather / build / drink"),
				Loc.t("[B] build mode — [Tab] type, [R] rotate entrance, [E] place"),
				Loc.t("[F] light fire / add wood    [N] sleep    [V] camera    [Wheel] zoom    [F10] graphics") + "    [M] " + ("声音" if Loc.is_zh() else "sound") + "    [F11] " + ("全屏" if Loc.is_zh() else "fullscreen")]
		if TouchMode.enabled:
			var info := _label(BuildInfo.line(), 14, MUTED)
			info.name = "BuildInfo"
			info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			v.add_child(info)
		keys_lines.append(TouchMode.orbit_help())
		for line in keys_lines:
			var l := _label(line, 15 if line.begins_with("[Esc]") else 13, AMBER if line.begins_with("[Esc]") else MUTED)
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			v.add_child(l)
		_pause = shade
		get_child(0).add_child(shade)
	if _pause:
		_pause.visible = on
	if not on and _credits:
		_credits.visible = false

## 入夜小场景（Brutal Outside, Cozy Inside）：黑屏上显示自己雪洞的剖面与烛光。
func show_vignette(tex: Texture2D, caption: String, alpha: float) -> void:
	if _vignette == null:
		var root := Control.new()
		root.set_anchors_preset(Control.PRESET_FULL_RECT)
		root.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var center := CenterContainer.new()
		center.set_anchors_preset(Control.PRESET_FULL_RECT)
		root.add_child(center)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 14)
		center.add_child(v)
		_vignette_tex = TextureRect.new()
		_vignette_tex.custom_minimum_size = Vector2(700, 340) if TouchMode.enabled else Vector2(1040, 550)
		_vignette_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_vignette_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		v.add_child(_vignette_tex)
		var l := _label("", 18, CREAM)
		l.name = "Caption"
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(l)
		_vignette = root
		get_child(0).add_child(root)
	_vignette.visible = alpha > 0.0
	_vignette.modulate.a = alpha
	_vignette_tex.texture = tex
	(_vignette.find_child("Caption", true, false) as Label).text = caption

## 报告页底部追加一行（关卡解锁 / 下一关提示，D12 / L4）。
func add_report_line(text: String) -> void:
	if _report_box:
		var l := _label(text, 15, AMBER)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_report_box.add_child(l)

func _wrapped_line(parent: Container, text: String, size_pt: int, color: Color) -> Label:
	var line := _label(text, size_pt, color)
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(line)
	return line

func _panel_button(parent: Container, id: String, caption: String, width: float = 210.0) -> Button:
	var button := Button.new()
	button.name = id
	button.text = caption
	button.custom_minimum_size = Vector2(width, 62 if TouchMode.enabled else 48)
	button.add_theme_font_size_override("font_size", 19)
	if TouchMode.enabled:
		# Handle a real finger only once, including when the OS also sends an emulated click.
		button.button_mask = 0
		button.gui_input.connect(_panel_button_input.bind(button))
	parent.add_child(button)
	return button

func _panel_button_input(event: InputEvent, button: Button) -> void:
	if button.disabled: return
	if event is InputEventScreenTouch:
		var tap := event as InputEventScreenTouch
		if tap.pressed:
			button.set_meta("pressed_finger", tap.index)
			button.set_meta("tap_start", tap.position)
		else:
			# The finger handler owns release. Newer Godot buttons also emit pressed
			# for native touch, even when their mouse button mask is zero.
			button.accept_event()
			if int(button.get_meta("pressed_finger", -1)) == tap.index:
				button.remove_meta("pressed_finger")
				if not tap.canceled and Rect2(Vector2.ZERO, button.size).has_point(tap.position):
					button.pressed.emit()
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if int(button.get_meta("pressed_finger", -1)) == drag.index:
			var origin: Vector2 = button.get_meta("tap_start")
			# Allow small finger jitter, cancel a tap when a scroll starts.
			if origin.distance_to(drag.position) > float(ProjectSettings.get_setting("gui/common/default_scroll_deadzone")):
				button.remove_meta("pressed_finger")
	elif event is InputEventMouseButton and event.device != InputEvent.DEVICE_ID_EMULATION:
		var click := event as InputEventMouseButton
		if click.button_index == MOUSE_BUTTON_LEFT:
			if click.pressed:
				button.set_meta("mouse_down", true)
			elif button.has_meta("mouse_down"):
				button.remove_meta("mouse_down")
				if Rect2(Vector2.ZERO, button.size).has_point(click.position):
					button.pressed.emit()

func _camp_summary(v: VBoxContainer, story: Dictionary) -> VBoxContainer:
	var moments := VBoxContainer.new()
	moments.name = "CampMoments"
	moments.add_theme_constant_override("separation", 1)
	v.add_child(moments)
	for moment in story["moments"]:
		_wrapped_line(moments, String(moment), 18, CREAM)
	_wrapped_line(v, Loc.t("Why this happened"), 16, MUTED)
	_wrapped_line(v, String(story["reason"]), 20, CREAM).name = "CampReason"
	if not String(story.get("bed_heat", "")).is_empty():
		_wrapped_line(v, String(story.bed_heat), 16, CREAM).name = "CampBedHeat"
	_wrapped_line(v, Loc.t("Next time"), 16, AMBER)
	_wrapped_line(v, String(story["next_try"]), 20, CREAM).name = "CampNextTry"
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 16)
	v.add_child(actions)
	var retry := _panel_button(actions, "CampRetry", Loc.t("Retry this map") + ("" if TouchMode.enabled else "  [R]"))
	retry.add_theme_color_override("font_color", AMBER)
	retry.pressed.connect(report_retry_requested.emit)
	var detail_key := "" if TouchMode.enabled else "  [D]"
	var toggle := _panel_button(actions, "CampDetailsToggle", Loc.t("Show six scores") + detail_key)
	var key := InputEventKey.new()
	key.keycode = KEY_D
	var pad := InputEventJoypadButton.new()
	pad.button_index = JOY_BUTTON_X
	pad.device = -1
	var shortcuts: Array[InputEvent] = [key, pad]
	toggle.shortcut = Shortcut.new()
	toggle.shortcut.events = shortcuts
	var detail := VBoxContainer.new()
	detail.name = "CampDetails"
	detail.add_theme_constant_override("separation", 8)
	detail.hide()
	v.add_child(detail)
	toggle.pressed.connect(func():
		detail.visible = not detail.visible
		toggle.text = (Loc.t("Hide six scores") if detail.visible else Loc.t("Show six scores")) + detail_key
	)
	return detail

func show_report(data: Dictionary, shelter_name: String) -> void:
	if _vignette:
		_vignette.visible = false
	if _report:
		_report.queue_free()
	has_camp_report = data.has("camp_story")
	var shade := ColorRect.new()
	shade.color = Color(0.015, 0.025, 0.045, 0.90)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	var v := VBoxContainer.new()
	# Leave room for panel padding and the scrollbar at larger accessibility scales.
	var report_width := minf(880.0, get_viewport().get_visible_rect().size.x - 110.0)
	v.custom_minimum_size = Vector2(report_width, 0)
	v.add_theme_constant_override("separation", 4 if has_camp_report else 8)
	var outcome := String(data["outcome"])
	var oc := {"SAFE": Color(0.55, 0.95, 0.6), "COLD": Color(1.0, 0.78, 0.4)}.get(outcome, Color(1.0, 0.45, 0.38)) as Color
	var board := _card(oc)
	var bs := board.get_theme_stylebox("panel").duplicate() as StyleBoxFlat
	bs.bg_color = Color(0.024, 0.036, 0.060, 0.95)
	bs.border_width_left = 4
	bs.set_corner_radius_all(8)
	bs.content_margin_left = 26 if TouchMode.enabled else 34
	bs.content_margin_right = 26 if TouchMode.enabled else 34
	bs.content_margin_top = 20 if TouchMode.enabled else 26
	bs.content_margin_bottom = 20 if TouchMode.enabled else 24
	board.add_theme_stylebox_override("panel", bs)
	board.add_child(v)
	_scroll_wrap(board, shade, 84.0 if TouchMode.enabled else 10.0)
	_report_box = v
	if has_camp_report:
		v.add_child(_label(Loc.t("Morning report") + "   ·   " + Loc.t("Shelter: %s") % shelter_name, 17, MUTED))
		v.add_child(_label(String(data["title"]), 28, oc))
		v = _camp_summary(v, data["camp_story"])
	else:
		v.add_child(_label(Loc.t("NIGHT REPORT  ·  JAN 14 → 15"), 13, MUTED))
		v.add_child(_label(String(data["title"]), 36, oc))
		v.add_child(_label(Loc.t("Shelter: %s") % shelter_name, 14, MUTED))
		if data.has("bed_heat"):
			_wrapped_line(v, String(data.bed_heat), 16, CREAM).name = "ReportBedHeat"
	var takeaway := String(data.get("level_takeaway", ""))
	if not takeaway.is_empty():
		_wrapped_line(v, takeaway, 15, CREAM).name = "LevelTakeaway"
	if String(data.get("score_line", "")) != "":
		var sl0 := _label(String(data["score_line"]), 16, CREAM)
		sl0.name = "ReportScore"
		sl0.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(sl0)
	if data.has("timeline"):
		var tl := _label(String(data["timeline"]), 12, MUTED)
		tl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(tl)
	if data.has("night_curve"):
		var g := NightGraph.new()
		g.name = "ReportNightGraph"
		g.custom_minimum_size = Vector2(report_width, 64)
		g.set_data(data["night_curve"], float(data.get("night_duration", 828.0)), data.get("night_events", []))
		v.add_child(g)
		var nt := _label(String(data.get("night_timeline", "")), 12, CREAM)
		nt.name = "ReportNightTimeline"
		nt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(nt)
	v.add_child(HSeparator.new())
	for r in data["rows"]:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		var name_l := _label(String(r["label"]), 14, CREAM)
		name_l.custom_minimum_size = Vector2(150, 0)
		row.add_child(name_l)
		var bar := ProgressBar.new()
		bar.custom_minimum_size = Vector2(160, 12)
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bar.max_value = 100
		bar.value = int(r["score"])
		bar.show_percentage = false
		var fill := StyleBoxFlat.new()
		var sc := float(r["score"])
		fill.bg_color = Color(0.55, 0.9, 0.6) if sc >= 70 else (Color(1.0, 0.75, 0.35) if sc >= 40 else Color(1.0, 0.42, 0.35))
		bar.add_theme_stylebox_override("fill", fill)
		var bg := StyleBoxFlat.new()
		bg.bg_color = Color(1, 1, 1, 0.1)
		bar.add_theme_stylebox_override("background", bg)
		row.add_child(bar)
		var sl := _label("%3d" % int(r["score"]), 14, CREAM)
		sl.custom_minimum_size = Vector2(36, 0)
		row.add_child(sl)
		var note := _label(String(r["note"]), 13, MUTED)
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(note)
		v.add_child(row)
	v.add_child(HSeparator.new())
	if not has_camp_report:
		var c := _label(String(data["conclusion"]), 16, CREAM)
		c.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(c)
	if not has_camp_report:
		var advice := String(data["lesson"])
		if not advice.is_empty() and not takeaway.contains(advice):
			_wrapped_line(v, Loc.t("What to remember: ") + advice, 14, AMBER)
		var foot := _label(Loc.t("Survival starts with understanding.          [R] try again") if not TouchMode.enabled else "", 13, MUTED)
		v.add_child(foot)
	_report = shade
	get_child(0).add_child(shade)

# ------------------------------------------------------------------ D14 可玩的夜晚

## 夜里只留夜间面板：隐藏白天的目标行 / 背包托盘 / 交互提示。
func set_day_hud(on: bool) -> void:
	_day_hud_on = on
	_prompt_card.visible = on and _prompt_card.visible
	if _shelter_card:
		_shelter_card.visible = on and _shelter_title.text != ""
	var tray_card := _objective.get_parent().get_parent() as Control
	if tray_card:
		tray_card.visible = on

## 洞内只保留交互与结构信息，探索目标/背包不覆盖剖面。
func set_inside_hud(inside: bool) -> void:
	var tray := _objective.get_parent().get_parent() as Control
	tray.visible = _day_hud_on and not inside
	if inside and _shelter_card:
		_shelter_card.visible = false

func show_night_hud(on: bool) -> void:
	if on and _night_hud == null:
		_night_hud = _card(Color(0.55, 0.65, 0.9))
		_night_hud.name = "NightHud"
		_night_hud.set_anchors_preset(Control.PRESET_CENTER_TOP)
		_night_hud.position = Vector2(-230, 18)
		_night_hud.custom_minimum_size = Vector2(460, 0)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 4)
		_night_hud.add_child(v)
		_night_clock = _label("", 15, CREAM)
		_night_clock.name = "NightClock"
		v.add_child(_night_clock)
		_night_graph = NightGraph.new()
		_night_graph.custom_minimum_size = Vector2(440, 70)
		v.add_child(_night_graph)
		_night_hint = _label("", 12, MUTED)
		_night_hint.name = "NightHint"
		v.add_child(_night_hint)
		get_child(0).add_child(_night_hud)
	if _night_hud:
		_night_hud.visible = on

func update_night_hud(before_sunset: bool, clock: String, warmth: int, points: PackedVector2Array, duration: float, events: Array, now_minute: float, slept_h: float = 0.0, hint: String = "") -> void:
	if _night_hud == null:
		return
	_night_clock.text = ((Loc.t("Before dark, trying to sleep · %s · body warmth %d") if before_sunset else Loc.t("Night · %s · body warmth %d")) % [clock, warmth]) \
		+ Loc.t(" · slept %.1f h") % slept_h
	_night_hint.text = hint
	_night_hint.visible = hint != ""
	_night_graph.set_data(points, duration, events, now_minute)

## 醒来面板：标题（为什么醒）、一句说明、带编号的可选行动。
func show_night_event(title: String, body: String, actions: Array) -> void:
	hide_night_event()
	_night_event = _card(Color(1.0, 0.62, 0.3))
	_night_event.name = "NightEvent"
	_night_event.set_anchors_preset(Control.PRESET_CENTER)
	_night_event.position = Vector2(-260, -130) if TouchMode.enabled else Vector2(-260, -90)
	_night_event.custom_minimum_size = Vector2(520, 0)
	_night_event_box = VBoxContainer.new()
	_night_event_box.add_theme_constant_override("separation", 6)
	_night_event.add_child(_night_event_box)
	_night_event_box.add_child(_label(title, 20, AMBER))
	var b := _label(body, 14, CREAM)
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_night_event_box.add_child(b)
	_night_event_box.add_child(HSeparator.new())
	for i in range(actions.size()):
		var l := _label(("%s" if TouchMode.enabled else "[%d]  %s".replace("%d", str(i + 1))) % String(actions[i]), 15, CREAM)
		l.name = "NightAction%d" % (i + 1)
		if TouchMode.enabled:
			# 触屏：整行是一个能点的按钮
			var row := PanelContainer.new()
			var rs := StyleBoxFlat.new()
			rs.bg_color = Color(AMBER, 0.2)
			rs.border_color = Color(AMBER, 0.8)
			rs.set_border_width_all(2)
			rs.set_corner_radius_all(8)
			rs.set_content_margin_all(14)
			row.add_theme_stylebox_override("panel", rs)
			row.custom_minimum_size = Vector2(0, 56)
			row.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.set_meta("touch_key", KEY_1 + i)
			row.add_to_group("touch_tap")
			row.add_child(l)
			_night_event_box.add_child(row)
		else:
			_night_event_box.add_child(l)
	get_child(0).add_child(_night_event)

func hide_night_event() -> void:
	if _night_event:
		# 先摘下再释放：同一帧里重建面板时不能和旧面板重名（否则新面板被改名、找不到）
		if _night_event.get_parent():
			_night_event.get_parent().remove_child(_night_event)
		_night_event.queue_free()
		_night_event = null
