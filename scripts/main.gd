extends Node3D
## Main battlefield — fullscreen, quality, zone shrink, win/lose.

@onready var player: CharacterBody3D = $Player
@onready var world_env: WorldEnvironment = $WorldEnvironment
@onready var mobile_ui: CanvasLayer = $MobileUI
@onready var zone_mesh: MeshInstance3D = $Zone/ZoneRing

var zone_radius: float = 90.0
var zone_damage_timer: float = 0.0
var match_time: float = 0.0
var enemies_alive: int = 0
var match_over: bool = false
var quality: String = "medium"

func _ready() -> void:
	print("SHADOW STRIKE 3D — Godot 4.3 mobile tactical")
	_force_fullscreen()
	_configure_environment()
	_apply_quality("medium")
	if player:
		player.add_to_group("player")
		if player.has_signal("died"):
			player.died.connect(_on_player_died)
	_count_enemies()

func _force_fullscreen() -> void:
	# Landscape + immersive sticky (hides nav/status bars on Android)
	DisplayServer.screen_set_orientation(DisplayServer.SCREEN_LANDSCAPE)
	if OS.has_feature("android") or OS.has_feature("mobile"):
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		# Sticky immersive where supported
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
	get_tree().root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND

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
	quality = q
	var light := get_node_or_null("DirectionalLight3D") as DirectionalLight3D
	match q:
		"low":
			if light:
				light.shadow_enabled = false
			if world_env and world_env.environment:
				world_env.environment.ssao_enabled = false
				world_env.environment.glow_enabled = false
				world_env.environment.fog_density = 0.001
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

func _count_enemies() -> void:
	enemies_alive = 0
	for n in get_tree().get_nodes_in_group("enemies"):
		enemies_alive += 1
	# Soldiers may not be in group yet — count Soldiers children
	var soldiers := get_node_or_null("Soldiers")
	if soldiers:
		enemies_alive = soldiers.get_child_count()

func _process(delta: float) -> void:
	if match_over:
		return
	match_time += delta
	# Shrink zone every 40s
	zone_radius = maxf(18.0, 90.0 - match_time * 0.35)
	if zone_mesh and zone_mesh.mesh is TorusMesh:
		var t := zone_mesh.mesh as TorusMesh
		t.outer_radius = zone_radius
		t.inner_radius = zone_radius - 1.5
	elif zone_mesh:
		zone_mesh.scale = Vector3(zone_radius / 90.0, 1.0, zone_radius / 90.0)

	if mobile_ui and mobile_ui.has_method("set_zone_text"):
		mobile_ui.set_zone_text("ZONE R %.0fm" % zone_radius)

	# Outside zone damage
	if player and is_instance_valid(player) and not player.is_dead:
		var flat := Vector3(player.global_position.x, 0.0, player.global_position.z)
		if flat.length() > zone_radius:
			zone_damage_timer += delta
			if zone_damage_timer >= 1.0:
				zone_damage_timer = 0.0
				if player.has_method("take_damage"):
					player.take_damage(5)
		else:
			zone_damage_timer = 0.0

	# Win check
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
	# Auto respawn after short delay (arena mode)
	await get_tree().create_timer(2.0).timeout
	if player and player.has_method("respawn"):
		player.respawn(Vector3(0, 2, 14))
		if mobile_ui and mobile_ui.has_method("set_status"):
			mobile_ui.set_status("Respawned — stay in zone")

func _end_match(victory: bool) -> void:
	match_over = true
	if mobile_ui and mobile_ui.has_method("set_status"):
		mobile_ui.set_status("VICTORY" if victory else "DEFEAT")
