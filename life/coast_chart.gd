extends "res://life/local_map.gd"
## The upper chart shows the fishing grounds. The boats below share one scale.

const Catalog = preload("res://life/coast_catalog.gd")
const PORT := Vector2(68, 111)
const POINTS := {
	"flat": Vector2(75, 59), "bay": Vector2(140, 133),
	"reef": Vector2(212, 83), "offshore": Vector2(286, 144),
}
const SEA := Color("#30565c")
const SAND := Color("#b8ad87")
const WOOD := Color("#c18e5f")
const HIGHLIGHT := Color("#f2d494")
const ROPE := Color("#d4c4a1")

func _ready() -> void:
	super()
	custom_minimum_size.y = 381

func _draw() -> void:
	if session == null:
		return
	var state: Dictionary = session.model.state
	var boat: String = state.boat
	var ground: String = state.ground
	draw_rect(Rect2(Vector2.ZERO, size), PAPER)
	draw_rect(Rect2(0, 0, size.x, 195), SEA)
	var coast := PackedVector2Array([Vector2(109,0), Vector2(91,25), Vector2(87,49),
		Vector2(70,68), Vector2(64,93), Vector2(41,108), Vector2(47,123),
		Vector2(34,141), Vector2(41,162), Vector2(26,179), Vector2(16,195)])
	var shoal := coast.duplicate()
	for i in shoal.size():
		shoal[i].x += 16
	_fill_coast(shoal, WATER)
	_fill_coast(coast, Color("#617d6c"))
	draw_polyline(coast, SAND, 2, true)
	path([Vector2(42,109), PORT], WOOD, 4)
	for offset in [Vector2(-13,-4), Vector2(6,0), Vector2(-4,4)]:
		var rock: Vector2 = POINTS.reef + offset
		draw_colored_polygon(PackedVector2Array([rock + Vector2(-6,2), rock + Vector2(-1,-5),
			rock + Vector2(6,1)]), SAND)
	for id in POINTS:
		var point: Vector2 = POINTS[id]
		var reachable: bool = boat != "" and id in Catalog.BOATS[boat].grounds
		if reachable:
			draw_dashed_line(PORT, point, HIGHLIGHT if id == ground else BANK, 1.5, 5, true, true)
	for id in POINTS:
		var point: Vector2 = POINTS[id]
		var ink := HIGHLIGHT if id == ground and ground != "" else LIGHT
		if id == ground:
			draw_arc(point, 8, 0, TAU, 24, HIGHLIGHT, 2, true)
		draw_circle(point, 3, ink, true, -1, true)
		draw_string(get_theme_default_font(), point + Vector2(-62,-12), Catalog.GROUNDS[id].name,
			HORIZONTAL_ALIGNMENT_CENTER, 124, 15, ink)
	mark(PORT, "渔埠", Vector2(-51,4))
	for i in Catalog.BOATS.size():
		var id: String = Catalog.BOATS.keys()[i]
		var center := Vector2(58 + (i % 3) * 115, 239 + floori(i / 3.0) * 88)
		if id == boat:
			draw_rect(Rect2(center + Vector2(-53,-36), Vector2(106,79)), SEA)
		draw_set_transform(center)
		_draw_boat(id)
		draw_set_transform(Vector2.ZERO)
		draw_string(get_theme_default_font(), center + Vector2(-55,32), Catalog.BOATS[id].name,
			HORIZONTAL_ALIGNMENT_CENTER, 110, 15, HIGHLIGHT if id == boat else LIGHT)

func _fill_coast(edge: PackedVector2Array, tint: Color) -> void:
	var polygon := edge.duplicate()
	polygon.append(Vector2(0,195))
	polygon.append(Vector2.ZERO)
	draw_colored_polygon(polygon, tint)

func _draw_boat(id: String) -> void:
	if id == "raft":
		for i in 4:
			var y := float(i * 2)
			draw_line(Vector2(-22+i,y), Vector2(23+i,y-2), SAND, 1.5, true)
		draw_line(Vector2(-13,4), Vector2(-16,-21), ROPE, 1.5, true)
		for x in [-13,13]:
			draw_line(Vector2(x,-1), Vector2(x+3,6), WOOD.darkened(.4), 2, true)
		return
	var length := 24.0
	var depth := 5.0
	match id:
		"skiff":
			draw_line(Vector2(-12,10), Vector2(2,-10), ROPE, 2, true)
		"netboat", "seineboat":
			var net_width := 17 if id == "netboat" else 33
			length = 28 if id == "netboat" else 40
			depth = 6 if id == "netboat" else 11
			var start := Vector2(-net_width * 0.5, 0)
			for i in 7:
				var x := net_width * i / 6.0
				path([start + Vector2(x,0), start + Vector2(x*.65+2,-8),
					start + Vector2(x*.88+4,1)], BANK, 1)
			if id == "seineboat":
				draw_line(Vector2(-26,-12), Vector2(-16,2), ROPE, 2, true)
				draw_line(Vector2(-20,-12), Vector2(-10,2), ROPE, 2, true)
		"lobsterboat":
			length = 31
			depth = 8
			for x in [-14,0,14]:
				draw_arc(Vector2(x,0), 6, PI, TAU, 12, ROPE, 2, true)
				draw_line(Vector2(x,-5), Vector2(x,1), WOOD, 1, true)
		"sailboat":
			length = 34
			depth = 9
			draw_line(Vector2(-4,1), Vector2(-4,-32), WOOD, 2, true)
			draw_colored_polygon(PackedVector2Array([Vector2(-2,-30),Vector2(17,-10),
				Vector2(20,-4),Vector2(-2,-6)]), ROPE)
			draw_line(Vector2(-4,-29), Vector2(-25,0), BANK, 1, true)
	var hull := PackedVector2Array([Vector2(-length,-3), Vector2(-length*.5,1),
		Vector2(length*.55,1), Vector2(length,-5), Vector2(length*.70,depth-1),
		Vector2(-length*.66,depth)])
	draw_colored_polygon(hull, WOOD)
	draw_polyline(hull.slice(0,4), ROPE, 1.5, true)
