class_name MainMenu
extends CanvasLayer

var main_controller: Node
var player: ActionRPGPlayer
var stats: PlayerStats
var sound_manager: SoundManager
var root: Control
var menu_shade: ColorRect
var menu_panel: PanelContainer
var pause_panel: PanelContainer
var title_label: Label
var prologue_label: Label
var summary_label: Label
var continue_button: Button
var new_journey_button: Button
var language_button: Button
var sound_button: Button
var pause_button: Button
var resume_button: Button
var save_menu_button: Button
var exit_button: Button
var pause_controls_label: Label
var sound_volume_label: Label
var music_volume_label: Label
var sound_volume_slider: HSlider
var music_volume_slider: HSlider
var confirm_new_journey: bool = false
var is_arabic: bool = false
var preview_camera: Camera3D
var preview_rig: Node3D
var preview_time: float = 0.0
var menu_visible: bool = false

func setup(controller: Node, player_node: ActionRPGPlayer, manager: SoundManager) -> void:
	main_controller = controller
	player = player_node
	stats = player_node.stats
	sound_manager = manager

func _ready() -> void:
	layer = 60
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_preview_camera()
	_build_ui()
	show_main_menu()

func _process(delta: float) -> void:
	if preview_camera != null and preview_camera.current:
		preview_time += delta * 0.18
		preview_rig.rotation.y = preview_time
		preview_camera.position = Vector3(sin(preview_time) * 15.0, 7.5, cos(preview_time) * 15.0)
		preview_camera.look_at(Vector3(0.0, 1.0, -2.0), Vector3.UP)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		handle_back()
		get_viewport().set_input_as_handled()

func _build_preview_camera() -> void:
	preview_rig = Node3D.new()
	preview_rig.name = "MainMenuPreviewRig"
	add_child(preview_rig)
	preview_camera = Camera3D.new()
	preview_camera.name = "MainMenuPreviewCamera"
	preview_camera.position = Vector3(15.0, 7.5, 0.0)
	preview_camera.fov = 58.0
	preview_rig.add_child(preview_camera)

func _build_ui() -> void:
	root = Control.new()
	root.name = "MainMenuRoot"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = _make_theme()
	add_child(root)
	menu_shade = ColorRect.new()
	menu_shade.color = Color(0.015, 0.025, 0.07, 0.68)
	menu_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	menu_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(menu_shade)
	menu_panel = _make_panel(Vector2(-430.0, -310.0), Vector2(860.0, 620.0))
	root.add_child(menu_panel)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 42)
	margin.add_theme_constant_override("margin_right", 42)
	margin.add_theme_constant_override("margin_top", 30)
	margin.add_theme_constant_override("margin_bottom", 30)
	menu_panel.add_child(margin)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 14)
	margin.add_child(content)
	title_label = Label.new()
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_label.add_theme_color_override("font_color", Color("#fde68a"))
	title_label.add_theme_font_size_override("font_size", 38)
	content.add_child(title_label)
	var rule := HSeparator.new()
	content.add_child(rule)
	prologue_label = Label.new()
	prologue_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	prologue_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prologue_label.custom_minimum_size = Vector2(0.0, 116.0)
	prologue_label.add_theme_font_size_override("font_size", 20)
	content.add_child(prologue_label)
	summary_label = Label.new()
	summary_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	summary_label.add_theme_color_override("font_color", Color("#bae6fd"))
	summary_label.add_theme_font_size_override("font_size", 18)
	content.add_child(summary_label)
	continue_button = _make_button(content, "", 64)
	continue_button.pressed.connect(_on_continue_pressed)
	new_journey_button = _make_button(content, "", 64)
	new_journey_button.pressed.connect(_on_new_journey_pressed)
	var options := HBoxContainer.new()
	options.alignment = BoxContainer.ALIGNMENT_CENTER
	options.add_theme_constant_override("separation", 16)
	content.add_child(options)
	language_button = _make_button(options, "", 52)
	language_button.custom_minimum_size = Vector2(190.0, 52.0)
	language_button.pressed.connect(_toggle_language)
	sound_button = _make_button(options, "", 52)
	sound_button.custom_minimum_size = Vector2(190.0, 52.0)
	sound_button.pressed.connect(_toggle_sound)
	_build_pause_overlay()
	_refresh_text()

