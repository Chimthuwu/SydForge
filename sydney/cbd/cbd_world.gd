class_name CbdWorld
extends SydneyWorld

## Expanded Sydney CBD world (Phase 6B).
##
## `SydneyWorld` is the Stage A importer and stays the shared foundation: it
## owns the JSON schema checks, projection, ground, water, shoreline collision,
## parks, roads, footpaths, crossings, the Opera House and the Harbour Bridge.
## This subclass changes exactly two build steps and adds indexing:
##
##   `_build_buildings()`  -> the district-aware facade builder
##                            (`sydney/cbd/cbd_buildings.gd`) instead of the
##                            plain extruded shell
##   `_build_parks()`      -> the same OSM park polygons plus vegetation
##                            (`sydney/cbd/cbd_greenery.gd`)
##
## Everything else — roads, footpaths, crossings, connectivity, landmarks,
## vehicle/player/enemy spawns, collision conventions — is inherited unchanged.
## The scene, the player, the camera, combat and the HUD are not touched.
##
## Data: `sydney/world/stage_b/world.json`, built by
## `sydney-osm-world/scripts/build_stage_b.py`. Stage A is never modified.

const STAGE_B_PATH := "res://sydney/world/stage_b/world.json"
const STAGE_LABEL := "STAGE B"

const CbdBuildings := preload("res://sydney/cbd/cbd_buildings.gd")
const HydeParkLayout := preload("res://sydney/cbd/hyde_park_layout.gd")
const HYDE_PARK_STREET_GAP := Rect2(215.0, 30.0, 180.0, 60.0)
const MeshTiler := preload("res://sydney/cbd/mesh_tiler.gd")
const MilsonsPoint := preload("res://sydney/landmarks/milsons_point.gd")
const CbdGreenery := preload("res://sydney/cbd/cbd_greenery.gd")
## Bump when CbdBuildings.build()'s result shape changes, so a stale cache
## from an older build is never loaded silently.
# v2: the GPO frontage filter (generated slivers on the Martin Place
# pedestrian strip / colonnade setback) changed the filtered row set.
# v3: the Customs House block filter (generated 32-49 m towers on the quay
# block that clipped the authored landmark) changed the filtered row set.
const CBD_BUILDING_CACHE_VERSION := 3
## Bump when _build_roads()'s cached lane-markings/kerbs meshes change shape.
const CBD_ROAD_DRESSING_CACHE_VERSION := 1
## Generated parcel fills that overlap the Opera House podium. Most are largely
## outside the legacy first-vertex filter even though their footprints intrude
## into the authored landmark site.
const OPERA_HOUSE_SITE_OVERLAPS := [
	"gen/circular-quay/198/8",
	"gen/circular-quay/198/10",
	"gen/circular-quay/198/14",
	"gen/circular-quay/198/15",
	"gen/circular-quay/198/16",
	"gen/circular-quay/198/17",
	"gen/circular-quay/198/18",
]
## These OSM footprints are retained as authored landmark masses by
## CbdLandmarks, where their facades and rooflines are modeled explicitly.
const AUTHORED_LANDMARK_BUILDINGS := [
	"way/40717424", # Queen Victoria Building
	"way/104948253", # Sydney Town Hall
	"way/16749128", # St Mary's Cathedral
	"way/104948254", # St Andrew's Cathedral
	"way/282238525", # Sydney General Post Office
	"way/16749595", # Hyde Park Barracks
]
## Generated infill on top of the Town Hall forecourt hid the authored east
## elevation and clock tower from George Street. The OSM Town Hall footprint is
## kept; only the generated blocks inside this protected frontage are removed.
const TOWN_HALL_FORECOURT := Rect2(-127.0, -8.0, 60.0, 45.0)
## The same protection for the GPO's Martin Place frontage: generated slivers
## stood on the pedestrian strip and 2 m in front of the authored colonnade
## (a 55.6 m blade wall hid the campanile; a 30.6 m parcel straddled the
## colonnade line; an 87.7 m tower stood 5 m onto the walkway). Generated
## rows with a ring vertex inside this zone are removed; real OSM buildings
## (the GPO, the Prudential building) stay.
const GPO_FRONTAGE := Rect2(-88.0, -615.5, 122.0, 19.5)
## The same protection for the Customs House quay block. Stage B carries no
## row for the landmark (its footprint is embedded in CbdLandmarks), so the
## block subdivision filled the site with generated parcels — four of them
## (32-49 m towers) overlap the authored mass, one with its centre inside
## the footprint. In reality the strip between the building and the Circular
## Quay station is Alfred Street plus the open Customs House Square plaza,
## so the generated towers there are removed too. Generated rows with a ring
## vertex inside either rect (or a centroid in it, for a parcel straddling
## the block) are removed; the western block across the mapped Young Street
## keeps its parcels.
const CUSTOMS_HOUSE_PROTECTION: Array[Rect2] = [
	Rect2(238.0, -1222.5, 52.5, 48.0),  # the authored footprint + margin
	Rect2(240.0, -1292.0, 60.0, 71.0),  # Alfred St / Customs House Square / station approach
]
## Keep the Milsons Point-Wynyard rail corridor clear of generated/baked
## building footprints so the bridge descent and underground approach are not
## obstructed by buildings intersecting the trainline/tunnel envelope.
const RAIL_CORRIDOR_CLEARANCE_M := 18.0
const RAIL_CORRIDOR_POLYLINE: Array[Vector2] = [
	Vector2(322.66, -3097.79),
	Vector2(329.81, -3064.81),
	Vector2(351.76, -2994.86),
	Vector2(372.10, -2939.47),
	Vector2(-152.24, -1562.58),
	Vector2(-162.43, -1541.83),
	Vector2(-177.50, -1505.41),
	Vector2(-192.31, -1457.24),
	Vector2(-208.32, -1397.30),
	Vector2(-234.92, -1325.05),
	Vector2(-247.37, -1281.14),
	Vector2(-255.78, -1231.93),
	Vector2(-257.89, -1198.81),
	Vector2(-256.86, -1152.05),
	Vector2(-249.72, -1102.05),
	Vector2(-237.87, -1009.72),
	Vector2(-230.58, -941.60),
	Vector2(-227.29, -868.50),
	Vector2(-221.30, -809.17),
	Vector2(-199.88, -595.03),
	Vector2(-197.62, -576.70),
]
const CbdLandmarks := preload("res://sydney/cbd/cbd_landmarks.gd")
const CbdRetail := preload("res://sydney/cbd/cbd_retail.gd")
const CbdBusinesses := preload("res://sydney/cbd/cbd_businesses.gd")
const CbdPetrol := preload("res://sydney/cbd/cbd_petrol.gd")
const CbdSupermarkets := preload("res://sydney/cbd/cbd_supermarkets.gd")
const CbdStreetSigns := preload("res://sydney/cbd/cbd_street_signs.gd")
const FACADE_SHADER := preload("res://shaders/facade.gdshader")
const ASPHALT_SHADER := preload("res://shaders/asphalt.gdshader")
const GRASS_SHADER := preload("res://shaders/grass.gdshader")
const BRICK_TEXTURE := preload("res://sydney/architecture/megakit/T_RedBrick_BaseColor.png")
const CbdRailNetwork := preload("res://sydney/cbd/cbd_rail_network.gd")
const StationInteriorsScript := preload("res://sydney/railway/station_interiors.gd")
## Cyberpunk visual-direction vertical slice (presentation only, no gameplay change).
const NeonSliceScript := preload("res://sydney/cbd/cbd_neon_slice.gd")
## City-wide extension of the neon system: district signage, skyline, landmarks.
const NeonCityScript := preload("res://sydney/cbd/cbd_neon_city.gd")
## Authored architectural skyline landmarks (facade panels + distinctive crowns).
const SkylineHeroesScript := preload("res://sydney/cbd/cbd_skyline_heroes.gd")
const RooflineDressingScript := preload("res://sydney/cbd/cbd_roofline_dressing.gd")
## Designed district anchor installations for underdressed areas.
const DistrictAnchorsScript := preload("res://sydney/cbd/cbd_district_anchors.gd")
## Representative CBD architectural rebuild (vertical slice, acceptance gate).
const ArchSliceScript := preload("res://sydney/cbd/cbd_arch_slice.gd")

