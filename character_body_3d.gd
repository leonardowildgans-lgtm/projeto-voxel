extends CharacterBody3D
@onready var collision_shape_3d: CollisionShape3D = $CollisionShape3D
@export var sensibilidade_mouse_cam = 0.008
@onready var camera_3d: Camera3D = $Camera3D
var flying : bool = false
const SPEED = 6.0
const JUMP_VELOCITY = 7.5

func _ready() -> void:
	
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		rotate_y(-event.screen_relative.x*sensibilidade_mouse_cam)
		camera_3d.rotate_x(-event.screen_relative.y*sensibilidade_mouse_cam)
		camera_3d.rotation.x = clamp(camera_3d.rotation.x,deg_to_rad(-89),deg_to_rad(89))
	if event.is_action_pressed("ui_cancel"):
		get_tree().quit()
func _physics_process(delta: float) -> void:
	# Add the gravity.
	if not is_on_floor():
		if flying:
			velocity = Vector3.ZERO
			if Input.is_action_pressed("ui_accept"):
				velocity.y = 3*SPEED
			elif Input.is_action_pressed("fly_descer"):
				velocity.y = -3*SPEED
		else:
			velocity += get_gravity() * delta

	if Input.is_action_just_pressed("fly"):
		flying = !flying
		collision_shape_3d.disabled = !collision_shape_3d.disabled
	if Input.is_action_just_pressed("ui_accept") and is_on_floor():
		velocity.y = JUMP_VELOCITY

	# Get the input direction and handle the movement/deceleration.
	# As good practice, you should replace UI actions with custom gameplay actions.
	var input_dir := Input.get_vector("esquerda", "direita", "frente", "trás")
	var direction := (transform.basis * Vector3(input_dir.x, 0, input_dir.y)).normalized()
	if direction:
		if flying:
			velocity.x = direction.x * SPEED * 3
			velocity.z = direction.z * SPEED * 3
		else:
			velocity.x = direction.x * SPEED
			velocity.z = direction.z * SPEED
	else:
		velocity.x = move_toward(velocity.x, 0, SPEED)
		velocity.z = move_toward(velocity.z, 0, SPEED)

	move_and_slide()
