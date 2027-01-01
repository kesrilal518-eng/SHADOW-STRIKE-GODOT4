extends CharacterBody3D
## Third-person player for Android + desktop.
## Mobile move/look/fire via MobileUI signals.

@export var walk_speed: float = 5.5
@export var sprint_speed: float = 8.5
@export var jump_velocity: float = 6.2
@export var mouse_sensitivity: float = 0.0025
@export var touch_look_sensitivity: float = 0.0055
@export var health: int = 100
@export var max_health: int = 100
@export var fire_cooldown: float = 0.16
@export var damage: int = 28
@export var max_ammo: int = 30
@export var reload_time: float = 1.4

signal health_changed(current: int, maximum: int)
signal ammo_changed(current: int, maximum: int)
signal died

@onready var spring: SpringArm3D = $SpringArm3D
@onready var camera: Camera3D = $SpringArm3D/Camera3D
@onready var model_root: Node3D = $ModelRoot
@onready var muzzle: Marker3D = $Muzzle
@onready var shoot_ray: RayCast3D = $ShootRay

var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var yaw: float = 0.0
var pitch: float = -0.25
var can_fire: bool = true
var is_reloading: bool = false
var ammo: int = 30
var is_dead: bool = false
var sprinting: bool = false

var mobile_move: Vector2 = Vector2.ZERO
var mobile_look: Vector2 = Vector2.ZERO
var mobile_fire_pressed: bool = false
var mobile_jump_pressed: bool = false
var mobile_sprint_pressed: bool = false

func _ready() -> void:
	add_to_group("player")
	collision_layer = 2
	collision_mask = 1 | 4
	if shoot_ray:
		shoot_ray.enabled = true
		shoot_ray.target_position = Vector3(0, 0, -100)
		shoot_ray.collision_mask = 1 | 4
	if spring:
		spring.spring_length = 4.2
		spring.collision_mask = 1
		spring.margin = 0.2
	emit_signal("health_changed", health, max_health)
	emit_signal("ammo_changed", ammo, max_ammo)
	if DisplayServer.is_touchscreen_available() or OS.has_feature("android") or OS.has_feature("mobile"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_apply_camera_rotation()

func _unhandled_input(event: InputEvent) -> void:
	if is_dead:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_apply_look(-event.relative.x * mouse_sensitivity, -event.relative.y * mouse_sensitivity)
	if event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED else Input.MOUSE_MODE_CAPTURED
	if event.is_action_pressed("fire") and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		try_fire()
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			try_fire()
	if event.is_action_pressed("reload"):
		reload()

func _apply_look(dyaw: float, dpitch: float) -> void:
	yaw += dyaw
	pitch = clamp(pitch + dpitch, -1.1, 0.55)
	_apply_camera_rotation()

func _apply_camera_rotation() -> void:
	if spring:
		spring.rotation.y = yaw
		spring.rotation.x = pitch

func _physics_process(delta: float) -> void:
	if is_dead:
		return

	# Consume touch look each frame
	if mobile_look.length_squared() > 0.00001:
		_apply_look(mobile_look.x * touch_look_sensitivity, mobile_look.y * touch_look_sensitivity)
		mobile_look = Vector2.ZERO

	if not is_on_floor():
		velocity.y -= gravity * delta

	var want_jump := Input.is_action_just_pressed("jump") or mobile_jump_pressed
	if want_jump and is_on_floor():
		velocity.y = jump_velocity
	mobile_jump_pressed = false

	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	if mobile_move.length_squared() > 0.01:
		input_dir = mobile_move

	sprinting = Input.is_action_pressed("sprint") or mobile_sprint_pressed
	var current_speed := sprint_speed if sprinting else walk_speed

	# Move relative to camera yaw (third-person)
	var basis_yaw := Basis(Vector3.UP, yaw)
	var direction := (basis_yaw * Vector3(input_dir.x, 0.0, input_dir.y)).normalized()
	if direction.length_squared() > 0.001:
		velocity.x = direction.x * current_speed
		velocity.z = direction.z * current_speed
		# Rotate body toward move direction smoothly
		var target_yaw := atan2(-direction.x, -direction.z)
		model_root.rotation.y = lerp_angle(model_root.rotation.y, target_yaw, clamp(12.0 * delta, 0.0, 1.0))
	else:
		velocity.x = move_toward(velocity.x, 0.0, current_speed * 8.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, current_speed * 8.0 * delta)

	move_and_slide()

	# Keep muzzle / ray aimed with camera
	if camera and shoot_ray and muzzle:
		var aim_origin := camera.global_position
		var aim_dir := -camera.global_transform.basis.z
		shoot_ray.global_position = aim_origin
		shoot_ray.target_position = aim_dir * 100.0
		muzzle.global_position = aim_origin + aim_dir * 0.8 + camera.global_transform.basis.x * 0.2

	if mobile_fire_pressed:
		try_fire()

func try_fire() -> void:
	if not can_fire or is_dead or is_reloading or ammo <= 0:
		return
	can_fire = false
	ammo -= 1
	emit_signal("ammo_changed", ammo, max_ammo)
	_play_muzzle_flash()
	_raycast_hit()
	get_tree().create_timer(fire_cooldown).timeout.connect(func(): can_fire = true)
	if ammo <= 0:
		reload()

func _raycast_hit() -> void:
	if not shoot_ray:
		return
	shoot_ray.force_raycast_update()
	if not shoot_ray.is_colliding():
		return
	var collider := shoot_ray.get_collider()
	var point := shoot_ray.get_collision_point()
	_spawn_impact(point)
	if collider and collider.has_method("take_damage"):
		collider.take_damage(damage, global_position)

func _spawn_impact(point: Vector3) -> void:
	var mesh := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.07
	sphere.height = 0.14
	mesh.mesh = sphere
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.5, 0.1)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.35, 0.0)
	mat.emission_energy_multiplier = 2.0
	mesh.material_override = mat
	var root := get_tree().current_scene
	if root:
		root.add_child(mesh)
		mesh.global_position = point
		get_tree().create_timer(0.18).timeout.connect(mesh.queue_free)

