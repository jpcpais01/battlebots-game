extends SceneTree
# Rapid successive taps can reverse the globe mid-turn. Compare the whole
# trajectory, including date-line crossings, before checking settled pins.
const Globe = preload("res://globe.gd")


func _initialize():
	run.call_deferred()


func run():
	var camera = Camera3D.new()
	camera.fov = 34.
	camera.position.z = 5.91
	root.add_child(camera)
	camera.make_current()
	for size in [Vector2i(1280, 720), Vector2i(1920, 864)]:
		root.size = size
		var reference = []
		for hz in [30, 60, 120]:
			var globe = Globe.new()
			root.add_child(globe)
			globe.position.x = -.166 * size.x / size.y * 3.59
			var index = 0
			for cup in [1, 2, 1, 4, 3, 0]:
				for sample in 9:
					for step in int(hz / 30):
						globe.orient(cup, 1. / hz)
					if hz == 30:
						reference.append(globe.earth.basis)
					else:
						var expected = reference[index]
						assert(globe.earth.basis.x.distance_to(expected.x) < .0001)
						assert(globe.earth.basis.y.distance_to(expected.y) < .0001)
					index += 1
			for cup in Globe.Spec.coords.size():
				for step in 2 * hz:
					globe.orient(cup, 1. / hz)
				var pin = globe.pin(cup)
				assert(pin.distance_to(camera.position) < globe.position.distance_to(camera.position))
				var center = camera.unproject_position(globe.position)
				assert(center.distance_to(camera.unproject_position(pin)) < .5)
			globe.free()
	print("PASS globe reversals, five venue pins and phone aspect ratios at 30/60/120 Hz")
	quit()
