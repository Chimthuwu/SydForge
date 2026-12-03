extends SceneTree

## Regression checks for the Customs House authored landmark (fourth step of
## the landmark-depth brief, DECISION 5e831ef): the Circular Quay spawn's
## missing classical silhouette keeps its real OSM footprint (way/351374509,
## embedded because Stage B carries no row for it) with walk-blocking
## collision, and raises the pedimented portico + iron-lace balustrade +
## clock cupola silhouette the generic shell never had.

const Landmarks := preload("res://sydney/cbd/cbd_landmarks.gd")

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
	var landmarks = Landmarks.new()
	var world := _load_stage_b()
	landmarks.build(world)

	var customs: Node = landmarks.get_node_or_null("CustomsHouse")
	check(customs != null, "Customs House landmark group builds")
	check(bool(landmarks.stats.get("customsHouse", false)), "landmark stats report the Customs House")

	_check_osm_mass(customs)
	_check_silhouette(customs)

	landmarks.free()
	print("RESULT: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


## The authored mass is identified by its unique sandstone tint batch spanning
## the real footprint; the collision body must exist on the same group.
func _check_osm_mass(group: Node) -> void:
	if group == null:
		check(false, "customs house group exists for the mass check")
		return
	var body := group.get_node_or_null("LandmarkCollision")
	check(body != null and body is StaticBody3D, "Customs House has walk-blocking collision on its footprint")
	var mass := false
	for child in group.get_children():
		if not child is MeshInstance3D:
			continue
		var instance := child as MeshInstance3D
		var material := instance.mesh.surface_get_material(0) if instance.mesh != null and instance.mesh.get_surface_count() > 0 else null
		if material == null or not material is StandardMaterial3D:
			continue
		if not (material as StandardMaterial3D).albedo_color.is_equal_approx(Color("cbb08d")):
			continue
		var aabb := instance.get_aabb()
		# Real ring bbox: x 240.0..288.3, z -1220.8..-1176.3 (48 x 44 m).
		if aabb.size.x >= 42.0 and aabb.size.z >= 40.0 and aabb.size.y >= 19.0:
			mass = true
	check(mass, "Customs House keeps its real OSM footprint as an authored mass")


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
		check(false, "customs house group exists for the silhouette check")
		return
	# The real footprint is x 240..288, z -1221..-1176; nothing of the landmark
	# may spill past its quay block onto Alfred Street or the station approach.
	var all: AABB = AABB()
	var first := true
	for aabb in _group_aabbs(group):
		if first:
			all = aabb
			first = false
		else:
			all = all.merge(aabb)
	check(all.position.x >= 232.0 and all.end.x <= 296.0 and all.position.z >= -1228.0 and all.end.z <= -1168.0,
		"Customs House stays on its mapped quay block")
	# Portico: the light-stone batch starts on the ground (columns) and carries
	# the entablature/cornice up past the entrance recess at the quay face.
	var portico := false
	for aabb in _group_aabbs(group):
		if aabb.position.y <= 0.2 and aabb.end.y >= 13.0 and aabb.size.x >= 20.0:
			portico = true
	check(portico, "quay portico columns rise from the ground toward Circular Quay")
	# Pediment: its own tint batch over the portico, apex ~19.2 m (below the
	# 20 m wall line, as the real two-storey portico reads).
	var pediment := false
	for child in group.get_children():
		if not child is MeshInstance3D:
			continue
		var instance := child as MeshInstance3D
		var material := instance.mesh.surface_get_material(0) if instance.mesh != null and instance.mesh.get_surface_count() > 0 else null
		if material == null or not material is StandardMaterial3D:
			continue
		if not (material as StandardMaterial3D).albedo_color.is_equal_approx(Landmarks.PEDIMENT_STONE):
			continue
		var aabb := instance.get_aabb()
		if aabb.size.x >= 14.0 and aabb.position.y >= 15.0 and aabb.end.y >= 18.6 and aabb.end.y <= 20.0:
			pediment = true
	check(pediment, "triangular pediment crowns the portico entablature")
	# Iron-lace balustrade: a thin metal batch ringing the 20 m roof, spanning
	# nearly the full footprint (posts from 20.0, top rail to 21.25).
	var balustrade := false
	for aabb in _group_aabbs(group):
		if aabb.position.y >= 19.5 and aabb.end.y <= 22.0 and aabb.size.x >= 44.0 and aabb.size.z >= 40.0:
			balustrade = true
	check(balustrade, "iron-lace balustrade rings the flat roof")
	# Clock cupola: a slate band (dome + clock hands) and a gold finial above
	# the roof, plus a thin dark clock disk on the cupola's quay face.
	var dome := false
	var finial := false
	var clock := false
	for aabb in _group_aabbs(group):
		if aabb.position.y >= 21.0 and aabb.end.y >= 24.5 and aabb.size.x >= 3.0:
			dome = true
		if aabb.end.y >= 25.0 and aabb.end.y <= 27.0 and aabb.size.x <= 0.5:
			finial = true
		if aabb.position.y >= 20.0 and aabb.end.y <= 23.5 and aabb.size.z <= 0.6 and aabb.size.x >= 1.5:
			clock = true
	check(dome, "cupola dome rises over the roof balustrade")
	check(finial, "gold finial crowns the cupola")
	check(clock, "cupola clock face sits on the quay side")
	# Inscription: the label node exists and reads the real name.
	var label: Label3D = null
	for child in group.get_children():
		if child is Label3D:
			label = child
			break
	check(label != null and label.text.contains("CUSTOMS HOUSE"), "CUSTOMS HOUSE inscription faces the quay")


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