func _build_pause_overlay() -> void:
	pause_button = Button.new()
	pause_button.name = "PauseMenuButton"
	pause_button.set_anchors_preset(Control.PRESET_TOP_LEFT)
	pause_button.position = Vector2(24.0, 20.0)
	pause_button.size = Vector2(72.0, 60.0)
	pause_button.custom_minimum_size = Vector2(72.0, 60.0)
	pause_button.add_theme_font_size_override("font_size", 27)
	pause_button.focus_mode = Control.FOCUS_NONE
	pause_button.pressed.connect(open_pause_menu)
	root.add_child(pause_button)
	pause_panel = _make_panel(Vector2(-390.0, -305.0), Vector2(780.0, 610.0))
	pause_panel.visible = false
	root.add_child(pause_panel)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 34)
	margin.add_theme_constant_override("margin_right", 34)
	margin.add_theme_constant_override("margin_top", 24)
	margin.add_theme_constant_override("margin_bottom", 24)
	pause_panel.add_child(margin)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 8)
	margin.add_child(content)
	var title := Label.new()
	title.name = "PauseTitle"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_color", Color("#fde68a"))
	title.add_theme_font_size_override("font_size", 30)
	content.add_child(title)
	pause_controls_label = Label.new()
	pause_controls_label.name = "PauseControls"
	pause_controls_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	pause_controls_label.custom_minimum_size = Vector2(0.0, 150.0)
	pause_controls_label.add_theme_font_size_override("font_size", 16)
	content.add_child(pause_controls_label)
	sound_volume_label = Label.new()
	content.add_child(sound_volume_label)
	sound_volume_slider = HSlider.new()
	sound_volume_slider.min_value = 0.0
	sound_volume_slider.max_value = 1.0
	sound_volume_slider.step = 0.05
	sound_volume_slider.value = 0.8
	sound_volume_slider.custom_minimum_size = Vector2(0.0, 28.0)
	sound_volume_slider.value_changed.connect(_on_sound_volume_changed)
	content.add_child(sound_volume_slider)
	music_volume_label = Label.new()
	content.add_child(music_volume_label)
	music_volume_slider = HSlider.new()
	music_volume_slider.min_value = 0.0
	music_volume_slider.max_value = 1.0
	music_volume_slider.step = 0.05
	music_volume_slider.value = 0.8
	music_volume_slider.custom_minimum_size = Vector2(0.0, 28.0)
	music_volume_slider.value_changed.connect(_on_music_volume_changed)
	content.add_child(music_volume_slider)
	resume_button = _make_button(content, "", 64)
	resume_button.pressed.connect(close_pause_menu)
	save_menu_button = _make_button(content, "", 64)
	save_menu_button.pressed.connect(_save_from_pause)
	exit_button = _make_button(content, "", 64)
	exit_button.pressed.connect(_exit_game)

func _make_panel(panel_position: Vector2, panel_size: Vector2) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.position = panel_position
	panel.size = panel_size
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.035, 0.06, 0.13, 0.97)
	style.border_color = Color("#f4c95d")
	style.set_border_width_all(2)
	style.set_corner_radius_all(18)
	panel.add_theme_stylebox_override("panel", style)
	return panel

func _make_button(parent: Node, text_value: String, height: float) -> Button:
	var button := Button.new()
	button.text = text_value
	button.custom_minimum_size = Vector2(0.0, height)
	button.add_theme_font_size_override("font_size", 22)
	button.focus_mode = Control.FOCUS_NONE
	parent.add_child(button)
	return button

func show_main_menu() -> void:
	menu_visible = true
	confirm_new_journey = false
	_set_touch_ui_visible(false)
	menu_panel.visible = true
	pause_panel.visible = false
	pause_button.visible = false
	menu_shade.visible = true
	get_tree().paused = true
	if preview_camera != null:
		preview_camera.current = true
	_refresh_summary()

func hide_main_menu() -> void:
	menu_visible = false
	_set_touch_ui_visible(true)
	menu_panel.visible = false
	pause_button.visible = true
	menu_shade.visible = false
	if preview_camera != null:
		preview_camera.current = false
	if player != null and player.camera != null:
		player.camera.current = true

func open_pause_menu() -> void:
	if menu_visible:
		return
	_set_touch_ui_visible(false)
	pause_panel.visible = true
	menu_shade.visible = true
	get_tree().paused = true
	_refresh_pause_audio_values()
	_play_click()

func close_pause_menu() -> void:
	pause_panel.visible = false
	_set_touch_ui_visible(true)
	menu_shade.visible = false
	get_tree().paused = false
	_play_click()

func handle_back() -> bool:
	if menu_visible:
		return true
	if pause_panel.visible:
		close_pause_menu()
		return true
	open_pause_menu()
	return true

func _set_touch_ui_visible(value: bool) -> void:
	if main_controller != null and main_controller.has_method("set_touch_ui_visible"):
		main_controller.set_touch_ui_visible(value)

func _on_continue_pressed() -> void:
	_play_click()
	if not FileAccess.file_exists(PlayerStats.SAVE_PATH):
		_on_new_journey_pressed()
		return
	hide_main_menu()
	get_tree().paused = false

func _on_new_journey_pressed() -> void:
	_play_click()
	if FileAccess.file_exists(PlayerStats.SAVE_PATH) and not confirm_new_journey:
		confirm_new_journey = true
		new_journey_button.text = _tr("Confirm New Journey?", "تأكيد بدء رحلة جديدة؟")
		return
	confirm_new_journey = false
	stats.reset_save()
	hide_main_menu()
	get_tree().paused = true
	if main_controller != null and main_controller.has_method("show_path_selection"):
		main_controller.show_path_selection()

