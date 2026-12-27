extends RefCounted
## The street grid is 80 cm wide. Use a small visibility graph for the final
## metres where several neighbouring places and their angled tables overlap.
const PADDING=.211
const TABLE=Vector2(.216,.151)
const STOOL=Vector2(.245,.163)
var boxes=[]
var vertices=PackedVector3Array()

func reserve(frame:Transform3D,half:Vector2,margin:float):
	frame.origin.y=0.
	frame.basis=frame.basis.orthonormalized()
	var size=half+Vector2.ONE*margin
	var corner=Vector3(size.x,1.,size.y)
	boxes.append([frame.affine_inverse(),AABB(-corner,2.*corner)])
	for i in [-1.,1.]:
		for j in [-1.,1.]:
			vertices.append(frame*Vector3(i*(size.x+.013),0.,j*(size.y+.013)))

func free_segment(a:Vector3,b:Vector3)->bool:
	for entry in boxes:
		var frame:Transform3D=entry[0]
		var box:AABB=entry[1]
		if box.intersects_segment(frame*a,frame*b)!=null:return false
	return true

func plan(r:Dictionary,others:Array,street)->PackedVector3Array:
	var seat:Vector3=r.seat
	seat.y=0.
	var start:Vector3=r.position
	start.y=0.
	var empty=PackedVector3Array()
	vertices.append(start)
	vertices.append(seat)
	for other in others:
		if other.seat.distance_squared_to(seat)>5.*5.:continue
		if other.has("stand"):reserve(other.stand.transform,TABLE,PADDING)
		if other.has("stool"):
			reserve(other.stool.transform,STOOL,.04 if other.row[0]==r.row[0] else .155)
	var prev=start
	var obstructed=false
	for i in range(r.leg,r.points.size()):
		if not free_segment(prev,r.points[i]):
			obstructed=true
			break
		prev=r.points[i]
	if not obstructed:return empty
	# The door and columns use exactly the street's expanded footprints.
	var area=Rect2(Vector2(seat.x,seat.z)-Vector2.ONE*5.75,Vector2.ONE*11.5)
	for wall in street._buildings:
		if not area.intersects(wall[0]):continue
		var corner=Vector3(wall[2].x,8.,wall[2].y)
		boxes.append([wall[1],AABB(-corner,2.*corner)])
	var graph=AStar3D.new()
	for i in vertices.size():graph.add_point(i,vertices[i])
	for i in vertices.size():
		for j in i:
			if free_segment(vertices[i],vertices[j]):graph.connect_points(i,j)
	var path=graph.get_point_path(0,1)
	if path.size()<2:return empty
	path.remove_at(0)
	return path
