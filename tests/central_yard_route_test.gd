extends SceneTree

## The live train route must call at the authored Central platform yard.
## 2026-11-29 splice: the City Circle bore (way/136259642) never surfaced and
## passed ~180 m east of Central, so a train was never visible from the authored
## platforms. The route now leaves the bore near the yard's north-east corner and
## follows the real mapped surface through-pair (way/142663104 reversed ->
## way/492102290 -> the 52.5 m OSM throat gap -> way/1083109253 ->
## way/1075441927) past the yard toward Redfern. Guards: harbour_tunnel_test /
## cbd_rail_vertical_test / cutting_driveover_test still hold.

const CbdDistrictScript := preload("res://scripts/sydney_cbd_district.gd")

var _checks := 0
var _failures := 0
var scene: Node3D


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, description: String) -> void:
	_checks += 1
	if condition:
		print("PASS: " + description)
	else:
		_failures += 1
		push_error("FAIL: " + description)


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _run() -> void:
	scene = CbdDistrictScript.new()
	get_root().add_child(scene)
	await _frames(20)

	var railway = scene.get_node_or_null("CbdWorld/SydneyRailNetwork")
	if railway == null:
		for node in scene.find_children("*", "Node3D", true, false):
			if node.name == "SydneyRailNetwork":
				railway = node
				break
	_check(railway != null, "railway network exists")
	if railway == null:
		_finish()
		return
	var route: Array = railway.get("main_route_points")
	_check(route.size() > 40, "route assembles (%d points)" % route.size())

	# The route must run through the authored platform yard (cbd_landmarks
	# platform slabs x -142..-88, track wells x -151..-79, z 1085..1275).
	var yard_center := Vector3(-115.0, 0.0, 1180.0)
	var best := INF
	var best_point := Vector3.ZERO
	for point: Vector3 in route:
		var d := Vector2(point.x - yard_center.x, point.z - yard_center.z).length()
		if d < best:
			best = d
			best_point = point
	_check(best < 90.0,
		"route passes the authored platform yard (closest %.0f m at %.0f, %.0f)" % [best, best_point.x, best_point.z])

	# The Central stop anchors beside the landmark so trains visibly call there.
	var indices: Dictionary = railway.get("station_route_indices")
	var central_idx := int(indices.get("central", -1))
	_check(central_idx >= 0, "central station is anchored to the route")
	if central_idx >= 0:
		var stop: Vector3 = route[central_idx]
		_check(stop.y > -0.5, "central stop is at surface level (y=%.2f)" % stop.y)

	# The yard stretch is open air: no bore may roof the platforms.
	var tunnel_segments: int = int(railway.get("stats").get("tunnelSegments", -1))
	_check(tunnel_segments >= 0, "tunnel segment stats available (%d)" % tunnel_segments)
	var open_near_yard := true
	for i in range(route.size() - 1):
		var mid: Vector3 = (route[i] + route[i + 1]) * 0.5
		if Vector2(mid.x - yard_center.x, mid.z - yard_center.z).length() < 120.0 and mid.y < -7.0:
			open_near_yard = false
			break
	_check(open_near_yard, "no deep tunnel segments remain beside the authored yard")

	# A live consist drives into the yard. The route is long, so seed one
	# consist just north-east of the yard (the same state-seeding technique the
	# gameplay suites use) and follow its lead car with the real manager logic.
	var trains = scene.get_node_or_null("TrainManager")
	_check(trains != null, "train manager exists")
	if trains != null:
		var consists = trains.get("trains")
		_check(consists.size() >= 1, "train consists spawned (%d)" % consists.size())
		var seeded: Dictionary = consists[0]
		seeded["index"] = 690.0
		seeded["direction"] = 1.0
		seeded["dwell_time"] = 0.0
		seeded["last_stop_index"] = -1
		var entered := false
		var lead: Node3D = seeded["cars"][0]
		for i in 3600:
			await _frames(10)
			var pos: Vector3 = lead.global_position
			if pos.x > -170.0 and pos.x < -60.0 and pos.z > 1070.0 and pos.z < 1340.0:
				entered = true
				break
		_check(entered, "a live train drives through the authored platform yard")

	_finish()


func _finish() -> void:
	print("RESULT: %d checks, %d failures" % [_checks, _failures])
	quit(1 if _failures > 0 else 0)
