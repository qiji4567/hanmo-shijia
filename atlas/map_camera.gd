extends RefCounted

const MAX_ALTITUDE := 500000.
const EYE_HEIGHT := 1.68
const MIN_ALTITUDE := .01
const STEP := .78
const LOOK_SENSITIVITY := .0045
const WALK_PITCH_LIMIT := 1.50
const ORBIT_PITCH_MIN := .07
const ORBIT_PITCH_MAX := 1.568

# Project a drag onto a horizontal plane through the point being inspected.
# At shallow angles a small vertical drag covers more ground than a horizontal one.
static func ground_drag(camera:Camera3D, pixels:Vector2, range_m:float) -> Vector3:
	var basis := camera.global_basis
	var right := Vector3(basis.x.x,0.,basis.x.z).normalized()
	var back := right.cross(Vector3.UP)
	var screen_height := maxf(camera.get_viewport().get_visible_rect().size.y,1.)
	var per_pixel := 2.*range_m*tan(deg_to_rad(camera.fov)*.5)/screen_height
	return -(right*pixels.x + back*pixels.y/maxf(.15,absf(basis.z.y)))*per_pixel

static func ease_distance(current:float,wanted:float,weight:float)->float:
	return exp(lerpf(log(current),log(wanted),weight))

static func step_height(height:float,inward:bool)->float:
	return clampf(height*(STEP if inward else 1./STEP),MIN_ALTITUDE,EYE_HEIGHT)

static func inspection_pitch(height:float,eye_pitch:float)->float:
	var tilt := 1.-smoothstep(.25,EYE_HEIGHT,height)
	return lerpf(eye_pitch,-1.568,tilt)

static func aim_direction(heading:float,pitch:float)->Vector3:
	return Vector3(-sin(heading)*cos(pitch),sin(pitch),-cos(heading)*cos(pitch))

static func altitude_text(metres:float)->String:
	if metres>=1000.: return "%.0f 公里"%(metres/1000.)
	if metres>=10.: return "%.0f 米"%metres
	if metres>=1.: return "%.2f 米"%metres
	return "%d 厘米"%maxi(1,roundi(metres*100.))
