extends Node2D
@onready var character_position = $player_character.get_global_position()
const launched = preload("res://launch_ball.tscn")
const rolled = preload("res://roll_ball.tscn")
const temp = preload("res://temp_body.tscn")
# settings
var default_start_n = 20
var default_roll_speed = 90
var default_integrate_speed = 400
var default_spacing = 63.0
var target_score = 100
var launch_cooldown = 0.3
var launch_speed = 40
var roll_cooldown = 0.3
var roll_speed = default_roll_speed
var clear_cooldown = 0.3
var allowed_wobble = 0.05
# initialize vars
var n = 0
var m = 0
var timedout = false
var cs_kill = []
var cs_resume = []
var cs_lead = []
var cs_ord = [] # tracked ball order
var ps = [] # list progress
var cs = [] # list color
var ns = [] # list name
var ls = [] # as list
var last_l = ""
# up to 5 types
var rng = RandomNumberGenerator.new()
var color_dict = {"1": Color(1,0,0), "2": Color(0,1,0), "3": Color(0,0,1), "4": Color(0,0,0)}
var sprite_dict = {"1": load("res://assets/Sprites/AngryEmoji.png"),
	"2": load("res://assets/Sprites/GrimacingEmoji.png"),
	"3": load("res://assets/Sprites/ColdEmoji.png"),
	"4": load("res://assets/Sprites/SickEmoji.png"),
	"5": load("res://assets/Sprites/EyeRollEmoji.png")}
var ncolor = len(color_dict) #but set to 3 for testing
var next_color = color_dict["1"]#placeholder
var next_sprite = sprite_dict["1"]#placeholder
var ncombo = 0
var ntotal = 0
	
# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	$hud/combo.text = ""
	#$'/root'.set_content_scale_size(Vector2i(1600,900))
	#get_window().size = Vector2i(1600,900)
	var total_roll = $path_line.get_curve().get_baked_length()
	print(total_roll/default_spacing)
	$roll_timer.wait_time = default_spacing / default_roll_speed
	$roll_timer.start()
	$speedrun_timer.wait_time = 999999999
	$speedrun_timer.start()
	rng.seed = hash("Godot")
	rng.state = 100
	# draw line
	for point in $path_line.curve.get_baked_points():  
		$path_drawn.add_point(point + $path_line.position) 
	# prep first ball
	var rand = random_color(m)
	var next_color = rand[0]
	var next_sprite = rand[1]
	speed_add_roll(default_start_n)
	pass # Replace with function body.

# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	pass
	
func _on_contact(l, r):# launch ball and hit rolling ball
	get_tree().paused = true
	var mode = ""
	var col = l.get_node("sprite").modulate 
	var sp = l.get_node("sprite").texture
	var lp = l.get_parent()
	l.free()
	if (last_l != lp.name):
		var pos_diff =  r.global_position - lp.global_position
		var rot_diff = atan2(pos_diff[1], pos_diff[0])
		var rot_r = r.get_parent().rotation
		# var rot_l = -lp.rotation
		if true: # check if insertion should be before or after
			last_l = lp.name			
			m+=1
			var bp = r.get_parent().get_progress()
			if abs(rot_diff - rot_r) > 0.5*PI:
				mode = "front"
				# slight nudge to preserve order
				bp = bp + default_spacing * (1 - 5 * allowed_wobble)
			else:
				mode = "back"
				# move original ball forward
				r.get_parent().set_progress(bp + default_spacing * 5 * allowed_wobble)
			# move to new position animation
			var temp_roll = temp.instantiate() # new transition ball
			temp_roll.set_name("temp_" + str(m))
			temp_roll.get_node("sprite").modulate = col
			temp_roll.get_node("sprite").texture = sp
			add_child(temp_roll)
			temp_roll.global_position = lp.global_position
			temp_roll.target_position = r.global_position
			temp_roll.speed = default_integrate_speed
			# becomes new rolling ball
			var follow = PathFollow2D.new()
			get_tree().paused = true
			$roll_timer.paused = true
			await temp_roll.arrived
			temp_roll.queue_free()
			$path_line.add_child(follow)
			follow.loop = false
			var new_roll = rolled.instantiate() # new rolling ball
			new_roll.set_name("roll_" + str(m))
			new_roll.speed = 0
			new_roll.original_speed = default_roll_speed
			new_roll.get_node("roll_body").get_node("sprite").modulate = col
			new_roll.get_node("roll_body").get_node("sprite").texture = sp
			follow.set_progress(bp)
			follow.add_child(new_roll)
			# tracking all balls
			#update_tracking()
			$roll_timer.paused = false
			get_tree().paused = false
			if mode == "back":
				r.state = "adjusting"
				check_spacing(r.get_parent().progress, "back")
			else:
				new_roll.state = "adjusting"
				check_spacing(follow.progress, "front")
			#	if rr.get_progress() > bp:
			#		if rr.get_progress() - bp <= default_spacing * 1.2:
			#			adjust_spacing(rr.get_children()[0],new_roll)
			#		# rr.set_progress(rr.get_progress() + default_spacing)
			new_roll.contact.connect(_on_contact)
			new_roll.contact2.connect(_on_contact2)
			update_tracking()
			check_match(new_roll, "normal")

