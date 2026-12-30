extends CharacterBody3D
## FPS player with keyboard/mouse + mobile virtual controls.
## Shooting via raycast, camera shake on fire.

@export var speed: float = 7.0
@export var sprint_multiplier: float = 1.45
@export var jump_velocity: float = 6.5
@export var mouse_sensitivity: float = 0.0022
@export var touch_look_sensitivity: float = 0.004
@export var health: int = 100
@export var max_health: int = 100
@export var fire_cooldown: float = 0.18
@export var damage: int = 25
@export var max_ammo: int = 30

signal health_changed(current: int, maximum: int)
signal ammo_changed(current: int, maximum: int)
signal died

@onready var camera: Camera3D = $Camera3D
@onready var muzzle: Marker3D = $Camera3D/Muzzle
@onready var shoot_ray: RayCast3D = $Camera3D/ShootRay

var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var yaw: float = 0.0
var pitch: float = 0.0
var can_fire: bool = true
var ammo: int = 30
var is_dead: bool = false
var shake_time: float = 0.0

var mobile_move: Vector2 = Vector2.ZERO
var mobile_look: Vector2 = Vector2.ZERO
var mobile_fire_pressed: bool = false

func _ready() -> void:
	collision_layer = 2
	collision_mask = 1 | 4
	if shoot_ray:
		shoot_ray.enabled = true
		shoot_ray.target_position = Vector3(0, 0, -120)
	emit_signal("health_changed", health, max_health)
	emit_signal("ammo_changed", ammo, max_ammo)
	if DisplayServer.is_touchscreen_available():
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _unhandled_input(event: InputEvent) -> void:
	if is_dead:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_apply_look(-event.relative.x * mouse_sensitivity, -event.relative.y * mouse_sensitivity)
	if event.is_action_pressed("ui_cancel"):
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		else:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if event.is_action_pressed("fire"):
		try_fire()
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			try_fire()

func _apply_look(dyaw: float, dpitch: float) -> void:
	yaw += dyaw
	pitch = clamp(pitch + dpitch, -1.35, 1.35)
	rotation.y = yaw
	if camera:
		camera.rotation.x = pitch

func _physics_process(delta: float) -> void:
	if is_dead:
		return
	if mobile_look.length_squared() > 0.0001:
		_apply_look(mobile_look.x * touch_look_sensitivity, mobile_look.y * touch_look_sensitivity)
		mobile_look = Vector2.ZERO
	if not is_on_floor():
		velocity.y -= gravity * delta
	if Input.is_action_just_pressed("jump") and is_on_floor():
		velocity.y = jump_velocity
	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	if mobile_move.length_squared() > 0.01:
		input_dir = mobile_move
	var sprinting := Input.is_key_pressed(KEY_SHIFT)
	var current_speed := speed * (sprint_multiplier if sprinting else 1.0)
	var direction := (transform.basis * Vector3(input_dir.x, 0.0, input_dir.y)).normalized()
	if direction:
		velocity.x = direction.x * current_speed
		velocity.z = direction.z * current_speed
	else:
		velocity.x = move_toward(velocity.x, 0.0, current_speed)
		velocity.z = move_toward(velocity.z, 0.0, current_speed)
	move_and_slide()
	if mobile_fire_pressed:
		try_fire()
	if camera:
		if shake_time > 0.0:
			shake_time -= delta
			camera.position = Vector3(randf_range(-0.04, 0.04) * shake_time, 1.6 + randf_range(-0.03, 0.03) * shake_time, 0)
		else:
			camera.position = Vector3(0, 1.6, 0)

func try_fire() -> void:
	if not can_fire or is_dead or ammo <= 0:
		return
	can_fire = false
	ammo -= 1
	emit_signal("ammo_changed", ammo, max_ammo)
	shake_time = 0.12
	_play_muzzle_flash()
	_raycast_hit()
	get_tree().create_timer(fire_cooldown).timeout.connect(func(): can_fire = true)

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
	sphere.radius = 0.08
	sphere.height = 0.16
	mesh.mesh = sphere
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.55, 0.1)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.4, 0.0)
	mat.emission_energy_multiplier = 2.5
	mesh.material_override = mat
	get_tree().current_scene.add_child(mesh)
	mesh.global_position = point
	get_tree().create_timer(0.2).timeout.connect(mesh.queue_free)

func _play_muzzle_flash() -> void:
	if not muzzle:
		return
	var flash := OmniLight3D.new()
	flash.light_color = Color(1.0, 0.85, 0.4)
	flash.light_energy = 5.0
	flash.omni_range = 3.5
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

func reload() -> void:
	ammo = max_ammo
	emit_signal("ammo_changed", ammo, max_ammo)
