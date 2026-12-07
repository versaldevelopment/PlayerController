# PlayerController v1.0 by swisser
# MIT License

extends CharacterBody3D

## Can we move around?
@export var can_move: bool = true
## Are we affected by gravity?
@export var has_gravity: bool = true
## Can we press to jump?
@export var can_jump: bool = true
## Can we hold to run?
@export var can_sprint: bool = true
## Can we press to enter freefly mode (noclip)?
@export var can_freefly: bool = false

@export_group("Speeds")
## Look around rotation speed.
@export var look_speed: float = 0.002
## Normal speed.
@export var base_speed: float = 7.0
## Speed of jump.
@export var jump_velocity: float = 4.5
## How fast do we run?
@export var sprint_speed: float = 10.0
## How fast do we freefly?
@export var freefly_speed: float = 25.0
## Ground acceleration.
@export var acceleration: float = 35.0
## Ground deceleration.
@export var deceleration: float = 50.0
## Air acceleration and directional control.
@export var air_acceleration: float = 8.0
## How quickly we change direction.
@export var direction_change_speed: float = 100.0

@export_group("Input Actions")
@export var input_left: String = "move_left"
@export var input_right: String = "move_right"
@export var input_forward: String = "move_forward"
@export var input_back: String = "move_back"
@export var input_jump: String = "jump"
@export var input_sprint: String = "sprint"
@export var input_freefly: String = "freefly"

var mouse_captured: bool = false
var look_rotation: Vector2
var move_speed: float = 0.0
var freeflying: bool = false

## IMPORTANT REFERENCES
@onready var head: Node3D = $Head
@onready var collider: CollisionShape3D = $Collider

func _ready() -> void:
	setup_input_mappings()
	check_input_mappings()

	look_rotation.y = rotation.y
	look_rotation.x = head.rotation.x

func _unhandled_input(event: InputEvent) -> void:
	# Mouse capturing
	if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		capture_mouse()
	if Input.is_key_pressed(KEY_ESCAPE):
		release_mouse()
	
	# Look around
	if mouse_captured and event is InputEventMouseMotion:
		rotate_look(event.relative)
	
	# Toggle freefly mode
	if can_freefly and Input.is_action_just_pressed(input_freefly):
		if not freeflying:
			enable_freefly()
		else:
			disable_freefly()

func setup_input_mappings() -> void:
	_create_input_action(input_left, KEY_A)
	_create_input_action(input_right, KEY_D)
	_create_input_action(input_forward, KEY_W)
	_create_input_action(input_back, KEY_S)

	if can_jump:
		_create_input_action(input_jump, KEY_SPACE)

	if can_sprint:
		_create_input_action(input_sprint, KEY_SHIFT)

	if can_freefly:
		_create_input_action(input_freefly, KEY_F)


func _create_input_action(action_name: String, key: Key) -> void:
	if action_name.is_empty():
		return

	if not InputMap.has_action(action_name):
		InputMap.add_action(action_name)

	if InputMap.action_get_events(action_name).is_empty():
		var event := InputEventKey.new()
		event.physical_keycode = key
		InputMap.action_add_event(action_name, event)

func _physics_process(delta: float) -> void:
	# If freeflying, handle freefly and nothing else
	if can_freefly and freeflying:
		var input_dir := Input.get_vector(input_left, input_right, input_forward, input_back)
		var motion := (head.global_basis * Vector3(input_dir.x, 0, input_dir.y)).normalized()
		motion *= freefly_speed * delta
		move_and_collide(motion)
		return
	
	# Apply gravity to velocity
	if has_gravity:
		if not is_on_floor():
			velocity += get_gravity() * delta

	# Apply jumping
	if can_jump:
		if Input.is_action_just_pressed(input_jump) and is_on_floor():
			velocity.y = jump_velocity

	# Modify speed based on sprinting
	if can_sprint and Input.is_action_pressed(input_sprint):
		move_speed = sprint_speed
	else:
		move_speed = base_speed

	# Apply progressive movement
	var input_dir := Input.get_vector(input_left, input_right, input_forward, input_back)
	var horizontal_velocity := Vector3(velocity.x, 0, velocity.z)

	if can_move and input_dir != Vector2.ZERO:
		var move_dir := (transform.basis * Vector3(input_dir.x, 0, input_dir.y)).normalized()
		var target_velocity := move_dir * move_speed

		var current_acceleration := acceleration if is_on_floor() else air_acceleration

		# Detect direction changes
		var is_changing_direction := horizontal_velocity.length() > 0.1 and horizontal_velocity.normalized().dot(move_dir) < 0.0

		if is_changing_direction and is_on_floor():
			current_acceleration = direction_change_speed

		horizontal_velocity = horizontal_velocity.move_toward(
			target_velocity,
			current_acceleration * delta
		)
	else:
		var current_deceleration := deceleration if is_on_floor() else air_acceleration

		horizontal_velocity = horizontal_velocity.move_toward(
			Vector3.ZERO,
			current_deceleration * delta
		)

	velocity.x = horizontal_velocity.x
	velocity.z = horizontal_velocity.z

	# Use velocity to actually move
	move_and_slide()

## Rotate us to look around.
## Base of controller rotates around y (left/right). Head rotates around x (up/down).
## Modifies look_rotation based on rot_input, then resets basis and rotates by look_rotation.
func rotate_look(rot_input: Vector2):
	look_rotation.x -= rot_input.y * look_speed
	look_rotation.x = clamp(look_rotation.x, deg_to_rad(-85), deg_to_rad(85))
	look_rotation.y -= rot_input.x * look_speed
	transform.basis = Basis()
	rotate_y(look_rotation.y)
	head.transform.basis = Basis()
	head.rotate_x(look_rotation.x)


func enable_freefly():
	collider.disabled = true
	freeflying = true
	velocity = Vector3.ZERO

func disable_freefly():
	collider.disabled = false
	freeflying = false


func capture_mouse():
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	mouse_captured = true


func release_mouse():
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	mouse_captured = false


## Checks if some Input Actions haven't been created.
## Disables functionality accordingly.
func check_input_mappings():
	if can_move and not InputMap.has_action(input_left):
		push_error("Movement disabled. No InputAction found for input_left: " + input_left)
		can_move = false
	if can_move and not InputMap.has_action(input_right):
		push_error("Movement disabled. No InputAction found for input_right: " + input_right)
		can_move = false
	if can_move and not InputMap.has_action(input_forward):
		push_error("Movement disabled. No InputAction found for input_forward: " + input_forward)
		can_move = false
	if can_move and not InputMap.has_action(input_back):
		push_error("Movement disabled. No InputAction found for input_back: " + input_back)
		can_move = false
	if can_jump and not InputMap.has_action(input_jump):
		push_error("Jumping disabled. No InputAction found for input_jump: " + input_jump)
		can_jump = false
	if can_sprint and not InputMap.has_action(input_sprint):
		push_error("Sprinting disabled. No InputAction found for input_sprint: " + input_sprint)
		can_sprint = false
	if can_freefly and not InputMap.has_action(input_freefly):
		push_error("Freefly disabled. No InputAction found for input_freefly: " + input_freefly)
		can_freefly = false