extends Control

# A west–east section through the original elevation samples. Coastlines end at
# sea level; the atlas exaggerates heights in its 3D mesh, so use metres here.
const SIDE_SAMPLES := 5
var heights := PackedFloat32Array()
var terrain_caption := ""
var focus_fraction := .5
var highest := 0.

func _ready() -> void:
	custom_minimum_size.y = 128.
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func sample_ground(relief, point: Vector2) -> void:
	heights.clear()
	highest = 0.
	var lowest := INF
	var p := point.clamp(Vector2(-84.,-48.), Vector2(84.,48.))
	var col := clampi(roundi(p.x / relief.STEP), -210, 210)
	var west := maxi(-210, col - SIDE_SAMPLES)
	var east := mini(210, col + SIDE_SAMPLES)
	for x in range(west, east + 1):
		var metres: float = relief.metres_at(x * relief.STEP, p.y)
		heights.append(metres)
		lowest = minf(lowest, metres)
		highest = maxf(highest, metres)
	focus_fraction = float(col - west) / (east - west)
	var km: float = (east - west) * relief.STEP * 111.195 / 2.8 * cos(deg_to_rad(34. - p.y / 2.4))
	terrain_caption = "东西约 %d 公里　高差 %d 米" % [roundi(km), roundi(highest - lowest)]
	queue_redraw()

func _draw() -> void:
	if heights.is_empty(): return
	draw_rect(Rect2(Vector2.ZERO, size), Color("#1b302e"))
	var font := get_theme_default_font()
	var ink := Color("#ccdbd0")
	draw_string(font, Vector2(10,22), terrain_caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, ink)
	var floor_y := size.y - 26.
	var high := maxf(100., ceilf(highest / 100.) * 100.)
	var ridge := PackedVector2Array()
	for i in heights.size():
		var x := lerpf(13., size.x - 13., float(i) / (heights.size() - 1))
		ridge.append(Vector2(x, lerpf(floor_y, 35., heights[i] / high)))
	var bed := ridge.duplicate()
	bed.append(Vector2(ridge[-1].x, floor_y + 2.))
	bed.append(Vector2(ridge[0].x, floor_y + 2.))
	draw_colored_polygon(bed, Color("#526952"))
	draw_polyline(ridge, Color("#bad1ad"), 2., true)
	var index := roundi(focus_fraction * (ridge.size() - 1))
	draw_line(Vector2(ridge[index].x,31.), Vector2(ridge[index].x,floor_y + 2.), Color("#e2c393"), 1.)
	draw_circle(ridge[index], 3.5, Color("#f1d2a0"))
	draw_string(font, Vector2(10, size.y-6), "西", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, ink)
	draw_string(font, Vector2(size.x-27, size.y-6), "东", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, ink)
	var mark_x := clampf(ridge[index].x - 52., 29., size.x - 132.)
	draw_string(font, Vector2(mark_x,size.y-6), "此地约 %d 米" % roundi(heights[index]), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, ink)