func _play_muzzle_flash() -> void:
	if not muzzle:
		return
	var flash := OmniLight3D.new()
	flash.light_color = Color(1.0, 0.85, 0.4)
	flash.light_energy = 4.0
	flash.omni_range = 2.8
	muzzle.add_child(flash)
	get_tree().create_timer(0.05).timeout.connect(flash.queue_free)

func take_damage(amount: int, _from: Vector3 = Vector3.ZERO) -> void:
	if is_dead:
		return
	health = max(0, health - amount)
	emit_signal("health_changed", health, max_health)
	if health <= 0:
		is_dead = true
		emit_signal("died")

func set_mobile_move(v: Vector2) -> void:
	mobile_move = v.limit_length(1.0)

func set_mobile_look(rel: Vector2) -> void:
	mobile_look += rel

func set_mobile_fire(pressed: bool) -> void:
	mobile_fire_pressed = pressed

func set_mobile_jump() -> void:
	mobile_jump_pressed = true

func set_mobile_sprint(pressed: bool) -> void:
	mobile_sprint_pressed = pressed

func reload() -> void:
	if is_reloading or ammo >= max_ammo or is_dead:
		return
	is_reloading = true
	can_fire = false
	get_tree().create_timer(reload_time).timeout.connect(func():
		ammo = max_ammo
		is_reloading = false
		can_fire = true
		emit_signal("ammo_changed", ammo, max_ammo)
	)

func heal(amount: int) -> void:
	if is_dead:
		return
	health = mini(max_health, health + amount)
	emit_signal("health_changed", health, max_health)

func respawn(pos: Vector3) -> void:
	is_dead = false
	health = max_health
	ammo = max_ammo
	global_position = pos
	velocity = Vector3.ZERO
	emit_signal("health_changed", health, max_health)
	emit_signal("ammo_changed", ammo, max_ammo)
