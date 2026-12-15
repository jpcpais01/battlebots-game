extends SceneTree
var heard = -1


func _initialize():
	var mic = preload("res://voice.gd").new()
	root.add_child(mic)
	mic.recognized.connect(func(i): heard = i)
	test.call_deferred(mic)


func tone(mic, i, scale1):
	var out = []
	var pitch = [220, 525, 1180][i]
	for t in int(24 * scale1):
		var pcm = PackedFloat32Array()
		for j in 160:
			pcm.append(.33 * sin(TAU * (pitch + 4 * t / scale1) * j / 8000.) + randf_range(-.008, .008))
		out.append(mic.features(pcm))
	return out


func test(mic):
	for i in 3:
		mic.templates[i] = tone(mic, i, 1.)
	assert(mic.valid_call(mic.templates[1]) and !mic.valid_call([]))
	var bad = mic.templates[1].duplicate(true)
	bad[1] = PackedFloat32Array([1.,2.])
	assert(!mic.valid_call(bad))
	for i in 3:
		heard = -1
		mic.match_call(tone(mic, i, 1.3))
		assert(heard == i)
	print("PASS three synthetic cues with a 30% tempo change")
	quit()
