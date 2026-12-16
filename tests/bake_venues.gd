extends SceneTree
# godot --headless -s tests/bake_venues.gd -- <scratch directory from bake_venues.py>
var source: String
var failed := false


func write(name, resource):
	if ResourceSaver.save(resource, "res://venues/" + name + ".res", ResourceSaver.FLAG_COMPRESS) != OK:
		failed = true


func texture(name, file, w, h, format):
	var image = Image.create_from_data(w, h, false, format, FileAccess.get_file_as_bytes(source.path_join(file)))
	if format == Image.FORMAT_RGB8 or name in ["pine", "grove"]:
		image.generate_mipmaps()
	write(name, ImageTexture.create_from_image(image))


func _init():
	source = OS.get_cmdline_user_args()[0]
	texture("pine", "pine.raw", 1024, 1024, Image.FORMAT_R8)
	texture("grove", "grove.raw", 1024, 1024, Image.FORMAT_RGBA8)
	for city in ["praca", "tokyo", "bhutan"]:
		if city == "tokyo":
			texture("harbour", "tokyo.water", 2048, 384, Image.FORMAT_RGB8)
		else:
			texture(city + "_sun", city + ".sun", 1536, 1536, Image.FORMAT_R8)
		for suffix in ["", "_eco"]:
			var name = city + suffix
			var file = FileAccess.open(source.path_join(name + ".bin"), FileAccess.READ)
			var pack = Resource.new()
			for i in 9:
				var count = file.get_32()
				if !count:
					continue
				var data = []
				data.resize(Mesh.ARRAY_MAX)
				data[Mesh.ARRAY_VERTEX] = file.get_buffer(count*12).to_vector3_array()
				data[Mesh.ARRAY_NORMAL] = file.get_buffer(count*12).to_vector3_array()
				data[Mesh.ARRAY_COLOR] = file.get_buffer(count*16).to_color_array()
				data[Mesh.ARRAY_TEX_UV] = file.get_buffer(count*8).to_vector2_array()
				var indices = PackedInt32Array()
				for j in range(0,count,4):
					indices.append_array(PackedInt32Array([j,j+1,j+2,j+2,j+3,j]))
				data[Mesh.ARRAY_INDEX] = indices
				var mesh = ArrayMesh.new()
				mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
				pack.set_meta("sector_" + str(i), mesh)
			assert(file.get_position() == file.get_length())
			write(name, pack)
	quit(int(failed))
