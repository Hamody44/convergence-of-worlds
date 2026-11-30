class_name SettingsUI
extends CanvasLayer

signal language_changed(arabic: bool)
signal save_game_requested
signal load_game_requested

var ui_root: Control
var settings_button: Button
var settings_panel: PanelContainer
var content: VBoxContainer
var title_label: Label
var how_to_play_label: Label
var controls_label: Label
var language_button: Button
var sound_button: Button
var save_button: Button
var load_button: Button
var status_label: Label
var close_button: Button
var is_arabic: bool = false
var paused_before_open: bool = false

func _ready() -> void:
	layer = 30
	process_mode = Node.PROCESS_MODE_ALWAYS
	ui_root = Control.new()
	ui_root.name = "SettingsUIRoot"
	ui_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_root.process_mode = Node.PROCESS_MODE_ALWAYS
	ui_root.theme = _make_theme()
	add_child(ui_root)
	_build_settings_button()
	_build_settings_panel()
	_refresh_text()

func _build_settings_button() -> void:
	settings_button = Button.new()
	settings_button.name = "SettingsButton"
	settings_button.text = "SETTINGS"
	settings_button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	settings_button.position = Vector2(-390.0, 24.0)
	settings_button.size = Vector2(145.0, 64.0)
	settings_button.custom_minimum_size = Vector2(145.0, 64.0)
	settings_button.visible = false
	settings_button.add_theme_font_size_override("font_size", 19)
	settings_button.focus_mode = Control.FOCUS_NONE
	settings_button.pressed.connect(_toggle_settings)
	ui_root.add_child(settings_button)

func _build_settings_panel() -> void:
	settings_panel = PanelContainer.new()
	settings_panel.name = "SettingsPanel"
	settings_panel.set_anchors_preset(Control.PRESET_CENTER)
	settings_panel.position = Vector2(-430.0, -300.0)
	settings_panel.size = Vector2(860.0, 600.0)
	settings_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	settings_panel.visible = false
	settings_panel.add_theme_stylebox_override("panel", _make_style(Color(0.035, 0.06, 0.12, 0.98), Color("#60a5fa")))
	ui_root.add_child(settings_panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 28)
	margin.add_theme_constant_override("margin_right", 28)
	margin.add_theme_constant_override("margin_top", 22)
	margin.add_theme_constant_override("margin_bottom", 22)
	settings_panel.add_child(margin)

	content = VBoxContainer.new()
	content.add_theme_constant_override("separation", 12)
	margin.add_child(content)

	var header := HBoxContainer.new()
	content.add_child(header)
	title_label = Label.new()
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_label.add_theme_color_override("font_color", Color("#93c5fd"))
	title_label.add_theme_font_size_override("font_size", 28)
	header.add_child(title_label)
	close_button = Button.new()
	close_button.custom_minimum_size = Vector2(120.0, 52.0)
	close_button.focus_mode = Control.FOCUS_NONE
	close_button.pressed.connect(_close_settings)
	header.add_child(close_button)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(scroll)
	var scroll_content := VBoxContainer.new()
	scroll_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll_content.add_theme_constant_override("separation", 10)
	scroll.add_child(scroll_content)

	how_to_play_label = Label.new()
	how_to_play_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	how_to_play_label.custom_minimum_size = Vector2(0.0, 128.0)
	how_to_play_label.add_theme_font_size_override("font_size", 18)
	scroll_content.add_child(how_to_play_label)

	controls_label = Label.new()
	controls_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	controls_label.custom_minimum_size = Vector2(0.0, 230.0)
	controls_label.add_theme_font_size_override("font_size", 17)
	scroll_content.add_child(controls_label)

	var separator := HSeparator.new()
	scroll_content.add_child(separator)

	language_button = Button.new()
	language_button.custom_minimum_size = Vector2(0.0, 62.0)
	language_button.add_theme_font_size_override("font_size", 19)
	language_button.focus_mode = Control.FOCUS_NONE
	language_button.pressed.connect(_toggle_language)
	scroll_content.add_child(language_button)

	sound_button = Button.new()
	sound_button.custom_minimum_size = Vector2(0.0, 62.0)
	sound_button.add_theme_font_size_override("font_size", 19)
	sound_button.focus_mode = Control.FOCUS_NONE
	sound_button.pressed.connect(_toggle_sound)
	scroll_content.add_child(sound_button)

	save_button = Button.new()
	save_button.custom_minimum_size = Vector2(0.0, 62.0)
	save_button.add_theme_font_size_override("font_size", 19)
	save_button.focus_mode = Control.FOCUS_NONE
	save_button.pressed.connect(func() -> void: save_game_requested.emit())
	scroll_content.add_child(save_button)

	load_button = Button.new()
	load_button.custom_minimum_size = Vector2(0.0, 62.0)
	load_button.add_theme_font_size_override("font_size", 19)
	load_button.focus_mode = Control.FOCUS_NONE
	load_button.pressed.connect(func() -> void: load_game_requested.emit())
	scroll_content.add_child(load_button)

	status_label = Label.new()
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status_label.add_theme_color_override("font_color", Color("#a7f3d0"))
	status_label.add_theme_font_size_override("font_size", 17)
	scroll_content.add_child(status_label)