func check_spacing(bp, mode = "front"):
	update_tracking()
	var bp1 = ps.bsearch(bp)
	if bp1 >= len(ls) - 1:
		bp1 = len(ls) - 1
	else:
		if mode == "front":
			if ps[bp1+1] - ps[bp1] < default_spacing:	
				adjust_spacing($path_line.get_node(str(ls[bp1+1][0])).get_children()[0],$path_line.get_node(str(ls[bp1][0])).get_children()[0], mode)
		elif mode == "back":
			if bp1>=1 and ps[bp1] - ps[bp1-1] < default_spacing:	
				adjust_spacing($path_line.get_node(str(ls[bp1][0])).get_children()[0],$path_line.get_node(str(ls[bp1-1][0])).get_children()[0], mode)
		
	
func add_roll():
	if ntotal >= target_score:
		return
	m+=1
	var follow = PathFollow2D.new()
	$path_line.add_child(follow)
	follow.loop = false
	var new_roll = rolled.instantiate()
	new_roll.set_name("roll_" + str(m))
	new_roll.speed = default_roll_speed
	new_roll.original_speed = default_roll_speed
	var next_both = random_color(m)
	new_roll.get_node("roll_body").get_node("sprite").modulate = next_both[0]
	new_roll.get_node("roll_body").get_node("sprite").texture = next_both[1]
	follow.add_child(new_roll)
	new_roll.contact.connect(_on_contact)
	new_roll.contact2.connect(_on_contact2)
	update_tracking()
	
	#new_roll.gameover.connect(_on_gameover)
	
func speed_add_roll(n):
	for x in range(0,n):
		m+=1
		var follow = PathFollow2D.new()
		$path_line.add_child(follow)
		follow.loop = false
		var new_roll = rolled.instantiate()
		new_roll.set_name("roll_" + str(m))
		new_roll.speed = default_roll_speed
		new_roll.original_speed = default_roll_speed
		var next_both = random_color(m)
		new_roll.get_node("roll_body").get_node("sprite").modulate = next_both[0]
		new_roll.get_node("roll_body").get_node("sprite").texture = next_both[1]
		follow.set_progress(x*default_spacing)
		follow.add_child(new_roll)
		new_roll.contact.connect(_on_contact)
		new_roll.contact2.connect(_on_contact2)
	
func update_tracking():
	#var ls = []
	#for rr in $path_line.get_children():
	#	ls.append([rr.name, rr.get_children()[0].get_node("roll_body").get_node("sprite").modulate, rr.get_progress()])
			#	ls.sort_custom(func(a, b): return a[2] < b[2])
	ps = [] # list progress
	cs = [] # list color
	ns = [] # list name
	ls = [] # as list
	for rr in $path_line.get_children():
		if len(rr.get_children()) == 0:
			rr.free()
		else:
			ps.append(rr.get_progress())
			cs.append(rr.get_children()[0].get_node("roll_body").get_node("sprite").modulate)
			ns.append(rr.name)
			ls.append([rr.name, rr.get_children()[0].get_node("roll_body").get_node("sprite").modulate, rr.get_progress()])
	ls.sort_custom(func(a, b): return a[2] < b[2])
	ps.sort()
	var cs_ord2 = []
	for rr in ls:
		cs_ord2.append(str(rr[0]))
	cs_ord = cs_ord2	
	#if m == 3:
	#	$Line_Path2D.gamewon.connect(_on_gameover)