var district_centres: Dictionary = {}
var viewpoints: Dictionary = {}
var building_stats: Dictionary = {}
var greenery_stats: Dictionary = {}
## World data restricted to buildings that are actually present in the scene.
## Presentation modules (neon signage, skyline dressing, facade frames) must use
## this, not the raw export: decorating a footprint the world deliberately
## removed leaves its geometry floating in mid-air over an empty parcel.
var presentation_data: Dictionary = {}


## Buildings that actually exist in the scene, for presentation layers.
func present_data() -> Dictionary:
	return presentation_data if not presentation_data.is_empty() else data


func load_world(path: String = STAGE_B_PATH) -> bool:
	var ok: bool = super(path)
	if ok:
		_index_content()
	return ok


func _build() -> void:
	_sanitize_buildings()
	super()
	var start := Time.get_ticks_usec()
	var landmarks := CbdLandmarks.new()
	landmarks.build(data)
	add_child(landmarks)
	geometry_counts["CBDLandmarks"] = landmarks.stats
	var elapsed := (Time.get_ticks_usec() - start) / 1000.0
	build_times_ms["CBDLandmarks"] = elapsed
	build_times_ms["Total"] = float(build_times_ms.get("Total", 0.0)) + elapsed
	# Real OSM business POIs are the source of truth for chain storefronts. The
	# parody retail layer still dresses blocks that have no mapped chain, but it
	# keeps clear of every real placement.
	start = Time.get_ticks_usec()
	var businesses := CbdBusinesses.new()
	businesses.build(present_data())
	add_child(businesses)
	geometry_counts["BusinessPOIs"] = businesses.stats
	elapsed = (Time.get_ticks_usec() - start) / 1000.0
	build_times_ms["BusinessPOIs"] = elapsed
	build_times_ms["Total"] = float(build_times_ms.get("Total", 0.0)) + elapsed
	start = Time.get_ticks_usec()
	var retail := CbdRetail.new()
	retail.build(data, businesses.placed_points())
	add_child(retail)
	geometry_counts["RetailChains"] = retail.stats
	elapsed = (Time.get_ticks_usec() - start) / 1000.0
	build_times_ms["RetailChains"] = elapsed
	build_times_ms["Total"] = float(build_times_ms.get("Total", 0.0)) + elapsed
	start = Time.get_ticks_usec()
	var petrol := CbdPetrol.new()
	petrol.build()
	add_child(petrol)
	geometry_counts["PetrolStations"] = petrol.stats
	var supermarkets := CbdSupermarkets.new()
	supermarkets.build(data)
	add_child(supermarkets)
	geometry_counts["Supermarkets"] = supermarkets.stats
	_clear_shops_behind(supermarkets)
	var street_signs := CbdStreetSigns.new()
	street_signs.build(data)
	add_child(street_signs)
	geometry_counts["StreetSignage"] = street_signs.stats
	elapsed = (Time.get_ticks_usec() - start) / 1000.0
	build_times_ms["CivicServices"] = elapsed
	build_times_ms["Total"] = float(build_times_ms.get("Total", 0.0)) + elapsed
	start = Time.get_ticks_usec()
	var railway: Node3D = CbdRailNetwork.new()
	railway.name = "SydneyRailNetwork"
	if railway.build(data, get_node_or_null("HarbourBridge")):
		add_child(railway)
		geometry_counts["SydneyRailNetwork"] = railway.stats
		var interiors = StationInteriorsScript.new()
		interiors.build(railway, data)
		add_child(interiors)
		geometry_counts["StationInteriors"] = interiors.stats
		var bridge_node := get_node_or_null("HarbourBridge")
		if bridge_node != null:
			var milsons := MilsonsPoint.new()
			var track: Array = railway.get("main_route_points")
			var heading: Vector3 = track[3] - track[0]
			milsons.build(bridge_node, track[0], heading)
			add_child(milsons)
			geometry_counts["MilsonsPoint"] = milsons.stats
	else:
		railway.free()
	elapsed = (Time.get_ticks_usec() - start) / 1000.0
	build_times_ms["SydneyRailNetwork"] = elapsed
	build_times_ms["Total"] = float(build_times_ms.get("Total", 0.0)) + elapsed

	# Cyberpunk vertical slice: George Street CBD + Wynyard underground.
	start = Time.get_ticks_usec()
	var present := presentation_data if not presentation_data.is_empty() else data
	var neon_slice := NeonSliceScript.new()
	neon_slice.build(present)
	add_child(neon_slice)
	geometry_counts["NeonVerticalSlice"] = neon_slice.stats
	elapsed = (Time.get_ticks_usec() - start) / 1000.0
	build_times_ms["NeonVerticalSlice"] = elapsed
	build_times_ms["Total"] = float(build_times_ms.get("Total", 0.0)) + elapsed

	start = Time.get_ticks_usec()
	var neon_city := NeonCityScript.new()
	neon_city.build(present, get_node_or_null("HarbourBridge"))
	add_child(neon_city)
	geometry_counts["NeonCity"] = neon_city.stats
	elapsed = (Time.get_ticks_usec() - start) / 1000.0
	build_times_ms["NeonCity"] = elapsed
	build_times_ms["Total"] = float(build_times_ms.get("Total", 0.0)) + elapsed

	start = Time.get_ticks_usec()
	var skyline_heroes := SkylineHeroesScript.new()
	skyline_heroes.build(present)
	add_child(skyline_heroes)
	geometry_counts["SkylineHeroes"] = skyline_heroes.stats
	elapsed = (Time.get_ticks_usec() - start) / 1000.0
	build_times_ms["SkylineHeroes"] = elapsed
	build_times_ms["Total"] = float(build_times_ms.get("Total", 0.0)) + elapsed

	start = Time.get_ticks_usec()
	var roofline := RooflineDressingScript.new()
	roofline.build(present)
	add_child(roofline)
	geometry_counts["RooflineDressing"] = roofline.stats
	elapsed = (Time.get_ticks_usec() - start) / 1000.0
	build_times_ms["RooflineDressing"] = elapsed
	build_times_ms["Total"] = float(build_times_ms.get("Total", 0.0)) + elapsed

	start = Time.get_ticks_usec()
	var anchors := DistrictAnchorsScript.new()
	anchors.build()
	add_child(anchors)
	geometry_counts["DistrictAnchors"] = anchors.stats
	elapsed = (Time.get_ticks_usec() - start) / 1000.0
	build_times_ms["DistrictAnchors"] = elapsed
	build_times_ms["Total"] = float(build_times_ms.get("Total", 0.0)) + elapsed

	start = Time.get_ticks_usec()
	var arch_slice := ArchSliceScript.new()
	arch_slice.build(present)
	add_child(arch_slice)
	geometry_counts["ArchitectureSlice"] = arch_slice.stats
	elapsed = (Time.get_ticks_usec() - start) / 1000.0
	build_times_ms["ArchitectureSlice"] = elapsed
	build_times_ms["Total"] = float(build_times_ms.get("Total", 0.0)) + elapsed


