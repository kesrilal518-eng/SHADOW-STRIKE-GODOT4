extends CharacterBody3D
## Enemy AI: patrol, chase, take cover, burst fire (not endless spray).

@export var patrol_speed: float = 1.9
@export var chase_speed: float = 3.4
@export var cover_speed: float = 4.0
@export var patrol_radius: float = 8.0
@export var detect_range: float = 24.0
@export var attack_range: float = 15.0
@export var health: int = 80
@export var damage: int = 2
@export var fire_rate: float = 2.4
@export var burst_size: int = 2
@export var burst_gap: float = 0.35
@export var reload_pause: float = 2.8

@onready var model_root: Node3D = $ModelRoot
@onready var vision_ray: RayCast3D = $VisionRay

var start_position: Vector3
var angle: float = 0.0
var time_offset: float = 0.0
var anim_player: AnimationPlayer = null
var player: Node3D = null
var state: String = "patrol"  # patrol, chase, cover, attack, dead
var fire_cooldown: float = 0.0
var shots_in_burst: int = 0
var current_anim: String = ""
var cover_target: Vector3 = Vector3.ZERO
var hide_timer: float = 0.0
var aggression: float = 0.0

func _ready() -> void:
	add_to_group("enemies")
	start_position = global_position
	time_offset = randf() * TAU
	fire_cooldown = randf() * 1.5
	collision_layer = 4
	collision_mask = 1 | 2
	_find_animation_player(model_root)
	_play_anim("Idle")
	await get_tree().process_frame
	player = get_tree().get_first_node_in_group("player")
	if vision_ray:
		vision_ray.enabled = true

func _find_animation_player(node: Node) -> void:
	if node is AnimationPlayer:
		anim_player = node as AnimationPlayer
		return
	for child in node.get_children():
		_find_animation_player(child)
		if anim_player:
			return

func _play_anim(anim_name: String) -> void:
	if not anim_player or current_anim == anim_name:
		return
	var candidates: Array[String] = [anim_name, anim_name.to_lower()]
	if anim_name == "Walk":
		candidates.append_array(["walk", "Walking", "Run"])
	elif anim_name == "Idle":
		candidates.append_array(["idle", "Idle", "Stand"])
	elif anim_name == "Run":
		candidates.append_array(["run", "Sprint", "Walk"])
	for c in candidates:
		if anim_player.has_animation(c):
			anim_player.play(c)
			current_anim = anim_name
			return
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
	hide_timer = max(0.0, hide_timer - delta)

	var dist := 9999.0
	var can_see := false
	if player and is_instance_valid(player):
		dist = global_position.distance_to(player.global_position)
		can_see = _can_see_player()

	# State machine — prefer cover after shooting, don't stand and spray
	if can_see and dist < attack_range:
		if hide_timer > 0.0:
			state = "cover"
		elif shots_in_burst >= burst_size:
			shots_in_burst = 0
			hide_timer = reload_pause
			_pick_cover()
			state = "cover"
		else:
			state = "attack"
	elif can_see and dist < detect_range:
		if hide_timer > 0.0:
			state = "cover"
		else:
			state = "chase"
	else:
		state = "patrol"
		aggression = max(0.0, aggression - delta * 0.2)

	match state:
		"patrol":
			_do_patrol(delta)
			_play_anim("Walk")
		"chase":
			_do_chase(delta)
			_play_anim("Run")
		"cover":
			_do_cover(delta)
			_play_anim("Run" if velocity.length() > 0.4 else "Idle")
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
	if global_position.distance_to(player.global_position) > detect_range:
		return false
	var space := get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(
		global_position + Vector3(0, 1.4, 0),
		player.global_position + Vector3(0, 1.2, 0)
	)
	query.collision_mask = 1
	query.exclude = [self]
	var result := space.intersect_ray(query)
	if result.is_empty():
		return true
	var hit_dist: float = global_position.distance_to(result.position)
	return hit_dist >= global_position.distance_to(player.global_position) - 1.5

func _pick_cover() -> void:
	# Move sideways / behind relative to player for "hide"
	var away := global_position
	if player and is_instance_valid(player):
		var from_player := global_position - player.global_position
		from_player.y = 0
		if from_player.length() < 0.1:
			from_player = Vector3(1, 0, 0)
		from_player = from_player.normalized()
		var side := Vector3(-from_player.z, 0, from_player.x)
		if randf() > 0.5:
			side = -side
		away = global_position + from_player * randf_range(4.0, 7.0) + side * randf_range(2.0, 5.0)
	else:
		away = start_position + Vector3(randf_range(-6, 6), 0, randf_range(-6, 6))
	cover_target = away

func _do_patrol(delta: float) -> void:
	angle += delta * 0.28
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
	if dir.length() > 3.5:
		dir = dir.normalized()
		velocity.x = dir.x * chase_speed
		velocity.z = dir.z * chase_speed
		look_at(global_position + dir, Vector3.UP)
	else:
		# Stop short — don't glue to player
		velocity.x = 0
		velocity.z = 0
		look_at(global_position + dir, Vector3.UP)

func _do_cover(_delta: float) -> void:
	var dir := cover_target - global_position
	dir.y = 0
	if dir.length() > 0.6:
		dir = dir.normalized()
		velocity.x = dir.x * cover_speed
		velocity.z = dir.z * cover_speed
		look_at(global_position + dir, Vector3.UP)
	else:
		velocity.x = 0
		velocity.z = 0
		# Peek toward player while hiding
		if player and is_instance_valid(player):
			var look_dir := player.global_position - global_position
			look_dir.y = 0
			if look_dir.length() > 0.1:
				look_at(global_position + look_dir, Vector3.UP)

func _do_attack(_delta: float) -> void:
	velocity.x = 0
	velocity.z = 0
	if not player:
		return
	var dir := player.global_position - global_position
	dir.y = 0
	if dir.length() > 0.1:
		look_at(global_position + dir, Vector3.UP)
	# Burst fire only — not continuous
	if fire_cooldown <= 0.0 and _can_see_player() and shots_in_burst < burst_size:
		fire_cooldown = burst_gap
		shots_in_burst += 1
		_muzzle_pop()
		if player.has_method("take_damage"):
			player.take_damage(damage, global_position)
		if shots_in_burst >= burst_size:
			fire_cooldown = fire_rate
			hide_timer = reload_pause
			_pick_cover()

func _muzzle_pop() -> void:
	var flash := OmniLight3D.new()
	flash.light_color = Color(1.0, 0.8, 0.4)
	flash.light_energy = 3.5
	flash.omni_range = 2.5
	flash.position = Vector3(0, 1.3, -0.4)
	add_child(flash)
	get_tree().create_timer(0.05).timeout.connect(flash.queue_free)

func take_damage(amount: int, _from: Vector3 = Vector3.ZERO) -> void:
	if state == "dead":
		return
	health = max(0, health - amount)
	hide_timer = 0.0
	shots_in_burst = 0
	if player:
		state = "chase"
	if health <= 0:
		state = "dead"
		velocity = Vector3.ZERO
		_play_anim("Idle")
		collision_layer = 0
		collision_mask = 0
		get_tree().create_timer(2.0).timeout.connect(queue_free)