func _physics_process(delta):
	var mouse_position = get_viewport().get_mouse_position()
	var diff_position = mouse_position - character_position
	var controller_position = Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	if diff_position != controller_position and controller_position != Vector2(0,0):
		diff_position = controller_position
	var player_rotation = atan2(diff_position[1],diff_position[0])
	$player_character.rotation = player_rotation

func _unhandled_input(event):
	# click to launch ball
	if event is InputEventMouseButton or event is InputEventJoypadButton:
		# fast restart
		if event.button_index == JOY_BUTTON_START:
			_on_restart()
			return
		if true: #event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				if timedout:
					return
				var new_launch = launched.instantiate()
				new_launch.set_name("launch_" + str(n))
				new_launch.get_node("launch_body").get_node("sprite").modulate = next_color
				new_launch.get_node("launch_body").get_node("sprite").texture = next_sprite
				n+=1
				add_child(new_launch)
				new_launch.speed = launch_speed
				new_launch.transform = $player_character.global_transform
				$launch_timer.wait_time = launch_cooldown
				$launch_timer.start()
				timedout = true
				var next_both = random_color(n)
				next_color = next_both[0]
				next_sprite = next_both[1]
				$player_character.get_node("player_sprite").modulate = next_color
				# $Player_CharacterBody2D.get_node("Sprite2D").texture = next_sprite

func random_color(m):
	var rand = rng.randi_range(1,ncolor) - 1
	if rand >= 0 and ncolor >= 0:
		return([color_dict[color_dict.keys()[rand]], sprite_dict[color_dict.keys()[rand]]])
	else:
		return([Color(1,1,1,1), load("res://Sprites/AngryEmoji.png")])

func _on_wait_timer_timeout():
	update_tracking()
	#get_tree().paused = false
	roll_speed = default_roll_speed
	#if len(cs_resume) > 0:
	#	$path_line.get_node(str(cs_resume[-1])).get_children()[0].speed = roll_speed
	#$Line_Path2D.get_node(str(cs_resume[0])).get_children()[0].contact2.connect(_on_contact2)
	$roll_timer.paused = false
	cs_resume = []
	for x in range(0, len(cs_ord)):
		if $path_line.get_node(str(cs_ord[0])) == null:
			continue
		else:
			$path_line.get_node(str(cs_ord[0])).get_children()[0].speed = roll_speed
			break

func _on_gameover():
	$Speedrun_Timer.paused = true
	$UI_CanvasLayer/Gameover_Label.text = "Total time: " + time_readable($Speedrun_Timer.wait_time - $Speedrun_Timer.get_time_left())
	$UI_CanvasLayer/Gameover_Label.show()
	$UI_CanvasLayer/Restart_Button.show()
	$UI_CanvasLayer.restart.connect(_on_restart)

func _on_restart():
	get_tree().reload_current_scene() 
	
func score_keeping():
		ncombo += 1
		ntotal += ncombo
		$hud.get_node("full_progress").value = ntotal
		$hud.get_node("score").text = str(ntotal * 10)
		var combotext = ""
		combotext = str(ncombo) + " COMBO"
		for x in range(0,ncombo):
			combotext += "!"
		$hud/combo.text = combotext
#		$UI_CanvasLayer/Score_Label.text = "Score: " + str(ntotal)
		#$UI_CanvasLayer/Combo_Label.text = str(ncombo) + " x COMBOOO!"
		#$UI_CanvasLayer/Combo_Label.set("theme_override_font_sizes/font_size", ncombo*4 + 5)