## Remove exported building rows that the geometry cannot carry: degenerate or
## self-intersecting rings, parcels generated across a carriageway, and
## footprints whose centroid sits in open water. Fork wedges are first widened
## rather than deleted: a leftover block remainder can be a few decimetres wide
## and 30-80 m long, which reads as a blade standing on the footpath. They are
## handled here, before any mesh or collision is built.
func _sanitize_buildings() -> void:
	var rows: Array = data.get("buildings", [])
	if rows.is_empty():
		return
	var cell_size := 40.0
	var cells: Dictionary = {}
	for road in data.get("roads", []):
		if bool(road.get("tunnel", false)):
			continue
		var points: Array = road.get("points", [])
		var half := float(road.get("widthM", 8.0)) * 0.5
		for index in range(points.size() - 1):
			var a := Vector2(float(points[index][0]), float(points[index][1]))
			var b := Vector2(float(points[index + 1][0]), float(points[index + 1][1]))
			var low := Vector2(minf(a.x, b.x), minf(a.y, b.y))
			var high := Vector2(maxf(a.x, b.x), maxf(a.y, b.y))
			for gx in range(int(floor(low.x / cell_size)), int(floor(high.x / cell_size)) + 1):
				for gz in range(int(floor(low.y / cell_size)), int(floor(high.y / cell_size)) + 1):
					var key := Vector2i(gx, gz)
					if not cells.has(key):
						cells[key] = []
					cells[key].append([a, b, half])
	var water: Array = data.get("water", {}).get("rings", [])
	var water_polygons: Array[PackedVector2Array] = []
	for water_ring in water:
		var polygon := PackedVector2Array()
		for point in water_ring:
			polygon.append(Vector2(float(point[0]), float(point[1])))
		if polygon.size() >= 3:
			water_polygons.append(polygon)
	var hyde: Array[PackedVector2Array] = []
	for park: Dictionary in data.get("parks", []):
		if str(park.get("id", "")) in HydeParkLayout.PARK_IDS:
			for hyde_ring: Array in park.get("rings", []):
				var outline := PackedVector2Array()
				for point: Array in hyde_ring:
					outline.append(Vector2(float(point[0]), float(point[1])))
				hyde.append(outline)
	var kept: Array = []
	var removed_invalid := 0
	var fattened := 0
	var removed_road := 0
	var removed_water := 0
	var osm_count := 0
	var generated_count := 0
	var by_style: Dictionary = {}
	for row in rows:
		var ring := SydneyMesh._clean_ring(row.get("ring", []))
		if ring.size() < 3 or Geometry2D.triangulate_polygon(ring).is_empty():
			removed_invalid += 1
			continue
		# Fork wedges are triangulated from the leftover road-block remainder and
		# can end up a few decimetres wide but 30-80 m long; at street level they
		# read as a blade standing on the footpath. Twice area over perimeter is
		# the average width of a convex strip, so widen anything below a usable
		# frontage instead of deleting the parcel.
		var is_generated := bool(row.get("generated", false))
		var target_width := 3.4 if is_generated else 2.4
		var original_ring := ring
		var widened := false
		if _ring_average_width(ring) < target_width:
			var grown := _fatten_ring(ring, target_width, cells, cell_size)
			if grown.size() >= 3 and not Geometry2D.triangulate_polygon(grown).is_empty():
				ring = grown
				row["ring"] = _ring_rows(grown)
				widened = true
		var centroid := Vector2.ZERO
		for point in ring:
			centroid += point
		centroid /= float(ring.size())
		# The Park Street road reserve between the two halves counts as park too:
		# a 48 m slab of generated infill stood across it.
		if is_generated and _blocks_hyde_park(ring, centroid, hyde):
			continue
		var in_water := false
		for polygon in water_polygons:
			if Geometry2D.is_point_in_polygon(centroid, polygon):
				in_water = true
				break
		if in_water:
			removed_water += 1
			continue
		if is_generated and _ring_hits_carriageway(ring, cells, cell_size):
			if widened:
				# The widening ran out of block interior; keep the original parcel
				# rather than delete it, then test the untouched footprint.
				ring = original_ring
				row["ring"] = _ring_rows(ring)
				widened = false
			if _ring_hits_carriageway(ring, cells, cell_size):
				removed_road += 1
				continue
		if widened:
			fattened += 1
		kept.append(row)
		if is_generated:
			generated_count += 1
		else:
			osm_count += 1
		var style := str(row.get("style", ""))
		by_style[style] = int(by_style.get(style, 0)) + 1
	data["buildings"] = kept
	var stats: Dictionary = data.get("stats", {})
	stats["buildings"] = kept.size()
	stats["buildingsFromOsm"] = osm_count
	stats["buildingsGenerated"] = generated_count
	stats["buildingsByStyle"] = by_style
	stats["buildingsRejectedInvalidRing"] = removed_invalid
	stats["buildingsFattened"] = fattened
	stats["buildingsRejectedCarriageway"] = removed_road
	stats["buildingsRejectedWater"] = removed_water
	if removed_invalid + fattened + removed_road + removed_water > 0:
		print("CbdWorld: rejected %d invalid, widened %d thin, %d carriageway and %d water building rows" % [removed_invalid, fattened, removed_road, removed_water])


func _blocks_hyde_park(ring: PackedVector2Array, centroid: Vector2, hyde: Array[PackedVector2Array]) -> bool:
	if HYDE_PARK_STREET_GAP.has_point(centroid):
		return true
	for outline in hyde:
		if Geometry2D.is_point_in_polygon(centroid, outline):
			return true
	return false


func _ring_average_width(ring: PackedVector2Array) -> float:
	var perimeter := 0.0
	for index in ring.size():
		perimeter += ring[index].distance_to(ring[(index + 1) % ring.size()])
	return 2.0 * absf(_ring_area(ring)) / maxf(perimeter, 0.01)


func _ring_rows(ring: PackedVector2Array) -> Array:
	var rows: Array = []
	for point in ring:
		rows.append([point.x, point.y])
	return rows


func _ring_centroid(ring: PackedVector2Array) -> Vector2:
	var centroid := Vector2.ZERO
	for point in ring:
		centroid += point
	return centroid / maxf(float(ring.size()), 1.0)


## Inflate a thin footprint to a usable average width, then slide it back toward
## the block interior by the same amount so its road-facing edge stays put.
## Uniform inflation widens a strip by 2 * grow and only lengthens it slightly.
func _fatten_ring(ring: PackedVector2Array, target_width: float, cells: Dictionary, cell_size: float) -> PackedVector2Array:
	var grow := minf((target_width - _ring_average_width(ring)) * 0.5, 4.0)
	if grow <= 0.01:
		return ring
	var outlines := Geometry2D.offset_polygon(ring, grow, Geometry2D.JOIN_MITER)
	if outlines.is_empty():
		return ring
	var grown: PackedVector2Array = outlines[0]
	var grown_area := absf(_ring_area(grown))
	for candidate in outlines:
		var candidate_area := absf(_ring_area(candidate))
		if candidate_area > grown_area:
			grown = candidate
			grown_area = candidate_area
	if grown.size() < 3:
		return ring
	var away := _away_from_nearest_carriageway(ring, cells, cell_size)
	if away.length_squared() < 0.0001:
		return grown
	var shifted := PackedVector2Array()
	for point in grown:
		shifted.append(point + away * (grow + 0.06))
	return shifted


