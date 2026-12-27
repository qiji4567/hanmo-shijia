extends SceneTree
const Places=preload("res://atlas/settlement_catalog.gd")
const Layout=preload("res://atlas/city_layout.gd")
const Daylight=preload("res://atlas/shop_daylight.gd")

class Ground:
	func height_at(x:float,z:float):return sin(x*.04)+cos(z*.07)

func _initialize():
	var facilities:=0
	var peak:=0
	var layouts:={}
	var land:=Ground.new()
	var kinds:={}
	for city in Places.CITIES:
		var key=Vector2i(city[3],int(Places.fortified(city[0])))
		if not layouts.has(key):layouts[key]=Layout.make(key.x,key.y!=0)
		var plan=layouts[key]
		var frame=Node3D.new()
		var lights=Daylight.new()
		lights.build(frame,land,plan.sites)
		assert(lights.rooms.size()==plan.sites.size())
		for k in plan.sites.size():
			var site=plan.sites[k]
			var room=lights.rooms[k]
			var sky=room.sky
			var wall=room.wall
			var axis=room.axis
			assert((sky.get_parent().basis*sky.basis.z).dot(axis)>.8)
			assert((wall.get_parent().basis*wall.basis.z).dot(axis)<-.8)
			assert(sky.position.z<site.size.y*.5 and wall.position.z>-site.size.y*.5)
			assert(not sky.shadow_enabled and not wall.shadow_enabled)
			var sun=(axis+Vector3.UP*.7).normalized()
			var noon={"sun_dir":sun,"daylight":1.}
			lights.illuminate(room.center,noon,.0)
			var clear=wall.light_energy
			assert(sky.visible and wall.visible and clear>1. and absf(sky.light_energy-2.08)<.001)
			var active=0
			for other in lights.rooms:
				if other.sky.visible:active+=2
			peak=maxi(active,peak)
			lights.illuminate(room.center,{"sun_dir":sun.bounce(axis),"daylight":1.},.0)
			var back=wall.light_energy
			lights.illuminate(room.center,noon,1.)
			assert(clear>back and back>wall.light_energy and wall.light_energy>1.)
			lights.illuminate(room.center+Vector3.UP*34.,noon,.0)
			assert(wall.light_energy<clear*.5 and wall.light_energy>.02)
			lights.illuminate(room.center+Vector3.UP*40.,noon,.0)
			assert(not sky.visible and not wall.visible)
			lights.illuminate(room.center,{"sun_dir":Vector3.DOWN,"daylight":.0},.25)
			assert(not sky.visible and not wall.visible)
			facilities+=1
			kinds[site.id]=kinds.get(site.id,0)+1
		frame.free()
	print("Settlements ",Places.CITIES.size()," sites ",facilities," largest number of visible bounce lights at a shop centre ",peak)
	print(kinds)
	assert(facilities>1000 and kinds.size()>=8 and peak<12)
	print("PASS entrance and back wall orientation, solar incidence, cloud attenuation, distance and night")
	quit()
