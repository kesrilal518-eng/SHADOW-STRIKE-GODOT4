extends CanvasLayer
## On-screen virtual joystick, look pad, and fire button for Android / touch.

@onready var move_base: Control = $MoveBase
@onready var move_knob: Control = $MoveBase/Knob
@onready var look_zone: Control = $LookZone
@onready var fire_btn: Button = $FireButton
@onready var health_label: Label = $HUD/HealthLabel
@onready var ammo_label: Label = $HUD/AmmoLabel
@onready var crosshair: Label = $HUD/Crosshair

var player: Node = null
var move_touch_id: int = -1
var look_touch_id: int = -1
var move_origin: Vector2 = Vector2.ZERO
var knob_radius: float = 55.0

func _ready() -> void:
	visible = DisplayServer.is_touchscreen_available() or OS.has_feature("mobile") or OS.has_feature("android")
	# Also show on desktop for testing if env set
	if OS.get_environment("FORCE_MOBILE_UI") == "1":
		visible = true
	move_base.visible = visible
	look_zone.visible = visible
	fire_btn.visible = visible
	fire_btn.button_down.connect(_on_fire_down)
	fire_btn.button_up.connect(_on_fire_up)
	await get_tree().process_frame
	player = get_tree().get_first_node_in_group("player")
	if player:
		if player.has_signal("health_changed"):
			player.health_changed.connect(_on_health)
		if player.has_signal("ammo_changed"):
			player.ammo_changed.connect(_on_ammo)
		_on_health(player.health, player.max_health)
		_on_ammo(player.ammo, player.max_ammo)

func _on_health(cur: int, mx: int) -> void:
	if health_label:
		health_label.text = "HP %d/%d" % [cur, mx]

func _on_ammo(cur: int, mx: int) -> void:
	if ammo_label:
		ammo_label.text = "AMMO %d/%d" % [cur, mx]

func _on_fire_down() -> void:
	if player and player.has_method("set_mobile_fire"):
		player.set_mobile_fire(true)

func _on_fire_up() -> void:
	if player and player.has_method("set_mobile_fire"):
		player.set_mobile_fire(false)

func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventScreenTouch:
		_handle_touch(event)
	elif event is InputEventScreenDrag:
		_handle_drag(event)

func _handle_touch(event: InputEventScreenTouch) -> void:
	var pos: Vector2 = event.position
	if event.pressed:
		if move_base.get_global_rect().has_point(pos) and move_touch_id < 0:
			move_touch_id = event.index
			move_origin = move_base.global_position + move_base.size * 0.5
			_update_move(pos)
		elif look_zone.get_global_rect().has_point(pos) and look_touch_id < 0:
			look_touch_id = event.index
	else:
		if event.index == move_touch_id:
			move_touch_id = -1
			if player and player.has_method("set_mobile_move"):
				player.set_mobile_move(Vector2.ZERO)
			move_knob.position = (move_base.size - move_knob.size) * 0.5
		if event.index == look_touch_id:
			look_touch_id = -1

func _handle_drag(event: InputEventScreenDrag) -> void:
	if event.index == move_touch_id:
		_update_move(event.position)
	elif event.index == look_touch_id:
		if player and player.has_method("set_mobile_look"):
			player.set_mobile_look(event.relative)

func _update_move(pos: Vector2) -> void:
	var center := move_base.global_position + move_base.size * 0.5
	var delta := pos - center
	if delta.length() > knob_radius:
		delta = delta.normalized() * knob_radius
	move_knob.position = (move_base.size - move_knob.size) * 0.5 + delta
	var v := delta / knob_radius
	# Godot: +Y is down on screen, but move_forward is -Z, so invert Y
	if player and player.has_method("set_mobile_move"):
		player.set_mobile_move(Vector2(v.x, -v.y))
