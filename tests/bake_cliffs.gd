extends SceneTree
# Bake curved fronts and the slopes of the headlands from the same
# relief maps that supplied the shadows in tools/bake_cove.py.
const FILE = "res://tests/relief.bin"
const COLS = 60
const ROWS = 21
var st = SurfaceTool.new()
var vertex_count = 0
var depth = FileAccess.get_file_as_bytes(FILE)


func cliff(tile, bearing, radius, width, height, reverse = false):
	var axis = Basis(Vector3.UP, -bearing)
	var uv = Vector2(tile%2, floori(tile/2.))
	var start = vertex_count
	vertex_count += (COLS+1)*(ROWS+1)
	for j in ROWS+1:
		var v = j/float(ROWS)
		for i in COLS+1:
			var u = i/float(COLS)
			var s = 1.-u if reverse else u
			var x = roundi(1023*s)
			var y = roundi(447*v)
			var z = depth[(tile*448+y)*1024+x]/(.7*1024.)
			st.set_uv((uv+Vector2((x+.5)/1024.,(y+.5)/448.))*.5)
			st.add_vertex(axis*Vector3((u-.5)*width, (1.-v)*height, -radius+width*(z-.15)))
			if i and j:
				var k = start + i+j*(COLS+1)
				for idx in [k-COLS-2,k-1,k,k-COLS-2,k,k-COLS-1]:
					st.add_index(idx)


func _initialize():
	if depth.size() != 1024*448*4:
		push_error("Run tools/bake_cove.py before baking the headlands")
		quit(1)
		return
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	cliff(0,-.655,24.,13.2,6.1)
	cliff(1,.41,22.,14.1,5.75)
	cliff(2,1.04,30.,12.,6.1)
	cliff(3,-.48,43.,24.,6.6)
	cliff(3,.74,49.,48.,8.4,true)
	var mesh = st.commit()
	if mesh.get_surface_count() != 1 or vertex_count != 5*(COLS+1)*(ROWS+1):
		quit(1)
		return
	var err = ResourceSaver.save(mesh,"res://headlands.res",ResourceSaver.FLAG_COMPRESS)
	if err == OK:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(FILE))
	quit(int(err))
