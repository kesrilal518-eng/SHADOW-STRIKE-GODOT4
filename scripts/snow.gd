extends GPUParticles3D
## Light snow — reduced for mobile FPS.

func _ready() -> void:
	amount = 350
	lifetime = 5.0
	preprocess = 1.0
	randomness = 0.5
	visibility_aabb = AABB(Vector3(-60, -5, -60), Vector3(120, 40, 120))
	var mat := ParticleProcessMaterial.new()
	mat.direction = Vector3(0.1, -1, 0.05)
	mat.spread = 10.0
	mat.initial_velocity_min = 1.2
	mat.initial_velocity_max = 2.8
	mat.gravity = Vector3(0, -0.3, 0)
	mat.scale_min = 0.04
	mat.scale_max = 0.09
	mat.color = Color(0.95, 0.97, 1.0, 0.7)
	process_material = mat
	var mesh := SphereMesh.new()
	mesh.radius = 0.04
	mesh.height = 0.08
	mesh.radial_segments = 4
	mesh.rings = 2
	draw_pass_1 = mesh
	emitting = true
