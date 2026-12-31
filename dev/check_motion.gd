extends SceneTree
## Run with godot --headless --script dev/check_motion.gd
## Drive the actual movement and camera with controlled deltas and an in-memory
## save. No sign-in, purchases, network calls or writes to player progress.

class TestRun:
	extends "res://scripts/game.gd"

	func _ready() -> void:
		set_process(false)
		_shots = true
		_autopilot = false
		_invincible = true
		_dev_start = 0.0
		_tour_seed = 31415
		world = World.new()
		add_child(world)
		_make_environment()
		_make_halo()
		_make_motes()
		_spawn_runner()
		camera = Camera3D.new()
		camera.keep_aspect = Camera3D.KEEP_WIDTH
		camera.fov = 52.0
		add_child(camera)
		ui = GameUI.new()
		add_child(ui)
		online = Online.new()
		online.firebase = Firebase.new()
		ads = Ads.new()
		store = Store.new()
		sfx = Sfx.new()
		add_child(sfx)
		ui.setup(save, online, ads, store)

	func _exit_tree() -> void:
		for service in [online.firebase, online, ads, store]:
			service.free()

	func on_screen() -> bool:
		var screen := get_viewport().get_visible_rect().size
		var p := camera.unproject_position(Vector3(x, 1.0 + y, -s)) / screen
		return p.x > 0.1 and p.x < 0.9 and p.y > 0.1 and p.y < 0.95

	func exercise(hz: int) -> bool:
		_go_title()
		for burst in _sparks:
			if burst.visible or burst.emitting:
				return false
		runner.animate(0.4, 0.0)
		var rig := runner._rig
		var idle_scarf := rig.get_bone_pose_rotation(rig.TAIL).get_euler().x
		_start_run()
		var dt := 1.0 / hz
		for i in roundi(hz * 1.2):
			_process(dt)
			if runner.pose != RunnerModel.Pose.RUN or not on_screen():
				return false
			for boot in ["Boot.L", "Boot.R"]:
				var ankle := rig.get_bone_global_pose(rig.find_bone(boot))
				var toe := runner.to_local(rig.to_global(ankle * Vector3(0, -0.069, -0.17)))
				if not toe.is_finite() or toe.y < -0.001:
					push_error("Boot crossed the road at %d Hz" % hz)
					return false
		if rig.get_bone_pose_rotation(rig.TAIL).get_euler().x >= idle_scarf:
			return false
		_jump()
		_move(1)
		for i in roundi(hz * 0.1):
			_process(dt)
		var offset := _u
		for i in roundi(hz * 0.2):
			_process(dt)
		print("%d Hz, lane at 100 ms %.5f m, jump at 300 ms %.5f m" % [hz, offset, y])
		if absf(offset - 2.16028) > 0.001 or absf(y - 1.23) > 0.001:
			return false
		_slide()
		for i in roundi(hz * 0.2):
			_process(dt)
		if runner.pose != RunnerModel.Pose.SLIDE or y != 0:
			return false
		_flare()
		for i in roundi(hz * 0.2):
			_process(dt)
		return absf(blaze - 0.93144) < 0.001

	func contact(pressed: bool, pos: Vector2, canceled := false, finger := 0) -> void:
		var event := InputEventScreenTouch.new()
		event.pressed = pressed
		event.index = finger
		event.position = pos
		event.canceled = canceled
		if pressed:
			_unhandled_input(event)
		else:
			_input(event)

	func drag(pos: Vector2) -> void:
		var event := InputEventScreenDrag.new()
		event.position = pos
		_input(event)

	func check_gestures() -> bool:
		_go_title()
		_start_run()
		var size := get_viewport().get_visible_rect().size
		var width := minf(size.x, size.y)
		var p := size * 0.5
		save.swipe = 1
		contact(true, p)
		contact(false, p, true)
		contact(true, p)
		drag(p + Vector2.RIGHT * width * 0.03)
		contact(false, p)
		contact(true, p)
		_touch_t0 -= 0.4
		contact(false, p)
		if _run_flares != 0 or _lane != 0:
			return false
		# A diagonal resolves to the eventual rightward direction once.
		contact(true, p)
		drag(p + Vector2(0.051, -0.05) * width)
		if _swiped:
			return false
		drag(p + Vector2(0.09, -0.05) * width)
		contact(true, p, false, 1)
		contact(false, p, false, 1)
		contact(false, p - Vector2.RIGHT * width * 0.2)
		if _lane != 1 or _jumps or _run_flares:
			return false
		# Firm rejects the same short flick that normal accepts.
		for level in [2, 1]:
			save.swipe = level
			contact(true, p)
			contact(false, p - Vector2.RIGHT * width * 0.039)
			if _lane != level - 1 or _run_flares:
				return false
		contact(true, p)
		_pause()
		_resume()
		contact(false, p)
		if _run_flares != 0:
			return false
		contact(true, p)
		contact(false, p)
		contact(true, p)
		contact(false, p)
		if _run_flares != 1:
			return false
		# Show a blocked curb without moving the camera or spending light.
		_shots = false
		save.vibration = false
		_move(1)
		_move(1)
		var cue_ok := ui._move_cue.visible and ui._move_cue.blocked and _next_pulse == 0.0 and _shake == 0.0
		_shots = true
		return cue_ok and _lane == 1

	func check_reversals(hz: int) -> bool:
		_go_title()
		_start_run()
		var dt := 1.0 / hz
		_move(1)
		_step_lane(0.055)
		var right := _u
		_move(-1)
		_step_lane(dt)
		if _u >= right or _u < 0.0:
			return false
		_move(-1)
		for i in roundi(hz * 0.3):
			var previous := _u
			_process(dt)
			if _u > previous or _u < -Nights.LANE_W or not on_screen():
				return false
		if absf(_u + Nights.LANE_W) > 0.005:
			return false
		# A side clip on the way out of the centre lane must not send us back.
		_stumble(0, "wall")
		if _lane != -1:
			return false
		_jump()
		for i in roundi(hz * 0.3):
			_process(dt)
		_jump()
		if _jump_queued:
			return false
		for i in roundi(hz * 0.3):
			_process(dt)
		_jump()
		if not _jump_queued:
			return false
		for i in roundi(hz * 0.1):
			_process(dt)
		var t := 0.7 - 2.0 * JUMP_V / GRAVITY
		if _jumps != 2 or _jump_queued or absf(y - t * (JUMP_V - 0.5 * GRAVITY * t)) > 0.001:
			return false
		for i in roundi(hz * 0.5):
			_process(dt)
		_jump()
		_slide()
		for i in roundi(hz * 0.1):
			_process(dt)
		return _jumps == 2 and _slides == 1 and _slide_t > 0 and y == 0

	func check_slide_clearance(hz: int) -> bool:
		_go_title()
		_start_run()
		var dt := 1.0 / hz
		_jump()
		for i in roundi(hz * 0.3):
			_process(dt)
		_coach = "slide"
		_coach_s = s + 10.5
		_slide()
		if _coach != "" or _slide_hold <= _coach_s:
			return false
		for i in roundi(hz * 1.5):
			_process(dt)
			if s > _coach_s - 0.4 and s < _coach_s + 0.5:
				if _slide_t <= 0.0 or y != 0.0 or runner.slide_weight < 0.95:
					return false
		if _slides != 1 or _slide_t > 0.0 or runner.slide_weight > 0.01:
			return false
		# Exercise a normal slide that would end at the front of a lintel.
		var chunk := world.chunk_at(s + 0.55)
		chunk.obstacles.append({"kind":"lintel", "s":s + 0.55, "depth":0.6, "lane":World.ALL})
		_slide_t = dt * 0.5
		_process(dt)
		chunk.obstacles.pop_back()
		return _slide_t > 0.0 and _slide_hold > s

	func check_dash_landing() -> bool:
		_go_title()
		_start_run()
		_dash_to = 8.0
		_process(0.05)
		_move(1)
		_jump()
		_slide()
		_flare()
		if _lane != 0 or _jumps or _slides or _run_flares or _force_blaze != 1.0:
			return false
		_dash_to = 0.0
		for i in 60:
			_process(1.0 / 60)
		return y == 0.0 and vy == 0.0 and _force_blaze == -1.0

	func check_jaguar_warning(hz: int) -> bool:
		_go_title()
		_start_run()
		_intro_t = 1.0
		amb = 0.0
		light_r = 0.0
		_lights.clear()
		s = 0.0
		x = world.center(s)
		speed = 10.0
		_update_camera(-1.0)
		var dt := 1.0 / hz
		_add_jaguar(world.point(18.0, 3.95))
		var j: Dictionary = _jags.back()
		_step_jaguars(dt, {}, {})
		_mark_dangers()
		if j.state != "crouch" or j.lane != 0 or ui.danger_signs.radius <= 0.0:
			return false
		var landing: Vector3 = j.to
		_move(-1)
		_add_jaguar(world.point(19.0, -3.95))
		var partner: Dictionary = _jags.back()
		for i in ceili((JAG_WARN + JAG_LEAP) * hz) + 3:
			s += speed * dt
			_step_lane(dt)
			_step_jaguars(dt, {}, {})
			if (i + 1) * dt < JAG_WARN - 0.0001 and j.state != "crouch":
				return false
			if partner.state != "wait" or j.to != landing or j.lane != 0:
				return false
		_mark_dangers()
		if j.state != "road" or _lane != -1 or ui.danger_signs.radius > 0.0:
			return false
		# A late arrival cannot skip the warning. Light during a fresh
		# wind-up cancels the attack and removes the landing marker.
		_go_title()
		_start_run()
		amb = 0.0
		light_r = 0.0
		_lights.clear()
		s = 0.0
		speed = 10.0
		_add_jaguar(world.point(9.0, 3.95))
		_add_jaguar(world.point(18.0, -3.95))
		j = _jags.back()
		_step_jaguars(dt, {}, {})
		if _jags.front().state != "wait" or j.state != "crouch":
			return false
		_light_c = j.pos
		light_r = 6.0
		_step_jaguars(dt, {}, {})
		_mark_dangers()
		return j.state == "wait" and j.frozen and ui.danger_signs.radius == 0.0

	func check_pickups() -> bool:
		var pool := _sparks.duplicate()
		if pool.is_empty():
			return false
		ui.collect_drop(Vector2(270, 400))
		if not ui._flights.is_processing():
			return false
		save.saver = true
		_apply_graphics()
		_spark_at(Vector3.ONE)
		save.saver = false
		_apply_graphics()
		if _spark_index != 0 or ui._flights.is_processing():
			return false
		for i in pool.size() + 1:
			var pos := Vector3(0, 1, -i)
			_spark_at(pos)
			var burst: CPUParticles3D = pool[i % pool.size()]
			if not burst.visible or burst.global_position != pos:
				return false
		return _sparks == pool

	func check_costumes() -> bool:
		var previous_face: ShaderMaterial
		var hats := 0
		for character in Themes.CHARACTERS:
			var actor := Shop.dress(character.id, "", "own", "sun")
			add_child(actor)
			var skeleton := actor._rig
			var ok := skeleton.get_bone_count() == 11
			ok = ok and actor._face != previous_face
			actor._blink_t = -0.085
			actor.animate(0.0, 0.0)
			ok = ok and is_equal_approx(actor._face.get_shader_parameter("blink"), 1.0)
			if previous_face:
				ok = ok and is_zero_approx(previous_face.get_shader_parameter("blink"))
			actor.animate(0.1, 0.0)
			ok = ok and is_zero_approx(actor._face.get_shader_parameter("blink"))
			previous_face = actor._face
			for mesh in skeleton.get_children():
				ok = ok and mesh.skin.get_bind_count() == skeleton.get_bone_count()
			for pose in RunnerModel.Pose.values():
				actor.pose = pose
				actor.animate(0.3, 12.0)
				for i in skeleton.get_bone_count():
					ok = ok and skeleton.get_bone_global_pose(i).is_finite()
			actor.free()
			for hat in Shop.HATS:
				var dressed := Shop.dress(character.id, "", hat.id, "sun")
				add_child(dressed)
				dressed.animate(0.016, 0.0)
				ok = ok and dressed._face.shader == previous_face.shader and dressed._face != previous_face
				ok = ok and dressed.stone_global().is_finite()
				dressed.free()
				hats += 1
			if not ok:
				push_error("Rig, expression or costume failed for %s" % character.id)
				return false
		print("Checked %d runner and hat combinations" % hats)
		return true

	func check_creatures() -> bool:
		var cat := JaguarModel.new()
		cat.frozen = true
		add_child(cat)
		var start := cat._phase
		cat.animate(0.1, 4.0)
		var ok := not cat._eyes.visible and cat._phase == start
		cat.frozen = false
		cat.animate(0.1, 4.0)
		ok = ok and cat._eyes.visible and cat._phase > start
		cat.free()

		var bat := BatModel.new()
		add_child(bat)
		bat._phase = 0.0
		bat.animate(0.0)
		ok = ok and is_zero_approx(bat._wings[0].rotation.z)
		ok = ok and not is_zero_approx(bat._tips[0].rotation.z)
		ok = ok and is_equal_approx(bat._tips[0].rotation.z, -bat._tips[1].rotation.z)
		bat.free()
		return ok

	## Plays each way a run can end, from the blow to the page and a second
	## wind: always in the picture, never through the road, all put back after.
	func check_falls(hz: int) -> bool:
		var dt := 1.0 / hz
		for cause in Falls.BY_CAUSE:
			var kind: String = Falls.BY_CAUSE[cause]
			_go_title()
			_start_run()
			_intro_t = 1.0
			runner.use_chase(true)
			s = 60.0
			_lane = 1 if kind in ["stela", "pack"] else 0
			_u = World.lane_u(_lane)
			x = world.point(s, _u).x
			world.ensure(s)
			speed = 12.0
			_update_camera(-1.0)
			var caught: bool = kind in ["pounce", "pack", "dark"]
			_pack_caught = kind in ["pack", "dark"]
			_pack = PACK_NEAR
			if kind == "pounce":
				_add_jaguar(world.point(s + 0.7, _u))
			if kind == "pit":
				world.chunk_at(s).pits.append({"s0": s - 0.3, "s1": s + 1.7, "c0": 0, "c1": 5})
			_invincible = false
			_second_wind_used = false
			save.earned = save.spent + 1000 # enough to be offered a second wind
			_blow_s = s + 0.1
			_die(cause, kind == "pit", caught)
			var frames := 0
			while state == State.DYING:
				_process(dt)
				frames += 1
				var hip := runner._body.global_position
				var screen := get_viewport().get_visible_rect().size
				var at := camera.unproject_position(hip) / screen
				if frames > hz * 3 or not hip.is_finite() or at.x < 0.08 or at.x > 0.92 or at.y < 0.05 or at.y > 0.95:
					push_error("%s: lost him at %.2f s, screen %s" % [kind, _death_t, at])
					return false
				var floor_y := World.FLOOR_Y if kind == "pit" else 0.0
				if hip.y < floor_y + 0.12 or runner.head_global().y < floor_y + 0.05:
					push_error("%s: through the road at %.2f s (hip %.2f, head %.2f)" % [kind, _death_t, hip.y, runner.head_global().y])
					return false
			if state != State.OFFER:
				return false
			_second_wind(true) # by ad: the paid way writes the save
			_process(dt)
			var ok := state == State.RUNNING and runner.pose == RunnerModel.Pose.RUN and runner.fall.is_empty()
			ok = ok and runner.scale.is_equal_approx(Vector3.ONE * 1.2) and absf(runner._body.rotation.x) < 0.01
			ok = ok and not (_dizzy and _dizzy.visible) and not world.in_pit(x, -s) and on_screen()
			_invincible = true
			if not ok:
				push_error("%s: second wind left something behind" % kind)
				return false
		return true

	func check_bends() -> bool:
		for lane in [-1, 0, 1]:
			for i in range(20, 3200):
				s = i / 3.0
				x = world.point(s, World.lane_u(lane)).x
				_update_camera(1.0 / 60.0)
				if not on_screen():
					push_error("Camera lost lane %d at %.1f m" % [lane, s])
					return false
		return true

