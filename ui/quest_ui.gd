class_name QuestUI
extends CanvasLayer

var player: ActionRPGPlayer
var stats: PlayerStats
var ui_root: Control
var quests_button: Button
var quests_panel: PanelContainer
var side_toggle_button: Button
var side_panel: PanelContainer
var side_content: VBoxContainer
var side_title_label: Label
var quest_content: VBoxContainer
var title_label: Label
var close_button: Button
var toast_label: Label
var is_arabic: bool = false
var paused_before_open: bool = false
var side_visible: bool = true

func _ready() -> void:
	layer = 35
	process_mode = Node.PROCESS_MODE_ALWAYS
	stats = player.stats
	stats.quest_updated.connect(_on_quest_updated)
	stats.quest_completed.connect(_on_quest_completed)
	ui_root = Control.new()
	ui_root.name = "QuestUIRoot"
	ui_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_root.process_mode = Node.PROCESS_MODE_ALWAYS
	ui_root.theme = _make_theme()
	add_child(ui_root)
	_build_button()
	_build_side_panel()
	_build_panel()
	_refresh_text()
	_refresh_side_quests()

func _build_button() -> void:
	quests_button = Button.new()
	quests_button.name = "QuestsButton"
	quests_button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	quests_button.position = Vector2(-230.0, 96.0)
	quests_button.size = Vector2(190.0, 58.0)
	quests_button.custom_minimum_size = Vector2(190.0, 58.0)
	quests_button.add_theme_font_size_override("font_size", 18)
	quests_button.focus_mode = Control.FOCUS_NONE
	quests_button.pressed.connect(_toggle_panel)
	ui_root.add_child(quests_button)

func _build_side_panel() -> void:
	side_toggle_button = Button.new()
	side_toggle_button.name = "ActiveQuestsToggleButton"
	side_toggle_button.set_anchors_preset(Control.PRESET_TOP_LEFT)
	side_toggle_button.position = Vector2(24.0, 96.0)
	side_toggle_button.size = Vector2(190.0, 46.0)
	side_toggle_button.custom_minimum_size = Vector2(190.0, 46.0)
	side_toggle_button.add_theme_font_size_override("font_size", 16)
	side_toggle_button.focus_mode = Control.FOCUS_NONE
	side_toggle_button.pressed.connect(_toggle_side_panel)
	ui_root.add_child(side_toggle_button)
	side_panel = PanelContainer.new()
	side_panel.name = "ActiveQuestsSidebar"
	side_panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	side_panel.position = Vector2(24.0, 150.0)
	side_panel.size = Vector2(310.0, 416.0)
	side_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	side_panel.add_theme_stylebox_override("panel", _make_style(Color(0.02, 0.045, 0.10, 0.90), Color("#45658f")))
	ui_root.add_child(side_panel)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 14)
	margin.add_theme_constant_override("margin_right", 14)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_bottom", 12)
	side_panel.add_child(margin)
	var wrapper := VBoxContainer.new()
	wrapper.add_theme_constant_override("separation", 8)
	margin.add_child(wrapper)
	side_title_label = Label.new()
	side_title_label.add_theme_color_override("font_color", Color("#fde68a"))
	side_title_label.add_theme_font_size_override("font_size", 20)
	wrapper.add_child(side_title_label)
	var separator := HSeparator.new()
	wrapper.add_child(separator)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wrapper.add_child(scroll)
	side_content = VBoxContainer.new()
	side_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side_content.add_theme_constant_override("separation", 8)
	side_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scroll.add_child(side_content)

func _toggle_side_panel() -> void:
	side_visible = not side_visible
	side_panel.visible = side_visible and not quests_panel.visible
	_refresh_text()