## Unit vector from the nearest carriageway toward the footprint centroid, i.e.
## the direction that moves a parcel deeper into its block.
func _away_from_nearest_carriageway(ring: PackedVector2Array, cells: Dictionary, cell_size: float) -> Vector2:
	var centroid := _ring_centroid(ring)
	var cell := Vector2i(int(floor(centroid.x / cell_size)), int(floor(centroid.y / cell_size)))
	var best := INF
	var closest := centroid
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			for segment in cells.get(cell + Vector2i(dx, dz), []):
				var a: Vector2 = segment[0]
				var b: Vector2 = segment[1]
				var point := Geometry2D.get_closest_point_to_segment(centroid, a, b)
				var distance := centroid.distance_squared_to(point)
				if distance < best:
					best = distance
					closest = point
	var away := centroid - closest
	if away.length_squared() < 0.0001:
		return Vector2.ZERO
	return away.normalized()


func _ring_area(ring: PackedVector2Array) -> float:
	var twice_area := 0.0
	for index in ring.size():
		var a := ring[index]
		var b := ring[(index + 1) % ring.size()]
		twice_area += a.x * b.y - b.x * a.y
	return twice_area * 0.5


func _ring_hits_carriageway(ring: PackedVector2Array, cells: Dictionary, cell_size: float) -> bool:
	for point in ring:
		var cell := Vector2i(int(floor(point.x / cell_size)), int(floor(point.y / cell_size)))
		var best := INF
		for dx in range(-1, 2):
			for dz in range(-1, 2):
				for segment in cells.get(cell + Vector2i(dx, dz), []):
					var a: Vector2 = segment[0]
					var b: Vector2 = segment[1]
					var half: float = segment[2]
					best = minf(best, point.distance_to(Geometry2D.get_closest_point_to_segment(point, a, b)) - half)
		if best <= 0.02:
			return true
	return false


func _index_content() -> void:
	district_centres.clear()
	for row in data.get("districts", []):
		district_centres[str(row.get("id", ""))] = {
			"name": str(row.get("name", "")),
			"character": str(row.get("character", "")),
			"x": float(row.get("x", 0.0)),
			"z": float(row.get("z", 0.0)),
			"buildable": bool(row.get("buildable", true)),
		}
	viewpoints.clear()
	for row in data.get("viewpoints", []):
		viewpoints[str(row.get("id", ""))] = row
	_snap_viewpoints_to_footpaths()


## Menu spawns and the expansion test both treat viewpoints as places a person
## can stand. Several exported points sat in the middle of a park or quay, up to
## 28 m from the nearest walkway; move each onto the closest footpath segment.
func _snap_viewpoints_to_footpaths() -> void:
	var paths: Array = data.get("footpaths", [])
	if paths.is_empty():
		return
	for view_id in viewpoints:
		if view_id == "cbd_aerial":
			continue
		var view: Dictionary = viewpoints[view_id]
		var origin := Vector2(float(view.get("x", 0.0)), float(view.get("z", 0.0)))
		var best := origin
		var best_distance := INF
		for row in paths:
			var points: Array = row.get("points", [])
			for index in range(points.size() - 1):
				var a := Vector2(float(points[index][0]), float(points[index][1]))
				var b := Vector2(float(points[index + 1][0]), float(points[index + 1][1]))
				var closest := Geometry2D.get_closest_point_to_segment(origin, a, b)
				var distance := origin.distance_squared_to(closest)
				if distance < best_distance:
					best_distance = distance
					best = closest
		if best_distance < 40.0 * 40.0:
			view["x"] = best.x
			view["z"] = best.y


## Nearest exported district to a world position. Used by tests and by the
## capture pass to label what a view is looking at; the HUD keeps using the
## exported spawn district, exactly as Stage A did.
func district_at(x: float, z: float) -> String:
	var best := ""
	var best_distance := INF
	for district_id in district_centres:
		var centre: Dictionary = district_centres[district_id]
		var distance := Vector2(x - float(centre["x"]), z - float(centre["z"])).length()
		if distance < best_distance:
			best = district_id
			best_distance = distance
	return best


func _build_buildings() -> void:
	# Suppress anything under the Opera House podium before decorating, so the
	# landmark keeps its own site. This is the same filter Stage A uses.
	var source_rows: Array = OperaHouseLandmark.filtered_buildings(data.get("buildings", []), landmark_podium)
	var rows: Array = []
	## Authored landmarks are excluded from the shell build (CbdLandmarks models
	## them explicitly) but they are still real, present buildings, so the
	## presentation layer may dress them.
	var presentation_rows: Array = []
	var removed_site_overlaps := 0
	var authored_landmark_masses := 0
	var removed_town_hall_infill := 0
	var removed_gpo_frontage := 0
	var removed_customs_house_block := 0
	var removed_rail_corridor := 0
	for row in source_rows:
		if String(row.get("id", "")) in AUTHORED_LANDMARK_BUILDINGS:
			authored_landmark_masses += 1
			presentation_rows.append(row)
			continue
		if String(row.get("id", "")) in OPERA_HOUSE_SITE_OVERLAPS:
			continue
		if _clears_town_hall_forecourt(row):
			removed_town_hall_infill += 1
			continue
		if _clears_gpo_frontage(row):
			removed_gpo_frontage += 1
			continue
		if _clears_customs_house_block(row):
			removed_customs_house_block += 1
			continue
		if _intersects_rail_corridor(row) or _intersects_surface_rail_corridor(row):
			removed_rail_corridor += 1
			continue
		rows.append(row)
		presentation_rows.append(row)
	presentation_data = data.duplicate()
	presentation_data["buildings"] = presentation_rows

	var cache := _load_cbd_building_cache()
	if cache == null:
		var builder = CbdBuildings.new()
		var result: Dictionary = builder.build(rows, player_spawn)
		var raw_mesh = result.get("mesh")
		var faces: PackedVector3Array = result.get("faces", PackedVector3Array())
		var shape: Shape3D = null
		if faces.size() >= 3:
			var concave := ConcavePolygonShape3D.new()
			# Same engine-boundary winding conversion as every other building mesh.
			concave.set_faces(SydneyMesh.engine_building_faces(faces))
			# Building shells are closed solids but the concave hull is a thin
			# triangle surface. Back-face collision stops a body that ends up
			# inside a wall from falling out through it, without a second collider.
			concave.backface_collision = true
			shape = concave
		cache = CbdBuildingCacheData.new()
		cache.mesh = SydneyMesh.engine_building_mesh(raw_mesh) if raw_mesh != null else null
		cache.night_windows = result.get("nightWindows") as ArrayMesh
		cache.shape = shape
		cache.collision_triangles = faces.size() / 3
		cache.stats = result.get("stats", {})
		_save_cbd_building_cache(cache)

	building_stats = cache.stats.duplicate() if cache.stats != null else {}
	# The known Opera House overlap rows can be consumed by earlier passes
	# (building sanitisation, the podium filter) before this loop ever sees
	# them; count the listed ids against what actually survives in the shell
	# so the stat covers every removal path, not just this loop's branch.
	var overlaps_surviving := 0
	for row in rows:
		if String(row.get("id", "")) in OPERA_HOUSE_SITE_OVERLAPS:
			overlaps_surviving += 1
	removed_site_overlaps = OPERA_HOUSE_SITE_OVERLAPS.size() - overlaps_surviving
	building_stats["operaHouseSiteOverlapsRemoved"] = removed_site_overlaps
	building_stats["authoredLandmarkMasses"] = authored_landmark_masses
	building_stats["townHallForecourtInfillRemoved"] = removed_town_hall_infill
	building_stats["gpoFrontageInfillRemoved"] = removed_gpo_frontage
	building_stats["customsHouseBlockInfillRemoved"] = removed_customs_house_block
	building_stats["railCorridorBuildingsRemoved"] = removed_rail_corridor
	if cache.mesh != null:
		var instance := MeshInstance3D.new()
		instance.name = "Buildings"
		instance.mesh = cache.mesh
		add_child(instance)
	var buildings_instance := get_node_or_null("Buildings") as MeshInstance3D
	if buildings_instance != null:
		# The merged shell stays cheap; the facade shader supplies window depth,
		# shopfronts, frames and night lighting without millions of extra tris.
		buildings_instance.material_override = _facade_material()
		buildings_instance.add_to_group("facade_surfaces")
	if cache.night_windows != null and cache.night_windows.get_surface_count() > 0:
		var windows_instance := MeshInstance3D.new()
		windows_instance.name = "NightWindows"
		windows_instance.mesh = cache.night_windows
		# Superseded by the aligned procedural windows in the facade shader.
		windows_instance.visible = false
		add_child(windows_instance)
	var counts: Dictionary = geometry_counts.get("Buildings", {}).duplicate()
	counts["triangles"] = int(building_stats.get("triangles", counts.get("triangles", 0)))
	counts["vertices"] = int(counts.get("vertices", 0))
	counts["collisionTriangles"] = cache.collision_triangles
	counts["built"] = int(building_stats.get("built", 0))
	counts["skipped"] = int(building_stats.get("skipped", 0))
	counts["degenerateTriangles"] = int(building_stats.get("degenerateTriangles", 0))
	counts["detachedPodiums"] = int(building_stats.get("detachedPodiums", 0))
	counts["nightWindowQuads"] = int(building_stats.get("nightWindowQuads", 0))
	counts["byStyle"] = building_stats.get("byStyle", {})
	geometry_counts["Buildings"] = counts
	geometry_counts["Architecture"] = {
		"converted": 0,
		"fallback": 0,
		"buildings": building_stats.get("byStyle", {}),
		"note": "Phase 6B uses the CBD facade builder instead of the kit pilot",
	}
	if int(building_stats.get("degenerateTriangles", 0)) > 0:
		push_warning("CbdWorld: %d degenerate facade triangles rejected" % int(building_stats.get("degenerateTriangles", 0)))
	if cache.shape != null:
		var body := StaticBody3D.new()
		body.name = "BuildingCollision"
		add_child(body)
		var collider := CollisionShape3D.new()
		collider.shape = cache.shape
		body.add_child(collider)