func check_match(r, mode = "normal"):
	#get_tree().paused = true
	# find insertion point
	var bp1 = cs_ord.find(str(r.get_parent().name),0)
	if bp1 > len(cs_ord) - 1:
		bp1 = len(cs_ord) - 1
	var col1 = ls[bp1][1]
	var cs1 = [ls[bp1][0]] # current ball string
	var cs_up = [] # upstream, from spawn out
	var cs_down = [] # downstream, to game over point
	var ndown = 0
	var nup = 0
	var n = 1 # how many matches
	var up_toggle = false
	var down_toggle = false
	for i in range(1, 1000):
		var x = bp1 + i
		if (x > len(ps) - 1):
			break
		if ls[x][1] == col1 and down_toggle == false and ps[x] - ps[x-1] <= default_spacing * (1 + 3*allowed_wobble):	
			if cs1[0]!=ls[x][0]:
				ndown+=1
				n += 1
				cs1.append(ls[x][0])
		else:
			down_toggle = true
			cs_down.append(ls[x][0])
	for i in range(1, 1000):
		var x = bp1 - i
		if x >= len(ps) - 1:
			pass
		elif x < 0:
			break
		elif ls[x][1] == col1 and up_toggle == false and ps[x+1] - ps[x] <= default_spacing * (1 + 2*allowed_wobble):
			if cs1[0]!=ls[x][0]:
				nup+=1
				n += 1
				cs1.append(ls[x][0])
		else:
			up_toggle = true
			cs_up.append(ls[x][0])
	if n >= 3:#and (mode == "normal" or nup > 0):
		score_keeping()
		$wait_timer.wait_time = clear_cooldown
		$wait_timer.one_shot = true
		$wait_timer.start()
		#$roll_timer.paused = true
		#get_tree().paused = true
		#roll_speed = 0
	else:
		if mode == "normal":
			ncombo = 0
			$hud/combo.text = ""
		#$UI_CanvasLayer/Combo_Label.text = ""
		cs1 = []
		cs_up = []
	cs_resume = cs_up
	cs_kill = cs1
	$kill_timer.wait_time = clear_cooldown
	$kill_timer.start()
	await $kill_timer.timeout
	for cs11 in cs_kill:
		$path_line.get_node(str(cs11)).free()
	check_colors()
	cs_kill = []
	update_tracking()
	if n >= 3:
		for rr in $path_line.get_children():
			if rr.get_children()[0].speed > 0:
				rr.get_children()[0].speed = 0
				rr.get_children()[0].original_speed = 0
		match_ends(cs_up, cs_down)
	else:
		# even if not matched
		match_ends_1(cs_ord.find(str(r.get_parent().name),0))
	get_tree().paused = false
		#match_ends([ls[bp1][0]], cs_down)
	#var cs_ord2 = []
	#for rr in ls:
	#	if rr != null:
	#		cs_ord2.append(str(rr[0]))
	#cs_ord = cs_ord2
	
func match_ends(cs_up, cs_down):
	if len(cs_up) > 0 and len(cs_down) > 0:
		if $path_line.get_node(str(cs_down[0])).get_progress() - $path_line.get_node(str(cs_up[0])).get_progress() < default_spacing:# * (1 + allowed_wobble):
			return
		var col1 = $path_line.get_node(str(cs_up[0])).get_children()[0].get_node("roll_body").get_node("sprite").modulate
		var col2 = $path_line.get_node(str(cs_down[0])).get_children()[0].get_node("roll_body").get_node("sprite").modulate
		if col1 == col2:
			$path_line.get_node(str(cs_down[0])).get_children()[0].state = "reversing"
			for x in range(0, len(cs_down)):
				var cs11 = cs_down[x]
				if x > 0:
					var cs10 = cs_down[x -1]
					if $path_line.get_node(str(cs11)) == null or $path_line.get_node(str(cs11)) == null:
						break
					if $path_line.get_node(str(cs11)).get_progress() - $path_line.get_node(str(cs10)).get_progress() > default_spacing * (1 + 3*allowed_wobble):
						break
				$path_line.get_node(str(cs11)).get_children()[0].speed = - default_roll_speed * 5

