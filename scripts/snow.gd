extends GPUParticles3D
## Light snow particles for atmosphere (mobile-safe counts).

func _ready() -> void:
	amount = 900
	lifetime = 6.0
	preprocess = 2.0
	randomness = 0.6
	visibility_aabb = AABB(Vector3(-100, -5, -100), Vector3(200, 50, 200))
	var mat := ParticleProcessMaterial.new()
	mat.direction = Vector3(0.15, -1, 0.05)
	mat.spread = 12.0
	mat.initial_velocity_min = 1.5
	mat.initial_velocity_max = 3.5
	mat.gravity = Vector3(0, -0.4, 0)
	mat.scale_min = 0.04
	mat.scale_max = 0.1
	mat.color = Color(0.95, 0.97, 1.0, 0.75)
	process_material = mat
	var mesh := SphereMesh.new()
	mesh.radius = 0.05
	mesh.height = 0.1
	mesh.radial_segments = 4
	mesh.rings = 2
	draw_pass_1 = mesh
	emitting = true
