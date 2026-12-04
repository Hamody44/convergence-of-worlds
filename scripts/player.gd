gdscript
class_name ActionRPGPlayer
extends CharacterBody3D

signal health_changed(current: float, maximum: float)
signal energy_changed(current: float, maximum: float)

@export var max_health: float = 120.0
@export var max_energy: float = 100.0
@export var base_speed: float = 6.0
@export var jump_velocity: float = 8.5
@export var gravity: float = 18.0

var health: float = 120.0
var energy: float = 100.0
var stats: PlayerStats
var touch_move: Vector2 = Vector2.ZERO
var arena_spawn_position: Vector3 = Vector3.ZERO
var current_jump_velocity: float = 8.5

var visual_root: Node3D
var camera_rig: Node3D
var spring_arm: SpringArm3D
var camera: Camera3D
var hit_box: Area3D

var is_dashing: bool = false
var dash_timer: float = 0.0
var dash_cooldown: float = 0.0
var is_invincible: bool = false
const DASH_SPEED: float = 22.0
const DASH_DURATION: float = 0.18
const DASH_COOLDOWN_TIME: float = 0.8
const DASH_ENERGY_COST: float = 20.0
var dash_direction: Vector3 = Vector3.FORWARD

var screen_shake_intensity: float = 0.0
var screen_shake_duration: float = 0.0

func _ready() -> void:
	add_to_group("player")
	collision_layer = 2
	collision_mask = 5
	floor_snap_length = 0.4
	health = max_health
	energy = max_energy
	_build_player_nodes()
	_build_camera_rig()
	_build_hitbox()

func refresh_after_load() -> void:
	if stats != null:
		max_health = 100.0 + float(stats.get_effective_stat("health")) + float(stats.level) * 15.0
		max_energy = 80.0 + float(stats.get_effective_stat("mana" if stats.chosen_path == PlayerStats.Path.MAGIC else ("qi" if stats.chosen_path == PlayerStats.Path.CULTIVATION else "willpower"))) + float(stats.level) * 10.0
		health = max_health
		energy = max_energy
		health_changed.emit(health, max_health)
		energy_changed.emit(energy, max_energy)

func _build_player_nodes() -> void:
	var collision := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.45
	capsule.height = 1.8
	collision.shape = capsule
	collision.position.y = 0.9
	add_child(collision)
	
	visual_root = Node3D.new()
	visual_root.name = "PlayerVisual"
	add_child(visual_root)
	
	var mesh_instance := MeshInstance3D.new()
	var mesh := CapsuleMesh.new()
	mesh.radius = 0.45
	mesh.height = 1.8
	mesh_instance.mesh = mesh
	mesh_instance.position.y = 0.9
	var material := StandardMaterial3D.new()
	material.albedo_color = Color("#38bdf8")
	material.roughness = 0.4
	mesh_instance.material_override = material
	visual_root.add_child(mesh_instance)

func _build_camera_rig() -> void:
	camera_rig = Node3D.new()
	camera_rig.name = "CameraRig"
	camera_rig.position = Vector3(0.0, 1.4, 0.0)
	add_child(camera_rig)
	
	spring_arm = SpringArm3D.new()
	spring_arm.name = "SpringArm3D"
	spring_arm.spring_length = 6.5
	spring_arm.margin = 0.4
	spring_arm.position = Vector3(0.0, 0.5, 0.0)
	spring_arm.rotation_degrees = Vector3(-22.0, 0.0, 0.0)
	spring_arm.collision_mask = 1
	camera_rig.add_child(spring_arm)
	
	camera = Camera3D.new()
	camera.name = "Camera3D"
	camera.current = true
	camera.fov = 68.0
	spring_arm.add_child(camera)

func _build_hitbox() -> void:
	hit_box = Area3D.new()
	hit_box.name = "BasicAttackHitBox"
	hit_box.collision_layer = 2
	hit_box.collision_mask = 4
	hit_box.monitoring = false
	var shape_node := CollisionShape3D.new()
	var box_shape := BoxShape3D.new()
	box_shape.size = Vector3(1.6, 1.5, 2.0)
	shape_node.shape = box_shape
	shape_node.position = Vector3(0.0, 1.0, -1.2)
	hit_box.add_child(shape_node)
	add_child(hit_box)
	hit_box.body_entered.connect(_on_hitbox_body_entered)

