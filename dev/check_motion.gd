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
		for character in Themes.CHARACTERS:
			var actor := Shop.dress(character.id, "", "own", "sun")
			add_child(actor)
			var skeleton := actor._rig
			var ok := skeleton.get_bone_count() == 11
			for mesh in skeleton.get_children():
				ok = ok and mesh.skin.get_bind_count() == skeleton.get_bone_count()
			for pose in RunnerModel.Pose.values():
				actor.pose = pose
				actor.animate(0.3, 12.0)
				for i in skeleton.get_bone_count():
					ok = ok and skeleton.get_bone_global_pose(i).is_finite()
			actor.free()
			if not ok:
				push_error("Invalid rig for %s" % character.id)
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
