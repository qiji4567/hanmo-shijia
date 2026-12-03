extends RefCounted

const MAX_ALTITUDE := 500000.
const EYE_HEIGHT := 1.68
const MIN_ALTITUDE := .01
const STEP := .78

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
