extends Node3D
## Snowy tactical battlefield — golden hour, fog, solid props, zone.

@onready var player: CharacterBody3D = $Player
@onready var world_env: WorldEnvironment = $WorldEnvironment
@onready var mobile_ui: CanvasLayer = $MobileUI
@onready var zone_mesh: MeshInstance3D = $Zone/ZoneRing
@onready var sun: DirectionalLight3D = $DirectionalLight3D

var zone_radius: float = 95.0
var zone_damage_timer: float = 0.0
var match_time: float = 0.0
var match_over: bool = false

func _ready() -> void:
	print("SHADOW STRIKE 3D — snow battlefield")
	_force_fullscreen()
	_configure_environment()
	_apply_quality("medium")
	_add_mesh_collisions($Buildings)
	_add_mesh_collisions($Vehicles)
	_spawn_nature()
	var audio := Node.new()
	audio.set_script(load("res://scripts/audio_fx.gd"))
	audio.name = "AudioFX"
	audio.add_to_group("audio_fx")
	add_child(audio)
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
			for c in mi.get_children():
				if c is StaticBody3D:
					c.collision_layer = 1
					return
			mi.create_convex_collision(false, false)
			for c in mi.get_children():
				if c is StaticBody3D:
					c.collision_layer = 1
					c.collision_mask = 0

func _spawn_nature() -> void:
	var nature := Node3D.new()
	nature.name = "Nature"
	add_child(nature)
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	# Snow rocks
	var rock_mat := StandardMaterial3D.new()
	rock_mat.albedo_color = Color(0.72, 0.74, 0.78)
	rock_mat.roughness = 0.92
	var snow_mat := StandardMaterial3D.new()
	snow_mat.albedo_color = Color(0.92, 0.94, 0.97)
	snow_mat.roughness = 0.85
	for i in 28:
		var rock := MeshInstance3D.new()
		var mesh := SphereMesh.new()
		mesh.radius = rng.randf_range(0.6, 2.2)
		mesh.height = mesh.radius * rng.randf_range(1.1, 1.8)
		rock.mesh = mesh
		rock.material_override = rock_mat if i % 3 else snow_mat
		var x := rng.randf_range(-90, 90)
		var z := rng.randf_range(-90, 90)
		if abs(x) < 8 and abs(z - 14) < 8:
			continue
		rock.position = Vector3(x, mesh.height * 0.35, z)
		rock.scale = Vector3(rng.randf_range(0.8, 1.4), rng.randf_range(0.5, 1.0), rng.randf_range(0.8, 1.4))
		nature.add_child(rock)
		rock.create_convex_collision(false, false)
	# Simple pine trees (trunk + cone) — mobile friendly
	var trunk_mat := StandardMaterial3D.new()
	trunk_mat.albedo_color = Color(0.35, 0.22, 0.12)
	var leaf_mat := StandardMaterial3D.new()
	leaf_mat.albedo_color = Color(0.18, 0.32, 0.22)
	leaf_mat.roughness = 0.95
	for i in 40:
		var tree := Node3D.new()
		var x := rng.randf_range(-95, 95)
		var z := rng.randf_range(-95, 95)
		if abs(x) < 12 and abs(z - 14) < 12:
			continue
		if abs(x + 20) < 15 and abs(z + 28) < 15:
			continue
		tree.position = Vector3(x, 0, z)
		var trunk := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.12
		cyl.bottom_radius = 0.22
		cyl.height = rng.randf_range(2.2, 4.0)
		trunk.mesh = cyl
		trunk.material_override = trunk_mat
		trunk.position.y = cyl.height * 0.5
		tree.add_child(trunk)
		var leaves := MeshInstance3D.new()
		var cone := CylinderMesh.new()
		cone.top_radius = 0.01
		cone.bottom_radius = rng.randf_range(1.2, 2.0)
		cone.height = rng.randf_range(3.5, 6.0)
		leaves.mesh = cone
		leaves.material_override = leaf_mat
		leaves.position.y = cyl.height + cone.height * 0.35
		tree.add_child(leaves)
		nature.add_child(tree)
		# Trunk collision only
		var body := StaticBody3D.new()
		body.collision_layer = 1
		var shape := CollisionShape3D.new()
		var cap := CapsuleShape3D.new()
		cap.radius = 0.25
		cap.height = cyl.height
		shape.shape = cap
		shape.position.y = cyl.height * 0.5
		body.add_child(shape)
		tree.add_child(body)
	# Distant mountain silhouettes
	var mt_mat := StandardMaterial3D.new()
	mt_mat.albedo_color = Color(0.55, 0.58, 0.62)
	mt_mat.roughness = 1.0
	for i in 8:
		var m := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = rng.randf_range(18, 35)
		sm.height = sm.radius * 1.6
		m.mesh = sm
		m.material_override = mt_mat
		var ang := i * TAU / 8.0 + 0.2
		m.position = Vector3(cos(ang) * 140.0, sm.height * 0.25 - 5.0, sin(ang) * 140.0)
		nature.add_child(m)

func _configure_environment() -> void:
	if not world_env or not world_env.environment:
		return
	var env: Environment = world_env.environment
	# Golden hour sun
	if sun:
		sun.light_color = Color(1.0, 0.72, 0.42)
		sun.light_energy = 1.55
		sun.shadow_enabled = true
		sun.shadow_blur = 1.2
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		sun.rotation_degrees = Vector3(-28, -35, 0)
	env.fog_enabled = true
	env.fog_light_color = Color(0.85, 0.7, 0.55)
	env.fog_density = 0.0035
	env.fog_aerial_perspective = 0.35
	env.fog_sky_affect = 0.6
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.018
	env.volumetric_fog_albedo = Color(0.9, 0.82, 0.72)
	env.volumetric_fog_emission = Color(0.35, 0.22, 0.1)
	env.volumetric_fog_emission_energy = 0.15
	env.volumetric_fog_anisotropy = 0.4
	env.volumetric_fog_length = 64.0
	env.glow_enabled = true
	env.glow_intensity = 0.4
	env.glow_bloom = 0.15
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.05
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
			env.ambient_light_energy = 0.45

func _apply_quality(q: String) -> void:
	if not world_env or not world_env.environment:
		return
	var env := world_env.environment
	match q:
		"low":
			if sun:
				sun.shadow_enabled = false
			env.volumetric_fog_enabled = false
			env.glow_enabled = false
			env.fog_density = 0.002
		"medium":
			if sun:
				sun.shadow_enabled = true
			env.volumetric_fog_enabled = true
			env.volumetric_fog_density = 0.014
			env.glow_enabled = true
		"high":
			if sun:
				sun.shadow_enabled = true
			env.volumetric_fog_enabled = true
			env.volumetric_fog_density = 0.02
			env.glow_enabled = true

func _process(delta: float) -> void:
	if match_over:
		return
	match_time += delta
	zone_radius = maxf(20.0, 95.0 - match_time * 0.32)
	if zone_mesh:
		zone_mesh.scale = Vector3(zone_radius / 95.0, 1.0, zone_radius / 95.0)
	if mobile_ui and mobile_ui.has_method("set_zone_text"):
		mobile_ui.set_zone_text("ZONE %.0fm" % zone_radius)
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
			mobile_ui.set_status("Respawned")

func _end_match(victory: bool) -> void:
	match_over = true
	if mobile_ui and mobile_ui.has_method("set_status"):
		mobile_ui.set_status("VICTORY" if victory else "DEFEAT")