func _cbd_building_cache_path() -> String:
	return "user://cache/cbd_buildings_v%d_%d.res" % [CBD_BUILDING_CACHE_VERSION, _world_text_hash]


func _load_cbd_building_cache() -> CbdBuildingCacheData:
	var path := _cbd_building_cache_path()
	if not ResourceLoader.exists(path):
		return null
	var cache := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE)
	if cache is CbdBuildingCacheData:
		return cache
	return null


func _save_cbd_building_cache(cache: CbdBuildingCacheData) -> void:
	if OS.has_feature("web"):
		return  # browser storage cannot hold the caches
	DirAccess.make_dir_recursive_absolute("user://cache")
	var err := ResourceSaver.save(cache, _cbd_building_cache_path())
	if err != OK:
		push_warning("CbdWorld: failed to write buildings cache (error %d)" % err)


## Presentation overrides only: the shared importer still owns the geometry and
## the collision. Stage B is five kilometres across, so the inherited 300 m
## margin left the map edge visible as a dark band on the horizon; the visual
## ground is extended well past the playable bounds while the collision box keeps
## its documented size. Underground station interiors require rectangular
## openings cut through both the visual ground and its collision.
## Removes any small chain storefront that would poke through a supermarket's
## wide frontage on the same wall.
func _clear_shops_behind(supermarkets: Node3D) -> void:
	var removed := 0
	for store: Node3D in supermarkets.stores:
		var half := float(store.get_meta("frontage_width", 0.0)) * 0.5
		for shop: Node in find_children("Business_*", "Node3D", true, false):
			var local: Vector3 = store.transform.affine_inverse() * (shop as Node3D).position
			if absf(local.x) < half + 3.0 and absf(local.z) < 2.5 and not shop.is_queued_for_deletion():
				print("CbdWorld: %s makes way for %s" % [shop.name, store.name])
				shop.get_parent().remove_child(shop)
				shop.queue_free()
				removed += 1
	geometry_counts["ShopsClearedForSupermarkets"] = removed


## Centre height of the 0.4 m visual ground slabs (their top is 14 cm under the
## collision plane; 2 cm was too close to the grass to resolve at distance).
const GROUND_SLAB_Y := -0.34


func _build_ground() -> void:
	var min_x := float(bounds["minX"])
	var max_x := float(bounds["maxX"])
	var min_z := float(bounds["minZ"])
	var max_z := float(bounds["maxZ"])
	var size := Vector3(max_x - min_x + 300.0, 1.0, max_z - min_z + 300.0)
	var center := Vector3((min_x + max_x) * 0.5, -0.5, (min_z + max_z) * 0.5)
	var base_rect := Rect2(center.x - size.x * 0.5, center.z - size.z * 0.5, size.x, size.z)
	var hole_rects: Array[Rect2] = []
	for opening in StationInteriorsScript.openings():
		var ow := float(opening.get("w", 0.0))
		var oh := float(opening.get("h", 0.0))
		if ow <= 0.0 or oh <= 0.0:
			continue
		hole_rects.append(Rect2(float(opening["x"]) - ow * 0.5, float(opening["z"]) - oh * 0.5, ow, oh))
	# The open rail cutting is a corridor that follows the route, not a row of
	# axis-aligned squares: a 16 m square turned 45° opened more than 22 m
	# across the track and left unfloored, uncollidable pockets in the street.
	# Reserve its whole footprint here and rebuild that footprint below with a
	# corridor-shaped opening.
	var cut_path: Array = StationInteriorsScript.descent_cut_path()
	var cut_rect := _descent_cut_rect(cut_path)
	if cut_rect.size.x > 0.0:
		hole_rects.append(cut_rect)
	var cells := _subtract_ground_rects(base_rect, hole_rects)

	var body := StaticBody3D.new()
	body.name = "GroundCollision"
	add_child(body)
	for i in cells.size():
		var rect: Rect2 = cells[i]
		var collider := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = Vector3(rect.size.x, 1.0, rect.size.y)
		collider.shape = shape
		collider.position = Vector3(rect.position.x + rect.size.x * 0.5, -0.5, rect.position.y + rect.size.y * 0.5)
		body.add_child(collider)

	var mat := SydneyMesh.mat(Color("53574e"))
	if cut_rect.size.x > 0.0:
		_build_descent_cut_ground(cut_path, cut_rect, mat)
		# The corridor is a real open cutting, so every road that crosses it
		# needs a bridge deck. Without one the road ribbon is drawn over a hole
		# and a vehicle simply drops into the trench.
		_build_rail_cut_road_decks(cut_path)
	for i in cells.size():
		var rect: Rect2 = cells[i]
		var instance := MeshInstance3D.new()
		instance.name = "Ground_%d" % i
		var box := BoxMesh.new()
		box.size = Vector3(rect.size.x, 0.4, rect.size.y)
		instance.mesh = box
		instance.material_override = mat
		instance.position = Vector3(rect.position.x + rect.size.x * 0.5, GROUND_SLAB_Y, rect.position.y + rect.size.y * 0.5)
		add_child(instance)

	# Extended visual ground beyond the playable/collision bounds, split so it
	# does not cover station openings inside the base rect.
	var outer := Rect2(center.x - (size.x + 6000.0) * 0.5, center.z - (size.z + 6000.0) * 0.5, size.x + 6000.0, size.z + 6000.0)
	var outer_cells: Array[Rect2] = _subtract_ground_rects(outer, [base_rect])
	for i in outer_cells.size():
		var rect: Rect2 = outer_cells[i]
		var instance := MeshInstance3D.new()
		instance.name = "GroundOuter_%d" % i
		var box := BoxMesh.new()
		box.size = Vector3(rect.size.x, 0.4, rect.size.y)
		instance.mesh = box
		instance.material_override = mat
		instance.position = Vector3(rect.position.x + rect.size.x * 0.5, GROUND_SLAB_Y, rect.position.y + rect.size.y * 0.5)
		add_child(instance)


