extends Control
## A local route sketch. Positions are schematic; annotations reflect the active layout.

const PAPER := Color("#223f3c")
const WATER := Color("#467477")
const BANK := Color("#93b9a3")
const TRAIL := Color("#c4aa79")
const LIGHT := Color("#eee7ce")
var session

func _ready() -> void:
	custom_minimum_size = Vector2(346, 254)
	size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func path(points: Array, color: Color, width: float) -> void:
	draw_polyline(PackedVector2Array(points), color, width, true)

func mark(point: Vector2, caption: String, label_offset: Vector2) -> void:
	draw_circle(point, 6, PAPER, true, -1, true)
	draw_circle(point, 4, LIGHT, true, -1, true)
	draw_string(get_theme_default_font(), point + label_offset, caption,
		HORIZONTAL_ALIGNMENT_LEFT, -1, 15, LIGHT)

func _draw() -> void:
	if session == null: return
	draw_rect(Rect2(Vector2.ZERO, size), PAPER)
	var state: Dictionary = session.model.state
	match session.kind:
		"river":
			var river := [Vector2(-8,119), Vector2(68,122), Vector2(128,152), Vector2(181,160), Vector2(250,113), Vector2(354,93)]
			path(river, WATER, 47)
			var store := Vector2(155, 41)
			var old := Vector2(114, 124)
			var high := Vector2(251, 88)
			path([store, Vector2(131,75), old], TRAIL if state.old_dock_open else BANK.darkened(.4), 3)
			path([store, Vector2(219,42), Vector2(264,62), high], TRAIL, 3)
			mark(store, "高岸仓", Vector2(-18,-13))
			mark(old, "旧埠", Vector2(-38,-8))
			mark(high, "高埠", Vector2(10,0))
			for i in int(state.reeds):
				var x := 90 + i * 12
				path([Vector2(x-4,161), Vector2(x,172), Vector2(x+3,156)], BANK, 3)
			mark(Vector2(129,178), "芦汊 · %d 格芦带" % state.reeds, Vector2(10,13))
			mark(Vector2(286,116), "下游买家", Vector2(-10,30))
		"estate":
			var field := Vector2(88,164)
			var store := Vector2(81,57)
			var hamlet := Vector2(250,77)
			path([Vector2(7,225),Vector2(106,199),Vector2(137,158),Vector2(200,144),Vector2(333,134)], WATER, 10 if state.flooded else 5)
			for i in 5:
				path([Vector2(25+i*10,182),Vector2(53+i*10,137)], BANK.darkened(.28), 4)
			path([store,Vector2(127,78),hamlet], TRAIL, 3)
			path([field,Vector2(144,109),hamlet], TRAIL, 3)
			mark(store, "庄仓 · 坡上", Vector2(-32,-12))
			mark(hamlet, "佃户村舍", Vector2(-25,-12))
			mark(field, "桑地", Vector2(-14,30))
			mark(Vector2(184,149), "共用排水沟", Vector2(8,23))
			if state.host:
				mark(Vector2(294,199), "邻庄", Vector2(-14,24))
		"road":
			var village := Vector2(58,151)
			var city := Vector2(288,69)
			path([Vector2(-8,80),Vector2(78,99),Vector2(155,139),Vector2(220,157),Vector2(354,165)], WATER, 18)
			path([village,Vector2(106,141),Vector2(166,111),Vector2(214,104),city], TRAIL, 4)
			mark(village, "柳溪村", Vector2(-19,31))
			mark(city, "洛阳书吏", Vector2(-35,-12))
			mark(Vector2(268,95), "驿舍", Vector2(13,18))
			if state.phase == "road" and session.actor != "buyer":
				mark(Vector2(166,111), "粮车在途", Vector2(-22,-17))
			draw_string(get_theme_default_font(), Vector2(23,222),
				"%d 公里   ·   %s   ·   %d 小时" % [state.km, "雨" if state.rain else "晴", state.hours],
				HORIZONTAL_ALIGNMENT_LEFT, -1, 16, LIGHT)
