extends RefCounted

# One ground point per rendered specimen or clump. LOD meshes share the same
# point. Keep the array slot as its identity, independent of camera distance.
var plants := {}

func add_plant(species: String, point: Vector3) -> int:
	if not plants.has(species):
		plants[species] = PackedVector3Array()
	var index: int = plants[species].size()
	plants[species].append(point)
	return index

func add_plant_batch(species: String, transforms: Array) -> void:
	for pose: Transform3D in transforms:
		add_plant(species, pose.origin)

static func specimen(prefix: String, kind: String, species: String, index: int, place: String, activity: String, point: Vector3) -> Dictionary:
	return {"id": "%s/%s/%d" % [prefix, species, index], "kind": kind,
		"species": species, "index": index, "name": "", "place": place,
		"activity": activity, "point": [point.x, point.y, point.z]}

static func match_subject(candidates: Array[Dictionary], id: String) -> Dictionary:
	for current in candidates:
		if current.id == id: return current
	return {}

static func position_of(subject: Dictionary) -> Vector3:
	return Vector3(subject.point[0], subject.point[1], subject.point[2])

static func plant_state(species: String, season: int) -> String:
	if species in ["松树", "榕树", "樟树"]:
		return "枝上仍有绿叶" if season == 3 else "树冠常青"
	if species in ["阔叶树", "柳树", "灌丛"]:
		return ["枝头见青", "枝叶浓密", "叶色转黄", "落叶后可见枝条"][season]
	if species == "芦苇": return "在岸边成片生长"
	if species == "粟": return "田垄里成行生长"
	if species == "野花": return "草丛间散着小花"
	return "草叶贴着地面生长"

static func compass(delta: Vector3) -> String:
	var directions := ["东","东南","南","西南","西","西北","北","东北"]
	return directions[posmod(roundi(atan2(delta.z, delta.x) / (PI/4)), 8)]

func neighbour_note(species: String, index: int) -> String:
	var points: PackedVector3Array = plants.get(species, PackedVector3Array())
	if index < 0 or index >= points.size(): return ""
	var root := points[index]
	var nearest := -1
	var distance := INF
	for i in points.size():
		if i == index: continue
		var d := root.distance_squared_to(points[i])
		if d < distance:
			nearest = i
			distance = d
	if nearest < 0: return "这块地上只登记了一处%s。" % species
	var delta := points[nearest] - root
	var measure := "不足一米" if delta.length() < 1.0 else "约 %d 米" % roundi(delta.length())
	return "往%s%s，是这块地上离它最近的另一处%s。" % [compass(delta), measure, species]

# Return the nearest clumps of each species. A player can walk or shift the
# map focus to another plant. Query only when the player opens the picker.
func nearby_plants(focus: Vector3, origin: Vector3, prefix: String, place: String, season: int, hide_winter_flowers := false) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for species: String in plants:
		if hide_winter_flowers and species == "野花" and season == 3: continue
		var points: PackedVector3Array = plants[species]
		var closest: Array[int] = []
		var distances: Array[float] = []
		for i in points.size():
			var d := focus.distance_squared_to(points[i] + origin)
			if distances.size() == 3 and d >= distances.back(): continue
			var slot := distances.bsearch(d)
			distances.insert(slot, d)
			closest.insert(slot, i)
			if closest.size() > 3:
				closest.pop_back()
				distances.pop_back()
		for i in closest:
			found.append(specimen(prefix, "plant", species, i, place, plant_state(species, season), points[i] + origin))
	return found

# Wildlife meshes have no physics bodies. Test their approximate body volume
# along the click ray and let the terrain and existing building colliders occlude it.
static func pick_animal(camera: Camera3D, pixel: Vector2, animals: Array[Dictionary], land) -> Dictionary:
	var eye := camera.project_ray_origin(pixel)
	var ray := camera.project_ray_normal(pixel)
	var best := 42.0
	var picked := {}
	for animal in animals:
		if animal.activity in ["潜在水下","受惊潜入深水"]: continue
		var large: bool = animal.species in ["鹿","狼"]
		var mid := position_of(animal) + Vector3.UP * (.74 if large else 0.06)
		var along := (mid - eye).dot(ray)
		if along <= 0.0 or along >= best: continue
		var radius := (.67 if large else .43) + along*.004
		if mid.distance_squared_to(eye + ray*along) <= radius*radius:
			best = along
			picked = animal
	if picked.is_empty(): return {}
	var end := eye + ray*best
	var query := PhysicsRayQueryParameters3D.create(eye, end, 1)
	if not camera.get_world_3d().direct_space_state.intersect_ray(query).is_empty(): return {}
	var steps := ceili(best/1.0)
	for i in range(1, steps):
		var p := eye.lerp(end, float(i)/steps)
		if p.y < land.height_at(p.x, p.z): return {}
	return picked

static func make_menu(query: Callable, inspect: Callable, focus: Callable) -> MenuButton:
	var menu := MenuButton.new()
	menu.text = "察看生灵"
	menu.tooltip_text = "选择附近的鸟兽、草木或行人"
	menu.about_to_popup.connect(func(): populate(menu.get_popup(), query.call(), focus.call(), inspect))
	return menu

static func populate(popup: PopupMenu, subjects: Array, eye: Vector3, inspect: Callable) -> void:
	popup.clear(true)
	var groups := {}
	for subject: Dictionary in subjects:
		var species: String = subject.species
		if not groups.has(species): groups[species] = []
		groups[species].append(subject)
	if groups.is_empty():
		popup.add_item("此处还看不到生灵，可放大或移动视点")
		popup.set_item_disabled(0, true)
	var kind_order := {"animal":0, "person":1, "plant":2}
	var types := groups.keys()
	types.sort_custom(func(a: String, b: String):
		var left: int = kind_order[groups[a][0].kind]
		var right: int = kind_order[groups[b][0].kind]
		return left < right if left != right else a < b)
	for species: String in types:
		var candidates: Array = groups[species]
		candidates.sort_custom(func(a: Dictionary, b: Dictionary):
			return position_of(a).distance_squared_to(eye) < position_of(b).distance_squared_to(eye))
		var submenu := PopupMenu.new()
		var kind: String = candidates[0].kind
		var count := mini(3, candidates.size()) if kind == "plant" else candidates.size()
		var unit: String = {"plant":"处","animal":"只","person":"人"}[kind]
		popup.add_submenu_node_item("%s　·　%d %s" % [species, count, unit], submenu)
		for i in count:
			var subject: Dictionary = candidates[i]
			var delta := position_of(subject) - eye
			var direction := compass(delta)
			var title := str(subject.name) if not str(subject.name).is_empty() else "%s %d" % [species, int(subject.index)+1]
			submenu.add_item("%s　·　%s %d 米　·　%s" % [title, direction, roundi(delta.length()), subject.activity])
			submenu.set_item_metadata(i, subject)
		submenu.index_pressed.connect(func(i: int): inspect.call(submenu.get_item_metadata(i)))