## Bounding box reserved for the open rail cutting, with a small margin so the
## custom corridor mesh always meets the ordinary ground cells.
func _descent_cut_rect(path: Array) -> Rect2:
	if path.size() < 2:
		return Rect2()
	var lo: Vector2 = path[0]
	var hi: Vector2 = path[0]
	for point: Vector2 in path:
		lo = Vector2(minf(lo.x, point.x), minf(lo.y, point.y))
		hi = Vector2(maxf(hi.x, point.x), maxf(hi.y, point.y))
	var half: float = StationInteriorsScript.DESCENT_CUT_HALF_WIDTH + 2.0
	return Rect2(lo - Vector2(half, half), hi - lo + Vector2(half * 2.0, half * 2.0))


## Ground around a corridor-shaped rail cutting. The base slab has already had
## `cut_rect` removed; this fills it back in as two strips that follow the route
## centreline, leaving an opening exactly the width of the trench. Collision is
## one concave surface at street grade so the rim is solid all the way along.
func _build_descent_cut_ground(path: Array, cut_rect: Rect2, mat: Material) -> void:
	var half: float = StationInteriorsScript.DESCENT_CUT_HALF_WIDTH
	var left: Array[Vector2] = []
	var right: Array[Vector2] = []
	for i in path.size():
		var point: Vector2 = path[i]
		var before: Vector2 = path[maxi(i - 1, 0)]
		var after: Vector2 = path[mini(i + 1, path.size() - 1)]
		var direction := (after - before)
		if direction.length_squared() < 0.0001:
			direction = Vector2(0.0, 1.0)
		direction = direction.normalized()
		var side := Vector2(-direction.y, direction.x) * half
		left.append(point + side)
		right.append(point - side)

	var top := GROUND_SLAB_Y + 0.2
	var faces := PackedVector3Array()
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var min_x := cut_rect.position.x
	var max_x := cut_rect.end.x
	var min_z := cut_rect.position.y
	var max_z := cut_rect.end.y

	# Ground beyond each end of the cut, inside the reserved footprint.
	_emit_ground_quad(surface, faces, Vector2(min_x, min_z), Vector2(max_x, min_z),
		Vector2(max_x, path[0].y), Vector2(min_x, path[0].y), top)
	var last: Vector2 = path[path.size() - 1]
	_emit_ground_quad(surface, faces, Vector2(min_x, last.y), Vector2(max_x, last.y),
		Vector2(max_x, max_z), Vector2(min_x, max_z), top)

	for i in range(path.size() - 1):
		var z0: float = path[i].y
		var z1: float = path[i + 1].y
		var l0: Vector2 = left[i]
		var l1: Vector2 = left[i + 1]
		var r0: Vector2 = right[i]
		var r1: Vector2 = right[i + 1]
		_emit_ground_quad(surface, faces, Vector2(min_x, z0), l0, l1, Vector2(min_x, z1), top)
		_emit_ground_quad(surface, faces, r0, Vector2(max_x, z0), Vector2(max_x, z1), r1, top)

	var mesh := surface.commit()
	if mesh == null or mesh.get_surface_count() == 0:
		return
	mesh.surface_set_material(0, mat)
	var instance := MeshInstance3D.new()
	instance.name = "Ground_RailCut"
	instance.mesh = mesh
	add_child(instance)

	if faces.size() >= 3:
		var collider := CollisionShape3D.new()
		var shape := ConcavePolygonShape3D.new()
		shape.set_faces(faces)
		shape.backface_collision = true
		collider.shape = shape
		# The visual slab's top is 2 cm below the collision plane used by the
		# ordinary ground boxes; match it so the rim has no step.
		collider.position = Vector3(0.0, -top, 0.0)
		var body := get_node_or_null("GroundCollision") as StaticBody3D
		if body != null:
			body.add_child(collider)


## Bridge decks where a road crosses the open rail cutting.
##
## The road ribbons are visual only; ordinary streets stand on the ground slab,
## but the slab is absent over the cutting. Each crossing gets one collision box
## spanning the trench plus a visual slab just below the road surface, aligned to
## the road so the deck does not sit diagonally across the carriageway. Roads that
## merely end at the rim do not cross the centreline and get no deck.
func _build_rail_cut_road_decks(path: Array) -> void:
	if path.size() < 2:
		return
	var half: float = StationInteriorsScript.DESCENT_CUT_HALF_WIDTH + 0.6
	var body := StaticBody3D.new()
	body.name = "RailCutRoadDecks"
	add_child(body)
	var deck_mat := SydneyMesh.mat(Color("454a47"))
	var placed: Array[Vector2] = []
	var count := 0
	for row: Dictionary in data.get("roads", []):
		var points: Array = row.get("points", [])
		if points.size() < 2:
			continue
		var road_width := clampf(float(row.get("widthM", 8.0)), 4.0, 26.0)
		for i in range(points.size() - 1):
			var p0_raw: Array = points[i]
			var p1_raw: Array = points[i + 1]
			if p0_raw.size() < 2 or p1_raw.size() < 2:
				continue
			var p0 := Vector2(float(p0_raw[0]), float(p0_raw[1]))
			var p1 := Vector2(float(p1_raw[0]), float(p1_raw[1]))
			for j in range(path.size() - 1):
				var a: Vector2 = path[j]
				var b: Vector2 = path[j + 1]
				var hit: Variant = Geometry2D.segment_intersects_segment(p0, p1, a, b)
				if hit == null:
					continue
				var crossing: Vector2 = hit
				var duplicate := false
				for other: Vector2 in placed:
					if other.distance_to(crossing) < 2.5:
						duplicate = true
						break
				if duplicate:
					continue
				placed.append(crossing)
				var road_dir := (p1 - p0)
				if road_dir.length_squared() < 0.0001:
					continue
				road_dir = road_dir.normalized()
				var cut_dir := (b - a).normalized()
				# Length along the road needed to clear the trench. Oblique
				# crossings need a longer deck than perpendicular ones.
				var sine := absf(road_dir.dot(Vector2(-cut_dir.y, cut_dir.x)))
				var length := clampf((half * 2.0) / maxf(0.4, sine), half * 2.0, 46.0)
				var yaw := atan2(road_dir.x, road_dir.y)
				var center := Vector3(crossing.x, -0.5, crossing.y)
				var size := Vector3(road_width, 1.0, length)
				var deck := MeshInstance3D.new()
				deck.name = "RailCutRoadDeck_%d" % count
				var mesh := BoxMesh.new()
				mesh.size = size
				deck.mesh = mesh
				deck.material_override = deck_mat
				deck.position = center + Vector3.UP * -0.01
				deck.rotation.y = yaw
				add_child(deck)
				var collider := CollisionShape3D.new()
				var shape := BoxShape3D.new()
				shape.size = size
				collider.shape = shape
				collider.position = center
				collider.rotation.y = yaw
				body.add_child(collider)
				count += 1
	if count == 0:
		body.queue_free()