func _save_and_show_menu() -> void:
	_play_click()
	if stats != null:
		stats.save_to_disk()
	pause_panel.visible = false
	show_main_menu()

func _save_from_pause() -> void:
	_play_click()
	if stats != null:
		stats.save_to_disk()

func _exit_game() -> void:
	_play_click()
	get_tree().quit()

func _on_sound_volume_changed(value: float) -> void:
	if sound_manager != null and sound_manager.has_method("set_sound_volume"):
		sound_manager.set_sound_volume(value)

func _on_music_volume_changed(value: float) -> void:
	if sound_manager != null and sound_manager.has_method("set_music_volume"):
		sound_manager.set_music_volume(value)

func _refresh_pause_audio_values() -> void:
	if sound_manager == null:
		return
	if sound_volume_slider != null:
		sound_volume_slider.set_value_no_signal(sound_manager.sound_volume)
	if music_volume_slider != null:
		music_volume_slider.set_value_no_signal(sound_manager.music_volume)

func _toggle_language() -> void:
	is_arabic = not is_arabic
	_play_click()
	if main_controller != null and main_controller.has_method("_on_language_changed"):
		main_controller._on_language_changed(is_arabic)
	_refresh_text()

func _toggle_sound() -> void:
	if sound_manager != null:
		sound_manager.toggle()
	_refresh_text()
	_play_click()

func _refresh_summary() -> void:
	if stats == null:
		return
	if FileAccess.file_exists(PlayerStats.SAVE_PATH):
		var path_name := stats.get_path_name(is_arabic)
		summary_label.text = _tr("Saved Journey: %s | Rank %d | Level %d | Stage %d" % [path_name, stats.ascension_rank, stats.level, stats.current_stage], "رحلتك المحفوظة: %s | الرتبة %d | المستوى %d | المرحلة %d" % [path_name, stats.ascension_rank, stats.level, stats.current_stage])
		continue_button.disabled = false
	else:
		summary_label.text = _tr("No saved journey found.", "لا توجد رحلة محفوظة.")
		continue_button.disabled = true

func _refresh_text() -> void:
	if title_label == null:
		return
	title_label.text = "Path of Ascension — طريق السمو"
	prologue_label.text = _tr("The village was erased by monsters. You are its lone survivor. Walk the four paths, awaken your soul, and ascend beyond the worlds.", "دُمّرت القرية على يد الوحوش، وأنت الناجي الوحيد. اسلك المسارات الأربعة، وأيقظ روحك، واصعد إلى ما وراء العوالم.")
	continue_button.text = _tr("CONTINUE JOURNEY", "استكمال الرحلة")
	if not confirm_new_journey:
		new_journey_button.text = _tr("NEW JOURNEY", "رحلة جديدة")
	language_button.text = _tr("عربي / EN", "EN / عربي")
	var sound_on := sound_manager == null or not sound_manager.muted
	sound_button.text = _tr("SOUND: ON" if sound_on else "SOUND: OFF", "الصوت: تشغيل" if sound_on else "الصوت: إيقاف")
	pause_button.text = "⏸"
	var pause_title := pause_panel.get_node_or_null("MarginContainer/VBoxContainer/PauseTitle")
	if pause_title is Label:
		pause_title.text = _tr("PAUSED", "متوقف مؤقتًا")
	resume_button.text = _tr("RESUME", "استكمال")
	save_menu_button.text = _tr("SAVE GAME", "حفظ اللعبة")
	exit_button.text = _tr("EXIT GAME", "الخروج من اللعبة")
	if pause_controls_label != null:
		pause_controls_label.text = _tr("HOW TO PLAY\nW / A / S / D or Arrow Keys: Move\nSpace: Jump   |   J / Left Mouse Button: Attack\n1 / 2 / 3: Skills   |   K: Soul Tree   |   I: Gear\nF / E: Chest or Portal   |   Esc: Pause / Resume", "كيفية اللعب\nW / A / S / D أو الأسهم: الحركة\nSpace: القفز   |   J أو زر الفأرة الأيسر: الهجوم\n1 / 2 / 3: المهارات   |   K: شجرة الروح   |   I: العتاد\nF / E: الصندوق أو البوابة   |   Esc: إيقاف / استئناف")
	if sound_volume_label != null:
		sound_volume_label.text = _tr("Sound volume", "مستوى المؤثرات الصوتية")
	if music_volume_label != null:
		music_volume_label.text = _tr("Music volume", "مستوى الموسيقى")
	_refresh_pause_audio_values()
	_refresh_summary()

func _play_click() -> void:
	if sound_manager != null and sound_manager.has_method("play_ui_click"):
		sound_manager.play_ui_click()

func _tr(english: String, arabic: String) -> String:
	return arabic if is_arabic else english

func _make_theme() -> Theme:
	var theme := Theme.new()
	var system_font := SystemFont.new()
	system_font.font_names = PackedStringArray(["Noto Sans Arabic", "Droid Sans Arabic", "Roboto", "Sans-Serif"])
	theme.default_font = system_font
	theme.default_font_size = 18
	return theme