func match_ends_1(bp1):
	# up and bp1
	var cs_up = cs_ord.slice(0,bp1)
	var cs_down = cs_ord.slice(bp1, len(cs_ord))
	if len(cs_up) > 0 and len(cs_down) > 0:
		if $path_line.get_node(str(cs_down[0])).get_progress() - $path_line.get_node(str(cs_up[-1])).get_progress() < default_spacing:# * (1 + allowed_wobble):
			return
		else:
			var col1 = $path_line.get_node(str(cs_up[-1])).get_children()[0].get_node("roll_body").get_node("sprite").modulate
			var col2 = $path_line.get_node(str(cs_down[0])).get_children()[0].get_node("roll_body").get_node("sprite").modulate
			if col1 == col2:
				$path_line.get_node(str(cs_down[0])).get_children()[0].state = "reversing"
				for x in range(0, len(cs_down)):
					var cs11 = cs_down[x]
					if x > 0:
						var cs10 = cs_down[x -1]
						if $path_line.get_node(str(cs11)).get_progress() - $path_line.get_node(str(cs10)).get_progress() > default_spacing * (1 + 3*allowed_wobble):
							break
					$path_line.get_node(str(cs11)).get_children()[0].speed = - default_roll_speed * 5
	# bp1 and down
	cs_up = cs_ord.slice(0,bp1 + 1)
	cs_down = cs_ord.slice(bp1 + 1, len(cs_ord))
	if len(cs_up) > 0 and len(cs_down) > 0:
		if $path_line.get_node(str(cs_down[0])).get_progress() - $path_line.get_node(str(cs_up[-1])).get_progress() < default_spacing * (1 + allowed_wobble):
			print("too close to reverse")
		else:
			var col1 = $path_line.get_node(str(cs_up[-1])).get_children()[0].get_node("roll_body").get_node("sprite").modulate
			var col2 = $path_line.get_node(str(cs_down[0])).get_children()[0].get_node("roll_body").get_node("sprite").modulate
			if col1 == col2:
				for x in range(0, len(cs_down)):
					var cs11 = cs_down[x]
					if x > 0:
						var cs10 = cs_down[x -1]
						if $path_line.get_node(str(cs11)).get_progress() - $path_line.get_node(str(cs10)).get_progress() > default_spacing * (1 + 3*allowed_wobble):
							break
					$path_line.get_node(str(cs11)).get_children()[0].speed = - default_roll_speed * 5
					
func move_to_progress(r, r0, bp):
	update_tracking()
	if r.get_parent().get_progress() < bp:
		var bpdiff = bp - r.get_parent().get_progress()
		if r.state != "adjusting":
			r.original_speed = r.speed
			r.original_state = r.state
		var temp_speed = 0
		if r.speed > default_roll_speed:
			temp_speed = default_roll_speed
		else:
			temp_speed = r.speed
		temp_speed = r0.speed
		r.target_progress = r.get_parent().get_progress() + bpdiff / (default_integrate_speed - temp_speed) * (default_integrate_speed)
		r.speed = default_integrate_speed
		r.state = "adjusting"
		return(bpdiff / (default_integrate_speed - temp_speed))
	else:
		r.get_parent().set_progress(bp)
		return(0)
	
func _on_contact2(r2, r):
	update_tracking()
	if r2.get_parent().get_progress() > r.get_parent().get_progress():
		if r2.speed >= 0 and r.speed >= 0:
			adjust_spacing(r2, r, "contact")
		elif r2.speed < 0:
			adjust_spacing_rev(r2, r)
	else:
		if r.speed >= 0 and r2.speed >= 0:
			adjust_spacing(r, r2 ,"contact")
		elif r.speed < 0:
			adjust_spacing_rev(r, r2)
			# r.get_parent().set_progress(r2.get_parent().get_progress() + default_spacing)

func propagate_adjust_spacing(r, t_temp, mode):
	var bp1 = ps.bsearch(r.get_parent().get_progress())
	if bp1 >= len(ls) - 1:
		bp1 = len(ls) - 1
	for i in range(1, 1000):
		var x = bp1 + i
		if (x > len(ps) - 1):
			break
		if ps[x] - ps[x-1] <= default_spacing * (1 + 3*allowed_wobble):	
			if mode != "contact":
				move_to_progress($path_line.get_node(str(cs_ord[x])).get_children()[0], 
					$path_line.get_node(str(cs_ord[x-1])).get_children()[0], 
					$path_line.get_node(str(cs_ord[x-1])).get_progress()+default_spacing)
			else:
				$path_line.get_node(str(cs_ord[x])).set_progress($path_line.get_node(str(cs_ord[x-1])).get_progress() + default_spacing)

			#var r_temp = $path_line.get_node(str(cs_ord[x])).get_children()[0]
			#r_temp.original_speed = r_temp.speed
			#r_temp.speed = r.speed
			#if r.state == "adjusting":
			#	if r_temp.state != "adjusting":
			#		r_temp.original_state = r_temp.state
			#	r_temp.target_progress = $path_line.get_node(str(cs_ord[x-1])).get_children()[0].target_progress  + default_spacing
			#r_temp.state = r.state
		else:
			break

