extends Node3D
## Battlefield — performance first for Redmi Note 11T 5G.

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
	print("SHADOW STRIKE 3D — optimized")
	Engine.max_fps = 60
	_force_fullscreen()
	_configure_environment()
	_apply_quality("low")  # default low for smooth phone play
	_add_mesh_collisions($Buildings)
	_add_mesh_collisions($Vehicles)
	_spawn_nature_light()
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
			var has_body := false
			for c in mi.get_children():
				if c is StaticBody3D:
					c.collision_layer = 1
					has_body = true
			if has_body:
				continue
			mi.create_convex_collision(false, false)
			for c in mi.get_children():
				if c is StaticBody3D:
					c.collision_layer = 1
					c.collision_mask = 0

func _spawn_nature_light() -> void:
	# Fewer props = less lag
	var nature := Node3D.new()
	nature.name = "Nature"
	add_child(nature)
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	var rock_mat := StandardMaterial3D.new()
	rock_mat.albedo_color = Color(0.7, 0.72, 0.76)
	rock_mat.roughness = 0.95
	for i in 12:
		var rock := MeshInstance3D.new()
		var mesh := SphereMesh.new()
		mesh.radius = rng.randf_range(0.7, 1.6)
		mesh.height = mesh.radius * 1.3
		mesh.radial_segments = 6
		mesh.rings = 4
		rock.mesh = mesh
		rock.material_override = rock_mat
		var x := rng.randf_range(-70, 70)
		var z := rng.randf_range(-70, 70)
		if abs(x) < 10 and abs(z - 14) < 10:
			continue
		rock.position = Vector3(x, mesh.height * 0.3, z)
		nature.add_child(rock)
		rock.create_convex_collision(false, false)
	var trunk_mat := StandardMaterial3D.new()
	trunk_mat.albedo_color = Color(0.35, 0.22, 0.12)
	var leaf_mat := StandardMaterial3D.new()
	leaf_mat.albedo_color = Color(0.18, 0.32, 0.22)
	for i in 18:
		var tree := Node3D.new()
		var x := rng.randf_range(-80, 80)
		var z := rng.randf_range(-80, 80)
		if abs(x) < 14 and abs(z - 14) < 14:
			continue
		tree.position = Vector3(x, 0, z)
		var trunk := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.1
		cyl.bottom_radius = 0.18
		cyl.height = 2.8
		cyl.radial_segments = 6
		trunk.mesh = cyl
		trunk.material_override = trunk_mat
		trunk.position.y = 1.4
		tree.add_child(trunk)
		var leaves := MeshInstance3D.new()
		var cone := CylinderMesh.new()
		cone.top_radius = 0.01
		cone.bottom_radius = 1.4
		cone.height = 4.0
		cone.radial_segments = 6
		leaves.mesh = cone
		leaves.material_override = leaf_mat
		leaves.position.y = 3.8
		tree.add_child(leaves)
		nature.add_child(tree)
		var body := StaticBody3D.new()
		body.collision_layer = 1
		var shape := CollisionShape3D.new()
		var cap := CapsuleShape3D.new()
		cap.radius = 0.22
		cap.height = 2.8
		shape.shape = cap
		shape.position.y = 1.4
		body.add_child(shape)
		tree.add_child(body)

func _configure_environment() -> void:
	if not world_env or not world_env.environment:
		return
	var env: Environment = world_env.environment
	if sun:
		sun.light_color = Color(1.0, 0.78, 0.5)
		sun.light_energy = 1.2
		sun.shadow_enabled = false
	env.fog_enabled = true
	env.fog_light_color = Color(0.8, 0.7, 0.55)
	env.fog_density = 0.0025
	env.volumetric_fog_enabled = false
	env.glow_enabled = false
	env.ssao_enabled = false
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
			env.ambient_light_energy = 0.4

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
			env.glow_enabled = true
			env.fog_density = 0.0028
		"high":
			if sun:
				sun.shadow_enabled = true
			env.glow_enabled = true
			env.volumetric_fog_enabled = true

func _process(delta: float) -> void:
	if match_over:
		return
	match_time += delta
	zone_radius = maxf(22.0, 95.0 - match_time * 0.28)
	if zone_mesh:
		zone_mesh.scale = Vector3(zone_radius / 95.0, 1.0, zone_radius / 95.0)
	if mobile_ui and mobile_ui.has_method("set_zone_text"):
		mobile_ui.set_zone_text("ZONE %.0fm" % zone_radius)
	if player and is_instance_valid(player) and ("is_dead" in player) and not player.is_dead:
		var flat := Vector3(player.global_position.x, 0.0, player.global_position.z)
		if flat.length() > zone_radius:
			zone_damage_timer += delta
			if zone_damage_timer >= 1.2:
				zone_damage_timer = 0.0
				if player.has_method("take_damage"):
					player.take_damage(3)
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
