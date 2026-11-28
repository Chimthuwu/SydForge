extends SceneTree

## Windowed captures of the Hyde Park Barracks landmark (round 3 landmark-depth
## step): a park-level view of the south portico and an aerial of the whole
## block. Run WINDOWED (no --headless) so the viewport renders for real.

func _initialize() -> void:
	call_deferred("_run")

func _frames(n: int) -> void:
	for i in n: await process_frame

func _run() -> void:
	var scene: Node3D = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(scene)
	await _frames(90)
	var tm = scene.get_node_or_null("WorldTimeManager")
	if tm != null:
		tm.set_time(12.0)
	await _frames(30)
	var camera := Camera3D.new()
	camera.fov = 60.0
	scene.add_child(camera)
	camera.make_current()

	# Park-level view: from the Hyde Park lawn south of the barracks, looking
	# north at the portico and clock turret (barracks centre ~444, -378).
	camera.global_position = Vector3(444.0, 4.0, -336.0)
	camera.look_at(Vector3(444.0, 6.5, -371.0), Vector3.UP)
	for i in 12:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://tests/captures/hyde_park_barracks_street.png")
	print("CAPTURED hyde_park_barracks_street")

	# Aerial from the south-west, framing the barracks against the park.
	camera.global_position = Vector3(370.0, 70.0, -450.0)
	camera.look_at(Vector3(444.0, 4.0, -378.0), Vector3.UP)
	for i in 12:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://tests/captures/hyde_park_barracks_aerial.png")
	print("CAPTURED hyde_park_barracks_aerial")
	quit(0)
