extends SceneTree

## Regression checks for the Hyde Park Barracks authored landmark (round 3 of
## the landmark-depth brief, DECISION c6cebb7): the World Heritage 1819
## dormitory cube keeps its real OSM footprint (way/16749595) with walk-blocking
## collision, raises the hipped roof + clock turret silhouette above the generic
## 9.6 m shell, and grows the south portico toward the Hyde Park spawn.

var checks := 0
var failures := 0


func check(condition: bool, description: String) -> void:
	checks += 1
	if condition:
		print("PASS: " + description)
	else:
		failures += 1
		push_error("FAIL: " + description)


func _initialize() -> void:
	call_deferred("run")


func run() -> void:
	var landmarks = preload("res://sydney/cbd/cbd_landmarks.gd").new()
	var world := _load_stage_b()
	landmarks.build(world)

	var barracks: Node = landmarks.get_node_or_null("HydeParkBarracks")
	check(barracks != null, "Hyde Park Barracks landmark group builds")

	_check_osm_mass(barracks)
	_check_silhouette(barracks)

	landmarks.free()
	print("RESULT: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


## The authored mass is identified by its unique brick tint batch spanning the
## mapped footprint; the collision body must exist on the same group.
func _check_osm_mass(group: Node) -> void:
	if group == null:
		check(false, "barracks group exists for the mass check")
		return
	var body := group.get_node_or_null("LandmarkCollision")
	check(body != null and body is StaticBody3D, "barracks has walk-blocking collision on its footprint")
	var mass := false
	for child in group.get_children():
		if not child is MeshInstance3D:
			continue
		var instance := child as MeshInstance3D
		var material := instance.mesh.surface_get_material(0) if instance.mesh != null and instance.mesh.get_surface_count() > 0 else null
		if material == null or not material is StandardMaterial3D:
			continue
		if not (material as StandardMaterial3D).albedo_color.is_equal_approx(Color("a1795f")):
			continue
		var aabb := instance.get_aabb()
		# Mapped ring: x 423..465, z -389..-366 (42 x 23 m), walls 9.6 m.
		if aabb.size.x >= 37.0 and aabb.size.z >= 20.0 and aabb.size.y >= 8.0:
			mass = true
	check(mass, "barracks keeps its mapped OSM footprint as an authored mass")


func _group_aabbs(group: Node) -> Array[AABB]:
	var aabbs: Array[AABB] = []
	if group == null:
		return aabbs
	for child in group.get_children():
		if child is MeshInstance3D:
			aabbs.append((child as MeshInstance3D).get_aabb())
	return aabbs


func _check_silhouette(group: Node) -> void:
	if group == null:
		check(false, "barracks group exists for the silhouette check")
		return
	# The mapped footprint is way/16749595: x 423..465, z -389..-366; nothing of
	# the landmark may spill past its block onto the park or the street.
	var all: AABB = AABB()
	var first := true
	for aabb in _group_aabbs(group):
		if first:
			all = aabb
			first = false
		else:
			all = all.merge(aabb)
	check(all.position.x >= 415.0 and all.end.x <= 473.0 and all.position.z >= -397.0 and all.end.z <= -358.0,
		"barracks stays on its mapped block beside Hyde Park")
	# Hipped roof: the slate batch spans from the wall top (~9.6 m) past the
	# ridge (~14 m) across the full 40 m footprint.
	var roof := false
	for aabb in _group_aabbs(group):
		if aabb.position.y >= 8.5 and aabb.end.y >= 14.0 and aabb.size.x >= 30.0:
			roof = true
	check(roof, "hipped roof crowns the 9.6 m walls")
	# Clock turret with finial: the stone batch clears 17 m only where the
	# turret shaft rises off the ridge, and the gold finial tops ~20 m.
	var turret := false
	var finial := false
	for aabb in _group_aabbs(group):
		if aabb.end.y >= 17.0 and aabb.end.y <= 19.0:
			turret = true
		if aabb.end.y >= 19.0 and aabb.size.x <= 2.0:
			finial = true
	check(turret, "clock turret rises above the ridge")
	check(finial, "finial crowns the turret")
	# Portico: a stone batch running from the ground along the south face.
	var portico := false
	for aabb in _group_aabbs(group):
		if aabb.position.y <= 1.0 and aabb.end.y >= 8.0 and aabb.size.x >= 24.0:
			portico = true
	check(portico, "south portico columns rise from the ground toward the park")
	# Turret clock: a thin dark disk batch on the turret's south face.
	var clock := false
	for aabb in _group_aabbs(group):
		if aabb.position.y >= 13.0 and aabb.end.y <= 17.5 and aabb.size.y >= 1.4 and aabb.size.z <= 0.5:
			clock = true
	check(clock, "turret clock face sits on the ridge turret")


func _load_stage_b() -> Dictionary:
	var path := "res://sydney/world/stage_b/world.json"
	if not FileAccess.file_exists(path):
		return {}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {}
	var json := JSON.new()
	if json.parse(file.get_as_text()) != OK:
		return {}
	var parsed = json.data
	return parsed if typeof(parsed) == TYPE_DICTIONARY else {}