func _build_panel() -> void:
	quests_panel = PanelContainer.new()
	quests_panel.name = "QuestsPanel"
	quests_panel.set_anchors_preset(Control.PRESET_CENTER)
	quests_panel.position = Vector2(-430.0, -300.0)
	quests_panel.size = Vector2(860.0, 600.0)
	quests_panel.visible = false
	quests_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	quests_panel.add_theme_stylebox_override("panel", _make_style(Color(0.035, 0.06, 0.12, 0.98), Color("#f4c95d")))
	ui_root.add_child(quests_panel)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 28)
	margin.add_theme_constant_override("margin_right", 28)
	margin.add_theme_constant_override("margin_top", 22)
	margin.add_theme_constant_override("margin_bottom", 22)
	quests_panel.add_child(margin)
	var wrapper := VBoxContainer.new()
	wrapper.add_theme_constant_override("separation", 12)
	margin.add_child(wrapper)
	var header := HBoxContainer.new()
	wrapper.add_child(header)
	title_label = Label.new()
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_label.add_theme_color_override("font_color", Color("#fde68a"))
	title_label.add_theme_font_size_override("font_size", 28)
	header.add_child(title_label)
	close_button = Button.new()
	close_button.custom_minimum_size = Vector2(120.0, 52.0)
	close_button.focus_mode = Control.FOCUS_NONE
	close_button.pressed.connect(_close_panel)
	header.add_child(close_button)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	wrapper.add_child(scroll)
	quest_content = VBoxContainer.new()
	quest_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	quest_content.add_theme_constant_override("separation", 10)
	scroll.add_child(quest_content)
	toast_label = Label.new()
	toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_label.add_theme_color_override("font_color", Color("#a7f3d0"))
	toast_label.add_theme_font_size_override("font_size", 18)
	wrapper.add_child(toast_label)

func _toggle_panel() -> void:
	quests_panel.visible = not quests_panel.visible
	side_panel.visible = side_visible and not quests_panel.visible
	side_toggle_button.visible = not quests_panel.visible
	if quests_panel.visible:
		paused_before_open = get_tree().paused
		_set_touch_ui_visible(false)
		get_tree().paused = true
		_refresh_quests()
	else:
		_set_touch_ui_visible(true)
		get_tree().paused = paused_before_open

func _close_panel() -> void:
	quests_panel.visible = false
	side_panel.visible = side_visible
	side_toggle_button.visible = true
	_set_touch_ui_visible(true)
	get_tree().paused = paused_before_open

func _set_touch_ui_visible(value: bool) -> void:
	var controller := get_parent()
	if controller != null and controller.has_method("set_touch_ui_visible"):
		controller.set_touch_ui_visible(value)

func _refresh_side_quests() -> void:
	if side_content == null or stats == null:
		return
	for child in side_content.get_children():
		child.queue_free()
	var visible_count := 0
	for definition: Dictionary in stats.get_quest_definitions():
		var quest_id := String(definition.get("id", ""))
		var quest_path := int(definition.get("path", PlayerStats.Path.NONE))
		if quest_path != int(PlayerStats.Path.NONE) and quest_path != int(stats.chosen_path):
			continue
		if stats.is_quest_completed(quest_id):
			continue
		var target := int(definition.get("target", 1))
		var progress := mini(stats.get_quest_progress(quest_id), target)
		var available := stats.is_quest_available(quest_id)
		var title_text := String(definition.get("title_ar")) if is_arabic else String(definition.get("title"))
		var reward_xp := int(definition.get("reward_xp", 0))
		var reward_soul := int(definition.get("reward_soul", 0))
		var quest_label := Label.new()
		quest_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		quest_label.custom_minimum_size = Vector2(0.0, 58.0)
		quest_label.add_theme_font_size_override("font_size", 14)
		var state := "" if available else ("مغلقة" if is_arabic else "LOCKED")
		var reward := "XP %d + Soul %d" % [reward_xp, reward_soul]
		if is_arabic:
			quest_label.text = "%s%s\nالتقدم: %d / %d  |  الجائزة: %s" % [title_text, ("  — " + state) if not state.is_empty() else "", progress, target, reward]
		else:
			quest_label.text = "%s%s\nProgress: %d / %d  |  Reward: %s" % [title_text, ("  — " + state) if not state.is_empty() else "", progress, target, reward]
		quest_label.add_theme_color_override("font_color", Color("#e2e8f0") if available else Color("#94a3b8"))
		quest_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		side_content.add_child(quest_label)
		visible_count += 1
	if visible_count == 0:
		var empty_label := Label.new()
		empty_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty_label.text = "لا توجد مهام غير مكتملة" if is_arabic else "No incomplete quests"
		empty_label.add_theme_color_override("font_color", Color("#a7f3d0"))
		side_content.add_child(empty_label)

