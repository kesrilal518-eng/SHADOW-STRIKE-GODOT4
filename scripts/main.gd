extends Node3D
## Main battlefield controller.

@onready var player: CharacterBody3D = $Player
@onready var world_env: WorldEnvironment = $WorldEnvironment

func _ready() -> void:
	print("SHADOW STRIKE 3D — Godot 4.3")
	print("GLB assets instanced in scene. Rain, AI, shooting active.")
	if player:
		player.add_to_group("player")
	_configure_environment()

func _configure_environment() -> void:
	if not world_env or not world_env.environment:
		return
	var env: Environment = world_env.environment
	env.fog_enabled = true
	env.fog_density = 0.002
	env.glow_enabled = true
	env.glow_intensity = 0.4
	env.ssao_enabled = true
	# Try load HDRI if present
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
			env.ambient_light_energy = 0.55
			print("HDRI environment applied.")
	else:
		print("HDRI not found — using default ambient. Run tools/fetch_assets.sh")

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and OS.has_feature("editor"):
		pass  # let player script handle mouse capture
