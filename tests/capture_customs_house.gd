extends SceneTree

## Windowed captures of the Customs House landmark (round 4 landmark-depth
## step): an Alfred Street view of the entrance-recess portico and an aerial
## of the quay block. Run WINDOWED (no --headless) so the viewport renders
## for real.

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

	# Quay view: from Customs House Square itself, 20 m north of the portico
	# face, looking straight at the recessed entrance and cupola.
	camera.global_position = Vector3(258.0, 3.0, -1244.0)
	camera.look_at(Vector3(264.0, 9.0, -1213.0), Vector3.UP)
	for i in 12:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://tests/captures/customs_house_quay.png")
	print("CAPTURED customs_house_quay")

	# Aerial from the north-west, framing the Customs House against the quay
	# and the harbour beyond.
	camera.global_position = Vector3(205.0, 38.0, -1305.0)
	camera.look_at(Vector3(270.0, 8.0, -1195.0), Vector3.UP)
	for i in 12:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://tests/captures/customs_house_aerial.png")
	print("CAPTURED customs_house_aerial")
	quit(0)
