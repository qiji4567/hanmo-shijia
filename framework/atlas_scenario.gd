extends Resource

## Each settlement is [unique name, longitude, latitude, rank (0 to 6)].
@export var cities: Array = []
## Each pair of settlement names defines a two-way road.
@export var routes: Array = []
## One optional daily shipment per origin: origin -> [destination, cargo name].
@export var goods: Dictionary = {}
## Settlement names shown in the weather strip and on the national overview.
@export var weather_stations: PackedStringArray = []
@export var overview_places: PackedStringArray = []

func validation_error() -> String:
	if cities.is_empty():
		return "至少需要一个聚落"
	var neighbors := {}
	for site in cities:
		if not site is Array or site.size() != 4:
			return "每个聚落需要名称、经度、纬度和等级"
		if not site[0] is String or site[0].strip_edges().is_empty() or neighbors.has(site[0]):
			return "聚落名称必须非空且唯一：%s" % str(site[0])
		if not _in_range(site[1], 73, 133) or not _in_range(site[2], 14, 54):
			return "聚落超出底图范围：%s" % site[0]
		if not site[3] is int or site[3] < 0 or site[3] > 6:
			return "聚落等级应为 0 到 6 的整数：%s" % site[0]
		neighbors[site[0]] = []
	for route in routes:
		if not route is Array or route.size() != 2:
			return "每条驿路需要两个聚落名称"
		if not neighbors.has(route[0]) or not neighbors.has(route[1]):
			return "驿路包含未知聚落：%s" % str(route)
		if route[0] == route[1] or route[1] in neighbors[route[0]]:
			return "驿路自连或重复：%s" % str(route)
		neighbors[route[0]].append(route[1])
		neighbors[route[1]].append(route[0])
	for origin in goods:
		if not origin is String:
			return "乡货出发地必须是聚落名称"
		var delivery = goods[origin]
		if not delivery is Array or delivery.size() != 2:
			return "乡货需要目的地和品名：%s" % origin
		if not neighbors.has(origin) or delivery[0] not in neighbors[origin]:
			return "乡货目的地必须与出发地有直接驿路：%s" % origin
		if not delivery[1] is String or delivery[1].strip_edges().is_empty():
			return "乡货品名不能为空：%s" % origin
	for place in weather_stations + overview_places:
		if not neighbors.has(place):
			return "天候站或总览地名未收录：%s" % place
	return ""

static func _in_range(value: Variant, low: float, high: float) -> bool:
	return (value is int or value is float) and value >= low and value <= high