func _initialize() -> void:
	_check.call_deferred()

func _check() -> void:
	var game := TestRun.new()
	root.add_child(game)
	if not game.check_costumes():
		quit(1)
		return
	if not game.check_creatures():
		push_error("Jaguar freeze or bat wing motion failed")
		quit(1)
		return
	print("Jaguar freeze and bat wing checks passed")
	if not game.check_pickups():
		push_error("Pickup reuse or battery saver check failed")
		quit(1)
		return
	for rate in [30, 60, 120]:
		if not game.check_jaguar_warning(rate):
			push_error("Jaguar warning, sidestep or freeze failed at %d Hz" % rate)
			quit(1)
			return
	print("Jaguar warning, paired dodge, late spawn and freeze passed at 30/60/120 Hz")
	if not game.check_gestures():
		push_error("Gesture ownership, flare or curb feedback failed")
		quit(1)
		return
	print("Gestures, cancellation, flare and curb checks passed")
	if not game.check_dash_landing():
		push_error("Head start controls or landing failed")
		quit(1)
		return
	print("Head start and landing checks passed")
	for hz in [30, 60, 90, 120]:
		if not game.check_slide_clearance(hz):
			push_error("Slide clearance failed at %d Hz" % hz)
			quit(1)
			return
		if not game.check_reversals(hz):
			push_error("Reversal, jump buffer or dive failed at %d Hz" % hz)
			quit(1)
			return
		print("%d Hz reversal, side clip, buffered jump, dive and beam clearance passed" % hz)
		if not game.exercise(hz):
			push_error("Motion failed at %d Hz" % hz)
			quit(1)
			return
		await process_frame
	for hz in [30, 60, 120]:
		if not game.check_falls(hz):
			push_error("A fall failed at %d Hz" % hz)
			quit(1)
			return
	print("All %d ways to fall passed at 30/60/120 Hz" % Falls.KINDS.size())
	if not game.check_bends():
		quit(1)
		return
	# Exercise scene shutdown while the next stretch of road is being baked.
	game.world.ensure(game.s)
	var chunks := game.world.chunks()
	game.free()
	for chunk in chunks:
		if chunk.task >= 0:
			push_error("World left a scenery task running on exit")
			quit(1)
			return
	print("Motion, pickups, camera and shutdown checks passed")
	quit()
