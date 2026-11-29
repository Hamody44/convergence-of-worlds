class_name LiveRadar
extends Control

var player: ActionRPGPlayer
var portal: StagePortal
var radar_range: float = 24.0
var radar_radius: float = 82.0
var pulse_time: float = 0.0

func setup(player_node: ActionRPGPlayer, portal_node: StagePortal) -> void:
	player = player_node
	portal = portal_node

func _ready() -> void:
	custom_minimum_size = Vector2(176.0, 176.0)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	queue_redraw()

func _process(delta: float) -> void:
	pulse_time += delta
	queue_redraw()

func _draw() -> void:
	var center := size * 0.5
	if center.x < 1.0:
		center = Vector2(88.0, 88.0)
	var disc := Color(0.015, 0.03, 0.07, 0.84)
	draw_circle(center, radar_radius + 5.0, Color(0.25, 0.55, 0.75, 0.4))
	draw_circle(center, radar_radius, disc)
	for ring_radius in [radar_radius * 0.33, radar_radius * 0.66, radar_radius]:
		draw_arc(center, ring_radius, 0.0, TAU, 64, Color(0.45, 0.72, 0.85, 0.34), 1.2)
	draw_line(center - Vector2(radar_radius, 0.0), center + Vector2(radar_radius, 0.0), Color(0.45, 0.72, 0.85, 0.18), 1.0)
	draw_line(center - Vector2(0.0, radar_radius), center + Vector2(0.0, radar_radius), Color(0.45, 0.72, 0.85, 0.18), 1.0)
	if player == null:
		return
	var facing := player.global_transform.basis * Vector3(0.0, 0.0, -1.0)
	var arrow := Vector2(-facing.x, facing.z).normalized()
	if arrow.length_squared() < 0.01:
		arrow = Vector2(0.0, -1.0)
	var perp := Vector2(-arrow.y, arrow.x)
	draw_colored_polygon(PackedVector2Array([center + arrow * 13.0, center - arrow * 9.0 + perp * 7.0, center - arrow * 9.0 - perp * 7.0]), Color.WHITE)
	for enemy in get_tree().get_nodes_in_group("regular_enemy"):
		if enemy is Node3D and not bool(enemy.get("is_defeated")):
			_draw_marker(center, enemy.global_position, Color("#ef4444"), 4.0)
	for boss in get_tree().get_nodes_in_group("area_boss"):
		if boss is Node3D and not bool(boss.get("is_defeated")):
			var marker := _relative_point(center, boss.global_position)
			var pulse := 7.0 + sin(pulse_time * 5.0) * 2.0
			draw_colored_polygon(PackedVector2Array([marker + Vector2(0.0, -pulse), marker + Vector2(pulse, 0.0), marker + Vector2(0.0, pulse), marker + Vector2(-pulse, 0.0)]), Color("#c026d3"))
	for chest in get_tree().get_nodes_in_group("loot_chest"):
		if chest is Node3D and not bool(chest.get("is_opened")):
			_draw_marker(center, chest.global_position, Color("#facc15"), 3.5)
	if portal != null and portal.is_available:
		var portal_point := _relative_point(center, portal.global_position)
		draw_arc(portal_point, 8.0 + sin(pulse_time * 4.0), 0.0, TAU, 24, Color("#22d3ee"), 2.5)
		draw_circle(portal_point, 2.5, Color("#a5f3fc"))
	draw_string(ThemeDB.fallback_font, Vector2(8.0, size.y - 8.0), "RADAR", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.7, 0.9, 1.0, 0.85))

func _draw_marker(center: Vector2, world_position: Vector3, color: Color, marker_size: float) -> void:
	var point := _relative_point(center, world_position)
	draw_circle(point, marker_size, color)

func _relative_point(center: Vector2, world_position: Vector3) -> Vector2:
	var offset := world_position - player.global_position
	offset.y = 0.0
	var distance := offset.length()
	if distance > radar_range:
		offset = offset.normalized() * radar_range
	var forward := player.global_transform.basis * Vector3(0.0, 0.0, -1.0)
	var right := player.global_transform.basis * Vector3(1.0, 0.0, 0.0)
	var local := Vector2(offset.dot(right), -offset.dot(forward))
	return center + local / radar_range * radar_radius * 0.86
