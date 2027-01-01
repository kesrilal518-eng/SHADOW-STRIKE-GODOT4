extends Node3D
## Main battlefield — fullscreen, solid buildings, zone, win/lose.

@onready var player: CharacterBody3D = $Player
@onready var world_env: WorldEnvironment = $WorldEnvironment
@onready var mobile_ui: CanvasLayer = $MobileUI
@onready var zone_mesh: MeshInstance3D = $Zone/ZoneRing

var zone_radius: float = 90.0
var zone_damage_timer: float = 0.0
var match_time: float = 0.0
var match_over: bool = false

func _ready() -> void:
	print("SHADOW STRIKE 3D — mobile tactical")
	_force_fullscreen()
	_configure_environment()
	_apply_quality("medium")
	# Make GLB buildings/vehicles solid (walls you can collide with)
	_add_mesh_collisions($Buildings)
	_add_mesh_collisions($Vehicles)
	if player:
		player.add_to_group("player")
		if player.has_signal("died"):
			player.died.connect(_on_player_died)

func _force_fullscreen() -> void:
	DisplayServer.screen_set_orientation(DisplayServer.SCREEN_LANDSCAPE)
	if OS.has_feature("android") or OS.has_feature("mobile"):
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
	get_tree().root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND

func _add_mesh_collisions(root: Node) -> void:
	if root == null:
		return
	for child in root.get_children():
		_add_mesh_collisions(child)
		if child is MeshInstance3D:
			var mi := child as MeshInstance3D
			if mi.mesh == null:
				continue
			# Skip if already has a StaticBody child
			var has_body := false
			for c in mi.get_children():
				if c is StaticBody3D:
					has_body = true
					break
			if has_body:
				continue
			# Convex is lighter than trimesh for mobile
			mi.create_convex_collision(false, false)
			# Ensure collision on world layer 1
			for c in mi.get_children():
				if c is StaticBody3D:
					c.collision_layer = 1
					c.collision_mask = 0

func _configure_environment() -> void:
	if not world_env or not world_env.environment:
		return
	var env: Environment = world_env.environment
	env.fog_enabled = true
	env.fog_density = 0.0018
	var hdr_path := "res://assets/hdr/grasslands_sunset_2k.hdr"
	if ResourceLoader.exists(hdr_path):
		var tex = load(hdr_path)
		if tex:
			var sky_mat := PanoramaSkyMaterial.new()
			sky_mat.panorama = tex
			var sky := Sky.new()
			sky.sky_material = sky_mat
			env.background_mode = Environment.BG_SKY
			env.sky = sky
			env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
			env.ambient_light_energy = 0.5

func _apply_quality(q: String) -> void:
	var light := get_node_or_null("DirectionalLight3D") as DirectionalLight3D
	match q:
		"low":
			if light:
				light.shadow_enabled = false
			if world_env and world_env.environment:
				world_env.environment.ssao_enabled = false
				world_env.environment.glow_enabled = false
		"medium":
			if light:
				light.shadow_enabled = true
				light.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
			if world_env and world_env.environment:
				world_env.environment.ssao_enabled = false
				world_env.environment.glow_enabled = true
				world_env.environment.glow_intensity = 0.25
		"high":
			if light:
				light.shadow_enabled = true
			if world_env and world_env.environment:
				world_env.environment.ssao_enabled = true
				world_env.environment.glow_enabled = true

func _process(delta: float) -> void:
	if match_over:
		return
	match_time += delta
	zone_radius = maxf(18.0, 90.0 - match_time * 0.35)
	if zone_mesh:
		zone_mesh.scale = Vector3(zone_radius / 90.0, 1.0, zone_radius / 90.0)
	if mobile_ui and mobile_ui.has_method("set_zone_text"):
		mobile_ui.set_zone_text("ZONE R %.0fm" % zone_radius)

	if player and is_instance_valid(player) and ("is_dead" in player) and not player.is_dead:
		var flat := Vector3(player.global_position.x, 0.0, player.global_position.z)
		if flat.length() > zone_radius:
			zone_damage_timer += delta
			if zone_damage_timer >= 1.0:
				zone_damage_timer = 0.0
				if player.has_method("take_damage"):
					player.take_damage(4)
		else:
			zone_damage_timer = 0.0

	var remaining := 0
	var soldiers := get_node_or_null("Soldiers")
	if soldiers:
		for c in soldiers.get_children():
			if is_instance_valid(c) and ("state" in c) and c.state != "dead":
				remaining += 1
	if remaining == 0 and match_time > 3.0:
		_end_match(true)

func _on_player_died() -> void:
	if match_over:
		return
	await get_tree().create_timer(2.0).timeout
	if player and player.has_method("respawn"):
		player.respawn(Vector3(0, 2, 14))
		if mobile_ui and mobile_ui.has_method("set_status"):
			mobile_ui.set_status("Respawned — stay in zone")

func _end_match(victory: bool) -> void:
	match_over = true
	if mobile_ui and mobile_ui.has_method("set_status"):
		mobile_ui.set_status("VICTORY" if victory else "DEFEAT")
