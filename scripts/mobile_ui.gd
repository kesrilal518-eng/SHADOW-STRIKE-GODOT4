extends CanvasLayer
## Mobile controls — FIRE handled by raw touch (Android multi-touch safe).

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
var fire_touch_id: int = -1
var knob_radius: float = 58.0
var deadzone: float = 0.12

func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Always show on Android / touch devices
	var is_mobile := true
	if not (DisplayServer.is_touchscreen_available() or OS.has_feature("mobile") or OS.has_feature("android") or OS.get_environment("FORCE_MOBILE_UI") == "1"):
		is_mobile = DisplayServer.is_touchscreen_available()
	# Force visible controls on Android builds
	if OS.has_feature("android") or OS.has_feature("mobile"):
		is_mobile = true

	visible = true
	move_base.visible = is_mobile
	look_zone.visible = is_mobile
	fire_btn.visible = is_mobile
	jump_btn.visible = is_mobile
	sprint_btn.visible = is_mobile
	reload_btn.visible = is_mobile

	look_zone.mouse_filter = Control.MOUSE_FILTER_IGNORE
	move_base.mouse_filter = Control.MOUSE_FILTER_STOP
	fire_btn.mouse_filter = Control.MOUSE_FILTER_STOP
	jump_btn.mouse_filter = Control.MOUSE_FILTER_STOP
	sprint_btn.mouse_filter = Control.MOUSE_FILTER_STOP
	reload_btn.mouse_filter = Control.MOUSE_FILTER_STOP

	# Backup signals (desktop / some devices)
	fire_btn.button_down.connect(func(): _set_fire(true))
	fire_btn.button_up.connect(func(): _set_fire(false))
	jump_btn.pressed.connect(_on_jump)
	sprint_btn.button_down.connect(func(): _set_sprint(true))
	sprint_btn.button_up.connect(func(): _set_sprint(false))
	reload_btn.pressed.connect(_on_reload)

	# Also gui_input for fire (more reliable than only button_down on some Android)
	fire_btn.gui_input.connect(_on_fire_gui)

	await get_tree().process_frame
	_bind_player()
	# Retry bind if player spawns late
	get_tree().create_timer(0.5).timeout.connect(_bind_player)

func _on_fire_gui(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			fire_touch_id = event.index
			_set_fire(true)
			if player and player.has_method("try_fire"):
				player.try_fire()
		elif event.index == fire_touch_id:
			fire_touch_id = -1
			_set_fire(false)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_set_fire(event.pressed)
		if event.pressed and player and player.has_method("try_fire"):
			player.try_fire()

func _bind_player() -> void:
	player = get_tree().get_first_node_in_group("player")
	if not player:
		return
	if player.has_signal("health_changed") and not player.health_changed.is_connected(_on_health):
		player.health_changed.connect(_on_health)
	if player.has_signal("ammo_changed") and not player.ammo_changed.is_connected(_on_ammo):
		player.ammo_changed.connect(_on_ammo)
	if player.has_signal("died"):
		if not player.died.is_connected(_on_died):
			player.died.connect(_on_died)
	_on_health(player.health, player.max_health)
	_on_ammo(player.ammo, player.max_ammo)

func _on_died() -> void:
	if status_label:
		status_label.text = "KIA — Respawn..."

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
	if event is InputEventScreenTouch:
		_handle_touch(event)
	elif event is InputEventScreenDrag:
		_handle_drag(event)

func _handle_touch(event: InputEventScreenTouch) -> void:
	var pos: Vector2 = event.position
	if event.pressed:
		# FIRE first — raw rect test (most reliable on Android)
		if fire_btn.visible and fire_btn.get_global_rect().has_point(pos) and fire_touch_id < 0:
			fire_touch_id = event.index
			_set_fire(true)
			if player and player.has_method("try_fire"):
				player.try_fire()
			get_viewport().set_input_as_handled()
			return
		if jump_btn.visible and jump_btn.get_global_rect().has_point(pos):
			_on_jump()
			get_viewport().set_input_as_handled()
			return
		if reload_btn.visible and reload_btn.get_global_rect().has_point(pos):
			_on_reload()
			get_viewport().set_input_as_handled()
			return
		if sprint_btn.visible and sprint_btn.get_global_rect().has_point(pos):
			_set_sprint(true)
			get_viewport().set_input_as_handled()
			return
		if move_base.visible and move_base.get_global_rect().has_point(pos) and move_touch_id < 0:
			move_touch_id = event.index
			_update_move(pos)
			get_viewport().set_input_as_handled()
			return
		if _in_look_area(pos) and look_touch_id < 0:
			look_touch_id = event.index
			get_viewport().set_input_as_handled()
	else:
		if event.index == fire_touch_id:
			fire_touch_id = -1
			_set_fire(false)
		if event.index == move_touch_id:
			move_touch_id = -1
			if player and player.has_method("set_mobile_move"):
				player.set_mobile_move(Vector2.ZERO)
			move_knob.position = (move_base.size - move_knob.size) * 0.5
		if event.index == look_touch_id:
			look_touch_id = -1
		# Sprint release if finger up anywhere on sprint was tracked via button only
		if sprint_btn.visible:
			_set_sprint(false)

func _handle_drag(event: InputEventScreenDrag) -> void:
	if event.index == fire_touch_id:
		return  # keep firing while held
	if event.index == move_touch_id:
		_update_move(event.position)
		get_viewport().set_input_as_handled()
	elif event.index == look_touch_id:
		if player and player.has_method("set_mobile_look"):
			player.set_mobile_look(Vector2(-event.relative.x, -event.relative.y))
		get_viewport().set_input_as_handled()

func _in_look_area(pos: Vector2) -> bool:
	var vp := get_viewport().get_visible_rect().size
	if pos.x < vp.x * 0.45:
		return false
	# Exclude bottom-right controls
	if pos.y > vp.y * 0.52 and pos.x > vp.x * 0.55:
		return false
	return true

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
		v = v.normalized() * inverse_lerp(deadzone, 1.0, v.length())
	if player and player.has_method("set_mobile_move"):
		player.set_mobile_move(Vector2(v.x, -v.y))
