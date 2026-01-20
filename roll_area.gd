extends Area2D

signal contact(A, B)
signal contact2(A, B)
signal gameover()
signal arrived

@onready var follow = get_parent()
@export var target_progress = 0
@export var original_speed = 0
@export var original_state = "rolling"
@export var state = "rolling" # rolling, stopped, reversing, adjusting
var speed = 80

func _physics_process(delta):
	follow.set_progress(follow.get_progress() + speed * delta)
	if follow.get_progress_ratio() >= 1:
		gameover.emit()
		follow.queue_free()
	if follow.get_progress() >= target_progress and state == "adjusting":
		arrived.emit()

func _on_body_entered(body):
	# launched touching rolling
	if body==self:
		pass
	elif body.get_parent().name.substr(0, 4) != "roll":
		contact.emit(body, self)
	else:
	# rolling touching rolling
		contact2.emit(body.get_parent(), self)

#func _on_area_entered(area):
	# rolling touching rolling
	
func _on_arrived() -> void:
	speed = 0
	target_progress = 0
	state = original_state
	pass # Replace with function body.