func _physics_process(delta: float) -> void:
	_update_screen_shake(delta)
	
	if dash_cooldown > 0.0:
		dash_cooldown -= delta
	
	if Input.is_action_just_pressed("skill_3") and dash_cooldown <= 0.0 and not is_dashing:
		_start_dash()
	
	if is_dashing:
		dash_timer -= delta
		velocity = dash_direction * DASH_SPEED
		velocity.y = 0.0
		move_and_slide()
		if dash_timer <= 0.0:
			is_dashing = false
			is_invincible = false
		return

	var input_dir := Vector3.ZERO
	if touch_move.length_squared() > 0.01:
		input_dir = Vector3(touch_move.x, 0.0, touch_move.y)
	else:
		input_dir = Input.get_vector("move_left", "move_right", "move_forward", "move_backward")
		input_dir = Vector3(input_dir.x, 0.0, input_dir.y)
	
	var cam_transform := camera.global_transform
	var forward := -cam_transform.basis.z
	var right := cam_transform.basis.x
	forward.y = 0.0
	right.y = 0.0
	forward = forward.normalized()
	right = right.normalized()
	
	var move_direction := (forward * -input_dir.z + right * input_dir.x).normalized()
	
	var current_spd := base_speed
	if stats != null:
		current_spd += float(stats.get_effective_stat("speed")) * 0.15
	
	if move_direction.length_squared() > 0.001:
		velocity.x = move_direction.x * current_spd
		velocity.z = move_direction.z * current_spd
		var target_angle := atan2(move_direction.x, move_direction.z)
		visual_root.rotation.y = lerp_angle(visual_root.rotation.y, target_angle, 0.2)
	else:
		velocity.x = move_toward(velocity.x, 0.0, current_spd * 0.2)
		velocity.z = move_toward(velocity.z, 0.0, current_spd * 0.2)
	
	if not is_on_floor():
		velocity.y -= gravity * delta
	else:
		velocity.y = 0.0
		if Input.is_action_just_pressed("jump"):
			velocity.y = current_jump_velocity
	
	move_and_slide()
	
	if energy < max_energy:
		energy = minf(max_energy, energy + delta * 8.0)
		energy_changed.emit(energy, max_energy)

func _start_dash() -> void:
	if energy < DASH_ENERGY_COST:
		return
	energy -= DASH_ENERGY_COST
	energy_changed.emit(energy, max_energy)
	
	is_dashing = true
	dash_timer = DASH_DURATION
	dash_cooldown = DASH_COOLDOWN_TIME
	is_invincible = true
	
	var current_transform := camera.global_transform
	var forward := -current_transform.basis.z
	forward.y = 0.0
	dash_direction = forward.normalized()
	if dash_direction.length_squared() < 0.01:
		dash_direction = -visual_root.basis.z

func trigger_screen_shake(intensity: float, duration: float) -> void:
	screen_shake_intensity = intensity
	screen_shake_duration = duration

func _update_screen_shake(delta: float) -> void:
	if screen_shake_duration > 0.0:
		screen_shake_duration -= delta
		var offset := Vector3(
			randf_range(-1.0, 1.0) * screen_shake_intensity,
			randf_range(-1.0, 1.0) * screen_shake_intensity,
			0.0
		)
		camera.position = offset
	else:
		camera.position = Vector3.ZERO

func basic_attack() -> void:
	hit_box.monitoring = true
	_spawn_slash_effect()
	var timer := get_tree().create_timer(0.25)
	timer.timeout.connect(func() -> void:
		if is_instance_valid(hit_box):
			hit_box.monitoring = false
	)

func _on_hitbox_body_entered(body: Node3D) -> void:
	if body.has_method("take_damage") and body != self:
		var base_dmg := 18.0
		if stats != null:
			base_dmg += float(stats.get_effective_stat("strength")) * 1.25
		body.take_damage(base_dmg)
		trigger_screen_shake(0.15, 0.2)

func take_damage(amount: float) -> void:
	if is_invincible:
		return
	var final_dmg := maxf(amount, 1.0)
	if stats != null:
		final_dmg = maxf(final_dmg - float(stats.get_effective_stat("willpower")) * 0.3, 1.0)
	health = maxf(health - final_dmg, 0.0)
	health_changed.emit(health, max_health)
	trigger_screen_shake(0.3, 0.35)
	if health <= 0.0:
		_respawn()

func _respawn() -> void:
	health = max_health
	global_position = arena_spawn_position
	health_changed.emit(health, max_health)

func rotate_camera_by(delta_pixels: Vector2) -> void:
	if camera_rig != null:
		camera_rig.rotation.y -= delta_pixels.x * 0.005
	if spring_arm != null:
		spring_arm.rotation.x = clampf(spring_arm.rotation.x - delta_pixels.y * 0.005, -1.2, 0.3)

func _spawn_slash_effect() -> void:
	var slash := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(1.4, 0.1, 1.4)
	slash.mesh = mesh
	slash.position = Vector3(0.0, 1.0, -1.0)
	var material := StandardMaterial3D.new()
	material.albedo_color = Color("#7dd3fc")
	material.emission_enabled = true
	material.emission = Color("#38bdf8")
	material.emission_energy_multiplier = 4.0
	slash.material_override = material
	get_parent().add_child(slash)
	slash.global_position = global_position + Vector3.UP + visual_root.basis.z * -1.0
	var tween := slash.create_tween()
	tween.tween_property(slash, "scale", Vector3.ONE * 1.6, 0.15)
	tween.tween_callback(slash.queue_free)