func _emit_ground_quad(surface: SurfaceTool, faces: PackedVector3Array,
		a: Vector2, b: Vector2, c: Vector2, d: Vector2, y: float) -> void:
	var pa := Vector3(a.x, y, a.y)
	var pb := Vector3(b.x, y, b.y)
	var pc := Vector3(c.x, y, c.y)
	var pd := Vector3(d.x, y, d.y)
	# Upward-facing winding for both the visual mesh and the collision surface.
	for tri in [[pa, pc, pb], [pa, pd, pc]]:
		var a3: Vector3 = tri[0]
		var b3: Vector3 = tri[1]
		var c3: Vector3 = tri[2]
		if (b3 - a3).cross(c3 - a3).y < 0.0:
			var swap := b3
			b3 = c3
			c3 = swap
		surface.set_normal(Vector3.UP)
		surface.add_vertex(a3)
		surface.set_normal(Vector3.UP)
		surface.add_vertex(b3)
		surface.set_normal(Vector3.UP)
		surface.add_vertex(c3)
		faces.append(a3)
		faces.append(b3)
		faces.append(c3)


func _subtract_ground_rects(base: Rect2, holes: Array[Rect2]) -> Array[Rect2]:
	var rects: Array[Rect2] = [base]
	for hole in holes:
		var next: Array[Rect2] = []
		for rect in rects:
			var inter := rect.intersection(hole)
			if inter.size.x <= 0.01 or inter.size.y <= 0.01:
				next.append(rect)
				continue
			# Left strip
			if inter.position.x > rect.position.x + 0.01:
				next.append(Rect2(rect.position.x, rect.position.y, inter.position.x - rect.position.x, rect.size.y))
			# Right strip
			var right_x := inter.position.x + inter.size.x
			var rect_right := rect.position.x + rect.size.x
			if right_x < rect_right - 0.01:
				next.append(Rect2(right_x, rect.position.y, rect_right - right_x, rect.size.y))
			# Top strip (above hole in -Z? Rect2 y is min_z here)
			if inter.position.y > rect.position.y + 0.01:
				next.append(Rect2(inter.position.x, rect.position.y, inter.size.x, inter.position.y - rect.position.y))
			# Bottom strip
			var bottom_y := inter.position.y + inter.size.y
			var rect_bottom := rect.position.y + rect.size.y
			if bottom_y < rect_bottom - 0.01:
				next.append(Rect2(inter.position.x, bottom_y, inter.size.x, rect_bottom - bottom_y))
		rects = next
	return rects


## The inherited asphalt colour is almost black at Sydney's scale and reads as a
## hole in the street. Same shared ribbon geometry, warmer asphalt.
func _build_roads() -> void:
	super()
	var roads := get_node_or_null("Roads") as MeshInstance3D
	if roads != null:
		roads.material_override = _asphalt_material(Color("2a2e32"), 0.91)
	# Paint and kerbs are presentation over the same exported centrelines. Feet
	# and crossings sit above (0.10 / 0.12), so the road paint goes just over the
	# asphalt at 0.075 and the kerb rises to footpath level at 0.10.
	var painted_roads: Array = OperaHouseLandmark.filtered_roads(data.get("roads", []), landmark_podium)

	var dressing := _load_cbd_road_dressing_cache()
	if dressing == null:
		var markings := SydneyMesh.road_markings_mesh(painted_roads, 0.075)
		var kerbs := SydneyMesh.road_kerb_mesh(painted_roads, 0.06, 0.04)
		dressing = CbdRoadDressingCacheData.new()
		dressing.lane_markings_mesh = markings
		var markings_counted := _count_mesh(markings) if markings != null else {"vertices": 0, "triangles": 0}
		dressing.lane_markings_vertices = int(markings_counted["vertices"])
		dressing.lane_markings_triangles = int(markings_counted["triangles"])
		dressing.kerbs_mesh = kerbs
		var kerbs_counted := _count_mesh(kerbs) if kerbs != null else {"vertices": 0, "triangles": 0}
		dressing.kerbs_vertices = int(kerbs_counted["vertices"])
		dressing.kerbs_triangles = int(kerbs_counted["triangles"])
		_save_cbd_road_dressing_cache(dressing)
	if dressing.lane_markings_mesh != null:
		_add_cached_mesh("LaneMarkings", dressing.lane_markings_mesh, dressing.lane_markings_vertices, dressing.lane_markings_triangles)
	if dressing.kerbs_mesh != null:
		_add_cached_mesh("Kerbs", dressing.kerbs_mesh, dressing.kerbs_vertices, dressing.kerbs_triangles)
	# Footpaths and crossings read as concrete, not the same flat strip as the
	# carriageway. The same shader with lighter, rougher values is enough.
	for node_name in ["Footpaths", "Crossings", "Parking"]:
		var surface := get_node_or_null(node_name) as MeshInstance3D
		if surface != null:
			surface.material_override = _asphalt_material(Color("66645c"), 0.95)
	# Last, once materials are final: tile the street surfaces so streetlights
	# and headlights are not culled by the per-mesh light cap.
	for node_name in ["Roads", "Footpaths", "Crossings", "Parking", "LaneMarkings", "Kerbs"]:
		var street := get_node_or_null(node_name) as MeshInstance3D
		if street != null:
			MeshTiler.split(street)


func _cbd_road_dressing_cache_path() -> String:
	return "user://cache/cbd_road_dressing_v%d_%d.res" % [CBD_ROAD_DRESSING_CACHE_VERSION, _world_text_hash]


func _load_cbd_road_dressing_cache() -> CbdRoadDressingCacheData:
	var path := _cbd_road_dressing_cache_path()
	if not ResourceLoader.exists(path):
		return null
	var cache := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE)
	if cache is CbdRoadDressingCacheData:
		return cache
	return null


func _save_cbd_road_dressing_cache(cache: CbdRoadDressingCacheData) -> void:
	if OS.has_feature("web"):
		return  # browser storage cannot hold the caches
	DirAccess.make_dir_recursive_absolute("user://cache")
	var err := ResourceSaver.save(cache, _cbd_road_dressing_cache_path())
	if err != OK:
		push_warning("CbdWorld: failed to write road dressing cache (error %d)" % err)


func _clears_town_hall_forecourt(row: Dictionary) -> bool:
	if not str(row.get("id", "")).begins_with("gen/town-hall/"):
		return false
	var ring: Array = row.get("ring", [])
	if ring.is_empty():
		return false
	var center := Vector2.ZERO
	for point: Array in ring:
		center += Vector2(float(point[0]), float(point[1]))
	center /= float(ring.size())
	return TOWN_HALL_FORECOURT.has_point(center)


