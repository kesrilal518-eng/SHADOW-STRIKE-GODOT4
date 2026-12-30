extends CharacterBody3D
## Enemy soldier using real infantry_soldier.glb.
## Patrols, detects player, chases, shoots, plays Idle/Walk/Run animations.

@export var patrol_speed: float = 2.0
@export var chase_speed: float = 4.2
@export var patrol_radius: float = 7.0
@export var detect_range: float = 28.0
@export var attack_range: float = 18.0
@export var health: int = 80
@export var damage: int = 8
@export var fire_rate: float = 1.1

@onready var model_root: Node3D = $ModelRoot
@onready var vision_ray: RayCast3D = $VisionRay

var start_position: Vector3
var angle: float = 0.0
var time_offset: float = 0.0
var anim_player: AnimationPlayer = null
var player: Node3D = null
var state: String = "patrol"  # patrol, chase, attack, dead
var fire_cooldown: float = 0.0
var current_anim: String = ""

func _ready() -> void:
	start_position = global_position
	time_offset = randf() * TAU
	collision_layer = 4
	collision_mask = 1 | 2
	_find_animation_player(model_root)
	_play_anim("Idle")
	# Find player
	await get_tree().process_frame
	player = get_tree().get_first_node_in_group("player")
	if vision_ray:
		vision_ray.enabled = true
		vision_ray.target_position = Vector3(0, 0, -detect_range)

func _find_animation_player(node: Node) -> void:
	if node is AnimationPlayer:
		anim_player = node as AnimationPlayer
		return
	for child in node.get_children():
		_find_animation_player(child)
		if anim_player:
			return

func _play_anim(name: String) -> void:
	if not anim_player or current_anim == name:
		return
	var candidates := [name, name.to_lower(), name.to_upper()]
	# Common aliases
	if name == "Walk":
		candidates.append_array(["walk", "Walking", "Run", "run"])
	elif name == "Idle":
		candidates.append_array(["idle", "Idle", "Stand"])
	elif name == "Run":
		candidates.append_array(["run", "Sprint", "sprint", "Walk"])
	for c in candidates:
		if anim_player.has_animation(c):
			anim_player.play(c)
			current_anim = name
			return
	# Fallback: first available
	var list := anim_player.get_animation_list()
	if list.size() > 0 and current_anim == "":
		anim_player.play(list[0])
		current_anim = list[0]

func _physics_process(delta: float) -> void:
	if state == "dead":
		return
	if not player:
		player = get_tree().get_first_node_in_group("player")
	fire_cooldown = max(0.0, fire_cooldown - delta)

	var dist := 9999.0
	var can_see := false
	if player and is_instance_valid(player):
		dist = global_position.distance_to(player.global_position)
		can_see = _can_see_player()

	if can_see and dist < attack_range:
		state = "attack"
	elif can_see and dist < detect_range:
		state = "chase"
	else:
		state = "patrol"

	match state:
		"patrol":
			_do_patrol(delta)
			_play_anim("Walk")
		"chase":
			_do_chase(delta)
			_play_anim("Run")
		"attack":
			_do_attack(delta)
			_play_anim("Idle")

	if not is_on_floor():
		velocity.y -= 20.0 * delta
	else:
		velocity.y = 0.0
	move_and_slide()

func _can_see_player() -> bool:
	if not player or not is_instance_valid(player):
		return false
	var to_player := player.global_position + Vector3(0, 1.2, 0) - (global_position + Vector3(0, 1.4, 0))
	if to_player.length() > detect_range:
		return false
	# Simple LOS: raycast toward player
	var space := get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(
		global_position + Vector3(0, 1.4, 0),
		player.global_position + Vector3(0, 1.2, 0)
	)
	query.collision_mask = 1  # world only for LOS blockers
	query.exclude = [self]
	var result := space.intersect_ray(query)
	if result.is_empty():
		return true
	# If hit something closer than player, blocked
	var hit_dist: float = global_position.distance_to(result.position)
	return hit_dist >= global_position.distance_to(player.global_position) - 1.5

func _do_patrol(delta: float) -> void:
	angle += delta * 0.32
	var offset := Vector3(sin(angle + time_offset), 0.0, cos(angle + time_offset)) * patrol_radius
	var target := start_position + offset
	var dir := target - global_position
	dir.y = 0
	if dir.length() > 0.4:
		dir = dir.normalized()
		velocity.x = dir.x * patrol_speed
		velocity.z = dir.z * patrol_speed
		look_at(global_position + dir, Vector3.UP)
	else:
		velocity.x = 0
		velocity.z = 0

func _do_chase(_delta: float) -> void:
	if not player:
		return
	var dir := player.global_position - global_position
	dir.y = 0
	if dir.length() > 0.5:
		dir = dir.normalized()
		velocity.x = dir.x * chase_speed
		velocity.z = dir.z * chase_speed
		look_at(global_position + dir, Vector3.UP)
	else:
		velocity.x = 0
		velocity.z = 0

func _do_attack(_delta: float) -> void:
	velocity.x = 0
	velocity.z = 0
	if not player:
		return
	var dir := player.global_position - global_position
	dir.y = 0
	if dir.length() > 0.1:
		look_at(global_position + dir, Vector3.UP)
	if fire_cooldown <= 0.0 and _can_see_player():
		fire_cooldown = fire_rate
		if player.has_method("take_damage"):
			player.take_damage(damage, global_position)

func take_damage(amount: int, _from: Vector3 = Vector3.ZERO) -> void:
	if state == "dead":
		return
	health = max(0, health - amount)
	# Aggro on hit
	if player:
		state = "chase"
	if health <= 0:
		state = "dead"
		velocity = Vector3.ZERO
		_play_anim("Idle")
		collision_layer = 0
		collision_mask = 0
		get_tree().create_timer(2.5).timeout.connect(queue_free)
