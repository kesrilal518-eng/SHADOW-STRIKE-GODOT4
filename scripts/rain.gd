extends GPUParticles3D
## Simple rain particle system over the battlefield.

func _ready() -> void:
	amount = 2000
	lifetime = 1.8
	preprocess = 1.0
	explosiveness = 0.0
	randomness = 0.4
	visibility_aabb = AABB(Vector3(-80, -5, -80), Vector3(160, 40, 160))
	var mat := ParticleProcessMaterial.new()
	mat.direction = Vector3(0.05, -1, 0.02)
	mat.spread = 4.0
	mat.initial_velocity_min = 12.0
	mat.initial_velocity_max = 18.0
	mat.gravity = Vector3(0, -2, 0)
	mat.scale_min = 0.02
	mat.scale_max = 0.06
	mat.color = Color(0.7, 0.75, 0.85, 0.55)
	process_material = mat
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.02, 0.25, 0.02)
	draw_pass_1 = mesh
	emitting = true
