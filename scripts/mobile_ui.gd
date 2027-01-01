extends CanvasLayer
## Virtual joystick, look pad, fire/jump/sprint/reload — zones do NOT overlap.

@onready var move_base: Control = $MoveBase
@onready var move_knob: Control = $MoveBase/Knob
@onready var look_zone: Control = $LookZone
@onready var fire_btn: Button = $FireButton
@onready var jump_btn: Button = $JumpButton
@onready var sprint_btn: Button = $SprintButton
@onready var reload_btn: Button = $ReloadButton
@onready var health_bar: ProgressBar = $HUD/HealthBar
@onready var health_label: Label = $HUD/HealthLabel
@onready var ammo_label: Label = $HUD/AmmoLabel
@onready var zone_label: Label = $HUD/ZoneLabel
@onready var status_label: Label = $HUD/StatusLabel

var player: Node = null
var move_touch_id: int = -1
var look_touch_id: int = -1
var knob_radius: float = 58.0
var deadzone: float = 0.12

func _ready() -> void:
	layer = 20
	var is_mobile := DisplayServer.is_touchscreen_available() or OS.has_feature("mobile") or OS.has_feature("android") or OS.get_environment("FORCE_MOBILE_UI") == "1"
	visible = true
	move_base.visible = is_mobile
	look_zone.visible = is_mobile
	fire_btn.visible = is_mobile
	jump_btn.visible = is_mobile
	sprint_btn.visible = is_mobile
	reload_btn.visible = is_mobile

	# Critical: look zone must IGNORE mouse so buttons receive presses
	look_zone.mouse_filter = Control.MOUSE_FILTER_IGNORE
	move_base.mouse_filter = Control.MOUSE_FILTER_STOP

	fire_btn.button_down.connect(func(): _set_fire(true))
	fire_btn.button_up.connect(func(): _set_fire(false))
	jump_btn.pressed.connect(_on_jump)
	sprint_btn.button_down.connect(func(): _set_sprint(true))
	sprint_btn.button_up.connect(func(): _set_sprint(false))
	reload_btn.pressed.connect(_on_reload)

	await get_tree().process_frame
	_bind_player()

func _bind_player() -> void:
	player = get_tree().get_first_node_in_group("player")
	if not player:
		return
	if player.has_signal("health_changed"):
		player.health_changed.connect(_on_health)
	if player.has_signal("ammo_changed"):
		player.ammo_changed.connect(_on_ammo)
	if player.has_signal("died"):
		player.died.connect(func(): status_label.text = "KIA — Respawn...")
	_on_health(player.health, player.max_health)
	_on_ammo(player.ammo, player.max_ammo)

func _on_health(cur: int, mx: int) -> void:
	if health_label:
		health_label.text = "%d" % cur
	if health_bar:
		health_bar.max_value = mx
		health_bar.value = cur

func _on_ammo(cur: int, mx: int) -> void:
	if ammo_label:
		ammo_label.text = "%d / %d" % [cur, mx]

func set_zone_text(t: String) -> void:
	if zone_label:
		zone_label.text = t

func set_status(t: String) -> void:
	if status_label:
		status_label.text = t

func _set_fire(pressed: bool) -> void:
	if player and player.has_method("set_mobile_fire"):
		player.set_mobile_fire(pressed)

func _set_sprint(pressed: bool) -> void:
	if player and player.has_method("set_mobile_sprint"):
		player.set_mobile_sprint(pressed)

func _on_jump() -> void:
	if player and player.has_method("set_mobile_jump"):
		player.set_mobile_jump()

func _on_reload() -> void:
	if player and player.has_method("reload"):
		player.reload()

func _input(event: InputEvent) -> void:
	if not move_base.visible:
		return
	if event is InputEventScreenTouch:
		_handle_touch(event)
	elif event is InputEventScreenDrag:
		_handle_drag(event)

func _handle_touch(event: InputEventScreenTouch) -> void:
	var pos: Vector2 = event.position
	if event.pressed:
		# Never claim touches that land on action buttons
		if _point_on_button(pos):
			return
		if move_base.get_global_rect().has_point(pos) and move_touch_id < 0:
			move_touch_id = event.index
			_update_move(pos)
			get_viewport().set_input_as_handled()
		elif _in_look_area(pos) and look_touch_id < 0:
			look_touch_id = event.index
			get_viewport().set_input_as_handled()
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
		get_viewport().set_input_as_handled()
	elif event.index == look_touch_id:
		if player and player.has_method("set_mobile_look"):
			# Invert Y so drag-up looks up
			player.set_mobile_look(Vector2(-event.relative.x, -event.relative.y))
		get_viewport().set_input_as_handled()

func _in_look_area(pos: Vector2) -> bool:
	# Right half of screen, but exclude bottom-right button cluster
	var vp := get_viewport().get_visible_rect().size
	if pos.x < vp.x * 0.48:
		return false
	if pos.y > vp.y * 0.55 and pos.x > vp.x * 0.62:
		return false  # button cluster
	return true

func _point_on_button(pos: Vector2) -> bool:
	for b in [fire_btn, jump_btn, sprint_btn, reload_btn]:
		if b and b.visible and b.get_global_rect().has_point(pos):
			return true
	return false

func _update_move(pos: Vector2) -> void:
	var center := move_base.global_position + move_base.size * 0.5
	var delta := pos - center
	if delta.length() > knob_radius:
		delta = delta.normalized() * knob_radius
	move_knob.position = (move_base.size - move_knob.size) * 0.5 + delta
	var v := delta / knob_radius
	if v.length() < deadzone:
		v = Vector2.ZERO
	else:
		# Rescale after deadzone
		v = v.normalized() * inverse_lerp(deadzone, 1.0, v.length())
	# Screen +Y down → game -Z forward uses inverted Y
	if player and player.has_method("set_mobile_move"):
		player.set_mobile_move(Vector2(v.x, -v.y))
