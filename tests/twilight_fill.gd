extends SceneTree
const Almanac=preload("res://atlas/almanac.gd")
func _initialize():run.call_deferred()
func run():
	var env:=Environment.new()
	Almanac.install_sky(env)
	var sun:=DirectionalLight3D.new()
	root.add_child(sun)
	var count:=0
	var peak:=0.
	for place:Vector2 in [Vector2(112.45,34.62),Vector2(123.2,41.3),Vector2(94.66,40.14),Vector2(105.96,21.13)]:
		for term in [0,9,18,21]:
			var hits:=0
			for minute in range(0,1440,5):
				var sky:=Almanac.sample(term*Almanac.TERM_HOURS+minute/60.,place.y,place.x)
				var y:float=sky.sun_dir.y
				var fill:=Almanac.twilight_fill(y,.3)
				assert(fill>=0. and fill<=.196 and fill>=Almanac.twilight_fill(y,1.))
				if y>=.205 or y<=-.258: assert(fill==0.)
				if fill>.1:hits+=1
				peak=maxf(peak,fill)
				count+=1
				if minute%60!=0:continue
				Almanac.illuminate(env,sun,sky,.3)
				var ambient:=env.ambient_light_energy
				var moon:float=maxf(0.,sky.moon_dir.y)*(1.-sky.sun_dir.dot(sky.moon_dir))*.5
				assert(absf(ambient-lerpf(.23+.07*moon,.448,sky.daylight)-fill)<.00001)
				Almanac.illuminate(env,sun,sky,.3,.24)
				assert(absf(env.ambient_light_energy-ambient-.24)<.00001)
			assert(hits>0)
	sun.free()
	print("PASS ",count," solar samples, four places and seasons, cloud damping, flash and no lift outside twilight. Peak ",peak)
	quit()
