extends CharacterBody3D
## First-person mobile FPS player with working fire / look / move.

@export var walk_speed: float = 5.2
@export var sprint_speed: float = 8.0
@export var jump_velocity: float = 6.0
@export var mouse_sensitivity: float = 0.0024
@export var touch_look_sensitivity: float = 0.005
@export var health: int = 100
@export var max_health: int = 100
@export var fire_cooldown: float = 0.15
@export var damage: int = 30
@export var max_ammo: int = 30
@export var reload_time: float = 1.35

signal health_changed(current: int, maximum: int)
signal ammo_changed(current: int, maximum: int)
signal died

@onready var camera: Camera3D = $Camera3D
@onready var muzzle: Marker3D = $Camera3D/Muzzle
@onready var shoot_ray: RayCast3D = $Camera3D/ShootRay
@onready var weapon_mesh: MeshInstance3D = $Camera3D/WeaponView

var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var yaw: float = 0.0
var pitch: float = 0.0
var can_fire: bool = true
var is_reloading: bool = false
var ammo: int = 30
var is_dead: bool = false
var sprinting: bool = false
var is_aiming: bool = false
var foot_timer: float = 0.0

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
		shoot_ray.target_position = Vector3(0, 0, -120)
		shoot_ray.collision_mask = 1 | 4
	if camera:
		camera.current = true
		camera.fov = 75.0
	emit_signal("health_changed", health, max_health)
	emit_signal("ammo_changed", ammo, max_ammo)
	if DisplayServer.is_touchscreen_available() or OS.has_feature("android") or OS.has_feature("mobile"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_apply_look_rot()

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
	pitch = clamp(pitch + dpitch, -1.35, 1.35)
	_apply_look_rot()

func _apply_look_rot() -> void:
	rotation.y = yaw
	if camera:
		camera.rotation.x = pitch

func _physics_process(delta: float) -> void:
	if is_dead:
		return
	if mobile_look.length_squared() > 0.00001:
		_apply_look(mobile_look.x * touch_look_sensitivity, mobile_look.y * touch_look_sensitivity)
		mobile_look = Vector2.ZERO

	if not is_on_floor():
		velocity.y -= gravity * delta

	if (Input.is_action_just_pressed("jump") or mobile_jump_pressed) and is_on_floor():
		velocity.y = jump_velocity
	mobile_jump_pressed = false

	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	if mobile_move.length_squared() > 0.01:
		input_dir = mobile_move

	sprinting = Input.is_action_pressed("sprint") or mobile_sprint_pressed
	var current_speed := sprint_speed if sprinting else walk_speed
	if is_aiming:
		current_speed *= 0.55

	var direction := (transform.basis * Vector3(input_dir.x, 0.0, input_dir.y)).normalized()
	if direction.length_squared() > 0.001:
		velocity.x = direction.x * current_speed
		velocity.z = direction.z * current_speed
		foot_timer -= delta
		if foot_timer <= 0.0 and is_on_floor():
			foot_timer = 0.38 if not sprinting else 0.26
			var fx := get_tree().get_first_node_in_group("audio_fx")
			if fx and fx.has_method("play_footstep"):
				fx.play_footstep()
	else:
		velocity.x = move_toward(velocity.x, 0.0, current_speed * 8.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, current_speed * 8.0 * delta)

	move_and_slide()

	if camera:
		camera.fov = lerpf(camera.fov, 55.0 if is_aiming else 75.0, clamp(10.0 * delta, 0.0, 1.0))
	if weapon_mesh:
		weapon_mesh.position = Vector3(0.22 if not is_aiming else 0.05, -0.18 if not is_aiming else -0.12, -0.45 if not is_aiming else -0.55)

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
	var fx := get_tree().get_first_node_in_group("audio_fx")
	if fx and fx.has_method("play_gunshot"):
		fx.play_gunshot(global_position + Vector3(0, 1.5, 0))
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
	var fx := get_tree().get_first_node_in_group("audio_fx")
	if fx and fx.has_method("play_hit"):
		fx.play_hit(point)
	if collider and collider.has_method("take_damage"):
		collider.take_damage(damage, global_position)
	elif collider and collider.get_parent() and collider.get_parent().has_method("take_damage"):
		collider.get_parent().take_damage(damage, global_position)

func _spawn_impact(point: Vector3) -> void:
	var mesh := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.06
	sphere.height = 0.12
	mesh.mesh = sphere
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.55, 0.15)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.4, 0.05)
	mat.emission_energy_multiplier = 2.2
	mesh.material_override = mat
	var root := get_tree().current_scene
	if root:
		root.add_child(mesh)
		mesh.global_position = point
		get_tree().create_timer(0.15).timeout.connect(mesh.queue_free)

func _play_muzzle_flash() -> void:
	if not muzzle:
		return
	var flash := OmniLight3D.new()
	flash.light_color = Color(1.0, 0.85, 0.45)
	flash.light_energy = 5.0
	flash.omni_range = 3.0
	muzzle.add_child(flash)
	get_tree().create_timer(0.04).timeout.connect(flash.queue_free)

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

func set_aim(pressed: bool) -> void:
	is_aiming = pressed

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

func respawn(pos: Vector3) -> void:
	is_dead = false
	health = max_health
	ammo = max_ammo
	global_position = pos
	velocity = Vector3.ZERO
	emit_signal("health_changed", health, max_health)
	emit_signal("ammo_changed", ammo, max_ammo)
