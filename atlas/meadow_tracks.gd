extends RefCounted
## Contact in the two clearings. R relaxes after a step, G regrows over game
## days. These local marks last for a visit. The persistent food budget belongs
## to the whole herd's range and is independent of render distance or FPS.
const Rig = preload("res://atlas/woodland_rig.gd")
const AREA := Rect2(-78.,46.,128.,80.)
const PIXELS := 4
const INTERVAL := .10
var image := Image.create(512,320,false,Image.FORMAT_RGBA8)
var texture:ImageTexture
var area:=AREA
var cells := {}
# B/A encode the horizontal direction of a bent stem in district metres.
var bends := {}
var texture_dirty:=false
var previous := Vector3.INF
var pending := 0.
var last_hour := -1

func _init():
	image.fill(Color(0.,0.,.5,.5))
	texture = ImageTexture.create_from_image(image)

func clear() -> void:
	cells.clear()
	bends.clear()
	previous=Vector3.INF
	pending=0.
	last_hour=-1
	image.fill(Color(0.,0.,.5,.5))
	flush()

func flush() -> void:
	texture.update(image)
	texture_dirty=false

func paint(k:Vector2i, v:Vector2) -> void:
	texture_dirty=true
	var dir:Vector2=bends.get(k,Vector2.ZERO)
	image.set_pixelv(k,Color(v.x,v.y,.5+.5*dir.x,.5+.5*dir.y))

func stamp(at:Vector3, radius:float, step:float, bite:float, travel:=Vector2.ZERO) -> void:
	var center := Vector2(at.x,at.z)
	if not area.has_point(center): return
	center = (center-area.position)*PIXELS
	var r := radius*PIXELS
	for y in range(maxi(1,floori(center.y-r)),mini(319,ceili(center.y+r))):
		for x in range(maxi(1,floori(center.x-r)),mini(511,ceili(center.x+r))):
			var weight := 1.-smoothstep(.1,r,center.distance_to(Vector2(x+.5,y+.5)))
			if weight<=.001: continue
			var k := Vector2i(x,y)
			var v:Vector2 = cells.get(k,Vector2.ZERO)
			if weight*step>=v.x:
				var outward := (Vector2(x+.5,y+.5)-center)/r
				var push := (outward+travel*.82).normalized()
				var old:Vector2=bends.get(k,Vector2.ZERO)
				# Standing still holds down a blade already folded by a foot.
				if old==Vector2.ZERO or not travel.is_zero_approx() or v.x<.05:
					bends[k]=(push+old*v.x*.44).normalized()
				v.x=weight*step
			v.y = minf(1.,v.y+bite*weight)
			cells[k] = v
			paint(k,v)

func cropped(point:Vector3) -> float:
	var p := Vector2(point.x,point.z)
	if not area.has_point(p): return 0.
	return image.get_pixelv(Vector2i((p-area.position)*PIXELS)).g

func relax(dt:float,hours:int) -> void:
	for k:Vector2i in cells.keys():
		var v:Vector2 = cells[k]
		v.x = maxf(0.,v.x-.47*dt-.17*hours)
		v.y = maxf(0.,v.y-hours/48.)
		if v.x==0.: bends.erase(k)
		if v==Vector2.ZERO: cells.erase(k)
		else: cells[k]=v
		paint(k,v)

# Resample quick strides to avoid gaps. Changing camera or travelling
# between distant sites must not draw a footprint across the whole map.
func passage(at:Vector3) -> void:
	if at.is_finite():
		var delta:=at-previous if previous.is_finite() else Vector3.ZERO
		var travel:=Vector2(delta.x,delta.z)
		if travel.length()>1.6: travel=Vector2.ZERO
		var count:=maxi(1,ceili(travel.length()/.19))
		for i in count:
			var p:=at-Vector3(travel.x,0.,travel.y)*float(i)/count
			stamp(p,.52,.96,0.,travel.normalized())
	previous=at

# A single moving field serves every loaded country tile. Shift by whole
# texels, preserving overlapping prints when the camera crosses a boundary.
func recenter(focus:Vector2) -> bool:
	var origin:=(focus/16.).round()*16.-area.size*.5
	if origin==area.position:return false
	var offset:=Vector2i((area.position-origin)*PIXELS)
	area.position=origin
	var old_cells:=cells
	var old_bends:=bends
	cells={}
	bends={}
	image.fill(Color(0.,0.,.5,.5))
	var bounds:=Rect2i(1,1,image.get_width()-2,image.get_height()-2)
	for key:Vector2i in old_cells:
		var pixel:=key+offset
		if not bounds.has_point(pixel):continue
		cells[pixel]=old_cells[key]
		if old_bends.has(key):bends[pixel]=old_bends[key]
		paint(pixel,cells[pixel])
	return true

func tick(dt:float,now:int,observer:Vector3) -> float:
	pending += dt
	if pending<INTERVAL and now==last_hour: return -1.
	var hours := maxi(0,now-last_hour) if last_hour>=0 else 0
	last_hour = now
	relax(pending,hours)
	var amount := minf(pending,.25)*.7
	pending = 0.
	passage(observer)
	return amount

func trace(member:Dictionary,amount:float,offset:=Vector3.ZERO,ground:=0.) -> void:
	var body:Node3D=member.body
	var rig:Rig=member.rig
	var size:=body.scale.y
	if not member.get("alive",true):
		stamp(member.fallen_at+offset,.72*size,1.,0.)
		return
	if body.position.y-ground<-.17*size:
		stamp(body.position+offset,.53*size,1.,0.)
		return
	var last:Vector3=member.get("last_track",body.position)
	member.last_track=body.position
	var drift:=Vector2(body.position.x-last.x,body.position.z-last.z)
	var direction:=drift.normalized() if drift.length()>.025 and drift.length()<2. else Vector2.ZERO
	for j in 4:
		var hoof := body.transform*rig.get_bone_global_pose(Rig.LEGS+Rig.JOINTS*j+3).origin
		if hoof.y-ground<.146*size: stamp(hoof+offset,.31*size,.84,0.,direction)
	if not rig.wolf and rig.graze>.83:
		var muzzle := body.transform*rig.muzzle_point()
		if muzzle.y-ground<.24*size:
			stamp(muzzle+offset,.42*size,.34,amount)
			if member.has("shift_left") and cropped(muzzle)>.68 and member.shift_left<=0.:
				# The current mouthful is gone. Reach for adjacent, less
				# disturbed grass rather than cropping the same bare spot.
				var step := body.basis.x
				var left := step.rotated(Vector3.UP,.76)
				var right := step.rotated(Vector3.UP,-.76)
				var ahead := step if cropped(muzzle+step)<.22 else left
				if cropped(muzzle+right)<cropped(muzzle+ahead): ahead=right
				member.shift = ahead
				member.shift_left = 2.4

func update(life, dt:float, observer:Vector3) -> void:
	var amount:=tick(dt,life.history.hour,observer)
	if amount<0.:return
	for group in [life.animals,life.wolves,life.pups]:
		for member:Dictionary in group:
			if member.has("body"):trace(member,amount)
	flush()
