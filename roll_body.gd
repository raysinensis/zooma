extends CharacterBody2D
signal arrived

@export var speed = 0
@export var target_position : Vector2=Vector2.ZERO

func _physics_process(delta: float) -> void:
	var direction: Vector2 = global_position.move_toward(target_position, speed*delta)
	if global_position == target_position:
		arrived.emit()
	#move_and_slide()