func _toggle_settings() -> void:
	if settings_panel.visible:
		_close_settings()
		return
	paused_before_open = get_tree().paused
	settings_panel.visible = true
	_set_touch_ui_visible(false)
	get_tree().paused = true

func _close_settings() -> void:
	settings_panel.visible = false
	_set_touch_ui_visible(true)
	get_tree().paused = paused_before_open

func _set_touch_ui_visible(value: bool) -> void:
	var controller := get_parent()
	if controller != null and controller.has_method("set_touch_ui_visible"):
		controller.set_touch_ui_visible(value)

func _toggle_language() -> void:
	set_language(not is_arabic)
	language_changed.emit(is_arabic)

func _toggle_sound() -> void:
	var manager := get_tree().get_first_node_in_group("sound_manager")
	if manager != null:
		manager.toggle()
	_refresh_sound_text()

func set_language(arabic: bool) -> void:
	is_arabic = arabic
	_refresh_text()

func _refresh_text() -> void:
	if settings_button == null:
		return
	settings_button.text = "الإعدادات" if is_arabic else "SETTINGS"
	title_label.text = "الإعدادات" if is_arabic else "SETTINGS"
	close_button.text = "إغلاق" if is_arabic else "CLOSE"
	if is_arabic:
		how_to_play_label.text = "كيفية اللعب\nتحرّك داخل الساحة، اختر مسار الصعود، قاتل الأعداء، اجمع الخبرة والمعدات، ثم اهزم زعيم المرحلة لفتح البوابة والانتقال إلى المرحلة التالية. استخدم شجرة الروح لتطوير الإحصائيات وفتح المهارات." \
			+ "\n\nيمكنك فتح هذه اللوحة أثناء اللعب لإيقاف اللعبة مؤقتًا وقراءة التعليمات."
		controls_label.text = "التحكم\n• الحركة: W / A / S / D أو الأسهم\n• القفز: Space\n• الهجوم الأساسي: J أو زر الفأرة الأيسر\n• المهارات: 1 / 2 / 3 أو أزرار المهارات على الشاشة\n• شجرة الروح: K\n• العتاد والحقيبة: I\n• فتح الصندوق أو استخدام البوابة: F / E\n• الهاتف أو الجهاز اللوحي: لوحة الاتجاه للحركة، زر القفز والهجوم، واسحب منطقة الكاميرا لتدويرها."
		language_button.text = "التبديل إلى الإنجليزية  |  Switch to English"
	else:
		how_to_play_label.text = "HOW TO PLAY\nMove around the arena, choose an Ascension path, fight enemies, collect experience and gear, then defeat the stage boss to unlock the portal and advance. Use the Soul Tree to improve stats and unlock skills." \
			+ "\n\nOpen this panel at any time to pause the game and read the instructions."
		controls_label.text = "CONTROLS\n• Movement: W / A / S / D or Arrow Keys\n• Jump: Space\n• Basic attack: J or Left Mouse Button\n• Skills: 1 / 2 / 3 or the on-screen skill buttons\n• Soul Tree: K\n• Gear and inventory: I\n• Open chest or use portal: F / E\n• Tablet or phone: use the directional pad, jump and attack buttons, and drag the camera area to rotate."
		language_button.text = "التبديل إلى العربية  |  Switch to Arabic"
	if is_arabic:
		save_button.text = "حفظ اللعبة"
		load_button.text = "تحميل اللعبة"
	else:
		save_button.text = "SAVE GAME"
		load_button.text = "LOAD GAME"
	_refresh_sound_text()

func show_status(english: String, arabic: String) -> void:
	if status_label == null:
		return
	status_label.text = arabic if is_arabic else english

func show_save_result(success: bool) -> void:
	if success:
		show_status("Game saved successfully.", "تم حفظ اللعبة بنجاح.")
	else:
		show_status("Could not save the game.", "تعذر حفظ اللعبة.")

func show_load_result(success: bool) -> void:
	if success:
		show_status("Game loaded successfully.", "تم تحميل اللعبة بنجاح.")
	else:
		show_status("No valid save file was found.", "لم يتم العثور على ملف حفظ صالح.")

func _refresh_sound_text() -> void:
	if sound_button == null:
		return
	var manager := get_tree().get_first_node_in_group("sound_manager")
	var enabled := true if manager == null else not bool(manager.muted)
	if is_arabic:
		sound_button.text = "الصوت: مفعّل" if enabled else "الصوت: متوقف"
	else:
		sound_button.text = "SOUND: ON" if enabled else "SOUND: OFF"

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and settings_panel != null and settings_panel.visible:
		_close_settings()
		get_viewport().set_input_as_handled()

func _make_style(background: Color, border: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = background
	style.border_color = border
	style.set_border_width_all(2)
	style.set_corner_radius_all(14)
	return style

func _make_theme() -> Theme:
	var theme := Theme.new()
	var system_font := SystemFont.new()
	system_font.font_names = PackedStringArray(["Noto Sans Arabic", "Droid Sans Arabic", "Roboto", "Sans-Serif"])
	theme.default_font = system_font
	theme.default_font_size = 18
	return theme