func _refresh_quests() -> void:
	if quest_content == null:
		return
	for child in quest_content.get_children():
		child.queue_free()
	for definition: Dictionary in stats.get_quest_definitions():
		var quest_id := String(definition.get("id", ""))
		var quest_path := int(definition.get("path", PlayerStats.Path.NONE))
		if quest_path != int(PlayerStats.Path.NONE) and quest_path != int(stats.chosen_path):
			continue
		var completed := stats.is_quest_completed(quest_id)
		var available := stats.is_quest_available(quest_id)
		var target := int(definition.get("target", 1))
		var progress := mini(stats.get_quest_progress(quest_id), target)
		var card := PanelContainer.new()
		card.custom_minimum_size = Vector2(0.0, 112.0)
		var story := bool(definition.get("story", false))
		var border := Color("#c084fc") if story and available else Color("#45658f")
		if completed:
			border = Color("#22c55e")
		card.add_theme_stylebox_override("panel", _make_style(Color(0.06, 0.1, 0.18, 0.96), border))
		quest_content.add_child(card)
		var card_margin := MarginContainer.new()
		card_margin.add_theme_constant_override("margin_left", 16)
		card_margin.add_theme_constant_override("margin_right", 16)
		card_margin.add_theme_constant_override("margin_top", 10)
		card_margin.add_theme_constant_override("margin_bottom", 10)
		card.add_child(card_margin)
		var lines := VBoxContainer.new()
		lines.add_theme_constant_override("separation", 4)
		card_margin.add_child(lines)
		var title := Label.new()
		title.add_theme_font_size_override("font_size", 20)
		var title_text := String(definition.get("title_ar")) if is_arabic else String(definition.get("title"))
		if story:
			title_text = ("قصة المسار: " if is_arabic else "PATH STORY: ") + title_text
		if completed:
			title_text += "  ✓"
		elif not available:
			title_text += "  (مغلقة)" if is_arabic else "  (LOCKED)"
		title.text = title_text
		lines.add_child(title)
		var description := Label.new()
		description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		description.text = String(definition.get("description_ar")) if is_arabic else String(definition.get("description"))
		if not available and not completed:
			var required_names: Array[String] = []
			for prerequisite in definition.get("requires", []):
				var required_definition := stats.get_quest_definition(String(prerequisite))
				required_names.append(String(required_definition.get("title_ar")) if is_arabic else String(required_definition.get("title")))
			description.text += "\n" + ("تتطلب: %s" % "، ".join(required_names) if is_arabic else "Requires: %s" % ", ".join(required_names))
		lines.add_child(description)
		var progress_label := Label.new()
		var reward := "%s XP + %s Soul" % [definition.get("reward_xp", 0), definition.get("reward_soul", 0)]
		if is_arabic:
			progress_label.text = "التقدم: %d / %d   |   المكافأة: %s XP + %s Soul" % [progress, target, definition.get("reward_xp", 0), definition.get("reward_soul", 0)]
		else:
			progress_label.text = "Progress: %d / %d   |   Reward: %s" % [progress, target, reward]
		progress_label.add_theme_color_override("font_color", Color("#bae6fd"))
		lines.add_child(progress_label)

func _on_quest_updated(_quest_id: String) -> void:
	_refresh_side_quests()
	if quests_panel.visible:
		_refresh_quests()

func _on_quest_completed(quest_id: String) -> void:
	var definition := stats.get_quest_definition(quest_id)
	var title := String(definition.get("title_ar")) if is_arabic else String(definition.get("title"))
	toast_label.text = ("اكتملت المهمة: %s" % title) if is_arabic else ("Quest complete: %s" % title)
	_refresh_side_quests()
	_refresh_quests()

func set_language(arabic: bool) -> void:
	is_arabic = arabic
	_refresh_text()
	_refresh_side_quests()
	_refresh_quests()

func _refresh_text() -> void:
	if quests_button == null:
		return
	quests_button.text = "المهام" if is_arabic else "QUESTS"
	side_title_label.text = "المهام الحالية" if is_arabic else "ACTIVE QUESTS"
	side_toggle_button.text = ("إخفاء المهام" if is_arabic else "HIDE QUESTS") if side_visible else ("إظهار المهام" if is_arabic else "SHOW QUESTS")
	title_label.text = "المهام" if is_arabic else "QUESTS"
	close_button.text = "إغلاق" if is_arabic else "CLOSE"

func _make_style(background: Color, border: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = background
	style.border_color = border
	style.set_border_width_all(2)
	style.set_corner_radius_all(12)
	return style

func _make_theme() -> Theme:
	var theme := Theme.new()
	var system_font := SystemFont.new()
	system_font.font_names = PackedStringArray(["Noto Sans Arabic", "Droid Sans Arabic", "Roboto", "Sans-Serif"])
	theme.default_font = system_font
	theme.default_font_size = 18
	return theme
