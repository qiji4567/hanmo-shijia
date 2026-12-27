extends SceneTree
const Fabric=preload("res://luoyang/sleeve.gd")
func _initialize():
	var fabric=Fabric.new()
	var dt=1./60.
	for k in 120:fabric.integrate(dt,Vector3.ZERO,Vector3.BACK,Vector3.ZERO)
	var gravity=fabric.shift.y
	assert(gravity<-.022 and gravity>-.038)
	for k in 12:fabric.integrate(dt,Vector3.RIGHT*.02*(k+1),Vector3.BACK,Vector3.ZERO)
	var minimum=1.
	var peak=-1.
	for k in 120:
		fabric.integrate(dt,Vector3.RIGHT*.24,Vector3.BACK,Vector3.ZERO)
		minimum=minf(minimum,fabric.shift.x)
		peak=maxf(peak,fabric.shift.x)
		assert(fabric.shift.length()<=.04701)
	print("sag ",gravity," braking ",minimum," .. ",peak)
	assert(peak>.009 and minimum<-.001 and fabric.rate.length()<.0002)
	fabric.integrate(dt,Vector3.RIGHT*50.,Vector3.BACK,Vector3.ZERO)
	assert(fabric.shift==Vector3.ZERO)
	print("PASS weighted cuff sag, braking, overshoot, settling, teleport")
	quit()
