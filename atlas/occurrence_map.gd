extends Control

signal cell_picked(cell:Vector2i, indices:Array)
const WORLD = preload("res://atlas/world_surface.jpg")
const CHINA = preload("res://atlas/surface_color.jpg")
const INKS = [Color("#9bc76e"),Color("#eeb773"),Color("#c5a7dd")]
const NATIONAL := Rect2(73,14,60,40)
const MAX_PINS := 950

var centre := Vector2(104,36)
var scale_px := 13.
var positions := {}
var clusters := {}
var selected := Vector2i(-999,-999)
var step := 1
var dragging := false
var press_at := Vector2.ZERO
var start_centre := Vector2.ZERO
var view_font:Font
var fit_to_results := true

func _ready() -> void:
	clip_contents = true
	mouse_filter = MOUSE_FILTER_STOP
	mouse_default_cursor_shape = CURSOR_CROSS
	resized.connect(func():
		if fit_to_results:
			fit_bounds()
		else: rebuild())

func project_point(p:Vector2) -> Vector2:
	return size*.5+(p-centre)*Vector2(.84,-1.)*scale_px

func unproject(p:Vector2) -> Vector2:
	return centre+(p-size*.5)/Vector2(.84,-1.)/scale_px

func fit_bounds() -> void:
	fit_to_results = true
	if positions.is_empty():
		centre = Vector2(104,36)
		scale_px = 13.
	else:
		var lo := Vector2(INF,INF)
		var hi := Vector2(-INF,-INF)
		for key:Vector2i in positions:
			lo = lo.min(Vector2(key))
			hi = hi.max(Vector2(key)+Vector2.ONE)
		centre = (lo+hi)*.5
		scale_px = clampf(minf(maxf(size.x,200.)/(maxf(3.5,hi.x-lo.x+3.)*.84),
			maxf(size.y,180.)/maxf(3.,hi.y-lo.y+3.)),5.,80.)
	rebuild()

func set_values(points:Dictionary) -> void:
	positions = points
	selected = Vector2i(-999,-999)
	fit_bounds()

func rebuild() -> void:
	step = 1
	# World-aligned bins and a screen pixel budget keep panning stable at wide scales.
	var spacing := maxf(31.,sqrt(size.x*size.y/MAX_PINS))
	while step*.84*scale_px < spacing:
		step *= 2
	clusters.clear()
	for cell:Vector2i in positions:
		var pos := project_point(Vector2(cell)+Vector2.ONE*.5)
		if not Rect2(Vector2(-30,-30),size+Vector2(60,60)).has_point(pos): continue
		var bucket := Vector2i(floori(float(cell.x)/step),floori(float(cell.y)/step))
		if not clusters.has(bucket): clusters[bucket] = {"sum":Vector2.ZERO,"cells":[],"totals":Vector3i.ZERO}
		var group:Dictionary = clusters[bucket]
		group.cells.append(cell)
		group.sum += Vector2(cell)+Vector2.ONE*.5
		group.totals += positions[cell].totals
	queue_redraw()

func zoom(factor:float, anchor:Vector2) -> void:
	fit_to_results = false
	var location := unproject(anchor)
	scale_px = clampf(scale_px*factor,4.,240.)
	centre += location-unproject(anchor)
	bound_centre()
	rebuild()

func bound_centre() -> void:
	centre = centre.clamp(Vector2(-174,-79),Vector2(174,79))

