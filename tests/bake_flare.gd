extends SceneTree
# Original periodic fields. Bake the octaves once, using an extra cell
# of wrap at each frequency so the moving volume never crosses a seam.
const SIZE = 80
var rng = RandomNumberGenerator.new()


func cloud(freq):
	var field = PackedFloat32Array()
	field.resize(SIZE*SIZE*SIZE)
	var weight = 1.
	for scale in [1,2,4,8]:
		var n = freq*scale
		var grid = PackedFloat32Array()
		grid.resize(n*n*n)
		for index in grid.size():
			grid[index] = rng.randf_range(-weight,weight)
		var lower = PackedInt32Array()
		var upper = PackedInt32Array()
		var f = PackedFloat32Array()
		for i in SIZE:
			var u = i * float(n) / SIZE
			lower.append(int(u))
			upper.append((int(u)+1)%n)
			f.append(smoothstep(0.,1.,fmod(u,1.)))
		var index = 0
		for z in SIZE:
			for y in SIZE:
				var a = (lower[z]*n + lower[y])*n
				var b = (lower[z]*n + upper[y])*n
				var c = (upper[z]*n + lower[y])*n
				var d = (upper[z]*n + upper[y])*n
				for x in SIZE:
					var l = lower[x]
					var r = upper[x]
					var v0 = lerpf(lerpf(grid[a+l],grid[a+r],f[x]),lerpf(grid[b+l],grid[b+r],f[x]),f[y])
					var v1 = lerpf(lerpf(grid[c+l],grid[c+r],f[x]),lerpf(grid[d+l],grid[d+r],f[x]),f[y])
					field[index] += lerpf(v0,v1,f[z])
					index += 1
		weight *= .62
	return field


func _initialize():
	rng.seed = 78614
	var a = cloud(5)
	var b = cloud(6)
	var slices: Array[Image] = []
	for z in SIZE:
		var img = Image.create(SIZE,SIZE,false,Image.FORMAT_RG8)
		for y in SIZE:
			for x in SIZE:
				var k = (z*SIZE+y)*SIZE+x
				img.set_pixel(x,y,Color(.5+.39*a[k],.5+.39*b[k],0.))
		slices.append(img)
	var volume = ImageTexture3D.new()
	var err = volume.create(Image.FORMAT_RG8,SIZE,SIZE,SIZE,false,slices)
	if err == OK:
		err = ResourceSaver.save(volume,"res://flare_noise.res",ResourceSaver.FLAG_COMPRESS)
	print("Volumetric noise ",error_string(err))
	quit(err)
