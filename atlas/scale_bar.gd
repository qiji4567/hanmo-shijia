extends Control

var font: Font
var length_px:=70.
var reading:=""

func _ready()->void:
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_BOTTOM_RIGHT)
	offset_left=-174
	offset_top=-59
	offset_right=-18
	offset_bottom=-14

func measure(camera:Camera3D,center:Vector3,metres_per_axis:Vector2)->void:
	var vp=camera.get_viewport().get_visible_rect().size*.5
	var points:Array[Vector3]=[]
	for dx in [0,80]:
		var s=vp+Vector2(dx,0)
		var start=camera.project_ray_origin(s)
		var ray=camera.project_ray_normal(s)
		if ray.y>=-.01: return
		points.append(start+ray*((center.y-start.y)/ray.y))
	var difference=points[1]-points[0]
	var mpp=(Vector2(difference.x,difference.z)*metres_per_axis).length()/80.
	if mpp<=0: return
	var order=pow(10.,floor(log(mpp*100.)/log(10.)))
	var metres=order
	for factor in [2.,5.,10.]:
		if factor*order<=mpp*112.: metres=factor*order
	length_px=metres/mpp
	if metres>=1000.: reading="%.0f 公里" % (metres/1000.)
	elif metres>=1.: reading="%.0f 米" % metres
	elif metres>=.01: reading="%.0f 厘米" % (metres*100.)
	else: reading="%.1f 毫米" % (metres*1000.)
	queue_redraw()

func _draw()->void:
	if not font or reading.is_empty(): return
	draw_rect(Rect2(0,0,156,45),Color("#172c2dd9"))
	var start=Vector2(78-length_px*.5,32)
	var end=start+Vector2(length_px,0)
	draw_line(start,end,Color.WHITE,2)
	draw_line(start,start+Vector2.UP*5.,Color.WHITE,2)
	draw_line(end,end+Vector2.UP*5.,Color.WHITE,2)
	draw_string(font,Vector2(0,19),reading,HORIZONTAL_ALIGNMENT_CENTER,156,14,Color("#e4eadc"))