## Unlike the Town Hall forecourt's centroid test, this one checks every ring
## vertex: the Martin Place slivers are thin C-shaped parcels whose centroid
## averages into the street, outside any rectangle around the frontage.
func _clears_gpo_frontage(row: Dictionary) -> bool:
	if not str(row.get("id", "")).begins_with("gen/"):
		return false
	var ring: Array = row.get("ring", [])
	for point: Array in ring:
		if GPO_FRONTAGE.has_point(Vector2(float(point[0]), float(point[1]))):
			return true
	return false


## Customs House block protection: ring-vertex test like the GPO frontage,
## plus a centroid test because a parcel can straddle the block with its
## corners outside the rect (the east tower gen/circular-quay/289/2).
func _clears_customs_house_block(row: Dictionary) -> bool:
	if not str(row.get("id", "")).begins_with("gen/"):
		return false
	var ring: Array = row.get("ring", [])
	var centroid := Vector2.ZERO
	for point: Array in ring:
		centroid += Vector2(float(point[0]), float(point[1]))
	centroid /= maxf(1.0, float(ring.size()))
	for rect in CUSTOMS_HOUSE_PROTECTION:
		if rect.has_point(centroid):
			return true
	for point: Array in ring:
		for rect in CUSTOMS_HOUSE_PROTECTION:
			if rect.has_point(Vector2(float(point[0]), float(point[1]))):
				return true
	return false


func _intersects_rail_corridor(row: Dictionary) -> bool:
	var ring: Array = row.get("ring", [])
	if ring.is_empty() or RAIL_CORRIDOR_POLYLINE.size() < 2:
		return false
	var center := Vector2.ZERO
	for point: Array in ring:
		center += Vector2(float(point[0]), float(point[1]))
	center /= float(ring.size())
	var radius := 0.0
	for point: Array in ring:
		radius = maxf(radius, center.distance_to(Vector2(float(point[0]), float(point[1]))))
	var clearance := RAIL_CORRIDOR_CLEARANCE_M + radius
	for i in range(RAIL_CORRIDOR_POLYLINE.size() - 1):
		var a: Vector2 = RAIL_CORRIDOR_POLYLINE[i]
		var b: Vector2 = RAIL_CORRIDOR_POLYLINE[i + 1]
		if _distance_point_to_segment(center, a, b) <= clearance:
			return true
	return false


## The exposed Central-Redfern approach is a real rail reserve in OSM, but the
## Stage B block subdivision does not know about it and generated infill parcels
## across the tracks. The old corridor filter ended at Wynyard, so those parcels
## stayed: a generated block sat across the running line near Redfern and its
## wall closed off the view out of the Central tunnel. Clear only footprints
## that actually touch the reserve; a centroid/radius test this far south would
## hollow out whole Haymarket blocks.
const SOUTH_RAIL_CLEARANCE_M := 8.0
const SOUTH_RAIL_WAY := "way/136259642"
const REDFERN_POINT := Vector2(-858.1, 2130.0)

var _south_rail_corridor: Array[Vector2] = []


func _south_rail_corridor_points() -> Array[Vector2]:
	if not _south_rail_corridor.is_empty():
		return _south_rail_corridor
	var path := "res://sydney/railway/milsons_redfern.json"
	if not FileAccess.file_exists(path):
		return _south_rail_corridor
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(parsed) != TYPE_DICTIONARY:
		return _south_rail_corridor
	for way: Dictionary in parsed.get("ways", []):
		if str(way.get("osmId", "")) != SOUTH_RAIL_WAY:
			continue
		var points: Array[Vector2] = []
		var stop := -1
		var best := INF
		var index := 0
		for raw: Array in way.get("pointsXZ", []):
			if raw.size() < 2:
				continue
			var point := Vector2(float(raw[0]), float(raw[1]))
			points.append(point)
			var distance := point.distance_squared_to(REDFERN_POINT)
			if distance < best:
				best = distance
				stop = index
			index += 1
		if stop >= 0:
			points = points.slice(0, stop + 1)
		# The alignment data stops ~60 m short of the Redfern platform and the
		# route joins the station point with a straight connector. Include that
		# connector or a generated block over the station survives the cull.
		points.append(REDFERN_POINT)
		_south_rail_corridor = points
		break
	return _south_rail_corridor


## Footprint-versus-reserve test. A parcel is cleared when one of its corners is
## within the ballast clearance of the centreline, or when the centreline runs
## inside the parcel (a large block spanning the cutting).
func _intersects_surface_rail_corridor(row: Dictionary) -> bool:
	var ring: Array = row.get("ring", [])
	if ring.size() < 3:
		return false
	var corridor := _south_rail_corridor_points()
	if corridor.size() < 2:
		return false
	var polygon: Array[Vector2] = []
	for point: Array in ring:
		polygon.append(Vector2(float(point[0]), float(point[1])))
	for vertex in polygon:
		for i in range(corridor.size() - 1):
			if _distance_point_to_segment(vertex, corridor[i], corridor[i + 1]) <= SOUTH_RAIL_CLEARANCE_M:
				return true
	for point in corridor:
		if _point_in_ring(point, polygon):
			return true
	return false


func _point_in_ring(point: Vector2, ring: Array[Vector2]) -> bool:
	var inside := false
	var count := ring.size()
	for i in count:
		var a := ring[i]
		var b := ring[(i + 1) % count]
		if (a.y > point.y) != (b.y > point.y):
			var crossing_x := a.x + (point.y - a.y) * (b.x - a.x) / (b.y - a.y)
			if point.x < crossing_x:
				inside = not inside
	return inside


func _distance_point_to_segment(point: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var length_sq := ab.length_squared()
	if length_sq <= 0.0001:
		return point.distance_to(a)
	var t := clampf((point - a).dot(ab) / length_sq, 0.0, 1.0)
	return point.distance_to(a + ab * t)


func _facade_material() -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = FACADE_SHADER
	material.set_shader_parameter("night_factor", 0.0)
	material.set_shader_parameter("brick_texture", BRICK_TEXTURE)
	return material


func _grass_material() -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = GRASS_SHADER
	return material


func _asphalt_material(color: Color, roughness: float) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = ASPHALT_SHADER
	material.set_shader_parameter("base_color", color)
	material.set_shader_parameter("roughness_base", roughness)
	material.set_shader_parameter("patch_strength", 0.04 if roughness > 0.9 else 0.06)
	return material


func _build_parks() -> void:
	var rings: Array = []
	for park in data.get("parks", []):
		for ring in park.get("rings", []):
			rings.append(ring)
	# Sydney's parks are not one flat green: mown turf in Hyde Park, denser
	# planting in the Botanic Garden and The Domain. The exporter keeps the OSM
	# polygon; the tint below is presentation.
	var mesh := SydneyMesh.flat_polygons(rings, 0.04, Color("5c8f4e"))
	_add_mesh("Parks", mesh)
	var parks := get_node_or_null("Parks") as MeshInstance3D
	if parks != null:
		parks.material_override = _grass_material()
		parks.add_to_group("grass_surfaces")
	var greenery = CbdGreenery.new()
	var node: Node3D = greenery.build(data.get("parks", []), data.get("roads", []))
	add_child(node)
	greenery_stats = greenery.stats
	geometry_counts["Vegetation"] = greenery_stats