func adjust_spacing(r2,r, mode = "contact"):
	update_tracking()
	if r2 == null or r == null:
		return
	var t_temp = 0
	if r2.get_parent().get_progress() - r.get_parent().get_progress() <= default_spacing:#* (1 + allowed_wobble): # needs adjusting
		if r2.name != r.name:
			if r.state == "adjusting" or r2.state == "adjusting":# and r.target_progress < r2.get_parent().get_progress():
				t_temp = move_to_progress(r2, r, r.get_parent().get_progress() + default_spacing)
			else:
				r2.get_parent().set_progress(r.get_parent().get_progress() + default_spacing)
			#await r2.arrived
			#r2.get_parent().set_progress(r.get_parent().get_progress() + default_spacing)
			if r.state == "adjusting":
				if r2.state != "adjusting":
					r2.original_speed = r2.speed
					r2.original_state = r2.state
				r2.state = "adjusting"
				r2.target_progress = r.target_progress + default_spacing
			r2.speed = max(r2.speed, r.speed)
			#r.speed = max(r2.speed, r.speed)
			update_tracking()
			var cs11 = cs_ord.find(str(r2.get_parent().name),0)
			if cs11 == -1:
				pass
			else:
				propagate_adjust_spacing(r2, t_temp, mode)
				#else:
				#	if cs11 < len(cs_ord) - 1:
				#		if $path_line.get_node(str(cs_ord[cs11+1])) != null:
				#			if $path_line.get_node(str(cs_ord[cs11+1])).get_children()[0].speed >= 0:
				#				rr.set_progress(rr.get_progress() + default_spacing)
			#				adjust_spacing($path_line.get_node(str(cs_ord[cs11+1])).get_children()[0], r2)

func adjust_spacing_rev(r2,r):
	update_tracking()
	if r2.get_parent().get_progress() - r.get_parent().get_progress() <= default_spacing:# * (1 + allowed_wobble):
		r2.get_parent().set_progress(r.get_parent().get_progress() + default_spacing)
		if r.speed >= 0:
			if r.state == "adjusting":
				if r2.state != "adjusting":
					r2.original_speed = r2.speed
					r2.original_state = r2.state
				r2.state = "adjusting"
			r2.target_progress = r.target_progress + default_spacing
			r2.speed = max(r2.speed, r.speed)
			update_tracking()
			if r2.state == "reversing":
				check_match(r, "rev")
				r2.state = "rolling"
			var cs11 = cs_ord.find(str(r2.get_parent().name),0)
			if cs11 == -1:
				pass
			else:
				if cs11 < len(cs_ord) - 1:
					if $path_line.get_node(str(cs_ord[cs11+1])) != null:
						adjust_spacing($path_line.get_node(str(cs_ord[cs11+1])).get_children()[0], r2)
		
func reset():
	pass

func check_colors():
	if ntotal < target_score:
		return
	#var cs = []
	#for rr in $path_line.get_children():
	#	cs.append(rr.get_children()[0].get_node("roll_body").get_node("sprite").modulate)
	for c1 in color_dict.keys():
		var f1 = cs.count(color_dict[c1])
		if f1 == 0:
			color_dict.erase(c1)
			ncolor = ncolor -1
			var next_both = random_color(n)
			next_color = next_both[0]
			next_sprite = next_both[1]
			$player_character.get_node("player_sprite").modulate = next_color
			
func time_readable(sec):
	sec = int(sec)
	var seconds = sec%60
	var minutes = (sec/60)%60
	var hours = sec/60/60
	if hours == 0:
		return "%02d:%02d" % [minutes, seconds]
	else:
		return "%02d:%02d:%02d" % [hours, minutes, seconds]


func _on_launch_timer_timeout() -> void:
	timedout = false

func _on_roll_timer_timeout() -> void:
	add_roll()
	
func _on_kill_timer_timeout():
	pass
