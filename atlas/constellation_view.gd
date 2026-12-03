extends Control

const Almanac = preload("res://atlas/almanac.gd")
const Catalog = preload("res://atlas/constellation_catalog.gd")
const MapCamera = preload("res://atlas/map_camera.gd")
const LOOK_UP := 1001

var camera:Camera3D
var typeface:Font
var selector := MenuButton.new()
var mode := 0
var tracking := false
var sky := {}
var selected:Callable
var heading := 0.
var pitch := .65
var observer_frame := Basis.IDENTITY

func setup(view:Camera3D, font:Font, on_selected:Callable) -> void:
	camera = view
	typeface = font
	selected = on_selected
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hide()
	selector.text = "观天 / 星图"
	selector.tooltip_text = "在当前高度抬头看天（V）"
	var menu := selector.get_popup()
	menu.max_size.y = 460
	menu.add_item("返回地面视角",0)
	menu.add_item("抬头看天（V）",LOOK_UP)
	menu.add_item("全部星座",1)
	menu.add_item("跟随太阳",2)
	menu.add_item("跟随月亮",3)
	menu.add_separator("单独观察")
	for i in Catalog.FIGURES.size():
		menu.add_item(Catalog.FIGURES[i][1],i+4)
	menu.id_pressed.connect(choose)

func choose(id:int)->void:
	set_mode(id)
	if selected.is_valid(): selected.call(id)

func toggle_sky()->void:
	choose(LOOK_UP if mode==0 else 0)

func set_mode(id:int) -> void:
	mode = id
	tracking = mode>0 and mode!=LOOK_UP
	visible = tracking
	selector.text = "观天中 / 星图" if mode>0 else "观天 / 星图"
	queue_redraw()

func drag(relative:Vector2)->void:
	if tracking:
		var direction:=view_direction()
		heading=atan2(-direction.x,-direction.z)
		pitch=asin(clampf(direction.y,-1.,1.))
	tracking=false
	heading=wrapf(heading-relative.x*.004,-PI,PI)
	pitch=clampf(pitch-relative.y*.004,-.12,1.566)
	queue_redraw()

func view_direction()->Vector3:
	if not tracking: return MapCamera.aim_direction(heading,pitch)
	var direction:=aim_direction()
	var azimuth:=atan2(-direction.x,-direction.z)
	var altitude:=clampf(asin(clampf(direction.y,-1.,1.)),.015,1.566)
	return MapCamera.aim_direction(azimuth,altitude)

func aim_camera(frame:Basis=Basis.IDENTITY)->void:
	observer_frame=frame
	if mode==0: return
	var direction:=frame*view_direction()
	camera.look_at(camera.global_position+direction*256.,frame.y)

func copy_view_to(other)->void:
	other.set_mode(mode)
	other.tracking=tracking
	other.heading=heading
	other.pitch=pitch

func present(data:Dictionary) -> void:
	sky = data
	if mode>0: queue_redraw()

func subject_name() -> String:
	match mode:
		LOOK_UP: return "抬头看天"
		1: return "全部星座"
		2: return "太阳"
		3: return "月亮"
		_: return Catalog.FIGURES[mode-4][1] if mode>=4 else ""

func direction_for(coords:Vector2) -> Vector3:
	return Almanac.horizontal(coords*PI/180.,sky.sidereal,sky.latitude)

func aim_direction() -> Vector3:
	if sky.is_empty(): return Vector3(0,.46,-.89).normalized()
	if mode==2: return sky.sun_dir
	if mode==3: return sky.moon_dir
	if mode>=4 and mode!=LOOK_UP:
		var center := Vector3.ZERO
		var path:Array = Catalog.FIGURES[mode-4][2]
		for index in path: center += direction_for(Catalog.STARS[index])
		if not center.is_zero_approx(): return center.normalized()
	var direction := -1. if float(sky.latitude)>=0. else 1.
	return Vector3(0,.57,direction*.82).normalized()

func caption() -> String:
	if mode==0: return ""
	if mode==LOOK_UP: return "当前视高观天　·　右键环视　·　V 返回地面视角"
	var aim := aim_direction()
	var name := subject_name()
	if mode>1 and aim.y<0.:
		return "%s在地平线下　·　推演时间可继续观测" % name
	if mode in [2,3]:
		return "%s　·　高度 %.1f°　·　右键自由环视" % [name,rad_to_deg(asin(clampf(aim.y,-1.,1.)))]
	return "%s　·　右键自由环视　·　推演时间可看星空转动" % name

func pixel_for(direction:Vector3) -> Vector2:
	var world_direction:=observer_frame*direction
	if direction.y<=.007 or world_direction.dot(-camera.global_basis.z)<.25:
		return Vector2.INF
	return camera.unproject_position(camera.global_position+world_direction*100.)

func _draw() -> void:
	if mode in [0,LOOK_UP] or sky.is_empty(): return
	var stars := PackedVector2Array()
	if mode in [2,3]:
		var point := pixel_for(aim_direction())
		if point.is_finite() and get_rect().has_point(point):
			draw_arc(point,19.,0.,TAU,42,Color("#b8e7ef"),1.1,true)
			draw_string_outline(typeface,point+Vector2(24,4),subject_name(),HORIZONTAL_ALIGNMENT_LEFT,-1,15,3,Color("#10232b"))
			draw_string(typeface,point+Vector2(24,4),subject_name(),HORIZONTAL_ALIGNMENT_LEFT,-1,15,Color("#daf8f7"))
		return
	stars.resize(Catalog.STARS.size())
	for i in Catalog.STARS.size(): stars[i] = pixel_for(direction_for(Catalog.STARS[i]))
	var occupied: Array[Vector2] = []
	var figures := range(Catalog.FIGURES.size()-2) if mode==1 else [mode-4]
	for index in figures:
		var figure:Array = Catalog.FIGURES[index]
		draw_figure(figure,stars,occupied)

func draw_figure(figure:Array, stars:PackedVector2Array, occupied:Array[Vector2]) -> void:
	var segments:Array = figure[2]
	var area := Rect2(Vector2.ZERO,size)
	var center := Vector2.ZERO
	var points := 0
	var tint := Color("#85d1e2") if mode==1 else Color("#f6dea3")
	for i in range(0,segments.size(),2):
		var a := stars[segments[i]]
		var b := stars[segments[i+1]]
		if not a.is_finite() or not b.is_finite(): continue
		if not area.grow(85.).has_point(a) and not area.grow(85.).has_point(b): continue
		draw_line(a,b,Color("#173343"),2.4,true)
		draw_line(a,b,tint,.9 if mode==1 else 1.4,true)
		draw_circle(a,1.65,tint)
		draw_circle(b,1.65,tint)
		if area.has_point(a):
			center += a
			points += 1
		if area.has_point(b):
			center += b
			points += 1
	if points==0: return
	center /= float(points)
	if occupied.any(func(point:Vector2): return point.distance_squared_to(center)<58.*58.): return
	occupied.append(center)
	center += Vector2(7,-5)
	draw_string_outline(typeface,center,figure[1],HORIZONTAL_ALIGNMENT_LEFT,-1,14,3,Color("#14232c"))
	draw_string(typeface,center,figure[1],HORIZONTAL_ALIGNMENT_LEFT,-1,14,Color("#e2f2f2"))