func geo_image(texture:Texture2D,extent:Rect2) -> void:
	var dest := Rect2(project_point(Vector2(extent.position.x,extent.end.y)),extent.size*Vector2(.84,1.)*scale_px)
	var clipped := dest.intersection(Rect2(Vector2.ZERO,size))
	if not clipped.has_area(): return
	var src := Rect2((clipped.position-dest.position)/dest.size*texture.get_size(),clipped.size/dest.size*texture.get_size())
	draw_texture_rect_region(texture,clipped,src,Color("#afc0b6"))

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color("#253b40"))
	geo_image(WORLD,Rect2(-180,-90,360,180))
	geo_image(CHINA,NATIONAL)
	draw_rect(Rect2(Vector2.ZERO,size),Color(.035,.095,.095,.26))
	if view_font==null: return
	var top_left := unproject(Vector2.ZERO)
	var bottom_right := unproject(size)
	var spacing := 10 if scale_px<20. else (5 if scale_px<45. else (2 if scale_px<85. else 1))
	for lon in range(floori(top_left.x/spacing)*spacing,ceili(bottom_right.x)+1,spacing):
		var x := project_point(Vector2(lon,centre.y)).x
		draw_line(Vector2(x,0),Vector2(x,size.y),Color(1.,1.,.93,.14))
		draw_string(view_font,Vector2(x+4,16),"%d°"%lon,HORIZONTAL_ALIGNMENT_LEFT,-1,12,Color("#cfdbd2"))
	for lat in range(floori(bottom_right.y/spacing)*spacing,ceili(top_left.y)+1,spacing):
		var y := project_point(Vector2(centre.x,lat)).y
		draw_line(Vector2(0,y),Vector2(size.x,y),Color(1.,1.,.93,.14))
		if y>20.: draw_string(view_font,Vector2(5,y-4),"%d°"%lat,HORIZONTAL_ALIGNMENT_LEFT,-1,12,Color("#cfdbd2"))
	if positions.has(selected):
		var corner:=project_point(Vector2(selected)+Vector2(0,1))
		draw_rect(Rect2(corner,Vector2(.84,1.)*scale_px),Color(.96,.87,.53,.20))
		draw_rect(Rect2(corner,Vector2(.84,1.)*scale_px),Color("#f8dc8f"),false,1.)
	for group in clusters.values():
		var p := project_point(group.sum/float(group.cells.size()))
		var totals:Vector3i = group.totals
		var count := totals.x+totals.y+totals.z
		var r := 5. if count==1 else clampf(8.+log(float(count))*1.2,9.,15.)
		var kind := 0 if totals.x>=totals.y and totals.x>=totals.z else (1 if totals.y>=totals.z else 2)
		if selected in group.cells:
			draw_arc(p,r+3.2,0.,TAU,36,Color("#fff0ad"),1.7,true)
		draw_circle(p,r+1.5,Color("#162a29"),true,-1.,true)
		draw_circle(p,r,INKS[kind],true,-1.,true)
		if count>1:
			draw_string(view_font,Vector2(p.x-r-3.,p.y+4.),str(count),HORIZONTAL_ALIGNMENT_CENTER,2.*r+6.,11,Color("#152b25"))

func choose_at(pixel:Vector2) -> void:
	var nearest:Dictionary = {}
	var limit := 19.*19.
	for group in clusters.values():
		var p := project_point(group.sum/float(group.cells.size()))
		var d := p.distance_squared_to(pixel)
		if d<limit:
			limit = d
			nearest = group
	if nearest.is_empty(): return
	if nearest.cells.size()>1:
		fit_to_results = false
		centre = nearest.sum/float(nearest.cells.size())
		scale_px = minf(240.,maxf(scale_px*2.,40./maxf(1.,step*.5)))
		rebuild()
	else:
		selected = nearest.cells[0]
		cell_picked.emit(selected,positions[selected].indices)
		queue_redraw()

func _gui_input(event:InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			zoom(1.35 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 1./1.35,event.position)
		elif event.button_index==MOUSE_BUTTON_LEFT:
			if event.pressed:
				dragging = true
				press_at = event.position
				start_centre = centre
			else:
				if dragging and press_at.distance_to(event.position)<5.: choose_at(event.position)
				dragging = false
		accept_event()
	elif event is InputEventMouseMotion and dragging and event.button_mask&MOUSE_BUTTON_MASK_LEFT:
		fit_to_results = false
		centre = start_centre-(event.position-press_at)/Vector2(.84,-1.)/scale_px
		bound_centre()
		rebuild()
		accept_event()
