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
		ads = Ads.new()
		store = Store.new()
		sfx = Sfx.new()
		add_child(sfx)
		ui.setup(save, online, ads, store)

	func _exit_tree() -> void:
		for service in [online, ads, store]:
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
		if absf(offset - 2.16166) > 0.001 or absf(y - 1.23) > 0.001:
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
	for hz in [30, 60, 90, 120]:
		if not game.exercise(hz):
			push_error("Motion failed at %d Hz" % hz)
			quit(1)
			return
		await process_frame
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
